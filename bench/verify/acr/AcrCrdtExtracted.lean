-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace AcrCrdtExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

structure AcrCrdtGcounter where
  counts : AVal
  deriving Repr, DecidableEq

@[simp] def acr_crdt_make_gcounter (__xal_var_counts : AVal) : AVal := (aGuardTy (aIsMap __xal_var_counts) __xal_var_counts (AVal.vec [AVal.sym "__struct_acr_crdt/gcounter", __xal_var_counts]))
@[simp] def acr_crdt_gcounter_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_acr_crdt/gcounter", _] => aTrue
  | _ => AVal.nil
@[simp] def acr_crdt_gcounter_counts (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/gcounter" 1) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy (aIsMap __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_crdt_gcounter_with_counts (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/gcounter" 1) v) v (aGuardTy (aIsMap nv) nv (aVecSet v (AVal.int 1) nv))

structure AcrCrdtPncounter where
  pos : AcrCrdtGcounter
  neg : AcrCrdtGcounter
  deriving Repr, DecidableEq

@[simp] def acr_crdt_make_pncounter (__xal_var_pos : AVal) (__xal_var_neg : AVal) : AVal := (aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/gcounter" 1) __xal_var_pos) __xal_var_pos (aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/gcounter" 1) __xal_var_neg) __xal_var_neg (AVal.vec [AVal.sym "__struct_acr_crdt/pncounter", __xal_var_pos, __xal_var_neg])))
@[simp] def acr_crdt_pncounter_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_acr_crdt/pncounter", _, _] => aTrue
  | _ => AVal.nil
@[simp] def acr_crdt_pncounter_pos (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/pncounter" 2) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/gcounter" 1) __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_crdt_pncounter_with_pos (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/pncounter" 2) v) v (aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/gcounter" 1) nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def acr_crdt_pncounter_neg (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/pncounter" 2) v) v (let __xal_ret := (aVecRef v (AVal.int 2)); (aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/gcounter" 1) __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_crdt_pncounter_with_neg (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/pncounter" 2) v) v (aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/gcounter" 1) nv) nv (aVecSet v (AVal.int 2) nv))

structure AcrCrdtLwwregister where
  val : List UInt8
  ts : Int
  replica : List UInt8
  deriving Repr, DecidableEq

@[simp] def acr_crdt_make_lwwregister (__xal_var_val : AVal) (__xal_var_ts : AVal) (__xal_var_replica : AVal) : AVal := (aGuardTy (aIsStr __xal_var_val) __xal_var_val (aGuard (aIn61 __xal_var_ts) (aGuardTy (aIsStr __xal_var_replica) __xal_var_replica (AVal.vec [AVal.sym "__struct_acr_crdt/lwwregister", __xal_var_val, __xal_var_ts, __xal_var_replica]))))
@[simp] def acr_crdt_lwwregister_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_acr_crdt/lwwregister", _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def acr_crdt_lwwregister_val (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/lwwregister" 3) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_crdt_lwwregister_with_val (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/lwwregister" 3) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def acr_crdt_lwwregister_ts (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/lwwregister" 3) v) v (aRet61 (aVecRef v (AVal.int 2)))
@[simp] def acr_crdt_lwwregister_with_ts (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/lwwregister" 3) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def acr_crdt_lwwregister_replica (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/lwwregister" 3) v) v (let __xal_ret := (aVecRef v (AVal.int 3)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_crdt_lwwregister_with_replica (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/lwwregister" 3) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 3) nv))

structure AcrCrdtOrset where
  adds : AVal
  tombstones : AVal
  clocks : AVal
  deriving Repr, DecidableEq

@[simp] def acr_crdt_make_orset (__xal_var_adds : AVal) (__xal_var_tombstones : AVal) (__xal_var_clocks : AVal) : AVal := (aGuardTy (aIsMap __xal_var_adds) __xal_var_adds (aGuardTy (aIsMap __xal_var_tombstones) __xal_var_tombstones (aGuardTy (aIsMap __xal_var_clocks) __xal_var_clocks (AVal.vec [AVal.sym "__struct_acr_crdt/orset", __xal_var_adds, __xal_var_tombstones, __xal_var_clocks]))))
@[simp] def acr_crdt_orset_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_acr_crdt/orset", _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def acr_crdt_orset_adds (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/orset" 3) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy (aIsMap __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_crdt_orset_with_adds (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/orset" 3) v) v (aGuardTy (aIsMap nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def acr_crdt_orset_tombstones (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/orset" 3) v) v (let __xal_ret := (aVecRef v (AVal.int 2)); (aGuardTy (aIsMap __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_crdt_orset_with_tombstones (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/orset" 3) v) v (aGuardTy (aIsMap nv) nv (aVecSet v (AVal.int 2) nv))
@[simp] def acr_crdt_orset_clocks (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/orset" 3) v) v (let __xal_ret := (aVecRef v (AVal.int 3)); (aGuardTy (aIsMap __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_crdt_orset_with_clocks (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/orset" 3) v) v (aGuardTy (aIsMap nv) nv (aVecSet v (AVal.int 3) nv))

structure AcrCrdtMventry where
  vc : AVal
  val : List UInt8
  deriving Repr, DecidableEq

@[simp] def acr_crdt_make_mventry (__xal_var_vc : AVal) (__xal_var_val : AVal) : AVal := (aGuardTy (aIsMap __xal_var_vc) __xal_var_vc (aGuardTy (aIsStr __xal_var_val) __xal_var_val (AVal.vec [AVal.sym "__struct_acr_crdt/mventry", __xal_var_vc, __xal_var_val])))
@[simp] def acr_crdt_mventry_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_acr_crdt/mventry", _, _] => aTrue
  | _ => AVal.nil
@[simp] def acr_crdt_mventry_vc (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mventry" 2) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy (aIsMap __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_crdt_mventry_with_vc (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mventry" 2) v) v (aGuardTy (aIsMap nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def acr_crdt_mventry_val (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mventry" 2) v) v (let __xal_ret := (aVecRef v (AVal.int 2)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_crdt_mventry_with_val (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mventry" 2) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 2) nv))

structure AcrCrdtMvregister where
  entries : List AcrCrdtMventry
  deriving Repr, DecidableEq

@[simp] def acr_crdt_make_mvregister (__xal_var_entries : AVal) : AVal := (aGuardTy (aIsList __xal_var_entries) __xal_var_entries (AVal.vec [AVal.sym "__struct_acr_crdt/mvregister", __xal_var_entries]))
@[simp] def acr_crdt_mvregister_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_acr_crdt/mvregister", _] => aTrue
  | _ => AVal.nil
@[simp] def acr_crdt_mvregister_entries (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mvregister" 1) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy (aIsList __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_crdt_mvregister_with_entries (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mvregister" 1) v) v (aGuardTy (aIsList nv) nv (aVecSet v (AVal.int 1) nv))

inductive AcrCrdtCrdtval where
  | acr_crdt_crdtgcounter (gc : AcrCrdtGcounter) : AcrCrdtCrdtval
  | acr_crdt_crdtpncounter (pn : AcrCrdtPncounter) : AcrCrdtCrdtval
  | acr_crdt_crdtlww (reg : AcrCrdtLwwregister) : AcrCrdtCrdtval
  | acr_crdt_crdtorset (os : AcrCrdtOrset) : AcrCrdtCrdtval
  | acr_crdt_crdtmvreg (mv : AcrCrdtMvregister) : AcrCrdtCrdtval
  deriving Repr, DecidableEq

structure AcrCrdtMvprep where
  key : List UInt8
  entry : AcrCrdtMventry
  vc : AVal
  pairs : List AVal
  cnt : Int
  sum : Int
  pk : List UInt8
  pv : Int
  deriving Repr, DecidableEq

@[simp] def acr_crdt_make_mvprep (__xal_var_key : AVal) (__xal_var_entry : AVal) (__xal_var_vc : AVal) (__xal_var_pairs : AVal) (__xal_var_cnt : AVal) (__xal_var_sum : AVal) (__xal_var_pk : AVal) (__xal_var_pv : AVal) : AVal := (aGuardTy (aIsStr __xal_var_key) __xal_var_key (aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mventry" 2) __xal_var_entry) __xal_var_entry (aGuardTy (aIsMap __xal_var_vc) __xal_var_vc (aGuardTy (aIsList __xal_var_pairs) __xal_var_pairs (aGuard (aIn61 __xal_var_cnt) (aGuard (aIn61 __xal_var_sum) (aGuardTy (aIsStr __xal_var_pk) __xal_var_pk (aGuard (aIn61 __xal_var_pv) (AVal.vec [AVal.sym "__struct_acr_crdt/mvprep", __xal_var_key, __xal_var_entry, __xal_var_vc, __xal_var_pairs, __xal_var_cnt, __xal_var_sum, __xal_var_pk, __xal_var_pv])))))))))
@[simp] def acr_crdt_mvprep_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_acr_crdt/mvprep", _, _, _, _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def acr_crdt_mvprep_key (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mvprep" 8) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_crdt_mvprep_with_key (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mvprep" 8) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def acr_crdt_mvprep_entry (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mvprep" 8) v) v (let __xal_ret := (aVecRef v (AVal.int 2)); (aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mventry" 2) __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_crdt_mvprep_with_entry (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mvprep" 8) v) v (aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mventry" 2) nv) nv (aVecSet v (AVal.int 2) nv))
@[simp] def acr_crdt_mvprep_vc (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mvprep" 8) v) v (let __xal_ret := (aVecRef v (AVal.int 3)); (aGuardTy (aIsMap __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_crdt_mvprep_with_vc (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mvprep" 8) v) v (aGuardTy (aIsMap nv) nv (aVecSet v (AVal.int 3) nv))
@[simp] def acr_crdt_mvprep_pairs (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mvprep" 8) v) v (let __xal_ret := (aVecRef v (AVal.int 4)); (aGuardTy (aIsList __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_crdt_mvprep_with_pairs (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mvprep" 8) v) v (aGuardTy (aIsList nv) nv (aVecSet v (AVal.int 4) nv))
@[simp] def acr_crdt_mvprep_cnt (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mvprep" 8) v) v (aRet61 (aVecRef v (AVal.int 5)))
@[simp] def acr_crdt_mvprep_with_cnt (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mvprep" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 5) nv))
@[simp] def acr_crdt_mvprep_sum (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 6) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mvprep" 8) v) v (aRet61 (aVecRef v (AVal.int 6)))
@[simp] def acr_crdt_mvprep_with_sum (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mvprep" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 6) nv))
@[simp] def acr_crdt_mvprep_pk (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 7) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mvprep" 8) v) v (let __xal_ret := (aVecRef v (AVal.int 7)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def acr_crdt_mvprep_with_pk (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mvprep" 8) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 7) nv))
@[simp] def acr_crdt_mvprep_pv (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 8) | _ => aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mvprep" 8) v) v (aRet61 (aVecRef v (AVal.int 8)))
@[simp] def acr_crdt_mvprep_with_pv (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/mvprep" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 8) nv))

/-- Alien type: (a : Int) -> (b : Int) -> Int -/
def acr_crdt_fx_max (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aRet61 (if aTruth (aFxGt __xal_var_a __xal_var_b) then __xal_var_a else __xal_var_b))))

def acr_crdt_fx_max_int (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if (aFxWrap __xal_var_a) > (aFxWrap __xal_var_b) then __xal_var_a else __xal_var_b)

@[simp] def acr_crdt_fx_max_typed (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if _h : (aFxWrap __xal_var_a) > (aFxWrap __xal_var_b) then __xal_var_a else __xal_var_b)

/-- Alien type: Int -/
def acr_crdt_crdt_fx_cap : AVal :=
  (aRet61 (AVal.int 1152921504606846975))

def acr_crdt_crdt_fx_cap_int : Int :=
  1152921504606846975

@[simp] def acr_crdt_crdt_fx_cap_typed : Int :=
  1152921504606846975

/-- Alien type: (a : Int) -> (b : Int) -> Int -/
def acr_crdt_sat_add (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aRet61 (if aTruth (aFxGt __xal_var_b (aFxSub acr_crdt_crdt_fx_cap __xal_var_a)) then acr_crdt_crdt_fx_cap else (aFxAdd __xal_var_a __xal_var_b)))))

@[simp] def acr_crdt_sat_add_typed (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if _h : (aFxWrap __xal_var_b) > (aFxWrap (aFxSubInt acr_crdt_crdt_fx_cap_typed __xal_var_a)) then acr_crdt_crdt_fx_cap_typed else (aFxAddInt __xal_var_a __xal_var_b))

/-- Alien type: (dst : AVal) -> (k : List UInt8) -> (sv : Int) -> AVal -/
def acr_crdt_merge_i64_step (__xal_var_dst : AVal) (__xal_var_k : AVal) (__xal_var_sv : AVal) : AVal :=
  (aGuardTy (aIsMap __xal_var_dst) __xal_var_dst (aGuardTy (aIsStr __xal_var_k) __xal_var_k (aGuard (aIn61 __xal_var_sv) (let __xal_ret := (let __xal_var_dv := (aMapGetOr __xal_var_dst __xal_var_k (AVal.int 0)); (let __xal_var_mv := (acr_crdt_fx_max __xal_var_sv __xal_var_dv); (if aTruth (aFxEq __xal_var_mv __xal_var_dv) then __xal_var_dst else (aPut __xal_var_dst __xal_var_k __xal_var_mv)))); (aGuardTy (aIsMap __xal_ret) __xal_ret __xal_ret)))))

/-- Alien type: (dst : AVal) -> (k : List UInt8) -> (_v : Bool) -> AVal -/
def acr_crdt_union_bool_step (__xal_var_dst : AVal) (__xal_var_k : AVal) (__xal_var__95_v : AVal) : AVal :=
  (aGuardTy (aIsMap __xal_var_dst) __xal_var_dst (aGuardTy (aIsStr __xal_var_k) __xal_var_k (let __xal_ret := (if aTruth (aMapHas __xal_var_dst __xal_var_k) then __xal_var_dst else (aPut __xal_var_dst __xal_var_k aTrue)); (aGuardTy (aIsMap __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (gc : AcrCrdtGcounter) -> (replica : List UInt8) -> (delta : Int) -> AcrCrdtGcounter -/
def acr_crdt_gcounter_inc (__xal_var_gc : AVal) (__xal_var_replica : AVal) (__xal_var_delta : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/gcounter" 1) __xal_var_gc) __xal_var_gc (aGuardTy (aIsStr __xal_var_replica) __xal_var_replica (aGuard (aIn61 __xal_var_delta) (let __xal_ret := (if aTruth (aFxLe __xal_var_delta (AVal.int 0)) then __xal_var_gc else (let __xal_var_m := (acr_crdt_gcounter_counts __xal_var_gc); (let __xal_var_cur := (aMapGetOr __xal_var_m __xal_var_replica (AVal.int 0)); (acr_crdt_make_gcounter (aPut __xal_var_m __xal_var_replica (acr_crdt_sat_add __xal_var_cur __xal_var_delta)))))); (aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/gcounter" 1) __xal_ret) __xal_ret __xal_ret)))))

mutual
/-- Alien type: (a : List UInt8) -> (b : List UInt8) -> (i : Int) -> (lim : Int) -> (la : Int) -> (lb : Int) -> Bool -/
def acr_crdt_str_lt_tail (fuel : Nat) (__xal_var_a : AVal) (__xal_var_b : AVal) (__xal_var_i : AVal) (__xal_var_lim : AVal) (__xal_var_la : AVal) (__xal_var_lb : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsStr __xal_var_a) __xal_var_a (aGuardTy (aIsStr __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_i) (aGuard (aIn61 __xal_var_lim) (aGuard (aIn61 __xal_var_la) (aGuard (aIn61 __xal_var_lb) (if aTruth (aFxLe (aFxAdd __xal_var_i (AVal.int 4)) __xal_var_lim) then ((fun __xal_var_wa __xal_var_wb => (if aTruth (aFxEq __xal_var_wa __xal_var_wb) then (acr_crdt_str_lt_tail fuel __xal_var_a __xal_var_b (aFxAdd __xal_var_i (AVal.int 4)) __xal_var_lim __xal_var_la __xal_var_lb) else (aU64Lt (aU64Shr (aU64Bswap __xal_var_wa) (AVal.int 32)) (aU64Shr (aU64Bswap __xal_var_wb) (AVal.int 32))))) (aBytesU32At __xal_var_a __xal_var_i) (aBytesU32At __xal_var_b __xal_var_i)) else (if aTruth (aFxGe __xal_var_i __xal_var_lim) then (aFxLt __xal_var_la __xal_var_lb) else ((fun __xal_var_ba __xal_var_bb => (if aTruth (aFxLt __xal_var_ba __xal_var_bb) then aTrue else (if aTruth (aFxGt __xal_var_ba __xal_var_bb) then AVal.nil else (acr_crdt_str_lt_tail fuel __xal_var_a __xal_var_b (aFxAdd __xal_var_i (AVal.int 1)) __xal_var_lim __xal_var_la __xal_var_lb)))) (aCharCodeAt __xal_var_a __xal_var_i) (aCharCodeAt __xal_var_b __xal_var_i))))))))))

/-- Alien type: (a : List UInt8) -> (b : List UInt8) -> (i : Int) -> (lim : Int) -> (la : Int) -> (lb : Int) -> Bool -/
def acr_crdt_str_lt_swar (fuel : Nat) (__xal_var_a : AVal) (__xal_var_b : AVal) (__xal_var_i : AVal) (__xal_var_lim : AVal) (__xal_var_la : AVal) (__xal_var_lb : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsStr __xal_var_a) __xal_var_a (aGuardTy (aIsStr __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_i) (aGuard (aIn61 __xal_var_lim) (aGuard (aIn61 __xal_var_la) (aGuard (aIn61 __xal_var_lb) (if aTruth (aFxGt (aFxAdd __xal_var_i (AVal.int 8)) __xal_var_lim) then (acr_crdt_str_lt_tail fuel __xal_var_a __xal_var_b __xal_var_i __xal_var_lim __xal_var_la __xal_var_lb) else ((fun __xal_var_wa __xal_var_wb => (if aTruth (aU64Eq __xal_var_wa __xal_var_wb) then (acr_crdt_str_lt_swar fuel __xal_var_a __xal_var_b (aFxAdd __xal_var_i (AVal.int 8)) __xal_var_lim __xal_var_la __xal_var_lb) else (aU64Lt (aU64Bswap __xal_var_wa) (aU64Bswap __xal_var_wb)))) (aBytesU64At __xal_var_a __xal_var_i) (aBytesU64At __xal_var_b __xal_var_i)))))))))

end

/-- Alien type: (a : List UInt8) -> (b : List UInt8) -> Bool -/
def acr_crdt_str_lt_bytes (fuel : Nat) (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_a) __xal_var_a (aGuardTy (aIsStr __xal_var_b) __xal_var_b (let __xal_var_la := (aLen __xal_var_a); (let __xal_var_lb := (aLen __xal_var_b); (let __xal_var_lim := (if aTruth (aFxLt __xal_var_la __xal_var_lb) then __xal_var_la else __xal_var_lb); (if aTruth (aFxGe __xal_var_lim (AVal.int 8)) then (acr_crdt_str_lt_swar fuel __xal_var_a __xal_var_b (AVal.int 0) __xal_var_lim __xal_var_la __xal_var_lb) else (acr_crdt_str_lt_tail fuel __xal_var_a __xal_var_b (AVal.int 0) __xal_var_lim __xal_var_la __xal_var_lb)))))))

/-- Alien type: (a : AcrCrdtLwwregister) -> (b : AcrCrdtLwwregister) -> Bool -/
def acr_crdt_lww_lt (fuel : Nat) (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/lwwregister" 3) __xal_var_a) __xal_var_a (aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/lwwregister" 3) __xal_var_b) __xal_var_b ((fun __xal_var_ta __xal_var_tb => (if aTruth (aFxLt __xal_var_ta __xal_var_tb) then aTrue else (if aTruth (aFxGt __xal_var_ta __xal_var_tb) then AVal.nil else ((fun __xal_var_ra __xal_var_rb => (if aTruth (aEqual __xal_var_ra __xal_var_rb) then ((fun __xal_var_va __xal_var_vb => (if aTruth (aEqual __xal_var_va __xal_var_vb) then AVal.nil else (acr_crdt_str_lt_bytes fuel __xal_var_va __xal_var_vb))) (acr_crdt_lwwregister_val __xal_var_a) (acr_crdt_lwwregister_val __xal_var_b)) else (acr_crdt_str_lt_bytes fuel __xal_var_ra __xal_var_rb))) (acr_crdt_lwwregister_replica __xal_var_a) (acr_crdt_lwwregister_replica __xal_var_b))))) (acr_crdt_lwwregister_ts __xal_var_a) (acr_crdt_lwwregister_ts __xal_var_b))))

/-- Alien type: (a : AcrCrdtLwwregister) -> (b : AcrCrdtLwwregister) -> AcrCrdtLwwregister -/
def acr_crdt_lww_merge (fuel : Nat) (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/lwwregister" 3) __xal_var_a) __xal_var_a (aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/lwwregister" 3) __xal_var_b) __xal_var_b (let __xal_ret := (if aTruth (acr_crdt_lww_lt fuel __xal_var_a __xal_var_b) then __xal_var_b else __xal_var_a); (aGuardTy ((aIsBoxedStruct "__struct_acr_crdt/lwwregister" 3) __xal_ret) __xal_ret __xal_ret))))

namespace AlienNative

structure AcrCrdtGcounter where
  counts : _root_.AlienPrelude.AVal
  deriving _root_.Inhabited

def AcrCrdtGcounter_valid (s : AcrCrdtGcounter) : Prop := True
def aOf_AcrCrdtGcounter (s : AcrCrdtGcounter) : _root_.AlienPrelude.AVal := _root_.AlienPrelude.AVal.vec (_root_.AlienPrelude.AVal.sym "__struct_acr_crdt/gcounter" :: [_root_.id s.counts])
def unbox_AcrCrdtGcounter (v : _root_.AlienPrelude.AVal) : AcrCrdtGcounter := if _root_.AlienPrelude.aIsBoxedStruct "__struct_acr_crdt/gcounter" 1 v then match v with | _root_.AlienPrelude.AVal.vec (_ :: [__xal_f0]) => AcrCrdtGcounter.mk (_root_.id __xal_f0) | _ => _root_.Inhabited.default else _root_.Inhabited.default

structure AcrCrdtPncounter where
  pos : AcrCrdtGcounter
  neg : AcrCrdtGcounter
  deriving _root_.Inhabited

def AcrCrdtPncounter_valid (s : AcrCrdtPncounter) : Prop := AcrCrdtGcounter_valid s.pos /\ AcrCrdtGcounter_valid s.neg
def aOf_AcrCrdtPncounter (s : AcrCrdtPncounter) : _root_.AlienPrelude.AVal := _root_.AlienPrelude.AVal.vec (_root_.AlienPrelude.AVal.sym "__struct_acr_crdt/pncounter" :: [aOf_AcrCrdtGcounter s.pos, aOf_AcrCrdtGcounter s.neg])
def unbox_AcrCrdtPncounter (v : _root_.AlienPrelude.AVal) : AcrCrdtPncounter := if _root_.AlienPrelude.aIsBoxedStruct "__struct_acr_crdt/pncounter" 2 v then match v with | _root_.AlienPrelude.AVal.vec (_ :: [__xal_f0, __xal_f1]) => AcrCrdtPncounter.mk (unbox_AcrCrdtGcounter __xal_f0) (unbox_AcrCrdtGcounter __xal_f1) | _ => _root_.Inhabited.default else _root_.Inhabited.default

structure AcrCrdtLwwregister where
  val : (_root_.Array _root_.UInt8)
  ts : _root_.Int64
  replica : (_root_.Array _root_.UInt8)
  deriving _root_.Inhabited

def AcrCrdtLwwregister_valid (s : AcrCrdtLwwregister) : Prop := _root_.AlienTypedPrelude.alienInFix61I64 s.ts
def aOf_AcrCrdtLwwregister (s : AcrCrdtLwwregister) : _root_.AlienPrelude.AVal := _root_.AlienPrelude.AVal.vec (_root_.AlienPrelude.AVal.sym "__struct_acr_crdt/lwwregister" :: [_root_.AlienTypedPrelude.aOfStr s.val, _root_.AlienTypedPrelude.aOfI64 s.ts, _root_.AlienTypedPrelude.aOfStr s.replica])
def unbox_AcrCrdtLwwregister (v : _root_.AlienPrelude.AVal) : AcrCrdtLwwregister := if _root_.AlienPrelude.aIsBoxedStruct "__struct_acr_crdt/lwwregister" 3 v then match v with | _root_.AlienPrelude.AVal.vec (_ :: [__xal_f0, __xal_f1, __xal_f2]) => AcrCrdtLwwregister.mk (_root_.AlienTypedPrelude.aFromValStr __xal_f0) ((fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) __xal_f1) (_root_.AlienTypedPrelude.aFromValStr __xal_f2) | _ => _root_.Inhabited.default else _root_.Inhabited.default

structure AcrCrdtOrset where
  adds : _root_.AlienPrelude.AVal
  tombstones : _root_.AlienPrelude.AVal
  clocks : _root_.AlienPrelude.AVal
  deriving _root_.Inhabited

def AcrCrdtOrset_valid (s : AcrCrdtOrset) : Prop := True
def aOf_AcrCrdtOrset (s : AcrCrdtOrset) : _root_.AlienPrelude.AVal := _root_.AlienPrelude.AVal.vec (_root_.AlienPrelude.AVal.sym "__struct_acr_crdt/orset" :: [_root_.id s.adds, _root_.id s.tombstones, _root_.id s.clocks])
def unbox_AcrCrdtOrset (v : _root_.AlienPrelude.AVal) : AcrCrdtOrset := if _root_.AlienPrelude.aIsBoxedStruct "__struct_acr_crdt/orset" 3 v then match v with | _root_.AlienPrelude.AVal.vec (_ :: [__xal_f0, __xal_f1, __xal_f2]) => AcrCrdtOrset.mk (_root_.id __xal_f0) (_root_.id __xal_f1) (_root_.id __xal_f2) | _ => _root_.Inhabited.default else _root_.Inhabited.default

structure AcrCrdtMventry where
  vc : _root_.AlienPrelude.AVal
  val : (_root_.Array _root_.UInt8)
  deriving _root_.Inhabited

def AcrCrdtMventry_valid (s : AcrCrdtMventry) : Prop := True
def aOf_AcrCrdtMventry (s : AcrCrdtMventry) : _root_.AlienPrelude.AVal := _root_.AlienPrelude.AVal.vec (_root_.AlienPrelude.AVal.sym "__struct_acr_crdt/mventry" :: [_root_.id s.vc, _root_.AlienTypedPrelude.aOfStr s.val])
def unbox_AcrCrdtMventry (v : _root_.AlienPrelude.AVal) : AcrCrdtMventry := if _root_.AlienPrelude.aIsBoxedStruct "__struct_acr_crdt/mventry" 2 v then match v with | _root_.AlienPrelude.AVal.vec (_ :: [__xal_f0, __xal_f1]) => AcrCrdtMventry.mk (_root_.id __xal_f0) (_root_.AlienTypedPrelude.aFromValStr __xal_f1) | _ => _root_.Inhabited.default else _root_.Inhabited.default

structure AcrCrdtMvregister where
  entries : (_root_.List AcrCrdtMventry)
  deriving _root_.Inhabited

def AcrCrdtMvregister_valid (s : AcrCrdtMvregister) : Prop := True
def aOf_AcrCrdtMvregister (s : AcrCrdtMvregister) : _root_.AlienPrelude.AVal := _root_.AlienPrelude.AVal.vec (_root_.AlienPrelude.AVal.sym "__struct_acr_crdt/mvregister" :: [(_root_.AlienTypedPrelude.aOfList aOf_AcrCrdtMventry) s.entries])
def unbox_AcrCrdtMvregister (v : _root_.AlienPrelude.AVal) : AcrCrdtMvregister := if _root_.AlienPrelude.aIsBoxedStruct "__struct_acr_crdt/mvregister" 1 v then match v with | _root_.AlienPrelude.AVal.vec (_ :: [__xal_f0]) => AcrCrdtMvregister.mk ((_root_.AlienTypedPrelude.aFromValList unbox_AcrCrdtMventry) __xal_f0) | _ => _root_.Inhabited.default else _root_.Inhabited.default

structure AcrCrdtMvprep where
  key : (_root_.Array _root_.UInt8)
  entry : AcrCrdtMventry
  vc : _root_.AlienPrelude.AVal
  pairs : (_root_.List (_root_.Prod (_root_.Array _root_.UInt8) _root_.Int64))
  cnt : _root_.Int64
  sum : _root_.Int64
  pk : (_root_.Array _root_.UInt8)
  pv : _root_.Int64
  deriving _root_.Inhabited

def AcrCrdtMvprep_valid (s : AcrCrdtMvprep) : Prop := AcrCrdtMventry_valid s.entry /\ _root_.AlienTypedPrelude.alienInFix61I64 s.cnt /\ _root_.AlienTypedPrelude.alienInFix61I64 s.sum /\ _root_.AlienTypedPrelude.alienInFix61I64 s.pv
def aOf_AcrCrdtMvprep (s : AcrCrdtMvprep) : _root_.AlienPrelude.AVal := _root_.AlienPrelude.AVal.vec (_root_.AlienPrelude.AVal.sym "__struct_acr_crdt/mvprep" :: [_root_.AlienTypedPrelude.aOfStr s.key, aOf_AcrCrdtMventry s.entry, _root_.id s.vc, (_root_.AlienTypedPrelude.aOfList (_root_.AlienTypedPrelude.aOfPair _root_.AlienTypedPrelude.aOfStr _root_.AlienTypedPrelude.aOfI64)) s.pairs, _root_.AlienTypedPrelude.aOfI64 s.cnt, _root_.AlienTypedPrelude.aOfI64 s.sum, _root_.AlienTypedPrelude.aOfStr s.pk, _root_.AlienTypedPrelude.aOfI64 s.pv])
def unbox_AcrCrdtMvprep (v : _root_.AlienPrelude.AVal) : AcrCrdtMvprep := if _root_.AlienPrelude.aIsBoxedStruct "__struct_acr_crdt/mvprep" 8 v then match v with | _root_.AlienPrelude.AVal.vec (_ :: [__xal_f0, __xal_f1, __xal_f2, __xal_f3, __xal_f4, __xal_f5, __xal_f6, __xal_f7]) => AcrCrdtMvprep.mk (_root_.AlienTypedPrelude.aFromValStr __xal_f0) (unbox_AcrCrdtMventry __xal_f1) (_root_.id __xal_f2) ((_root_.AlienTypedPrelude.aFromValList (_root_.AlienTypedPrelude.aFromValPair _root_.AlienTypedPrelude.aFromValStr (fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)))) __xal_f3) ((fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) __xal_f4) ((fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) __xal_f5) (_root_.AlienTypedPrelude.aFromValStr __xal_f6) ((fun _v => _root_.Int64.ofInt (_root_.AlienTypedPrelude.aFromValInt _v)) __xal_f7) | _ => _root_.Inhabited.default else _root_.Inhabited.default

def acr_crdt_fx_max (__xal_var_a : _root_.Int64) (__xal_var_b : _root_.Int64) : _root_.Int64 :=
  (if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_a) (__xal_var_b))) then (__xal_var_a) else (__xal_var_b))

theorem acr_crdt_fx_max_aval_bridge (__xal_var_a : _root_.Int64) (__xal_var_b : _root_.Int64) (__xal_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_a) (__xal_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_b) :
    _root_.AcrCrdtExtracted.acr_crdt_fx_max (_root_.AlienTypedPrelude.aOfI64 __xal_var_a) (_root_.AlienTypedPrelude.aOfI64 __xal_var_b) = _root_.AlienTypedPrelude.aOfI64 (acr_crdt_fx_max __xal_var_a __xal_var_b) := by
  all_goals try simp only [acr_crdt_fx_max]
  all_goals repeat rw [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.AcrCrdtExtracted.acr_crdt_fx_max, acr_crdt_fx_max, __xal_hfx0, __xal_hfx1, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.alien_aBool_or_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_false, _root_.AlienTypedPrelude.aBool_true, _root_.AlienTypedPrelude.aOfBool_false, _root_.AlienTypedPrelude.aOfBool_true, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r]
  all_goals try simp only [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.AcrCrdtExtracted.acr_crdt_fx_max, acr_crdt_fx_max, __xal_hfx0, __xal_hfx1, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.alien_aBool_or_ite, _root_.AlienTypedPrelude.aBool_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self]
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)

def acr_crdt_crdt_fx_cap : _root_.Int64 :=
  (_root_.Int64.ofInt ((1152921504606846975 : _root_.Int)))

theorem acr_crdt_crdt_fx_cap_aval_bridge :
    _root_.AcrCrdtExtracted.acr_crdt_crdt_fx_cap = _root_.AlienTypedPrelude.aOfI64 (acr_crdt_crdt_fx_cap) := by
  have __xal_he0 : (_root_.Int64.ofInt 1152921504606846975).toInt = 1152921504606846975 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl0 : _root_.AlienPrelude.AVal.int 1152921504606846975 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 1152921504606846975) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he0]
  have __xal_hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 1152921504606846975) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals try simp only [_root_.AcrCrdtExtracted.acr_crdt_crdt_fx_cap, acr_crdt_crdt_fx_cap, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.alien_aBool_or_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_false, _root_.AlienTypedPrelude.aBool_true, _root_.AlienTypedPrelude.aOfBool_false, _root_.AlienTypedPrelude.aOfBool_true, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r]
  all_goals try simp only [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.AcrCrdtExtracted.acr_crdt_crdt_fx_cap, acr_crdt_crdt_fx_cap, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.alien_aBool_or_ite, _root_.AlienTypedPrelude.aBool_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self]
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)

def acr_crdt_sat_add (__xal_var_a : _root_.Int64) (__xal_var_b : _root_.Int64) : _root_.Int64 :=
  (if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_b) ((_root_.AlienTypedPrelude.aFx61Sub (_root_.AcrCrdtExtracted.AlienNative.acr_crdt_crdt_fx_cap) (__xal_var_a))))) then (_root_.AcrCrdtExtracted.AlienNative.acr_crdt_crdt_fx_cap) else ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_a) (__xal_var_b))))

-- [unbridged: manual conditional AVal bridge required; reason: acr_crdt_sat_add outside total auto-bridge fragment]

-- [alien-lean --typed] omitted AcrCrdtExtracted.AlienNative.acr_crdt_merge_i64_step: unsupported body expression or callee
-- [alien-lean --typed] omitted AcrCrdtExtracted.AlienNative.acr_crdt_union_bool_step: unsupported body expression or callee
-- [alien-lean --typed] omitted AcrCrdtExtracted.AlienNative.acr_crdt_gcounter_inc: unsupported body expression or callee
def acr_crdt_str_lt_tail (fuel : _root_.Nat) (__xal_var_a : (_root_.Array _root_.UInt8)) (__xal_var_b : (_root_.Array _root_.UInt8)) (__xal_var_i : _root_.Int64) (__xal_var_lim : _root_.Int64) (__xal_var_la : _root_.Int64) (__xal_var_lb : _root_.Int64) : _root_.Bool :=
  match fuel with
  | 0 => false
  | __xal_fuel + 1 =>
    (if ((_root_.AlienTypedPrelude.aFx61Le ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_i) ((_root_.Int64.ofInt ((4 : _root_.Int)))))) (__xal_var_lim))) then (((fun (__xal_var_wa : _root_.Int) (__xal_var_wb : _root_.Int) => (if ((_root_.AlienTypedPrelude.aFx61Eq ((_root_.Int64.ofInt (__xal_var_wa))) ((_root_.Int64.ofInt (__xal_var_wb))))) then ((acr_crdt_str_lt_tail __xal_fuel __xal_var_a __xal_var_b (_root_.AlienTypedPrelude.aFx61Add (__xal_var_i) ((_root_.Int64.ofInt ((4 : _root_.Int))))) __xal_var_lim __xal_var_la __xal_var_lb)) else ((_root_.Decidable.decide (((((_root_.AlienPrelude.aU64BswapU ((_root_.AlienPrelude.aU64OfInt (__xal_var_wa))))) >>> (((_root_.AlienPrelude.aU64OfInt ((32 : _root_.Int)))) &&& 63))).toNat < ((((_root_.AlienPrelude.aU64BswapU ((_root_.AlienPrelude.aU64OfInt (__xal_var_wb))))) >>> (((_root_.AlienPrelude.aU64OfInt ((32 : _root_.Int)))) &&& 63))).toNat))))) ((_root_.AlienTypedPrelude.aStrU32AtI (__xal_var_a) ((__xal_var_i).toInt))) ((_root_.AlienTypedPrelude.aStrU32AtI (__xal_var_b) ((__xal_var_i).toInt))))) else ((if ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_i) (__xal_var_lim))) then ((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_la) (__xal_var_lb))) else (((fun (__xal_var_ba : _root_.UInt8) (__xal_var_bb : _root_.UInt8) => (if ((_root_.AlienTypedPrelude.aFx61Lt ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_ba).toNat)))) ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_bb).toNat)))))) then (true) else ((if ((_root_.AlienTypedPrelude.aFx61Gt ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_ba).toNat)))) ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_bb).toNat)))))) then (false) else ((acr_crdt_str_lt_tail __xal_fuel __xal_var_a __xal_var_b (_root_.AlienTypedPrelude.aFx61Add (__xal_var_i) ((_root_.Int64.ofInt ((1 : _root_.Int))))) __xal_var_lim __xal_var_la __xal_var_lb)))))) ((_root_.AlienTypedPrelude.aStrByteAtI (__xal_var_a) ((__xal_var_i).toInt))) ((_root_.AlienTypedPrelude.aStrByteAtI (__xal_var_b) ((__xal_var_i).toInt))))))))

def acr_crdt_str_lt_swar (fuel : _root_.Nat) (__xal_var_a : (_root_.Array _root_.UInt8)) (__xal_var_b : (_root_.Array _root_.UInt8)) (__xal_var_i : _root_.Int64) (__xal_var_lim : _root_.Int64) (__xal_var_la : _root_.Int64) (__xal_var_lb : _root_.Int64) : _root_.Bool :=
  match fuel with
  | 0 => false
  | __xal_fuel + 1 =>
    (if ((_root_.AlienTypedPrelude.aFx61Gt ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_i) ((_root_.Int64.ofInt ((8 : _root_.Int)))))) (__xal_var_lim))) then ((acr_crdt_str_lt_tail __xal_fuel __xal_var_a __xal_var_b __xal_var_i __xal_var_lim __xal_var_la __xal_var_lb)) else (((fun (__xal_var_wa : _root_.UInt64) (__xal_var_wb : _root_.UInt64) => (if (((__xal_var_wa) == (__xal_var_wb))) then ((acr_crdt_str_lt_swar __xal_fuel __xal_var_a __xal_var_b (_root_.AlienTypedPrelude.aFx61Add (__xal_var_i) ((_root_.Int64.ofInt ((8 : _root_.Int))))) __xal_var_lim __xal_var_la __xal_var_lb)) else ((_root_.Decidable.decide (((_root_.AlienPrelude.aU64BswapU (__xal_var_wa))).toNat < ((_root_.AlienPrelude.aU64BswapU (__xal_var_wb))).toNat))))) ((_root_.AlienTypedPrelude.aStrU64AtI (__xal_var_a) ((__xal_var_i).toInt))) ((_root_.AlienTypedPrelude.aStrU64AtI (__xal_var_b) ((__xal_var_i).toInt))))))

-- [unbridged: manual conditional AVal/fuel bridge required; fueled native def acr_crdt_str_lt_tail]
-- [unbridged: manual conditional AVal/fuel bridge required; fueled native def acr_crdt_str_lt_swar]

def acr_crdt_str_lt_bytes (fuel : _root_.Nat) (__xal_var_a : (_root_.Array _root_.UInt8)) (__xal_var_b : (_root_.Array _root_.UInt8)) : _root_.Bool :=
  (let __xal_var_la := (_root_.Int.ofNat (__xal_var_a).size); let __xal_var_lb := (_root_.Int.ofNat (__xal_var_b).size); let __xal_var_lim := (if ((_root_.AlienTypedPrelude.aFx61Lt ((_root_.Int64.ofInt (__xal_var_la))) ((_root_.Int64.ofInt (__xal_var_lb))))) then (__xal_var_la) else (__xal_var_lb)); (if ((_root_.AlienTypedPrelude.aFx61Ge ((_root_.Int64.ofInt (__xal_var_lim))) ((_root_.Int64.ofInt ((8 : _root_.Int)))))) then ((acr_crdt_str_lt_swar fuel __xal_var_a __xal_var_b (_root_.Int64.ofInt ((0 : _root_.Int))) (_root_.Int64.ofInt (__xal_var_lim)) (_root_.Int64.ofInt (__xal_var_la)) (_root_.Int64.ofInt (__xal_var_lb)))) else ((acr_crdt_str_lt_tail fuel __xal_var_a __xal_var_b (_root_.Int64.ofInt ((0 : _root_.Int))) (_root_.Int64.ofInt (__xal_var_lim)) (_root_.Int64.ofInt (__xal_var_la)) (_root_.Int64.ofInt (__xal_var_lb))))))

-- [unbridged: manual conditional AVal bridge required; reason: acr_crdt_str_lt_bytes outside total auto-bridge fragment]

def acr_crdt_lww_lt (fuel : _root_.Nat) (__xal_var_a : AcrCrdtLwwregister) (__xal_var_b : AcrCrdtLwwregister) : _root_.Bool :=
  ((fun (__xal_var_ta : _root_.Int64) (__xal_var_tb : _root_.Int64) => (if ((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_ta) (__xal_var_tb))) then (true) else ((if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_ta) (__xal_var_tb))) then (false) else (((fun (__xal_var_ra : (_root_.Array _root_.UInt8)) (__xal_var_rb : (_root_.Array _root_.UInt8)) => (if ((_root_.AlienPrelude.aTruth (_root_.AlienPrelude.aEqual ((_root_.AlienTypedPrelude.aOfStr (__xal_var_ra))) ((_root_.AlienTypedPrelude.aOfStr (__xal_var_rb)))))) then (((fun (__xal_var_va : (_root_.Array _root_.UInt8)) (__xal_var_vb : (_root_.Array _root_.UInt8)) => (if ((_root_.AlienPrelude.aTruth (_root_.AlienPrelude.aEqual ((_root_.AlienTypedPrelude.aOfStr (__xal_var_va))) ((_root_.AlienTypedPrelude.aOfStr (__xal_var_vb)))))) then (false) else ((acr_crdt_str_lt_bytes fuel __xal_var_va __xal_var_vb)))) ((__xal_var_a).val) ((__xal_var_b).val))) else ((acr_crdt_str_lt_bytes fuel __xal_var_ra __xal_var_rb)))) ((__xal_var_a).replica) ((__xal_var_b).replica))))))) ((__xal_var_a).ts) ((__xal_var_b).ts))

-- [unbridged: manual conditional AVal bridge required; reason: acr_crdt_lww_lt outside total auto-bridge fragment]

def acr_crdt_lww_merge (fuel : _root_.Nat) (__xal_var_a : AcrCrdtLwwregister) (__xal_var_b : AcrCrdtLwwregister) : AcrCrdtLwwregister :=
  (if ((acr_crdt_lww_lt fuel __xal_var_a __xal_var_b)) then (__xal_var_b) else (__xal_var_a))

-- [unbridged: manual conditional AVal bridge required; reason: acr_crdt_lww_merge outside total auto-bridge fragment]

end AlienNative

end AcrCrdtExtracted
