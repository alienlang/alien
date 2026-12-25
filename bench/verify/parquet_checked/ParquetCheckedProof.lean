-- @alien-proof: extracted
/-
  ParquetCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, zero custom axioms,
  pure typed extraction) formal proofs for `lib/parquet_checked.aln` (Apache Parquet PAR1
  file footer, Thrift TCompactProtocol FileMetaData, SchemaElement, RowGroup, ColumnChunk,
  ColumnMetaData, PageHeader v1/v2 checked validator, and canonical minimal
  Parquet 1.0 encoder), extracted mechanically into `ParquetCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import ParquetCheckedExtracted

namespace ParquetCheckedProof
open AlienPrelude ParquetCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Private Vector, Arithmetic, Little-Endian & Varint Helpers -/

private theorem i64Len_nonneg (xs : List Int) : 0 ≤ aI64VecLenTyped xs := by
  unfold aI64VecLenTyped
  exact Int.natCast_nonneg _

private theorem i64Len_set (xs : List Int) (i v : Int) :
    aI64VecLenTyped (aI64VecSetTyped xs i v) = aI64VecLenTyped xs := by
  unfold aI64VecLenTyped aI64VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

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

private theorem put_i64_len (mt : List Int) (i v : Int) :
    aI64VecLenTyped (parquet_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold parquet_checked_put_i64_typed; split
  · exact i64Len_set mt i v
  · rfl

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (parquet_checked_put_i64_typed mt i v) i = v := by
  unfold parquet_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
  exact i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (parquet_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold parquet_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne mt i j v (by omega) hj hne
  · rfl

private theorem get_i64_in_bounds (mt : List Int) (i : Int) (h0 : 0 ≤ i)
    (h1 : i < aI64VecLenTyped mt) :
    parquet_checked_get_i64_typed mt i = aI64VecRefTyped mt i := by
  unfold parquet_checked_get_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem clear_short_meta_loop_len (mt : List Int) (i n rem : Int) (hrem : rem ≥ 0) :
    aI64VecLenTyped (parquet_checked_clear_short_meta_loop_typed mt i n rem hrem) =
      aI64VecLenTyped mt := by
  fun_induction parquet_checked_clear_short_meta_loop_typed mt i n rem hrem
  · rfl
  · rfl
  · rename_i ih
    rw [ih, put_i64_len]

private theorem clear_short_meta_loop_ref_lt (mt : List Int) (i n rem : Int) (hrem : rem ≥ 0)
    (k : Int) (hk0 : 0 ≤ k) (hklt : k < i) :
    aI64VecRefTyped (parquet_checked_clear_short_meta_loop_typed mt i n rem hrem) k =
      aI64VecRefTyped mt k := by
  fun_induction parquet_checked_clear_short_meta_loop_typed mt i n rem hrem generalizing k
  · rfl
  · rfl
  · rename_i mt1 i1 rem1 hrem1 _ _ ih
    rw [ih k hk0 (by omega), put_i64_ref_ne _ _ _ _ hk0 (by omega)]

private theorem clear_short_meta_loop_ref (mt : List Int) (i n rem : Int) (hrem : rem ≥ 0)
    (j : Int) (hi0 : 0 ≤ i) (hj0 : i ≤ j) (hj1 : j < i + rem) (hjn : j < n)
    (hjl : j < aI64VecLenTyped mt) :
    aI64VecRefTyped (parquet_checked_clear_short_meta_loop_typed mt i n rem hrem) j = -1 := by
  fun_induction parquet_checked_clear_short_meta_loop_typed mt i n rem hrem generalizing j
  · omega
  · omega
  · rename_i mt1 i1 rem1 hrem1 _ _ ih
    by_cases hjeq : j = i1
    · subst hjeq
      rw [clear_short_meta_loop_ref_lt _ _ _ _ _ j (by omega) (by omega)]
      exact put_i64_ref_same mt1 j (-1) (by omega) hjl
    · exact ih j (by omega) (by omega) (by omega) hjn (by rw [put_i64_len]; omega)

private theorem clear_short_meta_len (mt : List Int) :
    aI64VecLenTyped (parquet_checked_clear_short_meta_typed mt) = aI64VecLenTyped mt := by
  unfold parquet_checked_clear_short_meta_typed; dsimp only
  exact clear_short_meta_loop_len mt 0 (aI64VecLenTyped mt) (aI64VecLenTyped mt) (i64Len_nonneg mt)

private theorem clear_short_meta_ref (mt : List Int) (j : Int)
    (hj0 : 0 ≤ j) (hj1 : j < aI64VecLenTyped mt) :
    aI64VecRefTyped (parquet_checked_clear_short_meta_typed mt) j = -1 := by
  unfold parquet_checked_clear_short_meta_typed; dsimp only
  exact clear_short_meta_loop_ref mt 0 (aI64VecLenTyped mt) (aI64VecLenTyped mt)
    (i64Len_nonneg mt) j (by omega) hj0 (by omega) hj1 hj1

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (parquet_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) =
      aI64VecLenTyped mt := by
  unfold parquet_checked_meta_write_typed; split
  · exact clear_short_meta_len mt
  · repeat rw [put_i64_len]

private theorem meta_write_ref (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 ≤ i) (hi1 : i < 10) :
    aI64VecRefTyped (parquet_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold parquet_checked_meta_write_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  have hcases : i = 9 ∨ i = 8 ∨ i = 7 ∨ i = 6 ∨ i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]
    rfl

private theorem page_meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 : Int) :
    aI64VecLenTyped (parquet_checked_page_meta_write_typed mt s0 s1 s2 s3 s4 s5) =
      aI64VecLenTyped mt := by
  unfold parquet_checked_page_meta_write_typed; split
  · exact clear_short_meta_len mt
  · repeat rw [put_i64_len]

private theorem page_meta_write_ref (mt : List Int) (hm : 6 ≤ aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 i : Int) (hi0 : 0 ≤ i) (hi1 : i < 6) :
    aI64VecRefTyped (parquet_checked_page_meta_write_typed mt s0 s1 s2 s3 s4 s5) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else s5 := by
  unfold parquet_checked_page_meta_write_typed
  simp only [show ¬ (aI64VecLenTyped mt < 6) by omega, ↓reduceDIte]
  have hcases : i = 5 ∨ i = 4 ∨ i = 3 ∨ i = 2 ∨ i = 1 ∨ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]
    rfl

private theorem meta_rc_in_bounds (mt : List Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    parquet_checked_parquet_meta_rc_typed mt = aI64VecRefTyped mt 0 := by
  unfold parquet_checked_parquet_meta_rc_typed
  simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  exact get_i64_in_bounds mt 0 (by omega) (by omega)

private theorem meta_fail_rc (mt : List Int) (e : Int) (hm : 10 ≤ aI64VecLenTyped mt) :
    parquet_checked_parquet_meta_rc_typed (parquet_checked_meta_fail_typed mt e) = e := by
  unfold parquet_checked_meta_fail_typed
  rw [meta_rc_in_bounds _ (by rw [meta_write_len]; omega)]
  exact meta_write_ref mt hm e (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) 0 (by omega) (by omega)

private theorem u8Len_nonneg (xs : List Int) : 0 ≤ aU8VecLenTyped xs := by
  unfold aU8VecLenTyped
  exact Int.natCast_nonneg _

private theorem u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem put_u8_len (xs : List Int) (i v : Int) :
    aU8VecLenTyped (parquet_checked_put_u8_typed xs i v) = aU8VecLenTyped xs := by
  unfold parquet_checked_put_u8_typed; split
  · exact u8Len_set xs i v
  · rfl

private theorem get_u8_bounds (xs : List Int) (i : Int) :
    0 ≤ parquet_checked_get_u8_typed xs i ∧ parquet_checked_get_u8_typed xs i ≤ 255 := by
  unfold parquet_checked_get_u8_typed
  split
  · rename_i h
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    unfold aU8VecRefTyped aU8Wrap
    simp only [show ¬ (i < 0) by omega, ↓reduceIte]
    omega
  · omega

private theorem get_u8_put_u8_same (xs : List Int) (i v : Int)
    (hi0 : 0 ≤ i) (hi1 : i < aU8VecLenTyped xs) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) :
    parquet_checked_get_u8_typed (parquet_checked_put_u8_typed xs i v) i = v := by
  unfold parquet_checked_get_u8_typed parquet_checked_put_u8_typed
  have hcond : ((((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped xs))) &&
                 (decide (v ≥ 0))) && (decide (v ≤ 255))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hcond, ↓reduceDIte]
  rw [u8Len_set]
  have hcond2 : ((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped xs))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hcond2, ↓reduceDIte]
  rw [show aU8VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aU8VecRefTyped aU8VecSetTyped aU8Wrap
  have hlt : i.toNat < xs.length := by omega
  simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some]
  omega

private theorem get_u8_put_u8_ne (xs : List Int) (i j v : Int) (hne : j ≠ i) :
    parquet_checked_get_u8_typed (parquet_checked_put_u8_typed xs i v) j =
      parquet_checked_get_u8_typed xs j := by
  unfold parquet_checked_get_u8_typed parquet_checked_put_u8_typed
  split
  · rename_i h
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    rw [u8Len_set]
    split
    · rename_i hj
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hj
      unfold aU8VecRefTyped aU8VecSetTyped
      simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
                 List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]
    · rfl
  · rfl

private theorem put_le32_len (dst : List Int) (p v : Int) :
    aU8VecLenTyped (parquet_checked_put_le32_typed dst p v) = aU8VecLenTyped dst := by
  unfold parquet_checked_put_le32_typed
  repeat rw [put_u8_len]

private theorem put_le32_ne (dst : List Int) (p v j : Int) (h : j < p ∨ j ≥ p + 4) :
    parquet_checked_get_u8_typed (parquet_checked_put_le32_typed dst p v) j =
      parquet_checked_get_u8_typed dst j := by
  unfold parquet_checked_put_le32_typed
  repeat (rw [get_u8_put_u8_ne _ _ _ _ (by omega)])

private theorem put_par1_len (dst : List Int) (p : Int) :
    aU8VecLenTyped (parquet_checked_put_par1_typed dst p) = aU8VecLenTyped dst := by
  unfold parquet_checked_put_par1_typed
  repeat rw [put_u8_len]

private theorem put_par1_ne (dst : List Int) (p j : Int) (h : j < p ∨ j ≥ p + 4) :
    parquet_checked_get_u8_typed (parquet_checked_put_par1_typed dst p) j =
      parquet_checked_get_u8_typed dst j := by
  unfold parquet_checked_put_par1_typed
  repeat (rw [get_u8_put_u8_ne _ _ _ _ (by omega)])

private theorem put_par1_bytes (dst : List Int) (p : Int)
    (hp0 : 0 ≤ p) (hp1 : p + 4 ≤ aU8VecLenTyped dst) :
    let out := parquet_checked_put_par1_typed dst p
    parquet_checked_get_u8_typed out p = 80 ∧ parquet_checked_get_u8_typed out (p+1) = 65 ∧
    parquet_checked_get_u8_typed out (p+2) = 82 ∧ parquet_checked_get_u8_typed out (p+3) = 49 := by
  have h0 : parquet_checked_get_u8_typed (parquet_checked_put_par1_typed dst p) p = 80 := by
    unfold parquet_checked_put_par1_typed
    rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega)]
    exact get_u8_put_u8_same dst p 80 hp0 (by omega) (by omega) (by omega)
  have h1 : parquet_checked_get_u8_typed (parquet_checked_put_par1_typed dst p) (p + 1) = 65 := by
    unfold parquet_checked_put_par1_typed
    rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]
    exact get_u8_put_u8_same _ (p + 1) 65 (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega)
  have h2 : parquet_checked_get_u8_typed (parquet_checked_put_par1_typed dst p) (p + 2) = 82 := by
    unfold parquet_checked_put_par1_typed
    rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
    exact get_u8_put_u8_same _ (p + 2) 82 (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega)
  have h3 : parquet_checked_get_u8_typed (parquet_checked_put_par1_typed dst p) (p + 3) = 49 := by
    unfold parquet_checked_put_par1_typed
    exact get_u8_put_u8_same _ (p + 3) 49 (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega)
  exact ⟨h0, h1, h2, h3⟩

private theorem put_par1_magic (dst : List Int) (p : Int)
    (hp0 : 0 ≤ p) (hp1 : p + 4 ≤ aU8VecLenTyped dst) :
    parquet_checked_par1_magic_p_typed (parquet_checked_put_par1_typed dst p) p = true := by
  obtain ⟨h0,h1,h2,h3⟩ := put_par1_bytes dst p hp0 hp1
  unfold parquet_checked_par1_magic_p_typed
  simp only [h0, h1, h2, h3, ↓reduceDIte, decide_true]

private theorem put_le32_roundtrip (dst : List Int) (p v : Int)
    (hp0 : 0 ≤ p) (hp1 : p + 4 ≤ aU8VecLenTyped dst) (hv0 : 0 ≤ v) (hv1 : v < 4294967296) :
    parquet_checked_get_le32_typed (parquet_checked_put_le32_typed dst p v) p = v := by
  unfold parquet_checked_get_le32_typed parquet_checked_put_le32_typed
  have h0 : parquet_checked_get_u8_typed (parquet_checked_put_u8_typed
      (parquet_checked_put_u8_typed (parquet_checked_put_u8_typed
        (parquet_checked_put_u8_typed dst p (Int.fmod v 256))
        (p + 1) (Int.fmod (Int.fdiv v 256) 256))
        (p + 2) (Int.fmod (Int.fdiv v 65536) 256))
        (p + 3) (Int.fmod (Int.fdiv v 16777216) 256)) p = Int.fmod v 256 := by
    rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega),
        get_u8_put_u8_ne _ _ _ _ (by omega)]
    exact get_u8_put_u8_same _ _ _ hp0 (by omega)
      (by simp only [Int.fmod_eq_emod]; omega) (by simp only [Int.fmod_eq_emod]; omega)
  have h1 : parquet_checked_get_u8_typed (parquet_checked_put_u8_typed
      (parquet_checked_put_u8_typed (parquet_checked_put_u8_typed
        (parquet_checked_put_u8_typed dst p (Int.fmod v 256))
        (p + 1) (Int.fmod (Int.fdiv v 256) 256))
        (p + 2) (Int.fmod (Int.fdiv v 65536) 256))
        (p + 3) (Int.fmod (Int.fdiv v 16777216) 256)) (p + 1) = Int.fmod (Int.fdiv v 256) 256 := by
    rw [get_u8_put_u8_ne _ _ _ _ (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]
    exact get_u8_put_u8_same _ _ _ (by omega) (by simp only [put_u8_len]; omega)
      (by simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)
      (by simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)
  have h2 : parquet_checked_get_u8_typed (parquet_checked_put_u8_typed
      (parquet_checked_put_u8_typed (parquet_checked_put_u8_typed
        (parquet_checked_put_u8_typed dst p (Int.fmod v 256))
        (p + 1) (Int.fmod (Int.fdiv v 256) 256))
        (p + 2) (Int.fmod (Int.fdiv v 65536) 256))
        (p + 3) (Int.fmod (Int.fdiv v 16777216) 256)) (p + 2) = Int.fmod (Int.fdiv v 65536) 256 := by
    rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
    exact get_u8_put_u8_same _ _ _ (by omega) (by simp only [put_u8_len]; omega)
      (by simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)
      (by simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)
  have h3 : parquet_checked_get_u8_typed (parquet_checked_put_u8_typed
      (parquet_checked_put_u8_typed (parquet_checked_put_u8_typed
        (parquet_checked_put_u8_typed dst p (Int.fmod v 256))
        (p + 1) (Int.fmod (Int.fdiv v 256) 256))
        (p + 2) (Int.fmod (Int.fdiv v 65536) 256))
        (p + 3) (Int.fmod (Int.fdiv v 16777216) 256)) (p + 3) = Int.fmod (Int.fdiv v 16777216) 256 := by
    exact get_u8_put_u8_same _ _ _ (by omega) (by simp only [put_u8_len]; omega)
      (by simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)
      (by simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)
  rw [h0, h1, h2, h3]
  have h256 : ∀ (x : Int), Int.fmod x 256 + Int.fdiv x 256 * 256 = x := by
    intro x; simp only [Int.fmod_eq_emod, Int.fdiv_eq_ediv]; omega
  have hd1 : Int.fdiv v 65536 = Int.fdiv (Int.fdiv v 256) 256 := by
    simp only [Int.fdiv_eq_ediv]; omega
  have hd2 : Int.fdiv v 16777216 = Int.fdiv (Int.fdiv (Int.fdiv v 256) 256) 256 := by
    simp only [Int.fdiv_eq_ediv]; omega
  have htop : Int.fdiv (Int.fdiv (Int.fdiv v 256) 256) 256 < 256 ∧
      0 ≤ Int.fdiv (Int.fdiv (Int.fdiv v 256) 256) 256 := by
    simp only [Int.fdiv_eq_ediv]; omega
  have hmtop : Int.fmod (Int.fdiv (Int.fdiv (Int.fdiv v 256) 256) 256) 256 =
      Int.fdiv (Int.fdiv (Int.fdiv v 256) 256) 256 := by
    simp only [Int.fmod_eq_emod]; omega
  rw [hd1, hd2, hmtop]
  have s0 := h256 v
  have s1 := h256 (Int.fdiv v 256)
  have s2 := h256 (Int.fdiv (Int.fdiv v 256) 256)
  omega

private theorem put_uvar_loop_len (dst : List Int) (wp u rem : Int) (hrem : rem ≥ 0) :
    aU8VecLenTyped (parquet_checked_put_uvar_loop_typed dst wp u rem hrem) = aU8VecLenTyped dst := by
  fun_induction parquet_checked_put_uvar_loop_typed dst wp u rem hrem
  · exact put_u8_len _ _ _
  · exact put_u8_len _ _ _
  · rename_i ih; rw [ih, put_u8_len]

private theorem put_uvar_loop_ne (dst : List Int) (wp u rem : Int) (hrem : rem ≥ 0)
    (j : Int) (hj : j < wp ∨ j ≥ wp + rem + 1) :
    parquet_checked_get_u8_typed (parquet_checked_put_uvar_loop_typed dst wp u rem hrem) j =
      parquet_checked_get_u8_typed dst j := by
  fun_induction parquet_checked_put_uvar_loop_typed dst wp u rem hrem generalizing j
  · exact get_u8_put_u8_ne _ _ _ _ (by omega)
  · exact get_u8_put_u8_ne _ _ _ _ (by omega)
  · rename_i d1 wp1 u1 rem1 hrem1 _ _ ih
    rw [ih j (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem put_uvar_loop_ne_uvar_len (dst : List Int) (wp u : Int)
    (hu0 : 0 ≤ u) (hu1 : u < 4398046511104) (j : Int)
    (hj : j < wp ∨ j ≥ wp + parquet_checked_uvar_len_typed u) :
    parquet_checked_get_u8_typed (parquet_checked_put_uvar_loop_typed dst wp u 6 (by omega)) j =
      parquet_checked_get_u8_typed dst j := by
  have hfd : ∀ (a : Int), Int.fdiv a 128 = a / 128 := by
    intro a; simp [Int.fdiv_eq_ediv]
  have step : ∀ (d : List Int) (w x rem : Int) (hrem : rem ≥ 0),
      (j < w ∨ j ≥ w + 1) → x < 128 →
      parquet_checked_get_u8_typed (parquet_checked_put_uvar_loop_typed d w x rem hrem) j =
        parquet_checked_get_u8_typed d j := by
    intro d w x rem hrem hne hx
    rw [parquet_checked_put_uvar_loop_typed]
    by_cases hr : rem ≤ 0
    · simp only [hr, ↓reduceDIte]; exact get_u8_put_u8_ne _ _ _ _ (by omega)
    · simp only [hr, hx, ↓reduceDIte]; exact get_u8_put_u8_ne _ _ _ _ (by omega)
  unfold parquet_checked_uvar_len_typed at hj
  by_cases h1 : u < 128
  · simp only [h1, ↓reduceDIte] at hj
    exact step dst wp u 6 (by omega) (by omega) h1
  · rw [parquet_checked_put_uvar_loop_typed]
    simp only [show ¬ ((6 : Int) ≤ 0) by omega, h1, ↓reduceDIte]
    have hdiv1 := hfd u
    by_cases h2 : u < 16384
    · simp only [h1, h2, ↓reduceDIte] at hj
      rw [step _ (wp + 1) _ _ _ (by omega) (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]
    · rw [parquet_checked_put_uvar_loop_typed]
      simp only [show ¬ ((6 - 1 : Int) ≤ 0) by omega, show ¬ (Int.fdiv u 128 < 128) by omega, ↓reduceDIte]
      have hdiv2 : Int.fdiv (Int.fdiv u 128) 128 = (u / 128) / 128 := by rw [hdiv1]; exact hfd _
      by_cases h3 : u < 2097152
      · simp only [h1, h2, h3, ↓reduceDIte] at hj
        rw [step _ (wp + 1 + 1) _ _ _ (by omega) (by omega)]
        repeat rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
      · rw [parquet_checked_put_uvar_loop_typed]
        simp only [show ¬ ((6 - 1 - 1 : Int) ≤ 0) by omega, show ¬ (Int.fdiv (Int.fdiv u 128) 128 < 128) by omega, ↓reduceDIte]
        have hdiv3 : Int.fdiv (Int.fdiv (Int.fdiv u 128) 128) 128 = ((u / 128) / 128) / 128 := by
          rw [hdiv2]; exact hfd _
        by_cases h4 : u < 268435456
        · simp only [h1, h2, h3, h4, ↓reduceDIte] at hj
          rw [step _ (wp + 1 + 1 + 1) _ _ _ (by omega) (by omega)]
          repeat rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
        · rw [parquet_checked_put_uvar_loop_typed]
          simp only [show ¬ ((6 - 1 - 1 - 1 : Int) ≤ 0) by omega,
                     show ¬ (Int.fdiv (Int.fdiv (Int.fdiv u 128) 128) 128 < 128) by omega, ↓reduceDIte]
          have hdiv4 : Int.fdiv (Int.fdiv (Int.fdiv (Int.fdiv u 128) 128) 128) 128 =
              (((u / 128) / 128) / 128) / 128 := by rw [hdiv3]; exact hfd _
          by_cases h5 : u < 34359738368
          · simp only [h1, h2, h3, h4, h5, ↓reduceDIte] at hj
            rw [step _ (wp + 1 + 1 + 1 + 1) _ _ _ (by omega) (by omega)]
            repeat rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
          · simp only [h1, h2, h3, h4, h5, ↓reduceDIte] at hj
            rw [parquet_checked_put_uvar_loop_typed]
            simp only [show ¬ ((6 - 1 - 1 - 1 - 1 : Int) ≤ 0) by omega,
                       show ¬ (Int.fdiv (Int.fdiv (Int.fdiv (Int.fdiv u 128) 128) 128) 128 < 128) by omega, ↓reduceDIte]
            have hdiv5 : Int.fdiv (Int.fdiv (Int.fdiv (Int.fdiv (Int.fdiv u 128) 128) 128) 128) 128 =
                ((((u / 128) / 128) / 128) / 128) / 128 := by rw [hdiv4]; exact hfd _
            rw [step _ (wp + 1 + 1 + 1 + 1 + 1) _ _ _ (by omega) (by omega)]
            repeat rw [get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem copy_u8_loop_len (dst : List Int) (dp : Int) (src : List Int)
    (sp i n rem : Int) (hrem : rem ≥ 0) :
    aU8VecLenTyped (parquet_checked_copy_u8_loop_typed dst dp src sp i n rem hrem) =
      aU8VecLenTyped dst := by
  fun_induction parquet_checked_copy_u8_loop_typed dst dp src sp i n rem hrem
  · rfl
  · rfl
  · rename_i ih; rw [ih, put_u8_len]

private theorem copy_u8_loop_ne (dst : List Int) (dp : Int) (src : List Int)
    (sp i n rem : Int) (hrem : rem ≥ 0) (j : Int)
    (hj : j < dp + i ∨ j ≥ dp + n) :
    parquet_checked_get_u8_typed
      (parquet_checked_copy_u8_loop_typed dst dp src sp i n rem hrem) j =
      parquet_checked_get_u8_typed dst j := by
  fun_induction parquet_checked_copy_u8_loop_typed dst dp src sp i n rem hrem generalizing j
  · rfl
  · rfl
  · rename_i d1 i1 rem1 hrem1 _ _ ih
    rw [ih j (by omega), get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem copy_u8_loop_get (dst : List Int) (dp : Int) (src : List Int)
    (sp i n rem : Int) (hrem : rem ≥ 0) (k : Int)
    (hki : i ≤ k) (hkn : k < n) (hkrem : k < i + rem)
    (hd0 : 0 ≤ dp + k) (hd1 : dp + k < aU8VecLenTyped dst) :
    parquet_checked_get_u8_typed
      (parquet_checked_copy_u8_loop_typed dst dp src sp i n rem hrem) (dp + k) =
      parquet_checked_get_u8_typed src (sp + k) := by
  fun_induction parquet_checked_copy_u8_loop_typed dst dp src sp i n rem hrem generalizing k
  · omega
  · omega
  · rename_i d1 i1 rem1 hrem1 _ _ ih
    by_cases hkeq : k = i1
    · subst hkeq
      rw [copy_u8_loop_ne _ _ _ _ _ _ _ _ (dp + k) (Or.inl (by omega))]
      have hb := get_u8_bounds src (sp + k)
      exact get_u8_put_u8_same d1 (dp + k) _ hd0 hd1 hb.1 hb.2
    · exact ih k (by omega) hkn (by omega) hd0 (by rw [put_u8_len]; omega)

private theorem write_min_page_hdr_len (dst : List Int) (p pay_len : Int) :
    aU8VecLenTyped (parquet_checked_write_min_page_hdr_typed dst p pay_len) =
      aU8VecLenTyped dst := by
  unfold parquet_checked_write_min_page_hdr_typed; dsimp only
  repeat (first | rw [put_u8_len] | rw [put_uvar_loop_len])

private theorem write_min_page_hdr_ne (dst : List Int) (p pay_len j : Int)
    (hp0 : 0 ≤ pay_len) (hp1 : pay_len ≤ 536870915)
    (hj : j < p ∨ j ≥ p + (15 + 2 * parquet_checked_uvar_len_typed (pay_len * 2))) :
    parquet_checked_get_u8_typed (parquet_checked_write_min_page_hdr_typed dst p pay_len) j =
      parquet_checked_get_u8_typed dst j := by
  unfold parquet_checked_write_min_page_hdr_typed; dsimp only
  have hvl : 1 ≤ parquet_checked_uvar_len_typed (pay_len * 2) ∧
      parquet_checked_uvar_len_typed (pay_len * 2) ≤ 6 := by
    unfold parquet_checked_uvar_len_typed; repeat (split <;> try omega)
  repeat rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
  rw [put_uvar_loop_ne_uvar_len _ _ _ (by omega) (by omega) j (by omega)]
  rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
  rw [put_uvar_loop_ne_uvar_len _ _ _ (by omega) (by omega) j (by omega)]
  repeat rw [get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem write_min_fmd_prefix_len (dst : List Int) (p : Int) :
    aU8VecLenTyped (parquet_checked_write_min_fmd_prefix_typed dst p) = aU8VecLenTyped dst := by
  unfold parquet_checked_write_min_fmd_prefix_typed; dsimp only
  repeat rw [put_u8_len]

private theorem write_min_fmd_prefix_ne (dst : List Int) (p j : Int) (hj : j < p ∨ j ≥ p + 41) :
    parquet_checked_get_u8_typed (parquet_checked_write_min_fmd_prefix_typed dst p) j =
      parquet_checked_get_u8_typed dst j := by
  unfold parquet_checked_write_min_fmd_prefix_typed; dsimp only
  repeat rw [get_u8_put_u8_ne _ _ _ _ (by omega)]

private theorem write_min_fmd_len (dst : List Int) (p csz : Int) :
    aU8VecLenTyped (parquet_checked_write_min_fmd_typed dst p csz) = aU8VecLenTyped dst := by
  unfold parquet_checked_write_min_fmd_typed; dsimp only
  repeat (first | rw [put_u8_len] | rw [put_uvar_loop_len] | rw [write_min_fmd_prefix_len])

private theorem write_min_fmd_ne (dst : List Int) (p csz j : Int)
    (hc0 : 0 ≤ csz) (hc1 : csz ≤ 536871000)
    (hj : j < p ∨ j ≥ p + (51 + 3 * parquet_checked_uvar_len_typed (csz * 2))) :
    parquet_checked_get_u8_typed (parquet_checked_write_min_fmd_typed dst p csz) j =
      parquet_checked_get_u8_typed dst j := by
  unfold parquet_checked_write_min_fmd_typed; dsimp only
  have hvl : 1 ≤ parquet_checked_uvar_len_typed (csz * 2) ∧
      parquet_checked_uvar_len_typed (csz * 2) ≤ 6 := by
    unfold parquet_checked_uvar_len_typed; repeat (split <;> try omega)
  repeat rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
  rw [put_uvar_loop_ne_uvar_len _ _ _ (by omega) (by omega) j (by omega)]
  repeat rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
  rw [put_uvar_loop_ne_uvar_len _ _ _ (by omega) (by omega) j (by omega)]
  rw [get_u8_put_u8_ne _ _ _ _ (by omega)]
  rw [put_uvar_loop_ne_uvar_len _ _ _ (by omega) (by omega) j (by omega)]
  exact write_min_fmd_prefix_ne dst p j (by omega)

/-! ## Section 2: Universal Theorems (Flags, Meta, Framing, Thrift, Validators & Encoder) -/

/-- Policy flag constants, validity range `0..31`, `bit-set?`, `flag-set?`,
    `cm-bit`, and `check-span` exact specifications. -/
theorem parquet_flags_constants_and_bit_ops_universal (flags bit fid n pos k : Int) :
    parquet_checked_pq_flag_none_typed = 0 ∧
    parquet_checked_pq_flag_forbid_encrypted_typed = 1 ∧
    parquet_checked_pq_flag_forbid_unknown_codec_typed = 2 ∧
    parquet_checked_pq_flag_require_uncompressed_typed = 4 ∧
    parquet_checked_pq_flag_require_row_groups_typed = 8 ∧
    parquet_checked_pq_flag_validate_data_pages_typed = 16 ∧
    (parquet_checked_parquet_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 31) ∧
    parquet_checked_flag_set_p_typed flags bit = parquet_checked_bit_set_p_typed flags bit ∧
    (parquet_checked_cm_bit_typed 1 = 1 ∧ parquet_checked_cm_bit_typed 2 = 2 ∧
     parquet_checked_cm_bit_typed 3 = 4 ∧ parquet_checked_cm_bit_typed 4 = 8 ∧
     parquet_checked_cm_bit_typed 5 = 16 ∧ parquet_checked_cm_bit_typed 6 = 32 ∧
     parquet_checked_cm_bit_typed 7 = 64 ∧ parquet_checked_cm_bit_typed 9 = 128 ∧
     (fid ≠ 1 → fid ≠ 2 → fid ≠ 3 → fid ≠ 4 → fid ≠ 5 → fid ≠ 6 → fid ≠ 7 → fid ≠ 9 →
      parquet_checked_cm_bit_typed fid = 256)) ∧
    (parquet_checked_check_span_typed n pos k = true ↔
      0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ n ∧ 0 ≤ k ∧ k ≤ n - pos) := by
  refine ⟨rfl, rfl, rfl, rfl, rfl, rfl, ?_, rfl, ?_, ?_⟩
  · unfold parquet_checked_parquet_flags_valid_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
  · refine ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, ?_⟩
    intro h1 h2 h3 h4 h5 h6 h7 h9
    unfold parquet_checked_cm_bit_typed
    simp only [h1, h2, h3, h4, h5, h6, h7, h9, ↓reduceDIte]
  · unfold parquet_checked_check_span_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
    exact ⟨fun ⟨⟨⟨⟨h0, h1⟩, h2⟩, h3⟩, h4⟩ => ⟨h0, h1, h2, h3, h4⟩,
           fun ⟨h0, h1, h2, h3, h4⟩ => ⟨⟨⟨⟨h0, h1⟩, h2⟩, h3⟩, h4⟩⟩

/-- Metadata constructors, `parquet-meta-rc`, `clear-short-meta` (zeroing every
    slot `0..len-1` to `-1`), `meta-write`, `meta-fail`, and `page-meta-write`. -/
theorem parquet_meta_new_rc_and_clear_short_universal
    (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 err : Int) :
    (aI64VecLenTyped parquet_checked_parquet_meta_new_typed = 10 ∧
     parquet_checked_parquet_meta_rc_typed parquet_checked_parquet_meta_new_typed = -1 ∧
     aI64VecLenTyped parquet_checked_parquet_page_meta_new_typed = 6) ∧
    (aI64VecLenTyped mt < 10 → parquet_checked_parquet_meta_rc_typed mt = -1) ∧
    (10 ≤ aI64VecLenTyped mt →
      parquet_checked_parquet_meta_rc_typed mt = parquet_checked_get_i64_typed mt 0) ∧
    (aI64VecLenTyped (parquet_checked_clear_short_meta_typed mt) = aI64VecLenTyped mt ∧
     ∀ j, 0 ≤ j → j < aI64VecLenTyped mt →
       aI64VecRefTyped (parquet_checked_clear_short_meta_typed mt) j = -1) ∧
    (10 ≤ aI64VecLenTyped mt →
      parquet_checked_parquet_meta_rc_typed
        (parquet_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = s0 ∧
      parquet_checked_parquet_meta_rc_typed (parquet_checked_meta_fail_typed mt err) = err ∧
      ∀ j, 1 ≤ j → j < 10 →
        aI64VecRefTyped (parquet_checked_meta_fail_typed mt err) j = -1) ∧
    (6 ≤ aI64VecLenTyped mt →
      aI64VecRefTyped (parquet_checked_page_meta_write_typed mt s0 s1 s2 s3 s4 s5) 0 = s0 ∧
      aI64VecRefTyped (parquet_checked_page_meta_write_typed mt s0 s1 s2 s3 s4 s5) 5 = s5) := by
  refine ⟨⟨by decide, by decide, by decide⟩, ?_, ?_, ⟨clear_short_meta_len mt, clear_short_meta_ref mt⟩, ?_, ?_⟩
  · intro hlt; unfold parquet_checked_parquet_meta_rc_typed; simp only [hlt, ↓reduceDIte]
  · intro hge; unfold parquet_checked_parquet_meta_rc_typed
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, ↓reduceDIte]
  · intro hge
    refine ⟨?_, meta_fail_rc mt err hge, ?_⟩
    · rw [meta_rc_in_bounds _ (by rw [meta_write_len]; omega)]
      exact meta_write_ref mt hge s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 0 (by omega) (by omega)
    · intro j hj1 hj10
      unfold parquet_checked_meta_fail_typed
      rw [meta_write_ref mt hge err (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) j (by omega) hj10]
      have hc : j = 9 ∨ j = 8 ∨ j = 7 ∨ j = 6 ∨ j = 5 ∨ j = 4 ∨ j = 3 ∨ j = 2 ∨ j = 1 := by omega
      rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> rfl
  · intro hge
    exact ⟨page_meta_write_ref mt hge s0 s1 s2 s3 s4 s5 0 (by omega) (by omega),
           page_meta_write_ref mt hge s0 s1 s2 s3 s4 s5 5 (by omega) (by omega)⟩

/-- `get-u8`, `put-u8`, `get-le32`/`put-le32` 32-bit roundtrip, `put-par1`,
    and `par1-magic?` exact specification (explicitly rejecting `PARE` encrypted magic). -/
theorem parquet_u8_le32_and_par1_magic_universal (buf : List Int) (p v : Int) :
    (0 ≤ parquet_checked_get_u8_typed buf p ∧ parquet_checked_get_u8_typed buf p ≤ 255) ∧
    (0 ≤ p → p + 4 ≤ aU8VecLenTyped buf → 0 ≤ v → v < 4294967296 →
      parquet_checked_get_le32_typed (parquet_checked_put_le32_typed buf p v) p = v) ∧
    (0 ≤ p → p + 4 ≤ aU8VecLenTyped buf →
      parquet_checked_par1_magic_p_typed (parquet_checked_put_par1_typed buf p) p = true) ∧
    (parquet_checked_par1_magic_p_typed buf p = true ↔
      parquet_checked_get_u8_typed buf p = 80 ∧
      parquet_checked_get_u8_typed buf (p + 1) = 65 ∧
      parquet_checked_get_u8_typed buf (p + 2) = 82 ∧
      parquet_checked_get_u8_typed buf (p + 3) = 49) ∧
    (parquet_checked_get_u8_typed buf (p + 3) = 69 →
      parquet_checked_par1_magic_p_typed buf p = false) := by
  refine ⟨get_u8_bounds buf p, fun hp0 hp1 hv0 hv1 => put_le32_roundtrip buf p v hp0 hp1 hv0 hv1,
          ?_, ?_, ?_⟩
  · intro hp0 hp1
    obtain ⟨h0,h1,h2,h3⟩ := put_par1_bytes buf p hp0 hp1
    unfold parquet_checked_par1_magic_p_typed
    simp only [h0, h1, h2, h3, ↓reduceDIte, decide_true]
  · unfold parquet_checked_par1_magic_p_typed
    constructor
    · intro h
      repeat (split at h <;> try cases h)
      exact ⟨‹_›, ‹_›, ‹_›, of_decide_eq_true h⟩
    · rintro ⟨h0, h1, h2, h3⟩
      simp only [h0, h1, h2, h3, ↓reduceDIte, decide_true]
  · intro hpare; unfold parquet_checked_par1_magic_p_typed
    simp only [hpare, show ¬ ((69 : Int) = 49) by omega, ↓reduceDIte]
    repeat (split <;> try rfl)

/-- Argument guards (`-1`) and 61-bit `MAX_FIXNUM` (`1152921504606846975`) cap
    safety in `parquet-validate-into`. -/
theorem parquet_validate_bad_args_and_max_fixnum_universal
    (buf mt : List Int) (off len flags mf ms mr mc mu : Int) :
    ((aI64VecLenTyped mt < 10 ∨ ¬ (0 ≤ flags ∧ flags ≤ 31) ∨
      mf ≤ 0 ∨ ms ≤ 0 ∨ mr ≤ 0 ∨ mc ≤ 0 ∨ mu ≤ 0 ∨
      parquet_checked_check_span_typed (aU8VecLenTyped buf) off len = false) →
      parquet_checked_parquet_validate_into_typed buf off len flags mf ms mr mc mu mt =
        parquet_checked_meta_fail_typed mt (-1)) ∧
    (10 ≤ aI64VecLenTyped mt → 0 ≤ flags → flags ≤ 31 →
      parquet_checked_check_span_typed (aU8VecLenTyped buf) off len = true →
      len < 12 →
      parquet_checked_parquet_meta_rc_typed
        (parquet_checked_parquet_validate_into_typed buf off len flags
          1152921504606846975 1152921504606846975 1152921504606846975
          1152921504606846975 1152921504606846975 mt) = -2) := by
  constructor
  · intro hbad
    unfold parquet_checked_parquet_validate_into_typed
    have hguard : (if _h : aI64VecLenTyped mt < 10 then true else
      if _h : !parquet_checked_parquet_flags_valid_p_typed flags then true else
      if _h : mf ≤ 0 then true else
      if _h : ms ≤ 0 then true else
      if _h : mr ≤ 0 then true else
      if _h : mc ≤ 0 then true else
      if _h : mu ≤ 0 then true else
      !parquet_checked_check_span_typed (aU8VecLenTyped buf) off len) = true := by
      rcases hbad with h | h | h | h | h | h | h | h
      · simp only [h, ↓reduceDIte]
      · have hf : parquet_checked_parquet_flags_valid_p_typed flags = false := by
          unfold parquet_checked_parquet_flags_valid_p_typed
          by_cases h0 : flags ≥ 0
          · simp only [h0, decide_true, Bool.true_and, decide_eq_false_iff_not]; omega
          · simp only [h0, decide_false, Bool.false_and]
        by_cases h0 : aI64VecLenTyped mt < 10
        · simp only [h0, ↓reduceDIte]
        · simp only [h0, hf, Bool.not_false, ↓reduceDIte]
      · repeat (first | (split <;> try rfl) | omega)
      · repeat (first | (split <;> try rfl) | omega)
      · repeat (first | (split <;> try rfl) | omega)
      · repeat (first | (split <;> try rfl) | omega)
      · repeat (first | (split <;> try rfl) | omega)
      · repeat (first | (split <;> try rfl) | (simp only [h, Bool.not_false]))
    simp only [hguard, ↓reduceDIte]
  · intro hmt hf0 hf1 hsp hlen
    unfold parquet_checked_parquet_validate_into_typed
    have hfv : parquet_checked_parquet_flags_valid_p_typed flags = true := by
      unfold parquet_checked_parquet_flags_valid_p_typed
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hfv, Bool.not_true,
               Bool.false_eq_true, show ¬ ((1152921504606846975 : Int) ≤ 0) by omega,
               hsp, hlen, ↓reduceDIte]
    exact meta_fail_rc mt (-2) hmt

/-- Leading/trailing `PAR1` magic (`-2`, including `PARE` rejection), bounded
    LE32 `footer_len` (`-3`), and exact dispatch to `parse-fmd-loop` on `[off+foff .. off+len-8)`. -/
theorem parquet_validate_magic_and_footer_len_universal
    (buf mt : List Int) (off len flags mf ms mr mc mu : Int)
    (hmt : 10 ≤ aI64VecLenTyped mt) (hf0 : 0 ≤ flags) (hf1 : flags ≤ 31)
    (hmf : 0 < mf) (hms : 0 < ms) (hmr : 0 < mr) (hmc : 0 < mc) (hmu : 0 < mu)
    (hsp : parquet_checked_check_span_typed (aU8VecLenTyped buf) off len = true) :
    ((len < 12 ∨ parquet_checked_par1_magic_p_typed buf off = false ∨
      parquet_checked_par1_magic_p_typed buf (off + (len - 4)) = false) →
      parquet_checked_parquet_validate_into_typed buf off len flags mf ms mr mc mu mt =
        parquet_checked_meta_fail_typed mt (-2)) ∧
    (12 ≤ len → parquet_checked_par1_magic_p_typed buf off = true →
      parquet_checked_par1_magic_p_typed buf (off + (len - 4)) = true →
      let flen := parquet_checked_get_le32_typed buf (off + (len - 8))
      ((flen ≤ 0 ∨ flen > mf ∨ flen > len - 12) →
        parquet_checked_parquet_validate_into_typed buf off len flags mf ms mr mc mu mt =
          parquet_checked_meta_fail_typed mt (-3)) ∧
      (0 < flen → flen ≤ mf → flen ≤ len - 12 →
        ∀ (hfl0 : flen ≥ 0),
        parquet_checked_parquet_validate_into_typed buf off len flags mf ms mr mc mu mt =
          parquet_checked_fit_meta_typed (parquet_checked_parse_fmd_loop_typed buf (off + ((len - 8) - flen)) (off + (len - 8))
            off len ((len - 8) - flen) flen flags ms mr mc mu (-1) 0 0 0 flen
            (parquet_checked_meta_write_typed mt 0 0 0 0 0 0 0 0 0 0) hfl0) (aI64VecLenTyped mt))) := by
  have hfv : parquet_checked_parquet_flags_valid_p_typed flags = true := by
    unfold parquet_checked_parquet_flags_valid_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  have harg : (if _h : aI64VecLenTyped mt < 10 then true else
      if _h : !parquet_checked_parquet_flags_valid_p_typed flags then true else
      if _h : mf ≤ 0 then true else if _h : ms ≤ 0 then true else
      if _h : mr ≤ 0 then true else if _h : mc ≤ 0 then true else
      if _h : mu ≤ 0 then true else
      !parquet_checked_check_span_typed (aU8VecLenTyped buf) off len) = false := by
    simp only [show ¬ (aI64VecLenTyped mt < 10) by omega, hfv, Bool.not_true,
               Bool.false_eq_true, show ¬ (mf ≤ 0) by omega, show ¬ (ms ≤ 0) by omega,
               show ¬ (mr ≤ 0) by omega, show ¬ (mc ≤ 0) by omega, show ¬ (mu ≤ 0) by omega,
               hsp, ↓reduceDIte]
  constructor
  · intro hmag
    unfold parquet_checked_parquet_validate_into_typed
    simp only [harg, Bool.false_eq_true, ↓reduceDIte]
    have hm2 : (if _h : len < 12 then true else
        if _h : !parquet_checked_par1_magic_p_typed buf off then true else
        !parquet_checked_par1_magic_p_typed buf (off + (len - 4))) = true := by
      rcases hmag with h | h | h
      · simp only [h, ↓reduceDIte]
      · by_cases h12 : len < 12
        · simp only [h12, ↓reduceDIte]
        · simp only [h12, h, Bool.not_false, ↓reduceDIte]
      · by_cases h12 : len < 12
        · simp only [h12, ↓reduceDIte]
        · by_cases hm1 : parquet_checked_par1_magic_p_typed buf off = true
          · simp only [h12, hm1, Bool.not_true, Bool.false_eq_true, h, Bool.not_false, ↓reduceDIte]
          · simp only [h12, Bool.eq_false_iff.mpr hm1, Bool.not_false, ↓reduceDIte]
    simp only [hm2, ↓reduceDIte]
  · intro h12 hm1 hm2
    dsimp only
    constructor
    · intro hfl
      unfold parquet_checked_parquet_validate_into_typed
      rw [dite_eq_right (by rw [harg]; decide)]
      rw [dite_eq_right (by simp only [show ¬ (len < 12) by omega, hm1, hm2, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]; decide)]
      dsimp only
      rcases hfl with hle | hgt1 | hgt2
      · rw [dite_eq_left hle]
      · by_cases hle : parquet_checked_get_le32_typed buf (off + (len - 8)) ≤ 0
        · rw [dite_eq_left hle]
        · rw [dite_eq_right hle, dite_eq_left (by rw [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inl hgt1)]
      · by_cases hle : parquet_checked_get_le32_typed buf (off + (len - 8)) ≤ 0
        · rw [dite_eq_left hle]
        · rw [dite_eq_right hle, dite_eq_left (by rw [Bool.or_eq_true, decide_eq_true_eq, decide_eq_true_eq]; exact Or.inr hgt2)]
    · intro hpos hle1 hle2 hfl0
      unfold parquet_checked_parquet_validate_into_typed
      rw [dite_eq_right (by rw [harg]; decide)]
      rw [dite_eq_right (by simp only [show ¬ (len < 12) by omega, hm1, hm2, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]; decide)]
      dsimp only
      rw [dite_eq_right (by omega)]
      rw [dite_eq_right (by rw [Bool.or_eq_true, decide_eq_true_eq, decide_eq_true_eq]; omega)]

/-- `parquet-validate`, `parquet-valid?` iff `rc = 0`, and `parquet-err-msg`
    distinct non-empty messages across `0` and `-1..-12`. -/
theorem parquet_valid_wrapper_and_err_msg_universal (buf : List Int) (off len flags mf ms mr mc mu : Int) :
    parquet_checked_parquet_validate_typed buf off len flags mf ms mr mc mu =
      parquet_checked_parquet_meta_rc_typed
        (parquet_checked_parquet_validate_into_typed buf off len flags mf ms mr mc mu
          parquet_checked_parquet_meta_new_typed) ∧
    (parquet_checked_parquet_valid_p_typed buf off len flags = true ↔
      parquet_checked_parquet_validate_typed buf off len flags
        16777216 65536 65536 1048576 1073741824 = 0) ∧
    (parquet_checked_parquet_err_msg_typed 0 ≠ [] ∧
     parquet_checked_parquet_err_msg_typed (-1) ≠ parquet_checked_parquet_err_msg_typed 0 ∧
     parquet_checked_parquet_err_msg_typed (-2) ≠ parquet_checked_parquet_err_msg_typed (-1) ∧
     parquet_checked_parquet_err_msg_typed (-3) ≠ parquet_checked_parquet_err_msg_typed (-2) ∧
     parquet_checked_parquet_err_msg_typed (-4) ≠ parquet_checked_parquet_err_msg_typed (-3) ∧
     parquet_checked_parquet_err_msg_typed (-5) ≠ parquet_checked_parquet_err_msg_typed (-4) ∧
     parquet_checked_parquet_err_msg_typed (-6) ≠ parquet_checked_parquet_err_msg_typed (-5) ∧
     parquet_checked_parquet_err_msg_typed (-7) ≠ parquet_checked_parquet_err_msg_typed (-6) ∧
     parquet_checked_parquet_err_msg_typed (-8) ≠ parquet_checked_parquet_err_msg_typed (-7) ∧
     parquet_checked_parquet_err_msg_typed (-9) ≠ parquet_checked_parquet_err_msg_typed (-8) ∧
     parquet_checked_parquet_err_msg_typed (-10) ≠ parquet_checked_parquet_err_msg_typed (-9) ∧
     parquet_checked_parquet_err_msg_typed (-11) ≠ parquet_checked_parquet_err_msg_typed (-10) ∧
     parquet_checked_parquet_err_msg_typed (-12) ≠ parquet_checked_parquet_err_msg_typed (-11)) := by
  refine ⟨rfl, ?_, by decide⟩
  unfold parquet_checked_parquet_valid_p_typed
  simp only [decide_eq_true_eq]

/-- Thrift TCompactProtocol `valid-wire?`, ZigZag `zz-i64`, and bounded varint
    decoders (`skip-uvar-loop`, `rd-uvar-val`, `rd-uvar60/32/16-end`, `rd-zz-val`). -/
theorem parquet_thrift_varint_zigzag_and_wire_universal
    (buf : List Int) (tag u p end_ rem last_max : Int) (hrem : rem ≥ 0) :
    (parquet_checked_valid_wire_p_typed tag = true ↔ 1 ≤ tag ∧ tag ≤ 12) ∧
    (Int.fmod u 2 = 0 → parquet_checked_zz_i64_typed u = Int.fdiv u 2) ∧
    (Int.fmod u 2 ≠ 0 → parquet_checked_zz_i64_typed u = -(Int.fdiv u 2 + 1)) ∧
    ((rem = 0 ∨ p ≥ end_) →
      parquet_checked_skip_uvar_loop_typed buf p end_ rem last_max hrem = -4) ∧
    (p < end_ → parquet_checked_get_u8_typed buf p < 128 →
      parquet_checked_rd_uvar60_end_typed buf p end_ = p + 1 ∧
      parquet_checked_rd_uvar32_end_typed buf p end_ = p + 1 ∧
      parquet_checked_rd_uvar16_end_typed buf p end_ = p + 1 ∧
      parquet_checked_rd_uvar_val_typed buf p end_ 9 1 0 (by omega) = parquet_checked_get_u8_typed buf p ∧
      parquet_checked_rd_zz_val_typed buf p end_ = parquet_checked_zz_i64_typed (parquet_checked_get_u8_typed buf p)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · unfold parquet_checked_valid_wire_p_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]
  · intro hev; unfold parquet_checked_zz_i64_typed; simp only [hev, ↓reduceDIte]
  · intro hodd; unfold parquet_checked_zz_i64_typed; simp only [hodd, ↓reduceDIte]; omega
  · intro hstop; rw [parquet_checked_skip_uvar_loop_typed]
    rcases hstop with rfl | hge
    · simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]
    · by_cases hr0 : rem ≤ 0
      · simp only [hr0, ↓reduceDIte]
      · simp only [hr0, hge, ↓reduceDIte]
  · intro hlt hb
    have h1 : ∀ (k lm : Int), (hk : k > 1) →
        parquet_checked_skip_uvar_loop_typed buf p end_ k lm (by omega) = p + 1 := by
      intro k lm hk; rw [parquet_checked_skip_uvar_loop_typed]
      simp only [show ¬ (k ≤ 0) by omega, show ¬ (p ≥ end_) by omega,
                 show ((decide (k = 1)) && (decide (parquet_checked_get_u8_typed buf p > lm))) = false by
                   simp only [show ¬ (k = 1) by omega, decide_false, Bool.false_and],
                 Bool.false_eq_true, hb, ↓reduceDIte]
    have hv : parquet_checked_rd_uvar_val_typed buf p end_ 9 1 0 (by omega) =
        parquet_checked_get_u8_typed buf p := by
      rw [parquet_checked_rd_uvar_val_typed]
      simp only [show ¬ ((9 : Int) ≤ 0) by omega, show ¬ (p ≥ end_) by omega, hb, ↓reduceDIte]
      omega
    exact ⟨h1 9 15 (by omega), h1 5 15 (by omega), h1 3 3 (by omega), hv,
           by unfold parquet_checked_rd_zz_val_typed; rw [hv]⟩

/-- Thrift field headers (`next-field-pos/tag/id`) and container headers
    (`rd-list-pos/cnt`, `rd-map-pos`, `ctr-pos/md/et/vt/cnt`). -/
theorem parquet_thrift_field_and_container_headers_universal
    (buf : List Int) (p q end_ prev tag : Int) :
    ((p < 0 ∨ p ≥ end_) → parquet_checked_next_field_pos_typed buf p end_ prev = -4) ∧
    (0 ≤ p → p < end_ → parquet_checked_get_u8_typed buf p = 0 →
      parquet_checked_next_field_pos_typed buf p end_ prev = p + 1 ∧
      parquet_checked_next_field_tag_typed buf p = 0) ∧
    (0 ≤ p → p < end_ → parquet_checked_get_u8_typed buf p ≠ 0 →
      parquet_checked_valid_wire_p_typed (Int.fmod (parquet_checked_get_u8_typed buf p) 16) = false →
      parquet_checked_next_field_pos_typed buf p end_ prev = -4) ∧
    (0 ≤ p → p < end_ → parquet_checked_get_u8_typed buf p ≠ 0 →
      parquet_checked_valid_wire_p_typed (Int.fmod (parquet_checked_get_u8_typed buf p) 16) = true →
      Int.fdiv (parquet_checked_get_u8_typed buf p) 16 > 0 →
      prev + Int.fdiv (parquet_checked_get_u8_typed buf p) 16 ≤ 32767 →
      parquet_checked_next_field_pos_typed buf p end_ prev = p + 1 ∧
      parquet_checked_next_field_id_typed buf p end_ prev =
        prev + Int.fdiv (parquet_checked_get_u8_typed buf p) 16) ∧
    ((p < 0 ∨ p ≥ end_) → parquet_checked_rd_list_pos_typed buf p end_ = -4) ∧
    (0 ≤ p → p < end_ → Int.fdiv (parquet_checked_get_u8_typed buf p) 16 < 15 →
      parquet_checked_rd_list_cnt_typed buf p end_ =
        Int.fdiv (parquet_checked_get_u8_typed buf p) 16) ∧
    (p ≥ end_ → parquet_checked_rd_map_pos_typed buf p end_ = -4) ∧
    (parquet_checked_ctr_md_typed 9 = 0 ∧ parquet_checked_ctr_md_typed 10 = 0 ∧
     parquet_checked_ctr_md_typed 11 = 1 ∧ parquet_checked_ctr_md_typed 12 = 2 ∧
     parquet_checked_ctr_et_typed buf p q 12 = 0 ∧
     parquet_checked_ctr_vt_typed buf q 12 = 0 ∧
     parquet_checked_ctr_cnt_typed buf p end_ 12 = 0 ∧
     (tag ≠ 9 → tag ≠ 10 → tag ≠ 11 → tag ≠ 12 →
       parquet_checked_ctr_pos_typed buf p end_ tag = -4)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hoob; unfold parquet_checked_next_field_pos_typed
    simp only [show ((decide (p < 0)) || (decide (p ≥ end_))) = true by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hoob, ↓reduceDIte]
  · intro hp0 hp1 hz
    constructor
    · unfold parquet_checked_next_field_pos_typed
      simp only [show ((decide (p < 0)) || (decide (p ≥ end_))) = false by
        simp only [show ¬ (p < 0) by omega, show ¬ (p ≥ end_) by omega, decide_false, Bool.or_self],
        Bool.false_eq_true, hz, ↓reduceDIte]
    · unfold parquet_checked_next_field_tag_typed; simp only [hz, ↓reduceDIte]
  · intro hp0 hp1 hnz hbad
    unfold parquet_checked_next_field_pos_typed
    simp only [show ((decide (p < 0)) || (decide (p ≥ end_))) = false by
      simp only [show ¬ (p < 0) by omega, show ¬ (p ≥ end_) by omega, decide_false, Bool.or_self],
      Bool.false_eq_true, hnz, hbad, Bool.not_false, ↓reduceDIte]
  · intro hp0 hp1 hnz hok hdel hle
    constructor
    · unfold parquet_checked_next_field_pos_typed
      simp only [show ((decide (p < 0)) || (decide (p ≥ end_))) = false by
        simp only [show ¬ (p < 0) by omega, show ¬ (p ≥ end_) by omega, decide_false, Bool.or_self],
        Bool.false_eq_true, hnz, hok, Bool.not_true,
        hdel, show ¬ (prev + Int.fdiv (parquet_checked_get_u8_typed buf p) 16 > 32767) by omega,
        ↓reduceDIte]
    · unfold parquet_checked_next_field_id_typed; dsimp only; simp only [hdel, ↓reduceDIte]
  · intro hoob; unfold parquet_checked_rd_list_pos_typed
    simp only [show ((decide (p < 0)) || (decide (p ≥ end_))) = true by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hoob, ↓reduceDIte]
  · intro _ _ hlt; unfold parquet_checked_rd_list_cnt_typed; dsimp only; simp only [hlt, ↓reduceDIte]
  · intro hge; unfold parquet_checked_rd_map_pos_typed parquet_checked_rd_uvar32_end_typed
    rw [parquet_checked_skip_uvar_loop_typed]
    simp only [show ¬ ((5 : Int) ≤ 0) by omega, hge, show (-4 : Int) < 0 by omega, ↓reduceDIte]
  · refine ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, ?_⟩
    intro h9 h10 h11 h12; unfold parquet_checked_ctr_pos_typed
    simp only [show ((decide (tag = 9)) || (decide (tag = 10))) = false by
      simp only [h9, h10, decide_false, Bool.or_self], Bool.false_eq_true, h11, h12, ↓reduceDIte]

/-- Thrift scalar skip, 8-layer non-mutual container skippers (`skip-d1..d8`,
    `skip-val-d1..d8`, `skip-field`), and deterministic depth `> 8` rejection (`-6`). -/
theorem parquet_thrift_skip_scalar_and_depth8_universal
    (buf : List Int) (p q end_ tag md et vt rem prev : Int) :
    ((p < 0 ∨ p ≥ end_) → parquet_checked_skip_scalar_typed buf p end_ tag = -4) ∧
    (0 ≤ p → p < end_ → (tag = 9 ∨ tag = 10 ∨ tag = 11 ∨ tag = 12) →
      parquet_checked_skip_scalar_typed buf p end_ tag = -6) ∧
    (0 ≤ p → p < end_ → (tag = 3) →
      parquet_checked_skip_scalar_typed buf p end_ tag = p + 1) ∧
    (0 ≤ p → p < end_ → tag = 7 →
      (8 ≤ end_ - p → parquet_checked_skip_scalar_typed buf p end_ 7 = p + 8) ∧
      (end_ - p < 8 → parquet_checked_skip_scalar_typed buf p end_ 7 = -4)) ∧
    (tag ≤ 2 → parquet_checked_skip_field_typed buf q end_ tag = q) ∧
    (2 < tag → parquet_checked_skip_field_typed buf q end_ tag =
      parquet_checked_skip_val_d8_typed buf q end_ tag) ∧
    (p < 0 →
      parquet_checked_skip_d1_typed buf p end_ md et vt rem prev 0 (by omega) = p ∧
      parquet_checked_skip_d2_typed buf p end_ md et vt rem prev 0 (by omega) = p ∧
      parquet_checked_skip_d3_typed buf p end_ md et vt rem prev 0 (by omega) = p ∧
      parquet_checked_skip_d4_typed buf p end_ md et vt rem prev 0 (by omega) = p ∧
      parquet_checked_skip_d5_typed buf p end_ md et vt rem prev 0 (by omega) = p ∧
      parquet_checked_skip_d6_typed buf p end_ md et vt rem prev 0 (by omega) = p ∧
      parquet_checked_skip_d7_typed buf p end_ md et vt rem prev 0 (by omega) = p ∧
      parquet_checked_skip_d8_typed buf p end_ md et vt rem prev 0 (by omega) = p) ∧
    (tag ≤ 8 →
      parquet_checked_skip_val_d1_typed buf p end_ tag = parquet_checked_skip_scalar_typed buf p end_ tag ∧
      parquet_checked_skip_val_d2_typed buf p end_ tag = parquet_checked_skip_scalar_typed buf p end_ tag ∧
      parquet_checked_skip_val_d3_typed buf p end_ tag = parquet_checked_skip_scalar_typed buf p end_ tag ∧
      parquet_checked_skip_val_d4_typed buf p end_ tag = parquet_checked_skip_scalar_typed buf p end_ tag ∧
      parquet_checked_skip_val_d5_typed buf p end_ tag = parquet_checked_skip_scalar_typed buf p end_ tag ∧
      parquet_checked_skip_val_d6_typed buf p end_ tag = parquet_checked_skip_scalar_typed buf p end_ tag ∧
      parquet_checked_skip_val_d7_typed buf p end_ tag = parquet_checked_skip_scalar_typed buf p end_ tag ∧
      parquet_checked_skip_val_d8_typed buf p end_ tag = parquet_checked_skip_scalar_typed buf p end_ tag) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hoob; unfold parquet_checked_skip_scalar_typed
    rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hoob)]
  · intro hp0 hp1 ht; unfold parquet_checked_skip_scalar_typed
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
    rcases ht with rfl | rfl | rfl | rfl <;>
      simp only [show ¬ ((9 : Int) = 1) by omega, show ¬ ((9 : Int) = 2) by omega, show ¬ ((9 : Int) = 3) by omega,
                 show ¬ ((9 : Int) = 4) by omega, show ¬ ((9 : Int) = 5) by omega, show ¬ ((9 : Int) = 6) by omega,
                 show ¬ ((9 : Int) = 7) by omega, show ¬ ((9 : Int) = 8) by omega,
                 show ¬ ((10 : Int) = 1) by omega, show ¬ ((10 : Int) = 2) by omega, show ¬ ((10 : Int) = 3) by omega,
                 show ¬ ((10 : Int) = 4) by omega, show ¬ ((10 : Int) = 5) by omega, show ¬ ((10 : Int) = 6) by omega,
                 show ¬ ((10 : Int) = 7) by omega, show ¬ ((10 : Int) = 8) by omega,
                 show ¬ ((11 : Int) = 1) by omega, show ¬ ((11 : Int) = 2) by omega, show ¬ ((11 : Int) = 3) by omega,
                 show ¬ ((11 : Int) = 4) by omega, show ¬ ((11 : Int) = 5) by omega, show ¬ ((11 : Int) = 6) by omega,
                 show ¬ ((11 : Int) = 7) by omega, show ¬ ((11 : Int) = 8) by omega,
                 show ¬ ((12 : Int) = 1) by omega, show ¬ ((12 : Int) = 2) by omega, show ¬ ((12 : Int) = 3) by omega,
                 show ¬ ((12 : Int) = 4) by omega, show ¬ ((12 : Int) = 5) by omega, show ¬ ((12 : Int) = 6) by omega,
                 show ¬ ((12 : Int) = 7) by omega, show ¬ ((12 : Int) = 8) by omega,
                 or_self, true_or, or_true, ↓reduceDIte]
  · intro hp0 hp1 ht; unfold parquet_checked_skip_scalar_typed
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
    subst tag; rfl
  · intro hp0 hp1 rfl
    constructor <;> intro h8 <;> unfold parquet_checked_skip_scalar_typed
    · rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
      simp only [show ¬ ((7 : Int) = 1) by omega, show ¬ ((7 : Int) = 2) by omega, show ¬ ((7 : Int) = 3) by omega,
                 show ¬ ((7 : Int) = 4) by omega, show ¬ ((7 : Int) = 5) by omega, show ¬ ((7 : Int) = 6) by omega,
                 or_self, h8, ↓reduceDIte]
    · rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
      simp only [show ¬ ((7 : Int) = 1) by omega, show ¬ ((7 : Int) = 2) by omega, show ¬ ((7 : Int) = 3) by omega,
                 show ¬ ((7 : Int) = 4) by omega, show ¬ ((7 : Int) = 5) by omega, show ¬ ((7 : Int) = 6) by omega,
                 or_self, show ¬ (8 ≤ end_ - p) by omega, ↓reduceDIte]
  · intro hle; unfold parquet_checked_skip_field_typed; rw [dite_eq_left hle]
  · intro hgt; unfold parquet_checked_skip_field_typed; rw [dite_eq_right (by omega)]
  · intro hneg
    refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    · rw [parquet_checked_skip_d1_typed]; rw [dite_eq_left hneg]
    · rw [parquet_checked_skip_d2_typed]; rw [dite_eq_left hneg]
    · rw [parquet_checked_skip_d3_typed]; rw [dite_eq_left hneg]
    · rw [parquet_checked_skip_d4_typed]; rw [dite_eq_left hneg]
    · rw [parquet_checked_skip_d5_typed]; rw [dite_eq_left hneg]
    · rw [parquet_checked_skip_d6_typed]; rw [dite_eq_left hneg]
    · rw [parquet_checked_skip_d7_typed]; rw [dite_eq_left hneg]
    · rw [parquet_checked_skip_d8_typed]; rw [dite_eq_left hneg]
  · intro hle
    refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    · unfold parquet_checked_skip_val_d1_typed; rw [dite_eq_left hle]
    · unfold parquet_checked_skip_val_d2_typed; rw [dite_eq_left hle]
    · unfold parquet_checked_skip_val_d3_typed; rw [dite_eq_left hle]
    · unfold parquet_checked_skip_val_d4_typed; rw [dite_eq_left hle]
    · unfold parquet_checked_skip_val_d5_typed; rw [dite_eq_left hle]
    · unfold parquet_checked_skip_val_d6_typed; rw [dite_eq_left hle]
    · unfold parquet_checked_skip_val_d7_typed; rw [dite_eq_left hle]
    · unfold parquet_checked_skip_val_d8_typed; rw [dite_eq_left hle]

theorem parquet_codec_ok_and_col_meta_step_universal
    (buf : List Int) (q end_ foff flags codec fid tg seen : Int) :
    (codec < 0 → parquet_checked_codec_ok_p_typed codec flags = false) ∧
    (parquet_checked_flag_set_p_typed flags 2 = true → 7 < codec →
      parquet_checked_codec_ok_p_typed codec flags = false) ∧
    (parquet_checked_flag_set_p_typed flags 4 = true → codec ≠ 0 →
      parquet_checked_codec_ok_p_typed codec flags = false) ∧
    (parquet_checked_codec_ok_p_typed 0 flags = true) ∧
    ((fid = 1 ∨ fid = 4) → tg ≠ 5 →
      parquet_checked_step_col_meta_typed buf q end_ foff flags (-1) fid tg seen = -4) ∧
    ((fid = 2 ∨ fid = 3) → tg ≠ 9 →
      parquet_checked_step_col_meta_typed buf q end_ foff flags (-1) fid tg seen = -4) ∧
    ((fid = 5 ∨ fid = 6 ∨ fid = 7 ∨ fid = 9 ∨ fid = 11) → tg ≠ 6 →
      parquet_checked_step_col_meta_typed buf q end_ foff flags (-1) fid tg seen = -4) ∧
    (fid = 4 → tg = 5 → parquet_checked_bit_set_p_typed seen 8 = false →
      0 ≤ parquet_checked_rd_uvar32_end_typed buf q end_ →
      parquet_checked_codec_ok_p_typed (parquet_checked_rd_zz_val_typed buf q end_) flags = false →
      parquet_checked_step_col_meta_typed buf q end_ foff flags (-1) 4 5 seen = -8) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hneg; unfold parquet_checked_codec_ok_p_typed
    simp only [show ¬ (codec ≥ 0) by omega, ↓reduceDIte]
  · intro hf2 hgt; unfold parquet_checked_codec_ok_p_typed
    simp only [hf2, Bool.not_true, Bool.false_or, show ¬ (codec ≤ 7) by omega, decide_false,
               Bool.false_eq_true, ↓reduceDIte]
    split <;> rfl
  · intro hf4 hne; unfold parquet_checked_codec_ok_p_typed
    simp only [hf4, Bool.not_true, Bool.false_or, hne, decide_false]
    repeat (split <;> try rfl)
  · unfold parquet_checked_codec_ok_p_typed
    simp only [show (0 : Int) ≥ 0 by omega, show (0 : Int) ≤ 7 by omega, decide_true,
               Bool.or_true, ↓reduceDIte]
  · intro hf htg; unfold parquet_checked_step_col_meta_typed
    rcases hf with rfl | rfl <;>
      simp only [decide_true, Bool.true_or, Bool.or_true, htg, decide_false, Bool.not_false, ↓reduceDIte]
  · intro hf htg; unfold parquet_checked_step_col_meta_typed
    rcases hf with rfl | rfl <;>
      simp only [show ¬ ((2 : Int) = 1) by omega, show ¬ ((2 : Int) = 4) by omega,
                 show ¬ ((3 : Int) = 1) by omega, show ¬ ((3 : Int) = 4) by omega,
                 decide_false, decide_true, Bool.or_self, Bool.true_or, Bool.or_true,
                 Bool.false_eq_true, Bool.not_false, htg, ↓reduceDIte]
  · intro hf htg; unfold parquet_checked_step_col_meta_typed
    rcases hf with rfl | rfl | rfl | rfl | rfl <;>
      simp only [show (5 : Int) ≠ 15 by decide, show (6 : Int) ≠ 15 by decide, show (7 : Int) ≠ 15 by decide,
                 show (9 : Int) ≠ 15 by decide, show (11 : Int) ≠ 15 by decide,
                 show ¬ ((5 : Int) = 1) by omega, show ¬ ((5 : Int) = 2) by omega,
                 show ¬ ((5 : Int) = 3) by omega, show ¬ ((5 : Int) = 4) by omega,
                 show ¬ ((6 : Int) = 1) by omega, show ¬ ((6 : Int) = 2) by omega,
                 show ¬ ((6 : Int) = 3) by omega, show ¬ ((6 : Int) = 4) by omega,
                 show ¬ ((7 : Int) = 1) by omega, show ¬ ((7 : Int) = 2) by omega,
                 show ¬ ((7 : Int) = 3) by omega, show ¬ ((7 : Int) = 4) by omega,
                 show ¬ ((9 : Int) = 1) by omega, show ¬ ((9 : Int) = 2) by omega,
                 show ¬ ((9 : Int) = 3) by omega, show ¬ ((9 : Int) = 4) by omega,
                 show ¬ ((11 : Int) = 1) by omega, show ¬ ((11 : Int) = 2) by omega,
                 show ¬ ((11 : Int) = 3) by omega, show ¬ ((11 : Int) = 4) by omega,
                 decide_false, decide_true, Bool.or_self, Bool.true_or, Bool.or_true,
                 Bool.false_eq_true, Bool.not_false, htg, ↓reduceDIte]
  · intro rfl rfl hseen hq2 hbad; unfold parquet_checked_step_col_meta_typed
    simp only [show ¬ ((4 : Int) = 1) by omega, decide_true, decide_false, Bool.or_true, hseen,
               Bool.false_eq_true, Bool.not_true, show ¬ (parquet_checked_rd_uvar32_end_typed buf q end_ < 0) by omega,
               hbad, Bool.not_false, Bool.false_and, Bool.true_and, ↓reduceDIte]



/-! Boundary contracts are local to the extracted operation so a changed guard
    can be checked independently of the lemmas about its callers. -/

theorem parquet_metadata_layout (m : List Int) (e : Int) :
    aI64VecLenTyped parquet_checked_parquet_meta_new_typed = 10 ∧
    aI64VecLenTyped parquet_checked_parquet_page_meta_new_typed = 6 ∧
    parquet_checked_parquet_meta_rc_typed [] = -1 ∧
    parquet_checked_clear_short_meta_typed m = parquet_checked_clear_short_meta_loop_typed
      m 0 (aI64VecLenTyped m) (aI64VecLenTyped m) (by unfold aI64VecLenTyped; exact Int.natCast_nonneg _) ∧
    parquet_checked_meta_fail_typed m e = parquet_checked_meta_write_typed m e (-1) (-1)
      (-1) (-1) (-1) (-1) (-1) (-1) (-1) := by
  exact ⟨by decide, by decide, by decide, rfl, rfl⟩

theorem parquet_magic_bytes (b : List Int) (p : Int) :
    (parquet_checked_par1_magic_p_typed b p = true ↔
      parquet_checked_get_u8_typed b p = 80 ∧ parquet_checked_get_u8_typed b (p+1) = 65 ∧
      parquet_checked_get_u8_typed b (p+2) = 82 ∧ parquet_checked_get_u8_typed b (p+3) = 49) ∧
    parquet_checked_get_le32_typed b p =
      parquet_checked_get_u8_typed b p + parquet_checked_get_u8_typed b (p+1) * 256 +
      (parquet_checked_get_u8_typed b (p+2) * 65536 + parquet_checked_get_u8_typed b (p+3) * 16777216) := by
  refine ⟨?_, rfl⟩
  unfold parquet_checked_par1_magic_p_typed
  constructor
  · intro h
    repeat (split at h <;> try cases h)
    exact ⟨‹_›, ‹_›, ‹_›, of_decide_eq_true h⟩
  · rintro ⟨h0, h1, h2, h3⟩; simp only [h0, h1, h2, h3, ↓reduceDIte, decide_true]

theorem parquet_bad_caps (b m : List Int) (p n f a s r c u : Int)
    (h : a ≤ 0 ∨ s ≤ 0 ∨ r ≤ 0 ∨ c ≤ 0 ∨ u ≤ 0) :
    parquet_checked_parquet_validate_into_typed b p n f a s r c u m = parquet_checked_meta_fail_typed m (-1) := by
  unfold parquet_checked_parquet_validate_into_typed
  rw [dite_eq_left (by repeat (first | assumption | (split <;> try rfl) | omega))]

theorem parquet_short_magic (b m : List Int) (p n : Int) (hm : 10 ≤ aI64VecLenTyped m)
    (hs : parquet_checked_check_span_typed (aU8VecLenTyped b) p n = true)
    (h : n < 12 ∨ parquet_checked_par1_magic_p_typed b p = false ∨
      parquet_checked_par1_magic_p_typed b (p + (n-4)) = false) :
    parquet_checked_parquet_validate_into_typed b p n 0 1 1 1 1 1 m = parquet_checked_meta_fail_typed m (-2) := by
  unfold parquet_checked_parquet_validate_into_typed
  rw [dite_eq_right (by simp only [show ¬ aI64VecLenTyped m < 10 by omega, hs,
    show parquet_checked_parquet_flags_valid_p_typed 0 = true by decide,
    show ¬ ((1 : Int) ≤ 0) by decide, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]; decide)]
  rw [dite_eq_left (by
    split
    · rfl
    · split
      · rfl
      · rcases h with h|h|h
        · omega
        · rename_i hn
          rw [h, Bool.not_false] at hn; contradiction
        · rw [h]; rfl)]

theorem parquet_thrift_collections (b : List Int) (p e t et n wt : Int)
    (hp : 0 ≤ p) (he : p < e) (ht : t = 1 ∨ t = 2) :
    (parquet_checked_list_et_ok_p_typed et n wt = true ↔ et = wt ∨ n = 0 ∧ et = 0) ∧
    parquet_checked_skip_scalar_typed b p e t =
      (if parquet_checked_get_u8_typed b p = 1 ∨ parquet_checked_get_u8_typed b p = 2 then p+1 else -4) := by
  constructor
  · simp [parquet_checked_list_et_ok_p_typed]
  · unfold parquet_checked_skip_scalar_typed
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega), dite_eq_left ht]
    simp only [Bool.or_eq_true, decide_eq_true_eq]; split <;> rfl

/-- Reject a zero long-form identifier and overflow in the last i64 byte, at any offset. -/
theorem parquet_compact_limits (b : List Int) (p e prev : Int) (hp : 0 ≤ p) (he : p < e) :
    (parquet_checked_get_u8_typed b p = 3 → parquet_checked_rd_zz_val_typed b (p+1) e = 0 →
      parquet_checked_next_field_pos_typed b p e prev = -4) ∧
    (parquet_checked_get_u8_typed b p > 1 → parquet_checked_skip_uvar_loop_typed b p e 1 1 (by decide) = -4) := by
  constructor
  · intro h hz
    unfold parquet_checked_next_field_pos_typed
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
    simp only [h, hz, show (3 : Int) ≠ 0 by decide,
      show parquet_checked_valid_wire_p_typed (Int.fmod 3 16) = true by decide,
      show ¬ Int.fdiv 3 16 > 0 by decide, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    split <;> rfl
  · intro h
    rw [parquet_checked_skip_uvar_loop_typed, dite_eq_right (by decide), dite_eq_right (by omega)]
    simp only [h, decide_true, Bool.and_self, ↓reduceDIte]

/-- Schema STOP is invalid for typed roots, nonterminal leaves or zero-width fixed bytes. -/
theorem parquet_schema_shape (m : List Int) (pt width children : Int) (ht : pt ≥ 0) :
    parquet_checked_parse_schema_elem_into_typed [0] 0 1 true 0 3 pt width children 1 m (by decide) =
      parquet_checked_put_i64_typed m 0 (-5) ∧
    (children > 0 ∨ (pt = 7 ∧ width ≤ 0) →
      parquet_checked_parse_schema_elem_into_typed [0] 0 1 false 0 11 pt width children 1 m (by decide) =
        parquet_checked_put_i64_typed m 0 (-5)) := by
  constructor
  · rw [parquet_checked_parse_schema_elem_into_typed]
    simp only [ht, ↓reduceDIte]; rfl
  · intro bad
    rw [parquet_checked_parse_schema_elem_into_typed]
    simp only [ht, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, bad, ↓reduceDIte]; rfl

/-- The wire type and the schema agreement test both apply before accepting a physical type. -/
theorem parquet_physical_type (b : List Int) (q e f flags ty : Int)
    (h : parquet_checked_rd_uvar32_end_typed b q e ≥ 0) :
    (parquet_checked_rd_zz_val_typed b q e > 7 → parquet_checked_step_schema_field_typed b q e 1 5 0 = -5) ∧
    (ty ≥ 0 → parquet_checked_rd_zz_val_typed b q e ≠ ty →
      parquet_checked_step_col_meta_typed b q e f flags ty 1 5 0 = -7) := by
  have hn : ¬ parquet_checked_rd_uvar32_end_typed b q e < 0 := by omega
  constructor
  · intro hv
    simp [parquet_checked_step_schema_field_typed, parquet_checked_bit_set_p_typed, hn, hv,
      -parquet_checked_rd_uvar32_end_typed, -parquet_checked_rd_zz_val_typed]
  · intro ht hv
    simp [parquet_checked_step_col_meta_typed, parquet_checked_bit_set_p_typed, hn, ht, hv,
      -parquet_checked_rd_uvar32_end_typed, -parquet_checked_rd_zz_val_typed]

/-- Duplicate fields must fail before attempting to read the replacement value. -/
theorem parquet_duplicate_fields (b m : List Int) (q e cap ty : Int) :
    parquet_checked_step_schema_field_typed b q e 1 5 2 = -5 ∧
    parquet_checked_step_schema_field_typed b q e 4 8 1 = -5 ∧
    parquet_checked_step_col_meta_typed b q e e 0 ty 1 5 1 = -7 ∧
    parquet_checked_step_col_meta_typed b q e e 0 ty 2 9 2 = -7 ∧
    parquet_checked_step_col_meta_typed b q e e 0 ty 5 6 16 = -7 ∧
    parquet_checked_step_row_group_typed b q e 0 e e 0 cap cap ty 0 0 1 9 1 m = parquet_checked_meta_fail_typed m (-7) ∧
    parquet_checked_step_row_group_typed b q e 0 e e 0 cap cap ty 0 0 3 6 4 m = parquet_checked_meta_fail_typed m (-7) := by
  exact ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩

theorem parquet_duplicate_schema (b m : List Int) (q e cap : Int)
    (h : parquet_checked_bit_set_p_typed (parquet_checked_get_i64_typed m 2) 2 = true) :
    parquet_checked_step_fmd_schema_typed b q e cap 9 m = parquet_checked_meta_fail_typed m (-5) := by
  unfold parquet_checked_step_fmd_schema_typed
  simp only [decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, h]

theorem parquet_duplicate_chunk (b m : List Int) (q e f ty : Int) :
    let step := parquet_checked_step_col_chunk_typed b q e 0 e f 0 e ty
    let bad := parquet_checked_meta_fail_typed m (-7)
    step 2 6 1 m = bad ∧ step 3 12 2 m = bad ∧ step 4 6 4 m = bad ∧
    step 5 5 8 m = bad ∧ step 6 6 16 m = bad ∧ step 7 5 32 m = bad := by
  refine ⟨rfl, ?_, rfl, rfl, rfl, rfl⟩
  simp only [parquet_checked_step_col_chunk_typed, show (3 : Int) ≠ 1 by decide,
    show (3 : Int) ≠ 2 by decide, show parquet_checked_bit_set_p_typed 2 2 = true by decide,
    decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]

/-- STOP with missing sizes, rows or file_offset cannot be repaired by metadata. -/
theorem parquet_required_fields (m : List Int) (e f cap ty : Int) :
    parquet_checked_parse_row_group_typed [0] 0 1 0 e f 0 cap cap ty 0 0 0 5 1 m (by decide) =
      parquet_checked_meta_fail_typed m (-7) ∧
    parquet_checked_parse_row_group_typed [0] 0 1 0 e f 0 cap cap ty 0 0 0 3 1 m (by decide) =
      parquet_checked_meta_fail_typed m (-7) ∧
    parquet_checked_parse_col_chunk_typed [0] 0 1 0 e f 0 cap ty 0 2 0 0 0 0 (-1) 1 m (by decide) =
      parquet_checked_meta_fail_typed m (-7) := by
  refine ⟨?_, ?_, ?_⟩
  · rw [parquet_checked_parse_row_group_typed]; rfl
  · rw [parquet_checked_parse_row_group_typed]; rfl
  · rw [parquet_checked_parse_col_chunk_typed]; rfl

theorem parquet_schema_topology (b m : List Int) (p e pending leaves a c k : Int)
    (hp : p ≥ 0) (hk : k > 0) :
    (pending ≠ 0 → parquet_checked_parse_schema_list_into_typed b p e 0 false pending leaves a c (-1) m (by decide) =
        parquet_checked_put_i64_typed m 0 (-5)) ∧
    (pending ≤ 0 → parquet_checked_parse_schema_list_into_typed b p e k false pending leaves a c (-1) m (by omega) =
        parquet_checked_put_i64_typed m 0 (-5)) := by
  constructor <;> intro h <;> rw [parquet_checked_parse_schema_list_into_typed, dite_eq_right (by omega)]
  · rw [dite_eq_left (by decide), dite_eq_left (by rw [Bool.not_eq_true', decide_eq_false_iff_not]; omega)]
  · rw [dite_eq_right (by omega), dite_eq_left h]

theorem parquet_file_offset_and_columns (v len legacy expected count : Int) :
    (parquet_checked_file_offset_ok_p_typed v len legacy = true ↔ 0 ≤ v ∧ (v < len ∨ v = legacy)) ∧
    (len > 0 → parquet_checked_file_offset_ok_p_typed 0 len legacy = true) ∧
    (parquet_checked_columns_ok_p_typed expected count = true ↔ expected ≥ 0 ∧ expected = count) := by
  simp [parquet_checked_file_offset_ok_p_typed, parquet_checked_columns_ok_p_typed] <;> omega

theorem parquet_index_extent (ho hl : Bool) (p n f : Int) :
    parquet_checked_index_ok_p_typed ho hl p n f = true ↔
      (ho = false ∧ hl = false) ∨ (ho = true ∧ hl = true ∧ p ≥ 4 ∧ n > 0 ∧ p+n ≤ f) := by
  cases ho <;> cases hl <;> simp [parquet_checked_index_ok_p_typed] <;> omega

theorem parquet_dictionary_extent (f c d x : Int) (hx : x ≥ 0) :
    parquet_checked_col_data_ok_p_typed f c d x = true ↔
      4 ≤ x ∧ x < d ∧ d < x+c ∧ x+c ≤ f := by
  unfold parquet_checked_col_data_ok_p_typed
  simp only [hx, ↓reduceDIte, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]; omega

theorem parquet_empty_extent (f n u d x : Int) :
    (parquet_checked_col_empty_ok_p_typed f n u d x = true ↔
      n = 0 ∧ x < 0 ∧ u = 0 ∧ (d = 0 ∨ 4 ≤ d ∧ d ≤ f)) ∧
    (parquet_checked_col_dict_only_ok_p_typed f n u x = true ↔
      n = 0 ∧ 4 ≤ x ∧ x < f ∧ x+u ≤ f) := by
  simp only [parquet_checked_col_empty_ok_p_typed, parquet_checked_col_dict_only_ok_p_typed,
    Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]; omega

theorem parquet_budget_step (f cap ac au c u : Int) :
    parquet_checked_budget_ok_p_typed f cap ac au c u = true ↔ ac+c ≤ f-4 ∧ au+u ≤ cap := by
  simp only [parquet_checked_budget_ok_p_typed, Bool.and_eq_true, decide_eq_true_eq]; omega

/-- Telescoping bound over arbitrary extents, without any disjointness assumption. -/
theorem parquet_linear_scan_budget (f cap ac au : Int) (xs : List (Int × Int))
    (h0 : ac ≤ f-4 ∧ au ≤ cap)
    (h : ∀ i : Nat, i < xs.length → parquet_checked_budget_ok_p_typed f cap
      (ac + ((xs.take i).map Prod.fst).sum) (au + ((xs.take i).map Prod.snd).sum)
      xs[i]!.1 xs[i]!.2 = true) :
    ac + (xs.map Prod.fst).sum ≤ f-4 ∧ au + (xs.map Prod.snd).sum ≤ cap := by
  induction xs generalizing ac au with
  | nil => simpa
  | cons x xs ih =>
    have h1 : ac + x.1 ≤ f-4 ∧ au + x.2 ≤ cap := by
      have step := h 0 (by simp)
      simp [parquet_checked_budget_ok_p_typed] at step
      omega
    have h2 := ih (ac+x.1) (au+x.2) h1 (by
      intro i hi
      simpa [List.take_succ_cons, Int.add_assoc] using h (i+1) (by simp [hi]))
    simpa [Int.add_assoc] using h2

theorem parquet_page_charge (p q lim c u left kind : Int) :
    parquet_checked_page_charge_ok_p_typed p q lim c u left kind = true ↔
      p < q ∧ 0 ≤ c ∧ q+c ≤ lim ∧ 0 ≤ u ∧ q-p+u ≤ left ∧ (kind ≠ 2 ∨ q+c = lim) := by
  simp only [parquet_checked_page_charge_ok_p_typed, Bool.and_eq_true, Bool.or_eq_true,
    Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq]; omega

theorem parquet_scan_exact_end (b m : List Int) (e lim kind left codec n k : Int) (hk : k ≥ 0) :
    parquet_checked_scan_pages_typed b e e lim kind left codec n 1 0 0 false false k m hk =
      (if left = 0 ∧ n = 0 then parquet_checked_put_i64_typed (parquet_checked_put_i64_typed m 1 0) 0 0
       else parquet_checked_meta_fail_typed m (-10)) := by
  rw [parquet_checked_scan_pages_typed, dite_eq_left rfl]
  simp only [Bool.and_eq_true, decide_eq_true_eq, dite_eq_ite, Bool.false_eq_true, ↓reduceIte]

theorem parquet_finish_budget (b m : List Int) (q base f flags cap seen n c u d x codec : Int)
    (hs : Int.fmod seen 256 = 255) (he : parquet_checked_col_extent_ok_p_typed f n c u d x = true) :
    let ac := parquet_checked_get_i64_typed m 8
    let au := parquet_checked_get_i64_typed m 9
    let ok := parquet_checked_budget_ok_p_typed f cap ac au c u
    let sm := if parquet_checked_flag_set_p_typed flags 16 = true ∧ c > 0 then
        parquet_checked_validate_chunk_pages_typed b base d x c u codec n (parquet_checked_flag_set_p_typed flags 32) m else m
    parquet_checked_finish_col_meta_typed b q base f flags cap seen n c u d x codec m =
      if ok = false then parquet_checked_meta_fail_typed m (-11) else
      if parquet_checked_flag_set_p_typed flags 16 = true ∧ c > 0 ∧ parquet_checked_get_i64_typed sm 0 < 0 then sm
      else parquet_checked_put_i64_typed (parquet_checked_put_i64_typed (parquet_checked_put_i64_typed sm 0 q) 8 (ac+c)) 9 (au+u) := by
  unfold parquet_checked_finish_col_meta_typed
  simp only [hs, he, decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
    Bool.not_eq_true', Bool.and_eq_true, decide_eq_true_eq, dite_eq_ite, ← and_assoc]
  split <;> first | rfl | (split <;> simp_all only [↓reduceIte, true_and, false_and])

theorem parquet_encrypted_mark (seen flags : Int) :
    parquet_checked_cc_next_seen_typed seen 9 =
      (if parquet_checked_bit_set_p_typed seen 64 then seen else seen+64) ∧
    (parquet_checked_opaque_forbidden_p_typed flags = true ↔
      parquet_checked_flag_set_p_typed flags 1 ∨ parquet_checked_flag_set_p_typed flags 2 ∨
      parquet_checked_flag_set_p_typed flags 4 ∨ parquet_checked_flag_set_p_typed flags 16) := by
  constructor
  · unfold parquet_checked_cc_next_seen_typed
    simp only [show (9 : Int) ≠ 2 by decide, show (9 : Int) ≠ 3 by decide, show (9 : Int) ≠ 4 by decide,
      show (9 : Int) ≠ 5 by decide, show (9 : Int) ≠ 6 by decide, show (9 : Int) ≠ 7 by decide,
      ↓reduceDIte, parquet_checked_bit_add_typed, dite_eq_ite]
  · unfold parquet_checked_opaque_forbidden_p_typed
    dsimp only
    repeat (split <;> simp_all only [true_or, false_or, or_true, Bool.true_eq, not_true_eq_false, iff_self, Bool.false_eq_true])

theorem parquet_chunk_wire (b m : List Int) (q e base len f flags cap ty t seen : Int) :
    (parquet_checked_flag_set_p_typed flags 1 = true →
      parquet_checked_step_col_chunk_typed b q e base len f flags cap ty 8 t seen m = parquet_checked_meta_fail_typed m (-9) ∧
      parquet_checked_step_col_chunk_typed b q e base len f flags cap ty 9 t seen m = parquet_checked_meta_fail_typed m (-9)) ∧
    (parquet_checked_flag_set_p_typed flags 1 = false → t ≠ 8 →
      parquet_checked_step_col_chunk_typed b q e base len f flags cap ty 9 t seen m = parquet_checked_meta_fail_typed m (-4)) ∧
    (t ≠ 12 → parquet_checked_step_col_chunk_typed b q e base len f flags cap ty 3 t seen m = parquet_checked_meta_fail_typed m (-4)) := by
  refine ⟨?_, ?_, ?_⟩
  · intro h; unfold parquet_checked_flag_set_p_typed at h; constructor <;> simp [parquet_checked_step_col_chunk_typed, h]
  · intro h ht; unfold parquet_checked_flag_set_p_typed at h; simp [parquet_checked_step_col_chunk_typed, h, ht]
  · intro ht; simp [parquet_checked_step_col_chunk_typed, ht]

theorem parquet_page_kinds (p : Int) :
    parquet_checked_pty_bit_typed 0 = 8 ∧ parquet_checked_pty_bit_typed 1 = 16 ∧
    parquet_checked_pty_bit_typed 2 = 32 ∧ parquet_checked_pty_bit_typed 3 = 64 ∧
    parquet_checked_sh_bit_typed 5 = 8 ∧ parquet_checked_sh_bit_typed 6 = 16 ∧
    parquet_checked_sh_bit_typed 7 = 32 ∧ parquet_checked_sh_bit_typed 8 = 64 ∧
    parquet_checked_sh_nd_typed 5 = 15 ∧ parquet_checked_sh_nd_typed 7 = 3 ∧ parquet_checked_sh_nd_typed 8 = 63 ∧
    (parquet_checked_page_kind_ok_p_typed p 1 = true ↔ p = 0 ∨ p = 3) ∧
    (parquet_checked_page_kind_ok_p_typed p 2 = true ↔ p = 2) := by
  simp [parquet_checked_page_kind_ok_p_typed, parquet_checked_pty_bit_typed, parquet_checked_sh_bit_typed,
    parquet_checked_sh_nd_typed]

theorem parquet_page_shape (s p l u c : Int) :
    let levels := if l < 0 then -1-l else l
    parquet_checked_page_shape_ok_p_typed s p l u c = true ↔
      s = 7 + parquet_checked_pty_bit_typed p ∧ (p = 3 → levels ≤ c ∧ levels ≤ u ∧ (l < 0 → c = u)) := by
  simp only [parquet_checked_page_shape_ok_p_typed, Bool.and_eq_true, Bool.or_eq_true,
    Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq, dite_eq_ite]; omega

theorem parquet_v2_counts (nv nn nr dl rl : Int) :
    parquet_checked_v2_counts_ok_p_typed nv nn nr dl rl = true ↔
      nn ≤ nv ∧ nr ≤ nv ∧ (nv = 0 ∨ nr > 0) ∧ dl+rl ≤ 2147483647 := by
  simp only [parquet_checked_v2_counts_ok_p_typed, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]; omega

theorem parquet_encoding_codes (v q : Int) :
    (parquet_checked_valid_encoding_p_typed v = true ↔ v = 0 ∨ 2 ≤ v ∧ v ≤ 10) ∧
    parquet_checked_role_encoding_end_typed 5 3 v q = (if v = 3 ∨ v = 4 then q else -10) ∧
    parquet_checked_role_encoding_end_typed 5 4 v q = (if v = 3 ∨ v = 4 then q else -10) ∧
    parquet_checked_role_encoding_end_typed 7 2 v q = (if v = 0 ∨ v = 2 then q else -10) := by
  simp [parquet_checked_role_encoding_end_typed, parquet_checked_valid_encoding_p_typed, dite_eq_ite] <;> omega

theorem parquet_page_dispatch (b m : List Int) (p n cap : Int) :
    parquet_checked_parquet_validate_page_header_into_typed b p n cap m =
      if aI64VecLenTyped m < 6 ∨ cap ≤ 0 ∨ parquet_checked_check_span_typed (aU8VecLenTyped b) p n = false then
        parquet_checked_page_meta_write_typed m (-1) (-1) (-1) (-1) (-1) (-1)
      else parquet_checked_parse_page_hdr_into_typed b p (p+n) cap n 0 m := by
  unfold parquet_checked_parquet_validate_page_header_into_typed
  by_cases h : aI64VecLenTyped m < 6 <;> by_cases hc : cap ≤ 0 <;>
    simp only [h, hc, ↓reduceDIte, Bool.not_eq_true', dite_eq_ite, true_or, false_or, ↓reduceIte]

theorem parquet_page_scalar_duplicate (b : List Int) (p e u c f s : Int)
    (h : parquet_checked_bit_set_p_typed s (parquet_checked_cm_bit_typed f) = true) :
    parquet_checked_step_page_scalar_typed b p e u c f 5 s = -10 := by
  unfold parquet_checked_step_page_scalar_typed
  rw [dite_eq_left (by simp only [decide_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, h])]

theorem parquet_copy_step (a b : List Int) (p q i n k : Int) (hk : k > 0) (hi : i < n) :
    parquet_checked_copy_u8_loop_typed a p b q i n k (by omega) =
      parquet_checked_copy_u8_loop_typed (parquet_checked_put_u8_typed a (p+i)
        (parquet_checked_get_u8_typed b (q+i))) p b q (i+1) n (k-1) (by omega) := by
  rw [parquet_checked_copy_u8_loop_typed, dite_eq_right (by omega), dite_eq_right (by omega)]

theorem parquet_plain_layout (src dst : List Int) (sp n wp : Int) (hn : n ≥ 0)
    (hs : parquet_checked_check_span_typed (aU8VecLenTyped src) sp n = true)
    (hc : parquet_checked_parquet_encode_min_check_typed n (aU8VecLenTyped dst) wp ≥ 0) :
    let ph := 15 + 2 * parquet_checked_uvar_len_typed ((n+4)*2)
    let cs := ph + (n+4)
    let fs := 51 + 3 * parquet_checked_uvar_len_typed (cs*2)
    let foot := wp+4+cs
    let page := parquet_checked_write_min_page_hdr_typed (parquet_checked_put_par1_typed dst wp) (wp+4) (n+4)
    let body := parquet_checked_put_le32_typed page (wp+4+ph) n
    let data := parquet_checked_copy_u8_loop_typed body (wp+4+(ph+4)) src sp 0 n n hn
    let fmd := parquet_checked_write_min_fmd_typed data foot cs
    parquet_checked_parquet_encode_min_into_typed src sp n dst wp =
      parquet_checked_put_par1_typed (parquet_checked_put_le32_typed fmd (foot+fs) fs) (foot+fs+4) := by
  unfold parquet_checked_parquet_encode_min_into_typed
  rw [dite_eq_right (by omega), dite_eq_right (by rw [dite_eq_right (by rw [hs]; decide), decide_eq_true_eq]; omega)]


/-- Error witnesses distinguish wrong codes and stale output slots. -/
theorem parquet_fail_slot :
    parquet_checked_get_i64_typed (parquet_checked_meta_fail_typed parquet_checked_parquet_meta_new_typed (-7)) 1 = -1 := by
  decide

theorem parquet_stop_errors :
    parquet_checked_get_i64_typed (parquet_checked_parse_fmd_loop_typed [0,0] 0 2 0 14 4 2 0 1 1 1 1
      (-1) 0 0 0 1 [0,0,0,0,0,0,0,0,0,0] (by decide)) 0 = -4 ∧
    parquet_checked_get_i64_typed (parquet_checked_parse_fmd_loop_typed [0] 0 1 0 13 4 1 0 1 1 1 1
      (-1) 0 0 0 1 [0,0,0,0,0,0,0,0,0,0] (by decide)) 0 = -5 := by
  constructor <;> rw [parquet_checked_parse_fmd_loop_typed] <;> decide

theorem parquet_schema_cap_error :
    parquet_checked_get_i64_typed (parquet_checked_step_fmd_schema_typed [44,0,0] 0 3 1 9
      [0,0,0,0,0,0,0,0,0,0]) 0 = -6 := by decide

theorem parquet_version_slot (b m : List Int) (q e f v : Int) (hv12 : v = 1 ∨ v = 2)
    (h : parquet_checked_bit_set_p_typed (parquet_checked_get_i64_typed m 2) 1 = false)
    (hq : parquet_checked_rd_uvar32_end_typed b q e ≥ 0)
    (hv : parquet_checked_rd_zz_val_typed b q e = v) :
    parquet_checked_step_fmd_field_typed b q e f 1 5 m =
      parquet_checked_put_i64_typed (parquet_checked_put_i64_typed (parquet_checked_put_i64_typed
        (parquet_checked_put_i64_typed m 0 (parquet_checked_rd_uvar32_end_typed b q e)) 1 v) 2
        (parquet_checked_bit_add_typed (parquet_checked_get_i64_typed m 2) 1)) 3 1 := by
  unfold parquet_checked_step_fmd_field_typed
  simp only [decide_true, Bool.not_true, Bool.false_eq_true, h, hv,
    show ¬ parquet_checked_rd_uvar32_end_typed b q e < 0 by omega, ↓reduceDIte]
  rcases hv12 with rfl | rfl <;> rfl

theorem parquet_schema_slot (b m : List Int) (q e cap n : Int) (hn : n > 0)
    (h : parquet_checked_bit_set_p_typed (parquet_checked_get_i64_typed m 2) 2 = false)
    (hq : parquet_checked_rd_list_pos_typed b q e ≥ 0)
    (hc : parquet_checked_rd_list_cnt_typed b q e = n)
    (ht : parquet_checked_list_et_ok_p_typed (Int.fmod (parquet_checked_get_u8_typed b q) 16) n 12 = true) :
    let result := parquet_checked_parse_schema_list_into_typed b (parquet_checked_rd_list_pos_typed b q e)
      e n true 1 0 0 0 (-1) m (by omega)
    let pos := parquet_checked_get_i64_typed result 0
    parquet_checked_step_fmd_schema_typed b q e cap 9 m =
      if n > cap then parquet_checked_meta_fail_typed m (-6) else
      if pos < 0 then parquet_checked_meta_fail_typed result pos else
      parquet_checked_put_i64_typed (parquet_checked_put_i64_typed result 4 n) 5 (parquet_checked_get_i64_typed m 5) := by
  unfold parquet_checked_step_fmd_schema_typed
  simp only [decide_true, Bool.not_true, Bool.false_eq_true, h, hc, ht, show n ≠ 0 by omega,
    show ¬ n < 0 by omega, show ¬ parquet_checked_rd_list_pos_typed b q e < 0 by omega, ↓reduceDIte]
  split <;> first | rfl | (split <;> rfl)

theorem parquet_row_group_cap (b m : List Int) (q e cap n : Int)
    (hq : parquet_checked_rd_list_pos_typed b q e ≥ 0) (hc : parquet_checked_rd_list_cnt_typed b q e = n)
    (ht : parquet_checked_list_et_ok_p_typed (Int.fmod (parquet_checked_get_u8_typed b q) 16) n 12 = true)
    (hb : n > cap - parquet_checked_get_i64_typed m 7) :
    parquet_checked_step_row_group_typed b q e 0 e e 0 cap e n 0 0 1 9 0 m = parquet_checked_meta_fail_typed m (-6) := by
  unfold parquet_checked_step_row_group_typed
  simp only [decide_true, Bool.not_true, Bool.false_eq_true, show parquet_checked_bit_set_p_typed 0 1 = false by decide,
    hc, ht, hb, show ¬ parquet_checked_rd_list_pos_typed b q e < 0 by omega, ↓reduceDIte]

theorem parquet_fmd_stop (b m : List Int) (p q e f sz leaves count k : Int) (hk : k > 0)
    (hq : parquet_checked_next_field_pos_typed b p e (parquet_checked_get_i64_typed m 3) = q)
    (hp : 0 ≤ q) (hs : parquet_checked_next_field_tag_typed b p = 0) :
    parquet_checked_parse_fmd_loop_typed b p e 0 e f sz 0 1 1 1 1 leaves 0 0 count k m (by omega) =
      if parquet_checked_footer_end_ok_p_typed q e (parquet_checked_get_i64_typed m 2) = false then
        parquet_checked_meta_fail_typed m (-4) else
      if Int.fmod (parquet_checked_get_i64_typed m 2) 16 ≠ 15 then parquet_checked_meta_fail_typed m (-5) else
      if parquet_checked_get_i64_typed m 6 ≠ parquet_checked_get_i64_typed m 5 then parquet_checked_meta_fail_typed m (-7) else
      parquet_checked_put_i64_typed (parquet_checked_put_i64_typed (parquet_checked_put_i64_typed
        (parquet_checked_put_i64_typed m 0 0) 2 f) 3 sz) 6 count := by
  rw [parquet_checked_parse_fmd_loop_typed, dite_eq_right (by omega)]
  simp only [hq, hs, show ¬ q < 0 by omega, ↓reduceDIte, Bool.not_eq_true', decide_eq_false_iff_not, ne_eq]
  split <;> first | rfl | (split <;> first | rfl | (split <;> rfl))

theorem parquet_page_bad_bounds (b m : List Int) (p e u c w : Int) :
    (p < 0 ∨ e < p ∨ u < 0 ∨ c < 0 → parquet_checked_parse_page_hdr_into_typed b p e u c w m =
      parquet_checked_page_meta_write_typed m (-10) (-1) (-1) (-1) (-1) (-1)) ∧
    (w ≠ 3 → w ≠ 4 → parquet_checked_role_encoding_end_typed 5 4 w e = -10) ∧
    (w ≠ 0 → w ≠ 2 → parquet_checked_role_encoding_end_typed 7 2 w e = -10) := by
  refine ⟨?_, ?_, ?_⟩
  · intro h; unfold parquet_checked_parse_page_hdr_into_typed
    rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
  · intro h3 h4; simp [parquet_checked_role_encoding_end_typed, h3, h4]
  · intro h0 h2; simp [parquet_checked_role_encoding_end_typed, h0, h2]

theorem parquet_encoded_size (n : Int) (h : 0 ≤ n) (hu : n ≤ 536870911) :
    let size := 15 + 2 * parquet_checked_uvar_len_typed ((n+4)*2) + (n+4)
    parquet_checked_parquet_encode_min_size_typed n = 63 + (size + 3 * parquet_checked_uvar_len_typed (size*2)) := by
  unfold parquet_checked_parquet_encode_min_size_typed
  rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]

/-- Concrete vectors for tags that must be rejected before scanning a body. -/
theorem parquet_column_encryption_witness (b m : List Int) (q e f ty : Int) :
    parquet_checked_step_fmd_field_typed b q e 1 9 8 m = parquet_checked_meta_fail_typed m (-9) ∧
    parquet_checked_step_col_chunk_typed b q e 0 e f 0 e ty 8 5 0 m = parquet_checked_meta_fail_typed m (-7) ∧
    parquet_checked_step_col_chunk_typed [0] 0 1 0 e f 0 e ty 9 8 0 m = parquet_checked_meta_fail_typed m (-7) ∧
    parquet_checked_step_col_chunk_typed [] 0 0 0 10 4 0 10 0 9 5 0 parquet_checked_parquet_meta_new_typed =
      parquet_checked_meta_fail_typed parquet_checked_parquet_meta_new_typed (-4) ∧
    parquet_checked_opaque_forbidden_p_typed 16 = true ∧ parquet_checked_cc_next_seen_typed 64 9 = 64 := by
  refine ⟨rfl, rfl, ?_, by decide⟩
  simp only [parquet_checked_step_col_chunk_typed, show (9 : Int) ≠ 1 by decide,
    show (9 : Int) ≠ 2 by decide, show (9 : Int) ≠ 3 by decide, show (9 : Int) ≠ 4 by decide,
    show (9 : Int) ≠ 5 by decide, show (9 : Int) ≠ 6 by decide, show (9 : Int) ≠ 7 by decide,
    show (9 : Int) ≠ 8 by decide, show parquet_checked_flag_set_p_typed 0 1 = false by decide,
    show parquet_checked_bit_set_p_typed 0 64 = false by decide,
    show parquet_checked_rd_uvar32_end_typed [0] 0 1 = 1 by
      unfold parquet_checked_rd_uvar32_end_typed; rw [parquet_checked_skip_uvar_loop_typed]; rfl,
    show parquet_checked_rd_uvar_val_typed [0] 0 1 9 1 0 (by decide) = 0 by
      rw [parquet_checked_rd_uvar_val_typed]; rfl,
    decide_false, Bool.false_or, Bool.false_eq_true, Bool.not_true, decide_true, ↓reduceDIte] <;> rfl

theorem parquet_page_witness :
    parquet_checked_page_shape_ok_p_typed 15 0 0 4 4 = true ∧
    parquet_checked_page_shape_ok_p_typed 79 3 1 4 4 = false ∧
    parquet_checked_page_shape_ok_p_typed 71 3 5 4 8 = false ∧
    parquet_checked_valid_encoding_p_typed 99 = false ∧ parquet_checked_v2_counts_ok_p_typed 1 2 1 0 0 = false := by decide

theorem parquet_budget_witness :
    parquet_checked_budget_ok_p_typed 54 100 0 0 50 50 = true ∧
    parquet_checked_budget_ok_p_typed 54 100 50 50 50 50 = false ∧
    parquet_checked_col_data_ok_p_typed 54 50 18 4 = true ∧
    parquet_checked_col_data_ok_p_typed 54 51 18 4 = false := by decide

theorem parquet_encoder_witness :
    parquet_checked_parquet_encode_min_size_typed 0 = 87 ∧ parquet_checked_parquet_encode_min_size_typed 4 = 91 ∧
    parquet_checked_get_le32_typed (parquet_checked_put_le32_typed [0,0,0,0] 0 20000) 0 = 20000 := by decide

/-- Minimal encoder `uvar-len`, `parquet-encode-min-size` (`>= 87` on valid
    `0..536870911`, `-12` outside), and `parquet-encode-min-check` exact bounds. -/
theorem parquet_encode_min_size_and_check_universal (pay_len dst_len wp : Int) :
    (0 ≤ pay_len → pay_len ≤ 536870911 →
      1 ≤ parquet_checked_uvar_len_typed ((pay_len + 4) * 2) ∧
      parquet_checked_uvar_len_typed ((pay_len + 4) * 2) ≤ 6 ∧
      87 ≤ parquet_checked_parquet_encode_min_size_typed pay_len) ∧
    ((pay_len < 0 ∨ pay_len > 536870911) →
      parquet_checked_parquet_encode_min_size_typed pay_len = -12) ∧
    ((parquet_checked_parquet_encode_min_size_typed pay_len < 0 ∨ dst_len < 0 ∨ wp < 0 ∨
      wp > dst_len ∨ dst_len - wp < parquet_checked_parquet_encode_min_size_typed pay_len) →
      parquet_checked_parquet_encode_min_check_typed pay_len dst_len wp = -12) ∧
    (0 ≤ pay_len → pay_len ≤ 536870911 → 0 ≤ dst_len → 0 ≤ wp → wp ≤ dst_len →
      parquet_checked_parquet_encode_min_size_typed pay_len ≤ dst_len - wp →
      parquet_checked_parquet_encode_min_check_typed pay_len dst_len wp =
        parquet_checked_parquet_encode_min_size_typed pay_len) := by
  have huv : ∀ (u : Int), 1 ≤ parquet_checked_uvar_len_typed u ∧ parquet_checked_uvar_len_typed u ≤ 6 := by
    intro u; unfold parquet_checked_uvar_len_typed; repeat (split <;> try omega)
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro h0 h1
    have hvl := huv ((pay_len + 4) * 2)
    refine ⟨hvl.1, hvl.2, ?_⟩
    unfold parquet_checked_parquet_encode_min_size_typed
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
    dsimp only
    have hvl2 := huv ((15 + 2 * parquet_checked_uvar_len_typed ((pay_len + 4) * 2) + (pay_len + 4)) * 2)
    omega
  · intro hbad; unfold parquet_checked_parquet_encode_min_size_typed
    rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad)]
  · intro hbad; unfold parquet_checked_parquet_encode_min_check_typed; dsimp only
    rcases hbad with h1 | h2 | h3 | h4 | h5
    · rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inl (Or.inl (Or.inl h1)))]
    · rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inl (Or.inl (Or.inr h2)))]
    · rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inl (Or.inr h3))]
    · rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inr h4)]
    · by_cases h1 : (decide (parquet_checked_parquet_encode_min_size_typed pay_len < 0) ||
          decide (dst_len < 0) || decide (wp < 0) || decide (wp > dst_len)) = true
      · rw [dite_eq_left h1]
      · rw [dite_eq_right h1, dite_eq_left h5]
  · intro hp0 hp1 hd0 hw0 hwd hcap
    have hsz87 : 87 ≤ parquet_checked_parquet_encode_min_size_typed pay_len := by
      unfold parquet_checked_parquet_encode_min_size_typed
      rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
      dsimp only
      have hvl1 := huv ((pay_len + 4) * 2)
      have hvl2 := huv ((15 + 2 * parquet_checked_uvar_len_typed ((pay_len + 4) * 2) + (pay_len + 4)) * 2)
      omega
    unfold parquet_checked_parquet_encode_min_check_typed; dsimp only
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
    rw [dite_eq_right (by omega)]

/-- On any `-12` encoder error (negative `pay_len`, invalid source span, or
    failed `parquet-encode-min-check`), `parquet-encode-min-into` leaves `dst` 100% untouched. -/
theorem parquet_encode_min_into_error_untouched_universal
    (src dst : List Int) (sp pay_len wp : Int)
    (herr : pay_len < 0 ∨
      parquet_checked_check_span_typed (aU8VecLenTyped src) sp pay_len = false ∨
      parquet_checked_parquet_encode_min_check_typed pay_len (aU8VecLenTyped dst) wp < 0) :
    parquet_checked_parquet_encode_min_into_typed src sp pay_len dst wp = dst := by
  unfold parquet_checked_parquet_encode_min_into_typed
  rcases herr with hneg | hsp | hchk
  · rw [dite_eq_left hneg]
  · by_cases hneg : pay_len < 0
    · rw [dite_eq_left hneg]
    · rw [dite_eq_right hneg, dite_eq_left (by rw [dite_eq_left (by rw [hsp]; rfl)])]
  · by_cases hneg : pay_len < 0
    · rw [dite_eq_left hneg]
    · rw [dite_eq_right hneg, dite_eq_left (by
        by_cases h1 : (!parquet_checked_check_span_typed (aU8VecLenTyped src) sp pay_len) = true
        · rw [dite_eq_left h1]
        · rw [dite_eq_right h1]; exact decide_eq_true hchk)]

/-- Universal encoder canary & framing theorem at arbitrary `sp` and arbitrary
    `wp`: length preservation, untouched prefix/suffix canaries (`j < wp` and `j >= wp + sz`),
    exact leading & trailing `PAR1` magic, and exact LE32 `footer_len`. -/
theorem parquet_encode_min_into_canary_and_header_universal
    (src dst : List Int) (sp pay_len wp : Int)
    (hp0 : 0 ≤ pay_len) (hp1 : pay_len ≤ 536870911)
    (hsp : parquet_checked_check_span_typed (aU8VecLenTyped src) sp pay_len = true)
    (hw0 : 0 ≤ wp) (hw1 : wp ≤ aU8VecLenTyped dst)
    (hcap : parquet_checked_parquet_encode_min_size_typed pay_len ≤ aU8VecLenTyped dst - wp) :
    let out := parquet_checked_parquet_encode_min_into_typed src sp pay_len dst wp
    let ph := 15 + 2 * parquet_checked_uvar_len_typed ((pay_len + 4) * 2)
    let csz := ph + (pay_len + 4)
    let fsize := 51 + 3 * parquet_checked_uvar_len_typed (csz * 2)
    let sz := parquet_checked_parquet_encode_min_size_typed pay_len
    aU8VecLenTyped out = aU8VecLenTyped dst ∧
    (∀ j, j < wp ∨ j ≥ wp + sz →
      parquet_checked_get_u8_typed out j = parquet_checked_get_u8_typed dst j) ∧
    parquet_checked_par1_magic_p_typed out wp = true ∧
    parquet_checked_par1_magic_p_typed out (wp + sz - 4) = true ∧
    parquet_checked_get_le32_typed out (wp + sz - 8) = fsize ∧
    parquet_checked_get_le32_typed out (wp + 4 + ph) = pay_len := by
  have hvl1 : 1 ≤ parquet_checked_uvar_len_typed ((pay_len + 4) * 2) ∧
      parquet_checked_uvar_len_typed ((pay_len + 4) * 2) ≤ 6 := by
    unfold parquet_checked_uvar_len_typed; repeat (split <;> try omega)
  have hsz_eq : parquet_checked_parquet_encode_min_size_typed pay_len =
      63 + ((15 + 2 * parquet_checked_uvar_len_typed ((pay_len + 4) * 2) + (pay_len + 4)) +
            3 * parquet_checked_uvar_len_typed ((15 + 2 * parquet_checked_uvar_len_typed ((pay_len + 4) * 2) + (pay_len + 4)) * 2)) := by
    unfold parquet_checked_parquet_encode_min_size_typed
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
  have hvl2 : 1 ≤ parquet_checked_uvar_len_typed ((15 + 2 * parquet_checked_uvar_len_typed ((pay_len + 4) * 2) + (pay_len + 4)) * 2) ∧
      parquet_checked_uvar_len_typed ((15 + 2 * parquet_checked_uvar_len_typed ((pay_len + 4) * 2) + (pay_len + 4)) * 2) ≤ 6 := by
    unfold parquet_checked_uvar_len_typed; repeat (split <;> try omega)
  have hchk : parquet_checked_parquet_encode_min_check_typed pay_len (aU8VecLenTyped dst) wp =
      parquet_checked_parquet_encode_min_size_typed pay_len :=
    (parquet_encode_min_size_and_check_universal pay_len (aU8VecLenTyped dst) wp).2.2.2
      hp0 hp1 (u8Len_nonneg dst) hw0 hw1 hcap
  have hout : parquet_checked_parquet_encode_min_into_typed src sp pay_len dst wp =
      let ph := 15 + 2 * parquet_checked_uvar_len_typed ((pay_len + 4) * 2)
      let csz := ph + (pay_len + 4)
      let fsize := 51 + 3 * parquet_checked_uvar_len_typed (csz * 2)
      let foff := wp + 4 + csz
      let tail := foff + fsize
      let d1 := parquet_checked_write_min_page_hdr_typed (parquet_checked_put_par1_typed dst wp) (wp + 4) (pay_len + 4)
      let d1b := parquet_checked_put_le32_typed d1 (wp + 4 + ph) pay_len
      let d2 := parquet_checked_copy_u8_loop_typed d1b (wp + 4 + (ph + 4)) src sp 0 pay_len pay_len (by omega)
      let d3 := parquet_checked_write_min_fmd_typed d2 foff csz
      parquet_checked_put_par1_typed (parquet_checked_put_le32_typed d3 tail fsize) (tail + 4) := by
    unfold parquet_checked_parquet_encode_min_into_typed
    rw [dite_eq_right (by omega)]
    rw [dite_eq_right (by
      rw [dite_eq_right (by rw [hsp]; decide)]
      rw [hchk, decide_eq_true_eq]; omega)]
  dsimp only
  rw [hout]
  dsimp only
  let ph := 15 + 2 * parquet_checked_uvar_len_typed ((pay_len + 4) * 2)
  let csz := ph + (pay_len + 4)
  let fsize := 51 + 3 * parquet_checked_uvar_len_typed (csz * 2)
  let foff := wp + 4 + csz
  let tail := foff + fsize
  let d0 := parquet_checked_put_par1_typed dst wp
  let d1 := parquet_checked_write_min_page_hdr_typed d0 (wp + 4) (pay_len + 4)
  let d1b := parquet_checked_put_le32_typed d1 (wp + 4 + ph) pay_len
  let d2 := parquet_checked_copy_u8_loop_typed d1b (wp + 4 + (ph + 4)) src sp 0 pay_len pay_len hp0
  let d3 := parquet_checked_write_min_fmd_typed d2 foff csz
  have hlen3 : aU8VecLenTyped d3 = aU8VecLenTyped dst := by
    simp only [d3, d2, d1b, d1, d0, put_le32_len, write_min_fmd_len, copy_u8_loop_len, write_min_page_hdr_len, put_par1_len]
  have htail_eq : tail = wp + parquet_checked_parquet_encode_min_size_typed pay_len - 8 := by
    change (wp + 4 + (15 + 2 * parquet_checked_uvar_len_typed ((pay_len + 4) * 2) + (pay_len + 4)) +
            (51 + 3 * parquet_checked_uvar_len_typed ((15 + 2 * parquet_checked_uvar_len_typed ((pay_len + 4) * 2) + (pay_len + 4)) * 2))) = _
    omega
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · exact (put_par1_len _ _).trans ((put_le32_len _ _ _).trans hlen3)
  · intro j hj
    change parquet_checked_get_u8_typed (parquet_checked_put_par1_typed (parquet_checked_put_le32_typed d3 tail fsize) (tail + 4)) j = _
    rw [put_par1_ne _ _ j (by omega), put_le32_ne _ _ _ j (by omega)]
    rw [write_min_fmd_ne _ _ _ j (by omega) (by omega) (by omega)]
    rw [copy_u8_loop_ne _ _ _ _ _ _ _ _ j (by omega)]
    rw [put_le32_ne _ _ _ j (by omega), write_min_page_hdr_ne _ _ _ j (by omega) (by omega) (by omega)]
    exact put_par1_ne dst wp j (by omega)
  · change parquet_checked_par1_magic_p_typed (parquet_checked_put_par1_typed (parquet_checked_put_le32_typed d3 tail fsize) (tail + 4)) wp = true
    have hkeep : ∀ k, wp ≤ k → k < wp + 4 →
        parquet_checked_get_u8_typed (parquet_checked_put_par1_typed (parquet_checked_put_le32_typed d3 tail fsize) (tail + 4)) k =
        parquet_checked_get_u8_typed d0 k := by
      intro k hk0 hk1
      rw [put_par1_ne _ _ k (by omega), put_le32_ne _ _ _ k (by omega)]
      rw [write_min_fmd_ne _ _ _ k (by omega) (by omega) (by omega)]
      rw [copy_u8_loop_ne _ _ _ _ _ _ _ _ k (by omega)]
      rw [put_le32_ne _ _ _ k (by omega)]
      exact write_min_page_hdr_ne _ _ _ k (by omega) (by omega) (by omega)
    have hpar0 := put_par1_magic dst wp hw0 (by omega)
    unfold parquet_checked_par1_magic_p_typed at hpar0 ⊢
    rw [hkeep wp (by omega) (by omega), hkeep (wp + 1) (by omega) (by omega),
        hkeep (wp + 2) (by omega) (by omega), hkeep (wp + 3) (by omega) (by omega)]
    exact hpar0
  · change parquet_checked_par1_magic_p_typed (parquet_checked_put_par1_typed (parquet_checked_put_le32_typed d3 tail fsize) (tail + 4))
      (wp + parquet_checked_parquet_encode_min_size_typed pay_len - 4) = true
    rw [show wp + parquet_checked_parquet_encode_min_size_typed pay_len - 4 = tail + 4 by omega]
    exact put_par1_magic _ (tail + 4) (by omega) (by rw [put_le32_len, hlen3]; omega)
  · change parquet_checked_get_le32_typed (parquet_checked_put_par1_typed (parquet_checked_put_le32_typed d3 tail fsize) (tail + 4))
      (wp + parquet_checked_parquet_encode_min_size_typed pay_len - 8) = fsize
    rw [htail_eq.symm]
    unfold parquet_checked_get_le32_typed
    rw [put_par1_ne _ _ tail (by omega), put_par1_ne _ _ (tail + 1) (by omega),
        put_par1_ne _ _ (tail + 2) (by omega), put_par1_ne _ _ (tail + 3) (by omega)]
    exact put_le32_roundtrip d3 tail fsize (by omega) (by rw [hlen3]; omega) (by omega) (by omega)

  · let pos := wp + 4 + ph
    have keep : ∀ j, pos ≤ j → j < pos + 4 →
        parquet_checked_get_u8_typed (parquet_checked_put_par1_typed
          (parquet_checked_put_le32_typed d3 tail fsize) (tail + 4)) j =
        parquet_checked_get_u8_typed d1b j := by
      intro j hj hk
      rw [put_par1_ne _ _ j (by omega), put_le32_ne _ _ _ j (by omega),
          write_min_fmd_ne _ _ _ j (by omega) (by omega) (by omega),
          copy_u8_loop_ne _ _ _ _ _ _ _ _ j (by omega)]
    unfold parquet_checked_get_le32_typed
    rw [keep pos (by omega) (by omega), keep (pos + 1) (by omega) (by omega),
        keep (pos + 2) (by omega) (by omega), keep (pos + 3) (by omega) (by omega)]
    exact put_le32_roundtrip d1 pos pay_len (by omega)
      (by rw [write_min_page_hdr_len, put_par1_len]; omega) hp0 (by omega)

/-- Universal exact byte-for-byte payload identity for `parquet-encode-min-into`
    at arbitrary `sp`, arbitrary `pay_len`, and arbitrary `wp`. -/
theorem parquet_encode_min_into_payload_identity_universal
    (src dst : List Int) (sp pay_len wp i : Int)
    (hp0 : 0 ≤ pay_len) (hp1 : pay_len ≤ 536870911)
    (hsp : parquet_checked_check_span_typed (aU8VecLenTyped src) sp pay_len = true)
    (hw0 : 0 ≤ wp) (hw1 : wp ≤ aU8VecLenTyped dst)
    (hcap : parquet_checked_parquet_encode_min_size_typed pay_len ≤ aU8VecLenTyped dst - wp)
    (hi0 : 0 ≤ i) (hi1 : i < pay_len) :
    let ph := 15 + 2 * parquet_checked_uvar_len_typed ((pay_len + 4) * 2)
    parquet_checked_get_u8_typed
      (parquet_checked_parquet_encode_min_into_typed src sp pay_len dst wp)
      (wp + 4 + (ph + 4) + i) =
    parquet_checked_get_u8_typed src (sp + i) := by
  have hvl1 : 1 ≤ parquet_checked_uvar_len_typed ((pay_len + 4) * 2) ∧
      parquet_checked_uvar_len_typed ((pay_len + 4) * 2) ≤ 6 := by
    unfold parquet_checked_uvar_len_typed; repeat (split <;> try omega)
  have hsz_eq : parquet_checked_parquet_encode_min_size_typed pay_len =
      63 + ((15 + 2 * parquet_checked_uvar_len_typed ((pay_len + 4) * 2) + (pay_len + 4)) +
            3 * parquet_checked_uvar_len_typed ((15 + 2 * parquet_checked_uvar_len_typed ((pay_len + 4) * 2) + (pay_len + 4)) * 2)) := by
    unfold parquet_checked_parquet_encode_min_size_typed
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
  have hvl2 : 1 ≤ parquet_checked_uvar_len_typed ((15 + 2 * parquet_checked_uvar_len_typed ((pay_len + 4) * 2) + (pay_len + 4)) * 2) ∧
      parquet_checked_uvar_len_typed ((15 + 2 * parquet_checked_uvar_len_typed ((pay_len + 4) * 2) + (pay_len + 4)) * 2) ≤ 6 := by
    unfold parquet_checked_uvar_len_typed; repeat (split <;> try omega)
  have hchk : parquet_checked_parquet_encode_min_check_typed pay_len (aU8VecLenTyped dst) wp =
      parquet_checked_parquet_encode_min_size_typed pay_len :=
    (parquet_encode_min_size_and_check_universal pay_len (aU8VecLenTyped dst) wp).2.2.2
      hp0 hp1 (u8Len_nonneg dst) hw0 hw1 hcap
  dsimp only
  unfold parquet_checked_parquet_encode_min_into_typed
  rw [dite_eq_right (by omega)]
  rw [dite_eq_right (by
    rw [dite_eq_right (by rw [hsp]; decide)]
    rw [hchk, decide_eq_true_eq]; omega)]
  dsimp only
  let ph := 15 + 2 * parquet_checked_uvar_len_typed ((pay_len + 4) * 2)
  let csz := ph + (pay_len + 4)
  let fsize := 51 + 3 * parquet_checked_uvar_len_typed (csz * 2)
  let foff := wp + 4 + csz
  let tail := foff + fsize
  rw [put_par1_ne _ _ (wp + 4 + (ph + 4) + i) (by omega),
      put_le32_ne _ _ _ (wp + 4 + (ph + 4) + i) (by omega),
      write_min_fmd_ne _ _ _ (wp + 4 + (ph + 4) + i) (by omega) (by omega) (by omega)]
  rw [copy_u8_loop_get _ (wp + 4 + (ph + 4)) src _ 0 pay_len pay_len (by omega) i
    hi0 hi1 (by omega) (by omega) (by rw [put_le32_len, write_min_page_hdr_len, put_par1_len]; omega)]

/-- Allocating wrapper `parquet-encode-min` exact specification (delegation on
    valid `87..268435456` size + valid span, empty buffer otherwise). -/
theorem parquet_encode_min_wrapper_universal (src : List Int) (sp pay_len : Int) :
    let sz := parquet_checked_parquet_encode_min_size_typed pay_len
    ((87 ≤ sz ∧ sz ≤ 268435456 ∧
      parquet_checked_check_span_typed (aU8VecLenTyped src) sp pay_len = true) →
      parquet_checked_parquet_encode_min_typed src sp pay_len =
        parquet_checked_parquet_encode_min_into_typed src sp pay_len (aU8VecMakeTyped sz 0) 0) ∧
    ((sz < 87 ∨ sz > 268435456 ∨
      parquet_checked_check_span_typed (aU8VecLenTyped src) sp pay_len = false) →
      parquet_checked_parquet_encode_min_typed src sp pay_len = aU8VecMakeTyped 0 0) := by
  dsimp only
  constructor
  · rintro ⟨h1, h2, h3⟩; unfold parquet_checked_parquet_encode_min_typed; dsimp only
    rw [dite_eq_left (by
      rw [dite_eq_left h1, dite_eq_left h2]; exact h3)]
  · intro hbad; unfold parquet_checked_parquet_encode_min_typed; dsimp only
    rw [dite_eq_right (by
      rcases hbad with h | h | h
      · rw [dite_eq_right (by omega)]; decide
      · by_cases h1 : parquet_checked_parquet_encode_min_size_typed pay_len ≥ 87
        · rw [dite_eq_left h1, dite_eq_right (by omega)]; decide
        · rw [dite_eq_right h1]; decide
      · by_cases h1 : parquet_checked_parquet_encode_min_size_typed pay_len ≥ 87
        · by_cases h2 : parquet_checked_parquet_encode_min_size_typed pay_len ≤ 268435456
          · rw [dite_eq_left h1, dite_eq_left h2, h]; decide
          · rw [dite_eq_left h1, dite_eq_right h2]; decide
        · rw [dite_eq_right h1]; decide)]


/-- Exercise every packed slot on different words and the first unchecked position. -/
theorem parquet_packed_leaves :
    (List.range 33).map (fun i => parquet_checked_leaf_type_at_typed 275730608604808 45954944846776 (Int.ofNat i)) =
      [0,1,2,3,4,5,6,7,0,1,2,3,4,5,6,7,0,7,6,5,4,3,2,1,0,7,6,5,4,3,2,1,-1] := by decide

theorem parquet_page_size (c u : Int) :
    parquet_checked_page_size_ok_p_typed 0 c u = true ↔ c = u := by
  simp [parquet_checked_page_size_ok_p_typed]

theorem parquet_signature (q e : Int) :
    (parquet_checked_footer_end_ok_p_typed q e 31 = true ↔ e-q = 28) ∧
    (parquet_checked_footer_end_ok_p_typed q e 15 = true ↔ q = e) := by
  simp only [parquet_checked_footer_end_ok_p_typed,
    show parquet_checked_bit_set_p_typed 31 16 = true by decide,
    show parquet_checked_bit_set_p_typed 15 16 = false by decide,
    Bool.false_eq_true, ↓reduceDIte, decide_eq_true_eq, iff_self, and_self]

/-- Charge the whole list against earlier groups, not just the current group. -/
theorem parquet_cumulative_columns (b m : List Int) (q e cap n : Int)
    (hq : parquet_checked_rd_list_pos_typed b q e ≥ 0) (hc : parquet_checked_rd_list_cnt_typed b q e = n)
    (ht : parquet_checked_list_et_ok_p_typed (Int.fmod (parquet_checked_get_u8_typed b q) 16) n 12 = true)
    (hn : n > 0) (hb : n ≤ cap - parquet_checked_get_i64_typed m 7) :
    parquet_checked_step_row_group_typed b q e 0 e e 0 cap e n 0 0 1 9 0 m =
      parquet_checked_parse_col_list_typed b (parquet_checked_rd_list_pos_typed b q e) e 0 e e 0 e 0 0 0 n
        (parquet_checked_put_i64_typed m 7 (parquet_checked_get_i64_typed m 7 + n)) (by omega) := by
  unfold parquet_checked_step_row_group_typed
  simp only [decide_true, Bool.not_true, Bool.false_eq_true, show parquet_checked_bit_set_p_typed 0 1 = false by decide,
    hc, ht, hn, show ¬ n > cap - parquet_checked_get_i64_typed m 7 by omega,
    show parquet_checked_columns_ok_p_typed n n = true by simp [parquet_checked_columns_ok_p_typed]; omega,
    show ¬ parquet_checked_rd_list_pos_typed b q e < 0 by omega, ↓reduceDIte]

theorem parquet_negative_total (b m : List Int) (q e : Int)
    (hq : parquet_checked_rd_uvar60_end_typed b q e ≥ 0) (hv : parquet_checked_rd_zz_val_typed b q e < 0) :
    parquet_checked_step_row_group_typed b q e 0 e e 0 e e 1 0 0 2 6 0 m = parquet_checked_meta_fail_typed m (-7) := by
  simp [parquet_checked_step_row_group_typed, parquet_checked_bit_set_p_typed, hv,
    show ¬ parquet_checked_rd_uvar60_end_typed b q e < 0 by omega,
    -parquet_checked_rd_uvar60_end_typed, -parquet_checked_rd_zz_val_typed]

theorem parquet_list_types :
    parquet_checked_step_col_meta_typed [22,0] 0 2 4 0 6 2 9 0 = -4 ∧
    parquet_checked_step_col_meta_typed [21,0] 0 2 4 0 6 3 9 0 = -4 ∧
    parquet_checked_list_et_ok_p_typed 5 1 12 = false := by
  constructor
  · rfl
  · constructor <;> rfl

theorem parquet_duplicate_extensions (b m : List Int) (q e : Int)
    (hs : parquet_checked_bit_set_p_typed (parquet_checked_get_i64_typed m 2) 16 = true) :
    parquet_checked_step_fmd_field_typed b q e 0 8 12 m = parquet_checked_meta_fail_typed m (-4) ∧
    parquet_checked_step_col_chunk_typed b q e 0 e e 0 e 0 8 12 256 m = parquet_checked_meta_fail_typed m (-7) ∧
    parquet_checked_step_page_hdr_field_typed b q e e e 6 12 16 0 0 m = parquet_checked_put_i64_typed m 0 (-10) := by
  refine ⟨?_, rfl, rfl⟩
  simp only [parquet_checked_step_fmd_field_typed, show (8 : Int) ≠ 1 by decide, show (8 : Int) ≠ 3 by decide,
    show parquet_checked_flag_set_p_typed 0 1 = false by decide, hs, decide_true, Bool.not_true,
    Bool.false_or, Bool.true_or, Bool.false_eq_true, ↓reduceDIte]

theorem parquet_first_page :
    parquet_checked_page_kind_ok_p_typed 1 3 = false ∧ parquet_checked_page_kind_ok_p_typed 2 3 = true := by decide

/-- At the final depth neither a list element nor a map value may open another container. -/
theorem parquet_container_depth :
    parquet_checked_skip_d1_typed [0] 0 1 0 9 0 1 0 1 (by decide) = -6 ∧
    parquet_checked_skip_d1_typed [0] 0 1 3 3 11 1 0 1 (by decide) = -6 := by
  constructor <;> rw [parquet_checked_skip_d1_typed, dite_eq_right (by decide),
    dite_eq_right (by decide), dite_eq_right (by decide)]
  · rw [dite_eq_left (by decide), parquet_checked_skip_d1_typed, dite_eq_left (by decide)]; rfl
  · rw [dite_eq_right (by decide), dite_eq_right (by decide), dite_eq_left (by decide),
      parquet_checked_skip_d1_typed, dite_eq_left (by decide)]; rfl

theorem parquet_container_types :
    parquet_checked_ctr_et_typed [25] 0 1 9 = 9 ∧ parquet_checked_ctr_et_typed [59] 0 1 11 = 3 ∧
    parquet_checked_ctr_vt_typed [59] 1 11 = 11 := by decide

theorem parquet_error_text :
    parquet_checked_parquet_err_msg_typed (-10) = "parquet: malformed PageHeader (v1/v2)".toUTF8.data.toList ∧
    parquet_checked_parquet_err_msg_typed (-11) = "parquet: decompression bomb or size sum overflow".toUTF8.data.toList := by decide

theorem parquet_page_codings :
    parquet_checked_data_encoding_ok_p_typed 2 4 0 = false ∧ parquet_checked_data_encoding_ok_p_typed 8 256 0 = false ∧
    parquet_checked_data_encoding_ok_p_typed 8 1 1 = false ∧ parquet_checked_data_encoding_ok_p_typed 8 256 1 = true ∧
    parquet_checked_data_encoding_ok_p_typed 10 1024 0 = true ∧ parquet_checked_data_encoding_ok_p_typed 0 0 0 = false := by decide

theorem parquet_group_bounds :
    parquet_checked_parse_row_group_typed [0] 0 1 0 9 4 0 1 1 1 0 0 0 7 1 [0,4,-1,5,0,0,0,0,0,0] (by decide) =
      [-7,-1,-1,-1,-1,-1,-1,-1,-1,-1] ∧
    parquet_checked_parse_row_group_typed [0] 0 1 0 9 4 0 1 1 1 0 0 0 7 1 [0,1,0,1,0,0,0,0,0,0] (by decide) =
      [-10,-1,-1,-1,-1,-1,-1,-1,-1,-1] := by
  constructor <;> rw [parquet_checked_parse_row_group_typed] <;> decide

theorem parquet_required_repetition (m : List Int) :
    parquet_checked_parse_schema_elem_into_typed [0] 0 1 false 0 3 6 0 0 1 m (by decide) =
      parquet_checked_put_i64_typed m 0 (-5) ∧
    parquet_checked_parse_schema_elem_into_typed [0] 0 1 false 5 17 (-1) (-1) 1 1 m (by decide) =
      parquet_checked_put_i64_typed m 0 (-5) := by
  constructor <;> rw [parquet_checked_parse_schema_elem_into_typed] <;> rfl

/-- STOP retains the earlier minimum and updates it for a shorter column. -/
theorem parquet_column_minimum :
    parquet_checked_get_i64_typed (parquet_checked_parse_col_meta_typed [0] 0 1 0 38 0 100 6 9 255 5 17 17 4 (-1) 0 (-1) (-1) 1
      [0,1,-1,5,1,0,0,2,17,17] (by decide)) 1 = 1 ∧
    parquet_checked_get_i64_typed (parquet_checked_parse_col_meta_typed [0] 0 1 0 38 0 100 6 9 255 1 17 17 4 (-1) 0 (-1) (-1) 1
      [0,5,-1,5,1,0,0,2,17,17] (by decide)) 1 = 1 := by
  constructor <;> rw [parquet_checked_parse_col_meta_typed] <;> decide

/-- The final high-word slot is live, not just readable. -/
theorem parquet_pack_last :
    parquet_checked_get_i64_typed (parquet_checked_parse_schema_list_into_typed [21,12,37,0,24,1,99,0]
      0 8 1 false 1 31 0 0 (-1) [0,0,0,0,0,0,0,0,0,0] (by decide)) 3 = 211106232532992 := by decide +kernel

/-- Leaf 48 sizes scratch for the remaining leaves. On reuse each new word starts clean.
    Read the selected bit through the column parser, not just the writer. -/
theorem parquet_path_words :
    let m := [0,2,-1,1,0,0,0,0,0,0]
    let flat := parquet_checked_mark_path_typed m 48 1 false
    let second := parquet_checked_mark_path_typed m 48 2 true
    let wide := parquet_checked_mark_path_typed m 48 49 false
    let third := parquet_checked_mark_path_typed wide 96 1 true
    let cleared := parquet_checked_mark_path_typed third 96 1 false
    let buf := [0,0,0,0,21,6,21,0,21,0,92,21,4,21,0,21,2,21,0,21,0,21,0,0,0,
                38,0,28,21,12,25,21,0,25,24,1,99,21,0,22,4,22,42,22,42,38,8,0,0]
    let scan := fun i v => parquet_checked_get_i64_typed
      (parquet_checked_parse_col_list_typed buf 25 49 0 80 25 16 21 0 0 i 1 v (by decide)) 0
    flat = m ++ [0] ∧ second = m ++ [1] ∧ third = m ++ [0,1] ∧ cleared = m ++ [0,0] ∧
    parquet_checked_fit_meta_typed second 10 = m ∧
    scan 48 flat = -10 ∧ scan 48 second = 49 ∧ scan 96 third = 49 ∧ scan 96 cleared = -10 := by decide +kernel

/-- An outer repeated group covers its last descendant, never the next sibling.
    A repeated annotation on the root alone does not relax flat V2 counts. -/
theorem parquet_preorder_paths :
    let m := [0,0,0,0,0,0,0,0,0,0]
    let leaf := [21,12,37,2,24,1,99,0]
    let group := [53,4,24,1,103,21,2,0]
    let root := [72,1,115,21,2,0]
    let sibling := [72,1,115,21,4,0] ++ group ++ leaf ++ leaf
    let nested := root ++ [53,4,24,1,111,21,4,0] ++ group ++ leaf ++ leaf
    parquet_checked_parse_schema_list_into_typed sibling 0 30 4 true 1 0 0 0 (-1) m (by decide) =
      [30,2,54,0,6,0,1,0,0,0] ∧
    parquet_checked_parse_schema_list_into_typed (root ++ group ++ leaf) 0 22 3 true 1 0 0 0 (-1) m (by decide) =
      [22,1,6,0,6,0,1,0,0,0] ∧
    parquet_checked_parse_schema_list_into_typed nested 0 38 5 true 1 0 0 0 (-1) m (by decide) =
      [38,2,54,0,6,0,3,0,0,0] ∧
    parquet_checked_parse_schema_list_into_typed (group ++ leaf) 0 16 2 true 1 0 0 0 (-1) m (by decide) =
      [16,1,6,0,6,0,0,0,0,0] := by decide +kernel

/-- A dictionary contributes no rows and preserves exactness for the next page. -/
theorem parquet_dictionary_rows :
    parquet_checked_get_i64_typed (parquet_checked_scan_pages_typed
      [21,4,21,0,21,0,76,21,2,21,0,0,0,21,6,21,0,21,0,92,21,4,21,0,21,2,21,0,21,0,21,0,0,0]
      0 34 34 3 34 0 2 1 0 0 true true 2 [0,0,0,0,0,0,0,0,0,0] (by decide)) 0 = 2 := by decide +kernel

/-- PLAIN does not authorize RLE_DICTIONARY on the next page. -/
theorem parquet_next_dictionary :
    parquet_checked_get_i64_typed (parquet_checked_scan_pages_typed
      [21,0,21,0,21,0,44,21,2,21,0,21,6,21,6,0,0,21,6,21,0,21,0,92,21,2,21,0,21,2,21,16,21,0,21,0,0,0]
      0 38 38 3 38 0 2 257 0 0 true false 2 [0,0,0,0,0,0,0,0,0,0] (by decide)) 0 = -10 := by decide +kernel

/-- A V1 page disables equality but cannot erase the V2 lower bound. -/
theorem parquet_mixed_rows :
    parquet_checked_scan_pages_typed
      [21,6,21,0,21,0,92,21,2,21,0,21,2,21,0,21,0,21,0,0,0,21,0,21,0,21,0,44,21,2,21,0,21,6,21,6,0,0]
      0 38 38 3 38 0 2 1 0 0 true false 2 [0,0,0,0,0,0,0,0,0,0] (by decide) =
      [0,1,0,0,38,1,0,3,0,0] := by decide +kernel

/-- All three interleavings retain four known rows but no exact total. -/
theorem parquet_cumulative_pages :
    let v1 := [21,0,21,0,21,0,44,21,2,21,0,21,6,21,6,0,0]
    let v2 := [21,6,21,0,21,0,92,21,4,21,0,21,4,21,0,21,0,21,0,0,0]
    let counts := fun pages => (parquet_checked_scan_pages_typed pages 0 59 59 3 59 0 5 1 0 0 true false 3
      [0,0,0,0,0,0,0,0,0,0] (by decide)).take 2
    counts (v2 ++ v1 ++ v2) = [0,4] ∧ counts (v1 ++ v2 ++ v2) = [0,4] ∧
    counts (v2 ++ v2 ++ v1) = [0,4] := by decide +kernel

/-- Flat optional fields still count nulls; repeated fields may span several values. -/
theorem parquet_flat_rows :
    let page := [21,6,21,0,21,0,92,21,4,21,0,21,2,21,0,21,0,21,0,0,0]
    let m := [0,0,0,0,0,0,0,0,0,0]
    parquet_checked_get_i64_typed (parquet_checked_scan_pages_typed page 0 21 21 1 21 0 2 1 0 0 true false 1 m (by decide)) 0 = -10 ∧
    parquet_checked_get_i64_typed (parquet_checked_scan_pages_typed page 0 21 21 1 21 0 2 1 0 0 true true 1 m (by decide)) 0 = 2 := by
  decide +kernel

/-- Two exact row counts cannot conflict, even if the last matches the group. -/
theorem parquet_cross_column :
    parquet_checked_get_i64_typed (parquet_checked_validate_chunk_pages_typed
      [0,0,0,0,21,6,21,0,21,0,92,21,4,21,0,21,4,21,0,21,0,21,0,0,0]
      0 4 (-1) 21 21 0 2 false [0,2,1,2,1,1,0,2,0,0]) 0 = -10 := by decide +kernel

/-- Keep an earlier exact total. For mixed chunks, accumulate the maximum lower bound
    in either column order and reject at the row-group STOP. -/
theorem parquet_prior_rows :
    let v1 := [21,0,21,0,21,0,44,21,2,21,0,21,6,21,6,0,0]
    let v2 := [21,6,21,0,21,0,92,21,4,21,0,21,4,21,0,21,0,21,0,0,0]
    let m := [0,1,-1,1,1,0,0,2,0,0]
    let plain := fun v => parquet_checked_validate_chunk_pages_typed v1 0 0 (-1) 17 17 0 1 false v
    let mixed := fun v => parquet_checked_validate_chunk_pages_typed (v2 ++ v1) 0 0 (-1) 38 38 0 3 false v
    let stop := fun v => parquet_checked_get_i64_typed
      (parquet_checked_parse_row_group_typed [0] 0 1 0 90 59 16 2 55 2 54 0 3 7 1 v (by decide)) 0
    stop (plain (mixed m)) = -10 ∧ stop (mixed (plain m)) = -10 ∧
    parquet_checked_get_i64_typed (parquet_checked_validate_chunk_pages_typed
      [0,0,0,0,21,0,21,0,21,0,44,21,4,21,0,21,6,21,6,0,0]
      0 4 (-1) 17 17 0 2 false [0,2,1,2,1,1,0,2,0,0]) 2 = 1 := by decide +kernel

/-- The advertised encoding set has ten distinct legal bits. -/
theorem parquet_encoding_bits :
    [0,2,3,4,5,6,7,8,9,10].map parquet_checked_encoding_bit_typed = [1,4,8,16,32,64,128,256,512,1024] := by decide

theorem parquet_empty_codes :
    parquet_checked_col_fields_ok_p_typed 0 0 17 4 (-1) (-1) 21 255 (-1) = false := by decide

theorem parquet_repetition_range :
    parquet_checked_step_schema_field_typed [6] 0 1 3 5 0 = -5 := by decide +kernel

/-- Defer a framed list, retaining both endpoints until the schema is known. -/
theorem parquet_early_groups :
    parquet_checked_step_fmd_rgs_typed [28,0] 0 2 0 20 4 0 1 1 1 (-1) 0 0 9 [0,1,5,3,0,0,0,0,0,0] =
      [2,1,13,4,0,0,0,0,1,2] ∧
    parquet_checked_step_fmd_any_typed [44,72,1,115,21,2,0,21,12,37,4,24,1,99,0]
      0 15 0 40 4 0 2 1 1 1 (-1) 0 0 0 2 9 [0,1,13,4,0,0,0,0,0,0] =
      [15,1,6,0,2,0,0,0,0,0] := by decide +kernel

/-- Known ColumnMetaData wrappers do not consume the extension depth budget. -/
theorem parquet_frame_depth :
    parquet_checked_frame_groups_typed [60,28,28,28,28,28,28,28,28,0,0,0,0,0,0,0,0,0,0,0] 0 20 1 1 1 0 20 (by decide) = 20 := by
  decide +kernel

/-- A deferred scan starts with empty byte budgets and preserves the charged total. -/
theorem parquet_resume_budget :
    let chunk := [0,25,28,38,0,28,21,12,25,21,0,25,24,1,99,21,2,22,2,22,48,22,34,38,8,0,0,22,48,22,2,0]
    let resume := fun flags cap => parquet_checked_resume_groups_typed chunk
      0 80 21 flags 1 cap 1 6 0 1 [60,1,6,0,2,1,0,0,1,32]
    resume 0 24 = [60,1,6,0,2,1,1,1,17,24] ∧
    parquet_checked_get_i64_typed (resume 4 24) 0 = -8 ∧ parquet_checked_get_i64_typed (resume 0 23) 0 = -11 ∧
    parquet_checked_get_i64_typed (parquet_checked_resume_groups_typed [0,25,28,38,0,120,1,97,0,22,0,22,2,0]
      0 80 21 1 1 24 1 6 0 1 [60,1,6,0,2,1,0,0,1,14]) 0 = -9 ∧
    parquet_checked_get_i64_typed (parquet_checked_resume_groups_typed [0,25,44,38,0,120,1,97,0,38,0,120,1,97,0,22,0,22,2,0]
      0 80 21 0 1 24 2 54 0 1 [60,2,54,0,3,1,0,0,1,20]) 0 = -6 := by decide +kernel

/-- Only a real dictionary before data yields the Polars sentinel. An opaque chunk
    cannot use a stale path word as if it were a computed sentinel. -/
theorem parquet_polars_offset :
    let m := [0,1,-1,1,1,0,0,1,0,0]
    let finish := fun n d x => parquet_checked_parse_col_meta_typed [0] 0 1 0 132 0 129 6 11 255 n 128 129 d x 1
      (-1) (-1) 1 m (by decide)
    finish 1 115 4 = [1,1,-1,1,243,0,0,1,128,129] ∧
    finish 1 4 (-1) = [1,1,-1,1,-1,0,0,1,128,129] ∧
    finish 0 0 4 = [1,0,-1,1,-1,0,0,1,128,129] ∧
    parquet_checked_get_i64_typed (parquet_checked_parse_col_chunk_typed [0] 0 1 0 200 4 0 1 6 9 65 0 0 0 0 256 1
      [0,1,-1,1,256,0,0,1,0,0] (by decide)) 0 = -7 := by decide +kernel

/-- For reordered columns, pass the leaf count and both packed type words of any accepted schema to the semantic
    scan of the deferred row groups. The second word holds the types from the seventeenth column on. -/
theorem parquet_deferred_high (b m r : List Int)
    (q e base flen foff flags mse mg mc mu nl l0 l1 rn : Int)
    (h : parquet_checked_step_fmd_schema_typed b q e mse 9 m = r)
    (h0 : 0 ≤ parquet_checked_get_i64_typed r 0) (h8 : 0 < parquet_checked_get_i64_typed r 8) :
    parquet_checked_step_fmd_any_typed b q e base flen foff flags mse mg mc mu nl l0 l1 rn 2 9 m =
      parquet_checked_resume_groups_typed b base flen foff flags mc mu (parquet_checked_get_i64_typed r 1)
        (parquet_checked_get_i64_typed r 2) (parquet_checked_get_i64_typed r 3) rn r := by
  unfold parquet_checked_step_fmd_any_typed
  simp only [↓reduceDIte, h, ge_iff_le, h0, gt_iff_lt, h8, decide_true]

/-- No exact total is known, but four V2 rows cannot fit a three-row group. -/
theorem parquet_mixed_bound :
    parquet_checked_parse_row_group_typed [0] 0 1 0 9 4 16 1 1 1 0 0 0 7 1 [0,5,-1,3,0,4,0,0,0,0] (by decide) =
      [-10,-1,-1,-1,-1,-1,-1,-1,-1,-1] := by
  rw [parquet_checked_parse_row_group_typed]; decide

end ParquetCheckedProof

#print axioms ParquetCheckedProof.parquet_path_words
#print axioms ParquetCheckedProof.parquet_preorder_paths
#print axioms ParquetCheckedProof.parquet_cumulative_pages
#print axioms ParquetCheckedProof.parquet_polars_offset
#print axioms ParquetCheckedProof.parquet_column_minimum
#print axioms ParquetCheckedProof.parquet_pack_last
#print axioms ParquetCheckedProof.parquet_dictionary_rows
#print axioms ParquetCheckedProof.parquet_next_dictionary
#print axioms ParquetCheckedProof.parquet_mixed_rows
#print axioms ParquetCheckedProof.parquet_flat_rows
#print axioms ParquetCheckedProof.parquet_cross_column
#print axioms ParquetCheckedProof.parquet_prior_rows
#print axioms ParquetCheckedProof.parquet_encoding_bits
#print axioms ParquetCheckedProof.parquet_empty_codes
#print axioms ParquetCheckedProof.parquet_repetition_range
#print axioms ParquetCheckedProof.parquet_early_groups
#print axioms ParquetCheckedProof.parquet_frame_depth
#print axioms ParquetCheckedProof.parquet_resume_budget
#print axioms ParquetCheckedProof.parquet_deferred_high
#print axioms ParquetCheckedProof.parquet_mixed_bound

#print axioms ParquetCheckedProof.parquet_packed_leaves
#print axioms ParquetCheckedProof.parquet_page_size
#print axioms ParquetCheckedProof.parquet_signature
#print axioms ParquetCheckedProof.parquet_cumulative_columns
#print axioms ParquetCheckedProof.parquet_negative_total
#print axioms ParquetCheckedProof.parquet_list_types
#print axioms ParquetCheckedProof.parquet_duplicate_extensions
#print axioms ParquetCheckedProof.parquet_first_page
#print axioms ParquetCheckedProof.parquet_container_depth
#print axioms ParquetCheckedProof.parquet_container_types
#print axioms ParquetCheckedProof.parquet_error_text
#print axioms ParquetCheckedProof.parquet_page_codings
#print axioms ParquetCheckedProof.parquet_group_bounds
#print axioms ParquetCheckedProof.parquet_required_repetition
#print axioms ParquetCheckedProof.parquet_flags_constants_and_bit_ops_universal
#print axioms ParquetCheckedProof.parquet_meta_new_rc_and_clear_short_universal
#print axioms ParquetCheckedProof.parquet_u8_le32_and_par1_magic_universal
#print axioms ParquetCheckedProof.parquet_validate_bad_args_and_max_fixnum_universal
#print axioms ParquetCheckedProof.parquet_validate_magic_and_footer_len_universal
#print axioms ParquetCheckedProof.parquet_valid_wrapper_and_err_msg_universal
#print axioms ParquetCheckedProof.parquet_thrift_varint_zigzag_and_wire_universal
#print axioms ParquetCheckedProof.parquet_thrift_field_and_container_headers_universal
#print axioms ParquetCheckedProof.parquet_thrift_skip_scalar_and_depth8_universal
#print axioms ParquetCheckedProof.parquet_codec_ok_and_col_meta_step_universal
#print axioms ParquetCheckedProof.parquet_metadata_layout
#print axioms ParquetCheckedProof.parquet_magic_bytes
#print axioms ParquetCheckedProof.parquet_bad_caps
#print axioms ParquetCheckedProof.parquet_short_magic
#print axioms ParquetCheckedProof.parquet_thrift_collections
#print axioms ParquetCheckedProof.parquet_compact_limits
#print axioms ParquetCheckedProof.parquet_schema_shape
#print axioms ParquetCheckedProof.parquet_physical_type
#print axioms ParquetCheckedProof.parquet_duplicate_fields
#print axioms ParquetCheckedProof.parquet_duplicate_schema
#print axioms ParquetCheckedProof.parquet_duplicate_chunk
#print axioms ParquetCheckedProof.parquet_required_fields
#print axioms ParquetCheckedProof.parquet_schema_topology
#print axioms ParquetCheckedProof.parquet_file_offset_and_columns
#print axioms ParquetCheckedProof.parquet_index_extent
#print axioms ParquetCheckedProof.parquet_dictionary_extent
#print axioms ParquetCheckedProof.parquet_empty_extent
#print axioms ParquetCheckedProof.parquet_budget_step
#print axioms ParquetCheckedProof.parquet_linear_scan_budget
#print axioms ParquetCheckedProof.parquet_page_charge
#print axioms ParquetCheckedProof.parquet_scan_exact_end
#print axioms ParquetCheckedProof.parquet_finish_budget
#print axioms ParquetCheckedProof.parquet_encrypted_mark
#print axioms ParquetCheckedProof.parquet_chunk_wire
#print axioms ParquetCheckedProof.parquet_page_kinds
#print axioms ParquetCheckedProof.parquet_page_shape
#print axioms ParquetCheckedProof.parquet_v2_counts
#print axioms ParquetCheckedProof.parquet_encoding_codes
#print axioms ParquetCheckedProof.parquet_page_dispatch
#print axioms ParquetCheckedProof.parquet_page_scalar_duplicate
#print axioms ParquetCheckedProof.parquet_copy_step
#print axioms ParquetCheckedProof.parquet_plain_layout
#print axioms ParquetCheckedProof.parquet_fail_slot
#print axioms ParquetCheckedProof.parquet_stop_errors
#print axioms ParquetCheckedProof.parquet_schema_cap_error
#print axioms ParquetCheckedProof.parquet_version_slot
#print axioms ParquetCheckedProof.parquet_schema_slot
#print axioms ParquetCheckedProof.parquet_row_group_cap
#print axioms ParquetCheckedProof.parquet_fmd_stop
#print axioms ParquetCheckedProof.parquet_page_bad_bounds
#print axioms ParquetCheckedProof.parquet_encoded_size
#print axioms ParquetCheckedProof.parquet_column_encryption_witness
#print axioms ParquetCheckedProof.parquet_page_witness
#print axioms ParquetCheckedProof.parquet_budget_witness
#print axioms ParquetCheckedProof.parquet_encoder_witness
#print axioms ParquetCheckedProof.parquet_encode_min_size_and_check_universal
#print axioms ParquetCheckedProof.parquet_encode_min_into_error_untouched_universal
#print axioms ParquetCheckedProof.parquet_encode_min_into_canary_and_header_universal
#print axioms ParquetCheckedProof.parquet_encode_min_into_payload_identity_universal
#print axioms ParquetCheckedProof.parquet_encode_min_wrapper_universal
