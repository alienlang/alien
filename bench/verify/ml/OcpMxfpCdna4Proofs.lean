-- @alien-proof: extracted
-- @alien-extraction-check: bench/verify/ml/check-ocp-mxfp-cdna4-extraction.aln
/- Tier A proofs for the live scalar contracts in
   `lib/ml/ocp_mxfp_cdna4_contracts.aln`, mechanically extracted with
   `alien-lean --typed --import-prelude` into `OcpMxfpCdna4Extracted`.

   The extracted decisions are called by shipped code, not copied from it.
   `lib/ml/ocp_mxfp.aln` asks them which UE8M0 scale is NaN, where a finite
   exponent clamps, which E2M1 and E2M3 codes decode, how nibbles pack and
   unpack, how K aligns to 128, how many CTAs one user run takes, and which
   KV lengths the tail mask accepts. `lib/ml/cdna4_plan.aln` asks them for
   the LDS geometry of each arch, the row skew, the capacity-checked tile
   size, the bank of every fragment its conflict counter visits, the HIP
   priority checks, and the MFMA tile and K-iteration counts.

   Limits: these are host decisions over the bounded domains each theorem
   states, which cover what the callers validate before asking. The proofs
   don't cover GPU execution, PTX or HIP driver behavior, whether the
   documented bank model matches a particular ds_read lane grouping, or the
   floating-point element values the codec computes around these scalars.
-/
import Init
import AlienPrelude
import AlienTypedPrelude
import AlienSimp
import OcpMxfpCdna4Extracted

namespace OcpMxfpCdna4Proofs

open AlienPrelude AlienTypedPrelude AlienSimp OcpMxfpCdna4Extracted

abbrev ueNanP := AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_ue8m0_nan_p
abbrev ueClamp := AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_ue8m0_clamp
abbrev e2m1P := AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_e2m1_code_ok_p
abbrev e2m3P := AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_e2m3_code_ok_p
abbrev packPair := AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_pack_pair_byte
abbrev unpackLo := AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_unpack_lo
abbrev unpackHi := AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_unpack_hi
abbrev alignK := AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_cdna4_align_k128
abbrev ctaCount := AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_xattn_cta_count
abbrev kvP := AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_xattn_kv_ok_p
abbrev ldsBanks := AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_lds_banks
abbrev ldsPhase := AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_lds_phase_rows
abbrev ldsCap := AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_lds_cap_bytes
abbrev ldsStride := AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_lds_stride_elems
abbrev ldsBytes := AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_lds_tile_bytes
abbrev bankIndex := AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_lds_bank_index
abbrev i32P := AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_hip_i32_ok_p
abbrev prioP := AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_hip_prio_ok_p
abbrev mfmaTiles := AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_mfma_tiles
abbrev mfmaK := AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_mfma_k_iters

/-! ## Fixnum support -/

/-- The domains below sit far inside the 61-bit fixnum range. -/
private theorem fix_of_bounds {n : Int} (h0 : -10000000000000000 <= n) (h1 : n <= 10000000000000000) :
    alienInFix61 n := by unfold alienInFix61 aFxHalf; omega

/-- Embedding a fixnum integer doesn't change it. -/
private theorem i64_toInt {n : Int} (h : alienInFix61 n) : (Int64.ofInt n).toInt = n :=
  alien_i64_ofInt_toInt (by unfold alienInFix61 aFxHalf at h; omega)
    (by unfold alienInFix61 aFxHalf at h; omega)

/-- The embedded value is still a fixnum. -/
private theorem i64_fix {n : Int} (h : alienInFix61 n) : alienInFix61I64 (Int64.ofInt n) := by
  simp only [alienInFix61I64, i64_toInt h]; exact h

/-- Fixnum multiplication is exact when the product doesn't wrap. -/
private theorem fx_mul {a b : Int64} (ha : alienInFix61I64 a) (hb : alienInFix61I64 b)
    (h : alienInFix61 (a.toInt * b.toInt)) : (aFx61Mul a b).toInt = a.toInt * b.toInt := by
  simp only [aFx61Mul, aFx61OfInt_toInt, aFxMulInt, alien_fxWrap_of_bounds ha,
    alien_fxWrap_of_bounds hb, alien_fxWrap_of_bounds h]

/-- Fixnum division is exact floor division when the quotient doesn't wrap. -/
private theorem fx_div {a b : Int64} (h : alienInFix61 (Int.fdiv a.toInt b.toInt)) :
    (aFx61Div a b).toInt = Int.fdiv a.toInt b.toInt := by
  simp only [aFx61Div, aFx61OfInt_toInt, alien_fxWrap_of_bounds h]

/-- Fixnum remainder is exact when it doesn't wrap. -/
private theorem fx_mod {a b : Int64} (h : alienInFix61 (Int.fmod a.toInt b.toInt)) :
    (aFx61Mod a b).toInt = Int.fmod a.toInt b.toInt := by
  simp only [aFx61Mod, aFx61OfInt_toInt, alien_fxWrap_of_bounds h]

/-- Floor and Euclidean division agree for a positive divisor. -/
private theorem fdiv_pos {a b : Int} (h : 0 < b) : Int.fdiv a b = a / b := by
  rw [Int.fdiv_eq_ediv]; simp [show 0 <= b by omega]

/-- Embedded fixnum addition, as an embedded integer. -/
private theorem fx_add_i64 {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b)
    (h : alienInFix61 (a + b)) :
    aFx61Add (Int64.ofInt a) (Int64.ofInt b) = Int64.ofInt (a + b) := by
  apply Int64.toInt_inj.mp
  have := aFx61Add_no_wrap (Int64.ofInt a) (Int64.ofInt b) (i64_fix ha) (i64_fix hb)
    (by simpa [i64_toInt ha, i64_toInt hb] using h)
  rw [i64_toInt h]
  simpa [i64_toInt ha, i64_toInt hb] using this

/-- Embedded fixnum subtraction. -/
private theorem fx_sub_i64 {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b)
    (h : alienInFix61 (a - b)) :
    aFx61Sub (Int64.ofInt a) (Int64.ofInt b) = Int64.ofInt (a - b) := by
  apply Int64.toInt_inj.mp
  have := aFx61Sub_no_wrap (Int64.ofInt a) (Int64.ofInt b) (i64_fix ha) (i64_fix hb)
    (by simpa [i64_toInt ha, i64_toInt hb] using h)
  rw [i64_toInt h]
  simpa [i64_toInt ha, i64_toInt hb] using this

/-- Embedded fixnum multiplication. -/
private theorem fx_mul_i64 {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b)
    (h : alienInFix61 (a * b)) :
    aFx61Mul (Int64.ofInt a) (Int64.ofInt b) = Int64.ofInt (a * b) := by
  apply Int64.toInt_inj.mp
  have := fx_mul (i64_fix ha) (i64_fix hb) (by simpa [i64_toInt ha, i64_toInt hb] using h)
  rw [i64_toInt h]
  simpa [i64_toInt ha, i64_toInt hb] using this

/-- Embedded fixnum division by a positive divisor. -/
private theorem fx_div_i64 {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b)
    (h0 : 0 < b) (h : alienInFix61 (a / b)) :
    aFx61Div (Int64.ofInt a) (Int64.ofInt b) = Int64.ofInt (a / b) := by
  apply Int64.toInt_inj.mp
  have := fx_div (a := Int64.ofInt a) (b := Int64.ofInt b)
    (by simpa [i64_toInt ha, i64_toInt hb, fdiv_pos h0] using h)
  rw [i64_toInt h]
  simpa [i64_toInt ha, i64_toInt hb, fdiv_pos h0] using this

/-- Embedded fixnum remainder by a positive divisor. -/
private theorem fx_mod_i64 {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b)
    (h0 : 0 < b) (h : alienInFix61 (a % b)) :
    aFx61Mod (Int64.ofInt a) (Int64.ofInt b) = Int64.ofInt (a % b) := by
  apply Int64.toInt_inj.mp
  have hmod : Int.fmod a b = a % b := by
    rw [Int.fmod_eq_emod]; simp [show 0 <= b by omega]
  have := fx_mod (a := Int64.ofInt a) (b := Int64.ofInt b)
    (by simpa [i64_toInt ha, i64_toInt hb, hmod] using h)
  rw [i64_toInt h]
  simpa [i64_toInt ha, i64_toInt hb, hmod] using this


/-- A dimension inside the signed 32-bit range the planners admit. -/
def Size (n : Int) : Prop := 0 <= n /\ n <= 2147483647

/-- Ceiling division by a positive width: at least one tile, the tiles cover
    the length, and one fewer wouldn't. -/
private theorem ceil_spec {a b : Int} (ha : 0 < a) (hb : 0 < b) :
    1 <= a / b + (if a % b = 0 then 0 else 1) /\
    (a / b + (if a % b = 0 then 0 else 1) - 1) * b < a /\
    a <= (a / b + (if a % b = 0 then 0 else 1)) * b := by
  have h1 := Int.ediv_mul_add_emod a b
  have h3 : 0 <= a % b := Int.emod_nonneg _ (by omega)
  have h4 : a % b < b := Int.emod_lt_of_pos _ hb
  have hq : 0 <= a / b := Int.ediv_nonneg (by omega) (by omega)
  have e1 : (a / b + 1) * b = a / b * b + b := by rw [Int.add_mul, Int.one_mul]
  have e2 : (a / b - 1) * b = a / b * b - b := by rw [Int.sub_mul, Int.one_mul]
  have e3 : (a / b + 0 - 1) * b = a / b * b - b := by
    rw [show a / b + 0 - 1 = a / b - 1 by omega, Int.sub_mul, Int.one_mul]
  have e4 : (a / b + 1 - 1) * b = a / b * b := by rw [show a / b + 1 - 1 = a / b by omega]
  have e5 : (a / b + 0) * b = a / b * b := by rw [show a / b + 0 = a / b by omega]
  have hqp : a % b = 0 -> 0 < a / b := by
    intro hm
    by_cases hq0 : a / b = 0
    { rw [hq0, hm] at h1; simp at h1; omega }
    { omega }
  by_cases hm : a % b = 0 <;> simp only [hm, ite_true, ite_false] <;> omega
/-! ## 1. The UE8M0 scale and the E2M1/E2M3 element codes -/

/-- 255 is exactly the NaN scale, over every fixnum. -/
theorem ue8m0_nan_iff {e : Int} (he : alienInFix61 e) :
    ueNanP (Int64.ofInt e) = true <-> e = 255 := by
  simp [ueNanP, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_ue8m0_nan_p, aFx61Eq,
    i64_toInt he]

/-- The clamp over every fixnum, in the encoder's own terms. -/
theorem ue8m0_clamp_eq {e : Int} (he : alienInFix61 e) :
    (ueClamp (Int64.ofInt e)).toInt = if e < 0 then 0 else if 254 < e then 254 else e := by
  simp only [ueClamp, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_ue8m0_clamp, aFx61Lt,
    aFx61Gt, i64_toInt he]
  by_cases h1 : e < 0 <;> by_cases h2 : 254 < e <;> simp [h1, h2, i64_toInt he]

/-- A finite block's scale can't be the NaN sentinel or run negative. -/
theorem ue8m0_clamp_range {e : Int} (he : alienInFix61 e) :
    0 <= (ueClamp (Int64.ofInt e)).toInt /\ (ueClamp (Int64.ofInt e)).toInt <= 254 := by
  rw [ue8m0_clamp_eq he]
  by_cases h1 : e < 0 <;> by_cases h2 : 254 < e <;> simp only [h1, h2, ite_true, ite_false] <;>
    omega

/-- Exponents already in range come through untouched, so the clamp only
    moves the extremes. -/
theorem ue8m0_clamp_identity {e : Int} (he : alienInFix61 e) (h0 : 0 <= e) (h1 : e <= 254) :
    (ueClamp (Int64.ofInt e)).toInt = e := by
  rw [ue8m0_clamp_eq he]
  simp [show Not (e < 0) by omega, show Not (254 < e) by omega]

/-- Clamping and then decoding never sees NaN: the two extracted decisions
    the encoder and decoder share can't disagree. -/
theorem ue8m0_clamp_not_nan {e : Int} (he : alienInFix61 e) :
    ueNanP (ueClamp (Int64.ofInt e)) = false := by
  have hr := ue8m0_clamp_range he
  have hf : alienInFix61 (ueClamp (Int64.ofInt e)).toInt := fix_of_bounds (by omega) (by omega)
  have hid : ueClamp (Int64.ofInt e) = Int64.ofInt (ueClamp (Int64.ofInt e)).toInt := by
    rw [Int64.ofInt_toInt]
  rw [hid]
  cases hg : ueNanP (Int64.ofInt (ueClamp (Int64.ofInt e)).toInt) with
  | false => rfl
  | true => have := (ue8m0_nan_iff hf).mp hg; omega

/-- E2M1 codes are exactly the sixteen nibbles. -/
theorem e2m1_code_iff {c : Int} (hc : alienInFix61 c) :
    e2m1P (Int64.ofInt c) = true <-> 0 <= c /\ c < 16 := by
  simp [e2m1P, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_e2m1_code_ok_p, aFx61Ge, aFx61Lt,
    i64_toInt hc]

/-- E2M3 codes are exactly the sixty-four six-bit codes. -/
theorem e2m3_code_iff {c : Int} (hc : alienInFix61 c) :
    e2m3P (Int64.ofInt c) = true <-> 0 <= c /\ c < 64 := by
  simp [e2m3P, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_e2m3_code_ok_p, aFx61Ge, aFx61Lt,
    i64_toInt hc]

/-- Both decoders fail closed outside their code space. -/
theorem code_rejections {c : Int} (hc : alienInFix61 c) :
    ((c < 0 \/ 16 <= c) -> e2m1P (Int64.ofInt c) = false) /\
      ((c < 0 \/ 64 <= c) -> e2m3P (Int64.ofInt c) = false) := by
  have a := e2m1_code_iff hc
  have b := e2m3_code_iff hc
  constructor
  { intro h
    cases hg : e2m1P (Int64.ofInt c) with
    | false => rfl
    | true => have := a.mp hg; omega }
  { intro h
    cases hg : e2m3P (Int64.ofInt c) with
    | false => rfl
    | true => have := b.mp hg; omega }

/-! ## 2. Nibble packing, K alignment, and grouped attention -/

/-- Packing over every pair of fixnums: low nibble first, and -1 rather
    than an alias when a code doesn't fit. -/
theorem pack_pair_eq {lo hi : Int} (hl : alienInFix61 lo) (hh : alienInFix61 hi) :
    (packPair (Int64.ofInt lo) (Int64.ofInt hi)).toInt =
      if 0 <= lo /\ lo < 16 /\ 0 <= hi /\ hi < 16 then lo + hi * 16 else -1 := by
  by_cases hv : 0 <= lo /\ lo < 16 /\ 0 <= hi /\ hi < 16
  { have hm : alienInFix61 (hi * 16) := fix_of_bounds (by omega) (by omega)
    have hs : alienInFix61 (lo + hi * 16) := fix_of_bounds (by omega) (by omega)
    simp only [packPair, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_pack_pair_byte,
      aFx61Ge, aFx61Lt, i64_toInt hl, i64_toInt hh,
      fx_mul_i64 hh (fix_of_bounds (n := 16) (by omega) (by omega)) hm,
      fx_add_i64 hl hm hs, i64_toInt hs]
    simp [hv]
    rw [<- Int64.toInt_ofInt]; exact i64_toInt hs }
  { simp only [packPair, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_pack_pair_byte,
      aFx61Ge, aFx61Lt, i64_toInt hl, i64_toInt hh]
    simp only [hv, ite_false]
    by_cases a : 0 <= lo <;> by_cases b : lo < 16 <;> by_cases c : 0 <= hi <;>
      by_cases d : hi < 16 <;> simp [a, b, c, d] at * }

/-- The low nibble over every fixnum, failing closed outside a byte. -/
theorem unpack_lo_eq {b : Int} (hb : alienInFix61 b) :
    (unpackLo (Int64.ofInt b)).toInt = if 0 <= b /\ b <= 255 then b % 16 else -1 := by
  by_cases hv : 0 <= b /\ b <= 255
  { have hm : alienInFix61 (b % 16) := fix_of_bounds (by have := Int.emod_nonneg b (show Ne (16:Int) 0 by omega); omega)
      (by have := Int.emod_lt_of_pos b (show (0:Int) < 16 by omega); omega)
    simp only [unpackLo, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_unpack_lo,
      aFx61Ge, aFx61Le, i64_toInt hb,
      fx_mod_i64 hb (fix_of_bounds (n := 16) (by omega) (by omega)) (by omega) hm, i64_toInt hm]
    simp [hv, i64_toInt hm] }
  { simp only [unpackLo, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_unpack_lo,
      aFx61Ge, aFx61Le, i64_toInt hb]
    simp only [hv, ite_false]
    by_cases a : 0 <= b <;> by_cases c : b <= 255 <;> simp [a, c] at * }

/-- The high nibble over every fixnum, with the same byte check. -/
theorem unpack_hi_eq {b : Int} (hb : alienInFix61 b) :
    (unpackHi (Int64.ofInt b)).toInt = if 0 <= b /\ b <= 255 then b / 16 else -1 := by
  by_cases hv : 0 <= b /\ b <= 255
  { have hq : alienInFix61 (b / 16) := fix_of_bounds (by omega) (by omega)
    simp only [unpackHi, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_unpack_hi,
      aFx61Ge, aFx61Le, i64_toInt hb,
      fx_div_i64 hb (fix_of_bounds (n := 16) (by omega) (by omega)) (by omega) hq, i64_toInt hq]
    simp [hv, i64_toInt hq] }
  { simp only [unpackHi, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_unpack_hi,
      aFx61Ge, aFx61Le, i64_toInt hb]
    simp only [hv, ite_false]
    by_cases a : 0 <= b <;> by_cases c : b <= 255 <;> simp [a, c] at * }

/-- An Int64 is the embedding of whatever its integer reading says. -/
private theorem i64_of_toInt {x : Int64} {n : Int} (h : x.toInt = n) : x = Int64.ofInt n := by
  rw [<- h, Int64.ofInt_toInt]

/-- Packed nibbles always make a real byte, and bad codes never do. -/
theorem pack_pair_range {lo hi : Int} (hl : alienInFix61 lo) (hh : alienInFix61 hi)
    (hv : 0 <= lo /\ lo < 16 /\ 0 <= hi /\ hi < 16) :
    0 <= (packPair (Int64.ofInt lo) (Int64.ofInt hi)).toInt /\
      (packPair (Int64.ofInt lo) (Int64.ofInt hi)).toInt <= 255 := by
  rw [pack_pair_eq hl hh]; simp [hv]; omega

/-- Unpacking a byte gives back two legal E2M1 codes. -/
theorem unpack_codes_ok {b : Int} (hb : alienInFix61 b) (hv : 0 <= b /\ b <= 255) :
    e2m1P (unpackLo (Int64.ofInt b)) = true /\ e2m1P (unpackHi (Int64.ofInt b)) = true := by
  have a : (unpackLo (Int64.ofInt b)).toInt = b % 16 := by
    rw [unpack_lo_eq hb]; simp [hv]
  have c : (unpackHi (Int64.ofInt b)).toInt = b / 16 := by
    rw [unpack_hi_eq hb]; simp [hv]
  rw [i64_of_toInt a, i64_of_toInt c, e2m1_code_iff (fix_of_bounds (by omega) (by omega)),
    e2m1_code_iff (fix_of_bounds (by omega) (by omega))]
  have h1 := Int.emod_nonneg b (show Ne (16:Int) 0 by omega)
  have h2 := Int.emod_lt_of_pos b (show (0:Int) < 16 by omega)
  omega

/-- The byte check rejects everything outside a byte, on both nibbles. -/
theorem unpack_rejections {b : Int} (hb : alienInFix61 b) (h : b < 0 \/ 255 < b) :
    (unpackLo (Int64.ofInt b)).toInt = -1 /\ (unpackHi (Int64.ofInt b)).toInt = -1 := by
  rw [unpack_lo_eq hb, unpack_hi_eq hb]
  simp [show Not (0 <= b /\ b <= 255) by omega]

/-- Pack then unpack is the identity on every pair of nibbles. Together with
    `unpack_pack_byte` this is the bijection, not a sampled grid. -/
theorem pack_unpack {lo hi : Int} (hl : alienInFix61 lo) (hh : alienInFix61 hi)
    (hv : 0 <= lo /\ lo < 16 /\ 0 <= hi /\ hi < 16) :
    (unpackLo (packPair (Int64.ofInt lo) (Int64.ofInt hi))).toInt = lo /\
      (unpackHi (packPair (Int64.ofInt lo) (Int64.ofInt hi))).toInt = hi := by
  have a : (packPair (Int64.ofInt lo) (Int64.ofInt hi)).toInt = lo + hi * 16 := by
    rw [pack_pair_eq hl hh]; simp [hv]
  rw [i64_of_toInt a, unpack_lo_eq (fix_of_bounds (by omega) (by omega)),
    unpack_hi_eq (fix_of_bounds (by omega) (by omega))]
  simp [show 0 <= lo + hi * 16 /\ lo + hi * 16 <= 255 by omega]
  omega

/-- Unpack then pack is the identity on every byte. -/
theorem unpack_pack_byte {b : Int} (hb : alienInFix61 b) (hv : 0 <= b /\ b <= 255) :
    (packPair (unpackLo (Int64.ofInt b)) (unpackHi (Int64.ofInt b))).toInt = b := by
  have a : (unpackLo (Int64.ofInt b)).toInt = b % 16 := by rw [unpack_lo_eq hb]; simp [hv]
  have c : (unpackHi (Int64.ofInt b)).toInt = b / 16 := by rw [unpack_hi_eq hb]; simp [hv]
  have h1 := Int.emod_nonneg b (show Ne (16:Int) 0 by omega)
  have h2 := Int.emod_lt_of_pos b (show (0:Int) < 16 by omega)
  rw [i64_of_toInt a, i64_of_toInt c,
    pack_pair_eq (fix_of_bounds (by omega) (by omega)) (fix_of_bounds (by omega) (by omega))]
  simp [show 0 <= b % 16 /\ b % 16 < 16 /\ 0 <= b / 16 /\ b / 16 < 16 by omega]
  omega

/-- Two different code pairs can't share a packed byte. -/
theorem pack_pair_injective {lo hi lo' hi' : Int} (hl : alienInFix61 lo) (hh : alienInFix61 hi)
    (hl' : alienInFix61 lo') (hh' : alienInFix61 hi')
    (hv : 0 <= lo /\ lo < 16 /\ 0 <= hi /\ hi < 16)
    (hv' : 0 <= lo' /\ lo' < 16 /\ 0 <= hi' /\ hi' < 16)
    (h : packPair (Int64.ofInt lo) (Int64.ofInt hi) = packPair (Int64.ofInt lo') (Int64.ofInt hi')) :
    lo = lo' /\ hi = hi' := by
  have a := pack_unpack hl hh hv
  have c := pack_unpack hl' hh' hv'
  rw [h] at a
  omega

/-- K alignment over every fixnum: rounding up inside [1, 2^50], -1 outside. -/
theorem align_k128_eq {k : Int} (hk : alienInFix61 k) :
    (alignK (Int64.ofInt k)).toInt =
      if 1 <= k /\ k <= 1125899906842624 then (k + 127) / 128 * 128 else -1 := by
  by_cases hv : 1 <= k /\ k <= 1125899906842624
  { have ha : alienInFix61 (k + 127) := fix_of_bounds (by omega) (by omega)
    have hq : alienInFix61 ((k + 127) / 128) := fix_of_bounds (by omega) (by omega)
    have hp : alienInFix61 ((k + 127) / 128 * 128) := fix_of_bounds (by omega) (by omega)
    simp only [alignK, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_cdna4_align_k128,
      aFx61Ge, aFx61Le, i64_toInt hk,
      fx_add_i64 hk (fix_of_bounds (n := 127) (by omega) (by omega)) ha,
      fx_div_i64 ha (fix_of_bounds (n := 128) (by omega) (by omega)) (by omega) hq,
      fx_mul_i64 hq (fix_of_bounds (n := 128) (by omega) (by omega)) hp, i64_toInt hp]
    simp [hv]
    rw [<- Int64.toInt_ofInt]; exact i64_toInt hp }
  { simp only [alignK, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_cdna4_align_k128,
      aFx61Ge, aFx61Le, i64_toInt hk]
    simp only [hv, ite_false]
    by_cases a : 1 <= k <;> by_cases c : k <= 1125899906842624 <;> simp [a, c] at * }

/-- Alignment never shrinks K, lands on 128, and adds less than one tile,
    across the whole admitted range. -/
theorem align_k128_spec {k : Int} (hk : alienInFix61 k)
    (hv : 1 <= k /\ k <= 1125899906842624) :
    k <= (alignK (Int64.ofInt k)).toInt /\ (alignK (Int64.ofInt k)).toInt % 128 = 0 /\
      (alignK (Int64.ofInt k)).toInt - k < 128 /\
      (alignK (Int64.ofInt k)).toInt <= 1125899906842624 := by
  rw [align_k128_eq hk]; simp [hv]; omega

/-- Aligning twice changes nothing, so a padded matrix stays padded. -/
theorem align_k128_idempotent {k : Int} (hk : alienInFix61 k)
    (hv : 1 <= k /\ k <= 1125899906842624) :
    (alignK (alignK (Int64.ofInt k))).toInt = (alignK (Int64.ofInt k)).toInt := by
  have a : (alignK (Int64.ofInt k)).toInt = (k + 127) / 128 * 128 := by
    rw [align_k128_eq hk]; simp [hv]
  rw [i64_of_toInt a, align_k128_eq (fix_of_bounds (by omega) (by omega))]
  simp [show 1 <= (k + 127) / 128 * 128 /\ (k + 127) / 128 * 128 <= 1125899906842624 by omega]
  rw [<- Int64.toInt_ofInt, i64_toInt (fix_of_bounds (n := (k + 127) / 128 * 128) (by omega) (by omega))]
  omega

/-- K outside [1, 2^50] fails closed, which is what the caller turns into
    its error. -/
theorem align_k128_rejections {k : Int} (hk : alienInFix61 k)
    (h : k <= 0 \/ 1125899906842624 < k) : (alignK (Int64.ofInt k)).toInt = -1 := by
  rw [align_k128_eq hk]
  simp [show Not (1 <= k /\ k <= 1125899906842624) by omega]

/-- An already-aligned K needs no copy. -/
theorem align_k128_exact {k : Int} (hk : alienInFix61 k)
    (hv : 1 <= k /\ k <= 1125899906842624) (hm : k % 128 = 0) :
    (alignK (Int64.ofInt k)).toInt = k := by
  rw [align_k128_eq hk]; simp [hv]; omega

/-- The ceiling-division shape the three tile counts share, read exactly
    for a nonnegative length and a positive width. -/
private theorem ceil_i64 {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b)
    (h0 : 0 <= a) (h2 : 0 < b) :
    (aFx61Add (aFx61Div (Int64.ofInt a) (Int64.ofInt b))
      (Int64.ofInt (if aFx61Eq (aFx61Mod (Int64.ofInt a) (Int64.ofInt b))
        (Int64.ofInt 0) then 0 else 1))).toInt =
      a / b + (if a % b = 0 then 0 else 1) := by
  have hq0 : 0 <= a / b := Int.ediv_nonneg h0 (by omega)
  have hq1 : a / b <= a := Int.ediv_le_self b (by omega)
  have hm0 : 0 <= a % b := Int.emod_nonneg _ (by omega)
  have hmb : a % b < b := Int.emod_lt_of_pos _ h2
  have hma : a % b <= a := by
    have := Int.ediv_mul_add_emod a b
    have hp : 0 <= a / b * b := Int.mul_nonneg hq0 (by omega)
    omega
  have haf := ha
  unfold alienInFix61 aFxHalf at haf
  have hq : alienInFix61 (a / b) := by unfold alienInFix61 aFxHalf; omega
  have hm : alienInFix61 (a % b) := by unfold alienInFix61 aFxHalf; omega
  rw [fx_div_i64 ha hb h2 hq, fx_mod_i64 ha hb h2 hm]
  by_cases hz : a % b = 0
  { simp only [hz, ite_true, aFx61Eq]
    simp
    show (aFx61Add (Int64.ofInt (a / b)) (Int64.ofInt 0)).toInt = a / b
    rw [fx_add_i64 hq (fix_of_bounds (n := 0) (by omega) (by omega))
      (by unfold alienInFix61 aFxHalf; omega)]
    rw [i64_toInt (by unfold alienInFix61 aFxHalf; omega : alienInFix61 (a / b + 0))]; omega }
  { simp only [hz, ite_false, aFx61Eq, i64_toInt hm]
    simp [hz]
    have hceil : a / b + 1 <= a := by
      have hprod := Int.ediv_mul_add_emod a b
      have hp := Int.mul_le_mul_of_nonneg_left (show (1:Int) <= b by omega) hq0
      omega
    show (aFx61Add (Int64.ofInt (a / b)) (Int64.ofInt 1)).toInt = a / b + 1
    rw [fx_add_i64 hq (fix_of_bounds (n := 1) (by omega) (by omega))
      (by unfold alienInFix61 aFxHalf; omega)]
    exact i64_toInt (by unfold alienInFix61 aFxHalf; omega) }

/-- The CTA count one user run takes is exact ceiling division for every
    nonnegative fixnum run, even when the tile width dwarfs the run. -/
theorem cta_count_eq {run block : Int} (hr : alienInFix61 run) (hb : alienInFix61 block)
    (h0 : 0 <= run) (h1 : 0 < block) :
    (ctaCount (Int64.ofInt run) (Int64.ofInt block)).toInt =
      run / block + (if run % block = 0 then 0 else 1) := by
  simp only [ctaCount, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_xattn_cta_count]
  rw [ceil_i64 hr hb h0 h1]

/-- The CTAs cover the run exactly: the last tile is nonempty and no wider
    than block-m, and one fewer CTA would leave rows behind. -/
theorem cta_count_covers {run block : Int} (hr : alienInFix61 run) (hb : alienInFix61 block)
    (h0 : 0 < block) (h1 : 0 < run) :
    1 <= (ctaCount (Int64.ofInt run) (Int64.ofInt block)).toInt /\
      ((ctaCount (Int64.ofInt run) (Int64.ofInt block)).toInt - 1) * block < run /\
      run <= (ctaCount (Int64.ofInt run) (Int64.ofInt block)).toInt * block /\
      run - ((ctaCount (Int64.ofInt run) (Int64.ofInt block)).toInt - 1) * block <= block := by
  rw [cta_count_eq hr hb (by omega) h0]
  have h := ceil_spec h1 h0
  have e : (run / block + (if run % block = 0 then 0 else 1) - 1) * block =
      (run / block + (if run % block = 0 then 0 else 1)) * block - block := by
    rw [Int.sub_mul, Int.one_mul]
  omega

/-- A run no wider than one tile is one CTA, however large block-m gets. -/
theorem cta_count_single {run block : Int} (hr : alienInFix61 run) (hb : alienInFix61 block)
    (h0 : 0 < run) (h1 : run <= block) :
    (ctaCount (Int64.ofInt run) (Int64.ofInt block)).toInt = 1 := by
  rw [cta_count_eq hr hb (by omega) (by omega)]
  by_cases he : run = block
  { subst he; simp [Int.ediv_self (show Ne run 0 by omega)] }
  { have hd : run / block = 0 := Int.ediv_eq_zero_of_lt (by omega) (by omega)
    have hm : run % block = run := Int.emod_eq_of_lt (by omega) (by omega)
    simp [hd, hm, show Not (run = 0) by omega] }

/-- KV lengths the tail mask accepts are exactly [0, max-kv]. -/
theorem kv_ok_iff {kv mx : Int} (hk : alienInFix61 kv) (hm : alienInFix61 mx) :
    kvP (Int64.ofInt kv) (Int64.ofInt mx) = true <-> 0 <= kv /\ kv <= mx := by
  simp [kvP, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_xattn_kv_ok_p, aFx61Ge, aFx61Le,
    i64_toInt hk, i64_toInt hm]

/-- Every row of the run belongs to a real CTA: the tiles the count
    describes cover [0, run) with no gaps, which is what the partition
    loop relies on when it emits exactly that many descriptors. -/
theorem cta_row_covered {run block x : Int} (hr : alienInFix61 run) (hb : alienInFix61 block)
    (h0 : 0 < block) (hx : 0 <= x /\ x < run) :
    Exists fun i => 0 <= i /\ i < (ctaCount (Int64.ofInt run) (Int64.ofInt block)).toInt /\
      i * block <= x /\ x < (i + 1) * block := by
  refine Exists.intro (x / block) ?_
  have h1 := Int.ediv_mul_add_emod x block
  have h3 : 0 <= x % block := Int.emod_nonneg _ (by omega)
  have h4 : x % block < block := Int.emod_lt_of_pos _ h0
  have hq : 0 <= x / block := Int.ediv_nonneg (by omega) (by omega)
  have hc := cta_count_covers hr hb h0 (by omega)
  have hlt : x / block < (ctaCount (Int64.ofInt run) (Int64.ofInt block)).toInt := by
    by_cases hle : (ctaCount (Int64.ofInt run) (Int64.ofInt block)).toInt <= x / block
    { have hp := Int.mul_le_mul_of_nonneg_right hle (by omega : (0:Int) <= block)
      omega }
    { omega }
  have e : (x / block + 1) * block = x / block * block + block := by
    rw [Int.add_mul, Int.one_mul]
  omega

/-! ## 3. CDNA4/CDNA3 LDS geometry and the bank partition -/

/-- LDS banks by arch code, for every fixnum the caller could pass. -/
theorem lds_banks_eq {gfx : Int} (h : alienInFix61 gfx) :
    (ldsBanks (Int64.ofInt gfx)).toInt = if gfx = 950 then 64 else 32 := by
  simp only [ldsBanks, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_lds_banks, aFx61Eq,
    i64_toInt h]
  by_cases a : gfx = 950 <;> simp [a]

/-- Rows per phase by arch code. -/
theorem lds_phase_rows_eq {gfx : Int} (h : alienInFix61 gfx) :
    (ldsPhase (Int64.ofInt gfx)).toInt = if gfx = 950 then 16 else 8 := by
  simp only [ldsPhase, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_lds_phase_rows, aFx61Eq,
    i64_toInt h]
  by_cases a : gfx = 950 <;> simp [a]

/-- Per-CU LDS capacity by arch code. -/
theorem lds_cap_bytes_eq {gfx : Int} (h : alienInFix61 gfx) :
    (ldsCap (Int64.ofInt gfx)).toInt = if gfx = 950 then 163840 else 65536 := by
  simp only [ldsCap, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_lds_cap_bytes, aFx61Eq,
    i64_toInt h]
  by_cases a : gfx = 950 <;> simp [a]

/-- Both archs the planner admits, with their documented geometry: gfx950
    reads sixteen rows across 64 banks under a 160 KiB cap, gfx942 eight
    rows across 32 banks under 64 KiB. A phase exactly fills its banks with
    four-bank groups either way. -/
theorem lds_geometry {gfx : Int} (h : alienInFix61 gfx) (ha : gfx = 950 \/ gfx = 942) :
    (ldsPhase (Int64.ofInt gfx)).toInt * 4 = (ldsBanks (Int64.ofInt gfx)).toInt /\
      (((ldsBanks (Int64.ofInt gfx)).toInt = 64 /\ (ldsPhase (Int64.ofInt gfx)).toInt = 16 /\
          (ldsCap (Int64.ofInt gfx)).toInt = 163840) \/
        ((ldsBanks (Int64.ofInt gfx)).toInt = 32 /\ (ldsPhase (Int64.ofInt gfx)).toInt = 8 /\
          (ldsCap (Int64.ofInt gfx)).toInt = 65536)) := by
  rw [lds_banks_eq h, lds_phase_rows_eq h, lds_cap_bytes_eq h]
  cases ha with
  | inl a => simp [a]
  | inr a => simp [a]

/-- The row skew is eight BF16 elements past the tile. -/
theorem lds_stride_eq {tilek : Int} (h : alienInFix61 tilek)
    (h1 : -10000000000000000 <= tilek) (h2 : tilek <= 10000000000000000) :
    (ldsStride (Int64.ofInt tilek)).toInt = tilek + 8 := by
  simp only [ldsStride, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_lds_stride_elems,
    fx_add_i64 h (fix_of_bounds (n := 8) (by omega) (by omega))
      (by unfold alienInFix61 aFxHalf; omega)]
  exact i64_toInt (by unfold alienInFix61 aFxHalf; omega)

/-- For a legal tile the skew moves the stride off every 16-element
    boundary, which is the whole point: unskewed bank groups can repeat
    within a phase. -/
theorem lds_stride_skewed {tilek : Int} (h : alienInFix61 tilek) (h0 : 0 <= tilek)
    (h2 : tilek <= 10000000000000000) (hm : tilek % 16 = 0) :
    (ldsStride (Int64.ofInt tilek)).toInt % 16 = 8 /\
      tilek < (ldsStride (Int64.ofInt tilek)).toInt := by
  rw [lds_stride_eq h (by omega) h2]; omega

/-- Tile bytes with the capacity check built in: the padded count when it
    fits, its negative when it doesn't. -/
theorem lds_tile_bytes_eq {rows stride cap : Int} (hr : alienInFix61 rows)
    (hs : alienInFix61 stride) (hc : alienInFix61 cap)
    (h0 : 0 <= rows /\ rows <= 1000000) (h1 : 0 <= stride /\ stride <= 1000000) :
    (ldsBytes (Int64.ofInt rows) (Int64.ofInt stride) (Int64.ofInt cap)).toInt =
      if rows * (stride * 2) <= cap then rows * (stride * 2) else 0 - rows * (stride * 2) := by
  have hw : alienInFix61 (stride * 2) := fix_of_bounds (by omega) (by omega)
  have hnn : 0 <= rows * (stride * 2) := Int.mul_nonneg (by omega) (by omega)
  have hn : alienInFix61 (rows * (stride * 2)) := by
    unfold alienInFix61 aFxHalf
    have a : rows * (stride * 2) <= 1000000 * 2000000 := by
      apply Int.mul_le_mul (by omega) (by omega) (by omega) (by omega)
    omega
  simp only [ldsBytes, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_lds_tile_bytes, aFx61Le,
    fx_mul_i64 hs (fix_of_bounds (n := 2) (by omega) (by omega)) hw,
    fx_mul_i64 hr hw hn, i64_toInt hn, i64_toInt hc,
    fx_sub_i64 (fix_of_bounds (n := 0) (by omega) (by omega)) hn
      (by unfold alienInFix61 aFxHalf at hn; unfold alienInFix61 aFxHalf; omega)]
  have hneg : alienInFix61 (0 - rows * (stride * 2)) := by
    unfold alienInFix61 aFxHalf at hn; unfold alienInFix61 aFxHalf; omega
  by_cases a : rows * (stride * 2) <= cap
  { simp only [a]; exact i64_toInt hn }
  { simp only [a]
    exact i64_toInt hneg }

/-- An accepted tile fits the cap it was checked against, and an over-cap
    tile can't come back looking accepted. -/
theorem lds_tile_bytes_cap {rows stride cap : Int} (hr : alienInFix61 rows)
    (hs : alienInFix61 stride) (hc : alienInFix61 cap)
    (h0 : 0 < rows /\ rows <= 1000000) (h1 : 0 < stride /\ stride <= 1000000) :
    ((ldsBytes (Int64.ofInt rows) (Int64.ofInt stride) (Int64.ofInt cap)).toInt >= 0 ->
        (ldsBytes (Int64.ofInt rows) (Int64.ofInt stride) (Int64.ofInt cap)).toInt <= cap) /\
      (cap < rows * (stride * 2) ->
        (ldsBytes (Int64.ofInt rows) (Int64.ofInt stride) (Int64.ofInt cap)).toInt < 0) := by
  rw [lds_tile_bytes_eq hr hs hc (by omega) (by omega)]
  have hp : 0 < rows * (stride * 2) := Int.mul_pos (by omega) (by omega)
  by_cases a : rows * (stride * 2) <= cap <;> simp [a] <;> omega

/-- The bank of one fragment is the production word arithmetic exactly:
    row times word stride, plus column word, plus fragment, modulo the
    arch's bank count. -/
theorem lds_bank_index_eq {lane sw col j banks : Int} (hb : alienInFix61 banks)
    (h0 : 0 <= lane /\ lane <= 4096) (h1 : 0 <= sw /\ sw <= 10000000)
    (h2 : 0 <= col /\ col <= 1000000000000) (h3 : 0 <= j /\ j <= 4096) (h4 : 0 < banks) :
    (bankIndex (Int64.ofInt lane) (Int64.ofInt sw) (Int64.ofInt col) (Int64.ofInt j)
      (Int64.ofInt banks)).toInt = (lane * sw + col + j) % banks := by
  have hp : lane * sw <= 4096 * 10000000 :=
    Int.mul_le_mul (by omega) (by omega) (by omega) (by omega)
  have hpn : 0 <= lane * sw := Int.mul_nonneg (by omega) (by omega)
  have hm : alienInFix61 (lane * sw) := fix_of_bounds (by omega) (by omega)
  have ha : alienInFix61 (lane * sw + col) := fix_of_bounds (by omega) (by omega)
  have hs : alienInFix61 (lane * sw + col + j) := fix_of_bounds (by omega) (by omega)
  have hmod : alienInFix61 ((lane * sw + col + j) % banks) := by
    have a := Int.emod_nonneg (lane * sw + col + j) (show Ne banks 0 by omega)
    have c := Int.emod_lt_of_pos (lane * sw + col + j) h4
    unfold alienInFix61 aFxHalf at hb; unfold alienInFix61 aFxHalf; omega
  simp only [bankIndex, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_lds_bank_index,
    fx_mul_i64 (fix_of_bounds (by omega) (by omega)) (fix_of_bounds (by omega) (by omega)) hm,
    fx_add_i64 hm (fix_of_bounds (by omega) (by omega)) ha,
    fx_add_i64 ha (fix_of_bounds (by omega) (by omega)) hs,
    fx_mod_i64 hs hb h4 hmod]
  exact i64_toInt hmod

/-- A bank index is always a real bank of the arch it was computed for. -/
theorem lds_bank_index_range {lane sw col j banks : Int} (hb : alienInFix61 banks)
    (h0 : 0 <= lane /\ lane <= 4096) (h1 : 0 <= sw /\ sw <= 10000000)
    (h2 : 0 <= col /\ col <= 1000000000000) (h3 : 0 <= j /\ j <= 4096) (h4 : 0 < banks) :
    0 <= (bankIndex (Int64.ofInt lane) (Int64.ofInt sw) (Int64.ofInt col) (Int64.ofInt j)
        (Int64.ofInt banks)).toInt /\
      (bankIndex (Int64.ofInt lane) (Int64.ofInt sw) (Int64.ofInt col) (Int64.ofInt j)
        (Int64.ofInt banks)).toInt < banks := by
  rw [lds_bank_index_eq hb h0 h1 h2 h3 h4]
  have a := Int.emod_nonneg (lane * sw + col + j) (show Ne banks 0 by omega)
  have c := Int.emod_lt_of_pos (lane * sw + col + j) h4
  omega

/-- The arithmetic heart of the CDNA4 partition: rows of one phase start
    4*(odd) words apart, so their four-fragment bank groups can't meet. -/
private theorem bank_groups_disjoint64 {r1 r2 t col j1 j2 : Int}
    (h2 : r1 < r2) (h3 : r2 - r1 < 16) (hj1 : 0 <= j1 /\ j1 < 4) (hj2 : 0 <= j2 /\ j2 < 4) :
    Not ((r1 * (8 * t + 4) + col + j1) % 64 = (r2 * (8 * t + 4) + col + j2) % 64) := by
  intro heq
  have hd : r2 - r1 = 1 \/ r2 - r1 = 2 \/ r2 - r1 = 3 \/ r2 - r1 = 4 \/ r2 - r1 = 5 \/
      r2 - r1 = 6 \/ r2 - r1 = 7 \/ r2 - r1 = 8 \/ r2 - r1 = 9 \/ r2 - r1 = 10 \/
      r2 - r1 = 11 \/ r2 - r1 = 12 \/ r2 - r1 = 13 \/ r2 - r1 = 14 \/ r2 - r1 = 15 := by omega
  have hdiff : r2 * (8 * t + 4) = r1 * (8 * t + 4) + (r2 - r1) * (8 * t + 4) := by
    rw [Int.sub_mul]; omega
  rcases hd with h|h|h|h|h|h|h|h|h|h|h|h|h|h|h <;> rw [h] at hdiff <;> omega

/-- The same partition at CDNA3's 32 banks and eight-row phase. -/
private theorem bank_groups_disjoint32 {r1 r2 t col j1 j2 : Int}
    (h2 : r1 < r2) (h3 : r2 - r1 < 8) (hj1 : 0 <= j1 /\ j1 < 4) (hj2 : 0 <= j2 /\ j2 < 4) :
    Not ((r1 * (8 * t + 4) + col + j1) % 32 = (r2 * (8 * t + 4) + col + j2) % 32) := by
  intro heq
  have hd : r2 - r1 = 1 \/ r2 - r1 = 2 \/ r2 - r1 = 3 \/ r2 - r1 = 4 \/ r2 - r1 = 5 \/
      r2 - r1 = 6 \/ r2 - r1 = 7 := by omega
  have hdiff : r2 * (8 * t + 4) = r1 * (8 * t + 4) + (r2 - r1) * (8 * t + 4) := by
    rw [Int.sub_mul]; omega
  rcases hd with h|h|h|h|h|h|h <;> rw [h] at hdiff <;> omega

/-- Zero bank conflicts on CDNA4, directly over the extracted production
    arithmetic: for every legal tile width, every column, and every one of
    the 256 phases in the planner's 4,096-lane domain, the sixteen rows of
    a gfx950 phase land in pairwise disjoint four-bank groups under the
    shipped eight-element skew. The planner only admits tile-k up to 4096
    and columns up to 65536; this covers far more. -/
theorem lds_cdna4_no_bank_conflicts {tilek col q r1 r2 j1 j2 : Int}
    (ht : alienInFix61 tilek) (h0 : 0 <= tilek /\ tilek <= 10000000) (hm : tilek % 16 = 0)
    (hc : 0 <= col /\ col <= 1000000000000) (hq : 0 <= q /\ q < 256)
    (hr : 0 <= r1 /\ r1 < r2 /\ r2 < (ldsPhase (Int64.ofInt 950)).toInt)
    (hj1 : 0 <= j1 /\ j1 < 4) (hj2 : 0 <= j2 /\ j2 < 4) :
    Not ((bankIndex (Int64.ofInt (q * (ldsPhase (Int64.ofInt 950)).toInt + r1))
        (Int64.ofInt ((ldsStride (Int64.ofInt tilek)).toInt / 2)) (Int64.ofInt col)
        (Int64.ofInt j1) (ldsBanks (Int64.ofInt 950))).toInt =
      (bankIndex (Int64.ofInt (q * (ldsPhase (Int64.ofInt 950)).toInt + r2))
        (Int64.ofInt ((ldsStride (Int64.ofInt tilek)).toInt / 2)) (Int64.ofInt col)
        (Int64.ofInt j2) (ldsBanks (Int64.ofInt 950))).toInt) := by
  have hphase : (ldsPhase (Int64.ofInt 950)).toInt = 16 := by
    rw [lds_phase_rows_eq (fix_of_bounds (by omega) (by omega))]; simp
  have hb : ldsBanks (Int64.ofInt 950) = Int64.ofInt 64 := by
    apply i64_of_toInt
    rw [lds_banks_eq (fix_of_bounds (by omega) (by omega))]; simp
  have hsw : (ldsStride (Int64.ofInt tilek)).toInt / 2 = 8 * (tilek / 16) + 4 := by
    rw [lds_stride_eq ht (by omega) (by omega)]; omega
  rw [hphase, hb, hsw,
    lds_bank_index_eq (fix_of_bounds (by omega) (by omega)) (by omega) (by omega) hc
      (by omega) (by omega),
    lds_bank_index_eq (fix_of_bounds (by omega) (by omega)) (by omega) (by omega) hc
      (by omega) (by omega)]
  exact bank_groups_disjoint64 (by omega) (by omega) hj1 hj2

/-- Zero bank conflicts on CDNA3: in every one of the 512 phases in the
    4,096-lane domain, the eight rows of a gfx942 phase land in pairwise
    disjoint four-bank groups across its 32 banks, for every legal tile
    width and every column. -/
theorem lds_cdna3_no_bank_conflicts {tilek col q r1 r2 j1 j2 : Int}
    (ht : alienInFix61 tilek) (h0 : 0 <= tilek /\ tilek <= 10000000) (hm : tilek % 16 = 0)
    (hc : 0 <= col /\ col <= 1000000000000) (hq : 0 <= q /\ q < 512)
    (hr : 0 <= r1 /\ r1 < r2 /\ r2 < (ldsPhase (Int64.ofInt 942)).toInt)
    (hj1 : 0 <= j1 /\ j1 < 4) (hj2 : 0 <= j2 /\ j2 < 4) :
    Not ((bankIndex (Int64.ofInt (q * (ldsPhase (Int64.ofInt 942)).toInt + r1))
        (Int64.ofInt ((ldsStride (Int64.ofInt tilek)).toInt / 2)) (Int64.ofInt col)
        (Int64.ofInt j1) (ldsBanks (Int64.ofInt 942))).toInt =
      (bankIndex (Int64.ofInt (q * (ldsPhase (Int64.ofInt 942)).toInt + r2))
        (Int64.ofInt ((ldsStride (Int64.ofInt tilek)).toInt / 2)) (Int64.ofInt col)
        (Int64.ofInt j2) (ldsBanks (Int64.ofInt 942))).toInt) := by
  have hphase : (ldsPhase (Int64.ofInt 942)).toInt = 8 := by
    rw [lds_phase_rows_eq (fix_of_bounds (by omega) (by omega))]; simp
  have hb : ldsBanks (Int64.ofInt 942) = Int64.ofInt 32 := by
    apply i64_of_toInt
    rw [lds_banks_eq (fix_of_bounds (by omega) (by omega))]; simp
  have hsw : (ldsStride (Int64.ofInt tilek)).toInt / 2 = 8 * (tilek / 16) + 4 := by
    rw [lds_stride_eq ht (by omega) (by omega)]; omega
  rw [hphase, hb, hsw,
    lds_bank_index_eq (fix_of_bounds (by omega) (by omega)) (by omega) (by omega) hc
      (by omega) (by omega),
    lds_bank_index_eq (fix_of_bounds (by omega) (by omega)) (by omega) (by omega) hc
      (by omega) (by omega)]
  exact bank_groups_disjoint32 (by omega) (by omega) hj1 hj2

/-- One statement for both archs the planner admits: whichever geometry the
    extracted functions hand back, every phase in the 4,096-lane domain
    under the shipped skew has no two rows sharing a bank. -/
theorem lds_phase_no_bank_conflicts {gfx tilek col q r1 r2 j1 j2 : Int}
    (hg : gfx = 950 \/ gfx = 942) (ht : alienInFix61 tilek)
    (h0 : 0 <= tilek /\ tilek <= 10000000) (hm : tilek % 16 = 0)
    (hc : 0 <= col /\ col <= 1000000000000)
    (hq : 0 <= q /\ q * (ldsPhase (Int64.ofInt gfx)).toInt < 4096)
    (hr : 0 <= r1 /\ r1 < r2 /\ r2 < (ldsPhase (Int64.ofInt gfx)).toInt)
    (hj1 : 0 <= j1 /\ j1 < 4) (hj2 : 0 <= j2 /\ j2 < 4) :
    Not ((bankIndex (Int64.ofInt (q * (ldsPhase (Int64.ofInt gfx)).toInt + r1))
        (Int64.ofInt ((ldsStride (Int64.ofInt tilek)).toInt / 2)) (Int64.ofInt col)
        (Int64.ofInt j1) (ldsBanks (Int64.ofInt gfx))).toInt =
      (bankIndex (Int64.ofInt (q * (ldsPhase (Int64.ofInt gfx)).toInt + r2))
        (Int64.ofInt ((ldsStride (Int64.ofInt tilek)).toInt / 2)) (Int64.ofInt col)
        (Int64.ofInt j2) (ldsBanks (Int64.ofInt gfx))).toInt) := by
  cases hg with
  | inl a =>
    subst a
    have hphase : (ldsPhase (Int64.ofInt 950)).toInt = 16 := by
      rw [lds_phase_rows_eq (fix_of_bounds (by omega) (by omega))]; simp
    rw [hphase] at hq
    exact lds_cdna4_no_bank_conflicts ht h0 hm hc (by omega) hr hj1 hj2
  | inr a =>
    subst a
    have hphase : (ldsPhase (Int64.ofInt 942)).toInt = 8 := by
      rw [lds_phase_rows_eq (fix_of_bounds (by omega) (by omega))]; simp
    rw [hphase] at hq
    exact lds_cdna3_no_bank_conflicts ht h0 hm hc (by omega) hr hj1 hj2

/-- A layout the planner accepts fits its own arch's LDS: the stride, the
    cap, and the capacity check here are all the extracted ones. -/
theorem lds_layout_fits {gfx rows tilek : Int} (hg : alienInFix61 gfx)
    (ha : gfx = 950 \/ gfx = 942) (ht : alienInFix61 tilek)
    (h0 : 0 < rows /\ rows <= 4096) (h1 : 0 < tilek /\ tilek <= 4096)
    (hacc : 0 <= (ldsBytes (Int64.ofInt rows) (ldsStride (Int64.ofInt tilek))
      (ldsCap (Int64.ofInt gfx))).toInt) :
    (ldsBytes (Int64.ofInt rows) (ldsStride (Int64.ofInt tilek))
        (ldsCap (Int64.ofInt gfx))).toInt <= (ldsCap (Int64.ofInt gfx)).toInt /\
      (ldsBytes (Int64.ofInt rows) (ldsStride (Int64.ofInt tilek))
        (ldsCap (Int64.ofInt gfx))).toInt = rows * ((tilek + 8) * 2) := by
  have hs : ldsStride (Int64.ofInt tilek) = Int64.ofInt (tilek + 8) :=
    i64_of_toInt (lds_stride_eq ht (by omega) (by omega))
  have hcap : alienInFix61 (ldsCap (Int64.ofInt gfx)).toInt := by
    rw [lds_cap_bytes_eq hg]
    cases ha with
    | inl a => simp [a]; exact fix_of_bounds (by omega) (by omega)
    | inr a => simp [a]; exact fix_of_bounds (by omega) (by omega)
  have hcapid : ldsCap (Int64.ofInt gfx) = Int64.ofInt (ldsCap (Int64.ofInt gfx)).toInt :=
    i64_of_toInt rfl
  have e := lds_tile_bytes_eq (rows := rows) (stride := tilek + 8)
    (cap := (ldsCap (Int64.ofInt gfx)).toInt)
    (fix_of_bounds (by omega) (by omega)) (fix_of_bounds (by omega) (by omega)) hcap
    (by omega) (by omega)
  rw [hs, hcapid, e] at hacc
  rw [hs, hcapid, e]
  have hp : 0 < rows * ((tilek + 8) * 2) := Int.mul_pos (by omega) (by omega)
  by_cases a : rows * ((tilek + 8) * 2) <= (ldsCap (Int64.ofInt gfx)).toInt <;>
    simp [a] at * <;> omega
/-! ## 4. HIP graph priorities and MFMA geometry -/

/-- HIP stream priorities are signed 32-bit C ints, nothing wider. -/
theorem hip_i32_iff {x : Int} (hx : alienInFix61 x) :
    i32P (Int64.ofInt x) = true <-> -2147483648 <= x /\ x <= 2147483647 := by
  simp [i32P, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_hip_i32_ok_p, aFx61Ge, aFx61Le,
    i64_toInt hx]

/-- One stream passes exactly when it's inside the device bounds and agrees
    with the capture's first stream. -/
theorem hip_prio_iff {p lo hi first : Int} (hp : alienInFix61 p) (hl : alienInFix61 lo)
    (hh : alienInFix61 hi) (hf : alienInFix61 first) :
    prioP (Int64.ofInt p) (Int64.ofInt lo) (Int64.ofInt hi) (Int64.ofInt first) = true <->
      lo <= p /\ p <= hi /\ p = first := by
  simp [prioP, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_hip_prio_ok_p, aFx61Ge, aFx61Le,
    aFx61Eq, i64_toInt hp, i64_toInt hl, i64_toInt hh, i64_toInt hf]

/-- Uniformity is pairwise, not just against the first stream on paper: any
    two streams the check accepts for one capture carry the same priority,
    inside the bounds. -/
theorem hip_prio_uniform {p q lo hi first : Int} (hp : alienInFix61 p) (hq : alienInFix61 q)
    (hl : alienInFix61 lo) (hh : alienInFix61 hi) (hf : alienInFix61 first)
    (ha : prioP (Int64.ofInt p) (Int64.ofInt lo) (Int64.ofInt hi) (Int64.ofInt first) = true)
    (hb : prioP (Int64.ofInt q) (Int64.ofInt lo) (Int64.ofInt hi) (Int64.ofInt first) = true) :
    p = q /\ lo <= p /\ p <= hi := by
  have a := (hip_prio_iff hp hl hh hf).mp ha
  have c := (hip_prio_iff hq hl hh hf).mp hb
  omega

/-- A priority the C int check and the bounds both accept can cross the
    driver boundary as-is. -/
theorem hip_prio_i32 {p lo hi first : Int} (hp : alienInFix61 p) (hl : alienInFix61 lo)
    (hh : alienInFix61 hi) (hf : alienInFix61 first)
    (ha : prioP (Int64.ofInt p) (Int64.ofInt lo) (Int64.ofInt hi) (Int64.ofInt first) = true)
    (hb : i32P (Int64.ofInt lo) = true) (hc : i32P (Int64.ofInt hi) = true) :
    i32P (Int64.ofInt p) = true := by
  have a := (hip_prio_iff hp hl hh hf).mp ha
  have c := (hip_i32_iff hl).mp hb
  have d := (hip_i32_iff hh).mp hc
  rw [hip_i32_iff hp]; omega

/-- MFMA tiles over one dimension are exact ceiling division. -/
theorem mfma_tiles_eq {dim tile : Int} (hd : Size dim) (ht : alienInFix61 tile)
    (h0 : 0 < tile) :
    (mfmaTiles (Int64.ofInt dim) (Int64.ofInt tile)).toInt =
      dim / tile + (if dim % tile = 0 then 0 else 1) := by
  unfold Size at hd
  simp only [mfmaTiles, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_mfma_tiles]
  rw [ceil_i64 (fix_of_bounds (by omega) (by omega)) ht (by omega) h0]

/-- MFMA K iterations are exact ceiling division too, computed by the
    separate extracted function the planner calls for the reduction. -/
theorem mfma_k_iters_eq {k tk : Int} (hk : Size k) (ht : alienInFix61 tk) (h0 : 0 < tk) :
    (mfmaK (Int64.ofInt k) (Int64.ofInt tk)).toInt =
      k / tk + (if k % tk = 0 then 0 else 1) := by
  unfold Size at hk
  simp only [mfmaK, AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_mfma_k_iters]
  rw [ceil_i64 (fix_of_bounds (by omega) (by omega)) ht (by omega) h0]

/-- The tiles cover the dimension, one fewer wouldn't, and the padded
    dimension stays within one tile of the real one. -/
theorem mfma_tiles_covers {dim tile : Int} (hd : Size dim) (ht : alienInFix61 tile)
    (h0 : 0 < tile) (h1 : 0 < dim) :
    1 <= (mfmaTiles (Int64.ofInt dim) (Int64.ofInt tile)).toInt /\
      ((mfmaTiles (Int64.ofInt dim) (Int64.ofInt tile)).toInt - 1) * tile < dim /\
      dim <= (mfmaTiles (Int64.ofInt dim) (Int64.ofInt tile)).toInt * tile /\
      (mfmaTiles (Int64.ofInt dim) (Int64.ofInt tile)).toInt * tile < dim + tile := by
  rw [mfma_tiles_eq hd ht h0]
  have h := ceil_spec h1 h0
  have e : (dim / tile + (if dim % tile = 0 then 0 else 1) - 1) * tile =
      (dim / tile + (if dim % tile = 0 then 0 else 1)) * tile - tile := by
    rw [Int.sub_mul, Int.one_mul]
  omega

/-- The K iterations cover the reduction the same way, tail included. -/
theorem mfma_k_iters_covers {k tk : Int} (hk : Size k) (ht : alienInFix61 tk)
    (h0 : 0 < tk) (h1 : 0 < k) :
    1 <= (mfmaK (Int64.ofInt k) (Int64.ofInt tk)).toInt /\
      ((mfmaK (Int64.ofInt k) (Int64.ofInt tk)).toInt - 1) * tk < k /\
      k <= (mfmaK (Int64.ofInt k) (Int64.ofInt tk)).toInt * tk /\
      (mfmaK (Int64.ofInt k) (Int64.ofInt tk)).toInt * tk < k + tk := by
  rw [mfma_k_iters_eq hk ht h0]
  have h := ceil_spec h1 h0
  have e : (k / tk + (if k % tk = 0 then 0 else 1) - 1) * tk =
      (k / tk + (if k % tk = 0 then 0 else 1)) * tk - tk := by
    rw [Int.sub_mul, Int.one_mul]
  omega

/-- At the planner's real tile widths the padded dimensions it reports
    can't overflow: each count is at most the dimension, and padding adds
    at most 31. The MFMA total still needs the caller's checked multiply,
    since the product of three large counts really can overflow. -/
theorem mfma_padded_bounds {dim tile : Int} (hd : Size dim) (ht : alienInFix61 tile)
    (h0 : 1 <= tile /\ tile <= 32) (h1 : 0 < dim) :
    (mfmaTiles (Int64.ofInt dim) (Int64.ofInt tile)).toInt <= dim /\
      (mfmaTiles (Int64.ofInt dim) (Int64.ofInt tile)).toInt * tile <= dim + 31 /\
      (mfmaTiles (Int64.ofInt dim) (Int64.ofInt tile)).toInt * tile <= 2147483678 := by
  have h := mfma_tiles_covers hd ht (by omega) h1
  unfold Size at hd
  by_cases hc : (mfmaTiles (Int64.ofInt dim) (Int64.ofInt tile)).toInt <= dim
  { omega }
  { have hp : ((mfmaTiles (Int64.ofInt dim) (Int64.ofInt tile)).toInt - 1) * tile >=
        ((mfmaTiles (Int64.ofInt dim) (Int64.ofInt tile)).toInt - 1) * 1 :=
      Int.mul_le_mul (by omega) (by omega) (by omega) (by omega)
    omega }

/-! ## Manual conditional AVal bridges

The extractor bridges the other thirteen functions itself. Division and
remainder need a nonzero-divisor condition, so these seven close the
representation gap by hand. -/

/-- Literal fixnums used by the contracts. -/
private theorem fix_lit {n : Int} (h0 : -10000000000000000 <= n)
    (h1 : n <= 10000000000000000) : alienInFix61I64 (Int64.ofInt n) :=
  i64_fix (fix_of_bounds h0 h1)

/-- Low-nibble bridge; the divisor is the literal sixteen. -/
theorem unpack_lo_bridge [AValModel] {b : Int64} (hb : alienInFix61I64 b) :
    ml_ocp_mxfp_cdna4_contracts_omc_unpack_lo (aOfI64 b) = aOfI64 (unpackLo b) := by
  simp only [ml_ocp_mxfp_cdna4_contracts_omc_unpack_lo, unpackLo,
    AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_unpack_lo,
    show AVal.int 0 = aOfI64 (Int64.ofInt 0) from rfl,
    show AVal.int 16 = aOfI64 (Int64.ofInt 16) from rfl,
    show AVal.int 255 = aOfI64 (Int64.ofInt 255) from rfl,
    show AVal.int (-1) = aOfI64 (Int64.ofInt (-1)) from rfl,
    aIn61_aOfI64 hb, aGuard, ite_true,
    aFxGe_aOfI64 b (Int64.ofInt 0) hb (fix_lit (by omega) (by omega)),
    aFxLe_aOfI64 b (Int64.ofInt 255) hb (fix_lit (by omega) (by omega)),
    aFxMod_aOfI64 b (Int64.ofInt 16) hb (fix_lit (by omega) (by omega)) (by decide),
    aTruth_aOfBool, aOfBool_and_ite, aRet61_ite, aOfI64_ofInt_ite,
    aRet61_aOfI64 (aFx61Mod_inFix61 _ _),
    aRet61_aOfI64 (fix_lit (n := -1) (by omega) (by omega)), Int64.ofInt_toInt]

/-- High-nibble bridge. -/
theorem unpack_hi_bridge [AValModel] {b : Int64} (hb : alienInFix61I64 b) :
    ml_ocp_mxfp_cdna4_contracts_omc_unpack_hi (aOfI64 b) = aOfI64 (unpackHi b) := by
  simp only [ml_ocp_mxfp_cdna4_contracts_omc_unpack_hi, unpackHi,
    AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_unpack_hi,
    show AVal.int 0 = aOfI64 (Int64.ofInt 0) from rfl,
    show AVal.int 16 = aOfI64 (Int64.ofInt 16) from rfl,
    show AVal.int 255 = aOfI64 (Int64.ofInt 255) from rfl,
    show AVal.int (-1) = aOfI64 (Int64.ofInt (-1)) from rfl,
    aIn61_aOfI64 hb, aGuard, ite_true,
    aFxGe_aOfI64 b (Int64.ofInt 0) hb (fix_lit (by omega) (by omega)),
    aFxLe_aOfI64 b (Int64.ofInt 255) hb (fix_lit (by omega) (by omega)),
    aFxDiv_aOfI64 b (Int64.ofInt 16) hb (fix_lit (by omega) (by omega)) (by decide),
    aTruth_aOfBool, aOfBool_and_ite, aRet61_ite, aOfI64_ofInt_ite,
    aRet61_aOfI64 (aFx61Div_inFix61 _ _),
    aRet61_aOfI64 (fix_lit (n := -1) (by omega) (by omega)), Int64.ofInt_toInt]

/-- K-alignment bridge. -/
theorem align_k128_bridge [AValModel] {k : Int64} (hk : alienInFix61I64 k) :
    ml_ocp_mxfp_cdna4_contracts_omc_cdna4_align_k128 (aOfI64 k) = aOfI64 (alignK k) := by
  simp only [ml_ocp_mxfp_cdna4_contracts_omc_cdna4_align_k128, alignK,
    AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_cdna4_align_k128,
    show AVal.int 1 = aOfI64 (Int64.ofInt 1) from rfl,
    show AVal.int 127 = aOfI64 (Int64.ofInt 127) from rfl,
    show AVal.int 128 = aOfI64 (Int64.ofInt 128) from rfl,
    show AVal.int 1125899906842624 = aOfI64 (Int64.ofInt 1125899906842624) from rfl,
    show AVal.int (-1) = aOfI64 (Int64.ofInt (-1)) from rfl,
    aIn61_aOfI64 hk, aGuard, ite_true,
    aFxGe_aOfI64 k (Int64.ofInt 1) hk (fix_lit (by omega) (by omega)),
    aFxLe_aOfI64 k (Int64.ofInt 1125899906842624) hk (fix_lit (by omega) (by omega)),
    aFxAdd_aOfI64 k (Int64.ofInt 127) hk (fix_lit (by omega) (by omega)),
    aFxDiv_aOfI64 _ (Int64.ofInt 128) (aFx61Add_inFix61 _ _)
      (fix_lit (by omega) (by omega)) (by decide),
    aFxMul_aOfI64 _ (Int64.ofInt 128) (aFx61Div_inFix61 _ _) (fix_lit (by omega) (by omega)),
    aTruth_aOfBool, aOfBool_and_ite, aRet61_ite, aOfI64_ofInt_ite,
    aRet61_aOfI64 (aFx61Mul_inFix61 _ _),
    aRet61_aOfI64 (fix_lit (n := -1) (by omega) (by omega)), Int64.ofInt_toInt]

/-- The ceiling shape's bridge, shared by the three tile counts once the
    width is known nonzero. -/
private theorem ceil_bridge_shape [AValModel] {a b : Int64} (ha : alienInFix61I64 a)
    (hb : alienInFix61I64 b) (h0 : Ne b.toInt 0) :
    aRet61 (aFxAdd (aFxDiv (aOfI64 a) (aOfI64 b))
        (if aTruth (aFxEq (aFxMod (aOfI64 a) (aOfI64 b)) (AVal.int 0)) then AVal.int 0
         else AVal.int 1)) =
      aOfI64 (aFx61Add (aFx61Div a b)
        (Int64.ofInt (if aFx61Eq (aFx61Mod a b) (Int64.ofInt 0) then 0 else 1))) := by
  simp only [show AVal.int 0 = aOfI64 (Int64.ofInt 0) from rfl,
    show AVal.int 1 = aOfI64 (Int64.ofInt 1) from rfl,
    aFxDiv_aOfI64 a b ha hb h0, aFxMod_aOfI64 a b ha hb h0,
    aFxEq_aOfI64 _ (Int64.ofInt 0) (aFx61Mod_inFix61 _ _) (fix_lit (by omega) (by omega)),
    aTruth_aOfBool]
  by_cases hz : aFx61Eq (aFx61Mod a b) (Int64.ofInt 0) = true
  { simp only [hz, ite_true,
      aFxAdd_aOfI64 _ (Int64.ofInt 0) (aFx61Div_inFix61 _ _) (fix_lit (by omega) (by omega)),
      aRet61_aOfI64 (aFx61Add_inFix61 _ _)] }
  { simp only [hz, ite_false, Bool.false_eq_true,
      aFxAdd_aOfI64 _ (Int64.ofInt 1) (aFx61Div_inFix61 _ _) (fix_lit (by omega) (by omega)),
      aRet61_aOfI64 (aFx61Add_inFix61 _ _)] }

/-- CTA-count bridge for a nonzero tile width. -/
theorem cta_count_bridge [AValModel] {a b : Int64} (ha : alienInFix61I64 a)
    (hb : alienInFix61I64 b) (h0 : Ne b.toInt 0) :
    ml_ocp_mxfp_cdna4_contracts_omc_xattn_cta_count (aOfI64 a) (aOfI64 b) =
      aOfI64 (ctaCount a b) := by
  simp only [ml_ocp_mxfp_cdna4_contracts_omc_xattn_cta_count, ctaCount,
    AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_xattn_cta_count,
    aIn61_aOfI64 ha, aIn61_aOfI64 hb, aGuard, ite_true]
  exact ceil_bridge_shape ha hb h0

/-- Bank-index bridge for a nonzero bank count. -/
theorem lds_bank_index_bridge [AValModel] {lane sw col j banks : Int64}
    (h1 : alienInFix61I64 lane) (h2 : alienInFix61I64 sw) (h3 : alienInFix61I64 col)
    (h4 : alienInFix61I64 j) (h5 : alienInFix61I64 banks) (h0 : Ne banks.toInt 0) :
    ml_ocp_mxfp_cdna4_contracts_omc_lds_bank_index (aOfI64 lane) (aOfI64 sw) (aOfI64 col)
        (aOfI64 j) (aOfI64 banks) =
      aOfI64 (bankIndex lane sw col j banks) := by
  simp only [ml_ocp_mxfp_cdna4_contracts_omc_lds_bank_index, bankIndex,
    AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_lds_bank_index,
    aFxMul_aOfI64 lane sw h1 h2,
    aFxAdd_aOfI64 _ col (aFx61Mul_inFix61 _ _) h3,
    aFxAdd_aOfI64 _ j (aFx61Add_inFix61 _ _) h4,
    aFxMod_aOfI64 _ banks (aFx61Add_inFix61 _ _) h5 h0,
    aIn61_aOfI64 h1, aIn61_aOfI64 h2, aIn61_aOfI64 h3, aIn61_aOfI64 h4, aIn61_aOfI64 h5,
    aGuard, ite_true, aRet61_aOfI64 (aFx61Mod_inFix61 _ _)]

/-- MFMA tile bridge for a nonzero tile width. -/
theorem mfma_tiles_bridge [AValModel] {a b : Int64} (ha : alienInFix61I64 a)
    (hb : alienInFix61I64 b) (h0 : Ne b.toInt 0) :
    ml_ocp_mxfp_cdna4_contracts_omc_mfma_tiles (aOfI64 a) (aOfI64 b) =
      aOfI64 (mfmaTiles a b) := by
  simp only [ml_ocp_mxfp_cdna4_contracts_omc_mfma_tiles, mfmaTiles,
    AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_mfma_tiles,
    aIn61_aOfI64 ha, aIn61_aOfI64 hb, aGuard, ite_true]
  exact ceil_bridge_shape ha hb h0

/-- MFMA K-iteration bridge for a nonzero K tile. -/
theorem mfma_k_iters_bridge [AValModel] {a b : Int64} (ha : alienInFix61I64 a)
    (hb : alienInFix61I64 b) (h0 : Ne b.toInt 0) :
    ml_ocp_mxfp_cdna4_contracts_omc_mfma_k_iters (aOfI64 a) (aOfI64 b) =
      aOfI64 (mfmaK a b) := by
  simp only [ml_ocp_mxfp_cdna4_contracts_omc_mfma_k_iters, mfmaK,
    AlienNative.ml_ocp_mxfp_cdna4_contracts_omc_mfma_k_iters,
    aIn61_aOfI64 ha, aIn61_aOfI64 hb, aGuard, ite_true]
  exact ceil_bridge_shape ha hb h0


end OcpMxfpCdna4Proofs
