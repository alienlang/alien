-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace AcrH3FrameExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

/-- Alien type: (ft : Int) -> Bool -/
def req_forbidden (__xal_var_ft : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ft) (let __xal_or := (if aTruth (aFxGe __xal_var_ft (AVal.int 2)) then (aFxLe __xal_var_ft (AVal.int 9)) else AVal.nil); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_ft (AVal.int 13))))

@[simp] def req_forbidden_typed (__xal_var_ft : Int) : Bool :=
  (((decide ((aFxWrap __xal_var_ft) >= (aFxWrap 2))) && (decide ((aFxWrap __xal_var_ft) <= (aFxWrap 9)))) || (decide ((aFxWrap __xal_var_ft) = (aFxWrap 13))))

/-- Alien type: (ft : Int) -> (valid : Bool) -> (response : Bool) -> Int -/
def message_frame_error (__xal_var_ft : AVal) (__xal_var_valid : AVal) (__xal_var_response : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ft) (aRet61 (if aTruth (aFxEq __xal_var_ft (AVal.int 5)) then (if aTruth __xal_var_response then (AVal.int 264) else (AVal.int 261)) else (if aTruth (req_forbidden __xal_var_ft) then (AVal.int 261) else (if aTruth (aNot __xal_var_valid) then (AVal.int 262) else (AVal.int 0))))))

@[simp] def message_frame_error_typed (__xal_var_ft : Int) (__xal_var_valid : Bool) (__xal_var_response : Bool) : Int :=
  (if _h : (aFxWrap __xal_var_ft) = (aFxWrap 5) then (if _h : __xal_var_response then 264 else 261) else (if _h : (req_forbidden_typed __xal_var_ft) then 261 else (if _h : (!__xal_var_valid) then 262 else 0)))

namespace AlienNative

def req_forbidden (__xal_var_ft : _root_.Int64) : _root_.Bool :=
  (((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_ft) ((_root_.Int64.ofInt ((2 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Le (__xal_var_ft) ((_root_.Int64.ofInt ((9 : _root_.Int)))))))) || ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_ft) ((_root_.Int64.ofInt ((13 : _root_.Int)))))))

theorem req_forbidden_aval_bridge (__xal_var_ft : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_ft) :
    _root_.AcrH3FrameExtracted.req_forbidden (_root_.AlienTypedPrelude.aOfI64 __xal_var_ft) = _root_.AlienTypedPrelude.aOfBool (req_forbidden __xal_var_ft) := by
  have _he0 : (_root_.Int64.ofInt 2).toInt = 2 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 2 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 2) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 2) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he1 : (_root_.Int64.ofInt 9).toInt = 9 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl1 : _root_.AlienPrelude.AVal.int 9 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 9) := by rw [_root_.AlienTypedPrelude.aOfI64, _he1]
  have _hb1 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 9) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he2 : (_root_.Int64.ofInt 13).toInt = 13 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl2 : _root_.AlienPrelude.AVal.int 13 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 13) := by rw [_root_.AlienTypedPrelude.aOfI64, _he2]
  have _hb2 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 13) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.AcrH3FrameExtracted.req_forbidden, req_forbidden, _hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def message_frame_error (__xal_var_ft : _root_.Int64) (__xal_var_valid : _root_.Bool) (__xal_var_response : _root_.Bool) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_ft) ((_root_.Int64.ofInt ((5 : _root_.Int)))))) then ((if (__xal_var_response) then ((264 : _root_.Int)) else ((261 : _root_.Int)))) else ((if ((_root_.AcrH3FrameExtracted.AlienNative.req_forbidden __xal_var_ft)) then ((261 : _root_.Int)) else ((if ((!__xal_var_valid)) then ((262 : _root_.Int)) else ((0 : _root_.Int)))))))))

-- [unbridged: manual conditional AVal bridge required; reason: message_frame_error outside total auto-bridge fragment]

end AlienNative

end AcrH3FrameExtracted
