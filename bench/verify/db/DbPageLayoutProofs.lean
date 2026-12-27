-- @alien-proof: proof-of-extracted
-- @alien-extraction-check: bench/verify/bound/check-bound-extraction.aln
/- Slot layout of a B+tree page, proved over the shipped code (lib/db/pager_wb.aln).

   `layout-ok-p` first checks 0 <= n <= 252 and 0 <= w4 < 2^40 on integers read from disk and then calls
   `slots-fit-p`. The pager, the mapped reader, vacuum and recovery refuse a page that fails it before they copy any
   slot. Every writer stores a word of `layout-word`: `set-count` and `page-init` in `db.pager_gap`, which lay out
   every page of the pager, and vacuum. The mapped reader keeps the header of a leaf that passed and reuses it without
   a new check until the next page write or change of the mapping.

   Limits: the claims assume the ranges that `layout-ok-p` tests first; tests/db/commit_decisions_test.aln runs that
   whole function over every key count and slot start that `set-count` can store, and
   tests/db/storage/pager_chaos_test.aln gives every reader of a page a forged one. `db.pager` keeps its own room
   tests for inserts and splits; they are not covered. The claims say nothing about the keys in the slots or the page
   CRC.
-/

-- BEGIN EXTRACTED BOUND
-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace DbPageLayoutProofs

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

/-- Alien type: (n : Int) -> (start : Int) -> Int -/
def layout_word (__xal_var_n : AVal) (__xal_var_start : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_start) (aRet61 (aFxAdd (aFxAdd (aFxAdd (AVal.int 64) (aFxMul (aFxAdd __xal_var_start __xal_var_n) (AVal.int 16))) (aFxMul (AVal.int 4096) (AVal.int 65536))) (aFxMul __xal_var_start (AVal.int 4294967296))))))

def layout_word_int (__xal_var_n : Int) (__xal_var_start : Int) : Int :=
  (aFxAddInt (aFxAddInt (aFxAddInt 64 (aFxMulInt (aFxAddInt __xal_var_start __xal_var_n) 16)) (aFxMulInt 4096 65536)) (aFxMulInt __xal_var_start 4294967296))

@[simp] def layout_word_typed (__xal_var_n : Int) (__xal_var_start : Int) : Int :=
  (aFxAddInt (aFxAddInt (aFxAddInt 64 (aFxMulInt (aFxAddInt __xal_var_start __xal_var_n) 16)) (aFxMulInt 4096 65536)) (aFxMulInt __xal_var_start 4294967296))

/-- Alien type: (n : Int) -> (w4 : Int) -> Bool -/
def slots_fit_p (__xal_var_n : AVal) (__xal_var_w4 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_w4) (let __xal_var_start := (aFxAnd (aFxShr __xal_var_w4 (AVal.int 32)) (AVal.int 65535)); (if aTruth (aFxLe (aFxAdd __xal_var_start __xal_var_n) (AVal.int 252)) then (aFxEq __xal_var_w4 (layout_word __xal_var_n __xal_var_start)) else AVal.nil))))

@[simp] def slots_fit_p_typed (__xal_var_n : Int) (__xal_var_w4 : Int) : Bool :=
  (let __xal_var_start := (aFxAndInt (aFxShrInt __xal_var_w4 32) 65535); (if _h : (aFxWrap (aFxAddInt __xal_var_start __xal_var_n)) <= (aFxWrap 252) then (decide ((aFxWrap __xal_var_w4) = (aFxWrap (layout_word_typed __xal_var_n __xal_var_start)))) else false))

namespace AlienNative

def layout_word (__xal_var_n : _root_.Int64) (__xal_var_start : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61Add ((_root_.AlienTypedPrelude.aFx61Add ((_root_.AlienTypedPrelude.aFx61Add ((_root_.Int64.ofInt ((64 : _root_.Int)))) ((_root_.AlienTypedPrelude.aFx61Mul ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_start) (__xal_var_n))) ((_root_.Int64.ofInt ((16 : _root_.Int)))))))) ((_root_.AlienTypedPrelude.aFx61Mul ((_root_.Int64.ofInt ((4096 : _root_.Int)))) ((_root_.Int64.ofInt ((65536 : _root_.Int)))))))) ((_root_.AlienTypedPrelude.aFx61Mul (__xal_var_start) ((_root_.Int64.ofInt ((4294967296 : _root_.Int)))))))

theorem layout_word_aval_bridge (__xal_var_n : _root_.Int64) (__xal_var_start : _root_.Int64) (__xal_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_n) (__xal_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_start) :
    _root_.DbPageLayoutProofs.layout_word (_root_.AlienTypedPrelude.aOfI64 __xal_var_n) (_root_.AlienTypedPrelude.aOfI64 __xal_var_start) = _root_.AlienTypedPrelude.aOfI64 (layout_word __xal_var_n __xal_var_start) := by
  have __xal_he0 : (_root_.Int64.ofInt 64).toInt = 64 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl0 : _root_.AlienPrelude.AVal.int 64 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 64) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he0]
  have __xal_hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 64) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have __xal_he1 : (_root_.Int64.ofInt 16).toInt = 16 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl1 : _root_.AlienPrelude.AVal.int 16 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 16) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he1]
  have __xal_hb1 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 16) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have __xal_he2 : (_root_.Int64.ofInt 4096).toInt = 4096 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl2 : _root_.AlienPrelude.AVal.int 4096 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 4096) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he2]
  have __xal_hb2 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 4096) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have __xal_he3 : (_root_.Int64.ofInt 65536).toInt = 65536 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl3 : _root_.AlienPrelude.AVal.int 65536 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 65536) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he3]
  have __xal_hb3 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 65536) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have __xal_he4 : (_root_.Int64.ofInt 4294967296).toInt = 4294967296 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl4 : _root_.AlienPrelude.AVal.int 4294967296 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 4294967296) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he4]
  have __xal_hb4 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 4294967296) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals try simp only [_root_.DbPageLayoutProofs.layout_word, layout_word, __xal_hfx0, __xal_hfx1, __xal_hl0, __xal_he0, __xal_hb0, __xal_hl1, __xal_he1, __xal_hb1, __xal_hl2, __xal_he2, __xal_hb2, __xal_hl3, __xal_he3, __xal_hb3, __xal_hl4, __xal_he4, __xal_hb4, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.alien_aBool_or_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_false, _root_.AlienTypedPrelude.aBool_true, _root_.AlienTypedPrelude.aOfBool_false, _root_.AlienTypedPrelude.aOfBool_true, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r]
  all_goals try simp only [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.DbPageLayoutProofs.layout_word, layout_word, __xal_hfx0, __xal_hfx1, __xal_hl0, __xal_he0, __xal_hb0, __xal_hl1, __xal_he1, __xal_hb1, __xal_hl2, __xal_he2, __xal_hb2, __xal_hl3, __xal_he3, __xal_hb3, __xal_hl4, __xal_he4, __xal_hb4, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.alien_aBool_or_ite, _root_.AlienTypedPrelude.aBool_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self]
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hl0, __xal_he0, __xal_hb0, __xal_hl1, __xal_he1, __xal_hb1, __xal_hl2, __xal_he2, __xal_hb2, __xal_hl3, __xal_he3, __xal_hb3, __xal_hl4, __xal_he4, __xal_hb4, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hl0, __xal_he0, __xal_hb0, __xal_hl1, __xal_he1, __xal_hb1, __xal_hl2, __xal_he2, __xal_hb2, __xal_hl3, __xal_he3, __xal_hb3, __xal_hl4, __xal_he4, __xal_hb4, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hl0, __xal_he0, __xal_hb0, __xal_hl1, __xal_he1, __xal_hb1, __xal_hl2, __xal_he2, __xal_hb2, __xal_hl3, __xal_he3, __xal_hb3, __xal_hl4, __xal_he4, __xal_hb4, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)

def slots_fit_p (__xal_var_n : _root_.Int64) (__xal_var_w4 : _root_.Int64) : _root_.Bool :=
  (let __xal_var_start := (_root_.AlienTypedPrelude.aFx61And ((_root_.AlienTypedPrelude.aFx61ShrLit (__xal_var_w4) 32)) ((_root_.Int64.ofInt ((65535 : _root_.Int))))); (((_root_.AlienTypedPrelude.aFx61Le ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_start) (__xal_var_n))) ((_root_.Int64.ofInt ((252 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_w4) ((_root_.DbPageLayoutProofs.AlienNative.layout_word __xal_var_n __xal_var_start))))))

-- [unbridged: manual conditional AVal bridge required; reason: slots_fit_p outside total auto-bridge fragment]

end AlienNative

end DbPageLayoutProofs
-- END EXTRACTED BOUND

namespace DbPageLayoutProofs

open AlienPrelude AlienTypedPrelude

set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

/-- A value of an `i64` parameter: a 61-bit fixnum. -/
def fix (n : Int) : Prop := -aFxHalf <= n /\ n < aFxHalf

variable [AValModel]

/-- The guards of an integer parameter pass. -/
private theorem in61 {n : Int} (h : fix n) : aIn61 (AVal.int n) = true := by
  simp only [aIn61, decide_eq_true_eq]; exact And.intro h.1 (by have := h.2; unfold aFxHalf at this; omega)

/-- A fixnum is its own wrap. -/
private theorem wr {n : Int} (h : fix n) : aFxWrap n = n := aFxWrap_of_bounds h.1 h.2

private theorem isf {n : Int} (h : fix n) : aIsFix n = true := by
  simp only [aIsFix, decide_eq_true_eq]; exact And.intro h.1 h.2

private theorem eqv {a b : Int} (ha : fix a) (hb : fix b) :
    aFxEq (AVal.int a) (AVal.int b) = aBool (decide (a = b)) := by
  simp only [aFxEq, isf ha, isf hb, Bool.and_self, reduceIte]

private theorem lev {a b : Int} (ha : fix a) (hb : fix b) :
    aFxLe (AVal.int a) (AVal.int b) = aBool (decide (a <= b)) := by
  simp only [aFxLe, isf ha, isf hb, Bool.and_self, reduceIte]

private theorem tb (b : Bool) : aTruth (aBool b) = b := by cases b <;> rfl

/-- The slot start stored in a layout word is its third 16-bit field. -/
private theorem start_val (w : Int) (h0 : 0 <= w) (h1 : w < 1099511627776) :
    aFxAnd (aFxShr (AVal.int w) (AVal.int 32)) (AVal.int 65535) = AVal.int (w / 4294967296) := by
  have hw : fix w := by unfold fix aFxHalf; omega
  have h32 : fix 32 := by unfold fix aFxHalf; omega
  have hm : fix 65535 := by unfold fix aFxHalf; omega
  have e : aFxAndInt (aFxShrInt w 32) 65535 = w / 4294967296 := by
    have k := alien_fxShrInt_and_mask (v := w.toNat) (s := 32) (k := 16) (by omega) (by decide) (by decide)
    have c : Int.ofNat w.toNat = w := Int.toNat_of_nonneg h0
    rw [c] at k
    have l : aFxAndInt (aFxShrInt w 32) 65535 = Int.ofNat (w.toNat / 2 ^ 32 % 2 ^ 16) := k
    rw [l]
    show ((w.toNat / 4294967296 % 65536 : Nat) : Int) = _
    omega
  have hs : aIsFix (aFxShrInt w 32) = true := by
    have b := alien_fxShr_nonneg (x := w) (k := 32) h0 (by unfold aFxHalf; omega) (by decide)
    have b2 : aFxShrInt w 32 = w / 2 ^ 32 := b
    rw [b2]; exact isf (by unfold fix aFxHalf; omega)
  simp only [aFxShr, isf hw, isf h32, Bool.and_self, reduceIte, aFxAnd, hs, isf hm, e]

-- BEGIN SUPPORT
/-- The extracted layout word is the plain sum: nothing wraps for a page's slot counts. -/
private theorem word_val (n s : Int) (hn : 0 <= n /\ n <= 252) (hs : 0 <= s /\ s <= 255) :
    layout_word (AVal.int n) (AVal.int s) = AVal.int (64 + (s + n) * 16 + 268435456 + s * 4294967296) := by
  have k : forall x : Int, 0 <= x /\ x < 1152921504606846976 -> fix x := by intro x h; unfold fix aFxHalf; omega
  unfold layout_word
  simp only [aGuard, in61 (k n (by omega)), in61 (k s (by omega)), reduceIte, aFxAdd, aFxMul, isf (k n (by omega)),
    isf (k s (by omega)), isf (k 16 (by omega)), isf (k 64 (by omega)), isf (k 4096 (by omega)),
    isf (k 65536 (by omega)),
    isf (k 4294967296 (by omega)), Bool.and_self, aFxAddInt, aFxMulInt, wr (k n (by omega)), wr (k s (by omega)),
    wr (k 16 (by omega)), wr (k 64 (by omega)), wr (k 4096 (by omega)), wr (k 65536 (by omega)),
    wr (k 4294967296 (by omega)), wr (k (s + n) (by omega)), wr (k ((s + n) * 16) (by omega)),
    wr (k (64 + (s + n) * 16) (by omega)), wr (k (4096 * 65536) (by omega)), wr (k (s * 4294967296) (by omega)),
    wr (k (64 + (s + n) * 16 + 4096 * 65536) (by omega)),
    wr (k (64 + (s + n) * 16 + 4096 * 65536 + s * 4294967296) (by omega)), isf (k (s + n) (by omega)),
    isf (k ((s + n) * 16) (by omega)), isf (k (64 + (s + n) * 16) (by omega)), isf (k (4096 * 65536) (by omega)),
    isf (k (s * 4294967296) (by omega)), isf (k (64 + (s + n) * 16 + 4096 * 65536) (by omega)), aRet61,
    in61 (k (64 + (s + n) * 16 + 4096 * 65536 + s * 4294967296) (by omega))]
  rfl

/-- The extracted check, for a key count and a word inside the ranges layout-ok-p tests first. -/
private theorem fit_val (n w : Int) (hn : 0 <= n /\ n <= 252) (hw : 0 <= w /\ w < 1099511627776) :
    slots_fit_p (AVal.int n) (AVal.int w) = aTrue <-> w / 4294967296 + n <= 252 /\
      w = 64 + (w / 4294967296 + n) * 16 + 268435456 + w / 4294967296 * 4294967296 := by
  have k : forall x : Int, 0 <= x /\ x < 1152921504606846976 -> fix x := by intro x h; unfold fix aFxHalf; omega
  have ht : forall b : Bool, aBool b = aTrue <-> b = true := by intro b; cases b <;> simp
  unfold slots_fit_p
  simp only [aGuard, in61 (k n (by omega)), in61 (k w (by omega)), reduceIte, start_val w hw.1 hw.2, aFxAdd,
    isf (k (w / 4294967296) (by omega)), isf (k n (by omega)), Bool.and_self, aFxAddInt, wr (k n (by omega)),
    wr (k (w / 4294967296) (by omega)), wr (k (w / 4294967296 + n) (by omega)),
    lev (k (w / 4294967296 + n) (by omega)) (k 252 (by omega)), tb, decide_eq_true_eq]
  by_cases h : w / 4294967296 + n <= 252
  . rw [word_val n (w / 4294967296) hn (by omega)]
    simp only [h, reduceIte, true_and, ht, decide_eq_true_eq,
      eqv (k w (by omega)) (k (64 + (w / 4294967296 + n) * 16 + 268435456 + w / 4294967296 * 4294967296) (by omega)),
      eqv (k (64 + (w / 4294967296 + n) * 16 + 268435456 + w / 4294967296 * 4294967296) (by omega)) (k w (by omega))]
    all_goals exact eq_comm
  . simp only [h, reduceIte, false_and, iff_false]; simp

-- BEGIN CLAIMS

/-- An accepted page keeps every slot inside its 4096 bytes: 16-byte slots start after the 64-byte header. -/
theorem accepted_slots_stay_in_page (n w : Int) (hn : 0 <= n /\ n <= 252) (hw : 0 <= w /\ w < 1099511627776)
    (h : slots_fit_p (AVal.int n) (AVal.int w) = aTrue) :
    0 <= w / 4294967296 /\ 64 + (w / 4294967296 + n) * 16 <= 4096 := by
  have a := ((fit_val n w hn hw).1 h).1
  omega

/-- An accepted word is the one layout of its slot range: free space starts after the last slot, ends at 4096, and no
other bit is set. -/
theorem accepted_word_is_canonical (n w : Int) (hn : 0 <= n /\ n <= 252) (hw : 0 <= w /\ w < 1099511627776)
    (h : slots_fit_p (AVal.int n) (AVal.int w) = aTrue) :
    w % 65536 = 64 + (w / 4294967296 + n) * 16 /\ w / 65536 % 65536 = 4096 := by
  have a := (fit_val n w hn hw).1 h
  have b : 0 <= w / 4294967296 := by omega
  generalize w / 4294967296 = s at a b
  have c := a.2
  have d : w / 65536 = 4096 + s * 65536 := by omega
  rw [d]; omega

/-- The layout word of slots that fit in the page is accepted. -/
theorem written_layout_is_accepted (n s : Int) (hn : 0 <= n) (hs : 0 <= s) (h : s + n <= 252) (w : Int)
    (hw : layout_word (AVal.int n) (AVal.int s) = AVal.int w) : slots_fit_p (AVal.int n) (AVal.int w) = aTrue := by
  rw [word_val n s (by omega) (by omega)] at hw
  have e : w = 64 + (s + n) * 16 + 268435456 + s * 4294967296 := (AVal.int.inj hw).symm
  exact (fit_val n w (by omega) (by omega)).2 (by omega)

end DbPageLayoutProofs
