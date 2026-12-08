# AlienPic Studio: Opt-In Companion Mobile Pillar Integration

**AlienPic Studio** (`examples/alienpic/studio/`) demonstrates end-to-end integration between **AlienTouch** (`lib/touch/bridges.aln`, `AM_PROFILE_UI_V1`) and the companion mobile pillars while preserving strict **`0 B` core bloat** when bridges are not imported:

- **`studio_bridges.aln`** (`--strict-types`, `0 !dyn`): validates all four companion pillar bridge descriptors under the 120 Hz (`8.33 ms`) frame budget, packs & verifies a real vision (`IMAGE_ENCODE`) AMPK v1 container (`lib/ml_mobile/ampk_format.aln` + `ampk_plan_check.aln`), and verifies AI-tag persistence, torn-tail crash recovery, and corruption rejection through `lib/db_mobile/log.aln` (`ADML v1`):
  - `touch.bridge.ml.v1` (`alienpic_tagger_q8`, `auto` backend, `4,000 us` budget)
  - `touch.bridge.audio.v1` (`shutter_fx`, `48 kHz`, `128` frames, `2,666 us` budget)
  - `touch.bridge.media.v1` (`studio_preview`, `webp` codec, `bloom_hdr` chain, `4,000 us` budget)
  - `touch.bridge.db.v1` (`alienpic_local`, `hnsw` query mode, `favorites_v1` tag, `2,000 us` budget)
- **`studio_app.aln` + `studio_ml_host.c`**: live end-to-end pipeline validating `studio_tagger.ampk` via unmodified `ext/ml_mobile/ampk_validate.c` + `ampk_plan.c` (`ampk_validate_prefix`, `ampk_validate_tensors`, `ampk_validate_plan`, plus tampered-`PLAN` fail-closed rejection) before wiring `AM_EFF_NATIVE` (`touch.bridge.ml.v1`) directly to `ext/ml_mobile/` Wave 1 bit-exact AMPK quantization and dot-product kernels (`ampk_select_tier` -> `quant_a8_32` + `dot_q8_0` + `dot_f32`), returning the classified alien world tag back into Alien `State` via `AM_EV_EFFECT_RESULT`.

## Run Locally

```sh
./build/alien-run --no-cache --strict-types --lib-dir lib \
  examples/alienpic/studio/studio_bridges.aln --emit-ampk /tmp/studio_tagger.ampk
./build/alien-run --no-cache --lib-dir lib examples/touch/emit_bytecode.aln \
  examples/alienpic/studio/studio_app.aln /tmp/studio_app.ambc
```
