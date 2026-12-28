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

This compiles `examples/alienpic/alienpic.aln` into `alienpic.ambc`, emits the Typed Alien-S app entry object (no Alien runtime) and `am_sdk_symbols_{ios,sim}_arm64.o` linked with `-Wl,-e,_alienpic_ios_main`, and packages 240 photos, 12 portraits and the AppIcon into `GeneratedResources/Assets.xcassets/`. Pass `--direct-arm64` to also emit a standalone device Mach-O object. If `build/alien` does not support Alien-S `extern-c`, set `S31A_ALIEN` to a compiler that does.

For AOT, set `ALIEN_TOUCH_EMBED_AOT=1` for the bundle builder and the install or archive script. Set `ALIENPIC_AOT_OBJECT` in `LocalSigning.xcconfig` or on the `xcodebuild` command line to the absolute path of `build/alienpic_module_ios_arm64.o` (device) or `build/alienpic_module_sim_arm64.o` (simulator). Leave it unset for bytecode builds. To omit unused bytecode from AOT, delete `GeneratedResources/alienpic.ambc` after bundling and use `--skip-bundle` or generate the project manually. `--skip-bundle` also keeps the previously built AOT entry object. The scripts otherwise rebuild the bundle and restore the file.

The app delegate is Typed Alien-S (`AlienPicApp/alienpic_launch.als`) and reaches `AlienPicNativeBridge` at run time via its `@objc(AlienPicNativeBridge)` runtime name. `AlienPic-Bridging-Header.h` remains because Swift still compiles `AlienPicNativeViews.swift` and `AMSwiftUIBridge.swift` against the C/ObjC host headers.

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
