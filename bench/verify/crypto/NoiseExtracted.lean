-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace NoiseExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

/-- Alien type: Int -/
def noise_max_message_len : AVal :=
  (aRet61 (AVal.int 65535))

def noise_max_message_len_int : Int :=
  65535

@[simp] def noise_max_message_len_typed : Int :=
  65535

/-- Alien type: Int -/
def noise_max_transport_plaintext : AVal :=
  (aRet61 (AVal.int 65519))

def noise_max_transport_plaintext_int : Int :=
  65519

@[simp] def noise_max_transport_plaintext_typed : Int :=
  65519

/-- Alien type: Int -/
def noise_max_prologue_len : AVal :=
  (aRet61 (AVal.int 65536))

def noise_max_prologue_len_int : Int :=
  65536

@[simp] def noise_max_prologue_len_typed : Int :=
  65536

/-- Alien type: Int -/
def u32_max : AVal :=
  (aRet61 (AVal.int 4294967295))

def u32_max_int : Int :=
  4294967295

@[simp] def u32_max_typed : Int :=
  4294967295

/-- Alien type: (alg : AVal) -> Int -/
def hash_len (__xal_var_alg : AVal) : AVal :=
  (aGuardTy (aIsSym __xal_var_alg) __xal_var_alg (aRet61 (if aTruth (aEq __xal_var_alg (AVal.sym "blake2b")) then (AVal.int 64) else (AVal.int 32))))

@[simp] def hash_len_typed (__xal_var_alg : AVal) : Int :=
  (if _h : __xal_var_alg = (AVal.sym "blake2b") then 64 else 32)

/-- Alien type: (alg : AVal) -> Bool -/
def cipher_alg_valid_p (__xal_var_alg : AVal) : AVal :=
  (aGuardTy (aIsSym __xal_var_alg) __xal_var_alg (let __xal_or := (aEq __xal_var_alg (AVal.sym "chachapoly")); if aTruth __xal_or then __xal_or else (aEq __xal_var_alg (AVal.sym "aesgcm"))))

@[simp] def cipher_alg_valid_p_typed (__xal_var_alg : AVal) : Bool :=
  ((decide (__xal_var_alg = (AVal.sym "chachapoly"))) || (decide (__xal_var_alg = (AVal.sym "aesgcm"))))

/-- Alien type: (hi : Int) -> (lo : Int) -> Bool -/
def nonce_halves_valid_p (__xal_var_hi : AVal) (__xal_var_lo : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hi) (aGuard (aIn61 __xal_var_lo) (if aTruth (aFxGe __xal_var_hi (AVal.int 0)) then (if aTruth (aFxLe __xal_var_hi u32_max) then (if aTruth (aFxGe __xal_var_lo (AVal.int 0)) then (aFxLe __xal_var_lo u32_max) else AVal.nil) else AVal.nil) else AVal.nil)))

@[simp] def nonce_halves_valid_p_typed (__xal_var_hi : Int) (__xal_var_lo : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_hi) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_hi) <= (aFxWrap u32_max_typed) then (if _h : (aFxWrap __xal_var_lo) >= (aFxWrap 0) then (decide ((aFxWrap __xal_var_lo) <= (aFxWrap u32_max_typed))) else false) else false) else false)

/-- Alien type: (n_hi : Int) -> (n_lo : Int) -> Bool -/
def nonce_exhausted_p (__xal_var_n_45_hi : AVal) (__xal_var_n_45_lo : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n_45_hi) (aGuard (aIn61 __xal_var_n_45_lo) (if aTruth (aFxEq __xal_var_n_45_hi u32_max) then (aFxEq __xal_var_n_45_lo u32_max) else AVal.nil)))

@[simp] def nonce_exhausted_p_typed (__xal_var_n_45_hi : Int) (__xal_var_n_45_lo : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_n_45_hi) = (aFxWrap u32_max_typed) then (decide ((aFxWrap __xal_var_n_45_lo) = (aFxWrap u32_max_typed))) else false)

/-- Alien type: (x : Int) -> Int -/
def bswap32 (__xal_var_x : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aRet61 (aFxOr (aFxShl (aFxAnd __xal_var_x (AVal.int 255)) (AVal.int 24)) (aFxOr (aFxShl (aFxAnd (aFxShr __xal_var_x (AVal.int 8)) (AVal.int 255)) (AVal.int 16)) (aFxOr (aFxShl (aFxAnd (aFxShr __xal_var_x (AVal.int 16)) (AVal.int 255)) (AVal.int 8)) (aFxAnd (aFxShr __xal_var_x (AVal.int 24)) (AVal.int 255)))))))

def bswap32_int (__xal_var_x : Int) : Int :=
  (aFxOrInt (aFxShlInt (aFxAndInt __xal_var_x 255) 24) (aFxOrInt (aFxShlInt (aFxAndInt (aFxShrInt __xal_var_x 8) 255) 16) (aFxOrInt (aFxShlInt (aFxAndInt (aFxShrInt __xal_var_x 16) 255) 8) (aFxAndInt (aFxShrInt __xal_var_x 24) 255))))

@[simp] def bswap32_typed (__xal_var_x : Int) : Int :=
  (aFxOrInt (aFxShlInt (aFxAndInt __xal_var_x 255) 24) (aFxOrInt (aFxShlInt (aFxAndInt (aFxShrInt __xal_var_x 8) 255) 16) (aFxOrInt (aFxShlInt (aFxAndInt (aFxShrInt __xal_var_x 16) 255) 8) (aFxAndInt (aFxShrInt __xal_var_x 24) 255))))

/-- Alien type: (pat : AVal) -> Int -/
def pattern_msg_count (__xal_var_pat : AVal) : AVal :=
  (aGuardTy (aIsSym __xal_var_pat) __xal_var_pat (aRet61 (if aTruth (aEq __xal_var_pat (AVal.sym "xx")) then (AVal.int 3) else (AVal.int 2))))

@[simp] def pattern_msg_count_typed (__xal_var_pat : AVal) : Int :=
  (if _h : __xal_var_pat = (AVal.sym "xx") then 3 else 2)

/-- Alien type: (pat : AVal) -> (idx : Int) -> List AVal -/
def pattern_tokens (__xal_var_pat : AVal) (__xal_var_idx : AVal) : AVal :=
  (aGuardTy (aIsSym __xal_var_pat) __xal_var_pat (aGuard (aIn61 __xal_var_idx) (let __xal_ret := (if aTruth (aEq __xal_var_pat (AVal.sym "xx")) then (if aTruth (aFxEq __xal_var_idx (AVal.int 0)) then (aList [(AVal.sym "e")]) else (if aTruth (aFxEq __xal_var_idx (AVal.int 1)) then (aList [(AVal.sym "e"), (AVal.sym "ee"), (AVal.sym "s"), (AVal.sym "es")]) else (aList [(AVal.sym "s"), (AVal.sym "se")]))) else (if aTruth (aEq __xal_var_pat (AVal.sym "ik")) then (if aTruth (aFxEq __xal_var_idx (AVal.int 0)) then (aList [(AVal.sym "e"), (AVal.sym "es"), (AVal.sym "s"), (AVal.sym "ss")]) else (aList [(AVal.sym "e"), (AVal.sym "ee"), (AVal.sym "se")])) else (if aTruth (aFxEq __xal_var_idx (AVal.int 0)) then (aList [(AVal.sym "e"), (AVal.sym "es")]) else (aList [(AVal.sym "e"), (AVal.sym "ee")])))); (aGuardTy (aIsList __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (alg : AVal) -> Int -/
def slot_aead_alg (__xal_var_alg : AVal) : AVal :=
  (aGuardTy (aIsSym __xal_var_alg) __xal_var_alg (aRet61 (if aTruth (aEq __xal_var_alg (AVal.sym "aesgcm")) then (AVal.int 2) else (AVal.int 3))))

@[simp] def slot_aead_alg_typed (__xal_var_alg : AVal) : Int :=
  (if _h : __xal_var_alg = (AVal.sym "aesgcm") then 2 else 3)

/-- Alien type: (hi : Int) -> (lo : Int) -> AVal -/
def inc_nonce_pair (__xal_var_hi : AVal) (__xal_var_lo : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hi) (aGuard (aIn61 __xal_var_lo) (let __xal_ret := (if aTruth (aFxEq __xal_var_lo u32_max) then (aCons (aFxAdd __xal_var_hi (AVal.int 1)) (AVal.int 0)) else (aCons __xal_var_hi (aFxAdd __xal_var_lo (AVal.int 1)))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (toks : List AVal) -> (has_k : Bool) -> (acc : Int) -> Int -/
def write_overhead (fuel : Nat) (__xal_var_toks : AVal) (__xal_var_has_45_k : AVal) (__xal_var_acc : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_toks) __xal_var_toks (aGuard (aIn61 __xal_var_acc) (aRet61 (if aTruth (aNull __xal_var_toks) then (aFxAdd __xal_var_acc (if aTruth __xal_var_has_45_k then (AVal.int 16) else (AVal.int 0))) else (let __xal_var_tk := (aCar __xal_var_toks); (if aTruth (aEq __xal_var_tk (AVal.sym "e")) then (write_overhead fuel (aCdr __xal_var_toks) __xal_var_has_45_k (aFxAdd __xal_var_acc (AVal.int 32))) else (if aTruth (aEq __xal_var_tk (AVal.sym "s")) then (write_overhead fuel (aCdr __xal_var_toks) __xal_var_has_45_k (aFxAdd __xal_var_acc (if aTruth __xal_var_has_45_k then (AVal.int 48) else (AVal.int 32)))) else (write_overhead fuel (aCdr __xal_var_toks) aTrue __xal_var_acc))))))))

namespace AlienNative

def noise_max_message_len : _root_.Int64 :=
  (_root_.Int64.ofInt ((65535 : _root_.Int)))

theorem noise_max_message_len_aval_bridge :
    _root_.NoiseExtracted.noise_max_message_len = _root_.AlienTypedPrelude.aOfI64 (noise_max_message_len) := by
  have _he0 : (_root_.Int64.ofInt 65535).toInt = 65535 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 65535 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 65535) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 65535) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.NoiseExtracted.noise_max_message_len, noise_max_message_len, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def noise_max_transport_plaintext : _root_.Int64 :=
  (_root_.Int64.ofInt ((65519 : _root_.Int)))

theorem noise_max_transport_plaintext_aval_bridge :
    _root_.NoiseExtracted.noise_max_transport_plaintext = _root_.AlienTypedPrelude.aOfI64 (noise_max_transport_plaintext) := by
  have _he0 : (_root_.Int64.ofInt 65519).toInt = 65519 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 65519 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 65519) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 65519) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.NoiseExtracted.noise_max_transport_plaintext, noise_max_transport_plaintext, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def noise_max_prologue_len : _root_.Int64 :=
  (_root_.Int64.ofInt ((65536 : _root_.Int)))

theorem noise_max_prologue_len_aval_bridge :
    _root_.NoiseExtracted.noise_max_prologue_len = _root_.AlienTypedPrelude.aOfI64 (noise_max_prologue_len) := by
  have _he0 : (_root_.Int64.ofInt 65536).toInt = 65536 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 65536 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 65536) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 65536) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.NoiseExtracted.noise_max_prologue_len, noise_max_prologue_len, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def u32_max : _root_.Int64 :=
  (_root_.Int64.ofInt ((4294967295 : _root_.Int)))

theorem u32_max_aval_bridge :
    _root_.NoiseExtracted.u32_max = _root_.AlienTypedPrelude.aOfI64 (u32_max) := by
  have _he0 : (_root_.Int64.ofInt 4294967295).toInt = 4294967295 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 4294967295 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 4294967295) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 4294967295) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.NoiseExtracted.u32_max, u32_max, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

-- [alien-lean --typed] omitted NoiseExtracted.AlienNative.hash_len: unsupported parameter or return type
-- [alien-lean --typed] omitted NoiseExtracted.AlienNative.cipher_alg_valid_p: unsupported parameter or return type
def nonce_halves_valid_p (__xal_var_hi : _root_.Int64) (__xal_var_lo : _root_.Int64) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_hi) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Le (__xal_var_hi) (_root_.NoiseExtracted.AlienNative.u32_max))) && (((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_lo) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Le (__xal_var_lo) (_root_.NoiseExtracted.AlienNative.u32_max))))))

-- [unbridged: manual conditional AVal bridge required; reason: nonce_halves_valid_p outside total auto-bridge fragment]

def nonce_exhausted_p (__xal_var_n_45_hi : _root_.Int64) (__xal_var_n_45_lo : _root_.Int64) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_n_45_hi) (_root_.NoiseExtracted.AlienNative.u32_max))) && ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_n_45_lo) (_root_.NoiseExtracted.AlienNative.u32_max))))

-- [unbridged: manual conditional AVal bridge required; reason: nonce_exhausted_p outside total auto-bridge fragment]

def bswap32 (__xal_var_x : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61Or ((_root_.AlienTypedPrelude.aFx61ShlLit ((_root_.AlienTypedPrelude.aFx61And (__xal_var_x) ((_root_.Int64.ofInt ((255 : _root_.Int)))))) 24)) ((_root_.AlienTypedPrelude.aFx61Or ((_root_.AlienTypedPrelude.aFx61ShlLit ((_root_.AlienTypedPrelude.aFx61And ((_root_.AlienTypedPrelude.aFx61ShrLit (__xal_var_x) 8)) ((_root_.Int64.ofInt ((255 : _root_.Int)))))) 16)) ((_root_.AlienTypedPrelude.aFx61Or ((_root_.AlienTypedPrelude.aFx61ShlLit ((_root_.AlienTypedPrelude.aFx61And ((_root_.AlienTypedPrelude.aFx61ShrLit (__xal_var_x) 16)) ((_root_.Int64.ofInt ((255 : _root_.Int)))))) 8)) ((_root_.AlienTypedPrelude.aFx61And ((_root_.AlienTypedPrelude.aFx61ShrLit (__xal_var_x) 24)) ((_root_.Int64.ofInt ((255 : _root_.Int)))))))))))

theorem bswap32_aval_bridge (__xal_var_x : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_x) :
    _root_.NoiseExtracted.bswap32 (_root_.AlienTypedPrelude.aOfI64 __xal_var_x) = _root_.AlienTypedPrelude.aOfI64 (bswap32 __xal_var_x) := by
  have _he0 : (_root_.Int64.ofInt 255).toInt = 255 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 255 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 255) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 255) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he1 : (_root_.Int64.ofInt 24).toInt = 24 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl1 : _root_.AlienPrelude.AVal.int 24 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 24) := by rw [_root_.AlienTypedPrelude.aOfI64, _he1]
  have _hb1 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 24) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he2 : (_root_.Int64.ofInt 8).toInt = 8 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl2 : _root_.AlienPrelude.AVal.int 8 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 8) := by rw [_root_.AlienTypedPrelude.aOfI64, _he2]
  have _hb2 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 8) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he3 : (_root_.Int64.ofInt 16).toInt = 16 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl3 : _root_.AlienPrelude.AVal.int 16 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 16) := by rw [_root_.AlienTypedPrelude.aOfI64, _he3]
  have _hb3 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 16) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.NoiseExtracted.bswap32, bswap32, _hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _hl3, _he3, _hb3, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _hl3, _he3, _hb3, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _hl3, _he3, _hb3, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _hl3, _he3, _hb3, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

-- [alien-lean --typed] omitted NoiseExtracted.AlienNative.pattern_msg_count: unsupported parameter or return type
-- [alien-lean --typed] omitted NoiseExtracted.AlienNative.pattern_tokens: unsupported parameter or return type
-- [alien-lean --typed] omitted NoiseExtracted.AlienNative.slot_aead_alg: unsupported parameter or return type
-- [alien-lean --typed] omitted NoiseExtracted.AlienNative.inc_nonce_pair: unsupported body expression or callee
-- [alien-lean --typed] omitted NoiseExtracted.AlienNative.write_overhead: unsupported recursive signature type
end AlienNative

end NoiseExtracted
