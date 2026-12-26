;; Production faults for bench/verify/db/DbProtocolGuardProofs.lean.
;; (kind id file needle replacement mode ((claim tactics) ...)); see bench/verify/bound/check-bound-extraction.aln.
(fault "prepared-counts-as-committed" "lib/db/dist_mods/protocol_guard.aln"
  "((fx= status 0) 1) (routed 0) (t -1)"
  "((fx<= status 1) 1) (routed 0) (t -1)" ""
  (("commits_when_primary_committed"
    "have g := claim 1 true (by unfold fix aFxHalf; omega)\n  simp [db_protocol_guard_resolve_by_status, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl] at g")))
(fault "unreachable-primary-aborts" "lib/db/dist_mods/protocol_guard.aln"
  "((fx= status 0) 1) (routed 0) (t -1)"
  "((fx= status 0) 1) (routed 0) (t 0)" ""
  (("unreachable_primary_leaves_in_doubt"
    "have g := claim 1 (by unfold fix aFxHalf; omega) (by decide)\n  simp [db_protocol_guard_resolve_by_status, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl] at g")))
(fault "reachable-primary-not-asked" "lib/db/dist_mods/protocol_guard.aln"
  "((fx= status 0) 1) (routed 0) (t -1)"
  "((fx= status 0) 1) (routed -1) (t -1)" ""
  (("routed_primary_is_asked"
    "have g := claim 1 (by unfold fix aFxHalf; omega) (by decide)\n  simp [db_protocol_guard_resolve_by_status, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl] at g")))
(fault "unavailable-reply-aborts" "lib/db/dist_mods/protocol_guard.aln"
  "(cond ((fx= reply 0) 0) ((and again (fx= reply 3)) 2) (t -1))"
  "(cond ((fx<= reply 0) 0) ((and again (fx= reply 3)) 2) (t -1))" ""
  (("aborts_only_when_confirmed"
    "have g := claim (-1) true (by unfold fix aFxHalf; omega)\n  revert g; decide")))
(fault "refused-abort-commits" "lib/db/dist_mods/protocol_guard.aln"
  "(cond ((fx= reply 0) 0) ((and again (fx= reply 3)) 2) (t -1))"
  "(cond ((fx= reply 0) 0) ((fx= reply 3) 1) (t -1))" ""
  (("abort_reply_never_commits"
    "have g := claim 3 true (by unfold fix aFxHalf; omega)\n  revert g; decide")))
(fault "refused-abort-rereads-forever" "lib/db/dist_mods/protocol_guard.aln"
  "(cond ((fx= reply 0) 0) ((and again (fx= reply 3)) 2) (t -1))"
  "(cond ((fx= reply 0) 0) ((fx= reply 3) 2) (t -1))" ""
  (("refused_abort_rereads_once"
    "have g := claim 3 false (by unfold fix aFxHalf; omega)\n  revert g; decide")))
(fault "uncertain-reply-aborts" "lib/db/dist_mods/protocol_guard.aln"
  "(cond ((fx= reply 0) 0) ((and again (fx= reply 3)) 2) (t -1))"
  "(cond ((fx= reply 0) 0) ((and again (fx= reply 3)) 2) (t 0))" ""
  (("uncertain_reply_leaves_in_doubt"
    "have g := claim 4 true (by unfold fix aFxHalf; omega) (by decide) (by decide)\n  revert g; decide")))
(fault "half-is-a-quorum" "lib/db/dist_mods/protocol_guard.aln"
  "(fx> (fx+ followers 1) (fx- rf (fx+ followers 1)))"
  "(fx>= (fx+ followers 1) (fx- rf (fx+ followers 1)))" ""
  (("quorum_iff_strict_majority"
    "have g := claim 1 4 (by decide) (by decide) (by decide) (by unfold fix aFxHalf; omega)\n  simp [db_protocol_guard_quorum_p, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl] at g")
   ("quorums_intersect"
    "have g := claim 1 1 4 (by decide) (by decide) (by decide) (by unfold fix aFxHalf; omega) (by simp [db_protocol_guard_quorum_p, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl]) (by simp [db_protocol_guard_quorum_p, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl])\n  exact absurd g (by decide)")))
(fault "isolated-primary-reports-success" "lib/db/dist_mods/protocol_guard.aln"
  "(or (fx= status 0) (fx= op 34))"
  "(fx= op 34)" ""
  (("isolated_primary_never_reports_success"
    "have g := claim 3 0 3 (by unfold fix aFxHalf; omega) (by decide) (by decide) (by unfold fix aFxHalf; omega) (by decide)\n  revert g; decide")))
(fault "isolated-primary-refuses-an-abort" "lib/db/dist_mods/protocol_guard.aln"
  "(or (fx= status 0) (fx= op 34))"
  "(fx= status 0)" ""
  (("isolated_primary_never_answers_an_abort"
    "have g := claim 3 0 3 (by unfold fix aFxHalf; omega) (by decide) (by decide) (by unfold fix aFxHalf; omega) (by decide)\n  revert g; decide")))
(fault "majority-not-enough" "lib/db/dist_mods/protocol_guard.aln"
  "(if (and (needs-quorum-p op status) (not (quorum-p followers rf))) 4 status)"
  "(if (and (needs-quorum-p op status) (fx> rf 1)) 4 status)" ""
  (("quorum_status_is_reported"
    "have g := claim 3 0 1 3 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by decide) (by decide) (by decide) (by unfold fix aFxHalf; omega) (by decide)\n  revert g; decide")))
(fault "isolated-primary-hides-failures" "lib/db/dist_mods/protocol_guard.aln"
  "(or (fx= status 0) (fx= op 34))"
  "(or (fx>= status 0) (fx= op 34))" ""
  (("failure_status_is_kept"
    "have g := claim 3 3 0 3 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by decide) (by decide) (by decide) (by unfold fix aFxHalf; omega) (by decide) (by decide)\n  revert g; decide")))
(fault "majority-asked-for-every-answer" "lib/db/dist_mods/protocol_guard.aln"
  "(if (and (needs-quorum-p op status) (not (quorum-p followers rf))) 4 status)"
  "(if (not (quorum-p followers rf)) 4 status)" ""
  (("uncounted_followers_do_not_matter"
    "have g := claim 3 3 0 3 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by decide) (by decide) (by decide) (by unfold fix aFxHalf; omega) (by decide)\n  revert g; decide")))
(control "same-status-other-order" "lib/db/dist_mods/protocol_guard.aln"
  "(or (fx= status 0) (fx= op 34))"
  "(or (fx= op 34) (fx= status 0))" ""
  (("isolated_primary_never_reports_success"
    "have g := claim 3 0 3 (by unfold fix aFxHalf; omega) (by decide) (by decide) (by unfold fix aFxHalf; omega) (by decide)\n  revert g; decide")))
