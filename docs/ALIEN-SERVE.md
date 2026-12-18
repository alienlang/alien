# AlienServe: Single-Binary Pure-Alien + Direct CUDA LLM Serving Engine

AlienServe is an end-to-end, single-binary, zero-Python continuous-batching LLM inference server written in compiled Pure Alien (`ext/ml/serve/alien_serve.aln`) and linked directly in-process with a direct CUDA inference engine (`ext/ml/serve/alien_serve_cuda.cu`, `as_kernels.cuh`, `alien_serve_cuda.h`).

## Architecture

- Single stripped ELF binary (2.0 MB stripped on x86_64 Linux), dynamically linked only against `libcudart`, `libcublasLt`, `libstdc++`, `libm`, `libc`, and `libpthread` (zero Python, zero PyTorch, zero Triton, zero IPC).
- Compiled Pure-Alien control plane (`ext/ml/serve/alien_serve.aln`): ACR M:N epoll HTTP/1.1 and SSE server (`/v1/completions`, `/v1/chat/completions`, `/v1/models`, `/health`, `/metrics`), per-connection BPE tokenizer (`ml.llama3_tokenizer` with Llama-3 and Qwen3 ChatML special tokens), 56-bit keyed Radix prefix cache with `O(log K)` indexed binary min-heap LRU eviction and `O(1)` `evictable-cnt` / `kid-cnt` tracking, `O(1)` amortized two-list FIFO waiting queue with membership-checked `O(1)` tombstone cancellation, 2-slot pipelined scheduler with block-table delta budgeting (8,192 cap), UTF-8 character-boundary cross-token stop withholding, fail-closed CUDA error handling, and preemption cooldown progress guarantees.
- Direct CUDA engine (`ext/ml/serve/alien_serve_cuda.cu`, `as_kernels.cuh`): compiled for `sm_80`, `compute_80` PTX, and `sm_90a` with 0 bytes stack frame, 0 register spills across all 54 ptxas entries, and 0 float atomics. Includes layer-outermost paged KV cache, Ampere `mma.sync.aligned.m16n8k16` Paged FlashAttention-2 prefill, 1-warp Ampere MMA + hardware zero-fill `cp.async` GQA-4 FlashDecoding, direct BF16 GEMV for M=1, startup-autotuned cuBLASLt GEMMs, exact-scale AutoAWQ W4A16 with Marlin-style coalesced Tensor Core MMA (M=2..32), CUDA Graph capture (14 buckets 1..256 x 2 pipeline slots), Qwen3 QK-Norm, and exact 16-bit BF16 order-key GPU `top_k` / `top_p` / Philox sampling.

## Build and Run

Build from the repository root (requires `nvcc` and a built `build/alien` compiler):

- `make -C ext/ml/serve ALIEN=../../../build/alien ALIEN_LIB=../../../lib CUDA_HOME=/usr/local/cuda`
- Run OpenAI-compatible server: `./ext/ml/serve/build/alien-serve-stripped --model /path/to/model --port 8000 --gpu-mem-util-milli 900 --max-num-seqs 256 --max-num-batched-tokens 4096 --max-model-len 8192`

## Verification and Benchmarks (NVIDIA A100-SXM4-80GB)

Verification suite (`bench/ml/serve/gate_a.py`):

- Llama-3.1-8B-Instruct BF16 vs PyTorch BF16: prefill cosine 0.999933, teacher-forced 8-step decode min cosine 0.999880, median abs error 0.01562, Top-1 exact, GPU `top_k=3` exact, padded CUDA Graph bucket 4 (B=3) verified.
- Qwen3-8B BF16 (QK-Norm) vs PyTorch BF16: prefill cosine 0.999831, teacher-forced 8-step decode min cosine 0.999798, median abs error 0.03516, Top-1 exact, greedy 32/32 exact, padded CUDA Graph bucket 4 (B=3) verified.
- AutoAWQ W4A16 (Llama-3.1-8B-Instruct-AWQ and Qwen3-8B-AWQ): exact AutoAWQ FP32 dequant max abs error 0.000000 (bit-exact 0.0); cross-path decode logit consistency M=1 vs M=16/32/48 cosine >= 0.999932 with identical Top-1 across all four paths.
- HTTP/SSE and scheduler invariants: 13/13 strict HTTP 400 validation, native special-token chat encoding, UTF-8 cross-token SSE stop withholding, 40-way 2K-prefix burst (>5,400 block deltas), 6/6 Unicode/CJK/Emoji tokenizer parity, 4,762-token multi-chunk prefill, forced deep-chain Radix eviction (39 evictions, 0 leaks), and exact 5-state KV conservation.

Head-to-head concurrent HTTP/SSE benchmarks (`bench/ml/serve/bench_harness.py`, identical SHA-256-verified prompts, 100% exact 128 output tokens, true cold-start `Popen` to `/v1/models` 200):

- Cold start ready time (Llama-3.1-8B BF16 / Qwen3-8B BF16 / Llama-3.1-8B AWQ): AlienServe 9.59 s / 8.93 s / 6.48 s vs SGLang 1.0.0 80.43 s / 70.01 s / N/A and vLLM 0.35.0 85.55 s / 96.67 s / 88.36 s (7.8x to 13.6x faster).
- Host peak RSS: AlienServe 674 MB to 1,376 MB (Qwen3) and 680 MB to 3,328 MB (Llama-3.1) vs vLLM 4,187 to 4,228 MB and SGLang 5,705 to 5,807 MB.
- Single-stream W1 (c=1, BF16): AlienServe 91.7 tok/s (Llama-3.1) and 89.3 tok/s (Qwen3) vs SGLang 87.1 / 85.9 tok/s and vLLM 85.9 / 83.8 tok/s.
- Open-loop Poisson W4 (12 QPS, BF16, 100% goodput): AlienServe 1,323.8 tok/s (TPOT p99 27.25 ms, Llama-3.1) and 1,325.1 tok/s (TPOT p99 28.19 ms, Qwen3) vs vLLM 1,321.2 / 1,324.3 tok/s (TPOT p99 29.26 / 28.55 ms) and SGLang 1,319.6 / 1,320.9 tok/s (TPOT p99 36.08 / 33.72 ms).
- Active WIP (optimization in progress): high-concurrency BF16 W2/W3 trailing rows (Llama-3.1 W2_c16 925 vs 952/939 tok/s, W3 2,115 vs 2,145/2,340 tok/s; Qwen3 W2_c64 1,810 vs 1,872/1,858 tok/s, W3 2,188 vs 2,211/2,506 tok/s) and AWQ W4A16 vs vLLM `awq_marlin` (W1 151.5 vs 177.6 tok/s, W2_c16 901 vs 1,307 tok/s, W2_c128 1,642 vs 1,850 tok/s, W3 1,612 vs 2,417 tok/s).
