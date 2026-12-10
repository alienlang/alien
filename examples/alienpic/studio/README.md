# AlienPic Studio v10 (Opt-In All-Pillar Showcase)

Optional, zero-core-bloat companion showcase wiring AlienTouch (`lib/touch/bridges.aln`, `AM_EFF_NATIVE`) read-only to all four mobile companion pillars:

- **ml_mobile (`touch.bridge.ml.v1`):** Packs and validates a vision AMPK v1 package (`lib/ml_mobile/ampk_format.aln`, `ampk_plan_check.aln`), verifies streaming XXH64 integrity and 1-bit tamper rejection via `ampk_verify_hash` (`ext/ml_mobile/ampk.h`), packs three live GGUF v3 text families via `ml_mobile.packer_plan` (**Llama 3.2** with `llama-bpe` merges + Region-1 `<|begin_of_text|>`/`<|eot_id|>`, **Qwen3** with `qwen2` pre-tokenizer + Q/K `HEAD_RMSNORM` + NeoX RoPE + user-defined `<|im_start|>`/`<|im_end|>`, and Family 3 **SmolLM2** sparse single-byte BPE dropping absent rare bytes `0x04`/`0xF1` before BPE while enforcing newline + printable ASCII), executes live byte-level BPE `ampk_ffi_tokenize_utf8`, detokenization, deterministic 2-step KV-cached greedy `ampk_ffi_decode_bits`, and live-slot ABA isolation (`ext/ml_mobile/ampk_ffi.c`) alongside `Q8_0`/`A8_32` vision kernels (`ext/ml_mobile/ampk_kernels.h`), AND certifies 0-ULP bit-exact parity against the Wave 3 **Wasm32 SIMD128** browser loader (`ext/ml_mobile/ampk_wasm.c` + `ext/ml_mobile/ampk_wasm_loader.js`, `examples/alienpic/studio/studio_ml_wasm_parity.mjs`) across all three LLM families with zero memory growth.
- **db_mobile (`touch.bridge.db.v1`):** Exercises `ADML v1` WAL crash recovery (`log.aln`), crash-safe `SimFs` reboot open (`store.aln`), budgeted AQL query and grouped world analytics (`query.aln`), reactive live-query SHA-256 deduplication (`live.aln`), 120-bit XOR Merkle fingerprint trees (`sync_tree.aln`), 2-device requester/responder Merkle sync convergence + HLC LWW resolution over binary `ADMC v1` wire packets with CRC32C tamper rejection (`sync.aln`, `sync_codec.aln`), immutable zero-copy `ADMF v1` / `ADMD v1` BM25 search & deletion segments (`search_seg.aln`), opt-in local HNSW `ADMV v1` cosine vector sidecar + hybrid BM25+Vector Reciprocal Rank Fusion (`vector.aln`), AND Wave 2B/2C Native C11 Core (`ext/db_mobile/core/{adm_core.c,adm_store_posix.c,adm_crc32c.c}`, compiled under UBSan-trap in `studio_db_v10_parity.c`) verifying POSIX shell lifecycle smoke + `touch.bridge.db.v1` `adm_bridge_emit_hint` positive/negative contract + cross-language CRC32C & exact ADMF wire-byte parity against the Web OPFS SDK (`ext/db_mobile/web/admp_codec.mjs`, `studio_db_opfs_parity.mjs`, plus JS ADMQ/ADMR codec round-trip, I61 wire bounds, U60 range guards & 1-bit tamper rejection).
- **audio_rt (`touch.bridge.audio.v1`):** Emits and executes freestanding 48 kHz C11 DSP kernels for the shutter chime (`gain_kernel.aln`), certified 32-frame lookahead dB compressor + brickwall peak limiter (`audio_rt.kernels_w2` `adsp_w6_comp_lim`), certified 8-section stereo TDF-II biquad with unstable-pole rejection and 64-frame dual-instance bank crossfade (`audio_rt.kernels_w1` `adsp_w1_biquad8`), and certified graph-level delayed feedback cycle (`adsp_studio_delay_fb`) compiled **3 ways** from one shared kernel: C11 + `audio_rt.opt_licm` loop-invariant hoisting, zero-import audited Wasm32 SIMD128 (`audio_rt.emit_wasm`), AND Wave 3 **Direct AArch64 NEON** (`audio_rt.emit_a64` ELF64 `ET_REL` + macOS/iOS Mach-O `MH_OBJECT`, zero LLVM/libc) verified **64/64 frames 3-way 0-ULP bit-exact** across C11 (`-Wall -Wextra -Werror`), Node Wasm32 SIMD128, and live `qemu-aarch64` (`examples/alienpic/studio/studio_a64_dsp_oracle.c`) including exact `L=8` binary32 in-loop bank crossfade and Wave 3 Slice 5 hostile FPCR/FPSR isolation (`ext/audio_rt/adsp_fp_a64.h`, `RMode=RTZ|FZ|DN`), plus read-only Web AudioWorklet glue verification (`ext/audio_rt/web/`).
- **mobile_media (`touch.bridge.media.v1`):** Pure-Alien JPEG decode (`lib/jpeg.aln`) -> 64x64 RGBA area resize (`lib/image.aln`) -> pixel-exact lossless WebP round-trip (`lib/webp_lossless.aln`).

Zero companion imports or `#include`s exist in `lib/touch/` or `ext/touch/core/` (enforced automatically by `tests/touch/test_touch_size_budgets.aln`).

## Run

```bash
./build/alien-run --no-cache --strict-types --lib-dir lib \
  examples/alienpic/studio/studio_bridges.aln \
  --emit-ampk /tmp/studio_tagger.ampk \
  --emit-captioner-ampk /tmp/studio_captioner.ampk \
  --emit-qwen3-ampk /tmp/studio_qwen3.ampk \
  --emit-smollm2-ampk /tmp/studio_smollm2.ampk \
  --emit-audio-c /tmp/studio_shutter_dsp.c \
  --emit-limiter-c /tmp/studio_limiter_dsp.c \
  --emit-biquad-c /tmp/studio_biquad_dsp.c \
  --emit-delay-fb-c /tmp/studio_delay_fb_dsp.c \
  --emit-delay-fb-wasm /tmp/studio_delay_fb.wasm \
  --emit-delay-fb-a64 /tmp/studio_delay_fb_a64.o
```
