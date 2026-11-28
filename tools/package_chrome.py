#!/usr/bin/env python3
"""Package the shared extension with a reload worker for the local Mac build."""

import hashlib
import json
import sys
from pathlib import Path


def package(destination):
    root = Path(__file__).resolve().parents[1]
    assets = {
        file.name: file.read_bytes()
        for file in sorted((root / "WebExtension").iterdir())
        if file.is_file() and not file.name.startswith(".")
    }
    manifest = json.loads(assets["manifest.json"])
    manifest["permissions"].append("alarms")
    manifest["background"] = {"service_worker": "update.js"}
    manifest["minimum_chrome_version"] = "120"
    assets["manifest.json"] = (json.dumps(manifest, indent=2) + "\n").encode()
    assets["update.js"] = (root / "macos/ExtensionUpdate.js").read_bytes()

    digest = hashlib.sha256()
    for name, contents in assets.items():
        digest.update(hashlib.sha256(name.encode() + b"\0" + contents).digest())
    build_id = digest.hexdigest()
    assets["update.js"] = f'const LOADED_BUILD_ID = "{build_id}";\n'.encode() + assets["update.js"]
    assets["build-id.txt"] = (build_id + "\n").encode()

    destination.mkdir(parents=True, exist_ok=True)
    for file in destination.iterdir():
        if file.name not in assets and file.is_file():
            file.unlink()
    for name, contents in assets.items():
        (destination / name).write_bytes(contents)


if __name__ == "__main__":
    package(Path(sys.argv[1]))
