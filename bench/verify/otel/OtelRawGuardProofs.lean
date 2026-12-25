-- @alien-proof: extracted
-- @alien-extraction-check: bench/verify/app_bind/check-app-bind-extraction.aln
/- OTEL_RAW_V1 header admission, proved over the shipped code.

   `otel.proto_wire/otel-raw-v1-decode` calls `otel.raw_guard/raw-hdr-ok-p` on every record drained from the span ring
   before it reads a variable-length field. The block below is that function and its two helpers, extracted from
   lib/otel/raw_guard.aln. The claims are about its native definition, whose arguments are the decoded header words.
   `bench/verify/app_bind/live_callers.sexp` pins the expression each caller uses. The gate finds the callers in `lib/`
   and `examples/` itself, and fails when one is not listed or its text changes. That is an alarm for edits. It is no
   proof that a caller acts on the answer.

   Limits: `u32` states that a header word came from an unsigned 32-bit read, which `bytes-u32-at` guarantees. The
   theorems do not cover the magic and minimum-length test before the call, the zero-ID tests after it, or the TLV
   walk. The walk of the inline attributes, `dec-inline-tlvs`, repeats the count limit of 4, so production would still
   refuse a fifth attribute if the guard did not. tests/otel/raw_guard_boundary_test.aln drives the real decoder at
   every boundary below.
-/

-- BEGIN EXTRACTED APP_BIND
-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace OtelRawGuardProofs

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

/-- Alien type: (fl : Int) -> Bool -/
def otel_raw_guard_raw_flags_ok_p (__xal_var_fl : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_fl) (if aTruth (aFxEq (aFxAnd (aFxShr __xal_var_fl (AVal.int 10)) (AVal.int 63)) (AVal.int 0)) then (if aTruth (aFxEq (aFxAnd (aFxShr __xal_var_fl (AVal.int 21)) (AVal.int 7)) (AVal.int 0)) then (if aTruth (aFxEq (aFxAnd (aFxShr __xal_var_fl (AVal.int 27)) (AVal.int 31)) (AVal.int 0)) then (if aTruth (let __xal_or := (aFxEq (aFxAnd (aFxShr __xal_var_fl (AVal.int 9)) (AVal.int 1)) (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq (aFxAnd (aFxShr __xal_var_fl (AVal.int 8)) (AVal.int 1)) (AVal.int 1))) then (if aTruth (aFxLe (aFxAnd (aFxShr __xal_var_fl (AVal.int 16)) (AVal.int 7)) (AVal.int 5)) then (if aTruth (aFxLe (aFxAnd (aFxShr __xal_var_fl (AVal.int 19)) (AVal.int 3)) (AVal.int 2)) then (aFxLe (aFxAnd (aFxShr __xal_var_fl (AVal.int 24)) (AVal.int 7)) (AVal.int 4)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))

def otel_raw_guard_raw_flags_ok_p_typed (__xal_var_fl : Int) : Bool :=
  (((((((decide ((aFxWrap (aFxAndInt (aFxShrInt __xal_var_fl 10) 63)) = (aFxWrap 0))) && (decide ((aFxWrap (aFxAndInt (aFxShrInt __xal_var_fl 21) 7)) = (aFxWrap 0)))) && (decide ((aFxWrap (aFxAndInt (aFxShrInt __xal_var_fl 27) 31)) = (aFxWrap 0)))) && ((decide ((aFxWrap (aFxAndInt (aFxShrInt __xal_var_fl 9) 1)) = (aFxWrap 0))) || (decide ((aFxWrap (aFxAndInt (aFxShrInt __xal_var_fl 8) 1)) = (aFxWrap 1))))) && (decide ((aFxWrap (aFxAndInt (aFxShrInt __xal_var_fl 16) 7)) <= (aFxWrap 5)))) && (decide ((aFxWrap (aFxAndInt (aFxShrInt __xal_var_fl 19) 3)) <= (aFxWrap 2)))) && (decide ((aFxWrap (aFxAndInt (aFxShrInt __xal_var_fl 24) 7)) <= (aFxWrap 4))))

/-- Alien type: (nlen : Int) -> (ilen : Int) -> (dlen : Int) -> (n : Int) -> Bool -/
def otel_raw_guard_raw_extent_ok_p (__xal_var_nlen : AVal) (__xal_var_ilen : AVal) (__xal_var_dlen : AVal) (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_nlen) (aGuard (aIn61 __xal_var_ilen) (aGuard (aIn61 __xal_var_dlen) (aGuard (aIn61 __xal_var_n) (if aTruth (aFxLe __xal_var_nlen (AVal.int 1024)) then (if aTruth (aFxLe __xal_var_ilen (AVal.int 2048)) then (if aTruth (aFxLe __xal_var_dlen (AVal.int 16384)) then (aFxEq (aFxAdd (AVal.int 80) (aFxAdd __xal_var_nlen (aFxAdd __xal_var_ilen __xal_var_dlen))) __xal_var_n) else AVal.nil) else AVal.nil) else AVal.nil)))))

@[simp] def otel_raw_guard_raw_extent_ok_p_typed (__xal_var_nlen : Int) (__xal_var_ilen : Int) (__xal_var_dlen : Int) (__xal_var_n : Int) : Bool :=
  ((((decide ((aFxWrap __xal_var_nlen) <= (aFxWrap 1024))) && (decide ((aFxWrap __xal_var_ilen) <= (aFxWrap 2048)))) && (decide ((aFxWrap __xal_var_dlen) <= (aFxWrap 16384)))) && (decide ((aFxWrap (aFxAddInt 80 (aFxAddInt __xal_var_nlen (aFxAddInt __xal_var_ilen __xal_var_dlen)))) = (aFxWrap __xal_var_n))))

/-- Alien type: (fl : Int) -> (rsv : Int) -> (nlen : Int) -> (ilen : Int) -> (dlen : Int) -> (n : Int) -> Bool -/
def otel_raw_guard_raw_hdr_ok_p (__xal_var_fl : AVal) (__xal_var_rsv : AVal) (__xal_var_nlen : AVal) (__xal_var_ilen : AVal) (__xal_var_dlen : AVal) (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_fl) (aGuard (aIn61 __xal_var_rsv) (aGuard (aIn61 __xal_var_nlen) (aGuard (aIn61 __xal_var_ilen) (aGuard (aIn61 __xal_var_dlen) (aGuard (aIn61 __xal_var_n) (if aTruth (otel_raw_guard_raw_flags_ok_p __xal_var_fl) then (if aTruth (aFxEq __xal_var_rsv (AVal.int 0)) then (otel_raw_guard_raw_extent_ok_p __xal_var_nlen __xal_var_ilen __xal_var_dlen __xal_var_n) else AVal.nil) else AVal.nil)))))))

@[simp] def otel_raw_guard_raw_hdr_ok_p_typed (__xal_var_fl : Int) (__xal_var_rsv : Int) (__xal_var_nlen : Int) (__xal_var_ilen : Int) (__xal_var_dlen : Int) (__xal_var_n : Int) : Bool :=
  (if _h : (otel_raw_guard_raw_flags_ok_p_typed __xal_var_fl) then (if _h : (aFxWrap __xal_var_rsv) = (aFxWrap 0) then (otel_raw_guard_raw_extent_ok_p_typed __xal_var_nlen __xal_var_ilen __xal_var_dlen __xal_var_n) else false) else false)

namespace AlienNative

def otel_raw_guard_raw_flags_ok_p (__xal_var_fl : _root_.Int64) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61And ((_root_.AlienTypedPrelude.aFx61ShrLit (__xal_var_fl) 10)) ((_root_.Int64.ofInt ((63 : _root_.Int)))))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61And ((_root_.AlienTypedPrelude.aFx61ShrLit (__xal_var_fl) 21)) ((_root_.Int64.ofInt ((7 : _root_.Int)))))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61And ((_root_.AlienTypedPrelude.aFx61ShrLit (__xal_var_fl) 27)) ((_root_.Int64.ofInt ((31 : _root_.Int)))))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && (((((_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61And ((_root_.AlienTypedPrelude.aFx61ShrLit (__xal_var_fl) 9)) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) || ((_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61And ((_root_.AlienTypedPrelude.aFx61ShrLit (__xal_var_fl) 8)) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) ((_root_.Int64.ofInt ((1 : _root_.Int)))))))) && (((_root_.AlienTypedPrelude.aFx61Le ((_root_.AlienTypedPrelude.aFx61And ((_root_.AlienTypedPrelude.aFx61ShrLit (__xal_var_fl) 16)) ((_root_.Int64.ofInt ((7 : _root_.Int)))))) ((_root_.Int64.ofInt ((5 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Le ((_root_.AlienTypedPrelude.aFx61And ((_root_.AlienTypedPrelude.aFx61ShrLit (__xal_var_fl) 19)) ((_root_.Int64.ofInt ((3 : _root_.Int)))))) ((_root_.Int64.ofInt ((2 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Le ((_root_.AlienTypedPrelude.aFx61And ((_root_.AlienTypedPrelude.aFx61ShrLit (__xal_var_fl) 24)) ((_root_.Int64.ofInt ((7 : _root_.Int)))))) ((_root_.Int64.ofInt ((4 : _root_.Int))))))))))))

theorem otel_raw_guard_raw_flags_ok_p_aval_bridge (__xal_var_fl : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_fl) :
    _root_.OtelRawGuardProofs.otel_raw_guard_raw_flags_ok_p (_root_.AlienTypedPrelude.aOfI64 __xal_var_fl) = _root_.AlienTypedPrelude.aOfBool (otel_raw_guard_raw_flags_ok_p __xal_var_fl) := by
  have _he0 : (_root_.Int64.ofInt 10).toInt = 10 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 10 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 10) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 10) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he1 : (_root_.Int64.ofInt 63).toInt = 63 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl1 : _root_.AlienPrelude.AVal.int 63 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 63) := by rw [_root_.AlienTypedPrelude.aOfI64, _he1]
  have _hb1 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 63) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he2 : (_root_.Int64.ofInt 0).toInt = 0 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl2 : _root_.AlienPrelude.AVal.int 0 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 0) := by rw [_root_.AlienTypedPrelude.aOfI64, _he2]
  have _hb2 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 0) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he3 : (_root_.Int64.ofInt 21).toInt = 21 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl3 : _root_.AlienPrelude.AVal.int 21 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 21) := by rw [_root_.AlienTypedPrelude.aOfI64, _he3]
  have _hb3 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 21) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he4 : (_root_.Int64.ofInt 7).toInt = 7 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl4 : _root_.AlienPrelude.AVal.int 7 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 7) := by rw [_root_.AlienTypedPrelude.aOfI64, _he4]
  have _hb4 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 7) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he5 : (_root_.Int64.ofInt 27).toInt = 27 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl5 : _root_.AlienPrelude.AVal.int 27 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 27) := by rw [_root_.AlienTypedPrelude.aOfI64, _he5]
  have _hb5 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 27) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he6 : (_root_.Int64.ofInt 31).toInt = 31 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl6 : _root_.AlienPrelude.AVal.int 31 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 31) := by rw [_root_.AlienTypedPrelude.aOfI64, _he6]
  have _hb6 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 31) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he7 : (_root_.Int64.ofInt 9).toInt = 9 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl7 : _root_.AlienPrelude.AVal.int 9 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 9) := by rw [_root_.AlienTypedPrelude.aOfI64, _he7]
  have _hb7 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 9) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he8 : (_root_.Int64.ofInt 1).toInt = 1 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl8 : _root_.AlienPrelude.AVal.int 1 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 1) := by rw [_root_.AlienTypedPrelude.aOfI64, _he8]
  have _hb8 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 1) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he9 : (_root_.Int64.ofInt 8).toInt = 8 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl9 : _root_.AlienPrelude.AVal.int 8 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 8) := by rw [_root_.AlienTypedPrelude.aOfI64, _he9]
  have _hb9 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 8) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he10 : (_root_.Int64.ofInt 16).toInt = 16 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl10 : _root_.AlienPrelude.AVal.int 16 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 16) := by rw [_root_.AlienTypedPrelude.aOfI64, _he10]
  have _hb10 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 16) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he11 : (_root_.Int64.ofInt 5).toInt = 5 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl11 : _root_.AlienPrelude.AVal.int 5 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 5) := by rw [_root_.AlienTypedPrelude.aOfI64, _he11]
  have _hb11 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 5) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he12 : (_root_.Int64.ofInt 19).toInt = 19 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl12 : _root_.AlienPrelude.AVal.int 19 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 19) := by rw [_root_.AlienTypedPrelude.aOfI64, _he12]
  have _hb12 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 19) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he13 : (_root_.Int64.ofInt 3).toInt = 3 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl13 : _root_.AlienPrelude.AVal.int 3 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 3) := by rw [_root_.AlienTypedPrelude.aOfI64, _he13]
  have _hb13 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 3) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he14 : (_root_.Int64.ofInt 2).toInt = 2 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl14 : _root_.AlienPrelude.AVal.int 2 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 2) := by rw [_root_.AlienTypedPrelude.aOfI64, _he14]
  have _hb14 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 2) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he15 : (_root_.Int64.ofInt 24).toInt = 24 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl15 : _root_.AlienPrelude.AVal.int 24 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 24) := by rw [_root_.AlienTypedPrelude.aOfI64, _he15]
  have _hb15 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 24) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he16 : (_root_.Int64.ofInt 4).toInt = 4 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl16 : _root_.AlienPrelude.AVal.int 4 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 4) := by rw [_root_.AlienTypedPrelude.aOfI64, _he16]
  have _hb16 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 4) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.OtelRawGuardProofs.otel_raw_guard_raw_flags_ok_p, otel_raw_guard_raw_flags_ok_p, _hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _hl3, _he3, _hb3, _hl4, _he4, _hb4, _hl5, _he5, _hb5, _hl6, _he6, _hb6, _hl7, _he7, _hb7, _hl8, _he8, _hb8, _hl9, _he9, _hb9, _hl10, _he10, _hb10, _hl11, _he11, _hb11, _hl12, _he12, _hb12, _hl13, _he13, _hb13, _hl14, _he14, _hb14, _hl15, _he15, _hb15, _hl16, _he16, _hb16, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _hl3, _he3, _hb3, _hl4, _he4, _hb4, _hl5, _he5, _hb5, _hl6, _he6, _hb6, _hl7, _he7, _hb7, _hl8, _he8, _hb8, _hl9, _he9, _hb9, _hl10, _he10, _hb10, _hl11, _he11, _hb11, _hl12, _he12, _hb12, _hl13, _he13, _hb13, _hl14, _he14, _hb14, _hl15, _he15, _hb15, _hl16, _he16, _hb16, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _hl3, _he3, _hb3, _hl4, _he4, _hb4, _hl5, _he5, _hb5, _hl6, _he6, _hb6, _hl7, _he7, _hb7, _hl8, _he8, _hb8, _hl9, _he9, _hb9, _hl10, _he10, _hb10, _hl11, _he11, _hb11, _hl12, _he12, _hb12, _hl13, _he13, _hb13, _hl14, _he14, _hb14, _hl15, _he15, _hb15, _hl16, _he16, _hb16, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _hl3, _he3, _hb3, _hl4, _he4, _hb4, _hl5, _he5, _hb5, _hl6, _he6, _hb6, _hl7, _he7, _hb7, _hl8, _he8, _hb8, _hl9, _he9, _hb9, _hl10, _he10, _hb10, _hl11, _he11, _hb11, _hl12, _he12, _hb12, _hl13, _he13, _hb13, _hl14, _he14, _hb14, _hl15, _he15, _hb15, _hl16, _he16, _hb16, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def otel_raw_guard_raw_extent_ok_p (__xal_var_nlen : _root_.Int64) (__xal_var_ilen : _root_.Int64) (__xal_var_dlen : _root_.Int64) (__xal_var_n : _root_.Int64) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Le (__xal_var_nlen) ((_root_.Int64.ofInt ((1024 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Le (__xal_var_ilen) ((_root_.Int64.ofInt ((2048 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Le (__xal_var_dlen) ((_root_.Int64.ofInt ((16384 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61Add ((_root_.Int64.ofInt ((80 : _root_.Int)))) ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_nlen) ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_ilen) (__xal_var_dlen))))))) (__xal_var_n))))))

theorem otel_raw_guard_raw_extent_ok_p_aval_bridge (__xal_var_nlen : _root_.Int64) (__xal_var_ilen : _root_.Int64) (__xal_var_dlen : _root_.Int64) (__xal_var_n : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_nlen) (_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_ilen) (_hfx2 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_dlen) (_hfx3 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_n) :
    _root_.OtelRawGuardProofs.otel_raw_guard_raw_extent_ok_p (_root_.AlienTypedPrelude.aOfI64 __xal_var_nlen) (_root_.AlienTypedPrelude.aOfI64 __xal_var_ilen) (_root_.AlienTypedPrelude.aOfI64 __xal_var_dlen) (_root_.AlienTypedPrelude.aOfI64 __xal_var_n) = _root_.AlienTypedPrelude.aOfBool (otel_raw_guard_raw_extent_ok_p __xal_var_nlen __xal_var_ilen __xal_var_dlen __xal_var_n) := by
  have _he0 : (_root_.Int64.ofInt 1024).toInt = 1024 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 1024 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 1024) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 1024) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he1 : (_root_.Int64.ofInt 2048).toInt = 2048 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl1 : _root_.AlienPrelude.AVal.int 2048 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 2048) := by rw [_root_.AlienTypedPrelude.aOfI64, _he1]
  have _hb1 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 2048) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he2 : (_root_.Int64.ofInt 16384).toInt = 16384 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl2 : _root_.AlienPrelude.AVal.int 16384 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 16384) := by rw [_root_.AlienTypedPrelude.aOfI64, _he2]
  have _hb2 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 16384) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he3 : (_root_.Int64.ofInt 80).toInt = 80 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl3 : _root_.AlienPrelude.AVal.int 80 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 80) := by rw [_root_.AlienTypedPrelude.aOfI64, _he3]
  have _hb3 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 80) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.OtelRawGuardProofs.otel_raw_guard_raw_extent_ok_p, otel_raw_guard_raw_extent_ok_p, _hfx0, _hfx1, _hfx2, _hfx3, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _hl3, _he3, _hb3, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hfx2, _hfx3, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _hl3, _he3, _hb3, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hfx2, _hfx3, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _hl3, _he3, _hb3, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hfx2, _hfx3, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _hl3, _he3, _hb3, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def otel_raw_guard_raw_hdr_ok_p (__xal_var_fl : _root_.Int64) (__xal_var_rsv : _root_.Int64) (__xal_var_nlen : _root_.Int64) (__xal_var_ilen : _root_.Int64) (__xal_var_dlen : _root_.Int64) (__xal_var_n : _root_.Int64) : _root_.Bool :=
  (((_root_.OtelRawGuardProofs.AlienNative.otel_raw_guard_raw_flags_ok_p __xal_var_fl)) && (((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_rsv) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((_root_.OtelRawGuardProofs.AlienNative.otel_raw_guard_raw_extent_ok_p __xal_var_nlen __xal_var_ilen __xal_var_dlen __xal_var_n))))

-- [unbridged: manual conditional AVal bridge required; reason: otel_raw_guard_raw_hdr_ok_p outside total auto-bridge fragment]

end AlienNative

end OtelRawGuardProofs
-- END EXTRACTED APP_BIND

namespace OtelRawGuardProofs

open AlienPrelude AlienTypedPrelude

/-- A header word read as an unsigned 32-bit integer. -/
def u32 (x : Int64) : Prop := 0 <= x.toInt /\ x.toInt < 4294967296

-- BEGIN SUPPORT
/-! ## Support: field extraction by shift and mask -/

/-- A nonnegative integer below 2^60 is its own fixnum wrap. -/
private theorem wrap_small {n : Int} (h : 0 <= n /\ n < 1152921504606846976) : aFxWrap n = n :=
  alien_fxWrap_of_bounds (by unfold alienInFix61 aFxHalf; omega)

/-- A nonnegative literal below 2^60 survives the Int64 embedding. -/
private theorem lit {n : Int} (h : 0 <= n /\ n < 1152921504606846976) : (Int64.ofInt n).toInt = n :=
  alien_i64_ofInt_toInt (by omega) (by omega)

/-- Shifting a header word right by k and masking m bits is division and remainder. -/
private theorem field (fl : Int64) (h : u32 fl) (k m : Nat) (hk : k < 32) (hm : m <= 6) :
    (aFx61And (aFx61ShrLit fl (Int.ofNat k)) (Int64.ofInt (Int.ofNat (2 ^ m - 1)))).toInt =
      fl.toInt / 2 ^ k % 2 ^ m := by
  obtain h := h
  have hpow : 2 ^ m <= 64 := Nat.pow_le_pow_right (n := 2) (by omega) hm
  have hpos : 0 < 2 ^ m := Nat.pow_pos (by omega)
  have hx := Int.toNat_of_nonneg h.1
  generalize hv : fl.toInt.toNat = v at hx
  have hvb : v < 4294967296 := by have := h.2; omega
  have hq : v / 2 ^ k <= v := Nat.div_le_self _ _
  have hd : Int.fdiv (v : Int) ((2 : Int) ^ k) = Int.ofNat (v / 2 ^ k) := by
    rw [Int.fdiv_eq_ediv_of_nonneg _ (Int.pow_nonneg (by omega))]; simp
  have hgoal : fl.toInt / 2 ^ k % 2 ^ m = Int.ofNat (v / 2 ^ k % 2 ^ m) := by rw [<- hx]; simp
  rw [hgoal]
  generalize v / 2 ^ k = q at hq hd
  have hs : (aFx61ShrLit fl (Int.ofNat k)).toInt = Int.ofNat q := by
    unfold aFx61ShrLit aFxShrInt
    rw [aFx61OfInt_toInt, <- hx, wrap_small (n := (v : Int)) (by omega),
      wrap_small (n := Int.ofNat k) (by simp only [Int.ofNat_eq_natCast]; omega)]
    have he : (Int.emod (Int.ofNat k) 64).toNat = k := by
      show ((Int.ofNat k) % 64).toNat = k
      simp only [Int.ofNat_eq_natCast]; omega
    simp only [he]
    rw [hd, wrap_small (n := Int.ofNat q) (by simp only [Int.ofNat_eq_natCast]; omega),
      wrap_small (by simp only [Int.ofNat_eq_natCast]; omega)]
  have hmask : (Int64.ofInt (Int.ofNat (2 ^ m - 1))).toInt = Int.ofNat (2 ^ m - 1) :=
    lit (by simp only [Int.ofNat_eq_natCast]; omega)
  unfold aFx61And aFxAndInt
  rw [aFx61OfInt_toInt, hs, hmask]
  have e1 : (Int.emod (Int.ofNat q) aFxModVal).toNat = q := by
    show ((Int.ofNat q) % aFxModVal).toNat = _
    unfold aFxModVal; simp only [Int.ofNat_eq_natCast]; omega
  have e2 : (Int.emod (Int.ofNat (2 ^ m - 1)) aFxModVal).toNat = 2 ^ m - 1 := by
    show ((Int.ofNat (2 ^ m - 1)) % aFxModVal).toNat = _
    unfold aFxModVal; simp only [Int.ofNat_eq_natCast]; omega
  rw [e1, e2, Nat.and_two_pow_sub_one_eq_mod]
  have hr : q % 2 ^ m < 2 ^ m := Nat.mod_lt _ hpos
  rw [wrap_small (n := Int.ofNat (q % 2 ^ m)) (by simp only [Int.ofNat_eq_natCast]; omega),
    wrap_small (by simp only [Int.ofNat_eq_natCast]; omega)]

/-- The section sum of three 32-bit lengths and the header does not wrap. -/
private theorem extent_sum (nlen ilen dlen : Int64) (h1 : u32 nlen) (h2 : u32 ilen) (h3 : u32 dlen) :
    (aFx61Add (Int64.ofInt 80) (aFx61Add nlen (aFx61Add ilen dlen))).toInt =
      80 + (nlen.toInt + (ilen.toInt + dlen.toInt)) := by
  unfold u32 at h1 h2 h3
  have l80 : (Int64.ofInt 80).toInt = 80 := lit (by omega)
  unfold aFx61Add aFxAddInt
  simp only [aFx61OfInt_toInt, l80]
  rw [wrap_small (n := ilen.toInt) (by omega), wrap_small (n := dlen.toInt) (by omega),
    wrap_small (n := nlen.toInt) (by omega), wrap_small (n := 80) (by omega)]
  repeat rw [wrap_small (n := ilen.toInt + dlen.toInt) (by omega)]
  repeat rw [wrap_small (n := nlen.toInt + (ilen.toInt + dlen.toInt)) (by omega)]
  repeat rw [wrap_small (n := 80 + (nlen.toInt + (ilen.toInt + dlen.toInt))) (by omega)]

-- BEGIN CLAIMS
/-! ## Claims over the shipped `raw-hdr-ok-p`, `raw-flags-ok-p` and `raw-extent-ok-p` -/

/-- A set reserved flag bit in 10..15 rejects the record. -/
theorem header_rejects_reserved_low (fl rsv nlen ilen dlen n : Int64) (h : u32 fl)
    (hbad : Not (fl.toInt / 1024 % 64 = 0)) :
    AlienNative.otel_raw_guard_raw_hdr_ok_p fl rsv nlen ilen dlen n = false := by
  have f : (aFx61And (aFx61ShrLit fl 10) (Int64.ofInt 63)).toInt = fl.toInt / 1024 % 64 :=
    field fl h 10 6 (by decide) (by decide)
  have e : aFx61Eq (aFx61And (aFx61ShrLit fl 10) (Int64.ofInt 63)) (Int64.ofInt 0) = false := by
    unfold aFx61Eq; rw [f, lit (by omega)]; exact decide_eq_false hbad
  unfold AlienNative.otel_raw_guard_raw_hdr_ok_p AlienNative.otel_raw_guard_raw_flags_ok_p
  rw [e]; simp only [Bool.false_and]

/-- A set reserved flag bit in 21..23 rejects the record. -/
theorem header_rejects_reserved_mid (fl rsv nlen ilen dlen n : Int64) (h : u32 fl)
    (hbad : Not (fl.toInt / 2097152 % 8 = 0)) :
    AlienNative.otel_raw_guard_raw_hdr_ok_p fl rsv nlen ilen dlen n = false := by
  have f : (aFx61And (aFx61ShrLit fl 21) (Int64.ofInt 7)).toInt = fl.toInt / 2097152 % 8 :=
    field fl h 21 3 (by decide) (by decide)
  have e : aFx61Eq (aFx61And (aFx61ShrLit fl 21) (Int64.ofInt 7)) (Int64.ofInt 0) = false := by
    unfold aFx61Eq; rw [f, lit (by omega)]; exact decide_eq_false hbad
  unfold AlienNative.otel_raw_guard_raw_hdr_ok_p AlienNative.otel_raw_guard_raw_flags_ok_p
  rw [e]; simp only [Bool.false_and, Bool.and_false]

/-- A set reserved flag bit in 27..31 rejects the record. -/
theorem header_rejects_reserved_high (fl rsv nlen ilen dlen n : Int64) (h : u32 fl)
    (hbad : Not (fl.toInt / 134217728 % 32 = 0)) :
    AlienNative.otel_raw_guard_raw_hdr_ok_p fl rsv nlen ilen dlen n = false := by
  have f : (aFx61And (aFx61ShrLit fl 27) (Int64.ofInt 31)).toInt = fl.toInt / 134217728 % 32 :=
    field fl h 27 5 (by decide) (by decide)
  have e : aFx61Eq (aFx61And (aFx61ShrLit fl 27) (Int64.ofInt 31)) (Int64.ofInt 0) = false := by
    unfold aFx61Eq; rw [f, lit (by omega)]; exact decide_eq_false hbad
  unfold AlienNative.otel_raw_guard_raw_hdr_ok_p AlienNative.otel_raw_guard_raw_flags_ok_p
  rw [e]; simp only [Bool.false_and, Bool.and_false]

/-- IS_REMOTE (bit 9) without HAS_IS_REMOTE (bit 8) rejects the record: remote implies presence. -/
theorem header_rejects_remote_without_presence (fl rsv nlen ilen dlen n : Int64) (h : u32 fl)
    (hrem : fl.toInt / 512 % 2 = 1) (hhas : fl.toInt / 256 % 2 = 0) :
    AlienNative.otel_raw_guard_raw_hdr_ok_p fl rsv nlen ilen dlen n = false := by
  have f9 : (aFx61And (aFx61ShrLit fl 9) (Int64.ofInt 1)).toInt = fl.toInt / 512 % 2 :=
    field fl h 9 1 (by decide) (by decide)
  have f8 : (aFx61And (aFx61ShrLit fl 8) (Int64.ofInt 1)).toInt = fl.toInt / 256 % 2 :=
    field fl h 8 1 (by decide) (by decide)
  have e9 : aFx61Eq (aFx61And (aFx61ShrLit fl 9) (Int64.ofInt 1)) (Int64.ofInt 0) = false := by
    unfold aFx61Eq; rw [f9, lit (by omega)]; exact decide_eq_false (by omega)
  have e8 : aFx61Eq (aFx61And (aFx61ShrLit fl 8) (Int64.ofInt 1)) (Int64.ofInt 1) = false := by
    unfold aFx61Eq; rw [f8, lit (by omega)]; exact decide_eq_false (by omega)
  unfold AlienNative.otel_raw_guard_raw_hdr_ok_p AlienNative.otel_raw_guard_raw_flags_ok_p
  rw [e9, e8]; simp only [Bool.or_self, Bool.false_and, Bool.and_false]

/-- A span kind above CONSUMER (5) rejects the record. -/
theorem header_rejects_span_kind_above_5 (fl rsv nlen ilen dlen n : Int64) (h : u32 fl)
    (hbad : 5 < fl.toInt / 65536 % 8) : AlienNative.otel_raw_guard_raw_hdr_ok_p fl rsv nlen ilen dlen n = false := by
  have f : (aFx61And (aFx61ShrLit fl 16) (Int64.ofInt 7)).toInt = fl.toInt / 65536 % 8 :=
    field fl h 16 3 (by decide) (by decide)
  have e : aFx61Le (aFx61And (aFx61ShrLit fl 16) (Int64.ofInt 7)) (Int64.ofInt 5) = false := by
    unfold aFx61Le; rw [f, lit (by omega)]; exact decide_eq_false (by omega)
  unfold AlienNative.otel_raw_guard_raw_hdr_ok_p AlienNative.otel_raw_guard_raw_flags_ok_p
  rw [e]; simp only [Bool.false_and, Bool.and_false]

/-- A status code above ERROR (2) rejects the record. -/
theorem header_rejects_status_above_2 (fl rsv nlen ilen dlen n : Int64) (h : u32 fl)
    (hbad : 2 < fl.toInt / 524288 % 4) : AlienNative.otel_raw_guard_raw_hdr_ok_p fl rsv nlen ilen dlen n = false := by
  have f : (aFx61And (aFx61ShrLit fl 19) (Int64.ofInt 3)).toInt = fl.toInt / 524288 % 4 :=
    field fl h 19 2 (by decide) (by decide)
  have e : aFx61Le (aFx61And (aFx61ShrLit fl 19) (Int64.ofInt 3)) (Int64.ofInt 2) = false := by
    unfold aFx61Le; rw [f, lit (by omega)]; exact decide_eq_false (by omega)
  unfold AlienNative.otel_raw_guard_raw_hdr_ok_p AlienNative.otel_raw_guard_raw_flags_ok_p
  rw [e]; simp only [Bool.false_and, Bool.and_false]

/-- An inline attribute count above 4 rejects the record. -/
theorem header_rejects_inline_count_above_4 (fl rsv nlen ilen dlen n : Int64) (h : u32 fl)
    (hbad : 4 < fl.toInt / 16777216 % 8) : AlienNative.otel_raw_guard_raw_hdr_ok_p fl rsv nlen ilen dlen n = false := by
  have f : (aFx61And (aFx61ShrLit fl 24) (Int64.ofInt 7)).toInt = fl.toInt / 16777216 % 8 :=
    field fl h 24 3 (by decide) (by decide)
  have e : aFx61Le (aFx61And (aFx61ShrLit fl 24) (Int64.ofInt 7)) (Int64.ofInt 4) = false := by
    unfold aFx61Le; rw [f, lit (by omega)]; exact decide_eq_false (by omega)
  unfold AlienNative.otel_raw_guard_raw_hdr_ok_p AlienNative.otel_raw_guard_raw_flags_ok_p
  rw [e]; simp only [Bool.false_and, Bool.and_false]

/-- A nonzero reserved header word rejects the record. -/
theorem header_rejects_reserved_word (fl rsv nlen ilen dlen n : Int64) (hbad : Not (rsv.toInt = 0)) :
    AlienNative.otel_raw_guard_raw_hdr_ok_p fl rsv nlen ilen dlen n = false := by
  have e : aFx61Eq rsv (Int64.ofInt 0) = false := by
    unfold aFx61Eq; rw [lit (by omega)]; exact decide_eq_false hbad
  unfold AlienNative.otel_raw_guard_raw_hdr_ok_p
  rw [e, Bool.false_and, Bool.and_false]

/-- An accepted record is exactly its 80-byte header plus the three sections: no short read, no trailing bytes. -/
theorem header_extent_exact (fl rsv nlen ilen dlen n : Int64) (h1 : u32 nlen) (h2 : u32 ilen) (h3 : u32 dlen)
    (hok : AlienNative.otel_raw_guard_raw_hdr_ok_p fl rsv nlen ilen dlen n = true) :
    n.toInt = 80 + nlen.toInt + ilen.toInt + dlen.toInt := by
  unfold AlienNative.otel_raw_guard_raw_hdr_ok_p AlienNative.otel_raw_guard_raw_extent_ok_p at hok
  simp only [Bool.and_eq_true] at hok
  have hsum := hok.2.2.2.2.2
  unfold aFx61Eq at hsum
  rw [extent_sum nlen ilen dlen h1 h2 h3] at hsum
  have := of_decide_eq_true hsum
  omega

/-- An accepted record has every section within its cap, so it holds between 80 and 19536 bytes. -/
theorem header_size_bound (fl rsv nlen ilen dlen n : Int64) (h1 : u32 nlen) (h2 : u32 ilen) (h3 : u32 dlen)
    (hok : AlienNative.otel_raw_guard_raw_hdr_ok_p fl rsv nlen ilen dlen n = true) :
    nlen.toInt <= 1024 /\ ilen.toInt <= 2048 /\ dlen.toInt <= 16384 /\ 80 <= n.toInt /\ n.toInt <= 19536 := by
  unfold AlienNative.otel_raw_guard_raw_hdr_ok_p AlienNative.otel_raw_guard_raw_extent_ok_p at hok
  simp only [Bool.and_eq_true] at hok
  have hsum := hok.2.2.2.2.2
  unfold aFx61Eq at hsum
  rw [extent_sum nlen ilen dlen h1 h2 h3] at hsum
  have hs := of_decide_eq_true hsum
  have c1 := of_decide_eq_true hok.2.2.1
  have c2 := of_decide_eq_true hok.2.2.2.1
  have c3 := of_decide_eq_true hok.2.2.2.2.1
  rw [lit (by omega)] at c1 c2 c3
  unfold u32 at h1 h2 h3
  omega

/-- Acceptance is exactly the documented header rule: nothing valid is lost. -/
theorem header_accept_exact (fl rsv nlen ilen dlen n : Int64) (h : u32 fl) (h1 : u32 nlen) (h2 : u32 ilen)
    (h3 : u32 dlen) :
    AlienNative.otel_raw_guard_raw_hdr_ok_p fl rsv nlen ilen dlen n =
      decide ((fl.toInt / 1024 % 64 = 0 /\ fl.toInt / 2097152 % 8 = 0 /\ fl.toInt / 134217728 % 32 = 0 /\
        (fl.toInt / 512 % 2 = 1 -> fl.toInt / 256 % 2 = 1) /\
        fl.toInt / 65536 % 8 <= 5 /\ fl.toInt / 524288 % 4 <= 2 /\ fl.toInt / 16777216 % 8 <= 4) /\
        rsv.toInt = 0 /\ nlen.toInt <= 1024 /\ ilen.toInt <= 2048 /\ dlen.toInt <= 16384 /\
        n.toInt = 80 + nlen.toInt + ilen.toInt + dlen.toInt) := by
  have f10 : (aFx61And (aFx61ShrLit fl 10) (Int64.ofInt 63)).toInt = fl.toInt / 1024 % 64 :=
    field fl h 10 6 (by decide) (by decide)
  have f21 : (aFx61And (aFx61ShrLit fl 21) (Int64.ofInt 7)).toInt = fl.toInt / 2097152 % 8 :=
    field fl h 21 3 (by decide) (by decide)
  have f27 : (aFx61And (aFx61ShrLit fl 27) (Int64.ofInt 31)).toInt = fl.toInt / 134217728 % 32 :=
    field fl h 27 5 (by decide) (by decide)
  have f9 : (aFx61And (aFx61ShrLit fl 9) (Int64.ofInt 1)).toInt = fl.toInt / 512 % 2 :=
    field fl h 9 1 (by decide) (by decide)
  have f8 : (aFx61And (aFx61ShrLit fl 8) (Int64.ofInt 1)).toInt = fl.toInt / 256 % 2 :=
    field fl h 8 1 (by decide) (by decide)
  have f16 : (aFx61And (aFx61ShrLit fl 16) (Int64.ofInt 7)).toInt = fl.toInt / 65536 % 8 :=
    field fl h 16 3 (by decide) (by decide)
  have f19 : (aFx61And (aFx61ShrLit fl 19) (Int64.ofInt 3)).toInt = fl.toInt / 524288 % 4 :=
    field fl h 19 2 (by decide) (by decide)
  have f24 : (aFx61And (aFx61ShrLit fl 24) (Int64.ofInt 7)).toInt = fl.toInt / 16777216 % 8 :=
    field fl h 24 3 (by decide) (by decide)
  apply Bool.eq_iff_iff.mpr
  unfold AlienNative.otel_raw_guard_raw_hdr_ok_p AlienNative.otel_raw_guard_raw_flags_ok_p
    AlienNative.otel_raw_guard_raw_extent_ok_p aFx61Eq aFx61Le
  rw [f10, f21, f27, f9, f8, f16, f19, f24, extent_sum nlen ilen dlen h1 h2 h3, lit (n := 0) (by omega),
    lit (n := 1) (by omega), lit (n := 5) (by omega), lit (n := 2) (by omega), lit (n := 4) (by omega),
    lit (n := 1024) (by omega), lit (n := 2048) (by omega), lit (n := 16384) (by omega)]
  simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]
  omega

/-! ## Representation bridge

The link to the runtime value model that the extractor leaves open for `raw-hdr-ok-p`. It holds for whatever the
source says, so no production fault can break it. It is private and not counted as a claim. -/

private theorem hdr_ok_bridge [AValModel] (fl rsv nlen ilen dlen n : Int64) (h1 : alienInFix61I64 fl)
    (h2 : alienInFix61I64 rsv) (h3 : alienInFix61I64 nlen) (h4 : alienInFix61I64 ilen) (h5 : alienInFix61I64 dlen)
    (h6 : alienInFix61I64 n) :
    otel_raw_guard_raw_hdr_ok_p (aOfI64 fl) (aOfI64 rsv) (aOfI64 nlen) (aOfI64 ilen) (aOfI64 dlen) (aOfI64 n) =
      aOfBool (AlienNative.otel_raw_guard_raw_hdr_ok_p fl rsv nlen ilen dlen n) := by
  have z : AVal.int 0 = aOfI64 (Int64.ofInt 0) := by rw [aOfI64, lit (by omega)]
  have f0 : alienInFix61I64 (Int64.ofInt 0) :=
    alien_inFix61I64_ofInt _ (by unfold aFxHalf; omega) (by unfold aFxHalf; omega)
  have both : forall a b : Bool, (if a = true then aOfBool b else AVal.nil) = aOfBool (a && b) := by
    intro a b; cases a <;> cases b <;> rfl
  simp only [otel_raw_guard_raw_hdr_ok_p, AlienNative.otel_raw_guard_raw_hdr_ok_p, z, aIn61_aOfI64 h1,
    aIn61_aOfI64 h2, aIn61_aOfI64 h3, aIn61_aOfI64 h4, aIn61_aOfI64 h5, aIn61_aOfI64 h6, aGuard, reduceIte,
    AlienNative.otel_raw_guard_raw_flags_ok_p_aval_bridge fl h1,
    AlienNative.otel_raw_guard_raw_extent_ok_p_aval_bridge nlen ilen dlen n h3 h4 h5 h6, aFxEq_aOfI64 _ _ h2 f0,
    aTruth_aOfBool, both]

end OtelRawGuardProofs
