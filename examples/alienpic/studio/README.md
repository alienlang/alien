# AlienPic Studio v5 (Opt-In All-Pillar Showcase)

Optional, zero-core-bloat companion showcase wiring AlienTouch (`lib/touch/bridges.aln`, `AM_EFF_NATIVE`) to all four mobile companion pillars read-only:

- **ml_mobile (`touch.bridge.ml.v1`):** Packs and validates a vision AMPK v1 package (`lib/ml_mobile/ampk_format.aln`, `ampk_plan_check.aln`), verifies streaming XXH64 package integrity & 1-bit tamper rejection via the Track 5 `ext/ml_mobile/ampk.h` `ampk_verify_hash` API, and executes real `Q8_0`/`A8_32` kernels (`ext/ml_mobile/ampk_kernels.h`) end-to-end inside `studio_ml_host.c`.
- **db_mobile (`touch.bridge.db.v1`):** Exercises `ADML v1` WAL crash recovery (`log.aln`), crash-safe `SimFs` reboot open (`store.aln`), Wave 1 budgeted AQL query & grouped world analytics (`query.aln`), reactive live-query SHA-256 deduplication (`live.aln`), 120-bit XOR Merkle fingerprint trees (`sync_tree.aln`), and 2-device requester/responder Merkle sync convergence + HLC LWW resolution (`sync.aln`).
- **audio_rt (`touch.bridge.audio.v1`):** Emits and executes freestanding 48 kHz stereo C11 DSP kernels for both the shutter chime (`gain_kernel.aln`) and the Wave 2 certified 32-frame lookahead dB compressor + brickwall peak limiter (`audio_rt.kernels_w2` `adsp_w6_comp_lim`).
- **mobile_media (`touch.bridge.media.v1`):** Pure-Alien JPEG decode (`lib/jpeg.aln`) -> 64x64 RGBA area resize (`lib/image.aln`) -> pixel-exact lossless WebP round-trip (`lib/webp_lossless.aln`).

Zero companion imports or `#include`s exist in `lib/touch/` or `ext/touch/core/` (enforced automatically by `tests/touch/test_touch_size_budgets.aln`).

## Run

```bash
./build/alien-run --no-cache --strict-types --lib-dir lib \
  examples/alienpic/studio/studio_bridges.aln \
  --emit-ampk /tmp/studio_tagger.ampk \
  --emit-audio-c /tmp/studio_shutter_dsp.c \
  --emit-limiter-c /tmp/studio_limiter_dsp.c
```
