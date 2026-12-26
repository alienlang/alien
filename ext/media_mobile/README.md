# Alien Mobile Media SDK (`ext/media_mobile/`)

Embeddable C11, Apple (iOS/macOS), Android 15, and zero-import Web/Wasm32 SDK for Alien Mobile Media.

## Profiles

- **Decode-only (`AMM_PROFILE=0`, default):** PNG, WebP (lossless, VP8 lossy, animated), JPEG, GIF, BMP decoding plus unified EXIF orientation and lossless D4 auto-orient. Zero transitive dependency on encoders or camera-pipeline modules.
- **Full (`AMM_PROFILE=1`):** Adds PNG, WebP lossless, WebP VP8 lossy, and Baseline JPEG encoding, NV21 camera grading, header-only container probing (`amm_probe`), stored-orientation region decoding (`amm_decode_region`, supporting PNG and single-scan `SOF0`/`SOF1` JPEG), aspect-preserving thumbnail decoding (`amm_decode_thumbnail`), and ICC/EXIF/XMP metadata extraction (`amm_extract_meta`).

## Swift, Kotlin & Web/TypeScript SDK Wrappers

- **Apple Swift (`ext/media_mobile/ios/Sources/AlienMedia/AlienMedia.swift`):**
  - `AlienMedia.probe(_ data: Data) throws -> AlienMediaProbe` (header-only probe returning `format`, `width`, `height`, `channels`, `bitDepth`, `interlaced`, `progressive`, and `orientation`).
  - `AlienMedia.decodeRegion(_ data: Data, x: Int, y: Int, width: Int, height: Int, limits: AmmLimits? = nil) throws -> AlienDecodedImage` (stored-orientation ROI decode for PNG and single-scan `SOF0`/`SOF1` JPEG with unconditional `amm_image_free`).
  - `AlienMedia.decodeThumbnail(_ data: Data, maxWidth: Int, maxHeight: Int, limits: AmmLimits? = nil) throws -> AlienDecodedImage` (aspect-preserving, no-upscale thumbnail decode with optional EXIF D4 auto-orient).
  - `AlienMedia.extractMeta(_ data: Data) throws -> AlienMediaMeta` (raw `icc`, normalized TIFF `exif`, and NUL-free UTF-8 `xmp` `Data?` with unconditional `amm_meta_free`, plus typed helpers `hasIcc`, `hasExif`, `hasXmp`, `totalBytes`, `xmpString`, and `exifOrientation`).
  - `AlienMediaError.profileDisabled` maps `AMM_ERR_PROFILE_DISABLED` (7) when called against an `AMM_PROFILE=0` binary.
- **Android Kotlin / zero-pin JNI (`ext/media_mobile/android/kotlin/AlienMedia.kt` + `jni/amm_jni.c`):**
  - `AlienMedia.probe(data: ByteArray): ProbeInfo` via `nativeProbe` (zero-pin `GetByteArrayRegion` + `SetIntArrayRegion`).
  - `AlienMedia.decodeRegion(data: ByteArray, x: Int, y: Int, width: Int, height: Int): DecodedImage` via `nativeDecodeRegion` (stored-orientation ROI decode for PNG and single-scan `SOF0`/`SOF1` JPEG).
  - `AlienMedia.decodeThumbnail(data: ByteArray, maxWidth: Int, maxHeight: Int, autoOrient: Boolean = true): DecodedImage` via `nativeDecodeThumbnail` (aspect-preserving thumbnail decode with zero-pin JNI).
  - `AlienMedia.extractMeta(data: ByteArray): MediaMeta` via `nativeExtractMeta` (returns `icc`, `exif`, `xmp` `ByteArray?` slots via `NewObjectArray` + `NewByteArray` + `SetByteArrayRegion` with unconditional `amm_meta_free`, plus typed helpers `hasIcc`, `hasExif`, `hasXmp`, `totalBytes`, and `xmpUtf8OrNull()`).
- **Web / TypeScript (`ext/media_mobile/web/index.mjs`, `index.d.ts`, `index.d.mts`):**
  - `sdk.probe(data)`, `sdk.decodeRegion(data, rx, ry, rw, rh)`, `sdk.decodeThumbnail(data, maxW, maxH, { autoOrient })`, and `sdk.extractMeta(data)` (returning `{ icc, exif, xmp, hasIcc, hasExif, hasXmp, totalBytes, xmpText }`).

## Frozen Error Codes (`AmmError`)

- `0` (`AMM_OK`): Success.
- `1` (`AMM_ERR_INVALID_ARG`): Invalid pointer, span, struct size, scalar, or overlapping buffer.
- `2` (`AMM_ERR_UNSUPPORTED_FORMAT`): Unknown or unsupported container format.
- `3` (`AMM_ERR_LIMIT_EXCEEDED`): Dimension, pixel, byte, frame, input, or output limit exceeded.
- `4` (`AMM_ERR_CORRUPT_INPUT`): Malformed container, EXIF, or codec bitstream.
- `5` (`AMM_ERR_OOM`): Output allocation failure.
- `6` (`AMM_ERR_ENCODE_FAILED`): Encoder failure.
- `7` (`AMM_ERR_PROFILE_DISABLED`): Operation unavailable in `AMM_PROFILE=0` decode-only build.
- `8` (`AMM_ERR_TRAPPED`): Recoverable runtime trap; runtime is latched fail-closed for the process lifetime (no re-init; call `amm_shutdown()` only to release resources).
- `9` (`AMM_ERR_SHUTDOWN`): Runtime has been shut down or disposed.

## Building

Run these from the repository root. `tests/media/sdk_build_test.aln` runs the native C11 commands exactly as written.

- **Requirements:** `amm_core.c` needs a 64-bit little-endian target. Other targets stop at a compile-time `_Static_assert` or `#error`.
- **Generated headers:** `amm_leaf_s.h` and `amm_native.h` are private to the build. Keep them in a build directory. Your app needs only `ext/media_mobile/core/amm_core.h`.
- **Other targets:** replace `x86-64-linux` in both `build/alien` commands with your target, such as `aarch64-linux` or `aarch64-apple-darwin`. `gcc` must compile for the same target.

Native C11, decode-only, with your code in `app.c`:

```sh
mkdir -p build/media_sdk/decode
build/alien --alien-s --hidden --target x86-64-linux -O2 --verify-ir --caps none --file lib/media_core_leaf_s.aln \
  --emit-header build/media_sdk/decode/amm_leaf_s.h --out-obj build/media_sdk/decode/amm_core_leaf_s.o
build/alien --lib-dir lib --lib --target x86-64-linux --strict-types --strict-c-abi --lib-prefix amm_ \
  --file lib/media_ffi_decode_native.aln --emit-header build/media_sdk/decode/amm_native.h --out-obj build/media_sdk/decode/amm_native.o
gcc -std=c11 -O2 -Wall -Wextra -Werror -Wpedantic -DAMM_PROFILE=0 -Iext/media_mobile/core -Ibuild/media_sdk/decode \
  -c ext/media_mobile/core/amm_core.c -o build/media_sdk/decode/amm_core.o
ar rcs build/media_sdk/decode/libalien_media.a build/media_sdk/decode/amm_core.o build/media_sdk/decode/amm_core_leaf_s.o build/media_sdk/decode/amm_native.o
gcc -std=c11 -Iext/media_mobile/core app.c build/media_sdk/decode/libalien_media.a -lpthread -lm -o app
```

Native C11, full profile, with your code in `app.c`:

```sh
mkdir -p build/media_sdk/full
build/alien --alien-s --hidden --target x86-64-linux -O2 --verify-ir --caps none --file lib/media_core_leaf_s.aln \
  --emit-header build/media_sdk/full/amm_leaf_s.h --out-obj build/media_sdk/full/amm_core_leaf_s.o
build/alien --lib-dir lib --lib --target x86-64-linux --strict-types --strict-c-abi --lib-prefix amm_ \
  --file lib/media_ffi_full_native.aln --emit-header build/media_sdk/full/amm_native.h --out-obj build/media_sdk/full/amm_native.o
gcc -std=c11 -O2 -Wall -Wextra -Werror -Wpedantic -DAMM_PROFILE=1 -Iext/media_mobile/core -Ibuild/media_sdk/full \
  -c ext/media_mobile/core/amm_core.c -o build/media_sdk/full/amm_core.o
ar rcs build/media_sdk/full/libalien_media.a build/media_sdk/full/amm_core.o build/media_sdk/full/amm_core_leaf_s.o build/media_sdk/full/amm_native.o
gcc -std=c11 -Iext/media_mobile/core app.c build/media_sdk/full/libalien_media.a -lpthread -lm -o app
```

Other targets:

- **Apple XCFramework (3 arm64 slices):** `./ext/media_mobile/ios/build_xcframework.aln` (decode-only) or `./ext/media_mobile/ios/build_xcframework.aln full` (`AMM_PROFILE=1`; prints `[SKIP]` off macOS or without Xcode).
- **Android 15 (16 KiB-aligned JNI `.so`):** `./ext/media_mobile/android/build_aar.aln` (decode-only) or `./ext/media_mobile/android/build_aar.aln full` (`AMM_PROFILE=1`; prints `[SKIP]` without Android NDK).
- **Web / Wasm32 (zero-import):** `./ext/media_mobile/web/build_web.aln <out_dir>` and `./tests/media/web_sdk_suite.aln <out_dir>`.
  - **Build flag note (`--wasm-strip --wasm-compact`):** Release Wasm32 artifacts use `--wasm-strip --wasm-compact` (192 KiB Wasm shadow stack, verified on Node + Bun via `tests/media/web_sdk_suite.aln` and 1080p VP8/JPEG/PNG/WebP-LL decode & encode stress after eliminating macro-unrolled VP8 stack frames; `--wasm-no-eh` is omitted because `xa-try` traps require Wasm EH). Measured sizes reported by `build_web.aln` are `433,178 B` raw / `183,203 B` `gzip -9n` for decode-only and `809,864 B` raw / `337,942 B` `gzip -9n` for full.
  - **Live Wasm linear-memory OOB contract:** Static invalid spans (`ptr == 0`, `len <= 0`, `ptr + len > 2^32 - 1`, overlapping buffers) return `-1` (`-AMM_ERR_INVALID_ARG`). Spans that pass static range checks but exceed live `memory.size` fail closed via `rt_ffi_ptr_add_raw` -> `export-c` `0` recoverable trap sentinel BEFORE any read or write occurs (because `wasm32-web` forbids `!try` and exposes no user-level `memory.size` builtin), and `AlienMediaWasm` poisons and discards the instance on any `0` sentinel.
