-- @alien-proof: proof-of-extracted
-- @alien-extraction-check: bench/verify/bound/check-bound-extraction.aln
/- Conflict tests of serializable snapshot isolation, proved over the shipped code (lib/db/ssi.aln).

   `pred-matches-key-p` decides whether a write touches a predicate that another transaction read, `in-range-p` whether
   a key that was already written lies in a range that is being read, `overlap-p` whether two unaborted transactions ran
   at the same time and `prunable-p` which committed ones garbage collection may drop.

   Limits: these are the tests, not the conflict graph built from them. The claims on `prunable-p` are about safety
   only: one that never dropped a transaction would satisfy them. tests/db/commit_decisions_test.aln checks that it
   does. The theorems do not show that every read takes a lock or that dangerous structures abort.
   tests/db/ssi_test.aln checks 50 random histories by brute force. `db.ssi` is a public library API: no other module
   in this repository uses it, only tests do.
-/

-- BEGIN EXTRACTED BOUND
-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace DbSsiGuardProofs

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

inductive Predlock where
  | predkey (table_id : Int) (pk : Int) : Predlock
  | predrange (table_id : Int) (lo_pk : Int) (hi_pk : Int) : Predlock
  | predtable (table_id : Int) : Predlock
  deriving Repr, DecidableEq

/-- Alien type: (t0 : Int) -> (lo : Int) -> (hi : Int) -> (tid : Int) -> (pk : Int) -> Bool -/
def in_range_p (__xal_var_t0 : AVal) (__xal_var_lo : AVal) (__xal_var_hi : AVal) (__xal_var_tid : AVal) (__xal_var_pk : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_t0) (aGuard (aIn61 __xal_var_lo) (aGuard (aIn61 __xal_var_hi) (aGuard (aIn61 __xal_var_tid) (aGuard (aIn61 __xal_var_pk) (if aTruth (aFxEq __xal_var_t0 __xal_var_tid) then (if aTruth (aFxGe __xal_var_pk __xal_var_lo) then (aFxLe __xal_var_pk __xal_var_hi) else AVal.nil) else AVal.nil))))))

@[simp] def in_range_p_typed (__xal_var_t0 : Int) (__xal_var_lo : Int) (__xal_var_hi : Int) (__xal_var_tid : Int) (__xal_var_pk : Int) : Bool :=
  (((decide ((aFxWrap __xal_var_t0) = (aFxWrap __xal_var_tid))) && (decide ((aFxWrap __xal_var_pk) >= (aFxWrap __xal_var_lo)))) && (decide ((aFxWrap __xal_var_pk) <= (aFxWrap __xal_var_hi))))

/-- Alien type: (pl : Predlock) -> (tid : Int) -> (pk : Int) -> Bool -/
def pred_matches_key_p (__xal_var_pl : AVal) (__xal_var_tid : AVal) (__xal_var_pk : AVal) : AVal :=
  (aGuardTy ((fun __xal_v => aIsDataTag "__data_8:predlock:predkey" __xal_v || aIsDataTag "__data_8:predlock:predrange" __xal_v || aIsDataTag "__data_8:predlock:predtable" __xal_v) __xal_var_pl) __xal_var_pl (aGuard (aIn61 __xal_var_tid) (aGuard (aIn61 __xal_var_pk) (let __xal_m := __xal_var_pl; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 3)))) (aPatDataTag __xal_m "__data_8:predlock:predkey")) (aUnmodelled "match:148-207-873-2769672021-3547290423-1935890855-106280141" __xal_m)) then (let __xal_var_t0 := (aVecRef __xal_m (AVal.int 1)); (let __xal_var_k0 := (aVecRef __xal_m (AVal.int 2)); (if aTruth (aFxEq __xal_var_t0 __xal_var_tid) then (aFxEq __xal_var_k0 __xal_var_pk) else AVal.nil))) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 4)))) (aPatDataTag __xal_m "__data_8:predlock:predrange")) (aUnmodelled "match:150-240-364-179764610-3501071528-3880479598-815727426" __xal_m)) then (let __xal_var_t0 := (aVecRef __xal_m (AVal.int 1)); (let __xal_var_lo := (aVecRef __xal_m (AVal.int 2)); (let __xal_var_hi := (aVecRef __xal_m (AVal.int 3)); (in_range_p __xal_var_t0 __xal_var_lo __xal_var_hi __xal_var_tid __xal_var_pk)))) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 2)))) (aPatDataTag __xal_m "__data_8:predlock:predtable")) (aUnmodelled "match:150-88-8-1605211725-1252085559-2270441951-3194772469" __xal_m)) then (let __xal_var_t0 := (aVecRef __xal_m (AVal.int 1)); (aFxEq __xal_var_t0 __xal_var_tid)) else AVal.nil)))))))

/-- Alien type: (active1 : Bool) -> (commit1 : Int) -> (snap1 : Int) -> (active2 : Bool) -> (commit2 : Int) -> (snap2 : Int) -> Bool -/
def overlap_p (__xal_var_active1 : AVal) (__xal_var_commit1 : AVal) (__xal_var_snap1 : AVal) (__xal_var_active2 : AVal) (__xal_var_commit2 : AVal) (__xal_var_snap2 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_commit1) (aGuard (aIn61 __xal_var_snap1) (aGuard (aIn61 __xal_var_commit2) (aGuard (aIn61 __xal_var_snap2) (if aTruth (let __xal_or := __xal_var_active2; if aTruth __xal_or then __xal_or else (aFxGt __xal_var_commit2 __xal_var_snap1)) then (let __xal_or := __xal_var_active1; if aTruth __xal_or then __xal_or else (aFxGt __xal_var_commit1 __xal_var_snap2)) else AVal.nil)))))

/-- Alien type: (commit : Int) -> (min_snap : Int) -> Bool -/
def prunable_p (__xal_var_commit : AVal) (__xal_var_min_45_snap : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_commit) (aGuard (aIn61 __xal_var_min_45_snap) (aFxLe __xal_var_commit __xal_var_min_45_snap)))

@[simp] def prunable_p_typed (__xal_var_commit : Int) (__xal_var_min_45_snap : Int) : Bool :=
  (decide ((aFxWrap __xal_var_commit) <= (aFxWrap __xal_var_min_45_snap)))

namespace AlienNative

def in_range_p (__xal_var_t0 : _root_.Int64) (__xal_var_lo : _root_.Int64) (__xal_var_hi : _root_.Int64) (__xal_var_tid : _root_.Int64) (__xal_var_pk : _root_.Int64) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_t0) (__xal_var_tid))) && ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_pk) (__xal_var_lo))) && ((_root_.AlienTypedPrelude.aFx61Le (__xal_var_pk) (__xal_var_hi))))))

theorem in_range_p_aval_bridge (__xal_var_t0 : _root_.Int64) (__xal_var_lo : _root_.Int64) (__xal_var_hi : _root_.Int64) (__xal_var_tid : _root_.Int64) (__xal_var_pk : _root_.Int64) (__xal_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_t0) (__xal_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_lo) (__xal_hfx2 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_hi) (__xal_hfx3 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_tid) (__xal_hfx4 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_pk) :
    _root_.DbSsiGuardProofs.in_range_p (_root_.AlienTypedPrelude.aOfI64 __xal_var_t0) (_root_.AlienTypedPrelude.aOfI64 __xal_var_lo) (_root_.AlienTypedPrelude.aOfI64 __xal_var_hi) (_root_.AlienTypedPrelude.aOfI64 __xal_var_tid) (_root_.AlienTypedPrelude.aOfI64 __xal_var_pk) = _root_.AlienTypedPrelude.aOfBool (in_range_p __xal_var_t0 __xal_var_lo __xal_var_hi __xal_var_tid __xal_var_pk) := by
  all_goals try simp only [_root_.DbSsiGuardProofs.in_range_p, in_range_p, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, __xal_hfx4, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.alien_aBool_or_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_false, _root_.AlienTypedPrelude.aBool_true, _root_.AlienTypedPrelude.aOfBool_false, _root_.AlienTypedPrelude.aOfBool_true, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r]
  all_goals try simp only [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.DbSsiGuardProofs.in_range_p, in_range_p, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, __xal_hfx4, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.alien_aBool_or_ite, _root_.AlienTypedPrelude.aBool_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self]
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, __xal_hfx4, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, __xal_hfx4, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, __xal_hfx4, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)

-- [alien-lean --typed] omitted DbSsiGuardProofs.AlienNative.pred_matches_key_p: unsupported parameter or return type
def overlap_p (__xal_var_active1 : _root_.Bool) (__xal_var_commit1 : _root_.Int64) (__xal_var_snap1 : _root_.Int64) (__xal_var_active2 : _root_.Bool) (__xal_var_commit2 : _root_.Int64) (__xal_var_snap2 : _root_.Int64) : _root_.Bool :=
  ((((__xal_var_active2) || ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_commit2) (__xal_var_snap1))))) && (((__xal_var_active1) || ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_commit1) (__xal_var_snap2))))))

-- [unbridged: manual conditional AVal bridge required; reason: overlap_p outside total auto-bridge fragment]

def prunable_p (__xal_var_commit : _root_.Int64) (__xal_var_min_45_snap : _root_.Int64) : _root_.Bool :=
  (_root_.AlienTypedPrelude.aFx61Le (__xal_var_commit) (__xal_var_min_45_snap))

theorem prunable_p_aval_bridge (__xal_var_commit : _root_.Int64) (__xal_var_min_45_snap : _root_.Int64) (__xal_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_commit) (__xal_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_min_45_snap) :
    _root_.DbSsiGuardProofs.prunable_p (_root_.AlienTypedPrelude.aOfI64 __xal_var_commit) (_root_.AlienTypedPrelude.aOfI64 __xal_var_min_45_snap) = _root_.AlienTypedPrelude.aOfBool (prunable_p __xal_var_commit __xal_var_min_45_snap) := by
  all_goals try simp only [_root_.DbSsiGuardProofs.prunable_p, prunable_p, __xal_hfx0, __xal_hfx1, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.alien_aBool_or_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_false, _root_.AlienTypedPrelude.aBool_true, _root_.AlienTypedPrelude.aOfBool_false, _root_.AlienTypedPrelude.aOfBool_true, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r]
  all_goals try simp only [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.DbSsiGuardProofs.prunable_p, prunable_p, __xal_hfx0, __xal_hfx1, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.alien_aBool_or_ite, _root_.AlienTypedPrelude.aBool_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self]
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)

end AlienNative

end DbSsiGuardProofs
-- END EXTRACTED BOUND

namespace DbSsiGuardProofs

open AlienPrelude

set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

/-- A value of an `i64` parameter: a 61-bit fixnum. -/
def fix (n : Int) : Prop := -aFxHalf <= n /\ n < aFxHalf

variable [AValModel]

/-- The guards of an integer parameter pass. -/
private theorem in61 {n : Int} (h : fix n) : aIn61 (AVal.int n) = true := by
  simp only [aIn61, decide_eq_true_eq]; exact And.intro h.1 (by have := h.2; unfold aFxHalf at this; omega)

private theorem isf {n : Int} (h : fix n) : aIsFix n = true := by
  simp only [aIsFix, decide_eq_true_eq]; exact And.intro h.1 h.2

private theorem gtv {a b : Int} (ha : fix a) (hb : fix b) :
    aFxGt (AVal.int a) (AVal.int b) = aBool (decide (a > b)) := by
  simp only [aFxGt, isf ha, isf hb, Bool.and_self, reduceIte]

private theorem lev {a b : Int} (ha : fix a) (hb : fix b) :
    aFxLe (AVal.int a) (AVal.int b) = aBool (decide (a <= b)) := by
  simp only [aFxLe, isf ha, isf hb, Bool.and_self, reduceIte]

private theorem tb (b : Bool) : aTruth (aBool b) = b := by cases b <;> rfl

private theorem aBool_inj {a b : Bool} (h : aBool a = aBool b) : a = b := by rw [<- tb a, <- tb b, h]

/-- The two forms in which simp leaves a fixnum guard. -/
private theorem raw {n : Int} (h : fix n) : (-1152921504606846976 <= n /\ n <= 1152921504606846975) := by
  have a := h.1; have b := h.2; unfold aFxHalf at a b; omega

private theorem pr {n : Int} (h : fix n) : (-aFxHalf <= n /\ n < aFxHalf) := h

-- BEGIN SUPPORT
-- BEGIN CLAIMS

/-- Two transactions overlap exactly when each one was still active, or committed, after the other's snapshot. -/
theorem overlap_iff (a1 a2 : Bool) (c1 s1 c2 s2 : Int) (hc1 : fix c1) (hs1 : fix s1) (hc2 : fix c2) (hs2 : fix s2) :
    overlap_p (aBool a1) (AVal.int c1) (AVal.int s1) (aBool a2) (AVal.int c2) (AVal.int s2) = aTrue <->
      (a2 = true \/ c2 > s1) /\ (a1 = true \/ c1 > s2) := by
  unfold overlap_p
  simp only [aGuard, in61 hc1, in61 hs1, in61 hc2, in61 hs2, reduceIte, gtv hc2 hs1, gtv hc1 hs2, tb]
  by_cases x : c2 > s1 <;> by_cases y : c1 > s2 <;> cases a1 <;> cases a2 <;> simp [x, y]

/-- Overlap does not depend on the order of the two transactions. -/
theorem overlap_symmetric (a1 a2 : Bool) (c1 s1 c2 s2 : Int) (hc1 : fix c1) (hs1 : fix s1) (hc2 : fix c2)
    (hs2 : fix s2) :
    overlap_p (aBool a1) (AVal.int c1) (AVal.int s1) (aBool a2) (AVal.int c2) (AVal.int s2) = aTrue <->
      overlap_p (aBool a2) (AVal.int c2) (AVal.int s2) (aBool a1) (AVal.int c1) (AVal.int s1) = aTrue := by
  rw [overlap_iff a1 a2 c1 s1 c2 s2 hc1 hs1 hc2 hs2, overlap_iff a2 a1 c2 s2 c1 s1 hc2 hs2 hc1 hs1]
  exact And.comm

/-- A committed transaction that garbage collection may drop overlaps no transaction with a snapshot from min on. -/
theorem pruned_overlaps_nothing_retained (a2 : Bool) (c1 s1 c2 s2 low : Int) (hc1 : fix c1) (hs1 : fix s1)
    (hc2 : fix c2) (hs2 : fix s2) (hm : fix low) (hp : prunable_p (AVal.int c1) (AVal.int low) = aTrue)
    (hl : low <= s2) :
    Not (overlap_p (aBool false) (AVal.int c1) (AVal.int s1) (aBool a2) (AVal.int c2) (AVal.int s2) =
      aTrue) := by
  rw [overlap_iff false a2 c1 s1 c2 s2 hc1 hs1 hc2 hs2]
  unfold prunable_p at hp
  simp only [aGuard, in61 hc1, in61 hm, reduceIte, lev hc1 hm] at hp
  have h := of_decide_eq_true (aBool_inj (b := true) hp)
  intro k
  cases k.2 with
  | inl e => cases e
  | inr e => omega

/-- Nothing committed after the oldest retained snapshot is dropped. -/
theorem later_commits_are_kept (c low : Int) (hc : fix c) (hm : fix low) (h : c > low) :
    prunable_p (AVal.int c) (AVal.int low) = AVal.nil := by
  unfold prunable_p
  simp only [aGuard, in61 hc, in61 hm, reduceIte, lev hc hm]
  rw [decide_eq_false (by omega)]; rfl

/-- A key lock conflicts with a write of its own table and primary key, and with no other write. -/
theorem key_lock_matches_exactly (t k tid pk : Int) (ht : fix t) (hk : fix k) (hi : fix tid) (hp : fix pk) :
    pred_matches_key_p (AVal.vec [AVal.err "__data_8:predlock:predkey", AVal.int t, AVal.int k]) (AVal.int tid)
      (AVal.int pk) = aTrue <-> t = tid /\ k = pk := by
  unfold pred_matches_key_p
  simp [raw hi, raw hp, pr ht, pr hk, pr hi, pr hp]
  by_cases a : t = tid <;> by_cases b : k = pk <;> simp [a, b]

/-- A key lies in a range exactly when it has the table of the range and a primary key inside the closed bounds. -/
theorem key_range_covers_exactly (t lo up tid pk : Int) (ht : fix t) (hl : fix lo) (hh : fix up)
    (hi : fix tid) (hp : fix pk) :
    in_range_p (AVal.int t) (AVal.int lo) (AVal.int up) (AVal.int tid) (AVal.int pk) = aTrue <->
      t = tid /\ lo <= pk /\ pk <= up := by
  unfold in_range_p
  simp [raw ht, raw hl, raw hh, raw hi, raw hp, pr ht, pr hl, pr hh, pr hi, pr hp]
  by_cases a : t = tid <;> by_cases b : lo <= pk <;> by_cases c : pk <= up <;> simp [a, b, c]

/-- A range lock conflicts with every write of its table inside its closed range, whether or not the row existed when
the range was read, and with no other write. -/
theorem range_lock_matches_exactly (t lo up tid pk : Int) (ht : fix t) (hl : fix lo) (hh : fix up)
    (hi : fix tid) (hp : fix pk) :
    pred_matches_key_p (AVal.vec [AVal.err "__data_8:predlock:predrange", AVal.int t, AVal.int lo, AVal.int up])
      (AVal.int tid) (AVal.int pk) = aTrue <-> t = tid /\ lo <= pk /\ pk <= up := by
  unfold pred_matches_key_p in_range_p
  simp [raw hi, raw hp, raw ht, raw hl, raw hh, pr ht, pr hl, pr hh, pr hi, pr hp]
  by_cases a : t = tid <;> by_cases b : lo <= pk <;> by_cases c : pk <= up <;> simp [a, b, c]

/-- A table lock conflicts with every write of its table and with no other write. -/
theorem table_lock_matches_exactly (t tid pk : Int) (ht : fix t) (hi : fix tid) (hp : fix pk) :
    pred_matches_key_p (AVal.vec [AVal.err "__data_8:predlock:predtable", AVal.int t]) (AVal.int tid) (AVal.int pk)
      = aTrue <-> t = tid := by
  unfold pred_matches_key_p
  simp [raw hi, raw hp, pr ht, pr hi, pr hp]

end DbSsiGuardProofs
