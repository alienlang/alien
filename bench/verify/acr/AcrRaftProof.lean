-- @alien-proof: extracted
-- @alien-extraction-check: bench/verify/app_bind/check-acr-extraction.aln
/- Raft decision rules proved over code extracted from `lib/acr_raft_wire.aln` and `lib/acr_raft_store.aln`.

   Shipped callers of the extracted functions, all in `lib/acr_raft.aln` unless noted:
   - `vote-code`: `raft-request-vote`, the RequestVote handler.
   - `log-up-to-date-p`: inside `vote-code`, and the exported `raft-log-up-to-date`.
   - `majority-p`: the exported `raft-majority`, `maybe-win`, `note-ack`, `answer-reads`, `router-best-leader-voters`,
     `find-quorum-bsearch`, `find-figure8-commit-voters`.
   - `leader-commit`: `find-figure8-commit-voters` and the three-voter path of `append-reply-voters`.
   - `follower-commit`: `raft-append-entries` and `st-follower-append-commit`, the one-entry append.
   - `merge-code`: `merge-contiguous`, once per AppendEntries entry, and the one-entry path of
     `raft-append-entries`.
   - `config-ok-p`: `handle-config-write`.
   - `voters-add`, `voters-rem`: `apply-cfg-cmd` in `lib/acr_raft_wire.aln`. `voters-has`: `handle-config-write`,
     `append-reply-voters`, `node-progress` and `node-tick`.
   - `pack-append`, the `pack-put-*` functions and their readers: the actor mailbox transport. `pack-put-append`, the
     exported form of the packer, uses the same functions.
   `bench/verify/app_bind/live_callers.sexp` pins the expression each caller uses. The gate finds the callers in `lib/`
   and `examples/` itself, and fails when one is not listed or its text changes. That is an alarm for edits. It is no
   proof that a caller acts on the answer.

   Decisions that production still makes without these functions, so the theorems do not cover them:
   - `node-handle-put-append` takes a leader's single new entry at the end of the log by an inline guard instead of
     `merge-code`. A fault in that guard is not caught here.
   - `append-reply-voters` commits in a group of three voters as soon as one other voter has the entry. It takes the
     majority as given there and calls only `leader-commit`.
   - `find-figure8-commit-voters` repeats the term and order tests of `leader-commit` to return early.
   - `start-election` records the candidate's vote for itself without `vote-code`.

   Not covered:
   - Scheduling, message delivery, loss, reordering, timers, memory ordering, disk IO and crashes.
   - The effectful callers. That `raft-request-vote` records the vote it granted, that a granted vote and an accepted
     entry are on disk before the reply, and that an entry whose write failed is not accepted, is tested by
     `tests/acr/net/distribution/t_w11e_raft_wal_membership.aln`, not proved here.
   - The tally loops `count-votes-voters`, `count-replicated-voters` and `count-acked-voters`. They read
     maps with integer keys, which `alien-lean` cannot extract. The quorum theorems count over the voter
     list with `List.countP`, which is a specification of those loops and not their code.
   - Cluster-wide election safety, log matching and leader completeness over a run of the protocol. The
     theorems below are the local steps such an argument needs. They do not add up to it. -/
import Init
import AlienPrelude
import AlienTypedPrelude
import AcrRaftExtracted

namespace AcrRaftProof

open AlienPrelude AlienTypedPrelude AcrRaftExtracted

set_option linter.unusedSimpArgs false
set_option linter.unusedSectionVars false

abbrev majorityP := AlienNative.acr_raft_wire_majority_p
abbrev upToDateP := AlienNative.acr_raft_wire_log_up_to_date_p
abbrev voteCode := AlienNative.acr_raft_wire_vote_code
abbrev leaderCommit := AlienNative.acr_raft_wire_leader_commit
abbrev followerCommit := AlienNative.acr_raft_wire_follower_commit
abbrev mergeCode := AlienNative.acr_raft_wire_merge_code
abbrev configOkP := AlienNative.acr_raft_wire_config_ok_p
abbrev packAppend := AlienNative.acr_raft_wire_pack_append
abbrev putOkP := AlienNative.acr_raft_wire_pack_put_base_ok_p
abbrev putA := AlienNative.acr_raft_wire_pack_put_a
abbrev putTo := AlienNative.acr_raft_wire_pack_put_to
abbrev putB := AlienNative.acr_raft_wire_pack_put_b
abbrev putC := AlienNative.acr_raft_wire_pack_put_c

/-- A 61-bit fixnum, the domain on which every extracted integer argument is guarded at run time. -/
abbrev Fix := alienInFix61I64

/-! ## Fixnum support -/

private theorem lit {n : Int} (h1 : -1152921504606846976 <= n) (h2 : n < 1152921504606846976) :
    (Int64.ofInt n).toInt = n := alien_i64_ofInt_toInt (by omega) (by omega)

private theorem l0 : (Int64.ofInt 0).toInt = 0 := lit (by omega) (by omega)
private theorem l1 : (Int64.ofInt 1).toInt = 1 := lit (by omega) (by omega)
private theorem l2 : (Int64.ofInt 2).toInt = 2 := lit (by omega) (by omega)
private theorem l3 : (Int64.ofInt 3).toInt = 3 := lit (by omega) (by omega)
private theorem l4 : (Int64.ofInt 4).toInt = 4 := lit (by omega) (by omega)
private theorem lmax : (Int64.ofInt 1152921504606846974).toInt = 1152921504606846974 := lit (by omega) (by omega)
private theorem lcap : (Int64.ofInt 1152921504606846973).toInt = 1152921504606846973 := lit (by omega) (by omega)

private theorem fix_iff (x : Int64) :
    Fix x <-> (-1152921504606846976 <= x.toInt /\ x.toInt < 1152921504606846976) := by
  unfold Fix alienInFix61I64 alienInFix61 aFxHalf; omega

private theorem add1 {x : Int64} (h : Fix x) (hx : x.toInt < 1152921504606846975) :
    (aFx61Add x (Int64.ofInt 1)).toInt = x.toInt + 1 := by
  have hf := (fix_iff x).1 h
  have := aFx61Add_no_wrap x (Int64.ofInt 1) h ((fix_iff _).2 (by rw [l1]; omega))
    (by unfold alienInFix61 aFxHalf; rw [l1]; omega)
  rw [this, l1]

/-! ## Votes -/

/-- The log comparison is exactly Raft's order on the last entry: higher term first, then higher index. -/
theorem log_up_to_date_iff (ct ci vt vi : Int64) :
    upToDateP ct ci vt vi = true <->
      (vt.toInt < ct.toInt \/ (ct.toInt = vt.toInt /\ vi.toInt <= ci.toInt)) := by
  simp only [upToDateP, AlienNative.acr_raft_wire_log_up_to_date_p, aFx61Gt, aFx61Eq, aFx61Ge,
    Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]

/-- Election restriction: if the voter's tail is at least as new as some entry, so is the tail of every
    candidate the voter accepts. -/
theorem log_up_to_date_trans (ct ci vt vi et ei : Int64) (h1 : upToDateP ct ci vt vi = true)
    (h2 : upToDateP vt vi et ei = true) : upToDateP ct ci et ei = true := by
  rw [log_up_to_date_iff] at *; omega

/-- The value of `vote-code`: 0 for a stale or malformed request, 2 for a grant, 1 for a refusal. -/
private theorem vote_value (cur vote lt li cand term clt cli : Int64) (hv : Bool) :
    (voteCode cur hv vote lt li cand term clt cli).toInt =
      if term.toInt < cur.toInt \/ term.toInt < 0 \/ 1152921504606846974 <= term.toInt \/ cand.toInt < 0 \/
          clt.toInt < 0 \/ term.toInt < clt.toInt \/ cli.toInt < 0 \/ 1152921504606846974 <= cli.toInt then 0
      else if (cur.toInt < term.toInt \/ hv = false \/ vote.toInt = cand.toInt) /\ upToDateP clt cli lt li = true
      then 2 else 1 := by
  simp only [voteCode, AlienNative.acr_raft_wire_vote_code, aFx61Gt, aFx61Eq, aFx61Ge, aFx61Lt, l0, lmax,
    Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true', gt_iff_lt, ge_iff_le]
  split
  next => exact l0
  next => split; exact l2; exact l1

/-- A vote is granted exactly when the request is well formed, its term is not stale, the voter has no
    other vote in that term, and the candidate's log is at least as new as the voter's. -/
theorem vote_grant_iff (cur vote lt li cand term clt cli : Int64) (hv : Bool) :
    (voteCode cur hv vote lt li cand term clt cli).toInt = 2 <->
      (cur.toInt <= term.toInt /\ 0 <= term.toInt /\ term.toInt < 1152921504606846974 /\ 0 <= cand.toInt /\
        0 <= clt.toInt /\ clt.toInt <= term.toInt /\ 0 <= cli.toInt /\ cli.toInt < 1152921504606846974) /\
      (cur.toInt < term.toInt \/ hv = false \/ vote.toInt = cand.toInt) /\
      (lt.toInt < clt.toInt \/ (clt.toInt = lt.toInt /\ li.toInt <= cli.toInt)) := by
  rw [vote_value, <- log_up_to_date_iff]
  split
  next h => constructor <;> intro g <;> omega
  next h =>
    split
    next g => exact Iff.intro (fun _ => And.intro (by omega) g) (fun _ => rfl)
    next g => exact Iff.intro (fun k => by omega) (fun k => absurd k.2 g)

/-- A request that a voter in term `cur` considers: its term is not stale and every field is in range. -/
abbrev voteRequestOk (cur cand term clt cli : Int64) : Prop :=
  cur.toInt <= term.toInt /\ 0 <= term.toInt /\ term.toInt < 1152921504606846974 /\ 0 <= cand.toInt /\
  0 <= clt.toInt /\ clt.toInt <= term.toInt /\ 0 <= cli.toInt /\ cli.toInt < 1152921504606846974

/-- The voter has no vote for another candidate in that term, and the candidate's log is at least as new as its own. -/
abbrev mayGrant (cur vote lt li cand term clt cli : Int64) (hv : Bool) : Prop :=
  (cur.toInt < term.toInt \/ hv = false \/ vote.toInt = cand.toInt) /\
  (lt.toInt < clt.toInt \/ (clt.toInt = lt.toInt /\ li.toInt <= cli.toInt))

/-- Every verdict, exactly. 0 (ignore) for a request that is not considered, 2 (grant) for one that may be granted, and
    1 (refuse) for every other one. There is no fourth verdict. `raft-request-vote` grants on any code other than 0
    and 1, so a refusal under another code would be a second vote in the same term. -/
theorem vote_verdict_exact (cur vote lt li cand term clt cli : Int64) (hv : Bool) :
    ((voteCode cur hv vote lt li cand term clt cli).toInt = 0 <-> Not (voteRequestOk cur cand term clt cli)) /\
    ((voteCode cur hv vote lt li cand term clt cli).toInt = 1 <-> voteRequestOk cur cand term clt cli /\
      Not (mayGrant cur vote lt li cand term clt cli hv)) /\
    ((voteCode cur hv vote lt li cand term clt cli).toInt = 2 <-> voteRequestOk cur cand term clt cli /\
      mayGrant cur vote lt li cand term clt cli hv) /\
    0 <= (voteCode cur hv vote lt li cand term clt cli).toInt /\
    (voteCode cur hv vote lt li cand term clt cli).toInt <= 2 := by
  simp only [vote_value, log_up_to_date_iff, voteRequestOk, mayGrant]
  cases hv <;> simp only [Bool.true_eq_false, false_or, true_or, or_true, true_and]
  all_goals (split; omega; split <;> omega)

/-- One vote per term: after a grant the voter's term is `term` and its vote is `c1`. Any later grant in
    that same term goes to the same candidate, whatever its log. -/
theorem one_vote_per_term (lt li c1 c2 term clt cli : Int64)
    (h : (voteCode term true c1 lt li c2 term clt cli).toInt = 2) : c2 = c1 := by
  rw [vote_grant_iff] at h
  have h2 := h.2.1
  apply Int64.toInt_inj.mp
  rcases h2 with h2 | h2 | h2
  case inl => omega
  case inr.inl => exact absurd h2 (by decide)
  case inr.inr => exact h2.symm

/-- A verdict of 0, which leaves the voter's state alone, is given exactly to stale or malformed requests. -/
theorem vote_reject_iff (cur vote lt li cand term clt cli : Int64) (hv : Bool) :
    (voteCode cur hv vote lt li cand term clt cli).toInt = 0 <->
      (term.toInt < cur.toInt \/ term.toInt < 0 \/ 1152921504606846974 <= term.toInt \/ cand.toInt < 0 \/
        clt.toInt < 0 \/ term.toInt < clt.toInt \/ cli.toInt < 0 \/ 1152921504606846974 <= cli.toInt) := by
  rw [vote_value]
  split
  next h => exact Iff.intro (fun _ => h) (fun _ => rfl)
  next h =>
    refine Iff.intro (fun g => ?_) (fun g => absurd g h)
    split at g <;> omega

/-! ## Commit index -/

/-- Figure 8 rule: a leader's commit index moves only to a newer entry of its own term, and then to exactly
    that entry. In every other case it stays where it was. -/
theorem leader_commit_figure8 (cur q qterm term : Int64) :
    leaderCommit cur q qterm term =
      if cur.toInt < q.toInt /\ qterm.toInt = term.toInt then q else cur := by
  simp only [leaderCommit, AlienNative.acr_raft_wire_leader_commit, aFx61Gt, aFx61Eq,
    Bool.and_eq_true, decide_eq_true_eq]

/-- A leader never commits an entry of an earlier term directly. -/
theorem leader_commit_needs_current_term (cur q qterm term : Int64)
    (h : leaderCommit cur q qterm term = cur -> False) : qterm.toInt = term.toInt /\ cur.toInt < q.toInt := by
  rw [leader_commit_figure8] at h
  split at h
  next g => exact And.intro g.2 g.1
  next g => exact absurd rfl h

private theorem follower_value (old sent last : Int64) :
    (followerCommit old sent last).toInt = max old.toInt (min sent.toInt last.toInt) := by
  simp only [followerCommit, AlienNative.acr_raft_wire_follower_commit, aFx61Gt, aFx61Lt, aFx61Ge,
    Bool.and_eq_true, decide_eq_true_eq]
  split
  next h => omega
  next h => split <;> omega

/-- A follower's commit index never moves back. -/
theorem follower_commit_monotone (old sent last : Int64) :
    old.toInt <= (followerCommit old sent last).toInt := by rw [follower_value]; omega

/-- A follower never commits past the leader's commit index or past the last entry this RPC verified,
    except by keeping what it had already committed. -/
theorem follower_commit_bounded (old sent last : Int64) :
    (followerCommit old sent last).toInt <= max old.toInt sent.toInt /\
    (followerCommit old sent last).toInt <= max old.toInt last.toInt := by rw [follower_value]; omega

/-- It does follow the leader: the result reaches the smaller of the two bounds. -/
theorem follower_commit_follows (old sent last : Int64) :
    min sent.toInt last.toInt <= (followerCommit old sent last).toInt := by rw [follower_value]; omega

/-! ## Log matching -/

/-- The value of `merge-code` on a log whose tail index leaves room for one more entry. -/
private theorem merge_value (i et ex rpc prev snap last commit loc : Int64) (hl : Fix last)
    (hr : last.toInt < 1152921504606846975) :
    (mergeCode i et ex rpc prev snap last commit loc).toInt =
      if i.toInt = ex.toInt /\ 0 <= et.toInt /\ ex.toInt < 1152921504606846974 then
        if i.toInt < snap.toInt then 1
        else if rpc.toInt < et.toInt \/ et.toInt < prev.toInt \/ last.toInt + 1 < i.toInt then 0
        else if snap.toInt < i.toInt /\ i.toInt = last.toInt + 1 then 3
        else if loc.toInt = et.toInt then 2
        else if i.toInt = snap.toInt \/ i.toInt <= commit.toInt then 0 else 4
      else 0 := by
  simp only [mergeCode, AlienNative.acr_raft_wire_merge_code, aFx61Gt, aFx61Eq, aFx61Ge, aFx61Lt, aFx61Le,
    l0, lmax, add1 hl hr, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
  repeat' split
  all_goals first | exact l0 | exact l1 | exact l2 | exact l3 | exact l4 | (exfalso; omega)

/-- Truncation is allowed only for a real conflict above both the snapshot and the commit index, so a
    committed entry is never overwritten. -/
theorem merge_never_truncates_committed (i et ex rpc prev snap last commit loc : Int64) (hl : Fix last)
    (hr : last.toInt < 1152921504606846975)
    (h : (mergeCode i et ex rpc prev snap last commit loc).toInt = 4) :
    commit.toInt < i.toInt /\ snap.toInt < i.toInt /\ i.toInt <= last.toInt /\ (loc.toInt = et.toInt -> False) := by
  rw [merge_value _ _ _ _ _ _ _ _ _ hl hr] at h
  repeat (split at h; try omega)
  all_goals omega

/-- An append happens only directly after the last entry, so the log has no gaps. -/
theorem merge_appends_at_tail (i et ex rpc prev snap last commit loc : Int64) (hl : Fix last)
    (hr : last.toInt < 1152921504606846975)
    (h : (mergeCode i et ex rpc prev snap last commit loc).toInt = 3) :
    i.toInt = last.toInt + 1 /\ snap.toInt < i.toInt := by
  rw [merge_value _ _ _ _ _ _ _ _ _ hl hr] at h
  repeat (split at h; try omega)
  all_goals omega

/-- An entry is kept as matching only when the local term at that index equals the sent term. -/
theorem merge_keeps_only_matching (i et ex rpc prev snap last commit loc : Int64) (hl : Fix last)
    (hr : last.toInt < 1152921504606846975)
    (h : (mergeCode i et ex rpc prev snap last commit loc).toInt = 2) :
    loc.toInt = et.toInt /\ snap.toInt <= i.toInt /\ i.toInt <= last.toInt + 1 := by
  rw [merge_value _ _ _ _ _ _ _ _ _ hl hr] at h
  repeat (split at h; try omega)
  all_goals omega

/-- Every entry above the snapshot that is not rejected is the next expected one, and its term lies between
    the previous entry's term and the leader's term. Terms therefore never decrease along the log. -/
theorem merge_terms_monotone (i et ex rpc prev snap last commit loc : Int64) (hl : Fix last)
    (hr : last.toInt < 1152921504606846975) (hs : snap.toInt <= i.toInt)
    (h : (mergeCode i et ex rpc prev snap last commit loc).toInt = 0 -> False) :
    i.toInt = ex.toInt /\ 0 <= et.toInt /\ prev.toInt <= et.toInt /\ et.toInt <= rpc.toInt := by
  rw [merge_value _ _ _ _ _ _ _ _ _ hl hr] at h
  repeat (split at h; try omega)
  all_goals first | omega | exact absurd rfl h

/-- A well-formed next entry is refused only when it contradicts the snapshot or a committed entry. -/
theorem merge_accepts_valid (i et ex rpc prev snap last commit loc : Int64) (hl : Fix last)
    (hr : last.toInt < 1152921504606846975) (hi : i.toInt = ex.toInt) (h0 : 0 <= et.toInt)
    (hm : ex.toInt < 1152921504606846974) (hp : prev.toInt <= et.toInt) (ht : et.toInt <= rpc.toInt)
    (hg : i.toInt <= last.toInt + 1) (h : (mergeCode i et ex rpc prev snap last commit loc).toInt = 0) :
    (loc.toInt = et.toInt -> False) /\ (i.toInt = snap.toInt \/ i.toInt <= commit.toInt) := by
  rw [merge_value _ _ _ _ _ _ _ _ _ hl hr] at h
  repeat (split at h; try omega)
  all_goals omega

/-- An entry that may follow the last one checked: the next expected index, a real term, and room in the log. -/
abbrev expected (i et ex : Int64) : Prop :=
  i.toInt = ex.toInt /\ 0 <= et.toInt /\ ex.toInt < 1152921504606846974

/-- Its term also lies between the previous entry's term and the leader's, and it leaves no gap in the log. -/
abbrev orderly (i et rpc prev last : Int64) : Prop :=
  prev.toInt <= et.toInt /\ et.toInt <= rpc.toInt /\ i.toInt <= last.toInt + 1

/-- The entry goes directly behind the last one, above the snapshot. -/
abbrev atTail (i snap last : Int64) : Prop := snap.toInt < i.toInt /\ i.toInt = last.toInt + 1

/-- Every verdict, exactly. 1 (skip) only below the snapshot, so a conflict or a new entry is never skipped. 2 (keep)
    for a matching term, 3 (append) at the tail, 4 (truncate) for a conflict above both the snapshot and the commit
    index. Everything else is 0 (reject). -/
theorem merge_verdict_exact (i et ex rpc prev snap last commit loc : Int64) (hl : Fix last)
    (hr : last.toInt < 1152921504606846975) :
    ((mergeCode i et ex rpc prev snap last commit loc).toInt = 1 <-> expected i et ex /\ i.toInt < snap.toInt) /\
    ((mergeCode i et ex rpc prev snap last commit loc).toInt = 2 <-> expected i et ex /\ snap.toInt <= i.toInt /\
      orderly i et rpc prev last /\ Not (atTail i snap last) /\ loc.toInt = et.toInt) /\
    ((mergeCode i et ex rpc prev snap last commit loc).toInt = 3 <-> expected i et ex /\
      orderly i et rpc prev last /\ atTail i snap last) /\
    ((mergeCode i et ex rpc prev snap last commit loc).toInt = 4 <-> expected i et ex /\ snap.toInt < i.toInt /\
      orderly i et rpc prev last /\ Not (atTail i snap last) /\ Not (loc.toInt = et.toInt) /\
      commit.toInt < i.toInt) /\
    0 <= (mergeCode i et ex rpc prev snap last commit loc).toInt /\
    (mergeCode i et ex rpc prev snap last commit loc).toInt <= 4 := by
  rw [merge_value _ _ _ _ _ _ _ _ _ hl hr]
  repeat' split
  all_goals omega

/-! ## Membership -/

/-- A membership change is admitted exactly when the previous change is committed, the log has room, the id
    is valid, an added voter is new, and a removed voter is present and not the last one. -/
theorem config_ok_iff (cfg commit last nid nv : Int64) (add member : Bool) :
    configOkP cfg commit last nid add member nv = true <->
      cfg.toInt <= commit.toInt /\ last.toInt < 1152921504606846973 /\ 0 <= nid.toInt /\
      (add = true -> member = false) /\ (add = false -> member = true /\ 1 < nv.toInt) := by
  simp only [configOkP, AlienNative.acr_raft_wire_config_ok_p, aFx61Le, aFx61Lt, aFx61Ge, aFx61Gt, l0, l1, lcap,
    Bool.and_eq_true, decide_eq_true_eq]
  cases add <;> cases member <;> simp

/-! ## Packed mailbox words -/

private theorem emod_id {a : Int} (h0 : 0 <= a) (h : a < 1152921504606846976) :
    (Int.emod a aFxModVal).toNat = a.toNat := by
  have : Int.emod a aFxModVal = a := Int.emod_eq_of_lt h0 (by unfold aFxModVal; omega)
  rw [this]

private theorem wrap_id {a : Int} (h0 : 0 <= a) (h : a < 1152921504606846976) : aFxWrap a = a :=
  alien_fxWrap_of_bounds (by unfold alienInFix61 aFxHalf; omega)

private theorem shift_amount (k : Nat) (hk : k < 60) : (Int.emod (aFxWrap (k : Int)) 64).toNat = k := by
  rw [wrap_id (by omega) (by omega)]
  have : Int.emod (k : Int) 64 = k := Int.emod_eq_of_lt (by omega) (by omega)
  rw [this]; rfl

private theorem shl (x : Int64) (k : Nat) (hk : k < 60) (h0 : 0 <= x.toInt)
    (h1 : x.toInt < 1152921504606846976) (h : x.toInt * (2 ^ k : Nat) < 1152921504606846976) :
    (aFx61ShlLit x k).toInt = x.toInt * (2 ^ k : Nat) := by
  have hn : 0 <= x.toInt * ((2 ^ k : Nat) : Int) := Int.mul_nonneg h0 (Int.natCast_nonneg _)
  have e : Int.ofNat (x.toInt.toNat <<< k) = x.toInt * ((2 ^ k : Nat) : Int) := by
    rw [Nat.shiftLeft_eq]
    show ((x.toInt.toNat * 2 ^ k : Nat) : Int) = _
    rw [Int.natCast_mul, Int.toNat_of_nonneg h0]
  simp only [aFx61ShlLit, aFx61OfInt_toInt, aFxShlInt, shift_amount k hk, emod_id h0 h1, e]
  rw [wrap_id hn h, wrap_id hn h]

private theorem shr (x : Int64) (k : Nat) (hk : k < 60) (h0 : 0 <= x.toInt)
    (h1 : x.toInt < 1152921504606846976) : (aFx61ShrLit x k).toInt = x.toInt / (2 ^ k : Nat) := by
  have e : Int.fdiv x.toInt ((2 : Int) ^ k) = x.toInt / ((2 ^ k : Nat) : Int) := by
    rw [Int.fdiv_eq_ediv]
    have : (0 : Int) <= (2 : Int) ^ k := Int.pow_nonneg (by omega)
    simp [this]
  have hn : 0 <= x.toInt / ((2 ^ k : Nat) : Int) := Int.ediv_nonneg h0 (Int.natCast_nonneg _)
  have hl : x.toInt / ((2 ^ k : Nat) : Int) <= x.toInt := Int.ediv_le_self _ h0
  simp only [aFx61ShrLit, aFx61OfInt_toInt, aFxShrInt, shift_amount k hk, wrap_id h0 h1, e]
  rw [wrap_id hn (by omega), wrap_id hn (by omega)]

private theorem or_low (a b : Int64) (k : Nat) (c : Int) (hc : 0 <= c) (ha : a.toInt = c * (2 ^ k : Nat))
    (h0 : 0 <= b.toInt) (hb : b.toInt < (2 ^ k : Nat)) (h : a.toInt + b.toInt < 1152921504606846976) :
    (aFx61Or a b).toInt = a.toInt + b.toInt := by
  have ha0 : 0 <= a.toInt := by rw [ha]; exact Int.mul_nonneg hc (by omega)
  have e : Int.ofNat (a.toInt.toNat ||| b.toInt.toNat) = a.toInt + b.toInt := by
    have e1 : a.toInt.toNat = c.toNat <<< k := by
      rw [ha, Nat.shiftLeft_eq, Int.toNat_mul hc (by omega)]; rfl
    rw [e1, <- Nat.shiftLeft_add_eq_or_of_lt (by omega), <- e1]
    show ((a.toInt.toNat + b.toInt.toNat : Nat) : Int) = _
    omega
  simp only [aFx61Or, aFx61OfInt_toInt, aFxOrInt, emod_id ha0 (by omega : a.toInt < 1152921504606846976),
    emod_id h0 (by omega : b.toInt < 1152921504606846976), e]
  rw [wrap_id (by omega) h, wrap_id (by omega) h]

/-- `fxor` on non-negative fixnums, stated on natural numbers. -/
private theorem or_both (a b : Int64) (h0 : 0 <= a.toInt) (h1 : a.toInt < 1152921504606846976) (h2 : 0 <= b.toInt)
    (h3 : b.toInt < 1152921504606846976) : (aFx61Or a b).toInt = ((a.toInt.toNat ||| b.toInt.toNat : Nat) : Int) := by
  have l : a.toInt.toNat ||| b.toInt.toNat < 2 ^ 60 := Nat.or_lt_two_pow (by omega) (by omega)
  have e : Int.ofNat (a.toInt.toNat ||| b.toInt.toNat) = ((a.toInt.toNat ||| b.toInt.toNat : Nat) : Int) := rfl
  simp only [aFx61Or, aFx61OfInt_toInt, aFxOrInt, emod_id h0 h1, emod_id h2 h3, e]
  have n0 : (0 : Int) <= ((a.toInt.toNat ||| b.toInt.toNat : Nat) : Int) := Int.natCast_nonneg _
  have n1 : ((a.toInt.toNat ||| b.toInt.toNat : Nat) : Int) < 1152921504606846976 := by omega
  rw [wrap_id n0 n1, wrap_id n0 n1]

private theorem or_nat (a b : Int64) (h0 : 0 <= a.toInt) (h1 : a.toInt < 1152921504606846976) (h2 : 0 <= b.toInt)
    (h3 : b.toInt < 1152921504606846976) : (aFx61Or a b).toInt.toNat = a.toInt.toNat ||| b.toInt.toNat := by
  rw [or_both a b h0 h1 h2 h3]; rfl

private theorem or_nonneg (a b : Int64) (h0 : 0 <= a.toInt) (h1 : a.toInt < 1152921504606846976) (h2 : 0 <= b.toInt)
    (h3 : b.toInt < 1152921504606846976) : 0 <= (aFx61Or a b).toInt := by
  rw [or_both a b h0 h1 h2 h3]; omega

private theorem mask (x : Int64) (k : Nat) (m : Int) (hm : m = (2 ^ k : Nat) - 1)
    (hs : m < 1152921504606846976) (h0 : 0 <= x.toInt) (h1 : x.toInt < 1152921504606846976) :
    (aFx61And x (Int64.ofInt m)).toInt = x.toInt % (2 ^ k : Nat) := by
  have hp : 0 < 2 ^ k := Nat.two_pow_pos k
  have hm0 : 0 <= m := by omega
  have hl : (Int64.ofInt m).toInt = m := lit (by omega) hs
  have e : Int.ofNat (x.toInt.toNat &&& m.toNat) = x.toInt % ((2 ^ k : Nat) : Int) := by
    have e1 : m.toNat = 2 ^ k - 1 := by omega
    rw [e1, Nat.and_two_pow_sub_one_eq_mod]
    show ((x.toInt.toNat % 2 ^ k : Nat) : Int) = _
    rw [Int.natCast_emod, Int.toNat_of_nonneg h0]
  have hn : 0 <= x.toInt % ((2 ^ k : Nat) : Int) := Int.emod_nonneg _ (by omega)
  have hu : x.toInt % ((2 ^ k : Nat) : Int) < ((2 ^ k : Nat) : Int) := Int.emod_lt_of_pos _ (by omega)
  simp only [aFx61And, aFx61OfInt_toInt, aFxAndInt, hl, emod_id h0 h1, emod_id hm0 hs, e]
  rw [wrap_id hn (by omega), wrap_id hn (by omega)]

private theorem shl_ (x : Int64) (k : Int) (P : Int) (n : Nat) (hk : k = n) (hP : P = (2 ^ n : Nat)) (hn : n < 60)
    (h0 : 0 <= x.toInt) (h1 : x.toInt < 1152921504606846976) (h : x.toInt * P < 1152921504606846976) :
    (aFx61ShlLit x k).toInt = x.toInt * P := by
  subst hk; subst hP; exact shl x n hn h0 h1 h

private theorem shr_ (x : Int64) (k : Int) (P : Int) (n : Nat) (hk : k = n) (hP : P = (2 ^ n : Nat)) (hn : n < 60)
    (h0 : 0 <= x.toInt) (h1 : x.toInt < 1152921504606846976) : (aFx61ShrLit x k).toInt = x.toInt / P := by
  subst hk; subst hP; exact shr x n hn h0 h1

private theorem or_ (a b : Int64) (P c : Int) (n : Nat) (hP : P = (2 ^ n : Nat)) (hc : 0 <= c)
    (ha : a.toInt = c * P) (h0 : 0 <= b.toInt) (hb : b.toInt < P) (h : a.toInt + b.toInt < 1152921504606846976) :
    (aFx61Or a b).toInt = a.toInt + b.toInt := by
  subst hP; exact or_low a b n c hc ha h0 hb h

private theorem mask_ (x : Int64) (m P : Int) (n : Nat) (hP : P = (2 ^ n : Nat)) (hm : m = P - 1)
    (hs : m < 1152921504606846976) (h0 : 0 <= x.toInt) (h1 : x.toInt < 1152921504606846976) :
    (aFx61And x (Int64.ofInt m)).toInt = x.toInt % P := by
  subst hP; exact mask x n m hm hs h0 h1

/-- The three-field word `[hi | mid:10 | lo]` as a sum. -/
private theorem word3 (hi mid lo : Int64) (kh km : Int) (Ph Pm : Int) (nh nm : Nat) (hkh : kh = nh)
    (hkm : km = nm) (hPh : Ph = (2 ^ nh : Nat)) (hPm : Pm = (2 ^ nm : Nat)) (hs : Ph = 1024 * Pm)
    (hn : nh < 60) (hnm : nm < 60) (h1 : 0 <= hi.toInt) (h2 : hi.toInt * Ph + Ph <= 1152921504606846976)
    (h3 : 0 <= mid.toInt) (h4 : mid.toInt < 1024) (h5 : 0 <= lo.toInt) (h6 : lo.toInt < Pm) :
    (aFx61Or (aFx61ShlLit hi kh) (aFx61Or (aFx61ShlLit mid km) lo)).toInt =
      hi.toInt * Ph + mid.toInt * Pm + lo.toInt := by
  have hq : mid.toInt * Pm <= 1023 * Pm := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
  have hq0 : 0 <= mid.toInt * Pm := Int.mul_nonneg h3 (by omega)
  have hh0 : 0 <= hi.toInt * Ph := Int.mul_nonneg h1 (by omega)
  have hhi : hi.toInt * 1 <= hi.toInt * Ph := Int.mul_le_mul_of_nonneg_left (by omega) h1
  have e1 := shl_ hi kh Ph nh hkh hPh hn h1 (by omega) (by omega)
  have e2 := shl_ mid km Pm nm hkm hPm hnm h3 (by omega) (by omega)
  have e3 := or_ (aFx61ShlLit mid km) lo Pm mid.toInt nm hPm h3 e2 h5 h6 (by omega)
  have e4 := or_ (aFx61ShlLit hi kh) _ Ph hi.toInt nh hPh h1 e1 (by rw [e3]; omega) (by rw [e3]; omega)
    (by rw [e3]; omega)
  rw [e4, e3, e1, e2]; omega

/-- The two-field word `[hi | lo:29]` as a sum. -/
private theorem word2 (hi lo : Int64) (h1 : 0 <= hi.toInt) (h2 : hi.toInt < 536870912) (h3 : 0 <= lo.toInt)
    (h4 : lo.toInt < 536870912) :
    (aFx61Or (aFx61ShlLit hi 29) lo).toInt = hi.toInt * 536870912 + lo.toInt := by
  have e1 := shl_ hi 29 536870912 29 rfl rfl (by omega) h1 (by omega) (by omega)
  rw [or_ _ lo 536870912 hi.toInt 29 rfl h1 e1 h3 h4 (by omega), e1]

/-- The inclusive field ranges of an `AppendEntries` reply that fits the packed form. -/
def replyFits (src dst term idx round : Int64) : Prop :=
  (0 <= src.toInt /\ src.toInt < 1024) /\ (0 <= dst.toInt /\ dst.toInt < 1024) /\
  (0 <= term.toInt /\ term.toInt < 549755813888) /\ (0 <= idx.toInt /\ idx.toInt < 536870912) /\
  (0 <= round.toInt /\ round.toInt < 536870912)

private theorem p1024 : (Int64.ofInt 1024).toInt = 1024 := lit (by omega) (by omega)
private theorem p39 : (Int64.ofInt 549755813888).toInt = 549755813888 := lit (by omega) (by omega)
private theorem p29 : (Int64.ofInt 536870912).toInt = 536870912 := lit (by omega) (by omega)

/-- A reply with a field outside its range is never packed. It takes the full-width message instead. -/
theorem pack_append_none_iff (src dst term idx round : Int64) (ok : Bool) :
    packAppend src dst term ok idx round = none <-> (replyFits src dst term idx round -> False) := by
  simp only [packAppend, AlienNative.acr_raft_wire_pack_append, replyFits, aFx61Ge, aFx61Lt, l0, p1024, p39, p29,
    Bool.and_eq_true, decide_eq_true_eq]
  split
  next h => exact Iff.intro (fun g => by cases g) (fun g => absurd (by omega) g)
  next h => exact Iff.intro (fun _ g => h (by omega)) (fun _ => rfl)

/-- Every packed reply decodes to exactly the fields that were sent. A stale term, another follower's id, or
    a refused append can therefore not be read back as something else. -/
theorem pack_append_roundtrip (src dst term idx round : Int64) (ok : Bool) (w : Int64) (v : Int64)
    (h : packAppend src dst term ok idx round = some (w, v)) :
    (AlienNative.acr_raft_wire_packed_from w).toInt = src.toInt /\
    (AlienNative.acr_raft_wire_packed_to w).toInt = dst.toInt /\
    (AlienNative.acr_raft_wire_packed_term w).toInt = term.toInt /\
    AlienNative.acr_raft_wire_packed_ok w = ok /\
    (AlienNative.acr_raft_wire_packed_match v).toInt = idx.toInt /\
    (AlienNative.acr_raft_wire_packed_round v).toInt = round.toInt := by
  simp only [packAppend, AlienNative.acr_raft_wire_pack_append, aFx61Ge, aFx61Lt, l0, p1024, p39, p29,
    Bool.and_eq_true, decide_eq_true_eq] at h
  split at h
  case isFalse => cases h
  case isTrue g =>
    have hv := congrArg Prod.snd (Option.some.inj h)
    have hw := congrArg Prod.fst (Option.some.inj h)
    simp only at hv hw
    have e2 := word2 idx round (by omega) (by omega) (by omega) (by omega)
    rw [hv] at e2
    have hb : 0 <= (Int64.ofInt (if ok = true then (1 : Int) else 0)).toInt /\
        (Int64.ofInt (if ok = true then (1 : Int) else 0)).toInt < 2 /\
        ((Int64.ofInt (if ok = true then (1 : Int) else 0)).toInt = 1 <-> ok = true) := by
      cases ok <;> simp [l0, l1]
    generalize Int64.ofInt (if ok = true then (1 : Int) else 0) = b at hw hb
    have s1 := shl_ src 1 2 1 rfl rfl (by omega) (by omega) (by omega) (by omega)
    have s2 := or_ (aFx61ShlLit src 1) b 2 src.toInt 1 rfl (by omega) s1 (by omega) (by omega) (by omega)
    have s3 := word3 term dst (aFx61Or (aFx61ShlLit src 1) b) 21 11 2097152 2048 21 11 rfl rfl rfl rfl (by omega)
      (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    rw [hw, s2, s1] at s3
    simp only [AlienNative.acr_raft_wire_packed_from, AlienNative.acr_raft_wire_packed_to,
      AlienNative.acr_raft_wire_packed_term, AlienNative.acr_raft_wire_packed_ok,
      AlienNative.acr_raft_wire_packed_match, AlienNative.acr_raft_wire_packed_round]
    have r1 := shr_ w 1 2 1 rfl rfl (by omega) (by omega) (by omega)
    have r2 := shr_ w 11 2048 11 rfl rfl (by omega) (by omega) (by omega)
    have r3 := shr_ w 21 2097152 21 rfl rfl (by omega) (by omega) (by omega)
    have r4 := shr_ v 29 536870912 29 rfl rfl (by omega) (by omega) (by omega)
    refine And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ ?_))))
    case refine_1 => rw [mask_ _ 1023 1024 10 rfl (by omega) (by omega) (by omega) (by omega), r1]; omega
    case refine_2 => rw [mask_ _ 1023 1024 10 rfl (by omega) (by omega) (by omega) (by omega), r2]; omega
    case refine_3 => rw [r3]; omega
    case refine_4 =>
      have m := mask_ w 1 2 1 rfl (by omega) (by omega) (by omega) (by omega)
      rw [Bool.eq_iff_iff, <- hb.2.2]
      simp only [aFx61Eq, l1, decide_eq_true_eq, m]
      omega
    case refine_5 => rw [r4]; omega
    case refine_6 => rw [mask_ v 536870911 536870912 29 rfl (by omega) (by omega) (by omega) (by omega)]; omega

/-- The inclusive ranges of the fields that a packed single-entry append shares between all its receivers. -/
def putFits (src term prev pterm lc round : Int64) : Prop :=
  (0 <= src.toInt /\ src.toInt < 1024) /\ (0 <= term.toInt /\ term.toInt < 549755813888) /\
  (0 <= prev.toInt /\ prev.toInt < 536870912) /\ (0 <= round.toInt /\ round.toInt < 536870912) /\
  (0 <= lc.toInt /\ lc.toInt < 536870912) /\ (0 <= pterm.toInt /\ pterm.toInt < 536870912)

/-- The leader packs a single-entry append only when every shared field is in range. -/
theorem put_ok_iff (src term prev pterm lc round : Int64) :
    putOkP src term prev pterm lc round = true <-> putFits src term prev pterm lc round := by
  simp only [putOkP, AlienNative.acr_raft_wire_pack_put_base_ok_p, putFits, aFx61Ge, aFx61Lt, l0, p1024, p39, p29,
    Bool.and_eq_true, decide_eq_true_eq]
  omega

private theorem lneg : (Int64.ofInt (-1)).toInt = -1 := alien_i64_ofInt_toInt (by omega) (by omega)

/-- The word for one receiver, as a sum of its three fields. -/
private theorem put_word (src term dst : Int64) (h1 : 0 <= src.toInt /\ src.toInt < 1024)
    (h2 : 0 <= term.toInt /\ term.toInt < 549755813888) (h3 : 0 <= dst.toInt /\ dst.toInt < 1024) :
    (putTo (putA src term) dst).toInt = term.toInt * 1048576 + dst.toInt * 1024 + src.toInt := by
  have t := shl_ term 20 1048576 20 rfl rfl (by omega) (by omega) (by omega) (by omega)
  have d := shl_ dst 10 1024 10 rfl rfl (by omega) (by omega) (by omega) (by omega)
  have a := or_ (aFx61ShlLit term 20) src 1048576 term.toInt 20 rfl (by omega) t (by omega) (by omega) (by omega)
  have w := word3 term dst src 20 10 1048576 1024 20 10 rfl rfl rfl rfl (by omega) (by omega) (by omega)
    (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  have m : (aFx61Or (aFx61ShlLit dst 10) src).toInt = (aFx61ShlLit dst 10).toInt + src.toInt :=
    or_ _ src 1024 dst.toInt 10 rfl (by omega) d (by omega) (by omega) (by omega)
  rw [<- w]
  have g : aFx61Ge (aFx61Or (aFx61ShlLit term 20) src) (Int64.ofInt 0) = true := by
    simp only [aFx61Ge, l0, decide_eq_true_eq]; omega
  have g1 : aFx61Ge dst (Int64.ofInt 0) = true := by simp only [aFx61Ge, l0, decide_eq_true_eq]; omega
  have g2 : aFx61Lt dst (Int64.ofInt 1024) = true := by simp only [aFx61Lt, p1024, decide_eq_true_eq]; omega
  simp only [putTo, putA, AlienNative.acr_raft_wire_pack_put_to, AlienNative.acr_raft_wire_pack_put_a, g, g1, g2,
    Bool.and_self, reduceIte, Int64.ofInt_toInt]
  have n1 : (aFx61Or (aFx61ShlLit term 20) src).toInt.toNat =
      (aFx61ShlLit term 20).toInt.toNat ||| src.toInt.toNat := or_nat _ _ (by omega) (by omega) (by omega) (by omega)
  have n2 : (aFx61Or (aFx61ShlLit dst 10) src).toInt.toNat =
      (aFx61ShlLit dst 10).toInt.toNat ||| src.toInt.toNat := or_nat _ _ (by omega) (by omega) (by omega) (by omega)
  have n3 := or_nat (aFx61Or (aFx61ShlLit term 20) src) (aFx61ShlLit dst 10) (by omega) (by omega) (by omega) (by omega)
  have n4 := or_nat (aFx61ShlLit term 20) (aFx61Or (aFx61ShlLit dst 10) src) (by omega) (by omega) (by omega) (by omega)
  have q : (aFx61Or (aFx61Or (aFx61ShlLit term 20) src) (aFx61ShlLit dst 10)).toInt.toNat =
      (aFx61Or (aFx61ShlLit term 20) (aFx61Or (aFx61ShlLit dst 10) src)).toInt.toNat := by
    rw [n3, n4, n1, n2, Nat.or_assoc, Nat.or_comm src.toInt.toNat]
  have p3 := or_nonneg (aFx61Or (aFx61ShlLit term 20) src) (aFx61ShlLit dst 10) (by omega) (by omega)
    (by omega) (by omega)
  have p4 := or_nonneg (aFx61ShlLit term 20) (aFx61Or (aFx61ShlLit dst 10) src) (by omega) (by omega)
    (by omega) (by omega)
  rw [<- Int.toNat_of_nonneg p3, <- Int.toNat_of_nonneg p4, q]

/-- When the shared fields fit, a receiver gets a packed append exactly when its id fits in ten bits. The word is
    otherwise -1, and the leader sends the full-width message instead. -/
theorem put_to_fits_iff (src term prev pterm lc round dst : Int64)
    (h : putOkP src term prev pterm lc round = true) :
    (0 <= (putTo (putA src term) dst).toInt <-> 0 <= dst.toInt /\ dst.toInt < 1024) := by
  have g := (put_ok_iff src term prev pterm lc round).1 h
  unfold putFits at g
  constructor
  next =>
    intro k
    simp only [putTo, AlienNative.acr_raft_wire_pack_put_to] at k
    split at k
    next c => simp only [aFx61Ge, aFx61Lt, l0, p1024, Bool.and_eq_true, decide_eq_true_eq] at c; omega
    next => rw [lneg] at k; omega
  next => intro k; rw [put_word src term dst g.1 g.2.1 k]; omega

/-- The base -1, which the leader uses when a shared field does not fit, gives every receiver the word -1. -/
theorem put_to_refused (dst : Int64) : (putTo (Int64.ofInt (-1)) dst).toInt = -1 := by
  have c : aFx61Ge (Int64.ofInt (-1)) (Int64.ofInt 0) = false := by decide
  simp only [putTo, AlienNative.acr_raft_wire_pack_put_to, c, Bool.false_and, Bool.false_eq_true, reduceIte]
  exact lneg

/-- The three words of a packed single-entry append decode to the leader's id, the receiver, the term, the previous
    index and term, the commit index and the round. -/
theorem put_append_roundtrip (src dst term prev pterm lc round : Int64)
    (h : putOkP src term prev pterm lc round = true) (hd : 0 <= (putTo (putA src term) dst).toInt) :
    (AlienNative.acr_raft_wire_fpa_from (putTo (putA src term) dst)).toInt = src.toInt /\
    (AlienNative.acr_raft_wire_fpa_to (putTo (putA src term) dst)).toInt = dst.toInt /\
    (AlienNative.acr_raft_wire_fpa_term (putTo (putA src term) dst)).toInt = term.toInt /\
    (AlienNative.acr_raft_wire_fpa_prev (putB prev round)).toInt = prev.toInt /\
    (AlienNative.acr_raft_wire_fpa_round (putB prev round)).toInt = round.toInt /\
    (AlienNative.acr_raft_wire_fpa_commit (putC lc pterm)).toInt = lc.toInt /\
    (AlienNative.acr_raft_wire_fpa_prev_term (putC lc pterm)).toInt = pterm.toInt := by
  have k := (put_to_fits_iff src term prev pterm lc round dst h).1 hd
  have g := (put_ok_iff src term prev pterm lc round).1 h
  unfold putFits at g
  have ea := put_word src term dst g.1 g.2.1 k
  have eb : (putB prev round).toInt = prev.toInt * 536870912 + round.toInt := by
    simp only [putB, AlienNative.acr_raft_wire_pack_put_b]
    rw [word2 prev round (by omega) (by omega) (by omega) (by omega)]
  have ec : (putC lc pterm).toInt = lc.toInt * 536870912 + pterm.toInt := by
    simp only [putC, AlienNative.acr_raft_wire_pack_put_c]
    rw [word2 lc pterm (by omega) (by omega) (by omega) (by omega)]
  generalize putTo (putA src term) dst = a at *
  generalize putB prev round = b at *
  generalize putC lc pterm = c at *
  simp only [AlienNative.acr_raft_wire_fpa_from, AlienNative.acr_raft_wire_fpa_to,
    AlienNative.acr_raft_wire_fpa_term, AlienNative.acr_raft_wire_fpa_prev, AlienNative.acr_raft_wire_fpa_round,
    AlienNative.acr_raft_wire_fpa_commit, AlienNative.acr_raft_wire_fpa_prev_term]
  have r1 := shr_ a 10 1024 10 rfl rfl (by omega) (by omega) (by omega)
  have r2 := shr_ a 20 1048576 20 rfl rfl (by omega) (by omega) (by omega)
  have r3 := shr_ b 29 536870912 29 rfl rfl (by omega) (by omega) (by omega)
  have r4 := shr_ c 29 536870912 29 rfl rfl (by omega) (by omega) (by omega)
  refine And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ ?_)))))
  case refine_1 => rw [mask_ a 1023 1024 10 rfl (by omega) (by omega) (by omega) (by omega)]; omega
  case refine_2 => rw [mask_ _ 1023 1024 10 rfl (by omega) (by omega) (by omega) (by omega), r1]; omega
  case refine_3 => rw [r2]; omega
  case refine_4 => rw [r3]; omega
  case refine_5 => rw [mask_ b 536870911 536870912 29 rfl (by omega) (by omega) (by omega) (by omega)]; omega
  case refine_6 => rw [r4]; omega
  case refine_7 => rw [mask_ c 536870911 536870912 29 rfl (by omega) (by omega) (by omega) (by omega)]; omega

/-! ## Quorums -/

/-- `majority-p` is a strict majority: more than half of a non-empty set. -/
theorem majority_iff (votes total : Int64) (ht : Fix total) :
    majorityP votes total = true <-> 0 < total.toInt /\ total.toInt < 2 * votes.toInt := by
  have hf := (fix_iff total).1 ht
  simp only [majorityP, AlienNative.acr_raft_wire_majority_p, aFx61Gt, aFx61Div, aFx61OfInt_toInt, l0, l2,
    Bool.and_eq_true, decide_eq_true_eq]
  have hd : Int.fdiv total.toInt 2 = total.toInt / 2 := by rw [Int.fdiv_eq_ediv]; simp
  rw [hd, alien_fxWrap_of_bounds (by unfold alienInFix61 aFxHalf; omega)]
  omega

/-- The verdict of `majority-p` on the number of voters in `vs` that satisfy `p`. The count is a
    specification of the tally loops, see the header. -/
def quorum (vs : List Int64) (p : Int64 -> Bool) : Prop :=
  majorityP (Int64.ofInt (vs.countP p)) (Int64.ofInt vs.length) = true

private theorem quorum_iff (vs : List Int64) (p : Int64 -> Bool) (hn : vs.length < 1152921504606846976) :
    quorum vs p <-> 0 < vs.length /\ vs.length < 2 * vs.countP p := by
  have hc : vs.countP p <= vs.length := List.countP_le_length
  have e1 : (Int64.ofInt (vs.length : Int)).toInt = vs.length := lit (by omega) (by omega)
  have e2 : (Int64.ofInt (vs.countP p : Int)).toInt = vs.countP p := lit (by omega) (by omega)
  unfold quorum
  rw [majority_iff _ _ ((fix_iff _).2 (by rw [e1]; omega)), e1, e2]
  omega

private theorem overlap (vs : List Int64) (p q : Int64 -> Bool)
    (h : vs.length < vs.countP p + vs.countP q) : Exists fun v => List.Mem v vs /\ p v = true /\ q v = true := by
  induction vs with
  | nil => simp at h
  | cons x xs ih =>
    by_cases hx : p x = true /\ q x = true
    case pos => exact Exists.intro x (And.intro (List.Mem.head _) hx)
    case neg =>
      have : xs.length < xs.countP p + xs.countP q := by
        simp only [List.countP_cons, List.length_cons] at h
        cases hp : p x <;> cases hq : q x <;> simp [hp, hq] at h hx <;> omega
      exact (ih this).elim fun v hv => Exists.intro v (And.intro (List.Mem.tail _ hv.1) hv.2)

/-- Two quorums over the same voters share a voter. This is what makes a second leader in one term, or a
    second value at one committed index, need a voter that contradicts itself. -/
theorem quorums_intersect (vs : List Int64) (p q : Int64 -> Bool) (hn : vs.length < 1152921504606846976)
    (hp : quorum vs p) (hq : quorum vs q) : Exists fun v => List.Mem v vs /\ p v = true /\ q v = true := by
  rw [quorum_iff vs _ hn] at hp hq
  exact overlap vs p q (by omega)

/-! ## The voter list -/

/-- A voter list as the runtime value the extracted functions take. -/
abbrev voterVal (vs : List Int64) : AVal := aOfList aOfI64 vs

/-- Every id in the list is a fixnum. -/
def allFix (vs : List Int64) : Prop := forall v, List.Mem v vs -> Fix v

/-- Specification of insertion into an ascending list without duplicates. -/
def insertId (id : Int64) : List Int64 -> List Int64
  | [] => [id]
  | v :: r => if v.toInt = id.toInt then v :: r else if id.toInt < v.toInt then id :: v :: r else v :: insertId id r

/-- Specification of removal of the first occurrence. -/
def removeId (id : Int64) : List Int64 -> List Int64
  | [] => []
  | v :: r => if v.toInt = id.toInt then r else v :: removeId id r

variable [AValModel]

private theorem isList (vs : List Int64) : aIsList (voterVal vs) = true := by cases vs <;> rfl

private theorem truth_eq {a b : Int64} (ha : Fix a) (hb : Fix b) :
    aTruth (aFxEq (aOfI64 a) (aOfI64 b)) = decide (a.toInt = b.toInt) := by
  rw [aFxEq_aOfI64 a b ha hb, aTruth_aOfBool]; rfl

private theorem truth_lt {a b : Int64} (ha : Fix a) (hb : Fix b) :
    aTruth (aFxLt (aOfI64 a) (aOfI64 b)) = decide (a.toInt < b.toInt) := by
  rw [aFxLt_aOfI64 a b ha hb, aTruth_aOfBool]; rfl

private theorem rev_onto (pre tail : List Int64) (fuel : Nat) (h : pre.length < fuel) :
    acr_raft_store_rev_i64_onto fuel (voterVal pre) (voterVal tail) = voterVal (pre.reverse ++ tail) := by
  induction pre generalizing tail fuel with
  | nil =>
    cases fuel with
    | zero => simp at h
    | succ f =>
      simp only [acr_raft_store_rev_i64_onto, isList, aGuardTy, aNull_aOfList_nil, aTruth_aOfBool, reduceIte,
        List.reverse_nil, List.nil_append]
  | cons x xs ih =>
    cases fuel with
    | zero => simp at h
    | succ f =>
      have e : aCons (aOfI64 x) (voterVal tail) = voterVal (x :: tail) := rfl
      simp only [acr_raft_store_rev_i64_onto, isList, aGuardTy, aNull_aOfList_cons, aTruth_aOfBool, reduceIte,
        Bool.false_eq_true, aCar_aOfList_cons, aCdr_aOfList_cons, e]
      rw [ih (x :: tail) f (by simp at h; omega)]
      simp only [isList, reduceIte, List.reverse_cons, List.append_assoc, List.singleton_append]

private theorem add_go (vs pre : List Int64) (id : Int64) (fuel : Nat) (hv : allFix vs) (hi : Fix id)
    (h : 2 * vs.length + pre.length + 1 < fuel) :
    acr_raft_store_voters_add_go fuel (voterVal vs) (aOfI64 id) (voterVal pre) =
      voterVal (pre.reverse ++ insertId id vs) := by
  induction vs generalizing pre fuel with
  | nil =>
    cases fuel with
    | zero => simp at h
    | succ f =>
      have e : aList [aOfI64 id] = voterVal [id] := rfl
      simp only [acr_raft_store_voters_add_go, isList, aGuardTy, aGuard, aIn61_aOfI64 hi, aNull_aOfList_nil,
        aTruth_aOfBool, reduceIte, e, insertId]
      rw [rev_onto _ _ _ (by simp at h; omega)]
      simp only [isList, reduceIte]
  | cons x xs ih =>
    cases fuel with
    | zero => simp at h
    | succ f =>
      have hx : Fix x := hv x (List.Mem.head _)
      have e1 : aCons (aOfI64 id) (voterVal (x :: xs)) = voterVal (id :: x :: xs) := rfl
      have e2 : aCons (aOfI64 x) (voterVal pre) = voterVal (x :: pre) := rfl
      simp only [List.length_cons] at h
      simp only [acr_raft_store_voters_add_go, isList, aGuardTy, aGuard, aIn61_aOfI64 hi, aNull_aOfList_cons,
        aTruth_aOfBool, reduceIte, Bool.false_eq_true, aCar_aOfList_cons, aCdr_aOfList_cons, truth_eq hx hi,
        truth_lt hi hx, decide_eq_true_eq, e1, e2, insertId]
      rw [rev_onto pre (x :: xs) f (by omega), rev_onto pre (id :: x :: xs) f (by omega),
        ih (x :: pre) f (fun v m => hv v (List.Mem.tail _ m)) (by simp only [List.length_cons]; omega)]
      split
      next => simp only [isList, reduceIte]
      next =>
        split
        next => simp only [isList, reduceIte]
        next => simp only [isList, reduceIte, List.reverse_cons, List.append_assoc, List.singleton_append]

private theorem rev_acc (pre tail : List Int64) :
    aRevAcc (voterVal pre) (voterVal tail) = voterVal (pre.reverse ++ tail) := by
  induction pre generalizing tail with
  | nil => rfl
  | cons x xs ih =>
    have e : aRevAcc (voterVal (x :: xs)) (voterVal tail) = aRevAcc (voterVal xs) (voterVal (x :: tail)) := rfl
    rw [e, ih]; simp only [List.reverse_cons, List.append_assoc, List.singleton_append]

private theorem rem_go (vs pre : List Int64) (id : Int64) (fuel : Nat) (hv : allFix vs) (hi : Fix id)
    (h : 2 * vs.length + pre.length + 1 < fuel) :
    acr_raft_store_voters_rem_go fuel (voterVal vs) (aOfI64 id) (voterVal pre) =
      voterVal (pre.reverse ++ removeId id vs) := by
  induction vs generalizing pre fuel with
  | nil =>
    cases fuel with
    | zero => simp at h
    | succ f =>
      have e : aReverse (voterVal pre) = voterVal (pre.reverse ++ []) := rev_acc pre []
      simp only [acr_raft_store_voters_rem_go, isList, aGuardTy, aGuard, aIn61_aOfI64 hi, aNull_aOfList_nil,
        aTruth_aOfBool, reduceIte, e, removeId]
  | cons x xs ih =>
    cases fuel with
    | zero => simp at h
    | succ f =>
      have hx : Fix x := hv x (List.Mem.head _)
      have e2 : aCons (aOfI64 x) (voterVal pre) = voterVal (x :: pre) := rfl
      simp only [List.length_cons] at h
      simp only [acr_raft_store_voters_rem_go, isList, aGuardTy, aGuard, aIn61_aOfI64 hi, aNull_aOfList_cons,
        aTruth_aOfBool, reduceIte, Bool.false_eq_true, aCar_aOfList_cons, aCdr_aOfList_cons, truth_eq hx hi,
        decide_eq_true_eq, e2, removeId]
      rw [rev_onto pre xs f (by omega),
        ih (x :: pre) f (fun v m => hv v (List.Mem.tail _ m)) (by simp only [List.length_cons]; omega)]
      split
      next => simp only [isList, reduceIte]
      next => simp only [isList, reduceIte, List.reverse_cons, List.append_assoc, List.singleton_append]

/-- `voters-has` is true exactly for a member of the list. -/
theorem voters_has_iff (vs : List Int64) (id : Int64) (fuel : Nat) (hv : allFix vs) (hi : Fix id)
    (h : vs.length < fuel) :
    aTruth (acr_raft_store_voters_has fuel (voterVal vs) (aOfI64 id)) = true <-> List.Mem id vs := by
  induction vs generalizing fuel with
  | nil =>
    cases fuel with
    | zero => simp at h
    | succ f =>
      simp only [acr_raft_store_voters_has, isList, aGuardTy, aGuard, aIn61_aOfI64 hi, aNull_aOfList_nil,
        aTruth_aOfBool, reduceIte]
      exact Iff.intro (fun k => by cases k) (fun k => by cases k)
  | cons x xs ih =>
    cases fuel with
    | zero => simp at h
    | succ f =>
      have hx : Fix x := hv x (List.Mem.head _)
      simp only [acr_raft_store_voters_has, isList, aGuardTy, aGuard, aIn61_aOfI64 hi, aNull_aOfList_cons,
        aTruth_aOfBool, reduceIte, Bool.false_eq_true, aCar_aOfList_cons, aCdr_aOfList_cons, truth_eq hx hi,
        decide_eq_true_eq]
      have ih2 := ih f (fun v m => hv v (List.Mem.tail _ m)) (by simp only [List.length_cons] at h; omega)
      split
      next e =>
        have e2 : x = id := Int64.toInt_inj.mp e
        subst e2
        exact Iff.intro (fun _ => List.Mem.head _) (fun _ => rfl)
      next e =>
        refine Iff.trans ih2 (Iff.intro (fun m => List.Mem.tail _ m) (fun m => ?_))
        cases m with
        | head => exact absurd rfl e
        | tail _ m => exact m

/-- `voters-add` returns the list with `id` inserted, for every list of fixnum ids and enough fuel. -/
theorem voters_add_exact (vs : List Int64) (id : Int64) (fuel : Nat) (hv : allFix vs) (hi : Fix id)
    (h : 2 * vs.length + 1 < fuel) :
    acr_raft_store_voters_add fuel (voterVal vs) (aOfI64 id) = voterVal (insertId id vs) := by
  have e : AVal.nil = voterVal [] := rfl
  simp only [acr_raft_store_voters_add, isList, aGuardTy, aGuard, aIn61_aOfI64 hi, reduceIte, e]
  rw [add_go vs [] id fuel hv hi (by simpa using h)]
  simp only [isList, reduceIte, List.reverse_nil, List.nil_append]

/-- `voters-rem` returns the list with the first `id` removed. -/
theorem voters_rem_exact (vs : List Int64) (id : Int64) (fuel : Nat) (hv : allFix vs) (hi : Fix id)
    (h : 2 * vs.length + 1 < fuel) :
    acr_raft_store_voters_rem fuel (voterVal vs) (aOfI64 id) = voterVal (removeId id vs) := by
  have e : AVal.nil = voterVal [] := rfl
  simp only [acr_raft_store_voters_rem, isList, aGuardTy, aGuard, aIn61_aOfI64 hi, reduceIte, e]
  rw [rem_go vs [] id fuel hv hi (by simpa using h)]
  simp only [isList, reduceIte, List.reverse_nil, List.nil_append]

/-- Strictly ascending ids, which is also the absence of duplicates. -/
abbrev Ascending (vs : List Int64) : Prop := vs.Pairwise fun a b => a.toInt < b.toInt

private theorem voter_inj {a b : List Int64} (h : voterVal a = voterVal b) : a = b :=
  aOfList_injective aOfI64_injective h

private theorem insert_mem (id v : Int64) (vs : List Int64) :
    List.Mem v (insertId id vs) <-> v = id \/ List.Mem v vs := by
  show Membership.mem (insertId id vs) v <-> v = id \/ Membership.mem vs v
  induction vs with
  | nil => simp [insertId]
  | cons x xs ih =>
    unfold insertId
    split
    next h =>
      have : x = id := Int64.toInt_inj.mp h
      subst this; simp
    next =>
      split
      next => simp
      next => simp only [List.mem_cons, ih]; exact or_left_comm

private theorem insert_asc (id : Int64) (vs : List Int64) (h : Ascending vs) : Ascending (insertId id vs) := by
  induction vs with
  | nil => simp [insertId, Ascending]
  | cons x xs ih =>
    have h2 := List.pairwise_cons.mp h
    unfold insertId
    split
    next => exact h
    next =>
      split
      next g =>
        refine List.pairwise_cons.mpr (And.intro (fun v m => ?_) h)
        cases List.mem_cons.mp m with
        | inl e => rw [e]; exact g
        | inr m => have := h2.1 v m; omega
      next g1 g2 =>
        refine List.pairwise_cons.mpr (And.intro (fun v m => ?_) (ih h2.2))
        cases (insert_mem id v xs).mp m with
        | inl e => rw [e]; omega
        | inr m => exact h2.1 v m

/-- Adding a voter yields an ascending list without duplicates whose members are exactly the old voters and
    the new one. Without duplicates, a count over the list is a count of distinct voters. -/
theorem voters_add_members (vs ws : List Int64) (id : Int64) (fuel : Nat) (hv : allFix vs) (hi : Fix id)
    (h : 2 * vs.length + 1 < fuel) (ha : Ascending vs)
    (hw : acr_raft_store_voters_add fuel (voterVal vs) (aOfI64 id) = voterVal ws) :
    Ascending ws /\ forall v, List.Mem v ws <-> v = id \/ List.Mem v vs := by
  rw [voters_add_exact vs id fuel hv hi h] at hw
  have e := voter_inj hw
  subst e
  exact And.intro (insert_asc id vs ha) (fun v => insert_mem id v vs)

private theorem remove_mem (id v : Int64) (vs : List Int64) (ha : Ascending vs) :
    List.Mem v (removeId id vs) <-> (v = id -> False) /\ List.Mem v vs := by
  show Membership.mem (removeId id vs) v <-> (v = id -> False) /\ Membership.mem vs v
  induction vs with
  | nil => simp [removeId]
  | cons x xs ih =>
    have h2 := List.pairwise_cons.mp ha
    unfold removeId
    split
    next h =>
      have e : x = id := Int64.toInt_inj.mp h
      subst e
      constructor
      case mp =>
        intro m
        exact And.intro (fun e => by have := h2.1 v m; rw [e] at this; omega) (List.mem_cons_of_mem _ m)
      case mpr =>
        intro m
        cases List.mem_cons.mp m.2 with
        | inl e => exact absurd e m.1
        | inr m => exact m
    next h =>
      simp only [List.mem_cons, ih h2.2]
      constructor
      case mp =>
        intro m
        cases m with
        | inl e => exact And.intro (fun g => h (by rw [<- g, e])) (Or.inl e)
        | inr m => exact And.intro m.1 (Or.inr m.2)
      case mpr =>
        intro m
        cases m.2 with
        | inl e => exact Or.inl e
        | inr k => exact Or.inr (And.intro m.1 k)

private theorem remove_asc (id : Int64) (vs : List Int64) (h : Ascending vs) : Ascending (removeId id vs) := by
  induction vs with
  | nil => exact h
  | cons x xs ih =>
    have h2 := List.pairwise_cons.mp h
    unfold removeId
    split
    next => exact h2.2
    next =>
      refine List.pairwise_cons.mpr (And.intro (fun v m => ?_) (ih h2.2))
      exact h2.1 v ((remove_mem id v xs h2.2).mp m).2

/-- Removing a voter from an ascending list removes exactly that voter and keeps the order. -/
theorem voters_rem_members (vs ws : List Int64) (id : Int64) (fuel : Nat) (hv : allFix vs) (hi : Fix id)
    (h : 2 * vs.length + 1 < fuel) (ha : Ascending vs)
    (hw : acr_raft_store_voters_rem fuel (voterVal vs) (aOfI64 id) = voterVal ws) :
    Ascending ws /\ forall v, List.Mem v ws <-> (v = id -> False) /\ List.Mem v vs := by
  rw [voters_rem_exact vs id fuel hv hi h] at hw
  have e := voter_inj hw
  subst e
  exact And.intro (remove_asc id vs ha) (fun v => remove_mem id v vs ha)

private theorem insert_count (id : Int64) (vs : List Int64) (q : Int64 -> Bool) :
    (insertId id vs).length <= vs.length + 1 /\ vs.length <= (insertId id vs).length /\
    (insertId id vs).countP q + vs.length <= vs.countP q + (insertId id vs).length := by
  induction vs with
  | nil => simp only [insertId, List.countP_cons, List.countP_nil, List.length_cons, List.length_nil]; split <;> omega
  | cons x xs ih =>
    unfold insertId
    split
    next => omega
    next =>
      split <;> simp only [List.countP_cons, List.length_cons] <;> split <;> (try split) <;> omega

private theorem remove_count (id : Int64) (vs : List Int64) (q : Int64 -> Bool) :
    vs.length <= (removeId id vs).length + 1 /\ (removeId id vs).length <= vs.length /\
    (removeId id vs).countP q <= vs.countP q := by
  induction vs with
  | nil => simp [removeId]
  | cons x xs ih =>
    unfold removeId
    split <;> simp only [List.countP_cons, List.length_cons] <;> split <;> omega

/-- Single-server change, add: a quorum of the old voters and a quorum of the voters after `voters-add`
    share an old voter. Two leaders elected under the two configurations therefore need a common voter. -/
theorem add_voter_quorums_intersect (vs ws : List Int64) (id : Int64) (fuel : Nat) (p q : Int64 -> Bool)
    (hv : allFix vs) (hi : Fix id) (h : 2 * vs.length + 1 < fuel) (hn : vs.length < 1152921504606846975)
    (hw : acr_raft_store_voters_add fuel (voterVal vs) (aOfI64 id) = voterVal ws)
    (hp : quorum vs p) (hq : quorum ws q) : Exists fun v => List.Mem v vs /\ p v = true /\ q v = true := by
  rw [voters_add_exact vs id fuel hv hi h] at hw
  have e := voter_inj hw
  subst e
  have hc := insert_count id vs q
  rw [quorum_iff vs _ (by omega)] at hp
  rw [quorum_iff _ _ (by omega)] at hq
  exact overlap vs p q (by omega)

/-- Single-server change, remove: a quorum of the old voters and a quorum of the voters after `voters-rem`
    share an old voter. -/
theorem remove_voter_quorums_intersect (vs ws : List Int64) (id : Int64) (fuel : Nat) (p q : Int64 -> Bool)
    (hv : allFix vs) (hi : Fix id) (h : 2 * vs.length + 1 < fuel) (hn : vs.length < 1152921504606846975)
    (hw : acr_raft_store_voters_rem fuel (voterVal vs) (aOfI64 id) = voterVal ws)
    (hp : quorum vs p) (hq : quorum ws q) : Exists fun v => List.Mem v vs /\ p v = true /\ q v = true := by
  rw [voters_rem_exact vs id fuel hv hi h] at hw
  have e := voter_inj hw
  subst e
  have hc := remove_count id vs q
  rw [quorum_iff vs _ (by omega)] at hp
  rw [quorum_iff _ _ (by omega)] at hq
  exact overlap vs p q (by omega)

/-! ## Representation bridges

The extractor emits a bridge from the runtime value model to the native definition for the simple functions.
These are the four it leaves open. They hold for whatever the source says, so no production fault can break
them. They are private and are not counted as claims. -/

private theorem litv (n : Int) (h1 : -1152921504606846976 <= n) (h2 : n < 1152921504606846976) :
    AVal.int n = aOfI64 (Int64.ofInt n) := by
  rw [aOfI64, alien_i64_ofInt_toInt (by omega) (by omega)]

private theorem litf (n : Int) (h1 : -1152921504606846976 <= n) (h2 : n < 1152921504606846976) :
    alienInFix61I64 (Int64.ofInt n) := alien_inFix61I64_ofInt n (by unfold aFxHalf; omega) (by unfold aFxHalf; omega)

private theorem ite_and (a b : Bool) : (if a = true then aOfBool b else AVal.nil) = aOfBool (a && b) := by
  cases a <;> rfl

private theorem ite_or (a b : Bool) : (if a = true then aTrue else aOfBool b) = aOfBool (a || b) := by
  cases a <;> rfl

private theorem majority_bridge (v t : Int64) (hv : alienInFix61I64 v) (ht : alienInFix61I64 t) :
    acr_raft_wire_majority_p (aOfI64 v) (aOfI64 t) = aOfBool (AlienNative.acr_raft_wire_majority_p v t) := by
  have f0 := litf 0 (by omega) (by omega)
  have f2 := litf 2 (by omega) (by omega)
  have nz : (Int64.ofInt 2).toInt = 2 := alien_i64_ofInt_toInt (by omega) (by omega)
  simp only [acr_raft_wire_majority_p, AlienNative.acr_raft_wire_majority_p, litv 0 (by omega) (by omega),
    litv 2 (by omega) (by omega), aIn61_aOfI64 hv, aIn61_aOfI64 ht, aGuard, reduceIte, aFxGt_aOfI64 _ _ ht f0,
    aFxDiv_aOfI64 _ _ ht f2 (by rw [nz]; omega), aFxGt_aOfI64 _ _ hv (aFx61Div_inFix61 _ _), aTruth_aOfBool, ite_and]

private theorem config_bridge (c m l n nv : Int64) (a b : Bool) (h1 : alienInFix61I64 c) (h2 : alienInFix61I64 m)
    (h3 : alienInFix61I64 l) (h4 : alienInFix61I64 n) (h5 : alienInFix61I64 nv) :
    acr_raft_wire_config_ok_p (aOfI64 c) (aOfI64 m) (aOfI64 l) (aOfI64 n) (aOfBool a) (aOfBool b) (aOfI64 nv) =
      aOfBool (AlienNative.acr_raft_wire_config_ok_p c m l n a b nv) := by
  have f0 := litf 0 (by omega) (by omega)
  have f1 := litf 1 (by omega) (by omega)
  have fc := litf 1152921504606846973 (by omega) (by omega)
  simp only [acr_raft_wire_config_ok_p, AlienNative.acr_raft_wire_config_ok_p, litv 0 (by omega) (by omega),
    litv 1 (by omega) (by omega), litv 1152921504606846973 (by omega) (by omega), aIn61_aOfI64 h1, aIn61_aOfI64 h2,
    aIn61_aOfI64 h3, aIn61_aOfI64 h4, aIn61_aOfI64 h5, aGuard, reduceIte, aFxLe_aOfI64 _ _ h1 h2,
    aFxLt_aOfI64 _ _ h3 fc, aFxGe_aOfI64 _ _ h4 f0, aFxGt_aOfI64 _ _ h5 f1, aTruth_aOfBool, aNot_aOfBool, ite_and]
  cases a <;> simp only [reduceIte, Bool.false_eq_true, ite_and]

private theorem vote_bridge (cur vote lt li cand term clt cli : Int64) (hv : Bool) (h1 : alienInFix61I64 cur)
    (h2 : alienInFix61I64 vote) (h3 : alienInFix61I64 lt) (h4 : alienInFix61I64 li) (h5 : alienInFix61I64 cand)
    (h6 : alienInFix61I64 term) (h7 : alienInFix61I64 clt) (h8 : alienInFix61I64 cli) :
    acr_raft_wire_vote_code (aOfI64 cur) (aOfBool hv) (aOfI64 vote) (aOfI64 lt) (aOfI64 li) (aOfI64 cand)
      (aOfI64 term) (aOfI64 clt) (aOfI64 cli) =
      aOfI64 (AlienNative.acr_raft_wire_vote_code cur hv vote lt li cand term clt cli) := by
  have f0 := litf 0 (by omega) (by omega)
  have fm := litf 1152921504606846974 (by omega) (by omega)
  have f1 := litf 1 (by omega) (by omega)
  have f2 := litf 2 (by omega) (by omega)
  simp only [acr_raft_wire_vote_code, AlienNative.acr_raft_wire_vote_code, litv 0 (by omega) (by omega),
    litv 1 (by omega) (by omega), litv 2 (by omega) (by omega),
    litv 1152921504606846974 (by omega) (by omega), aIn61_aOfI64 h1, aIn61_aOfI64 h2, aIn61_aOfI64 h3,
    aIn61_aOfI64 h4, aIn61_aOfI64 h5, aIn61_aOfI64 h6, aIn61_aOfI64 h7, aIn61_aOfI64 h8, aGuard, reduceIte,
    aFxLt_aOfI64 _ _ h6 h1, aFxLt_aOfI64 _ _ h6 f0, aFxGe_aOfI64 _ _ h6 fm, aFxLt_aOfI64 _ _ h5 f0,
    aFxLt_aOfI64 _ _ h7 f0, aFxGt_aOfI64 _ _ h7 h6, aFxLt_aOfI64 _ _ h8 f0, aFxGe_aOfI64 _ _ h8 fm,
    aFxGt_aOfI64 _ _ h6 h1, aFxEq_aOfI64 _ _ h2 h5,
    AlienNative.acr_raft_wire_log_up_to_date_p_aval_bridge _ _ _ _ h7 h8 h3 h4, aTruth_aOfBool, aNot_aOfBool,
    ite_and, aOfBool_or_ite]
  split
  next => exact aRet61_aOfI64 f0
  next => split; exact aRet61_aOfI64 f2; exact aRet61_aOfI64 f1

private theorem shl_lit (x : Int64) (k : Int) (h : alienInFix61I64 x) (h1 : 0 <= k) (h2 : k < 60) :
    aFxShl (aOfI64 x) (AVal.int k) = aOfI64 (aFx61ShlLit x k) := by
  rw [<- aFxShlLit_aOfI64 x k h]
  simp only [aFxShl, aFxShlLit, aOfI64, alien_isFix_of_bounds h,
    alien_isFix_of_bounds (show alienInFix61 k by unfold alienInFix61 aFxHalf; omega), Bool.and_self, reduceIte]

private theorem pack_bridge (a b t i r : Int64) (ok : Bool) (h1 : alienInFix61I64 a)
    (h2 : alienInFix61I64 b) (h3 : alienInFix61I64 t) (h4 : alienInFix61I64 i) (h5 : alienInFix61I64 r) :
    acr_raft_wire_pack_append (aOfI64 a) (aOfI64 b) (aOfI64 t) (aOfBool ok) (aOfI64 i) (aOfI64 r) =
      aOfOpt (aOfPair aOfI64 aOfI64) (AlienNative.acr_raft_wire_pack_append a b t ok i r) := by
  have f0 := litf 0 (by omega) (by omega)
  have f1 := litf 1 (by omega) (by omega)
  have fk := litf 1024 (by omega) (by omega)
  have ft := litf 549755813888 (by omega) (by omega)
  have fi := litf 536870912 (by omega) (by omega)
  have hb : (if ok = true then aOfI64 (Int64.ofInt 1) else aOfI64 (Int64.ofInt 0)) =
      aOfI64 (Int64.ofInt (if ok = true then 1 else 0)) := by cases ok <;> rfl
  have fb : alienInFix61I64 (Int64.ofInt (if ok = true then 1 else 0)) := by cases ok; exact f0; exact f1
  simp only [acr_raft_wire_pack_append, shl_lit t 21 h3 (by omega) (by omega), shl_lit a 1 h1 (by omega) (by omega),
    shl_lit b 11 h2 (by omega) (by omega), shl_lit i 29 h4 (by omega) (by omega)]
  simp only [AlienNative.acr_raft_wire_pack_append, litv 0 (by omega) (by omega), litv 1 (by omega) (by omega),
    litv 1024 (by omega) (by omega), litv 549755813888 (by omega) (by omega), litv 536870912 (by omega) (by omega),
    aIn61_aOfI64 h1, aIn61_aOfI64 h2, aIn61_aOfI64 h3, aIn61_aOfI64 h4, aIn61_aOfI64 h5, aGuard, reduceIte,
    aFxGe_aOfI64 _ _ h1 f0, aFxGe_aOfI64 _ _ h2 f0, aFxGe_aOfI64 _ _ h3 f0, aFxGe_aOfI64 _ _ h4 f0,
    aFxGe_aOfI64 _ _ h5 f0,
    aFxLt_aOfI64 _ _ h1 fk, aFxLt_aOfI64 _ _ h2 fk, aFxLt_aOfI64 _ _ h3 ft, aFxLt_aOfI64 _ _ h4 fi,
    aFxLt_aOfI64 _ _ h5 fi, aTruth_aOfBool, ite_and, hb, aFxOr_aOfI64 _ _ (aFx61ShlLit_inFix61 _ _) fb,
    aFxOr_aOfI64 _ _ (aFx61ShlLit_inFix61 _ _) (aFx61Or_inFix61 _ _), aFxOr_aOfI64 _ _ (aFx61ShlLit_inFix61 _ _) h5]
  split <;> rfl

end AcrRaftProof
