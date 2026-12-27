-- @alien-proof: proof-of-extracted
-- @alien-extraction-check: bench/verify/bound/check-bound-extraction.aln
/- DB two-phase-commit recovery and quorum rules, proved over the shipped code (lib/db/dist_mods/protocol_guard.aln).

   `db.acr_dist_alnr/resolve` asks `resolve-by-status` and then `resolve-by-abort` what to do with a transaction whose
   coordinator died. `db.acr_dist_alnr_node` asks `quorum-p` before it answers a status query or a change-stream read and
   when it counts acknowledgements. It asks `reply-status` about every write that it answers without a log record, and
   `needs-quorum-p` whether that answer depends on the number of followers at all.

   Limits: these are the decisions, not the protocol. Plain reads ask none of them: GET, RANGE and LISTPREP answer
   without a majority. The theorems do not show that `resolve` sends the message each answer calls for, that a status
   comes from the right primary, that it stops after reading the status a second time, or that followers counted as
   attached hold the data. No claim covers what a full write-ahead log answers (4, never 3): db/storage reports it as an
   I/O failure and tests/db/run_db_tests.aln checks that.
   tests/db/distributed/w11_dist_alnr_jepsen_test.aln checks which messages `resolve` sends for every answer of the
   primary, and for which transaction, and kills real processes for the rest. tests/db/w12_dist_rejoin_mtls_test.aln
   checks that a primary without a majority answers no status query, abort or repeated commit.
   The Raft servers have majority tests of their own, which are not covered: `raft-majority` (lib/acr_raft.aln),
   `majority-p` (lib/db/acr_raft_tcp.aln) and `raft-quorum-size` (lib/store/raft.aln). Follower counts stay below 10^9.
-/

-- BEGIN EXTRACTED BOUND
-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace DbProtocolGuardProofs

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

/-- Alien type: (status : Int) -> (routed : Bool) -> Int -/
def db_protocol_guard_resolve_by_status (__xal_var_status : AVal) (__xal_var_routed : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_status) (aRet61 (if aTruth (aFxEq __xal_var_status (AVal.int 0)) then (AVal.int 1) else (if aTruth __xal_var_routed then (AVal.int 0) else (AVal.int (-1))))))

@[simp] def db_protocol_guard_resolve_by_status_typed (__xal_var_status : Int) (__xal_var_routed : Bool) : Int :=
  (if _h : (aFxWrap __xal_var_status) = (aFxWrap 0) then 1 else (if _h : __xal_var_routed then 0 else (-1)))

/-- Alien type: (reply : Int) -> (again : Bool) -> Int -/
def db_protocol_guard_resolve_by_abort (__xal_var_reply : AVal) (__xal_var_again : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_reply) (aRet61 (if aTruth (aFxEq __xal_var_reply (AVal.int 0)) then (AVal.int 0) else (if aTruth (if aTruth __xal_var_again then (aFxEq __xal_var_reply (AVal.int 3)) else AVal.nil) then (AVal.int 2) else (AVal.int (-1))))))

@[simp] def db_protocol_guard_resolve_by_abort_typed (__xal_var_reply : Int) (__xal_var_again : Bool) : Int :=
  (if _h : (aFxWrap __xal_var_reply) = (aFxWrap 0) then 0 else (if _h : (__xal_var_again && (decide ((aFxWrap __xal_var_reply) = (aFxWrap 3)))) then 2 else (-1)))

/-- Alien type: (followers : Int) -> (rf : Int) -> Bool -/
def db_protocol_guard_quorum_p (__xal_var_followers : AVal) (__xal_var_rf : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_followers) (aGuard (aIn61 __xal_var_rf) (aFxGt (aFxAdd __xal_var_followers (AVal.int 1)) (aFxSub __xal_var_rf (aFxAdd __xal_var_followers (AVal.int 1))))))

@[simp] def db_protocol_guard_quorum_p_typed (__xal_var_followers : Int) (__xal_var_rf : Int) : Bool :=
  (decide ((aFxWrap (aFxAddInt __xal_var_followers 1)) > (aFxWrap (aFxSubInt __xal_var_rf (aFxAddInt __xal_var_followers 1)))))

/-- Alien type: (op : Int) -> (status : Int) -> Bool -/
def db_protocol_guard_needs_quorum_p (__xal_var_op : AVal) (__xal_var_status : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_op) (aGuard (aIn61 __xal_var_status) (let __xal_or := (aFxEq __xal_var_status (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_op (AVal.int 34)))))

@[simp] def db_protocol_guard_needs_quorum_p_typed (__xal_var_op : Int) (__xal_var_status : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_status) = (aFxWrap 0))) || (decide ((aFxWrap __xal_var_op) = (aFxWrap 34))))

/-- Alien type: (op : Int) -> (status : Int) -> (followers : Int) -> (rf : Int) -> Int -/
def db_protocol_guard_reply_status (__xal_var_op : AVal) (__xal_var_status : AVal) (__xal_var_followers : AVal) (__xal_var_rf : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_op) (aGuard (aIn61 __xal_var_status) (aGuard (aIn61 __xal_var_followers) (aGuard (aIn61 __xal_var_rf) (aRet61 (if aTruth (if aTruth (db_protocol_guard_needs_quorum_p __xal_var_op __xal_var_status) then (aNot (db_protocol_guard_quorum_p __xal_var_followers __xal_var_rf)) else AVal.nil) then (AVal.int 4) else __xal_var_status))))))

@[simp] def db_protocol_guard_reply_status_typed (__xal_var_op : Int) (__xal_var_status : Int) (__xal_var_followers : Int) (__xal_var_rf : Int) : Int :=
  (if _h : (if _h : (db_protocol_guard_needs_quorum_p_typed __xal_var_op __xal_var_status) then (!(db_protocol_guard_quorum_p_typed __xal_var_followers __xal_var_rf)) else false) then 4 else __xal_var_status)

namespace AlienNative

def db_protocol_guard_resolve_by_status (__xal_var_status : _root_.Int64) (__xal_var_routed : _root_.Bool) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_status) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) then ((1 : _root_.Int)) else ((if (__xal_var_routed) then ((0 : _root_.Int)) else (((-1) : _root_.Int)))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_protocol_guard_resolve_by_status outside total auto-bridge fragment]

def db_protocol_guard_resolve_by_abort (__xal_var_reply : _root_.Int64) (__xal_var_again : _root_.Bool) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_reply) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) then ((0 : _root_.Int)) else ((if (((__xal_var_again) && ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_reply) ((_root_.Int64.ofInt ((3 : _root_.Int)))))))) then ((2 : _root_.Int)) else (((-1) : _root_.Int)))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_protocol_guard_resolve_by_abort outside total auto-bridge fragment]

def db_protocol_guard_quorum_p (__xal_var_followers : _root_.Int64) (__xal_var_rf : _root_.Int64) : _root_.Bool :=
  (_root_.AlienTypedPrelude.aFx61Gt ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_followers) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) ((_root_.AlienTypedPrelude.aFx61Sub (__xal_var_rf) ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_followers) ((_root_.Int64.ofInt ((1 : _root_.Int)))))))))

theorem db_protocol_guard_quorum_p_aval_bridge (__xal_var_followers : _root_.Int64) (__xal_var_rf : _root_.Int64) (__xal_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_followers) (__xal_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_rf) :
    _root_.DbProtocolGuardProofs.db_protocol_guard_quorum_p (_root_.AlienTypedPrelude.aOfI64 __xal_var_followers) (_root_.AlienTypedPrelude.aOfI64 __xal_var_rf) = _root_.AlienTypedPrelude.aOfBool (db_protocol_guard_quorum_p __xal_var_followers __xal_var_rf) := by
  have __xal_he0 : (_root_.Int64.ofInt 1).toInt = 1 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl0 : _root_.AlienPrelude.AVal.int 1 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 1) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he0]
  have __xal_hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 1) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals try simp only [_root_.DbProtocolGuardProofs.db_protocol_guard_quorum_p, db_protocol_guard_quorum_p, __xal_hfx0, __xal_hfx1, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.alien_aBool_or_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_false, _root_.AlienTypedPrelude.aBool_true, _root_.AlienTypedPrelude.aOfBool_false, _root_.AlienTypedPrelude.aOfBool_true, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r]
  all_goals try simp only [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.DbProtocolGuardProofs.db_protocol_guard_quorum_p, db_protocol_guard_quorum_p, __xal_hfx0, __xal_hfx1, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.alien_aBool_or_ite, _root_.AlienTypedPrelude.aBool_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self]
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)

def db_protocol_guard_needs_quorum_p (__xal_var_op : _root_.Int64) (__xal_var_status : _root_.Int64) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_status) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) || ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_op) ((_root_.Int64.ofInt ((34 : _root_.Int)))))))

theorem db_protocol_guard_needs_quorum_p_aval_bridge (__xal_var_op : _root_.Int64) (__xal_var_status : _root_.Int64) (__xal_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_op) (__xal_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_status) :
    _root_.DbProtocolGuardProofs.db_protocol_guard_needs_quorum_p (_root_.AlienTypedPrelude.aOfI64 __xal_var_op) (_root_.AlienTypedPrelude.aOfI64 __xal_var_status) = _root_.AlienTypedPrelude.aOfBool (db_protocol_guard_needs_quorum_p __xal_var_op __xal_var_status) := by
  have __xal_he0 : (_root_.Int64.ofInt 0).toInt = 0 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl0 : _root_.AlienPrelude.AVal.int 0 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 0) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he0]
  have __xal_hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 0) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have __xal_he1 : (_root_.Int64.ofInt 34).toInt = 34 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl1 : _root_.AlienPrelude.AVal.int 34 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 34) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he1]
  have __xal_hb1 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 34) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals try simp only [_root_.DbProtocolGuardProofs.db_protocol_guard_needs_quorum_p, db_protocol_guard_needs_quorum_p, __xal_hfx0, __xal_hfx1, __xal_hl0, __xal_he0, __xal_hb0, __xal_hl1, __xal_he1, __xal_hb1, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.alien_aBool_or_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_false, _root_.AlienTypedPrelude.aBool_true, _root_.AlienTypedPrelude.aOfBool_false, _root_.AlienTypedPrelude.aOfBool_true, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r]
  all_goals try simp only [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.DbProtocolGuardProofs.db_protocol_guard_needs_quorum_p, db_protocol_guard_needs_quorum_p, __xal_hfx0, __xal_hfx1, __xal_hl0, __xal_he0, __xal_hb0, __xal_hl1, __xal_he1, __xal_hb1, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.alien_aBool_or_ite, _root_.AlienTypedPrelude.aBool_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self]
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hl0, __xal_he0, __xal_hb0, __xal_hl1, __xal_he1, __xal_hb1, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hl0, __xal_he0, __xal_hb0, __xal_hl1, __xal_he1, __xal_hb1, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hl0, __xal_he0, __xal_hb0, __xal_hl1, __xal_he1, __xal_hb1, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)

def db_protocol_guard_reply_status (__xal_var_op : _root_.Int64) (__xal_var_status : _root_.Int64) (__xal_var_followers : _root_.Int64) (__xal_var_rf : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((((_root_.DbProtocolGuardProofs.AlienNative.db_protocol_guard_needs_quorum_p __xal_var_op __xal_var_status)) && ((!(_root_.DbProtocolGuardProofs.AlienNative.db_protocol_guard_quorum_p __xal_var_followers __xal_var_rf))))) then ((4 : _root_.Int)) else ((__xal_var_status).toInt))))

-- [unbridged: manual conditional AVal bridge required; reason: db_protocol_guard_reply_status outside total auto-bridge fragment]

end AlienNative

end DbProtocolGuardProofs
-- END EXTRACTED BOUND

namespace DbProtocolGuardProofs

open AlienPrelude

set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

/-- A value of an `i64` parameter: a 61-bit fixnum. -/
def fix (n : Int) : Prop := -aFxHalf <= n /\ n < aFxHalf

variable [AValModel]

/-- The guards of an integer parameter pass. -/
private theorem in61 {n : Int} (h : fix n) : aIn61 (AVal.int n) = true := by
  simp only [aIn61, decide_eq_true_eq]; exact And.intro h.1 (by have := h.2; unfold aFxHalf at this; omega)

/-- A fixnum is its own wrap. -/
private theorem wr {n : Int} (h : fix n) : aFxWrap n = n := aFxWrap_of_bounds h.1 h.2

private theorem isf {n : Int} (h : fix n) : aIsFix n = true := by
  simp only [aIsFix, decide_eq_true_eq]; exact And.intro h.1 h.2

private theorem lit {n : Int} (h : -99 <= n /\ n <= 99) : fix n := by unfold fix aFxHalf; omega

private theorem eqv {a b : Int} (ha : fix a) (hb : fix b) :
    aFxEq (AVal.int a) (AVal.int b) = aBool (decide (a = b)) := by
  simp only [aFxEq, isf ha, isf hb, Bool.and_self, reduceIte]

private theorem gtv {a b : Int} (ha : fix a) (hb : fix b) :
    aFxGt (AVal.int a) (AVal.int b) = aBool (decide (a > b)) := by
  simp only [aFxGt, isf ha, isf hb, Bool.and_self, reduceIte]

private theorem lev {a b : Int} (ha : fix a) (hb : fix b) :
    aFxLe (AVal.int a) (AVal.int b) = aBool (decide (a <= b)) := by
  simp only [aFxLe, isf ha, isf hb, Bool.and_self, reduceIte]

private theorem tb (b : Bool) : aTruth (aBool b) = b := by cases b <;> rfl

private theorem aBool_inj {a b : Bool} (h : aBool a = aBool b) : a = b := by rw [<- tb a, <- tb b, h]

-- BEGIN SUPPORT
/-- The extracted majority test as an integer comparison. -/
private theorem quorum_val {f rf : Int} (h0 : 0 <= f) (h1 : f < 1000000000) (hr0 : 0 <= rf) (hr : fix rf) :
    db_protocol_guard_quorum_p (AVal.int f) (AVal.int rf) = aBool (decide (2 * (1 + f) > rf)) := by
  have hf : fix f := by unfold fix aFxHalf; omega
  have h2 : fix (f + 1) := by unfold fix aFxHalf; omega
  have h4 : fix (rf - (f + 1)) := by unfold fix aFxHalf at *; omega
  unfold db_protocol_guard_quorum_p
  simp only [aGuard, in61 hf, in61 hr, reduceIte, aFxAdd, aFxSub, isf hf, isf hr, isf (lit (n := 1) (by omega)),
    Bool.and_self, aFxAddInt, aFxSubInt, wr hf, wr hr, wr (lit (n := 1) (by omega)), wr h2, isf h2, wr h4, gtv h2 h4]
  congr 1; exact decide_eq_decide.2 (by omega)

/-- A fixnum result passes its guard. -/
private theorem ret {n : Int} (h : fix n) : aRet61 (AVal.int n) = AVal.int n := by
  simp only [aRet61, in61 h, reduceIte]

/-- The extracted reading of an abort reply as nested tests. -/
private theorem abort_val {r : Int} (hr : fix r) (again : Bool) :
    db_protocol_guard_resolve_by_abort (AVal.int r) (aBool again) =
      AVal.int (if r = 0 then 0 else if again = true /\ r = 3 then 2 else -1) := by
  unfold db_protocol_guard_resolve_by_abort
  simp only [aGuard, in61 hr, reduceIte, eqv hr (lit (n := 0) (by omega)), eqv hr (lit (n := 3) (by omega)), tb,
    decide_eq_true_eq]
  by_cases h0 : r = 0
  . simp only [h0, reduceIte, ret (lit (n := 0) (by omega))]
  . by_cases h3 : r = 3
    . cases again <;> simp [h3, aRet61, aIn61, aTruth, tb]
    . cases again <;> simp [h0, h3, aRet61, aIn61, aTruth, tb]

/-- The extracted test of which answers rest on a majority. -/
private theorem needs_val {o s : Int} (ho : fix o) (hs : fix s) :
    db_protocol_guard_needs_quorum_p (AVal.int o) (AVal.int s) = aBool (decide (s = 0 \/ o = 34)) := by
  unfold db_protocol_guard_needs_quorum_p
  simp only [aGuard, in61 ho, in61 hs, reduceIte, eqv hs (lit (n := 0) (by omega)),
    eqv ho (lit (n := 34) (by omega)), tb]
  by_cases a : s = 0 <;> by_cases b : o = 34 <;> simp [a, b]

/-- The extracted status rule as one test. -/
private theorem reply_val {o s f rf : Int} (ho : fix o) (hs : fix s) (h0 : 0 <= f) (h1 : f < 1000000000)
    (hr0 : 0 <= rf) (hr : fix rf) :
    db_protocol_guard_reply_status (AVal.int o) (AVal.int s) (AVal.int f) (AVal.int rf) =
      AVal.int (if (s = 0 \/ o = 34) /\ 2 * (1 + f) <= rf then 4 else s) := by
  have hf : fix f := by unfold fix aFxHalf; omega
  unfold db_protocol_guard_reply_status
  simp only [aGuard, in61 ho, in61 hf, in61 hr, in61 hs, reduceIte, quorum_val h0 h1 hr0 hr, needs_val ho hs, aNot, tb]
  have r4 := ret (lit (n := 4) (by omega))
  have r0 := ret (lit (n := 0) (by omega))
  by_cases a : s = 0 <;> by_cases b : o = 34 <;> by_cases c : 2 * (1 + f) > rf <;>
    simp [a, b, c, r4, r0, ret hs, aTruth, tb, show (2 * (1 + f) <= rf) = Not (2 * (1 + f) > rf) by simp]
  all_goals first
    | done
    | (have l := hs.1; have u := hs.2; unfold aFxHalf at l u; omega)

-- BEGIN CLAIMS

/-- An in-doubt transaction is committed outright exactly when its primary reports it committed. -/
theorem commits_when_primary_committed (status : Int) (routed : Bool) (h : fix status) :
    db_protocol_guard_resolve_by_status (AVal.int status) (aBool routed) = AVal.int 1 <-> status = 0 := by
  unfold db_protocol_guard_resolve_by_status
  simp only [aGuard, in61 h, reduceIte, eqv h (lit (n := 0) (by omega)), tb, decide_eq_true_eq]
  by_cases hs : status = 0
  . simp only [hs, reduceIte, iff_true]; rfl
  . simp only [hs, reduceIte, iff_false]; cases routed <;> simp [aRet61, aIn61]

/-- Without a route to the primary the transaction stays in doubt: it is neither committed nor aborted. -/
theorem unreachable_primary_leaves_in_doubt (status : Int) (h : fix status) (hs : Not (status = 0)) :
    db_protocol_guard_resolve_by_status (AVal.int status) (aBool false) = AVal.int (-1) := by
  unfold db_protocol_guard_resolve_by_status
  simp only [aGuard, in61 h, reduceIte, eqv h (lit (n := 0) (by omega)), tb, decide_eq_true_eq, hs]; rfl

/-- The first step never aborts by itself: with a route it only asks the primary to abort. -/
theorem routed_primary_is_asked (status : Int) (h : fix status) (hs : Not (status = 0)) :
    db_protocol_guard_resolve_by_status (AVal.int status) (aBool true) = AVal.int 0 := by
  unfold db_protocol_guard_resolve_by_status
  simp only [aGuard, in61 h, reduceIte, eqv h (lit (n := 0) (by omega)), tb, decide_eq_true_eq, hs]; rfl

/-- A participant aborts exactly when the primary confirmed the abort. -/
theorem aborts_only_when_confirmed (reply : Int) (again : Bool) (h : fix reply) :
    db_protocol_guard_resolve_by_abort (AVal.int reply) (aBool again) = AVal.int 0 <-> reply = 0 := by
  rw [abort_val h]; by_cases h0 : reply = 0 <;> by_cases h3 : again = true /\ reply = 3 <;> simp [h0, h3]

/-- No reply to an abort makes a participant commit: a primary with a full log refuses one too. -/
theorem abort_reply_never_commits (reply : Int) (again : Bool) (h : fix reply) :
    Not (db_protocol_guard_resolve_by_abort (AVal.int reply) (aBool again) = AVal.int 1) := by
  rw [abort_val h]; by_cases h0 : reply = 0 <;> by_cases h3 : again = true /\ reply = 3 <;> simp [h0, h3]

/-- The status of the primary is read again exactly after a refused abort, and only the first time. -/
theorem refused_abort_rereads_once (reply : Int) (again : Bool) (h : fix reply) :
    db_protocol_guard_resolve_by_abort (AVal.int reply) (aBool again) = AVal.int 2 <->
      again = true /\ reply = 3 := by
  rw [abort_val h]; by_cases h0 : reply = 0
  . simp [h0]
  . by_cases h3 : again = true /\ reply = 3 <;> simp [h0, h3]

/-- Any other reply, unreachable and uncertain ones included, leaves the transaction in doubt. -/
theorem uncertain_reply_leaves_in_doubt (reply : Int) (again : Bool) (h : fix reply) (h0 : Not (reply = 0))
    (h3 : Not (again = true /\ reply = 3)) :
    db_protocol_guard_resolve_by_abort (AVal.int reply) (aBool again) = AVal.int (-1) := by
  rw [abort_val h]; simp only [h0, h3, reduceIte]

/-- A primary with f attached followers has a quorum exactly when it and they are more than half of rf. -/
theorem quorum_iff_strict_majority (f rf : Int) (h0 : 0 <= f) (h1 : f < 1000000000) (hr0 : 0 <= rf) (hr : fix rf) :
    db_protocol_guard_quorum_p (AVal.int f) (AVal.int rf) = aTrue <-> 2 * (1 + f) > rf := by
  rw [quorum_val h0 h1 hr0 hr]
  constructor
  . intro h; exact of_decide_eq_true (aBool_inj (b := true) h)
  . intro h; rw [decide_eq_true h]; rfl

/-- Two quorums of one replica group share a member: disjoint groups of 1 + f and 1 + g replicas do not both fit. -/
theorem quorums_intersect (f g rf : Int) (hf : 0 <= f /\ f < 1000000000) (hg : 0 <= g /\ g < 1000000000)
    (hr0 : 0 <= rf) (hr : fix rf)
    (q1 : db_protocol_guard_quorum_p (AVal.int f) (AVal.int rf) = aTrue)
    (q2 : db_protocol_guard_quorum_p (AVal.int g) (AVal.int rf) = aTrue) : (1 + f) + (1 + g) > rf := by
  have a := (quorum_iff_strict_majority f rf hf.1 hf.2 hr0 hr).1 q1
  have b := (quorum_iff_strict_majority g rf hg.1 hg.2 hr0 hr).1 q2
  omega

/-- Without an attached majority this rule never lets a success through, whatever was asked. Reads do not ask it. -/
theorem isolated_primary_never_reports_success (op f rf : Int) (ho : fix op) (h0 : 0 <= f) (h1 : f < 1000000000)
    (hr : fix rf) (hq : 2 * (1 + f) <= rf) :
    db_protocol_guard_reply_status (AVal.int op) (AVal.int 0) (AVal.int f) (AVal.int rf) = AVal.int 4 := by
  rw [reply_val ho (lit (by omega)) h0 h1 (by omega) hr]; simp only [hq, true_or, and_self, reduceIte]

/-- Without a majority every answer to an ABORT (34) is "unavailable": a refusal could rest on a decision that a
failover loses. -/
theorem isolated_primary_never_answers_an_abort (status f rf : Int) (hs : fix status) (h0 : 0 <= f)
    (h1 : f < 1000000000) (hr : fix rf) (hq : 2 * (1 + f) <= rf) :
    db_protocol_guard_reply_status (AVal.int 34) (AVal.int status) (AVal.int f) (AVal.int rf) = AVal.int 4 := by
  rw [reply_val (lit (by omega)) hs h0 h1 (by omega) hr]; simp only [hq, or_true, and_self, reduceIte]

/-- With a majority, which an unreplicated primary always has, every status is reported as it is. -/
theorem quorum_status_is_reported (op status f rf : Int) (ho : fix op) (hs : fix status) (h0 : 0 <= f)
    (h1 : f < 1000000000) (hr0 : 0 <= rf) (hr : fix rf) (hq : 2 * (1 + f) > rf) :
    db_protocol_guard_reply_status (AVal.int op) (AVal.int status) (AVal.int f) (AVal.int rf) =
      AVal.int status := by
  rw [reply_val ho hs h0 h1 hr0 hr]; simp only [show Not (2 * (1 + f) <= rf) by omega, and_false, reduceIte]

/-- An answer that needs no majority is reported as it is, whatever number of followers a caller gives. -/
theorem uncounted_followers_do_not_matter (op status f rf : Int) (ho : fix op) (hs : fix status) (h0 : 0 <= f)
    (h1 : f < 1000000000) (hr0 : 0 <= rf) (hr : fix rf)
    (hn : Not (db_protocol_guard_needs_quorum_p (AVal.int op) (AVal.int status) = aTrue)) :
    db_protocol_guard_reply_status (AVal.int op) (AVal.int status) (AVal.int f) (AVal.int rf) =
      AVal.int status := by
  rw [needs_val ho hs] at hn
  have k : Not (status = 0 \/ op = 34) := by
    intro h; apply hn; rw [decide_eq_true h]; rfl
  rw [reply_val ho hs h0 h1 hr0 hr]; simp only [k, false_and, reduceIte]

/-- A failure status of anything but an ABORT is never turned into another status. -/
theorem failure_status_is_kept (op status f rf : Int) (ho : fix op) (hs : fix status) (h0 : 0 <= f)
    (h1 : f < 1000000000) (hr0 : 0 <= rf) (hr : fix rf) (hn : Not (status = 0)) (ha : Not (op = 34)) :
    db_protocol_guard_reply_status (AVal.int op) (AVal.int status) (AVal.int f) (AVal.int rf) =
      AVal.int status := by
  rw [reply_val ho hs h0 h1 hr0 hr]; simp only [hn, ha, or_self, false_and, reduceIte]

end DbProtocolGuardProofs
