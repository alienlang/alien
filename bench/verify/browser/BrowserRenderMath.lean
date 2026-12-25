-- @alien-proof: extracted
/-
  BrowserRenderMath: universal Lean 4 theorems for the scalar rendering math and bounds kernels of
  lib/browser/render_math.aln, extracted by build/alien-lean into BrowserRenderMathExtracted.lean. That module is a proof
  mirror which never ships: the theorems are about the mirror, not about the browser code it repeats.
  Section 1: CSS number bit packing. Section 2: box sizing and min/max clamping.
  Section 3: span clipping and framebuffer byte bounds. Section 4: color, gradient and alpha blending.
  Init-only Lean 4.36.0 with no unproved step and no custom axiom; every public theorem is axiom-audited below.
-/

import AlienPrelude
import BrowserRenderMathExtracted

open AlienPrelude
open BrowserRenderMathExtracted

namespace BrowserRenderMath

set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-- Value range of an Alien fixnum. -/
def Fx (n : Int) : Prop := -1152921504606846976 <= n /\ n < 1152921504606846976

/-! ## Section 0: Fixnum operator lemmas -/

private theorem wr {n : Int} (h : Fx n) : aFxWrap n = n := by
  unfold Fx at h
  have e : Int.emod n 2305843009213693952 = n % 2305843009213693952 := rfl
  simp only [aFxWrap, aFxModVal, aFxHalf, e]
  split <;> omega

private theorem wrap_fx (n : Int) : Fx (aFxWrap n) := by
  have h0 := Int.emod_nonneg n (b := 2305843009213693952) (by omega)
  have h1 := Int.emod_lt_of_pos n (b := 2305843009213693952) (by omega)
  have e : Int.emod n 2305843009213693952 = n % 2305843009213693952 := rfl
  simp only [Fx, aFxWrap, aFxModVal, aFxHalf, e]
  split <;> omega

private theorem fx_ite {c : Prop} [Decidable c] {a b : Int} (ha : Fx a) (hb : Fx b) :
    Fx (if c then a else b) := by split <;> assumption

private theorem add_eq {a b : Int} (ha : Fx a) (hb : Fx b) (h : Fx (a + b)) : aFxAddInt a b = a + b := by
  simp only [aFxAddInt, wr ha, wr hb, wr h]

private theorem sub_eq {a b : Int} (ha : Fx a) (hb : Fx b) (h : Fx (a - b)) : aFxSubInt a b = a - b := by
  simp only [aFxSubInt, wr ha, wr hb, wr h]

private theorem mul_eq {a b : Int} (ha : Fx a) (hb : Fx b) (h : Fx (a * b)) : aFxMulInt a b = a * b := by
  simp only [aFxMulInt, wr ha, wr hb, wr h]

private theorem div_eq {a b : Int} (ha : Fx a) (hb : Fx b) (h : 0 < b) : aFxDivInt a b = a / b := by
  have hq : Fx (a / b) := by
    unfold Fx at *
    constructor
    . exact (Int.le_ediv_iff_mul_le h).mpr (Int.le_trans (Int.mul_le_mul_of_nonpos_left (by omega) (by omega)
        : -1152921504606846976 * b <= -1152921504606846976 * 1) (by omega))
    . exact (Int.ediv_lt_iff_lt_mul h).mpr (Int.lt_of_lt_of_le ha.2
        (by have := Int.mul_le_mul_of_nonneg_left (show 1 <= b by omega) (show (0:Int) <= 1152921504606846976 by omega); omega))
  simp only [aFxDivInt, wr ha, wr hb, Int.fdiv_eq_ediv_of_nonneg a (Int.le_of_lt h), wr hq]
  split
  . rename_i hz; simp only [beq_iff_eq] at hz; omega
  . rfl

private theorem shr_eq {a : Int} (k : Nat) (hk : k < 60) (ha : Fx a) : aFxShrInt a (k : Int) = a / (2 : Int) ^ k := by
  have hw : aFxWrap (k : Int) = k := wr (by unfold Fx; omega)
  have hs : (Int.emod (k : Int) 64).toNat = k := by
    show ((k : Int) % 64).toNat = k
    omega
  have hp : (0 : Int) < 2 ^ k := Int.pow_pos (by omega)
  have hq : Fx (a / (2 : Int) ^ k) := by
    unfold Fx at *
    constructor
    . exact (Int.le_ediv_iff_mul_le hp).mpr (Int.le_trans (Int.mul_le_mul_of_nonpos_left (by omega) (by omega)
        : -1152921504606846976 * (2 : Int) ^ k <= -1152921504606846976 * 1) (by omega))
    . exact (Int.ediv_lt_iff_lt_mul hp).mpr (Int.lt_of_lt_of_le ha.2
        (by have := Int.mul_le_mul_of_nonneg_left (show 1 <= (2 : Int) ^ k by omega)
              (show (0:Int) <= 1152921504606846976 by omega); omega))
  simp only [aFxShrInt, wr ha, hw, hs, Int.fdiv_eq_ediv_of_nonneg a (Int.le_of_lt hp), wr hq]

private theorem shl_wrap (a : Int) (k : Nat) (hk : k < 60) : aFxShlInt a (k : Int) = aFxWrap (a * (2 : Int) ^ k) := by
  have hw : aFxWrap (k : Int) = k := wr (by unfold Fx; omega)
  have hs : (Int.emod (k : Int) 64).toNat = k := by
    show ((k : Int) % 64).toNat = k
    omega
  have h0 : 0 <= Int.emod a 2305843009213693952 := Int.emod_nonneg a (by omega)
  have e : Int.ofNat ((Int.emod a 2305843009213693952).toNat <<< k) = Int.emod a 2305843009213693952 * (2 : Int) ^ k := by
    rw [Nat.shiftLeft_eq]
    show ((((Int.emod a 2305843009213693952).toNat * 2 ^ k : Nat)) : Int) = _
    rw [Int.natCast_mul, Int.toNat_of_nonneg h0, Int.natCast_pow]; rfl
  simp only [aFxShlInt, hw, hs, aFxModVal, e]
  have hm : Int.emod (Int.emod a 2305843009213693952 * (2 : Int) ^ k) 2305843009213693952
      = Int.emod (a * (2 : Int) ^ k) 2305843009213693952 := by
    show (a % 2305843009213693952 * (2 : Int) ^ k) % 2305843009213693952 = (a * (2 : Int) ^ k) % 2305843009213693952
    rw [Int.mul_emod, Int.emod_emod_of_dvd a (Int.dvd_refl _), <- Int.mul_emod]
  simp only [aFxWrap, aFxModVal, hm]

private theorem shl_eq {a : Int} (k : Nat) (hk : k < 60) (h : Fx (a * (2 : Int) ^ k)) :
    aFxShlInt a (k : Int) = a * (2 : Int) ^ k := by rw [shl_wrap a k hk, wr h]

private theorem emod_self {a : Int} (h0 : 0 <= a) (h1 : a < 1152921504606846976) :
    Int.emod a 2305843009213693952 = a := Int.emod_eq_of_lt h0 (by omega)

private theorem and_eq {a : Int} (k : Nat) (hk : k < 60) (h0 : 0 <= a) (h1 : a < 1152921504606846976) :
    aFxAndInt a ((2 : Int) ^ k - 1) = a % (2 : Int) ^ k := by
  have hp : (0 : Int) < 2 ^ k := Int.pow_pos (by omega)
  have hle : (2 : Nat) ^ k <= 2 ^ 59 := Nat.pow_le_pow_right (by omega) (by omega)
  have hc : ((2 ^ k : Nat) : Int) = (2 : Int) ^ k := by rw [Int.natCast_pow]; rfl
  have hb : (2 : Int) ^ k <= 576460752303423488 := by rw [<- hc]; exact Int.ofNat_le.mpr hle
  have ht : ((2 : Int) ^ k - 1).toNat = 2 ^ k - 1 := by rw [<- hc]; omega
  have hr0 := Int.emod_nonneg a (b := (2 : Int) ^ k) (by omega)
  have hr1 := Int.emod_lt_of_pos a hp
  simp only [aFxAndInt, aFxModVal, emod_self h0 h1, emod_self (show 0 <= (2 : Int) ^ k - 1 by omega) (by omega), ht,
    Nat.and_two_pow_sub_one_eq_mod]
  have e : Int.ofNat (a.toNat % 2 ^ k) = a % (2 : Int) ^ k := by
    show ((a.toNat % 2 ^ k : Nat) : Int) = _
    rw [Int.natCast_emod, Int.toNat_of_nonneg h0, hc]
  rw [e]; exact wr (by unfold Fx; omega)

/-- Bitwise or of a `k`-bit field with a value whose low `k` bits are clear is addition. -/
private theorem or_eq {a b : Int} (k : Nat) (c : Int) (h0 : 0 <= a) (h1 : a < (2 : Int) ^ k) (hc : 0 <= c)
    (hb : b = (2 : Int) ^ k * c) (hs : a + b < 1152921504606846976) : aFxOrInt a b = a + b := by
  have hp : (0 : Int) < 2 ^ k := Int.pow_pos (by omega)
  have hb0 : 0 <= b := by rw [hb]; exact Int.mul_nonneg (by omega) hc
  have hpc : ((2 ^ k : Nat) : Int) = (2 : Int) ^ k := by rw [Int.natCast_pow]; rfl
  have hbn : b.toNat = 2 ^ k * c.toNat := by
    have : ((b.toNat : Nat) : Int) = ((2 ^ k * c.toNat : Nat) : Int) := by
      rw [Int.toNat_of_nonneg hb0, Int.natCast_mul, Int.toNat_of_nonneg hc, hpc, hb]
    exact Int.ofNat.inj this
  have han : a.toNat < 2 ^ k := by
    have : ((a.toNat : Nat) : Int) < ((2 ^ k : Nat) : Int) := by rw [Int.toNat_of_nonneg h0, hpc]; exact h1
    exact Int.ofNat_lt.mp this
  have e : a.toNat ||| b.toNat = b.toNat + a.toNat := by
    rw [hbn, Nat.or_comm]; exact (Nat.two_pow_add_eq_or_of_lt han c.toNat).symm
  simp only [aFxOrInt, aFxModVal, emod_self h0 (by omega), emod_self hb0 (by omega), e]
  rw [show Int.ofNat (b.toNat + a.toNat) = a + b by
    show ((b.toNat + a.toNat : Nat) : Int) = a + b
    omega]
  exact wr (by unfold Fx; omega)

private theorem lits : aFxWrap 0 = 0 /\ aFxWrap 1 = 1 /\ aFxWrap 2 = 2 /\ aFxWrap 8 = 8 /\ aFxWrap 10 = 10 /\
    aFxWrap 255 = 255 /\ aFxWrap 16384 = 16384 /\ aFxWrap 65025 = 65025 /\ aFxWrap 65536 = 65536 /\
    aFxWrap 100000000 = 100000000 /\ aFxWrap 536870911 = 536870911 /\ aFxWrap (-536870912) = -536870912 := by decide

/-! ## Section 1: CSS number and math-expression bit packing -/

/-- Numeric value of a packed flag bit. -/
def bit (b : Bool) : Int := if b then 1 else 0

private theorem bit_range (b : Bool) : 0 <= bit b /\ bit b <= 1 := by cases b <;> decide

private theorem low_field {p : Int} (k : Nat) (m : Int) (hm : m = (2 : Int) ^ k - 1) (hk : k < 60)
    (h0 : 0 <= p) (h1 : p < 1152921504606846976) : aFxAndInt p m = p % (2 : Int) ^ k := by
  rw [hm]; exact and_eq k hk h0 h1

private theorem mid_field {p : Int} (s k : Nat) (m : Int) (hm : m = (2 : Int) ^ k - 1) (hs : s < 60) (hk : k < 60)
    (h0 : 0 <= p) (h1 : p < 1152921504606846976) :
    aFxAndInt (aFxShrInt p (s : Int)) m = p / (2 : Int) ^ s % (2 : Int) ^ k := by
  have hp : (0 : Int) < 2 ^ s := Int.pow_pos (by omega)
  have hq0 : 0 <= p / (2 : Int) ^ s := Int.ediv_nonneg h0 (Int.le_of_lt hp)
  have hq1 : p / (2 : Int) ^ s <= p := Int.ediv_le_self _ h0
  rw [shr_eq s hs (by unfold Fx; omega), hm]
  exact and_eq k hk hq0 (by omega)

private theorem pn17_pack_value {iv fv pos : Int} (neg ovf : Bool) (hiv : 0 <= iv /\ iv <= 1000000000)
    (hfv : 0 <= fv /\ fv < 131072) (hpos : 0 <= pos /\ pos < 1024) :
    browser_render_math_pn17_pack_typed iv fv neg ovf pos =
      pos + 1024 * bit ovf + 2048 * bit neg + 4096 * fv + 536870912 * iv := by
  have hs1 : aFxShlInt fv 12 = fv * 4096 := shl_eq (a := fv) 12 (by omega) (by unfold Fx; omega)
  have hs2 : aFxShlInt iv 29 = iv * 536870912 := shl_eq (a := iv) 29 (by omega) (by unfold Fx; omega)
  have o1 : aFxOrInt (fv * 4096) (iv * 536870912) = fv * 4096 + iv * 536870912 :=
    or_eq 29 iv (by omega) (by omega) hiv.1 (by omega) (by omega)
  have hn : (if _h : neg = true then (2048 : Int) else 0) = 2048 * bit neg := by cases neg <;> rfl
  have ho : (if _h : ovf = true then (1024 : Int) else 0) = 1024 * bit ovf := by cases ovf <;> rfl
  have bn := bit_range neg
  have bo := bit_range ovf
  have o2 : aFxOrInt (2048 * bit neg) (fv * 4096 + iv * 536870912) = 2048 * bit neg + (fv * 4096 + iv * 536870912) :=
    or_eq 12 (fv + iv * 131072) (by omega) (by omega) (by omega) (by omega) (by omega)
  have o3 : aFxOrInt (1024 * bit ovf) (2048 * bit neg + (fv * 4096 + iv * 536870912)) =
      1024 * bit ovf + (2048 * bit neg + (fv * 4096 + iv * 536870912)) :=
    or_eq 11 (bit neg + 2 * fv + iv * 262144) (by omega) (by omega) (by omega) (by omega) (by omega)
  have o4 : aFxOrInt pos (1024 * bit ovf + (2048 * bit neg + (fv * 4096 + iv * 536870912))) =
      pos + (1024 * bit ovf + (2048 * bit neg + (fv * 4096 + iv * 536870912))) :=
    or_eq 10 (bit ovf + 2 * bit neg + 4 * fv + iv * 524288) (by omega) (by omega) (by omega) (by omega) (by omega)
  simp only [browser_render_math_pn17_pack_typed, hs1, hs2, hn, ho, o1, o2, o3, o4]
  omega

/-- The mirrored `browser.web_v17/pk-pn` layout stays below `2^59` for every five-digit fraction that fits its 17-bit
field. -/
theorem pn17_pack_bounds {iv fv pos : Int} (neg ovf : Bool) (hiv : 0 <= iv /\ iv <= 1000000000)
    (hfv : 0 <= fv /\ fv < 131072) (hpos : 0 <= pos /\ pos < 1024) :
    0 <= browser_render_math_pn17_pack_typed iv fv neg ovf pos /\
    browser_render_math_pn17_pack_typed iv fv neg ovf pos < 576460752303423488 := by
  have bn := bit_range neg
  have bo := bit_range ovf
  rw [pn17_pack_value neg ovf hiv hfv hpos]
  exact And.intro (by omega) (by omega)

/-- Unpacking the mirrored `browser.web_v17/pk-pn` layout returns all five fields exactly. -/
theorem pn17_pack_roundtrip {iv fv pos : Int} (neg ovf : Bool) (hiv : 0 <= iv /\ iv <= 1000000000)
    (hfv : 0 <= fv /\ fv < 131072) (hpos : 0 <= pos /\ pos < 1024) :
    browser_render_math_pn17_pos_typed (browser_render_math_pn17_pack_typed iv fv neg ovf pos) = pos /\
    browser_render_math_pn17_ovf_typed (browser_render_math_pn17_pack_typed iv fv neg ovf pos) = bit ovf /\
    browser_render_math_pn17_neg_typed (browser_render_math_pn17_pack_typed iv fv neg ovf pos) = bit neg /\
    browser_render_math_pn17_fv_typed (browser_render_math_pn17_pack_typed iv fv neg ovf pos) = fv /\
    browser_render_math_pn17_iv_typed (browser_render_math_pn17_pack_typed iv fv neg ovf pos) = iv := by
  have bn := bit_range neg
  have bo := bit_range ovf
  have hb := pn17_pack_bounds neg ovf hiv hfv hpos
  have hv := pn17_pack_value neg ovf hiv hfv hpos
  generalize browser_render_math_pn17_pack_typed iv fv neg ovf pos = p at hb hv
  have hp : p < 1152921504606846976 := by omega
  have e0 : aFxAndInt p 1023 = p % 1024 := low_field 10 1023 (by decide) (by omega) hb.1 hp
  have e1 : aFxAndInt (aFxShrInt p 10) 1 = p / 1024 % 2 := mid_field 10 1 1 (by decide) (by omega) (by omega) hb.1 hp
  have e2 : aFxAndInt (aFxShrInt p 11) 1 = p / 2048 % 2 := mid_field 11 1 1 (by decide) (by omega) (by omega) hb.1 hp
  have e3 : aFxAndInt (aFxShrInt p 12) 131071 = p / 4096 % 131072 :=
    mid_field 12 17 131071 (by decide) (by omega) (by omega) hb.1 hp
  have e4 : aFxShrInt p 29 = p / 536870912 := shr_eq 29 (by omega) (by unfold Fx; omega)
  simp only [browser_render_math_pn17_pos_typed, browser_render_math_pn17_ovf_typed, browser_render_math_pn17_neg_typed,
    browser_render_math_pn17_fv_typed, browser_render_math_pn17_iv_typed, e0, e1, e2, e3, e4]
  refine And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ ?_))) <;> omega

private theorem pe_pack_value {q16 dim ops pos : Int} (hq : -34359738368 <= q16 /\ q16 <= 34359738368)
    (hd : 0 <= dim /\ dim <= 1) (ho : 0 <= ops /\ ops < 64) (hpos : 0 <= pos /\ pos < 1024) :
    browser_render_math_pe_pack_typed q16 dim ops pos =
      pos + 1024 * ops + 65536 * dim + 131072 * (q16 + 34359738368) := by
  have ha : aFxAddInt q16 34359738368 = q16 + 34359738368 :=
    add_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)
  have s1 : aFxShlInt ops 10 = ops * 1024 := shl_eq (a := ops) 10 (by omega) (by unfold Fx; omega)
  have s2 : aFxShlInt dim 16 = dim * 65536 := shl_eq (a := dim) 16 (by omega) (by unfold Fx; omega)
  have s3 : aFxShlInt (q16 + 34359738368) 17 = (q16 + 34359738368) * 131072 :=
    shl_eq (a := q16 + 34359738368) 17 (by omega) (by unfold Fx; omega)
  have o1 : aFxOrInt (dim * 65536) ((q16 + 34359738368) * 131072) = dim * 65536 + (q16 + 34359738368) * 131072 :=
    or_eq 17 (q16 + 34359738368) (by omega) (by omega) (by omega) (by omega) (by omega)
  have o2 : aFxOrInt (ops * 1024) (dim * 65536 + (q16 + 34359738368) * 131072) =
      ops * 1024 + (dim * 65536 + (q16 + 34359738368) * 131072) :=
    or_eq 16 (dim + 2 * (q16 + 34359738368)) (by omega) (by omega) (by omega) (by omega) (by omega)
  have o3 : aFxOrInt pos (ops * 1024 + (dim * 65536 + (q16 + 34359738368) * 131072)) =
      pos + (ops * 1024 + (dim * 65536 + (q16 + 34359738368) * 131072)) :=
    or_eq 10 (ops + 64 * dim + 128 * (q16 + 34359738368)) (by omega) (by omega) (by omega) (by omega) (by omega)
  simp only [browser_render_math_pe_pack_typed, ha, s1, s2, s3, o1, o2, o3]
  omega

/-- A packed CSS math expression is a nonnegative fixnum below `2^54`, so it never equals the `-1` failure code. -/
theorem pe_pack_bounds {q16 dim ops pos : Int} (hq : -34359738368 <= q16 /\ q16 <= 34359738368)
    (hd : 0 <= dim /\ dim <= 1) (ho : 0 <= ops /\ ops < 64) (hpos : 0 <= pos /\ pos < 1024) :
    0 <= browser_render_math_pe_pack_typed q16 dim ops pos /\
    browser_render_math_pe_pack_typed q16 dim ops pos < 18014398509481984 := by
  rw [pe_pack_value hq hd ho hpos]
  exact And.intro (by omega) (by omega)

/-- Unpacking a CSS math expression returns the signed Q16 value, dimension, operation count and position exactly. -/
theorem pe_pack_roundtrip {q16 dim ops pos : Int} (hq : -34359738368 <= q16 /\ q16 <= 34359738368)
    (hd : 0 <= dim /\ dim <= 1) (ho : 0 <= ops /\ ops < 64) (hpos : 0 <= pos /\ pos < 1024) :
    browser_render_math_pe_q16_typed (browser_render_math_pe_pack_typed q16 dim ops pos) = q16 /\
    browser_render_math_pe_dim_typed (browser_render_math_pe_pack_typed q16 dim ops pos) = dim /\
    browser_render_math_pe_ops_typed (browser_render_math_pe_pack_typed q16 dim ops pos) = ops /\
    browser_render_math_pe_pos_typed (browser_render_math_pe_pack_typed q16 dim ops pos) = pos := by
  have hb := pe_pack_bounds hq hd ho hpos
  have hv := pe_pack_value hq hd ho hpos
  generalize browser_render_math_pe_pack_typed q16 dim ops pos = p at hb hv
  have hp : p < 1152921504606846976 := by omega
  have e0 : aFxAndInt p 1023 = p % 1024 := low_field 10 1023 (by decide) (by omega) hb.1 hp
  have e1 : aFxAndInt (aFxShrInt p 10) 63 = p / 1024 % 64 := mid_field 10 6 63 (by decide) (by omega) (by omega) hb.1 hp
  have e2 : aFxAndInt (aFxShrInt p 16) 1 = p / 65536 % 2 := mid_field 16 1 1 (by decide) (by omega) (by omega) hb.1 hp
  have e3 : aFxShrInt p 17 = p / 131072 := shr_eq 17 (by omega) (by unfold Fx; omega)
  have e4 : aFxSubInt (p / 131072) 34359738368 = p / 131072 - 34359738368 :=
    sub_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)
  simp only [browser_render_math_pe_pos_typed, browser_render_math_pe_ops_typed, browser_render_math_pe_dim_typed,
    browser_render_math_pe_q16_typed, e0, e1, e2, e3, e4]
  refine And.intro ?_ (And.intro ?_ (And.intro ?_ ?_)) <;> omega

/-- Exact overflow threshold for the integer-digit step of `browser.web_v17/scan-num-go`:
overflow occurs iff already overflowed, `iv > 10^8`, or (`iv = 10^8` and `d > 0`), i.e. `ovf = true \/ 10 * iv + d > 10^9`. -/
theorem num_ovf_next_exact {iv d : Int} (ovf : Bool) (hiv : 0 <= iv /\ iv <= 1000000000) (hd : 0 <= d /\ d <= 9) :
    (browser_render_math_num_ovf_next_typed iv d ovf = true <->
      (ovf = true \/ iv > 100000000 \/ (iv = 100000000 /\ d > 0))) /\
    (browser_render_math_num_ovf_next_typed iv d ovf = true <-> (ovf = true \/ 10 * iv + d > 1000000000)) /\
    (browser_render_math_num_ovf_next_typed iv d ovf = false <-> (ovf = false /\ 10 * iv + d <= 1000000000)) := by
  have l0 := lits.1
  have l8e := lits.2.2.2.2.2.2.2.2.2.1
  simp only [browser_render_math_num_ovf_next_typed, l0, l8e,
    wr (show Fx iv by unfold Fx; omega), wr (show Fx d by unfold Fx; omega)]
  cases ovf <;> simp only [Bool.false_eq_true, dite_false, dite_true]
  . split
    . refine And.intro ?_ (And.intro ?_ ?_) <;> (constructor <;> intro h <;> simp_all <;> omega)
    . split
      . refine And.intro ?_ (And.intro ?_ ?_) <;> (constructor <;> intro h <;> simp_all <;> omega)
      . refine And.intro ?_ (And.intro ?_ ?_) <;> (constructor <;> intro h <;> simp_all <;> omega)
  . refine And.intro ?_ (And.intro ?_ ?_) <;> (constructor <;> intro h <;> simp_all <;> omega)

/-- The integer-digit step of the number scanner keeps the integer part in `[0, 10^9]`,
saturating to `10^9` iff `ovf = true \/ 10 * iv + d > 10^9` and returning exact `10 * iv + d` otherwise. -/
theorem num_iv_next_bounds {iv d : Int} (ovf : Bool) (hiv : 0 <= iv /\ iv <= 1000000000) (hd : 0 <= d /\ d <= 9) :
    0 <= browser_render_math_num_iv_next_typed iv d ovf /\
    browser_render_math_num_iv_next_typed iv d ovf <= 1000000000 /\
    ((ovf = true \/ 10 * iv + d > 1000000000) ->
      browser_render_math_num_ovf_next_typed iv d ovf = true /\
      browser_render_math_num_iv_next_typed iv d ovf = 1000000000) /\
    ((ovf = false /\ 10 * iv + d <= 1000000000) ->
      browser_render_math_num_ovf_next_typed iv d ovf = false /\
      browser_render_math_num_iv_next_typed iv d ovf = 10 * iv + d) := by
  have he := num_ovf_next_exact ovf hiv hd
  have m1 : aFxMulInt iv 10 = iv * 10 := mul_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)
  have m2 : aFxAddInt (iv * 10) d = iv * 10 + d := add_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)
  simp only [browser_render_math_num_iv_next_typed, m1, m2]
  cases h : browser_render_math_num_ovf_next_typed iv d ovf
  . have hf := he.2.2.mp h
    simp only [Bool.false_eq_true, dite_false]
    refine And.intro (by omega) (And.intro (by omega) (And.intro ?_ ?_))
    . intro ho; exact absurd (he.2.1.mpr ho) (by rw [h]; decide)
    . intro _; exact And.intro trivial (by omega)
  . have ht := he.2.1.mp h
    simp only [dite_true]
    refine And.intro (by omega) (And.intro (by omega) (And.intro ?_ ?_))
    . intro _; exact And.intro trivial trivial
    . intro hf; exact absurd (he.2.2.mpr hf) (by rw [h]; decide)

/-- The fraction-digit step keeps the fraction below `lim` when it starts below `lim` at digit weight `sc = lim / 10`:
`lim = 10^5` is the five-digit scanner of `browser.web_v17`, whose first digit weighs `10^4`. The digit adds exactly
`d * sc`, and the next digit weighs a tenth as much. -/
theorem num_fv_next_bounds {fv d sc lim : Int} (hl : lim <= 100000) (hfv : 0 <= fv) (hlt : fv < lim) (hsc : 0 <= sc)
    (hd : 0 <= d /\ d <= 9) (hinv : 0 < sc -> fv + 10 * sc <= lim) :
    0 <= browser_render_math_num_fv_next_typed fv d sc /\
    browser_render_math_num_fv_next_typed fv d sc < lim /\
    0 <= browser_render_math_num_sc_next_typed sc /\
    (0 < browser_render_math_num_sc_next_typed sc ->
      browser_render_math_num_fv_next_typed fv d sc + 10 * browser_render_math_num_sc_next_typed sc <= lim) /\
    browser_render_math_num_fv_next_typed fv d sc = fv + d * sc /\
    browser_render_math_num_sc_next_typed sc = sc / 10 := by
  have l0 := lits.1
  by_cases hs : 0 < sc
  . have hi := hinv hs
    have hds : 0 <= d * sc /\ d * sc <= 9 * sc :=
      And.intro (Int.mul_nonneg hd.1 hsc) (Int.mul_le_mul_of_nonneg_right hd.2 hsc)
    have m1 : aFxMulInt d sc = d * sc := mul_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)
    have m2 : aFxAddInt fv (d * sc) = fv + d * sc := add_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)
    have m3 : aFxDivInt sc 10 = sc / 10 := div_eq (by unfold Fx; omega) (by unfold Fx; omega) (by omega)
    simp only [browser_render_math_num_fv_next_typed, browser_render_math_num_sc_next_typed, m1, m2, m3, l0,
      wr (show Fx sc by unfold Fx; omega), gt_iff_lt, hs, dite_true]
    generalize d * sc = q at *
    refine And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ ?_)))) <;> first | trivial | omega
  . have hz : sc = 0 := by omega
    subst hz
    simp only [browser_render_math_num_fv_next_typed, browser_render_math_num_sc_next_typed, l0, gt_iff_lt,
      Int.lt_irrefl, dite_false]
    refine And.intro hfv (And.intro hlt (And.intro (by omega) (And.intro (by omega)
      (And.intro (by omega) (by decide)))))

/-! ## Section 2: CSS box sizing and min/max clamping -/

private theorem max2_eq {a b : Int} (ha : Fx a) (hb : Fx b) :
    browser_render_math_max2_typed a b = if b < a then a else b := by
  simp only [browser_render_math_max2_typed, wr ha, wr hb, gt_iff_lt, dite_eq_ite]

private theorem min2_eq {a b : Int} (ha : Fx a) (hb : Fx b) :
    browser_render_math_min2_typed a b = if a < b then a else b := by
  simp only [browser_render_math_min2_typed, wr ha, wr hb, dite_eq_ite]

private theorem pos0_eq {v : Int} (h : Fx v) : browser_render_math_pos0_typed v = if 0 < v then v else 0 := by
  simp only [browser_render_math_pos0_typed, wr h, lits.1, gt_iff_lt, dite_eq_ite]

private theorem fx0 : Fx 0 := by unfold Fx; omega

private theorem max2_fx {a b : Int} (ha : Fx a) (hb : Fx b) : Fx (browser_render_math_max2_typed a b) := by
  rw [max2_eq ha hb]; exact fx_ite ha hb
private theorem min2_fx {a b : Int} (ha : Fx a) (hb : Fx b) : Fx (browser_render_math_min2_typed a b) := by
  rw [min2_eq ha hb]; exact fx_ite ha hb
private theorem pos0_fx {v : Int} (h : Fx v) : Fx (browser_render_math_pos0_typed v) := by
  rw [pos0_eq h]; exact fx_ite h fx0
private theorem adj_fx {x : Int} (bb : Bool) (pad : Int) (hx : Fx x) : Fx (browser_render_math_adj_box_typed bb x pad) := by
  cases bb
  . exact hx
  . exact pos0_fx (wrap_fx _)
private theorem pct_fx (a p : Int) : Fx (browser_render_math_pct_typed a p) := by
  simp only [browser_render_math_pct_typed, aFxDivInt]
  split
  . exact fx0
  . exact wrap_fx _

/-- A nonnegative specified length stays nonnegative after `box-sizing` adjustment, for every fixnum padding. -/
theorem adj_box_nonneg {x : Int} (bb : Bool) (pad : Int) (hx : Fx x) (h0 : 0 <= x) :
    0 <= browser_render_math_adj_box_typed bb x pad := by
  cases bb
  . exact h0
  . show 0 <= browser_render_math_pos0_typed (aFxWrap (aFxWrap x - aFxWrap pad))
    rw [pos0_eq (wrap_fx _)]
    split <;> omega

/-- `content-box` and `border-box` agree: the border-box extent of content `x` adjusts back to exactly `x`. Any
content width, negative ones included, is kept as is, and a border-box width loses exactly its padding, down to zero. -/
theorem box_sizing_roundtrip {x pad : Int} (hx : 0 <= x) (hp : 0 <= pad) (hs : x + pad < 1152921504606846976) :
    browser_render_math_adj_box_typed true (browser_render_math_add_box_typed false x pad) pad = x /\
    (forall y : Int, browser_render_math_adj_box_typed false y pad = y) /\
    (forall y : Int, Fx y -> Fx (y - pad) -> browser_render_math_adj_box_typed true y pad = max 0 (y - pad)) := by
  have a : aFxAddInt x pad = x + pad := add_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)
  have b : aFxSubInt (x + pad) pad = x := by
    rw [sub_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)]; omega
  refine And.intro ?_ (And.intro (fun _ => rfl) ?_)
  . show browser_render_math_pos0_typed (aFxSubInt (aFxAddInt x pad) pad) = x
    rw [a, b, pos0_eq (by unfold Fx; omega)]
    split <;> omega
  . intro y hy hd
    show browser_render_math_pos0_typed (aFxSubInt y pad) = max 0 (y - pad)
    rw [sub_eq hy (by unfold Fx; omega) hd, pos0_eq hd]
    split <;> omega

/-- The border-box extent is never smaller than padding plus border, in either `box-sizing` mode: it is `max pad x`
for a border-box width and `x + pad` for a content width. -/
theorem add_box_covers_padding {x pad : Int} (bb : Bool) (hx : 0 <= x) (hp : 0 <= pad) (hs : x + pad < 1152921504606846976) :
    pad <= browser_render_math_add_box_typed bb x pad /\
    browser_render_math_add_box_typed bb x pad = if bb then max pad x else x + pad := by
  cases bb
  . show pad <= aFxAddInt x pad /\ aFxAddInt x pad = x + pad
    rw [add_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)]; omega
  . show pad <= browser_render_math_max2_typed pad x /\ browser_render_math_max2_typed pad x = max pad x
    rw [max2_eq (by unfold Fx; omega) (by unfold Fx; omega)]
    split <;> omega

/-- Fixnum closure of `clamp-b`: applying either the `max-width` (`m = true`) or `min-width` (`m = false`) clamp preserves `Fx`. -/
private theorem clamp_b_fx {padh cap r p w : Int} (bb m : Bool) (hr : Fx r) (hw : Fx w) :
    Fx (browser_render_math_clamp_b_typed bb padh cap r p m w) := by
  have ha := adj_fx bb padh hr
  have hc := adj_fx bb padh (pct_fx cap p)
  unfold browser_render_math_clamp_b_typed
  dsimp only
  cases m <;> simp only [Bool.false_eq_true, dite_true, dite_false] <;> repeat' split
  all_goals first
    | exact hw
    | exact max2_fx (max2_fx hw ha) hc
    | exact min2_fx (min2_fx hw ha) hc
    | exact max2_fx hw ha
    | exact min2_fx hw ha
    | exact max2_fx hw hc
    | exact min2_fx hw hc

private theorem clamp_b_min_eq {padh cap r p w : Int} (bb : Bool) (hr : Fx r) (hp : Fx p) :
    browser_render_math_clamp_b_typed bb padh cap r p false w =
      if 0 < p then browser_render_math_max2_typed
          (if 0 <= r then browser_render_math_max2_typed w (browser_render_math_adj_box_typed bb r padh) else w)
          (browser_render_math_adj_box_typed bb (browser_render_math_pct_typed cap p) padh)
      else (if 0 <= r then browser_render_math_max2_typed w (browser_render_math_adj_box_typed bb r padh) else w) := by
  unfold browser_render_math_clamp_b_typed
  simp only [wr hr, wr hp, lits.1, Bool.false_eq_true, dite_eq_ite, ite_false, ge_iff_le, gt_iff_lt]

private theorem clamp_b_max_eq {padh cap r p w : Int} (bb : Bool) (hr : Fx r) (hp : Fx p) :
    browser_render_math_clamp_b_typed bb padh cap r p true w =
      if 0 < p then browser_render_math_min2_typed
          (if 0 <= r then browser_render_math_min2_typed w (browser_render_math_adj_box_typed bb r padh) else w)
          (browser_render_math_adj_box_typed bb (browser_render_math_pct_typed cap p) padh)
      else (if 0 <= r then browser_render_math_min2_typed w (browser_render_math_adj_box_typed bb r padh) else w) := by
  unfold browser_render_math_clamp_b_typed
  simp only [wr hr, wr hp, lits.1, dite_eq_ite, ite_true, ge_iff_le, gt_iff_lt]

/-- Mirrored width clamp: a pixel `min-width` is honored for every other fixnum input, in both `box-sizing` modes. -/
theorem clamp_content_ge_min_px {padh cap mnw mnp mxw mxp w : Int} (bb : Bool) (hmnw : Fx mnw) (hmnp : Fx mnp)
    (hmxw : Fx mxw) (hmxp : Fx mxp) (hw : Fx w) (h : 0 <= mnw) :
    browser_render_math_adj_box_typed bb mnw padh <=
      browser_render_math_clamp_content_typed bb padh cap mnw mnp mxw mxp w := by
  have hi := clamp_b_fx (padh := padh) (cap := cap) (p := mxp) bb true hmxw hw
  have ha := adj_fx bb padh hmnw
  have hc := adj_fx bb padh (pct_fx cap mnp)
  simp only [browser_render_math_clamp_content_typed]
  rw [clamp_b_min_eq bb hmnw hmnp]
  generalize browser_render_math_clamp_b_typed bb padh cap mxw mxp true w = v at *
  generalize browser_render_math_adj_box_typed bb mnw padh = a at *
  generalize browser_render_math_adj_box_typed bb (browser_render_math_pct_typed cap mnp) padh = c at *
  simp only [h, ite_true]
  rw [max2_eq hi ha, max2_eq (fx_ite hi ha) hc]
  (repeat' split) <;> omega

private theorem pct_exact {a p : Int} (ha : 0 <= a) (hp : 0 <= p) (h : a * p < 1152921504606846976) (hfa : Fx a)
    (hfp : Fx p) : browser_render_math_pct_typed a p = (a * p) / 100 := by
  have h0 := Int.mul_nonneg ha hp
  simp only [browser_render_math_pct_typed]
  rw [mul_eq hfa hfp (by unfold Fx; omega), div_eq (by unfold Fx; omega) (by unfold Fx; omega) (by omega)]

/-- Mirrored width clamp: a percentage `min-width` with representable product `cap * mnp` is honored against the
exact mathematical percentage `(cap * mnp) / 100`, in both `box-sizing` modes. -/
theorem clamp_content_ge_min_pct {padh cap mnw mnp mxw mxp w : Int} (bb : Bool) (hmnw : Fx mnw) (hmnp : Fx mnp)
    (hmxw : Fx mxw) (hmxp : Fx mxp) (hw : Fx w) (hcap : Fx cap) (hc0 : 0 <= cap) (h : 0 < mnp)
    (hmul : cap * mnp < 1152921504606846976) :
    browser_render_math_adj_box_typed bb ((cap * mnp) / 100) padh <=
      browser_render_math_clamp_content_typed bb padh cap mnw mnp mxw mxp w := by
  have hi := clamp_b_fx (padh := padh) (cap := cap) (p := mxp) bb true hmxw hw
  have ha := adj_fx bb padh hmnw
  have hc := adj_fx bb padh (pct_fx cap mnp)
  have hp := pct_exact hc0 (by omega) hmul hcap hmnp
  simp only [browser_render_math_clamp_content_typed]
  rw [clamp_b_min_eq bb hmnw hmnp]
  rw [hp] at hc |-
  generalize browser_render_math_clamp_b_typed bb padh cap mxw mxp true w = v at *
  generalize browser_render_math_adj_box_typed bb mnw padh = a at *
  generalize browser_render_math_adj_box_typed bb ((cap * mnp) / 100) padh = c at *
  simp only [h, ite_true]
  rw [max2_eq hi ha, max2_eq (fx_ite (fx_ite hi ha) hi) hc]
  (repeat' split) <;> omega

/-- Mirrored width clamp: a pixel `max-width` is honored whenever every active `min-width` (px or %) does not exceed
it. -/
theorem clamp_content_le_max_px {padh cap mnw mnp mxw mxp w : Int} (bb : Bool) (hmnw : Fx mnw) (hmnp : Fx mnp)
    (hmxw : Fx mxw) (hmxp : Fx mxp) (hw : Fx w) (hcap : Fx cap) (hc0 : 0 <= cap) (hmx : 0 <= mxw)
    (hmul : 0 < mnp -> cap * mnp < 1152921504606846976)
    (hmn_px : 0 <= mnw -> browser_render_math_adj_box_typed bb mnw padh <= browser_render_math_adj_box_typed bb mxw padh)
    (hmn_pct : 0 < mnp -> browser_render_math_adj_box_typed bb ((cap * mnp) / 100) padh <=
      browser_render_math_adj_box_typed bb mxw padh) :
    browser_render_math_clamp_content_typed bb padh cap mnw mnp mxw mxp w <=
      browser_render_math_adj_box_typed bb mxw padh := by
  have ha := adj_fx bb padh hmnw
  have hb := adj_fx bb padh hmxw
  have hc := adj_fx bb padh (pct_fx cap mnp)
  have hd := adj_fx bb padh (pct_fx cap mxp)
  have hi := clamp_b_fx (padh := padh) (cap := cap) (p := mxp) bb true hmxw hw
  have hle : browser_render_math_clamp_b_typed bb padh cap mxw mxp true w <=
      browser_render_math_adj_box_typed bb mxw padh := by
    rw [clamp_b_max_eq bb hmxw hmxp]
    simp only [hmx, ite_true]
    generalize browser_render_math_adj_box_typed bb mxw padh = b at *
    generalize browser_render_math_adj_box_typed bb (browser_render_math_pct_typed cap mxp) padh = d at *
    rw [min2_eq hw hb, min2_eq (fx_ite hw hb) hd]
    (repeat' split) <;> omega
  have hpc : 0 < mnp -> browser_render_math_adj_box_typed bb (browser_render_math_pct_typed cap mnp) padh <=
      browser_render_math_adj_box_typed bb mxw padh := fun hp => by
    rw [pct_exact hc0 (by omega) (hmul hp) hcap hmnp]; exact hmn_pct hp
  simp only [browser_render_math_clamp_content_typed]
  rw [clamp_b_min_eq bb hmnw hmnp]
  generalize browser_render_math_clamp_b_typed bb padh cap mxw mxp true w = v at *
  generalize browser_render_math_adj_box_typed bb mnw padh = a at *
  generalize browser_render_math_adj_box_typed bb mxw padh = b at *
  generalize browser_render_math_adj_box_typed bb (browser_render_math_pct_typed cap mnp) padh = c at *
  rw [max2_eq hi ha, max2_eq (fx_ite (fx_ite hi ha) hi) hc]
  (repeat' split) <;> omega

/-- Mirrored width clamp: a percentage `max-width` (with representable `cap * mxp`) is honored whenever every active
`min-width` (px or %) does not exceed `(cap * mxp) / 100`. -/
theorem clamp_content_le_max_pct {padh cap mnw mnp mxw mxp w : Int} (bb : Bool) (hmnw : Fx mnw) (hmnp : Fx mnp)
    (hmxw : Fx mxw) (hmxp : Fx mxp) (hw : Fx w) (hcap : Fx cap) (hc0 : 0 <= cap) (hmx : 0 < mxp)
    (hmxmul : cap * mxp < 1152921504606846976)
    (hmnmul : 0 < mnp -> cap * mnp < 1152921504606846976)
    (hmn_px : 0 <= mnw -> browser_render_math_adj_box_typed bb mnw padh <=
      browser_render_math_adj_box_typed bb ((cap * mxp) / 100) padh)
    (hmn_pct : 0 < mnp -> browser_render_math_adj_box_typed bb ((cap * mnp) / 100) padh <=
      browser_render_math_adj_box_typed bb ((cap * mxp) / 100) padh) :
    browser_render_math_clamp_content_typed bb padh cap mnw mnp mxw mxp w <=
      browser_render_math_adj_box_typed bb ((cap * mxp) / 100) padh := by
  have ha := adj_fx bb padh hmnw
  have hb := adj_fx bb padh hmxw
  have hc := adj_fx bb padh (pct_fx cap mnp)
  have hd := adj_fx bb padh (pct_fx cap mxp)
  have hi := clamp_b_fx (padh := padh) (cap := cap) (p := mxp) bb true hmxw hw
  have hpx := pct_exact hc0 (by omega) hmxmul hcap hmxp
  have hle : browser_render_math_clamp_b_typed bb padh cap mxw mxp true w <=
      browser_render_math_adj_box_typed bb ((cap * mxp) / 100) padh := by
    rw [clamp_b_max_eq bb hmxw hmxp]
    rw [hpx] at hd |-
    simp only [hmx, ite_true]
    generalize browser_render_math_adj_box_typed bb mxw padh = b at *
    generalize browser_render_math_adj_box_typed bb ((cap * mxp) / 100) padh = d at *
    rw [min2_eq hw hb, min2_eq (fx_ite (fx_ite hw hb) hw) hd]
    (repeat' split) <;> omega
  have hpc : 0 < mnp -> browser_render_math_adj_box_typed bb (browser_render_math_pct_typed cap mnp) padh <=
      browser_render_math_adj_box_typed bb ((cap * mxp) / 100) padh := fun hp => by
    rw [pct_exact hc0 (by omega) (hmnmul hp) hcap hmnp]; exact hmn_pct hp
  simp only [browser_render_math_clamp_content_typed]
  rw [clamp_b_min_eq bb hmnw hmnp]
  generalize browser_render_math_clamp_b_typed bb padh cap mxw mxp true w = v at *
  generalize browser_render_math_adj_box_typed bb mnw padh = a at *
  generalize browser_render_math_adj_box_typed bb ((cap * mxp) / 100) padh = d at *
  generalize browser_render_math_adj_box_typed bb (browser_render_math_pct_typed cap mnp) padh = c at *
  rw [max2_eq hi ha, max2_eq (fx_ite (fx_ite hi ha) hi) hc]
  (repeat' split) <;> omega

/-- Mirrored width clamp: when pixel `min-width` exceeds pixel `max-width`, the result is exactly the adjusted
`min-width`. -/
theorem clamp_content_min_beats_max {padh cap mnw mnp mxw mxp w : Int} (bb : Bool) (hmnw : Fx mnw) (hmnp : Fx mnp)
    (hmxw : Fx mxw) (hmxp : Fx mxp) (hw : Fx w) (h0 : 0 <= mxw) (h1 : 0 <= mnw) (hp1 : mnp <= 0) (hp2 : mxp <= 0)
    (h : browser_render_math_adj_box_typed bb mxw padh <= browser_render_math_adj_box_typed bb mnw padh) :
    browser_render_math_clamp_content_typed bb padh cap mnw mnp mxw mxp w =
      browser_render_math_adj_box_typed bb mnw padh := by
  have ha := adj_fx bb padh hmnw
  have hb := adj_fx bb padh hmxw
  simp only [browser_render_math_clamp_content_typed]
  rw [clamp_b_min_eq bb hmnw hmnp, clamp_b_max_eq bb hmxw hmxp]
  simp only [show Not (0 < mnp) by omega, show Not (0 < mxp) by omega, h0, h1, ite_true, ite_false]
  generalize browser_render_math_adj_box_typed bb mnw padh = a at *
  generalize browser_render_math_adj_box_typed bb mxw padh = b at *
  rw [min2_eq hw hb, max2_eq (fx_ite hw hb) ha]
  (repeat' split) <;> omega

private theorem pct_nonneg {a p : Int} (ha : 0 <= a) (hp : 0 <= p) (h : a * p < 1152921504606846976) (hfa : Fx a)
    (hfp : Fx p) : 0 <= browser_render_math_pct_typed a p := by
  have h0 := Int.mul_nonneg ha hp
  simp only [browser_render_math_pct_typed]
  rw [mul_eq hfa hfp (by unfold Fx; omega), div_eq (by unfold Fx; omega) (by unfold Fx; omega) (by omega)]
  exact Int.ediv_nonneg h0 (by omega)

/-- Mirrored width clamp: a nonnegative width stays nonnegative under any mix of absent, pixel and percentage
constraints. -/
theorem clamp_content_nonneg {padh cap mnw mnp mxw mxp w : Int} (bb : Bool) (hmnw : Fx mnw) (hmnp : Fx mnp)
    (hmxw : Fx mxw) (hmxp : Fx mxp) (hw : Fx w) (hcap : Fx cap) (h0 : 0 <= w) (hc0 : 0 <= cap)
    (hm : 0 < mxp -> cap * mxp < 1152921504606846976) :
    0 <= browser_render_math_clamp_content_typed bb padh cap mnw mnp mxw mxp w := by
  have hi := clamp_b_fx (padh := padh) (cap := cap) (p := mxp) bb true hmxw hw
  have ha := adj_fx bb padh hmnw
  have hc := adj_fx bb padh (pct_fx cap mnp)
  have hb := adj_fx bb padh hmxw
  have hd := adj_fx bb padh (pct_fx cap mxp)
  have hin : 0 <= browser_render_math_clamp_b_typed bb padh cap mxw mxp true w := by
    have hb0 : 0 <= mxw -> 0 <= browser_render_math_adj_box_typed bb mxw padh := adj_box_nonneg bb padh hmxw
    have hd0 : 0 < mxp -> 0 <= browser_render_math_adj_box_typed bb (browser_render_math_pct_typed cap mxp) padh :=
      fun hp => adj_box_nonneg bb padh (pct_fx cap mxp) (pct_nonneg hc0 (by omega) (hm hp) hcap hmxp)
    rw [clamp_b_max_eq bb hmxw hmxp]
    generalize browser_render_math_adj_box_typed bb mxw padh = b at *
    generalize browser_render_math_adj_box_typed bb (browser_render_math_pct_typed cap mxp) padh = d at *
    rw [min2_eq hw hb, min2_eq (fx_ite (fx_ite hw hb) hw) hd]
    (repeat' split) <;> omega
  simp only [browser_render_math_clamp_content_typed]
  rw [clamp_b_min_eq bb hmnw hmnp]
  generalize browser_render_math_clamp_b_typed bb padh cap mxw mxp true w = v at *
  generalize browser_render_math_adj_box_typed bb mnw padh = a at *
  generalize browser_render_math_adj_box_typed bb (browser_render_math_pct_typed cap mnp) padh = c at *
  rw [max2_eq hi ha, max2_eq (fx_ite (fx_ite hi ha) hi) hc]
  (repeat' split) <;> omega

/-- Mirrored width clamp, exactly: the smallest of the width and every active maximum, then the largest of that and
every active minimum. A pixel bound is active from zero up and a percentage bound above zero. -/
theorem clamp_content_exact {padh cap mnw mnp mxw mxp w : Int} (bb : Bool) (hmnw : Fx mnw) (hmnp : Fx mnp)
    (hmxw : Fx mxw) (hmxp : Fx mxp) (hw : Fx w) :
    browser_render_math_clamp_content_typed bb padh cap mnw mnp mxw mxp w =
      max (max (min (min w (if 0 <= mxw then browser_render_math_adj_box_typed bb mxw padh else w))
            (if 0 < mxp then browser_render_math_adj_box_typed bb (browser_render_math_pct_typed cap mxp) padh else w))
          (if 0 <= mnw then browser_render_math_adj_box_typed bb mnw padh else -1152921504606846976))
        (if 0 < mnp then browser_render_math_adj_box_typed bb (browser_render_math_pct_typed cap mnp) padh
          else -1152921504606846976) := by
  have ha := adj_fx bb padh hmnw
  have hc := adj_fx bb padh (pct_fx cap mnp)
  have hb := adj_fx bb padh hmxw
  have hd := adj_fx bb padh (pct_fx cap mxp)
  have hi := clamp_b_fx (padh := padh) (cap := cap) (p := mxp) bb true hmxw hw
  have hin : browser_render_math_clamp_b_typed bb padh cap mxw mxp true w =
      min (min w (if 0 <= mxw then browser_render_math_adj_box_typed bb mxw padh else w))
        (if 0 < mxp then browser_render_math_adj_box_typed bb (browser_render_math_pct_typed cap mxp) padh else w) := by
    rw [clamp_b_max_eq bb hmxw hmxp]
    generalize browser_render_math_adj_box_typed bb mxw padh = b at *
    generalize browser_render_math_adj_box_typed bb (browser_render_math_pct_typed cap mxp) padh = d at *
    rw [min2_eq hw hb, min2_eq (fx_ite (fx_ite hw hb) hw) hd]
    (repeat' split) <;> omega
  simp only [browser_render_math_clamp_content_typed]
  rw [<- hin, clamp_b_min_eq bb hmnw hmnp]
  generalize browser_render_math_clamp_b_typed bb padh cap mxw mxp true w = v at *
  generalize browser_render_math_adj_box_typed bb mnw padh = a at *
  generalize browser_render_math_adj_box_typed bb (browser_render_math_pct_typed cap mnp) padh = c at *
  rw [max2_eq hi ha, max2_eq (fx_ite (fx_ite hi ha) hi) hc]
  unfold Fx at hi
  (repeat' split) <;> omega

/-- Mirrored width clamp: a width that already meets every active constraint is returned unchanged. -/
theorem clamp_content_inside_id {padh cap mnw mnp mxw mxp w : Int} (bb : Bool) (hmnw : Fx mnw) (hmnp : Fx mnp)
    (hmxw : Fx mxw) (hmxp : Fx mxp) (hw : Fx w)
    (h1 : 0 <= mnw -> browser_render_math_adj_box_typed bb mnw padh <= w)
    (h2 : 0 < mnp -> browser_render_math_adj_box_typed bb (browser_render_math_pct_typed cap mnp) padh <= w)
    (h3 : 0 <= mxw -> w <= browser_render_math_adj_box_typed bb mxw padh)
    (h4 : 0 < mxp -> w <= browser_render_math_adj_box_typed bb (browser_render_math_pct_typed cap mxp) padh) :
    browser_render_math_clamp_content_typed bb padh cap mnw mnp mxw mxp w = w := by
  have ha := adj_fx bb padh hmnw
  have hc := adj_fx bb padh (pct_fx cap mnp)
  have hb := adj_fx bb padh hmxw
  have hd := adj_fx bb padh (pct_fx cap mxp)
  have hin : browser_render_math_clamp_b_typed bb padh cap mxw mxp true w = w := by
    rw [clamp_b_max_eq bb hmxw hmxp]
    generalize browser_render_math_adj_box_typed bb mxw padh = b at *
    generalize browser_render_math_adj_box_typed bb (browser_render_math_pct_typed cap mxp) padh = d at *
    rw [min2_eq hw hb, min2_eq (fx_ite (fx_ite hw hb) hw) hd]
    (repeat' split) <;> omega
  simp only [browser_render_math_clamp_content_typed]
  rw [hin, clamp_b_min_eq bb hmnw hmnp]
  generalize browser_render_math_adj_box_typed bb mnw padh = a at *
  generalize browser_render_math_adj_box_typed bb (browser_render_math_pct_typed cap mnp) padh = c at *
  rw [max2_eq hw ha, max2_eq (fx_ite (fx_ite hw ha) hw) hc]
  (repeat' split) <;> omega

/-! ## Section 3: Span clipping and framebuffer byte bounds -/

private theorem clamp_px_eq {v lo hi : Int} (hv : Fx v) (hl : Fx lo) (hh : Fx hi) :
    browser_render_math_clamp_px_typed v lo hi = if v < lo then lo else if hi < v then hi else v := by
  simp only [browser_render_math_clamp_px_typed, wr hv, wr hl, wr hh, gt_iff_lt, dite_eq_ite]

private theorem q4c_eq {v : Int} (hv : Fx v) :
    browser_render_math_q4c_typed v = if v < -536870912 then -536870912 else if 536870911 < v then 536870911 else v := by
  simp only [browser_render_math_q4c_typed, wr hv, lits.2.2.2.2.2.2.2.2.2.2.1, lits.2.2.2.2.2.2.2.2.2.2.2, gt_iff_lt,
    dite_eq_ite]

/-- The saturated far edge equals the exact sum `v + d` clamped to `[-2^29, 2^29 - 1]`, for every pair of fixnums. -/
theorem q4_end_exact {v d : Int} (hv : Fx v) (hd : Fx d) :
    browser_render_math_q4_end_typed v d = max (-536870912) (min 536870911 (v + d)) := by
  have l0 := lits.1
  have lp := lits.2.2.2.2.2.2.2.2.2.2.1
  have ln := lits.2.2.2.2.2.2.2.2.2.2.2
  have small : Fx (v + d) -> browser_render_math_q4c_typed (aFxAddInt v d) = max (-536870912) (min 536870911 (v + d)) := by
    intro h
    rw [add_eq hv hd h, q4c_eq h]
    (repeat' split) <;> omega
  unfold browser_render_math_q4_end_typed
  simp only [wr hv, wr hd, l0, lp, ln, dite_eq_ite, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]
  unfold Fx at hv hd
  repeat' split
  all_goals first
    | exact small (by unfold Fx; omega)
    | omega

private theorem q4_end_fx {v d : Int} (hv : Fx v) (hd : Fx d) : Fx (browser_render_math_q4_end_typed v d) := by
  rw [q4_end_exact hv hd]; unfold Fx; omega

private theorem clip_eq {x d c0 c1 : Int} (hx : Fx x) (hd : Fx d) (h0 : Fx c0) (h1 : Fx c1) :
    browser_render_math_clip_lo_typed x c0 c1 = (if x < c0 then c0 else if c1 < x then c1 else x) /\
    browser_render_math_clip_hi_typed x d c0 c1 =
      (if max (-536870912) (min 536870911 (x + d)) < browser_render_math_clip_lo_typed x c0 c1
        then browser_render_math_clip_lo_typed x c0 c1
        else if c1 < max (-536870912) (min 536870911 (x + d)) then c1 else max (-536870912) (min 536870911 (x + d))) := by
  have e : browser_render_math_clip_lo_typed x c0 c1 = (if x < c0 then c0 else if c1 < x then c1 else x) :=
    clamp_px_eq hx h0 h1
  have hl : Fx (browser_render_math_clip_lo_typed x c0 c1) := by rw [e]; exact fx_ite h0 (fx_ite h1 hx)
  refine And.intro e ?_
  show browser_render_math_clamp_px_typed (browser_render_math_q4_end_typed x d)
    (browser_render_math_clip_lo_typed x c0 c1) c1 = _
  rw [clamp_px_eq (q4_end_fx hx hd) hl h1, q4_end_exact hx hd]

/-- Every clipped span is ordered and stays inside both its clip and the framebuffer: `0 <= c0 <= lo <= hi <= c1 <= w`. -/
theorem clip_span_bounds {x d c0 c1 w : Int} (hx : Fx x) (hd : Fx d) (hw : Fx w) (h0 : 0 <= c0) (h1 : c0 <= c1) (h2 : c1 <= w) :
    0 <= browser_render_math_clip_lo_typed x c0 c1 /\
    c0 <= browser_render_math_clip_lo_typed x c0 c1 /\
    browser_render_math_clip_lo_typed x c0 c1 <= browser_render_math_clip_hi_typed x d c0 c1 /\
    browser_render_math_clip_hi_typed x d c0 c1 <= c1 /\
    browser_render_math_clip_hi_typed x d c0 c1 <= w := by
  have e := clip_eq hx hd (show Fx c0 by unfold Fx at *; omega) (show Fx c1 by unfold Fx at *; omega)
  have a := e.1
  have b := e.2
  generalize browser_render_math_clip_lo_typed x c0 c1 = lo at *
  generalize browser_render_math_clip_hi_typed x d c0 c1 = hi at *
  have a1 : c0 <= lo /\ lo <= c1 := by
    rw [a]; (repeat' split) <;> omega
  have b1 : lo <= hi /\ hi <= c1 := by
    rw [b]; (repeat' split) <;> omega
  refine And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ ?_))) <;> omega

/-- Clipping never invents pixels: every visible coordinate lies inside the unclipped span `[x, x+d)`. -/
theorem clip_span_sound {x d c0 c1 px : Int} (hx : Fx x) (hd : Fx d) (hc : Fx c1) (h0 : 0 <= c0) (h1 : c0 <= c1)
    (hp : browser_render_math_clip_lo_typed x c0 c1 <= px /\ px < browser_render_math_clip_hi_typed x d c0 c1) :
    x <= px /\ px < x + d := by
  have e := clip_eq hx hd (show Fx c0 by unfold Fx at *; omega) hc
  have a := e.1
  have b := e.2
  generalize browser_render_math_clip_lo_typed x c0 c1 = lo at *
  generalize browser_render_math_clip_hi_typed x d c0 c1 = hi at *
  revert b; revert a
  repeat' split
  all_goals intro a b; omega

/-- Clipping never drops pixels: every coordinate of `[x, x+d)` inside the clip and below the Q4 limit stays visible. -/
theorem clip_span_complete {x d c0 c1 px : Int} (hx : Fx x) (hd : Fx d) (hc : Fx c1) (h0 : 0 <= c0) (h1 : c0 <= c1)
    (hq : px < 536870911) (hp : c0 <= px /\ px < c1) (hs : x <= px /\ px < x + d) :
    browser_render_math_clip_lo_typed x c0 c1 <= px /\ px < browser_render_math_clip_hi_typed x d c0 c1 := by
  have e := clip_eq hx hd (show Fx c0 by unfold Fx at *; omega) hc
  have a := e.1
  have b := e.2
  generalize browser_render_math_clip_lo_typed x c0 c1 = lo at *
  generalize browser_render_math_clip_hi_typed x d c0 c1 = hi at *
  revert b; revert a
  repeat' split
  all_goals intro a b; omega

/-- A zero-width clip, a non-positive extent or a span that lies wholly beside the clip yields an empty span. -/
theorem clip_span_empty {x d c0 c1 : Int} (hx : Fx x) (hd : Fx d) (hc : Fx c1) (h0 : 0 <= c0) (h1 : c0 <= c1)
    (he : c0 = c1 \/ d <= 0 \/ x + d <= c0 \/ c1 <= x) :
    browser_render_math_clip_hi_typed x d c0 c1 = browser_render_math_clip_lo_typed x c0 c1 := by
  have e := clip_eq hx hd (show Fx c0 by unfold Fx at *; omega) hc
  have a := e.1
  have b := e.2
  generalize browser_render_math_clip_lo_typed x c0 c1 = lo at *
  generalize browser_render_math_clip_hi_typed x d c0 c1 = hi at *
  revert b; revert a
  repeat' split
  all_goals intro a b; omega

/-- Q4 to pixel floor rounding (`browser.paint_fx/blit-bitmap-raw!`): `px-floor` is the greatest pixel edge at or below `v`. -/
theorem px_floor_exact {v : Int} (h0 : -536870912 <= v) (h1 : v <= 536870911) :
    16 * browser_render_math_px_floor_typed v <= v /\ v < 16 * browser_render_math_px_floor_typed v + 16 := by
  have a : aFxShrInt v 4 = v / 16 := shr_eq 4 (by omega) (by unfold Fx; omega)
  simp only [browser_render_math_px_floor_typed, a]
  exact And.intro (by omega) (by omega)

/-- Row `y < h` of a `w`-wide buffer ends at or before pixel `h * w`. -/
private theorem row_le {w h y : Int} (hw : 0 <= w) (hy : 0 <= y) (hh : y < h) : 0 <= y * w /\ y * w + w <= w * h := by
  have a := Int.mul_nonneg hy hw
  have b := Int.mul_le_mul_of_nonneg_right (show y + 1 <= h by omega) hw
  rw [Int.add_mul, Int.one_mul, Int.mul_comm h w] at b
  exact And.intro a b

/-- `px-off` is exactly `4 * (y * w + x)`: no intermediate product, sum or shift wraps. -/
theorem px_off_value {x y w h : Int} (hx : 0 <= x /\ x <= w) (hy : 0 <= y /\ y < h) (hwh : w * h <= 144115188075855872) :
    browser_render_math_px_off_typed x y w = 4 * (y * w + x) := by
  have r := row_le (show 0 <= w by omega) hy.1 hy.2
  have a := Int.mul_nonneg (show 0 <= w by omega) (show 0 <= y by omega)
  have hyb : w = 0 \/ y <= w * h := by
    by_cases hz : w = 0
    . exact Or.inl hz
    . refine Or.inr ?_
      have := Int.mul_le_mul_of_nonneg_left (show 1 <= w by omega) hy.1
      omega
  by_cases hz : w = 0
  . have hx0 : x = 0 := by omega
    subst hz; subst hx0
    have m : aFxMulInt y 0 = 0 := by simp only [aFxMulInt, lits.1, Int.mul_zero]
    simp only [browser_render_math_px_off_typed, m, Int.mul_zero]
    decide
  . have m : aFxMulInt y w = y * w := mul_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)
    have n : aFxAddInt (y * w) x = y * w + x := add_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)
    have o : aFxShlInt (y * w + x) 2 = (y * w + x) * 4 := shl_eq (a := y * w + x) 2 (by omega) (by unfold Fx; omega)
    simp only [browser_render_math_px_off_typed, m, n, o]
    omega

/-- Every pixel inside the framebuffer owns four in-bounds bytes. -/
theorem px_off_in_bounds {x y w h : Int} (hx : 0 <= x /\ x < w) (hy : 0 <= y /\ y < h) (hwh : w * h <= 144115188075855872) :
    0 <= browser_render_math_px_off_typed x y w /\ browser_render_math_px_off_typed x y w + 4 <= w * h * 4 := by
  have r := row_le (show 0 <= w by omega) hy.1 hy.2
  rw [px_off_value (by omega) hy hwh]
  exact And.intro (by omega) (by omega)

/-- Stepping one row advances the byte offset by exactly `4 * w`, so incremental row stepping equals direct addressing. -/
theorem px_off_row_step {x y w h : Int} (hx : 0 <= x /\ x <= w) (hy : 0 <= y /\ y + 1 < h) (hwh : w * h <= 144115188075855872) :
    browser_render_math_px_off_typed x (y + 1) w = browser_render_math_px_off_typed x y w + 4 * w := by
  rw [px_off_value hx (by omega) hwh, px_off_value (h := h) hx (by omega) hwh, Int.add_mul, Int.one_mul]
  omega

private theorem lane_eq {off e : Int} (hoff : Fx off) (hhead : Fx (off + 8)) (he : Fx e) :
    browser_render_math_u64_lane_p_typed off e = true <-> off + 8 <= e := by
  have a : aFxAddInt off 8 = off + 8 := add_eq hoff (by unfold Fx; omega) hhead
  simp only [browser_render_math_u64_lane_p_typed, a, wr he, wr hhead, decide_eq_true_eq]

/-- Zero out-of-bounds writes: every 8-byte store admitted by the lane guard on a clipped row of a clipped rectangle
stays inside the `w * h * 4` byte framebuffer. `k` counts the 8-byte stores already made on row `py`. -/
theorem blit_u64_store_in_bounds {x rw y rh cx0 cy0 cx1 cy1 w h py k : Int} (hx : Fx x) (hrw : Fx rw) (hy : Fx y) (hrh : Fx rh)
    (hh : Fx h) (hc0 : 0 <= cx0) (hc1 : cx0 <= cx1) (hc2 : cx1 <= w) (hd0 : 0 <= cy0) (hd1 : cy0 <= cy1) (hd2 : cy1 <= h)
    (hwh : w * h <= 144115188075855872)
    (hpy : browser_render_math_clip_lo_typed y cy0 cy1 <= py /\ py < browser_render_math_clip_hi_typed y rh cy0 cy1)
    (hk : 0 <= k /\ 2 * k <= browser_render_math_clip_hi_typed x rw cx0 cx1 - browser_render_math_clip_lo_typed x cx0 cx1)
    (hg : browser_render_math_u64_lane_p_typed
      (browser_render_math_px_off_typed (browser_render_math_clip_lo_typed x cx0 cx1) py w + 8 * k)
      (browser_render_math_px_off_typed (browser_render_math_clip_lo_typed x cx0 cx1) py w +
        4 * (browser_render_math_clip_hi_typed x rw cx0 cx1 - browser_render_math_clip_lo_typed x cx0 cx1)) = true) :
    0 <= browser_render_math_px_off_typed (browser_render_math_clip_lo_typed x cx0 cx1) py w + 8 * k /\
    browser_render_math_px_off_typed (browser_render_math_clip_lo_typed x cx0 cx1) py w + 8 * k + 8 <= w * h * 4 := by
  have by' := clip_span_bounds (w := h) hy hrh hh hd0 hd1 hd2
  have hpy0 : 0 <= py /\ py < h := by omega
  have r := row_le (show 0 <= w by omega) hpy0.1 hpy0.2
  have bx := clip_span_bounds (w := w) hx hrw (show Fx w by unfold Fx; omega) hc0 hc1 hc2
  generalize browser_render_math_clip_lo_typed x cx0 cx1 = lo at *
  generalize browser_render_math_clip_hi_typed x rw cx0 cx1 = hi at *
  have v := px_off_value (x := lo) (y := py) (w := w) (h := h) (by omega) hpy0 hwh
  rw [v] at hg |-
  have g := (lane_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)).mp hg
  exact And.intro (by omega) (by omega)

private theorem fill_end_typed_eq (off rem : Int)
    (h : (((off ≥ (-1152921504606846976) ∧ rem ≥ 0) ∧ rem ≤ 1152921504606846975) ∧
      (off + (rem * 4)) ≤ 1152921504606846967)) :
    browser_render_math_fill_end_typed off rem h = off + 4 * rem := by
  fun_induction browser_render_math_fill_end_typed off rem h <;> omega

/-- The span fill loop writes exactly `4 * rem` bytes on representable fixnum inputs with 8-byte fixnum headroom
(`off + 4 * rem + 8 <= maxFixnum`, matching framebuffer bounds `fb-len <= 2^28`); every intermediate `(off + 8 * k, rem - 2 * k)`
step stays in fixnum range with 8-byte headroom so `u64-lane?` (`fx+ off 8`) never wraps and matches `2 <= rem - 2 * k` exactly. -/
theorem fill_end_exact {off rem : Int} (hoff : Fx off) (hrem : Fx rem) (h0 : 0 <= rem) (hend : Fx (off + 4 * rem + 8)) :
    browser_render_math_fill_end_typed off rem (by unfold Fx at *; omega) = off + 4 * rem /\
    Fx (browser_render_math_fill_end_typed off rem (by unfold Fx at *; omega)) /\
    (forall k : Int, 0 <= k -> 2 * k <= rem ->
      Fx (off + 8 * k) /\ Fx (rem - 2 * k) /\ Fx (off + 8 * k + 8) /\
      (browser_render_math_u64_lane_p_typed (off + 8 * k) (off + 4 * rem) = true <-> 2 <= rem - 2 * k)) := by
  have heq := fill_end_typed_eq off rem (by unfold Fx at *; omega)
  refine And.intro heq (And.intro (by rw [heq]; unfold Fx at *; omega) ?_)
  intro k hk0 hk1
  have hok : Fx (off + 8 * k) := by unfold Fx at *; omega
  have hrk : Fx (rem - 2 * k) := by unfold Fx at *; omega
  have hoh : Fx (off + 8 * k + 8) := by unfold Fx at *; omega
  have hfe : Fx (off + 4 * rem) := by unfold Fx at *; omega
  have hl := lane_eq hok hoh hfe
  refine And.intro hok (And.intro hrk (And.intro hoh ?_))
  rw [hl]
  constructor <;> intro h <;> omega

/-- The runtime-guarded `AVal` extraction of `fill-end` never raises `"i64-range"` on representable fixnum inputs
with 8-byte headroom (`off + 4 * rem + 8 <= maxFixnum`), returning `AVal.int (off + 4 * rem)` whenever `fuel > rem / 2`. -/
theorem fill_end_aval_no_trap [AValModel] :
    forall (fuel : Nat) (off rem : Int),
      Fx off -> Fx rem -> 0 <= rem -> Fx (off + 4 * rem + 8) -> rem.toNat / 2 < fuel ->
      browser_render_math_fill_end fuel (AVal.int off) (AVal.int rem) = AVal.int (off + 4 * rem) := by
  intro fuel
  induction fuel with
  | zero => intro _ _ _ _ _ _ hf; omega
  | succ f ih =>
    intro off rem hoff hrem h0 hend hf
    unfold Fx at hoff hrem hend
    have go : aIn61 (AVal.int off) = true := by simp [aIn61]; omega
    have gr : aIn61 (AVal.int rem) = true := by simp [aIn61]; omega
    simp only [browser_render_math_fill_end, aGuard, go, gr, ite_true, aGe, aAdd, aSub]
    by_cases h2 : rem >= 2
    . have hge : aTruth (aBool (decide (rem >= 2))) = true := by simp [aBool, aTruth, h2]
      simp only [hge, ite_true]
      have hrec := ih (off + 8) (rem - 2) (by unfold Fx; omega) (by unfold Fx; omega) (by omega) (by unfold Fx; omega) (by omega)
      rw [hrec]
      have heq : off + 8 + 4 * (rem - 2) = off + 4 * rem := by omega
      rw [heq]; simp only [aRet61, aIn61, show (-1152921504606846976 : Int) ≤ off + 4 * rem by omega,
        show off + 4 * rem ≤ 1152921504606846975 by omega, and_self, decide_true, ite_true]
    . have hge : aTruth (aBool (decide (rem >= 2))) = false := by simp [aBool, aTruth, h2]
      simp only [hge, Bool.false_eq_true, ite_false]
      by_cases h1 : rem >= 1
      . have hge1 : aTruth (aBool (decide (rem >= 1))) = true := by simp [aBool, aTruth, h1]
        have hr1 : rem = 1 := by omega
        subst hr1
        simp only [hge1, ite_true, aRet61, aIn61, show (-1152921504606846976 : Int) ≤ off + 4 by omega,
          show off + 4 ≤ 1152921504606846975 by omega, and_self, decide_true, ite_true, Int.mul_one]
      . have hge1 : aTruth (aBool (decide (rem >= 1))) = false := by simp [aBool, aTruth, h1]
        have hr0 : rem = 0 := by omega
        subst hr0
        simp only [hge1, Bool.false_eq_true, ite_false, aRet61, aIn61, Int.mul_zero, Int.add_zero,
          show (-1152921504606846976 : Int) ≤ off by omega,
          show off ≤ 1152921504606846975 by omega, and_self, decide_true, ite_true]

/-- Filling a clipped row never writes past the framebuffer, stays in fixnum range, and an empty span writes nothing.
`hreq` is the loop's own precondition, which every clipped row meets. -/
theorem fill_row_in_bounds {x0 x1 y w h : Int} (h0 : 0 <= x0) (h1 : x0 <= x1) (h2 : x1 <= w) (hy : 0 <= y /\ y < h)
    (hwh : w * h <= 144115188075855872) :
    exists hreq,
      browser_render_math_fill_end_typed (browser_render_math_px_off_typed x0 y w) (x1 - x0) hreq <= w * h * 4 /\
      (x0 = x1 -> browser_render_math_fill_end_typed (browser_render_math_px_off_typed x0 y w) (x1 - x0) hreq =
        browser_render_math_px_off_typed x0 y w) := by
  have r := row_le (show 0 <= w by omega) hy.1 hy.2
  have pv := px_off_value (x := x0) (y := y) (w := w) (h := h) (by omega) hy hwh
  refine Exists.intro (by rw [pv]; omega) ?_
  have hf := (fill_end_exact (off := browser_render_math_px_off_typed x0 y w) (rem := x1 - x0)
    (by rw [pv]; unfold Fx; omega) (by unfold Fx; omega) (by omega) (by rw [pv]; unfold Fx; omega)).1
  rw [hf, pv]
  exact And.intro (by omega) (by omega)

/-- The mirrored sc=2 text guard is sound: an admitted run establishes all pattern-vector, text-range, width/height,
and geometry admission invariants (`0 < w <= 16384`, `minp <= plen`, `0 <= i0 < i1 <= tlen`, `i1 - i0 <= 16384`,
`0 <= x <= w`, `0 <= y <= blen / 4 / w`, `x + 8 * (i1 - i0) - 2 <= w`, `y + 10 <= blen / 4 / w`), returns exact
`4 * (y * w + x) >= 0`, and keeps all ten rows of every 24-byte glyph cell inside the buffer and inside their own row. -/
theorem pat_range_base_in_bounds {blen w plen minp tlen i0 i1 x y : Int} (hb : Fx blen) (hb0 : 0 <= blen) (hw : Fx w)
    (hpl : Fx plen) (hmp : Fx minp) (htl : Fx tlen) (hi0 : Fx i0) (hi1 : Fx i1) (hsub : Fx (i1 - i0))
    (hx : Fx x) (hy : Fx y) :
    browser_render_math_pat_range_base_typed blen w plen minp tlen i0 i1 x y = -1 \/
    (0 < w /\ w <= 16384 /\
      minp <= plen /\
      0 <= i0 /\ i0 < i1 /\ i1 <= tlen /\ i1 - i0 <= 16384 /\
      0 <= x /\ x <= w /\ 0 <= y /\ y <= blen / 4 / w /\
      x + 8 * (i1 - i0) - 2 <= w /\ y + 10 <= blen / 4 / w /\
      browser_render_math_pat_range_base_typed blen w plen minp tlen i0 i1 x y = 4 * (y * w + x) /\
      0 <= browser_render_math_pat_range_base_typed blen w plen minp tlen i0 i1 x y /\
      (forall r c : Int, 0 <= r -> r < 10 -> 0 <= c -> c < i1 - i0 ->
        browser_render_math_pat_range_base_typed blen w plen minp tlen i0 i1 x y + r * (4 * w) + 32 * c + 24 <= blen /\
        4 * x + 32 * c + 24 <= 4 * w)) := by
  have l0 := lits.1
  have l10 := lits.2.2.2.2.1
  have l16 := lits.2.2.2.2.2.2.1
  unfold browser_render_math_pat_range_base_typed
  dsimp only
  have s2 : aFxShrInt blen 2 = blen / 4 := shr_eq 2 (by omega) hb
  have hm : (if _h : (decide (aFxWrap w > aFxWrap 0) && decide (aFxWrap w <= aFxWrap 16384)) = true
      then aFxDivInt (aFxShrInt blen 2) w else 0) = (if 0 < w /\ w <= 16384 then blen / 4 / w else 0) := by
    simp only [wr hw, l0, l16, Bool.and_eq_true, decide_eq_true_eq, gt_iff_lt, dite_eq_ite, s2]
    split
    . exact div_eq (by unfold Fx at *; omega) hw (by omega)
    . rfl
  rw [hm]
  have hCeq : aFxSubInt i1 i0 = i1 - i0 := sub_eq hi1 hi0 hsub
  rw [hCeq]
  generalize hMe : (if 0 < w /\ w <= 16384 then blen / 4 / w else 0) = M
  split
  . exact Or.inl rfl
  . rename_i hg
    refine Or.inr ?_
    simp only [Bool.or_eq_true, decide_eq_true_eq, not_or, l0, l10, l16, wr hw, wr hi0, wr hi1, wr htl,
      wr hx, wr hy, wr hpl, wr hmp, wr hsub] at hg
    obtain ⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨⟨g1, g2⟩, g3⟩, g4⟩, g5⟩, g6⟩, g7⟩, g8⟩, g9⟩, g10⟩, g11⟩, g12⟩, g13⟩ := hg
    have q0 : 0 <= blen / 4 / w := Int.ediv_nonneg (by omega) (by omega)
    have q1 : blen / 4 / w <= blen / 4 := Int.ediv_le_self _ (by omega)
    have q2 : blen / 4 / w * w <= blen / 4 := Int.ediv_mul_le _ (by omega)
    rw [ite_eq_left (show 0 < w /\ w <= 16384 by omega)] at hMe
    have hMb : M = blen / 4 / w := hMe.symm
    rw [hMe] at q0 q1 q2
    have fM : Fx M := by unfold Fx at *; omega
    rw [wr fM] at g9
    have t1 : aFxShlInt (i1 - i0) 3 = (i1 - i0) * 8 := shl_eq (a := i1 - i0) 3 (by omega) (by unfold Fx; omega)
    have t2 : aFxSubInt ((i1 - i0) * 8) 2 = (i1 - i0) * 8 - 2 :=
      sub_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)
    have t3 : aFxSubInt w x = w - x := sub_eq hw hx (by unfold Fx; omega)
    have t4 : aFxSubInt M y = M - y := sub_eq fM hy (by unfold Fx at *; omega)
    rw [t1, t2, t3, wr (show Fx ((i1 - i0) * 8 - 2) by unfold Fx; omega), wr (show Fx (w - x) by unfold Fx; omega)] at g12
    rw [t4, wr (show Fx (M - y) by unfold Fx at *; omega)] at g13
    have yw0 := Int.mul_nonneg (show 0 <= y by omega) (show 0 <= w by omega)
    have yw1 := Int.mul_le_mul_of_nonneg_right (show y + 10 <= M by omega) (show 0 <= w by omega)
    rw [Int.add_mul] at yw1
    unfold Fx at hb
    have m1 : aFxMulInt y w = y * w := mul_eq hy hw (by unfold Fx; omega)
    have m2 : aFxAddInt (y * w) x = y * w + x := add_eq (by unfold Fx; omega) hx (by unfold Fx; omega)
    have m3 : aFxShlInt (y * w + x) 2 = (y * w + x) * 4 := shl_eq (a := y * w + x) 2 (by omega) (by unfold Fx; omega)
    rw [m1, m2, m3]
    refine And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
      (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
      (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
      (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) ?_))))))))))))))
    intro r c hr0 hr1 hc0 hc1
    have rw1 := Int.mul_le_mul_of_nonneg_right (show r <= 9 by omega) (show 0 <= 4 * w by omega)
    exact And.intro (by omega) (by omega)

/-- The mirrored sc=2 text guard rejects nothing else: every run that meets the admission conditions of
`pat_range_base_in_bounds` gets its base offset `4 * (y * w + x)`, never the `-1` refusal. -/
theorem pat_range_base_complete {blen w plen minp tlen i0 i1 x y : Int} (hb : Fx blen) (hw : 0 < w /\ w <= 16384)
    (hpl : Fx plen) (hmp : Fx minp) (htl : Fx tlen) (hp : minp <= plen) (hi : 0 <= i0 /\ i0 < i1 /\ i1 <= tlen)
    (hx : 0 <= x /\ x + 8 * (i1 - i0) - 2 <= w) (hy : 0 <= y /\ y + 10 <= blen / 4 / w) :
    browser_render_math_pat_range_base_typed blen w plen minp tlen i0 i1 x y = 4 * (y * w + x) := by
  have l0 := lits.1
  have l10 := lits.2.2.2.2.1
  have l16 := lits.2.2.2.2.2.2.1
  have hb0 : 0 <= blen := by
    by_cases h : 0 <= blen
    . exact h
    . have := Int.ediv_neg_of_neg_of_pos (show blen / 4 < 0 by omega) hw.1
      omega
  have q1 : blen / 4 / w <= blen / 4 := Int.ediv_le_self _ (by omega)
  have q2 : blen / 4 / w * w <= blen / 4 := Int.ediv_mul_le _ (by omega)
  have fw : Fx w := by unfold Fx; omega
  have fi0 : Fx i0 := by unfold Fx at *; omega
  have fi1 : Fx i1 := by unfold Fx at *; omega
  have fx' : Fx x := by unfold Fx; omega
  have s2 : aFxShrInt blen 2 = blen / 4 := shr_eq 2 (by omega) hb
  have hm : (if _h : (decide (aFxWrap w > aFxWrap 0) && decide (aFxWrap w <= aFxWrap 16384)) = true
      then aFxDivInt (aFxShrInt blen 2) w else 0) = blen / 4 / w := by
    simp only [wr fw, l0, l16, gt_iff_lt, hw.1, hw.2, decide_true, Bool.and_self, dite_true, s2]
    exact div_eq (by unfold Fx at *; omega) fw hw.1
  unfold browser_render_math_pat_range_base_typed
  dsimp only
  rw [hm, sub_eq fi1 fi0 (by unfold Fx; omega)]
  generalize blen / 4 / w = M at *
  have fM : Fx M := by unfold Fx at *; omega
  have fy : Fx y := by unfold Fx at *; omega
  have t1 : aFxShlInt (i1 - i0) 3 = (i1 - i0) * 8 := shl_eq (a := i1 - i0) 3 (by omega) (by unfold Fx; omega)
  have t2 : aFxSubInt ((i1 - i0) * 8) 2 = (i1 - i0) * 8 - 2 :=
    sub_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)
  have t3 : aFxSubInt w x = w - x := sub_eq fw fx' (by unfold Fx; omega)
  have t4 : aFxSubInt M y = M - y := sub_eq fM fy (by unfold Fx at *; omega)
  have yw0 := Int.mul_nonneg hy.1 (show 0 <= w by omega)
  have yw1 := Int.mul_le_mul_of_nonneg_right (show y + 10 <= M by omega) (show 0 <= w by omega)
  rw [Int.add_mul] at yw1
  unfold Fx at hb
  have m1 : aFxMulInt y w = y * w := mul_eq fy fw (by unfold Fx; omega)
  have m2 : aFxAddInt (y * w) x = y * w + x := add_eq (by unfold Fx; omega) fx' (by unfold Fx; omega)
  have m3 : aFxShlInt (y * w + x) 2 = (y * w + x) * 4 := shl_eq (a := y * w + x) 2 (by omega) (by unfold Fx; omega)
  split
  . rename_i hg
    simp only [Bool.or_eq_true, decide_eq_true_eq, l0, l10, l16, wr fw, wr fi0, wr fi1, wr htl, wr fx', wr fy, wr hpl,
      wr hmp, t1, t2, t3, t4, wr fM, wr (show Fx (i1 - i0) by unfold Fx; omega),
      wr (show Fx ((i1 - i0) * 8 - 2) by unfold Fx; omega), wr (show Fx (w - x) by unfold Fx; omega),
      wr (show Fx (M - y) by unfold Fx at *; omega)] at hg
    omega
  . rw [m1, m2, m3]; omega

/-- Exact semantics of `band-lo`: `max 0 (max y0 cy0)`, so the first blitted row is nonnegative and at least both `y0` and `cy0`. -/
theorem band_lo_exact {y0 cy0 : Int} (h0 : Fx y0) (h1 : Fx cy0) :
    browser_render_math_band_lo_typed y0 cy0 = max 0 (max y0 cy0) /\
    0 <= browser_render_math_band_lo_typed y0 cy0 /\
    y0 <= browser_render_math_band_lo_typed y0 cy0 /\
    cy0 <= browser_render_math_band_lo_typed y0 cy0 := by
  have hm : Fx (if cy0 < y0 then y0 else cy0) := fx_ite h0 h1
  simp only [browser_render_math_band_lo_typed, wr h0, wr h1, gt_iff_lt, dite_eq_ite, wr hm, lits.1]
  (repeat' split) <;> refine And.intro ?_ (And.intro ?_ (And.intro ?_ ?_)) <;> omega

/-- Exact semantics of `band-hi`: `min y1 cy1`, so the exclusive upper row bound never exceeds `y1` or `cy1`. -/
theorem band_hi_exact {y1 cy1 : Int} (h0 : Fx y1) (h1 : Fx cy1) :
    browser_render_math_band_hi_typed y1 cy1 = min y1 cy1 /\
    browser_render_math_band_hi_typed y1 cy1 <= y1 /\
    browser_render_math_band_hi_typed y1 cy1 <= cy1 := by
  simp only [browser_render_math_band_hi_typed, wr h0, wr h1, dite_eq_ite]
  split <;> refine And.intro ?_ (And.intro ?_ ?_) <;> omega

/-- The mirrored card-band guard (`paint_band.aln`) composed with `band-lo` and `band-hi` is sound:
every admitted band establishes template width equality (`w = tw`), positive width, valid column span,
row containment inside both `[y0, y1)` and `[cy0, cy1)`, exact `body1` row length `4 * (cx1 - cx0)`,
total band byte bound `4 * w * band_hi <= blen`, and per-row write safety strictly inside the `blen`-byte framebuffer. -/
theorem band_guard_in_bounds {blen w tw cx0 cx1 y0 cy0 y1 cy1 bodyLen y : Int} (hb : Fx blen) (hb0 : 0 <= blen)
    (hw : Fx w) (htw : Fx tw) (h0 : Fx cx0) (h1 : Fx cx1) (hy0 : Fx y0) (hcy0 : Fx cy0) (hy1 : Fx y1)
    (hcy1 : Fx cy1) (hbl : Fx bodyLen)
    (hy : browser_render_math_band_lo_typed y0 cy0 <= y /\ y < browser_render_math_band_hi_typed y1 cy1)
    (hg : browser_render_math_band_guard_p_typed blen w tw cx0 cx1
      (browser_render_math_band_lo_typed y0 cy0) (browser_render_math_band_hi_typed y1 cy1) bodyLen = true) :
    0 < w /\ w = tw /\ 0 <= cx0 /\ cx0 < cx1 /\ cx1 <= w /\
    0 <= y /\ y0 <= y /\ cy0 <= y /\ y < y1 /\ y < cy1 /\
    bodyLen = 4 * (cx1 - cx0) /\
    w * browser_render_math_band_hi_typed y1 cy1 * 4 <= blen /\
    0 <= browser_render_math_px_off_typed cx0 y w /\
    browser_render_math_px_off_typed cx0 y w + bodyLen <= blen := by
  have l0 := lits.1
  have l64 := lits.2.2.2.2.2.2.2.2.1
  have blo := band_lo_exact hy0 hcy0
  have bhi := band_hi_exact hy1 hcy1
  have ha0 : Fx (browser_render_math_band_lo_typed y0 cy0) := by
    rw [blo.1]; unfold Fx at hy0 hcy0; unfold Fx; omega
  have ha1 : Fx (browser_render_math_band_hi_typed y1 cy1) := by
    rw [bhi.1]; unfold Fx at hy1 hcy1; unfold Fx; omega
  have s2 : aFxShrInt blen 2 = blen / 4 := shr_eq 2 (by omega) hb
  generalize browser_render_math_band_lo_typed y0 cy0 = ay0 at *
  generalize browser_render_math_band_hi_typed y1 cy1 = ay1 at *
  have key : w = tw -> 0 <= cx0 -> cx0 < cx1 -> cx1 <= w -> bodyLen = 4 * (cx1 - cx0) -> w * ay1 * 4 <= blen ->
      0 < w /\ w = tw /\ 0 <= cx0 /\ cx0 < cx1 /\ cx1 <= w /\
      0 <= y /\ y0 <= y /\ cy0 <= y /\ y < y1 /\ y < cy1 /\
      bodyLen = 4 * (cx1 - cx0) /\
      w * ay1 * 4 <= blen /\
      0 <= browser_render_math_px_off_typed cx0 y w /\
      browser_render_math_px_off_typed cx0 y w + bodyLen <= blen := by
    intro hwt a b c hbd d
    unfold Fx at hb
    have r := row_le (show 0 <= w by omega) (show 0 <= y by omega) hy.2
    by_cases hbig : w * ay1 <= 144115188075855872
    . rw [px_off_value (h := ay1) (by omega) (by omega) hbig]
      refine And.intro (by omega) (And.intro hwt (And.intro a (And.intro b (And.intro c
        (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
        (And.intro (by omega) (And.intro hbd (And.intro d (And.intro (by omega) (by omega)))))))))))))
    . have hyb := Int.mul_le_mul_of_nonneg_left (show 1 <= w by omega) (show 0 <= y by omega)
      have m1 : aFxMulInt y w = y * w := mul_eq (by unfold Fx at *; omega) hw (by unfold Fx; omega)
      have m2 : aFxAddInt (y * w) cx0 = y * w + cx0 := add_eq (by unfold Fx; omega) h0 (by unfold Fx; omega)
      have m3 : aFxShlInt (y * w + cx0) 2 = (y * w + cx0) * 4 := shl_eq (a := y * w + cx0) 2 (by omega) (by unfold Fx; omega)
      simp only [browser_render_math_px_off_typed, m1, m2, m3]
      refine And.intro (by omega) (And.intro hwt (And.intro a (And.intro b (And.intro c
        (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
        (And.intro (by omega) (And.intro hbd (And.intro d (And.intro (by omega) (by omega)))))))))))))
  unfold browser_render_math_band_guard_p_typed at hg
  dsimp only at hg
  split at hg
  . exact absurd hg (by decide)
  . rename_i hn
    simp only [Bool.or_eq_true, decide_eq_true_eq, not_or, l0, wr ha0, wr ha1, wr h0, wr h1, wr hw, wr htw, wr hbl, s2,
      wr (show Fx (blen / 4) by unfold Fx at *; omega)] at hn
    obtain ⟨⟨⟨⟨⟨⟨⟨n1, n2⟩, n3⟩, n4⟩, n5⟩, n6⟩, n7⟩, n8⟩ := hn
    have hwt : w = tw := by
      cases hne : decide (w = tw)
      . rw [hne] at n4; exact absurd rfl n4
      . exact of_decide_eq_true hne
    unfold Fx at hb
    have hcw : aFxSubInt cx1 cx0 = cx1 - cx0 := sub_eq h1 h0 (by unfold Fx; omega)
    have hrb : aFxShlInt (cx1 - cx0) 2 = (cx1 - cx0) * 4 := shl_eq (a := cx1 - cx0) 2 (by omega) (by unfold Fx; omega)
    rw [hcw, hrb, wr (show Fx ((cx1 - cx0) * 4) by unfold Fx; omega)] at n8
    have hbd : bodyLen = 4 * (cx1 - cx0) := by
      cases hne : decide (bodyLen = (cx1 - cx0) * 4)
      . rw [hne] at n8; exact absurd rfl n8
      . have he := of_decide_eq_true hne; omega
    split at hg
    . rename_i hs
      simp only [Bool.and_eq_true, decide_eq_true_eq, l64, wr hw, wr ha1] at hs
      have p0 := Int.mul_nonneg (show 0 <= ay1 by omega) (show 0 <= w by omega)
      have p1 := Int.mul_le_mul hs.2 hs.1 (show 0 <= w by omega) (show (0 : Int) <= 65536 by omega)
      have m1 : aFxMulInt ay1 w = ay1 * w := mul_eq ha1 hw (by unfold Fx; omega)
      have m2 : aFxShlInt (ay1 * w) 2 = (ay1 * w) * 4 := shl_eq (a := ay1 * w) 2 (by omega) (by unfold Fx; omega)
      simp only [m1, m2, wr (show Fx (ay1 * w * 4) by unfold Fx; omega), wr (show Fx blen by unfold Fx; omega),
        decide_eq_true_eq] at hg
      exact key hwt (by omega) (by omega) (by omega) hbd (by rw [Int.mul_comm w ay1]; exact hg)
    . have m1 : aFxShlInt w 2 = w * 4 := shl_eq (a := w) 2 (by omega) (by unfold Fx; omega)
      have fs : Fx (w * 4) := by unfold Fx; omega
      have hfb : Fx blen := by unfold Fx; omega
      have m2 : aFxDivInt blen (w * 4) = blen / (w * 4) := div_eq hfb fs (by omega)
      have q1 : blen / (w * 4) <= blen := Int.ediv_le_self _ hb0
      have q0 : 0 <= blen / (w * 4) := Int.ediv_nonneg hb0 (by omega)
      have q2 : blen / (w * 4) * (w * 4) <= blen := Int.ediv_mul_le _ (by omega)
      simp only [m1, l0, wr fs, show Not (w * 4 <= 0) by omega, dite_false, m2, wr ha1,
        wr (show Fx (blen / (w * 4)) by unfold Fx; omega), decide_eq_true_eq] at hg
      have p := Int.mul_le_mul_of_nonneg_right hg (show 0 <= w * 4 by omega)
      have e : ay1 * (w * 4) = w * ay1 * 4 := by rw [<- Int.mul_assoc, Int.mul_comm ay1 w]
      exact key hwt (by omega) (by omega) (by omega) hbd (by rw [<- e]; omega)

/-- The mirrored card-band guard rejects nothing else: every nonempty band of the template's width that lies inside a
`w`-wide framebuffer of `blen` bytes, with exact `body1` rows, is admitted. -/
theorem band_guard_complete {blen w cx0 cx1 ay0 ay1 : Int} (hb : Fx blen) (hx : 0 <= cx0 /\ cx0 < cx1 /\ cx1 <= w)
    (hy : 0 <= ay0 /\ ay0 < ay1) (hfit : w * ay1 * 4 <= blen) :
    browser_render_math_band_guard_p_typed blen w w cx0 cx1 ay0 ay1 (4 * (cx1 - cx0)) = true := by
  have l0 := lits.1
  have l64 := lits.2.2.2.2.2.2.2.2.1
  have w1 := Int.mul_le_mul_of_nonneg_left (show 1 <= ay1 by omega) (show 0 <= w by omega)
  have w2 := Int.mul_le_mul_of_nonneg_right (show 1 <= w by omega) (show 0 <= ay1 by omega)
  have hb' := hb
  unfold Fx at hb'
  have fw : Fx w := by unfold Fx; omega
  have f1 : Fx ay1 := by unfold Fx; omega
  have f0 : Fx ay0 := by unfold Fx; omega
  have g0 : Fx cx0 := by unfold Fx; omega
  have g1 : Fx cx1 := by unfold Fx; omega
  have s2 : aFxShrInt blen 2 = blen / 4 := shr_eq 2 (by omega) hb
  have hcw : aFxSubInt cx1 cx0 = cx1 - cx0 := sub_eq g1 g0 (by unfold Fx; omega)
  have hrb : aFxShlInt (cx1 - cx0) 2 = (cx1 - cx0) * 4 := shl_eq (a := cx1 - cx0) 2 (by omega) (by unfold Fx; omega)
  have m1 : aFxMulInt ay1 w = ay1 * w := mul_eq f1 fw (by rw [Int.mul_comm ay1 w]; unfold Fx; omega)
  have m2 : aFxShlInt (ay1 * w) 2 = (ay1 * w) * 4 :=
    shl_eq (a := ay1 * w) 2 (by omega) (by rw [Int.mul_comm ay1 w]; unfold Fx; omega)
  have m3 : aFxShlInt w 2 = w * 4 := shl_eq (a := w) 2 (by omega) (by unfold Fx; omega)
  have fs : Fx (w * 4) := by unfold Fx; omega
  have m4 : aFxDivInt blen (w * 4) = blen / (w * 4) := div_eq hb fs (by omega)
  have q1 : blen / (w * 4) <= blen := Int.ediv_le_self _ (by omega)
  have q0 : 0 <= blen / (w * 4) := Int.ediv_nonneg (by omega) (by omega)
  have e : ay1 * (w * 4) = w * ay1 * 4 := by rw [<- Int.mul_assoc, Int.mul_comm ay1 w]
  have q3 : ay1 <= blen / (w * 4) := (Int.le_ediv_iff_mul_le (by omega)).2 (by omega)
  have hc : ay1 * w = w * ay1 := Int.mul_comm ay1 w
  unfold browser_render_math_band_guard_p_typed
  dsimp only
  rw [s2, hcw, hrb, m1, m2, m3, m4]
  simp only [l0, l64, wr f0, wr f1, wr g0, wr g1, wr fw, wr hb, wr (show Fx (blen / 4) by unfold Fx; omega),
    wr (show Fx (4 * (cx1 - cx0)) by unfold Fx; omega), wr (show Fx ((cx1 - cx0) * 4) by unfold Fx; omega), wr fs,
    wr (show Fx (ay1 * w * 4) by unfold Fx; omega), wr (show Fx (blen / (w * 4)) by unfold Fx; omega)]
  have c : (4 * (cx1 - cx0) = (cx1 - cx0) * 4) := by omega
  split
  . rename_i hg
    simp only [Bool.or_eq_true, decide_eq_true_eq, c, decide_true, Bool.not_true, Bool.false_eq_true, or_false] at hg
    omega
  . split
    . simp only [decide_eq_true_eq]; omega
    . simp only [show Not (w * 4 <= 0) by omega, dite_false, decide_eq_true_eq]; exact q3

/-! ## Section 4: Color, gradient and alpha-blend arithmetic -/

/-- The shift-and-add form is bit-exact with rounded division by 255 on the whole product range `[0, 255 * 255]`. -/
theorem div255_raw_exact {x : Int} (h0 : 0 <= x) (h1 : x <= 65025) :
    browser_render_math_div255_raw_typed x = (x + 127) / 255 /\
    browser_render_math_div255_raw_typed x = ((x + 128) + (x + 128) / 256) / 256 := by
  have a : aFxAddInt x 128 = x + 128 := add_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)
  have b : aFxShrInt (x + 128) 8 = (x + 128) / 256 := shr_eq 8 (by omega) (by unfold Fx; omega)
  have c : aFxAddInt (x + 128) ((x + 128) / 256) = (x + 128) + (x + 128) / 256 :=
    add_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)
  have d : aFxShrInt ((x + 128) + (x + 128) / 256) 8 = ((x + 128) + (x + 128) / 256) / 256 :=
    shr_eq 8 (by omega) (by unfold Fx; omega)
  simp only [browser_render_math_div255_raw_typed, a, b, c, d]
  exact And.intro (by omega) trivial

private theorem div255_eq {x : Int} (hx : Fx x) :
    browser_render_math_div255_exact_typed x = ((if x < 0 then 0 else if 65025 < x then 65025 else x) + 127) / 255 := by
  have e : browser_render_math_clamp_px_typed x 0 65025 = (if x < 0 then 0 else if 65025 < x then 65025 else x) :=
    clamp_px_eq hx fx0 (by unfold Fx; omega)
  simp only [browser_render_math_div255_exact_typed, e]
  refine (div255_raw_exact ?_ ?_).1
  all_goals (repeat' split) <;> omega

/-- `div255-exact` returns a valid 8-bit channel for every fixnum input. -/
theorem div255_exact_range {x : Int} (hx : Fx x) :
    0 <= browser_render_math_div255_exact_typed x /\ browser_render_math_div255_exact_typed x <= 255 := by
  rw [div255_eq hx]
  (repeat' split) <;> omega

/-- `div255-exact` is monotone over all fixnums and is rounded division by 255 of its input clamped to the product range
`[0, 255 * 255]`. -/
theorem div255_exact_mono {x y : Int} (hx : Fx x) (hy : Fx y) (h : x <= y) :
    browser_render_math_div255_exact_typed x <= browser_render_math_div255_exact_typed y /\
    browser_render_math_div255_exact_typed x = (max 0 (min 65025 x) + 127) / 255 := by
  rw [div255_eq hx, div255_eq hy]
  (repeat' split) <;> omega

private theorem clamp8 {v : Int} (hv : Fx v) : browser_render_math_clamp_px_typed v 0 255 =
    (if v < 0 then 0 else if 255 < v then 255 else v) := clamp_px_eq hv fx0 (by unfold Fx; omega)

private theorem clamp8_range {v : Int} (hv : Fx v) : 0 <= browser_render_math_clamp_px_typed v 0 255 /\
    browser_render_math_clamp_px_typed v 0 255 <= 255 := by
  rw [clamp8 hv]; (repeat' split) <;> omega

private theorem clamp8_id {v : Int} (h : 0 <= v /\ v <= 255) : browser_render_math_clamp_px_typed v 0 255 = v := by
  rw [clamp8 (by unfold Fx; omega)]; (repeat' split) <;> omega

/-- Straight-alpha blending yields a valid 8-bit channel for every fixnum input: the weighted mean
`(s * a + d * (255 - a)) / 255`, rounded to nearest, of its three inputs clamped to `[0, 255]`. -/
theorem blend_chan_range {src dst a : Int} (hs : Fx src) (hd : Fx dst) (ha : Fx a) :
    0 <= browser_render_math_blend_chan_typed src dst a /\ browser_render_math_blend_chan_typed src dst a <= 255 /\
    browser_render_math_blend_chan_typed src dst a =
      (max 0 (min 255 src) * max 0 (min 255 a) + max 0 (min 255 dst) * (255 - max 0 (min 255 a)) + 127) / 255 := by
  have cs := clamp8_range hs
  have cd := clamp8_range hd
  have ca := clamp8_range ha
  have fit : forall {v : Int}, Fx v -> browser_render_math_clamp_px_typed v 0 255 = max 0 (min 255 v) := by
    intro v hv
    rw [clamp8 hv]; (repeat' split) <;> omega
  have l0 := lits.1
  have l255 : aFxWrap 255 = 255 := by decide
  rw [<- fit hs, <- fit hd, <- fit ha]
  unfold browser_render_math_blend_chan_typed
  dsimp only
  generalize browser_render_math_clamp_px_typed src 0 255 = s at *
  generalize browser_render_math_clamp_px_typed dst 0 255 = d at *
  generalize browser_render_math_clamp_px_typed a 0 255 = c at *
  have fc : Fx c := by unfold Fx; omega
  have fs : Fx s := by unfold Fx; omega
  have fd : Fx d := by unfold Fx; omega
  simp only [wr fc, l0, l255]
  split
  . rename_i h; subst h; omega
  . split
    . rename_i h; subst h; omega
    . have p0 := Int.mul_nonneg cs.1 ca.1
      have p1 := Int.mul_le_mul_of_nonneg_right cs.2 ca.1
      have q0 := Int.mul_nonneg cd.1 (show 0 <= 255 - c by omega)
      have q1 := Int.mul_le_mul_of_nonneg_right cd.2 (show 0 <= 255 - c by omega)
      have m1 : aFxMulInt s c = s * c := mul_eq fs fc (by unfold Fx; omega)
      have m2 : aFxSubInt 255 c = 255 - c := sub_eq (by unfold Fx; omega) fc (by unfold Fx; omega)
      have m3 : aFxMulInt d (255 - c) = d * (255 - c) := mul_eq fd (by unfold Fx; omega) (by unfold Fx; omega)
      have m4 : aFxAddInt (s * c) (d * (255 - c)) = s * c + d * (255 - c) :=
        add_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)
      rw [m1, m2, m3, m4, div255_eq (by unfold Fx; omega)]
      (repeat' split) <;> omega

/-- `lerp-chan` never divides by zero: a zero or negative `den` returns the first stop, for all fixnums. -/
theorem lerp_chan_den_nonpos {a b num den : Int} (hd : Fx den) (h : den <= 0) :
    browser_render_math_lerp_chan_typed a b num den = a := by
  simp only [browser_render_math_lerp_chan_typed, wr hd, lits.1, h, dite_true]

private theorem lerp_eq {a b num den : Int} (ha : 0 <= a /\ a <= 255) (hb : 0 <= b /\ b <= 255) (hd : 0 < den)
    (hn : 0 <= num /\ num <= den) (hm : den <= 4503599627370496) :
    browser_render_math_lerp_chan_typed a b num den = a + (b - a) * num / den /\
    (a <= b -> 0 <= (b - a) * num / den /\ (b - a) * num / den <= b - a) /\
    (b <= a -> b - a <= (b - a) * num / den /\ (b - a) * num / den <= 0) := by
  have u := Int.mul_le_mul_of_nonneg_right (show b - a <= 255 by omega) hn.1
  have v := Int.mul_le_mul_of_nonneg_right (show -255 <= b - a by omega) hn.1
  have c1 : a <= b -> 0 <= (b - a) * num / den /\ (b - a) * num / den <= b - a := by
    intro h
    refine And.intro (Int.ediv_nonneg (Int.mul_nonneg (by omega) hn.1) (by omega)) ?_
    exact Int.ediv_le_of_le_mul hd (Int.mul_le_mul_of_nonneg_left hn.2 (by omega))
  have c2 : b <= a -> b - a <= (b - a) * num / den /\ (b - a) * num / den <= 0 := by
    intro h
    refine And.intro ((Int.le_ediv_iff_mul_le hd).mpr (Int.mul_le_mul_of_nonpos_left (by omega) hn.2)) ?_
    have z : (b - a) * num <= 0 := by
      have := Int.mul_le_mul_of_nonneg_right (show b - a <= 0 by omega) hn.1
      omega
    have : (b - a) * num / den < 1 := (Int.ediv_lt_iff_lt_mul hd).mpr (by omega)
    omega
  have r : -255 <= (b - a) * num / den /\ (b - a) * num / den <= 255 := by
    by_cases h : a <= b
    . have := c1 h; omega
    . have := c2 (by omega); omega
  have e1 : aFxSubInt b a = b - a := sub_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)
  have e2 : aFxMulInt (b - a) num = (b - a) * num := mul_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)
  have e3 : aFxDivInt ((b - a) * num) den = (b - a) * num / den := div_eq (by unfold Fx; omega) (by unfold Fx; omega) hd
  have e4 : aFxAddInt a ((b - a) * num / den) = a + (b - a) * num / den :=
    add_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)
  simp only [browser_render_math_lerp_chan_typed, wr (show Fx den by unfold Fx; omega), lits.1, show Not (den <= 0) by omega,
    dite_false, e1, e2, e3, e4]
  exact And.intro trivial (And.intro c1 c2)

/-- An interpolated channel is exactly `a + (b - a) * num / den`, rounded down. It stays between the two stops, in
either order, hence inside `[0, 255]`. -/
theorem lerp_chan_between {a b num den : Int} (ha : 0 <= a /\ a <= 255) (hb : 0 <= b /\ b <= 255) (hd : 0 < den)
    (hn : 0 <= num /\ num <= den) (hm : den <= 4503599627370496) :
    min a b <= browser_render_math_lerp_chan_typed a b num den /\
    browser_render_math_lerp_chan_typed a b num den <= max a b /\
    0 <= browser_render_math_lerp_chan_typed a b num den /\ browser_render_math_lerp_chan_typed a b num den <= 255 /\
    browser_render_math_lerp_chan_typed a b num den = a + (b - a) * num / den := by
  have k := lerp_eq ha hb hd hn hm
  rw [k.1]
  by_cases h : a <= b
  . have := k.2.1 h
    refine And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ rfl))) <;> omega
  . have := k.2.2 (by omega)
    refine And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ rfl))) <;> omega

/-- Interpolation hits both stops exactly, and the middle of the range is their mean rounded down. -/
theorem lerp_chan_endpoints {a b den : Int} (ha : 0 <= a /\ a <= 255) (hb : 0 <= b /\ b <= 255) (hd : 0 < den)
    (hm : den <= 4503599627370496) :
    browser_render_math_lerp_chan_typed a b 0 den = a /\ browser_render_math_lerp_chan_typed a b den den = b /\
    (den <= 2251799813685248 -> browser_render_math_lerp_chan_typed a b den (2 * den) = (a + b) / 2) := by
  refine And.intro ?_ (And.intro ?_ ?_)
  . rw [(lerp_eq ha hb hd (by omega) hm).1, Int.mul_zero, Int.zero_ediv]; omega
  . rw [(lerp_eq ha hb hd (show 0 <= den /\ den <= den by omega) hm).1, Int.mul_ediv_cancel _ (show Ne den 0 by omega)]
    omega
  . intro h
    rw [(lerp_eq ha hb (show 0 < 2 * den by omega) (by omega) (by omega)).1, Int.mul_ediv_mul_of_pos_left _ _ hd]
    omega

/-- Between increasing stops the ramp is monotone in the position, so a gradient never bands backwards, and its rise
from one position to the next is the exact ramp's, to within the one level that rounding can shift. -/
theorem lerp_chan_mono {a b n1 n2 den : Int} (ha : 0 <= a) (hab : a <= b) (hb : b <= 255) (hd : 0 < den)
    (h0 : 0 <= n1) (h1 : n1 <= n2) (h2 : n2 <= den) (hm : den <= 4503599627370496) :
    browser_render_math_lerp_chan_typed a b n1 den <= browser_render_math_lerp_chan_typed a b n2 den /\
    (b - a) * (n2 - n1) / den <=
      browser_render_math_lerp_chan_typed a b n2 den - browser_render_math_lerp_chan_typed a b n1 den /\
    browser_render_math_lerp_chan_typed a b n2 den - browser_render_math_lerp_chan_typed a b n1 den <=
      (b - a) * (n2 - n1) / den + 1 := by
  rw [(lerp_eq (by omega) (by omega) hd (by omega) hm).1, (lerp_eq (by omega) (by omega) hd (by omega) hm).1]
  have m := Int.ediv_le_ediv hd (Int.mul_le_mul_of_nonneg_left h1 (show 0 <= b - a by omega))
  have e : (b - a) * n2 = (b - a) * (n2 - n1) + (b - a) * n1 := by rw [<- Int.mul_add]; congr 1; omega
  have q1 := Int.mul_ediv_add_emod ((b - a) * n1) den
  have q2 := Int.mul_ediv_add_emod ((b - a) * n2) den
  have q3 := Int.mul_ediv_add_emod ((b - a) * (n2 - n1)) den
  have r1 := Int.emod_nonneg ((b - a) * n1) (show Ne den 0 by omega)
  have r2 := Int.emod_nonneg ((b - a) * n2) (show Ne den 0 by omega)
  have r3 := Int.emod_nonneg ((b - a) * (n2 - n1)) (show Ne den 0 by omega)
  have s1 := Int.emod_lt_of_pos ((b - a) * n1) hd
  have s2 := Int.emod_lt_of_pos ((b - a) * n2) hd
  have s3 := Int.emod_lt_of_pos ((b - a) * (n2 - n1)) hd
  generalize (b - a) * n1 / den = u1 at *
  generalize (b - a) * n2 / den = u2 at *
  generalize (b - a) * (n2 - n1) / den = u3 at *
  have k : den * (u2 - u1 - u3) = den * u2 - den * u1 - den * u3 := by rw [Int.mul_sub, Int.mul_sub]
  refine And.intro (by omega) (And.intro ?_ ?_)
  . have : 0 < u2 - u1 - u3 + 1 := Int.pos_of_mul_pos_right (a := den) (by rw [Int.mul_add, k]; omega) (by omega)
    omega
  . have : u2 - u1 - u3 < 2 := Int.lt_of_mul_lt_mul_left (a := den) (by rw [k]; omega) (by omega)
    omega

private theorem clampq_range {v : Int} (hv : Fx v) : 0 <= browser_render_math_clamp_px_typed v 0 65536 /\
    browser_render_math_clamp_px_typed v 0 65536 <= 65536 := by
  rw [clamp_px_eq hv fx0 (by unfold Fx; omega)]; (repeat' split) <;> omega

private theorem div_fx (a b : Int) : Fx (aFxDivInt a b) := by
  simp only [aFxDivInt]
  split
  . exact fx0
  . exact wrap_fx _

private theorem grad_frac_eq {x p0 p1 : Int} (h0 : 0 <= p0 /\ p0 <= 1048576) (h1 : p1 <= 1048576) (h : p0 < p1)
    (hx : 0 <= x /\ x <= 1048576) :
    browser_render_math_grad_frac_typed x p0 p1 = max 0 (min 65536 ((x - p0) * 65536 / (p1 - p0))) := by
  have e1 : aFxSubInt p1 p0 = p1 - p0 := sub_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)
  have e2 : aFxSubInt x p0 = x - p0 := sub_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)
  have e3 : aFxShlInt (x - p0) 16 = (x - p0) * 65536 := shl_eq (a := x - p0) 16 (by omega) (by unfold Fx; omega)
  have fd : Fx (p1 - p0) := by unfold Fx; omega
  have e4 : aFxDivInt ((x - p0) * 65536) (p1 - p0) = (x - p0) * 65536 / (p1 - p0) :=
    div_eq (by unfold Fx; omega) fd (by omega)
  have fq : Fx ((x - p0) * 65536 / (p1 - p0)) := by rw [<- e4]; exact div_fx _ _
  unfold browser_render_math_grad_frac_typed
  simp only [e1, e2, e3, e4, wr fd, lits.1, show Not (p1 - p0 <= 0) by omega, dite_false]
  rw [clamp_px_eq fq fx0 (by unfold Fx; omega)]
  (repeat' split) <;> omega

/-- The stop fraction is a valid Q16 weight for every fixnum input. For a position and two ordered stops up to sixteen
times the gradient length it is exactly `(x - p0) * 65536 / (p1 - p0)`, clamped to `[0, 65536]`. -/
theorem grad_frac_range (x p0 p1 : Int) :
    0 <= browser_render_math_grad_frac_typed x p0 p1 /\ browser_render_math_grad_frac_typed x p0 p1 <= 65536 /\
    (0 <= p0 -> p0 < p1 -> p1 <= 1048576 -> 0 <= x -> x <= 1048576 ->
      browser_render_math_grad_frac_typed x p0 p1 = max 0 (min 65536 ((x - p0) * 65536 / (p1 - p0)))) := by
  have range : 0 <= browser_render_math_grad_frac_typed x p0 p1 /\
      browser_render_math_grad_frac_typed x p0 p1 <= 65536 := by
    unfold browser_render_math_grad_frac_typed
    dsimp only
    split
    . exact And.intro (by omega) (by omega)
    . exact clampq_range (div_fx _ _)
  refine And.intro range.1 (And.intro range.2 ?_)
  intro h0 h h1 hx0 hx1
  exact grad_frac_eq (by omega) h1 h (by omega)

/-- Zero division by zero across all stop ranges: a collapsed or reversed range selects the far stop without dividing,
and every other range divides by `p1 - p0 >= 1`. -/
theorem grad_frac_divisor_positive {x p0 p1 : Int} (h0 : 0 <= p0 /\ p0 <= 1048576) (h1 : 0 <= p1 /\ p1 <= 1048576) :
    (p1 <= p0 /\ browser_render_math_grad_frac_typed x p0 p1 = 65536) \/
    (1 <= p1 - p0 /\ browser_render_math_grad_frac_typed x p0 p1 =
      browser_render_math_clamp_px_typed (aFxDivInt (aFxShlInt (aFxSubInt x p0) 16) (p1 - p0)) 0 65536) := by
  have e : aFxSubInt p1 p0 = p1 - p0 := sub_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)
  unfold browser_render_math_grad_frac_typed
  simp only [e, wr (show Fx (p1 - p0) by unfold Fx; omega), lits.1]
  by_cases h : p1 <= p0
  . exact Or.inl (And.intro h (by simp only [show p1 - p0 <= 0 by omega, dite_true]))
  . exact Or.inr (And.intro (by omega) (by simp only [show Not (p1 - p0 <= 0) by omega, dite_false]))

/-- Q16 interpolation yields a valid 8-bit channel for every fixnum input. -/
theorem lerp_q16_range (a b f : Int) :
    0 <= browser_render_math_lerp_q16_typed a b f /\ browser_render_math_lerp_q16_typed a b f <= 255 := by
  exact clamp8_range (wrap_fx _)

/-- For 8-bit stops and any weight from `grad-frac`, Q16 interpolation is exactly `a + (b - a) * f / 65536`, rounded
down. It stays between the stops and hits both. -/
theorem lerp_q16_between {a b f : Int} (ha : 0 <= a /\ a <= 255) (hb : 0 <= b /\ b <= 255) (hf : 0 <= f /\ f <= 65536) :
    min a b <= browser_render_math_lerp_q16_typed a b f /\ browser_render_math_lerp_q16_typed a b f <= max a b /\
    (f = 0 -> browser_render_math_lerp_q16_typed a b f = a) /\
    (f = 65536 -> browser_render_math_lerp_q16_typed a b f = b) /\
    browser_render_math_lerp_q16_typed a b f = a + (b - a) * f / 65536 := by
  have k := lerp_eq ha hb (show (0 : Int) < 65536 by omega) hf (by omega)
  have u := Int.mul_le_mul_of_nonneg_right (show b - a <= 255 by omega) hf.1
  have v := Int.mul_le_mul_of_nonneg_right (show -255 <= b - a by omega) hf.1
  have c1 := k.2.1
  have c2 := k.2.2
  have z0 : f = 0 -> (b - a) * f = 0 := by intro h; rw [h, Int.mul_zero]
  have z1 : f = 65536 -> (b - a) * f = (b - a) * 65536 := by intro h; rw [h]
  have e1 : aFxSubInt b a = b - a := sub_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)
  have e2 : aFxMulInt (b - a) f = (b - a) * f := mul_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)
  have e3 : aFxShrInt ((b - a) * f) 16 = (b - a) * f / 65536 := shr_eq 16 (by omega) (by unfold Fx; omega)
  clear k
  have e4 : aFxAddInt a ((b - a) * f / 65536) = a + (b - a) * f / 65536 :=
    add_eq (by unfold Fx; omega) (by unfold Fx; omega) (by unfold Fx; omega)
  simp only [browser_render_math_lerp_q16_typed, e1, e2, e3, e4]
  generalize (b - a) * f = q at *
  rw [clamp8_id (by by_cases h : a <= b
                    . have := c1 h; omega
                    . have := c2 (by omega); omega)]
  by_cases h : a <= b
  . have := c1 h
    refine And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ rfl))) <;> omega
  . have := c2 (by omega)
    refine And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ rfl))) <;> omega

/-! ## Section 5: Axiom audit -/

#print axioms pn17_pack_bounds
#print axioms pn17_pack_roundtrip
#print axioms pe_pack_bounds
#print axioms pe_pack_roundtrip
#print axioms num_ovf_next_exact
#print axioms num_iv_next_bounds
#print axioms num_fv_next_bounds
#print axioms adj_box_nonneg
#print axioms box_sizing_roundtrip
#print axioms add_box_covers_padding
#print axioms clamp_content_ge_min_px
#print axioms clamp_content_ge_min_pct
#print axioms clamp_content_le_max_px
#print axioms clamp_content_le_max_pct
#print axioms clamp_content_min_beats_max
#print axioms clamp_content_nonneg
#print axioms clamp_content_exact
#print axioms clamp_content_inside_id
#print axioms q4_end_exact
#print axioms clip_span_bounds
#print axioms clip_span_sound
#print axioms clip_span_complete
#print axioms clip_span_empty
#print axioms px_floor_exact
#print axioms px_off_value
#print axioms px_off_in_bounds
#print axioms px_off_row_step
#print axioms blit_u64_store_in_bounds
#print axioms fill_end_exact
#print axioms fill_end_aval_no_trap
#print axioms fill_row_in_bounds
#print axioms pat_range_base_in_bounds
#print axioms pat_range_base_complete
#print axioms band_lo_exact
#print axioms band_hi_exact
#print axioms band_guard_in_bounds
#print axioms band_guard_complete
#print axioms div255_raw_exact
#print axioms div255_exact_range
#print axioms div255_exact_mono
#print axioms blend_chan_range
#print axioms lerp_chan_den_nonpos
#print axioms lerp_chan_between
#print axioms lerp_chan_endpoints
#print axioms lerp_chan_mono
#print axioms grad_frac_range
#print axioms grad_frac_divisor_positive
#print axioms lerp_q16_range
#print axioms lerp_q16_between

end BrowserRenderMath
