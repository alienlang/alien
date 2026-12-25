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

structure AcrCrdtLwwregister where
  val : (_root_.Array _root_.UInt8)
  ts : _root_.Int64
  replica : (_root_.Array _root_.UInt8)

def AcrCrdtLwwregister_valid (s : AcrCrdtLwwregister) : Prop := _root_.AlienTypedPrelude.alienInFix61I64 s.ts
def aOf_AcrCrdtLwwregister (s : AcrCrdtLwwregister) : _root_.AlienPrelude.AVal := _root_.AlienPrelude.AVal.vec (_root_.AlienPrelude.AVal.sym "__struct_acr_crdt/lwwregister" :: [_root_.AlienTypedPrelude.aOfStr s.val, _root_.AlienTypedPrelude.aOfI64 s.ts, _root_.AlienTypedPrelude.aOfStr s.replica])

def acr_crdt_fx_max (__xal_var_a : _root_.Int64) (__xal_var_b : _root_.Int64) : _root_.Int64 :=
  (if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_a) (__xal_var_b))) then (__xal_var_a) else (__xal_var_b))

theorem acr_crdt_fx_max_aval_bridge (__xal_var_a : _root_.Int64) (__xal_var_b : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_a) (_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_b) :
    _root_.AcrCrdtExtracted.acr_crdt_fx_max (_root_.AlienTypedPrelude.aOfI64 __xal_var_a) (_root_.AlienTypedPrelude.aOfI64 __xal_var_b) = _root_.AlienTypedPrelude.aOfI64 (acr_crdt_fx_max __xal_var_a __xal_var_b) := by
  all_goals simp only [_root_.AcrCrdtExtracted.acr_crdt_fx_max, acr_crdt_fx_max, _hfx0, _hfx1, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def acr_crdt_crdt_fx_cap : _root_.Int64 :=
  (_root_.Int64.ofInt ((1152921504606846975 : _root_.Int)))

theorem acr_crdt_crdt_fx_cap_aval_bridge :
    _root_.AcrCrdtExtracted.acr_crdt_crdt_fx_cap = _root_.AlienTypedPrelude.aOfI64 (acr_crdt_crdt_fx_cap) := by
  have _he0 : (_root_.Int64.ofInt 1152921504606846975).toInt = 1152921504606846975 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 1152921504606846975 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 1152921504606846975) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 1152921504606846975) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.AcrCrdtExtracted.acr_crdt_crdt_fx_cap, acr_crdt_crdt_fx_cap, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def acr_crdt_sat_add (__xal_var_a : _root_.Int64) (__xal_var_b : _root_.Int64) : _root_.Int64 :=
  (if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_b) ((_root_.AlienTypedPrelude.aFx61Sub (_root_.AcrCrdtExtracted.AlienNative.acr_crdt_crdt_fx_cap) (__xal_var_a))))) then (_root_.AcrCrdtExtracted.AlienNative.acr_crdt_crdt_fx_cap) else ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_a) (__xal_var_b))))

-- [unbridged: manual conditional AVal bridge required; reason: acr_crdt_sat_add outside total auto-bridge fragment]

-- [alien-lean --typed] omitted AcrCrdtExtracted.AlienNative.acr_crdt_str_lt_tail: unclassified or mutual recursive loop
-- [alien-lean --typed] omitted AcrCrdtExtracted.AlienNative.acr_crdt_str_lt_swar: unclassified or mutual recursive loop
-- [alien-lean --typed] omitted AcrCrdtExtracted.AlienNative.acr_crdt_str_lt_bytes: unsupported body expression or callee
-- [alien-lean --typed] omitted AcrCrdtExtracted.AlienNative.acr_crdt_lww_lt: unsupported body expression or callee
-- [alien-lean --typed] omitted AcrCrdtExtracted.AlienNative.acr_crdt_lww_merge: unsupported body expression or callee
end AlienNative

end AcrCrdtExtracted
