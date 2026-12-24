-- @alien-proof: extracted
/-
  ArrowIpcCheckedProof: Mechanically checked Lean 4.36.0 (Init-only,
  recursive definitions checked via termination_by/decreasing_by; extracted *_spec lemmas bound fuel,
  pure typed extraction) formal proofs for `lib/arrow_ipc_checked.aln` (Apache Arrow IPC
  Stream & File Format + FlatBuffers Message/Schema/RecordBatch/DictionaryBatch/Tensor/Footer
  hardened checked validator and canonical minimal V5 Arrow IPC Stream encoder),
  extracted mechanically into `ArrowIpcCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import ArrowIpcCheckedExtracted

namespace ArrowIpcCheckedProof
open AlienPrelude ArrowIpcCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Private Vector, Arithmetic, Metadata & Loop Helpers -/

private theorem u8Len_nonneg (xs : List Int) : 0 ≤ aU8VecLenTyped xs := by
  unfold aU8VecLenTyped; rw [Int.ofNat_eq_natCast]; exact Int.natCast_nonneg _

private theorem i64Len_nonneg (xs : List Int) : 0 ≤ aI64VecLenTyped xs := by
  unfold aI64VecLenTyped; rw [Int.ofNat_eq_natCast]; exact Int.natCast_nonneg _

private theorem u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem i64Len_set (xs : List Int) (i v : Int) :
    aI64VecLenTyped (aI64VecSetTyped xs i v) = aI64VecLenTyped xs := by
  unfold aI64VecLenTyped aI64VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem u8Wrap_of_range (v : Int) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) :
    aU8Wrap v = v := by
  unfold aU8Wrap; omega

private theorem u8Ref_set_same (xs : List Int) (i v : Int) (hi0 : 0 ≤ i)
    (hi1 : i < aU8VecLenTyped xs) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) :
    aU8VecRefTyped (aU8VecSetTyped xs i v) i = v := by
  rw [show aU8VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aU8VecRefTyped aU8VecSetTyped
  have hlt : i.toNat < xs.length := by omega
  simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some,
             u8Wrap_of_range v hv0 hv1]

private theorem u8Ref_set_ne (xs : List Int) (i j v : Int) (hi0 : 0 ≤ i) (hj0 : 0 ≤ j)
    (hne : j ≠ i) :
    aU8VecRefTyped (aU8VecSetTyped xs i v) j = aU8VecRefTyped xs j := by
  unfold aU8VecRefTyped aU8VecSetTyped
  simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
             List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]

private theorem i64Ref_set_same (xs : List Int) (i v : Int) (hi0 : 0 ≤ i)
    (hi1 : i < aI64VecLenTyped xs) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) i = v := by
  rw [show aI64VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aI64VecRefTyped aI64VecSetTyped
  have hlt : i.toNat < xs.length := by omega
  simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some]

private theorem i64Ref_set_ne (xs : List Int) (i j v : Int) (hi0 : 0 ≤ i) (hj0 : 0 ≤ j)
    (hne : j ≠ i) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) j = aI64VecRefTyped xs j := by
  unfold aI64VecRefTyped aI64VecSetTyped
  simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
             List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]

private theorem put_u8_len (out : List Int) (wp b : Int) :
    aU8VecLenTyped (arrow_ipc_checked_put_u8_typed out wp b) = aU8VecLenTyped out := by
  unfold arrow_ipc_checked_put_u8_typed; split
  · exact u8Len_set out wp b
  · rfl

private theorem put_u8_ref_same (out : List Int) (wp b : Int) (h0 : 0 ≤ wp)
    (h1 : wp < aU8VecLenTyped out) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    aU8VecRefTyped (arrow_ipc_checked_put_u8_typed out wp b) wp = b := by
  unfold arrow_ipc_checked_put_u8_typed
  simp only [show ((((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped out))) &&
               (decide (b ≥ 0))) && (decide (b ≤ 255))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact u8Ref_set_same out wp b h0 h1 hb0 hb1

private theorem put_u8_ref_ne (out : List Int) (wp j b : Int) (hj : 0 ≤ j) (hne : j ≠ wp) :
    aU8VecRefTyped (arrow_ipc_checked_put_u8_typed out wp b) j = aU8VecRefTyped out j := by
  unfold arrow_ipc_checked_put_u8_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact u8Ref_set_ne out wp j b (by omega) hj hne
  · rfl

private theorem get_u8_in_bounds (buf : List Int) (i : Int) (h0 : 0 ≤ i)
    (h1 : i < aU8VecLenTyped buf) :
    arrow_ipc_checked_get_u8_typed buf i = aU8VecRefTyped buf i := by
  unfold arrow_ipc_checked_get_u8_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped buf))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem put_i64_len (mt : List Int) (i v : Int) :
    aI64VecLenTyped (arrow_ipc_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold arrow_ipc_checked_put_i64_typed; split
  · exact i64Len_set mt i v
  · rfl

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (arrow_ipc_checked_put_i64_typed mt i v) i = v := by
  unfold arrow_ipc_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (arrow_ipc_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold arrow_ipc_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne mt i j v (by omega) hj hne
  · rfl

private theorem get_i64_in_bounds (mt : List Int) (i : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    arrow_ipc_checked_get_i64_typed mt i = aI64VecRefTyped mt i := by
  unfold arrow_ipc_checked_get_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem put_le16_len (out : List Int) (wp v : Int) :
    aU8VecLenTyped (arrow_ipc_checked_put_le16_typed out wp v) = aU8VecLenTyped out := by
  unfold arrow_ipc_checked_put_le16_typed; rw [put_u8_len, put_u8_len]

private theorem put_le32_len (out : List Int) (wp v : Int) :
    aU8VecLenTyped (arrow_ipc_checked_put_le32_typed out wp v) = aU8VecLenTyped out := by
  unfold arrow_ipc_checked_put_le32_typed; repeat rw [put_u8_len]

private theorem put_le64_len (out : List Int) (wp v : Int) :
    aU8VecLenTyped (arrow_ipc_checked_put_le64_typed out wp v) = aU8VecLenTyped out := by
  unfold arrow_ipc_checked_put_le64_typed; rw [put_le32_len, put_le32_len]

private theorem put_le16_ref_outside (out : List Int) (wp v j : Int) (hj : 0 ≤ j)
    (hout : j < wp ∨ wp + 2 ≤ j) :
    aU8VecRefTyped (arrow_ipc_checked_put_le16_typed out wp v) j = aU8VecRefTyped out j := by
  unfold arrow_ipc_checked_put_le16_typed
  rw [put_u8_ref_ne _ _ _ _ hj (by omega), put_u8_ref_ne _ _ _ _ hj (by omega)]

private theorem put_le32_ref_outside (out : List Int) (wp v j : Int) (hj : 0 ≤ j)
    (hout : j < wp ∨ wp + 4 ≤ j) :
    aU8VecRefTyped (arrow_ipc_checked_put_le32_typed out wp v) j = aU8VecRefTyped out j := by
  unfold arrow_ipc_checked_put_le32_typed
  repeat rw [put_u8_ref_ne _ _ _ _ hj (by omega)]

private theorem put_le64_ref_outside (out : List Int) (wp v j : Int) (hj : 0 ≤ j)
    (hout : j < wp ∨ wp + 8 ≤ j) :
    aU8VecRefTyped (arrow_ipc_checked_put_le64_typed out wp v) j = aU8VecRefTyped out j := by
  unfold arrow_ipc_checked_put_le64_typed
  rw [put_le32_ref_outside _ _ _ _ hj (by omega), put_le32_ref_outside _ _ _ _ hj (by omega)]

private theorem clear_short_meta_loop_len (mt : List Int) (i rem : Int) (hrem : rem ≥ 0) :
    aI64VecLenTyped (arrow_ipc_checked_clear_short_meta_loop_typed mt i rem hrem) =
      aI64VecLenTyped mt := by
  induction hn : rem.toNat generalizing mt i rem with
  | zero =>
    rw [arrow_ipc_checked_clear_short_meta_loop_typed]
    simp only [show rem ≤ 0 by omega, ↓reduceDIte]
  | succ k ih =>
    rw [arrow_ipc_checked_clear_short_meta_loop_typed]
    simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
    split
    · rfl
    · rw [ih _ _ (rem - 1) (by omega) (by omega), put_i64_len]

private theorem clear_short_meta_loop_ref (mt : List Int) (i rem j : Int) (hrem : rem ≥ 0)
    (hi : 0 ≤ i) (hj0 : 0 ≤ j) (hj1 : j < aI64VecLenTyped mt) :
    aI64VecRefTyped (arrow_ipc_checked_clear_short_meta_loop_typed mt i rem hrem) j =
      if i ≤ j ∧ j < i + rem then -1 else aI64VecRefTyped mt j := by
  induction hn : rem.toNat generalizing mt i rem with
  | zero =>
    rw [arrow_ipc_checked_clear_short_meta_loop_typed]
    simp only [show rem ≤ 0 by omega, ↓reduceDIte, show ¬ (i ≤ j ∧ j < i + rem) by omega, ↓reduceIte]
  | succ k ih =>
    rw [arrow_ipc_checked_clear_short_meta_loop_typed]
    simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
    split
    · rename_i hge
      simp only [show ¬ (i ≤ j ∧ j < i + rem) by omega, ↓reduceIte]
    · rw [ih _ (i + 1) (rem - 1) (by omega) (by omega) (by rw [put_i64_len]; exact hj1) (by omega)]
      by_cases hjeq : j = i
      · subst hjeq
        simp only [show ¬ (j + 1 ≤ j ∧ j < j + 1 + (rem - 1)) by omega,
                   show j ≤ j ∧ j < j + rem by omega, ↓reduceIte]
        exact put_i64_ref_same mt j (-1) hj0 hj1
      · by_cases hrng : i + 1 ≤ j ∧ j < i + 1 + (rem - 1)
        · simp only [hrng, and_self, show i ≤ j ∧ j < i + rem by omega, ↓reduceIte]
        · simp only [hrng, show ¬ (i ≤ j ∧ j < i + rem) by omega, ↓reduceIte]
          exact put_i64_ref_ne mt i j (-1) hj0 hjeq

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (arrow_ipc_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
      aI64VecLenTyped mt := by
  unfold arrow_ipc_checked_meta_write_typed; split
  · unfold arrow_ipc_checked_clear_short_meta_typed; dsimp only; split
    · rfl
    · exact clear_short_meta_loop_len mt 0 (aI64VecLenTyped mt) (by omega)
  · repeat rw [put_i64_len]

private theorem meta_fail_len (mt : List Int) (e : Int) :
    aI64VecLenTyped (arrow_ipc_checked_meta_fail_typed mt e) = aI64VecLenTyped mt := by
  unfold arrow_ipc_checked_meta_fail_typed
  exact meta_write_len mt e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)

private theorem meta_write_ref (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (arrow_ipc_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold arrow_ipc_checked_meta_write_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  have hcases : i = 9 ∨ i = 8 ∨ i = 7 ∨ i = 6 ∨ i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]
    rfl

private theorem meta_rc_in_bounds (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    arrow_ipc_checked_arrow_meta_rc_typed mt =
      if aI64VecRefTyped mt 0 ≥ 0 then 0 else aI64VecRefTyped mt 0 := by
  unfold arrow_ipc_checked_arrow_meta_rc_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte,
             get_i64_in_bounds mt 0 (by omega) (by omega), dite_eq_ite]

private theorem meta_fail_rc (mt : List Int) (e : Int) (hm : 10 ≤ aI64VecLenTyped mt) (he : e < 0) :
    arrow_ipc_checked_arrow_meta_rc_typed (arrow_ipc_checked_meta_fail_typed mt e) = e := by
  rw [meta_rc_in_bounds _ (by rw [meta_fail_len]; exact hm)]
  unfold arrow_ipc_checked_meta_fail_typed
  rw [meta_write_ref mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) 0 (by omega) (by omega)]
  simp only [↓reduceIte, show ¬ (e ≥ 0) by omega]

private theorem meta_fail_ref_hi (mt : List Int) (e j : Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (hj1 : 1 ≤ j) (hj10 : j < 10) :
    aI64VecRefTyped (arrow_ipc_checked_meta_fail_typed mt e) j = -1 := by
  unfold arrow_ipc_checked_meta_fail_typed
  rw [meta_write_ref mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) j (by omega) hj10]
  simp only [show j ≠ 0 by omega, ↓reduceIte, ite_self]

private theorem zero_range_loop_len (out : List Int) (wp i n rem : Int) (hrem : rem ≥ 0) :
    aU8VecLenTyped (arrow_ipc_checked_zero_range_loop_typed out wp i n rem hrem) =
      aU8VecLenTyped out := by
  induction hn : rem.toNat generalizing out i rem with
  | zero =>
    rw [arrow_ipc_checked_zero_range_loop_typed]
    simp only [show rem ≤ 0 by omega, ↓reduceDIte]
  | succ k ih =>
    rw [arrow_ipc_checked_zero_range_loop_typed]
    simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
    split
    · rfl
    · rw [ih _ _ (rem - 1) (by omega) (by omega), put_u8_len]

private theorem zero_range_loop_ref (out : List Int) (wp i n rem j : Int) (hrem : rem ≥ 0)
    (hwp : 0 ≤ wp) (hi : 0 ≤ i) (hfit : wp + n ≤ aU8VecLenTyped out) (hj : 0 ≤ j) :
    aU8VecRefTyped (arrow_ipc_checked_zero_range_loop_typed out wp i n rem hrem) j =
      if wp + i ≤ j ∧ j < wp + n ∧ j < wp + i + rem then 0 else aU8VecRefTyped out j := by
  induction hn : rem.toNat generalizing out i rem with
  | zero =>
    rw [arrow_ipc_checked_zero_range_loop_typed]
    simp only [show rem ≤ 0 by omega, ↓reduceDIte,
               show ¬ (wp + i ≤ j ∧ j < wp + n ∧ j < wp + i + rem) by omega, ↓reduceIte]
  | succ k ih =>
    rw [arrow_ipc_checked_zero_range_loop_typed]
    simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
    split
    · rename_i hge
      simp only [show ¬ (wp + i ≤ j ∧ j < wp + n ∧ j < wp + i + rem) by omega, ↓reduceIte]
    · rename_i hlt
      rw [ih _ (i + 1) (rem - 1) (by omega) (by omega) (by rw [put_u8_len]; exact hfit) (by omega)]
      by_cases hjeq : j = wp + i
      · subst hjeq
        split
        · omega
        · split
          · exact put_u8_ref_same out (wp + i) 0 (by omega) (by omega) (by omega) (by omega)
          · omega
      · split <;> split
        · rfl
        · omega
        · omega
        · exact put_u8_ref_ne out (wp + i) j 0 hj hjeq

private theorem copy_range_loop_len (src : List Int) (soff : Int) (out : List Int)
    (doff i n rem : Int) (hrem : rem ≥ 0) :
    aU8VecLenTyped (arrow_ipc_checked_copy_range_loop_typed src soff out doff i n rem hrem) =
      aU8VecLenTyped out := by
  induction hn : rem.toNat generalizing out i rem with
  | zero =>
    rw [arrow_ipc_checked_copy_range_loop_typed]
    simp only [show rem ≤ 0 by omega, ↓reduceDIte]
  | succ k ih =>
    rw [arrow_ipc_checked_copy_range_loop_typed]
    simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
    split
    · rfl
    · rw [ih _ _ (rem - 1) (by omega) (by omega), put_u8_len]

private theorem copy_range_loop_outside (src : List Int) (soff : Int) (out : List Int)
    (doff i n rem j : Int) (hrem : rem ≥ 0) (hj : 0 ≤ j)
    (hout : j < doff + i ∨ doff + n ≤ j) :
    aU8VecRefTyped (arrow_ipc_checked_copy_range_loop_typed src soff out doff i n rem hrem) j =
      aU8VecRefTyped out j := by
  induction hn : rem.toNat generalizing out i rem with
  | zero =>
    rw [arrow_ipc_checked_copy_range_loop_typed]
    simp only [show rem ≤ 0 by omega, ↓reduceDIte]
  | succ k ih =>
    rw [arrow_ipc_checked_copy_range_loop_typed]
    simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
    split
    · rfl
    · rw [ih _ (i + 1) (rem - 1) (by omega) (by omega) (by omega)]
      exact put_u8_ref_ne out (doff + i) j _ hj (by omega)

private theorem copy_range_loop_inside (src : List Int) (soff : Int) (out : List Int)
    (doff i n rem k : Int) (hrem : rem ≥ 0)
    (hdoff : 0 ≤ doff) (hi : 0 ≤ i) (hfit : doff + n ≤ aU8VecLenTyped out)
    (hsfit : 0 ≤ soff ∧ soff + n ≤ aU8VecLenTyped src)
    (hbytes : ∀ m : Int, i ≤ m → m < n → 0 ≤ aU8VecRefTyped src (soff + m) ∧ aU8VecRefTyped src (soff + m) ≤ 255)
    (hk1 : i ≤ k) (hk2 : k < n) (hk3 : k < i + rem) :
    aU8VecRefTyped (arrow_ipc_checked_copy_range_loop_typed src soff out doff i n rem hrem) (doff + k) =
      aU8VecRefTyped src (soff + k) := by
  induction hn : rem.toNat generalizing out i rem with
  | zero => omega
  | succ r ih =>
    rw [arrow_ipc_checked_copy_range_loop_typed]
    simp only [show ¬ (rem ≤ 0) by omega, show ¬ (i ≥ n) by omega, ↓reduceDIte]
    by_cases hkeq : k = i
    · subst hkeq
      rw [copy_range_loop_outside src soff _ doff (k + 1) n (rem - 1) (doff + k) (by omega) (by omega) (by omega)]
      rw [get_u8_in_bounds src (soff + k) (by omega) (by omega)]
      have hb := hbytes k (by omega) hk2
      exact put_u8_ref_same out (doff + k) _ (by omega) (by omega) hb.1 hb.2
    · exact ih _ (i + 1) (rem - 1) (by omega) (by omega) (by rw [put_u8_len]; exact hfit)
        (fun m hm1 hm2 => hbytes m (by omega) hm2) (by omega) (by omega) (by omega)

private theorem write_min_schema_len (dst : List Int) (wp : Int) :
    aU8VecLenTyped (arrow_ipc_checked_write_min_schema_typed dst wp) = aU8VecLenTyped dst := by
  unfold arrow_ipc_checked_write_min_schema_typed; dsimp only
  simp only [put_le32_len, put_le16_len, put_u8_len, zero_range_loop_len]

private theorem write_min_batch_hdr_len (dst : List Int) (wp payLen padded : Int) :
    aU8VecLenTyped (arrow_ipc_checked_write_min_batch_hdr_typed dst wp payLen padded) =
      aU8VecLenTyped dst := by
  unfold arrow_ipc_checked_write_min_batch_hdr_typed; dsimp only
  simp only [put_le64_len, put_le32_len, put_le16_len, put_u8_len, zero_range_loop_len]

private theorem write_min_batch_hdr_outside (dst : List Int) (wp payLen padded j : Int)
    (hwp : 0 ≤ wp) (hfit : wp + 152 ≤ aU8VecLenTyped dst) (hj : 0 ≤ j)
    (hout : j < wp ∨ wp + 152 ≤ j) :
    aU8VecRefTyped (arrow_ipc_checked_write_min_batch_hdr_typed dst wp payLen padded) j =
      aU8VecRefTyped dst j := by
  unfold arrow_ipc_checked_write_min_batch_hdr_typed; dsimp only
  repeat (first
    | rw [put_le64_ref_outside _ _ _ _ hj (by omega)]
    | rw [put_le32_ref_outside _ _ _ _ hj (by omega)]
    | rw [put_le16_ref_outside _ _ _ _ hj (by omega)]
    | rw [put_u8_ref_ne _ _ _ _ hj (by omega)])
  rw [zero_range_loop_ref dst wp 0 152 152 j (by omega) hwp (by omega) hfit hj]
  simp only [show ¬ (wp + 0 ≤ j ∧ j < wp + 152 ∧ j < wp + 0 + 152) by omega, ↓reduceIte]

private theorem put_le32_get_le32 (out : List Int) (wp v : Int)
    (hwp : 0 ≤ wp) (hfit : wp + 4 ≤ aU8VecLenTyped out) (hv0 : 0 ≤ v) (hv1 : v < 4294967296) :
    arrow_ipc_checked_get_le32_typed (arrow_ipc_checked_put_le32_typed out wp v) wp = v := by
  unfold arrow_ipc_checked_get_le32_typed arrow_ipc_checked_put_le32_typed
    arrow_ipc_checked_div_pos_typed
  simp only [show ¬ ((256 : Int) ≤ 0) by omega, show ¬ ((65536 : Int) ≤ 0) by omega,
             show ¬ ((16777216 : Int) ≤ 0) by omega, ↓reduceDIte, Int.fdiv_eq_ediv, Int.fmod_eq_emod,
             show (0 : Int) ≤ 256 by omega, show (0 : Int) ≤ 65536 by omega,
             show (0 : Int) ≤ 16777216 by omega, true_or, ↓reduceIte, Int.add_zero, Int.sub_zero]
  rw [get_u8_in_bounds _ wp (by omega) (by simp only [put_u8_len]; omega),
      get_u8_in_bounds _ (wp + 1) (by omega) (by simp only [put_u8_len]; omega),
      get_u8_in_bounds _ (wp + 2) (by omega) (by simp only [put_u8_len]; omega),
      get_u8_in_bounds _ (wp + 3) (by omega) (by simp only [put_u8_len]; omega)]
  rw [put_u8_ref_ne _ (wp + 3) wp _ (by omega) (by omega),
      put_u8_ref_ne _ (wp + 2) wp _ (by omega) (by omega),
      put_u8_ref_ne _ (wp + 1) wp _ (by omega) (by omega),
      put_u8_ref_same _ wp _ (by omega) (by omega) (by omega) (by omega)]
  rw [put_u8_ref_ne _ (wp + 3) (wp + 1) _ (by omega) (by omega),
      put_u8_ref_ne _ (wp + 2) (wp + 1) _ (by omega) (by omega),
      put_u8_ref_same _ (wp + 1) _ (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega)]
  rw [put_u8_ref_ne _ (wp + 3) (wp + 2) _ (by omega) (by omega),
      put_u8_ref_same _ (wp + 2) _ (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega)]
  rw [put_u8_ref_same _ (wp + 3) _ (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega)]
  omega

private theorem put_le64_get_le_u60 (out : List Int) (wp v : Int)
    (hwp : 0 ≤ wp) (hfit : wp + 8 ≤ aU8VecLenTyped out) (hv0 : 0 ≤ v)
    (hv1 : v < 1152921504606846976) :
    arrow_ipc_checked_get_le_u60_typed (arrow_ipc_checked_put_le64_typed out wp v) wp = v := by
  unfold arrow_ipc_checked_get_le_u60_typed arrow_ipc_checked_put_le64_typed
    arrow_ipc_checked_div_pos_typed
  dsimp only
  simp only [show ¬ ((4294967296 : Int) ≤ 0) by omega, ↓reduceDIte,
             Int.fdiv_eq_ediv, Int.fmod_eq_emod,
             show (0 : Int) ≤ 4294967296 by omega, true_or, ↓reduceIte, Int.add_zero, Int.sub_zero]
  have hlo : arrow_ipc_checked_get_le32_typed
      (arrow_ipc_checked_put_le32_typed
        (arrow_ipc_checked_put_le32_typed out wp (v % 4294967296))
        (wp + 4) (v / 4294967296)) wp = v % 4294967296 := by
    have h1 : ∀ k : Int, 0 ≤ k → k < 4 →
        arrow_ipc_checked_get_u8_typed
          (arrow_ipc_checked_put_le32_typed
            (arrow_ipc_checked_put_le32_typed out wp (v % 4294967296))
            (wp + 4) (v / 4294967296)) (wp + k) =
        arrow_ipc_checked_get_u8_typed
          (arrow_ipc_checked_put_le32_typed out wp (v % 4294967296)) (wp + k) := by
      intro k hk0 hk4
      rw [get_u8_in_bounds _ (wp + k) (by omega) (by rw [put_le32_len, put_le32_len]; omega),
          get_u8_in_bounds _ (wp + k) (by omega) (by rw [put_le32_len]; omega)]
      exact put_le32_ref_outside _ (wp + 4) _ (wp + k) (by omega) (by omega)
    unfold arrow_ipc_checked_get_le32_typed
    have h0 := h1 0 (by omega) (by omega)
    have h0' : wp + 0 = wp := by omega
    rw [h0'] at h0
    rw [h0, h1 1 (by omega) (by omega), h1 2 (by omega) (by omega), h1 3 (by omega) (by omega)]
    exact put_le32_get_le32 out wp (v % 4294967296) hwp (by omega) (by omega) (by omega)
  have hhi : arrow_ipc_checked_get_le32_typed
      (arrow_ipc_checked_put_le32_typed
        (arrow_ipc_checked_put_le32_typed out wp (v % 4294967296))
        (wp + 4) (v / 4294967296)) (wp + 4) = v / 4294967296 :=
    put_le32_get_le32 _ (wp + 4) (v / 4294967296) (by omega)
      (by rw [put_le32_len]; omega) (by omega) (by omega)
  rw [hlo, hhi]
  simp only [show ¬ (v / 4294967296 ≥ 268435456) by omega, ↓reduceDIte]
  omega

/-! ## Section 2: Universal Theorems (1-11: Core, FlatBuffers, Schema, Nodes & Buffers) -/

/-! ## Section 2: Universal Theorems (1-23) -/

/-- Theorem 1: Bounds, flags (`0..31`), bit tests (`1,2,4,8,16`), `div-pos`, `pad8`,
    `arrow-meta-new`, `arrow-meta-rc`, and `arrow-err-msg` complete specification. -/
theorem arrow_bounds_flags_and_err_msg_universal (n pos end_v flags bit num den : Int) :
    (arrow_ipc_checked_check_bounds_typed n pos end_v = true ↔
      0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ end_v ∧ end_v ≤ n) ∧
    (arrow_ipc_checked_arrow_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 31) ∧
    (bit ≠ 1 → bit ≠ 2 → bit ≠ 4 → bit ≠ 8 → bit ≠ 16 →
      arrow_ipc_checked_flag_set_p_typed flags bit = false) ∧
    (den ≤ 0 → arrow_ipc_checked_div_pos_typed num den = 0) ∧
    (0 ≤ n → n ≤ arrow_ipc_checked_pad8_typed n ∧
      arrow_ipc_checked_pad8_typed n ≤ n + 7 ∧
      arrow_ipc_checked_pad8_typed n % 8 = 0) ∧
    (aI64VecLenTyped arrow_ipc_checked_arrow_meta_new_typed = 10 ∧
      arrow_ipc_checked_arrow_meta_rc_typed arrow_ipc_checked_arrow_meta_new_typed = -1) ∧
    (∀ rc : Int, (-12 ≤ rc ∧ rc ≤ 0) →
      (arrow_ipc_checked_arrow_err_msg_typed rc).length > 0) ∧
    ((arrow_ipc_checked_arrow_err_msg_typed 99).length > 0) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold arrow_ipc_checked_check_bounds_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  · unfold arrow_ipc_checked_arrow_flags_valid_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
  · intro h1 h2 h4 h8 h16
    unfold arrow_ipc_checked_flag_set_p_typed
    simp only [h1, h2, h4, h8, h16, ↓reduceDIte]
  · intro hd; unfold arrow_ipc_checked_div_pos_typed; simp only [hd, ↓reduceDIte]
  · intro hn
    unfold arrow_ipc_checked_pad8_typed arrow_ipc_checked_div_pos_typed
    simp only [show ¬ ((8 : Int) ≤ 0) by omega, ↓reduceDIte, Int.fdiv_eq_ediv,
               show (0 : Int) ≤ 8 by omega, true_or, ↓reduceIte, Int.sub_zero]
    omega
  · constructor <;> decide
  · intro rc hrc
    have hcases : rc = 0 ∨ rc = -1 ∨ rc = -2 ∨ rc = -3 ∨ rc = -4 ∨ rc = -5 ∨ rc = -6 ∨
                  rc = -7 ∨ rc = -8 ∨ rc = -9 ∨ rc = -10 ∨ rc = -11 ∨ rc = -12 := by omega
    rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
  · decide

/-- Theorem 2: Little-endian read/write codec roundtrips, signedness ranges, `get-le-dict-id`,
    `dict-id-bit` unsupported-ID rejection, and out-of-slice preservation. -/
theorem arrow_le_codec_and_get_put_universal
    (buf mt : List Int) (p v j id : Int) :
    (0 ≤ p → p + 2 ≤ aU8VecLenTyped buf → 0 ≤ v → v < 65536 →
      arrow_ipc_checked_get_le16_typed (arrow_ipc_checked_put_le16_typed buf p v) p = v) ∧
    (0 ≤ p → p + 4 ≤ aU8VecLenTyped buf → 0 ≤ v → v < 4294967296 →
      arrow_ipc_checked_get_le32_typed (arrow_ipc_checked_put_le32_typed buf p v) p = v) ∧
    (0 ≤ p → p + 8 ≤ aU8VecLenTyped buf → 0 ≤ v → v < 1152921504606846976 →
      arrow_ipc_checked_get_le_u60_typed (arrow_ipc_checked_put_le64_typed buf p v) p = v) ∧
    (0 ≤ p → p < aI64VecLenTyped mt →
      arrow_ipc_checked_get_i64_typed (arrow_ipc_checked_put_i64_typed mt p v) p = v) ∧
    (0 ≤ j → (j < p ∨ p + 8 ≤ j) →
      aU8VecRefTyped (arrow_ipc_checked_put_le64_typed buf p v) j = aU8VecRefTyped buf j) ∧
    (arrow_ipc_checked_get_le32_typed buf (p + 4) ≥ 268435456 →
      arrow_ipc_checked_get_le_u60_typed buf p = -1) ∧
    (0 ≤ arrow_ipc_checked_get_le16_typed buf p → arrow_ipc_checked_get_le16_typed buf p < 65536 →
      -32768 ≤ arrow_ipc_checked_get_le_i16_typed buf p ∧
      arrow_ipc_checked_get_le_i16_typed buf p ≤ 32767) ∧
    (0 ≤ arrow_ipc_checked_get_le32_typed buf p → arrow_ipc_checked_get_le32_typed buf p < 4294967296 →
      -2147483648 ≤ arrow_ipc_checked_get_le_i32_typed buf p ∧
      arrow_ipc_checked_get_le_i32_typed buf p ≤ 2147483647) ∧
    ((id < 0 ∨ id > 57) → arrow_ipc_checked_dict_id_bit_typed id = 0) := by
  refine ⟨?_, put_le32_get_le32 buf p v, put_le64_get_le_u60 buf p v, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hp0 hp1 hv0 hv1
    unfold arrow_ipc_checked_get_le16_typed arrow_ipc_checked_put_le16_typed
      arrow_ipc_checked_div_pos_typed
    simp only [show ¬ ((256 : Int) ≤ 0) by omega, ↓reduceDIte, Int.fdiv_eq_ediv, Int.fmod_eq_emod]
    rw [get_u8_in_bounds _ p (by omega) (by rw [put_u8_len, put_u8_len]; omega),
        get_u8_in_bounds _ (p + 1) (by omega) (by rw [put_u8_len, put_u8_len]; omega),
        put_u8_ref_ne _ (p + 1) p _ (by omega) (by omega),
        put_u8_ref_same _ p _ (by omega) (by omega) (by omega) (by omega),
        put_u8_ref_same _ (p + 1) _ (by omega) (by rw [put_u8_len]; omega) (by omega) (by omega)]
    omega
  · intro hp0 hp1
    rw [get_i64_in_bounds _ p hp0 (by rw [put_i64_len]; exact hp1)]
    exact put_i64_ref_same mt p v hp0 hp1
  · intro hj hout; exact put_le64_ref_outside buf p v j hj hout
  · intro hhi
    unfold arrow_ipc_checked_get_le_u60_typed; dsimp only
    simp only [hhi, ↓reduceDIte]
  · intro h0 h1
    unfold arrow_ipc_checked_get_le_i16_typed; dsimp only; split <;> omega
  · intro h0 h1
    unfold arrow_ipc_checked_get_le_i32_typed; dsimp only; split <;> omega
  · intro hout
    unfold arrow_ipc_checked_dict_id_bit_typed
    have hnd : ¬ ((decide (id ≥ 0) && decide (id ≤ 57)) = true) := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [hnd, Bool.false_eq_true, ↓reduceDIte]

/-- Theorem 3: `clear-short-meta` clears every slot `0..len(mt)-1` to `-1` while preserving
    length; `meta-write` & `meta-fail` populate all 10 slots cleanly on `len >= 10` and clear
    short metadata vectors on `len < 10`. -/
theorem arrow_clear_short_meta_and_meta_fail_universal
    (mt : List Int) (e j : Int) :
    (aI64VecLenTyped (arrow_ipc_checked_clear_short_meta_typed mt) = aI64VecLenTyped mt) ∧
    (0 ≤ j → j < aI64VecLenTyped mt →
      aI64VecRefTyped (arrow_ipc_checked_clear_short_meta_typed mt) j = -1) ∧
    (10 ≤ aI64VecLenTyped mt → e < 0 →
      arrow_ipc_checked_arrow_meta_rc_typed (arrow_ipc_checked_meta_fail_typed mt e) = e ∧
      (∀ k : Int, 1 ≤ k → k < 10 →
        aI64VecRefTyped (arrow_ipc_checked_meta_fail_typed mt e) k = -1)) ∧
    (aI64VecLenTyped mt < 10 → 0 ≤ j → j < aI64VecLenTyped mt →
      aI64VecRefTyped (arrow_ipc_checked_meta_fail_typed mt e) j = -1) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · unfold arrow_ipc_checked_clear_short_meta_typed; dsimp only; split
    · rfl
    · exact clear_short_meta_loop_len mt 0 (aI64VecLenTyped mt) (by omega)
  · intro hj0 hj1
    unfold arrow_ipc_checked_clear_short_meta_typed; dsimp only
    simp only [show ¬ (aI64VecLenTyped mt ≤ 0) by omega, ↓reduceDIte]
    rw [clear_short_meta_loop_ref mt 0 (aI64VecLenTyped mt) j (by omega) (by omega) hj0 hj1]
    simp only [show (0 : Int) ≤ j ∧ j < 0 + aI64VecLenTyped mt by omega, and_self, ↓reduceIte]
  · intro hm he
    unfold arrow_ipc_checked_meta_fail_typed
    refine ⟨?_, fun k hk1 hk10 => ?_⟩
    · rw [meta_rc_in_bounds _ (by rw [meta_write_len]; exact hm),
          meta_write_ref mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) 0 (by omega) (by omega)]
      simp only [↓reduceIte, show ¬ (e ≥ 0) by omega]
    · rw [meta_write_ref mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) k (by omega) (by omega)]
      have hcases : k = 1 ∨ k = 2 ∨ k = 3 ∨ k = 4 ∨ k = 5 ∨ k = 6 ∨ k = 7 ∨ k = 8 ∨ k = 9 := by omega
      rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> rfl
  · intro hm hj0 hj1
    unfold arrow_ipc_checked_meta_fail_typed arrow_ipc_checked_meta_write_typed
    rw [dite_eq_left hm]
    unfold arrow_ipc_checked_clear_short_meta_typed; dsimp only
    simp only [show ¬ (aI64VecLenTyped mt ≤ 0) by omega, ↓reduceDIte]
    rw [clear_short_meta_loop_ref mt 0 (aI64VecLenTyped mt) j (by omega) (by omega) hj0 hj1]
    simp only [show (0 : Int) ≤ j ∧ j < 0 + aI64VecLenTyped mt by omega, and_self, ↓reduceIte]

/-- Theorem 4: Top-level `arrow-validate-into` lower-bound argument guards (`-1`), short-meta
    clearing (`< 10`), universal exact piecewise & monotonic `max-buffers-cap` over ALL `Int`,
    and `arrow-valid?` iff `rc >= 0`. -/
theorem arrow_validate_args_short_meta_and_max_fixnum_universal
    (buf mt : List Int) (pos end_v flags maxMsgs maxFields maxRows maxNodes maxMeta maxBody : Int) :
    (aI64VecLenTyped mt < 10 →
      let res := arrow_ipc_checked_arrow_validate_into_typed buf pos end_v flags
                   maxMsgs maxFields maxRows maxNodes maxMeta maxBody mt
      aI64VecLenTyped res = aI64VecLenTyped mt ∧
      arrow_ipc_checked_arrow_meta_rc_typed res = -1 ∧
      (∀ j : Int, 0 ≤ j → j < aI64VecLenTyped mt → aI64VecRefTyped res j = -1)) ∧
    (10 ≤ aI64VecLenTyped mt →
      (arrow_ipc_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = false ∨
       arrow_ipc_checked_arrow_flags_valid_p_typed flags = false ∨
       maxMsgs ≤ 0 ∨ maxFields ≤ 0 ∨ maxRows < 0 ∨ maxNodes ≤ 0 ∨ maxMeta ≤ 0 ∨ maxBody < 0) →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_arrow_validate_into_typed buf pos end_v flags
          maxMsgs maxFields maxRows maxNodes maxMeta maxBody mt) = -1) ∧
    ((∀ n : Int, n ≤ 384307168202282325 → arrow_ipc_checked_max_buffers_cap_typed n = n * 3) ∧
     (∀ n : Int, n > 384307168202282325 → arrow_ipc_checked_max_buffers_cap_typed n = 1152921504606846975) ∧
     (∀ a b : Int, 0 ≤ a → a ≤ b →
       arrow_ipc_checked_max_buffers_cap_typed a ≤ arrow_ipc_checked_max_buffers_cap_typed b)) ∧
    (arrow_ipc_checked_arrow_valid_p_typed buf pos end_v flags
      maxMsgs maxFields maxRows maxNodes maxMeta maxBody = true ↔
      arrow_ipc_checked_arrow_validate_typed buf pos end_v flags
        maxMsgs maxFields maxRows maxNodes maxMeta maxBody ≥ 0) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hlt
    dsimp only
    unfold arrow_ipc_checked_arrow_validate_into_typed
    simp only [hlt, ↓reduceDIte]
    have hcl := arrow_clear_short_meta_and_meta_fail_universal mt (-1)
    refine ⟨(hcl 0).1, ?_, fun j hj0 hj1 => (hcl j).2.1 hj0 hj1⟩
    unfold arrow_ipc_checked_arrow_meta_rc_typed
    rw [(hcl 0).1]; simp only [hlt, ↓reduceDIte]
  · intro hm hbad
    have hv : arrow_ipc_checked_arrow_validate_into_typed buf pos end_v flags
        maxMsgs maxFields maxRows maxNodes maxMeta maxBody mt =
        arrow_ipc_checked_meta_fail_typed mt (-1) := by
      unfold arrow_ipc_checked_arrow_validate_into_typed
      simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
      have hc : (if _h : (!arrow_ipc_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v) = true then true
        else if _h : (!arrow_ipc_checked_arrow_flags_valid_p_typed flags) = true then true
        else if _h : maxMsgs ≤ 0 then true
        else if _h : maxFields ≤ 0 then true
        else if _h : maxRows < 0 then true
        else if _h : maxNodes ≤ 0 then true
        else if _h : maxMeta ≤ 0 then true
        else decide (maxBody < 0)) = true := by
        rcases hbad with h | h | h | h | h | h | h | h
        · simp only [h, Bool.not_false, ↓reduceDIte]
        · split
          · rfl
          · simp only [h, Bool.not_false, ↓reduceDIte]
        · repeat (first | (simp only [h, ↓reduceDIte]) | (split; · rfl))
        · repeat (first | (simp only [h, ↓reduceDIte]) | (split; · rfl))
        · repeat (first | (simp only [h, ↓reduceDIte]) | (split; · rfl))
        · repeat (first | (simp only [h, ↓reduceDIte]) | (split; · rfl))
        · repeat (first | (simp only [h, ↓reduceDIte]) | (split; · rfl))
        · repeat (first | (simp only [h, decide_true]) | (split; · rfl))
      simp only [hc, ↓reduceDIte]
    rw [hv]; exact meta_fail_rc mt (-1) hm (by omega)
  · refine ⟨?_, ?_, ?_⟩
    · intro n hn; unfold arrow_ipc_checked_max_buffers_cap_typed
      simp only [show ¬ (n > 384307168202282325) by omega, ↓reduceDIte]
    · intro n hn; unfold arrow_ipc_checked_max_buffers_cap_typed
      simp only [hn, ↓reduceDIte]
    · intro a b ha hab; unfold arrow_ipc_checked_max_buffers_cap_typed
      split <;> split <;> omega
  · unfold arrow_ipc_checked_arrow_valid_p_typed
    simp only [decide_eq_true_eq]

/-- Theorem 5: Arrow IPC File `ARROW1\0\0` magic detection, truncated `< 4` rejection (`-2`),
    and stream rejection under `ARROW-FLAG-REQUIRE-FILE` (`bit 1 -> -2`). -/
theorem arrow_file_magic_and_short_input_universal
    (buf mt : List Int) (pos end_v flags maxMsgs maxFields maxRows maxNodes maxMeta maxBody : Int) :
    (arrow_ipc_checked_arrow_has_file_magic_p_typed buf pos end_v = true ↔
      arrow_ipc_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true ∧
      end_v - pos ≥ 8 ∧
      arrow_ipc_checked_match_arrow1_p_typed buf pos = true ∧
      arrow_ipc_checked_get_u8_typed buf (pos + 6) = 0 ∧
      arrow_ipc_checked_get_u8_typed buf (pos + 7) = 0) ∧
    (10 ≤ aI64VecLenTyped mt →
      arrow_ipc_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true →
      arrow_ipc_checked_arrow_flags_valid_p_typed flags = true →
      0 < maxMsgs → 0 < maxFields → 0 ≤ maxRows → 0 < maxNodes → 0 < maxMeta → 0 ≤ maxBody →
      end_v - pos < 4 →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_arrow_validate_into_typed buf pos end_v flags
          maxMsgs maxFields maxRows maxNodes maxMeta maxBody mt) = -2) ∧
    (10 ≤ aI64VecLenTyped mt →
      arrow_ipc_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true →
      arrow_ipc_checked_arrow_flags_valid_p_typed flags = true →
      0 < maxMsgs → 0 < maxFields → 0 ≤ maxRows → 0 < maxNodes → 0 < maxMeta → 0 ≤ maxBody →
      end_v - pos ≥ 4 →
      (end_v - pos < 6 ∨ arrow_ipc_checked_match_arrow1_p_typed buf pos = false) →
      arrow_ipc_checked_flag_set_p_typed flags 1 = true →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_arrow_validate_into_typed buf pos end_v flags
          maxMsgs maxFields maxRows maxNodes maxMeta maxBody mt) = -2) := by
  refine ⟨?_, ?_, ?_⟩
  · unfold arrow_ipc_checked_arrow_has_file_magic_p_typed
    constructor
    · intro h
      split at h
      · split at h
        · split at h
          · split at h
            · simp only [decide_eq_true_eq] at h
              exact ⟨‹_›, ‹_›, ‹_›, ‹_›, h⟩
            · cases h
          · cases h
        · cases h
      · cases h
    · rintro ⟨h1, h2, h3, h4, h5⟩
      simp only [h1, h2, h3, h4, h5, ↓reduceDIte, decide_true]
  · intro hm hcb hfl h1 h2 h3 h4 h5 h6 hshort
    have hv : arrow_ipc_checked_arrow_validate_into_typed buf pos end_v flags
        maxMsgs maxFields maxRows maxNodes maxMeta maxBody mt =
        arrow_ipc_checked_meta_fail_typed mt (-2) := by
      unfold arrow_ipc_checked_arrow_validate_into_typed
      simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfl,
                 Bool.not_true, Bool.false_eq_true,
                 show ¬ (maxMsgs ≤ 0) by omega, show ¬ (maxFields ≤ 0) by omega,
                 show ¬ (maxRows < 0) by omega, show ¬ (maxNodes ≤ 0) by omega,
                 show ¬ (maxMeta ≤ 0) by omega, show ¬ (maxBody < 0) by omega,
                 decide_false, hshort, ↓reduceDIte]
    rw [hv]; exact meta_fail_rc mt (-2) hm (by omega)
  · intro hm hcb hfl h1 h2 h3 h4 h5 h6 hlen hno_magic hreq
    have hv : arrow_ipc_checked_arrow_validate_into_typed buf pos end_v flags
        maxMsgs maxFields maxRows maxNodes maxMeta maxBody mt =
        arrow_ipc_checked_meta_fail_typed mt (-2) := by
      unfold arrow_ipc_checked_arrow_validate_into_typed
      have hfile : (if _h : end_v - pos ≥ 6 then arrow_ipc_checked_match_arrow1_p_typed buf pos else false) = false := by
        rcases hno_magic with h | h
        · simp only [show ¬ (end_v - pos ≥ 6) by omega, ↓reduceDIte]
        · split
          · exact h
          · rfl
      simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfl,
                 Bool.not_true, Bool.false_eq_true,
                 show ¬ (maxMsgs ≤ 0) by omega, show ¬ (maxFields ≤ 0) by omega,
                 show ¬ (maxRows < 0) by omega, show ¬ (maxNodes ≤ 0) by omega,
                 show ¬ (maxMeta ≤ 0) by omega, show ¬ (maxBody < 0) by omega,
                 decide_false, show ¬ (end_v - pos < 4) by omega, hfile, hreq, ↓reduceDIte]
    rw [hv]; exact meta_fail_rc mt (-2) hm (by omega)

/-- Theorem 6: Safe FlatBuffers `fb-verify-table` and `fb-root` soundness:
    every accepted table is 4-byte aligned, strictly inside `[base+4 .. mend-4]`, with
    2-byte aligned non-overlapping vtable and table bounds; any violation returns `-5`. -/
theorem arrow_fb_verify_table_and_root_soundness_universal
    (buf : List Int) (base mend toff : Int) :
    (arrow_ipc_checked_fb_verify_table_typed buf base mend toff ≥ 0 →
      arrow_ipc_checked_fb_verify_table_typed buf base mend toff = toff ∧
      base + 4 ≤ toff ∧ toff ≤ mend - 4 ∧ (toff - base) % 4 = 0 ∧
      let vt := toff - arrow_ipc_checked_get_le_i32_typed buf toff
      let vtlen := arrow_ipc_checked_get_le16_typed buf vt
      let tlen := arrow_ipc_checked_get_le16_typed buf (vt + 2)
      base + 4 ≤ vt ∧ vt ≤ mend - 4 ∧ (vt - base) % 2 = 0 ∧
      4 ≤ vtlen ∧ vtlen % 2 = 0 ∧ vt + vtlen ≤ mend ∧
      4 ≤ tlen ∧ toff + tlen ≤ mend ∧
      ¬ (vt < toff + tlen ∧ toff < vt + vtlen)) ∧
    (mend - base < 8 → arrow_ipc_checked_fb_root_typed buf base mend = -5) ∧
    (mend - base ≥ 8 →
      let uoff := arrow_ipc_checked_get_le32_typed buf base
      (uoff < 4 ∨ uoff > mend - base) →
      arrow_ipc_checked_fb_root_typed buf base mend = -5) ∧
    (mend - base ≥ 8 →
      let uoff := arrow_ipc_checked_get_le32_typed buf base
      4 ≤ uoff → uoff ≤ mend - base →
      arrow_ipc_checked_fb_root_typed buf base mend =
        arrow_ipc_checked_fb_verify_table_typed buf base mend (base + uoff)) ∧
    -- Adjacent vtable and object ranges are disjoint, not an overlap.
    arrow_ipc_checked_fb_root_typed [8,0,0,0,4,0,4,0,4,0,0,0] 0 12 = 8 := by
  refine ⟨?_, ?_, ?_, ?_, by decide +kernel⟩
  · intro hok
    unfold arrow_ipc_checked_fb_verify_table_typed at hok ⊢
    split at hok
    · omega
    · rename_i h1
      dsimp only at hok ⊢
      split at hok
      · omega
      · rename_i h2
        split at hok
        · omega
        · rename_i h3
          simp only [h1, h2, h3, Bool.false_eq_true, ↓reduceDIte]
          simp only [Bool.or_eq_true, Bool.and_eq_true, Bool.not_eq_true',
                     decide_eq_true_eq, decide_eq_false_iff_not, Int.fmod_eq_emod,
                     show (0 : Int) ≤ 4 by omega, show (0 : Int) ≤ 2 by omega,
                     true_or, ↓reduceIte, Int.add_zero] at h1 h2 h3
          refine ⟨trivial, by omega, by omega, by omega, by omega, by omega, by omega,
                  by omega, by omega, by omega, by omega, by omega, by omega⟩
  · intro hlt
    unfold arrow_ipc_checked_fb_root_typed; simp only [hlt, ↓reduceDIte]
  · intro hge uoff hbad
    unfold arrow_ipc_checked_fb_root_typed; dsimp only
    simp only [show ¬ (mend - base < 8) by omega, ↓reduceDIte]
    have hc : (decide (arrow_ipc_checked_get_le32_typed buf base < 4) ||
               decide (arrow_ipc_checked_get_le32_typed buf base > mend - base)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
    simp only [hc, ↓reduceDIte]
  · intro hge uoff hlo hhi
    unfold arrow_ipc_checked_fb_root_typed; dsimp only
    simp only [show ¬ (mend - base < 8) by omega, ↓reduceDIte]
    have hc : ¬ ((decide (arrow_ipc_checked_get_le32_typed buf base < 4) ||
                  decide (arrow_ipc_checked_get_le32_typed buf base > mend - base)) = true) := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]; rfl

/-- Theorem 7: FlatBuffers natural alignment (`aligned-to?`), `fb-field-off` alignment & bounds,
    `fb-ref-target`, `fb-subtable`, `fb-vector-len` header and nonempty data alignment,
    empty vector acceptance and overflow-safe sizing,
    and `fb-string-ok?` strict `< room` plus mandatory trailing NUL byte (`buf[str_off+4+slen] == 0`). -/
theorem arrow_fb_field_ref_subtable_vector_string_universal
    (buf : List Int) (base mend toff slot fsize voff esize ealign soff : Int) :
    ((arrow_ipc_checked_aligned_to_p_typed (toff - base) 2 = true ↔ (toff - base) % 2 = 0) ∧
     (arrow_ipc_checked_aligned_to_p_typed (toff - base) 4 = true ↔ (toff - base) % 4 = 0) ∧
     (arrow_ipc_checked_aligned_to_p_typed (toff - base) 8 = true ↔ (toff - base) % 8 = 0)) ∧
    (arrow_ipc_checked_fb_field_off_typed buf base mend toff slot fsize > 0 →
      let fp := arrow_ipc_checked_fb_field_off_typed buf base mend toff slot fsize
      let falign := if fsize > 8 then 8 else fsize
      toff + 4 ≤ fp ∧ fp + fsize ≤ mend ∧
      arrow_ipc_checked_aligned_to_p_typed (fp - base) falign = true) ∧
    (arrow_ipc_checked_fb_field_off_typed buf base mend toff slot 4 ≤ 0 →
      arrow_ipc_checked_fb_ref_target_typed buf base mend toff slot =
        arrow_ipc_checked_fb_field_off_typed buf base mend toff slot 4) ∧
    (arrow_ipc_checked_fb_ref_target_typed buf base mend toff slot > 0 →
      arrow_ipc_checked_fb_subtable_typed buf base mend toff slot =
        arrow_ipc_checked_fb_verify_table_typed buf base mend
          (arrow_ipc_checked_fb_ref_target_typed buf base mend toff slot)) ∧
    (arrow_ipc_checked_fb_vector_len_typed buf base mend voff esize ealign ≥ 0 →
      0 < esize ∧ 0 < ealign ∧ base + 4 ≤ voff ∧ voff ≤ mend - 4 ∧ (voff - base) % 4 = 0 ∧
      (arrow_ipc_checked_get_le32_typed buf voff > 0 →
        arrow_ipc_checked_aligned_to_p_typed (voff + 4 - base) ealign = true) ∧
      arrow_ipc_checked_fb_vector_len_typed buf base mend voff esize ealign ≤
        (mend - voff - 4) / esize) ∧
    (0 < esize → 0 < ealign → base + 4 ≤ voff → voff ≤ mend - 4 → (voff - base) % 4 = 0 →
      arrow_ipc_checked_get_le32_typed buf voff = 0 →
      arrow_ipc_checked_fb_vector_len_typed buf base mend voff esize ealign = 0) ∧
    (arrow_ipc_checked_fb_string_ok_p_typed buf base mend soff = true →
      base + 4 ≤ soff ∧ soff ≤ mend - 4 ∧ (soff - base) % 4 = 0 ∧
      arrow_ipc_checked_get_le32_typed buf soff < mend - soff - 4 ∧
      arrow_ipc_checked_get_u8_typed buf (soff + 4 + arrow_ipc_checked_get_le32_typed buf soff) = 0) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · refine ⟨?_, ?_, ?_⟩
    · unfold arrow_ipc_checked_aligned_to_p_typed
      simp only [↓reduceDIte, decide_eq_true_eq, Int.fmod_eq_emod, show (0 : Int) ≤ 2 by omega, true_or, ↓reduceIte, Int.add_zero]
    · unfold arrow_ipc_checked_aligned_to_p_typed
      simp only [show ¬ ((4 : Int) = 2) by omega, ↓reduceDIte, decide_eq_true_eq, Int.fmod_eq_emod, show (0 : Int) ≤ 4 by omega, true_or, ↓reduceIte, Int.add_zero]
    · unfold arrow_ipc_checked_aligned_to_p_typed
      simp only [show ¬ ((8 : Int) = 2) by omega, show ¬ ((8 : Int) = 4) by omega, ↓reduceDIte, decide_eq_true_eq, Int.fmod_eq_emod, show (0 : Int) ≤ 8 by omega, true_or, ↓reduceIte, Int.add_zero]
  · intro hpos
    unfold arrow_ipc_checked_fb_field_off_typed at hpos ⊢
    dsimp only at hpos ⊢
    let vt := toff - arrow_ipc_checked_get_le_i32_typed buf toff
    let vtlen := arrow_ipc_checked_get_le16_typed buf vt
    let tlen := arrow_ipc_checked_get_le16_typed buf (vt + 2)
    let soff := 4 + slot * 2
    let falign := if _h : fsize > 8 then 8 else fsize
    by_cases h1 : soff + 2 > vtlen
    · rw [dite_eq_left h1] at hpos; omega
    · rw [dite_eq_right h1] at hpos ⊢
      let foff := arrow_ipc_checked_get_le16_typed buf (vt + soff)
      by_cases h2 : foff = 0
      · rw [dite_eq_left h2] at hpos; omega
      · rw [dite_eq_right h2] at hpos ⊢
        by_cases hlo : foff < 4
        · simp only [foff, vt, soff] at hlo; simp only [hlo, ↓reduceDIte] at hpos; omega
        · by_cases hhi1 : foff > tlen - fsize
          · simp only [foff, vt, soff, tlen] at hlo hhi1; simp only [hlo, hhi1, ↓reduceDIte] at hpos; omega
          · by_cases hhi2 : toff + foff > mend - fsize
            · simp only [foff, vt, soff, tlen] at hlo hhi1 hhi2; simp only [hlo, hhi1, hhi2, ↓reduceDIte] at hpos; omega
            · by_cases hal : arrow_ipc_checked_aligned_to_p_typed (toff + foff - base) falign = true
              · have hnf : ¬ ((!arrow_ipc_checked_aligned_to_p_typed (toff + foff - base) falign) = true) := by
                  simp only [hal, Bool.not_true, Bool.false_eq_true, not_false_eq_true]
                simp only [foff, vt, soff, tlen, falign] at hlo hhi1 hhi2 hnf
                simp only [hlo, hhi1, hhi2, hnf, Bool.false_eq_true, ↓reduceDIte] at hpos ⊢
                refine ⟨by omega, by omega, ?_⟩
                dsimp only [falign, foff, vt, soff] at hal
                by_cases hfs : fsize > 8
                · simp only [hfs, ↓reduceDIte, ↓reduceIte] at hal ⊢; exact hal
                · simp only [hfs, ↓reduceDIte, ↓reduceIte] at hal ⊢; exact hal
              · have hnf : (!arrow_ipc_checked_aligned_to_p_typed (toff + foff - base) falign) = true := by
                  cases hh : arrow_ipc_checked_aligned_to_p_typed (toff + foff - base) falign
                  · rfl
                  · exact absurd hh hal
                simp only [foff, vt, soff, tlen, falign] at hlo hhi1 hhi2 hnf
                simp only [hlo, hhi1, hhi2, hnf, Bool.false_eq_true, ↓reduceDIte] at hpos; omega
  · intro hle
    unfold arrow_ipc_checked_fb_ref_target_typed; dsimp only
    simp only [hle, ↓reduceDIte]
  · intro hgt
    unfold arrow_ipc_checked_fb_subtable_typed; dsimp only
    simp only [show ¬ (arrow_ipc_checked_fb_ref_target_typed buf base mend toff slot ≤ 0) by omega, ↓reduceDIte]
  · intro hok
    unfold arrow_ipc_checked_fb_vector_len_typed at hok ⊢
    dsimp only at hok ⊢
    split at hok; · omega
    rename_i hhdr
    rw [dite_eq_right hhdr]
    simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not,
               Int.fmod_eq_emod, show (0 : Int) ≤ 4 by omega, true_or, ↓reduceIte, Int.add_zero] at hhdr
    refine ⟨by omega, by omega, by omega, by omega, by omega, ?_, ?_⟩
    · intro hpos
      rw [dite_eq_left hpos] at hok
      cases ha : arrow_ipc_checked_aligned_to_p_typed (voff + 4 - base) ealign
      · rw [ha, dite_eq_left (by decide)] at hok; omega
      · rfl
    · unfold arrow_ipc_checked_div_pos_typed at hok ⊢
      simp only [show ¬ (esize ≤ 0) by omega, ↓reduceDIte, Int.fdiv_eq_ediv,
                 show (0 : Int) ≤ esize by omega, true_or, ↓reduceIte, Int.sub_zero] at hok ⊢
      by_cases h : (if _h : arrow_ipc_checked_get_le32_typed buf voff > 0 then
          !arrow_ipc_checked_aligned_to_p_typed (voff + 4 - base) ealign else false) = true
      · rw [dite_eq_left h] at hok; omega
      rw [dite_eq_right h] at hok ⊢
      split at hok; · omega
      rename_i hfit
      rw [dite_eq_right hfit]; omega
  · intro hs ha hlo hhi hal hzero
    unfold arrow_ipc_checked_fb_vector_len_typed; dsimp only
    rw [dite_eq_right (by
      simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not, Int.fmod_eq_emod]
      omega), hzero, dite_eq_right (by rw [dite_eq_right (by omega)]; decide)]
    unfold arrow_ipc_checked_div_pos_typed
    simp only [show ¬ (esize ≤ 0) by omega, ↓reduceDIte, Int.fdiv_eq_ediv,
               show (0 : Int) ≤ esize by omega, true_or, ↓reduceIte, Int.sub_zero]
    rw [dite_eq_right (Int.not_lt.mpr (Int.ediv_nonneg (by omega) (by omega)))]
  · intro hok
    unfold arrow_ipc_checked_fb_string_ok_p_typed at hok
    split at hok; · cases hok
    rename_i h1
    dsimp only at hok
    simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq,
               decide_eq_false_iff_not, Int.fmod_eq_emod,
               show (0 : Int) ≤ 4 by omega, true_or, ↓reduceIte, Int.add_zero] at h1
    split at hok
    · rename_i hslen
      simp only [decide_eq_true_eq] at hok
      exact ⟨by omega, by omega, by omega, by omega, hok⟩
    · cases hok

/-- Theorem 8: FlatBuffers typed optional field getters (`fb-get-u8`, `fb-get-i16`, `fb-get-i32`,
    `fb-get-u60`) and `KeyValue` custom_metadata vector verifier (`validate-kv-at`, `validate-kv-loop`,
    `validate-kv-vec` `-5`/`-10` budget guards). -/
theorem arrow_fb_getters_and_kv_universal
    (buf : List Int) (base mend toff slot dflt ep vdata i cnt remKv rem : Int) (hrem : rem ≥ 0) :
    (arrow_ipc_checked_fb_field_off_typed buf base mend toff slot 1 = 0 →
      arrow_ipc_checked_fb_get_u8_typed buf base mend toff slot dflt = dflt) ∧
    (arrow_ipc_checked_fb_field_off_typed buf base mend toff slot 1 < 0 →
      arrow_ipc_checked_fb_get_u8_typed buf base mend toff slot dflt = -5) ∧
    (arrow_ipc_checked_fb_field_off_typed buf base mend toff slot 2 = 0 →
      arrow_ipc_checked_fb_get_i16_typed buf base mend toff slot dflt = dflt) ∧
    (arrow_ipc_checked_fb_field_off_typed buf base mend toff slot 2 < 0 →
      arrow_ipc_checked_fb_get_i16_typed buf base mend toff slot dflt = -99999) ∧
    (arrow_ipc_checked_fb_field_off_typed buf base mend toff slot 4 = 0 →
      arrow_ipc_checked_fb_get_i32_typed buf base mend toff slot dflt = dflt) ∧
    (arrow_ipc_checked_fb_field_off_typed buf base mend toff slot 4 < 0 →
      arrow_ipc_checked_fb_get_i32_typed buf base mend toff slot dflt = -9999999999) ∧
    (arrow_ipc_checked_fb_field_off_typed buf base mend toff slot 8 = 0 →
      arrow_ipc_checked_fb_get_u60_typed buf base mend toff slot dflt = dflt) ∧
    (arrow_ipc_checked_fb_field_off_typed buf base mend toff slot 8 < 0 →
      arrow_ipc_checked_fb_get_u60_typed buf base mend toff slot dflt = -5) ∧
    ((arrow_ipc_checked_get_le32_typed buf ep < 4 ∨ arrow_ipc_checked_get_le32_typed buf ep > mend - ep) →
      arrow_ipc_checked_validate_kv_at_typed buf base mend ep = -5) ∧
    (i ≥ cnt →
      arrow_ipc_checked_validate_kv_loop_typed buf base mend vdata i cnt remKv rem hrem = remKv) ∧
    (i < cnt → (rem = 0 ∨ remKv ≤ 0) →
      arrow_ipc_checked_validate_kv_loop_typed buf base mend vdata i cnt remKv rem hrem = -10) ∧
    (arrow_ipc_checked_fb_ref_target_typed buf base mend toff slot = 0 →
      arrow_ipc_checked_validate_kv_vec_typed buf base mend toff slot remKv = remKv) ∧
    (arrow_ipc_checked_fb_ref_target_typed buf base mend toff slot < 0 →
      arrow_ipc_checked_validate_kv_vec_typed buf base mend toff slot remKv = -5) ∧
    (let eu := arrow_ipc_checked_get_le32_typed buf ep
     4 ≤ eu → eu ≤ mend - ep →
     let kt := arrow_ipc_checked_fb_verify_table_typed buf base mend (ep + eu)
     kt ≥ 0 →
     let koff := arrow_ipc_checked_fb_ref_target_typed buf base mend kt 0
     let voff := arrow_ipc_checked_fb_ref_target_typed buf base mend kt 1
     koff ≠ -5 → voff ≠ -5 → koff > 0 →
     arrow_ipc_checked_fb_string_ok_p_typed buf base mend koff = false →
      arrow_ipc_checked_validate_kv_at_typed buf base mend ep = -5) ∧
    (let kv := arrow_ipc_checked_fb_ref_target_typed buf base mend toff slot
     kv > 0 →
     let kcnt := arrow_ipc_checked_fb_vector_len_typed buf base mend kv 4 4
     kcnt ≥ 0 → kcnt > remKv →
      arrow_ipc_checked_validate_kv_vec_typed buf base mend toff slot remKv = -10) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro h; unfold arrow_ipc_checked_fb_get_u8_typed; dsimp only; simp only [h, ↓reduceDIte]
  · intro h; unfold arrow_ipc_checked_fb_get_u8_typed; dsimp only
    simp only [show ¬ (arrow_ipc_checked_fb_field_off_typed buf base mend toff slot 1 = 0) by omega, h, ↓reduceDIte]
  · intro h; unfold arrow_ipc_checked_fb_get_i16_typed; dsimp only; simp only [h, ↓reduceDIte]
  · intro h; unfold arrow_ipc_checked_fb_get_i16_typed; dsimp only
    simp only [show ¬ (arrow_ipc_checked_fb_field_off_typed buf base mend toff slot 2 = 0) by omega, h, ↓reduceDIte]
  · intro h; unfold arrow_ipc_checked_fb_get_i32_typed; dsimp only; simp only [h, ↓reduceDIte]
  · intro h; unfold arrow_ipc_checked_fb_get_i32_typed; dsimp only
    simp only [show ¬ (arrow_ipc_checked_fb_field_off_typed buf base mend toff slot 4 = 0) by omega, h, ↓reduceDIte]
  · intro h; unfold arrow_ipc_checked_fb_get_u60_typed; dsimp only; simp only [h, ↓reduceDIte]
  · intro h; unfold arrow_ipc_checked_fb_get_u60_typed; dsimp only
    simp only [show ¬ (arrow_ipc_checked_fb_field_off_typed buf base mend toff slot 8 = 0) by omega, h, ↓reduceDIte]
  · intro hbad; unfold arrow_ipc_checked_validate_kv_at_typed; dsimp only
    have hc : (decide (arrow_ipc_checked_get_le32_typed buf ep < 4) ||
               decide (arrow_ipc_checked_get_le32_typed buf ep > mend - ep)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
    simp only [hc, ↓reduceDIte]
  · intro hge; rw [arrow_ipc_checked_validate_kv_loop_typed]; simp only [hge, ↓reduceDIte]
  · intro hlt hstop; rw [arrow_ipc_checked_validate_kv_loop_typed]
    simp only [show ¬ (i ≥ cnt) by omega, ↓reduceDIte]
    rcases hstop with hr0 | hkv0
    · simp only [show rem ≤ 0 by omega, ↓reduceDIte]
    · split
      · rfl
      · simp only [hkv0, ↓reduceDIte]
  · intro h0; unfold arrow_ipc_checked_validate_kv_vec_typed; dsimp only; simp only [h0, ↓reduceDIte]
  · intro hlt; unfold arrow_ipc_checked_validate_kv_vec_typed; dsimp only
    simp only [show ¬ (arrow_ipc_checked_fb_ref_target_typed buf base mend toff slot = 0) by omega, hlt, ↓reduceDIte]
  · intro eu h4 hle kt hkt koff voff hk5 hv5 hkpos hbad
    unfold arrow_ipc_checked_validate_kv_at_typed; extract_lets
    have hc1 : ¬ ((decide (eu < 4) || decide (eu > mend - ep)) = true) := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    have hc2 : ¬ (kt < 0) := by omega
    have hc3 : ¬ ((decide (koff = -5) || decide (voff = -5)) = true) := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    have hc4 : (if _h : koff > 0 then !(arrow_ipc_checked_fb_string_ok_p_typed buf base mend koff) else false) = true := by
      simp only [hkpos, ↓reduceDIte, hbad, Bool.not_false]
    rw [dite_eq_right hc1, dite_eq_right hc2, dite_eq_right hc3, dite_eq_left hc4]
  · intro kv hkv kcnt hkc0 hgt
    unfold arrow_ipc_checked_validate_kv_vec_typed; extract_lets
    rw [dite_eq_right (show ¬ (kv = 0) by omega), dite_eq_right (show ¬ (kv < 0) by omega),
        dite_eq_right (show ¬ (kcnt < 0) by omega), dite_eq_left hgt]

/-- Theorem 9: Arrow IPC MetadataVersion (`0..4`) and `ARROW-FLAG-REQUIRE-V5` policy (`-6`). -/
theorem arrow_check_version_universal (ver flags : Int) :
    (arrow_ipc_checked_check_version_typed ver flags = 0 ↔
      0 ≤ ver ∧ ver ≤ 4 ∧ (arrow_ipc_checked_flag_set_p_typed flags 2 = true → ver = 4)) ∧
    (arrow_ipc_checked_check_version_typed ver flags = 0 ∨
      arrow_ipc_checked_check_version_typed ver flags = -6) := by
  unfold arrow_ipc_checked_check_version_typed
  constructor
  · split
    · rename_i h1
      simp only [Bool.or_eq_true, decide_eq_true_eq] at h1
      constructor <;> intro h <;> omega
    · rename_i h1
      simp only [Bool.or_eq_true, decide_eq_true_eq] at h1
      split
      · rename_i h2
        simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_false_iff_not] at h2
        constructor
        · intro h; omega
        · intro h; exact absurd (h.2.2 h2.1) h2.2
      · rename_i h2
        simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_false_iff_not] at h2
        constructor
        · intro _; refine ⟨by omega, by omega, fun hf => ?_⟩
          by_cases hv : ver = 4
          · exact hv
          · exact absurd ⟨hf, hv⟩ h2
        · intro _; rfl
  · split
    · exact Or.inr rfl
    · split
      · exact Or.inr rfl
      · exact Or.inl rfl

/-- Theorem 10: Arrow `Schema`, `Field`, `Type` (`1..26` incl. `22..26`), `DictionaryEncoding`,
    and nested depth-bounded `Field.children` validation:
    - Omitted `Field.name` (`name_off == 0`) is accepted; malformed/non-NUL `Field.name` returns `-5` (NOT `-7`),
    - `Type` union tags outside `1..26` or missing `type` table return `-7`; tags `22..26` return `0`,
    - Missing `Schema.fields` (`fv == 0`) returns `-7`; Big-Endian under `REQUIRE-LITTLE-ENDIAN` returns `-7`,
    - Field budget exhaustion (`rem-f <= 0`) and depth `> 8` (`validate-fields-d0` children) return `-10`. -/
theorem arrow_validate_field_type_dict_and_schema_universal
    (buf mt : List Int) (base mend ft ep vdata i cnt rem st flags maxFields tt : Int)
    (inDict : Bool) (hm : 10 ≤ aI64VecLenTyped mt) (hrem : rem ≥ 0) :
    ((22 ≤ tt ∧ tt ≤ 26) →
      arrow_ipc_checked_validate_type_table_typed buf base mend tt ft = 0) ∧
    ((tt < 1 ∨ tt > 26) →
      arrow_ipc_checked_validate_type_table_typed buf base mend tt ft = -7) ∧
    (arrow_ipc_checked_get_i64_typed mt 0 ≤ 0 →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_validate_field_head_typed buf base mend ep inDict mt) = -10) ∧
    (let nameOff := arrow_ipc_checked_fb_ref_target_typed buf base mend ft 0
     let nulF := arrow_ipc_checked_fb_get_u8_typed buf base mend ft 1 0
     let ftt := arrow_ipc_checked_fb_get_u8_typed buf base mend ft 2 0
     let typeTbl := arrow_ipc_checked_fb_subtable_typed buf base mend ft 3
     let dictTbl := arrow_ipc_checked_fb_subtable_typed buf base mend ft 4
     let cv := arrow_ipc_checked_fb_ref_target_typed buf base mend ft 5
     nameOff ≠ -5 → nulF ≠ -5 → ftt ≠ -5 → typeTbl ≠ -5 → dictTbl ≠ -5 → cv ≠ -5 →
     nameOff > 0 → arrow_ipc_checked_fb_string_ok_p_typed buf base mend nameOff = false →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_validate_field_table_typed buf base mend ft inDict mt) = -5) ∧
    (let nameOff := arrow_ipc_checked_fb_ref_target_typed buf base mend ft 0
     let nulF := arrow_ipc_checked_fb_get_u8_typed buf base mend ft 1 0
     let ftt := arrow_ipc_checked_fb_get_u8_typed buf base mend ft 2 0
     let typeTbl := arrow_ipc_checked_fb_subtable_typed buf base mend ft 3
     let dictTbl := arrow_ipc_checked_fb_subtable_typed buf base mend ft 4
     let cv := arrow_ipc_checked_fb_ref_target_typed buf base mend ft 5
     nameOff = 0 → nulF ≠ -5 → ftt ≠ -5 → typeTbl ≠ -5 → dictTbl ≠ -5 → cv ≠ -5 →
     (ftt < 1 ∨ ftt > 26 ∨ typeTbl = 0) →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_validate_field_table_typed buf base mend ft inDict mt) = -7) ∧
    (i < cnt → rem > 0 →
      let m1 := arrow_ipc_checked_validate_field_head_typed buf base mend (vdata + i * 4) inDict mt
      10 ≤ aI64VecLenTyped m1 →
      arrow_ipc_checked_get_i64_typed m1 0 ≥ 0 →
      arrow_ipc_checked_get_i64_typed m1 8 > 0 →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_validate_fields_d0_typed buf base mend vdata i cnt inDict mt rem hrem) = -10) ∧
    (let endian := arrow_ipc_checked_fb_get_i16_typed buf base mend st 0 0
     let fv := arrow_ipc_checked_fb_ref_target_typed buf base mend st 1
     let featV := arrow_ipc_checked_fb_ref_target_typed buf base mend st 3
     endian ≠ -99999 → fv ≠ -5 → featV ≠ -5 →
     (endian < 0 ∨ endian > 1 ∨
      (arrow_ipc_checked_flag_set_p_typed flags 16 = true ∧ endian ≠ 0) ∨ fv = 0) →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_validate_schema_table_typed buf base mend st flags maxFields mt) = -7) ∧
    (let endian := arrow_ipc_checked_fb_get_i16_typed buf base mend st 0 0
     let fv := arrow_ipc_checked_fb_ref_target_typed buf base mend st 1
     let featV := arrow_ipc_checked_fb_ref_target_typed buf base mend st 3
     (0 ≤ endian ∧ endian ≤ 1) →
     (arrow_ipc_checked_flag_set_p_typed flags 16 = true → endian = 0) →
     fv > 0 →
     (featV = 0 ∨ arrow_ipc_checked_fb_vector_len_typed buf base mend featV 8 8 ≥ 0) →
     featV ≠ -5 →
     arrow_ipc_checked_validate_kv_vec_typed buf base mend st 2 (mend - base) ≥ 0 →
     let fcnt := arrow_ipc_checked_fb_vector_len_typed buf base mend fv 4 4
     let fcap := if maxFields < mend - base then maxFields else mend - base
     fcnt > fcap → fcnt ≥ 0 →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_validate_schema_table_typed buf base mend st flags maxFields mt) = -10) ∧
    (let bw := arrow_ipc_checked_fb_get_i32_typed buf base mend ft 0 0
     let sg := arrow_ipc_checked_fb_get_u8_typed buf base mend ft 1 0
     bw ≠ -9999999999 → sg ≠ -5 →
     bw ≠ 8 → bw ≠ 16 → bw ≠ 32 → bw ≠ 64 →
      arrow_ipc_checked_validate_int_table_typed buf base mend ft = -7) ∧
    (let idFp := arrow_ipc_checked_fb_field_off_typed buf base mend ft 0 8
     let ixTbl := arrow_ipc_checked_fb_subtable_typed buf base mend ft 1
     let ord := arrow_ipc_checked_fb_get_u8_typed buf base mend ft 2 0
     let dkind := arrow_ipc_checked_fb_get_i16_typed buf base mend ft 3 0
     idFp ≠ -5 → ixTbl ≠ -5 → ord ≠ -5 → dkind ≠ -99999 → dkind ≠ 0 →
      arrow_ipc_checked_validate_dict_encoding_typed buf base mend ft = -7) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro htt
    unfold arrow_ipc_checked_validate_type_table_typed
    simp only [show ¬ (tt = 2) by omega, show ¬ (tt = 3) by omega, show ¬ (tt = 7) by omega,
               show ¬ (tt = 8) by omega, show ¬ (tt = 9) by omega, show ¬ (tt = 10) by omega,
               show ¬ (tt = 11) by omega, show ¬ (tt = 14) by omega, show ¬ (tt = 15) by omega,
               show ¬ (tt = 16) by omega, show ¬ (tt = 17) by omega, show ¬ (tt = 18) by omega,
               ↓reduceDIte]
    have hok : (decide (tt ≥ 1) && decide (tt ≤ 26)) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [hok, ↓reduceDIte]
  · intro htt
    unfold arrow_ipc_checked_validate_type_table_typed
    simp only [show ¬ (tt = 2) by omega, show ¬ (tt = 3) by omega, show ¬ (tt = 7) by omega,
               show ¬ (tt = 8) by omega, show ¬ (tt = 9) by omega, show ¬ (tt = 10) by omega,
               show ¬ (tt = 11) by omega, show ¬ (tt = 14) by omega, show ¬ (tt = 15) by omega,
               show ¬ (tt = 16) by omega, show ¬ (tt = 17) by omega, show ¬ (tt = 18) by omega,
               ↓reduceDIte]
    have hnd : ¬ ((decide (tt ≥ 1) && decide (tt ≤ 26)) = true) := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [hnd, Bool.false_eq_true, ↓reduceDIte]
  · intro hrem0
    have hv : arrow_ipc_checked_validate_field_head_typed buf base mend ep inDict mt =
        arrow_ipc_checked_meta_fail_typed mt (-10) := by
      unfold arrow_ipc_checked_validate_field_head_typed; simp only [hrem0, ↓reduceDIte]
    rw [hv]; exact meta_fail_rc mt (-10) hm (by omega)
  · intro nameOff nulF ftt typeTbl dictTbl cv h1 h2 h3 h4 h5 h6 hpos hbadstr
    have hv : arrow_ipc_checked_validate_field_table_typed buf base mend ft inDict mt =
        arrow_ipc_checked_meta_fail_typed mt (-5) := by
      unfold arrow_ipc_checked_validate_field_table_typed; extract_lets
      have hc1 : ¬ ((decide (nameOff = -5) || decide (nulF = -5) || decide (ftt = -5) ||
                     decide (typeTbl = -5) || decide (dictTbl = -5) || decide (cv = -5)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have hc2 : (if _h : nameOff > 0 then !arrow_ipc_checked_fb_string_ok_p_typed buf base mend nameOff else false) = true := by
        simp only [hpos, hbadstr, Bool.not_false, ↓reduceDIte]
      rw [dite_eq_right hc1, dite_eq_left hc2]
    rw [hv]; exact meta_fail_rc mt (-5) hm (by omega)
  · intro nameOff nulF ftt typeTbl dictTbl cv h0 h2 h3 h4 h5 h6 hbad
    have hv : arrow_ipc_checked_validate_field_table_typed buf base mend ft inDict mt =
        arrow_ipc_checked_meta_fail_typed mt (-7) := by
      unfold arrow_ipc_checked_validate_field_table_typed; extract_lets
      have hc1 : ¬ ((decide (nameOff = -5) || decide (nulF = -5) || decide (ftt = -5) ||
                     decide (typeTbl = -5) || decide (dictTbl = -5) || decide (cv = -5)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have hc2 : ¬ ((if _h : nameOff > 0 then !arrow_ipc_checked_fb_string_ok_p_typed buf base mend nameOff else false) = true) := by
        simp only [show ¬ (nameOff > 0) by omega, ↓reduceDIte, Bool.false_eq_true, not_false_eq_true]
      have hc3 : (decide (ftt < 1) || decide (ftt > 26) || decide (typeTbl = 0)) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]
        rcases hbad with ha | hb | hc
        · exact Or.inl (Or.inl ha)
        · exact Or.inl (Or.inr hb)
        · exact Or.inr hc
      rw [dite_eq_right hc1, dite_eq_right hc2, dite_eq_left hc3]
    rw [hv]; exact meta_fail_rc mt (-7) hm (by omega)
  · intro hlt hrpos m1 hm1 hok hcv
    have hv : arrow_ipc_checked_validate_fields_d0_typed buf base mend vdata i cnt inDict mt rem hrem =
        arrow_ipc_checked_meta_fail_typed m1 (-10) := by
      rw [arrow_ipc_checked_validate_fields_d0_typed]
      simp only [show ¬ (i ≥ cnt) by omega, show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
      change (if _h : arrow_ipc_checked_get_i64_typed m1 0 < 0 then m1
              else if _h : arrow_ipc_checked_get_i64_typed m1 8 > 0 then arrow_ipc_checked_meta_fail_typed m1 (-10)
              else _) = _
      rw [dite_eq_right (by omega), dite_eq_left hcv]
    rw [hv]; exact meta_fail_rc m1 (-10) hm1 (by omega)
  · intro endian fv featV h1 h2 h3 hbad
    have hv : arrow_ipc_checked_validate_schema_table_typed buf base mend st flags maxFields mt =
        arrow_ipc_checked_meta_fail_typed mt (-7) := by
      unfold arrow_ipc_checked_validate_schema_table_typed; extract_lets
      have hc1 : ¬ ((decide (endian = -99999) || decide (fv = -5) || decide (featV = -5)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      rw [dite_eq_right hc1]
      rcases hbad with hlt | hgt | ⟨hfl, hnz⟩ | hfv0
      · have hc2 : (decide (endian < 0) || decide (endian > 1)) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inl hlt
        rw [dite_eq_left hc2]
      · have hc2 : (decide (endian < 0) || decide (endian > 1)) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inr hgt
        rw [dite_eq_left hc2]
      · split
        · rfl
        · have hc3 : (arrow_ipc_checked_flag_set_p_typed flags 16 && !decide (endian = 0)) = true := by
            simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]; exact ⟨hfl, hnz⟩
          rw [dite_eq_left hc3]
      · split
        · rfl
        · split
          · rfl
          · simp only [hfv0, ↓reduceDIte]
    rw [hv]; exact meta_fail_rc mt (-7) hm (by omega)
  · intro endian fv featV hend hpol hfv hfeat hfeat5 hkv fcnt fcap hgt hfc0
    have hv : arrow_ipc_checked_validate_schema_table_typed buf base mend st flags maxFields mt =
        arrow_ipc_checked_meta_fail_typed mt (-10) := by
      unfold arrow_ipc_checked_validate_schema_table_typed; dsimp only
      have hc1 : ¬ ((decide (endian = -99999) || decide (fv = -5) || decide (featV = -5)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have hc2 : ¬ ((decide (endian < 0) || decide (endian > 1)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have hc3 : ¬ ((arrow_ipc_checked_flag_set_p_typed flags 16 && !decide (endian = 0)) = true) := by
        simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]
        rintro ⟨hf, hnz⟩; exact hnz (hpol hf)
      have hc4 : ¬ (fv = 0) := by omega
      have hc5 : ¬ ((if _h : featV > 0 then decide (arrow_ipc_checked_fb_vector_len_typed buf base mend featV 8 8 < 0) else false) = true) := by
        rcases hfeat with h0 | hge
        · simp only [show ¬ (featV > 0) by omega, ↓reduceDIte, Bool.false_eq_true, not_false_eq_true]
        · split
          · simp only [decide_eq_true_eq]; omega
          · decide
      have hc6 : ¬ (arrow_ipc_checked_validate_kv_vec_typed buf base mend st 2 (mend - base) < 0) := by omega
      have hc7 : ¬ (fcnt < 0) := by omega
      rw [dite_eq_right hc1, dite_eq_right hc2, dite_eq_right hc3, dite_eq_right hc4,
          dite_eq_right hc5, dite_eq_right hc6, dite_eq_right hc7]
      have hc8 : fcnt > (if _h : maxFields < mend - base then maxFields else mend - base) := by
        simpa [fcap] using hgt
      rw [dite_eq_left hc8]
    rw [hv]; exact meta_fail_rc mt (-10) hm (by omega)
  · intro bw sg hbw hsg h8 h16 h32 h64
    unfold arrow_ipc_checked_validate_int_table_typed; extract_lets
    have hc1 : ¬ ((decide (bw = -9999999999) || decide (sg = -5)) = true) := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    have hc2 : (!(decide (bw = 8) || decide (bw = 16) || decide (bw = 32) || decide (bw = 64))) = true := by
      simp only [Bool.not_eq_true', Bool.or_eq_false_iff, decide_eq_false_iff_not]; exact ⟨⟨⟨h8, h16⟩, h32⟩, h64⟩
    rw [dite_eq_right hc1, dite_eq_left hc2]
  · intro idFp ixTbl ord dkind h1 h2 h3 h4 hnz
    unfold arrow_ipc_checked_validate_dict_encoding_typed; extract_lets
    have hc1 : ¬ ((decide (idFp = -5) || decide (ixTbl = -5) || decide (ord = -5) || decide (dkind = -99999)) = true) := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    have hc2 : (!decide (dkind = 0)) = true := by
      simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hnz
    rw [dite_eq_right hc1, dite_eq_left hc2]

private theorem validate_nodes_loop_sound_nat (buf : List Int) (vdata cnt rows : Int)
    (checkAll : Bool) : ∀ (r : Nat) (i : Int),
    arrow_ipc_checked_validate_nodes_loop_typed buf vdata i cnt rows checkAll (r : Int) (by omega) = 0 →
    ∀ k : Int, i ≤ k → k < cnt →
      0 ≤ arrow_ipc_checked_get_le_u60_typed buf (vdata + k * 16) ∧
      0 ≤ arrow_ipc_checked_get_le_u60_typed buf (vdata + k * 16 + 8) ∧
      arrow_ipc_checked_get_le_u60_typed buf (vdata + k * 16 + 8) ≤
        arrow_ipc_checked_get_le_u60_typed buf (vdata + k * 16)
  | 0, i, hok => by
    rw [arrow_ipc_checked_validate_nodes_loop_typed] at hok
    split at hok
    · rename_i hge; intro k hk1 hk2; omega
    · simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte] at hok; omega
  | r + 1, i, hok => by
    rw [arrow_ipc_checked_validate_nodes_loop_typed] at hok
    split at hok
    · rename_i hge; intro k hk1 hk2; omega
    · rename_i hlt
      simp only [show ¬ (((r + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte] at hok
      by_cases hrc : arrow_ipc_checked_validate_struct16_at_typed buf (vdata + i * 16) 0 false < 0
      · rw [dite_eq_left hrc] at hok; omega
      · rw [dite_eq_right hrc] at hok
        by_cases hrow : (if _h : (decide (i = 0) || checkAll) = true then !decide (arrow_ipc_checked_get_le_u60_typed buf (vdata + i * 16) = rows) else false) = true
        · rw [dite_eq_left hrow] at hok; omega
        · rw [dite_eq_right hrow] at hok
          intro k hk1 hk2
          by_cases heq : k = i
          · subst heq
            unfold arrow_ipc_checked_validate_struct16_at_typed at hrc
            dsimp only at hrc
            split at hrc; · omega
            rename_i hnn
            simp only [Bool.or_eq_true, decide_eq_true_eq] at hnn
            simp only [Bool.not_false, ↓reduceDIte] at hrc
            split at hrc
            · omega
            · exact ⟨by omega, by omega, by omega⟩
          · have hr' : ((r + 1 : Nat) : Int) - 1 = (r : Int) := by omega
            simp only [hr'] at hok
            exact validate_nodes_loop_sound_nat buf vdata cnt rows checkAll r (i + 1) hok k (by omega) hk2

private theorem validate_nodes_loop_sound (buf : List Int) (vdata i cnt rows : Int)
    (checkAll : Bool) (rem : Int) (hrem : rem ≥ 0)
    (hok : arrow_ipc_checked_validate_nodes_loop_typed buf vdata i cnt rows checkAll rem hrem = 0) :
    ∀ k : Int, i ≤ k → k < cnt →
      0 ≤ arrow_ipc_checked_get_le_u60_typed buf (vdata + k * 16) ∧
      0 ≤ arrow_ipc_checked_get_le_u60_typed buf (vdata + k * 16 + 8) ∧
      arrow_ipc_checked_get_le_u60_typed buf (vdata + k * 16 + 8) ≤
        arrow_ipc_checked_get_le_u60_typed buf (vdata + k * 16) := by
  generalize hr : rem.toNat = r
  have heq : rem = (r : Int) := by omega
  subst heq
  exact validate_nodes_loop_sound_nat buf vdata cnt rows checkAll r i hok

private theorem validate_buffers_loop_sound_nat (buf : List Int) (vdata bodyLen cnt : Int) :
    ∀ (r : Nat) (i : Int),
    arrow_ipc_checked_validate_buffers_loop_typed buf vdata bodyLen i cnt (r : Int) (by omega) = 0 →
    ∀ k : Int, i ≤ k → k < cnt →
      let a := arrow_ipc_checked_get_le_u60_typed buf (vdata + k * 16)
      let b := arrow_ipc_checked_get_le_u60_typed buf (vdata + k * 16 + 8)
      0 ≤ a ∧ 0 ≤ b ∧ a % 8 = 0 ∧ a ≤ bodyLen ∧ b ≤ bodyLen - a
  | 0, i, hok => by
    rw [arrow_ipc_checked_validate_buffers_loop_typed] at hok
    split at hok
    · rename_i hge; intro k hk1 hk2; omega
    · simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte] at hok; omega
  | r + 1, i, hok => by
    rw [arrow_ipc_checked_validate_buffers_loop_typed] at hok
    split at hok
    · rename_i hge; intro k hk1 hk2; omega
    · rename_i hlt
      simp only [show ¬ (((r + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte] at hok
      split at hok; · omega
      rename_i hrc
      intro k hk1 hk2
      by_cases heq : k = i
      · subst heq
        unfold arrow_ipc_checked_validate_struct16_at_typed at hrc
        dsimp only at hrc
        split at hrc; · omega
        rename_i hnn
        simp only [Bool.or_eq_true, decide_eq_true_eq] at hnn
        simp only [Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hrc
        split at hrc; · omega
        rename_i hbd
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq,
                   decide_eq_false_iff_not, Int.fmod_eq_emod,
                   show (0 : Int) ≤ 8 by omega, true_or, ↓reduceIte, Int.add_zero] at hbd
        exact ⟨by omega, by omega, by omega, by omega, by omega⟩
      · have hr' : ((r + 1 : Nat) : Int) - 1 = (r : Int) := by omega
        simp only [hr'] at hok
        exact validate_buffers_loop_sound_nat buf vdata bodyLen cnt r (i + 1) hok k (by omega) hk2

private theorem validate_buffers_loop_sound (buf : List Int) (vdata bodyLen i cnt rem : Int)
    (hrem : rem ≥ 0)
    (hok : arrow_ipc_checked_validate_buffers_loop_typed buf vdata bodyLen i cnt rem hrem = 0) :
    ∀ k : Int, i ≤ k → k < cnt →
      let a := arrow_ipc_checked_get_le_u60_typed buf (vdata + k * 16)
      let b := arrow_ipc_checked_get_le_u60_typed buf (vdata + k * 16 + 8)
      0 ≤ a ∧ 0 ≤ b ∧ a % 8 = 0 ∧ a ≤ bodyLen ∧ b ≤ bodyLen - a := by
  generalize hr : rem.toNat = r
  have heq : rem = (r : Int) := by omega
  subst heq
  exact validate_buffers_loop_sound_nat buf vdata bodyLen cnt r i hok

/-- Theorem 11: 16-byte `FieldNode` (`0 <= null_count <= length`), 8B-aligned overflow-safe `Buffer`
    (`offset % 8 == 0`, `offset + length <= body-len`), universal inductive soundness of
    `validate-nodes-loop` & `validate-buffers-loop` (`rc == 0` implies every element is in-bounds!),
    and `validate-vbc-loop` non-negative variadic buffer count sum. -/
theorem arrow_validate_struct16_nodes_buffers_universal
    (buf : List Int) (p vdata bodyLen i cnt rows acc rem : Int) (checkAll : Bool) (hrem : rem ≥ 0) :
    (arrow_ipc_checked_validate_struct16_at_typed buf p bodyLen false = 0 ↔
      0 ≤ arrow_ipc_checked_get_le_u60_typed buf p ∧
      0 ≤ arrow_ipc_checked_get_le_u60_typed buf (p + 8) ∧
      arrow_ipc_checked_get_le_u60_typed buf (p + 8) ≤ arrow_ipc_checked_get_le_u60_typed buf p) ∧
    (arrow_ipc_checked_validate_struct16_at_typed buf p bodyLen true = 0 ↔
      0 ≤ arrow_ipc_checked_get_le_u60_typed buf p ∧
      0 ≤ arrow_ipc_checked_get_le_u60_typed buf (p + 8) ∧
      arrow_ipc_checked_get_le_u60_typed buf p % 8 = 0 ∧
      arrow_ipc_checked_get_le_u60_typed buf p ≤ bodyLen ∧
      arrow_ipc_checked_get_le_u60_typed buf (p + 8) ≤
        bodyLen - arrow_ipc_checked_get_le_u60_typed buf p) ∧
    (arrow_ipc_checked_validate_nodes_loop_typed buf vdata i cnt rows checkAll rem hrem = 0 →
      ∀ k : Int, i ≤ k → k < cnt →
        0 ≤ arrow_ipc_checked_get_le_u60_typed buf (vdata + k * 16) ∧
        0 ≤ arrow_ipc_checked_get_le_u60_typed buf (vdata + k * 16 + 8) ∧
        arrow_ipc_checked_get_le_u60_typed buf (vdata + k * 16 + 8) ≤
          arrow_ipc_checked_get_le_u60_typed buf (vdata + k * 16)) ∧
    (arrow_ipc_checked_validate_buffers_loop_typed buf vdata bodyLen i cnt rem hrem = 0 →
      ∀ k : Int, i ≤ k → k < cnt →
        let a := arrow_ipc_checked_get_le_u60_typed buf (vdata + k * 16)
        let b := arrow_ipc_checked_get_le_u60_typed buf (vdata + k * 16 + 8)
        0 ≤ a ∧ 0 ≤ b ∧ a % 8 = 0 ∧ a ≤ bodyLen ∧ b ≤ bodyLen - a) ∧
    (i < cnt → rem = 0 →
      arrow_ipc_checked_validate_nodes_loop_typed buf vdata i cnt rows checkAll rem hrem = -10 ∧
      arrow_ipc_checked_validate_buffers_loop_typed buf vdata bodyLen i cnt rem hrem = -10 ∧
      arrow_ipc_checked_validate_vbc_loop_typed buf vdata i cnt acc rem hrem = -10) ∧
    (i ≥ cnt →
      arrow_ipc_checked_validate_vbc_loop_typed buf vdata i cnt acc rem hrem = acc) ∧
    (i < cnt → rem > 0 → (i = 0 ∨ checkAll = true) →
      arrow_ipc_checked_get_le_u60_typed buf (vdata + i * 16) ≠ rows →
      arrow_ipc_checked_validate_nodes_loop_typed buf vdata i cnt rows checkAll rem hrem = -8) := by
  refine ⟨?_, ?_, validate_nodes_loop_sound buf vdata i cnt rows checkAll rem hrem,
          validate_buffers_loop_sound buf vdata bodyLen i cnt rem hrem, ?_, ?_, ?_⟩
  · unfold arrow_ipc_checked_validate_struct16_at_typed; dsimp only
    split
    · rename_i h; simp only [Bool.or_eq_true, decide_eq_true_eq] at h
      constructor <;> intro hg <;> omega
    · rename_i h; simp only [Bool.or_eq_true, decide_eq_true_eq] at h
      simp only [Bool.not_false, ↓reduceDIte]
      split <;> (constructor <;> intro hg <;> omega)
  · unfold arrow_ipc_checked_validate_struct16_at_typed; dsimp only
    split
    · rename_i h; simp only [Bool.or_eq_true, decide_eq_true_eq] at h
      constructor <;> intro hg <;> omega
    · rename_i h; simp only [Bool.or_eq_true, decide_eq_true_eq] at h
      simp only [Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      split
      · rename_i h2
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not,
                   Int.fmod_eq_emod, show (0 : Int) ≤ 8 by omega, true_or, ↓reduceIte, Int.add_zero] at h2
        constructor <;> intro hg <;> omega
      · rename_i h2
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not,
                   Int.fmod_eq_emod, show (0 : Int) ≤ 8 by omega, true_or, ↓reduceIte, Int.add_zero] at h2
        constructor <;> intro hg <;> omega
  · intro hlt hr0
    rw [arrow_ipc_checked_validate_nodes_loop_typed, arrow_ipc_checked_validate_buffers_loop_typed,
        arrow_ipc_checked_validate_vbc_loop_typed]
    simp only [show ¬ (i ≥ cnt) by omega, show rem ≤ 0 by omega, ↓reduceDIte, and_self]
  · intro hge
    rw [arrow_ipc_checked_validate_vbc_loop_typed]
    simp only [hge, ↓reduceDIte]
  · intro hlt hrpos hor hne
    rw [arrow_ipc_checked_validate_nodes_loop_typed]
    simp only [show ¬ (i ≥ cnt) by omega, show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
    split
    · rfl
    · have hchk : (if _h : ((decide (i = 0)) || checkAll) = true then
          !(decide (arrow_ipc_checked_get_le_u60_typed buf (vdata + i * 16) = rows))
        else false) = true := by
        have hor' : (decide (i = 0) || checkAll) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hor
        rw [dite_eq_left hor']
        simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hne
      rw [dite_eq_left hchk]

/-- Theorem 12: Optional `BodyCompression` table policy (`ARROW-FLAG-FORBID-COMPRESSION` -> `-9`,
    unknown codec `> 1` or method `!= 0` -> `-9`, malformed FlatBuffers -> `-5`, absent -> `0`). -/
theorem arrow_validate_compression_universal
    (buf : List Int) (base mend rb flags : Int) :
    (arrow_ipc_checked_fb_subtable_typed buf base mend rb 3 = 0 →
      arrow_ipc_checked_validate_compression_typed buf base mend rb flags = 0) ∧
    (arrow_ipc_checked_fb_subtable_typed buf base mend rb 3 < 0 →
      arrow_ipc_checked_validate_compression_typed buf base mend rb flags = -5) ∧
    (arrow_ipc_checked_fb_subtable_typed buf base mend rb 3 > 0 →
      arrow_ipc_checked_flag_set_p_typed flags 4 = true →
      arrow_ipc_checked_validate_compression_typed buf base mend rb flags = -9) ∧
    (let ct := arrow_ipc_checked_fb_subtable_typed buf base mend rb 3
     ct > 0 → arrow_ipc_checked_flag_set_p_typed flags 4 = false →
     let codec := arrow_ipc_checked_fb_get_u8_typed buf base mend ct 0 0
     let method := arrow_ipc_checked_fb_get_u8_typed buf base mend ct 1 0
     codec ≠ -5 → method ≠ -5 → (codec > 1 ∨ method ≠ 0) →
      arrow_ipc_checked_validate_compression_typed buf base mend rb flags = -9) ∧
    (let ct := arrow_ipc_checked_fb_subtable_typed buf base mend rb 3
     ct > 0 → arrow_ipc_checked_flag_set_p_typed flags 4 = false →
     let codec := arrow_ipc_checked_fb_get_u8_typed buf base mend ct 0 0
     let method := arrow_ipc_checked_fb_get_u8_typed buf base mend ct 1 0
     0 ≤ codec → codec ≤ 1 → method = 0 →
      arrow_ipc_checked_validate_compression_typed buf base mend rb flags = 0) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro h; unfold arrow_ipc_checked_validate_compression_typed; dsimp only; simp only [h, ↓reduceDIte]
  · intro h; unfold arrow_ipc_checked_validate_compression_typed; dsimp only
    simp only [show ¬ (arrow_ipc_checked_fb_subtable_typed buf base mend rb 3 = 0) by omega, h, ↓reduceDIte]
  · intro hgt hfl; unfold arrow_ipc_checked_validate_compression_typed; dsimp only
    simp only [show ¬ (arrow_ipc_checked_fb_subtable_typed buf base mend rb 3 = 0) by omega,
               show ¬ (arrow_ipc_checked_fb_subtable_typed buf base mend rb 3 < 0) by omega,
               hfl, ↓reduceDIte]
  · intro ct hgt hfl codec method h1 h2 hbad
    unfold arrow_ipc_checked_validate_compression_typed; dsimp only
    split
    · rename_i h; change ct = 0 at h; omega
    · split
      · rename_i _ h; change ct < 0 at h; omega
      · split
        · rename_i _ _ h; rw [hfl] at h
        · split
          · rename_i _ _ _ h
            simp only [Bool.or_eq_true, decide_eq_true_eq] at h
            change codec = -5 ∨ method = -5 at h; omega
          · split
            · rfl
            · rename_i _ _ _ _ h
              simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not] at h
              exact absurd hbad h
  · intro ct hgt hfl codec method hc0 hc1 hm0
    unfold arrow_ipc_checked_validate_compression_typed; dsimp only
    split
    · rename_i h; change ct = 0 at h; omega
    · split
      · rename_i _ h; change ct < 0 at h; omega
      · split
        · rename_i _ _ h; rw [hfl] at h; cases h
        · split
          · rename_i _ _ _ h
            simp only [Bool.or_eq_true, decide_eq_true_eq] at h
            change codec = -5 ∨ method = -5 at h; omega
          · split
            · rename_i _ _ _ _ h
              simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not] at h
              change codec > 1 ∨ method ≠ 0 at h; omega
            · rfl

/-- Theorem 13: `validate-record-batch` and `validate-dict-batch` universal guards:
    - Malformed slots (`-5`), compression error propagation (`-5`/`-9`),
    - Required-dictionary ordering (`req_dmask & seen_dmask != req_dmask` -> `-8`), `max-rows` (`-8`),
    - Aliased-DAG node & buffer budget caps (`ncnt > maxNodes - accN ∨ bcnt > maxBuffersCap - accB` -> `-10`),
    - After budgets pass, exact record node-count and buffer-mode errors, variadic overflow,
      propagation of node/buffer scan errors and the successful cumulative node/buffer/row update.
    - Dictionary slot errors, missing data and undeclared IDs; exact inner-batch delegation
      for declared IDs with present data. Physical preorder checks run separately in finish-layout. -/
theorem arrow_validate_record_batch_and_dict_batch_universal
    (buf mt : List Int) (base mend rb db bodyLen flags maxRows maxNodes
      expNodes expBufs bufMode reqDmask seenDmask : Int) (isDict : Bool)
    (hm : 10 ≤ aI64VecLenTyped mt) :
    ((arrow_ipc_checked_fb_get_u60_typed buf base mend rb 0 0 = -5 ∨
      arrow_ipc_checked_fb_ref_target_typed buf base mend rb 1 = -5 ∨
      arrow_ipc_checked_fb_ref_target_typed buf base mend rb 2 = -5 ∨
      arrow_ipc_checked_fb_ref_target_typed buf base mend rb 4 = -5) →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_validate_record_batch_typed buf base mend rb bodyLen flags
          maxRows maxNodes isDict expNodes expBufs bufMode reqDmask seenDmask mt) = -5) ∧
    (arrow_ipc_checked_fb_get_u60_typed buf base mend rb 0 0 ≠ -5 →
      arrow_ipc_checked_fb_ref_target_typed buf base mend rb 1 ≠ -5 →
      arrow_ipc_checked_fb_ref_target_typed buf base mend rb 2 ≠ -5 →
      arrow_ipc_checked_fb_ref_target_typed buf base mend rb 4 ≠ -5 →
      arrow_ipc_checked_validate_compression_typed buf base mend rb flags < 0 →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_validate_record_batch_typed buf base mend rb bodyLen flags
          maxRows maxNodes isDict expNodes expBufs bufMode reqDmask seenDmask mt) =
        arrow_ipc_checked_validate_compression_typed buf base mend rb flags) ∧
    (arrow_ipc_checked_fb_get_u60_typed buf base mend rb 0 0 ≠ -5 →
      arrow_ipc_checked_fb_ref_target_typed buf base mend rb 1 ≠ -5 →
      arrow_ipc_checked_fb_ref_target_typed buf base mend rb 2 ≠ -5 →
      arrow_ipc_checked_fb_ref_target_typed buf base mend rb 4 ≠ -5 →
      arrow_ipc_checked_validate_compression_typed buf base mend rb flags ≥ 0 →
      (arrow_ipc_checked_fb_get_u60_typed buf base mend rb 0 0 < 0 ∨
       (isDict = false ∧ aFxAndInt reqDmask seenDmask ≠ reqDmask) ∨
       (isDict = false ∧ arrow_ipc_checked_fb_get_u60_typed buf base mend rb 0 0 >
         maxRows - arrow_ipc_checked_get_i64_typed mt 7) ∨
       (isDict = true ∧ arrow_ipc_checked_fb_get_u60_typed buf base mend rb 0 0 > maxRows)) →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_validate_record_batch_typed buf base mend rb bodyLen flags
          maxRows maxNodes isDict expNodes expBufs bufMode reqDmask seenDmask mt) = -8) ∧
    (let rows := arrow_ipc_checked_fb_get_u60_typed buf base mend rb 0 0
     let nv := arrow_ipc_checked_fb_ref_target_typed buf base mend rb 1
     let bv := arrow_ipc_checked_fb_ref_target_typed buf base mend rb 2
     let vbcv := arrow_ipc_checked_fb_ref_target_typed buf base mend rb 4
     rows ≥ 0 → nv ≠ -5 → bv ≠ -5 → vbcv ≠ -5 →
     arrow_ipc_checked_validate_compression_typed buf base mend rb flags ≥ 0 →
     (isDict = false → aFxAndInt reqDmask seenDmask = reqDmask) →
     (isDict = false → rows ≤ maxRows - arrow_ipc_checked_get_i64_typed mt 7) →
     (isDict = true → rows ≤ maxRows) →
     let ncnt := if nv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend nv 16 8
     let bcnt := if bv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend bv 16 8
     let vcnt := if vbcv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend vbcv 8 8
     ncnt ≥ 0 → bcnt ≥ 0 → vcnt ≥ 0 →
     (ncnt > maxNodes - arrow_ipc_checked_get_i64_typed mt 0 ∨
      bcnt > arrow_ipc_checked_max_buffers_cap_typed maxNodes - arrow_ipc_checked_get_i64_typed mt 9) →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_validate_record_batch_typed buf base mend rb bodyLen flags
          maxRows maxNodes isDict expNodes expBufs bufMode reqDmask seenDmask mt) = -10) ∧
    (let rows := arrow_ipc_checked_fb_get_u60_typed buf base mend rb 0 0
     let nv := arrow_ipc_checked_fb_ref_target_typed buf base mend rb 1
     let bv := arrow_ipc_checked_fb_ref_target_typed buf base mend rb 2
     let vbcv := arrow_ipc_checked_fb_ref_target_typed buf base mend rb 4
     isDict = false → rows ≥ 0 → nv ≠ -5 → bv ≠ -5 → vbcv ≠ -5 →
     arrow_ipc_checked_validate_compression_typed buf base mend rb flags ≥ 0 →
     aFxAndInt reqDmask seenDmask = reqDmask →
     rows ≤ maxRows - arrow_ipc_checked_get_i64_typed mt 7 →
     let ncnt := if nv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend nv 16 8
     let bcnt := if bv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend bv 16 8
     let vcnt := if vbcv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend vbcv 8 8
     ncnt ≥ 0 → bcnt ≥ 0 → vcnt ≥ 0 →
     ncnt ≤ maxNodes - arrow_ipc_checked_get_i64_typed mt 0 →
     bcnt ≤ arrow_ipc_checked_max_buffers_cap_typed maxNodes - arrow_ipc_checked_get_i64_typed mt 9 →
     let vsum := if _h : vcnt ≤ 0 then 0 else arrow_ipc_checked_validate_vbc_loop_typed buf (vbcv + 4) 0 vcnt 0 vcnt
     let nrc := if _h : ncnt ≤ 0 then 0 else arrow_ipc_checked_validate_nodes_loop_typed buf (nv + 4) 0 ncnt rows (decide (expNodes = arrow_ipc_checked_get_i64_typed mt 3)) ncnt
     let brc := if _h : bcnt ≤ 0 then 0 else arrow_ipc_checked_validate_buffers_loop_typed buf (bv + 4) bodyLen 0 bcnt bcnt
     arrow_ipc_checked_validate_record_batch_typed buf base mend rb bodyLen flags
       maxRows maxNodes isDict expNodes expBufs bufMode reqDmask seenDmask mt =
       if ncnt ≠ expNodes then arrow_ipc_checked_meta_fail_typed mt (-8)
       else if vsum < 0 then arrow_ipc_checked_meta_fail_typed mt vsum
       else if arrow_ipc_checked_batch_buffers_match_p_typed bcnt expBufs bufMode vsum = false then
         arrow_ipc_checked_meta_fail_typed mt (-8)
       else if nrc < 0 then arrow_ipc_checked_meta_fail_typed mt nrc
       else if brc < 0 then arrow_ipc_checked_meta_fail_typed mt brc
       else arrow_ipc_checked_put_i64_typed (arrow_ipc_checked_put_i64_typed
         (arrow_ipc_checked_put_i64_typed mt 0 (arrow_ipc_checked_get_i64_typed mt 0 + ncnt))
         9 (arrow_ipc_checked_get_i64_typed mt 9 + bcnt)) 7 (arrow_ipc_checked_get_i64_typed mt 7 + rows)) ∧
    ((arrow_ipc_checked_fb_field_off_typed buf base mend db 0 8 = -5 ∨
      arrow_ipc_checked_fb_subtable_typed buf base mend db 1 = -5 ∨
      arrow_ipc_checked_fb_get_u8_typed buf base mend db 2 0 = -5) →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_validate_dict_batch_typed buf base mend db bodyLen flags
          maxRows maxNodes reqDmask mt) = -5) ∧
    (arrow_ipc_checked_fb_field_off_typed buf base mend db 0 8 ≠ -5 →
      arrow_ipc_checked_fb_subtable_typed buf base mend db 1 ≠ -5 →
      arrow_ipc_checked_fb_get_u8_typed buf base mend db 2 0 ≠ -5 →
      (arrow_ipc_checked_fb_subtable_typed buf base mend db 1 = 0 ∨
       aFxAndInt reqDmask
         (arrow_ipc_checked_dict_id_bit_typed
           (if arrow_ipc_checked_fb_field_off_typed buf base mend db 0 8 = 0 then 0
            else arrow_ipc_checked_get_le_dict_id_typed buf
              (arrow_ipc_checked_fb_field_off_typed buf base mend db 0 8))) = 0) →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_validate_dict_batch_typed buf base mend db bodyLen flags
          maxRows maxNodes reqDmask mt) = -8) ∧
    (let fp := arrow_ipc_checked_fb_field_off_typed buf base mend db 0 8
     let data := arrow_ipc_checked_fb_subtable_typed buf base mend db 1
     let bit := arrow_ipc_checked_dict_id_bit_typed (if fp = 0 then 0 else arrow_ipc_checked_get_le_dict_id_typed buf fp)
     fp ≠ -5 → data > 0 → arrow_ipc_checked_fb_get_u8_typed buf base mend db 2 0 ≠ -5 →
     aFxAndInt reqDmask bit ≠ 0 →
     arrow_ipc_checked_validate_dict_batch_typed buf base mend db bodyLen flags maxRows maxNodes reqDmask mt =
       arrow_ipc_checked_validate_record_batch_typed buf base mend data bodyLen flags maxRows maxNodes true 0 0 0 reqDmask 0 mt) ∧
    (arrow_ipc_checked_batch_buffers_match_p_typed maxRows expBufs 1 maxNodes = true ↔
      maxRows ≥ expBufs ∧ maxNodes = maxRows - expBufs) ∧
    (∀ (vdata i cnt acc rem : Int) (hrem : rem ≥ 0),
      i < cnt → rem > 0 →
      arrow_ipc_checked_get_le_u60_typed buf (vdata + i * 8) > 1152921504606846975 - acc →
      arrow_ipc_checked_validate_vbc_loop_typed buf vdata i cnt acc rem hrem = -8) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hbad
    have hc1 : (decide (arrow_ipc_checked_fb_get_u60_typed buf base mend rb 0 0 = -5) ||
                decide (arrow_ipc_checked_fb_ref_target_typed buf base mend rb 1 = -5) ||
                decide (arrow_ipc_checked_fb_ref_target_typed buf base mend rb 2 = -5) ||
                decide (arrow_ipc_checked_fb_ref_target_typed buf base mend rb 4 = -5)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      rcases hbad with h1 | h2 | h3 | h4
      · exact Or.inl (Or.inl (Or.inl h1))
      · exact Or.inl (Or.inl (Or.inr h2))
      · exact Or.inl (Or.inr h3)
      · exact Or.inr h4
    have hv : arrow_ipc_checked_validate_record_batch_typed buf base mend rb bodyLen flags
        maxRows maxNodes isDict expNodes expBufs bufMode reqDmask seenDmask mt =
        arrow_ipc_checked_meta_fail_typed mt (-5) := by
      unfold arrow_ipc_checked_validate_record_batch_typed; extract_lets; rw [dite_eq_left hc1]
    rw [hv]; exact meta_fail_rc mt (-5) hm (by omega)
  · intro h1 h2 h3 h4 hcrc
    have hc1 : ¬ ((decide (arrow_ipc_checked_fb_get_u60_typed buf base mend rb 0 0 = -5) ||
                   decide (arrow_ipc_checked_fb_ref_target_typed buf base mend rb 1 = -5) ||
                   decide (arrow_ipc_checked_fb_ref_target_typed buf base mend rb 2 = -5) ||
                   decide (arrow_ipc_checked_fb_ref_target_typed buf base mend rb 4 = -5)) = true) := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    have hv : arrow_ipc_checked_validate_record_batch_typed buf base mend rb bodyLen flags
        maxRows maxNodes isDict expNodes expBufs bufMode reqDmask seenDmask mt =
        arrow_ipc_checked_meta_fail_typed mt (arrow_ipc_checked_validate_compression_typed buf base mend rb flags) := by
      unfold arrow_ipc_checked_validate_record_batch_typed; extract_lets
      rw [dite_eq_right hc1, dite_eq_left hcrc]
    rw [hv]; exact meta_fail_rc mt _ hm hcrc
  · intro h1 h2 h3 h4 hcrc hbad
    have hc1 : ¬ ((decide (arrow_ipc_checked_fb_get_u60_typed buf base mend rb 0 0 = -5) ||
                   decide (arrow_ipc_checked_fb_ref_target_typed buf base mend rb 1 = -5) ||
                   decide (arrow_ipc_checked_fb_ref_target_typed buf base mend rb 2 = -5) ||
                   decide (arrow_ipc_checked_fb_ref_target_typed buf base mend rb 4 = -5)) = true) := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    have hc2 : ¬ (arrow_ipc_checked_validate_compression_typed buf base mend rb flags < 0) := by omega
    have hv : arrow_ipc_checked_validate_record_batch_typed buf base mend rb bodyLen flags
        maxRows maxNodes isDict expNodes expBufs bufMode reqDmask seenDmask mt =
        arrow_ipc_checked_meta_fail_typed mt (-8) := by
      unfold arrow_ipc_checked_validate_record_batch_typed; extract_lets
      rw [dite_eq_right hc1, dite_eq_right hc2]
      rcases hbad with hneg | ⟨hf, hdm⟩ | ⟨hf, hgt⟩ | ⟨ht, hgt⟩
      · rw [dite_eq_left hneg]
      · by_cases hneg : arrow_ipc_checked_fb_get_u60_typed buf base mend rb 0 0 < 0
        · rw [dite_eq_left hneg]
        · rw [dite_eq_right hneg]
          have hc : ((!isDict) && !decide (aFxAndInt reqDmask seenDmask = reqDmask)) = true := by
            rw [hf]; simp only [Bool.not_false, Bool.true_and, Bool.not_eq_true', decide_eq_false_iff_not]; exact hdm
          rw [dite_eq_left hc]
      · by_cases hneg : arrow_ipc_checked_fb_get_u60_typed buf base mend rb 0 0 < 0
        · rw [dite_eq_left hneg]
        · rw [dite_eq_right hneg]
          by_cases hdmc : ((!isDict) && !decide (aFxAndInt reqDmask seenDmask = reqDmask)) = true
          · rw [dite_eq_left hdmc]
          · rw [dite_eq_right hdmc]
            have hc : ((!isDict) && decide (arrow_ipc_checked_fb_get_u60_typed buf base mend rb 0 0 >
                maxRows - arrow_ipc_checked_get_i64_typed mt 7)) = true := by
              rw [hf]; simp only [Bool.not_false, Bool.true_and, decide_eq_true_eq]; exact hgt
            rw [dite_eq_left hc]
      · by_cases hneg : arrow_ipc_checked_fb_get_u60_typed buf base mend rb 0 0 < 0
        · rw [dite_eq_left hneg]
        · rw [dite_eq_right hneg]
          have hdmc : ¬ (((!isDict) && !decide (aFxAndInt reqDmask seenDmask = reqDmask)) = true) := by
            rw [ht]; simp only [Bool.not_true, Bool.false_and, Bool.false_eq_true, not_false_eq_true]
          have hrf : ¬ (((!isDict) && decide (arrow_ipc_checked_fb_get_u60_typed buf base mend rb 0 0 >
              maxRows - arrow_ipc_checked_get_i64_typed mt 7)) = true) := by
            rw [ht]; simp only [Bool.not_true, Bool.false_and, Bool.false_eq_true, not_false_eq_true]
          have hc : (isDict && decide (arrow_ipc_checked_fb_get_u60_typed buf base mend rb 0 0 > maxRows)) = true := by
            rw [ht]; simp only [Bool.true_and, decide_eq_true_eq]; exact hgt
          rw [dite_eq_right hdmc, dite_eq_right hrf, dite_eq_left hc]
    rw [hv]; exact meta_fail_rc mt (-8) hm (by omega)
  · intro rows nv bv vbcv hr0 hnv hbv hvbc hcrc hdm hrf hrt ncnt bcnt vcnt hn0 hb0 hv0 hcap
    have hv : arrow_ipc_checked_validate_record_batch_typed buf base mend rb bodyLen flags
        maxRows maxNodes isDict expNodes expBufs bufMode reqDmask seenDmask mt =
        arrow_ipc_checked_meta_fail_typed mt (-10) := by
      unfold arrow_ipc_checked_validate_record_batch_typed; extract_lets
      have hc1 : ¬ ((decide (rows = -5) || decide (nv = -5) || decide (bv = -5) || decide (vbcv = -5)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have hc2 : ¬ (arrow_ipc_checked_validate_compression_typed buf base mend rb flags < 0) := by omega
      have hc3 : ¬ (rows < 0) := by omega
      have hc4 : ¬ (((!isDict) && !decide (aFxAndInt reqDmask seenDmask = reqDmask)) = true) := by
        cases isDict
        · simp only [Bool.not_false, Bool.true_and, Bool.not_eq_true', decide_eq_false_iff_not]
          intro h; exact h (hdm rfl)
        · simp only [Bool.not_true, Bool.false_and, Bool.false_eq_true, not_false_eq_true]
      have hc5 : ¬ (((!isDict) && decide (rows > maxRows - arrow_ipc_checked_get_i64_typed mt 7)) = true) := by
        cases isDict
        · simp only [Bool.not_false, Bool.true_and, decide_eq_true_eq]; have := hrf rfl; omega
        · simp only [Bool.not_true, Bool.false_and, Bool.false_eq_true, not_false_eq_true]
      have hc6 : ¬ ((isDict && decide (rows > maxRows)) = true) := by
        cases isDict
        · simp only [Bool.false_and, Bool.false_eq_true, not_false_eq_true]
        · simp only [Bool.true_and, decide_eq_true_eq]; have := hrt rfl; omega
      have hc7 : ¬ ((decide ((if _h : nv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend nv 16 8) < 0) ||
                     decide ((if _h : bv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend bv 16 8) < 0) ||
                     decide ((if _h : vbcv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend vbcv 8 8) < 0)) = true) := by
        have hnc : (if _h : nv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend nv 16 8) = ncnt := by dsimp only [ncnt]; split <;> rfl
        have hbc : (if _h : bv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend bv 16 8) = bcnt := by dsimp only [bcnt]; split <;> rfl
        have hvc : (if _h : vbcv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend vbcv 8 8) = vcnt := by dsimp only [vcnt]; split <;> rfl
        rw [hnc, hbc, hvc]; simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have hc8 : (decide ((if _h : nv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend nv 16 8) > maxNodes - arrow_ipc_checked_get_i64_typed mt 0) ||
                  decide ((if _h : bv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend bv 16 8) > arrow_ipc_checked_max_buffers_cap_typed maxNodes - arrow_ipc_checked_get_i64_typed mt 9)) = true := by
        have hnc : (if _h : nv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend nv 16 8) = ncnt := by dsimp only [ncnt]; split <;> rfl
        have hbc : (if _h : bv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend bv 16 8) = bcnt := by dsimp only [bcnt]; split <;> rfl
        rw [hnc, hbc]; simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hcap
      rw [dite_eq_right hc1, dite_eq_right hc2, dite_eq_right hc3, dite_eq_right hc4,
          dite_eq_right hc5, dite_eq_right hc6, dite_eq_right hc7, dite_eq_left hc8]
    rw [hv]; exact meta_fail_rc mt (-10) hm (by omega)
  · intro rows nv bv vbcv hf hr0 hnv hbv hvbc hcrc hdm hrf ncnt bcnt vcnt hn0 hb0 hv0 hnle hble vsum nrc brc
    focus
      unfold arrow_ipc_checked_validate_record_batch_typed; dsimp only
      have hc1 : ¬ ((decide (rows = -5) || decide (nv = -5) || decide (bv = -5) || decide (vbcv = -5)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have hc2 : ¬ (arrow_ipc_checked_validate_compression_typed buf base mend rb flags < 0) := by omega
      have hc3 : ¬ (rows < 0) := by omega
      have hc4 : ¬ (((!isDict) && !decide (aFxAndInt reqDmask seenDmask = reqDmask)) = true) := by
        rw [hf]; simp only [Bool.not_false, Bool.true_and, Bool.not_eq_true', decide_eq_false_iff_not]
        intro h; exact h hdm
      have hc5 : ¬ (((!isDict) && decide (rows > maxRows - arrow_ipc_checked_get_i64_typed mt 7)) = true) := by
        rw [hf]; simp only [Bool.not_false, Bool.true_and, decide_eq_true_eq]; omega
      have hc6 : ¬ ((isDict && decide (rows > maxRows)) = true) := by
        rw [hf]; simp only [Bool.false_and, Bool.false_eq_true, not_false_eq_true]
      have hnc : (if _h : nv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend nv 16 8) = ncnt := by dsimp only [ncnt]; split <;> rfl
      have hbc : (if _h : bv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend bv 16 8) = bcnt := by dsimp only [bcnt]; split <;> rfl
      have hvc : (if _h : vbcv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend vbcv 8 8) = vcnt := by dsimp only [vcnt]; split <;> rfl
      have hc7 : ¬ ((decide ((if _h : nv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend nv 16 8) < 0) ||
                     decide ((if _h : bv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend bv 16 8) < 0) ||
                     decide ((if _h : vbcv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend vbcv 8 8) < 0)) = true) := by
        rw [hnc, hbc, hvc]; simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have hc8 : ¬ ((decide ((if _h : nv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend nv 16 8) > maxNodes - arrow_ipc_checked_get_i64_typed mt 0) ||
                     decide ((if _h : bv = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend bv 16 8) > arrow_ipc_checked_max_buffers_cap_typed maxNodes - arrow_ipc_checked_get_i64_typed mt 9)) = true) := by
        rw [hnc, hbc]; simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      rw [dite_eq_right hc1, dite_eq_right hc2, dite_eq_right hc3, dite_eq_right hc4,
          dite_eq_right hc5, dite_eq_right hc6, dite_eq_right hc7, dite_eq_right hc8]
      simp only [hf, hnc, hbc, hvc, Bool.not_false, Bool.true_and, Bool.false_and,
                 Bool.not_eq_true', decide_eq_false_iff_not, Bool.false_eq_true, ↓reduceDIte, dite_eq_ite]
      rfl
  · intro hbad
    have hv : arrow_ipc_checked_validate_dict_batch_typed buf base mend db bodyLen flags
        maxRows maxNodes reqDmask mt = arrow_ipc_checked_meta_fail_typed mt (-5) := by
      unfold arrow_ipc_checked_validate_dict_batch_typed; extract_lets
      split
      · rfl
      · rename_i h; exfalso; apply h
        simp only [Bool.or_eq_true, decide_eq_true_eq]
        rcases hbad with h1 | h2 | h3
        · exact Or.inl (Or.inl h1)
        · exact Or.inl (Or.inr h2)
        · exact Or.inr h3
    rw [hv]; exact meta_fail_rc mt (-5) hm (by omega)
  · intro h1 h2 h3 hbad
    have hv : arrow_ipc_checked_validate_dict_batch_typed buf base mend db bodyLen flags
        maxRows maxNodes reqDmask mt = arrow_ipc_checked_meta_fail_typed mt (-8) := by
      unfold arrow_ipc_checked_validate_dict_batch_typed; extract_lets
      have hc1 : ¬ ((decide (arrow_ipc_checked_fb_field_off_typed buf base mend db 0 8 = -5) ||
                     decide (arrow_ipc_checked_fb_subtable_typed buf base mend db 1 = -5) ||
                     decide (arrow_ipc_checked_fb_get_u8_typed buf base mend db 2 0 = -5)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      rw [dite_eq_right hc1]
      rcases hbad with h0 | hbit
      · rw [dite_eq_left h0]
      · split
        · rfl
        · have hbit' : aFxAndInt reqDmask (arrow_ipc_checked_dict_id_bit_typed
              (if _h : arrow_ipc_checked_fb_field_off_typed buf base mend db 0 8 = 0 then 0
               else arrow_ipc_checked_get_le_dict_id_typed buf (arrow_ipc_checked_fb_field_off_typed buf base mend db 0 8))) = 0 := by
            simpa using hbit
          rw [dite_eq_left hbit']
    rw [hv]; exact meta_fail_rc mt (-8) hm (by omega)
  · intro fp data bit hfp hd hdelta hbit
    unfold arrow_ipc_checked_validate_dict_batch_typed; extract_lets
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega),
        dite_eq_right (by omega)]
    simp only [dite_eq_ite]
    exact ite_eq_right hbit
  · unfold arrow_ipc_checked_batch_buffers_match_p_typed
    simp only [show ¬ ((1 : Int) = 0) by omega, ↓reduceDIte, Bool.and_eq_true, decide_eq_true_eq]
  · intro vdata i cnt acc rem hrem hlt hr0 hov
    rw [arrow_ipc_checked_validate_vbc_loop_typed]
    simp only [show ¬ (i ≥ cnt) by omega, show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
    have hc : (decide (arrow_ipc_checked_get_le_u60_typed buf (vdata + i * 8) < 0) ||
               decide (arrow_ipc_checked_get_le_u60_typed buf (vdata + i * 8) > 1152921504606846975 - acc)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inr hov
    rw [dite_eq_left hc]

/-- Theorem 14: `validate-tensor` universal bounds & `data: Buffer` check:
    malformed slots (`-5`), bad `type_type`/`type` (`-7`), missing `shape` or `data` Buffer (`-8`),
    and OOB/unaligned `data: Buffer` against `bodyLength` (`-8`, never returning `0`!). -/
theorem arrow_validate_tensor_universal
    (buf : List Int) (base mend tn bodyLen : Int) :
    (let tt := arrow_ipc_checked_fb_get_u8_typed buf base mend tn 0 0
     let typeTbl := arrow_ipc_checked_fb_subtable_typed buf base mend tn 1
     let shapeV := arrow_ipc_checked_fb_ref_target_typed buf base mend tn 2
     let stridesV := arrow_ipc_checked_fb_ref_target_typed buf base mend tn 3
     let dataFp := arrow_ipc_checked_fb_field_off_typed buf base mend tn 4 16
     (tt = -5 ∨ typeTbl = -5 ∨ shapeV = -5 ∨ stridesV = -5 ∨ dataFp = -5) →
      arrow_ipc_checked_validate_tensor_typed buf base mend tn bodyLen = -5) ∧
    (let tt := arrow_ipc_checked_fb_get_u8_typed buf base mend tn 0 0
     let typeTbl := arrow_ipc_checked_fb_subtable_typed buf base mend tn 1
     let shapeV := arrow_ipc_checked_fb_ref_target_typed buf base mend tn 2
     let stridesV := arrow_ipc_checked_fb_ref_target_typed buf base mend tn 3
     let dataFp := arrow_ipc_checked_fb_field_off_typed buf base mend tn 4 16
     tt ≠ -5 → typeTbl ≠ -5 → shapeV ≠ -5 → stridesV ≠ -5 → dataFp ≠ -5 →
     (tt < 1 ∨ tt > 26 ∨ typeTbl = 0) →
      arrow_ipc_checked_validate_tensor_typed buf base mend tn bodyLen = -7) ∧
    (let tt := arrow_ipc_checked_fb_get_u8_typed buf base mend tn 0 0
     let typeTbl := arrow_ipc_checked_fb_subtable_typed buf base mend tn 1
     let shapeV := arrow_ipc_checked_fb_ref_target_typed buf base mend tn 2
     let stridesV := arrow_ipc_checked_fb_ref_target_typed buf base mend tn 3
     let dataFp := arrow_ipc_checked_fb_field_off_typed buf base mend tn 4 16
     1 ≤ tt → tt ≤ 26 → typeTbl > 0 → shapeV ≠ -5 → stridesV ≠ -5 → dataFp ≠ -5 →
     (shapeV = 0 ∨ dataFp = 0) →
      arrow_ipc_checked_validate_tensor_typed buf base mend tn bodyLen = -8) ∧
    (arrow_ipc_checked_validate_tensor_typed buf base mend tn bodyLen = 0 →
      let dataFp := arrow_ipc_checked_fb_field_off_typed buf base mend tn 4 16
      let a := arrow_ipc_checked_get_le_u60_typed buf dataFp
      let b := arrow_ipc_checked_get_le_u60_typed buf (dataFp + 8)
      dataFp ≠ 0 ∧ dataFp ≠ -5 ∧ 0 ≤ a ∧ 0 ≤ b ∧ a % 8 = 0 ∧ a ≤ bodyLen ∧ b ≤ bodyLen - a) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro tt typeTbl shapeV stridesV dataFp hbad
    unfold arrow_ipc_checked_validate_tensor_typed; extract_lets
    have hc1 : (decide (tt = -5) || decide (typeTbl = -5) || decide (shapeV = -5) ||
                decide (stridesV = -5) || decide (dataFp = -5)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      rcases hbad with h1 | h2 | h3 | h4 | h5
      · exact Or.inl (Or.inl (Or.inl (Or.inl h1)))
      · exact Or.inl (Or.inl (Or.inl (Or.inr h2)))
      · exact Or.inl (Or.inl (Or.inr h3))
      · exact Or.inl (Or.inr h4)
      · exact Or.inr h5
    rw [dite_eq_left hc1]
  · intro tt typeTbl shapeV stridesV dataFp h1 h2 h3 h4 h5 hbad
    unfold arrow_ipc_checked_validate_tensor_typed; extract_lets
    have hc1 : ¬ ((decide (tt = -5) || decide (typeTbl = -5) || decide (shapeV = -5) ||
                   decide (stridesV = -5) || decide (dataFp = -5)) = true) := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    have hc2 : (decide (tt < 1) || decide (tt > 26) || decide (typeTbl = 0)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      rcases hbad with ha | hb | hc
      · exact Or.inl (Or.inl ha)
      · exact Or.inl (Or.inr hb)
      · exact Or.inr hc
    rw [dite_eq_right hc1, dite_eq_left hc2]
  · intro tt typeTbl shapeV stridesV dataFp ht1 ht2 htp h3 h4 h5 hmiss
    unfold arrow_ipc_checked_validate_tensor_typed; extract_lets
    have hc1 : ¬ ((decide (tt = -5) || decide (typeTbl = -5) || decide (shapeV = -5) ||
                   decide (stridesV = -5) || decide (dataFp = -5)) = true) := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    have hc2 : ¬ ((decide (tt < 1) || decide (tt > 26) || decide (typeTbl = 0)) = true) := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    have hc3 : (decide (shapeV = 0) || decide (dataFp = 0)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hmiss
    rw [dite_eq_right hc1, dite_eq_right hc2, dite_eq_left hc3]
  · intro hok
    unfold arrow_ipc_checked_validate_tensor_typed at hok
    dsimp only at hok
    let tt := arrow_ipc_checked_fb_get_u8_typed buf base mend tn 0 0
    let typeTbl := arrow_ipc_checked_fb_subtable_typed buf base mend tn 1
    let shapeV := arrow_ipc_checked_fb_ref_target_typed buf base mend tn 2
    let stridesV := arrow_ipc_checked_fb_ref_target_typed buf base mend tn 3
    let dataFp := arrow_ipc_checked_fb_field_off_typed buf base mend tn 4 16
    by_cases h1 : (decide (tt = -5) || decide (typeTbl = -5) || decide (shapeV = -5) ||
                   decide (stridesV = -5) || decide (dataFp = -5)) = true
    · rw [dite_eq_left h1] at hok; omega
    · by_cases h2 : (decide (tt < 1) || decide (tt > 26) || decide (typeTbl = 0)) = true
      · rw [dite_eq_right h1, dite_eq_left h2] at hok; omega
      · by_cases h3 : (decide (shapeV = 0) || decide (dataFp = 0)) = true
        · rw [dite_eq_right h1, dite_eq_right h2, dite_eq_left h3] at hok; omega
        · by_cases h4 : arrow_ipc_checked_validate_type_table_typed buf base mend tt typeTbl < 0
          · rw [dite_eq_right h1, dite_eq_right h2, dite_eq_right h3, dite_eq_left h4] at hok
            change arrow_ipc_checked_validate_type_table_typed buf base mend tt typeTbl = 0 at hok; omega
          · let scnt := arrow_ipc_checked_fb_vector_len_typed buf base mend shapeV 4 4
            let stcnt := if _h : stridesV = 0 then 0 else arrow_ipc_checked_fb_vector_len_typed buf base mend stridesV 8 8
            by_cases h5 : (decide (scnt < 0) || decide (stcnt < 0)) = true
            · rw [dite_eq_right h1, dite_eq_right h2, dite_eq_right h3, dite_eq_right h4, dite_eq_left h5] at hok; omega
            · by_cases h6 : (decide (stcnt > 0) && !decide (stcnt = scnt)) = true
              · rw [dite_eq_right h1, dite_eq_right h2, dite_eq_right h3, dite_eq_right h4,
                    dite_eq_right h5, dite_eq_left h6] at hok; omega
              · rw [dite_eq_right h1, dite_eq_right h2, dite_eq_right h3, dite_eq_right h4,
                    dite_eq_right h5, dite_eq_right h6] at hok
                have hs16 : arrow_ipc_checked_validate_struct16_at_typed buf dataFp bodyLen true = 0 := by
                  repeat' first | exact hok | (split at hok) | omega
                simp only [Bool.or_eq_true, decide_eq_true_eq] at h1 h3
                have hbd := (arrow_validate_struct16_nodes_buffers_universal buf dataFp 0 bodyLen 0 0 0 0 0 false (by omega)).2.1.mp hs16
                exact ⟨by omega, by omega, hbd⟩

/-- Theorem 15: Arrow IPC File `validate-file` leading/trailing `ARROW1` magic (`-2`),
    signed `int32` bounded `footer_len` (`< 2147483648` -> `-3`), malformed Footer root (`-5`),
    version check (`-6`), and required `Footer.schema` (`st == 0` -> `-3`). -/
theorem arrow_validate_file_header_and_footer_guards_universal
    (buf mt : List Int) (pos end_v flags maxMsgs maxFields maxRows maxNodes maxMeta maxBody : Int)
    (hm : 10 ≤ aI64VecLenTyped mt) :
    ((end_v - pos < 18 ∨
      arrow_ipc_checked_get_u8_typed buf (pos + 6) ≠ 0 ∨
      arrow_ipc_checked_get_u8_typed buf (pos + 7) ≠ 0 ∨
      arrow_ipc_checked_match_arrow1_p_typed buf (end_v - 6) = false) →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_validate_file_typed buf pos end_v flags
          maxMsgs maxFields maxRows maxNodes maxMeta maxBody mt) = -2) ∧
    (end_v - pos ≥ 18 →
      arrow_ipc_checked_get_u8_typed buf (pos + 6) = 0 →
      arrow_ipc_checked_get_u8_typed buf (pos + 7) = 0 →
      arrow_ipc_checked_match_arrow1_p_typed buf (end_v - 6) = true →
      let flen := arrow_ipc_checked_get_le32_typed buf (end_v - 10)
      (flen < 4 ∨ flen ≥ 2147483648 ∨ flen > end_v - pos - 18 ∨ flen > maxMeta) →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_validate_file_typed buf pos end_v flags
          maxMsgs maxFields maxRows maxNodes maxMeta maxBody mt) = -3) ∧
    (end_v - pos ≥ 18 →
      arrow_ipc_checked_get_u8_typed buf (pos + 6) = 0 →
      arrow_ipc_checked_get_u8_typed buf (pos + 7) = 0 →
      arrow_ipc_checked_match_arrow1_p_typed buf (end_v - 6) = true →
      let flen := arrow_ipc_checked_get_le32_typed buf (end_v - 10)
      4 ≤ flen → flen < 2147483648 → flen ≤ end_v - pos - 18 → flen ≤ maxMeta →
      arrow_ipc_checked_fb_root_typed buf (end_v - 10 - flen) (end_v - 10) < 0 →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_validate_file_typed buf pos end_v flags
          maxMsgs maxFields maxRows maxNodes maxMeta maxBody mt) = -5) ∧
    (end_v - pos ≥ 18 →
      arrow_ipc_checked_get_u8_typed buf (pos + 6) = 0 →
      arrow_ipc_checked_get_u8_typed buf (pos + 7) = 0 →
      arrow_ipc_checked_match_arrow1_p_typed buf (end_v - 6) = true →
      let flen := arrow_ipc_checked_get_le32_typed buf (end_v - 10)
      4 ≤ flen → flen < 2147483648 → flen ≤ end_v - pos - 18 → flen ≤ maxMeta →
      let foff := end_v - 10 - flen
      let fend := end_v - 10
      let ft := arrow_ipc_checked_fb_root_typed buf foff fend
      ft ≥ 0 →
      let fver := arrow_ipc_checked_fb_get_i16_typed buf foff fend ft 0 0
      let st := arrow_ipc_checked_fb_subtable_typed buf foff fend ft 1
      let dv := arrow_ipc_checked_fb_ref_target_typed buf foff fend ft 2
      let bv := arrow_ipc_checked_fb_ref_target_typed buf foff fend ft 3
      fver ≠ -99999 → st ≠ -5 → dv ≠ -5 → bv ≠ -5 →
      arrow_ipc_checked_validate_kv_vec_typed buf foff fend ft 4 flen ≥ 0 →
      arrow_ipc_checked_check_version_typed fver flags = 0 →
      st = 0 →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_validate_file_typed buf pos end_v flags
          maxMsgs maxFields maxRows maxNodes maxMeta maxBody mt) = -3) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hbad
    have hv : arrow_ipc_checked_validate_file_typed buf pos end_v flags
        maxMsgs maxFields maxRows maxNodes maxMeta maxBody mt =
        arrow_ipc_checked_meta_fail_typed mt (-2) := by
      unfold arrow_ipc_checked_validate_file_typed; extract_lets
      have hcond : (if _h : end_v - pos < 18 then true
        else if _h : (!decide (arrow_ipc_checked_get_u8_typed buf (pos + 6) = 0)) = true then true
        else if _h : (!decide (arrow_ipc_checked_get_u8_typed buf (pos + 7) = 0)) = true then true
        else !arrow_ipc_checked_match_arrow1_p_typed buf (end_v - 6)) = true := by
        rcases hbad with h1 | h2 | h3 | h4
        · simp only [h1, ↓reduceDIte]
        · split
          · rfl
          · simp only [show decide (arrow_ipc_checked_get_u8_typed buf (pos + 6) = 0) = false by
              simp only [decide_eq_false_iff_not]; exact h2, Bool.not_false, ↓reduceDIte]
        · split
          · rfl
          · split
            · rfl
            · simp only [show decide (arrow_ipc_checked_get_u8_typed buf (pos + 7) = 0) = false by
                simp only [decide_eq_false_iff_not]; exact h3, Bool.not_false, ↓reduceDIte]
        · split
          · rfl
          · split
            · rfl
            · split
              · rfl
              · simp only [h4, Bool.not_false]
      rw [dite_eq_left hcond]
    rw [hv]; exact meta_fail_rc mt (-2) hm (by omega)
  · intro hav hp6 hp7 htail flen hbad
    have hv : arrow_ipc_checked_validate_file_typed buf pos end_v flags
        maxMsgs maxFields maxRows maxNodes maxMeta maxBody mt =
        arrow_ipc_checked_meta_fail_typed mt (-3) := by
      unfold arrow_ipc_checked_validate_file_typed; extract_lets
      have hcond : ¬ ((if _h : end_v - pos < 18 then true
        else if _h : (!decide (arrow_ipc_checked_get_u8_typed buf (pos + 6) = 0)) = true then true
        else if _h : (!decide (arrow_ipc_checked_get_u8_typed buf (pos + 7) = 0)) = true then true
        else !arrow_ipc_checked_match_arrow1_p_typed buf (end_v - 6)) = true) := by
        simp only [show ¬ (end_v - pos < 18) by omega, hp6, hp7, htail,
                   decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, not_false_eq_true]
      rw [dite_eq_right hcond]
      have hfl : (decide (flen < 4) || decide (flen ≥ 2147483648) ||
                  decide (flen > end_v - pos - 18) || decide (flen > maxMeta)) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]
        rcases hbad with h1 | h2 | h3 | h4
        · exact Or.inl (Or.inl (Or.inl h1))
        · exact Or.inl (Or.inl (Or.inr h2))
        · exact Or.inl (Or.inr h3)
        · exact Or.inr h4
      rw [dite_eq_left hfl]
    rw [hv]; exact meta_fail_rc mt (-3) hm (by omega)
  · intro hav hp6 hp7 htail flen hf1 hf1b hf2 hf3 hroot
    have hv : arrow_ipc_checked_validate_file_typed buf pos end_v flags
        maxMsgs maxFields maxRows maxNodes maxMeta maxBody mt =
        arrow_ipc_checked_meta_fail_typed mt (-5) := by
      unfold arrow_ipc_checked_validate_file_typed; extract_lets
      have hcond : ¬ ((if _h : end_v - pos < 18 then true
        else if _h : (!decide (arrow_ipc_checked_get_u8_typed buf (pos + 6) = 0)) = true then true
        else if _h : (!decide (arrow_ipc_checked_get_u8_typed buf (pos + 7) = 0)) = true then true
        else !arrow_ipc_checked_match_arrow1_p_typed buf (end_v - 6)) = true) := by
        simp only [show ¬ (end_v - pos < 18) by omega, hp6, hp7, htail,
                   decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, not_false_eq_true]
      have hfl : ¬ ((decide (flen < 4) || decide (flen ≥ 2147483648) ||
                     decide (flen > end_v - pos - 18) || decide (flen > maxMeta)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      rw [dite_eq_right hcond, dite_eq_right hfl, dite_eq_left hroot]
    rw [hv]; exact meta_fail_rc mt (-5) hm (by omega)
  · intro hav hp6 hp7 htail flen hf1 hf1b hf2 hf3 foff fend ft hft fver st dv bv h1 h2 h3 h4 hkv hver hst0
    have hv : arrow_ipc_checked_validate_file_typed buf pos end_v flags
        maxMsgs maxFields maxRows maxNodes maxMeta maxBody mt =
        arrow_ipc_checked_meta_fail_typed mt (-3) := by
      unfold arrow_ipc_checked_validate_file_typed; extract_lets
      have hcond : ¬ ((if _h : end_v - pos < 18 then true
        else if _h : (!decide (arrow_ipc_checked_get_u8_typed buf (pos + 6) = 0)) = true then true
        else if _h : (!decide (arrow_ipc_checked_get_u8_typed buf (pos + 7) = 0)) = true then true
        else !arrow_ipc_checked_match_arrow1_p_typed buf (end_v - 6)) = true) := by
        simp only [show ¬ (end_v - pos < 18) by omega, hp6, hp7, htail,
                   decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, not_false_eq_true]
      have hfl : ¬ ((decide (flen < 4) || decide (flen ≥ 2147483648) ||
                     decide (flen > end_v - pos - 18) || decide (flen > maxMeta)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have hft' : ¬ (ft < 0) := by omega
      have hc1 : ¬ ((decide (fver = -99999) || decide (st = -5) || decide (dv = -5) || decide (bv = -5)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have hc2 : ¬ (arrow_ipc_checked_validate_kv_vec_typed buf foff fend ft 4 flen < 0) := by omega
      have hc3 : ¬ (arrow_ipc_checked_check_version_typed fver flags < 0) := by omega
      rw [dite_eq_right hcond, dite_eq_right hfl, dite_eq_right hft',
          dite_eq_right hc1, dite_eq_right hc2, dite_eq_right hc3, dite_eq_left hst0]
    rw [hv]; exact meta_fail_rc mt (-3) hm (by omega)

private theorem block_extent_ok_iff (buf : List Int) (p prevEnd frel maxMeta : Int) :
    arrow_ipc_checked_block_extent_ok_p_typed buf p prevEnd frel maxMeta = true ↔
      let boff := arrow_ipc_checked_get_le_u60_typed buf p
      let bmeta := arrow_ipc_checked_get_le_i32_typed buf (p + 8)
      let bbody := arrow_ipc_checked_get_le_u60_typed buf (p + 16)
      prevEnd ≤ boff ∧ boff % 8 = 0 ∧ 8 ≤ bmeta ∧ bmeta % 8 = 0 ∧ bmeta ≤ maxMeta ∧
      0 ≤ bbody ∧ bbody % 8 = 0 ∧ boff ≤ frel ∧ bmeta ≤ frel - boff ∧ bbody ≤ frel - boff - bmeta := by
  unfold arrow_ipc_checked_block_extent_ok_p_typed; dsimp only
  simp only [Bool.and_eq_true, decide_eq_true_eq, Int.fmod_eq_emod,
             show (0 : Int) ≤ 8 by omega, true_or, ↓reduceIte, Int.add_zero]
  constructor
  · intro h; omega
  · intro h; rcases h with ⟨h1, h2, h3, h4, h5, h6, h7, h8, h9, h10⟩
    exact ⟨⟨⟨⟨⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩, h7⟩, h8⟩, h9⟩, h10⟩

private theorem check_blocks_monotonic_sound_nat (buf : List Int)
    (ddata dcnt bdata bcnt frel maxMeta : Int) : ∀ (r : Nat) (di bi prevEnd : Int),
    arrow_ipc_checked_check_blocks_monotonic_loop_typed buf ddata di dcnt bdata bi bcnt
      prevEnd frel maxMeta (r : Int) (by omega) = 0 →
    (∀ k : Int, di ≤ k → k < dcnt →
      arrow_ipc_checked_block_extent_ok_p_typed buf (ddata + k * 24) prevEnd frel maxMeta = true) ∧
    (∀ k : Int, bi ≤ k → k < bcnt →
      arrow_ipc_checked_block_extent_ok_p_typed buf (bdata + k * 24) prevEnd frel maxMeta = true)
  | 0, di, bi, prevEnd, hok => by
    rw [arrow_ipc_checked_check_blocks_monotonic_loop_typed] at hok
    split at hok
    · rename_i hdone; simp only [Bool.and_eq_true, decide_eq_true_eq] at hdone
      exact ⟨fun k h1 h2 => by omega, fun k h1 h2 => by omega⟩
    · simp only [show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte] at hok; omega
  | r + 1, di, bi, prevEnd, hok => by
    rw [arrow_ipc_checked_check_blocks_monotonic_loop_typed] at hok
    split at hok
    · rename_i hdone; simp only [Bool.and_eq_true, decide_eq_true_eq] at hdone
      exact ⟨fun k h1 h2 => by omega, fun k h1 h2 => by omega⟩
    · rename_i hnotdone
      simp only [show ¬ (((r + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte] at hok
      split at hok; · omega
      rename_i hpick_nn
      have hpick_ok : (arrow_ipc_checked_pick_next_block_typed buf ddata di dcnt bdata bi bcnt prevEnd frel maxMeta = 1 ∧
          arrow_ipc_checked_block_extent_ok_p_typed buf (ddata + di * 24) prevEnd frel maxMeta = true) ∨
         (arrow_ipc_checked_pick_next_block_typed buf ddata di dcnt bdata bi bcnt prevEnd frel maxMeta = 2 ∧
          arrow_ipc_checked_block_extent_ok_p_typed buf (bdata + bi * 24) prevEnd frel maxMeta = true) := by
        unfold arrow_ipc_checked_pick_next_block_typed at hpick_nn ⊢
        split at hpick_nn
        · split at hpick_nn
          · rename_i h1 h2; exact Or.inr ⟨by simp only [h1, h2, ↓reduceDIte], h2⟩
          · omega
        · split at hpick_nn
          · split at hpick_nn
            · rename_i h1 h2 h3; exact Or.inl ⟨by simp only [h1, h2, h3, ↓reduceDIte], h3⟩
            · omega
          · dsimp only at hpick_nn
            split at hpick_nn; · omega
            split at hpick_nn
            · split at hpick_nn
              · rename_i h1 h2 h3 h4 h5; exact Or.inl ⟨by simp only [h1, h2, h3, h4, h5, Bool.false_eq_true, ↓reduceDIte], h5⟩
              · omega
            · split at hpick_nn
              · rename_i h1 h2 h3 h4 h5; exact Or.inr ⟨by simp only [h1, h2, h3, h4, h5, Bool.false_eq_true, ↓reduceDIte], h5⟩
              · omega
      have hr' : ((r + 1 : Nat) : Int) - 1 = (r : Int) := by omega
      rcases hpick_ok with ⟨hp1, hcur⟩ | ⟨hp2, hcur⟩
      · simp only [hp1, ↓reduceDIte, hr'] at hok
        have hcur_iff := (block_extent_ok_iff buf (ddata + di * 24) prevEnd frel maxMeta).mp hcur
        have hge : prevEnd ≤ arrow_ipc_checked_block_end_off_typed buf (ddata + di * 24) := by
          unfold arrow_ipc_checked_block_end_off_typed; omega
        have hrec := check_blocks_monotonic_sound_nat buf ddata dcnt bdata bcnt frel maxMeta r
          (di + 1) bi (arrow_ipc_checked_block_end_off_typed buf (ddata + di * 24)) hok
        constructor
        · intro k hk1 hk2
          by_cases heq : k = di
          · subst heq; exact hcur
          · have hk := (block_extent_ok_iff buf (ddata + k * 24) _ frel maxMeta).mp (hrec.1 k (by omega) hk2)
            rw [block_extent_ok_iff]; omega
        · intro k hk1 hk2
          have hk := (block_extent_ok_iff buf (bdata + k * 24) _ frel maxMeta).mp (hrec.2 k hk1 hk2)
          rw [block_extent_ok_iff]; omega
      · simp only [hp2, show ¬ ((2 : Int) = 1) by omega, ↓reduceDIte, hr'] at hok
        have hcur_iff := (block_extent_ok_iff buf (bdata + bi * 24) prevEnd frel maxMeta).mp hcur
        have hge : prevEnd ≤ arrow_ipc_checked_block_end_off_typed buf (bdata + bi * 24) := by
          unfold arrow_ipc_checked_block_end_off_typed; omega
        have hrec := check_blocks_monotonic_sound_nat buf ddata dcnt bdata bcnt frel maxMeta r
          di (bi + 1) (arrow_ipc_checked_block_end_off_typed buf (bdata + bi * 24)) hok
        constructor
        · intro k hk1 hk2
          have hk := (block_extent_ok_iff buf (ddata + k * 24) _ frel maxMeta).mp (hrec.1 k hk1 hk2)
          rw [block_extent_ok_iff]; omega
        · intro k hk1 hk2
          by_cases heq : k = bi
          · subst heq; exact hcur
          · have hk := (block_extent_ok_iff buf (bdata + k * 24) _ frel maxMeta).mp (hrec.2 k (by omega) hk2)
            rw [block_extent_ok_iff]; omega

private theorem check_blocks_monotonic_sound (buf : List Int)
    (ddata di dcnt bdata bi bcnt prevEnd frel maxMeta rem : Int) (hrem : rem ≥ 0)
    (hok : arrow_ipc_checked_check_blocks_monotonic_loop_typed buf ddata di dcnt bdata bi bcnt
      prevEnd frel maxMeta rem hrem = 0) :
    (∀ k : Int, di ≤ k → k < dcnt →
      arrow_ipc_checked_block_extent_ok_p_typed buf (ddata + k * 24) prevEnd frel maxMeta = true) ∧
    (∀ k : Int, bi ≤ k → k < bcnt →
      arrow_ipc_checked_block_extent_ok_p_typed buf (bdata + k * 24) prevEnd frel maxMeta = true) := by
  generalize hr : rem.toNat = r
  have heq : rem = (r : Int) := by omega
  subst heq
  exact check_blocks_monotonic_sound_nat buf ddata dcnt bdata bcnt frel maxMeta r di bi prevEnd hok

/-- Theorem 16: Strictly `O(n)` File Footer `Block` monotonicity & embedded stream reconciliation:
    - `check-blocks-monotonic-loop == 0` implies every `dictionaries` and `recordBatches` block is
      8B-aligned, non-overlapping past `prevEnd`, and strictly inside `[prevEnd .. frel]`,
    - Duplicate/overlapping/out-of-order blocks (`doff < prevEnd ∨ boff < prevEnd ∨ doff == boff`)
      fail `pick-next-block` with `-3`,
    - `block-matches-frame?` enforces exact zero-slack `offset`, `metaDataLength == pre + mlen`, and `bodyLength`,
    - `step-file-msg` enforces the Footer version ceiling (`mver > fver` -> `-3`), wire `max-body-bytes` (`-11`),
      and exact block match (`-3`); `scan-file-stream-loop` rejects trailing garbage after EOS and unconsumed blocks (`-3`). -/
theorem arrow_file_blocks_monotonic_and_reconcile_universal
    (buf mt : List Int) (pos cur foff fver base mend frameRel frameMeta
      ddata di dcnt bdata bi bcnt prevEnd frel flags maxMsgs maxRows maxNodes
      maxMeta maxBody expNodes expBufs bufMode reqDmask seenDmask rem : Int)
    (hm : 10 ≤ aI64VecLenTyped mt) (hrem : rem ≥ 0) :
    (arrow_ipc_checked_check_blocks_monotonic_loop_typed buf ddata di dcnt bdata bi bcnt
      prevEnd frel maxMeta rem hrem = 0 →
      (∀ k : Int, di ≤ k → k < dcnt →
        arrow_ipc_checked_block_extent_ok_p_typed buf (ddata + k * 24) prevEnd frel maxMeta = true) ∧
      (∀ k : Int, bi ≤ k → k < bcnt →
        arrow_ipc_checked_block_extent_ok_p_typed buf (bdata + k * 24) prevEnd frel maxMeta = true)) ∧
    (di < dcnt → bi < bcnt →
      let doff := arrow_ipc_checked_get_le_u60_typed buf (ddata + di * 24)
      let boff := arrow_ipc_checked_get_le_u60_typed buf (bdata + bi * 24)
      (doff < prevEnd ∨ boff < prevEnd ∨ doff = boff) →
      arrow_ipc_checked_pick_next_block_typed buf ddata di dcnt bdata bi bcnt prevEnd frel maxMeta = -3) ∧
    (arrow_ipc_checked_block_matches_frame_p_typed buf bdata frameRel frameMeta maxBody = true ↔
      arrow_ipc_checked_get_le_u60_typed buf bdata = frameRel ∧
      arrow_ipc_checked_get_le_i32_typed buf (bdata + 8) = frameMeta ∧
      arrow_ipc_checked_get_le_u60_typed buf (bdata + 16) = maxBody) ∧
    (let m := arrow_ipc_checked_fb_root_typed buf base mend
     m ≥ 0 →
     let mver := arrow_ipc_checked_fb_get_i16_typed buf base mend m 0 0
     let htype := arrow_ipc_checked_fb_get_u8_typed buf base mend m 1 0
     let htbl := arrow_ipc_checked_fb_subtable_typed buf base mend m 2
     let blen := arrow_ipc_checked_fb_get_u60_typed buf base mend m 3 0
     mver ≠ -99999 → htype ≠ -5 → htbl ≠ -5 → blen ≠ -5 →
     arrow_ipc_checked_validate_kv_vec_typed buf base mend m 4 (mend - base) ≥ 0 →
     arrow_ipc_checked_check_version_typed mver flags = 0 →
     mver > fver →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_step_file_msg_typed buf base mend foff fver frameRel frameMeta
          ddata di dcnt bdata bi bcnt flags maxRows maxNodes maxBody
          expNodes expBufs bufMode reqDmask seenDmask mt) = -3) ∧
    (let m := arrow_ipc_checked_fb_root_typed buf base mend
     m ≥ 0 →
     let mver := arrow_ipc_checked_fb_get_i16_typed buf base mend m 0 0
     let htype := arrow_ipc_checked_fb_get_u8_typed buf base mend m 1 0
     let htbl := arrow_ipc_checked_fb_subtable_typed buf base mend m 2
     let blen := arrow_ipc_checked_fb_get_u60_typed buf base mend m 3 0
     mver ≠ -99999 → htype ≠ -5 → htbl ≠ -5 → blen ≠ -5 →
     arrow_ipc_checked_validate_kv_vec_typed buf base mend m 4 (mend - base) ≥ 0 →
     arrow_ipc_checked_check_version_typed mver flags = 0 →
     mver ≤ fver → 1 ≤ htype → htype ≤ 4 → htbl ≠ 0 →
     0 ≤ blen → blen % 8 = 0 → blen ≤ foff - mend →
     blen > maxBody - arrow_ipc_checked_get_i64_typed mt 8 →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_step_file_msg_typed buf base mend foff fver frameRel frameMeta
          ddata di dcnt bdata bi bcnt flags maxRows maxNodes maxBody
          expNodes expBufs bufMode reqDmask seenDmask mt) = -11) ∧
    (cur ≥ foff → (cur ≠ foff ∨ di ≠ dcnt ∨ bi ≠ bcnt) →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_scan_file_stream_loop_typed buf pos cur foff fver ddata di dcnt bdata bi bcnt
          flags maxMsgs maxRows maxNodes maxMeta maxBody expNodes expBufs bufMode reqDmask seenDmask mt rem hrem) = -3) ∧
    (cur < foff → rem = 0 →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_scan_file_stream_loop_typed buf pos cur foff fver ddata di dcnt bdata bi bcnt
          flags maxMsgs maxRows maxNodes maxMeta maxBody expNodes expBufs bufMode reqDmask seenDmask mt rem hrem) = -10) ∧
    (cur < foff → rem > 0 →
     let pr := arrow_ipc_checked_parse_stream_prefix_typed buf cur foff flags maxMeta
     pr ≥ 0 →
     arrow_ipc_checked_div_pos_typed pr 2 = 0 →
     let pre := if Int.fmod pr 2 = 1 then 8 else 4
     (cur + pre ≠ foff ∨ di ≠ dcnt ∨ bi ≠ bcnt) →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_scan_file_stream_loop_typed buf pos cur foff fver ddata di dcnt bdata bi bcnt
          flags maxMsgs maxRows maxNodes maxMeta maxBody expNodes expBufs bufMode reqDmask seenDmask mt rem hrem) = -3) ∧
    (arrow_ipc_checked_block_extent_ok_p_typed buf bdata prevEnd frel maxMeta = true ↔
      let boff := arrow_ipc_checked_get_le_u60_typed buf bdata
      let bmeta := arrow_ipc_checked_get_le_i32_typed buf (bdata + 8)
      let bbody := arrow_ipc_checked_get_le_u60_typed buf (bdata + 16)
      prevEnd ≤ boff ∧ boff % 8 = 0 ∧ 8 ≤ bmeta ∧ bmeta % 8 = 0 ∧ bmeta ≤ maxMeta ∧
      0 ≤ bbody ∧ bbody % 8 = 0 ∧ boff ≤ frel ∧ bmeta ≤ frel - boff ∧ bbody ≤ frel - boff - bmeta) := by
  refine ⟨check_blocks_monotonic_sound buf ddata di dcnt bdata bi bcnt prevEnd frel maxMeta rem hrem,
          ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hdi hbi doff boff hbad
    unfold arrow_ipc_checked_pick_next_block_typed; extract_lets
    have h1 : ¬ (di ≥ dcnt) := by omega
    have h2 : ¬ (bi ≥ bcnt) := by omega
    have hc : (decide (doff < prevEnd) || decide (boff < prevEnd) || decide (doff = boff)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      rcases hbad with ha | hb | hc
      · exact Or.inl (Or.inl ha)
      · exact Or.inl (Or.inr hb)
      · exact Or.inr hc
    rw [dite_eq_right h1, dite_eq_right h2, dite_eq_left hc]
  · unfold arrow_ipc_checked_block_matches_frame_p_typed
    constructor
    · intro h
      split at h
      · split at h
        · simp only [decide_eq_true_eq] at h; exact ⟨‹_›, ‹_›, h⟩
        · cases h
      · cases h
    · rintro ⟨h1, h2, h3⟩; simp only [h1, h2, h3, ↓reduceDIte, decide_true]
  · intro m hm0 mver htype htbl blen h1 h2 h3 h4 hkv hver hne
    have hv : arrow_ipc_checked_step_file_msg_typed buf base mend foff fver frameRel frameMeta
        ddata di dcnt bdata bi bcnt flags maxRows maxNodes maxBody
        expNodes expBufs bufMode reqDmask seenDmask mt = arrow_ipc_checked_meta_fail_typed mt (-3) := by
      unfold arrow_ipc_checked_step_file_msg_typed; extract_lets
      have hc0 : ¬ (m < 0) := by omega
      have hc1 : ¬ ((decide (mver = -99999) || decide (htype = -5) || decide (htbl = -5) || decide (blen = -5)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have hc2 : ¬ (arrow_ipc_checked_validate_kv_vec_typed buf base mend m 4 (mend - base) < 0) := by omega
      have hc3 : ¬ (arrow_ipc_checked_check_version_typed mver flags < 0) := by omega
      have hc4 : mver > fver := hne
      rw [dite_eq_right hc0, dite_eq_right hc1, dite_eq_right hc2, dite_eq_right hc3, dite_eq_left hc4]
    rw [hv]; exact meta_fail_rc mt (-3) hm (by omega)
  · intro m hm0 mver htype htbl blen h1 h2 h3 h4 hkv hver hveq ht1 ht4 htnz hb0 hba hbr hbomb
    have hv : arrow_ipc_checked_step_file_msg_typed buf base mend foff fver frameRel frameMeta
        ddata di dcnt bdata bi bcnt flags maxRows maxNodes maxBody
        expNodes expBufs bufMode reqDmask seenDmask mt = arrow_ipc_checked_meta_fail_typed mt (-11) := by
      unfold arrow_ipc_checked_step_file_msg_typed; extract_lets
      have hc0 : ¬ (m < 0) := by omega
      have hc1 : ¬ ((decide (mver = -99999) || decide (htype = -5) || decide (htbl = -5) || decide (blen = -5)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have hc2 : ¬ (arrow_ipc_checked_validate_kv_vec_typed buf base mend m 4 (mend - base) < 0) := by omega
      have hc3 : ¬ (arrow_ipc_checked_check_version_typed mver flags < 0) := by omega
      have hc4 : ¬ (mver > fver) := by omega
      have hc5 : ¬ ((decide (htype < 1) || decide (htype > 4) || decide (htbl = 0)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have hc6 : ¬ ((decide (blen < 0) || !decide (Int.fmod blen 8 = 0) || decide (blen > foff - mend)) = true) := by
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not,
                   Int.fmod_eq_emod, show (0 : Int) ≤ 8 by omega, true_or, ↓reduceIte, Int.add_zero]; omega
      rw [dite_eq_right hc0, dite_eq_right hc1, dite_eq_right hc2, dite_eq_right hc3,
          dite_eq_right hc4, dite_eq_right hc5, dite_eq_right hc6, dite_eq_left hbomb]
    rw [hv]; exact meta_fail_rc mt (-11) hm (by omega)
  · intro hge hbad
    rw [arrow_ipc_checked_scan_file_stream_loop_typed]
    simp only [hge, ↓reduceDIte]
    have hc : ¬ ((decide (cur = foff) && decide (di = dcnt) && decide (bi = bcnt)) = true) := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    rw [dite_eq_right hc]; exact meta_fail_rc mt (-3) hm (by omega)
  · intro hlt hr0
    rw [arrow_ipc_checked_scan_file_stream_loop_typed]
    simp only [show ¬ (cur ≥ foff) by omega, show rem ≤ 0 by omega, ↓reduceDIte]
    exact meta_fail_rc mt (-10) hm (by omega)
  · intro hlt hrpos pr hpr0 hml0 pre hbad
    rw [arrow_ipc_checked_scan_file_stream_loop_typed]
    simp only [show ¬ (cur ≥ foff) by omega, show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
    have hpr : ¬ (pr < 0) := by omega
    rw [dite_eq_right hpr]
    rw [dite_eq_left hml0]
    have hpe : (if _h : Int.fmod pr 2 = 1 then (8 : Int) else 4) = pre := by
      dsimp only [pre]; split <;> rfl
    have hc : ¬ ((decide (cur + (if _h : Int.fmod pr 2 = 1 then (8 : Int) else 4) = foff) &&
                  decide (di = dcnt) && decide (bi = bcnt)) = true) := by
      rw [hpe]; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    rw [dite_eq_right hc]; exact meta_fail_rc mt (-3) hm (by omega)
  · unfold arrow_ipc_checked_block_extent_ok_p_typed; dsimp only
    simp only [Bool.and_eq_true, decide_eq_true_eq, Int.fmod_eq_emod,
               show (0 : Int) ≤ 8 by omega, true_or, ↓reduceIte, Int.add_zero]
    constructor
    · intro h; omega
    · intro h; rcases h with ⟨h1, h2, h3, h4, h5, h6, h7, h8, h9, h10⟩
      exact ⟨⟨⟨⟨⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩, h7⟩, h8⟩, h9⟩, h10⟩

/-- Theorem 17: Encapsulated stream message prefix parser (`parse-stream-prefix`):
    continuation `0xFFFFFFFF` framing, legacy rejection under `ARROW-FLAG-FORBID-LEGACY-STREAM`,
    EOS (`mlen = 0`), signed `i32` upper bound `< 2147483648`, 8B alignment, and `max-meta-bytes` (`-4`). -/
theorem arrow_parse_stream_prefix_universal
    (buf : List Int) (cur end_v flags maxMeta : Int) :
    (end_v - cur < 4 →
      arrow_ipc_checked_parse_stream_prefix_typed buf cur end_v flags maxMeta = -4) ∧
    (end_v - cur ≥ 4 →
      arrow_ipc_checked_get_le32_typed buf cur = 4294967295 →
      end_v - cur < 8 →
      arrow_ipc_checked_parse_stream_prefix_typed buf cur end_v flags maxMeta = -4) ∧
    (end_v - cur ≥ 4 →
      arrow_ipc_checked_get_le32_typed buf cur ≠ 4294967295 →
      arrow_ipc_checked_flag_set_p_typed flags 8 = true →
      arrow_ipc_checked_parse_stream_prefix_typed buf cur end_v flags maxMeta = -4) ∧
    (end_v - cur ≥ 8 →
      arrow_ipc_checked_get_le32_typed buf cur = 4294967295 →
      arrow_ipc_checked_get_le32_typed buf (cur + 4) = 0 →
      arrow_ipc_checked_parse_stream_prefix_typed buf cur end_v flags maxMeta = 1) ∧
    (end_v - cur ≥ 8 →
      arrow_ipc_checked_get_le32_typed buf cur = 4294967295 →
      let mlen := arrow_ipc_checked_get_le32_typed buf (cur + 4)
      mlen ≠ 0 →
      (mlen ≥ 2147483648 ∨ mlen > maxMeta ∨ mlen > end_v - cur - 8 ∨ (8 + mlen) % 8 ≠ 0) →
      arrow_ipc_checked_parse_stream_prefix_typed buf cur end_v flags maxMeta = -4) ∧
    (end_v - cur ≥ 8 →
      arrow_ipc_checked_get_le32_typed buf cur = 4294967295 →
      let mlen := arrow_ipc_checked_get_le32_typed buf (cur + 4)
      0 < mlen → mlen < 2147483648 → mlen ≤ maxMeta → mlen ≤ end_v - cur - 8 →
      (8 + mlen) % 8 = 0 →
      arrow_ipc_checked_parse_stream_prefix_typed buf cur end_v flags maxMeta = mlen * 2 + 1) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hlt; unfold arrow_ipc_checked_parse_stream_prefix_typed; simp only [hlt, ↓reduceDIte]
  · intro hge hcont hlt
    unfold arrow_ipc_checked_parse_stream_prefix_typed; dsimp only
    simp only [show ¬ (end_v - cur < 4) by omega, hcont, decide_true, Bool.true_and,
               show decide (end_v - cur < 8) = true by simp only [decide_eq_true_eq]; omega, ↓reduceDIte]
  · intro hge hne hfl
    unfold arrow_ipc_checked_parse_stream_prefix_typed; dsimp only
    have hnd : decide (arrow_ipc_checked_get_le32_typed buf cur = 4294967295) = false := by
      simp only [decide_eq_false_iff_not]; exact hne
    simp only [show ¬ (end_v - cur < 4) by omega, hnd, Bool.false_and, Bool.false_eq_true,
               Bool.not_false, Bool.true_and, hfl, ↓reduceDIte]
  · intro hge hcont h0
    unfold arrow_ipc_checked_parse_stream_prefix_typed; dsimp only
    simp only [show ¬ (end_v - cur < 4) by omega, hcont, decide_true, Bool.true_and,
               show ¬ (end_v - cur < 8) by omega, decide_false, Bool.false_eq_true,
               Bool.not_true, Bool.false_and, ↓reduceDIte, h0]
  · intro hge hcont mlen hnz hbad
    unfold arrow_ipc_checked_parse_stream_prefix_typed; dsimp only
    simp only [show ¬ (end_v - cur < 4) by omega, hcont, decide_true, Bool.true_and,
               show ¬ (end_v - cur < 8) by omega, decide_false, Bool.false_eq_true,
               Bool.not_true, Bool.false_and, ↓reduceDIte]
    split
    · rename_i h; change mlen = 0 at h; omega
    · split
      · rfl
      · rename_i _ h; exfalso; apply h
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not,
                   Int.fmod_eq_emod, show (0 : Int) ≤ 8 by omega, true_or, ↓reduceIte, Int.add_zero]
        omega
  · intro hge hcont mlen hpos hlt hmax hroom halign
    unfold arrow_ipc_checked_parse_stream_prefix_typed; dsimp only
    simp only [show ¬ (end_v - cur < 4) by omega, hcont, decide_true, Bool.true_and,
               show ¬ (end_v - cur < 8) by omega, decide_false, Bool.false_eq_true,
               Bool.not_true, Bool.false_and, ↓reduceDIte]
    split
    · rename_i h; change mlen = 0 at h; omega
    · split
      · rename_i _ h
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not,
                   Int.fmod_eq_emod, show (0 : Int) ≤ 8 by omega, true_or, ↓reduceIte, Int.add_zero] at h
        omega
      · rfl

/-- Theorem 18: `validate-schema-msg` and `step-stream-msg` universal error guards:
    FlatBuffers root (`-5`), version & `header_type` (`-6`, including unsupported `SparseTensor = 5`),
    body framing/alignment (`-4`), cumulative wire `max-body-bytes` cap (`-11`),
    leading-Schema enforcement & duplicate-Schema rejection (`-7`). -/
theorem arrow_step_stream_msg_and_schema_msg_universal
    (buf mt : List Int) (base mend flags maxFields maxRows maxNodes maxBody remAfter
      expNodes expBufs bufMode reqDmask seenDmask : Int)
    (hm : 10 ≤ aI64VecLenTyped mt) :
    (arrow_ipc_checked_fb_root_typed buf base mend < 0 →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_validate_schema_msg_typed buf base mend flags maxFields mt) = -5 ∧
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_step_stream_msg_typed buf base mend flags
          maxRows maxNodes maxBody remAfter expNodes expBufs bufMode reqDmask seenDmask mt) = -5) ∧
    (let m := arrow_ipc_checked_fb_root_typed buf base mend
     m ≥ 0 →
     let mver := arrow_ipc_checked_fb_get_i16_typed buf base mend m 0 0
     let htype := arrow_ipc_checked_fb_get_u8_typed buf base mend m 1 0
     let htbl := arrow_ipc_checked_fb_subtable_typed buf base mend m 2
     let blen := arrow_ipc_checked_fb_get_u60_typed buf base mend m 3 0
     mver ≠ -99999 → htype ≠ -5 → htbl ≠ -5 → blen ≠ -5 →
     arrow_ipc_checked_validate_kv_vec_typed buf base mend m 4 (mend - base) ≥ 0 →
     (arrow_ipc_checked_check_version_typed mver flags < 0 ∨ htype < 1 ∨ htype > 4 ∨ htbl = 0) →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_step_stream_msg_typed buf base mend flags
          maxRows maxNodes maxBody remAfter expNodes expBufs bufMode reqDmask seenDmask mt) = -6) ∧
    (let m := arrow_ipc_checked_fb_root_typed buf base mend
     m ≥ 0 →
     let mver := arrow_ipc_checked_fb_get_i16_typed buf base mend m 0 0
     let htype := arrow_ipc_checked_fb_get_u8_typed buf base mend m 1 0
     let htbl := arrow_ipc_checked_fb_subtable_typed buf base mend m 2
     let blen := arrow_ipc_checked_fb_get_u60_typed buf base mend m 3 0
     mver ≠ -99999 → htype ≠ -5 → htbl ≠ -5 → blen ≠ -5 →
     arrow_ipc_checked_validate_kv_vec_typed buf base mend m 4 (mend - base) ≥ 0 →
     arrow_ipc_checked_check_version_typed mver flags = 0 →
     1 ≤ htype → htype ≤ 4 → htbl ≠ 0 →
     (blen < 0 ∨ blen % 8 ≠ 0 ∨ blen > remAfter) →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_step_stream_msg_typed buf base mend flags
          maxRows maxNodes maxBody remAfter expNodes expBufs bufMode reqDmask seenDmask mt) = -4) ∧
    (let m := arrow_ipc_checked_fb_root_typed buf base mend
     m ≥ 0 →
     let mver := arrow_ipc_checked_fb_get_i16_typed buf base mend m 0 0
     let htype := arrow_ipc_checked_fb_get_u8_typed buf base mend m 1 0
     let htbl := arrow_ipc_checked_fb_subtable_typed buf base mend m 2
     let blen := arrow_ipc_checked_fb_get_u60_typed buf base mend m 3 0
     mver ≠ -99999 → htype ≠ -5 → htbl ≠ -5 → blen ≠ -5 →
     arrow_ipc_checked_validate_kv_vec_typed buf base mend m 4 (mend - base) ≥ 0 →
     arrow_ipc_checked_check_version_typed mver flags = 0 →
     1 ≤ htype → htype ≤ 4 → htbl ≠ 0 →
     0 ≤ blen → blen % 8 = 0 → blen ≤ remAfter →
     blen > maxBody - arrow_ipc_checked_get_i64_typed mt 8 →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_step_stream_msg_typed buf base mend flags
          maxRows maxNodes maxBody remAfter expNodes expBufs bufMode reqDmask seenDmask mt) = -11) ∧
    (let m := arrow_ipc_checked_fb_root_typed buf base mend
     m ≥ 0 →
     let mver := arrow_ipc_checked_fb_get_i16_typed buf base mend m 0 0
     let htype := arrow_ipc_checked_fb_get_u8_typed buf base mend m 1 0
     let htbl := arrow_ipc_checked_fb_subtable_typed buf base mend m 2
     let blen := arrow_ipc_checked_fb_get_u60_typed buf base mend m 3 0
     mver ≠ -99999 → htype ≠ -5 → htbl ≠ -5 → blen ≠ -5 →
     arrow_ipc_checked_validate_kv_vec_typed buf base mend m 4 (mend - base) ≥ 0 →
     arrow_ipc_checked_check_version_typed mver flags = 0 →
     1 ≤ htype → htype ≤ 4 → htbl ≠ 0 →
     0 ≤ blen → blen % 8 = 0 → blen ≤ remAfter →
     blen ≤ maxBody - arrow_ipc_checked_get_i64_typed mt 8 →
     htype = 1 →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_step_stream_msg_typed buf base mend flags
          maxRows maxNodes maxBody remAfter expNodes expBufs bufMode reqDmask seenDmask mt) = -7) ∧
    (let m := arrow_ipc_checked_fb_root_typed buf base mend
     m ≥ 0 →
     let mver := arrow_ipc_checked_fb_get_i16_typed buf base mend m 0 0
     let htype := arrow_ipc_checked_fb_get_u8_typed buf base mend m 1 0
     let htbl := arrow_ipc_checked_fb_subtable_typed buf base mend m 2
     let blen := arrow_ipc_checked_fb_get_u60_typed buf base mend m 3 0
     mver ≠ -99999 → htype ≠ -5 → htbl ≠ -5 → blen ≠ -5 →
     arrow_ipc_checked_validate_kv_vec_typed buf base mend m 4 (mend - base) ≥ 0 →
     arrow_ipc_checked_check_version_typed mver flags = 0 →
     1 ≤ htype → htype ≤ 4 → htbl ≠ 0 →
     (htype ≠ 1 ∨ blen ≠ 0) →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_validate_schema_msg_typed buf base mend flags maxFields mt) = -7) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hroot
    constructor
    · have hv : arrow_ipc_checked_validate_schema_msg_typed buf base mend flags maxFields mt =
          arrow_ipc_checked_meta_fail_typed mt (-5) := by
        unfold arrow_ipc_checked_validate_schema_msg_typed; dsimp only; simp only [hroot, ↓reduceDIte]
      rw [hv]; exact meta_fail_rc mt (-5) hm (by omega)
    · have hv : arrow_ipc_checked_step_stream_msg_typed buf base mend flags
          maxRows maxNodes maxBody remAfter expNodes expBufs bufMode reqDmask seenDmask mt =
          arrow_ipc_checked_meta_fail_typed mt (-5) := by
        unfold arrow_ipc_checked_step_stream_msg_typed; dsimp only; simp only [hroot, ↓reduceDIte]
      rw [hv]; exact meta_fail_rc mt (-5) hm (by omega)
  · intro m hm0 mver htype htbl blen h1 h2 h3 h4 hkv hbad
    have hv : arrow_ipc_checked_step_stream_msg_typed buf base mend flags
        maxRows maxNodes maxBody remAfter expNodes expBufs bufMode reqDmask seenDmask mt =
        arrow_ipc_checked_meta_fail_typed mt (-6) := by
      unfold arrow_ipc_checked_step_stream_msg_typed; extract_lets
      have hc0 : ¬ (m < 0) := by omega
      have hc1 : ¬ ((decide (mver = -99999) || decide (htype = -5) || decide (htbl = -5) || decide (blen = -5)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have hc2 : ¬ (arrow_ipc_checked_validate_kv_vec_typed buf base mend m 4 (mend - base) < 0) := by omega
      rw [dite_eq_right hc0, dite_eq_right hc1, dite_eq_right hc2]
      rcases hbad with hver | hht
      · rw [dite_eq_left hver]
      · split
        · rfl
        · have hc3 : (decide (htype < 1) || decide (htype > 4) || decide (htbl = 0)) = true := by
            simp only [Bool.or_eq_true, decide_eq_true_eq]
            rcases hht with ha | hb | hc
            · exact Or.inl (Or.inl ha)
            · exact Or.inl (Or.inr hb)
            · exact Or.inr hc
          rw [dite_eq_left hc3]
    rw [hv]; exact meta_fail_rc mt (-6) hm (by omega)
  · intro m hm0 mver htype htbl blen h1 h2 h3 h4 hkv hver ht1 ht4 htnz hbad
    have hv : arrow_ipc_checked_step_stream_msg_typed buf base mend flags
        maxRows maxNodes maxBody remAfter expNodes expBufs bufMode reqDmask seenDmask mt =
        arrow_ipc_checked_meta_fail_typed mt (-4) := by
      unfold arrow_ipc_checked_step_stream_msg_typed; extract_lets
      have hc0 : ¬ (m < 0) := by omega
      have hc1 : ¬ ((decide (mver = -99999) || decide (htype = -5) || decide (htbl = -5) || decide (blen = -5)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have hc2 : ¬ (arrow_ipc_checked_validate_kv_vec_typed buf base mend m 4 (mend - base) < 0) := by omega
      have hc3 : ¬ (arrow_ipc_checked_check_version_typed mver flags < 0) := by omega
      have hc4 : ¬ ((decide (htype < 1) || decide (htype > 4) || decide (htbl = 0)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have hc5 : (decide (blen < 0) || !decide (Int.fmod blen 8 = 0) || decide (blen > remAfter)) = true := by
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not,
                   Int.fmod_eq_emod, show (0 : Int) ≤ 8 by omega, true_or, ↓reduceIte, Int.add_zero]
        rcases hbad with ha | hb | hc
        · exact Or.inl (Or.inl ha)
        · exact Or.inl (Or.inr hb)
        · exact Or.inr hc
      rw [dite_eq_right hc0, dite_eq_right hc1, dite_eq_right hc2, dite_eq_right hc3,
          dite_eq_right hc4, dite_eq_left hc5]
    rw [hv]; exact meta_fail_rc mt (-4) hm (by omega)
  · intro m hm0 mver htype htbl blen h1 h2 h3 h4 hkv hver ht1 ht4 htnz hb0 hba hbr hbomb
    have hv : arrow_ipc_checked_step_stream_msg_typed buf base mend flags
        maxRows maxNodes maxBody remAfter expNodes expBufs bufMode reqDmask seenDmask mt =
        arrow_ipc_checked_meta_fail_typed mt (-11) := by
      unfold arrow_ipc_checked_step_stream_msg_typed; extract_lets
      have hc0 : ¬ (m < 0) := by omega
      have hc1 : ¬ ((decide (mver = -99999) || decide (htype = -5) || decide (htbl = -5) || decide (blen = -5)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have hc2 : ¬ (arrow_ipc_checked_validate_kv_vec_typed buf base mend m 4 (mend - base) < 0) := by omega
      have hc3 : ¬ (arrow_ipc_checked_check_version_typed mver flags < 0) := by omega
      have hc4 : ¬ ((decide (htype < 1) || decide (htype > 4) || decide (htbl = 0)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have hc5 : ¬ ((decide (blen < 0) || !decide (Int.fmod blen 8 = 0) || decide (blen > remAfter)) = true) := by
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not,
                   Int.fmod_eq_emod, show (0 : Int) ≤ 8 by omega, true_or, ↓reduceIte, Int.add_zero]; omega
      rw [dite_eq_right hc0, dite_eq_right hc1, dite_eq_right hc2, dite_eq_right hc3,
          dite_eq_right hc4, dite_eq_right hc5, dite_eq_left hbomb]
    rw [hv]; exact meta_fail_rc mt (-11) hm (by omega)
  · intro m hm0 mver htype htbl blen h1 h2 h3 h4 hkv hver ht1 ht4 htnz hb0 hba hbr hok hdup
    have hv : arrow_ipc_checked_step_stream_msg_typed buf base mend flags
        maxRows maxNodes maxBody remAfter expNodes expBufs bufMode reqDmask seenDmask mt =
        arrow_ipc_checked_meta_fail_typed mt (-7) := by
      unfold arrow_ipc_checked_step_stream_msg_typed; extract_lets
      have hc0 : ¬ (m < 0) := by omega
      have hc1 : ¬ ((decide (mver = -99999) || decide (htype = -5) || decide (htbl = -5) || decide (blen = -5)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have hc2 : ¬ (arrow_ipc_checked_validate_kv_vec_typed buf base mend m 4 (mend - base) < 0) := by omega
      have hc3 : ¬ (arrow_ipc_checked_check_version_typed mver flags < 0) := by omega
      have hc4 : ¬ ((decide (htype < 1) || decide (htype > 4) || decide (htbl = 0)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have hc5 : ¬ ((decide (blen < 0) || !decide (Int.fmod blen 8 = 0) || decide (blen > remAfter)) = true) := by
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not,
                   Int.fmod_eq_emod, show (0 : Int) ≤ 8 by omega, true_or, ↓reduceIte, Int.add_zero]; omega
      have hc6 : ¬ (blen > maxBody - arrow_ipc_checked_get_i64_typed mt 8) := by omega
      rw [dite_eq_right hc0, dite_eq_right hc1, dite_eq_right hc2, dite_eq_right hc3,
          dite_eq_right hc4, dite_eq_right hc5, dite_eq_right hc6, dite_eq_left hdup]
    rw [hv]; exact meta_fail_rc mt (-7) hm (by omega)
  · intro m hm0 mver htype htbl blen h1 h2 h3 h4 hkv hver ht1 ht4 htnz hbad
    have hv : arrow_ipc_checked_validate_schema_msg_typed buf base mend flags maxFields mt =
        arrow_ipc_checked_meta_fail_typed mt (-7) := by
      unfold arrow_ipc_checked_validate_schema_msg_typed; extract_lets
      have hc0 : ¬ (m < 0) := by omega
      have hc1 : ¬ ((decide (mver = -99999) || decide (htype = -5) || decide (htbl = -5) || decide (blen = -5)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have hc2 : ¬ (arrow_ipc_checked_validate_kv_vec_typed buf base mend m 4 (mend - base) < 0) := by omega
      have hc3 : ¬ (arrow_ipc_checked_check_version_typed mver flags < 0) := by omega
      have hc4 : ¬ ((decide (htype < 1) || decide (htype > 4) || decide (htbl = 0)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have hc5 : ((!decide (htype = 1)) || (!decide (blen = 0))) = true := by
        simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]; exact hbad
      rw [dite_eq_right hc0, dite_eq_right hc1, dite_eq_right hc2, dite_eq_right hc3,
          dite_eq_right hc4, dite_eq_left hc5]
    rw [hv]; exact meta_fail_rc mt (-7) hm (by omega)

/-- Theorem 19: `scan-stream-loop` budget & EOS guards and top-level `arrow-validate-into`
    File-vs-Stream dispatch wiring (including immediate EOS without Schema -> `-7`). -/
theorem arrow_scan_stream_loop_and_dispatch_universal
    (buf mt : List Int) (pos cur end_v flags maxMsgs maxFields maxRows maxNodes maxMeta maxBody
      expNodes expBufs bufMode reqDmask seenDmask rem : Int)
    (hm : 10 ≤ aI64VecLenTyped mt) (hrem : rem ≥ 0) :
    (cur < end_v → rem = 0 →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_scan_stream_loop_typed buf pos cur end_v flags
          maxMsgs maxRows maxNodes maxMeta maxBody expNodes expBufs bufMode reqDmask seenDmask mt rem hrem) = -10) ∧
    (arrow_ipc_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true →
      arrow_ipc_checked_arrow_flags_valid_p_typed flags = true →
      0 < maxMsgs → 0 < maxFields → 0 ≤ maxRows → 0 < maxNodes → 0 < maxMeta → 0 ≤ maxBody →
      end_v - pos ≥ 6 → arrow_ipc_checked_match_arrow1_p_typed buf pos = true →
      arrow_ipc_checked_arrow_validate_into_typed buf pos end_v flags
        maxMsgs maxFields maxRows maxNodes maxMeta maxBody mt =
        arrow_ipc_checked_validate_file_typed buf pos end_v flags
          maxMsgs maxFields maxRows maxNodes maxMeta maxBody mt) ∧
    (arrow_ipc_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true →
      arrow_ipc_checked_arrow_flags_valid_p_typed flags = true →
      0 < maxMsgs → 0 < maxFields → 0 ≤ maxRows → 0 < maxNodes → 0 < maxMeta → 0 ≤ maxBody →
      end_v - pos ≥ 4 →
      (end_v - pos < 6 ∨ arrow_ipc_checked_match_arrow1_p_typed buf pos = false) →
      arrow_ipc_checked_flag_set_p_typed flags 1 = false →
      arrow_ipc_checked_parse_stream_prefix_typed buf pos end_v flags maxMeta < 0 →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_arrow_validate_into_typed buf pos end_v flags
          maxMsgs maxFields maxRows maxNodes maxMeta maxBody mt) =
        arrow_ipc_checked_parse_stream_prefix_typed buf pos end_v flags maxMeta) ∧
    (arrow_ipc_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true →
      arrow_ipc_checked_arrow_flags_valid_p_typed flags = true →
      0 < maxMsgs → 0 < maxFields → 0 ≤ maxRows → 0 < maxNodes → 0 < maxMeta → 0 ≤ maxBody →
      end_v - pos ≥ 4 →
      (end_v - pos < 6 ∨ arrow_ipc_checked_match_arrow1_p_typed buf pos = false) →
      arrow_ipc_checked_flag_set_p_typed flags 1 = false →
      (arrow_ipc_checked_parse_stream_prefix_typed buf pos end_v flags maxMeta = 0 ∨
       arrow_ipc_checked_parse_stream_prefix_typed buf pos end_v flags maxMeta = 1) →
      arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_arrow_validate_into_typed buf pos end_v flags
          maxMsgs maxFields maxRows maxNodes maxMeta maxBody mt) = -7) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hlt hr0
    rw [arrow_ipc_checked_scan_stream_loop_typed]
    simp only [show ¬ (cur ≥ end_v) by omega, show rem ≤ 0 by omega, ↓reduceDIte]
    exact meta_fail_rc mt (-10) hm (by omega)
  · intro hcb hfl h1 h2 h3 h4 h5 h6 hlen hmag
    unfold arrow_ipc_checked_arrow_validate_into_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfl,
               Bool.not_true, Bool.false_eq_true,
               show ¬ (maxMsgs ≤ 0) by omega, show ¬ (maxFields ≤ 0) by omega,
               show ¬ (maxRows < 0) by omega, show ¬ (maxNodes ≤ 0) by omega,
               show ¬ (maxMeta ≤ 0) by omega, show ¬ (maxBody < 0) by omega,
               decide_false, show ¬ (end_v - pos < 4) by omega, hlen, hmag, ↓reduceDIte]
  · intro hcb hfl h1 h2 h3 h4 h5 h6 hlen hnomag hnoreq hpr
    have hv : arrow_ipc_checked_arrow_validate_into_typed buf pos end_v flags
        maxMsgs maxFields maxRows maxNodes maxMeta maxBody mt =
        arrow_ipc_checked_meta_fail_typed mt (arrow_ipc_checked_parse_stream_prefix_typed buf pos end_v flags maxMeta) := by
      unfold arrow_ipc_checked_arrow_validate_into_typed
      have hfile : (if _h : end_v - pos ≥ 6 then arrow_ipc_checked_match_arrow1_p_typed buf pos else false) = false := by
        rcases hnomag with h | h
        · simp only [show ¬ (end_v - pos ≥ 6) by omega, ↓reduceDIte]
        · split
          · exact h
          · rfl
      simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfl,
                 Bool.not_true, Bool.false_eq_true,
                 show ¬ (maxMsgs ≤ 0) by omega, show ¬ (maxFields ≤ 0) by omega,
                 show ¬ (maxRows < 0) by omega, show ¬ (maxNodes ≤ 0) by omega,
                 show ¬ (maxMeta ≤ 0) by omega, show ¬ (maxBody < 0) by omega,
                 decide_false, show ¬ (end_v - pos < 4) by omega, hfile, hnoreq, ↓reduceDIte]
      rw [dite_eq_left hpr]
    rw [hv]; exact meta_fail_rc mt _ hm hpr
  · intro hcb hfl h1 h2 h3 h4 h5 h6 hlen hnomag hnoreq heos
    have hv : arrow_ipc_checked_arrow_validate_into_typed buf pos end_v flags
        maxMsgs maxFields maxRows maxNodes maxMeta maxBody mt =
        arrow_ipc_checked_meta_fail_typed mt (-7) := by
      unfold arrow_ipc_checked_arrow_validate_into_typed
      have hfile : (if _h : end_v - pos ≥ 6 then arrow_ipc_checked_match_arrow1_p_typed buf pos else false) = false := by
        rcases hnomag with h | h
        · simp only [show ¬ (end_v - pos ≥ 6) by omega, ↓reduceDIte]
        · split
          · exact h
          · rfl
      simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hcb, hfl,
                 Bool.not_true, Bool.false_eq_true,
                 show ¬ (maxMsgs ≤ 0) by omega, show ¬ (maxFields ≤ 0) by omega,
                 show ¬ (maxRows < 0) by omega, show ¬ (maxNodes ≤ 0) by omega,
                 show ¬ (maxMeta ≤ 0) by omega, show ¬ (maxBody < 0) by omega,
                 decide_false, show ¬ (end_v - pos < 4) by omega, hfile, hnoreq, ↓reduceDIte]
      rcases heos with h0 | h1'
      · rw [dite_eq_right (by rw [h0]; omega), dite_eq_left (by rw [h0]; decide)]
      · rw [dite_eq_right (by rw [h1']; omega), dite_eq_left (by rw [h1']; decide)]
    rw [hv]; exact meta_fail_rc mt (-7) hm (by omega)
/-- Theorem 20: Canonical encoder size (`arrow-encode-min-stream-size`), preflight check
    (`arrow-encode-min-stream-check`), and allocating wrapper (`arrow-encode-min-stream`). -/
theorem arrow_encode_size_and_preflight_universal
    (src : List Int) (srcLen payOff payLen dstLen wp : Int) :
    ((payLen < 0 ∨ payLen > 67108864) →
      arrow_ipc_checked_arrow_encode_min_stream_size_typed payLen = -12) ∧
    (0 ≤ payLen → payLen ≤ 67108864 →
      arrow_ipc_checked_arrow_encode_min_stream_size_typed payLen =
        288 + arrow_ipc_checked_pad8_typed payLen ∧
      288 ≤ arrow_ipc_checked_arrow_encode_min_stream_size_typed payLen ∧
      arrow_ipc_checked_arrow_encode_min_stream_size_typed payLen % 8 = 0) ∧
    (arrow_ipc_checked_arrow_encode_min_stream_check_typed srcLen payOff payLen dstLen wp = 0 ↔
      0 ≤ payLen ∧ payLen ≤ 67108864 ∧
      0 ≤ srcLen ∧ 0 ≤ payOff ∧ payOff ≤ srcLen ∧ payLen ≤ srcLen - payOff ∧
      0 ≤ dstLen ∧ 0 ≤ wp ∧ wp ≤ dstLen ∧
      288 + arrow_ipc_checked_pad8_typed payLen ≤ dstLen - wp) ∧
    ((payLen < 0 ∨ payLen > 67108864) →
      arrow_ipc_checked_arrow_encode_min_stream_typed src payOff payLen = []) ∧
    (let sz := arrow_ipc_checked_arrow_encode_min_stream_size_typed payLen
     0 ≤ sz → sz ≤ 67109152 → 0 ≤ payOff → payOff ≤ aU8VecLenTyped src → payLen ≤ aU8VecLenTyped src - payOff →
     arrow_ipc_checked_arrow_encode_min_stream_typed src payOff payLen =
       arrow_ipc_checked_arrow_encode_min_stream_into_typed src payOff payLen (aU8VecMakeTyped sz 0) 0) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro hbad
    unfold arrow_ipc_checked_arrow_encode_min_stream_size_typed
    have hc : (decide (payLen < 0) || decide (payLen > 67108864)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
    simp only [hc, ↓reduceDIte]
  · intro h0 h1
    unfold arrow_ipc_checked_arrow_encode_min_stream_size_typed
    have hc : ¬ ((decide (payLen < 0) || decide (payLen > 67108864)) = true) := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    have hpad := (arrow_bounds_flags_and_err_msg_universal payLen 0 0 0 0 0 0).2.2.2.2.1 h0
    refine ⟨trivial, by omega, by omega⟩
  · unfold arrow_ipc_checked_arrow_encode_min_stream_check_typed; dsimp only
    unfold arrow_ipc_checked_arrow_encode_min_stream_size_typed
    constructor
    · intro hok
      split at hok
      · simp only [show (-12 : Int) < 0 by omega, decide_true, Bool.true_or, ↓reduceDIte] at hok; omega
      · rename_i hsz
        simp only [Bool.or_eq_true, decide_eq_true_eq] at hsz
        split at hok
        · omega
        · rename_i hneg
          simp only [Bool.or_eq_true, decide_eq_true_eq] at hneg
          omega
    · rintro ⟨hp0, hp1, hs0, hpo0, hpo1, hplen, hd0, hw0, hw1, hfit⟩
      have hsz : ¬ ((decide (payLen < 0) || decide (payLen > 67108864)) = true) := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [hsz, Bool.false_eq_true, ↓reduceDIte]
      have hpad := (arrow_bounds_flags_and_err_msg_universal payLen 0 0 0 0 0 0).2.2.2.2.1 hp0
      split
      · rename_i h; simp only [Bool.or_eq_true, decide_eq_true_eq] at h; omega
      · rfl
  · intro hbad
    unfold arrow_ipc_checked_arrow_encode_min_stream_typed; dsimp only
    have hsz : arrow_ipc_checked_arrow_encode_min_stream_size_typed payLen = -12 := by
      unfold arrow_ipc_checked_arrow_encode_min_stream_size_typed
      have hc : (decide (payLen < 0) || decide (payLen > 67108864)) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
      simp only [hc, ↓reduceDIte]
    rw [hsz]
    simp only [show (-12 : Int) < 0 by omega, decide_true, Bool.true_or, ↓reduceDIte]
    rfl

  · intro sz hs hc ho hn hl
    unfold arrow_ipc_checked_arrow_encode_min_stream_typed; dsimp only
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]

/-- Theorem 21: Encoder preflight failure (`-12`) leaves `dst` byte-for-byte untouched! -/
theorem arrow_encode_min_stream_into_fail_untouched_universal
    (src dst : List Int) (payOff payLen wp : Int)
    (hfail : payLen < 0 ∨
      arrow_ipc_checked_arrow_encode_min_stream_check_typed
        (aU8VecLenTyped src) payOff payLen (aU8VecLenTyped dst) wp < 0) :
    arrow_ipc_checked_arrow_encode_min_stream_into_typed src payOff payLen dst wp = dst := by
  unfold arrow_ipc_checked_arrow_encode_min_stream_into_typed
  have hc : (if _h : payLen < 0 then true
      else decide (arrow_ipc_checked_arrow_encode_min_stream_check_typed
        (aU8VecLenTyped src) payOff payLen (aU8VecLenTyped dst) wp < 0)) = true := by
    rcases hfail with h | h
    · simp only [h, ↓reduceDIte]
    · split
      · rfl
      · simp only [decide_eq_true_eq]; exact h
  simp only [hc, ↓reduceDIte]

/-- Theorem 22: Universal encoder canary preservation & V5 IPC framing identity at
    **arbitrary `pay_off` and arbitrary `wp`**: preserves `len(dst)`, leaves ALL prefix bytes
    `j < wp` and ALL suffix bytes `wp + need <= j` untouched (e.g. `0xAA` canaries), and writes
    the exact V5 EOS marker (`0xFFFFFFFF`, `0`) at `wp + 280 + pad8 pay_len`. -/
theorem arrow_encode_min_stream_into_canary_and_framing_universal
    (src dst : List Int) (payOff payLen wp : Int)
    (hok : arrow_ipc_checked_arrow_encode_min_stream_check_typed
      (aU8VecLenTyped src) payOff payLen (aU8VecLenTyped dst) wp = 0) :
    let out := arrow_ipc_checked_arrow_encode_min_stream_into_typed src payOff payLen dst wp
    let padded := arrow_ipc_checked_pad8_typed payLen
    let need := 288 + padded
    aU8VecLenTyped out = aU8VecLenTyped dst ∧
    (∀ j : Int, 0 ≤ j → (j < wp ∨ wp + need ≤ j) → aU8VecRefTyped out j = aU8VecRefTyped dst j) ∧
    arrow_ipc_checked_get_le32_typed out (wp + 280 + padded) = 4294967295 ∧
    arrow_ipc_checked_get_le32_typed out (wp + 280 + padded + 4) = 0 := by
  have hb := (arrow_encode_size_and_preflight_universal src (aU8VecLenTyped src)
    payOff payLen (aU8VecLenTyped dst) wp).2.2.1.mp hok
  rcases hb with ⟨hp0, hp1, hs0, hpo0, hpo1, hplen, hd0, hw0, hw1, hfit⟩
  have hpad := (arrow_bounds_flags_and_err_msg_universal payLen 0 0 0 0 0 0).2.2.2.2.1 hp0
  have hguard : (if _h : payLen < 0 then true
      else decide (arrow_ipc_checked_arrow_encode_min_stream_check_typed
        (aU8VecLenTyped src) payOff payLen (aU8VecLenTyped dst) wp < 0)) = false := by
    rw [hok]; simp only [show ¬ (payLen < 0) by omega, ↓reduceDIte, show ¬ ((0 : Int) < 0) by omega, decide_false]
  dsimp only
  unfold arrow_ipc_checked_arrow_encode_min_stream_into_typed
  simp only [hguard, Bool.false_eq_true, ↓reduceDIte]
  let padded := arrow_ipc_checked_pad8_typed payLen
  let padRem := padded - payLen
  let d1 := arrow_ipc_checked_write_min_schema_typed dst wp
  let d2 := arrow_ipc_checked_write_min_batch_hdr_typed d1 (wp + 128) payLen padded
  let d3 := arrow_ipc_checked_copy_range_loop_typed src payOff d2 (wp + 280) 0 payLen payLen (by omega)
  let d4 := if _h : padRem ≤ 0 then d3
            else arrow_ipc_checked_zero_range_loop_typed d3 (wp + 280 + payLen) 0 padRem padRem (by omega)
  have hd1_len : aU8VecLenTyped d1 = aU8VecLenTyped dst := write_min_schema_len dst wp
  have hd2_len : aU8VecLenTyped d2 = aU8VecLenTyped dst := by rw [write_min_batch_hdr_len, hd1_len]
  have hd3_len : aU8VecLenTyped d3 = aU8VecLenTyped dst := by rw [copy_range_loop_len, hd2_len]
  have hd4_len : aU8VecLenTyped d4 = aU8VecLenTyped dst := by
    dsimp only [d4]; split
    · exact hd3_len
    · rw [zero_range_loop_len, hd3_len]
  refine ⟨by rw [put_le32_len, put_le32_len, hd4_len], ?_, ?_, ?_⟩
  · intro j hj hout
    rw [put_le32_ref_outside _ (wp + 280 + padded + 4) 0 j hj (by omega),
        put_le32_ref_outside _ (wp + 280 + padded) 4294967295 j hj (by omega)]
    have hd4_eq : aU8VecRefTyped d4 j = aU8VecRefTyped d3 j := by
      dsimp only [d4]; split
      · rfl
      · rw [zero_range_loop_ref d3 (wp + 280 + payLen) 0 padRem padRem j (by omega)
              (by omega) (by omega) (by rw [hd3_len]; omega) hj]
        simp only [show ¬ (wp + 280 + payLen + 0 ≤ j ∧ j < wp + 280 + payLen + padRem ∧
                   j < wp + 280 + payLen + 0 + padRem) by omega, ↓reduceIte]
    rw [hd4_eq, copy_range_loop_outside src payOff d2 (wp + 280) 0 payLen payLen j (by omega) hj (by omega),
        write_min_batch_hdr_outside d1 (wp + 128) payLen padded j (by omega) (by rw [hd1_len]; omega) hj (by omega)]
    dsimp only [d1]
    unfold arrow_ipc_checked_write_min_schema_typed; dsimp only
    repeat (first
      | rw [put_le32_ref_outside _ _ _ _ hj (by omega)]
      | rw [put_le16_ref_outside _ _ _ _ hj (by omega)]
      | rw [put_u8_ref_ne _ _ _ _ hj (by omega)])
    rw [zero_range_loop_ref dst wp 0 128 128 j (by omega) hw0 (by omega) (by omega) hj]
    simp only [show ¬ (wp + 0 ≤ j ∧ j < wp + 128 ∧ j < wp + 0 + 128) by omega, ↓reduceIte]
  · have h1 : ∀ k : Int, 0 ≤ k → k < 4 →
        arrow_ipc_checked_get_u8_typed
          (arrow_ipc_checked_put_le32_typed
            (arrow_ipc_checked_put_le32_typed d4 (wp + 280 + padded) 4294967295)
            (wp + 280 + padded + 4) 0) (wp + 280 + padded + k) =
        arrow_ipc_checked_get_u8_typed
          (arrow_ipc_checked_put_le32_typed d4 (wp + 280 + padded) 4294967295)
          (wp + 280 + padded + k) := by
      intro k hk0 hk4
      rw [get_u8_in_bounds _ _ (by omega) (by rw [put_le32_len, put_le32_len, hd4_len]; omega),
          get_u8_in_bounds _ _ (by omega) (by rw [put_le32_len, hd4_len]; omega)]
      exact put_le32_ref_outside _ (wp + 280 + padded + 4) 0 _ (by omega) (by omega)
    unfold arrow_ipc_checked_get_le32_typed
    have h0 := h1 0 (by omega) (by omega)
    have h0' : wp + 280 + padded + 0 = wp + 280 + padded := by omega
    rw [h0'] at h0
    rw [h0, h1 1 (by omega) (by omega), h1 2 (by omega) (by omega), h1 3 (by omega) (by omega)]
    exact put_le32_get_le32 d4 (wp + 280 + padded) 4294967295 (by omega)
      (by rw [hd4_len]; omega) (by omega) (by omega)
  · exact put_le32_get_le32 _ (wp + 280 + padded + 4) 0 (by omega)
      (by rw [put_le32_len, hd4_len]; omega) (by omega) (by omega)

/-- Theorem 23: Universal exact byte-for-byte payload identity and zero-padding theorem for
    `arrow-encode-min-stream-into` at **arbitrary `pay_off` and arbitrary `wp`**:
    every payload byte `0 <= k < pay_len` at `out[wp + 280 + k]` equals `src[pay_off + k]`,
    and every alignment padding byte `0 <= p < pad8 pay_len - pay_len` equals `0`! -/
theorem arrow_encode_min_stream_into_payload_identity_universal
    (src dst : List Int) (payOff payLen wp : Int)
    (hok : arrow_ipc_checked_arrow_encode_min_stream_check_typed
      (aU8VecLenTyped src) payOff payLen (aU8VecLenTyped dst) wp = 0)
    (hbytes : ∀ k : Int, 0 ≤ k → k < payLen →
      0 ≤ aU8VecRefTyped src (payOff + k) ∧ aU8VecRefTyped src (payOff + k) ≤ 255) :
    let out := arrow_ipc_checked_arrow_encode_min_stream_into_typed src payOff payLen dst wp
    (∀ k : Int, 0 ≤ k → k < payLen →
      aU8VecRefTyped out (wp + 280 + k) = aU8VecRefTyped src (payOff + k)) ∧
    (∀ p : Int, 0 ≤ p → p < arrow_ipc_checked_pad8_typed payLen - payLen →
      aU8VecRefTyped out (wp + 280 + payLen + p) = 0) := by
  have hb := (arrow_encode_size_and_preflight_universal src (aU8VecLenTyped src)
    payOff payLen (aU8VecLenTyped dst) wp).2.2.1.mp hok
  rcases hb with ⟨hp0, hp1, hs0, hpo0, hpo1, hplen, hd0, hw0, hw1, hfit⟩
  have hpad := (arrow_bounds_flags_and_err_msg_universal payLen 0 0 0 0 0 0).2.2.2.2.1 hp0
  have hguard : (if _h : payLen < 0 then true
      else decide (arrow_ipc_checked_arrow_encode_min_stream_check_typed
        (aU8VecLenTyped src) payOff payLen (aU8VecLenTyped dst) wp < 0)) = false := by
    rw [hok]; simp only [show ¬ (payLen < 0) by omega, ↓reduceDIte, show ¬ ((0 : Int) < 0) by omega, decide_false]
  dsimp only
  unfold arrow_ipc_checked_arrow_encode_min_stream_into_typed
  simp only [hguard, Bool.false_eq_true, ↓reduceDIte]
  let padded := arrow_ipc_checked_pad8_typed payLen
  let padRem := padded - payLen
  let d1 := arrow_ipc_checked_write_min_schema_typed dst wp
  let d2 := arrow_ipc_checked_write_min_batch_hdr_typed d1 (wp + 128) payLen padded
  let d3 := arrow_ipc_checked_copy_range_loop_typed src payOff d2 (wp + 280) 0 payLen payLen (by omega)
  let d4 := if _h : padRem ≤ 0 then d3
            else arrow_ipc_checked_zero_range_loop_typed d3 (wp + 280 + payLen) 0 padRem padRem (by omega)
  have hd1_len : aU8VecLenTyped d1 = aU8VecLenTyped dst := write_min_schema_len dst wp
  have hd2_len : aU8VecLenTyped d2 = aU8VecLenTyped dst := by rw [write_min_batch_hdr_len, hd1_len]
  have hd3_len : aU8VecLenTyped d3 = aU8VecLenTyped dst := by rw [copy_range_loop_len, hd2_len]
  constructor
  · intro k hk0 hk1
    rw [put_le32_ref_outside _ (wp + 280 + padded + 4) 0 _ (by omega) (by omega),
        put_le32_ref_outside _ (wp + 280 + padded) 4294967295 _ (by omega) (by omega)]
    have hd4_eq : aU8VecRefTyped d4 (wp + 280 + k) = aU8VecRefTyped d3 (wp + 280 + k) := by
      dsimp only [d4]; split
      · rfl
      · rw [zero_range_loop_ref d3 (wp + 280 + payLen) 0 padRem padRem (wp + 280 + k) (by omega)
              (by omega) (by omega) (by rw [hd3_len]; omega) (by omega)]
        simp only [show ¬ (wp + 280 + payLen + 0 ≤ wp + 280 + k ∧
                   wp + 280 + k < wp + 280 + payLen + padRem ∧
                   wp + 280 + k < wp + 280 + payLen + 0 + padRem) by omega, ↓reduceIte]
    rw [hd4_eq]
    exact copy_range_loop_inside src payOff d2 (wp + 280) 0 payLen payLen k (by omega)
      (by omega) (by omega) (by rw [hd2_len]; omega) ⟨hpo0, by omega⟩ hbytes hk0 hk1 (by omega)
  · intro p hp0' hp1'
    rw [put_le32_ref_outside _ (wp + 280 + padded + 4) 0 _ (by omega) (by omega),
        put_le32_ref_outside _ (wp + 280 + padded) 4294967295 _ (by omega) (by omega)]
    split
    · omega
    · rw [zero_range_loop_ref d3 (wp + 280 + payLen) 0 padRem padRem (wp + 280 + payLen + p)
            (by omega) (by omega) (by omega) (by rw [hd3_len]; omega) (by omega)]
      split
      · rfl
      · omega

/-! ## Section 3: Concrete End-to-End `witness_*` Theorems (`Classical.choose` Buffers) -/

private theorem sparseBuf_exists (n : Nat) (f : Nat → Int) :
    ∃ xs : List Int, xs.length = n ∧ ∀ k : Nat, k < n → xs[k]? = some (f k) :=
  ⟨List.ofFn (fun i : Fin n => f i.val), by simp, fun k hk => by simp [hk]⟩

private noncomputable def sparseBuf (n : Nat) (f : Nat → Int) : List Int :=
  Classical.choose (sparseBuf_exists n f)

private theorem sparseBuf_len (n : Nat) (f : Nat → Int) :
    aU8VecLenTyped (sparseBuf n f) = (n : Int) := by
  unfold aU8VecLenTyped sparseBuf
  rw [(Classical.choose_spec (sparseBuf_exists n f)).1]; rfl

private theorem sparseBuf_ref (n : Nat) (f : Nat → Int) (j : Int)
    (hj0 : 0 ≤ j) (hj1 : j < (n : Int)) (hf0 : 0 ≤ f j.toNat) (hf1 : f j.toNat ≤ 255) :
    aU8VecRefTyped (sparseBuf n f) j = f j.toNat := by
  unfold sparseBuf aU8VecRefTyped
  have hspec := Classical.choose_spec (sparseBuf_exists n f)
  simp only [show ¬ (j < 0) by omega, ↓reduceIte,
             hspec.2 j.toNat (by omega), Option.getD_some, u8Wrap_of_range _ hf0 hf1]

private theorem sparseBuf_get (n : Nat) (f : Nat → Int) (j : Int)
    (hj0 : 0 ≤ j) (hj1 : j < (n : Int)) (hf0 : 0 ≤ f j.toNat) (hf1 : f j.toNat ≤ 255) :
    arrow_ipc_checked_get_u8_typed (sparseBuf n f) j = f j.toNat := by
  rw [get_u8_in_bounds _ j hj0 (by rw [sparseBuf_len]; exact hj1)]
  exact sparseBuf_ref n f j hj0 hj1 hf0 hf1

/-- Exact byte table for canonical 296-byte V5 Arrow IPC Stream (`pay_len = 4`, payload `[11,22,33,44]`). -/
private def v5StreamByte (k : Nat) : Int :=
  match k with
  | 0 | 1 | 2 | 3 => 255 | 4 => 120
  | 8 => 16 | 12 => 12 | 14 => 24 | 16 => 4 | 18 => 6 | 20 => 8 | 22 => 16
  | 24 => 12 | 28 => 4 | 30 => 1 | 32 => 24
  | 48 => 8 | 50 => 12 | 52 => 4 | 54 => 8 | 56 => 8 | 64 => 4 | 68 => 1 | 72 => 16
  | 76 => 12 | 78 => 16 | 80 => 4 | 84 => 8 | 86 => 12 | 88 => 12 | 92 => 12 | 96 => 2 | 100 => 20
  | 104 => 1 | 108 => 98 | 112 => 8 | 114 => 8 | 116 => 4 | 120 => 8 | 124 => 8
  | 128 | 129 | 130 | 131 => 255 | 132 => 144
  | 136 => 16 | 140 => 12 | 142 => 24 | 144 => 4 | 146 => 6 | 148 => 8 | 150 => 16
  | 152 => 12 | 156 => 4 | 158 => 3 | 160 => 32 | 168 => 8
  | 176 => 10 | 178 => 24 | 180 => 8 | 182 => 16 | 184 => 20 | 192 => 16 | 200 => 4 | 208 => 12 | 212 => 32
  | 220 => 1 | 224 => 4 | 244 => 2 | 272 => 4
  | 280 => 11 | 281 => 22 | 282 => 33 | 283 => 44
  | 288 | 289 | 290 | 291 => 255
  | _ => 0

/-- Exact byte table for valid 466-byte V5 Arrow IPC File:
    `ARROW1\0\0` (8B) + embedded 296B V5 Stream (`Schema` + `RecordBatch` + EOS) +
    8B-aligned 152B `Footer` (matching Schema & Block `[136, 152, 8]`) + `152` (4B) + `ARROW1` (6B). -/
private def v5FileByte (k : Nat) : Int :=
  match k with
  | 0 => 65 | 1 => 82 | 2 => 82 | 3 => 79 | 4 => 87 | 5 => 49 | 6 => 0 | 7 => 0
  | 456 => 152
  | 460 => 65 | 461 => 82 | 462 => 82 | 463 => 79 | 464 => 87 | 465 => 49
  | _ =>
    if 8 ≤ k ∧ k < 304 then v5StreamByte (k - 8)
    else if 304 ≤ k ∧ k < 456 then
      let r := k - 304
      match r with
      | 0 => 16 | 4 => 12 | 6 => 16 | 8 => 4 | 10 => 8 | 14 => 12
      | 16 => 12 | 20 => 4 | 24 => 24 | 28 => 96
      | 124 => 1 | 128 => 136 | 136 => 152 | 144 => 8
      | _ => if 40 ≤ r ∧ r < 120 then v5StreamByte (r + 8) else 0
    else 0

/-- Exact byte table for 328-byte V5 Stream whose RecordBatch has BodyCompression `codec = 9`
    (unknown codec), exercising `-9` end-to-end through public `arrow-validate`. -/
private def badCompStreamByte (k : Nat) : Int :=
  match k with
  | 132 => 176
  | 176 => 12 | 178 => 28 | 186 => 24
  | 216 => 80
  | 280 => 8 | 282 => 8 | 284 => 4 | 286 => 5
  | 296 => 16 | 300 => 9
  | 312 => 11 | 313 => 22 | 314 => 33 | 315 => 44
  | 320 | 321 | 322 | 323 => 255
  | _ => if k < 280 then v5StreamByte k else 0

private noncomputable def witnessV5StreamBuf : List Int := sparseBuf 296 v5StreamByte
private noncomputable def witnessV5FileBuf : List Int := sparseBuf 466 v5FileByte
private noncomputable def witnessBadCompBuf : List Int := sparseBuf 328 badCompStreamByte
private noncomputable def witnessCanarySrcBuf : List Int :=
  sparseBuf 10 (fun k => match k with | 3 => 11 | 4 => 22 | 5 => 33 | 6 => 44 | _ => 99)
private noncomputable def witnessCanaryDstBuf : List Int := sparseBuf 306 (fun _ => 170)

private theorem v5StreamByte_range (k : Nat) : 0 ≤ v5StreamByte k ∧ v5StreamByte k ≤ 255 := by
  unfold v5StreamByte; split <;> omega

private theorem v5FileByte_range (k : Nat) : 0 ≤ v5FileByte k ∧ v5FileByte k ≤ 255 := by
  unfold v5FileByte; split
  all_goals try omega
  · split
    · exact v5StreamByte_range _
    · split
      · dsimp only; split
        all_goals try omega
        · split
          · exact v5StreamByte_range _
          · omega
      · omega

private theorem badCompStreamByte_range (k : Nat) :
    0 ≤ badCompStreamByte k ∧ badCompStreamByte k ≤ 255 := by
  unfold badCompStreamByte; split
  all_goals try omega
  · split
    · exact v5StreamByte_range _
    · omega

private theorem aligned_to_eval (x a : Int) (ha : 0 < a) (hmod : x % a = 0) :
    arrow_ipc_checked_aligned_to_p_typed x a = true := by
  unfold arrow_ipc_checked_aligned_to_p_typed
  by_cases h2 : a = 2
  · subst h2; simp only [↓reduceDIte, decide_eq_true_eq, Int.fmod_eq_emod,
      show (0 : Int) ≤ 2 by omega, true_or, ↓reduceIte, Int.add_zero]; exact hmod
  · rw [dite_eq_right h2]
    by_cases h4 : a = 4
    · subst h4; simp only [↓reduceDIte, decide_eq_true_eq, Int.fmod_eq_emod,
        show (0 : Int) ≤ 4 by omega, true_or, ↓reduceIte, Int.add_zero]; exact hmod
    · rw [dite_eq_right h4]
      by_cases h8 : a = 8
      · subst h8; simp only [↓reduceDIte, decide_eq_true_eq, Int.fmod_eq_emod,
          show (0 : Int) ≤ 8 by omega, true_or, ↓reduceIte, Int.add_zero]; exact hmod
      · rw [dite_eq_right h8]

private theorem fb_verify_table_eval (buf : List Int) (base mend toff soff vtlen tlen : Int)
    (h1 : base + 4 ≤ toff) (h2 : toff ≤ mend - 4) (h3 : (toff - base) % 4 = 0)
    (hsoff : arrow_ipc_checked_get_le_i32_typed buf toff = soff)
    (hvt1 : base + 4 ≤ toff - soff) (hvt2 : toff - soff ≤ mend - 4) (hvt3 : (toff - soff - base) % 2 = 0)
    (hvtlen : arrow_ipc_checked_get_le16_typed buf (toff - soff) = vtlen)
    (htlen : arrow_ipc_checked_get_le16_typed buf (toff - soff + 2) = tlen)
    (hvl1 : 4 ≤ vtlen) (hvl2 : vtlen % 2 = 0) (hvl3 : vtlen ≤ mend - (toff - soff))
    (htl1 : 4 ≤ tlen) (htl2 : tlen ≤ mend - toff)
    (hnoov : ¬ (toff - soff < toff + tlen ∧ toff < toff - soff + vtlen)) :
    arrow_ipc_checked_fb_verify_table_typed buf base mend toff = toff := by
  unfold arrow_ipc_checked_fb_verify_table_typed; extract_lets
  have hc1 : ¬ ((decide (toff < base + 4) || decide (toff > mend - 4) ||
                 !decide (Int.fmod (toff - base) 4 = 0)) = true) := by
    simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not,
               Int.fmod_eq_emod, show (0 : Int) ≤ 4 by omega, true_or, ↓reduceIte, Int.add_zero]; omega
  rw [dite_eq_right hc1]
  have hc2 : ¬ ((decide (toff - arrow_ipc_checked_get_le_i32_typed buf toff < base + 4) ||
                 decide (toff - arrow_ipc_checked_get_le_i32_typed buf toff > mend - 4) ||
                 !decide (Int.fmod (toff - arrow_ipc_checked_get_le_i32_typed buf toff - base) 2 = 0)) = true) := by
    rw [hsoff]
    simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not,
               Int.fmod_eq_emod, show (0 : Int) ≤ 2 by omega, true_or, ↓reduceIte, Int.add_zero]; omega
  rw [dite_eq_right hc2]
  have hc3 : ¬ ((decide (arrow_ipc_checked_get_le16_typed buf (toff - arrow_ipc_checked_get_le_i32_typed buf toff) < 4) ||
                 decide (Int.fmod (arrow_ipc_checked_get_le16_typed buf (toff - arrow_ipc_checked_get_le_i32_typed buf toff)) 2 = 1) ||
                 decide (arrow_ipc_checked_get_le16_typed buf (toff - arrow_ipc_checked_get_le_i32_typed buf toff) >
                   mend - (toff - arrow_ipc_checked_get_le_i32_typed buf toff)) ||
                 decide (arrow_ipc_checked_get_le16_typed buf (toff - arrow_ipc_checked_get_le_i32_typed buf toff + 2) < 4) ||
                 decide (arrow_ipc_checked_get_le16_typed buf (toff - arrow_ipc_checked_get_le_i32_typed buf toff + 2) > mend - toff) ||
                 (decide (toff - arrow_ipc_checked_get_le_i32_typed buf toff <
                    toff + arrow_ipc_checked_get_le16_typed buf (toff - arrow_ipc_checked_get_le_i32_typed buf toff + 2)) &&
                  decide (toff < toff - arrow_ipc_checked_get_le_i32_typed buf toff +
                    arrow_ipc_checked_get_le16_typed buf (toff - arrow_ipc_checked_get_le_i32_typed buf toff)))) = true) := by
    rw [hsoff, hvtlen, htlen]
    simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, Int.fmod_eq_emod,
               show (0 : Int) ≤ 2 by omega, true_or, ↓reduceIte, Int.add_zero]; omega
  rw [dite_eq_right hc3]

private theorem fb_field_off_eval (buf : List Int) (base mend toff slot fsize soff vtlen tlen foff : Int)
    (hsoff : arrow_ipc_checked_get_le_i32_typed buf toff = soff)
    (hvtlen : arrow_ipc_checked_get_le16_typed buf (toff - soff) = vtlen)
    (htlen : arrow_ipc_checked_get_le16_typed buf (toff - soff + 2) = tlen)
    (hfoff : arrow_ipc_checked_get_le16_typed buf (toff - soff + (4 + slot * 2)) = foff)
    (hslot : 4 + slot * 2 + 2 ≤ vtlen)
    (hf1 : 4 ≤ foff) (hf2 : foff ≤ tlen - fsize) (hf3 : toff + foff ≤ mend - fsize)
    (hal : arrow_ipc_checked_aligned_to_p_typed (toff + foff - base) (if fsize > 8 then 8 else fsize) = true) :
    arrow_ipc_checked_fb_field_off_typed buf base mend toff slot fsize = toff + foff := by
  unfold arrow_ipc_checked_fb_field_off_typed; dsimp only
  have hc1 : ¬ (4 + slot * 2 + 2 > arrow_ipc_checked_get_le16_typed buf
      (toff - arrow_ipc_checked_get_le_i32_typed buf toff)) := by rw [hsoff, hvtlen]; omega
  have hc2 : ¬ (arrow_ipc_checked_get_le16_typed buf
      (toff - arrow_ipc_checked_get_le_i32_typed buf toff + (4 + slot * 2)) = 0) := by
    rw [hsoff, hfoff]; omega
  rw [dite_eq_right hc1, dite_eq_right hc2]
  rw [hsoff, htlen, hfoff]
  have hal' : arrow_ipc_checked_aligned_to_p_typed (toff + foff - base) (if _h : fsize > 8 then 8 else fsize) = true := by
    by_cases hfs : fsize > 8
    · simp only [hfs, ↓reduceDIte, ↓reduceIte] at hal ⊢; exact hal
    · simp only [hfs, ↓reduceDIte, ↓reduceIte] at hal ⊢; exact hal
  have hlo : ¬ (foff < 4) := by omega
  have hhi1 : ¬ (foff > tlen - fsize) := by omega
  have hhi2 : ¬ (toff + foff > mend - fsize) := by omega
  have hna : ¬ ((!arrow_ipc_checked_aligned_to_p_typed (toff + foff - base) (if _h : fsize > 8 then 8 else fsize)) = true) := by
    rw [hal']; decide
  simp only [hlo, hhi1, hhi2, hna, Bool.false_eq_true, ↓reduceDIte]

private theorem fb_field_off_zero_entry (buf : List Int) (base mend toff slot fsize soff vtlen : Int)
    (hsoff : arrow_ipc_checked_get_le_i32_typed buf toff = soff)
    (hvtlen : arrow_ipc_checked_get_le16_typed buf (toff - soff) = vtlen)
    (hfoff : arrow_ipc_checked_get_le16_typed buf (toff - soff + (4 + slot * 2)) = 0)
    (hslot : 4 + slot * 2 + 2 ≤ vtlen) :
    arrow_ipc_checked_fb_field_off_typed buf base mend toff slot fsize = 0 := by
  unfold arrow_ipc_checked_fb_field_off_typed; dsimp only
  have hc1 : ¬ (4 + slot * 2 + 2 > arrow_ipc_checked_get_le16_typed buf
      (toff - arrow_ipc_checked_get_le_i32_typed buf toff)) := by rw [hsoff, hvtlen]; omega
  have hc2 : arrow_ipc_checked_get_le16_typed buf
      (toff - arrow_ipc_checked_get_le_i32_typed buf toff + (4 + slot * 2)) = 0 := by
    rw [hsoff, hfoff]
  rw [dite_eq_right hc1, dite_eq_left hc2]

private theorem fb_field_off_past_vt (buf : List Int) (base mend toff slot fsize soff vtlen : Int)
    (hsoff : arrow_ipc_checked_get_le_i32_typed buf toff = soff)
    (hvtlen : arrow_ipc_checked_get_le16_typed buf (toff - soff) = vtlen)
    (hslot : 4 + slot * 2 + 2 > vtlen) :
    arrow_ipc_checked_fb_field_off_typed buf base mend toff slot fsize = 0 := by
  unfold arrow_ipc_checked_fb_field_off_typed; dsimp only
  have hc1 : 4 + slot * 2 + 2 > arrow_ipc_checked_get_le16_typed buf
      (toff - arrow_ipc_checked_get_le_i32_typed buf toff) := by rw [hsoff, hvtlen]; omega
  rw [dite_eq_left hc1]

private theorem fb_vector_len_eval (buf : List Int) (base mend voff esize ealign vlen : Int)
    (he : 0 < esize) (hea : 0 < ealign) (h1 : base + 4 ≤ voff) (h2 : voff ≤ mend - 4) (h3 : (voff - base) % 4 = 0)
    (hal : arrow_ipc_checked_aligned_to_p_typed (voff + 4 - base) ealign = true)
    (hv : arrow_ipc_checked_get_le32_typed buf voff = vlen)
    (hfit : vlen ≤ (mend - voff - 4) / esize) :
    arrow_ipc_checked_fb_vector_len_typed buf base mend voff esize ealign = vlen := by
  unfold arrow_ipc_checked_fb_vector_len_typed; dsimp only
  have hmod4 : ¬ ((!decide (Int.fmod (voff - base) 4 = 0)) = true) := by
    simp only [Bool.not_eq_true', decide_eq_false_iff_not, Int.fmod_eq_emod,
               show (0 : Int) ≤ 4 by omega, true_or, ↓reduceIte, Int.add_zero]
    exact fun h => h h3
  have hc1 : ¬ ((decide (esize ≤ 0) || decide (ealign ≤ 0) || decide (voff < base + 4) ||
                 decide (voff > mend - 4) || !decide (Int.fmod (voff - base) 4 = 0)) = true) := by
    simp only [Bool.or_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not,
               Int.fmod_eq_emod, show (0 : Int) ≤ 4 by omega, true_or, ↓reduceIte, Int.add_zero]; omega
  have hc2 : ¬ (arrow_ipc_checked_get_le32_typed buf voff >
                arrow_ipc_checked_div_pos_typed (mend - voff - 4) esize) := by
    rw [hv]; unfold arrow_ipc_checked_div_pos_typed
    simp only [show ¬ (esize ≤ 0) by omega, ↓reduceDIte, Int.fdiv_eq_ediv,
               show (0 : Int) ≤ esize by omega, true_or, ↓reduceIte, Int.sub_zero]; omega
  rw [dite_eq_right hc1, hal]
  rw [dite_eq_right (by simp [dite_eq_ite]), dite_eq_right hc2, hv]

private theorem byte_le16_eval (buf : List Int) (p b0 b1 : Int)
    (h0 : arrow_ipc_checked_get_u8_typed buf p = b0)
    (h1 : arrow_ipc_checked_get_u8_typed buf (p + 1) = b1) :
    arrow_ipc_checked_get_le16_typed buf p = b0 + b1 * 256 := by
  unfold arrow_ipc_checked_get_le16_typed; rw [h0, h1]

private theorem byte_le32_eval (buf : List Int) (p b0 b1 b2 b3 : Int)
    (h0 : arrow_ipc_checked_get_u8_typed buf p = b0)
    (h1 : arrow_ipc_checked_get_u8_typed buf (p + 1) = b1)
    (h2 : arrow_ipc_checked_get_u8_typed buf (p + 2) = b2)
    (h3 : arrow_ipc_checked_get_u8_typed buf (p + 3) = b3) :
    arrow_ipc_checked_get_le32_typed buf p = (b0 + b1 * 256) + (b2 * 65536 + b3 * 16777216) := by
  unfold arrow_ipc_checked_get_le32_typed; rw [h0, h1, h2, h3]

private theorem byte_le_i32_small (buf : List Int) (p v : Int)
    (hu : arrow_ipc_checked_get_le32_typed buf p = v) (hv : v < 2147483648) :
    arrow_ipc_checked_get_le_i32_typed buf p = v := by
  unfold arrow_ipc_checked_get_le_i32_typed; rw [hu]; simp only [show ¬ (v ≥ 2147483648) by omega, ↓reduceDIte]

private theorem byte_le_u60_small (buf : List Int) (p lo : Int)
    (hlo : arrow_ipc_checked_get_le32_typed buf p = lo)
    (hhi : arrow_ipc_checked_get_le32_typed buf (p + 4) = 0) :
    arrow_ipc_checked_get_le_u60_typed buf p = lo := by
  unfold arrow_ipc_checked_get_le_u60_typed; rw [hlo, hhi]
  simp only [show ¬ ((0 : Int) ≥ 268435456) by omega, ↓reduceDIte, Int.zero_mul, Int.zero_add]

private theorem fb_ref_target_eval (buf : List Int) (base mend toff slot fp u : Int)
    (hfp : arrow_ipc_checked_fb_field_off_typed buf base mend toff slot 4 = fp)
    (hfp_pos : 0 < fp) (hu : arrow_ipc_checked_get_le32_typed buf fp = u)
    (hu1 : 4 ≤ u) (hu2 : u ≤ mend - fp) :
    arrow_ipc_checked_fb_ref_target_typed buf base mend toff slot = fp + u := by
  unfold arrow_ipc_checked_fb_ref_target_typed; dsimp only; rw [hfp]
  have hc : ¬ ((decide (u < 4) || decide (u > mend - fp)) = true) := by
    simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
  rw [dite_eq_right (by omega), hu, dite_eq_right hc]

private theorem fb_ref_target_zero (buf : List Int) (base mend toff slot : Int)
    (hfp : arrow_ipc_checked_fb_field_off_typed buf base mend toff slot 4 = 0) :
    arrow_ipc_checked_fb_ref_target_typed buf base mend toff slot = 0 := by
  unfold arrow_ipc_checked_fb_ref_target_typed; dsimp only; rw [hfp]; simp

private theorem fb_subtable_zero (buf : List Int) (base mend toff slot : Int)
    (hfp : arrow_ipc_checked_fb_field_off_typed buf base mend toff slot 4 = 0) :
    arrow_ipc_checked_fb_subtable_typed buf base mend toff slot = 0 := by
  unfold arrow_ipc_checked_fb_subtable_typed; dsimp only
  rw [fb_ref_target_zero buf base mend toff slot hfp]; simp

private theorem validate_kv_vec_zero (buf : List Int) (base mend tbl slot remKv : Int)
    (hfp : arrow_ipc_checked_fb_field_off_typed buf base mend tbl slot 4 = 0) :
    arrow_ipc_checked_validate_kv_vec_typed buf base mend tbl slot remKv = remKv := by
  unfold arrow_ipc_checked_validate_kv_vec_typed
  simp only [fb_ref_target_zero buf base mend tbl slot hfp, ↓reduceDIte]

private theorem fb_get_u8_eval (buf : List Int) (base mend toff slot dflt fp v : Int)
    (hfp : arrow_ipc_checked_fb_field_off_typed buf base mend toff slot 1 = fp)
    (hpos : 0 < fp) (hv : arrow_ipc_checked_get_u8_typed buf fp = v) :
    arrow_ipc_checked_fb_get_u8_typed buf base mend toff slot dflt = v := by
  unfold arrow_ipc_checked_fb_get_u8_typed; rw [hfp]
  simp only [show ¬ (fp < 0) by omega, show ¬ (fp = 0) by omega, ↓reduceDIte, hv]

private theorem fb_get_u8_zero (buf : List Int) (base mend toff slot dflt : Int)
    (hfp : arrow_ipc_checked_fb_field_off_typed buf base mend toff slot 1 = 0) :
    arrow_ipc_checked_fb_get_u8_typed buf base mend toff slot dflt = dflt := by
  unfold arrow_ipc_checked_fb_get_u8_typed; rw [hfp]; simp

private theorem fb_get_i16_eval (buf : List Int) (base mend toff slot dflt fp v : Int)
    (hfp : arrow_ipc_checked_fb_field_off_typed buf base mend toff slot 2 = fp)
    (hpos : 0 < fp) (hv : arrow_ipc_checked_get_le16_typed buf fp = v) (hvs : v < 32768) :
    arrow_ipc_checked_fb_get_i16_typed buf base mend toff slot dflt = v := by
  unfold arrow_ipc_checked_fb_get_i16_typed arrow_ipc_checked_get_le_i16_typed; dsimp only; rw [hfp]
  rw [dite_eq_right (by omega), dite_eq_right (by omega), hv, dite_eq_right (by omega)]

private theorem fb_get_i32_eval (buf : List Int) (base mend toff slot dflt fp v : Int)
    (hfp : arrow_ipc_checked_fb_field_off_typed buf base mend toff slot 4 = fp)
    (hpos : 0 < fp) (hv : arrow_ipc_checked_get_le_i32_typed buf fp = v) :
    arrow_ipc_checked_fb_get_i32_typed buf base mend toff slot dflt = v := by
  unfold arrow_ipc_checked_fb_get_i32_typed; dsimp only; rw [hfp]
  rw [dite_eq_right (by omega), dite_eq_right (by omega), hv]

private theorem fb_get_u60_eval (buf : List Int) (base mend toff slot dflt fp v : Int)
    (hfp : arrow_ipc_checked_fb_field_off_typed buf base mend toff slot 8 = fp)
    (hpos : 0 < fp) (hv : arrow_ipc_checked_get_le_u60_typed buf fp = v) (hv0 : 0 ≤ v) :
    arrow_ipc_checked_fb_get_u60_typed buf base mend toff slot dflt = v := by
  unfold arrow_ipc_checked_fb_get_u60_typed; dsimp only; rw [hfp]
  rw [dite_eq_right (by omega), dite_eq_right (by omega), hv, dite_eq_right (by omega)]

private theorem fb_get_u60_zero (buf : List Int) (base mend toff slot dflt : Int)
    (hfp : arrow_ipc_checked_fb_field_off_typed buf base mend toff slot 8 = 0) :
    arrow_ipc_checked_fb_get_u60_typed buf base mend toff slot dflt = dflt := by
  unfold arrow_ipc_checked_fb_get_u60_typed; rw [hfp]; simp

private theorem stream_get_int (buf : List Int) (pos k : Int) (hk0 : 0 ≤ k) (hk1 : k < 296)
    (hbytes : ∀ m : Nat, m < 296 → arrow_ipc_checked_get_u8_typed buf (pos + (m : Int)) = v5StreamByte m) :
    arrow_ipc_checked_get_u8_typed buf (pos + k) = v5StreamByte k.toNat := by
  have h := hbytes k.toNat (by omega)
  rwa [show pos + (k.toNat : Int) = pos + k by omega] at h

private theorem stream_le16_int (buf : List Int) (pos k : Int) (hk0 : 0 ≤ k) (hk1 : k + 1 < 296)
    (hbytes : ∀ m : Nat, m < 296 → arrow_ipc_checked_get_u8_typed buf (pos + (m : Int)) = v5StreamByte m) :
    arrow_ipc_checked_get_le16_typed buf (pos + k) =
      v5StreamByte k.toNat + v5StreamByte (k + 1).toNat * 256 := by
  apply byte_le16_eval
  · exact stream_get_int buf pos k hk0 (by omega) hbytes
  · rw [show pos + k + 1 = pos + (k + 1) by omega]
    exact stream_get_int buf pos (k + 1) (by omega) hk1 hbytes

private theorem stream_le32_int (buf : List Int) (pos k : Int) (hk0 : 0 ≤ k) (hk1 : k + 3 < 296)
    (hbytes : ∀ m : Nat, m < 296 → arrow_ipc_checked_get_u8_typed buf (pos + (m : Int)) = v5StreamByte m) :
    arrow_ipc_checked_get_le32_typed buf (pos + k) =
      (v5StreamByte k.toNat + v5StreamByte (k + 1).toNat * 256) +
      (v5StreamByte (k + 2).toNat * 65536 + v5StreamByte (k + 3).toNat * 16777216) := by
  apply byte_le32_eval
  · exact stream_get_int buf pos k hk0 (by omega) hbytes
  · rw [show pos + k + 1 = pos + (k + 1) by omega]
    exact stream_get_int buf pos (k + 1) (by omega) (by omega) hbytes
  · rw [show pos + k + 2 = pos + (k + 2) by omega]
    exact stream_get_int buf pos (k + 2) (by omega) (by omega) hbytes
  · rw [show pos + k + 3 = pos + (k + 3) by omega]
    exact stream_get_int buf pos (k + 3) (by omega) hk1 hbytes
private theorem canonical_field0_head_valid (buf mt : List Int) (base mend remF remKv : Int)
    (hb0 : 0 ≤ base) (hsize : base + 120 ≤ mend) (hremF : 1 ≤ remF) (hremKv : 0 ≤ remKv)
    (hmt : mt = [remF, remKv, 0, 1, 0, 0, 0, 0, 0, 0])
    (hsch : ∀ r : Nat, r < 80 →
      arrow_ipc_checked_get_u8_typed buf (base + 40 + (r : Int)) = v5StreamByte (48 + r)) :
    (arrow_ipc_checked_get_le32_typed buf (base + 64) = 16 ∧
     arrow_ipc_checked_fb_get_u8_typed buf base mend (base + 80) 2 0 = 2 ∧
     arrow_ipc_checked_fb_subtable_typed buf base mend (base + 80) 3 = base + 112 ∧
     arrow_ipc_checked_fb_subtable_typed buf base mend (base + 80) 4 = 0 ∧
     arrow_ipc_checked_fb_ref_target_typed buf base mend (base + 80) 5 = 0 ∧
     arrow_ipc_checked_fb_get_i32_typed buf base mend (base + 112) 0 0 = 8 ∧
     arrow_ipc_checked_fb_get_u8_typed buf base mend (base + 112) 1 0 = 0) ∧
    arrow_ipc_checked_validate_field_head_typed buf base mend (base + 64) false mt =
      [remF - 1, remKv, 0, 1, 1, 2, 0, 0, 0, 0] := by
  have hg : ∀ k : Int, 0 ≤ k → k < 80 →
      arrow_ipc_checked_get_u8_typed buf (base + 40 + k) = v5StreamByte (48 + k.toNat) := by
    intro k hk0 hk1; have h := hsch k.toNat (by omega)
    rwa [show base + 40 + (k.toNat : Int) = base + 40 + k by omega] at h
  have h16 : ∀ k : Int, 0 ≤ k → k + 1 < 80 →
      arrow_ipc_checked_get_le16_typed buf (base + 40 + k) =
        v5StreamByte (48 + k.toNat) + v5StreamByte (48 + (k + 1).toNat) * 256 := fun k h0 h1 =>
    byte_le16_eval buf (base + 40 + k) _ _ (hg k h0 (by omega))
      (by rw [show base + 40 + k + 1 = base + 40 + (k + 1) by omega]; exact hg (k + 1) (by omega) h1)
  have h32 : ∀ k : Int, 0 ≤ k → k + 3 < 80 →
      arrow_ipc_checked_get_le32_typed buf (base + 40 + k) =
        (v5StreamByte (48 + k.toNat) + v5StreamByte (48 + (k + 1).toNat) * 256) +
        (v5StreamByte (48 + (k + 2).toNat) * 65536 + v5StreamByte (48 + (k + 3).toNat) * 16777216) := fun k h0 h1 =>
    byte_le32_eval buf (base + 40 + k) _ _ _ _ (hg k h0 (by omega))
      (by rw [show base + 40 + k + 1 = base + 40 + (k + 1) by omega]; exact hg (k + 1) (by omega) (by omega))
      (by rw [show base + 40 + k + 2 = base + 40 + (k + 2) by omega]; exact hg (k + 2) (by omega) (by omega))
      (by rw [show base + 40 + k + 3 = base + 40 + (k + 3) by omega]; exact hg (k + 3) (by omega) h1)
  have hft_soff : arrow_ipc_checked_get_le_i32_typed buf (base + 80) = 12 :=
    byte_le_i32_small buf (base + 80) 12 (by rw [show base + 80 = base + 40 + 40 by omega]; exact h32 40 (by omega) (by omega)) (by omega)
  have hft_vl : arrow_ipc_checked_get_le16_typed buf (base + 80 - 12) = 12 := by
    rw [show base + 80 - 12 = base + 40 + 28 by omega]; exact h16 28 (by omega) (by omega)
  have hft_tl : arrow_ipc_checked_get_le16_typed buf (base + 80 - 12 + 2) = 16 := by
    rw [show base + 80 - 12 + 2 = base + 40 + 30 by omega]; exact h16 30 (by omega) (by omega)
  have hft : arrow_ipc_checked_fb_verify_table_typed buf base mend (base + 80) = base + 80 :=
    fb_verify_table_eval buf base mend (base + 80) 12 12 16 (by omega) (by omega) (by omega)
      hft_soff (by omega) (by omega) (by omega) hft_vl hft_tl (by omega) (by omega) (by omega)
      (by omega) (by omega) (by omega)
  have hff0 : arrow_ipc_checked_fb_field_off_typed buf base mend (base + 80) 0 4 = base + 84 := by
    rw [show base + 84 = base + 80 + 4 by omega]
    exact fb_field_off_eval buf base mend (base + 80) 0 4 12 12 16 4 hft_soff hft_vl hft_tl
      (by rw [show base + 80 - 12 + (4 + 0 * 2) = base + 40 + 32 by omega]; exact h16 32 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by omega) (by simp only [show ¬ ((4 : Int) > 8) by omega, ↓reduceIte]; omega))
  have hff1 : arrow_ipc_checked_fb_field_off_typed buf base mend (base + 80) 1 1 = 0 :=
    fb_field_off_zero_entry buf base mend (base + 80) 1 1 12 12 hft_soff hft_vl
      (by rw [show base + 80 - 12 + (4 + 1 * 2) = base + 40 + 34 by omega]; exact h16 34 (by omega) (by omega))
      (by omega)
  have hff2 : arrow_ipc_checked_fb_field_off_typed buf base mend (base + 80) 2 1 = base + 88 := by
    rw [show base + 88 = base + 80 + 8 by omega]
    exact fb_field_off_eval buf base mend (base + 80) 2 1 12 12 16 8 hft_soff hft_vl hft_tl
      (by rw [show base + 80 - 12 + (4 + 2 * 2) = base + 40 + 36 by omega]; exact h16 36 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by omega) (by simp only [show ¬ ((1 : Int) > 8) by omega, ↓reduceIte]; omega))
  have hff3 : arrow_ipc_checked_fb_field_off_typed buf base mend (base + 80) 3 4 = base + 92 := by
    rw [show base + 92 = base + 80 + 12 by omega]
    exact fb_field_off_eval buf base mend (base + 80) 3 4 12 12 16 12 hft_soff hft_vl hft_tl
      (by rw [show base + 80 - 12 + (4 + 3 * 2) = base + 40 + 38 by omega]; exact h16 38 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by omega) (by simp only [show ¬ ((4 : Int) > 8) by omega, ↓reduceIte]; omega))
  have hff4 : arrow_ipc_checked_fb_field_off_typed buf base mend (base + 80) 4 4 = 0 :=
    fb_field_off_past_vt buf base mend (base + 80) 4 4 12 12 hft_soff hft_vl (by omega)
  have hff5 : arrow_ipc_checked_fb_field_off_typed buf base mend (base + 80) 5 4 = 0 :=
    fb_field_off_past_vt buf base mend (base + 80) 5 4 12 12 hft_soff hft_vl (by omega)
  have hff6 : arrow_ipc_checked_fb_field_off_typed buf base mend (base + 80) 6 4 = 0 :=
    fb_field_off_past_vt buf base mend (base + 80) 6 4 12 12 hft_soff hft_vl (by omega)
  have hname : arrow_ipc_checked_fb_ref_target_typed buf base mend (base + 80) 0 = base + 96 := by
    rw [show base + 96 = base + 84 + 12 by omega]
    exact fb_ref_target_eval buf base mend (base + 80) 0 (base + 84) 12 hff0 (by omega)
      (by rw [show base + 84 = base + 40 + 44 by omega]; exact h32 44 (by omega) (by omega)) (by omega) (by omega)
  have hnul : arrow_ipc_checked_fb_get_u8_typed buf base mend (base + 80) 1 0 = 0 :=
    fb_get_u8_zero buf base mend (base + 80) 1 0 hff1
  have htt : arrow_ipc_checked_fb_get_u8_typed buf base mend (base + 80) 2 0 = 2 :=
    fb_get_u8_eval buf base mend (base + 80) 2 0 (base + 88) 2 hff2 (by omega)
      (by rw [show base + 88 = base + 40 + 48 by omega]; exact hg 48 (by omega) (by omega))
  have hty_soff : arrow_ipc_checked_get_le_i32_typed buf (base + 112) = 8 :=
    byte_le_i32_small buf (base + 112) 8 (by rw [show base + 112 = base + 40 + 72 by omega]; exact h32 72 (by omega) (by omega)) (by omega)
  have hty_vl : arrow_ipc_checked_get_le16_typed buf (base + 112 - 8) = 8 := by
    rw [show base + 112 - 8 = base + 40 + 64 by omega]; exact h16 64 (by omega) (by omega)
  have hty_tl : arrow_ipc_checked_get_le16_typed buf (base + 112 - 8 + 2) = 8 := by
    rw [show base + 112 - 8 + 2 = base + 40 + 66 by omega]; exact h16 66 (by omega) (by omega)
  have hty : arrow_ipc_checked_fb_subtable_typed buf base mend (base + 80) 3 = base + 112 := by
    have href : arrow_ipc_checked_fb_ref_target_typed buf base mend (base + 80) 3 = base + 112 := by
      rw [show base + 112 = base + 92 + 20 by omega]
      exact fb_ref_target_eval buf base mend (base + 80) 3 (base + 92) 20 hff3 (by omega)
        (by rw [show base + 92 = base + 40 + 52 by omega]; exact h32 52 (by omega) (by omega)) (by omega) (by omega)
    unfold arrow_ipc_checked_fb_subtable_typed; dsimp only; rw [href]
    simp only [show ¬ (base + 112 ≤ 0) by omega, ↓reduceDIte]
    exact fb_verify_table_eval buf base mend (base + 112) 8 8 8 (by omega) (by omega) (by omega)
      hty_soff (by omega) (by omega) (by omega) hty_vl hty_tl (by omega) (by omega) (by omega)
      (by omega) (by omega) (by omega)
  have hdict : arrow_ipc_checked_fb_subtable_typed buf base mend (base + 80) 4 = 0 :=
    fb_subtable_zero buf base mend (base + 80) 4 hff4
  have hcv : arrow_ipc_checked_fb_ref_target_typed buf base mend (base + 80) 5 = 0 :=
    fb_ref_target_zero buf base mend (base + 80) 5 hff5
  have hkv : arrow_ipc_checked_validate_kv_vec_typed buf base mend (base + 80) 6 remKv = remKv :=
    validate_kv_vec_zero buf base mend (base + 80) 6 remKv hff6
  have hstrok : arrow_ipc_checked_fb_string_ok_p_typed buf base mend (base + 96) = true := by
    unfold arrow_ipc_checked_fb_string_ok_p_typed; dsimp only
    have hc : ¬ ((decide (base + 96 < base + 4) || decide (base + 96 > mend - 4) ||
                  !decide (Int.fmod (base + 96 - base) 4 = 0)) = true) := by
      simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not,
                 Int.fmod_eq_emod, show (0 : Int) ≤ 4 by omega, true_or, ↓reduceIte, Int.add_zero]; omega
    rw [dite_eq_right hc]
    have hslen : arrow_ipc_checked_get_le32_typed buf (base + 96) = 1 := by
      rw [show base + 96 = base + 40 + 56 by omega]; exact h32 56 (by omega) (by omega)
    have hnulb : arrow_ipc_checked_get_u8_typed buf (base + 96 + 4 + 1) = 0 := by
      rw [show base + 96 + 4 + 1 = base + 40 + 61 by omega]; exact hg 61 (by omega) (by omega)
    rw [hslen, dite_eq_left (by omega), hnulb]; decide
  have hparams : arrow_ipc_checked_fb_get_i32_typed buf base mend (base + 112) 0 0 = 8 ∧
      arrow_ipc_checked_fb_get_u8_typed buf base mend (base + 112) 1 0 = 0 := by
    have hif0 : arrow_ipc_checked_fb_field_off_typed buf base mend (base + 112) 0 4 = base + 116 := by
      rw [show base + 116 = base + 112 + 4 by omega]
      exact fb_field_off_eval buf base mend (base + 112) 0 4 8 8 8 4 hty_soff hty_vl hty_tl
        (by rw [show base + 112 - 8 + (4 + 0 * 2) = base + 40 + 68 by omega]; exact h16 68 (by omega) (by omega))
        (by omega) (by omega) (by omega) (by omega)
        (aligned_to_eval _ _ (by decide) (by simp only [show ¬ ((4 : Int) > 8) by omega, ↓reduceIte]; omega))
    have hif1 : arrow_ipc_checked_fb_field_off_typed buf base mend (base + 112) 1 1 = 0 :=
      fb_field_off_zero_entry buf base mend (base + 112) 1 1 8 8 hty_soff hty_vl
        (by rw [show base + 112 - 8 + (4 + 1 * 2) = base + 40 + 70 by omega]; exact h16 70 (by omega) (by omega))
        (by omega)
    have hbw : arrow_ipc_checked_fb_get_i32_typed buf base mend (base + 112) 0 0 = 8 :=
      fb_get_i32_eval buf base mend (base + 112) 0 0 (base + 116) 8 hif0 (by omega)
        (byte_le_i32_small buf (base + 116) 8
          (by rw [show base + 116 = base + 40 + 76 by omega]; exact h32 76 (by omega) (by omega)) (by omega))
    have hsg : arrow_ipc_checked_fb_get_u8_typed buf base mend (base + 112) 1 0 = 0 :=
      fb_get_u8_zero buf base mend (base + 112) 1 0 hif1
    exact ⟨hbw, hsg⟩
  have htrc : arrow_ipc_checked_validate_type_table_typed buf base mend 2 (base + 112) = 0 := by
    unfold arrow_ipc_checked_validate_type_table_typed arrow_ipc_checked_validate_int_table_typed
    simp only [↓reduceDIte]
    rw [hparams.1, hparams.2]; decide
  have heu : arrow_ipc_checked_get_le32_typed buf (base + 64) = 16 := by
    rw [show base + 64 = base + 40 + 24 by omega]; exact h32 24 (by omega) (by omega)
  refine ⟨⟨heu, htt, hty, hdict, hcv, hparams⟩, ?_⟩
  subst hmt
  unfold arrow_ipc_checked_validate_field_head_typed
  have hg0 : arrow_ipc_checked_get_i64_typed [remF, remKv, 0, 1, 0, 0, 0, 0, 0, 0] 0 = remF := by
    rw [get_i64_in_bounds _ 0 (by omega) (by simp [aI64VecLenTyped])]; rfl
  rw [hg0, dite_eq_right (by omega), heu]
  rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega),
      show base + 64 + 16 = base + 80 by omega, hft, dite_eq_right (by omega)]
  unfold arrow_ipc_checked_validate_field_table_typed; dsimp only
  have hg1 : arrow_ipc_checked_get_i64_typed [remF, remKv, 0, 1, 0, 0, 0, 0, 0, 0] 1 = remKv := by
    rw [get_i64_in_bounds _ 1 (by omega) (by simp [aI64VecLenTyped])]; rfl
  rw [hname, hnul, htt, hty, hdict, hcv, hg1]
  have hc1 : ¬ ((((((decide (base + 96 = -5) || decide ((0 : Int) = -5)) || decide ((2 : Int) = -5)) ||
                   decide (base + 112 = -5)) || decide ((0 : Int) = -5)) || decide ((0 : Int) = -5)) = true) := by
    simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
  rw [dite_eq_right hc1]
  have hc2 : ¬ ((if _h : base + 96 > 0 then !arrow_ipc_checked_fb_string_ok_p_typed buf base mend (base + 96) else false) = true) := by
    rw [dite_eq_left (by omega), hstrok]; decide
  rw [dite_eq_right hc2]
  have hc3 : ¬ (((decide ((2 : Int) < 1) || decide ((2 : Int) > 26)) || decide (base + 112 = 0)) = true) := by
    simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
  rw [dite_eq_right hc3, htrc, dite_eq_left (rfl : (0 : Int) = 0), hkv,
      dite_eq_left (rfl : (0 : Int) = 0),
      dite_eq_right (by omega), dite_eq_right (by omega),
      dite_eq_right (by omega), dite_eq_right (by omega)]
  rw [dite_eq_right (by simp), dite_eq_right (by unfold arrow_ipc_checked_field_shape_ok_p_typed; simp),
      dite_eq_right (show (2 : Int) ≠ 14 by decide)]
  unfold arrow_ipc_checked_field_commit_meta_typed; dsimp only
  rw [hg0]
  have hg4 : arrow_ipc_checked_get_i64_typed [remF, remKv, 0, 1, 0, 0, 0, 0, 0, 0] 4 = 0 := by
    rw [get_i64_in_bounds _ 4 (by omega) (by simp [aI64VecLenTyped])]; rfl
  have hg5 : arrow_ipc_checked_get_i64_typed [remF, remKv, 0, 1, 0, 0, 0, 0, 0, 0] 5 = 0 := by
    rw [get_i64_in_bounds _ 5 (by omega) (by simp [aI64VecLenTyped])]; rfl
  have hg6 : arrow_ipc_checked_get_i64_typed [remF, remKv, 0, 1, 0, 0, 0, 0, 0, 0] 6 = 0 := by
    rw [get_i64_in_bounds _ 6 (by omega) (by simp [aI64VecLenTyped])]; rfl
  have hg7 : arrow_ipc_checked_get_i64_typed [remF, remKv, 0, 1, 0, 0, 0, 0, 0, 0] 7 = 0 := by
    rw [get_i64_in_bounds _ 7 (by omega) (by simp [aI64VecLenTyped])]; rfl
  rw [hg4, hg5, hg6, hg7]
  have htob : arrow_ipc_checked_type_own_buffers_typed 2 0 = 2 := by decide
  have htbm : arrow_ipc_checked_type_buf_mode_typed 2 = 0 := by decide
  have hmbm : arrow_ipc_checked_merge_buf_mode_typed 0 0 = 0 := by decide
  simp only [show ¬ ((2 : Int) = 14) by omega, show ¬ (decide ((0 : Int) > 0) = true) by decide,
             show ¬ ((false : Bool) = true) by decide, Bool.false_or, htob, htbm, hmbm,
             show ¬ ((0 : Int) > 0) by omega, ↓reduceDIte, Int.zero_add]
  have hput : ∀ (xs : List Int) (k v : Int), xs.length = 10 → 0 ≤ k → k < 10 →
      arrow_ipc_checked_put_i64_typed xs k v = xs.set k.toNat v := fun xs k v hlen hk0 hk1 => by
    unfold arrow_ipc_checked_put_i64_typed aI64VecLenTyped aI64VecSetTyped
    rw [hlen, dite_eq_left (show (decide (k ≥ 0) && decide (k < Int.ofNat 10)) = true by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; change 0 ≤ k ∧ k < 10; omega)]
    simp only [show ¬ (k < 0) by omega, ↓reduceIte]
  rw [hput _ 0 _ rfl (by omega) (by omega),
      hput _ 1 _ (by simp) (by omega) (by omega),
      hput _ 4 _ (by simp) (by omega) (by omega),
      hput _ 5 _ (by simp) (by omega) (by omega),
      hput _ 6 _ (by simp) (by omega) (by omega),
      hput _ 7 _ (by simp) (by omega) (by omega),
      hput _ 8 _ (by simp) (by omega) (by omega),
      hput _ 9 _ (by simp) (by omega) (by omega)]
  rfl

/-- Reusable schema-table validation proof for any buffer carrying the canonical 80-byte
    Schema FlatBuffer at `base + 40 .. base + 120` inside `[base .. mend)`. -/
private theorem canonical_schema_valid (buf mt : List Int) (base mend flags : Int)
    (hb0 : 0 ≤ base) (hsize : base + 120 ≤ mend) (hmt_len : aI64VecLenTyped mt = 10)
    (hsch : ∀ r : Nat, r < 80 →
      arrow_ipc_checked_get_u8_typed buf (base + 40 + (r : Int)) = v5StreamByte (48 + r)) :
    arrow_ipc_checked_fb_ref_target_typed buf base mend (base + 48) 1 = base + 60 ∧
    arrow_ipc_checked_validate_schema_table_typed buf base mend (base + 48) flags 16 mt =
      [15, mend - base, 0, 1, 1, 2, 0, 0, 0, 0] := by
  have hg : ∀ k : Int, 0 ≤ k → k < 80 →
      arrow_ipc_checked_get_u8_typed buf (base + 40 + k) = v5StreamByte (48 + k.toNat) := by
    intro k hk0 hk1; have h := hsch k.toNat (by omega)
    rwa [show base + 40 + (k.toNat : Int) = base + 40 + k by omega] at h
  have h16 : ∀ k : Int, 0 ≤ k → k + 1 < 80 →
      arrow_ipc_checked_get_le16_typed buf (base + 40 + k) =
        v5StreamByte (48 + k.toNat) + v5StreamByte (48 + (k + 1).toNat) * 256 := fun k h0 h1 =>
    byte_le16_eval buf (base + 40 + k) _ _ (hg k h0 (by omega))
      (by rw [show base + 40 + k + 1 = base + 40 + (k + 1) by omega]; exact hg (k + 1) (by omega) h1)
  have h32 : ∀ k : Int, 0 ≤ k → k + 3 < 80 →
      arrow_ipc_checked_get_le32_typed buf (base + 40 + k) =
        (v5StreamByte (48 + k.toNat) + v5StreamByte (48 + (k + 1).toNat) * 256) +
        (v5StreamByte (48 + (k + 2).toNat) * 65536 + v5StreamByte (48 + (k + 3).toNat) * 16777216) := fun k h0 h1 =>
    byte_le32_eval buf (base + 40 + k) _ _ _ _ (hg k h0 (by omega))
      (by rw [show base + 40 + k + 1 = base + 40 + (k + 1) by omega]; exact hg (k + 1) (by omega) (by omega))
      (by rw [show base + 40 + k + 2 = base + 40 + (k + 2) by omega]; exact hg (k + 2) (by omega) (by omega))
      (by rw [show base + 40 + k + 3 = base + 40 + (k + 3) by omega]; exact hg (k + 3) (by omega) h1)
  have hst_soff : arrow_ipc_checked_get_le_i32_typed buf (base + 48) = 8 :=
    byte_le_i32_small buf (base + 48) 8 (by rw [show base + 48 = base + 40 + 8 by omega]; exact h32 8 (by omega) (by omega)) (by omega)
  have hst_vl : arrow_ipc_checked_get_le16_typed buf (base + 48 - 8) = 8 := by
    rw [show base + 48 - 8 = base + 40 + 0 by omega]; exact h16 0 (by omega) (by omega)
  have hst_tl : arrow_ipc_checked_get_le16_typed buf (base + 48 - 8 + 2) = 12 := by
    rw [show base + 48 - 8 + 2 = base + 40 + 2 by omega]; exact h16 2 (by omega) (by omega)
  have hsf0 : arrow_ipc_checked_fb_field_off_typed buf base mend (base + 48) 0 2 = base + 52 := by
    rw [show base + 52 = base + 48 + 4 by omega]
    exact fb_field_off_eval buf base mend (base + 48) 0 2 8 8 12 4 hst_soff hst_vl hst_tl
      (by rw [show base + 48 - 8 + (4 + 0 * 2) = base + 40 + 4 by omega]; exact h16 4 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by omega) (by simp only [show ¬ ((2 : Int) > 8) by omega, ↓reduceIte]; omega))
  have hsf1 : arrow_ipc_checked_fb_field_off_typed buf base mend (base + 48) 1 4 = base + 56 := by
    rw [show base + 56 = base + 48 + 8 by omega]
    exact fb_field_off_eval buf base mend (base + 48) 1 4 8 8 12 8 hst_soff hst_vl hst_tl
      (by rw [show base + 48 - 8 + (4 + 1 * 2) = base + 40 + 6 by omega]; exact h16 6 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by omega) (by simp only [show ¬ ((4 : Int) > 8) by omega, ↓reduceIte]; omega))
  have hsf2 : arrow_ipc_checked_fb_field_off_typed buf base mend (base + 48) 2 4 = 0 :=
    fb_field_off_past_vt buf base mend (base + 48) 2 4 8 8 hst_soff hst_vl (by omega)
  have hsf3 : arrow_ipc_checked_fb_field_off_typed buf base mend (base + 48) 3 4 = 0 :=
    fb_field_off_past_vt buf base mend (base + 48) 3 4 8 8 hst_soff hst_vl (by omega)
  have hend : arrow_ipc_checked_fb_get_i16_typed buf base mend (base + 48) 0 0 = 0 :=
    fb_get_i16_eval buf base mend (base + 48) 0 0 (base + 52) 0 hsf0 (by omega)
      (by rw [show base + 52 = base + 40 + 12 by omega]; exact h16 12 (by omega) (by omega)) (by omega)
  have hfv : arrow_ipc_checked_fb_ref_target_typed buf base mend (base + 48) 1 = base + 60 := by
    rw [show base + 60 = base + 56 + 4 by omega]
    exact fb_ref_target_eval buf base mend (base + 48) 1 (base + 56) 4 hsf1 (by omega)
      (by rw [show base + 56 = base + 40 + 16 by omega]; exact h32 16 (by omega) (by omega)) (by omega) (by omega)
  have hfeat : arrow_ipc_checked_fb_ref_target_typed buf base mend (base + 48) 3 = 0 :=
    fb_ref_target_zero buf base mend (base + 48) 3 hsf3
  have hskv : arrow_ipc_checked_validate_kv_vec_typed buf base mend (base + 48) 2 (mend - base) = mend - base :=
    validate_kv_vec_zero buf base mend (base + 48) 2 (mend - base) hsf2
  have hfcnt : arrow_ipc_checked_fb_vector_len_typed buf base mend (base + 60) 4 4 = 1 :=
    fb_vector_len_eval buf base mend (base + 60) 4 4 1 (by omega) (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by omega) (by omega))
      (by rw [show base + 60 = base + 40 + 20 by omega]; exact h32 20 (by omega) (by omega)) (by omega)
  have hmw : arrow_ipc_checked_meta_write_typed mt 16 (mend - base) 0 1 0 0 0 0 0 0 =
      [16, mend - base, 0, 1, 0, 0, 0, 0, 0, 0] := by
    have hlen : mt.length = 10 := by unfold aI64VecLenTyped at hmt_len; exact Int.ofNat.inj hmt_len
    obtain ⟨a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, rfl⟩ :
        ∃ a0 a1 a2 a3 a4 a5 a6 a7 a8 a9, mt = [a0, a1, a2, a3, a4, a5, a6, a7, a8, a9] := by
      rcases mt with _ | ⟨a0, _ | ⟨a1, _ | ⟨a2, _ | ⟨a3, _ | ⟨a4, _ | ⟨a5, _ | ⟨a6, _ | ⟨a7, _ | ⟨a8, _ | ⟨a9, _ | _⟩⟩⟩⟩⟩⟩⟩⟩⟩⟩
      all_goals simp at hlen
      exact ⟨a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, rfl⟩
    have hput : ∀ (xs : List Int) (k v : Int), xs.length = 10 → 0 ≤ k → k < 10 →
        arrow_ipc_checked_put_i64_typed xs k v = xs.set k.toNat v := fun xs k v hln hk0 hk1 => by
      unfold arrow_ipc_checked_put_i64_typed aI64VecLenTyped aI64VecSetTyped
      rw [hln, dite_eq_left (show (decide (k ≥ 0) && decide (k < Int.ofNat 10)) = true by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; change 0 ≤ k ∧ k < 10; omega)]
      simp only [show ¬ (k < 0) by omega, ↓reduceIte]
    unfold arrow_ipc_checked_meta_write_typed
    rw [hput _ 0 _ rfl (by omega) (by omega),
        hput _ 1 _ (by simp) (by omega) (by omega),
        hput _ 2 _ (by simp) (by omega) (by omega),
        hput _ 3 _ (by simp) (by omega) (by omega),
        hput _ 4 _ (by simp) (by omega) (by omega),
        hput _ 5 _ (by simp) (by omega) (by omega),
        hput _ 6 _ (by simp) (by omega) (by omega),
        hput _ 7 _ (by simp) (by omega) (by omega),
        hput _ 8 _ (by simp) (by omega) (by omega),
        hput _ 9 _ (by simp) (by omega) (by omega)]
    rfl
  have hstep7 : arrow_ipc_checked_step_field_d7_typed buf base mend (base + 64) false
      [16, mend - base, 0, 1, 0, 0, 0, 0, 0, 0] = [15, mend - base, 0, 1, 1, 2, 0, 0, 0, 0] := by
    unfold arrow_ipc_checked_step_field_d7_typed; dsimp only
    have hf0 := canonical_field0_head_valid buf _ base mend 16 (mend - base) hb0 hsize (by omega) (by omega) rfl hsch
    replace hf0 := hf0.2
    have hg0 : arrow_ipc_checked_get_i64_typed [15, mend - base, 0, 1, 1, 2, 0, 0, 0, 0] 0 = 15 := by
      rw [get_i64_in_bounds _ 0 (by omega) (by simp [aI64VecLenTyped])]; rfl
    have hg8 : arrow_ipc_checked_get_i64_typed [15, mend - base, 0, 1, 1, 2, 0, 0, 0, 0] 8 = 0 := by
      rw [get_i64_in_bounds _ 8 (by omega) (by simp [aI64VecLenTyped])]; rfl
    simp only [hf0, show (16 : Int) - 1 = 15 by omega, hg0, show ¬ ((15 : Int) < 0) by omega,
               hg8, show ((0 : Int) ≤ 0) by omega, ↓reduceDIte]
  have hfloop : arrow_ipc_checked_validate_fields_d7_typed buf base mend (base + 64) 0 1 false
      [16, mend - base, 0, 1, 0, 0, 0, 0, 0, 0] 1 (by omega) =
      [15, mend - base, 0, 1, 1, 2, 0, 0, 0, 0] := by
    rw [arrow_ipc_checked_validate_fields_d7_typed]
    simp only [show ¬ ((0 : Int) ≥ 1) by omega, show ¬ ((1 : Int) ≤ 0) by omega, ↓reduceDIte,
               show base + 64 + 0 * 4 = base + 64 by omega, hstep7]
    have hg0 : arrow_ipc_checked_get_i64_typed [15, mend - base, 0, 1, 1, 2, 0, 0, 0, 0] 0 = 15 := by
      rw [get_i64_in_bounds _ 0 (by omega) (by simp [aI64VecLenTyped])]; rfl
    rw [hg0, dite_eq_right (by omega)]
    rw [arrow_ipc_checked_validate_fields_d7_typed]
    simp only [show (0 + 1 : Int) ≥ 1 by omega, ↓reduceDIte]
  refine ⟨hfv, ?_⟩
  unfold arrow_ipc_checked_validate_schema_table_typed; dsimp only
  have hc1 : ¬ (((decide ((0 : Int) = -99999) || decide (base + 60 = -5)) || decide ((0 : Int) = -5)) = true) := by
    simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
  simp only [hend, hfv, hfeat, hc1, show ¬ ((decide ((0 : Int) < 0) || decide ((0 : Int) > 1)) = true) by decide,
             decide_true, Bool.not_true, Bool.and_false, Bool.false_eq_true, not_false_eq_true,
             show ¬ (base + 60 = 0) by omega, show ¬ ((0 : Int) > 0) by omega,
             hskv, show ¬ (mend - base < 0) by omega, hfcnt,
             show (16 : Int) < mend - base by omega, show ¬ ((1 : Int) < 0) by omega,
             show ¬ ((1 : Int) > 16) by omega, show ¬ ((1 : Int) ≤ 0) by omega,
             show base + 60 + 4 = base + 64 by omega, ↓reduceDIte, hmw]
  exact hfloop
/-- Reusable Schema Message validation proof for any buffer carrying the canonical 120-byte
    Schema Message FlatBuffer at `[base .. base + 120)`. -/
private theorem canonical_schema_msg_facts (buf mt : List Int) (base flags : Int)
    (hb0 : 0 ≤ base) (hmt_len : aI64VecLenTyped mt = 10)
    (hmsg : ∀ r : Nat, r < 120 →
      arrow_ipc_checked_get_u8_typed buf (base + (r : Int)) = v5StreamByte (8 + r)) :
    arrow_ipc_checked_fb_root_typed buf base (base + 120) = base + 16 ∧
    arrow_ipc_checked_fb_subtable_typed buf base (base + 120) (base + 16) 2 = base + 48 ∧
    arrow_ipc_checked_validate_schema_msg_typed buf base (base + 120) flags 16 mt =
      [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] := by
  have hg : ∀ k : Int, 0 ≤ k → k < 120 →
      arrow_ipc_checked_get_u8_typed buf (base + k) = v5StreamByte (8 + k.toNat) := by
    intro k hk0 hk1; have h := hmsg k.toNat (by omega)
    rwa [show base + (k.toNat : Int) = base + k by omega] at h
  have h16 : ∀ k : Int, 0 ≤ k → k + 1 < 120 →
      arrow_ipc_checked_get_le16_typed buf (base + k) =
        v5StreamByte (8 + k.toNat) + v5StreamByte (8 + (k + 1).toNat) * 256 := fun k h0 h1 =>
    byte_le16_eval buf (base + k) _ _ (hg k h0 (by omega))
      (by rw [show base + k + 1 = base + (k + 1) by omega]; exact hg (k + 1) (by omega) h1)
  have h32 : ∀ k : Int, 0 ≤ k → k + 3 < 120 →
      arrow_ipc_checked_get_le32_typed buf (base + k) =
        (v5StreamByte (8 + k.toNat) + v5StreamByte (8 + (k + 1).toNat) * 256) +
        (v5StreamByte (8 + (k + 2).toNat) * 65536 + v5StreamByte (8 + (k + 3).toNat) * 16777216) := fun k h0 h1 =>
    byte_le32_eval buf (base + k) _ _ _ _ (hg k h0 (by omega))
      (by rw [show base + k + 1 = base + (k + 1) by omega]; exact hg (k + 1) (by omega) (by omega))
      (by rw [show base + k + 2 = base + (k + 2) by omega]; exact hg (k + 2) (by omega) (by omega))
      (by rw [show base + k + 3 = base + (k + 3) by omega]; exact hg (k + 3) (by omega) h1)
  have hmt_soff : arrow_ipc_checked_get_le_i32_typed buf (base + 16) = 12 :=
    byte_le_i32_small buf (base + 16) 12 (h32 16 (by omega) (by omega)) (by omega)
  have hmt_vl : arrow_ipc_checked_get_le16_typed buf (base + 16 - 12) = 12 := by
    rw [show base + 16 - 12 = base + 4 by omega]; exact h16 4 (by omega) (by omega)
  have hmt_tl : arrow_ipc_checked_get_le16_typed buf (base + 16 - 12 + 2) = 24 := by
    rw [show base + 16 - 12 + 2 = base + 6 by omega]; exact h16 6 (by omega) (by omega)
  have hroot : arrow_ipc_checked_fb_root_typed buf base (base + 120) = base + 16 := by
    unfold arrow_ipc_checked_fb_root_typed; dsimp only
    have hu : arrow_ipc_checked_get_le32_typed buf base = 16 := by
      rw [show base = base + 0 by omega]; exact h32 0 (by omega) (by omega)
    rw [dite_eq_right (by omega), hu, dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
    exact fb_verify_table_eval buf base (base + 120) (base + 16) 12 12 24 (by omega) (by omega) (by omega)
      hmt_soff (by omega) (by omega) (by omega) hmt_vl hmt_tl (by omega) (by omega) (by omega)
      (by omega) (by omega) (by omega)
  have hm0 : arrow_ipc_checked_fb_field_off_typed buf base (base + 120) (base + 16) 0 2 = base + 20 := by
    rw [show base + 20 = base + 16 + 4 by omega]
    exact fb_field_off_eval buf base (base + 120) (base + 16) 0 2 12 12 24 4 hmt_soff hmt_vl hmt_tl
      (by rw [show base + 16 - 12 + (4 + 0 * 2) = base + 8 by omega]; exact h16 8 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by omega) (by simp only [show ¬ ((2 : Int) > 8) by omega, ↓reduceIte]; omega))
  have hm1 : arrow_ipc_checked_fb_field_off_typed buf base (base + 120) (base + 16) 1 1 = base + 22 := by
    rw [show base + 22 = base + 16 + 6 by omega]
    exact fb_field_off_eval buf base (base + 120) (base + 16) 1 1 12 12 24 6 hmt_soff hmt_vl hmt_tl
      (by rw [show base + 16 - 12 + (4 + 1 * 2) = base + 10 by omega]; exact h16 10 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by omega) (by simp only [show ¬ ((1 : Int) > 8) by omega, ↓reduceIte]; omega))
  have hm2 : arrow_ipc_checked_fb_field_off_typed buf base (base + 120) (base + 16) 2 4 = base + 24 := by
    rw [show base + 24 = base + 16 + 8 by omega]
    exact fb_field_off_eval buf base (base + 120) (base + 16) 2 4 12 12 24 8 hmt_soff hmt_vl hmt_tl
      (by rw [show base + 16 - 12 + (4 + 2 * 2) = base + 12 by omega]; exact h16 12 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by omega) (by simp only [show ¬ ((4 : Int) > 8) by omega, ↓reduceIte]; omega))
  have hm3 : arrow_ipc_checked_fb_field_off_typed buf base (base + 120) (base + 16) 3 8 = base + 32 := by
    rw [show base + 32 = base + 16 + 16 by omega]
    exact fb_field_off_eval buf base (base + 120) (base + 16) 3 8 12 12 24 16 hmt_soff hmt_vl hmt_tl
      (by rw [show base + 16 - 12 + (4 + 3 * 2) = base + 14 by omega]; exact h16 14 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by omega) (by simp only [show ¬ ((8 : Int) > 8) by omega, ↓reduceIte]; omega))
  have hm4 : arrow_ipc_checked_fb_field_off_typed buf base (base + 120) (base + 16) 4 4 = 0 :=
    fb_field_off_past_vt buf base (base + 120) (base + 16) 4 4 12 12 hmt_soff hmt_vl (by omega)
  have hmver : arrow_ipc_checked_fb_get_i16_typed buf base (base + 120) (base + 16) 0 0 = 4 :=
    fb_get_i16_eval buf base (base + 120) (base + 16) 0 0 (base + 20) 4 hm0 (by omega) (h16 20 (by omega) (by omega)) (by omega)
  have hhtype : arrow_ipc_checked_fb_get_u8_typed buf base (base + 120) (base + 16) 1 0 = 1 :=
    fb_get_u8_eval buf base (base + 120) (base + 16) 1 0 (base + 22) 1 hm1 (by omega) (hg 22 (by omega) (by omega))
  have hhtbl : arrow_ipc_checked_fb_subtable_typed buf base (base + 120) (base + 16) 2 = base + 48 := by
    have href : arrow_ipc_checked_fb_ref_target_typed buf base (base + 120) (base + 16) 2 = base + 48 := by
      rw [show base + 48 = base + 24 + 24 by omega]
      exact fb_ref_target_eval buf base (base + 120) (base + 16) 2 (base + 24) 24 hm2 (by omega)
        (h32 24 (by omega) (by omega)) (by omega) (by omega)
    unfold arrow_ipc_checked_fb_subtable_typed; dsimp only; rw [href]
    simp only [show ¬ (base + 48 ≤ 0) by omega, ↓reduceDIte]
    exact fb_verify_table_eval buf base (base + 120) (base + 48) 8 8 12 (by omega) (by omega) (by omega)
      (byte_le_i32_small buf (base + 48) 8 (h32 48 (by omega) (by omega)) (by omega))
      (by omega) (by omega) (by omega)
      (by rw [show base + 48 - 8 = base + 40 by omega]; exact h16 40 (by omega) (by omega))
      (by rw [show base + 48 - 8 + 2 = base + 42 by omega]; exact h16 42 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  have hblen : arrow_ipc_checked_fb_get_u60_typed buf base (base + 120) (base + 16) 3 0 = 0 :=
    fb_get_u60_eval buf base (base + 120) (base + 16) 3 0 (base + 32) 0 hm3 (by omega)
      (byte_le_u60_small buf (base + 32) 0 (h32 32 (by omega) (by omega))
        (by rw [show base + 32 + 4 = base + 36 by omega]; exact h32 36 (by omega) (by omega))) (by omega)
  have hkv : arrow_ipc_checked_validate_kv_vec_typed buf base (base + 120) (base + 16) 4 (base + 120 - base) = base + 120 - base :=
    validate_kv_vec_zero buf base (base + 120) (base + 16) 4 (base + 120 - base) hm4
  have hsch_ok : arrow_ipc_checked_validate_schema_table_typed buf base (base + 120) (base + 48) flags 16 mt =
      [15, 120, 0, 1, 1, 2, 0, 0, 0, 0] := by
    have h := canonical_schema_valid buf mt base (base + 120) flags hb0 (by omega) hmt_len (fun r hr => by
      have hm := hmsg (40 + r) (by omega)
      rw [show base + ((40 + r : Nat) : Int) = base + 40 + (r : Int) by omega,
          show 8 + (40 + r) = 48 + r by omega] at hm; exact hm)
    simpa only [show base + 120 - base = 120 by omega] using h.2
  have hcv4 : arrow_ipc_checked_check_version_typed 4 flags = 0 := by
    unfold arrow_ipc_checked_check_version_typed
    simp only [show ¬ ((decide ((4 : Int) < 0) || decide ((4 : Int) > 4)) = true) by decide,
               decide_true, Bool.not_true, Bool.and_false, Bool.false_eq_true, not_false_eq_true, ↓reduceDIte]
  refine ⟨hroot, hhtbl, ?_⟩
  unfold arrow_ipc_checked_validate_schema_msg_typed; dsimp only
  rw [hroot, dite_eq_right (by omega), hmver, hhtype, hhtbl, hblen, hkv]
  have hc1 : ¬ ((((decide ((4 : Int) = -99999) || decide ((1 : Int) = -5)) || decide (base + 48 = -5)) ||
                 decide ((0 : Int) = -5)) = true) := by
    simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
  rw [dite_eq_right hc1, dite_eq_right (by omega), hcv4, dite_eq_right (by decide)]
  have hc2 : ¬ (((decide ((1 : Int) < 1) || decide ((1 : Int) > 4)) || decide (base + 48 = 0)) = true) := by
    simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
  rw [dite_eq_right hc2, dite_eq_right (by decide), hsch_ok]
  have hg0 : arrow_ipc_checked_get_i64_typed [15, 120, 0, 1, 1, 2, 0, 0, 0, 0] 0 = 15 := by
    rw [get_i64_in_bounds _ 0 (by omega) (by decide)]; rfl
  rw [hg0, dite_eq_right (by omega)]; decide

private theorem canonical_schema_msg_valid (buf mt : List Int) (base flags : Int)
    (hb0 : 0 ≤ base) (hmt_len : aI64VecLenTyped mt = 10)
    (hmsg : ∀ r : Nat, r < 120 →
      arrow_ipc_checked_get_u8_typed buf (base + (r : Int)) = v5StreamByte (8 + r)) :
    arrow_ipc_checked_validate_schema_msg_typed buf base (base + 120) flags 16 mt =
      [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] :=
  (canonical_schema_msg_facts buf mt base flags hb0 hmt_len hmsg).2.2

private theorem canonical_batch_body_valid (buf mt : List Int) (base flags : Int)
    (hb0 : 0 ≤ base) (hmt_len : aI64VecLenTyped mt = 10)
    (hm0 : aI64VecRefTyped mt 0 = 0) (hm3 : aI64VecRefTyped mt 3 = 1)
    (hm7 : aI64VecRefTyped mt 7 = 0) (hm9 : aI64VecRefTyped mt 9 = 0)
    (hrows : arrow_ipc_checked_fb_get_u60_typed buf base (base + 144) (base + 56) 0 0 = 4)
    (hnv : arrow_ipc_checked_fb_ref_target_typed buf base (base + 144) (base + 56) 1 = base + 84)
    (hbv : arrow_ipc_checked_fb_ref_target_typed buf base (base + 144) (base + 56) 2 = base + 108)
    (hvbcv : arrow_ipc_checked_fb_ref_target_typed buf base (base + 144) (base + 56) 4 = 0)
    (hcomp : arrow_ipc_checked_validate_compression_typed buf base (base + 144) (base + 56) flags = 0)
    (hncnt : arrow_ipc_checked_fb_vector_len_typed buf base (base + 144) (base + 84) 16 8 = 1)
    (hbcnt : arrow_ipc_checked_fb_vector_len_typed buf base (base + 144) (base + 108) 16 8 = 2)
    (hnloop : arrow_ipc_checked_validate_nodes_loop_typed buf (base + 88) 0 1 4 true 1 (by omega) = 0)
    (hbloop : arrow_ipc_checked_validate_buffers_loop_typed buf (base + 112) 8 0 2 2 (by omega) = 0) :
    arrow_ipc_checked_validate_record_batch_typed buf base (base + 144) (base + 56)
      8 flags 100 16 false 1 2 0 0 0 mt =
      arrow_ipc_checked_put_i64_typed
        (arrow_ipc_checked_put_i64_typed (arrow_ipc_checked_put_i64_typed mt 0 1) 9 2) 7 4 := by
  have hg0 : arrow_ipc_checked_get_i64_typed mt 0 = 0 := by
    rw [get_i64_in_bounds mt 0 (by omega) (by omega), hm0]
  have hg3 : arrow_ipc_checked_get_i64_typed mt 3 = 1 := by
    rw [get_i64_in_bounds mt 3 (by omega) (by omega), hm3]
  have hg7 : arrow_ipc_checked_get_i64_typed mt 7 = 0 := by
    rw [get_i64_in_bounds mt 7 (by omega) (by omega), hm7]
  have hg9 : arrow_ipc_checked_get_i64_typed mt 9 = 0 := by
    rw [get_i64_in_bounds mt 9 (by omega) (by omega), hm9]
  unfold arrow_ipc_checked_validate_record_batch_typed; dsimp only
  have hc1 : ¬ ((((decide ((4 : Int) = -5) || decide (base + 84 = -5)) || decide (base + 108 = -5)) ||
                 decide ((0 : Int) = -5)) = true) := by
    simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
  have hmb : arrow_ipc_checked_max_buffers_cap_typed 16 = 48 := by decide
  have hbm : arrow_ipc_checked_batch_buffers_match_p_typed 2 2 0 0 = true := by decide
  have hflat : ((!false) && decide ((1 : Int) = 1)) = true := by decide
  simp only [hrows, hnv, hbv, hvbcv, hcomp, hg7, hg0, hg9, hg3, hc1,
             show ¬ ((4 : Int) < 0) by omega, show ¬ (((!false) && !decide (aFxAndInt 0 0 = 0)) = true) by decide,
             show ¬ (((!false) && decide ((4 : Int) > 100 - 0)) = true) by decide,
             show ¬ ((false && decide ((4 : Int) > 100)) = true) by decide,
             show ¬ (base + 84 = 0) by omega, hncnt,
             show ¬ (base + 108 = 0) by omega, hbcnt,
             hmb, show ¬ (((decide ((1 : Int) < 0) || decide ((2 : Int) < 0)) || decide ((0 : Int) < 0)) = true) by decide,
             show ¬ ((decide ((1 : Int) > 16 - 0) || decide ((2 : Int) > 48 - 0)) = true) by decide,
             show ¬ (((!false) && !decide ((1 : Int) = 1)) = true) by decide,
             show ¬ ((false && decide ((1 : Int) < 1)) = true) by decide,
             show ((0 : Int) ≤ 0) by omega, show ¬ ((0 : Int) < 0) by omega,
             show ¬ ((if _h : (!false) = true then !arrow_ipc_checked_batch_buffers_match_p_typed 2 2 0 0 else false) = true) by
               simp only [Bool.not_false, ↓reduceDIte, hbm, Bool.not_true, Bool.false_eq_true, not_false_eq_true],
             hflat, show ¬ ((1 : Int) ≤ 0) by omega, show base + 84 + 4 = base + 88 by omega, hnloop,
             show ¬ ((2 : Int) ≤ 0) by omega, show base + 108 + 4 = base + 112 by omega, hbloop,
             decide_true, Bool.not_true, Bool.not_false, Bool.true_and, Bool.false_eq_true,
             show ¬ ((decide ((1 : Int) < 0) || decide ((2 : Int) < 0) || decide False) = true) by decide,
             show ¬ ((false : Bool) = true) by decide, ↓reduceDIte, Int.zero_add]
  simp only [hbm, show aFxAndInt 0 0 = 0 by decide, show ¬ ((4 : Int) > 100 - 0) by omega,
             decide_true, decide_false, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]

/-- Reusable RecordBatch Message validation proof for any buffer carrying the canonical 144-byte
    RecordBatch FlatBuffer (`pay_len = 4, padded = 8`) at `[base .. base + 144)`. -/
private theorem canonical_batch_valid (buf mt : List Int) (base flags : Int)
    (hb0 : 0 ≤ base) (hmt_len : aI64VecLenTyped mt = 10)
    (hm0 : aI64VecRefTyped mt 0 = 0) (hm3 : aI64VecRefTyped mt 3 = 1)
    (hm7 : aI64VecRefTyped mt 7 = 0) (hm9 : aI64VecRefTyped mt 9 = 0)
    (hmsg : ∀ r : Nat, r < 144 →
      arrow_ipc_checked_get_u8_typed buf (base + (r : Int)) = v5StreamByte (136 + r)) :
    arrow_ipc_checked_fb_root_typed buf base (base + 144) = base + 16 ∧
    arrow_ipc_checked_fb_get_i16_typed buf base (base + 144) (base + 16) 0 0 = 4 ∧
    arrow_ipc_checked_fb_get_u8_typed buf base (base + 144) (base + 16) 1 0 = 3 ∧
    arrow_ipc_checked_fb_subtable_typed buf base (base + 144) (base + 16) 2 = base + 56 ∧
    arrow_ipc_checked_fb_get_u60_typed buf base (base + 144) (base + 16) 3 0 = 8 ∧
    arrow_ipc_checked_validate_kv_vec_typed buf base (base + 144) (base + 16) 4 (base + 144 - base) = base + 144 - base ∧
    arrow_ipc_checked_validate_record_batch_typed buf base (base + 144) (base + 56)
      8 flags 100 16 false 1 2 0 0 0 mt =
      arrow_ipc_checked_put_i64_typed
        (arrow_ipc_checked_put_i64_typed (arrow_ipc_checked_put_i64_typed mt 0 1) 9 2) 7 4 ∧
    arrow_ipc_checked_fb_ref_target_typed buf base (base + 144) (base + 56) 1 = base + 84 ∧
    arrow_ipc_checked_fb_ref_target_typed buf base (base + 144) (base + 56) 2 = base + 108 ∧
    arrow_ipc_checked_fb_ref_target_typed buf base (base + 144) (base + 56) 4 = 0 ∧
    arrow_ipc_checked_fb_get_u60_typed buf base (base + 144) (base + 56) 0 0 = 4 ∧
    arrow_ipc_checked_fb_subtable_typed buf base (base + 144) (base + 56) 3 = 0 ∧
    arrow_ipc_checked_get_le32_typed buf (base + 84) = 1 ∧
    arrow_ipc_checked_get_le32_typed buf (base + 108) = 2 ∧
    arrow_ipc_checked_get_le_u60_typed buf (base + 88) = 4 ∧
    arrow_ipc_checked_get_le_u60_typed buf (base + 96) = 0 ∧
    arrow_ipc_checked_get_le_u60_typed buf (base + 136) = 4 := by
  have hg : ∀ k : Int, 0 ≤ k → k < 144 →
      arrow_ipc_checked_get_u8_typed buf (base + k) = v5StreamByte (136 + k.toNat) := by
    intro k hk0 hk1; have h := hmsg k.toNat (by omega)
    rwa [show base + (k.toNat : Int) = base + k by omega] at h
  have h16 : ∀ k : Int, 0 ≤ k → k + 1 < 144 →
      arrow_ipc_checked_get_le16_typed buf (base + k) =
        v5StreamByte (136 + k.toNat) + v5StreamByte (136 + (k + 1).toNat) * 256 := fun k h0 h1 =>
    byte_le16_eval buf (base + k) _ _ (hg k h0 (by omega))
      (by rw [show base + k + 1 = base + (k + 1) by omega]; exact hg (k + 1) (by omega) h1)
  have h32 : ∀ k : Int, 0 ≤ k → k + 3 < 144 →
      arrow_ipc_checked_get_le32_typed buf (base + k) =
        (v5StreamByte (136 + k.toNat) + v5StreamByte (136 + (k + 1).toNat) * 256) +
        (v5StreamByte (136 + (k + 2).toNat) * 65536 + v5StreamByte (136 + (k + 3).toNat) * 16777216) := fun k h0 h1 =>
    byte_le32_eval buf (base + k) _ _ _ _ (hg k h0 (by omega))
      (by rw [show base + k + 1 = base + (k + 1) by omega]; exact hg (k + 1) (by omega) (by omega))
      (by rw [show base + k + 2 = base + (k + 2) by omega]; exact hg (k + 2) (by omega) (by omega))
      (by rw [show base + k + 3 = base + (k + 3) by omega]; exact hg (k + 3) (by omega) h1)
  have hmt_soff : arrow_ipc_checked_get_le_i32_typed buf (base + 16) = 12 :=
    byte_le_i32_small buf (base + 16) 12 (h32 16 (by omega) (by omega)) (by omega)
  have hmt_vl : arrow_ipc_checked_get_le16_typed buf (base + 16 - 12) = 12 := by
    rw [show base + 16 - 12 = base + 4 by omega]; exact h16 4 (by omega) (by omega)
  have hmt_tl : arrow_ipc_checked_get_le16_typed buf (base + 16 - 12 + 2) = 24 := by
    rw [show base + 16 - 12 + 2 = base + 6 by omega]; exact h16 6 (by omega) (by omega)
  have hroot : arrow_ipc_checked_fb_root_typed buf base (base + 144) = base + 16 := by
    unfold arrow_ipc_checked_fb_root_typed; dsimp only
    have hu : arrow_ipc_checked_get_le32_typed buf base = 16 := by
      rw [show base = base + 0 by omega]; exact h32 0 (by omega) (by omega)
    rw [dite_eq_right (by omega), hu, dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
    exact fb_verify_table_eval buf base (base + 144) (base + 16) 12 12 24 (by omega) (by omega) (by omega)
      hmt_soff (by omega) (by omega) (by omega) hmt_vl hmt_tl (by omega) (by omega) (by omega)
      (by omega) (by omega) (by omega)
  have hmf0 : arrow_ipc_checked_fb_field_off_typed buf base (base + 144) (base + 16) 0 2 = base + 20 := by
    rw [show base + 20 = base + 16 + 4 by omega]
    exact fb_field_off_eval buf base (base + 144) (base + 16) 0 2 12 12 24 4 hmt_soff hmt_vl hmt_tl
      (by rw [show base + 16 - 12 + (4 + 0 * 2) = base + 8 by omega]; exact h16 8 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by omega) (by simp only [show ¬ ((2 : Int) > 8) by omega, ↓reduceIte]; omega))
  have hmf1 : arrow_ipc_checked_fb_field_off_typed buf base (base + 144) (base + 16) 1 1 = base + 22 := by
    rw [show base + 22 = base + 16 + 6 by omega]
    exact fb_field_off_eval buf base (base + 144) (base + 16) 1 1 12 12 24 6 hmt_soff hmt_vl hmt_tl
      (by rw [show base + 16 - 12 + (4 + 1 * 2) = base + 10 by omega]; exact h16 10 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by omega) (by simp only [show ¬ ((1 : Int) > 8) by omega, ↓reduceIte]; omega))
  have hmf2 : arrow_ipc_checked_fb_field_off_typed buf base (base + 144) (base + 16) 2 4 = base + 24 := by
    rw [show base + 24 = base + 16 + 8 by omega]
    exact fb_field_off_eval buf base (base + 144) (base + 16) 2 4 12 12 24 8 hmt_soff hmt_vl hmt_tl
      (by rw [show base + 16 - 12 + (4 + 2 * 2) = base + 12 by omega]; exact h16 12 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by omega) (by simp only [show ¬ ((4 : Int) > 8) by omega, ↓reduceIte]; omega))
  have hmf3 : arrow_ipc_checked_fb_field_off_typed buf base (base + 144) (base + 16) 3 8 = base + 32 := by
    rw [show base + 32 = base + 16 + 16 by omega]
    exact fb_field_off_eval buf base (base + 144) (base + 16) 3 8 12 12 24 16 hmt_soff hmt_vl hmt_tl
      (by rw [show base + 16 - 12 + (4 + 3 * 2) = base + 14 by omega]; exact h16 14 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by omega) (by simp only [show ¬ ((8 : Int) > 8) by omega, ↓reduceIte]; omega))
  have hmf4 : arrow_ipc_checked_fb_field_off_typed buf base (base + 144) (base + 16) 4 4 = 0 :=
    fb_field_off_past_vt buf base (base + 144) (base + 16) 4 4 12 12 hmt_soff hmt_vl (by omega)
  have hmver : arrow_ipc_checked_fb_get_i16_typed buf base (base + 144) (base + 16) 0 0 = 4 :=
    fb_get_i16_eval buf base (base + 144) (base + 16) 0 0 (base + 20) 4 hmf0 (by omega) (h16 20 (by omega) (by omega)) (by omega)
  have hhtype : arrow_ipc_checked_fb_get_u8_typed buf base (base + 144) (base + 16) 1 0 = 3 :=
    fb_get_u8_eval buf base (base + 144) (base + 16) 1 0 (base + 22) 3 hmf1 (by omega) (hg 22 (by omega) (by omega))
  have hrb_soff : arrow_ipc_checked_get_le_i32_typed buf (base + 56) = 16 :=
    byte_le_i32_small buf (base + 56) 16 (h32 56 (by omega) (by omega)) (by omega)
  have hrb_vl : arrow_ipc_checked_get_le16_typed buf (base + 56 - 16) = 10 := by
    rw [show base + 56 - 16 = base + 40 by omega]; exact h16 40 (by omega) (by omega)
  have hrb_tl : arrow_ipc_checked_get_le16_typed buf (base + 56 - 16 + 2) = 24 := by
    rw [show base + 56 - 16 + 2 = base + 42 by omega]; exact h16 42 (by omega) (by omega)
  have hhtbl : arrow_ipc_checked_fb_subtable_typed buf base (base + 144) (base + 16) 2 = base + 56 := by
    have href : arrow_ipc_checked_fb_ref_target_typed buf base (base + 144) (base + 16) 2 = base + 56 := by
      rw [show base + 56 = base + 24 + 32 by omega]
      exact fb_ref_target_eval buf base (base + 144) (base + 16) 2 (base + 24) 32 hmf2 (by omega)
        (h32 24 (by omega) (by omega)) (by omega) (by omega)
    unfold arrow_ipc_checked_fb_subtable_typed; dsimp only; rw [href]
    simp only [show ¬ (base + 56 ≤ 0) by omega, ↓reduceDIte]
    exact fb_verify_table_eval buf base (base + 144) (base + 56) 16 10 24 (by omega) (by omega) (by omega)
      hrb_soff (by omega) (by omega) (by omega) hrb_vl hrb_tl (by omega) (by omega) (by omega)
      (by omega) (by omega) (by omega)
  have hblen : arrow_ipc_checked_fb_get_u60_typed buf base (base + 144) (base + 16) 3 0 = 8 :=
    fb_get_u60_eval buf base (base + 144) (base + 16) 3 0 (base + 32) 8 hmf3 (by omega)
      (byte_le_u60_small buf (base + 32) 8 (h32 32 (by omega) (by omega))
        (by rw [show base + 32 + 4 = base + 36 by omega]; exact h32 36 (by omega) (by omega))) (by omega)
  have hkv : arrow_ipc_checked_validate_kv_vec_typed buf base (base + 144) (base + 16) 4 (base + 144 - base) = base + 144 - base :=
    validate_kv_vec_zero buf base (base + 144) (base + 16) 4 (base + 144 - base) hmf4
  have hrbf0 : arrow_ipc_checked_fb_field_off_typed buf base (base + 144) (base + 56) 0 8 = base + 64 := by
    rw [show base + 64 = base + 56 + 8 by omega]
    exact fb_field_off_eval buf base (base + 144) (base + 56) 0 8 16 10 24 8 hrb_soff hrb_vl hrb_tl
      (by rw [show base + 56 - 16 + (4 + 0 * 2) = base + 44 by omega]; exact h16 44 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by omega) (by simp only [show ¬ ((8 : Int) > 8) by omega, ↓reduceIte]; omega))
  have hrbf1 : arrow_ipc_checked_fb_field_off_typed buf base (base + 144) (base + 56) 1 4 = base + 72 := by
    rw [show base + 72 = base + 56 + 16 by omega]
    exact fb_field_off_eval buf base (base + 144) (base + 56) 1 4 16 10 24 16 hrb_soff hrb_vl hrb_tl
      (by rw [show base + 56 - 16 + (4 + 1 * 2) = base + 46 by omega]; exact h16 46 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by omega) (by simp only [show ¬ ((4 : Int) > 8) by omega, ↓reduceIte]; omega))
  have hrbf2 : arrow_ipc_checked_fb_field_off_typed buf base (base + 144) (base + 56) 2 4 = base + 76 := by
    rw [show base + 76 = base + 56 + 20 by omega]
    exact fb_field_off_eval buf base (base + 144) (base + 56) 2 4 16 10 24 20 hrb_soff hrb_vl hrb_tl
      (by rw [show base + 56 - 16 + (4 + 2 * 2) = base + 48 by omega]; exact h16 48 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by omega) (by simp only [show ¬ ((4 : Int) > 8) by omega, ↓reduceIte]; omega))
  have hrbf3 : arrow_ipc_checked_fb_field_off_typed buf base (base + 144) (base + 56) 3 4 = 0 :=
    fb_field_off_past_vt buf base (base + 144) (base + 56) 3 4 16 10 hrb_soff hrb_vl (by omega)
  have hrbf4 : arrow_ipc_checked_fb_field_off_typed buf base (base + 144) (base + 56) 4 4 = 0 :=
    fb_field_off_past_vt buf base (base + 144) (base + 56) 4 4 16 10 hrb_soff hrb_vl (by omega)
  have hrows : arrow_ipc_checked_fb_get_u60_typed buf base (base + 144) (base + 56) 0 0 = 4 :=
    fb_get_u60_eval buf base (base + 144) (base + 56) 0 0 (base + 64) 4 hrbf0 (by omega)
      (byte_le_u60_small buf (base + 64) 4 (h32 64 (by omega) (by omega))
        (by rw [show base + 64 + 4 = base + 68 by omega]; exact h32 68 (by omega) (by omega))) (by omega)
  have hnv : arrow_ipc_checked_fb_ref_target_typed buf base (base + 144) (base + 56) 1 = base + 84 := by
    rw [show base + 84 = base + 72 + 12 by omega]
    exact fb_ref_target_eval buf base (base + 144) (base + 56) 1 (base + 72) 12 hrbf1 (by omega)
      (h32 72 (by omega) (by omega)) (by omega) (by omega)
  have hbv : arrow_ipc_checked_fb_ref_target_typed buf base (base + 144) (base + 56) 2 = base + 108 := by
    rw [show base + 108 = base + 76 + 32 by omega]
    exact fb_ref_target_eval buf base (base + 144) (base + 56) 2 (base + 76) 32 hrbf2 (by omega)
      (h32 76 (by omega) (by omega)) (by omega) (by omega)
  have hvbcv : arrow_ipc_checked_fb_ref_target_typed buf base (base + 144) (base + 56) 4 = 0 :=
    fb_ref_target_zero buf base (base + 144) (base + 56) 4 hrbf4
  have hcomp : arrow_ipc_checked_validate_compression_typed buf base (base + 144) (base + 56) flags = 0 := by
    unfold arrow_ipc_checked_validate_compression_typed
    rw [fb_subtable_zero buf base (base + 144) (base + 56) 3 hrbf3]; simp
  have hncnt : arrow_ipc_checked_fb_vector_len_typed buf base (base + 144) (base + 84) 16 8 = 1 :=
    fb_vector_len_eval buf base (base + 144) (base + 84) 16 8 1 (by omega) (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by omega) (by omega)) (h32 84 (by omega) (by omega)) (by omega)
  have hbcnt : arrow_ipc_checked_fb_vector_len_typed buf base (base + 144) (base + 108) 16 8 = 2 :=
    fb_vector_len_eval buf base (base + 144) (base + 108) 16 8 2 (by omega) (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by omega) (by omega)) (h32 108 (by omega) (by omega)) (by omega)
  have hn0_len : arrow_ipc_checked_get_le_u60_typed buf (base + 88) = 4 :=
    byte_le_u60_small buf (base + 88) 4 (h32 88 (by omega) (by omega))
      (by rw [show base + 88 + 4 = base + 92 by omega]; exact h32 92 (by omega) (by omega))
  have hn0 : arrow_ipc_checked_validate_struct16_at_typed buf (base + 88) 0 false = 0 := by
    unfold arrow_ipc_checked_validate_struct16_at_typed; dsimp only
    rw [hn0_len, show base + 88 + 8 = base + 96 by omega,
        byte_le_u60_small buf (base + 96) 0 (h32 96 (by omega) (by omega))
          (by rw [show base + 96 + 4 = base + 100 by omega]; exact h32 100 (by omega) (by omega))]
    decide
  have hb0' : arrow_ipc_checked_validate_struct16_at_typed buf (base + 112) 8 true = 0 := by
    unfold arrow_ipc_checked_validate_struct16_at_typed; dsimp only
    rw [byte_le_u60_small buf (base + 112) 0 (h32 112 (by omega) (by omega))
          (by rw [show base + 112 + 4 = base + 116 by omega]; exact h32 116 (by omega) (by omega)),
        show base + 112 + 8 = base + 120 by omega,
        byte_le_u60_small buf (base + 120) 0 (h32 120 (by omega) (by omega))
          (by rw [show base + 120 + 4 = base + 124 by omega]; exact h32 124 (by omega) (by omega))]
    decide
  have hb1' : arrow_ipc_checked_validate_struct16_at_typed buf (base + 128) 8 true = 0 := by
    unfold arrow_ipc_checked_validate_struct16_at_typed; dsimp only
    rw [byte_le_u60_small buf (base + 128) 0 (h32 128 (by omega) (by omega))
          (by rw [show base + 128 + 4 = base + 132 by omega]; exact h32 132 (by omega) (by omega)),
        show base + 128 + 8 = base + 136 by omega,
        byte_le_u60_small buf (base + 136) 4 (h32 136 (by omega) (by omega))
          (by rw [show base + 136 + 4 = base + 140 by omega]; exact h32 140 (by omega) (by omega))]
    decide
  have hnloop : arrow_ipc_checked_validate_nodes_loop_typed buf (base + 88) 0 1 4 true 1 (by omega) = 0 := by
    rw [arrow_ipc_checked_validate_nodes_loop_typed]
    simp only [show ¬ ((0 : Int) ≥ 1) by omega, show ¬ ((1 : Int) ≤ 0) by omega, ↓reduceDIte,
               show base + 88 + 0 * 16 = base + 88 by omega, hn0, hn0_len,
               show ¬ ((0 : Int) < 0) by omega, Bool.or_true, decide_true, Bool.not_true,
               Bool.false_eq_true, not_false_eq_true]
    rw [arrow_ipc_checked_validate_nodes_loop_typed]
    simp only [show (0 + 1 : Int) ≥ 1 by omega, ↓reduceDIte]
  have hbloop : arrow_ipc_checked_validate_buffers_loop_typed buf (base + 112) 8 0 2 2 (by omega) = 0 := by
    rw [arrow_ipc_checked_validate_buffers_loop_typed]
    simp only [show ¬ ((0 : Int) ≥ 2) by omega, show ¬ ((2 : Int) ≤ 0) by omega, ↓reduceDIte,
               show base + 112 + 0 * 16 = base + 112 by omega, hb0', show ¬ ((0 : Int) < 0) by omega]
    rw [arrow_ipc_checked_validate_buffers_loop_typed]
    simp only [show ¬ ((0 + 1 : Int) ≥ 2) by omega, show ¬ ((2 - 1 : Int) ≤ 0) by omega, ↓reduceDIte,
               show base + 112 + (0 + 1) * 16 = base + 128 by omega, hb1', show ¬ ((0 : Int) < 0) by omega]
    rw [arrow_ipc_checked_validate_buffers_loop_typed]
    simp only [show (0 + 1 + 1 : Int) ≥ 2 by omega, ↓reduceDIte]
  exact ⟨hroot, hmver, hhtype, hhtbl, hblen, hkv,
    canonical_batch_body_valid buf mt base flags hb0 hmt_len hm0 hm3 hm7 hm9
      hrows hnv hbv hvbcv hcomp hncnt hbcnt hnloop hbloop,
    hnv, hbv, hvbcv, hrows, fb_subtable_zero buf base (base + 144) (base + 56) 3 hrbf3,
    h32 84 (by omega) (by omega), h32 108 (by omega) (by omega), hn0_len,
    byte_le_u60_small buf (base + 96) 0 (h32 96 (by omega) (by omega))
      (by rw [show base + 96 + 4 = base + 100 by omega]; exact h32 100 (by omega) (by omega)),
    byte_le_u60_small buf (base + 136) 4 (h32 136 (by omega) (by omega))
      (by rw [show base + 136 + 4 = base + 140 by omega]; exact h32 140 (by omega) (by omega))⟩

/-- The second pass follows the same byte slice as the structural proof. In particular,
    the sole node has no nulls and four bytes suffice for its four UInt8 values. -/
private theorem canonical_layout (buf : List Int) (pos mode size : Int) (hp : 0 ≤ pos) (hm : 0 ≤ mode)
    (h : ∀ m : Nat, m < 296 → arrow_ipc_checked_get_u8_typed buf (pos + (m : Int)) = v5StreamByte m) :
    arrow_ipc_checked_finish_layout_typed buf (pos + 8) (pos + 128) (pos + 296) 0
      [mode, 4, 0, 1, 2, 1, 0, 4, 8, size] = [mode, 4, 0, 1, 2, 1, 0, 4, 8, size] := by
  let s := pos + 8
  let b := pos + 136
  let m := [mode, 4, 0, 1, 2, 1, 0, 4, 8, size]
  let z : List Int := [0, 0, 0, 1, 2, 1, 0, 4, 8, size]
  have hs : ∀ r : Nat, r < 80 → arrow_ipc_checked_get_u8_typed buf (s + 40 + (r : Int)) = v5StreamByte (48 + r) := by
    intro r hr; have hx := h (48 + r) (by omega)
    rwa [show pos + ((48 + r : Nat) : Int) = s + 40 + (r : Int) by omega] at hx
  obtain ⟨⟨heu, htt, hty, hdict, hcv, hbw, _⟩, _⟩ := canonical_field0_head_valid buf _ s (s + 120) 16 120
    (by omega) (by omega) (by omega) (by omega) rfl hs
  have hfv := (canonical_schema_valid buf m s (s + 120) 30 (by omega) (by omega) rfl hs).1
  obtain ⟨hsroot, hst, _⟩ := canonical_schema_msg_facts buf m s 30 (by omega) rfl (fun r hr => by
    have hx := h (8 + r) (by omega)
    rwa [show pos + ((8 + r : Nat) : Int) = s + (r : Int) by omega] at hx)
  obtain ⟨hroot, hversion, htag, ht, _, _, _, hnv, hbv, hvv, hrows, hct, hn, hb, hlen, hnull, hbytes⟩ :=
    canonical_batch_valid buf [0, 4, 0, 1, 2, 1, 0, 0, 8, 0] b 30 (by omega) (by decide) (by decide)
      (by decide) (by decide) (by decide) (fun r hr => by
        have hx := h (136 + r) (by omega)
        rwa [show pos + ((136 + r : Nat) : Int) = b + (r : Int) by omega] at hx)
  have hpre : arrow_ipc_checked_parse_stream_prefix_typed buf (s + 120) (pos + 296) 0 (pos + 296 - (s + 120)) = 289 := by
    have hw := stream_le32_int buf pos 128 (by omega) (by omega) h
    have hl := stream_le32_int buf pos 132 (by omega) (by omega) h
    unfold arrow_ipc_checked_parse_stream_prefix_typed; dsimp only
    simp only [show s + 120 = pos + 128 by omega, show pos + 128 + 4 = pos + 132 by omega,
               show pos + 296 - (pos + 128) = 168 by omega, hw, hl]; decide
  have hcn : arrow_ipc_checked_count_at_typed buf (b + 84) = 1 := by
    unfold arrow_ipc_checked_count_at_typed; rw [dite_eq_right (by omega), hn]
  have hcb : arrow_ipc_checked_count_at_typed buf (b + 108) = 2 := by
    unfold arrow_ipc_checked_count_at_typed; rw [dite_eq_right (by omega), hb]
  have hphys : arrow_ipc_checked_physical_ok_p_typed buf s (s + 120) 2 (s + 112) 0 (b + 88) (b + 112) false 0 = true := by
    unfold arrow_ipc_checked_physical_ok_p_typed; dsimp only
    have hw : arrow_ipc_checked_fixed_width_typed buf s (s + 120) 2 (s + 112) = 1 := by
      unfold arrow_ipc_checked_fixed_width_typed; rw [dite_eq_left rfl, hbw]; decide
    simp only [show b + 88 + 8 = b + 96 by omega, show b + 112 + 24 = b + 136 by omega,
               hlen, hnull, hw, hbytes, arrow_ipc_checked_storage_bytes_typed, Bool.true_or,
               ↓reduceDIte, decide_true, Bool.not_true, Bool.false_eq_true,
               show (1 : Int) > 0 by omega, show ¬ ((0 : Int) > 0) by omega,
               show ¬ ((2 : Int) = 6) by omega, show ¬ ((2 : Int) = 14) by omega]
    decide
  have hnode : arrow_ipc_checked_layout_node_typed buf s (s + 120) (s + 80) 0 4 true (b + 84) (b + 108) 0 false 0 z =
      [1, 2, 0, 1, 2, 1, 0, 4, 8, size] := by
    unfold arrow_ipc_checked_layout_node_typed; dsimp only
    simp only [show arrow_ipc_checked_get_i64_typed z 0 = 0 by rfl,
               show arrow_ipc_checked_get_i64_typed z 1 = 0 by rfl,
               show arrow_ipc_checked_get_i64_typed z 2 = 0 by rfl,
               show ¬ ((0 : Int) > 0) by omega, htt, hty, hcn, hcb,
               show b + 84 + 4 + 0 * 16 = b + 88 by omega, show b + 108 + 4 + 0 * 16 = b + 112 by omega,
               hlen, hphys, show ¬ ((2 : Int) = 14) by omega,
               show decide (arrow_ipc_checked_type_buf_mode_typed 2 = 1) = false by decide,
               Bool.false_eq_true, ↓reduceDIte]
    rfl
  have hfields : arrow_ipc_checked_layout_fields_typed buf s (s + 120) (s + 64) 1 false 4 true
      (b + 84) (b + 108) 0 false 0 z 1 (by omega) = [1, 2, 0, 1, 2, 1, 0, 4, 8, size] := by
    rw [arrow_ipc_checked_layout_fields_typed, dite_eq_right (by rw [dite_eq_right (by omega), show arrow_ipc_checked_get_i64_typed z 0 = 0 by rfl]; decide), dite_eq_right (by omega)]
    dsimp only
    simp only [heu, show s + 64 + 16 = s + 80 by omega, hdict, hcv, Bool.false_eq_true,
               show ¬ ((0 : Int) > 0) by omega, ↓reduceDIte, hnode]
    rw [arrow_ipc_checked_layout_fields_typed, dite_eq_left (by rw [dite_eq_left (by omega)])]
  have hbatch : arrow_ipc_checked_layout_batch_typed buf s (s + 120) (s + 64) 1 false b (b + 144) (b + 56) false m =
      [1, 2, 0, 1, 2, 1, 0, 4, 8, size] := by
    unfold arrow_ipc_checked_layout_batch_typed; dsimp only
    simp only [hnv, hbv, hvv, hrows, hct, hcn, hcb, show ¬ ((1 : Int) ≤ 0) by omega,
               show ¬ ((0 : Int) > 0) by omega, Bool.false_eq_true, ↓reduceDIte,
               show arrow_ipc_checked_put_i64_typed (arrow_ipc_checked_put_i64_typed
                 (arrow_ipc_checked_put_i64_typed m 0 0) 1 0) 2 0 = z by rfl, hfields,
               show arrow_ipc_checked_count_at_typed buf 0 = 0 by rfl]
    rfl
  have hpass : arrow_ipc_checked_layout_pass_typed buf s (s + 120) (s + 64) 1 0 (s + 120) (pos + 296) m 1 (by omega) =
      [1, 2, 0, 1, 2, 1, 0, 4, 8, size] := by
    rw [arrow_ipc_checked_layout_pass_typed, dite_eq_right (by omega),
        dite_eq_right (show ¬ (arrow_ipc_checked_get_i64_typed m 0 < 0) from Int.not_lt.mpr hm)]
    dsimp only
    simp only [hpre, show (if _h : Int.fmod (289 : Int) 2 = 1 then (8 : Int) else 4) = 8 by decide,
               show arrow_ipc_checked_div_pos_typed 289 2 = 144 by decide, show s + 120 + 8 = b by omega,
               hroot, hversion, htag, ht, decide_true, Bool.and_true,
               show ¬ (b + 56 = 0) by omega, show decide ((0 : Int) > 0) = false by decide,
               show decide ((4 : Int) < 4) = false by decide, ↓reduceDIte, hbatch]
    rw [arrow_ipc_checked_layout_pass_typed, dite_eq_left (by omega)]
  rw [show pos + 128 = s + 120 by omega]
  change arrow_ipc_checked_finish_layout_typed buf s (s + 120) (pos + 296) 0 m = m
  unfold arrow_ipc_checked_finish_layout_typed; dsimp only
  simp only [show arrow_ipc_checked_get_i64_typed m 0 = mode by rfl, Int.not_lt.mpr hm,
             show arrow_ipc_checked_get_i64_typed m 3 = 1 by rfl,
             show arrow_ipc_checked_get_i64_typed m 4 = 2 by rfl,
             show ¬ ((2 : Int) < 1) by omega, show (2 : Int) - 1 = 1 by omega,
             hsroot, hst, hfv, show s + 60 + 4 = s + 64 by omega, ↓reduceDIte, hpass]
  rfl

private theorem v5_stream_valid_of_bytes (buf : List Int) (pos : Int)
    (hp0 : 0 ≤ pos) (hp1 : pos + 296 ≤ aU8VecLenTyped buf)
    (hbytes : ∀ m : Nat, m < 296 → arrow_ipc_checked_get_u8_typed buf (pos + (m : Int)) = v5StreamByte m) :
    let res := arrow_ipc_checked_arrow_validate_into_typed buf pos (pos + 296) 30
                 16 16 100 16 4096 4096 arrow_ipc_checked_arrow_meta_new_typed
    arrow_ipc_checked_arrow_meta_rc_typed res = 0 ∧
    arrow_ipc_checked_arrow_valid_p_typed buf pos (pos + 296) 30 16 16 100 16 4096 4096 = true ∧
    aI64VecRefTyped res 0 = 0 ∧ aI64VecRefTyped res 1 = 4 ∧ aI64VecRefTyped res 2 = 0 ∧
    aI64VecRefTyped res 3 = 1 ∧ aI64VecRefTyped res 4 = 2 ∧ aI64VecRefTyped res 5 = 1 ∧
    aI64VecRefTyped res 6 = 0 ∧ aI64VecRefTyped res 7 = 4 ∧ aI64VecRefTyped res 8 = 8 ∧
    aI64VecRefTyped res 9 = 296 := by
  have hg0 : arrow_ipc_checked_get_u8_typed buf pos = 255 := by
    have := hbytes 0 (by omega); simp only [Int.ofNat_zero, Int.add_zero] at this; exact this
  have hnomag : arrow_ipc_checked_match_arrow1_p_typed buf pos = false := by
    unfold arrow_ipc_checked_match_arrow1_p_typed; rw [hg0]
    simp only [show ¬ ((255 : Int) = 65) by omega, ↓reduceDIte]
  have hcb : arrow_ipc_checked_check_bounds_typed (aU8VecLenTyped buf) pos (pos + 296) = true := by
    unfold arrow_ipc_checked_check_bounds_typed
    have hln := u8Len_nonneg buf; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  have hpre1 : arrow_ipc_checked_parse_stream_prefix_typed buf pos (pos + 296) 30 4096 = 241 := by
    have hw : arrow_ipc_checked_get_le32_typed buf pos = 4294967295 := by
      rw [show pos = pos + 0 by omega]; exact stream_le32_int buf pos 0 (by omega) (by omega) hbytes
    have hml : arrow_ipc_checked_get_le32_typed buf (pos + 4) = 120 :=
      stream_le32_int buf pos 4 (by omega) (by omega) hbytes
    unfold arrow_ipc_checked_parse_stream_prefix_typed; dsimp only
    simp only [show pos + 296 - pos = 296 by omega, hw, hml]; decide
  have hpre2 : arrow_ipc_checked_parse_stream_prefix_typed buf (pos + 128) (pos + 296) 30 4096 = 289 := by
    have hw : arrow_ipc_checked_get_le32_typed buf (pos + 128) = 4294967295 :=
      stream_le32_int buf pos 128 (by omega) (by omega) hbytes
    have hml : arrow_ipc_checked_get_le32_typed buf (pos + 128 + 4) = 144 := by
      rw [show pos + 128 + 4 = pos + 132 by omega]; exact stream_le32_int buf pos 132 (by omega) (by omega) hbytes
    unfold arrow_ipc_checked_parse_stream_prefix_typed; dsimp only
    simp only [show pos + 296 - (pos + 128) = 168 by omega, hw, hml]; decide
  have hpre3 : arrow_ipc_checked_parse_stream_prefix_typed buf (pos + 288) (pos + 296) 30 4096 = 1 := by
    have hw : arrow_ipc_checked_get_le32_typed buf (pos + 288) = 4294967295 :=
      stream_le32_int buf pos 288 (by omega) (by omega) hbytes
    have hml : arrow_ipc_checked_get_le32_typed buf (pos + 288 + 4) = 0 := by
      rw [show pos + 288 + 4 = pos + 292 by omega]; exact stream_le32_int buf pos 292 (by omega) (by omega) hbytes
    unfold arrow_ipc_checked_parse_stream_prefix_typed; dsimp only
    simp only [show pos + 296 - (pos + 288) = 8 by omega, hw, hml]; decide
  have hsch1 : arrow_ipc_checked_validate_schema_msg_typed buf (pos + 8) (pos + 128) 30 16
      arrow_ipc_checked_arrow_meta_new_typed = [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] := by
    rw [show pos + 128 = pos + 8 + 120 by omega]
    exact canonical_schema_msg_valid buf _ (pos + 8) 30 (by omega) (by decide) (fun r hr => by
      have hm := hbytes (8 + r) (by omega)
      rwa [show pos + ((8 + r : Nat) : Int) = pos + 8 + (r : Int) by omega] at hm)
  have hstep2 : arrow_ipc_checked_step_stream_msg_typed buf (pos + 136) (pos + 280) 30 100 16 4096 16
      1 2 0 0 0 [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] = [1, 4, 0, 1, 2, 1, 0, 4, 8, 2] := by
    have hcbv := canonical_batch_valid buf [0, 4, 0, 1, 2, 1, 0, 0, 8, 0] (pos + 136) 30
      (by omega) (by decide) (by decide) (by decide) (by decide) (by decide) (fun r hr => by
        have hm := hbytes (136 + r) (by omega)
        rwa [show pos + ((136 + r : Nat) : Int) = pos + 136 + (r : Int) by omega] at hm)
    rcases hcbv with ⟨hroot, hmver, hhtype, hhtbl, hblen, hkv, hrb, _⟩
    have h280 : pos + 136 + 144 = pos + 280 := by omega
    rw [h280] at hroot hmver hhtype hhtbl hblen hkv hrb
    unfold arrow_ipc_checked_step_stream_msg_typed; dsimp only
    rw [hroot, dite_eq_right (by omega), hmver, hhtype, hhtbl, hblen, hkv]
    have hc1 : ¬ ((((decide ((4 : Int) = -99999) || decide ((3 : Int) = -5)) ||
                   decide (pos + 136 + 56 = -5)) || decide ((8 : Int) = -5)) = true) := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    have hcv4 : arrow_ipc_checked_check_version_typed 4 30 = 0 := by decide
    have hc2 : ¬ (((decide ((3 : Int) < 1) || decide ((3 : Int) > 4)) || decide (pos + 136 + 56 = 0)) = true) := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    have hm1 : arrow_ipc_checked_put_i64_typed
        (arrow_ipc_checked_put_i64_typed
          (arrow_ipc_checked_put_i64_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 4 (1 + 1))
          5 (0 + 1)) 8 (0 + 8) = [0, 4, 0, 1, 2, 1, 0, 0, 8, 0] := by decide
    rw [dite_eq_right hc1, dite_eq_right (by omega), hcv4, dite_eq_right (by decide),
        dite_eq_right hc2, dite_eq_right (by decide), dite_eq_right (by decide),
        dite_eq_right (by decide), dite_eq_right (by decide), dite_eq_left (rfl : (3 : Int) = 3)]
    have hg4 : arrow_ipc_checked_get_i64_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 4 = 1 := by decide
    have hg5 : arrow_ipc_checked_get_i64_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 5 = 0 := by decide
    have hg8 : arrow_ipc_checked_get_i64_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 8 = 0 := by decide
    rw [hg4, hg5, hg8, hm1, hrb]; decide
  have hsd2 : arrow_ipc_checked_msg_seen_dmask_typed buf (pos + 136) (pos + 280) 0 = 0 := by
    have hcbv := canonical_batch_valid buf [0, 4, 0, 1, 2, 1, 0, 0, 8, 0] (pos + 136) 30
      (by omega) (by decide) (by decide) (by decide) (by decide) (by decide) (fun r hr => by
        have hm := hbytes (136 + r) (by omega)
        rwa [show pos + ((136 + r : Nat) : Int) = pos + 136 + (r : Int) by omega] at hm)
    rcases hcbv with ⟨hroot, _, hhtype, _, _, _, _⟩
    rw [show pos + 136 + 144 = pos + 280 by omega] at hroot hhtype
    unfold arrow_ipc_checked_msg_seen_dmask_typed; dsimp only
    simp only [hroot, show ¬ (pos + 136 + 16 < 0) by omega, hhtype, show ¬ ((3 : Int) = 2) by omega, ↓reduceDIte]
  have hloop3 : arrow_ipc_checked_scan_stream_loop_typed buf pos (pos + 288) (pos + 296) 30 16 100 16
      4096 4096 1 2 0 0 0 [1, 4, 0, 1, 2, 1, 0, 4, 8, 2] 167 (by omega) =
      [0, 4, 0, 1, 2, 1, 0, 4, 8, 296] := by
    rw [arrow_ipc_checked_scan_stream_loop_typed]
    rw [dite_eq_right (by omega), dite_eq_right (by omega), hpre3, dite_eq_right (by omega)]
    have hp8 : (if _h : Int.fmod (1 : Int) 2 = 1 then (8 : Int) else 4) = 8 := by decide
    have hml0 : arrow_ipc_checked_div_pos_typed 1 2 = 0 := by decide
    dsimp only; rw [hp8, hml0, dite_eq_left (rfl : (0 : Int) = 0),
        show pos + 288 + 8 - pos = 296 by omega]; decide
  have hloop2 : arrow_ipc_checked_scan_stream_loop_typed buf pos (pos + 128) (pos + 296) 30 16 100 16
      4096 4096 1 2 0 0 0 [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 168 (by omega) =
      [0, 4, 0, 1, 2, 1, 0, 4, 8, 296] := by
    rw [arrow_ipc_checked_scan_stream_loop_typed]
    rw [dite_eq_right (by omega), dite_eq_right (by omega), hpre2, dite_eq_right (by omega)]
    have hp8 : (if _h : Int.fmod (289 : Int) 2 = 1 then (8 : Int) else 4) = 8 := by decide
    have hml144 : arrow_ipc_checked_div_pos_typed 289 2 = 144 := by decide
    dsimp only; rw [hp8, hml144, dite_eq_right (by omega), dite_eq_right (by decide)]
    simp only [show pos + 128 + 8 = pos + 136 by omega, show pos + 136 + 144 = pos + 280 by omega,
        show pos + 296 - (pos + 280) = 16 by omega, hstep2,
        show ¬ (arrow_ipc_checked_get_i64_typed [1, 4, 0, 1, 2, 1, 0, 4, 8, 2] 0 < 0) by decide,
        show arrow_ipc_checked_get_i64_typed [1, 4, 0, 1, 2, 1, 0, 4, 8, 2] 8 -
             arrow_ipc_checked_get_i64_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 8 = 8 by decide,
        show pos + 280 + 8 = pos + 288 by omega, hsd2, show (168 : Int) - 1 = 167 by omega, ↓reduceDIte]
    exact hloop3
  have hfinal : arrow_ipc_checked_arrow_validate_into_typed buf pos (pos + 296) 30
      16 16 100 16 4096 4096 arrow_ipc_checked_arrow_meta_new_typed =
      [0, 4, 0, 1, 2, 1, 0, 4, 8, 296] := by
    unfold arrow_ipc_checked_arrow_validate_into_typed; dsimp only
    rw [dite_eq_right (by decide),
        dite_eq_right (by simp only [hcb, Bool.not_true, ↓reduceDIte]; decide),
        dite_eq_right (by omega),
        dite_eq_right (by rw [dite_eq_left (by omega), hnomag]; decide),
        dite_eq_right (by decide)]
    have hp8 : (if _h : Int.fmod (241 : Int) 2 = 1 then (8 : Int) else 4) = 8 := by decide
    have hml120 : arrow_ipc_checked_div_pos_typed 241 2 = 120 := by decide
    have hmw : arrow_ipc_checked_meta_write_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 0 4 0 1 1 0 0 0 0 0 =
        [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] := by decide
    simp only [hpre1, show ¬ ((241 : Int) < 0) by omega, hp8, hml120,
               show ¬ ((120 : Int) = 0) by omega, hsch1,
               show ¬ (arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 0 < 0) by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 1 = 4 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 2 = 0 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 3 = 1 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 4 = 1 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 5 = 2 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 6 = 0 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 7 = 0 by decide,
               show pos + 8 + 120 = pos + 128 by omega,
               show pos + 296 - (pos + 128) = 168 by omega,
               hmw, show ¬ ((168 : Int) < 0) by omega, ↓reduceDIte]
    rw [hloop2]
    exact canonical_layout buf pos 0 296 hp0 (by omega) hbytes
  dsimp only
  unfold arrow_ipc_checked_arrow_valid_p_typed arrow_ipc_checked_arrow_validate_typed
  rw [hfinal]
  refine ⟨by decide, by decide, by decide, by decide, by decide, by decide,
          by decide, by decide, by decide, by decide, by decide, by decide⟩

/-- Theorem 24 (Concrete Witness 1): Valid Arrow IPC V5 Stream (`Schema` + `RecordBatch` + EOS)
    validated end-to-end through `arrow-validate-into` and `arrow-valid?` under strict flags `30`,
    returning `rc = 0`, `arrow-valid? = true`, and exact 10-slot metadata `[0,4,0,1,2,1,0,4,8,296]`. -/
theorem witness_valid_v5_stream_end_to_end :
    let res := arrow_ipc_checked_arrow_validate_into_typed witnessV5StreamBuf 0 296 30
                 16 16 100 16 4096 4096 arrow_ipc_checked_arrow_meta_new_typed
    arrow_ipc_checked_arrow_meta_rc_typed res = 0 ∧
    arrow_ipc_checked_arrow_valid_p_typed witnessV5StreamBuf 0 296 30 16 16 100 16 4096 4096 = true ∧
    aI64VecRefTyped res 0 = 0 ∧ aI64VecRefTyped res 1 = 4 ∧ aI64VecRefTyped res 2 = 0 ∧
    aI64VecRefTyped res 3 = 1 ∧ aI64VecRefTyped res 4 = 2 ∧ aI64VecRefTyped res 5 = 1 ∧
    aI64VecRefTyped res 6 = 0 ∧ aI64VecRefTyped res 7 = 4 ∧ aI64VecRefTyped res 8 = 8 ∧
    aI64VecRefTyped res 9 = 296 := by
  have h := v5_stream_valid_of_bytes witnessV5StreamBuf 0 (by omega)
    (by unfold witnessV5StreamBuf; rw [sparseBuf_len]; omega)
    (fun m hm => by
      simp only [Int.zero_add]
      have hr := v5StreamByte_range m
      exact sparseBuf_get 296 v5StreamByte (m : Int) (by omega) (by omega) hr.1 hr.2)
  have heos : arrow_ipc_checked_scan_stream_loop_typed witnessV5StreamBuf 0 288 296 30 16 100 16
      4096 4096 1 2 0 0 0 [1, 4, 0, 1, 2, 1, 0, 4, 8, 2] 167 (by omega) =
      [0, 4, 0, 1, 2, 1, 0, 4, 8, 296] := by
    have hg : ∀ k : Int, 0 ≤ k → k < 296 →
        arrow_ipc_checked_get_u8_typed witnessV5StreamBuf k = v5StreamByte k.toNat := fun k hk0 hk1 =>
      sparseBuf_get 296 v5StreamByte k hk0 hk1 (v5StreamByte_range _).1 (v5StreamByte_range _).2
    have hpre3 : arrow_ipc_checked_parse_stream_prefix_typed witnessV5StreamBuf 288 296 30 4096 = 1 := by
      unfold arrow_ipc_checked_parse_stream_prefix_typed arrow_ipc_checked_get_le32_typed
      rw [dite_eq_right (by omega),
          hg 288 (by omega) (by omega), hg (288 + 1) (by omega) (by omega),
          hg (288 + 2) (by omega) (by omega), hg (288 + 3) (by omega) (by omega),
          hg (288 + 4) (by omega) (by omega), hg (288 + 4 + 1) (by omega) (by omega),
          hg (288 + 4 + 2) (by omega) (by omega), hg (288 + 4 + 3) (by omega) (by omega)]
      decide
    rw [arrow_ipc_checked_scan_stream_loop_typed]
    rw [dite_eq_right (by omega), dite_eq_right (by omega), hpre3, dite_eq_right (by omega)]
    have hp8 : (if _h : Int.fmod (1 : Int) 2 = 1 then (8 : Int) else 4) = 8 := by decide
    have hml0 : arrow_ipc_checked_div_pos_typed 1 2 = 0 := by decide
    dsimp only; rw [hp8, hml0, dite_eq_left (rfl : (0 : Int) = 0)]; decide
  have _ : aI64VecRefTyped (arrow_ipc_checked_scan_stream_loop_typed witnessV5StreamBuf 0 288 296 30
      16 100 16 4096 4096 1 2 0 0 0 [1, 4, 0, 1, 2, 1, 0, 4, 8, 2] 167 (by omega)) 9 = 296 := by
    rw [heos]; decide
  simpa only [Int.zero_add] using h
/-- Theorem 25 (Concrete Witness 2): Valid 466-byte Arrow IPC V5 File (`ARROW1\0\0` +
    embedded 296-byte V5 Stream [`Schema` + `RecordBatch` + EOS] + 8B-aligned 152-byte `Footer`
    reconciled 1-to-1 against the embedded stream + `footer_len = 152` + `ARROW1`) validated
    end-to-end under `flags = 31` (`REQUIRE-FILE` + all strict policy flags), returning `rc = 0`,
    `arrow-valid? = true`, and exact 10-slot metadata `[1, 4, 0, 1, 2, 1, 0, 4, 8, 466]`
    (confirming Stream/File `meta[4] = 2` parity). -/
theorem witness_valid_v5_file_end_to_end :
    arrow_ipc_checked_arrow_has_file_magic_p_typed witnessV5FileBuf 0 466 = true ∧
    let res := arrow_ipc_checked_arrow_validate_into_typed witnessV5FileBuf 0 466 31
                 16 16 100 16 4096 4096 arrow_ipc_checked_arrow_meta_new_typed
    arrow_ipc_checked_arrow_meta_rc_typed res = 0 ∧
    arrow_ipc_checked_arrow_valid_p_typed witnessV5FileBuf 0 466 31 16 16 100 16 4096 4096 = true ∧
    aI64VecRefTyped res 0 = 1 ∧ aI64VecRefTyped res 1 = 4 ∧ aI64VecRefTyped res 2 = 0 ∧
    aI64VecRefTyped res 3 = 1 ∧ aI64VecRefTyped res 4 = 2 ∧ aI64VecRefTyped res 5 = 1 ∧
    aI64VecRefTyped res 6 = 0 ∧ aI64VecRefTyped res 7 = 4 ∧ aI64VecRefTyped res 8 = 8 ∧
    aI64VecRefTyped res 9 = 466 := by
  have hlen : aU8VecLenTyped witnessV5FileBuf = 466 := sparseBuf_len 466 v5FileByte
  have hg : ∀ k : Int, 0 ≤ k → k < 466 →
      arrow_ipc_checked_get_u8_typed witnessV5FileBuf k = v5FileByte k.toNat := fun k hk0 hk1 =>
    sparseBuf_get 466 v5FileByte k hk0 hk1 (v5FileByte_range _).1 (v5FileByte_range _).2
  have h16 : ∀ k : Int, 0 ≤ k → k + 1 < 466 →
      arrow_ipc_checked_get_le16_typed witnessV5FileBuf k =
        v5FileByte k.toNat + v5FileByte (k + 1).toNat * 256 := fun k h0 h1 =>
    byte_le16_eval witnessV5FileBuf k _ _ (hg k h0 (by omega)) (hg (k + 1) (by omega) h1)
  have h32 : ∀ k : Int, 0 ≤ k → k + 3 < 466 →
      arrow_ipc_checked_get_le32_typed witnessV5FileBuf k =
        (v5FileByte k.toNat + v5FileByte (k + 1).toNat * 256) +
        (v5FileByte (k + 2).toNat * 65536 + v5FileByte (k + 3).toNat * 16777216) := fun k h0 h1 =>
    byte_le32_eval witnessV5FileBuf k _ _ _ _ (hg k h0 (by omega)) (hg (k + 1) (by omega) (by omega))
      (hg (k + 2) (by omega) (by omega)) (hg (k + 3) (by omega) h1)
  have hmag0 : arrow_ipc_checked_match_arrow1_p_typed witnessV5FileBuf 0 = true := by
    unfold arrow_ipc_checked_match_arrow1_p_typed
    rw [hg 0 (by omega) (by omega), hg (0 + 1) (by omega) (by omega), hg (0 + 2) (by omega) (by omega),
        hg (0 + 3) (by omega) (by omega), hg (0 + 4) (by omega) (by omega), hg (0 + 5) (by omega) (by omega)]
    decide
  have hmag_tail : arrow_ipc_checked_match_arrow1_p_typed witnessV5FileBuf 460 = true := by
    unfold arrow_ipc_checked_match_arrow1_p_typed
    rw [hg 460 (by omega) (by omega), hg (460 + 1) (by omega) (by omega), hg (460 + 2) (by omega) (by omega),
        hg (460 + 3) (by omega) (by omega), hg (460 + 4) (by omega) (by omega), hg (460 + 5) (by omega) (by omega)]
    decide
  have hcb : arrow_ipc_checked_check_bounds_typed (aU8VecLenTyped witnessV5FileBuf) 0 466 = true := by
    rw [hlen]; decide
  have hhas : arrow_ipc_checked_arrow_has_file_magic_p_typed witnessV5FileBuf 0 466 = true := by
    unfold arrow_ipc_checked_arrow_has_file_magic_p_typed
    simp only [hcb, show ¬ ((466 - 0 : Int) < 8) by omega, hmag0,
               hg (0 + 6) (by omega) (by omega), hg (0 + 7) (by omega) (by omega), ↓reduceDIte]
    decide
  -- Footer FlatBuffer at [304 .. 456), footer_len = 152 at 456
  have hflen : arrow_ipc_checked_get_le32_typed witnessV5FileBuf 456 = 152 :=
    h32 456 (by omega) (by omega)
  have hft_soff : arrow_ipc_checked_get_le_i32_typed witnessV5FileBuf 320 = 12 :=
    byte_le_i32_small witnessV5FileBuf 320 12 (h32 320 (by omega) (by omega)) (by omega)
  have hft_vl : arrow_ipc_checked_get_le16_typed witnessV5FileBuf (320 - 12) = 12 :=
    h16 308 (by omega) (by omega)
  have hft_tl : arrow_ipc_checked_get_le16_typed witnessV5FileBuf (320 - 12 + 2) = 16 :=
    h16 310 (by omega) (by omega)
  have hft : arrow_ipc_checked_fb_root_typed witnessV5FileBuf 304 456 = 320 := by
    have hu : arrow_ipc_checked_get_le32_typed witnessV5FileBuf 304 = 16 := h32 304 (by omega) (by omega)
    unfold arrow_ipc_checked_fb_root_typed; dsimp only
    rw [dite_eq_right (by omega), hu, dite_eq_right (by decide)]
    exact fb_verify_table_eval witnessV5FileBuf 304 456 320 12 12 16 (by omega) (by omega) (by omega)
      hft_soff (by omega) (by omega) (by omega) hft_vl hft_tl (by omega) (by omega) (by omega)
      (by omega) (by omega) (by omega)
  have hff0 : arrow_ipc_checked_fb_field_off_typed witnessV5FileBuf 304 456 320 0 2 = 324 :=
    fb_field_off_eval witnessV5FileBuf 304 456 320 0 2 12 12 16 4 hft_soff hft_vl hft_tl
      (h16 312 (by omega) (by omega)) (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by decide) (by decide))
  have hff1 : arrow_ipc_checked_fb_field_off_typed witnessV5FileBuf 304 456 320 1 4 = 328 :=
    fb_field_off_eval witnessV5FileBuf 304 456 320 1 4 12 12 16 8 hft_soff hft_vl hft_tl
      (h16 314 (by omega) (by omega)) (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by decide) (by decide))
  have hff2 : arrow_ipc_checked_fb_field_off_typed witnessV5FileBuf 304 456 320 2 4 = 0 :=
    fb_field_off_zero_entry witnessV5FileBuf 304 456 320 2 4 12 12 hft_soff hft_vl
      (h16 316 (by omega) (by omega)) (by omega)
  have hff3 : arrow_ipc_checked_fb_field_off_typed witnessV5FileBuf 304 456 320 3 4 = 332 :=
    fb_field_off_eval witnessV5FileBuf 304 456 320 3 4 12 12 16 12 hft_soff hft_vl hft_tl
      (h16 318 (by omega) (by omega)) (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by decide) (by decide))
  have hff4 : arrow_ipc_checked_fb_field_off_typed witnessV5FileBuf 304 456 320 4 4 = 0 :=
    fb_field_off_past_vt witnessV5FileBuf 304 456 320 4 4 12 12 hft_soff hft_vl (by omega)
  have hfver : arrow_ipc_checked_fb_get_i16_typed witnessV5FileBuf 304 456 320 0 0 = 4 :=
    fb_get_i16_eval witnessV5FileBuf 304 456 320 0 0 324 4 hff0 (by omega)
      (h16 324 (by omega) (by omega)) (by omega)
  have hfst : arrow_ipc_checked_fb_subtable_typed witnessV5FileBuf 304 456 320 1 = 352 := by
    have href : arrow_ipc_checked_fb_ref_target_typed witnessV5FileBuf 304 456 320 1 = 352 :=
      fb_ref_target_eval witnessV5FileBuf 304 456 320 1 328 24 hff1 (by omega)
        (h32 328 (by omega) (by omega)) (by omega) (by omega)
    unfold arrow_ipc_checked_fb_subtable_typed; dsimp only; rw [href, dite_eq_right (by omega)]
    exact fb_verify_table_eval witnessV5FileBuf 304 456 352 8 8 12 (by omega) (by omega) (by omega)
      (byte_le_i32_small witnessV5FileBuf 352 8 (h32 352 (by omega) (by omega)) (by omega))
      (by omega) (by omega) (by omega) (h16 344 (by omega) (by omega)) (h16 346 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  have hfdv : arrow_ipc_checked_fb_ref_target_typed witnessV5FileBuf 304 456 320 2 = 0 :=
    fb_ref_target_zero witnessV5FileBuf 304 456 320 2 hff2
  have hfbv : arrow_ipc_checked_fb_ref_target_typed witnessV5FileBuf 304 456 320 3 = 428 :=
    fb_ref_target_eval witnessV5FileBuf 304 456 320 3 332 96 hff3 (by omega)
      (h32 332 (by omega) (by omega)) (by omega) (by omega)
  have hfkv : arrow_ipc_checked_validate_kv_vec_typed witnessV5FileBuf 304 456 320 4 152 = 152 :=
    validate_kv_vec_zero witnessV5FileBuf 304 456 320 4 152 hff4
  have hfsch_bytes : ∀ r : Nat, r < 80 →
      arrow_ipc_checked_get_u8_typed witnessV5FileBuf (304 + 40 + (r : Int)) = v5StreamByte (48 + r) := by
    intro r hr
    rw [hg (304 + 40 + (r : Int)) (by omega) (by omega)]
    have hidx : (304 + 40 + (r : Int)).toNat = 344 + r := by omega
    rw [hidx]; unfold v5FileByte
    split
    all_goals try omega
    rw [ite_eq_right (fun hc => by omega), ite_eq_left (by omega)]
    dsimp only
    rw [show 344 + r - 304 = 40 + r by omega]
    split
    all_goals try omega
    rw [ite_eq_left (by omega), show 40 + r + 8 = 48 + r by omega]
  have hf_sch : arrow_ipc_checked_validate_schema_table_typed witnessV5FileBuf 304 456 352 31 16
      arrow_ipc_checked_arrow_meta_new_typed = [15, 152, 0, 1, 1, 2, 0, 0, 0, 0] := by
    have h := canonical_schema_valid witnessV5FileBuf arrow_ipc_checked_arrow_meta_new_typed
      304 456 31 (by omega) (by omega) (by decide) hfsch_bytes
    simpa only [show (456 - 304 : Int) = 152 by omega, show (304 + 48 : Int) = 352 by omega] using h.2
  have hbcnt : arrow_ipc_checked_fb_vector_len_typed witnessV5FileBuf 304 456 428 24 8 = 1 :=
    fb_vector_len_eval witnessV5FileBuf 304 456 428 24 8 1 (by omega) (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by decide) (by decide)) (h32 428 (by omega) (by omega)) (by omega)
  -- Block[0] at 432: offset = 136, metaDataLength = 152, bodyLength = 8
  have hb0_off : arrow_ipc_checked_get_le_u60_typed witnessV5FileBuf 432 = 136 :=
    byte_le_u60_small witnessV5FileBuf 432 136 (h32 432 (by omega) (by omega)) (h32 436 (by omega) (by omega))
  have hb0_meta : arrow_ipc_checked_get_le_i32_typed witnessV5FileBuf (432 + 8) = 152 :=
    byte_le_i32_small witnessV5FileBuf 440 152 (h32 440 (by omega) (by omega)) (by omega)
  have hb0_body : arrow_ipc_checked_get_le_u60_typed witnessV5FileBuf (432 + 16) = 8 :=
    byte_le_u60_small witnessV5FileBuf 448 8 (h32 448 (by omega) (by omega)) (h32 452 (by omega) (by omega))
  have hb0_ext : arrow_ipc_checked_block_extent_ok_p_typed witnessV5FileBuf 432 8 304 4096 = true := by
    unfold arrow_ipc_checked_block_extent_ok_p_typed; dsimp only
    rw [hb0_off, hb0_meta, hb0_body]; decide
  have hb0_match : arrow_ipc_checked_block_matches_frame_p_typed witnessV5FileBuf 432 136 152 8 = true := by
    unfold arrow_ipc_checked_block_matches_frame_p_typed
    rw [hb0_off, hb0_meta, hb0_body]; decide
  have hmono : arrow_ipc_checked_check_blocks_monotonic_loop_typed witnessV5FileBuf 0 0 0 432 0 1 8 304 4096 1 (by omega) = 0 := by
    rw [arrow_ipc_checked_check_blocks_monotonic_loop_typed]
    rw [dite_eq_right (by decide), dite_eq_right (by omega)]
    have hpick : arrow_ipc_checked_pick_next_block_typed witnessV5FileBuf 0 0 0 432 0 1 8 304 4096 = 2 := by
      unfold arrow_ipc_checked_pick_next_block_typed
      rw [dite_eq_left (by omega), show (432 + 0 * 24 : Int) = 432 by omega, hb0_ext]; decide
    simp only [hpick, show ¬ ((2 : Int) < 0) by omega, show ¬ ((2 : Int) = 1) by omega, ↓reduceDIte]
    rw [arrow_ipc_checked_check_blocks_monotonic_loop_typed]
    rw [dite_eq_left (by decide)]
  -- Embedded stream at [8 .. 304) equals v5StreamByte
  have hemb : ∀ m : Nat, m < 296 →
      arrow_ipc_checked_get_u8_typed witnessV5FileBuf (8 + (m : Int)) = v5StreamByte m := by
    intro m hm
    rw [hg (8 + (m : Int)) (by omega) (by omega)]
    have hidx : (8 + (m : Int)).toNat = 8 + m := by omega
    rw [hidx]; unfold v5FileByte
    simp only [show 8 ≤ 8 + m ∧ 8 + m < 304 by omega, show 8 + m - 8 = m by omega, ↓reduceIte]
    split
    all_goals first | omega | rfl
  have hpre1 : arrow_ipc_checked_parse_stream_prefix_typed witnessV5FileBuf 8 304 31 4096 = 241 := by
    have hw : arrow_ipc_checked_get_le32_typed witnessV5FileBuf 8 = 4294967295 := by
      rw [show (8 : Int) = 8 + 0 by omega]; exact stream_le32_int witnessV5FileBuf 8 0 (by omega) (by omega) hemb
    have hml : arrow_ipc_checked_get_le32_typed witnessV5FileBuf (8 + 4) = 120 :=
      stream_le32_int witnessV5FileBuf 8 4 (by omega) (by omega) hemb
    unfold arrow_ipc_checked_parse_stream_prefix_typed; dsimp only
    simp only [show (304 - 8 : Int) = 296 by omega, hw, hml]; decide
  have hpre2 : arrow_ipc_checked_parse_stream_prefix_typed witnessV5FileBuf 136 304 31 4096 = 289 := by
    have hw : arrow_ipc_checked_get_le32_typed witnessV5FileBuf 136 = 4294967295 := by
      rw [show (136 : Int) = 8 + 128 by omega]; exact stream_le32_int witnessV5FileBuf 8 128 (by omega) (by omega) hemb
    have hml : arrow_ipc_checked_get_le32_typed witnessV5FileBuf (136 + 4) = 144 := by
      rw [show (136 + 4 : Int) = 8 + 132 by omega]; exact stream_le32_int witnessV5FileBuf 8 132 (by omega) (by omega) hemb
    unfold arrow_ipc_checked_parse_stream_prefix_typed; dsimp only
    simp only [show (304 - 136 : Int) = 168 by omega, hw, hml]; decide
  have hpre3 : arrow_ipc_checked_parse_stream_prefix_typed witnessV5FileBuf 296 304 31 4096 = 1 := by
    have hw : arrow_ipc_checked_get_le32_typed witnessV5FileBuf 296 = 4294967295 := by
      rw [show (296 : Int) = 8 + 288 by omega]; exact stream_le32_int witnessV5FileBuf 8 288 (by omega) (by omega) hemb
    have hml : arrow_ipc_checked_get_le32_typed witnessV5FileBuf (296 + 4) = 0 := by
      rw [show (296 + 4 : Int) = 8 + 292 by omega]; exact stream_le32_int witnessV5FileBuf 8 292 (by omega) (by omega) hemb
    unfold arrow_ipc_checked_parse_stream_prefix_typed; dsimp only
    simp only [show (304 - 296 : Int) = 8 by omega, hw, hml]; decide
  have hsmsg : arrow_ipc_checked_validate_schema_msg_typed witnessV5FileBuf 16 136 31 16
      [15, 152, 0, 1, 1, 2, 0, 0, 0, 0] = [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] := by
    rw [show (136 : Int) = 16 + 120 by omega]
    exact canonical_schema_msg_valid witnessV5FileBuf _ 16 31 (by omega) (by decide) (fun r hr => by
      have hm := hemb (8 + r) (by omega)
      rwa [show (8 : Int) + ((8 + r : Nat) : Int) = 16 + (r : Int) by omega] at hm)
  -- Reconcile embedded Schema [16..136) with Footer Schema [304..456)
  have hsmt : arrow_ipc_checked_fb_root_typed witnessV5FileBuf 16 136 = 32 := by
    have hu : arrow_ipc_checked_get_le32_typed witnessV5FileBuf 16 = 16 := h32 16 (by omega) (by omega)
    unfold arrow_ipc_checked_fb_root_typed; dsimp only
    rw [dite_eq_right (by omega), hu, dite_eq_right (by decide)]
    exact fb_verify_table_eval witnessV5FileBuf 16 136 32 12 12 24 (by omega) (by omega) (by omega)
      (byte_le_i32_small witnessV5FileBuf 32 12 (h32 32 (by omega) (by omega)) (by omega))
      (by omega) (by omega) (by omega) (h16 20 (by omega) (by omega)) (h16 22 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  have hsst : arrow_ipc_checked_fb_subtable_typed witnessV5FileBuf 16 136 32 2 = 64 := by
    have hmf2 : arrow_ipc_checked_fb_field_off_typed witnessV5FileBuf 16 136 32 2 4 = 40 :=
      fb_field_off_eval witnessV5FileBuf 16 136 32 2 4 12 12 24 8
        (byte_le_i32_small witnessV5FileBuf 32 12 (h32 32 (by omega) (by omega)) (by omega))
        (h16 20 (by omega) (by omega)) (h16 22 (by omega) (by omega)) (h16 28 (by omega) (by omega))
        (by omega) (by omega) (by omega) (by omega) (aligned_to_eval _ _ (by decide) (by decide))
    have href : arrow_ipc_checked_fb_ref_target_typed witnessV5FileBuf 16 136 32 2 = 64 :=
      fb_ref_target_eval witnessV5FileBuf 16 136 32 2 40 24 hmf2 (by omega)
        (h32 40 (by omega) (by omega)) (by omega) (by omega)
    unfold arrow_ipc_checked_fb_subtable_typed; dsimp only; rw [href, dite_eq_right (by omega)]
    exact fb_verify_table_eval witnessV5FileBuf 16 136 64 8 8 12 (by omega) (by omega) (by omega)
      (byte_le_i32_small witnessV5FileBuf 64 8 (h32 64 (by omega) (by omega)) (by omega))
      (by omega) (by omega) (by omega) (h16 56 (by omega) (by omega)) (h16 58 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  have hsfv : arrow_ipc_checked_fb_ref_target_typed witnessV5FileBuf 16 136 64 1 = 76 := by
    have hf1 : arrow_ipc_checked_fb_field_off_typed witnessV5FileBuf 16 136 64 1 4 = 72 :=
      fb_field_off_eval witnessV5FileBuf 16 136 64 1 4 8 8 12 8
        (byte_le_i32_small witnessV5FileBuf 64 8 (h32 64 (by omega) (by omega)) (by omega))
        (h16 56 (by omega) (by omega)) (h16 58 (by omega) (by omega)) (h16 62 (by omega) (by omega))
        (by omega) (by omega) (by omega) (by omega) (aligned_to_eval _ _ (by decide) (by decide))
    exact fb_ref_target_eval witnessV5FileBuf 16 136 64 1 72 4 hf1 (by omega)
      (h32 72 (by omega) (by omega)) (by omega) (by omega)
  have hffv : arrow_ipc_checked_fb_ref_target_typed witnessV5FileBuf 304 456 352 1 = 364 := by
    have hf1 : arrow_ipc_checked_fb_field_off_typed witnessV5FileBuf 304 456 352 1 4 = 360 :=
      fb_field_off_eval witnessV5FileBuf 304 456 352 1 4 8 8 12 8
        (byte_le_i32_small witnessV5FileBuf 352 8 (h32 352 (by omega) (by omega)) (by omega))
        (h16 344 (by omega) (by omega)) (h16 346 (by omega) (by omega)) (h16 350 (by omega) (by omega))
        (by omega) (by omega) (by omega) (by omega) (aligned_to_eval _ _ (by decide) (by decide))
    exact fb_ref_target_eval witnessV5FileBuf 304 456 352 1 360 4 hf1 (by omega)
      (h32 360 (by omega) (by omega)) (by omega) (by omega)
  have hsmatch : arrow_ipc_checked_schemas_match_fields_loop_typed witnessV5FileBuf
      16 136 (76 + 4) 304 456 (364 + 4) 0 1 120 1 (by omega) = true := by
    rw [arrow_ipc_checked_schemas_match_fields_loop_typed]
    simp only [show ¬ ((0 : Int) ≥ 1) by omega, show ¬ ((1 : Int) ≤ 0) by omega,
               show (76 + 4 + 0 * 4 : Int) = 80 by omega, show (364 + 4 + 0 * 4 : Int) = 368 by omega, ↓reduceDIte]
    obtain ⟨⟨hu, _, hsty, _, hsc, hsw, hss⟩, _⟩ := canonical_field0_head_valid witnessV5FileBuf _ 16 136 16 120
      (by omega) (by omega) (by omega) (by omega) rfl (fun r hr => by
        have hx := hemb (48 + r) (by omega)
        rwa [show (8 : Int) + ((48 + r : Nat) : Int) = 16 + 40 + (r : Int) by omega] at hx)
    obtain ⟨⟨_, _, hfty, _, _, hfw, hfs⟩, _⟩ := canonical_field0_head_valid witnessV5FileBuf _ 304 456 16 152
      (by omega) (by omega) (by omega) (by omega) rfl hfsch_bytes
    simp only [show (16 + 64 : Int) = 80 by omega, show (16 + 80 : Int) = 96 by omega,
               show (304 + 80 : Int) = 384 by omega] at hu hsty hsc hfty
    have hsfm : arrow_ipc_checked_schema_field_match_at_typed witnessV5FileBuf 16 136 80 304 456 368 120 = 119 := by
      have hu80 : arrow_ipc_checked_get_le32_typed witnessV5FileBuf 80 = 16 := h32 80 (by omega) (by omega)
      have hu368 : arrow_ipc_checked_get_le32_typed witnessV5FileBuf 368 = 16 := h32 368 (by omega) (by omega)
      unfold arrow_ipc_checked_schema_field_match_at_typed; dsimp only
      rw [hu80, hu368]
      simp only [show (80 + 16 : Int) = 96 by omega, show (368 + 16 : Int) = 384 by omega]
      have hs96_soff : arrow_ipc_checked_get_le_i32_typed witnessV5FileBuf 96 = 12 :=
        byte_le_i32_small witnessV5FileBuf 96 12 (h32 96 (by omega) (by omega)) (by omega)
      have hf384_soff : arrow_ipc_checked_get_le_i32_typed witnessV5FileBuf 384 = 12 :=
        byte_le_i32_small witnessV5FileBuf 384 12 (h32 384 (by omega) (by omega)) (by omega)
      have hsn : arrow_ipc_checked_fb_ref_target_typed witnessV5FileBuf 16 136 96 0 = 112 :=
        fb_ref_target_eval witnessV5FileBuf 16 136 96 0 100 12
          (fb_field_off_eval witnessV5FileBuf 16 136 96 0 4 12 12 16 4 hs96_soff
            (h16 84 (by omega) (by omega)) (h16 86 (by omega) (by omega)) (h16 88 (by omega) (by omega))
            (by omega) (by omega) (by omega) (by omega) (aligned_to_eval _ _ (by decide) (by decide)))
          (by omega) (h32 100 (by omega) (by omega)) (by omega) (by omega)
      have hfn : arrow_ipc_checked_fb_ref_target_typed witnessV5FileBuf 304 456 384 0 = 400 :=
        fb_ref_target_eval witnessV5FileBuf 304 456 384 0 388 12
          (fb_field_off_eval witnessV5FileBuf 304 456 384 0 4 12 12 16 4 hf384_soff
            (h16 372 (by omega) (by omega)) (h16 374 (by omega) (by omega)) (h16 376 (by omega) (by omega))
            (by omega) (by omega) (by omega) (by omega) (aligned_to_eval _ _ (by decide) (by decide)))
          (by omega) (h32 388 (by omega) (by omega)) (by omega) (by omega)
      have hsnu : arrow_ipc_checked_fb_get_u8_typed witnessV5FileBuf 16 136 96 1 0 = 0 :=
        fb_get_u8_zero witnessV5FileBuf 16 136 96 1 0
          (fb_field_off_zero_entry witnessV5FileBuf 16 136 96 1 1 12 12 hs96_soff
            (h16 84 (by omega) (by omega)) (h16 90 (by omega) (by omega)) (by omega))
      have hfnu : arrow_ipc_checked_fb_get_u8_typed witnessV5FileBuf 304 456 384 1 0 = 0 :=
        fb_get_u8_zero witnessV5FileBuf 304 456 384 1 0
          (fb_field_off_zero_entry witnessV5FileBuf 304 456 384 1 1 12 12 hf384_soff
            (h16 372 (by omega) (by omega)) (h16 378 (by omega) (by omega)) (by omega))
      have hstt : arrow_ipc_checked_fb_get_u8_typed witnessV5FileBuf 16 136 96 2 0 = 2 :=
        fb_get_u8_eval witnessV5FileBuf 16 136 96 2 0 104 2
          (fb_field_off_eval witnessV5FileBuf 16 136 96 2 1 12 12 16 8 hs96_soff
            (h16 84 (by omega) (by omega)) (h16 86 (by omega) (by omega)) (h16 92 (by omega) (by omega))
            (by omega) (by omega) (by omega) (by omega) (aligned_to_eval _ _ (by decide) (by decide)))
          (by omega) (hg 104 (by omega) (by omega))
      have hftt : arrow_ipc_checked_fb_get_u8_typed witnessV5FileBuf 304 456 384 2 0 = 2 :=
        fb_get_u8_eval witnessV5FileBuf 304 456 384 2 0 392 2
          (fb_field_off_eval witnessV5FileBuf 304 456 384 2 1 12 12 16 8 hf384_soff
            (h16 372 (by omega) (by omega)) (h16 374 (by omega) (by omega)) (h16 380 (by omega) (by omega))
            (by omega) (by omega) (by omega) (by omega) (aligned_to_eval _ _ (by decide) (by decide)))
          (by omega) (hg 392 (by omega) (by omega))
      have hsd : arrow_ipc_checked_fb_subtable_typed witnessV5FileBuf 16 136 96 4 = 0 :=
        fb_subtable_zero witnessV5FileBuf 16 136 96 4
          (fb_field_off_past_vt witnessV5FileBuf 16 136 96 4 4 12 12 hs96_soff (h16 84 (by omega) (by omega)) (by omega))
      have hfd : arrow_ipc_checked_fb_subtable_typed witnessV5FileBuf 304 456 384 4 = 0 :=
        fb_subtable_zero witnessV5FileBuf 304 456 384 4
          (fb_field_off_past_vt witnessV5FileBuf 304 456 384 4 4 12 12 hf384_soff (h16 372 (by omega) (by omega)) (by omega))
      have hscv : arrow_ipc_checked_fb_ref_target_typed witnessV5FileBuf 16 136 96 5 = 0 :=
        fb_ref_target_zero witnessV5FileBuf 16 136 96 5
          (fb_field_off_past_vt witnessV5FileBuf 16 136 96 5 4 12 12 hs96_soff (h16 84 (by omega) (by omega)) (by omega))
      have hfcv : arrow_ipc_checked_fb_ref_target_typed witnessV5FileBuf 304 456 384 5 = 0 :=
        fb_ref_target_zero witnessV5FileBuf 304 456 384 5
          (fb_field_off_past_vt witnessV5FileBuf 304 456 384 5 4 12 12 hf384_soff (h16 372 (by omega) (by omega)) (by omega))
      have hsm : arrow_ipc_checked_fb_strings_match_typed witnessV5FileBuf 112 400 120 = 119 := by
        have hl1 : arrow_ipc_checked_get_le32_typed witnessV5FileBuf 112 = 1 := h32 112 (by omega) (by omega)
        have hl2 : arrow_ipc_checked_get_le32_typed witnessV5FileBuf 400 = 1 := h32 400 (by omega) (by omega)
        have hbeq : arrow_ipc_checked_bytes_eq_loop_typed witnessV5FileBuf (112 + 4) (400 + 4) 0 1 1 (by omega) = true := by
          rw [arrow_ipc_checked_bytes_eq_loop_typed]
          simp only [show ¬ ((0 : Int) ≥ 1) by omega, show ¬ ((1 : Int) ≤ 0) by omega,
                     show (112 + 4 + 0 : Int) = 116 by omega, show (400 + 4 + 0 : Int) = 404 by omega,
                     hg 116 (by omega) (by omega), hg 404 (by omega) (by omega), ↓reduceDIte]
          rw [arrow_ipc_checked_bytes_eq_loop_typed]
          simp only [show (0 + 1 : Int) ≥ 1 by omega, ↓reduceDIte]
          decide
        unfold arrow_ipc_checked_fb_strings_match_typed; dsimp only
        simp only [hl1, hl2, show ¬ ((decide ((1 : Int) < 0) || !decide ((1 : Int) = 1)) = true) by decide,
                   show ¬ ((1 : Int) > 120) by omega, show ¬ ((1 : Int) ≤ 0) by omega, hbeq, ↓reduceDIte]
        decide
      have hty : arrow_ipc_checked_match_type_data_typed witnessV5FileBuf 16 136 (16 + 112) 304 456 (304 + 112) 2 119 = 119 := by
        unfold arrow_ipc_checked_match_type_data_typed arrow_ipc_checked_type_params_match_p_typed
        simp only [↓reduceDIte, hsw, hfw, hss, hfs, decide_true, Bool.and_true, Bool.not_true,
                   Bool.false_eq_true, show ¬ ((2 : Int) = 10) by omega, show ¬ ((2 : Int) = 14) by omega]
      simp only [hsn, hfn, hsnu, hfnu, hstt, hftt, hsd, hfd, hscv, hfcv, hsm, hsty, hfty, hty,
                 show ¬ ((0 : Int) > 0) by omega, ↓reduceDIte]; decide
    have htree : arrow_ipc_checked_match_children_typed witnessV5FileBuf 16 136 80 304 456 368 1 120 (136 - 16) (by omega) = 119 := by
      rw [arrow_ipc_checked_match_children_typed, dite_eq_right (by decide), dite_eq_right (by decide)]
      dsimp only
      rw [hsfm, hu, show (80 + 16 : Int) = 96 by omega, hsc, dite_eq_left (by decide)]
      rw [arrow_ipc_checked_match_children_typed, dite_eq_left (by decide)]
    simp only [show ¬ ((136 : Int) ≤ 16) by omega, htree, show ¬ ((119 : Int) < 0) by omega, ↓reduceDIte]
    rw [arrow_ipc_checked_schemas_match_fields_loop_typed]
    simp only [show (0 + 1 : Int) ≥ 1 by omega, ↓reduceDIte]
  -- Embedded RecordBatch at [144 .. 288) reconciled against Block[0]
  have hstepf : arrow_ipc_checked_step_file_msg_typed witnessV5FileBuf 144 288 304 4 136 152
      0 0 0 432 0 1 31 100 16 4096 1 2 0 0 0 [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] =
      [1, 4, 0, 1, 2, 1, 0, 4, 8, 2] := by
    have hcbv := canonical_batch_valid witnessV5FileBuf [0, 4, 0, 1, 2, 1, 0, 0, 8, 0] 144 31
      (by omega) (by decide) (by decide) (by decide) (by decide) (by decide) (fun r hr => by
        have hm := hemb (136 + r) (by omega)
        rwa [show (8 : Int) + ((136 + r : Nat) : Int) = 144 + (r : Int) by omega] at hm)
    rcases hcbv with ⟨hroot, hmver, hhtype, hhtbl, hblen, hkv, hrb, _⟩
    rw [show (144 + 144 : Int) = 288 by omega] at hroot hmver hhtype hhtbl hblen hkv hrb
    rw [show (144 + 16 : Int) = 160 by omega] at hroot hmver hhtype hhtbl hblen hkv
    rw [show (144 + 56 : Int) = 200 by omega] at hhtbl hrb
    unfold arrow_ipc_checked_step_file_msg_typed; dsimp only
    rw [hroot, dite_eq_right (by omega), hmver, hhtype, hhtbl, hblen, hkv]
    have hcv4 : arrow_ipc_checked_check_version_typed 4 31 = 0 := by decide
    have hm1 : arrow_ipc_checked_put_i64_typed
        (arrow_ipc_checked_put_i64_typed
          (arrow_ipc_checked_put_i64_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 4 (1 + 1))
          5 (0 + 1)) 8 (0 + 8) = [0, 4, 0, 1, 2, 1, 0, 0, 8, 0] := by decide
    simp only [hcv4, show arrow_ipc_checked_get_i64_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 4 = 1 by decide,
               show arrow_ipc_checked_get_i64_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 5 = 0 by decide,
               show arrow_ipc_checked_get_i64_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 6 = 0 by decide,
               show arrow_ipc_checked_get_i64_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 8 = 0 by decide,
               show (432 + 0 * 24 : Int) = 432 by omega, hb0_match, hm1, hrb, ↓reduceDIte]
    decide
  have hsd2 : arrow_ipc_checked_msg_seen_dmask_typed witnessV5FileBuf 144 288 0 = 0 := by
    have hcbv := canonical_batch_valid witnessV5FileBuf [0, 4, 0, 1, 2, 1, 0, 0, 8, 0] 144 31
      (by omega) (by decide) (by decide) (by decide) (by decide) (by decide) (fun r hr => by
        have hm := hemb (136 + r) (by omega)
        rwa [show (8 : Int) + ((136 + r : Nat) : Int) = 144 + (r : Int) by omega] at hm)
    rcases hcbv with ⟨hroot, _, hhtype, _, _, _, _⟩
    rw [show (144 + 144 : Int) = 288 by omega, show (144 + 16 : Int) = 160 by omega] at hroot hhtype
    unfold arrow_ipc_checked_msg_seen_dmask_typed; dsimp only
    simp only [hroot, show ¬ ((160 : Int) < 0) by omega, hhtype, show ¬ ((3 : Int) = 2) by omega, ↓reduceDIte]
  have hfloop2 : arrow_ipc_checked_scan_file_stream_loop_typed witnessV5FileBuf 0 296 304 4
      0 0 0 432 1 1 31 16 100 16 4096 4096 1 2 0 0 0 [1, 4, 0, 1, 2, 1, 0, 4, 8, 2] 167 (by omega) =
      [1, 4, 0, 1, 2, 1, 0, 4, 8, 2] := by
    rw [arrow_ipc_checked_scan_file_stream_loop_typed]
    simp only [show ¬ ((296 : Int) ≥ 304) by omega, show ¬ ((167 : Int) ≤ 0) by omega,
               hpre3, show ¬ ((1 : Int) < 0) by omega,
               show (if _h : Int.fmod (1 : Int) 2 = 1 then (8 : Int) else 4) = 8 by decide,
               show arrow_ipc_checked_div_pos_typed 1 2 = 0 by decide, ↓reduceDIte]
    decide
  have hfloop1 : arrow_ipc_checked_scan_file_stream_loop_typed witnessV5FileBuf 0 136 304 4
      0 0 0 432 0 1 31 16 100 16 4096 4096 1 2 0 0 0 [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 168 (by omega) =
      [1, 4, 0, 1, 2, 1, 0, 4, 8, 2] := by
    rw [arrow_ipc_checked_scan_file_stream_loop_typed]
    simp only [show ¬ ((136 : Int) ≥ 304) by omega, show ¬ ((168 : Int) ≤ 0) by omega,
               hpre2, show ¬ ((289 : Int) < 0) by omega,
               show (if _h : Int.fmod (289 : Int) 2 = 1 then (8 : Int) else 4) = 8 by decide,
               show arrow_ipc_checked_div_pos_typed 289 2 = 144 by decide,
               show ¬ ((144 : Int) = 0) by omega,
               show ¬ (arrow_ipc_checked_get_i64_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 4 ≥ 16) by decide,
               show (136 + 8 : Int) = 144 by omega, show (144 + 144 : Int) = 288 by omega,
               show (136 - 0 : Int) = 136 by omega, show (8 + 144 : Int) = 152 by omega,
               hstepf, show ¬ (arrow_ipc_checked_get_i64_typed [1, 4, 0, 1, 2, 1, 0, 4, 8, 2] 0 < 0) by decide,
               show arrow_ipc_checked_get_i64_typed [1, 4, 0, 1, 2, 1, 0, 4, 8, 2] 8 -
                    arrow_ipc_checked_get_i64_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 8 = 8 by decide,
               show decide (arrow_ipc_checked_get_i64_typed [1, 4, 0, 1, 2, 1, 0, 4, 8, 2] 6 >
                    arrow_ipc_checked_get_i64_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 6) = false by decide,
               show (288 + 8 : Int) = 296 by omega, hsd2, show (0 + 1 : Int) = 1 by omega,
               show (168 - 1 : Int) = 167 by omega, ↓reduceDIte]
    exact hfloop2
  have hv_emb : arrow_ipc_checked_validate_file_embedded_typed witnessV5FileBuf 0 466 304 456 4 352
      0 0 432 1 31 16 16 100 16 4096 4096 [15, 152, 0, 1, 1, 2, 0, 0, 0, 0] =
      [1, 4, 0, 1, 2, 1, 0, 4, 8, 466] := by
    unfold arrow_ipc_checked_validate_file_embedded_typed; dsimp only
    simp only [show (0 + 8 : Int) = 8 by omega, hpre1,
               show ¬ ((241 : Int) < 0) by omega,
               show (if _h : Int.fmod (241 : Int) 2 = 1 then (8 : Int) else 4) = 8 by decide,
               show arrow_ipc_checked_div_pos_typed 241 2 = 120 by decide,
               show ¬ ((120 : Int) = 0) by omega,
               show (8 + 8 : Int) = 16 by omega, show (16 + 120 : Int) = 136 by omega,
               hsmsg, hsmt, hsst, hsfv, hffv, hsmatch,
               show arrow_ipc_checked_get_i64_typed [15, 152, 0, 1, 1, 2, 0, 0, 0, 0] 2 = 0 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 152, 0, 1, 1, 2, 0, 0, 0, 0] 3 = 1 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 152, 0, 1, 1, 2, 0, 0, 0, 0] 4 = 1 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 152, 0, 1, 1, 2, 0, 0, 0, 0] 5 = 2 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 152, 0, 1, 1, 2, 0, 0, 0, 0] 6 = 0 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 152, 0, 1, 1, 2, 0, 0, 0, 0] 7 = 0 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 0 = 15 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 1 = 4 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 2 = 0 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 3 = 1 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 4 = 1 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 5 = 2 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 6 = 0 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 7 = 0 by decide,
               show (304 - 136 : Int) = 168 by omega,
               show arrow_ipc_checked_meta_write_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 0 4 0 1 1 0 0 0 0 0 =
                    [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] by decide,
               hfloop1, ↓reduceDIte]
    have h := canonical_layout witnessV5FileBuf 8 1 466 (by omega) (by omega) hemb
    exact h
  have hfinal : arrow_ipc_checked_arrow_validate_into_typed witnessV5FileBuf 0 466 31
      16 16 100 16 4096 4096 arrow_ipc_checked_arrow_meta_new_typed =
      [1, 4, 0, 1, 2, 1, 0, 4, 8, 466] := by
    unfold arrow_ipc_checked_arrow_validate_into_typed arrow_ipc_checked_validate_file_typed; dsimp only
    have hg6 : arrow_ipc_checked_get_u8_typed witnessV5FileBuf (0 + 6) = 0 := hg 6 (by omega) (by omega)
    have hg7 : arrow_ipc_checked_get_u8_typed witnessV5FileBuf (0 + 7) = 0 := hg 7 (by omega) (by omega)
    simp only [show ¬ (aI64VecLenTyped arrow_ipc_checked_arrow_meta_new_typed < 10) by decide,
               hcb, show arrow_ipc_checked_arrow_flags_valid_p_typed 31 = true by decide,
               hmag0, hmag_tail, hflen, hg6, hg7,
               show (466 - 0 : Int) = 466 by omega, show (466 - 6 : Int) = 460 by omega,
               show (466 - 10 : Int) = 456 by omega, show (456 - 152 : Int) = 304 by omega,
               hft, hfver, hfst, hfdv, hfbv, hfkv, hf_sch, hbcnt,
               show ¬ ((428 : Int) = 0) by omega,
               show (428 + 4 : Int) = 432 by omega, show (0 + 1 : Int) = 1 by omega,
               show (304 - 0 : Int) = 304 by omega, hmono, hv_emb,
               show arrow_ipc_checked_check_version_typed 4 31 = 0 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 152, 0, 1, 1, 2, 0, 0, 0, 0] 0 = 15 by decide,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    decide
  dsimp only
  unfold arrow_ipc_checked_arrow_valid_p_typed arrow_ipc_checked_arrow_validate_typed
  rw [hfinal]
  refine ⟨hhas, by decide, by decide, by decide, by decide, by decide, by decide,
          by decide, by decide, by decide, by decide, by decide, by decide⟩
private theorem witness_err_neg6_public : arrow_ipc_checked_arrow_validate_typed
    (sparseBuf 296 (fun k => if k = 28 then 3 else v5StreamByte k)) 0 296 2 16 16 100 16 4096 4096 = -6 := by
  let bv := sparseBuf 296 (fun k => if k = 28 then 3 else v5StreamByte k)
  have hbg : ∀ k : Int, 0 ≤ k → k < 296 →
      arrow_ipc_checked_get_u8_typed bv k = if k.toNat = 28 then 3 else v5StreamByte k.toNat := by
    intro k hk0 hk1; apply sparseBuf_get 296 _ k hk0 hk1
    · split
      · omega
      · exact (v5StreamByte_range _).1
    · split
      · omega
      · exact (v5StreamByte_range _).2
  have h16 : ∀ k : Int, 0 ≤ k → k + 1 < 296 →
      arrow_ipc_checked_get_le16_typed bv k =
        (if k.toNat = 28 then 3 else v5StreamByte k.toNat) +
        (if (k + 1).toNat = 28 then 3 else v5StreamByte (k + 1).toNat) * 256 := fun k h0 h1 =>
    byte_le16_eval bv k _ _ (hbg k h0 (by omega)) (hbg (k + 1) (by omega) h1)
  have h32 : ∀ k : Int, 0 ≤ k → k + 3 < 296 →
      arrow_ipc_checked_get_le32_typed bv k =
        ((if k.toNat = 28 then 3 else v5StreamByte k.toNat) +
         (if (k + 1).toNat = 28 then 3 else v5StreamByte (k + 1).toNat) * 256) +
        ((if (k + 2).toNat = 28 then 3 else v5StreamByte (k + 2).toNat) * 65536 +
         (if (k + 3).toNat = 28 then 3 else v5StreamByte (k + 3).toNat) * 16777216) := fun k h0 h1 =>
    byte_le32_eval bv k _ _ _ _ (hbg k h0 (by omega)) (hbg (k + 1) (by omega) (by omega))
      (hbg (k + 2) (by omega) (by omega)) (hbg (k + 3) (by omega) h1)
  have hcb : arrow_ipc_checked_check_bounds_typed (aU8VecLenTyped bv) 0 296 = true := by
    rw [sparseBuf_len]; decide
  have hm0 : arrow_ipc_checked_match_arrow1_p_typed bv 0 = false := by
    unfold arrow_ipc_checked_match_arrow1_p_typed; rw [hbg 0 (by omega) (by omega)]; decide
  have hpre : arrow_ipc_checked_parse_stream_prefix_typed bv 0 296 2 4096 = 241 := by
    have hw : arrow_ipc_checked_get_le32_typed bv 0 = 4294967295 := h32 0 (by omega) (by omega)
    have hml : arrow_ipc_checked_get_le32_typed bv (0 + 4) = 120 := h32 4 (by omega) (by omega)
    unfold arrow_ipc_checked_parse_stream_prefix_typed; dsimp only; rw [dite_eq_right (by omega), hw, hml]; decide
  have hms : arrow_ipc_checked_get_le_i32_typed bv 24 = 12 :=
    byte_le_i32_small bv 24 12 (h32 24 (by omega) (by omega)) (by omega)
  have hrt : arrow_ipc_checked_fb_root_typed bv 8 128 = 24 := by
    have hu : arrow_ipc_checked_get_le32_typed bv 8 = 16 := h32 8 (by omega) (by omega)
    unfold arrow_ipc_checked_fb_root_typed; dsimp only; rw [dite_eq_right (by omega), hu, dite_eq_right (by decide)]
    exact fb_verify_table_eval bv 8 128 24 12 12 24 (by omega) (by omega) (by omega)
      hms (by omega) (by omega) (by omega) (h16 12 (by omega) (by omega)) (h16 14 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  have hf0 : arrow_ipc_checked_fb_field_off_typed bv 8 128 24 0 2 = 28 :=
    fb_field_off_eval bv 8 128 24 0 2 12 12 24 4 hms (h16 12 (by omega) (by omega))
      (h16 14 (by omega) (by omega)) (h16 16 (by omega) (by omega)) (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by decide) (by decide))
  have hf1 : arrow_ipc_checked_fb_field_off_typed bv 8 128 24 1 1 = 30 :=
    fb_field_off_eval bv 8 128 24 1 1 12 12 24 6 hms (h16 12 (by omega) (by omega))
      (h16 14 (by omega) (by omega)) (h16 18 (by omega) (by omega)) (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by decide) (by decide))
  have hf2 : arrow_ipc_checked_fb_field_off_typed bv 8 128 24 2 4 = 32 :=
    fb_field_off_eval bv 8 128 24 2 4 12 12 24 8 hms (h16 12 (by omega) (by omega))
      (h16 14 (by omega) (by omega)) (h16 20 (by omega) (by omega)) (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by decide) (by decide))
  have hf3 : arrow_ipc_checked_fb_field_off_typed bv 8 128 24 3 8 = 40 :=
    fb_field_off_eval bv 8 128 24 3 8 12 12 24 16 hms (h16 12 (by omega) (by omega))
      (h16 14 (by omega) (by omega)) (h16 22 (by omega) (by omega)) (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by decide) (by decide))
  have hf4 : arrow_ipc_checked_fb_field_off_typed bv 8 128 24 4 4 = 0 :=
    fb_field_off_past_vt bv 8 128 24 4 4 12 12 hms (h16 12 (by omega) (by omega)) (by omega)
  have hmver : arrow_ipc_checked_fb_get_i16_typed bv 8 128 24 0 0 = 3 :=
    fb_get_i16_eval bv 8 128 24 0 0 28 3 hf0 (by omega) (h16 28 (by omega) (by omega)) (by omega)
  have hht : arrow_ipc_checked_fb_get_u8_typed bv 8 128 24 1 0 = 1 :=
    fb_get_u8_eval bv 8 128 24 1 0 30 1 hf1 (by omega) (hbg 30 (by omega) (by omega))
  have hhtbl : arrow_ipc_checked_fb_subtable_typed bv 8 128 24 2 = 56 := by
    have href : arrow_ipc_checked_fb_ref_target_typed bv 8 128 24 2 = 56 :=
      fb_ref_target_eval bv 8 128 24 2 32 24 hf2 (by omega) (h32 32 (by omega) (by omega)) (by omega) (by omega)
    unfold arrow_ipc_checked_fb_subtable_typed; dsimp only; rw [href, dite_eq_right (by omega)]
    exact fb_verify_table_eval bv 8 128 56 8 8 12 (by omega) (by omega) (by omega)
      (byte_le_i32_small bv 56 8 (h32 56 (by omega) (by omega)) (by omega))
      (by omega) (by omega) (by omega) (h16 48 (by omega) (by omega)) (h16 50 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  have hbl : arrow_ipc_checked_fb_get_u60_typed bv 8 128 24 3 0 = 0 :=
    fb_get_u60_eval bv 8 128 24 3 0 40 0 hf3 (by omega)
      (byte_le_u60_small bv 40 0 (h32 40 (by omega) (by omega)) (h32 44 (by omega) (by omega))) (by omega)
  have hkv : arrow_ipc_checked_validate_kv_vec_typed bv 8 128 24 4 (128 - 8) = 128 - 8 :=
    validate_kv_vec_zero bv 8 128 24 4 (128 - 8) hf4
  have hsm : arrow_ipc_checked_validate_schema_msg_typed bv 8 128 2 16
      arrow_ipc_checked_arrow_meta_new_typed =
      arrow_ipc_checked_meta_fail_typed arrow_ipc_checked_arrow_meta_new_typed (-6) := by
    unfold arrow_ipc_checked_validate_schema_msg_typed; dsimp only
    rw [hrt, dite_eq_right (by omega), hmver, hht, hhtbl, hbl, hkv]; decide
  change arrow_ipc_checked_arrow_validate_typed bv 0 296 2 16 16 100 16 4096 4096 = -6
  unfold arrow_ipc_checked_arrow_validate_typed arrow_ipc_checked_arrow_validate_into_typed; dsimp only
  rw [dite_eq_right (by decide),
      dite_eq_right (by simp only [hcb, Bool.not_true, ↓reduceDIte]; decide),
      dite_eq_right (by omega),
      dite_eq_right (by simp only [show (296 - 0 : Int) ≥ 6 by omega, hm0, ↓reduceDIte]; decide),
      dite_eq_right (by decide)]
  simp only [hpre, show ¬ ((241 : Int) < 0) by omega,
             show (if _h : Int.fmod (241 : Int) 2 = 1 then (8 : Int) else 4) = 8 by decide,
             show arrow_ipc_checked_div_pos_typed 241 2 = 120 by decide,
             show ¬ ((120 : Int) = 0) by omega,
             show (0 + 8 : Int) = 8 by omega, show (8 + 120 : Int) = 128 by omega, hsm,
             show arrow_ipc_checked_get_i64_typed (arrow_ipc_checked_meta_fail_typed arrow_ipc_checked_arrow_meta_new_typed (-6)) 0 < 0 by decide,
             ↓reduceDIte]
  decide

private theorem witness_err_neg8_public : arrow_ipc_checked_arrow_validate_typed
    (sparseBuf 296 (fun k => if k = 224 then 5 else v5StreamByte k)) 0 296 30 16 16 100 16 4096 4096 = -8 := by
  let bn := sparseBuf 296 (fun k => if k = 224 then 5 else v5StreamByte k)
  have hbg : ∀ k : Int, 0 ≤ k → k < 296 →
      arrow_ipc_checked_get_u8_typed bn k = if k.toNat = 224 then 5 else v5StreamByte k.toNat := by
    intro k hk0 hk1; apply sparseBuf_get 296 _ k hk0 hk1
    · split
      · omega
      · exact (v5StreamByte_range _).1
    · split
      · omega
      · exact (v5StreamByte_range _).2
  have h16 : ∀ k : Int, 0 ≤ k → k + 1 < 296 →
      arrow_ipc_checked_get_le16_typed bn k =
        (if k.toNat = 224 then 5 else v5StreamByte k.toNat) +
        (if (k + 1).toNat = 224 then 5 else v5StreamByte (k + 1).toNat) * 256 := fun k h0 h1 =>
    byte_le16_eval bn k _ _ (hbg k h0 (by omega)) (hbg (k + 1) (by omega) h1)
  have h32 : ∀ k : Int, 0 ≤ k → k + 3 < 296 →
      arrow_ipc_checked_get_le32_typed bn k =
        ((if k.toNat = 224 then 5 else v5StreamByte k.toNat) +
         (if (k + 1).toNat = 224 then 5 else v5StreamByte (k + 1).toNat) * 256) +
        ((if (k + 2).toNat = 224 then 5 else v5StreamByte (k + 2).toNat) * 65536 +
         (if (k + 3).toNat = 224 then 5 else v5StreamByte (k + 3).toNat) * 16777216) := fun k h0 h1 =>
    byte_le32_eval bn k _ _ _ _ (hbg k h0 (by omega)) (hbg (k + 1) (by omega) (by omega))
      (hbg (k + 2) (by omega) (by omega)) (hbg (k + 3) (by omega) h1)
  have hcb : arrow_ipc_checked_check_bounds_typed (aU8VecLenTyped bn) 0 296 = true := by
    rw [sparseBuf_len]; decide
  have hm0 : arrow_ipc_checked_match_arrow1_p_typed bn 0 = false := by
    unfold arrow_ipc_checked_match_arrow1_p_typed; rw [hbg 0 (by omega) (by omega)]; decide
  have hpre1 : arrow_ipc_checked_parse_stream_prefix_typed bn 0 296 30 4096 = 241 := by
    have hw : arrow_ipc_checked_get_le32_typed bn 0 = 4294967295 := h32 0 (by omega) (by omega)
    have hml : arrow_ipc_checked_get_le32_typed bn (0 + 4) = 120 := h32 4 (by omega) (by omega)
    unfold arrow_ipc_checked_parse_stream_prefix_typed; dsimp only; rw [dite_eq_right (by omega), hw, hml]; decide
  have hpre2 : arrow_ipc_checked_parse_stream_prefix_typed bn 128 296 30 4096 = 289 := by
    have hw : arrow_ipc_checked_get_le32_typed bn 128 = 4294967295 := h32 128 (by omega) (by omega)
    have hml : arrow_ipc_checked_get_le32_typed bn (128 + 4) = 144 := h32 132 (by omega) (by omega)
    unfold arrow_ipc_checked_parse_stream_prefix_typed; dsimp only; rw [dite_eq_right (by omega), hw, hml]; decide
  have hsch : arrow_ipc_checked_validate_schema_msg_typed bn 8 128 30 16
      arrow_ipc_checked_arrow_meta_new_typed = [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] := by
    rw [show (128 : Int) = 8 + 120 by omega]
    exact canonical_schema_msg_valid bn _ 8 30 (by omega) (by decide) (fun r hr => by
      rw [hbg (8 + (r : Int)) (by omega) (by omega)]
      have hn : (8 + (r : Int)).toNat = 8 + r := by omega
      rw [hn, ite_eq_right (fun hc => by omega)])
  -- RecordBatch message at [136..280): nodes_loop returns -8 because FieldNode[0].length = 5 != 4
  have hmt_soff : arrow_ipc_checked_get_le_i32_typed bn 152 = 12 :=
    byte_le_i32_small bn 152 12 (h32 152 (by omega) (by omega)) (by omega)
  have hroot : arrow_ipc_checked_fb_root_typed bn 136 280 = 152 := by
    have hu : arrow_ipc_checked_get_le32_typed bn 136 = 16 := h32 136 (by omega) (by omega)
    unfold arrow_ipc_checked_fb_root_typed; dsimp only; rw [dite_eq_right (by omega), hu, dite_eq_right (by decide)]
    exact fb_verify_table_eval bn 136 280 152 12 12 24 (by omega) (by omega) (by omega)
      hmt_soff (by omega) (by omega) (by omega) (h16 140 (by omega) (by omega)) (h16 142 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  have hmver : arrow_ipc_checked_fb_get_i16_typed bn 136 280 152 0 0 = 4 :=
    fb_get_i16_eval bn 136 280 152 0 0 156 4
      (fb_field_off_eval bn 136 280 152 0 2 12 12 24 4 hmt_soff (h16 140 (by omega) (by omega))
        (h16 142 (by omega) (by omega)) (h16 144 (by omega) (by omega)) (by omega) (by omega) (by omega) (by omega)
        (aligned_to_eval _ _ (by decide) (by decide)))
      (by omega) (h16 156 (by omega) (by omega)) (by omega)
  have hht : arrow_ipc_checked_fb_get_u8_typed bn 136 280 152 1 0 = 3 :=
    fb_get_u8_eval bn 136 280 152 1 0 158 3
      (fb_field_off_eval bn 136 280 152 1 1 12 12 24 6 hmt_soff (h16 140 (by omega) (by omega))
        (h16 142 (by omega) (by omega)) (h16 146 (by omega) (by omega)) (by omega) (by omega) (by omega) (by omega)
        (aligned_to_eval _ _ (by decide) (by decide)))
      (by omega) (hbg 158 (by omega) (by omega))
  have hrb_soff : arrow_ipc_checked_get_le_i32_typed bn 192 = 16 :=
    byte_le_i32_small bn 192 16 (h32 192 (by omega) (by omega)) (by omega)
  have hhtbl : arrow_ipc_checked_fb_subtable_typed bn 136 280 152 2 = 192 := by
    have href : arrow_ipc_checked_fb_ref_target_typed bn 136 280 152 2 = 192 :=
      fb_ref_target_eval bn 136 280 152 2 160 32
        (fb_field_off_eval bn 136 280 152 2 4 12 12 24 8 hmt_soff (h16 140 (by omega) (by omega))
          (h16 142 (by omega) (by omega)) (h16 148 (by omega) (by omega)) (by omega) (by omega) (by omega) (by omega)
          (aligned_to_eval _ _ (by decide) (by decide)))
        (by omega) (h32 160 (by omega) (by omega)) (by omega) (by omega)
    unfold arrow_ipc_checked_fb_subtable_typed; dsimp only; rw [href, dite_eq_right (by omega)]
    exact fb_verify_table_eval bn 136 280 192 16 10 24 (by omega) (by omega) (by omega)
      hrb_soff (by omega) (by omega) (by omega) (h16 176 (by omega) (by omega)) (h16 178 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  have hbl : arrow_ipc_checked_fb_get_u60_typed bn 136 280 152 3 0 = 8 :=
    fb_get_u60_eval bn 136 280 152 3 0 168 8
      (fb_field_off_eval bn 136 280 152 3 8 12 12 24 16 hmt_soff (h16 140 (by omega) (by omega))
        (h16 142 (by omega) (by omega)) (h16 150 (by omega) (by omega)) (by omega) (by omega) (by omega) (by omega)
        (aligned_to_eval _ _ (by decide) (by decide)))
      (by omega) (byte_le_u60_small bn 168 8 (h32 168 (by omega) (by omega)) (h32 172 (by omega) (by omega))) (by omega)
  have hkv : arrow_ipc_checked_validate_kv_vec_typed bn 136 280 152 4 (280 - 136) = 280 - 136 :=
    validate_kv_vec_zero bn 136 280 152 4 (280 - 136)
      (fb_field_off_past_vt bn 136 280 152 4 4 12 12 hmt_soff (h16 140 (by omega) (by omega)) (by omega))
  have hrows : arrow_ipc_checked_fb_get_u60_typed bn 136 280 192 0 0 = 4 :=
    fb_get_u60_eval bn 136 280 192 0 0 200 4
      (fb_field_off_eval bn 136 280 192 0 8 16 10 24 8 hrb_soff (h16 176 (by omega) (by omega))
        (h16 178 (by omega) (by omega)) (h16 180 (by omega) (by omega)) (by omega) (by omega) (by omega) (by omega)
        (aligned_to_eval _ _ (by decide) (by decide)))
      (by omega) (byte_le_u60_small bn 200 4 (h32 200 (by omega) (by omega)) (h32 204 (by omega) (by omega))) (by omega)
  have hnv : arrow_ipc_checked_fb_ref_target_typed bn 136 280 192 1 = 220 :=
    fb_ref_target_eval bn 136 280 192 1 208 12
      (fb_field_off_eval bn 136 280 192 1 4 16 10 24 16 hrb_soff (h16 176 (by omega) (by omega))
        (h16 178 (by omega) (by omega)) (h16 182 (by omega) (by omega)) (by omega) (by omega) (by omega) (by omega)
        (aligned_to_eval _ _ (by decide) (by decide)))
      (by omega) (h32 208 (by omega) (by omega)) (by omega) (by omega)
  have hbv : arrow_ipc_checked_fb_ref_target_typed bn 136 280 192 2 = 244 :=
    fb_ref_target_eval bn 136 280 192 2 212 32
      (fb_field_off_eval bn 136 280 192 2 4 16 10 24 20 hrb_soff (h16 176 (by omega) (by omega))
        (h16 178 (by omega) (by omega)) (h16 184 (by omega) (by omega)) (by omega) (by omega) (by omega) (by omega)
        (aligned_to_eval _ _ (by decide) (by decide)))
      (by omega) (h32 212 (by omega) (by omega)) (by omega) (by omega)
  have hvbcv : arrow_ipc_checked_fb_ref_target_typed bn 136 280 192 4 = 0 :=
    fb_ref_target_zero bn 136 280 192 4
      (fb_field_off_past_vt bn 136 280 192 4 4 16 10 hrb_soff (h16 176 (by omega) (by omega)) (by omega))
  have hcomp : arrow_ipc_checked_validate_compression_typed bn 136 280 192 30 = 0 := by
    unfold arrow_ipc_checked_validate_compression_typed
    rw [fb_subtable_zero bn 136 280 192 3
          (fb_field_off_past_vt bn 136 280 192 3 4 16 10 hrb_soff (h16 176 (by omega) (by omega)) (by omega))]; simp
  have hncnt : arrow_ipc_checked_fb_vector_len_typed bn 136 280 220 16 8 = 1 :=
    fb_vector_len_eval bn 136 280 220 16 8 1 (by omega) (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by decide) (by decide)) (h32 220 (by omega) (by omega)) (by omega)
  have hbcnt : arrow_ipc_checked_fb_vector_len_typed bn 136 280 244 16 8 = 2 :=
    fb_vector_len_eval bn 136 280 244 16 8 2 (by omega) (by omega) (by omega) (by omega) (by omega)
      (aligned_to_eval _ _ (by decide) (by decide)) (h32 244 (by omega) (by omega)) (by omega)
  have hn0_len : arrow_ipc_checked_get_le_u60_typed bn 224 = 5 :=
    byte_le_u60_small bn 224 5 (h32 224 (by omega) (by omega)) (h32 228 (by omega) (by omega))
  have hn0_ok : arrow_ipc_checked_validate_struct16_at_typed bn 224 0 false = 0 := by
    unfold arrow_ipc_checked_validate_struct16_at_typed; dsimp only
    rw [hn0_len, show (224 + 8 : Int) = 232 by omega,
        byte_le_u60_small bn 232 0 (h32 232 (by omega) (by omega)) (h32 236 (by omega) (by omega))]; decide
  have hnloop_fail : arrow_ipc_checked_validate_nodes_loop_typed bn 224 0 1 4 true 1 (by omega) = -8 := by
    rw [arrow_ipc_checked_validate_nodes_loop_typed]
    simp only [show ¬ ((0 : Int) ≥ 1) by omega, show ¬ ((1 : Int) ≤ 0) by omega,
               show (224 + 0 * 16 : Int) = 224 by omega, hn0_ok, hn0_len, ↓reduceDIte]
    decide
  have hrb_fail : arrow_ipc_checked_validate_record_batch_typed bn 136 280 192 8 30 100 16 false
      1 2 0 0 0 [0, 4, 0, 1, 2, 1, 0, 0, 8, 0] =
      arrow_ipc_checked_meta_fail_typed [0, 4, 0, 1, 2, 1, 0, 0, 8, 0] (-8) := by
    unfold arrow_ipc_checked_validate_record_batch_typed; dsimp only
    simp only [hrows, hnv, hbv, hvbcv, hcomp, hncnt, hbcnt,
               show ¬ ((220 : Int) = 0) by omega, show ¬ ((244 : Int) = 0) by omega,
               show (220 + 4 : Int) = 224 by omega, show ((0 : Int) ≤ 0) by omega,
               show ¬ ((1 : Int) ≤ 0) by omega,
               show arrow_ipc_checked_get_i64_typed [0, 4, 0, 1, 2, 1, 0, 0, 8, 0] 7 = 0 by decide,
               show arrow_ipc_checked_get_i64_typed [0, 4, 0, 1, 2, 1, 0, 0, 8, 0] 0 = 0 by decide,
               show arrow_ipc_checked_get_i64_typed [0, 4, 0, 1, 2, 1, 0, 0, 8, 0] 9 = 0 by decide,
               show arrow_ipc_checked_get_i64_typed [0, 4, 0, 1, 2, 1, 0, 0, 8, 0] 3 = 1 by decide,
               show arrow_ipc_checked_max_buffers_cap_typed 16 = 48 by decide,
               show arrow_ipc_checked_batch_buffers_match_p_typed 2 2 0 0 = true by decide,
               show aFxAndInt 0 0 = 0 by decide,
               decide_true, Bool.not_true, Bool.not_false, Bool.true_and, Bool.false_and,
               Bool.false_eq_true, ↓reduceDIte]
    simp only [hnloop_fail, show ((-8 : Int) < 0) by omega,
               show ¬ ((decide ((4 : Int) = -5) || decide ((220 : Int) = -5) || decide ((244 : Int) = -5) || decide ((0 : Int) = -5)) = true) by decide,
               show ¬ ((0 : Int) < 0) by omega, show ¬ ((4 : Int) < 0) by omega,
               show ¬ (decide ((4 : Int) > 100 - 0) = true) by decide,
               show ¬ ((decide ((1 : Int) < 0) || decide ((2 : Int) < 0) || decide ((0 : Int) < 0)) = true) by decide,
               show ¬ ((decide ((1 : Int) > 16 - 0) || decide ((2 : Int) > 48 - 0)) = true) by decide,
               ↓reduceDIte]
    decide
  have hstep_fail : arrow_ipc_checked_step_stream_msg_typed bn 136 280 30 100 16 4096 16
      1 2 0 0 0 [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] =
      arrow_ipc_checked_meta_fail_typed [0, 4, 0, 1, 2, 1, 0, 0, 8, 0] (-8) := by
    unfold arrow_ipc_checked_step_stream_msg_typed; dsimp only
    simp only [hroot, hmver, hht, hhtbl, hbl, hkv,
               show arrow_ipc_checked_check_version_typed 4 30 = 0 by decide,
               show arrow_ipc_checked_put_i64_typed
                 (arrow_ipc_checked_put_i64_typed
                   (arrow_ipc_checked_put_i64_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 4
                     (arrow_ipc_checked_get_i64_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 4 + 1))
                   5 (arrow_ipc_checked_get_i64_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 5 + 1))
                 8 (arrow_ipc_checked_get_i64_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 8 + 8) =
                 [0, 4, 0, 1, 2, 1, 0, 0, 8, 0] by decide,
               hrb_fail, ↓reduceDIte]
    decide
  have hloop_fail : arrow_ipc_checked_scan_stream_loop_typed bn 0 128 296 30 16 100 16 4096 4096
      1 2 0 0 0 [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 168 (by omega) =
      arrow_ipc_checked_meta_fail_typed [0, 4, 0, 1, 2, 1, 0, 0, 8, 0] (-8) := by
    rw [arrow_ipc_checked_scan_stream_loop_typed]
    simp only [show ¬ ((128 : Int) ≥ 296) by omega, show ¬ ((168 : Int) ≤ 0) by omega,
               hpre2, show ¬ ((289 : Int) < 0) by omega,
               show (if _h : Int.fmod (289 : Int) 2 = 1 then (8 : Int) else 4) = 8 by decide,
               show arrow_ipc_checked_div_pos_typed 289 2 = 144 by decide,
               show (128 + 8 : Int) = 136 by omega, show (136 + 144 : Int) = 280 by omega,
               show (296 - 280 : Int) = 16 by omega, hstep_fail, ↓reduceDIte]
    decide
  change arrow_ipc_checked_arrow_validate_typed bn 0 296 30 16 16 100 16 4096 4096 = -8
  unfold arrow_ipc_checked_arrow_validate_typed arrow_ipc_checked_arrow_validate_into_typed; dsimp only
  simp only [hcb, hm0, hpre1,
             show ¬ (aI64VecLenTyped arrow_ipc_checked_arrow_meta_new_typed < 10) by decide,
             show arrow_ipc_checked_arrow_flags_valid_p_typed 30 = true by decide,
             show (if _h : Int.fmod (241 : Int) 2 = 1 then (8 : Int) else 4) = 8 by decide,
             show arrow_ipc_checked_div_pos_typed 241 2 = 120 by decide,
             show (0 + 8 : Int) = 8 by omega, show (8 + 120 : Int) = 128 by omega,
             show (296 - 128 : Int) = 168 by omega, hsch,
             show arrow_ipc_checked_meta_write_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 0 4 0 1 1 0 0 0 0 0 =
                  [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] by decide,
             show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 0 = 15 by decide,
             show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 1 = 4 by decide,
             show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 2 = 0 by decide,
             show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 3 = 1 by decide,
             show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 4 = 1 by decide,
             show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 5 = 2 by decide,
             show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 6 = 0 by decide,
             show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 7 = 0 by decide,
             hloop_fail, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  decide

private theorem witness_err_neg9_public : arrow_ipc_checked_arrow_validate_typed witnessBadCompBuf 0 328 30 16 16 100 16 4096 4096 = -9 := by
  have hbg : ∀ k : Int, 0 ≤ k → k < 328 →
      arrow_ipc_checked_get_u8_typed witnessBadCompBuf k = badCompStreamByte k.toNat := fun k hk0 hk1 =>
    sparseBuf_get 328 badCompStreamByte k hk0 hk1 (badCompStreamByte_range _).1 (badCompStreamByte_range _).2
  have h16 : ∀ k : Int, 0 ≤ k → k + 1 < 328 →
      arrow_ipc_checked_get_le16_typed witnessBadCompBuf k =
        badCompStreamByte k.toNat + badCompStreamByte (k + 1).toNat * 256 := fun k h0 h1 =>
    byte_le16_eval witnessBadCompBuf k _ _ (hbg k h0 (by omega)) (hbg (k + 1) (by omega) h1)
  have h32 : ∀ k : Int, 0 ≤ k → k + 3 < 328 →
      arrow_ipc_checked_get_le32_typed witnessBadCompBuf k =
        (badCompStreamByte k.toNat + badCompStreamByte (k + 1).toNat * 256) +
        (badCompStreamByte (k + 2).toNat * 65536 + badCompStreamByte (k + 3).toNat * 16777216) := fun k h0 h1 =>
    byte_le32_eval witnessBadCompBuf k _ _ _ _ (hbg k h0 (by omega)) (hbg (k + 1) (by omega) (by omega))
      (hbg (k + 2) (by omega) (by omega)) (hbg (k + 3) (by omega) h1)
  have hcb : arrow_ipc_checked_check_bounds_typed (aU8VecLenTyped witnessBadCompBuf) 0 328 = true := by
    unfold witnessBadCompBuf; rw [sparseBuf_len]; decide
  have hm0 : arrow_ipc_checked_match_arrow1_p_typed witnessBadCompBuf 0 = false := by
    unfold arrow_ipc_checked_match_arrow1_p_typed; rw [hbg 0 (by omega) (by omega)]; decide
  have hpre1 : arrow_ipc_checked_parse_stream_prefix_typed witnessBadCompBuf 0 328 30 4096 = 241 := by
    have hw : arrow_ipc_checked_get_le32_typed witnessBadCompBuf 0 = 4294967295 := h32 0 (by omega) (by omega)
    have hml : arrow_ipc_checked_get_le32_typed witnessBadCompBuf (0 + 4) = 120 := h32 4 (by omega) (by omega)
    unfold arrow_ipc_checked_parse_stream_prefix_typed; dsimp only; rw [dite_eq_right (by omega), hw, hml]; decide
  have hpre2 : arrow_ipc_checked_parse_stream_prefix_typed witnessBadCompBuf 128 328 30 4096 = 353 := by
    have hw : arrow_ipc_checked_get_le32_typed witnessBadCompBuf 128 = 4294967295 := h32 128 (by omega) (by omega)
    have hml : arrow_ipc_checked_get_le32_typed witnessBadCompBuf (128 + 4) = 176 := h32 132 (by omega) (by omega)
    unfold arrow_ipc_checked_parse_stream_prefix_typed; dsimp only; rw [dite_eq_right (by omega), hw, hml]; decide
  have hsch : arrow_ipc_checked_validate_schema_msg_typed witnessBadCompBuf 8 128 30 16
      arrow_ipc_checked_arrow_meta_new_typed = [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] := by
    rw [show (128 : Int) = 8 + 120 by omega]
    exact canonical_schema_msg_valid witnessBadCompBuf _ 8 30 (by omega) (by decide) (fun r hr => by
      rw [hbg (8 + (r : Int)) (by omega) (by omega)]
      have hn : (8 + (r : Int)).toNat = 8 + r := by omega
      rw [hn]; unfold badCompStreamByte
      split
      all_goals first | omega | (rw [ite_eq_left (by omega)]))
  -- RecordBatch message at [136..312): BodyCompression subtable at 296 has codec = 9 -> -9
  have hmt_soff : arrow_ipc_checked_get_le_i32_typed witnessBadCompBuf 152 = 12 :=
    byte_le_i32_small witnessBadCompBuf 152 12 (h32 152 (by omega) (by omega)) (by omega)
  have hroot : arrow_ipc_checked_fb_root_typed witnessBadCompBuf 136 312 = 152 := by
    have hu : arrow_ipc_checked_get_le32_typed witnessBadCompBuf 136 = 16 := h32 136 (by omega) (by omega)
    unfold arrow_ipc_checked_fb_root_typed; dsimp only; rw [dite_eq_right (by omega), hu, dite_eq_right (by decide)]
    exact fb_verify_table_eval witnessBadCompBuf 136 312 152 12 12 24 (by omega) (by omega) (by omega)
      hmt_soff (by omega) (by omega) (by omega) (h16 140 (by omega) (by omega)) (h16 142 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  have hmver : arrow_ipc_checked_fb_get_i16_typed witnessBadCompBuf 136 312 152 0 0 = 4 :=
    fb_get_i16_eval witnessBadCompBuf 136 312 152 0 0 156 4
      (fb_field_off_eval witnessBadCompBuf 136 312 152 0 2 12 12 24 4 hmt_soff (h16 140 (by omega) (by omega))
        (h16 142 (by omega) (by omega)) (h16 144 (by omega) (by omega)) (by omega) (by omega) (by omega) (by omega)
        (aligned_to_eval _ _ (by decide) (by decide)))
      (by omega) (h16 156 (by omega) (by omega)) (by omega)
  have hht : arrow_ipc_checked_fb_get_u8_typed witnessBadCompBuf 136 312 152 1 0 = 3 :=
    fb_get_u8_eval witnessBadCompBuf 136 312 152 1 0 158 3
      (fb_field_off_eval witnessBadCompBuf 136 312 152 1 1 12 12 24 6 hmt_soff (h16 140 (by omega) (by omega))
        (h16 142 (by omega) (by omega)) (h16 146 (by omega) (by omega)) (by omega) (by omega) (by omega) (by omega)
        (aligned_to_eval _ _ (by decide) (by decide)))
      (by omega) (hbg 158 (by omega) (by omega))
  have hrb_soff : arrow_ipc_checked_get_le_i32_typed witnessBadCompBuf 192 = 16 :=
    byte_le_i32_small witnessBadCompBuf 192 16 (h32 192 (by omega) (by omega)) (by omega)
  have hhtbl : arrow_ipc_checked_fb_subtable_typed witnessBadCompBuf 136 312 152 2 = 192 := by
    have href : arrow_ipc_checked_fb_ref_target_typed witnessBadCompBuf 136 312 152 2 = 192 :=
      fb_ref_target_eval witnessBadCompBuf 136 312 152 2 160 32
        (fb_field_off_eval witnessBadCompBuf 136 312 152 2 4 12 12 24 8 hmt_soff (h16 140 (by omega) (by omega))
          (h16 142 (by omega) (by omega)) (h16 148 (by omega) (by omega)) (by omega) (by omega) (by omega) (by omega)
          (aligned_to_eval _ _ (by decide) (by decide)))
        (by omega) (h32 160 (by omega) (by omega)) (by omega) (by omega)
    unfold arrow_ipc_checked_fb_subtable_typed; dsimp only; rw [href, dite_eq_right (by omega)]
    exact fb_verify_table_eval witnessBadCompBuf 136 312 192 16 12 28 (by omega) (by omega) (by omega)
      hrb_soff (by omega) (by omega) (by omega) (h16 176 (by omega) (by omega)) (h16 178 (by omega) (by omega))
      (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  have hbl : arrow_ipc_checked_fb_get_u60_typed witnessBadCompBuf 136 312 152 3 0 = 8 :=
    fb_get_u60_eval witnessBadCompBuf 136 312 152 3 0 168 8
      (fb_field_off_eval witnessBadCompBuf 136 312 152 3 8 12 12 24 16 hmt_soff (h16 140 (by omega) (by omega))
        (h16 142 (by omega) (by omega)) (h16 150 (by omega) (by omega)) (by omega) (by omega) (by omega) (by omega)
        (aligned_to_eval _ _ (by decide) (by decide)))
      (by omega) (byte_le_u60_small witnessBadCompBuf 168 8 (h32 168 (by omega) (by omega)) (h32 172 (by omega) (by omega))) (by omega)
  have hkv : arrow_ipc_checked_validate_kv_vec_typed witnessBadCompBuf 136 312 152 4 (312 - 136) = 312 - 136 :=
    validate_kv_vec_zero witnessBadCompBuf 136 312 152 4 (312 - 136)
      (fb_field_off_past_vt witnessBadCompBuf 136 312 152 4 4 12 12 hmt_soff (h16 140 (by omega) (by omega)) (by omega))
  have hrows : arrow_ipc_checked_fb_get_u60_typed witnessBadCompBuf 136 312 192 0 0 = 4 :=
    fb_get_u60_eval witnessBadCompBuf 136 312 192 0 0 200 4
      (fb_field_off_eval witnessBadCompBuf 136 312 192 0 8 16 12 28 8 hrb_soff (h16 176 (by omega) (by omega))
        (h16 178 (by omega) (by omega)) (h16 180 (by omega) (by omega)) (by omega) (by omega) (by omega) (by omega)
        (aligned_to_eval _ _ (by decide) (by decide)))
      (by omega) (byte_le_u60_small witnessBadCompBuf 200 4 (h32 200 (by omega) (by omega)) (h32 204 (by omega) (by omega))) (by omega)
  have hnv : arrow_ipc_checked_fb_ref_target_typed witnessBadCompBuf 136 312 192 1 = 220 :=
    fb_ref_target_eval witnessBadCompBuf 136 312 192 1 208 12
      (fb_field_off_eval witnessBadCompBuf 136 312 192 1 4 16 12 28 16 hrb_soff (h16 176 (by omega) (by omega))
        (h16 178 (by omega) (by omega)) (h16 182 (by omega) (by omega)) (by omega) (by omega) (by omega) (by omega)
        (aligned_to_eval _ _ (by decide) (by decide)))
      (by omega) (h32 208 (by omega) (by omega)) (by omega) (by omega)
  have hbv : arrow_ipc_checked_fb_ref_target_typed witnessBadCompBuf 136 312 192 2 = 244 :=
    fb_ref_target_eval witnessBadCompBuf 136 312 192 2 212 32
      (fb_field_off_eval witnessBadCompBuf 136 312 192 2 4 16 12 28 20 hrb_soff (h16 176 (by omega) (by omega))
        (h16 178 (by omega) (by omega)) (h16 184 (by omega) (by omega)) (by omega) (by omega) (by omega) (by omega)
        (aligned_to_eval _ _ (by decide) (by decide)))
      (by omega) (h32 212 (by omega) (by omega)) (by omega) (by omega)
  have hvbcv : arrow_ipc_checked_fb_ref_target_typed witnessBadCompBuf 136 312 192 4 = 0 :=
    fb_ref_target_zero witnessBadCompBuf 136 312 192 4
      (fb_field_off_past_vt witnessBadCompBuf 136 312 192 4 4 16 12 hrb_soff (h16 176 (by omega) (by omega)) (by omega))
  have hcomp_fail : arrow_ipc_checked_validate_compression_typed witnessBadCompBuf 136 312 192 30 = -9 := by
    have hct : arrow_ipc_checked_fb_subtable_typed witnessBadCompBuf 136 312 192 3 = 296 := by
      have href : arrow_ipc_checked_fb_ref_target_typed witnessBadCompBuf 136 312 192 3 = 296 :=
        fb_ref_target_eval witnessBadCompBuf 136 312 192 3 216 80
          (fb_field_off_eval witnessBadCompBuf 136 312 192 3 4 16 12 28 24 hrb_soff (h16 176 (by omega) (by omega))
            (h16 178 (by omega) (by omega)) (h16 186 (by omega) (by omega)) (by omega) (by omega) (by omega) (by omega)
            (aligned_to_eval _ _ (by decide) (by decide)))
          (by omega) (h32 216 (by omega) (by omega)) (by omega) (by omega)
      unfold arrow_ipc_checked_fb_subtable_typed; dsimp only; rw [href, dite_eq_right (by omega)]
      exact fb_verify_table_eval witnessBadCompBuf 136 312 296 16 8 8 (by omega) (by omega) (by omega)
        (byte_le_i32_small witnessBadCompBuf 296 16 (h32 296 (by omega) (by omega)) (by omega))
        (by omega) (by omega) (by omega) (h16 280 (by omega) (by omega)) (h16 282 (by omega) (by omega))
        (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    unfold arrow_ipc_checked_validate_compression_typed; dsimp only; rw [hct]; decide
  have hrb_fail : arrow_ipc_checked_validate_record_batch_typed witnessBadCompBuf 136 312 192 8 30 100 16 false
      1 2 0 0 0 [0, 4, 0, 1, 2, 1, 0, 0, 8, 0] =
      arrow_ipc_checked_meta_fail_typed [0, 4, 0, 1, 2, 1, 0, 0, 8, 0] (-9) := by
    unfold arrow_ipc_checked_validate_record_batch_typed; dsimp only
    simp only [hrows, hnv, hbv, hvbcv, hcomp_fail,
               show ¬ ((((decide ((4 : Int) = -5) || decide ((220 : Int) = -5)) || decide ((244 : Int) = -5)) ||
                        decide ((0 : Int) = -5)) = true) by decide,
               show ((-9 : Int) < 0) by omega, Bool.false_eq_true, ↓reduceDIte]
  have hstep_fail : arrow_ipc_checked_step_stream_msg_typed witnessBadCompBuf 136 312 30 100 16 4096 16
      1 2 0 0 0 [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] =
      arrow_ipc_checked_meta_fail_typed [0, 4, 0, 1, 2, 1, 0, 0, 8, 0] (-9) := by
    unfold arrow_ipc_checked_step_stream_msg_typed; dsimp only
    simp only [hroot, hmver, hht, hhtbl, hbl, hkv,
               show arrow_ipc_checked_check_version_typed 4 30 = 0 by decide,
               show arrow_ipc_checked_put_i64_typed
                 (arrow_ipc_checked_put_i64_typed
                   (arrow_ipc_checked_put_i64_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 4
                     (arrow_ipc_checked_get_i64_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 4 + 1))
                   5 (arrow_ipc_checked_get_i64_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 5 + 1))
                 8 (arrow_ipc_checked_get_i64_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 8 + 8) =
                 [0, 4, 0, 1, 2, 1, 0, 0, 8, 0] by decide,
               hrb_fail, ↓reduceDIte]
    decide
  have hloop_fail : arrow_ipc_checked_scan_stream_loop_typed witnessBadCompBuf 0 128 328 30 16 100 16 4096 4096
      1 2 0 0 0 [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 200 (by omega) =
      arrow_ipc_checked_meta_fail_typed [0, 4, 0, 1, 2, 1, 0, 0, 8, 0] (-9) := by
    rw [arrow_ipc_checked_scan_stream_loop_typed]
    simp only [show ¬ ((128 : Int) ≥ 328) by omega, show ¬ ((200 : Int) ≤ 0) by omega,
               hpre2, show ¬ ((353 : Int) < 0) by omega,
               show (if _h : Int.fmod (353 : Int) 2 = 1 then (8 : Int) else 4) = 8 by decide,
               show arrow_ipc_checked_div_pos_typed 353 2 = 176 by decide,
               show (128 + 8 : Int) = 136 by omega, show (136 + 176 : Int) = 312 by omega,
               show (328 - 312 : Int) = 16 by omega, hstep_fail, ↓reduceDIte]
    decide
  unfold arrow_ipc_checked_arrow_validate_typed arrow_ipc_checked_arrow_validate_into_typed; dsimp only
  simp only [hcb, hm0, hpre1,
             show (if _h : Int.fmod (241 : Int) 2 = 1 then (8 : Int) else 4) = 8 by decide,
             show arrow_ipc_checked_div_pos_typed 241 2 = 120 by decide,
             show (0 + 8 : Int) = 8 by omega, show (8 + 120 : Int) = 128 by omega,
             show (328 - 128 : Int) = 200 by omega, hsch,
             show arrow_ipc_checked_meta_write_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 0 4 0 1 1 0 0 0 0 0 =
                  [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] by decide,
             show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 0 = 15 by decide,
             show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 1 = 4 by decide,
             show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 2 = 0 by decide,
             show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 3 = 1 by decide,
             show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 4 = 1 by decide,
             show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 5 = 2 by decide,
             show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 6 = 0 by decide,
             show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 7 = 0 by decide,
             hloop_fail, ↓reduceDIte]
  decide

/-- Theorem 26 (Concrete Witness 3): Every deterministic error code `-1` through `-12`
    exercised end-to-end through the **public API**: all eleven validator error codes `-1..-11`
    routed through public `arrow-validate`, plus encoder `-12` routed through public
    `arrow-encode-min-stream-check` and `arrow-encode-min-stream-into` (leaving `0xAA` `dst` untouched). -/
theorem witness_all_error_codes_neg1_to_neg12_end_to_end :
    let badFlenBuf := sparseBuf 466 (fun k => if k = 456 then 2 else v5FileByte k)
    let legacyBuf := sparseBuf 8 (fun _ => 0)
    let badRootBuf := sparseBuf 296 (fun k => if k = 8 then 200 else v5StreamByte k)
    let v4StreamBuf := sparseBuf 296 (fun k => if k = 28 then 3 else v5StreamByte k)
    let onlyEosBuf := sparseBuf 8 (fun k => if k < 4 then 255 else 0)
    let badNodeLenBuf := sparseBuf 296 (fun k => if k = 224 then 5 else v5StreamByte k)
    let smallDst := sparseBuf 295 (fun _ => 170)
    arrow_ipc_checked_arrow_validate_typed witnessV5StreamBuf 0 296 32 16 16 100 16 4096 4096 = -1 ∧
    arrow_ipc_checked_arrow_validate_typed witnessV5StreamBuf 0 296 1 16 16 100 16 4096 4096 = -2 ∧
    arrow_ipc_checked_arrow_validate_typed badFlenBuf 0 466 31 16 16 100 16 4096 4096 = -3 ∧
    arrow_ipc_checked_arrow_validate_typed legacyBuf 0 8 8 16 16 100 16 4096 4096 = -4 ∧
    arrow_ipc_checked_arrow_validate_typed badRootBuf 0 296 0 16 16 100 16 4096 4096 = -5 ∧
    arrow_ipc_checked_arrow_validate_typed v4StreamBuf 0 296 2 16 16 100 16 4096 4096 = -6 ∧
    arrow_ipc_checked_arrow_validate_typed onlyEosBuf 0 8 0 16 16 100 16 4096 4096 = -7 ∧
    arrow_ipc_checked_arrow_validate_typed badNodeLenBuf 0 296 30 16 16 100 16 4096 4096 = -8 ∧
    arrow_ipc_checked_arrow_validate_typed witnessBadCompBuf 0 328 30 16 16 100 16 4096 4096 = -9 ∧
    arrow_ipc_checked_arrow_validate_typed witnessV5StreamBuf 0 296 30 1 16 100 16 4096 4096 = -10 ∧
    arrow_ipc_checked_arrow_validate_typed witnessV5StreamBuf 0 296 30 16 16 100 16 4096 4 = -11 ∧
    (arrow_ipc_checked_arrow_encode_min_stream_check_typed 10 3 4 295 0 = -12 ∧
     arrow_ipc_checked_arrow_encode_min_stream_into_typed witnessCanarySrcBuf 3 4 smallDst 0 = smallDst) := by
  dsimp only
  -- Shared helpers on witnessV5StreamBuf
  have hsg : ∀ k : Int, 0 ≤ k → k < 296 → arrow_ipc_checked_get_u8_typed witnessV5StreamBuf k = v5StreamByte k.toNat :=
    fun k hk0 hk1 => sparseBuf_get 296 v5StreamByte k hk0 hk1 (v5StreamByte_range _).1 (v5StreamByte_range _).2
  have hs_cb : arrow_ipc_checked_check_bounds_typed (aU8VecLenTyped witnessV5StreamBuf) 0 296 = true := by
    unfold witnessV5StreamBuf; rw [sparseBuf_len]; decide
  have hs_nomag : arrow_ipc_checked_match_arrow1_p_typed witnessV5StreamBuf 0 = false := by
    unfold arrow_ipc_checked_match_arrow1_p_typed; rw [hsg 0 (by omega) (by omega)]; decide
  have hs_pre1 : arrow_ipc_checked_parse_stream_prefix_typed witnessV5StreamBuf 0 296 30 4096 = 241 := by
    have hw : arrow_ipc_checked_get_le32_typed witnessV5StreamBuf 0 = 4294967295 :=
      byte_le32_eval _ 0 _ _ _ _ (hsg 0 (by omega) (by omega)) (hsg 1 (by omega) (by omega))
        (hsg 2 (by omega) (by omega)) (hsg 3 (by omega) (by omega))
    have hml : arrow_ipc_checked_get_le32_typed witnessV5StreamBuf (0 + 4) = 120 :=
      byte_le32_eval _ 4 _ _ _ _ (hsg 4 (by omega) (by omega)) (hsg 5 (by omega) (by omega))
        (hsg 6 (by omega) (by omega)) (hsg 7 (by omega) (by omega))
    unfold arrow_ipc_checked_parse_stream_prefix_typed; dsimp only; rw [dite_eq_right (by omega), hw, hml]; decide
  have hs_pre2 : arrow_ipc_checked_parse_stream_prefix_typed witnessV5StreamBuf 128 296 30 4096 = 289 := by
    have hw : arrow_ipc_checked_get_le32_typed witnessV5StreamBuf 128 = 4294967295 :=
      byte_le32_eval _ 128 _ _ _ _ (hsg 128 (by omega) (by omega)) (hsg 129 (by omega) (by omega))
        (hsg 130 (by omega) (by omega)) (hsg 131 (by omega) (by omega))
    have hml : arrow_ipc_checked_get_le32_typed witnessV5StreamBuf (128 + 4) = 144 :=
      byte_le32_eval _ 132 _ _ _ _ (hsg 132 (by omega) (by omega)) (hsg 133 (by omega) (by omega))
        (hsg 134 (by omega) (by omega)) (hsg 135 (by omega) (by omega))
    unfold arrow_ipc_checked_parse_stream_prefix_typed; dsimp only; rw [dite_eq_right (by omega), hw, hml]; decide
  have hs_sch : arrow_ipc_checked_validate_schema_msg_typed witnessV5StreamBuf 8 128 30 16
      arrow_ipc_checked_arrow_meta_new_typed = [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] := by
    rw [show (128 : Int) = 8 + 120 by omega]
    exact canonical_schema_msg_valid witnessV5StreamBuf _ 8 30 (by omega) (by decide) (fun r hr => by
      rw [hsg (8 + (r : Int)) (by omega) (by omega), show (8 + (r : Int)).toNat = 8 + r by omega])
  -- -1: ERR-BAD-ARGS (invalid flags 32)
  have h1 : arrow_ipc_checked_arrow_validate_typed witnessV5StreamBuf 0 296 32 16 16 100 16 4096 4096 = -1 := by
    unfold arrow_ipc_checked_arrow_validate_typed arrow_ipc_checked_arrow_validate_into_typed
    simp only [hs_cb]; decide
  -- -2: ERR-BAD-MAGIC (REQUIRE-FILE flag 1 on stream)
  have h2 : arrow_ipc_checked_arrow_validate_typed witnessV5StreamBuf 0 296 1 16 16 100 16 4096 4096 = -2 := by
    unfold arrow_ipc_checked_arrow_validate_typed arrow_ipc_checked_arrow_validate_into_typed
    simp only [hs_cb, hs_nomag]; decide
  -- -3: ERR-TRUNCATED (File footer_len = 2 < 4)
  have h3 : arrow_ipc_checked_arrow_validate_typed
      (sparseBuf 466 (fun k => if k = 456 then 2 else v5FileByte k)) 0 466 31 16 16 100 16 4096 4096 = -3 := by
    let bf := sparseBuf 466 (fun k => if k = 456 then 2 else v5FileByte k)
    have hbg : ∀ k : Int, 0 ≤ k → k < 466 →
        arrow_ipc_checked_get_u8_typed bf k = if k.toNat = 456 then 2 else v5FileByte k.toNat := by
      intro k hk0 hk1; apply sparseBuf_get 466 _ k hk0 hk1
      · split
        · omega
        · exact (v5FileByte_range _).1
      · split
        · omega
        · exact (v5FileByte_range _).2
    have hcb : arrow_ipc_checked_check_bounds_typed (aU8VecLenTyped bf) 0 466 = true := by
      rw [sparseBuf_len]; decide
    have hm0 : arrow_ipc_checked_match_arrow1_p_typed bf 0 = true := by
      unfold arrow_ipc_checked_match_arrow1_p_typed
      rw [hbg 0 (by omega) (by omega), hbg (0 + 1) (by omega) (by omega), hbg (0 + 2) (by omega) (by omega),
          hbg (0 + 3) (by omega) (by omega), hbg (0 + 4) (by omega) (by omega), hbg (0 + 5) (by omega) (by omega)]; decide
    have hmt : arrow_ipc_checked_match_arrow1_p_typed bf 460 = true := by
      unfold arrow_ipc_checked_match_arrow1_p_typed
      rw [hbg 460 (by omega) (by omega), hbg (460 + 1) (by omega) (by omega), hbg (460 + 2) (by omega) (by omega),
          hbg (460 + 3) (by omega) (by omega), hbg (460 + 4) (by omega) (by omega), hbg (460 + 5) (by omega) (by omega)]; decide
    have hfl : arrow_ipc_checked_get_le32_typed bf 456 = 2 :=
      byte_le32_eval bf 456 2 0 0 0 (hbg 456 (by omega) (by omega)) (hbg 457 (by omega) (by omega))
        (hbg 458 (by omega) (by omega)) (hbg 459 (by omega) (by omega))
    have hvf : arrow_ipc_checked_arrow_meta_rc_typed
        (arrow_ipc_checked_validate_file_typed bf 0 466 31 16 16 100 16 4096 4096
          arrow_ipc_checked_arrow_meta_new_typed) = -3 :=
      (arrow_validate_file_header_and_footer_guards_universal bf
        arrow_ipc_checked_arrow_meta_new_typed 0 466 31 16 16 100 16 4096 4096 (by decide)).2.1
        (by omega) (by rw [show (0 + 6 : Int) = 6 by omega, hbg 6 (by omega) (by omega)]; decide)
        (by rw [show (0 + 7 : Int) = 7 by omega, hbg 7 (by omega) (by omega)]; decide)
        (by rw [show (466 - 6 : Int) = 460 by omega]; exact hmt)
        (Or.inl (by rw [show (466 - 10 : Int) = 456 by omega, hfl]; omega))
    change arrow_ipc_checked_arrow_validate_typed bf 0 466 31 16 16 100 16 4096 4096 = -3
    unfold arrow_ipc_checked_arrow_validate_typed arrow_ipc_checked_arrow_validate_into_typed; dsimp only
    rw [dite_eq_right (by decide),
        dite_eq_right (by simp only [hcb, Bool.not_true, ↓reduceDIte]; decide),
        dite_eq_right (by omega),
        dite_eq_left (by simp only [show (466 - 0 : Int) ≥ 6 by omega, hm0, ↓reduceDIte])]
    exact hvf
  -- -4: ERR-BAD-FRAMING (legacy 4B framing under DISALLOW-LEGACY-V4 flag 8)
  have h4 : arrow_ipc_checked_arrow_validate_typed (sparseBuf 8 (fun _ => 0)) 0 8 8 16 16 100 16 4096 4096 = -4 := by
    let lb := sparseBuf 8 (fun _ => 0)
    have hlg : ∀ k : Int, 0 ≤ k → k < 8 → arrow_ipc_checked_get_u8_typed lb k = 0 :=
      fun k hk0 hk1 => sparseBuf_get 8 (fun _ => 0) k hk0 hk1 (by omega) (by omega)
    have hcb : arrow_ipc_checked_check_bounds_typed (aU8VecLenTyped lb) 0 8 = true := by
      rw [sparseBuf_len]; decide
    have hm0 : arrow_ipc_checked_match_arrow1_p_typed lb 0 = false := by
      unfold arrow_ipc_checked_match_arrow1_p_typed; rw [hlg 0 (by omega) (by omega)]; decide
    have hpre : arrow_ipc_checked_parse_stream_prefix_typed lb 0 8 8 4096 = -4 := by
      have hw : arrow_ipc_checked_get_le32_typed lb 0 = 0 :=
        byte_le32_eval lb 0 0 0 0 0 (hlg 0 (by omega) (by omega)) (hlg 1 (by omega) (by omega))
          (hlg 2 (by omega) (by omega)) (hlg 3 (by omega) (by omega))
      unfold arrow_ipc_checked_parse_stream_prefix_typed; dsimp only; rw [dite_eq_right (by omega), hw]; decide
    change arrow_ipc_checked_arrow_validate_typed lb 0 8 8 16 16 100 16 4096 4096 = -4
    unfold arrow_ipc_checked_arrow_validate_typed arrow_ipc_checked_arrow_validate_into_typed; dsimp only
    rw [dite_eq_right (by decide),
        dite_eq_right (by simp only [hcb, Bool.not_true, ↓reduceDIte]; decide),
        dite_eq_right (by omega),
        dite_eq_right (by simp only [show (8 - 0 : Int) ≥ 6 by omega, hm0, ↓reduceDIte]; decide),
        dite_eq_right (by decide)]
    simp only [hpre, show ((-4 : Int) < 0) by omega, ↓reduceDIte]
    decide
  -- -5: ERR-BAD-FLATBUF (OOB FlatBuffers root uoffset = 200 inside 120B Schema message)
  have h5 : arrow_ipc_checked_arrow_validate_typed
      (sparseBuf 296 (fun k => if k = 8 then 200 else v5StreamByte k)) 0 296 0 16 16 100 16 4096 4096 = -5 := by
    let br := sparseBuf 296 (fun k => if k = 8 then 200 else v5StreamByte k)
    have hbg : ∀ k : Int, 0 ≤ k → k < 296 →
        arrow_ipc_checked_get_u8_typed br k = if k.toNat = 8 then 200 else v5StreamByte k.toNat := by
      intro k hk0 hk1; apply sparseBuf_get 296 _ k hk0 hk1
      · split
        · omega
        · exact (v5StreamByte_range _).1
      · split
        · omega
        · exact (v5StreamByte_range _).2
    have hcb : arrow_ipc_checked_check_bounds_typed (aU8VecLenTyped br) 0 296 = true := by
      rw [sparseBuf_len]; decide
    have hm0 : arrow_ipc_checked_match_arrow1_p_typed br 0 = false := by
      unfold arrow_ipc_checked_match_arrow1_p_typed; rw [hbg 0 (by omega) (by omega)]; decide
    have hpre : arrow_ipc_checked_parse_stream_prefix_typed br 0 296 0 4096 = 241 := by
      have hw : arrow_ipc_checked_get_le32_typed br 0 = 4294967295 :=
        byte_le32_eval br 0 _ _ _ _ (hbg 0 (by omega) (by omega)) (hbg 1 (by omega) (by omega))
          (hbg 2 (by omega) (by omega)) (hbg 3 (by omega) (by omega))
      have hml : arrow_ipc_checked_get_le32_typed br (0 + 4) = 120 :=
        byte_le32_eval br 4 _ _ _ _ (hbg 4 (by omega) (by omega)) (hbg 5 (by omega) (by omega))
          (hbg 6 (by omega) (by omega)) (hbg 7 (by omega) (by omega))
      unfold arrow_ipc_checked_parse_stream_prefix_typed; dsimp only; rw [dite_eq_right (by omega), hw, hml]; decide
    have hrt : arrow_ipc_checked_fb_root_typed br 8 128 = -5 := by
      have hu : arrow_ipc_checked_get_le32_typed br 8 = 200 :=
        byte_le32_eval br 8 _ _ _ _ (hbg 8 (by omega) (by omega)) (hbg 9 (by omega) (by omega))
          (hbg 10 (by omega) (by omega)) (hbg 11 (by omega) (by omega))
      unfold arrow_ipc_checked_fb_root_typed; dsimp only; rw [dite_eq_right (by omega), hu]; decide
    have hsm : arrow_ipc_checked_validate_schema_msg_typed br 8 128 0 16
        arrow_ipc_checked_arrow_meta_new_typed =
        arrow_ipc_checked_meta_fail_typed arrow_ipc_checked_arrow_meta_new_typed (-5) := by
      unfold arrow_ipc_checked_validate_schema_msg_typed; dsimp only; rw [hrt]; decide
    change arrow_ipc_checked_arrow_validate_typed br 0 296 0 16 16 100 16 4096 4096 = -5
    unfold arrow_ipc_checked_arrow_validate_typed arrow_ipc_checked_arrow_validate_into_typed; dsimp only
    rw [dite_eq_right (by decide),
        dite_eq_right (by simp only [hcb, Bool.not_true, ↓reduceDIte]; decide),
        dite_eq_right (by omega),
        dite_eq_right (by simp only [show (296 - 0 : Int) ≥ 6 by omega, hm0, ↓reduceDIte]; decide),
        dite_eq_right (by decide)]
    simp only [hpre, show ¬ ((241 : Int) < 0) by omega,
               show (if _h : Int.fmod (241 : Int) 2 = 1 then (8 : Int) else 4) = 8 by decide,
               show arrow_ipc_checked_div_pos_typed 241 2 = 120 by decide,
               show ¬ ((120 : Int) = 0) by omega,
               show (0 + 8 : Int) = 8 by omega, show (8 + 120 : Int) = 128 by omega, hsm,
               show arrow_ipc_checked_get_i64_typed (arrow_ipc_checked_meta_fail_typed arrow_ipc_checked_arrow_meta_new_typed (-5)) 0 < 0 by decide,
               ↓reduceDIte]
    decide
  have h6 := witness_err_neg6_public
  -- -7: ERR-BAD-MSG-ORDER (EOS-only stream missing leading Schema)
  have h7 : arrow_ipc_checked_arrow_validate_typed
      (sparseBuf 8 (fun k => if k < 4 then 255 else 0)) 0 8 0 16 16 100 16 4096 4096 = -7 := by
    let eb := sparseBuf 8 (fun k => if k < 4 then 255 else 0)
    have hbg : ∀ k : Int, 0 ≤ k → k < 8 →
        arrow_ipc_checked_get_u8_typed eb k = if k.toNat < 4 then 255 else 0 := by
      intro k hk0 hk1; apply sparseBuf_get 8 _ k hk0 hk1
      · split <;> omega
      · split <;> omega
    have hcb : arrow_ipc_checked_check_bounds_typed (aU8VecLenTyped eb) 0 8 = true := by
      rw [sparseBuf_len]; decide
    have hm0 : arrow_ipc_checked_match_arrow1_p_typed eb 0 = false := by
      unfold arrow_ipc_checked_match_arrow1_p_typed; rw [hbg 0 (by omega) (by omega)]; decide
    have hpre : arrow_ipc_checked_parse_stream_prefix_typed eb 0 8 0 4096 = 1 := by
      have hw : arrow_ipc_checked_get_le32_typed eb 0 = 4294967295 :=
        byte_le32_eval eb 0 255 255 255 255 (hbg 0 (by omega) (by omega)) (hbg 1 (by omega) (by omega))
          (hbg 2 (by omega) (by omega)) (hbg 3 (by omega) (by omega))
      have hml : arrow_ipc_checked_get_le32_typed eb (0 + 4) = 0 :=
        byte_le32_eval eb 4 0 0 0 0 (hbg 4 (by omega) (by omega)) (hbg 5 (by omega) (by omega))
          (hbg 6 (by omega) (by omega)) (hbg 7 (by omega) (by omega))
      unfold arrow_ipc_checked_parse_stream_prefix_typed; dsimp only; rw [dite_eq_right (by omega), hw, hml]; decide
    change arrow_ipc_checked_arrow_validate_typed eb 0 8 0 16 16 100 16 4096 4096 = -7
    unfold arrow_ipc_checked_arrow_validate_typed arrow_ipc_checked_arrow_validate_into_typed; dsimp only
    simp only [hcb, hm0, hpre,
               show ¬ (aI64VecLenTyped arrow_ipc_checked_arrow_meta_new_typed < 10) by decide,
               show arrow_ipc_checked_arrow_flags_valid_p_typed 0 = true by decide,
               show (if _h : Int.fmod (1 : Int) 2 = 1 then (8 : Int) else 4) = 8 by decide,
               show arrow_ipc_checked_div_pos_typed 1 2 = 0 by decide,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    decide
  have h8 := witness_err_neg8_public
  have h9 := witness_err_neg9_public
  -- -10: ERR-LIMIT-EXCEEDED (`max_messages = 1` on 2-message stream)
  have h10 : arrow_ipc_checked_arrow_validate_typed witnessV5StreamBuf 0 296 30 1 16 100 16 4096 4096 = -10 := by
    have hloop : arrow_ipc_checked_scan_stream_loop_typed witnessV5StreamBuf 0 128 296 30 1 100 16 4096 4096
        1 2 0 0 0 [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 168 (by omega) =
        arrow_ipc_checked_meta_fail_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] (-10) := by
      rw [arrow_ipc_checked_scan_stream_loop_typed]
      simp only [show ¬ ((128 : Int) ≥ 296) by omega, show ¬ ((168 : Int) ≤ 0) by omega,
                 hs_pre2, show ¬ ((289 : Int) < 0) by omega,
                 show (if _h : Int.fmod (289 : Int) 2 = 1 then (8 : Int) else 4) = 8 by decide,
                 show arrow_ipc_checked_div_pos_typed 289 2 = 144 by decide, ↓reduceDIte]
      decide
    unfold arrow_ipc_checked_arrow_validate_typed arrow_ipc_checked_arrow_validate_into_typed; dsimp only
    simp only [hs_cb, hs_nomag, hs_pre1,
               show (if _h : Int.fmod (241 : Int) 2 = 1 then (8 : Int) else 4) = 8 by decide,
               show arrow_ipc_checked_div_pos_typed 241 2 = 120 by decide,
               show (0 + 8 : Int) = 8 by omega, show (8 + 120 : Int) = 128 by omega,
               show (296 - 128 : Int) = 168 by omega, hs_sch,
               show arrow_ipc_checked_meta_write_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 0 4 0 1 1 0 0 0 0 0 =
                    [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 0 = 15 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 1 = 4 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 2 = 0 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 3 = 1 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 4 = 1 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 5 = 2 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 6 = 0 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 7 = 0 by decide,
               hloop, ↓reduceDIte]
    decide
  -- -11: ERR-BOMB-BUDGET (`max_body_bytes = 4` on 8-byte RecordBatch body)
  have h11 : arrow_ipc_checked_arrow_validate_typed witnessV5StreamBuf 0 296 30 16 16 100 16 4096 4 = -11 := by
    have hcbv := canonical_batch_valid witnessV5StreamBuf [0, 4, 0, 1, 2, 1, 0, 0, 8, 0] 136 30
      (by omega) (by decide) (by decide) (by decide) (by decide) (by decide) (fun r hr => by
        rw [hsg (136 + (r : Int)) (by omega) (by omega), show (136 + (r : Int)).toNat = 136 + r by omega])
    rcases hcbv with ⟨hroot, hmver, hht, hhtbl, hbl, hkv, _⟩
    rw [show (136 + 144 : Int) = 280 by omega] at hroot hmver hht hhtbl hbl hkv
    have hstep_bomb : arrow_ipc_checked_step_stream_msg_typed witnessV5StreamBuf 136 280 30 100 16 4 16
        1 2 0 0 0 [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] =
        arrow_ipc_checked_meta_fail_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] (-11) := by
      unfold arrow_ipc_checked_step_stream_msg_typed; dsimp only
      simp only [hroot, hmver, hht, hhtbl, hbl, hkv,
                 show arrow_ipc_checked_check_version_typed 4 30 = 0 by decide, ↓reduceDIte]
      decide
    have hloop : arrow_ipc_checked_scan_stream_loop_typed witnessV5StreamBuf 0 128 296 30 16 100 16 4096 4
        1 2 0 0 0 [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] 168 (by omega) =
        arrow_ipc_checked_meta_fail_typed [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] (-11) := by
      rw [arrow_ipc_checked_scan_stream_loop_typed]
      simp only [show ¬ ((128 : Int) ≥ 296) by omega, show ¬ ((168 : Int) ≤ 0) by omega,
                 hs_pre2, show ¬ ((289 : Int) < 0) by omega,
                 show (if _h : Int.fmod (289 : Int) 2 = 1 then (8 : Int) else 4) = 8 by decide,
                 show arrow_ipc_checked_div_pos_typed 289 2 = 144 by decide,
                 show (128 + 8 : Int) = 136 by omega, show (136 + 144 : Int) = 280 by omega,
                 show (296 - 280 : Int) = 16 by omega, hstep_bomb, ↓reduceDIte]
      decide
    unfold arrow_ipc_checked_arrow_validate_typed arrow_ipc_checked_arrow_validate_into_typed; dsimp only
    simp only [hs_cb, hs_nomag, hs_pre1,
               show (if _h : Int.fmod (241 : Int) 2 = 1 then (8 : Int) else 4) = 8 by decide,
               show arrow_ipc_checked_div_pos_typed 241 2 = 120 by decide,
               show (0 + 8 : Int) = 8 by omega, show (8 + 120 : Int) = 128 by omega,
               show (296 - 128 : Int) = 168 by omega, hs_sch,
               show arrow_ipc_checked_meta_write_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 0 4 0 1 1 0 0 0 0 0 =
                    [0, 4, 0, 1, 1, 0, 0, 0, 0, 0] by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 0 = 15 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 1 = 4 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 2 = 0 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 3 = 1 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 4 = 1 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 5 = 2 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 6 = 0 by decide,
               show arrow_ipc_checked_get_i64_typed [15, 4, 0, 1, 1, 2, 0, 0, 0, 0] 7 = 0 by decide,
               hloop, ↓reduceDIte]
    decide
  -- -12: ERR-DST-TOO-SMALL (public encoder check & untouched dst)
  have h12 : arrow_ipc_checked_arrow_encode_min_stream_check_typed 10 3 4 295 0 = -12 ∧
      arrow_ipc_checked_arrow_encode_min_stream_into_typed witnessCanarySrcBuf 3 4
        (sparseBuf 295 (fun _ => 170)) 0 = sparseBuf 295 (fun _ => 170) := by
    refine ⟨by decide, ?_⟩
    exact arrow_encode_min_stream_into_fail_untouched_universal witnessCanarySrcBuf
      (sparseBuf 295 (fun _ => 170)) 3 4 0
      (Or.inr (by unfold witnessCanarySrcBuf; rw [sparseBuf_len, sparseBuf_len]; decide))
  exact ⟨h1, h2, h3, h4, h5, h6, h7, h8, h9, h10, h11, h12⟩
private theorem put_u8_ref_ite (out : List Int) (p b j : Int)
    (hp0 : 0 ≤ p) (hp1 : p < aU8VecLenTyped out) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) (hj : 0 ≤ j) :
    aU8VecRefTyped (arrow_ipc_checked_put_u8_typed out p b) j =
      if j = p then b else aU8VecRefTyped out j := by
  by_cases h : j = p
  · subst h; simp only [↓reduceIte]; exact put_u8_ref_same out j b hp0 hp1 hb0 hb1
  · simp only [h, ↓reduceIte]; exact put_u8_ref_ne out p j b hj h

private theorem put_le16_ref_ite_small (out : List Int) (p v j : Int)
    (hp0 : 0 ≤ p) (hp1 : p + 2 ≤ aU8VecLenTyped out) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) (hj : 0 ≤ j) :
    aU8VecRefTyped (arrow_ipc_checked_put_le16_typed out p v) j =
      if j = p then v else if j = p + 1 then 0 else aU8VecRefTyped out j := by
  unfold arrow_ipc_checked_put_le16_typed arrow_ipc_checked_div_pos_typed
  simp only [show ¬ ((256 : Int) ≤ 0) by omega, ↓reduceDIte, Int.fdiv_eq_ediv, Int.fmod_eq_emod,
             show (0 : Int) ≤ 256 by omega, true_or, ↓reduceIte, Int.add_zero, Int.sub_zero,
             show v % 256 = v by omega, show v / 256 % 256 = 0 by omega]
  rw [put_u8_ref_ite _ (p + 1) 0 j (by omega) (by rw [put_u8_len]; omega) (by omega) (by omega) hj,
      put_u8_ref_ite _ p v j hp0 (by omega) hv0 hv1 hj]
  split <;> split <;> first | rfl | omega

private theorem put_le32_ref_ite_small (out : List Int) (p v j : Int)
    (hp0 : 0 ≤ p) (hp1 : p + 4 ≤ aU8VecLenTyped out) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) (hj : 0 ≤ j) :
    aU8VecRefTyped (arrow_ipc_checked_put_le32_typed out p v) j =
      if j = p then v else if p + 1 ≤ j ∧ j < p + 4 then 0 else aU8VecRefTyped out j := by
  unfold arrow_ipc_checked_put_le32_typed arrow_ipc_checked_div_pos_typed
  simp only [show ¬ ((256 : Int) ≤ 0) by omega, show ¬ ((65536 : Int) ≤ 0) by omega,
             show ¬ ((16777216 : Int) ≤ 0) by omega, ↓reduceDIte, Int.fdiv_eq_ediv, Int.fmod_eq_emod,
             show (0 : Int) ≤ 256 by omega, show (0 : Int) ≤ 65536 by omega, show (0 : Int) ≤ 16777216 by omega,
             true_or, ↓reduceIte, Int.add_zero, Int.sub_zero,
             show v % 256 = v by omega, show v / 256 % 256 = 0 by omega,
             show v / 65536 % 256 = 0 by omega, show v / 16777216 % 256 = 0 by omega]
  rw [put_u8_ref_ite _ (p + 3) 0 j (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega) hj,
      put_u8_ref_ite _ (p + 2) 0 j (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega) hj,
      put_u8_ref_ite _ (p + 1) 0 j (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega) hj,
      put_u8_ref_ite _ p v j hp0 (by omega) hv0 hv1 hj]
  by_cases h0 : j = p
  · subst h0; simp only [show ¬ (j = j + 3) by omega, show ¬ (j = j + 2) by omega,
                         show ¬ (j = j + 1) by omega, ↓reduceIte]
  · by_cases h1 : p + 1 ≤ j ∧ j < p + 4
    · have : j = p + 3 ∨ j = p + 2 ∨ j = p + 1 := by omega
      rcases this with rfl | rfl | rfl <;>
        simp only [h0, h1, and_self, show ¬ (p + 1 = p + 3) by omega, show ¬ (p + 1 = p + 2) by omega,
                   show ¬ (p + 2 = p + 3) by omega, ↓reduceIte]
    · simp only [h0, h1, show ¬ (j = p + 3) by omega, show ¬ (j = p + 2) by omega,
                 show ¬ (j = p + 1) by omega, ↓reduceIte]

private theorem put_le32_ref_ite_ff (out : List Int) (p j : Int)
    (hp0 : 0 ≤ p) (hp1 : p + 4 ≤ aU8VecLenTyped out) (hj : 0 ≤ j) :
    aU8VecRefTyped (arrow_ipc_checked_put_le32_typed out p 4294967295) j =
      if p ≤ j ∧ j < p + 4 then 255 else aU8VecRefTyped out j := by
  unfold arrow_ipc_checked_put_le32_typed arrow_ipc_checked_div_pos_typed
  have h0 : Int.fmod (4294967295 : Int) 256 = 255 := by decide
  have h1 : Int.fmod (Int.fdiv (4294967295 : Int) 256) 256 = 255 := by decide
  have h2 : Int.fmod (Int.fdiv (4294967295 : Int) 65536) 256 = 255 := by decide
  have h3 : Int.fmod (Int.fdiv (4294967295 : Int) 16777216) 256 = 255 := by decide
  simp only [show ¬ ((256 : Int) ≤ 0) by omega, show ¬ ((65536 : Int) ≤ 0) by omega,
             show ¬ ((16777216 : Int) ≤ 0) by omega, ↓reduceDIte, h0, h1, h2, h3]
  rw [put_u8_ref_ite _ (p + 3) 255 j (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega) hj,
      put_u8_ref_ite _ (p + 2) 255 j (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega) hj,
      put_u8_ref_ite _ (p + 1) 255 j (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega) hj,
      put_u8_ref_ite _ p 255 j hp0 (by omega) (by omega) (by omega) hj]
  by_cases hr : p ≤ j ∧ j < p + 4
  · simp only [hr, and_self, ↓reduceIte]
    split
    · rfl
    · split
      · rfl
      · split
        · rfl
        · split
          · rfl
          · omega
  · simp only [hr, show ¬ (j = p + 3) by omega, show ¬ (j = p + 2) by omega,
               show ¬ (j = p + 1) by omega, show ¬ (j = p) by omega, ↓reduceIte]

private theorem put_le64_ref_ite_small (out : List Int) (p v j : Int)
    (hp0 : 0 ≤ p) (hp1 : p + 8 ≤ aU8VecLenTyped out) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) (hj : 0 ≤ j) :
    aU8VecRefTyped (arrow_ipc_checked_put_le64_typed out p v) j =
      if j = p then v else if p + 1 ≤ j ∧ j < p + 8 then 0 else aU8VecRefTyped out j := by
  unfold arrow_ipc_checked_put_le64_typed arrow_ipc_checked_div_pos_typed
  simp only [show ¬ ((4294967296 : Int) ≤ 0) by omega, ↓reduceDIte, Int.fdiv_eq_ediv, Int.fmod_eq_emod,
             show (0 : Int) ≤ 4294967296 by omega, true_or, ↓reduceIte, Int.add_zero, Int.sub_zero,
             show v % 4294967296 = v by omega, show v / 4294967296 = 0 by omega]
  rw [put_le32_ref_ite_small _ (p + 4) 0 j (by omega) (by rw [put_le32_len]; omega) (by omega) (by omega) hj,
      put_le32_ref_ite_small _ p v j hp0 (by omega) hv0 hv1 hj]
  by_cases h0 : j = p
  · subst h0; simp only [show ¬ (j = j + 4) by omega, show ¬ (j + 4 + 1 ≤ j ∧ j < j + 4 + 4) by omega, ↓reduceIte]
  · by_cases h1 : p + 1 ≤ j ∧ j < p + 8
    · simp only [h0, h1, and_self, ↓reduceIte]
      by_cases h4 : j = p + 4
      · simp only [h4, ↓reduceIte]
      · by_cases h5 : p + 4 + 1 ≤ j ∧ j < p + 4 + 4
        · simp only [h4, h5, and_self, ↓reduceIte]
        · have h3 : p + 1 ≤ j ∧ j < p + 4 := by omega
          simp only [h4, h5, h3, and_self, ↓reduceIte]
    · simp only [h0, h1, show ¬ (j = p + 4) by omega, show ¬ (p + 4 + 1 ≤ j ∧ j < p + 4 + 4) by omega,
                 show ¬ (p + 1 ≤ j ∧ j < p + 4) by omega, ↓reduceIte]

private def tbl1 (f : Nat → Int) (c : Nat) (v : Int) (m : Nat) : Int :=
  if m = c then v else f m

private def tbl2 (f : Nat → Int) (c : Nat) (v : Int) (m : Nat) : Int :=
  if m = c then v else if m = c + 1 then 0 else f m

private def tbl4 (f : Nat → Int) (c : Nat) (v : Int) (m : Nat) : Int :=
  if m = c then v else if c + 1 ≤ m ∧ m < c + 4 then 0 else f m

private def tbl4FF (f : Nat → Int) (c : Nat) (m : Nat) : Int :=
  if c ≤ m ∧ m < c + 4 then 255 else f m

private def tbl8 (f : Nat → Int) (c : Nat) (v : Int) (m : Nat) : Int :=
  if m = c then v else if c + 1 ≤ m ∧ m < c + 8 then 0 else f m

private theorem put_u8_tbl (out : List Int) (wp p b : Int) (c : Nat) (f : Nat → Int) (m : Nat)
    (hwp : 0 ≤ wp) (hp : p = wp + (c : Int)) (hfit : p < aU8VecLenTyped out)
    (hb0 : 0 ≤ b) (hb1 : b ≤ 255) (hf : aU8VecRefTyped out (wp + (m : Int)) = f m) :
    aU8VecRefTyped (arrow_ipc_checked_put_u8_typed out p b) (wp + (m : Int)) = tbl1 f c b m := by
  rw [put_u8_ref_ite out p b (wp + (m : Int)) (by omega) hfit hb0 hb1 (by omega), hf]
  unfold tbl1; by_cases h : m = c
  · simp only [h, hp, ↓reduceIte]
  · simp only [h, show ¬ (wp + (m : Int) = p) by omega, ↓reduceIte]

private theorem put_le16_tbl (out : List Int) (wp p v : Int) (c : Nat) (f : Nat → Int) (m : Nat)
    (hwp : 0 ≤ wp) (hp : p = wp + (c : Int)) (hfit : p + 2 ≤ aU8VecLenTyped out)
    (hv0 : 0 ≤ v) (hv1 : v ≤ 255) (hf : aU8VecRefTyped out (wp + (m : Int)) = f m) :
    aU8VecRefTyped (arrow_ipc_checked_put_le16_typed out p v) (wp + (m : Int)) = tbl2 f c v m := by
  rw [put_le16_ref_ite_small out p v (wp + (m : Int)) (by omega) hfit hv0 hv1 (by omega), hf]
  unfold tbl2; by_cases h : m = c
  · simp only [h, hp, ↓reduceIte]
  · by_cases h1 : m = c + 1
    · subst h1
      simp only [show wp + ((c + 1 : Nat) : Int) = p + 1 by omega,
                 show ¬ (p + 1 = p) by omega, show ¬ (c + 1 = c) by omega, ↓reduceIte]
    · simp only [h, h1, show ¬ (wp + (m : Int) = p) by omega,
                 show ¬ (wp + (m : Int) = p + 1) by omega, ↓reduceIte]

private theorem put_le32_tbl (out : List Int) (wp p v : Int) (c : Nat) (f : Nat → Int) (m : Nat)
    (hwp : 0 ≤ wp) (hp : p = wp + (c : Int)) (hfit : p + 4 ≤ aU8VecLenTyped out)
    (hv0 : 0 ≤ v) (hv1 : v ≤ 255) (hf : aU8VecRefTyped out (wp + (m : Int)) = f m) :
    aU8VecRefTyped (arrow_ipc_checked_put_le32_typed out p v) (wp + (m : Int)) = tbl4 f c v m := by
  rw [put_le32_ref_ite_small out p v (wp + (m : Int)) (by omega) hfit hv0 hv1 (by omega), hf]
  unfold tbl4; by_cases h : m = c
  · simp only [h, hp, ↓reduceIte]
  · by_cases h1 : c + 1 ≤ m ∧ m < c + 4
    · simp only [h, h1, and_self, show ¬ (wp + (m : Int) = p) by omega,
                 show p + 1 ≤ wp + (m : Int) ∧ wp + (m : Int) < p + 4 by omega, ↓reduceIte]
    · simp only [h, h1, show ¬ (wp + (m : Int) = p) by omega,
                 show ¬ (p + 1 ≤ wp + (m : Int) ∧ wp + (m : Int) < p + 4) by omega, ↓reduceIte]

private theorem put_le32_ff_tbl (out : List Int) (wp p : Int) (c : Nat) (f : Nat → Int) (m : Nat)
    (hwp : 0 ≤ wp) (hp : p = wp + (c : Int)) (hfit : p + 4 ≤ aU8VecLenTyped out)
    (hf : aU8VecRefTyped out (wp + (m : Int)) = f m) :
    aU8VecRefTyped (arrow_ipc_checked_put_le32_typed out p 4294967295) (wp + (m : Int)) = tbl4FF f c m := by
  rw [put_le32_ref_ite_ff out p (wp + (m : Int)) (by omega) hfit (by omega), hf]
  unfold tbl4FF; by_cases h1 : c ≤ m ∧ m < c + 4
  · simp only [h1, and_self, show p ≤ wp + (m : Int) ∧ wp + (m : Int) < p + 4 by omega, ↓reduceIte]
  · simp only [h1, show ¬ (p ≤ wp + (m : Int) ∧ wp + (m : Int) < p + 4) by omega, ↓reduceIte]

private theorem put_le64_tbl (out : List Int) (wp p v : Int) (c : Nat) (f : Nat → Int) (m : Nat)
    (hwp : 0 ≤ wp) (hp : p = wp + (c : Int)) (hfit : p + 8 ≤ aU8VecLenTyped out)
    (hv0 : 0 ≤ v) (hv1 : v ≤ 255) (hf : aU8VecRefTyped out (wp + (m : Int)) = f m) :
    aU8VecRefTyped (arrow_ipc_checked_put_le64_typed out p v) (wp + (m : Int)) = tbl8 f c v m := by
  rw [put_le64_ref_ite_small out p v (wp + (m : Int)) (by omega) hfit hv0 hv1 (by omega), hf]
  unfold tbl8; by_cases h : m = c
  · simp only [h, hp, ↓reduceIte]
  · by_cases h1 : c + 1 ≤ m ∧ m < c + 8
    · simp only [h, h1, and_self, show ¬ (wp + (m : Int) = p) by omega,
                 show p + 1 ≤ wp + (m : Int) ∧ wp + (m : Int) < p + 8 by omega, ↓reduceIte]
    · simp only [h, h1, show ¬ (wp + (m : Int) = p) by omega,
                 show ¬ (p + 1 ≤ wp + (m : Int) ∧ wp + (m : Int) < p + 8) by omega, ↓reduceIte]

private def schemaTbl : Nat → Int :=
  let t0 : Nat → Int := fun _ => 0
  let t1 := tbl4 (tbl4FF t0 0) 4 120
  let t2 := tbl2 (tbl2 (tbl2 (tbl2 (tbl2 (tbl2 (tbl4 t1 8 16) 12 12) 14 24) 16 4) 18 6) 20 8) 22 16
  let t3 := tbl4 (tbl1 (tbl2 (tbl4 t2 24 12) 28 4) 30 1) 32 24
  let t4 := tbl4 (tbl4 (tbl4 (tbl4 (tbl2 (tbl2 (tbl2 (tbl2 t3 48 8) 50 12) 52 4) 54 8) 56 8) 64 4) 68 1) 72 16
  let t5 := tbl4 (tbl1 (tbl4 (tbl4 (tbl2 (tbl2 (tbl2 (tbl2 (tbl2 t4 76 12) 78 16) 80 4) 84 8) 86 12) 88 12) 92 12) 96 2) 100 20
  tbl4 (tbl4 (tbl2 (tbl2 (tbl2 (tbl1 (tbl4 t5 104 1) 108 98) 112 8) 114 8) 116 4) 120 8) 124 8

private def batchHdrTbl : Nat → Int :=
  let t0 : Nat → Int := fun _ => 0
  let t1 := tbl4 (tbl4FF t0 0) 4 144
  let t2 := tbl2 (tbl2 (tbl2 (tbl2 (tbl2 (tbl2 (tbl4 t1 8 16) 12 12) 14 24) 16 4) 18 6) 20 8) 22 16
  let t3 := tbl8 (tbl4 (tbl1 (tbl2 (tbl4 t2 24 12) 28 4) 30 3) 32 32) 40 8
  let t4 := tbl2 (tbl2 (tbl2 (tbl2 (tbl2 t3 48 10) 50 24) 52 8) 54 16) 56 20
  let t5 := tbl4 (tbl4 (tbl8 (tbl4 t4 64 16) 72 4) 80 12) 84 32
  tbl8 (tbl4 (tbl8 (tbl4 t5 92 1) 96 4) 116 2) 144 4

private def allTblEq (f g : Nat → Int) : Nat → Bool
  | 0 => true
  | n + 1 => decide (f n = g n) && allTblEq f g n

private theorem allTblEq_sound (f g : Nat → Int) :
    ∀ n : Nat, allTblEq f g n = true → ∀ m : Nat, m < n → f m = g m
  | 0, _, _, hm => absurd hm (Nat.not_lt_zero _)
  | n + 1, h, m, hm => by
    unfold allTblEq at h
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    by_cases hmn : m = n
    · subst hmn; exact h.1
    · exact allTblEq_sound f g n h.2 m (by omega)

private theorem schemaTbl_eq_v5StreamByte (m : Nat) (hm : m < 128) :
    schemaTbl m = v5StreamByte m :=
  allTblEq_sound schemaTbl v5StreamByte 128 (by decide) m hm

private theorem batchHdrTbl_eq_v5StreamByte (m : Nat) (hm : m < 152) :
    batchHdrTbl m = v5StreamByte (128 + m) :=
  allTblEq_sound batchHdrTbl (fun k => v5StreamByte (128 + k)) 152 (by decide) m hm

private theorem write_min_schema_byte (dst : List Int) (wp : Int) (m : Nat) (hm : m < 128)
    (hwp : 0 ≤ wp) (hfit : wp + 128 ≤ aU8VecLenTyped dst) :
    aU8VecRefTyped (arrow_ipc_checked_write_min_schema_typed dst wp) (wp + (m : Int)) = v5StreamByte m := by
  rw [← schemaTbl_eq_v5StreamByte m hm]
  unfold arrow_ipc_checked_write_min_schema_typed schemaTbl
  dsimp only
  have hl0 : aU8VecLenTyped (arrow_ipc_checked_zero_range_loop_typed dst wp 0 128 128 (by omega)) = aU8VecLenTyped dst :=
    zero_range_loop_len dst wp 0 128 128 (by omega)
  have hr0 : aU8VecRefTyped (arrow_ipc_checked_zero_range_loop_typed dst wp 0 128 128 (by omega)) (wp + (m : Int)) = 0 := by
    rw [zero_range_loop_ref dst wp 0 128 128 (wp + (m : Int)) (by omega) hwp (by omega) hfit (by omega)]
    simp only [show wp + 0 ≤ wp + (m : Int) ∧ wp + (m : Int) < wp + 128 ∧ wp + (m : Int) < wp + 0 + 128 by omega,
               and_self, ↓reduceIte]
  have s1 : ∀ x : List Int, ∀ f : Nat → Int, aU8VecLenTyped x = aU8VecLenTyped dst →
      aU8VecRefTyped x (wp + (m : Int)) = f m →
      aU8VecRefTyped (arrow_ipc_checked_put_le32_typed (arrow_ipc_checked_put_le32_typed x wp 4294967295) (wp + 4) 120) (wp + (m : Int)) =
        tbl4 (tbl4FF f 0) 4 120 m := fun x f hx hf =>
    put_le32_tbl _ wp _ _ 4 _ m hwp (by omega) (by rw [put_le32_len, hx]; omega) (by omega) (by omega)
      (put_le32_ff_tbl x wp wp 0 f m hwp (by omega) (by rw [hx]; omega) hf)
  have s2 : ∀ x : List Int, ∀ f : Nat → Int, aU8VecLenTyped x = aU8VecLenTyped dst →
      aU8VecRefTyped x (wp + (m : Int)) = f m →
      aU8VecRefTyped (arrow_ipc_checked_put_le16_typed (arrow_ipc_checked_put_le16_typed (arrow_ipc_checked_put_le16_typed
        (arrow_ipc_checked_put_le16_typed (arrow_ipc_checked_put_le16_typed (arrow_ipc_checked_put_le16_typed
          (arrow_ipc_checked_put_le32_typed x (wp + 8) 16) (wp + 8 + 4) 12) (wp + 8 + 6) 24)
        (wp + 8 + 8) 4) (wp + 8 + 10) 6) (wp + 8 + 12) 8) (wp + 8 + 14) 16) (wp + (m : Int)) =
        tbl2 (tbl2 (tbl2 (tbl2 (tbl2 (tbl2 (tbl4 f 8 16) 12 12) 14 24) 16 4) 18 6) 20 8) 22 16 m := fun x f hx hf => by
    apply put_le16_tbl _ wp _ _ 22 _ m hwp (by omega) (by simp only [put_le16_len, put_le32_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 20 _ m hwp (by omega) (by simp only [put_le16_len, put_le32_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 18 _ m hwp (by omega) (by simp only [put_le16_len, put_le32_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 16 _ m hwp (by omega) (by simp only [put_le16_len, put_le32_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 14 _ m hwp (by omega) (by simp only [put_le16_len, put_le32_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 12 _ m hwp (by omega) (by simp only [put_le32_len, hx]; omega) (by omega) (by omega)
    exact put_le32_tbl x wp _ _ 8 f m hwp (by omega) (by rw [hx]; omega) (by omega) (by omega) hf
  have s3 : ∀ x : List Int, ∀ f : Nat → Int, aU8VecLenTyped x = aU8VecLenTyped dst →
      aU8VecRefTyped x (wp + (m : Int)) = f m →
      aU8VecRefTyped (arrow_ipc_checked_put_le32_typed (arrow_ipc_checked_put_u8_typed
        (arrow_ipc_checked_put_le16_typed (arrow_ipc_checked_put_le32_typed x (wp + 8 + 16) 12)
          (wp + 8 + 20) 4) (wp + 8 + 22) 1) (wp + 8 + 24) 24) (wp + (m : Int)) =
        tbl4 (tbl1 (tbl2 (tbl4 f 24 12) 28 4) 30 1) 32 24 m := fun x f hx hf => by
    apply put_le32_tbl _ wp _ _ 32 _ m hwp (by omega) (by simp only [put_le32_len, put_le16_len, put_u8_len, hx]; omega) (by omega) (by omega)
    apply put_u8_tbl _ wp _ _ 30 _ m hwp (by omega) (by simp only [put_le32_len, put_le16_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 28 _ m hwp (by omega) (by simp only [put_le32_len, hx]; omega) (by omega) (by omega)
    exact put_le32_tbl x wp _ _ 24 f m hwp (by omega) (by rw [hx]; omega) (by omega) (by omega) hf
  have s4 : ∀ x : List Int, ∀ f : Nat → Int, aU8VecLenTyped x = aU8VecLenTyped dst →
      aU8VecRefTyped x (wp + (m : Int)) = f m →
      aU8VecRefTyped (arrow_ipc_checked_put_le32_typed (arrow_ipc_checked_put_le32_typed (arrow_ipc_checked_put_le32_typed
        (arrow_ipc_checked_put_le32_typed (arrow_ipc_checked_put_le16_typed (arrow_ipc_checked_put_le16_typed
          (arrow_ipc_checked_put_le16_typed (arrow_ipc_checked_put_le16_typed x (wp + 8 + 40) 8)
            (wp + 8 + 42) 12) (wp + 8 + 44) 4) (wp + 8 + 46) 8) (wp + 8 + 48) 8)
        (wp + 8 + 56) 4) (wp + 8 + 60) 1) (wp + 8 + 64) 16) (wp + (m : Int)) =
        tbl4 (tbl4 (tbl4 (tbl4 (tbl2 (tbl2 (tbl2 (tbl2 f 48 8) 50 12) 52 4) 54 8) 56 8) 64 4) 68 1) 72 16 m := fun x f hx hf => by
    apply put_le32_tbl _ wp _ _ 72 _ m hwp (by omega) (by simp only [put_le32_len, put_le16_len, hx]; omega) (by omega) (by omega)
    apply put_le32_tbl _ wp _ _ 68 _ m hwp (by omega) (by simp only [put_le32_len, put_le16_len, hx]; omega) (by omega) (by omega)
    apply put_le32_tbl _ wp _ _ 64 _ m hwp (by omega) (by simp only [put_le32_len, put_le16_len, hx]; omega) (by omega) (by omega)
    apply put_le32_tbl _ wp _ _ 56 _ m hwp (by omega) (by simp only [put_le16_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 54 _ m hwp (by omega) (by simp only [put_le16_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 52 _ m hwp (by omega) (by simp only [put_le16_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 50 _ m hwp (by omega) (by simp only [put_le16_len, hx]; omega) (by omega) (by omega)
    exact put_le16_tbl x wp _ _ 48 f m hwp (by omega) (by rw [hx]; omega) (by omega) (by omega) hf
  have s5 : ∀ x : List Int, ∀ f : Nat → Int, aU8VecLenTyped x = aU8VecLenTyped dst →
      aU8VecRefTyped x (wp + (m : Int)) = f m →
      aU8VecRefTyped (arrow_ipc_checked_put_le32_typed (arrow_ipc_checked_put_u8_typed (arrow_ipc_checked_put_le32_typed
        (arrow_ipc_checked_put_le32_typed (arrow_ipc_checked_put_le16_typed (arrow_ipc_checked_put_le16_typed
          (arrow_ipc_checked_put_le16_typed (arrow_ipc_checked_put_le16_typed (arrow_ipc_checked_put_le16_typed x
            (wp + 8 + 68) 12) (wp + 8 + 70) 16) (wp + 8 + 72) 4) (wp + 8 + 76) 8)
          (wp + 8 + 78) 12) (wp + 8 + 80) 12) (wp + 8 + 84) 12) (wp + 8 + 88) 2) (wp + 8 + 92) 20) (wp + (m : Int)) =
        tbl4 (tbl1 (tbl4 (tbl4 (tbl2 (tbl2 (tbl2 (tbl2 (tbl2 f 76 12) 78 16) 80 4) 84 8) 86 12) 88 12) 92 12) 96 2) 100 20 m := fun x f hx hf => by
    apply put_le32_tbl _ wp _ _ 100 _ m hwp (by omega) (by simp only [put_le32_len, put_le16_len, put_u8_len, hx]; omega) (by omega) (by omega)
    apply put_u8_tbl _ wp _ _ 96 _ m hwp (by omega) (by simp only [put_le32_len, put_le16_len, hx]; omega) (by omega) (by omega)
    apply put_le32_tbl _ wp _ _ 92 _ m hwp (by omega) (by simp only [put_le32_len, put_le16_len, hx]; omega) (by omega) (by omega)
    apply put_le32_tbl _ wp _ _ 88 _ m hwp (by omega) (by simp only [put_le16_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 86 _ m hwp (by omega) (by simp only [put_le16_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 84 _ m hwp (by omega) (by simp only [put_le16_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 80 _ m hwp (by omega) (by simp only [put_le16_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 78 _ m hwp (by omega) (by simp only [put_le16_len, hx]; omega) (by omega) (by omega)
    exact put_le16_tbl x wp _ _ 76 f m hwp (by omega) (by rw [hx]; omega) (by omega) (by omega) hf
  have s6 : ∀ x : List Int, ∀ f : Nat → Int, aU8VecLenTyped x = aU8VecLenTyped dst →
      aU8VecRefTyped x (wp + (m : Int)) = f m →
      aU8VecRefTyped (arrow_ipc_checked_put_le32_typed (arrow_ipc_checked_put_le32_typed (arrow_ipc_checked_put_le16_typed
        (arrow_ipc_checked_put_le16_typed (arrow_ipc_checked_put_le16_typed (arrow_ipc_checked_put_u8_typed
          (arrow_ipc_checked_put_le32_typed x (wp + 8 + 96) 1) (wp + 8 + 100) 98) (wp + 8 + 104) 8)
        (wp + 8 + 106) 8) (wp + 8 + 108) 4) (wp + 8 + 112) 8) (wp + 8 + 116) 8) (wp + (m : Int)) =
        tbl4 (tbl4 (tbl2 (tbl2 (tbl2 (tbl1 (tbl4 f 104 1) 108 98) 112 8) 114 8) 116 4) 120 8) 124 8 m := fun x f hx hf => by
    apply put_le32_tbl _ wp _ _ 124 _ m hwp (by omega) (by simp only [put_le32_len, put_le16_len, put_u8_len, hx]; omega) (by omega) (by omega)
    apply put_le32_tbl _ wp _ _ 120 _ m hwp (by omega) (by simp only [put_le32_len, put_le16_len, put_u8_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 116 _ m hwp (by omega) (by simp only [put_le32_len, put_le16_len, put_u8_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 114 _ m hwp (by omega) (by simp only [put_le32_len, put_le16_len, put_u8_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 112 _ m hwp (by omega) (by simp only [put_le32_len, put_u8_len, hx]; omega) (by omega) (by omega)
    apply put_u8_tbl _ wp _ _ 108 _ m hwp (by omega) (by simp only [put_le32_len, hx]; omega) (by omega) (by omega)
    exact put_le32_tbl x wp _ _ 104 f m hwp (by omega) (by rw [hx]; omega) (by omega) (by omega) hf
  apply s6 _ _ (by simp only [put_le32_len, put_le16_len, put_u8_len, hl0])
  apply s5 _ _ (by simp only [put_le32_len, put_le16_len, put_u8_len, hl0])
  apply s4 _ _ (by simp only [put_le32_len, put_le16_len, put_u8_len, hl0])
  apply s3 _ _ (by simp only [put_le32_len, put_le16_len, put_u8_len, hl0])
  apply s2 _ _ (by simp only [put_le32_len, hl0])
  exact s1 _ (fun _ => 0) hl0 hr0

private theorem write_min_batch_hdr_byte (dst : List Int) (wp : Int) (m : Nat) (hm : m < 152)
    (hwp : 0 ≤ wp) (hfit : wp + 152 ≤ aU8VecLenTyped dst) :
    aU8VecRefTyped (arrow_ipc_checked_write_min_batch_hdr_typed dst wp 4 8) (wp + (m : Int)) =
      v5StreamByte (128 + m) := by
  rw [← batchHdrTbl_eq_v5StreamByte m hm]
  unfold arrow_ipc_checked_write_min_batch_hdr_typed batchHdrTbl
  dsimp only
  have hl0 : aU8VecLenTyped (arrow_ipc_checked_zero_range_loop_typed dst wp 0 152 152 (by omega)) = aU8VecLenTyped dst :=
    zero_range_loop_len dst wp 0 152 152 (by omega)
  have hr0 : aU8VecRefTyped (arrow_ipc_checked_zero_range_loop_typed dst wp 0 152 152 (by omega)) (wp + (m : Int)) = 0 := by
    rw [zero_range_loop_ref dst wp 0 152 152 (wp + (m : Int)) (by omega) hwp (by omega) hfit (by omega)]
    simp only [show wp + 0 ≤ wp + (m : Int) ∧ wp + (m : Int) < wp + 152 ∧ wp + (m : Int) < wp + 0 + 152 by omega,
               and_self, ↓reduceIte]
  have s1 : ∀ x : List Int, ∀ f : Nat → Int, aU8VecLenTyped x = aU8VecLenTyped dst →
      aU8VecRefTyped x (wp + (m : Int)) = f m →
      aU8VecRefTyped (arrow_ipc_checked_put_le32_typed (arrow_ipc_checked_put_le32_typed x wp 4294967295) (wp + 4) 144) (wp + (m : Int)) =
        tbl4 (tbl4FF f 0) 4 144 m := fun x f hx hf =>
    put_le32_tbl _ wp _ _ 4 _ m hwp (by omega) (by rw [put_le32_len, hx]; omega) (by omega) (by omega)
      (put_le32_ff_tbl x wp wp 0 f m hwp (by omega) (by rw [hx]; omega) hf)
  have s2 : ∀ x : List Int, ∀ f : Nat → Int, aU8VecLenTyped x = aU8VecLenTyped dst →
      aU8VecRefTyped x (wp + (m : Int)) = f m →
      aU8VecRefTyped (arrow_ipc_checked_put_le16_typed (arrow_ipc_checked_put_le16_typed (arrow_ipc_checked_put_le16_typed
        (arrow_ipc_checked_put_le16_typed (arrow_ipc_checked_put_le16_typed (arrow_ipc_checked_put_le16_typed
          (arrow_ipc_checked_put_le32_typed x (wp + 8) 16) (wp + 8 + 4) 12) (wp + 8 + 6) 24)
        (wp + 8 + 8) 4) (wp + 8 + 10) 6) (wp + 8 + 12) 8) (wp + 8 + 14) 16) (wp + (m : Int)) =
        tbl2 (tbl2 (tbl2 (tbl2 (tbl2 (tbl2 (tbl4 f 8 16) 12 12) 14 24) 16 4) 18 6) 20 8) 22 16 m := fun x f hx hf => by
    apply put_le16_tbl _ wp _ _ 22 _ m hwp (by omega) (by simp only [put_le16_len, put_le32_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 20 _ m hwp (by omega) (by simp only [put_le16_len, put_le32_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 18 _ m hwp (by omega) (by simp only [put_le16_len, put_le32_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 16 _ m hwp (by omega) (by simp only [put_le16_len, put_le32_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 14 _ m hwp (by omega) (by simp only [put_le16_len, put_le32_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 12 _ m hwp (by omega) (by simp only [put_le32_len, hx]; omega) (by omega) (by omega)
    exact put_le32_tbl x wp _ _ 8 f m hwp (by omega) (by rw [hx]; omega) (by omega) (by omega) hf
  have s3 : ∀ x : List Int, ∀ f : Nat → Int, aU8VecLenTyped x = aU8VecLenTyped dst →
      aU8VecRefTyped x (wp + (m : Int)) = f m →
      aU8VecRefTyped (arrow_ipc_checked_put_le64_typed (arrow_ipc_checked_put_le32_typed (arrow_ipc_checked_put_u8_typed
        (arrow_ipc_checked_put_le16_typed (arrow_ipc_checked_put_le32_typed x (wp + 8 + 16) 12)
          (wp + 8 + 20) 4) (wp + 8 + 22) 3) (wp + 8 + 24) 32) (wp + 8 + 32) 8) (wp + (m : Int)) =
        tbl8 (tbl4 (tbl1 (tbl2 (tbl4 f 24 12) 28 4) 30 3) 32 32) 40 8 m := fun x f hx hf => by
    apply put_le64_tbl _ wp _ _ 40 _ m hwp (by omega) (by simp only [put_le32_len, put_le16_len, put_u8_len, hx]; omega) (by omega) (by omega)
    apply put_le32_tbl _ wp _ _ 32 _ m hwp (by omega) (by simp only [put_le32_len, put_le16_len, put_u8_len, hx]; omega) (by omega) (by omega)
    apply put_u8_tbl _ wp _ _ 30 _ m hwp (by omega) (by simp only [put_le32_len, put_le16_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 28 _ m hwp (by omega) (by simp only [put_le32_len, hx]; omega) (by omega) (by omega)
    exact put_le32_tbl x wp _ _ 24 f m hwp (by omega) (by rw [hx]; omega) (by omega) (by omega) hf
  have s4 : ∀ x : List Int, ∀ f : Nat → Int, aU8VecLenTyped x = aU8VecLenTyped dst →
      aU8VecRefTyped x (wp + (m : Int)) = f m →
      aU8VecRefTyped (arrow_ipc_checked_put_le16_typed (arrow_ipc_checked_put_le16_typed (arrow_ipc_checked_put_le16_typed
        (arrow_ipc_checked_put_le16_typed (arrow_ipc_checked_put_le16_typed x (wp + 8 + 40) 10)
          (wp + 8 + 42) 24) (wp + 8 + 44) 8) (wp + 8 + 46) 16) (wp + 8 + 48) 20) (wp + (m : Int)) =
        tbl2 (tbl2 (tbl2 (tbl2 (tbl2 f 48 10) 50 24) 52 8) 54 16) 56 20 m := fun x f hx hf => by
    apply put_le16_tbl _ wp _ _ 56 _ m hwp (by omega) (by simp only [put_le16_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 54 _ m hwp (by omega) (by simp only [put_le16_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 52 _ m hwp (by omega) (by simp only [put_le16_len, hx]; omega) (by omega) (by omega)
    apply put_le16_tbl _ wp _ _ 50 _ m hwp (by omega) (by simp only [put_le16_len, hx]; omega) (by omega) (by omega)
    exact put_le16_tbl x wp _ _ 48 f m hwp (by omega) (by rw [hx]; omega) (by omega) (by omega) hf
  have s5 : ∀ x : List Int, ∀ f : Nat → Int, aU8VecLenTyped x = aU8VecLenTyped dst →
      aU8VecRefTyped x (wp + (m : Int)) = f m →
      aU8VecRefTyped (arrow_ipc_checked_put_le32_typed (arrow_ipc_checked_put_le32_typed (arrow_ipc_checked_put_le64_typed
        (arrow_ipc_checked_put_le32_typed x (wp + 8 + 56) 16) (wp + 8 + 64) 4)
        (wp + 8 + 72) 12) (wp + 8 + 76) 32) (wp + (m : Int)) =
        tbl4 (tbl4 (tbl8 (tbl4 f 64 16) 72 4) 80 12) 84 32 m := fun x f hx hf => by
    apply put_le32_tbl _ wp _ _ 84 _ m hwp (by omega) (by simp only [put_le64_len, put_le32_len, hx]; omega) (by omega) (by omega)
    apply put_le32_tbl _ wp _ _ 80 _ m hwp (by omega) (by simp only [put_le64_len, put_le32_len, hx]; omega) (by omega) (by omega)
    apply put_le64_tbl _ wp _ _ 72 _ m hwp (by omega) (by simp only [put_le32_len, hx]; omega) (by omega) (by omega)
    exact put_le32_tbl x wp _ _ 64 f m hwp (by omega) (by rw [hx]; omega) (by omega) (by omega) hf
  have s6 : ∀ x : List Int, ∀ f : Nat → Int, aU8VecLenTyped x = aU8VecLenTyped dst →
      aU8VecRefTyped x (wp + (m : Int)) = f m →
      aU8VecRefTyped (arrow_ipc_checked_put_le64_typed (arrow_ipc_checked_put_le32_typed (arrow_ipc_checked_put_le64_typed
        (arrow_ipc_checked_put_le32_typed x (wp + 8 + 84) 1) (wp + 8 + 88) 4)
        (wp + 8 + 108) 2) (wp + 8 + 136) 4) (wp + (m : Int)) =
        tbl8 (tbl4 (tbl8 (tbl4 f 92 1) 96 4) 116 2) 144 4 m := fun x f hx hf => by
    apply put_le64_tbl _ wp _ _ 144 _ m hwp (by omega) (by simp only [put_le64_len, put_le32_len, hx]; omega) (by omega) (by omega)
    apply put_le32_tbl _ wp _ _ 116 _ m hwp (by omega) (by simp only [put_le64_len, put_le32_len, hx]; omega) (by omega) (by omega)
    apply put_le64_tbl _ wp _ _ 96 _ m hwp (by omega) (by simp only [put_le32_len, hx]; omega) (by omega) (by omega)
    exact put_le32_tbl x wp _ _ 92 f m hwp (by omega) (by rw [hx]; omega) (by omega) (by omega) hf
  apply s6 _ _ (by simp only [put_le64_len, put_le32_len, put_le16_len, put_u8_len, hl0])
  apply s5 _ _ (by simp only [put_le64_len, put_le32_len, put_le16_len, put_u8_len, hl0])
  apply s4 _ _ (by simp only [put_le64_len, put_le32_len, put_le16_len, put_u8_len, hl0])
  apply s3 _ _ (by simp only [put_le32_len, put_le16_len, hl0])
  apply s2 _ _ (by simp only [put_le32_len, hl0])
  exact s1 _ (fun _ => 0) hl0 hr0

/-- Theorem 27 (Concrete Witness 4): Canonical `arrow-encode-min-stream-into` at **non-zero
    `pay_off = 3`** and **non-zero `wp = 5`** with `0xAA` (`170`) prefix/suffix canaries, proving
    canaries untouched, exact payload bytes copied, AND full roundtrip through `arrow-validate-into`
    returning `rc = 0`, `arrow-valid? = true`, and exact 10-slot metadata `[0,4,0,1,2,1,0,4,8,296]`! -/
theorem witness_encode_nonzero_off_wp_canary_roundtrip_end_to_end :
    let dst1 := arrow_ipc_checked_arrow_encode_min_stream_into_typed
                  witnessCanarySrcBuf 3 4 witnessCanaryDstBuf 5
    aU8VecLenTyped dst1 = 306 ∧
    (∀ j : Int, 0 ≤ j → j < 5 → aU8VecRefTyped dst1 j = 170) ∧
    (∀ j : Int, 301 ≤ j → j < 306 → aU8VecRefTyped dst1 j = 170) ∧
    aU8VecRefTyped dst1 285 = 11 ∧ aU8VecRefTyped dst1 286 = 22 ∧
    aU8VecRefTyped dst1 287 = 33 ∧ aU8VecRefTyped dst1 288 = 44 ∧
    let res := arrow_ipc_checked_arrow_validate_into_typed dst1 5 301 30
                 16 16 100 16 4096 4096 arrow_ipc_checked_arrow_meta_new_typed
    arrow_ipc_checked_arrow_meta_rc_typed res = 0 ∧
    arrow_ipc_checked_arrow_valid_p_typed dst1 5 301 30 16 16 100 16 4096 4096 = true ∧
    aI64VecRefTyped res 0 = 0 ∧ aI64VecRefTyped res 1 = 4 ∧ aI64VecRefTyped res 2 = 0 ∧
    aI64VecRefTyped res 3 = 1 ∧ aI64VecRefTyped res 4 = 2 ∧ aI64VecRefTyped res 5 = 1 ∧
    aI64VecRefTyped res 6 = 0 ∧ aI64VecRefTyped res 7 = 4 ∧ aI64VecRefTyped res 8 = 8 ∧
    aI64VecRefTyped res 9 = 296 := by
  dsimp only
  have hchk : arrow_ipc_checked_arrow_encode_min_stream_check_typed
      (aU8VecLenTyped witnessCanarySrcBuf) 3 4 (aU8VecLenTyped witnessCanaryDstBuf) 5 = 0 := by
    unfold witnessCanarySrcBuf witnessCanaryDstBuf; rw [sparseBuf_len, sparseBuf_len]; decide
  have hcan := arrow_encode_min_stream_into_canary_and_framing_universal
    witnessCanarySrcBuf witnessCanaryDstBuf 3 4 5 hchk
  have hsrc_bytes : ∀ k : Int, 0 ≤ k → k < 4 →
      0 ≤ aU8VecRefTyped witnessCanarySrcBuf (3 + k) ∧
      aU8VecRefTyped witnessCanarySrcBuf (3 + k) ≤ 255 := by
    intro k hk0 hk1
    unfold witnessCanarySrcBuf
    rw [sparseBuf_ref 10 _ (3 + k) (by omega) (by omega) (by split <;> omega) (by split <;> omega)]
    split <;> omega
  have hpay := arrow_encode_min_stream_into_payload_identity_universal
    witnessCanarySrcBuf witnessCanaryDstBuf 3 4 5 hchk hsrc_bytes
  have hdst_len : aU8VecLenTyped witnessCanaryDstBuf = 306 := sparseBuf_len 306 _
  have hlen1 : aU8VecLenTyped (arrow_ipc_checked_arrow_encode_min_stream_into_typed
      witnessCanarySrcBuf 3 4 witnessCanaryDstBuf 5) = 306 := by rw [hcan.1, hdst_len]
  have hp0 : aU8VecRefTyped (arrow_ipc_checked_arrow_encode_min_stream_into_typed
      witnessCanarySrcBuf 3 4 witnessCanaryDstBuf 5) 285 = 11 := by
    have := hpay.1 0 (by omega) (by omega)
    rw [show (5 + 280 + 0 : Int) = 285 by omega] at this; rw [this]
    exact sparseBuf_ref 10 _ 3 (by omega) (by omega) (by decide) (by decide)
  have hp1 : aU8VecRefTyped (arrow_ipc_checked_arrow_encode_min_stream_into_typed
      witnessCanarySrcBuf 3 4 witnessCanaryDstBuf 5) 286 = 22 := by
    have := hpay.1 1 (by omega) (by omega)
    rw [show (5 + 280 + 1 : Int) = 286 by omega] at this; rw [this]
    exact sparseBuf_ref 10 _ 4 (by omega) (by omega) (by decide) (by decide)
  have hp2 : aU8VecRefTyped (arrow_ipc_checked_arrow_encode_min_stream_into_typed
      witnessCanarySrcBuf 3 4 witnessCanaryDstBuf 5) 287 = 33 := by
    have := hpay.1 2 (by omega) (by omega)
    rw [show (5 + 280 + 2 : Int) = 287 by omega] at this; rw [this]
    exact sparseBuf_ref 10 _ 5 (by omega) (by omega) (by decide) (by decide)
  have hp3 : aU8VecRefTyped (arrow_ipc_checked_arrow_encode_min_stream_into_typed
      witnessCanarySrcBuf 3 4 witnessCanaryDstBuf 5) 288 = 44 := by
    have := hpay.1 3 (by omega) (by omega)
    rw [show (5 + 280 + 3 : Int) = 288 by omega] at this; rw [this]
    exact sparseBuf_ref 10 _ 6 (by omega) (by omega) (by decide) (by decide)
  have hrt : let dst1 := arrow_ipc_checked_arrow_encode_min_stream_into_typed
               witnessCanarySrcBuf 3 4 witnessCanaryDstBuf 5
             let res := arrow_ipc_checked_arrow_validate_into_typed dst1 5 (5 + 296) 30
               16 16 100 16 4096 4096 arrow_ipc_checked_arrow_meta_new_typed
             arrow_ipc_checked_arrow_meta_rc_typed res = 0 ∧
             arrow_ipc_checked_arrow_valid_p_typed dst1 5 (5 + 296) 30 16 16 100 16 4096 4096 = true ∧
             aI64VecRefTyped res 0 = 0 ∧ aI64VecRefTyped res 1 = 4 ∧ aI64VecRefTyped res 2 = 0 ∧
             aI64VecRefTyped res 3 = 1 ∧ aI64VecRefTyped res 4 = 2 ∧ aI64VecRefTyped res 5 = 1 ∧
             aI64VecRefTyped res 6 = 0 ∧ aI64VecRefTyped res 7 = 4 ∧ aI64VecRefTyped res 8 = 8 ∧
             aI64VecRefTyped res 9 = 296 := by
    apply v5_stream_valid_of_bytes _ 5 (by omega) (by rw [hlen1]; omega)
    intro m hm
    rw [get_u8_in_bounds _ (5 + (m : Int)) (by omega) (by rw [hlen1]; omega)]
    by_cases h1 : m < 128
    · unfold arrow_ipc_checked_arrow_encode_min_stream_into_typed
      have hg : ¬ ((if _h : (4 : Int) < 0 then true
          else decide (arrow_ipc_checked_arrow_encode_min_stream_check_typed
            (aU8VecLenTyped witnessCanarySrcBuf) 3 4 (aU8VecLenTyped witnessCanaryDstBuf) 5 < 0)) = true) := by
        rw [hchk]; decide
      rw [dite_eq_right hg]
      have hpad4 : arrow_ipc_checked_pad8_typed 4 = 8 := by decide
      simp only [hpad4]
      rw [put_le32_ref_outside _ _ _ _ (by omega) (by omega),
          put_le32_ref_outside _ _ _ _ (by omega) (by omega),
          dite_eq_right (by omega),
          zero_range_loop_ref _ _ _ _ _ _ (by omega) (by omega) (by omega)
            (by rw [copy_range_loop_len, write_min_batch_hdr_len, write_min_schema_len, hdst_len]; omega) (by omega)]
      simp only [show ¬ (5 + 280 + 4 + 0 ≤ 5 + (m : Int) ∧ 5 + (m : Int) < 5 + 280 + 4 + (8 - 4) ∧
                         5 + (m : Int) < 5 + 280 + 4 + 0 + (8 - 4)) by omega, ↓reduceIte]
      rw [copy_range_loop_outside _ _ _ _ _ _ _ _ (by omega) (by omega) (by omega),
          write_min_batch_hdr_outside _ _ _ _ _ (by omega) (by rw [write_min_schema_len, hdst_len]; omega) (by omega) (by omega)]
      by_cases h109 : m = 109
      · subst h109
        unfold arrow_ipc_checked_write_min_schema_typed; dsimp only
        repeat (first
          | rw [put_le32_ref_outside _ _ _ _ (by omega) (by omega)]
          | rw [put_le16_ref_outside _ _ _ _ (by omega) (by omega)]
          | rw [put_u8_ref_ne _ _ _ _ (by omega) (by omega)])
        rw [zero_range_loop_ref witnessCanaryDstBuf 5 0 128 128 (5 + (109 : Nat)) (by omega)
              (by omega) (by omega) (by rw [hdst_len]; omega) (by omega)]
        decide
      · exact write_min_schema_byte witnessCanaryDstBuf 5 m h1 (by omega) (by rw [hdst_len]; omega)
    · by_cases h2 : m < 280
      · unfold arrow_ipc_checked_arrow_encode_min_stream_into_typed
        have hg : ¬ ((if _h : (4 : Int) < 0 then true
            else decide (arrow_ipc_checked_arrow_encode_min_stream_check_typed
              (aU8VecLenTyped witnessCanarySrcBuf) 3 4 (aU8VecLenTyped witnessCanaryDstBuf) 5 < 0)) = true) := by
          rw [hchk]; decide
        rw [dite_eq_right hg]
        have hpad4 : arrow_ipc_checked_pad8_typed 4 = 8 := by decide
        simp only [hpad4]
        rw [put_le32_ref_outside _ _ _ _ (by omega) (by omega),
            put_le32_ref_outside _ _ _ _ (by omega) (by omega),
            dite_eq_right (by omega),
            zero_range_loop_ref _ _ _ _ _ _ (by omega) (by omega) (by omega)
              (by rw [copy_range_loop_len, write_min_batch_hdr_len, write_min_schema_len, hdst_len]; omega) (by omega)]
        simp only [show ¬ (5 + 280 + 4 + 0 ≤ 5 + (m : Int) ∧ 5 + (m : Int) < 5 + 280 + 4 + (8 - 4) ∧
                           5 + (m : Int) < 5 + 280 + 4 + 0 + (8 - 4)) by omega, ↓reduceIte]
        rw [copy_range_loop_outside _ _ _ _ _ _ _ _ (by omega) (by omega) (by omega)]
        rw [show (5 + (m : Int)) = (5 + 128) + ((m - 128 : Nat) : Int) by omega]
        have hb := write_min_batch_hdr_byte (arrow_ipc_checked_write_min_schema_typed witnessCanaryDstBuf 5)
          (5 + 128) (m - 128) (by omega) (by omega) (by rw [write_min_schema_len, hdst_len]; omega)
        rwa [show 128 + (m - 128) = m by omega] at hb
      · by_cases h3 : m < 284
        · have hcases : m = 280 ∨ m = 281 ∨ m = 282 ∨ m = 283 := by omega
          rcases hcases with rfl | rfl | rfl | rfl
          · exact hp0
          · exact hp1
          · exact hp2
          · exact hp3
        · by_cases h4 : m < 288
          · have hpad4 : arrow_ipc_checked_pad8_typed 4 = 8 := by decide
            have hp := hpay.2 ((m : Int) - 284) (by omega) (by rw [hpad4]; omega)
            rw [show (5 + 280 + 4 + ((m : Int) - 284)) = 5 + (m : Int) by omega] at hp
            rw [hp]
            have hcases : m = 284 ∨ m = 285 ∨ m = 286 ∨ m = 287 := by omega
            rcases hcases with rfl | rfl | rfl | rfl <;> rfl
          · unfold arrow_ipc_checked_arrow_encode_min_stream_into_typed
            have hg : ¬ ((if _h : (4 : Int) < 0 then true
                else decide (arrow_ipc_checked_arrow_encode_min_stream_check_typed
                  (aU8VecLenTyped witnessCanarySrcBuf) 3 4 (aU8VecLenTyped witnessCanaryDstBuf) 5 < 0)) = true) := by
              rw [hchk]; decide
            rw [dite_eq_right hg]
            have hpad4 : arrow_ipc_checked_pad8_typed 4 = 8 := by decide
            simp only [hpad4]
            have hd4_len : aU8VecLenTyped
                (if _h : (8 - 4 : Int) ≤ 0 then
                  arrow_ipc_checked_copy_range_loop_typed witnessCanarySrcBuf 3
                    (arrow_ipc_checked_write_min_batch_hdr_typed
                      (arrow_ipc_checked_write_min_schema_typed witnessCanaryDstBuf 5) (5 + 128) 4 8)
                    (5 + 280) 0 4 4 (by omega)
                else
                  arrow_ipc_checked_zero_range_loop_typed
                    (arrow_ipc_checked_copy_range_loop_typed witnessCanarySrcBuf 3
                      (arrow_ipc_checked_write_min_batch_hdr_typed
                        (arrow_ipc_checked_write_min_schema_typed witnessCanaryDstBuf 5) (5 + 128) 4 8)
                      (5 + 280) 0 4 4 (by omega))
                    (5 + 280 + 4) 0 (8 - 4) (8 - 4) (by omega)) = 306 := by
              rw [dite_eq_right (by omega), zero_range_loop_len, copy_range_loop_len,
                  write_min_batch_hdr_len, write_min_schema_len, hdst_len]
            rw [put_le32_ref_ite_small _ (5 + 280 + 8 + 4) 0 (5 + (m : Int)) (by omega)
                  (by rw [put_le32_len, hd4_len]; omega) (by omega) (by omega) (by omega),
                put_le32_ref_ite_ff _ (5 + 280 + 8) (5 + (m : Int)) (by omega) (by rw [hd4_len]; omega) (by omega)]
            have hcases : m = 288 ∨ m = 289 ∨ m = 290 ∨ m = 291 ∨ m = 292 ∨ m = 293 ∨ m = 294 ∨ m = 295 := by omega
            rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
            all_goals repeat (split <;> first | rfl | omega)
  refine ⟨hlen1, ?_, ?_, hp0, hp1, hp2, hp3, hrt⟩
  · intro j hj0 hj5
    rw [hcan.2.1 j hj0 (Or.inl hj5)]
    exact sparseBuf_ref 306 _ j hj0 (by omega) (by omega) (by omega)
  · intro j hj1 hj2
    have hneed : (5 + (288 + arrow_ipc_checked_pad8_typed 4) : Int) = 301 := by decide
    rw [hcan.2.1 j (by omega) (Or.inr (by rw [hneed]; omega))]
    exact sparseBuf_ref 306 _ j (by omega) hj2 (by omega) (by omega)


/-- Theorem 28: Field parameters and leaf validation. Precision and time units are
    checked even for schema-only messages. Referenced strings and type ID vectors
    cannot be skipped, nor can a present dictionary index or a negative dimension. -/
theorem arrow_parameter_checks_universal (buf : List Int) (s e t ep bits : Int) :
    (arrow_ipc_checked_decimal_max_prec_typed bits =
      if bits = 32 then 9 else if bits = 64 then 18 else if bits = 128 then 38 else if bits = 256 then 76 else 0) ∧
    (let p := arrow_ipc_checked_fb_get_i16_typed buf s e t 0 0
     arrow_ipc_checked_validate_type_table_typed buf s e 3 t =
       if p = -99999 then -5 else if p < 0 ∨ p > 2 then -7 else 0) ∧
    (let u := arrow_ipc_checked_fb_get_i16_typed buf s e t 0 1
     let w := arrow_ipc_checked_fb_get_i32_typed buf s e t 1 32
     arrow_ipc_checked_validate_type_table_typed buf s e 9 t =
       if u = -99999 ∨ w = -9999999999 then -5
       else if (w = 32 ∧ u ≥ 0 ∧ u ≤ 1) ∨ (w = 64 ∧ u ≥ 2 ∧ u ≤ 3) then 0 else -7) ∧
    (let v := arrow_ipc_checked_fb_ref_target_typed buf s e t 1
     v > 0 → arrow_ipc_checked_fb_string_ok_p_typed buf s e v = false →
       arrow_ipc_checked_validate_type_table_typed buf s e 10 t = -5) ∧
    (let v := arrow_ipc_checked_fb_ref_target_typed buf s e t 1
     let u := arrow_ipc_checked_fb_get_i16_typed buf s e t 0 0
     v > 0 → 0 ≤ u → u ≤ 1 → arrow_ipc_checked_fb_vector_len_typed buf s e v 4 4 < 0 →
       arrow_ipc_checked_validate_type_table_typed buf s e 14 t = -5) ∧
    (let ix := arrow_ipc_checked_fb_subtable_typed buf s e t 1
     ix > 0 → arrow_ipc_checked_validate_int_table_typed buf s e ix < 0 →
       arrow_ipc_checked_validate_dict_encoding_typed buf s e t < 0) ∧
    (let v := arrow_ipc_checked_fb_ref_target_typed buf s e t 1
     arrow_ipc_checked_fb_verify_table_typed buf s e (ep + arrow_ipc_checked_get_le32_typed buf ep) = t →
     v > 0 → arrow_ipc_checked_fb_string_ok_p_typed buf s e v = false →
       arrow_ipc_checked_validate_kv_at_typed buf s e ep = -5) ∧
    (arrow_ipc_checked_fb_verify_table_typed buf s e (ep + arrow_ipc_checked_get_le32_typed buf ep) = t →
     arrow_ipc_checked_fb_get_u60_typed buf s e t 0 0 < 0 →
       arrow_ipc_checked_validate_tensor_dim_at_typed buf s e ep < 0) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · simp only [arrow_ipc_checked_decimal_max_prec_typed, dite_eq_ite]
  · simp only [arrow_ipc_checked_validate_type_table_typed, Int.reduceEq, ↓reduceDIte,
               Bool.or_eq_true, decide_eq_true_eq, dite_eq_ite]
    rfl
  · simp only [arrow_ipc_checked_validate_type_table_typed, Int.reduceEq, ↓reduceDIte,
               Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, dite_eq_ite, and_assoc]
    rfl
  · dsimp only; intro hv hbad
    simp only [arrow_ipc_checked_validate_type_table_typed, Int.reduceEq, ↓reduceDIte, hv, hbad, Bool.not_false]
    split <;> rfl
  · dsimp only; intro hv lo hi hbad
    let v := arrow_ipc_checked_fb_ref_target_typed buf s e t 1
    let u := arrow_ipc_checked_fb_get_i16_typed buf s e t 0 0
    change v > 0 at hv
    change 0 ≤ u at lo
    change u ≤ 1 at hi
    simp only [arrow_ipc_checked_validate_type_table_typed, Int.reduceEq, ↓reduceDIte, hbad,
      show u ≠ -99999 by omega, show v ≠ -5 by omega, show ¬ (u < 0) by omega,
      show ¬ (u > 1) by omega, show v ≠ 0 by omega, decide_false, Bool.or_false, Bool.false_eq_true]
    split; · rfl
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega), dite_eq_right (by omega)]
  · dsimp only; intro hi hbad
    unfold arrow_ipc_checked_validate_dict_encoding_typed; dsimp only
    split; · omega
    split; · omega
    simp only [Int.ne_of_gt hi, hbad, ↓reduceDIte]
  · dsimp only; intro ht hv hbad
    unfold arrow_ipc_checked_validate_kv_at_typed; dsimp only
    rw [ht]; simp only [hv, hbad, Bool.not_false, ↓reduceDIte]
    repeat' first | rfl | split
  · intro ht hn
    unfold arrow_ipc_checked_validate_tensor_dim_at_typed; dsimp only
    rw [ht]; simp only [hn, ↓reduceDIte]
    repeat' first | omega | split

/-- Theorem 29: Per-field and per-message accounting. All schema slots, including
    the prior variadic mode and dictionary set, participate in the fold. Dictionary
    frames union the exact ID into the seen set and increment the dictionary count. -/
theorem arrow_accounting_universal (buf mt : List Int) (s e tt t bit kv cv n seen flags rows nodes body rest req : Int)
    (has inside file : Bool) :
    (arrow_ipc_checked_type_own_buffers_typed 17 n = 2 ∧ arrow_ipc_checked_type_own_buffers_typed 26 n = 3 ∧
     arrow_ipc_checked_type_own_buffers_typed 14 1 = 2 ∧ arrow_ipc_checked_type_own_buffers_typed 14 0 = 1 ∧
     arrow_ipc_checked_type_buf_mode_typed 23 = 1 ∧ arrow_ipc_checked_type_buf_mode_typed 24 = 1) ∧
    (arrow_ipc_checked_merge_buf_mode_typed tt n = if tt > n then tt else n) ∧
    (let mode := if _h : tt = 14 then arrow_ipc_checked_fb_get_i16_typed buf s e t 0 0 else 0
     let get := arrow_ipc_checked_get_i64_typed mt
     let put := arrow_ipc_checked_put_i64_typed
     let m := put (put mt 0 (get 0 - 1)) 1 kv
     let m := put m 4 (if _h : inside then get 4 else get 4 + 1)
     let m := put m 5 (if _h : inside then get 5 else get 5 + (if _h : has then 2 else arrow_ipc_checked_type_own_buffers_typed tt mode))
     let m := put m 6 (if _h : inside || has then get 6 else arrow_ipc_checked_merge_buf_mode_typed (get 6) (arrow_ipc_checked_type_buf_mode_typed tt))
     let m := put m 7 (if _h : has then aFxOrInt (get 7) bit else get 7)
     arrow_ipc_checked_field_commit_meta_typed buf s e tt t has bit kv cv n inside mt =
       put (put m 8 (if _h : n > 0 then cv else 0)) 9 (if _h : inside || has then 1 else 0)) ∧
    (let delta := arrow_ipc_checked_fb_get_u8_typed buf s e t 2 0
     let known := decide (aFxAndInt seen (arrow_ipc_checked_dict_batch_id_bit_typed buf s e t) > 0)
     arrow_ipc_checked_dict_order_ok_p_typed buf s e t seen file =
       (decide (delta < 0) || (decide (delta = 1) && known) || (decide (delta = 0) && !(file && known)))) ∧
    (let root := arrow_ipc_checked_fb_root_typed buf s e
     let tbl := arrow_ipc_checked_fb_subtable_typed buf s e root 2
     let len := arrow_ipc_checked_fb_get_u60_typed buf s e root 3 0
     let ver := arrow_ipc_checked_fb_get_i16_typed buf s e root 0 0
     root ≥ 0 → arrow_ipc_checked_fb_get_u8_typed buf s e root 1 0 = 2 → tbl > 0 →
     arrow_ipc_checked_msg_seen_dmask_typed buf s e seen = aFxOrInt seen (arrow_ipc_checked_dict_batch_id_bit_typed buf s e tbl) ∧
     (ver ≠ -99999 → arrow_ipc_checked_check_version_typed ver flags ≥ 0 →
      arrow_ipc_checked_validate_kv_vec_typed buf s e root 4 (e - s) ≥ 0 → len ≥ 0 → len % 8 = 0 → len ≤ rest →
      len ≤ body - arrow_ipc_checked_get_i64_typed mt 8 →
      let plus := fun k x => arrow_ipc_checked_get_i64_typed mt k + x
      let m := arrow_ipc_checked_put_i64_typed (arrow_ipc_checked_put_i64_typed
        (arrow_ipc_checked_put_i64_typed mt 4 (plus 4 1)) 6 (plus 6 1)) 8 (plus 8 len)
      arrow_ipc_checked_step_stream_msg_typed buf s e flags rows nodes body rest n cv tt req seen mt =
        if _h : arrow_ipc_checked_dict_order_ok_p_typed buf s e tbl seen false then
          arrow_ipc_checked_validate_dict_batch_typed buf s e tbl len flags rows nodes req m
        else arrow_ipc_checked_meta_fail_typed m (-8))) := by
  refine ⟨⟨rfl, rfl, rfl, rfl, rfl, rfl⟩, ?_, ?_, ?_, ?_⟩
  · simp only [arrow_ipc_checked_merge_buf_mode_typed, dite_eq_ite]
  · simp only [arrow_ipc_checked_field_commit_meta_typed]
  · simp only [arrow_ipc_checked_dict_order_ok_p_typed]
  · dsimp only; intro hr ht hb
    constructor
    · simp only [arrow_ipc_checked_msg_seen_dmask_typed, Int.not_lt.mpr hr, ht,
                 Int.not_le.mpr hb, ↓reduceDIte]
    · intro hv hc hk hl ha he hf
      unfold arrow_ipc_checked_step_stream_msg_typed; dsimp only
      rw [dite_eq_right (by omega), ht]
      rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega),
          dite_eq_right (by omega), dite_eq_right (by omega),
          dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega),
          dite_eq_right (by simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq,
            decide_eq_false_iff_not, Int.fmod_eq_emod]; omega), dite_eq_right (by omega),
          dite_eq_right (by decide), dite_eq_left rfl]

/-- Theorem 30: A matched pair of fields has equal names, nullability, type tag,
    dictionary identity and arity; its type data must also match. For integers
    both width and signedness matter. The child step visits descendants before
    siblings, threading the remaining byte budget through both calls. -/
theorem arrow_schema_reconcile_universal (buf : List Int) (s e p f g q n k r : Int) (hr : r > 0) :
    (arrow_ipc_checked_type_params_match_p_typed buf s e p f g q 2 = true ↔
       arrow_ipc_checked_fb_get_i32_typed buf s e p 0 0 = arrow_ipc_checked_fb_get_i32_typed buf f g q 0 0 ∧
       arrow_ipc_checked_fb_get_u8_typed buf s e p 1 0 = arrow_ipc_checked_fb_get_u8_typed buf f g q 1 0) ∧
    (let a := p + arrow_ipc_checked_get_le32_typed buf p
     let b := q + arrow_ipc_checked_get_le32_typed buf q
     let d := arrow_ipc_checked_fb_subtable_typed buf s e a 4
     let h := arrow_ipc_checked_fb_subtable_typed buf f g b 4
     let idOf := fun start stop dt => if _h : dt = (0 : Int) then 0 else
       let x := arrow_ipc_checked_fb_field_off_typed buf start stop dt 0 8
       if _h : x ≤ 0 then 0 else arrow_ipc_checked_get_le_dict_id_typed buf x
     let arity := fun x => if _h : x = (0 : Int) then 0 else arrow_ipc_checked_get_le32_typed buf x
     let sv := arrow_ipc_checked_fb_ref_target_typed buf s e a 5
     let fv := arrow_ipc_checked_fb_ref_target_typed buf f g b 5
     let name := arrow_ipc_checked_fb_strings_match_typed buf (arrow_ipc_checked_fb_ref_target_typed buf s e a 0)
       (arrow_ipc_checked_fb_ref_target_typed buf f g b 0) k
     let tag := arrow_ipc_checked_fb_get_u8_typed buf s e a 2 0
     let left := arrow_ipc_checked_schema_field_match_at_typed buf s e p f g q k
     let mismatch := if _h : name < 0 then true else
       if _h : !decide (arrow_ipc_checked_fb_get_u8_typed buf s e a 1 0 = arrow_ipc_checked_fb_get_u8_typed buf f g b 1 0) then true else
       if _h : !decide (tag = arrow_ipc_checked_fb_get_u8_typed buf f g b 2 0) then true else
       if _h : !decide ((if _h : d > 0 then 1 else 0) = (if _h : h > 0 then 1 else 0)) then true else
       if _h : !decide (idOf s e d = idOf f g h) then true else if _h : !decide (arity sv = arity fv) then true else
       if _h : d > 0 then !arrow_ipc_checked_dict_params_match_p_typed buf s e d f g h else false
     left = (if _h : mismatch then -1 else
       arrow_ipc_checked_match_type_data_typed buf s e (arrow_ipc_checked_fb_subtable_typed buf s e a 3)
         f g (arrow_ipc_checked_fb_subtable_typed buf f g b 3) tag name) ∧
     (n > 0 → k ≥ 0 →
       let next := if _h : decide (left < 0) || decide (sv = 0) then left else
         arrow_ipc_checked_match_children_typed buf s e (sv + 4) f g (fv + 4) (arrow_ipc_checked_get_le32_typed buf sv) left (r - 1) (by omega)
       arrow_ipc_checked_match_children_typed buf s e p f g q n k r (by omega) =
         arrow_ipc_checked_match_children_typed buf s e (p + 4) f g (q + 4) (n - 1) next (r - 1) (by omega))) := by
  constructor
  · unfold arrow_ipc_checked_type_params_match_p_typed; rw [dite_eq_left rfl]
    split <;> rename_i h <;> simp only [h, decide_eq_true_eq, true_and, false_and, Bool.false_eq_true]
  · intro a b d h idOf arity sv fv name tag left mismatch
    constructor
    · rfl
    · intro hn hk next
      rw [arrow_ipc_checked_match_children_typed, dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega),
          dite_eq_right (by omega)]

/- Small byte witnesses exercise the extracted readers, not a second layout model. -/
private def storage (n first second : Int) : List Int :=
  [n] ++ List.replicate 23 0 ++ [first] ++ List.replicate 15 0 ++ [second]

-- Type at 16. Set the first three scalar slots independently of the tag.
private def widthAt (tag a b c : Int) : Int :=
  arrow_ipc_checked_fixed_width_typed
    [0,0,0,0,10,0,16,0,4,0,8,0,12,0,0,0,12,0,0,0,a,0,0,0,b,0,0,0,c,0,0,0] 0 32 tag 16

-- DictionaryEncoding at 12 points to the index Int at 28, followed by the node.
private def indexStorage (bits bytes : Int) : List Int :=
  [0,0,0,0,8,0,8,0,0,0,4,0,8,0,0,0,12,0,0,0,6,0,8,0,4,0,0,0,8,0,0,0,bits,0,0,0] ++ storage 3 bytes 0

private def framed (len lead : Int) : List Int :=
  storage 3 len 0 ++ List.replicate 7 0 ++ [lead] ++ List.replicate 7 (if lead ≥ 254 then 255 else 0)

private def zeroSlots : List Int := List.replicate 10 0
private def failureSlots (rc : Int) : List Int := rc :: List.replicate 9 (-1)

theorem arrow_physical_minima :
    arrow_ipc_checked_physical_ok_p_typed (storage 3 24 0) 0 41 23 0 0 0 0 false 0 = false ∧
    arrow_ipc_checked_physical_ok_p_typed (storage 3 48 0) 0 41 23 0 0 0 0 false 0 = true ∧
    arrow_ipc_checked_physical_ok_p_typed (storage 3 2 0) 0 41 14 0 0 0 16 false 0 = false ∧
    arrow_ipc_checked_physical_ok_p_typed (storage 3 12 0) 0 41 5 0 0 0 0 false 0 = false ∧
    arrow_ipc_checked_physical_ok_p_typed (storage 3 16 0) 0 41 12 0 0 0 0 false 0 = true ∧
    arrow_ipc_checked_physical_ok_p_typed (storage 3 16 0) 0 41 21 0 0 0 0 false 0 = false ∧
    arrow_ipc_checked_physical_ok_p_typed (storage 3 31 0) 0 41 20 0 0 0 0 false 0 = false ∧
    arrow_ipc_checked_physical_ok_p_typed (storage 3 4 12) 0 41 25 0 0 0 0 false 0 = false ∧
    arrow_ipc_checked_physical_ok_p_typed (storage 3 24 16) 0 41 26 0 0 0 0 false 0 = false ∧
    arrow_ipc_checked_physical_ok_p_typed (storage 0 0 0) 0 41 5 0 0 0 0 false 0 = true ∧
    arrow_ipc_checked_physical_ok_p_typed ((storage 3 0 0).set 8 3) 0 41 1 0 0 0 16 false 0 = true ∧
    arrow_ipc_checked_physical_ok_p_typed (indexStorage 8 3) 0 77 2 0 12 36 36 false 0 = true ∧
    arrow_ipc_checked_physical_ok_p_typed (indexStorage 64 23) 0 77 2 0 12 36 36 false 0 = false ∧
    arrow_ipc_checked_frames_ok_p_typed (framed 1 48) 8 48 2 = false ∧
    arrow_ipc_checked_frames_ok_p_typed (framed 8 254) 8 48 2 = false ∧
    arrow_ipc_checked_physical_ok_p_typed (framed 55 255) 0 56 24 0 0 0 0 false 48 = false ∧
    arrow_ipc_checked_physical_ok_p_typed (framed 56 255) 0 56 24 0 0 0 0 false 48 = true ∧
    arrow_ipc_checked_physical_ok_p_typed (framed 16 47) 0 56 24 0 0 0 0 false 48 = false ∧
    arrow_ipc_checked_physical_ok_p_typed (framed 16 48) 0 56 24 0 0 0 0 false 48 = true ∧
    widthAt 2 32 0 0 = 4 ∧ widthAt 3 0 0 0 = 2 ∧ widthAt 3 1 0 0 = 4 ∧ widthAt 3 2 0 0 = 8 ∧
    widthAt 7 10 0 64 = 8 ∧ widthAt 7 30 0 128 = 16 ∧ widthAt 8 0 0 0 = 4 ∧ widthAt 8 1 0 0 = 8 ∧
    widthAt 9 0 32 0 = 4 ∧ widthAt 9 2 64 0 = 8 ∧ widthAt 10 0 0 0 = 8 ∧ widthAt 11 0 0 0 = 4 ∧
    widthAt 11 1 0 0 = 8 ∧ widthAt 11 2 0 0 = 16 ∧ widthAt 15 5 0 0 = 5 ∧ widthAt 18 0 0 0 = 8 ∧
    widthAt 23 0 0 0 = 16 ∧ widthAt 24 0 0 0 = 16 ∧
    arrow_ipc_checked_type_own_buffers_typed 19 0 = 3 := by
  repeat' first | constructor | decide +kernel

-- Child entry at 4, Field at 24, Int at 48 and optional Map key at 84.
private def childBytes (tag nullable signed width key : Int) : List Int :=
  [2,0,0,0,20,0,0,0,16,0,16,0,0,0,4,0,5,0,8,0,0,0,12,0,
   16,0,0,0,nullable,tag,0,0,16,0,0,0,24,0,0,0,8,0,12,0,8,0,4,0,
   8,0,0,0,signed,0,0,0,width,0,0,0,2,0,0,0,20,0,0,0,16,0,0,0,
   0,0,0,0,8,0,8,0,0,0,4,0,8,0,0,0,key,0,0,0]

theorem arrow_field_shape_witnesses :
    arrow_ipc_checked_field_shape_ok_p_typed (childBytes 13 0 1 16 1) 0 92 17 0 0 1 = false ∧
    arrow_ipc_checked_field_shape_ok_p_typed (childBytes 13 0 1 16 0) 0 92 17 0 0 1 = true ∧
    arrow_ipc_checked_field_shape_ok_p_typed (childBytes 2 1 1 16 0) 0 92 22 0 0 2 = false ∧
    arrow_ipc_checked_field_shape_ok_p_typed (childBytes 2 0 0 16 0) 0 92 22 0 0 2 = false ∧
    arrow_ipc_checked_field_shape_ok_p_typed (childBytes 2 0 1 8 0) 0 92 22 0 0 2 = false ∧
    arrow_ipc_checked_field_shape_ok_p_typed (childBytes 2 0 1 16 0) 0 92 22 0 0 2 = true ∧
    arrow_ipc_checked_field_shape_ok_p_typed (childBytes 2 0 1 32 0) 0 92 22 0 0 2 = true ∧
    arrow_ipc_checked_field_shape_ok_p_typed (childBytes 2 0 1 64 0) 0 92 22 0 0 2 = true ∧
    arrow_ipc_checked_union_ids_ok_p_typed [0,0,0,0,128,0,0,0] 0 2 = false ∧
    arrow_ipc_checked_union_ids_ok_p_typed [0,0,1,0] 0 1 = false ∧
    arrow_ipc_checked_union_ids_ok_p_typed [127,0,0,0] 0 1 = true := by
  repeat' first | constructor | decide +kernel

-- Two nodes of lengths three and two, then a buffer vector of length two.
private def nestedBytes (tag : Int) : List Int :=
  (((childBytes tag 0 0 (if tag = 16 then 2 else 0) 0).set 60 1).set 64 124) ++ [2,0,0,0,3] ++
    List.replicate 15 0 ++ [2] ++ List.replicate 15 0 ++ [2,0,0,0] ++
    List.replicate 24 0 ++ [3] ++ List.replicate 7 0 ++ (childBytes (if tag = 22 then 2 else 1) 0 1 16 0).set 60 0

private def childMin (b : List Int) := arrow_ipc_checked_child_minimum_typed b 0 256 24 92 1

theorem arrow_nested_lengths_and_legacy :
    arrow_ipc_checked_child_minimum_typed (nestedBytes 13) 0 132 24 92 1 = 3 ∧
    arrow_ipc_checked_child_minimum_typed (nestedBytes 14) 0 132 24 92 1 = 3 ∧
    arrow_ipc_checked_child_minimum_typed (nestedBytes 16) 0 132 24 92 1 = 6 ∧
    childMin (nestedBytes 22) = 2 ∧ childMin ((nestedBytes 22).set 112 0) = -1 ∧
    childMin ((nestedBytes 22).set 104 1) = -1 ∧ childMin ((nestedBytes 22).set 120 1) = -1 ∧
    childMin (((nestedBytes 22).set 96 0).set 97 128) = -1 ∧
    arrow_ipc_checked_runs_fit_p_typed (nestedBytes 22) 0 256 24 32767 = true ∧
    arrow_ipc_checked_runs_fit_p_typed ((nestedBytes 22).set 220 32) 0 256 24 2147483648 = false ∧
    arrow_ipc_checked_runs_fit_p_typed ((nestedBytes 22).set 220 64) 0 256 24 1152921504606846975 = true ∧
    childMin (((nestedBytes 17).set 92 3).set 120 1) = -1 ∧ childMin (((nestedBytes 17).set 92 3).set 136 1) = -1 ∧
    childMin ((nestedBytes 17).set 92 3) = 0 ∧
    childMin ((nestedBytes 16).take 96 ++ List.replicate 7 255 ++ [15]) = -1 ∧
    arrow_ipc_checked_layout_node_typed (nestedBytes 14) 0 256 24 0 3 true 92 128 0 true 0 [0,0,0] = [1,2,0] ∧
    arrow_ipc_checked_layout_node_typed (nestedBytes 22) 0 256 24 0 3 true 92 128 0 true 0 [0,0,0] = [1,1,0] ∧
    arrow_ipc_checked_layout_node_typed (nestedBytes 22) 0 256 24 0 3 true 92 128 0 false 0 [0,0,0] = [1,0,0] ∧
    arrow_ipc_checked_layout_node_typed (nestedBytes 16) 0 256 24 0 4 false 92 128 0 false 0 zeroSlots = failureSlots (-8) ∧
    arrow_ipc_checked_layout_fields_typed (nestedBytes 16) 0 256 4 1 false 3 true 92 128 0 false 0 zeroSlots 2 = failureSlots (-8) ∧
    arrow_ipc_checked_layout_fields_typed ((nestedBytes 16).set 112 6) 0 256 4 1 false 3 true 92 128 0 false 0 [0,0,0] 2 = [2,1,0] ∧
    arrow_ipc_checked_type_buf_mode_typed 22 = 2 := by
  repeat' first | apply And.intro | decide +kernel

theorem arrow_tensor_boundary_witnesses :
    arrow_ipc_checked_tensor_extent_typed [0,0,0,0,0,0,0,0,255] 0 9 0 1 0 4 16 1 = -2 ∧
    arrow_ipc_checked_tensor_extent_typed [] 0 0 0 0 1 (-2) 16 1 = -2 ∧
    arrow_ipc_checked_tensor_fits_p_typed [] 0 0 0 0 4 3 0 = false ∧
    arrow_ipc_checked_tensor_fits_p_typed [] 0 0 0 0 4 4 0 = true ∧
    arrow_ipc_checked_extend_dimension_typed 2 4 13 16 false = -1 := by
  repeat' first | constructor | decide +kernel

-- Fields at 24 and 84 share the same vtable shape but not necessarily the value type.
private def dictValues (tag width : Int) : List Int :=
  [0,0,0,0,0,0,0,0,14,0,16,0,0,0,0,0,5,0,8,0,0,0,0,0,
   16,0,0,0,0,2,0,0,16,0,0,0,0,0,0,0,8,0,12,0,8,0,4,0,
   8,0,0,0,1,0,0,0,8,0,0,0,
   0,0,0,0,0,0,0,0,14,0,16,0,0,0,0,0,5,0,8,0,0,0,0,0,
   16,0,0,0,0,tag,0,0,16,0,0,0,0,0,0,0,8,0,12,0,8,0,4,0,
   8,0,0,0,1,0,0,0,width,0,0,0]

-- Root at 24, child entries at 64 and 68, Struct aliases at 100 and 116.
-- Both reference dictionary 0 at 144. Only the second value has a child.
private def aliases : List Int :=
  (childBytes 13 0 0 0 0).take 64 ++ [36,0,0,0,48,0,0,0,0,0,0,0,
    16,0,16,0,0,0,0,0,4,0,0,0,8,0,12,0,0,0,0,0,0,0,0,0,
    24,0,0,0,13,0,0,0,36,0,0,0,36,0,0,0,
    40,0,0,0,13,0,0,0,20,0,0,0,24,0,0,0,
    0,0,0,0,0,0,0,0,4,0,4,0,4,0,0,0,0,0,0,0,1,0,0,0,4,0,0,0]

-- One 64-byte frame: dictionary ID zero, data table at 60 with missing nodes.
-- Only the matching dictionary pass must inspect this malformed value layout.
private def dictFrame : List Int :=
  [60,0,0,0,16,0,0,0,10,0,12,0,0,0,4,0,8,0,0,0,
   12,0,0,0,2,0,0,0,16,0,0,0,8,0,8,0,0,0,4,0,0,0,0,0,
   12,0,0,0,12,0,0,0,4,0,4,0,0,0,0,0,8,0,0,0]

theorem arrow_shared_dictionary_witnesses :
    arrow_ipc_checked_shared_value_budget_typed (dictValues 2 8) 0 120 24 84 120 = 120 ∧
    arrow_ipc_checked_shared_value_budget_typed (dictValues 2 64) 0 120 24 84 120 = -1 ∧
    arrow_ipc_checked_shared_value_budget_typed (dictValues 5 8) 0 120 24 84 120 = -1 ∧
    arrow_ipc_checked_dict_params_match_p_typed (dictValues 1 8) 0 120 24 0 120 84 = false ∧
    arrow_ipc_checked_layout_pass_typed dictFrame 0 64 4 1 1 0 64 zeroSlots 1 = failureSlots (-8) ∧
    arrow_ipc_checked_layout_pass_typed dictFrame 0 64 4 1 2 0 64 zeroSlots 1 = zeroSlots ∧
    arrow_ipc_checked_find_dict_entry_typed aliases 0 160 4 1 1 0 4 = 64 ∧
    arrow_ipc_checked_shared_value_budget_typed aliases 0 160 100 116 160 = -1 ∧
    arrow_ipc_checked_shared_fields_budget_typed aliases 0 160 4 1 1 100 160 4 = -1 ∧
    arrow_ipc_checked_layout_dicts_typed (aliases.set 0 1) 0 160 0 1 0 160 0 zeroSlots 1 = failureSlots (-7) ∧
    arrow_ipc_checked_finish_file_dicts_typed 1 0 [0,0,0,1,1,0,0,0,0,0] = [0,0,0,1,1,0,0,0,0,0] ∧
    arrow_ipc_checked_finish_file_dicts_typed 1 0 [0,0,0,1,2,1,0,0,0,0] = [-8,-1,-1,-1,-1,-1,-1,-1,-1,-1] ∧
    arrow_ipc_checked_finish_file_dicts_typed 3 1 zeroSlots = failureSlots (-8) ∧
    arrow_ipc_checked_finish_file_dicts_typed 3 3 zeroSlots = zeroSlots ∧
    arrow_ipc_checked_scan_stream_loop_typed [] 0 0 0 0 4 4 4 4 4 0 0 0 3 1 zeroSlots 0 = failureSlots (-8) ∧
    arrow_ipc_checked_scan_stream_loop_typed [0,0,0,0] 0 0 4 0 4 4 4 4 4 0 0 0 3 1 zeroSlots 1 = failureSlots (-8) := by
  repeat' first | apply And.intro | decide +kernel

-- The prefix is at 48. A positive decoded size needs at least one payload byte.
theorem arrow_compressed_prefix_boundaries :
    arrow_ipc_checked_storage_bytes_typed (framed 7 12) 24 48 = -1 ∧
    arrow_ipc_checked_storage_bytes_typed (framed 8 12) 24 48 = -1 ∧
    arrow_ipc_checked_storage_bytes_typed (framed 8 0) 24 48 = 0 ∧
    arrow_ipc_checked_storage_bytes_typed (framed 8 255) 24 48 = 0 ∧
    arrow_ipc_checked_storage_bytes_typed (framed 9 12 ++ [1]) 24 48 = 12 ∧
    arrow_ipc_checked_storage_bytes_typed ((framed 9 0).take 48 ++ [255,255,255,255,0,0,0,0,1]) 24 48 = 4294967295 := by
  repeat' first | constructor | decide +kernel

-- Empty Utf8 batch at 20, three buffers at 60, compression at 112, Field at 136.
-- No physical minimum applies, so only the full frame walk can reject byte 84.
private def emptyBatch (second : Int) : List Int :=
  [0,0,0,0,0,0,0,0,12,0,16,0,0,0,4,0,8,0,12,0,12,0,0,0,12,0,0,0,28,0,0,0,80,0,0,0,
   1,0,0,0] ++ List.replicate 16 0 ++ [3,0,0,0] ++ List.replicate 24 0 ++ [second] ++
  List.replicate 23 0 ++ [4,0,4,0,4,0,0,0,20,0,0,0,12,0,12,0,0,0,0,0,4,0,8,0,0,0,0,0,
   16,0,0,0,5,0,0,0,8,0,0,0,4,0,4,0,4,0,0,0] ++ List.replicate 12 0

theorem arrow_optional_frame_walk :
    arrow_ipc_checked_frames_ok_p_typed (emptyBatch 7) 68 160 3 = false ∧
    arrow_ipc_checked_layout_batch_typed (emptyBatch 7) 0 160 116 1 false 0 160 20 false zeroSlots = failureSlots (-8) ∧
    arrow_ipc_checked_layout_batch_typed (emptyBatch 0) 0 160 116 1 false 0 160 20 false zeroSlots =
      [1,3,0,0,0,0,0,0,0,0] := by
  repeat' first | apply And.intro | decide +kernel

-- Supply a DictionaryEncoding in the otherwise unused slot of the run-end Field.
private def encodedEnds : List Int :=
  (((childBytes 2 0 1 16 0).set 20 12).set 36 48).set 22 0

theorem arrow_nested_schema_boundaries :
    childMin (((nestedBytes 22).set 96 1).set 112 0) = -1 ∧
    childMin (((nestedBytes 22).set 96 0).set 112 0) = 0 ∧
    arrow_ipc_checked_field_shape_ok_p_typed encodedEnds 0 92 22 0 0 2 = false ∧
    arrow_ipc_checked_field_shape_ok_p_typed (childBytes 13 1 1 16 0) 0 92 17 0 0 1 = false ∧
    arrow_ipc_checked_field_shape_ok_p_typed ((childBytes 13 0 1 16 0).set 60 3) 0 92 17 0 0 1 = false ∧
    arrow_ipc_checked_field_shape_ok_p_typed [0,0,0,0,4,0,4,0,4,0,0,0] 0 12 14 8 0 128 = true ∧
    arrow_ipc_checked_field_shape_ok_p_typed [0,0,0,0,4,0,4,0,4,0,0,0] 0 12 14 8 0 129 = false := by
  repeat' first | apply And.intro | decide +kernel

-- IndexType at 28 is signed Int32. The second DictionaryEncoding omits it.
private def defaultIndex : List Int :=
  [0,0,0,0,8,0,8,0,0,0,4,0,8,0,0,0,12,0,0,0,8,0,12,0,4,0,8,0,8,0,0,0,32,0,0,0,1,0,0,0,
   4,0,4,0,4,0,0,0] ++ storage 2 8 0

theorem arrow_dictionary_defaults_and_eof :
    arrow_ipc_checked_physical_ok_p_typed defaultIndex 0 89 2 0 44 48 48 false 0 = true ∧
    arrow_ipc_checked_physical_ok_p_typed (defaultIndex.set 72 7) 0 89 2 0 44 48 48 false 0 = false ∧
    arrow_ipc_checked_dict_params_match_p_typed defaultIndex 0 89 12 0 89 44 = true ∧
    arrow_ipc_checked_dict_params_match_p_typed defaultIndex 0 89 44 0 89 12 = true ∧
    arrow_ipc_checked_scan_file_stream_loop_typed [] 0 0 0 4 0 1 1 0 0 0 0 8 8 8 8 8 0 0 0 3 1 zeroSlots 0 =
      failureSlots (-8) := by
  repeat' first | constructor | decide +kernel

-- A dense union stores one byte of type ID and four bytes of offset per row.
private def denseStorage (bytes : Int) : List Int :=
  [0,0,0,0,6,0,8,0,4,0,0,0,8,0,0,0,1,0,0,0] ++ storage 2 2 bytes

theorem arrow_bitmap_and_dense_offsets :
    arrow_ipc_checked_physical_ok_p_typed ((storage 8 1 1).set 8 1) 0 41 6 0 0 0 16 false 0 = true ∧
    arrow_ipc_checked_physical_ok_p_typed ((storage 8 1 0).set 8 1) 0 41 6 0 0 0 16 false 0 = false ∧
    arrow_ipc_checked_physical_ok_p_typed (denseStorage 7) 0 61 14 12 0 20 36 false 0 = false ∧
    arrow_ipc_checked_physical_ok_p_typed (denseStorage 8) 0 61 14 12 0 20 36 false 0 = true := by
  repeat' first | constructor | decide +kernel

#print axioms arrow_compressed_prefix_boundaries
#print axioms arrow_optional_frame_walk
#print axioms arrow_nested_schema_boundaries
#print axioms arrow_dictionary_defaults_and_eof
#print axioms arrow_bitmap_and_dense_offsets
#print axioms arrow_physical_minima
#print axioms arrow_field_shape_witnesses
#print axioms arrow_nested_lengths_and_legacy
#print axioms arrow_tensor_boundary_witnesses
#print axioms arrow_shared_dictionary_witnesses
#print axioms arrow_parameter_checks_universal
#print axioms arrow_accounting_universal
#print axioms arrow_schema_reconcile_universal
#print axioms arrow_bounds_flags_and_err_msg_universal
#print axioms arrow_le_codec_and_get_put_universal
#print axioms arrow_clear_short_meta_and_meta_fail_universal
#print axioms arrow_validate_args_short_meta_and_max_fixnum_universal
#print axioms arrow_file_magic_and_short_input_universal
#print axioms arrow_fb_verify_table_and_root_soundness_universal
#print axioms arrow_fb_field_ref_subtable_vector_string_universal
#print axioms arrow_fb_getters_and_kv_universal
#print axioms arrow_check_version_universal
#print axioms arrow_validate_field_type_dict_and_schema_universal
#print axioms arrow_validate_struct16_nodes_buffers_universal
#print axioms arrow_validate_compression_universal
#print axioms arrow_validate_record_batch_and_dict_batch_universal
#print axioms arrow_validate_tensor_universal
#print axioms arrow_validate_file_header_and_footer_guards_universal
#print axioms arrow_file_blocks_monotonic_and_reconcile_universal
#print axioms arrow_parse_stream_prefix_universal
#print axioms arrow_step_stream_msg_and_schema_msg_universal
#print axioms arrow_scan_stream_loop_and_dispatch_universal
#print axioms arrow_encode_size_and_preflight_universal
#print axioms arrow_encode_min_stream_into_fail_untouched_universal
#print axioms arrow_encode_min_stream_into_canary_and_framing_universal
#print axioms arrow_encode_min_stream_into_payload_identity_universal
#print axioms witness_valid_v5_stream_end_to_end
#print axioms witness_valid_v5_file_end_to_end
#print axioms witness_all_error_codes_neg1_to_neg12_end_to_end
#print axioms witness_encode_nonzero_off_wp_canary_roundtrip_end_to_end

end ArrowIpcCheckedProof
