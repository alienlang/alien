# AlienServe-Scale: Single-Binary Multi-GPU Tensor-Parallel LLM Serving Engine Design

Status: approved (v6, 2026-12-18).

## Revision Summary (v5 -> v6)

- **Fenced radix unpinning & dedup conservation:** `alien_serve.aln` defers `radix-unpin-nodes` onto `retired-unpins` until `completed-step >= fence-step` and `as_engine_clear_seq_slot` has run; `promote-blks-go` tracks deduplicated private blocks on `req.pending-dedup-retires`, maintaining `free + retired + active + radix == total` across all paths.
- **Forced-transport fail-closed, always-on `u64` atomicity check & CUDA error renumbering:** Both forced `P2P` and `DMA` fail closed at `as_engine_create_ex` if `!p2p_all_pairs || !peer_dma_qualified`; every `tp_size == 2` engine runs a startup `< 20 ms` `u64` atomicity probe (`0x00000000FFFFFFFF -> 0x0000000100000000`); legacy CUDA launch errors `-12..-15` are renumbered to `-20..-29` (`rc <= -20` poisons engine).

## 1. Overview and Scope

AlienServe-Scale extends `ext/ml/serve/` (single-binary, zero-Python Pure-Alien HTTP/1.1 + SSE + Radix-cached LLM server) with native, zero-NCCL, single-process multi-GPU Tensor Parallelism, GQA-8 Tensor Core Paged FlashAttention-2 prefill, and microbatch-overlapped (`mb=2`) PCIe/PHB collectives.

- **Scope & compatibility:** Sharding math, staging layout, and Lean 4 proofs are parameterized for `tp_size in {1, 2, 4, 8}`; v1 runtime admits `tp_size in {1, 2}` and fails closed on `4` /`8`. `--tp 1` preserves legacy `AsModelInfo`, `AsBlockDelta`, `AsStepDesc`, `AsStepResult`, and `as_engine_create` byte-for-byte. Zero edits to `src/` or `lib/`. Non-goals for v1: Hopper `sm_90a` WGMMA, FP8 (`AS_QUANT_FP8_E4M3 = 2` rejected
  fail-closed), and EP.

## 2. Empirical Hardware Qualification (`2x NVIDIA PG509-210`, PCIe/PHB)

### 2.1 Verbatim Target Hardware & Topology

Measured on `2x NVIDIA PG509-210` (`81920 MiB`, `79.25 GiB` usable HBM/GPU, `sm_80`, `108` SMs, `1,935 GB/s`, Driver `580.126.09`, CUDA `12.8.93`, `topo -m = PHB`, no NVLink). `cudaDeviceCanAccessPeer == 1`, `nativeAtomic == 0`, `CAN_USE_STREAM_MEM_OPS_V1 == 1`. Raw UVA D2D `cudaMemcpyAsync` at `2.50 MiB` (`B=256, H=5120`): unidirectional `357.50 us` (`7.33 GB/s`), bidirectional `706.54 us` (`3.71 GB/s`).

### 2.2 Matched Rank-Distinct Collective & `mb=2` CUDA Graph Qualification (`bench/ml/serve_scale/tp2_qual_spike.cu`)

Verified across `31/31` configs (64 layers x 100 replays under `0..500 us` GPU delays: `0` differing BF16 bits, `0` `memcheck` errors, `0` `ptxas` spills):

- **Finding 1 (Receiver-HBM flags with `nativeAtomic == 0`):** Plain `st.release.sys.global.u32` to peer HBM + `ld.acquire.sys.global.u32` from own HBM passes 100%.
- **Finding 2 (PeerDMA Method 1):** `k_inc_u32` increments `d_dma_sig_ep` on `compute[r]` before recording `ev_ready`; `comm[r]` copies payload (`local_src_hbm -> peer_recv_hbm`) followed by 4B flag (`&d_dma_sig_ep -> peer_flag_hbm`) on the same stream (`5/5` mb=2 `memcheck` clean).
- **Finding 3 (Local HBM abort mirror):** Eliminated a `2.09x` PCIe read-storm regression at `B=256` (`1522 -> 728 us`) by polling mapped-host `h_abort` once in `k_wait_dma_flag` and mirroring to `d_local_abort[r]` (`mb=2 PeerDMA` hits `708.07 us/coll`, within `0.2%` of raw `706.54 us` ceiling).
- **Calibrated `AUTO` crossover (Wave 2A):** Steady-state 2-slot graph decode puts the `P2PFused -> PeerDMA` crossover between `B=12` and `B=16` on both `Qwen3-32B` BF16 and AWQ.

## 3. Single-Process Multi-GPU Architecture and Sharding Semantics

### 3.1 Process Model, Device Scoping, and Exact Staging / KV Memory Budget

One native executable (`~2.5 MB` stripped ELF) owning `AsRankState` per rank `r in [0, tp_size)` : independent `compute_stream`, `comm_stream`, `lt_handle` + `32 MiB` workspace + collision-free `LtKey` cache, sharded weights/KV, replicated `d_block_table`, and one 256B-aligned `d_comm_slab` planned by `packSlab` (`162.52 MiB`/rank at `TP=2, H=5120, AS_MAX_TOKENS=4096` : `p2p_stage 2.50 MiB`, `d_proj_o/d 40 MiB` each, remote-only
`dma_recv_o/d 40 MiB` each, 64B-padded `d_fused_flags` & `d_dma_flags` ), plus portable pinned host control buffers (`h_argmax_buf`, 64B-padded `uint64_t` `h_argmax_flags`, `h_sampled_shared`, `uint64_t` `h_sampled_flag`, `h_abort`, and fallback host staging).

Residual KV blocks computed via overflow-checked `uint64_t` arithmetic (`reserve_r = ceil((1 - gpu_mem_util) * total_r) + 512 MiB`, giving ~260K aggregate KV token capacity on `Qwen3-32B` BF16 `2x 80GB`). Every rank call switches `cudaSetDevice(dev_ids[r])`; `p2p_all_pairs` requires all ordered pairs enabled.

### 3.2 Fail-Closed Geometry, Strict Parsing, Scalar Admission & Checked Arithmetic Contract

Validates all raw `int64_t` FFI args before narrowing to `int32_t`, finite `0 < gpu_mem_util <= 1`, exact `AsTpConfig` size/version, `tp_size in {1, 2}`, distinct GPUs with matching compute capability, bounded geometry (`hidden_size <= 65536`), finite RoPE/scaling, exact sharding divisibility (`num_attention_heads`, `num_kv_heads % tp_size == 0` ), positive `v_local[r]` (`VocabShardValid`), exact 2D safetensors shapes, and strict v1
quantization (`AS_QUANT_BF16` or AutoAWQ `bits=4, group_size=128` with FP16-representable scales and `Q_dim_local, FFN_local % 128 == 0` ).

### 3.3 Exact Tensor Partitioning, Descriptor Validation, Vocab-Sharded Sampling & Diagnostics

- **Partitioning:** Replicated embeddings/norms/`d_inv_freq`; column-parallel QKV & Gate+Up; row-parallel O & Down; vocab-sharded `d_lm_head [v_local[r], H]`.
- **Linear `O(num_block_deltas + num_tokens + total_read_blocks)` admission (under `state_mu` before any mutation):** `h_block_table` initializes to `-1` with host `phys_ref[num_kv_blocks]`. Additive `as_engine_clear_seq_slot` resets retired slots and decrements `phys_ref`. Rejects: poisoned/`h_abort` (`-301`), `InFlight` slot (`-12`), duplicate deltas (`-7`), prefill/decode span mismatch (`-10`), nonfinite/`> 1e4f` sampling params
  (`-13`), invalid `token_prev_out` provenance (`-14`, checking `slot_logits_gen[slot ^ 1] != 0` ), unmapped `-1` or write-aliased KV (`-8`), and writes to shared-prefix blocks `phys_ref[pb] > 1` (`-15`).
- **Unified finite-only sampling (64-bit monotonic `AsTpStepMeta.step_gen` ):** Greedy runs `k_local_argmax_row` (`uint4` loads, `st.release.sys.global.u64` on `h_argmax_flags` ) -> rank-0 `k_reduce_global_argmax` -> `h_sampled_shared` + `h_sampled_flag`. Stochastic gathers `[B_logits, V]` via 2D D2D (`p2p_all_pairs`) or D2H (`h_logits_stage`) -> rank-0 `k_sample_rows` (`bf16_to_ord` radix/direct nucleus). Nonfinite-only rows emit `-1`
  (single-request error, never poisoning engine). `k_embed_tokens` spins on `h_sampled_flag[slot ^ 1] >= expected_prev_gen` for zero-host-roundtrip `prev_out`.
- **Lock-pinned diagnostics:** `as_engine_copy_logits_fp32` and `as_engine_verify_tp_parity` hold `state_mu` and reject `InFlight` (`-2`) or `poisoned` (`-301`).

### 3.4 Parallel Multi-GPU Weight Loading & Lifetime Contract

`SafetensorsRepo` mmaps shards once (`MAP_PRIVATE`); 2 worker threads concurrently upload/repack rank slices (`cudaMemcpy2DAsync`, AWQ repack with `grid.x = N_local`).

## 4. Zero-NCCL Collective Protocols, Ordered Dispatch, Numerics & Error Containment

### 4.1 Exact Numerics, Rounding & Separate Finiteness Contract

All collectives reduce partials in canonical ascending rank order `k = 0..tp_size-1`, producing `0` differing BF16 bits across ranks (`mismatch_bits == 0 && nonfinite_count == 0`). Against `TP=1` / PyTorch BF16, parity is tolerance-based. AWQ FP16-representable scales give `0.000000` dequant delta across all 4 projections.

### 4.2 Ordered Non-Circular Dispatch Procedure & Full `M_eff` Padding

Single ordered dispatch records `last_step_transport` and `last_step_schedule` : unified greedy+stochastic decode body graphs (`do_greedy_tail = false`, `B_bucket in {1, 2, 4, 8, 12, 16, 24, 32, 48, 64, 96, 128, 192, 256}` ); `P2PFused` /`HostFused` for small extents, `PeerDMA mb=2` (`B_bucket >= 32`, even, calibrated AUTO mask `{96, 128, 256}` ) or `PeerDMA single-batch` / eager `StagedHostDMA` above cutoff. All norm/collective kernels
zero-pad `[M_valid, M_eff)` up to cuBLASLt `M_eff`.

### 4.3 Double-Buffered Epoch-Indexed Fused Megakernel (`P2PFused` and `HostFused`)

Verifies co-residency via `cudaOccupancyMaxActiveBlocksPerMultiprocessor` (`max_fused_rows <= 64`). Abort-safe PTX protocol: pre-write `h_abort` check -> `ep = d_fused_epoch[t] + 1`, `buf = ep & 1` -> plain `uint4` stores (banning `__ldg`) -> `st.release.sys.global.u32` to peer flags -> wrap-safe `u32Ge` `ld.acquire.sys.global.u32` poll checking `h_abort` & `%globaltimer` -> canonical rank-order reduction.

### 4.4 Hardware Copy-Engine `PeerDMA` (`mb=2` & Single-Batch) and `StagedHostDMA`

Startup runs `< 20 ms` `u64` atomicity self-test on every `tp_size == 2` engine (plus `PeerDMA` self-test when `p2p_all_pairs` ). Method 1 `PeerDMA` pairs `k_inc_u32` + `cudaMemcpyAsync` payload/flag on `comm[r]` with `k_wait_dma_flag` + `d_local_abort[r]` mirror on `compute[r]`. Final layer (`L == num_layers - 1`) splits non-aliasing `k_add_multi_only` + read-only `k_gather_final_rmsnorm` (handling duplicate `logits_tok_idx` ). `mb=2`
captures a self-contained 9-step forked `compute` /`comm` graph across Microbatches A and B.

### 4.5 Poison Latch, Bounded Deadlines, Lock-Free `/health` & Poisoned `alien_serve.aln` Lifecycle

- **Non-colliding error codes:** `-1..-11` legacy validation, `-12` `InFlight`, `-13` sampling params, `-14` `prev_out`, `-15` shared-prefix write, `-20..-29` CUDA launch/copy errors, `-100..-201` cuBLASLt, `-300` TP timeout/abort, `-301` poisoned.
- **Bounded polling (`poll_events_with_deadline`):** Zero unbounded `cudaEventSynchronize` /`cudaStreamSynchronize`. Separate `timeout_ms` (`5000 ms`) and `host_deadline_ms` (`max(timeout_ms + 500, 30000)`). Any `rc <= -20` or timeout latches `poisoned = true` + `h_abort = 1`, drains boundedly (escalating to `_exit(1)` if wedged), marks slots `Aborted`, and keeps `alien_serve.aln` alive returning HTTP `503` on lock-free `/health` and
  failing queued/new requests cleanly without emitting `[DONE]` mid-stream.

## 5. GQA-8 Paged FlashAttention-2 Prefill, Decode Tuning & Build-Enforced Zero Spills

### 5.1 Dedicated `k_paged_flash_prefill_gqa8`

For `Qwen3-32B` / `Llama-3.1-70B` (`Q_local=32, KV_local=4` at `TP=2`): 4 warps (`128` threads), `BQ = 8` tokens x `8` Q-heads (`64` rows/CTA), `m16n8k16` MMA + `cp.async`, supporting arbitrary cached prefix offsets `kv_start` and exact causal/tail masks.

### 5.2 GQA-8 Decode Tuning, Small-M GEMV Dispatch & Mechanical Zero-Spill Build Gate

Calibrated Wave 2B-1 small-M kernels (`0` spills on `sm_80`/`sm_90a`, mechanically enforced via `Makefile` `-Xptxas=-v`): `k_bf16_gemv_m1_2row` (`1652-1720 GB/s`), `k_bf16_gemv_m1_fp32<4,8>` (`1388-1602 GB/s`), software-pipelined Tensor-Core small-M (`M <= 16`), and direct-BF16 streaming `k_awq_gemv_m1_lop3<2>` (eliminating 256 BF16->FP16 launches/step).

## 6. Frozen Legacy ABI, Additive TP C-ABI, and CLI Contract

### 6.1 Frozen Legacy Structs & Additive C-ABI (`ext/ml/serve/alien_serve_cuda.h`)

Legacy structs/functions frozen 100%. Additive `AS_TP_ABI_VERSION = 1`, transport/graph/schedule enums, sized `AsTpConfig` & `AsTpInfo`, and functions `as_engine_create_ex`, `as_engine_get_tp_info` (lock-free), `as_engine_verify_tp_parity`, `as_engine_verify_awq_proj`, `as_engine_clear_seq_slot`, plus flat `as_ffi_*` wrappers validating `int64_t` inputs before narrowing.

### 6.2 CLI & Observability (`ext/ml/serve/alien_serve.aln`)

Fail-closed CLI flags (exit `2` on invalid): `--tp <1|2>`, `--tp-transport <auto|p2p|host|dma>`, `--tp-devices <csv>`, `--disable-mb-overlap`. `/health` reports lock-free `poisoned` (`503` when poisoned); `/metrics` adds `alienserve_tp_size`, `alienserve_gpu_mem_bytes_total`, and `alienserve_tp_poisoned`.

## 7. Formal Verification Plan (Lean 4.37.1, Pure `Init`, `56` Theorems, `0 sorry, 0 custom axioms`)

Both files under `bench/verify/serve_scale/` compile cleanly under `lean -DwarningAsError=true` (`#print axioms` standard 3 axioms only, wired into `make verify-ml`):

- `TpShardArenaProofs.lean` (20 theorems): `tp_col_partition_bijection`, `tp_row_matmul_sum_exact`, `tp_vocab_slice_partition`, `tp_vocab_argmax_equiv`, `tp_staging_arena_disjoint_u64`.
- `TpCollectiveProtocolProofs.lean` (36 theorems): `tp_double_buf_no_overwrite`, `flagSlot_skew_le_two`, `tp2_epoch1_remote_only_trace`, `tp_u32_wrap_order_sound`, `tp_mb2_dag_hazard_free`, `tp_single_batch_dma_hazard_free`, `tp_u64_gen_rejects_arbitrary_stale`, `tp_u64_gen_no_overflow_1e14`, `tp_admit_rejects_inflight`, `tp_admit_slot_logits_gen_safe`, `tp_poison_monotone_fail_closed`.

## 8. Verification Gates and Benchmark Methodology

### 8.1 Gate A: Numerical, Protocol, Perturbation, Fault-Injection & Sanitizer Certification (`bench/ml/serve_scale/gate_a_oracle.py`, `gate_a_http_process.aln` and `gate_a_engine.aln`)

Certifies: `mismatch_bits == 0 && nonfinite_count == 0` across `Qwen3-8B` /`Qwen3-32B` BF16 and `Qwen3-32B-AWQ` under all transports and `0..500 us` delays; tolerance parity vs PyTorch FP32/BF16 & `TP=1` (Wave 2A certified `gate_a_summary.json`, plus per-GEMM Marlin V4 parity `as_engine_verify_awq_gemm` vs FP64-accumulated FP32); unified finite sampler (NaN/`+Inf`/zero-mass/`R5-S04` edge cases), duplicate `logits_tok_idx`, radix
eviction under `free-cnt == 0`, negative ABI/descriptor codes (`-7..-15`), split collective-timeout (`< 500 ms` drain -> `503` ) vs non-collective stall (`_exit(1)` bound), zero-spill `ptxas`, and `compute-sanitizer` `memcheck` (`0` errors) + scoped `racecheck`.
The Python file holds the command line, report, tokenizer, PyTorch reference and the BF16 and AWQ suites, whose
references are still interleaved with engine calls. Server lifecycle, soak, fault injection and sanitizer
orchestration run in `gate_a_http_process.aln`. Engine suites that need only token ids (smoke, Llama, routing,
the sampler and the isolated routing, sanitizer and timeout subtests) run in `gate_a_engine.aln` on the raw
frozen C ABI, and the driver copies the library under test to a private file before hashing it, so a rebuild
during the run can't make these suites test another library than the report names. The server suites still start
the binary at `--bin` in place, with the libraries next to it, so don't rebuild while they run. Smoke, Llama and
the sampler now run in their own engine processes, so a GPU leak between suites can no longer show up in a later
suite; leaks within a suite still can. Mock tests with planted defects cover both programs without a GPU. That is not a certification result: the Alien engine program hasn't run on a GPU host,
and the recorded Gate A results still belong to the earlier Python runs.

### 8.2 Gate B: Pure-Alien Interleaved ABBA Benchmark Suite (`bench/ml/serve_scale/bench_scale.aln`)

Compiled Pure-Alien HTTP/SSE driver on `2x PG509-210` across `Qwen/Qwen3-32B` BF16, `Qwen/Qwen3-32B-AWQ`, and stretch `Meta-Llama-3.1-70B-Instruct-AWQ-INT4` against pinned `vLLM 0.35.0` and `SGLang 1.0.0` (`--tp 2`, `0.90` mem util, `8192` ctx, `ignore_eos=true`, `128` output tokens, `W1` `c=1`, `W2` `c=16/64/128`, `W3` 2048-tok shared prefix, `W4` arrival trace `N=256`, `W5_stoch` `c=32`, cold start), using `N = 5` paired ABBA
blocks (`df = 4`).

## 9. Implementation Wave Plan

- **Wave 0:** Unanimous 3-LLM design review (`0C/0H/0M`) + 56 Lean 4.37.1 theorems (`0 sorry`).
- **Wave 1:** `TP=2` core engine, GQA-8 prefill, zero-NCCL collectives, unified finite sampler, poison lifecycle, zero-spill build gate, and proof wiring.
- **Wave 2:** Gate A certification, calibrated `AUTO` threshold, and Gate B ABBA `#1` optimization loop vs vLLM & SGLang.
- **Wave 3:** Read-only 3-LLM adversarial code audit (`0C/0H/0M`), `STRICT_IP_HITS=0`, and pure-OSS delivery.
