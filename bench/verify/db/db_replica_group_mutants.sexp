;; Production faults for bench/verify/db/DbReplicaGroupProofs.lean: each is refuted by a run of a group that loses something.
;; (kind id file needle replacement mode ((claim tactics) ...)); see bench/verify/bound/check-bound-extraction.aln.
(fault "epoch-is-promised-twice" "lib/db/dist_mods/replica_rule.aln"
  "(fx> want e) (fx= (fence-epoch e want) want)"
  "(fx>= want e) (fx< want (epoch-limit))" "lemmas"
  (("an_epoch_has_one_primary"
    "exact doubles (start 5 [1, 2, 3]) [.stand 1 1, .promise 2 0, .promise 3 0, .lead 1 0 [(2, 2), (3, 3)] [] true false, .rename 2 1, .rename 3 1, .answer 2, .answer 3, .acknowledge 1 [(2, 2), (3, 3)] true, .crash 1, .stand 2 2, .stand 3 2, .promise 1 1, .promise 1 0, .lead 2 1 [(1, 1)] [] true false, .lead 3 0 [(1, 1)] [] true false] 2 3 (by decide) (claim _)")))
(fault "fence-keeps-the-epoch" "lib/db/dist_mods/replica_rule.aln"
  "((fx> want e) want)"
  "((fx>= want e) want)" "lemmas"
  (("an_epoch_has_one_primary"
    "exact doubles (start 5 [1, 2, 3]) [.stand 1 1, .promise 2 0, .promise 3 0, .lead 1 0 [(2, 2), (3, 3)] [] true false, .rename 2 1, .rename 3 1, .answer 2, .answer 3, .acknowledge 1 [(2, 2), (3, 3)] true, .crash 1, .stand 2 2, .promise 3 0, .stand 3 2, .promise 1 0, .lead 2 1 [(3, 3)] [] true false, .lead 3 0 [(1, 1)] [] true false] 2 3 (by decide) (claim _)")))
(fault "longer-log-gets-the-promise" "lib/db/dist_mods/replica_rule.aln"
  "(log-covers-p ch cn h n)"
  "(fx>= cn n)" "lemmas"
  (("acknowledged_is_kept"
    "exact loses (start 5 [1, 2, 3]) [.stand 1 1, .promise 2 0, .promise 3 0, .lead 1 0 [(2, 2), (3, 3)] [] true false, .rename 2 1, .rename 3 1, .answer 2, .answer 3, .acknowledge 1 [(2, 2), (3, 3)] true, .write 1 5, .write 1 6, .stand 2 2, .promise 3 0, .lead 2 0 [(3, 3)] [] true false, .rename 3 2, .answer 3, .acknowledge 2 [(3, 3)] true, .write 2 9, .take 3 2, .answer 3, .acknowledge 2 [(3, 3)] true, .stand 1 3, .promise 3 0, .lead 1 0 [(3, 3)] [] true false] 0 1 (by decide) (claim _)")))
(fault "number-alone-decides" "lib/db/dist_mods/replica_rule.aln"
  "(or (fx> h h2) (and (fx= h h2) (fx>= n n2)))"
  "(fx>= n n2)" "lemmas"
  (("acknowledged_is_kept"
    "exact loses (start 5 [1, 2, 3]) [.stand 1 1, .promise 2 0, .promise 3 0, .lead 1 0 [(2, 2), (3, 3)] [] true false, .rename 2 1, .rename 3 1, .answer 2, .answer 3, .acknowledge 1 [(2, 2), (3, 3)] true, .write 1 5, .write 1 6, .stand 2 2, .promise 3 0, .lead 2 0 [(3, 3)] [] true false, .rename 3 2, .answer 3, .acknowledge 2 [(3, 3)] true, .write 2 9, .take 3 2, .answer 3, .acknowledge 2 [(3, 3)] true, .stand 1 3, .promise 3 0, .lead 1 0 [(3, 3)] [] true false] 0 1 (by decide) (claim _)")))
(fault "later-epoch-gets-every-promise" "lib/db/dist_mods/replica_rule.aln"
  "(log-covers-p ch cn h n)"
  "(fx>= ch h)" "lemmas"
  (("acknowledged_is_kept"
    "exact loses (start 5 [1, 2, 3]) [.stand 1 1, .promise 2 0, .promise 3 0, .lead 1 0 [(2, 2), (3, 3)] [] true false, .rename 2 1, .rename 3 1, .answer 2, .answer 3, .acknowledge 1 [(2, 2), (3, 3)] true, .write 1 7, .take 2 1, .answer 2, .acknowledge 1 [(2, 2)] true, .stand 3 2, .promise 2 0, .lead 3 0 [(2, 2)] [] true false] 0 3 (by decide) (claim _)")))
(fault "equal-logs-refuse-each-other" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= h h2) (fx>= n n2))"
  "(and (fx= h h2) (fx> n n2))" "lemmas"
  (("a_group_works"
    "revert claim; decide")
   ("a_power_failure_loses_nothing"
    "revert claim; decide")))
(fault "empty-ones-elect-nobody" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= cn n) (or (fx= n 0) same))"
  "(and (fx> cn 0) (fx= cn n) same)" "lemmas"
  (("a_group_works"
    "revert claim; decide")))
(fault "half-is-a-majority" "lib/db/dist_mods/replica_rule.aln"
  "(fx> votes (fx- members votes))"
  "(fx>= votes (fx- members votes))" "lemmas"
  (("acknowledged_is_kept"
    "exact loses (start 5 [1, 2]) [.stand 1 1, .promise 2 0, .lead 1 0 [(2, 2)] [] true false, .rename 2 1, .answer 2, .acknowledge 1 [(2, 2)] true, .write 1 7, .acknowledge 1 [] true, .stand 2 2, .lead 2 0 [] [] true false] 0 2 (by decide) (claim _)")
   ("all_acknowledgements_agree"
    "exact forks (start 5 [1, 2]) [.stand 1 1, .promise 2 0, .lead 1 0 [(2, 2)] [] true false, .rename 2 1, .answer 2, .acknowledge 1 [(2, 2)] true, .write 1 7, .acknowledge 1 [] true, .stand 2 2, .lead 2 0 [] [] true false, .acknowledge 2 [] true, .write 2 8, .acknowledge 2 [] true] 0 2 (by decide) (claim _)")))
(fault "any-answer-is-enough" "lib/db/dist_mods/replica_rule.aln"
  "(and member (backed-p promises t members))"
  "(and member (fx>= promises 0))" "lemmas"
  (("acknowledged_is_kept"
    "exact loses (start 5 [1, 2, 3]) [.stand 1 1, .promise 2 0, .promise 3 0, .lead 1 0 [(2, 2), (3, 3)] [] true false, .rename 2 1, .rename 3 1, .answer 2, .answer 3, .acknowledge 1 [(2, 2), (3, 3)] true, .write 1 7, .take 2 1, .answer 2, .acknowledge 1 [(2, 2)] true, .stand 3 2, .lead 3 0 [] [] true false] 0 3 (by decide) (claim _)")))
(fault "candidate-forgets-itself" "lib/db/dist_mods/replica_rule.aln"
  "(backed-p promises t members)"
  "(backed-p promises nil members)" "lemmas"
  (("a_group_works"
    "revert claim; decide")))
(fault "outsider-leads" "lib/db/dist_mods/replica_rule.aln"
  "(or (and member (backed-p promises t members)) (and (not pending) member2 (backed-p promises2 t members2)))"
  "(or (backed-p promises t members) (and (not pending) member2 (backed-p promises2 t members2)))" "lemmas"
  (("acknowledged_is_kept"
    "exact loses (start 5 [1, 2, 3]) [.stand 2 1, .promise 1 0, .promise 3 0, .lead 2 0 [(1, 1), (3, 3)] [] true false, .rename 1 1, .rename 3 1, .answer 1, .answer 3, .acknowledge 2 [(1, 1), (3, 3)] true, .give 2, .install 4 0, .write 2 7, .take 3 1, .answer 3, .acknowledge 2 [(3, 3)] true, .stand 4 2, .promise 1 0, .lead 4 0 [(1, 1)] [] false false] 0 4 (by decide) (claim _)")))
(fault "outsider-leads-by-the-old-list" "lib/db/dist_mods/replica_rule.aln"
  "(or (and member (backed-p promises t members)) (and (not pending) member2 (backed-p promises2 t members2)))"
  "(or (and member (backed-p promises t members)) (and (not pending) (backed-p promises2 t members2)))" "lemmas"
  (("acknowledged_is_kept"
    "exact loses (start 5 [1, 2, 3]) [.stand 2 1, .promise 1 0, .promise 3 0, .lead 2 0 [(1, 1), (3, 3)] [] true false, .rename 1 1, .rename 3 1, .answer 1, .answer 3, .acknowledge 2 [(1, 1), (3, 3)] true, .give 2, .install 4 0, .write 2 7, .take 3 1, .answer 3, .acknowledge 2 [(3, 3)] true, .stand 4 2, .promise 1 0, .lead 4 0 [] [(1, 1)] false false] 0 4 (by decide) (claim _)")))
(fault "old-list-elects-behind-an-announcement" "lib/db/dist_mods/replica_rule.aln"
  "(or (and member (backed-p promises t members)) (and (not pending) member2 (backed-p promises2 t members2)))"
  "(or (and member (backed-p promises t members)) (and member2 (backed-p promises2 t members2)))" "lemmas"
  (("acknowledged_is_kept"
    "exact loses (start 5 [1]) [.stand 1 1, .lead 1 0 [] [] true false, .acknowledge 1 [] true, .announce 1 2 true, .give 1, .install 2 0, .answer 2, .change 1 [] true, .take 2 1, .answer 2, .acknowledge 1 [(2, 2)] true, .announce 1 3 true, .take 2 1, .answer 2, .crash 1, .stand 2 2, .promise 1 0, .lead 2 0 [(1, 1)] [] true false, .rename 1 2, .answer 1, .change 2 [(1, 1)] true, .give 2, .install 3 0, .answer 3, .acknowledge 2 [(3, 3)] true, .write 2 7, .take 3 2, .answer 3, .acknowledge 2 [(3, 3)] true, .stand 1 3, .lead 1 0 [] [] false true] 0 1 (by decide) (claim _)")))
(fault "old-list-elects-nobody" "lib/db/dist_mods/replica_rule.aln"
  "(or (and member (backed-p promises t members)) (and (not pending) member2 (backed-p promises2 t members2)))"
  "(and member (backed-p promises t members))" "lemmas"
  (("a_change_is_taken_back"
    "revert claim; decide")))
(fault "change-is-never-taken-back" "lib/db/dist_mods/replica_rule.aln"
  "(and settled (not pending))"
  "(and settled pending)" "lemmas"
  (("a_change_is_taken_back"
    "revert claim; decide")))
(fault "candidate-has-promised-another-one" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= e we) (fx= h wh) (fx= n wn))"
  "(and (fx= h wh) (fx= n wn))" "lemmas"
  (("an_epoch_has_one_primary"
    "exact doubles (start 5 [1, 2, 3]) [.stand 1 1, .promise 2 0, .promise 3 0, .lead 1 0 [(2, 2), (3, 3)] [] true false, .rename 2 1, .rename 3 1, .answer 2, .answer 3, .acknowledge 1 [(2, 2), (3, 3)] true, .crash 1, .stand 2 2, .stand 3 3, .promise 2 0, .promise 1 1, .lead 2 1 [(1, 1)] [] true false, .lead 3 0 [(2, 2)] [] true false] 2 3 (by decide) (claim _)")))
(fault "epoch-taken-with-a-part" "lib/db/dist_mods/replica_rule.aln"
  "((and (fx= pe h) (fx= seq n)) 2)"
  "((fx= pe h) 2)" "lemmas"
  (("acknowledged_is_kept"
    "exact loses (start 5 [1, 2, 3]) [.stand 1 1, .promise 2 0, .promise 3 0, .lead 1 0 [(2, 2), (3, 3)] [] true false, .rename 2 1, .rename 3 1, .answer 2, .answer 3, .acknowledge 1 [(2, 2), (3, 3)] true, .write 1 7, .take 2 1, .answer 2, .acknowledge 1 [(2, 2)] true, .stand 2 2, .promise 3 0, .lead 2 0 [(3, 3)] [] true false, .rename 3 2, .stand 3 3, .crash 1, .promise 1 0, .lead 3 0 [(1, 1)] [] true false] 0 3 (by decide) (claim _)")))
(fault "epoch-taken-by-number" "lib/db/dist_mods/replica_rule.aln"
  "((and (fx= pe h) (fx= seq n)) 2)"
  "((fx= seq n) 2)" "lemmas"
  (("acknowledged_is_kept"
    "exact loses (start 5 [1, 2, 3]) [.stand 1 1, .promise 2 0, .promise 3 0, .lead 1 0 [(2, 2), (3, 3)] [] true false, .rename 2 1, .rename 3 1, .answer 2, .answer 3, .acknowledge 1 [(2, 2), (3, 3)] true, .write 1 5, .stand 2 2, .promise 3 0, .lead 2 0 [(3, 3)] [] true false, .rename 3 2, .answer 3, .acknowledge 2 [(3, 3)] true, .write 2 9, .take 3 2, .answer 3, .acknowledge 2 [(3, 3)] true, .stand 3 3, .crash 1, .promise 1 0, .lead 3 0 [(1, 1)] [] true false, .rename 1 3, .stand 1 4, .crash 2, .promise 2 0, .lead 1 0 [(2, 2)] [] true false] 0 1 (by decide) (claim _)")))
(fault "answer-about-another-log-counts" "lib/db/dist_mods/replica_rule.aln"
  "(and known (fx= fe e) (fx= fh e))"
  "(and known (fx= fe e))" "lemmas"
  (("acknowledged_is_kept"
    "exact loses (start 5 [1, 2, 3]) [.stand 1 1, .promise 2 0, .promise 3 0, .lead 1 0 [(2, 2), (3, 3)] [] true false, .rename 2 1, .rename 3 1, .answer 2, .answer 3, .acknowledge 1 [(2, 2), (3, 3)] true, .write 1 5, .stand 2 2, .promise 3 0, .lead 2 0 [(3, 3)] [] true false, .fence 1 2, .answer 1, .acknowledge 2 [(1, 1)] true, .write 2 9, .acknowledge 2 [(1, 1)] true, .stand 1 3, .promise 3 0, .lead 1 0 [(3, 3)] [] true false] 0 1 (by decide) (claim _)")))
(fault "copy-undoes-a-promise" "lib/db/dist_mods/replica_rule.aln"
  "(not (fx= led e)) (fx>= fe e) (fx>= fh 0)"
  "(not (fx= led e)) (fx>= fh 0)" "lemmas"
  (("acknowledged_is_kept"
    "exact loses (start 5 [1, 2, 3]) [.stand 1 1, .promise 2 0, .promise 3 0, .lead 1 0 [(2, 2), (3, 3)] [] true false, .rename 2 1, .rename 3 1, .answer 2, .answer 3, .acknowledge 1 [(2, 2), (3, 3)] true, .write 1 7, .give 1, .stand 2 2, .promise 3 0, .install 3 0, .answer 3, .acknowledge 1 [(3, 3)] true, .lead 2 0 [(3, 3)] [] true false] 0 2 (by decide) (claim _)")))
(fault "copy-undoes-newer-entries" "lib/db/dist_mods/replica_rule.aln"
  "(fx>= fh 0) (log-covers-p fh fn h n))"
  "(fx>= fh 0) (fx>= fh h))" "lemmas"
  (("acknowledged_is_kept"
    "exact loses (start 5 [1, 2, 3]) [.stand 1 1, .promise 2 0, .promise 3 0, .lead 1 0 [(2, 2), (3, 3)] [] true false, .rename 2 1, .rename 3 1, .answer 2, .answer 3, .acknowledge 1 [(2, 2), (3, 3)] true, .give 1, .write 1 7, .take 2 1, .answer 2, .acknowledge 1 [(2, 2)] true, .install 2 0, .stand 3 2, .promise 2 0, .lead 3 0 [(2, 2)] [] true false] 0 3 (by decide) (claim _)")))
(fault "change-without-a-majority" "lib/db/dist_mods/replica_rule.aln"
  "(cond ((not settled) 0) (quit 3)"
  "(cond (quit 3)" "lemmas"
  (("acknowledged_is_kept"
    "exact loses (start 5 [1, 2, 3]) [.stand 1 1, .promise 2 0, .promise 3 0, .lead 1 0 [(2, 2), (3, 3)] [] true false, .rename 2 1, .rename 3 1, .answer 2, .answer 3, .acknowledge 1 [(2, 2), (3, 3)] true, .announce 1 3 false, .change 1 [] true, .announce 1 2 false, .change 1 [] true, .write 1 7, .acknowledge 1 [] true, .stand 2 2, .promise 3 0, .lead 2 0 [(3, 3)] [] true false] 0 2 (by decide) (claim _)")))
(fault "another-directory-speaks" "lib/db/dist_mods/replica_rule.aln"
  "(and (not (fx= grp 0)) (not (fx= want 0)) (fx= grp mine) (fx= want id))"
  "(and (not (fx= grp 0)) (not (fx= want 0)) (fx= grp mine))" "lemmas"
  (("acknowledged_is_kept"
    "exact loses (start 5 [1, 2, 3]) [.stand 1 1, .promise 2 0, .promise 3 0, .lead 1 0 [(2, 2), (3, 3)] [] true false, .rename 2 1, .rename 3 1, .answer 2, .answer 3, .acknowledge 1 [(2, 2), (3, 3)] true, .stand 2 2, .promise 3 0, .write 1 7, .give 1, .install 4 0, .answer 4, .acknowledge 1 [(3, 4)] true, .lead 2 0 [(3, 3)] [] true false] 0 2 (by decide) (claim _)")))
(fault "another-group-speaks" "lib/db/dist_mods/replica_rule.aln"
  "(and (not (fx= grp 0)) (not (fx= want 0)) (fx= grp mine) (fx= want id))"
  "(and (not (fx= grp 0)) (not (fx= want 0)) (fx= want id))" "lemmas"
  (("each_group_keeps_what_it_has_acknowledged"
    "exact mislays [.start 1 (start 5 [1, 2, 3]), .start 2 (start 5 [1, 2, 3]), .start 3 (start 5 [1, 2, 3]), .act (start 5 [1, 2, 3]) (.stand 1 1), .act (start 5 [1, 2, 3]) (.promise 3 0), .act (start 5 [1, 2, 3]) (.lead 1 0 [(3, 3)] [] true false), .act (start 5 [1, 2, 3]) (.rename 3 1), .act (start 5 [1, 2, 3]) (.answer 3), .act (start 5 [1, 2, 3]) (.acknowledge 1 [(3, 3)] true), .act (start 5 [1, 2, 3]) (.write 1 7), .start 2 (start 6 [2, 4, 9]), .start 4 (start 6 [2, 4, 9]), .start 9 (start 6 [2, 4, 9]), .act (start 6 [2, 4, 9]) (.stand 4 1), .act (start 6 [2, 4, 9]) (.promise 2 0), .act (start 6 [2, 4, 9]) (.lead 4 0 [(2, 2)] [] true false), .act (start 5 [1, 2, 3]) (.rename 2 1), .act (start 5 [1, 2, 3]) (.take 2 1), .act (start 6 [2, 4, 9]) (.answer 2), .act (start 6 [2, 4, 9]) (.acknowledge 4 [(2, 2)] true), .act (start 6 [2, 4, 9]) (.write 4 8), .act (start 6 [2, 4, 9]) (.acknowledge 4 [(2, 2)] true), .act (start 6 [2, 4, 9]) (.crash 4), .act (start 6 [2, 4, 9]) (.stand 2 2), .act (start 6 [2, 4, 9]) (.promise 9 0), .act (start 6 [2, 4, 9]) (.lead 2 0 [(9, 9)] [] true false)] (start 6 [2, 4, 9]) 0 2 (by decide) claim")))
(fault "frame-is-taken-without-asking-again" "lib/db/dist_mods/replica_rule.aln"
  "(or (not known) (fx= led e) (not (fx= fe e)))"
  "(or (fx= led e) (not (fx= fe e)))" "lemmas"
  (("each_group_keeps_what_it_has_acknowledged"
    "exact mislays [.start 1 (start 5 [1, 2, 3]), .start 2 (start 5 [1, 2, 3]), .start 3 (start 5 [1, 2, 3]), .act (start 5 [1, 2, 3]) (.stand 1 1), .act (start 5 [1, 2, 3]) (.promise 3 0), .act (start 5 [1, 2, 3]) (.lead 1 0 [(3, 3)] [] true false), .act (start 5 [1, 2, 3]) (.rename 3 1), .act (start 5 [1, 2, 3]) (.answer 3), .act (start 5 [1, 2, 3]) (.acknowledge 1 [(3, 3)] true), .act (start 5 [1, 2, 3]) (.write 1 7), .start 2 (start 6 [2, 4, 9]), .start 4 (start 6 [2, 4, 9]), .start 9 (start 6 [2, 4, 9]), .act (start 6 [2, 4, 9]) (.stand 4 1), .act (start 6 [2, 4, 9]) (.promise 2 0), .act (start 6 [2, 4, 9]) (.lead 4 0 [(2, 2)] [] true false), .act (start 5 [1, 2, 3]) (.rename 2 1), .act (start 5 [1, 2, 3]) (.take 2 1), .act (start 6 [2, 4, 9]) (.answer 2), .act (start 6 [2, 4, 9]) (.acknowledge 4 [(2, 2)] true), .act (start 6 [2, 4, 9]) (.write 4 8), .act (start 6 [2, 4, 9]) (.acknowledge 4 [(2, 2)] true), .act (start 6 [2, 4, 9]) (.crash 4), .act (start 6 [2, 4, 9]) (.stand 2 2), .act (start 6 [2, 4, 9]) (.promise 9 0), .act (start 6 [2, 4, 9]) (.lead 2 0 [(9, 9)] [] true false)] (start 6 [2, 4, 9]) 0 2 (by decide) claim")))
(fault "copy-is-taken-without-asking-again" "lib/db/dist_mods/replica_rule.aln"
  "(and known (not (fx= led e)) (fx>= fe e)"
  "(and (not (fx= led e)) (fx>= fe e)" "lemmas"
  (("each_group_keeps_what_it_has_acknowledged"
    "exact mislays [.start 1 (start 5 [1, 2, 3]), .start 2 (start 5 [1, 2, 3]), .start 3 (start 5 [1, 2, 3]), .act (start 5 [1, 2, 3]) (.stand 1 1), .act (start 5 [1, 2, 3]) (.promise 3 0), .act (start 5 [1, 2, 3]) (.lead 1 0 [(3, 3)] [] true false), .act (start 5 [1, 2, 3]) (.rename 3 1), .act (start 5 [1, 2, 3]) (.answer 3), .act (start 5 [1, 2, 3]) (.acknowledge 1 [(3, 3)] true), .act (start 5 [1, 2, 3]) (.write 1 7), .start 2 (start 6 [2, 4, 9]), .start 4 (start 6 [2, 4, 9]), .start 9 (start 6 [2, 4, 9]), .act (start 6 [2, 4, 9]) (.stand 4 1), .act (start 6 [2, 4, 9]) (.promise 9 0), .act (start 6 [2, 4, 9]) (.lead 4 0 [(9, 9)] [] true false), .act (start 5 [1, 2, 3]) (.give 1), .act (start 5 [1, 2, 3]) (.install 2 0), .act (start 6 [2, 4, 9]) (.answer 2), .act (start 6 [2, 4, 9]) (.acknowledge 4 [(2, 2)] true), .act (start 6 [2, 4, 9]) (.write 4 8), .act (start 6 [2, 4, 9]) (.acknowledge 4 [(2, 2)] true), .act (start 6 [2, 4, 9]) (.crash 4), .act (start 6 [2, 4, 9]) (.stand 2 2), .act (start 6 [2, 4, 9]) (.promise 9 0), .act (start 6 [2, 4, 9]) (.lead 2 0 [(9, 9)] [] true false)] (start 6 [2, 4, 9]) 0 2 (by decide) claim")))
(fault "answer-counts-without-asking-again" "lib/db/dist_mods/replica_rule.aln"
  "(and known (fx= fe e) (fx= fh e))"
  "(and (fx= fe e) (fx= fh e))" "lemmas"
  (("acknowledged_is_kept"
    "exact loses (start 5 [1, 2, 3]) [.stand 1 1, .promise 2 0, .promise 3 0, .lead 1 0 [(2, 2), (3, 3)] [] true false, .rename 2 1, .rename 3 1, .answer 2, .answer 3, .acknowledge 1 [(2, 2), (3, 3)] true, .stand 2 2, .promise 3 0, .write 1 7, .give 1, .install 4 0, .answer 4, .acknowledge 1 [(3, 4)] true, .lead 2 0 [(3, 3)] [] true false] 0 2 (by decide) (claim _)")))
(fault "promise-counts-without-asking-again" "lib/db/dist_mods/replica_rule.aln"
  "(and known (fx= who me) (fx= w we))"
  "(and (fx= who me) (fx= w we))" "lemmas"
  (("acknowledged_is_kept"
    "exact loses (start 5 [1, 2, 3]) [.stand 1 1, .promise 2 0, .promise 3 0, .lead 1 0 [(2, 2), (3, 3)] [] true false, .rename 2 1, .rename 3 1, .answer 2, .answer 3, .acknowledge 1 [(2, 2), (3, 3)] true, .write 1 7, .take 2 1, .answer 2, .acknowledge 1 [(2, 2)] true, .stand 3 2, .promise 4 0, .lead 3 0 [(2, 4)] [] true false] 0 3 (by decide) (claim _)")))
(fault "promise-for-an-older-question-counts" "lib/db/dist_mods/replica_rule.aln"
  "(and known (fx= who me) (fx= w we))"
  "(and known (fx= who me))" "lemmas"
  (("an_epoch_has_one_primary"
    "exact doubles (start 5 [1, 2, 3]) [.stand 1 1, .promise 2 0, .promise 3 0, .lead 1 0 [(2, 2), (3, 3)] [] true false, .rename 2 1, .rename 3 1, .answer 2, .answer 3, .acknowledge 1 [(2, 2), (3, 3)] true, .crash 1, .stand 2 2, .promise 1 0, .stand 2 3, .stand 3 3, .promise 1 0, .lead 2 1 [(1, 1)] [] true false, .lead 3 0 [(1, 1)] [] true false] 2 3 (by decide) (claim _)")))
(fault "start-over-a-promise" "lib/db/dist_mods/replica_rule.aln"
  "((and (fx= e 0) (fx< h 0) (fx= n 0)) 2)"
  "((and (fx< h 0) (fx= n 0)) 2)" "lemmas"
  (("groups_do_not_mix"
    "exact strays [.start 1 (start 5 [1, 2, 3]), .act (start 5 [1, 2, 3]) (.fence 1 1), .start 1 (start 6 [1, 2, 4])] 1 (start 5 [1, 2, 3]) (by decide) claim")))
(fault "start-over-a-log" "lib/db/dist_mods/replica_rule.aln"
  "((and (fx= e 0) (fx< h 0) (fx= n 0)) 2)"
  "(t 2)" "lemmas"
  (("groups_do_not_mix"
    "exact strays [.start 1 (start 5 [1, 2, 3]), .act (start 5 [1, 2, 3]) (.fence 1 1), .start 1 (start 6 [1, 2, 4])] 1 (start 5 [1, 2, 3]) (by decide) claim")))
(fault "no-start-is-taken" "lib/db/dist_mods/replica_rule.aln"
  "((and (fx= e 0) (fx< h 0) (fx= n 0)) 2)"
  "((and (fx= e 0) (fx= h 0) (fx= n 0)) 2)" "lemmas"
  (("a_pair_goes_on"
    "revert claim; decide")))
(fault "every-group-is-a-pair" "lib/db/dist_mods/replica_rule.aln"
  "(and member (fx= launched 2) (fx= changes 0) (not pending))"
  "(and member (fx= changes 0) (not pending))" "lemmas"
  (("survivor_keeps_everything"
    "exact leaves [.start 1 (start 5 [1, 2, 3]), .start 2 (start 5 [1, 2, 3]), .start 3 (start 5 [1, 2, 3]), .act (start 5 [1, 2, 3]) (.stand 1 1), .act (start 5 [1, 2, 3]) (.promise 2 0), .act (start 5 [1, 2, 3]) (.promise 3 0), .act (start 5 [1, 2, 3]) (.lead 1 0 [(2, 2), (3, 3)] [] true false), .act (start 5 [1, 2, 3]) (.rename 2 1), .act (start 5 [1, 2, 3]) (.rename 3 1), .act (start 5 [1, 2, 3]) (.answer 2), .act (start 5 [1, 2, 3]) (.answer 3), .act (start 5 [1, 2, 3]) (.acknowledge 1 [(2, 2), (3, 3)] true), .act (start 5 [1, 2, 3]) (.write 1 7), .act (start 5 [1, 2, 3]) (.take 2 1), .act (start 5 [1, 2, 3]) (.answer 2), .act (start 5 [1, 2, 3]) (.acknowledge 1 [(2, 2)] true), .alone 3 (start 6 [3]) true false] 0 3 (by decide) claim")
   ("last_of_a_pair_reads_everything"
    "exact misses (start 5 [1, 2, 3]) [.stand 1 1, .promise 2 0, .promise 3 0, .lead 1 0 [(2, 2), (3, 3)] [] true false, .rename 2 1, .rename 3 1, .answer 2, .answer 3, .acknowledge 1 [(2, 2), (3, 3)] true, .write 1 7, .take 2 1, .answer 2, .acknowledge 1 [(2, 2)] true] 0 3 (by decide) (claim _)")))
(fault "announced-change-leaves-a-pair" "lib/db/dist_mods/replica_rule.aln"
  "(and member (fx= launched 2) (fx= changes 0) (not pending))"
  "(and member (fx= launched 2) (fx= changes 0))" "lemmas"
  (("survivor_keeps_everything"
    "exact leaves [.start 1 (start 5 [1, 2]), .start 2 (start 5 [1, 2]), .act (start 5 [1, 2]) (.stand 1 1), .act (start 5 [1, 2]) (.promise 2 0), .act (start 5 [1, 2]) (.lead 1 0 [(2, 2)] [] true false), .act (start 5 [1, 2]) (.rename 2 1), .act (start 5 [1, 2]) (.answer 2), .act (start 5 [1, 2]) (.acknowledge 1 [(2, 2)] true), .start 3 (start 5 [1, 2]), .act (start 5 [1, 2]) (.announce 1 3 true), .act (start 5 [1, 2]) (.take 2 1), .act (start 5 [1, 2]) (.answer 2), .act (start 5 [1, 2]) (.give 1), .act (start 5 [1, 2]) (.install 3 0), .act (start 5 [1, 2]) (.answer 3), .act (start 5 [1, 2]) (.change 1 [(2, 2)] true), .act (start 5 [1, 2]) (.take 3 1), .act (start 5 [1, 2]) (.answer 3), .act (start 5 [1, 2]) (.write 1 7), .act (start 5 [1, 2]) (.take 3 1), .act (start 5 [1, 2]) (.answer 3), .act (start 5 [1, 2]) (.acknowledge 1 [(3, 3)] true), .alone 2 (start 6 [2]) true false] 0 2 (by decide) claim")
   ("last_of_a_pair_reads_everything"
    "exact misses (start 5 [1, 2]) [.stand 1 1, .promise 2 0, .lead 1 0 [(2, 2)] [] true false, .rename 2 1, .answer 2, .acknowledge 1 [(2, 2)] true, .announce 1 3 true, .take 2 1, .answer 2, .give 1, .install 3 0, .answer 3, .change 1 [(2, 2)] true, .take 3 1, .answer 3, .write 1 7, .take 3 1, .answer 3, .acknowledge 1 [(3, 3)] true] 0 2 (by decide) (claim _)")))
(fault "changed-group-is-a-pair" "lib/db/dist_mods/replica_rule.aln"
  "(and member (fx= launched 2) (fx= changes 0) (not pending))"
  "(and member (fx= launched 2) (not pending))" "lemmas"
  (("last_of_a_pair_reads_everything"
    "exact misses (start 5 [1, 2]) [.stand 1 1, .promise 2 0, .lead 1 0 [(2, 2)] [] true false, .rename 2 1, .answer 2, .acknowledge 1 [(2, 2)] true, .announce 1 3 true, .take 2 1, .answer 2, .give 1, .install 3 0, .answer 3, .change 1 [(2, 2)] true, .take 3 1, .answer 3, .take 2 1, .write 1 7, .take 3 1, .answer 3, .acknowledge 1 [(3, 3)] true] 0 2 (by decide) (claim _)")))
(fault "any-last-one-goes-on-alone" "lib/db/dist_mods/replica_rule.aln"
  "(and pair (not other) (or (fx>= h 0) (fx> n 0)) (fx>= (fence-epoch e 0) 0))"
  "(and (not other) (or (fx>= h 0) (fx> n 0)) (fx>= (fence-epoch e 0) 0))" "lemmas"
  (("survivor_keeps_everything"
    "exact leaves [.start 1 (start 5 [1, 2, 3]), .start 2 (start 5 [1, 2, 3]), .start 3 (start 5 [1, 2, 3]), .act (start 5 [1, 2, 3]) (.stand 1 1), .act (start 5 [1, 2, 3]) (.promise 2 0), .act (start 5 [1, 2, 3]) (.promise 3 0), .act (start 5 [1, 2, 3]) (.lead 1 0 [(2, 2), (3, 3)] [] true false), .act (start 5 [1, 2, 3]) (.rename 2 1), .act (start 5 [1, 2, 3]) (.rename 3 1), .act (start 5 [1, 2, 3]) (.answer 2), .act (start 5 [1, 2, 3]) (.answer 3), .act (start 5 [1, 2, 3]) (.acknowledge 1 [(2, 2), (3, 3)] true), .act (start 5 [1, 2, 3]) (.write 1 7), .act (start 5 [1, 2, 3]) (.take 2 1), .act (start 5 [1, 2, 3]) (.answer 2), .act (start 5 [1, 2, 3]) (.acknowledge 1 [(2, 2)] true), .alone 3 (start 6 [3]) true false] 0 3 (by decide) claim")))
(fault "outsider-goes-on-alone" "lib/db/dist_mods/replica_rule.aln"
  "(and member (fx= launched 2) (fx= changes 0) (not pending))"
  "(and (fx= launched 2) (fx= changes 0) (not pending))" "lemmas"
  (("survivor_keeps_everything"
    "exact leaves [.start 1 (start 5 [1, 2]), .start 2 (start 5 [1, 2]), .act (start 5 [1, 2]) (.stand 1 1), .act (start 5 [1, 2]) (.promise 2 0), .act (start 5 [1, 2]) (.lead 1 0 [(2, 2)] [] true false), .act (start 5 [1, 2]) (.rename 2 1), .act (start 5 [1, 2]) (.answer 2), .act (start 5 [1, 2]) (.acknowledge 1 [(2, 2)] true), .start 4 (start 5 [1, 2]), .act (start 5 [1, 2]) (.give 1), .act (start 5 [1, 2]) (.install 4 0), .act (start 5 [1, 2]) (.write 1 7), .act (start 5 [1, 2]) (.take 2 1), .act (start 5 [1, 2]) (.answer 2), .act (start 5 [1, 2]) (.acknowledge 1 [(2, 2)] true), .alone 4 (start 6 [4]) false false] 0 4 (by decide) claim")))
(fault "last-of-three-reads-alone" "lib/db/dist_mods/replica_rule.aln"
  "((and pair (fx>= h 0)) 1)"
  "((fx>= h 0) 1)" "lemmas"
  (("last_of_a_pair_reads_everything"
    "exact misses (start 5 [1, 2, 3]) [.stand 1 1, .promise 2 0, .promise 3 0, .lead 1 0 [(2, 2), (3, 3)] [] true false, .rename 2 1, .rename 3 1, .answer 2, .answer 3, .acknowledge 1 [(2, 2), (3, 3)] true, .write 1 7, .take 2 1, .answer 2, .acknowledge 1 [(2, 2)] true] 0 3 (by decide) (claim _)")))
(fault "nobody-goes-on-alone" "lib/db/dist_mods/replica_rule.aln"
  "(and pair (not other) (or (fx>= h 0) (fx> n 0)) (fx>= (fence-epoch e 0) 0))"
  "(and pair other (or (fx>= h 0) (fx> n 0)) (fx>= (fence-epoch e 0) 0))" "lemmas"
  (("a_pair_goes_on"
    "revert claim; decide")))
(fault "candidate-keeps-its-epoch" "lib/db/dist_mods/replica_rule.aln"
  "(fence-epoch e (if (fx>= seen (fx+ e 65536)) (fx+ e 65536) (fx+ seen 1)))"
  "(if (fx> e 0) e (fence-epoch e (fx+ seen 1)))" "lemmas"
  (("an_epoch_has_one_primary"
    "exact doubles (start 5 [1, 2, 3]) [.stand 1 1, .promise 2 0, .stand 2 1, .promise 3 0, .lead 1 1 [(2, 2)] [] true false, .lead 2 0 [(3, 3)] [] true false] 1 2 (by decide) (claim _)")))
(fault "promise-for-another-candidate-counts" "lib/db/dist_mods/replica_rule.aln"
  "(and known (fx= who me) (fx= w we))"
  "(and known (fx= w we))" "lemmas"
  (("an_epoch_has_one_primary"
    "exact doubles (start 5 [1, 2, 3]) [.stand 1 1, .promise 3 0, .stand 2 1, .lead 1 1 [(3, 3)] [] true false, .lead 2 0 [(3, 3)] [] true false] 1 2 (by decide) (claim _)")))
(fault "follower-settles" "lib/db/dist_mods/replica_rule.aln"
  "(and (fx= led e) (fx= h e) (fx>= upto start) (backed-p followers member members))"
  "(and (fx= h e) (fx>= upto start) (backed-p followers member members))" "lemmas"
  (("acknowledged_is_kept"
    "exact loses (start 5 [1, 2, 3]) [.stand 1 1, .promise 2 0, .promise 3 0, .lead 1 0 [(2, 2), (3, 3)] [] true false, .rename 2 1, .rename 3 1, .answer 2, .answer 3, .acknowledge 1 [(2, 2), (3, 3)] true, .announce 2 3 false, .take 3 1, .answer 3, .write 1 7, .acknowledge 1 [(3, 3)] true, .stand 3 2, .promise 2 0, .lead 3 0 [(2, 2)] [] true false] 0 3 (by decide) (claim _)")))
(control "same-refusal-other-order" "lib/db/dist_mods/replica_rule.aln"
  "(or (not listed) self)"
  "(or self (not listed))" "lemmas"
  (("a_group_works"
    "revert claim; decide")))
