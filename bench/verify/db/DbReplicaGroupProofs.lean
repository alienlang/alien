-- @alien-proof: proof-of-extracted
-- @alien-extraction-check: bench/verify/bound/check-bound-extraction.aln
/- What was acknowledged stays, in a replica group of any size, proved over the shipped decisions
   (lib/db/dist_mods/replica_rule.aln).

   How to read it, and what to look for. Five earlier versions of this proof were green while the rule lost a write. The first one took
   the start of a group as given, and the function that was meant to ensure it didn't. The second one asked for the group at every
   step, and the module let a caller ask it once for a connection. The third one let a candidate stand only for a new epoch and count
   only its own promises, and stored everything whole and in order, and the module asked for none of that. The fourth one put a copy in place whole
   and with its numbers, and the module asked for that order on the disk everywhere but there. The fifth one stored a START and a new group in one step, and the module took a
   lock for that, which a power failure doesn't know. So five rules hold for this file now:
   - Every assumption says what ensures it.
   - Every function and every argument is asked in a step, or the list below says why not.
   - Every condition of a step says for which moment it has to hold, and the module promises it for that moment.
   - What a function can check is an argument of the function. The rest is a point of the module's header, never only a line of `Step`.
   - `Step.lose` comes after any other step. So for each step that changes the epoch, the history or the log the module says what has to be on
     the disk before what. One step here is one step on the disk: whatever one answer of a function lets a caller change is there as all of the old or
     all of the new. The module says that once, for every function.

   DbReplicaRuleProofs.lean says what each decision guarantees. Here they work together. `Step` has everything that a replica can
   do in a group, and `Move` everything that directories can do with any number of groups. Each condition is the extracted
   function, asked with the numbers of that replica. Steps come in any order. Messages arrive late, twice or never, also at a
   directory that is in another group by then. A replica stops at any moment. When the power fails, it loses every entry that it has written
   but not synced, also those that it has sent (`Step.lose`). One that has lost its disk takes no step any more: its new directory is another
   replica.
   The claims: a primary has everything that was acknowledged in its epoch or an earlier one, an epoch has one primary, all
   acknowledgements belong to one log, the last one of a pair can be read alone, groups don't mix, each group keeps what it has
   acknowledged while others are at work, and the survivor of a pair takes everything with it. The last claims are runs, so the
   others aren't about nothing.

   The argument is `elected_has`. Take the first epoch whose primary lacks something that a majority held. The majority that
   elected it and the one that held it have a common member if their lists are equal or differ by one member. They do
   (`near_logs`): a list is changed only after a majority has the whole log, so each of the two logs has what came before the last
   change of the other. A log counts by its list and by the one before that, but not by the one before while the next change is
   announced. The common member has said that it holds the entries before it promised the later epoch, and it promises only to a
   log that has them.

   FOR WHICH MOMENT. A step is one moment: what it asks, it asks then, and what follows is stored or counted in the same step.
   - At that moment, never earlier: speaks-p for each message that is applied and each answer that is counted (promise-p, take-code,
     install-p, vote-p, counts-p), the own epoch, history, length and group, whether it leads, both lists and the open announcement
     (won-p, lead-code, settled-p, change-code, undo-p, pair-p, alone-p), whether a list names it, settled about the whole log in
     change-code and undo-p, and that nothing was promised or stored in start-code.
   - Of the moment when they were sent, whenever they arrive: the numbers in a question, a promise, a frame, an answer and a copy.
   - For ever, once they are true: a promise was given, an answer was given, an entry is permanent, a directory has a certain id.

   WHAT THE CLUSTER HAS TO KEEP is listed in the module under WHAT THE CALLER OWES, each point with a trace that goes wrong without it. Here each
   one is a line of `Step`, `Move`, `First` or `Unique`. What ensures it:
    1. Synced, then sent or counted.          `Step.lose`: what may be lost is only what no answer has named, and nothing from before the history.
       The whole log before a new history.    That holds after each step that gives a replica a history: `Step.lead`, `Step.rename`, `Step.install` and
                                              `Move.alone`. The order of writes in the node and its sync. An asynchronous node doesn't have it.
    2. Decision and result are one step.      For the processes one write transaction, or the lock of the node, around both. For the disk one write
                                              transaction or one rename: `Move.start` and `Move.alone` change id, lists and numbers together.
    3. speaks-p again for each message.       The functions: known is the call of speaks-p in the same step.
    4. led and opened only in memory.         Nothing writes them down. opened comes from `Step.acknowledge` alone, not from `Step.undo`. That a later epoch ends the role is in the functions, no step does it.
    5. A new epoch for each candidacy.        next-epoch. That it is stored before the question: the order of writes.
       Numbers in a question.                 One read transaction. If they have changed since, lead-code says no.
       For whom a promise is, which epoch.    vote-p. It is also what makes a candidate use only its own question (hc in `Step.lead`).
    6. Entries in a frame.                    One sender for each epoch, which reads its own log. Two of one epoch: `an_epoch_has_one_primary`.
    7. Numbers in an answer.                  One read transaction. Whether it counts says counts-p.
    8. Lists, and counting along them.        The code that reads the list from the log, and the loop over it. That a START has no directory twice:
                                              whoever makes it.
    9. What may be acknowledged.              settled-p with the place and the length from before the promotion. A client waits for its own entry.
   10. A copy is of one moment.               One read transaction, and one write transaction or one rename for log, history and epoch: `Step.install` is one step, and
                                              after it `Step.lose` takes nothing that is older than the new history or that was answered for.
   11. Ids are different (`Unique`).          Nothing but chance: 2^59 numbers.
   12. No older state is put back.            Nothing. It is a rule for the operator.
   Points 13 and 14 there are about progress. No claim here needs them.

   Functions and arguments that no step asks, or whose answer doesn't matter here:
   - attach-code decides only what a primary sends. Whatever that is, take-code and install-p decide what is stored.
   - Any answer is safe for: same in promise-p (in a new group nobody has data without a history), settled in announce-code as long as it comes
     from settled-p, ready and quit in change-code, moving and member in store-p, pair in lead-code where it says 2, other in alone-p.
   - Only the claims about single functions need: known and led in promise-p, led in take-code and install-p, opened in store-p, fe in counts-p,
     settled and pending in undo-p, h and n in lead-code, start-code and alone-p, seen in next-epoch, and that raise-epoch stops below its
     target. A fault in one of them loses nothing in a run that we know. They are asked because they say what is meant, and the proof uses
     some of them.

   A survivor that founds a group keeps the epochs that stand with its old entries on the disk (`Entry.disk`). They are below the first epoch of the
   new group, so take-code refuses these entries one by one, and a new member needs a copy.
   Not covered: directories from before histories, lists from before ids, versions of rows, and that a group always makes progress. The
   runs show progress for three cases only, they are no proof of it. Counts and lengths are below 2^59.
   Nothing in lib/ calls the functions yet. The searches in tests/db/distributed/alnr_history_model_test.aln and
   tests/db/distributed/alnr_disk_model_test.aln go through small groups with the same functions.
-/

-- BEGIN EXTRACTED BOUND
-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace DbReplicaGroupProofs

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

/-- Alien type: Int -/
def db_replica_rule_epoch_limit : AVal :=
  (aRet61 (AVal.int 1048575))

def db_replica_rule_epoch_limit_int : Int :=
  1048575

@[simp] def db_replica_rule_epoch_limit_typed : Int :=
  1048575

/-- Alien type: (e : Int) -> (want : Int) -> Int -/
def db_replica_rule_fence_epoch (__xal_var_e : AVal) (__xal_var_want : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_e) (aGuard (aIn61 __xal_var_want) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_e (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_want (aFxAdd __xal_var_e (AVal.int 65536))); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGe __xal_var_want db_replica_rule_epoch_limit); if aTruth __xal_or then __xal_or else (aFxGe (aFxAdd __xal_var_e (AVal.int 1)) db_replica_rule_epoch_limit)))) then (AVal.int (-1)) else (if aTruth (aFxGt __xal_var_want __xal_var_e) then __xal_var_want else (aFxAdd __xal_var_e (AVal.int 1)))))))

@[simp] def db_replica_rule_fence_epoch_typed (__xal_var_e : Int) (__xal_var_want : Int) : Int :=
  (if _h : (if _h : (aFxWrap __xal_var_e) < (aFxWrap 0) then true else (if _h : (aFxWrap __xal_var_want) > (aFxWrap (aFxAddInt __xal_var_e 65536)) then true else (if _h : (aFxWrap __xal_var_want) >= (aFxWrap db_replica_rule_epoch_limit_typed) then true else (decide ((aFxWrap (aFxAddInt __xal_var_e 1)) >= (aFxWrap db_replica_rule_epoch_limit_typed)))))) then (-1) else (if _h : (aFxWrap __xal_var_want) > (aFxWrap __xal_var_e) then __xal_var_want else (aFxAddInt __xal_var_e 1)))

/-- Alien type: (e : Int) -> (seen : Int) -> Int -/
def db_replica_rule_next_epoch (__xal_var_e : AVal) (__xal_var_seen : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_e) (aGuard (aIn61 __xal_var_seen) (aRet61 (db_replica_rule_fence_epoch __xal_var_e (if aTruth (aFxGe __xal_var_seen (aFxAdd __xal_var_e (AVal.int 65536))) then (aFxAdd __xal_var_e (AVal.int 65536)) else (aFxAdd __xal_var_seen (AVal.int 1)))))))

@[simp] def db_replica_rule_next_epoch_typed (__xal_var_e : Int) (__xal_var_seen : Int) : Int :=
  (db_replica_rule_fence_epoch_typed __xal_var_e (if _h : (aFxWrap __xal_var_seen) >= (aFxWrap (aFxAddInt __xal_var_e 65536)) then (aFxAddInt __xal_var_e 65536) else (aFxAddInt __xal_var_seen 1)))

/-- Alien type: (e : Int) -> (want : Int) -> Int -/
def db_replica_rule_raise_epoch (__xal_var_e : AVal) (__xal_var_want : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_e) (aGuard (aIn61 __xal_var_want) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_e (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_want db_replica_rule_epoch_limit)) then (AVal.int (-1)) else (if aTruth (aFxGt __xal_var_want (aFxAdd __xal_var_e (AVal.int 65536))) then (aFxAdd __xal_var_e (AVal.int 65536)) else __xal_var_e)))))

@[simp] def db_replica_rule_raise_epoch_typed (__xal_var_e : Int) (__xal_var_want : Int) : Int :=
  (if _h : (if _h : (aFxWrap __xal_var_e) < (aFxWrap 0) then true else (decide ((aFxWrap __xal_var_want) >= (aFxWrap db_replica_rule_epoch_limit_typed)))) then (-1) else (if _h : (aFxWrap __xal_var_want) > (aFxWrap (aFxAddInt __xal_var_e 65536)) then (aFxAddInt __xal_var_e 65536) else __xal_var_e))

/-- Alien type: (h : Int) -> (n : Int) -> (h2 : Int) -> (n2 : Int) -> Bool -/
def db_replica_rule_log_covers_p (__xal_var_h : AVal) (__xal_var_n : AVal) (__xal_var_h2 : AVal) (__xal_var_n2 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_h2) (aGuard (aIn61 __xal_var_n2) (let __xal_or := (aFxGt __xal_var_h __xal_var_h2); if aTruth __xal_or then __xal_or else (if aTruth (aFxEq __xal_var_h __xal_var_h2) then (aFxGe __xal_var_n __xal_var_n2) else AVal.nil))))))

@[simp] def db_replica_rule_log_covers_p_typed (__xal_var_h : Int) (__xal_var_n : Int) (__xal_var_h2 : Int) (__xal_var_n2 : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_h) > (aFxWrap __xal_var_h2))) || ((decide ((aFxWrap __xal_var_h) = (aFxWrap __xal_var_h2))) && (decide ((aFxWrap __xal_var_n) >= (aFxWrap __xal_var_n2)))))

/-- Alien type: (grp : Int) -> (mine : Int) -> (want : Int) -> (id : Int) -> Bool -/
def db_replica_rule_speaks_p (__xal_var_grp : AVal) (__xal_var_mine : AVal) (__xal_var_want : AVal) (__xal_var_id : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_grp) (aGuard (aIn61 __xal_var_mine) (aGuard (aIn61 __xal_var_want) (aGuard (aIn61 __xal_var_id) (if aTruth (aNot (aFxEq __xal_var_grp (AVal.int 0))) then (if aTruth (aNot (aFxEq __xal_var_want (AVal.int 0))) then (if aTruth (aFxEq __xal_var_grp __xal_var_mine) then (aFxEq __xal_var_want __xal_var_id) else AVal.nil) else AVal.nil) else AVal.nil)))))

@[simp] def db_replica_rule_speaks_p_typed (__xal_var_grp : Int) (__xal_var_mine : Int) (__xal_var_want : Int) (__xal_var_id : Int) : Bool :=
  ((((!(decide ((aFxWrap __xal_var_grp) = (aFxWrap 0)))) && (!(decide ((aFxWrap __xal_var_want) = (aFxWrap 0))))) && (decide ((aFxWrap __xal_var_grp) = (aFxWrap __xal_var_mine)))) && (decide ((aFxWrap __xal_var_want) = (aFxWrap __xal_var_id))))

/-- Alien type: (e : Int) -> (h : Int) -> (n : Int) -> (same : Bool) -> (alike : Bool) -> Int -/
def db_replica_rule_start_code (__xal_var_e : AVal) (__xal_var_h : AVal) (__xal_var_n : AVal) (__xal_var_same : AVal) (__xal_var_alike : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_e) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_n) (aRet61 (if aTruth __xal_var_same then (if aTruth __xal_var_alike then (AVal.int 1) else (AVal.int 0)) else (if aTruth (if aTruth (aFxEq __xal_var_e (AVal.int 0)) then (if aTruth (aFxLt __xal_var_h (AVal.int 0)) then (aFxEq __xal_var_n (AVal.int 0)) else AVal.nil) else AVal.nil) then (AVal.int 2) else (AVal.int 0)))))))

@[simp] def db_replica_rule_start_code_typed (__xal_var_e : Int) (__xal_var_h : Int) (__xal_var_n : Int) (__xal_var_same : Bool) (__xal_var_alike : Bool) : Int :=
  (if _h : __xal_var_same then (if _h : __xal_var_alike then 1 else 0) else (if _h : (((decide ((aFxWrap __xal_var_e) = (aFxWrap 0))) && (decide ((aFxWrap __xal_var_h) < (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_n) = (aFxWrap 0)))) then 2 else 0))

/-- Alien type: (known : Bool) -> (e : Int) -> (h : Int) -> (n : Int) -> (led : Int) -> (want : Int) -> (ch : Int) -> (cn : Int) -> (same : Bool) -> Bool -/
def db_replica_rule_promise_p (__xal_var_known : AVal) (__xal_var_e : AVal) (__xal_var_h : AVal) (__xal_var_n : AVal) (__xal_var_led : AVal) (__xal_var_want : AVal) (__xal_var_ch : AVal) (__xal_var_cn : AVal) (__xal_var_same : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_e) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_led) (aGuard (aIn61 __xal_var_want) (aGuard (aIn61 __xal_var_ch) (aGuard (aIn61 __xal_var_cn) (if aTruth __xal_var_known then (if aTruth (aNot (aFxEq __xal_var_led __xal_var_e)) then (if aTruth (aFxGe __xal_var_e (AVal.int 0)) then (if aTruth (aFxGt __xal_var_want __xal_var_e) then (if aTruth (aFxEq (db_replica_rule_fence_epoch __xal_var_e __xal_var_want) __xal_var_want) then (if aTruth (let __xal_or := (aFxGe __xal_var_h (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_ch (AVal.int 0))) then (db_replica_rule_log_covers_p __xal_var_ch __xal_var_cn __xal_var_h __xal_var_n) else (if aTruth (aFxEq __xal_var_cn __xal_var_n) then (let __xal_or := (aFxEq __xal_var_n (AVal.int 0)); if aTruth __xal_or then __xal_or else __xal_var_same) else AVal.nil)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))))

/-- Alien type: (known : Bool) -> (me : Int) -> (who : Int) -> (we : Int) -> (w : Int) -> Bool -/
def db_replica_rule_vote_p (__xal_var_known : AVal) (__xal_var_me : AVal) (__xal_var_who : AVal) (__xal_var_we : AVal) (__xal_var_w : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_me) (aGuard (aIn61 __xal_var_who) (aGuard (aIn61 __xal_var_we) (aGuard (aIn61 __xal_var_w) (if aTruth __xal_var_known then (if aTruth (aFxEq __xal_var_who __xal_var_me) then (aFxEq __xal_var_w __xal_var_we) else AVal.nil) else AVal.nil)))))

@[simp] def db_replica_rule_vote_p_typed (__xal_var_known : Bool) (__xal_var_me : Int) (__xal_var_who : Int) (__xal_var_we : Int) (__xal_var_w : Int) : Bool :=
  ((__xal_var_known && (decide ((aFxWrap __xal_var_who) = (aFxWrap __xal_var_me)))) && (decide ((aFxWrap __xal_var_w) = (aFxWrap __xal_var_we))))

/-- Alien type: (others : Int) -> (member : Bool) -> (members : Int) -> Bool -/
def db_replica_rule_backed_p (__xal_var_others : AVal) (__xal_var_member : AVal) (__xal_var_members : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_others) (aGuard (aIn61 __xal_var_members) (let __xal_var_votes := (if aTruth __xal_var_member then (aFxAdd __xal_var_others (AVal.int 1)) else __xal_var_others); (if aTruth (aFxLe __xal_var_votes __xal_var_members) then (aFxGt __xal_var_votes (aFxSub __xal_var_members __xal_var_votes)) else AVal.nil))))

@[simp] def db_replica_rule_backed_p_typed (__xal_var_others : Int) (__xal_var_member : Bool) (__xal_var_members : Int) : Bool :=
  (let __xal_var_votes := (if _h : __xal_var_member then (aFxAddInt __xal_var_others 1) else __xal_var_others); ((decide ((aFxWrap __xal_var_votes) <= (aFxWrap __xal_var_members))) && (decide ((aFxWrap __xal_var_votes) > (aFxWrap (aFxSubInt __xal_var_members __xal_var_votes))))))

/-- Alien type: (promises : Int) -> (members : Int) -> (member : Bool) -> (pending : Bool) -> (promises2 : Int) -> (members2 : Int) -> (member2 : Bool) -> Bool -/
def db_replica_rule_won_p (__xal_var_promises : AVal) (__xal_var_members : AVal) (__xal_var_member : AVal) (__xal_var_pending : AVal) (__xal_var_promises2 : AVal) (__xal_var_members2 : AVal) (__xal_var_member2 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_promises) (aGuard (aIn61 __xal_var_members) (aGuard (aIn61 __xal_var_promises2) (aGuard (aIn61 __xal_var_members2) (let __xal_or := (if aTruth __xal_var_member then (db_replica_rule_backed_p __xal_var_promises aTrue __xal_var_members) else AVal.nil); if aTruth __xal_or then __xal_or else (if aTruth (aNot __xal_var_pending) then (if aTruth __xal_var_member2 then (db_replica_rule_backed_p __xal_var_promises2 aTrue __xal_var_members2) else AVal.nil) else AVal.nil))))))

@[simp] def db_replica_rule_won_p_typed (__xal_var_promises : Int) (__xal_var_members : Int) (__xal_var_member : Bool) (__xal_var_pending : Bool) (__xal_var_promises2 : Int) (__xal_var_members2 : Int) (__xal_var_member2 : Bool) : Bool :=
  (if _h : (if _h : __xal_var_member then (db_replica_rule_backed_p_typed __xal_var_promises true __xal_var_members) else false) then true else (if _h : (!__xal_var_pending) then (if _h : __xal_var_member2 then (db_replica_rule_backed_p_typed __xal_var_promises2 true __xal_var_members2) else false) else false))

/-- Alien type: (e : Int) -> (h : Int) -> (n : Int) -> (we : Int) -> (wh : Int) -> (wn : Int) -> (won : Bool) -> (pair : Bool) -> Int -/
def db_replica_rule_lead_code (__xal_var_e : AVal) (__xal_var_h : AVal) (__xal_var_n : AVal) (__xal_var_we : AVal) (__xal_var_wh : AVal) (__xal_var_wn : AVal) (__xal_var_won : AVal) (__xal_var_pair : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_e) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_we) (aGuard (aIn61 __xal_var_wh) (aGuard (aIn61 __xal_var_wn) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_e (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGe __xal_var_e db_replica_rule_epoch_limit); if aTruth __xal_or then __xal_or else (aNot (if aTruth (aFxEq __xal_var_e __xal_var_we) then (if aTruth (aFxEq __xal_var_h __xal_var_wh) then (aFxEq __xal_var_n __xal_var_wn) else AVal.nil) else AVal.nil)))) then (AVal.int 0) else (if aTruth __xal_var_won then (AVal.int 2) else (if aTruth (if aTruth __xal_var_pair then (aFxGe __xal_var_h (AVal.int 0)) else AVal.nil) then (AVal.int 1) else (AVal.int 0)))))))))))

@[simp] def db_replica_rule_lead_code_typed (__xal_var_e : Int) (__xal_var_h : Int) (__xal_var_n : Int) (__xal_var_we : Int) (__xal_var_wh : Int) (__xal_var_wn : Int) (__xal_var_won : Bool) (__xal_var_pair : Bool) : Int :=
  (if _h : (if _h : (aFxWrap __xal_var_e) < (aFxWrap 1) then true else (if _h : (aFxWrap __xal_var_e) >= (aFxWrap db_replica_rule_epoch_limit_typed) then true else (!(((decide ((aFxWrap __xal_var_e) = (aFxWrap __xal_var_we))) && (decide ((aFxWrap __xal_var_h) = (aFxWrap __xal_var_wh)))) && (decide ((aFxWrap __xal_var_n) = (aFxWrap __xal_var_wn))))))) then 0 else (if _h : __xal_var_won then 2 else (if _h : (__xal_var_pair && (decide ((aFxWrap __xal_var_h) >= (aFxWrap 0)))) then 1 else 0)))

/-- Alien type: (known : Bool) -> (e : Int) -> (h : Int) -> (n : Int) -> (led : Int) -> (fe : Int) -> (seq : Int) -> (pe : Int) -> (op : Int) -> Int -/
def db_replica_rule_take_code (__xal_var_known : AVal) (__xal_var_e : AVal) (__xal_var_h : AVal) (__xal_var_n : AVal) (__xal_var_led : AVal) (__xal_var_fe : AVal) (__xal_var_seq : AVal) (__xal_var_pe : AVal) (__xal_var_op : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_e) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_led) (aGuard (aIn61 __xal_var_fe) (aGuard (aIn61 __xal_var_seq) (aGuard (aIn61 __xal_var_pe) (aGuard (aIn61 __xal_var_op) (aRet61 (if aTruth (let __xal_or := (aNot __xal_var_known); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_led __xal_var_e); if aTruth __xal_or then __xal_or else (aNot (aFxEq __xal_var_fe __xal_var_e)))) then (AVal.int 0) else (if aTruth (aNot (aFxEq __xal_var_op (AVal.int 0))) then (if aTruth (if aTruth (aFxGe __xal_var_h (AVal.int 0)) then (if aTruth (aFxEq __xal_var_pe __xal_var_h) then (aFxEq __xal_var_seq (aFxAdd __xal_var_n (AVal.int 1))) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0)) else (if aTruth (aFxEq __xal_var_h __xal_var_fe) then (if aTruth (aFxLe __xal_var_seq __xal_var_n) then (AVal.int 3) else (AVal.int 0)) else (if aTruth (if aTruth (aFxEq __xal_var_pe __xal_var_h) then (aFxEq __xal_var_seq __xal_var_n) else AVal.nil) then (AVal.int 2) else (AVal.int 0))))))))))))))

def db_replica_rule_take_code_typed (__xal_var_known : Bool) (__xal_var_e : Int) (__xal_var_h : Int) (__xal_var_n : Int) (__xal_var_led : Int) (__xal_var_fe : Int) (__xal_var_seq : Int) (__xal_var_pe : Int) (__xal_var_op : Int) : Int :=
  (if _h : (((!__xal_var_known) || (decide ((aFxWrap __xal_var_led) = (aFxWrap __xal_var_e)))) || (!(decide ((aFxWrap __xal_var_fe) = (aFxWrap __xal_var_e))))) then 0 else (if _h : (!(decide ((aFxWrap __xal_var_op) = (aFxWrap 0)))) then (if _h : (((decide ((aFxWrap __xal_var_h) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_pe) = (aFxWrap __xal_var_h)))) && (decide ((aFxWrap __xal_var_seq) = (aFxWrap (aFxAddInt __xal_var_n 1))))) then 1 else 0) else (if _h : (aFxWrap __xal_var_h) = (aFxWrap __xal_var_fe) then (if _h : (aFxWrap __xal_var_seq) <= (aFxWrap __xal_var_n) then 3 else 0) else (if _h : ((decide ((aFxWrap __xal_var_pe) = (aFxWrap __xal_var_h))) && (decide ((aFxWrap __xal_var_seq) = (aFxWrap __xal_var_n)))) then 2 else 0))))

/-- Alien type: (known : Bool) -> (e : Int) -> (fe : Int) -> (fh : Int) -> Bool -/
def db_replica_rule_counts_p (__xal_var_known : AVal) (__xal_var_e : AVal) (__xal_var_fe : AVal) (__xal_var_fh : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_e) (aGuard (aIn61 __xal_var_fe) (aGuard (aIn61 __xal_var_fh) (if aTruth __xal_var_known then (if aTruth (aFxEq __xal_var_fe __xal_var_e) then (aFxEq __xal_var_fh __xal_var_e) else AVal.nil) else AVal.nil))))

@[simp] def db_replica_rule_counts_p_typed (__xal_var_known : Bool) (__xal_var_e : Int) (__xal_var_fe : Int) (__xal_var_fh : Int) : Bool :=
  ((__xal_var_known && (decide ((aFxWrap __xal_var_fe) = (aFxWrap __xal_var_e)))) && (decide ((aFxWrap __xal_var_fh) = (aFxWrap __xal_var_e))))

/-- Alien type: (led : Int) -> (e : Int) -> (h : Int) -> (start : Int) -> (upto : Int) -> (followers : Int) -> (members : Int) -> (member : Bool) -> Bool -/
def db_replica_rule_settled_p (__xal_var_led : AVal) (__xal_var_e : AVal) (__xal_var_h : AVal) (__xal_var_start : AVal) (__xal_var_upto : AVal) (__xal_var_followers : AVal) (__xal_var_members : AVal) (__xal_var_member : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_led) (aGuard (aIn61 __xal_var_e) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_start) (aGuard (aIn61 __xal_var_upto) (aGuard (aIn61 __xal_var_followers) (aGuard (aIn61 __xal_var_members) (if aTruth (aFxEq __xal_var_led __xal_var_e) then (if aTruth (aFxEq __xal_var_h __xal_var_e) then (if aTruth (aFxGe __xal_var_upto __xal_var_start) then (db_replica_rule_backed_p __xal_var_followers __xal_var_member __xal_var_members) else AVal.nil) else AVal.nil) else AVal.nil))))))))

@[simp] def db_replica_rule_settled_p_typed (__xal_var_led : Int) (__xal_var_e : Int) (__xal_var_h : Int) (__xal_var_start : Int) (__xal_var_upto : Int) (__xal_var_followers : Int) (__xal_var_members : Int) (__xal_var_member : Bool) : Bool :=
  (if _h : (aFxWrap __xal_var_led) = (aFxWrap __xal_var_e) then (if _h : (aFxWrap __xal_var_h) = (aFxWrap __xal_var_e) then (if _h : (aFxWrap __xal_var_upto) >= (aFxWrap __xal_var_start) then (db_replica_rule_backed_p_typed __xal_var_followers __xal_var_member __xal_var_members) else false) else false) else false)

/-- Alien type: (led : Int) -> (e : Int) -> (h : Int) -> (member : Bool) -> (opened : Int) -> (moving : Bool) -> Bool -/
def db_replica_rule_store_p (__xal_var_led : AVal) (__xal_var_e : AVal) (__xal_var_h : AVal) (__xal_var_member : AVal) (__xal_var_opened : AVal) (__xal_var_moving : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_led) (aGuard (aIn61 __xal_var_e) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_opened) (if aTruth (aFxEq __xal_var_led __xal_var_e) then (if aTruth (aFxEq __xal_var_h __xal_var_e) then (if aTruth __xal_var_member then (if aTruth (aFxEq __xal_var_opened __xal_var_e) then (aNot __xal_var_moving) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))

@[simp] def db_replica_rule_store_p_typed (__xal_var_led : Int) (__xal_var_e : Int) (__xal_var_h : Int) (__xal_var_member : Bool) (__xal_var_opened : Int) (__xal_var_moving : Bool) : Bool :=
  (((((decide ((aFxWrap __xal_var_led) = (aFxWrap __xal_var_e))) && (decide ((aFxWrap __xal_var_h) = (aFxWrap __xal_var_e)))) && __xal_var_member) && (decide ((aFxWrap __xal_var_opened) = (aFxWrap __xal_var_e)))) && (!__xal_var_moving))

/-- Alien type: (member : Bool) -> (launched : Int) -> (changes : Int) -> (pending : Bool) -> Bool -/
def db_replica_rule_pair_p (__xal_var_member : AVal) (__xal_var_launched : AVal) (__xal_var_changes : AVal) (__xal_var_pending : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_launched) (aGuard (aIn61 __xal_var_changes) (if aTruth __xal_var_member then (if aTruth (aFxEq __xal_var_launched (AVal.int 2)) then (if aTruth (aFxEq __xal_var_changes (AVal.int 0)) then (aNot __xal_var_pending) else AVal.nil) else AVal.nil) else AVal.nil)))

@[simp] def db_replica_rule_pair_p_typed (__xal_var_member : Bool) (__xal_var_launched : Int) (__xal_var_changes : Int) (__xal_var_pending : Bool) : Bool :=
  (((__xal_var_member && (decide ((aFxWrap __xal_var_launched) = (aFxWrap 2)))) && (decide ((aFxWrap __xal_var_changes) = (aFxWrap 0)))) && (!__xal_var_pending))

/-- Alien type: (e : Int) -> (h : Int) -> (n : Int) -> (pair : Bool) -> (other : Bool) -> Bool -/
def db_replica_rule_alone_p (__xal_var_e : AVal) (__xal_var_h : AVal) (__xal_var_n : AVal) (__xal_var_pair : AVal) (__xal_var_other : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_e) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_n) (if aTruth __xal_var_pair then (if aTruth (aNot __xal_var_other) then (if aTruth (let __xal_or := (aFxGe __xal_var_h (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_n (AVal.int 0))) then (aFxGe (db_replica_rule_fence_epoch __xal_var_e (AVal.int 0)) (AVal.int 0)) else AVal.nil) else AVal.nil) else AVal.nil))))

@[simp] def db_replica_rule_alone_p_typed (__xal_var_e : Int) (__xal_var_h : Int) (__xal_var_n : Int) (__xal_var_pair : Bool) (__xal_var_other : Bool) : Bool :=
  (if _h : __xal_var_pair then (if _h : (!__xal_var_other) then (if _h : ((decide ((aFxWrap __xal_var_h) >= (aFxWrap 0))) || (decide ((aFxWrap __xal_var_n) > (aFxWrap 0)))) then (decide ((aFxWrap (db_replica_rule_fence_epoch_typed __xal_var_e 0)) >= (aFxWrap 0))) else false) else false) else false)

/-- Alien type: (known : Bool) -> (e : Int) -> (h : Int) -> (n : Int) -> (led : Int) -> (fe : Int) -> (fh : Int) -> (fn : Int) -> Bool -/
def db_replica_rule_install_p (__xal_var_known : AVal) (__xal_var_e : AVal) (__xal_var_h : AVal) (__xal_var_n : AVal) (__xal_var_led : AVal) (__xal_var_fe : AVal) (__xal_var_fh : AVal) (__xal_var_fn : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_e) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_led) (aGuard (aIn61 __xal_var_fe) (aGuard (aIn61 __xal_var_fh) (aGuard (aIn61 __xal_var_fn) (if aTruth __xal_var_known then (if aTruth (aNot (aFxEq __xal_var_led __xal_var_e)) then (if aTruth (aFxGe __xal_var_fe __xal_var_e) then (if aTruth (aFxGe __xal_var_fh (AVal.int 0)) then (db_replica_rule_log_covers_p __xal_var_fh __xal_var_fn __xal_var_h __xal_var_n) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))))

@[simp] def db_replica_rule_install_p_typed (__xal_var_known : Bool) (__xal_var_e : Int) (__xal_var_h : Int) (__xal_var_n : Int) (__xal_var_led : Int) (__xal_var_fe : Int) (__xal_var_fh : Int) (__xal_var_fn : Int) : Bool :=
  (if _h : __xal_var_known then (if _h : (!(decide ((aFxWrap __xal_var_led) = (aFxWrap __xal_var_e)))) then (if _h : (aFxWrap __xal_var_fe) >= (aFxWrap __xal_var_e) then (if _h : (aFxWrap __xal_var_fh) >= (aFxWrap 0) then (db_replica_rule_log_covers_p_typed __xal_var_fh __xal_var_fn __xal_var_h __xal_var_n) else false) else false) else false) else false)

/-- Alien type: (e : Int) -> (h : Int) -> (n : Int) -> (fe : Int) -> (fh : Int) -> (fn : Int) -> Bool -/
def db_replica_rule_give_p (__xal_var_e : AVal) (__xal_var_h : AVal) (__xal_var_n : AVal) (__xal_var_fe : AVal) (__xal_var_fh : AVal) (__xal_var_fn : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_e) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_fe) (aGuard (aIn61 __xal_var_fh) (aGuard (aIn61 __xal_var_fn) (if aTruth (aFxEq __xal_var_h __xal_var_e) then (db_replica_rule_install_p aTrue __xal_var_fe __xal_var_fh __xal_var_fn (AVal.int (-1)) __xal_var_e __xal_var_h __xal_var_n) else AVal.nil)))))))

@[simp] def db_replica_rule_give_p_typed (__xal_var_e : Int) (__xal_var_h : Int) (__xal_var_n : Int) (__xal_var_fe : Int) (__xal_var_fh : Int) (__xal_var_fn : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_h) = (aFxWrap __xal_var_e) then (db_replica_rule_install_p_typed true __xal_var_fe __xal_var_fh __xal_var_fn (-1) __xal_var_e __xal_var_h __xal_var_n) else false)

/-- Alien type: (settled : Bool) -> (pending : Bool) -> (add : Bool) -> (listed : Bool) -> (self : Bool) -> Int -/
def db_replica_rule_announce_code (__xal_var_settled : AVal) (__xal_var_pending : AVal) (__xal_var_add : AVal) (__xal_var_listed : AVal) (__xal_var_self : AVal) : AVal :=
  (aRet61 (if aTruth __xal_var_pending then (AVal.int 0) else (if aTruth (if aTruth __xal_var_add then __xal_var_listed else (let __xal_or := (aNot __xal_var_listed); if aTruth __xal_or then __xal_or else __xal_var_self)) then (AVal.int (-1)) else (if aTruth __xal_var_settled then (AVal.int 1) else (AVal.int 0)))))

@[simp] def db_replica_rule_announce_code_typed (__xal_var_settled : Bool) (__xal_var_pending : Bool) (__xal_var_add : Bool) (__xal_var_listed : Bool) (__xal_var_self : Bool) : Int :=
  (if _h : __xal_var_pending then 0 else (if _h : (if _h : __xal_var_add then __xal_var_listed else ((!__xal_var_listed) || __xal_var_self)) then (-1) else (if _h : __xal_var_settled then 1 else 0)))

/-- Alien type: (settled : Bool) -> (ready : Bool) -> (quit : Bool) -> Int -/
def db_replica_rule_change_code (__xal_var_settled : AVal) (__xal_var_ready : AVal) (__xal_var_quit : AVal) : AVal :=
  (aRet61 (if aTruth (aNot __xal_var_settled) then (AVal.int 0) else (if aTruth __xal_var_quit then (AVal.int 3) else (if aTruth __xal_var_ready then (AVal.int 2) else (AVal.int 0)))))

@[simp] def db_replica_rule_change_code_typed (__xal_var_settled : Bool) (__xal_var_ready : Bool) (__xal_var_quit : Bool) : Int :=
  (if _h : (!__xal_var_settled) then 0 else (if _h : __xal_var_quit then 3 else (if _h : __xal_var_ready then 2 else 0)))

/-- Alien type: (settled : Bool) -> (pending : Bool) -> Bool -/
def db_replica_rule_undo_p (__xal_var_settled : AVal) (__xal_var_pending : AVal) : AVal :=
  (if aTruth __xal_var_settled then (aNot __xal_var_pending) else AVal.nil)

@[simp] def db_replica_rule_undo_p_typed (__xal_var_settled : Bool) (__xal_var_pending : Bool) : Bool :=
  (__xal_var_settled && (!__xal_var_pending))

namespace AlienNative

def db_replica_rule_epoch_limit : _root_.Int64 :=
  (_root_.Int64.ofInt ((1048575 : _root_.Int)))

theorem db_replica_rule_epoch_limit_aval_bridge :
    _root_.DbReplicaGroupProofs.db_replica_rule_epoch_limit = _root_.AlienTypedPrelude.aOfI64 (db_replica_rule_epoch_limit) := by
  have __xal_he0 : (_root_.Int64.ofInt 1048575).toInt = 1048575 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl0 : _root_.AlienPrelude.AVal.int 1048575 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 1048575) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he0]
  have __xal_hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 1048575) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals try simp only [_root_.DbReplicaGroupProofs.db_replica_rule_epoch_limit, db_replica_rule_epoch_limit, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.alien_aBool_or_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_false, _root_.AlienTypedPrelude.aBool_true, _root_.AlienTypedPrelude.aOfBool_false, _root_.AlienTypedPrelude.aOfBool_true, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r]
  all_goals try simp only [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.DbReplicaGroupProofs.db_replica_rule_epoch_limit, db_replica_rule_epoch_limit, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.alien_aBool_or_ite, _root_.AlienTypedPrelude.aBool_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self]
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)

def db_replica_rule_fence_epoch (__xal_var_e : _root_.Int64) (__xal_var_want : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_e) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) || ((((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_want) ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_e) ((_root_.Int64.ofInt ((65536 : _root_.Int)))))))) || ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_want) (_root_.DbReplicaGroupProofs.AlienNative.db_replica_rule_epoch_limit))) || ((_root_.AlienTypedPrelude.aFx61Ge ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_e) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) (_root_.DbReplicaGroupProofs.AlienNative.db_replica_rule_epoch_limit))))))))) then (((-1) : _root_.Int)) else ((if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_want) (__xal_var_e))) then ((__xal_var_want).toInt) else (((_root_.AlienTypedPrelude.aFx61Add (__xal_var_e) ((_root_.Int64.ofInt ((1 : _root_.Int)))))).toInt))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_fence_epoch outside total auto-bridge fragment]

def db_replica_rule_next_epoch (__xal_var_e : _root_.Int64) (__xal_var_seen : _root_.Int64) : _root_.Int64 :=
  (_root_.DbReplicaGroupProofs.AlienNative.db_replica_rule_fence_epoch __xal_var_e (if ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_seen) ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_e) ((_root_.Int64.ofInt ((65536 : _root_.Int)))))))) then ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_e) ((_root_.Int64.ofInt ((65536 : _root_.Int)))))) else ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_seen) ((_root_.Int64.ofInt ((1 : _root_.Int))))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_next_epoch outside total auto-bridge fragment]

def db_replica_rule_raise_epoch (__xal_var_e : _root_.Int64) (__xal_var_want : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_e) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) || ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_want) (_root_.DbReplicaGroupProofs.AlienNative.db_replica_rule_epoch_limit))))) then (((-1) : _root_.Int)) else ((if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_want) ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_e) ((_root_.Int64.ofInt ((65536 : _root_.Int)))))))) then (((_root_.AlienTypedPrelude.aFx61Add (__xal_var_e) ((_root_.Int64.ofInt ((65536 : _root_.Int)))))).toInt) else ((__xal_var_e).toInt))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_raise_epoch outside total auto-bridge fragment]

def db_replica_rule_log_covers_p (__xal_var_h : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_h2 : _root_.Int64) (__xal_var_n2 : _root_.Int64) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_h) (__xal_var_h2))) || ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_h) (__xal_var_h2))) && ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_n) (__xal_var_n2))))))

theorem db_replica_rule_log_covers_p_aval_bridge (__xal_var_h : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_h2 : _root_.Int64) (__xal_var_n2 : _root_.Int64) (__xal_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_h) (__xal_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_n) (__xal_hfx2 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_h2) (__xal_hfx3 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_n2) :
    _root_.DbReplicaGroupProofs.db_replica_rule_log_covers_p (_root_.AlienTypedPrelude.aOfI64 __xal_var_h) (_root_.AlienTypedPrelude.aOfI64 __xal_var_n) (_root_.AlienTypedPrelude.aOfI64 __xal_var_h2) (_root_.AlienTypedPrelude.aOfI64 __xal_var_n2) = _root_.AlienTypedPrelude.aOfBool (db_replica_rule_log_covers_p __xal_var_h __xal_var_n __xal_var_h2 __xal_var_n2) := by
  all_goals try simp only [_root_.DbReplicaGroupProofs.db_replica_rule_log_covers_p, db_replica_rule_log_covers_p, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.alien_aBool_or_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_false, _root_.AlienTypedPrelude.aBool_true, _root_.AlienTypedPrelude.aOfBool_false, _root_.AlienTypedPrelude.aOfBool_true, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r]
  all_goals try simp only [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.DbReplicaGroupProofs.db_replica_rule_log_covers_p, db_replica_rule_log_covers_p, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.alien_aBool_or_ite, _root_.AlienTypedPrelude.aBool_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self]
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)

def db_replica_rule_speaks_p (__xal_var_grp : _root_.Int64) (__xal_var_mine : _root_.Int64) (__xal_var_want : _root_.Int64) (__xal_var_id : _root_.Int64) : _root_.Bool :=
  (((!(_root_.AlienTypedPrelude.aFx61Eq (__xal_var_grp) ((_root_.Int64.ofInt ((0 : _root_.Int))))))) && ((((!(_root_.AlienTypedPrelude.aFx61Eq (__xal_var_want) ((_root_.Int64.ofInt ((0 : _root_.Int))))))) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_grp) (__xal_var_mine))) && ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_want) (__xal_var_id))))))))

theorem db_replica_rule_speaks_p_aval_bridge (__xal_var_grp : _root_.Int64) (__xal_var_mine : _root_.Int64) (__xal_var_want : _root_.Int64) (__xal_var_id : _root_.Int64) (__xal_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_grp) (__xal_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_mine) (__xal_hfx2 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_want) (__xal_hfx3 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_id) :
    _root_.DbReplicaGroupProofs.db_replica_rule_speaks_p (_root_.AlienTypedPrelude.aOfI64 __xal_var_grp) (_root_.AlienTypedPrelude.aOfI64 __xal_var_mine) (_root_.AlienTypedPrelude.aOfI64 __xal_var_want) (_root_.AlienTypedPrelude.aOfI64 __xal_var_id) = _root_.AlienTypedPrelude.aOfBool (db_replica_rule_speaks_p __xal_var_grp __xal_var_mine __xal_var_want __xal_var_id) := by
  have __xal_he0 : (_root_.Int64.ofInt 0).toInt = 0 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl0 : _root_.AlienPrelude.AVal.int 0 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 0) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he0]
  have __xal_hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 0) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals try simp only [_root_.DbReplicaGroupProofs.db_replica_rule_speaks_p, db_replica_rule_speaks_p, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.alien_aBool_or_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_false, _root_.AlienTypedPrelude.aBool_true, _root_.AlienTypedPrelude.aOfBool_false, _root_.AlienTypedPrelude.aOfBool_true, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r]
  all_goals try simp only [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.DbReplicaGroupProofs.db_replica_rule_speaks_p, db_replica_rule_speaks_p, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.alien_aBool_or_ite, _root_.AlienTypedPrelude.aBool_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self]
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)

def db_replica_rule_start_code (__xal_var_e : _root_.Int64) (__xal_var_h : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_same : _root_.Bool) (__xal_var_alike : _root_.Bool) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if (__xal_var_same) then ((if (__xal_var_alike) then ((1 : _root_.Int)) else ((0 : _root_.Int)))) else ((if ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_e) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_h) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_n) ((_root_.Int64.ofInt ((0 : _root_.Int)))))))))) then ((2 : _root_.Int)) else ((0 : _root_.Int)))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_start_code outside total auto-bridge fragment]

def db_replica_rule_promise_p (__xal_var_known : _root_.Bool) (__xal_var_e : _root_.Int64) (__xal_var_h : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_led : _root_.Int64) (__xal_var_want : _root_.Int64) (__xal_var_ch : _root_.Int64) (__xal_var_cn : _root_.Int64) (__xal_var_same : _root_.Bool) : _root_.Bool :=
  ((__xal_var_known) && ((((!(_root_.AlienTypedPrelude.aFx61Eq (__xal_var_led) (__xal_var_e)))) && ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_e) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_want) (__xal_var_e))) && ((((_root_.AlienTypedPrelude.aFx61Eq ((_root_.DbReplicaGroupProofs.AlienNative.db_replica_rule_fence_epoch __xal_var_e __xal_var_want)) (__xal_var_want))) && ((if ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_h) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) || ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_ch) ((_root_.Int64.ofInt ((0 : _root_.Int)))))))) then ((_root_.DbReplicaGroupProofs.AlienNative.db_replica_rule_log_covers_p __xal_var_ch __xal_var_cn __xal_var_h __xal_var_n)) else ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_cn) (__xal_var_n))) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_n) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) || (__xal_var_same))))))))))))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_promise_p outside total auto-bridge fragment]

def db_replica_rule_vote_p (__xal_var_known : _root_.Bool) (__xal_var_me : _root_.Int64) (__xal_var_who : _root_.Int64) (__xal_var_we : _root_.Int64) (__xal_var_w : _root_.Int64) : _root_.Bool :=
  ((__xal_var_known) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_who) (__xal_var_me))) && ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_w) (__xal_var_we))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_vote_p outside total auto-bridge fragment]

def db_replica_rule_backed_p (__xal_var_others : _root_.Int64) (__xal_var_member : _root_.Bool) (__xal_var_members : _root_.Int64) : _root_.Bool :=
  (let __xal_var_votes := (if (__xal_var_member) then ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_others) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) else (__xal_var_others)); (((_root_.AlienTypedPrelude.aFx61Le (__xal_var_votes) (__xal_var_members))) && ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_votes) ((_root_.AlienTypedPrelude.aFx61Sub (__xal_var_members) (__xal_var_votes)))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_backed_p outside total auto-bridge fragment]

def db_replica_rule_won_p (__xal_var_promises : _root_.Int64) (__xal_var_members : _root_.Int64) (__xal_var_member : _root_.Bool) (__xal_var_pending : _root_.Bool) (__xal_var_promises2 : _root_.Int64) (__xal_var_members2 : _root_.Int64) (__xal_var_member2 : _root_.Bool) : _root_.Bool :=
  ((((__xal_var_member) && ((_root_.DbReplicaGroupProofs.AlienNative.db_replica_rule_backed_p __xal_var_promises true __xal_var_members)))) || ((((!__xal_var_pending)) && (((__xal_var_member2) && ((_root_.DbReplicaGroupProofs.AlienNative.db_replica_rule_backed_p __xal_var_promises2 true __xal_var_members2)))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_won_p outside total auto-bridge fragment]

def db_replica_rule_lead_code (__xal_var_e : _root_.Int64) (__xal_var_h : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_we : _root_.Int64) (__xal_var_wh : _root_.Int64) (__xal_var_wn : _root_.Int64) (__xal_var_won : _root_.Bool) (__xal_var_pair : _root_.Bool) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_e) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) || ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_e) (_root_.DbReplicaGroupProofs.AlienNative.db_replica_rule_epoch_limit))) || ((!(((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_e) (__xal_var_we))) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_h) (__xal_var_wh))) && ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_n) (__xal_var_wn)))))))))))) then ((0 : _root_.Int)) else ((if (__xal_var_won) then ((2 : _root_.Int)) else ((if (((__xal_var_pair) && ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_h) ((_root_.Int64.ofInt ((0 : _root_.Int)))))))) then ((1 : _root_.Int)) else ((0 : _root_.Int)))))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_lead_code outside total auto-bridge fragment]

def db_replica_rule_take_code (__xal_var_known : _root_.Bool) (__xal_var_e : _root_.Int64) (__xal_var_h : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_led : _root_.Int64) (__xal_var_fe : _root_.Int64) (__xal_var_seq : _root_.Int64) (__xal_var_pe : _root_.Int64) (__xal_var_op : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((((!__xal_var_known)) || ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_led) (__xal_var_e))) || ((!(_root_.AlienTypedPrelude.aFx61Eq (__xal_var_fe) (__xal_var_e)))))))) then ((0 : _root_.Int)) else ((if ((!(_root_.AlienTypedPrelude.aFx61Eq (__xal_var_op) ((_root_.Int64.ofInt ((0 : _root_.Int))))))) then ((if ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_h) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_pe) (__xal_var_h))) && ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_seq) ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_n) ((_root_.Int64.ofInt ((1 : _root_.Int)))))))))))) then ((1 : _root_.Int)) else ((0 : _root_.Int)))) else ((if ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_h) (__xal_var_fe))) then ((if ((_root_.AlienTypedPrelude.aFx61Le (__xal_var_seq) (__xal_var_n))) then ((3 : _root_.Int)) else ((0 : _root_.Int)))) else ((if ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_pe) (__xal_var_h))) && ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_seq) (__xal_var_n))))) then ((2 : _root_.Int)) else ((0 : _root_.Int)))))))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_take_code outside total auto-bridge fragment]

def db_replica_rule_counts_p (__xal_var_known : _root_.Bool) (__xal_var_e : _root_.Int64) (__xal_var_fe : _root_.Int64) (__xal_var_fh : _root_.Int64) : _root_.Bool :=
  ((__xal_var_known) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_fe) (__xal_var_e))) && ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_fh) (__xal_var_e))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_counts_p outside total auto-bridge fragment]

def db_replica_rule_settled_p (__xal_var_led : _root_.Int64) (__xal_var_e : _root_.Int64) (__xal_var_h : _root_.Int64) (__xal_var_start : _root_.Int64) (__xal_var_upto : _root_.Int64) (__xal_var_followers : _root_.Int64) (__xal_var_members : _root_.Int64) (__xal_var_member : _root_.Bool) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_led) (__xal_var_e))) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_h) (__xal_var_e))) && ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_upto) (__xal_var_start))) && ((_root_.DbReplicaGroupProofs.AlienNative.db_replica_rule_backed_p __xal_var_followers __xal_var_member __xal_var_members)))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_settled_p outside total auto-bridge fragment]

def db_replica_rule_store_p (__xal_var_led : _root_.Int64) (__xal_var_e : _root_.Int64) (__xal_var_h : _root_.Int64) (__xal_var_member : _root_.Bool) (__xal_var_opened : _root_.Int64) (__xal_var_moving : _root_.Bool) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_led) (__xal_var_e))) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_h) (__xal_var_e))) && (((__xal_var_member) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_opened) (__xal_var_e))) && ((!__xal_var_moving)))))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_store_p outside total auto-bridge fragment]

def db_replica_rule_pair_p (__xal_var_member : _root_.Bool) (__xal_var_launched : _root_.Int64) (__xal_var_changes : _root_.Int64) (__xal_var_pending : _root_.Bool) : _root_.Bool :=
  ((__xal_var_member) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_launched) ((_root_.Int64.ofInt ((2 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_changes) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((!__xal_var_pending)))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_pair_p outside total auto-bridge fragment]

def db_replica_rule_alone_p (__xal_var_e : _root_.Int64) (__xal_var_h : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_pair : _root_.Bool) (__xal_var_other : _root_.Bool) : _root_.Bool :=
  ((__xal_var_pair) && ((((!__xal_var_other)) && ((((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_h) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) || ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_n) ((_root_.Int64.ofInt ((0 : _root_.Int)))))))) && ((_root_.AlienTypedPrelude.aFx61Ge ((_root_.DbReplicaGroupProofs.AlienNative.db_replica_rule_fence_epoch __xal_var_e (_root_.Int64.ofInt ((0 : _root_.Int))))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_alone_p outside total auto-bridge fragment]

def db_replica_rule_install_p (__xal_var_known : _root_.Bool) (__xal_var_e : _root_.Int64) (__xal_var_h : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_led : _root_.Int64) (__xal_var_fe : _root_.Int64) (__xal_var_fh : _root_.Int64) (__xal_var_fn : _root_.Int64) : _root_.Bool :=
  ((__xal_var_known) && ((((!(_root_.AlienTypedPrelude.aFx61Eq (__xal_var_led) (__xal_var_e)))) && ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_fe) (__xal_var_e))) && ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_fh) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((_root_.DbReplicaGroupProofs.AlienNative.db_replica_rule_log_covers_p __xal_var_fh __xal_var_fn __xal_var_h __xal_var_n)))))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_install_p outside total auto-bridge fragment]

def db_replica_rule_give_p (__xal_var_e : _root_.Int64) (__xal_var_h : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_fe : _root_.Int64) (__xal_var_fh : _root_.Int64) (__xal_var_fn : _root_.Int64) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_h) (__xal_var_e))) && ((_root_.DbReplicaGroupProofs.AlienNative.db_replica_rule_install_p true __xal_var_fe __xal_var_fh __xal_var_fn (_root_.Int64.ofInt (((-1) : _root_.Int))) __xal_var_e __xal_var_h __xal_var_n)))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_give_p outside total auto-bridge fragment]

def db_replica_rule_announce_code (__xal_var_settled : _root_.Bool) (__xal_var_pending : _root_.Bool) (__xal_var_add : _root_.Bool) (__xal_var_listed : _root_.Bool) (__xal_var_self : _root_.Bool) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if (__xal_var_pending) then ((0 : _root_.Int)) else ((if ((if (__xal_var_add) then (__xal_var_listed) else ((((!__xal_var_listed)) || (__xal_var_self))))) then (((-1) : _root_.Int)) else ((if (__xal_var_settled) then ((1 : _root_.Int)) else ((0 : _root_.Int)))))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_announce_code outside total auto-bridge fragment]

def db_replica_rule_change_code (__xal_var_settled : _root_.Bool) (__xal_var_ready : _root_.Bool) (__xal_var_quit : _root_.Bool) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((!__xal_var_settled)) then ((0 : _root_.Int)) else ((if (__xal_var_quit) then ((3 : _root_.Int)) else ((if (__xal_var_ready) then ((2 : _root_.Int)) else ((0 : _root_.Int)))))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_change_code outside total auto-bridge fragment]

def db_replica_rule_undo_p (__xal_var_settled : _root_.Bool) (__xal_var_pending : _root_.Bool) : _root_.Bool :=
  ((__xal_var_settled) && ((!__xal_var_pending)))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_undo_p outside total auto-bridge fragment]

end AlienNative

end DbReplicaGroupProofs
-- END EXTRACTED BOUND

namespace DbReplicaGroupProofs

open AlienPrelude
variable [AValModel]

set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-- A number of a replica: an epoch, the epoch of a log (-1 for none), a length or a count, far below the end of the
61-bit range. -/
def num (x : Int) : Prop := -1 <= x /\ x < 576460752303423488

/-! ### Logs -/

/-- A directory, by its id. A replica that has lost its disk comes back with another one. -/
abbrev Dir := Nat
abbrev In {a : Type} (x : a) (l : List a) : Prop := Membership.mem l x

inductive Kind where
  | write (x : Nat)
  | announce (m : List Dir)
  | members (m : List Dir)

/-- An entry, the epoch of the log for which it was planned, and the epoch that stands with it on the disk and in a frame. They differ only
for the old entries of a survivor that has founded a group. -/
structure Entry where
  ep : Int
  kind : Kind
  disk : Int
abbrev planned (h : Int) (k : Kind) : Entry := Entry.mk h k h

/-- Members by log l of a group that started with m: the last change counts. -/
def listOf (m : List Dir) (l : List Entry) : List Dir :=
  l.foldl (fun c x => match x.kind with | .members k => k | _ => c) m

/-- The list before the last change in l. m when there was none. -/
def beforeOf (m : List Dir) (l : List Entry) : List Dir :=
  (l.foldl (fun c x => match x.kind with | .members k => (k, c.1) | _ => c) (m, m)).2

/-- The list that log l announces and has neither made nor withdrawn. -/
def pendingOf (l : List Entry) : Option (List Dir) :=
  l.foldl (fun c x => match x.kind with | .announce k => some k | .members _ => none | .write _ => c) none

/-- How many changes of the members log l has, withdrawn ones included. -/
def changesOf (l : List Entry) : Nat := (l.filter (fun x => match x.kind with | .members _ => true | _ => false)).length

/-- The log of an epoch, as its primary has stored it: who that is, and the epoch and log that it had when it became primary. -/
structure Line where
  own : Dir
  base : Int
  pre : List Entry
  log : List Entry

/-! ### A group -/

/-- A replica: the epoch it has promised, the epoch of the primary whose log it holds, and the log, all durable. led is the epoch in which it
has become primary, and opened the one in which a majority has followed it, -1 for none. Both are lost with the process. -/
structure Rep where
  e : Int
  h : Int
  log : List Entry
  led : Int
  opened : Int

def Rep.n (r : Rep) : Int := (r.log.length : Int)
/-- It is the primary of the epoch that it has reached. No step has to end that: a later epoch does. -/
def Rep.leads (r : Rep) : Prop := r.led = r.e
def blank : Rep := Rep.mk 0 (-1) [] (-1) (-1)

/-- The start of a group: its id and its first members. -/
abbrev Start := Prod Int (List Dir)
def Start.gid (g : Start) : Int := g.1
def Start.m (g : Start) : List Dir := g.2
def start (id : Int) (m : List Dir) : Start := (id, m)

/-- A question for a promise: c asks for epoch w and shows its log x of epoch b. -/
structure Ask where
  w : Int
  c : Dir
  b : Int
  x : List Entry
/-- v has promised epoch w to c, who had shown s entries of epoch b. -/
structure Prom where
  w : Int
  c : Dir
  v : Dir
  b : Int
  s : Nat
/-- An answer: v had promised epoch e then, and had n entries of the log of epoch h. -/
structure Ack where
  v : Dir
  e : Int
  h : Int
  n : Nat
/-- A copy: log x of epoch h, from a primary of epoch e. -/
structure Gift where
  e : Int
  h : Int
  x : List Entry
/-- An answer 0 to a client, or any other word that all of log x of epoch e is permanent. -/
structure Done where
  e : Int
  x : List Entry

/-- A group. low is its first possible epoch. line has the log of each epoch. The lists hold everything that was ever sent, so that a message can arrive at any
later time, more than once or never. -/
structure St where
  rep : Dir -> Rep
  line : Int -> Option Line
  asks : List Ask
  proms : List Prom
  acks : List Ack
  gifts : List Gift
  done : List Done
  low : Int

def seat (f : Dir -> Rep) (v : Dir) (r : Rep) : Dir -> Rep := fun x => if x = v then r else f x
def lay (f : Int -> Option Line) (w : Int) (l : Line) : Int -> Option Line := fun x => if x = w then some l else f x

/-- The one at the other end of a connection is directory v, for a list of group g that names want there. -/
def Link (g : Start) (want v : Dir) : Prop :=
  num g.gid /\ num want /\ num v /\ db_replica_rule_speaks_p (AVal.int g.gid) (AVal.int g.gid) (AVal.int want) (AVal.int v) = aTrue

/-- Members q of the list m, each counted once and none of them p itself. For each, somebody v has given an answer that counts for it. -/
structure Count (g : Start) (m : List Dir) (p : Dir) (good : Dir -> Dir -> Prop) (q : List Dir) : Prop where
  nodup : q.Nodup
  sub : forall x, In x q -> In x m
  other : Not (In p q)
  good : forall x, In x q -> exists v, good x v

/-- me is what p says when it is asked whether list m names it. A yes is true. -/
def Me (g : Start) (m : List Dir) (p : Dir) (me : Bool) : Prop := me = true -> exists x, In x m /\ Link g x p

/-- For member x, p has an answer of directory v that it counts now, for i entries or more. Whether v is x is asked again at this moment. The
answer names group id. If that is another one, nothing is known about it: it can say anything. -/
def Said (g : Start) (s : St) (p : Dir) (i : Nat) (x v : Dir) : Prop := exists (f k : Int) (n : Nat) (id : Int), i <= n /\
  (id = g.gid -> In (Ack.mk v f k n) s.acks) /\ num id /\ num f /\ num k /\ num g.gid /\ num x /\ num v /\ db_replica_rule_counts_p
    (db_replica_rule_speaks_p (AVal.int g.gid) (AVal.int id) (AVal.int x) (AVal.int v)) (AVal.int (s.rep p).e) (AVal.int f) (AVal.int k) = aTrue
/-- The same for a promise of v that answers question a. It can have been given to anybody, for any epoch, and in any group. -/
def Voted (g : Start) (s : St) (a : Ask) (x v : Dir) : Prop := exists (w b : Int) (c : Dir) (n : Nat) (id : Int),
  (id = g.gid -> In (Prom.mk w c v b n) s.proms) /\ num id /\ num w /\ num c /\ num a.c /\ num g.gid /\ num x /\ num v /\ db_replica_rule_vote_p
    (db_replica_rule_speaks_p (AVal.int g.gid) (AVal.int id) (AVal.int x) (AVal.int v)) (AVal.int a.c) (AVal.int c) (AVal.int a.w) (AVal.int w) = aTrue

/-- settled-p says to p that the first i entries of its log are permanent: enough members of list m have them. l is the log of its history, and
the length from before the promotion is the one of l. -/
def Settled (g : Start) (m : List Dir) (s : St) (p : Dir) (i : Nat) : Prop :=
  exists q me l, s.line (s.rep p).h = some l /\ num (s.rep p).led /\ num l.pre.length /\ num i /\ num m.length /\
    Count g m p (Said g s p i) q /\ Me g m p me /\ db_replica_rule_settled_p (AVal.int (s.rep p).led) (AVal.int (s.rep p).e) (AVal.int (s.rep p).h)
      (AVal.int l.pre.length) (AVal.int i) (AVal.int q.length) (AVal.int m.length) (aBool me) = aTrue
/-- settled-p has said yes to p in this epoch, whatever it had counted. -/
def Asked (r : Rep) : Prop := exists (b i f m : Int) (me : Bool), num r.led /\ num b /\ num i /\ num f /\ num m /\
  db_replica_rule_settled_p (AVal.int r.led) (AVal.int r.e) (AVal.int r.h) (AVal.int b) (AVal.int i) (AVal.int f) (AVal.int m) (aBool me) = aTrue

/-- v says that it has the first i entries: an answer, or p asks settled-p about them, also when no list names p. So these are on its disk. -/
def note (s : St) (v : Dir) (i : Nat) : St := { s with acks := Ack.mk v (s.rep v).e (s.rep v).h i :: s.acks }
def noteAll (s : St) (v : Dir) : St := note s v (s.rep v).log.length

/-- p stores k behind its log, under the epoch of its log. -/
def store (s : St) (p : Dir) (k : Kind) : St :=
  let x := (s.rep p).log ++ [planned (s.rep p).h k]
  { s with rep := seat s.rep p { s.rep p with log := x }
           line := match s.line (s.rep p).h with
             | some l => lay s.line (s.rep p).h { l with log := x }
             | none => s.line }

/-- What a replica has after a promise of epoch w, and a primary after it has named its log after epoch w. -/
def raised (r : Rep) (w : Int) : Rep := { r with e := w }
def crowned (r : Rep) (w : Int) : Rep := { r with h := w, led := w }

/-- One step of directory v in group g. here is the id of the group that v is in at this moment. What v does by itself it does for that group.
A message of group g for directory want is applied only if the function says so, which gets the answer of speaks-p, asked now. Each
other condition is the shipped function as well, asked with the numbers of that replica. A Bool that nothing here binds can be anything:
the claims hold for each answer of the caller. -/
inductive Step (g : Start) : Int -> Dir -> St -> St -> Prop where
  /-- A fence raises the epoch. That ends every role. -/
  | fence (here : Int) (hh : here = g.gid) (s : St) (v : Dir) (want w : Int) (n1 : num (s.rep v).e) (n2 : num want)
      (q : db_replica_rule_fence_epoch (AVal.int (s.rep v).e) (AVal.int want) = AVal.int w) (ok : Not (w = -1)) :
      Step g here v s { s with rep := seat s.rep v (raised (s.rep v) w) }
  /-- A candidate for epoch want is too far ahead: v comes closer, and promises nothing. -/
  | raise (here : Int) (hh : here = g.gid) (s : St) (v : Dir) (want w : Int) (n1 : num (s.rep v).e) (n2 : num want)
      (q : db_replica_rule_raise_epoch (AVal.int (s.rep v).e) (AVal.int want) = AVal.int w) (up : (s.rep v).e < w) :
      Step g here v s { s with rep := seat s.rep v (raised (s.rep v) w) }
  /-- A candidate has seen epoch m somewhere. It promises itself a new epoch and then asks the others. -/
  | stand (here : Int) (hh : here = g.gid) (s : St) (v : Dir) (m w : Int) (n1 : num (s.rep v).e) (n2 : num m) (n3 : num (m + 1))
      (q : db_replica_rule_next_epoch (AVal.int (s.rep v).e) (AVal.int m) = AVal.int w) (ok : Not (w = -1)) :
      Step g here v s { s with rep := seat s.rep v (raised (s.rep v) w)
                               asks := Ask.mk w v (s.rep v).h (s.rep v).log :: s.asks
                               proms := Prom.mk w v v (s.rep v).h (s.rep v).log.length :: s.proms }
  /-- v promises what a candidate has asked for at any earlier time. -/
  | promise (here : Int) (s : St) (v want : Dir) (k1 : num g.gid) (k2 : num here) (k3 : num want)
      (k4 : num v) (a : Ask) (same : Bool) (ha : In a s.asks) (nl : num (s.rep v).led) (n1 : num (s.rep v).e) (n2 : num (s.rep v).h)
      (n3 : num (s.rep v).n) (n4 : num a.w) (n5 : num a.b) (n6 : num a.x.length)
      (q : db_replica_rule_promise_p (db_replica_rule_speaks_p (AVal.int g.gid) (AVal.int here) (AVal.int want) (AVal.int v)) (AVal.int (s.rep v).e) (AVal.int (s.rep v).h) (AVal.int (s.rep v).n)
        (AVal.int (s.rep v).led) (AVal.int a.w) (AVal.int a.b) (AVal.int a.x.length) (aBool same) = aTrue) :
      Step g here v s { s with rep := seat s.rep v (raised (s.rep v) a.w)
                               proms := Prom.mk a.w a.c v a.b a.x.length :: s.proms }
  /-- One that has asked and has enough promises names its log after its epoch. It counts by the list that holds in its log and by
  the one before. -/
  | lead (here : Int) (hh : here = g.gid) (s : St) (p : Dir) (a : Ask) (q r : List Dir) (me mb pair : Bool) (ha : In a s.asks) (hc : a.c = p) (n1 : num (s.rep p).e)
      (n2 : num (s.rep p).h) (n3 : num (s.rep p).n) (n4 : num a.w) (n5 : num a.b) (n6 : num a.x.length)
      (n7 : num (listOf g.m (s.rep p).log).length) (n8 : num (beforeOf g.m (s.rep p).log).length)
      (hq : Count g (listOf g.m (s.rep p).log) p (Voted g s a) q)
      (hr : Count g (beforeOf g.m (s.rep p).log) p (Voted g s a) r)
      (hm : Me g (listOf g.m (s.rep p).log) p me) (hb : Me g (beforeOf g.m (s.rep p).log) p mb)
      (c : db_replica_rule_lead_code (AVal.int (s.rep p).e) (AVal.int (s.rep p).h) (AVal.int (s.rep p).n) (AVal.int a.w) (AVal.int a.b)
        (AVal.int a.x.length) (db_replica_rule_won_p (AVal.int q.length) (AVal.int (listOf g.m (s.rep p).log).length) (aBool me)
          (aBool (pendingOf (s.rep p).log).isSome) (AVal.int r.length) (AVal.int (beforeOf g.m (s.rep p).log).length) (aBool mb))
        (aBool pair) = AVal.int 2) :
      Step g here p s { s with rep := seat s.rep p (crowned (s.rep p) (s.rep p).e)
                               line := lay s.line (s.rep p).e (Line.mk p (s.rep p).h (s.rep p).log (s.rep p).log) }
  /-- A primary stores a write, or anything else that is no change of the members. -/
  | write (here : Int) (hh : here = g.gid) (s : St) (p : Dir) (x : Nat) (me moving : Bool) (nl : num (s.rep p).led) (n1 : num (s.rep p).e)
      (n2 : num (s.rep p).h) (n3 : num (s.rep p).opened)
      (q : db_replica_rule_store_p (AVal.int (s.rep p).led) (AVal.int (s.rep p).e) (AVal.int (s.rep p).h) (aBool me) (AVal.int (s.rep p).opened)
        (aBool moving) = aTrue) :
      Step g here p s (store s p (.write x))
  /-- It announces that directory x comes or goes. It may even be wrong about who has its log. -/
  | announce (here : Int) (hh : here = g.gid) (s : St) (p x : Dir) (settled add : Bool) (n1 : num (s.rep p).e) (n2 : num (s.rep p).h)
      (hs : settled = true -> Asked (s.rep p))
      (q : db_replica_rule_announce_code (aBool settled) (aBool (pendingOf (s.rep p).log).isSome) (aBool add)
        (aBool ((listOf g.m (s.rep p).log).contains x)) (aBool (decide (x = p))) = AVal.int 1) :
      Step g here p s (store s p (.announce (if add then x :: listOf g.m (s.rep p).log else (listOf g.m (s.rep p).log).erase x)))
  /-- It makes the announced change. -/
  | change (here : Int) (hh : here = g.gid) (s : St) (p : Dir) (k : List Dir) (settled ready quit : Bool)
      (n1 : num (s.rep p).e) (n2 : num (s.rep p).h)
      (hs : settled = true -> Settled g (listOf g.m (s.rep p).log) s p (s.rep p).log.length)
      (hk : pendingOf (s.rep p).log = some k)
      (q : db_replica_rule_change_code (aBool settled) (aBool ready) (aBool quit) = AVal.int 2) :
      Step g here p s (store (noteAll s p) p (.members k))
  /-- Or withdraws the announcement: the list stays as it was. -/
  | withdraw (here : Int) (hh : here = g.gid) (s : St) (p : Dir) (settled ready quit : Bool)
      (n1 : num (s.rep p).e) (n2 : num (s.rep p).h)
      (hs : settled = true -> Settled g (listOf g.m (s.rep p).log) s p (s.rep p).log.length)
      (q : db_replica_rule_change_code (aBool settled) (aBool ready) (aBool quit) = AVal.int 3) :
      Step g here p s (store (noteAll s p) p (.members (listOf g.m (s.rep p).log)))
  /-- Or takes the last change back, by the word of a majority of either list. -/
  | undo (here : Int) (hh : here = g.gid) (s : St) (p : Dir) (m : List Dir) (settled : Bool) (n1 : num (s.rep p).e) (n2 : num (s.rep p).h)
      (hm : m = listOf g.m (s.rep p).log \/ m = beforeOf g.m (s.rep p).log) (hs : settled = true -> Settled g m s p (s.rep p).log.length)
      (q : db_replica_rule_undo_p (aBool settled) (aBool (pendingOf (s.rep p).log).isSome) = aTrue) :
      Step g here p s (store (noteAll s p) p (.members (beforeOf g.m (s.rep p).log)))
  /-- v stores entry i + 1 of epoch f, which its primary can have sent at any earlier time. -/
  | take (here : Int) (s : St) (v want : Dir) (k1 : num g.gid) (k2 : num here) (k3 : num want)
      (k4 : num v) (f op : Int) (l : Line) (i : Nat) (a : Entry) (hl : s.line f = some l) (ha : l.log[i]? = some a)
      (no : Not (op = 0)) (nl : num (s.rep v).led) (n1 : num (s.rep v).e) (n2 : num (s.rep v).h) (n3 : num (s.rep v).n) (n4 : num f)
      (n5 : num ((i : Int) + 1)) (n6 : num a.disk) (n7 : num op)
      (q : db_replica_rule_take_code (db_replica_rule_speaks_p (AVal.int g.gid) (AVal.int here) (AVal.int want) (AVal.int v)) (AVal.int (s.rep v).e) (AVal.int (s.rep v).h) (AVal.int (s.rep v).n)
        (AVal.int (s.rep v).led) (AVal.int f) (AVal.int ((i : Int) + 1)) (AVal.int a.disk) (AVal.int op) = AVal.int 1) :
      Step g here v s { s with rep := seat s.rep v { s.rep v with log := (s.rep v).log ++ [a] } }
  /-- v takes epoch f as its history. The frame says what log that primary had before: how long, and of which epoch. -/
  | rename (here : Int) (s : St) (v want : Dir) (k1 : num g.gid) (k2 : num here) (k3 : num want)
      (k4 : num v) (f : Int) (l : Line) (hl : s.line f = some l) (nl : num (s.rep v).led) (n1 : num (s.rep v).e) (n2 : num (s.rep v).h)
      (n3 : num (s.rep v).n) (n4 : num f) (n5 : num l.pre.length) (n6 : num l.base)
      (q : db_replica_rule_take_code (db_replica_rule_speaks_p (AVal.int g.gid) (AVal.int here) (AVal.int want) (AVal.int v)) (AVal.int (s.rep v).e) (AVal.int (s.rep v).h) (AVal.int (s.rep v).n)
        (AVal.int (s.rep v).led) (AVal.int f) (AVal.int l.pre.length) (AVal.int l.base) (AVal.int 0) = AVal.int 2) :
      Step g here v s { s with rep := seat s.rep v { s.rep v with h := f } }
  /-- v says what it has, or a part of it, at any time. -/
  | answer (here : Int) (hh : here = g.gid) (s : St) (v : Dir) (i : Nat) (hi : i <= (s.rep v).log.length) : Step g here v s (note s v i)
  /-- p tells somebody that the first i entries of its log are permanent. -/
  | acknowledge (here : Int) (hh : here = g.gid) (s : St) (p : Dir) (i : Nat) (n1 : num (s.rep p).e)
      (n2 : num (s.rep p).h) (i2 : i <= (s.rep p).log.length)
      (hs : Settled g (listOf g.m ((s.rep p).log.take i)) s p i) :
      Step g here p s { note s p i with rep := seat s.rep p { s.rep p with opened := (s.rep p).e }
                                        done := Done.mk (s.rep p).e ((s.rep p).log.take i) :: s.done }
  /-- p gives its data to somebody of whom it believes that it has the numbers fe, fh and fn. -/
  | give (here : Int) (hh : here = g.gid) (s : St) (p : Dir) (fe fh fn : Int) (n1 : num (s.rep p).e) (n2 : num (s.rep p).h) (n3 : num (s.rep p).n)
      (n4 : num fe) (n5 : num fh) (n6 : num fn)
      (q : db_replica_rule_give_p (AVal.int (s.rep p).e) (AVal.int (s.rep p).h) (AVal.int (s.rep p).n) (AVal.int fe)
        (AVal.int fh) (AVal.int fn) = aTrue) :
      Step g here p s { s with gifts := Gift.mk (s.rep p).e (s.rep p).h (s.rep p).log :: s.gifts }
  /-- A copy that was given at any earlier time replaces the log of v, together with its history and its epoch, also on the disk. -/
  | install (here : Int) (s : St) (v want : Dir) (k1 : num g.gid) (k2 : num here) (k3 : num want)
      (k4 : num v) (c : Gift) (hc : In c s.gifts) (nl : num (s.rep v).led) (n1 : num (s.rep v).e) (n2 : num (s.rep v).h)
      (n3 : num (s.rep v).n) (n4 : num c.e) (n5 : num c.h) (n6 : num c.x.length)
      (q : db_replica_rule_install_p (db_replica_rule_speaks_p (AVal.int g.gid) (AVal.int here) (AVal.int want) (AVal.int v)) (AVal.int (s.rep v).e) (AVal.int (s.rep v).h) (AVal.int (s.rep v).n)
        (AVal.int (s.rep v).led) (AVal.int c.e) (AVal.int c.h) (AVal.int c.x.length) = aTrue) :
      Step g here v s { s with rep := seat s.rep v { s.rep v with e := c.e, h := c.h, log := c.x } }
  /-- The process of v ends. It can go on later with what it has stored, or never, when its disk is lost. -/
  | crash (here : Int) (hh : here = g.gid) (s : St) (v : Dir) : Step g here v s { s with rep := seat s.rep v { s.rep v with led := -1, opened := -1 } }
  /-- The power fails, and only the first j entries were on the disk of v. They are all for which v has answered or has counted itself since it
  has this history, and all from before the history, whether it has led, followed or taken a copy. The others can have been sent already. -/
  | lose (here : Int) (hh : here = g.gid) (s : St) (v : Dir) (j : Nat) (ha : forall a, In a s.acks -> a.v = v -> a.h = (s.rep v).h -> a.n <= j)
      (hp : forall l, s.line (s.rep v).h = some l -> l.pre.length <= j) :
      Step g here v s { s with rep := seat s.rep v { s.rep v with log := (s.rep v).log.take j, led := -1, opened := -1 } }

/-- A new group: nobody has promised or stored anything. -/
def fresh : St where
  rep := fun _ => blank
  line := fun _ => none
  asks := []
  proms := []
  acks := []
  gifts := []
  done := []
  low := 1

/-- The group that a survivor c founds: it has elected itself for epoch w, has stored its old data x there and leads. -/
def founded (c : Dir) (w : Int) (x : List Entry) : St where
  rep := seat (fun _ => blank) c (Rep.mk w w x w (-1))
  line := lay (fun _ => none) w (Line.mk c (-1) [] x)
  asks := [Ask.mk w c (-1) []]
  proms := [Prom.mk w c c (-1) 0]
  acks := [Ack.mk c w w x.length]
  gifts := []
  done := [Done.mk w x]
  low := w
/-- Its old entries count as entries of the new epoch, but on the disk they keep the epochs that they had. -/
def begun (w : Int) (x : List Entry) : List Entry := x.map (fun a => Entry.mk w a.kind a.disk)

/-- How a group begins, and what it can be after n steps and after any number of them. -/
def First (g : Start) (s : St) : Prop := s = fresh \/ exists c w x, g.m = [c] /\ 1 <= w /\ s = founded c w (begun w x) /\
  forall a : Entry, In a x -> a.disk < w /\ exists n, a.kind = .write n
def Steps (g : Start) : Nat -> St -> Prop
  | 0, s => First g s
  | n + 1, s => exists r v, Steps g n r /\ Step g g.gid v r s
def Reach (g : Start) (s : St) : Prop := exists n, Steps g n s

/-! ### All groups together -/

/-- Survivor c has left group old and has founded group new in epoch w. -/
structure Heir where
  old : Start
  new : Start
  c : Dir
  w : Int

/-- sent has every start that anybody ever sent, at the start that a directory has stored, grp what was done in a group. -/
structure World where
  sent : List Start
  at' : Dir -> Option Start
  grp : Start -> St
  heirs : List Heir

def put {a b : Type} [DecidableEq a] (f : a -> b) (x : a) (y : b) : a -> b := fun z => if z = x then y else f z

/-- What directory v has stored: its state in the group that it is in. -/
def World.now (w : World) (v : Dir) : Rep := match w.at' v with | none => blank | some g => (w.grp g).rep v
def World.idAt (w : World) (v : Dir) : Int := match w.at' v with | none => 0 | some g => g.gid
def none_yet : World := World.mk [] (fun _ => none) (fun _ => fresh) []

/-- What is there after directory v, which is in group a, has taken a step for group g that has led to t: what was said is said in g,
and what v has stored is its state in a, whatever group the step was for. -/
def moved (w : World) (v : Dir) (g a : Start) (t : St) : Start -> St :=
  let f := put w.grp g { t with rep := seat t.rep v ((w.grp g).rep v) }
  put f a { f a with rep := seat (f a).rep v (t.rep v) }
/-- Group g as directory v meets it: with what v has stored now. -/
def met (w : World) (v : Dir) (g a : Start) : St := { w.grp g with rep := seat (w.grp g).rep v ((w.grp a).rep v) }

inductive Move : World -> World -> Prop where
  /-- Anybody sends the start of a group, with any list. -/
  | send (w : World) (g : Start) : Move w { w with sent := g :: w.sent }
  /-- Directory v stores a start that has come. It was no primary, because every primary has an epoch. -/
  | start (w : World) (v : Dir) (g : Start) (hg : In g w.sent) (n1 : num (w.now v).e) (n2 : num (w.now v).h) (n3 : num (w.now v).n)
      (q : db_replica_rule_start_code (AVal.int (w.now v).e) (AVal.int (w.now v).h) (AVal.int (w.now v).n)
        (aBool (decide (w.idAt v = g.gid))) (aBool (decide (w.at' v = some g))) = AVal.int 2) :
      Move w { w with at' := put w.at' v (some g)
                      grp := put w.grp g { w.grp g with rep := seat (w.grp g).rep v { (w.grp g).rep v with led := -1, opened := -1 } } }
  /-- Directory v is in group a, and does something for group g: for its own one, or because a message of g has arrived. -/
  | act (w : World) (v : Dir) (g a : Start) (s : St) (ha : w.at' v = some a) (hg : In g w.sent) (n1 : num g.gid) (n2 : num a.gid)
      (h : Step g a.gid v (met w v g a) s) : Move w { w with grp := moved w v g a s }
  /-- An operator says that the other one of a pair is gone for good. Nothing here says that he is right. The survivor c goes on in
  a new group k, all at once. -/
  | alone (w : World) (c : Dir) (g k : Start) (f : Int) (me other : Bool) (ha : w.at' c = some g) (hk : Not (In k w.sent)) (one : k.m = [c])
      (hm : Me g (listOf g.m (w.now c).log) c me) (n1 : num (w.now c).e) (n2 : num g.m.length) (n3 : num (changesOf (w.now c).log))
      (n4 : num (w.now c).h) (n5 : num (w.now c).n)
      (q : db_replica_rule_alone_p (AVal.int (w.now c).e) (AVal.int (w.now c).h) (AVal.int (w.now c).n) (db_replica_rule_pair_p (aBool me) (AVal.int g.m.length)
        (AVal.int (changesOf (w.now c).log)) (aBool (pendingOf (w.now c).log).isSome)) (aBool other) = aTrue)
      (r : db_replica_rule_fence_epoch (AVal.int (w.now c).e) (AVal.int 0) = AVal.int f) :
      Move w { sent := k :: w.sent, at' := put w.at' c (some k), grp := put w.grp k (founded c f (begun f (w.now c).log))
               heirs := Heir.mk g k c f :: w.heirs }

def Moves : Nat -> World -> Prop
  | 0, w => w = none_yet
  | n + 1, w => exists r, Moves n r /\ Move r w
/-- Everything that any number of directories can come to, in any number of groups. -/
def Happens (w : World) : Prop := exists n, Moves n w
/-- No two different starts have the same id. Who makes one draws it at random from 2^59 numbers. -/
def Unique (w : World) : Prop := forall a b, In a w.sent -> In b w.sent -> a.gid = b.gid -> a = b

/-! ### Runs that Lean can carry out -/

/-- A step by name. Members that are counted come with the directory that has answered at their port. lead counts q by the list
that holds and r by the one before, undo by the one before when old is true. -/
inductive Act where
  | fence (v : Dir) (w : Int)
  | raise (v : Dir) (w : Int)
  | stand (v : Dir) (w : Int)
  | promise (v : Dir) (i : Nat)
  | lead (p : Dir) (i : Nat) (q r : List (Prod Dir Dir)) (me mb : Bool)
  | write (p : Dir) (x : Nat)
  | announce (p x : Dir) (add : Bool)
  | change (p : Dir) (q : List (Prod Dir Dir)) (me : Bool)
  | withdraw (p : Dir) (q : List (Prod Dir Dir)) (me : Bool)
  | undo (p : Dir) (old : Bool) (q : List (Prod Dir Dir)) (me : Bool)
  | take (v : Dir) (f : Int)
  | rename (v : Dir) (f : Int)
  | answer (v : Dir)
  | acknowledge (p : Dir) (q : List (Prod Dir Dir)) (me : Bool)
  | confirm (p : Dir) (i : Nat) (q : List (Prod Dir Dir)) (me : Bool)
  | give (p : Dir)
  | install (v : Dir) (i : Nat)
  | crash (v : Dir)
  | lose (v : Dir) (j : Nat)

def actor : Act -> Dir
  | .fence v _ | .raise v _ | .stand v _ | .promise v _ | .lead v _ _ _ _ _ | .write v _ | .announce v _ _ | .change v _ _ | .withdraw v _ _
  | .undo v _ _ _ | .take v _ | .rename v _ | .answer v | .acknowledge v _ _ | .confirm v _ _ _ | .give v | .install v _ | .crash v | .lose v _ => v

def small (x : Int) : Bool := decide (-1 <= x) && decide (x < 576460752303423488)
/-- An answer of a function that is a number, and one that is true. -/
def says (a : AVal) (n : Int) : Bool := decide (a = AVal.int n)
def yes (a : AVal) : Bool := decide (a = aTrue)
def isLead (r : Rep) : Bool := decide (r.led = r.e)
def linked (g : Start) (x v : Dir) : Bool :=
  small g.gid && small x && small v && yes (db_replica_rule_speaks_p (AVal.int g.gid) (AVal.int g.gid) (AVal.int x) (AVal.int v))
def counts (g : Start) (m : List Dir) (p : Dir) (good : Dir -> Dir -> Bool) (q : List (Prod Dir Dir)) (me : Bool) : Bool :=
  decide (q.map Prod.fst).Nodup && q.all (fun x => m.contains x.1 && good x.1 x.2) && !((q.map Prod.fst).contains p) &&
    (!me || (m.contains p && linked g p p))
/-- speaks-p for directory v at the place of x, in a group that is here now. -/
def asked (g : Start) (here : Int) (x v : Dir) : AVal := db_replica_rule_speaks_p (AVal.int g.gid) (AVal.int here) (AVal.int x) (AVal.int v)
def settles (g : Start) (m : List Dir) (s : St) (p : Dir) (i : Nat) (q : List (Prod Dir Dir)) (me : Bool) : Bool :=
  match s.line (s.rep p).h with
  | none => false
  | some l => counts g m p (fun x v => s.acks.any (fun a => decide (a.v = v) && decide (i <= a.n) && small a.e && small a.h && small g.gid && small x && small v &&
      yes (db_replica_rule_counts_p (asked g g.gid x v) (AVal.int (s.rep p).e) (AVal.int a.e) (AVal.int a.h)))) q me && small m.length &&
    small (s.rep p).led && small l.pre.length && small i && yes (db_replica_rule_settled_p (AVal.int (s.rep p).led) (AVal.int (s.rep p).e)
      (AVal.int (s.rep p).h) (AVal.int l.pre.length) (AVal.int i) (AVal.int q.length) (AVal.int m.length) (aBool me))
/-- p acknowledges the first i entries of its log. -/
def confirmed (g : Start) (s : St) (p : Dir) (i : Nat) (q : List (Prod Dir Dir)) (me : Bool) : Option St :=
    if small (s.rep p).e && small (s.rep p).h && decide (i <= (s.rep p).log.length) && settles g (listOf g.m ((s.rep p).log.take i)) s p i q me
    then some { note s p i with rep := seat s.rep p { s.rep p with opened := (s.rep p).e }
                                done := Done.mk (s.rep p).e ((s.rep p).log.take i) :: s.done } else none
/-- p has numbers in the range. -/
def inside (s : St) (p : Dir) : Bool := small (s.rep p).led && small (s.rep p).e && small (s.rep p).h
/-- settled-p says yes to p for a group of nobody else, so it says only whether p leads. -/
def leading (s : St) (p : Dir) : AVal := db_replica_rule_settled_p (AVal.int (s.rep p).led) (AVal.int (s.rep p).e) (AVal.int (s.rep p).h) (AVal.int 0) (AVal.int 0)
  (AVal.int 0) (AVal.int 1) (aBool true)

/-- The log from before that history is among the first j entries. -/
def before (l : Option Line) (j : Nat) : Bool := match l with | none => true | some l => decide (l.pre.length <= j)

/-- The state after a step, or none when a function refuses it. -/
def perform (g : Start) (here : Int) (s : St) : Act -> Option St
  | .fence v w =>
    if decide (here = g.gid) && small (s.rep v).e && small w && says (db_replica_rule_fence_epoch (AVal.int (s.rep v).e) (AVal.int w)) w && !(decide (w = -1))
    then some { s with rep := seat s.rep v (raised (s.rep v) w) } else none
  | .raise v w =>
    match db_replica_rule_raise_epoch (AVal.int (s.rep v).e) (AVal.int w) with
    | .int r => if decide (here = g.gid) && small (s.rep v).e && small w && decide ((s.rep v).e < r)
      then some { s with rep := seat s.rep v (raised (s.rep v) r) } else none
    | _ => none
  | .stand v w =>
    if decide (here = g.gid) && small (s.rep v).e && small (w - 1) && small w && says (db_replica_rule_next_epoch (AVal.int (s.rep v).e) (AVal.int (w - 1))) w &&
      !(decide (w = -1))
    then some { s with rep := seat s.rep v (raised (s.rep v) w)
                       asks := Ask.mk w v (s.rep v).h (s.rep v).log :: s.asks
                       proms := Prom.mk w v v (s.rep v).h (s.rep v).log.length :: s.proms } else none
  | .promise v i =>
    match s.asks[i]? with
    | none => none
    | some a =>
      if small g.gid && small here && small v && small (s.rep v).led && small (s.rep v).e && small (s.rep v).h && small (s.rep v).n && small a.w && small a.b && small a.x.length &&
        yes (db_replica_rule_promise_p (asked g here v v) (AVal.int (s.rep v).e) (AVal.int (s.rep v).h) (AVal.int (s.rep v).n)
          (AVal.int (s.rep v).led) (AVal.int a.w) (AVal.int a.b) (AVal.int a.x.length) (aBool false))
      then some { s with rep := seat s.rep v (raised (s.rep v) a.w)
                         proms := Prom.mk a.w a.c v a.b a.x.length :: s.proms } else none
  | .lead p i q r me mb =>
    match s.asks[i]? with
    | none => none
    | some a =>
      let good := fun (x v : Dir) => s.proms.any (fun z => decide (z.v = v) && small z.w && small z.c && small a.c && small g.gid && small x && small v &&
        yes (db_replica_rule_vote_p (asked g g.gid x v) (AVal.int a.c) (AVal.int z.c) (AVal.int a.w) (AVal.int z.w)))
      let m := listOf g.m (s.rep p).log
      let b := beforeOf g.m (s.rep p).log
      if decide (here = g.gid) && decide (a.c = p) && small (s.rep p).e && small (s.rep p).h && small (s.rep p).n && small a.w && small a.b && small a.x.length &&
        small m.length && small b.length && counts g m p good q me && counts g b p good r mb &&
        says (db_replica_rule_lead_code (AVal.int (s.rep p).e) (AVal.int (s.rep p).h) (AVal.int (s.rep p).n) (AVal.int a.w) (AVal.int a.b)
          (AVal.int a.x.length) (db_replica_rule_won_p (AVal.int q.length) (AVal.int m.length) (aBool me)
            (aBool (pendingOf (s.rep p).log).isSome) (AVal.int r.length) (AVal.int b.length) (aBool mb)) (aBool false)) 2
      then some { s with rep := seat s.rep p (crowned (s.rep p) (s.rep p).e)
                         line := lay s.line (s.rep p).e (Line.mk p (s.rep p).h (s.rep p).log (s.rep p).log) } else none
  | .write p x =>
    if decide (here = g.gid) && inside s p && small (s.rep p).opened && yes (db_replica_rule_store_p (AVal.int (s.rep p).led) (AVal.int (s.rep p).e)
        (AVal.int (s.rep p).h) (aBool true) (AVal.int (s.rep p).opened) (aBool false))
    then some (store s p (.write x)) else none
  | .announce p x add =>
    if decide (here = g.gid) && inside s p && says (db_replica_rule_announce_code (aBool (yes (leading s p))) (aBool (pendingOf (s.rep p).log).isSome) (aBool add)
        (aBool ((listOf g.m (s.rep p).log).contains x)) (aBool (decide (x = p)))) 1
    then some (store s p (.announce (if add then x :: listOf g.m (s.rep p).log else (listOf g.m (s.rep p).log).erase x))) else none
  | .change p q me =>
    match h : pendingOf (s.rep p).log with
    | none => none
    | some k =>
      if decide (here = g.gid) && inside s p && says (db_replica_rule_change_code (aBool (settles g (listOf g.m (s.rep p).log) s p (s.rep p).log.length q me))
          (aBool true) (aBool false)) 2
      then some (store (noteAll s p) p (.members k)) else none
  | .withdraw p q me =>
    if decide (here = g.gid) && inside s p && says (db_replica_rule_change_code (aBool (settles g (listOf g.m (s.rep p).log) s p (s.rep p).log.length q me))
        (aBool false) (aBool true)) 3
    then some (store (noteAll s p) p (.members (listOf g.m (s.rep p).log))) else none
  | .undo p old q me =>
    let m := cond old (beforeOf g.m (s.rep p).log) (listOf g.m (s.rep p).log)
    if decide (here = g.gid) && inside s p && yes (db_replica_rule_undo_p (aBool (settles g m s p (s.rep p).log.length q me)) (aBool (pendingOf (s.rep p).log).isSome))
    then some (store (noteAll s p) p (.members (beforeOf g.m (s.rep p).log))) else none
  | .take v f =>
    match s.line f with
    | none => none
    | some l => match l.log[(s.rep v).log.length]? with
      | none => none
      | some a =>
        if small g.gid && small here && small v && small (s.rep v).led && small (s.rep v).e && small (s.rep v).h && small (s.rep v).n && small f && small (((s.rep v).log.length : Int) + 1) &&
          small a.disk && says (db_replica_rule_take_code (asked g here v v) (AVal.int (s.rep v).e) (AVal.int (s.rep v).h) (AVal.int (s.rep v).n)
            (AVal.int (s.rep v).led) (AVal.int f) (AVal.int (((s.rep v).log.length : Int) + 1)) (AVal.int a.disk) (AVal.int 1)) 1
        then some { s with rep := seat s.rep v { s.rep v with log := (s.rep v).log ++ [a] } } else none
  | .rename v f =>
    match s.line f with
    | none => none
    | some l =>
      if small g.gid && small here && small v && small (s.rep v).led && small (s.rep v).e && small (s.rep v).h && small (s.rep v).n && small f && small l.pre.length && small l.base &&
        says (db_replica_rule_take_code (asked g here v v) (AVal.int (s.rep v).e) (AVal.int (s.rep v).h) (AVal.int (s.rep v).n)
          (AVal.int (s.rep v).led) (AVal.int f) (AVal.int l.pre.length) (AVal.int l.base) (AVal.int 0)) 2
      then some { s with rep := seat s.rep v { s.rep v with h := f } } else none
  | .answer v => if decide (here = g.gid) then some (noteAll s v) else none
  | .acknowledge p q me => if Not (here = g.gid) then none else confirmed g s p (s.rep p).log.length q me
  | .confirm p i q me => if Not (here = g.gid) then none else confirmed g s p i q me
  | .give p =>
    if decide (here = g.gid) && small (s.rep p).e && small (s.rep p).h && small (s.rep p).n &&
      yes (db_replica_rule_give_p (AVal.int (s.rep p).e) (AVal.int (s.rep p).h) (AVal.int (s.rep p).n) (AVal.int 0)
        (AVal.int (-1)) (AVal.int 0))
    then some { s with gifts := Gift.mk (s.rep p).e (s.rep p).h (s.rep p).log :: s.gifts } else none
  | .install v i =>
    match s.gifts[i]? with
    | none => none
    | some c =>
      if small g.gid && small here && small v && small (s.rep v).led && small (s.rep v).e && small (s.rep v).h && small (s.rep v).n && small c.e && small c.h && small c.x.length &&
        yes (db_replica_rule_install_p (asked g here v v) (AVal.int (s.rep v).e) (AVal.int (s.rep v).h) (AVal.int (s.rep v).n)
          (AVal.int (s.rep v).led) (AVal.int c.e) (AVal.int c.h) (AVal.int c.x.length))
      then some { s with rep := seat s.rep v { s.rep v with e := c.e, h := c.h, log := c.x } } else none
  | .crash v => if decide (here = g.gid) then some { s with rep := seat s.rep v { s.rep v with led := -1, opened := -1 } } else none
  | .lose v j =>
    if decide (here = g.gid) && s.acks.all (fun a => !(decide (a.v = v)) || !(decide (a.h = (s.rep v).h)) || decide (a.n <= j)) && before (s.line (s.rep v).h) j
    then some { s with rep := seat s.rep v { s.rep v with log := (s.rep v).log.take j, led := -1, opened := -1 } } else none

/-- The end of a run, or none when some function refuses a step. -/
def after (g : Start) (s : St) : List Act -> Option St
  | [] => some s
  | a :: l => match perform g g.gid s a with | none => none | some t => after g t l

/-- A move by name: a start is sent to v, v does something in a group, or c goes on alone. -/
inductive Deed where
  | start (v : Dir) (g : Start)
  | act (g : Start) (a : Act)
  | alone (c : Dir) (k : Start) (me other : Bool)

def doing (w : World) : Deed -> Option World
  | .start v g =>
    if small (w.now v).e && small (w.now v).h && small (w.now v).n && says (db_replica_rule_start_code (AVal.int (w.now v).e)
        (AVal.int (w.now v).h) (AVal.int (w.now v).n) (aBool (decide (w.idAt v = g.gid))) (aBool (decide (w.at' v = some g)))) 2
    then some { w with sent := g :: w.sent, at' := put w.at' v (some g)
                       grp := put w.grp g { w.grp g with rep := seat (w.grp g).rep v { (w.grp g).rep v with led := -1, opened := -1 } } }
    else none
  | .act g x =>
    match w.at' (actor x) with
    | none => none
    | some a =>
      if w.sent.contains g && small g.gid && small a.gid
      then match perform g a.gid (met w (actor x) g a) x with | none => none | some s => some { w with grp := moved w (actor x) g a s } else none
  | .alone c k me other =>
    match w.at' c with
    | none => none
    | some g =>
      let f := (w.now c).e + 1
      if !(w.sent.contains k) && decide (k.m = [c]) && (!me || ((listOf g.m (w.now c).log).contains c && linked g c c)) && small (w.now c).e &&
        small g.m.length && small (changesOf (w.now c).log) && small (w.now c).h && small (w.now c).n &&
        yes (db_replica_rule_alone_p (AVal.int (w.now c).e) (AVal.int (w.now c).h) (AVal.int (w.now c).n) (db_replica_rule_pair_p (aBool me) (AVal.int g.m.length)
          (AVal.int (changesOf (w.now c).log)) (aBool (pendingOf (w.now c).log).isSome)) (aBool other)) &&
        says (db_replica_rule_fence_epoch (AVal.int (w.now c).e) (AVal.int 0)) f
      then some { sent := k :: w.sent, at' := put w.at' c (some k), grp := put w.grp k (founded c f (begun f (w.now c).log))
                  heirs := Heir.mk g k c f :: w.heirs } else none
def deeds (w : World) : List Deed -> Option World
  | [] => some w
  | d :: l => match doing w d with | none => none | some t => deeds t l

/-- The numbers of the writes in a log. -/
def writesIn (l : List Kind) : List Nat := l.foldr (fun k c => match k with | .write n => n :: c | _ => c) []
def writesOf (l : List Entry) : List Nat := writesIn (l.map Entry.kind)

/-- Three replicas elect 1 and store a write. Replica 3 loses its disk. It is removed, and its new directory 4 is added and gets
the data. The primary dies. Replica 2 is elected with the promise of 4 and stores two more writes, of which 4 gets one. -/
def story : List Act :=
  [.stand 1 1, .promise 2 0, .promise 3 0, .lead 1 0 [(2, 2), (3, 3)] [] true false, .rename 2 1, .rename 3 1, .answer 2, .answer 3,
   .acknowledge 1 [(2, 2), (3, 3)] true, .write 1 7, .take 2 1, .answer 2, .acknowledge 1 [(2, 2)] true,
   .announce 1 3 false, .take 2 1, .answer 2, .change 1 [(2, 2)] true, .take 2 1, .answer 2, .acknowledge 1 [(2, 2)] true,
   .announce 1 4 true, .take 2 1, .answer 2, .give 1, .install 4 0, .answer 4, .change 1 [(2, 2)] true,
   .take 2 1, .take 4 1, .answer 4, .crash 1, .stand 2 2, .promise 4 0, .lead 2 0 [(4, 4)] [] true false,
   .rename 4 2, .answer 4, .acknowledge 2 [(4, 4)] true, .write 2 8, .write 2 9, .take 4 2, .answer 4,
   .confirm 2 6 [(4, 4)] true]

/-- One replica with a write adds a second one, which loses its disk before it has the new list. The first one restarts, is elected by
the list from before, takes the change back and stores another write. -/
def addStory : List Act :=
  [.stand 1 1, .lead 1 0 [] [] true false, .acknowledge 1 [] true, .write 1 7, .acknowledge 1 [] true, .announce 1 2 true, .give 1,
   .install 2 0, .answer 2, .change 1 [] true, .crash 1, .stand 1 2, .lead 1 0 [] [] false true, .undo 1 true [] true,
   .acknowledge 1 [] true, .write 1 8, .acknowledge 1 [] true]

/-- Three replicas remove 2. When all have the new list, 3 loses its disk. 1 and 2 take the change back and store a write. -/
def removeStory : List Act :=
  [.stand 1 1, .promise 2 0, .promise 3 0, .lead 1 0 [(2, 2), (3, 3)] [] true false, .rename 2 1, .rename 3 1, .answer 2, .answer 3,
   .acknowledge 1 [(2, 2), (3, 3)] true, .announce 1 2 false, .take 2 1, .take 3 1, .answer 2, .answer 3, .change 1 [(2, 2), (3, 3)] true,
   .take 2 1, .answer 2, .undo 1 true [(2, 2)] true, .take 2 1, .answer 2, .acknowledge 1 [(2, 2)] true, .write 1 7, .take 2 1, .answer 2,
   .acknowledge 1 [(2, 2)] true]

/-- The power fails everywhere. Primary 1 has sent write 8 before it was on its own disk, 2 and 3 have taken it and haven't answered yet. 1 and 2
lose it, 3 doesn't. 2 is elected by 1 and stores another write at the same place, and 3 has to take a copy. -/
def powerStory : List Act :=
  [.stand 1 1, .promise 2 0, .promise 3 0, .lead 1 0 [(2, 2), (3, 3)] [] true false, .rename 2 1, .rename 3 1, .answer 2, .answer 3,
   .acknowledge 1 [(2, 2), (3, 3)] true, .write 1 7, .take 2 1, .take 3 1, .answer 2, .acknowledge 1 [(2, 2)] true,
   .write 1 8, .take 2 1, .take 3 1, .lose 1 1, .lose 2 1, .crash 3, .stand 2 2, .promise 1 0, .lead 2 0 [(1, 1)] [] true false, .rename 1 2, .answer 1,
   .acknowledge 2 [(1, 1)] true, .write 2 9, .give 2, .install 3 0, .answer 3, .acknowledge 2 [(3, 3)] true]

/-- Two replicas. The primary loses its disk after a write. The other one goes on alone in a new group, adds a new directory and
stores another write. -/
def pairStory : List Deed :=
  let g := start 5 [1, 2]
  let k := start 6 [2]
  [.start 1 g, .start 2 g, .act g (.stand 1 1), .act g (.promise 2 0), .act g (.lead 1 0 [(2, 2)] [] true false), .act g (.rename 2 1),
   .act g (.answer 2), .act g (.acknowledge 1 [(2, 2)] true), .act g (.write 1 7), .act g (.take 2 1), .act g (.answer 2),
   .act g (.acknowledge 1 [(2, 2)] true), .alone 2 k true false, .act k (.acknowledge 2 [] true), .act k (.announce 2 3 true), .act k (.give 2), .start 3 k, .act k (.install 3 0), .act k (.answer 3),
   .act k (.change 2 [] true), .act k (.take 3 2), .act k (.answer 3), .act k (.acknowledge 2 [(3, 3)] true), .act k (.write 2 8),
   .act k (.take 3 2), .act k (.answer 3), .act k (.acknowledge 2 [(3, 3)] true)]

-- BEGIN SUPPORT
/-! ### Each run is made of real steps. Nothing here depends on what the functions answer. -/

private theorem small_num {x : Int} (h : small x = true) : num x := by
  simp only [small, Bool.and_eq_true, decide_eq_true_eq] at h; exact h
private theorem is_lead {r : Rep} (h : isLead r = true) : r.leads := of_decide_eq_true (p := r.led = r.e) h
private theorem linked_link {g : Start} {x v : Dir} (h : linked g x v = true) : Link g x v := by
  simp only [linked, yes, Bool.and_eq_true, decide_eq_true_eq] at h
  exact .intro (small_num h.1.1.1) (.intro (small_num h.1.1.2) (.intro (small_num h.1.2) h.2))

private theorem counts_count {g : Start} {m : List Dir} {p : Dir} {good : Dir -> Dir -> Bool} {q : List (Prod Dir Dir)} {me : Bool}
    {P : Dir -> Dir -> Prop} (h : counts g m p good q me = true) (hg : forall x v, good x v = true -> P x v) :
    Count g m p P (q.map Prod.fst) /\ Me g m p me := by
  simp only [counts, Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true', List.all_eq_true, decide_eq_true_eq] at h
  refine .intro (Count.mk h.1.1.1 ?_ ?_ ?_) ?_
  . intro x hx; have (.intro y hy) := List.mem_map.1 hx
    rw [<- hy.2]; exact List.contains_iff_mem.1 (h.1.1.2 y hy.1).1
  . intro hp; rw [List.contains_iff_mem.2 hp] at h; exact absurd h.1.2 (by decide)
  . intro x hx; have (.intro y hy) := List.mem_map.1 hx
    rw [<- hy.2]; exact .intro y.2 (hg y.1 y.2 (h.1.1.2 y hy.1).2)
  . intro hm; rw [hm] at h
    rcases h.2 with (a | a)
    . exact absurd a (by decide)
    . exact .intro p (.intro (List.contains_iff_mem.1 a.1) (linked_link a.2))

private theorem settles_settled {g : Start} {m : List Dir} {s : St} {p : Dir} {i : Nat} {q : List (Prod Dir Dir)} {me : Bool}
    (h : settles g m s p i q me = true) : Settled g m s p i := by
  unfold settles at h; split at h; { exact absurd h (by decide) }
  rename_i l hl
  simp only [yes, Bool.and_eq_true, decide_eq_true_eq] at h
  have (.intro (.intro (.intro (.intro (.intro k1 k2) k3) k4) k5) k6) := h
  have c := counts_count (P := Said g s p i) k1 (by
    intro x v hv
    have (.intro a ha) := List.any_eq_true.1 hv
    simp only [Bool.and_eq_true, decide_eq_true_eq] at ha
    have (.intro ha0 (.intro (.intro (.intro (.intro (.intro (.intro (.intro h1 h2) h3) h4) h6) h7) h8) h5)) := ha
    exact .intro a.e (.intro a.h (.intro a.n (.intro g.gid (.intro h2 (.intro (fun _ => by rw [<- h1]; exact ha0) (.intro (small_num h6) (.intro (small_num h3) (.intro (small_num h4)
      (.intro (small_num h6) (.intro (small_num h7) (.intro (small_num h8) h5))))))))))))
  exact .intro _ (.intro me (.intro l (.intro hl (.intro (small_num k3) (.intro (small_num k4) (.intro (small_num k5) (.intro (small_num k2) (.intro c.1 (.intro c.2
    (by rw [List.length_map]; exact k6))))))))))

private theorem inside_is {s : St} {p : Dir} (h : inside s p = true) : num (s.rep p).led /\ num (s.rep p).e /\ num (s.rep p).h := by
  simp only [inside, Bool.and_eq_true] at h; exact .intro (small_num h.1.1) (.intro (small_num h.1.2) (small_num h.2))

private theorem confirmed_step {g : Start} {s t : St} {p : Dir} {i : Nat} {q : List (Prod Dir Dir)} {me : Bool}
    (h : confirmed g s p i q me = some t) {here : Int} (hh : here = g.gid) : Step g here p s t := by
  unfold confirmed at h; split at h <;> simp at h; rename_i c; subst h
  simp only [Bool.and_eq_true, decide_eq_true_eq] at c
  exact .acknowledge here hh s p i (small_num c.1.1.1) (small_num c.1.1.2) c.1.2 (settles_settled c.2)

private theorem perform_step {g : Start} {here : Int} {s t : St} {a : Act} (h : perform g here s a = some t) : Step g here (actor a) s t := by
  cases a with
  | fence v w =>
    simp only [perform] at h; split at h <;> simp at h; rename_i c; subst h
    simp only [Bool.and_eq_true, says, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not] at c
    exact .fence here c.1.1.1.1 s v w w (small_num c.1.1.1.2) (small_num c.1.1.2) c.1.2 c.2
  | raise v w =>
    simp only [perform] at h; split at h
    . rename_i r hr; split at h <;> simp at h; rename_i c; subst h
      simp only [Bool.and_eq_true, decide_eq_true_eq] at c
      exact .raise here c.1.1.1 s v w r (small_num c.1.1.2) (small_num c.1.2) hr c.2
    . simp at h
  | stand v w =>
    simp only [perform] at h; split at h <;> simp at h; rename_i c; subst h
    simp only [Bool.and_eq_true, says, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not] at c
    have (.intro (.intro (.intro (.intro (.intro c1 c2) c3) c4) c5) c6) := c
    exact .stand here c1 s v (w - 1) w (small_num c2) (small_num c3) (by rw [show w - 1 + 1 = w by omega]; exact small_num c4) c5 c6
  | promise v i =>
    simp only [perform] at h; split at h
    . simp at h
    . rename_i a ha; split at h <;> simp at h; rename_i c; subst h
      simp only [Bool.and_eq_true, yes, decide_eq_true_eq] at c
      have (.intro (.intro (.intro (.intro (.intro (.intro (.intro (.intro (.intro (.intro k1 k2) k4) c0) c1) c2) c3) c4) c5) c6) c7) := c
      exact .promise here s v v (small_num k1) (small_num k2) (small_num k4) (small_num k4) a false (List.mem_of_getElem? ha) (small_num c0) (small_num c1) (small_num c2) (small_num c3) (small_num c4)
        (small_num c5) (small_num c6) c7
  | lead p i q r me mb =>
    simp only [perform] at h; split at h
    . simp at h
    . rename_i a ha; split at h <;> simp at h; rename_i c; subst h
      simp only [Bool.and_eq_true, says, decide_eq_true_eq] at c
      have (.intro (.intro (.intro (.intro (.intro (.intro (.intro (.intro (.intro (.intro (.intro (.intro c0 c1) c2) c3) c4) c5) c6) c7) c8) c9) d1) d2) d3) := c
      have good : forall (x v : Dir), (s.proms.any (fun z => decide (z.v = v) && small z.w && small z.c && small a.c && small g.gid && small x && small v &&
          yes (db_replica_rule_vote_p (asked g g.gid x v) (AVal.int a.c) (AVal.int z.c) (AVal.int a.w) (AVal.int z.w)))) = true -> Voted g s a x v := by
        intro x v hv
        have (.intro z ha) := List.any_eq_true.1 hv
        simp only [Bool.and_eq_true, yes, decide_eq_true_eq] at ha
        have (.intro h0 (.intro (.intro (.intro (.intro (.intro (.intro (.intro h1 h2) h3) h4) h5) h6) h8) h7)) := ha
        refine .intro z.w (.intro z.b (.intro z.c (.intro z.s (.intro g.gid (.intro ?_ (.intro (small_num h5) (.intro (small_num h2) (.intro (small_num h3) (.intro (small_num h4) (.intro (small_num h5)
          (.intro (small_num h6) (.intro (small_num h8) h7))))))))))))
        intro _; rw [<- h1]; exact h0
      have k := counts_count d1 good; have k2 := counts_count d2 good
      exact .lead here c0 s p a _ _ me mb false (List.mem_of_getElem? ha) c1 (small_num c2) (small_num c3) (small_num c4) (small_num c5) (small_num c6)
        (small_num c7) (small_num c8) (small_num c9) k.1 k2.1 k.2 k2.2 (by rw [List.length_map, List.length_map]; exact d3)
  | write p x =>
    simp only [perform] at h; split at h <;> simp at h; rename_i c; subst h
    simp only [Bool.and_eq_true, yes, decide_eq_true_eq] at c
    have k := inside_is c.1.1.2; exact .write here c.1.1.1 s p x true false k.1 k.2.1 k.2.2 (small_num c.1.2) c.2
  | announce p x add =>
    simp only [perform] at h; split at h <;> simp at h; rename_i c; subst h
    simp only [Bool.and_eq_true, says, decide_eq_true_eq] at c
    have k := inside_is c.1.2
    exact .announce here c.1.1 s p x _ add k.2.1 k.2.2 (fun h => .intro 0 (.intro 0 (.intro 0 (.intro 1 (.intro true (.intro k.1 (.intro (by unfold num; omega)
      (.intro (by unfold num; omega) (.intro (by unfold num; omega) (.intro (by unfold num; omega) (of_decide_eq_true h))))))))))) c.2
  | change p q me =>
    simp only [perform] at h; split at h
    . simp at h
    . rename_i k hk; split at h <;> simp at h; rename_i c; subst h
      simp only [Bool.and_eq_true, says, decide_eq_true_eq] at c
      have z := inside_is c.1.2; exact .change here c.1.1 s p k _ true false z.2.1 z.2.2 settles_settled hk c.2
  | withdraw p q me =>
    simp only [perform] at h; split at h <;> simp at h; rename_i c; subst h
    simp only [Bool.and_eq_true, says, decide_eq_true_eq] at c
    have z := inside_is c.1.2; exact .withdraw here c.1.1 s p _ false true z.2.1 z.2.2 settles_settled c.2
  | undo p old q me =>
    simp only [perform] at h; split at h <;> simp at h; rename_i c; subst h
    simp only [Bool.and_eq_true, yes, decide_eq_true_eq] at c
    have z := inside_is c.1.2
    exact .undo here c.1.1 s p _ _ z.2.1 z.2.2 (by cases old <;> simp) settles_settled c.2
  | take v f =>
    simp only [perform] at h; split at h
    . simp at h
    . rename_i l hl; split at h
      . simp at h
      . rename_i a ha; split at h <;> simp at h; rename_i c; subst h
        simp only [Bool.and_eq_true, says, decide_eq_true_eq] at c
        have (.intro (.intro (.intro (.intro (.intro (.intro (.intro (.intro (.intro (.intro k1 k2) k4) c0) c1) c2) c3) c4) c5) c6) c7) := c
        exact .take here s v v (small_num k1) (small_num k2) (small_num k4) (small_num k4) f 1 l _ a hl ha (by decide) (small_num c0) (small_num c1) (small_num c2) (small_num c3) (small_num c4)
          (small_num c5) (small_num c6) (by unfold num; omega) c7
  | rename v f =>
    simp only [perform] at h; split at h
    . simp at h
    . rename_i l hl; split at h <;> simp at h; rename_i c; subst h
      simp only [Bool.and_eq_true, says, decide_eq_true_eq] at c
      have (.intro (.intro (.intro (.intro (.intro (.intro (.intro (.intro (.intro (.intro k1 k2) k4) c0) c1) c2) c3) c4) c5) c6) c7) := c
      exact .rename here s v v (small_num k1) (small_num k2) (small_num k4) (small_num k4) f l hl (small_num c0) (small_num c1) (small_num c2) (small_num c3) (small_num c4) (small_num c5) (small_num c6) c7
  | answer v => simp only [perform] at h; split at h <;> simp at h; rename_i c; subst h; exact .answer here (of_decide_eq_true c) s v _ (Nat.le_refl _)
  | acknowledge p q me => simp only [perform] at h; split at h; { simp at h }; rename_i c; exact confirmed_step h (Classical.not_not.1 c)
  | confirm p i q me => simp only [perform] at h; split at h; { simp at h }; rename_i c; exact confirmed_step h (Classical.not_not.1 c)
  | give p =>
    simp only [perform] at h; split at h <;> simp at h; rename_i c; subst h
    simp only [Bool.and_eq_true, yes, decide_eq_true_eq] at c
    exact .give here c.1.1.1.1 s p 0 (-1) 0 (small_num c.1.1.1.2) (small_num c.1.1.2) (small_num c.1.2) (by unfold num; omega)
      (by unfold num; omega) (by unfold num; omega) c.2
  | install v i =>
    simp only [perform] at h; split at h
    . simp at h
    . rename_i x hx; split at h <;> simp at h; rename_i c; subst h
      simp only [Bool.and_eq_true, yes, decide_eq_true_eq] at c
      have (.intro (.intro (.intro (.intro (.intro (.intro (.intro (.intro (.intro (.intro k1 k2) k4) c0) c1) c2) c3) c4) c5) c6) c7) := c
      exact .install here s v v (small_num k1) (small_num k2) (small_num k4) (small_num k4) x (List.mem_of_getElem? hx) (small_num c0) (small_num c1) (small_num c2) (small_num c3) (small_num c4)
        (small_num c5) (small_num c6) c7
  | crash v => simp only [perform] at h; split at h <;> simp at h; rename_i c; subst h; exact .crash here (of_decide_eq_true c) s v
  | lose v j =>
    simp only [perform] at h; split at h <;> simp at h; rename_i c; subst h
    simp only [Bool.and_eq_true, decide_eq_true_eq, List.all_eq_true, Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not] at c
    refine .lose here c.1.1 s v j ?_ ?_
    . intro a ha e1 e2; rcases c.1.2 a ha with ((k | k) | k)
      . exact absurd e1 k
      . exact absurd e2 k
      . exact k
    . intro l hl; have k := c.2; rw [hl] at k; exact of_decide_eq_true k

private theorem after_reach (g : Start) : forall (l : List Act) (s t : St), Reach g s -> after g s l = some t -> Reach g t := by
  intro l
  induction l with
  | nil => intro s t r h; simp only [after] at h; injection h with h; rw [<- h]; exact r
  | cons a l ih =>
    intro s t r h; simp only [after] at h; split at h
    . simp at h
    . rename_i u hu; exact ih u t ((by have (.intro n k) := r; exact .intro (n + 1) (.intro s (.intro _ (.intro k (perform_step hu)))))) h

/-- A run that ends in a state for which c is true shows that there is such a state. -/
private theorem ends_in (g : Start) (l : List Act) (c : St -> Bool)
    (h : (match after g fresh l with | none => false | some s => c s) = true) : exists s, Reach g s /\ c s = true := by
  split at h
  . exact absurd h (by decide)
  . rename_i s hs; exact .intro s (.intro (after_reach g l _ s (.intro 0 (Or.inl rfl)) hs) h)

private theorem writes_in (x t : List Kind) : writesIn (x ++ t) = writesIn x ++ writesIn t := by
  induction x with
  | nil => rfl
  | cons a x ih =>
    show writesIn (a :: (x ++ t)) = _
    unfold writesIn at ih |-
    simp only [List.foldr_cons, ih]
    split <;> rfl
private theorem writes_append (x t : List Entry) : writesOf (x ++ t) = writesOf x ++ writesOf t := by
  unfold writesOf; rw [List.map_append, writes_in]

/-- A run that loses a write: the i-th acknowledgement from the end has writes that the log of the later primary p doesn't have. -/
private theorem loses (g : Start) (l : List Act) (i : Nat) (p : Dir)
    (h : (match after g fresh l with
      | none => false
      | some s => isLead (s.rep p) && (match s.done[i]? with
        | none => false
        | some d => decide (d.e <= (s.rep p).e) && !((writesOf d.x).isPrefixOf (writesOf (s.rep p).log)))) = true)
    (claim : forall (s : St), Reach g s -> forall (d : Done), In d s.done -> forall (q : Dir), (s.rep q).leads ->
      d.e <= (s.rep q).e -> d.x <+: (s.rep q).log) : False := by
  have (.intro s (.intro r c)) := ends_in g l _ h
  simp only [Bool.and_eq_true] at c
  have c2 := c.2; split at c2
  . exact absurd c2 (by decide)
  . rename_i d hd
    simp only [Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true'] at c2
    have (.intro t ht) := claim s r d (List.mem_of_getElem? hd) p (is_lead c.1) c2.1
    have e : (writesOf d.x).isPrefixOf (writesOf (s.rep p).log) = true := by
      rw [<- ht, writes_append]; exact List.isPrefixOf_iff_prefix.2 (List.prefix_append _ _)
    rw [e] at c2; exact absurd c2.2 (by decide)

/-- A run that ends with two primaries of one epoch. -/
private theorem doubles (g : Start) (l : List Act) (p q : Dir)
    (h : (match after g fresh l with
      | none => false
      | some s => isLead (s.rep p) && isLead (s.rep q) && decide ((s.rep p).e = (s.rep q).e) && !(decide (p = q))) = true)
    (claim : forall (s : St), Reach g s -> forall (a b : Dir), (s.rep a).leads -> (s.rep b).leads ->
      (s.rep a).e = (s.rep b).e -> a = b) : False := by
  have (.intro s (.intro r c)) := ends_in g l _ h
  simp only [Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not] at c
  exact c.2 (claim s r p q (is_lead c.1.1.1) (is_lead c.1.1.2) c.1.2)

/-- A run that ends with two acknowledgements that contradict each other. -/
private theorem forks (g : Start) (l : List Act) (i j : Nat)
    (h : (match after g fresh l with
      | none => false
      | some s => match s.done[i]?, s.done[j]? with
        | some c, some d => !((writesOf c.x).isPrefixOf (writesOf d.x)) && !((writesOf d.x).isPrefixOf (writesOf c.x))
        | _, _ => false) = true)
    (claim : forall (s : St), Reach g s -> forall (c d : Done), In c s.done -> In d s.done -> c.x <+: d.x \/ d.x <+: c.x) :
    False := by
  have (.intro s (.intro r k)) := ends_in g l _ h
  split at k
  . rename_i c d hc hd
    simp only [Bool.and_eq_true, Bool.not_eq_true'] at k
    rcases claim s r c d (List.mem_of_getElem? hc) (List.mem_of_getElem? hd) with (a | a) <;> have (.intro t ht) := a
    . have e : (writesOf c.x).isPrefixOf (writesOf d.x) = true := by
        rw [<- ht, writes_append]; exact List.isPrefixOf_iff_prefix.2 (List.prefix_append _ _)
      rw [e] at k; exact absurd k.1 (by decide)
    . have e : (writesOf d.x).isPrefixOf (writesOf c.x) = true := by
        rw [<- ht, writes_append]; exact List.isPrefixOf_iff_prefix.2 (List.prefix_append _ _)
      rw [e] at k; exact absurd k.2 (by decide)
  . exact absurd k (by decide)

/-- A run that ends with a survivor p that may read alone and lacks an acknowledged write. a is the question that p has asked last. -/
private theorem misses (g : Start) (l : List Act) (i : Nat) (p : Dir)
    (h : (match after g fresh l with
      | none => false
      | some s => (listOf g.m (s.rep p).log).contains p && linked g p p && small (s.rep p).e && small (s.rep p).h && small (s.rep p).n &&
          small g.m.length && small (changesOf (s.rep p).log) &&
          says (db_replica_rule_lead_code (AVal.int (s.rep p).e) (AVal.int (s.rep p).h) (AVal.int (s.rep p).n) (AVal.int (s.rep p).e)
            (AVal.int (s.rep p).h) (AVal.int (s.rep p).n) (aBool false)
            (db_replica_rule_pair_p (aBool true) (AVal.int g.m.length) (AVal.int (changesOf (s.rep p).log)) (aBool (pendingOf (s.rep p).log).isSome))) 1 &&
          (match s.done[i]? with
          | none => false
          | some d => !((writesOf d.x).isPrefixOf (writesOf (s.rep p).log)))) = true)
    (claim : forall (s : St), Reach g s -> forall (p : Dir) (we wh wn : Int) (won me : Bool), Me g (listOf g.m (s.rep p).log) p me ->
      num (s.rep p).e -> num (s.rep p).h -> num (s.rep p).n -> num we -> num wh -> num wn -> num g.m.length -> num (changesOf (s.rep p).log) ->
      db_replica_rule_lead_code (AVal.int (s.rep p).e) (AVal.int (s.rep p).h) (AVal.int (s.rep p).n) (AVal.int we) (AVal.int wh)
        (AVal.int wn) (aBool won)
        (db_replica_rule_pair_p (aBool me) (AVal.int g.m.length) (AVal.int (changesOf (s.rep p).log)) (aBool (pendingOf (s.rep p).log).isSome)) =
        AVal.int 1 -> forall (d : Done), In d s.done -> d.x <+: (s.rep p).log) : False := by
  have (.intro s (.intro r c)) := ends_in g l _ h
  simp only [Bool.and_eq_true, says, decide_eq_true_eq] at c
  have (.intro (.intro (.intro (.intro (.intro (.intro (.intro (.intro c2 c3) c1) c4) c5) c6) c7) c8) c9) := c
  split at c9
  . exact absurd c9 (by decide)
  . rename_i d hd
    simp only [Bool.not_eq_true'] at c9
    have (.intro t ht) := claim s r p _ _ _ false true (fun _ => .intro p (.intro (List.contains_iff_mem.1 c2) (linked_link c3))) (small_num c1)
      (small_num c4) (small_num c5) (small_num c1) (small_num c4) (small_num c5) (small_num c6) (small_num c7) c8 d (List.mem_of_getElem? hd)
    have e : (writesOf d.x).isPrefixOf (writesOf (s.rep p).log) = true := by
      rw [<- ht, writes_append]; exact List.isPrefixOf_iff_prefix.2 (List.prefix_append _ _)
    rw [e] at c9; exact absurd c9 (by decide)

private theorem doing_move {w t : World} {d : Deed} (h : doing w d = some t) : exists u, (u = w \/ Move w u) /\ Move u t := by
  cases d with
  | start v g =>
    simp only [doing] at h; split at h <;> simp at h; rename_i c; subst h
    simp only [Bool.and_eq_true, says, decide_eq_true_eq] at c
    exact .intro _ (.intro (Or.inr (.send w g)) (.start { w with sent := g :: w.sent } v g (List.mem_cons_self ..) (small_num c.1.1.1)
      (small_num c.1.1.2) (small_num c.1.2) c.2))
  | act g x =>
    simp only [doing] at h; split at h
    . simp at h
    . rename_i a ha; split at h
      . rename_i c; split at h
        . simp at h
        . rename_i s hs; injection h with h; subst h
          simp only [Bool.and_eq_true] at c
          exact .intro w (.intro (Or.inl rfl) (.act w _ g a s ha (List.contains_iff_mem.1 c.1.1) (small_num c.1.2) (small_num c.2) (perform_step hs)))
      . simp at h
  | alone c k me other =>
    simp only [doing] at h; split at h
    . simp at h
    . rename_i g hg; split at h <;> simp at h; rename_i q; subst h
      simp only [Bool.and_eq_true, Bool.or_eq_true, says, yes, Bool.not_eq_true', decide_eq_true_eq] at q
      have (.intro (.intro (.intro (.intro (.intro (.intro (.intro (.intro (.intro q1 q2) q3) q5) q6) q7) q10) q11) q8) q9) := q
      exact .intro w (.intro (Or.inl rfl) (.alone w c g k _ me other hg (fun m => by rw [List.contains_iff_mem.2 m] at q1; exact absurd q1 (by decide))
        q2 (fun e => by
          rcases q3 with (a | a)
          . rw [e] at a; exact absurd a (by decide)
          . exact .intro c (.intro (List.contains_iff_mem.1 a.1) (linked_link a.2))) (small_num q5) (small_num q6) (small_num q7) (small_num q10) (small_num q11) q8 q9))

private theorem deeds_happen : forall (l : List Deed) (w t : World), Happens w -> deeds w l = some t -> Happens t := by
  intro l
  induction l with
  | nil => intro s t r h; simp only [deeds] at h; injection h with h; rw [<- h]; exact r
  | cons a l ih =>
    intro s t r h; simp only [deeds] at h; split at h
    . simp at h
    . rename_i u hu; refine ih u t ?_ h
      have (.intro x (.intro x1 x2)) := doing_move hu
      have (.intro n k) := r
      rcases x1 with (x1 | x1)
      . subst x1; exact .intro (n + 1) (.intro x (.intro k x2))
      . exact .intro (n + 2) (.intro x (.intro (.intro s (.intro k x1)) x2))

/-- Runs that refute a claim about all groups together. The ids of the starts in them differ. -/
def apart (w : World) : Bool := w.sent.all (fun a => w.sent.all (fun b => !(decide (a.gid = b.gid)) || decide (a = b)))
private theorem apart_unique {w : World} (h : apart w = true) : Unique w := by
  intro a b ha hb e
  have k := List.all_eq_true.1 (List.all_eq_true.1 h a ha) b hb
  simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq] at k
  exact k.resolve_left (fun n => n e)
private theorem ends_with (l : List Deed) (c : World -> Bool)
    (h : (match deeds none_yet l with | none => false | some w => apart w && c w) = true) : exists w, Happens w /\ Unique w /\ c w = true := by
  split at h
  . exact absurd h (by decide)
  . rename_i s hs; simp only [Bool.and_eq_true] at h
    exact .intro s (.intro (deeds_happen l _ s (.intro 0 rfl) hs) (.intro (apart_unique h.1) h.2))

/-- A run at whose end directory v has promised something in a group that it isn't in. -/
private theorem strays (l : List Deed) (v : Dir) (g : Start)
    (h : (match deeds none_yet l with
      | none => false
      | some w => apart w && (decide (0 < ((w.grp g).rep v).e) && !(decide (w.at' v = some g)) && w.heirs.isEmpty)) = true)
    (claim : forall (w : World), Happens w -> Unique w -> (forall g, Reach g (w.grp g)) /\ forall (v : Dir) (g : Start),
      0 < ((w.grp g).rep v).e -> w.at' v = some g \/ exists h, In h w.heirs /\ h.old = g /\ h.c = v) : False := by
  have (.intro w (.intro r (.intro u c))) := ends_with l (fun w => decide (0 < ((w.grp g).rep v).e) && !(decide (w.at' v = some g)) && w.heirs.isEmpty) h
  simp only [Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not, List.isEmpty_iff] at c
  rcases (claim w r u).2 v g c.1.1 with (a | a)
  . exact c.1.2 a
  . have (.intro x hx) := a; rw [c.2] at hx; exact absurd hx.1 (by simp)

/-- A run after which primary p of group g lacks a write that was acknowledged in this group. Other groups are at work too. -/
private theorem mislays (l : List Deed) (g : Start) (i : Nat) (p : Dir)
    (h : (match deeds none_yet l with
      | none => false
      | some w => apart w && (isLead ((w.grp g).rep p) && (match (w.grp g).done[i]? with
        | none => false
        | some d => decide (d.e <= ((w.grp g).rep p).e) && !((writesOf d.x).isPrefixOf (writesOf ((w.grp g).rep p).log))))) = true)
    (claim : forall (w : World), Happens w -> Unique w -> forall (g : Start) (d : Done), In d (w.grp g).done -> forall (p : Dir),
      ((w.grp g).rep p).leads -> d.e <= ((w.grp g).rep p).e -> d.x <+: ((w.grp g).rep p).log) : False := by
  have (.intro w (.intro r (.intro u c))) := ends_with l (fun w => isLead ((w.grp g).rep p) && (match (w.grp g).done[i]? with
        | none => false
        | some d => decide (d.e <= ((w.grp g).rep p).e) && !((writesOf d.x).isPrefixOf (writesOf ((w.grp g).rep p).log)))) h
  simp only [Bool.and_eq_true] at c
  have c2 := c.2; split at c2
  . exact absurd c2 (by decide)
  . rename_i d hd; simp only [Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true'] at c2
    have (.intro t ht) := claim w r u g d (List.mem_of_getElem? hd) p (is_lead c.1) c2.1
    have e : (writesOf d.x).isPrefixOf (writesOf ((w.grp g).rep p).log) = true := by
      rw [<- ht, writes_append]; exact List.isPrefixOf_iff_prefix.2 (List.prefix_append _ _)
    rw [e] at c2; exact absurd c2.2 (by decide)

/-- A run after which primary p of the new group lacks a write that was acknowledged in the old one. -/
private theorem leaves (l : List Deed) (i : Nat) (p : Dir)
    (h : (match deeds none_yet l with
      | none => false
      | some w => apart w && (match w.heirs[0]? with
        | none => false
        | some k => isLead ((w.grp k.new).rep p) && (match (w.grp k.old).done[i]? with
          | none => false
          | some d => !((writesOf d.x).isPrefixOf (writesOf ((w.grp k.new).rep p).log))))) = true)
    (claim : forall (w : World), Happens w -> Unique w -> forall (k : Heir), In k w.heirs -> forall (d : Done), In d (w.grp k.old).done ->
      forall (p : Dir), ((w.grp k.new).rep p).leads -> d.x.map Entry.kind <+: ((w.grp k.new).rep p).log.map Entry.kind) : False := by
  have (.intro w (.intro r (.intro u c))) := ends_with l (fun w => match w.heirs[0]? with
        | none => false
        | some k => isLead ((w.grp k.new).rep p) && (match (w.grp k.old).done[i]? with
          | none => false
          | some d => !((writesOf d.x).isPrefixOf (writesOf ((w.grp k.new).rep p).log)))) h
  split at c
  . exact absurd c (by decide)
  . rename_i k hk; simp only [Bool.and_eq_true] at c
    have c2 := c.2; split at c2
    . exact absurd c2 (by decide)
    . rename_i d hd; simp only [Bool.not_eq_true'] at c2
      have t := claim w r u k (List.mem_of_getElem? hk) d (List.mem_of_getElem? hd) p (is_lead c.1)
      have (.intro z hz) := t
      have e : (writesOf d.x).isPrefixOf (writesOf ((w.grp k.new).rep p).log) = true := by
        unfold writesOf; rw [<- hz, writes_in]; exact List.isPrefixOf_iff_prefix.2 (List.prefix_append _ _)
      rw [e] at c2; exact absurd c2 (by decide)

-- BEGIN DECISIONS
/-! ### What the functions answer: their exact values, as in DbReplicaRuleProofs.lean -/

private theorem fx {x : Int} (h : num x) : -aFxHalf <= x - 1 /\ x + 65536 < aFxHalf := by
  unfold num at h; unfold aFxHalf; omega

private theorem isf {n : Int} (h : -aFxHalf <= n /\ n < aFxHalf) : aIsFix n = true := by
  simp only [aIsFix, decide_eq_true_eq]; exact And.intro h.1 h.2

private theorem in61 {n : Int} (h : -aFxHalf <= n /\ n < aFxHalf) : aIn61 (AVal.int n) = true := by
  simp only [aIn61, decide_eq_true_eq]; exact And.intro h.1 (by have := h.2; unfold aFxHalf at this; omega)

private theorem tb (b : Bool) : aTruth (aBool b) = b := by cases b <;> rfl

private theorem aBool_inj {a b : Bool} (h : aBool a = aBool b) : a = b := by rw [<- tb a, <- tb b, h]

/-- Fixnum range, in the form that the lemmas below take. -/
private theorem ok {x : Int} (h : num x) : -aFxHalf <= x /\ x < aFxHalf := by unfold num at h; unfold aFxHalf; omega

private theorem lit {n : Int} (h : -99999999 <= n /\ n <= 99999999) : -aFxHalf <= n /\ n < aFxHalf := by
  unfold aFxHalf; omega

private theorem eqv {a b : Int} (ha : -aFxHalf <= a /\ a < aFxHalf) (hb : -aFxHalf <= b /\ b < aFxHalf) :
    aFxEq (AVal.int a) (AVal.int b) = aBool (decide (a = b)) := by
  simp only [aFxEq, isf ha, isf hb, Bool.and_self, reduceIte]

private theorem gtv {a b : Int} (ha : -aFxHalf <= a /\ a < aFxHalf) (hb : -aFxHalf <= b /\ b < aFxHalf) :
    aFxGt (AVal.int a) (AVal.int b) = aBool (decide (a > b)) := by
  simp only [aFxGt, isf ha, isf hb, Bool.and_self, reduceIte]

private theorem gev {a b : Int} (ha : -aFxHalf <= a /\ a < aFxHalf) (hb : -aFxHalf <= b /\ b < aFxHalf) :
    aFxGe (AVal.int a) (AVal.int b) = aBool (decide (a >= b)) := by
  simp only [aFxGe, isf ha, isf hb, Bool.and_self, reduceIte]

private theorem lev {a b : Int} (ha : -aFxHalf <= a /\ a < aFxHalf) (hb : -aFxHalf <= b /\ b < aFxHalf) :
    aFxLe (AVal.int a) (AVal.int b) = aBool (decide (a <= b)) := by
  simp only [aFxLe, isf ha, isf hb, Bool.and_self, reduceIte]

private theorem ltv {a b : Int} (ha : -aFxHalf <= a /\ a < aFxHalf) (hb : -aFxHalf <= b /\ b < aFxHalf) :
    aFxLt (AVal.int a) (AVal.int b) = aBool (decide (a < b)) := by
  simp only [aFxLt, isf ha, isf hb, Bool.and_self, reduceIte]

/-- A sum of a number and a small constant does not wrap. -/
private theorem addv {a b : Int} (ha : num a) (hb : 0 <= b /\ b <= 65536) :
    aFxAdd (AVal.int a) (AVal.int b) = AVal.int (a + b) := by
  have h1 := ok ha
  have h2 : -aFxHalf <= b /\ b < aFxHalf := lit (by omega)
  have h3 : -aFxHalf <= a + b /\ a + b < aFxHalf := by have := fx ha; unfold aFxHalf at *; omega
  simp only [aFxAdd, isf h1, isf h2, Bool.and_self, reduceIte, aFxAddInt, aFxWrap_of_bounds h1.1 h1.2,
    aFxWrap_of_bounds h2.1 h2.2, aFxWrap_of_bounds h3.1 h3.2]

private theorem subv {a b : Int} (ha : -aFxHalf <= a /\ a < aFxHalf) (hb : -aFxHalf <= b /\ b < aFxHalf)
    (hc : -aFxHalf <= a - b /\ a - b < aFxHalf) : aFxSub (AVal.int a) (AVal.int b) = AVal.int (a - b) := by
  simp only [aFxSub, isf ha, isf hb, Bool.and_self, reduceIte, aFxSubInt, aFxWrap_of_bounds ha.1 ha.2,
    aFxWrap_of_bounds hb.1 hb.2, aFxWrap_of_bounds hc.1 hc.2]

private theorem ret {n : Int} (h : -aFxHalf <= n /\ n < aFxHalf) : aRet61 (AVal.int n) = AVal.int n := by
  simp only [aRet61, in61 h, reduceIte]

private theorem nil_is : AVal.nil = aBool false := rfl

/-- A choice between two truth values is one truth value. -/
private theorem pick (c x y : Bool) :
    (if c = true then aBool x else aBool y) = aBool (if c = true then x else y) := by cases c <;> rfl

private theorem limit_val : db_replica_rule_epoch_limit = AVal.int 1048575 := by
  unfold db_replica_rule_epoch_limit; exact ret (lit (by omega))

private theorem fence_val {e w : Int} (he : num e) (hw : num w) :
    db_replica_rule_fence_epoch (AVal.int e) (AVal.int w) =
      AVal.int (if e < 0 \/ w > e + 65536 \/ w >= 1048575 \/ e + 1 >= 1048575 then -1 else if w > e then w else e + 1) := by
  have z : -aFxHalf <= (0 : Int) /\ (0 : Int) < aFxHalf := lit (by omega)
  have h1 : -aFxHalf <= e + 65536 /\ e + 65536 < aFxHalf := by have := fx he; unfold aFxHalf at *; omega
  have h2 : -aFxHalf <= e + 1 /\ e + 1 < aFxHalf := by have := fx he; unfold aFxHalf at *; omega
  have h3 : -aFxHalf <= (1048575 : Int) /\ (1048575 : Int) < aFxHalf := lit (by omega)
  unfold db_replica_rule_fence_epoch
  simp only [aGuard, in61 (ok he), in61 (ok hw), reduceIte, limit_val, addv he (b := 65536) (by omega),
    addv he (b := 1) (by omega), gtv (ok hw) h1, gev (ok hw) h3, gev h2 h3, gtv (ok hw) (ok he), ltv (ok he) z, tb]
  by_cases y : e < 0
  . simp only [y, decide_true, reduceIte, tb, true_or, ret (lit (n := -1) (by omega))]
  simp only [y, decide_false, Bool.false_eq_true, reduceIte, false_or]
  by_cases a : w > e + 65536
  . simp only [a, decide_true, reduceIte, tb, true_or, ret (lit (n := -1) (by omega))]
  . by_cases b : w >= 1048575
    . simp only [a, b, decide_true, decide_false, Bool.false_eq_true, reduceIte, tb, true_or, or_true,
        ret (lit (n := -1) (by omega))]
    . by_cases c : e + 1 >= 1048575
      . simp only [a, b, c, decide_true, decide_false, Bool.false_eq_true, reduceIte, tb, or_true,
          ret (lit (n := -1) (by omega))]
      . by_cases d : w > e
        . simp only [a, b, c, d, decide_true, decide_false, Bool.false_eq_true, reduceIte, tb, or_self, ret (ok hw)]
        . simp only [a, b, c, d, decide_false, Bool.false_eq_true, reduceIte, tb, or_self, ret h2]

private theorem raise_val {e w : Int} (he : num e) (hw : num w) : db_replica_rule_raise_epoch (AVal.int e) (AVal.int w) =
    AVal.int (if e < 0 \/ w >= 1048575 then -1 else if w > e + 65536 then e + 65536 else e) := by
  have z : -aFxHalf <= (0 : Int) /\ (0 : Int) < aFxHalf := lit (by omega)
  have h1 : -aFxHalf <= e + 65536 /\ e + 65536 < aFxHalf := by have := fx he; unfold aFxHalf at *; omega
  have h3 : -aFxHalf <= (1048575 : Int) /\ (1048575 : Int) < aFxHalf := lit (by omega)
  have r0 := ret (lit (n := -1) (by omega))
  unfold db_replica_rule_raise_epoch
  simp only [aGuard, in61 (ok he), in61 (ok hw), reduceIte, limit_val, addv he (b := 65536) (by omega), gtv (ok hw) h1, gev (ok hw) h3,
    ltv (ok he) z, tb]
  by_cases a : e < 0 <;> by_cases b : w >= 1048575 <;> by_cases c : w > e + 65536 <;>
    simp only [a, b, c, decide_true, decide_false, Bool.false_eq_true, reduceIte, tb, r0, ret h1, ret (ok he), or_true, true_or, or_self]

private theorem next_val {e m : Int} (he : num e) (hm : num m) (m0 : m + 1 < 576460752303423488) : db_replica_rule_next_epoch (AVal.int e) (AVal.int m) =
    AVal.int (if e < 0 \/ e + 1 >= 1048575 then -1 else if m >= e + 65536 then (if e + 65536 >= 1048575 then -1 else e + 65536)
      else if m + 1 >= 1048575 then -1 else if m + 1 > e then m + 1 else e + 1) := by
  have h1 : -aFxHalf <= e + 65536 /\ e + 65536 < aFxHalf := by have := fx he; unfold aFxHalf at *; omega
  unfold db_replica_rule_next_epoch
  simp only [aGuard, in61 (ok he), in61 (ok hm), reduceIte, addv he (b := 65536) (by omega), addv hm (b := 1) (by omega), gev (ok hm) h1, tb]
  by_cases a : m >= e + 65536
  . simp only [a, decide_true, reduceIte]
    rw [fence_val he (by unfold num at *; omega), ret (by unfold num at he hm; unfold aFxHalf; repeat (first | omega | split))]
    congr 1; repeat (first | omega | split)
  . simp only [a, decide_false, Bool.false_eq_true, reduceIte]
    rw [fence_val he (by unfold num at *; omega), ret (by unfold num at he hm; unfold aFxHalf; repeat (first | omega | split))]
    congr 1; repeat (first | omega | split)

private theorem covers_val {h n k m : Int} (hh : num h) (hn : num n) (hk : num k) (hm : num m) :
    db_replica_rule_log_covers_p (AVal.int h) (AVal.int n) (AVal.int k) (AVal.int m) =
      aBool (decide (h > k \/ (h = k /\ n >= m))) := by
  unfold db_replica_rule_log_covers_p
  simp only [aGuard, in61 (ok hh), in61 (ok hn), in61 (ok hk), in61 (ok hm), reduceIte, gtv (ok hh) (ok hk),
    eqv (ok hh) (ok hk), gev (ok hn) (ok hm), tb]
  by_cases a : h > k <;> by_cases b : h = k <;> by_cases c : n >= m <;> simp [a, b, c]

private theorem speaks_val {g k w i : Int} (hg : num g) (hk : num k) (hw : num w) (hi : num i) :
    db_replica_rule_speaks_p (AVal.int g) (AVal.int k) (AVal.int w) (AVal.int i) =
      aBool (decide (Not (g = 0) /\ Not (w = 0) /\ g = k /\ w = i)) := by
  have z : -aFxHalf <= (0 : Int) /\ (0 : Int) < aFxHalf := lit (by omega)
  unfold db_replica_rule_speaks_p
  simp only [aGuard, in61 (ok hg), in61 (ok hk), in61 (ok hw), in61 (ok hi), reduceIte, eqv (ok hg) z, eqv (ok hw) z,
    eqv (ok hg) (ok hk), eqv (ok hw) (ok hi), aNot, tb]
  by_cases a : g = 0 <;> by_cases b : w = 0 <;> by_cases c : g = k <;> by_cases d : w = i <;>
    first | (subst c; subst d; simp [a, b]; done) | simp [a, b, c, d]

private theorem start_val {e h n : Int} (s l : Bool) (he : num e) (hh : num h) (hn : num n) :
    db_replica_rule_start_code (AVal.int e) (AVal.int h) (AVal.int n) (aBool s) (aBool l) =
      AVal.int (if s = true then (if l = true then 1 else 0) else if e = 0 /\ h < 0 /\ n = 0 then 2 else 0) := by
  have z : -aFxHalf <= (0 : Int) /\ (0 : Int) < aFxHalf := lit (by omega)
  have r0 := ret (lit (n := 0) (by omega)); have r1 := ret (lit (n := 1) (by omega)); have r2 := ret (lit (n := 2) (by omega))
  unfold db_replica_rule_start_code
  simp only [aGuard, in61 (ok he), in61 (ok hh), in61 (ok hn), reduceIte, eqv (ok he) z, ltv (ok hh) z, eqv (ok hn) z, tb]
  by_cases a : e = 0 <;> by_cases b : h < 0 <;> by_cases c : n = 0 <;> cases s <;> cases l <;> simp [a, b, c, r0, r1, r2, -aRet61]

private theorem promise_core {e h n w ch cn a : Int} (y l s : Bool) (ha : num a) (hq : aFxEq (AVal.int a) (AVal.int e) = aBool l) (he : num e) (hh : num h) (hn : num n) (hw : num w)
    (hc : num ch) (hd : num cn) :
    db_replica_rule_promise_p (aBool y) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int a) (AVal.int w) (AVal.int ch) (AVal.int cn)
        (aBool s) =
      aBool (decide (y = true /\ l = false /\ 0 <= e /\ w > e /\ w <= e + 65536 /\ w < 1048575 /\
        (((h >= 0 \/ ch >= 0) /\ (ch > h \/ (ch = h /\ cn >= n))) \/
          (h < 0 /\ ch < 0 /\ cn = n /\ (n = 0 \/ s = true))))) := by
  have z : -aFxHalf <= (0 : Int) /\ (0 : Int) < aFxHalf := lit (by omega)
  have hf : -aFxHalf <= (if e < 0 \/ w > e + 65536 \/ w >= 1048575 \/ e + 1 >= 1048575 then -1 else if w > e then w else e + 1)
      /\
      (if e < 0 \/ w > e + 65536 \/ w >= 1048575 \/ e + 1 >= 1048575 then -1 else if w > e then w else e + 1) < aFxHalf := by
    unfold num at he hw; unfold aFxHalf; split
    . omega
    . split <;> omega
  unfold db_replica_rule_promise_p
  simp only [aGuard, in61 (ok ha), hq, in61 (ok he), in61 (ok hh), in61 (ok hn), in61 (ok hw), in61 (ok hc), in61 (ok hd), reduceIte,
      aNot, fence_val he hw, covers_val hc hd hh hn, gev (ok he) z, gtv (ok hw) (ok he), eqv hf (ok hw),
      gev (ok hh) z, gev (ok hc) z, eqv (ok hn) z, eqv (ok hd) (ok hn), tb]
  cases y
  . simp
  simp only [reduceIte, true_and]
  by_cases y0 : e >= 0
  . by_cases aa : w > e
    . by_cases b : e < 0 \/ w > e + 65536 \/ w >= 1048575 \/ e + 1 >= 1048575
      . have q : Not (w <= e + 65536 /\ w < 1048575) := by omega
        have r : Not (-1 = w) := by omega
        cases l <;> simp [y0, aa, b, r] <;> omega
      . have q : w <= e + 65536 /\ w < 1048575 := by omega
        by_cases c : h >= 0
        . by_cases d : ch > h \/ (ch = h /\ cn >= n) <;> cases l <;>
            simp [y0, aa, b, c, d, q.1, q.2, show Not (h < 0) by omega]
        . have c1 : h < 0 := by omega
          by_cases d : ch >= 0
          . have d1 : ch > h := by omega
            have d2 : Not (ch < 0) := by omega
            cases s <;> cases l <;> simp [y0, aa, b, c, c1, d, d1, d2, q.1, q.2]
          . have d2 : ch < 0 := by omega
            by_cases f : cn = n
            . subst f
              by_cases g : cn = 0 <;> cases s <;> cases l <;> simp [y0, aa, b, c, c1, d, d2, g, q.1, q.2]
            . by_cases g : n = 0 <;> cases s <;> cases l <;> simp [y0, aa, b, c, c1, d, d2, f, g, q.1, q.2]
    . cases l <;> simp [y0, aa]
  . cases l <;> simp [y0]

private theorem promise_val {e h n w ch cn l : Int} (y s : Bool) (hl : num l) (he : num e) (hh : num h) (hn : num n) (hw : num w)
    (hc : num ch) (hd : num cn) :
    db_replica_rule_promise_p (aBool y) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int l) (AVal.int w) (AVal.int ch) (AVal.int cn)
        (aBool s) =
      aBool (decide (y = true /\ Not (l = e) /\ 0 <= e /\ w > e /\ w <= e + 65536 /\ w < 1048575 /\
        (((h >= 0 \/ ch >= 0) /\ (ch > h \/ (ch = h /\ cn >= n))) \/
          (h < 0 /\ ch < 0 /\ cn = n /\ (n = 0 \/ s = true))))) := by
  rw [promise_core y _ s hl (eqv (ok hl) (ok he)) he hh hn hw hc hd]; simp only [decide_eq_false_iff_not]

private theorem backed_val {o m : Int} (b : Bool) (ho : num o) (hm : num m) :
    db_replica_rule_backed_p (AVal.int o) (aBool b) (AVal.int m) =
      aBool (decide (o + (if b = true then 1 else 0) <= m /\ 2 * (o + (if b = true then 1 else 0)) > m)) := by
  have h1 : -aFxHalf <= o + 1 /\ o + 1 < aFxHalf := by have := fx ho; unfold aFxHalf at *; omega
  have h2 : -aFxHalf <= m - o /\ m - o < aFxHalf := by unfold num at ho hm; unfold aFxHalf; omega
  have h3 : -aFxHalf <= m - (o + 1) /\ m - (o + 1) < aFxHalf := by unfold num at ho hm; unfold aFxHalf; omega
  unfold db_replica_rule_backed_p
  cases b
  . by_cases a : o <= m
    . have c : (o > m - o) <-> (o + (if false = true then 1 else 0) <= m /\ 2 * (o + (if false = true then 1 else 0)) > m) := by
        simp only [Bool.false_eq_true, reduceIte]; omega
      rw [show decide _ = decide _ from (decide_eq_decide.2 c).symm]
      simp only [aGuard, in61 (ok ho), in61 (ok hm), reduceIte, tb, Bool.false_eq_true, subv (ok hm) (ok ho) h2,
        gtv (ok ho) h2, lev (ok ho) (ok hm), eq_true a, decide_true]
    . have c : Not (o + (if false = true then 1 else 0) <= m /\ 2 * (o + (if false = true then 1 else 0)) > m) := by
        simp only [Bool.false_eq_true, reduceIte]; omega
      rw [decide_eq_false c]
      simp only [aGuard, in61 (ok ho), in61 (ok hm), reduceIte, tb, Bool.false_eq_true, lev (ok ho) (ok hm), eq_false a,
        decide_false, nil_is]
  . by_cases a : o + 1 <= m
    . have c : (o + 1 > m - (o + 1)) <-> (o + (if true = true then 1 else 0) <= m /\ 2 * (o + (if true = true then 1 else 0)) > m) := by
        simp only [reduceIte]; omega
      rw [show decide _ = decide _ from (decide_eq_decide.2 c).symm]
      simp only [aGuard, in61 (ok ho), in61 (ok hm), reduceIte, tb, addv ho (b := 1) (by omega), subv (ok hm) h1 h3,
        gtv h1 h3, lev h1 (ok hm), eq_true a, decide_true]
    . have c : Not (o + (if true = true then 1 else 0) <= m /\ 2 * (o + (if true = true then 1 else 0)) > m) := by
        simp only [reduceIte]; omega
      rw [decide_eq_false c]
      simp only [aGuard, in61 (ok ho), in61 (ok hm), reduceIte, tb, addv ho (b := 1) (by omega), lev h1 (ok hm),
        eq_false a, decide_false, Bool.false_eq_true, nil_is]

private theorem won_val {a m c k : Int} (b p d : Bool) (ha : num a) (hm : num m) (hc : num c) (hk : num k) :
    db_replica_rule_won_p (AVal.int a) (AVal.int m) (aBool b) (aBool p) (AVal.int c) (AVal.int k) (aBool d) =
      aBool (decide ((b = true /\ a + 1 <= m /\ 2 * (a + 1) > m) \/ (p = false /\ d = true /\ c + 1 <= k /\ 2 * (c + 1) > k))) := by
  have x := backed_val true ha hm; have y := backed_val true hc hk
  simp only [reduceIte] at x y
  unfold db_replica_rule_won_p
  simp only [aGuard, in61 (ok ha), in61 (ok hm), in61 (ok hc), in61 (ok hk), reduceIte, aNot, tb, show aTrue = aBool true from rfl, x, y]
  by_cases u : a + 1 <= m /\ 2 * (a + 1) > m <;> by_cases v : c + 1 <= k /\ 2 * (c + 1) > k <;> cases b <;> cases p <;> cases d <;>
    simp [u, v]

private theorem lead_val {e h n f k m : Int} (w r : Bool) (he : num e) (hh : num h) (hn : num n) (hf : num f) (hk : num k) (hm : num m) :
    db_replica_rule_lead_code (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int f) (AVal.int k) (AVal.int m) (aBool w) (aBool r) =
      AVal.int (if e < 1 \/ e >= 1048575 \/ Not (e = f /\ h = k /\ n = m) then 0 else if w = true then 2 else if r = true /\ h >= 0 then 1 else 0) := by
  have z : -aFxHalf <= (0 : Int) /\ (0 : Int) < aFxHalf := lit (by omega)
  have o : -aFxHalf <= (1 : Int) /\ (1 : Int) < aFxHalf := lit (by omega)
  have t3 : -aFxHalf <= (1048575 : Int) /\ (1048575 : Int) < aFxHalf := lit (by omega)
  have r0 := ret (lit (n := 0) (by omega)); have r1 := ret (lit (n := 1) (by omega)); have r2 := ret (lit (n := 2) (by omega))
  unfold db_replica_rule_lead_code
  simp only [aGuard, in61 (ok he), in61 (ok hh), in61 (ok hn), in61 (ok hf), in61 (ok hk), in61 (ok hm), reduceIte, eqv (ok he) (ok hf),
    eqv (ok hh) (ok hk), eqv (ok hn) (ok hm), gev (ok hh) z, limit_val, gev (ok he) t3, ltv (ok he) o, aNot, tb]
  by_cases low : e < 1
  . simp only [low, decide_true, reduceIte, tb, true_or, r0]
  simp only [low, decide_false, Bool.false_eq_true, reduceIte, false_or]
  by_cases big : e >= 1048575
  . simp only [big, decide_true, reduceIte, tb, true_or, r0]
  simp only [big, decide_false, Bool.false_eq_true, reduceIte, false_or]
  by_cases a : e = f
  . by_cases b : h = k
    . by_cases c : n = m
      . by_cases d : h >= 0 <;> cases w <;> cases r <;> simp only [<- a, <- b, <- c, d, decide_true, decide_false, Bool.not_true,
          Bool.false_eq_true, reduceIte, tb, r0, r1, r2, and_self, and_true, and_false, true_and, false_and, not_true, nil_is]
      . simp only [a, b, c, decide_true, decide_false, Bool.not_false, Bool.false_eq_true, reduceIte, tb, r0, and_false, not_false_eq_true, nil_is]
    . simp only [a, b, decide_true, decide_false, Bool.not_false, Bool.false_eq_true, reduceIte, tb, r0, and_false, false_and, not_false_eq_true, nil_is]
  . simp only [a, decide_false, Bool.not_false, Bool.false_eq_true, reduceIte, tb, r0, false_and, not_false_eq_true, nil_is]

private theorem take_core {e h n fe sq pe op a : Int} (y l : Bool) (ha : num a) (hq : aFxEq (AVal.int a) (AVal.int e) = aBool l) (he : num e) (hh : num h) (hn : num n) (h1 : num fe)
    (h2 : num sq) (h3 : num pe) (h4 : num op) :
    db_replica_rule_take_code (aBool y) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int a) (AVal.int fe) (AVal.int sq) (AVal.int pe)
        (AVal.int op) =
      AVal.int (if y = false \/ l = true \/ Not (fe = e) then 0
        else if Not (op = 0) then (if h >= 0 /\ pe = h /\ sq = n + 1 then 1 else 0)
        else if h = fe then (if sq <= n then 3 else 0)
        else if pe = h /\ sq = n then 2 else 0) := by
  have z : -aFxHalf <= (0 : Int) /\ (0 : Int) < aFxHalf := lit (by omega)
  have hx : -aFxHalf <= n + 1 /\ n + 1 < aFxHalf := by have := fx hn; unfold aFxHalf at *; omega
  unfold db_replica_rule_take_code
  simp only [aGuard, in61 (ok ha), hq, in61 (ok he), in61 (ok hh), in61 (ok hn), in61 (ok h1), in61 (ok h2), in61 (ok h3), in61 (ok h4),
    reduceIte, aNot, addv hn (b := 1) (by omega), eqv (ok h1) (ok he), eqv (ok h4) z, gev (ok hh) z, eqv (ok h3) (ok
        hh),
    eqv (ok h2) hx, eqv (ok hh) (ok h1), lev (ok h2) (ok hn), eqv (ok h2) (ok hn), tb]
  have r0 := ret (lit (n := 0) (by omega)); have r1 := ret (lit (n := 1) (by omega)); have r2 := ret (lit (n := 2) (by
      omega))
  have r3 := ret (lit (n := 3) (by omega))
  cases y
  . simp [r0, -aRet61]
  simp only [Bool.not_true, Bool.true_eq_false, false_or, Bool.false_eq_true, reduceIte]
  cases l
  . by_cases aa : fe = e
    . by_cases b : op = 0
      . by_cases c : h = fe
        . by_cases d : sq <= n <;> simp [aa, b, c, d, r0, r3, -aRet61]
          all_goals (first | done | (simp only [<- aa, c, d, r0, r3, reduceIte, decide_true, decide_false]))
        . by_cases d : pe = h <;> by_cases f : sq = n <;> simp only [aa, b, c, d, f, not_true, decide_true,
            decide_false, Bool.not_true, Bool.false_eq_true, reduceIte, tb, or_self, and_self, and_false, false_and,
            true_and, eq_self, nil_is, r0, r2, show Not (h = e) by omega]
      . by_cases c : h >= 0 <;> by_cases d : pe = h <;> by_cases f : sq = n + 1 <;> simp [aa, b, c, d, f, r0, r1,
          -aRet61]
    . simp [aa, r0, -aRet61]
  . simp [r0, -aRet61]

private theorem take_val {e h n fe sq pe op l : Int} (y : Bool) (hl : num l) (he : num e) (hh : num h) (hn : num n) (h1 : num fe)
    (h2 : num sq) (h3 : num pe) (h4 : num op) :
    db_replica_rule_take_code (aBool y) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int l) (AVal.int fe) (AVal.int sq) (AVal.int pe)
        (AVal.int op) =
      AVal.int (if y = false \/ l = e \/ Not (fe = e) then 0
        else if Not (op = 0) then (if h >= 0 /\ pe = h /\ sq = n + 1 then 1 else 0)
        else if h = fe then (if sq <= n then 3 else 0)
        else if pe = h /\ sq = n then 2 else 0) := by
  rw [take_core y _ hl (eqv (ok hl) (ok he)) he hh hn h1 h2 h3 h4]; simp only [decide_eq_true_eq]

private theorem vote_val {m o a b : Int} (k : Bool) (hm : num m) (ho : num o) (ha : num a) (hb : num b) :
    db_replica_rule_vote_p (aBool k) (AVal.int m) (AVal.int o) (AVal.int a) (AVal.int b) = aBool (decide (k = true /\ o = m /\ b = a)) := by
  unfold db_replica_rule_vote_p
  simp only [aGuard, in61 (ok hm), in61 (ok ho), in61 (ok ha), in61 (ok hb), reduceIte, eqv (ok ho) (ok hm), eqv (ok hb) (ok ha), tb]
  by_cases c : b = a <;> by_cases d : o = m <;> cases k <;> simp [c, d]

private theorem counts_val {e f k : Int} (y : Bool) (he : num e) (hf : num f) (hk : num k) :
    db_replica_rule_counts_p (aBool y) (AVal.int e) (AVal.int f) (AVal.int k) = aBool (decide (y = true /\ f = e /\ k = e)) := by
  unfold db_replica_rule_counts_p
  simp only [aGuard, in61 (ok he), in61 (ok hf), in61 (ok hk), reduceIte, eqv (ok hf) (ok he), eqv (ok hk) (ok he), tb]
  by_cases a : f = e <;> by_cases b : k = e <;> cases y <;> simp [a, b]

private theorem settled_val {l e h s i f m : Int} (b : Bool) (hl : num l) (he : num e) (hh : num h) (hs : num s) (hi : num i) (hf : num f)
    (hm : num m) :
    db_replica_rule_settled_p (AVal.int l) (AVal.int e) (AVal.int h) (AVal.int s) (AVal.int i) (AVal.int f) (AVal.int m) (aBool b) =
      aBool (decide (l = e /\ h = e /\ s <= i /\ f + (if b = true then 1 else 0) <= m /\ 2 * (f + (if b = true then 1 else 0)) > m)) := by
  unfold db_replica_rule_settled_p
  simp only [aGuard, in61 (ok hl), in61 (ok he), in61 (ok hh), in61 (ok hs), in61 (ok hi), in61 (ok hf), in61 (ok hm), reduceIte,
    eqv (ok hl) (ok he), eqv (ok hh) (ok he), gev (ok hi) (ok hs), backed_val b hf hm, tb]
  by_cases a : l = e
  . by_cases c : h = e
    . by_cases d : i >= s
      . simp only [a, c, d, show s <= i from d, decide_true, reduceIte, true_and]
      . simp only [a, c, d, show Not (s <= i) from d, decide_true, decide_false, Bool.false_eq_true, reduceIte, true_and, false_and, nil_is]
    . simp only [a, c, decide_true, decide_false, Bool.false_eq_true, reduceIte, true_and, false_and, nil_is]
  . simp only [a, decide_false, Bool.false_eq_true, reduceIte, false_and, nil_is]

private theorem pair_val {k c : Int} (m p : Bool) (hk : num k) (hc : num c) :
    db_replica_rule_pair_p (aBool m) (AVal.int k) (AVal.int c) (aBool p) = aBool (decide (m = true /\ k = 2 /\ c = 0 /\ p = false)) := by
  unfold db_replica_rule_pair_p
  simp only [aGuard, in61 (ok hk), in61 (ok hc), reduceIte, eqv (ok hk) (lit (n := 2) (by omega)),
    eqv (ok hc) (lit (n := 0) (by omega)), aNot, tb]
  by_cases a : k = 2 <;> by_cases b : c = 0 <;> cases m <;> cases p <;> simp [a, b]

private theorem alone_val {e h n : Int} (p o : Bool) (he : num e) (hh : num h) (hn : num n) :
    db_replica_rule_alone_p (AVal.int e) (AVal.int h) (AVal.int n) (aBool p) (aBool o) =
      aBool (decide (p = true /\ o = false /\ (h >= 0 \/ n > 0) /\ 0 <= e /\ e + 1 < 1048575)) := by
  have z : -aFxHalf <= (0 : Int) /\ (0 : Int) < aFxHalf := lit (by omega)
  have hz : num 0 := by unfold num; omega
  unfold db_replica_rule_alone_p
  by_cases a : e < 0 \/ e + 1 >= 1048575
  . have c : Not (0 <= e /\ e + 1 < 1048575) := by omega
    have f : db_replica_rule_fence_epoch (AVal.int e) (AVal.int 0) = AVal.int (-1) := by
      rw [fence_val he hz, ite_eq_left (by omega)]
    simp only [aGuard, in61 (ok he), in61 (ok hh), in61 (ok hn), reduceIte, f, aNot, gev (ok hh) z, gtv (ok hn) z, tb, gev (lit (n := -1) (by omega)) z, show Not ((-1 : Int) >= 0) by omega]
    by_cases u : h >= 0 <;> by_cases v : n > 0 <;> cases p <;> cases o <;> simp [c, u, v]
  . have c : 0 <= e /\ e + 1 < 1048575 := by omega
    have h2 : -aFxHalf <= e + 1 /\ e + 1 < aFxHalf := by have := fx he; unfold aFxHalf at *; omega
    have f : db_replica_rule_fence_epoch (AVal.int e) (AVal.int 0) = AVal.int (e + 1) := by
      rw [fence_val he hz, ite_eq_right (by omega), ite_eq_right (by omega)]
    simp only [aGuard, in61 (ok he), in61 (ok hh), in61 (ok hn), reduceIte, f, aNot, gev (ok hh) z, gtv (ok hn) z, tb, gev h2 z, show e + 1 >= 0 by omega]
    by_cases u : h >= 0 <;> by_cases v : n > 0 <;> cases p <;> cases o <;> simp [c, u, v]

private theorem store_val {l e h o : Int} (b v : Bool) (hl : num l) (he : num e) (hh : num h) (ho : num o) :
    db_replica_rule_store_p (AVal.int l) (AVal.int e) (AVal.int h) (aBool b) (AVal.int o) (aBool v) =
      aBool (decide (l = e /\ h = e /\ b = true /\ o = e /\ v = false)) := by
  unfold db_replica_rule_store_p
  simp only [aGuard, in61 (ok hl), in61 (ok he), in61 (ok hh), in61 (ok ho), reduceIte, eqv (ok hl) (ok he), eqv (ok hh) (ok he),
    eqv (ok ho) (ok he), aNot, tb]
  by_cases a : l = e <;> by_cases c : h = e <;> by_cases d : o = e <;> cases b <;> cases v <;> simp [a, c, d]

private theorem install_core {e h n fe fh fn a : Int} (l y : Bool) (ha : num a) (hq : aFxEq (AVal.int a) (AVal.int e) = aBool l) (he : num e) (hh : num h) (hn : num n) (h1 : num fe)
    (h2 : num fh) (h3 : num fn) :
    db_replica_rule_install_p (aBool y) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int a) (AVal.int fe) (AVal.int fh)
        (AVal.int fn) =
      aBool (decide (y = true /\ l = false /\ fe >= e /\ fh >= 0 /\ (fh > h \/ (fh = h /\ fn >= n)))) := by
  have z : -aFxHalf <= (0 : Int) /\ (0 : Int) < aFxHalf := lit (by omega)
  unfold db_replica_rule_install_p
  simp only [aGuard, in61 (ok ha), hq, in61 (ok he), in61 (ok hh), in61 (ok hn), in61 (ok h1), in61 (ok h2), in61 (ok h3), reduceIte, aNot,
    covers_val h2 h3 hh hn, gev (ok h1) (ok he), gev (ok h2) z, tb]
  by_cases aa : fe >= e <;> by_cases b : fh >= 0 <;> by_cases c : fh > h \/ (fh = h /\ fn >= n) <;> cases l <;> cases y <;>
    simp [aa, b, c]

private theorem install_val {e h n fe fh fn l : Int} (y : Bool) (hl : num l) (he : num e) (hh : num h) (hn : num n) (h1 : num fe)
    (h2 : num fh) (h3 : num fn) :
    db_replica_rule_install_p (aBool y) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int l) (AVal.int fe) (AVal.int fh)
        (AVal.int fn) =
      aBool (decide (y = true /\ Not (l = e) /\ fe >= e /\ fh >= 0 /\ (fh > h \/ (fh = h /\ fn >= n)))) := by
  rw [install_core _ y hl (eqv (ok hl) (ok he)) he hh hn h1 h2 h3]; simp only [decide_eq_false_iff_not]

private theorem give_val {e h n fe fh fn : Int} (he : num e) (hh : num h) (hn : num n) (h1 : num fe)
    (h2 : num fh) (h3 : num fn) :
    db_replica_rule_give_p (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int fe) (AVal.int fh) (AVal.int fn) =
      aBool (decide (h = e /\ Not (-1 = fe) /\ e >= fe /\ h >= 0 /\ (h > fh \/ (h = fh /\ n >= fn)))) := by
  have hm : num (-1) := by unfold num; omega
  have k := install_val true hm h1 h2 h3 he hh hn
  unfold db_replica_rule_give_p
  simp only [aGuard, in61 (ok he), in61 (ok hh), in61 (ok hn), in61 (ok h1), in61 (ok h2), in61 (ok h3), reduceIte,
    show aTrue = aBool true from rfl, k, eqv (ok hh) (ok he), tb]
  by_cases a : h = e <;> by_cases v : -1 = fe <;> by_cases w : e >= fe /\ h >= 0 /\ (h > fh \/ (h = fh /\ n >= fn)) <;> simp [a, v, w]

private theorem announce_val (s p a b f : Bool) :
    db_replica_rule_announce_code (aBool s) (aBool p) (aBool a) (aBool b) (aBool f) =
      AVal.int (if p = true then 0 else if (a = true /\ b = true) \/ (a = false /\ (b = false \/ f = true)) then -1
        else if s = true then 1 else 0) := by
  cases s <;> cases p <;> cases a <;> cases b <;> cases f <;> decide

private theorem change_val (s r q : Bool) :
    db_replica_rule_change_code (aBool s) (aBool r) (aBool q) =
      AVal.int (if s = false then 0 else if q = true then 3 else if r = true then 2 else 0) := by
  cases s <;> cases r <;> cases q <;> decide

private theorem undo_val (s p : Bool) : db_replica_rule_undo_p (aBool s) (aBool p) = aBool (decide (s = true /\ p = false)) := by
  cases s <;> cases p <;> decide

private theorem istrue {p : Prop} [Decidable p] : aBool (decide p) = aTrue <-> p := by
  constructor
  . intro h; exact of_decide_eq_true (aBool_inj (b := true) h)
  . intro h; rw [decide_eq_true h]; rfl

/-! ### The argument, without steps

A picture of a group at one moment: the logs of all epochs, all promises and all answers that were ever given. -/

/-- q is a majority of m. -/
structure Maj (m q : List Dir) : Prop where
  nodup : q.Nodup
  sub : forall x, In x q -> In x m
  most : m.length < 2 * q.length

/-- b is a, or a with one member more or less. -/
def Near (a b : List Dir) : Prop :=
  a = b \/ (b.length = a.length + 1 /\ forall x, In x a -> In x b) \/ (a.length = b.length + 1 /\ forall x, In x b -> In x a)

private theorem near_symm {a b : List Dir} (h : Near a b) : Near b a := by
  rcases h with (h | h | h)
  . exact Or.inl h.symm
  . exact Or.inr (Or.inr h)
  . exact Or.inr (Or.inl h)

private theorem len_le : forall (a b : List Dir), a.Nodup -> (forall x, In x a -> In x b) -> a.length <= b.length := by
  intro a
  induction a with
  | nil => intro b _ _; exact Nat.zero_le _
  | cons x a ih =>
    intro b n s
    have hx : In x b := s x (List.mem_cons_self ..)
    have n1 := List.nodup_cons.1 n
    have h := ih (b.erase x) n1.2 (fun y hy =>
      (List.mem_erase_of_ne (fun e => n1.1 (by rw [<- e]; exact hy))).2 (s y (List.mem_cons_of_mem _ hy)))
    rw [List.length_erase_of_mem hx] at h
    have p : 0 < b.length := List.length_pos_of_mem hx
    simp only [List.length_cons]; omega

private theorem overlap_in {c q v : List Dir} (hq : q.Nodup) (hv : v.Nodup) (sq : forall x, In x q -> In x c)
    (sv : forall x, In x v -> In x c) (h : c.length < q.length + v.length) : exists x, In x q /\ In x v := by
  apply Classical.byContradiction; intro no
  have n : (q ++ v).Nodup := List.nodup_append.2 (And.intro hq (And.intro hv
    (fun a ha b hb e => no (Exists.intro a (And.intro ha (by rw [e]; exact hb))))))
  have l := len_le (q ++ v) c n (fun x hx => (List.mem_append.1 hx).elim (sq x) (sv x))
  rw [List.length_append] at l; omega

/-- Majorities of two lists that differ by one member at most share a member. -/
private theorem overlap {a b q v : List Dir} (h : Near a b) (hq : Maj a q) (hv : Maj b v) : exists x, In x q /\ In x v := by
  have m1 := hq.most; have m2 := hv.most
  rcases h with (h | h | h)
  . subst h; exact overlap_in hq.nodup hv.nodup hq.sub hv.sub (by omega)
  . exact overlap_in hq.nodup hv.nodup (fun x hx => h.2 x (hq.sub x hx)) hv.sub (by omega)
  . exact overlap_in hq.nodup hv.nodup hq.sub (fun x hx => h.2 x (hv.sub x hx)) (by omega)

private theorem take_of_prefix {x l : List Entry} (h : x <+: l) {k : Nat} (hk : k <= x.length) : x.take k = l.take k := by
  have (.intro t ht) := h
  subst ht; rw [List.take_append_of_le_length hk]
private theorem get_of_prefix {x l : List Entry} (h : x <+: l) {k : Nat} (hk : k < x.length) : x[k]? = l[k]? := by
  have (.intro t ht) := h
  subst ht; rw [List.getElem?_append_left hk]
private theorem lt_of_get {x : List Entry} {i : Nat} {a : Entry} (h : x[i]? = some a) : i < x.length := by
  apply Classical.byContradiction; intro n
  rw [List.getElem?_eq_none (by omega)] at h; exact absurd h (by simp)
/-- L may be used to count for a log x: the list that holds at its end, and the one before while no announcement is open. -/
def Lists (m : List Dir) (x : List Entry) (L : List Dir) : Prop := L = listOf m x \/ (pendingOf x = none /\ L = beforeOf m x)

private theorem lists_step (m : List Dir) (x : List Entry) (n : Nat) (a : Entry) (h : x[n]? = some a) :
    (exists k, a.kind = .members k /\ listOf m (x.take (n + 1)) = k /\ beforeOf m (x.take (n + 1)) = listOf m (x.take n)) \/
    ((forall k, Not (a.kind = .members k)) /\ listOf m (x.take (n + 1)) = listOf m (x.take n) /\
      beforeOf m (x.take (n + 1)) = beforeOf m (x.take n)) := by
  have e : x.take (n + 1) = x.take n ++ [a] := by rw [List.take_add_one, h]; rfl
  have fst : forall (l : List Entry) (c : Prod (List Dir) (List Dir)),
      (l.foldl (fun c x => match x.kind with | .members k => (k, c.1) | _ => c) c).1 =
        l.foldl (fun c x => match x.kind with | .members k => k | _ => c) c.1 := by
    intro l; induction l with
    | nil => intro c; rfl
    | cons y l ih => intro c; simp only [List.foldl_cons]; rw [ih]; cases y.kind <;> rfl
  rw [e]; unfold listOf beforeOf; rw [List.foldl_append, List.foldl_append]
  cases k : a.kind with
  | write y => right; simp [k]
  | announce y => right; simp [k]
  | members y => left; refine Exists.intro y ?_; simp [k, fst]

/-- The lists of a log are the one of the start, or they were made by a last change at i. -/
private theorem last_change (m : List Dir) (x : List Entry) : forall n, n <= x.length ->
    ((forall k, k <= n -> listOf m (x.take k) = m /\ beforeOf m (x.take k) = m) /\
      forall (j : Nat) (a : Entry) k, j < n -> x[j]? = some a -> Not (a.kind = .members k)) \/
    (exists i a c, i < n /\ x[i]? = some a /\ a.kind = .members c /\
      (forall k, i < k -> k <= n -> listOf m (x.take k) = c /\ beforeOf m (x.take k) = listOf m (x.take i)) /\
      forall (j : Nat) (a : Entry) k, i < j -> j < n -> x[j]? = some a -> Not (a.kind = .members k)) := by
  intro n
  induction n with
  | zero =>
    intro _; left; refine .intro ?_ (fun j a k h => absurd h (Nat.not_lt_zero _))
    intro k hk; have : k = 0 := by omega
    subst this; simp [listOf, beforeOf]
  | succ n ih =>
    intro hn
    have e : x[n]? = some x[n] := List.getElem?_eq_getElem (by omega)
    rcases lists_step m x n _ e with (h | h)
    . have (.intro c hc) := h
      right; refine .intro n (.intro _ (.intro c (.intro (by omega) (.intro e (.intro hc.1 (.intro ?_ (fun j a k h1 h2 => by omega)))))))
      intro k h1 h2; have : k = n + 1 := by omega
      subst this; exact hc.2
    . rcases ih (by omega) with (g | g)
      . left; refine .intro ?_ ?_
        . intro k hk; by_cases q : k <= n
          . exact g.1 k q
          . have : k = n + 1 := by omega
            subst this; rw [h.2.1, h.2.2]; exact g.1 n (Nat.le_refl _)
        . intro j a k hj ha; by_cases q : j < n
          . exact g.2 j a k q ha
          . have : j = n := by omega
            subst this; rw [e] at ha; injection ha with ha; rw [<- ha]; exact h.1 k
      . have (.intro i (.intro a (.intro c (.intro h1 (.intro h2 (.intro h3 (.intro h4 h5))))))) := g
        right; refine .intro i (.intro a (.intro c (.intro (by omega) (.intro h2 (.intro h3 (.intro ?_ ?_))))))
        . intro k k1 k2; by_cases q : k <= n
          . exact h4 k k1 q
          . have : k = n + 1 := by omega
            subst this; rw [h.2.1, h.2.2]; exact h4 n h1 (Nat.le_refl _)
        . intro j b k j1 j2 hb; by_cases q : j < n
          . exact h5 j b k j1 q hb
          . have : j = n := by omega
            subst this; rw [e] at hb; injection hb with hb; rw [<- hb]; exact h.1 k

private theorem pending_step (l : List Entry) (n : Nat) (a : Entry) (h : l[n]? = some a) : pendingOf (l.take (n + 1)) =
    (match a.kind with | .announce k => some k | .members _ => none | .write _ => pendingOf (l.take n)) := by
  have t : l.take (n + 1) = l.take n ++ [a] := by rw [List.take_add_one, h]; rfl
  rw [t]; unfold pendingOf; rw [List.foldl_append]; rfl

/-- An announcement stays open until a list is stored. -/
private theorem pending_stays (x : List Entry) (i : Nat) (h : Not (pendingOf (x.take i) = none)) : forall n, i <= n -> n <= x.length ->
    (forall (j : Nat) (a : Entry) k, i <= j -> j < n -> x[j]? = some a -> Not (a.kind = .members k)) -> Not (pendingOf (x.take n) = none) := by
  intro n
  induction n with
  | zero => intro h1 _ _; have : i = 0 := by omega
            subst this; exact h
  | succ n ih =>
    intro h1 h2 no
    by_cases q : i = n + 1
    . rw [<- q]; exact h
    . have e : x[n]? = some x[n] := List.getElem?_eq_getElem (by omega)
      rw [pending_step x n _ e]
      cases y : x[n].kind with
      | write _ => exact ih (by omega) (by omega) (fun j a k j1 j2 => no j a k j1 (by omega))
      | announce _ => simp
      | members t => exact absurd y (no n _ t (by omega) (by omega) e)

/-- Log l has no change of the members and no open announcement of one. -/
def Quiet (l : List Entry) : Prop := pendingOf l = none /\ forall (i : Nat) (a : Entry) k, l[i]? = some a -> Not (a.kind = .members k)

/-- Why list k may be stored behind log y: it was announced, or it is the one from before the last change and none is announced, or it
is the one that holds already. -/
def Allowed (m : List Dir) (y : List Entry) (k : List Dir) : Prop :=
  Not (pendingOf y = none) \/ (pendingOf y = none /\ k = beforeOf m y) \/ k = listOf m y

/-- Of two logs each has everything that came before the last change of the other. Then a list by which one of them may count and
one by which the other one may differ by one member at most. -/
private theorem near_logs (m : List Dir) (x z : List Entry)
    (nx : forall i (a : Entry) c, x[i]? = some a -> a.kind = .members c -> i <= z.length /\ x.take i = z.take i /\
      Near (listOf m (x.take i)) c /\ Allowed m (x.take i) c)
    (nz : forall i (a : Entry) c, z[i]? = some a -> a.kind = .members c -> i <= x.length /\ z.take i = x.take i /\
      Near (listOf m (z.take i)) c /\ Allowed m (z.take i) c)
    (tie : forall (i : Nat) (a b : Entry) c d, x[i]? = some a -> z[i]? = some b -> a.kind = .members c -> b.kind = .members d -> a = b) :
    forall L K, Lists m x L -> Lists m z K -> Near L K := by
  -- the last change of the second log is the later one
  have later : forall (x z : List Entry) (i j : Nat) (c d : List Dir) (a : Entry), i < j -> j <= x.length -> z.take j = x.take j ->
      j < z.length -> x[i]? = some a -> a.kind = .members c ->
      (forall k, i < k -> k <= x.length -> listOf m (x.take k) = c /\ beforeOf m (x.take k) = listOf m (x.take i)) ->
      (forall (n : Nat) (b : Entry) k, i < n -> n < x.length -> x[n]? = some b -> Not (b.kind = .members k)) ->
      listOf m z = d -> beforeOf m z = listOf m (z.take j) -> Near (listOf m (z.take j)) d -> Near (listOf m (x.take i)) c ->
      Allowed m (z.take j) d -> forall L K, Lists m x L -> Lists m z K -> Near L K := by
    intro x z i j c d a ij jx same _ xa ka g4 g5 zd z0 nd nc al L K hL hK
    have tx : x.take x.length = x := List.take_length
    have e := g4 x.length (by omega) (Nat.le_refl _); rw [tx] at e
    have ej := g4 j ij jx
    have cd : Near c d := by rw [same, ej.1] at nd; exact nd
    have k2 : K = d \/ K = c := by
      rcases hK with (h | h)
      . exact Or.inl (by rw [h, zd])
      . exact Or.inr (by rw [h.2, z0, same, ej.1])
    have l2 : L = c \/ (pendingOf x = none /\ L = listOf m (x.take i)) := by
      rcases hL with (h | h)
      . exact Or.inl (by rw [h, e.1])
      . exact Or.inr (.intro h.1 (by rw [h.2, e.2]))
    rcases l2 with (l | l)
    . rw [l]; rcases k2 with (k | k)
      . rw [k]; exact cd
      . rw [k]; exact Or.inl rfl
    . rw [l.2]; rcases al with (q | q | q)
      . rw [same] at q
        have := pending_stays x j q x.length jx (Nat.le_refl _) (fun n b k n1 n2 => g5 n b k (by omega) n2)
        rw [tx] at this; exact absurd l.1 this
      . rcases k2 with (k | k)
        . rw [k, q.2, same, ej.2]; exact Or.inl rfl
        . rw [k]; exact nc
      . have : d = c := by rw [q, same, ej.1]
        rcases k2 with (k | k)
        . rw [k, this]; exact nc
        . rw [k]; exact nc
  have tx : x.take x.length = x := List.take_length
  have tz : z.take z.length = z := List.take_length
  intro L K hL hK
  rcases last_change m x x.length (Nat.le_refl _) with (hx | hx) <;> rcases last_change m z z.length (Nat.le_refl _) with (hz | hz)
  . have a := hx.1 x.length (Nat.le_refl _); have b := hz.1 z.length (Nat.le_refl _)
    rw [tx] at a; rw [tz] at b
    have l : L = m := by rcases hL with (h | h) <;> first | (rw [h, a.1]) | (rw [h.2, a.2])
    have k : K = m := by rcases hK with (h | h) <;> first | (rw [h, b.1]) | (rw [h.2, b.2])
    rw [l, k]; exact Or.inl rfl
  . have (.intro j (.intro b (.intro d (.intro h1 (.intro h2 (.intro h3 (.intro h4 _))))))) := hz
    have a := hx.1 x.length (Nat.le_refl _); rw [tx] at a
    have q := nz j b d h2 h3
    have e := h4 z.length h1 (Nat.le_refl _); rw [tz] at e
    have z0 : listOf m (z.take j) = m := by rw [q.2.1]; exact (hx.1 j q.1).1
    have l : L = m := by rcases hL with (h | h) <;> first | (rw [h, a.1]) | (rw [h.2, a.2])
    rw [l]; rcases hK with (h | h)
    . rw [h, e.1]; have n := q.2.2.1; rw [z0] at n; exact n
    . rw [h.2, e.2, z0]; exact Or.inl rfl
  . have (.intro j (.intro b (.intro d (.intro h1 (.intro h2 (.intro h3 (.intro h4 _))))))) := hx
    have a := hz.1 z.length (Nat.le_refl _); rw [tz] at a
    have q := nx j b d h2 h3
    have e := h4 x.length h1 (Nat.le_refl _); rw [tx] at e
    have z0 : listOf m (x.take j) = m := by rw [q.2.1]; exact (hz.1 j q.1).1
    have l : K = m := by rcases hK with (h | h) <;> first | (rw [h, a.1]) | (rw [h.2, a.2])
    rw [l]; rcases hL with (h | h)
    . rw [h, e.1]; have n := q.2.2.1; rw [z0] at n; exact near_symm n
    . rw [h.2, e.2, z0]; exact Or.inl rfl
  . have (.intro i (.intro a (.intro c (.intro g1 (.intro g2 (.intro g3 (.intro g4 g5))))))) := hx
    have (.intro j (.intro b (.intro d (.intro h1 (.intro h2 (.intro h3 (.intro h4 h5))))))) := hz
    have e1 := g4 x.length g1 (Nat.le_refl _); rw [tx] at e1
    have e2 := h4 z.length h1 (Nat.le_refl _); rw [tz] at e2
    have p := nx i a c g2 g3; have q := nz j b d h2 h3
    by_cases l : i = j
    . subst l
      have s := tie i a b c d g2 h2 g3 h3
      subst s; rw [g3] at h3; injection h3 with h3; subst h3
      have z0 : listOf m (z.take i) = listOf m (x.take i) := by rw [q.2.1]
      have l2 : L = c \/ L = listOf m (x.take i) := by
        rcases hL with (h | h)
        . exact Or.inl (by rw [h, e1.1])
        . exact Or.inr (by rw [h.2, e1.2])
      have k2 : K = c \/ K = listOf m (x.take i) := by
        rcases hK with (h | h)
        . exact Or.inl (by rw [h, e2.1])
        . exact Or.inr (by rw [h.2, e2.2, z0])
      rcases l2 with (l | l) <;> rcases k2 with (k | k) <;> rw [l, k]
      . exact Or.inl rfl
      . exact near_symm p.2.2.1
      . exact p.2.2.1
      . exact Or.inl rfl
    . by_cases l2 : i < j
      . exact later x z i j c d a l2 q.1 q.2.1 h1 g2 g3 g4 g5 e2.1 e2.2 q.2.2.1 p.2.2.1 q.2.2.2 L K hL hK
      . exact near_symm (later z x j i d c b (by omega) p.1 p.2.1 g1 h2 h3 h4 h5 e1.1 e1.2 p.2.2.1 q.2.2.1 p.2.2.2 K L hK hL)

/-! A picture of a group at one moment -/

/-- The log (b, s) has the first n entries of epoch e, by the numbers. -/
def Cov (b : Int) (s : Nat) (e : Int) (n : Nat) : Prop := b > e \/ (b = e /\ s >= n)

/-- x is a beginning of the log of epoch b that has everything from before that epoch. -/
def Part (line : Int -> Option Line) (b : Int) (x : List Entry) : Prop :=
  (b = -1 /\ x = []) \/ exists r, line b = some r /\ x <+: r.log /\ r.pre.length <= x.length

/-- A majority, by one of the lists that may count there, has answered for the first n entries of epoch e. -/
def Held (m : List Dir) (line : Int -> Option Line) (ack : Dir -> Int -> Nat -> Prop) (e : Int) (n : Nat) (r : Line) : Prop :=
  line e = some r /\ n <= r.log.length /\ r.pre.length <= n /\
    exists L q, Lists m (r.log.take n) L /\ Maj L q /\ forall v, In v q -> ack v e n

/-- c has promises for epoch w from a majority, by one of the lists that may count for its log x of epoch b. -/
structure Elected (m : List Dir) (line : Int -> Option Line) (prom : Int -> Dir -> Dir -> Int -> Nat -> Prop)
    (w : Int) (c : Dir) (b : Int) (x : List Entry) : Prop where
  up : b < w
  part : Part line b x
  won : exists L q, Lists m x L /\ Maj L q /\ forall v, In v q -> prom w c v b x.length

structure Picture (m : List Dir) (line : Int -> Option Line) (ack : Dir -> Int -> Nat -> Prop)
    (prom : Int -> Dir -> Dir -> Int -> Nat -> Prop) : Prop where
  pos : forall w r, line w = some r -> 1 <= w
  up : forall w r, line w = some r -> r.base < w
  part : forall w r, line w = some r -> Part line r.base r.pre
  grow : forall w r, line w = some r -> (r.pre <+: r.log)
  own : forall w r i a, line w = some r -> r.log[i]? = some a -> r.pre.length <= i -> a.ep = w
  vote : forall w r, line w = some r -> Elected m line prom w r.own r.base r.pre
  order : forall v e n w c b s, ack v e n -> prom w c v b s -> e < w -> Cov b s e n
  once : forall w c d v b s b2 s2, prom w c v b s -> prom w d v b2 s2 -> c = d
  change : forall w r i a k, line w = some r -> r.log[i]? = some a -> r.pre.length <= i -> a.kind = .members k ->
    Held m line ack w i r /\ Near (listOf m (r.log.take i)) k /\ Allowed m (r.log.take i) k

variable {m : List Dir} {line : Int -> Option Line} {ack : Dir -> Int -> Nat -> Prop}
variable {prom : Int -> Dir -> Dir -> Int -> Nat -> Prop}

/-- An entry is found at the same place in the log of the epoch that stored it, behind the same entries. -/
private theorem home (P : Picture m line ack prom) : forall (k : Nat) (x : Int), x.toNat = k -> forall r i a, line x = some r -> r.log[i]? = some a ->
    exists d, line a.ep = some d /\ d.pre.length <= i /\ d.log[i]? = some a /\ r.log.take i = d.log.take i /\ a.ep <= x := by
  intro k
  induction k using Nat.strongRecOn with
  | ind k ih =>
    intro x hx r i a hr ha
    by_cases h : r.pre.length <= i
    . have e := P.own x r i a hr ha h
      rw [e]; exact .intro r (.intro hr (.intro h (.intro ha (.intro rfl (Int.le_refl _)))))
    . have g := P.grow x r hr
      have h1 : i < r.pre.length := by omega
      have h2 := get_of_prefix g h1
      have h3 := take_of_prefix g (k := i) (by omega)
      rcases P.part x r hr with (p | p)
      . rw [p.2] at h1; exact absurd h1 (by simp)
      . have (.intro b (.intro hb (.intro pb _))) := p
        have u := P.up x r hr; have z := P.pos x r hr; have zb := P.pos _ b hb
        have h4 := get_of_prefix pb h1
        have h5 := take_of_prefix pb (k := i) (by omega)
        have (.intro d (.intro d1 (.intro d2 (.intro d3 (.intro d4 d5))))) :=
          ih r.base.toNat (by omega) r.base rfl b i a hb (by rw [<- h4, h2]; exact ha)
        exact .intro d (.intro d1 (.intro d2 (.intro d3 (.intro (by rw [<- h3, h5, d4]) (by omega)))))

/-- The same for a beginning of a log. Its changes were made after a majority of the list before had everything up to there. -/
private theorem home_part (P : Picture m line ack prom) {b : Int} {x : List Entry} (p : Part line b x) {i : Nat} {a : Entry} (ha : x[i]? = some a) :
    exists d, line a.ep = some d /\ d.pre.length <= i /\ d.log[i]? = some a /\ x.take i = d.log.take i /\ a.ep <= b := by
  have l := lt_of_get ha
  rcases p with (p | p)
  . rw [p.2] at l; exact absurd l (by simp)
  . have (.intro r (.intro hr (.intro pr _))) := p
    have (.intro d (.intro d1 (.intro d2 (.intro d3 (.intro d4 d5))))) :=
      home P _ b rfl r i a hr (by rw [<- get_of_prefix pr l]; exact ha)
    exact .intro d (.intro d1 (.intro d2 (.intro d3 (.intro (by rw [take_of_prefix pr (by omega), d4]) d5))))

/-- What the log (b, x) has when it covers the first n entries of epoch e: those entries, and behind them only entries that
were stored in epoch e or later. -/
structure Has (b : Int) (x : List Entry) (e : Int) (n : Nat) (r : Line) : Prop where
  cov : Cov b x.length e n
  len : n <= x.length
  same : x.take n = r.log.take n
  late : forall (j : Nat) (a : Entry), n <= j -> x[j]? = some a -> e <= a.ep

/-- If the claim holds for all epochs before w, then the order of the numbers says what a log has. -/
private theorem has_of_cov (P : Picture m line ack prom) {w : Int}
    (ih : forall w2, w2 < w -> forall c b x, Elected m line prom w2 c b x -> forall e n r, Held m line ack e n r -> e < w2 -> Has b x e n r)
    {b : Int} {x : List Entry} (hb : b < w) (p : Part line b x) {e : Int} {n : Nat} {r : Line} (h : Held m line ack e n r)
    (c : Cov b x.length e n) : Has b x e n r := by
  have z := P.pos e r h.1
  rcases p with (p | p)
  . exfalso; rcases c with (c | c) <;> omega
  . have (.intro d (.intro hd (.intro pd ld))) := p
    by_cases q : b = e
    . subst q
      have : d = r := by rw [h.1] at hd; injection hd with hd; exact hd.symm
      subst this
      have l : n <= x.length := by rcases c with (c | c) <;> omega
      refine Has.mk c l (take_of_prefix pd l) ?_
      intro j a hj ha
      have lj := lt_of_get ha
      have := P.own b d j a hd (by rw [<- get_of_prefix pd lj]; exact ha) (by have := h.2.2.1; omega)
      omega
    . have g : b > e := by rcases c with (c | c) <;> omega
      have t := ih b hb _ _ _ (P.vote b d hd) e n r h g
      have gd := P.grow b d hd
      have l : n <= x.length := by have := t.len; omega
      refine Has.mk c l ?_ ?_
      . rw [take_of_prefix pd l, <- take_of_prefix gd t.len]; exact t.same
      . intro j a hj ha
        have lj := lt_of_get ha
        have ha2 : d.log[j]? = some a := by rw [<- get_of_prefix pd lj]; exact ha
        by_cases k : d.pre.length <= j
        . have := P.own b d j a hd ha2 k; omega
        . exact t.late j a hj (by rw [get_of_prefix gd (by omega)]; exact ha2)

/-- What every change in a log looks like from the log of the epoch that stored it. -/
private theorem change_home (P : Picture m line ack prom) {b : Int} {x : List Entry} (p : Part line b x) {i : Nat} {a : Entry} {k : List Dir}
    (ha : x[i]? = some a) (hk : a.kind = .members k) : exists d, line a.ep = some d /\ d.log[i]? = some a /\ x.take i = d.log.take i /\ a.ep <= b /\
      d.pre.length <= i /\ Held m line ack a.ep i d /\ Near (listOf m (x.take i)) k /\ Allowed m (x.take i) k := by
  have (.intro d (.intro d1 (.intro d2 (.intro d3 (.intro d4 d5))))) := home_part P p ha
  have q := P.change a.ep d i a k d1 d3 d2 hk
  exact .intro d (.intro d1 (.intro d3 (.intro d4 (.intro d5 (.intro d2 (.intro q.1 (by rw [d4]; exact q.2)))))))

/-- Two logs of which each covers what was held before a change of the other. -/
private theorem lists_meet (P : Picture m line ack prom) {b b2 : Int} {x z : List Entry} (px : Part line b x) (pz : Part line b2 z)
    (hx : forall d i r, d <= b -> Held m line ack d i r -> Has b2 z d i r)
    (hz : forall d i r, d <= b2 -> Held m line ack d i r -> Has b x d i r) : forall L K, Lists m x L -> Lists m z K -> Near L K := by
  apply near_logs m x z
  . intro i a c ha hc
    have (.intro d (.intro _ (.intro _ (.intro d4 (.intro d5 (.intro _ (.intro h q))))))) := change_home P px ha hc
    have t := hx a.ep i d d5 h
    exact .intro t.len (.intro (by rw [d4, t.same]) q)
  . intro i a c ha hc
    have (.intro d (.intro _ (.intro _ (.intro d4 (.intro d5 (.intro _ (.intro h q))))))) := change_home P pz ha hc
    have t := hz a.ep i d d5 h
    exact .intro t.len (.intro (by rw [d4, t.same]) q)
  . intro i a c k l ha hc hk hl
    have (.intro d (.intro d1 (.intro d3 (.intro _ (.intro d5 (.intro _ (.intro h _))))))) := change_home P px ha hk
    have (.intro f (.intro f1 (.intro f3 (.intro _ (.intro f5 (.intro _ (.intro g _))))))) := change_home P pz hc hl
    have t1 := (hx a.ep i d d5 h).late i c (Nat.le_refl _) hc
    have t2 := (hz c.ep i f f5 g).late i a (Nat.le_refl _) ha
    have e : a.ep = c.ep := by omega
    rw [e, f1] at d1; injection d1 with d1; subst d1
    rw [f3] at d3; injection d3 with d3; exact d3.symm

private theorem quiet_lists (m : List Dir) {x : List Entry} (q : Quiet x) {k : Nat} (hk : k <= x.length) :
    listOf m (x.take k) = m /\ beforeOf m (x.take k) = m := by
  rcases last_change m x k hk with (g | g)
  . exact g.1 k (Nat.le_refl _)
  . have (.intro i (.intro a (.intro c (.intro _ (.intro h2 (.intro h3 _)))))) := g
    exact absurd h3 (q.2 i a c h2)

private theorem quiet_none {x : List Entry} (q : Quiet x) {i : Nat} (hi : i <= x.length) : pendingOf (x.take i) = none := by
  apply Classical.byContradiction; intro h
  have := pending_stays x i h x.length hi (Nat.le_refl _) (fun j a k _ _ ha => q.2 j a k ha)
  rw [List.take_length] at this; exact this q.1

/-- Each majority of two has both. -/
private theorem pair_in {m q : List Dir} {p : Dir} (two : m.length = 2) (hp : In p m) (h : Maj m q) : In p q := by
  apply Classical.byContradiction; intro no
  have l := len_le q (m.erase p) h.nodup (fun y hy =>
    (List.mem_erase_of_ne (fun e => no (by rw [<- e]; exact hy))).2 (h.sub y hy))
  rw [List.length_erase_of_mem hp] at l; have := h.most; omega

/-- What is known of the survivor p of a pair: its log x of epoch b is quiet and has all that p has answered for before epoch w. -/
structure Survivor (m : List Dir) (line : Int -> Option Line) (ack : Dir -> Int -> Nat -> Prop) (w : Int) (p : Dir) (b : Int)
    (x : List Entry) : Prop where
  up : b < w
  part : Part line b x
  two : m.length = 2
  mem : In p m
  quiet : Quiet x
  has : forall e n, ack p e n -> e < w -> Cov b x.length e n

/-- It has everything that was held: nothing was held without it, so no change was either, or its log would show the announcement. w
limits the epochs that count. -/
private theorem quiet_has (P : Picture m line ack prom) {w : Int}
    (ih : forall w2, w2 < w -> forall c b x, Elected m line prom w2 c b x -> forall e n r, Held m line ack e n r -> e < w2 -> Has b x e n r)
    {b : Int} {x : List Entry} {p : Dir} (S : Survivor m line ack w p b x) :
    forall (j : Nat) (e : Int), e.toNat = j -> forall n r, Held m line ack e n r -> e < w ->
      (listOf m (r.log.take n) = m /\ beforeOf m (r.log.take n) = m) /\ Has b x e n r := by
  intro j
  induction j using Nat.strongRecOn with
  | ind j ihe =>
    intro e he n
    induction n using Nat.strongRecOn with
    | ind n ihn =>
      intro r h l
      have z := P.pos e r h.1
      have same : listOf m (r.log.take n) = m /\ beforeOf m (r.log.take n) = m := by
        rcases last_change m r.log n h.2.1 with (g | g)
        . exact g.1 n (Nat.le_refl _)
        . have (.intro i (.intro a (.intro k (.intro h1 (.intro ha (.intro h3 (.intro h4 _))))))) := g
          have t := h4 n h1 (Nat.le_refl _)
          have (.intro d (.intro d1 (.intro d2 (.intro d3 (.intro d4 d5))))) := home P _ e rfl r i a h.1 ha
          have zd := P.pos _ d d1
          have ch := P.change a.ep d i a k d1 d3 d2 h3
          have t2 : Has b x a.ep i d := by
            by_cases y : a.ep = e
            . rw [y] at d1 ch |-; rw [h.1] at d1; injection d1 with d1; subst d1; exact (ihn i h1 r ch.1 l).2
            . exact (ihe a.ep.toNat (by omega) a.ep rfl i d ch.1 (by omega)).2
          have q := quiet_lists m S.quiet t2.len
          rw [t.1, t.2, d4, <- t2.same]; refine .intro ?_ q.1
          rcases ch.2.2 with (c | c | c)
          . rw [<- t2.same] at c; exact absurd (quiet_none S.quiet t2.len) c
          . rw [c.2, <- t2.same]; exact q.2
          . rw [c, <- t2.same]; exact q.1
      refine .intro same (has_of_cov P ih S.up S.part h (S.has e n ?_ l))
      have (.intro L (.intro v (.intro hL (.intro mv av)))) := h.2.2.2
      have : L = m := by
        rcases hL with (y | y)
        . rw [y]; exact same.1
        . rw [y.2]; exact same.2
      subst this; exact av p (pair_in S.two S.mem mv)

/-- Whoever is elected for a later epoch has everything that a majority has held in an earlier one. -/
private theorem elected_has (P : Picture m line ack prom) : forall (k : Nat) (w : Int), w.toNat = k -> forall c b x, Elected m line prom w c b x ->
    forall e n r, Held m line ack e n r -> e < w -> Has b x e n r := by
  intro k
  induction k using Nat.strongRecOn with
  | ind k ihw =>
    intro w hw c b x E
    have ih : forall w2, w2 < w -> forall c b x, Elected m line prom w2 c b x -> forall e n r, Held m line ack e n r -> e < w2 -> Has b x e n r := by
      intro w2 l c2 b2 x2 E2 e n r h l2
      have z := P.pos e r h.1
      exact ihw w2.toNat (by omega) w2 rfl c2 b2 x2 E2 e n r h l2
    -- by the epoch, then by the number of entries
    suffices g : forall (j : Nat) (e : Int), e.toNat = j -> forall n r, Held m line ack e n r -> e < w -> Cov b x.length e n by
      intro e n r h l
      exact has_of_cov P ih E.up E.part h (g _ e rfl n r h l)
    intro j
    induction j using Nat.strongRecOn with
    | ind j ihe =>
      intro e he n
      induction n using Nat.strongRecOn with
      | ind n ihn =>
        intro r h l
        apply Classical.byContradiction; intro no
        have z := P.pos e r h.1
        have gr := P.grow e r h.1
        have (.intro L (.intro v (.intro hL (.intro mv pv)))) := E.won
        have (.intro K (.intro q (.intro hK (.intro mq aq)))) := h.2.2.2
        have be : b <= e := by
          apply Classical.byContradiction; intro q; exact no (Or.inl (by omega))
        have bn : b = e -> x.length < n := fun q => Classical.byContradiction (fun y => no (Or.inr (.intro q (by omega))))
        have len : (r.log.take n).length = n := by rw [List.length_take]; have := h.2.1; omega
        have tt : forall k, k <= n -> (r.log.take n).take k = r.log.take k := by
          intro k hk; rw [List.take_take, Nat.min_eq_left hk]
        have get : forall i, i < n -> (r.log.take n)[i]? = r.log[i]? := by
          intro i hi; rw [List.getElem?_take, ite_eq_left hi]
        -- the log x is one of epoch e: its entries are those of r
        have own : b = e -> x <+: r.log := by
          intro q; rcases E.part with (p | p)
          . omega
          . have (.intro d (.intro hd (.intro pd _))) := p
            rw [q, h.1] at hd; injection hd with hd; subst hd; exact pd
        -- each change of what was held is behind entries that x has
        have hz : forall i a c, (r.log.take n)[i]? = some a -> a.kind = .members c -> exists d, line a.ep = some d /\ d.log[i]? = some a /\
            Has b x a.ep i d /\ (r.log.take n).take i = d.log.take i /\ Near (listOf m (d.log.take i)) c /\ Allowed m (d.log.take i) c := by
          intro i a c ha hc
          have hi := lt_of_get ha; rw [len] at hi
          rw [get i hi] at ha
          have (.intro d (.intro d1 (.intro d2 (.intro d3 (.intro d4 d5))))) := home P _ e rfl r i a h.1 ha
          have zd := P.pos _ d d1
          have ch := P.change a.ep d i a c d1 d3 d2 hc
          refine .intro d (.intro d1 (.intro d3 (.intro ?_ (.intro (by rw [tt i (by omega), d4]) ch.2))))
          by_cases y : a.ep = e
          . rw [y] at d1 ch |-; rw [h.1] at d1; injection d1 with d1; subst d1
            exact has_of_cov P ih E.up E.part ch.1 (ihn i hi r ch.1 l)
          . exact has_of_cov P ih E.up E.part ch.1 (ihe a.ep.toNat (by omega) a.ep rfl i d ch.1 (by omega))
        have near : Near L K := by
          apply near_logs m x (r.log.take n) ?_ ?_ ?_ L K hL hK
          . intro i a c ha hc
            have hi := lt_of_get ha
            have (.intro d (.intro d1 (.intro d3 (.intro d4 (.intro d5 (.intro _ (.intro hh q))))))) := change_home P E.part ha hc
            by_cases y : a.ep = e
            . have eb : b = e := by omega
              have := bn eb
              refine .intro (by omega) (.intro ?_ q); rw [tt i (by omega)]; exact take_of_prefix (own eb) (by omega)
            . have t := ih e l _ _ _ (P.vote e r h.1) a.ep i d hh (by omega)
              have ln := t.len; have := h.2.2.1
              refine .intro (by omega) (.intro ?_ q)
              rw [tt i (by omega), d4, <- t.same]; exact take_of_prefix gr ln
          . intro i a c ha hc
            have (.intro d (.intro _ (.intro _ (.intro t (.intro s q))))) := hz i a c ha hc
            exact .intro t.len (.intro (by rw [s, t.same]) (by rw [s]; exact q))
          . intro i a c k k2 ha hc hk hk2
            have (.intro f (.intro f1 (.intro f3 (.intro t _)))) := hz i c k2 hc hk2
            have (.intro d (.intro d1 (.intro d3 (.intro d4 (.intro d5 (.intro _ (.intro hh _))))))) := change_home P E.part ha hk
            have t1 := t.late i a (Nat.le_refl _) ha
            have hi := lt_of_get hc; rw [len] at hi; rw [get i hi] at hc
            have t2 : a.ep <= c.ep := by
              by_cases y : a.ep = e
              . have eb : b = e := by omega
                rw [get_of_prefix (own eb) (lt_of_get ha), hc] at ha; injection ha with ha; rw [ha]; exact Int.le_refl _
              . have u := ih e l _ _ _ (P.vote e r h.1) a.ep i d hh (by omega)
                by_cases ip : r.pre.length <= i
                . rw [P.own e r i c h.1 hc ip]; omega
                . exact u.late i c (Nat.le_refl _) (by rw [get_of_prefix gr (by omega)]; exact hc)
            have ee : a.ep = c.ep := by omega
            rw [ee, f1] at d1; injection d1 with d1; subst d1
            rw [f3] at d3; injection d3 with d3; exact d3.symm
        have (.intro u (.intro u1 u2)) := overlap near mv mq
        exact no (P.order u e n w c b x.length (aq u u2) (pv u u1) l)

/-- An epoch has one primary. -/
private theorem elected_once (P : Picture m line ack prom) {w : Int} {c d : Dir} {b b2 : Int} {x z : List Entry}
    (E : Elected m line prom w c b x) (F : Elected m line prom w d b2 z) : c = d := by
  have near := lists_meet P E.part F.part
    (fun e i r he h => elected_has P _ w rfl d b2 z F e i r h (by have := E.up; omega))
    (fun e i r he h => elected_has P _ w rfl c b x E e i r h (by have := F.up; omega))
  have (.intro L (.intro q (.intro hL (.intro mq pq)))) := E.won
  have (.intro K (.intro v (.intro hK (.intro mv pv)))) := F.won
  have (.intro u (.intro u1 u2)) := overlap (near L K hL hK) mq mv
  exact P.once w c d u _ _ _ _ (pq u u1) (pv u u2)

/-! ### What holds after every step -/

private theorem seat_same (f : Dir -> Rep) (v : Dir) (r : Rep) : seat f v r v = r := by simp [seat]
private theorem seat_other (f : Dir -> Rep) (v : Dir) (r : Rep) {x : Dir} (h : Not (x = v)) : seat f v r x = f x := by simp [seat, h]
private theorem seat_twice (f : Dir -> Rep) (v : Dir) (a b : Rep) : seat (seat f v a) v b = seat f v b := by
  funext x; unfold seat; split <;> rfl
private theorem lay_same (f : Int -> Option Line) (w : Int) (l : Line) : lay f w l w = some l := by simp [lay]
private theorem lay_other (f : Int -> Option Line) (w : Int) (l : Line) {x : Int} (h : Not (x = w)) : lay f w l x = f x := by
  simp [lay, h]

/-- v has said that it has the first n entries of epoch e, or more. -/
def ackOf (s : St) (v : Dir) (e : Int) (n : Nat) : Prop := exists k, n <= k /\ In (Ack.mk v e e k) s.acks
def promOf (s : St) (w : Int) (c v : Dir) (b : Int) (n : Nat) : Prop := In (Prom.mk w c v b n) s.proms

structure RepOk (line : Int -> Option Line) (r : Rep) : Prop where
  part : Part line r.h r.log
  low : -1 <= r.h
  le : r.h <= r.e
  pos : 0 <= r.e
  led : r.led <= r.e
/-- v leads its epoch, and its log is the one of that epoch. Who has led it can have lost the end. -/
def LeadOk (s : St) (v : Dir) (r : Rep) : Prop := r.h = r.e /\ exists l, s.line r.e = some l /\ l.own = v /\ r.log = l.log

structure Inv (g : Start) (s : St) : Prop where
  pic : Picture g.m s.line (ackOf s) (promOf s)
  rep : forall v, RepOk s.line (s.rep v)
  own : forall w l, s.line w = some l -> w <= (s.rep l.own).h
  lead : forall v, (s.rep v).leads -> LeadOk s v (s.rep v)
  -- a question is the only one of its epoch, and each promise answers one
  ask : forall a, In a s.asks -> 1 <= a.w /\ a.w <= (s.rep a.c).e /\ a.b < a.w /\ promOf s a.w a.c a.c a.b a.x.length
  one : forall a b, In a s.asks -> In b s.asks -> a.w = b.w -> a.c = b.c -> a = b
  prom : forall w c v b n, promOf s w c v b n -> w <= (s.rep v).e /\ exists a, In a s.asks /\ a.w = w /\ a.c = c /\ a.b = b /\ a.x.length = n
  ack : forall v e n, ackOf s v e n -> Cov (s.rep v).h (s.rep v).log.length e n /\ e <= (s.rep v).e /\ exists l, s.line e = some l
  gift : forall c, In c s.gifts -> Part s.line c.h c.x /\ 0 <= c.h /\ c.h <= c.e
  ann : forall w l i a k, s.line w = some l -> l.log[i]? = some a -> a.kind = .announce k -> Near (listOf g.m (l.log.take i)) k
  done : forall d, In d s.done -> exists l, Held g.m s.line (ackOf s) d.e d.x.length l /\ d.x = l.log.take d.x.length
  -- no epoch of this group is below low, and an old epoch on the disk is
  floor : forall w l, s.line w = some l -> s.low <= w
  disk : forall w l (i : Nat) (a : Entry), s.line w = some l -> l.log[i]? = some a -> a.disk = a.ep \/ a.disk < s.low
  root : forall p, In p g.m -> s.low <= (s.rep p).e + 1 /\ forall v d b n, promOf s v d p b n -> s.low <= v

/-- An announcement in the log of a replica names a list that differs by one member from the one before. -/
private theorem rep_ann {g : Start} {s : St} (I : Inv g s) (p : Dir) {i : Nat} {a : Entry} {c : List Dir}
    (h : (s.rep p).log[i]? = some a) (k : a.kind = .announce c) : Near (listOf g.m ((s.rep p).log.take i)) c := by
  have l := lt_of_get h
  rcases (I.rep p).part with (o | o)
  . rw [o.2] at l; exact absurd l (by simp)
  . have (.intro t (.intro t1 (.intro t2 _))) := o
    rw [take_of_prefix t2 (Nat.le_of_lt l)]
    exact I.ann _ t i a c t1 (by rw [<- get_of_prefix t2 l]; exact h) k

/-- One replica changes what it has stored. It keeps its history or gets a later one, and has everything for which it has answered. -/
private theorem inv_seat {g : Start} {s : St} (I : Inv g s) (v : Dir) (r : Rep) (ok : RepOk s.line r) (up : (s.rep v).e <= r.e)
    (high : (s.rep v).h <= r.h) (has : forall e n, ackOf s v e n -> Cov r.h r.log.length e n) (lead : r.leads -> LeadOk s v r) :
    Inv g { s with rep := seat s.rep v r } := by
  have ev : forall x, (s.rep x).e <= (seat s.rep v r x).e := by
    intro x; by_cases h : x = v
    . subst h; rw [seat_same]; exact up
    . rw [seat_other _ _ _ h]; exact Int.le_refl _
  -- a property of all replicas is one of r and one of the others
  have all : forall P : Dir -> Rep -> Prop, P v r -> (forall x, Not (x = v) -> P x (s.rep x)) -> forall x, P x (seat s.rep v r x) := by
    intro P a b x; by_cases h : x = v
    . subst h; rw [seat_same]; exact a
    . rw [seat_other _ _ _ h]; exact b x h
  refine Inv.mk I.pic (all (fun _ r => RepOk s.line r) ok (fun x _ => I.rep x)) ?_
    (all (fun x r => r.leads -> LeadOk s x r) lead (fun x _ => I.lead x)) ?_ I.one ?_ ?_ I.gift I.ann I.done I.floor I.disk
    (fun p hp => .intro (by have := (I.root p hp).1; have := ev p; show s.low <= (seat s.rep v r p).e + 1; omega) (I.root p hp).2)
  . intro w l hl
    refine all (fun x r => l.own = x -> w <= r.h) ?_ ?_ l.own rfl
    . intro h; have i := I.own w l hl; rw [h] at i; exact Int.le_trans i high
    . intro x _ h; rw [<- h]; exact I.own w l hl
  . intro a ha; have i := I.ask a ha; exact .intro i.1 (.intro (Int.le_trans i.2.1 (ev a.c)) i.2.2)
  . intro w c u b n h; have i := I.prom w c u b n h; exact .intro (Int.le_trans i.1 (ev u)) i.2
  . intro x e n h2
    have i := I.ack x e n h2
    refine .intro ?_ (.intro (Int.le_trans i.2.1 (ev x)) i.2.2)
    refine all (fun y r => x = y -> Cov r.h r.log.length e n) ?_ ?_ x rfl
    . intro h; subst h; exact has _ _ h2
    . intro y _ h; rw [<- h]; exact i.1

/-- The same when its epoch and its log only get better. -/
private theorem inv_rep {g : Start} {s : St} (I : Inv g s) (v : Dir) (r : Rep) (ok : RepOk s.line r) (up : (s.rep v).e <= r.e)
    (better : r.h > (s.rep v).h \/ (r.h = (s.rep v).h /\ r.log.length >= (s.rep v).log.length)) (lead : r.leads -> LeadOk s v r) :
    Inv g { s with rep := seat s.rep v r } :=
  inv_seat I v r ok up (by omega) (fun e n h => by have c := (I.ack v e n h).1; unfold Cov at c |-; omega) lead

/-- More answers and promises, the same logs. -/
private theorem pic_more {m : List Dir} {line : Int -> Option Line} {ack ack2 : Dir -> Int -> Nat -> Prop}
    {prom prom2 : Int -> Dir -> Dir -> Int -> Nat -> Prop} (P : Picture m line ack prom) (ha : forall v e n, ack v e n -> ack2 v e n)
    (hp : forall w c v b n, prom w c v b n -> prom2 w c v b n)
    (order : forall v e n w c b s, ack2 v e n -> prom2 w c v b s -> e < w -> Cov b s e n)
    (once : forall w c d v b s b2 s2, prom2 w c v b s -> prom2 w d v b2 s2 -> c = d) : Picture m line ack2 prom2 := by
  refine Picture.mk P.pos P.up P.part P.grow P.own ?_ order once ?_
  . intro w r hr
    have E := P.vote w r hr
    have (.intro L (.intro q hq)) := E.won
    exact Elected.mk E.up E.part (.intro L (.intro q (.intro hq.1 (.intro hq.2.1 (fun v hv => hp _ _ _ _ _ (hq.2.2 v hv))))))
  . intro w r i a k hr hi hl hk
    have h := P.change w r i a k hr hi hl hk
    have (.intro L (.intro q hq)) := h.1.2.2.2
    exact .intro (.intro h.1.1 (.intro h.1.2.1 (.intro h.1.2.2.1 (.intro L (.intro q (.intro hq.1 (.intro hq.2.1
      (fun v hv => ha _ _ _ (hq.2.2 v hv))))))))) h.2

/-- A promise of v that answers question a. -/
private theorem inv_prom {g : Start} {s : St} (I : Inv g s) (a : Ask) (ha : In a s.asks) (v : Dir) (hv : a.w <= (s.rep v).e)
    (order : forall e k, ackOf s v e k -> e < a.w -> Cov a.b a.x.length e k)
    (once : forall d b2 n2, promOf s a.w d v b2 n2 -> d = a.c) (lo : In v g.m -> s.low <= a.w) :
    Inv g { s with proms := Prom.mk a.w a.c v a.b a.x.length :: s.proms } := by
  have cases : forall w2 c2 v2 b2 n2, promOf { s with proms := Prom.mk a.w a.c v a.b a.x.length :: s.proms } w2 c2 v2 b2 n2 ->
      (w2 = a.w /\ c2 = a.c /\ v2 = v /\ b2 = a.b /\ n2 = a.x.length) \/ promOf s w2 c2 v2 b2 n2 := by
    intro w2 c2 v2 b2 n2 h
    rcases List.mem_cons.1 h with (h | h)
    . left; injection h with h1 h2 h3 h4 h5; exact .intro h1 (.intro h2 (.intro h3 (.intro h4 h5)))
    . exact Or.inr h
  refine Inv.mk (pic_more I.pic (fun _ _ _ h => h) (fun _ _ _ _ _ h => List.mem_cons_of_mem _ h) ?_ ?_) I.rep I.own I.lead ?_
    I.one ?_ I.ack I.gift I.ann I.done I.floor I.disk (fun p hp => .intro (I.root p hp).1 (fun x d b n h => by
      rcases cases _ _ _ _ _ h with (q | q)
      . rw [q.1]; exact lo (by rw [<- q.2.2.1]; exact hp)
      . exact (I.root p hp).2 _ _ _ _ q))
  . intro u e k w2 c2 b2 n2 ha hp l
    rcases cases _ _ _ _ _ hp with (q | q)
    . have (.intro q1 (.intro q2 (.intro q3 (.intro q4 q5)))) := q
      subst q1; subst q3; subst q4; subst q5; exact order e k ha l
    . exact I.pic.order u e k w2 c2 b2 n2 ha q l
  . intro w2 c2 d2 u b2 n2 b3 n3 h1 h2
    rcases cases _ _ _ _ _ h1 with (q | q) <;> rcases cases _ _ _ _ _ h2 with (p | p)
    . rw [q.2.1, p.2.1]
    . rw [q.2.1]; rw [q.1, q.2.2.1] at p; exact (once _ _ _ p).symm
    . rw [p.2.1]; rw [p.1, p.2.2.1] at q; exact once _ _ _ q
    . exact I.pic.once _ _ _ _ _ _ _ _ q p
  . intro b hb; have i := I.ask b hb; exact .intro i.1 (.intro i.2.1 (.intro i.2.2.1 (List.mem_cons_of_mem _ i.2.2.2)))
  . intro w2 c2 v2 b2 n2 h
    rcases cases _ _ _ _ _ h with (q | q)
    . rw [q.1, q.2.1, q.2.2.1, q.2.2.2.1, q.2.2.2.2]; exact .intro hv (.intro a (.intro ha (.intro rfl (.intro rfl (.intro rfl rfl)))))
    . exact I.prom _ _ _ _ _ q

/-- An answer of v. It counts only when the log of v is one of the epoch that it has promised. -/
private theorem inv_note {g : Start} {s : St} (I : Inv g s) (v : Dir) (i : Nat) (hi : i <= (s.rep v).log.length) : Inv g (note s v i) := by
  have k := I.rep v
  have cases : forall v2 e2 n2, ackOf (note s v i) v2 e2 n2 ->
      (v2 = v /\ e2 = (s.rep v).e /\ e2 = (s.rep v).h /\ n2 <= (s.rep v).log.length) \/ ackOf s v2 e2 n2 := by
    intro v2 e2 n2 h
    have (.intro k (.intro hk h)) := h
    rcases List.mem_cons.1 h with (h | h)
    . left; injection h with h1 h2 h3 h4; exact .intro h1 (.intro h2 (.intro h3 (by omega)))
    . exact Or.inr (.intro k (.intro hk h))
  have more : forall v2 e2 n2, ackOf s v2 e2 n2 -> ackOf (note s v i) v2 e2 n2 := by
    intro v2 e2 n2 h; have (.intro k h) := h; exact .intro k (.intro h.1 (List.mem_cons_of_mem _ h.2))
  refine Inv.mk (pic_more I.pic more (fun _ _ _ _ _ h => h) ?_ I.pic.once) I.rep I.own I.lead I.ask I.one I.prom ?_ I.gift I.ann ?_ I.floor I.disk I.root
  . intro u e n w c b n2 ha hp l
    rcases cases _ _ _ ha with (q | q)
    . have := (I.prom _ _ _ _ _ hp).1; rw [q.1] at this; omega
    . exact I.pic.order u e n w c b n2 q hp l
  . intro u e n h
    rcases cases _ _ _ h with (q | q)
    . rw [q.1]; refine .intro (Or.inr (.intro q.2.2.1.symm q.2.2.2)) (.intro (by show e <= (s.rep v).e; omega) ?_)
      rcases k.part with (p | p)
      . have := k.pos; omega
      . have (.intro r hr) := p; exact .intro r (by rw [q.2.2.1]; exact hr.1)
    . exact I.ack u e n q
  . intro d hd
    have (.intro r (.intro h1 h2)) := I.done d hd
    have (.intro L (.intro q hq)) := h1.2.2.2
    exact .intro r (.intro (.intro h1.1 (.intro h1.2.1 (.intro h1.2.2.1 (.intro L (.intro q (.intro hq.1 (.intro hq.2.1
      (fun u hu => more _ _ _ (hq.2.2 u hu))))))))) h2)

/-! ### A primary writes the log of its epoch -/

/-- Every log that was there is there, maybe with more entries at its end. -/
def Grows (a b : Int -> Option Line) : Prop := forall w r, a w = some r ->
  exists t, b w = some t /\ (t.own = r.own /\ t.base = r.base) /\ t.pre = r.pre /\ r.log <+: t.log

private theorem part_grows {a b : Int -> Option Line} (G : Grows a b) {e : Int} {x : List Entry} (p : Part a e x) : Part b e x := by
  rcases p with (p | p)
  . exact Or.inl p
  . have (.intro r (.intro h1 (.intro h2 h3))) := p
    have (.intro t (.intro t1 (.intro _ (.intro t4 t5)))) := G e r h1
    exact Or.inr (.intro t (.intro t1 (.intro (h2.trans t5) (by rw [t4]; exact h3))))

private theorem held_grows {m : List Dir} {a b : Int -> Option Line} {ack : Dir -> Int -> Nat -> Prop} (G : Grows a b)
    {e : Int} {n : Nat} {r : Line} (h : Held m a ack e n r) : exists t, Held m b ack e n t /\ t.log.take n = r.log.take n := by
  have (.intro t (.intro t1 (.intro _ (.intro t4 t5)))) := G e r h.1
  have e1 := take_of_prefix t5 h.2.1
  refine .intro t (.intro (.intro t1 (.intro (Nat.le_trans h.2.1 t5.length_le) (.intro (by rw [t4]; exact h.2.2.1) ?_))) e1.symm)
  rw [<- e1]; exact h.2.2.2

/-- The primary p of epoch w has the log t of that epoch now: a new one, or the old one with more entries. -/
private theorem inv_lay {g : Start} {s : St} (I : Inv g s) (p : Dir) (w : Int) (t : Line) (r : Rep) (G : Grows s.line (lay s.line w t))
    (ow : t.own = p) (re : r.e = (s.rep p).e) (rw' : r.h = w) (rl : r.log = t.log) (role : r.leads) (ew : (s.rep p).e = w)
    (better : w > (s.rep p).h \/ (w = (s.rep p).h /\ t.log.length >= (s.rep p).log.length))
    (hw : 1 <= w) (up : t.base < w) (part : Part s.line t.base t.pre) (grow : t.pre <+: t.log)
    (mine : forall i a, t.log[i]? = some a -> t.pre.length <= i -> a.ep = w)
    (vote : Elected g.m s.line (promOf s) w p t.base t.pre) (lo : s.low <= w)
    (dk : forall (i : Nat) (a : Entry), t.log[i]? = some a -> a.disk = a.ep \/ a.disk < s.low)
    (change : forall i a k, t.log[i]? = some a -> t.pre.length <= i -> a.kind = .members k ->
      (exists l, Held g.m s.line (ackOf s) w i l) /\ Near (listOf g.m (t.log.take i)) k /\ Allowed g.m (t.log.take i) k)
    (ann : forall i a k, t.log[i]? = some a -> a.kind = .announce k -> Near (listOf g.m (t.log.take i)) k) :
    Inv g { s with rep := seat s.rep p r, line := lay s.line w t } := by
  have P := I.pic
  have k0 := I.rep p
  have cases : forall x l, lay s.line w t x = some l -> (x = w /\ l = t) \/ (Not (x = w) /\ s.line x = some l) := by
    intro x l h; by_cases e : x = w
    . subst e; rw [lay_same] at h; injection h with h; exact Or.inl (.intro rfl h.symm)
    . rw [lay_other _ _ _ e] at h; exact Or.inr (.intro e h)
  have held : forall x i l u, lay s.line w t x = some l -> Held g.m s.line (ackOf s) x i u -> Held g.m (lay s.line w t) (ackOf s) x i l := by
    intro x i l u hl hu
    have (.intro z (.intro z1 _)) := held_grows G hu
    have e := z1.1; rw [hl] at e; injection e with e; rw [e]; exact z1
  have el : forall {x c b y}, Elected g.m s.line (promOf s) x c b y -> Elected g.m (lay s.line w t) (promOf s) x c b y :=
    fun h => Elected.mk h.up (part_grows G h.part) h.won
  have ev : forall x, (seat s.rep p r x).e = (s.rep x).e := by
    intro x; by_cases h : x = p
    . subst h; rw [seat_same]; exact re
    . rw [seat_other _ _ _ h]
  constructor
  . constructor
    . intro x l h; rcases cases x l h with (q | q)
      . omega
      . exact P.pos x l q.2
    . intro x l h; rcases cases x l h with (q | q)
      . rw [q.1, q.2]; exact up
      . exact P.up x l q.2
    . intro x l h; rcases cases x l h with (q | q)
      . rw [q.2]; exact part_grows G part
      . exact part_grows G (P.part x l q.2)
    . intro x l h; rcases cases x l h with (q | q)
      . rw [q.2]; exact grow
      . exact P.grow x l q.2
    . intro x l i a h hi hp; rcases cases x l h with (q | q)
      . rw [q.2] at hi hp; rw [q.1]; exact mine i a hi hp
      . exact P.own x l i a q.2 hi hp
    . intro x l h; rcases cases x l h with (q | q)
      . rw [q.2, ow, q.1]; exact el vote
      . exact el (P.vote x l q.2)
    . exact P.order
    . exact P.once
    . intro x l i a k h hi hp hk; rcases cases x l h with (q | q)
      . have (.intro q1 q2) := q
        subst q1; subst q2
        have c := change i a k hi hp hk
        have (.intro u hu) := c.1; exact .intro (held _ i _ u h hu) c.2
      . have c := P.change x l i a k q.2 hi hp hk
        exact .intro (held x i l l h c.1) c.2
  . intro x; by_cases h : x = p
    . subst h; show RepOk _ (seat s.rep x r x); rw [seat_same]
      refine RepOk.mk ?_ (by omega) (by omega) (by rw [re]; exact k0.pos) (Int.le_of_eq role)
      rw [rw', rl]; exact Or.inr (.intro t (.intro (lay_same ..) (.intro (List.prefix_refl _) grow.length_le)))
    . show RepOk _ (seat s.rep p r x); rw [seat_other _ _ _ h]
      have k := I.rep x; exact RepOk.mk (part_grows G k.part) k.low k.le k.pos k.led
  . intro x l h; show x <= (seat s.rep p r l.own).h
    rcases cases x l h with (q | q)
    . rw [q.1, q.2, ow, seat_same, rw']; exact Int.le_refl _
    . by_cases e : l.own = p
      . rw [e, seat_same, rw']; have i := I.own x l q.2; rw [e] at i; omega
      . rw [seat_other _ _ _ e]; exact I.own x l q.2
  . intro x hx; by_cases h : x = p
    . subst h; show LeadOk _ x (seat s.rep x r x); rw [seat_same]
      exact .intro (by omega) (.intro t (.intro (by rw [re, ew]; exact lay_same ..) (.intro ow rl)))
    . have hx : (seat s.rep p r x).leads := hx
      show LeadOk _ x (seat s.rep p r x); rw [seat_other _ _ _ h] at hx |-
      have i := I.lead x hx
      have (.intro l (.intro l1 (.intro l2 l3))) := i.2
      by_cases f : (s.rep x).e = w
      . exfalso; have (.intro u (.intro u1 (.intro u2 _))) := G _ l l1
        rw [f, lay_same] at u1; injection u1 with u1; rw [<- u1, ow, l2] at u2; exact h u2.1.symm
      . exact .intro i.1 (.intro l (.intro (by show lay s.line w t (s.rep x).e = _; rw [lay_other _ _ _ f]; exact l1) (.intro l2 l3)))
  . intro a ha; have i := I.ask a ha; exact .intro i.1 (.intro (by show a.w <= (seat s.rep p r a.c).e; rw [ev]; exact i.2.1) i.2.2)
  . exact I.one
  . intro x c u b n h; have i := I.prom x c u b n h; exact .intro (by show x <= (seat s.rep p r u).e; rw [ev]; exact i.1) i.2
  . intro x k n h
    have i := I.ack x k n h
    have (.intro l t1) := i.2.2
    have (.intro u (.intro u1 _)) := G k l t1
    refine .intro ?_ (.intro (by show k <= (seat s.rep p r x).e; rw [ev]; exact i.2.1) (.intro u u1))
    show Cov (seat s.rep p r x).h (seat s.rep p r x).log.length k n
    by_cases h : x = p
    . subst h; rw [seat_same, rw', rl]; have c := i.1; unfold Cov at c |-; omega
    . rw [seat_other _ _ _ h]; exact i.1
  . intro c hc; have i := I.gift c hc; exact .intro (part_grows G i.1) i.2
  . intro x l i a k h hi hk; rcases cases x l h with (q | q)
    . rw [q.2] at hi |-; exact ann i a k hi hk
    . exact I.ann x l i a k q.2 hi hk
  . intro d hd
    have (.intro l (.intro h1 h2)) := I.done d hd
    have (.intro u (.intro u1 u2)) := held_grows G h1
    exact .intro u (.intro u1 (by rw [u2]; exact h2))
  . intro x l h; rcases cases x l h with (q | q)
    . rw [q.1]; exact lo
    . exact I.floor x l q.2
  . intro x l i a h hi; rcases cases x l h with (q | q)
    . rw [q.2] at hi; exact dk i a hi
    . exact I.disk x l i a q.2 hi
  . intro x hx; exact .intro (by show s.low <= (seat s.rep p r x).e + 1; rw [ev]; exact (I.root x hx).1) (I.root x hx).2

/-- A primary stores one more entry. For a change of the members it has to know that a majority has its whole log. -/
private theorem inv_store {g : Start} {s : St} (I : Inv g s) (p : Dir) (k : Kind) (hl : (s.rep p).leads)
    (hm : forall c, k = .members c -> (exists l, Held g.m s.line (ackOf s) (s.rep p).h (s.rep p).log.length l) /\
      Near (listOf g.m (s.rep p).log) c /\ Allowed g.m (s.rep p).log c)
    (ha : forall c, k = .announce c -> Near (listOf g.m (s.rep p).log) c) : Inv g (store s p k) := by
  have (.intro he (.intro l (.intro hr (.intro ho lo)))) := I.lead p hl
  rw [<- he] at hr
  have P := I.pic
  have eq : store s p k = { s with
      rep := seat s.rep p { s.rep p with log := (s.rep p).log ++ [planned (s.rep p).h k] }
      line := lay s.line (s.rep p).h { l with log := (s.rep p).log ++ [planned (s.rep p).h k] } } := by
    unfold store; simp only [hr]
  -- an entry of the longer log is an old one or the new one
  have entry : forall i b, ((s.rep p).log ++ [planned (s.rep p).h k])[i]? = some b ->
      (l.log[i]? = some b /\ ((s.rep p).log ++ [planned (s.rep p).h k]).take i = l.log.take i) \/
      (i = (s.rep p).log.length /\ b = planned (s.rep p).h k /\ ((s.rep p).log ++ [planned (s.rep p).h k]).take i = (s.rep p).log) := by
    intro i b h
    by_cases q : i < (s.rep p).log.length
    . rw [List.getElem?_append_left q] at h
      left; rw [<- lo]; exact .intro h (List.take_append_of_le_length (by omega))
    . have z := lt_of_get h
      rw [List.length_append] at z; simp only [List.length_cons, List.length_nil] at z
      have e : i = (s.rep p).log.length := by omega
      right; subst e; rw [List.getElem?_append_right (Nat.le_refl _)] at h; simp at h
      exact .intro rfl (.intro h.symm (List.take_left ..))
  rw [eq]
  apply inv_lay I p (s.rep p).h { l with log := (s.rep p).log ++ [planned (s.rep p).h k] }
    { s.rep p with log := (s.rep p).log ++ [planned (s.rep p).h k] } ?_ ho rfl rfl rfl hl he.symm
  . right; exact .intro rfl (by rw [List.length_append]; omega)
  . exact P.pos _ l hr
  . exact P.up _ l hr
  . exact P.part _ l hr
  . exact (P.grow _ l hr).trans (by rw [<- lo]; exact List.prefix_append _ _)
  . intro i a hi hp; rcases entry i a hi with (x | x)
    . exact P.own _ l i a hr x.1 hp
    . rw [x.2.1]
  . have E := P.vote _ l hr; rw [ho] at E; exact E
  . exact I.floor _ l hr
  . intro i a hi; rcases entry i a hi with (x | x)
    . exact I.disk _ l i a hr x.1
    . rw [x.2.1]; exact Or.inl rfl
  . intro i a c hi hp hk
    rcases entry i a hi with (x | x)
    . have c1 := P.change _ l i a c hr x.1 hp hk
      exact .intro (.intro l c1.1) (by rw [x.2]; exact c1.2)
    . rw [x.2.1] at hk; have h := hm c hk; rw [x.2.2, x.1]; exact h
  . intro i a c hi hk; rcases entry i a hi with (x | x)
    . rw [x.2]; exact I.ann _ l i a c hr x.1 hk
    . rw [x.2.1] at hk; rw [x.2.2]; exact ha c hk
  . intro w r h; by_cases e : w = (s.rep p).h
    . subst e; rw [hr] at h; injection h with h; subst h
      exact .intro _ (.intro (lay_same ..) (.intro (.intro rfl rfl) (.intro rfl (by rw [<- lo]; exact List.prefix_append _ _))))
    . exact .intro r (.intro (by rw [lay_other _ _ _ e]; exact h) (.intro (.intro rfl rfl) (.intro rfl (List.prefix_refl _))))

/-- An epoch for which somebody was elected isn't below low: the first one was elected by the first members. -/
private theorem elected_floor {g : Start} {s : St} (I : Inv g s) {w : Int} {p : Dir} {b : Int} {x : List Entry}
    (E : Elected g.m s.line (promOf s) w p b x) : s.low <= w := by
  have up := E.up
  rcases E.part with (o | o)
  . have (.intro L (.intro q (.intro hL (.intro mq pq)))) := E.won
    have l : L = g.m := by
      rw [o.2] at hL; rcases hL with (h | h)
      . exact h
      . exact h.2
    subst l
    cases q with
    | nil => have m := mq.most; simp at m
    | cons y q => exact (I.root y (mq.sub y (List.mem_cons_self ..))).2 _ _ _ _ (pq y (List.mem_cons_self ..))
  . have (.intro r (.intro r1 _)) := o
    have := I.floor _ r r1; omega

/-- An entry in the log of a replica has its own epoch on the disk, or one from before the group. -/
private theorem rep_disk {g : Start} {s : St} (I : Inv g s) (p : Dir) {i : Nat} {a : Entry} (h : (s.rep p).log[i]? = some a) :
    a.disk = a.ep \/ a.disk < s.low := by
  have l := lt_of_get h
  rcases (I.rep p).part with (o | o)
  . rw [o.2] at l; exact absurd l (by simp)
  . have (.intro t (.intro t1 (.intro t2 _))) := o
    exact I.disk _ t i a t1 (by rw [<- get_of_prefix t2 l]; exact h)

/-- p is the primary of an epoch that had none. -/
private theorem inv_new {g : Start} {s : St} (I : Inv g s) (p : Dir) (w : Int) (hw : 1 <= w) (free : s.line w = none)
    (up : (s.rep p).h < w) (ew : (s.rep p).e = w) (vote : Elected g.m s.line (promOf s) w p (s.rep p).h (s.rep p).log) :
    Inv g { s with rep := seat s.rep p (crowned (s.rep p) w), line := lay s.line w (Line.mk p (s.rep p).h (s.rep p).log (s.rep p).log) } := by
  have k0 := I.rep p
  apply inv_lay I p w (Line.mk p (s.rep p).h (s.rep p).log (s.rep p).log) (crowned (s.rep p) w) ?_ rfl rfl rfl rfl ew.symm ew
    (Or.inl up) hw up k0.part (List.prefix_refl _) ?_ vote (elected_floor I vote) (fun i a h => rep_disk I p h) ?_ ?_
  . intro x r hr
    have e : Not (x = w) := by intro e; subst e; rw [free] at hr; exact absurd hr (by simp)
    exact .intro r (.intro (by rw [lay_other _ _ _ e]; exact hr) (.intro (.intro rfl rfl) (.intro rfl (List.prefix_refl _))))
  . intro i a hi hp; exact absurd (lt_of_get hi) (Nat.not_lt.2 hp)
  . intro i a k hi hp; exact absurd (lt_of_get hi) (Nat.not_lt.2 hp)
  . intro i a c hi hk; exact rep_ann I p hi hk

/-! ### Every step -/

private theorem link_same {g : Start} {x v : Dir} (h : Link g x v) : v = x := by
  have (.intro h0 (.intro h1 (.intro h2 hs))) := h
  rw [speaks_val h0 h0 h1 h2, istrue] at hs; exact (Int.ofNat.inj hs.2.2.2).symm

private theorem count_num {g : Start} {m q : List Dir} {p : Dir} {good : Dir -> Dir -> Prop} (c : Count g m p good q) (h : num (m.length : Int)) :
    num (q.length : Int) := by
  have := len_le q m c.nodup c.sub; unfold num at h |-; omega

/-- What passes speaks-p for the own group is an answer of this group, of the directory that the list names. -/
private theorem spoken {g : Start} {id : Int} {x v : Dir} (h0 : num g.gid) (hi : num id) (h1 : num x) (h2 : num v) :
    db_replica_rule_speaks_p (AVal.int g.gid) (AVal.int id) (AVal.int x) (AVal.int v) = aBool (decide (Not (g.gid = 0) /\ Not ((x : Int) = 0) /\
      g.gid = id /\ (x : Int) = v)) := speaks_val h0 hi h1 h2

/-- p and those it counts, or only those when it is no member, are a majority if there are enough of them. -/
private theorem count_maj {g : Start} {m q : List Dir} {p : Dir} {good : Dir -> Dir -> Prop} {all : Dir -> Prop} {me : Bool}
    (c : Count g m p good q) (hm : Me g m p me) (n : (m.length : Int) < 2 * (q.length + (if me = true then 1 else 0))) (hp : all p)
    (hg : forall x v, good x v -> all x) : exists v, Maj m v /\ forall x, In x v -> all x := by
  have old : forall x, In x q -> all x := by
    intro x hx; have (.intro v b) := c.good x hx; exact hg _ _ b
  cases me with
  | true =>
    have (.intro x (.intro x1 x2)) := hm rfl
    rw [<- link_same x2] at x1
    refine .intro (p :: q) (.intro (Maj.mk (List.nodup_cons.2 (.intro c.other c.nodup)) ?_ ?_) ?_)
    . intro y hy; rcases List.mem_cons.1 hy with (h | h)
      . rw [h]; exact x1
      . exact c.sub y h
    . simp only [ite_true] at n; simp only [List.length_cons]; omega
    . intro y hy; rcases List.mem_cons.1 hy with (h | h)
      . rw [h]; exact hp
      . exact old y h
  | false =>
    refine .intro q (.intro (Maj.mk c.nodup c.sub ?_) old)
    simp only [Bool.false_eq_true, ite_false] at n; omega

/-- What a primary knows to be settled is held by a majority, itself included when it is a member. -/
private theorem settled_held {g : Start} {s : St} (I : Inv g s) (p : Dir) (i : Nat) {m : List Dir}
    (n1 : num (s.rep p).e) (n2 : num (s.rep p).h) (h : Settled g m s p i) (hm : Lists g.m ((s.rep p).log.take i) m)
    (i2 : i <= (s.rep p).log.length) : (s.rep p).leads /\ exists l, s.line (s.rep p).h = some l /\ (s.rep p).log = l.log /\
      Held g.m (note s p i).line (ackOf (note s p i)) (s.rep p).h i l := by
  have (.intro q (.intro me (.intro l0 (.intro hr0 (.intro nl (.intro nb (.intro ni (.intro n (.intro hq (.intro hme c)))))))))) := h
  rw [settled_val me nl n1 n2 nb ni (count_num hq n) n, istrue] at c
  have hl : (s.rep p).leads := c.1
  have (.intro he (.intro l (.intro hr (.intro ho lo)))) := I.lead p hl
  rw [<- he] at hr
  have same : l0 = l := by rw [hr0] at hr; injection hr
  subst same
  have i1 : l0.pre.length <= i := by have := c.2.2.1; omega
  have c := And.intro c.2.1 c.2.2.2
  have (.intro v (.intro mv av)) := count_maj (all := fun v => ackOf (note s p i) v (s.rep p).h i) hq hme c.2.2
    (.intro i (.intro (Nat.le_refl _) (by show In (Ack.mk p (s.rep p).h (s.rep p).h _) (Ack.mk p (s.rep p).e (s.rep p).h _ :: s.acks); rw [he]; exact List.mem_cons_self ..)))
    (fun x v b => by
      have (.intro f (.intro k (.intro n (.intro id (.intro b1 (.intro b2 (.intro b0 (.intro b3 (.intro b4 (.intro b6 (.intro b7 (.intro b8 b5)))))))))))) := b
      rw [spoken b6 b0 b7 b8, counts_val _ n1 b3 b4, istrue] at b5
      have e := Int.ofNat.inj (of_decide_eq_true b5.1).2.2.2
      have b2 := b2 (of_decide_eq_true b5.1).2.2.1.symm
      subst e; rw [b5.2.1, b5.2.2, <- he] at b2; exact .intro n (.intro b1 (List.mem_cons_of_mem _ b2)))
  exact .intro hl (.intro l0 (.intro hr (.intro lo (.intro hr (.intro (by rw [<- lo]; exact i2) (.intro i1
    (.intro m (.intro v (.intro (by rw [<- lo]; exact hm) (.intro mv av))))))))))
/-- The same for its whole log. -/
private theorem settled_whole {g : Start} {s : St} (I : Inv g s) (p : Dir) {m : List Dir}
    (n1 : num (s.rep p).e) (n2 : num (s.rep p).h) (h : Settled g m s p (s.rep p).log.length) (hm : Lists g.m (s.rep p).log m) :
    (s.rep p).leads /\ exists l, Held g.m (noteAll s p).line (ackOf (noteAll s p)) (s.rep p).h (s.rep p).log.length l := by
  have (.intro hl (.intro l (.intro _ (.intro _ k)))) := settled_held I p _ n1 n2 h (by rw [List.take_length]; exact hm) (Nat.le_refl _)
  exact .intro hl (.intro l k)

/-- An open announcement is at some place in the log, and no list was made after it. -/
private theorem pending_at (m : List Dir) (l : List Entry) (k : List Dir) (h : pendingOf l = some k) :
    exists (i : Nat) (a : Entry), l[i]? = some a /\ a.kind = .announce k /\ listOf m l = listOf m (l.take i) := by
  have key : forall n, n <= l.length -> forall k, pendingOf (l.take n) = some k ->
      exists (i : Nat) (a : Entry), l[i]? = some a /\ a.kind = .announce k /\ listOf m (l.take n) = listOf m (l.take i) := by
    intro n
    induction n with
    | zero => intro _ k h; simp [pendingOf] at h
    | succ n ih =>
      intro hn k h
      have e : l[n]? = some l[n] := List.getElem?_eq_getElem (by omega)
      have q : listOf m (l.take (n + 1)) = (match l[n].kind with | .members k => k | _ => listOf m (l.take n)) := by
        rw [(List.take_append_getElem (by omega)).symm]; unfold listOf; rw [List.foldl_append]; rfl
      rw [pending_step l n _ e] at h
      cases z : l[n].kind with
      | write y =>
        rw [z] at h q
        have (.intro i (.intro a (.intro h2 (.intro h3 h4)))) := ih (by omega) k h
        exact .intro i (.intro a (.intro h2 (.intro h3 (by rw [q]; exact h4))))
      | announce y => rw [z] at h q; injection h with h; subst h; exact .intro n (.intro _ (.intro e (.intro z q)))
      | members y => rw [z] at h; exact absurd h (by simp)
  have t := key l.length (Nat.le_refl _) k (by rw [List.take_length]; exact h)
  rw [List.take_length] at t; exact t

/-- The list before the last change differs from the one that holds by one member at most. -/
private theorem near_before {g : Start} {s : St} (I : Inv g s) (p : Dir) : Near (listOf g.m (s.rep p).log) (beforeOf g.m (s.rep p).log) := by
  have tx : (s.rep p).log.take (s.rep p).log.length = (s.rep p).log := List.take_length
  rcases last_change g.m (s.rep p).log (s.rep p).log.length (Nat.le_refl _) with (h | h)
  . have a := h.1 _ (Nat.le_refl _); rw [tx] at a; rw [a.1, a.2]; exact Or.inl rfl
  . have (.intro i (.intro a (.intro c (.intro h1 (.intro h2 (.intro h3 (.intro h4 _))))))) := h
    have e := h4 _ h1 (Nat.le_refl _); rw [tx] at e
    have (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ (.intro _ q))))))) := change_home I.pic (I.rep p).part h2 h3
    rw [e.1, e.2]; exact near_symm q.1

/-- A later epoch, which is no epoch that v has led: a fence, or the first half of a promise or a candidacy. -/
private theorem inv_raise {g : Start} {s : St} (I : Inv g s) (v : Dir) (w : Int) (h : (s.rep v).e < w) :
    Inv g { s with rep := seat s.rep v (raised (s.rep v) w) } := by
  have k := I.rep v
  apply inv_rep I v (raised (s.rep v) w) ?_ (Int.le_of_lt h) (Or.inr (.intro rfl (Nat.le_refl _))) ?_
  . exact RepOk.mk k.part k.low (Int.le_trans k.le (Int.le_of_lt h)) (Int.le_trans k.pos (Int.le_of_lt h)) (Int.le_trans k.led (Int.le_of_lt h))
  . intro q; have q : (s.rep v).led = w := q; have := k.led; omega

private theorem inv_stand {g : Start} {s : St} (I : Inv g s) (v : Dir) (w : Int) (h : (s.rep v).e < w) :
    Inv g { s with rep := seat s.rep v (raised (s.rep v) w)
                   asks := Ask.mk w v (s.rep v).h (s.rep v).log :: s.asks
                   proms := Prom.mk w v v (s.rep v).h (s.rep v).log.length :: s.proms } := by
  have k := I.rep v
  have J := inv_raise I v w h
  have here : (seat s.rep v (raised (s.rep v) w) v).e = w := by rw [seat_same]; rfl
  have none : forall a, In a s.asks -> a.w = w -> a.c = v -> False := by
    intro a ha e c; have i := (I.ask a ha).2.1; rw [c] at i; omega
  have cases : forall w2 c2 v2 b2 n2, In (Prom.mk w2 c2 v2 b2 n2) (Prom.mk w v v (s.rep v).h (s.rep v).log.length :: s.proms) ->
      (w2 = w /\ c2 = v /\ v2 = v /\ b2 = (s.rep v).h /\ n2 = (s.rep v).log.length) \/ promOf s w2 c2 v2 b2 n2 := by
    intro w2 c2 v2 b2 n2 h
    rcases List.mem_cons.1 h with (h | h)
    . left; injection h with h1 h2 h3 h4 h5; exact .intro h1 (.intro h2 (.intro h3 (.intro h4 h5)))
    . exact Or.inr h
  refine Inv.mk (pic_more J.pic (fun _ _ _ h => h) (fun _ _ _ _ _ h => List.mem_cons_of_mem _ h) ?_ ?_) J.rep J.own J.lead ?_
    ?_ ?_ J.ack J.gift J.ann J.done J.floor J.disk (fun p hp => .intro (J.root p hp).1 (fun x d b n h => by
      rcases cases _ _ _ _ _ h with (q | q)
      . have := (I.root p hp).1; rw [q.2.2.1] at this; show s.low <= x; omega
      . exact (I.root p hp).2 _ _ _ _ q))
  . intro u e k w2 c2 b2 n2 ha hp l
    rcases cases _ _ _ _ _ hp with (q | q)
    . rw [q.2.2.1] at ha; rw [q.2.2.2.1, q.2.2.2.2]; exact (I.ack v e k ha).1
    . exact I.pic.order u e k w2 c2 b2 n2 ha q l
  . intro w2 c2 d2 u b2 n2 b3 n3 h1 h2
    rcases cases _ _ _ _ _ h1 with (q | q) <;> rcases cases _ _ _ _ _ h2 with (p | p)
    . rw [q.2.1, p.2.1]
    . have := (I.prom _ _ _ _ _ p).1; rw [q.2.2.1] at this; omega
    . have := (I.prom _ _ _ _ _ q).1; rw [p.2.2.1] at this; omega
    . exact I.pic.once _ _ _ _ _ _ _ _ q p
  . intro a ha; rcases List.mem_cons.1 ha with (q | q)
    . rw [q]; exact .intro (by have := k.pos; show 1 <= w; omega) (.intro (by show w <= _; rw [here]; exact Int.le_refl _)
        (.intro (by have := k.le; show (s.rep v).h < w; omega) (List.mem_cons_self ..)))
    . have i := J.ask a q; exact .intro i.1 (.intro i.2.1 (.intro i.2.2.1 (List.mem_cons_of_mem _ i.2.2.2)))
  . intro a b ha hb e1 e2
    rcases List.mem_cons.1 ha with (q | q) <;> rcases List.mem_cons.1 hb with (r | r)
    . rw [q, r]
    . rw [q] at e1 e2; exact (none b r e1.symm e2.symm).elim
    . rw [r] at e1 e2; exact (none a q e1 e2).elim
    . exact I.one a b q r e1 e2
  . intro w2 c2 v2 b2 n2 h
    rcases cases _ _ _ _ _ h with (q | q)
    . rw [q.1, q.2.1, q.2.2.1, q.2.2.2.1, q.2.2.2.2]
      exact .intro (by rw [here]; exact Int.le_refl _) (.intro _ (.intro (List.mem_cons_self ..) (.intro rfl (.intro rfl (.intro rfl rfl)))))
    . have i := J.prom _ _ _ _ _ q; have (.intro a ha) := i.2
      exact .intro i.1 (.intro a (.intro (List.mem_cons_of_mem _ ha.1) ha.2))

/-- A role that is forgotten, or a majority that has followed. -/
private theorem inv_mark {g : Start} {s : St} (I : Inv g s) (v : Dir) (l o : Int) (h : l = -1 \/ l = (s.rep v).led) :
    Inv g { s with rep := seat s.rep v { s.rep v with led := l, opened := o } } := by
  have k := I.rep v
  apply inv_rep I v { s.rep v with led := l, opened := o } (RepOk.mk k.part k.low k.le k.pos (by
      have a := k.pos; have b := k.led; show l <= (s.rep v).e; omega)) (Int.le_refl _)
    (Or.inr (.intro rfl (Nat.le_refl _)))
  . intro q; have q : l = (s.rep v).e := q
    rcases h with (h | h)
    . have := k.pos; omega
    . exact I.lead v (show (s.rep v).led = (s.rep v).e by omega)

/-- What is lost at a power failure is nothing for which v has answered, and nothing from before its history. -/
private theorem inv_lose {g : Start} {s : St} (I : Inv g s) (v : Dir) (j : Nat) (ha : forall a, In a s.acks -> a.v = v -> a.h = (s.rep v).h -> a.n <= j)
    (hp : forall l, s.line (s.rep v).h = some l -> l.pre.length <= j) :
    Inv g { s with rep := seat s.rep v { s.rep v with log := (s.rep v).log.take j, led := -1, opened := -1 } } := by
  have k := I.rep v; have pos := k.pos
  apply inv_seat I v { s.rep v with log := (s.rep v).log.take j, led := -1, opened := -1 } ?_ (Int.le_refl _) (Int.le_refl _) ?_ ?_
  . refine RepOk.mk ?_ k.low k.le k.pos (by show -1 <= (s.rep v).e; omega)
    rcases k.part with (o | o)
    . exact Or.inl (.intro o.1 (by show (s.rep v).log.take j = []; rw [o.2]; exact List.take_nil))
    . have (.intro r (.intro r1 (.intro r2 r3))) := o
      refine Or.inr (.intro r (.intro r1 (.intro ((List.take_prefix ..).trans r2) ?_)))
      show r.pre.length <= ((s.rep v).log.take j).length
      rw [List.length_take]; exact Nat.le_min.2 (.intro (hp r r1) r3)
  . intro e n h
    have c := (I.ack v e n h).1
    show Cov (s.rep v).h ((s.rep v).log.take j).length e n
    have (.intro m (.intro m1 m2)) := h
    have a := ha _ m2 rfl
    rw [List.length_take]; unfold Cov at c |-
    rcases c with (c | c)
    . exact Or.inl c
    . have a : m <= j := a c.1.symm
      exact Or.inr (.intro c.1 (by have := c.2; omega))
  . intro q; have q : (-1 : Int) = (s.rep v).e := q; omega

/-- The next entry goes to the log it was planned for: it is the one that this log has at that place. -/
private theorem inv_take {g : Start} {s : St} (I : Inv g s) (v : Dir) (f : Int) (l : Line) (a : Entry) (hl : s.line f = some l)
    (ha : l.log[(s.rep v).log.length]? = some a) (free : Not (s.rep v).leads) (h0 : 0 <= (s.rep v).h) (he : a.ep = (s.rep v).h) :
    Inv g { s with rep := seat s.rep v { s.rep v with log := (s.rep v).log ++ [a] } } := by
  have k := I.rep v
  have (.intro d (.intro d1 (.intro d2 (.intro d3 _)))) := home I.pic _ f rfl l _ a hl ha
  rw [he] at d1
  have (.intro r (.intro r1 (.intro r2 r3))) :
      exists r, s.line (s.rep v).h = some r /\ (s.rep v).log <+: r.log /\ r.pre.length <= (s.rep v).log.length := by
    rcases k.part with (o | o)
    . omega
    . exact o
  have e : r = d := by rw [r1] at d1; injection d1
  subst e
  have lt := lt_of_get d3
  have px : (s.rep v).log ++ [a] <+: r.log := by
    have e1 : (s.rep v).log = r.log.take (s.rep v).log.length := List.prefix_iff_eq_take.1 r2
    have e2 := List.take_append_getElem lt
    rw [List.getElem?_eq_getElem lt] at d3; injection d3 with d3
    rw [d3, <- e1] at e2; rw [e2]; exact List.take_prefix ..
  apply inv_rep I v { s.rep v with log := (s.rep v).log ++ [a] } ?_ (Int.le_refl _) ?_ (fun q => absurd q free)
  . exact RepOk.mk (Or.inr (.intro r (.intro r1 (.intro px (by rw [List.length_append]; omega))))) k.low k.le k.pos k.led
  . exact Or.inr (.intro rfl (by show ((s.rep v).log ++ [a]).length >= _; rw [List.length_append]; omega))

private theorem inv_rename {g : Start} {s : St} (I : Inv g s) (v : Dir) (f : Int) (l : Line) (hl : s.line f = some l)
    (hf : f = (s.rep v).e) (free : Not (s.rep v).leads) (no : Not ((s.rep v).h = f)) (hb : l.base = (s.rep v).h) (hn : l.pre.length = (s.rep v).log.length) :
    Inv g { s with rep := seat s.rep v { s.rep v with h := f } } := by
  have k := I.rep v
  have le := k.le; have low := k.low
  have same : (s.rep v).log = l.pre := by
    have p := I.pic.part f l hl
    rw [hb] at p
    rcases k.part with (o | o)
    . rw [o.2] at hn |-; exact (List.length_eq_zero_iff.1 hn).symm
    . have (.intro r (.intro r1 (.intro r2 _))) := o
      rcases p with (p | p)
      . have := I.pic.pos _ r r1; omega
      . have (.intro t (.intro t1 (.intro t2 _))) := p
        rw [r1] at t1; injection t1 with t1; subst t1
        rw [List.prefix_iff_eq_take.1 r2, List.prefix_iff_eq_take.1 t2, hn]
  apply inv_rep I v { s.rep v with h := f } ?_ (Int.le_refl _) (Or.inl (by show f > (s.rep v).h; omega)) (fun q => absurd q free)
  . refine RepOk.mk (Or.inr (.intro l (.intro hl (.intro ?_ (by show l.pre.length <= (s.rep v).log.length; omega)))))
      (by show -1 <= f; omega) (by show f <= (s.rep v).e; omega) k.pos k.led
    show (s.rep v).log <+: l.log; rw [same]; exact I.pic.grow f l hl

private theorem inv_install {g : Start} {s : St} (I : Inv g s) (v : Dir) (c : Gift) (hc : In c s.gifts) (free : Not (s.rep v).leads) (h1 : (s.rep v).e <= c.e)
    (h2 : c.h > (s.rep v).h \/ (c.h = (s.rep v).h /\ (c.x.length : Int) >= (s.rep v).n)) :
    Inv g { s with rep := seat s.rep v { s.rep v with e := c.e, h := c.h, log := c.x } } := by
  have k := I.rep v; have pos := k.pos
  have i := I.gift c hc
  unfold Rep.n at h2
  apply inv_rep I v { s.rep v with e := c.e, h := c.h, log := c.x } (RepOk.mk i.1 (by show -1 <= c.h; omega) i.2.2 (by show 0 <= c.e; omega)
    (Int.le_trans k.led h1)) h1 ?_ (fun q => absurd (show (s.rep v).led = (s.rep v).e by have q : (s.rep v).led = c.e := q; have := k.led; omega) free)
  . show c.h > (s.rep v).h \/ (c.h = (s.rep v).h /\ c.x.length >= (s.rep v).log.length); omega

private theorem changes_none {l : List Entry} (h : changesOf l = 0) (i : Nat) (a : Entry) (k : List Dir) (ha : l[i]? = some a) :
    Not (a.kind = .members k) := by
  intro e
  have n := List.filter_eq_nil_iff.1 (List.length_eq_zero_iff.1 h) a (List.mem_of_getElem? ha)
  simp [e] at n

/-- What pair-p says about the group. -/
private theorem pair_means {g : Start} {l : List Entry} {p : Dir} (hm : Me g (listOf g.m l) p true)
    (t : (g.m.length : Int) = 2 /\ (changesOf l : Int) = 0 /\ (pendingOf l).isSome = false) : g.m.length = 2 /\ In p g.m /\ Quiet l := by
  have quiet : Quiet l := by
    refine .intro ?_ (changes_none (by omega))
    have t3 := t.2.2; cases z : pendingOf l with
    | none => rfl
    | some y => rw [z] at t3; exact absurd t3 (by simp)
  have (.intro x (.intro x1 x2)) := hm rfl
  rw [<- link_same x2] at x1
  have q := quiet_lists g.m quiet (Nat.le_refl l.length); rw [List.take_length] at q
  rw [q.1] at x1; exact .intro (by omega) (.intro x1 quiet)

/-- The survivor of a pair has everything that was acknowledged. -/
private theorem pair_has {g : Start} {s : St} (I : Inv g s) (p : Dir) (two : g.m.length = 2) (mem : In p g.m) (q : Quiet (s.rep p).log)
    (d : Done) (hd : In d s.done) : d.x <+: (s.rep p).log := by
  have (.intro r (.intro h1 h2)) := I.done d hd
  have z := I.pic.pos _ r h1.1
  have k0 := I.rep p; have le := k0.le; have pos := k0.pos
  have t := (quiet_has I.pic (w := d.e + (s.rep p).e + 1) (fun w2 _ c b x h e n r hh l => elected_has I.pic _ w2 rfl c b x h e n r hh l)
    (Survivor.mk (by omega) k0.part two mem q (fun e n a _ => (I.ack p e n a).1)) _ d.e rfl _ r h1 (by omega)).2
  rw [h2, <- t.same]; exact List.take_prefix ..

private theorem fence_up {e w r : Int} (h1 : num e) (h2 : num w)
    (q : db_replica_rule_fence_epoch (AVal.int e) (AVal.int w) = AVal.int r) (ok : Not (r = -1)) : e < r := by
  rw [fence_val h1 h2] at q; injection q with q; subst q
  split at ok <;> rename_i c
  . exact absurd rfl ok
  . simp only [c, ite_false]; split <;> omega

private theorem next_up {e m r : Int} (h1 : num e) (h2 : num m) (h3 : num (m + 1))
    (q : db_replica_rule_next_epoch (AVal.int e) (AVal.int m) = AVal.int r) (ok : Not (r = -1)) : e < r := by
  rw [next_val h1 h2 h3.2] at q; injection q with q; subst q
  revert ok; repeat (first | omega | split)

private theorem pending_none {l : List Entry} (h : (pendingOf l).isSome = false) : pendingOf l = none := by
  cases z : pendingOf l with
  | none => rfl
  | some y => rw [z] at h; exact absurd h (by simp)

/-- Whatever v does for group g, it is in this group at that moment: by itself it does nothing else, and a message has been asked. -/
private theorem step_here {g : Start} {here : Int} {v : Dir} {s t : St} (h : Step g here v s t) : here = g.gid := by
  cases h with
  | promise _ _ want k1 k2 k3 k4 a same ha nl n1 n2 n3 n4 n5 n6 q =>
    rw [speaks_val k1 k2 k3 k4, promise_val _ same nl n1 n2 n3 n4 n5 n6, istrue] at q; exact (of_decide_eq_true q.1).2.2.1.symm
  | take _ _ want k1 k2 k3 k4 f op l i a hl ha no nl n1 n2 n3 n4 n5 n6 n7 q =>
    rw [speaks_val k1 k2 k3 k4, take_val _ nl n1 n2 n3 n4 n5 n6 n7] at q; injection q with q
    apply Classical.byContradiction; intro e
    rw [ite_eq_left (Or.inl (decide_eq_false (fun z => e z.2.2.1.symm)))] at q; exact absurd q (by decide)
  | rename _ _ want k1 k2 k3 k4 f l hl nl n1 n2 n3 n4 n5 n6 q =>
    rw [speaks_val k1 k2 k3 k4, take_val _ nl n1 n2 n3 n4 n5 n6 (by unfold num; omega)] at q; injection q with q
    apply Classical.byContradiction; intro e
    rw [ite_eq_left (Or.inl (decide_eq_false (fun z => e z.2.2.1.symm)))] at q; exact absurd q (by decide)
  | install _ _ want k1 k2 k3 k4 c hc nl n1 n2 n3 n4 n5 n6 q =>
    rw [speaks_val k1 k2 k3 k4, install_val _ nl n1 n2 n3 n4 n5 n6, istrue] at q; exact (of_decide_eq_true q.1).2.2.1.symm
  | _ => assumption

private theorem raise_up {e w r : Int} (h1 : num e) (h2 : num w)
    (q : db_replica_rule_raise_epoch (AVal.int e) (AVal.int w) = AVal.int r) (up : e < r) : r = e + 65536 /\ r < 1048575 := by
  rw [raise_val h1 h2] at q; injection q with q; subst q
  split at up <;> rename_i c
  . unfold num at h1; omega
  . split at up <;> rename_i d
    . rw [ite_eq_right c, ite_eq_left d]; omega
    . omega

private theorem inv_step {g : Start} {here : Int} {v : Dir} {s t : St} (I : Inv g s) (h : Step g here v s t) : Inv g t := by
  cases h with
  | fence _ _ _ want w n1 n2 q ok => exact inv_raise I _ w (fence_up n1 n2 q ok)
  | raise _ _ _ want w n1 n2 q up => exact inv_raise I _ w up
  | stand _ _ _ m w n1 n2 n3 q ok => exact inv_stand I _ w (next_up n1 n2 n3 q ok)
  | promise _ _ want k1 k2 k3 k4 a same ha nl n1 n2 n3 n4 n5 n6 q =>
    rw [speaks_val k1 k2 k3 k4, promise_val _ same nl n1 n2 n3 n4 n5 n6, istrue] at q
    have up : (s.rep v).e < a.w := by omega
    apply inv_prom (inv_raise I v a.w up) a ha
    . simp only [seat_same]; exact Int.le_refl _
    . intro e n ak _
      have i := I.ack v e n ak
      have (.intro r r1) := i.2.2
      have z := I.pic.pos e r r1
      have c := i.1; have q2 := q.2.2.2.2.2.2; unfold Cov Rep.n at *; omega
    . intro d b n p; exact absurd (I.prom _ _ _ _ _ p).1 (by omega)
    . intro hv; have := (I.root v hv).1; show s.low <= a.w; omega
  | lead _ _ _ a q r me mb pair ha hc n1 n2 n3 n4 n5 n6 n7 n8 hq hr hm hb c =>
    subst hc
    have w : (s.rep a.c).e = a.w /\ (s.rep a.c).h = a.b /\ (s.rep a.c).n = a.x.length /\
        ((me = true /\ ((listOf g.m (s.rep a.c).log).length : Int) < 2 * (q.length + 1)) \/
          (pendingOf (s.rep a.c).log = none /\ mb = true /\ ((beforeOf g.m (s.rep a.c).log).length : Int) < 2 * (r.length + 1))) := by
      rw [won_val me _ mb (count_num hq n7) n7 (count_num hr n8) n8, lead_val _ pair n1 n2 n3 n4 n5 n6] at c; injection c with c
      split at c
      . exact absurd c (by decide)
      . rename_i x; have x := Classical.not_not.1 (fun h => x (Or.inr (Or.inr h)))
        refine .intro x.1 (.intro x.2.1 (.intro x.2.2 ?_))
        split at c
        . rename_i y; rcases of_decide_eq_true y with (y | y)
          . exact Or.inl (.intro y.1 (by omega))
          . exact Or.inr (.intro (pending_none y.1) (.intro y.2.1 (by omega)))
        . split at c <;> exact absurd c (by decide)
    have i := I.ask a ha
    -- each promise for this epoch is about the log that the candidate still has
    have good : forall v, (exists b n, In (Prom.mk a.w a.c v b n) s.proms) ->
        promOf s (s.rep a.c).e a.c v (s.rep a.c).h (s.rep a.c).log.length := by
      intro v hv; have (.intro b (.intro n k)) := hv
      have (.intro z (.intro z1 (.intro z2 (.intro z3 (.intro z4 z5))))) := (I.prom _ _ _ _ _ k).2
      have e := I.one z a z1 ha z2 z3
      subst e; have w3 := w.2.2.1; unfold Rep.n at w3
      rw [w.1, w.2.1, show (s.rep z.c).log.length = z.x.length by omega, z4, z5]; exact k
    have me' : promOf s (s.rep a.c).e a.c a.c (s.rep a.c).h (s.rep a.c).log.length := good _ (.intro a.b (.intro a.x.length i.2.2.2))
    have voted : forall x v, Voted g s a x v -> promOf s (s.rep a.c).e a.c x (s.rep a.c).h (s.rep a.c).log.length := by
      intro x v hv
      have (.intro z (.intro b (.intro c (.intro n (.intro id (.intro h1 (.intro h0 (.intro h2 (.intro h7 (.intro h8 (.intro h3 (.intro h4 (.intro h5 h6)))))))))))) ) := hv
      rw [spoken h3 h0 h4 h5, vote_val _ h8 h7 n4 h2, istrue] at h6
      have e := Int.ofNat.inj (of_decide_eq_true h6.1).2.2.2
      have h1 := h1 (of_decide_eq_true h6.1).2.2.1.symm
      subst e; rw [Int.ofNat.inj h6.2.1, h6.2.2] at h1; exact good _ (.intro b (.intro n h1))
    have c1 : (s.rep a.c).h < (s.rep a.c).e := by omega
    have E : Elected g.m s.line (promOf s) (s.rep a.c).e a.c (s.rep a.c).h (s.rep a.c).log := by
      refine Elected.mk c1 (I.rep a.c).part ?_
      rcases w.2.2.2 with (y | y)
      . have (.intro v hv) := count_maj hq hm (by simp only [y.1, ite_true]; exact y.2) me' voted
        exact .intro _ (.intro v (.intro (Or.inl rfl) hv))
      . have (.intro v hv) := count_maj hr hb (by simp only [y.2.1, ite_true]; exact y.2.2) me' voted
        exact .intro _ (.intro v (.intro (Or.inr (.intro y.1 rfl)) hv))
    apply inv_new I a.c _ (by omega) ?_ c1 rfl E
    cases h : s.line (s.rep a.c).e with
    | none => rfl
    | some r =>
      exfalso
      have o := I.own _ r h
      rw [elected_once I.pic (I.pic.vote _ r h) E] at o; omega
  | write _ _ _ x me moving nl n1 n2 n3 q =>
    rw [store_val _ _ nl n1 n2 n3, istrue] at q
    exact inv_store I _ _ q.1 (fun _ h => by injection h) (fun _ h => by injection h)
  | announce _ _ _ x settled add n1 n2 hs q =>
    have a : settled = true := by
      cases settled with
      | true => rfl
      | false => rw [announce_val] at q; injection q with q; revert q; repeat (first | (intro q; omega) | split)
    have (.intro b (.intro i (.intro f (.intro m (.intro me (.intro nl (.intro k1 (.intro k2 (.intro k3 (.intro k4 k5)))))))))) := hs a
    rw [settled_val me nl n1 n2 k1 k2 k3 k4, istrue] at k5
    have hl : (s.rep v).leads := k5.1
    apply inv_store I _ _ hl (fun _ h => by injection h)
    intro c h; injection h with h; rw [<- h]
    cases add with
    | true => right; left; exact .intro rfl (fun y hy => List.mem_cons_of_mem _ hy)
    | false =>
      right; right
      have hx : In x (listOf g.m (s.rep v).log) := by
        apply Classical.byContradiction; intro no
        have e : (listOf g.m (s.rep v).log).contains x = false := by
          cases z : (listOf g.m (s.rep v).log).contains x with
          | false => rfl
          | true => exact absurd (List.contains_iff_mem.1 z) no
        rw [e, announce_val] at q; injection q with q
        split at q
        . exact absurd q (by decide)
        . simp at q
      have p1 := List.length_pos_of_mem hx
      refine .intro ?_ (fun y hy => List.mem_of_mem_erase hy)
      show (listOf g.m (s.rep v).log).length = ((listOf g.m (s.rep v).log).erase x).length + 1
      rw [List.length_erase_of_mem hx]; omega
  | change _ _ _ k settled ready quit n1 n2 hs hk q =>
    have a : settled = true := by cases settled <;> cases ready <;> cases quit <;> first | rfl | (revert q; decide)
    have (.intro hl h1) := settled_whole I _ n1 n2 (hs a) (Or.inl rfl)
    apply inv_store (inv_note I _ _ (Nat.le_refl _)) _ _ hl ?_ (fun _ h => by injection h)
    intro c h; injection h with h; rw [<- h]
    have (.intro i (.intro b (.intro b1 (.intro b2 b3)))) := pending_at g.m _ k hk
    exact .intro h1 (.intro (by rw [show listOf g.m ((note s v (s.rep v).log.length).rep v).log = _ from b3]; exact rep_ann I _ b1 b2)
      (Or.inl (by show Not (pendingOf (s.rep v).log = none); rw [hk]; simp)))
  | withdraw _ _ _ settled ready quit n1 n2 hs q =>
    have a : settled = true := by cases settled <;> cases ready <;> cases quit <;> first | rfl | (revert q; decide)
    have (.intro hl h1) := settled_whole I _ n1 n2 (hs a) (Or.inl rfl)
    apply inv_store (inv_note I _ _ (Nat.le_refl _)) _ _ hl ?_ (fun _ h => by injection h)
    intro c h; injection h with h; rw [<- h]; exact .intro h1 (.intro (Or.inl rfl) (Or.inr (Or.inr rfl)))
  | undo _ _ _ m settled n1 n2 hm hs q =>
    rw [undo_val, istrue] at q
    have no := pending_none q.2
    have (.intro hl h1) := settled_whole I _ n1 n2 (hs q.1) (hm.imp id (fun h => .intro no h))
    apply inv_store (inv_note I _ _ (Nat.le_refl _)) _ _ hl ?_ (fun _ h => by injection h)
    intro c h; injection h with h; rw [<- h]; exact .intro h1 (.intro (near_before I v) (Or.inr (Or.inl (.intro no rfl))))
  | take _ _ want k1 k2 k3 k4 f op l i a hl ha no nl n1 n2 n3 n4 n5 n6 n7 q =>
    rw [speaks_val k1 k2 k3 k4, take_val _ nl n1 n2 n3 n4 n5 n6 n7] at q; injection q with q
    split at q
    . exact absurd q (by decide)
    . try simp only [no, not_false_eq_true, ite_true] at q
      split at q
      . rename_i c
        have e : i = (s.rep v).log.length := by have := c.2.2; unfold Rep.n at this; omega
        subst e
        refine inv_take I v f l a hl ha (by rename_i z; exact fun h => z (Or.inr (Or.inl h))) c.1 ?_
        rcases I.disk _ l _ a hl ha with (d | d)
        . rw [<- d]; exact c.2.1
        . exfalso; rcases (I.rep v).part with (o | o)
          . have := o.1; omega
          . have (.intro r hr) := o; have := I.floor _ r hr.1; omega
      . exact absurd q (by decide)
  | rename _ _ want k1 k2 k3 k4 f l hl nl n1 n2 n3 n4 n5 n6 q =>
    rw [speaks_val k1 k2 k3 k4, take_val _ nl n1 n2 n3 n4 n5 n6 (by unfold num; omega)] at q; injection q with q
    split at q
    . exact absurd q (by decide)
    . rename_i a
      simp only [not_true, ite_false] at q
      split at q
      . split at q <;> exact absurd q (by decide)
      . rename_i b; split at q
        . rename_i c
          exact inv_rename I v f l hl (Classical.byContradiction (fun h => a (Or.inr (Or.inr h)))) (fun h => a (Or.inr (Or.inl h))) b c.1
            (by have := c.2; unfold Rep.n at this; omega)
        . exact absurd q (by decide)
  | answer _ _ _ i hi => exact inv_note I _ _ hi
  | acknowledge _ _ _ i n1 n2 i2 hs =>
    have (.intro hl (.intro l (.intro _ (.intro lo h1)))) := settled_held I v i n1 n2 hs (Or.inl rfl) i2
    have he := (I.lead v hl).1
    have O := inv_mark (inv_note I v i i2) v (s.rep v).led (s.rep v).e (Or.inr rfl)
    refine Inv.mk O.pic O.rep O.own O.lead O.ask O.one O.prom O.ack O.gift O.ann ?_ O.floor O.disk O.root
    intro d hd; rcases List.mem_cons.1 hd with (e | e)
    . have n : ((s.rep v).log.take i).length = i := by rw [List.length_take]; omega
      rw [he] at h1
      rw [e]; refine .intro l ?_
      show Held _ _ _ (s.rep v).e ((s.rep v).log.take i).length l /\ (s.rep v).log.take i = l.log.take ((s.rep v).log.take i).length
      rw [n]; exact .intro h1 (by rw [lo])
    . exact O.done d e
  | give _ _ _ fe fh fn n1 n2 n3 n4 n5 n6 q =>
    rw [give_val n1 n2 n3 n4 n5 n6, istrue] at q
    refine Inv.mk I.pic I.rep I.own I.lead I.ask I.one I.prom I.ack ?_ I.ann I.done I.floor I.disk I.root
    intro x hx; rcases List.mem_cons.1 hx with (e | e)
    . rw [e]; exact .intro (I.rep v).part (.intro q.2.2.2.1 (I.rep v).le)
    . exact I.gift x e
  | install _ _ want k1 k2 k3 k4 c hc nl n1 n2 n3 n4 n5 n6 q =>
    rw [speaks_val k1 k2 k3 k4, install_val _ nl n1 n2 n3 n4 n5 n6, istrue] at q
    exact inv_install I v c hc q.2.1 q.2.2.1 q.2.2.2.2
  | crash _ _ _ => exact inv_mark I v (-1) (-1) (Or.inl rfl)
  | lose _ _ _ j ha hp => exact inv_lose I v j ha hp

private theorem inv_fresh (g : Start) : Inv g fresh := by
  have na : forall v e n, Not (ackOf fresh v e n) := by intro v e n h; simp [ackOf, fresh] at h
  have np : forall w c v b n, Not (promOf fresh w c v b n) := by intro w c v b n h; simp [promOf, fresh] at h
  exact Inv.mk (Picture.mk nofun nofun nofun nofun nofun nofun (fun _ _ _ _ _ _ _ h _ _ => absurd h (na _ _ _))
      (fun _ _ _ _ _ _ _ _ h _ => absurd h (np _ _ _ _ _)) nofun)
    (fun _ => RepOk.mk (Or.inl (.intro rfl rfl)) (Int.le_refl _) (by show (-1 : Int) <= 0; omega) (Int.le_refl _) (by show (-1 : Int) <= 0; omega)) nofun (fun _ h => absurd h (show Not ((-1 : Int) = 0) by decide))
    (fun _ h => absurd h (by simp [fresh])) (fun _ _ h => absurd h (by simp [fresh])) (fun _ _ _ _ _ h => absurd h (np _ _ _ _ _))
    (fun _ _ _ h => absurd h (na _ _ _)) (fun _ h => absurd h (by simp [fresh])) nofun (fun _ h => absurd h (by simp [fresh]))
    nofun nofun (fun _ _ => .intro (by show (1 : Int) <= 0 + 1; omega) (fun _ _ _ _ h => absurd h (np _ _ _ _ _)))

/-- The group of a survivor begins like one that has elected its only member, which has then stored all entries of x. -/
private theorem inv_founded (g : Start) (c : Dir) (w : Int) (x : List Entry) (one : g.m = [c]) (hw : 1 <= w)
    (all : forall a : Entry, In a x -> a.disk < w /\ exists n, a.kind = .write n) : Inv g (founded c w (begun w x)) := by
  have line : forall v l, (founded c w (begun w x)).line v = some l -> v = w /\ l = Line.mk c (-1) [] (begun w x) := by
    intro v l h; unfold founded at h; by_cases e : v = w
    . subst e; simp only [lay_same] at h; injection h with h; exact .intro rfl h.symm
    . simp only [lay_other _ _ _ e] at h; exact absurd h (by simp)
  have rep : forall v, v = c \/ (founded c w (begun w x)).rep v = blank := by
    intro v; by_cases e : v = c
    . exact Or.inl e
    . right; simp only [founded]; exact seat_other _ _ _ e
  have rc : (founded c w (begun w x)).rep c = Rep.mk w w (begun w x) w (-1) := by simp only [founded]; exact seat_same ..
  have here : (founded c w (begun w x)).line w = some (Line.mk c (-1) [] (begun w x)) := by simp only [founded]; exact lay_same ..
  have entry : forall (i : Nat) (a : Entry), (begun w x)[i]? = some a -> (a.ep = w /\ a.disk < w) /\ exists n, a.kind = .write n := by
    intro i a h; have m := List.mem_of_getElem? h
    have (.intro b (.intro hb e)) := List.mem_map.1 m
    rw [<- e]; exact .intro (.intro rfl (all b hb).1) (all b hb).2
  have ack : forall v e n, ackOf (founded c w (begun w x)) v e n -> v = c /\ e = w /\ n <= (begun w x).length := by
    intro v e n h; have (.intro k (.intro hk h)) := h
    have h := List.mem_singleton.1 h; injection h with h1 h2 h3 h4; exact .intro h1 (.intro h2 (by omega))
  have prom : forall v d u b n, promOf (founded c w (begun w x)) v d u b n -> v = w /\ d = c /\ u = c /\ b = -1 /\ n = 0 := by
    intro v d u b n h; have h := List.mem_singleton.1 h; injection h with h1 h2 h3 h4 h5
    exact .intro h1 (.intro h2 (.intro h3 (.intro h4 h5)))
  have maj : Maj g.m [c] := by rw [one]; exact Maj.mk (by simp) (fun _ h => h) (by simp)
  have lists : listOf g.m (begun w x) = g.m := by
    rcases last_change g.m (begun w x) (begun w x).length (Nat.le_refl _) with (h | h)
    . have := h.1 _ (Nat.le_refl _); rw [List.take_length] at this; exact this.1
    . have (.intro i (.intro a (.intro k (.intro _ (.intro h2 (.intro h3 _)))))) := h
      have (.intro n hn) := (entry i a h2).2; rw [hn] at h3; exact absurd h3 (by simp)
  refine Inv.mk (Picture.mk ?_ ?_ ?_ ?_ ?_ ?_ ?_ ?_ ?_) ?_ ?_ ?_ ?_ ?_ ?_ ?_ (fun _ h => absurd h (by simp [founded])) ?_ ?_ ?_ ?_ ?_
  . intro v r h; have := (line v r h).1; omega
  . intro v r h; have l := line v r h; rw [l.1, l.2]; show (-1 : Int) < w; omega
  . intro v r h; rw [(line v r h).2]; exact Or.inl (.intro rfl rfl)
  . intro v r h; rw [(line v r h).2]; exact List.nil_prefix
  . intro v r i a h ha _; have l := line v r h; rw [l.2] at ha; rw [l.1]; exact (entry i a ha).1.1
  . intro v r h; have l := line v r h; rw [l.1, l.2]
    refine Elected.mk (by show (-1 : Int) < w; omega) (Or.inl (.intro rfl rfl)) (.intro g.m (.intro [c] (.intro (Or.inl rfl) (.intro maj ?_))))
    intro u hu; rw [List.mem_singleton.1 hu]; exact List.mem_singleton.2 rfl
  . intro v e n u d b k h1 h2 l; have := (ack v e n h1).2.1; have := (prom _ _ _ _ _ h2).1; omega
  . intro v d f u b n b2 n2 h1 h2; rw [(prom _ _ _ _ _ h1).2.1, (prom _ _ _ _ _ h2).2.1]
  . intro v r i a k h ha _ hk; rw [(line v r h).2] at ha; have (.intro n hn) := (entry i a ha).2; rw [hn] at hk; exact absurd hk (by simp)
  . intro v; rcases rep v with (h | h)
    . rw [h, rc]; exact RepOk.mk (Or.inr (.intro _ (.intro here (.intro (List.prefix_refl _) (Nat.zero_le _))))) (by show -1 <= w; omega)
        (Int.le_refl _) (by show 0 <= w; omega) (Int.le_refl _)
    . rw [h]; exact RepOk.mk (Or.inl (.intro rfl rfl)) (Int.le_refl _) (by show (-1 : Int) <= 0; omega) (Int.le_refl _) (by show (-1 : Int) <= 0; omega)
  . intro v l h; have q := line v l h; rw [q.1, q.2]; show w <= ((founded c w (begun w x)).rep c).h
    rw [rc]; exact Int.le_refl _
  . intro v h; rcases rep v with (e | e)
    . rw [e, rc]; exact .intro rfl (.intro _ (.intro here (.intro rfl rfl)))
    . rw [e] at h; exact absurd h (by unfold Rep.leads; decide)
  . intro a ha; have e := List.mem_singleton.1 ha; subst e
    refine .intro hw (.intro ?_ (.intro (by show (-1 : Int) < w; omega) (List.mem_singleton.2 rfl)))
    show w <= ((founded c w (begun w x)).rep c).e; rw [rc]; exact Int.le_refl _
  . intro a b ha hb _ _; rw [List.mem_singleton.1 ha, List.mem_singleton.1 hb]
  . intro v d u b n h; have p := prom _ _ _ _ _ h
    rw [p.1, p.2.1, p.2.2.1, p.2.2.2.1, p.2.2.2.2, rc]
    exact .intro (Int.le_refl _) (.intro _ (.intro (List.mem_singleton.2 rfl) (.intro rfl (.intro rfl (.intro rfl rfl)))))
  . intro v e n h; have a := ack v e n h
    rw [a.1, a.2.1, rc]; exact .intro (Or.inr (.intro rfl a.2.2)) (.intro (Int.le_refl _) (.intro _ here))
  . intro v l i a k h ha hk; rw [(line v l h).2] at ha; have (.intro n hn) := (entry i a ha).2; rw [hn] at hk; exact absurd hk (by simp)
  . intro d hd; have e := List.mem_singleton.1 hd; subst e
    refine .intro _ (.intro (.intro here (.intro (Nat.le_refl _) (.intro (Nat.zero_le _) (.intro g.m (.intro [c] (.intro ?_ (.intro maj ?_))))))) ?_)
    . left; show g.m = listOf g.m ((begun w x).take (begun w x).length); rw [List.take_length, lists]
    . intro u hu; rw [List.mem_singleton.1 hu]; exact .intro _ (.intro (Nat.le_refl _) (List.mem_singleton.2 rfl))
    . exact List.take_length.symm
  . intro v l h; rw [(line v l h).1]; exact Int.le_refl _
  . intro v l i a h ha; rw [(line v l h).2] at ha; exact Or.inr (entry i a ha).1.2
  . intro p hp; rw [one] at hp; rw [List.mem_singleton.1 hp, rc]
    exact .intro (by show w <= w + 1; omega) (fun v d b n h => by rw [(prom _ _ _ _ _ h).1]; exact Int.le_refl _)

private theorem inv_reach {g : Start} {s : St} (h : Reach g s) : Inv g s := by
  have (.intro n k) := h
  clear h
  induction n generalizing s with
  | zero =>
    rcases (k : First g s) with (k | k)
    . rw [k]; exact inv_fresh g
    . have (.intro c (.intro w (.intro x (.intro h1 (.intro h2 (.intro h3 h4)))))) := k
      rw [h3]; exact inv_founded g c w x h1 h2 h4
  | succ n ih => have (.intro r (.intro v (.intro a b))) := k; exact inv_step (ih a) b

/-! ### All groups together -/

private theorem put_same {a b : Type} [DecidableEq a] (f : a -> b) (x : a) (y : b) : put f x y x = y := by simp [put]
private theorem put_other {a b : Type} [DecidableEq a] (f : a -> b) (x : a) (y : b) {z : a} (h : Not (z = x)) : put f x y z = f z := by
  simp [put, h]

/-- What a step of v leaves as it is: the other replicas, and what was said. No epoch goes back, and v promises only later ones. -/
private structure Keeps (v : Dir) (s t : St) : Prop where
  other : forall x, Not (x = v) -> t.rep x = s.rep x
  up : (s.rep v).e <= (t.rep v).e
  done : forall d, In d s.done -> In d t.done
  prom : forall w c u b n, promOf t w c u b n -> promOf s w c u b n \/ (u = v /\ (s.rep v).e < w)

private theorem step_keeps {g : Start} {here : Int} {v : Dir} {s t : St} (h : Step g here v s t) : Keeps v s t := by
  have st : forall (k : Kind) (s : St), (forall x, Not (x = v) -> (store s v k).rep x = s.rep x) /\ ((store s v k).rep v).e = (s.rep v).e /\
      (store s v k).done = s.done /\ (store s v k).proms = s.proms := by
    intro k s; exact .intro (fun x h => seat_other _ _ _ h) (.intro (by show (seat s.rep v _ v).e = _; rw [seat_same]) (.intro rfl rfl))
  have keep : forall (k : Kind), Keeps v s (store s v k) := fun k =>
    Keeps.mk (st k s).1 (by rw [(st k s).2.1]; exact Int.le_refl _) (fun d h => by rw [(st k s).2.2.1]; exact h)
      (fun _ _ _ _ _ h => Or.inl (by unfold promOf at h |-; rw [(st k s).2.2.2] at h; exact h))
  have keep2 : forall (k : Kind), Keeps v s (store (noteAll s v) v k) := fun k =>
    Keeps.mk (st k (noteAll s v)).1 (by rw [(st k (noteAll s v)).2.1]; exact Int.le_refl _) (fun d h => by rw [(st k (noteAll s v)).2.2.1]; exact h)
      (fun _ _ _ _ _ h => Or.inl (by unfold promOf at h |-; rw [(st k (noteAll s v)).2.2.2] at h; exact h))
  have one : forall (r : Rep) (l : Int -> Option Line) (a : List Ask) (k : List Ack) (f : List Gift) (d : List Done), (s.rep v).e <= r.e ->
      (forall x, In x s.done -> In x d) -> Keeps v s (St.mk (seat s.rep v r) l a s.proms k f d s.low) := fun r l a k f d h h2 =>
    Keeps.mk (fun x n => seat_other _ _ _ n) (by show _ <= (seat s.rep v r v).e; rw [seat_same]; exact h) h2 (fun _ _ _ _ _ h => Or.inl h)
  have two : forall (r : Rep) (l : Int -> Option Line) (a : List Ask) (p : Prom), (s.rep v).e <= r.e -> p.v = v -> (s.rep v).e < p.w ->
      Keeps v s (St.mk (seat s.rep v r) l a (p :: s.proms) s.acks s.gifts s.done s.low) := fun r l a p h h2 h3 =>
    Keeps.mk (fun x n => seat_other _ _ _ n) (by show _ <= (seat s.rep v r v).e; rw [seat_same]; exact h) (fun _ h => h)
      (fun w c u b n h => by
        rcases List.mem_cons.1 h with (h | h)
        . right; rw [<- h] at h2 h3; exact .intro h2 h3
        . exact Or.inl h)
  cases h with
  | raise _ _ _ want w n1 n2 q up => exact one _ _ _ _ _ _ (Int.le_of_lt up) (fun _ h => h)
  | fence _ _ _ want w n1 n2 q ok => exact one _ _ _ _ _ _ (Int.le_of_lt (fence_up n1 n2 q ok)) (fun _ h => h)
  | stand _ _ _ m w n1 n2 n3 q ok => exact two _ _ _ _ (Int.le_of_lt (next_up n1 n2 n3 q ok)) rfl (next_up n1 n2 n3 q ok)
  | promise _ _ want k1 k2 k3 k4 a same ha nl n1 n2 n3 n4 n5 n6 q =>
    rw [speaks_val k1 k2 k3 k4, promise_val _ same nl n1 n2 n3 n4 n5 n6, istrue] at q
    exact two _ _ _ _ (by show _ <= a.w; omega) rfl (by show _ < a.w; omega)
  | lead => exact one _ _ _ _ _ _ (Int.le_refl _) (fun _ h => h)
  | write => exact keep _
  | announce => exact keep _
  | change => exact keep2 _
  | withdraw => exact keep2 _
  | undo => exact keep2 _
  | take => exact one _ _ _ _ _ _ (Int.le_refl _) (fun _ h => h)
  | rename => exact one _ _ _ _ _ _ (Int.le_refl _) (fun _ h => h)
  | answer => exact Keeps.mk (fun _ _ => rfl) (Int.le_refl _) (fun _ h => h) (fun _ _ _ _ _ h => Or.inl h)
  | acknowledge => exact one _ _ _ _ _ _ (Int.le_refl _) (fun _ h => List.mem_cons_of_mem _ h)
  | give => exact Keeps.mk (fun _ _ => rfl) (Int.le_refl _) (fun _ h => h) (fun _ _ _ _ _ h => Or.inl h)
  | install _ _ want k1 k2 k3 k4 c hc nl n1 n2 n3 n4 n5 n6 q =>
    rw [speaks_val k1 k2 k3 k4, install_val _ nl n1 n2 n3 n4 n5 n6, istrue] at q; exact one _ _ _ _ _ _ q.2.2.1 (fun _ h => h)
  | crash => exact one _ _ _ _ _ _ (Int.le_refl _) (fun _ h => h)
  | lose => exact one _ _ _ _ _ _ (Int.le_refl _) (fun _ h => h)

/-- What is known of the survivor of a pair and its two groups. -/
private structure HeirOk (w : World) (h : Heir) : Prop where
  home : w.at' h.c = some h.new
  old : In h.old w.sent
  new : In h.new w.sent
  diff : Not (h.old = h.new)
  only : h.new.m = [h.c]
  two : h.old.m.length = 2
  mem : In h.c h.old.m
  quiet : Quiet ((w.grp h.old).rep h.c).log
  pos : 1 <= h.w
  up : h.w <= ((w.grp h.new).rep h.c).e
  done : In (Done.mk h.w (begun h.w ((w.grp h.old).rep h.c).log)) (w.grp h.new).done
  prom : forall v d b n, promOf (w.grp h.new) v d h.c b n -> h.w <= v

private structure WInv (w : World) : Prop where
  reach : forall g, Reach g (w.grp g)
  off : forall g, Not (In g w.sent) -> w.grp g = fresh
  sent : forall v g, w.at' v = some g -> In g w.sent
  clean : forall v g, w.at' v = some g \/ (exists h, In h w.heirs /\ h.old = g /\ h.c = v) \/ ((w.grp g).rep v).e = 0
  heir : forall h, In h w.heirs -> HeirOk w h

/-- Group g goes from s to t by a step of v, or by nothing that says more than that, and v is in g. Nobody else notices. -/
private theorem heir_stays {w : World} {v : Dir} {g : Start} {t : St} (k : Keeps v (w.grp g) t) {h : Heir} (H : HeirOk w h)
    (no : h.old = g -> Not (h.c = v)) {at2 : Dir -> Option Start} (e : at2 h.c = some h.new) :
    HeirOk { w with at' := at2, grp := put w.grp g t } h := by
  have o : ((put w.grp g t) h.old).rep h.c = (w.grp h.old).rep h.c := by
    by_cases q : h.old = g
    . rw [q, put_same]; exact k.other _ (no q)
    . rw [put_other _ _ _ q]
  refine HeirOk.mk e H.old H.new H.diff H.only H.two H.mem (by show Quiet (((put w.grp g t) h.old).rep h.c).log; rw [o]; exact H.quiet) H.pos ?_ ?_ ?_
  . show h.w <= (((put w.grp g t) h.new).rep h.c).e
    by_cases q : h.new = g
    . have u := H.up; rw [q] at u |-; rw [put_same]
      by_cases r : h.c = v
      . have := k.up; rw [r] at u |-; omega
      . rw [k.other _ r]; exact u
    . rw [put_other _ _ _ q]; exact H.up
  . show In (Done.mk h.w (begun h.w (((put w.grp g t) h.old).rep h.c).log)) ((put w.grp g t) h.new).done
    rw [o]; by_cases q : h.new = g
    . have u := H.done; rw [q] at u |-; rw [put_same]; exact k.done _ u
    . rw [put_other _ _ _ q]; exact H.done
  . intro x d b n p
    have p : promOf ((put w.grp g t) h.new) x d h.c b n := p
    by_cases q : h.new = g
    . rw [q, put_same] at p
      rcases k.prom _ _ _ _ _ p with (r | r)
      . exact H.prom x d b n (by rw [q]; exact r)
      . have u := H.up; rw [q, r.1] at u; omega
    . rw [put_other _ _ _ q] at p; exact H.prom x d b n p

private theorem quiet_writes {l : List Entry} (q : Quiet l) (a : Entry) (h : In a l) : exists n, a.kind = .write n := by
  have (.intro i ha) := List.mem_iff_getElem?.1 h
  cases k : a.kind with
  | write n => exact .intro n rfl
  | members y => exact absurd k (q.2 i a y ha)
  | announce y =>
    exfalso
    have o : Not (pendingOf (l.take (i + 1)) = none) := by rw [pending_step l i a ha, k]; simp
    exact o (quiet_none q (lt_of_get ha))

/-- For its own group a directory meets what is there, and leaves what its step leads to. -/
private theorem met_own (w : World) (v : Dir) (g : Start) : met w v g g = w.grp g := by
  have e : seat (w.grp g).rep v ((w.grp g).rep v) = (w.grp g).rep := by
    funext x; unfold seat; split <;> rename_i h
    . rw [h]
    . rfl
  unfold met; rw [e]
private theorem moved_own (w : World) (v : Dir) (g : Start) (t : St) : moved w v g g t = put w.grp g t := by
  have e : forall r, seat (seat t.rep v r) v (t.rep v) = t.rep := by
    intro r; rw [seat_twice]; funext x; unfold seat; split <;> rename_i h
    . rw [h]
    . rfl
  funext x; unfold moved; simp only [put_same]; by_cases h : x = g
  . subst h; rw [put_same, put_same, e]
  . rw [put_other _ _ _ h, put_other _ _ _ h, put_other _ _ _ h]

private theorem winv_move {w t : World} (I : WInv w) (u : Unique t) (h : Move w t) : WInv t := by
  cases h with
  | send g =>
    exact WInv.mk I.reach (fun x n => I.off x (fun h => n (List.mem_cons_of_mem _ h))) (fun v x h => List.mem_cons_of_mem _ (I.sent v x h)) I.clean
      (fun h hh => by
        have H := I.heir h hh
        exact HeirOk.mk H.home (List.mem_cons_of_mem _ H.old) (List.mem_cons_of_mem _ H.new) H.diff H.only H.two H.mem H.quiet H.pos H.up H.done H.prom)
  | start v g hg n1 n2 n3 q =>
    have e0 : (w.now v).e = 0 := by
      rw [start_val _ _ n1 n2 n3] at q; injection q with q; split at q
      . split at q <;> exact absurd q (by decide)
      . split at q
        . rename_i c; exact c.1
        . exact absurd q (by decide)
    have st : Step g g.gid v (w.grp g) { w.grp g with rep := seat (w.grp g).rep v { (w.grp g).rep v with led := -1, opened := -1 } } := .crash _ rfl _ v
    have k := step_keeps st
    have r0 : forall x, (({ w.grp g with rep := seat (w.grp g).rep v { (w.grp g).rep v with led := -1, opened := -1 } } : St).rep x).e =
        ((w.grp g).rep x).e := by
      intro x; by_cases e : x = v
      . subst e; show (seat _ x _ x).e = _; rw [seat_same]
      . show (seat _ v _ x).e = _; rw [seat_other _ _ _ e]
    refine WInv.mk ?_ ?_ ?_ ?_ ?_
    . intro x; by_cases e : x = g
      . subst e; show Reach x (put w.grp x _ x); rw [put_same]
        have (.intro n r) := I.reach x; exact .intro (n + 1) (.intro _ (.intro v (.intro r st)))
      . show Reach x (put w.grp g _ x); rw [put_other _ _ _ e]; exact I.reach x
    . intro x n; have e : Not (x = g) := by intro e; subst e; exact n hg
      show put w.grp g _ x = fresh; rw [put_other _ _ _ e]; exact I.off x n
    . intro x y hx; have hx : put w.at' v (some g) x = some y := hx
      by_cases e : x = v
      . subst e; rw [put_same] at hx; injection hx with hx; subst hx; exact hg
      . rw [put_other _ _ _ e] at hx; exact I.sent x y hx
    . intro x y
      have ey : ((put w.grp g { w.grp g with rep := seat (w.grp g).rep v { (w.grp g).rep v with led := -1, opened := -1 } } y).rep x).e =
          ((w.grp y).rep x).e := by
        by_cases e : y = g
        . subst e; rw [put_same]; exact r0 x
        . rw [put_other _ _ _ e]
      show put w.at' v (some g) x = some y \/ _ \/ (_ : Int) = 0
      rw [ey]; by_cases e : x = v
      . subst e; by_cases f : y = g
        . subst f; exact Or.inl (put_same ..)
        . rcases I.clean x y with (c | c | c)
          . right; right; unfold World.now at e0; rw [c] at e0; exact e0
          . exact Or.inr (Or.inl c)
          . exact Or.inr (Or.inr c)
      . rw [put_other _ _ _ e]; exact I.clean x y
    . intro h hh; have H := I.heir h hh
      have no : Not (h.c = v) := by
        intro e; have a := H.home; rw [e] at a; unfold World.now at e0; rw [a] at e0
        have := H.up; have := H.pos; rw [e] at *; have e0 : ((w.grp h.new).rep v).e = 0 := e0; omega
      exact heir_stays k H (fun _ => no) (by rw [put_other _ _ _ no]; exact H.home)
  | act v g b s hb hg n1 n2 st =>
    have ag : b = g := u b g (I.sent v b hb) hg (step_here st)
    subst ag
    rw [met_own] at st; rw [moved_own]
    have a : w.at' v = some b := hb
    have k := step_keeps st
    refine WInv.mk ?_ ?_ I.sent ?_ ?_
    . intro x; by_cases e : x = b
      . subst e; show Reach x (put w.grp x _ x); rw [put_same]
        have (.intro n r) := I.reach x; exact .intro (n + 1) (.intro _ (.intro v (.intro r st)))
      . show Reach x (put w.grp b _ x); rw [put_other _ _ _ e]; exact I.reach x
    . intro x n; have e : Not (x = b) := by intro e; subst e; exact n hg
      show put w.grp b _ x = fresh; rw [put_other _ _ _ e]; exact I.off x n
    . intro x y; show _ \/ _ \/ ((put w.grp b s y).rep x).e = 0
      by_cases f : y = b
      . subst f; by_cases e : x = v
        . subst e; exact Or.inl a
        . rw [put_same, k.other _ e]; exact I.clean x y
      . rw [put_other _ _ _ f]; exact I.clean x y
    . intro h hh; have H := I.heir h hh
      refine heir_stays k H ?_ H.home
      intro e1 e2; have b := H.home; rw [e2, a] at b; injection b with b; exact H.diff (e1.trans b)
  | alone c g k f me other ha hk one hm n1 n2 n3 n4 n5 q r =>
    have hg := I.sent c g ha
    have gk : Not (g = k) := by intro e; subst e; exact hk hg
    have now : w.now c = (w.grp g).rep c := by unfold World.now; rw [ha]
    rw [now] at hm n1 n3 n4 n5 q r
    rw [pair_val _ _ n2 n3, alone_val _ _ n1 n4 n5, istrue] at q
    have q1 := of_decide_eq_true q.1
    rw [q1.1] at hm; have p := pair_means hm q1.2
    have fe : f = ((w.grp g).rep c).e + 1 := by
      rw [fence_val n1 (by unfold num; omega), ite_eq_right (by omega), ite_eq_right (by omega)] at r; injection r with r; exact r.symm
    have rc : (founded c f (begun f (w.now c).log)).rep c = Rep.mk f f (begun f (w.now c).log) f (-1) := by simp only [founded]; exact seat_same ..
    have grp : forall x, Not (x = k) -> put w.grp k (founded c f (begun f (w.now c).log)) x = w.grp x := fun x e => put_other _ _ _ e
    refine WInv.mk ?_ ?_ ?_ ?_ ?_
    . intro x; by_cases e : x = k
      . subst e; show Reach x (put w.grp x _ x); rw [put_same]
        exact .intro 0 (Or.inr (.intro c (.intro f (.intro (w.now c).log (.intro one (.intro (by omega) (.intro rfl
          (by
            rw [now]; intro a ha
            have J := inv_reach (I.reach g)
            have (.intro i hi) := List.mem_iff_getElem?.1 ha
            have (.intro d (.intro d1 (.intro _ (.intro d3 (.intro _ d5))))) := home_part J.pic (J.rep c).part hi
            have le := (J.rep c).le
            have dk := J.disk _ d i a d1 d3; have fl := J.floor _ d d1
            exact .intro (by omega) (quiet_writes p.2.2 a ha)))))))))
      . show Reach x (put w.grp k _ x); rw [grp x e]; exact I.reach x
    . intro x n; have e : Not (x = k) := by intro e; subst e; exact n (List.mem_cons_self ..)
      show put w.grp k _ x = fresh; rw [grp x e]; exact I.off x (fun h => n (List.mem_cons_of_mem _ h))
    . intro x y hx; have hx : put w.at' c (some k) x = some y := hx
      by_cases e : x = c
      . subst e; rw [put_same] at hx; injection hx with hx; subst hx; exact List.mem_cons_self ..
      . rw [put_other _ _ _ e] at hx; exact List.mem_cons_of_mem _ (I.sent x y hx)
    . intro x y; show put w.at' c (some k) x = some y \/ (exists h, In h (Heir.mk g k c f :: w.heirs) /\ _) \/ ((put w.grp k _ y).rep x).e = 0
      by_cases f2 : y = k
      . subst f2; by_cases e : x = c
        . subst e; exact Or.inl (put_same ..)
        . right; right; rw [put_same]; simp only [founded]; rw [seat_other _ _ _ e]; rfl
      . rw [grp y f2]; by_cases e : x = c
        . subst e; by_cases f3 : y = g
          . right; left; exact .intro _ (.intro (List.mem_cons_self ..) (.intro f3.symm rfl))
          . rcases I.clean x y with (d | d | d)
            . rw [ha] at d; injection d with d; exact absurd d.symm f3
            . have (.intro h hh) := d; exact Or.inr (Or.inl (.intro h (.intro (List.mem_cons_of_mem _ hh.1) hh.2)))
            . exact Or.inr (Or.inr d)
        . rw [put_other _ _ _ e]; rcases I.clean x y with (d | d | d)
          . exact Or.inl d
          . have (.intro h hh) := d; exact Or.inr (Or.inl (.intro h (.intro (List.mem_cons_of_mem _ hh.1) hh.2)))
          . exact Or.inr (Or.inr d)
    . intro h hh; rcases List.mem_cons.1 hh with (e | e)
      . subst e
        refine HeirOk.mk (put_same ..) (List.mem_cons_of_mem _ hg) (List.mem_cons_self ..) gk one p.1 p.2.1 ?_ (by show 1 <= f; omega) ?_ ?_ ?_
        . show Quiet ((put w.grp k _ g).rep c).log; rw [grp g gk]; exact p.2.2
        . show f <= ((put w.grp k _ k).rep c).e; rw [put_same, rc]; exact Int.le_refl _
        . show In (Done.mk f (begun f ((put w.grp k _ g).rep c).log)) (put w.grp k _ k).done
          rw [grp g gk, put_same, now]; exact List.mem_singleton.2 rfl
        . intro v d b n p; have p : promOf (put w.grp k _ k) v d c b n := p
          rw [put_same] at p; have p := List.mem_singleton.1 p; injection p with p; exact Int.le_of_eq p.symm
      . have H := I.heir h e
        have ne : Not (h.c = c) := by
          intro e2; have a := H.home; rw [e2, ha] at a; injection a with a
          have := H.only; rw [<- a] at this; rw [this] at p; exact absurd p.1 (by simp)
        have n1 : Not (h.new = k) := by intro e; rw [<- e] at hk; exact hk H.new
        have n2 : Not (h.old = k) := by intro e; rw [<- e] at hk; exact hk H.old
        refine HeirOk.mk (by show put w.at' c (some k) h.c = _; rw [put_other _ _ _ ne]; exact H.home) (List.mem_cons_of_mem _ H.old)
          (List.mem_cons_of_mem _ H.new) H.diff H.only H.two H.mem ?_ H.pos ?_ ?_ ?_
        . show Quiet ((put w.grp k _ h.old).rep h.c).log; rw [grp _ n2]; exact H.quiet
        . show h.w <= ((put w.grp k _ h.new).rep h.c).e; rw [grp _ n1]; exact H.up
        . show In (Done.mk h.w (begun h.w ((put w.grp k _ h.old).rep h.c).log)) (put w.grp k _ h.new).done; rw [grp _ n1, grp _ n2]; exact H.done
        . intro v d b n p; have p : promOf (put w.grp k _ h.new) v d h.c b n := p; rw [grp _ n1] at p; exact H.prom v d b n p

private theorem winv {w : World} (h : Happens w) (u : Unique w) : WInv w := by
  have (.intro n k) := h
  clear h
  induction n generalizing w with
  | zero =>
    have k : w = none_yet := k
    subst k; exact WInv.mk (fun g => .intro 0 (Or.inl rfl)) (fun _ _ => rfl) nofun (fun _ _ => Or.inr (Or.inr rfl)) nofun
  | succ n ih =>
    have (.intro r (.intro a b)) := k
    have more : forall g, In g r.sent -> In g w.sent := by
      intro g hg; cases b <;> first | exact hg | exact List.mem_cons_of_mem _ hg
    exact winv_move (ih (fun a b ha hb => u a b (more a ha) (more b hb)) a) u b

/-- In a group that began with one replica, which has promised no epoch before w, no epoch before w has a primary. -/
private theorem no_line_below {g : Start} {s : St} (I : Inv g s) {c : Dir} (one : g.m = [c]) {w : Int}
    (hp : forall v d b n, promOf s v d c b n -> w <= v) : forall (k : Nat) (e : Int), e.toNat = k -> forall r, s.line e = some r -> w <= e := by
  intro k
  induction k using Nat.strongRecOn with
  | ind k ih =>
    intro e he r hr
    have E := I.pic.vote e r hr
    have z := I.pic.pos e r hr
    have up := E.up
    rcases E.part with (p | p)
    . have (.intro L (.intro q (.intro hL (.intro mq pq)))) := E.won
      have l : L = [c] := by
        rw [p.2] at hL; rcases hL with (h | h)
        . rw [h, <- one]; rfl
        . rw [h.2, <- one]; rfl
      subst l
      have hc : In c q := by
        have m := mq.most; cases q with
        | nil => simp at m
        | cons y q => have := mq.sub y (List.mem_cons_self ..); rw [<- List.mem_singleton.1 this]; exact List.mem_cons_self ..
      exact hp _ _ _ _ (pq c hc)
    . have (.intro d (.intro hd _)) := p
      have := I.pic.pos _ d hd
      have := ih r.base.toNat (by omega) r.base rfl d hd; omega

-- BEGIN CLAIMS

/-- WHATEVER WAS ACKNOWLEDGED IS IN THE LOG OF EVERY PRIMARY OF THAT EPOCH OR A LATER ONE: for any number of members, and with
changes of the members, copies, crashes, late messages and lost disks in between. -/
theorem acknowledged_is_kept (g : Start) (s : St) (h : Reach g s) (d : Done) (hd : In d s.done) (p : Dir)
    (hp : (s.rep p).leads) (he : d.e <= (s.rep p).e) : d.x <+: (s.rep p).log := by
  have I := inv_reach h
  have (.intro r (.intro h1 h2)) := I.done d hd
  have (.intro e1 (.intro l (.intro l1 (.intro l2 lo)))) := I.lead p hp
  rw [lo]
  by_cases e : d.e = (s.rep p).e
  . have q := h1.1; rw [e, l1] at q; injection q with q; subst q
    rw [h2]; exact List.take_prefix ..
  . have z := I.pic.pos _ r h1.1
    have t := elected_has I.pic _ _ rfl _ _ _ (I.pic.vote _ l l1) d.e _ r h1 (by omega)
    rw [h2, <- t.same]
    exact (List.take_prefix ..).trans (I.pic.grow _ l l1)

/-- An epoch has one primary. -/
theorem an_epoch_has_one_primary (g : Start) (s : St) (h : Reach g s) (p q : Dir) (hp : (s.rep p).leads)
    (hq : (s.rep q).leads) (e : (s.rep p).e = (s.rep q).e) : p = q := by
  have I := inv_reach h
  have (.intro _ (.intro l (.intro l1 (.intro l2 _)))) := I.lead p hp
  have (.intro _ (.intro k (.intro k1 (.intro k2 _)))) := I.lead q hq
  rw [e, k1] at l1; injection l1 with l1; subst l1; rw [<- l2, k2]

/-- All that was ever acknowledged is one log: of two acknowledgements one says at least what the other one says. -/
theorem all_acknowledgements_agree (g : Start) (s : St) (h : Reach g s) (c d : Done) (hc : In c s.done) (hd : In d s.done) :
    c.x <+: d.x \/ d.x <+: c.x := by
  have I := inv_reach h
  -- it is enough to look at the one of the earlier epoch first
  have key : forall c d : Done, In c s.done -> In d s.done -> c.e <= d.e -> c.x <+: d.x \/ d.x <+: c.x := by
    intro c d hc hd he
    have (.intro r (.intro r1 r2)) := I.done c hc
    have (.intro t (.intro t1 t2)) := I.done d hd
    by_cases e : c.e = d.e
    . have q := r1.1; rw [e, t1.1] at q; injection q with q; subst q
      rw [r2, t2]
      by_cases l : c.x.length <= d.x.length
      . left; exact List.take_prefix_take_left l
      . right; exact List.take_prefix_take_left (by omega)
    . have z := I.pic.pos _ r r1.1
      have b := elected_has I.pic _ _ rfl _ _ _ (I.pic.vote _ t t1.1) c.e _ r r1 (by omega)
      left; rw [r2, <- b.same, t2]
      have q : t.pre.take c.x.length = (t.log.take d.x.length).take c.x.length := by
        rw [List.take_take, Nat.min_eq_left (Nat.le_trans b.len t1.2.2.1)]
        exact take_of_prefix (I.pic.grow _ t t1.1) b.len
      rw [q]; exact List.take_prefix ..
  by_cases l : c.e <= d.e
  . exact key c d hc hd l
  . exact (key d c hd hc (by omega)).symm

/-- A replica that only reads, because it is the last one of a pair, has everything that was acknowledged in its group. -/
theorem last_of_a_pair_reads_everything (g : Start) (s : St) (h : Reach g s) (p : Dir) (we wh wn : Int) (won me : Bool)
    (hm : Me g (listOf g.m (s.rep p).log) p me) (n1 : num (s.rep p).e) (n2 : num (s.rep p).h) (n3 : num (s.rep p).n)
    (n4 : num we) (n5 : num wh) (n6 : num wn) (n7 : num g.m.length) (n8 : num (changesOf (s.rep p).log))
    (q : db_replica_rule_lead_code (AVal.int (s.rep p).e) (AVal.int (s.rep p).h) (AVal.int (s.rep p).n) (AVal.int we) (AVal.int wh)
      (AVal.int wn) (aBool won)
      (db_replica_rule_pair_p (aBool me) (AVal.int g.m.length) (AVal.int (changesOf (s.rep p).log)) (aBool (pendingOf (s.rep p).log).isSome)) =
      AVal.int 1) (d : Done) (hd : In d s.done) : d.x <+: (s.rep p).log := by
  rw [pair_val _ _ n7 n8, lead_val _ _ n1 n2 n3 n4 n5 n6] at q; injection q with q
  split at q
  . exact absurd q (by decide)
  . split at q
    . exact absurd q (by decide)
    . split at q
      . rename_i c
        have c1 := of_decide_eq_true c.1
        rw [c1.1] at hm; have a := pair_means hm c1.2
        exact pair_has (inv_reach h) p a.1 a.2.1 a.2.2 d hd
      . exact absurd q (by decide)

/-- Any number of directories can start any number of groups, also with lists that overlap and at the same time. Each group is then one of
those above, and a directory has promised something in one group only: the one that it is in, or as a survivor the one that it has left. -/
theorem groups_do_not_mix (w : World) (h : Happens w) (u : Unique w) : (forall g, Reach g (w.grp g)) /\ forall (v : Dir) (g : Start),
    0 < ((w.grp g).rep v).e -> w.at' v = some g \/ exists h, In h w.heirs /\ h.old = g /\ h.c = v := by
  have I := winv h u
  refine .intro I.reach (fun v g l => ?_)
  rcases I.clean v g with (c | c | c)
  . exact Or.inl c
  . exact Or.inr c
  . omega

/-- So the first claim holds in each group while all of them are at work, and messages of one arrive at directories that are in another one
by then. This is the claim that is lost when speaks-p is asked only once for a connection. -/
theorem each_group_keeps_what_it_has_acknowledged (w : World) (h : Happens w) (u : Unique w) (g : Start) (d : Done) (hd : In d (w.grp g).done)
    (p : Dir) (hp : ((w.grp g).rep p).leads) (he : d.e <= ((w.grp g).rep p).e) : d.x <+: ((w.grp g).rep p).log :=
  acknowledged_is_kept g _ ((winv h u).reach g) d hd p hp he

/-- WHAT A PAIR HAS ACKNOWLEDGED IS IN THE LOG OF EVERY PRIMARY OF THE GROUP THAT ITS SURVIVOR HAS FOUNDED, whether or not the
operator was right about the other one, and also if that one goes on alone too. -/
theorem survivor_keeps_everything (w : World) (h : Happens w) (u : Unique w) (k : Heir) (hk : In k w.heirs) (d : Done)
    (hd : In d (w.grp k.old).done) (p : Dir) (hp : ((w.grp k.new).rep p).leads) :
    d.x.map Entry.kind <+: ((w.grp k.new).rep p).log.map Entry.kind := by
  have I := winv h u
  have H := I.heir k hk
  have J := inv_reach (I.reach k.new)
  have a := pair_has (inv_reach (I.reach k.old)) k.c H.two H.mem H.quiet d hd
  have (.intro _ (.intro l (.intro l1 _))) := J.lead p hp
  have b := acknowledged_is_kept k.new _ (I.reach k.new) _ H.done p hp (no_line_below J H.only H.prom _ _ rfl l l1)
  have c : (begun k.w ((w.grp k.old).rep k.c).log).map Entry.kind = ((w.grp k.old).rep k.c).log.map Entry.kind := by
    unfold begun; rw [List.map_map]; rfl
  exact (a.map Entry.kind).trans (by rw [<- c]; exact b.map Entry.kind)

/-- The steps lead somewhere: the run `story` goes through. At its end replica 2 leads epoch 2 with the new directory of the
replica that has lost its disk. Two of its three writes are acknowledged, the last one is only in its own log. -/
theorem a_group_works : (match after (start 5 [1, 2, 3]) fresh story with
    | none => false
    | some s => isLead (s.rep 2) && decide ((s.rep 2).e = 2) && decide (listOf [1, 2, 3] (s.rep 2).log = [4, 1, 2]) &&
        decide (s.done.map (fun d => d.e) = [2, 2, 1, 1, 1]) && decide (writesOf (s.rep 2).log = [7, 8, 9]) &&
        decide (s.done.map (fun d => writesOf d.x) = [[7, 8], [7], [7], [7], []])) = true := by decide

/-- A change that has left a list without a majority is taken back: in `addStory` one replica had added a second one, which is lost,
in `removeStory` three had removed one, and another one is lost. Both groups go on with the old list and all writes. -/
theorem a_change_is_taken_back : ((match after (start 5 [1]) fresh addStory with
    | none => false
    | some s => isLead (s.rep 1) && decide (listOf [1] (s.rep 1).log = [1]) &&
        decide (s.done.map (fun d => writesOf d.x) = [[7, 8], [7], [7], []])) &&
    (match after (start 5 [1, 2, 3]) fresh removeStory with
    | none => false
    | some s => isLead (s.rep 1) && decide (listOf [1, 2, 3] (s.rep 1).log = [1, 2, 3]) &&
        decide (s.done.map (fun d => writesOf d.x) = [[7], [], []]))) = true := by decide

/-- A power failure takes only what nobody has acknowledged: in `powerStory` that is write 8, although all three had it. -/
theorem a_power_failure_loses_nothing : (match after (start 5 [1, 2, 3]) fresh powerStory with
    | none => false
    | some s => isLead (s.rep 2) && decide (writesOf (s.rep 2).log = [7, 9]) && decide (writesOf (s.rep 3).log = [7, 9]) &&
        decide (s.done.map (fun d => writesOf d.x) = [[7, 9], [7], [7], []])) = true := by decide

/-- A pair goes on: at the end the survivor and a new directory are a group of two under a new id, with both writes. -/
theorem a_pair_goes_on : (match (deeds none_yet pairStory).map (fun w => w.grp (start 6 [2])) with
    | none => false
    | some s => isLead (s.rep 2) && decide ((s.rep 2).e = 2) && decide (listOf [2] (s.rep 2).log = [3, 2]) &&
        decide (s.done.map (fun d => writesOf d.x) = [[7, 8], [7], [7], [7]])) = true := by decide

end DbReplicaGroupProofs
