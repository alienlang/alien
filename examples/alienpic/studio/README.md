# AlienPic Studio v7 (Opt-In All-Pillar Showcase)

Optional, zero-core-bloat companion showcase wiring AlienTouch (`lib/touch/bridges.aln`, `AM_EFF_NATIVE`) read-only to all four mobile companion pillars:

- **ml_mobile (`touch.bridge.ml.v1`):** Packs and validates a vision AMPK v1 package (`lib/ml_mobile/ampk_format.aln`, `ampk_plan_check.aln`), verifies streaming XXH64 integrity and 1-bit tamper rejection via `ampk_verify_hash` (`ext/ml_mobile/ampk.h`), packs both a **Llama 3.2** (`llama-bpe` merges + Region-1 `<|begin_of_text|>`/`<|eot_id|>`) and a **Qwen3** (`qwen2` pre-tokenizer + Q/K `HEAD_RMSNORM` + NeoX RoPE + user-defined `<|im_start|>`/`<|im_end|>`) GGUF v3 captioner via `ml_mobile.packer_plan`, and executes live byte-level BPE `ampk_ffi_tokenize_utf8` + `ampk_ffi_tok_out` + `ampk_ffi_token_byte` detokenization + greedy `ampk_ffi_decode_bits` + live-slot ABA isolation (`ext/ml_mobile/ampk_ffi.c`) alongside `Q8_0`/`A8_32` vision kernels (`ext/ml_mobile/ampk_kernels.h`).
- **db_mobile (`touch.bridge.db.v1`):** Exercises `ADML v1` WAL crash recovery (`log.aln`), crash-safe `SimFs` reboot open (`store.aln`), budgeted AQL query and grouped world analytics (`query.aln`), reactive live-query SHA-256 deduplication (`live.aln`), 120-bit XOR Merkle fingerprint trees (`sync_tree.aln`), and 2-device requester/responder Merkle sync convergence + HLC LWW resolution round-tripped over real binary `ADMC v1` wire packets with CRC32C tamper rejection (`sync.aln`, `sync_codec.aln`).
- **audio_rt (`touch.bridge.audio.v1`):** Emits and executes freestanding 48 kHz C11 DSP kernels for the shutter chime (`gain_kernel.aln`), certified 32-frame lookahead dB compressor + brickwall peak limiter (`audio_rt.kernels_w2` `adsp_w6_comp_lim`), certified 8-section stereo TDF-II biquad with unstable-pole rejection and 64-frame dual-instance bank crossfade (`audio_rt.kernels_w1` `adsp_w1_biquad8`), AND certified graph-level delayed feedback cycle (`adsp_studio_delay_fb`, `NDelayInt` delay=4, `fb=0.25`, in-loop crossfaded biquad with analytical echo-train verification), plus read-only Web AudioWorklet glue verification (`ext/audio_rt/web/`).
- **mobile_media (`touch.bridge.media.v1`):** Pure-Alien JPEG decode (`lib/jpeg.aln`) -> 64x64 RGBA area resize (`lib/image.aln`) -> pixel-exact lossless WebP round-trip (`lib/webp_lossless.aln`).

Zero companion imports or `#include`s exist in `lib/touch/` or `ext/touch/core/` (enforced automatically by `tests/touch/test_touch_size_budgets.aln`).

## Run

```bash
./build/alien-run --no-cache --strict-types --lib-dir lib \
  examples/alienpic/studio/studio_bridges.aln \
  --emit-ampk /tmp/studio_tagger.ampk \
  --emit-captioner-ampk /tmp/studio_captioner.ampk \
  --emit-qwen3-ampk /tmp/studio_qwen3.ampk \
  --emit-audio-c /tmp/studio_shutter_dsp.c \
  --emit-limiter-c /tmp/studio_limiter_dsp.c \
  --emit-biquad-c /tmp/studio_biquad_dsp.c \
  --emit-delay-fb-c /tmp/studio_delay_fb_dsp.c
```
