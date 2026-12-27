-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace ShapeExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

/-- Alien type: (a : Int) -> (b : Int) -> Int -/
def ml_shape_broadcast_dim_rule (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aRet61 (if aTruth (aNumEq __xal_var_a __xal_var_b) then __xal_var_a else (if aTruth (aNumEq __xal_var_a (AVal.int 1)) then __xal_var_b else (if aTruth (aNumEq __xal_var_b (AVal.int 1)) then __xal_var_a else (AVal.int 0)))))))

@[simp] def ml_shape_broadcast_dim_rule_typed (__xal_var_a : Int) (__xal_var_b : Int) (_h_req0 : __xal_var_a ≥ 0 := by first | rfl | decide | omega | (simp_all; done) | (simp_all; omega) | (grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]) | (simp_all [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)) (_h_req1 : __xal_var_b ≥ 0 := by first | rfl | decide | omega | (simp_all; done) | (simp_all; omega) | (grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]) | (simp_all [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)) : Int :=
  (if _h : __xal_var_a = __xal_var_b then __xal_var_a else (if _h : __xal_var_a = 1 then __xal_var_b else (if _h : __xal_var_b = 1 then __xal_var_a else 0)))

set_option linter.unusedSimpArgs false in
theorem ml_shape_broadcast_dim_rule_spec (__xal_var_a : Int) (__xal_var_b : Int) (_h_req0 : __xal_var_a ≥ 0) (_h_req1 : __xal_var_b ≥ 0) :
    let __xal_result := ml_shape_broadcast_dim_rule_typed __xal_var_a __xal_var_b _h_req0 _h_req1
    __xal_result ≥ 0 := by
  (try unfold ml_shape_broadcast_dim_rule_typed at *); 
    first
    | rfl
    | omega
    | (simp only [aFxWrap, aFxModVal, aFxHalf] at *; omega)
    | (simp only [aFxWrap, aFxModVal, aFxHalf]; decide)
    | grind (splits := 32)
    | grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]
    | (dsimp only; grind [aFxWrap_of_bounds, aFxWrap_aFxMulInt, aFxWrap_aFxAddInt, aFxWrap_aFxSubInt, aFxWrap_aFxDivInt, aFxAddInt, aFxSubInt, aFxMulInt_of_small])
    | ((repeat (first | rfl | omega | apply And.intro | (split <;> try dsimp only) | simp_all | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega) | decide | grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]));
       all_goals (try omega); all_goals (try (simp_all; omega)); all_goals (try decide); all_goals (try grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]))
#print axioms ml_shape_broadcast_dim_rule_spec

/-- Alien type: (a : Int) -> (b : Int) -> Int -/
def ml_shape_bounded_dim_prod (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aRet61 (if aTruth (aLe __xal_var_a (AVal.int 0)) then (AVal.int 0) else (if aTruth (aLe __xal_var_b (AVal.int 0)) then (AVal.int 0) else (if aTruth (aGt __xal_var_a (AVal.int 1125899906842623)) then (AVal.int 0) else (if aTruth (aGt __xal_var_b (AVal.int 1125899906842623)) then (AVal.int 0) else (if aTruth (aGt __xal_var_a (aDiv (AVal.int 1125899906842623) __xal_var_b)) then (AVal.int 0) else (let __xal_var_p := (aMul __xal_var_a __xal_var_b); (if aTruth (let __xal_or := (aLt __xal_var_p (AVal.int 0)); if aTruth __xal_or then __xal_or else (aGt __xal_var_p (AVal.int 1125899906842623))) then (AVal.int 0) else __xal_var_p))))))))))

@[simp] def ml_shape_bounded_dim_prod_typed (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if _h : __xal_var_a <= 0 then 0 else (if _h : __xal_var_b <= 0 then 0 else (if _h : __xal_var_a > 1125899906842623 then 0 else (if _h : __xal_var_b > 1125899906842623 then 0 else (if _h : __xal_var_a > (Int.fdiv 1125899906842623 __xal_var_b) then 0 else (let __xal_var_p := (__xal_var_a * __xal_var_b); (if _h : ((decide (__xal_var_p < 0)) || (decide (__xal_var_p > 1125899906842623))) then 0 else __xal_var_p)))))))

/-- Alien type: (a : Int) -> (b : Int) -> Int -/
def ml_shape_checked_dim_prod (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aRet61 (ml_shape_bounded_dim_prod __xal_var_a __xal_var_b))))

@[simp] def ml_shape_checked_dim_prod_typed (__xal_var_a : Int) (__xal_var_b : Int) (_h_req0 : __xal_var_a ≥ 0 := by first | rfl | decide | omega | (simp_all; done) | (simp_all; omega) | (grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]) | (simp_all [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)) (_h_req1 : __xal_var_b ≥ 0 := by first | rfl | decide | omega | (simp_all; done) | (simp_all; omega) | (grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]) | (simp_all [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)) : Int :=
  (ml_shape_bounded_dim_prod_typed __xal_var_a __xal_var_b)

set_option linter.unusedSimpArgs false in
theorem ml_shape_checked_dim_prod_spec (__xal_var_a : Int) (__xal_var_b : Int) (_h_req0 : __xal_var_a ≥ 0) (_h_req1 : __xal_var_b ≥ 0) :
    let __xal_result := ml_shape_checked_dim_prod_typed __xal_var_a __xal_var_b _h_req0 _h_req1
    __xal_result ≥ 0 := by
  (try unfold ml_shape_checked_dim_prod_typed at *); (try unfold ml_shape_bounded_dim_prod_typed at *); 
    first
    | rfl
    | omega
    | (simp only [aFxWrap, aFxModVal, aFxHalf] at *; omega)
    | (simp only [aFxWrap, aFxModVal, aFxHalf]; decide)
    | grind (splits := 32)
    | grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]
    | (dsimp only; grind [aFxWrap_of_bounds, aFxWrap_aFxMulInt, aFxWrap_aFxAddInt, aFxWrap_aFxSubInt, aFxWrap_aFxDivInt, aFxAddInt, aFxSubInt, aFxMulInt_of_small])
    | ((repeat (first | rfl | omega | apply And.intro | (split <;> try dsimp only) | simp_all | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega) | decide | grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]));
       all_goals (try omega); all_goals (try (simp_all; omega)); all_goals (try decide); all_goals (try grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]))
#print axioms ml_shape_checked_dim_prod_spec

/-- Alien type: (dim : Int) -> (start : Int) -> (end_v : Int) -> Int -/
def ml_shape_slice_len_valid (__xal_var_dim : AVal) (__xal_var_start : AVal) (__xal_var_end : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_dim) (aGuard (aIn61 __xal_var_start) (aGuard (aIn61 __xal_var_end) (aRet61 (aSub __xal_var_end __xal_var_start)))))

def ml_shape_slice_len_valid_int (__xal_var_dim : Int) (__xal_var_start : Int) (__xal_var_end : Int) : Int :=
  (__xal_var_end - __xal_var_start)

@[simp] def ml_shape_slice_len_valid_typed (__xal_var_dim : Int) (__xal_var_start : Int) (__xal_var_end : Int) (_h_req0 : __xal_var_dim ≥ 0 := by first | rfl | decide | omega | (simp_all; done) | (simp_all; omega) | (grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]) | (simp_all [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)) (_h_req1 : __xal_var_start ≥ 0 := by first | rfl | decide | omega | (simp_all; done) | (simp_all; omega) | (grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]) | (simp_all [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)) (_h_req2 : (__xal_var_end ≥ __xal_var_start ∧ __xal_var_end ≤ __xal_var_dim) := by first | rfl | decide | omega | (simp_all; done) | (simp_all; omega) | (grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]) | (simp_all [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)) : Int :=
  (__xal_var_end - __xal_var_start)

set_option linter.unusedSimpArgs false in
theorem ml_shape_slice_len_valid_spec (__xal_var_dim : Int) (__xal_var_start : Int) (__xal_var_end : Int) (_h_req0 : __xal_var_dim ≥ 0) (_h_req1 : __xal_var_start ≥ 0) (_h_req2 : (__xal_var_end ≥ __xal_var_start ∧ __xal_var_end ≤ __xal_var_dim)) :
    let __xal_result := ml_shape_slice_len_valid_typed __xal_var_dim __xal_var_start __xal_var_end _h_req0 _h_req1 _h_req2
    (__xal_result ≥ 0 ∧ __xal_result ≤ __xal_var_dim) := by
  (try unfold ml_shape_slice_len_valid_typed at *); 
    first
    | rfl
    | omega
    | (simp only [aFxWrap, aFxModVal, aFxHalf] at *; omega)
    | (simp only [aFxWrap, aFxModVal, aFxHalf]; decide)
    | grind (splits := 32)
    | grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]
    | (dsimp only; grind [aFxWrap_of_bounds, aFxWrap_aFxMulInt, aFxWrap_aFxAddInt, aFxWrap_aFxSubInt, aFxWrap_aFxDivInt, aFxAddInt, aFxSubInt, aFxMulInt_of_small])
    | ((repeat (first | rfl | omega | apply And.intro | (split <;> try dsimp only) | simp_all | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega) | decide | grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]));
       all_goals (try omega); all_goals (try (simp_all; omega)); all_goals (try decide); all_goals (try grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]))
#print axioms ml_shape_slice_len_valid_spec

/-- Alien type: (dim : Int) -> (stride : Int) -> Int -/
def ml_shape_stride_max_offset (__xal_var_dim : AVal) (__xal_var_stride : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_dim) (aGuard (aIn61 __xal_var_stride) (aRet61 (let __xal_var_off := (aMul (aSub __xal_var_dim (AVal.int 1)) __xal_var_stride); (if aTruth (let __xal_or := (aLt __xal_var_off (AVal.int 0)); if aTruth __xal_or then __xal_or else (aGt __xal_var_off (AVal.int 1125899906842623))) then (AVal.int 0) else __xal_var_off)))))

@[simp] def ml_shape_stride_max_offset_typed (__xal_var_dim : Int) (__xal_var_stride : Int) (_h_req0 : __xal_var_dim ≥ 1 := by first | rfl | decide | omega | (simp_all; done) | (simp_all; omega) | (grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]) | (simp_all [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)) (_h_req1 : __xal_var_stride ≥ 0 := by first | rfl | decide | omega | (simp_all; done) | (simp_all; omega) | (grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]) | (simp_all [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)) : Int :=
  (let __xal_var_off := ((__xal_var_dim - 1) * __xal_var_stride); (if _h : ((decide (__xal_var_off < 0)) || (decide (__xal_var_off > 1125899906842623))) then 0 else __xal_var_off))

set_option linter.unusedSimpArgs false in
theorem ml_shape_stride_max_offset_spec (__xal_var_dim : Int) (__xal_var_stride : Int) (_h_req0 : __xal_var_dim ≥ 1) (_h_req1 : __xal_var_stride ≥ 0) :
    let __xal_result := ml_shape_stride_max_offset_typed __xal_var_dim __xal_var_stride _h_req0 _h_req1
    __xal_result ≥ 0 := by
  (try unfold ml_shape_stride_max_offset_typed at *); 
    first
    | rfl
    | omega
    | (simp only [aFxWrap, aFxModVal, aFxHalf] at *; omega)
    | (simp only [aFxWrap, aFxModVal, aFxHalf]; decide)
    | grind (splits := 32)
    | grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]
    | (dsimp only; grind [aFxWrap_of_bounds, aFxWrap_aFxMulInt, aFxWrap_aFxAddInt, aFxWrap_aFxSubInt, aFxWrap_aFxDivInt, aFxAddInt, aFxSubInt, aFxMulInt_of_small])
    | ((repeat (first | rfl | omega | apply And.intro | (split <;> try dsimp only) | simp_all | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega) | decide | grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]));
       all_goals (try omega); all_goals (try (simp_all; omega)); all_goals (try decide); all_goals (try grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]))
#print axioms ml_shape_stride_max_offset_spec

/-- Alien type: (i : Int) -> (j : Int) -> (dim0 : Int) -> (dim1 : Int) -> (s0 : Int) -> (s1 : Int) -> (buf_len : Int) -> Int -/
def ml_shape_flat_offset_2d_safe (__xal_var_i : AVal) (__xal_var_j : AVal) (__xal_var_dim0 : AVal) (__xal_var_dim1 : AVal) (__xal_var_s0 : AVal) (__xal_var_s1 : AVal) (__xal_var_buf_45_len : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_i) (aGuard (aIn61 __xal_var_j) (aGuard (aIn61 __xal_var_dim0) (aGuard (aIn61 __xal_var_dim1) (aGuard (aIn61 __xal_var_s0) (aGuard (aIn61 __xal_var_s1) (aGuard (aIn61 __xal_var_buf_45_len) (aRet61 (aAdd (aMul __xal_var_i __xal_var_s0) (aMul __xal_var_j __xal_var_s1))))))))))

def ml_shape_flat_offset_2d_safe_int (__xal_var_i : Int) (__xal_var_j : Int) (__xal_var_dim0 : Int) (__xal_var_dim1 : Int) (__xal_var_s0 : Int) (__xal_var_s1 : Int) (__xal_var_buf_45_len : Int) : Int :=
  ((__xal_var_i * __xal_var_s0) + (__xal_var_j * __xal_var_s1))

@[simp] def ml_shape_flat_offset_2d_safe_typed (__xal_var_i : Int) (__xal_var_j : Int) (__xal_var_dim0 : Int) (__xal_var_dim1 : Int) (__xal_var_s0 : Int) (__xal_var_s1 : Int) (__xal_var_buf_45_len : Int) (_h_req0 : (((((((((__xal_var_i ≥ 0 ∧ __xal_var_i < __xal_var_dim0) ∧ __xal_var_j ≥ 0) ∧ __xal_var_j < __xal_var_dim1) ∧ __xal_var_s0 ≥ 0) ∧ __xal_var_s1 ≥ 0) ∧ __xal_var_buf_45_len > 0) ∧ (__xal_var_i * __xal_var_s0) ≥ 0) ∧ (__xal_var_j * __xal_var_s1) ≥ 0) ∧ ((__xal_var_i * __xal_var_s0) + (__xal_var_j * __xal_var_s1)) < __xal_var_buf_45_len) := by first | rfl | decide | omega | (simp_all; done) | (simp_all; omega) | (grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]) | (simp_all [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)) : Int :=
  ((__xal_var_i * __xal_var_s0) + (__xal_var_j * __xal_var_s1))

set_option linter.unusedSimpArgs false in
theorem ml_shape_flat_offset_2d_safe_spec (__xal_var_i : Int) (__xal_var_j : Int) (__xal_var_dim0 : Int) (__xal_var_dim1 : Int) (__xal_var_s0 : Int) (__xal_var_s1 : Int) (__xal_var_buf_45_len : Int) (_h_req0 : (((((((((__xal_var_i ≥ 0 ∧ __xal_var_i < __xal_var_dim0) ∧ __xal_var_j ≥ 0) ∧ __xal_var_j < __xal_var_dim1) ∧ __xal_var_s0 ≥ 0) ∧ __xal_var_s1 ≥ 0) ∧ __xal_var_buf_45_len > 0) ∧ (__xal_var_i * __xal_var_s0) ≥ 0) ∧ (__xal_var_j * __xal_var_s1) ≥ 0) ∧ ((__xal_var_i * __xal_var_s0) + (__xal_var_j * __xal_var_s1)) < __xal_var_buf_45_len)) :
    let __xal_result := ml_shape_flat_offset_2d_safe_typed __xal_var_i __xal_var_j __xal_var_dim0 __xal_var_dim1 __xal_var_s0 __xal_var_s1 __xal_var_buf_45_len _h_req0
    (__xal_result ≥ 0 ∧ __xal_result < __xal_var_buf_45_len) := by
  (try unfold ml_shape_flat_offset_2d_safe_typed at *); 
    first
    | rfl
    | omega
    | (simp only [aFxWrap, aFxModVal, aFxHalf] at *; omega)
    | (simp only [aFxWrap, aFxModVal, aFxHalf]; decide)
    | grind (splits := 32)
    | grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]
    | (dsimp only; grind [aFxWrap_of_bounds, aFxWrap_aFxMulInt, aFxWrap_aFxAddInt, aFxWrap_aFxSubInt, aFxWrap_aFxDivInt, aFxAddInt, aFxSubInt, aFxMulInt_of_small])
    | ((repeat (first | rfl | omega | apply And.intro | (split <;> try dsimp only) | simp_all | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega) | decide | grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]));
       all_goals (try omega); all_goals (try (simp_all; omega)); all_goals (try decide); all_goals (try grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]))
#print axioms ml_shape_flat_offset_2d_safe_spec

/-- Alien type: (i : Int) -> (j : Int) -> (k : Int) -> (dim0 : Int) -> (dim1 : Int) -> (dim2 : Int) -> (s0 : Int) -> (s1 : Int) -> (s2 : Int) -> (buf_len : Int) -> Int -/
def ml_shape_flat_offset_3d_safe (__xal_var_i : AVal) (__xal_var_j : AVal) (__xal_var_k : AVal) (__xal_var_dim0 : AVal) (__xal_var_dim1 : AVal) (__xal_var_dim2 : AVal) (__xal_var_s0 : AVal) (__xal_var_s1 : AVal) (__xal_var_s2 : AVal) (__xal_var_buf_45_len : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_i) (aGuard (aIn61 __xal_var_j) (aGuard (aIn61 __xal_var_k) (aGuard (aIn61 __xal_var_dim0) (aGuard (aIn61 __xal_var_dim1) (aGuard (aIn61 __xal_var_dim2) (aGuard (aIn61 __xal_var_s0) (aGuard (aIn61 __xal_var_s1) (aGuard (aIn61 __xal_var_s2) (aGuard (aIn61 __xal_var_buf_45_len) (aRet61 (aAdd (aAdd (aMul __xal_var_i __xal_var_s0) (aMul __xal_var_j __xal_var_s1)) (aMul __xal_var_k __xal_var_s2)))))))))))))

def ml_shape_flat_offset_3d_safe_int (__xal_var_i : Int) (__xal_var_j : Int) (__xal_var_k : Int) (__xal_var_dim0 : Int) (__xal_var_dim1 : Int) (__xal_var_dim2 : Int) (__xal_var_s0 : Int) (__xal_var_s1 : Int) (__xal_var_s2 : Int) (__xal_var_buf_45_len : Int) : Int :=
  (((__xal_var_i * __xal_var_s0) + (__xal_var_j * __xal_var_s1)) + (__xal_var_k * __xal_var_s2))

@[simp] def ml_shape_flat_offset_3d_safe_typed (__xal_var_i : Int) (__xal_var_j : Int) (__xal_var_k : Int) (__xal_var_dim0 : Int) (__xal_var_dim1 : Int) (__xal_var_dim2 : Int) (__xal_var_s0 : Int) (__xal_var_s1 : Int) (__xal_var_s2 : Int) (__xal_var_buf_45_len : Int) (_h_req0 : (((((((((((((__xal_var_i ≥ 0 ∧ __xal_var_i < __xal_var_dim0) ∧ __xal_var_j ≥ 0) ∧ __xal_var_j < __xal_var_dim1) ∧ __xal_var_k ≥ 0) ∧ __xal_var_k < __xal_var_dim2) ∧ __xal_var_s0 ≥ 0) ∧ __xal_var_s1 ≥ 0) ∧ __xal_var_s2 ≥ 0) ∧ __xal_var_buf_45_len > 0) ∧ (__xal_var_i * __xal_var_s0) ≥ 0) ∧ (__xal_var_j * __xal_var_s1) ≥ 0) ∧ (__xal_var_k * __xal_var_s2) ≥ 0) ∧ (((__xal_var_i * __xal_var_s0) + (__xal_var_j * __xal_var_s1)) + (__xal_var_k * __xal_var_s2)) < __xal_var_buf_45_len) := by first | rfl | decide | omega | (simp_all; done) | (simp_all; omega) | (grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]) | (simp_all [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)) : Int :=
  (((__xal_var_i * __xal_var_s0) + (__xal_var_j * __xal_var_s1)) + (__xal_var_k * __xal_var_s2))

set_option linter.unusedSimpArgs false in
theorem ml_shape_flat_offset_3d_safe_spec (__xal_var_i : Int) (__xal_var_j : Int) (__xal_var_k : Int) (__xal_var_dim0 : Int) (__xal_var_dim1 : Int) (__xal_var_dim2 : Int) (__xal_var_s0 : Int) (__xal_var_s1 : Int) (__xal_var_s2 : Int) (__xal_var_buf_45_len : Int) (_h_req0 : (((((((((((((__xal_var_i ≥ 0 ∧ __xal_var_i < __xal_var_dim0) ∧ __xal_var_j ≥ 0) ∧ __xal_var_j < __xal_var_dim1) ∧ __xal_var_k ≥ 0) ∧ __xal_var_k < __xal_var_dim2) ∧ __xal_var_s0 ≥ 0) ∧ __xal_var_s1 ≥ 0) ∧ __xal_var_s2 ≥ 0) ∧ __xal_var_buf_45_len > 0) ∧ (__xal_var_i * __xal_var_s0) ≥ 0) ∧ (__xal_var_j * __xal_var_s1) ≥ 0) ∧ (__xal_var_k * __xal_var_s2) ≥ 0) ∧ (((__xal_var_i * __xal_var_s0) + (__xal_var_j * __xal_var_s1)) + (__xal_var_k * __xal_var_s2)) < __xal_var_buf_45_len)) :
    let __xal_result := ml_shape_flat_offset_3d_safe_typed __xal_var_i __xal_var_j __xal_var_k __xal_var_dim0 __xal_var_dim1 __xal_var_dim2 __xal_var_s0 __xal_var_s1 __xal_var_s2 __xal_var_buf_45_len _h_req0
    (__xal_result ≥ 0 ∧ __xal_result < __xal_var_buf_45_len) := by
  (try unfold ml_shape_flat_offset_3d_safe_typed at *); 
    first
    | rfl
    | omega
    | (simp only [aFxWrap, aFxModVal, aFxHalf] at *; omega)
    | (simp only [aFxWrap, aFxModVal, aFxHalf]; decide)
    | grind (splits := 32)
    | grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]
    | (dsimp only; grind [aFxWrap_of_bounds, aFxWrap_aFxMulInt, aFxWrap_aFxAddInt, aFxWrap_aFxSubInt, aFxWrap_aFxDivInt, aFxAddInt, aFxSubInt, aFxMulInt_of_small])
    | ((repeat (first | rfl | omega | apply And.intro | (split <;> try dsimp only) | simp_all | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega) | decide | grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]));
       all_goals (try omega); all_goals (try (simp_all; omega)); all_goals (try decide); all_goals (try grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]))
#print axioms ml_shape_flat_offset_3d_safe_spec

/-- Alien type: (x : AVal) -> (xs : List AVal) -> List AVal -/
def ml_shape_push_se (__xal_var_x : AVal) (__xal_var_xs : AVal) : AVal :=
  (aGuardUnion ((aIsUnion [aIsList, aIn61]) __xal_var_x) __xal_var_x (aGuardTy (aIsList __xal_var_xs) __xal_var_xs (let __xal_ret := (aCons __xal_var_x __xal_var_xs); (aGuardTy (aIsList __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (xs : List Int) -> AVal -/
def ml_shape_se_ints (__xal_var_xs : AVal) : AVal :=
  (aGuardTy (aIsList __xal_var_xs) __xal_var_xs (let __xal_ret := __xal_var_xs; (aGuardUnion ((aIsUnion [aIsList, aIn61]) __xal_ret) __xal_ret __xal_ret)))

def ml_shape_se_ints_int (__xal_var_xs : Int) : Int :=
  __xal_var_xs

/-- Alien type: (n : Int) -> AVal -/
def ml_shape_se_i64 (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (let __xal_ret := __xal_var_n; (aGuardUnion ((aIsUnion [aIsList, aIn61]) __xal_ret) __xal_ret __xal_ret)))

def ml_shape_se_i64_int (__xal_var_n : Int) : Int :=
  __xal_var_n

/-- Alien type: (axis : Int) -> (rank : Int) -> Int -/
def ml_shape_normalize_shape_axis (__xal_var_axis : AVal) (__xal_var_rank : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_axis) (aGuard (aIn61 __xal_var_rank) (aRet61 (if aTruth (aLt __xal_var_axis (AVal.int 0)) then (aAdd __xal_var_axis __xal_var_rank) else __xal_var_axis))))

def ml_shape_normalize_shape_axis_int (__xal_var_axis : Int) (__xal_var_rank : Int) : Int :=
  (if __xal_var_axis < 0 then (__xal_var_axis + __xal_var_rank) else __xal_var_axis)

@[simp] def ml_shape_normalize_shape_axis_typed (__xal_var_axis : Int) (__xal_var_rank : Int) : Int :=
  (if _h : __xal_var_axis < 0 then (__xal_var_axis + __xal_var_rank) else __xal_var_axis)

/-- Alien type: (d : Int) -> (s : Int) -> (exp : Int) -> Int -/
def ml_shape_fast_contig_step (__xal_var_d : AVal) (__xal_var_s : AVal) (__xal_var_exp : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_d) (aGuard (aIn61 __xal_var_s) (aGuard (aIn61 __xal_var_exp) (aRet61 (if aTruth (aFxLt __xal_var_exp (AVal.int 0)) then __xal_var_exp else (if aTruth (aFxLe __xal_var_d (AVal.int 1)) then __xal_var_exp else (if aTruth (aFxEq __xal_var_s __xal_var_exp) then (if aTruth (if aTruth (aFxLt __xal_var_exp (AVal.int 1073741824)) then (aFxLt __xal_var_d (AVal.int 1073741824)) else AVal.nil) then (aFxMul __xal_var_exp __xal_var_d) else (AVal.int (-2))) else (AVal.int (-1)))))))))

@[simp] def ml_shape_fast_contig_step_typed (__xal_var_d : Int) (__xal_var_s : Int) (__xal_var_exp : Int) : Int :=
  (if _h : (aFxWrap __xal_var_exp) < (aFxWrap 0) then __xal_var_exp else (if _h : (aFxWrap __xal_var_d) <= (aFxWrap 1) then __xal_var_exp else (if _h : (aFxWrap __xal_var_s) = (aFxWrap __xal_var_exp) then (if _h : ((decide ((aFxWrap __xal_var_exp) < (aFxWrap 1073741824))) && (decide ((aFxWrap __xal_var_d) < (aFxWrap 1073741824)))) then (aFxMulInt __xal_var_exp __xal_var_d) else (-2)) else (-1))))

mutual
/-- Alien type: (xs : List Int) -> (acc : List Int) -> List Int -/
def ml_shape_rev_ints (fuel : Nat) (__xal_var_xs : AVal) (__xal_var_acc : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_xs) __xal_var_xs (aGuardTy (aIsList __xal_var_acc) __xal_var_acc (let __xal_ret := (if aTruth (aNull __xal_var_xs) then __xal_var_acc else (ml_shape_rev_ints fuel (aCdr __xal_var_xs) (aCons (aCar __xal_var_xs) __xal_var_acc))); (aGuardTy (aIsList __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (xs : List Int) -> (ys : List Int) -> List Int -/
def ml_shape_append_ints (fuel : Nat) (__xal_var_xs : AVal) (__xal_var_ys : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_xs) __xal_var_xs (aGuardTy (aIsList __xal_var_ys) __xal_var_ys (let __xal_ret := (if aTruth (aNull __xal_var_xs) then __xal_var_ys else (aCons (aCar __xal_var_xs) (ml_shape_append_ints fuel (aCdr __xal_var_xs) __xal_var_ys))); (aGuardTy (aIsList __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (xs : List Int) -> (idx : Int) -> Int -/
def ml_shape_nth_int (fuel : Nat) (__xal_var_xs : AVal) (__xal_var_idx : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_xs) __xal_var_xs (aGuard (aIn61 __xal_var_idx) (aRet61 (if aTruth (aNull __xal_var_xs) then (AVal.int 0) else (if aTruth (aNumEq __xal_var_idx (AVal.int 0)) then (aCar __xal_var_xs) else (ml_shape_nth_int fuel (aCdr __xal_var_xs) (aSub __xal_var_idx (AVal.int 1))))))))

/-- Alien type: (xs : List Int) -> (idx : Int) -> (val : Int) -> List Int -/
def ml_shape_set_nth_int (fuel : Nat) (__xal_var_xs : AVal) (__xal_var_idx : AVal) (__xal_var_val : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_xs) __xal_var_xs (aGuard (aIn61 __xal_var_idx) (aGuard (aIn61 __xal_var_val) (let __xal_ret := (if aTruth (aNull __xal_var_xs) then AVal.nil else (if aTruth (aNumEq __xal_var_idx (AVal.int 0)) then (aCons __xal_var_val (aCdr __xal_var_xs)) else (aCons (aCar __xal_var_xs) (ml_shape_set_nth_int fuel (aCdr __xal_var_xs) (aSub __xal_var_idx (AVal.int 1)) __xal_var_val)))); (aGuardTy (aIsList __xal_ret) __xal_ret __xal_ret)))))

/-- Alien type: (xs : List Int) -> (idx : Int) -> List Int -/
def ml_shape_remove_nth_int (fuel : Nat) (__xal_var_xs : AVal) (__xal_var_idx : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_xs) __xal_var_xs (aGuard (aIn61 __xal_var_idx) (let __xal_ret := (if aTruth (aNull __xal_var_xs) then AVal.nil else (if aTruth (aNumEq __xal_var_idx (AVal.int 0)) then (aCdr __xal_var_xs) else (aCons (aCar __xal_var_xs) (ml_shape_remove_nth_int fuel (aCdr __xal_var_xs) (aSub __xal_var_idx (AVal.int 1)))))); (aGuardTy (aIsList __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (xs : List Int) -> (n : Int) -> List Int -/
def ml_shape_take_ints (fuel : Nat) (__xal_var_xs : AVal) (__xal_var_n : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_xs) __xal_var_xs (aGuard (aIn61 __xal_var_n) (let __xal_ret := (if aTruth (let __xal_or := (aLe __xal_var_n (AVal.int 0)); if aTruth __xal_or then __xal_or else (aNull __xal_var_xs)) then AVal.nil else (aCons (aCar __xal_var_xs) (ml_shape_take_ints fuel (aCdr __xal_var_xs) (aSub __xal_var_n (AVal.int 1))))); (aGuardTy (aIsList __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (xs : List Int) -> (n : Int) -> List Int -/
def ml_shape_drop_ints (fuel : Nat) (__xal_var_xs : AVal) (__xal_var_n : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_xs) __xal_var_xs (aGuard (aIn61 __xal_var_n) (let __xal_ret := (if aTruth (let __xal_or := (aLe __xal_var_n (AVal.int 0)); if aTruth __xal_or then __xal_or else (aNull __xal_var_xs)) then __xal_var_xs else (ml_shape_drop_ints fuel (aCdr __xal_var_xs) (aSub __xal_var_n (AVal.int 1)))); (aGuardTy (aIsList __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (xs : List Int) -> (prod : Int) -> Bool -/
def ml_shape_shape_valid_loop (fuel : Nat) (__xal_var_xs : AVal) (__xal_var_prod : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_xs) __xal_var_xs (aGuard (aIn61 __xal_var_prod) (if aTruth (aNull __xal_var_xs) then aTrue else (let __xal_var_d := (aCar __xal_var_xs); (if aTruth (let __xal_or := (aLt __xal_var_d (AVal.int 0)); if aTruth __xal_or then __xal_or else (aGt __xal_var_d (AVal.int 1125899906842623))) then AVal.nil else (if aTruth (aNumEq __xal_var_d (AVal.int 0)) then (ml_shape_shape_valid_loop fuel (aCdr __xal_var_xs) __xal_var_prod) else (let __xal_var_next := (ml_shape_bounded_dim_prod __xal_var_prod __xal_var_d); (if aTruth (aNumEq __xal_var_next (AVal.int 0)) then AVal.nil else (ml_shape_shape_valid_loop fuel (aCdr __xal_var_xs) __xal_var_next)))))))))

/-- Alien type: (shape : List Int) -> Bool -/
def ml_shape_shape_valid_p (fuel : Nat) (__xal_var_shape : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_shape) __xal_var_shape (ml_shape_shape_valid_loop fuel __xal_var_shape (AVal.int 1)))

/-- Alien type: (xs : List Int) -> (acc : Int) -> Int -/
def ml_shape_shape_numel_loop (fuel : Nat) (__xal_var_xs : AVal) (__xal_var_acc : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_xs) __xal_var_xs (aGuard (aIn61 __xal_var_acc) (aRet61 (if aTruth (aNull __xal_var_xs) then __xal_var_acc else (ml_shape_shape_numel_loop fuel (aCdr __xal_var_xs) (aMul __xal_var_acc (aCar __xal_var_xs)))))))

/-- Alien type: (shape : List Int) -> Int -/
def ml_shape_shape_numel (fuel : Nat) (__xal_var_shape : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_shape) __xal_var_shape (aRet61 (ml_shape_shape_numel_loop fuel __xal_var_shape (AVal.int 1))))

/-- Alien type: (rev_shape : List Int) -> (acc_stride : Int) -> (out : List Int) -> List Int -/
def ml_shape_contiguous_strides_rev (fuel : Nat) (__xal_var_rev_45_shape : AVal) (__xal_var_acc_45_stride : AVal) (__xal_var_out : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_rev_45_shape) __xal_var_rev_45_shape (aGuard (aIn61 __xal_var_acc_45_stride) (aGuardTy (aIsList __xal_var_out) __xal_var_out (let __xal_ret := (if aTruth (aNull __xal_var_rev_45_shape) then __xal_var_out else (let __xal_var_d := (aCar __xal_var_rev_45_shape); (ml_shape_contiguous_strides_rev fuel (aCdr __xal_var_rev_45_shape) (aMul __xal_var_acc_45_stride __xal_var_d) (aCons __xal_var_acc_45_stride __xal_var_out)))); (aGuardTy (aIsList __xal_ret) __xal_ret __xal_ret)))))

/-- Alien type: (xs : List Int) -> Bool -/
def ml_shape_shape_has_zero_dim_p (fuel : Nat) (__xal_var_xs : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_xs) __xal_var_xs (if aTruth (aNull __xal_var_xs) then AVal.nil else (if aTruth (aNumEq (aCar __xal_var_xs) (AVal.int 0)) then aTrue else (ml_shape_shape_has_zero_dim_p fuel (aCdr __xal_var_xs)))))

/-- Alien type: (rev_shape : List Int) -> (rev_strides : List Int) -> (expected : Int) -> Bool -/
def ml_shape_is_contiguous_rev (fuel : Nat) (__xal_var_rev_45_shape : AVal) (__xal_var_rev_45_strides : AVal) (__xal_var_expected : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_rev_45_shape) __xal_var_rev_45_shape (aGuardTy (aIsList __xal_var_rev_45_strides) __xal_var_rev_45_strides (aGuardTy (aIsInt __xal_var_expected) __xal_var_expected (if aTruth (aNull __xal_var_rev_45_shape) then aTrue else ((fun __xal_var_d __xal_var_s => (if aTruth (aLe __xal_var_d (AVal.int 1)) then (ml_shape_is_contiguous_rev fuel (aCdr __xal_var_rev_45_shape) (aCdr __xal_var_rev_45_strides) __xal_var_expected) else (if aTruth (aNumEq __xal_var_s __xal_var_expected) then (ml_shape_is_contiguous_rev fuel (aCdr __xal_var_rev_45_shape) (aCdr __xal_var_rev_45_strides) (aMul __xal_var_expected __xal_var_d)) else AVal.nil))) (aCar __xal_var_rev_45_shape) (aCar __xal_var_rev_45_strides))))))

/-- Alien type: (r : AVal) -> (tag : List UInt8) -> AVal -/
def ml_shape_int_res_id (fuel : Nat) (__xal_var_r : AVal) (__xal_var_tag : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsPair __xal_var_r) __xal_var_r (aGuardTy (aIsStr __xal_var_tag) __xal_var_tag (let __xal_ret := (if aTruth (aFxLt (aLen __xal_var_tag) (AVal.int 0)) then (ml_shape_int_res_id fuel __xal_var_r __xal_var_tag) else __xal_var_r); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (r : AVal) -> (tag : List UInt8) -> AVal -/
def ml_shape_info_res_id (fuel : Nat) (__xal_var_r : AVal) (__xal_var_tag : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsPair __xal_var_r) __xal_var_r (aGuardTy (aIsStr __xal_var_tag) __xal_var_tag (let __xal_ret := (if aTruth (aFxLt (aLen __xal_var_tag) (AVal.int 0)) then (ml_shape_info_res_id fuel __xal_var_r __xal_var_tag) else __xal_var_r); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (r : AVal) -> (tag : List UInt8) -> AVal -/
def ml_shape_scan_res_id (fuel : Nat) (__xal_var_r : AVal) (__xal_var_tag : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsPair __xal_var_r) __xal_var_r (aGuardTy (aIsStr __xal_var_tag) __xal_var_tag (let __xal_ret := (if aTruth (aFxLt (aLen __xal_var_tag) (AVal.int 0)) then (ml_shape_scan_res_id fuel __xal_var_r __xal_var_tag) else __xal_var_r); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (xs : List Int) -> AVal -/
def ml_shape_ok_ints (fuel : Nat) (__xal_var_xs : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_xs) __xal_var_xs (let __xal_ret := (let __xal_var_v := __xal_var_xs; (ml_shape_int_res_id fuel (aCons (AVal.sym "ok") __xal_var_v) (AVal.str ([] : List UInt8)))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: (msg : List UInt8) -> AVal -/
def ml_shape_err_ints (fuel : Nat) (__xal_var_msg : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsStr __xal_var_msg) __xal_var_msg (let __xal_ret := (let __xal_var_v := __xal_var_msg; (ml_shape_int_res_id fuel (aCons (AVal.sym "err") __xal_var_v) (AVal.str ([] : List UInt8)))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: (xs : List AVal) -> AVal -/
def ml_shape_ok_shape_info (fuel : Nat) (__xal_var_xs : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_xs) __xal_var_xs (let __xal_ret := (let __xal_var_v := __xal_var_xs; (ml_shape_info_res_id fuel (aCons (AVal.sym "ok") __xal_var_v) (AVal.str ([] : List UInt8)))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: (shape : List Int) -> (strides : List Int) -> AVal -/
def ml_shape_ok_view_info (fuel : Nat) (__xal_var_shape : AVal) (__xal_var_strides : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_shape) __xal_var_shape (aGuardTy (aIsList __xal_var_strides) __xal_var_strides (let __xal_ret := (ml_shape_ok_shape_info fuel (ml_shape_push_se (ml_shape_se_ints __xal_var_shape) (ml_shape_push_se (ml_shape_se_ints __xal_var_strides) AVal.nil))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (msg : List UInt8) -> AVal -/
def ml_shape_err_shape_info (fuel : Nat) (__xal_var_msg : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsStr __xal_var_msg) __xal_var_msg (let __xal_ret := (let __xal_var_v := __xal_var_msg; (ml_shape_info_res_id fuel (aCons (AVal.sym "err") __xal_var_v) (AVal.str ([] : List UInt8)))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: (p : AVal) -> AVal -/
def ml_shape_ok_scan (fuel : Nat) (__xal_var_p : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsPair __xal_var_p) __xal_var_p (let __xal_ret := (let __xal_var_v := __xal_var_p; (ml_shape_scan_res_id fuel (aCons (AVal.sym "ok") __xal_var_v) (AVal.str ([] : List UInt8)))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: (msg : List UInt8) -> AVal -/
def ml_shape_err_scan (fuel : Nat) (__xal_var_msg : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsStr __xal_var_msg) __xal_var_msg (let __xal_ret := (let __xal_var_v := __xal_var_msg; (ml_shape_scan_res_id fuel (aCons (AVal.sym "err") __xal_var_v) (AVal.str ([] : List UInt8)))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: (ra : List Int) -> (rb : List Int) -> (acc : List Int) -> AVal -/
def ml_shape_broadcast_rev (fuel : Nat) (__xal_var_ra : AVal) (__xal_var_rb : AVal) (__xal_var_acc : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_ra) __xal_var_ra (aGuardTy (aIsList __xal_var_rb) __xal_var_rb (aGuardTy (aIsList __xal_var_acc) __xal_var_acc (let __xal_ret := (if aTruth (if aTruth (aNull __xal_var_ra) then (aNull __xal_var_rb) else AVal.nil) then (ml_shape_ok_ints fuel __xal_var_acc) else (if aTruth (aNull __xal_var_ra) then (ml_shape_broadcast_rev fuel __xal_var_ra (aCdr __xal_var_rb) (aCons (aCar __xal_var_rb) __xal_var_acc)) else (if aTruth (aNull __xal_var_rb) then (ml_shape_broadcast_rev fuel (aCdr __xal_var_ra) __xal_var_rb (aCons (aCar __xal_var_ra) __xal_var_acc)) else ((fun __xal_var_da __xal_var_db => (if aTruth (let __xal_or := (aLt __xal_var_da (AVal.int 0)); if aTruth __xal_or then __xal_or else (aLt __xal_var_db (AVal.int 0))) then (ml_shape_err_ints fuel (AVal.str ([98, 114, 111, 97, 100, 99, 97, 115, 116, 58, 32, 110, 101, 103, 97, 116, 105, 118, 101, 32, 100, 105, 109, 101, 110, 115, 105, 111, 110] : List UInt8))) else (if aTruth (aNumEq __xal_var_da __xal_var_db) then (ml_shape_broadcast_rev fuel (aCdr __xal_var_ra) (aCdr __xal_var_rb) (aCons __xal_var_da __xal_var_acc)) else (if aTruth (aNumEq __xal_var_da (AVal.int 1)) then (ml_shape_broadcast_rev fuel (aCdr __xal_var_ra) (aCdr __xal_var_rb) (aCons __xal_var_db __xal_var_acc)) else (if aTruth (aNumEq __xal_var_db (AVal.int 1)) then (ml_shape_broadcast_rev fuel (aCdr __xal_var_ra) (aCdr __xal_var_rb) (aCons __xal_var_da __xal_var_acc)) else (ml_shape_err_ints fuel (AVal.str ([98, 114, 111, 97, 100, 99, 97, 115, 116, 58, 32, 105, 110, 99, 111, 109, 112, 97, 116, 105, 98, 108, 101, 32, 100, 105, 109, 101, 110, 115, 105, 111, 110, 115] : List UInt8)))))))) (aCar __xal_var_ra) (aCar __xal_var_rb))))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret)))))

/-- Alien type: (a : List Int) -> (b : List Int) -> AVal -/
def ml_shape_shape_broadcast (fuel : Nat) (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_a) __xal_var_a (aGuardTy (aIsList __xal_var_b) __xal_var_b (let __xal_ret := (if aTruth (let __xal_or := (aNot (ml_shape_shape_valid_p fuel __xal_var_a)); if aTruth __xal_or then __xal_or else (aNot (ml_shape_shape_valid_p fuel __xal_var_b))) then (ml_shape_err_ints fuel (AVal.str ([98, 114, 111, 97, 100, 99, 97, 115, 116, 58, 32, 105, 110, 118, 97, 108, 105, 100, 32, 105, 110, 112, 117, 116, 32, 115, 104, 97, 112, 101] : List UInt8))) else (let __xal_var_res := (ml_shape_broadcast_rev fuel (ml_shape_rev_ints fuel __xal_var_a AVal.nil) (ml_shape_rev_ints fuel __xal_var_b AVal.nil) AVal.nil); (let __xal_var_val := (aCdr __xal_var_res); (if aTruth (aEq (aCar __xal_var_res) (AVal.sym "err")) then __xal_var_res else (if aTruth (if aTruth (aNot (aStrP __xal_var_val)) then (ml_shape_shape_valid_p fuel __xal_var_val) else AVal.nil) then __xal_var_res else (ml_shape_err_ints fuel (AVal.str ([98, 114, 111, 97, 100, 99, 97, 115, 116, 58, 32, 111, 117, 116, 112, 117, 116, 32, 115, 104, 97, 112, 101, 32, 111, 118, 101, 114, 102, 108, 111, 119] : List UInt8)))))))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (rs : List Int) -> (rst : List Int) -> (rt : List Int) -> (acc : List Int) -> AVal -/
def ml_shape_broadcast_strides_rev (fuel : Nat) (__xal_var_rs : AVal) (__xal_var_rst : AVal) (__xal_var_rt : AVal) (__xal_var_acc : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_rs) __xal_var_rs (aGuardTy (aIsList __xal_var_rst) __xal_var_rst (aGuardTy (aIsList __xal_var_rt) __xal_var_rt (aGuardTy (aIsList __xal_var_acc) __xal_var_acc (let __xal_ret := (if aTruth (aNull __xal_var_rt) then (if aTruth (aNull __xal_var_rs) then (ml_shape_ok_ints fuel __xal_var_acc) else (ml_shape_err_ints fuel (AVal.str ([98, 114, 111, 97, 100, 99, 97, 115, 116, 45, 115, 116, 114, 105, 100, 101, 115, 58, 32, 115, 111, 117, 114, 99, 101, 32, 114, 97, 110, 107, 32, 101, 120, 99, 101, 101, 100, 115, 32, 116, 97, 114, 103, 101, 116, 32, 114, 97, 110, 107] : List UInt8)))) else (if aTruth (aNull __xal_var_rs) then (ml_shape_broadcast_strides_rev fuel __xal_var_rs __xal_var_rst (aCdr __xal_var_rt) (aCons (AVal.int 0) __xal_var_acc)) else ((fun __xal_var_sd __xal_var_ss __xal_var_td => (if aTruth (let __xal_or := (aLt __xal_var_ss (AVal.int 0)); if aTruth __xal_or then __xal_or else (aGt __xal_var_ss (AVal.int 1152921504606846975))) then (ml_shape_err_ints fuel (AVal.str ([98, 114, 111, 97, 100, 99, 97, 115, 116, 45, 115, 116, 114, 105, 100, 101, 115, 58, 32, 105, 110, 118, 97, 108, 105, 100, 32, 115, 116, 114, 105, 100, 101] : List UInt8))) else (if aTruth (aNumEq __xal_var_sd __xal_var_td) then (ml_shape_broadcast_strides_rev fuel (aCdr __xal_var_rs) (aCdr __xal_var_rst) (aCdr __xal_var_rt) (aCons __xal_var_ss __xal_var_acc)) else (if aTruth (aNumEq __xal_var_sd (AVal.int 1)) then (ml_shape_broadcast_strides_rev fuel (aCdr __xal_var_rs) (aCdr __xal_var_rst) (aCdr __xal_var_rt) (aCons (AVal.int 0) __xal_var_acc)) else (ml_shape_err_ints fuel (AVal.str ([98, 114, 111, 97, 100, 99, 97, 115, 116, 45, 115, 116, 114, 105, 100, 101, 115, 58, 32, 105, 110, 99, 111, 109, 112, 97, 116, 105, 98, 108, 101, 32, 100, 105, 109, 101, 110, 115, 105, 111, 110] : List UInt8))))))) (aCar __xal_var_rs) (aCar __xal_var_rst) (aCar __xal_var_rt)))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret))))))

/-- Alien type: (src_shape : List Int) -> (src_strides : List Int) -> (target_shape : List Int) -> AVal -/
def ml_shape_shape_broadcast_strides (fuel : Nat) (__xal_var_src_45_shape : AVal) (__xal_var_src_45_strides : AVal) (__xal_var_target_45_shape : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_src_45_shape) __xal_var_src_45_shape (aGuardTy (aIsList __xal_var_src_45_strides) __xal_var_src_45_strides (aGuardTy (aIsList __xal_var_target_45_shape) __xal_var_target_45_shape (let __xal_ret := (if aTruth (aNot (aNumEq (aLength __xal_var_src_45_shape) (aLength __xal_var_src_45_strides))) then (ml_shape_err_ints fuel (AVal.str ([98, 114, 111, 97, 100, 99, 97, 115, 116, 45, 115, 116, 114, 105, 100, 101, 115, 58, 32, 115, 104, 97, 112, 101, 32, 97, 110, 100, 32, 115, 116, 114, 105, 100, 101, 115, 32, 114, 97, 110, 107, 32, 109, 105, 115, 109, 97, 116, 99, 104] : List UInt8))) else (if aTruth (let __xal_or := (aNot (ml_shape_shape_valid_p fuel __xal_var_src_45_shape)); if aTruth __xal_or then __xal_or else (aNot (ml_shape_shape_valid_p fuel __xal_var_target_45_shape))) then (ml_shape_err_ints fuel (AVal.str ([98, 114, 111, 97, 100, 99, 97, 115, 116, 45, 115, 116, 114, 105, 100, 101, 115, 58, 32, 105, 110, 118, 97, 108, 105, 100, 32, 115, 104, 97, 112, 101] : List UInt8))) else (ml_shape_broadcast_strides_rev fuel (ml_shape_rev_ints fuel __xal_var_src_45_shape AVal.nil) (ml_shape_rev_ints fuel __xal_var_src_45_strides AVal.nil) (ml_shape_rev_ints fuel __xal_var_target_45_shape AVal.nil) AVal.nil))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret)))))

/-- Alien type: (a_shape : List Int) -> (b_shape : List Int) -> (tag : List UInt8) -> AVal -/
def ml_shape_shape_matmul_impl (fuel : Nat) (__xal_var_a_45_shape : AVal) (__xal_var_b_45_shape : AVal) (__xal_var_tag : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_a_45_shape) __xal_var_a_45_shape (aGuardTy (aIsList __xal_var_b_45_shape) __xal_var_b_45_shape (aGuardTy (aIsStr __xal_var_tag) __xal_var_tag (let __xal_ret := (if aTruth (aFxLt (aLen __xal_var_tag) (AVal.int 0)) then (ml_shape_shape_matmul_impl fuel __xal_var_a_45_shape __xal_var_b_45_shape __xal_var_tag) else ((fun __xal_var_ra __xal_var_rb => (if aTruth (let __xal_or := (aLt __xal_var_ra (AVal.int 2)); if aTruth __xal_or then __xal_or else (aLt __xal_var_rb (AVal.int 2))) then (ml_shape_err_shape_info fuel (AVal.str ([109, 97, 116, 109, 117, 108, 58, 32, 105, 110, 112, 117, 116, 115, 32, 109, 117, 115, 116, 32, 104, 97, 118, 101, 32, 114, 97, 110, 107, 32, 62, 61, 32, 50] : List UInt8))) else (if aTruth (let __xal_or := (aNot (ml_shape_shape_valid_p fuel __xal_var_a_45_shape)); if aTruth __xal_or then __xal_or else (aNot (ml_shape_shape_valid_p fuel __xal_var_b_45_shape))) then (ml_shape_err_shape_info fuel (AVal.str ([109, 97, 116, 109, 117, 108, 58, 32, 105, 110, 118, 97, 108, 105, 100, 32, 105, 110, 112, 117, 116, 32, 115, 104, 97, 112, 101] : List UInt8))) else ((fun __xal_var_a_45_batch __xal_var_b_45_batch __xal_var_m __xal_var_ka __xal_var_kb __xal_var_n => (if aTruth (aNot (aNumEq __xal_var_ka __xal_var_kb)) then (ml_shape_err_shape_info fuel (AVal.str ([109, 97, 116, 109, 117, 108, 58, 32, 105, 110, 110, 101, 114, 32, 100, 105, 109, 101, 110, 115, 105, 111, 110, 32, 109, 105, 115, 109, 97, 116, 99, 104] : List UInt8))) else (let __xal_var_br := (ml_shape_shape_broadcast fuel __xal_var_a_45_batch __xal_var_b_45_batch); (let __xal_var_bval := (aCdr __xal_var_br); (if aTruth (let __xal_or := (aEq (aCar __xal_var_br) (AVal.sym "err")); if aTruth __xal_or then __xal_or else (aStrP __xal_var_bval)) then (ml_shape_err_shape_info fuel (if aTruth (aStrP __xal_var_bval) then __xal_var_bval else (AVal.str ([109, 97, 116, 109, 117, 108, 58, 32, 98, 114, 111, 97, 100, 99, 97, 115, 116, 32, 102, 97, 105, 108, 101, 100] : List UInt8)))) else (let __xal_var_out_45_shape := (ml_shape_append_ints fuel __xal_var_bval (aList [__xal_var_m, __xal_var_n])); (if aTruth (ml_shape_shape_valid_p fuel __xal_var_out_45_shape) then (ml_shape_ok_shape_info fuel (ml_shape_push_se (ml_shape_se_ints __xal_var_out_45_shape) (ml_shape_push_se (ml_shape_se_ints __xal_var_bval) (ml_shape_push_se (ml_shape_se_i64 __xal_var_m) (ml_shape_push_se (ml_shape_se_i64 __xal_var_ka) (ml_shape_push_se (ml_shape_se_i64 __xal_var_n) AVal.nil)))))) else (ml_shape_err_shape_info fuel (AVal.str ([109, 97, 116, 109, 117, 108, 58, 32, 111, 117, 116, 112, 117, 116, 32, 115, 104, 97, 112, 101, 32, 111, 118, 101, 114, 102, 108, 111, 119] : List UInt8)))))))))) (ml_shape_take_ints fuel __xal_var_a_45_shape (aSub __xal_var_ra (AVal.int 2))) (ml_shape_take_ints fuel __xal_var_b_45_shape (aSub __xal_var_rb (AVal.int 2))) (ml_shape_nth_int fuel __xal_var_a_45_shape (aSub __xal_var_ra (AVal.int 2))) (ml_shape_nth_int fuel __xal_var_a_45_shape (aSub __xal_var_ra (AVal.int 1))) (ml_shape_nth_int fuel __xal_var_b_45_shape (aSub __xal_var_rb (AVal.int 2))) (ml_shape_nth_int fuel __xal_var_b_45_shape (aSub __xal_var_rb (AVal.int 1))))))) (aLength __xal_var_a_45_shape) (aLength __xal_var_b_45_shape))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret)))))

/-- Alien type: (a_shape : List Int) -> (b_shape : List Int) -> AVal -/
def ml_shape_shape_matmul (fuel : Nat) (__xal_var_a_45_shape : AVal) (__xal_var_b_45_shape : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_a_45_shape) __xal_var_a_45_shape (aGuardTy (aIsList __xal_var_b_45_shape) __xal_var_b_45_shape (let __xal_ret := (ml_shape_shape_matmul_impl fuel __xal_var_a_45_shape __xal_var_b_45_shape (AVal.str ([] : List UInt8))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (shape : List Int) -> (axis : Int) -> (keepdim : Bool) -> (tag : List UInt8) -> AVal -/
def ml_shape_shape_reduce_impl (fuel : Nat) (__xal_var_shape : AVal) (__xal_var_axis : AVal) (__xal_var_keepdim : AVal) (__xal_var_tag : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_shape) __xal_var_shape (aGuard (aIn61 __xal_var_axis) (aGuardTy (aIsStr __xal_var_tag) __xal_var_tag (let __xal_ret := (if aTruth (aFxLt (aLen __xal_var_tag) (AVal.int 0)) then (ml_shape_shape_reduce_impl fuel __xal_var_shape __xal_var_axis __xal_var_keepdim __xal_var_tag) else (let __xal_var_rank := (aLength __xal_var_shape); (if aTruth (aNumEq __xal_var_rank (AVal.int 0)) then (ml_shape_err_shape_info fuel (AVal.str ([114, 101, 100, 117, 99, 101, 58, 32, 99, 97, 110, 110, 111, 116, 32, 114, 101, 100, 117, 99, 101, 32, 114, 97, 110, 107, 45, 48, 32, 115, 104, 97, 112, 101, 32, 97, 108, 111, 110, 103, 32, 97, 120, 105, 115] : List UInt8))) else (if aTruth (aNot (ml_shape_shape_valid_p fuel __xal_var_shape)) then (ml_shape_err_shape_info fuel (AVal.str ([114, 101, 100, 117, 99, 101, 58, 32, 105, 110, 118, 97, 108, 105, 100, 32, 105, 110, 112, 117, 116, 32, 115, 104, 97, 112, 101] : List UInt8))) else (let __xal_var_norm_45_axis := (ml_shape_normalize_shape_axis __xal_var_axis __xal_var_rank); (if aTruth (let __xal_or := (aLt __xal_var_norm_45_axis (AVal.int 0)); if aTruth __xal_or then __xal_or else (aGe __xal_var_norm_45_axis __xal_var_rank)) then (ml_shape_err_shape_info fuel (AVal.str ([114, 101, 100, 117, 99, 101, 58, 32, 97, 120, 105, 115, 32, 111, 117, 116, 32, 111, 102, 32, 114, 97, 110, 103, 101] : List UInt8))) else (let __xal_var_outer := (ml_shape_shape_numel fuel (ml_shape_take_ints fuel __xal_var_shape __xal_var_norm_45_axis)); (let __xal_var_axis_45_len := (ml_shape_nth_int fuel __xal_var_shape __xal_var_norm_45_axis); (let __xal_var_inner := (ml_shape_shape_numel fuel (ml_shape_drop_ints fuel __xal_var_shape (aAdd __xal_var_norm_45_axis (AVal.int 1)))); (let __xal_var_out_45_shape := (if aTruth __xal_var_keepdim then (ml_shape_set_nth_int fuel __xal_var_shape __xal_var_norm_45_axis (AVal.int 1)) else (ml_shape_remove_nth_int fuel __xal_var_shape __xal_var_norm_45_axis)); (ml_shape_ok_shape_info fuel (ml_shape_push_se (ml_shape_se_ints __xal_var_out_45_shape) (ml_shape_push_se (ml_shape_se_i64 __xal_var_norm_45_axis) (ml_shape_push_se (ml_shape_se_i64 __xal_var_outer) (ml_shape_push_se (ml_shape_se_i64 __xal_var_axis_45_len) (ml_shape_push_se (ml_shape_se_i64 __xal_var_inner) AVal.nil)))))))))))))))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret)))))

/-- Alien type: (shape : List Int) -> (strides : List Int) -> (d0 : Int) -> (d1 : Int) -> (tag : List UInt8) -> AVal -/
def ml_shape_shape_transpose_impl (fuel : Nat) (__xal_var_shape : AVal) (__xal_var_strides : AVal) (__xal_var_d0 : AVal) (__xal_var_d1 : AVal) (__xal_var_tag : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_shape) __xal_var_shape (aGuardTy (aIsList __xal_var_strides) __xal_var_strides (aGuard (aIn61 __xal_var_d0) (aGuard (aIn61 __xal_var_d1) (aGuardTy (aIsStr __xal_var_tag) __xal_var_tag (let __xal_ret := (if aTruth (aFxLt (aLen __xal_var_tag) (AVal.int 0)) then (ml_shape_shape_transpose_impl fuel __xal_var_shape __xal_var_strides __xal_var_d0 __xal_var_d1 __xal_var_tag) else (let __xal_var_rank := (aLength __xal_var_shape); (if aTruth (aNot (aNumEq __xal_var_rank (aLength __xal_var_strides))) then (ml_shape_err_shape_info fuel (AVal.str ([116, 114, 97, 110, 115, 112, 111, 115, 101, 58, 32, 115, 104, 97, 112, 101, 32, 97, 110, 100, 32, 115, 116, 114, 105, 100, 101, 115, 32, 114, 97, 110, 107, 32, 109, 105, 115, 109, 97, 116, 99, 104] : List UInt8))) else ((fun __xal_var_a0 __xal_var_a1 => (if aTruth (let __xal_or := (aLt __xal_var_a0 (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aGe __xal_var_a0 __xal_var_rank); if aTruth __xal_or then __xal_or else (let __xal_or := (aLt __xal_var_a1 (AVal.int 0)); if aTruth __xal_or then __xal_or else (aGe __xal_var_a1 __xal_var_rank)))) then (ml_shape_err_shape_info fuel (AVal.str ([116, 114, 97, 110, 115, 112, 111, 115, 101, 58, 32, 97, 120, 105, 115, 32, 111, 117, 116, 32, 111, 102, 32, 114, 97, 110, 103, 101] : List UInt8))) else (let __xal_var_s0 := (ml_shape_nth_int fuel __xal_var_shape __xal_var_a0); (let __xal_var_s1 := (ml_shape_nth_int fuel __xal_var_shape __xal_var_a1); (let __xal_var_st0 := (ml_shape_nth_int fuel __xal_var_strides __xal_var_a0); (let __xal_var_st1 := (ml_shape_nth_int fuel __xal_var_strides __xal_var_a1); (let __xal_var_ns := (ml_shape_set_nth_int fuel (ml_shape_set_nth_int fuel __xal_var_shape __xal_var_a0 __xal_var_s1) __xal_var_a1 __xal_var_s0); (let __xal_var_nst := (ml_shape_set_nth_int fuel (ml_shape_set_nth_int fuel __xal_var_strides __xal_var_a0 __xal_var_st1) __xal_var_a1 __xal_var_st0); (ml_shape_ok_view_info fuel __xal_var_ns __xal_var_nst))))))))) (ml_shape_normalize_shape_axis __xal_var_d0 __xal_var_rank) (ml_shape_normalize_shape_axis __xal_var_d1 __xal_var_rank))))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret)))))))

/-- Alien type: (shape : List Int) -> (strides : List Int) -> (offset : Int) -> (axis : Int) -> (start : Int) -> (end_v : Int) -> (tag : List UInt8) -> AVal -/
def ml_shape_shape_slice_impl (fuel : Nat) (__xal_var_shape : AVal) (__xal_var_strides : AVal) (__xal_var_offset : AVal) (__xal_var_axis : AVal) (__xal_var_start : AVal) (__xal_var_end : AVal) (__xal_var_tag : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_shape) __xal_var_shape (aGuardTy (aIsList __xal_var_strides) __xal_var_strides (aGuard (aIn61 __xal_var_offset) (aGuard (aIn61 __xal_var_axis) (aGuard (aIn61 __xal_var_start) (aGuard (aIn61 __xal_var_end) (aGuardTy (aIsStr __xal_var_tag) __xal_var_tag (let __xal_ret := (if aTruth (aFxLt (aLen __xal_var_tag) (AVal.int 0)) then (ml_shape_shape_slice_impl fuel __xal_var_shape __xal_var_strides __xal_var_offset __xal_var_axis __xal_var_start __xal_var_end __xal_var_tag) else (let __xal_var_rank := (aLength __xal_var_shape); (if aTruth (aNot (aNumEq __xal_var_rank (aLength __xal_var_strides))) then (ml_shape_err_shape_info fuel (AVal.str ([115, 108, 105, 99, 101, 58, 32, 115, 104, 97, 112, 101, 32, 97, 110, 100, 32, 115, 116, 114, 105, 100, 101, 115, 32, 114, 97, 110, 107, 32, 109, 105, 115, 109, 97, 116, 99, 104] : List UInt8))) else (let __xal_var_norm_45_axis := (ml_shape_normalize_shape_axis __xal_var_axis __xal_var_rank); (if aTruth (let __xal_or := (aLt __xal_var_norm_45_axis (AVal.int 0)); if aTruth __xal_or then __xal_or else (aGe __xal_var_norm_45_axis __xal_var_rank)) then (ml_shape_err_shape_info fuel (AVal.str ([115, 108, 105, 99, 101, 58, 32, 97, 120, 105, 115, 32, 111, 117, 116, 32, 111, 102, 32, 114, 97, 110, 103, 101] : List UInt8))) else ((fun __xal_var_dim __xal_var_st => (if aTruth (let __xal_or := (aLt __xal_var_dim (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aLt __xal_var_start (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aLt __xal_var_end __xal_var_start); if aTruth __xal_or then __xal_or else (aGt __xal_var_end __xal_var_dim)))) then (ml_shape_err_shape_info fuel (AVal.str ([115, 108, 105, 99, 101, 58, 32, 98, 111, 117, 110, 100, 115, 32, 111, 117, 116, 32, 111, 102, 32, 114, 97, 110, 103, 101] : List UInt8))) else (if aTruth (let __xal_or := (aLt __xal_var_offset (AVal.int 0)); if aTruth __xal_or then __xal_or else (aLt __xal_var_st (AVal.int 0))) then (ml_shape_err_shape_info fuel (AVal.str ([115, 108, 105, 99, 101, 58, 32, 110, 101, 103, 97, 116, 105, 118, 101, 32, 111, 102, 102, 115, 101, 116, 32, 111, 114, 32, 115, 116, 114, 105, 100, 101] : List UInt8))) else (let __xal_var_new_45_len := (aSub __xal_var_end __xal_var_start); (let __xal_var_new_45_offset := (aAdd __xal_var_offset (aMul __xal_var_start __xal_var_st)); (if aTruth (aGt __xal_var_new_45_offset (AVal.int 1152921504606846975)) then (ml_shape_err_shape_info fuel (AVal.str ([115, 108, 105, 99, 101, 58, 32, 111, 102, 102, 115, 101, 116, 32, 111, 118, 101, 114, 102, 108, 111, 119] : List UInt8))) else (ml_shape_ok_shape_info fuel (ml_shape_push_se (ml_shape_se_ints (ml_shape_set_nth_int fuel __xal_var_shape __xal_var_norm_45_axis __xal_var_new_45_len)) (ml_shape_push_se (ml_shape_se_ints __xal_var_strides) (ml_shape_push_se (ml_shape_se_i64 __xal_var_new_45_offset) AVal.nil)))))))))) (ml_shape_nth_int fuel __xal_var_shape __xal_var_norm_45_axis) (ml_shape_nth_int fuel __xal_var_strides __xal_var_norm_45_axis))))))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret)))))))))

/-- Alien type: (dims : List Int) -> (infer : Bool) -> (zero : Bool) -> (prod : Int) -> AVal -/
def ml_shape_reshape_scan (fuel : Nat) (__xal_var_dims : AVal) (__xal_var_infer : AVal) (__xal_var_zero : AVal) (__xal_var_prod : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_dims) __xal_var_dims (aGuard (aIn61 __xal_var_prod) (let __xal_ret := (if aTruth (aNull __xal_var_dims) then (ml_shape_ok_scan fuel (aCons __xal_var_infer (if aTruth __xal_var_zero then (AVal.int 0) else __xal_var_prod))) else (let __xal_var_d := (aCar __xal_var_dims); (if aTruth (aLt __xal_var_d (AVal.int (-1))) then (ml_shape_err_scan fuel (AVal.str ([114, 101, 115, 104, 97, 112, 101, 58, 32, 100, 105, 109, 101, 110, 115, 105, 111, 110, 32, 109, 117, 115, 116, 32, 98, 101, 32, 62, 61, 32, 45, 49] : List UInt8))) else (if aTruth (aGt __xal_var_d (AVal.int 1125899906842623)) then (ml_shape_err_scan fuel (AVal.str ([114, 101, 115, 104, 97, 112, 101, 58, 32, 105, 110, 118, 97, 108, 105, 100, 32, 116, 97, 114, 103, 101, 116, 32, 115, 104, 97, 112, 101] : List UInt8))) else (if aTruth (aNumEq __xal_var_d (AVal.int (-1))) then (if aTruth __xal_var_infer then (ml_shape_err_scan fuel (AVal.str ([114, 101, 115, 104, 97, 112, 101, 58, 32, 97, 116, 32, 109, 111, 115, 116, 32, 111, 110, 101, 32, 45, 49, 32, 100, 105, 109, 101, 110, 115, 105, 111, 110, 32, 97, 108, 108, 111, 119, 101, 100] : List UInt8))) else (ml_shape_reshape_scan fuel (aCdr __xal_var_dims) aTrue __xal_var_zero __xal_var_prod)) else (if aTruth (aNumEq __xal_var_d (AVal.int 0)) then (ml_shape_reshape_scan fuel (aCdr __xal_var_dims) __xal_var_infer aTrue __xal_var_prod) else (let __xal_var_next := (ml_shape_bounded_dim_prod __xal_var_prod __xal_var_d); (if aTruth (aNumEq __xal_var_next (AVal.int 0)) then (ml_shape_err_scan fuel (AVal.str ([114, 101, 115, 104, 97, 112, 101, 58, 32, 105, 110, 118, 97, 108, 105, 100, 32, 116, 97, 114, 103, 101, 116, 32, 115, 104, 97, 112, 101] : List UInt8))) else (ml_shape_reshape_scan fuel (aCdr __xal_var_dims) __xal_var_infer __xal_var_zero __xal_var_next))))))))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (dims : List Int) -> (inferred : Int) -> List Int -/
def ml_shape_reshape_fill_inferred (fuel : Nat) (__xal_var_dims : AVal) (__xal_var_inferred : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_dims) __xal_var_dims (aGuard (aIn61 __xal_var_inferred) (let __xal_ret := (if aTruth (aNull __xal_var_dims) then AVal.nil else (aCons (if aTruth (aNumEq (aCar __xal_var_dims) (AVal.int (-1))) then __xal_var_inferred else (aCar __xal_var_dims)) (ml_shape_reshape_fill_inferred fuel (aCdr __xal_var_dims) __xal_var_inferred))); (aGuardTy (aIsList __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (src_shape : List Int) -> (src_strides : List Int) -> (target_shape : List Int) -> AVal -/
def ml_shape_shape_expand (fuel : Nat) (__xal_var_src_45_shape : AVal) (__xal_var_src_45_strides : AVal) (__xal_var_target_45_shape : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_src_45_shape) __xal_var_src_45_shape (aGuardTy (aIsList __xal_var_src_45_strides) __xal_var_src_45_strides (aGuardTy (aIsList __xal_var_target_45_shape) __xal_var_target_45_shape (let __xal_ret := (if aTruth (aNot (ml_shape_shape_valid_p fuel __xal_var_target_45_shape)) then (ml_shape_err_shape_info fuel (AVal.str ([101, 120, 112, 97, 110, 100, 58, 32, 105, 110, 118, 97, 108, 105, 100, 32, 116, 97, 114, 103, 101, 116, 32, 115, 104, 97, 112, 101] : List UInt8))) else (let __xal_var_res := (ml_shape_shape_broadcast_strides fuel __xal_var_src_45_shape __xal_var_src_45_strides __xal_var_target_45_shape); (let __xal_var_rval := (aCdr __xal_var_res); (if aTruth (let __xal_or := (aEq (aCar __xal_var_res) (AVal.sym "err")); if aTruth __xal_or then __xal_or else (aStrP __xal_var_rval)) then (ml_shape_err_shape_info fuel (if aTruth (aStrP __xal_var_rval) then __xal_var_rval else (AVal.str ([101, 120, 112, 97, 110, 100, 58, 32, 98, 114, 111, 97, 100, 99, 97, 115, 116, 45, 115, 116, 114, 105, 100, 101, 115, 32, 102, 97, 105, 108, 101, 100] : List UInt8)))) else (ml_shape_ok_view_info fuel __xal_var_target_45_shape __xal_var_rval))))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret)))))

/-- Alien type: (xs : List Int) -> (idx : Int) -> Int -/
def ml_shape_fast_nth_i64 (fuel : Nat) (__xal_var_xs : AVal) (__xal_var_idx : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_xs) __xal_var_xs (aGuard (aIn61 __xal_var_idx) (aRet61 (if aTruth (aFxEq __xal_var_idx (AVal.int 0)) then (aCar __xal_var_xs) else (ml_shape_fast_nth_i64 fuel (aCdr __xal_var_xs) (aFxSub __xal_var_idx (AVal.int 1)))))))

/-- Alien type: (xs : List Int) -> (k : Int) -> List Int -/
def ml_shape_fast_take_i64 (fuel : Nat) (__xal_var_xs : AVal) (__xal_var_k : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_xs) __xal_var_xs (aGuard (aIn61 __xal_var_k) (let __xal_ret := (if aTruth (let __xal_or := (aFxLe __xal_var_k (AVal.int 0)); if aTruth __xal_or then __xal_or else (aNull __xal_var_xs)) then AVal.nil else (aCons (aCar __xal_var_xs) (ml_shape_fast_take_i64 fuel (aCdr __xal_var_xs) (aFxSub __xal_var_k (AVal.int 1))))); (aGuardTy (aIsList __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (r : AVal) -> (tag : List UInt8) -> AVal -/
def ml_shape_fast_shape_res_id (fuel : Nat) (__xal_var_r : AVal) (__xal_var_tag : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsPair __xal_var_r) __xal_var_r (aGuardTy (aIsStr __xal_var_tag) __xal_var_tag (let __xal_ret := (if aTruth (aFxLt (aLen __xal_var_tag) (AVal.int 0)) then (ml_shape_fast_shape_res_id fuel __xal_var_r __xal_var_tag) else __xal_var_r); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (xs : List Int) -> (prod : Int) -> Int -/
def ml_shape_fast_shape_valid_scan (fuel : Nat) (__xal_var_xs : AVal) (__xal_var_prod : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_xs) __xal_var_xs (aGuard (aIn61 __xal_var_prod) (aRet61 (if aTruth (aNull __xal_var_xs) then (AVal.int 1) else (let __xal_var_d := (aCar __xal_var_xs); (if aTruth (aNot (aNumP __xal_var_d)) then (AVal.int (-1)) else (if aTruth (let __xal_or := (aLt __xal_var_d (AVal.int 0)); if aTruth __xal_or then __xal_or else (aGt __xal_var_d (AVal.int 1125899906842623))) then (AVal.int 0) else (if aTruth (aFxEq __xal_var_d (AVal.int 0)) then (ml_shape_fast_shape_valid_scan fuel (aCdr __xal_var_xs) __xal_var_prod) else (if aTruth (if aTruth (aFxLt __xal_var_prod (AVal.int 1073741824)) then (aFxLt __xal_var_d (AVal.int 1073741824)) else AVal.nil) then (let __xal_var_p := (aFxMul __xal_var_prod __xal_var_d); (if aTruth (aFxGt __xal_var_p (AVal.int 1125899906842623)) then (AVal.int 0) else (ml_shape_fast_shape_valid_scan fuel (aCdr __xal_var_xs) __xal_var_p))) else (AVal.int (-1)))))))))))

/-- Alien type: (shape : List Int) -> Bool -/
def ml_shape_fast_fast_shape_valid_p (fuel : Nat) (__xal_var_shape : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_shape) __xal_var_shape (let __xal_var_r := (ml_shape_fast_shape_valid_scan fuel __xal_var_shape (AVal.int 1)); (if aTruth (aFxLt __xal_var_r (AVal.int 0)) then (ml_shape_shape_valid_p fuel __xal_var_shape) else (aFxEq __xal_var_r (AVal.int 1)))))

/-- Alien type: (a : List Int) -> (b : List Int) -> AVal -/
def ml_shape_fast_bcast_zip (fuel : Nat) (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_a) __xal_var_a (aGuardTy (aIsList __xal_var_b) __xal_var_b (if aTruth (aNull __xal_var_a) then AVal.nil else (let __xal_var_da := (aCar __xal_var_a); (let __xal_var_db := (aCar __xal_var_b); (let __xal_var_d := (if aTruth (aFxEq __xal_var_da __xal_var_db) then __xal_var_da else (if aTruth (aFxEq __xal_var_da (AVal.int 1)) then __xal_var_db else (if aTruth (aFxEq __xal_var_db (AVal.int 1)) then __xal_var_da else (AVal.int (-1))))); (if aTruth (aFxLt __xal_var_d (AVal.int 0)) then (AVal.sym "fail") else (let __xal_var_rest := (ml_shape_fast_bcast_zip fuel (aCdr __xal_var_a) (aCdr __xal_var_b)); (if aTruth (aEq __xal_var_rest (AVal.sym "fail")) then (AVal.sym "fail") else (aCons __xal_var_d __xal_var_rest))))))))))

/-- Alien type: (long : List Int) -> (k : Int) -> (short : List Int) -> AVal -/
def ml_shape_fast_bcast_lead (fuel : Nat) (__xal_var_long : AVal) (__xal_var_k : AVal) (__xal_var_short : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_long) __xal_var_long (aGuard (aIn61 __xal_var_k) (aGuardTy (aIsList __xal_var_short) __xal_var_short (if aTruth (aFxLe __xal_var_k (AVal.int 0)) then (ml_shape_fast_bcast_zip fuel __xal_var_long __xal_var_short) else (let __xal_var_rest := (ml_shape_fast_bcast_lead fuel (aCdr __xal_var_long) (aFxSub __xal_var_k (AVal.int 1)) __xal_var_short); (if aTruth (aEq __xal_var_rest (AVal.sym "fail")) then (AVal.sym "fail") else (aCons (aCar __xal_var_long) __xal_var_rest)))))))

/-- Alien type: (a : List Int) -> (b : List Int) -> AVal -/
def ml_shape_fast_fast_shape_broadcast (fuel : Nat) (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_a) __xal_var_a (aGuardTy (aIsList __xal_var_b) __xal_var_b (let __xal_ret := (if aTruth (if aTruth (ml_shape_fast_fast_shape_valid_p fuel __xal_var_a) then (ml_shape_fast_fast_shape_valid_p fuel __xal_var_b) else AVal.nil) then (let __xal_var_ra := (aLength __xal_var_a); (let __xal_var_rb := (aLength __xal_var_b); (if aTruth (aFxLt __xal_var_ra (AVal.int 0)) then (ml_shape_fast_fast_shape_broadcast fuel __xal_var_a __xal_var_b) else (let __xal_var_out := (if aTruth (aFxGe __xal_var_ra __xal_var_rb) then (ml_shape_fast_bcast_lead fuel __xal_var_a (aFxSub __xal_var_ra __xal_var_rb) __xal_var_b) else (ml_shape_fast_bcast_lead fuel __xal_var_b (aFxSub __xal_var_rb __xal_var_ra) __xal_var_a)); (if aTruth (if aTruth (aNot (aEq __xal_var_out (AVal.sym "fail"))) then (ml_shape_fast_fast_shape_valid_p fuel __xal_var_out) else AVal.nil) then (ml_shape_fast_shape_res_id fuel (aCons (AVal.sym "ok") __xal_var_out) (AVal.str ([] : List UInt8))) else (ml_shape_shape_broadcast fuel __xal_var_a __xal_var_b)))))) else (ml_shape_shape_broadcast fuel __xal_var_a __xal_var_b)); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (a : List Int) -> (b : List Int) -> AVal -/
def ml_shape_fast_fast_shape_matmul (fuel : Nat) (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_a) __xal_var_a (aGuardTy (aIsList __xal_var_b) __xal_var_b (let __xal_ret := ((fun __xal_var_ra __xal_var_rb => (if aTruth (aFxLt __xal_var_ra (AVal.int 0)) then (ml_shape_fast_fast_shape_matmul fuel __xal_var_a __xal_var_b) else (if aTruth (let __xal_or := (aFxLt __xal_var_ra (AVal.int 2)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_rb (AVal.int 2)); if aTruth __xal_or then __xal_or else (let __xal_or := (aNot (ml_shape_fast_fast_shape_valid_p fuel __xal_var_a)); if aTruth __xal_or then __xal_or else (aNot (ml_shape_fast_fast_shape_valid_p fuel __xal_var_b))))) then (ml_shape_shape_matmul fuel __xal_var_a __xal_var_b) else ((fun __xal_var_m __xal_var_ka __xal_var_kb __xal_var_n => (if aTruth (aNot (aFxEq __xal_var_ka __xal_var_kb)) then (ml_shape_shape_matmul fuel __xal_var_a __xal_var_b) else (let __xal_var_br := (ml_shape_fast_fast_shape_broadcast fuel (ml_shape_fast_take_i64 fuel __xal_var_a (aFxSub __xal_var_ra (AVal.int 2))) (ml_shape_fast_take_i64 fuel __xal_var_b (aFxSub __xal_var_rb (AVal.int 2)))); (if aTruth (aNot (aEq (aCar __xal_var_br) (AVal.sym "ok"))) then (ml_shape_shape_matmul fuel __xal_var_a __xal_var_b) else (let __xal_var_out := (aAppend (aCdr __xal_var_br) (aList [__xal_var_m, __xal_var_n])); (if aTruth (ml_shape_fast_fast_shape_valid_p fuel __xal_var_out) then (ml_shape_fast_shape_res_id fuel (aCons (AVal.sym "ok") (aList [__xal_var_out, (aCdr __xal_var_br), __xal_var_m, __xal_var_ka, __xal_var_n])) (AVal.str ([] : List UInt8))) else (ml_shape_shape_matmul fuel __xal_var_a __xal_var_b))))))) (ml_shape_fast_nth_i64 fuel __xal_var_a (aFxSub __xal_var_ra (AVal.int 2))) (ml_shape_fast_nth_i64 fuel __xal_var_a (aFxSub __xal_var_ra (AVal.int 1))) (ml_shape_fast_nth_i64 fuel __xal_var_b (aFxSub __xal_var_rb (AVal.int 2))) (ml_shape_fast_nth_i64 fuel __xal_var_b (aFxSub __xal_var_rb (AVal.int 1))))))) (aLength __xal_var_a) (aLength __xal_var_b)); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (ss : List Int) -> (st : List Int) -> (ts : List Int) -> AVal -/
def ml_shape_fast_expand_zip (fuel : Nat) (__xal_var_ss : AVal) (__xal_var_st : AVal) (__xal_var_ts : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_ss) __xal_var_ss (aGuardTy (aIsList __xal_var_st) __xal_var_st (aGuardTy (aIsList __xal_var_ts) __xal_var_ts (if aTruth (aNull __xal_var_ss) then AVal.nil else (let __xal_var_sd := (aCar __xal_var_ss); (let __xal_var_s := (aCar __xal_var_st); (let __xal_var_v := (if aTruth (let __xal_or := (aNot (aNumP __xal_var_s)); if aTruth __xal_or then __xal_or else (let __xal_or := (aLt __xal_var_s (AVal.int 0)); if aTruth __xal_or then __xal_or else (aGt __xal_var_s (AVal.int 1152921504606846975)))) then (AVal.int (-1)) else (if aTruth (aFxEq __xal_var_sd (aCar __xal_var_ts)) then __xal_var_s else (if aTruth (aFxEq __xal_var_sd (AVal.int 1)) then (AVal.int 0) else (AVal.int (-1))))); (if aTruth (aFxLt __xal_var_v (AVal.int 0)) then (AVal.sym "fail") else (let __xal_var_rest := (ml_shape_fast_expand_zip fuel (aCdr __xal_var_ss) (aCdr __xal_var_st) (aCdr __xal_var_ts)); (if aTruth (aEq __xal_var_rest (AVal.sym "fail")) then (AVal.sym "fail") else (aCons __xal_var_v __xal_var_rest)))))))))))

/-- Alien type: (k : Int) -> (ss : List Int) -> (st : List Int) -> (ts : List Int) -> AVal -/
def ml_shape_fast_expand_lead (fuel : Nat) (__xal_var_k : AVal) (__xal_var_ss : AVal) (__xal_var_st : AVal) (__xal_var_ts : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuard (aIn61 __xal_var_k) (aGuardTy (aIsList __xal_var_ss) __xal_var_ss (aGuardTy (aIsList __xal_var_st) __xal_var_st (aGuardTy (aIsList __xal_var_ts) __xal_var_ts (if aTruth (aFxLe __xal_var_k (AVal.int 0)) then (ml_shape_fast_expand_zip fuel __xal_var_ss __xal_var_st __xal_var_ts) else (let __xal_var_rest := (ml_shape_fast_expand_lead fuel (aFxSub __xal_var_k (AVal.int 1)) __xal_var_ss __xal_var_st (aCdr __xal_var_ts)); (if aTruth (aEq __xal_var_rest (AVal.sym "fail")) then (AVal.sym "fail") else (aCons (AVal.int 0) __xal_var_rest))))))))

/-- Alien type: (src_shape : List Int) -> (src_strides : List Int) -> (target : List Int) -> AVal -/
def ml_shape_fast_fast_shape_expand (fuel : Nat) (__xal_var_src_45_shape : AVal) (__xal_var_src_45_strides : AVal) (__xal_var_target : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_src_45_shape) __xal_var_src_45_shape (aGuardTy (aIsList __xal_var_src_45_strides) __xal_var_src_45_strides (aGuardTy (aIsList __xal_var_target) __xal_var_target (let __xal_ret := ((fun __xal_var_rs __xal_var_rt => (if aTruth (aFxLt __xal_var_rs (AVal.int 0)) then (ml_shape_fast_fast_shape_expand fuel __xal_var_src_45_shape __xal_var_src_45_strides __xal_var_target) else (if aTruth (if aTruth (aFxEq __xal_var_rs (aLength __xal_var_src_45_strides)) then (if aTruth (aFxLe __xal_var_rs __xal_var_rt) then (if aTruth (ml_shape_fast_fast_shape_valid_p fuel __xal_var_target) then (ml_shape_fast_fast_shape_valid_p fuel __xal_var_src_45_shape) else AVal.nil) else AVal.nil) else AVal.nil) then (let __xal_var_st := (ml_shape_fast_expand_lead fuel (aFxSub __xal_var_rt __xal_var_rs) __xal_var_src_45_shape __xal_var_src_45_strides __xal_var_target); (if aTruth (aEq __xal_var_st (AVal.sym "fail")) then (ml_shape_shape_expand fuel __xal_var_src_45_shape __xal_var_src_45_strides __xal_var_target) else (ml_shape_fast_shape_res_id fuel (aCons (AVal.sym "ok") (aList [__xal_var_target, __xal_var_st])) (AVal.str ([] : List UInt8))))) else (ml_shape_shape_expand fuel __xal_var_src_45_shape __xal_var_src_45_strides __xal_var_target)))) (aLength __xal_var_src_45_shape) (aLength __xal_var_target)); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret)))))

/-- Alien type: (dims : List Int) -> (prod : Int) -> Int -/
def ml_shape_fast_fast_reshape_prod (fuel : Nat) (__xal_var_dims : AVal) (__xal_var_prod : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_dims) __xal_var_dims (aGuard (aIn61 __xal_var_prod) (aRet61 (if aTruth (aNull __xal_var_dims) then __xal_var_prod else (let __xal_var_d := (aCar __xal_var_dims); (if aTruth (let __xal_or := (aNot (aNumP __xal_var_d)); if aTruth __xal_or then __xal_or else (let __xal_or := (aLe __xal_var_d (AVal.int 0)); if aTruth __xal_or then __xal_or else (aGe __xal_var_d (AVal.int 1073741824)))) then (AVal.int (-1)) else (if aTruth (aFxLt __xal_var_prod (AVal.int 1073741824)) then (let __xal_var_p := (aFxMul __xal_var_prod __xal_var_d); (if aTruth (aFxGt __xal_var_p (AVal.int 1125899906842623)) then (AVal.int (-1)) else (ml_shape_fast_fast_reshape_prod fuel (aCdr __xal_var_dims) __xal_var_p))) else (AVal.int (-1)))))))))

/-- Alien type: (xs : List Int) -> (i : Int) -> (a0 : Int) -> (a1 : Int) -> (v0 : Int) -> (v1 : Int) -> List Int -/
def ml_shape_fast_swap_axes_loop (fuel : Nat) (__xal_var_xs : AVal) (__xal_var_i : AVal) (__xal_var_a0 : AVal) (__xal_var_a1 : AVal) (__xal_var_v0 : AVal) (__xal_var_v1 : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_xs) __xal_var_xs (aGuard (aIn61 __xal_var_i) (aGuard (aIn61 __xal_var_a0) (aGuard (aIn61 __xal_var_a1) (aGuard (aIn61 __xal_var_v0) (aGuard (aIn61 __xal_var_v1) (let __xal_ret := (if aTruth (aNull __xal_var_xs) then AVal.nil else (let __xal_var_v := (if aTruth (aFxEq __xal_var_i __xal_var_a0) then __xal_var_v1 else (if aTruth (aFxEq __xal_var_i __xal_var_a1) then __xal_var_v0 else (aCar __xal_var_xs))); (aCons __xal_var_v (ml_shape_fast_swap_axes_loop fuel (aCdr __xal_var_xs) (aFxAdd __xal_var_i (AVal.int 1)) __xal_var_a0 __xal_var_a1 __xal_var_v0 __xal_var_v1)))); (aGuardTy (aIsList __xal_ret) __xal_ret __xal_ret))))))))

/-- Alien type: (xs : List Int) -> (rank : Int) -> (a0 : Int) -> (a1 : Int) -> AVal -/
def ml_shape_fast_fast_swap_axes (fuel : Nat) (__xal_var_xs : AVal) (__xal_var_rank : AVal) (__xal_var_a0 : AVal) (__xal_var_a1 : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_xs) __xal_var_xs (aGuard (aIn61 __xal_var_rank) (aGuard (aIn61 __xal_var_a0) (aGuard (aIn61 __xal_var_a1) (let __xal_ret := (if aTruth (aFxGt __xal_var_a0 __xal_var_a1) then (ml_shape_fast_fast_swap_axes fuel __xal_var_xs __xal_var_rank __xal_var_a1 __xal_var_a0) else (if aTruth (let __xal_or := (aFxLt __xal_var_a0 (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGe __xal_var_a1 __xal_var_rank); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_rank (AVal.int 2)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_rank (AVal.int 4))))) then AVal.nil else (if aTruth (aFxEq __xal_var_a0 __xal_var_a1) then __xal_var_xs else (if aTruth (aFxEq __xal_var_rank (AVal.int 2)) then (aList [(aCadr __xal_var_xs), (aCar __xal_var_xs)]) else (ml_shape_fast_swap_axes_loop fuel __xal_var_xs (AVal.int 0) __xal_var_a0 __xal_var_a1 (ml_shape_fast_nth_i64 fuel __xal_var_xs __xal_var_a0) (ml_shape_fast_nth_i64 fuel __xal_var_xs __xal_var_a1)))))); (aGuardTy (aIsOpt aIsList __xal_ret) __xal_ret __xal_ret))))))

end

/-- Alien type: (shape : List Int) -> List Int -/
def ml_shape_shape_contiguous_strides (fuel : Nat) (__xal_var_shape : AVal) : AVal :=
  (aGuardTy (aIsList __xal_var_shape) __xal_var_shape (let __xal_ret := (ml_shape_contiguous_strides_rev fuel (ml_shape_rev_ints fuel __xal_var_shape AVal.nil) (AVal.int 1) AVal.nil); (aGuardTy (aIsList __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: (shape : List Int) -> (strides : List Int) -> Bool -/
def ml_shape_shape_is_contiguous_p (fuel : Nat) (__xal_var_shape : AVal) (__xal_var_strides : AVal) : AVal :=
  (aGuardTy (aIsList __xal_var_shape) __xal_var_shape (aGuardTy (aIsList __xal_var_strides) __xal_var_strides (if aTruth (aNot (aNumEq (aLength __xal_var_shape) (aLength __xal_var_strides))) then AVal.nil else (if aTruth (ml_shape_shape_has_zero_dim_p fuel __xal_var_shape) then aTrue else (ml_shape_is_contiguous_rev fuel (ml_shape_rev_ints fuel __xal_var_shape AVal.nil) (ml_shape_rev_ints fuel __xal_var_strides AVal.nil) (AVal.int 1))))))

/-- Alien type: (shape : List Int) -> (axis : Int) -> (keepdim : Bool) -> AVal -/
def ml_shape_shape_reduce (fuel : Nat) (__xal_var_shape : AVal) (__xal_var_axis : AVal) (__xal_var_keepdim : AVal) : AVal :=
  (aGuardTy (aIsList __xal_var_shape) __xal_var_shape (aGuard (aIn61 __xal_var_axis) (let __xal_ret := (ml_shape_shape_reduce_impl fuel __xal_var_shape __xal_var_axis __xal_var_keepdim (AVal.str ([] : List UInt8))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (shape : List Int) -> (strides : List Int) -> (d0 : Int) -> (d1 : Int) -> AVal -/
def ml_shape_shape_transpose (fuel : Nat) (__xal_var_shape : AVal) (__xal_var_strides : AVal) (__xal_var_d0 : AVal) (__xal_var_d1 : AVal) : AVal :=
  (aGuardTy (aIsList __xal_var_shape) __xal_var_shape (aGuardTy (aIsList __xal_var_strides) __xal_var_strides (aGuard (aIn61 __xal_var_d0) (aGuard (aIn61 __xal_var_d1) (let __xal_ret := (ml_shape_shape_transpose_impl fuel __xal_var_shape __xal_var_strides __xal_var_d0 __xal_var_d1 (AVal.str ([] : List UInt8))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret))))))

/-- Alien type: (shape : List Int) -> (strides : List Int) -> (offset : Int) -> (axis : Int) -> (start : Int) -> (end_v : Int) -> AVal -/
def ml_shape_shape_slice (fuel : Nat) (__xal_var_shape : AVal) (__xal_var_strides : AVal) (__xal_var_offset : AVal) (__xal_var_axis : AVal) (__xal_var_start : AVal) (__xal_var_end : AVal) : AVal :=
  (aGuardTy (aIsList __xal_var_shape) __xal_var_shape (aGuardTy (aIsList __xal_var_strides) __xal_var_strides (aGuard (aIn61 __xal_var_offset) (aGuard (aIn61 __xal_var_axis) (aGuard (aIn61 __xal_var_start) (aGuard (aIn61 __xal_var_end) (let __xal_ret := (ml_shape_shape_slice_impl fuel __xal_var_shape __xal_var_strides __xal_var_offset __xal_var_axis __xal_var_start __xal_var_end (AVal.str ([] : List UInt8))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret))))))))

/-- Alien type: (shape : List Int) -> (new_dims : List Int) -> AVal -/
def ml_shape_shape_reshape (fuel : Nat) (__xal_var_shape : AVal) (__xal_var_new_45_dims : AVal) : AVal :=
  (aGuardTy (aIsList __xal_var_shape) __xal_var_shape (aGuardTy (aIsList __xal_var_new_45_dims) __xal_var_new_45_dims (let __xal_ret := (if aTruth (aNot (ml_shape_shape_valid_p fuel __xal_var_shape)) then (ml_shape_err_ints fuel (AVal.str ([114, 101, 115, 104, 97, 112, 101, 58, 32, 105, 110, 118, 97, 108, 105, 100, 32, 105, 110, 112, 117, 116, 32, 115, 104, 97, 112, 101] : List UInt8))) else (let __xal_var_numel := (ml_shape_shape_numel fuel __xal_var_shape); (let __xal_var_scan := (ml_shape_reshape_scan fuel __xal_var_new_45_dims AVal.nil AVal.nil (AVal.int 1)); (let __xal_var_sval := (aCdr __xal_var_scan); (if aTruth (let __xal_or := (aEq (aCar __xal_var_scan) (AVal.sym "err")); if aTruth __xal_or then __xal_or else (aStrP __xal_var_sval)) then (ml_shape_err_ints fuel (if aTruth (aStrP __xal_var_sval) then __xal_var_sval else (AVal.str ([114, 101, 115, 104, 97, 112, 101, 58, 32, 115, 99, 97, 110, 32, 102, 97, 105, 108, 101, 100] : List UInt8)))) else ((fun __xal_var_infer __xal_var_known_45_prod => (if aTruth (aNot __xal_var_infer) then (if aTruth (aNumEq __xal_var_known_45_prod __xal_var_numel) then (ml_shape_ok_ints fuel __xal_var_new_45_dims) else (ml_shape_err_ints fuel (AVal.str ([114, 101, 115, 104, 97, 112, 101, 58, 32, 101, 108, 101, 109, 101, 110, 116, 32, 99, 111, 117, 110, 116, 32, 109, 105, 115, 109, 97, 116, 99, 104] : List UInt8)))) else (if aTruth (aNumEq __xal_var_known_45_prod (AVal.int 0)) then (ml_shape_err_ints fuel (AVal.str ([114, 101, 115, 104, 97, 112, 101, 58, 32, 99, 97, 110, 110, 111, 116, 32, 105, 110, 102, 101, 114, 32, 100, 105, 109, 101, 110, 115, 105, 111, 110, 32, 119, 105, 116, 104, 32, 122, 101, 114, 111, 32, 107, 110, 111, 119, 110, 32, 112, 114, 111, 100, 117, 99, 116] : List UInt8))) else (if aTruth (aNot (aNumEq (aMod __xal_var_numel __xal_var_known_45_prod) (AVal.int 0))) then (ml_shape_err_ints fuel (AVal.str ([114, 101, 115, 104, 97, 112, 101, 58, 32, 101, 108, 101, 109, 101, 110, 116, 32, 99, 111, 117, 110, 116, 32, 110, 111, 116, 32, 100, 105, 118, 105, 115, 105, 98, 108, 101, 32, 98, 121, 32, 107, 110, 111, 119, 110, 32, 100, 105, 109, 101, 110, 115, 105, 111, 110, 115] : List UInt8))) else (let __xal_var_resolved := (ml_shape_reshape_fill_inferred fuel __xal_var_new_45_dims (aDiv __xal_var_numel __xal_var_known_45_prod)); (if aTruth (ml_shape_shape_valid_p fuel __xal_var_resolved) then (ml_shape_ok_ints fuel __xal_var_resolved) else (ml_shape_err_ints fuel (AVal.str ([114, 101, 115, 104, 97, 112, 101, 58, 32, 114, 101, 115, 111, 108, 118, 101, 100, 32, 115, 104, 97, 112, 101, 32, 105, 110, 118, 97, 108, 105, 100] : List UInt8))))))))) (aCar __xal_var_sval) (aCdr __xal_var_sval))))))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (shape : List Int) -> List Int -/
def ml_shape_fast_fast_contiguous_strides (fuel : Nat) (__xal_var_shape : AVal) : AVal :=
  (aGuardTy (aIsList __xal_var_shape) __xal_var_shape (let __xal_ret := (if aTruth (aNull __xal_var_shape) then AVal.nil else (let __xal_var_r1 := (aCdr __xal_var_shape); (if aTruth (aNull __xal_var_r1) then (AVal.pair (AVal.int 1) AVal.nil) else ((fun __xal_var_d1 __xal_var_r2 => (if aTruth (aNull __xal_var_r2) then (if aTruth (aIsFix61 __xal_var_d1) then (aList [__xal_var_d1, (AVal.int 1)]) else (ml_shape_shape_contiguous_strides fuel __xal_var_shape)) else ((fun __xal_var_d2 __xal_var_r3 => (if aTruth (aNull __xal_var_r3) then (if aTruth (if aTruth (aIsFix61 __xal_var_d1) then (if aTruth (aFxGe __xal_var_d1 (AVal.int 0)) then (if aTruth (aFxLt __xal_var_d1 (AVal.int 1073741824)) then (if aTruth (aIsFix61 __xal_var_d2) then (if aTruth (aFxGe __xal_var_d2 (AVal.int 0)) then (aFxLt __xal_var_d2 (AVal.int 1073741824)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (aList [(aFxMul __xal_var_d1 __xal_var_d2), __xal_var_d2, (AVal.int 1)]) else (ml_shape_shape_contiguous_strides fuel __xal_var_shape)) else ((fun __xal_var_d3 __xal_var_r4 => (if aTruth (if aTruth (aNull __xal_var_r4) then (if aTruth (aIsFix61 __xal_var_d1) then (if aTruth (aFxGe __xal_var_d1 (AVal.int 0)) then (if aTruth (aFxLt __xal_var_d1 (AVal.int 1073741824)) then (if aTruth (aIsFix61 __xal_var_d2) then (if aTruth (aFxGe __xal_var_d2 (AVal.int 0)) then (if aTruth (aFxLt __xal_var_d2 (AVal.int 1073741824)) then (if aTruth (aIsFix61 __xal_var_d3) then (if aTruth (aFxGe __xal_var_d3 (AVal.int 0)) then (aFxLt __xal_var_d3 (AVal.int 1073741824)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (let __xal_var_s1 := (aFxMul __xal_var_d2 __xal_var_d3); (if aTruth (aFxLt __xal_var_s1 (AVal.int 1073741824)) then (aList [(aFxMul __xal_var_d1 __xal_var_s1), __xal_var_s1, __xal_var_d3, (AVal.int 1)]) else (ml_shape_shape_contiguous_strides fuel __xal_var_shape))) else (ml_shape_shape_contiguous_strides fuel __xal_var_shape))) (aCar __xal_var_r3) (aCdr __xal_var_r3)))) (aCar __xal_var_r2) (aCdr __xal_var_r2)))) (aCar __xal_var_r1) (aCdr __xal_var_r1))))); (aGuardTy (aIsList __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: (shape : List Int) -> Int -/
def ml_shape_fast_fast_shape_numel (fuel : Nat) (__xal_var_shape : AVal) : AVal :=
  (aGuardTy (aIsList __xal_var_shape) __xal_var_shape (aRet61 (if aTruth (aNull __xal_var_shape) then (AVal.int 1) else ((fun __xal_var_d0 __xal_var_r1 => (if aTruth (aNull __xal_var_r1) then (if aTruth (aIsFix61 __xal_var_d0) then __xal_var_d0 else (ml_shape_shape_numel fuel __xal_var_shape)) else ((fun __xal_var_d1 __xal_var_r2 => (if aTruth (aNull __xal_var_r2) then (if aTruth (if aTruth (aIsFix61 __xal_var_d0) then (if aTruth (aFxGe __xal_var_d0 (AVal.int 0)) then (if aTruth (aFxLt __xal_var_d0 (AVal.int 1073741824)) then (if aTruth (aIsFix61 __xal_var_d1) then (if aTruth (aFxGe __xal_var_d1 (AVal.int 0)) then (aFxLt __xal_var_d1 (AVal.int 1073741824)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (aFxMul __xal_var_d0 __xal_var_d1) else (ml_shape_shape_numel fuel __xal_var_shape)) else ((fun __xal_var_d2 __xal_var_r3 => (if aTruth (aNull __xal_var_r3) then (if aTruth (if aTruth (aIsFix61 __xal_var_d0) then (if aTruth (aFxGe __xal_var_d0 (AVal.int 0)) then (if aTruth (aFxLt __xal_var_d0 (AVal.int 1073741824)) then (if aTruth (aIsFix61 __xal_var_d1) then (if aTruth (aFxGe __xal_var_d1 (AVal.int 0)) then (if aTruth (aFxLt __xal_var_d1 (AVal.int 1073741824)) then (if aTruth (aIsFix61 __xal_var_d2) then (if aTruth (aFxGe __xal_var_d2 (AVal.int 0)) then (aFxLt __xal_var_d2 (AVal.int 1073741824)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (let __xal_var_p := (aFxMul __xal_var_d0 __xal_var_d1); (if aTruth (aFxLt __xal_var_p (AVal.int 1073741824)) then (aFxMul __xal_var_p __xal_var_d2) else (ml_shape_shape_numel fuel __xal_var_shape))) else (ml_shape_shape_numel fuel __xal_var_shape)) else ((fun __xal_var_d3 __xal_var_r4 => (if aTruth (if aTruth (aNull __xal_var_r4) then (if aTruth (aIsFix61 __xal_var_d0) then (if aTruth (aFxGe __xal_var_d0 (AVal.int 0)) then (if aTruth (aFxLt __xal_var_d0 (AVal.int 1073741824)) then (if aTruth (aIsFix61 __xal_var_d1) then (if aTruth (aFxGe __xal_var_d1 (AVal.int 0)) then (if aTruth (aFxLt __xal_var_d1 (AVal.int 1073741824)) then (if aTruth (aIsFix61 __xal_var_d2) then (if aTruth (aFxGe __xal_var_d2 (AVal.int 0)) then (if aTruth (aFxLt __xal_var_d2 (AVal.int 1073741824)) then (if aTruth (aIsFix61 __xal_var_d3) then (if aTruth (aFxGe __xal_var_d3 (AVal.int 0)) then (aFxLt __xal_var_d3 (AVal.int 1073741824)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then ((fun __xal_var_p0 __xal_var_p1 => (if aTruth (if aTruth (aFxLt __xal_var_p0 (AVal.int 1073741824)) then (aFxLt __xal_var_p1 (AVal.int 1073741824)) else AVal.nil) then (aFxMul __xal_var_p0 __xal_var_p1) else (ml_shape_shape_numel fuel __xal_var_shape))) (aFxMul __xal_var_d0 __xal_var_d1) (aFxMul __xal_var_d2 __xal_var_d3)) else (ml_shape_shape_numel fuel __xal_var_shape))) (aCar __xal_var_r3) (aCdr __xal_var_r3)))) (aCar __xal_var_r2) (aCdr __xal_var_r2)))) (aCar __xal_var_r1) (aCdr __xal_var_r1)))) (aCar __xal_var_shape) (aCdr __xal_var_shape)))))

/-- Alien type: (shape : List Int) -> (strides : List Int) -> Bool -/
def ml_shape_fast_fast_is_contiguous_p (fuel : Nat) (__xal_var_shape : AVal) (__xal_var_strides : AVal) : AVal :=
  (aGuardTy (aIsList __xal_var_shape) __xal_var_shape (aGuardTy (aIsList __xal_var_strides) __xal_var_strides (if aTruth (if aTruth (aNull __xal_var_shape) then (aNull __xal_var_strides) else AVal.nil) then aTrue else (if aTruth (let __xal_or := (aNull __xal_var_shape); if aTruth __xal_or then __xal_or else (aNull __xal_var_strides)) then AVal.nil else ((fun __xal_var_d0 __xal_var_s0 __xal_var_r1 __xal_var_t1 => (if aTruth (if aTruth (aNull __xal_var_r1) then (aNull __xal_var_t1) else AVal.nil) then (let __xal_or := (aFxLe __xal_var_d0 (AVal.int 1)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_s0 (AVal.int 1))) else (if aTruth (let __xal_or := (aNull __xal_var_r1); if aTruth __xal_or then __xal_or else (aNull __xal_var_t1)) then AVal.nil else ((fun __xal_var_d1 __xal_var_s1 __xal_var_r2 __xal_var_t2 => (if aTruth (if aTruth (aNull __xal_var_r2) then (aNull __xal_var_t2) else AVal.nil) then (if aTruth (let __xal_or := (aFxEq __xal_var_d0 (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_d1 (AVal.int 0))) then aTrue else (let __xal_var_e1 := (ml_shape_fast_contig_step __xal_var_d1 __xal_var_s1 (AVal.int 1)); (if aTruth (aFxEq __xal_var_e1 (AVal.int (-2))) then (ml_shape_shape_is_contiguous_p fuel __xal_var_shape __xal_var_strides) else (if aTruth (aFxLt __xal_var_e1 (AVal.int 0)) then AVal.nil else (let __xal_or := (aFxLe __xal_var_d0 (AVal.int 1)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_s0 __xal_var_e1)))))) else (if aTruth (let __xal_or := (aNull __xal_var_r2); if aTruth __xal_or then __xal_or else (aNull __xal_var_t2)) then AVal.nil else ((fun __xal_var_d2 __xal_var_s2 __xal_var_r3 __xal_var_t3 => (if aTruth (if aTruth (aNull __xal_var_r3) then (aNull __xal_var_t3) else AVal.nil) then (if aTruth (let __xal_or := (aFxEq __xal_var_d0 (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_d1 (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_d2 (AVal.int 0)))) then aTrue else (let __xal_var_e1 := (ml_shape_fast_contig_step __xal_var_d1 __xal_var_s1 (ml_shape_fast_contig_step __xal_var_d2 __xal_var_s2 (AVal.int 1))); (if aTruth (aFxEq __xal_var_e1 (AVal.int (-2))) then (ml_shape_shape_is_contiguous_p fuel __xal_var_shape __xal_var_strides) else (if aTruth (aFxLt __xal_var_e1 (AVal.int 0)) then AVal.nil else (let __xal_or := (aFxLe __xal_var_d0 (AVal.int 1)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_s0 __xal_var_e1)))))) else (if aTruth (let __xal_or := (aNull __xal_var_r3); if aTruth __xal_or then __xal_or else (aNull __xal_var_t3)) then AVal.nil else ((fun __xal_var_d3 __xal_var_s3 __xal_var_r4 __xal_var_t4 => (if aTruth (if aTruth (aNull __xal_var_r4) then (aNull __xal_var_t4) else AVal.nil) then (if aTruth (let __xal_or := (aFxEq __xal_var_d0 (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_d1 (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_d2 (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_d3 (AVal.int 0))))) then aTrue else (let __xal_var_e1 := (ml_shape_fast_contig_step __xal_var_d1 __xal_var_s1 (ml_shape_fast_contig_step __xal_var_d2 __xal_var_s2 (ml_shape_fast_contig_step __xal_var_d3 __xal_var_s3 (AVal.int 1)))); (if aTruth (aFxEq __xal_var_e1 (AVal.int (-2))) then (ml_shape_shape_is_contiguous_p fuel __xal_var_shape __xal_var_strides) else (if aTruth (aFxLt __xal_var_e1 (AVal.int 0)) then AVal.nil else (let __xal_or := (aFxLe __xal_var_d0 (AVal.int 1)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_s0 __xal_var_e1)))))) else (ml_shape_shape_is_contiguous_p fuel __xal_var_shape __xal_var_strides))) (aCar __xal_var_r3) (aCar __xal_var_t3) (aCdr __xal_var_r3) (aCdr __xal_var_t3))))) (aCar __xal_var_r2) (aCar __xal_var_t2) (aCdr __xal_var_r2) (aCdr __xal_var_t2))))) (aCar __xal_var_r1) (aCar __xal_var_t1) (aCdr __xal_var_r1) (aCdr __xal_var_t1))))) (aCar __xal_var_shape) (aCar __xal_var_strides) (aCdr __xal_var_shape) (aCdr __xal_var_strides))))))

namespace AlienNative

def ml_shape_broadcast_dim_rule (__xal_var_a : _root_.Int64) (__xal_var_b : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.Decidable.decide (((__xal_var_a).toInt) = ((__xal_var_b).toInt)))) then ((__xal_var_a).toInt) else ((if ((_root_.Decidable.decide (((__xal_var_a).toInt) = ((1 : _root_.Int))))) then ((__xal_var_b).toInt) else ((if ((_root_.Decidable.decide (((__xal_var_b).toInt) = ((1 : _root_.Int))))) then ((__xal_var_a).toInt) else ((0 : _root_.Int)))))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_shape_broadcast_dim_rule outside total auto-bridge fragment]

def ml_shape_bounded_dim_prod (__xal_var_a : _root_.Int64) (__xal_var_b : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.Decidable.decide (((__xal_var_a).toInt) <= ((0 : _root_.Int))))) then ((0 : _root_.Int)) else ((if ((_root_.Decidable.decide (((__xal_var_b).toInt) <= ((0 : _root_.Int))))) then ((0 : _root_.Int)) else ((if ((_root_.Decidable.decide (((__xal_var_a).toInt) > ((1125899906842623 : _root_.Int))))) then ((0 : _root_.Int)) else ((if ((_root_.Decidable.decide (((__xal_var_b).toInt) > ((1125899906842623 : _root_.Int))))) then ((0 : _root_.Int)) else ((if ((_root_.Decidable.decide (((__xal_var_a).toInt) > ((_root_.Int.fdiv ((1125899906842623 : _root_.Int)) ((__xal_var_b).toInt)))))) then ((0 : _root_.Int)) else ((let __xal_var_p := (((__xal_var_a).toInt) * ((__xal_var_b).toInt)); (if ((((_root_.Decidable.decide ((__xal_var_p) < ((0 : _root_.Int))))) || ((_root_.Decidable.decide ((__xal_var_p) > ((1125899906842623 : _root_.Int))))))) then ((0 : _root_.Int)) else (__xal_var_p)))))))))))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_shape_bounded_dim_prod outside total auto-bridge fragment]

def ml_shape_checked_dim_prod (__xal_var_a : _root_.Int64) (__xal_var_b : _root_.Int64) : _root_.Int64 :=
  (_root_.ShapeExtracted.AlienNative.ml_shape_bounded_dim_prod __xal_var_a __xal_var_b)

-- [unbridged: manual conditional AVal bridge required; reason: ml_shape_checked_dim_prod outside total auto-bridge fragment]

def ml_shape_slice_len_valid (__xal_var_dim : _root_.Int64) (__xal_var_start : _root_.Int64) (__xal_var_end : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((((__xal_var_end).toInt) - ((__xal_var_start).toInt))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_shape_slice_len_valid outside total auto-bridge fragment]

def ml_shape_stride_max_offset (__xal_var_dim : _root_.Int64) (__xal_var_stride : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((let __xal_var_off := (((((__xal_var_dim).toInt) - ((1 : _root_.Int)))) * ((__xal_var_stride).toInt)); (if ((((_root_.Decidable.decide ((__xal_var_off) < ((0 : _root_.Int))))) || ((_root_.Decidable.decide ((__xal_var_off) > ((1125899906842623 : _root_.Int))))))) then ((0 : _root_.Int)) else (__xal_var_off)))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_shape_stride_max_offset outside total auto-bridge fragment]

def ml_shape_flat_offset_2d_safe (__xal_var_i : _root_.Int64) (__xal_var_j : _root_.Int64) (__xal_var_dim0 : _root_.Int64) (__xal_var_dim1 : _root_.Int64) (__xal_var_s0 : _root_.Int64) (__xal_var_s1 : _root_.Int64) (__xal_var_buf_45_len : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((((((__xal_var_i).toInt) * ((__xal_var_s0).toInt))) + ((((__xal_var_j).toInt) * ((__xal_var_s1).toInt))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_shape_flat_offset_2d_safe outside total auto-bridge fragment]

def ml_shape_flat_offset_3d_safe (__xal_var_i : _root_.Int64) (__xal_var_j : _root_.Int64) (__xal_var_k : _root_.Int64) (__xal_var_dim0 : _root_.Int64) (__xal_var_dim1 : _root_.Int64) (__xal_var_dim2 : _root_.Int64) (__xal_var_s0 : _root_.Int64) (__xal_var_s1 : _root_.Int64) (__xal_var_s2 : _root_.Int64) (__xal_var_buf_45_len : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((((((((__xal_var_i).toInt) * ((__xal_var_s0).toInt))) + ((((__xal_var_j).toInt) * ((__xal_var_s1).toInt))))) + ((((__xal_var_k).toInt) * ((__xal_var_s2).toInt))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_shape_flat_offset_3d_safe outside total auto-bridge fragment]

-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_push_se: unsupported parameter or return type
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_se_ints: unsupported parameter or return type
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_se_i64: unsupported parameter or return type
def ml_shape_normalize_shape_axis (__xal_var_axis : _root_.Int64) (__xal_var_rank : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.Decidable.decide (((__xal_var_axis).toInt) < ((0 : _root_.Int))))) then ((((__xal_var_axis).toInt) + ((__xal_var_rank).toInt))) else ((__xal_var_axis).toInt))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_shape_normalize_shape_axis outside total auto-bridge fragment]

def ml_shape_fast_contig_step (__xal_var_d : _root_.Int64) (__xal_var_s : _root_.Int64) (__xal_var_exp : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_exp) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) then ((__xal_var_exp).toInt) else ((if ((_root_.AlienTypedPrelude.aFx61Le (__xal_var_d) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) then ((__xal_var_exp).toInt) else ((if ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_s) (__xal_var_exp))) then ((if ((((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_exp) ((_root_.Int64.ofInt ((1073741824 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_d) ((_root_.Int64.ofInt ((1073741824 : _root_.Int)))))))) then (((_root_.AlienTypedPrelude.aFx61Mul (__xal_var_exp) (__xal_var_d))).toInt) else (((-2) : _root_.Int)))) else (((-1) : _root_.Int)))))))))

theorem ml_shape_fast_contig_step_aval_bridge (__xal_var_d : _root_.Int64) (__xal_var_s : _root_.Int64) (__xal_var_exp : _root_.Int64) (__xal_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_d) (__xal_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_s) (__xal_hfx2 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_exp) :
    _root_.ShapeExtracted.ml_shape_fast_contig_step (_root_.AlienTypedPrelude.aOfI64 __xal_var_d) (_root_.AlienTypedPrelude.aOfI64 __xal_var_s) (_root_.AlienTypedPrelude.aOfI64 __xal_var_exp) = _root_.AlienTypedPrelude.aOfI64 (ml_shape_fast_contig_step __xal_var_d __xal_var_s __xal_var_exp) := by
  have __xal_he0 : (_root_.Int64.ofInt 0).toInt = 0 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl0 : _root_.AlienPrelude.AVal.int 0 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 0) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he0]
  have __xal_hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 0) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have __xal_he1 : (_root_.Int64.ofInt 1).toInt = 1 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl1 : _root_.AlienPrelude.AVal.int 1 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 1) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he1]
  have __xal_hb1 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 1) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have __xal_he2 : (_root_.Int64.ofInt 1073741824).toInt = 1073741824 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl2 : _root_.AlienPrelude.AVal.int 1073741824 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 1073741824) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he2]
  have __xal_hb2 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 1073741824) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have __xal_he3 : (_root_.Int64.ofInt (-2)).toInt = (-2) := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl3 : _root_.AlienPrelude.AVal.int (-2) = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt (-2)) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he3]
  have __xal_hb3 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt (-2)) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have __xal_he4 : (_root_.Int64.ofInt (-1)).toInt = (-1) := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl4 : _root_.AlienPrelude.AVal.int (-1) = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt (-1)) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he4]
  have __xal_hb4 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt (-1)) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals try simp only [ml_shape_fast_contig_step]
  all_goals repeat rw [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.ShapeExtracted.ml_shape_fast_contig_step, ml_shape_fast_contig_step, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hl0, __xal_he0, __xal_hb0, __xal_hl1, __xal_he1, __xal_hb1, __xal_hl2, __xal_he2, __xal_hb2, __xal_hl3, __xal_he3, __xal_hb3, __xal_hl4, __xal_he4, __xal_hb4, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.alien_aBool_or_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_false, _root_.AlienTypedPrelude.aBool_true, _root_.AlienTypedPrelude.aOfBool_false, _root_.AlienTypedPrelude.aOfBool_true, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r]
  all_goals try simp only [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.ShapeExtracted.ml_shape_fast_contig_step, ml_shape_fast_contig_step, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hl0, __xal_he0, __xal_hb0, __xal_hl1, __xal_he1, __xal_hb1, __xal_hl2, __xal_he2, __xal_hb2, __xal_hl3, __xal_he3, __xal_hb3, __xal_hl4, __xal_he4, __xal_hb4, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.alien_aBool_or_ite, _root_.AlienTypedPrelude.aBool_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self]
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hl0, __xal_he0, __xal_hb0, __xal_hl1, __xal_he1, __xal_hb1, __xal_hl2, __xal_he2, __xal_hb2, __xal_hl3, __xal_he3, __xal_hb3, __xal_hl4, __xal_he4, __xal_hb4, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hl0, __xal_he0, __xal_hb0, __xal_hl1, __xal_he1, __xal_hb1, __xal_hl2, __xal_he2, __xal_hb2, __xal_hl3, __xal_he3, __xal_hb3, __xal_hl4, __xal_he4, __xal_hb4, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hl0, __xal_he0, __xal_hb0, __xal_hl1, __xal_he1, __xal_hb1, __xal_hl2, __xal_he2, __xal_hb2, __xal_hl3, __xal_he3, __xal_hb3, __xal_hl4, __xal_he4, __xal_hb4, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)

def ml_shape_rev_ints (__xal_var_xs : (_root_.List _root_.Int64)) (__xal_var_acc : (_root_.List _root_.Int64)) : (_root_.List _root_.Int64) :=
  match __xal_var_xs with
  | [] => __xal_var_acc
  | ___xwf_h0 :: ___xwf_t1 => (ml_shape_rev_ints ___xwf_t1 (let __xal_p := (_root_.Prod.mk (___xwf_h0) (__xal_var_acc)); (__xal_p.1) :: (__xal_p.2)))

-- [unbridged: manual conditional fuel bridge required; loop-class: list-rec ml_shape_rev_ints]

def ml_shape_append_ints (__xal_var_xs : (_root_.List _root_.Int64)) (__xal_var_ys : (_root_.List _root_.Int64)) : (_root_.List _root_.Int64) :=
  match __xal_var_xs with
  | [] => __xal_var_ys
  | ___xwf_h2 :: ___xwf_t3 => (let __xal_p := (_root_.Prod.mk (___xwf_h2) ((ml_shape_append_ints ___xwf_t3 __xal_var_ys))); (__xal_p.1) :: (__xal_p.2))

-- [unbridged: manual conditional fuel bridge required; loop-class: list-rec ml_shape_append_ints]

def ml_shape_nth_int (__xal_var_xs : (_root_.List _root_.Int64)) (__xal_var_idx : _root_.Int64) : _root_.Int64 :=
  match __xal_var_xs with
  | [] => (_root_.Int64.ofInt ((0 : _root_.Int)))
  | ___xwf_h4 :: ___xwf_t5 => (if ((_root_.Decidable.decide (((__xal_var_idx).toInt) = ((0 : _root_.Int))))) then (___xwf_h4) else ((ml_shape_nth_int ___xwf_t5 (_root_.Int64.ofInt ((((__xal_var_idx).toInt) - ((1 : _root_.Int))))))))

-- [unbridged: manual conditional fuel bridge required; loop-class: list-rec ml_shape_nth_int]

def ml_shape_shape_valid_loop (__xal_var_xs : (_root_.List _root_.Int64)) (__xal_var_prod : _root_.Int64) : _root_.Bool :=
  match __xal_var_xs with
  | [] => true
  | ___xwf_h10 :: ___xwf_t11 => (let __xal_var_d := ___xwf_h10; (if ((((_root_.Decidable.decide (((__xal_var_d).toInt) < ((0 : _root_.Int))))) || ((_root_.Decidable.decide (((__xal_var_d).toInt) > ((1125899906842623 : _root_.Int))))))) then (false) else ((if ((_root_.Decidable.decide (((__xal_var_d).toInt) = ((0 : _root_.Int))))) then ((ml_shape_shape_valid_loop ___xwf_t11 __xal_var_prod)) else ((let __xal_var_next := (_root_.ShapeExtracted.AlienNative.ml_shape_bounded_dim_prod __xal_var_prod __xal_var_d); (if ((_root_.Decidable.decide (((__xal_var_next).toInt) = ((0 : _root_.Int))))) then (false) else ((ml_shape_shape_valid_loop ___xwf_t11 __xal_var_next)))))))))

-- [unbridged: manual conditional fuel bridge required; loop-class: list-rec ml_shape_shape_valid_loop]

def ml_shape_shape_numel_loop (__xal_var_xs : (_root_.List _root_.Int64)) (__xal_var_acc : _root_.Int64) : _root_.Int64 :=
  match __xal_var_xs with
  | [] => __xal_var_acc
  | ___xwf_h12 :: ___xwf_t13 => (ml_shape_shape_numel_loop ___xwf_t13 (_root_.Int64.ofInt ((((__xal_var_acc).toInt) * ((___xwf_h12).toInt)))))

-- [unbridged: manual conditional fuel bridge required; loop-class: list-rec ml_shape_shape_numel_loop]

def ml_shape_contiguous_strides_rev (__xal_var_rev_45_shape : (_root_.List _root_.Int64)) (__xal_var_acc_45_stride : _root_.Int64) (__xal_var_out : (_root_.List _root_.Int64)) : (_root_.List _root_.Int64) :=
  match __xal_var_rev_45_shape with
  | [] => __xal_var_out
  | ___xwf_h14 :: ___xwf_t15 => (let __xal_var_d := ___xwf_h14; (ml_shape_contiguous_strides_rev ___xwf_t15 (_root_.Int64.ofInt ((((__xal_var_acc_45_stride).toInt) * ((__xal_var_d).toInt)))) (let __xal_p := (_root_.Prod.mk (__xal_var_acc_45_stride) (__xal_var_out)); (__xal_p.1) :: (__xal_p.2))))

-- [unbridged: manual conditional fuel bridge required; loop-class: list-rec ml_shape_contiguous_strides_rev]

def ml_shape_shape_has_zero_dim_p (__xal_var_xs : (_root_.List _root_.Int64)) : _root_.Bool :=
  match __xal_var_xs with
  | [] => false
  | ___xwf_h16 :: ___xwf_t17 => (if ((_root_.Decidable.decide (((___xwf_h16).toInt) = ((0 : _root_.Int))))) then (true) else ((ml_shape_shape_has_zero_dim_p ___xwf_t17)))

-- [unbridged: manual conditional fuel bridge required; loop-class: list-rec ml_shape_shape_has_zero_dim_p]

def ml_shape_is_contiguous_rev (__xal_var_rev_45_shape : (_root_.List _root_.Int64)) (__xal_var_rev_45_strides : (_root_.List _root_.Int64)) (__xal_var_expected : _root_.Int) : _root_.Bool :=
  match __xal_var_rev_45_shape with
  | [] => true
  | ___xwf_h18 :: ___xwf_t19 => ((fun (__xal_var_d : _root_.Int64) (__xal_var_s : (_root_.Option _root_.Int64)) => (if ((_root_.Decidable.decide (((__xal_var_d).toInt) <= ((1 : _root_.Int))))) then ((ml_shape_is_contiguous_rev ___xwf_t19 ((__xal_var_rev_45_strides).tail) __xal_var_expected)) else ((if ((_root_.Decidable.decide ((((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_s))).toInt) = (__xal_var_expected)))) then ((ml_shape_is_contiguous_rev ___xwf_t19 ((__xal_var_rev_45_strides).tail) ((__xal_var_expected) * ((__xal_var_d).toInt)))) else (false))))) (___xwf_h18) (((__xal_var_rev_45_strides).head?)))

-- [unbridged: manual conditional fuel bridge required; loop-class: list-rec ml_shape_is_contiguous_rev]

def ml_shape_fast_shape_valid_scan (__xal_var_xs : (_root_.List _root_.Int64)) (__xal_var_prod : _root_.Int64) : _root_.Int64 :=
  match __xal_var_xs with
  | [] => (_root_.Int64.ofInt ((1 : _root_.Int)))
  | ___xwf_h22 :: ___xwf_t23 => (_root_.Int64.ofInt ((let __xal_var_d := ___xwf_h22; (if ((!(_root_.AlienPrelude.aIsInt ((_root_.AlienTypedPrelude.aOfI64 (__xal_var_d)))))) then (((-1) : _root_.Int)) else ((if ((((_root_.Decidable.decide (((__xal_var_d).toInt) < ((0 : _root_.Int))))) || ((_root_.Decidable.decide (((__xal_var_d).toInt) > ((1125899906842623 : _root_.Int))))))) then ((0 : _root_.Int)) else ((if ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_d) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) then (((ml_shape_fast_shape_valid_scan ___xwf_t23 __xal_var_prod)).toInt) else ((if ((((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_prod) ((_root_.Int64.ofInt ((1073741824 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_d) ((_root_.Int64.ofInt ((1073741824 : _root_.Int)))))))) then ((let __xal_var_p := (_root_.AlienTypedPrelude.aFx61Mul (__xal_var_prod) (__xal_var_d)); (if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_p) ((_root_.Int64.ofInt ((1125899906842623 : _root_.Int)))))) then ((0 : _root_.Int)) else (((ml_shape_fast_shape_valid_scan ___xwf_t23 __xal_var_p)).toInt)))) else (((-1) : _root_.Int))))))))))))

-- [unbridged: manual conditional fuel bridge required; loop-class: list-rec ml_shape_fast_shape_valid_scan]

def ml_shape_fast_fast_reshape_prod (__xal_var_dims : (_root_.List _root_.Int64)) (__xal_var_prod : _root_.Int64) : _root_.Int64 :=
  match __xal_var_dims with
  | [] => __xal_var_prod
  | ___xwf_h28 :: ___xwf_t29 => (_root_.Int64.ofInt ((let __xal_var_d := ___xwf_h28; (if ((((!(_root_.AlienPrelude.aIsInt ((_root_.AlienTypedPrelude.aOfI64 (__xal_var_d)))))) || ((((_root_.Decidable.decide (((__xal_var_d).toInt) <= ((0 : _root_.Int))))) || ((_root_.Decidable.decide (((__xal_var_d).toInt) >= ((1073741824 : _root_.Int))))))))) then (((-1) : _root_.Int)) else ((if ((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_prod) ((_root_.Int64.ofInt ((1073741824 : _root_.Int)))))) then ((let __xal_var_p := (_root_.AlienTypedPrelude.aFx61Mul (__xal_var_prod) (__xal_var_d)); (if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_p) ((_root_.Int64.ofInt ((1125899906842623 : _root_.Int)))))) then (((-1) : _root_.Int)) else (((ml_shape_fast_fast_reshape_prod ___xwf_t29 __xal_var_p)).toInt)))) else (((-1) : _root_.Int))))))))

-- [unbridged: manual conditional fuel bridge required; loop-class: list-rec ml_shape_fast_fast_reshape_prod]

def ml_shape_fast_swap_axes_loop (__xal_var_xs : (_root_.List _root_.Int64)) (__xal_var_i : _root_.Int64) (__xal_var_a0 : _root_.Int64) (__xal_var_a1 : _root_.Int64) (__xal_var_v0 : _root_.Int64) (__xal_var_v1 : _root_.Int64) : (_root_.List _root_.Int64) :=
  match __xal_var_xs with
  | [] => ([] : (_root_.List _root_.Int64))
  | ___xwf_h30 :: ___xwf_t31 => (let __xal_p := (let __xal_var_v := (if ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_i) (__xal_var_a0))) then (__xal_var_v1) else ((if ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_i) (__xal_var_a1))) then (__xal_var_v0) else (___xwf_h30)))); (_root_.Prod.mk (__xal_var_v) ((ml_shape_fast_swap_axes_loop ___xwf_t31 (_root_.AlienTypedPrelude.aFx61Add (__xal_var_i) ((_root_.Int64.ofInt ((1 : _root_.Int))))) __xal_var_a0 __xal_var_a1 __xal_var_v0 __xal_var_v1)))); (__xal_p.1) :: (__xal_p.2))

-- [unbridged: manual conditional fuel bridge required; loop-class: list-rec ml_shape_fast_swap_axes_loop]

-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_set_nth_int: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_remove_nth_int: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_take_ints: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_int_res_id: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_info_res_id: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_scan_res_id: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_ok_ints: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_err_ints: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_ok_shape_info: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_ok_view_info: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_err_shape_info: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_ok_scan: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_err_scan: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_broadcast_rev: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_shape_broadcast: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_broadcast_strides_rev: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_shape_broadcast_strides: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_shape_matmul_impl: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_shape_matmul: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_shape_reduce_impl: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_shape_transpose_impl: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_shape_slice_impl: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_reshape_scan: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_reshape_fill_inferred: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_shape_expand: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_fast_take_i64: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_fast_shape_res_id: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_fast_bcast_zip: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_fast_bcast_lead: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_fast_fast_shape_broadcast: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_fast_fast_shape_matmul: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_fast_expand_zip: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_fast_expand_lead: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_fast_fast_shape_expand: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_fast_fast_swap_axes: unclassified or unsupported recursive def
def ml_shape_drop_ints (fuel : _root_.Nat) (__xal_var_xs : (_root_.List _root_.Int64)) (__xal_var_n : _root_.Int64) : (_root_.List _root_.Int64) :=
  match fuel with
  | 0 => (_root_.Inhabited.default : (_root_.List _root_.Int64))
  | __xal_fuel + 1 =>
    (if ((((_root_.Decidable.decide (((__xal_var_n).toInt) <= ((0 : _root_.Int))))) || ((__xal_var_xs).isEmpty))) then (__xal_var_xs) else ((ml_shape_drop_ints __xal_fuel ((__xal_var_xs).tail) (_root_.Int64.ofInt ((((__xal_var_n).toInt) - ((1 : _root_.Int))))))))

def ml_shape_shape_valid_p (fuel : _root_.Nat) (__xal_var_shape : (_root_.List _root_.Int64)) : _root_.Bool :=
  match fuel with
  | 0 => false
  | __xal_fuel + 1 =>
    (_root_.ShapeExtracted.AlienNative.ml_shape_shape_valid_loop __xal_var_shape (_root_.Int64.ofInt ((1 : _root_.Int))))

def ml_shape_shape_numel (fuel : _root_.Nat) (__xal_var_shape : (_root_.List _root_.Int64)) : _root_.Int64 :=
  match fuel with
  | 0 => (0 : _root_.Int64)
  | __xal_fuel + 1 =>
    (_root_.ShapeExtracted.AlienNative.ml_shape_shape_numel_loop __xal_var_shape (_root_.Int64.ofInt ((1 : _root_.Int))))

def ml_shape_fast_nth_i64 (fuel : _root_.Nat) (__xal_var_xs : (_root_.List _root_.Int64)) (__xal_var_idx : _root_.Int64) : _root_.Int64 :=
  match fuel with
  | 0 => (0 : _root_.Int64)
  | __xal_fuel + 1 =>
    (_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) ((if ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_idx) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) then (((__xal_var_xs).head?)) else ((_root_.Option.some ((ml_shape_fast_nth_i64 __xal_fuel ((__xal_var_xs).tail) (_root_.AlienTypedPrelude.aFx61Sub (__xal_var_idx) ((_root_.Int64.ofInt ((1 : _root_.Int))))))))))))

def ml_shape_fast_fast_shape_valid_p (fuel : _root_.Nat) (__xal_var_shape : (_root_.List _root_.Int64)) : _root_.Bool :=
  match fuel with
  | 0 => false
  | __xal_fuel + 1 =>
    (let __xal_var_r := (_root_.ShapeExtracted.AlienNative.ml_shape_fast_shape_valid_scan __xal_var_shape (_root_.Int64.ofInt ((1 : _root_.Int)))); (if ((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_r) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) then ((ml_shape_shape_valid_p __xal_fuel __xal_var_shape)) else ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_r) ((_root_.Int64.ofInt ((1 : _root_.Int))))))))

-- [unbridged: manual conditional AVal/fuel bridge required; fueled native def ml_shape_drop_ints]
-- [unbridged: manual conditional AVal/fuel bridge required; fueled native def ml_shape_shape_valid_p]
-- [unbridged: manual conditional AVal/fuel bridge required; fueled native def ml_shape_shape_numel]
-- [unbridged: manual conditional AVal/fuel bridge required; fueled native def ml_shape_fast_nth_i64]
-- [unbridged: manual conditional AVal/fuel bridge required; fueled native def ml_shape_fast_fast_shape_valid_p]

-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_shape_contiguous_strides: unsupported body expression or callee
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_shape_is_contiguous_p: unsupported body expression or callee
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_shape_reduce: unsupported parameter or return type
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_shape_transpose: unsupported parameter or return type
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_shape_slice: unsupported parameter or return type
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_shape_reshape: unsupported parameter or return type
-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_fast_fast_contiguous_strides: unsupported body expression or callee
def ml_shape_fast_fast_shape_numel (fuel : _root_.Nat) (__xal_var_shape : (_root_.List _root_.Int64)) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aCheckedCast _root_.AlienTypedPrelude.aOfI64 (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) ((if ((__xal_var_shape).isEmpty) then ((_root_.AlienTypedPrelude.aOfInt ((1 : _root_.Int)))) else (((_root_.AlienTypedPrelude.aOfOpt _root_.AlienTypedPrelude.aOfI64) (((fun (__xal_var_d0 : (_root_.Option _root_.Int64)) (__xal_var_r1 : (_root_.List _root_.Int64)) => (if ((__xal_var_r1).isEmpty) then ((if ((_root_.AlienTypedPrelude.aIsFixVal (((_root_.AlienTypedPrelude.aOfOpt _root_.AlienTypedPrelude.aOfI64) (__xal_var_d0))))) then (__xal_var_d0) else ((_root_.Option.some ((ml_shape_shape_numel fuel __xal_var_shape)))))) else ((_root_.Option.some (((fun (__xal_var_d1 : (_root_.Option _root_.Int64)) (__xal_var_r2 : (_root_.List _root_.Int64)) => (if ((__xal_var_r2).isEmpty) then ((if ((((_root_.AlienTypedPrelude.aIsFixVal (((_root_.AlienTypedPrelude.aOfOpt _root_.AlienTypedPrelude.aOfI64) (__xal_var_d0))))) && ((((_root_.AlienTypedPrelude.aFx61Ge ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d0))).toInt))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Lt ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d0))).toInt))) ((_root_.Int64.ofInt ((1073741824 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aIsFixVal (((_root_.AlienTypedPrelude.aOfOpt _root_.AlienTypedPrelude.aOfI64) (__xal_var_d1))))) && ((((_root_.AlienTypedPrelude.aFx61Ge ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d1))).toInt))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Lt ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d1))).toInt))) ((_root_.Int64.ofInt ((1073741824 : _root_.Int)))))))))))))))) then ((_root_.AlienTypedPrelude.aFx61Mul ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d0))).toInt))) ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d1))).toInt))))) else ((ml_shape_shape_numel fuel __xal_var_shape)))) else (((fun (__xal_var_d2 : (_root_.Option _root_.Int64)) (__xal_var_r3 : (_root_.List _root_.Int64)) => (if ((__xal_var_r3).isEmpty) then ((if ((((_root_.AlienTypedPrelude.aIsFixVal (((_root_.AlienTypedPrelude.aOfOpt _root_.AlienTypedPrelude.aOfI64) (__xal_var_d0))))) && ((((_root_.AlienTypedPrelude.aFx61Ge ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d0))).toInt))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Lt ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d0))).toInt))) ((_root_.Int64.ofInt ((1073741824 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aIsFixVal (((_root_.AlienTypedPrelude.aOfOpt _root_.AlienTypedPrelude.aOfI64) (__xal_var_d1))))) && ((((_root_.AlienTypedPrelude.aFx61Ge ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d1))).toInt))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Lt ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d1))).toInt))) ((_root_.Int64.ofInt ((1073741824 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aIsFixVal (((_root_.AlienTypedPrelude.aOfOpt _root_.AlienTypedPrelude.aOfI64) (__xal_var_d2))))) && ((((_root_.AlienTypedPrelude.aFx61Ge ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d2))).toInt))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Lt ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d2))).toInt))) ((_root_.Int64.ofInt ((1073741824 : _root_.Int)))))))))))))))))))))) then ((let __xal_var_p := (_root_.AlienTypedPrelude.aFx61Mul ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d0))).toInt))) ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d1))).toInt)))); (if ((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_p) ((_root_.Int64.ofInt ((1073741824 : _root_.Int)))))) then ((_root_.AlienTypedPrelude.aFx61Mul (__xal_var_p) ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d2))).toInt))))) else ((ml_shape_shape_numel fuel __xal_var_shape))))) else ((ml_shape_shape_numel fuel __xal_var_shape)))) else (((fun (__xal_var_d3 : (_root_.Option _root_.Int64)) (__xal_var_r4 : (_root_.List _root_.Int64)) => (if ((((__xal_var_r4).isEmpty) && ((((_root_.AlienTypedPrelude.aIsFixVal (((_root_.AlienTypedPrelude.aOfOpt _root_.AlienTypedPrelude.aOfI64) (__xal_var_d0))))) && ((((_root_.AlienTypedPrelude.aFx61Ge ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d0))).toInt))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Lt ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d0))).toInt))) ((_root_.Int64.ofInt ((1073741824 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aIsFixVal (((_root_.AlienTypedPrelude.aOfOpt _root_.AlienTypedPrelude.aOfI64) (__xal_var_d1))))) && ((((_root_.AlienTypedPrelude.aFx61Ge ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d1))).toInt))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Lt ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d1))).toInt))) ((_root_.Int64.ofInt ((1073741824 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aIsFixVal (((_root_.AlienTypedPrelude.aOfOpt _root_.AlienTypedPrelude.aOfI64) (__xal_var_d2))))) && ((((_root_.AlienTypedPrelude.aFx61Ge ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d2))).toInt))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Lt ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d2))).toInt))) ((_root_.Int64.ofInt ((1073741824 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aIsFixVal (((_root_.AlienTypedPrelude.aOfOpt _root_.AlienTypedPrelude.aOfI64) (__xal_var_d3))))) && ((((_root_.AlienTypedPrelude.aFx61Ge ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d3))).toInt))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Lt ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d3))).toInt))) ((_root_.Int64.ofInt ((1073741824 : _root_.Int)))))))))))))))))))))))))))))) then (((fun (__xal_var_p0 : _root_.Int64) (__xal_var_p1 : _root_.Int64) => (if ((((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_p0) ((_root_.Int64.ofInt ((1073741824 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_p1) ((_root_.Int64.ofInt ((1073741824 : _root_.Int)))))))) then ((_root_.AlienTypedPrelude.aFx61Mul (__xal_var_p0) (__xal_var_p1))) else ((ml_shape_shape_numel fuel __xal_var_shape)))) ((_root_.AlienTypedPrelude.aFx61Mul ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d0))).toInt))) ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d1))).toInt))))) ((_root_.AlienTypedPrelude.aFx61Mul ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d2))).toInt))) ((_root_.Int64.ofInt (((_root_.AlienTypedPrelude.aRequireSome (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) (__xal_var_d3))).toInt))))))) else ((ml_shape_shape_numel fuel __xal_var_shape)))) (((__xal_var_r3).head?)) (((__xal_var_r3).tail)))))) (((__xal_var_r2).head?)) (((__xal_var_r2).tail)))))) (((__xal_var_r1).head?)) (((__xal_var_r1).tail)))))))) (((__xal_var_shape).head?)) (((__xal_var_shape).tail)))))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_shape_fast_fast_shape_numel outside total auto-bridge fragment]

-- [alien-lean --typed] omitted ShapeExtracted.AlienNative.ml_shape_fast_fast_is_contiguous_p: unsupported body expression or callee
end AlienNative

-- Axiom audits of emitted AlienNative bridge theorems
#print axioms AlienNative.ml_shape_fast_contig_step_aval_bridge

end ShapeExtracted
