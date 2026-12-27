-- @alien-proof: proof-of-extracted
/- Host split-FP32 round trip over the fresh typed extraction of train_planner_core.aln.
   The CUDA kernels are not extracted; assembly and host ABI tests are separate checks. -/

import AlienPrelude
import AlienTypedPrelude
import TrainPlannerExtracted

namespace TrainPlannerProof

open AlienPrelude
open AlienTypedPrelude
open TrainPlannerExtracted.AlienNative

/-! Fixnum arithmetic used by the extracted codec. -/

private abbrev FX_LIM : Int := 1152921504606846975
private abbrev FX_NEG : Int := -1152921504606846976

private theorem inFix61_of_bounds {n : Int} (h1 : FX_NEG ≤ n) (h2 : n ≤ FX_LIM) : alienInFix61 n := by
  unfold alienInFix61 aFxHalf FX_NEG FX_LIM at *; omega

private theorem i64_toInt_ofInt {n : Int} (h1 : FX_NEG ≤ n) (h2 : n ≤ FX_LIM) :
    (Int64.ofInt n).toInt = n :=
  alien_i64_ofInt_toInt (by unfold FX_NEG at h1; omega) (by unfold FX_LIM at h2; omega)

private theorem fx61_ofInt_eq {n : Int} (h1 : FX_NEG ≤ n) (h2 : n ≤ FX_LIM) :
    aFx61OfInt n = Int64.ofInt n := by
  unfold aFx61OfInt
  rw [alien_fxWrap_of_bounds (inFix61_of_bounds h1 h2)]

private theorem fx61_add_eq {a b : Int}
    (ha1 : FX_NEG ≤ a) (ha2 : a ≤ FX_LIM) (hb1 : FX_NEG ≤ b) (hb2 : b ≤ FX_LIM)
    (hs1 : FX_NEG ≤ a + b) (hs2 : a + b ≤ FX_LIM) :
    aFx61Add (Int64.ofInt a) (Int64.ofInt b) = Int64.ofInt (a + b) := by
  unfold aFx61Add aFxAddInt
  rw [i64_toInt_ofInt ha1 ha2, i64_toInt_ofInt hb1 hb2,
      alien_fxWrap_of_bounds (inFix61_of_bounds ha1 ha2),
      alien_fxWrap_of_bounds (inFix61_of_bounds hb1 hb2),
      alien_fxWrap_of_bounds (inFix61_of_bounds hs1 hs2)]
  exact fx61_ofInt_eq hs1 hs2

private theorem fx61_add_nat {a b : Nat}
    (ha : (a : Int) ≤ FX_LIM) (hb : (b : Int) ≤ FX_LIM) (hs : ((a + b : Nat) : Int) ≤ FX_LIM) :
    aFx61Add (Int64.ofInt (a : Int)) (Int64.ofInt (b : Int)) = Int64.ofInt ((a + b : Nat) : Int) := by
  have h := fx61_add_eq (a := (a : Int)) (b := (b : Int))
    (by unfold FX_NEG; omega) ha (by unfold FX_NEG; omega) hb (by unfold FX_NEG; omega) (by omega)
  simpa [Int.natCast_add] using h

private theorem fx61_sub_eq {a b : Int}
    (ha1 : FX_NEG ≤ a) (ha2 : a ≤ FX_LIM) (hb1 : FX_NEG ≤ b) (hb2 : b ≤ FX_LIM)
    (hs1 : FX_NEG ≤ a - b) (hs2 : a - b ≤ FX_LIM) :
    aFx61Sub (Int64.ofInt a) (Int64.ofInt b) = Int64.ofInt (a - b) := by
  unfold aFx61Sub aFxSubInt
  rw [i64_toInt_ofInt ha1 ha2, i64_toInt_ofInt hb1 hb2,
      alien_fxWrap_of_bounds (inFix61_of_bounds ha1 ha2),
      alien_fxWrap_of_bounds (inFix61_of_bounds hb1 hb2),
      alien_fxWrap_of_bounds (inFix61_of_bounds hs1 hs2)]
  exact fx61_ofInt_eq hs1 hs2

private theorem fx61_mul_eq {a b : Int}
    (ha1 : FX_NEG ≤ a) (ha2 : a ≤ FX_LIM) (hb1 : FX_NEG ≤ b) (hb2 : b ≤ FX_LIM)
    (hs1 : FX_NEG ≤ a * b) (hs2 : a * b ≤ FX_LIM) :
    aFx61Mul (Int64.ofInt a) (Int64.ofInt b) = Int64.ofInt (a * b) := by
  unfold aFx61Mul aFxMulInt
  rw [i64_toInt_ofInt ha1 ha2, i64_toInt_ofInt hb1 hb2,
      alien_fxWrap_of_bounds (inFix61_of_bounds ha1 ha2),
      alien_fxWrap_of_bounds (inFix61_of_bounds hb1 hb2),
      alien_fxWrap_of_bounds (inFix61_of_bounds hs1 hs2)]
  exact fx61_ofInt_eq hs1 hs2

private theorem fx61_and_nat_eq {a b : Nat}
    (ha : (a : Int) ≤ FX_LIM) (hb : (b : Int) ≤ FX_LIM) :
    aFx61And (Int64.ofInt (a : Int)) (Int64.ofInt (b : Int)) = Int64.ofInt ((a &&& b : Nat) : Int) := by
  unfold aFx61And aFxAndInt
  rw [i64_toInt_ofInt (by unfold FX_NEG; omega) ha, i64_toInt_ofInt (by unfold FX_NEG; omega) hb]
  have ham : (a : Int).emod aFxModVal = (a : Int) :=
    Int.emod_eq_of_lt (Int.natCast_nonneg a) (by unfold aFxModVal FX_LIM at *; omega)
  have hbm : (b : Int).emod aFxModVal = (b : Int) :=
    Int.emod_eq_of_lt (Int.natCast_nonneg b) (by unfold aFxModVal FX_LIM at *; omega)
  rw [ham, hbm, Int.toNat_natCast, Int.toNat_natCast]
  have hle : a &&& b ≤ a := Nat.and_le_left
  change aFx61OfInt (aFxWrap ((a &&& b : Nat) : Int)) = Int64.ofInt ((a &&& b : Nat) : Int)
  rw [alien_fxWrap_of_bounds (inFix61_of_bounds (by unfold FX_NEG; omega) (by omega))]
  exact fx61_ofInt_eq (by unfold FX_NEG; omega) (by omega)

private theorem fx61_and_signed_mask {a : Int} {k : Nat}
    (ha1 : FX_NEG ≤ a) (ha2 : a ≤ FX_LIM) (hk : k ≤ 60) :
    aFx61And (Int64.ofInt a) (Int64.ofInt ((2 ^ k - 1 : Nat) : Int)) =
      Int64.ofInt (a % ((2 ^ k : Nat) : Int)) := by
  have hp : 2 ^ k ≤ 2 ^ 60 := Nat.pow_le_pow_right (by omega) hk
  have hm : ((2 ^ k - 1 : Nat) : Int) ≤ FX_LIM := by unfold FX_LIM; omega
  unfold aFx61And aFxAndInt
  rw [i64_toInt_ofInt ha1 ha2, i64_toInt_ofInt (by unfold FX_NEG; omega) hm]
  have hbm : (((2 ^ k - 1 : Nat) : Int)).emod aFxModVal = ((2 ^ k - 1 : Nat) : Int) :=
    Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
  rw [hbm, Int.toNat_natCast]
  have ham0 : 0 ≤ a.emod aFxModVal := Int.emod_nonneg a (by unfold aFxModVal; omega)
  have hand : (a.emod aFxModVal).toNat &&& (2 ^ k - 1) = (a.emod aFxModVal).toNat % 2 ^ k :=
    Nat.and_two_pow_sub_one_eq_mod _ k
  rw [hand]
  have hcast : (((a.emod aFxModVal).toNat % 2 ^ k : Nat) : Int) = a % ((2 ^ k : Nat) : Int) := by
    rw [Int.natCast_emod, Int.toNat_of_nonneg ham0]
    have hdvd : ((2 ^ k : Nat) : Int) ∣ aFxModVal := by
      unfold aFxModVal
      have h1 : 2 ^ k ∣ 2 ^ 61 := Nat.pow_dvd_pow 2 (by omega)
      exact Int.natCast_dvd_natCast.mpr h1
    exact Int.emod_emod_of_dvd a hdvd
  change aFx61OfInt (aFxWrap (((a.emod aFxModVal).toNat % 2 ^ k : Nat) : Int)) = Int64.ofInt (a % ((2 ^ k : Nat) : Int))
  rw [hcast]
  have hlt : a % ((2 ^ k : Nat) : Int) < ((2 ^ k : Nat) : Int) :=
    Int.emod_lt_of_pos a (by have := Nat.two_pow_pos k; omega)
  have hnn : 0 ≤ a % ((2 ^ k : Nat) : Int) :=
    Int.emod_nonneg a (by have := Nat.two_pow_pos k; omega)
  rw [alien_fxWrap_of_bounds (inFix61_of_bounds (by unfold FX_NEG; omega) (by unfold FX_LIM; omega))]
  exact fx61_ofInt_eq (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)

private theorem fx61_shr_nat_eq {a k : Nat}
    (ha : (a : Int) ≤ FX_LIM) (hk : k < 61) :
    aFx61Shr (Int64.ofInt (a : Int)) (Int64.ofInt (k : Int)) = Int64.ofInt ((a >>> k : Nat) : Int) := by
  unfold aFx61Shr aFxShrInt
  have hwa : aFxWrap (a : Int) = (a : Int) :=
    alien_fxWrap_of_bounds (inFix61_of_bounds (by unfold FX_NEG; omega) ha)
  have hwk : aFxWrap (k : Int) = (k : Int) :=
    alien_fxWrap_of_bounds (inFix61_of_bounds (by unfold FX_NEG; omega) (by unfold FX_LIM; omega))
  rw [i64_toInt_ofInt (by unfold FX_NEG; omega) ha,
      i64_toInt_ofInt (by unfold FX_NEG; omega) (by unfold FX_LIM; omega),
      hwa, hwk]
  have hk64 : (k : Int).emod 64 = (k : Int) := Int.emod_eq_of_lt (Int.natCast_nonneg k) (by omega)
  rw [hk64, Int.toNat_natCast]
  dsimp only
  have hdiv : (a : Int).fdiv ((2 : Int) ^ k) = ((a >>> k : Nat) : Int) := by
    rw [Nat.shiftRight_eq_div_pow]
    have hp : (2 : Int) ^ k = ((2 ^ k : Nat) : Int) := by simp
    rw [hp]
    change Int.fdiv (Int.ofNat a) (Int.ofNat (2 ^ k)) = Int.ofNat (a / 2 ^ k)
    unfold Int.fdiv; cases a <;> cases (2 ^ k) <;> simp
  rw [hdiv]
  have hle : ((a >>> k : Nat) : Int) ≤ (a : Int) :=
    Int.ofNat_le.mpr (by rw [Nat.shiftRight_eq_div_pow]; exact Nat.div_le_self a _)
  have hn : FX_NEG ≤ ((a >>> k : Nat) : Int) :=
    Int.le_trans (by decide) (Int.natCast_nonneg _)
  have hm := Int.le_trans hle ha
  rw [alien_fxWrap_of_bounds (inFix61_of_bounds hn hm)]
  exact fx61_ofInt_eq hn hm

private theorem fx61_shrLit_nat_eq {a k : Nat}
    (ha : (a : Int) ≤ FX_LIM) (hk : k < 61) :
    aFx61ShrLit (Int64.ofInt (a : Int)) (k : Int) = Int64.ofInt ((a >>> k : Nat) : Int) := by
  have h := fx61_shr_nat_eq ha hk
  unfold aFx61Shr at h
  unfold aFx61ShrLit
  have hk_to : (Int64.ofInt (k : Int)).toInt = (k : Int) :=
    i64_toInt_ofInt (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
  rw [hk_to] at h
  exact h

/-! Split-FP32 round trip. -/

private theorem pack_bf16_nat (u : Nat) (hu : u < 4294967296) :
    train_planner_core_split_fp32_pack_bf16 (Int64.ofInt (u : Int)) =
      Int64.ofInt ((((u + 32768) / 65536) % 65536 : Nat) : Int) := by
  unfold train_planner_core_split_fp32_pack_bf16
  have h1 : aFx61And (Int64.ofInt (u : Int)) (Int64.ofInt 4294967295) = Int64.ofInt (u : Int) := by
    have h := fx61_and_signed_mask (a := (u : Int)) (k := 32)
      (by unfold FX_NEG; omega) (by unfold FX_LIM; omega) (by omega)
    have hm : (u : Int) % ((2 ^ 32 : Nat) : Int) = (u : Int) := Int.emod_eq_of_lt (by omega) (by omega)
    rw [hm] at h; exact h
  have h2 : aFx61Add (Int64.ofInt (u : Int)) (Int64.ofInt 32768) = Int64.ofInt ((u + 32768 : Nat) : Int) :=
    fx61_add_nat (a := u) (b := 32768) (by unfold FX_LIM; omega) (by unfold FX_LIM; omega) (by unfold FX_LIM; omega)
  have h3 : aFx61ShrLit (Int64.ofInt ((u + 32768 : Nat) : Int)) 16 = Int64.ofInt (((u + 32768) >>> 16 : Nat) : Int) :=
    fx61_shrLit_nat_eq (a := u + 32768) (k := 16) (by unfold FX_LIM; omega) (by omega)
  rw [h1, h2, h3, Nat.shiftRight_eq_div_pow]
  have h4 := fx61_and_signed_mask (a := (((u + 32768) / 2 ^ 16 : Nat) : Int)) (k := 16)
    (by unfold FX_NEG; omega) (by unfold FX_LIM; omega) (by omega)
  have hm4 : (((u + 32768) / 2 ^ 16 : Nat) : Int) % ((2 ^ 16 : Nat) : Int) =
      ((((u + 32768) / 65536) % 65536 : Nat) : Int) := by
    rw [← Int.natCast_emod]
  rw [hm4] at h4; exact h4

private theorem pack_lo16_nat (u : Nat) (hu : u < 4294967296) :
    train_planner_core_split_fp32_pack_lo16 (Int64.ofInt (u : Int)) =
      Int64.ofInt ((u % 65536 : Nat) : Int) := by
  unfold train_planner_core_split_fp32_pack_lo16
  have h := fx61_and_signed_mask (a := (u : Int)) (k := 16)
    (by unfold FX_NEG; omega) (by unfold FX_LIM; omega) (by omega)
  have hm : (u : Int) % ((2 ^ 16 : Nat) : Int) = ((u % 65536 : Nat) : Int) := by
    rw [← Int.natCast_emod]
  rw [hm] at h; exact h

private theorem unpack_nat (bf lo : Nat) (hbf : bf < 65536) (hlo : lo < 65536) :
    train_planner_core_split_fp32_unpack (Int64.ofInt (bf : Int)) (Int64.ofInt (lo : Int)) =
      Int64.ofInt ((((bf : Int) * 65536 + (if lo ≥ 32768 then (lo : Int) - 65536 else (lo : Int))) % 4294967296)) := by
  unfold train_planner_core_split_fp32_unpack
  have hlo16 : aFx61And (Int64.ofInt (lo : Int)) (Int64.ofInt 65535) = Int64.ofInt (lo : Int) := by
    have h := fx61_and_signed_mask (a := (lo : Int)) (k := 16)
      (by unfold FX_NEG; omega) (by unfold FX_LIM; omega) (by omega)
    have hm : (lo : Int) % ((2 ^ 16 : Nat) : Int) = (lo : Int) := Int.emod_eq_of_lt (by omega) (by omega)
    rw [hm] at h; exact h
  have hbf16 : aFx61And (Int64.ofInt (bf : Int)) (Int64.ofInt 65535) = Int64.ofInt (bf : Int) := by
    have h := fx61_and_signed_mask (a := (bf : Int)) (k := 16)
      (by unfold FX_NEG; omega) (by unfold FX_LIM; omega) (by omega)
    have hm : (bf : Int) % ((2 ^ 16 : Nat) : Int) = (bf : Int) := Int.emod_eq_of_lt (by omega) (by omega)
    rw [hm] at h; exact h
  have hbit : aFx61And (Int64.ofInt (lo : Int)) (Int64.ofInt 32768) =
      Int64.ofInt (if lo ≥ 32768 then 32768 else 0) := by
    have h1 := fx61_and_nat_eq (a := lo) (b := 32768) (by unfold FX_LIM; omega) (by unfold FX_LIM; omega)
    have h2 : lo &&& 32768 = if lo ≥ 32768 then 32768 else 0 := by
      apply Nat.eq_of_testBit_eq
      intro i
      rw [Nat.testBit_and]
      by_cases hi : i = 15
      · subst hi
        have htb1 : Nat.testBit 32768 15 = true := by decide
        have htb0 : Nat.testBit 0 15 = false := by decide
        have hlo15 : Nat.testBit lo 15 = decide (lo ≥ 32768) := by
          rw [Nat.testBit, Nat.shiftRight_eq_div_pow]
          have hq : lo / 2 ^ 15 = 0 ∨ lo / 2 ^ 15 = 1 := by omega
          rcases hq with hq | hq <;> simp [hq] <;> omega
        by_cases hge : lo ≥ 32768 <;> simp [hge, htb1, htb0, hlo15]
      · have htb : Nat.testBit 32768 i = false := by
          rw [Nat.testBit, Nat.shiftRight_eq_div_pow]
          by_cases hlt : i < 15
          · have h2k : 2 ^ 15 / 2 ^ i = 2 ^ (15 - i) := by
              rw [Nat.pow_div (Nat.le_of_lt hlt) (by omega)]
            have hge1 : 1 ≤ 15 - i := by omega
            have heven : (2 ^ (15 - i)) % 2 = 0 := by
              rw [← Nat.pow_sub_mul_pow 2 hge1]; simp
            have h32768 : (32768 : Nat) = 2 ^ 15 := rfl
            rw [h32768, h2k]; simp [heven]
          · have hpow : 32768 < 2 ^ i := by
              have := Nat.pow_le_pow_right (by omega : 0 < 2) (by omega : 16 ≤ i); omega
            rw [Nat.div_eq_of_lt hpow]; rfl
        by_cases hge : lo ≥ 32768 <;> simp [hge, htb]
    rw [h2] at h1
    by_cases hge : lo ≥ 32768 <;> simp [hge] at h1 ⊢ <;> exact h1
  simp only [hlo16, hbf16, hbit]
  by_cases hge : lo ≥ 32768
  · simp only [hge, ↓reduceIte]
    have hm1 : aFx61Mul (Int64.ofInt 32768) (Int64.ofInt 2) = Int64.ofInt 65536 :=
      fx61_mul_eq (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
        (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
        (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
    have hs1 : aFx61Sub (Int64.ofInt (lo : Int)) (Int64.ofInt 65536) = Int64.ofInt ((lo : Int) - 65536) :=
      fx61_sub_eq (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
        (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
        (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
    have hm2 : aFx61Mul (Int64.ofInt (bf : Int)) (Int64.ofInt 65536) = Int64.ofInt ((bf : Int) * 65536) :=
      fx61_mul_eq (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
        (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
        (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
    have ha1 : aFx61Add (Int64.ofInt ((bf : Int) * 65536)) (Int64.ofInt ((lo : Int) - 65536)) =
        Int64.ofInt ((bf : Int) * 65536 + ((lo : Int) - 65536)) :=
      fx61_add_eq (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
        (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
        (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
    rw [hm1, hs1, hm2, ha1]
    exact fx61_and_signed_mask (a := (bf : Int) * 65536 + ((lo : Int) - 65536)) (k := 32)
      (by unfold FX_NEG; omega) (by unfold FX_LIM; omega) (by omega)
  · simp only [hge, ↓reduceIte]
    have hm1 : aFx61Mul (Int64.ofInt 0) (Int64.ofInt 2) = Int64.ofInt 0 :=
      fx61_mul_eq (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
        (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
        (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
    have hs1 : aFx61Sub (Int64.ofInt (lo : Int)) (Int64.ofInt 0) = Int64.ofInt (lo : Int) := by
      simpa using fx61_sub_eq (a := (lo : Int)) (b := 0)
        (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
        (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
        (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
    have hm2 : aFx61Mul (Int64.ofInt (bf : Int)) (Int64.ofInt 65536) = Int64.ofInt ((bf : Int) * 65536) :=
      fx61_mul_eq (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
        (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
        (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
    have ha1 : aFx61Add (Int64.ofInt ((bf : Int) * 65536)) (Int64.ofInt (lo : Int)) =
        Int64.ofInt ((bf : Int) * 65536 + (lo : Int)) :=
      fx61_add_eq (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
        (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
        (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)
    rw [hm1, hs1, hm2, ha1]
    exact fx61_and_signed_mask (a := (bf : Int) * 65536 + (lo : Int)) (k := 32)
      (by unfold FX_NEG; omega) (by unfold FX_LIM; omega) (by omega)

/-- Decoding the two extracted host codec fields recovers every binary32 bit pattern,
    including midpoint ties, signed zeros, subnormals, and NaN payloads. -/
theorem split_fp32_bijection_all_2p32 (u : Nat) (hu : u < 4294967296) :
    (train_planner_core_split_fp32_unpack
      (train_planner_core_split_fp32_pack_bf16 (Int64.ofInt (u : Int)))
      (train_planner_core_split_fp32_pack_lo16 (Int64.ofInt (u : Int)))).toInt = (u : Int) := by
  rw [pack_bf16_nat u hu, pack_lo16_nat u hu,
      unpack_nat _ _ (Nat.mod_lt _ (by omega)) (Nat.mod_lt _ (by omega))]
  rw [i64_toInt_ofInt (by unfold FX_NEG; omega) (by unfold FX_LIM; omega)]
  have hq : u = 65536 * (u / 65536) + u % 65536 := (Nat.div_add_mod u 65536).symm
  have hqlt : u / 65536 < 65536 := by omega
  have hrlt : u % 65536 < 65536 := Nat.mod_lt u (by omega)
  by_cases hge : u % 65536 ≥ 32768
  · simp only [hge, ↓reduceIte]
    have hdiv : (u + 32768) / 65536 = u / 65536 + 1 := by omega
    rw [hdiv]
    by_cases hwrap : u / 65536 + 1 = 65536
    · rw [hwrap]; simp; omega
    · have hmod : (u / 65536 + 1) % 65536 = u / 65536 + 1 := Nat.mod_eq_of_lt (by omega)
      rw [hmod]
      have heq : (↑(u / 65536 + 1) : Int) * 65536 + (↑(u % 65536) - 65536) = (u : Int) := by omega
      rw [heq]; exact Int.emod_eq_of_lt (by omega) (by omega)
  · simp only [hge, ↓reduceIte]
    have hdiv : (u + 32768) / 65536 = u / 65536 := by omega
    rw [hdiv, Nat.mod_eq_of_lt hqlt]
    have heq : (↑(u / 65536) : Int) * 65536 + ↑(u % 65536) = (u : Int) := by omega
    rw [heq]; exact Int.emod_eq_of_lt (by omega) (by omega)

end TrainPlannerProof
