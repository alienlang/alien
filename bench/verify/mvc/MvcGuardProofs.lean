-- @alien-proof: proof-of-extracted
-- @alien-extraction-check: bench/verify/bound/check-bound-extraction.aln
/- Local redirects, session nonces and the changeset write gate, proved over the shipped code.

   The block below is the whole pure closure of four decisions:
   - `mvc.controller/mvc-local-redirect-target`, which `redirect-to`, `redirect-with-flash` and the OIDC login flow use
     for every caller-supplied path, and the check inside it, `mvc-safe-local-redirect-p`.
   - `mvc.session/mvc-nonce-encode`, which `mvc.app` calls once per request for the cookie AEAD nonce.
   - `mvc.changeset/cs-write-refusal`, which all seven repository create and update paths in `mvc.model` and
     `mvc.model_pin` ask before a write, with the constructors that feed it.

   Limits. `staysOnSite` is a handwritten reading of the WHATWG URL parser for a reference on an http or https page. It
   stops at the host: dot segments and percent escapes stay inside the path and are not modelled. Allowlisted external
   redirects are not covered. That the allocator hands out each (epoch, slot, sequence) once is not proved here, only
   that distinct triples give distinct nonces. Strings are shorter than 2^60 bytes. `fuel` bounds the extracted scan:
   running out of it refuses the target.
-/

-- BEGIN EXTRACTED BOUND
-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace MvcGuardProofs

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

inductive ResultResult (ok : Type) (err : Type) where
  | result_ok (val : ok) : ResultResult ok err
  | result_err (__xal_f_err : err) : ResultResult ok err
  deriving Repr, DecidableEq

structure MvcCoreFielderr where
  field : List UInt8
  code : List UInt8
  msg : List UInt8
  deriving Repr, DecidableEq

@[simp] def mvc_core_make_fielderr (__xal_var_field : AVal) (__xal_var_code : AVal) (__xal_var_msg : AVal) : AVal := (aGuardTy (aIsStr __xal_var_field) __xal_var_field (aGuardTy (aIsStr __xal_var_code) __xal_var_code (aGuardTy (aIsStr __xal_var_msg) __xal_var_msg (AVal.vec [AVal.sym "__struct_mvc.core/fielderr", __xal_var_field, __xal_var_code, __xal_var_msg]))))
@[simp] def mvc_core_fielderr_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_mvc.core/fielderr", _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def mvc_core_fielderr_field (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_mvc.core/fielderr" 3) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def mvc_core_fielderr_with_field (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_mvc.core/fielderr" 3) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def mvc_core_fielderr_code (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_mvc.core/fielderr" 3) v) v (let __xal_ret := (aVecRef v (AVal.int 2)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def mvc_core_fielderr_with_code (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_mvc.core/fielderr" 3) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 2) nv))
@[simp] def mvc_core_fielderr_msg (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_mvc.core/fielderr" 3) v) v (let __xal_ret := (aVecRef v (AVal.int 3)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def mvc_core_fielderr_with_msg (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_mvc.core/fielderr" 3) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 3) nv))

structure MvcCoreChangeset (a : Type) where
  model_tag : AVal
  op_kind : AVal
  expected_ver : Int
  data : a
  errors : List MvcCoreFielderr
  valid : Bool
  deriving Repr, DecidableEq

@[simp] def mvc_core_make_changeset (__xal_var_model_45_tag : AVal) (__xal_var_op_45_kind : AVal) (__xal_var_expected_45_ver : AVal) (__xal_var_data : AVal) (__xal_var_errors : AVal) (__xal_var_valid : AVal) : AVal := (aGuardTy (aIsSym __xal_var_model_45_tag) __xal_var_model_45_tag (aGuardTy (aIsSym __xal_var_op_45_kind) __xal_var_op_45_kind (aGuard (aIn61 __xal_var_expected_45_ver) (aGuardTy (aIsList __xal_var_errors) __xal_var_errors (AVal.vec [AVal.sym "__struct_mvc.core/changeset", __xal_var_model_45_tag, __xal_var_op_45_kind, __xal_var_expected_45_ver, __xal_var_data, __xal_var_errors, __xal_var_valid])))))
@[simp] def mvc_core_changeset_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_mvc.core/changeset", _, _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def mvc_core_changeset_model_tag (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_mvc.core/changeset" 6) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy (aIsSym __xal_ret) __xal_ret __xal_ret))
@[simp] def mvc_core_changeset_with_model_tag (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_mvc.core/changeset" 6) v) v (aGuardTy (aIsSym nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def mvc_core_changeset_op_kind (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_mvc.core/changeset" 6) v) v (let __xal_ret := (aVecRef v (AVal.int 2)); (aGuardTy (aIsSym __xal_ret) __xal_ret __xal_ret))
@[simp] def mvc_core_changeset_with_op_kind (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_mvc.core/changeset" 6) v) v (aGuardTy (aIsSym nv) nv (aVecSet v (AVal.int 2) nv))
@[simp] def mvc_core_changeset_expected_ver (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_mvc.core/changeset" 6) v) v (aRet61 (aVecRef v (AVal.int 3)))
@[simp] def mvc_core_changeset_with_expected_ver (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_mvc.core/changeset" 6) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 3) nv))
@[simp] def mvc_core_changeset_data (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_mvc.core/changeset" 6) v) v (aVecRef v (AVal.int 4))
@[simp] def mvc_core_changeset_with_data (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_mvc.core/changeset" 6) v) v (aVecSet v (AVal.int 4) nv)
@[simp] def mvc_core_changeset_errors (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsBoxedStruct "__struct_mvc.core/changeset" 6) v) v (let __xal_ret := (aVecRef v (AVal.int 5)); (aGuardTy (aIsList __xal_ret) __xal_ret __xal_ret))
@[simp] def mvc_core_changeset_with_errors (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_mvc.core/changeset" 6) v) v (aGuardTy (aIsList nv) nv (aVecSet v (AVal.int 5) nv))
@[simp] def mvc_core_changeset_valid (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 6) | _ => aGuardTy ((aIsBoxedStruct "__struct_mvc.core/changeset" 6) v) v (aVecRef v (AVal.int 6))
@[simp] def mvc_core_changeset_with_valid (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_mvc.core/changeset" 6) v) v (aVecSet v (AVal.int 6) nv)

/-- Alien type: (model_tag : AVal) -> (op_kind : AVal) -> (expected_ver : Int) -> (data : a) -> (errors : List MvcCoreFielderr) -> MvcCoreChangeset a -/
def mvc_core_changeset_new (__xal_var_model_45_tag : AVal) (__xal_var_op_45_kind : AVal) (__xal_var_expected_45_ver : AVal) (__xal_var_data : AVal) (__xal_var_errors : AVal) : AVal :=
  (aGuardTy (aIsSym __xal_var_model_45_tag) __xal_var_model_45_tag (aGuardTy (aIsSym __xal_var_op_45_kind) __xal_var_op_45_kind (aGuard (aIn61 __xal_var_expected_45_ver) (aGuardTy (aIsList __xal_var_errors) __xal_var_errors (let __xal_ret := (mvc_core_make_changeset __xal_var_model_45_tag __xal_var_op_45_kind __xal_var_expected_45_ver __xal_var_data __xal_var_errors (aNull __xal_var_errors)); (aGuardTy ((aIsBoxedStruct "__struct_mvc.core/changeset" 6) __xal_ret) __xal_ret __xal_ret))))))

/-- Alien type: (cs : MvcCoreChangeset a) -> (e : MvcCoreFielderr) -> MvcCoreChangeset a -/
def mvc_core_changeset_with_error (__xal_var_cs : AVal) (__xal_var_e : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_mvc.core/changeset" 6) __xal_var_cs) __xal_var_cs (aGuardTy ((aIsBoxedStruct "__struct_mvc.core/fielderr" 3) __xal_var_e) __xal_var_e (let __xal_ret := (let __xal_var_es := (mvc_core_changeset_errors __xal_var_cs); (mvc_core_make_changeset (mvc_core_changeset_model_tag __xal_var_cs) (mvc_core_changeset_op_kind __xal_var_cs) (mvc_core_changeset_expected_ver __xal_var_cs) (mvc_core_changeset_data __xal_var_cs) (if aTruth (aNull __xal_var_es) then (aList [__xal_var_e]) else (if aTruth (aNull (aCdr __xal_var_es)) then (aCons (aCar __xal_var_es) (aList [__xal_var_e])) else (if aTruth (aNull (aCdr (aCdr __xal_var_es))) then (aCons (aCar __xal_var_es) (aCons (aCadr __xal_var_es) (aList [__xal_var_e]))) else (aAppend __xal_var_es (aList [__xal_var_e]))))) AVal.nil)); (aGuardTy ((aIsBoxedStruct "__struct_mvc.core/changeset" 6) __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (boot_epoch : Int) -> (worker_slot : Int) -> (seal_seq : Int) -> ResultResult (List UInt8) (List UInt8) -/
def mvc_session_mvc_nonce_encode (__xal_var_boot_45_epoch : AVal) (__xal_var_worker_45_slot : AVal) (__xal_var_seal_45_seq : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_boot_45_epoch) (aGuard (aIn61 __xal_var_worker_45_slot) (aGuard (aIn61 __xal_var_seal_45_seq) (let __xal_ret := (if aTruth (let __xal_or := (aFxLt __xal_var_boot_45_epoch (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGe __xal_var_boot_45_epoch (AVal.int 2147483648)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_worker_45_slot (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGe __xal_var_worker_45_slot (AVal.int 65536)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_seal_45_seq (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_seal_45_seq (AVal.int 1099511627776))))))) then (let __xg1 := (AVal.str ([115, 101, 115, 115, 105, 111, 110, 58, 32, 110, 111, 110, 99, 101, 32, 97, 108, 108, 111, 99, 97, 116, 111, 114, 32, 101, 120, 104, 97, 117, 115, 116, 101, 100, 32, 111, 114, 32, 105, 110, 118, 97, 108, 105, 100] : List UInt8)); (AVal.vec [AVal.err "__data_13:result/result:result/err", __xg1])) else (let __xal_var_w0 := (aFxOr (aFxAnd (aFxShr __xal_var_boot_45_epoch (AVal.int 24)) (AVal.int 255)) (aFxOr (aFxShl (aFxAnd (aFxShr __xal_var_boot_45_epoch (AVal.int 16)) (AVal.int 255)) (AVal.int 8)) (aFxOr (aFxShl (aFxAnd (aFxShr __xal_var_boot_45_epoch (AVal.int 8)) (AVal.int 255)) (AVal.int 16)) (aFxShl (aFxAnd __xal_var_boot_45_epoch (AVal.int 255)) (AVal.int 24))))); (let __xal_var_w1 := (aFxOr (aFxAnd (aFxShr __xal_var_worker_45_slot (AVal.int 8)) (AVal.int 255)) (aFxOr (aFxShl (aFxAnd __xal_var_worker_45_slot (AVal.int 255)) (AVal.int 8)) (aFxOr (aFxShl (aFxAnd (aFxShr __xal_var_seal_45_seq (AVal.int 40)) (AVal.int 255)) (AVal.int 16)) (aFxShl (aFxAnd (aFxShr __xal_var_seal_45_seq (AVal.int 32)) (AVal.int 255)) (AVal.int 24))))); (let __xal_var_w2 := (aFxOr (aFxAnd (aFxShr __xal_var_seal_45_seq (AVal.int 24)) (AVal.int 255)) (aFxOr (aFxShl (aFxAnd (aFxShr __xal_var_seal_45_seq (AVal.int 16)) (AVal.int 255)) (AVal.int 8)) (aFxOr (aFxShl (aFxAnd (aFxShr __xal_var_seal_45_seq (AVal.int 8)) (AVal.int 255)) (AVal.int 16)) (aFxShl (aFxAnd __xal_var_seal_45_seq (AVal.int 255)) (AVal.int 24))))); (let __xal_var_sb0 := (aStrbufNew (AVal.int 12)); (let __xal_var_sb1 := (aStrbufPushU32 __xal_var_sb0 __xal_var_w0); (let __xal_var_sb2 := (aStrbufPushU32 __xal_var_sb1 __xal_var_w1); (let __xal_var_sb3 := (aStrbufPushU32 __xal_var_sb2 __xal_var_w2); (let __xg1 := (aStrbufToStr __xal_var_sb3); (AVal.vec [AVal.err "__data_13:result/result:result/ok", __xg1])))))))))); (aGuardTy ((fun __xal_v => aIsDataTag "__data_13:result/result:result/ok" __xal_v || aIsDataTag "__data_13:result/result:result/err" __xal_v) __xal_ret) __xal_ret __xal_ret)))))

/-- Alien type: (model_tag : AVal) -> (op_kind : AVal) -> (expected_ver : Int) -> (data : a) -> MvcCoreChangeset a -/
def mvc_changeset_cs_new (__xal_var_model_45_tag : AVal) (__xal_var_op_45_kind : AVal) (__xal_var_expected_45_ver : AVal) (__xal_var_data : AVal) : AVal :=
  (aGuardTy (aIsSym __xal_var_model_45_tag) __xal_var_model_45_tag (aGuardTy (aIsSym __xal_var_op_45_kind) __xal_var_op_45_kind (aGuard (aIn61 __xal_var_expected_45_ver) (let __xal_ret := (mvc_core_changeset_new __xal_var_model_45_tag __xal_var_op_45_kind __xal_var_expected_45_ver __xal_var_data AVal.nil); (aGuardTy ((aIsBoxedStruct "__struct_mvc.core/changeset" 6) __xal_ret) __xal_ret __xal_ret)))))

/-- Alien type: (cs : MvcCoreChangeset a) -> (field : List UInt8) -> (code : List UInt8) -> (msg : List UInt8) -> MvcCoreChangeset a -/
def mvc_changeset_cs_add_error (__xal_var_cs : AVal) (__xal_var_field : AVal) (__xal_var_code : AVal) (__xal_var_msg : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_mvc.core/changeset" 6) __xal_var_cs) __xal_var_cs (aGuardTy (aIsStr __xal_var_field) __xal_var_field (aGuardTy (aIsStr __xal_var_code) __xal_var_code (aGuardTy (aIsStr __xal_var_msg) __xal_var_msg (let __xal_ret := (mvc_core_changeset_with_error __xal_var_cs (mvc_core_make_fielderr __xal_var_field __xal_var_code __xal_var_msg)); (aGuardTy ((aIsBoxedStruct "__struct_mvc.core/changeset" 6) __xal_ret) __xal_ret __xal_ret))))))

/-- Alien type: (cs : MvcCoreChangeset a) -> Bool -/
def mvc_changeset_cs_valid_p (__xal_var_cs : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_mvc.core/changeset" 6) __xal_var_cs) __xal_var_cs (if aTruth (mvc_core_changeset_valid __xal_var_cs) then (aNull (mvc_core_changeset_errors __xal_var_cs)) else AVal.nil))

/-- Alien type: (cs : MvcCoreChangeset a) -> (tag : AVal) -> (op : AVal) -> AVal -/
def mvc_changeset_cs_write_refusal (__xal_var_cs : AVal) (__xal_var_tag : AVal) (__xal_var_op : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_mvc.core/changeset" 6) __xal_var_cs) __xal_var_cs (aGuardTy (aIsSym __xal_var_tag) __xal_var_tag (aGuardTy (aIsSym __xal_var_op) __xal_var_op (let __xal_ret := (let __xal_var_k := (mvc_core_changeset_op_kind __xal_var_cs); (if aTruth (aNot (mvc_changeset_cs_valid_p __xal_var_cs)) then (AVal.str ([105, 110, 118, 97, 108, 105, 100, 32, 99, 104, 97, 110, 103, 101, 115, 101, 116] : List UInt8)) else (if aTruth (aNot (aEqual (mvc_core_changeset_model_tag __xal_var_cs) __xal_var_tag)) then (AVal.str ([99, 104, 97, 110, 103, 101, 115, 101, 116, 32, 109, 111, 100, 101, 108, 32, 109, 105, 115, 109, 97, 116, 99, 104] : List UInt8)) else (if aTruth (aEq __xal_var_op (AVal.sym "create")) then (if aTruth (aEq __xal_var_k (AVal.sym "create")) then AVal.nil else (AVal.str ([101, 120, 112, 101, 99, 116, 101, 100, 32, 99, 114, 101, 97, 116, 101, 32, 99, 104, 97, 110, 103, 101, 115, 101, 116] : List UInt8))) else (if aTruth (aEq __xal_var_op (AVal.sym "update")) then (if aTruth (aEq __xal_var_k (AVal.sym "update")) then AVal.nil else (AVal.str ([101, 120, 112, 101, 99, 116, 101, 100, 32, 117, 112, 100, 97, 116, 101, 32, 99, 104, 97, 110, 103, 101, 115, 101, 116] : List UInt8))) else (if aTruth (if aTruth (aEq __xal_var_op (AVal.sym "upsert")) then (let __xal_or := (aEq __xal_var_k (AVal.sym "create")); if aTruth __xal_or then __xal_or else (aEq __xal_var_k (AVal.sym "update"))) else AVal.nil) then AVal.nil else (AVal.str ([101, 120, 112, 101, 99, 116, 101, 100, 32, 99, 114, 101, 97, 116, 101, 32, 111, 114, 32, 117, 112, 100, 97, 116, 101, 32, 99, 104, 97, 110, 103, 101, 115, 101, 116] : List UInt8)))))))); (aGuardTy (aIsOpt aIsStr __xal_ret) __xal_ret __xal_ret)))))

/-- Alien type: (s : List UInt8) -> (i : Int) -> Bool -/
def mvc_controller_location_bytes_p (fuel : Nat) (__xal_var_s : AVal) (__xal_var_i : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsStr __xal_var_s) __xal_var_s (aGuard (aIn61 __xal_var_i) (if aTruth (aFxGe __xal_var_i (aLen __xal_var_s)) then aTrue else (let __xal_var_b := (aCharCodeAt __xal_var_s __xal_var_i); (if aTruth (aFxGt __xal_var_b (AVal.int 31)) then (if aTruth (aNot (aFxEq __xal_var_b (AVal.int 92))) then (if aTruth (aNot (aFxEq __xal_var_b (AVal.int 127))) then (mvc_controller_location_bytes_p fuel __xal_var_s (aFxAdd __xal_var_i (AVal.int 1))) else AVal.nil) else AVal.nil) else AVal.nil)))))

/-- Alien type: (s : List UInt8) -> Bool -/
def mvc_controller_mvc_safe_local_redirect_p (fuel : Nat) (__xal_var_s : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_s) __xal_var_s (let __xal_var_n := (aLen __xal_var_s); (if aTruth (aFxGe __xal_var_n (AVal.int 1)) then (if aTruth (aFxLe __xal_var_n (AVal.int 4096)) then (if aTruth (aFxEq (aCharCodeAt __xal_var_s (AVal.int 0)) (AVal.int 47)) then (if aTruth (let __xal_or := (aFxEq __xal_var_n (AVal.int 1)); if aTruth __xal_or then __xal_or else (aNot (aFxEq (aCharCodeAt __xal_var_s (AVal.int 1)) (AVal.int 47)))) then (mvc_controller_location_bytes_p fuel __xal_var_s (AVal.int 1)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))

/-- Alien type: (s : List UInt8) -> List UInt8 -/
def mvc_controller_mvc_local_redirect_target (fuel : Nat) (__xal_var_s : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_s) __xal_var_s (let __xal_ret := (if aTruth (mvc_controller_mvc_safe_local_redirect_p fuel __xal_var_s) then __xal_var_s else (AVal.str ([47] : List UInt8))); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret)))

namespace AlienNative

structure MvcCoreFielderr where
  field : (_root_.Array _root_.UInt8)
  code : (_root_.Array _root_.UInt8)
  msg : (_root_.Array _root_.UInt8)
  deriving _root_.Inhabited

def MvcCoreFielderr_valid (s : MvcCoreFielderr) : Prop := True
def aOf_MvcCoreFielderr (s : MvcCoreFielderr) : _root_.AlienPrelude.AVal := _root_.AlienPrelude.AVal.vec (_root_.AlienPrelude.AVal.sym "__struct_mvc.core/fielderr" :: [_root_.AlienTypedPrelude.aOfStr s.field, _root_.AlienTypedPrelude.aOfStr s.code, _root_.AlienTypedPrelude.aOfStr s.msg])
def unbox_MvcCoreFielderr (v : _root_.AlienPrelude.AVal) : MvcCoreFielderr := if _root_.AlienPrelude.aIsBoxedStruct "__struct_mvc.core/fielderr" 3 v then match v with | _root_.AlienPrelude.AVal.vec (_ :: [__xal_f0, __xal_f1, __xal_f2]) => MvcCoreFielderr.mk (_root_.AlienTypedPrelude.aFromValStr __xal_f0) (_root_.AlienTypedPrelude.aFromValStr __xal_f1) (_root_.AlienTypedPrelude.aFromValStr __xal_f2) | _ => _root_.Inhabited.default else _root_.Inhabited.default

-- [alien-lean --typed] omitted MvcGuardProofs.AlienNative.mvc_core_changeset_new: generic/variadic/untyped signature
-- [alien-lean --typed] omitted MvcGuardProofs.AlienNative.mvc_core_changeset_with_error: generic/variadic/untyped signature
-- [alien-lean --typed] omitted MvcGuardProofs.AlienNative.mvc_session_mvc_nonce_encode: unsupported parameter or return type
-- [alien-lean --typed] omitted MvcGuardProofs.AlienNative.mvc_changeset_cs_new: generic/variadic/untyped signature
-- [alien-lean --typed] omitted MvcGuardProofs.AlienNative.mvc_changeset_cs_add_error: generic/variadic/untyped signature
-- [alien-lean --typed] omitted MvcGuardProofs.AlienNative.mvc_changeset_cs_valid_p: generic/variadic/untyped signature
-- [alien-lean --typed] omitted MvcGuardProofs.AlienNative.mvc_changeset_cs_write_refusal: generic/variadic/untyped signature
def mvc_controller_location_bytes_p (fuel : _root_.Nat) (__xal_var_s : (_root_.Array _root_.UInt8)) (__xal_var_i : _root_.Int64) : _root_.Bool :=
  match fuel with
  | 0 => false
  | __xal_fuel + 1 =>
    (if ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_i) ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_s).size)))))) then (true) else ((let __xal_var_b := (_root_.AlienTypedPrelude.aStrByteAtI (__xal_var_s) ((__xal_var_i).toInt)); (((_root_.AlienTypedPrelude.aFx61Gt ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_b).toNat)))) ((_root_.Int64.ofInt ((31 : _root_.Int)))))) && ((((!(_root_.AlienTypedPrelude.aFx61Eq ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_b).toNat)))) ((_root_.Int64.ofInt ((92 : _root_.Int))))))) && ((((!(_root_.AlienTypedPrelude.aFx61Eq ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_b).toNat)))) ((_root_.Int64.ofInt ((127 : _root_.Int))))))) && ((mvc_controller_location_bytes_p __xal_fuel __xal_var_s (_root_.AlienTypedPrelude.aFx61Add (__xal_var_i) ((_root_.Int64.ofInt ((1 : _root_.Int)))))))))))))))

-- [unbridged: manual conditional AVal/fuel bridge required; fueled native def mvc_controller_location_bytes_p]

def mvc_controller_mvc_safe_local_redirect_p (fuel : _root_.Nat) (__xal_var_s : (_root_.Array _root_.UInt8)) : _root_.Bool :=
  (let __xal_var_n := (_root_.Int.ofNat (__xal_var_s).size); (((_root_.AlienTypedPrelude.aFx61Ge ((_root_.Int64.ofInt (__xal_var_n))) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Le ((_root_.Int64.ofInt (__xal_var_n))) ((_root_.Int64.ofInt ((4096 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Eq ((_root_.Int64.ofInt ((_root_.Int.ofNat ((_root_.AlienTypedPrelude.aStrByteAtI (__xal_var_s) ((0 : _root_.Int)))).toNat)))) ((_root_.Int64.ofInt ((47 : _root_.Int)))))) && ((((((_root_.AlienTypedPrelude.aFx61Eq ((_root_.Int64.ofInt (__xal_var_n))) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) || ((!(_root_.AlienTypedPrelude.aFx61Eq ((_root_.Int64.ofInt ((_root_.Int.ofNat ((_root_.AlienTypedPrelude.aStrByteAtI (__xal_var_s) ((1 : _root_.Int)))).toNat)))) ((_root_.Int64.ofInt ((47 : _root_.Int))))))))) && ((mvc_controller_location_bytes_p fuel __xal_var_s (_root_.Int64.ofInt ((1 : _root_.Int)))))))))))))

-- [unbridged: manual conditional AVal bridge required; reason: mvc_controller_mvc_safe_local_redirect_p outside total auto-bridge fragment]

def mvc_controller_mvc_local_redirect_target (fuel : _root_.Nat) (__xal_var_s : (_root_.Array _root_.UInt8)) : (_root_.Array _root_.UInt8) :=
  (if ((mvc_controller_mvc_safe_local_redirect_p fuel __xal_var_s)) then (__xal_var_s) else ((#[47] : _root_.Array _root_.UInt8)))

-- [unbridged: manual conditional AVal bridge required; reason: mvc_controller_mvc_local_redirect_target outside total auto-bridge fragment]

end AlienNative

end MvcGuardProofs
-- END EXTRACTED BOUND

namespace MvcGuardProofs

open AlienPrelude AlienTypedPrelude
set_option linter.unusedSimpArgs false
set_option linter.unusedSectionVars false

-- BEGIN DEFINITIONS
/-! ## How a browser reads a Location value

An independent statement, not extracted: the parts of the WHATWG URL parser that decide whether a reference relative
to an http or https page keeps that page's host. It trims C0 controls and spaces at both ends, removes tabs and
newlines anywhere, treats a backslash as a slash, takes a new host after two slashes, and takes a new URL after a
scheme. -/

/-- C0 control or space, trimmed at both ends. -/
def trimmed (b : UInt8) : Bool := decide (b.toNat <= 32)

/-- The reference after trimming and after dropping tabs and newlines. -/
def browserInput (s : List UInt8) : List UInt8 :=
  (((s.dropWhile trimmed).reverse.dropWhile trimmed).reverse).filter fun b =>
    !(decide (b.toNat = 9) || decide (b.toNat = 10) || decide (b.toNat = 13))

/-- Slash or backslash. -/
def slashLike (b : UInt8) : Bool := decide (b.toNat = 47) || decide (b.toNat = 92)

/-- ASCII letter. -/
def letter (b : UInt8) : Bool :=
  (decide (65 <= b.toNat) && decide (b.toNat <= 90)) || (decide (97 <= b.toNat) && decide (b.toNat <= 122))

/-- Letter, digit, plus, minus or dot. -/
def schemeByte (b : UInt8) : Bool :=
  letter b || (decide (48 <= b.toNat) && decide (b.toNat <= 57)) || decide (b.toNat = 43) || decide (b.toNat = 45) ||
    decide (b.toNat = 46)

/-- True when the reference starts with a scheme and a colon. -/
def hasScheme : List UInt8 -> Bool
  | [] => false
  | b :: rest => letter b && ((rest.dropWhile schemeByte).head? == some 58)

/-- The browser stays on the current site: no scheme, and no two leading slashes in either direction. -/
def staysOnSite (s : List UInt8) : Prop :=
  hasScheme (browserInput s) = false /\
    match browserInput s with
    | a :: b :: _ => Not (slashLike a = true /\ slashLike b = true)
    | _ => True

/-- The three nonce fields are in range: a 31-bit boot epoch, a 16-bit worker slot and a 40-bit sequence number. -/
def nonceInRange (epoch slot seq : Int) : Prop :=
  0 <= epoch /\ epoch < 2147483648 /\ 0 <= slot /\ slot < 65536 /\ 0 <= seq /\ seq < 1099511627776

/-- Byte k of n, counting from the least significant. -/
def byteOf (n : Int) (k : Nat) : UInt8 := UInt8.ofNat (n.toNat / 256 ^ k)

/-- A changeset as the shipped constructor lays it out. -/
def csVal (tag kind : String) (ver : Int) (data : AVal) (errors : List AVal) (valid : Bool) : AVal :=
  .vec [.sym "__struct_mvc.core/changeset", .sym tag, .sym kind, .int ver, data, aList errors, aBool valid]

/-- A write is refused with a message. -/
def refused (r : AVal) : Prop := Exists fun m => r = AVal.str m

/-- The condition under which a write may proceed. -/
def writeAllowed (tag kind want op : String) (errors : List AVal) (valid : Bool) : Prop :=
  valid = true /\ errors = [] /\ tag = want /\
    ((op = "create" /\ kind = "create") \/ (op = "update" /\ kind = "update") \/
      (op = "upsert" /\ (kind = "create" \/ kind = "update")))

/-- A field error as the shipped constructor lays it out. -/
def errVal (field code msg : List UInt8) : AVal :=
  .vec [.sym "__struct_mvc.core/fielderr", .str field, .str code, .str msg]

-- BEGIN SUPPORT
/-! ## Support: fixnum arithmetic on the values the extraction uses -/

private theorem fix_zero : alienInFix61 (0 : Int) := by unfold alienInFix61 aFxHalf; omega
private theorem fix_nat {n : Nat} (h : n < 1152921504606846976) : alienInFix61 (n : Int) := by
  unfold alienInFix61 aFxHalf; omega
private theorem fix_lit (n : Int) (h : 0 <= n /\ n < 1152921504606846976) : alienInFix61 n := by
  unfold alienInFix61 aFxHalf; omega

private theorem fxLt_int {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b) :
    aFxLt (.int a) (.int b) = aBool (decide (a < b)) := by
  simp only [aFxLt, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb, Bool.and_self, ite_true]
private theorem fxGt_int {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b) :
    aFxGt (.int a) (.int b) = aBool (decide (a > b)) := by
  simp only [aFxGt, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb, Bool.and_self, ite_true]
private theorem fxLe_int {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b) :
    aFxLe (.int a) (.int b) = aBool (decide (a <= b)) := by
  simp only [aFxLe, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb, Bool.and_self, ite_true]
private theorem fxGe_int {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b) :
    aFxGe (.int a) (.int b) = aBool (decide (a >= b)) := by
  simp only [aFxGe, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb, Bool.and_self, ite_true]
private theorem fxEq_int {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b) :
    aFxEq (.int a) (.int b) = aBool (decide (a = b)) := by
  simp only [aFxEq, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb, Bool.and_self, ite_true]
private theorem fxAdd_int {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b) (hs : alienInFix61 (a + b)) :
    aFxAdd (.int a) (.int b) = .int (a + b) := by
  simp only [aFxAdd, aFxAddInt, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb, Bool.and_self, ite_true,
    alien_fxWrap_of_bounds ha, alien_fxWrap_of_bounds hb, alien_fxWrap_of_bounds hs]

private theorem charAt (s : List UInt8) (i : Nat) (h : i < s.length) (hs : s.length < 1152921504606846976) :
    aCharCodeAt (.str s) (.int (i : Int)) = .int (s[i].toNat : Int) := by
  have k := aCharCodeAt_aOfStr s.toArray i (fix_nat (by omega)) (by simpa using h)
  simpa [aOfStr, aOfU8, aStrByteAt, h] using k

private theorem not_bool (b : Bool) : aNot (aBool b) = aBool (!b) := by cases b <;> rfl
private theorem truth_and (a b : Bool) : (if a = true then aBool b else AVal.nil) = aBool (a && b) := by
  cases a <;> rfl
private theorem or_let (a b : Bool) : (if a = true then aBool a else aBool b) = aBool (a || b) := by
  cases a <;> rfl

/-- The byte rule every accepted target obeys. -/
private def okByte (b : UInt8) : Bool := decide (b.toNat > 31) && !decide (b.toNat = 92) && !decide (b.toNat = 127)

variable [AValModel]

private theorem guard_str (s : List UInt8) (x v : AVal) : aGuardTy (aIsStr (.str s)) x v = v := by
  simp only [aGuardTy, aIsStr, ite_true]

private theorem loop_spec (s : List UInt8) (hs : s.length < 1152921504606846976) (fuel : Nat) :
    forall i : Nat, i <= s.length ->
      mvc_controller_location_bytes_p fuel (.str s) (.int (i : Int)) =
        aBool (decide (s.length - i < fuel) && (s.drop i).all okByte) := by
  induction fuel with
  | zero => intro i _; simp [mvc_controller_location_bytes_p]
  | succ fuel ih =>
    intro i hi
    have fi : alienInFix61 (i : Int) := fix_nat (by omega)
    have fn := fix_nat hs
    have la : aLen (.str s) = .int (s.length : Int) := by simp only [aLen, Int.ofNat_eq_natCast]
    unfold mvc_controller_location_bytes_p
    simp only [aGuardTy, aIsStr, aGuard, ite_true, alien_in61_of_bounds fi, la, fxGe_int fi fn, aTruth_aBool]
    by_cases hend : s.length <= i
    . have g : ((i : Int) >= (s.length : Int)) := by omega
      have f : s.length - i < fuel + 1 := by omega
      simp only [g, f, decide_true, ite_true, List.drop_eq_nil_of_le hend, List.all_nil, Bool.and_self]; rfl
    . have g : Not ((i : Int) >= (s.length : Int)) := by omega
      have hlt : i < s.length := by omega
      have fb : alienInFix61 (s[i].toNat : Int) := fix_nat (by have := s[i].toNat_lt; omega)
      have fs : alienInFix61 ((i : Int) + 1) := by unfold alienInFix61 aFxHalf; omega
      have en : (i : Int) + 1 = ((i + 1 : Nat) : Int) := by omega
      have b1 : decide ((s[i].toNat : Int) > 31) = decide (s[i].toNat > 31) := by
        apply Bool.eq_iff_iff.mpr; simp only [decide_eq_true_eq]; omega
      have b2 : decide ((s[i].toNat : Int) = 92) = decide (s[i].toNat = 92) := by
        apply Bool.eq_iff_iff.mpr; simp only [decide_eq_true_eq]; omega
      have b3 : decide ((s[i].toNat : Int) = 127) = decide (s[i].toNat = 127) := by
        apply Bool.eq_iff_iff.mpr; simp only [decide_eq_true_eq]; omega
      have f : decide (s.length - i < fuel + 1) = decide (s.length - (i + 1) < fuel) := by
        apply Bool.eq_iff_iff.mpr; simp only [decide_eq_true_eq]; omega
      simp only [g, decide_false, Bool.false_eq_true, ite_false, charAt s i hlt hs,
          fxGt_int fb (fix_lit 31 (by decide)),
        fxEq_int fb (fix_lit 92 (by decide)), fxEq_int fb (fix_lit 127 (by decide)), not_bool, aTruth_aBool, b1,
            b2, b3,
        fxAdd_int fi (fix_lit 1 (by decide)) fs, en, ih (i + 1) hlt, truth_and, f]
      rw [List.drop_eq_getElem_cons hlt, List.all_cons]
      refine congrArg aBool ?_
      unfold okByte
      cases decide (s[i].toNat > 31) <;> cases decide (s[i].toNat = 92) <;> cases decide (s[i].toNat = 127) <;>
        cases decide (s.length - (i + 1) < fuel) <;> simp

-- BEGIN DECISIONS
/-- What the extracted check decides, for any fuel. -/
private theorem safe_eval (s : List UInt8) (hs : s.length < 1152921504606846976) (fuel : Nat) :
    mvc_controller_mvc_safe_local_redirect_p fuel (.str s) =
      aBool (match (generalizing := false) s with
        | [] => false
        | [a] => decide (a.toNat = 47) && decide (0 < fuel)
        | a :: b :: r => decide (r.length + 2 <= 4096) && decide (a.toNat = 47) && !decide (b.toNat = 47) &&
            decide (r.length + 1 < fuel) && (b :: r).all okByte) := by
  have fn := fix_nat hs
  have la : aLen (.str s) = .int (s.length : Int) := by simp only [aLen, Int.ofNat_eq_natCast]
  have f1 := fix_lit 1 (by decide)
  unfold mvc_controller_mvc_safe_local_redirect_p
  dsimp only
  simp only [aGuardTy, aIsStr, ite_true, la, fxGe_int fn f1, fxLe_int fn (fix_lit 4096 (by decide)), fxEq_int fn f1,
    aTruth_aBool, truth_and]
  match s, hs with
  | [], _ => rfl
  | [a], hs =>
    have c0 := charAt [a] 0 (by simp) hs
    simp only [Int.natCast_zero, List.getElem_cons_zero] at c0
    have fa : alienInFix61 (a.toNat : Int) := fix_nat (by have := a.toNat_lt; omega)
    have l1 := loop_spec [a] hs fuel 1 (by simp)
    have e : decide ((a.toNat : Int) = 47) = decide (a.toNat = 47) := by
      apply Bool.eq_iff_iff.mpr; simp only [decide_eq_true_eq]; omega
    simp at l1
    simp only [c0, fxEq_int fa (fix_lit 47 (by decide)), aTruth_aBool, e, l1]
    cases decide (a.toNat = 47) <;> simp
  | a :: b :: r, hs =>
    have c0 := charAt (a :: b :: r) 0 (by simp) hs
    have c1 := charAt (a :: b :: r) 1 (by simp) hs
    simp only [Int.natCast_zero, Int.natCast_one, List.getElem_cons_zero, List.getElem_cons_succ] at c0 c1
    have fa : alienInFix61 (a.toNat : Int) := fix_nat (by have := a.toNat_lt; omega)
    have fb : alienInFix61 (b.toNat : Int) := fix_nat (by have := b.toNat_lt; omega)
    have l1 := loop_spec (a :: b :: r) hs fuel 1 (by simp)
    have ea : decide ((a.toNat : Int) = 47) = decide (a.toNat = 47) := by
      apply Bool.eq_iff_iff.mpr; simp only [decide_eq_true_eq]; omega
    have eb : decide ((b.toNat : Int) = 47) = decide (b.toNat = 47) := by
      apply Bool.eq_iff_iff.mpr; simp only [decide_eq_true_eq]; omega
    have n1 : decide ((((a :: b :: r).length : Nat) : Int) >= 1) = true := by simp; omega
    have n2 : decide ((((a :: b :: r).length : Nat) : Int) = 1) = false := by simp; omega
    have n3 : decide ((((a :: b :: r).length : Nat) : Int) <= 4096) = decide (r.length + 2 <= 4096) := by
      apply Bool.eq_iff_iff.mpr; simp only [decide_eq_true_eq, List.length_cons]; omega
    have n4 : (a :: b :: r).length - 1 = r.length + 1 := by simp
    simp only [Int.natCast_one, n4, List.drop_succ_cons, List.drop_zero] at l1
    have t1 : aTruth aTrue = true := rfl
    have t0 : aTruth AVal.nil = false := rfl
    simp only [c0, c1, fxEq_int fa (fix_lit 47 (by decide)), fxEq_int fb (fix_lit 47 (by decide)), n1, n2, n3,
      aTruth_aBool, ea, eb, l1, not_bool, or_let, truth_and, ite_true, Bool.false_eq_true, ite_false]
    cases decide (r.length + 2 <= 4096) <;> cases decide (a.toNat = 47) <;> cases decide (b.toNat = 47) <;>
      simp only [Bool.true_and, Bool.false_and, Bool.not_true, Bool.not_false, Bool.and_true, Bool.and_false, aBool,
        ite_true, ite_false, Bool.false_eq_true]

/-- Trimming and tab removal change nothing in front of a byte above 32. -/
private theorem dropWhile_head {b : UInt8} {r : List UInt8} (h : 32 < b.toNat) :
    (b :: r).dropWhile trimmed = b :: r := by
  have : trimmed b = false := by simp only [trimmed, decide_eq_false_iff_not]; omega
  rw [List.dropWhile_cons, this]; rfl

/-- Trimming the end keeps a prefix. -/
private theorem trim_end_prefix (s : List UInt8) :
    Exists fun t => ((s.reverse.dropWhile trimmed).reverse) ++ t = s := by
  have h := List.takeWhile_append_dropWhile (p := trimmed) (l := s.reverse)
  refine .intro (s.reverse.takeWhile trimmed).reverse ?_
  rw [<- List.reverse_append, h, List.reverse_reverse]

private theorem safe_bytes_stay (a : UInt8) (rest : List UInt8) (ha : a.toNat = 47)
    (hr : forall b, Membership.mem rest b -> 31 < b.toNat /\ Not (b.toNat = 92)) (h1 : forall b r,
        rest = b :: r -> Not (b.toNat = 47)) :
    staysOnSite (a :: rest) := by
  have hd := dropWhile_head (b := a) (r := rest) (by omega)
  have hb : browserInput (a :: rest) = [] \/
      Exists fun q => browserInput (a :: rest) = a :: q /\ forall x r,
          q = x :: r -> Exists fun r2 => rest = x :: r2 := by
    refine (trim_end_prefix (a :: rest)).elim (fun t ht => ?_)
    unfold browserInput
    rw [hd]
    generalize ((a :: rest).reverse.dropWhile trimmed).reverse = p at ht
    cases p with
    | nil => exact .inl rfl
    | cons p0 ps =>
      have e := List.cons.inj ht
      have e0 := e.1
      subst e0
      refine .inr (.intro ps (.intro ?_ ?_))
      . have ap : ps.filter (fun b => !(decide (b.toNat = 9) || decide (b.toNat = 10) || decide (b.toNat = 13))) =
            ps := by
          rw [List.filter_eq_self]
          intro b hb
          have := hr b (by rw [<- e.2]; exact List.mem_append_left _ hb)
          simp; omega
        rw [List.filter_cons, ap]
        simp [ha]
      . intro x r hx
        exact .intro (r ++ t) (by rw [<- e.2, hx]; rfl)
  rcases hb with h | h
  . unfold staysOnSite; rw [h]; exact .intro rfl trivial
  . refine h.elim (fun q hq => ?_)
    unfold staysOnSite
    rw [hq.1]
    constructor
    . simp [hasScheme, letter, ha]
    . cases q with
      | nil => trivial
      | cons x r =>
        refine (hq.2 x r rfl).elim (fun r2 h2 => ?_)
        have n1 := h1 x r2 h2
        have n2 := (hr x (by rw [h2]; exact List.mem_cons_self)).2
        simp [slashLike, n1, n2]

private theorem slash_stays : staysOnSite [47] := safe_bytes_stay 47 [] (by decide) (by simp) (by simp)

/-- The extracted fallback, for either verdict of the check. -/
private theorem target_eval (v : Bool) (s : List UInt8) :
    (if v = true then AVal.str s else AVal.str [47]) = .str (if v = true then s else [47]) := by cases v <;> rfl

private theorem shr_nat {n : Nat} (k : Nat) (hn : n < 1152921504606846976) (hk : k < 64) :
    aFxShr (.int (n : Int)) (.int (k : Int)) = .int ((n / 2 ^ k : Nat) : Int) := by
  have h := alien_fxShr_nonneg (x := (n : Int)) (k := k) (by omega) (by unfold aFxHalf; omega) hk
  simp only [aFxShr, alien_isFix_of_bounds (fix_nat hn), alien_isFix_of_bounds (fix_nat (n := k) (by omega)),
    Bool.and_self, ite_true]
  simp only [Int.ofNat_eq_natCast] at h
  rw [h, Int.natCast_ediv, Int.natCast_pow]; rfl

private theorem and_255 {n : Nat} (hn : n < 1152921504606846976) :
    aFxAnd (.int (n : Int)) (.int 255) = .int ((n % 256 : Nat) : Int) := by
  simp only [aFxAnd, alien_isFix_of_bounds (fix_nat hn), alien_isFix_of_bounds (fix_lit 255 (by decide)),
    Bool.and_self, ite_true]
  rw [alien_fxAnd_255 (by omega) (by unfold aFxHalf; omega)]
  congr 1

private theorem emod_nat {n : Nat} (hn : n < 1152921504606846976) : (Int.emod (n : Int) aFxModVal).toNat = n := by
  have := alien_emod_aFxModVal_ofNat hn
  simpa only [Int.ofNat_eq_natCast] using this

private theorem shl_nat {n : Nat} (k : Nat) (hn : n < 1152921504606846976) (hk : k < 64)
    (hs : n * 2 ^ k < 1152921504606846976) :
    aFxShl (.int (n : Int)) (.int (k : Int)) = .int ((n * 2 ^ k : Nat) : Int) := by
  have w := alien_fxWrap_of_bounds (fix_nat (n := k) (by omega))
  have m : (Int.emod (k : Int) 64).toNat = k := by
    have : Int.emod (k : Int) 64 = (k : Int) := Int.emod_eq_of_lt (by omega) (by omega)
    rw [this]; exact Int.toNat_natCast k
  simp only [aFxShl, alien_isFix_of_bounds (fix_nat hn), alien_isFix_of_bounds (fix_nat (n := k) (by omega)),
    Bool.and_self, ite_true, aFxShlInt, w, m, emod_nat hn, Nat.shiftLeft_eq]
  exact congrArg AVal.int (alien_fxWrap_ofNat hs)

private theorem or_nat {a b : Nat} (ha : a < 4294967296) (hb : b < 4294967296) :
    aFxOr (.int (a : Int)) (.int (b : Int)) = .int ((a ||| b : Nat) : Int) := by
  have h : a ||| b < 4294967296 := Nat.or_lt_two_pow (n := 32) ha hb
  simp only [aFxOr, alien_isFix_of_bounds (fix_nat (n := a) (by omega)),
    alien_isFix_of_bounds (fix_nat (n := b) (by omega)), Bool.and_self, ite_true, aFxOrInt,
    emod_nat (n := a) (by omega), emod_nat (n := b) (by omega)]
  exact congrArg AVal.int (alien_fxWrap_ofNat (by omega))

/-- Low byte or shifted higher part: the bits do not overlap, so the word is a sum. -/
private theorem or_low {a b : Nat} (ha : a < 256) : a ||| (b * 2 ^ 8) = a + b * 256 := by
  have h := Nat.shiftLeft_add_eq_or_of_lt (i := 8) (a := b) (b := a) (by omega)
  rw [Nat.shiftLeft_eq] at h
  rw [Nat.or_comm, <- h]; omega

/-- The four masked and shifted bytes of one extracted little-endian word. -/
private theorem word_eval {a b c d : Nat} (ha : a < 256) (hb : b < 256) (hc : c < 256) (hd : d < 256) :
    aFxOr (.int (a : Int)) (aFxOr (aFxShl (.int (b : Int)) (.int 8)) (aFxOr (aFxShl (.int (c : Int)) (.int 16))
      (aFxShl (.int (d : Int)) (.int 24)))) = .int ((a + b * 256 + c * 65536 + d * 16777216 : Nat) : Int) := by
  have s1 := shl_nat (n := b) 8 (by omega) (by omega) (by omega)
  have s2 := shl_nat (n := c) 16 (by omega) (by omega) (by omega)
  have s3 := shl_nat (n := d) 24 (by omega) (by omega) (by omega)
  simp only [Int.cast_ofNat_Int] at s1 s2 s3
  rw [s1, s2, s3, or_nat (by omega) (by omega)]
  have e1 : c * 2 ^ 16 ||| d * 2 ^ 24 = (c + d * 256) * 2 ^ 16 := by
    have h := or_low (b := d) hc
    have g : (c ||| d * 2 ^ 8) <<< 16 = c <<< 16 ||| (d * 2 ^ 8) <<< 16 := Nat.shiftLeft_or_distrib
    rw [h] at g
    simp only [Nat.shiftLeft_eq] at g
    have t : d * 2 ^ 24 = d * 2 ^ 8 * 2 ^ 16 := by rw [Nat.mul_assoc]
    rw [t]; exact g.symm
  rw [e1, or_nat (by omega) (by omega)]
  have e2 : b * 2 ^ 8 ||| (c + d * 256) * 2 ^ 16 = (b + (c + d * 256) * 256) * 2 ^ 8 := by
    have h := or_low (b := c + d * 256) hb
    have g : (b ||| (c + d * 256) * 2 ^ 8) <<< 8 = b <<< 8 ||| ((c + d * 256) * 2 ^ 8) <<< 8 :=
        Nat.shiftLeft_or_distrib
    rw [h] at g
    simp only [Nat.shiftLeft_eq] at g
    have t : (c + d * 256) * 2 ^ 16 = (c + d * 256) * 2 ^ 8 * 2 ^ 8 := by rw [Nat.mul_assoc]
    rw [t]; exact g.symm
  rw [e2, or_nat (by omega) (by omega), or_low ha]
  exact congrArg AVal.int (by omega)

private theorem low_four {a b c d : Nat} (ha : a < 256) (hb : b < 256) (hc : c < 256) (hd : d < 256) :
    aLowBytes 4 ((a + b * 256 + c * 65536 + d * 16777216 : Nat) : Int) =
      [UInt8.ofNat a, UInt8.ofNat b, UInt8.ofNat c, UInt8.ofNat d] := by
  have e : (((a + b * 256 + c * 65536 + d * 16777216 : Nat) : Int) % ((2 : Int) ^ (8 * 4))).toNat =
      a + b * 256 + c * 65536 + d * 16777216 := by
    have : (2 : Int) ^ (8 * 4) = 4294967296 := by decide
    rw [this]; omega
  have m0 : (a + b * 256 + c * 65536 + d * 16777216) % 256 = a := by omega
  have m1 : (a + b * 256 + c * 65536 + d * 16777216) / 256 % 256 = b := by omega
  have m2 : (a + b * 256 + c * 65536 + d * 16777216) / 256 / 256 % 256 = c := by omega
  have m3 : (a + b * 256 + c * 65536 + d * 16777216) / 256 / 256 / 256 % 256 = d := by omega
  simp only [aLowBytes, e, aLeBytes, m0, m1, m2, m3]

private theorem push_word {a b c d : Nat} (ha : a < 256) (hb : b < 256) (hc : c < 256) (hd : d < 256)
    (xs : List UInt8) (hx : xs.length <= 8) :
    aStrbufPushU32 (.strbuf xs) (.int ((a + b * 256 + c * 65536 + d * 16777216 : Nat) : Int)) =
      .strbuf (xs ++ [UInt8.ofNat a, UInt8.ofNat b, UInt8.ofNat c, UInt8.ofNat d]) := by
  have h : xs.length + 4 <= aStrbufMax := by unfold aStrbufMax; omega
  simp only [aStrbufPushU32, aStrbufPushWord, low_four ha hb hc hd, aStrbufAppend, List.length_cons, List.length_nil,
    Nat.zero_add, Nat.reduceAdd, h, ite_true]

private theorem new_buf : aStrbufNew (.int 12) = .strbuf [] := by decide
private theorem byte_mod (n : Nat) : UInt8.ofNat (n % 256) = UInt8.ofNat n := by
  apply UInt8.toNat_inj.mp
  rw [UInt8.toNat_ofNat', UInt8.toNat_ofNat']; omega

private theorem ok_guard (x : AVal) :
    aGuardTy (aIsDataTag "__data_13:result/result:result/ok" (.vec [.err "__data_13:result/result:result/ok", x]) ||
      aIsDataTag "__data_13:result/result:result/err" (.vec [.err "__data_13:result/result:result/ok", x]))
      (.vec [.err "__data_13:result/result:result/ok", x]) (.vec [.err "__data_13:result/result:result/ok", x]) =
      .vec [.err "__data_13:result/result:result/ok", x] := by
  have t : aIsDataTagStr "__data_13:result/result:result/ok" = true := by decide
  simp only [aIsDataTag, t, ite_true, decide_true, Bool.true_or, aGuardTy]
private theorem err_guard (x : AVal) :
    aGuardTy (aIsDataTag "__data_13:result/result:result/ok" (.vec [.err "__data_13:result/result:result/err", x]) ||
      aIsDataTag "__data_13:result/result:result/err" (.vec [.err "__data_13:result/result:result/err", x]))
      (.vec [.err "__data_13:result/result:result/err", x]) (.vec [.err "__data_13:result/result:result/err", x]) =
      .vec [.err "__data_13:result/result:result/err", x] := by
  have t : aIsDataTagStr "__data_13:result/result:result/err" = true := by decide
  simp only [aIsDataTag, t, ite_true, decide_true, Bool.or_true, aGuardTy]

-- BEGIN CLAIMS
/-! ## Local redirects -/

/-- Every accepted redirect target keeps the browser on the current site: no `//host`, no backslash form of it, no
    scheme, and none of these hidden behind spaces, tabs or newlines that a browser drops. -/
theorem redirect_accepted_stays_on_site (s : List UInt8) (hs : s.length < 1152921504606846976) (fuel : Nat)
    (ok : aTruth (mvc_controller_mvc_safe_local_redirect_p fuel (.str s)) = true) : staysOnSite s := by
  rw [safe_eval s hs fuel, aTruth_aBool] at ok
  match s, ok with
  | [a], ok =>
    simp at ok
    exact safe_bytes_stay a [] ok.1 (by simp) (by simp)
  | a :: b :: r, ok =>
    simp only [Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not,
        List.all_eq_true] at ok
    refine safe_bytes_stay a (b :: r) ok.1.1.1.2 (fun c hc => ?_) (fun c q e => ?_)
    . have := ok.2 c hc
      simp only [okByte, Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not] at this
      omega
    . have := (List.cons.inj e).1; subst this; exact ok.1.1.2

/-- An accepted target has 1 to 4096 bytes, starts with a slash, and holds no C0 control, DEL or backslash, so it
    cannot end the Location header early. -/
theorem redirect_accepted_bytes (s : List UInt8) (hs : s.length < 1152921504606846976) (fuel : Nat)
    (ok : aTruth (mvc_controller_mvc_safe_local_redirect_p fuel (.str s)) = true) :
    1 <= s.length /\ s.length <= 4096 /\ s.head? = some 47 /\
      forall b, Membership.mem s b -> 32 <= b.toNat /\ Not (b.toNat = 127) /\ Not (b.toNat = 92) := by
  rw [safe_eval s hs fuel, aTruth_aBool] at ok
  match s, ok with
  | [a], ok =>
    simp at ok
    have : a = 47 := UInt8.toNat_inj.mp (by simpa using ok.1)
    subst this; simp
  | a :: b :: r, ok =>
    simp only [Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not,
        List.all_eq_true] at ok
    have : a = 47 := UInt8.toNat_inj.mp (by simpa using ok.1.1.1.2)
    subst this
    refine .intro (by simp) (.intro (by simp; omega) (.intro rfl (fun c hc => ?_)))
    rcases List.mem_cons.mp hc with e | e
    . subst e; decide
    . have := ok.2 c e
      simp only [okByte, Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not] at this
      omega

/-- With fuel for the whole target, exactly these are accepted: nothing safe is turned into "/". -/
theorem redirect_accept_exact (s : List UInt8) (hs : s.length < 1152921504606846976) (fuel : Nat)
    (hf : s.length < fuel) :
    aTruth (mvc_controller_mvc_safe_local_redirect_p fuel (.str s)) = true <->
      (s.length <= 4096 /\ s.head? = some 47 /\ Not (s[1]? = some 47) /\
        forall b, Membership.mem s b -> 32 <= b.toNat /\ Not (b.toNat = 127) /\ Not (b.toNat = 92)) := by
  have h47 : forall a : UInt8, a = 47 <-> a.toNat = 47 := fun a => by
    rw [<- UInt8.toNat_inj]; simp
  rw [safe_eval s hs fuel, aTruth_aBool]
  match s, hf with
  | [], _ => simp
  | [a], hf =>
    simp only [List.length_cons, List.length_nil] at hf
    simp [h47]
    omega
  | a :: b :: r, hf =>
    simp only [List.length_cons] at hf
    simp only [Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not, List.all_eq_true,
      List.length_cons, List.head?_cons, Option.some.injEq, List.getElem?_cons_succ, List.getElem?_cons_zero, h47,
      okByte]
    constructor
    . intro h
      refine .intro (by omega) (.intro h.1.1.1.2 (.intro h.1.1.2 (fun c hc => ?_)))
      rcases List.mem_cons.mp hc with e | e
      . subst e; omega
      . have := h.2 c e; omega
    . intro h
      refine .intro (.intro (.intro (.intro h.1 h.2.1) h.2.2.1) (by omega)) (fun c hc => ?_)
      have := h.2.2.2 c (List.mem_cons_of_mem _ hc)
      omega

/-- The Location value the framework sends for any requested target stays on the current site: it is the target when
    the check accepts it and "/" otherwise. -/
theorem redirect_target_stays_on_site (s : List UInt8) (hs : s.length < 1152921504606846976) (fuel : Nat) :
    Exists fun t => mvc_controller_mvc_local_redirect_target fuel (.str s) = .str t /\ staysOnSite t /\
      (t = s \/ t = [47]) := by
  unfold mvc_controller_mvc_local_redirect_target
  simp only [guard_str, target_eval]
  refine .intro _ (.intro rfl ?_)
  cases h : aTruth (mvc_controller_mvc_safe_local_redirect_p fuel (.str s))
  . exact .intro slash_stays (.inr rfl)
  . exact .intro (redirect_accepted_stays_on_site s hs fuel h) (.inl rfl)

/-! ## Session cookie nonces -/

/-- An in-range nonce is exactly 12 bytes: the epoch in 4, the slot in 2 and the sequence number in 6, each with the
    most significant byte first. -/
theorem nonce_layout (epoch slot seq : Int) (h : nonceInRange epoch slot seq) :
    mvc_session_mvc_nonce_encode (.int epoch) (.int slot) (.int seq) =
      .vec [.err "__data_13:result/result:result/ok", .str [byteOf epoch 3, byteOf epoch 2, byteOf epoch 1,
          byteOf epoch 0,
        byteOf slot 1, byteOf slot 0, byteOf seq 5, byteOf seq 4, byteOf seq 3, byteOf seq 2, byteOf seq 1,
            byteOf seq 0]] := by
  unfold nonceInRange at h
  have ee : epoch = (epoch.toNat : Int) := by omega
  have es : slot = (slot.toNat : Int) := by omega
  have eq : seq = (seq.toNat : Int) := by omega
  have he : epoch.toNat < 2147483648 := by omega
  have hs : slot.toNat < 65536 := by omega
  have hq : seq.toNat < 1099511627776 := by omega
  unfold byteOf
  generalize epoch.toNat = e at ee he
  generalize slot.toNat = s at es hs
  generalize seq.toNat = q at eq hq
  subst ee; subst es; subst eq
  have fe : alienInFix61 (e : Int) := fix_nat (by omega)
  have fs : alienInFix61 (s : Int) := fix_nat (by omega)
  have fq : alienInFix61 (q : Int) := fix_nat (by omega)
  have g1 : decide ((e : Int) < 0) = false := by simp
  have g2 : decide ((e : Int) >= 2147483648) = false := by simp; omega
  have g3 : decide ((s : Int) < 0) = false := by simp
  have g4 : decide ((s : Int) >= 65536) = false := by simp; omega
  have g5 : decide ((q : Int) < 0) = false := by simp
  have g6 : decide ((q : Int) >= 1099511627776) = false := by simp; omega
  have sr : forall n k : Nat, n < 1152921504606846976 -> k < 64 ->
      aFxShr (.int (n : Int)) (.int (k : Int)) = .int ((n / 2 ^ k : Nat) : Int) := fun n k a b => shr_nat k a b
  have e24 := sr e 24 (by omega) (by omega)
  have e16 := sr e 16 (by omega) (by omega)
  have e8 := sr e 8 (by omega) (by omega)
  have s8 := sr s 8 (by omega) (by omega)
  have q40 := sr q 40 (by omega) (by omega)
  have q32 := sr q 32 (by omega) (by omega)
  have q24 := sr q 24 (by omega) (by omega)
  have q16 := sr q 16 (by omega) (by omega)
  have q8 := sr q 8 (by omega) (by omega)
  simp only [Int.cast_ofNat_Int] at e24 e16 e8 s8 q40 q32 q24 q16 q8
  have a (n : Nat) (hn : n < 1152921504606846976) := and_255 hn
  have w {a b c d : Nat} (ha : a < 256) (hb : b < 256) (hc : c < 256) (hd : d < 256) := word_eval ha hb hc hd
  unfold mvc_session_mvc_nonce_encode
  dsimp only
  simp only [aGuard, alien_in61_of_bounds fe, alien_in61_of_bounds fs, alien_in61_of_bounds fq, ite_true,
    fxLt_int fe fix_zero, fxLt_int fs fix_zero, fxLt_int fq fix_zero, fxGe_int fe (fix_lit 2147483648 (by decide)),
    fxGe_int fs (fix_lit 65536 (by decide)), fxGe_int fq (fix_lit 1099511627776 (by decide)), aTruth_aBool,
    g1, g2, g3, g4, g5, g6, Bool.false_eq_true, ite_false, e24, e16, e8, s8, q40, q32, q24, q16, q8]
  rw [a (e / 2 ^ 24) (by omega), a (e / 2 ^ 16) (by omega), a (e / 2 ^ 8) (by omega), a e (by omega),
    a (s / 2 ^ 8) (by omega), a s (by omega), a (q / 2 ^ 40) (by omega), a (q / 2 ^ 32) (by omega),
    a (q / 2 ^ 24) (by omega), a (q / 2 ^ 16) (by omega), a (q / 2 ^ 8) (by omega), a q (by omega)]
  rw [w (Nat.mod_lt _ (by omega)) (Nat.mod_lt _ (by omega)) (Nat.mod_lt _ (by omega)) (Nat.mod_lt _ (by omega)),
    w (Nat.mod_lt _ (by omega)) (Nat.mod_lt _ (by omega)) (Nat.mod_lt _ (by omega)) (Nat.mod_lt _ (by omega)),
    w (Nat.mod_lt _ (by omega)) (Nat.mod_lt _ (by omega)) (Nat.mod_lt _ (by omega)) (Nat.mod_lt _ (by omega))]
  rw [ok_guard, new_buf]
  have l (n : Nat) : n % 256 < 256 := Nat.mod_lt _ (by omega)
  rw [push_word (l _) (l _) (l _) (l _) [] (by decide), push_word (l _) (l _) (l _) (l _) _ (by simp),
    push_word (l _) (l _) (l _) (l _) _ (by simp)]
  simp only [aStrbufToStr, byte_mod, List.nil_append, List.cons_append, Nat.reducePow, Nat.div_one]

/-- Out-of-range fields give an error, never a nonce, so a full or invalid allocator cannot repeat one. -/
theorem nonce_out_of_range_refused (epoch slot seq : Int) (h1 : alienInFix61 epoch) (h2 : alienInFix61 slot)
    (h3 : alienInFix61 seq) (h : Not (nonceInRange epoch slot seq)) :
    Exists fun m => mvc_session_mvc_nonce_encode (.int epoch) (.int slot) (.int seq) =
      .vec [.err "__data_13:result/result:result/err", .str m] := by
  unfold nonceInRange at h
  have c : (decide (epoch < 0) || (decide (epoch >= 2147483648) || (decide (slot < 0) || (decide (slot >= 65536) ||
      (decide (seq < 0) || decide (seq >= 1099511627776)))))) = true := by
    simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
  unfold mvc_session_mvc_nonce_encode
  dsimp only
  simp only [aGuard, alien_in61_of_bounds h1, alien_in61_of_bounds h2, alien_in61_of_bounds h3, ite_true,
    fxLt_int h1 fix_zero, fxLt_int h2 fix_zero, fxLt_int h3 fix_zero, fxGe_int h1 (fix_lit 2147483648 (by decide)),
    fxGe_int h2 (fix_lit 65536 (by decide)), fxGe_int h3 (fix_lit 1099511627776 (by decide)), aTruth_aBool, or_let, c]
  exact .intro _ (err_guard _)

/-- Two allocations that produce the same nonce are the same allocation. -/
theorem nonce_unique (e1 s1 q1 e2 s2 q2 : Int) (h1 : nonceInRange e1 s1 q1) (h2 : nonceInRange e2 s2 q2)
    (h : mvc_session_mvc_nonce_encode (.int e1) (.int s1) (.int q1) =
      mvc_session_mvc_nonce_encode (.int e2) (.int s2) (.int q2)) : e1 = e2 /\ s1 = s2 /\ q1 = q2 := by
  rw [nonce_layout _ _ _ h1, nonce_layout _ _ _ h2] at h
  have b : forall m n : Nat, UInt8.ofNat m = UInt8.ofNat n -> m % 256 = n % 256 := fun m n e => by
    have := congrArg UInt8.toNat e; rwa [UInt8.toNat_ofNat', UInt8.toNat_ofNat'] at this
  simp only [AVal.vec.injEq, List.cons.injEq, AVal.str.injEq, true_and, and_true, byteOf] at h
  unfold nonceInRange at h1 h2
  have p := h
  have r1 := b _ _ p.1
  have r2 := b _ _ p.2.1
  have r3 := b _ _ p.2.2.1
  have r4 := b _ _ p.2.2.2.1
  have r5 := b _ _ p.2.2.2.2.1
  have r6 := b _ _ p.2.2.2.2.2.1
  have r7 := b _ _ p.2.2.2.2.2.2.1
  have r8 := b _ _ p.2.2.2.2.2.2.2.1
  have r9 := b _ _ p.2.2.2.2.2.2.2.2.1
  have r10 := b _ _ p.2.2.2.2.2.2.2.2.2.1
  have r11 := b _ _ p.2.2.2.2.2.2.2.2.2.2.1
  have r12 := b _ _ p.2.2.2.2.2.2.2.2.2.2.2
  clear p h
  refine .intro ?_ (.intro ?_ ?_)
  . clear r5 r6 r7 r8 r9 r10 r11 r12; omega
  . clear r1 r2 r3 r4 r7 r8 r9 r10 r11 r12; omega
  . clear r1 r2 r3 r4 r5 r6; omega

/-! ## Changeset write gate -/

private theorem box (xs : List AVal) (h : xs.length = 6) :
    aIsBoxedStruct "__struct_mvc.core/changeset" 6 (.vec (.sym "__struct_mvc.core/changeset" :: xs)) = true := by
  simp only [aIsBoxedStruct, h, and_self, decide_true]

private theorem list_isList (xs : List AVal) : aIsList (aList xs) = true := by cases xs <;> rfl
private theorem list_null (xs : List AVal) : aNull (aList xs) = aBool xs.isEmpty := by cases xs <;> rfl

section fields
variable (tag kind : String) (ver : Int) (data : AVal) (errors : List AVal) (valid : Bool)
private theorem cs_box : aIsBoxedStruct "__struct_mvc.core/changeset" 6 (csVal tag kind ver data errors valid) =
    true :=
  box _ rfl
private theorem f_tag : mvc_core_changeset_model_tag (csVal tag kind ver data errors valid) = .sym tag := rfl
private theorem f_kind : mvc_core_changeset_op_kind (csVal tag kind ver data errors valid) = .sym kind := rfl
private theorem f_valid : mvc_core_changeset_valid (csVal tag kind ver data errors valid) = aBool valid := by
  cases valid <;> rfl
private theorem f_errors : mvc_core_changeset_errors (csVal tag kind ver data errors valid) = aList errors := by
  cases errors <;> rfl
private theorem f_ver (h : alienInFix61 ver) :
    mvc_core_changeset_expected_ver (csVal tag kind ver data errors valid) = .int ver := alien_ret61_of_bounds h
end fields

private theorem sym_equal (a b : String) : aEqual (.sym a) (.sym b) = aBool (decide (a = b)) := by
  simp [aEqual, aHasNaN, aHasDataTagIntCmp, aValEq]
private theorem sym_eq (a b : String) : aEq (.sym a) (.sym b) = aBool (decide (a = b)) := rfl

/-- The extracted gate answers nil exactly when the write is allowed, and a message otherwise. -/
private theorem write_eval (tag kind want op : String) (ver : Int) (data : AVal) (errors : List AVal) (valid : Bool) :
    (writeAllowed tag kind want op errors valid ->
      mvc_changeset_cs_write_refusal (csVal tag kind ver data errors valid) (.sym want) (.sym op) = .nil) /\
    (Not (writeAllowed tag kind want op errors valid) ->
      refused (mvc_changeset_cs_write_refusal (csVal tag kind ver data errors valid) (.sym want) (.sym op))) := by
  have so : forall m : List UInt8, aGuardTy (aIsOpt aIsStr (.str m)) (.str m) (.str m) = .str m := fun _ => rfl
  have no : aGuardTy (aIsOpt aIsStr .nil) .nil .nil = .nil := rfl
  have t1 : aTruth aTrue = true := rfl
  have t0 : aTruth AVal.nil = false := rfl
  unfold mvc_changeset_cs_write_refusal mvc_changeset_cs_valid_p
  dsimp only
  simp only [cs_box, f_tag, f_kind, f_valid, f_errors, list_null, sym_equal, sym_eq, aTruth_aBool, truth_and, or_let,
    not_bool]
  have g : forall x v : AVal, aGuardTy true x v = v := fun _ _ => rfl
  have gs : forall (q : String) (x v : AVal), aGuardTy (aIsSym (.sym q)) x v = v := fun _ _ _ => rfl
  simp only [g, gs]
  have ee : errors.isEmpty = decide (errors = []) := by cases errors <;> rfl
  rw [ee]
  unfold writeAllowed refused
  by_cases h1 : valid = true <;> by_cases h2 : errors = [] <;> by_cases h3 : tag = want
  case pos =>
    by_cases o1 : op = "create"
    . subst o1; by_cases k : kind = "create" <;> simp [h1, h2, h3, k, no]
    . by_cases o2 : op = "update"
      . subst o2; by_cases k : kind = "update" <;> simp [h1, h2, h3, k, no]
      . by_cases o3 : op = "upsert"
        . subst o3; by_cases k : kind = "create" <;> by_cases k2 : kind = "update" <;> simp [h1, h2, h3, k, k2, no]
        . simp [h1, h2, h3, o1, o2, o3]
  all_goals simp [h1, h2, h3]

private theorem append_list (xs ys : List AVal) : aAppend (aList xs) (aList ys) = aList (xs ++ ys) := by
  induction xs with
  | nil => cases ys <;> rfl
  | cons x xs ih => simp only [aList, aAppend, List.cons_append, ih]

/-- The write gate lets a changeset through only when it is valid, has no error, was built for this model, and was
    built for this kind of write. -/
theorem write_gate_sound (tag kind want op : String) (ver : Int) (data : AVal) (errors : List AVal) (valid : Bool)
    (h : mvc_changeset_cs_write_refusal (csVal tag kind ver data errors valid) (.sym want) (.sym op) = .nil) :
    writeAllowed tag kind want op errors valid := by
  refine Classical.byContradiction (fun n => ?_)
  refine ((write_eval tag kind want op ver data errors valid).2 n).elim (fun m e => ?_)
  rw [h] at e; cases e

/-- Every allowed write passes, and every other one gets a message, never a silent nil or an error value. -/
theorem write_gate_exact (tag kind want op : String) (ver : Int) (data : AVal) (errors : List AVal) (valid : Bool) :
    (writeAllowed tag kind want op errors valid /\
      mvc_changeset_cs_write_refusal (csVal tag kind ver data errors valid) (.sym want) (.sym op) = .nil) \/
    (Not (writeAllowed tag kind want op errors valid) /\
      refused (mvc_changeset_cs_write_refusal (csVal tag kind ver data errors valid) (.sym want) (.sym op))) := by
  by_cases h : writeAllowed tag kind want op errors valid
  . exact .inl (.intro h ((write_eval tag kind want op ver data errors valid).1 h))
  . exact .inr (.intro h ((write_eval tag kind want op ver data errors valid).2 h))

/-- A new changeset is laid out as expected, starts without errors and is valid. -/
theorem changeset_new_valid (tag kind : String) (ver : Int) (data : AVal) (hv : alienInFix61 ver) :
    mvc_changeset_cs_new (.sym tag) (.sym kind) (.int ver) data = csVal tag kind ver data [] true := by
  have g : forall x v : AVal, aGuardTy true x v = v := fun _ _ => rfl
  have gs : forall (q : String) (x v : AVal), aGuardTy (aIsSym (.sym q)) x v = v := fun _ _ _ => rfl
  have gl : forall x v : AVal, aGuardTy (aIsList .nil) x v = v := fun _ _ => rfl
  have b : aIsBoxedStruct "__struct_mvc.core/changeset" 6 (.vec [.sym "__struct_mvc.core/changeset", .sym tag,
      .sym kind,
      .int ver, data, .nil, aTrue]) = true := box _ rfl
  have n : aNull .nil = aTrue := rfl
  unfold mvc_changeset_cs_new mvc_core_changeset_new mvc_core_make_changeset
  simp only [gs, gl, n, aGuard, alien_in61_of_bounds hv, ite_true, b, g]
  rfl

/-- A changeset built from a list of errors holds just that list, and is valid only when the list is empty. The
    generated model builders and the admin console collect their errors first and build the changeset once. -/
theorem changeset_built_exact (tag kind : String) (ver : Int) (data : AVal) (errors : List AVal)
    (hv : alienInFix61 ver) :
    mvc_core_changeset_new (.sym tag) (.sym kind) (.int ver) data (aList errors) =
      csVal tag kind ver data errors errors.isEmpty := by
  have g : forall x v : AVal, aGuardTy true x v = v := fun _ _ => rfl
  have gs : forall (q : String) (x v : AVal), aGuardTy (aIsSym (.sym q)) x v = v := fun _ _ _ => rfl
  have b : aIsBoxedStruct "__struct_mvc.core/changeset" 6 (.vec [.sym "__struct_mvc.core/changeset", .sym tag,
      .sym kind, .int ver, data, aList errors, aBool errors.isEmpty]) = true := box _ rfl
  unfold mvc_core_changeset_new mvc_core_make_changeset
  simp only [gs, g, list_isList, list_null, aGuard, alien_in61_of_bounds hv, ite_true, b]
  rfl

/-- A changeset built with at least one error is refused by every model and kind of write. -/
theorem built_with_errors_blocks_write (tag kind want op : String) (ver : Int) (data : AVal) (errors : List AVal)
    (hv : alienInFix61 ver) (he : Not (errors = [])) :
    refused (mvc_changeset_cs_write_refusal (mvc_core_changeset_new (.sym tag) (.sym kind) (.int ver) data
      (aList errors)) (.sym want) (.sym op)) := by
  rw [changeset_built_exact tag kind ver data errors hv]
  exact (write_eval tag kind want op ver data errors _).2 (fun w => he w.2.1)

/-- Recording an error appends it after the earlier ones and marks the changeset invalid for good. -/
theorem recorded_error_exact (tag kind : String) (ver : Int) (data : AVal) (errors : List AVal) (valid : Bool)
    (field code msg : List UInt8) (hv : alienInFix61 ver) :
    Exists fun d => mvc_changeset_cs_add_error (csVal tag kind ver data errors valid) (.str field) (.str code) (.str
        msg) =
      csVal tag kind ver d (errors ++ [errVal field code msg]) false := by
  have g : forall x v : AVal, aGuardTy true x v = v := fun _ _ => rfl
  have gs : forall (q : String) (x v : AVal), aGuardTy (aIsSym (.sym q)) x v = v := fun _ _ _ => rfl
  have mk : mvc_core_make_fielderr (.str field) (.str code) (.str msg) = errVal field code msg := rfl
  have eb : aIsBoxedStruct "__struct_mvc.core/fielderr" 3 (errVal field code msg) = true := by
    simp only [errVal, aIsBoxedStruct, List.length_cons, List.length_nil, Nat.zero_add, Nat.reduceAdd, and_self,
      decide_true]
  have lst : (if aTruth (aBool errors.isEmpty) = true then aList [errVal field code msg]
      else if aTruth (aNull (aCdr (aList errors))) = true then
        aCons (aCar (aList errors)) (aList [errVal field code msg])
      else if aTruth (aNull (aCdr (aCdr (aList errors)))) = true then
        aCons (aCar (aList errors)) (aCons (aCadr (aList errors)) (aList [errVal field code msg]))
      else aAppend (aList errors) (aList [errVal field code msg])) = aList (errors ++ [errVal field code msg]) := by
    cases errors with
    | nil => rfl
    | cons x xs =>
      cases xs with
      | nil => rfl
      | cons y ys =>
        cases ys with
        | nil => rfl
        | cons z zs => rw [append_list]; rfl
  refine .intro (mvc_core_changeset_data (csVal tag kind ver data errors valid)) ?_
  generalize hd : mvc_core_changeset_data (csVal tag kind ver data errors valid) = d
  unfold mvc_changeset_cs_add_error mvc_core_changeset_with_error
  simp only [cs_box, guard_str, mk, eb, g, f_errors, list_null, lst, f_tag, f_kind, f_ver _ _ _ _ _ _ hv, hd,
    mvc_core_make_changeset, gs, aGuard, alien_in61_of_bounds hv, ite_true, list_isList]
  have b : aIsBoxedStruct "__struct_mvc.core/changeset" 6 (.vec [.sym "__struct_mvc.core/changeset", .sym tag,
      .sym kind,
      .int ver, d, aList (errors ++ [errVal field code msg]), .nil]) = true := box _ rfl
  simp only [b, g]
  rfl

/-- After an error is recorded, no model or kind of write accepts the changeset, whatever it held before. -/
theorem recorded_error_blocks_write (tag kind want op : String) (ver : Int) (data : AVal) (errors : List AVal)
    (valid : Bool) (field code msg : List UInt8) (hv : alienInFix61 ver) :
    refused (mvc_changeset_cs_write_refusal (mvc_changeset_cs_add_error (csVal tag kind ver data errors valid)
      (.str field) (.str code) (.str msg)) (.sym want) (.sym op)) := by
  refine (recorded_error_exact tag kind ver data errors valid field code msg hv).elim (fun d h => ?_)
  rw [h]
  exact (write_eval tag kind want op ver d _ false).2 (fun w => Bool.noConfusion w.1)

end MvcGuardProofs
