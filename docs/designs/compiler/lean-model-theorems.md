# Theorems of the handwritten models that may go

This lists every public theorem of the one handwritten model that [the remediation
design](lean-coupling-remediation-design.md) calls ready to delete, with what checks the same thing on the shipped
code. For each group a fault was planted in the shipped source, and the named test failed.
A theorem that says something about the model only, or that is a step of a proof, is dropped with the model, and the
reason stands beside it.

The other models stay until somebody has gone through them in the same way. Their records name what is still open.

## `acr/RaftSafety.lean`

Test: `tests/acr/net/distribution/t95_acr_raft_sim.aln`. It runs the shipped replica actors and checks every item
below after every message, tick, restart and compaction. The rules themselves are proved over the code for all
inputs in `bench/verify/acr/AcrRaftProof.lean`.

- `twiceMajorities`, `overlapOrBound`, `quorum_intersection`, `single_majority`: every count of votes for up to 12
  replicas and counts whose double does not fit, a majority behind every leader and every commit. Fault: half is
  enough.
- `election_safety`: one leader for each term, elected by a majority that voted in that term, one vote for each
  replica and term, also after a restart. Faults: votes of the term before still count, a refused vote counts, an
  election in the old term, no vote for itself, a restart that forgets the vote.
- `log_matching`: two logs that agree on the term of an index agree on everything before it. Faults: no check of the
  previous term, a conflicting entry kept.
- `leader_completeness`: a new leader holds every committed entry. Faults: a vote without comparing logs, a request
  for votes that claims the newest log or the candidate's own term.
- `committed_durable`: a replica that holds a committed entry keeps it, in its log or behind its snapshot. The model
  keeps it in the log for ever, which the code does not do, so the statement about the log is dropped. Faults: a
  suffix cut off by a late message, entries lost by a snapshot.
- `state_machine_safety`: no replica commits another entry at an index, and a leader commits only through an entry
  of its own term. Faults: an older term committed by counting, a follower that acknowledges its own last index.
- `snapshot_monotonic`, `snapshot_committed`: a snapshot never moves back and covers committed entries only. Faults:
  an old one installed, one past the applied state, one with a wrong term.
- `merge_cases`, `merge_entry`, `merge_sorted`, `merge_termLe`, `merge_gets`, `merge_keeps`, `sorted_append`: the
  log after new entries has no gap, its terms never go down, and it keeps what it shared. Faults as for log
  matching.
- `commit_reachable`: the test counts leaders, commits, cut logs, snapshots, confirmed writes and answered reads,
  and fails when a schedule does not reach enough of them.
- `inv_init`, `Inv.unique`, `Inv.matching`, `Inv.leaderHas`, `Inv.upToDateHas`, `Inv.keep`, `inv_startElection`,
  `inv_vote`, `inv_becomeLeader`, `inv_appendEntry`, `inv_deliver`, `inv_commit`, `inv_compact`, `inv_step`,
  `reachable_inv`: dropped as steps of the proof. They say that the six properties above survive each action, and
  the test checks these after each action.
- `upd_same`, `upd_ne`, `getElem?_lt`, `eq_of_take`, `prefix_getElem?`, `take_getElem?`, `append_one_getElem?`,
  `getElem?_some_of_lt`, `updVote_keep`, `updVote_cases`: dropped. They are facts about Lean lists and functions.
