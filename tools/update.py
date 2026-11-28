#!/usr/bin/env python3
"""Build and deploy Tendere from a local checkout."""

import argparse
import ctypes
import fcntl
import hashlib
import json
import os
import plistlib
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
STATE = ROOT / ".speedbump-update"
LABEL = "io.github.wawahwa801.speedbump.updater"
MAC_APP = Path.home() / "Applications/Speedbump.app"
MAC_ID = "io.github.wawahwa801.speedbump.mac"
INPUTS = {
    "problems": ("tools/build_problems.py", "tools/problems_source.py"),
    "mac": ("macos/", "WebExtension/", "ios/SafariExtension/", "tools/package_chrome.py", "shared/SpeedbumpStyle.swift"),
    "ios": ("ios/", "WebExtension/", "shared/"),
    "android": ("android/", "WebExtension/Sacramento-Regular.ttf", "WebExtension/Sacramento-OFL.txt"),
}
RETRY_SECONDS = 60


class Waiting(Exception):
    pass


def run(*command, cwd=ROOT, capture=False, timeout=600):
    return subprocess.run(
        command, cwd=cwd, check=True, capture_output=capture, timeout=timeout,
    ).stdout


def snapshot():
    digests = {name: hashlib.sha256() for name in INPUTS}
    files = run("git", "ls-files", "-z", "--cached", "--others", "--exclude-standard", capture=True)
    for name in sorted(set(os.fsdecode(files).split("\0"))):
        targets = [
            target for target, inputs in INPUTS.items()
            if any(name.startswith(path) if path.endswith("/") else name == path for path in inputs)
        ]
        if not targets:
            continue
        try:
            data = (ROOT / name).read_bytes()
        except FileNotFoundError:
            continue
        fingerprint = hashlib.sha256(os.fsencode(name) + b"\0" + data).digest()
        for target in targets:
            digests[target].update(fingerprint)
    return {name: digest.hexdigest() for name, digest in digests.items()}


def xcode_build(folder, spec, project, destination, derived, *options):
    run("xcodegen", "generate", "--spec", spec, cwd=ROOT / folder)
    run(
        "xcodebuild", "-quiet", "-project", project + ".xcodeproj", "-scheme", "Speedbump",
        "-destination", destination, "-derivedDataPath", derived, *options, "build",
        cwd=ROOT / folder,
    )


def replace_mac_app(source, destination):
    """Stage and verify the app, then swap bundles on the same volume."""
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".speedbump-", dir=destination.parent) as tmp:
        staged = Path(tmp) / destination.name
        run("/usr/bin/ditto", source, staged)
        run("/usr/bin/codesign", "--verify", "--deep", "--strict", staged)
        if plistlib.loads((staged / "Contents/Info.plist").read_bytes())["CFBundleIdentifier"] != MAC_ID:
            raise ValueError("Built Mac app has an unexpected bundle identifier")
        if destination.exists():
            info = plistlib.loads((destination / "Contents/Info.plist").read_bytes())
            if destination.is_symlink() or info.get("CFBundleIdentifier") != MAC_ID:
                raise ValueError(f"Another app already exists at {destination}")
            # renamex_np(RENAME_SWAP) makes the verified bundle visible at the existing path atomically.
            rename_swap = ctypes.CDLL(None, use_errno=True).renamex_np
            rename_swap.argtypes = (ctypes.c_char_p, ctypes.c_char_p, ctypes.c_uint)
            rename_swap.restype = ctypes.c_int
            if rename_swap(os.fsencode(staged), os.fsencode(destination), 2):
                error = ctypes.get_errno()
                raise OSError(error, os.strerror(error), destination)
        else:
            staged.rename(destination)


def update_mac(check_current):
    derived = STATE / "mac"
    xcode_build("macos", "project.yml", "Speedbump", "platform=macOS", derived, "CODE_SIGN_IDENTITY=-")
    check_current()
    replace_mac_app(derived / "Build/Products/Debug/Speedbump.app", MAC_APP)
    run("/usr/bin/pluginkit", "-a", MAC_APP / "Contents/PlugIns/SpeedbumpSafari.appex")


def iphone_udid(device_id):
    with tempfile.TemporaryDirectory(dir=STATE) as tmp:
        report = Path(tmp) / "devices.json"
        run(
            "xcrun", "devicectl", "list", "devices", "--timeout", "8", "--quiet",
            "--filter", "State IN {'available', 'connected', 'connecting'}",
            "--json-output", report, timeout=15,
        )
        for device in json.loads(report.read_text())["result"]["devices"]:
            properties = device.get("properties", {})
            hardware = properties.get("hardware") or device.get("hardwareProperties", {})
            udid = hardware.get("udid")
            if udid and device_id in (udid, device.get("identifier")) and hardware.get("reality") != "simulated":
                return udid
    raise Waiting("Connect and unlock the configured iPhone. Check pairing and Developer Mode in Xcode.")


def update_ios(args, check_current):
    udid = iphone_udid(args.ios_device)
    native = args.ios_build == "native"
    spec, project = ("project-native.yml", "SpeedbumpNative") if native else ("project.yml", "Speedbump")
    derived = STATE / args.ios_build
    xcode_build(
        "ios", spec, project, f"id={udid}", derived,
        "-allowProvisioningUpdates",
    )
    check_current()
    run(
        "xcrun", "devicectl", "device", "install", "app", "--device", udid, "--timeout", "60",
        derived / "Build/Products/Debug-iphoneos/Speedbump.app",
    )


def update_android(serial, check_current):
    sdk = Path(os.getenv("ANDROID_HOME") or os.getenv("ANDROID_SDK_ROOT") or Path.home() / "Library/Android/sdk")
    adb = shutil.which("adb") or sdk / "platform-tools/adb"
    if not Path(adb).is_file():
        raise Waiting("Install Android SDK Platform-Tools and set ANDROID_HOME or put adb on PATH.")
    devices = run(adb, "devices", capture=True, timeout=15).decode().splitlines()
    if not any(line.split() == [serial, "device"] for line in devices):
        raise Waiting("Connect the configured Android device and approve USB debugging on the device.")
    run("./gradlew", ":app:assembleDebug", cwd=ROOT / "android")
    check_current()
    run(adb, "-s", serial, "install", "-r", ROOT / "android/app/build/outputs/apk/debug/app-debug.apk")


def save_state(versions):
    temp = STATE / "versions.tmp"
    temp.write_text(json.dumps(versions, indent=2) + "\n")
    temp.replace(STATE / "versions.json")


def sync(args):
    STATE.mkdir(exist_ok=True)
    with (STATE / "lock").open("a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise SystemExit("Another updater is already running in this checkout.")
        versions_path = STATE / "versions.json"
        versions = json.loads(versions_path.read_text()) if versions_path.exists() else {}
        jobs = {}
        if not args.no_mac:
            jobs["mac"] = (str(MAC_APP), update_mac)
        if args.ios_device:
            jobs["ios"] = (f"{args.ios_build}:{args.ios_device}", lambda check: update_ios(args, check))
        else:
            print("iPhone: waiting for --ios-device and Xcode signing.", flush=True)
        if args.android_device:
            jobs["android"] = (args.android_device, lambda check: update_android(args.android_device, check))
        else:
            print("Android: waiting for --android-device and the Android SDK.", flush=True)
        attempts = {}
        messages = {}
        if args.force:
            for platform, (device, _) in jobs.items():
                versions.pop(f"{platform}:{device}", None)
        while True:
            current = snapshot()
            if current["problems"] != versions.get("problems"):
                try:
                    run(sys.executable, ROOT / "tools/build_problems.py", capture=True)
                except subprocess.CalledProcessError as error:
                    print(error.stderr.decode(errors="replace").strip(), flush=True)
                    if not args.watch:
                        return 1
                    time.sleep(RETRY_SECONDS)
                    continue
                versions["problems"] = current["problems"]
                save_state(versions)
                current = snapshot()
            pending = False
            for platform, (device, update) in jobs.items():
                key = f"{platform}:{device}"
                version = current[platform]
                if versions.get(key) == version and (platform != "mac" or MAC_APP.is_dir()):
                    continue
                pending = True
                attempted, retry_at = attempts.get(key, (None, 0))
                if attempted == version and time.monotonic() < retry_at:
                    continue

                def check_current():
                    now = snapshot()
                    if now[platform] != version or now["problems"] != current["problems"]:
                        raise Waiting("Source changed during the build. The next pass will build the newer files.")

                try:
                    update(check_current)
                except (Waiting, OSError, ValueError, subprocess.SubprocessError) as error:
                    detail = getattr(error, "stderr", None)
                    message = detail.decode(errors="replace").strip() if detail else str(error)
                    if messages.get(key) != message:
                        print(f"{platform}: {message}", flush=True)
                        messages[key] = message
                    attempts[key] = (version, time.monotonic() + RETRY_SECONDS)
                else:
                    versions[key] = version
                    save_state(versions)
                    attempts.pop(key, None)
                    messages.pop(key, None)
                    print(f"{platform}: installed ({version[:12]}).", flush=True)
            if not args.watch:
                return int(bool(messages))
            time.sleep(5 if pending else 3)


def manage_agent(start):
    domain = f"gui/{os.getuid()}"
    agent = Path.home() / f"Library/LaunchAgents/{LABEL}.plist"
    if not start:
        service = f"{domain}/{LABEL}"
        loaded = subprocess.run(("launchctl", "print", service), capture_output=True).returncode == 0
        if loaded:
            run("launchctl", "bootout", service)
        agent.unlink(missing_ok=True)
        return
    if agent.exists():
        raise SystemExit("Updater is already configured. Use --stop before starting with different options.")
    STATE.mkdir(exist_ok=True)
    agent.parent.mkdir(parents=True, exist_ok=True)
    log = str(STATE / "updater.log")
    environment = {key: os.environ[key] for key in (
        "JAVA_HOME", "ANDROID_HOME", "ANDROID_SDK_ROOT", "DEVELOPER_DIR",
    ) if key in os.environ}
    environment["PATH"] = "/opt/homebrew/bin:/usr/local/bin:" + os.environ.get("PATH", os.defpath)
    configuration = {
        "Label": LABEL,
        "ProgramArguments": [sys.executable, "-u", str(Path(__file__).resolve()), "--watch"]
        + [arg for arg in sys.argv[1:] if arg != "--start"],
        "WorkingDirectory": str(ROOT),
        "EnvironmentVariables": environment,
        "RunAtLoad": True,
        "KeepAlive": True,
        "ThrottleInterval": 30,
        "StandardOutPath": log,
        "StandardErrorPath": log,
    }
    agent.write_bytes(plistlib.dumps(configuration))
    try:
        run("launchctl", "bootstrap", domain, agent)
    except subprocess.CalledProcessError:
        agent.unlink()
        raise
    print(f"Tendere updater started. Log: {log}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--watch", action="store_true", help="keep syncing in the foreground")
    mode.add_argument("--start", action="store_true", help="start syncing at login and now")
    mode.add_argument("--stop", action="store_true", help="stop the login updater")
    parser.add_argument("--no-mac", action="store_true", help="skip the Mac installation")
    parser.add_argument("--ios-device", help="iPhone UDID or CoreDevice identifier")
    parser.add_argument("--ios-build", choices=("standard", "native"), default="standard")
    parser.add_argument("--android-device", help="ADB serial number")
    parser.add_argument("--force", action="store_true", help="reinstall selected targets on the first pass")
    args = parser.parse_args()
    if args.force and (args.start or args.stop):
        parser.error("--force is for a foreground run")
    if args.start or args.stop:
        manage_agent(args.start)
        return 0
    return sync(args)


if __name__ == "__main__":
    sys.exit(main())
