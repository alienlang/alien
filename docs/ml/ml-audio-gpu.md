# AlienAudio-GPU: Standalone Zero-Python Pure-Alien (`.aln -> PTX`) Dual-Architecture Whisper-large-v3 ASR Engine

AlienAudio-GPU is a standalone, zero-Python, 100% Pure-Alien (`.aln -> PTX`) Whisper-large-v3 (1.55B parameter encoder-decoder) automatic speech recognition engine targeting both Ampere (`sm_80`) and native Hopper (`sm_90a`) GPUs with zero `.cu`, `.cuh`, `.h`, `.c`, `.cpp`, or `nvcc` build dependencies (`+0` C/C++/CUDA LOC under `ext/ml/`).

## Key Highlights

- 100% Pure-Alien single-binary footprint: `1,145,136 B` (`1.09 MiB` stripped) standalone CLI (`alien_audio_gpu`) and `866,752 B` (`846 KiB` stripped) C-ABI shared library (`libalien_audio_gpu.so`), well under the 10 MiB ceiling with zero C/C++/CUDA source files.
- Direct Pure-Alien CUDA Driver API & cuBLASLt bindings (`ext/ml/audio_gpu/audio_drv.aln`): calls
  `libcuda.so.1` and `libcublasLt.so` directly via native Alien `(extern-c ...)` with a fail-closed Linux
  kernel-managed closed-`memfd` `MAP_SHARED` VMA process singleton keyed by domain-separated
  `SHA-256(AT_RANDOM)` and `AT_PAGESZ` (zero raw `AT_RANDOM` exposure, zero open FDs retained, lock-free
  `/proc/thread-self/maps` fast path failing closed on I/O errors after atomic 2-page-to-1-page `munmap`
  publication, one-time `current->mm` `MAP_FIXED_NOREPLACE` + Dekker init serialization immune to procfs
  mount-namespace splits, network-namespace splits, and cross-process lock contention), mutex-protected
  per-device quarantine budgets and two-scope Class 3 fatal latches (publishing fatal latches immediately
  before optional cleanup and preserving strongest effective fault scope across operation, stream query,
  graph cleanup, final unwind drain, and context pop), per-engine `pthread_mutex_t` mutual exclusion (with
  external lifetime synchronization required for `destroy` across both C and Pure-Alien callers), 64-byte
  aligned host allocations (`posix_memalign`), EINTR-retrying POSIX `pread`,
  `O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC` regular-file open, checked 64-bit unsigned reads (`[0, 2^60 - 1]`),
  and zero post-`READY` C-heap/CUDA allocations.
- Programmatic Dual-Architecture Tensor-Core PTX emitters (`lib/ptx_models_mods/audio_gpu_ptx_*.aln`, 100% pure `--caps none`, reusing `lib/ml/cuda_ptx_util.aln` and `lib/ml/cuda_ops_mods/cuda_hopper_sm90a_isa.aln`):
  - Ampere `sm_80` (`lib/ptx_models_mods/audio_gpu_ptx_fa2_sm80.aln`): Register-resident FlashAttention-2 using `mma.sync.aligned.m16n8k16.row.col.f32.f16.f16.f32` (`HMMA.168`), `cp.async.cg.shared.global` (`LDGSTS`) double-buffered KV (`46,080 B` SMEM), dynamic non-causal and causal interior-tile fast paths with tile-0 rescale skip, and shuffle-free `P@V` (`64` `HMMA.168` and `11` `LDGSTS` instructions per `ag_fa2_sm80_{0,1}` kernel, `0` stack / `0` spills across both CUDA 12.8 and 13.0 `ptxas`).
  - Hopper `sm_90a` (`lib/ptx_models_mods/audio_gpu_ptx_fa3_sm90a.aln`): Warp-specialized persistent FlashAttention-3 using
    `cp.async.bulk.tensor.3d` (`UTMALDG`) TMA 3D bulk loads, 3-stage `mbarrier` KV ring (`114,752 B` SMEM),
    `setmaxnreg` `40`/`232` register pools (`Used 168 registers`, `rpool = 168 == 168`,
    `128*40 + 256*232 = 64,512 <= 65,536`, no `.maxnreg`), interior-tile fast path for tiles `0..10`
    (`cols 0..1407 < 1500`) with full Class 1b `!isfinite` checks and tile-0 rescale skip, `wgmma.mma_async`
    `m64n128k16` SS `Q@K^T`, and shuffle-free 8-K-step RS `m64n64k16` `P@V` (`12` `HGMMA`, `3` `UTMALDG`,
    and `2` `USETMAXREG` instructions inside `ag_fa3_sm90a_encoder_kernel`, `0` stack / `0` spills across
    both CUDA 12.8 and 13.0 `ptxas`).
- Fused Pure-Alien PTX GPU audio frontend & 128-bit vectorized elementwise kernels
  (`lib/ptx_models_mods/audio_gpu_ptx_mel_conv.aln`): periodic Hann window, exact 400-point DFT (201 frequency bins),
  128-bin Slaney Mel filterbank, `int64` 200-sample single-reflection boundary indexing with exact halo
  validation for both single-chunk and two-pass bounded-GPU-VRAM long-form streaming
  (`AG_DEC_LONGFORM_WINDOW`, supporting full 480,000+400 halo windows even at `max_batch = 1` and exact
  partial-tail frame strides; the standalone CLI decodes WAV into host RAM before streaming bounded windows
  to GPU), plus 128-bit `v4.u32` warp-per-row 0-SMEM/0-barrier LayerNorm (`8 rows/CTA`), Residual Add,
  GELU+Pos, QKV Split, and Cross-KV Scatter.
- Fused Pure-Alien PTX CUDA-Graph Encoder + Decoder (`lib/ptx_models_mods/audio_gpu_ptx_decode_gemv.aln`,
  `lib/ptx_models_mods/audio_gpu_ptx_flash_decode.aln`, `lib/ptx_models_mods/audio_gpu_ptx_logits_beam.aln`,
  `ext/ml/audio_gpu/audio_engine.aln`, `ext/ml/audio_gpu/audio_lt_cache.aln`): pre-`READY` captured
  Encoder + 32-layer Cross-KV CUDA Graphs (stage-coverage audited via `cuGraphKernelNodeGetParams_v2` over
  all 32 distinct Cross-KV layer destinations before instantiation), inline pre-`READY` 16-heuristic
  cuBLASLt autotuning with mixed-sign/mixed-exponent FP16 smoke validation, 5x-MLP streaming
  `ld.global.cs.v4.u32` Multi-Row Weight-Reuse GEMV with parallel warp-per-row packed-FP16 LayerNorm
  (halving SMEM from `40 KB` to `20 KB` at `R=8` with 1 `bar.sync`), 3-stage pipelined Split-K `fc2`,
  4-warp/CTA 4x-batched block-of-4 Flash-Decode with architecture-aware adaptive Cross-Attention `split_k`
  (`sk = 32` for `R <= 5`, `16` for `R = 8`, `8` for `R >= 16`) and warp-coalesced `v2.f32` merge, 128-bit
  FP16-to-FP32 logits widening, pre-mask `log_softmax` + exact HuggingFace
  `WhisperTimeStampLogitsProcessor`, and 2-stage multi-CTA parallel beam search.
- Canonical 256-byte static VRAM arena manifest (`audio_planner.aln`), O(N log N) priority-queue byte-level
  BPE encoder with pinned Unicode 16.0.0 UCD General Category pretokenization (`audio_bpe.aln` via
  `lib/ml_mobile/tok_unicode.aln`), single-pass zero-TOCTOU streaming Safetensors loader
  (`audio_safetensors.aln`) with strict RFC-8259 / RFC-3629 UTF-8 JSON parsing (real `\uXXXX` + surrogate
  decoding, worst-case O(N log N) heapsort duplicate-key rejection including `__metadata__`), exact
  `(ndim, shape)` checks across all 1,259 tensors, in-place O(N log N) contiguous gapless coverage proof
  over `[0, data_bytes)`, single-pass hardware SHA-NI SHA-256 verification (separating compiled-in
  `AG_LOAD_VERIFY_PINNED` + 88-token pinned suppression policy from caller-supplied
  `expected_model_sha256`), 4-state monotonic DMA custody unwind, per-device quarantine cap, and two-scope
  Class 3 CUDA fault handling (`audio_engine.aln`).
- FP8 linear projection mode (`AG_OPT_FP8_LINEAR`) fails closed with `AG_ERR_UNSUPPORTED` in this release while all production runs execute verified FP16 Tensor-Core GEMMs.

## Seeded 1.55B Parity & Comparative Performance Regression Results

The benchmark harness (`bench/ml/audio_gpu/bench_whisper_v3_e2e.py`, producing both
`bench/ml/audio_gpu/certified_h100_sm90a.json` and `bench/ml/audio_gpu/certified_a100_sm80.json`) runs an
identical deterministic seeded 1.55B Whisper-large-v3 FP16 architecture (`torch.manual_seed(12345)`,
unpinned synthetic checkpoint loaded with `load_flags = 0`) against HuggingFace `transformers 4.57.1`
PyTorch Eager (`FP16`, SDPA), `torch.compile(mode="reduce-overhead", cache_implementation="static")`
(`warmup = 5`, verified `0` recompiles and `63` CUDA Graph launches on W1/W3/W4), and `CTranslate2 4.8.4`
(`faster-whisper` backend, `FP16`) over identical precomputed 30-second Mel features (feature-matched,
residency-asymmetric boundary conservatively favoring HF: HF starts from GPU-resident FP16 `input_features`
returning GPU tensors, CT2 from FP32 `StorageView`, and Alien from host NumPy FP16 feature arrays including
H2D staging/upload, D2H copy, and Python token list marshaling inside the timer; a separate end-to-end
raw-PCM parity check also runs), exact same 89-token fixed-step suppression mask (`hf_88_ids + [50257]`),
and exact 64-token fixed-length trace (`max_length = 128` for CTranslate2; realized 64-token and zero-EOT
length verified on every timed call outside the timer), using 4-call counterbalanced A-B-B-A blocks with
10,000-resample block-paired bootstrap 95% confidence intervals around the median of paired block ratios
(`CI95_lower > 1.02`), Holm-Bonferroni step-down adjusted exact one-sided paired sign-test p-values
(`H0: median(ratio_i) <= 1.02`, `p_adj < 0.05`), live all-row `W3 (8x64)` and `W4 (32x64)` parity on the
exact timed engines, native length-normalized Beam-5 `seq_scores_f32` oracle check (`|al - hf| <= 5e-3` with
negative control), `active_handles = 0`, and on-disk SHA-256 + `libcublasLt` ELF `NT_GNU_BUILD_ID`
provenance. Both scorecards achieve `12/12` clean wins (`24/24` combined, `0 ACTIVE_WIP`,
`gate_b_status.pass = true`). Because these suites evaluate a seeded synthetic checkpoint on synthetic audio
rather than the pinned OpenAI weights on held-out speech corpora, they provide seeded architecture parity
and comparative performance regression evidence; formal Design Section 7.1 / 7.2 Gate A and Gate B
certification remains separate for runs against the pinned official weights and held-out corpora.
Production CLI runs against real `openai/whisper-large-v3` checkpoints enforce full 8-file pinned SHA-256
manifest verification (`audio_ckpt_plan.aln`) and `AG_LOAD_VERIFY_PINNED` + pinned 88-token suppression
policy (`audio_safetensors.aln`).

### Exclusive NVIDIA H100 (sm_90a, 95.1 GiB, 132 SMs, fa3_sm90a_active=true, 12/12 WIN)

- Seeded Parity (`bench/ml/audio_gpu/certified_h100_sm90a.json`): 64/64 exact token match vs HuggingFace on
  Greedy-64 features, 64/64 exact token match end-to-end from raw 30s PCM, 64/64 exact token match on
  Beam5-64 features (`beam5_first_diff_step = 64`, `beam5_cum_score_gap = 0.0`, native
  `seq_scores_f32 = -8.333382` vs HF length-normalized oracle `-8.333230`, `err = 1.51e-4 <= 5e-3`, negative
  control pass), all-row `W3 (8x64) = true`, all-row `W4 (32x64) = true`, per-call hardware CUPTI
  `alien_w4_graph_audit = {enc_graph_id: 80, enc_graph_launches: 2, same_enc_graph_id: true, eager_enc_conv1: 0, dec_graph_id: 62, dec_graph_launches: 30, same_dec_graph_id: true, eager_dec_cross_attn_max: 96}`,
  `active_handles = 0`, `gate_b_status.pass = true` (CTranslate2 `ct2_greedy_match_64 = 25/64`).
  Beats all four historical `.cu` H100 certification targets (`192.5 / 266.1 / 464.5 / 906.5 ms`) by 13.5%
  to 31.7%.
- W1 (30s, B=1, beam=1, 64 tokens): 166.59 ms Alien vs 834.35 ms HF PyTorch Eager (5.01x faster, CI95 [5.00x, 5.02x], p_adj=7.15e-07); 172.38 ms Alien vs 307.90 ms `torch.compile` (1.79x faster, CI95 [1.78x, 1.79x], 0 recompiles across timed blocks, 18,207 CUDA Triton kernels, 63 CUDA Graph launches); 173.31 ms Alien vs 386.30 ms CTranslate2 (2.23x faster, CI95 [2.23x, 2.23x]).
- W2 (30s, B=1, beam=5, 64 tokens): 207.31 ms Alien vs 1145.81 ms HF PyTorch Eager (5.53x faster, CI95 [5.52x, 5.54x], p_adj=9.54e-06); 213.71 ms Alien vs 962.84 ms `torch.compile` (4.51x faster, CI95 [4.47x, 4.53x], 0 recompiles across timed blocks, 18,577 CUDA Inductor Triton kernels); 213.67 ms Alien vs 550.85 ms CTranslate2 (2.58x faster, CI95 [2.58x, 2.58x]).
- W3 (30s, B=8, beam=1, 64 tokens): 317.46 ms Alien vs 882.46 ms HF PyTorch Eager (2.78x faster, CI95 [2.78x, 2.79x], p_adj=9.54e-06); 323.48 ms Alien vs 435.39 ms `torch.compile` (1.35x faster, CI95 [1.34x, 1.35x], 0 recompiles across timed blocks, 18,207 CUDA Triton kernels, 63 CUDA Graph launches); 323.61 ms Alien vs 777.28 ms CTranslate2 (2.40x faster, CI95 [2.40x, 2.41x]).
- W4 (30s, B=32, beam=1, 64 tokens): 670.84 ms Alien vs 1237.85 ms HF PyTorch Eager (1.84x faster, CI95 [1.84x, 1.85x], p_adj=3.91e-03); 670.70 ms Alien vs 885.85 ms `torch.compile` (1.32x faster, CI95 [1.32x, 1.34x], 0 recompiles across timed blocks, 18,207 CUDA Triton kernels, 63 CUDA Graph launches); 670.67 ms Alien vs 2397.59 ms CTranslate2 (3.58x faster, CI95 [3.57x, 3.63x]).

### Exclusive NVIDIA A100-SXM4-80GB (sm_80, 79.2 GiB, 108 SMs, fa3_sm90a_active=false, 12/12 WIN)

- Seeded Parity (`bench/ml/audio_gpu/certified_a100_sm80.json`): 64/64 exact token match vs HuggingFace on
  Greedy-64 features, 64/64 exact token match end-to-end from raw 30s PCM, all-row `W3 (8x64) = true`,
  all-row `W4 (32x64) = true`, per-call hardware CUPTI
  `alien_w4_graph_audit = {enc_graph_id: 80, enc_graph_launches: 2, same_enc_graph_id: true, eager_enc_conv1: 0, dec_graph_id: 62, dec_graph_launches: 30, same_dec_graph_id: true, eager_dec_cross_attn_max: 96}`,
  and Beam5-64 native `seq_scores_f32 = -8.343616` vs HF length-normalized oracle `-8.343189`
  (`err = 4.28e-4 <= 5e-3`, negative control pass; 58/64 tokens matching HF on seeded Gaussian weights with
  first divergence at step 36, logit margin `0.046875`, CTranslate2 `ct2_greedy_match_64 = 25/64`),
  `active_handles = 0`, `gate_b_status.pass = true`. Closes prior 40 GiB A100 W4 skip with full 12/12
  coverage.
- W1 (30s, B=1, beam=1, 64 tokens): 223.60 ms Alien vs 1926.77 ms HF PyTorch Eager (8.64x faster, CI95 [8.41x, 9.10x], p_adj=7.15e-07); 224.11 ms Alien vs 473.60 ms `torch.compile` (2.11x faster, CI95 [2.08x, 2.16x], 0 recompiles across timed blocks, 18,207 CUDA Triton kernels, 63 CUDA Graph launches); 226.85 ms Alien vs 783.77 ms CTranslate2 (3.46x faster, CI95 [3.43x, 3.51x]).
- W2 (30s, B=1, beam=5, 64 tokens): 290.22 ms Alien vs 2715.70 ms HF PyTorch Eager (9.34x faster, CI95 [9.14x, 9.51x], p_adj=9.54e-06); 297.56 ms Alien vs 2340.20 ms `torch.compile` (7.85x faster, CI95 [7.82x, 8.01x], 0 recompiles across timed blocks, 18,577 CUDA Inductor Triton kernels); 295.63 ms Alien vs 1172.35 ms CTranslate2 (3.97x faster, CI95 [3.92x, 4.00x]).
- W3 (30s, B=8, beam=1, 64 tokens): 496.07 ms Alien vs 2242.84 ms HF PyTorch Eager (4.52x faster, CI95 [4.47x, 4.55x], p_adj=9.54e-06); 504.96 ms Alien vs 729.19 ms `torch.compile` (1.44x faster, CI95 [1.42x, 1.56x], 0 recompiles across timed blocks, 18,207 CUDA Triton kernels, 63 CUDA Graph launches); 506.53 ms Alien vs 1531.43 ms CTranslate2 (3.03x faster, CI95 [2.99x, 3.07x]).
- W4 (30s, B=32, beam=1, 64 tokens): 1221.31 ms Alien vs 3234.00 ms HF PyTorch Eager (2.65x faster, CI95 [2.61x, 2.73x], p_adj=3.91e-03); 1221.85 ms Alien vs 1639.39 ms `torch.compile` (1.34x faster, CI95 [1.33x, 1.35x], 0 recompiles across timed blocks, 18,207 CUDA Triton kernels, 63 CUDA Graph launches); 1225.34 ms Alien vs 4499.33 ms CTranslate2 (3.68x faster, CI95 [3.64x, 3.73x]).

## Verification & Certification Gates Summary

- Gate C (Checked-In CPU Suite + Checked-In Live GPU Contract & Provenance Suites): CPU Gate C
  (`AG_DUAL_PTXAS=1 CUDA_ROOT=... CUDA_ROOT_2=... ./build/alien-run --lib-dir lib bench/ml/audio_gpu/run_gate_c.aln`)
  verifies concurrency-safe isolated temp-dir build, zero `.cu`/`.cuh`/`.h`/`.c` files under
  `ext/ml/audio_gpu/`, exact 256-byte binary `AudioArenaPlan`, direct production RFC-8259 parser,
  `mem-u64-checked`, aliased `out_err` sentinel, closed-`memfd` VMA singleton, and Unicode-pretokenized O(N
  log N) BPE unit tests. Checked-in Pure-Alien live GPU contract suite
  (`bench/ml/audio_gpu/test_audio_gpu_contracts.aln`) checks every `CUresult == 0` and verifies empty-graph
  rejection, real `b=1` encoder graph audit positive control (`0`), bucket-2 mismatch rejection (`-1`), true
  count-preserving duplicate-destination Cross-KV scatter mutation rejection (`-1`), non-vacuous mixed-lane
  `-0.0h + -0.0h -> -0.0h` and `+1.0h + +2.0h -> +3.0h` Residual-Add bit-exactness, `max_batch = 3, 4`
  buckets, and full 1024-slot `AgPlanCache` hash-table integrity alongside cleared
  `ENG-EV-START`/`ENG-EV-STOP`. Checked-in Pure-Alien parsed-JSON provenance verifier
  (`bench/ml/audio_gpu/certify_audio_provenance.aln`) parses both JSON scorecards via `lib/json.aln` and
  verifies per-scorecard architecture (`sm_80` / `fa3_sm90a_active=false` vs `sm_90a` /
  `fa3_sm90a_active=true`), `gate_b_status.pass == true`, 12/12 `workloads.<wk>.gate_b_pass == true`,
  `torch_compile_audit` (0 recompiles, positive CUDA-device `triton_kernels` on all 4 workloads, positive
  graph launches on W1/W3/W4), per-call `alien_w4_graph_audit` (`enc_graph_launches == 2`,
  `eager_enc_conv1 == 0`, `dec_graph_launches >= 28`, `0 <= eager_dec_cross_attn_max <= 96`), pinned
  historical `.cu` reference SHA-256 (`ae4d439ad797d3ef1a0710d0a077819b1423dff4b21aea467a73ad80b6abf21b`),
  `active_handles == 0`, all 18 source SHA-256 digests, dual-arch PTX SHA-256 digests, and
  `libalien_audio_gpu.so` SHA-256 (verified against disk when `AG_SO_PATH` is set). Separate live GPU
  qualification also verified `max_batch = 3, 4, 31, 32` all-row parity and two-process fresh parity
  (`PCM = 16/16`, `Greedy = 16/16`, `Beam5 = 16/16`); `alien-fmt --check`, `check-pure-aln-gpu`, and
  `sync-doc-links --check` clean; `STRICT_IP_HITS = 0`.
- Gate P (Dual-Toolkit Dual-Arch PTX/SASS, Register Pool & Zero Spills): Passed under BOTH CUDA 12.8
  (`V12.8.93`) AND CUDA 13.0 (`V13.0.88`) `ptxas -O3 --verbose` with `0` warnings and `0` `bra.uni`.
  All `121/121` programmatically emitted Pure-Alien PTX entries (`60/60 sm_80` + `61/61 sm_90a`) produce
  explicit `0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads`, exact per-kernel SASS
  thresholds (`64 HMMA.168 + 11 LDGSTS` in each `ag_fa2_sm80_{0,1}` kernel;
  `12 HGMMA + 3 UTMALDG + 2 USETMAXREG` in `ag_fa3_sm90a_encoder_kernel`), exact Hopper register-pool
  equality (`Used 168 registers`, `rpool = 168 == 168`, no `.maxnreg`), and runtime
  `CU_FUNC_ATTRIBUTE_LOCAL_SIZE_BYTES (3) == 0` enforcement.
- Gate S (Fresh Fail-Closed `compute-sanitizer` on BOTH A100-80GB and H100 `sm_90a`): Passed with
  `--error-exitcode 1` returning `0 / 0 / 0 / 0` (`memcheck = 0`,
  `racecheck --racecheck-report all = 0 hazards / 0 errors / 0 warnings`, `initcheck = 0`, `synccheck = 0`)
  across the bounded kernel differential & fault matrix (`ag_layernorm_kernel_{0,1}` 2x2 clamp x delta
  matrix with `p_db`, dead-row, NaN/Inf, overflow, and FP16 oracle; bit-exact
  `ag_residual_add_kernel_{0,1}`, `ag_qkv_split_kernel`, `ag_f16_to_f32_logits_kernel`; MR-GEMV `R=1,5,8`;
  Flash-Decode `sk=8,16,32`; FA2 non-causal/causal `S=133`), plus end-to-end 1.55B Whisper (`B=1/3`,
  `beam=1/2/5`) `memcheck = 0`, `initcheck = 0`, `synccheck = 0` on BOTH A100-80GB and Hopper H100 `sm_90a`
  (including FA3 TMA + WGMMA; full-model 32-layer `racecheck` is excluded per host-memory safety bounds).
- Gate Z (Fresh 2-Layer Zero-Post-`READY`-Allocation & Driver Graph Replay on A100-80GB and H100 `sm_90a`):
  Passed across two independent fresh processes armed immediately at `READY` with zero intervening warmup:
  Layer 1 `LD_PRELOAD` interposer (with positive controls proving capture of `malloc`, `posix_memalign`,
  `mmap`, `cuMemAlloc_v2`, and `cuMemHostAlloc` + fail-closed hot-reload assertion proving `0`
  C-heap/`posix_memalign`/`mmap` allocations and `0` CUDA allocations, plus observed Driver API
  `cuGraphLaunch` replay `70` on `eng8`, `14` on `eng32`) and Layer 2 hardware CUPTI Driver+Runtime API
  subscriber (`CUPTI_CB_DOMAIN_DRIVER_API` + `CUPTI_CB_DOMAIN_RUNTIME_API`, with positive controls proving
  capture of direct `cuMemAlloc_v2`, direct `cuMemHostAlloc`, and Runtime `cudaMalloc`, confirming `0` CUDA
  allocations and observed `cuGraphLaunch` `70` on `eng8`, `14` on `eng32`), each independently executing
  the full 47-op READY-path manifest (`eng8` 40 ops covering all 35
  `(B in {1, 2, 3, 4, 8}) x (prompt in {4, 8, 16, 32, 64, 128, 224})` requests spanning all 28
  `(batch_bucket in {1, 2, 4, 8}) x (prompt_bucket)` bucket pairs (with `AgPlanCache` keyed on
  `(M, N, K, wb)` where `M = batch_bucket * prompt_bucket`, including `B=2, prompt=224 -> M=448`, `B=3`
  rounding into bucket `4`, and `B=8, prompt=224 -> M=1792`), plus `beam=2/5`, raw PCM, hot reload, and
  post-reload verify; and `eng32` 7 ops covering `B=32 x all 7 prompt buckets` including
  `B=32, prompt=224 -> M=7168`). Also verified via `LD_DEBUG=bindings` that `libalien_audio_gpu.so` and
  `libtorch_cuda.so` bind `cublasLtMatmul` to the exact same `libcublasLt.so.13.5.1.27` ELF object
  (`NT_GNU_BUILD_ID = 0896f94b934882f444cfee006c9f21f189820cce`).

## Building & Running

Build the Pure-Alien shared library (`build/audio_gpu/libalien_audio_gpu.so`) and standalone CLI (`build/audio_gpu/alien_audio_gpu`) with zero `nvcc` dependency:

```sh
make -C ext/ml/audio_gpu all CUDA_ROOT=/usr/local/cuda
```

Run Gate C and Gate P verification:

```sh
CUDA_ROOT=/usr/local/cuda ./build/alien-run --lib-dir lib bench/ml/audio_gpu/run_gate_c.aln
```

Transcribe an audio file (greedy or beam=5, plain text or SRT). Ensure the toolkit's `libcublasLt.so` directory (`$CUDA_ROOT/lib64` or `$CUDA_ROOT/lib`) is on the runtime loader path (do not add the `stubs/` directory at runtime so the real NVIDIA driver `libcuda.so.1` is loaded):

```sh
LD_LIBRARY_PATH="${CUDA_ROOT:-/usr/local/cuda}/lib64:${CUDA_ROOT:-/usr/local/cuda}/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
./build/audio_gpu/alien_audio_gpu \
  --model-dir /path/to/whisper-large-v3 \
  --wav input.wav \
  --beam-size 5 \
  --timestamps \
  --format srt
```

See the full design specification in [ALIEN-AUDIO-GPU-DESIGN.md](../designs/ml/alien-audio-gpu-design.md).
