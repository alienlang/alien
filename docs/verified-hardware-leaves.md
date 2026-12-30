# Dual-Body Verified Hardware Leaves

**One unified architecture for fast, auditable hardware kernels across Alien: pair every hand-tuned SIMD, crypto, DSP, ML, or runtime leaf with a pure portable reference oracle, a fail-closed opt-out switch, a shared Lean 4.36.0 refinement contract, and an automatic cross-tier A/B parity harness.**

> **Clean-Room Design Attribution:** The dual-body verified hardware-leaf convention documented here
> (pairing a portable reference oracle with an accelerated hardware leaf under a shared formal refinement
> contract and automated A/B parity testing) was inspired by Anthropic's
> [`anthropics/rattle`](https://github.com/anthropics/rattle) project (Anthropic PBC, Apache-2.0) and its
> `asm fn` dual-body pattern. Alien's specification, Lean 4.36.0 proofs, registry, and parity harness are
> authored 100% clean-room in pure Alien (`.aln`) and Lean 4.36.0 with zero verbatim copying.

## Quickstart

Run the unified registry audit, planted-fault self-tests, live multi-tier A/B parity suite across all 12 registered families, and standalone Lean 4.36.0 contract check:

```bash
make verify-hw-leaves
```

Fast developer loop (~11-15 s for `crypto`, `media_mobile`, and `alien_s` plus Lean 4.36.0 contract verification):

```bash
./tools/scripts/verify_hw_leaves.aln --quick --with-lean
```

Inspect the registry, run the manifest audit alone, run the planted-fault self-tests, or scope to one domain:

```bash
./tools/scripts/verify_hw_leaves.aln --list
./tools/scripts/verify_hw_leaves.aln --list --pillar crypto
./tools/scripts/verify_hw_leaves.aln --check-manifest
./tools/scripts/verify_hw_leaves.aln --self-test
./tools/scripts/verify_hw_leaves.aln --pillar crypto
./tools/scripts/verify_hw_leaves.aln --pillar media_mobile
./tools/scripts/verify_hw_leaves.aln --pillar audio_rt
./tools/scripts/verify_hw_leaves.aln --pillar ml
./tools/scripts/verify_hw_leaves.aln --pillar alien_s
```

Full domain-specific formal proofs, MIR CT-taint checks, and extraction freshness gates run through each pillar's dedicated Make target (`make verify-crypto`, `make verify-audio-rt`, `make verify-media`, `make verify-ml-mobile`, `make verify-ml`, `make verify-alien-s-extract`, and `make verify`).

---

## 1. The Convention: Four Mandatory Parts + Shared Formal Contract

Every hardware-accelerated leaf in Alien follows four engineering rules backed by one shared Lean 4.36.0 contract:

1. **Pure Portable Reference Body (`refBody`):** Written in pure `.aln` or freestanding Typed Alien-S.
   Defines the canonical semantics on every target (x86-64, AArch64, Wasm32, bare-metal) and executes
   automatically whenever hardware instructions are unavailable or disabled.
2. **Accelerated Hardware Leaf (`fastBody`):** Hand-tuned x86-64 (AES-NI, VAES, VPCLMULQDQ, SHA-NI, AVX2, BMI2/ADX, AVX-512), AArch64 (NEON, AES/PMULL, SHA2, DotProd, I8MM), Wasm SIMD128, or GPU/Metal kernel.
3. **Fail-Closed Capability Probe + Opt-Out Switch:** Runtime feature probing (CPUID, Linux `AT_HWCAP`, or explicit tier selector) paired with a deterministic opt-out switch (`ALIEN_NO_HW_AEAD`, `ALIEN_NO_SHA_NI`, `ALIEN_NO_HW_SHA`, `ALIEN_NO_HW_ECC`, `ALIEN_NO_HW_PQC`, `ALIEN_NO_HW_MEDIA`, `ALIEN_NO_AVX2`, `ALIEN_ML_QGEMM_IMPL`, `ampk_find_tier`, `adsp_x64_has_usable_avx2_fma`) that forces fallback onto the lower/portable tier.
4. **Live Multi-Tier A/B Parity Harness
   ([`tools/scripts/verify_hw_leaves.aln`](../tools/scripts/verify_hw_leaves.aln)):** Compiles each
   registered family's test suite and executes hardware and opted-out fallback tiers in a sanitized
   environment rooted at the checkout directory (clearing all 26 inherited opt-out and runtime-override
   variables before each run so parent shells cannot silently degrade hardware runs), checking exact
   outputs, live HW dispatch telemetry on the 5 instrumented families (`crypto-aead-gcm-siv`,
   `media-simd-r5`, `audio-rt-dsp`, `ml-cpu-fused-quant`, `alien-s-rt-bytes`), host `/proc/cpuinfo` ISA-flag
   gating across all 12 families (recording `[SKIP]` rather than false `[PASS]` when required host flags or
   optional tools/runners are absent, and failing closed if a probe reports missing ISA support contradicted
   by `/proc/cpuinfo`), malformed-input rejection where exercised, and zero swallowed `[SKIP]` / `FAIL`
   records.

---

## 2. Shared Lean 4.36.0 Formal Contract

[`bench/verify/alien_s/DualBodyLeafContract.lean`](../bench/verify/alien_s/DualBodyLeafContract.lean) is a
standalone `Init`-only Lean 4.36.0 module (zero project-local imports, **20 public theorems**, `0 sorry`,
`0 custom axioms`, using only Lean's standard `propext`, `Classical.choice`, and `Quot.sound`, compiled with
`-DwarningAsError=true` and checked 1-to-1 with `#print axioms` and SHA-256 statement pins in
[`bench/verify/run_verify.aln`](../bench/verify/run_verify.aln) and `make verify-alien-s-extract`).

It provides reusable conditional refinement and dispatch laws that future and refactored pillar proofs can import and instantiate:

- **Single-Tier Dispatch & Composition (`DualBodyLeaf`):**
  - `dual_body_dispatch_opt_out_is_ref`: setting `optOut = true` unconditionally selects `refBody`.
  - `dual_body_dispatch_no_cap_is_ref`: `hwCap = false` unconditionally selects `refBody`.
  - `dual_body_dispatch_fast_when_enabled`: `hwCap = true ∧ optOut = false` selects `fastBody`.
  - `dual_body_dispatch_refines_spec`: given `refBody = spec` and `fastBody = refBody`, `dispatch hwCap optOut x = spec x` for all `(hwCap, optOut, x)`.
  - `dual_body_dispatch_config_invariant`: `dispatch` produces identical results across all `(hwCap, optOut)` configurations.
  - `dual_body_dispatch_composition`: sequential composition of two verified dual-body leaves refines `spec2 ∘ spec1` independently of which tier each stage takes.
- **Multi-Tier Capability/Opt-Out Bitmask Cascades (`FastTier` / `tieredDispatch`):**
  - `maskAllows_zero_allow_false`, `maskAllows_zero_hw_false`, `tiered_dispatch_zero_allow_is_ref`, `tiered_dispatch_zero_hw_is_ref`: zero capability or full opt-out (`allowMask = 0`) falls back unconditionally to `refBody`.
  - `tiered_dispatch_refines_spec`, `tiered_dispatch_mask_invariant`: if every fast tier matches `refBody` and `refBody = spec`, then `tieredDispatch` refines `spec` for every `(hwMask, allowMask)`.
- **Precision-Bounded Refinement (`MetricBound`, reflexive + triangle inequality):**
  - `approx_dual_body_dispatch_bound` and `approx_tiered_dispatch_bound`: if `dist (refBody x) (spec x) ≤ epsRef` and every tier satisfies `dist (tier x) (refBody x) ≤ epsAB`, then `dist (dispatch x) (spec x) ≤ epsRef + epsAB`.
  - `approx_dual_body_zero_ulp_exact`: specializing to exact fast/reference equality (`∀ x, fastBody x = refBody x`, no `epsAB` term) preserves the reference error bound `epsRef` (`dist (dispatch x) (spec x) ≤ epsRef`).
- **Partial-Domain Rejection Parity (`Except ε β` / `isErr`):**
  - `checked_dual_body_refines_spec`, `checked_dual_body_rejection_parity`, `checked_tiered_rejection_parity`: if fast tiers match `refBody`'s `isErr` classification on every input, no hardware or opt-out mask changes acceptance or rejection relative to `refBody`.
- **Constructive Init-Only Witnesses:**
  - `three_tier_simd_cascade_selects_expected`: explicit 3-tier bitmask ladder (`hwMask = 30`, `allowMask ∈ {30, 6, 2, 0}`) selecting tier 1, tier 2, tier 3, and portable `refBody`.
  - `int_abs_dual_body_bound`: concrete integer absolute-error `MetricBound` instantiation (`Int.natAbs (a - b)`).

**Honest Scope Note:** Today `DualBodyLeafContract.lean` is verified as a standalone reusable contract; existing domain Lean proofs (`bench/verify/{crypto,audio_rt,media,ml_mobile,ml,alien_s}/`) prove their own domain properties directly and do not yet import `DualBodyLeafContract.lean`. Likewise, `DualBodyLeafContract.lean` proves conditional refinement laws from universal premises (`∀ x, fastBody x = refBody x`); finite runtime A/B tests check concrete input sweeps and regression suites rather than deriving universal premises automatically.

---

## 3. Unified Cross-Pillar Registry (12 Families Across 5 Domains)

[`tools/scripts/verify_hw_leaves.aln`](../tools/scripts/verify_hw_leaves.aln) maintains the canonical 12-family registry. Every registered `id` MUST have a live runner branch in `dispatch-family-core` (checked mechanically via dry-run dispatch probe; adding an unwired registry entry fails `--check-manifest` closed).

### Cryptography (`pillar = crypto`, 6 families)

- **`crypto-aead-gcm-siv`** (bit-exact):
  - **Ref:** [`lib/crypto_aes_ct.aln`](../lib/crypto_aes_ct.aln), [`lib/crypto_safe.aln`](../lib/crypto_safe.aln), [`src/air/rt/xa_air_rt_w1_data_aead.aln`](../src/air/rt/xa_air_rt_w1_data_aead.aln), [`src/air/rt/xa_air_rt_w1_data_siv.aln`](../src/air/rt/xa_air_rt_w1_data_siv.aln)
  - **Fast:** [`src/xa_comp_aead_x64.aln`](../src/xa_comp_aead_x64.aln), [`src/comp/xa_comp_aead_simd_x64.aln`](../src/comp/xa_comp_aead_simd_x64.aln), [`src/comp/xa_comp_aead_a64.aln`](../src/comp/xa_comp_aead_a64.aln)
  - **Probe / Switch:** `rt_aead_hw_probe` (`ALIEN_NO_HW_AEAD={unset,3,2,1}`)
  - **Domain Lean Proofs:** `AesCtExtractedProof.lean`, `ChaChaGhashExtractedProof.lean`, `Poly1305ExtractedProof.lean` (kernel-checked by `make verify-crypto`)
  - **Live Harness Check:** [`tests/crypto/hw_aead_v2_test.aln`](../tests/crypto/hw_aead_v2_test.aln)
    (`--call main` 222 checks covering NIST GCM, RFC 8452 AES-GCM-SIV, RFC 8439 ChaCha20-Poly1305, AES
    modes, AAD tamper rejection, OpenSSL 3.5.9 pinned sweep, and CPU-flag-pinned live `MBPS` HW-vs-portable
    throughput separation on `hw-auto` vs `=1`, failing closed if the host advertises AES/CLMUL without HW
    separation or reporting `[SKIP]` if absent; plus `--call digests-quick` 328 lengths and
    `--call aes-modes` bit-exact across all 4 tiers)
- **`crypto-cbc-stream`** (bit-exact):
  - **Ref:** [`lib/secret_mods/crypto_stream.aln`](../lib/secret_mods/crypto_stream.aln), `lib/crypto_aes_ct.aln`, [`src/air/rt/xa_air_rt_w1_data_sha1.aln`](../src/air/rt/xa_air_rt_w1_data_sha1.aln)
  - **Fast:** [`src/be/x64/xa_be_x64.aln`](../src/be/x64/xa_be_x64.aln), `src/comp/xa_comp_aead_a64.aln`
  - **Probe / Switch:** `rt_aead_hw_probe` (`ALIEN_NO_HW_AEAD={unset,1}`)
  - **Domain Lean Proofs:** `AesCtExtractedProof.lean` (via `make verify-crypto`)
  - **Live Harness Check:** [`tests/crypto/crypto_stream_test.aln`](../tests/crypto/crypto_stream_test.aln) (`hw-auto` == `ALIEN_NO_HW_AEAD=1`, `ALL_TESTS_PASSED`)
- **`crypto-sha256`** (bit-exact):
  - **Ref:** [`lib/crypto.aln`](../lib/crypto.aln), [`src/air/rt/xa_air_rt_w1_data_hmac.aln`](../src/air/rt/xa_air_rt_w1_data_hmac.aln)
  - **Fast:** [`src/air/rt/xa_air_rt_pal.aln`](../src/air/rt/xa_air_rt_pal.aln), [`src/be/a64/xa_be_a64_prog_a.aln`](../src/be/a64/xa_be_a64_prog_a.aln)
  - **Probe / Switch:** `rt_d_pal_no_sha_ni` (`ALIEN_NO_SHA_NI={unset,1}`)
  - **Domain Lean Proofs:** None yet (covered by live HW-vs-portable parity, OpenSSL differential testing, and MIR `--ct-leaf`/`--ct-rt` under `make verify-crypto`)
  - **Live Harness Check:** [`tests/crypto/sha256_hw_parity_test.aln`](../tests/crypto/sha256_hw_parity_test.aln) (`hw-auto` == `ALIEN_NO_SHA_NI=1`, 518 lengths + FIPS 180-4 KATs)
- **`crypto-sha512`** (bit-exact):
  - **Ref:** `lib/crypto.aln`, `src/air/rt/xa_air_rt_w1_data_aead.aln`
  - **Fast:** `src/xa_comp_aead_x64.aln`, `src/comp/xa_comp_aead_a64.aln`
  - **Probe / Switch:** `rt_sha512_hw_probe` (`ALIEN_NO_HW_SHA={unset,2,1}`)
  - **Domain Lean Proofs:** None yet (covered by live 3-tier parity, OpenSSL differential testing, and MIR `--ct-leaf`/`--ct-check` under `make verify-crypto`)
  - **Live Harness Check:** [`tests/crypto/sha512_hw_parity_test.aln`](../tests/crypto/sha512_hw_parity_test.aln) (`hw-auto` == `=2` BMI2 == `=1` portable, 4,101 lengths)
- **`crypto-ecc-25519-p256`** (bit-exact):
  - **Ref:** [`lib/crypto_field25519.aln`](../lib/crypto_field25519.aln), [`lib/crypto_scalar25519.aln`](../lib/crypto_scalar25519.aln), [`lib/secret_mods/crypto_p256.aln`](../lib/secret_mods/crypto_p256.aln), [`lib/secret_mods/crypto_xeddsa.aln`](../lib/secret_mods/crypto_xeddsa.aln)
  - **Fast:** `src/xa_comp_aead_x64.aln`, `src/comp/xa_comp_aead_a64.aln` (Curve25519 and lookup leaves; P-256 and P-384 arithmetic stays portable), `src/air/rt/xa_air_rt_w1_data_aead.aln`
  - **Probe / Switch:** `rt_ecc_hw_probe` (`ALIEN_NO_HW_ECC={unset,1}`)
  - **Domain Lean Proofs:** `Field25519ExtractedProof.lean`, `Scalar25519ExtractedProof.lean`, `P256ExtractedProof.lean` (via `make verify-crypto`)
  - **Live Harness Check:** [`tests/crypto/p256_fast_test.aln`](../tests/crypto/p256_fast_test.aln) (`hw-auto` == `ALIEN_NO_HW_ECC=1`, `ALL_TESTS_PASSED`); [`tests/crypto/x25519_ladder_state_test.aln`](../tests/crypto/x25519_ladder_state_test.aln) (raw words of `rt_x25519_ladder_hw` and of the portable ladder == pinned digests, 136 crafted states); [`tests/crypto/a64_simd_crypto_test.aln`](../tests/crypto/a64_simd_crypto_test.aln) (raw words of the field, Edwards and lookup leaves on AArch64 and x86-64 == portable == pinned digests)
- **`crypto-pqc-ntt-keccak`** (bit-exact):
  - **Ref:** [`lib/crypto_sha3.aln`](../lib/crypto_sha3.aln), [`lib/crypto_mlkem_ntt.aln`](../lib/crypto_mlkem_ntt.aln), [`lib/crypto_mldsa_ntt.aln`](../lib/crypto_mldsa_ntt.aln)
  - **Fast:** `src/xa_comp_aead_x64.aln`, `src/comp/xa_comp_aead_a64.aln`
  - **Probe / Switch:** `rt_pqc_hw_probe` (`ALIEN_NO_HW_PQC={unset,2,1}`)
  - **Domain Lean Proofs:** `MlKemNttExtractedProof.lean`, `MlDsaNttExtractedProof.lean` (via `make verify-crypto`)
  - **Live Harness Check:** [`tests/crypto/pqc/pqc_simd_parity_test.aln`](../tests/crypto/pqc/pqc_simd_parity_test.aln) (`hw-auto` == `=2` AVX2 == `=1` portable)

### Real-Time Audio DSP (`pillar = audio_rt`, 1 family)

- **`audio-rt-dsp`** (bit-exact 0-ULP):
  - **Ref:** [`lib/audio_rt/eval.aln`](../lib/audio_rt/eval.aln), [`lib/audio_rt/sched.aln`](../lib/audio_rt/sched.aln), [`lib/audio_rt/f32_exact.aln`](../lib/audio_rt/f32_exact.aln)
  - **Fast:** [`lib/audio_rt/emit_mods/emit_x64.aln`](../lib/audio_rt/emit_mods/emit_x64.aln), [`lib/audio_rt/emit_mods/emit_a64.aln`](../lib/audio_rt/emit_mods/emit_a64.aln), [`lib/audio_rt/emit_mods/emit_wasm.aln`](../lib/audio_rt/emit_mods/emit_wasm.aln), [`lib/audio_rt/emit_mods/emit_c11.aln`](../lib/audio_rt/emit_mods/emit_c11.aln), [`lib/audio_rt/a64_mods/a64_fp_obj.aln`](../lib/audio_rt/a64_mods/a64_fp_obj.aln)
  - **Probe / Switch:** `emit-probe-fn` in `emit_x64.aln` (live AVX2/FMA dispatch + SSE2 fallback wrapper)
  - **Domain Lean Proofs:** `AdspCertificates.lean` (via `make verify-audio-rt`)
  - **Live Harness Check:** [`tests/audio_rt/compiler/x64_oracle_test.aln`](../tests/audio_rt/compiler/x64_oracle_test.aln)
    with failure-first, CPU-flag-gated classification across stdout and stderr (checking exit code `0`,
    trailing `"0"` return code, zero `FAIL`, failing closed if an `AVX`+`AVX2`+`FMA`+`XSAVE` host reports
    `lacks AVX2/FMA`, and requiring a single line starting with exact `TIMING_W1_BIQUAD8_128FR:` carrying
    exact single-occurrence whitespace-delimited `direct_x64=<pos>ns` and `c11_avx2=<pos>ns` values)

### Mobile Media & Codecs (`pillar = media_mobile`, 2 families)

- **`media-simd-r4`** (bit-exact):
  - **Ref:** [`lib/media_mods/media_row.aln`](../lib/media_mods/media_row.aln), [`lib/media_mods/media_yuv.aln`](../lib/media_mods/media_yuv.aln), [`src/air/rt/xa_air_rt_w1_fd.aln`](../src/air/rt/xa_air_rt_w1_fd.aln)
  - **Fast:** [`src/be/x64/xa_be_x64_leaf.aln`](../src/be/x64/xa_be_x64_leaf.aln), [`src/be/a64/xa_be_a64_prog_b.aln`](../src/be/a64/xa_be_a64_prog_b.aln), [`ext/media_mobile/core/amm_core_leaf_s.als`](../ext/media_mobile/core/amm_core_leaf_s.als)
  - **Probe / Switch:** `rt_media_hw_probe` (`ALIEN_NO_HW_MEDIA={unset,3,2,1}`)
  - **Domain Lean Proofs:** [`bench/verify/media/MediaProofs.lean`](../bench/verify/media/MediaProofs.lean) (via `make verify-media`)
  - **Live Harness Check:** [`tests/media/r4_simd_test.aln`](../tests/media/r4_simd_test.aln) bit-exact across all 4 tiers (`hw-auto`, `=3`, `=2`, `=1`)
- **`media-simd-r5`** (bit-exact):
  - **Ref:** [`lib/media_mods/media_decode_core.aln`](../lib/media_mods/media_decode_core.aln), [`lib/media_mods/media_filter.aln`](../lib/media_mods/media_filter.aln), `src/air/rt/xa_air_rt_w1_fd.aln`
  - **Fast:** `src/be/x64/xa_be_x64_leaf.aln`, `src/be/a64/xa_be_a64_prog_b.aln`, `ext/media_mobile/core/amm_core_leaf_s.als`
  - **Probe / Switch:** `rt_media_hw_probe` (`ALIEN_NO_HW_MEDIA={unset,3,2,1}`)
  - **Domain Lean Proofs:** `bench/verify/media/MediaProofs.lean` (via `make verify-media`)
  - **Live Harness Check:** [`tests/media/r5_simd_test.aln`](../tests/media/r5_simd_test.aln) verifying
    per-leaf CPU-flag-pinned live dispatch across ALL 4 tiers (`hw-auto`, `ALIEN_NO_HW_MEDIA=3`, `=2`, and
    `=1`) matching `rt_media_hw_probe` (on x86-64 AVX2: `hw-auto` and `=3` report 4/4 `hw=1`, `=2` reports
    SSSE3 2/4 `hw=1` + 2/4 `hw=0`, and `=1` reports 4/4 `hw=0`; on x86-64 SSSE3-only: `hw-auto`/`=3`/`=2`
    report SSSE3 and `=1` reports portable; on AArch64 ASIMD/NEON: `hw-auto`/`=3`/`=2` report 4/4 `hw=1` and
    `=1` reports portable; on SSE2-only/non-SIMD hosts: all 4 legs must report portable `hw=0` and identical
    digests before emitting `[SKIP]`) with byte-identical `MEDIA_R5_SIMD_OK <sha256>` across all 4 tiers

### Machine Learning (`pillar = ml`, 2 families)

- **`ml-mobile-cpu-tiers`** (bit-exact 0-ULP):
  - **Ref:** [`lib/ml_mobile/ref_numerics.aln`](../lib/ml_mobile/ref_numerics.aln), [`lib/ml_mobile/ref_layout.aln`](../lib/ml_mobile/ref_layout.aln), [`lib/ml_mobile/ref_speech.aln`](../lib/ml_mobile/ref_speech.aln)
  - **Fast:** [`ext/ml_mobile/runtime/ampk_cpu_tiers_s.als`](../ext/ml_mobile/runtime/ampk_cpu_tiers_s.als),
    [`ampk_scalar_s.als`](../ext/ml_mobile/ampk_scalar_s.als),
    [Typed Alien-S NEON, DotProd and I8MM kernels](../ext/ml_mobile/neon/),
    [`ampk_wasm_fp_s.als`](../ext/ml_mobile/wasm/ampk_wasm_fp_s.als),
    [`ampk_wasm_relaxed_s.als`](../ext/ml_mobile/wasm/ampk_wasm_relaxed_s.als)
  - **Probe / Switch:** `ampk_find_tier`
  - **Domain Lean Proofs:** `make verify-ml-mobile` checks the quantization, layout, plan, vision and
    [control proofs](../bench/verify/ml_mobile/MlMobileControlProofs.lean) across 10 files (132 public
    theorems, 179 total). The [control probe](../bench/verify/ml_mobile/control_probe.aln) checks selected
    Whisper, BPE and sampler results. It does not establish equivalence of the SIMD tiers.
  - **Live Harness Check:** `tests/ml_mobile/test_w7_kernels.aln --fast <private-tmp>` (0-ULP scalar == x86-64 clang/gcc, AArch64 NEON/DotProd under `qemu-aarch64`, and Wasm SIMD128 under Node/Bun inside an isolated auto-cleaned scratch directory; preserves and prints `[SKIP]` lines if optional emulators are absent)
- **`ml-cpu-fused-quant`** (bit-exact tensors across CPU tiers + bounded quantized logit tolerance vs FP32):
  - **Ref:** [`lib/ml/ops.aln`](../lib/ml/ops.aln), [`lib/ml/autograd.aln`](../lib/ml/autograd.aln), [`lib/ml/optim.aln`](../lib/ml/optim.aln), [`lib/ml/quant.aln`](../lib/ml/quant.aln)
  - **Fast:** [`ext/ml/rt_cpu_fused_ops.h`](../ext/ml/rt_cpu_fused_ops.h), [`ext/ml/rt_qdecode.h`](../ext/ml/rt_qdecode.h), [`ext/ml/rt_qdecode_loop.h`](../ext/ml/rt_qdecode_loop.h), `ext/ml/rt_metal_ops.m`
  - **Probe / Switch:** `rt_qd_tier` (`ALIEN_ML_QGEMM_IMPL={avx512,avx2,scalar}`)
  - **Domain Lean Proofs:** [`bench/verify/ml/QuantBoundProofs.lean`](../bench/verify/ml/QuantBoundProofs.lean) (via `make verify-ml`)
  - **Live Harness Check:** Always validates daemon source-and-ISA SHA-256 freshness via
    `rt/rt-build-daemon` (rebuilding automatically whenever any `ext/ml/*.c|*.h|*.m` changes, or emitting
    `[SKIP]` if no C11 compiler is installed), then runs
    [`tests/ml/cpu/m14_qdecode_ggml_test.aln`](../tests/ml/cpu/m14_qdecode_ggml_test.aln) with an explicit
    `--rt-bin <path>` (with `ALIEN_ML_RT`, `ALIEN_ML_RT_BIN`, `ALIEN_TEST_RT_BIN`, and `ALIEN_ML_RT_LIBRARY`
    all stripped) verifying bit-identical QGEMM and decode `PAGED_ATTN` tensors across `best`,
    `ALIEN_ML_QGEMM_IMPL=avx2`, `ALIEN_ML_QGEMM_IMPL=scalar`, and `1/3/4/8` threads, bounded Q8/Q4 GGUF
    logit deltas vs FP32, and malformed-request rejection; paired with both `nm` compiled-kernel inspection
    on that exact `alien-ml-rt` binary (`rt_qd_panel_avx2`, `rt_qd_gemv2_vnni_ex`, `rt_qd_panel_scalar`,
    reporting `[SKIP]` if `nm` is absent) and a live Q8_0 QGEMM probe verifying live daemon `INFO`
    (`cpu_fused=1`, `cpu_avx512=1`), bit-identical QGEMM SHA-256 digests, and real VNNI / AVX2 / scalar
    timing separation fail-closed on SIMD hosts

### Typed Alien-S Runtime Leaves (`pillar = alien_s`, 1 family)

- **`alien-s-rt-bytes`** (bit-exact):
  - **Ref:** [`src/xa_air_rt_w1_data_hamt_a.aln`](../src/xa_air_rt_w1_data_hamt_a.aln), [`src/xa_air_rt_w1_data_pvec.aln`](../src/xa_air_rt_w1_data_pvec.aln), [`src/xa_air_rt_w1_num.aln`](../src/xa_air_rt_w1_num.aln)
  - **Fast:** `src/xa_air_rt_w1_data_hamt_a.aln`, `src/air/rt/xa_air_rt_pal.aln`
  - **Probe / Switch:** `rt_d_pal_no_avx2` (`ALIEN_NO_AVX2=1 ALIEN_NO_SSE42=1 ALIEN_NO_AVX512=1`)
  - **Domain Lean Proofs:** `ExtractedRuntimeLeaves.lean`, `RuntimeLeavesProofs.lean`, `DualBodyLeafContract.lean` (kernel-checked with byte-exact `--check` freshness by `make verify-alien-s-extract`)
  - **Live Harness Check:** [`tests/alien_s/alien_s_data_diff.aln`](../tests/alien_s/alien_s_data_diff.aln)
    plus an inline cross-target probe directly exercising `rt_w1d_eq_bytes_raw` across ALL 131 lengths
    `0..130` (via distinct-backing `(equal (list sa) (list sb))` entering `rt_w1d_eq_rec`), public
    `map-get-or` + `slice-eq`, `rt_w1d_cmp_bytes` across all `0..130` lengths + high-byte `0x80 < 0xff` (via
    `map-keys`), `rt_w1n_scan_dec_exp` across 7 individually verified `f64` strings (4 exact IEEE-754
    rational ties at `+15`, `-308`, `+0`, `+308` plus 3 near-midpoint cases), `u8-vec-find`
    (`rt_w1d_find_byte_words`), and multi-byte `string-find`, verifying byte-identical output across x86-64
    AVX2, x86-64 SSE2 (isolated `ALIEN_NO_AVX2=1`, full
    `ALIEN_NO_AVX2=1 ALIEN_NO_SSE42=1 ALIEN_NO_AVX512=1`, and isolated `ALIEN_FORCE_NO_FMA3=1`), AArch64
    under `qemu-aarch64` (NEON `rt_w1d_cmp_bytes` + portable `rt_w1d_eq_bytes_raw`/`rt_w1n_scan_dec_exp`),
    and Wasm32 `--wasm-no-simd` under `node` (portable `rt_w1d_eq_bytes_raw`, `rt_w1d_cmp_bytes`,
    `rt_w1n_scan_dec_exp`, and `rt_w1d_find_byte_words` with zero SIMD ops); additionally verifies live
    x86-64 AVX+AVX2+FMA+XSAVE capability (`avx`, `avx2`, `fma`, `xsave` matching `m4b_detect_cpu_features`)
    and live `gdb` dispatch divergence proving `auto` enters BOTH `rt_w1x_cmp_bytes_avx` and
    `rt_w1x_eq_bytes_avx_val` (`> 0` hits) while isolated `ALIEN_NO_AVX2=1` (never bundled with
    `ALIEN_NO_AVX512=1` or `ALIEN_NO_SSE42=1`) and isolated `ALIEN_FORCE_NO_FMA3=1` each record `0` hits
    (failing closed if `auto` matches forced-off on an AVX+AVX2+FMA+XSAVE host or if either isolated switch
    enters AVX2, and skipping cleanly if AVX+AVX2+FMA+XSAVE or `gdb` is absent), plus native sandboxed
    `--jit-aln --run test-u8-vec-find-sandbox-fuel` directly entering Lean-extracted `rt_w1d_find_byte_raw`
    (sandbox mode 2). AArch64 and Wasm32 legs run independently when available and record `[SKIP]` if
    `qemu-aarch64` or `node` is absent

---

## 4. What `make verify-hw-leaves` Audits vs Separate Domain Gates

`make verify-hw-leaves` executes four checks directly (compiling [`bench/verify/run_verify.aln`](../bench/verify/run_verify.aln) once per invocation into a temporary binary reused across all scans and contract audits, and running all child subprocesses from the discovered repository root so invocation from subdirectories works identically):

1. **Fail-Closed Manifest Audit (`--check-manifest`):**
   - Verifies every registered `ref-file`, `fast-file`, `switch-file`, `lean-file`, and `parity-test` exists on disk.
   - Verifies zero duplicate family IDs and verifies every registered ID has a live branch in `dispatch-family-core`.
   - Strips comments from `.aln` switch files and applies ISO C11 trigraph decoding (`??/` -> `\` etc.) and line splicing (`\` + newline) before stripping comments, char literals, and string literals from C/H switch files, requiring a whole-identifier live match for `switch-token`.
   - Scans every registered `.lean` file with BOTH an in-process single-pass `O(N)` Lean 4 lexical scanner (handling `--`, nested `/- ... -/`, char literals, zero-hash `r"..."` and hashed `r#"..."#` raw strings, guillemet identifiers `«...»`, `s!"..."`/`f!"..."`/`m!"..."`/`dbg_trace "..."` interpolations even across intervening newlines or comments, stack-based single-pass `O(N)` detection of `decide +native` and `decide (config := { ... native := true ... })`, and Unicode identifier characters, rejecting `sorry`, `sorryAx`, `admit`, `axiom`, `native_decide`, `bv_decide`, `ofReduceBool`, `ofReduceNat`, `debug.skipKernelTC`, and unclosed delimiters) AND Alien's stricter conservative canonical [`bench/verify/run_verify.aln`](../bench/verify/run_verify.aln) `--scan-lean-file`.
2. **Planted-Fault Self-Tests (`--self-test`):**
   - Verifies 57 targeted negative mutations (missing ref file, rotted switch token, Alien comment-only and C char-quote / string-only / line-spliced-comment / C11 `??/` trigraph-spliced-comment switch tokens, duplicate ID, unwired 13th registry entry, `DualBodyLeafContract.lean` `import Std` Init-only rejection and weakened `isErr` definition-pin rejection, live `sorry`/`sorryAx`/`admit`/`axiom`/`ofReduceBool`/`decide +native`/`decide (config := { native := true })`/`debug.skipKernelTC`, char-literal `'"'` bypass, zero-hash `r"\"` and hashed raw-string bypasses, guillemet `«x"»` and `«sorry»` bypasses, interpolated `s!"{...}"` / spaced / newline-separated / comment-separated / `dbg_trace "{...}"` bypasses, Unicode operator `→sorry`, unclosed string/char delimiters, audio oracle return-7 / `[SKIP]`+return-7 / `lacks AVX2/FMA` on AVX+AVX2+FMA+XSAVE host / missing-marker / zero-timing / multi-line-split / `ns_junk`-suffix / `NOT_TIMING` header prefix / `bogus_direct_x64` key prefix / duplicate contradictory keys, Media R5 full-SIMD vs SSSE3/SSE2-only / missing-`=2`-middle-tier / non-portable `none`-mode checks, and Alien-S AVX2-without-FMA / AVX2+FMA-without-XSAVE / isolated `ALIEN_NO_AVX2=1` invariant / identical `auto==off` `(0,0)` / partial `(99,0)` and `(0,270)` hits / `ALIEN_NO_AVX2=1` leak / `ALIEN_FORCE_NO_FMA3=1` leak / unexpected AVX2-without-FMA / live mutated-binary ignoring `ALIEN_NO_AVX2=1` checks) fail closed with their expected failure classifications.
   - Verifies 16 positive and skip-classification controls: 6 in-process Lean lexer controls covering valid Lean 4.36.0 syntax (`--`/`/-` comments, strings, raw strings, char literals, Unicode `sorry₁` + `!"{"`, and checked indexing `a[0]'(by omega)` -- noting that canonical `--scan-lean-file` enforces a stricter conservative subset on repo proof files), 7 runtime controls (`DualBodyLeafContract.lean` clean audit, Audio RT SSE2-host skip, Audio RT stderr tool skip, Audio RT pass record, Media R5 full 4-leaf `hw=1`, Media R5 SSSE3 2-leaf `hw=1` + 2-leaf `hw=0`, and Media R5 full 4-tier AVX2 progression), plus 3 Alien-S dispatch controls (AVX2-without-FMA host cleanly maps to `skip`; AVX+AVX2+FMA+XSAVE host with live `(99,270)` vs `(0,0)` divergence maps to `pass`; live clean compiled binary passes the isolated `ALIEN_NO_AVX2=1` dispatch check).
3. **Sanitized-Env Multi-Tier A/B Parity:**
   - Clears all 26 Alien hardware opt-out and runtime-override environment variables via `/usr/bin/env -u ...` (including `ALIEN_FORCE_NO_FMA3`, `ALIEN_FORCE_NO_F16C`, `ALIEN_A64_CRC32`, `ALIEN_ML_RT`, `ALIEN_ML_RT_BIN`, `ALIEN_TEST_RT_BIN`, `ALIEN_ML_RT_LIBRARY`, and `ALIEN_ML_THREADS`) before applying each tier's overrides, then runs all 12 registered families:
     - **Live HW execution telemetry + host CPU-flag checks (5 families):** `crypto-aead-gcm-siv` (live
       HW/portable MB/s throughput ratio + CPU flags), `media-simd-r5` (all-4-tier per-leaf live
       `hw=1`/`hw=0` markers + CPU flags), `audio-rt-dsp` (CPU-flag-gated single-line exact-header/exact-key
       positive `TIMING_W1_BIQUAD8_128FR` ns telemetry), `ml-cpu-fused-quant` (source-hash-validated
       `rt-build-daemon`, explicit `--rt-bin`, `nm` symbols, live daemon `INFO`, and live Q8_0 QGEMM
       VNNI/AVX2/scalar timing separation), and `alien-s-rt-bytes` (host AVX+AVX2+FMA+XSAVE capability
       check + live `gdb` dispatch divergence verifying `auto` enters BOTH `rt_w1x_cmp_bytes_avx` and
       `rt_w1x_eq_bytes_avx_val` while isolated `ALIEN_NO_AVX2=1` and isolated `ALIEN_FORCE_NO_FMA3=1`
       record `0` entries).
     - **Host CPU-flag-gated live A/B parity (7 families):** `crypto-cbc-stream`, `crypto-sha256`, `crypto-sha512`, `crypto-ecc-25519-p256`, `crypto-pqc-ntt-keccak`, `media-simd-r4`, and `ml-mobile-cpu-tiers` (checking host `/proc/cpuinfo` ISA flags + live `hw-auto` vs opt-out / cross-target output parity, recording `[SKIP]` rather than false `[PASS]` when required host ISA flags or cross-target runners are absent).
4. **Standalone Lean 4 Contract Kernel Check (`--with-lean`):**
   - Resolves the Lean 4 binary once via `sh/find-lean`, reports its exact live `--version`, and runs the compiled `run_verify` binary with `--verify-acr-file bench/verify/alien_s/DualBodyLeafContract.lean --lean <lean-bin>` (enforcing the strict Init-only import allowlist, 9/9 frozen core definition SHA-256 pins, 20/20 frozen theorem statement SHA-256 pins, `0 sorry`, and standard axioms only).

Separate per-domain Make targets (`make verify-crypto`, `make verify-audio-rt`, `make verify-media`, `make verify-ml-mobile`, `make verify-ml`, `make verify-alien-s-extract`) run full domain Lean compilation, MIR CT-taint audits, OpenSSL/QEMU sweeps, and byte-exact extraction freshness checks.

---

## 5. Checklist for Adding a New Hardware Leaf

1. Implement the pure portable reference body (`refBody`) first so every target (`x86-64`, `aarch64`, `wasm32`) works out of the box.
2. Add the capability probe and opt-out switch so forcing the switch cleanly executes the portable reference body.
3. Add domain Lean 4.36.0 proofs (instantiating `DualBodyLeafContract.lean` where applicable), compiled with `-DwarningAsError=true` and `0 sorry` / `0 custom axioms`, and wire them into the domain's `make verify-*` target.
4. Add a live A/B parity test verifying both valid outputs and malformed-input rejection parity across hardware and fallback tiers (with positive dispatch telemetry where possible).
5. Register the new `LeafFamily` in [`tools/scripts/verify_hw_leaves.aln`](../tools/scripts/verify_hw_leaves.aln), add its live runner branch in `dispatch-family-core`, and verify `make verify-hw-leaves` passes cleanly.
