# AlienEmbed: Zero-KV Embedding and Multimodal Serving Engine

`AlienEmbed` ([`ext/ml/embed/`](../../ext/ml/embed/), [`bench/ml/embed/`](../../bench/ml/embed/)) is a dedicated, zero-Python, zero-KV-cache embedding and multimodal serving engine written in compiled Pure Alien (`.aln`) and fused CUDA (`libalien_embed_cuda.so`). It serves prefill-only text, vision, and vision-language embedding workloads without paying the persistent KV-cache memory reservations, Python GIL/dispatcher stalls, or batch padding waste of general-purpose autoregressive LLM servers.

## 1. Architecture Overview

- **Zero Persistent KV Cache (`0 B` KV allocation):**
  - Embedding inference executes a single prefill forward pass per item with zero decode steps and zero sampling.
  - `AlienEmbed` allocates zero bytes of paged KV cache. Live K/V tensors exist transiently within each transformer block inside one static, non-aliasing device activation arena owned exclusively by the FIFO compute stream (`S_compute`).
- **3-Slot Generation-Tagged Ping-Pong Pipeline and Bucketed CUDA Graphs:**
  - Three independent slots (`slot in {0, 1, 2}`) follow a strict `FREE -> FILLING -> SUBMITTED -> DONE -> FREE` state machine with 64-bit generation leases, per-slot pinned host I/O buffers, per-slot device input and output buffers, and explicit 3-stream CUDA event dependencies (`S_h2d -> S_compute -> S_d2h`).
  - Each `(slot, bucket)` pair captures an isolated `CUgraphExec` across a 16-bucket geometric ladder (`64` to `16,384` tokens), eliminating per-layer CPU launch overhead while overlapping host tokenization/image-decode, H2D DMA, GPU compute, and D2H readback.
- **Fused Zero-Spill Pure-Alien `.aln -> PTX 7.0` Kernels (`sm_80..sm_120`, zero `nvcc`):**
  - Unpadded variable-length (`cu_seqlens`) FlashAttention-2 ([`lib/ml/ptx_mods/ae_ptx_flash.aln`](../../lib/ml/ptx_mods/ae_ptx_flash.aln)) using hardware `ldmatrix.x4` / `ldmatrix.x4.trans`, `mma.sync.aligned.m16n8k16`, and predicated `cp.async` loads across `Dh in {64, 72->80, 128}` (causal and bidirectional, GQA).
  - In-place zero-V-copy fused QK-RMSNorm + 1D RoPE / 3D interleaved MRoPE directly on packed QKV buffers (`ae_qknorm_rope_inplace_bf16`).
  - Vectorized 128-bit (`uint4`, 8x BF16) single-HBM-read RMSNorm, exact two-pass centered LayerNorm, SwiGLU, GELU, segment-aware split-T ragged pooling, and subnormal-safe / overflow-safe scaled FP32 L2 normalization ([`lib/ml/ptx_mods/ae_ptx_norms.aln`](../../lib/ml/ptx_mods/ae_ptx_norms.aln), [`lib/ml/ptx_mods/ae_ptx_ops.aln`](../../lib/ml/ptx_mods/ae_ptx_ops.aln), [`lib/ml/ptx_mods/ae_ptx_pool.aln`](../../lib/ml/ptx_mods/ae_ptx_pool.aln)).
  - Empirically autotuned Pure-Alien cuBLASLt BF16 and W8A8 INT8 Tensor Core GEMM planner ([`ext/ml/embed/ae_gemm.aln`](../../ext/ml/embed/ae_gemm.aln)).
  - Complete Vision Patch Encoder ([`lib/ml/ptx_mods/ae_ptx_vit.aln`](../../lib/ml/ptx_mods/ae_ptx_vit.aln)) supporting both `SigLIP2` (27-layer ViT + exact `SiglipMultiheadAttentionPoolingHead` MAP head with zero probe residual) and `Qwen3-VL-8B` (batched ragged 27-layer ViT with 2D Vision RoPE, bilinear 48x48 positional interpolation, Main 2x2 spatial merger, 3 DeepStack mergers at layers `[8, 16, 24]`, and two-step BF16 DeepStack residual injection into LM layers `[0, 1, 2]`).
  - Strict pre-enqueue M3 validation rejects out-of-bounds token IDs, invalid coordinates, empty sequences, orphan visual tokens/markers, and geometry mismatches before touching the GPU.
- **Compiled Pure-Alien (`.aln`) Front-End (`ext/ml/embed/`):**
  - Multi-listener `SO_REUSEPORT` ACR HTTP/1.1 server ([`embed_serve.aln`](../../ext/ml/embed/embed_serve.aln)) exposing `POST /v1/embeddings` (OpenAI-compatible JSON with `float` or `base64` encoding), `POST /v1/embed/bin` (strict checked `AE01` compact binary wire protocol), `GET /health`, and `GET /metrics`.
  - Decoupled Submitter and Completer actors with non-blocking `ae-query-slot` polling, unique request-ID correlation (`rid`), adaptive coalescing (`0 ms` when GPU is idle for low interactive latency, `2 ms` under load for high throughput), and ordered actor quiescence on shutdown.
  - Pure-`.aln` parallel Qwen3 ByteLevel BPE tokenizer ([`embed_tok.aln`](../../ext/ml/embed/embed_tok.aln)) achieving `45M+ tok/s` with zero Python GIL and zero `i32-vec` repack overhead.
  - Pure-`.aln` JPEG/WebP decode and bilinear resize pipeline ([`embed_img.aln`](../../ext/ml/embed/embed_img.aln) built on [`lib/image_mods/jpeg.aln`](../../lib/image_mods/jpeg.aln), [`lib/image_mods/jpeg_thumb.aln`](../../lib/image_mods/jpeg_thumb.aln), [`lib/webp_mods/webp.aln`](../../lib/webp_mods/webp.aln), [`lib/image_mods/image_ops.aln`](../../lib/image_mods/image_ops.aln)) and `O(B)` 64-bin length-sorted ragged batch packer ([`embed_packer.aln`](../../ext/ml/embed/embed_packer.aln)).

## 2. Repository Layout

- [`ext/ml/embed/alien_embed_cuda.h`](../../ext/ml/embed/alien_embed_cuda.h): Canonical versioned C ABI header (`AE_ABI_VERSION = 1`).
- [`lib/ml/ptx_mods/ae_ptx_common.aln`](../../lib/ml/ptx_mods/ae_ptx_common.aln),
  [`ae_ptx_flash.aln`](../../lib/ml/ptx_mods/ae_ptx_flash.aln), [`ae_ptx_norms.aln`](../../lib/ml/ptx_mods/ae_ptx_norms.aln),
  [`ae_ptx_ops.aln`](../../lib/ml/ptx_mods/ae_ptx_ops.aln), [`ae_ptx_pool.aln`](../../lib/ml/ptx_mods/ae_ptx_pool.aln),
  [`ae_ptx_vit.aln`](../../lib/ml/ptx_mods/ae_ptx_vit.aln), [`ae_ptx_all.aln`](../../lib/ml/ptx_mods/ae_ptx_all.aln): Pure
  `--caps none` `.aln -> PTX 7.0 sm_80` GPU kernels (`32/32` kernels verified at 0 stack and 0 spills across
  `sm_80..sm_120`, zero `nvcc`, 4-tool `compute-sanitizer` `0/0/0/0` on live A100).
- [`ext/ml/embed/ae_safetensors.aln`](../../ext/ml/embed/ae_safetensors.aln),
  [`ae_gemm.aln`](../../ext/ml/embed/ae_gemm.aln), [`ae_state.aln`](../../ext/ml/embed/ae_state.aln),
  [`ae_loader.aln`](../../ext/ml/embed/ae_loader.aln), [`ae_forward.aln`](../../ext/ml/embed/ae_forward.aln),
  [`ae_validate.aln`](../../ext/ml/embed/ae_validate.aln), [`ae_engine.aln`](../../ext/ml/embed/ae_engine.aln):
  Pure-Alien Safetensors loader, cuBLASLt planner, 3-slot ping-pong manager, CUDA Graph engine, and C/FFI
  entry points (zero `.cu`/`.cuh`, paired with the 14-line
  [`ae_lease_abi.c`](../../ext/ml/embed/ae_lease_abi.c) by-value `AeSlotLease` forwarding shim and shared
  [`../hopper/h100_cu_driver.c`](../../ext/ml/hopper/h100_cu_driver.c)).
- [`ext/ml/embed/embed_ffi.aln`](../../ext/ml/embed/embed_ffi.aln), `embed_tok.aln`, `embed_img.aln`, `embed_packer.aln`, `embed_serve.aln`, [`embed_vision.aln`](../../ext/ml/embed/embed_vision.aln), [`bench_text_stock.aln`](../../ext/ml/embed/bench_text_stock.aln): Compiled Pure-`.aln` server, tokenizer, image decoder, ragged batcher, and offline drivers.
- `bench/ml/embed/`: Pure-Alien deterministic corpus generator ([`gen_corpora.aln`](../../bench/ml/embed/gen_corpora.aln) + capability-free core [`gen_corpora_core.aln`](../../bench/ml/embed/gen_corpora_core.aln)), Gate A numerical parity tests ([`gate_a_parity.aln`](../../bench/ml/embed/gate_a_parity.aln) with its PyTorch reference worker `gate_a_parity.py`, tested without a GPU by [`gate_a_parity_test.aln`](../../tests/ml/embed/gate_a_parity_test.aln), and `gate_a_qwen3vl.py`), PyTorch and vLLM baseline runner (`run_baselines.py`), online HTTP head-to-head driver ([`bench_online_http.aln`](../../bench/ml/embed/bench_online_http.aln), tested without a GPU by [`bench_online_http_test.aln`](../../tests/ml/embed/bench_online_http_test.aln)), and verified scorecard (`results.json`).

## 3. Building and Running

- Build the CUDA shared library and verify 0 spills on `sm_80` and `sm_90a`:
  - `make -C ext/ml/embed CUDA_ROOT=/usr/local/cuda all`
- Run NVIDIA Compute Sanitizer `memcheck` on boundary fixtures (1-token, 63, 64, 65, 129):
  - `make -C ext/ml/embed CUDA_ROOT=/usr/local/cuda memcheck`
- Run Gate A on GPU 0 (numerical parity, isolation and safety checks). It needs `models/qwen3-embed-0.6b`, `models/siglip2-so400m-384`, and a `python3` with PyTorch and Transformers for the references:
  - `make -C ext/ml/embed CUDA_ROOT=/usr/local/cuda gate-a`
  - This Alien program has not run on a GPU yet. The Gate A results below were measured with the Python program that it replaced.
- Compile the Pure-`.aln` online HTTP server and offline vision/text executables:
  - `make -C ext/ml/embed aln`
- Generate the deterministic text, Vision-SigLIP2 (JPEG/WebP), and Qwen3-VL-8B multimodal corpora in pure Alien (zero Python, NumPy, PIL, or checkpoint downloads):
  - `build/alien-run --lib-dir lib --lib-dir bench/ml/embed bench/ml/embed/gen_corpora.aln`
- Start the online HTTP/1.1 + `AE01` binary server on port 8081:
  - `AE_MODE=serve AE_PORT=8081 AE_MODEL_DIR=./models/qwen3-embed-0.6b AE_TOK_FILE=./models/qwen3-embed-0.6b/qwen3.tiktoken ALIEN_ACR_WORKERS=16 ./ext/ml/embed/alien-embed-serve`
- Benchmark the server against `vllm serve` on GPU 0. `--help` lists all options and their defaults:
  - `build/alien-run --lib-dir lib --lib-dir bench/ml/embed bench/ml/embed/bench_online_http.aln`

### Request Deadlines and Coalescing

The server reads `AE_REQ_TIMEOUT_MS` and `AE_COALESCE_MS` once at startup, in `serve` mode only. A value that is empty or is not a plain decimal integer (for example `5ms` or a value with spaces) silently takes the default rather than failing startup, so check the spelling if a setting seems to have no effect. A well-formed decimal outside the 61-bit `i64` range (`[-1152921504606846976, 1152921504606846975]`) is the exception: the typed `env-int` return raises `i64 overflow` at startup, before any clamping gets a chance to run.

- **`AE_REQ_TIMEOUT_MS` (default `30000`, clamped to `[10, 2147483647]`):** One monotonic deadline per request, shared by the waiting caller and the queued work itself.
  - The clock starts after the request has been validated and tokenized, at the moment it joins the batcher. Parsing, tokenization, and response formatting sit outside it.
  - The deadline covers everything in between: queueing and coalescing, batch packing, waiting for a free slot, GPU execution, and the reply.
  - A request that runs out of time gets `504` with `{"error":"inference timeout"}` on both `POST /v1/embeddings` and `POST /v1/embed/bin`.
  - Expired requests leave the batch instead of consuming GPU time, and the survivors are repacked without gaps. Work already submitted to the GPU is not cancelled; the completer retires its slot normally and simply has no caller left to answer.
- **`AE_COALESCE_MS` (default `-1`, clamped above at `5000`):** How long the submitter collects requests after taking the first one of a batch.
  - Any negative value means adaptive. When a batch is already in flight, the submitter waits up to `2 ms` for each next request; when the GPU is idle, it does not wait at all, which keeps interactive traffic off the batching clock. Note that the `2 ms` is an idle gap rather than a total, so a steady trickle of arrivals can hold a batch open for longer than `2 ms` overall.
  - `0` disables waiting entirely: the batch takes whatever is already queued and goes.
  - A positive value is one total window that arrivals do not restart. The window is capped at the first request's deadline, so a value at or near `AE_REQ_TIMEOUT_MS` can spend the whole timeout and return `504`. Keep it well below `AE_REQ_TIMEOUT_MS`. Expiry stops the waiting rather than cutting the batch off mid-mailbox: the submitter switches to a non-blocking drain and still takes requests that were already queued, until the mailbox empties or a budget closes the batch.
  - Budgets close the batch in every mode. Collection stops once `AE_BATCH_SEQS` or `AE_BATCH_TOKENS` is full, and a request that would overflow either budget starts the next batch whole rather than being split. Requests that expired while queued get their `504` and do not count against either budget.

## 4. Verification and Benchmark Results (`1x NVIDIA A100 80GB SXM4`, BF16)

All parity and throughput checks were executed on the same `1x NVIDIA A100 80GB SXM4` GPU (`CUDA 12.8`)
using real public HuggingFace checkpoints (`Qwen/Qwen3-Embedding-0.6B`, `google/siglip2-so400m-patch14-384`,
and `Qwen/Qwen3-VL-8B-Instruct`), compared against live tuned `vLLM 0.35.0` (`--runner pooling`, BF16,
`max_num_batched_tokens=16384`, `max_num_seqs=256`, prefix caching disabled for unique-item realism) and
`PyTorch 2.14.0+cu130` (`torch.compile` and HuggingFace SDPA BF16). Full machine-readable data lives in
[`bench/ml/embed/results.json`](../../bench/ml/embed/results.json).

### Correctness, Memory Safety, and Numerical Parity

- **PTX Spill Gate (`ptxas -v`):** `32/32` kernels at `0 bytes stack frame, 0 bytes spill stores, 0 bytes spill loads` on both `sm_80` (A100) and `sm_90a` (Hopper, compile-verified).
- **Compute Sanitizer (`memcheck`):** `0 errors`.
- **`Qwen/Qwen3-Embedding-0.6B` (12 mixed lengths from `1` to `1042`; the last asks for `2048` tokens, but its text has only `1041`):** `min_cos = 0.999445`, `mean_cos = 0.999887` vs PyTorch FP32 (`0.999787` vs HF-BF16 and live `vllm serve` HTTP), `1.000000` Graph vs Eager, `1.000000` permutation invariance, and `0.00000000` neighbor-perturbation diff.
- **`google/siglip2-so400m-patch14-384` (27L ViT + exact MAP head):** `min_cos = 0.999952` vs PyTorch FP32 (`0.999957` vs HF-BF16).
- **`Qwen/Qwen3-VL-8B-Instruct` (27L batched ViT + Main & 3 DeepStack mergers + 3D MRoPE + 36L LM):** `cos = 0.999658` to `0.999750` vs HF-BF16 across multimodal and text-only items packed in the same ragged batch; bit-exact 3D MRoPE position index parity.
- **Pure-`.aln` Qwen3 Tokenizer Exactness:** `1,009 / 1,009` (`100.0%`) exact token-ID match vs HuggingFace `AutoTokenizer` across ASCII, contractions, digits, punctuation, accented Latin, Japanese, and Chinese at `45M+ tok/s`.

### Offline Throughput (End-to-End Including Tokenization and Image Decode)

- **Text-200 (`Qwen/Qwen3-Embedding-0.6B`, 512 docs x 200 tokens):**
  - `AlienEmbed`: `891.8 QPS` (`178,359 tok/s`, `0.311 GPU-hrs/1M`, `1,594 MB` HBM, `0 B` KV cache, `2.01 ms` BPE tokenization).
  - `PyTorch torch.compile` (sorted): `630.1 QPS` (`AlienEmbed` is `1.42x` faster).
  - `vLLM 0.35.0` (tuned): `428.0 QPS`, `69,086 MB` HBM (`AlienEmbed` is `2.08x` faster at `43.4x` less HBM).
  - `PyTorch HF-Padded64`: `386.9 QPS` (`AlienEmbed` is `2.31x` faster).
- **Text-Mixed (`Qwen/Qwen3-Embedding-0.6B`, 512 docs, empirical p50=98 / p95=305 / p99=353 tokens):**
  - `AlienEmbed`: `1,436.3 QPS` (`180,496 tok/s`, `0.193 GPU-hrs/1M`, `1,594 MB` HBM, `0 B` KV cache).
  - `PyTorch torch.compile` (sorted): `734.7 QPS` (`AlienEmbed` is `1.96x` faster).
  - `vLLM 0.35.0` (tuned): `611.1 QPS`, `69,086 MB` HBM (`AlienEmbed` is `2.35x` faster).
  - `PyTorch HF-Padded64`: `198.6 QPS` (`AlienEmbed` is `7.23x` faster).
- **Text-450 (`Qwen/Qwen3-Embedding-0.6B`, 256 docs x 450 tokens):**
  - `AlienEmbed`: `381.3 QPS` (`171,583 tok/s`, `0.728 GPU-hrs/1M`, `1,594 MB` HBM).
  - `PyTorch torch.compile` (sorted): `267.3 QPS` (`AlienEmbed` is `1.43x` faster).
  - `vLLM 0.35.0` (tuned): `211.0 QPS` (`AlienEmbed` is `1.81x` faster).
  - `PyTorch HF-Padded64`: `174.6 QPS` (`AlienEmbed` is `2.18x` faster).
- **Long-Stress (`Qwen/Qwen3-Embedding-0.6B`, 128 docs, 450 to 2,048 tokens):**
  - `AlienEmbed`: `114.5 QPS` (`144,233 tok/s`, `2.427 GPU-hrs/1M`, `1,594 MB` HBM).
  - `vLLM 0.35.0` (tuned): `75.2 QPS` (`AlienEmbed` is `1.52x` faster).
  - `PyTorch torch.compile` (sorted): `63.3 QPS` (`AlienEmbed` is `1.81x` faster).
  - `PyTorch HF-Padded64`: `27.7 QPS` (`AlienEmbed` is `4.13x` faster).
- **Vision-SigLIP2 (`google/siglip2-so400m-patch14-384`, 70% JPEG + 30% WebP, full IDCT decode + resize + 27L ViT + MAP head):**
  - `AlienEmbed`: `210.5 images/sec` (`1.319 GPU-hrs/1M`, `1,894 MB` HBM, `0 B` KV cache).
  - `PyTorch torch.compile`: `98.4 images/sec` (`AlienEmbed` is `2.14x` faster).
  - `PyTorch HF`: `94.7 images/sec` (`AlienEmbed` is `2.22x` faster).
- **Multimodal-Qwen3-VL-8B (`Qwen/Qwen3-VL-8B-Instruct`, 576x576 JPEG/WebP = 324 vision tokens + 16 to 2,048 text tokens):**
  - `AlienEmbed`: `18.92 items/sec` (`14.68 GPU-hrs/1M`, `17,144 MB` HBM, `0 B` KV cache).
  - `vLLM 0.35.0` (tuned): `15.94 items/sec` (`17.42 GPU-hrs/1M`, `69,680 MB` HBM; `AlienEmbed` is `1.19x` faster at `3.88x` less HBM).
  - `PyTorch HF-Sorted16`: `9.99 items/sec` (`27.80 GPU-hrs/1M`; `AlienEmbed` is `1.89x` faster).
  - `PyTorch HF-Padded16`: `6.52 items/sec` (`42.62 GPU-hrs/1M`; `AlienEmbed` is `2.90x` faster).

### Online HTTP/1.1 Server (`POST /v1/embeddings` vs Live `vllm serve 0.35.0`)

- **Text-200 (`c = 64`, matched JSON + base64, 0 errors):** `AlienEmbed` `680.8 QPS`, `p50 = 88.0 ms`, `p99 = 117.8 ms`, `2,136 MB` NVML HBM vs `vllm serve 0.35.0` `452.6 QPS`, `p50 = 137.9 ms`, `p99 = 166.0 ms`, `69,086 MB` HBM (`1.50x` QPS, `1.41x` lower p99, `32.3x` less HBM).
- **Text-Mixed (`c = 64`, matched JSON + base64, 0 errors):** `AlienEmbed` `826.9 QPS`, `p50 = 55.7 ms` vs `vllm serve 0.35.0` `492.6 QPS`, `p50 = 125.8 ms` (`1.68x` QPS, `2.26x` lower p50).
- **Text-200 (`c = 64`, matched JSON + float array, 0 errors):** `AlienEmbed` `553.0 QPS`, `p50 = 85.9 ms` vs `vllm serve 0.35.0` `443.0 QPS`, `p50 = 137.2 ms` (`1.25x` QPS).
- **Text-200 Interactive (`c = 1`, 0 errors):** `AlienEmbed` `232.2 QPS`, `p50 = 3.99 ms`, `p99 = 11.26 ms` vs `vllm serve 0.35.0` `47.5 QPS`, `p50 = 20.54 ms`, `p99 = 25.97 ms` (`5.15x` lower p50 latency, `4.89x` QPS).
- **Compact Binary Tier (`POST /v1/embed/bin`, `AE01`, `c = 64`, 0 errors):** `AlienEmbed` `691.9 QPS`, `p50 = 87.2 ms`, `p99 = 104.6 ms` (`1.59x` lower p99 than `vllm serve` JSON).
