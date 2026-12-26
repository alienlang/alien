;; Production faults for bench/verify/mvc/SyncCursorProofs.lean.
;; (kind id file needle replacement mode ((claim tactics) ...)); see bench/verify/bound/check-bound-extraction.aln.
(fault "apply-any-later-delta" "lib/mvc/sync.aln"
  "(fx= es (fx+ ls 1))"
  "(fx>= es (fx+ ls 1))" ""
  (("delta_applied_is_next"
    "have em : forall a b : Int, Int.emod a b = a % b := fun _ _ => rfl\n  have z : mvc_sync_sync_cursor_advance 1 (ofCursor (.mk [99] 5 2 .mvc_sync_synclive)) (ofEvent (.mvc_sync_syncwiredelta (.mk [99] 8 2 [112] .nil 1 1 []))) =\n      .pair (ofCursor (.mk [99] 8 2 .mvc_sync_synclive)) aTrue := by\n    simp [em, mvc_sync_sync_cursor_advance, mvc_sync_cursor_ret, mvc_sync_cursor_with_state,\n      mvc_sync_cursor_resync_if_live, mvc_sync_resync_max, mvc_sync_sync_max_seq, ofCursor, ofEvent, ofState, ofDelta, aFxHalf, aFxModVal]\n  refine (claim 0 (.mk [99] 5 2 .mvc_sync_synclive) (.mvc_sync_syncwiredelta (.mk [99] 8 2 [112] .nil 1 1 [])) (by simp [fixCursor, fixState, alienInFix61, aFxHalf]) (by simp [fixEvent, alienInFix61, aFxHalf]) (by decide) _ z).elim (fun d h => ?_)\n  have k := h.1; injection k with k; subst k\n  exact absurd h.2.2.2.2.1 (by decide)")
   ("gap_requests_resync"
    "have em : forall a b : Int, Int.emod a b = a % b := fun _ _ => rfl\n  have z : mvc_sync_sync_cursor_advance 1 (ofCursor (.mk [99] 5 2 .mvc_sync_synclive)) (ofEvent (.mvc_sync_syncwiredelta (.mk [99] 8 2 [112] .nil 1 1 []))) =\n      .pair (ofCursor (.mk [99] 8 2 .mvc_sync_synclive)) aTrue := by\n    simp [em, mvc_sync_sync_cursor_advance, mvc_sync_cursor_ret, mvc_sync_cursor_with_state,\n      mvc_sync_cursor_resync_if_live, mvc_sync_resync_max, mvc_sync_sync_max_seq, ofCursor, ofEvent, ofState, ofDelta, aFxHalf, aFxModVal]\n  refine (claim 0 (.mk [99] 5 2 .mvc_sync_synclive) (.mk [99] 8 2 [112] .nil 1 1 []) (by simp [fixCursor, fixState, alienInFix61, aFxHalf]) (by simp [fixEvent, alienInFix61, aFxHalf]) (by decide) rfl rfl (by decide)).elim (fun g w => w.elim (fun s h => ?_))\n  have e := z.symm.trans h.1\n  simp [ofCursor, ofState] at e")))
(fault "covered-delta-resyncs" "lib/mvc/sync.aln"
  "((fx<= es ls) (cursor-ret cur nil))"
  "((fx< es ls) (cursor-ret cur nil))" ""
  (("covered_delta_dropped"
    "have em : forall a b : Int, Int.emod a b = a % b := fun _ _ => rfl\n  have z : mvc_sync_sync_cursor_advance 1 (ofCursor (.mk [99] 5 2 .mvc_sync_synclive)) (ofEvent (.mvc_sync_syncwiredelta (.mk [99] 5 2 [112] .nil 1 1 []))) =\n      .pair (ofCursor (.mk [99] 5 2 (.mvc_sync_syncneedsresync 2 5))) .nil := by\n    simp [em, mvc_sync_sync_cursor_advance, mvc_sync_cursor_ret, mvc_sync_cursor_with_state,\n      mvc_sync_cursor_resync_if_live, mvc_sync_resync_max, mvc_sync_sync_max_seq, ofCursor, ofEvent, ofState, ofDelta, aFxHalf, aFxModVal]\n  have h := z.symm.trans (claim 0 (.mk [99] 5 2 .mvc_sync_synclive) (.mk [99] 5 2 [112] .nil 1 1 []) (by simp [fixCursor, fixState, alienInFix61, aFxHalf]) (by simp [fixEvent, alienInFix61, aFxHalf]) (by decide) rfl rfl (by decide))\n  simp [ofCursor, ofState, distrust] at h")))
(fault "old-generation-lowers-target" "lib/mvc/sync.aln"
  "((fx< eg dg) (cursor-with-state cur (SyncNeedsResync dg ls)))"
  "((fx< eg dg) (cursor-with-state cur (SyncNeedsResync eg es)))" ""
  (("gap_requests_resync"
    "have em : forall a b : Int, Int.emod a b = a % b := fun _ _ => rfl\n  have z : mvc_sync_sync_cursor_advance 1 (ofCursor (.mk [99] 5 2 .mvc_sync_synclive)) (ofEvent (.mvc_sync_syncwiredelta (.mk [99] 9 1 [112] .nil 1 1 []))) =\n      .pair (ofCursor (.mk [99] 5 2 (.mvc_sync_syncneedsresync 1 9))) .nil := by\n    simp [em, mvc_sync_sync_cursor_advance, mvc_sync_cursor_ret, mvc_sync_cursor_with_state,\n      mvc_sync_cursor_resync_if_live, mvc_sync_resync_max, mvc_sync_sync_max_seq, ofCursor, ofEvent, ofState, ofDelta, aFxHalf, aFxModVal]\n  refine (claim 0 (.mk [99] 5 2 .mvc_sync_synclive) (.mk [99] 9 1 [112] .nil 1 1 []) (by simp [fixCursor, fixState, alienInFix61, aFxHalf]) (by simp [fixEvent, alienInFix61, aFxHalf]) (by decide) rfl rfl (by decide)).elim (fun g w => w.elim (fun s h => ?_))\n  have e := z.symm.trans h.1\n  simp [ofCursor, ofState] at e\n  have q := h.2.1; unfold atLeast at q; simp only [] at q; omega")))
(fault "new-generation-ignored" "lib/mvc/sync.aln"
  "((fx> eg dg) (cursor-with-state cur (SyncNeedsResync eg es)))"
  "((fx> eg dg) (cursor-ret cur nil))" ""
  (("gap_requests_resync"
    "have em : forall a b : Int, Int.emod a b = a % b := fun _ _ => rfl\n  have z : mvc_sync_sync_cursor_advance 1 (ofCursor (.mk [99] 5 2 .mvc_sync_synclive)) (ofEvent (.mvc_sync_syncwiredelta (.mk [99] 1 3 [112] .nil 1 1 []))) =\n      .pair (ofCursor (.mk [99] 5 2 .mvc_sync_synclive)) .nil := by\n    simp [em, mvc_sync_sync_cursor_advance, mvc_sync_cursor_ret, mvc_sync_cursor_with_state,\n      mvc_sync_cursor_resync_if_live, mvc_sync_resync_max, mvc_sync_sync_max_seq, ofCursor, ofEvent, ofState, ofDelta, aFxHalf, aFxModVal]\n  refine (claim 0 (.mk [99] 5 2 .mvc_sync_synclive) (.mk [99] 1 3 [112] .nil 1 1 []) (by simp [fixCursor, fixState, alienInFix61, aFxHalf]) (by simp [fixEvent, alienInFix61, aFxHalf]) (by decide) rfl rfl (by decide)).elim (fun g w => w.elim (fun s h => ?_))\n  have e := z.symm.trans h.1\n  simp [ofCursor, ofState] at e")))
(fault "delta-of-other-channel-applied" "lib/mvc/sync.aln"
  "(if (not (equal (syncdelta-channel d) ch))"
  "(if (not (equal ch ch))" ""
  (("delta_applied_is_next"
    "have em : forall a b : Int, Int.emod a b = a % b := fun _ _ => rfl\n  have z : mvc_sync_sync_cursor_advance 1 (ofCursor (.mk [99] 5 2 .mvc_sync_synclive)) (ofEvent (.mvc_sync_syncwiredelta (.mk [100] 6 2 [112] .nil 1 1 []))) =\n      .pair (ofCursor (.mk [99] 6 2 .mvc_sync_synclive)) aTrue := by\n    simp [em, mvc_sync_sync_cursor_advance, mvc_sync_cursor_ret, mvc_sync_cursor_with_state,\n      mvc_sync_cursor_resync_if_live, mvc_sync_resync_max, mvc_sync_sync_max_seq, ofCursor, ofEvent, ofState, ofDelta, aFxHalf, aFxModVal]\n  refine (claim 0 (.mk [99] 5 2 .mvc_sync_synclive) (.mvc_sync_syncwiredelta (.mk [100] 6 2 [112] .nil 1 1 [])) (by simp [fixCursor, fixState, alienInFix61, aFxHalf]) (by simp [fixEvent, alienInFix61, aFxHalf]) (by decide) _ z).elim (fun d h => ?_)\n  have k := h.1; injection k with k; subst k\n  exact absurd h.2.2.1 (by decide)")
   ("unrelated_event_ignored"
    "have em : forall a b : Int, Int.emod a b = a % b := fun _ _ => rfl\n  have z : mvc_sync_sync_cursor_advance 1 (ofCursor (.mk [99] 5 2 .mvc_sync_synclive)) (ofEvent (.mvc_sync_syncwiredelta (.mk [100] 6 2 [112] .nil 1 1 []))) =\n      .pair (ofCursor (.mk [99] 6 2 .mvc_sync_synclive)) aTrue := by\n    simp [em, mvc_sync_sync_cursor_advance, mvc_sync_cursor_ret, mvc_sync_cursor_with_state,\n      mvc_sync_cursor_resync_if_live, mvc_sync_resync_max, mvc_sync_sync_max_seq, ofCursor, ofEvent, ofState, ofDelta, aFxHalf, aFxModVal]\n  have h := z.symm.trans (claim 0 (.mk [99] 5 2 .mvc_sync_synclive) (.mvc_sync_syncwiredelta (.mk [100] 6 2 [112] .nil 1 1 [])) (by simp [fixCursor, fixState, alienInFix61, aFxHalf]) (by simp [fixEvent, alienInFix61, aFxHalf]) (by decide) (by simp [unrelated]))\n  simp [ofCursor, ofState, distrust] at h")))
(fault "next-delta-not-applied" "lib/mvc/sync.aln"
  "(cursor-ret (make-synccursor ch es dg (SyncLive)) t)"
  "(cursor-ret (make-synccursor ch es dg (SyncLive)) nil)" ""
  (("next_delta_applied"
    "have g := claim 0 (.mk [99] 5 2 .mvc_sync_synclive) (.mk [99] 6 2 [112] .nil 1 1 []) (by simp [fixCursor, fixState, alienInFix61, aFxHalf]) (by decide) rfl rfl rfl rfl (by decide)\n  exact absurd (congrArg (fun v => match v with | AVal.pair _ b => aTruth b | _ => false) g) (by decide +kernel)")))
(fault "resync-revives-revoked" "lib/mvc/sync.aln"
  "((SyncRevoked) (cursor-ret cur nil))\n              ((SyncLive) (cursor-with-state cur (resync-max dg ls mg ms)))"
  "((SyncRevoked) (cursor-with-state cur (resync-max dg ls mg ms)))\n              ((SyncLive) (cursor-with-state cur (resync-max dg ls mg ms)))" ""
  (("revoked_cursor_is_final"
    "have em : forall a b : Int, Int.emod a b = a % b := fun _ _ => rfl\n  have z : mvc_sync_sync_cursor_advance 1 (ofCursor (.mk [99] 5 2 .mvc_sync_syncrevoked)) (ofEvent (.mvc_sync_syncwireresync [99] 3 1)) =\n      .pair (ofCursor (.mk [99] 5 2 (.mvc_sync_syncneedsresync 3 1))) .nil := by\n    simp [em, mvc_sync_sync_cursor_advance, mvc_sync_cursor_ret, mvc_sync_cursor_with_state,\n      mvc_sync_cursor_resync_if_live, mvc_sync_resync_max, mvc_sync_sync_max_seq, ofCursor, ofEvent, ofState, ofDelta, aFxHalf, aFxModVal]\n  have h := z.symm.trans (claim 0 (.mk [99] 5 2 .mvc_sync_syncrevoked) (.mvc_sync_syncwireresync [99] 3 1) (by simp [fixCursor, fixState, alienInFix61, aFxHalf]) (by simp [fixEvent, alienInFix61, aFxHalf]) (by decide) rfl)\n  simp [ofCursor, ofState, distrust] at h")))
(fault "corrupt-frame-forgets-position" "lib/mvc/sync.aln"
  "(SyncNeedsResync (synccursor-db-gen cur) (synccursor-last-seq cur))"
  "(SyncNeedsResync (synccursor-db-gen cur) 0)" ""
  (("corrupt_event_requests_resync"
    "have em : forall a b : Int, Int.emod a b = a % b := fun _ _ => rfl\n  have z : mvc_sync_sync_cursor_advance 1 (ofCursor (.mk [99] 5 2 .mvc_sync_synclive)) (ofEvent (.mvc_sync_syncwireinvalid [120])) =\n      .pair (ofCursor (.mk [99] 5 2 (.mvc_sync_syncneedsresync 2 0))) .nil := by\n    simp [em, mvc_sync_sync_cursor_advance, mvc_sync_cursor_ret, mvc_sync_cursor_with_state,\n      mvc_sync_cursor_resync_if_live, mvc_sync_resync_max, mvc_sync_sync_max_seq, ofCursor, ofEvent, ofState, ofDelta, aFxHalf, aFxModVal]\n  have h := z.symm.trans (claim 0 (.mk [99] 5 2 .mvc_sync_synclive) [120] (by simp [fixCursor, fixState, alienInFix61, aFxHalf]) (by decide))\n  simp [ofCursor, ofState, distrust] at h")))
(fault "impossible-resync-accepted" "lib/mvc/sync.aln"
  "((or (fx< mg 1) (fx> mg (SYNC-MAX-SEQ)) (fx< ms 0) (fx> ms (SYNC-MAX-SEQ)))"
  "((or (fx< mg 1) (fx> mg (fx+ (SYNC-MAX-SEQ) 1)) (fx< ms 0) (fx> ms (SYNC-MAX-SEQ)))" ""
  (("impossible_resync_is_corrupt"
    "have em : forall a b : Int, Int.emod a b = a % b := fun _ _ => rfl\n  have z : mvc_sync_sync_cursor_advance 1 (ofCursor (.mk [99] 5 2 .mvc_sync_synclive)) (ofEvent (.mvc_sync_syncwireresync [99] 4503599627370496 1)) =\n      .pair (ofCursor (.mk [99] 5 2 (.mvc_sync_syncneedsresync 4503599627370496 1))) .nil := by\n    simp [em, mvc_sync_sync_cursor_advance, mvc_sync_cursor_ret, mvc_sync_cursor_with_state,\n      mvc_sync_cursor_resync_if_live, mvc_sync_resync_max, mvc_sync_sync_max_seq, ofCursor, ofEvent, ofState, ofDelta, aFxHalf, aFxModVal]\n  have h := z.symm.trans (claim 0 (.mk [99] 5 2 .mvc_sync_synclive) [99] 4503599627370496 1 (by simp [fixCursor, fixState, alienInFix61, aFxHalf]) (by simp [fixEvent, alienInFix61, aFxHalf]) (by decide) rfl (by decide))\n  simp [ofCursor, ofState, distrust] at h")))
(fault "revocation-ignored" "lib/mvc/sync.aln"
  "((SyncWireRevoked _) (cursor-with-state cur (SyncRevoked)))"
  "((SyncWireRevoked _) (cursor-ret cur nil))" ""
  (("revoke_event_revokes"
    "have em : forall a b : Int, Int.emod a b = a % b := fun _ _ => rfl\n  have z : mvc_sync_sync_cursor_advance 1 (ofCursor (.mk [99] 5 2 .mvc_sync_synclive)) (ofEvent (.mvc_sync_syncwirerevoked [120])) =\n      .pair (ofCursor (.mk [99] 5 2 .mvc_sync_synclive)) .nil := by\n    simp [em, mvc_sync_sync_cursor_advance, mvc_sync_cursor_ret, mvc_sync_cursor_with_state,\n      mvc_sync_cursor_resync_if_live, mvc_sync_resync_max, mvc_sync_sync_max_seq, ofCursor, ofEvent, ofState, ofDelta, aFxHalf, aFxModVal]\n  have h := z.symm.trans (claim 0 (.mk [99] 5 2 .mvc_sync_synclive) [120] (by simp [fixCursor, fixState, alienInFix61, aFxHalf]) (by decide))\n  simp [ofCursor, ofState, distrust] at h")))
(fault "resync-lowers-target" "lib/mvc/sync.aln"
  "(if (fx> s2 s1) s2 s1)"
  "s2" ""
  (("resync_raises_target"
    "have em : forall a b : Int, Int.emod a b = a % b := fun _ _ => rfl\n  have z : mvc_sync_sync_cursor_advance 1 (ofCursor (.mk [99] 5 2 .mvc_sync_synclive)) (ofEvent (.mvc_sync_syncwireresync [99] 2 3)) =\n      .pair (ofCursor (.mk [99] 5 2 (.mvc_sync_syncneedsresync 2 3))) .nil := by\n    simp [em, mvc_sync_sync_cursor_advance, mvc_sync_cursor_ret, mvc_sync_cursor_with_state,\n      mvc_sync_cursor_resync_if_live, mvc_sync_resync_max, mvc_sync_sync_max_seq, ofCursor, ofEvent, ofState, ofDelta, aFxHalf, aFxModVal]\n  refine (claim 0 (.mk [99] 5 2 .mvc_sync_synclive) [99] 2 3 (by simp [fixCursor, fixState, alienInFix61, aFxHalf]) (by simp [fixEvent, alienInFix61, aFxHalf]) (by decide) rfl (by decide) (by simp)).elim (fun g w => w.elim (fun s h => ?_))\n  have e := z.symm.trans h.1\n  simp [ofCursor, ofState] at e\n  have q := (show atLeast g s 2 5 from h.2.2); unfold atLeast at q; omega")))
(fault "gap-moves-position" "lib/mvc/sync.aln"
  "(t (cursor-with-state cur (SyncNeedsResync dg es)))"
  "(t (cursor-ret (make-synccursor ch es dg (SyncNeedsResync dg es)) nil))" ""
  (("unapplied_event_keeps_position"
    "have em : forall a b : Int, Int.emod a b = a % b := fun _ _ => rfl\n  have z : mvc_sync_sync_cursor_advance 1 (ofCursor (.mk [99] 5 2 .mvc_sync_synclive)) (ofEvent (.mvc_sync_syncwiredelta (.mk [99] 8 2 [112] .nil 1 1 []))) =\n      .pair (ofCursor (.mk [99] 8 2 (.mvc_sync_syncneedsresync 2 8))) .nil := by\n    simp [em, mvc_sync_sync_cursor_advance, mvc_sync_cursor_ret, mvc_sync_cursor_with_state,\n      mvc_sync_cursor_resync_if_live, mvc_sync_resync_max, mvc_sync_sync_max_seq, ofCursor, ofEvent, ofState, ofDelta, aFxHalf, aFxModVal]\n  refine (claim 0 (.mk [99] 5 2 .mvc_sync_synclive) (.mvc_sync_syncwiredelta (.mk [99] 8 2 [112] .nil 1 1 [])) (by simp [fixCursor, fixState, alienInFix61, aFxHalf]) (by simp [fixEvent, alienInFix61, aFxHalf]) (by decide)).elim (fun s h => ?_)\n  rcases h with h | h\n  . have e := z.symm.trans h; simp [ofCursor] at e\n  . refine h.elim (fun n h => ?_)\n    have e := z.symm.trans h; simp at e")))
(fault "snapshot-below-target" "lib/mvc/sync.aln"
  "((and (fx= db-gen req-gen) (fx< snap-seq eff-floor))"
  "((and (fx= db-gen req-gen) (fx< snap-seq ls))" ""
  (("snapshot_never_rolls_back"
    "have em : forall a b : Int, Int.emod a b = a % b := fun _ _ => rfl\n  have z : mvc_sync_sync_cursor_apply_snapshot 1 (ofCursor (.mk [99] 5 2 (.mvc_sync_syncneedsresync 2 9))) (.str [99]) (.int 2) (.int 7) =\n      .vec [.err \"__data_13:result/result:result/ok\", ofCursor (.mk [99] 7 2 .mvc_sync_synclive)] := by\n    simp [em, mvc_sync_sync_cursor_apply_snapshot, mvc_sync_sync_cursor_reauthorize, mvc_sync_sync_err,\n      mvc_sync_sync_max_seq, ofCursor, ofState, aFxHalf, aFxModVal]\n  have h := claim 0 (.mk [99] 5 2 (.mvc_sync_syncneedsresync 2 9)) [99] 2 7 (by simp [fixCursor, fixState, alienInFix61, aFxHalf]) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) _ z\n  exact absurd (show atLeast 2 7 2 9 from h.2.2.1.2) (by unfold atLeast; decide)")))
(fault "snapshot-at-target-refused" "lib/mvc/sync.aln"
  "((and (fx= db-gen req-gen) (fx< snap-seq eff-floor))"
  "((and (fx= db-gen req-gen) (fx<= snap-seq eff-floor))" ""
  (("snapshot_accepts_current"
    "have em : forall a b : Int, Int.emod a b = a % b := fun _ _ => rfl\n  have h := claim 0 (.mk [99] 5 2 .mvc_sync_synclive) [99] 2 5 (by simp [fixCursor, fixState, alienInFix61, aFxHalf]) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by simp) (by unfold snapshotFits; decide) (by simp [floorOf, atLeast]) (by intro _ _ h; cases h)\n  simp [em, accepted, mvc_sync_sync_cursor_apply_snapshot, mvc_sync_sync_cursor_reauthorize, mvc_sync_sync_err,\n      mvc_sync_sync_max_seq, ofCursor, ofState, aFxHalf, aFxModVal] at h")))
(fault "snapshot-revives-revoked" "lib/mvc/sync.aln"
  "((SyncRevoked) (sync-err \"sync-snapshot: cursor revoked; explicit reauthorization required\"))"
  "((SyncRevoked) (res/Ok (make-synccursor ch snap-seq db-gen (SyncLive))))" ""
  (("snapshot_never_rolls_back"
    "have em : forall a b : Int, Int.emod a b = a % b := fun _ _ => rfl\n  have z : mvc_sync_sync_cursor_apply_snapshot 1 (ofCursor (.mk [99] 5 2 .mvc_sync_syncrevoked)) (.str [99]) (.int 2) (.int 7) =\n      .vec [.err \"__data_13:result/result:result/ok\", ofCursor (.mk [99] 7 2 .mvc_sync_synclive)] := by\n    simp [em, mvc_sync_sync_cursor_apply_snapshot, mvc_sync_sync_cursor_reauthorize, mvc_sync_sync_err,\n      mvc_sync_sync_max_seq, ofCursor, ofState, aFxHalf, aFxModVal]\n  have h := claim 0 (.mk [99] 5 2 .mvc_sync_syncrevoked) [99] 2 7 (by simp [fixCursor, fixState, alienInFix61, aFxHalf]) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) _ z\n  exact h.1 rfl")))
(fault "snapshot-generation-zero" "lib/mvc/sync.aln"
  "((or (fx< db-gen 1) (fx> db-gen (SYNC-MAX-SEQ)) (fx< snap-seq 0) (fx> snap-seq (SYNC-MAX-SEQ)))\n         (sync-err \"sync-snapshot"
  "((or (fx< db-gen 0) (fx> db-gen (SYNC-MAX-SEQ)) (fx< snap-seq 0) (fx> snap-seq (SYNC-MAX-SEQ)))\n         (sync-err \"sync-snapshot" ""
  (("snapshot_never_rolls_back"
    "have em : forall a b : Int, Int.emod a b = a % b := fun _ _ => rfl\n  have z : mvc_sync_sync_cursor_apply_snapshot 1 (ofCursor (.mk [99] 0 0 (.mvc_sync_syncneedsresync 0 0))) (.str [99]) (.int 0) (.int 5) =\n      .vec [.err \"__data_13:result/result:result/ok\", ofCursor (.mk [99] 5 0 .mvc_sync_synclive)] := by\n    simp [em, mvc_sync_sync_cursor_apply_snapshot, mvc_sync_sync_cursor_reauthorize, mvc_sync_sync_err,\n      mvc_sync_sync_max_seq, ofCursor, ofState, aFxHalf, aFxModVal]\n  have h := claim 0 (.mk [99] 0 0 (.mvc_sync_syncneedsresync 0 0)) [99] 0 5 (by simp [fixCursor, fixState, alienInFix61, aFxHalf]) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) _ z\n  exact absurd h.2.1.2.1 (by decide)")))
(fault "reauthorize-rolls-back" "lib/mvc/sync.aln"
  "((and (fx= db-gen dg) (fx< snap-seq ls)) (sync-err \"sync-reauth"
  "((and (fx= db-gen dg) (fx< snap-seq 0)) (sync-err \"sync-reauth" ""
  (("reauthorize_never_rolls_back"
    "have em : forall a b : Int, Int.emod a b = a % b := fun _ _ => rfl\n  have z : mvc_sync_sync_cursor_reauthorize 1 (ofCursor (.mk [99] 5 2 .mvc_sync_syncrevoked)) (.str [99]) (.int 2) (.int 3) =\n      .vec [.err \"__data_13:result/result:result/ok\", ofCursor (.mk [99] 3 2 .mvc_sync_synclive)] := by\n    simp [em, mvc_sync_sync_cursor_apply_snapshot, mvc_sync_sync_cursor_reauthorize, mvc_sync_sync_err,\n      mvc_sync_sync_max_seq, ofCursor, ofState, aFxHalf, aFxModVal]\n  have h := claim 0 (.mk [99] 5 2 .mvc_sync_syncrevoked) [99] 2 3 (by simp [fixCursor, fixState, alienInFix61, aFxHalf]) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) _ z\n  exact absurd h.2.2.1 (by unfold atLeast; decide)")))
(fault "reauthorize-without-revocation" "lib/mvc/sync.aln"
  "((not (match st ((SyncRevoked) t) (_ nil)))"
  "((match st ((SyncLive) t) (_ nil))" ""
  (("reauthorize_never_rolls_back"
    "have em : forall a b : Int, Int.emod a b = a % b := fun _ _ => rfl\n  have z : mvc_sync_sync_cursor_reauthorize 1 (ofCursor (.mk [99] 5 2 (.mvc_sync_syncneedsresync 2 9))) (.str [99]) (.int 2) (.int 9) =\n      .vec [.err \"__data_13:result/result:result/ok\", ofCursor (.mk [99] 9 2 .mvc_sync_synclive)] := by\n    simp [em, mvc_sync_sync_cursor_apply_snapshot, mvc_sync_sync_cursor_reauthorize, mvc_sync_sync_err,\n      mvc_sync_sync_max_seq, ofCursor, ofState, aFxHalf, aFxModVal]\n  have h := claim 0 (.mk [99] 5 2 (.mvc_sync_syncneedsresync 2 9)) [99] 2 9 (by simp [fixCursor, fixState, alienInFix61, aFxHalf]) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) _ z\n  exact nomatch h.1")))
(fault "reauthorize-refuses-same-position" "lib/mvc/sync.aln"
  "((and (fx= db-gen dg) (fx< snap-seq ls)) (sync-err \"sync-reauth"
  "((and (fx= db-gen dg) (fx<= snap-seq ls)) (sync-err \"sync-reauth" ""
  (("reauthorize_accepts_current"
    "have em : forall a b : Int, Int.emod a b = a % b := fun _ _ => rfl\n  have h := claim 0 (.mk [99] 5 2 .mvc_sync_syncrevoked) [99] 2 5 (by simp [fixCursor, fixState, alienInFix61, aFxHalf]) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) rfl (by unfold snapshotFits; decide) (by unfold atLeast; decide)\n  simp [em, accepted, mvc_sync_sync_cursor_apply_snapshot, mvc_sync_sync_cursor_reauthorize, mvc_sync_sync_err,\n      mvc_sync_sync_max_seq, ofCursor, ofState, aFxHalf, aFxModVal] at h")))
(control "same-events-other-order" "lib/mvc/sync.aln"
  "((SyncWireKeepalive) (cursor-ret cur nil))\n        ((SyncWireRevoked _) (cursor-with-state cur (SyncRevoked)))"
  "((SyncWireRevoked _) (cursor-with-state cur (SyncRevoked)))\n        ((SyncWireKeepalive) (cursor-ret cur nil))" ""
  (("next_delta_applied"
    "have g := claim 0 (.mk [99] 5 2 .mvc_sync_synclive) (.mk [99] 6 2 [112] .nil 1 1 []) (by simp [fixCursor, fixState, alienInFix61, aFxHalf]) (by decide) rfl rfl rfl rfl (by decide)\n  exact absurd (congrArg (fun v => match v with | AVal.pair _ b => aTruth b | _ => false) g) (by decide +kernel)")))
