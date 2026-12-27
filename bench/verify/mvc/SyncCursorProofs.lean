-- @alien-proof: proof-of-extracted
-- @alien-extraction-check: bench/verify/bound/check-bound-extraction.aln
/- The client sync cursor, proved over the shipped code.

   The block below is the pure closure of `mvc.sync/sync-cursor-advance`, `sync-cursor-apply-snapshot` and
   `sync-cursor-reauthorize`. They decide which model deltas a client applies, when it must fetch a snapshot, and
   which snapshots it may install. The AlienPic clients in examples/alienpic/mvc (touch_app, run_live_sync,
   run_offline_sync) call `sync-cursor-advance` only. The other two are exported for applications: in this repository
   only tests call them, so the claims about snapshots and reauthorization say nothing about AlienPic.

   Limits. The proofs cover the client cursor only: parsing the wire frame, authenticating a snapshot and the server
   broker are not covered. `lib/touch/mvc.aln` has a second, simpler cursor that is not covered either. Numbers are
   61-bit fixnums and channels are shorter than 2^60 bytes. `fuel` is any positive number: the extracted loops are
   compiler hints that never iterate.
-/

-- BEGIN EXTRACTED BOUND
-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace SyncCursorProofs

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

inductive ResultResult (ok : Type) (err : Type) where
  | result_ok (val : ok) : ResultResult ok err
  | result_err (__xal_f_err : err) : ResultResult ok err
  deriving Repr, DecidableEq

structure MvcSyncSyncdelta where
  channel : List UInt8
  seq : Int
  db_gen : Int
  model : List UInt8
  op : AVal
  pk : Int
  actor_id : Int
  payload_json : List UInt8
  deriving Repr, DecidableEq

@[simp] def mvc_sync_make_syncdelta (__xal_var_channel : AVal) (__xal_var_seq : AVal) (__xal_var_db_45_gen : AVal) (__xal_var_model : AVal) (__xal_var_op : AVal) (__xal_var_pk : AVal) (__xal_var_actor_45_id : AVal) (__xal_var_payload_45_json : AVal) : AVal := (aGuardTy (aIsStr __xal_var_channel) __xal_var_channel (aGuard (aIn61 __xal_var_seq) (aGuard (aIn61 __xal_var_db_45_gen) (aGuardTy (aIsStr __xal_var_model) __xal_var_model (aGuardTy (aIsSym __xal_var_op) __xal_var_op (aGuard (aIn61 __xal_var_pk) (aGuard (aIn61 __xal_var_actor_45_id) (aGuardTy (aIsStr __xal_var_payload_45_json) __xal_var_payload_45_json (AVal.vec [AVal.sym "__struct_mvc.sync/syncdelta", __xal_var_channel, __xal_var_seq, __xal_var_db_45_gen, __xal_var_model, __xal_var_op, __xal_var_pk, __xal_var_actor_45_id, __xal_var_payload_45_json])))))))))
@[simp] def mvc_sync_syncdelta_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_mvc.sync/syncdelta", _, _, _, _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def mvc_sync_syncdelta_channel (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/syncdelta" 8) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def mvc_sync_syncdelta_with_channel (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/syncdelta" 8) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def mvc_sync_syncdelta_seq (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/syncdelta" 8) v) v (aRet61 (aVecRef v (AVal.int 2)))
@[simp] def mvc_sync_syncdelta_with_seq (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/syncdelta" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def mvc_sync_syncdelta_db_gen (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/syncdelta" 8) v) v (aRet61 (aVecRef v (AVal.int 3)))
@[simp] def mvc_sync_syncdelta_with_db_gen (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/syncdelta" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 3) nv))
@[simp] def mvc_sync_syncdelta_model (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/syncdelta" 8) v) v (let __xal_ret := (aVecRef v (AVal.int 4)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def mvc_sync_syncdelta_with_model (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/syncdelta" 8) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 4) nv))
@[simp] def mvc_sync_syncdelta_op (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/syncdelta" 8) v) v (let __xal_ret := (aVecRef v (AVal.int 5)); (aGuardTy (aIsSym __xal_ret) __xal_ret __xal_ret))
@[simp] def mvc_sync_syncdelta_with_op (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/syncdelta" 8) v) v (aGuardTy (aIsSym nv) nv (aVecSet v (AVal.int 5) nv))
@[simp] def mvc_sync_syncdelta_pk (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 6) | _ => aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/syncdelta" 8) v) v (aRet61 (aVecRef v (AVal.int 6)))
@[simp] def mvc_sync_syncdelta_with_pk (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/syncdelta" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 6) nv))
@[simp] def mvc_sync_syncdelta_actor_id (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 7) | _ => aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/syncdelta" 8) v) v (aRet61 (aVecRef v (AVal.int 7)))
@[simp] def mvc_sync_syncdelta_with_actor_id (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/syncdelta" 8) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 7) nv))
@[simp] def mvc_sync_syncdelta_payload_json (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 8) | _ => aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/syncdelta" 8) v) v (let __xal_ret := (aVecRef v (AVal.int 8)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def mvc_sync_syncdelta_with_payload_json (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/syncdelta" 8) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 8) nv))

inductive MvcSyncSyncwireevent where
  | mvc_sync_syncwiredelta (delta : MvcSyncSyncdelta) : MvcSyncSyncwireevent
  | mvc_sync_syncwireresync (channel : List UInt8) (min_gen : Int) (min_seq : Int) : MvcSyncSyncwireevent
  | mvc_sync_syncwirerevoked (reason : List UInt8) : MvcSyncSyncwireevent
  | mvc_sync_syncwirekeepalive : MvcSyncSyncwireevent
  | mvc_sync_syncwireinvalid (reason : List UInt8) : MvcSyncSyncwireevent
  deriving Repr, DecidableEq

inductive MvcSyncSyncstate where
  | mvc_sync_synclive : MvcSyncSyncstate
  | mvc_sync_syncneedsresync (target_gen : Int) (min_seq : Int) : MvcSyncSyncstate
  | mvc_sync_syncrevoked : MvcSyncSyncstate
  deriving Repr, DecidableEq

structure MvcSyncSynccursor where
  channel : List UInt8
  last_seq : Int
  db_gen : Int
  state : MvcSyncSyncstate
  deriving Repr, DecidableEq

@[simp] def mvc_sync_make_synccursor (__xal_var_channel : AVal) (__xal_var_last_45_seq : AVal) (__xal_var_db_45_gen : AVal) (__xal_var_state : AVal) : AVal := (aGuardTy (aIsStr __xal_var_channel) __xal_var_channel (aGuard (aIn61 __xal_var_last_45_seq) (aGuard (aIn61 __xal_var_db_45_gen) (aGuardTy ((fun __xal_v => aIsDataTag "__data_18:mvc.sync/syncstate:mvc.sync/synclive" __xal_v || aIsDataTag "__data_18:mvc.sync/syncstate:mvc.sync/syncneedsresync" __xal_v || aIsDataTag "__data_18:mvc.sync/syncstate:mvc.sync/syncrevoked" __xal_v) __xal_var_state) __xal_var_state (AVal.vec [AVal.sym "__struct_mvc.sync/synccursor", __xal_var_channel, __xal_var_last_45_seq, __xal_var_db_45_gen, __xal_var_state])))))
@[simp] def mvc_sync_synccursor_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_mvc.sync/synccursor", _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def mvc_sync_synccursor_channel (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/synccursor" 4) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def mvc_sync_synccursor_with_channel (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/synccursor" 4) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def mvc_sync_synccursor_last_seq (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/synccursor" 4) v) v (aRet61 (aVecRef v (AVal.int 2)))
@[simp] def mvc_sync_synccursor_with_last_seq (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/synccursor" 4) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def mvc_sync_synccursor_db_gen (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/synccursor" 4) v) v (aRet61 (aVecRef v (AVal.int 3)))
@[simp] def mvc_sync_synccursor_with_db_gen (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/synccursor" 4) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 3) nv))
@[simp] def mvc_sync_synccursor_state (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/synccursor" 4) v) v (let __xal_ret := (aVecRef v (AVal.int 4)); (aGuardTy ((fun __xal_v => aIsDataTag "__data_18:mvc.sync/syncstate:mvc.sync/synclive" __xal_v || aIsDataTag "__data_18:mvc.sync/syncstate:mvc.sync/syncneedsresync" __xal_v || aIsDataTag "__data_18:mvc.sync/syncstate:mvc.sync/syncrevoked" __xal_v) __xal_ret) __xal_ret __xal_ret))
@[simp] def mvc_sync_synccursor_with_state (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/synccursor" 4) v) v (aGuardTy ((fun __xal_v => aIsDataTag "__data_18:mvc.sync/syncstate:mvc.sync/synclive" __xal_v || aIsDataTag "__data_18:mvc.sync/syncstate:mvc.sync/syncneedsresync" __xal_v || aIsDataTag "__data_18:mvc.sync/syncstate:mvc.sync/syncrevoked" __xal_v) nv) nv (aVecSet v (AVal.int 4) nv))

/-- Alien type: Int -/
def mvc_sync_sync_max_seq : AVal :=
  (aRet61 (AVal.int 4503599627370495))

def mvc_sync_sync_max_seq_int : Int :=
  4503599627370495

@[simp] def mvc_sync_sync_max_seq_typed : Int :=
  4503599627370495

/-- Alien type: (g1 : Int) -> (s1 : Int) -> (g2 : Int) -> (s2 : Int) -> MvcSyncSyncstate -/
def mvc_sync_resync_max (__xal_var_g1 : AVal) (__xal_var_s1 : AVal) (__xal_var_g2 : AVal) (__xal_var_s2 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_g1) (aGuard (aIn61 __xal_var_s1) (aGuard (aIn61 __xal_var_g2) (aGuard (aIn61 __xal_var_s2) (let __xal_ret := (if aTruth (aFxGt __xal_var_g2 __xal_var_g1) then (let __xg1 := __xal_var_g2; let __xg2 := __xal_var_s2; (aGuard (aIn61 __xg1) (aGuard (aIn61 __xg2) (AVal.vec [AVal.err "__data_18:mvc.sync/syncstate:mvc.sync/syncneedsresync", __xg1, __xg2])))) else (if aTruth (aFxEq __xal_var_g2 __xal_var_g1) then (let __xg1 := __xal_var_g1; let __xg2 := (if aTruth (aFxGt __xal_var_s2 __xal_var_s1) then __xal_var_s2 else __xal_var_s1); (aGuard (aIn61 __xg1) (aGuard (aIn61 __xg2) (AVal.vec [AVal.err "__data_18:mvc.sync/syncstate:mvc.sync/syncneedsresync", __xg1, __xg2])))) else (let __xg1 := __xal_var_g1; let __xg2 := __xal_var_s1; (aGuard (aIn61 __xg1) (aGuard (aIn61 __xg2) (AVal.vec [AVal.err "__data_18:mvc.sync/syncstate:mvc.sync/syncneedsresync", __xg1, __xg2])))))); (aGuardTy ((fun __xal_v => aIsDataTag "__data_18:mvc.sync/syncstate:mvc.sync/synclive" __xal_v || aIsDataTag "__data_18:mvc.sync/syncstate:mvc.sync/syncneedsresync" __xal_v || aIsDataTag "__data_18:mvc.sync/syncstate:mvc.sync/syncrevoked" __xal_v) __xal_ret) __xal_ret __xal_ret))))))

@[simp] def mvc_sync_resync_max_typed (__xal_var_g1 : Int) (__xal_var_s1 : Int) (__xal_var_g2 : Int) (__xal_var_s2 : Int) : MvcSyncSyncstate :=
  (if _h : (aFxWrap __xal_var_g2) > (aFxWrap __xal_var_g1) then (MvcSyncSyncstate.mvc_sync_syncneedsresync __xal_var_g2 __xal_var_s2) else (if _h : (aFxWrap __xal_var_g2) = (aFxWrap __xal_var_g1) then (MvcSyncSyncstate.mvc_sync_syncneedsresync __xal_var_g1 (if _h : (aFxWrap __xal_var_s2) > (aFxWrap __xal_var_s1) then __xal_var_s2 else __xal_var_s1)) else (MvcSyncSyncstate.mvc_sync_syncneedsresync __xal_var_g1 __xal_var_s1)))

mutual
/-- Alien type: (msg : List UInt8) -> ResultResult a (List UInt8) -/
def mvc_sync_sync_err (fuel : Nat) (__xal_var_msg : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsStr __xal_var_msg) __xal_var_msg (let __xal_ret := (let __xal_var_r := (let __xg1 := __xal_var_msg; (AVal.vec [AVal.err "__data_13:result/result:result/err", __xg1])); (if aTruth (aFxLt (aLen __xal_var_msg) (AVal.int 0)) then (aAt (AVal.vec [__xal_var_r]) (AVal.int 0)) else (if aTruth (aFxLt (aLen __xal_var_msg) (AVal.int (-1))) then (mvc_sync_sync_err fuel __xal_var_msg) else __xal_var_r))); (aGuardTy ((fun __xal_v => aIsDataTag "__data_13:result/result:result/ok" __xal_v || aIsDataTag "__data_13:result/result:result/err" __xal_v) __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: (cur : MvcSyncSynccursor) -> (applied : Bool) -> AVal -/
def mvc_sync_cursor_ret (fuel : Nat) (__xal_var_cur : AVal) (__xal_var_applied : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/synccursor" 4) __xal_var_cur) __xal_var_cur (let __xal_ret := (let __xal_var_p := (aCons __xal_var_cur __xal_var_applied); (if aTruth (aFxLt (aLen (mvc_sync_synccursor_channel __xal_var_cur)) (AVal.int 0)) then (aAt (AVal.vec [__xal_var_p]) (AVal.int 0)) else (if aTruth (aFxLt (aLen (mvc_sync_synccursor_channel __xal_var_cur)) (AVal.int (-1))) then (mvc_sync_cursor_ret fuel __xal_var_cur __xal_var_applied) else __xal_var_p))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret)))

end

/-- Alien type: (cur : MvcSyncSynccursor) -> (st : MvcSyncSyncstate) -> AVal -/
def mvc_sync_cursor_with_state (fuel : Nat) (__xal_var_cur : AVal) (__xal_var_st : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/synccursor" 4) __xal_var_cur) __xal_var_cur (aGuardTy ((fun __xal_v => aIsDataTag "__data_18:mvc.sync/syncstate:mvc.sync/synclive" __xal_v || aIsDataTag "__data_18:mvc.sync/syncstate:mvc.sync/syncneedsresync" __xal_v || aIsDataTag "__data_18:mvc.sync/syncstate:mvc.sync/syncrevoked" __xal_v) __xal_var_st) __xal_var_st (let __xal_ret := (mvc_sync_cursor_ret fuel (mvc_sync_make_synccursor (mvc_sync_synccursor_channel __xal_var_cur) (mvc_sync_synccursor_last_seq __xal_var_cur) (mvc_sync_synccursor_db_gen __xal_var_cur) __xal_var_st) AVal.nil); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (cur : MvcSyncSynccursor) -> AVal -/
def mvc_sync_cursor_resync_if_live (fuel : Nat) (__xal_var_cur : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/synccursor" 4) __xal_var_cur) __xal_var_cur (let __xal_ret := (let __xal_m := (mvc_sync_synccursor_state __xal_var_cur); if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:mvc.sync/syncstate:mvc.sync/synclive")) (aUnmodelled "match:169-303-49-2940377981-3221884571-4144890129-2265819165" __xal_m)) then (mvc_sync_cursor_with_state fuel __xal_var_cur (let __xg1 := (mvc_sync_synccursor_db_gen __xal_var_cur); let __xg2 := (mvc_sync_synccursor_last_seq __xal_var_cur); (aGuard (aIn61 __xg1) (aGuard (aIn61 __xg2) (AVal.vec [AVal.err "__data_18:mvc.sync/syncstate:mvc.sync/syncneedsresync", __xg1, __xg2]))))) else (mvc_sync_cursor_ret fuel __xal_var_cur AVal.nil))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: (cur : MvcSyncSynccursor) -> (ev : MvcSyncSyncwireevent) -> AVal -/
def mvc_sync_sync_cursor_advance (fuel : Nat) (__xal_var_cur : AVal) (__xal_var_ev : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/synccursor" 4) __xal_var_cur) __xal_var_cur (aGuardTy ((fun __xal_v => aIsDataTag "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwiredelta" __xal_v || aIsDataTag "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwireresync" __xal_v || aIsDataTag "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwirerevoked" __xal_v || aIsDataTag "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwirekeepalive" __xal_v || aIsDataTag "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwireinvalid" __xal_v) __xal_var_ev) __xal_var_ev (let __xal_ret := ((fun __xal_var_ch __xal_var_ls __xal_var_dg __xal_var_st => (let __xal_m := __xal_var_ev; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwirekeepalive")) (aUnmodelled "match:182-49-5389-2470764000-3648693586-4158560648-915470336" __xal_m)) then (mvc_sync_cursor_ret fuel __xal_var_cur AVal.nil) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 2)))) (aPatDataTag __xal_m "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwirerevoked")) (aUnmodelled "match:180-123-4965-3362868177-736659427-1567763913-4176808289" __xal_m)) then (mvc_sync_cursor_with_state fuel __xal_var_cur ((AVal.vec [AVal.err "__data_18:mvc.sync/syncstate:mvc.sync/syncrevoked"]))) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 2)))) (aPatDataTag __xal_m "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwireinvalid")) (aUnmodelled "match:180-51-4614-3335642190-211317416-3907291734-1918498990" __xal_m)) then (mvc_sync_cursor_resync_if_live fuel __xal_var_cur) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 4)))) (aPatDataTag __xal_m "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwireresync")) (aUnmodelled "match:179-2025-2287-3692000195-3185892405-3852551147-3382384899" __xal_m)) then (let __xal_var_rch := (aVecRef __xal_m (AVal.int 1)); (let __xal_var_mg := (aVecRef __xal_m (AVal.int 2)); (let __xal_var_ms := (aVecRef __xal_m (AVal.int 3)); (if aTruth (aNot (aEqual __xal_var_rch __xal_var_ch)) then (mvc_sync_cursor_ret fuel __xal_var_cur AVal.nil) else (if aTruth (let __xal_or := (aFxLt __xal_var_mg (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_mg mvc_sync_sync_max_seq); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_ms (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_ms mvc_sync_sync_max_seq)))) then (mvc_sync_cursor_resync_if_live fuel __xal_var_cur) else (let __xal_m := __xal_var_st; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:mvc.sync/syncstate:mvc.sync/syncrevoked")) (aUnmodelled "match:172-49-940-2301805509-2572677755-1079019667-2882283613" __xal_m)) then (mvc_sync_cursor_ret fuel __xal_var_cur AVal.nil) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:mvc.sync/syncstate:mvc.sync/synclive")) (aUnmodelled "match:169-121-532-64206282-2724966776-3777205798-926009546" __xal_m)) then (mvc_sync_cursor_with_state fuel __xal_var_cur (mvc_sync_resync_max __xal_var_dg __xal_var_ls __xal_var_mg __xal_var_ms)) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 3)))) (aPatDataTag __xal_m "__data_18:mvc.sync/syncstate:mvc.sync/syncneedsresync")) (aUnmodelled "match:176-229-8-3591597863-1298682625-3429609471-2088940647" __xal_m)) then (let __xal_var_tg := (aVecRef __xal_m (AVal.int 1)); (let __xal_var_ts := (aVecRef __xal_m (AVal.int 2)); (mvc_sync_cursor_with_state fuel __xal_var_cur (mvc_sync_resync_max __xal_var_tg __xal_var_ts __xal_var_mg __xal_var_ms)))) else AVal.nil))))))))) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 2)))) (aPatDataTag __xal_m "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwiredelta")) (aUnmodelled "match:178-1982-8-2390894493-1542293519-2960078581-113794221" __xal_m)) then (let __xal_var_d := (aVecRef __xal_m (AVal.int 1)); (if aTruth (aNot (aEqual (mvc_sync_syncdelta_channel __xal_var_d) __xal_var_ch)) then (mvc_sync_cursor_ret fuel __xal_var_cur AVal.nil) else (let __xal_m := __xal_var_st; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:mvc.sync/syncstate:mvc.sync/synclive")) (aUnmodelled "match:169-1381-49-3187209312-3100045886-3230497176-4152621760" __xal_m)) then ((fun __xal_var_eg __xal_var_es => (if aTruth (aFxLt __xal_var_eg __xal_var_dg) then (mvc_sync_cursor_with_state fuel __xal_var_cur (let __xg1 := __xal_var_dg; let __xg2 := __xal_var_ls; (aGuard (aIn61 __xg1) (aGuard (aIn61 __xg2) (AVal.vec [AVal.err "__data_18:mvc.sync/syncstate:mvc.sync/syncneedsresync", __xg1, __xg2]))))) else (if aTruth (aFxGt __xal_var_eg __xal_var_dg) then (mvc_sync_cursor_with_state fuel __xal_var_cur (let __xg1 := __xal_var_eg; let __xg2 := __xal_var_es; (aGuard (aIn61 __xg1) (aGuard (aIn61 __xg2) (AVal.vec [AVal.err "__data_18:mvc.sync/syncstate:mvc.sync/syncneedsresync", __xg1, __xg2]))))) else (if aTruth (aFxLe __xal_var_es __xal_var_ls) then (mvc_sync_cursor_ret fuel __xal_var_cur AVal.nil) else (if aTruth (if aTruth (aFxLt __xal_var_ls mvc_sync_sync_max_seq) then (aFxEq __xal_var_es (aFxAdd __xal_var_ls (AVal.int 1))) else AVal.nil) then (mvc_sync_cursor_ret fuel (mvc_sync_make_synccursor __xal_var_ch __xal_var_es __xal_var_dg ((AVal.vec [AVal.err "__data_18:mvc.sync/syncstate:mvc.sync/synclive"]))) aTrue) else (mvc_sync_cursor_with_state fuel __xal_var_cur (let __xg1 := __xal_var_dg; let __xg2 := __xal_var_es; (aGuard (aIn61 __xg1) (aGuard (aIn61 __xg2) (AVal.vec [AVal.err "__data_18:mvc.sync/syncstate:mvc.sync/syncneedsresync", __xg1, __xg2])))))))))) (mvc_sync_syncdelta_db_gen __xal_var_d) (mvc_sync_syncdelta_seq __xal_var_d)) else (mvc_sync_cursor_ret fuel __xal_var_cur AVal.nil))))) else AVal.nil))))))) (mvc_sync_synccursor_channel __xal_var_cur) (mvc_sync_synccursor_last_seq __xal_var_cur) (mvc_sync_synccursor_db_gen __xal_var_cur) (mvc_sync_synccursor_state __xal_var_cur)); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (cur : MvcSyncSynccursor) -> (snap_channel : List UInt8) -> (db_gen : Int) -> (snap_seq : Int) -> ResultResult MvcSyncSynccursor (List UInt8) -/
def mvc_sync_sync_cursor_apply_snapshot (fuel : Nat) (__xal_var_cur : AVal) (__xal_var_snap_45_channel : AVal) (__xal_var_db_45_gen : AVal) (__xal_var_snap_45_seq : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/synccursor" 4) __xal_var_cur) __xal_var_cur (aGuardTy (aIsStr __xal_var_snap_45_channel) __xal_var_snap_45_channel (aGuard (aIn61 __xal_var_db_45_gen) (aGuard (aIn61 __xal_var_snap_45_seq) (let __xal_ret := ((fun __xal_var_ch __xal_var_ls __xal_var_dg __xal_var_st => (if aTruth (aNot (aEqual __xal_var_snap_45_channel __xal_var_ch)) then (mvc_sync_sync_err fuel (AVal.str ([115, 121, 110, 99, 45, 115, 110, 97, 112, 115, 104, 111, 116, 58, 32, 99, 104, 97, 110, 110, 101, 108, 32, 109, 105, 115, 109, 97, 116, 99, 104] : List UInt8))) else (if aTruth (let __xal_or := (aFxLt __xal_var_db_45_gen (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_db_45_gen mvc_sync_sync_max_seq); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_snap_45_seq (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_snap_45_seq mvc_sync_sync_max_seq)))) then (mvc_sync_sync_err fuel (AVal.str ([115, 121, 110, 99, 45, 115, 110, 97, 112, 115, 104, 111, 116, 58, 32, 103, 101, 110, 101, 114, 97, 116, 105, 111, 110, 32, 111, 114, 32, 115, 101, 113, 117, 101, 110, 99, 101, 32, 111, 117, 116, 32, 111, 102, 32, 98, 111, 117, 110, 100, 115] : List UInt8))) else (let __xal_m := __xal_var_st; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:mvc.sync/syncstate:mvc.sync/syncrevoked")) (aUnmodelled "match:172-357-2133-3872744219-750513505-798148687-112176411" __xal_m)) then (mvc_sync_sync_err fuel (AVal.str ([115, 121, 110, 99, 45, 115, 110, 97, 112, 115, 104, 111, 116, 58, 32, 99, 117, 114, 115, 111, 114, 32, 114, 101, 118, 111, 107, 101, 100, 59, 32, 101, 120, 112, 108, 105, 99, 105, 116, 32, 114, 101, 97, 117, 116, 104, 111, 114, 105, 122, 97, 116, 105, 111, 110, 32, 114, 101, 113, 117, 105, 114, 101, 100] : List UInt8))) else (let __xal_var_tg := (let __xal_m := __xal_var_st; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 3)))) (aPatDataTag __xal_m "__data_18:mvc.sync/syncstate:mvc.sync/syncneedsresync")) (aUnmodelled "match:176-64-12-2346129845-2260133607-2929862403-227881469" __xal_m)) then (let __xal_var_g := (aVecRef __xal_m (AVal.int 1)); __xal_var_g) else __xal_var_dg)); (let __xal_var_ts := (let __xal_m := __xal_var_st; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 3)))) (aPatDataTag __xal_m "__data_18:mvc.sync/syncstate:mvc.sync/syncneedsresync")) (aUnmodelled "match:176-64-12-3693560176-3621753218-2715081816-695935952" __xal_m)) then (let __xal_var_s := (aVecRef __xal_m (AVal.int 2)); __xal_var_s) else __xal_var_ls)); (let __xal_var_req_45_gen := (if aTruth (aFxGt __xal_var_tg __xal_var_dg) then __xal_var_tg else __xal_var_dg); (let __xal_var_eff_45_floor := (if aTruth (aFxEq __xal_var_req_45_gen __xal_var_dg) then (if aTruth (aFxGt __xal_var_ls __xal_var_ts) then __xal_var_ls else __xal_var_ts) else __xal_var_ts); (if aTruth (aFxLt __xal_var_db_45_gen __xal_var_req_45_gen) then (mvc_sync_sync_err fuel (AVal.str ([115, 121, 110, 99, 45, 115, 110, 97, 112, 115, 104, 111, 116, 58, 32, 115, 116, 97, 108, 101, 32, 103, 101, 110, 101, 114, 97, 116, 105, 111, 110] : List UInt8))) else (if aTruth (if aTruth (aFxEq __xal_var_db_45_gen __xal_var_req_45_gen) then (aFxLt __xal_var_snap_45_seq __xal_var_eff_45_floor) else AVal.nil) then (mvc_sync_sync_err fuel (AVal.str ([115, 121, 110, 99, 45, 115, 110, 97, 112, 115, 104, 111, 116, 58, 32, 115, 116, 97, 108, 101, 32, 115, 101, 113, 117, 101, 110, 99, 101, 32, 98, 101, 108, 111, 119, 32, 102, 108, 111, 111, 114] : List UInt8))) else (let __xg1 := (mvc_sync_make_synccursor __xal_var_ch __xal_var_snap_45_seq __xal_var_db_45_gen ((AVal.vec [AVal.err "__data_18:mvc.sync/syncstate:mvc.sync/synclive"]))); (AVal.vec [AVal.err "__data_13:result/result:result/ok", __xg1]))))))))))))) (mvc_sync_synccursor_channel __xal_var_cur) (mvc_sync_synccursor_last_seq __xal_var_cur) (mvc_sync_synccursor_db_gen __xal_var_cur) (mvc_sync_synccursor_state __xal_var_cur)); (aGuardTy ((fun __xal_v => aIsDataTag "__data_13:result/result:result/ok" __xal_v || aIsDataTag "__data_13:result/result:result/err" __xal_v) __xal_ret) __xal_ret __xal_ret))))))

/-- Alien type: (cur : MvcSyncSynccursor) -> (snap_channel : List UInt8) -> (db_gen : Int) -> (snap_seq : Int) -> ResultResult MvcSyncSynccursor (List UInt8) -/
def mvc_sync_sync_cursor_reauthorize (fuel : Nat) (__xal_var_cur : AVal) (__xal_var_snap_45_channel : AVal) (__xal_var_db_45_gen : AVal) (__xal_var_snap_45_seq : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_mvc.sync/synccursor" 4) __xal_var_cur) __xal_var_cur (aGuardTy (aIsStr __xal_var_snap_45_channel) __xal_var_snap_45_channel (aGuard (aIn61 __xal_var_db_45_gen) (aGuard (aIn61 __xal_var_snap_45_seq) (let __xal_ret := ((fun __xal_var_ch __xal_var_ls __xal_var_dg __xal_var_st => (if aTruth (aNot (let __xal_m := __xal_var_st; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:mvc.sync/syncstate:mvc.sync/syncrevoked")) (aUnmodelled "match:172-5-8-879016408-64458950-2438926278-2749749648" __xal_m)) then aTrue else AVal.nil))) then (mvc_sync_sync_err fuel (AVal.str ([115, 121, 110, 99, 45, 114, 101, 97, 117, 116, 104, 58, 32, 99, 117, 114, 115, 111, 114, 32, 105, 115, 32, 110, 111, 116, 32, 114, 101, 118, 111, 107, 101, 100] : List UInt8))) else (if aTruth (aNot (aEqual __xal_var_snap_45_channel __xal_var_ch)) then (mvc_sync_sync_err fuel (AVal.str ([115, 121, 110, 99, 45, 114, 101, 97, 117, 116, 104, 58, 32, 99, 104, 97, 110, 110, 101, 108, 32, 109, 105, 115, 109, 97, 116, 99, 104] : List UInt8))) else (if aTruth (let __xal_or := (aFxLt __xal_var_db_45_gen (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_db_45_gen mvc_sync_sync_max_seq); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_snap_45_seq (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_snap_45_seq mvc_sync_sync_max_seq)))) then (mvc_sync_sync_err fuel (AVal.str ([115, 121, 110, 99, 45, 114, 101, 97, 117, 116, 104, 58, 32, 98, 111, 117, 110, 100, 115, 32, 101, 114, 114, 111, 114] : List UInt8))) else (if aTruth (aFxLt __xal_var_db_45_gen __xal_var_dg) then (mvc_sync_sync_err fuel (AVal.str ([115, 121, 110, 99, 45, 114, 101, 97, 117, 116, 104, 58, 32, 103, 101, 110, 101, 114, 97, 116, 105, 111, 110, 32, 114, 101, 103, 114, 101, 115, 115, 105, 111, 110] : List UInt8))) else (if aTruth (if aTruth (aFxEq __xal_var_db_45_gen __xal_var_dg) then (aFxLt __xal_var_snap_45_seq __xal_var_ls) else AVal.nil) then (mvc_sync_sync_err fuel (AVal.str ([115, 121, 110, 99, 45, 114, 101, 97, 117, 116, 104, 58, 32, 115, 101, 113, 117, 101, 110, 99, 101, 32, 114, 101, 103, 114, 101, 115, 115, 105, 111, 110] : List UInt8))) else (let __xg1 := (mvc_sync_make_synccursor __xal_var_ch __xal_var_snap_45_seq __xal_var_db_45_gen ((AVal.vec [AVal.err "__data_18:mvc.sync/syncstate:mvc.sync/synclive"]))); (AVal.vec [AVal.err "__data_13:result/result:result/ok", __xg1])))))))) (mvc_sync_synccursor_channel __xal_var_cur) (mvc_sync_synccursor_last_seq __xal_var_cur) (mvc_sync_synccursor_db_gen __xal_var_cur) (mvc_sync_synccursor_state __xal_var_cur)); (aGuardTy ((fun __xal_v => aIsDataTag "__data_13:result/result:result/ok" __xal_v || aIsDataTag "__data_13:result/result:result/err" __xal_v) __xal_ret) __xal_ret __xal_ret))))))

namespace AlienNative

def mvc_sync_sync_max_seq : _root_.Int64 :=
  (_root_.Int64.ofInt ((4503599627370495 : _root_.Int)))

theorem mvc_sync_sync_max_seq_aval_bridge :
    _root_.SyncCursorProofs.mvc_sync_sync_max_seq = _root_.AlienTypedPrelude.aOfI64 (mvc_sync_sync_max_seq) := by
  have __xal_he0 : (_root_.Int64.ofInt 4503599627370495).toInt = 4503599627370495 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl0 : _root_.AlienPrelude.AVal.int 4503599627370495 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 4503599627370495) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he0]
  have __xal_hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 4503599627370495) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals try simp only [_root_.SyncCursorProofs.mvc_sync_sync_max_seq, mvc_sync_sync_max_seq, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.alien_aBool_or_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_false, _root_.AlienTypedPrelude.aBool_true, _root_.AlienTypedPrelude.aOfBool_false, _root_.AlienTypedPrelude.aOfBool_true, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r]
  all_goals try simp only [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.SyncCursorProofs.mvc_sync_sync_max_seq, mvc_sync_sync_max_seq, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.alien_aBool_or_ite, _root_.AlienTypedPrelude.aBool_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self]
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)

-- [alien-lean --typed] omitted SyncCursorProofs.AlienNative.mvc_sync_resync_max: unsupported parameter or return type
-- [alien-lean --typed] omitted SyncCursorProofs.AlienNative.mvc_sync_sync_err: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted SyncCursorProofs.AlienNative.mvc_sync_cursor_ret: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted SyncCursorProofs.AlienNative.mvc_sync_cursor_with_state: unsupported parameter or return type
-- [alien-lean --typed] omitted SyncCursorProofs.AlienNative.mvc_sync_cursor_resync_if_live: unsupported parameter or return type
-- [alien-lean --typed] omitted SyncCursorProofs.AlienNative.mvc_sync_sync_cursor_advance: unsupported parameter or return type
-- [alien-lean --typed] omitted SyncCursorProofs.AlienNative.mvc_sync_sync_cursor_apply_snapshot: unsupported parameter or return type
-- [alien-lean --typed] omitted SyncCursorProofs.AlienNative.mvc_sync_sync_cursor_reauthorize: unsupported parameter or return type
end AlienNative

end SyncCursorProofs
-- END EXTRACTED BOUND

namespace SyncCursorProofs

open AlienPrelude AlienTypedPrelude
set_option linter.unusedSimpArgs false
set_option linter.unusedSectionVars false

-- BEGIN DEFINITIONS
abbrev State := MvcSyncSyncstate
abbrev Event := MvcSyncSyncwireevent
abbrev Cursor := MvcSyncSynccursor

/-- Runtime value of a cursor state, tag for tag as the compiler lays out `mvc.sync/SyncState`. -/
def ofState : State -> AVal
  | .mvc_sync_synclive => .vec [.err "__data_18:mvc.sync/syncstate:mvc.sync/synclive"]
  | .mvc_sync_syncneedsresync g s => .vec [.err "__data_18:mvc.sync/syncstate:mvc.sync/syncneedsresync", .int g,
      .int s]
  | .mvc_sync_syncrevoked => .vec [.err "__data_18:mvc.sync/syncstate:mvc.sync/syncrevoked"]

/-- Runtime value of a delta record. -/
def ofDelta (d : MvcSyncSyncdelta) : AVal :=
  .vec [.sym "__struct_mvc.sync/syncdelta", .str d.channel, .int d.seq, .int d.db_gen, .str d.model, d.op, .int d.pk,
    .int d.actor_id, .str d.payload_json]

/-- Runtime value of a parsed wire event. -/
def ofEvent : Event -> AVal
  | .mvc_sync_syncwiredelta d => .vec [.err "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwiredelta", ofDelta d]
  | .mvc_sync_syncwireresync ch g s =>
    .vec [.err "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwireresync", .str ch, .int g, .int s]
  | .mvc_sync_syncwirerevoked r => .vec [.err "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwirerevoked", .str r]
  | .mvc_sync_syncwirekeepalive => .vec [.err "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwirekeepalive"]
  | .mvc_sync_syncwireinvalid r => .vec [.err "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwireinvalid", .str r]

/-- Runtime value of a cursor. -/
def ofCursor (c : Cursor) : AVal :=
  .vec [.sym "__struct_mvc.sync/synccursor", .str c.channel, .int c.last_seq, .int c.db_gen, ofState c.state]

/-- The numbers a state, cursor or event carries are fixnums. -/
def fixState : State -> Prop
  | .mvc_sync_syncneedsresync g s => alienInFix61 g /\ alienInFix61 s
  | _ => True
def fixCursor (c : Cursor) : Prop := alienInFix61 c.last_seq /\ alienInFix61 c.db_gen /\ fixState c.state
def fixEvent : Event -> Prop
  | .mvc_sync_syncwiredelta d => alienInFix61 d.seq /\ alienInFix61 d.db_gen
  | .mvc_sync_syncwireresync _ g s => alienInFix61 g /\ alienInFix61 s
  | _ => True

/-- Positions are ordered by generation, then by sequence number. -/
def atLeast (g s g0 s0 : Int) : Prop := g0 < g \/ (g = g0 /\ s0 <= s)

/-- What both snapshot entry points require of the snapshot itself. -/
def snapshotFits (c : Cursor) (ch : List UInt8) (g s : Int) : Prop :=
  ch = c.channel /\ 1 <= g /\ g <= 4503599627370495 /\ 0 <= s /\ s <= 4503599627370495

/-- An accepted snapshot: the cursor goes live at exactly that position. -/
def accepted (c : Cursor) (g s : Int) : AVal :=
  .vec [.err "__data_13:result/result:result/ok", ofCursor (.mk c.channel s g .mvc_sync_synclive)]

/-- A refusal carries a message. -/
def refusal (r : AVal) : Prop := Exists fun m => r = .vec [.err "__data_13:result/result:result/err", .str m]

/-- The oldest position a snapshot must reach for this cursor: its own, or its pending target if that is newer. -/
def floorOf (c : Cursor) (g s : Int) : Prop :=
  atLeast g s c.db_gen c.last_seq /\
    match c.state with | .mvc_sync_syncneedsresync tg ts => atLeast g s tg ts | _ => True

/-- After a frame the client cannot trust, a live cursor asks for a snapshot no older than its position. A cursor that
    already waits for one, or that is revoked, is left as it is. -/
def distrust (c : Cursor) : Cursor :=
  .mk c.channel c.last_seq c.db_gen (match c.state with
    | .mvc_sync_synclive => .mvc_sync_syncneedsresync c.db_gen c.last_seq | s => s)

/-- Events that do not concern this cursor: a keepalive, anything for another channel, and a delta that arrives while
    the cursor is not live. -/
def unrelated (c : Cursor) : Event -> Prop
  | .mvc_sync_syncwirekeepalive => True
  | .mvc_sync_syncwireresync ch _ _ => Not (ch = c.channel)
  | .mvc_sync_syncwiredelta d => Not (d.channel = c.channel) \/ Not (c.state = .mvc_sync_synclive)
  | _ => False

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
private theorem fxEq_int {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b) :
    aFxEq (.int a) (.int b) = aBool (decide (a = b)) := by
  simp only [aFxEq, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb, Bool.and_self, ite_true]
private theorem fxAdd_int {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b) (hs : alienInFix61 (a + b)) :
    aFxAdd (.int a) (.int b) = .int (a + b) := by
  simp only [aFxAdd, aFxAddInt, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb, Bool.and_self, ite_true,
    alien_fxWrap_of_bounds ha, alien_fxWrap_of_bounds hb, alien_fxWrap_of_bounds hs]

private theorem not_bool (b : Bool) : aNot (aBool b) = aBool (!b) := by cases b <;> rfl
private theorem truth_and (a b : Bool) : (if a = true then aBool b else AVal.nil) = aBool (a && b) := by
  cases a <;> rfl
private theorem or_let (a b : Bool) : (if a = true then aBool a else aBool b) = aBool (a || b) := by
  cases a <;> rfl

/-- A tag test on a tagged value compares the tags. -/
private theorem dataTag_vec [AValModel] {t u : String} {r : List AVal} (h : aIsDataTagStr t = true) :
    aIsDataTag u (.vec (.err t :: r)) = decide (t = u) := by simp only [aIsDataTag, h, ite_true]

/-- A constructor pattern on a tagged value compares the field count and the tag. -/
private theorem arm_vec [AValModel] {t u : String} {r : List AVal} {n : Int} {w : AVal} (h : aIsDataTagStr t = true) :
    aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP (.vec (.err t :: r)))))
      (some (decide (aVecLen (.vec (.err t :: r)) = AVal.int n)))) (aPatDataTag (.vec (.err t :: r)) u)) w) =
    (decide ((r.length : Int) + 1 = n) && decide (t = u)) := by
  have e : aVecLen (.vec (.err t :: r)) = AVal.int ((r.length : Int) + 1) := by simp [aVecLen]
  rw [e]
  have d : aPatDataTag (.vec (.err t :: r)) u = some (decide (t = u)) := by simp only [aPatDataTag, h, ite_true]
  rw [d]
  by_cases hn : (r.length : Int) + 1 = n <;> by_cases ht : t = u <;> simp [hn, ht]

private def stTag : State -> String
  | .mvc_sync_synclive => "__data_18:mvc.sync/syncstate:mvc.sync/synclive"
  | .mvc_sync_syncneedsresync _ _ => "__data_18:mvc.sync/syncstate:mvc.sync/syncneedsresync"
  | .mvc_sync_syncrevoked => "__data_18:mvc.sync/syncstate:mvc.sync/syncrevoked"
private def stLen : State -> Int
  | .mvc_sync_syncneedsresync _ _ => 3
  | _ => 1
private def evTag : Event -> String
  | .mvc_sync_syncwiredelta _ => "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwiredelta"
  | .mvc_sync_syncwireresync _ _ _ => "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwireresync"
  | .mvc_sync_syncwirerevoked _ => "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwirerevoked"
  | .mvc_sync_syncwirekeepalive => "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwirekeepalive"
  | .mvc_sync_syncwireinvalid _ => "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwireinvalid"
private def evLen : Event -> Int
  | .mvc_sync_syncwireresync _ _ _ => 4
  | .mvc_sync_syncwirekeepalive => 1
  | _ => 2

private theorem st_isTag (s : State) : aIsDataTagStr (stTag s) = true := by cases s <;> simp only [stTag] <;> decide
private theorem ev_isTag (e : Event) : aIsDataTagStr (evTag e) = true := by cases e <;> simp only [evTag] <;> decide

variable [AValModel]

private theorem st_arm (s : State) (u : String) (n : Int) (w : AVal) :
    aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP (ofState s))))
      (some (decide (aVecLen (ofState s) = AVal.int n)))) (aPatDataTag (ofState s) u)) w) =
    (decide (stLen s = n) && decide (stTag s = u)) := by
  cases s
  . exact arm_vec (st_isTag .mvc_sync_synclive)
  . exact arm_vec (st_isTag (.mvc_sync_syncneedsresync 0 0))
  . exact arm_vec (st_isTag .mvc_sync_syncrevoked)
private theorem ev_arm (e : Event) (u : String) (n : Int) (w : AVal) :
    aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP (ofEvent e))))
      (some (decide (aVecLen (ofEvent e) = AVal.int n)))) (aPatDataTag (ofEvent e) u)) w) =
    (decide (evLen e = n) && decide (evTag e = u)) := by
  cases e with
  | mvc_sync_syncwiredelta d => exact arm_vec (ev_isTag (.mvc_sync_syncwiredelta d))
  | mvc_sync_syncwireresync c g s => exact arm_vec (ev_isTag (.mvc_sync_syncwireresync c g s))
  | mvc_sync_syncwirerevoked r => exact arm_vec (ev_isTag (.mvc_sync_syncwirerevoked r))
  | mvc_sync_syncwirekeepalive => exact arm_vec (ev_isTag .mvc_sync_syncwirekeepalive)
  | mvc_sync_syncwireinvalid r => exact arm_vec (ev_isTag (.mvc_sync_syncwireinvalid r))
private theorem st_err (s : State) : aIsErr (ofState s) = false := by cases s <;> rfl
private theorem ev_err (e : Event) : aIsErr (ofEvent e) = false := by cases e <;> rfl

private theorem st_ty (s : State) :
    (aIsDataTag "__data_18:mvc.sync/syncstate:mvc.sync/synclive" (ofState s) ||
      aIsDataTag "__data_18:mvc.sync/syncstate:mvc.sync/syncneedsresync" (ofState s) ||
      aIsDataTag "__data_18:mvc.sync/syncstate:mvc.sync/syncrevoked" (ofState s)) = true := by
  have h : forall u, aIsDataTag u (ofState s) = decide (stTag s = u) := fun u => by
    have k := st_isTag s
    cases s <;> exact dataTag_vec k
  rw [h, h, h]; cases s <;> simp [stTag]
private theorem ev_ty (e : Event) :
    (aIsDataTag "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwiredelta" (ofEvent e) ||
      aIsDataTag "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwireresync" (ofEvent e) ||
      aIsDataTag "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwirerevoked" (ofEvent e) ||
      aIsDataTag "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwirekeepalive" (ofEvent e) ||
      aIsDataTag "__data_22:mvc.sync/syncwireevent:mvc.sync/syncwireinvalid" (ofEvent e)) = true := by
  have h : forall u, aIsDataTag u (ofEvent e) = decide (evTag e = u) := fun u => by
    have k := ev_isTag e
    cases e <;> exact dataTag_vec k
  rw [h, h, h, h, h]; cases e <;> simp [evTag]

private theorem guard_t (x v : AVal) : aGuardTy true x v = v := by simp only [aGuardTy, ite_true]
private theorem cur_box (c : Cursor) : aIsBoxedStruct "__struct_mvc.sync/synccursor" 4 (ofCursor c) = true := by
  simp [ofCursor, aIsBoxedStruct]
private theorem f_ch (c : Cursor) : mvc_sync_synccursor_channel (ofCursor c) = .str c.channel := rfl
private theorem f_ls (c : Cursor) (h : fixCursor c) : mvc_sync_synccursor_last_seq (ofCursor c) = .int c.last_seq :=
  alien_ret61_of_bounds h.1
private theorem f_dg (c : Cursor) (h : fixCursor c) : mvc_sync_synccursor_db_gen (ofCursor c) = .int c.db_gen :=
  alien_ret61_of_bounds h.2.1
private theorem f_st (c : Cursor) : mvc_sync_synccursor_state (ofCursor c) = ofState c.state := by
  have v : aVecRef (ofCursor c) (.int 4) = ofState c.state := by unfold ofCursor; cases c.state <;> rfl
  have e : mvc_sync_synccursor_state (ofCursor c) =
      aGuardTy (aIsBoxedStruct "__struct_mvc.sync/synccursor" 4 (ofCursor c)) (ofCursor c)
        (aGuardTy (aIsDataTag "__data_18:mvc.sync/syncstate:mvc.sync/synclive" (aVecRef (ofCursor c) (.int 4)) ||
          aIsDataTag "__data_18:mvc.sync/syncstate:mvc.sync/syncneedsresync" (aVecRef (ofCursor c) (.int 4)) ||
          aIsDataTag "__data_18:mvc.sync/syncstate:mvc.sync/syncrevoked" (aVecRef (ofCursor c) (.int 4)))
          (aVecRef (ofCursor c) (.int 4)) (aVecRef (ofCursor c) (.int 4))) := rfl
  rw [e, v, cur_box, st_ty, guard_t, guard_t]

private theorem str_guard (s : List UInt8) (x v : AVal) : aGuardTy (aIsStr (.str s)) x v = v := by
  simp only [aGuardTy, aIsStr, ite_true]
private theorem pair_guard (a b x v : AVal) : aGuardTy (aIsPair (.pair a b)) x v = v := by
  simp only [aGuardTy, aIsPair, ite_true]
private theorem str_equal (a b : List UInt8) : aEqual (.str a) (.str b) = aBool (decide (a = b)) := by
  simp [aEqual, aHasNaN, aHasDataTagIntCmp, aValEq]
private theorem max_seq : mvc_sync_sync_max_seq = .int 4503599627370495 := by decide
private theorem str_len (s : List UInt8) : aLen (.str s) = .int (s.length : Int) := by
  simp only [aLen, Int.ofNat_eq_natCast]

private theorem mk_cur (ch : List UInt8) (l d : Int) (s : State) (hl : alienInFix61 l) (hd : alienInFix61 d) :
    mvc_sync_make_synccursor (.str ch) (.int l) (.int d) (ofState s) = ofCursor (.mk ch l d s) := by
  unfold mvc_sync_make_synccursor
  simp only [str_guard, aGuard, alien_in61_of_bounds hl, alien_in61_of_bounds hd, ite_true, st_ty, guard_t]
  rfl
private theorem mk_need (g s : Int) (hg : alienInFix61 g) (hs : alienInFix61 s) :
    aGuard (aIn61 (.int g)) (aGuard (aIn61 (.int s))
      (.vec [.err "__data_18:mvc.sync/syncstate:mvc.sync/syncneedsresync", .int g, .int s])) =
    ofState (.mvc_sync_syncneedsresync g s) := by
  simp only [aGuard, alien_in61_of_bounds hg, alien_in61_of_bounds hs, ite_true]; rfl

/-- The return builder is the plain pair. It needs one step of fuel and a channel shorter than 2^60 bytes. -/
private theorem ret_eval (f : Nat) (c : Cursor) (b : AVal) (hc : c.channel.length < 1152921504606846976) :
    mvc_sync_cursor_ret (f + 1) (ofCursor c) b = .pair (ofCursor c) b := by
  have fn := fix_nat hc
  have m1 : alienInFix61 (-1 : Int) := by unfold alienInFix61 aFxHalf; omega
  have n0 : decide (((c.channel.length : Nat) : Int) < 0) = false := by simp
  have n1 : decide (((c.channel.length : Nat) : Int) < -1) = false := by simp
  unfold mvc_sync_cursor_ret
  simp only [cur_box, guard_t, f_ch, str_len, fxLt_int fn fix_zero, fxLt_int fn m1, aTruth_aBool, n0, n1,
    Bool.false_eq_true, ite_false, aCons, pair_guard]

/-- Every refusal is an error value. -/
private theorem err_eval (f : Nat) (m : List UInt8) (hm : m.length < 1152921504606846976) :
    mvc_sync_sync_err (f + 1) (.str m) = .vec [.err "__data_13:result/result:result/err", .str m] := by
  have fn := fix_nat hm
  have m1 : alienInFix61 (-1 : Int) := by unfold alienInFix61 aFxHalf; omega
  have n0 : decide (((m.length : Nat) : Int) < 0) = false := by simp
  have n1 : decide (((m.length : Nat) : Int) < -1) = false := by simp
  have t : aIsDataTagStr "__data_13:result/result:result/err" = true := by decide
  have g : (aIsDataTag "__data_13:result/result:result/ok" (.vec [.err "__data_13:result/result:result/err",
      .str m]) ||
      aIsDataTag "__data_13:result/result:result/err" (.vec [.err "__data_13:result/result:result/err",
          .str m])) = true := by
    rw [dataTag_vec t, dataTag_vec t]; simp
  unfold mvc_sync_sync_err
  simp only [str_guard, str_len, fxLt_int fn fix_zero, fxLt_int fn m1, aTruth_aBool, n0, n1,
    Bool.false_eq_true, ite_false, g, guard_t]

private theorem with_state (f : Nat) (c : Cursor) (s : State) (h : fixCursor c)
    (hc : c.channel.length < 1152921504606846976) :
    mvc_sync_cursor_with_state (f + 1) (ofCursor c) (ofState s) =
      .pair (ofCursor (.mk c.channel c.last_seq c.db_gen s)) .nil := by
  unfold mvc_sync_cursor_with_state
  simp only [cur_box, st_ty, guard_t, f_ch, f_ls c h, f_dg c h, mk_cur _ _ _ s h.1 h.2.1]
  rw [ret_eval f (.mk c.channel c.last_seq c.db_gen s) _ hc, pair_guard]

private theorem if_live (f : Nat) (c : Cursor) (h : fixCursor c) (hc : c.channel.length < 1152921504606846976) :
    mvc_sync_cursor_resync_if_live (f + 1) (ofCursor c) =
      .pair (ofCursor (.mk c.channel c.last_seq c.db_gen (match c.state with
        | .mvc_sync_synclive => .mvc_sync_syncneedsresync c.db_gen c.last_seq | s => s))) .nil := by
  unfold mvc_sync_cursor_resync_if_live
  dsimp only
  simp only [cur_box, guard_t, f_st, f_ls c h, f_dg c h, mk_need _ _ h.2.1 h.1, st_err, st_arm, with_state f c _ h hc,
    ret_eval f c _ hc, Bool.false_eq_true, ite_false]
  have e : c = .mk c.channel c.last_seq c.db_gen c.state := rfl
  cases hs : c.state <;> simp [stLen, stTag] <;> rw [e, hs]

/-- Lexicographic maximum of two positions. -/
private def top (g1 s1 g2 s2 : Int) : State :=
  if g2 > g1 then .mvc_sync_syncneedsresync g2 s2
  else if g2 = g1 then .mvc_sync_syncneedsresync g1 (if s2 > s1 then s2 else s1)
  else .mvc_sync_syncneedsresync g1 s1

private theorem max_eval (g1 s1 g2 s2 : Int) (a : alienInFix61 g1) (b : alienInFix61 s1) (c : alienInFix61 g2)
    (d : alienInFix61 s2) : mvc_sync_resync_max (.int g1) (.int s1) (.int g2) (.int s2) = ofState (top g1 s1 g2 s2)
        := by
  have e : (if s2 > s1 then AVal.int s2 else AVal.int s1) = .int (if s2 > s1 then s2 else s1) := by split <;> rfl
  have fm : alienInFix61 (if s2 > s1 then s2 else s1) := by split <;> assumption
  have i61 : forall {x : Int} (v : AVal), alienInFix61 x -> aGuard (aIn61 (.int x)) v = v := fun v h => by
    simp only [aGuard, alien_in61_of_bounds h, ite_true]
  have raw : forall g s : Int, AVal.vec [.err "__data_18:mvc.sync/syncstate:mvc.sync/syncneedsresync", .int g,
      .int s] =
      ofState (.mvc_sync_syncneedsresync g s) := fun _ _ => by simp only [ofState]
  unfold mvc_sync_resync_max
  dsimp only
  simp only [fxGt_int c a, fxEq_int c a, fxGt_int d b, aTruth_aBool, decide_eq_true_eq]
  rw [e]
  rw [i61 _ a, i61 _ b, i61 _ c, i61 _ d, i61 _ c, i61 _ d, i61 _ a, i61 _ fm, i61 _ a, i61 _ b, raw, raw, raw]
  unfold top
  split
  . rw [st_ty, guard_t]
  . split <;> rw [st_ty, guard_t]

/-- The cursor with another state. -/
private def withSt (c : Cursor) (s : State) : Cursor := .mk c.channel c.last_seq c.db_gen s

/-- A live cursor asks for a resync at its own position; any other keeps its state. -/
private def lose (c : Cursor) : Cursor :=
  withSt c (match c.state with | .mvc_sync_synclive => .mvc_sync_syncneedsresync c.db_gen c.last_seq | s => s)

/-- Proof device: the value the extracted transition is shown to compute. The claims below do not mention it. -/
private def step (c : Cursor) : Event -> Prod Cursor Bool
  | .mvc_sync_syncwirekeepalive => (c, false)
  | .mvc_sync_syncwirerevoked _ => (withSt c .mvc_sync_syncrevoked, false)
  | .mvc_sync_syncwireinvalid _ => (lose c, false)
  | .mvc_sync_syncwireresync ch g s =>
    if Not (ch = c.channel) then (c, false)
    else if g < 1 \/ g > 4503599627370495 \/ s < 0 \/ s > 4503599627370495 then (lose c, false)
    else (match c.state with
      | .mvc_sync_syncrevoked => c
      | .mvc_sync_synclive => withSt c (top c.db_gen c.last_seq g s)
      | .mvc_sync_syncneedsresync tg ts => withSt c (top tg ts g s), false)
  | .mvc_sync_syncwiredelta d =>
    if Not (d.channel = c.channel) then (c, false)
    else match c.state with
      | .mvc_sync_synclive =>
        if d.db_gen < c.db_gen then (withSt c (.mvc_sync_syncneedsresync c.db_gen c.last_seq), false)
        else if d.db_gen > c.db_gen then (withSt c (.mvc_sync_syncneedsresync d.db_gen d.seq), false)
        else if d.seq <= c.last_seq then (c, false)
        else if c.last_seq < 4503599627370495 /\ d.seq = c.last_seq + 1 then
          (.mk c.channel d.seq c.db_gen .mvc_sync_synclive, true)
        else (withSt c (.mvc_sync_syncneedsresync c.db_gen d.seq), false)
      | _ => (c, false)

private theorem d_ch (d : MvcSyncSyncdelta) : mvc_sync_syncdelta_channel (ofDelta d) = .str d.channel := by rfl
private theorem d_seq (d : MvcSyncSyncdelta) (h : alienInFix61 d.seq) : mvc_sync_syncdelta_seq (ofDelta d) = .int
    d.seq :=
  alien_ret61_of_bounds h
private theorem d_gen (d : MvcSyncSyncdelta) (h : alienInFix61 d.db_gen) :
    mvc_sync_syncdelta_db_gen (ofDelta d) = .int d.db_gen := alien_ret61_of_bounds h

private theorem raw_live : AVal.vec [.err "__data_18:mvc.sync/syncstate:mvc.sync/synclive"] = ofState
    .mvc_sync_synclive := by
  simp only [ofState]
private theorem raw_revoked :
    AVal.vec [.err "__data_18:mvc.sync/syncstate:mvc.sync/syncrevoked"] = ofState .mvc_sync_syncrevoked := by
  simp only [ofState]

private theorem fin_pair {x a b : AVal} (h : x = .pair a b) : aGuardTy (aIsPair x) x x = .pair a b := by
  rw [h, pair_guard]

private theorem adv_eval (f : Nat) (c : Cursor) (e : Event) (h : fixCursor c) (he : fixEvent e)
    (hc : c.channel.length < 1152921504606846976) :
    mvc_sync_sync_cursor_advance (f + 1) (ofCursor c) (ofEvent e) =
      .pair (ofCursor (step c e).1) (aBool (step c e).2) := by
  have fm : alienInFix61 (4503599627370495 : Int) := fix_lit _ (by decide)
  have f1 : alienInFix61 (1 : Int) := fix_lit _ (by decide)
  have nb : AVal.nil = aBool false := by simp only [aBool, Bool.false_eq_true, ite_false]
  have tn : aTruth AVal.nil = false := rfl
  have tb : aTrue = aBool true := by simp only [aBool, ite_true]
  unfold mvc_sync_sync_cursor_advance
  dsimp only
  simp only [cur_box, ev_ty, guard_t, f_ch, f_ls c h, f_dg c h, f_st, ev_err, ev_arm, raw_revoked, raw_live, max_seq,
    Bool.false_eq_true, ite_false]
  cases e with
  | mvc_sync_syncwirekeepalive =>
    simp only [evLen, evTag, decide_true, Bool.and_self, ite_true, ret_eval f c _ hc, pair_guard, step]; rfl
  | mvc_sync_syncwirerevoked r =>
    simp only [evLen, evTag, decide_true, Bool.and_self, ite_true, with_state f c _ h hc, step, withSt,
      Int.reduceEq, decide_false, Bool.false_and, Bool.false_eq_true, ite_false, pair_guard, nb]
  | mvc_sync_syncwireinvalid r =>
    simp only [evLen, evTag, decide_true, Bool.and_self, ite_true, if_live f c h hc, step, withSt, lose,
        String.reduceEq,
      Int.reduceEq, decide_false, Bool.false_and, Bool.and_false, Bool.false_eq_true, ite_false, pair_guard]; rfl
  | mvc_sync_syncwireresync ch g s =>
    have r1 : aVecRef (ofEvent (.mvc_sync_syncwireresync ch g s)) (.int 1) = .str ch := by rfl
    have r2 : aVecRef (ofEvent (.mvc_sync_syncwireresync ch g s)) (.int 2) = .int g := by rfl
    have r3 : aVecRef (ofEvent (.mvc_sync_syncwireresync ch g s)) (.int 3) = .int s := by rfl
    have hg : alienInFix61 g := he.1
    have hs : alienInFix61 s := he.2
    simp only [evLen, evTag, decide_true, Bool.and_self, ite_true, String.reduceEq, r1, r2, r3, str_equal, not_bool,
      Int.reduceEq, decide_false, Bool.false_and, Bool.and_false, Bool.false_eq_true, ite_false, aTruth_aBool,
      fxLt_int hg f1, fxGt_int hg fm, fxLt_int hs fix_zero, fxGt_int hs fm, or_let, ret_eval f c _ hc,
          if_live f c h hc,
      st_err, st_arm, with_state f c _ h hc]
    refine fin_pair ?_
    by_cases k : ch = c.channel
    case neg => simp only [k, decide_false, Bool.not_false, ite_true, step, not_false_eq_true]; rfl
    by_cases o : g < 1 \/ g > 4503599627370495 \/ s < 0 \/ s > 4503599627370495
    case pos =>
      have o2 : (decide (g < 1) || (decide (g > 4503599627370495) || (decide (s < 0) ||
          decide (s > 4503599627370495)))) = true := by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact o
      simp only [k, o, o2, decide_true, Bool.not_true, Bool.false_eq_true, ite_false, ite_true, step,
        not_true_eq_false]; rfl
    have o2 : (decide (g < 1) || (decide (g > 4503599627370495) || (decide (s < 0) ||
        decide (s > 4503599627370495)))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [k, o, o2, decide_true, Bool.not_true, Bool.false_eq_true, ite_false, step, not_true_eq_false]
    have hst := h.2.2
    revert hst
    cases c.state with
    | mvc_sync_synclive =>
      intro _
      simp only [stLen, stTag, String.reduceEq, decide_true, decide_false, Bool.and_false, Bool.and_self,
        Bool.false_eq_true, ite_false, ite_true, max_eval _ _ _ _ h.2.1 h.1 hg hs, with_state f c _ h hc]; rfl
    | mvc_sync_syncrevoked =>
      intro _
      simp only [stLen, stTag, decide_true, Bool.and_self, ite_true]; rfl
    | mvc_sync_syncneedsresync tg ts =>
      intro hst
      have q1 : aVecRef (ofState (.mvc_sync_syncneedsresync tg ts)) (.int 1) = .int tg := by rfl
      have q2 : aVecRef (ofState (.mvc_sync_syncneedsresync tg ts)) (.int 2) = .int ts := by rfl
      simp only [stLen, stTag, String.reduceEq, Int.reduceEq, decide_true, decide_false, Bool.and_false,
        Bool.and_self, Bool.false_eq_true, ite_false, ite_true, q1, q2, max_eval _ _ _ _ hst.1 hst.2 hg hs,
        with_state f c _ h hc]; rfl
  | mvc_sync_syncwiredelta d =>
    have r1 : aVecRef (ofEvent (.mvc_sync_syncwiredelta d)) (.int 1) = ofDelta d := by rfl
    have hs : alienInFix61 d.seq := he.1
    have hg : alienInFix61 d.db_gen := he.2
    simp only [evLen, evTag, decide_true, Bool.and_self, ite_true, String.reduceEq, r1, d_ch, d_seq d hs, d_gen d hg,
      str_equal, not_bool, Int.reduceEq, decide_false, Bool.false_and, Bool.and_false, Bool.false_eq_true, ite_false,
      aTruth_aBool, ret_eval f c _ hc, st_err, st_arm, fxLt_int hg h.2.1, fxGt_int hg h.2.1, fxLe_int hs h.1,
      fxLt_int h.1 fm, mk_need _ _ h.2.1 h.1, mk_need _ _ hg hs, mk_need _ _ h.2.1 hs, with_state f c _ h hc,
      mk_cur _ _ _ _ hs h.2.1]
    refine fin_pair ?_
    by_cases k : d.channel = c.channel
    case neg => simp only [k, decide_false, Bool.not_false, ite_true, step, not_false_eq_true]; rfl
    simp only [k, decide_true, Bool.not_true, Bool.false_eq_true, ite_false, step, not_true_eq_false]
    cases c.state with
    | mvc_sync_syncrevoked =>
      simp only [stLen, stTag, String.reduceEq, decide_false, Bool.and_false, Bool.false_eq_true, ite_false]; rfl
    | mvc_sync_syncneedsresync tg ts =>
      simp only [stLen, stTag, Int.reduceEq, decide_false, Bool.false_and, Bool.false_eq_true, ite_false]; rfl
    | mvc_sync_synclive =>
      simp only [stLen, stTag, decide_true, Bool.and_self, ite_true, decide_eq_true_eq]
      by_cases a1 : d.db_gen < c.db_gen
      . simp only [a1, ite_true]; rfl
      by_cases a2 : d.db_gen > c.db_gen
      . simp only [a1, a2, ite_true, ite_false]; rfl
      by_cases a3 : d.seq <= c.last_seq
      . simp only [a1, a2, a3, ite_true, ite_false]; rfl
      by_cases a4 : c.last_seq < 4503599627370495
      case neg =>
        simp only [a1, a2, a3, a4, ite_false, false_and, tn, Bool.false_eq_true]
        simp only [withSt, nb]
      have h1 : alienInFix61 (c.last_seq + 1) := by
        have := h.1; unfold alienInFix61 aFxHalf at this |-; omega
      simp only [a1, a2, a3, a4, ite_true, ite_false, true_and, fxAdd_int h.1 f1 h1, fxEq_int hs h1, aTruth_aBool,
        decide_eq_true_eq]
      by_cases a5 : d.seq = c.last_seq + 1
      . simp only [a5, ite_true]
        rw [ret_eval f (.mk c.channel (c.last_seq + 1) c.db_gen .mvc_sync_synclive) _ hc]; rfl
      . simp only [a5, ite_false, withSt, nb]

private theorem res_ok (x : AVal) :
    aGuardTy (aIsDataTag "__data_13:result/result:result/ok" (.vec [.err "__data_13:result/result:result/ok", x]) ||
      aIsDataTag "__data_13:result/result:result/err" (.vec [.err "__data_13:result/result:result/ok", x]))
      (.vec [.err "__data_13:result/result:result/ok", x]) (.vec [.err "__data_13:result/result:result/ok", x]) =
      .vec [.err "__data_13:result/result:result/ok", x] := by
  have t : aIsDataTagStr "__data_13:result/result:result/ok" = true := by decide
  rw [dataTag_vec t, dataTag_vec t]; simp only [decide_true, Bool.true_or, guard_t]
private theorem res_err (x : AVal) :
    aGuardTy (aIsDataTag "__data_13:result/result:result/ok" (.vec [.err "__data_13:result/result:result/err", x]) ||
      aIsDataTag "__data_13:result/result:result/err" (.vec [.err "__data_13:result/result:result/err", x]))
      (.vec [.err "__data_13:result/result:result/err", x]) (.vec [.err "__data_13:result/result:result/err", x]) =
      .vec [.err "__data_13:result/result:result/err", x] := by
  have t : aIsDataTagStr "__data_13:result/result:result/err" = true := by decide
  rw [dataTag_vec t, dataTag_vec t]; simp only [decide_true, Bool.or_true, guard_t]

private theorem reauth_eval (f : Nat) (c : Cursor) (ch : List UInt8) (g s : Int) (h : fixCursor c)
    (hg : alienInFix61 g) (hs : alienInFix61 s) :
    ((c.state = .mvc_sync_syncrevoked /\ snapshotFits c ch g s /\ atLeast g s c.db_gen c.last_seq) ->
      mvc_sync_sync_cursor_reauthorize (f + 1) (ofCursor c) (.str ch) (.int g) (.int s) = accepted c g s) /\
    (Not (c.state = .mvc_sync_syncrevoked /\ snapshotFits c ch g s /\ atLeast g s c.db_gen c.last_seq) ->
      refusal (mvc_sync_sync_cursor_reauthorize (f + 1) (ofCursor c) (.str ch) (.int g) (.int s))) := by
  have fm : alienInFix61 (4503599627370495 : Int) := fix_lit _ (by decide)
  have f1 : alienInFix61 (1 : Int) := fix_lit _ (by decide)
  have tt : aTruth aTrue = true := rfl
  have tn : aTruth AVal.nil = false := rfl
  have nn : aNot AVal.nil = aTrue := rfl
  have nt : aNot aTrue = AVal.nil := rfl
  have er : forall m : List UInt8, m.length < 1152921504606846976 ->
      mvc_sync_sync_err (f + 1) (.str m) = .vec [.err "__data_13:result/result:result/err", .str m] := err_eval f
  unfold mvc_sync_sync_cursor_reauthorize snapshotFits accepted refusal atLeast
  dsimp only
  simp only [cur_box, guard_t, str_guard, aGuard, alien_in61_of_bounds hg, alien_in61_of_bounds hs, ite_true, f_ch,
    f_ls c h, f_dg c h, f_st, st_err, st_arm, str_equal, not_bool, aTruth_aBool, max_seq, fxLt_int hg f1,
    fxGt_int hg fm, fxLt_int hs fix_zero, fxGt_int hs fm, fxLt_int hg h.2.1, fxEq_int hg h.2.1, fxLt_int hs h.1,
        or_let,
    truth_and, raw_live, mk_cur _ _ _ _ hs hg, Bool.false_eq_true, ite_false]
  by_cases r : c.state = .mvc_sync_syncrevoked
  case neg =>
    have r2 : (decide (stLen c.state = 1) && decide (stTag c.state =
        "__data_18:mvc.sync/syncstate:mvc.sync/syncrevoked")) =
        false := by cases hs : c.state <;> simp_all [stLen, stTag]
    simp only [r, r2, Bool.false_eq_true, ite_false, nn, tt, ite_true, false_and, false_implies, not_false_eq_true,
      true_implies, true_and]
    rw [er _ (by decide), res_err]; exact .intro _ rfl
  simp only [r, stLen, stTag, decide_true, Bool.and_self, ite_true, nt, tn, Bool.false_eq_true, ite_false, true_and]
  by_cases k : ch = c.channel
  case neg =>
    simp only [k, decide_false, Bool.not_false, ite_true, false_and, false_implies, not_false_eq_true, true_implies,
      true_and]
    rw [er _ (by decide), res_err]; exact .intro _ rfl
  simp only [k, decide_true, Bool.not_true, Bool.false_eq_true, ite_false, true_and]
  by_cases o : g < 1 \/ g > 4503599627370495 \/ s < 0 \/ s > 4503599627370495
  case pos =>
    have o2 : (decide (g < 1) || (decide (g > 4503599627370495) || (decide (s < 0) ||
        decide (s > 4503599627370495)))) = true := by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact o
    simp only [o2, ite_true]
    rw [er _ (by decide), res_err]
    exact .intro (fun w => absurd w (by omega)) (fun _ => .intro _ rfl)
  have o2 : (decide (g < 1) || (decide (g > 4503599627370495) || (decide (s < 0) ||
      decide (s > 4503599627370495)))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [o2, Bool.false_eq_true, ite_false]
  by_cases a1 : g < c.db_gen
  . simp only [a1, decide_true, ite_true]
    rw [er _ (by decide), res_err]
    exact .intro (fun w => absurd w (by omega)) (fun _ => .intro _ rfl)
  by_cases a2 : g = c.db_gen /\ s < c.last_seq
  . have a3 : (decide (g = c.db_gen) && decide (s < c.last_seq)) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; exact a2
    simp only [a1, a3, decide_false, Bool.false_eq_true, ite_false, ite_true]
    rw [er _ (by decide), res_err]
    exact .intro (fun w => absurd w (by omega)) (fun _ => .intro _ rfl)
  . have a3 : (decide (g = c.db_gen) && decide (s < c.last_seq)) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [a1, a3, decide_false, Bool.false_eq_true, ite_false]
    rw [res_ok]
    exact .intro (fun _ => rfl) (fun w => absurd (by omega) w)

/-- Generation and sequence the snapshot check reads from the state. -/
private def tgtG (c : Cursor) : Int := match c.state with | .mvc_sync_syncneedsresync g _ => g | _ => c.db_gen
private def tgtS (c : Cursor) : Int := match c.state with | .mvc_sync_syncneedsresync _ s => s | _ => c.last_seq
private def reqG (c : Cursor) : Int := if tgtG c > c.db_gen then tgtG c else c.db_gen
private def flr (c : Cursor) : Int :=
  if reqG c = c.db_gen then (if c.last_seq > tgtS c then c.last_seq else tgtS c) else tgtS c

private theorem int_ite (p : Prop) [Decidable p] (a b : Int) : (if p then AVal.int a else AVal.int b) = .int (if p
    then a else b) := by
  split <;> rfl

private theorem fix_ite (p : Prop) [Decidable p] {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b) :
    alienInFix61 (if p then a else b) := by split <;> assumption
private theorem prop_and (p : Prop) [Decidable p] (b : Bool) :
    (if p then aBool b else AVal.nil) = aBool (decide p && b) := by
  by_cases h : p <;> simp only [h, ite_true, ite_false, decide_true, decide_false, Bool.true_and,
      Bool.false_and] <;> rfl

private theorem snap_eval (f : Nat) (c : Cursor) (ch : List UInt8) (g s : Int) (h : fixCursor c)
    (hg : alienInFix61 g) (hs : alienInFix61 s) :
    ((Not (c.state = .mvc_sync_syncrevoked) /\ snapshotFits c ch g s /\ atLeast g s (reqG c) (flr c)) ->
      mvc_sync_sync_cursor_apply_snapshot (f + 1) (ofCursor c) (.str ch) (.int g) (.int s) = accepted c g s) /\
    (Not (Not (c.state = .mvc_sync_syncrevoked) /\ snapshotFits c ch g s /\ atLeast g s (reqG c) (flr c)) ->
      refusal (mvc_sync_sync_cursor_apply_snapshot (f + 1) (ofCursor c) (.str ch) (.int g) (.int s))) := by
  have fm : alienInFix61 (4503599627370495 : Int) := fix_lit _ (by decide)
  have f1 : alienInFix61 (1 : Int) := fix_lit _ (by decide)
  have er : forall m : List UInt8, m.length < 1152921504606846976 ->
      mvc_sync_sync_err (f + 1) (.str m) = .vec [.err "__data_13:result/result:result/err", .str m] := err_eval f
  have tg : (if (decide (stLen c.state = 3) && decide (stTag c.state =
      "__data_18:mvc.sync/syncstate:mvc.sync/syncneedsresync")) = true
      then aVecRef (ofState c.state) (.int 1) else .int c.db_gen) = .int (tgtG c) := by
    unfold tgtG; cases c.state <;> simp [stLen, stTag] <;> rfl
  have ts : (if (decide (stLen c.state = 3) && decide (stTag c.state =
      "__data_18:mvc.sync/syncstate:mvc.sync/syncneedsresync")) = true
      then aVecRef (ofState c.state) (.int 2) else .int c.last_seq) = .int (tgtS c) := by
    unfold tgtS; cases c.state <;> simp [stLen, stTag] <;> rfl
  have ftg : alienInFix61 (tgtG c) := by
    have := h.2.2; unfold tgtG; revert this; cases c.state <;> intro w
    . exact h.2.1
    . exact w.1
    . exact h.2.1
  have fts : alienInFix61 (tgtS c) := by
    have := h.2.2; unfold tgtS; revert this; cases c.state <;> intro w
    . exact h.1
    . exact w.2
    . exact h.1
  have frq : alienInFix61 (if tgtG c > c.db_gen then tgtG c else c.db_gen) := fix_ite _ ftg h.2.1
  have ffl : alienInFix61 (if (if tgtG c > c.db_gen then tgtG c else c.db_gen) = c.db_gen then
      (if c.last_seq > tgtS c then c.last_seq else tgtS c) else tgtS c) := fix_ite _ (fix_ite _ h.1 fts) fts
  unfold mvc_sync_sync_cursor_apply_snapshot snapshotFits accepted refusal atLeast
  dsimp only
  simp only [cur_box, guard_t, str_guard, aGuard, alien_in61_of_bounds hg, alien_in61_of_bounds hs, ite_true, f_ch,
    f_ls c h, f_dg c h, f_st, st_err, st_arm, str_equal, not_bool, aTruth_aBool, max_seq, fxLt_int hg f1,
    fxGt_int hg fm, fxLt_int hs fix_zero, fxGt_int hs fm, or_let, raw_live, mk_cur _ _ _ _ hs hg,
    Bool.false_eq_true, ite_false]
  simp only [tg, ts, fxGt_int ftg h.2.1, fxGt_int h.1 fts, aTruth_aBool, decide_eq_true_eq, int_ite,
      fxEq_int frq h.2.1,
    fxLt_int hg frq, fxEq_int hg frq, fxLt_int hs ffl, prop_and]
  have eq : (if tgtG c > c.db_gen then tgtG c else c.db_gen) = reqG c := rfl
  simp only [eq]
  have ef : (if reqG c = c.db_gen then (if c.last_seq > tgtS c then c.last_seq else tgtS c) else tgtS c) = flr c :=
      rfl
  simp only [ef, aTruth_aBool]
  generalize reqG c = rq
  generalize flr c = fl
  by_cases k : ch = c.channel
  case neg =>
    simp only [k, decide_false, Bool.not_false, ite_true, false_and, and_false, false_implies, not_false_eq_true,
      true_implies, true_and]
    rw [er _ (by decide), res_err]; exact .intro _ rfl
  simp only [k, decide_true, Bool.not_true, Bool.false_eq_true, ite_false, true_and]
  by_cases o : g < 1 \/ g > 4503599627370495 \/ s < 0 \/ s > 4503599627370495
  case pos =>
    have o2 : (decide (g < 1) || (decide (g > 4503599627370495) || (decide (s < 0) ||
        decide (s > 4503599627370495)))) = true := by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact o
    simp only [o2, ite_true]
    rw [er _ (by decide), res_err]
    exact .intro (fun w => absurd w.2.1 (by omega)) (fun _ => .intro _ rfl)
  have o2 : (decide (g < 1) || (decide (g > 4503599627370495) || (decide (s < 0) ||
      decide (s > 4503599627370495)))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [o2, Bool.false_eq_true, ite_false]
  by_cases r : c.state = .mvc_sync_syncrevoked
  case pos =>
    simp only [r, stLen, stTag, decide_true, Bool.and_self, ite_true, not_true_eq_false, false_and, false_implies,
      not_false_eq_true, true_implies, true_and]
    rw [er _ (by decide), res_err]; exact .intro _ rfl
  have r2 : (decide (stLen c.state = 1) && decide (stTag c.state =
      "__data_18:mvc.sync/syncstate:mvc.sync/syncrevoked")) =
      false := by cases hs : c.state <;> simp_all [stLen, stTag]
  simp only [r, r2, Bool.false_eq_true, ite_false, not_false_eq_true, true_and]
  by_cases a1 : g < rq
  . simp only [a1, ite_true]
    rw [er _ (by decide), res_err]
    exact .intro (fun w => absurd w (by omega)) (fun _ => .intro _ rfl)
  by_cases a2 : g = rq /\ s < fl
  . have a3 : (decide (g = rq) && decide (s < fl)) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; exact a2
    simp only [a1, a3, ite_false, ite_true]
    rw [er _ (by decide), res_err]
    exact .intro (fun w => absurd w (by omega)) (fun _ => .intro _ rfl)
  . have a3 : (decide (g = rq) && decide (s < fl)) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [a1, a3, Bool.false_eq_true, ite_false]
    rw [res_ok]
    exact .intro (fun _ => rfl) (fun w => absurd (by omega) w)

private theorem floor_ok (c : Cursor) (g s : Int) (hn : Not (c.state = .mvc_sync_syncrevoked)) :
    atLeast g s (reqG c) (flr c) -> floorOf c g s := by
  unfold floorOf atLeast flr reqG tgtG tgtS
  cases hs : c.state <;> simp only [] <;> (repeat' split) <;> intro w <;> (try exact absurd hs hn) <;>
    refine .intro (by omega) ?_ <;> first | trivial | omega

-- BEGIN CLAIMS
/-! ## Applying events -/

/-- An event makes the client apply a delta only when the cursor is live, the delta is for its channel and generation,
    and its number is the very next one. The cursor then stands exactly at that delta. -/
theorem delta_applied_is_next (f : Nat) (c : Cursor) (e : Event) (h : fixCursor c) (he : fixEvent e)
    (hc : c.channel.length < 1152921504606846976) (n : AVal)
    (happ : mvc_sync_sync_cursor_advance (f + 1) (ofCursor c) (ofEvent e) = .pair n aTrue) :
    Exists fun d => e = .mvc_sync_syncwiredelta d /\ c.state = .mvc_sync_synclive /\ d.channel = c.channel /\
      d.db_gen = c.db_gen /\ d.seq = c.last_seq + 1 /\ n = ofCursor (.mk c.channel d.seq c.db_gen
          .mvc_sync_synclive) := by
  rw [adv_eval f c e h he hc, AVal.pair.injEq] at happ
  have hb : (step c e).2 = true := by
    have := happ.2; cases hs : (step c e).2
    . rw [hs] at this; cases this
    . rfl
  have hn := happ.1
  cases e with
  | mvc_sync_syncwirekeepalive => cases hb
  | mvc_sync_syncwirerevoked r => cases hb
  | mvc_sync_syncwireinvalid r => cases hb
  | mvc_sync_syncwireresync ch g s =>
    simp only [step] at hb; split at hb
    . cases hb
    . split at hb <;> cases hb
  | mvc_sync_syncwiredelta d =>
    refine .intro d (.intro rfl ?_)
    cases hs : c.state <;> simp only [step, hs] at hb hn <;> split at hb <;> (try cases hb)
    next k =>
      have k := Classical.not_not.mp k
      split at hb
      . cases hb
      split at hb
      . cases hb
      split at hb
      . cases hb
      split at hb
      . next a1 a2 a3 a4 =>
        simp only [k, not_true_eq_false, a1, a2, a3, a4, ite_false, ite_true, and_self] at hn
        refine .intro rfl (.intro k (.intro (by omega) (.intro a4.2 ?_)))
        have z : Not (c.last_seq + 1 <= c.last_seq) := by omega
        rw [<- hn]; simp only [a4.2, z, ite_false]
      . cases hb

/-- The next delta on a live cursor is applied, so a client that is up to date keeps moving. -/
theorem next_delta_applied (f : Nat) (c : Cursor) (d : MvcSyncSyncdelta) (h : fixCursor c)
    (hc : c.channel.length < 1152921504606846976) (hl : c.state = .mvc_sync_synclive) (k : d.channel = c.channel)
    (hg : d.db_gen = c.db_gen) (hs : d.seq = c.last_seq + 1) (hm : c.last_seq < 4503599627370495) :
    mvc_sync_sync_cursor_advance (f + 1) (ofCursor c) (ofEvent (.mvc_sync_syncwiredelta d)) =
      .pair (ofCursor (.mk c.channel d.seq c.db_gen .mvc_sync_synclive)) aTrue := by
  have he : fixEvent (.mvc_sync_syncwiredelta d) := by
    have a := h.1
    refine .intro ?_ (by rw [hg]; exact h.2.1)
    unfold alienInFix61 aFxHalf at a |-; omega
  rw [adv_eval f c _ h he hc]
  have a1 : Not (d.db_gen < c.db_gen) := by omega
  have a2 : Not (d.db_gen > c.db_gen) := by omega
  have a3 : Not (d.seq <= c.last_seq) := by omega
  have z : Not (c.last_seq + 1 <= c.last_seq) := by omega
  simp only [step, k, not_true_eq_false, hl, a1, a2, hm, hs, z, ite_false, ite_true, and_self]; rfl

/-- An event that applies nothing never moves the cursor's own position: only its state can change. -/
theorem unapplied_event_keeps_position (f : Nat) (c : Cursor) (e : Event) (h : fixCursor c) (he : fixEvent e)
    (hc : c.channel.length < 1152921504606846976) :
    Exists fun s => (mvc_sync_sync_cursor_advance (f + 1) (ofCursor c) (ofEvent e) =
        .pair (ofCursor (.mk c.channel c.last_seq c.db_gen s)) .nil) \/
      Exists fun n => mvc_sync_sync_cursor_advance (f + 1) (ofCursor c) (ofEvent e) = .pair n aTrue := by
  rw [adv_eval f c e h he hc]
  have key : (step c e).2 = true \/ Exists fun s => step c e = (withSt c s, false) := by
    have e0 : c = withSt c c.state := rfl
    cases e with
    | mvc_sync_syncwirekeepalive => exact .inr (.intro c.state rfl)
    | mvc_sync_syncwirerevoked r => exact .inr (.intro _ rfl)
    | mvc_sync_syncwireinvalid r => exact .inr (.intro _ rfl)
    | mvc_sync_syncwireresync ch g s =>
      refine .inr ?_
      simp only [step]
      split
      . exact .intro c.state rfl
      . split
        . exact .intro _ rfl
        . split
          . exact .intro c.state rfl
          . exact .intro _ rfl
          . exact .intro _ rfl
    | mvc_sync_syncwiredelta d =>
      simp only [step]
      split
      . exact .inr (.intro c.state rfl)
      . split
        . split
          . exact .inr (.intro _ rfl)
          . split
            . exact .inr (.intro _ rfl)
            . split
              . exact .inr (.intro c.state rfl)
              . split
                . exact .inl rfl
                . exact .inr (.intro _ rfl)
        . exact .inr (.intro c.state rfl)
  rcases key with k | k
  . exact .intro c.state (.inr (.intro _ (by rw [k]; rfl)))
  . refine k.elim (fun s hs => .intro s (.inl ?_))
    rw [hs]; rfl

/-- A revoked cursor stays revoked at its position and applies nothing, whatever arrives. -/
theorem revoked_cursor_is_final (f : Nat) (c : Cursor) (e : Event) (h : fixCursor c) (he : fixEvent e)
    (hc : c.channel.length < 1152921504606846976) (hr : c.state = .mvc_sync_syncrevoked) :
    mvc_sync_sync_cursor_advance (f + 1) (ofCursor c) (ofEvent e) = .pair (ofCursor c) .nil := by
  rw [adv_eval f c e h he hc]
  have e0 : c = .mk c.channel c.last_seq c.db_gen c.state := rfl
  cases e <;> simp only [step, withSt, lose, hr] <;> (repeat' split) <;> first | rfl | (rw [e0, hr]; rfl)

/-- A delta the live cursor already covers changes nothing. -/
theorem covered_delta_dropped (f : Nat) (c : Cursor) (d : MvcSyncSyncdelta) (h : fixCursor c)
    (he : fixEvent (.mvc_sync_syncwiredelta d)) (hc : c.channel.length < 1152921504606846976)
    (hl : c.state = .mvc_sync_synclive) (hg : d.db_gen = c.db_gen) (hs : d.seq <= c.last_seq) :
    mvc_sync_sync_cursor_advance (f + 1) (ofCursor c) (ofEvent (.mvc_sync_syncwiredelta d)) = .pair (ofCursor c)
        .nil := by
  rw [adv_eval f c _ h he hc]
  have a1 : Not (d.db_gen < c.db_gen) := by omega
  have a2 : Not (d.db_gen > c.db_gen) := by omega
  by_cases k : d.channel = c.channel
  . simp only [step, k, not_true_eq_false, hl, a1, a2, hs, ite_false, ite_true]; rfl
  . simp only [step, k, not_false_eq_true, ite_true]; rfl

/-- A delta that is neither covered nor next makes a live cursor ask for a snapshot at least as new as both its own
    position and that delta, so a lost message is never skipped. -/
theorem gap_requests_resync (f : Nat) (c : Cursor) (d : MvcSyncSyncdelta) (h : fixCursor c)
    (he : fixEvent (.mvc_sync_syncwiredelta d)) (hc : c.channel.length < 1152921504606846976)
    (hl : c.state = .mvc_sync_synclive) (k : d.channel = c.channel)
    (hgap : Not (d.db_gen = c.db_gen) \/ c.last_seq + 1 < d.seq) :
    Exists fun g => Exists fun s =>
      mvc_sync_sync_cursor_advance (f + 1) (ofCursor c) (ofEvent (.mvc_sync_syncwiredelta d)) =
        .pair (ofCursor (.mk c.channel c.last_seq c.db_gen (.mvc_sync_syncneedsresync g s))) .nil /\
      atLeast g s c.db_gen c.last_seq /\ atLeast g s d.db_gen d.seq := by
  rw [adv_eval f c _ h he hc]
  unfold atLeast
  by_cases a1 : d.db_gen < c.db_gen
  . refine .intro c.db_gen (.intro c.last_seq (.intro ?_ (by omega)))
    simp only [step, k, not_true_eq_false, hl, a1, ite_false, ite_true]; rfl
  by_cases a2 : d.db_gen > c.db_gen
  . refine .intro d.db_gen (.intro d.seq (.intro ?_ (by omega)))
    simp only [step, k, not_true_eq_false, hl, a1, a2, ite_false, ite_true]; rfl
  refine .intro c.db_gen (.intro d.seq (.intro ?_ (by omega)))
  have a3 : Not (d.seq <= c.last_seq) := by omega
  have a4 : Not (d.seq = c.last_seq + 1) := by omega
  simp only [step, k, not_true_eq_false, hl, a1, a2, a3, a4, and_false, ite_false]; rfl

/-- A corrupt frame never applies anything and is handled as `distrust` says. -/
theorem corrupt_event_requests_resync (f : Nat) (c : Cursor) (r : List UInt8) (h : fixCursor c)
    (hc : c.channel.length < 1152921504606846976) :
    mvc_sync_sync_cursor_advance (f + 1) (ofCursor c) (ofEvent (.mvc_sync_syncwireinvalid r)) =
      .pair (ofCursor (distrust c)) .nil := by
  have he : fixEvent (.mvc_sync_syncwireinvalid r) := trivial
  rw [adv_eval f c _ h he hc]; rfl

/-- A resync request with an impossible generation or sequence number is a corrupt frame: it cannot leave the client
    waiting for a snapshot that can never exist. -/
theorem impossible_resync_is_corrupt (f : Nat) (c : Cursor) (ch : List UInt8) (g s : Int) (h : fixCursor c)
    (he : fixEvent (.mvc_sync_syncwireresync ch g s)) (hc : c.channel.length < 1152921504606846976)
    (k : ch = c.channel) (hr : Not (1 <= g /\ g <= 4503599627370495 /\ 0 <= s /\ s <= 4503599627370495)) :
    mvc_sync_sync_cursor_advance (f + 1) (ofCursor c) (ofEvent (.mvc_sync_syncwireresync ch g s)) =
      .pair (ofCursor (distrust c)) .nil := by
  rw [adv_eval f c _ h he hc]
  have o : g < 1 \/ g > 4503599627370495 \/ s < 0 \/ s > 4503599627370495 := by omega
  simp only [step, k, not_true_eq_false, o, ite_false, ite_true]; rfl

/-- A revocation revokes the cursor, whatever its state, and applies nothing. -/
theorem revoke_event_revokes (f : Nat) (c : Cursor) (r : List UInt8) (h : fixCursor c)
    (hc : c.channel.length < 1152921504606846976) :
    mvc_sync_sync_cursor_advance (f + 1) (ofCursor c) (ofEvent (.mvc_sync_syncwirerevoked r)) =
      .pair (ofCursor (.mk c.channel c.last_seq c.db_gen .mvc_sync_syncrevoked)) .nil := by
  have he : fixEvent (.mvc_sync_syncwirerevoked r) := trivial
  rw [adv_eval f c _ h he hc]; rfl

/-- An event that does not concern the cursor changes nothing. -/
theorem unrelated_event_ignored (f : Nat) (c : Cursor) (e : Event) (h : fixCursor c) (he : fixEvent e)
    (hc : c.channel.length < 1152921504606846976) (hu : unrelated c e) :
    mvc_sync_sync_cursor_advance (f + 1) (ofCursor c) (ofEvent e) = .pair (ofCursor c) .nil := by
  rw [adv_eval f c e h he hc]
  cases e with
  | mvc_sync_syncwirekeepalive => rfl
  | mvc_sync_syncwirerevoked r => exact hu.elim
  | mvc_sync_syncwireinvalid r => exact hu.elim
  | mvc_sync_syncwireresync ch g s =>
    have hu : Not (ch = c.channel) := hu
    simp only [step, hu, not_false_eq_true, ite_true]; rfl
  | mvc_sync_syncwiredelta d =>
    have hu : Not (d.channel = c.channel) \/ Not (c.state = .mvc_sync_synclive) := hu
    simp only [step]
    split
    . rfl
    . next k =>
      cases hs : c.state with
      | mvc_sync_synclive => exact absurd (hu.resolve_left k) (fun w => w hs)
      | mvc_sync_syncneedsresync g s => rfl
      | mvc_sync_syncrevoked => rfl

/-- A resync request on the cursor's channel only raises the target: the new one is at least the request and the old
    target, or the cursor's position when it was live. -/
theorem resync_raises_target (f : Nat) (c : Cursor) (ch : List UInt8) (g s : Int) (h : fixCursor c)
    (he : fixEvent (.mvc_sync_syncwireresync ch g s)) (hc : c.channel.length < 1152921504606846976)
    (k : ch = c.channel) (hr : 1 <= g /\ g <= 4503599627370495 /\ 0 <= s /\ s <= 4503599627370495)
    (hn : Not (c.state = .mvc_sync_syncrevoked)) :
    Exists fun g2 => Exists fun s2 =>
      mvc_sync_sync_cursor_advance (f + 1) (ofCursor c) (ofEvent (.mvc_sync_syncwireresync ch g s)) =
        .pair (ofCursor (.mk c.channel c.last_seq c.db_gen (.mvc_sync_syncneedsresync g2 s2))) .nil /\
      atLeast g2 s2 g s /\
      (match c.state with
        | .mvc_sync_syncneedsresync tg ts => atLeast g2 s2 tg ts | _ => atLeast g2 s2 c.db_gen c.last_seq) := by
  have tp : forall a b x y : Int, Exists fun g2 => Exists fun s2 => top a b x y = .mvc_sync_syncneedsresync g2 s2 /\
      atLeast g2 s2 x y /\ atLeast g2 s2 a b := fun a b x y => by
    unfold top atLeast
    by_cases p : x > a
    . exact .intro x (.intro y (.intro (by simp only [p, ite_true]) (by omega)))
    . by_cases q : x = a
      . by_cases r : y > b
        . exact .intro a (.intro y (.intro (by simp only [p, q, r, Int.lt_irrefl, gt_iff_lt, ite_true,
              ite_false]) (by omega)))
        . exact .intro a (.intro b (.intro (by simp only [q, r, Int.lt_irrefl, gt_iff_lt, ite_true,
              ite_false]) (by omega)))
      . exact .intro a (.intro b (.intro (by simp only [p, q, ite_false]) (by omega)))
  rw [adv_eval f c _ h he hc]
  have o : Not (g < 1 \/ g > 4503599627370495 \/ s < 0 \/ s > 4503599627370495) := by omega
  simp only [step, k, not_true_eq_false, o, ite_false]
  cases hs : c.state with
  | mvc_sync_syncrevoked => exact absurd hs hn
  | mvc_sync_synclive =>
    refine (tp c.db_gen c.last_seq g s).elim (fun g2 w => w.elim (fun s2 v => .intro g2 (.intro s2 (.intro ?_ v.2))))
    simp only [withSt, v.1]; rfl
  | mvc_sync_syncneedsresync tg ts =>
    refine (tp tg ts g s).elim (fun g2 w => w.elim (fun s2 v => .intro g2 (.intro s2 (.intro ?_ v.2))))
    simp only [withSt, v.1]; rfl

/-! ## Snapshots and reauthorization -/

/-- Reauthorization revives only a revoked cursor, on its own channel, with an in-range snapshot that is not older
    than the position it was revoked at. -/
theorem reauthorize_never_rolls_back (f : Nat) (c : Cursor) (ch : List UInt8) (g s : Int) (h : fixCursor c)
    (hg : alienInFix61 g) (hs : alienInFix61 s) (v : AVal)
    (ok : mvc_sync_sync_cursor_reauthorize (f + 1) (ofCursor c) (.str ch) (.int g) (.int s) =
      .vec [.err "__data_13:result/result:result/ok", v]) :
    c.state = .mvc_sync_syncrevoked /\ snapshotFits c ch g s /\ atLeast g s c.db_gen c.last_seq /\
      v = ofCursor (.mk c.channel s g .mvc_sync_synclive) := by
  have e := reauth_eval f c ch g s h hg hs
  by_cases k : c.state = .mvc_sync_syncrevoked /\ snapshotFits c ch g s /\ atLeast g s c.db_gen c.last_seq
  . have q := e.1 k
    rw [ok] at q
    simp only [accepted, AVal.vec.injEq, List.cons.injEq, and_true, true_and] at q
    exact .intro k.1 (.intro k.2.1 (.intro k.2.2 q))
  . refine (e.2 k).elim (fun m q => ?_)
    rw [ok] at q
    simp at q

/-- Such a snapshot is accepted, so a revoked client can come back. -/
theorem reauthorize_accepts_current (f : Nat) (c : Cursor) (ch : List UInt8) (g s : Int) (h : fixCursor c)
    (hg : alienInFix61 g) (hs : alienInFix61 s) (hr : c.state = .mvc_sync_syncrevoked) (hf : snapshotFits c ch g s)
    (ha : atLeast g s c.db_gen c.last_seq) :
    mvc_sync_sync_cursor_reauthorize (f + 1) (ofCursor c) (.str ch) (.int g) (.int s) = accepted c g s :=
  (reauth_eval f c ch g s h hg hs).1 (.intro hr (.intro hf ha))

/-- A snapshot is installed only on a cursor that is not revoked, on its own channel, in range, and never older than
    the cursor's position or its pending target. The cursor goes live exactly at the snapshot. -/
theorem snapshot_never_rolls_back (f : Nat) (c : Cursor) (ch : List UInt8) (g s : Int) (h : fixCursor c)
    (hg : alienInFix61 g) (hs : alienInFix61 s) (v : AVal)
    (ok : mvc_sync_sync_cursor_apply_snapshot (f + 1) (ofCursor c) (.str ch) (.int g) (.int s) =
      .vec [.err "__data_13:result/result:result/ok", v]) :
    Not (c.state = .mvc_sync_syncrevoked) /\ snapshotFits c ch g s /\ floorOf c g s /\
      v = ofCursor (.mk c.channel s g .mvc_sync_synclive) := by
  have e := snap_eval f c ch g s h hg hs
  by_cases k : Not (c.state = .mvc_sync_syncrevoked) /\ snapshotFits c ch g s /\ atLeast g s (reqG c) (flr c)
  . have q := e.1 k
    rw [ok] at q
    simp only [accepted, AVal.vec.injEq, List.cons.injEq, and_true, true_and] at q
    exact .intro k.1 (.intro k.2.1 (.intro (floor_ok c g s k.1 k.2.2) q))
  . refine (e.2 k).elim (fun m q => ?_)
    rw [ok] at q
    simp at q

/-- Such a snapshot is installed, when any pending target is no older than the cursor,
    as every transition leaves it. -/
theorem snapshot_accepts_current (f : Nat) (c : Cursor) (ch : List UInt8) (g s : Int) (h : fixCursor c)
    (hg : alienInFix61 g) (hs : alienInFix61 s) (hn : Not (c.state = .mvc_sync_syncrevoked))
    (hf : snapshotFits c ch g s) (ha : floorOf c g s)
    (inv : forall tg ts, c.state = .mvc_sync_syncneedsresync tg ts -> atLeast tg ts c.db_gen c.last_seq) :
    mvc_sync_sync_cursor_apply_snapshot (f + 1) (ofCursor c) (.str ch) (.int g) (.int s) = accepted c g s := by
  refine (snap_eval f c ch g s h hg hs).1 (.intro hn (.intro hf ?_))
  revert ha inv
  unfold floorOf atLeast flr reqG tgtG tgtS
  cases hs : c.state <;> intro w inv <;> simp only [] at w |-
  . simp; omega
  . have := inv _ _ rfl; (repeat' split) <;> omega
  . exact absurd hs hn

end SyncCursorProofs
