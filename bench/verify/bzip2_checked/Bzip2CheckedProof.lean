-- @alien-proof: extracted
/-
  Bzip2CheckedProof: Mechanically checked Lean 4.36.0 (Init-only, zero custom axioms,
  pure typed extraction) formal proofs for `lib/bzip2_checked.aln` (Bzip2 `BZh1..9`
  stream header, empty-stream EOS trailer, compressed first-block BWT `origPtr` /
  Huffman-table anti-CVE validator, exact MSB-first big-endian CRC-32, and canonical
  14-byte empty-stream encoder), extracted mechanically into `Bzip2CheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import AlienTypedPrelude
import Bzip2CheckedExtracted

namespace Bzip2CheckedProof
open AlienPrelude AlienTypedPrelude Bzip2CheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Private Vector, Arithmetic, Bitstream & CRC-32 Helpers -/

private theorem put_i64_len (mt : List Int) (i v : Int) :
    aI64VecLenTyped (bzip2_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold bzip2_checked_put_i64_typed; split; exact alien_i64Len_set mt i v; rfl

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 <= i) (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (bzip2_checked_put_i64_typed mt i v) i = v := by
  unfold bzip2_checked_put_i64_typed; simp only [show ((decide (i >= 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, reduceDIte]
  exact alien_i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 <= j) (hne : Ne j i) :
    aI64VecRefTyped (bzip2_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold bzip2_checked_put_i64_typed; split; rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
  exact alien_i64Ref_set_ne mt i j v (by omega) hj hne; rfl

private theorem get_i64_in_bounds (mt : List Int) (i : Int) (h0 : 0 <= i) (h1 : i < aI64VecLenTyped mt) :
    bzip2_checked_get_i64_typed mt i = aI64VecRefTyped mt i := by
  unfold bzip2_checked_get_i64_typed; simp only [show ((decide (i >= 0)) && (decide (i < aI64VecLenTyped mt))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, reduceDIte]

private theorem meta_rc_in_bounds (mt : List Int) (hm : 10 <= aI64VecLenTyped mt) :
    bzip2_checked_bzip2_meta_rc_typed mt = aI64VecRefTyped mt 0 := by
  unfold bzip2_checked_bzip2_meta_rc_typed; simp only [show Not (aI64VecLenTyped mt < 10) by omega, reduceDIte]
  exact get_i64_in_bounds mt 0 (by omega) (by omega)

private theorem meta_write_len (mt : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    aI64VecLenTyped (bzip2_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = aI64VecLenTyped mt := by
  unfold bzip2_checked_meta_write_typed; split; rfl; repeat rw [put_i64_len]

private theorem meta_fail_len (mt : List Int) (e : Int) :
    aI64VecLenTyped (bzip2_checked_meta_fail_typed mt e) = aI64VecLenTyped mt := by
  unfold bzip2_checked_meta_fail_typed; exact meta_write_len mt e _ _ _ _ _ _ _ _ _

private theorem meta_write_ref (mt : List Int) (hm : 10 <= aI64VecLenTyped mt)
    (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 i : Int) (hi0 : 0 <= i) (hi1 : i < 10) :
    aI64VecRefTyped (bzip2_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) i =
    if i = 0 then s0 else if i = 1 then s1 else if i = 2 then s2 else if i = 3 then s3
    else if i = 4 then s4 else if i = 5 then s5 else if i = 6 then s6 else if i = 7 then s7
    else if i = 8 then s8 else s9 := by
  unfold bzip2_checked_meta_write_typed; simp only [show Not (aI64VecLenTyped mt < 10) by omega, reduceDIte]
  have hcases : i = 9 \/ i = 8 \/ i = 7 \/ i = 6 \/ i = 5 \/ i = 4 \/ i = 3 \/ i = 2 \/ i = 1 \/ i = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  all_goals
    repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
    rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]; rfl

private theorem meta_write_rc (mt : List Int) (hm : 10 <= aI64VecLenTyped mt) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int) :
    bzip2_checked_bzip2_meta_rc_typed (bzip2_checked_meta_write_typed mt s0 s1 s2 s3 s4 s5 s6 s7 s8 s9) = s0 := by
  rw [meta_rc_in_bounds _ (by rw [meta_write_len]; omega)]
  exact meta_write_ref mt hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 0 (by omega) (by omega)

private theorem meta_fail_rc_typed (mt : List Int) (e : Int) (hm : 10 <= aI64VecLenTyped mt) :
    bzip2_checked_bzip2_meta_rc_typed (bzip2_checked_meta_fail_typed mt e) = e := by
  unfold bzip2_checked_meta_fail_typed; exact meta_write_rc mt hm e _ _ _ _ _ _ _ _ _

private theorem clear_short_meta_loop_len (mt : List Int) (i rem : Int) (hrem : rem >= 0) :
    aI64VecLenTyped (bzip2_checked_clear_short_meta_loop_typed mt i rem hrem) = aI64VecLenTyped mt := by
  fun_induction bzip2_checked_clear_short_meta_loop_typed mt i rem hrem; rfl; rfl; rename_i ih; rw [ih, put_i64_len]

private theorem clear_short_meta_loop_ref (mt : List Int) (i rem : Int) (hrem : rem >= 0) (j : Int)
    (hi0 : 0 <= i) (hj0 : i <= j) (hj1 : j < i + rem) (hjn : j < aI64VecLenTyped mt) :
    aI64VecRefTyped (bzip2_checked_clear_short_meta_loop_typed mt i rem hrem) j = -1 := by
  fun_induction bzip2_checked_clear_short_meta_loop_typed mt i rem hrem generalizing j; omega; omega
  rename_i mt1 i1 rem1 hrem1 _ _ ih; by_cases hjeq : j = i1; subst hjeq
  have hne_loop : forall (m : List Int) (i2 r2 : Int) (hr2 : r2 >= 0) (k : Int), 0 <= k -> k < i2 ->
      aI64VecRefTyped (bzip2_checked_clear_short_meta_loop_typed m i2 r2 hr2) k = aI64VecRefTyped m k := by
    intro m i2 r2 hr2
    fun_induction bzip2_checked_clear_short_meta_loop_typed m i2 r2 hr2; intro k _ _; rfl
    intro k _ _; rfl
    rename_i m3 i3 r3 hr3 _ _ ih3; intro k hk0 hklt
    rw [ih3 k hk0 (by omega), put_i64_ref_ne _ _ _ _ hk0 (by omega)]
  rw [hne_loop _ _ _ _ j (by omega) (by omega)]; exact put_i64_ref_same mt1 j (-1) (by omega) (by omega)
  exact ih j (by omega) (by omega) (by omega) (by rw [put_i64_len]; omega)

private theorem clear_short_meta_len (mt : List Int) :
    aI64VecLenTyped (bzip2_checked_clear_short_meta_typed mt) = aI64VecLenTyped mt := by
  unfold bzip2_checked_clear_short_meta_typed; dsimp only; split; rfl
  exact clear_short_meta_loop_len mt 0 (aI64VecLenTyped mt) (by omega)

private theorem clear_short_meta_ref (mt : List Int) (j : Int) (hj0 : 0 <= j) (hj1 : j < aI64VecLenTyped mt) :
    aI64VecRefTyped (bzip2_checked_clear_short_meta_typed mt) j = -1 := by
  unfold bzip2_checked_clear_short_meta_typed; dsimp only
  simp only [show Not (aI64VecLenTyped mt <= 0) by omega, reduceDIte]
  exact clear_short_meta_loop_ref mt 0 (aI64VecLenTyped mt) (by omega) j (by omega) hj0 (by omega) hj1

private theorem put_u8_len (xs : List Int) (i v : Int) :
    aU8VecLenTyped (bzip2_checked_put_u8_typed xs i v) = aU8VecLenTyped xs := by
  unfold bzip2_checked_put_u8_typed; split; exact alien_u8Len_set xs i v; rfl

private theorem get_u8_put_u8_same (xs : List Int) (i v : Int)
    (hi0 : 0 <= i) (hi1 : i < aU8VecLenTyped xs) (hv0 : 0 <= v) (hv1 : v <= 255) :
    bzip2_checked_get_u8_typed (bzip2_checked_put_u8_typed xs i v) i = v := by
  unfold bzip2_checked_get_u8_typed bzip2_checked_put_u8_typed
  have hcond : ((((decide (i >= 0)) && (decide (i < aU8VecLenTyped xs))) &&
                 (decide (v >= 0))) && (decide (v <= 255))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hcond, reduceDIte]; rw [alien_u8Len_set]
  have hcond2 : ((decide (i >= 0)) && (decide (i < aU8VecLenTyped xs))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hcond2, reduceDIte]; rw [show aU8VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aU8VecRefTyped aU8VecSetTyped aU8Wrap; have hlt : i.toNat < xs.length := by omega
  simp only [show Not (i < 0) by omega, reduceIte, List.getElem?_set_self hlt, Option.getD_some]; omega

private theorem get_u8_put_u8_ne (xs : List Int) (i j v : Int) (hne : Ne j i) :
    bzip2_checked_get_u8_typed (bzip2_checked_put_u8_typed xs i v) j = bzip2_checked_get_u8_typed xs j := by
  unfold bzip2_checked_put_u8_typed; split; rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
  unfold bzip2_checked_get_u8_typed; rw [alien_u8Len_set]; split; rename_i hj
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hj; unfold aU8VecRefTyped aU8VecSetTyped
  simp only [show Not (i < 0) by omega, show Not (j < 0) by omega, reduceIte,
             List.getElem?_set_ne (show Ne i.toNat j.toNat by omega)]
  rfl; rfl

private theorem check_bounds_iff (n pos end_v : Int) : bzip2_checked_check_bounds_typed n pos end_v = true <->
      0 <= n /\ 0 <= pos /\ pos <= end_v /\ end_v <= n := by
  unfold bzip2_checked_check_bounds_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega

private theorem check_span_iff (n pos k : Int) : bzip2_checked_check_span_typed n pos k = true <->
      0 <= n /\ 0 <= pos /\ pos <= n /\ 0 <= k /\ k <= n - pos := by
  unfold bzip2_checked_check_span_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega

private theorem fxWrap_of_nonneg (x : Int) (h0 : 0 <= x) (h1 : x < aFxHalf) : aFxWrap x = x := by
  unfold aFxWrap; have hlt : x < aFxModVal := by unfold aFxModVal aFxHalf at *; omega
  have hmod : x.emod aFxModVal = x := Int.emod_eq_of_lt h0 hlt
  simp only [hmod, show Not (x >= aFxHalf) by omega, reduceIte]

private theorem aFxAndInt_255_bounds (a : Int) : 0 <= aFxAndInt a 255 /\ aFxAndInt a 255 < 256 := by
  unfold aFxAndInt; have h255 : (Int.emod (255 : Int) aFxModVal).toNat = 255 := by decide
  have hlt : ((Int.emod a aFxModVal).toNat &&& (Int.emod 255 aFxModVal).toNat) < 256 := by
    rw [h255]; exact Nat.and_lt_two_pow _ (n := 8) (by decide)
  rw [Int.ofNat_eq_natCast, fxWrap_of_nonneg _ (by omega) (by unfold aFxHalf; omega)]; omega

/-- Reference 1-bit MSB-first Bzip2 CRC-32 step (`poly = 0x04C11DB7 = 79764919`). -/
private def crc32BitStepRef (c : Nat) : Nat :=
  let shifted := (c * 2) % 4294967296
  if c >= 2147483648 then shifted ^^^ 79764919 else shifted

/-- Reference 8-bit MSB-first Bzip2 CRC-32 byte basis for `x in 0..255`. -/
private def crc32ByteBasisRef (x : Nat) : Int :=
  let c0 := (x % 256) * 16777216
  let c1 := crc32BitStepRef c0
  let c2 := crc32BitStepRef c1
  let c3 := crc32BitStepRef c2
  let c4 := crc32BitStepRef c3
  let c5 := crc32BitStepRef c4
  let c6 := crc32BitStepRef c5
  let c7 := crc32BitStepRef c6
  Int.ofNat (crc32BitStepRef c7)

/-- Extracted branchless GF(2) basis expression as a function of `x`. -/
private def crc32BasisExtracted (x : Int) : Int :=
  let m0 := aFxAndInt (aFxSubInt 0 (aFxAndInt x 1)) 79764919
  let m1 := aFxAndInt (aFxSubInt 0 (aFxAndInt (aFxShrInt x 1) 1)) 159529838
  let m2 := aFxAndInt (aFxSubInt 0 (aFxAndInt (aFxShrInt x 2) 1)) 319059676
  let m3 := aFxAndInt (aFxSubInt 0 (aFxAndInt (aFxShrInt x 3) 1)) 638119352
  let m4 := aFxAndInt (aFxSubInt 0 (aFxAndInt (aFxShrInt x 4) 1)) 1276238704
  let m5 := aFxAndInt (aFxSubInt 0 (aFxAndInt (aFxShrInt x 5) 1)) 2552477408
  let m6 := aFxAndInt (aFxSubInt 0 (aFxAndInt (aFxShrInt x 6) 1)) 881225847
  let m7 := aFxAndInt (aFxSubInt 0 (aFxShrInt x 7)) 1762451694
  let t0 := aFxXorInt (aFxXorInt m0 m1) (aFxXorInt m2 m3)
  let t1 := aFxXorInt (aFxXorInt m4 m5) (aFxXorInt m6 m7)
  aFxXorInt t0 t1

private theorem crc32Basis_eq_ref_16 (hi lo : Fin 16) :
    crc32BasisExtracted (Int.ofNat (hi.val * 16 + lo.val)) = crc32ByteBasisRef (hi.val * 16 + lo.val) := by
  revert hi lo; decide

private theorem crc32Basis_eq_ref_nat (x : Nat) (hx : x < 256) :
    crc32BasisExtracted (Int.ofNat x) = crc32ByteBasisRef x := by
  have h := crc32Basis_eq_ref_16 (Fin.mk (x / 16) (by omega)) (Fin.mk (x % 16) (by omega))
  simpa [show x / 16 * 16 + x % 16 = x by omega] using h

private theorem sparseBuf_exists (n : Nat) (f : Nat -> Int) :
    exists xs : List Int, xs.length = n /\ forall k : Nat, k < n -> xs[k]? = some (f k) :=
  (.intro (List.ofFn (fun i : Fin n => f i.val)) (.intro (by simp) (fun k hk => by simp [hk])))

private noncomputable def sparseBuf (n : Nat) (f : Nat -> Int) : List Int :=
  Classical.choose (sparseBuf_exists n f)

private theorem dirtyMeta_exists : exists xs : List Int, xs.length = 10 := (.intro (List.replicate 10 99) (by simp))

private noncomputable def dirtyMeta : List Int :=
  Classical.choose dirtyMeta_exists

/-! ## Section 2: Universal Theorems (1..19) -/

/-- 1. `bzip2-flags-valid?` holds iff `0 <= flags <= 7`, and `flag-set?` decodes all
    flag values `0..7` across bits `1, 2, 4` and rejects unknown bit selectors. -/
theorem bzip2_flags_valid_iff_universal (flags bit : Int) :
    (bzip2_checked_bzip2_flags_valid_p_typed flags = true <-> 0 <= flags /\ flags <= 7) /\
    (Ne bit 1 -> Ne bit 2 -> Ne bit 4 -> bzip2_checked_flag_set_p_typed flags bit = false) /\ (forall f : Fin 8,
      bzip2_checked_flag_set_p_typed (Int.ofNat f.val) 1 = decide (f.val % 2 = 1) /\
      bzip2_checked_flag_set_p_typed (Int.ofNat f.val) 2 = decide ((f.val / 2) % 2 = 1) /\
      bzip2_checked_flag_set_p_typed (Int.ofNat f.val) 4 = decide ((f.val / 4) % 2 = 1)) := by
  refine (.intro ?_ (.intro ?_ ?_)); unfold bzip2_checked_bzip2_flags_valid_p_typed
  simp only [Bool.and_eq_true, decide_eq_true_eq]; intro h1 h2 h4
  unfold bzip2_checked_flag_set_p_typed; simp only [h1, h2, h4, reduceDIte]; intro f; revert f; decide

/-- 2. `bzip2-has-magic?` holds iff bounds are valid, length >= 14, and bytes `pos..pos+2`
    equal `"BZh"` (`66, 90, 104`). -/
theorem bzip2_has_magic_iff_universal (buf : List Int) (pos end_v : Int) :
    bzip2_checked_bzip2_has_magic_p_typed buf pos end_v = true <->
      0 <= pos /\ pos <= end_v /\ end_v <= aU8VecLenTyped buf /\ 14 <= end_v - pos /\
      bzip2_checked_get_u8_typed buf pos = 66 /\ bzip2_checked_get_u8_typed buf (pos + 1) = 90 /\
      bzip2_checked_get_u8_typed buf (pos + 2) = 104 := by
  have hn := alien_u8Len_nonneg buf; unfold bzip2_checked_bzip2_has_magic_p_typed; constructor; intro h
  split at h; cases h
  rename_i hok; simp only [Bool.or_eq_true, Bool.not_eq_true', Bool.not_eq_false, decide_eq_true_eq,
             not_or, Bool.not_eq_false'] at hok; have hb := (check_bounds_iff (aU8VecLenTyped buf) pos end_v).mp hok.1
  split at h; rename_i h66; split at h; rename_i h90; simp only [decide_eq_true_eq] at h; exact (by omega); cases h
  cases h
  intro (.intro hp0 (.intro hpe (.intro hen (.intro h14 (.intro h66 (.intro h90 h104))))))
  have hb : bzip2_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true :=
    (check_bounds_iff _ _ _).mpr (by omega)
  simp only [hb, Bool.not_true, Bool.false_or, show Not (end_v - pos < 14) by omega,
             decide_false, Bool.false_eq_true, h66, h90, h104, decide_true, reduceDIte]

/-- 3. `bzip2-crc32` returns `-1` on any invalid span, `0` on any valid empty span,
    and the exact XOR-finalized single-step CRC on any valid 1-byte span. -/
theorem bzip2_crc32_empty_and_bad_args_universal (buf : List Int) (pos clen : Int) :
    (Not (0 <= pos /\ pos <= aU8VecLenTyped buf /\ 0 <= clen /\ clen <= aU8VecLenTyped buf - pos) ->
      bzip2_checked_bzip2_crc32_typed buf pos clen = -1) /\ (0 <= pos -> pos <= aU8VecLenTyped buf ->
      bzip2_checked_bzip2_crc32_typed buf pos 0 = 0) /\ (0 <= pos -> pos + 1 <= aU8VecLenTyped buf ->
      bzip2_checked_bzip2_crc32_typed buf pos 1 = aFxXorInt (bzip2_checked_bzip2_crc32_step_typed 4294967295
                    (bzip2_checked_get_u8_typed buf pos)) 4294967295) := by
  have hn := alien_u8Len_nonneg buf; refine (.intro ?_ (.intro ?_ ?_)); intro hbad
  unfold bzip2_checked_bzip2_crc32_typed
  have hsp : bzip2_checked_check_span_typed (aU8VecLenTyped buf) pos clen = false := by
    cases h : bzip2_checked_check_span_typed (aU8VecLenTyped buf) pos clen
    rfl; exfalso; have := (check_span_iff _ _ _).mp h; exact hbad (by omega)
  simp only [hsp, Bool.not_false, reduceDIte]; intro hp0 hpn
  unfold bzip2_checked_bzip2_crc32_typed; have hsp : bzip2_checked_check_span_typed (aU8VecLenTyped buf) pos 0 = true :=
    (check_span_iff _ _ _).mpr (by omega)
  simp only [hsp, Bool.not_true, Bool.false_eq_true, reduceDIte]; unfold bzip2_checked_crc32_loop_typed
  simp only [show pos >= pos + 0 by omega, reduceDIte]; decide; intro hp0 hpn
  unfold bzip2_checked_bzip2_crc32_typed; have hsp : bzip2_checked_check_span_typed (aU8VecLenTyped buf) pos 1 = true :=
    (check_span_iff _ _ _).mpr (by omega)
  simp only [hsp, Bool.not_true, Bool.false_eq_true, reduceDIte]; unfold bzip2_checked_crc32_loop_typed
  simp only [show Not (pos >= pos + 1) by omega, show Not ((1 : Int) <= 0) by omega,
             show (1 - 1 : Int) = 0 by omega, reduceDIte]
  unfold bzip2_checked_crc32_loop_typed; simp only [show pos + 1 >= pos + 1 by omega, reduceDIte]

/-- 4. Universal bit-step exactness of `bzip2-crc32-step`: for ALL `c b : Int`, the
    branchless 8-bit GF(2) basis step matches the 8-iteration MSB-first polynomial
    `0x04C11DB7` bit-by-bit reference step. -/
theorem bzip2_crc32_step_exact_universal (c b : Int) : let c32 := aFxAndInt c 4294967295
    let x := aFxAndInt (aFxXorInt (aFxShrInt c32 24) b) 255; bzip2_checked_bzip2_crc32_step_typed c b =
      aFxXorInt (aFxMulInt (aFxAndInt c32 16777215) 256) (crc32ByteBasisRef x.toNat) := by
  dsimp only; have hxb := aFxAndInt_255_bounds (aFxXorInt (aFxShrInt (aFxAndInt c 4294967295) 24) b)
  have hx_eq : Int.ofNat (aFxAndInt (aFxXorInt (aFxShrInt (aFxAndInt c 4294967295) 24) b) 255).toNat =
      aFxAndInt (aFxXorInt (aFxShrInt (aFxAndInt c 4294967295) 24) b) 255 := by
    rw [Int.ofNat_eq_natCast]; omega
  have hfin := crc32Basis_eq_ref_nat
    (aFxAndInt (aFxXorInt (aFxShrInt (aFxAndInt c 4294967295) 24) b) 255).toNat (by omega); rw [hx_eq] at hfin
  unfold bzip2_checked_bzip2_crc32_step_typed; dsimp only
  change aFxXorInt (aFxMulInt (aFxAndInt (aFxAndInt c 4294967295) 16777215) 256)
    (crc32BasisExtracted (aFxAndInt (aFxXorInt (aFxShrInt (aFxAndInt c 4294967295) 24) b) 255)) = _; rw [hfin]

/-- 5. `bzip2-meta-new` allocates a 10-slot vector of `-1`s and `bzip2-meta-rc` returns
    `-1` on `< 10` slots or `mt[0]` on `>= 10` slots. -/
theorem bzip2_meta_new_and_rc_universal (mt : List Int) (j : Int) :
    aI64VecLenTyped bzip2_checked_bzip2_meta_new_typed = 10 /\
    bzip2_checked_bzip2_meta_rc_typed bzip2_checked_bzip2_meta_new_typed = -1 /\
    (0 <= j -> j < 10 -> aI64VecRefTyped bzip2_checked_bzip2_meta_new_typed j = -1) /\
    (aI64VecLenTyped mt < 10 -> bzip2_checked_bzip2_meta_rc_typed mt = -1) /\
    (10 <= aI64VecLenTyped mt -> bzip2_checked_bzip2_meta_rc_typed mt = aI64VecRefTyped mt 0) := by
  refine (.intro (by decide) (.intro (by decide) (.intro ?_ (.intro ?_ ?_)))); intro hj0 hj10
  have hcases : j = 9 \/ j = 8 \/ j = 7 \/ j = 6 \/ j = 5 \/ j = 4 \/ j = 3 \/ j = 2 \/ j = 1 \/ j = 0 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
  intro hlt
  unfold bzip2_checked_bzip2_meta_rc_typed; simp only [hlt, reduceDIte]; intro hge
  exact meta_rc_in_bounds mt hge

/-- 6. Universal inductive clearing of undersized `< 10`-slot `mt`: `bzip2-validate-into`
    preserves `len(mt)`, clears EVERY slot `0..len(mt)-1` to `-1`, and `bzip2-meta-rc = -1`. -/
theorem bzip2_clear_short_meta_universal (buf mt : List Int)
    (pos end_v flags max_level max_selectors max_groups max_buf_bytes : Int) (hshort : aI64VecLenTyped mt < 10) :
    let res := bzip2_checked_bzip2_validate_into_typed buf pos end_v flags
                 max_level max_selectors max_groups max_buf_bytes mt; res = bzip2_checked_clear_short_meta_typed mt /\
    aI64VecLenTyped res = aI64VecLenTyped mt /\ bzip2_checked_bzip2_meta_rc_typed res = -1 /\
    forall j : Int, 0 <= j -> j < aI64VecLenTyped mt -> aI64VecRefTyped res j = -1 := by
  have hres : bzip2_checked_bzip2_validate_into_typed buf pos end_v flags
      max_level max_selectors max_groups max_buf_bytes mt = bzip2_checked_clear_short_meta_typed mt := by
    unfold bzip2_checked_bzip2_validate_into_typed; simp only [hshort, reduceDIte]
  refine (.intro hres (.intro ?_ (.intro ?_ ?_))); rw [hres]; exact clear_short_meta_len mt; rw [hres]
  unfold bzip2_checked_bzip2_meta_rc_typed; rw [clear_short_meta_len]; simp only [hshort, reduceDIte]; intro j hj0 hj1
  rw [hres]; exact clear_short_meta_ref mt j hj0 hj1

/-- 7. Universal `meta-fail` hygiene: for any `mt` with `len(mt) >= 10` and any `rc`,
    `meta-fail mt rc` preserves length, writes `rc` to slot `0`, and clears slots `1..9` to `-1`. -/
theorem bzip2_meta_fail_universal (mt : List Int) (rc : Int) (hm : 10 <= aI64VecLenTyped mt) :
    let res := bzip2_checked_meta_fail_typed mt rc; aI64VecLenTyped res = aI64VecLenTyped mt /\
    bzip2_checked_bzip2_meta_rc_typed res = rc /\ aI64VecRefTyped res 0 = rc /\
    forall j : Int, 1 <= j -> j < 10 -> aI64VecRefTyped res j = -1 := by
  refine (.intro (meta_fail_len mt rc) (.intro (meta_fail_rc_typed mt rc hm) (.intro ?_ ?_)))
  rw [<- meta_rc_in_bounds _ (by rw [meta_fail_len]; exact hm)]; exact meta_fail_rc_typed mt rc hm; intro j hj1 hj10
  unfold bzip2_checked_meta_fail_typed
  rw [meta_write_ref mt hm rc (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) j (by omega) hj10]
  have hcases : j = 9 \/ j = 8 \/ j = 7 \/ j = 6 \/ j = 5 \/ j = 4 \/ j = 3 \/ j = 2 \/ j = 1 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> rfl

/-- 8. Universal bad-args `-1` rejection across EVERY argument check (`pos < 0`, `end < pos`,
    `end > len(buf)`, invalid `flags`, `max-level` out of `1..9`, `max-selectors` out of
    `1..18002`, `max-groups` out of `2..6`, `max-buf-bytes < 0`). -/
theorem bzip2_validate_bad_args_universal (buf mt : List Int)
    (pos end_v flags max_level max_selectors max_groups max_buf_bytes : Int) (hm : 10 <= aI64VecLenTyped mt)
    (hbad : pos < 0 \/ end_v < pos \/ end_v > aU8VecLenTyped buf \/ flags < 0 \/ flags > 7 \/
            max_level < 1 \/ max_level > 9 \/ max_selectors < 1 \/ max_selectors > 18002 \/
            max_groups < 2 \/ max_groups > 6 \/ max_buf_bytes < 0) :
    let res := bzip2_checked_bzip2_validate_into_typed buf pos end_v flags
                 max_level max_selectors max_groups max_buf_bytes mt; res = bzip2_checked_meta_fail_typed mt (-1) /\
    bzip2_checked_bzip2_meta_rc_typed res = -1 := by
  have hn := alien_u8Len_nonneg buf
  have hcond : (if _h : (!(bzip2_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v)) then true
                else if _h : (!(bzip2_checked_bzip2_flags_valid_p_typed flags)) then true
                else if _h : max_level < 1 then true
                else if _h : max_level > 9 then true
                else if _h : max_selectors < 1 then true
                else if _h : max_selectors > 18002 then true
                else if _h : max_groups < 2 then true
                else if _h : max_groups > 6 then true
                else decide (max_buf_bytes < 0)) = true := by
    repeat (first | rfl | (split; . rfl))
    all_goals
      rename_i h1 h2 h3 h4 h5 h6 h7 h8; simp only [Bool.not_eq_true'] at h1 h2
      have hb : bzip2_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true := by
        cases h : bzip2_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v
        exact absurd h h1; rfl
      have hf : bzip2_checked_bzip2_flags_valid_p_typed flags = true := by
        cases h : bzip2_checked_bzip2_flags_valid_p_typed flags
        exact absurd h h2; rfl
      have hb' := (check_bounds_iff _ _ _).mp hb; have hf' := (bzip2_flags_valid_iff_universal flags 0).1.mp hf
      simp only [decide_eq_true_eq]; omega
  have hres : bzip2_checked_bzip2_validate_into_typed buf pos end_v flags
      max_level max_selectors max_groups max_buf_bytes mt = bzip2_checked_meta_fail_typed mt (-1) := by
    unfold bzip2_checked_bzip2_validate_into_typed
    simp only [show Not (aI64VecLenTyped mt < 10) by omega, hcond, reduceDIte]
  exact (.intro hres (by rw [hres]; exact meta_fail_rc_typed mt (-1) hm))

/-- 9. Universal header rejections under valid args: bad/truncated `"BZh"` magic (`-2`),
    invalid level byte or `level > max-level` (`-3`), `avail > max-buf-bytes` (`-9`),
    and invalid 48-bit block/EOS magic (`-4`). -/
theorem bzip2_validate_bad_magic_and_level_universal (buf mt : List Int)
    (pos end_v flags max_level max_selectors max_groups max_buf_bytes : Int) (hm : 10 <= aI64VecLenTyped mt)
    (hp0 : 0 <= pos) (hpe : pos <= end_v) (hen : end_v <= aU8VecLenTyped buf) (hf0 : 0 <= flags) (hf7 : flags <= 7)
    (hl1 : 1 <= max_level) (hl9 : max_level <= 9) (hs1 : 1 <= max_selectors) (hs18 : max_selectors <= 18002)
    (hg2 : 2 <= max_groups) (hg6 : max_groups <= 6) (hb0 : 0 <= max_buf_bytes) :
    (bzip2_checked_bzip2_has_magic_p_typed buf pos end_v = false ->
      bzip2_checked_bzip2_validate_into_typed buf pos end_v flags max_level max_selectors max_groups max_buf_bytes mt =
        bzip2_checked_meta_fail_typed mt (-2)) /\ (bzip2_checked_bzip2_has_magic_p_typed buf pos end_v = true ->
      let lv := bzip2_checked_get_u8_typed buf (pos + 3); ((lv < 49 \/ lv > 57 \/ lv - 48 > max_level) ->
        bzip2_checked_bzip2_validate_into_typed buf pos end_v flags
          max_level max_selectors max_groups max_buf_bytes mt = bzip2_checked_meta_fail_typed mt (-3)) /\
      (49 <= lv -> lv <= 57 -> lv - 48 <= max_level -> end_v - pos > max_buf_bytes ->
        bzip2_checked_bzip2_validate_into_typed buf pos end_v flags
          max_level max_selectors max_groups max_buf_bytes mt = bzip2_checked_meta_fail_typed mt (-9)) /\
      (49 <= lv -> lv <= 57 -> lv - 48 <= max_level -> end_v - pos <= max_buf_bytes ->
        bzip2_checked_eos_magic_at_p_typed buf (pos + 4) = false ->
        bzip2_checked_block_magic_at_p_typed buf (pos + 4) = false ->
        bzip2_checked_bzip2_validate_into_typed buf pos end_v flags
          max_level max_selectors max_groups max_buf_bytes mt = bzip2_checked_meta_fail_typed mt (-4))) := by
  have hn := alien_u8Len_nonneg buf
  have hcb : bzip2_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true :=
    (check_bounds_iff _ _ _).mpr (by omega); have hfv : bzip2_checked_bzip2_flags_valid_p_typed flags = true :=
    (bzip2_flags_valid_iff_universal flags 0).1.mpr (by omega)
  have hargs : (if _h : (!(bzip2_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v)) then true
                else if _h : (!(bzip2_checked_bzip2_flags_valid_p_typed flags)) then true
                else if _h : max_level < 1 then true
                else if _h : max_level > 9 then true
                else if _h : max_selectors < 1 then true
                else if _h : max_selectors > 18002 then true
                else if _h : max_groups < 2 then true
                else if _h : max_groups > 6 then true
                else decide (max_buf_bytes < 0)) = false := by
    simp only [hcb, hfv, Bool.not_true, Bool.false_eq_true,
               show Not (max_level < 1) by omega, show Not (max_level > 9) by omega,
               show Not (max_selectors < 1) by omega, show Not (max_selectors > 18002) by omega,
               show Not (max_groups < 2) by omega, show Not (max_groups > 6) by omega,
               show Not (max_buf_bytes < 0) by omega, decide_false, reduceDIte]
  refine (.intro ?_ ?_); intro hnomag
  unfold bzip2_checked_bzip2_validate_into_typed
  simp only [show Not (aI64VecLenTyped mt < 10) by omega, hargs, Bool.false_eq_true,
             hnomag, Bool.not_false, reduceDIte]
  intro hmag
  refine (.intro ?_ (.intro ?_ ?_)); intro hbadlv
  unfold bzip2_checked_bzip2_validate_into_typed
  simp only [show Not (aI64VecLenTyped mt < 10) by omega, hargs, Bool.false_eq_true,
             hmag, Bool.not_true, reduceDIte]
  by_cases h1 : bzip2_checked_get_u8_typed buf (pos + 3) < 49 \/ bzip2_checked_get_u8_typed buf (pos + 3) > 57
  have hcond : ((decide (bzip2_checked_get_u8_typed buf (pos + 3) < 49)) ||
                (decide (bzip2_checked_get_u8_typed buf (pos + 3) > 57))) = true := by
    simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h1
  simp only [hcond, reduceDIte]; have hcond : ((decide (bzip2_checked_get_u8_typed buf (pos + 3) < 49)) ||
                (decide (bzip2_checked_get_u8_typed buf (pos + 3) > 57))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [hcond, Bool.false_eq_true, show bzip2_checked_get_u8_typed buf (pos + 3) - 48 > max_level by omega,
             reduceDIte]
  intro h49 h57 hle hgtbuf
  unfold bzip2_checked_bzip2_validate_into_typed
  simp only [show Not (aI64VecLenTyped mt < 10) by omega, hargs, Bool.false_eq_true,
             hmag, Bool.not_true, reduceDIte]
  simp only [show ((decide (bzip2_checked_get_u8_typed buf (pos + 3) < 49)) ||
                   (decide (bzip2_checked_get_u8_typed buf (pos + 3) > 57))) = false by
               simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
             show Not (bzip2_checked_get_u8_typed buf (pos + 3) - 48 > max_level) by omega,
             hgtbuf, Bool.false_eq_true, reduceDIte]
  intro h49 h57 hle hlebuf heos hblk
  unfold bzip2_checked_bzip2_validate_into_typed
  simp only [show Not (aI64VecLenTyped mt < 10) by omega, hargs, Bool.false_eq_true,
             hmag, Bool.not_true, reduceDIte]
  simp only [show ((decide (bzip2_checked_get_u8_typed buf (pos + 3) < 49)) ||
                   (decide (bzip2_checked_get_u8_typed buf (pos + 3) > 57))) = false by
               simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
             show Not (bzip2_checked_get_u8_typed buf (pos + 3) - 48 > max_level) by omega,
             show Not (end_v - pos > max_buf_bytes) by omega,
             heos, hblk, Bool.false_eq_true, reduceDIte]

/-- 10. Universal empty-stream EOS trailer error rejections: `FLAG-FORBID-EMPTY` (`-7`),
    non-zero combined CRC (`-5`), and trailing bytes without `FLAG-ALLOW-TRAILING` (`-11`). -/
theorem bzip2_empty_stream_errors_universal (buf mt : List Int) (pos end_v flags level : Int) :
    (bzip2_checked_flag_set_p_typed flags 4 = true ->
      bzip2_checked_validate_empty_stream_typed buf pos end_v flags level mt = bzip2_checked_meta_fail_typed mt (-7)) /\
    (bzip2_checked_flag_set_p_typed flags 4 = false -> Ne (bzip2_checked_get_be32_typed buf (pos + 10)) 0 ->
      bzip2_checked_validate_empty_stream_typed buf pos end_v flags level mt = bzip2_checked_meta_fail_typed mt (-5)) /\
    (bzip2_checked_flag_set_p_typed flags 4 = false -> bzip2_checked_get_be32_typed buf (pos + 10) = 0 ->
      pos + 14 < end_v -> bzip2_checked_flag_set_p_typed flags 1 = false ->
      bzip2_checked_validate_empty_stream_typed buf pos end_v flags level mt =
        bzip2_checked_meta_fail_typed mt (-11)) := by
  refine (.intro ?_ (.intro ?_ ?_)); intro hf4
  unfold bzip2_checked_validate_empty_stream_typed; simp only [hf4, reduceDIte]; intro hf4 hcrc
  unfold bzip2_checked_validate_empty_stream_typed
  simp only [hf4, Bool.false_eq_true, decide_eq_false hcrc, Bool.not_false, reduceDIte]; intro hf4 hcrc htr hf1
  unfold bzip2_checked_validate_empty_stream_typed
  simp only [hf4, hcrc, decide_true, Bool.not_true, Bool.false_eq_true, htr, hf1, Bool.not_false, reduceDIte]

/-- 11. Universal empty-stream acceptance + exact 10-slot metadata `[pos+14, 0, level, 0, 0, 0, 0, 0, 0, 14]`. -/
theorem bzip2_empty_stream_accept_universal (buf mt : List Int)
    (pos end_v flags max_level max_selectors max_groups max_buf_bytes : Int) (hm : 10 <= aI64VecLenTyped mt)
    (hp0 : 0 <= pos) (hpe : pos + 14 <= end_v) (hen : end_v <= aU8VecLenTyped buf) (hf0 : 0 <= flags) (hf7 : flags <= 7)
    (hl1 : 1 <= max_level) (hl9 : max_level <= 9) (hs1 : 1 <= max_selectors) (hs18 : max_selectors <= 18002)
    (hg2 : 2 <= max_groups) (hg6 : max_groups <= 6) (hb : end_v - pos <= max_buf_bytes)
    (h66 : bzip2_checked_get_u8_typed buf pos = 66) (h90 : bzip2_checked_get_u8_typed buf (pos + 1) = 90)
    (h104 : bzip2_checked_get_u8_typed buf (pos + 2) = 104) (hlv1 : 49 <= bzip2_checked_get_u8_typed buf (pos + 3))
    (hlv2 : bzip2_checked_get_u8_typed buf (pos + 3) <= 57)
    (hlvm : bzip2_checked_get_u8_typed buf (pos + 3) - 48 <= max_level)
    (heos : bzip2_checked_eos_magic_at_p_typed buf (pos + 4) = true)
    (hf4 : bzip2_checked_flag_set_p_typed flags 4 = false) (hcrc : bzip2_checked_get_be32_typed buf (pos + 10) = 0)
    (htr : pos + 14 = end_v \/ bzip2_checked_flag_set_p_typed flags 1 = true) :
    let lv := bzip2_checked_get_u8_typed buf (pos + 3) - 48
    let res := bzip2_checked_bzip2_validate_into_typed buf pos end_v flags
                 max_level max_selectors max_groups max_buf_bytes mt
    res = bzip2_checked_meta_write_typed mt (pos + 14) 0 lv 0 0 0 0 0 0 14 /\
    bzip2_checked_bzip2_meta_rc_typed res = pos + 14 /\ aI64VecRefTyped res 1 = 0 /\ aI64VecRefTyped res 2 = lv /\
    aI64VecRefTyped res 3 = 0 /\ aI64VecRefTyped res 9 = 14 := by
  have hn := alien_u8Len_nonneg buf
  have hcb : bzip2_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true :=
    (check_bounds_iff _ _ _).mpr (by omega); have hfv : bzip2_checked_bzip2_flags_valid_p_typed flags = true :=
    (bzip2_flags_valid_iff_universal flags 0).1.mpr (by omega)
  have hmag : bzip2_checked_bzip2_has_magic_p_typed buf pos end_v = true :=
    (bzip2_has_magic_iff_universal buf pos end_v).mpr (by omega)
  have htr_cond : (if _h : pos + 14 < end_v then !bzip2_checked_flag_set_p_typed flags 1 else false) = false := by
    rcases htr with heq | hf1
    simp only [show Not (pos + 14 < end_v) by omega, reduceDIte]; split; simp only [hf1, Bool.not_true]; rfl
  have hres : bzip2_checked_bzip2_validate_into_typed buf pos end_v flags
      max_level max_selectors max_groups max_buf_bytes mt =
      bzip2_checked_meta_write_typed mt (pos + 14) 0 (bzip2_checked_get_u8_typed buf (pos + 3) - 48)
        0 0 0 0 0 0 14 := by
    unfold bzip2_checked_bzip2_validate_into_typed
    simp only [show Not (aI64VecLenTyped mt < 10) by omega, hcb, hfv, hmag,
               Bool.not_true, Bool.false_eq_true,
               show Not (max_level < 1) by omega, show Not (max_level > 9) by omega,
               show Not (max_selectors < 1) by omega, show Not (max_selectors > 18002) by omega,
               show Not (max_groups < 2) by omega, show Not (max_groups > 6) by omega,
               show Not (max_buf_bytes < 0) by omega, decide_false, reduceDIte]
    simp only [show ((decide (bzip2_checked_get_u8_typed buf (pos + 3) < 49)) ||
                     (decide (bzip2_checked_get_u8_typed buf (pos + 3) > 57))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               show Not (bzip2_checked_get_u8_typed buf (pos + 3) - 48 > max_level) by omega,
               show Not (end_v - pos > max_buf_bytes) by omega,
               heos, Bool.false_eq_true, reduceDIte]
    unfold bzip2_checked_validate_empty_stream_typed
    simp only [hf4, hcrc, decide_true, Bool.not_true, Bool.false_eq_true, htr_cond, reduceDIte]
  refine (.intro hres (.intro ?_ (.intro ?_ (.intro ?_ (.intro ?_ ?_)))))
  rw [hres]; exact meta_write_rc mt hm _ _ _ _ _ _ _ _ _ _; all_goals
    rw [hres, meta_write_ref mt hm _ _ _ _ _ _ _ _ _ _ _ (by omega) (by omega)]; rfl

/-- 12. Universal compressed first-block header errors: truncated `< 18` B (`-4`),
    `blockRandomised == 1` under `FLAG-FORBID-RANDOMIZED` (`-6`), and BWT
    `origPtr >= 100000 * level` (`-6`). -/
theorem bzip2_block_header_trunc_rand_origptr_universal (buf mt : List Int)
    (pos end_v flags level max_selectors max_groups : Int) : (end_v - pos < 18 ->
      bzip2_checked_validate_block_stream_typed buf pos end_v flags level
        max_selectors max_groups mt = bzip2_checked_meta_fail_typed mt (-4)) /\ (18 <= end_v - pos ->
      bzip2_checked_read_bit_typed buf pos end_v 112 = 1 -> 0 <= bzip2_checked_read_bits_typed buf pos end_v 113 24 ->
      bzip2_checked_flag_set_p_typed flags 2 = true ->
      bzip2_checked_validate_block_stream_typed buf pos end_v flags level
        max_selectors max_groups mt = bzip2_checked_meta_fail_typed mt (-6)) /\ (18 <= end_v - pos ->
      0 <= bzip2_checked_read_bit_typed buf pos end_v 112 ->
      bzip2_checked_read_bits_typed buf pos end_v 113 24 >= level * 100000 ->
      0 <= bzip2_checked_read_bits_typed buf pos end_v 113 24 ->
      (Ne (bzip2_checked_read_bit_typed buf pos end_v 112) 1 \/ bzip2_checked_flag_set_p_typed flags 2 = false) ->
      bzip2_checked_validate_block_stream_typed buf pos end_v flags level
        max_selectors max_groups mt = bzip2_checked_meta_fail_typed mt (-6)) := by
  refine (.intro ?_ (.intro ?_ ?_)); intro h18
  unfold bzip2_checked_validate_block_stream_typed; simp only [h18, reduceDIte]; intro h18 hrand horig hf2
  unfold bzip2_checked_validate_block_stream_typed; simp only [show Not (end_v - pos < 18) by omega, reduceDIte]
  simp only [hrand, show ((decide ((1 : Int) < 0)) ||
                          (decide (bzip2_checked_read_bits_typed buf pos end_v 113 24 < 0))) = false by
               simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
             Bool.false_eq_true, hf2, reduceDIte]
  intro h18 hrand0 horigge horig0 hnorand
  unfold bzip2_checked_validate_block_stream_typed; simp only [show Not (end_v - pos < 18) by omega, reduceDIte]
  have hrand_cond : (if _h : bzip2_checked_read_bit_typed buf pos end_v 112 = 1
                     then bzip2_checked_flag_set_p_typed flags 2 else false) = false := by
    rcases hnorand with hne | hf2
    simp only [hne, reduceDIte]; split; exact hf2; rfl
  simp only [show ((decide (bzip2_checked_read_bit_typed buf pos end_v 112 < 0)) ||
                   (decide (bzip2_checked_read_bits_typed buf pos end_v 113 24 < 0))) = false by
               simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
             hrand_cond, Bool.false_eq_true, horigge, reduceDIte]

/-- 13. Universal symbol-map bitmap rejection (`-7`) on truncated bitmap or `nInUse == 0`. -/
theorem bzip2_block_bitmap_error_universal (buf mt : List Int)
    (pos end_v flags level max_selectors max_groups bp : Int) :
    (bzip2_checked_read_bits_typed buf pos end_v bp 16 < 0 -> bzip2_checked_parse_bitmap_typed buf pos end_v bp = -1) /\
    (bzip2_checked_read_bits_typed buf pos end_v bp 16 = 0 -> bzip2_checked_parse_bitmap_typed buf pos end_v bp = -1) /\
    (18 <= end_v - pos -> 0 <= bzip2_checked_read_bit_typed buf pos end_v 112 ->
      0 <= bzip2_checked_read_bits_typed buf pos end_v 113 24 ->
      bzip2_checked_read_bits_typed buf pos end_v 113 24 < level * 100000 ->
      (Ne (bzip2_checked_read_bit_typed buf pos end_v 112) 1 \/ bzip2_checked_flag_set_p_typed flags 2 = false) ->
      bzip2_checked_parse_bitmap_typed buf pos end_v 137 < 0 ->
      bzip2_checked_validate_block_stream_typed buf pos end_v flags level
        max_selectors max_groups mt = bzip2_checked_meta_fail_typed mt (-7)) := by
  refine (.intro ?_ (.intro ?_ ?_)); intro hneg
  unfold bzip2_checked_parse_bitmap_typed; simp only [hneg, reduceDIte]; intro hzero
  unfold bzip2_checked_parse_bitmap_typed; simp only [hzero, show Not ((0 : Int) < 0) by omega, reduceDIte]
  have hscan0 : forall (n : Nat),
      bzip2_checked_scan_bitmap_loop_typed buf pos end_v (bp + 16) 0 0 (n : Int) (by omega) = (bp + 16) * 512 := by
    intro n
    induction n with
    | zero =>
      unfold bzip2_checked_scan_bitmap_loop_typed; simp only [show ((0 : Nat) : Int) <= 0 by omega, reduceDIte]; omega
    | succ m ih =>
      unfold bzip2_checked_scan_bitmap_loop_typed; simp only [show Not (((m + 1 : Nat) : Int) <= 0) by omega,
                 show aFxAndInt 0 32768 = 0 by decide,
                 show aFxAndInt 0 32767 = 0 by decide,
                 show ((0 : Int) * 2) = 0 by omega,
                 show (((m + 1 : Nat) : Int) - 1) = (m : Int) by omega,
                 reduceDIte]
      exact ih
  have h16 : bzip2_checked_scan_bitmap_loop_typed buf pos end_v (bp + 16) 0 0 16
      (by omega) = (bp + 16) * 512 := hscan0 16; rw [h16]; have hand0 : aFxAndInt ((bp + 16) * 512) 511 = 0 := by
    unfold aFxAndInt aFxWrap aFxModVal aFxHalf
    have h511 : (Int.emod (511 : Int) 2305843009213693952).toNat = 511 := by decide
    rw [h511]; have hdvd : Dvd.dvd (512 : Int) (2305843009213693952 : Int) := (.intro 4503599627370496 (by decide))
    have hmod : (((bp + 16) * 512) % 2305843009213693952) % 512 = 0 := by
      rw [Int.emod_emod_of_dvd _ hdvd]; exact Int.mul_emod_left (bp + 16) 512
    have hnonneg : 0 <= ((bp + 16) * 512) % 2305843009213693952 := Int.emod_nonneg _ (by decide)
    have hdiv : ((((bp + 16) * 512) % 2305843009213693952).toNat) % 512 = 0 := by omega
    have hbit : (((Int.emod ((bp + 16) * 512) 2305843009213693952).toNat) &&& 511) = 0 := by
      rw [show (511 : Nat) = 2 ^ 9 - 1 by decide, Nat.and_two_pow_sub_one_eq_mod]; exact hdiv
    rw [hbit]; decide
  simp only [hand0, decide_true, Bool.or_true, reduceDIte]; intro h18 hrand0 horig0 horiglt hnorand hbm
  unfold bzip2_checked_validate_block_stream_typed; simp only [show Not (end_v - pos < 18) by omega, reduceDIte]
  have hrand_cond : (if _h : bzip2_checked_read_bit_typed buf pos end_v 112 = 1
                     then bzip2_checked_flag_set_p_typed flags 2 else false) = false := by
    rcases hnorand with hne | hf2
    simp only [hne, reduceDIte]; split; exact hf2; rfl
  simp only [show ((decide (bzip2_checked_read_bit_typed buf pos end_v 112 < 0)) ||
                   (decide (bzip2_checked_read_bits_typed buf pos end_v 113 24 < 0))) = false by
               simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
             hrand_cond, Bool.false_eq_true,
             show Not (bzip2_checked_read_bits_typed buf pos end_v 113 24 >= level * 100000) by omega,
             hbm, reduceDIte]

/-- 14. Universal Huffman group count, selector count, and selector unary-run rejections (`-7`/`-8`). -/
theorem bzip2_huffman_groups_and_selectors_errors_universal (buf mt : List Int)
    (pos end_v bp level crc rand orig n_in_use max_selectors max_groups ones rem : Int) : (n_in_use < 1 ->
      bzip2_checked_validate_huffman_hdr_typed buf pos end_v bp level crc rand orig
        n_in_use max_selectors max_groups mt = bzip2_checked_meta_fail_typed mt (-7)) /\ (1 <= n_in_use ->
      ((bzip2_checked_read_bits_typed buf pos end_v bp 3 < 2 \/ bzip2_checked_read_bits_typed buf pos end_v bp 3 > 6 \/
        bzip2_checked_read_bits_typed buf pos end_v bp 3 > max_groups) ->
        bzip2_checked_validate_huffman_hdr_typed buf pos end_v bp level crc rand orig
          n_in_use max_selectors max_groups mt = bzip2_checked_meta_fail_typed mt (-8)) /\
      (2 <= bzip2_checked_read_bits_typed buf pos end_v bp 3 -> bzip2_checked_read_bits_typed buf pos end_v bp 3 <= 6 ->
       bzip2_checked_read_bits_typed buf pos end_v bp 3 <= max_groups ->
       (bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15 < 1 \/
        bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15 > 18002 \/
        bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15 > max_selectors) ->
        bzip2_checked_validate_huffman_hdr_typed buf pos end_v bp level crc rand orig
          n_in_use max_selectors max_groups mt = bzip2_checked_meta_fail_typed mt (-8)) /\
      (forall (hng2 : 2 <= bzip2_checked_read_bits_typed buf pos end_v bp 3),
       bzip2_checked_read_bits_typed buf pos end_v bp 3 <= 6 ->
       bzip2_checked_read_bits_typed buf pos end_v bp 3 <= max_groups ->
       forall (hns1 : 1 <= bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15),
       bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15 <= 18002 ->
       bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15 <= max_selectors ->
       bzip2_checked_parse_selectors_loop_typed buf pos end_v (bp + 18)
         (bzip2_checked_read_bits_typed buf pos end_v bp 3)
         (bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15) (by omega) < 0 ->
        bzip2_checked_validate_huffman_hdr_typed buf pos end_v bp level crc rand orig
          n_in_use max_selectors max_groups mt = bzip2_checked_meta_fail_typed mt (-8))) /\
    (forall hrem : rem >= 0, rem > 0 -> (bzip2_checked_read_bit_typed buf pos end_v bp < 0 \/
       (Ne (bzip2_checked_read_bit_typed buf pos end_v bp) 0 /\ ones + 1 >= max_groups)) ->
      bzip2_checked_skip_unary_sel_typed buf pos end_v bp ones max_groups rem hrem = -1) := by
  refine (.intro ?_ (.intro ?_ ?_)); intro hnin
  unfold bzip2_checked_validate_huffman_hdr_typed; simp only [hnin, reduceDIte]; intro hnin
  refine (.intro ?_ (.intro ?_ ?_)); intro hbadng
  unfold bzip2_checked_validate_huffman_hdr_typed; dsimp only; simp only [show Not (n_in_use < 1) by omega,
             show (((decide (bzip2_checked_read_bits_typed buf pos end_v bp 3 < 2)) ||
                    (decide (bzip2_checked_read_bits_typed buf pos end_v bp 3 > 6))) ||
                   (decide (bzip2_checked_read_bits_typed buf pos end_v bp 3 > max_groups))) = true by
               simp only [Bool.or_eq_true, decide_eq_true_eq]; omega,
             reduceDIte]
  intro hng2 hng6 hngm hbadns
  unfold bzip2_checked_validate_huffman_hdr_typed; dsimp only; simp only [show Not (n_in_use < 1) by omega,
             show (((decide (bzip2_checked_read_bits_typed buf pos end_v bp 3 < 2)) ||
                    (decide (bzip2_checked_read_bits_typed buf pos end_v bp 3 > 6))) ||
                   (decide (bzip2_checked_read_bits_typed buf pos end_v bp 3 > max_groups))) = false by
               simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
             show (((decide (bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15 < 1)) ||
                    (decide (bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15 > 18002))) ||
                   (decide (bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15 > max_selectors))) = true by
               simp only [Bool.or_eq_true, decide_eq_true_eq]; omega,
             Bool.false_eq_true, reduceDIte]
  intro hng2 hng6 hngm hns1 hns18 hnsm hsel
  unfold bzip2_checked_validate_huffman_hdr_typed; dsimp only; simp only [show Not (n_in_use < 1) by omega,
             show (((decide (bzip2_checked_read_bits_typed buf pos end_v bp 3 < 2)) ||
                    (decide (bzip2_checked_read_bits_typed buf pos end_v bp 3 > 6))) ||
                   (decide (bzip2_checked_read_bits_typed buf pos end_v bp 3 > max_groups))) = false by
               simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
             show (((decide (bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15 < 1)) ||
                    (decide (bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15 > 18002))) ||
                   (decide (bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15 > max_selectors))) = false by
               simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
             Bool.false_eq_true, hsel, reduceDIte]
  intro hrem hpos hbad
  unfold bzip2_checked_skip_unary_sel_typed; simp only [show Not (rem <= 0) by omega, reduceDIte]
  refine match hbad with | (.inl hneg) => ?_ | (.inr (.intro hne0 hrun)) => ?_
  simp only [hneg, reduceDIte]; by_cases hneg : bzip2_checked_read_bit_typed buf pos end_v bp < 0
  simp only [hneg, reduceDIte]; simp only [hneg, hne0, hrun, reduceDIte]

/-- 15. Universal Huffman delta code-length bounds (`1..20`), EOS headroom rejection (`-9`),
    and exact 10-slot compressed-block metadata acceptance. -/
theorem bzip2_huffman_delta_and_headroom_universal (buf mt : List Int)
    (pos end_v bp level crc rand orig n_in_use max_selectors max_groups curr rem : Int) :
    (forall hrem : rem >= 0, (curr < 1 \/ curr > 20) ->
      bzip2_checked_parse_delta_sym_loop_typed buf pos end_v bp curr rem hrem = -1) /\ (forall (hnin : 1 <= n_in_use)
       (hng2 : 2 <= bzip2_checked_read_bits_typed buf pos end_v bp 3)
       (hng6 : bzip2_checked_read_bits_typed buf pos end_v bp 3 <= 6)
       (hngm : bzip2_checked_read_bits_typed buf pos end_v bp 3 <= max_groups)
       (hns1 : 1 <= bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15)
       (hns18 : bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15 <= 18002)
       (hnsm : bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15 <= max_selectors)
       (hbp1 : 0 <= bzip2_checked_parse_selectors_loop_typed buf pos end_v (bp + 18)
                     (bzip2_checked_read_bits_typed buf pos end_v bp 3)
                     (bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15) (by omega)),
      let ng := bzip2_checked_read_bits_typed buf pos end_v bp 3
      let ns := bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15
      let bp1 := bzip2_checked_parse_selectors_loop_typed buf pos end_v (bp + 18) ng ns (by omega)
      let bp2 := bzip2_checked_parse_delta_groups_loop_typed buf pos end_v bp1 ng (n_in_use + 2) (by omega)
      (bp2 < 0 -> bzip2_checked_validate_huffman_hdr_typed buf pos end_v bp level crc rand orig
          n_in_use max_selectors max_groups mt = bzip2_checked_meta_fail_typed mt (-8)) /\ (0 <= bp2 ->
        let hdr := aFxShrInt (aFxAddInt bp2 7) 3; ((end_v - pos < 10 \/ end_v - pos - 10 < hdr) ->
          bzip2_checked_validate_huffman_hdr_typed buf pos end_v bp level crc rand orig
            n_in_use max_selectors max_groups mt = bzip2_checked_meta_fail_typed mt (-9)) /\
        (10 <= end_v - pos -> hdr <= end_v - pos - 10 ->
          bzip2_checked_validate_huffman_hdr_typed buf pos end_v bp level crc rand orig
            n_in_use max_selectors max_groups mt =
            bzip2_checked_meta_write_typed mt end_v 1 level crc rand orig n_in_use ng ns hdr))) := by
  refine (.intro ?_ ?_); intro hrem hcurr
  unfold bzip2_checked_parse_delta_sym_loop_typed; by_cases hr0 : rem <= 0; simp only [hr0, reduceDIte]
  simp only [hr0, show ((decide (curr < 1)) || (decide (curr > 20))) = true by
                    simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hcurr,
             reduceDIte]
  intro hnin hng2 hng6 hngm hns1 hns18 hnsm hbp1
  have hng_f : (((decide (bzip2_checked_read_bits_typed buf pos end_v bp 3 < 2)) ||
                 (decide (bzip2_checked_read_bits_typed buf pos end_v bp 3 > 6))) ||
                (decide (bzip2_checked_read_bits_typed buf pos end_v bp 3 > max_groups))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hns_f : (((decide (bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15 < 1)) ||
                 (decide (bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15 > 18002))) ||
                (decide (bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15 > max_selectors))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  refine (.intro ?_ ?_); intro hbp2
  unfold bzip2_checked_validate_huffman_hdr_typed; simp only [show Not (n_in_use < 1) by omega, hng_f, hns_f,
             show Not (bzip2_checked_parse_selectors_loop_typed buf pos end_v (bp + 18)
                       (bzip2_checked_read_bits_typed buf pos end_v bp 3)
                       (bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15) _ < 0) by omega,
             hbp2, Bool.false_eq_true, reduceDIte]
  intro hbp2
  refine (.intro ?_ ?_); intro hshort
  unfold bzip2_checked_validate_huffman_hdr_typed; simp only [show Not (n_in_use < 1) by omega, hng_f, hns_f,
             show Not (bzip2_checked_parse_selectors_loop_typed buf pos end_v (bp + 18)
                       (bzip2_checked_read_bits_typed buf pos end_v bp 3)
                       (bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15) _ < 0) by omega,
             show Not (bzip2_checked_parse_delta_groups_loop_typed buf pos end_v
                       (bzip2_checked_parse_selectors_loop_typed buf pos end_v (bp + 18)
                         (bzip2_checked_read_bits_typed buf pos end_v bp 3)
                         (bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15) _)
                       (bzip2_checked_read_bits_typed buf pos end_v bp 3) (n_in_use + 2) _ < 0) by omega,
             show ((decide (end_v - pos < 10)) || (decide (end_v - pos - 10 < aFxShrInt (aFxAddInt
                       (bzip2_checked_parse_delta_groups_loop_typed buf pos end_v
                         (bzip2_checked_parse_selectors_loop_typed buf pos end_v (bp + 18)
                           (bzip2_checked_read_bits_typed buf pos end_v bp 3)
                           (bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15) _)
                         (bzip2_checked_read_bits_typed buf pos end_v bp 3) (n_in_use + 2) _) 7) 3))) = true by
               simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hshort,
             Bool.false_eq_true, reduceDIte]
  intro hav10 hhdr
  unfold bzip2_checked_validate_huffman_hdr_typed; simp only [show Not (n_in_use < 1) by omega, hng_f, hns_f,
             show Not (bzip2_checked_parse_selectors_loop_typed buf pos end_v (bp + 18)
                       (bzip2_checked_read_bits_typed buf pos end_v bp 3)
                       (bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15) _ < 0) by omega,
             show Not (bzip2_checked_parse_delta_groups_loop_typed buf pos end_v
                       (bzip2_checked_parse_selectors_loop_typed buf pos end_v (bp + 18)
                         (bzip2_checked_read_bits_typed buf pos end_v bp 3)
                         (bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15) _)
                       (bzip2_checked_read_bits_typed buf pos end_v bp 3) (n_in_use + 2) _ < 0) by omega,
             show ((decide (end_v - pos < 10)) || (decide (end_v - pos - 10 < aFxShrInt (aFxAddInt
                       (bzip2_checked_parse_delta_groups_loop_typed buf pos end_v
                         (bzip2_checked_parse_selectors_loop_typed buf pos end_v (bp + 18)
                           (bzip2_checked_read_bits_typed buf pos end_v bp 3)
                           (bzip2_checked_read_bits_typed buf pos end_v (bp + 3) 15) _)
                         (bzip2_checked_read_bits_typed buf pos end_v bp 3) (n_in_use + 2) _) 7) 3))) = false by
               simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
             Bool.false_eq_true, reduceDIte]

/-- 16. Universal exactness of `bzip2-encode-empty-size` (`14`) and `bzip2-encode-empty-check`
    (`-1` on bad level/bounds, `-12` on undersized `dst`, `14` on sufficient capacity). -/
theorem bzip2_encode_empty_size_and_check_universal (level dst_len wp : Int) :
    bzip2_checked_bzip2_encode_empty_size_typed = 14 /\
    (bzip2_checked_bzip2_encode_empty_check_typed level dst_len wp = -1 <->
      level < 1 \/ level > 9 \/ dst_len < 0 \/ wp < 0 \/ wp > dst_len) /\
    (bzip2_checked_bzip2_encode_empty_check_typed level dst_len wp = -12 <->
      1 <= level /\ level <= 9 /\ 0 <= dst_len /\ 0 <= wp /\ wp <= dst_len /\ dst_len - wp < 14) /\
    (bzip2_checked_bzip2_encode_empty_check_typed level dst_len wp = 14 <->
      1 <= level /\ level <= 9 /\ 0 <= dst_len /\ 0 <= wp /\ wp <= dst_len /\ 14 <= dst_len - wp) := by
  have hval : bzip2_checked_bzip2_encode_empty_check_typed level dst_len wp =
        if level < 1 \/ level > 9 \/ dst_len < 0 \/ wp < 0 \/ wp > dst_len then -1
        else if dst_len - wp < 14 then -12 else 14 := by
    unfold bzip2_checked_bzip2_encode_empty_check_typed
    by_cases h1 : level < 1 \/ level > 9 \/ dst_len < 0 \/ wp < 0 \/ wp > dst_len
    have hc : (((((decide (level < 1)) || (decide (level > 9))) || (decide (dst_len < 0))) ||
                 (decide (wp < 0))) || (decide (wp > dst_len))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hc, h1, reduceDIte, reduceIte]
    have hc : (((((decide (level < 1)) || (decide (level > 9))) || (decide (dst_len < 0))) ||
                 (decide (wp < 0))) || (decide (wp > dst_len))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, h1, Bool.false_eq_true, reduceDIte, reduceIte]; by_cases h12 : dst_len - wp < 14
    simp only [h12, reduceDIte, reduceIte]; simp only [h12, reduceDIte, reduceIte]
  refine (.intro rfl (.intro ?_ (.intro ?_ ?_)))
  rw [hval]; split <;> (try split) <;> (constructor <;> intro h <;> omega)
  rw [hval]; split <;> (try split)
  constructor; . intro h; omega
  intro (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ _))))); omega
  constructor; . intro _; exact (by omega)
  intro _; rfl
  constructor; . intro h; omega
  intro (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ _))))); omega
  rw [hval]; split <;> (try split)
  constructor; . intro h; omega
  intro (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ _))))); omega
  constructor; . intro h; omega
  intro (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ _))))); omega
  constructor; . intro _; exact (by omega)
  intro _; rfl

/-- 17. Universal error-leaves-`dst`-untouched guarantee for `bzip2-encode-empty-into` on `-1` and `-12`. -/
theorem bzip2_encode_empty_into_error_untouched_universal (level wp : Int) (dst : List Int)
    (hbad : level < 1 \/ level > 9 \/ wp < 0 \/ wp > aU8VecLenTyped dst \/ aU8VecLenTyped dst - wp < 14) :
    bzip2_checked_bzip2_encode_empty_check_typed level (aU8VecLenTyped dst) wp < 0 /\
    bzip2_checked_bzip2_encode_empty_into_typed level dst wp = dst := by
  have hn := alien_u8Len_nonneg dst
  have hchk : bzip2_checked_bzip2_encode_empty_check_typed level (aU8VecLenTyped dst) wp < 0 := by
    by_cases h1 : level < 1 \/ level > 9 \/ aU8VecLenTyped dst < 0 \/ wp < 0 \/ wp > aU8VecLenTyped dst
    have h := (bzip2_encode_empty_size_and_check_universal level (aU8VecLenTyped dst) wp).2.1.mpr h1; omega
    have h := (bzip2_encode_empty_size_and_check_universal level (aU8VecLenTyped dst) wp).2.2.1.mpr (by omega); omega
  refine (.intro hchk ?_); unfold bzip2_checked_bzip2_encode_empty_into_typed; simp only [hchk, reduceDIte]

/-- 18. Universal write-then-validate round-trip for `bzip2-encode-empty-into` across ALL
    `level in 1..9`, ANY `dst`, ANY `wp` with `0 <= wp` and `wp + 14 <= len(dst)`, and ANY
    permissive flags/caps: preserves length, leaves bytes outside `[wp, wp+14)` untouched,
    and validates with exact 10-slot metadata `[wp+14, 0, level, 0, 0, 0, 0, 0, 0, 14]`. -/
theorem bzip2_encode_empty_into_roundtrip_universal (level wp flags max_level max_selectors
    max_groups max_buf_bytes : Int) (dst mt : List Int) (hl1 : 1 <= level) (hl9 : level <= 9)
    (hwp0 : 0 <= wp) (hwp14 : wp + 14 <= aU8VecLenTyped dst) (hm : 10 <= aI64VecLenTyped mt)
    (hf0 : 0 <= flags) (hf7 : flags <= 7) (hf4 : bzip2_checked_flag_set_p_typed flags 4 = false)
    (hml : level <= max_level) (hml9 : max_level <= 9) (hs1 : 1 <= max_selectors) (hs18 : max_selectors <= 18002)
    (hg2 : 2 <= max_groups) (hg6 : max_groups <= 6) (hb14 : 14 <= max_buf_bytes) :
    let out := bzip2_checked_bzip2_encode_empty_into_typed level dst wp
    let res := bzip2_checked_bzip2_validate_into_typed out wp (wp + 14) flags
                 max_level max_selectors max_groups max_buf_bytes mt; aU8VecLenTyped out = aU8VecLenTyped dst /\
    res = bzip2_checked_meta_write_typed mt (wp + 14) 0 level 0 0 0 0 0 0 14 /\
    bzip2_checked_bzip2_meta_rc_typed res = wp + 14 /\ bzip2_checked_bzip2_valid_p_typed out wp (wp + 14) flags
      max_level max_selectors max_groups max_buf_bytes = true /\ (forall j : Int, (j < wp \/ wp + 14 <= j) ->
      bzip2_checked_get_u8_typed out j = bzip2_checked_get_u8_typed dst j) := by
  have hn := alien_u8Len_nonneg dst
  have hchk : bzip2_checked_bzip2_encode_empty_check_typed level (aU8VecLenTyped dst) wp = 14 :=
    (bzip2_encode_empty_size_and_check_universal level (aU8VecLenTyped dst) wp).2.2.2.mpr (by omega)
  have hout_eq : bzip2_checked_bzip2_encode_empty_into_typed level dst wp =
      bzip2_checked_put_u8_typed (bzip2_checked_put_u8_typed (bzip2_checked_put_u8_typed
        (bzip2_checked_put_u8_typed (bzip2_checked_put_u8_typed (bzip2_checked_put_u8_typed
          (bzip2_checked_put_u8_typed (bzip2_checked_put_u8_typed (bzip2_checked_put_u8_typed
            (bzip2_checked_put_u8_typed (bzip2_checked_put_u8_typed (bzip2_checked_put_u8_typed
              (bzip2_checked_put_u8_typed (bzip2_checked_put_u8_typed dst wp 66)
                (wp + 1) 90) (wp + 2) 104) (wp + 3) (48 + level))
              (wp + 4) 23) (wp + 5) 114) (wp + 6) 69) (wp + 7) 56) (wp + 8) 80) (wp + 9) 144)
          (wp + 10) 0) (wp + 11) 0) (wp + 12) 0) (wp + 13) 0 := by
    unfold bzip2_checked_bzip2_encode_empty_into_typed; simp only [hchk, show Not ((14 : Int) < 0) by omega, reduceDIte]
  have hout_len : aU8VecLenTyped (bzip2_checked_bzip2_encode_empty_into_typed level dst wp) = aU8VecLenTyped dst := by
    rw [hout_eq]; repeat rw [put_u8_len]
  have hb0 : bzip2_checked_get_u8_typed (bzip2_checked_bzip2_encode_empty_into_typed level dst wp) wp = 66 := by
    rw [hout_eq]; repeat (rw [get_u8_put_u8_ne _ _ _ _ (by omega)])
    exact get_u8_put_u8_same _ _ _ (by omega) (by omega) (by omega) (by omega)
  have hb1 : bzip2_checked_get_u8_typed (bzip2_checked_bzip2_encode_empty_into_typed level dst wp) (wp + 1) = 90 := by
    rw [hout_eq]; repeat (rw [get_u8_put_u8_ne _ _ _ _ (by omega)])
    exact get_u8_put_u8_same _ _ _ (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega)
  have hb2 : bzip2_checked_get_u8_typed (bzip2_checked_bzip2_encode_empty_into_typed level dst wp) (wp + 2) = 104 := by
    rw [hout_eq]; repeat (rw [get_u8_put_u8_ne _ _ _ _ (by omega)])
    exact get_u8_put_u8_same _ _ _ (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega)
  have hb3 : bzip2_checked_get_u8_typed (bzip2_checked_bzip2_encode_empty_into_typed level dst wp) (wp + 3) = 48 +
      level := by
    rw [hout_eq]; repeat (rw [get_u8_put_u8_ne _ _ _ _ (by omega)])
    exact get_u8_put_u8_same _ _ _ (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega)
  have hb4 : bzip2_checked_get_u8_typed (bzip2_checked_bzip2_encode_empty_into_typed level dst wp) (wp + 4) = 23 := by
    rw [hout_eq]; repeat (rw [get_u8_put_u8_ne _ _ _ _ (by omega)])
    exact get_u8_put_u8_same _ _ _ (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega)
  have hb5 : bzip2_checked_get_u8_typed (bzip2_checked_bzip2_encode_empty_into_typed level dst wp) (wp + 5) = 114 := by
    rw [hout_eq]; repeat (rw [get_u8_put_u8_ne _ _ _ _ (by omega)])
    exact get_u8_put_u8_same _ _ _ (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega)
  have hb6 : bzip2_checked_get_u8_typed (bzip2_checked_bzip2_encode_empty_into_typed level dst wp) (wp + 6) = 69 := by
    rw [hout_eq]; repeat (rw [get_u8_put_u8_ne _ _ _ _ (by omega)])
    exact get_u8_put_u8_same _ _ _ (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega)
  have hb7 : bzip2_checked_get_u8_typed (bzip2_checked_bzip2_encode_empty_into_typed level dst wp) (wp + 7) = 56 := by
    rw [hout_eq]; repeat (rw [get_u8_put_u8_ne _ _ _ _ (by omega)])
    exact get_u8_put_u8_same _ _ _ (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega)
  have hb8 : bzip2_checked_get_u8_typed (bzip2_checked_bzip2_encode_empty_into_typed level dst wp) (wp + 8) = 80 := by
    rw [hout_eq]; repeat (rw [get_u8_put_u8_ne _ _ _ _ (by omega)])
    exact get_u8_put_u8_same _ _ _ (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega)
  have hb9 : bzip2_checked_get_u8_typed (bzip2_checked_bzip2_encode_empty_into_typed level dst wp) (wp + 9) = 144 := by
    rw [hout_eq]; repeat (rw [get_u8_put_u8_ne _ _ _ _ (by omega)])
    exact get_u8_put_u8_same _ _ _ (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega)
  have hb10 : bzip2_checked_get_u8_typed (bzip2_checked_bzip2_encode_empty_into_typed level dst wp) (wp + 10) = 0 := by
    rw [hout_eq]; repeat (rw [get_u8_put_u8_ne _ _ _ _ (by omega)])
    exact get_u8_put_u8_same _ _ _ (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega)
  have hb11 : bzip2_checked_get_u8_typed (bzip2_checked_bzip2_encode_empty_into_typed level dst wp) (wp + 11) = 0 := by
    rw [hout_eq]; repeat (rw [get_u8_put_u8_ne _ _ _ _ (by omega)])
    exact get_u8_put_u8_same _ _ _ (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega)
  have hb12 : bzip2_checked_get_u8_typed (bzip2_checked_bzip2_encode_empty_into_typed level dst wp) (wp + 12) = 0 := by
    rw [hout_eq]; repeat (rw [get_u8_put_u8_ne _ _ _ _ (by omega)])
    exact get_u8_put_u8_same _ _ _ (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega)
  have hb13 : bzip2_checked_get_u8_typed (bzip2_checked_bzip2_encode_empty_into_typed level dst wp) (wp + 13) = 0 := by
    rw [hout_eq]; exact get_u8_put_u8_same _ _ _ (by omega) (by simp only [put_u8_len]; omega) (by omega) (by omega)
  have heos : bzip2_checked_eos_magic_at_p_typed
      (bzip2_checked_bzip2_encode_empty_into_typed level dst wp) (wp + 4) = true := by
    unfold bzip2_checked_eos_magic_at_p_typed; have h41 : wp + 4 + 1 = wp + 5 := by omega
    have h42 : wp + 4 + 2 = wp + 6 := by omega
    have h43 : wp + 4 + 3 = wp + 7 := by omega
    have h44 : wp + 4 + 4 = wp + 8 := by omega
    have h45 : wp + 4 + 5 = wp + 9 := by omega
    rw [h41, h42, h43, h44, h45, hb4, hb5, hb6, hb7, hb8, hb9]; decide
  have hcrc : bzip2_checked_get_be32_typed
      (bzip2_checked_bzip2_encode_empty_into_typed level dst wp) (wp + 10) = 0 := by
    unfold bzip2_checked_get_be32_typed; have h101 : wp + 10 + 1 = wp + 11 := by omega
    have h102 : wp + 10 + 2 = wp + 12 := by omega
    have h103 : wp + 10 + 3 = wp + 13 := by omega
    rw [h101, h102, h103, hb10, hb11, hb12, hb13]; rfl
  have hacc := bzip2_empty_stream_accept_universal
    (bzip2_checked_bzip2_encode_empty_into_typed level dst wp) mt wp (wp + 14) flags
    max_level max_selectors max_groups max_buf_bytes hm hwp0 (by omega) (by rw [hout_len]; exact hwp14)
    hf0 hf7 (by omega) hml9 hs1 hs18 hg2 hg6 (by omega) hb0 hb1 hb2
    (by rw [hb3]; omega) (by rw [hb3]; omega) (by rw [hb3]; omega) heos hf4 hcrc (Or.inl rfl)
  have hacc_new := bzip2_empty_stream_accept_universal
    (bzip2_checked_bzip2_encode_empty_into_typed level dst wp) bzip2_checked_bzip2_meta_new_typed
    wp (wp + 14) flags max_level max_selectors max_groups max_buf_bytes
    (by decide) hwp0 (by omega) (by rw [hout_len]; exact hwp14)
    hf0 hf7 (by omega) hml9 hs1 hs18 hg2 hg6 (by omega) hb0 hb1 hb2
    (by rw [hb3]; omega) (by rw [hb3]; omega) (by rw [hb3]; omega) heos hf4 hcrc (Or.inl rfl)
  have hlv_eq : bzip2_checked_get_u8_typed (bzip2_checked_bzip2_encode_empty_into_typed level dst wp)
      (wp + 3) - 48 = level := by rw [hb3]; omega
  refine (.intro hout_len (.intro ?_ (.intro hacc.2.1 (.intro ?_ ?_)))); simpa only [hlv_eq] using hacc.1
  unfold bzip2_checked_bzip2_valid_p_typed bzip2_checked_bzip2_validate_typed; rw [hacc_new.2.1]
  simp only [decide_eq_true_eq]; omega; intro j hj
  rw [hout_eq]; repeat (rw [get_u8_put_u8_ne _ _ _ _ (by omega)])

/-- 19. Exact `bzip2-err-msg` coverage across `-1..-12` + universal fallback for all other
    codes, plus exact wrapper equivalence for `bzip2-validate` and `bzip2-valid?`. -/
theorem bzip2_err_msg_and_wrappers_universal (buf : List Int)
    (pos end_v flags max_level max_selectors max_groups max_buf_bytes r : Int) :
    ((bzip2_checked_bzip2_err_msg_typed (-1)).length > 0 /\ (bzip2_checked_bzip2_err_msg_typed (-2)).length > 0 /\
     (bzip2_checked_bzip2_err_msg_typed (-3)).length > 0 /\ (bzip2_checked_bzip2_err_msg_typed (-4)).length > 0 /\
     (bzip2_checked_bzip2_err_msg_typed (-5)).length > 0 /\ (bzip2_checked_bzip2_err_msg_typed (-6)).length > 0 /\
     (bzip2_checked_bzip2_err_msg_typed (-7)).length > 0 /\ (bzip2_checked_bzip2_err_msg_typed (-8)).length > 0 /\
     (bzip2_checked_bzip2_err_msg_typed (-9)).length > 0 /\ (bzip2_checked_bzip2_err_msg_typed (-10)).length > 0 /\
     (bzip2_checked_bzip2_err_msg_typed (-11)).length > 0 /\ (bzip2_checked_bzip2_err_msg_typed (-12)).length > 0 /\
     (forall a b : Fin 12, Ne a b -> Ne (bzip2_checked_bzip2_err_msg_typed (-(Int.ofNat a.val + 1)))
         (bzip2_checked_bzip2_err_msg_typed (-(Int.ofNat b.val + 1)))) /\ ((r < -12 \/ r >= 0) ->
       bzip2_checked_bzip2_err_msg_typed r = bzip2_checked_bzip2_err_msg_typed 0)) /\
    bzip2_checked_bzip2_validate_typed buf pos end_v flags max_level max_selectors max_groups max_buf_bytes =
      bzip2_checked_bzip2_meta_rc_typed (bzip2_checked_bzip2_validate_into_typed buf pos end_v flags
          max_level max_selectors max_groups max_buf_bytes bzip2_checked_bzip2_meta_new_typed) /\
    (bzip2_checked_bzip2_valid_p_typed buf pos end_v flags max_level max_selectors max_groups max_buf_bytes = true <->
     bzip2_checked_bzip2_validate_typed buf pos end_v flags max_level max_selectors max_groups max_buf_bytes > 0) := by
  refine (.intro (.intro (by decide) (.intro (by decide) (.intro (by decide) (.intro (by decide) (.intro (by decide)
      (.intro (by decide) (.intro (by decide) (.intro (by decide) (.intro (by decide) (.intro (by decide) (.intro
      (by decide) (.intro (by decide) (.intro ?_ ?_))))))))))))) (.intro rfl ?_))
  decide; intro hout
  unfold bzip2_checked_bzip2_err_msg_typed
  simp only [show Not (r = (-1 : Int)) by omega, show Not (r = (-2 : Int)) by omega,
             show Not (r = (-3 : Int)) by omega, show Not (r = (-4 : Int)) by omega,
             show Not (r = (-5 : Int)) by omega, show Not (r = (-6 : Int)) by omega,
             show Not (r = (-7 : Int)) by omega, show Not (r = (-8 : Int)) by omega,
             show Not (r = (-9 : Int)) by omega, show Not (r = (-10 : Int)) by omega,
             show Not (r = (-11 : Int)) by omega, show Not (r = (-12 : Int)) by omega,
             show Not ((0 : Int) = (-1 : Int)) by omega, show Not ((0 : Int) = (-2 : Int)) by omega,
             show Not ((0 : Int) = (-3 : Int)) by omega, show Not ((0 : Int) = (-4 : Int)) by omega,
             show Not ((0 : Int) = (-5 : Int)) by omega, show Not ((0 : Int) = (-6 : Int)) by omega,
             show Not ((0 : Int) = (-7 : Int)) by omega, show Not ((0 : Int) = (-8 : Int)) by omega,
             show Not ((0 : Int) = (-9 : Int)) by omega, show Not ((0 : Int) = (-10 : Int)) by omega,
             show Not ((0 : Int) = (-11 : Int)) by omega, show Not ((0 : Int) = (-12 : Int)) by omega,
             reduceDIte]
  unfold bzip2_checked_bzip2_valid_p_typed; simp only [decide_eq_true_eq]

/-! ## Section 3: Concrete Witness Theorems (20..24) -/

private theorem choose_eq_map {n : Nat} {f : Nat -> Int} {l : List Int}
    (h : l.length = n /\ forall j : Nat, j < n -> l[j]? = some (f j)) : l = (List.range n).map f := by
  apply List.ext_getElem?; intro j
  by_cases hj : j < n; rw [h.2 j hj, List.getElem?_map, List.getElem?_range hj, Option.map_some]
  rw [List.getElem?_eq_none (by omega), List.getElem?_eq_none
      (by simp only [List.length_map, List.length_range]; omega)]

private theorem sparseBuf_eq (n : Nat) (f : Nat -> Int) : sparseBuf n f = (List.range n).map f :=
  choose_eq_map (Classical.choose_spec (sparseBuf_exists n f))

private def crc123456789Fn (k : Nat) : Int :=
  match k with
  | 0 => 49 | 1 => 50 | 2 => 51 | 3 => 52 | 4 => 53
  | 5 => 54 | 6 => 55 | 7 => 56 | 8 => 57 | _ => 0

private noncomputable def witnessCrc123456789Buf : List Int :=
  sparseBuf 9 crc123456789Fn

/-- 20. Concrete witness: exact Bzip2 MSB-first CRC-32 of `"123456789"` equals
    `0xFC891918` (`4236843288`). -/
theorem witness_crc32_123456789 : bzip2_checked_bzip2_crc32_typed witnessCrc123456789Buf 0 9 = 4236843288 := by
  simp only [witnessCrc123456789Buf, sparseBuf_eq]; decide +kernel

private def emptyLvl9TrailFn (k : Nat) : Int :=
  match k with
  | 0 => 66 | 1 => 90 | 2 => 104 | 3 => 57
  | 4 => 23 | 5 => 114 | 6 => 69 | 7 => 56 | 8 => 80 | 9 => 144
  | 10 => 0 | 11 => 0 | 12 => 0 | 13 => 0 | 14 => 255 | _ => 0

private noncomputable def witnessEmptyLvl9TrailBuf : List Int :=
  sparseBuf 15 emptyLvl9TrailFn

/-- 21. Concrete witness: canonical 14-byte `BZh9` empty stream is accepted with exact
    10-slot metadata; adding 1 trailing byte fails with `-11` under `flags = 0` and
    succeeds with `rc = 14` under `FLAG-ALLOW-TRAILING` (`flags = 1`). -/
theorem witness_empty_stream_level9_accepted :
    let res14 := bzip2_checked_bzip2_validate_into_typed witnessEmptyLvl9TrailBuf 0 14 0 9 18002 6 1024 dirtyMeta
    bzip2_checked_bzip2_meta_rc_typed res14 = 14 /\ aI64VecRefTyped res14 1 = 0 /\ aI64VecRefTyped res14 2 = 9 /\
    aI64VecRefTyped res14 3 = 0 /\ aI64VecRefTyped res14 9 = 14 /\
    bzip2_checked_bzip2_valid_p_typed witnessEmptyLvl9TrailBuf 0 14 0 9 18002 6 1024 = true /\
    bzip2_checked_bzip2_validate_typed witnessEmptyLvl9TrailBuf 0 15 0 9 18002 6 1024 = -11 /\
    bzip2_checked_bzip2_validate_typed witnessEmptyLvl9TrailBuf 0 15 1 9 18002 6 1024 = 14 := by
  have hw : forall m : List Int, m.length = 10 -> forall s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int,
      bzip2_checked_meta_write_typed m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 = [s0, s1, s2, s3, s4, s5, s6, s7, s8, s9] := by
    intro m hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9
    match m, hm with | [_, _, _, _, _, _, _, _, _, _], _ => simp [bzip2_checked_meta_write_typed, aI64VecSetTyped]
  have hm : dirtyMeta.length = 10 := Classical.choose_spec dirtyMeta_exists
  simp only [witnessEmptyLvl9TrailBuf, sparseBuf_eq]
  simp only [bzip2_checked_bzip2_validate_into_typed, bzip2_checked_validate_empty_stream_typed,
    bzip2_checked_validate_block_stream_typed, bzip2_checked_validate_huffman_hdr_typed, bzip2_checked_meta_fail_typed,
    hw dirtyMeta hm, aI64VecLenTyped, hm]; decide +kernel

/-- Minimal 36-byte valid compressed first-block Bzip2 stream (`BZh1`, `crc=0`, `rand=0`,
    `orig=0`, `inUse16=0x8000`, `in0=0x8000` -> `nInUse=1`, `nGroups=2`, `nSelectors=1`,
    selector `0`, two 3-symbol delta tables with `curr=1`, `bp2=204`, `hdr_bytes=26`,
    plus 10 bytes EOS headroom). -/
private def blockValidFn (k : Nat) : Int :=
  match k with
  | 0 => 66 | 1 => 90 | 2 => 104 | 3 => 49
  | 4 => 49 | 5 => 65 | 6 => 89 | 7 => 38 | 8 => 83 | 9 => 89
  | 17 => 64 | 19 => 64 | 21 => 32 | 23 => 32 | 24 => 128 | 25 => 128
  | _ => 0

private noncomputable def witnessBlockValidBuf : List Int :=
  sparseBuf 36 blockValidFn

/-- 22. Concrete witness: valid 36-byte compressed first-block Bzip2 stream is accepted
    with exact 10-slot metadata `[36, 1, 1, 0, 0, 0, 1, 2, 1, 26]`, and truncating it by
    1 byte to `end = 35` fails with `-9` (insufficient EOS headroom). -/
theorem witness_compressed_block_accepted :
    let res := bzip2_checked_bzip2_validate_into_typed witnessBlockValidBuf 0 36 2 9 18002 6 1024 dirtyMeta
    bzip2_checked_bzip2_meta_rc_typed res = 36 /\ aI64VecRefTyped res 1 = 1 /\ aI64VecRefTyped res 2 = 1 /\
    aI64VecRefTyped res 3 = 0 /\ aI64VecRefTyped res 4 = 0 /\ aI64VecRefTyped res 5 = 0 /\ aI64VecRefTyped res 6 = 1 /\
    aI64VecRefTyped res 7 = 2 /\ aI64VecRefTyped res 8 = 1 /\ aI64VecRefTyped res 9 = 26 /\
    bzip2_checked_bzip2_valid_p_typed witnessBlockValidBuf 0 36 2 9 18002 6 1024 = true /\
    bzip2_checked_bzip2_validate_typed witnessBlockValidBuf 0 35 2 9 18002 6 1024 = -9 := by
  have hw : forall m : List Int, m.length = 10 -> forall s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 : Int,
      bzip2_checked_meta_write_typed m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 = [s0, s1, s2, s3, s4, s5, s6, s7, s8, s9] := by
    intro m hm s0 s1 s2 s3 s4 s5 s6 s7 s8 s9
    match m, hm with | [_, _, _, _, _, _, _, _, _, _], _ => simp [bzip2_checked_meta_write_typed, aI64VecSetTyped]
  have hm : dirtyMeta.length = 10 := Classical.choose_spec dirtyMeta_exists
  simp only [witnessBlockValidBuf, sparseBuf_eq]
  simp only [bzip2_checked_bzip2_validate_into_typed, bzip2_checked_validate_empty_stream_typed,
    bzip2_checked_validate_block_stream_typed, bzip2_checked_validate_huffman_hdr_typed, bzip2_checked_meta_fail_typed,
    hw dirtyMeta hm, aI64VecLenTyped, hm]; decide +kernel

private def blockRandFn (k : Nat) : Int :=
  if k = 14 then 128 else blockValidFn k

private noncomputable def witnessBlockRandBuf : List Int :=
  sparseBuf 36 blockRandFn

private def blockOrigFn (k : Nat) : Int :=
  if k = 14 then 64 else blockValidFn k

private noncomputable def witnessBlockOrigBuf : List Int :=
  sparseBuf 36 blockOrigFn

/-- 23. Concrete witness: compressed first-block and policy anti-CVE rejections (`-6` on
    `blockRandomised == 1` under `FLAG-FORBID-RANDOMIZED`, `-6` on `origPtr >= 100000`,
    `-3` when `level > max-level`, and `-7` under `FLAG-FORBID-EMPTY`). -/
theorem witness_compressed_block_anti_cve_rejections :
    bzip2_checked_bzip2_validate_typed witnessBlockRandBuf 0 36 2 9 18002 6 1024 = -6 /\
    bzip2_checked_bzip2_validate_typed witnessBlockOrigBuf 0 36 0 9 18002 6 1024 = -6 /\
    bzip2_checked_bzip2_validate_typed witnessEmptyLvl9TrailBuf 0 14 0 8 18002 6 1024 = -3 /\
    bzip2_checked_bzip2_validate_typed witnessEmptyLvl9TrailBuf 0 14 4 9 18002 6 1024 = -7 := by
  simp only [witnessBlockRandBuf, witnessBlockOrigBuf, witnessEmptyLvl9TrailBuf, sparseBuf_eq]; decide +kernel

private noncomputable def witnessDst16Buf : List Int :=
  sparseBuf 16 (fun _ => 170)

/-- 24. Concrete witness: `bzip2-encode-empty-into` at `level = 1`, `wp = 1` into a 16-byte
    buffer preserves sentinel bytes `0` and `15` (`170`) and validates at `[1, 15)` with
    `rc = 15` and `bzip2-valid? = true`. -/
theorem witness_encode_empty_level1_roundtrip :
    let out := bzip2_checked_bzip2_encode_empty_into_typed 1 witnessDst16Buf 1
    bzip2_checked_bzip2_validate_typed out 1 15 0 9 18002 6 1024 = 15 /\
    bzip2_checked_bzip2_valid_p_typed out 1 15 0 9 18002 6 1024 = true /\ bzip2_checked_get_u8_typed out 0 = 170 /\
    bzip2_checked_get_u8_typed out 15 = 170 := by
  simp only [witnessDst16Buf, sparseBuf_eq]; decide +kernel

end Bzip2CheckedProof

#print axioms Bzip2CheckedProof.bzip2_flags_valid_iff_universal
#print axioms Bzip2CheckedProof.bzip2_has_magic_iff_universal
#print axioms Bzip2CheckedProof.bzip2_crc32_empty_and_bad_args_universal
#print axioms Bzip2CheckedProof.bzip2_crc32_step_exact_universal
#print axioms Bzip2CheckedProof.bzip2_meta_new_and_rc_universal
#print axioms Bzip2CheckedProof.bzip2_clear_short_meta_universal
#print axioms Bzip2CheckedProof.bzip2_meta_fail_universal
#print axioms Bzip2CheckedProof.bzip2_validate_bad_args_universal
#print axioms Bzip2CheckedProof.bzip2_validate_bad_magic_and_level_universal
#print axioms Bzip2CheckedProof.bzip2_empty_stream_errors_universal
#print axioms Bzip2CheckedProof.bzip2_empty_stream_accept_universal
#print axioms Bzip2CheckedProof.bzip2_block_header_trunc_rand_origptr_universal
#print axioms Bzip2CheckedProof.bzip2_block_bitmap_error_universal
#print axioms Bzip2CheckedProof.bzip2_huffman_groups_and_selectors_errors_universal
#print axioms Bzip2CheckedProof.bzip2_huffman_delta_and_headroom_universal
#print axioms Bzip2CheckedProof.bzip2_encode_empty_size_and_check_universal
#print axioms Bzip2CheckedProof.bzip2_encode_empty_into_error_untouched_universal
#print axioms Bzip2CheckedProof.bzip2_encode_empty_into_roundtrip_universal
#print axioms Bzip2CheckedProof.bzip2_err_msg_and_wrappers_universal
#print axioms Bzip2CheckedProof.witness_crc32_123456789
#print axioms Bzip2CheckedProof.witness_empty_stream_level9_accepted
#print axioms Bzip2CheckedProof.witness_compressed_block_accepted
#print axioms Bzip2CheckedProof.witness_compressed_block_anti_cve_rejections
#print axioms Bzip2CheckedProof.witness_encode_empty_level1_roundtrip
