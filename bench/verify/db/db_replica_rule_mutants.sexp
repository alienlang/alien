;; Production faults for bench/verify/db/DbReplicaRuleProofs.lean.
;; (kind id file needle replacement mode ((claim tactics) ...)); see bench/verify/bound/check-bound-extraction.aln.
(fault "fence-skips-an-epoch" "lib/db/dist_mods/replica_rule.aln"
  "(t (fx+ e 1))))\n"
  "(t (fx+ e 2))))\n" ""
  (("fence_epoch_rises"
    "have g := claim 0 0 2 (by unfold num; omega) (by unfold num; omega) (by decide)\n  revert g; decide")))
(fault "fence-keeps-the-epoch" "lib/db/dist_mods/replica_rule.aln"
  "((fx> want e) want)"
  "((fx>= want e) want)" ""
  (("fence_epoch_rises"
    "have g := claim 3 3 3 (by unfold num; omega) (by unfold num; omega) (by decide)\n  revert g; decide")))
(fault "fence-ignores-the-wish" "lib/db/dist_mods/replica_rule.aln"
  "((fx> want e) want)"
  "((fx> want e) (fx+ e 1))" ""
  (("fence_epoch_rises"
    "have g := claim 3 9 4 (by unfold num; omega) (by unfold num; omega) (by decide)\n  revert g; decide")))
(fault "fence-leaves-the-range" "lib/db/dist_mods/replica_rule.aln"
  "(def epoch-limit () -> i64 1048575)"
  "(def epoch-limit () -> i64 1048576)" ""
  (("fence_epoch_rises"
    "have g := claim 1048000 1048575 1048575 (by unfold num; omega) (by unfold num; omega) (by decide)\n  revert g; decide")))
(fault "largest-step-is-refused" "lib/db/dist_mods/replica_rule.aln"
  "(fx> want (fx+ e 65536)) (fx>= want (epoch-limit)) (fx>="
  "(fx>= want (fx+ e 65536)) (fx>= want (epoch-limit)) (fx>=" ""
  (("fence_epoch_refuses_only_the_range"
    "have g := claim 0 65536 (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "any-step-is-allowed" "lib/db/dist_mods/replica_rule.aln"
  "(fx> want (fx+ e 65536)) (fx>= want (epoch-limit))"
  "(fx>= want (epoch-limit))" ""
  (("fence_epoch_rises"
    "have g := claim 0 65537 65537 (by unfold num; omega) (by unfold num; omega) (by decide)\n  revert g; decide")))
(fault "catching-up-uses-an-epoch-each-time" "lib/db/dist_mods/replica_rule.aln"
  "((fx> want (fx+ e 65536)) (fx+ e 65536)) (t e)"
  "((fx> want (fx+ e 65536)) (fx+ e 65536)) (t (fx+ e 1))" ""
  (("catching_up_stops_below_the_target"
    "have g := claim 5 6 6 (by unfold num; omega) (by unfold num; omega) (by omega) (by omega) (by omega) (by decide)\n  revert g; decide")))
(fault "catching-up-goes-as-far-as-the-target" "lib/db/dist_mods/replica_rule.aln"
  "((fx> want (fx+ e 65536)) (fx+ e 65536)) (t e)"
  "((fx>= want (fx+ e 65536)) (fx+ e 65536)) (t e)" ""
  (("catching_up_stops_below_the_target"
    "have g := claim 0 65536 65536 (by unfold num; omega) (by unfold num; omega) (by omega) (by omega) (by omega) (by decide)\n  revert g; decide")))
(fault "catching-up-takes-one-large-step" "lib/db/dist_mods/replica_rule.aln"
  "((fx> want (fx+ e 65536)) (fx+ e 65536)) (t e)"
  "((fx> want (fx+ e 65536)) (fx- want 1)) (t e)" ""
  (("catching_up_stops_below_the_target"
    "have g := claim 0 200000 199999 (by unfold num; omega) (by unfold num; omega) (by omega) (by omega) (by omega) (by decide)\n  revert g; decide")))
(fault "catching-up-leaves-the-range" "lib/db/dist_mods/replica_rule.aln"
  "(cond ((or (fx< e 0) (fx>= want (epoch-limit))) -1) ((fx> want"
  "(cond ((fx< e 0) -1) ((fx> want" ""
  (("catching_up_is_refused_outside_the_range"
    "have g := claim 3 1048575 (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "number-alone-decides" "lib/db/dist_mods/replica_rule.aln"
  "(or (fx> h h2) (and (fx= h h2) (fx>= n n2)))"
  "(fx>= n n2)" ""
  (("older_log_never_covers"
    "exact claim 1 5 2 0 (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by decide) (by decide)")))
(fault "epoch-alone-decides" "lib/db/dist_mods/replica_rule.aln"
  "(or (fx> h h2) (and (fx= h h2) (fx>= n n2)))"
  "(fx>= h h2)" ""
  (("longer_log_covers_in_one_epoch"
    "have g := claim 1 0 5 (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "equal-logs-refuse-each-other" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= h h2) (fx>= n n2))"
  "(and (fx= h h2) (fx> n n2))" ""
  (("log_order_is_total"
    "have g := claim 1 1 1 1 (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")
   ("longer_log_covers_in_one_epoch"
    "have g := claim 1 1 1 (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "epoch-is-promised-twice" "lib/db/dist_mods/replica_rule.aln"
  "(fx> want e) (fx= (fence-epoch e want) want)"
  "(fx>= want e) (fx< want (epoch-limit))" ""
  (("epoch_is_promised_once"
    "exact claim 3 1 1 3 2 1 (-1) true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by decide) (by decide)")))
(fault "leader-promises" "lib/db/dist_mods/replica_rule.aln"
  "(and known (not (fx= led e)) (fx>= e 0)"
  "(and known (fx>= e 0)" ""
  (("leader_promises_nothing"
    "exact claim 3 1 1 4 2 1 true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by decide)")))
(fault "longer-log-gets-the-promise" "lib/db/dist_mods/replica_rule.aln"
  "(log-covers-p ch cn h n)"
  "(fx>= cn n)" ""
  (("candidate_has_what_its_voter_has"
    "have g := claim 3 2 1 4 1 5 (-1) 2 1 true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by decide) (by decide) (by decide)\n  revert g; decide")))
(fault "later-epoch-gets-every-promise" "lib/db/dist_mods/replica_rule.aln"
  "(log-covers-p ch cn h n)"
  "(fx>= ch h)" ""
  (("candidate_has_what_its_voter_has"
    "have g := claim 3 2 3 4 2 1 (-1) 2 3 true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by decide) (by decide) (by decide)\n  revert g; decide")))
(fault "unknown-data-is-equal-data" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= cn n) (or (fx= n 0) same))"
  "(fx= cn n)" ""
  (("unknown_history_promises_exactly"
    "have g := claim 3 (-1) 2 4 (-1) 2 (-1) true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by decide)\n  revert g; decide")))
(fault "unknown-data-of-another-length" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= cn n) (or (fx= n 0) same))"
  "(or (fx= n 0) same)" ""
  (("unknown_history_promises_exactly"
    "have g := claim 3 (-1) 2 4 (-1) 1 (-1) true true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by decide)\n  revert g; decide")))
(fault "empty-ones-elect-nobody" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= cn n) (or (fx= n 0) same))"
  "(and (fx> cn 0) (fx= cn n) same)" ""
  (("unknown_history_promises_exactly"
    "have g := claim 3 (-1) 0 4 (-1) 0 (-1) true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by decide)\n  revert g; decide")))
(fault "promise-without-asking-again" "lib/db/dist_mods/replica_rule.aln"
  "(and known (not (fx= led e)) (fx>= e 0)"
  "(and (not (fx= led e)) (fx>= e 0)" ""
  (("unknown_history_promises_exactly"
    "have g := claim 3 (-1) 0 4 (-1) 0 (-1) false false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by decide)\n  revert g; decide")))
(fault "first-epoch-is-no-history" "lib/db/dist_mods/replica_rule.aln"
  "(if (or (fx>= h 0) (fx>= ch 0))"
  "(if (or (fx> h 0) (fx>= ch 0))" ""
  (("known_history_promises_exactly"
    "have g := claim 0 0 1 1 (-1) 1 (-1) true true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by decide)\n  revert g; decide")))
(fault "another-directory-speaks" "lib/db/dist_mods/replica_rule.aln"
  "(and (not (fx= grp 0)) (not (fx= want 0)) (fx= grp mine) (fx= want id))"
  "(and (not (fx= grp 0)) (not (fx= want 0)) (fx= grp mine))" ""
  (("member_is_a_directory_of_the_group"
    "have g := claim 5 5 8 7 (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "another-group-speaks" "lib/db/dist_mods/replica_rule.aln"
  "(and (not (fx= grp 0)) (not (fx= want 0)) (fx= grp mine) (fx= want id))"
  "(and (not (fx= grp 0)) (not (fx= want 0)) (fx= want id))" ""
  (("member_is_a_directory_of_the_group"
    "have g := claim 5 6 8 8 (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "directory-without-an-id-speaks" "lib/db/dist_mods/replica_rule.aln"
  "(and (not (fx= grp 0)) (not (fx= want 0)) (fx= grp mine) (fx= want id))"
  "(and (not (fx= grp 0)) (fx= grp mine) (fx= want id))" ""
  (("member_is_a_directory_of_the_group"
    "have g := claim 5 5 0 0 (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "group-without-an-id-speaks" "lib/db/dist_mods/replica_rule.aln"
  "(and (not (fx= grp 0)) (not (fx= want 0)) (fx= grp mine) (fx= want id))"
  "(and (not (fx= want 0)) (fx= grp mine) (fx= want id))" ""
  (("member_is_a_directory_of_the_group"
    "have g := claim 0 0 8 8 (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "start-over-entries" "lib/db/dist_mods/replica_rule.aln"
  "((and (fx= e 0) (fx< h 0) (fx= n 0)) 2)"
  "((and (fx= e 0) (fx< h 0)) 2)" ""
  (("start_is_taken_by_who_has_nothing"
    "have g := claim 0 (-1) 3 false false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "start-over-a-promise" "lib/db/dist_mods/replica_rule.aln"
  "((and (fx= e 0) (fx< h 0) (fx= n 0)) 2)"
  "((and (fx< h 0) (fx= n 0)) 2)" ""
  (("start_is_taken_by_who_has_nothing"
    "have g := claim 5 (-1) 0 false false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "start-over-a-history" "lib/db/dist_mods/replica_rule.aln"
  "((and (fx= e 0) (fx< h 0) (fx= n 0)) 2)"
  "((and (fx= e 0) (fx= n 0)) 2)" ""
  (("start_is_taken_by_who_has_nothing"
    "have g := claim 0 0 0 false false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "start-is-stored-again" "lib/db/dist_mods/replica_rule.aln"
  "(cond (same (if alike 1 0))"
  "(cond (same (if alike 2 0))" ""
  (("repeated_start_is_confirmed"
    "have g := claim 0 (-1) 0 true true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")
   ("start_is_taken_by_who_has_nothing"
    "have g := claim 0 (-1) 0 true true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "another-list-under-the-same-id" "lib/db/dist_mods/replica_rule.aln"
  "(cond (same (if alike 1 0))"
  "(cond (same 1)" ""
  (("repeated_start_is_confirmed"
    "have g := claim 0 (-1) 0 true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "half-is-a-majority" "lib/db/dist_mods/replica_rule.aln"
  "(fx> votes (fx- members votes))"
  "(fx>= votes (fx- members votes))" ""
  (("primaries_share_a_voter"
    "have g := claim 0 2 0 2 (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by omega) (by decide) (by decide)\n  revert g; decide")
   ("settled_log_is_on_a_majority"
    "have g := claim 4 4 4 2 5 0 2 true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")
   ("settled_log_meets_every_later_vote"
    "have g := claim 4 4 4 2 5 0 2 0 2 true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by omega) (by decide) (by decide)\n  revert g; decide")))
(fault "any-answer-is-enough" "lib/db/dist_mods/replica_rule.aln"
  "(and member (backed-p promises t members))"
  "(and member (fx>= promises 0))" ""
  (("winner_has_a_majority"
    "have g := claim 0 3 0 0 true true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")
   ("primaries_share_a_voter"
    "have g := claim 0 3 1 3 (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by omega) (by decide) (by decide)\n  revert g; decide")
   ("settled_log_meets_every_later_vote"
    "have g := claim 4 4 4 2 5 1 3 0 3 true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by omega) (by decide) (by decide)\n  revert g; decide")))
(fault "any-answer-of-the-old-list-is-enough" "lib/db/dist_mods/replica_rule.aln"
  "member2 (backed-p promises2 t members2)"
  "member2 (fx>= promises2 0)" ""
  (("winner_has_a_majority"
    "have g := claim 0 0 0 3 false false true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "candidate-forgets-itself" "lib/db/dist_mods/replica_rule.aln"
  "(backed-p promises t members)"
  "(backed-p promises nil members)" ""
  (("winner_has_a_majority"
    "have g := claim 1 3 0 0 true true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "outsider-leads" "lib/db/dist_mods/replica_rule.aln"
  "(or (and member (backed-p promises t members))"
  "(or (backed-p promises t members)" ""
  (("winner_has_a_majority"
    "have g := claim 0 1 0 0 false true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "outsider-leads-by-the-old-list" "lib/db/dist_mods/replica_rule.aln"
  "(and (not pending) member2 (backed-p"
  "(and (not pending) (backed-p" ""
  (("winner_has_a_majority"
    "have g := claim 0 0 0 1 false false false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "old-list-elects-behind-an-announcement" "lib/db/dist_mods/replica_rule.aln"
  "(and (not pending) member2 (backed-p"
  "(and member2 (backed-p" ""
  (("winner_has_a_majority"
    "have g := claim 0 0 0 1 false true true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "old-list-elects-nobody" "lib/db/dist_mods/replica_rule.aln"
  "(and (not pending) member2 (backed-p"
  "(and pending member2 (backed-p" ""
  (("winner_has_a_majority"
    "have g := claim 0 0 0 1 false false true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "last-of-three-reads-alone" "lib/db/dist_mods/replica_rule.aln"
  "((and pair (fx>= h 0)) 1)"
  "((fx>= h 0) 1)" ""
  (("only_a_pair_reads_alone"
    "have g := claim 1 1 3 1 1 3 false false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "emptied-replica-reads-alone" "lib/db/dist_mods/replica_rule.aln"
  "((and pair (fx>= h 0)) 1)"
  "(pair 1)" ""
  (("only_a_pair_reads_alone"
    "have g := claim 1 (-1) 0 1 (-1) 0 false true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "candidate-has-promised-another-one" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= e we) (fx= h wh) (fx= n wn))"
  "(and (fx= h wh) (fx= n wn))" ""
  (("winner_leads_with_the_log_it_showed"
    "have g := claim 3 1 1 2 1 1 true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "candidate-has-another-history" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= e we) (fx= h wh) (fx= n wn))"
  "(and (fx= e we) (fx= n wn))" ""
  (("winner_leads_with_the_log_it_showed"
    "have g := claim 3 2 1 3 1 1 true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "candidate-has-another-length" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= e we) (fx= h wh) (fx= n wn))"
  "(and (fx= e we) (fx= h wh))" ""
  (("winner_leads_with_the_log_it_showed"
    "have g := claim 3 1 2 3 1 1 true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "loser-leads" "lib/db/dist_mods/replica_rule.aln"
  "(won 2) ((and pair"
  "(t 2) ((and pair" ""
  (("winner_leads_with_the_log_it_showed"
    "have g := claim 3 1 1 3 1 1 false false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "attach-without-a-promise" "lib/db/dist_mods/replica_rule.aln"
  "(cond ((or (not (fx= led e)) (not (fx= fe e))) 0)"
  "(cond ((not (fx= led e)) 0)" ""
  (("follower_has_the_same_log"
    "have g := claim 5 5 4 2 3 6 5 1 false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "follower-is-longer" "lib/db/dist_mods/replica_rule.aln"
  "(if (fx<= fn n) 2 0)"
  "2" ""
  (("follower_has_the_same_log"
    "have g := claim 5 5 4 2 3 5 5 9 false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "attach-by-number" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= fh base) (if"
  "(and t (if" ""
  (("follower_had_the_old_log"
    "have g := claim 5 5 4 2 3 5 1 2 false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "old-log-longer-than-it-was" "lib/db/dist_mods/replica_rule.aln"
  "(if (fx>= base 0) (fx<= fn start)"
  "(if (fx>= base 0) (fx<= fn n)" ""
  (("follower_had_the_old_log"
    "have g := claim 5 5 4 2 3 5 4 3 false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "unknown-log-by-number" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= fn start) (or (fx= start 0) same))"
  "(fx= fn start)" ""
  (("follower_had_the_old_log"
    "have g := claim 5 5 (-1) 2 3 5 (-1) 2 false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "unknown-log-is-shorter" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= fn start) (or (fx= start 0) same))"
  "(and (fx<= fn start) (or (fx= start 0) same))" ""
  (("follower_had_the_old_log"
    "have g := claim 5 5 (-1) 2 3 5 (-1) 1 true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "empty-log-needs-a-digest" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= fn start) (or (fx= start 0) same))"
  "(and (fx= fn start) same)" ""
  (("follower_had_the_old_log"
    "have g := claim 5 5 (-1) 0 0 5 (-1) 0 false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "entry-of-another-log" "lib/db/dist_mods/replica_rule.aln"
  "(if (and (fx>= h 0) (fx= pe h) (fx= seq (fx+ n 1))) 1 0)"
  "(if (and (fx>= h 0) (fx= seq (fx+ n 1))) 1 0)" ""
  (("entry_extends_its_own_log"
    "have g := claim 3 2 1 3 2 1 3 (-1) true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "entry-leaves-a-gap" "lib/db/dist_mods/replica_rule.aln"
  "(if (and (fx>= h 0) (fx= pe h) (fx= seq (fx+ n 1))) 1 0)"
  "(if (and (fx>= h 0) (fx= pe h) (fx> seq n)) 1 0)" ""
  (("entry_extends_its_own_log"
    "have g := claim 3 3 1 3 5 3 3 (-1) true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "entry-without-a-history" "lib/db/dist_mods/replica_rule.aln"
  "(if (and (fx>= h 0) (fx= pe h) (fx= seq (fx+ n 1))) 1 0)"
  "(if (and (fx= pe h) (fx= seq (fx+ n 1))) 1 0)" ""
  (("entry_extends_its_own_log"
    "have g := claim 3 (-1) 1 3 2 (-1) 3 (-1) true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "frame-of-an-older-primary" "lib/db/dist_mods/replica_rule.aln"
  "(or (not known) (fx= led e) (not (fx= fe e)))"
  "(or (not known) (fx= led e) (fx> fe e))" ""
  (("entry_extends_its_own_log"
    "have g := claim 3 1 1 2 2 1 3 (-1) true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")
   ("history_changes_with_the_whole_log"
    "have g := claim 3 1 1 2 1 1 0 (-1) true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "frame-is-taken-without-asking-again" "lib/db/dist_mods/replica_rule.aln"
  "(or (not known) (fx= led e) (not (fx= fe e)))"
  "(or (fx= led e) (not (fx= fe e)))" ""
  (("entry_extends_its_own_log"
    "have g := claim 3 3 1 3 2 3 3 (-1) false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")
   ("history_changes_with_the_whole_log"
    "have g := claim 3 1 1 3 1 1 0 (-1) false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "leader-takes-frames" "lib/db/dist_mods/replica_rule.aln"
  "(or (not known) (fx= led e) (not (fx= fe e)))"
  "(or (not known) (not (fx= fe e)))" ""
  (("entry_extends_its_own_log"
    "have g := claim 3 3 1 3 2 3 3 3 true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")
   ("repeated_epoch_is_confirmed"
    "have g := claim 3 3 1 3 1 2 0 3 true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "epoch-taken-with-a-part" "lib/db/dist_mods/replica_rule.aln"
  "((and (fx= pe h) (fx= seq n)) 2)"
  "((fx= pe h) 2)" ""
  (("history_changes_with_the_whole_log"
    "have g := claim 3 1 1 3 2 1 0 (-1) true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "epoch-taken-by-number" "lib/db/dist_mods/replica_rule.aln"
  "((and (fx= pe h) (fx= seq n)) 2)"
  "((fx= seq n) 2)" ""
  (("history_changes_with_the_whole_log"
    "have g := claim 3 1 2 3 2 2 0 (-1) true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "epoch-confirmed-with-a-part" "lib/db/dist_mods/replica_rule.aln"
  "(if (fx<= seq n) 3 0)"
  "3" ""
  (("repeated_epoch_is_confirmed"
    "have g := claim 3 3 1 3 2 1 0 (-1) true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "answer-about-another-log-counts" "lib/db/dist_mods/replica_rule.aln"
  "(and known (fx= fe e) (fx= fh e))"
  "(and known (fx= fe e))" ""
  (("answer_is_about_the_log_of_the_epoch"
    "have g := claim 4 4 3 true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "answer-of-another-epoch-counts" "lib/db/dist_mods/replica_rule.aln"
  "(and known (fx= fe e) (fx= fh e))"
  "(and known (fx= fh e))" ""
  (("answer_is_about_the_log_of_the_epoch"
    "have g := claim 4 5 4 true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "promise-counts-without-asking-again" "lib/db/dist_mods/replica_rule.aln"
  "(and known (fx= who me) (fx= w we))"
  "(and (fx= who me) (fx= w we))" ""
  (("promise_answers_the_question"
    "have g := claim 7 7 3 3 false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "promise-for-an-older-question-counts" "lib/db/dist_mods/replica_rule.aln"
  "(and known (fx= who me) (fx= w we))"
  "(and known (fx= who me))" ""
  (("promise_answers_the_question"
    "have g := claim 7 7 3 2 true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "answer-counts-without-asking-again" "lib/db/dist_mods/replica_rule.aln"
  "(and known (fx= fe e) (fx= fh e))"
  "(and (fx= fe e) (fx= fh e))" ""
  (("answer_is_about_the_log_of_the_epoch"
    "have g := claim 4 4 4 false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "older-entries-count-as-settled" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= led e) (fx= h e) (fx>= upto start)"
  "(and (fx= led e) (fx>= upto start)" ""
  (("settled_log_is_on_a_majority"
    "have g := claim 4 4 3 2 5 1 3 true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "removed-primary-counts-itself" "lib/db/dist_mods/replica_rule.aln"
  "(backed-p followers member members)"
  "(backed-p followers t members)" ""
  (("settled_log_is_on_a_majority"
    "have g := claim 4 4 4 2 5 0 1 false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "stored-before-a-majority" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= led e) (fx= h e) member (fx= opened e) (not moving))"
  "(and (fx= led e) (fx= h e) member (not moving))" ""
  (("nothing_is_stored_too_early"
    "have g := claim 4 4 4 (-1) true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "stored-behind-an-open-move" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= led e) (fx= h e) member (fx= opened e) (not moving))"
  "(and (fx= led e) (fx= h e) member (fx= opened e))" ""
  (("nothing_is_stored_too_early"
    "have g := claim 4 4 4 4 true true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "stored-by-an-outsider" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= led e) (fx= h e) member (fx= opened e) (not moving))"
  "(and (fx= led e) (fx= h e) (fx= opened e) (not moving))" ""
  (("nothing_is_stored_too_early"
    "have g := claim 4 4 4 4 false false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "stored-under-an-old-history" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= led e) (fx= h e) member (fx= opened e) (not moving))"
  "(and (fx= led e) member (fx= opened e) (not moving))" ""
  (("nothing_is_stored_too_early"
    "have g := claim 4 4 3 4 true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "announced-change-leaves-a-pair" "lib/db/dist_mods/replica_rule.aln"
  "(and member (fx= launched 2) (fx= changes 0) (not pending))"
  "(and member (fx= launched 2) (fx= changes 0))" ""
  (("pair_ends_with_a_change"
    "have g := claim 2 0 true true (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "changed-group-is-a-pair" "lib/db/dist_mods/replica_rule.aln"
  "(and member (fx= launched 2) (fx= changes 0) (not pending))"
  "(and member (fx= launched 2) (not pending))" ""
  (("pair_ends_with_a_change"
    "have g := claim 2 1 true false (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "every-group-is-a-pair" "lib/db/dist_mods/replica_rule.aln"
  "(and member (fx= launched 2) (fx= changes 0) (not pending))"
  "(and member (fx= changes 0) (not pending))" ""
  (("pair_ends_with_a_change"
    "have g := claim 3 0 true false (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "outsider-is-one-of-a-pair" "lib/db/dist_mods/replica_rule.aln"
  "(and member (fx= launched 2) (fx= changes 0) (not pending))"
  "(and (fx= launched 2) (fx= changes 0) (not pending))" ""
  (("pair_ends_with_a_change"
    "have g := claim 2 0 false false (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "one-of-two-goes-on-alone" "lib/db/dist_mods/replica_rule.aln"
  "(and pair (not other) (or (fx>= h 0) (fx> n 0)) (fx>= (fence-epoch e 0) 0))"
  "(and pair (or (fx>= h 0) (fx> n 0)) (fx>= (fence-epoch e 0) 0))" ""
  (("last_of_a_pair_goes_on_alone"
    "have g := claim 2 2 5 true true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "any-last-one-goes-on-alone" "lib/db/dist_mods/replica_rule.aln"
  "(and pair (not other) (or (fx>= h 0) (fx> n 0)) (fx>= (fence-epoch e 0) 0))"
  "(and (not other) (or (fx>= h 0) (fx> n 0)) (fx>= (fence-epoch e 0) 0))" ""
  (("last_of_a_pair_goes_on_alone"
    "have g := claim 2 2 5 false false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "last-epoch-goes-on-alone" "lib/db/dist_mods/replica_rule.aln"
  "(and pair (not other) (or (fx>= h 0) (fx> n 0)) (fx>= (fence-epoch e 0) 0))"
  "(and pair (not other) (or (fx>= h 0) (fx> n 0)))" ""
  (("last_of_a_pair_goes_on_alone"
    "have g := claim 1048574 2 5 true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "empty-directory-goes-on-alone" "lib/db/dist_mods/replica_rule.aln"
  "(and pair (not other) (or (fx>= h 0) (fx> n 0)) (fx>= (fence-epoch e 0) 0))"
  "(and pair (not other) (fx>= (fence-epoch e 0) 0))" ""
  (("last_of_a_pair_goes_on_alone"
    "have g := claim 0 (-1) 0 true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "old-directory-is-empty" "lib/db/dist_mods/replica_rule.aln"
  "(and pair (not other) (or (fx>= h 0) (fx> n 0)) (fx>= (fence-epoch e 0) 0))"
  "(and pair (not other) (fx>= h 0) (fx>= (fence-epoch e 0) 0))" ""
  (("last_of_a_pair_goes_on_alone"
    "have g := claim 2 (-1) 5 true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "old-directory-knows-only-its-equals" "lib/db/dist_mods/replica_rule.aln"
  "(if (or (fx>= h 0) (fx>= ch 0)) (log-covers-p"
  "(if (fx>= h 0) (log-covers-p" ""
  (("unknown_history_promises_exactly"
    "have g := claim 3 (-1) 2 4 1 5 (-1) true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by decide)\n  revert g; decide")))
(fault "data-under-an-old-history" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= h e) (install-p"
  "(and (install-p" ""
  (("data_goes_only_to_older_logs"
    "have g := claim 4 3 7 0 0 0 (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "data-over-a-later-promise" "lib/db/dist_mods/replica_rule.aln"
  "(install-p t fe fh fn -1 e h n)"
  "(log-covers-p h n fh fn)" ""
  (("data_goes_only_to_older_logs"
    "have g := claim 1 1 1 2 1 1 (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "data-over-a-better-log" "lib/db/dist_mods/replica_rule.aln"
  "(install-p t fe fh fn -1 e h n)"
  "(fx>= e fe)" ""
  (("data_goes_only_to_older_logs"
    "have g := claim 1 1 1 1 1 2 (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "gift-that-is-refused" "lib/db/dist_mods/replica_rule.aln"
  "(install-p t fe fh fn -1 e h n)"
  "(or (fx= fe 3) (install-p t fe fh fn -1 e h n))" ""
  (("given_copy_can_be_installed"
    "have g := claim 2 2 9 3 1 1 (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by decide)\n  revert g; decide")))
(fault "copy-undoes-a-promise" "lib/db/dist_mods/replica_rule.aln"
  "(not (fx= led e)) (fx>= fe e) (fx>= fh 0)"
  "(not (fx= led e)) (fx>= fh 0)" ""
  (("copy_undoes_neither_promise_nor_log"
    "have g := claim 1 0 0 0 0 1 (-1) true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "copy-undoes-newer-entries" "lib/db/dist_mods/replica_rule.aln"
  "(fx>= fh 0) (log-covers-p fh fn h n))"
  "(fx>= fh 0) (fx>= fh h))" ""
  (("copy_undoes_neither_promise_nor_log"
    "have g := claim 0 0 2 0 0 1 (-1) true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "copy-without-a-history" "lib/db/dist_mods/replica_rule.aln"
  "(fx>= fe e) (fx>= fh 0) (log-covers-p"
  "(fx>= fe e) (log-covers-p" ""
  (("copy_undoes_neither_promise_nor_log"
    "have g := claim 0 (-1) 0 0 (-1) 1 (-1) true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "copy-under-a-leader" "lib/db/dist_mods/replica_rule.aln"
  "(and known (not (fx= led e)) (fx>= fe e)"
  "(and known (fx>= fe e)" ""
  (("copy_undoes_neither_promise_nor_log"
    "have g := claim 1 1 0 1 1 1 1 true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "copy-for-another-directory" "lib/db/dist_mods/replica_rule.aln"
  "(and known (not (fx= led e)) (fx>= fe e)"
  "(and (not (fx= led e)) (fx>= fe e)" ""
  (("copy_undoes_neither_promise_nor_log"
    "have g := claim 0 (-1) 0 0 0 1 (-1) false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "copy-only-of-a-later-epoch" "lib/db/dist_mods/replica_rule.aln"
  "(not (fx= led e)) (fx>= fe e)"
  "(not (fx= led e)) (fx> fe e)" ""
  (("copy_undoes_neither_promise_nor_log"
    "have g := claim 1 0 0 1 1 1 (-1) true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "negative-epoch-is-raised" "lib/db/dist_mods/replica_rule.aln"
  "(cond ((or (fx< e 0) (fx> want"
  "(cond ((or (fx> want" ""
  (("fence_epoch_refuses_only_the_range"
    "have g := claim (-1) 0 (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "more-votes-than-members" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx<= votes members) (fx> votes"
  "(and t (fx> votes" ""
  (("settled_log_is_on_a_majority"
    "have g := claim 4 4 4 2 5 5 3 false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "change-without-a-majority" "lib/db/dist_mods/replica_rule.aln"
  "(cond ((not settled) 0) (quit 3)"
  "(cond (quit 3)" ""
  (("change_follows_its_announcement"
    "have g := claim false true false\n  revert g; decide")
   ("announcement_is_withdrawn_on_demand"
    "have g := claim false true true\n  revert g; decide")))
(fault "blank-replica-becomes-a-member" "lib/db/dist_mods/replica_rule.aln"
  "(quit 3) (ready 2)"
  "(quit 3) (t 2)" ""
  (("change_follows_its_announcement"
    "have g := claim true false false\n  revert g; decide")))
(fault "given-up-change-is-made" "lib/db/dist_mods/replica_rule.aln"
  "(quit 3) (ready 2)"
  "(ready 2) (quit 3)" ""
  (("change_follows_its_announcement"
    "have g := claim true true true\n  revert g; decide")
   ("announcement_is_withdrawn_on_demand"
    "have g := claim true true true\n  revert g; decide")))
(fault "taken-back-without-a-majority" "lib/db/dist_mods/replica_rule.aln"
  "(and settled (not pending))"
  "(not pending)" ""
  (("last_change_can_be_taken_back"
    "have g := claim false false\n  revert g; decide")))
(fault "taken-back-behind-an-announcement" "lib/db/dist_mods/replica_rule.aln"
  "(and settled (not pending))"
  "settled" ""
  (("last_change_can_be_taken_back"
    "have g := claim true true\n  revert g; decide")))
(fault "announcement-without-a-majority" "lib/db/dist_mods/replica_rule.aln"
  "(settled 1) (t 0)"
  "(t 1)" ""
  (("one_valid_change_at_a_time"
    "have g := claim false false true false false\n  revert g; decide")))
(fault "two-changes-at-once" "lib/db/dist_mods/replica_rule.aln"
  "(cond (pending 0) ((if add"
  "(cond ((if add" ""
  (("one_valid_change_at_a_time"
    "have g := claim true true true false false\n  revert g; decide")))
(fault "member-is-added-again" "lib/db/dist_mods/replica_rule.aln"
  "((if add listed (or (not listed) self)) -1)"
  "((if add nil (or (not listed) self)) -1)" ""
  (("one_valid_change_at_a_time"
    "have g := claim true false true true false\n  revert g; decide")
   ("impossible_change_is_refused"
    "have g := claim true false true true false\n  revert g; decide")))
(fault "primary-removes-itself" "lib/db/dist_mods/replica_rule.aln"
  "((if add listed (or (not listed) self)) -1)"
  "((if add listed (not listed)) -1)" ""
  (("one_valid_change_at_a_time"
    "have g := claim true false false true true\n  revert g; decide")))
(fault "long-old-log-is-refused" "lib/db/dist_mods/replica_rule.aln"
  "(if (fx>= base 0) (fx<= fn start)"
  "(if (fx>= base 0) (and (fx< fn 1000000) (fx<= fn start))" ""
  (("follower_had_the_old_log"
    "have g := claim 5 5 4 1000000 1000000 5 4 1000000 false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "large-unknown-data-is-refused" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= cn n) (or (fx= n 0) same))"
  "(and (fx= cn n) (fx< n 1000000) (or (fx= n 0) same))" ""
  (("unknown_history_promises_exactly"
    "have g := claim 3 (-1) 1000000 4 (-1) 1000000 (-1) true true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by decide)\n  revert g; decide")))
(fault "unknown-answer" "lib/db/dist_mods/replica_rule.aln"
  "(fx= seq n)) 2)\n          (t 0)))"
  "(fx= seq n)) 2)\n          (t 4)))" ""
  (("every_other_answer_is_no"
    "have k : db_replica_rule_take_code (aBool true) (AVal.int 3) (AVal.int 1) (AVal.int 1) (AVal.int (-1)) (AVal.int 3) (AVal.int 5) (AVal.int 1) (AVal.int 0) = AVal.int 4 := by decide\n  have g := (claim (-1) 3 1 1 0 3 5 1 false true false false false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)).2.2.1\n  rw [k] at g\n  cases g with\n  | intro c g =>\n    have i := g.1\n    injection i with i\n    omega")))
(fault "candidate-keeps-its-epoch" "lib/db/dist_mods/replica_rule.aln"
  "(fence-epoch e (if (fx>= seen (fx+ e 65536)) (fx+ e 65536) (fx+ seen 1)))"
  "(if (fx> e 0) e (fence-epoch e (fx+ seen 1)))" ""
  (("candidate_takes_a_new_epoch"
    "have g := claim 1 0 1 (by unfold num; omega) (by unfold num; omega) (by omega) (by decide)\n  revert g; decide")))
(fault "candidate-ignores-what-it-has-seen" "lib/db/dist_mods/replica_rule.aln"
  "(fence-epoch e (if (fx>= seen (fx+ e 65536)) (fx+ e 65536) (fx+ seen 1)))"
  "(fence-epoch e 0)" ""
  (("candidate_takes_a_new_epoch"
    "have g := claim 0 5 1 (by unfold num; omega) (by unfold num; omega) (by omega) (by decide)\n  revert g; decide")))
(fault "candidate-far-behind-is-refused" "lib/db/dist_mods/replica_rule.aln"
  "(fence-epoch e (if (fx>= seen (fx+ e 65536)) (fx+ e 65536) (fx+ seen 1)))"
  "(fence-epoch e (fx+ seen 1))" ""
  (("candidacy_is_refused_at_the_end_of_the_range"
    "have g := claim 0 200000 (by unfold num; omega) (by unfold num; omega) (by omega)\n  revert g; decide")))
(fault "candidate-at-the-largest-step-is-refused" "lib/db/dist_mods/replica_rule.aln"
  "(fx>= seen (fx+ e 65536))"
  "(fx> seen (fx+ e 65536))" ""
  (("candidacy_is_refused_at_the_end_of_the_range"
    "have g := claim 0 65536 (by unfold num; omega) (by unfold num; omega) (by omega)\n  revert g; decide")))
(fault "candidate-far-behind-makes-small-steps" "lib/db/dist_mods/replica_rule.aln"
  "(fence-epoch e (if (fx>= seen (fx+ e 65536)) (fx+ e 65536) (fx+ seen 1)))"
  "(fence-epoch e (if (fx>= seen (fx+ e 65536)) 0 (fx+ seen 1)))" ""
  (("candidate_takes_a_new_epoch"
    "have g := claim 0 200000 1 (by unfold num; omega) (by unfold num; omega) (by omega) (by decide)\n  revert g; decide")))
(fault "promise-for-another-candidate-counts" "lib/db/dist_mods/replica_rule.aln"
  "(and known (fx= who me) (fx= w we))"
  "(and known (fx= w we))" ""
  (("promise_answers_the_question"
    "have g := claim 7 8 3 3 true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "former-primary-never-promises" "lib/db/dist_mods/replica_rule.aln"
  "(and known (not (fx= led e)) (fx>= e 0)"
  "(and known (fx< led 0) (fx>= e 0)" ""
  (("known_history_promises_exactly"
    "have g := claim 3 1 1 4 2 1 1 true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by decide)\n  revert g; decide")
   ("later_epoch_ends_the_role"
    "have g := (claim 1 3 1 0 0 0 0 0 0 1 4 2 1 true false false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by omega)).2.2.2.1\n  revert g; decide")))
(fault "former-primary-never-follows" "lib/db/dist_mods/replica_rule.aln"
  "(or (not known) (fx= led e) (not (fx= fe e)))"
  "(or (not known) (fx>= led 0) (not (fx= fe e)))" ""
  (("entry_extends_its_own_log"
    "have g := claim 3 3 1 3 2 3 3 1 true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")
   ("later_epoch_ends_the_role"
    "have g := (claim 1 3 3 0 0 0 0 1 0 2 3 3 3 true false false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by omega)).2.2.2.2.1\n  revert g; decide")))
(fault "former-primary-takes-no-copy" "lib/db/dist_mods/replica_rule.aln"
  "(and known (not (fx= led e)) (fx>= fe e)"
  "(and known (fx< led 0) (fx>= fe e)" ""
  (("copy_undoes_neither_promise_nor_log"
    "have g := claim 3 1 0 3 3 1 1 true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")
   ("later_epoch_ends_the_role"
    "have g := (claim 1 3 1 0 0 0 0 0 0 0 3 3 1 true false false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by omega)).2.2.2.2.2\n  revert g; decide")))
(fault "epoch-behind-the-range-leads" "lib/db/dist_mods/replica_rule.aln"
  "(fx>= e (epoch-limit)) (not (and (fx= e we)"
  "nil (not (and (fx= e we)" ""
  (("winner_leads_with_the_log_it_showed"
    "have g := claim 1048575 1 1 1048575 1 1 true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "epoch-before-the-range-leads" "lib/db/dist_mods/replica_rule.aln"
  "(or (fx< e 1) (fx>= e (epoch-limit))"
  "(or nil (fx>= e (epoch-limit))" ""
  (("winner_leads_with_the_log_it_showed"
    "have g := claim 0 (-1) 0 0 (-1) 0 true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "epoch-before-the-range-reads" "lib/db/dist_mods/replica_rule.aln"
  "(or (fx< e 1) (fx>= e (epoch-limit))"
  "(or (and won (fx< e 1)) (fx>= e (epoch-limit))" ""
  (("only_a_pair_reads_alone"
    "have g := claim 0 1 1 0 1 1 false true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "first-epoch-is-not-led" "lib/db/dist_mods/replica_rule.aln"
  "(or (fx< e 1) (fx>= e (epoch-limit))"
  "(or (fx< e 2) (fx>= e (epoch-limit))" ""
  (("winner_leads_with_the_log_it_showed"
    "have g := claim 1 (-1) 0 1 (-1) 0 true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "last-epoch-is-not-led" "lib/db/dist_mods/replica_rule.aln"
  "(fx>= e (epoch-limit)) (not (and (fx= e we)"
  "(fx>= (fx+ e 1) (epoch-limit)) (not (and (fx= e we)" ""
  (("winner_leads_with_the_log_it_showed"
    "have g := claim 1048574 1 1 1048574 1 1 true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "follower-attaches-others" "lib/db/dist_mods/replica_rule.aln"
  "(cond ((or (not (fx= led e)) (not (fx= fe e))) 0)"
  "(cond ((not (fx= fe e)) 0)" ""
  (("follower_has_the_same_log"
    "have g := claim (-1) 5 4 2 3 5 5 1 false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")
   ("later_epoch_ends_the_role"
    "have g := (claim 4 5 5 2 3 1 3 5 4 3 5 5 1 true false false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by omega)).2.2.1\n  revert g; decide")))
(fault "follower-settles" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= led e) (fx= h e) (fx>= upto start) (backed-p followers member members))"
  "(and (fx= h e) (fx>= upto start) (backed-p followers member members))" ""
  (("settled_log_is_on_a_majority"
    "have g := claim (-1) 4 4 2 5 1 3 true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")
   ("later_epoch_ends_the_role"
    "have g := (claim 4 5 5 2 3 1 3 5 4 3 5 5 1 true false false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by omega)).1\n  revert g; decide")))
(fault "older-entries-by-themselves" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= led e) (fx= h e) (fx>= upto start) (backed-p followers member members))"
  "(and (fx= led e) (fx= h e) (backed-p followers member members))" ""
  (("settled_log_is_on_a_majority"
    "have g := claim 4 4 4 2 1 1 3 true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "nothing-from-before-is-settled" "lib/db/dist_mods/replica_rule.aln"
  "(fx>= upto start)"
  "(fx> upto start)" ""
  (("settled_log_is_on_a_majority"
    "have g := claim 4 4 4 2 2 1 3 true (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "stored-by-a-follower" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= led e) (fx= h e) member (fx= opened e) (not moving))"
  "(and (fx= h e) member (fx= opened e) (not moving))" ""
  (("nothing_is_stored_too_early"
    "have g := claim (-1) 4 4 4 true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(fault "stored-since-an-earlier-epoch" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= led e) (fx= h e) member (fx= opened e) (not moving))"
  "(and (fx= led e) (fx= h e) member (fx>= opened 0) (not moving))" ""
  (("nothing_is_stored_too_early"
    "have g := claim 4 4 4 2 true false (by unfold num; omega) (by unfold num; omega) (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
(control "same-pair-other-order" "lib/db/dist_mods/replica_rule.aln"
  "(and member (fx= launched 2) (fx= changes 0) (not pending))"
  "(and member (fx= changes 0) (fx= launched 2) (not pending))" ""
  (("pair_ends_with_a_change"
    "have g := claim 2 1 true false (by unfold num; omega) (by unfold num; omega)\n  revert g; decide")))
