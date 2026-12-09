# AlienPic Studio v3 (Opt-In 4-Pillar Companion Mobile Showcase)

`examples/alienpic/studio/` demonstrates how an **AlienTouch** app opts into all four companion mobile pillars through the zero-bloat `touch.bridges` native-effect boundary (`AM_EFF_NATIVE` -> `AM_EV_EFFECT_RESULT`), while keeping `lib/touch/` and `ext/touch/core/` completely free (`0 B`) of ML, audio DSP, media codec, or mobile database code.

## Live Wired Pillars

- **On-Device ML (`touch.bridge.ml.v1` -> `lib/ml_mobile/` + `ext/ml_mobile/`):** Packs and validates a vision (`IMAGE_ENCODE`) AMPK v1 container (`PLAN` + `MEMPLAN` + `Q8_0` weights) via unmodified `ampk_format.aln` and `ampk_plan_check.aln`, then verifies `ampk_validate_prefix`/`ampk_validate_tensors`/`ampk_validate_plan` (including tampered-`PLAN` fail-closed rejection) and runs `quant_a8_32` + `dot_q8_0` vs `dot_f32` in C11.
- **Mobile Storage & WAL (`touch.bridge.db.v1` -> `lib/db_mobile/`):** Commits AI classification tags through unmodified `db_mobile.log` (`ADML v1` salted CRC32C WAL) with torn-tail crash recovery and tamper rejection, and verifies `db_mobile.store` `ADMK` creation records plus `SimFs` crash-safe edition reboot and reopen.
- **Real-Time Audio DSP (`touch.bridge.audio.v1` -> `lib/audio_rt/` + `ext/audio_rt/`):** Compiles a checked stereo two-bus 48 kHz shutter-chime kernel (`audio_rt.gain_kernel` + `audio_rt.emit_c11`) to freestanding C11 (`ext/audio_rt/adsp_abi.h`), allocates a zero-malloc aligned slab, automates gains (`0.75` / `0.25`), and verifies exact 128-frame stereo mixing inside `studio_ml_host.c`.
- **Mobile Media Pipeline (`touch.bridge.media.v1` -> `lib/jpeg.aln` + `lib/image.aln` + `lib/webp_lossless.aln`):** Decodes a real AlienPic photo (`examples/alienpic/assets/photo_0.jpg`) in pure `--caps none --strict-types` Alien, resizes to a `64x64` RGBA preview thumbnail, and verifies a pixel-exact lossless WebP encode/decode round-trip.

## Run Locally

```bash
./build/alien-run --no-cache --strict-types --lib-dir lib \
  examples/alienpic/studio/studio_bridges.aln \
  --emit-ampk /tmp/studio_tagger.ampk \
  --emit-audio-c /tmp/studio_shutter_dsp.c
```

The full 4-pillar pure-Alien + C11 E2E suite is wired into `tests/touch/run_touch_tests.aln` (`studio-bridge-suite`).
