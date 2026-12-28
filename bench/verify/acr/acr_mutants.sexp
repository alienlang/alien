;; Production faults for bench/verify/app_bind/check-acr-extraction.aln --mutants.
;; (Module support-lemmas (id file unique-anchor replacement (theorem refutation) ...) ...)
;; `h` is the theorem's exact statement. A refutation is a term whose type `decide` refutes, or `!` and tactics.
;; A row that starts with `control` is an edit without a fault. It reuses a refutation from another row, which must fail
;; in its last `decide` step. bind_lint.aln lists what the text of this file may not contain.
("AcrRaftExtracted"
  "theorem fx (x : Int64) (h : -1000 < x.toInt /\\ x.toInt < 1000) : Fix x := by
  unfold Fix alienInFix61I64 alienInFix61 aFxHalf; omega
theorem fixOne : allFix [1] := by
  intro v m; cases m with | head => exact fx 1 (by decide) | tail _ m => cases m
theorem fixThree : allFix [1, 2, 3] := by
  intro v m
  cases m with
  | head => exact fx 1 (by decide)
  | tail _ m =>
    cases m with
    | head => exact fx 2 (by decide)
    | tail _ m => cases m with | head => exact fx 3 (by decide) | tail _ m => cases m
theorem voterInj {a b : List Int64} (h : voterVal a = voterVal b) : a = b :=
  aOfList_injective aOfI64_injective h
"
  ("raft-01-index-tie" "lib/acr_tls_mods/acr_raft_wire.aln" "(fx>= candidate-index voter-index)" "(fx> candidate-index voter-index)"
    ("log_up_to_date_iff" "h 1 5 1 5"))
  ("raft-02-index-only" "lib/acr_tls_mods/acr_raft_wire.aln"
    "(and (fx= candidate-term voter-term)\n             (fx>= candidate-index voter-index))" "(fx>= candidate-index voter-index)"
    ("log_up_to_date_iff" "h 1 5 2 1")
    ("log_up_to_date_trans" "h 1 1 2 1 1 5 (by decide) (by decide)"))
  ("raft-03-second-vote" "lib/acr_tls_mods/acr_raft_wire.aln" "(fx= vote candidate)" "(fx>= vote candidate)"
    ("vote_grant_iff" "h 3 2 1 1 0 3 1 1 true")
    ("one_vote_per_term" "h 1 1 2 0 3 1 1 (by decide)"))
  ("raft-04-refuse-same-term" "lib/acr_tls_mods/acr_raft_wire.aln" "((or (fx< term cur-term) (fx< term 0)"
    "((or (fx<= term cur-term) (fx< term 0)"
    ("vote_reject_iff" "h 3 0 1 1 0 3 1 1 false"))
  ("raft-05-figure8" "lib/acr_tls_mods/acr_raft_wire.aln" "(and (fx> q cur-commit) (fx= q-term cur-term))" "(fx> q cur-commit)"
    ("leader_commit_figure8" "h 1 2 1 2")
    ("leader_commit_needs_current_term" "h 1 2 1 2 (by decide)"))
  ("raft-06-commit-back" "lib/acr_tls_mods/acr_raft_wire.aln" "((and (fx< sent-commit last-new) (fx> sent-commit old)) sent-commit)"
    "((fx< sent-commit last-new) sent-commit)"
    ("follower_commit_monotone" "h 5 1 9"))
  ("raft-07-commit-unverified" "lib/acr_tls_mods/acr_raft_wire.aln" "(and (fx< sent-commit last-new) (fx> sent-commit old))"
    "(fx> sent-commit old)"
    ("follower_commit_bounded" "h 0 9 3"))
  ("raft-08-commit-stalls" "lib/acr_tls_mods/acr_raft_wire.aln" "(fx> last-new old)) last-new)" "(fx> last-new old)) old)"
    ("follower_commit_follows" "h 0 9 3"))
  ("raft-09-truncate-committed" "lib/acr_tls_mods/acr_raft_wire.aln" "((or (fx= i snap) (fx<= i commit)) 0)" "((fx= i snap) 0)"
    ("merge_never_truncates_committed" "h 2 5 2 5 1 0 3 3 4 (fx _ (by decide)) (by decide) (by decide)"))
  ("raft-10-append-over-tail" "lib/acr_tls_mods/acr_raft_wire.aln" "(and (fx> i snap) (fx= i (fx+ last 1)))" "(and (fx> i snap) (fx>= i last))"
    ("merge_appends_at_tail" "h 3 5 3 5 1 0 3 0 5 (fx _ (by decide)) (by decide) (by decide)"))
  ("raft-11-match-newer" "lib/acr_tls_mods/acr_raft_wire.aln" "((fx= local-term et) 2)" "((fx>= local-term et) 2)"
    ("merge_keeps_only_matching" "h 2 1 2 5 1 0 3 0 4 (fx _ (by decide)) (by decide) (by decide)"))
  ("raft-12-term-decrease" "lib/acr_tls_mods/acr_raft_wire.aln" "(or (fx> et rpc-term) (fx< et prev-term) (fx> i (fx+ last 1)))"
    "(or (fx> et rpc-term) (fx> i (fx+ last 1)))"
    ("merge_terms_monotone" "h 4 1 4 5 3 0 3 0 1 (fx _ (by decide)) (by decide) (by decide) (by decide)"))
  ("raft-13-refuse-conflict" "lib/acr_tls_mods/acr_raft_wire.aln" "((or (fx= i snap) (fx<= i commit)) 0)" "((or (fx= i snap) (fx<= i last)) 0)"
    ("merge_accepts_valid" "h 2 5 2 5 1 0 3 1 4 (fx _ (by decide)) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)"))
  ("raft-14-overlapping-config" "lib/acr_tls_mods/acr_raft_wire.aln" "(and (fx<= config-index commit) (fx< last 1152921504606846973)"
    "(and (fx< last 1152921504606846973)"
    ("config_ok_iff" "h 5 1 5 3 3 true false"))
  ("raft-15-pack-range" "lib/acr_tls_mods/acr_raft_wire.aln" "(fx>= idx 0) (fx< idx 536870912)" "(fx>= idx 0) (fx< idx 1073741824)"
    ("pack_append_none_iff" "!have k := (h 1 1 1 536870912 1 true).2 (by unfold replyFits; decide)\n  exact absurd k (by decide)"))
  ("raft-16-pack-overlap" "lib/acr_tls_mods/acr_raft_wire.aln" "(fxor (fxshl to 11)" "(fxor (fxshl to 10)"
    ("pack_append_roundtrip" "h 1 1 1 1 1 true 2098179 536870913 (by decide)"))
  ("raft-17-put-overlap" "lib/acr_tls_mods/acr_raft_wire.aln" "(fxshl leader-commit 29)" "(fxshl leader-commit 28)"
    ("put_append_roundtrip" "!have k := (h 1 1 1 1 1 1 1 (by decide) (by decide)).2.2.2.2.2.1\n  exact absurd k (by decide)"))
  ("raft-27-put-range" "lib/acr_tls_mods/acr_raft_wire.aln" "(fx>= leader-commit 0) (fx< leader-commit 536870912)" "(fx>= leader-commit 0)"
    ("put_ok_iff" "!have k := (h 1 1 1 1 536870912 1).1 (by decide)\n  exact absurd k.2.2.2.2.1.2 (by decide)"))
  ("raft-28-put-receiver-range" "lib/acr_tls_mods/acr_raft_wire.aln" "(fx< to 1024)) (fxor a-base" "(fx< to 2048)) (fxor a-base"
    ("put_to_fits_iff" "!have k := ((h 1 1 1 1 1 1 1024 (by decide)).1 (by decide)).2\n  exact absurd k (by decide)"))
  ("raft-29-put-sentinel" "lib/acr_tls_mods/acr_raft_wire.aln" "(fxor a-base (fxshl to 10)) -1)" "(fxor a-base (fxshl to 10)) 0)"
    ("put_to_refused" "!exact absurd (h 0) (by decide)"))
  ("raft-18-half-quorum" "lib/acr_tls_mods/acr_raft_wire.aln" "(fx> votes (fx/ total 2))" "(fx>= votes (fx/ total 2))"
    ("majority_iff" "h 1 2 (fx _ (by decide))")
    ("quorums_intersect" "!have k := h [1, 2] (fun v => v == 1) (fun v => !(v == 1)) (by decide) (by unfold quorum; decide) (by unfold quorum; decide)\n  exact k.elim (fun v hv => by have a := hv.2.1; have b := hv.2.2; simp only [a] at b; exact absurd b (by decide))"))
  ("raft-19-duplicate-voter" "lib/acr_mods/acr_raft_store.aln" "((fx= (car vs) id) (rev-i64-onto pre vs))" "((fx= (car vs) id) (rev-i64-onto pre (cons id vs)))"
    ("voters_add_exact" "!have k : voterVal [1, 1] = voterVal [1] := h [1] 1 9 fixOne (fx 1 (by decide)) (by decide)\n  exact absurd (voterInj k) (by decide)")
    ("voters_add_members" "!have k := (h [1] [1, 1] 1 9 fixOne (fx 1 (by decide)) (by decide) (by decide) rfl).1\n  exact absurd k (by decide)"))
  ("raft-20-keep-removed" "lib/acr_mods/acr_raft_store.aln" "(rev-i64-onto pre (cdr vs))" "(rev-i64-onto pre vs)"
    ("voters_rem_exact" "!have k : voterVal [1] = voterVal [] := h [1] 1 9 fixOne (fx 1 (by decide)) (by decide)\n  exact absurd (voterInj k) (by decide)")
    ("voters_rem_members" "!have k := ((h [1] [1] 1 9 fixOne (fx 1 (by decide)) (by decide) (by decide) rfl).2 1).1 (List.Mem.head _)\n  exact k.1 rfl"))
  ("raft-21-add-drops-voters" "lib/acr_mods/acr_raft_store.aln" "(t (voters-add-go (cdr vs) id (cons (car vs) pre)))" "(t (voters-add-go (cdr vs) id pre))"
    ("add_voter_quorums_intersect" "!have k := h [1, 2, 3] [4] 4 12 (fun v => !(v == 4)) (fun v => v == 4) fixThree (fx 4 (by decide)) (by decide) (by decide) rfl (by unfold quorum; decide) (by unfold quorum; decide)\n  exact k.elim (fun v hv => by have a := hv.2.2; have b := hv.2.1; simp only [a] at b; exact absurd b (by decide))"))
  ("raft-22-remove-drops-voters" "lib/acr_mods/acr_raft_store.aln" "(t (voters-rem-go (cdr vs) id (cons (car vs) pre)))" "(t (voters-rem-go (cdr vs) id pre))"
    ("remove_voter_quorums_intersect" "!have k := h [1, 2, 3] [3] 2 12 (fun v => !(v == 3)) (fun v => v == 3) fixThree (fx 2 (by decide)) (by decide) (by decide) rfl (by unfold quorum; decide) (by unfold quorum; decide)\n  exact k.elim (fun v hv => by have a := hv.2.2; have b := hv.2.1; simp only [a] at b; exact absurd b (by decide))"))
  ("raft-23-skip-committed-conflict" "lib/acr_tls_mods/acr_raft_wire.aln" "((or (fx= i snap) (fx<= i commit)) 0)" "((or (fx= i snap) (fx<= i commit)) 1)"
    ("merge_verdict_exact" "(h 2 5 2 5 1 0 3 3 4 (fx _ (by decide)) (by decide)).1"))
  ("raft-24-skip-conflict" "lib/acr_tls_mods/acr_raft_wire.aln" "(fx<= i commit)) 0)\n      (t 4)))" "(fx<= i commit)) 0)\n      (t 1)))"
    ("merge_verdict_exact" "(h 2 5 2 5 1 0 3 1 4 (fx _ (by decide)) (by decide)).1"))
  ("raft-25-skip-append" "lib/acr_tls_mods/acr_raft_wire.aln" "((and (fx> i snap) (fx= i (fx+ last 1))) 3)" "((and (fx> i snap) (fx= i (fx+ last 1))) 1)"
    ("merge_verdict_exact" "(h 4 5 4 5 1 0 3 1 0 (fx _ (by decide)) (by decide)).1"))
  ("raft-26-miss-voter" "lib/acr_mods/acr_raft_store.aln" "((fx= (car vs) id) t)" "((fx> (car vs) id) t)"
    ("voters_has_iff" "!have k := (h [1] 1 9 fixOne (fx 1 (by decide)) (by decide)).2 (List.Mem.head _)\n  exact absurd k (by decide)"))
  ("raft-30-grant-refused-vote" "lib/acr_tls_mods/acr_raft_wire.aln" "my-last-term my-last-index)) 2)\n      (t 1)))" "my-last-term my-last-index)) 2)\n      (t 3)))"
    ("vote_verdict_exact" "(h 5 0 0 0 1 5 0 0 true).2.2.2.2"))
  (control "raft-90-order-by-negation" "lib/acr_tls_mods/acr_raft_wire.aln" "(fx>= candidate-index voter-index)" "(not (fx< candidate-index voter-index))"
    (same ("AlienNative.acr_raft_wire_log_up_to_date_p" "funext a b c d\n  have e : aFx61Ge b d = !(aFx61Lt b d) := by\n    by_cases g : b.toInt < d.toInt <;> simp [aFx61Ge, aFx61Lt, g] <;> omega\n  simp only [AcrRaftExtracted.AlienNative.acr_raft_wire_log_up_to_date_p, GateEdited.AlienNative.acr_raft_wire_log_up_to_date_p, e]"))
    ("log_up_to_date_iff" "h 1 5 1 5")))
("AcrH2FlowExtracted"
  ""
  ("h2-01-credit-limit" "lib/acr_tls_mods/acr_h2_hpack.aln" "(fx> (fx+ win inc) 2147483647)"
    "(fx> (fx+ win inc) 2147483648)"
    ("credit_over_iff" "h 2147483647 1 (by decide) (by decide)"))
  ("h2-02-ignore-stream-window" "lib/acr_tls_mods/acr_h2_hpack.aln" "(fx-min (fx-min conn-win stream-win)"
    "(fx-min conn-win"
    ("send_within_windows" "h 9 1 9 9 9"))
  ("h2-03-past-body" "lib/acr_tls_mods/acr_h2_hpack.aln" "(fx-min (fx-min max-frame rem) room)"
    "(fx-min max-frame room)"
    ("send_within_frame" "h 9 9 9 1 9"))
  ("h2-04-stall" "lib/acr_tls_mods/acr_h2_hpack.aln" "(def fx-min ((a i64) (b i64)) -> i64\n    (if (fx< a b) a b))"
    "(def fx-min ((a i64) (b i64)) -> i64\n    (if (fx< a b) a 0))"
    ("send_progress" "h 1 1 1 1 0 100 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)"))
  ("h2-05-zero-room" "lib/acr_tls_mods/acr_h2_hpack.aln" "((fx> cap 9) (fx- cap 9))\n        (t 1))"
    "((fx> cap 9) (fx- cap 9))\n        (t 0))"
    ("batch_room_positive" "h 0 9 1 (by decide) (by decide)"))
  ("h2-06-header-overflow" "lib/acr_tls_mods/acr_h2_hpack.aln" "((fx> cap 9) (fx- cap 9))"
    "((fx> cap 9) cap)"
    ("batch_room_fits" "h 90 100 50 (by decide) (by decide) (by decide)"))
  ("h2-07-body-past-stream" "lib/acr_tls_mods/acr_h2_hpack.aln" "(and (fx<= blen conn-win) (fx<= blen stream-win) (fx<= blen max-frame))"
    "(and (fx<= blen conn-win) (fx<= blen max-frame))"
    ("body_fits_iff" "h 5 9 1 9"))
  ("h2-08-accept-overrun" "lib/acr_tls_mods/acr_h2_hpack.aln" "(fx> flen win))"
    "(fx> flen (fx+ win 1)))"
    ("recv_over_iff" "h 2 1"))
  ("h2-09-double-credit" "lib/acr_tls_mods/acr_h2_hpack.aln" "(if refill (fx+ (fx- win flen) credit) (fx- win flen))"
    "(if refill (fx+ win credit) (fx- win flen))"
    ("recv_credit_conserved" "h 10 0 5 true (by decide) (by decide) (by decide)"))
  ("h2-10-window-underflow" "lib/acr_tls_mods/acr_h2_hpack.aln" "(if refill (fx+ (fx- win flen) credit) (fx- win flen))"
    "(if refill (fx+ (fx- win flen) credit) (fx- (fx- win flen) flen))"
    ("recv_window_nonneg" "h 5 0 5 false (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)"))
  ("h2-11-late-refill" "lib/acr_tls_mods/acr_h2_hpack.aln" "(fx>= credit 16384)"
    "(fx>= credit 65536)"
    ("recv_window_never_starves" "h 45535 20000 16384 (by decide) (by decide) (by decide) (by decide)"))
  ("h2-12-entry-overhead" "lib/acr_tls_mods/acr_h2_hpack.aln" "(fx+ (fx+ (len name) (len val)) 32)"
    "(fx+ (fx+ (len name) (len val)) 31)"
    ("entry_size_exact" "h #[] #[] (by decide) (by decide)"))
  ("h2-13-split-body-early" "lib/acr_tls_mods/acr_h2_hpack.aln" "(or (fx>= fill rem) (fx>= fill 1024))"
    "(or (fx>= fill rem) (fx>= fill 1))"
    ("batch_room_exact" "h 90 100 50 (by decide) (by decide)"))
  ("h2-14-credit-without-update" "lib/acr_tls_mods/acr_h2_hpack.aln"
    "(if refill (fx+ (fx- win flen) credit) (fx- win flen)))\n\n  ;; Octets still owed to the peer after the frame.\n  (def recv-owed-next ((credit i64) (refill bool)) -> i64\n    (if refill 0 credit))"
    "(if (or refill (fx> credit 0)) (fx+ (fx- win flen) credit) (fx- win flen)))\n\n  ;; Octets still owed to the peer after the frame.\n  (def recv-owed-next ((credit i64) (refill bool)) -> i64\n    (if (or refill (fx> credit 0)) 0 credit))"
    ("recv_credit_returned_on_refill" "(h 10 0 5 (by decide) (by decide) (by decide)).2"))
  (control "h2-90-limit-from-above" "lib/acr_tls_mods/acr_h2_hpack.aln" "(fx> (fx+ win inc) 2147483647)" "(fx>= (fx+ win inc) 2147483648)"
    (same ("AlienNative.acr_h2_hpack_credit_over_p" "funext a b\n  have l1 : (Int64.ofInt 2147483647).toInt = 2147483647 := alien_i64_ofInt_toInt (by omega) (by omega)\n  have l2 : (Int64.ofInt 2147483648).toInt = 2147483648 := alien_i64_ofInt_toInt (by omega) (by omega)\n  simp only [AcrH2FlowExtracted.AlienNative.acr_h2_hpack_credit_over_p, GateEdited.AlienNative.acr_h2_hpack_credit_over_p, aFx61Gt, aFx61Ge, l1, l2, decide_eq_decide]\n  omega"))
    ("credit_over_iff" "h 2147483647 1 (by decide) (by decide)")))
("AcrQuicRulesExtracted"
  "theorem fx (x : Int64) (h : -1152921504606846976 <= x.toInt /\\ x.toInt < 1152921504606846976) : Fix x := by
  unfold Fix alienInFix61I64 alienInFix61 aFxHalf; omega
"
  ("quic-01-add-wraps" "lib/acr_tls_mods/acr_quic_wire.aln" "(and (fx> b 0) (fx> a (fx- 1152921504606846975 b)))"
    "(and (fx> b 1) (fx> a (fx- 1152921504606846975 b)))"
    ("sat_add_exact" "h 1152921504606846975 1 (fx _ (by decide)) (fx _ (by decide))"))
  ("quic-02-sub-wraps" "lib/acr_tls_mods/acr_quic_wire.aln" "(and (fx> b 0) (fx< a (fx+ -1152921504606846976 b)))"
    "(and (fx> b 1) (fx< a (fx+ -1152921504606846976 b)))"
    ("sat_sub_exact" "h (-1152921504606846976) 1 (fx _ (by decide)) (fx _ (by decide))"))
  ("quic-03-mul-early-clamp" "lib/acr_tls_mods/acr_quic_wire.aln" "((fx> a (fx/ 1152921504606846975 b)) 1152921504606846975)"
    "((fx>= a (fx/ 1152921504606846975 b)) 1152921504606846975)"
    ("sat_mul_exact" "h 2 576460752303423487 (fx _ (by decide)) (fx _ (by decide)) (by decide) (by decide)"))
  ("quic-04-amplify-4x" "lib/acr_tls_mods/acr_quic_wire.aln" "(fx-sat-mul-pos 3 (imax 0 rx))"
    "(fx-sat-mul-pos 4 (imax 0 rx))"
    ("amp_limit_iff" "h 1 0 4 (by decide) (by decide) (fx _ (by decide)) (by decide)"))
  ("quic-05-overshoot-window" "lib/acr_tls_mods/acr_quic_wire.aln" "(fx<= (fx+ inflight 1200) cwnd)"
    "(fx<= inflight cwnd)"
    ("send_bounded" "h 0 1000 1000 1200 (by decide) (by decide) (by decide)"))
  ("quic-06-block-probe" "lib/acr_tls_mods/acr_quic_wire.aln" "(or (fx> probes 0) (fx<="
    "(or (fx> probes 1) (fx<="
    ("send_allowed" "h 1 5000 1000 (by decide) (by decide)"))
  ("quic-07-negative-inflight" "lib/acr_tls_mods/acr_quic_wire.aln" "(imax 0 (fx-sat-sub inflight size))"
    "(fx-sat-sub inflight size)"
    ("inflight_release_exact" "h 0 1 (by decide) (fx _ (by decide)) (by decide) (fx _ (by decide))"))
  ("quic-08-early-loss" "lib/acr_tls_mods/acr_quic_wire.aln" "(fx>= (fx- largest-acked pn) 3)"
    "(fx>= (fx- largest-acked pn) 2)"
    ("lost_iff" "h 2 0 9 1 (by decide) (fx _ (by decide)) (by decide) (fx _ (by decide))"))
  ("quic-09-late-loss-timer" "lib/acr_tls_mods/acr_quic_wire.aln" "(fx-sat-add r (fx/ r 8))"
    "(fx-sat-add r (fx/ r 4))"
    ("loss_delay_exact" "h 8000000 0 (by decide) (by decide)"))
  ("quic-10-short-pto" "lib/acr_tls_mods/acr_quic_wire.aln" "(fx-sat-mul-pos 4 (imax 0 rttvar))"
    "(fx-sat-mul-pos 2 (imax 0 rttvar))"
    ("pto_exact" "h 0 1000000 0 (by decide) (by decide)"))
  ("quic-11-double-cut" "lib/acr_tls_mods/acr_quic_wire.aln" "-> bool (fx<= sent-time recovery))"
    "-> bool (fx< sent-time recovery))"
    ("recovery_iff" "h 5 5"))
  ("quic-12-weak-backoff" "lib/acr_tls_mods/acr_quic_wire.aln" "(mul-ratio cwnd 7 10)"
    "(mul-ratio cwnd 8 10)"
    ("loss_cwnd_exact" "h 100000 (by decide) (fx _ (by decide))"))
  ("quic-13-rtt-weight" "lib/acr_tls_mods/acr_quic_wire.aln" "(fx/ (fx* (fxand srtt 7) 7) 8)) (fx/ s 8))"
    "(fx/ (fx* (fxand srtt 7) 7) 8)) (fx/ s 4))"
    ("srtt_exact" "h 0 8 (by decide) (by decide)"))
  ("quic-14-signed-deviation" "lib/acr_tls_mods/acr_quic_wire.aln" "(fx/ (if (fx>= srtt s) (fx- srtt s) (fx- s srtt)) 4)"
    "(fx/ (if (fx>= srtt s) (fx- srtt s) (fx- srtt s)) 4)"
    ("rttvar_exact" "h 0 0 4 (by decide) (by decide) (by decide)"))
  ("quic-15-limit-wraps" "lib/acr_tls_mods/acr_quic_wire.aln" "(fx> win (fx- (vlq-ceiling) c))"
    "(fx> win (vlq-ceiling))"
    ("window_end_exact" "h 1152921504606846975 1 (by decide) (fx _ (by decide)) (by decide) (fx _ (by decide))"))
  ("quic-16-decode-edge" "lib/acr_tls_mods/acr_quic_wire.aln" "(fx<= cand (fx- expected hwin))"
    "(fx< cand (fx- expected hwin))"
    ("pn_decode_exact" "h 127 256 1 (by decide) (by decide) (by decide) (by decide) (by decide)"))
  ("quic-17-short-encoding" "lib/acr_tls_mods/acr_quic_wire.aln" "((fx< num 128) 1)"
    "((fx< num 512) 1)"
    ("pn_roundtrip" "!exact (h 300 0 0 (by decide) (by decide) (by decide) (by decide) (by decide)).elim (fun n hn => by\n    have e : (n : Int) = 1 := hn.1.symm.trans (by decide)\n    have e2 : n = 1 := by omega\n    subst e2\n    exact absurd hn.2 (by decide))"))
  ("quic-18-fixed-denominator" "lib/acr_tls_mods/acr_quic_wire.aln" "(fx/ (fx* (fxmod c den) num) den)" "(fx/ (fx* (fxmod c den) num) 10)"
    ("mul_ratio_exact" "h 11 17 20 (by decide) (fx _ (by decide)) (by decide) (by decide) (by decide)"))
  ("quic-19-five-byte-number" "lib/acr_tls_mods/acr_quic_wire.aln" "((fx< num 8388608) 3) (t 4)" "((fx< num 8388608) 3) (t 5)"
    ("pn_length_in_header" "h 8388608 0"))
  (control "quic-90-recovery-by-negation" "lib/acr_tls_mods/acr_quic_wire.aln" "-> bool (fx<= sent-time recovery))" "-> bool (not (fx> sent-time recovery)))"
    (same ("AlienNative.in_recovery_p" "funext a b\n  simp only [AcrQuicRulesExtracted.AlienNative.in_recovery_p, GateEdited.AlienNative.in_recovery_p]\n  by_cases g : b.toInt < a.toInt <;> simp [aFx61Le, aFx61Gt, g] <;> omega"))
    ("recovery_iff" "h 5 5")))
("AcrCrdtExtracted"
  "def mk (t : Int64) (v r : Array UInt8) : Reg := { val := v, ts := t, replica := r }
theorem ok (t : Int64) (v r : Array UInt8) (h1 : -1000 < t.toInt /\\ t.toInt < 1000)
    (h2 : v.toList.length < 8) (h3 : r.toList.length < 8) : Ok 9 (mk t v r) := by
  unfold Ok mk alienInFix61I64 alienInFix61 aFxHalf; simp only; omega
theorem none1 : Counts [] := by
  intro e m; cases m
theorem two1 : Counts [([1], 2)] := by
  intro e m; cases m with | head => decide | tail _ m => cases m
theorem unit1 : 0 <= (1 : Int64).toInt /\\ (1 : Int64).toInt <= 1152921504606846975 := by decide
theorem pair1 {j k : List UInt8} : Counts [(j, 1), (k, 1)] := by
  intro e m; cases m with | head => exact unit1 | tail _ m => cases m with | head => exact unit1 | tail _ m => cases m
theorem only1 {k : List UInt8} : Counts [(k, 1)] := by
  intro e m; cases m with | head => exact unit1 | tail _ m => cases m
"
  ("crdt-01-word-order" "lib/acr_tls_mods/acr_crdt.aln" "(u64< (u64-bswap wa) (u64-bswap wb))"
    "(u64< wa wb)"
    ("string_order_exact" "!exact absurd (show true = false from congrArg aTruth (h [1, 0, 0, 0, 0, 0, 0, 0] [0, 0, 0, 0, 0, 0, 0, 1] 20 (by decide) (by decide) (by decide))) (by decide)"))
  ("crdt-02-prefix-order" "lib/acr_tls_mods/acr_crdt.aln" "((fx>= i lim) (fx< la lb))"
    "((fx>= i lim) nil)"
    ("string_order_exact" "!exact absurd (show false = true from congrArg aTruth (h [] [1] 9 (by decide) (by decide) (by decide))) (by decide)"))
  ("crdt-09-quad-order" "lib/acr_tls_mods/acr_crdt.aln" "(u64< (u64-shr (u64-bswap wa) 32) (u64-shr (u64-bswap wb) 32))"
    "(u64< wa wb)"
    ("string_order_exact" "!exact absurd (show true = false from congrArg aTruth (h [1, 0, 0, 0] [0, 0, 0, 1] 20 (by decide) (by decide) (by decide))) (by decide)"))
  ("crdt-10-quad-overread" "lib/acr_tls_mods/acr_crdt.aln" "((fx<= (fx+ i 4) lim)" "((fx<= (fx+ i 3) lim)"
    ("string_order_exact" "!exact absurd (show false = true from congrArg aTruth (h [0, 0, 0] [0, 0, 1] 20 (by decide) (by decide) (by decide))) (by decide)"))
  ("crdt-03-ignore-value-tie" "lib/acr_tls_mods/acr_crdt.aln" "(if (equal va vb) nil (str-lt-bytes va vb))"
    "nil"
    ("lww_merge_comm" "!have k := h 9 (mk 1 #[1] #[]) (mk 1 #[1, 1] #[]) (ok _ _ _ (by decide) (by decide) (by decide)) (ok _ _ _ (by decide) (by decide) (by decide))\n  simp [merge, acr_crdt_lww_merge, acr_crdt_lww_lt, regVal, mk, AlienNative.aOf_AcrCrdtLwwregister, acr_crdt_str_lt_bytes,\n    acr_crdt_str_lt_tail, aOfI64, aOfStr, aFxHalf] at k"))
  ("crdt-04-ignore-newer-left" "lib/acr_tls_mods/acr_crdt.aln" "((fx> ta tb) nil)"
    "((fx> ta tb) (str-lt-bytes (lwwregister-replica a) (lwwregister-replica b)))"
    ("lww_merge_assoc" "!have e1 : acr_crdt_str_lt_bytes 9 (AVal.str [3]) (AVal.str [2]) = AVal.nil := rfl\n  have e2 : acr_crdt_str_lt_bytes 9 (AVal.str [1]) (AVal.str [2]) = aTrue := rfl\n  have e3 : acr_crdt_str_lt_bytes 9 (AVal.str [2]) (AVal.str [1]) = AVal.nil := rfl\n  have k := h 9 (mk 1 #[] #[3]) (mk 2 #[] #[1]) (mk 1 #[] #[2]) (ok _ _ _ (by decide) (by decide) (by decide)) (ok _ _ _ (by decide) (by decide) (by decide)) (ok _ _ _ (by decide) (by decide) (by decide))\n  simp [merge, acr_crdt_lww_merge, acr_crdt_lww_lt, regVal, mk, AlienNative.aOf_AcrCrdtLwwregister, aOfI64, aOfStr, aFxHalf, e1, e2, e3] at k"))
  ("crdt-05-keep-older" "lib/acr_tls_mods/acr_crdt.aln" "((fx< ta tb) t)"
    "((fx< ta tb) nil)"
    ("lww_merge_latest" "!exact (h 9 (mk 1 #[] #[]) (mk 2 #[] #[]) (ok _ _ _ (by decide) (by decide) (by decide)) (ok _ _ _ (by decide) (by decide) (by decide))).elim (fun c hc => by\n    cases hc.2.1 with\n    | inl g => subst g; exact absurd hc.2.2.2 (by decide)\n    | inr g => subst g; exact absurd (show true = false from congrArg (fun v => aTruth (aFxEq (acr_crdt_lwwregister_ts v) (AVal.int 1))) hc.1) (by decide))"))
  ("crdt-06-reset-timestamp" "lib/acr_tls_mods/acr_crdt.aln" "(if (lww-lt a b) b a))"
    "(if (lww-lt a b) b (make-lwwregister (lwwregister-val a) 0 (lwwregister-replica a))))"
    ("lww_merge_idem" "!have e1 : acr_crdt_str_lt_bytes 9 (AVal.str []) (AVal.str []) = AVal.nil := rfl\n  have k := h 9 (mk 1 #[] #[]) (ok _ _ _ (by decide) (by decide) (by decide))\n  simp [merge, acr_crdt_lww_merge, acr_crdt_lww_lt, regVal, mk, AlienNative.aOf_AcrCrdtLwwregister, aOfI64, aOfStr, aFxHalf, e1] at k"))
  ("crdt-07-lose-increment" "lib/acr_tls_mods/acr_crdt.aln" "(if (fx> a b) a b))"
    "(if (fx< a b) a b))"
    ("counter_join_exact" "h 1 2"))
  ("crdt-08-counter-wraps" "lib/acr_tls_mods/acr_crdt.aln" "(fx> b (fx- (crdt-fx-cap) a))"
    "(fx> b (crdt-fx-cap))"
    ("counter_add_exact" "h 1152921504606846975 1 (by decide) (by decide)"))
  ("crdt-11-value-tie-reversed" "lib/acr_tls_mods/acr_crdt.aln" "(str-lt-bytes va vb)" "(str-lt-bytes vb va)"
    ("lww_merge_exact" "!have k := h 9 (mk 1 #[1] #[]) (mk 1 #[2] #[]) (ok _ _ _ (by decide) (by decide) (by decide)) (ok _ _ _ (by decide) (by decide) (by decide))\n  have e1 : acr_crdt_str_lt_bytes 9 (AVal.str [2]) (AVal.str [1]) = AVal.nil := rfl\n  simp [merge, acr_crdt_lww_merge, acr_crdt_lww_lt, regVal, mk, AlienNative.aOf_AcrCrdtLwwregister, aOfI64, aOfStr, aFxHalf, lexLt, e1] at k"))
  ("crdt-12-drop-arriving-count" "lib/acr_tls_mods/acr_crdt.aln" "(if (fx= mv dv) dst (put dst k mv))" "dst"
    ("counter_step_exact" "!exact (h [] [1] 1 none1 (by decide)).elim fun l2 e => by\n    have k := e.2.2 [1]\n    rw [<- e.1] at k\n    exact absurd k (by decide)")
    ("counter_step_never_falls" "(h [] [1] [1] 1 none1 (by decide)).2"))
  ("crdt-13-overwrite-count" "lib/acr_tls_mods/acr_crdt.aln" "(mv (fx-max sv dv))" "(mv sv)"
    ("counter_step_never_falls" "(h [([1], 2)] [1] [1] 1 two1 (by decide)).1")
    ("counter_step_order" "h [] [1] [1] 1 2 none1 (by decide) (by decide) [1]"))
  ("crdt-14-add-counts" "lib/acr_tls_mods/acr_crdt.aln" "(mv (fx-max sv dv))" "(mv (sat-add sv dv))"
    ("counter_step_stale" "!have k := congrArg (fun m => count m [1]) (h [([1], 2)] [1] 2 two1 (by decide))\n  exact absurd k (by decide)")
    ("counter_step_exact" "!exact (h [([1], 2)] [1] 2 two1 (by decide)).elim fun l2 e => by\n    have k := e.2.2 [1]\n    rw [<- e.1] at k\n    exact absurd k (by decide)")
    ("counter_fold_same_entries" "!have k := h [] [([1], 1), ([1], 1)] [([1], 1)] none1 pair1 (fun e => Iff.intro (fun m => by cases m with | head => exact List.Mem.head _ | tail _ m => exact m) (List.Mem.tail _)) [1]\n  exact absurd k (by decide)"))
  ("crdt-15-forget-count" "lib/acr_tls_mods/acr_crdt.aln" "(put m replica (sat-add cur delta))" "(put m replica delta)"
    ("increment_exact" "!exact (h [([1], 2)] [1] 1 two1 (by unfold alienInFix61I64 alienInFix61; decide)).elim fun l2 e => by\n    have k := e.2.2 [1]\n    have f : cells l2 = acr_crdt_gcounter_counts (counter l2) := rfl\n    rw [f, <- e.1] at k\n    exact absurd k (by decide)"))
  ("crdt-16-drop-dot" "lib/acr_tls_mods/acr_crdt.aln" "(if (has dst k) dst (put dst k t))" "(if (fx= (len dst) 0) (put dst k t) dst)"
    ("union_step_exact" "!exact (h [[1]] [2]).elim fun l2 e => by\n    have k := (e.2 [2]).2 (Or.inl rfl)\n    rw [<- e.1] at k\n    exact absurd k (by decide)")
    ("union_step_order" "!have k := (h [] [1] [2] [1]).1 (by decide)\n  exact absurd k (by decide)")
    ("union_fold_exact" "!exact (h [] [[1], [2]]).elim fun l2 e => by\n    have k := (e.2 [2]).2 (Or.inr (by decide))\n    rw [<- e.1] at k\n    exact absurd k (by decide)"))
  ("crdt-17-toggle-dot" "lib/acr_tls_mods/acr_crdt.aln" "(if (has dst k) dst (put dst k t))" "(if (has dst k) (del dst k) (put dst k t))"
    ("union_step_present" "!have k := congrArg (fun m => aTruth (aMapHas m (AVal.str [1]))) (h [[1]] [1] (by decide))\n  exact absurd k (by decide)"))
  ("crdt-18-forget-other-replicas" "lib/acr_tls_mods/acr_crdt.aln" "(if (fx= mv dv) dst (put dst k mv))" "(if (fx= mv dv) dst (put (map) k mv))"
    ("counter_fold_exact" "!exact (h [] [([1], 1), ([2], 1)] none1 pair1).elim fun l2 e => by\n    have k := (e.2.2 [1]).2.1 1 (List.Mem.head _)\n    rw [<- e.1] at k\n    exact absurd k (by decide)")
    ("counter_fold_same_entries" "!have k := h [] [([1], 1), ([2], 1)] [([2], 1), ([1], 1)] none1 pair1 (fun e => (List.Perm.swap _ _ _).mem_iff) [1]\n  exact absurd k (by decide)")
    ("counter_fold_pointwise_max" "!have k := ((h [([1], 1)] [([2], 1)] only1 only1 (by unfold Distinct; decide) (by unfold Distinct; decide)).2 [1]).1\n  exact absurd k (by decide)"))
  (control "crdt-90-tie-from-left" "lib/acr_tls_mods/acr_crdt.aln" "(if (fx> a b) a b))" "(if (fx>= a b) a b))"
    (same ("AlienNative.acr_crdt_fx_max" "funext a b\n  simp only [AcrCrdtExtracted.AlienNative.acr_crdt_fx_max, GateEdited.AlienNative.acr_crdt_fx_max, aFx61Gt, aFx61Ge, decide_eq_true_eq]\n  apply Int64.toInt_inj.mp\n  split <;> split <;> omega")
      ("acr_crdt_fx_max" "funext a b\n  cases a with\n  | int x =>\n    cases b with\n    | int y =>\n      simp only [AcrCrdtExtracted.acr_crdt_fx_max, GateEdited.acr_crdt_fx_max]\n      by_cases g : x = y\n      case pos => subst g; simp only [ite_self]\n      case neg =>\n        have e : aFxGt (AVal.int x) (AVal.int y) = aFxGe (AVal.int x) (AVal.int y) := by\n          have q : decide (x > y) = decide (x >= y) := decide_eq_decide.mpr (by omega)\n          simp only [aFxGt, aFxGe, q]\n        rw [e]\n    | _ => rfl\n  | _ => rfl"))
    ("counter_join_exact" "h 1 2")))
("AcrSupervisorExtracted"
  "theorem oneClock : forall t, List.Mem t [(5 : Int64)] -> Clock t := by
  intro t m; cases m with | head => decide | tail _ m => cases m
theorem timesInj {a b : List Int64} (h : times a = times b) : a = b := aOfList_injective aOfI64_injective h
"
  ("sup-01-window-edge" "lib/acr_tls_mods/acr_supervisor.aln" "(fx<= (fx- now t0) window-ns)"
    "(fx< (fx- now t0) window-ns)"
    ("prune_exact" "!have k : times [] = times [5] := h [5] 10 5 9 (by decide) (by decide) oneClock (by decide)\n  exact absurd (timesInj k) (by decide)")
    ("prune_keeps_every_recent" "!have k : times [] = times [5] := h [5] 10 5 9 (by decide) (by decide) oneClock (by decide) (by decide)\n  exact absurd (timesInj k) (by decide)"))
  ("sup-02-give-up-early" "lib/acr_tls_mods/acr_supervisor.aln" "(fx> recent-count max-restarts))"
    "(fx>= recent-count max-restarts))"
    ("give_up_iff_too_many" "!exact absurd (h [] [] 10 5 1 9 (by decide) (by decide) (fun t m => by cases m) (by decide) (by decide) (by decide) rfl) (by decide)"))
  ("sup-03-window-wraps" "lib/acr_tls_mods/acr_supervisor.aln" "((fx> max-seconds 1000000000) 1000000000000000000)"
    "((fx> max-seconds 2000000000) 1000000000000000000)"
    ("window_exact" "h 1500000000"))
  ("sup-04-forget-restarts" "lib/acr_tls_mods/acr_supervisor.aln" "(sup-prune-ts (cdr ts-list) now window-ns (cons t0 acc))"
    "(sup-prune-ts (cdr ts-list) now window-ns acc)"
    ("prune_keeps_every_recent" "!have k : times [] = times [5] := h [5] 10 5 9 (by decide) (by decide) oneClock (by decide) (by decide)\n  exact absurd (timesInj k) (by decide)"))
  (control "sup-90-clamp-at-limit" "lib/acr_tls_mods/acr_supervisor.aln" "((fx> max-seconds 1000000000) 1000000000000000000)" "((fx>= max-seconds 1000000000) 1000000000000000000)"
    (same ("AlienNative.sup_window_ns" "funext a\n  have l1 : (Int64.ofInt 1000000000).toInt = 1000000000 := alien_i64_ofInt_toInt (by omega) (by omega)\n  simp only [AcrSupervisorExtracted.AlienNative.sup_window_ns, GateEdited.AlienNative.sup_window_ns, aFx61Gt, aFx61Ge, l1, decide_eq_true_eq]\n  split\n  case isTrue => rfl\n  case isFalse =>\n    by_cases g : a.toInt = 1000000000\n    case pos => rw [Int64.toInt_inj.mp (g.trans l1.symm)]; decide\n    case neg => split <;> split <;> first | rfl | omega"))
    ("window_exact" "h 1500000000")))
("AcrSessionExtracted"
  "theorem one (s : Step) (h : stepFix s) : forall t, List.Mem t [s] -> stepFix t := by
  intro t m; cases m with | head => exact h | tail _ m => cases m
theorem f0 : alienInFix61I64 0 := by unfold alienInFix61I64 alienInFix61; decide
theorem f1 : alienInFix61I64 1 := by unfold alienInFix61I64 alienInFix61; decide
"
  ("session-01-dual-keeps-offer" "lib/acr_tls_mods/acr_session.aln" "((ProtocolOffer left right) (ProtocolSelect left right))"
    "((ProtocolOffer left right) (ProtocolOffer left right))"
    ("dual_exact" "!have k := h [.offer 0 0] (one _ (And.intro f0 f0)) (by decide) 9 (by decide)\n  have e : protocol_dual 9 (graph [.offer 0 0]) = graph [.offer 0 0] := rfl\n  rw [e] at k\n  simp [graph, stepVal, peer] at k"))
  ("session-02-swap-edges" "lib/acr_tls_mods/acr_session.aln" "((ProtocolSelect left right) (ProtocolOffer left right))"
    "((ProtocolSelect left right) (ProtocolOffer right left))"
    ("dual_involutive" "!have k := h [.select 0 1] (one _ (And.intro f0 f1)) (by decide) 9 (by decide)\n  have e : protocol_dual 9 (graph [.select 0 1]) = graph [.offer 1 0] := rfl\n  have g : protocol_dual 9 (graph [.offer 1 0]) = graph [.select 1 0] := rfl\n  rw [e, g] at k\n  simp [graph, stepVal, aOfI64] at k"))
  ("session-03-batch-rounds-up-twice" "lib/acr_tls_mods/acr_session.aln" "(fx+ (fx/ capacity 2) (fxand capacity 1))"
    "(fx+ (fx/ capacity 2) 1)"
    ("batch_exact" "h 2 (by decide) (by decide)"))
  (control "session-90-sum-reordered" "lib/acr_tls_mods/acr_session.aln" "(fx+ (fx/ capacity 2) (fxand capacity 1))" "(fx+ (fxand capacity 1) (fx/ capacity 2))"
    (same ("AlienNative.credit_batch" "funext a\n  simp only [AcrSessionExtracted.AlienNative.credit_batch, GateEdited.AlienNative.credit_batch, aFx61Add, aFxAddInt, Int.add_comm]"))
    ("batch_exact" "h 2 (by decide) (by decide)")))
("AcrHttpLineExtracted"
  ""
  ("http-01-allow-space" "lib/acr_tls_mods/acr_http_parse.aln" "(or (fx<= b 32) (fx= b 127))) nil)\n      (t (atom-loop"
    "(or (fx< b 32) (fx= b 127))) nil)\n      (t (atom-loop"
    ("wire_atom_exact" "!exact absurd (show true = false from congrArg aTruth (h [32] 9 (by decide) (by decide))) (by decide)")
    ("accepted_atom_cannot_split" "!exact h [32] 9 (by decide) (by decide) rfl 32 (List.Mem.head _) (by decide)"))
  ("http-02-allow-empty" "lib/acr_tls_mods/acr_http_parse.aln" "(and (stringp s) (fx> (len s) 0) (atom-loop s 0 (len s)))"
    "(and (stringp s) (atom-loop s 0 (len s)))"
    ("wire_atom_exact" "!exact absurd (show true = false from congrArg aTruth (h [] 9 (by decide) (by decide))) (by decide)"))
  ("http-03-skip-bytes" "lib/acr_tls_mods/acr_http_parse.aln" "(t (atom-loop s (fx+ i 1) n))"
    "(t (atom-loop s (fx+ i 2) n))"
    ("wire_atom_exact" "!exact absurd (show true = false from congrArg aTruth (h [65, 13] 9 (by decide) (by decide))) (by decide)")
    ("accepted_atom_cannot_split" "!exact h [65, 13] 9 (by decide) (by decide) rfl 13 (List.Mem.tail _ (List.Mem.head _)) (by decide)"))
  ("http-04-allow-delete" "lib/acr_tls_mods/acr_http_parse.aln" "(or (fx<= b 32) (fx= b 127))) nil)\n      (t (atom-loop"
    "(fx<= b 32)) nil)\n      (t (atom-loop"
    ("wire_atom_exact" "!have k := congrArg aTruth (h [127] 9 (by decide) (by decide))\n  exact absurd k (by decide)"))
  (control "http-90-tests-reordered" "lib/acr_tls_mods/acr_http_parse.aln" "(or (fx<= b 32) (fx= b 127))) nil)\n      (t (atom-loop"
    "(or (fx= b 127) (fx<= b 32))) nil)\n      (t (atom-loop"
    (same ("atom_loop" "funext m fuel\n  have e : forall x y : AVal, aTruth (if aTruth x = true then x else y) = (aTruth x || aTruth y) := by\n    intro x y\n    cases g : aTruth x\n    case false => simp only [g, Bool.false_eq_true, reduceIte, Bool.false_or]\n    case true => simp only [g, reduceIte, Bool.true_or]\n  induction fuel with\n  | zero => funext a b c; rfl\n  | succ n ih =>\n    funext a b c\n    simp only [AcrHttpLineExtracted.atom_loop, GateEdited.atom_loop, ih, e, Bool.or_comm]"))
    ("wire_atom_exact" "!have k := congrArg aTruth (h [127] 9 (by decide) (by decide))\n  exact absurd k (by decide)")))
("AcrH3FrameExtracted"
  ""
  ("h3-01-allow-max-push-id" "lib/acr_tls_mods/acr_h3.aln" "(fx<= ft 9)) (fx= ft 13)" "(fx<= ft 9)) (fx= ft 14)"
    ("frame_accepted_iff" "h 13 true true")
    ("forbidden_frame_code" "h 13 true true (by decide)"))
  ("h3-02-accept-truncated" "lib/acr_tls_mods/acr_h3.aln" "((req-forbidden ft) 261) ((not valid) 262)" "((req-forbidden ft) 261) ((not valid) 0)"
    ("frame_accepted_iff" "h 0 false true")
    ("truncated_frame_code" "h 0 true (by decide)"))
  ("h3-03-truncation-first" "lib/acr_tls_mods/acr_h3.aln" "((req-forbidden ft) 261) ((not valid) 262)" "((not valid) 262) ((req-forbidden ft) 261)"
    ("forbidden_frame_code" "h 4 false true (by decide)"))
  ("h3-04-push-code" "lib/acr_tls_mods/acr_h3.aln" "((fx= ft 5) (if response 264 261))" "((fx= ft 5) (if response 261 264))"
    ("forbidden_frame_code" "h 5 true true (by decide)"))
  (control "h3-90-tests-reordered" "lib/acr_tls_mods/acr_h3.aln" "(or (and (fx>= ft 2) (fx<= ft 9)) (fx= ft 13))" "(or (fx= ft 13) (and (fx>= ft 2) (fx<= ft 9)))"
    (same ("AlienNative.req_forbidden" "funext a\n  simp only [AcrH3FrameExtracted.AlienNative.req_forbidden, GateEdited.AlienNative.req_forbidden, Bool.or_comm]"))
    ("forbidden_frame_code" "h 13 true true (by decide)")))
