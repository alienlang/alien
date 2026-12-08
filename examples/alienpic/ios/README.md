# AlienPic Native iOS App (UIKit + SwiftUI Bridge)

Build, sign, and install **AlienPic** onto a physical iPhone (or Apple Silicon iOS Simulator) using your personal Apple Developer account.

## Prerequisites (macOS)

- Xcode 16+ with iOS 17+ SDK (`xcode-select -p`)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`), or open the generated `.xcodeproj` directly in Xcode
- Your personal Apple Developer account signed in under **Xcode → Settings → Accounts**
- iPhone paired over USB or Wi-Fi with **Settings → Privacy & Security → Developer Mode** enabled

## One-Time Local Signing Setup (Never Committed to Git)

```sh
cp examples/alienpic/ios/LocalSigning.xcconfig.example examples/alienpic/ios/LocalSigning.xcconfig
# Edit LocalSigning.xcconfig and set your personal DEVELOPMENT_TEAM and PRODUCT_BUNDLE_IDENTIFIER
```

`LocalSigning.xcconfig`, `ExportOptions.plist`, `*.mobileprovision`, `*.p12`, and `build/` are gitignored so personal signing credentials never enter version control.

## 1. Emit Bytecode & Generate Photo Artwork

From the repository root:

```sh
./examples/alienpic/ios/build_ios_bundle.aln
```

This compiles `examples/alienpic/alienpic.aln` into `alienpic.ambc` and packages `photo_0.jpg .. photo_239.jpg` (40 per world), `avatar_0.jpg .. avatar_11.jpg` (12 creator profile portraits), and the `1024x1024` AppIcon into `GeneratedResources/Assets.xcassets/`. Pass `--direct-arm64` to also emit a zero-clang Direct ARM64 Mach-O object.

## 2. Build, Sign & Install Directly to Your iPhone

```sh
./examples/alienpic/ios/install_iphone.aln
# Optional: specify a device identifier or name from `xcrun devicectl list devices`
# ./examples/alienpic/ios/install_iphone.aln --device "<DEVICE_NAME>"
```

Installs the signed Release app onto your connected/Wi-Fi iPhone via `xcrun devicectl device install app`. Install lifetime is governed by your active personal Apple Developer certificate and provisioning profile.

## 3. Archive, Export & Upload to TestFlight (Optional)

```sh
cp examples/alienpic/ios/ExportOptions.plist.example examples/alienpic/ios/ExportOptions.plist
# Edit ExportOptions.plist with your personal teamID

# Archive and export a signed .ipa locally:
./examples/alienpic/ios/archive_and_export_ipa.aln

# Or archive and upload directly to App Store Connect / TestFlight:
./examples/alienpic/ios/archive_and_export_ipa.aln --upload-testflight
```

You can also open the resulting `.xcarchive` in **Xcode Organizer** or **Apple Transporter** to distribute to TestFlight.
