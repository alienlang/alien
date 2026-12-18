# AlienServe: Single-Binary Pure-Alien + Direct CUDA LLM Serving Engine

AlienServe is an end-to-end, single-binary, zero-Python continuous-batching LLM inference server written in compiled Pure Alien ([`ext/ml/serve/alien_serve.aln`](../ext/ml/serve/alien_serve.aln)) and linked directly in-process with a direct CUDA inference engine ([`ext/ml/serve/alien_serve_cuda.cu`](../ext/ml/serve/alien_serve_cuda.cu), `as_kernels.cuh`, [`as_fsm.h`](../ext/ml/serve/as_fsm.h), [`alien_serve_cuda.h`](../ext/ml/serve/alien_serve_cuda.h)).

## Architecture

- Single stripped ELF binary (`2.8 MB` stripped on x86_64 Linux), dynamically linked only against `libcudart`, `libcublasLt`, `libstdc++`, `libm`, `libgcc_s`, and `libc` (zero Python, zero PyTorch, zero Triton, zero IPC).
- Compiled Pure-Alien control plane (`ext/ml/serve/alien_serve.aln`): ACR M:N epoll OpenAI-compatible HTTP/1.1 and SSE server (`/v1/completions`, `/v1/chat/completions`, `/v1/models`, `/health`, `/metrics`) with `:max-body-bytes 655360` (640 KiB per-connection ingress cap), Unix wall-clock `created` timestamps, supervised 2-phase tokenizer admission broker (`256` max concurrent jobs, `64 MiB` max queued body bytes, exact top-level `response_format` lane isolation on workers `0..1` and plain traffic on workers `2..7`, monotonic collision-free integer tags, per-request nonce matching, hang-free FIFO abort cleanup, and built-in `--selftest-broker` verification), strict fixnum/f64 HTTP `400` and CLI validation, 56-bit keyed Radix prefix cache with `O(log K)` indexed binary min-heap LRU eviction, non-head-of-line-blocking cross-iteration cold shared-prefix coalescing, exact post-scheduling cascade selection, linear `O(B)` batch completion compaction, UTF-8 character-boundary cross-token stop withholding, fail-closed CUDA error handling, and `O(1)` incremental suffix n-gram speculative drafting (`--spec-ngram-k`).
- Direct CUDA engine (`ext/ml/serve/alien_serve_cuda.cu`, `as_kernels.cuh`, `as_fsm.h`): compiled for `sm_80`, `compute_80` PTX, and `sm_90a` strictly without `--use_fast_math`, with `0 bytes` stack frame, `0` register spills across all `76/76` ptxas entries (`38` kernels x `2` architectures), and `0` floating-point atomics:
  - Marlin-class W4A16 AutoAWQ Tensor Core MMA (`k_awq_marlin_v4` + `k_awq_marlin_v7_bn64` BN64 in-SMEM Split-K=2) with fused direct FP16 RMSNorm/SwiGLU/attention activation outputs, full-FP32-accumulated `M=1` GEMV, and full Llama-3.1-8B-AWQ + Qwen3-8B-AWQ support.
  - Fused GPU-resident AlienFSM structured JSON decoding (`as_fsm.h`, `k_apply_fsm_binds`, `k_fsm_apply_mask_bf16`, `k_fsm_advance_state`) executing directly inside CUDA Graphs with zero host synchronizations per token.
  - 8-way Shared-Prefix Cascade FlashDecoding (`k_gqa_flash_decode_cascade`), GQA-4 shared-KV 2-stage `cp.async` Paged FlashAttention-2 prefill (`k_paged_flash_prefill_gqa4`), and dual CUDA Graph capture (`decode_graphs` + `decode_graphs_cascade`).
  - In-graph lossless speculative decoding verification (`k_spec_verify_accept` captured in `spec_verify_graphs[K-1][slot]`) with GPU-side point-mass Leviathan/Chen acceptance, cancellation-free residual sampling, bonus token emission, and KV rewind.
  - Fail-closed startup-only cuBLASLt autotuning (rejecting inplace atomic reduction schemes), Qwen3 QK-Norm, and exact 16-bit BF16 order-key GPU `top_k` / `top_p` / Philox sampling.

## Build and Run

Build from the repository root (requires `nvcc` and a built `build/alien` compiler):

- `make -C ext/ml/serve ALIEN=../../../build/alien ALIEN_LIB=../../../lib CUDA_HOME=/usr/local/cuda`
- Run CPU-only host + verbatim `k_sample_rows` + real-engine mock-CUDA E2E tests: `make test-ml-serve`
- Run broker boundary self-test: `./ext/ml/serve/build/alien-serve-stripped --selftest-broker`
- Run OpenAI-compatible server: `./ext/ml/serve/build/alien-serve-stripped --model /path/to/model --port 8000 --gpu-mem-util-milli 900 --max-num-seqs 256 --max-num-batched-tokens 4096 --max-model-len 8192 [--spec-ngram-k 5]`

## Headline Benchmark Scorecard (41 Workloads on 1x NVIDIA A100-SXM4-80GB)

All 41 benchmark workloads were measured on a single idle `NVIDIA A100-SXM4-80GB` (CUDA 13.0, driver 590.x, Ubuntu/Linux) comparing AlienServe (`2.8 MB` stripped single binary) against tuned `vLLM 0.35.0` and `SGLang 1.0.0` on identical prompts and model checkpoints:

- **Core serving and AWQ W4A16 (4 models x 6 workloads = 24 workloads):** `18/24` clear wins (`>= +1.0%` vs fastest baseline), `4/24` within the `+/-1.0%` reporting band (parity), `2/24` `Active WIP (optimization in progress)` (`-1.1%` on Llama-3.1-8B-Instruct-AWQ W4 and Qwen3-8B-AWQ W4), and `21/24` outright highest throughput.
- **Structured JSON decoding (AlienFSM vs vLLM 0.35.0 xgrammar and SGLang 1.0.0 xgrammar, 2 models x 5 batch sizes = 10 workloads):** Qwen3-8B wins `5/5` (`+4.9%` to `+21.0%`, `100%` valid `262/262`, peak `4,140.7 tok/s` at `B=64`); Llama-3.1-8B-Instruct reaches `93.1` to `3,178.1 tok/s` (`261/262` valid with `1` invalid response at `B=64` under `max_tokens=96`; `2` wins, `2` within `1%` band, `1` Active WIP at `B=16`).
- **Long-prefix (2K/4K/8K) and 4-turn multi-turn Radix KV caching (Llama-3.1-8B-Instruct BF16, 4 workloads):** `+19.8%` at `P2K` (`2,043.0 tok/s`, `97.5%` cache hit), `+33.8%` at `P4K` (`1,783.8 tok/s`, `98.0%` cache hit), `+12.8%` at `P8K` (`825.6 tok/s`, `96.6%` cache hit), and parity throughput at `MultiTurn 4-turn c=16` (`1,064.4 tok/s` vs vLLM `1,065.8`, `-0.1%`, within the `1%` reporting band; MultiTurn TTFT p50 `196.5 ms` vs vLLM `138.2 ms` is Active WIP).
- **In-graph speculative decoding (Llama-3.1-8B-Instruct BF16, `--spec-ngram-k 5`, 3 workloads):** `2.35x` to `4.65x` speedup over target decoding (`440.8 tok/s` on `rag_extract` `+6.7%` vs vLLM, `224.4 tok/s` on `summary` `+56.9%` vs SGLang, `224.7 tok/s` on `code_edit` `-4.6%` vs SGLang Active WIP).
- **Cold-start and footprint:** `5.42` to `9.88 s` cold ready vs `70.01` to `141.43 s` for vLLM/SGLang (`8.1x` to `22.4x` faster startup per model); host peak RSS `812` to `974 MB`; stripped binary `2.8 MB`.
- **Methodology disclosures:** Each benchmark workload was measured in a single controlled A100 run per engine on the same idle GPU; differences within `+/-1.0%` are labeled "within the 1% reporting band". `SGLang 1.0.0` stalls during float16 CUDA graph capture for AWQ W4A16 on A100/CUDA 13, so AWQ comparisons are reported strictly against `vLLM 0.35.0`.

## Pillar 1: Core Serving and AWQ W4A16 Results (`bench/ml/serve/bench_harness.py`)

Llama-3.1-8B-Instruct BF16 (cold ready `9.88 s` vs vLLM `85.55 s`, SGLang `80.43 s`; RSS `914` to `974 MB`):

- `W1 (c=1)`: AlienServe `92.1 tok/s` (TTFT p50 `43.2 ms`, TPOT p50 `10.51 ms`) vs vLLM `85.9`, SGLang `87.1` (`+5.7%`)
- `W2 (c=16)`: AlienServe `946.6 tok/s` (TTFT p50 `402.9 ms`, TPOT p50 `13.63 ms`) vs vLLM `952.3`, SGLang `939.3` (`-0.6%`, within the 1% reporting band)
- `W2 (c=64)`: AlienServe `1,900.1 tok/s` (TTFT p50 `837.0 ms`, TPOT p50 `26.49 ms`) vs vLLM `1,798.9`, SGLang `1,781.5` (`+5.6%`)
- `W2 (c=128)`: AlienServe `2,119.1 tok/s` (TTFT p50 `1,345.4 ms`, TPOT p50 `46.01 ms`) vs vLLM `2,042.6`, SGLang `2,030.2` (`+3.7%`)
- `W3 (prefix c=64)`: AlienServe `2,751.0 tok/s` (TTFT p50 `607.8 ms`, TPOT p50 `18.42 ms`) vs vLLM `2,144.9`, SGLang `2,339.8` (`+17.6%`)
- `W4 (Poisson 12.0 QPS, 100% goodput)`: AlienServe `1,322.4 tok/s` (TTFT p99 `381.8 ms`, TPOT p99 `28.75 ms`) vs vLLM `1,321.2`, SGLang `1,319.6` (`+0.1%`, within the 1% reporting band)

Qwen3-8B BF16 (cold ready `8.02 s` vs vLLM `96.67 s`, SGLang `70.01 s`; RSS `812` to `859 MB`):

- `W1 (c=1)`: AlienServe `89.5 tok/s` (TTFT p50 `43.9 ms`, TPOT p50 `10.85 ms`) vs vLLM `83.8`, SGLang `85.9` (`+4.2%`)
- `W2 (c=16)`: AlienServe `939.0 tok/s` (TTFT p50 `446.3 ms`, TPOT p50 `13.40 ms`) vs vLLM `928.9`, SGLang `918.0` (`+1.1%`)
- `W2 (c=64)`: AlienServe `1,874.2 tok/s` (TTFT p50 `850.5 ms`, TPOT p50 `26.75 ms`) vs vLLM `1,871.9`, SGLang `1,858.4` (`+0.1%`, within the 1% reporting band)
- `W2 (c=128)`: AlienServe `2,117.7 tok/s` (TTFT p50 `1,430.0 ms`, TPOT p50 `45.18 ms`) vs vLLM `2,076.3`, SGLang `2,090.0` (`+1.3%`)
- `W3 (prefix c=64)`: AlienServe `2,679.0 tok/s` (TTFT p50 `660.9 ms`, TPOT p50 `18.79 ms`) vs vLLM `2,211.2`, SGLang `2,505.9` (`+6.9%`)
- `W4 (Poisson 12.0 QPS, 100% goodput)`: AlienServe `1,324.9 tok/s` (TTFT p99 `416.0 ms`, TPOT p99 `28.54 ms`) vs vLLM `1,324.3`, SGLang `1,320.9` (`+0.0%`, within the 1% reporting band)

Llama-3.1-8B-Instruct AWQ W4A16 (cold ready `5.42 s` vs vLLM `88.36 s`; RSS `818` to `868 MB`):

- `W1 (c=1)`: AlienServe `188.1 tok/s` (TTFT p50 `54.9 ms`, TPOT p50 `4.88 ms`) vs vLLM `177.6` (`+5.9%`)
- `W2 (c=16)`: AlienServe `1,335.5 tok/s` (TTFT p50 `448.7 ms`, TPOT p50 `8.27 ms`) vs vLLM `1,306.5` (`+2.2%`)
- `W2 (c=64)`: AlienServe `1,912.6 tok/s` (TTFT p50 `870.1 ms`, TPOT p50 `26.08 ms`) vs vLLM `1,767.2` (`+8.2%`)
- `W2 (c=128)`: AlienServe `2,035.4 tok/s` (TTFT p50 `1,302.8 ms`, TPOT p50 `50.47 ms`) vs vLLM `1,850.2` (`+10.0%`)
- `W3 (prefix c=64)`: AlienServe `2,804.8 tok/s` (TTFT p50 `627.2 ms`, TPOT p50 `17.86 ms`) vs vLLM `2,416.6` (`+16.1%`)
- `W4 (Poisson 12.0 QPS, 100% goodput)`: AlienServe `1,404.8 tok/s` (TTFT p99 `424.4 ms`, TPOT p99 `29.27 ms`) vs vLLM `1,421.0` (`-1.1%`, Active WIP)

Qwen3-8B-AWQ W4A16 (cold ready `6.32 s` vs vLLM `141.43 s`; RSS `851` to `896 MB`):

- `W1 (c=1)`: AlienServe `179.8 tok/s` (TTFT p50 `55.7 ms`, TPOT p50 `5.12 ms`) vs vLLM `165.8` (`+8.4%`)
- `W2 (c=16)`: AlienServe `1,293.2 tok/s` (TTFT p50 `444.1 ms`, TPOT p50 `8.84 ms`) vs vLLM `1,260.8` (`+2.6%`)
- `W2 (c=64)`: AlienServe `1,882.0 tok/s` (TTFT p50 `923.6 ms`, TPOT p50 `26.29 ms`) vs vLLM `1,730.9` (`+8.7%`)
- `W2 (c=128)`: AlienServe `1,987.0 tok/s` (TTFT p50 `1,538.2 ms`, TPOT p50 `51.60 ms`) vs vLLM `1,819.7` (`+9.2%`)
- `W3 (prefix c=64)`: AlienServe `2,718.6 tok/s` (TTFT p50 `604.2 ms`, TPOT p50 `19.52 ms`) vs vLLM `2,264.5` (`+20.1%`)
- `W4 (Poisson 12.0 QPS, 100% goodput)`: AlienServe `1,395.6 tok/s` (TTFT p99 `417.9 ms`, TPOT p99 `29.54 ms`) vs vLLM `1,411.0` (`-1.1%`, Active WIP)

## Pillar 2: GPU-Resident AlienFSM Structured JSON (`bench/ml/serve/bench_fsm_structured.py`)

Completion-length disclosure: Because AlienFSM emits compact canonical JSON without pretty-printing whitespace, mean constrained completion lengths are shorter than vLLM/SGLang (Llama-3.1: AlienServe `54.1` tokens vs vLLM `86.7` and SGLang `86.8`; Qwen3-8B: AlienServe `70.3` tokens vs vLLM `82.5` and SGLang `82.5`). All throughput metrics are reported in generated output tokens per second on identical prompts and JSON schemas.

Llama-3.1-8B-Instruct BF16 Structured JSON (cold compile overhead `265.4 ms` vs vLLM `1,176.4 ms`, SGLang `132.5 ms`; `261/262` valid under `max_tokens=96`):

- `B=1`: AlienServe `93.1 tok/s` (`6/6` valid, ITL p50 `10.51 ms`, `+1.7%` overhead vs unconstrained) vs vLLM `87.0`, SGLang `83.9` (`+7.0%`)
- `B=4`: AlienServe `335.6 tok/s` (`16/16` valid, ITL p50 `11.42 ms`, `+1.6%` overhead) vs vLLM `334.1`, SGLang `294.7` (`+0.4%`, within the 1% reporting band)
- `B=16`: AlienServe `1,177.1 tok/s` (`48/48` valid, ITL p50 `11.45 ms`, `+12.8%` overhead) vs vLLM `1,218.2`, SGLang `1,112.5` (`-3.4%`, Active WIP)
- `B=32`: AlienServe `2,101.0 tok/s` (`64/64` valid, ITL p50 `12.51 ms`, `+15.5%` overhead) vs vLLM `2,027.8`, SGLang `1,946.9` (`+3.6%`)
- `B=64`: AlienServe `3,178.1 tok/s` (`127/128` valid, ITL p50 `13.06 ms`, `+31.6%` overhead) vs vLLM `3,175.2`, SGLang `3,063.1` (`+0.1%`, within the 1% reporting band)

Qwen3-8B BF16 Structured JSON (cold compile overhead `281.8 ms` vs vLLM `1,168.6 ms`, SGLang `34.8 ms`; `262/262` valid = `100%`, `5/5` wins):

- `B=1`: AlienServe `90.7 tok/s` (`6/6` valid, ITL p50 `10.85 ms`, `+1.0%` overhead vs unconstrained) vs vLLM `81.4`, SGLang `82.2` (`+10.3%`)
- `B=4`: AlienServe `324.0 tok/s` (`16/16` valid, ITL p50 `11.73 ms`, `+2.8%` overhead) vs vLLM `309.0`, SGLang `301.8` (`+4.9%`)
- `B=16`: AlienServe `1,272.0 tok/s` (`48/48` valid, ITL p50 `11.60 ms`, `+5.7%` overhead) vs vLLM `1,089.2`, SGLang `1,039.1` (`+16.8%`)
- `B=32`: AlienServe `2,362.5 tok/s` (`64/64` valid, ITL p50 `12.46 ms`, `+4.6%` overhead) vs vLLM `2,026.3`, SGLang `1,859.3` (`+16.6%`)
- `B=64`: AlienServe `4,140.7 tok/s` (`128/128` valid, ITL p50 `12.92 ms`, `+12.5%` overhead) vs vLLM `3,422.4`, SGLang `3,181.9` (`+21.0%`)

## Pillar 3: Long-Prefix (2K/4K/8K) and Multi-Turn Radix KV (`bench/ml/serve/bench_radix_multiturn.py`)

Llama-3.1-8B-Instruct BF16:

- `P2K_c32`: AlienServe `2,043.0 tok/s` (`97.5%` KV cache hit, TTFT p50 `159.8 ms`, p99 `289.7 ms`) vs vLLM `1,705.6` (TTFT p50 `187.6 ms`), SGLang `1,445.6` (TTFT p50 `670.4 ms`) (`+19.8%`)
- `P4K_c32`: AlienServe `1,783.8 tok/s` (`98.0%` KV cache hit, TTFT p50 `260.4 ms`, p99 `476.0 ms`) vs vLLM `1,333.1` (TTFT p50 `299.3 ms`), SGLang `1,329.6` (TTFT p50 `637.9 ms`) (`+33.8%`)
- `P8K_c16`: AlienServe `825.6 tok/s` (`96.6%` KV cache hit, TTFT p50 `475.8 ms`, p99 `912.7 ms`) vs vLLM `732.2` (TTFT p50 `497.5 ms`), SGLang `662.4` (TTFT p50 `869.7 ms`) (`+12.8%`)
- `MultiTurn_4t_c16`: AlienServe `1,064.4 tok/s` (`94.1%` KV cache hit, TTFT p50 `196.5 ms`, turn2+ p50 `195.0 ms`) vs vLLM `1,065.8` (TTFT p50 `138.2 ms`), SGLang `958.1` (TTFT p50 `238.8 ms`) (`-0.1%` throughput within the 1% reporting band; MultiTurn TTFT p50 vs vLLM `138.2 ms` is Active WIP)

## Pillar 4: In-Graph Lossless Speculative Decoding (`bench/ml/serve/bench_spec_decode.py`)

Llama-3.1-8B-Instruct BF16 (`--spec-ngram-k 5`):

- `code_edit`: AlienServe target `93.8 tok/s` -> spec `K=5` `224.7 tok/s` (`2.40x` speedup, `2/3` exact cold case matches) vs vLLM `151.9`, SGLang `235.6` (`-4.6%` vs SGLang, Active WIP)
- `rag_extract`: AlienServe target `94.7 tok/s` -> spec `K=5` `440.8 tok/s` (`4.65x` speedup, `3/3` exact cold case matches) vs vLLM `413.0`, SGLang `339.0` (`+6.7%`)
- `summary`: AlienServe target `95.5 tok/s` -> spec `K=5` `224.4 tok/s` (`2.35x` speedup, `1/3` exact cold case matches) vs vLLM `132.0`, SGLang `143.0` (`+56.9%`)

Empirical replay proof of cold-greedy BF16 tie-breaks ([`bench/ml/serve/probe_spec_tiebreak.py`](../bench/ml/serve/probe_spec_tiebreak.py)): Across all 9 unique cold greedy benchmark cases, faithful step-by-step replay through production `libalien_serve_cuda.so` reproduces `9/9` live target runs and `9/9` live speculative runs bit-for-bit, verifies `0/1,078` non-argmax verify rows, and confirms every single divergence on the 3 diverging cases (`code_edit[2]`, `summary[1]`, `summary[2]`) is a 1-ULP (`0.125`) BF16 rounding flip between `M=1` GEMV and `M=1+K` cuBLASLt / KV history.

## Verification Suite

- **Gate A ([`bench/ml/serve/gate_a.py`](../bench/ml/serve/gate_a.py), `18/18 PASS`):** Tokenizer broker selftest (`--selftest-broker`, including RF lane isolation, classifier `4/4`, and ownership/timeout/nores cleanup), Llama-3.1 and Qwen3-8B BF16 logit parity vs PyTorch (cosine `>= 0.999831`, tf8 min `>= 0.999798`, `32/32` greedy exact), AWQ exact dequant (`0.000000` max abs error) and cross-path consistency (`M=1..256` vs `257`), raw `AsStepDesc` C-ABI validation and non-poisoning checks, adversarial FSM DoS (`244 B` nested-array rejected in `0.9 ms`) and `17/17` live valid JSON checks, `64/64` exact greedy speculative match + live non-degenerate stochastic speculative verification (`N=400`, `1,335` verify steps, `1.50x`, `TVD=0.0150`), and Radix KV 5-state conservation under 40-way 2K bursts, 68-way non-HOL cold coalescing, and forced deep-chain eviction.
- **Executable Invariants ([`bench/ml/serve/verify_invariants.py`](../bench/ml/serve/verify_invariants.py), `3/3 PASS`):** 50,000-op randomized Radix KV 5-state conservation (`0` violations), real C++ `as_fsm.h` RFC 8259/3629 UTF-8 / sibling-constraint / exact numeric / 72-schema GPU LRU eviction tests (`0` token dead ends), and live A100 CUDA kernel tests of `philox_uniform` (1M draws, `0` endpoint violations) and `k_spec_verify_accept` (`TVD=0.0089` over `N=8,000` seeds).
- **CPU Host & Real-Engine E2E Tests (`make test-ml-serve`):** Compiles verbatim `ext/ml/serve/alien_serve_cuda.cu` and `as_kernels.cuh::k_sample_rows` under ASan+UBSan+float-cast-overflow+LSan against mock CUDA headers ([`tests/ml/alien_serve_host_test.cpp`](../tests/ml/alien_serve_host_test.cpp), [`tests/ml/alien_serve_sample_emul.cpp`](../tests/ml/alien_serve_sample_emul.cpp), [`tests/ml/alien_serve_e2e_test.aln`](../tests/ml/alien_serve_e2e_test.aln)).

## Deployment Scope and Security Boundaries

- AlienServe is intended for single-GPU trusted-network or reverse-proxy-fronted inference deployments.
- HTTP ingress enforces per-connection body caps (`:max-body-bytes 655360`) and read timeouts (`15 s`), plus a bounded 2-phase tokenizer admission broker (`<= 256` concurrent jobs, `<= 64 MiB` queued bytes, exact top-level `response_format` lane isolation on workers `0..1`, hang-free FIFO abort cleanup). Pre-read aggregate TCP connection limits and TLS termination belong at an edge reverse proxy / load balancer.
- Structured JSON schemas exceeding the bounded DFA/cost envelope (`<= 512` DFA states, `maxLength <= 32`, `<= 128` properties, supported subset of JSON Schema keywords) fail closed with HTTP `400`.
