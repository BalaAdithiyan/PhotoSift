# PhotoSift

A private Flutter gallery for Android 11+ and iOS 16+. Organize the photos you allow, compare similar shots and review a little at a time.

[Website](https://balaadithiyan.github.io/PhotoSift/) · [Download Android APK](https://github.com/BalaAdithiyan/PhotoSift/releases/download/preview-0.1.0/PhotoSift.apk) · [Android previews and checksums](https://github.com/BalaAdithiyan/PhotoSift/releases) · [Download source](https://github.com/BalaAdithiyan/PhotoSift/archive/refs/heads/main.zip) · [Privacy](PRIVACY.md)

**Preview software.** Start with a backed-up test album. Physical-device verification is pending. Changes made in the system library may propagate to other devices.

<img src="website/home.png" alt="Home screen with sample counts and smart collections" width="260"> <img src="website/review.png" alt="Daily review with a sample illustration" width="260">

## Explore

- Review the whole library, a month, a source, a filtered collection or 20 unreviewed photos. Swipe right to keep, left to queue, up to favorite or down to skip. Use the buttons for the same actions. Double tap to zoom.
- Undo in the session or restore individual photos in the tray. Only an explicit confirmation submits a batch of up to 100 to Android trash or Apple Photos. Review the system prompt carefully.
- Tap a photo to correct its estimated source. Android uses folder and owner hints when available. iOS uses albums, screenshot flags and filenames. Imported photos and camera photos can look identical.
- Heart a photo for local Favorites. Device favorites also stay out of cleanup. Long press to select several images, share or add a tag or album. Search by filename, label, source or ISO date.
- Keep the app open for the initial analysis. Scans resume on refresh. Low battery, limited permissions and unavailable originals can leave counts incomplete. Storage figures are estimates of image bytes, excluding paired video. Moving photos to trash may not free space immediately.
- SHA-256 groups identical accessible image resources. Edited renditions or Live Photo motion can differ. Visual suggestions use a 64-bit difference hash. Best Shot favors protected items, resolution, edge detail and exposure. OCR flags text-heavy pictures. All suggestions can be wrong.

## Install

**Android** — Download PhotoSift.apk and its matching checksum from [Releases](https://github.com/BalaAdithiyan/PhotoSift/releases). Compare the result of `sha256sum PhotoSift.apk` or PowerShell `Get-FileHash PhotoSift.apk` with the checksum. Open the verified APK and approve installation for that source if prompted. Revoke that permission afterward.

**iPhone** — On a Mac with Xcode, CocoaPods and Flutter 3.35.7, clone this project, run `flutter pub get`, then `cd ios && pod install && cd ..`. Open `ios/Runner.xcworkspace`. In Runner → Signing & Capabilities, select your team and set a unique bundle identifier. Select a connected iPhone with Developer Mode enabled and run from Xcode. No App Store or universally installable iOS package is provided.

## Develop

```sh
git clone https://github.com/BalaAdithiyan/PhotoSift.git
cd PhotoSift
flutter pub get
flutter analyze
flutter test
flutter run
```

Use JDK 17 with the Android SDK. Run `flutter test integration_test/app_test.dart` on a connected test device. CI compiles iOS without signing. Release signing uses a PKCS12 file at KEY_PATH and ANDROID_PASSWORD with the alias photosift. Forks should supply their own keys.

[Device checks](docs/TESTING.md) · [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [Changes](CHANGELOG.md) · [MIT license](LICENSE)

Third-party components retain their own licenses, including the bundled Google ML Kit recognizer on Android. See Settings → Open-source licenses for Flutter dependencies.
