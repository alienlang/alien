/-
  WireCheckedProof: Mechanically checked Lean 4 (Init-only, 0 sorry, 0 sorryAx)
  formal proofs for `lib/wasm_checked.aln` and `lib/hpack_checked.aln`,
  extracted directly into `WireCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import WireCheckedExtracted

namespace WireCheckedProof
open AlienPrelude WireCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Shared Byte-Buffer & Base-128 Helpers -/

private theorem u8Wrap_of_range {b : Int} (h0 : 0 ≤ b) (h1 : b ≤ 255) : aU8Wrap b = b := by
  unfold aU8Wrap; have : b % 256 = b := Int.emod_eq_of_lt h0 (by omega); omega

private theorem u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem u8Len_make (n v : Int) (hn : 0 ≤ n) :
    aU8VecLenTyped (aU8VecMakeTyped n v) = n := by
  unfold aU8VecLenTyped aU8VecMakeTyped
  simp only [show ¬ (n < 0) by omega, ↓reduceIte, List.length_replicate, Int.ofNat_eq_natCast]; omega

private theorem u8Ref_bounds (xs : List Int) (i : Int) :
    0 ≤ aU8VecRefTyped xs i ∧ aU8VecRefTyped xs i ≤ 255 := by
  unfold aU8VecRefTyped aU8Wrap; dsimp only; split <;> (try split) <;> omega

private theorem u8Ref_nonneg (xs : List Int) (i : Int) : 0 ≤ aU8VecRefTyped xs i :=
  (u8Ref_bounds xs i).1

private theorem u8Ref_set_same (xs : List Int) (i v : Int) (hi0 : 0 ≤ i)
    (hi1 : i < aU8VecLenTyped xs) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) :
    aU8VecRefTyped (aU8VecSetTyped xs i v) i = v := by
  rw [show aU8VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aU8VecRefTyped aU8VecSetTyped; have hlt : i.toNat < xs.length := by omega
  simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some]
  rw [u8Wrap_of_range hv0 hv1, u8Wrap_of_range hv0 hv1]

private theorem u8Ref_set_ne (xs : List Int) (i j v : Int) (hi0 : 0 ≤ i) (hj0 : 0 ≤ j) (hne : j ≠ i) :
    aU8VecRefTyped (aU8VecSetTyped xs i v) j = aU8VecRefTyped xs j := by
  unfold aU8VecRefTyped aU8VecSetTyped
  simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
             List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]

private theorem fdiv_pos_eq (v m : Int) (hm : 0 ≤ m) : Int.fdiv v m = v / m := by
  rw [Int.fdiv_eq_ediv]; simp [hm]

private theorem fmod_pos_eq (v m : Int) (hm : 0 ≤ m) : Int.fmod v m = v % m := by
  rw [Int.fmod_eq_emod]; simp [hm]

private theorem wasm_put_eq (xs : List Int) (wp b : Int) (h0 : 0 ≤ wp)
    (h1 : wp < aU8VecLenTyped xs) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    wasm_checked_put_u8_typed xs wp b = aU8VecSetTyped xs wp b := by
  unfold wasm_checked_put_u8_typed
  simp only [show ((((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped xs))) && (decide (b ≥ 0))) &&
                   (decide (b ≤ 255))) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
             ↓reduceDIte]

private theorem wasm_get_eq (xs : List Int) (i : Int) (h0 : 0 ≤ i) (h1 : i < aU8VecLenTyped xs) :
    wasm_checked_get_u8_typed xs i = aU8VecRefTyped xs i := by
  unfold wasm_checked_get_u8_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped xs))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem hpack_put_eq (xs : List Int) (wp b : Int) (h0 : 0 ≤ wp)
    (h1 : wp < aU8VecLenTyped xs) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    hpack_checked_put_u8_typed xs wp b = aU8VecSetTyped xs wp b :=
  wasm_put_eq xs wp b h0 h1 hb0 hb1

private theorem hpack_get_eq (xs : List Int) (i : Int) (h0 : 0 ≤ i) (h1 : i < aU8VecLenTyped xs) :
    hpack_checked_get_u8_typed xs i = aU8VecRefTyped xs i :=
  wasm_get_eq xs i h0 h1

private theorem u8_oob3_false (buf : List Int) (p e : Int)
    (h0 : 0 ≤ p) (h1 : p < e) (h2 : e ≤ aU8VecLenTyped buf) :
    (((decide (p < 0)) || (decide (p ≥ e))) || (decide (p ≥ aU8VecLenTyped buf))) = false := by
  simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega

private theorem u8_oob4_false (buf : List Int) (p e : Int)
    (h0 : 0 ≤ p) (h1 : p < e) (h2 : e ≤ aU8VecLenTyped buf) :
    ((((decide (p < 0)) || (decide (e < 0))) || (decide (e > aU8VecLenTyped buf))) || (decide (p ≥ e))) = false := by
  simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega

private theorem pow128_pos (k : Nat) : 0 < (128 : Int) ^ k := by
  induction k with
  | zero => decide
  | succ k ih => rw [Int.pow_succ]; omega

private theorem base128_step_arith (k1 : Nat) (v step mult acc : Int)
    (hk1 : 1 ≤ k1) (hst0 : 0 ≤ step) (hmult : mult = (128 : Int) ^ step.toNat)
    (hvlt : v < (128 : Int) ^ (k1 + 1)) (hv5 : step + ((k1 + 1 : Nat) : Int) = 5 → v < 16 * (128 : Int) ^ k1) :
    v / 128 < (128 : Int) ^ k1 ∧ ((step + 1) + (k1 : Int) = 5 → v / 128 < 16 * (128 : Int) ^ (k1 - 1)) ∧
    mult * 128 = (128 : Int) ^ (step + 1).toNat ∧
    (acc + (v % 128 + 128 - 128) * mult) + (v / 128) * (mult * 128) = acc + v * mult := by
  refine ⟨by rw [Int.pow_succ] at hvlt; omega, fun h5 => ?_,
          by rw [show (step + 1).toNat = step.toNat + 1 by omega, Int.pow_succ, hmult], ?_⟩
  · have hprev := hv5 (by omega)
    have hp : (128 : Int) ^ k1 = (128 : Int) ^ (k1 - 1) * 128 := by
      rw [show k1 = k1 - 1 + 1 by omega]; exact Int.pow_succ 128 (k1 - 1)
    rw [hp] at hprev; omega
  · rw [show v % 128 + 128 - 128 = v % 128 by omega,
        show (v / 128) * (mult * 128) = (128 * (v / 128)) * mult by
          rw [Int.mul_comm mult 128, ← Int.mul_assoc, Int.mul_comm (v / 128) 128],
        Int.add_assoc, ← Int.add_mul, show v % 128 + 128 * (v / 128) = v by omega]

/-! ## Section 1: Wasm LEB128 u32 & s32 -/

theorem wasm_leb_u32_size_bounds (v : Int) :
    (0 ≤ v ∧ v ≤ 4294967295 →
      1 ≤ wasm_checked_leb_u32_size_typed v ∧ wasm_checked_leb_u32_size_typed v ≤ 5 ∧
      ((v < 128 → wasm_checked_leb_u32_size_typed v = 1) ∧
       (128 ≤ v ∧ v < 16384 → wasm_checked_leb_u32_size_typed v = 2) ∧
       (16384 ≤ v ∧ v < 2097152 → wasm_checked_leb_u32_size_typed v = 3) ∧
       (2097152 ≤ v ∧ v < 268435456 → wasm_checked_leb_u32_size_typed v = 4) ∧
       (268435456 ≤ v → wasm_checked_leb_u32_size_typed v = 5))) ∧
    ((v < 0 ∨ v > 4294967295) → wasm_checked_leb_u32_size_typed v = 0) := by
  unfold wasm_checked_leb_u32_size_typed; repeat (first | split | omega)

private theorem leb_u32_size_1_5 {v : Int} (h0 : 0 ≤ v) (h1 : v ≤ 4294967295) :
    1 ≤ wasm_checked_leb_u32_size_typed v ∧ wasm_checked_leb_u32_size_typed v ≤ 5 :=
  let h := (wasm_leb_u32_size_bounds v).1 ⟨h0, h1⟩; ⟨h.1, h.2.1⟩

private theorem write_leb_digits_props (k : Nat) :
    ∀ (out : List Int) (wp v : Int),
      aU8VecLenTyped (wasm_checked_write_leb_digits_typed out wp v (k : Int) (by omega)) = aU8VecLenTyped out ∧
      (∀ j, 0 ≤ j → (j < wp ∨ wp + (k : Int) ≤ j) →
        aU8VecRefTyped (wasm_checked_write_leb_digits_typed out wp v (k : Int) (by omega)) j = aU8VecRefTyped out j) := by
  induction k with
  | zero => intro out wp v; rw [wasm_checked_write_leb_digits_typed]; simp
  | succ k ih =>
    intro out wp v; rw [wasm_checked_write_leb_digits_typed]
    simp only [show ¬ ((k + 1 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    have hk : ((k + 1 : Nat) : Int) - 1 = (k : Int) := by omega
    split <;> split
    · rename_i hc; have hwp0 : 0 ≤ wp := by simp only [Bool.and_eq_true, decide_eq_true_eq] at hc; omega
      simp only [hk]; have h := ih (aU8VecSetTyped out wp (v.fmod 128)) (wp + 1) (v.fdiv 128)
      exact ⟨by rw [h.1, u8Len_set], fun j hj ho => by rw [h.2 j hj (by omega), u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)]⟩
    · exact ⟨rfl, fun _ _ _ => rfl⟩
    · rename_i hc; have hwp0 : 0 ≤ wp := by simp only [Bool.and_eq_true, decide_eq_true_eq] at hc; omega
      simp only [hk]; have h := ih (aU8VecSetTyped out wp (v.fmod 128 + 128)) (wp + 1) (v.fdiv 128)
      exact ⟨by rw [h.1, u8Len_set], fun j hj ho => by rw [h.2 j hj (by omega), u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)]⟩
    · exact ⟨rfl, fun _ _ _ => rfl⟩

private theorem write_leb_digits_mod (k : Nat) :
    ∀ (out : List Int) (wp u : Int), 0 ≤ u →
      wasm_checked_write_leb_digits_typed out wp u (k : Int) (by omega) =
        wasm_checked_write_leb_digits_typed out wp (u % (128 : Int) ^ k) (k : Int) (by omega) := by
  induction k with
  | zero => intro out wp u _; rw [wasm_checked_write_leb_digits_typed, wasm_checked_write_leb_digits_typed]; simp
  | succ k ih =>
    intro out wp u hu0
    have hp : 0 < (128 : Int) ^ k := pow128_pos k
    have hpow : (128 : Int) ^ (k + 1) = (128 : Int) ^ k * 128 := Int.pow_succ 128 k
    let r := u % (128 : Int) ^ (k + 1)
    have hr0 : 0 ≤ r := Int.emod_nonneg u (by rw [hpow]; omega)
    have hrlt : r < (128 : Int) ^ k * 128 := by rw [← hpow]; exact Int.emod_lt_of_pos u (by rw [hpow]; omega)
    let q := u / (128 : Int) ^ (k + 1)
    have hq : u = (q * (128 : Int) ^ k) * 128 + r := by
      have hdm := Int.mul_ediv_add_emod u ((128 : Int) ^ (k + 1))
      dsimp only [q, r]; rw [Int.mul_comm] at hdm; rw [Int.mul_assoc, ← hpow]; exact hdm.symm
    have hmod128 : u % 128 = r % 128 := by
      calc u % 128 = ((q * (128 : Int) ^ k) * 128 + r) % 128 := congrArg (· % 128) hq
        _ = r % 128 := Int.mul_add_emod_self_right _ _ _
    have hdivmod : (u / 128) % (128 : Int) ^ k = r / 128 := by
      have h1 : u / 128 = q * (128 : Int) ^ k + r / 128 := by
        calc u / 128 = ((q * (128 : Int) ^ k) * 128 + r) / 128 := congrArg (· / 128) hq
          _ = q * (128 : Int) ^ k + r / 128 := Int.mul_add_ediv_right _ _ (by omega)
      rw [h1, Int.mul_add_emod_self_right, Int.emod_eq_of_lt (by omega) (by omega)]
    rw [wasm_checked_write_leb_digits_typed, wasm_checked_write_leb_digits_typed]
    simp only [show ¬ ((k + 1 : Nat) : Int) ≤ 0 by omega, fmod_pos_eq _ 128 (by omega),
               fdiv_pos_eq _ 128 (by omega), show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega,
               ↓reduceDIte]
    have hmod128' : u % 128 = u % (128 : Int) ^ (k + 1) % 128 := hmod128
    have hdivmod' : (u / 128) % (128 : Int) ^ k = u % (128 : Int) ^ (k + 1) / 128 := hdivmod
    have hud0 : 0 ≤ u / 128 := Int.ediv_nonneg hu0 (by omega)
    have hrd0 : 0 ≤ u % (128 : Int) ^ (k + 1) / 128 := Int.ediv_nonneg hr0 (by omega)
    rw [hmod128']
    split <;> split
    · rw [ih _ _ (u / 128) hud0, hdivmod',
          ih _ _ (u % (128 : Int) ^ (k + 1) / 128) hrd0,
          Int.emod_eq_of_lt hrd0 (by omega)]
    · rfl
    · rw [ih _ _ (u / 128) hud0, hdivmod',
          ih _ _ (u % (128 : Int) ^ (k + 1) / 128) hrd0,
          Int.emod_eq_of_lt hrd0 (by omega)]
    · rfl

private theorem write_read_u32_leb_aux (k : Nat) :
    ∀ (out : List Int) (wp endv v step mult acc : Int)
      (_hk : 1 ≤ k) (_hst0 : 0 ≤ step) (_hst5 : step + (k : Int) ≤ 5) (_hmult : mult = (128 : Int) ^ step.toNat)
      (_hv0 : 0 ≤ v) (_hvlt : v < (128 : Int) ^ k) (_hv5 : step + (k : Int) = 5 → v < 16 * (128 : Int) ^ (k - 1))
      (_hwp0 : 0 ≤ wp) (_hfit : wp + (k : Int) ≤ endv) (_hend : endv ≤ aU8VecLenTyped out),
      wasm_checked_read_u32_leb_loop_typed (wasm_checked_write_leb_digits_typed out wp v (k : Int) (by omega)) wp endv step mult acc (by omega) =
        WasmCheckedWasmlebres.wasm_checked_wasmlebres (acc + v * mult) (wp + (k : Int)) := by
  induction k with
  | zero => intro _ _ _ _ _ _ _ hk; omega
  | succ k ih =>
    intro out wp endv v step mult acc _ hst0 hst5 hmult hv0 hvlt hv5 hwp0 hfit hend
    cases k with
    | zero =>
      have hv128 : v < 128 := by simpa using hvlt
      have hlo : Int.fmod v 128 = v := by rw [fmod_pos_eq _ _ (by omega)]; exact Int.emod_eq_of_lt hv0 (by omega)
      have hwrite : wasm_checked_write_leb_digits_typed out wp v ((0 + 1 : Nat) : Int) (by omega) = aU8VecSetTyped out wp v := by
        rw [wasm_checked_write_leb_digits_typed]
        have hc : ((((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped out))) && (decide (v ≥ 0))) && (decide (v ≤ 255))) = true := by
          simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
        simp only [show ((0 + 1 : Nat) : Int) = 1 by rfl, show ¬ ((1 : Int) ≤ 0) by omega, hlo, hc, ↓reduceDIte, show (1 : Int) - 1 = 0 by rfl]
        rw [wasm_checked_write_leb_digits_typed]; simp
      rw [hwrite, wasm_checked_read_u32_leb_loop_typed]
      simp only [u8_oob3_false (aU8VecSetTyped out wp v) wp endv hwp0 (by omega) (by rw [u8Len_set]; exact hend),
                 Bool.false_eq_true, ↓reduceDIte, u8Ref_set_same out wp v hwp0 (by omega) hv0 (by omega)]
      by_cases hs4 : step ≥ 4
      · have hm : mult = 268435456 := by rw [hmult, show step.toNat = 4 by omega]; rfl
        have hv16 : v < 16 := by have := hv5 (by omega); simpa using this
        simp only [hs4, show ¬ (v ≥ 128) by omega, show ¬ (v > 15) by omega, ↓reduceDIte, hm]; rfl
      · simp only [hs4, hv128, ↓reduceDIte]; rfl
    | succ k' =>
      let k1 : Nat := k' + 1; let b : Int := v % 128 + 128; let out1 := aU8VecSetTyped out wp b
      have hwrite : wasm_checked_write_leb_digits_typed out wp v ((k1 + 1 : Nat) : Int) (by omega) =
          wasm_checked_write_leb_digits_typed out1 (wp + 1) (v / 128) (k1 : Int) (by omega) := by
        rw [wasm_checked_write_leb_digits_typed]
        have hc : ((((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped out))) && (decide (b ≥ 0))) && (decide (b ≤ 255))) = true := by
          simp only [Bool.and_eq_true, decide_eq_true_eq, b]; omega
        simp only [show ¬ (((k1 + 1 : Nat) : Int) ≤ 0) by omega, show ¬ (((k1 + 1 : Nat) : Int) = 1) by omega,
                   fmod_pos_eq v 128 (by omega), fdiv_pos_eq v 128 (by omega),
                   show ((k1 + 1 : Nat) : Int) - 1 = (k1 : Int) by omega, ↓reduceDIte, b, hc, out1]
      rw [hwrite, wasm_checked_read_u32_leb_loop_typed]
      have hp := write_leb_digits_props k1 out1 (wp + 1) (v / 128)
      have href2 : aU8VecRefTyped (wasm_checked_write_leb_digits_typed out1 (wp + 1) (v / 128) (k1 : Int) (by omega)) wp = b := by
        rw [hp.2 wp hwp0 (Or.inl (by omega))]; exact u8Ref_set_same out wp b hwp0 (by omega) (by omega) (by omega)
      simp only [u8_oob3_false _ wp endv hwp0 (by omega) (by rw [hp.1, u8Len_set]; exact hend),
                 Bool.false_eq_true, href2, show ¬ (step ≥ 4) by omega, show ¬ (b < 128) by omega, ↓reduceDIte]
      have ha := base128_step_arith k1 v step mult acc (by omega) hst0 hmult hvlt
        (fun h5 => by have h := hv5 h5; simp only [show k' + 1 + 1 - 1 = k1 by omega] at h; exact h)
      rw [ih out1 (wp + 1) endv (v / 128) (step + 1) (mult * 128) (acc + (b - 128) * mult)
            (by omega) (by omega) (by omega) ha.2.2.1 (by omega) ha.1 ha.2.1 (by omega) (by omega) (by rw [u8Len_set]; exact hend),
          ha.2.2.2, show wp + 1 + (k1 : Int) = wp + ((k1 + 1 : Nat) : Int) by omega]

theorem wasm_leb_u32_roundtrip (out : List Int) (wp endv v : Int)
    (hv0 : 0 ≤ v) (hv1 : v ≤ 4294967295) (hwp0 : 0 ≤ wp)
    (hfit : wp + wasm_checked_leb_u32_size_typed v ≤ endv) (hend : endv ≤ aU8VecLenTyped out) :
    let w := wasm_checked_write_u32_leb_typed out wp v
    aU8VecLenTyped w = aU8VecLenTyped out ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + wasm_checked_leb_u32_size_typed v ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
    wasm_checked_read_u32_leb_typed w wp endv =
      WasmCheckedWasmlebres.wasm_checked_wasmlebres v (wp + wasm_checked_leb_u32_size_typed v) := by
  dsimp only
  have hsz := (wasm_leb_u32_size_bounds v).1 ⟨hv0, hv1⟩; let sz := wasm_checked_leb_u32_size_typed v
  have hwrite : wasm_checked_write_u32_leb_typed out wp v = wasm_checked_write_leb_digits_typed out wp v (sz.toNat : Int) (by omega) := by
    unfold wasm_checked_write_u32_leb_typed
    simp only [sz, show (((decide (sz ≥ 1)) && (decide (wp ≥ 0))) && (decide (sz ≤ aU8VecLenTyped out - wp))) = true by
                     simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               ↓reduceDIte, show (sz.toNat : Int) = sz by omega]
  have hp := write_leb_digits_props sz.toNat out wp v
  rw [hwrite]
  refine ⟨hp.1, fun j hj ho => hp.2 j hj (by omega), ?_⟩
  unfold wasm_checked_read_u32_leb_typed
  simp only [u8_oob4_false _ wp endv hwp0 (by omega) (by rw [hp.1]; exact hend), Bool.false_eq_true, ↓reduceDIte]
  have hlt : v < (128 : Int) ^ sz.toNat := by
    by_cases h1 : v < 128; · rw [show sz.toNat = 1 by have := hsz.2.2.1 h1; omega]; omega
    · by_cases h2 : v < 16384; · rw [show sz.toNat = 2 by have := hsz.2.2.2.1 ⟨by omega, h2⟩; omega]; omega
      · by_cases h3 : v < 2097152; · rw [show sz.toNat = 3 by have := hsz.2.2.2.2.1 ⟨by omega, h3⟩; omega]; omega
        · by_cases h4 : v < 268435456; · rw [show sz.toNat = 4 by have := hsz.2.2.2.2.2.1 ⟨by omega, h4⟩; omega]; omega
          · rw [show sz.toNat = 5 by have := hsz.2.2.2.2.2.2 (by omega); omega]; omega
  rw [write_read_u32_leb_aux sz.toNat out wp endv v 0 1 0 (by omega) (by omega) (by omega) (by decide) hv0 hlt
        (fun h5 => by rw [show sz.toNat = 5 by omega]; omega) hwp0 (by omega) hend,
      show 0 + v * 1 = v by omega, show wp + (sz.toNat : Int) = wp + sz by omega]

private theorem read_u32_leb_step_cont (buf : List Int) (pos endv step mult acc : Int)
    (hp0 : 0 ≤ pos) (hpe : pos < endv) (hend : endv ≤ aU8VecLenTyped buf)
    (hs0 : 0 ≤ step) (hs4 : step < 4) (hb : aU8VecRefTyped buf pos ≥ 128) :
    wasm_checked_read_u32_leb_loop_typed buf pos endv step mult acc (by omega) =
      wasm_checked_read_u32_leb_loop_typed buf (pos + 1) endv (step + 1) (mult * 128)
        (acc + (aU8VecRefTyped buf pos - 128) * mult) (by omega) := by
  rw [wasm_checked_read_u32_leb_loop_typed]
  simp only [u8_oob3_false buf pos endv hp0 hpe hend, Bool.false_eq_true,
             show ¬ (step ≥ 4) by omega, show ¬ (aU8VecRefTyped buf pos < 128) by omega, ↓reduceDIte]

theorem wasm_leb_u32_rejects_overlong (buf : List Int) (pos endv : Int)
    (hpos0 : 0 ≤ pos) (h5 : pos + 5 ≤ endv) (hend : endv ≤ aU8VecLenTyped buf)
    (hb0 : aU8VecRefTyped buf pos ≥ 128) (hb1 : aU8VecRefTyped buf (pos + 1) ≥ 128)
    (hb2 : aU8VecRefTyped buf (pos + 2) ≥ 128) (hb3 : aU8VecRefTyped buf (pos + 3) ≥ 128)
    (hb4 : aU8VecRefTyped buf (pos + 4) ≥ 16) :
    wasm_checked_read_u32_leb_typed buf pos endv =
      if aU8VecRefTyped buf (pos + 4) ≥ 128 then WasmCheckedWasmlebres.wasm_checked_wasmlebres 0 (-2)
      else WasmCheckedWasmlebres.wasm_checked_wasmlebres 0 (-3) := by
  unfold wasm_checked_read_u32_leb_typed
  simp only [u8_oob4_false buf pos endv hpos0 (by omega) hend, Bool.false_eq_true, ↓reduceDIte]
  rw [read_u32_leb_step_cont buf pos endv 0 1 0 hpos0 (by omega) hend (by omega) (by omega) hb0]; simp only [show (0 : Int) + 1 = 1 by rfl]
  rw [read_u32_leb_step_cont buf (pos + 1) endv 1 _ _ (by omega) (by omega) hend (by omega) (by omega) hb1]; simp only [show pos + 1 + 1 = pos + 2 by omega, show (1 : Int) + 1 = 2 by rfl]
  rw [read_u32_leb_step_cont buf (pos + 2) endv 2 _ _ (by omega) (by omega) hend (by omega) (by omega) hb2]; simp only [show pos + 2 + 1 = pos + 3 by omega, show (2 : Int) + 1 = 3 by rfl]
  rw [read_u32_leb_step_cont buf (pos + 3) endv 3 _ _ (by omega) (by omega) hend (by omega) (by omega) hb3]; simp only [show pos + 3 + 1 = pos + 4 by omega, show (3 : Int) + 1 = 4 by rfl]
  rw [wasm_checked_read_u32_leb_loop_typed]
  simp only [u8_oob3_false buf (pos + 4) endv (by omega) (by omega) hend, Bool.false_eq_true, show (4 : Int) ≥ 4 by omega, ↓reduceDIte]
  by_cases h128 : aU8VecRefTyped buf (pos + 4) ≥ 128
  · simp only [h128, ↓reduceDIte, ↓reduceIte]
  · simp only [h128, show aU8VecRefTyped buf (pos + 4) > 15 by omega, ↓reduceDIte, ↓reduceIte]

private theorem read_u32_leb_loop_sound (k : Nat) :
    ∀ (buf : List Int) (pos endv step mult acc val nxt : Int) (_hs : step ≥ 0 ∧ step ≤ 4),
      (4 - step).toNat = k → 0 ≤ pos → pos ≤ endv → endv ≤ aU8VecLenTyped buf →
      mult = (128 : Int) ^ step.toNat → 0 ≤ acc → acc < mult →
      wasm_checked_read_u32_leb_loop_typed buf pos endv step mult acc _hs =
        WasmCheckedWasmlebres.wasm_checked_wasmlebres val nxt →
      0 ≤ nxt → 0 ≤ val ∧ val ≤ 4294967295 ∧ pos < nxt ∧ nxt ≤ endv ∧ nxt ≤ pos + (5 - step) := by
  induction k with
  | zero =>
    intro buf pos endv step mult acc val nxt hs hk hp0 hpe hend hmult hacc0 hacclt heq hnxt0
    have hst4 : step = 4 := by omega
    have hm4 : mult = 268435456 := by rw [hmult, show step.toNat = 4 by omega]; rfl
    rw [wasm_checked_read_u32_leb_loop_typed] at heq
    by_cases hoob : (((decide (pos < 0)) || (decide (pos ≥ endv))) || (decide (pos ≥ aU8VecLenTyped buf))) = true
    · simp only [hoob, ↓reduceDIte] at heq; cases heq; omega
    · have hlt : pos < endv := by simp only [Bool.or_eq_true, decide_eq_true_eq] at hoob; omega
      have hb := u8Ref_bounds buf pos
      simp only [hoob, Bool.false_eq_true, show step ≥ 4 by omega, ↓reduceDIte] at heq
      by_cases h128 : aU8VecRefTyped buf pos ≥ 128
      · simp only [h128, ↓reduceDIte] at heq; cases heq; omega
      · by_cases h15 : aU8VecRefTyped buf pos > 15
        · simp only [h128, h15, ↓reduceDIte] at heq; cases heq; omega
        · simp only [h128, h15, ↓reduceDIte] at heq; cases heq; omega
  | succ k ih =>
    intro buf pos endv step mult acc val nxt hs hk hp0 hpe hend hmult hacc0 hacclt heq hnxt0
    have hst3 : step ≤ 3 := by omega
    have hmle : mult ≤ 2097152 := by
      have hcases : step.toNat = 0 ∨ step.toNat = 1 ∨ step.toNat = 2 ∨ step.toNat = 3 := by omega
      rcases hcases with h | h | h | h <;> rw [hmult, h] <;> decide
    rw [wasm_checked_read_u32_leb_loop_typed] at heq
    by_cases hoob : (((decide (pos < 0)) || (decide (pos ≥ endv))) || (decide (pos ≥ aU8VecLenTyped buf))) = true
    · simp only [hoob, ↓reduceDIte] at heq; cases heq; omega
    · have hlt : pos < endv := by simp only [Bool.or_eq_true, decide_eq_true_eq] at hoob; omega
      have hb := u8Ref_bounds buf pos
      simp only [hoob, Bool.false_eq_true, show ¬ (step ≥ 4) by omega, ↓reduceDIte] at heq
      by_cases h128 : aU8VecRefTyped buf pos < 128
      · simp only [h128, ↓reduceDIte] at heq; cases heq
        have hmul0 : 0 ≤ aU8VecRefTyped buf pos * mult := Int.mul_nonneg hb.1 (by rw [hmult]; exact Int.le_of_lt (pow128_pos _))
        have hmul1 : aU8VecRefTyped buf pos * mult ≤ 127 * mult := Int.mul_le_mul_of_nonneg_right (by omega) (by rw [hmult]; exact Int.le_of_lt (pow128_pos _))
        omega
      · simp only [h128, ↓reduceDIte] at heq
        have hm' : mult * 128 = (128 : Int) ^ (step + 1).toNat := by
          rw [show (step + 1).toNat = step.toNat + 1 by omega, Int.pow_succ, hmult]
        have hmul0 : 0 ≤ (aU8VecRefTyped buf pos - 128) * mult :=
          Int.mul_nonneg (by omega) (by rw [hmult]; exact Int.le_of_lt (pow128_pos _))
        have hmul1 : (aU8VecRefTyped buf pos - 128) * mult ≤ 127 * mult :=
          Int.mul_le_mul_of_nonneg_right (by omega) (by rw [hmult]; exact Int.le_of_lt (pow128_pos _))
        have hr := ih buf (pos + 1) endv (step + 1) (mult * 128) (acc + (aU8VecRefTyped buf pos - 128) * mult) val nxt
          (by omega) (by omega) (by omega) (by omega) hend hm' (by omega) (by omega) heq hnxt0
        omega

theorem wasm_leb_u32_decode_sound (buf : List Int) (pos endv val nxt : Int)
    (heq : wasm_checked_read_u32_leb_typed buf pos endv = WasmCheckedWasmlebres.wasm_checked_wasmlebres val nxt) :
    (0 ≤ nxt → 0 ≤ val ∧ val ≤ 4294967295 ∧ 0 ≤ pos ∧ pos < nxt ∧ nxt ≤ endv ∧ nxt ≤ pos + 5 ∧ endv ≤ aU8VecLenTyped buf) ∧
    ((pos < 0 ∨ endv < 0 ∨ endv > aU8VecLenTyped buf ∨ pos ≥ endv) → nxt = -1) := by
  unfold wasm_checked_read_u32_leb_typed at heq
  by_cases hoob : ((((decide (pos < 0)) || (decide (endv < 0))) || (decide (endv > aU8VecLenTyped buf))) || (decide (pos ≥ endv))) = true
  · simp only [hoob, ↓reduceDIte] at heq; cases heq
    exact ⟨fun h => by omega, fun _ => rfl⟩
  · simp only [hoob, Bool.false_eq_true, ↓reduceDIte] at heq
    have hok : 0 ≤ pos ∧ 0 ≤ endv ∧ endv ≤ aU8VecLenTyped buf ∧ pos < endv := by
      simp only [Bool.or_eq_true, decide_eq_true_eq] at hoob; omega
    refine ⟨fun hnxt0 => ?_, fun hbad => by omega⟩
    have hr := read_u32_leb_loop_sound 4 buf pos endv 0 1 0 val nxt (by omega) (by decide)
      hok.1 (by omega) hok.2.2.1 (by decide) (by omega) (by omega) heq hnxt0
    omega

theorem wasm_leb_s32_roundtrip (out : List Int) (wp endv v : Int) :
    ((v < -2147483648 ∨ v > 2147483647) → wasm_checked_leb_s32_size_typed v = 0) ∧
    (-2147483648 ≤ v ∧ v ≤ 2147483647 →
      1 ≤ wasm_checked_leb_s32_size_typed v ∧ wasm_checked_leb_s32_size_typed v ≤ 5 ∧
      (0 ≤ wp → wp + wasm_checked_leb_s32_size_typed v ≤ endv → endv ≤ aU8VecLenTyped out →
        let w := wasm_checked_write_s32_leb_typed out wp v
        aU8VecLenTyped w = aU8VecLenTyped out ∧
        (∀ j, 0 ≤ j → (j < wp ∨ wp + wasm_checked_leb_s32_size_typed v ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
        wasm_checked_read_s32_leb_typed w wp endv =
          WasmCheckedWasmlebres.wasm_checked_wasmlebres v (wp + wasm_checked_leb_s32_size_typed v))) := by
  have write_read_s32_leb_aux : ∀ (k : Nat) (out : List Int) (wp endv u step mult acc : Int)
      (_hk : 1 ≤ k) (_hst0 : 0 ≤ step) (_hst5 : step + (k : Int) ≤ 5) (_hmult : mult = (128 : Int) ^ step.toNat)
      (_hu0 : 0 ≤ u) (_hult : u < (128 : Int) ^ k)
      (_hsgn : step + (k : Int) < 5 ∨ u < 8 * (128 : Int) ^ (k - 1) ∨ 120 * (128 : Int) ^ (k - 1) ≤ u)
      (_hwp0 : 0 ≤ wp) (_hfit : wp + (k : Int) ≤ endv) (_hend : endv ≤ aU8VecLenTyped out),
      wasm_checked_read_s32_leb_loop_typed (wasm_checked_write_leb_digits_typed out wp u (k : Int) (by omega)) wp endv step mult acc (by omega) =
        WasmCheckedWasmlebres.wasm_checked_wasmlebres
          (if u < 64 * (128 : Int) ^ (k - 1) then acc + u * mult else acc + (u - (128 : Int) ^ k) * mult)
          (wp + (k : Int)) := by
    intro k; induction k with
    | zero => intro _ _ _ _ _ _ _ hk; omega
    | succ k ih =>
      intro out wp endv u step mult acc _ hst0 hst5 hmult hu0 hult hsgn hwp0 hfit hend
      cases k with
      | zero =>
        have hu128 : u < 128 := by simpa using hult
        have hlo : Int.fmod u 128 = u := by rw [fmod_pos_eq _ _ (by omega)]; exact Int.emod_eq_of_lt hu0 (by omega)
        have hwrite : wasm_checked_write_leb_digits_typed out wp u ((0 + 1 : Nat) : Int) (by omega) = aU8VecSetTyped out wp u := by
          rw [wasm_checked_write_leb_digits_typed]
          have hc : ((((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped out))) && (decide (u ≥ 0))) && (decide (u ≤ 255))) = true := by
            simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
          simp only [show ((0 + 1 : Nat) : Int) = 1 by rfl, show ¬ ((1 : Int) ≤ 0) by omega, hlo, hc, ↓reduceDIte, show (1 : Int) - 1 = 0 by rfl]
          rw [wasm_checked_write_leb_digits_typed]; simp
        rw [hwrite, wasm_checked_read_s32_leb_loop_typed]
        simp only [u8_oob3_false (aU8VecSetTyped out wp u) wp endv hwp0 (by omega) (by rw [u8Len_set]; exact hend),
                   Bool.false_eq_true, ↓reduceDIte, u8Ref_set_same out wp u hwp0 (by omega) hu0 (by omega),
                   show ((0 + 1 : Nat) - 1) = 0 by rfl, Int.pow_zero, Int.mul_one, show (128 : Int) ^ (0 + 1) = 128 by decide]
        by_cases hs4 : step ≥ 4
        · have hm : mult = 268435456 := by rw [hmult, show step.toNat = 4 by omega]; rfl
          have hsgn' : u < 8 ∨ 120 ≤ u := by
            rcases hsgn with h | h | h
            · omega
            · exact Or.inl (by simpa using h)
            · exact Or.inr (by simpa using h)
          have hok5 : ((decide (u ≥ 8)) && (decide (u < 120))) = false := by
            simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
          simp only [hs4, show ¬ (u ≥ 128) by omega, hok5, Bool.false_eq_true, ↓reduceDIte, hm]
          rcases hsgn' with hu8 | hu120
          · simp only [hu8, show u < 64 by omega, ↓reduceDIte, ↓reduceIte]; rfl
          · simp only [show ¬ (u < 8) by omega, show ¬ (u < 64) by omega, ↓reduceDIte, ↓reduceIte]
            congr 1; omega
        · simp only [hs4, hu128, ↓reduceDIte]
          by_cases hu64 : u < 64
          · simp only [hu64, ↓reduceDIte, ↓reduceIte]; rfl
          · simp only [hu64, ↓reduceDIte, ↓reduceIte]; congr 1
            rw [Int.sub_mul, Int.mul_comm (128 : Int) mult]; omega
      | succ k' =>
        let k1 : Nat := k' + 1; let b : Int := u % 128 + 128; let out1 := aU8VecSetTyped out wp b
        have hwrite : wasm_checked_write_leb_digits_typed out wp u ((k1 + 1 : Nat) : Int) (by omega) =
            wasm_checked_write_leb_digits_typed out1 (wp + 1) (u / 128) (k1 : Int) (by omega) := by
          rw [wasm_checked_write_leb_digits_typed]
          have hc : ((((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped out))) && (decide (b ≥ 0))) && (decide (b ≤ 255))) = true := by
            simp only [Bool.and_eq_true, decide_eq_true_eq, b]; omega
          simp only [show ¬ (((k1 + 1 : Nat) : Int) ≤ 0) by omega, show ¬ (((k1 + 1 : Nat) : Int) = 1) by omega,
                     fmod_pos_eq u 128 (by omega), fdiv_pos_eq u 128 (by omega),
                     show ((k1 + 1 : Nat) : Int) - 1 = (k1 : Int) by omega, ↓reduceDIte, b, hc, out1]
        rw [hwrite, wasm_checked_read_s32_leb_loop_typed]
        have hp := write_leb_digits_props k1 out1 (wp + 1) (u / 128)
        have href2 : aU8VecRefTyped (wasm_checked_write_leb_digits_typed out1 (wp + 1) (u / 128) (k1 : Int) (by omega)) wp = b := by
          rw [hp.2 wp hwp0 (Or.inl (by omega))]; exact u8Ref_set_same out wp b hwp0 (by omega) (by omega) (by omega)
        simp only [u8_oob3_false _ wp endv hwp0 (by omega) (by rw [hp.1, u8Len_set]; exact hend),
                   Bool.false_eq_true, href2, show ¬ (step ≥ 4) by omega, show ¬ (b < 128) by omega, ↓reduceDIte]
        have hpk1 : (128 : Int) ^ k1 = (128 : Int) ^ k' * 128 := Int.pow_succ 128 k'
        have hk1sub : k1 - 1 = k' := by omega
        have hm' : mult * 128 = (128 : Int) ^ (step + 1).toNat := by
          rw [show (step + 1).toNat = step.toNat + 1 by omega, Int.pow_succ, hmult]
        have hult' : u / 128 < (128 : Int) ^ k1 := by rw [Int.pow_succ] at hult; omega
        have hsgn' : (step + 1) + (k1 : Int) < 5 ∨ u / 128 < 8 * (128 : Int) ^ (k1 - 1) ∨ 120 * (128 : Int) ^ (k1 - 1) ≤ u / 128 := by
          rcases hsgn with h | h | h
          · exact Or.inl (by omega)
          · exact Or.inr (Or.inl (by rw [hk1sub]; simp only [show k' + 1 + 1 - 1 = k1 by omega, hpk1] at h; omega))
          · exact Or.inr (Or.inr (by rw [hk1sub]; simp only [show k' + 1 + 1 - 1 = k1 by omega, hpk1] at h; omega))
        rw [ih out1 (wp + 1) endv (u / 128) (step + 1) (mult * 128) (acc + (b - 128) * mult)
              (by omega) (by omega) (by omega) hm' (by omega) hult' hsgn' (by omega) (by omega) (by rw [u8Len_set]; exact hend)]
        have hsum : (acc + (b - 128) * mult) + (u / 128) * (mult * 128) = acc + u * mult := by
          have h1 : b - 128 = u % 128 := by dsimp only [b]; omega
          rw [h1, show (u / 128) * (mult * 128) = (128 * (u / 128)) * mult by
                rw [Int.mul_comm mult 128, ← Int.mul_assoc, Int.mul_comm (u / 128) 128],
              Int.add_assoc, ← Int.add_mul, show u % 128 + 128 * (u / 128) = u by omega]
        have hcmp : (u / 128 < 64 * (128 : Int) ^ k') ↔ (u < 64 * (128 : Int) ^ k1) := by
          rw [hpk1]; omega
        simp only [show k' + 1 + 1 - 1 = k1 by omega, show k' + 1 - 1 = k' by omega,
                   show wp + 1 + ((k' + 1 : Nat) : Int) = wp + ((k' + 1 + 1 : Nat) : Int) by omega]
        by_cases hu64 : u < 64 * (128 : Int) ^ k1
        · simp only [hu64, hcmp.2 hu64, ↓reduceIte, hsum]
        · simp only [hu64, show ¬ (u / 128 < 64 * (128 : Int) ^ k') by intro hc; exact hu64 (hcmp.1 hc), ↓reduceIte]
          congr 1
          have hpow2 : (128 : Int) ^ (k' + 1 + 1) * mult = (128 : Int) ^ (k' + 1) * (mult * 128) := by
            rw [Int.pow_succ 128 (k' + 1), Int.mul_assoc, Int.mul_comm 128 mult]
          simp only [Int.sub_mul] at hsum ⊢
          rw [hpow2]; omega
  refine ⟨fun hout => ?_, fun ⟨hv0, hv1⟩ => ?_⟩
  · unfold wasm_checked_leb_s32_size_typed
    simp only [show ((decide (v < -2147483648)) || (decide (v > 2147483647))) = true by
                 simp only [Bool.or_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  · have hsz : 1 ≤ wasm_checked_leb_s32_size_typed v ∧ wasm_checked_leb_s32_size_typed v ≤ 5 ∧
        ((-64 ≤ v ∧ v ≤ 63) → wasm_checked_leb_s32_size_typed v = 1) ∧
        ((¬ (-64 ≤ v ∧ v ≤ 63) ∧ -8192 ≤ v ∧ v ≤ 8191) → wasm_checked_leb_s32_size_typed v = 2) ∧
        ((¬ (-8192 ≤ v ∧ v ≤ 8191) ∧ -1048576 ≤ v ∧ v ≤ 1048575) → wasm_checked_leb_s32_size_typed v = 3) ∧
        ((¬ (-1048576 ≤ v ∧ v ≤ 1048575) ∧ -134217728 ≤ v ∧ v ≤ 134217727) → wasm_checked_leb_s32_size_typed v = 4) ∧
        ((v < -134217728 ∨ v > 134217727) → wasm_checked_leb_s32_size_typed v = 5) := by
      unfold wasm_checked_leb_s32_size_typed
      simp only [show ((decide (v < -2147483648)) || (decide (v > 2147483647))) = false by
                   simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceDIte]
      by_cases h1 : -64 ≤ v ∧ v ≤ 63
      · have hb1 : ((decide (v ≥ -64)) && (decide (v ≤ 63))) = true := by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
        simp only [hb1, ↓reduceDIte]; exact ⟨by omega, by omega, fun _ => trivial, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega⟩
      · have hb1 : ((decide (v ≥ -64)) && (decide (v ≤ 63))) = false := by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [hb1, Bool.false_eq_true, ↓reduceDIte]
        by_cases h2 : -8192 ≤ v ∧ v ≤ 8191
        · have hb2 : ((decide (v ≥ -8192)) && (decide (v ≤ 8191))) = true := by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
          simp only [hb2, ↓reduceDIte]; exact ⟨by omega, by omega, fun h => by omega, fun _ => trivial, fun h => by omega, fun h => by omega, fun h => by omega⟩
        · have hb2 : ((decide (v ≥ -8192)) && (decide (v ≤ 8191))) = false := by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
          simp only [hb2, Bool.false_eq_true, ↓reduceDIte]
          by_cases h3 : -1048576 ≤ v ∧ v ≤ 1048575
          · have hb3 : ((decide (v ≥ -1048576)) && (decide (v ≤ 1048575))) = true := by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
            simp only [hb3, ↓reduceDIte]; exact ⟨by omega, by omega, fun h => by omega, fun h => by omega, fun _ => trivial, fun h => by omega, fun h => by omega⟩
          · have hb3 : ((decide (v ≥ -1048576)) && (decide (v ≤ 1048575))) = false := by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
            simp only [hb3, Bool.false_eq_true, ↓reduceDIte]
            by_cases h4 : -134217728 ≤ v ∧ v ≤ 134217727
            · have hb4 : ((decide (v ≥ -134217728)) && (decide (v ≤ 134217727))) = true := by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
              simp only [hb4, ↓reduceDIte]; exact ⟨by omega, by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun _ => trivial, fun h => by omega⟩
            · have hb4 : ((decide (v ≥ -134217728)) && (decide (v ≤ 134217727))) = false := by simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
              simp only [hb4, Bool.false_eq_true, ↓reduceDIte]; exact ⟨by omega, by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun h => by omega, fun _ => trivial⟩
    refine ⟨hsz.1, hsz.2.1, fun hwp0 hfit hend => ?_⟩
    dsimp only
    let sz := wasm_checked_leb_s32_size_typed v
    let u0 := if v < 0 then v + 34359738368 else v
    have hwrite : wasm_checked_write_s32_leb_typed out wp v =
        wasm_checked_write_leb_digits_typed out wp u0 (sz.toNat : Int) (by omega) := by
      unfold wasm_checked_write_s32_leb_typed
      simp only [sz, u0, show (((decide (sz ≥ 1)) && (decide (wp ≥ 0))) && (decide (sz ≤ aU8VecLenTyped out - wp))) = true by
                           simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
                 ↓reduceDIte, show (sz.toNat : Int) = sz by omega, dite_eq_ite]
    have hp := write_leb_digits_props sz.toNat out wp u0
    rw [hwrite]
    refine ⟨hp.1, fun j hj ho => hp.2 j hj (by omega), ?_⟩
    unfold wasm_checked_read_s32_leb_typed
    simp only [u8_oob4_false _ wp endv hwp0 (by omega) (by rw [hp.1]; exact hend), Bool.false_eq_true, ↓reduceDIte]
    rw [write_leb_digits_mod sz.toNat out wp u0 (by dsimp only [u0]; split <;> omega)]
    let um := u0 % (128 : Int) ^ sz.toNat
    have hbounds : 0 ≤ um ∧ um < (128 : Int) ^ sz.toNat ∧
        (0 + (sz.toNat : Int) < 5 ∨ um < 8 * (128 : Int) ^ (sz.toNat - 1) ∨ 120 * (128 : Int) ^ (sz.toNat - 1) ≤ um) ∧
        (if um < 64 * (128 : Int) ^ (sz.toNat - 1) then 0 + um * 1 else 0 + (um - (128 : Int) ^ sz.toNat) * 1) = v := by
      by_cases h1 : -64 ≤ v ∧ v ≤ 63
      · have hsz1 : sz.toNat = 1 := by have := hsz.2.2.1 h1; omega
        simp only [um, u0, hsz1]; split <;> omega
      · by_cases h2 : -8192 ≤ v ∧ v ≤ 8191
        · have hsz2 : sz.toNat = 2 := by have := hsz.2.2.2.1 ⟨h1, h2⟩; omega
          simp only [um, u0, hsz2]; split <;> omega
        · by_cases h3 : -1048576 ≤ v ∧ v ≤ 1048575
          · have hsz3 : sz.toNat = 3 := by have := hsz.2.2.2.2.1 ⟨h2, h3⟩; omega
            simp only [um, u0, hsz3]; split <;> omega
          · by_cases h4 : -134217728 ≤ v ∧ v ≤ 134217727
            · have hsz4 : sz.toNat = 4 := by have := hsz.2.2.2.2.2.1 ⟨h3, h4⟩; omega
              simp only [um, u0, hsz4]; split <;> omega
            · have hsz5 : sz.toNat = 5 := by have := hsz.2.2.2.2.2.2 (by omega); omega
              simp only [um, u0, hsz5]; split <;> omega
    rw [write_read_s32_leb_aux sz.toNat out wp endv um 0 1 0 (by omega) (by omega) (by omega) (by decide)
          hbounds.1 hbounds.2.1 hbounds.2.2.1 hwp0 (by omega) hend,
        hbounds.2.2.2, show wp + (sz.toNat : Int) = wp + sz by omega]

private theorem read_s32_leb_step_cont (buf : List Int) (pos endv step mult acc : Int)
    (hp0 : 0 ≤ pos) (hpe : pos < endv) (hend : endv ≤ aU8VecLenTyped buf)
    (hs0 : 0 ≤ step) (hs4 : step < 4) (hb : aU8VecRefTyped buf pos ≥ 128) :
    wasm_checked_read_s32_leb_loop_typed buf pos endv step mult acc (by omega) =
      wasm_checked_read_s32_leb_loop_typed buf (pos + 1) endv (step + 1) (mult * 128)
        (acc + (aU8VecRefTyped buf pos - 128) * mult) (by omega) := by
  rw [wasm_checked_read_s32_leb_loop_typed]
  simp only [u8_oob3_false buf pos endv hp0 hpe hend, Bool.false_eq_true,
             show ¬ (step ≥ 4) by omega, show ¬ (aU8VecRefTyped buf pos < 128) by omega, ↓reduceDIte]

theorem wasm_leb_s32_rejects_bad_5th (buf : List Int) (pos endv : Int)
    (hpos0 : 0 ≤ pos) (h5 : pos + 5 ≤ endv) (hend : endv ≤ aU8VecLenTyped buf)
    (hb0 : aU8VecRefTyped buf pos ≥ 128) (hb1 : aU8VecRefTyped buf (pos + 1) ≥ 128)
    (hb2 : aU8VecRefTyped buf (pos + 2) ≥ 128) (hb3 : aU8VecRefTyped buf (pos + 3) ≥ 128) :
    let b4 := aU8VecRefTyped buf (pos + 4)
    (b4 ≥ 128 → wasm_checked_read_s32_leb_typed buf pos endv = WasmCheckedWasmlebres.wasm_checked_wasmlebres 0 (-2)) ∧
    (8 ≤ b4 ∧ b4 < 120 → wasm_checked_read_s32_leb_typed buf pos endv = WasmCheckedWasmlebres.wasm_checked_wasmlebres 0 (-3)) ∧
    ((b4 < 8 ∨ (120 ≤ b4 ∧ b4 < 128)) →
      ∃ val, -2147483648 ≤ val ∧ val ≤ 2147483647 ∧
        wasm_checked_read_s32_leb_typed buf pos endv = WasmCheckedWasmlebres.wasm_checked_wasmlebres val (pos + 5)) := by
  dsimp only
  have hstep4 : wasm_checked_read_s32_leb_typed buf pos endv =
      wasm_checked_read_s32_leb_loop_typed buf (pos + 4) endv 4 268435456
        (0 + (aU8VecRefTyped buf pos - 128) * 1 + (aU8VecRefTyped buf (pos + 1) - 128) * 128 +
         (aU8VecRefTyped buf (pos + 2) - 128) * 16384 + (aU8VecRefTyped buf (pos + 3) - 128) * 2097152) (by omega) := by
    unfold wasm_checked_read_s32_leb_typed
    simp only [u8_oob4_false buf pos endv hpos0 (by omega) hend, Bool.false_eq_true, ↓reduceDIte]
    rw [read_s32_leb_step_cont buf pos endv 0 1 0 hpos0 (by omega) hend (by omega) (by omega) hb0]
    simp only [show (0 : Int) + 1 = 1 by rfl, show (1 : Int) * 128 = 128 by rfl]
    rw [read_s32_leb_step_cont buf (pos + 1) endv 1 128 _ (by omega) (by omega) hend (by omega) (by omega) hb1]
    simp only [show pos + 1 + 1 = pos + 2 by omega, show (1 : Int) + 1 = 2 by rfl, show (128 : Int) * 128 = 16384 by rfl]
    rw [read_s32_leb_step_cont buf (pos + 2) endv 2 16384 _ (by omega) (by omega) hend (by omega) (by omega) hb2]
    simp only [show pos + 2 + 1 = pos + 3 by omega, show (2 : Int) + 1 = 3 by rfl, show (16384 : Int) * 128 = 2097152 by rfl]
    rw [read_s32_leb_step_cont buf (pos + 3) endv 3 2097152 _ (by omega) (by omega) hend (by omega) (by omega) hb3]
    simp only [show pos + 3 + 1 = pos + 4 by omega, show (3 : Int) + 1 = 4 by rfl, show (2097152 : Int) * 128 = 268435456 by rfl]
  rw [hstep4, wasm_checked_read_s32_leb_loop_typed]
  simp only [u8_oob3_false buf (pos + 4) endv (by omega) (by omega) hend, Bool.false_eq_true, show (4 : Int) ≥ 4 by omega, ↓reduceDIte]
  have hr0 := u8Ref_bounds buf pos; have hr1 := u8Ref_bounds buf (pos + 1)
  have hr2 := u8Ref_bounds buf (pos + 2); have hr3 := u8Ref_bounds buf (pos + 3)
  have hr4 := u8Ref_bounds buf (pos + 4)
  refine ⟨fun h128 => by simp only [h128, ↓reduceDIte], fun ⟨h8, h120⟩ => ?_, fun hok => ?_⟩
  · have hbad : ((decide (aU8VecRefTyped buf (pos + 4) ≥ 8)) && (decide (aU8VecRefTyped buf (pos + 4) < 120))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [show ¬ (aU8VecRefTyped buf (pos + 4) ≥ 128) by omega, hbad, ↓reduceDIte]
  · have hbad : ((decide (aU8VecRefTyped buf (pos + 4) ≥ 8)) && (decide (aU8VecRefTyped buf (pos + 4) < 120))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [show ¬ (aU8VecRefTyped buf (pos + 4) ≥ 128) by omega, hbad, Bool.false_eq_true, ↓reduceDIte,
               show pos + 4 + 1 = pos + 5 by omega]
    rcases hok with hlt8 | ⟨hge120, hlt128⟩
    · simp only [hlt8, ↓reduceDIte]; exact ⟨_, by omega, by omega, rfl⟩
    · simp only [show ¬ (aU8VecRefTyped buf (pos + 4) < 8) by omega, ↓reduceDIte]
      exact ⟨_, by omega, by omega, rfl⟩

/-! ## Section 2: Wasm Header, Non-Circular Section Order & Module Emitter -/

theorem wasm_header_valid_iff (buf : List Int) :
    (wasm_checked_wasm_header_valid_p_typed buf = true ↔
      8 ≤ aU8VecLenTyped buf ∧
      aU8VecRefTyped buf 0 = 0 ∧ aU8VecRefTyped buf 1 = 97 ∧ aU8VecRefTyped buf 2 = 115 ∧ aU8VecRefTyped buf 3 = 109 ∧
      aU8VecRefTyped buf 4 = 1 ∧ aU8VecRefTyped buf 5 = 0 ∧ aU8VecRefTyped buf 6 = 0 ∧ aU8VecRefTyped buf 7 = 0) ∧
    (8 ≤ aU8VecLenTyped buf →
      let h := wasm_checked_write_wasm_header_typed buf 0
      aU8VecLenTyped h = aU8VecLenTyped buf ∧ wasm_checked_wasm_header_valid_p_typed h = true ∧
      aU8VecRefTyped h 0 = 0 ∧ aU8VecRefTyped h 1 = 97 ∧ aU8VecRefTyped h 2 = 115 ∧ aU8VecRefTyped h 3 = 109 ∧
      aU8VecRefTyped h 4 = 1 ∧ aU8VecRefTyped h 5 = 0 ∧ aU8VecRefTyped h 6 = 0 ∧ aU8VecRefTyped h 7 = 0 ∧
      ∀ j, 8 ≤ j → aU8VecRefTyped h j = aU8VecRefTyped buf j) := by
  have hiff : wasm_checked_wasm_header_valid_p_typed buf = true ↔
      8 ≤ aU8VecLenTyped buf ∧
      aU8VecRefTyped buf 0 = 0 ∧ aU8VecRefTyped buf 1 = 97 ∧ aU8VecRefTyped buf 2 = 115 ∧ aU8VecRefTyped buf 3 = 109 ∧
      aU8VecRefTyped buf 4 = 1 ∧ aU8VecRefTyped buf 5 = 0 ∧ aU8VecRefTyped buf 6 = 0 ∧ aU8VecRefTyped buf 7 = 0 := by
    constructor
    · intro hv; unfold wasm_checked_wasm_header_valid_p_typed at hv
      by_cases hl : aU8VecLenTyped buf ≥ 8
      · simp only [hl, ↓reduceDIte] at hv
        rw [wasm_get_eq buf 0 (by omega) (by omega), wasm_get_eq buf 1 (by omega) (by omega),
            wasm_get_eq buf 2 (by omega) (by omega), wasm_get_eq buf 3 (by omega) (by omega),
            wasm_get_eq buf 4 (by omega) (by omega), wasm_get_eq buf 5 (by omega) (by omega),
            wasm_get_eq buf 6 (by omega) (by omega), wasm_get_eq buf 7 (by omega) (by omega)] at hv
        repeat (split at hv; all_goals try cases hv)
        simp only [decide_eq_true_eq] at hv; exact ⟨by omega, by assumption, by assumption, by assumption, by assumption, by assumption, by assumption, by assumption, hv⟩
      · simp only [hl, ↓reduceDIte] at hv; cases hv
    · intro ⟨hl, h0, h1, h2, h3, h4, h5, h6, h7⟩; unfold wasm_checked_wasm_header_valid_p_typed
      rw [wasm_get_eq buf 0 (by omega) (by omega), wasm_get_eq buf 1 (by omega) (by omega),
          wasm_get_eq buf 2 (by omega) (by omega), wasm_get_eq buf 3 (by omega) (by omega),
          wasm_get_eq buf 4 (by omega) (by omega), wasm_get_eq buf 5 (by omega) (by omega),
          wasm_get_eq buf 6 (by omega) (by omega), wasm_get_eq buf 7 (by omega) (by omega),
          h0, h1, h2, h3, h4, h5, h6, h7]
      simp only [show aU8VecLenTyped buf ≥ 8 by omega, ↓reduceDIte, decide_true]
  refine ⟨hiff, fun hlen => ?_⟩
  dsimp only
  let s0 := aU8VecSetTyped buf 0 0; let s1 := aU8VecSetTyped s0 1 97; let s2 := aU8VecSetTyped s1 2 115; let s3 := aU8VecSetTyped s2 3 109
  let s4 := aU8VecSetTyped s3 4 1; let s5 := aU8VecSetTyped s4 5 0; let s6 := aU8VecSetTyped s5 6 0; let s7 := aU8VecSetTyped s6 7 0
  have hw : wasm_checked_write_wasm_header_typed buf 0 = s7 := by
    unfold wasm_checked_write_wasm_header_typed
    simp only [show ((decide ((0 : Int) < 0)) || (decide (aU8VecLenTyped buf - 0 < 8))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceDIte]
    rw [wasm_put_eq _ 0 0 (by omega) (by omega) (by omega) (by omega),
        wasm_put_eq _ (0 + 1) 97 (by omega) (by simp only [u8Len_set]; omega) (by omega) (by omega),
        wasm_put_eq _ (0 + 2) 115 (by omega) (by simp only [u8Len_set]; omega) (by omega) (by omega),
        wasm_put_eq _ (0 + 3) 109 (by omega) (by simp only [u8Len_set]; omega) (by omega) (by omega),
        wasm_put_eq _ (0 + 4) 1 (by omega) (by simp only [u8Len_set]; omega) (by omega) (by omega),
        wasm_put_eq _ (0 + 5) 0 (by omega) (by simp only [u8Len_set]; omega) (by omega) (by omega),
        wasm_put_eq _ (0 + 6) 0 (by omega) (by simp only [u8Len_set]; omega) (by omega) (by omega),
        wasm_put_eq _ (0 + 7) 0 (by omega) (by simp only [u8Len_set]; omega) (by omega) (by omega)]; rfl
  rw [hw]
  have hl : aU8VecLenTyped s7 = aU8VecLenTyped buf := by simp only [s7, s6, s5, s4, s3, s2, s1, s0, u8Len_set]
  have hb7 : aU8VecRefTyped s7 7 = 0 := u8Ref_set_same s6 7 0 (by omega) (by simp only [s6, s5, s4, s3, s2, s1, s0, u8Len_set]; omega) (by omega) (by omega)
  have hb6 : aU8VecRefTyped s7 6 = 0 := by rw [u8Ref_set_ne s6 7 6 0 (by omega) (by omega) (by omega)]; exact u8Ref_set_same s5 6 0 (by omega) (by simp only [s5, s4, s3, s2, s1, s0, u8Len_set]; omega) (by omega) (by omega)
  have hb5 : aU8VecRefTyped s7 5 = 0 := by simp only [s7, s6]; (repeat rw [u8Ref_set_ne _ _ 5 _ (by omega) (by omega) (by omega)]); exact u8Ref_set_same s4 5 0 (by omega) (by simp only [s4, s3, s2, s1, s0, u8Len_set]; omega) (by omega) (by omega)
  have hb4 : aU8VecRefTyped s7 4 = 1 := by simp only [s7, s6, s5]; (repeat rw [u8Ref_set_ne _ _ 4 _ (by omega) (by omega) (by omega)]); exact u8Ref_set_same s3 4 1 (by omega) (by simp only [s3, s2, s1, s0, u8Len_set]; omega) (by omega) (by omega)
  have hb3 : aU8VecRefTyped s7 3 = 109 := by simp only [s7, s6, s5, s4]; (repeat rw [u8Ref_set_ne _ _ 3 _ (by omega) (by omega) (by omega)]); exact u8Ref_set_same s2 3 109 (by omega) (by simp only [s2, s1, s0, u8Len_set]; omega) (by omega) (by omega)
  have hb2 : aU8VecRefTyped s7 2 = 115 := by simp only [s7, s6, s5, s4, s3]; (repeat rw [u8Ref_set_ne _ _ 2 _ (by omega) (by omega) (by omega)]); exact u8Ref_set_same s1 2 115 (by omega) (by simp only [s1, s0, u8Len_set]; omega) (by omega) (by omega)
  have hb1 : aU8VecRefTyped s7 1 = 97 := by simp only [s7, s6, s5, s4, s3, s2]; (repeat rw [u8Ref_set_ne _ _ 1 _ (by omega) (by omega) (by omega)]); exact u8Ref_set_same s0 1 97 (by omega) (by simp only [s0, u8Len_set]; omega) (by omega) (by omega)
  have hb0 : aU8VecRefTyped s7 0 = 0 := by simp only [s7, s6, s5, s4, s3, s2, s1]; (repeat rw [u8Ref_set_ne _ _ 0 _ (by omega) (by omega) (by omega)]); exact u8Ref_set_same buf 0 0 (by omega) (by omega) (by omega) (by omega)
  have hout : ∀ j, 8 ≤ j → aU8VecRefTyped s7 j = aU8VecRefTyped buf j := by
    intro j hj; simp only [s7, s6, s5, s4, s3, s2, s1, s0]
    repeat rw [u8Ref_set_ne _ _ j _ (by omega) (by omega) (by omega)]
  refine ⟨hl, ?_, hb0, hb1, hb2, hb3, hb4, hb5, hb6, hb7, hout⟩
  unfold wasm_checked_wasm_header_valid_p_typed
  rw [hl, wasm_get_eq s7 0 (by omega) (by rw [hl]; omega), wasm_get_eq s7 1 (by omega) (by rw [hl]; omega),
      wasm_get_eq s7 2 (by omega) (by rw [hl]; omega), wasm_get_eq s7 3 (by omega) (by rw [hl]; omega),
      wasm_get_eq s7 4 (by omega) (by rw [hl]; omega), wasm_get_eq s7 5 (by omega) (by rw [hl]; omega),
      wasm_get_eq s7 6 (by omega) (by rw [hl]; omega), wasm_get_eq s7 7 (by omega) (by rw [hl]; omega),
      hb0, hb1, hb2, hb3, hb4, hb5, hb6, hb7]
  simp only [hlen, ↓reduceDIte, decide_true]

/-- Non-circular RFC 3629 UTF-8 span validity over `buf[i..endv)`. -/
inductive ValidUtf8Span (buf : List Int) (endv : Int) : Int → Prop where
  | done (i : Int) : i = endv → ValidUtf8Span buf endv i
  | b1 (i : Int) :
      0 ≤ i → i < endv → endv ≤ aU8VecLenTyped buf →
      aU8VecRefTyped buf i < 128 →
      ValidUtf8Span buf endv (i + 1) →
      ValidUtf8Span buf endv i
  | b2 (i : Int) :
      0 ≤ i → i + 2 ≤ endv → endv ≤ aU8VecLenTyped buf →
      194 ≤ aU8VecRefTyped buf i → aU8VecRefTyped buf i < 224 →
      128 ≤ aU8VecRefTyped buf (i + 1) → aU8VecRefTyped buf (i + 1) ≤ 191 →
      ValidUtf8Span buf endv (i + 2) →
      ValidUtf8Span buf endv i
  | b3 (i : Int) :
      0 ≤ i → i + 3 ≤ endv → endv ≤ aU8VecLenTyped buf →
      224 ≤ aU8VecRefTyped buf i → aU8VecRefTyped buf i < 240 →
      (if aU8VecRefTyped buf i = 224 then 160 else 128) ≤ aU8VecRefTyped buf (i + 1) →
      aU8VecRefTyped buf (i + 1) ≤ (if aU8VecRefTyped buf i = 237 then 159 else 191) →
      128 ≤ aU8VecRefTyped buf (i + 2) → aU8VecRefTyped buf (i + 2) ≤ 191 →
      ValidUtf8Span buf endv (i + 3) →
      ValidUtf8Span buf endv i
  | b4 (i : Int) :
      0 ≤ i → i + 4 ≤ endv → endv ≤ aU8VecLenTyped buf →
      240 ≤ aU8VecRefTyped buf i → aU8VecRefTyped buf i < 245 →
      (if aU8VecRefTyped buf i = 240 then 144 else 128) ≤ aU8VecRefTyped buf (i + 1) →
      aU8VecRefTyped buf (i + 1) ≤ (if aU8VecRefTyped buf i = 244 then 143 else 191) →
      128 ≤ aU8VecRefTyped buf (i + 2) → aU8VecRefTyped buf (i + 2) ≤ 191 →
      128 ≤ aU8VecRefTyped buf (i + 3) → aU8VecRefTyped buf (i + 3) ≤ 191 →
      ValidUtf8Span buf endv (i + 4) →
      ValidUtf8Span buf endv i

theorem wasm_utf8_valid_sound (buf : List Int) (p endv : Int) :
    (wasm_checked_wasm_utf8_valid_p_typed buf p endv = true ↔
      0 ≤ p ∧ p ≤ endv ∧ endv ≤ aU8VecLenTyped buf ∧ ValidUtf8Span buf endv p) ∧
    (0 ≤ p ∧ p < endv ∧ endv ≤ aU8VecLenTyped buf →
      let b0 := aU8VecRefTyped buf p
      ((128 ≤ b0 ∧ b0 < 194) ∨ 245 ≤ b0 → wasm_checked_wasm_utf8_valid_p_typed buf p endv = false) ∧
      (b0 = 224 ∧ p + 3 ≤ endv ∧ aU8VecRefTyped buf (p + 1) < 160 → wasm_checked_wasm_utf8_valid_p_typed buf p endv = false) ∧
      (b0 = 237 ∧ p + 3 ≤ endv ∧ 160 ≤ aU8VecRefTyped buf (p + 1) → wasm_checked_wasm_utf8_valid_p_typed buf p endv = false) ∧
      (b0 = 240 ∧ p + 4 ≤ endv ∧ aU8VecRefTyped buf (p + 1) < 144 → wasm_checked_wasm_utf8_valid_p_typed buf p endv = false) ∧
      (b0 = 244 ∧ p + 4 ≤ endv ∧ 144 ≤ aU8VecRefTyped buf (p + 1) → wasm_checked_wasm_utf8_valid_p_typed buf p endv = false)) ∧
    (wasm_checked_wasm_custom_name_valid_p_typed buf p endv = true ↔
      0 ≤ p ∧ 0 ≤ endv ∧ p ≤ endv ∧ endv ≤ aU8VecLenTyped buf ∧
      ∃ nlen qn,
        wasm_checked_read_u32_leb_typed buf p endv = WasmCheckedWasmlebres.wasm_checked_wasmlebres nlen qn ∧
        p < qn ∧ qn ≤ endv ∧ 0 ≤ nlen ∧ qn + nlen ≤ endv ∧ ValidUtf8Span buf (qn + nlen) qn) := by
  have utf8_cont_iff : ∀ (buf : List Int) (i endv lo hi : Int),
      wasm_checked_utf8_cont_p_typed buf i endv lo hi = true ↔
        0 ≤ i ∧ i < endv ∧ i < aU8VecLenTyped buf ∧ lo ≤ aU8VecRefTyped buf i ∧ aU8VecRefTyped buf i ≤ hi := by
    intro buf i endv lo hi; unfold wasm_checked_utf8_cont_p_typed
    by_cases hc : (((decide (i ≥ 0)) && (decide (i < endv))) && (decide (i < aU8VecLenTyped buf))) = true
    · have h3 : 0 ≤ i ∧ i < endv ∧ i < aU8VecLenTyped buf := by
        simp only [Bool.and_eq_true, decide_eq_true_eq] at hc; omega
      simp only [hc, ↓reduceDIte, Bool.and_eq_true, decide_eq_true_eq]; omega
    · have hcf := Bool.eq_false_iff.mpr hc
      simp only [hcf, Bool.false_eq_true, ↓reduceDIte, false_iff]
      intro h; simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not] at hcf; omega
  have utf8_step_spec : ∀ (buf : List Int) (i endv : Int),
      0 ≤ i → i < endv → endv ≤ aU8VecLenTyped buf →
      let st := wasm_checked_utf8_step_typed buf i endv
      let b := aU8VecRefTyped buf i
      (st = 0 ∨ st = 1 ∨ st = 2 ∨ st = 3 ∨ st = 4) ∧
      (st = 1 ↔ b < 128) ∧
      (st = 2 ↔ 194 ≤ b ∧ b < 224 ∧ i + 2 ≤ endv ∧ 128 ≤ aU8VecRefTyped buf (i + 1) ∧ aU8VecRefTyped buf (i + 1) ≤ 191) ∧
      (st = 3 ↔ 224 ≤ b ∧ b < 240 ∧ i + 3 ≤ endv ∧
        (if b = 224 then 160 else 128) ≤ aU8VecRefTyped buf (i + 1) ∧
        aU8VecRefTyped buf (i + 1) ≤ (if b = 237 then 159 else 191) ∧
        128 ≤ aU8VecRefTyped buf (i + 2) ∧ aU8VecRefTyped buf (i + 2) ≤ 191) ∧
      (st = 4 ↔ 240 ≤ b ∧ b < 245 ∧ i + 4 ≤ endv ∧
        (if b = 240 then 144 else 128) ≤ aU8VecRefTyped buf (i + 1) ∧
        aU8VecRefTyped buf (i + 1) ≤ (if b = 244 then 143 else 191) ∧
        128 ≤ aU8VecRefTyped buf (i + 2) ∧ aU8VecRefTyped buf (i + 2) ≤ 191 ∧
        128 ≤ aU8VecRefTyped buf (i + 3) ∧ aU8VecRefTyped buf (i + 3) ≤ 191) := by
    intro buf i endv hi0 hlt hend
    have hb := u8Ref_bounds buf i
    have hnb : (((decide (i < 0)) || (decide (i ≥ endv))) || (decide (i ≥ aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have utf8_cont_eq : ∀ (k lo hi : Int),
        wasm_checked_utf8_cont_p_typed buf k endv lo hi =
          decide (0 ≤ k ∧ k < endv ∧ k < aU8VecLenTyped buf ∧ lo ≤ aU8VecRefTyped buf k ∧ aU8VecRefTyped buf k ≤ hi) := by
      intro k lo hi; apply Bool.eq_iff_iff.2; rw [utf8_cont_iff, decide_eq_true_eq]
    have ite_false_true : ∀ (P : Prop) [Decidable P] (b : Bool),
        ((if P then b else false) = true) ↔ (P ∧ b = true) := by
      intro P _ b; by_cases h : P <;> simp [h]
    dsimp only
    have hunf : wasm_checked_utf8_step_typed buf i endv =
        let b := aU8VecRefTyped buf i
        if b < 128 then 1
        else if b < 194 then 0
        else if b < 224 then
          if i + 2 ≤ endv ∧ 128 ≤ aU8VecRefTyped buf (i + 1) ∧ aU8VecRefTyped buf (i + 1) ≤ 191 then 2 else 0
        else if b < 240 then
          if i + 3 ≤ endv ∧
              (if b = 224 then 160 else 128) ≤ aU8VecRefTyped buf (i + 1) ∧
              aU8VecRefTyped buf (i + 1) ≤ (if b = 237 then 159 else 191) ∧
              128 ≤ aU8VecRefTyped buf (i + 2) ∧ aU8VecRefTyped buf (i + 2) ≤ 191 then 3 else 0
        else if b < 245 then
          if i + 4 ≤ endv ∧
              (if b = 240 then 144 else 128) ≤ aU8VecRefTyped buf (i + 1) ∧
              aU8VecRefTyped buf (i + 1) ≤ (if b = 244 then 143 else 191) ∧
              128 ≤ aU8VecRefTyped buf (i + 2) ∧ aU8VecRefTyped buf (i + 2) ≤ 191 ∧
              128 ≤ aU8VecRefTyped buf (i + 3) ∧ aU8VecRefTyped buf (i + 3) ≤ 191 then 4 else 0
        else 0 := by
      unfold wasm_checked_utf8_step_typed; dsimp only
      simp only [hnb, Bool.false_eq_true, ↓reduceDIte, utf8_cont_eq]
      by_cases h1 : aU8VecRefTyped buf i < 128; · simp only [h1, ↓reduceDIte, ↓reduceIte]
      · simp only [h1, ↓reduceDIte, ↓reduceIte]
        by_cases h194 : aU8VecRefTyped buf i < 194; · simp only [h194, ↓reduceDIte, ↓reduceIte]
        · simp only [h194, ↓reduceDIte, ↓reduceIte]
          by_cases h224 : aU8VecRefTyped buf i < 224
          · simp only [h224, ↓reduceDIte, ↓reduceIte, dite_eq_ite]
            apply ite_congr _ (fun _ => rfl) (fun _ => rfl)
            simp only [ite_false_true, decide_eq_true_eq]; apply propext; constructor <;> intro h <;> omega
          · simp only [h224, ↓reduceDIte, ↓reduceIte]
            by_cases h240 : aU8VecRefTyped buf i < 240
            · simp only [h240, ↓reduceDIte, ↓reduceIte, dite_eq_ite]
              apply ite_congr _ (fun _ => rfl) (fun _ => rfl)
              simp only [ite_false_true, decide_eq_true_eq]; apply propext; constructor <;> intro h <;> omega
            · simp only [h240, ↓reduceDIte, ↓reduceIte]
              by_cases h245 : aU8VecRefTyped buf i < 245
              · simp only [h245, ↓reduceDIte, ↓reduceIte, dite_eq_ite]
                apply ite_congr _ (fun _ => rfl) (fun _ => rfl)
                simp only [ite_false_true, decide_eq_true_eq]; apply propext; constructor <;> intro h <;> omega
              · simp only [h245, ↓reduceDIte, ↓reduceIte]
    rw [hunf]; dsimp only
    repeat (first | split | omega | (refine ⟨by omega, by omega, by omega, by omega, by omega⟩) |
      (refine ⟨by omega, ?_, ?_, ?_, ?_⟩ <;> (constructor <;> intro h <;> (try omega) <;> (try simp_all))))
  have wasm_utf8_loop_iff : ∀ (k : Nat) (buf : List Int) (i endv rem : Int) (_hr : rem ≥ 0),
      rem = (k : Int) → 0 ≤ i → i ≤ endv → endv - i ≤ rem → endv ≤ aU8VecLenTyped buf →
      (wasm_checked_wasm_utf8_loop_typed buf i endv rem _hr = true ↔ ValidUtf8Span buf endv i) := by
    intro k; induction k with
    | zero =>
      intro buf i endv rem _ hrem _ _ hle _
      have hie : i = endv := by omega
      subst hie
      rw [wasm_checked_wasm_utf8_loop_typed]
      simp only [Int.le_refl, ↓reduceDIte, decide_true, true_iff]
      exact ValidUtf8Span.done i rfl
    | succ k ih =>
      intro buf i endv rem _ hrem hi0 hle hrem_ge hend
      by_cases hge : i ≥ endv
      · have hie : i = endv := by omega
        subst hie
        rw [wasm_checked_wasm_utf8_loop_typed]
        simp only [Int.le_refl, ↓reduceDIte, decide_true, true_iff]
        exact ValidUtf8Span.done i rfl
      · have hlt : i < endv := by omega
        rw [wasm_checked_wasm_utf8_loop_typed]
        simp only [hge, show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
        have hsp := utf8_step_spec buf i endv hi0 hlt hend
        dsimp only at hsp
        rcases hsp.1 with h0 | h1 | h2 | h3 | h4
        · rw [h0]; split
          · rename_i hc; (try simp only [Bool.and_eq_true, decide_eq_true_eq] at hc); omega
          · simp only [Bool.false_eq_true, false_iff]
            intro hv; cases hv with
            | done _ he => omega
            | b1 _ _ _ _ hlt128 _ => have := hsp.2.1.2 hlt128; omega
            | b2 _ _ hle2 _ h194 h224 hc1a hc1b _ => have := hsp.2.2.1.2 ⟨h194, h224, hle2, hc1a, hc1b⟩; omega
            | b3 _ _ hle3 _ h224 h240 hc1a hc1b hc2a hc2b _ => have := hsp.2.2.2.1.2 ⟨h224, h240, hle3, hc1a, hc1b, hc2a, hc2b⟩; omega
            | b4 _ _ hle4 _ h240 h245 hc1a hc1b hc2a hc2b hc3a hc3b _ => have := hsp.2.2.2.2.2 ⟨h240, h245, hle4, hc1a, hc1b, hc2a, hc2b, hc3a, hc3b⟩; omega
        · have hb1 := hsp.2.1.1 h1
          rw [h1]; split
          · rw [ih buf (i + 1) endv (rem - 1) (by omega) (by omega) (by omega) (by omega) (by omega) hend]
            exact ⟨fun hv => ValidUtf8Span.b1 i hi0 hlt hend hb1 hv,
                   fun hv => by cases hv with | b1 _ _ _ _ _ hn => exact hn | _ => omega⟩
          · rename_i hc; (try simp only [Bool.and_eq_true, decide_eq_true_eq] at hc); omega
        · have hb2 := hsp.2.2.1.1 h2
          rw [h2]; split
          · rw [ih buf (i + 2) endv (rem - 1) (by omega) (by omega) (by omega) (by omega) (by omega) hend]
            exact ⟨fun hv => ValidUtf8Span.b2 i hi0 hb2.2.2.1 hend hb2.1 hb2.2.1 hb2.2.2.2.1 hb2.2.2.2.2 hv,
                   fun hv => by cases hv with | b2 _ _ _ _ _ _ _ _ hn => exact hn | _ => omega⟩
          · rename_i hc; (try simp only [Bool.and_eq_true, decide_eq_true_eq] at hc); omega
        · have hb3 := hsp.2.2.2.1.1 h3
          rw [h3]; split
          · rw [ih buf (i + 3) endv (rem - 1) (by omega) (by omega) (by omega) (by omega) (by omega) hend]
            exact ⟨fun hv => ValidUtf8Span.b3 i hi0 hb3.2.2.1 hend hb3.1 hb3.2.1 hb3.2.2.2.1 hb3.2.2.2.2.1 hb3.2.2.2.2.2.1 hb3.2.2.2.2.2.2 hv,
                   fun hv => by cases hv with | b3 _ _ _ _ _ _ _ _ _ _ hn => exact hn | _ => omega⟩
          · rename_i hc; (try simp only [Bool.and_eq_true, decide_eq_true_eq] at hc); omega
        · have hb4 := hsp.2.2.2.2.1 h4
          rw [h4]; split
          · rw [ih buf (i + 4) endv (rem - 1) (by omega) (by omega) (by omega) (by omega) (by omega) hend]
            exact ⟨fun hv => ValidUtf8Span.b4 i hi0 hb4.2.2.1 hend hb4.1 hb4.2.1 hb4.2.2.2.1 hb4.2.2.2.2.1 hb4.2.2.2.2.2.1 hb4.2.2.2.2.2.2.1 hb4.2.2.2.2.2.2.2.1 hb4.2.2.2.2.2.2.2.2 hv,
                   fun hv => by cases hv with | b4 _ _ _ _ _ _ _ _ _ _ _ _ hn => exact hn | _ => omega⟩
          · rename_i hc; (try simp only [Bool.and_eq_true, decide_eq_true_eq] at hc); omega
  have hiff_all : ∀ (b : List Int) (p0 e0 : Int),
      wasm_checked_wasm_utf8_valid_p_typed b p0 e0 = true ↔
        0 ≤ p0 ∧ p0 ≤ e0 ∧ e0 ≤ aU8VecLenTyped b ∧ ValidUtf8Span b e0 p0 := by
    intro b p0 e0; unfold wasm_checked_wasm_utf8_valid_p_typed
    by_cases hoob : ((((decide (p0 < 0)) || (decide (e0 < 0))) || (decide (p0 > e0))) || (decide (e0 > aU8VecLenTyped b))) = true
    · simp only [hoob, ↓reduceDIte, Bool.false_eq_true, false_iff]
      intro h; simp only [Bool.or_eq_true, decide_eq_true_eq] at hoob; omega
    · have hok : 0 ≤ p0 ∧ p0 ≤ e0 ∧ e0 ≤ aU8VecLenTyped b := by
        simp only [Bool.or_eq_true, decide_eq_true_eq] at hoob; omega
      simp only [hoob, Bool.false_eq_true, ↓reduceDIte]
      rw [wasm_utf8_loop_iff (e0 - p0).toNat b p0 e0 (e0 - p0) (by omega) (by omega) hok.1 hok.2.1 (by omega) hok.2.2]
      exact ⟨fun hv => ⟨hok.1, hok.2.1, hok.2.2, hv⟩, fun h => h.2.2.2⟩
  have hiff := hiff_all buf p endv
  refine ⟨hiff, fun ⟨hp0, hlt, hend⟩ => ?_, ?_⟩
  · dsimp only
    refine ⟨fun hbad => ?_, fun ⟨he0, _, hlo⟩ => ?_, fun ⟨hed, _, hhi⟩ => ?_, fun ⟨hf0, _, hlo⟩ => ?_, fun ⟨hf4, _, hhi⟩ => ?_⟩
    · cases h : wasm_checked_wasm_utf8_valid_p_typed buf p endv
      · rfl
      · have hv := (hiff.1 h).2.2.2; cases hv <;> omega
    · cases h : wasm_checked_wasm_utf8_valid_p_typed buf p endv
      · rfl
      · have hv := (hiff.1 h).2.2.2
        cases hv with
        | b3 _ _ _ _ _ _ hc1a _ _ _ _ => simp only [he0, ↓reduceIte] at hc1a; omega
        | _ => omega
    · cases h : wasm_checked_wasm_utf8_valid_p_typed buf p endv
      · rfl
      · have hv := (hiff.1 h).2.2.2
        cases hv with
        | b3 _ _ _ _ _ _ _ hc1b _ _ _ => simp only [hed, ↓reduceIte] at hc1b; omega
        | _ => omega
    · cases h : wasm_checked_wasm_utf8_valid_p_typed buf p endv
      · rfl
      · have hv := (hiff.1 h).2.2.2
        cases hv with
        | b4 _ _ _ _ _ _ hc1a _ _ _ _ _ _ => simp only [hf0, ↓reduceIte] at hc1a; omega
        | _ => omega
    · cases h : wasm_checked_wasm_utf8_valid_p_typed buf p endv
      · rfl
      · have hv := (hiff.1 h).2.2.2
        cases hv with
        | b4 _ _ _ _ _ _ _ hc1b _ _ _ _ _ => simp only [hf4, ↓reduceIte] at hc1b; omega
        | _ => omega
  · unfold wasm_checked_wasm_custom_name_valid_p_typed
    by_cases hoob : ((((decide (p < 0)) || (decide (endv < 0))) || (decide (p > endv))) || (decide (endv > aU8VecLenTyped buf))) = true
    · simp only [hoob, ↓reduceDIte, Bool.false_eq_true, false_iff]
      intro h; simp only [Bool.or_eq_true, decide_eq_true_eq] at hoob; omega
    · have harg : 0 ≤ p ∧ 0 ≤ endv ∧ p ≤ endv ∧ endv ≤ aU8VecLenTyped buf := by
        simp only [Bool.or_eq_true, decide_eq_true_eq] at hoob; omega
      simp only [hoob, Bool.false_eq_true, ↓reduceDIte]
      cases hleb : wasm_checked_read_u32_leb_typed buf p endv with
      | wasm_checked_wasmlebres nlen0 q0 =>
        simp only [Int.add_zero]
        constructor
        · intro ht
          have h4 : q0 > p ∧ q0 ≤ endv ∧ nlen0 ≥ 0 ∧ nlen0 ≤ endv - q0 ∧
              wasm_checked_wasm_utf8_valid_p_typed buf q0 (q0 + nlen0) = true := by
            repeat (split at ht; all_goals try cases ht)
            exact ⟨by assumption, by assumption, by assumption, by assumption, ht⟩
          have hu := (hiff_all buf q0 (q0 + nlen0)).1 h4.2.2.2.2
          exact ⟨harg.1, harg.2.1, harg.2.2.1, harg.2.2.2, nlen0, q0, rfl, by omega, by omega, by omega, by omega, hu.2.2.2⟩
        · intro ⟨_, _, _, _, nlen, qn, heq, h1, h2, h3, h4, hu⟩
          cases heq
          simp only [show q0 > p by omega, show q0 ≤ endv by omega, show nlen0 ≥ 0 by omega,
                     show nlen0 ≤ endv - q0 by omega, ↓reduceDIte]
          exact (hiff_all buf q0 (q0 + nlen0)).2 ⟨by omega, by omega, by omega, hu⟩

/-- Non-circular Wasm32 section stream validity unfolding LEB128 length and custom-section UTF-8 name framing directly. -/
inductive ValidWasmSecs (buf : List Int) (endv : Int) (mvp : Bool) : Int → Int → Prop where
  | done (pos prev : Int) : pos = endv → ValidWasmSecs buf endv mvp pos prev
  | step (pos prev id rk sz q nxt : Int) :
      0 ≤ pos → pos < endv → endv ≤ aU8VecLenTyped buf →
      id = aU8VecRefTyped buf pos →
      rk = wasm_checked_wasm_sec_rank_typed id mvp → 0 ≤ rk → (rk = 0 ∨ prev < rk) →
      wasm_checked_read_u32_leb_typed buf (pos + 1) endv = WasmCheckedWasmlebres.wasm_checked_wasmlebres sz q →
      pos + 1 < q → q ≤ endv → 0 ≤ sz → q + sz = nxt → nxt ≤ endv →
      (id = 0 → ∃ nlen qn,
        wasm_checked_read_u32_leb_typed buf q nxt = WasmCheckedWasmlebres.wasm_checked_wasmlebres nlen qn ∧
        q < qn ∧ qn ≤ nxt ∧ 0 ≤ nlen ∧ qn + nlen ≤ nxt ∧ ValidUtf8Span buf (qn + nlen) qn) →
      ValidWasmSecs buf endv mvp nxt (if rk > 0 then rk else prev) →
      ValidWasmSecs buf endv mvp pos prev

private theorem custom_name_valid_iff (buf : List Int) (p endv : Int) :
    wasm_checked_wasm_custom_name_valid_p_typed buf p endv = true ↔
      0 ≤ p ∧ 0 ≤ endv ∧ p ≤ endv ∧ endv ≤ aU8VecLenTyped buf ∧
      ∃ nlen qn,
        wasm_checked_read_u32_leb_typed buf p endv = WasmCheckedWasmlebres.wasm_checked_wasmlebres nlen qn ∧
        p < qn ∧ qn ≤ endv ∧ 0 ≤ nlen ∧ qn + nlen ≤ endv ∧ ValidUtf8Span buf (qn + nlen) qn :=
  (wasm_utf8_valid_sound buf p endv).2.2

private theorem valid_utf8_span_shift_congr (b1 b2 : List Int) (p1 p2 len : Int)
    (hp1 : 0 ≤ p1) (he1 : p1 + len ≤ aU8VecLenTyped b1)
    (hp2 : 0 ≤ p2) (he2 : p2 + len ≤ aU8VecLenTyped b2) (hlen : 0 ≤ len)
    (hagg : ∀ d, 0 ≤ d → d < len → aU8VecRefTyped b1 (p1 + d) = aU8VecRefTyped b2 (p2 + d)) :
    ∀ k : Nat, ∀ i1 : Int, p1 ≤ i1 → i1 ≤ p1 + len → ((p1 + len) - i1).toNat ≤ k →
      ValidUtf8Span b1 (p1 + len) i1 → ValidUtf8Span b2 (p2 + len) (p2 + (i1 - p1)) := by
  intro k
  induction k with
  | zero =>
    intro i1 _ _ hk _
    exact ValidUtf8Span.done _ (by omega)
  | succ k ih =>
    intro i1 hlo hhi hk hv
    have hb : ∀ j : Int, i1 ≤ j → j < p1 + len → aU8VecRefTyped b1 j = aU8VecRefTyped b2 (p2 + (j - p1)) := by
      intro j hj1 hj2
      have h := hagg (j - p1) (by omega) (by omega)
      simp only [show p1 + (j - p1) = j by omega] at h; exact h
    cases hv with
    | done _ he => exact ValidUtf8Span.done _ (by omega)
    | b1 _ _ hlt _ h128 hnext =>
      have h0 := hb i1 (by omega) hlt
      exact ValidUtf8Span.b1 (p2 + (i1 - p1)) (by omega) (by omega) he2 (by rw [← h0]; exact h128)
        (by rw [show p2 + (i1 - p1) + 1 = p2 + (i1 + 1 - p1) by omega]; exact ih (i1 + 1) (by omega) (by omega) (by omega) hnext)
    | b2 _ _ hle _ h194 h224 hc1a hc1b hnext =>
      have h0 := hb i1 (by omega) (by omega)
      have h1 := hb (i1 + 1) (by omega) (by omega)
      rw [show p2 + (i1 + 1 - p1) = p2 + (i1 - p1) + 1 by omega] at h1
      exact ValidUtf8Span.b2 (p2 + (i1 - p1)) (by omega) (by omega) he2 (by rw [← h0]; exact h194) (by rw [← h0]; exact h224)
        (by rw [← h1]; exact hc1a) (by rw [← h1]; exact hc1b)
        (by rw [show p2 + (i1 - p1) + 2 = p2 + (i1 + 2 - p1) by omega]; exact ih (i1 + 2) (by omega) (by omega) (by omega) hnext)
    | b3 _ _ hle _ h224 h240 hc1a hc1b hc2a hc2b hnext =>
      have h0 := hb i1 (by omega) (by omega)
      have h1 := hb (i1 + 1) (by omega) (by omega)
      have h2 := hb (i1 + 2) (by omega) (by omega)
      rw [show p2 + (i1 + 1 - p1) = p2 + (i1 - p1) + 1 by omega] at h1
      rw [show p2 + (i1 + 2 - p1) = p2 + (i1 - p1) + 2 by omega] at h2
      exact ValidUtf8Span.b3 (p2 + (i1 - p1)) (by omega) (by omega) he2 (by rw [← h0]; exact h224) (by rw [← h0]; exact h240)
        (by rw [← h0, ← h1]; exact hc1a) (by rw [← h0, ← h1]; exact hc1b)
        (by rw [← h2]; exact hc2a) (by rw [← h2]; exact hc2b)
        (by rw [show p2 + (i1 - p1) + 3 = p2 + (i1 + 3 - p1) by omega]; exact ih (i1 + 3) (by omega) (by omega) (by omega) hnext)
    | b4 _ _ hle _ h240 h245 hc1a hc1b hc2a hc2b hc3a hc3b hnext =>
      have h0 := hb i1 (by omega) (by omega)
      have h1 := hb (i1 + 1) (by omega) (by omega)
      have h2 := hb (i1 + 2) (by omega) (by omega)
      have h3 := hb (i1 + 3) (by omega) (by omega)
      rw [show p2 + (i1 + 1 - p1) = p2 + (i1 - p1) + 1 by omega] at h1
      rw [show p2 + (i1 + 2 - p1) = p2 + (i1 - p1) + 2 by omega] at h2
      rw [show p2 + (i1 + 3 - p1) = p2 + (i1 - p1) + 3 by omega] at h3
      exact ValidUtf8Span.b4 (p2 + (i1 - p1)) (by omega) (by omega) he2 (by rw [← h0]; exact h240) (by rw [← h0]; exact h245)
        (by rw [← h0, ← h1]; exact hc1a) (by rw [← h0, ← h1]; exact hc1b)
        (by rw [← h2]; exact hc2a) (by rw [← h2]; exact hc2b)
        (by rw [← h3]; exact hc3a) (by rw [← h3]; exact hc3b)
        (by rw [show p2 + (i1 - p1) + 4 = p2 + (i1 + 4 - p1) by omega]; exact ih (i1 + 4) (by omega) (by omega) (by omega) hnext)

private theorem sec_next_pos_unfold (buf : List Int) (id pos endv nxt : Int)
    (hp0 : 0 ≤ pos) (hnxt0 : pos < nxt) (hnxte : nxt ≤ endv)
    (heq : wasm_checked_wasm_sec_next_pos_typed buf id (pos + 1) endv = nxt) :
    ∃ sz q,
      wasm_checked_read_u32_leb_typed buf (pos + 1) endv = WasmCheckedWasmlebres.wasm_checked_wasmlebres sz q ∧
      pos + 1 < q ∧ q ≤ endv ∧ 0 ≤ sz ∧ q + sz = nxt ∧
      (id = 0 → ∃ nlen qn,
        wasm_checked_read_u32_leb_typed buf q nxt = WasmCheckedWasmlebres.wasm_checked_wasmlebres nlen qn ∧
        q < qn ∧ qn ≤ nxt ∧ 0 ≤ nlen ∧ qn + nlen ≤ nxt ∧ ValidUtf8Span buf (qn + nlen) qn) := by
  unfold wasm_checked_wasm_sec_next_pos_typed at heq
  cases hleb : wasm_checked_read_u32_leb_typed buf (pos + 1) endv with
  | wasm_checked_wasmlebres sz0 q0 =>
    rw [hleb] at heq; dsimp only at heq; simp only [Int.add_zero] at heq
    by_cases hbad : ((((decide (q0 ≤ pos + 1)) || (decide (q0 > endv))) || (decide (sz0 < 0))) || (decide (sz0 > endv - q0))) = true
    · simp only [hbad, ↓reduceDIte] at heq; omega
    · simp only [hbad, Bool.false_eq_true, ↓reduceDIte] at heq
      have hok : pos + 1 < q0 ∧ q0 ≤ endv ∧ 0 ≤ sz0 ∧ q0 + sz0 ≤ endv := by
        simp only [Bool.or_eq_true, decide_eq_true_eq] at hbad; omega
      by_cases hcust : (if _h : id = 0 then !wasm_checked_wasm_custom_name_valid_p_typed buf q0 (q0 + sz0) else false) = true
      · simp only [hcust, ↓reduceDIte] at heq; omega
      · simp only [hcust, ↓reduceDIte] at heq
        refine ⟨sz0, q0, rfl, hok.1, hok.2.1, hok.2.2.1, heq, fun hid => ?_⟩
        simp only [hid, ↓reduceDIte, Bool.not_eq_true'] at hcust
        have hc := (custom_name_valid_iff buf q0 (q0 + sz0)).1 (by cases h : wasm_checked_wasm_custom_name_valid_p_typed buf q0 (q0 + sz0) <;> simp_all)
        rw [← heq]; exact hc.2.2.2.2

private theorem wasm_validate_loop_sound (k : Nat) :
    ∀ (buf : List Int) (pos endv prev rem : Int) (mvp : Bool) (_hr : rem ≥ 0),
      rem = (k : Int) → 0 ≤ pos → pos ≤ endv → endv ≤ aU8VecLenTyped buf →
      wasm_checked_wasm_validate_secs_loop_typed buf pos endv prev mvp rem _hr = endv →
      ValidWasmSecs buf endv mvp pos prev := by
  induction k with
  | zero =>
    intro buf pos endv prev rem mvp _ hrem hp0 hpe hend hok; rw [wasm_checked_wasm_validate_secs_loop_typed] at hok
    by_cases hge : pos ≥ endv; · exact ValidWasmSecs.done pos prev (by omega)
    · simp only [hge, show rem ≤ 0 by omega, ↓reduceDIte] at hok; omega
  | succ k ih =>
    intro buf pos endv prev rem mvp _ hrem hp0 hpe hend hok; rw [wasm_checked_wasm_validate_secs_loop_typed] at hok
    by_cases hge : pos ≥ endv; · exact ValidWasmSecs.done pos prev (by omega)
    · have hnb : ((decide (pos < 0)) || (decide (pos ≥ aU8VecLenTyped buf))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hge, show ¬ (rem ≤ 0) by omega, hnb, Bool.false_eq_true, ↓reduceDIte] at hok
      let id := aU8VecRefTyped buf pos
      let rk := wasm_checked_wasm_sec_rank_typed id mvp
      by_cases hrk0 : rk < 0; · simp only [id, rk, hrk0, ↓reduceDIte] at hok; omega
      · by_cases hord : ((decide (rk > 0)) && (decide (rk ≤ prev))) = true
        · simp only [id, rk, hrk0, hord, ↓reduceDIte] at hok; omega
        · simp only [id, rk, hrk0, hord, Bool.false_eq_true, ↓reduceDIte] at hok
          let nxt := wasm_checked_wasm_sec_next_pos_typed buf id (pos + 1) endv
          by_cases hbad : ((decide (nxt ≤ pos)) || (decide (nxt > endv))) = true
          · dsimp only [nxt, id] at hbad; simp only [hbad, ↓reduceDIte] at hok; omega
          · have hbadf : ((decide (nxt ≤ pos)) || (decide (nxt > endv))) = false := Bool.eq_false_iff.mpr hbad
            dsimp only [nxt, id] at hbadf
            simp only [hbadf, Bool.false_eq_true, ↓reduceDIte, dite_eq_ite] at hok
            have hnxt : pos < nxt ∧ nxt ≤ endv := by dsimp only [nxt, id]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not] at hbadf; omega
            have hmono : rk = 0 ∨ prev < rk := by simp only [Bool.and_eq_true, decide_eq_true_eq] at hord; omega
            obtain ⟨sz, q, hleb, hq1, hq2, hsz0, hqsz, hcust⟩ := sec_next_pos_unfold buf id pos endv nxt hp0 hnxt.1 hnxt.2 rfl
            exact ValidWasmSecs.step pos prev id rk sz q nxt hp0 (by omega) hend rfl rfl (by omega) hmono
              hleb hq1 hq2 hsz0 hqsz hnxt.2 hcust
              (ih buf nxt endv (if rk > 0 then rk else prev) (rem - 1) mvp (by omega) (by omega) (by omega) hnxt.2 hend hok)

theorem wasm_section_order_monotone (buf : List Int) (pos endv prev : Int) (mvp : Bool)
    (hp0 : 0 ≤ pos) (hpe : pos ≤ endv) (hend : endv ≤ aU8VecLenTyped buf) :
    (wasm_checked_wasm_validate_sections_typed buf pos endv prev mvp = endv → ValidWasmSecs buf endv mvp pos prev) ∧
    (∀ (_hlt : pos < endv),
      let id := aU8VecRefTyped buf pos; let rk := wasm_checked_wasm_sec_rank_typed id mvp
      (rk < 0 → wasm_checked_wasm_validate_sections_typed buf pos endv prev mvp = -1) ∧
      (0 < rk ∧ rk ≤ prev → wasm_checked_wasm_validate_sections_typed buf pos endv prev mvp = -2) ∧
      (id = 0 → rk = 0 ∧
        (∀ sz q, wasm_checked_read_u32_leb_typed buf (pos + 1) endv = WasmCheckedWasmlebres.wasm_checked_wasmlebres sz q →
          (q ≤ pos + 1 ∨ q > endv ∨ sz < 0 ∨ q + sz > endv ∨ wasm_checked_wasm_custom_name_valid_p_typed buf q (q + sz) = false) →
          wasm_checked_wasm_validate_sections_typed buf pos endv prev mvp = -3) ∧
        (∀ sz q, wasm_checked_read_u32_leb_typed buf (pos + 1) endv = WasmCheckedWasmlebres.wasm_checked_wasmlebres sz q →
          pos + 1 < q → q ≤ endv → 0 ≤ sz → q + sz ≤ endv →
          wasm_checked_wasm_custom_name_valid_p_typed buf q (q + sz) = true →
          wasm_checked_wasm_validate_sections_typed buf pos endv prev mvp =
            wasm_checked_wasm_validate_secs_loop_typed buf (q + sz) endv prev mvp (endv - pos - 1) (by omega)))) ∧
    (∀ id, (id < 0 ∨ id > 13 → wasm_checked_wasm_sec_rank_typed id mvp = -1)) ∧
    (wasm_checked_wasm_sec_rank_typed 0 mvp = 0 ∧ wasm_checked_wasm_sec_rank_typed 1 mvp = 1 ∧
     wasm_checked_wasm_sec_rank_typed 2 mvp = 2 ∧ wasm_checked_wasm_sec_rank_typed 3 mvp = 3 ∧
     wasm_checked_wasm_sec_rank_typed 4 mvp = 4 ∧ wasm_checked_wasm_sec_rank_typed 5 mvp = 5 ∧
     wasm_checked_wasm_sec_rank_typed 13 mvp = (if mvp then -1 else 6) ∧
     wasm_checked_wasm_sec_rank_typed 6 mvp = 7 ∧ wasm_checked_wasm_sec_rank_typed 7 mvp = 8 ∧
     wasm_checked_wasm_sec_rank_typed 8 mvp = 9 ∧ wasm_checked_wasm_sec_rank_typed 9 mvp = 10 ∧
     wasm_checked_wasm_sec_rank_typed 12 mvp = (if mvp then -1 else 11) ∧
     wasm_checked_wasm_sec_rank_typed 10 mvp = 12 ∧ wasm_checked_wasm_sec_rank_typed 11 mvp = 13) ∧
    (wasm_checked_wasm_sec_rank_typed 1 false < wasm_checked_wasm_sec_rank_typed 2 false ∧
     wasm_checked_wasm_sec_rank_typed 2 false < wasm_checked_wasm_sec_rank_typed 3 false ∧
     wasm_checked_wasm_sec_rank_typed 3 false < wasm_checked_wasm_sec_rank_typed 4 false ∧
     wasm_checked_wasm_sec_rank_typed 4 false < wasm_checked_wasm_sec_rank_typed 5 false ∧
     wasm_checked_wasm_sec_rank_typed 5 false < wasm_checked_wasm_sec_rank_typed 13 false ∧
     wasm_checked_wasm_sec_rank_typed 13 false < wasm_checked_wasm_sec_rank_typed 6 false ∧
     wasm_checked_wasm_sec_rank_typed 6 false < wasm_checked_wasm_sec_rank_typed 7 false ∧
     wasm_checked_wasm_sec_rank_typed 7 false < wasm_checked_wasm_sec_rank_typed 8 false ∧
     wasm_checked_wasm_sec_rank_typed 8 false < wasm_checked_wasm_sec_rank_typed 9 false ∧
     wasm_checked_wasm_sec_rank_typed 9 false < wasm_checked_wasm_sec_rank_typed 12 false ∧
     wasm_checked_wasm_sec_rank_typed 12 false < wasm_checked_wasm_sec_rank_typed 10 false ∧
     wasm_checked_wasm_sec_rank_typed 10 false < wasm_checked_wasm_sec_rank_typed 11 false) := by
  have hnb0 : ((((decide (pos < 0)) || (decide (endv < 0))) || (decide (pos > endv))) || (decide (endv > aU8VecLenTyped buf))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  refine ⟨fun hok => ?_, fun hlt => ?_, fun id hout => ?_, ?_, by decide⟩
  · unfold wasm_checked_wasm_validate_sections_typed at hok; simp only [hnb0, Bool.false_eq_true, ↓reduceDIte] at hok
    exact wasm_validate_loop_sound (endv - pos).toNat buf pos endv prev (endv - pos) mvp (by omega) (by omega) hp0 hpe hend hok
  · dsimp only
    have hopen : wasm_checked_wasm_validate_sections_typed buf pos endv prev mvp =
        wasm_checked_wasm_validate_secs_loop_typed buf pos endv prev mvp (endv - pos) (by omega) := by
      unfold wasm_checked_wasm_validate_sections_typed; simp only [hnb0, Bool.false_eq_true, ↓reduceDIte]
    have hnb1 : ((decide (pos < 0)) || (decide (pos ≥ aU8VecLenTyped buf))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    refine ⟨fun hrk => ?_, fun ⟨hrk1, hrk2⟩ => ?_, fun hid => ?_⟩
    · rw [hopen, wasm_checked_wasm_validate_secs_loop_typed]
      simp only [show ¬ (pos ≥ endv) by omega, show ¬ (endv - pos ≤ 0) by omega, hnb1, Bool.false_eq_true, hrk, ↓reduceDIte]
    · rw [hopen, wasm_checked_wasm_validate_secs_loop_typed]
      have hord : ((decide (wasm_checked_wasm_sec_rank_typed (aU8VecRefTyped buf pos) mvp > 0)) &&
                   (decide (wasm_checked_wasm_sec_rank_typed (aU8VecRefTyped buf pos) mvp ≤ prev))) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      simp only [show ¬ (pos ≥ endv) by omega, show ¬ (endv - pos ≤ 0) by omega, hnb1, Bool.false_eq_true,
                 show ¬ (wasm_checked_wasm_sec_rank_typed (aU8VecRefTyped buf pos) mvp < 0) by omega, hord, ↓reduceDIte]
    · have hrk0 : wasm_checked_wasm_sec_rank_typed (aU8VecRefTyped buf pos) mvp = 0 := by rw [hid]; cases mvp <;> decide
      refine ⟨hrk0, fun sz q hleb hbad => ?_, fun sz q hleb hq1 hq2 hsz0 hqsz hcn => ?_⟩
      · have hnp : wasm_checked_wasm_sec_next_pos_typed buf (aU8VecRefTyped buf pos) (pos + 1) endv = -3 := by
          unfold wasm_checked_wasm_sec_next_pos_typed; rw [hleb, hid]; dsimp only; simp only [Int.add_zero]
          by_cases hb1 : ((((decide (q ≤ pos + 1)) || (decide (q > endv))) || (decide (sz < 0))) || (decide (sz > endv - q))) = true
          · simp only [hb1, ↓reduceDIte]
          · have hcn' : wasm_checked_wasm_custom_name_valid_p_typed buf q (q + sz) = false := by
              simp only [Bool.or_eq_true, decide_eq_true_eq] at hb1
              rcases hbad with h | h | h | h | h <;> first | exact h | omega
            simp only [hb1, Bool.false_eq_true, ↓reduceDIte, hcn', Bool.not_false]
        rw [hopen, wasm_checked_wasm_validate_secs_loop_typed]
        simp only [show ¬ (pos ≥ endv) by omega, show ¬ (endv - pos ≤ 0) by omega, hnb1, hrk0, hnp,
                   show ¬ ((0 : Int) < 0) by omega, show ¬ ((0 : Int) > 0) by omega, decide_false, Bool.false_and,
                   show ((decide ((-3 : Int) ≤ pos)) || (decide ((-3 : Int) > endv))) = true by
                     simp only [Bool.or_eq_true, decide_eq_true_eq]; omega,
                   Bool.false_eq_true, ↓reduceDIte]
      · have hnp : wasm_checked_wasm_sec_next_pos_typed buf (aU8VecRefTyped buf pos) (pos + 1) endv = q + sz := by
          unfold wasm_checked_wasm_sec_next_pos_typed; rw [hleb, hid]; dsimp only; simp only [Int.add_zero]
          have hb1 : ((((decide (q ≤ pos + 1)) || (decide (q > endv))) || (decide (sz < 0))) || (decide (sz > endv - q))) = false := by
            simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
          simp only [hb1, Bool.false_eq_true, hcn, Bool.not_true, ↓reduceDIte]
        rw [hopen, wasm_checked_wasm_validate_secs_loop_typed]
        have hb2 : ((decide (q + sz ≤ pos)) || (decide (q + sz > endv))) = false := by
          simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [show ¬ (pos ≥ endv) by omega, show ¬ (endv - pos ≤ 0) by omega, hnb1, hrk0, hnp, hb2,
                   show ¬ ((0 : Int) < 0) by omega, show ¬ ((0 : Int) > 0) by omega, decide_false, Bool.false_and,
                   Bool.false_eq_true, ↓reduceDIte]
  · unfold wasm_checked_wasm_sec_rank_typed
    simp only [show id ≠ 0 by omega, show id ≠ 1 by omega, show id ≠ 2 by omega, show id ≠ 3 by omega, show id ≠ 4 by omega,
               show id ≠ 5 by omega, show id ≠ 6 by omega, show id ≠ 7 by omega, show id ≠ 8 by omega, show id ≠ 9 by omega,
               show id ≠ 10 by omega, show id ≠ 11 by omega, show id ≠ 12 by omega, show id ≠ 13 by omega, ↓reduceDIte]
  · cases mvp <;> decide

private theorem sec_rank_nonneg_bounds (id : Int) (mvp : Bool)
    (h : 0 ≤ wasm_checked_wasm_sec_rank_typed id mvp) : 0 ≤ id ∧ id ≤ 13 := by
  by_cases hout : id < 0 ∨ id > 13
  · have hneg : wasm_checked_wasm_sec_rank_typed id mvp = -1 := by
      unfold wasm_checked_wasm_sec_rank_typed
      simp only [show id ≠ 0 by omega, show id ≠ 1 by omega, show id ≠ 2 by omega, show id ≠ 3 by omega, show id ≠ 4 by omega,
                 show id ≠ 5 by omega, show id ≠ 6 by omega, show id ≠ 7 by omega, show id ≠ 8 by omega, show id ≠ 9 by omega,
                 show id ≠ 10 by omega, show id ≠ 11 by omega, show id ≠ 12 by omega, show id ≠ 13 by omega, ↓reduceDIte]
    omega
  · omega

private theorem copy_u8_span_props (k : Nat) :
    ∀ (out src : List Int) (wp sp : Int),
      0 ≤ wp → wp + (k : Int) ≤ aU8VecLenTyped out →
      0 ≤ sp → sp + (k : Int) ≤ aU8VecLenTyped src →
      let w := wasm_checked_copy_u8_span_typed out wp src sp (k : Int) (by omega)
      aU8VecLenTyped w = aU8VecLenTyped out ∧
      (∀ j, 0 ≤ j → (j < wp ∨ wp + (k : Int) ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
      (∀ t, 0 ≤ t → t < (k : Int) → aU8VecRefTyped w (wp + t) = aU8VecRefTyped src (sp + t)) := by
  induction k with
  | zero =>
    intro out src wp sp _ _ _ _; dsimp only; rw [wasm_checked_copy_u8_span_typed]
    simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    exact ⟨trivial, fun _ _ _ => trivial, fun t ht0 ht1 => by omega⟩
  | succ k ih =>
    intro out src wp sp hwp0 hwp1 hsp0 hsp1; dsimp only; rw [wasm_checked_copy_u8_span_typed]
    have hc : ((((decide (sp ≥ 0)) && (decide (sp < aU8VecLenTyped src))) && (decide (wp ≥ 0))) &&
               (decide (wp < aU8VecLenTyped out))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [show ¬ (((k + 1 : Nat) : Int) ≤ 0) by omega, hc, ↓reduceDIte, show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega]
    have hb := u8Ref_bounds src sp
    rw [wasm_put_eq out wp (aU8VecRefTyped src sp) hwp0 (by omega) hb.1 hb.2]
    have h := ih (aU8VecSetTyped out wp (aU8VecRefTyped src sp)) src (wp + 1) (sp + 1)
      (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)
    refine ⟨by rw [h.1, u8Len_set], fun j hj ho => ?_, fun t ht0 ht1 => ?_⟩
    · rw [h.2.1 j hj (by omega), u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)]
    · by_cases ht : t = 0
      · subst ht; simp only [Int.add_zero]
        rw [h.2.1 wp hwp0 (Or.inl (by omega)), u8Ref_set_same out wp _ hwp0 (by omega) hb.1 hb.2]
      · have h' := h.2.2 (t - 1) (by omega) (by omega)
        simp only [show wp + 1 + (t - 1) = wp + t by omega, show sp + 1 + (t - 1) = sp + t by omega] at h'
        exact h'

private theorem read_u32_leb_loop_shift_congr (k : Nat) :
    ∀ (b1 b2 : List Int) (p1 e1 p2 e2 step mult acc : Int) (_hs : step ≥ 0 ∧ step ≤ 4),
      (4 - step).toNat = k → 0 ≤ p1 → p1 ≤ e1 → e1 ≤ aU8VecLenTyped b1 →
      0 ≤ p2 → p2 ≤ e2 → e2 ≤ aU8VecLenTyped b2 → e1 - p1 = e2 - p2 →
      (∀ d, 0 ≤ d → d < e1 - p1 → aU8VecRefTyped b1 (p1 + d) = aU8VecRefTyped b2 (p2 + d)) →
      let r1 := wasm_checked_read_u32_leb_loop_typed b1 p1 e1 step mult acc _hs
      let r2 := wasm_checked_read_u32_leb_loop_typed b2 p2 e2 step mult acc _hs
      match r1 with
      | .wasm_checked_wasmlebres v q1 => r2 = .wasm_checked_wasmlebres v (if q1 < 0 then q1 else p2 + (q1 - p1)) := by
  induction k with
  | zero =>
    intro b1 b2 p1 e1 p2 e2 step mult acc hs hk hp1 hpe1 he1 hp2 hpe2 he2 hspan hagg
    dsimp only; rw [wasm_checked_read_u32_leb_loop_typed, wasm_checked_read_u32_leb_loop_typed]
    by_cases hlt : p1 < e1
    · have h1 := u8_oob3_false b1 p1 e1 hp1 hlt he1
      have h2 := u8_oob3_false b2 p2 e2 hp2 (by omega) he2
      have hbyte : aU8VecRefTyped b1 p1 = aU8VecRefTyped b2 p2 := by
        have := hagg 0 (by omega) (by omega); simpa using this
      simp only [h1, h2, Bool.false_eq_true, show step ≥ 4 by omega, hbyte, ↓reduceDIte]
      split; · simp
      · split; · simp
        · simp only [show ¬ (p1 + 1 < 0) by omega, ↓reduceIte, show p2 + (p1 + 1 - p1) = p2 + 1 by omega]
    · have h1 : (((decide (p1 < 0)) || (decide (p1 ≥ e1))) || (decide (p1 ≥ aU8VecLenTyped b1))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have h2 : (((decide (p2 < 0)) || (decide (p2 ≥ e2))) || (decide (p2 ≥ aU8VecLenTyped b2))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [h1, h2, ↓reduceDIte]; simp
  | succ k ih =>
    intro b1 b2 p1 e1 p2 e2 step mult acc hs hk hp1 hpe1 he1 hp2 hpe2 he2 hspan hagg
    dsimp only; rw [wasm_checked_read_u32_leb_loop_typed, wasm_checked_read_u32_leb_loop_typed]
    by_cases hlt : p1 < e1
    · have h1 := u8_oob3_false b1 p1 e1 hp1 hlt he1
      have h2 := u8_oob3_false b2 p2 e2 hp2 (by omega) he2
      have hbyte : aU8VecRefTyped b1 p1 = aU8VecRefTyped b2 p2 := by
        have := hagg 0 (by omega) (by omega); simpa using this
      simp only [h1, h2, Bool.false_eq_true, show ¬ (step ≥ 4) by omega, hbyte, ↓reduceDIte]
      by_cases hb128 : aU8VecRefTyped b2 p2 < 128
      · simp only [hb128, ↓reduceDIte, show ¬ (p1 + 1 < 0) by omega, ↓reduceIte, show p2 + (p1 + 1 - p1) = p2 + 1 by omega]
      · simp only [hb128, ↓reduceDIte]
        have hr := ih b1 b2 (p1 + 1) e1 (p2 + 1) e2 (step + 1) (mult * 128)
          (acc + (aU8VecRefTyped b2 p2 - 128) * mult) (by omega) (by omega) (by omega) (by omega) he1
          (by omega) (by omega) he2 (by omega)
          (fun d hd0 hd1 => by have := hagg (d + 1) (by omega) (by omega); simp only [show p1 + (d + 1) = p1 + 1 + d by omega, show p2 + (d + 1) = p2 + 1 + d by omega] at this; exact this)
        dsimp only at hr
        cases hres : wasm_checked_read_u32_leb_loop_typed b1 (p1 + 1) e1 (step + 1) (mult * 128)
            (acc + (aU8VecRefTyped b2 p2 - 128) * mult) (by omega) with
        | wasm_checked_wasmlebres v q1 =>
          rw [hres] at hr; dsimp only at hr; rw [hr]
          by_cases hq : q1 < 0 <;> simp only [hq, ↓reduceIte]
          congr 1; omega
    · have h1 : (((decide (p1 < 0)) || (decide (p1 ≥ e1))) || (decide (p1 ≥ aU8VecLenTyped b1))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have h2 : (((decide (p2 < 0)) || (decide (p2 ≥ e2))) || (decide (p2 ≥ aU8VecLenTyped b2))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [h1, h2, ↓reduceDIte]; simp

private theorem custom_name_valid_shift_congr (b1 b2 : List Int) (p1 p2 plen : Int)
    (hp1 : 0 ≤ p1) (he1 : p1 + plen ≤ aU8VecLenTyped b1)
    (hp2 : 0 ≤ p2) (he2 : p2 + plen ≤ aU8VecLenTyped b2) (hpl : 0 ≤ plen)
    (hagg : ∀ d, 0 ≤ d → d < plen → aU8VecRefTyped b1 (p1 + d) = aU8VecRefTyped b2 (p2 + d)) :
    wasm_checked_wasm_custom_name_valid_p_typed b1 p1 (p1 + plen) =
      wasm_checked_wasm_custom_name_valid_p_typed b2 p2 (p2 + plen) := by
  have hiff1 := custom_name_valid_iff b1 p1 (p1 + plen)
  have hiff2 := custom_name_valid_iff b2 p2 (p2 + plen)
  have heq : wasm_checked_wasm_custom_name_valid_p_typed b1 p1 (p1 + plen) = true ↔
      wasm_checked_wasm_custom_name_valid_p_typed b2 p2 (p2 + plen) = true := by
    rw [hiff1, hiff2]
    have hshift : ∀ nlen q1,
        wasm_checked_read_u32_leb_typed b1 p1 (p1 + plen) = WasmCheckedWasmlebres.wasm_checked_wasmlebres nlen q1 →
        p1 < q1 → q1 ≤ p1 + plen →
        wasm_checked_read_u32_leb_typed b2 p2 (p2 + plen) = WasmCheckedWasmlebres.wasm_checked_wasmlebres nlen (p2 + (q1 - p1)) := by
      intro nlen q1 hleb hq1 hq2
      unfold wasm_checked_read_u32_leb_typed at hleb ⊢
      have h1 := u8_oob4_false b1 p1 (p1 + plen) hp1 (by omega) he1
      have h2 := u8_oob4_false b2 p2 (p2 + plen) hp2 (by omega) he2
      simp only [h1, h2, Bool.false_eq_true, ↓reduceDIte] at hleb ⊢
      have hr := read_u32_leb_loop_shift_congr 4 b1 b2 p1 (p1 + plen) p2 (p2 + plen) 0 1 0
        (by omega) (by decide) hp1 (by omega) he1 hp2 (by omega) he2 (by omega) (fun d hd0 hd1 => hagg d hd0 (by omega))
      dsimp only at hr; rw [hleb] at hr; dsimp only at hr
      simp only [show ¬ (q1 < 0) by omega, ↓reduceIte] at hr; exact hr
    have hshift_rev : ∀ nlen q2,
        wasm_checked_read_u32_leb_typed b2 p2 (p2 + plen) = WasmCheckedWasmlebres.wasm_checked_wasmlebres nlen q2 →
        p2 < q2 → q2 ≤ p2 + plen →
        wasm_checked_read_u32_leb_typed b1 p1 (p1 + plen) = WasmCheckedWasmlebres.wasm_checked_wasmlebres nlen (p1 + (q2 - p2)) := by
      intro nlen q2 hleb hq1 hq2
      unfold wasm_checked_read_u32_leb_typed at hleb ⊢
      have h1 := u8_oob4_false b1 p1 (p1 + plen) hp1 (by omega) he1
      have h2 := u8_oob4_false b2 p2 (p2 + plen) hp2 (by omega) he2
      simp only [h1, h2, Bool.false_eq_true, ↓reduceDIte] at hleb ⊢
      have hr := read_u32_leb_loop_shift_congr 4 b2 b1 p2 (p2 + plen) p1 (p1 + plen) 0 1 0
        (by omega) (by decide) hp2 (by omega) he2 hp1 (by omega) he1 (by omega) (fun d hd0 hd1 => (hagg d hd0 (by omega)).symm)
      dsimp only at hr; rw [hleb] at hr; dsimp only at hr
      simp only [show ¬ (q2 < 0) by omega, ↓reduceIte] at hr; exact hr
    constructor
    · intro ⟨_, _, _, _, nlen, q1, hleb, h1, h2, h3, h4, hu⟩
      have hu2 : ValidUtf8Span b2 (p2 + (q1 - p1) + nlen) (p2 + (q1 - p1)) := by
        have hsh := valid_utf8_span_shift_congr b1 b2 q1 (p2 + (q1 - p1)) nlen
          (by omega) (by omega) (by omega) (by omega) h3
          (fun d hd0 hd1 => by
            have := hagg ((q1 - p1) + d) (by omega) (by omega)
            simp only [show p1 + (q1 - p1 + d) = q1 + d by omega,
                       show p2 + (q1 - p1 + d) = p2 + (q1 - p1) + d by omega] at this; exact this)
          nlen.toNat q1 (by omega) (by omega) (by omega) hu
        simpa [Int.sub_self, Int.add_zero] using hsh
      exact ⟨hp2, by omega, by omega, he2, nlen, p2 + (q1 - p1), hshift nlen q1 hleb h1 h2, by omega, by omega, h3, by omega, hu2⟩
    · intro ⟨_, _, _, _, nlen, q2, hleb, h1, h2, h3, h4, hu⟩
      have hu1 : ValidUtf8Span b1 (p1 + (q2 - p2) + nlen) (p1 + (q2 - p2)) := by
        have hsh := valid_utf8_span_shift_congr b2 b1 q2 (p1 + (q2 - p2)) nlen
          (by omega) (by omega) (by omega) (by omega) h3
          (fun d hd0 hd1 => by
            have := (hagg ((q2 - p2) + d) (by omega) (by omega)).symm
            simp only [show p1 + (q2 - p2 + d) = p1 + (q2 - p2) + d by omega,
                       show p2 + (q2 - p2 + d) = q2 + d by omega] at this; exact this)
          nlen.toNat q2 (by omega) (by omega) (by omega) hu
        simpa [Int.sub_self, Int.add_zero] using hsh
      exact ⟨hp1, by omega, by omega, he1, nlen, p1 + (q2 - p2), hshift_rev nlen q2 hleb h1 h2, by omega, by omega, h3, by omega, hu1⟩
  cases h1 : wasm_checked_wasm_custom_name_valid_p_typed b1 p1 (p1 + plen) <;>
    cases h2 : wasm_checked_wasm_custom_name_valid_p_typed b2 p2 (p2 + plen) <;> simp_all

private theorem read_u32_leb_prefix_congr (k : Nat) :
    ∀ (b1 b2 : List Int) (pos e1 e2 step mult acc val q : Int) (_hs : step ≥ 0 ∧ step ≤ 4),
      (4 - step).toNat = k → 0 ≤ pos → pos ≤ e1 → e1 ≤ aU8VecLenTyped b1 →
      pos ≤ e2 → e2 ≤ aU8VecLenTyped b2 → q ≤ e2 → pos < q →
      (∀ j, pos ≤ j → j < q → aU8VecRefTyped b1 j = aU8VecRefTyped b2 j) →
      wasm_checked_read_u32_leb_loop_typed b1 pos e1 step mult acc _hs = WasmCheckedWasmlebres.wasm_checked_wasmlebres val q →
      wasm_checked_read_u32_leb_loop_typed b2 pos e2 step mult acc _hs = WasmCheckedWasmlebres.wasm_checked_wasmlebres val q := by
  induction k with
  | zero =>
    intro b1 b2 pos e1 e2 step mult acc val q hs hk hp0 hpe1 he1 hpe2 he2 hqe2 hpq hagg hres
    rw [wasm_checked_read_u32_leb_loop_typed] at hres ⊢
    by_cases h1 : (((decide (pos < 0)) || (decide (pos ≥ e1))) || (decide (pos ≥ aU8VecLenTyped b1))) = true
    · simp only [h1, ↓reduceDIte] at hres; cases hres; omega
    · have h2 := u8_oob3_false b2 pos e2 hp0 (by omega) he2
      have hb : aU8VecRefTyped b1 pos = aU8VecRefTyped b2 pos := hagg pos (by omega) hpq
      simp only [h1, h2, Bool.false_eq_true, show step ≥ 4 by omega, hb, ↓reduceDIte] at hres ⊢; exact hres
  | succ k ih =>
    intro b1 b2 pos e1 e2 step mult acc val q hs hk hp0 hpe1 he1 hpe2 he2 hqe2 hpq hagg hres
    rw [wasm_checked_read_u32_leb_loop_typed] at hres ⊢
    by_cases h1 : (((decide (pos < 0)) || (decide (pos ≥ e1))) || (decide (pos ≥ aU8VecLenTyped b1))) = true
    · simp only [h1, ↓reduceDIte] at hres; cases hres; omega
    · have hpe1' : pos < e1 := by simp only [Bool.or_eq_true, decide_eq_true_eq] at h1; omega
      have h2 := u8_oob3_false b2 pos e2 hp0 (by omega) he2
      have hb : aU8VecRefTyped b1 pos = aU8VecRefTyped b2 pos := hagg pos (by omega) hpq
      simp only [h1, h2, Bool.false_eq_true, show ¬ (step ≥ 4) by omega, hb, ↓reduceDIte] at hres ⊢
      by_cases hb128 : aU8VecRefTyped b2 pos < 128
      · simp only [hb128, ↓reduceDIte] at hres ⊢; exact hres
      · simp only [hb128, ↓reduceDIte] at hres ⊢
        have hstep_pos : ∀ (m : Nat) (p s mu ac : Int) (_hs' : s ≥ 0 ∧ s ≤ 4), (4 - s).toNat = m →
            0 ≤ p → wasm_checked_read_u32_leb_loop_typed b1 p e1 s mu ac _hs' = WasmCheckedWasmlebres.wasm_checked_wasmlebres val q →
            q ≥ 0 → p < q := by
          intro m; induction m with
          | zero =>
            intro p s mu ac hs' hm hp' hr hq0; rw [wasm_checked_read_u32_leb_loop_typed] at hr
            split at hr; · cases hr; omega
            · simp only [show s ≥ 4 by omega, ↓reduceDIte] at hr
              split at hr; · cases hr; omega
              · split at hr; · cases hr; omega
                · cases hr; omega
          | succ m ihm =>
            intro p s mu ac hs' hm hp' hr hq0; rw [wasm_checked_read_u32_leb_loop_typed] at hr
            split at hr; · cases hr; omega
            · simp only [show ¬ (s ≥ 4) by omega, ↓reduceDIte] at hr
              split at hr; · cases hr; omega
              · have := ihm (p + 1) (s + 1) (mu * 128) (ac + (aU8VecRefTyped b1 p - 128) * mu) (by omega) (by omega) (by omega) hr hq0; omega
        have hqgt : pos + 1 < q :=
          hstep_pos k (pos + 1) (step + 1) (mult * 128) (acc + (aU8VecRefTyped b2 pos - 128) * mult)
            (by omega) (by omega) (by omega) hres (by omega)
        exact ih b1 b2 (pos + 1) e1 e2 (step + 1) (mult * 128) (acc + (aU8VecRefTyped b2 pos - 128) * mult) val q
          (by omega) (by omega) (by omega) (by omega) he1 (by omega) he2 hqe2 hqgt
          (fun j hj1 hj2 => hagg j (by omega) hj2) hres

private theorem write_wasm_section_props (out src : List Int) (wp id sp plen : Int) (mvp : Bool)
    (hrk : 0 ≤ wasm_checked_wasm_sec_rank_typed id mvp) (hpl0 : 0 ≤ plen) (hpl1 : plen ≤ 67108864)
    (hwp0 : 0 ≤ wp) (hsp0 : 0 ≤ sp) (hsp1 : sp + plen ≤ aU8VecLenTyped src)
    (hcust : id = 0 → wasm_checked_wasm_custom_name_valid_p_typed src sp (sp + plen) = true)
    (hfit : wp + wasm_checked_sec_frame_bytes_typed plen ≤ aU8VecLenTyped out) :
    let lsz := wasm_checked_leb_u32_size_typed plen
    let wsz := wasm_checked_sec_frame_bytes_typed plen
    let w := wasm_checked_write_wasm_section_typed out wp id src sp plen mvp
    aU8VecLenTyped w = aU8VecLenTyped out ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + wsz ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
    aU8VecRefTyped w wp = id ∧
    (∀ endv, wp + 1 + lsz ≤ endv → endv ≤ aU8VecLenTyped out →
      wasm_checked_read_u32_leb_typed w (wp + 1) endv = WasmCheckedWasmlebres.wasm_checked_wasmlebres plen (wp + 1 + lsz)) ∧
    (∀ t, 0 ≤ t → t < plen → aU8VecRefTyped w (wp + 1 + lsz + t) = aU8VecRefTyped src (sp + t)) ∧
    (id = 0 → wasm_checked_wasm_custom_name_valid_p_typed w (wp + 1 + lsz) (wp + wsz) = true) := by
  dsimp only
  have hid := sec_rank_nonneg_bounds id mvp hrk
  have hlsz := leb_u32_size_1_5 hpl0 (by omega)
  have hwsz : wasm_checked_sec_frame_bytes_typed plen = 1 + wasm_checked_leb_u32_size_typed plen + plen := rfl
  let lsz := wasm_checked_leb_u32_size_typed plen
  let o1 := aU8VecSetTyped out wp id
  let o2 := wasm_checked_write_u32_leb_typed o1 (wp + 1) plen
  have hw : wasm_checked_write_wasm_section_typed out wp id src sp plen mvp =
      wasm_checked_copy_u8_span_typed o2 (wp + 1 + lsz) src sp (plen.toNat : Int) (by omega) := by
    unfold wasm_checked_write_wasm_section_typed
    have hc1 : (if _h : wasm_checked_wasm_sec_rank_typed id mvp < 0 then true
                else if _h : plen < 0 then true else if _h : plen > 67108864 then true
                else if _h : wp < 0 then true else if _h : sp < 0 then true
                else if _h : sp > aU8VecLenTyped src then true
                else if _h : plen > aU8VecLenTyped src - sp then true
                else if _h : id = 0 then !wasm_checked_wasm_custom_name_valid_p_typed src sp (sp + plen) else false) = false := by
      simp only [show ¬ (wasm_checked_wasm_sec_rank_typed id mvp < 0) by omega,
                 show ¬ (plen < 0) by omega, show ¬ (plen > 67108864) by omega,
                 show ¬ (wp < 0) by omega, show ¬ (sp < 0) by omega,
                 show ¬ (sp > aU8VecLenTyped src) by omega, show ¬ (plen > aU8VecLenTyped src - sp) by omega, ↓reduceDIte]
      by_cases hi0 : id = 0
      · simp only [hi0, ↓reduceDIte, hcust hi0, Bool.not_true]
      · simp only [hi0, ↓reduceDIte]
    simp only [hc1, Bool.false_eq_true, show ¬ (1 + wasm_checked_leb_u32_size_typed plen + plen > aU8VecLenTyped out - wp) by omega, ↓reduceDIte]
    rw [wasm_put_eq out wp id hwp0 (by omega) hid.1 (by omega)]
    simp only [o1, o2, lsz, show (plen.toNat : Int) = plen by omega]
  have ho2 := wasm_leb_u32_roundtrip o1 (wp + 1) (wp + 1 + lsz) plen hpl0 (by omega) (by omega) (by omega) (by simp only [o1, u8Len_set]; omega)
  have hcopy := copy_u8_span_props plen.toNat o2 src (wp + 1 + lsz) sp (by omega) (by rw [ho2.1]; simp only [o1, u8Len_set]; omega) hsp0 (by omega)
  rw [hw]; dsimp only at hcopy
  have hlen : aU8VecLenTyped (wasm_checked_copy_u8_span_typed o2 (wp + 1 + lsz) src sp (plen.toNat : Int) (by omega)) = aU8VecLenTyped out := by
    rw [hcopy.1, ho2.1]; exact u8Len_set out wp id
  have hout : ∀ j, 0 ≤ j → (j < wp ∨ wp + (1 + lsz + plen) ≤ j) →
      aU8VecRefTyped (wasm_checked_copy_u8_span_typed o2 (wp + 1 + lsz) src sp (plen.toNat : Int) (by omega)) j = aU8VecRefTyped out j := by
    intro j hj ho
    rw [hcopy.2.1 j hj (by omega), ho2.2.1 j hj (by omega), u8Ref_set_ne out wp j id hwp0 hj (by omega)]
  have hid_at : aU8VecRefTyped (wasm_checked_copy_u8_span_typed o2 (wp + 1 + lsz) src sp (plen.toNat : Int) (by omega)) wp = id := by
    rw [hcopy.2.1 wp hwp0 (Or.inl (by omega)), ho2.2.1 wp hwp0 (Or.inl (by omega)),
        u8Ref_set_same out wp id hwp0 (by omega) hid.1 (by omega)]
  have hleb_at : ∀ endv, wp + 1 + lsz ≤ endv → endv ≤ aU8VecLenTyped out →
      wasm_checked_read_u32_leb_typed (wasm_checked_copy_u8_span_typed o2 (wp + 1 + lsz) src sp (plen.toNat : Int) (by omega)) (wp + 1) endv =
        WasmCheckedWasmlebres.wasm_checked_wasmlebres plen (wp + 1 + lsz) := by
    intro endv he1 he2
    unfold wasm_checked_read_u32_leb_typed
    simp only [u8_oob4_false _ (wp + 1) endv (by omega) (by omega) (by rw [hlen]; exact he2), Bool.false_eq_true, ↓reduceDIte]
    have hr := ho2.2.2; unfold wasm_checked_read_u32_leb_typed at hr
    have ho2_oob : ((((decide (wp + 1 < 0)) || (decide (wp + 1 + wasm_checked_leb_u32_size_typed plen < 0))) ||
                     (decide (wp + 1 + wasm_checked_leb_u32_size_typed plen > aU8VecLenTyped o2))) ||
                    (decide (wp + 1 ≥ wp + 1 + wasm_checked_leb_u32_size_typed plen))) = false :=
      u8_oob4_false o2 (wp + 1) (wp + 1 + lsz) (by omega) (by omega) (by rw [ho2.1]; simp only [o1, u8Len_set]; omega)
    dsimp only [o2, o1, lsz] at ho2_oob hr
    simp only [ho2_oob, Bool.false_eq_true, ↓reduceDIte] at hr
    exact read_u32_leb_prefix_congr 4 o2 _ (wp + 1) (wp + 1 + lsz) endv 0 1 0 plen (wp + 1 + lsz)
      (by omega) (by decide) (by omega) (by omega) (by rw [ho2.1]; simp only [o1, u8Len_set]; omega)
      (by omega) (by rw [hlen]; exact he2) he1 (by omega)
      (fun j hj1 hj2 => (hcopy.2.1 j (by omega) (Or.inl (by omega))).symm) hr
  have hpay_at : ∀ t, 0 ≤ t → t < plen →
      aU8VecRefTyped (wasm_checked_copy_u8_span_typed o2 (wp + 1 + lsz) src sp (plen.toNat : Int) (by omega)) (wp + 1 + lsz + t) =
        aU8VecRefTyped src (sp + t) :=
    fun t ht0 ht1 => hcopy.2.2 t ht0 (by omega)
  refine ⟨hlen, hout, hid_at, hleb_at, hpay_at, fun hi0 => ?_⟩
  rw [show wp + wasm_checked_sec_frame_bytes_typed plen = (wp + 1 + lsz) + plen by rw [hwsz]; omega]
  rw [custom_name_valid_shift_congr _ src (wp + 1 + lsz) sp plen (by omega) (by rw [hlen]; omega) hsp0 hsp1 hpl0 hpay_at]
  exact hcust hi0

/-- Exact wire byte offset of section `i` (0-indexed) in a planned Wasm32 module starting after the 8-byte header. -/
def planSecOffset (plan : List Int) : Nat → Int
  | 0 => 8
  | i + 1 => planSecOffset plan i + wasm_checked_sec_frame_bytes_typed (aI32VecRefTyped plan ((i : Int) * 3 + 2))

private theorem sec_plan_size_loop_ge (k : Nat) :
    ∀ (payloads plan : List Int) (idx n_secs prev_rank acc total : Int) (mvp : Bool) (_h : idx ≥ 0 ∧ idx ≤ n_secs),
      (n_secs - idx).toNat = k → 0 ≤ acc →
      wasm_checked_sec_plan_size_loop_typed payloads plan idx n_secs prev_rank acc mvp _h = total →
      0 ≤ total → acc ≤ total ∧ total ≤ 67108864 ∧ total - acc ≥ n_secs - idx := by
  induction k with
  | zero =>
    intro payloads plan idx n_secs prev_rank acc total mvp h hk hacc0 heq htot0
    rw [wasm_checked_sec_plan_size_loop_typed] at heq
    by_cases hgt : acc > 67108864; · simp only [hgt, ↓reduceDIte] at heq; omega
    · simp only [hgt, show idx ≥ n_secs by omega, ↓reduceDIte] at heq; omega
  | succ k ih =>
    intro payloads plan idx n_secs prev_rank acc total mvp h hk hacc0 heq htot0
    rw [wasm_checked_sec_plan_size_loop_typed] at heq
    by_cases hgt : acc > 67108864; · simp only [hgt, ↓reduceDIte] at heq; omega
    · simp only [hgt, show ¬ (idx ≥ n_secs) by omega, ↓reduceDIte] at heq
      by_cases hplan : ((((((decide (idx * 3 ≥ 0)) && (decide (idx * 3 < aI32VecLenTyped plan))) &&
                           (decide (idx * 3 + 1 ≥ 0))) && (decide (idx * 3 + 1 < aI32VecLenTyped plan))) &&
                          (decide (idx * 3 + 2 ≥ 0))) && (decide (idx * 3 + 2 < aI32VecLenTyped plan))) = true
      · simp only [hplan, ↓reduceDIte] at heq
        let id := aI32VecRefTyped plan (idx * 3)
        let sp := aI32VecRefTyped plan (idx * 3 + 1)
        let plen := aI32VecRefTyped plan (idx * 3 + 2)
        let nrk := wasm_checked_sec_entry_next_rank_typed payloads id sp plen prev_rank mvp
        by_cases hnrk : nrk < 0
        · simp only [id, sp, plen, nrk, hnrk, ↓reduceDIte] at heq; omega
        · simp only [id, sp, plen, nrk, hnrk, ↓reduceDIte] at heq
          have hpl : 0 ≤ plen ∧ plen ≤ 67108864 := by
            dsimp only [nrk] at hnrk; unfold wasm_checked_sec_entry_next_rank_typed at hnrk; dsimp only at hnrk
            by_cases hb : (((((((decide (wasm_checked_wasm_sec_rank_typed id mvp < 0)) ||
                                ((decide (wasm_checked_wasm_sec_rank_typed id mvp > 0)) &&
                                 (decide (wasm_checked_wasm_sec_rank_typed id mvp ≤ prev_rank)))) ||
                               (decide (plen < 0))) || (decide (plen > 67108864))) ||
                              (decide (sp < 0))) || (decide (sp > aU8VecLenTyped payloads))) ||
                             (decide (plen > aU8VecLenTyped payloads - sp))) = true
            · simp only [hb, ↓reduceDIte] at hnrk; omega
            · simp only [Bool.or_eq_true, decide_eq_true_eq] at hb; omega
          have hlsz := leb_u32_size_1_5 hpl.1 (by omega)
          have hfb : wasm_checked_sec_frame_bytes_typed plen ≥ 2 := by unfold wasm_checked_sec_frame_bytes_typed; omega
          have hr := ih payloads plan (idx + 1) n_secs nrk (acc + wasm_checked_sec_frame_bytes_typed plen) total mvp
            (by omega) (by omega) (by omega) heq htot0
          omega
      · have hplanf := Bool.eq_false_iff.mpr hplan
        simp only [hplanf, Bool.false_eq_true, ↓reduceDIte] at heq; omega

private theorem emit_secs_loop_valid (k : Nat) :
    ∀ (out payloads plan : List Int) (wp idx n_secs prev_rank total : Int) (mvp : Bool) (h : idx ≥ 0 ∧ idx ≤ n_secs),
      (n_secs - idx).toNat = k → 0 ≤ wp → wp ≤ total → total ≤ 67108864 → aU8VecLenTyped out = total →
      wp = planSecOffset plan idx.toNat →
      wasm_checked_sec_plan_size_loop_typed payloads plan idx n_secs prev_rank wp mvp h = total →
      let w := wasm_checked_emit_secs_loop_typed out wp payloads plan idx n_secs mvp h
      aU8VecLenTyped w = total ∧
      (∀ j, 0 ≤ j → j < wp → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
      (∀ i : Nat, idx ≤ (i : Int) → (i : Int) < n_secs →
        let off := planSecOffset plan i
        let id := aI32VecRefTyped plan ((i : Int) * 3)
        let sp := aI32VecRefTyped plan ((i : Int) * 3 + 1)
        let plen := aI32VecRefTyped plan ((i : Int) * 3 + 2)
        let lsz := wasm_checked_leb_u32_size_typed plen
        aU8VecRefTyped w off = id ∧
        wasm_checked_read_u32_leb_typed w (off + 1) total = WasmCheckedWasmlebres.wasm_checked_wasmlebres plen (off + 1 + lsz) ∧
        (∀ t, 0 ≤ t → t < plen → aU8VecRefTyped w (off + 1 + lsz + t) = aU8VecRefTyped payloads (sp + t))) ∧
      (∀ (rem : Int) (_hrem : n_secs - idx ≤ rem),
        wasm_checked_wasm_validate_secs_loop_typed w wp total prev_rank mvp rem (by omega) = total) := by
  induction k with
  | zero =>
    intro out payloads plan wp idx n_secs prev_rank total mvp h hk hwp0 hwpt htot64 hlen hpoff hsize
    dsimp only; rw [wasm_checked_sec_plan_size_loop_typed] at hsize
    simp only [show ¬ (wp > 67108864) by omega, show idx ≥ n_secs by omega, ↓reduceDIte] at hsize
    rw [wasm_checked_emit_secs_loop_typed]
    simp only [show idx ≥ n_secs by omega, ↓reduceDIte]
    refine ⟨hlen, fun _ _ _ => trivial, fun i hi1 hi2 => by omega, fun rem hrem => ?_⟩
    rw [wasm_checked_wasm_validate_secs_loop_typed, hsize]
    simp only [show total ≥ total by omega, ↓reduceDIte]
  | succ k ih =>
    intro out payloads plan wp idx n_secs prev_rank total mvp h hk hwp0 hwpt htot64 hlen hpoff hsize
    dsimp only; rw [wasm_checked_sec_plan_size_loop_typed] at hsize
    simp only [show ¬ (wp > 67108864) by omega, show ¬ (idx ≥ n_secs) by omega, ↓reduceDIte] at hsize
    by_cases hplan : ((((((decide (idx * 3 ≥ 0)) && (decide (idx * 3 < aI32VecLenTyped plan))) &&
                         (decide (idx * 3 + 1 ≥ 0))) && (decide (idx * 3 + 1 < aI32VecLenTyped plan))) &&
                        (decide (idx * 3 + 2 ≥ 0))) && (decide (idx * 3 + 2 < aI32VecLenTyped plan))) = true
    · simp only [hplan, ↓reduceDIte] at hsize
      let id := aI32VecRefTyped plan (idx * 3)
      let sp := aI32VecRefTyped plan (idx * 3 + 1)
      let plen := aI32VecRefTyped plan (idx * 3 + 2)
      let nrk := wasm_checked_sec_entry_next_rank_typed payloads id sp plen prev_rank mvp
      by_cases hnrk : nrk < 0
      · dsimp only [id, sp, plen, nrk] at hnrk; simp only [hnrk, ↓reduceDIte] at hsize; omega
      · dsimp only [id, sp, plen, nrk] at hnrk; simp only [hnrk, ↓reduceDIte] at hsize
        have hent : 0 ≤ wasm_checked_wasm_sec_rank_typed id mvp ∧
            (wasm_checked_wasm_sec_rank_typed id mvp = 0 ∨ prev_rank < wasm_checked_wasm_sec_rank_typed id mvp) ∧
            0 ≤ plen ∧ plen ≤ 67108864 ∧ 0 ≤ sp ∧ sp + plen ≤ aU8VecLenTyped payloads ∧
            (id = 0 → wasm_checked_wasm_custom_name_valid_p_typed payloads sp (sp + plen) = true) ∧
            nrk = (if wasm_checked_wasm_sec_rank_typed id mvp > 0 then wasm_checked_wasm_sec_rank_typed id mvp else prev_rank) := by
          unfold wasm_checked_sec_entry_next_rank_typed at hnrk; dsimp only at hnrk
          by_cases hb1 : (((((((decide (wasm_checked_wasm_sec_rank_typed id mvp < 0)) ||
                               ((decide (wasm_checked_wasm_sec_rank_typed id mvp > 0)) &&
                                (decide (wasm_checked_wasm_sec_rank_typed id mvp ≤ prev_rank)))) ||
                              (decide (plen < 0))) || (decide (plen > 67108864))) ||
                             (decide (sp < 0))) || (decide (sp > aU8VecLenTyped payloads))) ||
                            (decide (plen > aU8VecLenTyped payloads - sp))) = true
          · dsimp only [id, sp, plen] at hb1; simp only [hb1, ↓reduceDIte] at hnrk; omega
          · have hb1f := Bool.eq_false_iff.mpr hb1
            have hb1f' := hb1f; dsimp only [id, sp, plen] at hb1f'
            simp only [hb1f', Bool.false_eq_true, ↓reduceDIte] at hnrk
            have h1 : 0 ≤ wasm_checked_wasm_sec_rank_typed id mvp ∧
                (wasm_checked_wasm_sec_rank_typed id mvp = 0 ∨ prev_rank < wasm_checked_wasm_sec_rank_typed id mvp) ∧
                0 ≤ plen ∧ plen ≤ 67108864 ∧ 0 ≤ sp ∧ sp + plen ≤ aU8VecLenTyped payloads := by
              simp only [Bool.or_eq_false_iff, Bool.and_eq_false_iff, decide_eq_false_iff_not] at hb1f; omega
            by_cases hb2 : (if _h : id = 0 then !wasm_checked_wasm_custom_name_valid_p_typed payloads sp (sp + plen) else false) = true
            · dsimp only [id, sp, plen] at hb2; simp only [hb2, ↓reduceDIte] at hnrk; omega
            · have hb2f := Bool.eq_false_iff.mpr hb2
              have hcn : id = 0 → wasm_checked_wasm_custom_name_valid_p_typed payloads sp (sp + plen) = true := by
                intro hi0; simp only [hi0, ↓reduceDIte, Bool.not_eq_false'] at hb2f; exact hb2f
              have hnrk_eq : nrk = (if wasm_checked_wasm_sec_rank_typed id mvp > 0 then wasm_checked_wasm_sec_rank_typed id mvp else prev_rank) := by
                dsimp only [nrk]; unfold wasm_checked_sec_entry_next_rank_typed; dsimp only
                simp only [hb1f, hb2f, Bool.false_eq_true, ↓reduceDIte, dite_eq_ite]
              exact ⟨h1.1, h1.2.1, h1.2.2.1, h1.2.2.2.1, h1.2.2.2.2.1, h1.2.2.2.2.2, hcn, hnrk_eq⟩
        have hlsz := leb_u32_size_1_5 hent.2.2.1 (by omega)
        let wsz := wasm_checked_sec_frame_bytes_typed plen
        have hwsz_def : wsz = 1 + wasm_checked_leb_u32_size_typed plen + plen := rfl
        have hge := sec_plan_size_loop_ge k payloads plan (idx + 1) n_secs nrk (wp + wsz) total mvp (by omega) (by omega) (by omega) hsize (by omega)
        let out1 := wasm_checked_write_wasm_section_typed out wp id payloads sp plen mvp
        have hsec := write_wasm_section_props out payloads wp id sp plen mvp hent.1 hent.2.2.1 hent.2.2.2.1 hwp0
          hent.2.2.2.2.1 hent.2.2.2.2.2.1 hent.2.2.2.2.2.2.1 (by rw [hlen]; exact hge.1)
        dsimp only at hsec
        have hpoff' : wp + wsz = planSecOffset plan (idx + 1).toNat := by
          rw [show (idx + 1).toNat = idx.toNat + 1 by omega, planSecOffset, ← hpoff, show (idx.toNat : Int) = idx by omega]
        have hrest := ih out1 payloads plan (wp + wsz) (idx + 1) n_secs nrk total mvp (by omega) (by omega)
          (by omega) hge.1 htot64 (by rw [hsec.1, hlen]) hpoff' hsize
        dsimp only at hrest
        have hemit : wasm_checked_emit_secs_loop_typed out wp payloads plan idx n_secs mvp h =
            wasm_checked_emit_secs_loop_typed out1 (wp + wsz) payloads plan (idx + 1) n_secs mvp (by omega) := by
          rw [wasm_checked_emit_secs_loop_typed]
          simp only [show ¬ (idx ≥ n_secs) by omega, hplan,
                     show ((decide (plen < 0)) || (decide (plen > 67108864))) = false by
                       simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                     Bool.false_eq_true, ↓reduceDIte, id, sp, plen, out1, wsz]
        rw [hemit]
        have hw_id : aU8VecRefTyped (wasm_checked_emit_secs_loop_typed out1 (wp + wsz) payloads plan (idx + 1) n_secs mvp (by omega)) wp = id := by
          rw [hrest.2.1 wp hwp0 (by omega)]; exact hsec.2.2.1
        have hw_leb : wasm_checked_read_u32_leb_typed (wasm_checked_emit_secs_loop_typed out1 (wp + wsz) payloads plan (idx + 1) n_secs mvp (by omega)) (wp + 1) total =
            WasmCheckedWasmlebres.wasm_checked_wasmlebres plen (wp + 1 + wasm_checked_leb_u32_size_typed plen) := by
          have hr1 := hsec.2.2.2.1 total (by omega) (by rw [hlen]; omega)
          unfold wasm_checked_read_u32_leb_typed at hr1 ⊢
          have ho1 := u8_oob4_false out1 (wp + 1) total (by omega) (by omega) (by rw [hsec.1, hlen]; omega)
          have ho2 := u8_oob4_false (wasm_checked_emit_secs_loop_typed out1 (wp + wsz) payloads plan (idx + 1) n_secs mvp (by omega)) (wp + 1) total (by omega) (by omega) (by rw [hrest.1]; omega)
          dsimp only [out1] at ho1 hr1
          simp only [ho1, Bool.false_eq_true, ↓reduceDIte] at hr1
          simp only [ho2, Bool.false_eq_true, ↓reduceDIte]
          exact read_u32_leb_prefix_congr 4 out1 _ (wp + 1) total total 0 1 0 plen (wp + 1 + wasm_checked_leb_u32_size_typed plen)
            (by omega) (by decide) (by omega) (by omega) (by rw [hsec.1, hlen]; omega)
            (by omega) (by rw [hrest.1]; omega) (by omega) (by omega)
            (fun j hj1 hj2 => (hrest.2.1 j (by omega) (by omega)).symm) hr1
        have hw_pay : ∀ t, 0 ≤ t → t < plen →
            aU8VecRefTyped (wasm_checked_emit_secs_loop_typed out1 (wp + wsz) payloads plan (idx + 1) n_secs mvp (by omega))
              (wp + 1 + wasm_checked_leb_u32_size_typed plen + t) = aU8VecRefTyped payloads (sp + t) := by
          intro t ht0 ht1
          rw [hrest.2.1 _ (by omega) (by omega)]; exact hsec.2.2.2.2.1 t ht0 ht1
        refine ⟨hrest.1, fun j hj1 hj2 => by rw [hrest.2.1 j hj1 (by omega), hsec.2.1 j hj1 (Or.inl hj2)],
                fun i hi1 hi2 => ?_, fun rem hrem => ?_⟩
        · by_cases heqi : (i : Int) = idx
          · have hi_nat : i = idx.toNat := by omega
            subst hi_nat; rw [← hpoff, show (idx.toNat : Int) = idx by omega]
            exact ⟨hw_id, hw_leb, hw_pay⟩
          · exact hrest.2.2.1 i (by omega) hi2
        · rw [wasm_checked_wasm_validate_secs_loop_typed]
          have hnb : ((decide (wp < 0)) || (decide (wp ≥ aU8VecLenTyped (wasm_checked_emit_secs_loop_typed out1 (wp + wsz) payloads plan (idx + 1) n_secs mvp (by omega))))) = false := by
            rw [hrest.1]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
          have hord : ((decide (wasm_checked_wasm_sec_rank_typed id mvp > 0)) && (decide (wasm_checked_wasm_sec_rank_typed id mvp ≤ prev_rank))) = false := by
            simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
          have hnp : wasm_checked_wasm_sec_next_pos_typed (wasm_checked_emit_secs_loop_typed out1 (wp + wsz) payloads plan (idx + 1) n_secs mvp (by omega)) id (wp + 1) total = wp + wsz := by
            unfold wasm_checked_wasm_sec_next_pos_typed; rw [hw_leb]; dsimp only; simp only [Int.add_zero]
            have hb1 : ((((decide (wp + 1 + wasm_checked_leb_u32_size_typed plen ≤ wp + 1)) ||
                          (decide (wp + 1 + wasm_checked_leb_u32_size_typed plen > total))) ||
                         (decide (plen < 0))) ||
                        (decide (plen > total - (wp + 1 + wasm_checked_leb_u32_size_typed plen)))) = false := by
              simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
            simp only [hb1, Bool.false_eq_true, ↓reduceDIte]
            have hcn_eq : (if _h : id = 0 then !wasm_checked_wasm_custom_name_valid_p_typed
                (wasm_checked_emit_secs_loop_typed out1 (wp + wsz) payloads plan (idx + 1) n_secs mvp (by omega))
                (wp + 1 + wasm_checked_leb_u32_size_typed plen) (wp + 1 + wasm_checked_leb_u32_size_typed plen + plen) else false) = false := by
              by_cases hi0 : id = 0
              · simp only [hi0, ↓reduceDIte]
                have hfit_w : wp + 1 + wasm_checked_leb_u32_size_typed plen + plen ≤
                    aU8VecLenTyped (wasm_checked_emit_secs_loop_typed out1 (wp + wsz) payloads plan (idx + 1) n_secs mvp (by omega)) := by
                  rw [hrest.1]; omega
                rw [custom_name_valid_shift_congr _ payloads (wp + 1 + wasm_checked_leb_u32_size_typed plen) sp plen
                      (by omega) hfit_w hent.2.2.2.2.1 hent.2.2.2.2.2.1 hent.2.2.1 hw_pay,
                    hent.2.2.2.2.2.2.1 hi0]; rfl
              · simp only [hi0, ↓reduceDIte]
            simp only [hcn_eq, Bool.false_eq_true, ↓reduceDIte]; omega
          have hbad_nxt : ((decide (wp + wsz ≤ wp)) || (decide (wp + wsz > total))) = false := by
            simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
          simp only [show ¬ (wp ≥ total) by omega, show ¬ (rem ≤ 0) by omega, hnb, hw_id,
                     show ¬ (wasm_checked_wasm_sec_rank_typed id mvp < 0) by omega, hord, hnp, hbad_nxt,
                     Bool.false_eq_true, ↓reduceDIte, dite_eq_ite]
          rw [← hent.2.2.2.2.2.2.2]
          exact hrest.2.2.2 (rem - 1) (by omega)
    · have hplanf := Bool.eq_false_iff.mpr hplan
      simp only [hplanf, Bool.false_eq_true, ↓reduceDIte] at hsize; omega

private theorem sec_plan_valid_n_nonneg (payloads plan : List Int) (n_secs : Int) (mvp : Bool)
    (h : wasm_checked_wasm_sec_plan_valid_p_typed payloads plan n_secs mvp = true) : 0 ≤ n_secs := by
  unfold wasm_checked_wasm_sec_plan_valid_p_typed at h; dsimp only at h
  split at h; · omega
  · cases h

theorem wasm_emit_module_valid (payloads plan : List Int) (n_secs : Int) (mvp : Bool) :
    (∀ out wp id src sp plen,
      0 ≤ wasm_checked_wasm_sec_rank_typed id mvp → 0 ≤ plen → plen ≤ 67108864 →
      0 ≤ wp → 0 ≤ sp → sp + plen ≤ aU8VecLenTyped src →
      (id = 0 → wasm_checked_wasm_custom_name_valid_p_typed src sp (sp + plen) = true) →
      wp + wasm_checked_sec_frame_bytes_typed plen ≤ aU8VecLenTyped out →
      let lsz := wasm_checked_leb_u32_size_typed plen
      let w := wasm_checked_write_wasm_section_typed out wp id src sp plen mvp
      aU8VecLenTyped w = aU8VecLenTyped out ∧ aU8VecRefTyped w wp = id ∧
      wasm_checked_read_u32_leb_typed w (wp + 1) (aU8VecLenTyped out) = WasmCheckedWasmlebres.wasm_checked_wasmlebres plen (wp + 1 + lsz) ∧
      (∀ t, 0 ≤ t → t < plen → aU8VecRefTyped w (wp + 1 + lsz + t) = aU8VecRefTyped src (sp + t))) ∧
    (∀ (hvalid : wasm_checked_wasm_sec_plan_valid_p_typed payloads plan n_secs mvp = true),
      let wire := wasm_checked_wasm_emit_module_typed payloads plan n_secs mvp
      let total := wasm_checked_sec_plan_size_loop_typed payloads plan 0 n_secs 0 8 mvp
        ⟨by omega, sec_plan_valid_n_nonneg payloads plan n_secs mvp hvalid⟩
      8 ≤ total ∧ total ≤ 67108864 ∧ aU8VecLenTyped wire = total ∧
      wasm_checked_wasm_header_valid_p_typed wire = true ∧
      wasm_checked_wasm_module_envelope_valid_p_typed wire mvp = true ∧
      wasm_checked_wasm_emit_module_checked_typed payloads plan n_secs mvp = ResultResult.result_ok wire ∧
      (∀ i : Nat, (i : Int) < n_secs →
        let off := planSecOffset plan i
        let id := aI32VecRefTyped plan ((i : Int) * 3)
        let sp := aI32VecRefTyped plan ((i : Int) * 3 + 1)
        let plen := aI32VecRefTyped plan ((i : Int) * 3 + 2)
        let lsz := wasm_checked_leb_u32_size_typed plen
        aU8VecRefTyped wire off = id ∧
        wasm_checked_read_u32_leb_typed wire (off + 1) total = WasmCheckedWasmlebres.wasm_checked_wasmlebres plen (off + 1 + lsz) ∧
        (∀ t, 0 ≤ t → t < plen → aU8VecRefTyped wire (off + 1 + lsz + t) = aU8VecRefTyped payloads (sp + t)))) ∧
    (wasm_checked_wasm_sec_plan_valid_p_typed payloads plan n_secs mvp = false →
      wasm_checked_wasm_emit_module_typed payloads plan n_secs mvp = [] ∧
      ∃ e, wasm_checked_wasm_emit_module_checked_typed payloads plan n_secs mvp = ResultResult.result_err e) := by
  refine ⟨fun out wp id src sp plen hrk hpl0 hpl1 hwp0 hsp0 hsp1 hcn hfit => ?_, fun hvalid => ?_, fun hinv => ?_⟩
  · dsimp only
    have hid := sec_rank_nonneg_bounds id mvp hrk
    have hlsz := leb_u32_size_1_5 hpl0 (by omega)
    let lsz := wasm_checked_leb_u32_size_typed plen
    let o1 := aU8VecSetTyped out wp id
    let o2 := wasm_checked_write_u32_leb_typed o1 (wp + 1) plen
    have hw : wasm_checked_write_wasm_section_typed out wp id src sp plen mvp =
        wasm_checked_copy_u8_span_typed o2 (wp + 1 + lsz) src sp (plen.toNat : Int) (by omega) := by
      unfold wasm_checked_write_wasm_section_typed
      have hc1 : (if _h : wasm_checked_wasm_sec_rank_typed id mvp < 0 then true
                  else if _h : plen < 0 then true else if _h : plen > 67108864 then true
                  else if _h : wp < 0 then true else if _h : sp < 0 then true
                  else if _h : sp > aU8VecLenTyped src then true
                  else if _h : plen > aU8VecLenTyped src - sp then true
                  else if _h : id = 0 then !wasm_checked_wasm_custom_name_valid_p_typed src sp (sp + plen) else false) = false := by
        simp only [show ¬ (wasm_checked_wasm_sec_rank_typed id mvp < 0) by omega,
                   show ¬ (plen < 0) by omega, show ¬ (plen > 67108864) by omega,
                   show ¬ (wp < 0) by omega, show ¬ (sp < 0) by omega,
                   show ¬ (sp > aU8VecLenTyped src) by omega, show ¬ (plen > aU8VecLenTyped src - sp) by omega, ↓reduceDIte]
        by_cases hi0 : id = 0
        · simp only [hi0, ↓reduceDIte, hcn hi0, Bool.not_true]
        · simp only [hi0, ↓reduceDIte]
      simp only [hc1, Bool.false_eq_true,
                 show ¬ (1 + wasm_checked_leb_u32_size_typed plen + plen > aU8VecLenTyped out - wp) by
                   unfold wasm_checked_sec_frame_bytes_typed at hfit; omega, ↓reduceDIte]
      rw [wasm_put_eq out wp id hwp0 (by unfold wasm_checked_sec_frame_bytes_typed at hfit; omega) hid.1 (by omega)]
      simp only [o1, o2, lsz, show (plen.toNat : Int) = plen by omega]
    have hwsz : wp + (1 + lsz + plen) ≤ aU8VecLenTyped out := hfit
    have ho2 := wasm_leb_u32_roundtrip o1 (wp + 1) (wp + 1 + lsz) plen hpl0 (by omega) (by omega) (by omega) (by simp only [o1, u8Len_set]; omega)
    have hcopy := copy_u8_span_props plen.toNat o2 src (wp + 1 + lsz) sp (by omega) (by rw [ho2.1]; simp only [o1, u8Len_set]; omega) hsp0 (by omega)
    rw [hw]; dsimp only at hcopy
    have hlen : aU8VecLenTyped (wasm_checked_copy_u8_span_typed o2 (wp + 1 + lsz) src sp (plen.toNat : Int) (by omega)) = aU8VecLenTyped out := by
      rw [hcopy.1, ho2.1]; exact u8Len_set out wp id
    refine ⟨hlen, ?_, ?_, fun t ht0 ht1 => hcopy.2.2 t ht0 (by omega)⟩
    · rw [hcopy.2.1 wp hwp0 (Or.inl (by omega)), ho2.2.1 wp hwp0 (Or.inl (by omega)),
          u8Ref_set_same out wp id hwp0 (by omega) hid.1 (by omega)]
    · unfold wasm_checked_read_u32_leb_typed
      simp only [u8_oob4_false _ (wp + 1) (aU8VecLenTyped out) (by omega) (by omega) (by rw [hlen]; omega), Bool.false_eq_true, ↓reduceDIte]
      have hr := ho2.2.2; unfold wasm_checked_read_u32_leb_typed at hr
      have ho2_oob : ((((decide (wp + 1 < 0)) || (decide (wp + 1 + wasm_checked_leb_u32_size_typed plen < 0))) ||
                       (decide (wp + 1 + wasm_checked_leb_u32_size_typed plen > aU8VecLenTyped o2))) ||
                      (decide (wp + 1 ≥ wp + 1 + wasm_checked_leb_u32_size_typed plen))) = false :=
        u8_oob4_false o2 (wp + 1) (wp + 1 + lsz) (by omega) (by omega) (by rw [ho2.1]; simp only [o1, u8Len_set]; omega)
      dsimp only [o2, o1, lsz] at ho2_oob hr
      simp only [ho2_oob, Bool.false_eq_true, ↓reduceDIte] at hr
      exact read_u32_leb_prefix_congr 4 o2 _ (wp + 1) (wp + 1 + lsz) (aU8VecLenTyped out) 0 1 0 plen (wp + 1 + lsz)
        (by omega) (by decide) (by omega) (by omega) (by rw [ho2.1]; simp only [o1, u8Len_set]; omega)
        (by omega) (by rw [hlen]; omega) (by omega) (by omega)
        (fun j hj1 hj2 => (hcopy.2.1 j (by omega) (Or.inl (by omega))).symm) hr
  · have hnn : 0 ≤ n_secs := sec_plan_valid_n_nonneg payloads plan n_secs mvp hvalid
    have hplan : n_secs ≥ 0 ∧ n_secs ≤ Int.fdiv (aI32VecLenTyped plan) 3 ∧ n_secs * 3 = aI32VecLenTyped plan ∧
        wasm_checked_sec_plan_size_loop_typed payloads plan 0 n_secs 0 8 mvp ⟨by omega, hnn⟩ ≥ 8 := by
      unfold wasm_checked_wasm_sec_plan_valid_p_typed at hvalid; dsimp only at hvalid
      simp only [show n_secs ≥ 0 by omega, ↓reduceDIte] at hvalid
      by_cases h1 : n_secs ≤ Int.fdiv (aI32VecLenTyped plan) 3
      · simp only [h1, ↓reduceDIte] at hvalid
        by_cases h2 : n_secs * 3 = aI32VecLenTyped plan
        · simp only [h2, ↓reduceDIte, decide_eq_true_eq] at hvalid
          exact ⟨by omega, h1, h2, hvalid⟩
        · simp only [h2, ↓reduceDIte] at hvalid; cases hvalid
      · simp only [h1, ↓reduceDIte] at hvalid; cases hvalid
    dsimp only
    let total := wasm_checked_sec_plan_size_loop_typed payloads plan 0 n_secs 0 8 mvp ⟨by omega, hnn⟩
    have hge := sec_plan_size_loop_ge n_secs.toNat payloads plan 0 n_secs 0 8 total mvp ⟨by omega, hnn⟩ (by omega) (by omega) rfl (by omega)
    let init := wasm_checked_write_wasm_header_typed (aU8VecMakeTyped total 0) 0
    have hinit_len : aU8VecLenTyped (aU8VecMakeTyped total 0) = total := u8Len_make total 0 (by omega)
    have hhdr := (wasm_header_valid_iff (aU8VecMakeTyped total 0)).2 (by rw [hinit_len]; omega)
    dsimp only at hhdr
    have hemit_eq : wasm_checked_wasm_emit_module_typed payloads plan n_secs mvp =
        wasm_checked_emit_secs_loop_typed init 8 payloads plan 0 n_secs mvp ⟨by omega, hnn⟩ := by
      unfold wasm_checked_wasm_emit_module_typed
      have hc1 : (((decide (n_secs ≥ 0)) && (decide (n_secs ≤ Int.fdiv (aI32VecLenTyped plan) 3))) &&
                  (decide (n_secs * 3 = aI32VecLenTyped plan))) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; exact ⟨⟨hplan.1, hplan.2.1⟩, hplan.2.2.1⟩
      have hc2 : ((decide (total ≥ 8)) && (decide (total ≤ 67108864))) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      simp only [hc1, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, total, hc2, init]
    have hloop := emit_secs_loop_valid n_secs.toNat init payloads plan 8 0 n_secs 0 total mvp ⟨by omega, hnn⟩
      (by omega) (by omega) (by omega) hge.2.1 (by rw [hhdr.1, hinit_len]) rfl rfl
    dsimp only at hloop
    rw [hemit_eq]
    have hhdr_wire : wasm_checked_wasm_header_valid_p_typed (wasm_checked_emit_secs_loop_typed init 8 payloads plan 0 n_secs mvp ⟨by omega, hnn⟩) = true := by
      apply ((wasm_header_valid_iff _).1).2
      refine ⟨by rw [hloop.1]; omega,
        by rw [hloop.2.1 0 (by omega) (by omega)]; exact hhdr.2.2.1,
        by rw [hloop.2.1 1 (by omega) (by omega)]; exact hhdr.2.2.2.1,
        by rw [hloop.2.1 2 (by omega) (by omega)]; exact hhdr.2.2.2.2.1,
        by rw [hloop.2.1 3 (by omega) (by omega)]; exact hhdr.2.2.2.2.2.1,
        by rw [hloop.2.1 4 (by omega) (by omega)]; exact hhdr.2.2.2.2.2.2.1,
        by rw [hloop.2.1 5 (by omega) (by omega)]; exact hhdr.2.2.2.2.2.2.2.1,
        by rw [hloop.2.1 6 (by omega) (by omega)]; exact hhdr.2.2.2.2.2.2.2.2.1,
        by rw [hloop.2.1 7 (by omega) (by omega)]; exact hhdr.2.2.2.2.2.2.2.2.2.1⟩
    have henv : wasm_checked_wasm_module_envelope_valid_p_typed (wasm_checked_emit_secs_loop_typed init 8 payloads plan 0 n_secs mvp ⟨by omega, hnn⟩) mvp = true := by
      unfold wasm_checked_wasm_module_envelope_valid_p_typed wasm_checked_wasm_validate_sections_typed; dsimp only
      have hnb : ((((decide ((8 : Int) < 0)) || (decide (total < 0))) || (decide (8 > total))) || (decide (total > total))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hloop.1, hhdr_wire, show total ≥ 8 by omega, hnb, Bool.false_eq_true, ↓reduceDIte, decide_eq_true_eq]
      exact hloop.2.2.2 (total - 8) (by omega)
    have hchk : wasm_checked_wasm_emit_module_checked_typed payloads plan n_secs mvp =
        ResultResult.result_ok (wasm_checked_emit_secs_loop_typed init 8 payloads plan 0 n_secs mvp ⟨by omega, hnn⟩) := by
      unfold wasm_checked_wasm_emit_module_checked_typed; dsimp only; rw [hemit_eq, hloop.1]
      simp only [show ¬ (total < 8) by omega, ↓reduceDIte]
    exact ⟨by omega, hge.2.1, hloop.1, hhdr_wire, henv, hchk, fun i hi => hloop.2.2.1 i (by omega) hi⟩
  · have hnil : wasm_checked_wasm_emit_module_typed payloads plan n_secs mvp = [] := by
      unfold wasm_checked_wasm_sec_plan_valid_p_typed at hinv
      unfold wasm_checked_wasm_emit_module_typed
      by_cases hc1 : (((decide (n_secs ≥ 0)) && (decide (n_secs ≤ Int.fdiv (aI32VecLenTyped plan) 3))) &&
                      (decide (n_secs * 3 = aI32VecLenTyped plan))) = true
      · simp only [hc1, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
        have hp : n_secs ≥ 0 ∧ n_secs ≤ Int.fdiv (aI32VecLenTyped plan) 3 ∧ n_secs * 3 = aI32VecLenTyped plan := by
          simp only [Bool.and_eq_true, decide_eq_true_eq] at hc1; exact ⟨hc1.1.1, hc1.1.2, hc1.2⟩
        simp only [hp.1, hp.2.1, hp.2.2, ↓reduceDIte, decide_eq_false_iff_not] at hinv
        have hlt8 : wasm_checked_sec_plan_size_loop_typed payloads plan 0 n_secs 0 8 mvp (by omega) < 8 := by omega
        simp only [show ((decide (wasm_checked_sec_plan_size_loop_typed payloads plan 0 n_secs 0 8 mvp (by omega) ≥ 8)) &&
                         (decide (wasm_checked_sec_plan_size_loop_typed payloads plan 0 n_secs 0 8 mvp (by omega) ≤ 67108864))) = false by
                     simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceDIte]; rfl
      · simp only [hc1, Bool.not_false, ↓reduceDIte]; rfl
    refine ⟨hnil, ?_⟩
    unfold wasm_checked_wasm_emit_module_checked_typed; rw [hnil]
    simp only [show aU8VecLenTyped [] < 8 by decide, ↓reduceDIte]; exact ⟨_, rfl⟩

/-! ## Section 3: HPACK Prefix Integers (All N in 1..8) -/

private theorem hpack_mask_spec (n : Int) :
    (1 ≤ n ∧ n ≤ 8 → hpack_checked_hpack_prefix_mask_typed n = (2 : Int) ^ n.toNat - 1 ∧
      1 ≤ hpack_checked_hpack_prefix_mask_typed n ∧ hpack_checked_hpack_prefix_mask_typed n ≤ 255) ∧
    ((n < 1 ∨ n > 8) → hpack_checked_hpack_prefix_mask_typed n = 0) := by
  refine ⟨fun ⟨h1, h8⟩ => ?_, fun hout => ?_⟩
  · have hn : n = 1 ∨ n = 2 ∨ n = 3 ∨ n = 4 ∨ n = 5 ∨ n = 6 ∨ n = 7 ∨ n = 8 := by omega
    rcases hn with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
  · unfold hpack_checked_hpack_prefix_mask_typed
    simp only [show n ≠ 1 by omega, show n ≠ 2 by omega, show n ≠ 3 by omega, show n ≠ 4 by omega,
               show n ≠ 5 by omega, show n ≠ 6 by omega, show n ≠ 7 by omega, show n ≠ 8 by omega, ↓reduceDIte]

theorem hpack_int_size_bounds (n v : Int) :
    (1 ≤ n ∧ n ≤ 8 ∧ 0 ≤ v ∧ v ≤ 4294967295 →
      let m := hpack_checked_hpack_prefix_mask_typed n; let sz := hpack_checked_hpack_int_size_typed n v
      1 ≤ sz ∧ sz ≤ 6 ∧ (v < m → sz = 1) ∧ (m ≤ v ∧ v - m < 128 → sz = 2) ∧ (128 ≤ v - m ∧ v - m < 16384 → sz = 3) ∧
      (16384 ≤ v - m ∧ v - m < 2097152 → sz = 4) ∧ (2097152 ≤ v - m ∧ v - m < 268435456 → sz = 5) ∧ (268435456 ≤ v - m → sz = 6)) ∧
    ((n < 1 ∨ n > 8 ∨ v < 0 ∨ v > 4294967295) → hpack_checked_hpack_int_size_typed n v = 0) := by
  refine ⟨fun ⟨hn1, hn8, hv0, hv1⟩ => ?_, fun hbad => ?_⟩
  · have hm := (hpack_mask_spec n).1 ⟨hn1, hn8⟩; dsimp only; unfold hpack_checked_hpack_int_size_typed
    simp only [show (((decide (hpack_checked_hpack_prefix_mask_typed n = 0)) || (decide (v < 0))) ||
                     (decide (v > 4294967295))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.false_eq_true, ↓reduceDIte]
    repeat (first | split | omega)
  · unfold hpack_checked_hpack_int_size_typed
    have h0 : (((decide (hpack_checked_hpack_prefix_mask_typed n = 0)) || (decide (v < 0))) || (decide (v > 4294967295))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      rcases hbad with h | h | h | h <;> first
        | exact Or.inl (Or.inl ((hpack_mask_spec n).2 (Or.inl h)))
        | exact Or.inl (Or.inl ((hpack_mask_spec n).2 (Or.inr h)))
        | exact Or.inl (Or.inr h)
        | exact Or.inr h
    simp only [h0, ↓reduceDIte]

private theorem hpack_hi_byte_ok (n pb x : Int) (hn1 : 1 ≤ n) (hn8 : n ≤ 8) (hpb0 : 0 ≤ pb) (hpb1 : pb ≤ 255)
    (hx0 : 0 ≤ x) (hx1 : x ≤ hpack_checked_hpack_prefix_mask_typed n) :
    let m := hpack_checked_hpack_prefix_mask_typed n; let hi := Int.fdiv pb (m + 1) * (m + 1)
    0 ≤ hi + x ∧ hi + x ≤ 255 ∧ Int.fmod (hi + x) (m + 1) = x ∧ (hi + x) / (m + 1) = pb / (m + 1) := by
  have hn : n = 1 ∨ n = 2 ∨ n = 3 ∨ n = 4 ∨ n = 5 ∨ n = 6 ∨ n = 7 ∨ n = 8 := by omega
  rcases hn with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
    (simp [hpack_checked_hpack_prefix_mask_typed] at hx1 ⊢; rw [fdiv_pos_eq _ _ (by omega), fmod_pos_eq _ _ (by omega)]; omega)

private theorem write_int_cont_eq_leb (out : List Int) (wp rem : Int) (k : Nat) :
    hpack_checked_write_int_cont_typed out wp rem (k : Int) (by omega) =
      wasm_checked_write_leb_digits_typed out wp rem (k : Int) (by omega) := by
  induction k generalizing out wp rem with
  | zero => rw [hpack_checked_write_int_cont_typed, wasm_checked_write_leb_digits_typed]; simp
  | succ k ih =>
    rw [hpack_checked_write_int_cont_typed, wasm_checked_write_leb_digits_typed]
    simp only [show ¬ ((k + 1 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte]
    have hk : ((k + 1 : Nat) : Int) - 1 = (k : Int) := by omega
    split <;> split <;> first | rfl | (simp only [hk]; exact ih _ _ _)

private theorem hpack_read_cont_eq_wasm (k : Nat) :
    ∀ (buf : List Int) (pos endv step mult acc val nxt : Int) (_h4 : step + (k : Int) = 4)
      (_hst0 : 0 ≤ step) (_hst4 : step ≤ 4) (_hval : val ≤ 4294967295) (_hnxt : 0 ≤ nxt),
      wasm_checked_read_u32_leb_loop_typed buf pos endv step mult acc (by omega) = WasmCheckedWasmlebres.wasm_checked_wasmlebres val nxt →
      hpack_checked_hpack_read_int_cont_typed buf pos endv step mult acc (by omega) = HpackCheckedHpackintres.hpack_checked_hpackintres val nxt := by
  induction k with
  | zero =>
    intro buf pos endv step mult acc val nxt h4 _ _ hval hnxt hw
    rw [wasm_checked_read_u32_leb_loop_typed] at hw; rw [hpack_checked_hpack_read_int_cont_typed]
    by_cases hnb : (((decide (pos < 0)) || (decide (pos ≥ endv))) || (decide (pos ≥ aU8VecLenTyped buf))) = true
    · simp only [hnb, ↓reduceDIte] at hw; cases hw; omega
    · simp only [hnb, Bool.false_eq_true, show step ≥ 4 by omega, ↓reduceDIte] at hw ⊢
      by_cases h128 : aU8VecRefTyped buf pos ≥ 128; · simp only [h128, ↓reduceDIte] at hw; cases hw; omega
      · by_cases h15 : aU8VecRefTyped buf pos > 15; · simp only [h128, h15, ↓reduceDIte] at hw; cases hw; omega
        · simp only [h128, h15, ↓reduceDIte] at hw; cases hw
          have hb : ((decide (aU8VecRefTyped buf pos ≥ 128)) || (decide (aU8VecRefTyped buf pos > 15))) = false := by
            simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
          simp only [hb, Bool.false_eq_true, show ¬ (acc + aU8VecRefTyped buf pos * 268435456 > 4294967295) by omega, ↓reduceDIte]
  | succ k ih =>
    intro buf pos endv step mult acc val nxt h4 hst0 _ hval hnxt hw
    rw [wasm_checked_read_u32_leb_loop_typed] at hw; rw [hpack_checked_hpack_read_int_cont_typed]
    by_cases hnb : (((decide (pos < 0)) || (decide (pos ≥ endv))) || (decide (pos ≥ aU8VecLenTyped buf))) = true
    · simp only [hnb, ↓reduceDIte] at hw; cases hw; omega
    · simp only [hnb, Bool.false_eq_true, show ¬ (step ≥ 4) by omega, ↓reduceDIte] at hw ⊢
      by_cases hb128 : aU8VecRefTyped buf pos < 128; · simp only [hb128, ↓reduceDIte] at hw ⊢; cases hw; rfl
      · simp only [hb128, ↓reduceDIte] at hw ⊢
        exact ih buf (pos + 1) endv (step + 1) (mult * 128) (acc + (aU8VecRefTyped buf pos - 128) * mult) val nxt (by omega) (by omega) (by omega) hval hnxt hw

theorem hpack_int_roundtrip (out : List Int) (wp endv prefix_bits n v : Int)
    (hn1 : 1 ≤ n) (hn8 : n ≤ 8) (hv0 : 0 ≤ v) (hv1 : v ≤ 4294967295) (hwp0 : 0 ≤ wp)
    (hfit : wp + hpack_checked_hpack_int_size_typed n v ≤ endv) (hend : endv ≤ aU8VecLenTyped out) :
    let w := hpack_checked_hpack_write_int_typed out wp prefix_bits n v
    let sz := hpack_checked_hpack_int_size_typed n v
    let pb := if prefix_bits < 0 then 0 else prefix_bits % 256
    aU8VecLenTyped w = aU8VecLenTyped out ∧
    aU8VecRefTyped w wp / (hpack_checked_hpack_prefix_mask_typed n + 1) = pb / (hpack_checked_hpack_prefix_mask_typed n + 1) ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + sz ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
    hpack_checked_hpack_read_int_typed w wp endv n = HpackCheckedHpackintres.hpack_checked_hpackintres v (wp + sz) := by
  dsimp only
  have hm := (hpack_mask_spec n).1 ⟨hn1, hn8⟩; have hsz := (hpack_int_size_bounds n v).1 ⟨hn1, hn8, hv0, hv1⟩
  let pb := if prefix_bits < 0 then (0 : Int) else prefix_bits % 256
  let hi := Int.fdiv pb (hpack_checked_hpack_prefix_mask_typed n + 1) * (hpack_checked_hpack_prefix_mask_typed n + 1)
  have hpb_eq : (if prefix_bits < 0 then (0 : Int) else Int.fmod prefix_bits 256) = pb := by
    dsimp only [pb]; split; · rfl
    · exact fmod_pos_eq prefix_bits 256 (by omega)
  have hpb : 0 ≤ pb ∧ pb ≤ 255 := by dsimp only [pb]; split <;> omega
  have hw_ok : ((((decide (hpack_checked_hpack_prefix_mask_typed n + 1 < 2)) ||
                  (decide (hpack_checked_hpack_int_size_typed n v < 1))) ||
                 (decide (wp < 0))) ||
                (decide (hpack_checked_hpack_int_size_typed n v > aU8VecLenTyped out - wp))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  unfold hpack_checked_hpack_write_int_typed; dsimp only
  simp only [hw_ok, Bool.false_eq_true, ↓reduceDIte, dite_eq_ite, hpb_eq]
  by_cases hlt : v < hpack_checked_hpack_prefix_mask_typed n
  · have hsz1 : hpack_checked_hpack_int_size_typed n v = 1 := hsz.2.2.1 hlt
    have hhi := hpack_hi_byte_ok n pb v hn1 hn8 hpb.1 hpb.2 hv0 (by omega)
    simp only [hlt, ↓reduceIte]
    rw [hpack_put_eq out wp (hi + v) hwp0 (by omega) hhi.1 hhi.2.1]
    refine ⟨u8Len_set out wp (hi + v), ?_, fun j hj ho => u8Ref_set_ne out wp j (hi + v) hwp0 hj (by omega), ?_⟩
    · rw [u8Ref_set_same out wp (hi + v) hwp0 (by omega) hhi.1 hhi.2.1]; exact hhi.2.2.2
    · unfold hpack_checked_hpack_read_int_typed; dsimp only
      have hr_ok : (((((decide (hpack_checked_hpack_prefix_mask_typed n + 1 < 2)) || (decide (wp < 0))) ||
                      (decide (endv < 0))) || (decide (endv > aU8VecLenTyped (aU8VecSetTyped out wp (hi + v))))) ||
                    (decide (wp ≥ endv))) = false := by
        rw [u8Len_set]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hr_ok, Bool.false_eq_true, ↓reduceDIte]
      rw [hpack_get_eq _ wp hwp0 (by rw [u8Len_set]; omega), u8Ref_set_same out wp (hi + v) hwp0 (by omega) hhi.1 hhi.2.1, hhi.2.2.1]
      simp only [hlt, ↓reduceDIte, hsz1]
  · have hhi := hpack_hi_byte_ok n pb (hpack_checked_hpack_prefix_mask_typed n) hn1 hn8 hpb.1 hpb.2 (by omega) (by omega)
    let k : Nat := (hpack_checked_hpack_int_size_typed n v - 1).toNat
    have hkr : 1 ≤ k ∧ (k : Int) = hpack_checked_hpack_int_size_typed n v - 1 ∧ v - hpack_checked_hpack_prefix_mask_typed n < (128 : Int) ^ k := by
      by_cases h2 : v - hpack_checked_hpack_prefix_mask_typed n < 128; · have := hsz.2.2.2.1 ⟨by omega, h2⟩; rw [show k = 1 by omega]; omega
      · by_cases h3 : v - hpack_checked_hpack_prefix_mask_typed n < 16384; · have := hsz.2.2.2.2.1 ⟨by omega, h3⟩; rw [show k = 2 by omega]; omega
        · by_cases h4 : v - hpack_checked_hpack_prefix_mask_typed n < 2097152; · have := hsz.2.2.2.2.2.1 ⟨by omega, h4⟩; rw [show k = 3 by omega]; omega
          · by_cases h5 : v - hpack_checked_hpack_prefix_mask_typed n < 268435456; · have := hsz.2.2.2.2.2.2.1 ⟨by omega, h5⟩; rw [show k = 4 by omega]; omega
            · have := hsz.2.2.2.2.2.2.2 (by omega); rw [show k = 5 by omega]; omega
    simp only [hlt, ↓reduceIte]
    rw [hpack_put_eq out wp (hi + hpack_checked_hpack_prefix_mask_typed n) hwp0 (by omega) hhi.1 hhi.2.1]
    have hcont : hpack_checked_write_int_cont_typed (aU8VecSetTyped out wp (hi + hpack_checked_hpack_prefix_mask_typed n)) (wp + 1)
          (v - hpack_checked_hpack_prefix_mask_typed n) (hpack_checked_hpack_int_size_typed n v - 1) (by omega) =
        wasm_checked_write_leb_digits_typed (aU8VecSetTyped out wp (hi + hpack_checked_hpack_prefix_mask_typed n)) (wp + 1)
          (v - hpack_checked_hpack_prefix_mask_typed n) (k : Int) (by omega) := by
      simp only [← hkr.2.1]; exact write_int_cont_eq_leb _ _ _ k
    rw [hcont]
    have hp := write_leb_digits_props k (aU8VecSetTyped out wp (hi + hpack_checked_hpack_prefix_mask_typed n)) (wp + 1)
      (v - hpack_checked_hpack_prefix_mask_typed n)
    have href_wp : aU8VecRefTyped (wasm_checked_write_leb_digits_typed (aU8VecSetTyped out wp (hi + hpack_checked_hpack_prefix_mask_typed n))
        (wp + 1) (v - hpack_checked_hpack_prefix_mask_typed n) (k : Int) (by omega)) wp = hi + hpack_checked_hpack_prefix_mask_typed n := by
      rw [hp.2 wp hwp0 (Or.inl (by omega))]; exact u8Ref_set_same out wp _ hwp0 (by omega) hhi.1 hhi.2.1
    refine ⟨by rw [hp.1, u8Len_set], by rw [href_wp]; exact hhi.2.2.2, fun j hj ho => ?_, ?_⟩
    · rw [hp.2 j hj (by omega), u8Ref_set_ne out wp j _ hwp0 hj (by omega)]
    · unfold hpack_checked_hpack_read_int_typed; dsimp only
      have hr_ok : (((((decide (hpack_checked_hpack_prefix_mask_typed n + 1 < 2)) || (decide (wp < 0))) ||
                      (decide (endv < 0))) ||
                     (decide (endv > aU8VecLenTyped (wasm_checked_write_leb_digits_typed (aU8VecSetTyped out wp (hi + hpack_checked_hpack_prefix_mask_typed n))
                       (wp + 1) (v - hpack_checked_hpack_prefix_mask_typed n) (k : Int) (by omega))))) ||
                    (decide (wp ≥ endv))) = false := by
        rw [hp.1, u8Len_set]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hr_ok, Bool.false_eq_true, ↓reduceDIte]
      rw [hpack_get_eq _ wp hwp0 (by rw [hp.1, u8Len_set]; omega), href_wp, hhi.2.2.1]
      simp only [Int.lt_irrefl, ↓reduceDIte]
      have hw := write_read_u32_leb_aux k (aU8VecSetTyped out wp (hi + hpack_checked_hpack_prefix_mask_typed n)) (wp + 1) endv
        (v - hpack_checked_hpack_prefix_mask_typed n) 0 1 (hpack_checked_hpack_prefix_mask_typed n) hkr.1 (by omega) (by omega) (by decide)
        (by omega) hkr.2.2 (fun h5 => by rw [show k = 5 by omega]; omega) (by omega) (by omega) (by rw [u8Len_set]; exact hend)
      rw [show hpack_checked_hpack_prefix_mask_typed n + (v - hpack_checked_hpack_prefix_mask_typed n) * 1 = v by omega,
          show wp + 1 + (k : Int) = wp + hpack_checked_hpack_int_size_typed n v by omega] at hw
      exact hpack_read_cont_eq_wasm 4 _ (wp + 1) endv 0 1 _ v (wp + hpack_checked_hpack_int_size_typed n v)
        (by omega) (by omega) (by omega) hv1 (by omega) hw

private theorem hpack_read_cont_step (buf : List Int) (pos endv step mult acc : Int)
    (hp0 : 0 ≤ pos) (hpe : pos < endv) (hend : endv ≤ aU8VecLenTyped buf)
    (hs0 : 0 ≤ step) (hs4 : step < 4) (hb : aU8VecRefTyped buf pos ≥ 128) :
    hpack_checked_hpack_read_int_cont_typed buf pos endv step mult acc (by omega) =
      hpack_checked_hpack_read_int_cont_typed buf (pos + 1) endv (step + 1) (mult * 128)
        (acc + (aU8VecRefTyped buf pos - 128) * mult) (by omega) := by
  rw [hpack_checked_hpack_read_int_cont_typed]
  simp only [u8_oob3_false buf pos endv hp0 hpe hend, Bool.false_eq_true,
             show ¬ (step ≥ 4) by omega, show ¬ (aU8VecRefTyped buf pos < 128) by omega, ↓reduceDIte]

theorem hpack_int_overflow_rejected (buf : List Int) (pos endv n : Int)
    (hn1 : 1 ≤ n) (hn8 : n ≤ 8) (hpos0 : 0 ≤ pos) (h6 : pos + 6 ≤ endv) (hend : endv ≤ aU8VecLenTyped buf)
    (hp : Int.fmod (aU8VecRefTyped buf pos) (hpack_checked_hpack_prefix_mask_typed n + 1) = hpack_checked_hpack_prefix_mask_typed n)
    (hb1 : aU8VecRefTyped buf (pos + 1) ≥ 128) (hb2 : aU8VecRefTyped buf (pos + 2) ≥ 128)
    (hb3 : aU8VecRefTyped buf (pos + 3) ≥ 128) (hb4 : aU8VecRefTyped buf (pos + 4) ≥ 128)
    (hovf : aU8VecRefTyped buf (pos + 5) ≥ 16 ∨
            hpack_checked_hpack_prefix_mask_typed n + (aU8VecRefTyped buf (pos + 1) - 128) + (aU8VecRefTyped buf (pos + 2) - 128) * 128 +
              (aU8VecRefTyped buf (pos + 3) - 128) * 16384 + (aU8VecRefTyped buf (pos + 4) - 128) * 2097152 + aU8VecRefTyped buf (pos + 5) * 268435456 > 4294967295) :
    hpack_checked_hpack_read_int_typed buf pos endv n = HpackCheckedHpackintres.hpack_checked_hpackintres 0 (-2) := by
  have hm := (hpack_mask_spec n).1 ⟨hn1, hn8⟩; unfold hpack_checked_hpack_read_int_typed; dsimp only
  have h0 : (((((decide (hpack_checked_hpack_prefix_mask_typed n + 1 < 2)) || (decide (pos < 0))) ||
               (decide (endv < 0))) || (decide (endv > aU8VecLenTyped buf))) || (decide (pos ≥ endv))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [h0, Bool.false_eq_true, ↓reduceDIte]; rw [hpack_get_eq buf pos hpos0 (by omega), hp]; simp only [Int.lt_irrefl, ↓reduceDIte]
  rw [hpack_read_cont_step buf (pos + 1) endv 0 1 _ (by omega) (by omega) hend (by omega) (by omega) hb1]
  simp only [show pos + 1 + 1 = pos + 2 by omega, show (0 : Int) + 1 = 1 by rfl, show (1 : Int) * 128 = 128 by rfl]
  rw [hpack_read_cont_step buf (pos + 2) endv 1 128 _ (by omega) (by omega) hend (by omega) (by omega) hb2]
  simp only [show pos + 2 + 1 = pos + 3 by omega, show (1 : Int) + 1 = 2 by rfl, show (128 : Int) * 128 = 16384 by rfl]
  rw [hpack_read_cont_step buf (pos + 3) endv 2 16384 _ (by omega) (by omega) hend (by omega) (by omega) hb3]
  simp only [show pos + 3 + 1 = pos + 4 by omega, show (2 : Int) + 1 = 3 by rfl, show (16384 : Int) * 128 = 2097152 by rfl]
  rw [hpack_read_cont_step buf (pos + 4) endv 3 2097152 _ (by omega) (by omega) hend (by omega) (by omega) hb4]
  simp only [show pos + 4 + 1 = pos + 5 by omega, show (3 : Int) + 1 = 4 by rfl]
  rw [hpack_checked_hpack_read_int_cont_typed]
  simp only [u8_oob3_false buf (pos + 5) endv (by omega) (by omega) hend, Bool.false_eq_true, show (4 : Int) ≥ 4 by omega, ↓reduceDIte]
  rcases hovf with h16 | hbig
  · have hbad : ((decide (aU8VecRefTyped buf (pos + 5) ≥ 128)) || (decide (aU8VecRefTyped buf (pos + 5) > 15))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hbad, ↓reduceDIte]
  · by_cases hbad : ((decide (aU8VecRefTyped buf (pos + 5) ≥ 128)) || (decide (aU8VecRefTyped buf (pos + 5) > 15))) = true
    · simp only [hbad, ↓reduceDIte]
    · have hbadf := Bool.eq_false_iff.mpr hbad
      simp only [hbadf, Bool.false_eq_true, ↓reduceDIte,
                 show hpack_checked_hpack_prefix_mask_typed n + (aU8VecRefTyped buf (pos + 1) - 128) * 1 +
                   (aU8VecRefTyped buf (pos + 2) - 128) * 128 + (aU8VecRefTyped buf (pos + 3) - 128) * 16384 +
                   (aU8VecRefTyped buf (pos + 4) - 128) * 2097152 + aU8VecRefTyped buf (pos + 5) * 268435456 > 4294967295 by omega]

private theorem hpack_read_int_cont_sound (k : Nat) :
    ∀ (buf : List Int) (pos endv step mult acc val nxt : Int) (_hs : step ≥ 0 ∧ step ≤ 5),
      step ≤ 4 → (4 - step).toNat = k → 0 ≤ pos → pos ≤ endv → endv ≤ aU8VecLenTyped buf →
      mult = (128 : Int) ^ step.toNat → 0 ≤ acc → acc ≤ 255 + (mult - 1) →
      hpack_checked_hpack_read_int_cont_typed buf pos endv step mult acc _hs =
        HpackCheckedHpackintres.hpack_checked_hpackintres val nxt →
      0 ≤ nxt → 0 ≤ val ∧ val ≤ 4294967295 ∧ pos < nxt ∧ nxt ≤ endv ∧ nxt ≤ pos + (5 - step) := by
  induction k with
  | zero =>
    intro buf pos endv step mult acc val nxt hs hle4 hk hp0 hpe hend hmult hacc0 hacchi heq hnxt0
    have hst4 : step = 4 := by omega
    rw [hpack_checked_hpack_read_int_cont_typed] at heq
    by_cases hoob : (((decide (pos < 0)) || (decide (pos ≥ endv))) || (decide (pos ≥ aU8VecLenTyped buf))) = true
    · simp only [hoob, ↓reduceDIte] at heq; cases heq; omega
    · have hoobf := Bool.eq_false_iff.mpr hoob
      have hlt : pos < endv := by simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not] at hoobf; omega
      have hb := u8Ref_bounds buf pos
      simp only [hoobf, Bool.false_eq_true, show step ≥ 4 by omega, ↓reduceDIte] at heq
      by_cases hbad : ((decide (aU8VecRefTyped buf pos ≥ 128)) || (decide (aU8VecRefTyped buf pos > 15))) = true
      · simp only [hbad, ↓reduceDIte] at heq; cases heq; omega
      · have hbadf := Bool.eq_false_iff.mpr hbad
        simp only [hbadf, Bool.false_eq_true, ↓reduceDIte] at heq
        by_cases hovf : acc + aU8VecRefTyped buf pos * 268435456 > 4294967295
        · simp only [hovf, ↓reduceDIte] at heq; cases heq; omega
        · simp only [hovf, ↓reduceDIte] at heq; cases heq; omega
  | succ k ih =>
    intro buf pos endv step mult acc val nxt hs hle4 hk hp0 hpe hend hmult hacc0 hacchi heq hnxt0
    have hst3 : step ≤ 3 := by omega
    have hmle : mult ≤ 2097152 := by
      have hcases : step.toNat = 0 ∨ step.toNat = 1 ∨ step.toNat = 2 ∨ step.toNat = 3 := by omega
      rcases hcases with h | h | h | h <;> rw [hmult, h] <;> decide
    have hmpos : 0 < mult := by rw [hmult]; exact pow128_pos _
    rw [hpack_checked_hpack_read_int_cont_typed] at heq
    by_cases hoob : (((decide (pos < 0)) || (decide (pos ≥ endv))) || (decide (pos ≥ aU8VecLenTyped buf))) = true
    · simp only [hoob, ↓reduceDIte] at heq; cases heq; omega
    · have hoobf := Bool.eq_false_iff.mpr hoob
      have hlt : pos < endv := by simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not] at hoobf; omega
      have hb := u8Ref_bounds buf pos
      simp only [hoobf, Bool.false_eq_true, show ¬ (step ≥ 4) by omega, ↓reduceDIte] at heq
      by_cases hb128 : aU8VecRefTyped buf pos < 128
      · simp only [hb128, ↓reduceDIte] at heq; cases heq
        have hmul0 : 0 ≤ aU8VecRefTyped buf pos * mult := Int.mul_nonneg hb.1 (by omega)
        have hmul1 : aU8VecRefTyped buf pos * mult ≤ 127 * mult := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
        omega
      · simp only [hb128, ↓reduceDIte] at heq
        have hm' : mult * 128 = (128 : Int) ^ (step + 1).toNat := by
          rw [show (step + 1).toNat = step.toNat + 1 by omega, Int.pow_succ, hmult]
        have hmul0 : 0 ≤ (aU8VecRefTyped buf pos - 128) * mult := Int.mul_nonneg (by omega) (by omega)
        have hmul1 : (aU8VecRefTyped buf pos - 128) * mult ≤ 127 * mult := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
        have hr := ih buf (pos + 1) endv (step + 1) (mult * 128) (acc + (aU8VecRefTyped buf pos - 128) * mult) val nxt
          (by omega) (by omega) (by omega) (by omega) (by omega) hend hm' (by omega) (by omega) heq hnxt0
        omega

theorem hpack_int_decode_sound (buf : List Int) (pos endv n val nxt : Int)
    (heq : hpack_checked_hpack_read_int_typed buf pos endv n = HpackCheckedHpackintres.hpack_checked_hpackintres val nxt) :
    (0 ≤ nxt → 1 ≤ n ∧ n ≤ 8 ∧ 0 ≤ val ∧ val ≤ 4294967295 ∧ 0 ≤ pos ∧ pos < nxt ∧ nxt ≤ endv ∧ nxt ≤ pos + 6 ∧ endv ≤ aU8VecLenTyped buf) ∧
    ((n < 1 ∨ n > 8 ∨ pos < 0 ∨ endv < 0 ∨ endv > aU8VecLenTyped buf ∨ pos ≥ endv) → nxt = -1) := by
  unfold hpack_checked_hpack_read_int_typed at heq; dsimp only at heq
  by_cases hoob : (((((decide (hpack_checked_hpack_prefix_mask_typed n + 1 < 2)) || (decide (pos < 0))) ||
                     (decide (endv < 0))) || (decide (endv > aU8VecLenTyped buf))) || (decide (pos ≥ endv))) = true
  · simp only [hoob, ↓reduceDIte] at heq; cases heq; exact ⟨fun h => by omega, fun _ => rfl⟩
  · have hoobf := Bool.eq_false_iff.mpr hoob
    simp only [hoobf, Bool.false_eq_true, ↓reduceDIte] at heq
    have hok : hpack_checked_hpack_prefix_mask_typed n ≥ 1 ∧ 0 ≤ pos ∧ 0 ≤ endv ∧ endv ≤ aU8VecLenTyped buf ∧ pos < endv := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not] at hoobf; omega
    have hn : 1 ≤ n ∧ n ≤ 8 := by
      by_cases hout : n < 1 ∨ n > 8
      · have := (hpack_mask_spec n).2 hout; omega
      · omega
    have hm := (hpack_mask_spec n).1 hn
    refine ⟨fun hnxt0 => ?_, fun hbad => by omega⟩
    rw [hpack_get_eq buf pos hok.2.1 (by omega), fmod_pos_eq _ _ (by omega)] at heq
    have hrem : 0 ≤ aU8VecRefTyped buf pos % (hpack_checked_hpack_prefix_mask_typed n + 1) ∧
        aU8VecRefTyped buf pos % (hpack_checked_hpack_prefix_mask_typed n + 1) ≤ hpack_checked_hpack_prefix_mask_typed n := by
      have h1 := Int.emod_nonneg (aU8VecRefTyped buf pos) (by omega : hpack_checked_hpack_prefix_mask_typed n + 1 ≠ 0)
      have h2 := Int.emod_lt_of_pos (aU8VecRefTyped buf pos) (by omega : 0 < hpack_checked_hpack_prefix_mask_typed n + 1)
      omega
    by_cases hlt : aU8VecRefTyped buf pos % (hpack_checked_hpack_prefix_mask_typed n + 1) < hpack_checked_hpack_prefix_mask_typed n
    · simp only [hlt, ↓reduceDIte] at heq; cases heq; omega
    · simp only [hlt, ↓reduceDIte] at heq
      have hr := hpack_read_int_cont_sound 4 buf (pos + 1) endv 0 1 (hpack_checked_hpack_prefix_mask_typed n) val nxt
        (by omega) (by omega) (by decide) (by omega) (by omega) hok.2.2.2.1 (by decide) (by omega) (by omega) heq hnxt0
      omega

/-! ## Section 4: HTTP/2 Frame Header, Padding, Frame Payload Validation & HPACK Dyn-Table Policy -/

private theorem h2_oob_false (buf : List Int) (p e : Int) (h0 : 0 ≤ p) (h1 : p + 9 ≤ e) (h2 : e ≤ aU8VecLenTyped buf) :
    ((((decide (p < 0)) || (decide (e < 0))) || (decide (e > aU8VecLenTyped buf))) || (decide (e - p < 9))) = false := by
  simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega

private theorem read_be16_eq (buf : List Int) (pos : Int)
    (hp0 : 0 ≤ pos) (h2 : pos + 2 ≤ aU8VecLenTyped buf) :
    hpack_checked_read_be16_typed buf pos =
      aU8VecRefTyped buf pos * 256 + aU8VecRefTyped buf (pos + 1) := by
  unfold hpack_checked_read_be16_typed
  simp only [show ((decide (pos ≥ 0)) && (decide (2 ≤ aU8VecLenTyped buf - pos))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  rw [hpack_get_eq buf pos (by omega) (by omega), hpack_get_eq buf (pos + 1) (by omega) (by omega)]

private theorem read_be32_eq (buf : List Int) (pos : Int)
    (hp0 : 0 ≤ pos) (h4 : pos + 4 ≤ aU8VecLenTyped buf) :
    hpack_checked_read_be32_typed buf pos =
      aU8VecRefTyped buf pos * 16777216 + aU8VecRefTyped buf (pos + 1) * 65536 +
        aU8VecRefTyped buf (pos + 2) * 256 + aU8VecRefTyped buf (pos + 3) := by
  unfold hpack_checked_read_be32_typed; dsimp only
  simp only [show ((decide (pos ≥ 0)) && (decide (4 ≤ aU8VecLenTyped buf - pos))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  rw [hpack_get_eq buf pos (by omega) (by omega), hpack_get_eq buf (pos + 1) (by omega) (by omega),
      hpack_get_eq buf (pos + 2) (by omega) (by omega), hpack_get_eq buf (pos + 3) (by omega) (by omega)]

private theorem read_be31_eq (buf : List Int) (pos : Int)
    (hp0 : 0 ≤ pos) (h4 : pos + 4 ≤ aU8VecLenTyped buf) :
    hpack_checked_read_be31_typed buf pos =
      (aU8VecRefTyped buf pos % 128) * 16777216 + aU8VecRefTyped buf (pos + 1) * 65536 +
        aU8VecRefTyped buf (pos + 2) * 256 + aU8VecRefTyped buf (pos + 3) := by
  unfold hpack_checked_read_be31_typed; dsimp only
  simp only [show ((decide (pos ≥ 0)) && (decide (4 ≤ aU8VecLenTyped buf - pos))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  rw [hpack_get_eq buf pos (by omega) (by omega), hpack_get_eq buf (pos + 1) (by omega) (by omega),
      hpack_get_eq buf (pos + 2) (by omega) (by omega), hpack_get_eq buf (pos + 3) (by omega) (by omega),
      fmod_pos_eq _ 128 (by omega)]

theorem h2_frame_hdr_roundtrip (out : List Int) (wp endv plen ftype flags stream_id mfs : Int)
    (hmfs0 : 16384 ≤ mfs) (hmfs1 : mfs ≤ 16777215) (hpl0 : 0 ≤ plen) (hpl1 : plen ≤ mfs)
    (hft0 : 0 ≤ ftype) (hft1 : ftype ≤ 255) (hfl0 : 0 ≤ flags) (hfl1 : flags ≤ 255)
    (hsid0 : 0 ≤ stream_id) (hsid1 : stream_id ≤ 2147483647) (hwp0 : 0 ≤ wp)
    (hfit : wp + 9 ≤ endv) (hend : endv ≤ aU8VecLenTyped out) :
    let w := hpack_checked_h2_write_frame_hdr_typed out wp plen ftype flags stream_id mfs
    aU8VecLenTyped w = aU8VecLenTyped out ∧ aU8VecRefTyped w (wp + 5) < 128 ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + 9 ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
    hpack_checked_h2_read_frame_hdr_typed w wp endv mfs =
      HpackCheckedH2framehdr.hpack_checked_h2framehdr plen ftype flags stream_id (wp + 9) ∧
    hpack_checked_h2_emit_frame_hdr_checked_typed plen ftype flags stream_id mfs =
      ResultResult.result_ok (hpack_checked_h2_write_frame_hdr_typed (aU8VecMakeTyped 9 0) 0 plen ftype flags stream_id mfs) := by
  dsimp only
  let b0 := plen / 65536; let b1 := plen / 256 % 256; let b2 := plen % 256
  let b5 := stream_id / 16777216; let b6 := stream_id / 65536 % 256; let b7 := stream_id / 256 % 256; let b8 := stream_id % 256
  let s0 := aU8VecSetTyped out wp b0; let s1 := aU8VecSetTyped s0 (wp + 1) b1; let s2 := aU8VecSetTyped s1 (wp + 2) b2
  let s3 := aU8VecSetTyped s2 (wp + 3) ftype; let s4 := aU8VecSetTyped s3 (wp + 4) flags; let s5 := aU8VecSetTyped s4 (wp + 5) b5
  let s6 := aU8VecSetTyped s5 (wp + 6) b6; let s7 := aU8VecSetTyped s6 (wp + 7) b7; let s8 := aU8VecSetTyped s7 (wp + 8) b8
  have hmfs_ok : hpack_checked_h2_valid_max_frame_size_p_typed mfs = true := by
    unfold hpack_checked_h2_valid_max_frame_size_p_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  have hw : hpack_checked_h2_write_frame_hdr_typed out wp plen ftype flags stream_id mfs = s8 := by
    unfold hpack_checked_h2_write_frame_hdr_typed
    have hc : (((((((((((!hpack_checked_h2_valid_max_frame_size_p_typed mfs) || (decide (plen < 0))) || (decide (plen > mfs))) ||
                      (decide (ftype < 0))) || (decide (ftype > 255))) || (decide (flags < 0))) || (decide (flags > 255))) ||
                    (decide (stream_id < 0))) || (decide (stream_id > 2147483647))) || (decide (wp < 0))) ||
                   (decide (aU8VecLenTyped out - wp < 9))) = false := by
      rw [hmfs_ok]; simp only [Bool.not_true, Bool.false_or, Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte, fdiv_pos_eq plen 65536 (by omega), fdiv_pos_eq plen 256 (by omega),
               fmod_pos_eq (plen / 256) 256 (by omega), fmod_pos_eq plen 256 (by omega),
               fdiv_pos_eq stream_id 16777216 (by omega), fdiv_pos_eq stream_id 65536 (by omega),
               fmod_pos_eq (stream_id / 65536) 256 (by omega), fdiv_pos_eq stream_id 256 (by omega),
               fmod_pos_eq (stream_id / 256) 256 (by omega), fmod_pos_eq stream_id 256 (by omega)]
    rw [hpack_put_eq _ wp b0 (by omega) (by omega) (by dsimp only [b0]; omega) (by dsimp only [b0]; omega),
        hpack_put_eq _ (wp + 1) b1 (by omega) (by simp only [u8Len_set]; omega) (by dsimp only [b1]; omega) (by dsimp only [b1]; omega),
        hpack_put_eq _ (wp + 2) b2 (by omega) (by simp only [u8Len_set]; omega) (by dsimp only [b2]; omega) (by dsimp only [b2]; omega),
        hpack_put_eq _ (wp + 3) ftype (by omega) (by simp only [u8Len_set]; omega) hft0 hft1,
        hpack_put_eq _ (wp + 4) flags (by omega) (by simp only [u8Len_set]; omega) hfl0 hfl1,
        hpack_put_eq _ (wp + 5) b5 (by omega) (by simp only [u8Len_set]; omega) (by dsimp only [b5]; omega) (by dsimp only [b5]; omega),
        hpack_put_eq _ (wp + 6) b6 (by omega) (by simp only [u8Len_set]; omega) (by dsimp only [b6]; omega) (by dsimp only [b6]; omega),
        hpack_put_eq _ (wp + 7) b7 (by omega) (by simp only [u8Len_set]; omega) (by dsimp only [b7]; omega) (by dsimp only [b7]; omega),
        hpack_put_eq _ (wp + 8) b8 (by omega) (by simp only [u8Len_set]; omega) (by dsimp only [b8]; omega) (by dsimp only [b8]; omega)]
  have hl : aU8VecLenTyped s8 = aU8VecLenTyped out := by simp only [s8, s7, s6, s5, s4, s3, s2, s1, s0, u8Len_set]
  have hr8 : aU8VecRefTyped s8 (wp + 8) = b8 := u8Ref_set_same s7 (wp + 8) b8 (by omega) (by simp only [s7, s6, s5, s4, s3, s2, s1, s0, u8Len_set]; omega) (by dsimp only [b8]; omega) (by dsimp only [b8]; omega)
  have hr7 : aU8VecRefTyped s8 (wp + 7) = b7 := by rw [u8Ref_set_ne s7 (wp + 8) (wp + 7) b8 (by omega) (by omega) (by omega)]; exact u8Ref_set_same s6 (wp + 7) b7 (by omega) (by simp only [s6, s5, s4, s3, s2, s1, s0, u8Len_set]; omega) (by dsimp only [b7]; omega) (by dsimp only [b7]; omega)
  have hr6 : aU8VecRefTyped s8 (wp + 6) = b6 := by simp only [s8, s7]; (repeat rw [u8Ref_set_ne _ _ (wp + 6) _ (by omega) (by omega) (by omega)]); exact u8Ref_set_same s5 (wp + 6) b6 (by omega) (by simp only [s5, s4, s3, s2, s1, s0, u8Len_set]; omega) (by dsimp only [b6]; omega) (by dsimp only [b6]; omega)
  have hr5 : aU8VecRefTyped s8 (wp + 5) = b5 := by simp only [s8, s7, s6]; (repeat rw [u8Ref_set_ne _ _ (wp + 5) _ (by omega) (by omega) (by omega)]); exact u8Ref_set_same s4 (wp + 5) b5 (by omega) (by simp only [s4, s3, s2, s1, s0, u8Len_set]; omega) (by dsimp only [b5]; omega) (by dsimp only [b5]; omega)
  have hr4 : aU8VecRefTyped s8 (wp + 4) = flags := by simp only [s8, s7, s6, s5]; (repeat rw [u8Ref_set_ne _ _ (wp + 4) _ (by omega) (by omega) (by omega)]); exact u8Ref_set_same s3 (wp + 4) flags (by omega) (by simp only [s3, s2, s1, s0, u8Len_set]; omega) hfl0 hfl1
  have hr3 : aU8VecRefTyped s8 (wp + 3) = ftype := by simp only [s8, s7, s6, s5, s4]; (repeat rw [u8Ref_set_ne _ _ (wp + 3) _ (by omega) (by omega) (by omega)]); exact u8Ref_set_same s2 (wp + 3) ftype (by omega) (by simp only [s2, s1, s0, u8Len_set]; omega) hft0 hft1
  have hr2 : aU8VecRefTyped s8 (wp + 2) = b2 := by simp only [s8, s7, s6, s5, s4, s3]; (repeat rw [u8Ref_set_ne _ _ (wp + 2) _ (by omega) (by omega) (by omega)]); exact u8Ref_set_same s1 (wp + 2) b2 (by omega) (by simp only [s1, s0, u8Len_set]; omega) (by dsimp only [b2]; omega) (by dsimp only [b2]; omega)
  have hr1 : aU8VecRefTyped s8 (wp + 1) = b1 := by simp only [s8, s7, s6, s5, s4, s3, s2]; (repeat rw [u8Ref_set_ne _ _ (wp + 1) _ (by omega) (by omega) (by omega)]); exact u8Ref_set_same s0 (wp + 1) b1 (by omega) (by simp only [s0, u8Len_set]; omega) (by dsimp only [b1]; omega) (by dsimp only [b1]; omega)
  have hr0 : aU8VecRefTyped s8 wp = b0 := by simp only [s8, s7, s6, s5, s4, s3, s2, s1]; (repeat rw [u8Ref_set_ne _ _ wp _ (by omega) (by omega) (by omega)]); exact u8Ref_set_same out wp b0 (by omega) (by omega) (by dsimp only [b0]; omega) (by dsimp only [b0]; omega)
  have hout : ∀ j, 0 ≤ j → (j < wp ∨ wp + 9 ≤ j) → aU8VecRefTyped s8 j = aU8VecRefTyped out j := by
    intro j hj ho; simp only [s8, s7, s6, s5, s4, s3, s2, s1, s0]
    repeat rw [u8Ref_set_ne _ _ j _ (by omega) hj (by omega)]
  have hemit : hpack_checked_h2_emit_frame_hdr_checked_typed plen ftype flags stream_id mfs =
      ResultResult.result_ok (hpack_checked_h2_write_frame_hdr_typed (aU8VecMakeTyped 9 0) 0 plen ftype flags stream_id mfs) := by
    unfold hpack_checked_h2_emit_frame_hdr_checked_typed
    have hc : (((((((((!hpack_checked_h2_valid_max_frame_size_p_typed mfs) || (decide (plen < 0))) || (decide (plen > mfs))) ||
                    (decide (ftype < 0))) || (decide (ftype > 255))) || (decide (flags < 0))) || (decide (flags > 255))) ||
                  (decide (stream_id < 0))) || (decide (stream_id > 2147483647))) = false := by
      rw [hmfs_ok]; simp only [Bool.not_true, Bool.false_or, Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
  rw [hw]
  refine ⟨hl, by rw [hr5]; dsimp only [b5]; omega, hout, ?_, hemit⟩
  unfold hpack_checked_h2_read_frame_hdr_typed; dsimp only
  simp only [hmfs_ok, Bool.not_true, h2_oob_false s8 wp endv hwp0 hfit (by rw [hl]; exact hend), Bool.false_eq_true, ↓reduceDIte]
  rw [hpack_get_eq s8 wp (by omega) (by rw [hl]; omega), hpack_get_eq s8 (wp + 1) (by omega) (by rw [hl]; omega),
      hpack_get_eq s8 (wp + 2) (by omega) (by rw [hl]; omega), hpack_get_eq s8 (wp + 3) (by omega) (by rw [hl]; omega),
      hpack_get_eq s8 (wp + 4) (by omega) (by rw [hl]; omega), hpack_get_eq s8 (wp + 5) (by omega) (by rw [hl]; omega),
      hpack_get_eq s8 (wp + 6) (by omega) (by rw [hl]; omega), hpack_get_eq s8 (wp + 7) (by omega) (by rw [hl]; omega),
      hpack_get_eq s8 (wp + 8) (by omega) (by rw [hl]; omega),
      hr0, hr1, hr2, hr3, hr4, hr5, hr6, hr7, hr8, fmod_pos_eq b5 128 (by omega)]
  simp only [show b0 * 65536 + b1 * 256 + b2 = plen by dsimp only [b0, b1, b2]; omega,
             show b5 % 128 * 16777216 + b6 * 65536 + b7 * 256 + b8 = stream_id by dsimp only [b5, b6, b7, b8]; omega,
             show ¬ (plen > mfs) by omega, ↓reduceDIte]

theorem h2_frame_hdr_rejects_invalid (buf : List Int) (pos endv mfs : Int) :
    ((mfs < 16384 ∨ mfs > 16777215) →
      hpack_checked_h2_read_frame_hdr_typed buf pos endv mfs = HpackCheckedH2framehdr.hpack_checked_h2framehdr 0 0 0 0 (-2)) ∧
    (16384 ≤ mfs ∧ mfs ≤ 16777215 ∧ (pos < 0 ∨ endv < 0 ∨ endv > aU8VecLenTyped buf ∨ endv - pos < 9) →
      hpack_checked_h2_read_frame_hdr_typed buf pos endv mfs = HpackCheckedH2framehdr.hpack_checked_h2framehdr 0 0 0 0 (-1)) ∧
    (16384 ≤ mfs ∧ mfs ≤ 16777215 ∧ 0 ≤ pos ∧ pos + 9 ≤ endv ∧ endv ≤ aU8VecLenTyped buf →
      aU8VecRefTyped buf pos * 65536 + aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2) > mfs →
      ∃ ft fl sid, hpack_checked_h2_read_frame_hdr_typed buf pos endv mfs =
        HpackCheckedH2framehdr.hpack_checked_h2framehdr
          (aU8VecRefTyped buf pos * 65536 + aU8VecRefTyped buf (pos + 1) * 256 + aU8VecRefTyped buf (pos + 2)) ft fl sid (-3)) ∧
    (16384 ≤ mfs ∧ mfs ≤ 16777215 ∧ 0 ≤ pos ∧ pos + 9 ≤ endv ∧ endv ≤ aU8VecLenTyped buf →
      ∀ pl ft fl sid nxt,
        hpack_checked_h2_read_frame_hdr_typed buf pos endv mfs = HpackCheckedH2framehdr.hpack_checked_h2framehdr pl ft fl sid nxt →
        0 ≤ sid ∧ sid ≤ 2147483647 ∧
        sid = (aU8VecRefTyped buf (pos + 5) % 128) * 16777216 + aU8VecRefTyped buf (pos + 6) * 65536 +
          aU8VecRefTyped buf (pos + 7) * 256 + aU8VecRefTyped buf (pos + 8)) ∧
    (∀ out wp plen ftype flags stream_id,
      (stream_id < 0 ∨ stream_id > 2147483647) →
      hpack_checked_h2_write_frame_hdr_typed out wp plen ftype flags stream_id mfs = out ∧
      ∃ e, hpack_checked_h2_emit_frame_hdr_checked_typed plen ftype flags stream_id mfs = ResultResult.result_err e) := by
  refine ⟨fun hbad => ?_, fun ⟨hm0, hm1, htr⟩ => ?_, fun ⟨hm0, hm1, hp0, h9, hend⟩ hgt => ?_,
          fun ⟨hm0, hm1, hp0, h9, hend⟩ pl ft fl sid nxt heq => ?_, fun out wp plen ftype flags stream_id hsid => ?_⟩
  · unfold hpack_checked_h2_read_frame_hdr_typed hpack_checked_h2_valid_max_frame_size_p_typed; dsimp only
    simp only [show ((decide (mfs ≥ 16384)) && (decide (mfs ≤ 16777215))) = false by
                 simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega, Bool.not_false, ↓reduceDIte]
  · unfold hpack_checked_h2_read_frame_hdr_typed hpack_checked_h2_valid_max_frame_size_p_typed; dsimp only
    have ho : ((((decide (pos < 0)) || (decide (endv < 0))) || (decide (endv > aU8VecLenTyped buf))) || (decide (endv - pos < 9))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [show ((decide (mfs ≥ 16384)) && (decide (mfs ≤ 16777215))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, Bool.not_true, Bool.false_eq_true, ho, ↓reduceDIte]
  · unfold hpack_checked_h2_read_frame_hdr_typed hpack_checked_h2_valid_max_frame_size_p_typed; dsimp only
    simp only [show ((decide (mfs ≥ 16384)) && (decide (mfs ≤ 16777215))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               Bool.not_true, h2_oob_false buf pos endv hp0 h9 hend, Bool.false_eq_true, ↓reduceDIte]
    rw [hpack_get_eq buf pos (by omega) (by omega), hpack_get_eq buf (pos + 1) (by omega) (by omega),
        hpack_get_eq buf (pos + 2) (by omega) (by omega)]
    simp only [hgt, ↓reduceDIte]; exact ⟨_, _, _, rfl⟩
  · unfold hpack_checked_h2_read_frame_hdr_typed hpack_checked_h2_valid_max_frame_size_p_typed at heq; dsimp only at heq
    simp only [show ((decide (mfs ≥ 16384)) && (decide (mfs ≤ 16777215))) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               Bool.not_true, h2_oob_false buf pos endv hp0 h9 hend, Bool.false_eq_true, ↓reduceDIte] at heq
    rw [hpack_get_eq buf (pos + 5) (by omega) (by omega), hpack_get_eq buf (pos + 6) (by omega) (by omega),
        hpack_get_eq buf (pos + 7) (by omega) (by omega), hpack_get_eq buf (pos + 8) (by omega) (by omega),
        fmod_pos_eq _ 128 (by omega)] at heq
    have hb5 := u8Ref_bounds buf (pos + 5); have hb6 := u8Ref_bounds buf (pos + 6)
    have hb7 := u8Ref_bounds buf (pos + 7); have hb8 := u8Ref_bounds buf (pos + 8)
    split at heq <;> (cases heq; exact ⟨by omega, by omega, rfl⟩)
  · constructor
    · unfold hpack_checked_h2_write_frame_hdr_typed
      have hc : (((((((((((!hpack_checked_h2_valid_max_frame_size_p_typed mfs) || (decide (plen < 0))) || (decide (plen > mfs))) ||
                        (decide (ftype < 0))) || (decide (ftype > 255))) || (decide (flags < 0))) || (decide (flags > 255))) ||
                      (decide (stream_id < 0))) || (decide (stream_id > 2147483647))) || (decide (wp < 0))) ||
                     (decide (aU8VecLenTyped out - wp < 9))) = true := by
        rcases hsid with hlt | hgt
        · simp only [show decide (stream_id < 0) = true from decide_eq_true hlt, Bool.or_true, Bool.true_or]
        · simp only [show decide (stream_id > 2147483647) = true from decide_eq_true hgt, Bool.or_true, Bool.true_or]
      simp only [hc, ↓reduceDIte]
    · unfold hpack_checked_h2_emit_frame_hdr_checked_typed
      have hc : (((((((((!hpack_checked_h2_valid_max_frame_size_p_typed mfs) || (decide (plen < 0))) || (decide (plen > mfs))) ||
                      (decide (ftype < 0))) || (decide (ftype > 255))) || (decide (flags < 0))) || (decide (flags > 255))) ||
                    (decide (stream_id < 0))) || (decide (stream_id > 2147483647))) = true := by
        rcases hsid with hlt | hgt
        · simp only [show decide (stream_id < 0) = true from decide_eq_true hlt, Bool.or_true, Bool.true_or]
        · simp only [show decide (stream_id > 2147483647) = true from decide_eq_true hgt, Bool.or_true, Bool.true_or]
      simp only [hc, ↓reduceDIte]; exact ⟨_, rfl⟩

theorem h2_pad_bounds_safe (buf : List Int) (pos plen flags hdr_extra : Int) :
    (∀ start slen, hpack_checked_h2_unpad_span_typed buf pos plen flags hdr_extra = HpackCheckedH2spanres.hpack_checked_h2spanres start slen 0 →
      0 ≤ pos ∧ 0 ≤ plen ∧ pos + plen ≤ aU8VecLenTyped buf ∧ pos ≤ start ∧ 0 ≤ slen ∧ start + slen ≤ pos + plen ∧
      ((flags / 8) % 2 = 1 → 1 + hdr_extra + aU8VecRefTyped buf pos ≤ plen ∧ start = pos + 1 + hdr_extra ∧ slen = plen - 1 - hdr_extra - aU8VecRefTyped buf pos) ∧
      ((flags / 8) % 2 ≠ 1 → hdr_extra ≤ plen ∧ start = pos + hdr_extra ∧ slen = plen - hdr_extra)) ∧
    (0 ≤ pos ∧ 0 ≤ plen ∧ pos + plen ≤ aU8VecLenTyped buf ∧ 0 ≤ flags ∧ flags ≤ 255 ∧ 0 ≤ hdr_extra ∧
     (flags / 8) % 2 = 1 ∧ 1 + hdr_extra ≤ plen ∧ 1 + hdr_extra + aU8VecRefTyped buf pos > plen →
      hpack_checked_h2_unpad_span_typed buf pos plen flags hdr_extra = HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 1) ∧
    (0 ≤ pos ∧ 0 ≤ plen ∧ pos + plen ≤ aU8VecLenTyped buf ∧ 0 ≤ flags ∧ flags ≤ 255 ∧ 0 ≤ hdr_extra ∧
     plen < (if (flags / 8) % 2 = 1 then 1 else 0) + hdr_extra →
      hpack_checked_h2_unpad_span_typed buf pos plen flags hdr_extra = HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 6) := by
  refine ⟨fun start slen hok => ?_, fun ⟨hp0, hpl0, hfit, hfl0, hfl1, hex0, hpad, hmin, hov⟩ => ?_,
          fun ⟨hp0, hpl0, hfit, hfl0, hfl1, hex0, hshort⟩ => ?_⟩
  · unfold hpack_checked_h2_unpad_span_typed at hok; dsimp only at hok
    by_cases hbad : (((((((decide (pos < 0)) || (decide (plen < 0))) || (decide (pos > aU8VecLenTyped buf))) ||
                        (decide (plen > aU8VecLenTyped buf - pos))) || (decide (flags < 0))) ||
                      (decide (flags > 255))) || (decide (hdr_extra < 0))) = true
    · simp only [hbad, ↓reduceDIte] at hok; cases hok
    · have hbadf := Bool.eq_false_iff.mpr hbad
      simp only [hbadf, Bool.false_eq_true, ↓reduceDIte, fdiv_pos_eq flags 8 (by omega), fmod_pos_eq (flags / 8) 2 (by omega)] at hok
      have harg : 0 ≤ pos ∧ 0 ≤ plen ∧ pos + plen ≤ aU8VecLenTyped buf ∧ 0 ≤ flags ∧ flags ≤ 255 ∧ 0 ≤ hdr_extra := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not] at hbadf; omega
      by_cases hpad : (flags / 8) % 2 = 1
      · simp only [hpad, decide_true, ↓reduceDIte, Bool.not_true, Bool.false_eq_true] at hok
        by_cases hlt : plen < 1 + hdr_extra; · simp only [hlt, ↓reduceDIte] at hok; cases hok
        · simp only [hlt, ↓reduceDIte] at hok; rw [hpack_get_eq buf pos harg.1 (by omega)] at hok
          by_cases hgt : 1 + hdr_extra + aU8VecRefTyped buf pos > plen; · simp only [hgt, ↓reduceDIte] at hok; cases hok
          · simp only [hgt, ↓reduceDIte] at hok; cases hok; have hp0 := u8Ref_nonneg buf pos
            exact ⟨harg.1, harg.2.1, harg.2.2.1, by omega, by omega, by omega, fun _ => by omega, fun h => absurd hpad h⟩
      · simp only [show decide ((flags / 8) % 2 = 1) = false by simp [hpad], Bool.false_eq_true, Bool.not_false, ↓reduceDIte] at hok
        by_cases hlt : plen < 0 + hdr_extra; · simp only [hlt, ↓reduceDIte] at hok; cases hok
        · simp only [hlt, ↓reduceDIte] at hok; cases hok
          exact ⟨harg.1, harg.2.1, harg.2.2.1, by omega, by omega, by omega, fun hp => absurd hp hpad, fun _ => by omega⟩
  · unfold hpack_checked_h2_unpad_span_typed; dsimp only
    have hok : (((((((decide (pos < 0)) || (decide (plen < 0))) || (decide (pos > aU8VecLenTyped buf))) ||
                    (decide (plen > aU8VecLenTyped buf - pos))) || (decide (flags < 0))) ||
                  (decide (flags > 255))) || (decide (hdr_extra < 0))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hok, Bool.false_eq_true, ↓reduceDIte, fdiv_pos_eq flags 8 (by omega), fmod_pos_eq (flags / 8) 2 (by omega),
               hpad, decide_true, Bool.not_true, show ¬ (plen < 1 + hdr_extra) by omega]
    rw [hpack_get_eq buf pos hp0 (by omega)]; simp only [hov, ↓reduceDIte]
  · unfold hpack_checked_h2_unpad_span_typed; dsimp only
    have hok : (((((((decide (pos < 0)) || (decide (plen < 0))) || (decide (pos > aU8VecLenTyped buf))) ||
                    (decide (plen > aU8VecLenTyped buf - pos))) || (decide (flags < 0))) ||
                  (decide (flags > 255))) || (decide (hdr_extra < 0))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hok, Bool.false_eq_true, ↓reduceDIte, fdiv_pos_eq flags 8 (by omega), fmod_pos_eq (flags / 8) 2 (by omega)]
    by_cases hpad : (flags / 8) % 2 = 1
    · simp only [hpad, ↓reduceIte] at hshort
      simp only [hpad, decide_true, hshort, ↓reduceDIte]
    · simp only [hpad, ↓reduceIte] at hshort
      simp only [show decide ((flags / 8) % 2 = 1) = false by simp [hpad], Bool.false_eq_true, hshort, ↓reduceDIte]

theorem h2_settings_valid_sound (buf : List Int) (pos plen : Int) :
    (∀ id v,
      (id = 2 → hpack_checked_h2_setting_val_err_typed 2 v = if 0 ≤ v ∧ v ≤ 1 then 0 else 1) ∧
      (id = 4 → hpack_checked_h2_setting_val_err_typed 4 v = if 0 ≤ v ∧ v ≤ 2147483647 then 0 else 3) ∧
      (id = 5 → hpack_checked_h2_setting_val_err_typed 5 v = if 16384 ≤ v ∧ v ≤ 16777215 then 0 else 1) ∧
      (id = 8 → hpack_checked_h2_setting_val_err_typed 8 v = if 0 ≤ v ∧ v ≤ 1 then 0 else 1) ∧
      (id = 9 → hpack_checked_h2_setting_val_err_typed 9 v = if 0 ≤ v ∧ v ≤ 1 then 0 else 1) ∧
      (id ≠ 2 ∧ id ≠ 4 ∧ id ≠ 5 ∧ id ≠ 8 ∧ id ≠ 9 → hpack_checked_h2_setting_val_err_typed id v = 0)) ∧
    (∀ (h : 0 ≤ pos ∧ 0 ≤ plen ∧ pos + plen ≤ aU8VecLenTyped buf ∧ plen % 6 = 0),
      let serr := hpack_checked_h2_validate_settings_loop_typed buf pos (pos + plen) ⟨h.1, by omega⟩
      let entryErr := fun (j : Int) =>
        hpack_checked_h2_setting_val_err_typed
          (aU8VecRefTyped buf (pos + 6 * j) * 256 + aU8VecRefTyped buf (pos + 6 * j + 1))
          (aU8VecRefTyped buf (pos + 6 * j + 2) * 16777216 + aU8VecRefTyped buf (pos + 6 * j + 3) * 65536 +
            aU8VecRefTyped buf (pos + 6 * j + 4) * 256 + aU8VecRefTyped buf (pos + 6 * j + 5))
      (serr = 0 ∨ serr = 1 ∨ serr = 3) ∧
      (serr = 0 ↔ ∀ j : Int, 0 ≤ j → 6 * j + 6 ≤ plen → entryErr j = 0) ∧
      (∀ j : Int, 0 ≤ j → 6 * j + 6 ≤ plen →
        (∀ i : Int, 0 ≤ i → i < j → entryErr i = 0) →
        entryErr j ≠ 0 →
        serr = entryErr j)) := by
  have h2_setting_val_err_spec : ∀ id v,
      (hpack_checked_h2_setting_val_err_typed id v = 0 ∨
       hpack_checked_h2_setting_val_err_typed id v = 1 ∨
       hpack_checked_h2_setting_val_err_typed id v = 3) ∧
      (id = 2 → hpack_checked_h2_setting_val_err_typed 2 v = if 0 ≤ v ∧ v ≤ 1 then 0 else 1) ∧
      (id = 4 → hpack_checked_h2_setting_val_err_typed 4 v = if 0 ≤ v ∧ v ≤ 2147483647 then 0 else 3) ∧
      (id = 5 → hpack_checked_h2_setting_val_err_typed 5 v = if 16384 ≤ v ∧ v ≤ 16777215 then 0 else 1) ∧
      (id = 8 → hpack_checked_h2_setting_val_err_typed 8 v = if 0 ≤ v ∧ v ≤ 1 then 0 else 1) ∧
      (id = 9 → hpack_checked_h2_setting_val_err_typed 9 v = if 0 ≤ v ∧ v ≤ 1 then 0 else 1) ∧
      (id ≠ 2 ∧ id ≠ 4 ∧ id ≠ 5 ∧ id ≠ 8 ∧ id ≠ 9 → hpack_checked_h2_setting_val_err_typed id v = 0) := by
    intro id v; refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    · unfold hpack_checked_h2_setting_val_err_typed; repeat (first | split | omega)
    · intro _; unfold hpack_checked_h2_setting_val_err_typed
      by_cases h : 0 ≤ v ∧ v ≤ 1
      · simp only [h, and_self, ↓reduceIte, decide_true, Bool.true_and,
                   show ((decide (v < 0)) || (decide (v > 1))) = false by
                     simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                   show decide ((2 : Int) = 4) = false by decide,
                   show decide ((2 : Int) = 5) = false by decide,
                   show decide ((2 : Int) = 8) = false by decide,
                   show decide ((2 : Int) = 9) = false by decide,
                   Bool.false_and, Bool.false_eq_true, ↓reduceDIte]
      · simp only [h, ↓reduceIte, decide_true, Bool.true_and,
                   show ((decide (v < 0)) || (decide (v > 1))) = true by
                     simp only [Bool.or_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
    · intro _; unfold hpack_checked_h2_setting_val_err_typed
      by_cases h : 0 ≤ v ∧ v ≤ 2147483647
      · simp only [h, and_self, ↓reduceIte, decide_true, Bool.true_and,
                   show decide ((4 : Int) = 2) = false by decide,
                   show ((decide (v < 0)) || (decide (v > 2147483647))) = false by
                     simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                   show decide ((4 : Int) = 5) = false by decide,
                   show decide ((4 : Int) = 8) = false by decide,
                   show decide ((4 : Int) = 9) = false by decide,
                   Bool.false_and, Bool.false_eq_true, ↓reduceDIte]
      · simp only [h, ↓reduceIte, decide_true, Bool.true_and,
                   show decide ((4 : Int) = 2) = false by decide, Bool.false_and, Bool.false_eq_true,
                   show ((decide (v < 0)) || (decide (v > 2147483647))) = true by
                     simp only [Bool.or_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
    · intro _; unfold hpack_checked_h2_setting_val_err_typed
      by_cases h : 16384 ≤ v ∧ v ≤ 16777215
      · simp only [h, and_self, ↓reduceIte, decide_true, Bool.true_and,
                   show decide ((5 : Int) = 2) = false by decide,
                   show decide ((5 : Int) = 4) = false by decide,
                   show ((decide (v < 16384)) || (decide (v > 16777215))) = false by
                     simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                   show decide ((5 : Int) = 8) = false by decide,
                   show decide ((5 : Int) = 9) = false by decide,
                   Bool.false_and, Bool.false_eq_true, ↓reduceDIte]
      · simp only [h, ↓reduceIte, decide_true, Bool.true_and,
                   show decide ((5 : Int) = 2) = false by decide,
                   show decide ((5 : Int) = 4) = false by decide, Bool.false_and, Bool.false_eq_true,
                   show ((decide (v < 16384)) || (decide (v > 16777215))) = true by
                     simp only [Bool.or_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
    · intro _; unfold hpack_checked_h2_setting_val_err_typed
      by_cases h : 0 ≤ v ∧ v ≤ 1
      · simp only [h, and_self, ↓reduceIte, decide_true, Bool.true_and,
                   show decide ((8 : Int) = 2) = false by decide,
                   show decide ((8 : Int) = 4) = false by decide,
                   show decide ((8 : Int) = 5) = false by decide,
                   show ((decide (v < 0)) || (decide (v > 1))) = false by
                     simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                   show decide ((8 : Int) = 9) = false by decide,
                   Bool.false_and, Bool.false_eq_true, ↓reduceDIte]
      · simp only [h, ↓reduceIte, decide_true, Bool.true_and,
                   show decide ((8 : Int) = 2) = false by decide,
                   show decide ((8 : Int) = 4) = false by decide,
                   show decide ((8 : Int) = 5) = false by decide, Bool.false_and, Bool.false_eq_true,
                   show ((decide (v < 0)) || (decide (v > 1))) = true by
                     simp only [Bool.or_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
    · intro _; unfold hpack_checked_h2_setting_val_err_typed
      by_cases h : 0 ≤ v ∧ v ≤ 1
      · simp only [h, and_self, ↓reduceIte, decide_true, Bool.true_and,
                   show decide ((9 : Int) = 2) = false by decide,
                   show decide ((9 : Int) = 4) = false by decide,
                   show decide ((9 : Int) = 5) = false by decide,
                   show decide ((9 : Int) = 8) = false by decide,
                   show ((decide (v < 0)) || (decide (v > 1))) = false by
                     simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                   Bool.false_and, Bool.false_eq_true, ↓reduceDIte]
      · simp only [h, ↓reduceIte, decide_true, Bool.true_and,
                   show decide ((9 : Int) = 2) = false by decide,
                   show decide ((9 : Int) = 4) = false by decide,
                   show decide ((9 : Int) = 5) = false by decide,
                   show decide ((9 : Int) = 8) = false by decide, Bool.false_and, Bool.false_eq_true,
                   show ((decide (v < 0)) || (decide (v > 1))) = true by
                     simp only [Bool.or_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
    · intro ⟨h2, h4, h5, h8, h9⟩; unfold hpack_checked_h2_setting_val_err_typed
      simp only [show decide (id = 2) = false by simp [h2], show decide (id = 4) = false by simp [h4],
                 show decide (id = 5) = false by simp [h5], show decide (id = 8) = false by simp [h8],
                 show decide (id = 9) = false by simp [h9], Bool.false_and, Bool.false_eq_true, ↓reduceDIte]
  have h2_validate_settings_loop_spec_aux : ∀ (k : Nat) (buf : List Int) (p endv : Int) (_hr : p ≥ 0 ∧ p ≤ endv),
      endv - p = 6 * (k : Int) → endv ≤ aU8VecLenTyped buf →
      let serr := hpack_checked_h2_validate_settings_loop_typed buf p endv _hr
      let entryErr := fun (j : Int) =>
        hpack_checked_h2_setting_val_err_typed
          (aU8VecRefTyped buf (p + 6 * j) * 256 + aU8VecRefTyped buf (p + 6 * j + 1))
          (aU8VecRefTyped buf (p + 6 * j + 2) * 16777216 + aU8VecRefTyped buf (p + 6 * j + 3) * 65536 +
            aU8VecRefTyped buf (p + 6 * j + 4) * 256 + aU8VecRefTyped buf (p + 6 * j + 5))
      (serr = 0 ∨ serr = 1 ∨ serr = 3) ∧
      (serr = 0 ↔ ∀ j : Int, 0 ≤ j → j < (k : Int) → entryErr j = 0) ∧
      (∀ j : Int, 0 ≤ j → j < (k : Int) →
        (∀ i : Int, 0 ≤ i → i < j → entryErr i = 0) →
        entryErr j ≠ 0 →
        serr = entryErr j) := by
    intro k; induction k with
    | zero =>
      intro buf p endv hr hspan _
      dsimp only; rw [hpack_checked_h2_validate_settings_loop_typed]
      simp only [show p ≥ endv by omega, ↓reduceDIte]
      exact ⟨Or.inl trivial, ⟨fun _ j hj0 hj1 => by omega, fun _ => trivial⟩, fun j hj0 hj1 => by omega⟩
    | succ k ih =>
      intro buf p endv hr hspan hend
      dsimp only; rw [hpack_checked_h2_validate_settings_loop_typed]
      simp only [show ¬ (p ≥ endv) by omega, show ¬ (6 > endv - p) by omega, ↓reduceDIte]
      rw [read_be16_eq buf p hr.1 (by omega), read_be32_eq buf (p + 2) (by omega) (by omega)]
      simp only [show p + 2 + 1 = p + 3 by omega, show p + 2 + 2 = p + 4 by omega, show p + 2 + 3 = p + 5 by omega]
      let e0 := hpack_checked_h2_setting_val_err_typed
        (aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1))
        (aU8VecRefTyped buf (p + 2) * 16777216 + aU8VecRefTyped buf (p + 3) * 65536 +
          aU8VecRefTyped buf (p + 4) * 256 + aU8VecRefTyped buf (p + 5))
      have he0_rng := (h2_setting_val_err_spec
        (aU8VecRefTyped buf p * 256 + aU8VecRefTyped buf (p + 1))
        (aU8VecRefTyped buf (p + 2) * 16777216 + aU8VecRefTyped buf (p + 3) * 65536 +
          aU8VecRefTyped buf (p + 4) * 256 + aU8VecRefTyped buf (p + 5))).1
      by_cases hgt : e0 > 0
      · simp only [e0, hgt, ↓reduceDIte]
        refine ⟨he0_rng, ⟨fun h0 => by omega, fun hall => ?_⟩, fun j hj0 hj1 hprev hne => ?_⟩
        · have h0 := hall 0 (by omega) (by omega)
          simp only [Int.mul_zero, Int.add_zero] at h0
          dsimp only [e0] at hgt; omega
        · by_cases hj : j = 0
          · subst hj; simp only [Int.mul_zero, Int.add_zero]
          · have h0 := hprev 0 (by omega) (by omega)
            simp only [Int.mul_zero, Int.add_zero] at h0
            dsimp only [e0] at hgt; omega
      · simp only [e0, hgt, ↓reduceDIte]
        have he0_zero : e0 = 0 := by rcases he0_rng with h | h | h <;> omega
        have hrec := ih buf (p + 6) endv (by omega) (by omega) hend
        dsimp only at hrec
        refine ⟨hrec.1, ⟨fun hok j hj0 hj1 => ?_, fun hall => ?_⟩, fun j hj0 hj1 hprev hne => ?_⟩
        · by_cases hj : j = 0
          · subst hj; simp only [Int.mul_zero, Int.add_zero]; exact he0_zero
          · have hrj := hrec.2.1.1 hok (j - 1) (by omega) (by omega)
            simp only [show p + 6 + 6 * (j - 1) = p + 6 * j by omega] at hrj
            exact hrj
        · apply hrec.2.1.2; intro j hj0 hj1
          have h := hall (j + 1) (by omega) (by omega)
          simp only [show p + 6 * (j + 1) = p + 6 + 6 * j by omega] at h
          exact h
        · by_cases hj : j = 0
          · subst hj; simp only [Int.mul_zero, Int.add_zero] at hne; exact absurd he0_zero hne
          · have hrj := hrec.2.2 (j - 1) (by omega) (by omega)
              (fun i hi0 hi1 => by
                have hi := hprev (i + 1) (by omega) (by omega)
                simp only [show p + 6 * (i + 1) = p + 6 + 6 * i by omega] at hi
                exact hi)
              (by simp only [show p + 6 + 6 * (j - 1) = p + 6 * j by omega]; exact hne)
            simp only [show p + 6 + 6 * (j - 1) = p + 6 * j by omega] at hrj
            exact hrj
  refine ⟨fun id v => (h2_setting_val_err_spec id v).2, fun h => ?_⟩
  have haux := h2_validate_settings_loop_spec_aux (plen / 6).toNat buf pos (pos + plen) ⟨h.1, by omega⟩ (by omega) h.2.2.1
  dsimp only at haux ⊢
  refine ⟨haux.1,
          ⟨fun h0 j hj0 hj1 => haux.2.1.1 h0 j hj0 (by omega), fun hall => haux.2.1.2 (fun j hj0 hj1 => hall j hj0 (by omega))⟩,
          fun j hj0 hj1 hprev hne => haux.2.2 j hj0 (by omega) hprev hne⟩

theorem h2_validate_frame_payload_sound (buf : List Int) (pos plen ftype flags stream_id : Int) :
    (∀ start slen,
      hpack_checked_h2_validate_frame_payload_typed buf pos plen ftype flags stream_id =
        HpackCheckedH2spanres.hpack_checked_h2spanres start slen 0 →
      0 ≤ pos ∧ 0 ≤ plen ∧ pos + plen ≤ aU8VecLenTyped buf ∧ 0 ≤ ftype ∧ ftype ≤ 255 ∧
      0 ≤ flags ∧ flags ≤ 255 ∧ 0 ≤ stream_id ∧ stream_id ≤ 2147483647 ∧
      pos ≤ start ∧ 0 ≤ slen ∧ start + slen ≤ pos + plen) ∧
    (∀ (hvalid : 0 ≤ pos ∧ 0 ≤ plen ∧ pos + plen ≤ aU8VecLenTyped buf ∧
        0 ≤ flags ∧ flags ≤ 255 ∧ 0 ≤ stream_id ∧ stream_id ≤ 2147483647),
      (((ftype = 0 ∨ ftype = 1 ∨ ftype = 2 ∨ ftype = 3 ∨ ftype = 5 ∨ ftype = 9) ∧ stream_id = 0) →
        hpack_checked_h2_validate_frame_payload_typed buf pos plen ftype flags stream_id = HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 1) ∧
      (((ftype = 4 ∨ ftype = 6 ∨ ftype = 7) ∧ stream_id ≠ 0) →
        hpack_checked_h2_validate_frame_payload_typed buf pos plen ftype flags stream_id = HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 1) ∧
      (ftype = 0 ∧ stream_id ≠ 0 →
        hpack_checked_h2_validate_frame_payload_typed buf pos plen 0 flags stream_id = hpack_checked_h2_unpad_span_typed buf pos plen flags 0) ∧
      (ftype = 1 ∧ stream_id ≠ 0 →
        hpack_checked_h2_validate_frame_payload_typed buf pos plen 1 flags stream_id =
          hpack_checked_h2_unpad_span_typed buf pos plen flags (if (flags / 32) % 2 = 1 then 5 else 0)) ∧
      (ftype = 2 ∧ stream_id ≠ 0 →
        (plen ≠ 5 → hpack_checked_h2_validate_frame_payload_typed buf pos plen 2 flags stream_id = HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 6) ∧
        (plen = 5 →
          let dep := (aU8VecRefTyped buf pos % 128) * 16777216 + aU8VecRefTyped buf (pos + 1) * 65536 +
            aU8VecRefTyped buf (pos + 2) * 256 + aU8VecRefTyped buf (pos + 3)
          (dep = stream_id → hpack_checked_h2_validate_frame_payload_typed buf pos plen 2 flags stream_id = HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 1) ∧
          (dep ≠ stream_id → hpack_checked_h2_validate_frame_payload_typed buf pos plen 2 flags stream_id = HpackCheckedH2spanres.hpack_checked_h2spanres pos 5 0))) ∧
      (ftype = 4 ∧ stream_id = 0 →
        (flags % 2 = 1 →
          (plen = 0 → hpack_checked_h2_validate_frame_payload_typed buf pos plen 4 flags 0 = HpackCheckedH2spanres.hpack_checked_h2spanres pos 0 0) ∧
          (plen ≠ 0 → hpack_checked_h2_validate_frame_payload_typed buf pos plen 4 flags 0 = HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 6)) ∧
        (flags % 2 ≠ 1 →
          (plen % 6 ≠ 0 → hpack_checked_h2_validate_frame_payload_typed buf pos plen 4 flags 0 = HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 6) ∧
          (plen % 6 = 0 →
            let serr := hpack_checked_h2_validate_settings_loop_typed buf pos (pos + plen) ⟨hvalid.1, by omega⟩
            (serr = 0 → hpack_checked_h2_validate_frame_payload_typed buf pos plen 4 flags 0 = HpackCheckedH2spanres.hpack_checked_h2spanres pos plen 0) ∧
            (serr > 0 → hpack_checked_h2_validate_frame_payload_typed buf pos plen 4 flags 0 = HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 serr)))) ∧
      (ftype = 5 ∧ stream_id ≠ 0 →
        let p_off := if (flags / 8) % 2 = 1 then pos + 1 else pos
        let prom := (aU8VecRefTyped buf p_off % 128) * 16777216 + aU8VecRefTyped buf (p_off + 1) * 65536 +
          aU8VecRefTyped buf (p_off + 2) * 256 + aU8VecRefTyped buf (p_off + 3)
        hpack_checked_h2_validate_frame_payload_typed buf pos plen 5 flags stream_id =
          match hpack_checked_h2_unpad_span_typed buf pos plen flags 4 with
          | .hpack_checked_h2spanres s l e =>
            if e ≠ 0 then HpackCheckedH2spanres.hpack_checked_h2spanres s l e
            else if prom = 0 ∨ prom % 2 = 1 then HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 1
            else HpackCheckedH2spanres.hpack_checked_h2spanres s l 0) ∧
      (ftype = 8 →
        (plen ≠ 4 → hpack_checked_h2_validate_frame_payload_typed buf pos plen 8 flags stream_id = HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 6) ∧
        (plen = 4 →
          let inc := (aU8VecRefTyped buf pos % 128) * 16777216 + aU8VecRefTyped buf (pos + 1) * 65536 +
            aU8VecRefTyped buf (pos + 2) * 256 + aU8VecRefTyped buf (pos + 3)
          (inc = 0 → hpack_checked_h2_validate_frame_payload_typed buf pos plen 8 flags stream_id = HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 1) ∧
          (inc ≠ 0 → hpack_checked_h2_validate_frame_payload_typed buf pos plen 8 flags stream_id = HpackCheckedH2spanres.hpack_checked_h2spanres pos 4 0)))) := by
  have h2_validate_frame_payload_unfold : ∀ (buf : List Int) (pos plen ftype flags stream_id : Int)
      (hp0 : 0 ≤ pos) (hpl0 : 0 ≤ plen) (hfit : pos + plen ≤ aU8VecLenTyped buf)
      (hft0 : 0 ≤ ftype) (hft1 : ftype ≤ 255) (hfl0 : 0 ≤ flags) (hfl1 : flags ≤ 255)
      (hsid0 : 0 ≤ stream_id) (hsid1 : stream_id ≤ 2147483647),
      hpack_checked_h2_validate_frame_payload_typed buf pos plen ftype flags stream_id =
        if ftype = 0 then
          if stream_id = 0 then HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 1
          else hpack_checked_h2_unpad_span_typed buf pos plen flags 0
        else if ftype = 1 then
          if stream_id = 0 then HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 1
          else hpack_checked_h2_unpad_span_typed buf pos plen flags (if (flags / 32) % 2 = 1 then 5 else 0)
        else if ftype = 2 then
          if stream_id = 0 then HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 1
          else if plen ≠ 5 then HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 6
          else if hpack_checked_read_be31_typed buf pos = stream_id then HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 1
          else HpackCheckedH2spanres.hpack_checked_h2spanres pos 5 0
        else if ftype = 3 then
          if stream_id = 0 then HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 1
          else if plen = 4 then HpackCheckedH2spanres.hpack_checked_h2spanres pos 4 0
          else HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 6
        else if ftype = 4 then
          if stream_id ≠ 0 then HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 1
          else if flags % 2 = 1 then
            if plen = 0 then HpackCheckedH2spanres.hpack_checked_h2spanres pos 0 0
            else HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 6
          else if plen % 6 ≠ 0 then HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 6
          else
            let serr := hpack_checked_h2_validate_settings_loop_typed buf pos (pos + plen) ⟨hp0, by omega⟩
            if serr > 0 then HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 serr
            else HpackCheckedH2spanres.hpack_checked_h2spanres pos plen 0
        else if ftype = 5 then
          if stream_id = 0 then HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 1
          else match hpack_checked_h2_unpad_span_typed buf pos plen flags 4 with
            | .hpack_checked_h2spanres s0 l0 e0 =>
              if e0 ≠ 0 then HpackCheckedH2spanres.hpack_checked_h2spanres s0 l0 e0
              else
                let prom := hpack_checked_read_be31_typed buf (if (flags / 8) % 2 = 1 then pos + 1 else pos)
                if prom = 0 ∨ prom % 2 = 1 then HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 1
                else HpackCheckedH2spanres.hpack_checked_h2spanres s0 l0 0
        else if ftype = 6 then
          if stream_id ≠ 0 then HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 1
          else if plen = 8 then HpackCheckedH2spanres.hpack_checked_h2spanres pos 8 0
          else HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 6
        else if ftype = 7 then
          if stream_id ≠ 0 then HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 1
          else if plen < 8 then HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 6
          else HpackCheckedH2spanres.hpack_checked_h2spanres (pos + 8) (plen - 8) 0
        else if ftype = 8 then
          if plen ≠ 4 then HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 6
          else if hpack_checked_read_be31_typed buf pos = 0 then HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 1
          else HpackCheckedH2spanres.hpack_checked_h2spanres pos 4 0
        else if ftype = 9 then
          if stream_id = 0 then HpackCheckedH2spanres.hpack_checked_h2spanres (-1) 0 1
          else HpackCheckedH2spanres.hpack_checked_h2spanres pos plen 0
        else HpackCheckedH2spanres.hpack_checked_h2spanres pos plen 0 := by
    intro buf pos plen ftype flags stream_id hp0 hpl0 hfit hft0 hft1 hfl0 hfl1 hsid0 hsid1
    have hnb : ¬ ((((((((((decide (pos < 0)) || (decide (plen < 0))) || (decide (pos > aU8VecLenTyped buf))) ||
                          (decide (plen > aU8VecLenTyped buf - pos))) || (decide (ftype < 0))) || (decide (ftype > 255))) ||
                        (decide (flags < 0))) || (decide (flags > 255))) || (decide (stream_id < 0))) ||
                      (decide (stream_id > 2147483647))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    unfold hpack_checked_h2_validate_frame_payload_typed; dsimp only
    rw [dite_eq_right (fun h => absurd h hnb)]
    by_cases h0 : ftype = 0
    · simp only [h0, ↓reduceDIte, ↓reduceIte, dite_eq_ite]
    · simp only [h0, ↓reduceDIte, ↓reduceIte]
      by_cases h1 : ftype = 1
      · simp only [h1, ↓reduceDIte, ↓reduceIte, fdiv_pos_eq flags 32 (by omega), fmod_pos_eq (flags / 32) 2 (by omega), dite_eq_ite]
      · simp only [h1, ↓reduceDIte, ↓reduceIte]
        by_cases h2 : ftype = 2
        · simp only [h2, ↓reduceDIte, ↓reduceIte]
          by_cases hs : stream_id = 0; · simp [hs]
          · simp only [hs, ↓reduceDIte, ↓reduceIte]
            by_cases hp5 : plen = 5 <;> simp [hp5]
        · simp only [h2, ↓reduceDIte, ↓reduceIte]
          by_cases h3 : ftype = 3
          · simp only [h3, ↓reduceDIte, ↓reduceIte, dite_eq_ite]
          · simp only [h3, ↓reduceDIte, ↓reduceIte]
            by_cases h4 : ftype = 4
            · simp only [h4, ↓reduceDIte, ↓reduceIte]
              by_cases hs : stream_id = 0
              · simp only [hs, decide_true, Bool.not_true, Bool.false_eq_true, ne_eq, not_true_eq_false, ↓reduceDIte, ↓reduceIte,
                           fmod_pos_eq flags 2 (by omega), fmod_pos_eq plen 6 (by omega)]
                by_cases hf : flags % 2 = 1
                · simp only [hf, ↓reduceDIte, ↓reduceIte, dite_eq_ite]
                · simp only [hf, ↓reduceDIte, ↓reduceIte]
                  by_cases hm : plen % 6 = 0
                  · simp only [hm, decide_true, Bool.not_true, Bool.false_eq_true, ne_eq, not_true_eq_false, ↓reduceDIte, ↓reduceIte]
                    by_cases hgt : hpack_checked_h2_validate_settings_loop_typed buf pos (pos + plen) ⟨hp0, by omega⟩ > 0
                    · simp only [hgt, ↓reduceDIte, ↓reduceIte]
                    · simp only [hgt, ↓reduceDIte, ↓reduceIte]
                  · simp only [hm, decide_false, Bool.not_false, ne_eq, not_false_eq_true, ↓reduceDIte, ↓reduceIte]
              · simp only [hs, decide_false, Bool.not_false, ne_eq, not_false_eq_true, ↓reduceDIte, ↓reduceIte]
            · simp only [h4, ↓reduceDIte, ↓reduceIte]
              by_cases h5 : ftype = 5
              · simp only [h5, ↓reduceDIte, ↓reduceIte]
                by_cases hs : stream_id = 0
                · simp only [hs, ↓reduceDIte, ↓reduceIte]
                · simp only [hs, ↓reduceDIte, ↓reduceIte, fdiv_pos_eq flags 8 (by omega), fmod_pos_eq (flags / 8) 2 (by omega), Int.add_zero]
                  cases hup : hpack_checked_h2_unpad_span_typed buf pos plen flags 4 with
                  | hpack_checked_h2spanres s0 l0 e0 =>
                    dsimp only
                    by_cases he : e0 = 0
                    · simp only [he, decide_true, Bool.not_true, Bool.false_eq_true, ne_eq, not_true_eq_false, ↓reduceDIte, ↓reduceIte,
                                 fmod_pos_eq _ 2 (by omega), Bool.or_eq_true, decide_eq_true_eq, dite_eq_ite]
                    · simp only [he, decide_false, Bool.not_false, ne_eq, not_false_eq_true, ↓reduceDIte, ↓reduceIte]
              · simp only [h5, ↓reduceDIte, ↓reduceIte]
                by_cases h6 : ftype = 6
                · simp only [h6, ↓reduceDIte, ↓reduceIte]
                  by_cases hs : stream_id = 0 <;> simp [hs]
                · simp only [h6, ↓reduceDIte, ↓reduceIte]
                  by_cases h7 : ftype = 7
                  · simp only [h7, ↓reduceDIte, ↓reduceIte]
                    by_cases hs : stream_id = 0 <;> simp [hs]
                  · simp only [h7, ↓reduceDIte, ↓reduceIte]
                    by_cases h8 : ftype = 8
                    · simp only [h8, ↓reduceDIte, ↓reduceIte]
                      by_cases hp4 : plen = 4 <;> simp [hp4]
                    · simp only [h8, ↓reduceDIte, ↓reduceIte]
                      by_cases h9 : ftype = 9 <;> simp [h9]
  refine ⟨fun start slen hok => ?_, fun hvalid => ?_⟩
  · have harg : 0 ≤ pos ∧ 0 ≤ plen ∧ pos + plen ≤ aU8VecLenTyped buf ∧ 0 ≤ ftype ∧ ftype ≤ 255 ∧
        0 ≤ flags ∧ flags ≤ 255 ∧ 0 ≤ stream_id ∧ stream_id ≤ 2147483647 := by
      unfold hpack_checked_h2_validate_frame_payload_typed at hok; dsimp only at hok
      by_cases hbad : ((((((((((decide (pos < 0)) || (decide (plen < 0))) || (decide (pos > aU8VecLenTyped buf))) ||
                              (decide (plen > aU8VecLenTyped buf - pos))) || (decide (ftype < 0))) || (decide (ftype > 255))) ||
                            (decide (flags < 0))) || (decide (flags > 255))) || (decide (stream_id < 0))) ||
                          (decide (stream_id > 2147483647))) = true
      · rw [dite_eq_left hbad] at hok; cases hok
      · simp only [Bool.or_eq_true, decide_eq_true_eq] at hbad; omega
    rw [h2_validate_frame_payload_unfold buf pos plen ftype flags stream_id
          harg.1 harg.2.1 harg.2.2.1 harg.2.2.2.1 harg.2.2.2.2.1 harg.2.2.2.2.2.1
          harg.2.2.2.2.2.2.1 harg.2.2.2.2.2.2.2.1 harg.2.2.2.2.2.2.2.2] at hok
    by_cases h0 : ftype = 0
    · simp only [h0, ↓reduceIte] at hok
      by_cases hs : stream_id = 0; · simp only [hs, ↓reduceIte] at hok; cases hok
      · simp only [hs, ↓reduceIte] at hok
        have hu := (h2_pad_bounds_safe buf pos plen flags 0).1 start slen hok; omega
    · simp only [h0, ↓reduceIte] at hok
      by_cases h1 : ftype = 1
      · simp only [h1, ↓reduceIte] at hok
        by_cases hs : stream_id = 0; · simp only [hs, ↓reduceIte] at hok; cases hok
        · simp only [hs, ↓reduceIte] at hok
          have hu := (h2_pad_bounds_safe buf pos plen flags _).1 start slen hok; omega
      · simp only [h1, ↓reduceIte] at hok
        by_cases h2 : ftype = 2
        · simp only [h2, ↓reduceIte] at hok
          by_cases hs : stream_id = 0; · simp only [hs, ↓reduceIte] at hok; cases hok
          · simp only [hs, ↓reduceIte] at hok
            by_cases hp5 : plen = 5
            · simp only [hp5, ne_eq, not_true_eq_false, ↓reduceIte] at hok
              by_cases hd : hpack_checked_read_be31_typed buf pos = stream_id
              · simp only [hd, ↓reduceIte] at hok; cases hok
              · simp only [hd, ↓reduceIte] at hok; cases hok; omega
            · simp only [hp5, ne_eq, not_false_eq_true, ↓reduceIte] at hok; cases hok
        · simp only [h2, ↓reduceIte] at hok
          by_cases h3 : ftype = 3
          · simp only [h3, ↓reduceIte] at hok
            by_cases hs : stream_id = 0; · simp only [hs, ↓reduceIte] at hok; cases hok
            · simp only [hs, ↓reduceIte] at hok
              by_cases hp4 : plen = 4 <;> (simp only [hp4, ↓reduceIte] at hok; cases hok <;> omega)
          · simp only [h3, ↓reduceIte] at hok
            by_cases h4 : ftype = 4
            · simp only [h4, ↓reduceIte] at hok
              by_cases hs : stream_id = 0
              · simp only [hs, ne_eq, not_true_eq_false, ↓reduceIte] at hok
                by_cases hf : flags % 2 = 1
                · simp only [hf, ↓reduceIte] at hok
                  by_cases hpz : plen = 0 <;> (simp only [hpz, ↓reduceIte] at hok; cases hok <;> omega)
                · simp only [hf, ↓reduceIte] at hok
                  by_cases hm : plen % 6 = 0
                  · simp only [hm, ne_eq, not_true_eq_false, ↓reduceIte] at hok
                    by_cases hgt : hpack_checked_h2_validate_settings_loop_typed buf pos (pos + plen) ⟨harg.1, by omega⟩ > 0
                    · simp only [hgt, ↓reduceIte] at hok; injection hok with _ _ h0; omega
                    · simp only [hgt, ↓reduceIte] at hok; cases hok; omega
                  · simp only [hm, ne_eq, not_false_eq_true, ↓reduceIte] at hok; cases hok
              · simp only [hs, ne_eq, not_false_eq_true, ↓reduceIte] at hok; cases hok
            · simp only [h4, ↓reduceIte] at hok
              by_cases h5 : ftype = 5
              · simp only [h5, ↓reduceIte] at hok
                by_cases hs : stream_id = 0; · simp only [hs, ↓reduceIte] at hok; cases hok
                · simp only [hs, ↓reduceIte] at hok
                  cases hup : hpack_checked_h2_unpad_span_typed buf pos plen flags 4 with
                  | hpack_checked_h2spanres s0 l0 e0 =>
                    rw [hup] at hok; dsimp only at hok
                    by_cases he : e0 = 0
                    · subst he; simp only [ne_eq, not_true_eq_false, ↓reduceIte] at hok
                      let prom := hpack_checked_read_be31_typed buf (if (flags / 8) % 2 = 1 then pos + 1 else pos)
                      by_cases hpr : prom = 0 ∨ prom % 2 = 1
                      · simp only [prom] at hpr; simp only [hpr, ↓reduceIte] at hok; cases hok
                      · simp only [prom] at hpr; simp only [hpr, ↓reduceIte] at hok; cases hok
                        have hu := (h2_pad_bounds_safe buf pos plen flags 4).1 start slen hup; omega
                    · simp only [he, ne_eq, not_false_eq_true, ↓reduceIte] at hok; cases hok; exact absurd rfl he
              · simp only [h5, ↓reduceIte] at hok
                by_cases h6 : ftype = 6
                · simp only [h6, ↓reduceIte] at hok
                  by_cases hs : stream_id = 0
                  · simp only [hs, ne_eq, not_true_eq_false, ↓reduceIte] at hok
                    by_cases hp8 : plen = 8 <;> (simp only [hp8, ↓reduceIte] at hok; cases hok <;> omega)
                  · simp only [hs, ne_eq, not_false_eq_true, ↓reduceIte] at hok; cases hok
                · simp only [h6, ↓reduceIte] at hok
                  by_cases h7 : ftype = 7
                  · simp only [h7, ↓reduceIte] at hok
                    by_cases hs : stream_id = 0
                    · simp only [hs, ne_eq, not_true_eq_false, ↓reduceIte] at hok
                      by_cases hp8 : plen < 8 <;> (simp only [hp8, ↓reduceIte] at hok; cases hok <;> omega)
                    · simp only [hs, ne_eq, not_false_eq_true, ↓reduceIte] at hok; cases hok
                  · simp only [h7, ↓reduceIte] at hok
                    by_cases h8 : ftype = 8
                    · simp only [h8, ↓reduceIte] at hok
                      by_cases hp4 : plen = 4
                      · simp only [hp4, ne_eq, not_true_eq_false, ↓reduceIte] at hok
                        by_cases h0' : hpack_checked_read_be31_typed buf pos = 0
                        · simp only [h0', ↓reduceIte] at hok; cases hok
                        · simp only [h0', ↓reduceIte] at hok; cases hok; omega
                      · simp only [hp4, ne_eq, not_false_eq_true, ↓reduceIte] at hok; cases hok
                    · simp only [h8, ↓reduceIte] at hok
                      by_cases h9 : ftype = 9
                      · simp only [h9, ↓reduceIte] at hok
                        by_cases hs : stream_id = 0 <;> (simp only [hs, ↓reduceIte] at hok; cases hok <;> omega)
                      · simp only [h9, ↓reduceIte] at hok; cases hok; omega
  · rcases hvalid with ⟨hp0, hpl0, hfit, hfl0, hfl1, hsid0, hsid1⟩
    refine ⟨fun ⟨hft, hs0⟩ => ?_, fun ⟨hft, hsne⟩ => ?_, fun ⟨_, hsne⟩ => ?_, fun ⟨_, hsne⟩ => ?_,
            fun ⟨_, hsne⟩ => ?_, fun ⟨_, hs0⟩ => ?_, fun ⟨_, hsne⟩ => ?_, fun _ => ?_⟩
    · rcases hft with rfl | rfl | rfl | rfl | rfl | rfl <;>
        (rw [h2_validate_frame_payload_unfold buf pos plen _ flags stream_id hp0 hpl0 hfit (by omega) (by omega) hfl0 hfl1 hsid0 hsid1];
         simp [hs0])
    · rcases hft with rfl | rfl | rfl <;>
        (rw [h2_validate_frame_payload_unfold buf pos plen _ flags stream_id hp0 hpl0 hfit (by omega) (by omega) hfl0 hfl1 hsid0 hsid1];
         simp [hsne])
    · rw [h2_validate_frame_payload_unfold buf pos plen 0 flags stream_id hp0 hpl0 hfit (by omega) (by omega) hfl0 hfl1 hsid0 hsid1]
      simp [hsne]
    · rw [h2_validate_frame_payload_unfold buf pos plen 1 flags stream_id hp0 hpl0 hfit (by omega) (by omega) hfl0 hfl1 hsid0 hsid1]
      simp [hsne]
    · refine ⟨fun hne => ?_, fun hp5 => ?_⟩
      · rw [h2_validate_frame_payload_unfold buf pos plen 2 flags stream_id hp0 hpl0 hfit (by omega) (by omega) hfl0 hfl1 hsid0 hsid1]
        simp [hsne, hne]
      · dsimp only
        rw [h2_validate_frame_payload_unfold buf pos plen 2 flags stream_id hp0 hpl0 hfit (by omega) (by omega) hfl0 hfl1 hsid0 hsid1]
        simp only [show ¬ ((2 : Int) = 0) by decide, show ¬ ((2 : Int) = 1) by decide, hsne, hp5,
                   ne_eq, not_true_eq_false, ↓reduceIte]
        rw [read_be31_eq buf pos hp0 (by omega)]
        exact ⟨fun hd => by simp only [hd, ↓reduceIte], fun hd => by simp only [hd, ↓reduceIte]⟩
    · subst hs0
      refine ⟨fun hack => ?_, fun hnack => ?_⟩
      · refine ⟨fun hpz => ?_, fun hpne => ?_⟩
        · rw [h2_validate_frame_payload_unfold buf pos plen 4 flags 0 hp0 hpl0 hfit (by omega) (by omega) hfl0 hfl1 (by omega) (by omega)]
          simp [hack, hpz]
        · rw [h2_validate_frame_payload_unfold buf pos plen 4 flags 0 hp0 hpl0 hfit (by omega) (by omega) hfl0 hfl1 (by omega) (by omega)]
          simp [hack, hpne]
      · refine ⟨fun hmne => ?_, fun hm0 => ?_⟩
        · rw [h2_validate_frame_payload_unfold buf pos plen 4 flags 0 hp0 hpl0 hfit (by omega) (by omega) hfl0 hfl1 (by omega) (by omega)]
          simp [hnack, hmne]
        · dsimp only
          rw [h2_validate_frame_payload_unfold buf pos plen 4 flags 0 hp0 hpl0 hfit (by omega) (by omega) hfl0 hfl1 (by omega) (by omega)]
          simp only [show ¬ ((4 : Int) = 0) by decide, show ¬ ((4 : Int) = 1) by decide,
                     show ¬ ((4 : Int) = 2) by decide, show ¬ ((4 : Int) = 3) by decide,
                     ne_eq, not_true_eq_false, hnack, hm0, ↓reduceIte]
          exact ⟨fun h0 => by simp only [h0, show ¬ ((0 : Int) > 0) by omega, ↓reduceIte],
                 fun hgt => by simp only [hgt, ↓reduceIte]⟩
    · dsimp only
      rw [h2_validate_frame_payload_unfold buf pos plen 5 flags stream_id hp0 hpl0 hfit (by omega) (by omega) hfl0 hfl1 hsid0 hsid1]
      simp only [show ¬ ((5 : Int) = 0) by decide, show ¬ ((5 : Int) = 1) by decide,
                 show ¬ ((5 : Int) = 2) by decide, show ¬ ((5 : Int) = 3) by decide,
                 show ¬ ((5 : Int) = 4) by decide, hsne, ↓reduceIte]
      cases hup : hpack_checked_h2_unpad_span_typed buf pos plen flags 4 with
      | hpack_checked_h2spanres s0 l0 e0 =>
        dsimp only
        by_cases he : e0 = 0
        · subst he
          simp only [ne_eq, not_true_eq_false, ↓reduceIte]
          have hu := (h2_pad_bounds_safe buf pos plen flags 4).1 s0 l0 hup
          have h4fit : (if (flags / 8) % 2 = 1 then pos + 1 else pos) + 4 ≤ aU8VecLenTyped buf := by
            by_cases hpd : (flags / 8) % 2 = 1
            · simp only [hpd, ↓reduceIte]; have := hu.2.2.2.2.2.2.1 hpd; have := u8Ref_nonneg buf pos; omega
            · simp only [hpd, ↓reduceIte]; have := hu.2.2.2.2.2.2.2 hpd; omega
          have hpos_off : 0 ≤ (if (flags / 8) % 2 = 1 then pos + 1 else pos) := by split <;> omega
          rw [read_be31_eq buf _ hpos_off h4fit]
        · simp only [he, ne_eq, not_false_eq_true, ↓reduceIte]
    · refine ⟨fun hne => ?_, fun hp4 => ?_⟩
      · rw [h2_validate_frame_payload_unfold buf pos plen 8 flags stream_id hp0 hpl0 hfit (by omega) (by omega) hfl0 hfl1 hsid0 hsid1]
        simp [hne]
      · dsimp only
        rw [h2_validate_frame_payload_unfold buf pos plen 8 flags stream_id hp0 hpl0 hfit (by omega) (by omega) hfl0 hfl1 hsid0 hsid1]
        simp only [show ¬ ((8 : Int) = 0) by decide, show ¬ ((8 : Int) = 1) by decide,
                   show ¬ ((8 : Int) = 2) by decide, show ¬ ((8 : Int) = 3) by decide,
                   show ¬ ((8 : Int) = 4) by decide, show ¬ ((8 : Int) = 5) by decide,
                   show ¬ ((8 : Int) = 6) by decide, show ¬ ((8 : Int) = 7) by decide,
                   hp4, ne_eq, not_true_eq_false, ↓reduceIte]
        rw [read_be31_eq buf pos hp0 (by omega)]
        exact ⟨fun h0 => by simp only [h0, ↓reduceIte], fun hne => by simp only [hne, ↓reduceIte]⟩

theorem hpack_dyn_update_invariant (seen_hdr : Bool) (n_updates cur_size max_allowed new_size : Int) :
    (hpack_checked_hpack_step_dyn_update_typed seen_hdr max_allowed new_size ≥ 0 ↔
      seen_hdr = false ∧ 0 ≤ max_allowed ∧ max_allowed ≤ 4294967295 ∧ 0 ≤ new_size ∧ new_size ≤ max_allowed) ∧
    (∀ ok cur' n', hpack_checked_hpack_step_dyn_state_typed seen_hdr n_updates cur_size max_allowed new_size =
        HpackCheckedHpackdynstep.hpack_checked_hpackdynstep ok cur' n' →
      (ok = true → seen_hdr = false ∧ 0 ≤ n_updates ∧ n_updates < 2 ∧ 0 ≤ cur_size ∧ cur_size ≤ 4294967295 ∧
        (n_updates = 1 → new_size ≥ cur_size) ∧ 0 ≤ max_allowed ∧ max_allowed ≤ 4294967295 ∧
        0 ≤ new_size ∧ new_size ≤ max_allowed ∧ cur' = new_size ∧ n' = n_updates + 1) ∧
      (ok = false → cur' = cur_size ∧ n' = n_updates)) ∧
    (seen_hdr = false ∧ n_updates = 0 ∧ 0 ≤ max_allowed ∧ max_allowed < cur_size ∧ cur_size ≤ 4294967295 ∧
     0 ≤ new_size ∧ new_size ≤ max_allowed →
      hpack_checked_hpack_step_dyn_state_typed false 0 cur_size max_allowed new_size =
        HpackCheckedHpackdynstep.hpack_checked_hpackdynstep true new_size 1) ∧
    (seen_hdr = false ∧ n_updates = 1 ∧ 0 ≤ cur_size ∧ cur_size ≤ new_size ∧
     new_size ≤ max_allowed ∧ max_allowed ≤ 4294967295 →
      hpack_checked_hpack_step_dyn_state_typed false 1 cur_size max_allowed new_size =
        HpackCheckedHpackdynstep.hpack_checked_hpackdynstep true new_size 2) ∧
    ((seen_hdr = true ∨ new_size > max_allowed ∨ new_size < 0 ∨ n_updates ≥ 2 ∨ (n_updates = 1 ∧ new_size < cur_size)) →
      hpack_checked_hpack_step_dyn_state_typed seen_hdr n_updates cur_size max_allowed new_size =
        HpackCheckedHpackdynstep.hpack_checked_hpackdynstep false cur_size n_updates) ∧
    (hpack_checked_hpack_dyn_can_emit_header_p_typed cur_size max_allowed = true ↔
      0 ≤ cur_size ∧ 0 ≤ max_allowed ∧ max_allowed ≤ 4294967295 ∧ cur_size ≤ max_allowed) := by
  have hupd : hpack_checked_hpack_step_dyn_update_typed seen_hdr max_allowed new_size ≥ 0 ↔
      seen_hdr = false ∧ 0 ≤ max_allowed ∧ max_allowed ≤ 4294967295 ∧ 0 ≤ new_size ∧ new_size ≤ max_allowed := by
    unfold hpack_checked_hpack_step_dyn_update_typed
    cases seen_hdr <;> (split <;> rename_i hc) <;> first
      | (simp only [Bool.false_or, Bool.or_eq_true, decide_eq_true_eq] at hc; simp only [true_and]; omega)
      | (simp; done)
      | simp at hc
  refine ⟨hupd, fun ok cur' n' heq => ?_, fun ⟨_, _, hm0, hgt, hcur1, hnew0, hnew1⟩ => ?_,
          fun ⟨_, _, hc0, hle, hnew1, hm1⟩ => ?_, fun hbad => ?_, ?_⟩
  · unfold hpack_checked_hpack_step_dyn_state_typed at heq
    by_cases hcond : (if _h : n_updates ≥ 0 then if _h : n_updates < 2 then if _h : cur_size ≥ 0 then
        if _h : cur_size ≤ 4294967295 then
          if _h : ((decide (n_updates = 0)) || (decide (new_size ≥ cur_size))) = true then
            decide (hpack_checked_hpack_step_dyn_update_typed seen_hdr max_allowed new_size ≥ 0)
          else false else false else false else false else false) = true
    · simp only [hcond, ↓reduceDIte] at heq; cases heq
      have h6 : 0 ≤ n_updates ∧ n_updates < 2 ∧ 0 ≤ cur_size ∧ cur_size ≤ 4294967295 ∧
          (n_updates = 0 ∨ new_size ≥ cur_size) ∧ hpack_checked_hpack_step_dyn_update_typed seen_hdr max_allowed new_size ≥ 0 := by
        repeat (split at hcond; all_goals try cases hcond)
        rename_i _ _ _ _ hor
        simp only [Bool.or_eq_true, decide_eq_true_eq] at hor
        simp only [decide_eq_true_eq] at hcond; omega
      have hu := hupd.1 h6.2.2.2.2.2
      exact ⟨fun _ => ⟨hu.1, h6.1, h6.2.1, h6.2.2.1, h6.2.2.2.1, fun h1 => by omega, hu.2.1, hu.2.2.1, hu.2.2.2.1, hu.2.2.2.2, rfl, rfl⟩,
             fun hf => Bool.noConfusion hf⟩
    · simp only [hcond, ↓reduceDIte] at heq; cases heq; exact ⟨fun ht => Bool.noConfusion ht, fun _ => ⟨rfl, rfl⟩⟩
  · unfold hpack_checked_hpack_step_dyn_state_typed
    have hu : hpack_checked_hpack_step_dyn_update_typed false max_allowed new_size ≥ 0 := by
      unfold hpack_checked_hpack_step_dyn_update_typed
      have hb : ((((false || (decide (max_allowed < 0))) || (decide (max_allowed > 4294967295))) ||
                  (decide (new_size < 0))) || (decide (new_size > max_allowed))) = false := by
        simp only [Bool.false_or, Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hb, Bool.false_eq_true, ↓reduceDIte]; omega
    simp only [show (0 : Int) ≥ 0 by omega, show (0 : Int) < 2 by omega, show cur_size ≥ 0 by omega,
               show cur_size ≤ 4294967295 by omega, decide_true, Bool.true_or, hu, ↓reduceDIte]; rfl
  · unfold hpack_checked_hpack_step_dyn_state_typed
    have hu : hpack_checked_hpack_step_dyn_update_typed false max_allowed new_size ≥ 0 := by
      unfold hpack_checked_hpack_step_dyn_update_typed
      have hb : ((((false || (decide (max_allowed < 0))) || (decide (max_allowed > 4294967295))) ||
                  (decide (new_size < 0))) || (decide (new_size > max_allowed))) = false := by
        simp only [Bool.false_or, Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hb, Bool.false_eq_true, ↓reduceDIte]; omega
    simp only [show (1 : Int) ≥ 0 by omega, show (1 : Int) < 2 by omega, show cur_size ≥ 0 by omega,
               show cur_size ≤ 4294967295 by omega, show ((decide ((1 : Int) = 0)) || (decide (new_size ≥ cur_size))) = true by
                 simp only [Bool.or_eq_true, decide_eq_true_eq]; omega,
               hu, decide_true, ↓reduceDIte]; rfl
  · unfold hpack_checked_hpack_step_dyn_state_typed
    have hf : (if _h : n_updates ≥ 0 then if _h : n_updates < 2 then if _h : cur_size ≥ 0 then
        if _h : cur_size ≤ 4294967295 then
          if _h : ((decide (n_updates = 0)) || (decide (new_size ≥ cur_size))) = true then
            decide (hpack_checked_hpack_step_dyn_update_typed seen_hdr max_allowed new_size ≥ 0)
          else false else false else false else false else false) = false := by
      repeat (split; all_goals try rfl)
      rename_i _ _ _ _ hor
      simp only [Bool.or_eq_true, decide_eq_true_eq] at hor
      simp only [decide_eq_false_iff_not]; intro hge; have hu := hupd.1 hge
      rcases hbad with h | h | h | h | ⟨h1, hlt⟩ <;> (try rw [h] at hu) <;> try cases hu.1; all_goals omega
    simp only [hf, Bool.false_eq_true, ↓reduceDIte]
  · unfold hpack_checked_hpack_dyn_can_emit_header_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega

end WireCheckedProof

#print axioms WireCheckedProof.wasm_leb_u32_size_bounds
#print axioms WireCheckedProof.wasm_leb_u32_roundtrip
#print axioms WireCheckedProof.wasm_leb_u32_rejects_overlong
#print axioms WireCheckedProof.wasm_leb_u32_decode_sound
#print axioms WireCheckedProof.wasm_leb_s32_roundtrip
#print axioms WireCheckedProof.wasm_leb_s32_rejects_bad_5th
#print axioms WireCheckedProof.wasm_header_valid_iff
#print axioms WireCheckedProof.wasm_utf8_valid_sound
#print axioms WireCheckedProof.wasm_section_order_monotone
#print axioms WireCheckedProof.wasm_emit_module_valid
#print axioms WireCheckedProof.hpack_int_size_bounds
#print axioms WireCheckedProof.hpack_int_roundtrip
#print axioms WireCheckedProof.hpack_int_overflow_rejected
#print axioms WireCheckedProof.hpack_int_decode_sound
#print axioms WireCheckedProof.h2_frame_hdr_roundtrip
#print axioms WireCheckedProof.h2_frame_hdr_rejects_invalid
#print axioms WireCheckedProof.h2_pad_bounds_safe
#print axioms WireCheckedProof.h2_settings_valid_sound
#print axioms WireCheckedProof.h2_validate_frame_payload_sound
#print axioms WireCheckedProof.hpack_dyn_update_invariant
