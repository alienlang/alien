-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace NoiseExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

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

end NoiseExtracted
