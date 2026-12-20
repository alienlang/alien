# AlienAudio-GPU: Standalone Zero-Python Dual-Architecture Whisper-large-v3 ASR Engine

AlienAudio-GPU is a standalone, zero-Python, Pure-OSS Whisper-large-v3 (1.55B parameter encoder-decoder) automatic speech recognition engine written in Pure-Alien (`.aln`) and dual-architecture CUDA (`sm_80` Ampere and native `sm_90a` Hopper).

## Key Highlights

- Standalone stripped binary footprint: 366 KiB Pure-Alien CLI plus 2.05 MiB dual-architecture `libalien_audio_gpu_cuda.so` (2.41 MiB combined, well under the 10 MiB ceiling).
- Zero Python runtime, zero PyTorch dependency, zero allocations post-`READY` (certified across both Layer 1 `LD_PRELOAD` and Layer 2 CUPTI `MEMORY2` + `RESOURCE` callbacks with zero dropped records and verified positive controls).
- Dual-architecture native Tensor-Core execution: Ampere `sm_80` (`HMMA.168` + `cp.async.cg` double-buffered FlashAttention-2) and Hopper `sm_90a` (warp-specialized persistent FlashAttention-3 using `UTMALDG` TMA 3D bulk tensor loads, `mbarrier` 3-stage KV ring, `SETMAXNREG` 40/232 register pools, `HGMMA.64x128x16` SS-mode `Q@K^T`, and shuffle-free RS-mode `HGMMA.64x64x16.tnspB` `P@V`, zero stack frames and zero register spills across every kernel on both architectures).
- Fused GPU audio frontend (periodic Hann window, exact 400-point rFFT, 128-bin Slaney Mel filterbank, `int64` 200-sample single-reflection boundary indexing for both single-chunk and two-pass bounded-memory long-form streaming).
- Fused single-step CUDA-Graph decoder combining LayerNorm + Multi-Row Weight-Reuse `LDG.E.128` GEMV + Self-KV Append, zero-barrier single-warp `half2` Split-K Flash-Decode, pre-mask `log_softmax` + exact HuggingFace `WhisperTimeStampLogitsProcessor`, and 2-stage multi-CTA parallel beam search.
- Fail-closed Pure-C11 ABI (`gcc -std=c11 -Wall -Wextra -Werror -pedantic`), canonical 256-byte SHA-256-authenticated static VRAM arena manifest matching `audio_planner.aln` byte-for-byte, single-pass zero-TOCTOU streaming Safetensors loader with exact `(ndim, shape)` checks, 4-state monotonic DMA custody unwind, per-device single-atomic CAS quarantine cap, and two-scope Class 3 CUDA fault handling.
- FP8 linear projection mode (`AG_OPT_FP8_LINEAR`) fails closed with `AG_ERR_UNSUPPORTED` in this release while all production runs execute verified FP16 Tensor-Core GEMMs (`AG_OUT_USED_FP8_LINEAR` is never set).

## Certified Dual-Architecture Benchmark Results (Gate A & Gate B)

All GPU benchmarks in `bench/ml/audio_gpu/bench_whisper_v3_e2e.py` compare AlienAudio-GPU (built with `-DAG_ENABLE_BENCH_HOOKS` to expose the feature-input benchmark hook alongside raw-PCM `ag_engine_transcribe`) against HuggingFace `transformers` PyTorch Eager (`FP16`, SDPA) and `CTranslate2 4.8.4` (`faster-whisper` backend, `FP16`) over the exact same deterministic seeded 1.55B Whisper-large-v3 FP16 architecture (`torch.manual_seed(12345)`), exact same 30-second synthetic speech-like PCM waveform, exact same 89-token suppression mask (`hf_88_ids + [50257]`), and exact 64-token fixed-length trace (`max_length = 128` for CTranslate2 per `src/models/whisper.cc`), using counterbalanced blocks (`n_blocks = 24` W1, `20` W2, `20` W3, `10` W4) with 10,000-resample block-paired bootstrap 95% confidence intervals and Holm-Bonferroni step-down adjusted p-values tested against the practical-margin null `H0: R <= 1.02` (`p_adj = 0.0000` on every row). Separately, all 8 pinned HuggingFace `openai/whisper-large-v3` checkpoint files (`model.safetensors` plus all 7 JSON/text sidecars) were SHA-256 verified against `audio_ckpt_plan.aln` and `ag_arena_manifest.h`.

### Exclusive NVIDIA H100 SXM5 (sm_90a, 95.1 GiB, 132 SMs)

- Gate A Parity (`bench/ml/audio_gpu/certified_h100_sm90a.json`): 64/64 exact token match vs HuggingFace on Greedy-64 features, 64/64 exact token match end-to-end from raw 30s PCM, and 64/64 exact token match on Beam5-64 features (CTranslate2 matched 25/64 on Greedy-64).
- W1 (30s, B=1, beam=1, 64 tokens): 192.50 ms Alien vs 774.72 ms HF PyTorch Eager (4.02x faster, CI95 [4.01x, 4.04x], p_adj=0.0000); 190.44 ms Alien vs 346.72 ms CTranslate2 (1.82x faster, CI95 [1.82x, 1.83x], p_adj=0.0000).
- W2 (30s, B=1, beam=5, 64 tokens): 266.09 ms Alien vs 1091.49 ms HF PyTorch Eager (4.10x faster, CI95 [4.08x, 4.12x], p_adj=0.0000); 263.67 ms Alien vs 475.07 ms CTranslate2 (1.80x faster, CI95 [1.80x, 1.81x], p_adj=0.0000).
- W3 (30s, B=8, beam=1, 64 tokens): 464.51 ms Alien vs 840.13 ms HF PyTorch Eager (1.81x faster, CI95 [1.80x, 1.82x], p_adj=0.0000); 452.14 ms Alien vs 754.23 ms CTranslate2 (1.67x faster, CI95 [1.66x, 1.67x], p_adj=0.0000).
- W4 (30s, B=32, beam=1, 64 tokens): 906.51 ms Alien vs 1046.08 ms HF PyTorch Eager (1.15x faster, CI95 [1.15x, 1.16x], p_adj=0.0000); 855.49 ms Alien vs 2484.55 ms CTranslate2 (2.90x faster, CI95 [2.90x, 2.92x], p_adj=0.0000).

### Exclusive NVIDIA A100 (sm_80, 108 SMs)

- Gate A Parity (`bench/ml/audio_gpu/certified_a100_sm80.json`): 64/64 exact token match vs HuggingFace on Greedy-64 features, 64/64 exact token match end-to-end from raw 30s PCM, and 64/64 exact token match on Beam5-64 features (CTranslate2 matched 25/64 on Greedy-64).
- W1 (30s, B=1, beam=1, 64 tokens): 288.34 ms Alien vs 1640.38 ms HF PyTorch Eager (5.69x faster, CI95 [5.66x, 5.71x], p_adj=0.0000); 285.79 ms Alien vs 522.69 ms CTranslate2 (1.83x faster, CI95 [1.82x, 1.85x], p_adj=0.0000).
- W2 (30s, B=1, beam=5, 64 tokens): 415.42 ms Alien vs 2347.03 ms HF PyTorch Eager (5.65x faster, CI95 [5.62x, 5.66x], p_adj=0.0000); 412.99 ms Alien vs 763.92 ms CTranslate2 (1.85x faster, CI95 [1.83x, 1.89x], p_adj=0.0000).
- W3 (30s, B=8, beam=1, 64 tokens): 961.59 ms Alien vs 1994.78 ms HF PyTorch Eager (2.07x faster, CI95 [2.05x, 2.39x], p_adj=0.0000); 939.52 ms Alien vs 1175.19 ms CTranslate2 (1.25x faster, CI95 [1.25x, 1.25x], p_adj=0.0000).
- W4 (B=32): Skipped on the 39.5 GiB A100 test worker where co-hosting HF, CTranslate2, and Alien B=32 concurrently exceeds 40 GiB VRAM; certified on 80-95 GiB GPUs (see H100 W4 above).
- Note on numerical-safety overhead: per-tile `!isfinite` fault propagation in FA2, FA3, Split-K decode (including `-Inf` scores), and Mel STFT adds a measured deterministic safety cost (~9% on A100 W1 vs an earlier unchecked prototype, 262.7 ms to 288.3 ms) in exchange for Class 1b non-poisoning fault isolation across all kernels while remaining fastest on every workload.

## Certification Gates Summary

- Gate C (C11/ABI/Manifest/Whitebox): Passed (`./bench/ml/audio_gpu/run_gate_c.sh`). Strict `gcc -std=c11 -Wall -Wextra -Werror -pedantic` clean; exact 256-byte binary `AudioArenaPlan` equality verified between `audio_planner.aln` and `ag_arena_manifest.h` across all tested configs; mechanical `A_work` live-range disjointness verified; `AgView` wrap-around and `out_err` payload-aliasing non-corruption verified; `alien-fmt --check` clean on all `.aln` files; `docs/README.md` indexed (0 orphan docs); all `.cuh` files strictly <= 350 lines; `STRICT_IP_HITS = 0`.
- Gate P (PTX/SASS & Resource Usage): Passed. Zero stack frame bytes (`STACK:0`) and zero spill/local bytes (`LOCAL:0`) across every compiled kernel on both `sm_80` (186 `HMMA.168`/`LDGSTS` instructions) and `sm_90a` (39 `HGMMA`/`UTMALDG`/`SETMAXNREG` instructions, `ag_fa3_sm90a_encoder_kernel` verified at runtime via `cudaFuncGetAttributes` `R_pool = 168`).
- Gate S (`compute-sanitizer`): Passed on both A100 (`sm_80`) and H100 (`sm_90a`) with `memcheck = 0 errors`, `initcheck = 0 errors`, `synccheck = 0 errors`, and `racecheck = 0 errors / 0 warnings` covering `ag_engine_create`, `FA2`, `FA3`, `FP8` fallback `70000.0f` fault helper, Pass 1 `total_samples = 201`, Class 1b NaN non-poisoning, `ag_engine_load_model`, production `ag_engine_transcribe` (Beam-2), and `ag_engine_destroy`.
- Gate Z (Zero Allocations Post-`READY`): Passed on both A100 (`sm_80`) and H100 (`sm_90a`) across two separate fresh processes (Phase A `--phase=l1` and Phase B `--phase=cupti`), each armed immediately after `ag_engine_create()` returns `READY` with zero pre-arm warmup so both layers observe true first use. Independent positive controls verified on Layer 1 host (`L1_app_host = 2`), Layer 1 CUDA (`L1_cuda = 1`), Layer 2 CUPTI allocs (`L2_cb = 3`, `L2_mem2 = 2`), and Layer 2 CUPTI `RESOURCE` module load via `cuModuleLoadData` (`L2_mod = 1`). Verified across initial `ag_engine_load_model` + hot reload + 100x Mel Pass 1 + 10x Greedy/Beam-2 `ag_engine_transcribe`: zero application/engine/libc/libstdc++ host allocations (`L1_app_host = 0`, separating closed-source `libcuda.so`/`libcublasLt.so` driver bookkeeping) and zero process-wide CUDA/GPU/pinned/module allocations (`L1_cuda = 0`, `L2_cb = 0`, `L2_mod = 0`, `L2_mem2 = 0`, `dropped = 0`, with all CUPTI setup, flush, and dropped-record statuses checked). Note: the standalone single-shot CLI loads the input WAV buffer into host RAM while streaming decoded long-form segments directly to stdout and bounding GPU VRAM and Pass 1/Pass 2 staging to one 30s window.

## Repository Layout

- `ext/ml/audio_gpu/alien_audio_gpu_cuda.h`: Public Pure-C11 ABI header.
- `ext/ml/audio_gpu/ag_arena_manifest.h`: Canonical static VRAM arena planner, SHA-256, checked views, and pinned `openai/whisper-large-v3` digests.
- `ext/ml/audio_gpu/audio_planner.aln`: Pure-Alien canonical VRAM planner, exact 256-byte binary serializer, and live-range disjointness verifier.
- `ext/ml/audio_gpu/audio_ckpt_plan.aln`: Pure-Alien 8-file pinned SHA-256 manifest (returning verified sidecars to prevent TOCTOU) and duplicate-key-rejecting Safetensors validator.
- `ext/ml/audio_gpu/audio_wav.aln`: Pure-Alien WAV decoder (strict channel/rate/bit-depth/finite checks) and exact fractional-phase Blackman-windowed-sinc 16 kHz resampler.
- `ext/ml/audio_gpu/audio_bpe.aln`: Pure-Alien GPT-2/Whisper byte-level BPE tokenizer with word-boundary pre-tokenization and Unicode Ch. 3 maximal-subpart `U+FFFD` UTF-8 decode.
- `ext/ml/audio_gpu/audio_longform.aln`: Pure-Alien HuggingFace `_retrieve_segment` seek state machine, Pass 1/Pass 2 scheduler, and SRT formatter.
- `ext/ml/audio_gpu/audio_ffi.aln` and `ext/ml/audio_gpu/alien_audio_gpu.aln`: Scalar `c-ptr` FFI bindings and standalone zero-Python CLI.
- `ext/ml/audio_gpu/*.cuh` and `ext/ml/audio_gpu/ag_engine.cu`: Modular dual-architecture CUDA kernels and engine runtime (every `.cuh` <= 350 lines).
- `bench/ml/audio_gpu/`: Gate C, whitebox fault-injection, Gate S, Gate Z, and Gate A/B benchmark harnesses plus certified A100/H100 JSON artifacts.

## Build and Usage

Build the dual-architecture CUDA library and run Gate C/P/hygiene:

```bash
make -C ext/ml/audio_gpu
./bench/ml/audio_gpu/run_gate_c.sh
```

To build with the benchmark feature-input hook (`ag_engine_transcribe_features_bench`):

```bash
make -C ext/ml/audio_gpu EXTRA_NVCCFLAGS="-DAG_ENABLE_BENCH_HOOKS"
```

Build and run the standalone Pure-Alien CLI:

```bash
./build/alien --lib-dir lib --file ext/ml/audio_gpu/alien_audio_gpu.aln \
  --link-exe build/alien_audio_gpu \
  --link-dir ext/ml/audio_gpu --link-lib alien_audio_gpu_cuda --link-lib cublasLt --link-lib cudart --link-lib cuda

LD_LIBRARY_PATH=ext/ml/audio_gpu ./build/alien_audio_gpu \
  --model-dir /path/to/whisper-large-v3 --wav sample.wav --beam 5 --srt
```

See `docs/ALIEN-AUDIO-GPU-DESIGN.md` for the complete architecture specification.
