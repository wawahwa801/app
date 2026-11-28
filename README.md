# Tendere

Tendere puts friction in front of short-video feeds. You can still get in, but first you wait a minute or solve an AIME-style math problem. It can also hide like, view and follower counts on Instagram.

## What works where

The iPhone Screen Time build can detect Reels and Shorts in the installed Instagram and YouTube apps and shield the app that showed them. The shield opens Tendere's wait or AIME challenge. After the challenge, Tendere returns to the native app. Screen Time covers the whole selected app while the shield is active. See [Native iPhone setup](#native-iphone-setup) for signing, setup, and device checks.

| | Android | iPhone, native Screen Time build | iPhone Safari and Mac Safari/Chrome |
|---|---|---|---|
| Instagram Reels | Block | Detect, then shield Instagram | Block |
| YouTube Shorts | Block | Detect, then shield YouTube | Block |
| WeChat Channels | Block | Outside iPhone support | Outside browser support |
| Wait or AIME wall | Yes | Yes | Yes |
| Hide Instagram counts | Yes | Instagram's own like and share setting | Likes, views and followers |
| Reels sent in a DM still play | Yes | Best-effort, based on recent chat and visible author | Yes |

The standard iPhone build retains the Shortcuts gate and broadcast alerts. Its optional **Messages** gate opens Safari. The Screen Time build can start in Instagram itself, with no Shortcuts automation or Safari session. The OCR rules use English display text and still need calibration against current on-device layouts. In particular, the detector can distinguish a swipe away from a reel sent in a DM only when it can read the author.

## How it behaves

- **Blocked sections:** opening Reels, Shorts or Channels shows a wall. Get through it and that app's section stays open for 1, 5 or 15 minutes.
- **Wait wall:** leaving the wall restarts the minute.
- **AIME wall:** answers are integers from 000 to 999. A wrong answer, or asking for a different problem, locks the buttons for 10 seconds.
- **Instagram DMs:** chats are never blocked, and counts are never hidden in them. A reel opened from a chat plays, and swiping to another reel shows the wall.
- **Hidden counts:** on Android, the mask is a window that ignores touches, so the buttons under it keep working. A mask can lag slightly behind fast scrolling.
- **YouTube:** only the Shorts player and the Shorts tab trigger a wall. Long videos are never blocked, including ones with "Shorts" in the title or a Shorts shelf beneath them.
- **WeChat:** every Channels screen is blocked, including Channels videos sent in a chat. The exception for sent items applies only to Instagram.
- **Statistics:** each interrupted opening counts as one click prevented. Each correct AIME answer counts as one problem solved. Find the totals in the phone app or in the browser toolbar popup. Each app and browser keeps its own totals locally.

## Privacy

The Android app has no internet permission and reads only Instagram, YouTube and WeChat. It saves your settings and a small amount of navigation state, which holds a hash of a reel's author and never the name. The Safari and Chrome extensions run only on instagram.com and youtube.com and make no network requests of their own.

While iPhone screen monitoring is active, the capture can see everything on your display, including messages and anything you type. Tendere reads up to one frame every 1.5 seconds on the phone. Frames and recognized text stay in memory during the monitoring session, and Tendere sends nothing anywhere. You can stop monitoring from the system capture indicator or, on iOS 27, from Tendere.

## Android setup

Requires an Android phone running Android 9 or later. Building the app requires JDK 17 and the Android SDK (Android Studio includes both).

1. Build the app:

   ```sh
   cd android
   ./gradlew :app:assembleDebug
   ```

2. Move `android/app/build/outputs/apk/debug/app-debug.apk` to your phone by USB, Google Drive or email. Don't install the `fixture` app, which is a test app that pretends to be Instagram.
3. Open the file on your phone, and allow installs from that source when asked.
4. Open Tendere, tap **Open Accessibility settings**, find Tendere in the list, and turn it on. The menu's location varies by phone brand.
5. If Android says the setting is restricted, go to **Settings > Apps > Tendere**, tap ⋮, choose **Allow restricted settings**, and try step 4 again.
6. Choose wait or AIME, and turn on any counts you want hidden.

To test it, open Reels and check that you hit the wall. Then open a reel from a DM. It should play, and swiping to the next one should bring up the wall.

The in-app rules rely on the view ids and activity names these apps use today, and those change between app versions. If a block stops firing or fires in the wrong place, update `core/Detector.kt`.

Google Play restricts Accessibility Service use, so check its current policy before publishing there.

## Native iPhone setup

Use Xcode 27 or later, an iPhone on iOS 26.5 or later, and an Apple Developer Program team with the Family Controls development capability. Apple requires a separate [distribution entitlement](https://developer.apple.com/documentation/FamilyControls/requesting-the-family-controls-entitlement) for distribution.

1. Generate the Screen Time build with XcodeGen.

   ```sh
   cd ios
   xcodegen --spec project-native.yml
   open SpeedbumpNative.xcodeproj
   ```

2. Use your team and a unique bundle prefix in `Signing.xcconfig`. Sign all five targets with the same team. The app, broadcast extension, and shield action extension need the same App Group. The app, broadcast extension, and both shield extensions need Family Controls.
3. Run the **Speedbump** scheme on the iPhone. In Tendere, tap **Allow Screen Time access**, then **Choose Instagram**. Expand the Social category and select the individual Instagram app. Leave **Screen Time shields** on. To protect Shorts too, select the individual YouTube app in its own picker.
4. Tap **Start watching my screen** and allow full-display capture on iOS 27 or confirm the Tendere broadcast on iOS 26.5. The regular Instagram icon now opens Instagram normally. Remove any old Instagram-open Shortcuts automation from the standard build if you no longer need it.
5. Open the Instagram inbox and browse normally. Then open the Reels feed and wait for two screen samples. Tap **Open Tendere** on the system shield, finish the challenge and confirm Instagram opens. Check that Reels can trigger the shield again after the unlock expires. Also test **Leave app**, **Open Instagram inbox**, stopping screen monitoring, and disabling Reels while shielded. In YouTube, test Shorts and a regular video separately.

The inbox button uses Instagram's undocumented native deep link. If it stops working, go back and open Instagram from its icon. If a capture session is interrupted and a shield remains, open Tendere and tap **Go back** on the challenge, or turn off **Screen Time shields**.

In the official Instagram app, hide likes and shares using **Profile → menu → Like and share counts → Hide like & share counts**. iOS screen capture provides pixels for detection, while Screen Time provides a whole-app shield. Neither API can cover individual counters in another app. Tendere's follower and view filters are available in Safari.

## Standard iPhone setup

Requires a Mac with Xcode, an iPhone, a USB cable and an Apple ID. A free Apple ID works, but the app stops opening after 7 days until you press **Run** in Xcode again. Free accounts also limit how many apps and app IDs you can use, and each extension may count toward those limits. The wall in front of Instagram needs iOS 26 or later.

### Install the app

1. Generate and open the project:

   ```sh
   brew install xcodegen
   cd ios
   xcodegen
   open Speedbump.xcodeproj
   ```

2. In Xcode, add your Apple ID under **Settings > Accounts**.
3. Plug in your iPhone, tap **Trust** on the phone, and select it at the top of the Xcode window.
4. Click the blue **Speedbump** project in the left sidebar. Under **Signing & Capabilities**, choose your name as the Team for the `Speedbump`, `SpeedbumpExtension` and `SpeedbumpBroadcast` targets.
5. Press **Run**. If iOS asks for Developer Mode, turn it on under **Settings > Privacy & Security** and restart the phone.
6. If the app won't open, go to **Settings > General > VPN & Device Management** and trust your Apple ID.

If Xcode says the app's ID is taken, change `BUNDLE_PREFIX` in `ios/Signing.xcconfig` to something unique to you, then run `xcodegen` again in the `ios` folder. A free account may also reject App Groups, which has not been tested.

### Add the wall in front of Instagram

Apps can't create automations themselves, so this step is manual.

1. Open **Shortcuts**, tap **Automation**, then **+**.
2. Choose **App**, select Instagram, and leave **Is Opened** on.
3. Choose **Run Immediately**, and turn off **Notify When Run**.
4. Tap **New Blank Automation**, and add **Check Instagram with Tendere**.

Use the same app-open trigger and intent in the iOS 27 Shortcuts editor if the steps or button names differ.

The Messages button opens Safari through an undocumented `x-safari-https://` link, which could stop working in a future iOS update.

### Get Reels and Shorts alerts (optional)

1. In Tendere, tap **Allow notifications**, then **Start watching my screen**.
2. In **Settings > Notifications**, turn on **Screen Sharing** so alerts can appear during the broadcast.

The broadcast may need restarting after you lock your phone.

## Mac setup

The Mac app runs on macOS 14 or later and builds with Xcode 26 or later. Both browser extensions use the same wait timer, AIME problems, unlock durations, and Instagram options as the iPhone Safari extension. Set your preferences from the Tendere toolbar popup in each browser. The Mac app can close once the extensions are enabled.

The Mac build retains the `Speedbump.app` filename so existing unpacked Chrome installations can keep their extension ID and saved data.

1. With Xcode installed, build the app from the repository root.

   ```sh
   brew install xcodegen
   cd macos
   xcodegen
   xcodebuild -project Speedbump.xcodeproj -scheme Speedbump \
     -destination 'platform=macOS' -derivedDataPath build CODE_SIGN_IDENTITY=- build
   open build/Build/Products/Debug/Speedbump.app
   ```

2. **Safari.** For this local build, open **Safari → Settings → Advanced**, enable **Show features for web developers**, then enable **Allow unsigned extensions** under **Developer**. This setting resets after you quit Safari. In the Tendere Mac app, click **Open Safari Extensions**, enable Tendere, and allow it on instagram.com and youtube.com. If needed, open **Safari → Settings → Extensions** directly. [Apple’s Safari extension setup guide](https://developer.apple.com/documentation/safariservices/running-your-safari-web-extension)
3. **Chrome.** Click **Copy Extension Folder Path** in the Mac app. In Chrome, enter `chrome://extensions`, turn on **Developer mode**, and click **Load unpacked**. Press **Shift-Command-G**, paste the copied path, and select that folder. Keep the Mac app at the same location so Chrome can find the folder after restarting. You can also load the repository’s `WebExtension` folder directly. [Chrome’s unpacked extension setup guide](https://developer.chrome.com/docs/extensions/get-started/tutorial/hello-world)

Reload any open Instagram and YouTube tabs. Try a Reel and a Short in each browser. Check that a regular YouTube video and the Instagram inbox still open. For a shorter test of expiry, set **Stay open for** to one minute.

## Keep local installations updated

The updater runs on your Mac and watches this checkout. Saving source files or pulling commits into the checkout queues a new build for the affected platforms. Keep the checkout at the same path and leave the Mac running for updates. Pushes to GitHub reach the updater once you pull them into this checkout.

```sh
python3 tools/update.py --start
tail -f .speedbump-update/updater.log
```

This installs and updates `~/Applications/Speedbump.app` and keeps watching after you log back in. Chrome installations loaded from that app's bundled extension folder check for new builds about every 30 seconds while Chrome is running. Keep **Developer mode** on in Chrome. If you installed the older Chrome package, click **Reload** once at `chrome://extensions` to activate automatic reloads. Refresh any already-open Instagram or YouTube tabs in either browser, and keep Safari's local extension setting enabled as described in [Mac setup](#mac-setup).

To add mobile installs, finish Xcode signing or Android SDK setup and connect your devices. Use the physical iPhone identifier shown by `xcrun devicectl list devices` and the Android serial shown by `adb devices`. Choose `--ios-build native` if you use the Screen Time build. If you previously started the updater, stop it before changing its options.

```sh
python3 tools/update.py --stop
python3 tools/update.py --start --ios-device YOUR_IPHONE_ID --android-device YOUR_ANDROID_SERIAL
```

Omit the device flag for any platform you don't use. If a device is disconnected, the updater retries while the update is pending. The iPhone must be paired with this Mac, have Developer Mode enabled, and accept the signed build. Android must have USB debugging authorized and accept the same package and signing key as the installed build. Updates run through Xcode and ADB on your Mac, so you can keep your app data and avoid reinstalling from scratch.

Run `python3 tools/update.py` for a one-time sync or add `--watch` to keep it in the foreground. Use `--no-mac` to sync only mobile devices. Stop the login updater before running another sync in the same checkout.

## Safari on iPhone setup

The extension comes with the iPhone app, so install that first.

1. Go to **Settings > Apps > Safari > Extensions** (on older iOS, **Settings > Safari > Extensions**).
2. Turn on **Tendere**, and allow it on instagram.com and youtube.com.
3. In Safari, go to instagram.com and log in.
4. Tap the extensions icon in the address bar, then **Tendere**, and choose your wall type and which counts to hide.

To test it, check that instagram.com/reels and any YouTube Short show the wall, and that long YouTube videos don't. Your DMs should open normally, and any counts you hid should be gone.

## Tests

```sh
cd android && ./gradlew :app:testDebugUnitTest   # detection, DM rules, metrics, answers

cd ios/tests
npm i --no-save jsdom@22
node --test .                                    # shared browser URL rules and content script

cd ios && xcodegen
xcodebuild test -project Speedbump.xcodeproj -scheme Speedbump \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro'   # classifier, sent reels, OCR on drawn screens
```

`android/fixture` is a test-only app that borrows Instagram's package name, so the real service can be exercised on an emulator. Install it only on an emulator without the real Instagram, and never publish it.

## Math problems

The problems are original and written in the AIME's style. None is copied from a real contest, because the MAA holds the copyright on those papers. To add one, add the problem and a brute-force solver to `tools/problems_source.py`, then run:

```sh
python3 tools/build_problems.py
```

This computes every answer from its solver and writes the bundle each platform ships.
