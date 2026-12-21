-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace OsNetHardeningExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

structure H2dyntable where
  entries : List AVal
  size : Int
  max_size : Int
  deriving Repr, DecidableEq

@[simp] def make_h2dyntable (__xal_var_entries : AVal) (__xal_var_size : AVal) (__xal_var_max_45_size : AVal) : AVal := (aGuardTy (aIsList __xal_var_entries) __xal_var_entries (aGuard (aIn61 __xal_var_size) (aGuard (aIn61 __xal_var_max_45_size) (AVal.vec [AVal.sym "__struct_h2dyntable", __xal_var_entries, __xal_var_size, __xal_var_max_45_size]))))
@[simp] def h2dyntable_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_h2dyntable", _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def h2dyntable_entries (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_h2dyntable" 3) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy (aIsList __xal_ret) __xal_ret __xal_ret))
@[simp] def h2dyntable_with_entries (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_h2dyntable" 3) v) v (aGuardTy (aIsList nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def h2dyntable_size (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_h2dyntable" 3) v) v (aRet61 (aVecRef v (AVal.int 2)))
@[simp] def h2dyntable_with_size (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_h2dyntable" 3) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def h2dyntable_max_size (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_h2dyntable" 3) v) v (aRet61 (aVecRef v (AVal.int 3)))
@[simp] def h2dyntable_with_max_size (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_h2dyntable" 3) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 3) nv))

/-- Alien type: Int -/
def quic_reasm_max_segs : AVal :=
  (aRet61 (AVal.int 64))

def quic_reasm_max_segs_int : Int :=
  64

@[simp] def quic_reasm_max_segs_typed : Int :=
  64

/-- Alien type: (srtt : Int) -> (rvar : Int) -> (probes : Int) -> (max_pto_ms : Int) -> Int -/
def os_net_quic_compute_pto_from_rtt (__xal_var_srtt : AVal) (__xal_var_rvar : AVal) (__xal_var_probes : AVal) (__xal_var_max_45_pto_45_ms : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_srtt) (aGuard (aIn61 __xal_var_rvar) (aGuard (aIn61 __xal_var_probes) (aGuard (aIn61 __xal_var_max_45_pto_45_ms) (aRet61 (if aTruth (aFxLt __xal_var_max_45_pto_45_ms (AVal.int 1)) then (AVal.int 1) else (let __xal_var_s := (if aTruth (aFxLt __xal_var_srtt (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxGt __xal_var_srtt __xal_var_max_45_pto_45_ms) then __xal_var_max_45_pto_45_ms else __xal_var_srtt)); (let __xal_var_rv := (if aTruth (aFxLt __xal_var_rvar (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxGt __xal_var_rvar __xal_var_max_45_pto_45_ms) then __xal_var_max_45_pto_45_ms else __xal_var_rvar)); (let __xal_var_var4 := (if aTruth (aFxGt __xal_var_rv (aFxDiv __xal_var_max_45_pto_45_ms (AVal.int 4))) then __xal_var_max_45_pto_45_ms else (aFxMul (AVal.int 4) __xal_var_rv)); (let __xal_var_v1 := (if aTruth (aFxGt __xal_var_var4 (AVal.int 1)) then __xal_var_var4 else (AVal.int 1)); (let __xal_var_base := (if aTruth (let __xal_or := (aFxGt __xal_var_v1 (aFxSub __xal_var_max_45_pto_45_ms __xal_var_s)); if aTruth __xal_or then __xal_or else (aFxGt (AVal.int 25) (aFxSub __xal_var_max_45_pto_45_ms (aFxAdd __xal_var_s __xal_var_v1)))) then __xal_var_max_45_pto_45_ms else (aFxAdd __xal_var_s (aFxAdd __xal_var_v1 (AVal.int 25)))); (let __xal_var_sh := (if aTruth (aFxLt __xal_var_probes (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxGt __xal_var_probes (AVal.int 6)) then (AVal.int 6) else __xal_var_probes)); (if aTruth (aFxGt __xal_var_base (aFxShr __xal_var_max_45_pto_45_ms __xal_var_sh)) then __xal_var_max_45_pto_45_ms else (let __xal_var_raw := (aFxShl __xal_var_base __xal_var_sh); (if aTruth (aFxLt __xal_var_raw (AVal.int 1)) then (AVal.int 1) else __xal_var_raw)))))))))))))))

/-- Alien type: Int -/
def h2_max_header_table_size : AVal :=
  (aRet61 (AVal.int 4096))

def h2_max_header_table_size_int : Int :=
  4096

@[simp] def h2_max_header_table_size_typed : Int :=
  4096

/-- Alien type: Int -/
def h2_max_header_list_size : AVal :=
  (aRet61 (AVal.int 16384))

def h2_max_header_list_size_int : Int :=
  16384

@[simp] def h2_max_header_list_size_typed : Int :=
  16384

/-- Alien type: Int -/
def h2_max_headers : AVal :=
  (aRet61 (AVal.int 128))

def h2_max_headers_int : Int :=
  128

@[simp] def h2_max_headers_typed : Int :=
  128

/-- Alien type: (name : List UInt8) -> (val : List UInt8) -> Int -/
def hpack_entry_size (__xal_var_name : AVal) (__xal_var_val : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_name) __xal_var_name (aGuardTy (aIsStr __xal_var_val) __xal_var_val (aRet61 (aFxAdd (aFxAdd (aLen __xal_var_name) (aLen __xal_var_val)) (AVal.int 32)))))

/-- Alien type: (max_size : Int) -> H2dyntable -/
def os_net_h2_hpack_dyn_new (__xal_var_max_45_size : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_max_45_size) (let __xal_ret := (let __xal_var_ms := (if aTruth (aFxLt __xal_var_max_45_size (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxGt __xal_var_max_45_size (AVal.int 4096)) then (AVal.int 4096) else __xal_var_max_45_size)); (make_h2dyntable AVal.nil (AVal.int 0) __xal_var_ms)); (aGuardTy ((aIsBoxedStruct "__struct_h2dyntable" 3) __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: Int -/
def srv_cookie_rotate_ms : AVal :=
  (aRet61 (AVal.int 60000))

def srv_cookie_rotate_ms_int : Int :=
  60000

@[simp] def srv_cookie_rotate_ms_typed : Int :=
  60000

/-- Alien type: Int -/
def srv_max_consumed_cookies : AVal :=
  (aRet61 (AVal.int 256))

def srv_max_consumed_cookies_int : Int :=
  256

@[simp] def srv_max_consumed_cookies_typed : Int :=
  256

end OsNetHardeningExtracted
