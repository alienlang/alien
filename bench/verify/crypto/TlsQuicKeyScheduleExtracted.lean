-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace TlsQuicKeyScheduleExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

structure Word64 where
  hi : Int
  lo : Int
  deriving Repr, DecidableEq

@[simp] def make_word64 (__xal_var_hi : AVal) (__xal_var_lo : AVal) : AVal := (aGuard (aIn64 __xal_var_hi) (aGuard (aIn64 __xal_var_lo) (AVal.rawStruct 0 "__struct_word64" [__xal_var_hi, __xal_var_lo])))
@[simp] def word64_p : AVal -> AVal
  | AVal.rawStruct 0 "__struct_word64" [_, _] => aTrue
  | _ => AVal.nil
@[simp] def word64_hi (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsRawStruct 0 "__struct_word64" 2) v) v (aVecRef v (AVal.int 1))
@[simp] def word64_with_hi (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_word64" 2) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def word64_lo (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsRawStruct 0 "__struct_word64" 2) v) v (aVecRef v (AVal.int 2))
@[simp] def word64_with_lo (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_word64" 2) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 2) nv))

structure Qkeyup where
  tx_sec : List UInt8
  rx_sec : List UInt8
  tx_phase : Int
  rx_phase : Int
  updates : Int
  first_tx_pn : Int
  first_rx_pn : Int
  prev_rx_key : List UInt8
  prev_rx_iv : List UInt8
  tx_pkts : Int
  rx_fails : Int
  integ_limit : Int
  conf_limit : Int
  deriving Repr, DecidableEq

@[simp] def make_qkeyup (__xal_var_tx_45_sec : AVal) (__xal_var_rx_45_sec : AVal) (__xal_var_tx_45_phase : AVal) (__xal_var_rx_45_phase : AVal) (__xal_var_updates : AVal) (__xal_var_first_45_tx_45_pn : AVal) (__xal_var_first_45_rx_45_pn : AVal) (__xal_var_prev_45_rx_45_key : AVal) (__xal_var_prev_45_rx_45_iv : AVal) (__xal_var_tx_45_pkts : AVal) (__xal_var_rx_45_fails : AVal) (__xal_var_integ_45_limit : AVal) (__xal_var_conf_45_limit : AVal) : AVal := (aGuardTy (aIsStr __xal_var_tx_45_sec) __xal_var_tx_45_sec (aGuardTy (aIsStr __xal_var_rx_45_sec) __xal_var_rx_45_sec (aGuard (aIn61 __xal_var_tx_45_phase) (aGuard (aIn61 __xal_var_rx_45_phase) (aGuard (aIn61 __xal_var_updates) (aGuard (aIn61 __xal_var_first_45_tx_45_pn) (aGuard (aIn61 __xal_var_first_45_rx_45_pn) (aGuardTy (aIsStr __xal_var_prev_45_rx_45_key) __xal_var_prev_45_rx_45_key (aGuardTy (aIsStr __xal_var_prev_45_rx_45_iv) __xal_var_prev_45_rx_45_iv (aGuard (aIn61 __xal_var_tx_45_pkts) (aGuard (aIn61 __xal_var_rx_45_fails) (aGuard (aIn61 __xal_var_integ_45_limit) (aGuard (aIn61 __xal_var_conf_45_limit) (AVal.vec [AVal.sym "__struct_qkeyup", __xal_var_tx_45_sec, __xal_var_rx_45_sec, __xal_var_tx_45_phase, __xal_var_rx_45_phase, __xal_var_updates, __xal_var_first_45_tx_45_pn, __xal_var_first_45_rx_45_pn, __xal_var_prev_45_rx_45_key, __xal_var_prev_45_rx_45_iv, __xal_var_tx_45_pkts, __xal_var_rx_45_fails, __xal_var_integ_45_limit, __xal_var_conf_45_limit]))))))))))))))
@[simp] def qkeyup_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_qkeyup", _, _, _, _, _, _, _, _, _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def qkeyup_tx_sec (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def qkeyup_with_tx_sec (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def qkeyup_rx_sec (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (let __xal_ret := (aVecRef v (AVal.int 2)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def qkeyup_with_rx_sec (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 2) nv))
@[simp] def qkeyup_tx_phase (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (aRet61 (aVecRef v (AVal.int 3)))
@[simp] def qkeyup_with_tx_phase (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 3) nv))
@[simp] def qkeyup_rx_phase (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (aRet61 (aVecRef v (AVal.int 4)))
@[simp] def qkeyup_with_rx_phase (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 4) nv))
@[simp] def qkeyup_updates (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (aRet61 (aVecRef v (AVal.int 5)))
@[simp] def qkeyup_with_updates (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 5) nv))
@[simp] def qkeyup_first_tx_pn (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 6) | _ => aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (aRet61 (aVecRef v (AVal.int 6)))
@[simp] def qkeyup_with_first_tx_pn (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 6) nv))
@[simp] def qkeyup_first_rx_pn (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 7) | _ => aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (aRet61 (aVecRef v (AVal.int 7)))
@[simp] def qkeyup_with_first_rx_pn (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 7) nv))
@[simp] def qkeyup_prev_rx_key (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 8) | _ => aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (let __xal_ret := (aVecRef v (AVal.int 8)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def qkeyup_with_prev_rx_key (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 8) nv))
@[simp] def qkeyup_prev_rx_iv (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 9) | _ => aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (let __xal_ret := (aVecRef v (AVal.int 9)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def qkeyup_with_prev_rx_iv (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 9) nv))
@[simp] def qkeyup_tx_pkts (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 10) | _ => aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (aRet61 (aVecRef v (AVal.int 10)))
@[simp] def qkeyup_with_tx_pkts (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 10) nv))
@[simp] def qkeyup_rx_fails (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 11) | _ => aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (aRet61 (aVecRef v (AVal.int 11)))
@[simp] def qkeyup_with_rx_fails (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 11) nv))
@[simp] def qkeyup_integ_limit (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 12) | _ => aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (aRet61 (aVecRef v (AVal.int 12)))
@[simp] def qkeyup_with_integ_limit (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 12) nv))
@[simp] def qkeyup_conf_limit (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 13) | _ => aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (aRet61 (aVecRef v (AVal.int 13)))
@[simp] def qkeyup_with_conf_limit (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 13) nv))

structure Kuopenres where
  status : Int
  pn : Int
  payload : List UInt8
  b0 : Int
  ku : Qkeyup
  rx_key : List UInt8
  rx_iv : List UInt8
  rotate_tx : Bool
  deriving Repr, DecidableEq

@[simp] def make_kuopenres (__xal_var_status : AVal) (__xal_var_pn : AVal) (__xal_var_payload : AVal) (__xal_var_b0 : AVal) (__xal_var_ku : AVal) (__xal_var_rx_45_key : AVal) (__xal_var_rx_45_iv : AVal) (__xal_var_rotate_45_tx : AVal) : AVal := (aGuard (aIn61 __xal_var_status) (aGuard (aIn61 __xal_var_pn) (aGuardTy (aIsStr __xal_var_payload) __xal_var_payload (aGuard (aIn61 __xal_var_b0) (aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) __xal_var_ku) __xal_var_ku (aGuardTy (aIsStr __xal_var_rx_45_key) __xal_var_rx_45_key (aGuardTy (aIsStr __xal_var_rx_45_iv) __xal_var_rx_45_iv (AVal.vec [AVal.sym "__struct_kuopenres", __xal_var_status, __xal_var_pn, __xal_var_payload, __xal_var_b0, __xal_var_ku, __xal_var_rx_45_key, __xal_var_rx_45_iv, __xal_var_rotate_45_tx]))))))))
@[simp] def kuopenres_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_kuopenres", _, _, _, _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def kuopenres_status (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_kuopenres" 8) v) v (aRet61 (aVecRef v (AVal.int 1)))
@[simp] def kuopenres_with_status (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_kuopenres" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def kuopenres_pn (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_kuopenres" 8) v) v (aRet61 (aVecRef v (AVal.int 2)))
@[simp] def kuopenres_with_pn (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_kuopenres" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def kuopenres_payload (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_kuopenres" 8) v) v (let __xal_ret := (aVecRef v (AVal.int 3)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def kuopenres_with_payload (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_kuopenres" 8) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 3) nv))
@[simp] def kuopenres_b0 (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_kuopenres" 8) v) v (aRet61 (aVecRef v (AVal.int 4)))
@[simp] def kuopenres_with_b0 (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_kuopenres" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 4) nv))
@[simp] def kuopenres_ku (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsBoxedStruct "__struct_kuopenres" 8) v) v (let __xal_ret := (aVecRef v (AVal.int 5)); (aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) __xal_ret) __xal_ret __xal_ret))
@[simp] def kuopenres_with_ku (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_kuopenres" 8) v) v (aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) nv) nv (aVecSet v (AVal.int 5) nv))
@[simp] def kuopenres_rx_key (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 6) | _ => aGuardTy ((aIsBoxedStruct "__struct_kuopenres" 8) v) v (let __xal_ret := (aVecRef v (AVal.int 6)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def kuopenres_with_rx_key (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_kuopenres" 8) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 6) nv))
@[simp] def kuopenres_rx_iv (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 7) | _ => aGuardTy ((aIsBoxedStruct "__struct_kuopenres" 8) v) v (let __xal_ret := (aVecRef v (AVal.int 7)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def kuopenres_with_rx_iv (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_kuopenres" 8) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 7) nv))
@[simp] def kuopenres_rotate_tx (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 8) | _ => aGuardTy ((aIsBoxedStruct "__struct_kuopenres" 8) v) v (aVecRef v (AVal.int 8))
@[simp] def kuopenres_with_rotate_tx (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_kuopenres" 8) v) v (aVecSet v (AVal.int 8) nv)

/-- Alien type: (v : Int) -> List UInt8 -/
def bytes_u16_be (__xal_var_v : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_v) (let __xal_ret := (aStrAppend (aBytesByte (aFxAnd (aFxShr __xal_var_v (AVal.int 8)) (AVal.int 255))) (aBytesByte (aFxAnd __xal_var_v (AVal.int 255)))); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: (v : Int) -> List UInt8 -/
def bytes_u24_be (__xal_var_v : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_v) (let __xal_ret := (aStrAppend (aStrAppend (aBytesByte (aFxAnd (aFxShr __xal_var_v (AVal.int 16)) (AVal.int 255))) (aBytesByte (aFxAnd (aFxShr __xal_var_v (AVal.int 8)) (AVal.int 255)))) (aBytesByte (aFxAnd __xal_var_v (AVal.int 255)))); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: (v : Int) -> List UInt8 -/
def bytes_u32_be (__xal_var_v : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_v) (let __xal_ret := (aStrAppend (aStrAppend (aStrAppend (aBytesByte (aFxShr __xal_var_v (AVal.int 24))) (aBytesByte (aFxShr __xal_var_v (AVal.int 16)))) (aBytesByte (aFxShr __xal_var_v (AVal.int 8)))) (aBytesByte __xal_var_v)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: (s : List UInt8) -> (i : Int) -> Int -/
def u16_be_at (__xal_var_s : AVal) (__xal_var_i : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_s) __xal_var_s (aGuard (aIn61 __xal_var_i) (aRet61 (aBytesU16BeAt __xal_var_s __xal_var_i))))

/-- Alien type: (s : List UInt8) -> (i : Int) -> Int -/
def u24_be_at (__xal_var_s : AVal) (__xal_var_i : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_s) __xal_var_s (aGuard (aIn61 __xal_var_i) (aRet61 (aFxOr (aFxShl (aCharCodeAt __xal_var_s __xal_var_i) (AVal.int 16)) (aFxOr (aFxShl (aCharCodeAt __xal_var_s (aFxAdd __xal_var_i (AVal.int 1))) (AVal.int 8)) (aCharCodeAt __xal_var_s (aFxAdd __xal_var_i (AVal.int 2))))))))

/-- Alien type: (x : Int) -> Int -/
def u32 (__xal_var_x : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aRet61 (aFxAnd __xal_var_x (AVal.int 4294967295))))

def u32_int (__xal_var_x : Int) : Int :=
  (aFxAndInt __xal_var_x 4294967295)

@[simp] def u32_typed (__xal_var_x : Int) : Int :=
  (aFxAndInt __xal_var_x 4294967295)

/-- Alien type: (cipher : Int) -> Int -/
def tls_cipher_key_len (__xal_var_cipher : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cipher) (aRet61 (if aTruth (aFxEq __xal_var_cipher (AVal.int 4865)) then (AVal.int 16) else (AVal.int 32))))

def tls_cipher_key_len_int (__xal_var_cipher : Int) : Int :=
  (if (aFxWrap __xal_var_cipher) = (aFxWrap 4865) then 16 else 32)

@[simp] def tls_cipher_key_len_typed (__xal_var_cipher : Int) : Int :=
  (if _h : (aFxWrap __xal_var_cipher) = (aFxWrap 4865) then 16 else 32)

/-- Alien type: (cipher : Int) -> Int -/
def tls_cipher_hash_len (__xal_var_cipher : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cipher) (aRet61 (if aTruth (aFxEq __xal_var_cipher (AVal.int 4866)) then (AVal.int 48) else (AVal.int 32))))

def tls_cipher_hash_len_int (__xal_var_cipher : Int) : Int :=
  (if (aFxWrap __xal_var_cipher) = (aFxWrap 4866) then 48 else 32)

@[simp] def tls_cipher_hash_len_typed (__xal_var_cipher : Int) : Int :=
  (if _h : (aFxWrap __xal_var_cipher) = (aFxWrap 4866) then 48 else 32)

/-- Alien type: (key : List UInt8) -> Int -/
def tls_key_cipher (__xal_var_key : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_key) __xal_var_key (aRet61 (if aTruth (aFxEq (aLen __xal_var_key) (AVal.int 16)) then (AVal.int 4865) else (if aTruth (aFxEq (aLen __xal_var_key) (AVal.int 33)) then (AVal.int 4866) else (AVal.int 4867)))))

/-- Alien type: (a : Word64) -> (b : Word64) -> Word64 -/
def word64_add (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuardTy ((aIsRawStruct 0 "__struct_word64" 2) __xal_var_a) __xal_var_a (aGuardTy ((aIsRawStruct 0 "__struct_word64" 2) __xal_var_b) __xal_var_b (let __xal_ret := (let __xal_var_lo := (aFxAdd (word64_lo __xal_var_a) (word64_lo __xal_var_b)); (make_word64 (u32 (aFxAdd (aFxAdd (word64_hi __xal_var_a) (word64_hi __xal_var_b)) (aFxShr __xal_var_lo (AVal.int 32)))) (u32 __xal_var_lo))); (aGuardTy ((aIsRawStruct 0 "__struct_word64" 2) __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (seq : Word64) -> Bool -/
def tls_seq_ok (__xal_var_seq : AVal) : AVal :=
  (aGuardTy ((aIsRawStruct 0 "__struct_word64" 2) __xal_var_seq) __xal_var_seq (aNot (if aTruth (aFxEq (word64_hi __xal_var_seq) (AVal.int 4294967295)) then (aFxEq (word64_lo __xal_var_seq) (AVal.int 4294967295)) else AVal.nil)))

/-- Alien type: (seq : Word64) -> Word64 -/
def tls_seq_next (__xal_var_seq : AVal) : AVal :=
  (aGuardTy ((aIsRawStruct 0 "__struct_word64" 2) __xal_var_seq) __xal_var_seq (let __xal_ret := (word64_add __xal_var_seq (make_word64 (AVal.int 0) (AVal.int 1))); (aGuardTy ((aIsRawStruct 0 "__struct_word64" 2) __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: Word64 -/
def tls_seq_zero : AVal :=
  (let __xal_ret := (make_word64 (AVal.int 0) (AVal.int 0)); (aGuardTy ((aIsRawStruct 0 "__struct_word64" 2) __xal_ret) __xal_ret __xal_ret))

@[simp] def tls_seq_zero_typed : Word64 :=
  (Word64.mk 0 0)

/-- Alien type: (got : Int) -> (want : Int) -> Bool -/
def tls_hs_type_ok (__xal_var_got : AVal) (__xal_var_want : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_got) (aGuard (aIn61 __xal_var_want) (let __xal_or := (aFxEq __xal_var_got __xal_var_want); if aTruth __xal_or then __xal_or else (if aTruth (aFxEq __xal_var_want (AVal.int 1311)) then (let __xal_or := (aFxEq __xal_var_got (AVal.int 13)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_got (AVal.int 11))) else AVal.nil))))

@[simp] def tls_hs_type_ok_typed (__xal_var_got : Int) (__xal_var_want : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_got) = (aFxWrap __xal_var_want))) || ((decide ((aFxWrap __xal_var_want) = (aFxWrap 1311))) && ((decide ((aFxWrap __xal_var_got) = (aFxWrap 13))) || (decide ((aFxWrap __xal_var_got) = (aFxWrap 11))))))

/-- Alien type: (seq : Word64) -> Int -/
def tls_seq_count (__xal_var_seq : AVal) : AVal :=
  (aGuardTy ((aIsRawStruct 0 "__struct_word64" 2) __xal_var_seq) __xal_var_seq (aRet61 (if aTruth (aFxGe (word64_hi __xal_var_seq) (AVal.int 16)) then (AVal.int 68719476736) else (aFxAdd (aFxMul (word64_hi __xal_var_seq) (AVal.int 4294967296)) (word64_lo __xal_var_seq)))))

/-- Alien type: (key_len : Int) -> (_rx : Bool) -> Int -/
def tls_record_limit (__xal_var_key_45_len : AVal) (__xal_var__95_rx : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_key_45_len) (aRet61 (if aTruth (let __xal_or := (aFxEq __xal_var_key_45_len (AVal.int 16)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_key_45_len (AVal.int 33))) then (AVal.int 8388608) else (AVal.int 68719476736))))

@[simp] def tls_record_limit_typed (__xal_var_key_45_len : Int) (__xal_var__95_rx : Bool) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_key_45_len) = (aFxWrap 16))) || (decide ((aFxWrap __xal_var_key_45_len) = (aFxWrap 33)))) then 8388608 else 68719476736)

/-- Alien type: (key : List UInt8) -> (nonce : List UInt8) -> (n : Int) -> Bool -/
def record_inputs_ok (__xal_var_key : AVal) (__xal_var_nonce : AVal) (__xal_var_n : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_key) __xal_var_key (aGuardTy (aIsStr __xal_var_nonce) __xal_var_nonce (aGuard (aIn61 __xal_var_n) (let __xal_var_kl := (aLen __xal_var_key); (if aTruth (let __xal_or := (aFxEq __xal_var_kl (AVal.int 16)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_kl (AVal.int 32)); if aTruth __xal_or then __xal_or else (if aTruth (aFxEq __xal_var_kl (AVal.int 33)) then (aFxEq (aCharCodeAt __xal_var_key (AVal.int 32)) (AVal.int 2)) else AVal.nil))) then (if aTruth (aFxEq (aLen __xal_var_nonce) (AVal.int 12)) then (if aTruth (aFxGe __xal_var_n (AVal.int 0)) then (aFxLe __xal_var_n (AVal.int 68719476704)) else AVal.nil) else AVal.nil) else AVal.nil)))))

/-- Alien type: (seq : Word64) -> (rkey : List UInt8) -> Bool -/
def tls_rx_budget_ok (__xal_var_seq : AVal) (__xal_var_rkey : AVal) : AVal :=
  (aGuardTy ((aIsRawStruct 0 "__struct_word64" 2) __xal_var_seq) __xal_var_seq (aGuardTy (aIsStr __xal_var_rkey) __xal_var_rkey (if aTruth (tls_seq_ok __xal_var_seq) then (aFxLt (tls_seq_count __xal_var_seq) (tls_record_limit (aLen __xal_var_rkey) aTrue)) else AVal.nil)))

/-- Alien type: Int -/
def cipher_aes_128_gcm : AVal :=
  (aRet61 (AVal.int 4865))

def cipher_aes_128_gcm_int : Int :=
  4865

@[simp] def cipher_aes_128_gcm_typed : Int :=
  4865

/-- Alien type: Int -/
def cipher_aes_256_gcm : AVal :=
  (aRet61 (AVal.int 4866))

def cipher_aes_256_gcm_int : Int :=
  4866

@[simp] def cipher_aes_256_gcm_typed : Int :=
  4866

/-- Alien type: Int -/
def cipher_chacha20_poly1305 : AVal :=
  (aRet61 (AVal.int 4867))

def cipher_chacha20_poly1305_int : Int :=
  4867

@[simp] def cipher_chacha20_poly1305_typed : Int :=
  4867

/-- Alien type: (pref : Int) -> Int -/
def pref_cipher (__xal_var_pref : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pref) (aRet61 (aFxAnd __xal_var_pref (AVal.int 65535))))

def pref_cipher_int (__xal_var_pref : Int) : Int :=
  (aFxAndInt __xal_var_pref 65535)

@[simp] def pref_cipher_typed (__xal_var_pref : Int) : Int :=
  (aFxAndInt __xal_var_pref 65535)

/-- Alien type: (pref : Int) -> Bool -/
def pref_classic (__xal_var_pref : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pref) (aFxEq (aFxAnd __xal_var_pref (AVal.int 131072)) (AVal.int 131072)))

@[simp] def pref_classic_typed (__xal_var_pref : Int) : Bool :=
  (decide ((aFxWrap (aFxAndInt __xal_var_pref 131072)) = (aFxWrap 131072)))

/-- Alien type: (pref : Int) -> Bool -/
def pref_pq_only (__xal_var_pref : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pref) (if aTruth (aNot (pref_classic __xal_var_pref)) then (aFxEq (aFxAnd __xal_var_pref (AVal.int 262144)) (AVal.int 262144)) else AVal.nil))

@[simp] def pref_pq_only_typed (__xal_var_pref : Int) : Bool :=
  ((!(pref_classic_typed __xal_var_pref)) && (decide ((aFxWrap (aFxAndInt __xal_var_pref 262144)) = (aFxWrap 262144))))

/-- Alien type: (pref : Int) -> Bool -/
def pref_offer_pq (__xal_var_pref : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pref) (if aTruth (aNot (pref_classic __xal_var_pref)) then (let __xal_or := (pref_pq_only __xal_var_pref); if aTruth __xal_or then __xal_or else (aFxEq (aFxAnd __xal_var_pref (AVal.int 65536)) (AVal.int 65536))) else AVal.nil))

@[simp] def pref_offer_pq_typed (__xal_var_pref : Int) : Bool :=
  (if _h : (!(pref_classic_typed __xal_var_pref)) then ((pref_pq_only_typed __xal_var_pref) || (decide ((aFxWrap (aFxAndInt __xal_var_pref 65536)) = (aFxWrap 65536)))) else false)

/-- Alien type: (cipher : Int) -> Int -/
def quic_key_len (__xal_var_cipher : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cipher) (aRet61 (if aTruth (aFxEq __xal_var_cipher cipher_aes_128_gcm) then (AVal.int 16) else (AVal.int 32))))

@[simp] def quic_key_len_typed (__xal_var_cipher : Int) : Int :=
  (if _h : (aFxWrap __xal_var_cipher) = (aFxWrap cipher_aes_128_gcm_typed) then 16 else 32)

/-- Alien type: (secret : List UInt8) -> Bool -/
def quic_secret_len_ok (__xal_var_secret : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_secret) __xal_var_secret (let __xal_or := (aFxEq (aLen __xal_var_secret) (AVal.int 32)); if aTruth __xal_or then __xal_or else (aFxEq (aLen __xal_var_secret) (AVal.int 48))))

/-- Alien type: (cipher : Int) -> (key : List UInt8) -> Int -/
def quic_suite_for_key (__xal_var_cipher : AVal) (__xal_var_key : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cipher) (aGuardTy (aIsStr __xal_var_key) __xal_var_key (aRet61 (if aTruth (aFxEq (aLen __xal_var_key) (AVal.int 16)) then cipher_aes_128_gcm else (if aTruth (aFxEq __xal_var_cipher cipher_aes_256_gcm) then cipher_aes_256_gcm else cipher_chacha20_poly1305)))))

/-- Alien type: (cipher : Int) -> Int -/
def quic_aead_conf_limit (__xal_var_cipher : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cipher) (aRet61 (if aTruth (aFxEq __xal_var_cipher cipher_chacha20_poly1305) then (AVal.int 9007199254740991) else (AVal.int 8388608))))

@[simp] def quic_aead_conf_limit_typed (__xal_var_cipher : Int) : Int :=
  (if _h : (aFxWrap __xal_var_cipher) = (aFxWrap cipher_chacha20_poly1305_typed) then 9007199254740991 else 8388608)

/-- Alien type: (cipher : Int) -> Int -/
def quic_aead_integ_limit (__xal_var_cipher : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cipher) (aRet61 (if aTruth (aFxEq __xal_var_cipher cipher_chacha20_poly1305) then (AVal.int 68719476736) else (AVal.int 4503599627370496))))

@[simp] def quic_aead_integ_limit_typed (__xal_var_cipher : Int) : Int :=
  (if _h : (aFxWrap __xal_var_cipher) = (aFxWrap cipher_chacha20_poly1305_typed) then 68719476736 else 4503599627370496)

/-- Alien type: (b0 : Int) -> (long : Bool) -> (strict : Bool) -> Bool -/
def reserved_ok (__xal_var_b0 : AVal) (__xal_var_long : AVal) (__xal_var_strict : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_b0) (if aTruth __xal_var_long then (aFxEq (aFxAnd __xal_var_b0 (AVal.int 12)) (AVal.int 0)) else (aFxEq (aFxAnd __xal_var_b0 (if aTruth __xal_var_strict then (AVal.int 28) else (AVal.int 24))) (AVal.int 0))))

@[simp] def reserved_ok_typed (__xal_var_b0 : Int) (__xal_var_long : Bool) (__xal_var_strict : Bool) : Bool :=
  (if _h : __xal_var_long then (decide ((aFxWrap (aFxAndInt __xal_var_b0 12)) = (aFxWrap 0))) else (decide ((aFxWrap (aFxAndInt __xal_var_b0 (if _h : __xal_var_strict then 28 else 24))) = (aFxWrap 0))))

/-- Alien type: (v : Int) -> Int -/
def swap32 (__xal_var_v : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_v) (aRet61 (aFxOr (aFxOr (aFxShl (aFxAnd __xal_var_v (AVal.int 255)) (AVal.int 24)) (aFxShl (aFxAnd __xal_var_v (AVal.int 65280)) (AVal.int 8))) (aFxOr (aFxAnd (aFxShr __xal_var_v (AVal.int 8)) (AVal.int 65280)) (aFxAnd (aFxShr __xal_var_v (AVal.int 24)) (AVal.int 255))))))

def swap32_int (__xal_var_v : Int) : Int :=
  (aFxOrInt (aFxOrInt (aFxShlInt (aFxAndInt __xal_var_v 255) 24) (aFxShlInt (aFxAndInt __xal_var_v 65280) 8)) (aFxOrInt (aFxAndInt (aFxShrInt __xal_var_v 8) 65280) (aFxAndInt (aFxShrInt __xal_var_v 24) 255)))

@[simp] def swap32_typed (__xal_var_v : Int) : Int :=
  (aFxOrInt (aFxOrInt (aFxShlInt (aFxAndInt __xal_var_v 255) 24) (aFxShlInt (aFxAndInt __xal_var_v 65280) 8)) (aFxOrInt (aFxAndInt (aFxShrInt __xal_var_v 8) 65280) (aFxAndInt (aFxShrInt __xal_var_v 24) 255)))

/-- Alien type: (iv : List UInt8) -> (pn : Int) -> List UInt8 -/
def pn_nonce (__xal_var_iv : AVal) (__xal_var_pn : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_iv) __xal_var_iv (aGuard (aIn61 __xal_var_pn) (let __xal_ret := (if aTruth (let __xal_or := (aNot (aFxEq (aLen __xal_var_iv) (AVal.int 12))); if aTruth __xal_or then __xal_or else (aFxLt __xal_var_pn (AVal.int 0))) then (AVal.str ([] : List UInt8)) else ((fun __xal_var_w1 __xal_var_w2 => (aStrAppend (aStrAppend (aSubstring __xal_var_iv (AVal.int 0) (AVal.int 4)) (aBytesU32 __xal_var_w1)) (aBytesU32 __xal_var_w2))) (aFxXor (aBytesU32At __xal_var_iv (AVal.int 4)) (swap32 (aFxShr __xal_var_pn (AVal.int 32)))) (aFxXor (aBytesU32At __xal_var_iv (AVal.int 8)) (swap32 __xal_var_pn)))); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (long : Bool) -> (b0 : Int) -> Bool -/
def reserved_set (__xal_var_long : AVal) (__xal_var_b0 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_b0) (aNot (aFxEq (aFxAnd __xal_var_b0 (if aTruth __xal_var_long then (AVal.int 12) else (AVal.int 24))) (AVal.int 0))))

@[simp] def reserved_set_typed (__xal_var_long : Bool) (__xal_var_b0 : Int) : Bool :=
  (!(decide ((aFxWrap (aFxAndInt __xal_var_b0 (if _h : __xal_var_long then 12 else 24))) = (aFxWrap 0))))

/-- Alien type: Qkeyup -/
def ku_empty : AVal :=
  (let __xal_ret := (make_qkeyup (AVal.str ([] : List UInt8)) (AVal.str ([] : List UInt8)) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int (-1)) (AVal.int 0) (AVal.str ([] : List UInt8)) (AVal.str ([] : List UInt8)) (AVal.int 0) (AVal.int 0) (AVal.int 4503599627370496) (AVal.int 8388608)); (aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) __xal_ret) __xal_ret __xal_ret))

@[simp] def ku_empty_typed : Qkeyup :=
  (Qkeyup.mk ([] : List UInt8) ([] : List UInt8) 0 0 0 (-1) 0 ([] : List UInt8) ([] : List UInt8) 0 0 4503599627370496 8388608)

/-- Alien type: (ku : Qkeyup) -> Qkeyup -/
def ku_clear_prev (__xal_var_ku : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) __xal_var_ku) __xal_var_ku (let __xal_ret := (if aTruth (aFxEq (aLen (qkeyup_prev_rx_key __xal_var_ku)) (AVal.int 0)) then __xal_var_ku else (qkeyup_with_prev_rx_iv (qkeyup_with_prev_rx_key __xal_var_ku (AVal.str ([] : List UInt8))) (AVal.str ([] : List UInt8)))); (aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: (ku : Qkeyup) -> Qkeyup -/
def ku_inc_tx_pkts (__xal_var_ku : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) __xal_var_ku) __xal_var_ku (let __xal_ret := (qkeyup_with_tx_pkts __xal_var_ku (aFxAdd (qkeyup_tx_pkts __xal_var_ku) (AVal.int 1))); (aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: (ku : Qkeyup) -> Kuopenres -/
def ku_fail (__xal_var_ku : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_qkeyup" 13) __xal_var_ku) __xal_var_ku (let __xal_ret := (make_kuopenres (AVal.int 0) (AVal.int (-1)) (AVal.str ([] : List UInt8)) (AVal.int 0) (qkeyup_with_rx_fails __xal_var_ku (aFxAdd (qkeyup_rx_fails __xal_var_ku) (AVal.int 1))) (AVal.str ([] : List UInt8)) (AVal.str ([] : List UInt8)) AVal.nil); (aGuardTy ((aIsBoxedStruct "__struct_kuopenres" 8) __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: (k0 : Bool) -> (k1 : Bool) -> (k2 : Bool) -> (state : Int) -> Int -/
def close_space_idx (__xal_var_k0 : AVal) (__xal_var_k1 : AVal) (__xal_var_k2 : AVal) (__xal_var_state : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_state) (aRet61 (if aTruth __xal_var_k2 then (if aTruth (aFxEq __xal_var_state (AVal.int 1)) then (AVal.int 2) else (if aTruth __xal_var_k1 then (AVal.int 1) else (AVal.int 2))) else (if aTruth __xal_var_k1 then (AVal.int 1) else (if aTruth __xal_var_k0 then (AVal.int 0) else (AVal.int (-1)))))))

@[simp] def close_space_idx_typed (__xal_var_k0 : Bool) (__xal_var_k1 : Bool) (__xal_var_k2 : Bool) (__xal_var_state : Int) : Int :=
  (if _h : __xal_var_k2 then (if _h : (aFxWrap __xal_var_state) = (aFxWrap 1) then 2 else (if _h : __xal_var_k1 then 1 else 2)) else (if _h : __xal_var_k1 then 1 else (if _h : __xal_var_k0 then 0 else (-1))))

mutual
/-- Alien type: (a : List UInt8) -> (b : List UInt8) -> (i : Int) -> (n : Int) -> (diff : Int) -> Bool -/
def bytes_ct_eq_loop (fuel : Nat) (__xal_var_a : AVal) (__xal_var_b : AVal) (__xal_var_i : AVal) (__xal_var_n : AVal) (__xal_var_diff : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsStr __xal_var_a) __xal_var_a (aGuardTy (aIsStr __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_i) (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_diff) (if aTruth (aFxGe __xal_var_i __xal_var_n) then (aFxEq __xal_var_diff (AVal.int 0)) else (if aTruth (aFxLe (aFxAdd __xal_var_i (AVal.int 4)) __xal_var_n) then (bytes_ct_eq_loop fuel __xal_var_a __xal_var_b (aFxAdd __xal_var_i (AVal.int 4)) __xal_var_n (aFxOr __xal_var_diff (aFxXor (aBytesU32At __xal_var_a __xal_var_i) (aBytesU32At __xal_var_b __xal_var_i)))) else (bytes_ct_eq_loop fuel __xal_var_a __xal_var_b (aFxAdd __xal_var_i (AVal.int 1)) __xal_var_n (aFxOr __xal_var_diff (aFxXor (aCharCodeAt __xal_var_a __xal_var_i) (aCharCodeAt __xal_var_b __xal_var_i)))))))))))

/-- Alien type: (rs : List AVal) -> (pn : Int) -> Bool -/
def ranges_has (fuel : Nat) (__xal_var_rs : AVal) (__xal_var_pn : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_rs) __xal_var_rs (aGuard (aIn61 __xal_var_pn) (if aTruth (aNull __xal_var_rs) then AVal.nil else (if aTruth (if aTruth (aFxLe __xal_var_pn (aCar (aCar __xal_var_rs))) then (aFxGe __xal_var_pn (aCdr (aCar __xal_var_rs))) else AVal.nil) then aTrue else (ranges_has fuel (aCdr __xal_var_rs) __xal_var_pn)))))

end

/-- Alien type: (a : List UInt8) -> (b : List UInt8) -> Bool -/
def bytes_ct_eq (fuel : Nat) (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_a) __xal_var_a (aGuardTy (aIsStr __xal_var_b) __xal_var_b ((fun __xal_var_na __xal_var_nb => (if aTruth (aNot (aFxEq __xal_var_na __xal_var_nb)) then AVal.nil else (bytes_ct_eq_loop fuel __xal_var_a __xal_var_b (AVal.int 0) __xal_var_na (AVal.int 0)))) (aLen __xal_var_a) (aLen __xal_var_b))))

/-- Alien type: (rs : List AVal) -> (floor : Int) -> (pn : Int) -> Bool -/
def pn_window_dup (fuel : Nat) (__xal_var_rs : AVal) (__xal_var_floor : AVal) (__xal_var_pn : AVal) : AVal :=
  (aGuardTy (aIsList __xal_var_rs) __xal_var_rs (aGuard (aIn61 __xal_var_floor) (aGuard (aIn61 __xal_var_pn) (let __xal_or := (aFxLt __xal_var_pn __xal_var_floor); if aTruth __xal_or then __xal_or else (ranges_has fuel __xal_var_rs __xal_var_pn)))))

namespace AlienNative

structure Word64 where
  hi : _root_.Int64
  lo : _root_.Int64

def Word64_valid (s : Word64) : Prop := True
def aOf_Word64 (s : Word64) : _root_.AlienPrelude.AVal := _root_.AlienPrelude.AVal.rawStruct 0 "__struct_word64" [_root_.AlienTypedPrelude.aOfI64 s.hi, _root_.AlienTypedPrelude.aOfI64 s.lo]

structure Qkeyup where
  tx_sec : (_root_.Array _root_.UInt8)
  rx_sec : (_root_.Array _root_.UInt8)
  tx_phase : _root_.Int64
  rx_phase : _root_.Int64
  updates : _root_.Int64
  first_tx_pn : _root_.Int64
  first_rx_pn : _root_.Int64
  prev_rx_key : (_root_.Array _root_.UInt8)
  prev_rx_iv : (_root_.Array _root_.UInt8)
  tx_pkts : _root_.Int64
  rx_fails : _root_.Int64
  integ_limit : _root_.Int64
  conf_limit : _root_.Int64

def Qkeyup_valid (s : Qkeyup) : Prop := _root_.AlienTypedPrelude.alienInFix61I64 s.tx_phase /\ _root_.AlienTypedPrelude.alienInFix61I64 s.rx_phase /\ _root_.AlienTypedPrelude.alienInFix61I64 s.updates /\ _root_.AlienTypedPrelude.alienInFix61I64 s.first_tx_pn /\ _root_.AlienTypedPrelude.alienInFix61I64 s.first_rx_pn /\ _root_.AlienTypedPrelude.alienInFix61I64 s.tx_pkts /\ _root_.AlienTypedPrelude.alienInFix61I64 s.rx_fails /\ _root_.AlienTypedPrelude.alienInFix61I64 s.integ_limit /\ _root_.AlienTypedPrelude.alienInFix61I64 s.conf_limit
def aOf_Qkeyup (s : Qkeyup) : _root_.AlienPrelude.AVal := _root_.AlienPrelude.AVal.vec (_root_.AlienPrelude.AVal.sym "__struct_qkeyup" :: [_root_.AlienTypedPrelude.aOfStr s.tx_sec, _root_.AlienTypedPrelude.aOfStr s.rx_sec, _root_.AlienTypedPrelude.aOfI64 s.tx_phase, _root_.AlienTypedPrelude.aOfI64 s.rx_phase, _root_.AlienTypedPrelude.aOfI64 s.updates, _root_.AlienTypedPrelude.aOfI64 s.first_tx_pn, _root_.AlienTypedPrelude.aOfI64 s.first_rx_pn, _root_.AlienTypedPrelude.aOfStr s.prev_rx_key, _root_.AlienTypedPrelude.aOfStr s.prev_rx_iv, _root_.AlienTypedPrelude.aOfI64 s.tx_pkts, _root_.AlienTypedPrelude.aOfI64 s.rx_fails, _root_.AlienTypedPrelude.aOfI64 s.integ_limit, _root_.AlienTypedPrelude.aOfI64 s.conf_limit])

structure Kuopenres where
  status : _root_.Int64
  pn : _root_.Int64
  payload : (_root_.Array _root_.UInt8)
  b0 : _root_.Int64
  ku : Qkeyup
  rx_key : (_root_.Array _root_.UInt8)
  rx_iv : (_root_.Array _root_.UInt8)
  rotate_tx : _root_.Bool

def Kuopenres_valid (s : Kuopenres) : Prop := _root_.AlienTypedPrelude.alienInFix61I64 s.status /\ _root_.AlienTypedPrelude.alienInFix61I64 s.pn /\ _root_.AlienTypedPrelude.alienInFix61I64 s.b0 /\ Qkeyup_valid s.ku
def aOf_Kuopenres (s : Kuopenres) : _root_.AlienPrelude.AVal := _root_.AlienPrelude.AVal.vec (_root_.AlienPrelude.AVal.sym "__struct_kuopenres" :: [_root_.AlienTypedPrelude.aOfI64 s.status, _root_.AlienTypedPrelude.aOfI64 s.pn, _root_.AlienTypedPrelude.aOfStr s.payload, _root_.AlienTypedPrelude.aOfI64 s.b0, aOf_Qkeyup s.ku, _root_.AlienTypedPrelude.aOfStr s.rx_key, _root_.AlienTypedPrelude.aOfStr s.rx_iv, _root_.AlienTypedPrelude.aOfBool s.rotate_tx])

-- [alien-lean --typed] omitted TlsQuicKeyScheduleExtracted.AlienNative.bytes_u16_be: unsupported body expression or callee
-- [alien-lean --typed] omitted TlsQuicKeyScheduleExtracted.AlienNative.bytes_u24_be: unsupported body expression or callee
-- [alien-lean --typed] omitted TlsQuicKeyScheduleExtracted.AlienNative.bytes_u32_be: unsupported body expression or callee
-- [alien-lean --typed] omitted TlsQuicKeyScheduleExtracted.AlienNative.u16_be_at: unsupported body expression or callee
def u24_be_at (__xal_var_s : (_root_.Array _root_.UInt8)) (__xal_var_i : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61Or ((_root_.AlienTypedPrelude.aFx61ShlLit ((_root_.Int64.ofInt ((_root_.Int.ofNat ((_root_.AlienTypedPrelude.aStrByteAtI (__xal_var_s) ((__xal_var_i).toInt))).toNat)))) 16)) ((_root_.AlienTypedPrelude.aFx61Or ((_root_.AlienTypedPrelude.aFx61ShlLit ((_root_.Int64.ofInt ((_root_.Int.ofNat ((_root_.AlienTypedPrelude.aStrByteAtI (__xal_var_s) (((_root_.AlienTypedPrelude.aFx61Add (__xal_var_i) ((_root_.Int64.ofInt ((1 : _root_.Int)))))).toInt))).toNat)))) 8)) ((_root_.Int64.ofInt ((_root_.Int.ofNat ((_root_.AlienTypedPrelude.aStrByteAtI (__xal_var_s) (((_root_.AlienTypedPrelude.aFx61Add (__xal_var_i) ((_root_.Int64.ofInt ((2 : _root_.Int)))))).toInt))).toNat)))))))

-- [unbridged: manual conditional AVal bridge required; reason: u24_be_at outside total auto-bridge fragment]

def u32 (__xal_var_x : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61And (__xal_var_x) ((_root_.Int64.ofInt ((4294967295 : _root_.Int)))))

theorem u32_aval_bridge (__xal_var_x : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_x) :
    _root_.TlsQuicKeyScheduleExtracted.u32 (_root_.AlienTypedPrelude.aOfI64 __xal_var_x) = _root_.AlienTypedPrelude.aOfI64 (u32 __xal_var_x) := by
  have _he0 : (_root_.Int64.ofInt 4294967295).toInt = 4294967295 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 4294967295 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 4294967295) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 4294967295) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.TlsQuicKeyScheduleExtracted.u32, u32, _hfx0, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def tls_cipher_key_len (__xal_var_cipher : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_cipher) ((_root_.Int64.ofInt ((4865 : _root_.Int)))))) then ((16 : _root_.Int)) else ((32 : _root_.Int)))))

theorem tls_cipher_key_len_aval_bridge (__xal_var_cipher : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_cipher) :
    _root_.TlsQuicKeyScheduleExtracted.tls_cipher_key_len (_root_.AlienTypedPrelude.aOfI64 __xal_var_cipher) = _root_.AlienTypedPrelude.aOfI64 (tls_cipher_key_len __xal_var_cipher) := by
  have _he0 : (_root_.Int64.ofInt 4865).toInt = 4865 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 4865 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 4865) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 4865) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he1 : (_root_.Int64.ofInt 16).toInt = 16 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl1 : _root_.AlienPrelude.AVal.int 16 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 16) := by rw [_root_.AlienTypedPrelude.aOfI64, _he1]
  have _hb1 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 16) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he2 : (_root_.Int64.ofInt 32).toInt = 32 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl2 : _root_.AlienPrelude.AVal.int 32 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 32) := by rw [_root_.AlienTypedPrelude.aOfI64, _he2]
  have _hb2 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 32) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.TlsQuicKeyScheduleExtracted.tls_cipher_key_len, tls_cipher_key_len, _hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def tls_cipher_hash_len (__xal_var_cipher : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_cipher) ((_root_.Int64.ofInt ((4866 : _root_.Int)))))) then ((48 : _root_.Int)) else ((32 : _root_.Int)))))

theorem tls_cipher_hash_len_aval_bridge (__xal_var_cipher : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_cipher) :
    _root_.TlsQuicKeyScheduleExtracted.tls_cipher_hash_len (_root_.AlienTypedPrelude.aOfI64 __xal_var_cipher) = _root_.AlienTypedPrelude.aOfI64 (tls_cipher_hash_len __xal_var_cipher) := by
  have _he0 : (_root_.Int64.ofInt 4866).toInt = 4866 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 4866 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 4866) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 4866) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he1 : (_root_.Int64.ofInt 48).toInt = 48 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl1 : _root_.AlienPrelude.AVal.int 48 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 48) := by rw [_root_.AlienTypedPrelude.aOfI64, _he1]
  have _hb1 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 48) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he2 : (_root_.Int64.ofInt 32).toInt = 32 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl2 : _root_.AlienPrelude.AVal.int 32 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 32) := by rw [_root_.AlienTypedPrelude.aOfI64, _he2]
  have _hb2 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 32) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.TlsQuicKeyScheduleExtracted.tls_cipher_hash_len, tls_cipher_hash_len, _hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def tls_key_cipher (__xal_var_key : (_root_.Array _root_.UInt8)) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.AlienTypedPrelude.aFx61Eq ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_key).size)))) ((_root_.Int64.ofInt ((16 : _root_.Int)))))) then ((4865 : _root_.Int)) else ((if ((_root_.AlienTypedPrelude.aFx61Eq ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_key).size)))) ((_root_.Int64.ofInt ((33 : _root_.Int)))))) then ((4866 : _root_.Int)) else ((4867 : _root_.Int)))))))

-- [unbridged: manual conditional AVal bridge required; reason: tls_key_cipher outside total auto-bridge fragment]

def word64_add (__xal_var_a : Word64) (__xal_var_b : Word64) : Word64 :=
  let __xal_var_lo := (_root_.AlienTypedPrelude.aFx61Add ((__xal_var_a).lo) ((__xal_var_b).lo)); (Word64.mk (_root_.TlsQuicKeyScheduleExtracted.AlienNative.u32 (_root_.AlienTypedPrelude.aFx61Add ((_root_.AlienTypedPrelude.aFx61Add ((__xal_var_a).hi) ((__xal_var_b).hi))) ((_root_.AlienTypedPrelude.aFx61ShrLit (__xal_var_lo) 32)))) (_root_.TlsQuicKeyScheduleExtracted.AlienNative.u32 __xal_var_lo))

-- [unbridged: manual conditional AVal bridge required; reason: word64_add outside total auto-bridge fragment]

def tls_seq_ok (__xal_var_seq : Word64) : _root_.Bool :=
  (!(((_root_.AlienTypedPrelude.aFx61Eq ((__xal_var_seq).hi) ((_root_.Int64.ofInt ((4294967295 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Eq ((__xal_var_seq).lo) ((_root_.Int64.ofInt ((4294967295 : _root_.Int))))))))

-- [unbridged: manual conditional AVal bridge required; reason: tls_seq_ok outside total auto-bridge fragment]

def tls_seq_next (__xal_var_seq : Word64) : Word64 :=
  (_root_.TlsQuicKeyScheduleExtracted.AlienNative.word64_add __xal_var_seq (Word64.mk (_root_.Int64.ofInt ((0 : _root_.Int))) (_root_.Int64.ofInt ((1 : _root_.Int)))))

-- [unbridged: manual conditional AVal bridge required; reason: tls_seq_next outside total auto-bridge fragment]

def tls_seq_zero : Word64 :=
  (Word64.mk (_root_.Int64.ofInt ((0 : _root_.Int))) (_root_.Int64.ofInt ((0 : _root_.Int))))

-- [unbridged: manual conditional AVal bridge required; reason: tls_seq_zero outside total auto-bridge fragment]

def tls_hs_type_ok (__xal_var_got : _root_.Int64) (__xal_var_want : _root_.Int64) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_got) (__xal_var_want))) || ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_want) ((_root_.Int64.ofInt ((1311 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_got) ((_root_.Int64.ofInt ((13 : _root_.Int)))))) || ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_got) ((_root_.Int64.ofInt ((11 : _root_.Int)))))))))))

theorem tls_hs_type_ok_aval_bridge (__xal_var_got : _root_.Int64) (__xal_var_want : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_got) (_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_want) :
    _root_.TlsQuicKeyScheduleExtracted.tls_hs_type_ok (_root_.AlienTypedPrelude.aOfI64 __xal_var_got) (_root_.AlienTypedPrelude.aOfI64 __xal_var_want) = _root_.AlienTypedPrelude.aOfBool (tls_hs_type_ok __xal_var_got __xal_var_want) := by
  have _he0 : (_root_.Int64.ofInt 1311).toInt = 1311 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 1311 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 1311) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 1311) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he1 : (_root_.Int64.ofInt 13).toInt = 13 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl1 : _root_.AlienPrelude.AVal.int 13 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 13) := by rw [_root_.AlienTypedPrelude.aOfI64, _he1]
  have _hb1 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 13) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he2 : (_root_.Int64.ofInt 11).toInt = 11 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl2 : _root_.AlienPrelude.AVal.int 11 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 11) := by rw [_root_.AlienTypedPrelude.aOfI64, _he2]
  have _hb2 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 11) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.TlsQuicKeyScheduleExtracted.tls_hs_type_ok, tls_hs_type_ok, _hfx0, _hfx1, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def tls_seq_count (__xal_var_seq : Word64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.AlienTypedPrelude.aFx61Ge ((__xal_var_seq).hi) ((_root_.Int64.ofInt ((16 : _root_.Int)))))) then ((68719476736 : _root_.Int)) else (((_root_.AlienTypedPrelude.aFx61Add ((_root_.AlienTypedPrelude.aFx61Mul ((__xal_var_seq).hi) ((_root_.Int64.ofInt ((4294967296 : _root_.Int)))))) ((__xal_var_seq).lo))).toInt))))

-- [unbridged: manual conditional AVal bridge required; reason: tls_seq_count outside total auto-bridge fragment]

def tls_record_limit (__xal_var_key_45_len : _root_.Int64) (__xal_var__95_rx : _root_.Bool) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_key_45_len) ((_root_.Int64.ofInt ((16 : _root_.Int)))))) || ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_key_45_len) ((_root_.Int64.ofInt ((33 : _root_.Int)))))))) then ((8388608 : _root_.Int)) else ((68719476736 : _root_.Int)))))

-- [unbridged: manual conditional AVal bridge required; reason: tls_record_limit outside total auto-bridge fragment]

def record_inputs_ok (__xal_var_key : (_root_.Array _root_.UInt8)) (__xal_var_nonce : (_root_.Array _root_.UInt8)) (__xal_var_n : _root_.Int64) : _root_.Bool :=
  let __xal_var_kl := (_root_.Int.ofNat (__xal_var_key).size); (((((_root_.AlienTypedPrelude.aFx61Eq ((_root_.Int64.ofInt (__xal_var_kl))) ((_root_.Int64.ofInt ((16 : _root_.Int)))))) || (((_root_.AlienTypedPrelude.aFx61Eq ((_root_.Int64.ofInt (__xal_var_kl))) ((_root_.Int64.ofInt ((32 : _root_.Int)))))) || ((((_root_.AlienTypedPrelude.aFx61Eq ((_root_.Int64.ofInt (__xal_var_kl))) ((_root_.Int64.ofInt ((33 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Eq ((_root_.Int64.ofInt ((_root_.Int.ofNat ((_root_.AlienTypedPrelude.aStrByteAtI (__xal_var_key) ((32 : _root_.Int)))).toNat)))) ((_root_.Int64.ofInt ((2 : _root_.Int))))))))))) && (((_root_.AlienTypedPrelude.aFx61Eq ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_nonce).size)))) ((_root_.Int64.ofInt ((12 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_n) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Le (__xal_var_n) ((_root_.Int64.ofInt ((68719476704 : _root_.Int)))))))))

-- [unbridged: manual conditional AVal bridge required; reason: record_inputs_ok outside total auto-bridge fragment]

def tls_rx_budget_ok (__xal_var_seq : Word64) (__xal_var_rkey : (_root_.Array _root_.UInt8)) : _root_.Bool :=
  (((_root_.TlsQuicKeyScheduleExtracted.AlienNative.tls_seq_ok __xal_var_seq)) && ((_root_.AlienTypedPrelude.aFx61Lt ((_root_.TlsQuicKeyScheduleExtracted.AlienNative.tls_seq_count __xal_var_seq)) ((_root_.TlsQuicKeyScheduleExtracted.AlienNative.tls_record_limit (_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_rkey).size))) true)))))

-- [unbridged: manual conditional AVal bridge required; reason: tls_rx_budget_ok outside total auto-bridge fragment]

def cipher_aes_128_gcm : _root_.Int64 :=
  (_root_.Int64.ofInt ((4865 : _root_.Int)))

theorem cipher_aes_128_gcm_aval_bridge :
    _root_.TlsQuicKeyScheduleExtracted.cipher_aes_128_gcm = _root_.AlienTypedPrelude.aOfI64 (cipher_aes_128_gcm) := by
  have _he0 : (_root_.Int64.ofInt 4865).toInt = 4865 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 4865 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 4865) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 4865) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.TlsQuicKeyScheduleExtracted.cipher_aes_128_gcm, cipher_aes_128_gcm, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def cipher_aes_256_gcm : _root_.Int64 :=
  (_root_.Int64.ofInt ((4866 : _root_.Int)))

theorem cipher_aes_256_gcm_aval_bridge :
    _root_.TlsQuicKeyScheduleExtracted.cipher_aes_256_gcm = _root_.AlienTypedPrelude.aOfI64 (cipher_aes_256_gcm) := by
  have _he0 : (_root_.Int64.ofInt 4866).toInt = 4866 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 4866 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 4866) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 4866) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.TlsQuicKeyScheduleExtracted.cipher_aes_256_gcm, cipher_aes_256_gcm, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def cipher_chacha20_poly1305 : _root_.Int64 :=
  (_root_.Int64.ofInt ((4867 : _root_.Int)))

theorem cipher_chacha20_poly1305_aval_bridge :
    _root_.TlsQuicKeyScheduleExtracted.cipher_chacha20_poly1305 = _root_.AlienTypedPrelude.aOfI64 (cipher_chacha20_poly1305) := by
  have _he0 : (_root_.Int64.ofInt 4867).toInt = 4867 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 4867 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 4867) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 4867) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.TlsQuicKeyScheduleExtracted.cipher_chacha20_poly1305, cipher_chacha20_poly1305, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def pref_cipher (__xal_var_pref : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61And (__xal_var_pref) ((_root_.Int64.ofInt ((65535 : _root_.Int)))))

theorem pref_cipher_aval_bridge (__xal_var_pref : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_pref) :
    _root_.TlsQuicKeyScheduleExtracted.pref_cipher (_root_.AlienTypedPrelude.aOfI64 __xal_var_pref) = _root_.AlienTypedPrelude.aOfI64 (pref_cipher __xal_var_pref) := by
  have _he0 : (_root_.Int64.ofInt 65535).toInt = 65535 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 65535 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 65535) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 65535) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.TlsQuicKeyScheduleExtracted.pref_cipher, pref_cipher, _hfx0, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def pref_classic (__xal_var_pref : _root_.Int64) : _root_.Bool :=
  (_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61And (__xal_var_pref) ((_root_.Int64.ofInt ((131072 : _root_.Int)))))) ((_root_.Int64.ofInt ((131072 : _root_.Int)))))

theorem pref_classic_aval_bridge (__xal_var_pref : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_pref) :
    _root_.TlsQuicKeyScheduleExtracted.pref_classic (_root_.AlienTypedPrelude.aOfI64 __xal_var_pref) = _root_.AlienTypedPrelude.aOfBool (pref_classic __xal_var_pref) := by
  have _he0 : (_root_.Int64.ofInt 131072).toInt = 131072 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 131072 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 131072) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 131072) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.TlsQuicKeyScheduleExtracted.pref_classic, pref_classic, _hfx0, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def pref_pq_only (__xal_var_pref : _root_.Int64) : _root_.Bool :=
  (((!(_root_.TlsQuicKeyScheduleExtracted.AlienNative.pref_classic __xal_var_pref))) && ((_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61And (__xal_var_pref) ((_root_.Int64.ofInt ((262144 : _root_.Int)))))) ((_root_.Int64.ofInt ((262144 : _root_.Int)))))))

-- [unbridged: manual conditional AVal bridge required; reason: pref_pq_only outside total auto-bridge fragment]

def pref_offer_pq (__xal_var_pref : _root_.Int64) : _root_.Bool :=
  (((!(_root_.TlsQuicKeyScheduleExtracted.AlienNative.pref_classic __xal_var_pref))) && ((((_root_.TlsQuicKeyScheduleExtracted.AlienNative.pref_pq_only __xal_var_pref)) || ((_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61And (__xal_var_pref) ((_root_.Int64.ofInt ((65536 : _root_.Int)))))) ((_root_.Int64.ofInt ((65536 : _root_.Int)))))))))

-- [unbridged: manual conditional AVal bridge required; reason: pref_offer_pq outside total auto-bridge fragment]

def quic_key_len (__xal_var_cipher : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_cipher) (_root_.TlsQuicKeyScheduleExtracted.AlienNative.cipher_aes_128_gcm))) then ((16 : _root_.Int)) else ((32 : _root_.Int)))))

-- [unbridged: manual conditional AVal bridge required; reason: quic_key_len outside total auto-bridge fragment]

def quic_secret_len_ok (__xal_var_secret : (_root_.Array _root_.UInt8)) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Eq ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_secret).size)))) ((_root_.Int64.ofInt ((32 : _root_.Int)))))) || ((_root_.AlienTypedPrelude.aFx61Eq ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_secret).size)))) ((_root_.Int64.ofInt ((48 : _root_.Int)))))))

-- [unbridged: manual conditional AVal bridge required; reason: quic_secret_len_ok outside total auto-bridge fragment]

def quic_suite_for_key (__xal_var_cipher : _root_.Int64) (__xal_var_key : (_root_.Array _root_.UInt8)) : _root_.Int64 :=
  (if ((_root_.AlienTypedPrelude.aFx61Eq ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_key).size)))) ((_root_.Int64.ofInt ((16 : _root_.Int)))))) then (_root_.TlsQuicKeyScheduleExtracted.AlienNative.cipher_aes_128_gcm) else ((if ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_cipher) (_root_.TlsQuicKeyScheduleExtracted.AlienNative.cipher_aes_256_gcm))) then (_root_.TlsQuicKeyScheduleExtracted.AlienNative.cipher_aes_256_gcm) else (_root_.TlsQuicKeyScheduleExtracted.AlienNative.cipher_chacha20_poly1305))))

-- [unbridged: manual conditional AVal bridge required; reason: quic_suite_for_key outside total auto-bridge fragment]

def quic_aead_conf_limit (__xal_var_cipher : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_cipher) (_root_.TlsQuicKeyScheduleExtracted.AlienNative.cipher_chacha20_poly1305))) then ((9007199254740991 : _root_.Int)) else ((8388608 : _root_.Int)))))

-- [unbridged: manual conditional AVal bridge required; reason: quic_aead_conf_limit outside total auto-bridge fragment]

def quic_aead_integ_limit (__xal_var_cipher : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_cipher) (_root_.TlsQuicKeyScheduleExtracted.AlienNative.cipher_chacha20_poly1305))) then ((68719476736 : _root_.Int)) else ((4503599627370496 : _root_.Int)))))

-- [unbridged: manual conditional AVal bridge required; reason: quic_aead_integ_limit outside total auto-bridge fragment]

def reserved_ok (__xal_var_b0 : _root_.Int64) (__xal_var_long : _root_.Bool) (__xal_var_strict : _root_.Bool) : _root_.Bool :=
  (if (__xal_var_long) then ((_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61And (__xal_var_b0) ((_root_.Int64.ofInt ((12 : _root_.Int)))))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) else ((_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61And (__xal_var_b0) ((_root_.Int64.ofInt ((if (__xal_var_strict) then ((28 : _root_.Int)) else ((24 : _root_.Int)))))))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))))

-- [unbridged: manual conditional AVal bridge required; reason: reserved_ok outside total auto-bridge fragment]

def swap32 (__xal_var_v : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61Or ((_root_.AlienTypedPrelude.aFx61Or ((_root_.AlienTypedPrelude.aFx61ShlLit ((_root_.AlienTypedPrelude.aFx61And (__xal_var_v) ((_root_.Int64.ofInt ((255 : _root_.Int)))))) 24)) ((_root_.AlienTypedPrelude.aFx61ShlLit ((_root_.AlienTypedPrelude.aFx61And (__xal_var_v) ((_root_.Int64.ofInt ((65280 : _root_.Int)))))) 8)))) ((_root_.AlienTypedPrelude.aFx61Or ((_root_.AlienTypedPrelude.aFx61And ((_root_.AlienTypedPrelude.aFx61ShrLit (__xal_var_v) 8)) ((_root_.Int64.ofInt ((65280 : _root_.Int)))))) ((_root_.AlienTypedPrelude.aFx61And ((_root_.AlienTypedPrelude.aFx61ShrLit (__xal_var_v) 24)) ((_root_.Int64.ofInt ((255 : _root_.Int)))))))))

theorem swap32_aval_bridge (__xal_var_v : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_v) :
    _root_.TlsQuicKeyScheduleExtracted.swap32 (_root_.AlienTypedPrelude.aOfI64 __xal_var_v) = _root_.AlienTypedPrelude.aOfI64 (swap32 __xal_var_v) := by
  have _he0 : (_root_.Int64.ofInt 255).toInt = 255 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 255 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 255) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 255) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he1 : (_root_.Int64.ofInt 24).toInt = 24 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl1 : _root_.AlienPrelude.AVal.int 24 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 24) := by rw [_root_.AlienTypedPrelude.aOfI64, _he1]
  have _hb1 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 24) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he2 : (_root_.Int64.ofInt 65280).toInt = 65280 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl2 : _root_.AlienPrelude.AVal.int 65280 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 65280) := by rw [_root_.AlienTypedPrelude.aOfI64, _he2]
  have _hb2 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 65280) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have _he3 : (_root_.Int64.ofInt 8).toInt = 8 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl3 : _root_.AlienPrelude.AVal.int 8 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 8) := by rw [_root_.AlienTypedPrelude.aOfI64, _he3]
  have _hb3 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 8) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.TlsQuicKeyScheduleExtracted.swap32, swap32, _hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _hl3, _he3, _hb3, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _hl3, _he3, _hb3, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _hl3, _he3, _hb3, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hl0, _he0, _hb0, _hl1, _he1, _hb1, _hl2, _he2, _hb2, _hl3, _he3, _hb3, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

-- [alien-lean --typed] omitted TlsQuicKeyScheduleExtracted.AlienNative.pn_nonce: unsupported body expression or callee
def reserved_set (__xal_var_long : _root_.Bool) (__xal_var_b0 : _root_.Int64) : _root_.Bool :=
  (!(_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61And (__xal_var_b0) ((_root_.Int64.ofInt ((if (__xal_var_long) then ((12 : _root_.Int)) else ((24 : _root_.Int)))))))) ((_root_.Int64.ofInt ((0 : _root_.Int))))))

-- [unbridged: manual conditional AVal bridge required; reason: reserved_set outside total auto-bridge fragment]

-- [alien-lean --typed] omitted TlsQuicKeyScheduleExtracted.AlienNative.ku_empty: unsupported body expression or callee
-- [alien-lean --typed] omitted TlsQuicKeyScheduleExtracted.AlienNative.ku_clear_prev: unsupported body expression or callee
-- [alien-lean --typed] omitted TlsQuicKeyScheduleExtracted.AlienNative.ku_inc_tx_pkts: unsupported body expression or callee
-- [alien-lean --typed] omitted TlsQuicKeyScheduleExtracted.AlienNative.ku_fail: unsupported body expression or callee
def close_space_idx (__xal_var_k0 : _root_.Bool) (__xal_var_k1 : _root_.Bool) (__xal_var_k2 : _root_.Bool) (__xal_var_state : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if (__xal_var_k2) then ((if ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_state) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) then ((2 : _root_.Int)) else ((if (__xal_var_k1) then ((1 : _root_.Int)) else ((2 : _root_.Int)))))) else ((if (__xal_var_k1) then ((1 : _root_.Int)) else ((if (__xal_var_k0) then ((0 : _root_.Int)) else (((-1) : _root_.Int)))))))))

-- [unbridged: manual conditional AVal bridge required; reason: close_space_idx outside total auto-bridge fragment]

-- [alien-lean --typed] omitted TlsQuicKeyScheduleExtracted.AlienNative.bytes_ct_eq_loop: unclassified or mutual recursive loop
-- [alien-lean --typed] omitted TlsQuicKeyScheduleExtracted.AlienNative.ranges_has: unsupported loop body or refined carrier
-- [alien-lean --typed] omitted TlsQuicKeyScheduleExtracted.AlienNative.bytes_ct_eq: unsupported body expression or callee
-- [alien-lean --typed] omitted TlsQuicKeyScheduleExtracted.AlienNative.pn_window_dup: unsupported body expression or callee
end AlienNative

end TlsQuicKeyScheduleExtracted
