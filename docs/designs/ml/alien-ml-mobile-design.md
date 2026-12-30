# Alien-ML Mobile: On-Device Quantized Inference Design (`ml_mobile`)

- **Status**: Approved (v38, 2026-12-08, maintainer decision after escalation under the [design review guide](../../design-review.md)). Benchmark verdicts live in [`alien-ml-mobile-bench-design.md`](alien-ml-mobile-bench-design.md). **Baseline**: `origin/main` at `e3913f7c2`.
- **Scope**: `lib/ml_mobile/`, `ext/ml_mobile/`, `tests/ml_mobile/`, `bench/ml_mobile/`, `bench/verify/ml_mobile/`, `examples/ml_mobile/`, and documentation (shared allowlist in Section 13).
- **Related**: [Alien-ML architecture](ml-architecture-design.md), [M9 inference design](ml-infer.md), [Alien-ML guide](../../ml.md), [Multi-target guide](../../multi-target.md), [AlienTouch](../../touch.md), [AIR Wave 13 design](../compiler/air-pareto-w13-design.md).

## Contents

Sections 0-14, then [Appendix A. Byte Layouts](#appendix-a-byte-layouts), [Appendix B. Lean Theorem Inventory](#appendix-b-lean-theorem-inventory), [Appendix C. Benchmark Result Schema](#appendix-c-benchmark-result-schema).

## 0. Decision Summary

- **D1-D2:** pure Alien AOT packer (`lib/ml_mobile/`) turns GGUF, `ggml`, and `.safetensors` into one data-only `AMPK` package (zero code or shaders; executor-owned op enums and bounded immediates), validated and run by a small Typed Alien-S executor (`ext/ml_mobile/`).
- **D3:** explicit ISA tiers (scalar, NEON, NEON+DotProd `sdot`, NEON+I8MM `smmla`, Wasm32 SIMD128, Wasm32 relaxed SIMD), bit-identical across all CPU tiers (Section 5).
- **D4-D5:** pre-allocation admission and bounded memory (Section 7): owned executor allocations enforced exactly; platform overhead and Metal framework allocations measured and reported separately.
- **D6-D8:** GGUF-compatible weights with AMPK activation blocks (Section 5); scoped Lean 4 proofs (`0 sorry`: integer bounds, alignment, layout index bijections, derived liveness/non-aliasing, initialization, row-preserving dataflow) bridged to C by differential tests (Section 10.1); `text` and `full` profiles strictly `< 200,000 B` per target.
- **D9-D10:** Wave 7 pure-`.aln` kernels over landed AIR W13-D `v.sdot` / `l.f16.widen` without modifying `src/`; honest physical-device benchmarks against llama.cpp, MLX, ExecuTorch, and whisper.cpp (Section 11).

## 1. Goals, Non-Goals and Honest Boundaries

- **Goals:** Decoder LLMs (Llama 3.2 1B/3B, Qwen2.5 0.5B/1.5B, Qwen3 0.6B/1.7B, SmolLM2 360M), Whisper tiny/base, Silero VAD v5, and SigLIP/CLIP vision embeddings across `aarch64-apple-{darwin,ios,ios-sim}`, `aarch64-linux-{android,gnu}`, `wasm32-{unknown-unknown,wasi}` (plus `x86-64-linux` scalar/CI), beating comparators on decode speed, TTFT, and peak memory on physical devices.
- **Non-Goals:** Training/fine-tuning (`lib/ml/`), Android Vulkan (`ext/ml/`), Metal for speech/vision in v1, x86 SIMD tiers, SVE/SME/ANE/NNAPI, dynamic shapes above packed caps, batch `> 1`, speculative/beam decoding, multi-threaded Wasm in v1.
- **Honest Boundaries:** Emulators/simulators never publish headlines; bit-identity holds across CPU tiers on successful calls (not Metal), except for the sign and payload bits of a NaN that arithmetic gives, and `EMBED` keeps the bits of every encoding (Section 5); Lean proves integer/validator invariants while differential tests cover the native implementation.

## 2. Ground Truth: What Exists Today

- **x86 GGUF baseline:** [`ext/ml/rt_qdecode.h`](../../../ext/ml/rt_qdecode.h) (`rt_qd_quant_row`) runs `Q8_0`/`Q4_0` bit-identically across AVX-512 VNNI/AVX2/scalar ([`docs/ml.md`](../../ml.md#gguf-q8_0--q4_0-llama-inference-head-to-head-with-llamacpp): `Q8_0` decode `1.15x-1.49x`, `Q4_0` decode `1.06x-1.76x` vs llama.cpp).
- **Existing artifacts:** [`ext/ml/rt_neon_ops.h`](../../../ext/ml/rt_neon_ops.h) (datacenter formats), [`tests/multi_target/platforms/android/mobile_ml_e2e_test.aln`](../../../tests/multi_target/platforms/android/mobile_ml_e2e_test.aln), [`lib/ml/runtime_ffi.aln`](../../../lib/ml/runtime_ffi.aln), [`ext/ml/rt_metal_ops.m`](../../../ext/ml/rt_metal_ops.m), [`tests/ml/llm/m13_metal_msl_emu_test.aln`](../../../tests/ml/llm/m13_metal_msl_emu_test.aln).
- **Reusable pure modules:** [`lib/ml/serve_mods/gguf.aln`](../../../lib/ml/serve_mods/gguf.aln) (needs streaming `fd-pread` + string arrays), [`lib/ml/safetensors.aln`](../../../lib/ml/safetensors.aln), [`lib/ml/models_mods/llama3_tokenizer.aln`](../../../lib/ml/models_mods/llama3_tokenizer.aln), [`lib/ml/sampling.aln`](../../../lib/ml/sampling.aln).
- **Oracles & proofs:** [`lib/num/fft.aln`](../../../lib/num/fft.aln), [`lib/num/dsp_spectral.aln`](../../../lib/num/dsp_spectral.aln), [`bench/verify/ml/ArenaPlanProofs.lean`](../../../bench/verify/ml/ArenaPlanProofs.lean).
- **Compiler SIMD:** 128-bit `(vec T N)` ([AIR spec](../../air.md)) + landed [AIR Wave 13](../compiler/air-pareto-w13-design.md#8-track-w13-d-portable-vector-fma-dot-and-fp16) (`v.sdot`, `v.fma`, `--fp-contract off`, `l.f16.widen`, `u8-vec -> v.sdot`).

## 3. Architecture

- **Packer (`lib/ml_mobile/`, `--caps none` core):** streams checkpoints, repacks weights to target layout, emits `PLAN` + `MEMPLAN`, runs the pure checker before writing `.ampk`.
- **Executor (`ext/ml_mobile/`, freestanding Typed Alien-S leaves):** validates untrusted `.ampk`, admits and zero-fills one slab, runs a static thread pool; public API declared in `ext/ml_mobile/ampk_public_abi_s.als`, which the compiler emits as `build/ml_mobile/include/ampk.h` with its modulemap. **Bindings** `lib/ml_mobile/rt.aln`: `!ffi` `extern-c` wrappers over small integer handles.
- **Hosted FFI:** `lib/ml_mobile/rt_native.aln` marshals inputs and releases temporary native buffers in the same frame before any Alien function call. The hex image adapter decodes a full RGB8 buffer, up to 50,331,648 bytes at 4096 x 4096.
  `ext/ml_mobile/ampk_ffi_state_s.als` owns the generation-checked handle table and publishes the two process-lifetime POSIX TLS keys used for per-thread diagnostics. The little-endian LP64 binding stores each key in a separate zero-initialized eight-byte cell. Linux fills the low 32 bits and Darwin fills all 64 bits. Append, sample and decode reuse per-handle native scratch and perform no heap allocations on the hot path.
- **References (`lib/ml_mobile/ref_*.aln`, `--caps none`):** bit-exact executable specification of Sections 5 and 7.7.

## 4. The AMPK v1 Package Format

Byte layouts: [Appendix A](#appendix-a-byte-layouts).

- **Container & limits:** little-endian; 1,152-byte prefix (`128 B` header + `16 x 32 B` descriptors + `512 B` `META` fixed prefix). `META` is first; `WEIGHTS` follows all known structural sections (`align_up(prev_end, 2^align)`, zero gaps). All span checks use subtraction form (`size <= limit && offset <= limit - size`). File size `< 2^40` (`< 2^32` on Wasm32), offsets `< 2^48`, tensor dims `1..2^31-1`, reduction `<= 2^20`.
- **Sections:** required `META`, `TENSORS`, `WEIGHTS`, `PLAN`, `MEMPLAN`; optional `TOKENIZER`. Unknown sections require the optional flag (`<= 16 MiB` total). On-demand whole-file XXH64 via `ampk_verify_hash`.
- **Weights (`WEIGHTS` 64 KiB-aligned, disjoint 16 KiB-aligned spans `<= 1 GiB`):** layouts `0..3` per Appendix A; layouts `1` `(R=4, C=Bq)` / `2` `(R=8, C=8)` (`Q4_0`/`Q8_0`) interleave row groups with a separate `f16` scale array; layout `3` (`Q4_K`/`Q6_K`) keeps GGUF-identical total bytes.
- **Safe opening:** single `fd` for reads and `mmap`. `AMPK_WEIGHTS_COPY` (default, required on reader/Wasm32) copies into region 5; `AMPK_WEIGHTS_MAP` maps read-only (`NSFileProtectionCompleteUntilFirstUserAuthentication` on iOS for locked access). Major versions fail closed; minor versions only add optional kinds/flags/layouts.

## 5. Numerics Contract (CPU Tiers)

All CPU tiers match `lib/ml_mobile/ref_*.aln` bit-for-bit on successful calls, with one exception: where arithmetic gives a
NaN, every backend gives a NaN, but its sign and payload bits may differ between them. `EMBED` is no part of that exception.
It copies `F32` rows and widens `F16` rows exactly, so the bits of every encoding survive, signaling NaNs and NaN payloads
included.

- **FP environment (`runtime/ampk_fenv_{a64,x64,wasm}_s.als`, callback frame `runtime/ampk_fenv_call_s.als`):** IEEE-754 binary32 (binary64 in sampler), RNE, no FMA (`-ffp-contract=off -fno-fast-math`, `#pragma STDC FP_CONTRACT OFF`). Every entry/worker saves, forces (`FPCR = 0`, `MXCSR = 0x1F80`), and restores FP control/status registers; exact `sqrt`/`div` only (no `frecpe`/`frsqrte`).
- **Comparisons & elementary ops:** checked-finite `max`/`min`/`relu` with fixed signed-zero bits; libm-free fixed binary32 polynomials for `exp`/`log`/`tanh`/`erf`/`sigmoid`; overflow-safe `expdiff(a, b)` for `a <= b`; packer-precomputed RoPE/trig tables; exact integer `f32 -> f16` RNE routine.
- **Weights & activations:** GGUF `Q8_0` (`34 B`/32), `Q4_0` (`18 B`/32), `Q4_K` (`144 B`/256), `Q6_K` (`210 B`/256), `F16`, `F32`. AMPK activation blocks:
  - `A8_32` (`36 B`: `f16 d`, `i16 s`, `i8 q[32]`, for `Q4_0`/`Q8_0`/`Q8_0` KV): any NaN/inf input -> `AMPK_ERR_NONFINITE`; `amax = max |x|`, `h = f16(amax / 127)` via the integer narrowing routine (`h` infinite -> `AMPK_ERR_RANGE`; `h == 0` -> all-zero block, `d = 0`, every `q = 0`). Otherwise `d = f32(h)` and the exact `s = sum q[j]` (int32) is recorded.
  - `A8_256` (`276 B`: `f32 d`, `i16 bsum[8]`, `i8 q[256]`, for `Q4_K`/`Q6_K`): same finiteness check; `amax > 2^64` -> `AMPK_ERR_RANGE`; `amax < 2^-80` -> all-zero block (`d = 0`); otherwise `d = f32(amax / 127)` and eight exact int32 group sums `bsum[g]`, one per 32 quants.
  - **Exact quantization order (both formats):** first `id = f32(127.0 / amax)` as its own correctly rounded binary32 division (finite: `h != 0` implies `amax > 127 * 2^-25`, and `A8_256` has `amax >= 2^-80`), then `q[j] = clamp(rne(x[j] * id), -127, 127)` with one rounded multiply. Never fold it into `x * 127 / amax` (multiply-first rounds differently).
- **Exact accumulation order:** exact `i32` block dots (`|S| <= 133,169,152` for `Q6_K`); `Q4_0`/`Q8_0` accumulate `f32(isum) * (dw * da)` across 2 interleaved lanes (`acc[0] + acc[1]`); `Q4_K`/`Q6_K` fold super-blocks identically; `F16`/`F32` and all `f32` reductions use 8 interleaved lanes folded in fixed binary tree order, independent of tier, thread count, or batch chunk.
- **Attention:** static work item `(query_pos, kv_head, sharing q_heads)`, tiled in ascending 64-key blocks (`expdiff` online softmax fold with 8-lane `l_t` and ascending `o_t[d]`), finishing with `O[d] / L` (`L >= 1`).
- **Non-finite checkpoints (`AMPK_ERR_NONFINITE`):** every `A8` input, attention score, comparison/elementary op input, `KV_WRITE`/`F16` narrowing, host audio input, and all API outputs / persistent role buffers before reporting success.
- **Reference (`ref_*.aln`):** executes binary32 via `f64` + bit-level RNE narrowing (never `f32-vec-dot`/`f32-vec-sum` per [language guide](../../language-guide.md#numeric--vector-semantics)).

## 6. Static Plan and Memory Plan

- **Programs & ops (`STEP` `1 <= n <= P`, `AUDIO_ENCODE`, `VAD_STEP`, `IMAGE_ENCODE`, 64 B records):** shared `EMBED`, `RMSNORM`, `LAYERNORM`, `HEAD_RMSNORM`, `QUANT_A8`, `MATMUL`, `ADD`, `MUL`; text `ROPE`, `KV_WRITE`, `ATTN`, `LOGITS`, `LOGIT_RULES`, fused norm+quant / QKV / gate+up+`SWIGLU`.
  - Speech & vision: `STFT_POWER`, `MEL_LOG`, `CONV1D`, `MAGNITUDE`, `REFLECT_PAD`, `CROSS_KV`, `CROSS_ATTN`, `CONCAT`, `COPY`, `LSTM`, `RELU`, `SIGMOID`, `IMAGE_NORM`, `PATCH_EMBED`, `CLS_PREPEND`, `POOL`, `L2_NORM`.
- **Views & footprints:** 32 B view records (`buffer` or read-only whole `tensor`, row mode `const`/`n`/`one`, aligned `offset`/`stride`/`row_bytes`, overflow-checked bounds). Strict representation typing (`F32`/`F16`/`I32`/`U8`/`A8_32`/`A8_256`), non-overlapping read/write views unless declared identical in-place, and direct region-3/role access for `KV_WRITE`, `ATTN`, `CROSS_KV`, `CROSS_ATTN`, `LOGITS`, `LOGIT_RULES`.
- **Six-region 64 KiB-aligned slab:** (0) state + 64 KiB bounce buffer, (1) structure + rank bitmap + special-token trie + checker workspace, (2) static `MEMPLAN` buffers (16 KiB-aligned), (3) KV cache `2 * layers * kv_heads * eff_ctx * kv_row_bytes` (text/Whisper only), (4) scratch `eff_threads * per_thread_bytes`, (5) weights copy (`COPY` mode).
- **Roles:** persistent buffers map 1:1 to roles (`TOKENS_IN`, `PCM_IN`, `RGB_IN`, `LOGITS_OUT`, `EMBEDDING_OUT`, `VAD_PROB_OUT`, `TOKEN_HISTORY`, `ENCODER_KV`, `VAD_STATE`, `VAD_STAGE`, `SAMPLER_SCRATCH`, `TOKENIZER_SCRATCH`, `LOGIT_MASK`).
- **Derived-liveness checker predicates:** (1) static alignment/bounds, (2) role sizes & complete writes, (3) latest-writer initialization coverage (`<= 256` refs/buf, `<= 16` recent writes), (4) pairwise disjointness of overlapping live intervals, (5) view/footprint/scratch rules, (6) region 3/4 & `ENCODER_KV` bounds, (7) `STEP` row-preserving dataflow (`prefill(n) == n x append`).
- **Sizing example:** Llama 3.2 1B (`16` layers, `8` KV heads, `head_dim = 64`, `T_max = 4096`): KV `128 MiB` (`F16`) or `68 MiB` (`Q8_0`).

## 7. The Executor

- **Sources:** Typed Alien-S leaves in `ext/ml_mobile/`, which now contains zero `.c`, `.h`, `.m`, or `.mm`
  files (0/19). The kernel and runtime records live in `ext/ml_mobile/ampk_abi_s.als`, and the compiler emits
  the public header from `ampk_public_abi_s.als`. Its counted non-Alien source is 163 lines, the JavaScript
  Wasm loader alone.
  - The SIMD128 and Relaxed-SIMD tiers are Typed Alien-S leaves in `ext/ml_mobile/wasm/`, and `wasm/build_wasm.aln`
    builds one object per tier with the `:u32` dispatch tables of `wasm/ampk_wasm_tiers_s.als` in it. A pointer table
    names only leaves of its own compilation unit, so the relaxed object also holds the SIMD128 leaves its tier borrows
    and both tables. A module links exactly one of the two objects, and only leaves that name a relaxed instruction
    contain one, which keeps relaxed SIMD out of the SIMD128 object.
  - The NEON, DotProd and I8MM tiers are Typed Alien-S leaves in `ext/ml_mobile/neon/`. `build_scalar.aln` adds them to the portable scalar object on AArch64 and derives the baseline copy of the shared DotProd kernels. Only leaves with the `(attrs a64-dotprod)` contract contain SDOT, and only the five I8MM entries and their exclusive helpers may execute SMMLA. `neon/ampk_neon_tiers_s.als` holds the NEON and DotProd tables, and the I8MM leaves carry their own.
  - The Typed Alien-S protocol leaf `runtime/ampk_wasm_s.als` owns the WASI preview1 transport, including both reader
    callbacks and the `fd_filestat_get` and `fd_pread` imports. Link a browser module with `--gc-sections` and an explicit
    export list that leaves out `ampk_wasi_*`. `wasm-ld` then drops the callbacks and both imports. With `--export-all` or
    without section GC, the module keeps them and won't instantiate unless the host supplies both.
  - Metal is opt-in at link time. `libampk.a` holds no Objective-C or Metal object, and its weak stubs report the
    backend as unsupported. `ext/ml_mobile/metal/build_metal.aln` builds `ampk_metal_s.o`, which holds the Metal qualification
    probes, the STEP scheduler, the bridge that picks every call of the Metal SDK and the shader emitted from
    `lib/ml_mobile/metal_kernels_gpu.aln`. It also builds the scalar and math leaves with the link signatures that
    `ampk_metal_s.o` imports, and `ampk_metal_host_s.o`, which turns the choices of the bridge into calls of the
    Objective-C runtime and makes them. It also builds `ampk_apple_s.o` for the Apple process counters and the
    physical iOS-on-Mac check. Link all five objects ahead of `libampk.a`, with Metal and Foundation.
  - 11 zero-libc / zero-external-dependency Typed Alien-S integer objects (zero undefined symbols; zero
    relocations on native ELF, with permitted internal branch/function-index relocations on Mach-O and Wasm32).
    Every symbol is hidden except the seven C entry points of the validators:
    - 8 built via `ext/ml/kernels/build_fs_leaf_obj.aln` (`--strict-unpriv --verify-ir`):
      - `open_native_{fits,proc}.o` from `ext/ml_mobile/open/ampk_open_{layout,proc}_s.als`.
      - `ampk_open_s.o` decides every step of a native budget, open and close, including admission, cleanup after errors
        and the Metal fallback. `open_native_proc.o` does the same for Linux headroom probing. `ampk_open_host_s.o` turns the
        operations that they ask for into calls and has the messages, `ampk_open_os_s.o` has what differs between Linux
        and Apple systems, and `ampk_open_api_s.o` holds the public open functions and the ledger with its lock. A loop
        in that last module calls the function that each step names. The compiler cannot verify the IR of modules that take
        addresses of C functions, so the other two only prepare calls.
      - `metal_meta_native.o` from `ext/ml_mobile/ampk_metal_meta_s.als`: qualification, eligibility, plan gate,
        stats and the steps of the emulated init. `ampk_run_static.o` runs the hooks that those steps ask for. It has the
        Metal open and hook mutexes, the Metal test hooks and the host probe.
        `ampk_open_api_s.o` owns the mutex of the native open and its headroom hooks.
      - `metal_e3_native.o` from `ampk_metal_e3_s.als` and `host_e3_native.o` from `open/ampk_host_s.als`.
      - `ampk_validate_plan_s.o`, one module joined from three sources. `ext/ml_mobile/ampk_validate_plan_s.als` holds
        the C entry points of the validators (`ampk_validate_{prefix,tensors,plan,plan_ops,plan_full}`,
        `ampk_per_thread_scratch`, `ampk_plan_work_bytes`). Its `@fs-public` lines keep those seven visible in shared
        libraries, and the plan suite checks the dynamic symbols. The operation pass checks the PLAN, MEMPLAN and
        workspace extents once, before the first op. `plan_record`, `plan_state` and `plan_tensor` check each ID that they
        select, and a failed check traps like a slice access. Each op is decoded once, into six operand slots of the
        context. A slot also holds the checked addresses of its view and buffer state for the later phases.
        `ext/ml_mobile/ampk_view_s.aln` checks header padding, section table and META
        (`ampk_view_prefix`, `ampk_view_tail`), tensor spans and storage (`ampk_view_tensors`), PLAN records (`ampk_view_plan`),
        view geometry (`ampk_view_fits`), MEMPLAN buffer placement and role bindings (`ampk_view_memory`),
        and per-thread scratch and region limits (`ampk_view_scratch`).
        `verify-ml-mobile` pins the source digest of `ampk_view_check`, the storage leaf that `ampk_view_tensors` calls.
        `ampk_view_fits` has no pin or proof of its own: the plan suite compares it with `ampk_view_check` on boundary
        and random views.
        `ext/ml_mobile/ampk_plan_s.aln` checks row ends and overlap (`ampk_view_end`,
        `ampk_view_hit`), workspace sizing (`ampk_plan_need`), and PLAN operation validation (`ampk_plan_ops`).
        Its 392-byte context sits at the start of the workspace, so leaves pass one pointer.
        The validator reuses the recent-write log for liveness, strided coverage and tight placement sweeps.
        Liveness compares each buffer with those that start before it dies. Once the count passes 8,192,
        it finishes the current buffer and switches to an `O(B log B)` sweep over the corners of the op and address ranges.
    - 3 built directly via `build/alien --alien-s --hidden -Os --verify-ir` on Linux ELF, Apple Silicon Darwin
      (`Darwin-arm64`), and Wasm32 (Intel macOS runtime archives are excluded while FP/SIMD leaves target
      Apple Silicon Mach-O):
      - `tok_native.o`, one module joined from three sources: `ext/ml_mobile/leaves/ampk_tok_e9_s.als` (validation,
        special-token trie, vocab index and bounded indexed-heap BPE), `ext/ml_mobile/leaves/ampk_tokenize_view_s.als`
        (request checks and piece boundaries) and `ext/ml_mobile/ampk_tok_s.als` (special-token split, counting and
        writing passes). The leaves share one context record, `TokCtx`, which is `ampk_tok_info` in `ampk_abi_s.als`. The abi suite
        compares every field on LP64 and Wasm32. The buffers arrive as slices, because a Wasm32 leaf cannot turn a
        stored address into one, so this unit calls no other object and stays free of statics.
        `tok_api.o` holds the C ABI above it: `ext/ml_mobile/ampk_tok_api_s.als` loads the pointers of `ampk_tok_info`
        and `ampk_model`, calls the leaves as C functions and stores the error text. `ext/ml_mobile/build_tok_api.aln`
        builds that one source for LP64 and Wasm32 under `--verify-ir`. Only `ampk_tokenize` and `ampk_token_bytes` are visible.
      - `xxh64_native.o` from `ext/ml_mobile/ampk_xxh64_e11_s.als` (seed-zero streaming package and KV hashes).
        Split stripes and complete input stripes use the same four-lane loop. Finalization is read-only.
      - `ampk_run_s.o` from `ext/ml_mobile/runtime/ampk_run_s.als`: layout sizes, role binding, token checks and commits,
        sampling and reset admission, the Metal greedy test, audio and VAD state, and the read-only accessors.
        `test_abi_pins.aln` compares the leaves' view of `ampk_model` with `ampk_abi_s.als`, and checks the records that the
        speech, vision and Metal leaves share with the runtime core.
  - The runtime core, which `ext/ml_mobile/runtime/build_run.aln` builds for a target and profile. It joins
    the `ampk_run_*_s.als` modules that both need, picks the lines marked for the target and gives addresses, sizes and C
    statuses their type there. The compiler verifies the IR of the Wasm32 objects, and on every
    target of `ampk_run_s.o`, `ampk_run_hash.o` and `ampk_run_no_metal.o`. On native
    targets its verifier rejects frame addresses that leave their function, which `ampk_run.o` and `ampk_run_static.o`
    need to pass buffers to C, so these two have only the compiler's other checks. The call chains of `ampk_run.o` stay
    below a fixed stack limit on native targets.
    - `ampk_run.o` holds the public functions, the reader and Metal function pointers, the calls into kernels, the FP
      bracket and the encoders of the profile. A profile without speech or vision has functions in their place that report
      the missing feature.
    - `ampk_run_static.o` holds the `ampk_err` messages, one table of NUL-terminated strings that nothing writes, so
      threads may report at once. On 64-bit targets it also holds the Metal boundary. An Apple
      archive also has `ampk_run_no_metal.o`, the entry points of an app that does not link Metal.
    - `ampk_run_hash.o` holds hash functions that only the Metal host and tests call.
  - Hidden freestanding FP/SIMD objects (`--allow-fp-simd`, `-Os` unless noted, `--verify-ir`):
    - `ampk_whisper_s.o` builds directly from `ext/ml_mobile/ampk_whisper_s.als` and implements META tail validation,
      the prompt grammar, its cache with the prefill and sampling checks (`ampk_whisper_admit`), and the `LOGIT_RULES`
      mask and timestamp preference. `test_abi_pins.aln` pins the offsets the leaf reads. `ampk_whisper_parse_meta` in
      `ampk_run.o` translates diagnostic indexes into the existing error messages. The speech and full profiles link the
      object.
    - `ampk_scalar_s.o` from `ext/ml_mobile/ampk_scalar_s.als` quantizes A8 blocks and computes Q8_0, Q4_0,
      Q4_K and Q6_K dots. Every build includes the dispatch table of each of its tiers, derived from the one slot list
      each tier declares: ELF64 as a `const-ptr-table`, AArch64 Mach-O as relocated read-only data attached to the
      certified code object, and Wasm32 as a `:u32` table of 4-byte C pointers.
      On AArch64 the same object also holds the NEON, DotProd and I8MM leaves and tables from `ext/ml_mobile/neon/`, so it contains SDOT and SMMLA
      although its other leaves run on a baseline CPU. Other targets contain no I8MM code or table. The ISA audit
      follows calls and relocations: scalar, quantizer, FP and NEON entries cannot reach SDOT or SMMLA, and DotProd
      cannot reach SMMLA. Only the five I8MM entries and their exclusive helpers may execute SMMLA. I8MM may fall
      back to DotProd, never the reverse.
      ELF emits the verified tables directly. Mach-O statics would scrub caller-saved registers through the I8MM
      packing loops, so Mach-O certifies the code alone and then attaches every table as read-only data; the code
      bytes, placement, symbol indices and branch relocations are unchanged, and the builder rejects any other
      object layout. Below the pool worker's job address, the compiler-certified caller and I8MM caps sum to 6,816 B
      of the 8,192 B probe budget; the job itself sits above that address.
      `llvm-mca` estimates that the DotProd kernels take 0.48 to 1.09 times the cycles of the C kernels that they
      replaced on Neoverse N1 and 0.41 to 1.12 times on Neoverse V2. On an in-order Cortex-A55 it estimates 1.3 to
      1.6 times for the eight-row Q8_0 and the four-row kernels. None of this was measured on hardware.

      For I8MM prefill, these ratios compare the Typed Alien-S path with the former C I8MM tier. Instruction
      counts come from QEMU instruction traces; cycle ratios are `llvm-mca` estimates on those traces, not hardware
      timings. Big-core models are Neoverse N2, Neoverse V2 and Apple M4:

      - Q8_0, `m=8`, 64 blocks, 8 groups: 1.06x instructions; 1.19x to 1.38x cycles on big cores, 2.32x on Cortex-A510.
      - Q8_0, `m=4`, 64 blocks, 8 groups: 1.23x instructions; 1.35x to 1.70x cycles on big cores, 2.31x on Cortex-A510.
      - Q4_0, `m=16`, 64 blocks: 0.87x instructions; 1.15x to 1.29x cycles on big cores, 1.41x on Cortex-A510.
      - Q4_K, `m=8, nb=8, groups=8`: 1.20x cycles on Neoverse N2, 1.26x on Neoverse V2 and 1.26x on Apple M4.
      - Q6_K, `m=8, nb=8, groups=8`: 0.95x cycles on Neoverse N2, 1.10x on Neoverse V2 and 1.13x on Apple M4.
      - Q4_K and Q6_K on Cortex-A510: 1.84x to 2.00x cycles.
      - Q4_0, `m=2..3` DotProd tails: 1.13x to 1.34x cycles on big cores, 1.40x to 1.70x on Cortex-A510.

      The I8MM code itself also grows. On AArch64 ELF it takes 7,253 B of text, measured as the scalar object's
      increment over the lower tiers, against 6,601 B for the former C object: +652 B, about 10%. The lower tiers
      keep their sizes, and no guarded size or footprint budget row had to grow for the extra code. The migration
      accepts those modeled regressions to remove 413 lines of C and headers while preserving bit-exact outputs
      and certifying a whole-tier stack cap of 6,144 B, including the DotProd fallback.
    - `cpu-tiers.o` from `runtime/build_cpu.aln` holds the tier policy, the dispatch, and one OS probe: `getauxval`
      on Linux and Android, `sysctlbyname` on Apple, and no features on an `aarch64-none-elf` image. A Wasm32 module
      contains the tiers its link selected, so the SIMD128 and Relaxed-SIMD tables are weak references that read as 0
      when their objects weren't linked. One CPU object therefore serves scalar, SIMD128 and relaxed modules.
    - `ampk_ops_full_attn_s.o` from `ext/ml_mobile/leaves/ampk_ops_full_attn_s.als` computes the full-mode F32
      attention of the Whisper and vision encoders and the SigLIP pool: four query rows per pass, or one when it is
      alone, 64-key tiles, an online softmax and no FMA. It takes head sizes that are multiples of 16, which META
      guarantees, and it is built at `-O2`. The speech, vision and full profiles link the leaf. Its pool adapter in
      `ampk_run_encoder_s.als` owns the worker scratch and records stack use. That module, which also has the operator
      dispatch that speech and vision share, is not in the text profile.
      `ampk_enc_spans` in the same object resolves the operands of an encoder's PLAN record: address, bytes to the end of
      the buffer or tensor, row stride and row count.
    - `sample_e10_native.o` from `ext/ml_mobile/ampk_sample_s.als` implements greedy and top-k sampling.
    - `ampk_ops_vision_s.o` from `ext/ml_mobile/ampk_ops_vision_s.als` checks image requests, drives the AMPK-RS1
      resize and runs IMAGE_NORM, CLS_PREPEND, POOL (class token and mean) and L2_NORM. `ampk_run_vision_s.als` has the
      pool work of PATCH_EMBED and the attention probe, and the FP bracket. Only the vision and full profiles link both.
    - `ampk_ops_text_s.o` from `ext/ml_mobile/text/ampk_ops_text_s.als` walks the `STEP` program and runs its text
      operators: view resolution, `EMBED`, norms, activations, RoPE, KV rows, self and cross attention, F32 and F16
      tiles, tile stores and `MATMUL` fusion. The arithmetic leaf returns the tier request and job arguments to
      `ext/ml_mobile/text/ampk_text_host_s.als`, which selects the tier slot and runs the scheduler.
      `ampk_text_call_s.als` owns the worker frames, makes the indirect kernel calls and forwards `LOGIT_RULES`.
      Native scheduler and stack-recording callbacks
      remain optional, and Wasm32 always runs the worker on the calling thread.
      `ext/ml_mobile/text/build_text.aln` appends the binary16 kernels of
      the target to the source: `ampk_half_s.als` with `ampk_half_a64_s.als` or `ampk_half_x64_s.als` on native
      targets, and `ampk_half_wasm_s.als` on Wasm32. A Wasm32 module whose C units have no SIMD128 takes the smaller
      `ampk_half_scalar_s.als`, under the target name `wasm32-scalar`.
      `CROSS_ATTN` needs no speech unit. Without an `ENCODER_KV` buffer it returns `AMPK_ERR_BACKEND` in every
      profile. Text packages can't contain it, because validation rejects it.
      `ampk_gemm_f32_rows` in the same leaf is the F32 GEMM of MEL_LOG, CONV1D, LSTM and PATCH_EMBED. The core calls
      it from the speech and vision pool callbacks and then applies the logarithm of MEL_LOG.
    - `math_e10_native.o` builds from `ext/ml_mobile/ampk_math_e10_s.als`. The runtime also links
      `ampk_ops_speech_s.o` (`ext/ml_mobile/ampk_ops_speech_s.als`): speech and VAD program runner plus STFT,
      log-mel, LSTM and VAD row kernels. Standalone text and vision profiles leave it out.
      - `ampk_run_speech_s.als` has the `ampk_run_par` callback. It runs the shared GEMM and KV store that a leaf asks for
        in a tile record, plus the encoder ops shared with vision.
- **ISA flags & dispatch:** exact per-unit `-march` flags; runtime gating via `getauxval(AT_HWCAP/2)` (Linux/Android) and `sysctl` (Apple); Android linked with `-Wl,-z,max-page-size=16384` ([multi-target guide](../../multi-target.md#2-object-emission-library-mode--host-link-flags)).
- **Public API & state machines (`ampk.h`):** lifecycle `ampk_open_{path,fd,reader}`, `ampk_budget`, `ampk_verify_hash`, `ampk_close`; errors populate `ampk_err` (`AMPK_ERR_{FORMAT,ARG,UNSUPPORTED,MEMORY,NONFINITE,RANGE,BACKEND,MAP,MASKED}`).
  - Text machine (`EMPTY` / `READY` / `NO_LOGITS` / `POISONED`): `ampk_prefill`, `ampk_append`, `ampk_sample`, `ampk_logits`, `ampk_reset(keep_pos)`. Whisper gates the decoder behind `ENC_NONE` / `ENC_VALID` (`ampk_audio_encode`) and enforces Whisper prompt grammar.
  - VAD stages into `VAD_STAGE` and commits to `VAD_STATE` only on success (`ampk_vad_step`). Vision validates `1 <= w, h <= 4096` (`ampk_image_embed`). Tokenizer caps input at `65,536 B` (`ampk_tokenize`, `AMPK_TOK_PARSE_SPECIAL`).
- **Open & admission:** steps 1-4 open a single `fd`, stack-read the `1,152 B` prefix, compute `B_cpu`/`B_metal`, and under a process lock verify `available` and cgroup `memory.max - memory.current` against `reserved + B + margin(B)` (`margin = max(32 MiB, B/20, host_margin)`), selecting Metal or CPU without credit double-counting.
  - Steps 5-10 reserve the 64 KiB-aligned slab, single-cursor read + full validation (canonical views, tight buffers/region, kind sets) + zero-fill regions 2-4, copy or `mmap` `WEIGHTS`, spawn `eff_threads` OS-guarded stacks, init Metal if admitted, and retain `B` in the ledger until `ampk_close`.
- **Hot-interval zero-alloc & threads:** zero `malloc`/`mmap`/thread/`memory.grow` between `ampk_open` and `ampk_close` (audited via interposition, `strace`, and single-`memory.grow` Wasm decode); sense-reversing spin+futex/condvar pool with `cpufreq` big-core pinning (Android) or user-interactive QoS (Apple).
- **Sampler (`ampk_sample_s.als`, oracle `ref_sample.aln`):** deterministic binary64 pipeline (repetition penalty -> greedy if `temp == 0` -> descending sort + `top_k` -> max-shifted `exp` softmax -> `top_p` -> `min_p` -> Philox-4x32-10 draw) entirely inside `SAMPLER_SCRATCH`.
- **Tokenizer (`ampk_view_piece`, `tok_native.o`, `tok_api.o`):** Lean-verified `ampk_view_piece` in
  `tok_native.o` selects piece boundaries for Llama 3, Qwen2/3, and SmolLM2 over package-embedded Unicode ranges.
  The same object handles validation, the special-token trie (`<= 1,024` specials) and split,
  the MSD radix vocab index, binary-searched `(left, right)` merges, and the bounded indexed min-heap in
  `TOKENIZER_SCRATCH`, behind the C ABI in `ext/ml_mobile/ampk_tok_api_s.als`. Whisper is decode-only.
- **Wasm32 host interface:** two-stage async open (`ampk_wasm_open_{begin,write,finish,abort}`, `8 MiB` staging buffer, single `memory.grow`, linear memory reused across opens; separate SIMD128 & relaxed-SIMD `.wasm` modules). `lib/ml_mobile/rt.aln` exposes fixnum-handle `!ffi` bindings with zero Alien-heap per-token allocation.
- **Footprint budget:** profiles `text`, `speech`, `vision`, `full` strictly `< 200,000 B` across Apple (`-dead_strip` segment delta), Android/Linux (stripped `.so` + JNI), browser (`.wasm` + minified JS), and WASI.

## 8. Kernels per Tier

- **Decode (GEMV):** memory-bound; NEON widening `smull`/`sadalp`, DotProd `sdot` over layout 1 (4-row reuse), Wasm SIMD128 `extmul`/`dot_i16x8_s`, Wasm relaxed SIMD `i32x4.relaxed_dot_i8x16_i7x16_add_s` with unsigned `Q4_0` nibbles and `-8 * s` correction. Interleaved `Q4_0` XOR-`0x88` enables sign-extended `16 * q` shifts. I8MM unused for 1-row decode.
- **Prefill (GEMM):** compute-bound. For Layout-2 Q8_0 and Q4_0, I8MM uses `smmla` over eight weight rows and
  eight or four activation tokens. A 16-token tile takes two passes; only sub-four-token tails use DotProd.
  Each packed 16-block activation tile serves all weight groups in the batch, keeping even and odd sums separate.
  The exact Section 5 attention contract holds across call boundaries.
- **KV cache:** `[layer][kv_head][pos][head_dim]`; `Q8_0` KV requires `head_dim % 32 == 0` and `<= 1%` PPL delta + `>= 99%` top-1 agreement vs `F16`.
- **8.4 Metal (text `STEP`, strict profile `metal-strict-v1`):** Exact CPU-matching set (norms, attention, quant, KV, RoPE, embed, add/mul/act) + bounded matrix set (decode/prefill, including `MATMUL` and `LOGITS`).
  - Pre-bias dot-product bound (for reduction length `K <= 2^20`, block count `nb`, `g(n) = n * 2^-24 / (1 - n * 2^-24)`, and `T` = sum of absolute values of exact product terms, counting `Q4_K` scale and minimum terms separately before cancellation): `|y_gpu - y_cpu| <= (g(K+4) + g(nb+4)) * T + K * 2^-126`.
  - Post-bias allowance: adding bias rounds once per backend, allowing up to `2^-24 * (|y_gpu_b| + |y_cpu_b|)` additional difference on the finite, rounded post-bias outputs `y_gpu_b`, `y_cpu_b` (plus `2^-149` if a biased result is subnormal).
  - Each `+`, `-`, `*` rounds once without contraction or subnormal flushing (`metal-strict-v1` rejects families that fail the offline subnormal suite or flush subnormals; bounded-FTZ Apple Silicon GPUs are qualified separately under `metal-ftz-v1` in [`alien-ml-mobile-metal-ftz-addendum.md`](alien-ml-mobile-metal-ftz-addendum.md)).
  - Device/OS qualification table + open-time contraction/div/sqrt/randomized probe; greedy argmax on GPU; one synchronous command buffer per step; C++ dual-compile shim for Linux CI.
    - The `metal_host` suite rejects overlapping table rows with `lib/ml_mobile/metal_qual.aln`.

## 9. Models

- **Text (`bench/ml_mobile/models.json`):** mandatory Wave 1 artifact Llama 3.2 1B `Q4_0` (`--pure`); Llama 3.2 1B/3B, Qwen2.5 0.5B/1.5B, Qwen3 0.6B/1.7B, SmolLM2 360M (`F32`/`F16`/`BF16`->`F32`/`Q4_0`/`Q8_0`/`Q4_K`/`Q6_K`).
- **Whisper (`AUDIO_ENCODE` + `STEP`):** tiny/base (`F16`/`Q8_0` `ggml`); log-mel `<= 1e-3` max abs error and identical `LOGIT_RULES` masks vs whisper.cpp. **Silero VAD v5 (`VAD_STEP`):** 64-sample context + 512-sample chunk @ 16 kHz; speech prob within `1e-3` of whisper.cpp.
- **Vision (`IMAGE_ENCODE`):** SigLIP base-patch16-224 & CLIP ViT-B/32 (`.safetensors` `F16`/`Q8_0`); cosine `>= 0.999` (`Q8_0`) / `>= 0.9999` (`F16`) vs FP32 over 100 pinned images.
- **Licenses:** zero committed weights or comparator binaries; CI uses synthetic fixed-seed models.

## 10. Verification and Testing

### 10.1 Proofs

- **Extracted contracts:** In [`bench/verify/ml_mobile/`](../../../bench/verify/ml_mobile/),
  `alien-lean --typed --import-prelude` translates `verify_{quant,layout,control,plan,vision}.aln` into
  the five `MlMobile*TypedExtracted.lean` modules checked by `ml-mobile-typed`.
- **Hand-written proofs:** All five companions import their paired typed contracts and retain live pins.
  Plan retains pinned-model evidence for its original 21 obligations. It adds `scratch_alignment_agrees`
  over `MlMobilePlanTypedExtracted`.
  Retiring the last four `debt:*` rows leaves zero under `bench/verify/ml_mobile/` in the
  [structural lock](../../../bench/verify/proof_value.lock). The `verify_plan.aln` projections remain
  model-level with no direct production callers.
  The gate replays the same operands in the `Int` and `Int64` views. It checks B17 against packed FP16 scale
  positions and B34 against `per-thread-scratch` on the same META fields. Linux x86-64 and AArch64 also compare
  B34 with the shipped `ampk_view_scratch` allocator and run native pool and tensor boundary checks.
  The three scratch inputs exercise rounding up and preserving an already-aligned 3,072-byte request.
  With Clang and `ld.lld`, the gate compares B13 offsets with live `ampk_exec_ops` KV writes and evaluates
  `i8mmPathStack` using the verified AArch64 I8MM and lower-tier stack caps. The kernel build suite independently
  walks the decoded ELF and Mach-O call graphs and checks each call chain against the same caps.
  These LLVM checks are mandatory in `lean-verify` CI and with `MLM_REQUIRE_NATIVE=1`. They cover the
  declared call paths, not arbitrary machine code.
  - [Control proofs](../../../bench/verify/ml_mobile/MlMobileControlProofs.lean) use 15 extracted projections
    for Whisper grammar and timestamps, BPE heap and token bounds, and sampler capacity and ordering.
    The 19 companion theorems cover score precedence, top-k selection and inclusive nucleus crossing.
    The [replay](../../../bench/verify/ml_mobile/control_vectors.aln) checks 154 transitions, three traces and
    53 boundary cases in Pure Alien and Lean. The probe checks blank suppression across a byte boundary and
    distinguishes valid BPE ranks from a synthetic full-width load. With Clang and `ld.lld`, it rejects 28
    native faults and one re-extracted sampler fault. It does not verify floating-point arithmetic.
  - [Vision proofs](../../../bench/verify/ml_mobile/MlMobileVisionTypedProofs.lean) use the typed extract to prove
    signed resize rounding and tensor bounds. Linux x86-64 replay rejects 30 native faults.
  - Every target resamples rows with `ampk_vis_e10_vrow`, which the ring proof covers.
- **Fail-closed gate (`make verify-ml-mobile`):** Requires `lean`, checks byte-exact extraction freshness and
  verifies `0 sorry` (zero skipped proof steps inside Lean). Across 10 files it audits 132 public theorems
  (179 total including private helpers) against the [manifest](../../../bench/verify/ml_mobile/theorems.txt)
  with `run_verify.aln --verify-acr-file`. Linux x86-64 requires native vision replay with the
  [Pure Alien ELF linker](../../../bench/alien_os/uk_web/uk_elf_link.aln).
- **Tests (`tests/ml_mobile/run_ml_mobile_tests.aln`, `--fast`/`--full`, parallel):**
  - Bit-exact kernels (`qemu-aarch64`), CPU feature dispatch (`cortex-a53`/`a76`), FP env save/restore, signed-zero checks, whole-model `prefill(n) == n x append` parity across `1..8` threads.
  - Plan/dataflow/nonfinite/alignment negatives, positive plans per model kind, Whisper prompt grammar & `P > 1`, state-machine poison/rollback, hostile package fuzzing + mutating files, Wasm memory ceiling/reuse, sampler/tokenizer/Metal oracles.
  - Optional llama.cpp parity ([`bench/ml/llm/bench_qdecode_llamacpp.aln`](../../../bench/ml/llm/bench_qdecode_llamacpp.aln)), ASan+UBSan, `make test-ml-mobile`, `alien-fmt --check`, Phase 0 caps, `sync-doc-links.aln --check`.

## 11. Benchmark Protocol

Measurements follow this section; verdict rules live in [`alien-ml-mobile-bench-design.md`](alien-ml-mobile-bench-design.md).

- **Classes:** format-matched (`llama.cpp` same GGUF, `whisper.cpp` same `ggml`) vs system (MLX 4-bit g64, ExecuTorch 8a4w, `mlx-whisper`, vision).
- **Arms & timing:** one timing adapter per platform (`C`/`Python`, iOS/Android host apps, per-engine browser context) timing prompt submission to token callback; free-running (mandatory for decode headlines) and fixed-continuation; explicit lookahead uncertainty (`<= 5%` for equal-work rows); `matched` and `best` configs; pinned core affinity/QoS; 10 interleaved runs after 2 warmups (fresh process/app per run, 60 s phone cooldown).
- **Metrics:** decode tok/s (`128` gen after `128`/`1024` prompt), prefill tok/s & warm/cold TTFT (empty & warm shader cache), `rss_peak` (`VmHWM`/`ru_maxrss`) & `charged_peak` (`phys_footprint` / `RssAnon+swap`), weight traffic, profile footprint, and fixed 4,096-token sliding-window perplexity/top-1 quality.
- **Release matrix & reporting:** physical Mac, iPhone, Android 15 ARM64 phone, and Linux/Android Chrome (`bench/ml_mobile/results_<platform>.json`, [Appendix C](#appendix-c-benchmark-result-schema)); Light/Dark SVGs rendered by `bench/ml_mobile/gen_charts.aln --check` into `docs/assets/bench/ml/ml-mobile-*.svg` ([writing style guide](../../writing-style-guide.md#5-visual-assets-banners--svg-chart-grids)).

## 12. Waves and Exit Criteria

- **Waves 1-6:** (1) foundations: GGUF streaming reader, `Q4_0`/`Q8_0` layouts 0-1, references, plan/memplan/checker, `W1` proofs, scalar/NEON/DotProd tiers, Mac `Q4_0` llama.cpp parity & size prototype; (2) CPU perf & mobile builds: I8MM layout 2, `Q4_K`/`Q6_K` layout 3, `Q8_0` KV, pool & fusions, BPE tokenizer, iOS/Android builds + JNI + `rt.aln`, CPU resource gates; (3) Wasm32: SIMD128 + relaxed-SIMD modules, two-stage async open, browser/WASI loaders & timing page;
  - (4) Metal: text `STEP` kernels, single command buffer, qualification/probe, Mac & iPhone Metal rows + memory stress; (5) Whisper & Silero VAD: `ggml` reader, STFT/mel/encoder/decoder/logit rules, VAD state machine; (6) Vision: `.safetensors` reader, SigLIP & CLIP programs.
- **Wave 7 (Alien-native kernels):** pure-`.aln` `Q8_0` kernels in [`lib/ml_mobile/kernels_q8.aln`](../../../lib/ml_mobile/kernels_q8.aln) (`--caps none --strict-types`), linked via [`tests/ml_mobile/w7_lib_entry.aln`](../../../tests/ml_mobile/w7_lib_entry.aln) and driven by the pure-Alien [`tests/ml_mobile/harness/rt_w7_harness.aln`](../../../tests/ml_mobile/harness/rt_w7_harness.aln).
  - Wasm & bit-exact harnesses: [`tests/ml_mobile/w7_wasm_test.aln`](../../../tests/ml_mobile/w7_wasm_test.aln), [`tests/ml_mobile/harness/w7_wasm_shim.mjs`](../../../tests/ml_mobile/harness/w7_wasm_shim.mjs), [`tests/ml_mobile/harness/w7_wasm_timers.als`](../../../tests/ml_mobile/harness/w7_wasm_timers.als) (benchmark loops), [`tests/ml_mobile/test_kernels_bitexact.aln`](../../../tests/ml_mobile/test_kernels_bitexact.aln).
  - Measurements: [`bench/ml_mobile/w7_kernel_measurements.json`](../../../bench/ml_mobile/w7_kernel_measurements.json); 6 compiler-gap reproducers in [`tests/ml_mobile/w7_compiler_gaps.aln`](../../../tests/ml_mobile/w7_compiler_gaps.aln) tracked in [`docs/internals.md`](../../internals.md#correctness--parity-open).
  - Gap status: `gap-q8-u8-vsdot` and Wasm32 arena-LOS writability resolved; `gap-q4-0-nibble-dot`, `gap-q4-k-nibble-dot`, `gap-i8mm-smmla-tile`, `gap-wasm-relaxed-u4s8-dot`, `gap-runtime-dispatch-q8` tracked.

## 13. Ownership, Integration Allowlist and Gates

- **Owned:** `lib/ml_mobile/`, `ext/ml_mobile/`, `tests/ml_mobile/`, `bench/ml_mobile/`, `bench/verify/ml_mobile/`, `examples/ml_mobile/`.
- **Approved additive allowlist:** `Makefile` (`ml-mobile-runtime`, `test-ml-mobile`, `verify-ml-mobile`), `tools/scripts/check-test-hygiene.aln`, `tests/tooling/run_sanitizers_test.aln`, `docs/{cli-and-tooling,verification-and-security,internals,README,benchmarks}.md`, `AGENTS.md`, `lib/README.md`, `README.md`, `tools/scripts/{setup-deps.sh,update-bench-docs.aln}`.
- **Untouched:** `src/`, `ext/ml/`, `lib/ml/` (import only), `bench/verify/{ml/,run_verify.aln}`, `ext/touch/`, `lib/touch/`, all crypto files.
- **Size caps:** `.aln` and C files `<= 2,000` LOC, functions `<= 150` LOC.

## 14. Risks

- Mature repacked comparators (`llama.cpp`) narrow decode margins; wins lean on fusion, low overhead, prefill, and memory.
- Physical phone access gates release-matrix completion; Apple `full` profile footprint is tight; Metal exactness requires per-OS-build qualification (CPU fallback until qualified); optional cross-toolchains use `[SKIP]`; Init-only Lean tactics de-risked in Wave 1; packer fails closed on format drift.

## Appendix A. Byte Layouts

- **Prefix (`1,152 B` @ `0`):** `128 B` header (`AMPK`, `u16` ver `1.0`, `header_size=128`, `section_count 5..16`, `u64 file_size`, `u64 xxh64`, reserved zero), `16 x 32 B` section descriptors @ `128`, `512 B` `META` fixed prefix @ `640`.
- **Section descriptor (`32 B`):** `u32 kind` (`1 META`, `2 TENSORS`, `3 WEIGHTS`, `4 PLAN`, `5 MEMPLAN`, `6 TOKENIZER`), `u32 flags` (bit 0 optional), `u64 offset`, `u64 size`, `u32 align_exp (6..16)`, `u32 reserved`.
- **Tensors:** `16 B` header (`1..16,384` tensors, `1..1,024` spans) + `64 B` tensor entries (dense id, GGUF dtype `{0,1,2,8,12,14}`, layout `0..3`, span, 4 dims, quant/scale offsets & sizes) + `16 B` 16 KiB-aligned spans (`<= 1 GiB`).
- **Layouts:** `0` GGUF row-major; `1` `(4, Bq)` interleaved + XOR `0x88` (`Q4_0`); `2` `(8, 8)` interleaved + XOR `0x88`; `3` split `Q4_K` (`16 B` hdr + `128 B` qs) / `Q6_K` (`18 B` hdr + `192 B` ql/qh).
- **Plan:** `16 B` header (`1..8` programs, `1..65,536` ops/views) + `16 B` program descriptors (`1 STEP`, `2 AUDIO_ENCODE`, `3 VAD_STEP`, `4 IMAGE_ENCODE`) + `32 B` views (target bit 31 = tensor, row mode `0..2`, offset, stride, row_bytes, const_rows) + `64 B` ops (opcode, flags, operand count, 6 view ids, 6 `u32` imms, 2 `f32` imms).
- **Memory Plan:** `16 B` header (`u64 static_size`, `0..1,024` buffers, `0..32` roles) + `32 B` buffer entries (`align_exp 6..14`, bit 0 persistent) + `8 B` role entries (`1..13` mapped 1:1 to exact `META`-derived sizes and fixed representations).
- **META (`512 B` prefix + KV tail):** `model_kind (1..4)`, `arch (1..8)`, bounded dims (`layers/encoder_layers 1..256`, `vocab 256..262,144`, `T_max 1..131,072`, `P 1..512`, `T_src 1..4,096`, `audio_window <= 480,000` / `512` VAD, `image_size <= 1,024`, `max_threads 1..64`, `norm_eps in [2^-40, 1]`; unused fields 0) + UTF-8/`u32[]` metadata tail.
- **TOKENIZER:** `32 B` header (`family 1..4`, `vocab`, `merges 0..1,000,000` [0 Whisper], `specials 0..1,024`, `ranges`, `blob_bytes`) + `12 B` token entries (`<= 256 B`, flags `0/1/2`) + sorted special ids + `16 B` strictly-increasing `(left, right, result, rank)` merges + `12 B` Unicode ranges (`<= 0x10FFFF`) + byte blob.
- **Activation blocks:** `A8_32` (`36 B`: `f16 d`, `i16 s`, `i8 q[32]`), `A8_256` (`276 B`: `f32 d`, `i16 bsum[8]`, `i8 q[256]`).

## Appendix B. Lean Theorem Inventory

35 target statements (`[E]` extracted `<name>_spec`, `[M]` hand-written Init-only):

- **Quantization & kernels (`verify_quant.aln`, `MlMobileQuantProofs.lean`, 1-13):** `q8_0_block_dot_bound` (`<= 520,192`), `q4_0_block_dot_bound` (`<= 32,512`), `q4_0_xor_identity`, `q4_0_shifted_dot_bound`, `q4_k_subblock_dot_bound` (`<= 60,960`), `q4_k_superblock_bound` (`<= 30,723,840`), `q4_k_min_bound` (`<= 2,048,256`), `q4_k_scale_decode_range`, `q6_k_superblock_bound` (`<= 133,169,152`), `smmla_lane_bound`, `relaxed_dot_correction`, `a8_bsum_bound` (`<= 4,064`), `[E] kv-row-index-bound`.
- **Layouts (`verify_layout.aln`, `MlMobileLayoutProofs.lean`, 14-20):** `interleave_injective`, `interleave_extent`, `interleave_inverse`, `[E] scale-index-bound`, `layout_size_formula`, `row_partition_cover`, `span_cover`.
- **Plan & memory (`verify_plan.aln`, `MlMobilePlanProofs.lean`, 21-35):** `range_disjoint_correct`, `derived_interval_correct`, `check_pairs_sound`, `affine_rows_endpoints`, `init_coverage_sound`, `view_in_bounds`, `[E] bounds-check-no-overflow`, `[E] align-up-correct`, `[E] regions-fit`, `tile_cover`, `[E] context-guard`, `role_writes_complete`, `step_row_equivalence`, `[E] scratch-fits`, `[E] encoder-kv-index-bound`.

## Appendix C. Benchmark Result Schema

`bench/ml_mobile/results_<platform>.json` uses schema `ampk-bench-v12` (extended by `ampk-bench-v13` in [`alien-ml-mobile-bench-design.md`](alien-ml-mobile-bench-design.md)):

- Top-level: `{schema, captured_at, device: {name, chip, os}, rows: [...]}`.
- Per-row fields: `row_id`, `arm`, `kind` (`native|browser`), `session_id`, `artifact_sha256`, `source_artifact_sha256`, `config`, `placement`, `backend`, `weights_mode`, `repack`, `kv_type`, `kv_capacity_tokens`, `prompt_tokens`, `gen_tokens`, `mode`, per-rep timing/memory/paging arrays, and quality evidence.
