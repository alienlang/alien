# Alien Mobile Media SDK (`ext/media_mobile/`)

Embeddable C11, Apple (iOS/macOS), Android 15, and zero-import Web/Wasm32 SDK for Alien Mobile Media.

## Profiles

- **Decode-only (`AMM_PROFILE=0`, default):** PNG, WebP (lossless, VP8 lossy, animated), JPEG, GIF, BMP decoding plus unified EXIF orientation and lossless D4 auto-orient. Zero transitive dependency on encoders or camera-pipeline modules.
- **Full (`AMM_PROFILE=1`):** Adds PNG, WebP lossless, WebP VP8 lossy, and Baseline JPEG encoding, NV21 camera grading, header-only container probing (`amm_probe`), stored-orientation region decoding (`amm_decode_region`, supporting PNG and single-scan `SOF0`/`SOF1` JPEG), aspect-preserving thumbnail decoding (`amm_decode_thumbnail`), and ICC/EXIF/XMP metadata extraction (`amm_extract_meta`).

## Phone photo thumbnails

With default limits, baseline JPEG gives 256 px and 512 px thumbnails in the
12 MP and 48 MP tests for 4:2:0 with EXIF orientation, grouped 4:4:4
(`1x2, 1x2, 1x2`), and grouped 4:2:2 (`2x2, 1x2, 1x2`). Ordinary baseline
4:4:4 (`1x1, 1x1, 1x1`) works in the 12 MP control. Baseline 4:2:2 with
`2x1, 1x1, 1x1` factors can also use scaled decoding. Progressive JPEG, WebP files
and PNG files that are not interlaced are decoded row by row and work at both sizes. HEIC is
unsupported.

All 38 requests of the thumbnail test work with the default limits. Larger files, and
interlaced PNGs of these sizes, can still report `AMM_ERR_LIMIT_EXCEEDED`. For those,
try a full decode and resize the pixels.

- **C11 and Swift** use native full-decode defaults of 16,777,216 pixels and
  64 MiB. The 12 MP progressive JPEG fixture requires a higher `max_bytes`
  (80,000,000 works). For 48 MP, raise both `max_pixels` and `max_bytes` in
  `AmmLimits` when calling C11 `amm_decode` or Swift `AlienMedia.decode`.
  A full WebP decode is capped at 33,554,432 pixels whatever limits you pass.
  Use a platform decoder for 48 MP WebP.
- **Web** needs higher decode limits and a larger constructor `outCap` for a
  12 MP image. The default 16 MiB output buffer stays fixed through
  `decode()`. Use tight exchange buffers as in the
  [tested example](../../docs/media.md#full-decode-in-the-web-sdk). Use a native
  or platform decoder for 48 MP full rasters and for PNGs that hit the Wasm
  module's 256 MiB linear-memory limit.
- **Kotlin** uses native defaults and its decode API has no limits argument.
  Use a platform decoder for files that exceed those limits or a codec ceiling.

## Swift, Kotlin & Web/TypeScript SDK Wrappers

- **Apple Swift (`ext/media_mobile/ios/Sources/AlienMedia/AlienMedia.swift`):**
  - `AlienMedia.probe(_ data: Data) throws -> AlienMediaProbe` (header-only probe returning `format`, `width`, `height`, `channels`, `bitDepth`, `interlaced`, `progressive`, and `orientation`).
  - `AlienMedia.decodeRegion(_ data: Data, x: Int, y: Int, width: Int, height: Int, limits: AmmLimits? = nil) throws -> AlienDecodedImage` (stored-orientation ROI decode for PNG and single-scan `SOF0`/`SOF1` JPEG with unconditional `amm_image_free`).
  - `AlienMedia.decodeThumbnail` accepts `preferEmbeddedPreview` in the overload that also returns `source`.
  - `AlienMedia.extractMeta(_ data: Data) throws -> AlienMediaMeta` (raw `icc`, normalized TIFF `exif`, and NUL-free UTF-8 `xmp` `Data?` with unconditional `amm_meta_free`, plus typed helpers `hasIcc`, `hasExif`, `hasXmp`, `totalBytes`, `xmpString`, and `exifOrientation`).
  - `AlienMediaError.profileDisabled` maps `AMM_ERR_PROFILE_DISABLED` (7) when called against an `AMM_PROFILE=0` binary.
- **Android Kotlin / zero-pin JNI (`ext/media_mobile/android/kotlin/AlienMedia.kt` + `lib/media_mods/media_jni.aln`):**
  - The bridge is Alien code inside the one media library. Each Java thread that calls it stays attached to the runtime until it exits.
  - `AlienMedia.shutdown()` stops the worker and frees its heap. This is irreversible for the lifetime of the process: about 0.4 MB of runtime state stays loaded, and the library never unloads. Loading the library again with `dlclose` and `dlopen` returns the same stopped runtime, and decodes fail with `amm_error=9`.
  - When the runtime could not run a call (out of memory or stack), `shutdown()` returns `8` (`AMM_ERR_TRAPPED`) and stops nothing. The other nine methods throw an `IllegalStateException` that starts with `amm_error=8:`. This can also happen on a thread that is already attached.
  - `AlienMedia.probe(data: ByteArray): ProbeInfo` via `nativeProbe` (zero-pin `GetByteArrayRegion` + `SetIntArrayRegion`).
  - `AlienMedia.decodeRegion(data: ByteArray, x: Int, y: Int, width: Int, height: Int): DecodedImage` via `nativeDecodeRegion` (stored-orientation ROI decode for PNG and single-scan `SOF0`/`SOF1` JPEG).
  - `AlienMedia.decodeThumbnail` accepts `preferEmbeddedPreview` in the overload that returns a `Thumbnail` with its source.
  - `AlienMedia.extractMeta(data: ByteArray): MediaMeta` via `nativeExtractMeta` (returns `icc`, `exif`, `xmp` `ByteArray?` slots via `NewObjectArray` + `NewByteArray` + `SetByteArrayRegion` with unconditional `amm_meta_free`, plus typed helpers `hasIcc`, `hasExif`, `hasXmp`, `totalBytes`, and `xmpUtf8OrNull()`).
- **Web / TypeScript (`ext/media_mobile/web/index.mjs`, `index.d.ts`, `index.d.mts`):**
  - `sdk.probe(data)`, `sdk.decodeRegion(data, rx, ry, rw, rh)`, `sdk.decodeThumbnail(data, maxW, maxH, { autoOrient, preferEmbeddedPreview })` (thumbnail result includes `source`), and `sdk.extractMeta(data)` (returning `{ icc, exif, xmp, hasIcc, hasExif, hasXmp, totalBytes, xmpText }`).

Preview selection defaults to off. Embedded previews can show older or different content than the main image.

## Frozen Error Codes (`AmmError`)

- `0` (`AMM_OK`): Success.
- `1` (`AMM_ERR_INVALID_ARG`): Invalid pointer, span, struct size, scalar, or overlapping buffer.
- `2` (`AMM_ERR_UNSUPPORTED_FORMAT`): Unknown or unsupported container format.
- `3` (`AMM_ERR_LIMIT_EXCEEDED`): Dimension, pixel, byte, frame, input, output, working-memory, or work limit exceeded.
- `4` (`AMM_ERR_CORRUPT_INPUT`): Malformed container, EXIF, or codec bitstream.
- `5` (`AMM_ERR_OOM`): Output allocation failure.
- `6` (`AMM_ERR_ENCODE_FAILED`): Encoder failure.
- `7` (`AMM_ERR_PROFILE_DISABLED`): Operation unavailable in `AMM_PROFILE=0` decode-only build.
- `8` (`AMM_ERR_TRAPPED`): Recoverable runtime trap; runtime is latched fail-closed for the process lifetime (no re-init; call `amm_shutdown()` only to release resources).
- `9` (`AMM_ERR_SHUTDOWN`): Runtime has been shut down or disposed.

## Building

Run these from the repository root. `tests/media/sdk_build_test.aln` runs the native C11 commands exactly as written.

- **Requirements:** the SDK needs a 64-bit little-endian target. The generated `amm_core.h` stops a big-endian build at its `#error`, and the host builder refuses targets it doesn't know.
- **Generated header:** the checkout holds no C source or header. `core/emit_amm_core.aln` writes the public `amm_core.h` into the build directory, and your app needs only that file, so ship it beside the library you distribute. The SDK itself compiles no C, so the build generates no private headers.
- **Exported names:** the functions of `amm_core.h` come from the leaf and host objects, where they have default visibility even with `--hidden`.
  The `amm_alien_*`, `amm_native_*` and `amm_profile_level` functions of the engine object have it too. If you link the SDK into a shared library that must not export the others, tell the linker:
  - **Linux and Android (GNU ld, LLD):** pass a version script that names your own exports and ends in `local: *;`, with
    `-Wl,--version-script=FILE`. `android/build_aar.aln` does this and exports only `Java_dev_alien_media_*`.
  - **macOS and iOS (Apple ld):** there are no version scripts. List your own exports in a file for `-Wl,-exported_symbols_list,FILE`, or the
    names to hide in one for `-Wl,-unexported_symbols_list,FILE`. Both take one name per line with its leading underscore, such as
    `_amm_image_init`, and accept `*`. `ios/build_xcframework.aln` passes only `-unexported_symbol _amm_s_*`, which hides the internal
    leaves when it merges them with the host. All the names above stay visible in its static library, so a framework that embeds it
    needs such a list.
- **Other targets:** replace `x86-64-linux` in the three Alien commands with your target, such as `aarch64-linux` or `aarch64-apple-darwin`. `gcc` must compile for the same target.

Native C11, decode-only, with your code in `app.c`:

```sh
mkdir -p build/media_sdk/decode
build/alien-run ext/media_mobile/core/emit_amm_core.aln build/media_sdk/decode/amm_core.h
build/alien --alien-s --hidden --target x86-64-linux -O2 --allow-extern-c --verify-ir --caps none --file ext/media_mobile/core/amm_core_leaf_s.als \
  --out-obj build/media_sdk/decode/amm_core_leaf_s.o
build/alien-run --lib-dir lib ext/media_mobile/core/build_host.aln x86-64-linux 0 prod build/media_sdk/decode/amm_core_host_s.o -O2
build/alien --lib-dir lib --lib --target x86-64-linux --strict-types --strict-c-abi --lib-prefix amm_ \
  --file lib/media_mods/media_ffi_decode_native.aln --out-obj build/media_sdk/decode/amm_native.o
ar rcs build/media_sdk/decode/libalien_media.a build/media_sdk/decode/amm_core_host_s.o build/media_sdk/decode/amm_core_leaf_s.o build/media_sdk/decode/amm_native.o
gcc -std=c11 -Ibuild/media_sdk/decode app.c build/media_sdk/decode/libalien_media.a -lpthread -lm -o app
```

Native C11, full profile, with your code in `app.c`:

```sh
mkdir -p build/media_sdk/full
build/alien-run ext/media_mobile/core/emit_amm_core.aln build/media_sdk/full/amm_core.h
build/alien --alien-s --hidden --target x86-64-linux -O2 --allow-extern-c --verify-ir --caps none --file ext/media_mobile/core/amm_core_leaf_s.als \
  --out-obj build/media_sdk/full/amm_core_leaf_s.o
build/alien-run --lib-dir lib ext/media_mobile/core/build_host.aln x86-64-linux 1 prod build/media_sdk/full/amm_core_host_s.o -O2
build/alien --lib-dir lib --lib --target x86-64-linux --strict-types --strict-c-abi --lib-prefix amm_ \
  --file lib/media_mods/media_ffi_full_native.aln --out-obj build/media_sdk/full/amm_native.o
ar rcs build/media_sdk/full/libalien_media.a build/media_sdk/full/amm_core_host_s.o build/media_sdk/full/amm_core_leaf_s.o build/media_sdk/full/amm_native.o
gcc -std=c11 -Ibuild/media_sdk/full app.c build/media_sdk/full/libalien_media.a -lpthread -lm -o app
```

Other targets:

- **Apple XCFramework (3 arm64 slices):** `./ext/media_mobile/ios/build_xcframework.aln` (decode-only) or `./ext/media_mobile/ios/build_xcframework.aln full` (`AMM_PROFILE=1`; prints `[SKIP]` off macOS or without Xcode).
- **Android 15 (16 KiB-aligned JNI `.so`):** `./ext/media_mobile/android/build_aar.aln` (decode-only) or `./ext/media_mobile/android/build_aar.aln full` (`AMM_PROFILE=1`; prints `[SKIP]` without Android NDK).
  - **R8 rules:** an app that compiles `AlienMedia.kt` itself and shrinks its release build must list [`consumer-rules.pro`](android/consumer-rules.pro) in `proguardFiles`. For an AAR, put `android/build/proguard.txt` beside `classes.jar`, as `proguard.txt`.
- **Web / Wasm32 (zero-import):** `./ext/media_mobile/web/build_web.aln <out_dir>` and `./tests/media/web_sdk_suite.aln <out_dir>`.
  - **Build flags (`--wasm-strip --wasm-compact`):** Release modules use a 192 KiB Wasm shadow stack, exercised by the SDK suite with 1080p VP8, JPEG, PNG, and WebP lossless encode and decode cases. Recoverable `xa-try` traps require Wasm EH. `build_web.aln` prints raw and `gzip -9n` sizes for both profiles.
  - **Live Wasm linear-memory OOB contract:** Static invalid spans (`ptr == 0`, `len <= 0`, `ptr + len > 2^32 - 1`, overlapping buffers) return `-1` (`-AMM_ERR_INVALID_ARG`). Spans that pass static range checks but exceed live `memory.size` fail closed via `rt_ffi_ptr_add_raw` -> `export-c` `0` recoverable trap sentinel BEFORE any read or write occurs (because `wasm32-web` forbids `!try` and exposes no user-level `memory.size` builtin), and `AlienMediaWasm` poisons and discards the instance on any `0` sentinel. The one exception is a heap filled by earlier calls: that call runs again, once, in a new instance (see [Media](../../docs/media.md)).

### Allocation failure and unloading
A host allocation failure still goes through argument admission on the stack. An invalid call therefore keeps its validation error and its exact output rules, including the overlapping output that admission mustn't touch, while a call that would have run returns `AMM_ERR_OOM` with the output a worker failure would leave. Encode takes that same path when its argument vector can't be allocated, and the SDK itself makes no further heap allocation on that cold-thread fallback. The context is static, admission compares the diagnostic against the known rows byte for byte on the stack, and the thread-local slot carries the exact row. If key creation fails, or the platform's `pthread_setspecific` still can't allocate its own thread-specific storage, as some C libraries do for second-level blocks, the fallback publishes the immutable row in the static context so the error text survives. That one fallback slot is process-wide rather than per-thread, and a later shutdown clears it. Shutdown drains the worker even when the calling thread can't allocate its error text.

Each diagnostic buffer belongs to the one thread its pthread key holds it for, and nothing looks it up by a recyclable thread identity. Cold slots count as owners too, so retirement can't delete the key before a thread has had its chance to read a diagnostic it just produced. The destructor unlinks a buffer under a mutex of its own and frees it through the same `free` that matches `calloc`, which means a custom allocator has to provide that matched pair and outlive every thread that called the SDK. Shutdown reclaims the calling thread's node and marks the key retired. Retirement claims a deleting state before it calls `pthread_key_delete`, so no caller can create or read a replacement while deletion is in flight, and a deletion failure restores the live state instead of discarding ownership. If other threads still own diagnostics, the last one out makes that claim from its destructor, without freeing live threads' buffers from under them. A command after shutdown may create the key again, and retirement deletes that one too once its last buffer and cold slot go. `amm_last_error()` creates nothing at all.

`amm_last_error()` returns a borrowed pointer. It's valid only until the next `amm_*` call on the calling thread, `amm_shutdown()` on that thread, or thread exit, so copy the text first if you need it across any of those boundaries. Shutdown reclaims the calling thread's diagnostic buffer and invalidates pointers returned earlier on that thread. Call `amm_last_error()` again after shutdown to read the shutdown diagnostic.

- **Before unloading:** stop calling `amm_*`, then join or otherwise quiesce past thread exit every other thread that called the SDK. Only then call `amm_shutdown()`, copy the diagnostic if you need it, and call `dlclose()`. The destructor is library code, so a caller thread that's still exiting isn't part of the supported unload order.
- **What's left behind:** nothing on the heap. The context is static, the key has been deleted, and repeated loads therefore consume no finite process resource. Android keeps its runtime loaded and links with `nodelete`, but the host takes this same path there.

### Unwinding and thread cancellation
No C++ exception and no forced stack unwind may cross the public `amm_*` functions (Typed Alien-S leaf frames carry no unwind tables). The public functions are not async-cancel-safe, and any custom `calloc` or `free` replacement linked with `amm_core` must not act as a POSIX cancellation point.
