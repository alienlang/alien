# AlienFSM: Zero-Stall Verified Constrained Decoding and Speculative Draft-Tree Verification

AlienFSM is a 100% pure-Alien (`.aln`) structured and constrained decoding engine, adaptive bitmask generator, and speculative draft-tree verifier ([`ext/ml/fsm/`](../../ext/ml/fsm/)), paired with Pure-Alien `.aln -> PTX 7.0 sm_80` warp-vectorized CUDA logit-mask & argmax kernels ([`lib/ml/cuda_attn_mods/cuda_fsm_mask.aln`](../../lib/ml/cuda_attn_mods/cuda_fsm_mask.aln), [`ext/ml/fsm/fsm_cuda.aln`](../../ext/ml/fsm/fsm_cuda.aln)) and 15 machine-checked Lean 4.36.0 proofs ([`bench/verify/fsm/`](../../bench/verify/fsm/)).

## 1. Architecture Overview

AlienFSM compiles JSON Schema, regular expressions, and unambiguous EBNF/CFG grammars into a single unified Byte-Level Deterministic Pushdown Automaton (`PdaGrammar`) and precomputes two-tier adaptive token bitmasks over a reusable byte-level tokenizer index (`VocabTrie`).

Core components:
- **Unified Byte-Level DPDA ([`ext/ml/fsm/fsm_dpda.aln`](../../ext/ml/fsm/fsm_dpda.aln)):**
  - Synthetic non-callable entry `rule 0` and strictly non-nullable callable rules `r >= 1` (`1 <= R <= 8,191`, global states `S <= 65,535`, compressed byte equivalence classes `K <= 256`).
  - `O(1)` recursive EOF closure (`stack_eof_ok[sp]`) supporting nested accepting call stacks without scanning the stack on each decode step.
  - Exact `FOLLOW(r)` fixpoint with fail-closed shift/push/pop conflict detection (`-4`), Kahn `ACT_PUSH` DAG acyclicity verification (`P_max <= 32`), and mathematically sufficient per-byte dispatch budget `max_stack_depth + P_max + 1`.
  - Exact 8-state RFC 3629 UTF-8 byte DFA embedded inside JSON strings and regex character classes so multi-byte UTF-8 scalars split across arbitrary BPE token boundaries are handled with zero malformed UTF-8 and zero spurious masking.
- **Reusable `VocabTrie`, Hybrid Sparse/Dense Base Masks, and Epoch-Safe Delta Cache ([`ext/ml/fsm/fsm_vocab.aln`](../../ext/ml/fsm/fsm_vocab.aln), `ext/ml/fsm/fsm_dpda.aln`, [`ext/ml/fsm/fsm_matcher.aln`](../../ext/ml/fsm/fsm_matcher.aln)):**
  - Contiguous DFS-ordered normal token ranges with bottom-up 4-bit self-loop subtree certificates (`JSON_WS`, `JSON_STR_SAFE`, `ASCII_DIGIT`, `ASCII_ALNUM_US`), strictly excluding EOS, special, and empty tokens from the trie.
  - Hybrid sparse (`<= 256` tokens as `u32` list) and dense (`W = ceil(V / 64)` 64-byte-aligned `u64` words) `base_mask` storage with bounded-probe (`<= 4`) payload deduplication and pure-pop state memoization.
  - Collision-free failure-inclusive Delta Cache using a fixed `O(1)` slot hash, exact top-`k` stack frame comparison, empty-stack and peak-push headroom guards, and `O(1)` epoch-clear ring wraparound.
- **100% Pure-Alien Frontends ([`ext/ml/fsm/fsm_json_schema.aln`](../../ext/ml/fsm/fsm_json_schema.aln), [`ext/ml/fsm/fsm_regex.aln`](../../ext/ml/fsm/fsm_regex.aln), [`ext/ml/fsm/fsm_ebnf.aln`](../../ext/ml/fsm/fsm_ebnf.aln)):**
  - Fail-closed Draft 2020-12 JSON Schema canonical-output compiler (`object` with canonical key order and required-but-undeclared promotion, `array` with `prefixItems`/`items`/`minItems`/`maxItems`, `integer` exact decimal range DFA in `[-2^53, 2^53]`, RFC 8259 `number`, `string` escapes/UTF-8/`minLength`/`maxLength`/`pattern`/`format`, `enum`/`const` intersection, `anyOf`, instance-value-disjoint `oneOf`, recursive `$defs`/`$ref`).
  - Standalone UTF-8 full-match Regex compiler (Thompson NFA to subset DFA with anti-DoS state and repetition caps) and unambiguous DPDA EBNF/CFG compiler (SQL SELECT/FROM/WHERE/ORDER BY/LIMIT and recursive grammars; flat literal alternations compile via an exact two-pass `O(total_bytes)` prefix trie up to `4,096` DPDA states, and general rules compile via a per-rule Thompson NFA up to `8,192` nodes determinized up to `4,096` DFA states).
- **Zero-Allocation Hot Path, UndoJournal, and Speculative Draft-Tree Verifier (`ext/ml/fsm/fsm_matcher.aln`):**
  - Compiled via `--lib --strict-c-abi --strict-types --caps ffi --lib-tc=r15 --verify-ir -O2` exposing 16 checked-extent C99 ABI functions (64-byte arena alignment, overflow-safe `int64_t` capacity checks, full input/output disjointness checks, and odd-`u32` safe `fill_bitmask_u32` staging).
  - Exact `low_water_sp` staging UndoJournal with zero observable mutation on failed token accepts, post-success ring eviction (`MAX_UNDO = 4,096`), and dedicated `256 * max_stack_depth` scratch undo for `verify_draft_tree`.
  - Iterative CSR speculative draft-tree verifier supporting up to 256 Medusa/Eagle draft nodes with `O(1)` illegal-subtree pruning, optional per-surviving-node post-token bitmask emission, and atomic dry-run `commit_tree_path`.
  - Mandated load-time grammar validator (`alien_fsm_validate_grammar`) invoked inside `alien_fsm_matcher_init`.
- **Pure-Alien `.aln -> PTX 7.0` Warp-Vectorized Logit-Mask Kernels ([`lib/ml/cuda_attn_mods/cuda_fsm_mask.aln`](../../lib/ml/cuda_attn_mods/cuda_fsm_mask.aln), [`ext/ml/fsm/fsm_cuda.aln`](../../ext/ml/fsm/fsm_cuda.aln)):**
  - Supports `fp32`, `fp16`, and `bf16` batched logits `(B, V)` using alias-free 128-bit `ld.global.v4.u32` / `st.global.v4.u32` PTX, exact IEEE negative infinity (`-INFINITY`, `0xFC00`, `0xFF80`), per-row 16-byte alignment checks, and scalar bounds-checked tails for arbitrary vocabulary sizes.

## 2. Formal Verification (Lean 4.36.0)

All 15 core theorems in `bench/verify/fsm/AlienFSM/{Spec,Bitmask,RollbackSpeculative,Audit}.lean` are checked by [`bench/verify/fsm/verify_lean.aln`](../../bench/verify/fsm/verify_lean.aln) under Lean 4.36.0 with `0 sorry`, `0` custom axioms, and `0 native_decide` (relying strictly on standard Lean core axioms `{propext, Quot.sound, Classical.choice}`):
- `canAcceptEof_eq_stackEofOk`: equivalence of `O(1)` `stack_eof_ok[sp]` to recursive EOF closure.
- `stepByte_fuel_sufficient`: exact `maxDepth + pMax + 1` per-byte dispatch fuel sufficiency for validated grammars.
- `utf8_dfa_sound_complete` and `utf8_split_token_composition`: soundness, completeness, and cross-token composition of the 8-state RFC 3629 UTF-8 byte DFA.
- `Bitmask.getBit_setBit`: packed 64-bit word bit-indexing bijection.
- `bulk_self_loop_certificate`: soundness and completeness of VocabTrie self-loop bulk subtree acceptance.
- `mask_soundness`, `accepted_seq_sound`, and `mask_completeness`: soundness of unmasked tokens, accepted trace and EOS-terminated language membership, and completeness of the two-tier adaptive bitmask engine.
- `delta_cache_insert_lookup_equiv`: bit-exact equivalence of failure-inclusive Delta Cache lookup to fresh evaluation.
- `low_water_rollback_exact` and `failed_accept_zero_mutation`: exact stack and `stack_eof_ok` restoration across compound push/pop tokens and zero observable state mutation on rejected tokens.
- `pruned_subtree_soundness`, `speculative_tree_equivalence`, and `commit_tree_path_equiv`: exact equivalence of speculative draft-tree pruning, post-token masks, and dry-run atomic path commits to sequential constrained decoding.

Trusted Computing Base (TCB) scope: Lean 4.36.0 proves the abstract DPDA, UTF-8 byte DFA, two-tier
classifier, Delta Cache, low-water UndoJournal, and speculative tree models. The `.aln` runtime,
schema/regex/EBNF frontends, x86-64 codegen, and CUDA kernel sit outside the Lean kernel TCB and are
verified via `alien_fsm_validate_grammar`, `alien --verify-ir`, CPU-vs-GPU bit-exact parity tests, and
`153,980` executed three-layer differential fuzz assertions (including `160` unique Layer-2C UTF-8 fixture
pairs sampled over `1,500` randomized trials) plus `40,000` C-ABI stress repetitions
([`ext/ml/fsm/tests/fuzz_100k.aln`](../../ext/ml/fsm/tests/fuzz_100k.aln), `0` divergences).

## 3. Verified Performance Summary

CPU measurements on AMD EPYC-Genoa (pinned core, warm steady state, zero hot-path heap allocations; full JSON log in [`bench/ml/fsm/results.json`](../../bench/ml/fsm/results.json)) comparing Pure-Alien AlienFSM against `xgrammar 0.2.9`, `llguidance 1.11.0` (`derivre 0.3.13`), `outlines-core 0.2.14`, and a hand-tuned `clang++ 23.1.3 -O3 -march=native` C++20 reference:

- **Qwen-3 Scale (`V = 151,936`, 19.0 KiB bitmask):**
  - `S1_simple_json` (`391.6 KiB` grammar): AlienFSM `0.200 us` native (`0.280 us` Python C-ext) matching C++20 `0.200 us` (`1.00x`), vs `xgrammar` `1.402 us` (`5.0x - 7.0x` faster) and `llguidance` `1.723 us` (`6.2x - 8.6x` faster); compile `9.41 ms` vs `xgrammar` `13.82 ms`.
  - `S2_tool_call_40` (40-field 8-tool union, `884.8 KiB` grammar): AlienFSM `0.201 us` native (`0.280 us` Python C-ext) vs C++20 `0.200 us`, `xgrammar` `1.342 us` (`4.8x - 6.7x` faster), and `llguidance` `1.733 us` (`6.2x - 8.6x` faster); compile `27.38 ms` vs `xgrammar` `22.72 ms`.
  - `S3_recursive_json` (`$defs`/`$ref` recursion, `401.7 KiB` grammar): AlienFSM `0.151 us` native (`0.270 us` Python C-ext), **1.30x** faster than C++20 `0.196 us`, vs `xgrammar` `1.372 us` (`5.1x - 9.1x` faster) and `llguidance` `1.722 us` (`6.4x - 11.4x` faster).
  - `S4_regex_uuid` (`4.8 KiB` grammar): AlienFSM `0.170 us` native (`0.251 us` Python C-ext), **1.24x** faster than C++20 `0.210 us`, vs `xgrammar` `1.312 us` (`5.2x - 7.7x` faster) and `llguidance` `1.742 us` (`6.9x - 10.2x` faster).
  - `S5_sql_cfg` (Pushdown SQL EBNF, `210.2 KiB` grammar): AlienFSM `0.220 us` native (`0.320 us` Python C-ext; vs C++20 `0.210 us`, `+4.8%` Active WIP), vs `xgrammar` `2.894 us` (`9.0x - 13.2x` faster) and `llguidance` `54.232 us` (`169x - 247x` faster); compile `4.91 ms` vs `xgrammar` `11.78 ms`.
  - Speculative draft-tree verification (`emit_masks = 0` legality-only): `0.78 - 1.85 us` (64 nodes) and `1.15 - 2.37 us` (128 nodes), or `7.69 - 11.96 us` (64 nodes with full masks; vs C++20 `0.62 - 1.12` / `0.78 - 1.30` / `6.25 - 7.45 us`, Active WIP).
- **Llama-3 Scale (`V = 128,256`, 16.0 KiB bitmask):**
  - Native fill p50 across `S1..S5`: `0.171 - 0.181 us` (`0.240 - 0.361 us` Python C-ext) vs C++20 `0.171 - 0.180 us` (`S4` `#1` `1.05x`, `S2`/`S5` tie `1.00x`, `S1` `0.994x`, `S3` `0.180` vs `0.171 us` Active WIP), `xgrammar` `1.252 - 2.604 us`, and `llguidance` `1.663 - 46.460 us` (`V = 32,000` `0.105 - 0.126` vs C++20 `0.070 - 0.084 us` remains Active WIP).
- **Live NVIDIA A100 (`SM 8.0`, 50% mask density, warm L2):**
  - Historical full A100 80GB baseline (`B = 1`, `fp16`/`bf16`): `1.74 us` CUDA Graph at `V = 128,256` (`2.92 us` stream), `1.80 us` CUDA Graph at `V = 151,936` (`2.93 us` `bf16` stream), and `5.975 ms/tok` constrained vs `6.082 ms/tok` unconstrained (`64/64` legal tokens) on the 8B-scale FP16 (`CUBLAS_COMPUTE_32F`) decode loop.
  - Pure-Alien `.aln -> PTX 7.0` certification on live A100 MIG `1g.10gb` (`SM 8.0`, CUDA 13.3.0): 100%
    bit-exact CPU-vs-GPU parity across `V = 32,000, 50,257, 128,256, 151,936` (`B = 1` and `B = 8`,
    `fp32/fp16/bf16`, exact CPU-oracle FP16 argmax including lowest-index cross-stripe ties
    `V = 3, 257, 512, 17`, and fresh-logit CUDA Graph replay), `4`-tool `compute-sanitizer` `0/0/0/0`
    (`memcheck`, `racecheck`, `initcheck`, `synccheck`), `2.27 us` (`V = 128,256`) / `2.44 us`
    (`V = 151,936`) `B = 1` CUDA Graph on the `1g.10gb` MIG slice, and `64/64` grammar-legal tokens with
    zero measurable decode stall (`24.94 ms/tok` constrained vs `25.01 ms/tok` unconstrained on the
    `cublasHgemm` FP16 8B-scale decode loop).

## 4. Build, Test, and Verification Quickstart

- Build the native Pure-Alien library (`--verify-ir -O2`):
  - `make -C ext/ml/fsm lib`
- Run smoke tests, adversarial ABI tests, and the three-layer differential fuzzer (`153,980` executed assertions + `40,000` C-ABI stress repetitions):
  - `make -C ext/ml/fsm test test-adversarial fuzz`
- Verify all 15 Lean 4.36.0 machine-checked proofs:
  - `build/alien-run --lib-dir lib --lib-dir bench/verify bench/verify/fsm/verify_lean.aln`
- Build and run the live NVIDIA GPU kernel benchmark (requires CUDA toolkit and GPU):
  - `make -C ext/ml/fsm cuda && ./ext/ml/fsm/build/bench_gpu_a100`
