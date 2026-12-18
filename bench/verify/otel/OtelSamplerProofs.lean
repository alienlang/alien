/-
  bench/verify/otel/OtelSamplerProofs.lean
  Dependency-free Lean 4.37.1 (Init-only, zero Mathlib, 0 sorry, 0 sorryAx) mechanized proofs
  for `lib/otel/sampler.aln` (ALIEN-OTEL-DESIGN.md Section 6.2):
    - Public `(mode_bits_u32, ratio_ppm_u32)` input validation (reserved bits 13..31, bounds, enums)
    - Exact overflow-free split-limb 50-bit `TraceIdRatioBased` threshold proof against
      `floor(ppm * 2^50 / 1000000)` and 61-bit fixnum intermediate headroom
    - Single-word 64-bit `rt_otel_sampler_word` bit-packing injectivity & split `(hi32, lo32)` exactness
    - Boundary exactness (`0`, `1`, `500000`, `999999`, `1000000`) & ratio monotonicity
    - 5-arm `ParentBased` exactness & non-sampled W3C trace-flag bits `1..7` preservation
    - Bounded `TailPolicy` & `TailBuffer` preservation of all 4 caps (`4096`, `256`, `65536`, `33554432`)
-/

namespace Alien.Otel.SamplerProofs

/-! ## 1. Constants & Public Configuration Validation -/

def SAMPLE_DROP : Nat := 0
def SAMPLE_RECORD_ONLY : Nat := 1
def SAMPLE_RECORD_AND_SAMPLE : Nat := 2

def RATIO_PPM_MAX : Nat := 1000000
def POW2_20 : Nat := 1048576
def POW2_30 : Nat := 1073741824
def POW2_32 : Nat := 4294967296
def POW2_50 : Nat := 1125899906842624
def POW2_51 : Nat := 2251799813685248
def FIXNUM_MAX : Nat := 1152921504606846975

def validateSamplerCfg (modeBits ratioPpm : Nat) : Bool :=
  (modeBits ≤ 8191) &&
  (ratioPpm ≤ RATIO_PPM_MAX) &&
  ((modeBits % 8) ≤ 4) &&
  (((modeBits / 32) % 4) ≤ 2) &&
  (((modeBits / 128) % 4) ≤ 2) &&
  (((modeBits / 512) % 4) ≤ 2) &&
  (((modeBits / 2048) % 4) ≤ 2)

theorem validateSamplerCfg_rejects_reserved_bits (mb ppm : Nat) (h : mb ≥ 8192) :
    validateSamplerCfg mb ppm = false := by
  unfold validateSamplerCfg
  have h1 : decide (mb ≤ 8191) = false := by simp; omega
  simp [h1]

theorem validateSamplerCfg_rejects_ppm_gt_max (mb ppm : Nat) (h : ppm > RATIO_PPM_MAX) :
    validateSamplerCfg mb ppm = false := by
  unfold validateSamplerCfg RATIO_PPM_MAX at *
  have h1 : decide (ppm ≤ 1000000) = false := by simp; omega
  simp [h1]

theorem validateSamplerCfg_rejects_bad_kind (mb ppm : Nat) (h : mb % 8 ≥ 5) :
    validateSamplerCfg mb ppm = false := by
  unfold validateSamplerCfg
  have h1 : decide (mb % 8 ≤ 4) = false := by simp; omega
  simp [h1]

theorem validateSamplerCfg_rejects_bad_arm0 (mb ppm : Nat) (h : (mb / 32) % 4 = 3) :
    validateSamplerCfg mb ppm = false := by
  unfold validateSamplerCfg
  simp [h]

/-! ## 2. Exact Overflow-Free Split-Limb 50-Bit `TraceIdRatioBased` Threshold -/

def ratioThresholdU50 (ppm : Nat) : Nat :=
  let hi := ppm * POW2_30
  let qHi := hi / RATIO_PPM_MAX
  let rHi := hi % RATIO_PPM_MAX
  qHi * POW2_20 + (rHi * POW2_20) / RATIO_PPM_MAX

/-- Exact algebraic equivalence: split-limb `ratioThresholdU50 ppm = floor(ppm * 2^50 / 1000000)` for ALL `ppm`. -/
theorem ratioThresholdU50_exact (ppm : Nat) :
    ratioThresholdU50 ppm = (ppm * POW2_50) / RATIO_PPM_MAX := by
  dsimp only [ratioThresholdU50, POW2_50, POW2_30, POW2_20, RATIO_PPM_MAX]
  have hpos : (0 : Nat) < 1000000 := by decide
  have hdiv : ppm * 1073741824 = 1000000 * (ppm * 1073741824 / 1000000) + (ppm * 1073741824) % 1000000 :=
    (Nat.div_add_mod (ppm * 1073741824) 1000000).symm
  have hmul : ppm * 1125899906842624 = (ppm * 1073741824) * 1048576 := by
    rw [Nat.mul_assoc]
  rw [hmul]
  conv => rhs; rw [hdiv, Nat.add_mul, Nat.mul_assoc]
  rw [Nat.mul_add_div hpos]

/-- Overflow-freedom: for `ppm <= 1000000`, every split-limb intermediate fits strictly inside 61-bit fixnum `i64`. -/
theorem ratioThresholdU50_overflow_free (ppm : Nat) (h : ppm ≤ RATIO_PPM_MAX) :
    ppm * POW2_30 ≤ FIXNUM_MAX ∧
    ((ppm * POW2_30) % RATIO_PPM_MAX) * POW2_20 ≤ FIXNUM_MAX ∧
    ratioThresholdU50 ppm ≤ POW2_50 := by
  rw [ratioThresholdU50_exact]
  unfold POW2_30 POW2_20 POW2_50 RATIO_PPM_MAX FIXNUM_MAX at *
  have hmod : (ppm * 1073741824) % 1000000 < 1000000 := Nat.mod_lt _ (by decide)
  refine ⟨by omega, by omega, ?_⟩
  have h1 : ppm * 1125899906842624 ≤ 1000000 * 1125899906842624 := Nat.mul_le_mul_right _ h
  have h2 : (ppm * 1125899906842624) / 1000000 ≤ (1000000 * 1125899906842624) / 1000000 :=
    Nat.div_le_div_right h1
  simpa using h2

/-- Boundary exactness at all 5 pinned endpoints: 0, 1, 500000, 999999, 1000000. -/
theorem ratioThresholdU50_endpoints :
    ratioThresholdU50 0 = 0 ∧
    ratioThresholdU50 1 = 1125899906 ∧
    ratioThresholdU50 500000 = 562949953421312 ∧
    ratioThresholdU50 999999 = 1125898780942717 ∧
    ratioThresholdU50 1000000 = POW2_50 := by
  exact ⟨rfl, rfl, rfl, rfl, rfl⟩

/-- Monotonicity of `ratioThresholdU50`. -/
theorem ratioThresholdU50_mono (p1 p2 : Nat) (h : p1 ≤ p2) :
    ratioThresholdU50 p1 ≤ ratioThresholdU50 p2 := by
  rw [ratioThresholdU50_exact, ratioThresholdU50_exact]
  exact Nat.div_le_div_right (Nat.mul_le_mul_right POW2_50 h)

def evalRatio (thr lo50 : Nat) : Nat :=
  if lo50 < thr then SAMPLE_RECORD_AND_SAMPLE else SAMPLE_DROP

theorem evalRatio_zero_always_drops (lo50 : Nat) :
    evalRatio (ratioThresholdU50 0) lo50 = SAMPLE_DROP := by
  simp [evalRatio, ratioThresholdU50_endpoints.1]

theorem evalRatio_max_always_samples (lo50 : Nat) (h : lo50 < POW2_50) :
    evalRatio (ratioThresholdU50 RATIO_PPM_MAX) lo50 = SAMPLE_RECORD_AND_SAMPLE := by
  simp [evalRatio, RATIO_PPM_MAX, ratioThresholdU50_endpoints.2.2.2.2, h]

theorem evalRatio_mono (p1 p2 lo50 : Nat) (h : p1 ≤ p2)
    (hs : evalRatio (ratioThresholdU50 p1) lo50 = SAMPLE_RECORD_AND_SAMPLE) :
    evalRatio (ratioThresholdU50 p2) lo50 = SAMPLE_RECORD_AND_SAMPLE := by
  have hm := ratioThresholdU50_mono p1 p2 h
  unfold evalRatio SAMPLE_RECORD_AND_SAMPLE SAMPLE_DROP at *
  split at hs
  · split
    · rfl
    · omega
  · cases hs

/-! ## 3. Single-Word 64-Bit `rt_otel_sampler_word` Packing Injectivity -/

def packSamplerWord64 (modeBits thr : Nat) : Nat :=
  modeBits * POW2_51 + thr

def unpackModeBits64 (w : Nat) : Nat :=
  w / POW2_51

def unpackThreshold64 (w : Nat) : Nat :=
  w % POW2_51

def packSamplerSplit (modeBits thr : Nat) : Nat × Nat :=
  let lo32 := thr % POW2_32
  let thrHi19 := thr / POW2_32
  let hi32 := modeBits * 524288 + thrHi19
  (hi32, lo32)

theorem packSamplerWord64_roundtrip (mb thr : Nat) (hthr : thr < POW2_51) :
    unpackModeBits64 (packSamplerWord64 mb thr) = mb ∧
    unpackThreshold64 (packSamplerWord64 mb thr) = thr := by
  unfold packSamplerWord64 unpackModeBits64 unpackThreshold64
  have hpos : (0 : Nat) < POW2_51 := by unfold POW2_51; omega
  constructor
  · rw [Nat.mul_comm, Nat.mul_add_div hpos, Nat.div_eq_of_lt hthr, Nat.add_zero]
  · rw [Nat.mul_comm, Nat.mul_add_mod, Nat.mod_eq_of_lt hthr]

theorem packSamplerWord64_injective (mb1 thr1 mb2 thr2 : Nat)
    (ht1 : thr1 < POW2_51) (ht2 : thr2 < POW2_51)
    (heq : packSamplerWord64 mb1 thr1 = packSamplerWord64 mb2 thr2) :
    mb1 = mb2 ∧ thr1 = thr2 := by
  have h1 := packSamplerWord64_roundtrip mb1 thr1 ht1
  have h2 := packSamplerWord64_roundtrip mb2 thr2 ht2
  rw [heq] at h1
  exact ⟨h1.1.symm.trans h2.1, h1.2.symm.trans h2.2⟩

/-- Split `(hi32, lo32)` representation matches the single-word 64-bit layout bit-for-bit. -/
theorem packSamplerSplit_eq_word64 (mb thr : Nat) :
    let sp := packSamplerSplit mb thr
    sp.1 * POW2_32 + sp.2 = packSamplerWord64 mb thr := by
  dsimp only [packSamplerSplit, packSamplerWord64, POW2_32, POW2_51]
  have hdm : thr = 4294967296 * (thr / 4294967296) + thr % 4294967296 :=
    (Nat.div_add_mod thr 4294967296).symm
  have h51 : mb * 2251799813685248 = mb * 524288 * 4294967296 := by
    rw [Nat.mul_assoc]
  rw [Nat.add_mul, Nat.add_assoc, Nat.mul_comm (thr / 4294967296) 4294967296, ← hdm, h51]

theorem packSamplerWord_fits_u64 (mb ppm : Nat) (hmb : mb ≤ 8191) (hppm : ppm ≤ RATIO_PPM_MAX) :
    packSamplerWord64 mb (ratioThresholdU50 ppm) < 18446744073709551616 := by
  have ht := (ratioThresholdU50_overflow_free ppm hppm).2.2
  unfold packSamplerWord64 POW2_51 POW2_50 at *
  omega

/-! ## 4. 5-Arm `ParentBased` & Trace-Flag Bits `1..7` Preservation -/

def applyFlags (decision parentFlags : Nat) : Nat :=
  let upper := (parentFlags / 2) * 2
  if decision == SAMPLE_RECORD_AND_SAMPLE then upper + 1 else upper

/-- Non-sampled W3C trace-flag bits `1..7` are preserved identically under every sampler decision. -/
theorem applyFlags_preserves_upper_bits (dec pf : Nat) :
    (applyFlags dec pf) / 2 = pf / 2 := by
  dsimp only [applyFlags]
  split <;> omega

/-- Bit 0 (sampled) is `1` iff `decision = RECORD_AND_SAMPLE`. -/
theorem applyFlags_sampled_bit (dec pf : Nat) :
    (applyFlags dec pf) % 2 = (if dec = SAMPLE_RECORD_AND_SAMPLE then 1 else 0) := by
  dsimp only [applyFlags, SAMPLE_RECORD_AND_SAMPLE]
  by_cases h : dec = 2 <;> simp [h] <;> omega

def evalPbRoot (pbRoot thr lo50 : Nat) : Nat :=
  match pbRoot with
  | 0 => SAMPLE_DROP
  | 1 => SAMPLE_RECORD_AND_SAMPLE
  | 2 => evalRatio thr lo50
  | _ => SAMPLE_RECORD_ONLY

def evalParentBased (mb thr : Nat) (hasParent parentRemote : Bool) (parentFlags lo50 : Nat) : Nat :=
  if !hasParent then
    evalPbRoot ((mb / 8) % 4) thr lo50
  else
    let ps := parentFlags % 2 == 1
    if parentRemote && ps then (mb / 32) % 4
    else if parentRemote then (mb / 128) % 4
    else if ps then (mb / 512) % 4
    else (mb / 2048) % 4

theorem evalParentBased_all_five_arms (mb thr lo50 : Nat) (pf : Nat) :
    evalParentBased mb thr false false pf lo50 = evalPbRoot ((mb / 8) % 4) thr lo50 ∧
    (pf % 2 = 1 → evalParentBased mb thr true true pf lo50 = (mb / 32) % 4) ∧
    (pf % 2 = 0 → evalParentBased mb thr true true pf lo50 = (mb / 128) % 4) ∧
    (pf % 2 = 1 → evalParentBased mb thr true false pf lo50 = (mb / 512) % 4) ∧
    (pf % 2 = 0 → evalParentBased mb thr true false pf lo50 = (mb / 2048) % 4) := by
  refine ⟨by simp [evalParentBased], ?_, ?_, ?_, ?_⟩
  · intro h; simp [evalParentBased, h]
  · intro h; simp [evalParentBased, h]
  · intro h; simp [evalParentBased, h]
  · intro h; simp [evalParentBased, h]

/-! ## 5. Bounded `TailPolicy` & `TailBuffer` Cap Preservation -/

def TAIL_MAX_TRACES : Nat := 4096
def TAIL_MAX_SPANS : Nat := 256
def TAIL_MAX_TRACE_BYTES : Nat := 65536
def TAIL_MAX_TOTAL_BYTES : Nat := 33554432

structure TailPolicy where
  maxTraces : Nat
  maxSpans : Nat
  maxTraceBytes : Nat
  maxTotalBytes : Nat

def TailPolicy.Valid (p : TailPolicy) : Prop :=
  1 ≤ p.maxTraces ∧ p.maxTraces ≤ TAIL_MAX_TRACES ∧
  1 ≤ p.maxSpans ∧ p.maxSpans ≤ TAIL_MAX_SPANS ∧
  1 ≤ p.maxTraceBytes ∧ p.maxTraceBytes ≤ TAIL_MAX_TRACE_BYTES ∧
  1 ≤ p.maxTotalBytes ∧ p.maxTotalBytes ≤ TAIL_MAX_TOTAL_BYTES

structure TailEntry where
  spans : Nat
  bytes : Nat

structure TailBuf where
  pol : TailPolicy
  entries : List (Nat × TailEntry)
  totalBytes : Nat

def sumEntryBytes : List (Nat × TailEntry) → Nat
  | [] => 0
  | (_, e) :: rest => e.bytes + sumEntryBytes rest

def TailBuf.Inv (b : TailBuf) : Prop :=
  b.pol.Valid ∧
  b.entries.length ≤ b.pol.maxTraces ∧
  b.totalBytes = sumEntryBytes b.entries ∧
  b.totalBytes ≤ b.pol.maxTotalBytes ∧
  (∀ kv ∈ b.entries, kv.2.spans ≤ b.pol.maxSpans ∧ kv.2.bytes ≤ b.pol.maxTraceBytes)

def tailBufEmpty (pol : TailPolicy) : TailBuf :=
  ⟨pol, [], 0⟩

theorem tailBufEmpty_inv (pol : TailPolicy) (hv : pol.Valid) :
    (tailBufEmpty pol).Inv := by
  refine ⟨hv, by simp [tailBufEmpty], rfl, by simp [tailBufEmpty], ?_⟩
  intro kv hmem; simp [tailBufEmpty] at hmem

def tailAdmitNew (b : TailBuf) (tid spanBytes : Nat) : TailBuf :=
  if b.entries.length ≥ b.pol.maxTraces ∨
     spanBytes > b.pol.maxTraceBytes ∨
     b.totalBytes + spanBytes > b.pol.maxTotalBytes
  then b
  else ⟨b.pol, (tid, ⟨1, spanBytes⟩) :: b.entries, b.totalBytes + spanBytes⟩

theorem tailAdmitNew_preserves_inv (b : TailBuf) (tid spanBytes : Nat) (hinv : b.Inv) :
    (tailAdmitNew b tid spanBytes).Inv := by
  obtain ⟨hv, hlen, hsum, htot, hent⟩ := hinv
  unfold tailAdmitNew
  split
  · exact ⟨hv, hlen, hsum, htot, hent⟩
  · rename_i hok
    have h1 : b.entries.length < b.pol.maxTraces := by omega
    have h2 : spanBytes ≤ b.pol.maxTraceBytes := by omega
    have h3 : b.totalBytes + spanBytes ≤ b.pol.maxTotalBytes := by omega
    refine ⟨hv, by simp; omega, by simp [sumEntryBytes, hsum]; omega, h3, ?_⟩
    intro kv hmem
    simp only [List.mem_cons] at hmem
    rcases hmem with rfl | hrest
    · exact ⟨hv.2.2.1, h2⟩
    · exact hent kv hrest

def tailEvictHead (b : TailBuf) : TailBuf :=
  match b.entries with
  | [] => b
  | (_, e) :: rest => ⟨b.pol, rest, b.totalBytes - e.bytes⟩

theorem tailEvictHead_preserves_inv (b : TailBuf) (hinv : b.Inv) :
    (tailEvictHead b).Inv := by
  cases b with
  | mk pol entries totalBytes =>
    cases entries with
    | nil => exact hinv
    | cons kv rest =>
      simp only [TailBuf.Inv] at hinv
      obtain ⟨hv, hlen, hsum, htot, hent⟩ := hinv
      simp only [tailEvictHead, TailBuf.Inv]
      simp only [List.length_cons] at hlen
      simp only [sumEntryBytes] at hsum
      refine ⟨hv, by omega, by omega, by omega, ?_⟩
      intro x hx
      exact hent x (List.mem_cons_of_mem kv hx)

/-- Every invariant-respecting `TailBuf` obeys all 4 global Section 6.2 hard caps unconditionally. -/
theorem tailBuf_global_caps (b : TailBuf) (hinv : b.Inv) :
    b.entries.length ≤ TAIL_MAX_TRACES ∧
    b.totalBytes ≤ TAIL_MAX_TOTAL_BYTES ∧
    (∀ kv ∈ b.entries, kv.2.spans ≤ TAIL_MAX_SPANS ∧ kv.2.bytes ≤ TAIL_MAX_TRACE_BYTES) := by
  obtain ⟨⟨_ht1, ht2, _hs1, hs2, _hb1, hb2, _hm1, hm2⟩, hlen, _hsum, htot, hent⟩ := hinv
  refine ⟨Nat.le_trans hlen ht2, Nat.le_trans htot hm2, ?_⟩
  intro kv hmem
  have hk := hent kv hmem
  exact ⟨Nat.le_trans hk.1 hs2, Nat.le_trans hk.2 hb2⟩

end Alien.Otel.SamplerProofs
