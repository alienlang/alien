# AlienPic: Unified Cross-Platform Alien-UI Reference App

**AlienPic** is a single pure-Alien application (`examples/alienpic/alienpic.aln`, `AM_PROFILE_UI_V1`, `~9.7 KiB` gzip-9 / `19.6 KB` (`19,610 B`) raw AMBC) that runs identically across **iOS**, **Android**, and **Web** from the exact same bytecode, layout engine, and wire protocol:

- **10,000-photo virtualized `LazyList`** across 6 alien worlds (`Europa`, `Mars`, `Kepler`, `Pandora`, `Titan`, `Gliese`) with 240 bespoke alien photos (40 per world), 12 creator profile avatars, world filter chips, editorial native OS chrome/icon delegation (SF Symbols on iOS, Material 3 on Android, plus an iOS/Android shell toggle on Web), Cosmic Dark / Light theme switching, and smooth native-feel transitions across Web/Wasm, iOS, and Android
- **Instagram-style transient pinch-to-zoom** on feed cards (`AM_EV_PINCH`, focal-anchored fixed-point transform `[1.0x..4.0x]` with snappy spring snap-back and native `pan-y` vertical scrolling preserved)
- **Double-tap bouncy heart burst** (`AM_EV_DOUBLE_TAP` + `AM_ANIM_CURVE_SPRING_BOUNCY` + haptic + auto-fade timer)
- **Pull-to-refresh & header Refresh** (`AM_EV_REFRESH` + timer sync)
- **Full-screen Photo Page (`AM_PRES_NAV` + `ScrollView`)** featuring:
  - Persistent zoom/pan/double-tap Lightbox (`AM_EV_PINCH` + `AM_EV_PAN` + `AM_EV_DOUBLE_TAP` + `Reset`)
  - Like toggle plus **4 interactive reactions** (`Alien`, `Fire`, `Rocket`, `Haha`), live comment composer (`TEXT_FIELD` + `Post`), and comments with clickable commenter avatars/handles
  - Embedded **`AM_VIEW_NATIVE` (`alienpic.world_card`)** bridged to native **SwiftUI** on iOS, **Jetpack Compose** on Android, and native **DOM** on Web, emitting `AM_EV_NATIVE_EVENT` bookmark toggles back into Alien `State`
  - Separate `TAP`-only **`Share`** (`native.share`) and **`Copy Link`** (`native.clipboard`) buttons emitting `AM_EFF_NATIVE` effects
- **Full-screen Profile Page (`AM_PRES_NAV`)** opened from any creator avatar/handle in the feed, photo page, or comments, with 12 circular creator avatars, bio, live `Follow`/`Following` toggle, and a creator-filtered virtualized feed

## 1. Build Static Web & GitHub Pages PWA Bundle

```sh
./build/alien-run --lib-dir lib examples/alienpic/build_web.aln --out-dir dist/alienpic
```

Produces a self-contained static site (`index.html` with strict Profile B `<meta>` CSP, `manifest.webmanifest`, SHA-256 content-verified `sw.js` precaching the immutable `./v/<bundleSha12>/...` core runtime files including `alien_touch_core.wasm` + Direct Wasm32 AOT v3 `alienpic.aot.wasm` (`12.4 KiB` / `12,702 B` gz9, `75.9 KiB` / `77,681 B` total cold shell) and zero-dependency ES host modules, plus immutable content-hashed `./media/<mediaSha12>/` assets containing 240 `photo_0..239.jpg` alien photos (40 unique photos per world) and 12 `avatar_0..11.jpg` creator profile portraits loaded on demand). Serve `dist/alienpic/` from any static host (including GitHub Pages) with zero server backend and zero `SharedArrayBuffer` headers required.

Verify end-to-end with Alien + Node:

```sh
./build/alien-run --lib-dir lib tests/web/alienpic_e2e_test.aln dist/alienpic
```

## 2. Build & Install Native iOS App on Your iPhone (UIKit + SwiftUI)

See [`ios/README.md`](ios/README.md) for the complete personal Apple Developer Team signing workflow:

```sh
cp examples/alienpic/ios/LocalSigning.xcconfig.example examples/alienpic/ios/LocalSigning.xcconfig
# Set your personal DEVELOPMENT_TEAM and PRODUCT_BUNDLE_IDENTIFIER (gitignored)
./examples/alienpic/ios/install_iphone.aln
```

## 3. Native Android Host (Views + Compose Bridge)

Android hosts (`ext/touch/android/`: `AlienTouchHost`, `AlienViewReconciler`, `AlienNativeRegistries`, and the opt-in `ext/touch/android/compose/AlienComposeBridge.kt`) can run the same app via Direct ARM64 AOT or `alienpic.ambc` (`./examples/alienpic/android/build_android_bundle.aln`) by bundling `examples/alienpic/assets/photos/<world>/photo_0..239.jpg` (photo `i` is in the folder of world `i % 6`, see [`assets/photo_paths.aln`](assets/photo_paths.aln)) and `examples/alienpic/assets/avatars/avatar_0..11.jpg` into `res/drawable/`.

## 4. Zero-Server Full-Stack Web Playground (Web · DB · Warehouse · ML)

Launch the live GitHub Pages deployment at **[https://alienlang.github.io/alien/playground/](https://alienlang.github.io/alien/playground/)** or see [`playground/README.md`](playground/README.md) to build the static in-browser IDE hosting **Alien-UI + AlienWeb + AlienDB + AlienDW + Alien-ML + AlienAI Mini-GPT** in WebAssembly with zero backend server:

```sh
./build/alien-run --lib-dir lib examples/alienpic/playground/build_playground.aln --out-dir dist/alienpic-playground
./build/alien-run --lib-dir lib tests/web/alienpic_playground_e2e_test.aln dist/alienpic-playground
```

## 5. Multi-Platform Universal AlienMVC + AlienDB Reference (`examples/alienpic/mvc/`)

To see AlienPic sharing **one pure AlienMVC schema** ([`mvc/alienpic_schema.aln`](mvc/alienpic_schema.aln)) and **one checked AlienDB store** ([`mvc/alienpic_store.aln`](mvc/alienpic_store.aln)) across **Web SSR/REST/SyncBroker**, **AlienTouch (`AM_PROFILE_UI_V1`)**, **Native Desktop (`DiskDb` + `DisplayList` PNG)**, and **AlienOS (2-domain capability isolation + compositor IPC)**, see [`examples/alienpic/mvc/README.md`](mvc/README.md), the **[Alien App Builder Guide](../../docs/app-builder.md)**, and the **[AlienMVC User Guide](../../docs/mvc.md)**.

```sh
./build/alien --lib-dir lib --lib-dir examples/alienpic --call main --file examples/alienpic/mvc/test_universal_alienpic.aln --out-elf /tmp/ap_e2e && /tmp/ap_e2e
```

## 4. AlienPic Studio (Opt-In Companion Mobile Pillar Bridges)

See [`studio/README.md`](studio/README.md) for the opt-in **AlienPic Studio** showcase connecting `touch.bridges` (`touch.bridge.{ml,audio,media,db}.v1`) to live `ext/ml_mobile/` bit-exact quantization and dot-product kernels with zero core `lib/touch` bloat.
