-- @alien-proof: proof-of-extracted
-- @alien-extraction-check: bench/verify/bound/check-bound-extraction.aln
/- Who may lead a replica group, who follows it and what it may store, proved over the shipped code
   (lib/db/dist_mods/replica_rule.aln).

   A replica has three numbers: e, the epoch it has promised, h, the epoch of the primary whose log it holds (-1 when it
   doesn't know), and n, the length of the log. The claims are the steps of one argument.
   - An epoch has one primary: a replica promises it once (`epoch_is_promised_once`), a candidate takes one that it hasn't promised yet
     (`candidate_takes_a_new_epoch`), a promise counts only for the one that it is for (`promise_answers_the_question`), and two primaries would
     share a voter (`primaries_share_a_voter`). A later epoch ends what it may do (`later_epoch_ends_the_role`).
   - Equal h means one log: an entry goes only to the log it was planned for (`entry_extends_its_own_log`), and h changes
     only with the whole log (`history_changes_with_the_whole_log`).
   - What a majority has taken in epoch k reaches every later primary: the two majorities share a member
     (`settled_log_meets_every_later_vote`), and it promises only to a log that has it too
     (`candidate_has_what_its_voter_has`).
   - Neither goes back while a copy arrives: its end looks at the promise and the log again
     (`copy_undoes_neither_promise_nor_log`).
   - The two majorities can come from lists that differ by one member. That is why two changes are never open at once, and why the
     last one can be taken back (`last_change_can_be_taken_back`).
   - A member is a directory of the group (`member_is_a_directory_of_the_group`), so a replica that has lost its disk, and with it
     what it has promised and stored, takes no part in this argument any more. Its new directory is another replica.
   The other claims say who is left out: outsiders, the last one of a group, and membership changes that no majority has
   heard of. Together the claims fix every answer of every function.

   Limits: these are the decisions, not the protocol. The argument itself is a theorem in DbReplicaGroupProofs.lean. No claim here says that a
   caller stores an answer before it sends it, that a count is the number of members who really have the log, that equal
   digests mean equal data, or that two directories never have the same id. In tests/db/distributed,
   alnr_history_model_test.aln searches the histories of groups of two and three with these functions, and
   alnr_disk_model_test.aln those of three to six directories with a lost disk. Nothing in lib/ calls the functions yet: until
   the cluster does, they protect nothing. Numbers are from -1 and below 2^59.
-/

-- BEGIN EXTRACTED BOUND
-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace DbReplicaRuleProofs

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

/-- Alien type: (led : Int) -> (e : Int) -> (base : Int) -> (start : Int) -> (n : Int) -> (fe : Int) -> (fh : Int) -> (fn : Int) -> (same : Bool) -> Int -/
def db_replica_rule_attach_code (__xal_var_led : AVal) (__xal_var_e : AVal) (__xal_var_base : AVal) (__xal_var_start : AVal) (__xal_var_n : AVal) (__xal_var_fe : AVal) (__xal_var_fh : AVal) (__xal_var_fn : AVal) (__xal_var_same : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_led) (aGuard (aIn61 __xal_var_e) (aGuard (aIn61 __xal_var_base) (aGuard (aIn61 __xal_var_start) (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_fe) (aGuard (aIn61 __xal_var_fh) (aGuard (aIn61 __xal_var_fn) (aRet61 (if aTruth (let __xal_or := (aNot (aFxEq __xal_var_led __xal_var_e)); if aTruth __xal_or then __xal_or else (aNot (aFxEq __xal_var_fe __xal_var_e))) then (AVal.int 0) else (if aTruth (aFxEq __xal_var_fh __xal_var_e) then (if aTruth (aFxLe __xal_var_fn __xal_var_n) then (AVal.int 2) else (AVal.int 0)) else (if aTruth (if aTruth (aFxEq __xal_var_fh __xal_var_base) then (if aTruth (aFxGe __xal_var_base (AVal.int 0)) then (aFxLe __xal_var_fn __xal_var_start) else (if aTruth (aFxEq __xal_var_fn __xal_var_start) then (let __xal_or := (aFxEq __xal_var_start (AVal.int 0)); if aTruth __xal_or then __xal_or else __xal_var_same) else AVal.nil)) else AVal.nil) then (AVal.int 1) else (AVal.int 0)))))))))))))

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
    _root_.DbReplicaRuleProofs.db_replica_rule_epoch_limit = _root_.AlienTypedPrelude.aOfI64 (db_replica_rule_epoch_limit) := by
  have __xal_he0 : (_root_.Int64.ofInt 1048575).toInt = 1048575 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl0 : _root_.AlienPrelude.AVal.int 1048575 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 1048575) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he0]
  have __xal_hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 1048575) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals try simp only [_root_.DbReplicaRuleProofs.db_replica_rule_epoch_limit, db_replica_rule_epoch_limit, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.alien_aBool_or_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_false, _root_.AlienTypedPrelude.aBool_true, _root_.AlienTypedPrelude.aOfBool_false, _root_.AlienTypedPrelude.aOfBool_true, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r]
  all_goals try simp only [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.DbReplicaRuleProofs.db_replica_rule_epoch_limit, db_replica_rule_epoch_limit, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.alien_aBool_or_ite, _root_.AlienTypedPrelude.aBool_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self]
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)

def db_replica_rule_fence_epoch (__xal_var_e : _root_.Int64) (__xal_var_want : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_e) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) || ((((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_want) ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_e) ((_root_.Int64.ofInt ((65536 : _root_.Int)))))))) || ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_want) (_root_.DbReplicaRuleProofs.AlienNative.db_replica_rule_epoch_limit))) || ((_root_.AlienTypedPrelude.aFx61Ge ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_e) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) (_root_.DbReplicaRuleProofs.AlienNative.db_replica_rule_epoch_limit))))))))) then (((-1) : _root_.Int)) else ((if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_want) (__xal_var_e))) then ((__xal_var_want).toInt) else (((_root_.AlienTypedPrelude.aFx61Add (__xal_var_e) ((_root_.Int64.ofInt ((1 : _root_.Int)))))).toInt))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_fence_epoch outside total auto-bridge fragment]

def db_replica_rule_next_epoch (__xal_var_e : _root_.Int64) (__xal_var_seen : _root_.Int64) : _root_.Int64 :=
  (_root_.DbReplicaRuleProofs.AlienNative.db_replica_rule_fence_epoch __xal_var_e (if ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_seen) ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_e) ((_root_.Int64.ofInt ((65536 : _root_.Int)))))))) then ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_e) ((_root_.Int64.ofInt ((65536 : _root_.Int)))))) else ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_seen) ((_root_.Int64.ofInt ((1 : _root_.Int))))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_next_epoch outside total auto-bridge fragment]

def db_replica_rule_raise_epoch (__xal_var_e : _root_.Int64) (__xal_var_want : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_e) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) || ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_want) (_root_.DbReplicaRuleProofs.AlienNative.db_replica_rule_epoch_limit))))) then (((-1) : _root_.Int)) else ((if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_want) ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_e) ((_root_.Int64.ofInt ((65536 : _root_.Int)))))))) then (((_root_.AlienTypedPrelude.aFx61Add (__xal_var_e) ((_root_.Int64.ofInt ((65536 : _root_.Int)))))).toInt) else ((__xal_var_e).toInt))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_raise_epoch outside total auto-bridge fragment]

def db_replica_rule_log_covers_p (__xal_var_h : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_h2 : _root_.Int64) (__xal_var_n2 : _root_.Int64) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_h) (__xal_var_h2))) || ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_h) (__xal_var_h2))) && ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_n) (__xal_var_n2))))))

theorem db_replica_rule_log_covers_p_aval_bridge (__xal_var_h : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_h2 : _root_.Int64) (__xal_var_n2 : _root_.Int64) (__xal_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_h) (__xal_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_n) (__xal_hfx2 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_h2) (__xal_hfx3 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_n2) :
    _root_.DbReplicaRuleProofs.db_replica_rule_log_covers_p (_root_.AlienTypedPrelude.aOfI64 __xal_var_h) (_root_.AlienTypedPrelude.aOfI64 __xal_var_n) (_root_.AlienTypedPrelude.aOfI64 __xal_var_h2) (_root_.AlienTypedPrelude.aOfI64 __xal_var_n2) = _root_.AlienTypedPrelude.aOfBool (db_replica_rule_log_covers_p __xal_var_h __xal_var_n __xal_var_h2 __xal_var_n2) := by
  all_goals try simp only [_root_.DbReplicaRuleProofs.db_replica_rule_log_covers_p, db_replica_rule_log_covers_p, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.alien_aBool_or_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_false, _root_.AlienTypedPrelude.aBool_true, _root_.AlienTypedPrelude.aOfBool_false, _root_.AlienTypedPrelude.aOfBool_true, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r]
  all_goals try simp only [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.DbReplicaRuleProofs.db_replica_rule_log_covers_p, db_replica_rule_log_covers_p, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.alien_aBool_or_ite, _root_.AlienTypedPrelude.aBool_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self]
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)

def db_replica_rule_speaks_p (__xal_var_grp : _root_.Int64) (__xal_var_mine : _root_.Int64) (__xal_var_want : _root_.Int64) (__xal_var_id : _root_.Int64) : _root_.Bool :=
  (((!(_root_.AlienTypedPrelude.aFx61Eq (__xal_var_grp) ((_root_.Int64.ofInt ((0 : _root_.Int))))))) && ((((!(_root_.AlienTypedPrelude.aFx61Eq (__xal_var_want) ((_root_.Int64.ofInt ((0 : _root_.Int))))))) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_grp) (__xal_var_mine))) && ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_want) (__xal_var_id))))))))

theorem db_replica_rule_speaks_p_aval_bridge (__xal_var_grp : _root_.Int64) (__xal_var_mine : _root_.Int64) (__xal_var_want : _root_.Int64) (__xal_var_id : _root_.Int64) (__xal_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_grp) (__xal_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_mine) (__xal_hfx2 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_want) (__xal_hfx3 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_id) :
    _root_.DbReplicaRuleProofs.db_replica_rule_speaks_p (_root_.AlienTypedPrelude.aOfI64 __xal_var_grp) (_root_.AlienTypedPrelude.aOfI64 __xal_var_mine) (_root_.AlienTypedPrelude.aOfI64 __xal_var_want) (_root_.AlienTypedPrelude.aOfI64 __xal_var_id) = _root_.AlienTypedPrelude.aOfBool (db_replica_rule_speaks_p __xal_var_grp __xal_var_mine __xal_var_want __xal_var_id) := by
  have __xal_he0 : (_root_.Int64.ofInt 0).toInt = 0 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl0 : _root_.AlienPrelude.AVal.int 0 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 0) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he0]
  have __xal_hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 0) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals try simp only [_root_.DbReplicaRuleProofs.db_replica_rule_speaks_p, db_replica_rule_speaks_p, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.alien_aBool_or_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_false, _root_.AlienTypedPrelude.aBool_true, _root_.AlienTypedPrelude.aOfBool_false, _root_.AlienTypedPrelude.aOfBool_true, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r]
  all_goals try simp only [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.DbReplicaRuleProofs.db_replica_rule_speaks_p, db_replica_rule_speaks_p, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.alien_aBool_or_ite, _root_.AlienTypedPrelude.aBool_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self]
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hfx3, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)

def db_replica_rule_start_code (__xal_var_e : _root_.Int64) (__xal_var_h : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_same : _root_.Bool) (__xal_var_alike : _root_.Bool) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if (__xal_var_same) then ((if (__xal_var_alike) then ((1 : _root_.Int)) else ((0 : _root_.Int)))) else ((if ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_e) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_h) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_n) ((_root_.Int64.ofInt ((0 : _root_.Int)))))))))) then ((2 : _root_.Int)) else ((0 : _root_.Int)))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_start_code outside total auto-bridge fragment]

def db_replica_rule_promise_p (__xal_var_known : _root_.Bool) (__xal_var_e : _root_.Int64) (__xal_var_h : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_led : _root_.Int64) (__xal_var_want : _root_.Int64) (__xal_var_ch : _root_.Int64) (__xal_var_cn : _root_.Int64) (__xal_var_same : _root_.Bool) : _root_.Bool :=
  ((__xal_var_known) && ((((!(_root_.AlienTypedPrelude.aFx61Eq (__xal_var_led) (__xal_var_e)))) && ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_e) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_want) (__xal_var_e))) && ((((_root_.AlienTypedPrelude.aFx61Eq ((_root_.DbReplicaRuleProofs.AlienNative.db_replica_rule_fence_epoch __xal_var_e __xal_var_want)) (__xal_var_want))) && ((if ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_h) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) || ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_ch) ((_root_.Int64.ofInt ((0 : _root_.Int)))))))) then ((_root_.DbReplicaRuleProofs.AlienNative.db_replica_rule_log_covers_p __xal_var_ch __xal_var_cn __xal_var_h __xal_var_n)) else ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_cn) (__xal_var_n))) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_n) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) || (__xal_var_same))))))))))))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_promise_p outside total auto-bridge fragment]

def db_replica_rule_vote_p (__xal_var_known : _root_.Bool) (__xal_var_me : _root_.Int64) (__xal_var_who : _root_.Int64) (__xal_var_we : _root_.Int64) (__xal_var_w : _root_.Int64) : _root_.Bool :=
  ((__xal_var_known) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_who) (__xal_var_me))) && ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_w) (__xal_var_we))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_vote_p outside total auto-bridge fragment]

def db_replica_rule_backed_p (__xal_var_others : _root_.Int64) (__xal_var_member : _root_.Bool) (__xal_var_members : _root_.Int64) : _root_.Bool :=
  (let __xal_var_votes := (if (__xal_var_member) then ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_others) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) else (__xal_var_others)); (((_root_.AlienTypedPrelude.aFx61Le (__xal_var_votes) (__xal_var_members))) && ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_votes) ((_root_.AlienTypedPrelude.aFx61Sub (__xal_var_members) (__xal_var_votes)))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_backed_p outside total auto-bridge fragment]

def db_replica_rule_won_p (__xal_var_promises : _root_.Int64) (__xal_var_members : _root_.Int64) (__xal_var_member : _root_.Bool) (__xal_var_pending : _root_.Bool) (__xal_var_promises2 : _root_.Int64) (__xal_var_members2 : _root_.Int64) (__xal_var_member2 : _root_.Bool) : _root_.Bool :=
  ((((__xal_var_member) && ((_root_.DbReplicaRuleProofs.AlienNative.db_replica_rule_backed_p __xal_var_promises true __xal_var_members)))) || ((((!__xal_var_pending)) && (((__xal_var_member2) && ((_root_.DbReplicaRuleProofs.AlienNative.db_replica_rule_backed_p __xal_var_promises2 true __xal_var_members2)))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_won_p outside total auto-bridge fragment]

def db_replica_rule_lead_code (__xal_var_e : _root_.Int64) (__xal_var_h : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_we : _root_.Int64) (__xal_var_wh : _root_.Int64) (__xal_var_wn : _root_.Int64) (__xal_var_won : _root_.Bool) (__xal_var_pair : _root_.Bool) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_e) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) || ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_e) (_root_.DbReplicaRuleProofs.AlienNative.db_replica_rule_epoch_limit))) || ((!(((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_e) (__xal_var_we))) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_h) (__xal_var_wh))) && ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_n) (__xal_var_wn)))))))))))) then ((0 : _root_.Int)) else ((if (__xal_var_won) then ((2 : _root_.Int)) else ((if (((__xal_var_pair) && ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_h) ((_root_.Int64.ofInt ((0 : _root_.Int)))))))) then ((1 : _root_.Int)) else ((0 : _root_.Int)))))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_lead_code outside total auto-bridge fragment]

def db_replica_rule_attach_code (__xal_var_led : _root_.Int64) (__xal_var_e : _root_.Int64) (__xal_var_base : _root_.Int64) (__xal_var_start : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_fe : _root_.Int64) (__xal_var_fh : _root_.Int64) (__xal_var_fn : _root_.Int64) (__xal_var_same : _root_.Bool) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((((!(_root_.AlienTypedPrelude.aFx61Eq (__xal_var_led) (__xal_var_e)))) || ((!(_root_.AlienTypedPrelude.aFx61Eq (__xal_var_fe) (__xal_var_e)))))) then ((0 : _root_.Int)) else ((if ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_fh) (__xal_var_e))) then ((if ((_root_.AlienTypedPrelude.aFx61Le (__xal_var_fn) (__xal_var_n))) then ((2 : _root_.Int)) else ((0 : _root_.Int)))) else ((if ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_fh) (__xal_var_base))) && ((if ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_base) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) then ((_root_.AlienTypedPrelude.aFx61Le (__xal_var_fn) (__xal_var_start))) else ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_fn) (__xal_var_start))) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_start) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) || (__xal_var_same))))))))) then ((1 : _root_.Int)) else ((0 : _root_.Int)))))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_attach_code outside total auto-bridge fragment]

def db_replica_rule_take_code (__xal_var_known : _root_.Bool) (__xal_var_e : _root_.Int64) (__xal_var_h : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_led : _root_.Int64) (__xal_var_fe : _root_.Int64) (__xal_var_seq : _root_.Int64) (__xal_var_pe : _root_.Int64) (__xal_var_op : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((((!__xal_var_known)) || ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_led) (__xal_var_e))) || ((!(_root_.AlienTypedPrelude.aFx61Eq (__xal_var_fe) (__xal_var_e)))))))) then ((0 : _root_.Int)) else ((if ((!(_root_.AlienTypedPrelude.aFx61Eq (__xal_var_op) ((_root_.Int64.ofInt ((0 : _root_.Int))))))) then ((if ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_h) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_pe) (__xal_var_h))) && ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_seq) ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_n) ((_root_.Int64.ofInt ((1 : _root_.Int)))))))))))) then ((1 : _root_.Int)) else ((0 : _root_.Int)))) else ((if ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_h) (__xal_var_fe))) then ((if ((_root_.AlienTypedPrelude.aFx61Le (__xal_var_seq) (__xal_var_n))) then ((3 : _root_.Int)) else ((0 : _root_.Int)))) else ((if ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_pe) (__xal_var_h))) && ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_seq) (__xal_var_n))))) then ((2 : _root_.Int)) else ((0 : _root_.Int)))))))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_take_code outside total auto-bridge fragment]

def db_replica_rule_counts_p (__xal_var_known : _root_.Bool) (__xal_var_e : _root_.Int64) (__xal_var_fe : _root_.Int64) (__xal_var_fh : _root_.Int64) : _root_.Bool :=
  ((__xal_var_known) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_fe) (__xal_var_e))) && ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_fh) (__xal_var_e))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_counts_p outside total auto-bridge fragment]

def db_replica_rule_settled_p (__xal_var_led : _root_.Int64) (__xal_var_e : _root_.Int64) (__xal_var_h : _root_.Int64) (__xal_var_start : _root_.Int64) (__xal_var_upto : _root_.Int64) (__xal_var_followers : _root_.Int64) (__xal_var_members : _root_.Int64) (__xal_var_member : _root_.Bool) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_led) (__xal_var_e))) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_h) (__xal_var_e))) && ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_upto) (__xal_var_start))) && ((_root_.DbReplicaRuleProofs.AlienNative.db_replica_rule_backed_p __xal_var_followers __xal_var_member __xal_var_members)))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_settled_p outside total auto-bridge fragment]

def db_replica_rule_store_p (__xal_var_led : _root_.Int64) (__xal_var_e : _root_.Int64) (__xal_var_h : _root_.Int64) (__xal_var_member : _root_.Bool) (__xal_var_opened : _root_.Int64) (__xal_var_moving : _root_.Bool) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_led) (__xal_var_e))) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_h) (__xal_var_e))) && (((__xal_var_member) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_opened) (__xal_var_e))) && ((!__xal_var_moving)))))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_store_p outside total auto-bridge fragment]

def db_replica_rule_pair_p (__xal_var_member : _root_.Bool) (__xal_var_launched : _root_.Int64) (__xal_var_changes : _root_.Int64) (__xal_var_pending : _root_.Bool) : _root_.Bool :=
  ((__xal_var_member) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_launched) ((_root_.Int64.ofInt ((2 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_changes) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((!__xal_var_pending)))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_pair_p outside total auto-bridge fragment]

def db_replica_rule_alone_p (__xal_var_e : _root_.Int64) (__xal_var_h : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_pair : _root_.Bool) (__xal_var_other : _root_.Bool) : _root_.Bool :=
  ((__xal_var_pair) && ((((!__xal_var_other)) && ((((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_h) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) || ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_n) ((_root_.Int64.ofInt ((0 : _root_.Int)))))))) && ((_root_.AlienTypedPrelude.aFx61Ge ((_root_.DbReplicaRuleProofs.AlienNative.db_replica_rule_fence_epoch __xal_var_e (_root_.Int64.ofInt ((0 : _root_.Int))))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_alone_p outside total auto-bridge fragment]

def db_replica_rule_install_p (__xal_var_known : _root_.Bool) (__xal_var_e : _root_.Int64) (__xal_var_h : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_led : _root_.Int64) (__xal_var_fe : _root_.Int64) (__xal_var_fh : _root_.Int64) (__xal_var_fn : _root_.Int64) : _root_.Bool :=
  ((__xal_var_known) && ((((!(_root_.AlienTypedPrelude.aFx61Eq (__xal_var_led) (__xal_var_e)))) && ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_fe) (__xal_var_e))) && ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_fh) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((_root_.DbReplicaRuleProofs.AlienNative.db_replica_rule_log_covers_p __xal_var_fh __xal_var_fn __xal_var_h __xal_var_n)))))))))

-- [unbridged: manual conditional AVal bridge required; reason: db_replica_rule_install_p outside total auto-bridge fragment]

def db_replica_rule_give_p (__xal_var_e : _root_.Int64) (__xal_var_h : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_fe : _root_.Int64) (__xal_var_fh : _root_.Int64) (__xal_var_fn : _root_.Int64) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_h) (__xal_var_e))) && ((_root_.DbReplicaRuleProofs.AlienNative.db_replica_rule_install_p true __xal_var_fe __xal_var_fh __xal_var_fn (_root_.Int64.ofInt (((-1) : _root_.Int))) __xal_var_e __xal_var_h __xal_var_n)))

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

end DbReplicaRuleProofs
-- END EXTRACTED BOUND

namespace DbReplicaRuleProofs

open AlienPrelude

set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

/-- A number of a replica: an epoch, the epoch of a log (-1 for none), a length or a count, far below the end of the
61-bit range. -/
def num (x : Int) : Prop := -1 <= x /\ x < 576460752303423488

variable [AValModel]

private theorem fx {x : Int} (h : num x) : -aFxHalf <= x - 1 /\ x + 65536 < aFxHalf := by
  unfold num at h; unfold aFxHalf; omega

private theorem isf {n : Int} (h : -aFxHalf <= n /\ n < aFxHalf) : aIsFix n = true := by
  simp only [aIsFix, decide_eq_true_eq]; exact And.intro h.1 h.2

private theorem in61 {n : Int} (h : -aFxHalf <= n /\ n < aFxHalf) : aIn61 (AVal.int n) = true := by
  simp only [aIn61, decide_eq_true_eq]; exact And.intro h.1 (by have := h.2; unfold aFxHalf at this; omega)

private theorem tb (b : Bool) : aTruth (aBool b) = b := by cases b <;> rfl

private theorem aBool_inj {a b : Bool} (h : aBool a = aBool b) : a = b := by rw [<- tb a, <- tb b, h]

-- BEGIN SUPPORT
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

private theorem attach_core {e b s n fe fh fn : Int} (q : Bool) (he : num e) (hb : num b) (hs : num s) (hn : num n)
    (h1 : num fe) (h2 : num fh) (h3 : num fn) :
    db_replica_rule_attach_code (AVal.int e) (AVal.int e) (AVal.int b) (AVal.int s) (AVal.int n) (AVal.int fe) (AVal.int fh)
        (AVal.int fn) (aBool q) =
      AVal.int (if fe = e /\ fh = e then (if fn <= n then 2 else 0)
        else if fe = e /\ fh = b /\ ((b >= 0 /\ fn <= s) \/ (b < 0 /\ fn = s /\ (s = 0 \/ q = true))) then 1 else 0) := by
  have z : -aFxHalf <= (0 : Int) /\ (0 : Int) < aFxHalf := lit (by omega)
  unfold db_replica_rule_attach_code
  simp only [aGuard, in61 (ok he), in61 (ok hb), in61 (ok hs), in61 (ok hn), in61 (ok h1), in61 (ok h2), in61 (ok h3),
    reduceIte, aNot, eqv (ok he) (ok he), decide_true, Bool.not_true, Bool.false_eq_true, eqv (ok h1) (ok he), eqv (ok h2) (ok he), eqv (ok h2) (ok hb), lev (ok h3) (ok hn), lev (ok h3)
        (ok hs),
    eqv (ok h3) (ok hs), eqv (ok hs) z, gev (ok hb) z, tb]
  have r0 := ret (lit (n := 0) (by omega)); have r1 := ret (lit (n := 1) (by omega)); have r2 := ret (lit (n := 2) (by
      omega))
  by_cases a : fe = e
  . by_cases c : fh = e
    . by_cases d : fn <= n <;> simp only [a, c, d, decide_true, decide_false, Bool.not_true, Bool.false_eq_true,
        reduceIte, tb,
        and_self, r0, r2]
    . by_cases d : fh = b
      . by_cases f : b >= 0
        . by_cases g : fn <= s <;> simp only [a, c, d, f, g, decide_true, decide_false, Bool.not_true,
            Bool.false_eq_true,
            reduceIte, tb, and_self, and_true, and_false, true_and, false_and, or_false, r0, r1, show Not (b < 0) by
                omega,
            show (b = e) = False by rw [<- d]; exact eq_false c]
        . have k : b < 0 := by omega
          have m : (b = e) = False := by rw [<- d]; exact eq_false c
          by_cases g : fn = s
          . by_cases o : s = 0 <;> cases q <;> simp only [a, c, d, f, k, m, g, o, or_self, or_true, true_or, decide_true, decide_false, Bool.not_true, Bool.false_eq_true, reduceIte, tb,
              and_self, and_true, and_false, true_and, false_and, false_or, or_false, r0, r1, nil_is]
          . by_cases o : s = 0
            . have g1 : Not (fn = 0) := by omega
              cases q <;> simp only [a, c, d, f, k, m, g1, o, or_self, or_true, true_or, decide_true, decide_false, Bool.not_true, Bool.false_eq_true, reduceIte, tb,
              and_self, and_true, and_false, true_and, false_and, false_or, or_false, r0, r1, nil_is]
            . cases q <;> simp only [a, c, d, f, k, m, g, o, or_self, or_true, true_or, decide_true, decide_false, Bool.not_true, Bool.false_eq_true, reduceIte, tb,
              and_self, and_true, and_false, true_and, false_and, false_or, or_false, r0, r1, nil_is]
      . simp only [a, c, d, decide_true, decide_false, Bool.not_true, Bool.false_eq_true, reduceIte, tb, and_false,
          false_and, r0, nil_is]
  . simp only [a, decide_false, Bool.not_false, reduceIte, false_and, r0]

private theorem attach_val {l e b s n fe fh fn : Int} (q : Bool) (hl : num l) (he : num e) (hb : num b) (hs : num s) (hn : num n)
    (h1 : num fe) (h2 : num fh) (h3 : num fn) :
    db_replica_rule_attach_code (AVal.int l) (AVal.int e) (AVal.int b) (AVal.int s) (AVal.int n) (AVal.int fe) (AVal.int fh)
        (AVal.int fn) (aBool q) =
      AVal.int (if Not (l = e) then 0 else if fe = e /\ fh = e then (if fn <= n then 2 else 0)
        else if fe = e /\ fh = b /\ ((b >= 0 /\ fn <= s) \/ (b < 0 /\ fn = s /\ (s = 0 \/ q = true))) then 1 else 0) := by
  by_cases a : l = e
  . subst a; rw [attach_core q hl hb hs hn h1 h2 h3]; simp only [not_true, reduceIte]
  . have r0 := ret (lit (n := 0) (by omega))
    unfold db_replica_rule_attach_code
    simp only [aGuard, in61 (ok hl), in61 (ok he), in61 (ok hb), in61 (ok hs), in61 (ok hn), in61 (ok h1), in61 (ok h2), in61 (ok h3),
      reduceIte, aNot, eqv (ok hl) (ok he), a, decide_false, Bool.not_false, tb, r0, not_false_eq_true]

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

private theorem store_val {l e h o : Int} (b v : Bool) (hl : num l) (he : num e) (hh : num h) (ho : num o) :
    db_replica_rule_store_p (AVal.int l) (AVal.int e) (AVal.int h) (aBool b) (AVal.int o) (aBool v) =
      aBool (decide (l = e /\ h = e /\ b = true /\ o = e /\ v = false)) := by
  unfold db_replica_rule_store_p
  simp only [aGuard, in61 (ok hl), in61 (ok he), in61 (ok hh), in61 (ok ho), reduceIte, eqv (ok hl) (ok he), eqv (ok hh) (ok he),
    eqv (ok ho) (ok he), aNot, tb]
  by_cases a : l = e <;> by_cases c : h = e <;> by_cases d : o = e <;> cases b <;> cases v <;> simp [a, c, d]

private theorem pair_val {k c : Int} (m p : Bool) (hk : num k) (hc : num c) :
    db_replica_rule_pair_p (aBool m) (AVal.int k) (AVal.int c) (aBool p) = aBool (decide (m = true /\ k = 2 /\ c = 0 /\ p = false)) := by
  unfold db_replica_rule_pair_p
  simp only [aGuard, in61 (ok hk), in61 (ok hc), reduceIte, eqv (ok hk) (lit (n := 2) (by omega)),
    eqv (ok hc) (lit (n := 0) (by omega)), aNot, tb]
  by_cases a : k = 2 <;> by_cases b : c = 0 <;> cases m <;> cases p <;> simp [a, b]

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

/-- take-code for a message that isn't for this directory, and for one that is. -/
private theorem take_no {e h n fe sq pe op : Int} {l : Int} (hl : num l) (he : num e) (hh : num h) (hn : num n) (h1 : num fe)
    (h2 : num sq) (h3 : num pe) (h4 : num op) : db_replica_rule_take_code (aBool false) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int l)
      (AVal.int fe) (AVal.int sq) (AVal.int pe) (AVal.int op) = AVal.int 0 := by
  rw [take_val false hl he hh hn h1 h2 h3 h4]; simp only [true_or, reduceIte]
private theorem take_yes {e h n fe sq pe op : Int} {l : Int} (hl : num l) (he : num e) (hh : num h) (hn : num n) (h1 : num fe)
    (h2 : num sq) (h3 : num pe) (h4 : num op) : db_replica_rule_take_code (aBool true) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int l)
      (AVal.int fe) (AVal.int sq) (AVal.int pe) (AVal.int op) = AVal.int (if l = e \/ Not (fe = e) then 0
        else if Not (op = 0) then (if h >= 0 /\ pe = h /\ sq = n + 1 then 1 else 0)
        else if h = fe then (if sq <= n then 3 else 0)
        else if pe = h /\ sq = n then 2 else 0) := by
  rw [take_val true hl he hh hn h1 h2 h3 h4]; simp only [Bool.true_eq_false, false_or]

-- BEGIN CLAIMS

/-- A fence or a candidacy leads to a higher epoch inside the range that row versions can hold, at most 65536 further,
and uses no more of the range than was asked for. -1 stands for a refusal. -/
theorem fence_epoch_rises (e w r : Int) (he : num e) (hw : num w)
    (h : db_replica_rule_fence_epoch (AVal.int e) (AVal.int w) = AVal.int r) :
    r = -1 \/ (e < r /\ w <= r /\ r < 1048575 /\ r <= e + 65536 /\ (r = w \/ r = e + 1)) := by
  rw [fence_val he hw] at h; injection h with h; subst h
  split
  . left; rfl
  . right; split <;> omega

/-- It is refused exactly at the end of the range, when it asks for too many epochs at once, and below epoch 0. -/
theorem fence_epoch_refuses_only_the_range (e w : Int) (he : num e) (hw : num w) :
    db_replica_rule_fence_epoch (AVal.int e) (AVal.int w) = AVal.int (-1) <->
      (e < 0 \/ w > e + 65536 \/ w >= 1048575 \/ e + 1 >= 1048575) := by
  rw [fence_val he hw]; constructor
  . intro h; injection h with h; split at h
    . assumption
    . split at h <;> omega
  . intro h; simp only [h, reduceIte]

/-- Of two logs one covers the other, so among any number of candidates one covers all. -/
theorem log_order_is_total (h n k m : Int) (hh : num h) (hn : num n) (hk : num k) (hm : num m) :
    db_replica_rule_log_covers_p (AVal.int h) (AVal.int n) (AVal.int k) (AVal.int m) = aTrue \/
      db_replica_rule_log_covers_p (AVal.int k) (AVal.int m) (AVal.int h) (AVal.int n) = aTrue := by
  rw [covers_val hh hn hk hm, covers_val hk hm hh hn, istrue, istrue]; omega

/-- A log of an older epoch never covers one of a later epoch, however long it is. -/
theorem older_log_never_covers (h n k m : Int) (hh : num h) (hn : num n) (hk : num k) (hm : num m) (o : h < k) :
    Not (db_replica_rule_log_covers_p (AVal.int h) (AVal.int n) (AVal.int k) (AVal.int m) = aTrue) := by
  rw [covers_val hh hn hk hm, istrue]; omega

/-- Within one epoch a log covers another exactly when it is not shorter. -/
theorem longer_log_covers_in_one_epoch (h n m : Int) (hh : num h) (hn : num n) (hm : num m) :
    db_replica_rule_log_covers_p (AVal.int h) (AVal.int n) (AVal.int h) (AVal.int m) = aTrue <-> n >= m := by
  rw [covers_val hh hn hh hm, istrue]; omega

/-- A replica promises an epoch once: nothing up to the epoch that it has already reached, to nobody. -/
theorem epoch_is_promised_once (e h n w ch cn l : Int) (y s : Bool) (hl : num l) (he : num e) (hh : num h) (hn : num n) (hw : num w)
    (hc : num ch) (hd : num cn) (o : w <= e) :
    Not (db_replica_rule_promise_p (aBool y) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int l) (AVal.int w) (AVal.int ch)
        (AVal.int cn)
      (aBool s) = aTrue) := by
  rw [promise_val y s hl he hh hn hw hc hd, istrue]; omega

/-- A replica that leads its epoch promises nothing. -/
theorem leader_promises_nothing (e h n w ch cn : Int) (y s : Bool) (he : num e) (hh : num h) (hn : num n) (hw : num w)
    (hc : num ch) (hd : num cn) :
    Not (db_replica_rule_promise_p (aBool y) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int e) (AVal.int w) (AVal.int ch)
      (AVal.int cn) (aBool s) = aTrue) := by
  rw [promise_val y s he he hh hn hw hc hd, istrue]; simp

/-- A replica whose log goes back to epoch k with at least m entries promises only to a candidate whose log does so
too: what a majority has taken from the primary of epoch k reaches every later primary. -/
theorem candidate_has_what_its_voter_has (e h n w ch cn l k m : Int) (y s : Bool) (hl : num l) (he : num e) (hh : num h) (hn : num n)
    (hw : num w) (hc : num ch) (hd : num cn) (hk : 0 <= k) (o : h > k \/ (h = k /\ n >= m))
    (p : db_replica_rule_promise_p (aBool y) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int l) (AVal.int w) (AVal.int ch)
        (AVal.int cn)
      (aBool s) = aTrue) : ch > k \/ (ch = k /\ cn >= m) := by
  rw [promise_val y s hl he hh hn hw hc hd, istrue] at p; omega

/-- A replica without a history promises exactly a new epoch inside the range, while it does not lead, to every candidate with
a history and to one without that has as many entries as itself, none at all or the same ones. -/
theorem unknown_history_promises_exactly (e h n w ch cn l : Int) (y s : Bool) (hl : num l) (he : num e) (hh : num h) (hn : num n)
    (hw : num w) (hc : num ch) (hd : num cn) (o : h < 0) :
    db_replica_rule_promise_p (aBool y) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int l) (AVal.int w) (AVal.int ch) (AVal.int cn)
      (aBool s) = aTrue <->
      y = true /\ Not (l = e) /\ 0 <= e /\ e < w /\ w <= e + 65536 /\ w < 1048575 /\ (ch >= 0 \/ (cn = n /\ (n = 0 \/ s = true))) := by
  cases y with
  | false => rw [promise_val false s hl he hh hn hw hc hd, istrue]; exact Iff.intro (fun h => absurd h.1 (by decide)) (fun h => absurd h.1 (by decide))
  | true =>
    have k : db_replica_rule_promise_p (aBool true) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int l) (AVal.int w) (AVal.int ch) (AVal.int cn)
      (aBool s) = aTrue <-> Not (l = e) /\ 0 <= e /\ e < w /\ w <= e + 65536 /\ w < 1048575 /\ (ch >= 0 \/ (cn = n /\ (n = 0 \/ s = true))) := by
      have e1 : h = -1 := by unfold num at hh; omega
      rw [promise_val true s hl he hh hn hw hc hd, istrue]; simp only [true_and]
      constructor
      . intro p
        refine And.intro p.1 (And.intro p.2.1 (And.intro p.2.2.1 (And.intro p.2.2.2.1 (And.intro p.2.2.2.2.1 ?_))))
        cases p.2.2.2.2.2 with
        | inl q => left; omega
        | inr q => right; exact q.2.2
      . intro p
        refine And.intro p.1 (And.intro p.2.1 (And.intro p.2.2.1 (And.intro p.2.2.2.1 (And.intro p.2.2.2.2.1 ?_))))
        by_cases c : ch >= 0
        . left; omega
        . right
          cases p.2.2.2.2.2 with
          | inl q => exact absurd q c
          | inr q => exact And.intro o (And.intro (by omega) q)
    exact Iff.intro (fun h => And.intro rfl (k.1 h)) (fun h => k.2 h.2)

/-- A replica that knows its history promises exactly a new epoch inside the range, while it does not lead, to a
    candidate
whose log covers its own. -/
theorem known_history_promises_exactly (e h n w ch cn l : Int) (y s : Bool) (hl : num l) (he : num e) (hh : num h) (hn : num n)
    (hw : num w) (hc : num ch) (hd : num cn) (h0 : 0 <= h) :
    db_replica_rule_promise_p (aBool y) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int l) (AVal.int w) (AVal.int ch) (AVal.int cn)
      (aBool s) = aTrue <->
      y = true /\ Not (l = e) /\ 0 <= e /\ e < w /\ w <= e + 65536 /\ w < 1048575 /\ (ch > h \/ (ch = h /\ cn >= n)) := by
  cases y with
  | false => rw [promise_val false s hl he hh hn hw hc hd, istrue]; exact Iff.intro (fun h => absurd h.1 (by decide)) (fun h => absurd h.1 (by decide))
  | true =>
    have k : db_replica_rule_promise_p (aBool true) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int l) (AVal.int w) (AVal.int ch) (AVal.int cn)
      (aBool s) = aTrue <-> Not (l = e) /\ 0 <= e /\ e < w /\ w <= e + 65536 /\ w < 1048575 /\ (ch > h \/ (ch = h /\ cn >= n)) := by
      rw [promise_val true s hl he hh hn hw hc hd, istrue]; simp only [true_and]
      constructor
      . intro p; exact And.intro p.1 (by omega)
      . intro p; exact And.intro p.1 (And.intro p.2.1 (And.intro p.2.2.1 (And.intro p.2.2.2.1 (And.intro p.2.2.2.2.1
          (Or.inl (And.intro (Or.inl h0) p.2.2.2.2.2))))))
    exact Iff.intro (fun h => And.intro rfl (k.1 h)) (fun h => k.2 h.2)

/-- A candidate has won exactly when it is named by its list and has a majority of it, or by the list from before the last change and
has a majority of that one, and no next change is announced. So a replica that neither list names never wins. -/
theorem winner_has_a_majority (a m c k : Int) (b p d : Bool) (ha : num a) (hm : num m) (hc : num c) (hk : num k) :
    db_replica_rule_won_p (AVal.int a) (AVal.int m) (aBool b) (aBool p) (AVal.int c) (AVal.int k) (aBool d) = aTrue <->
      (b = true /\ a + 1 <= m /\ 2 * (a + 1) > m) \/ (p = false /\ d = true /\ c + 1 <= k /\ 2 * (c + 1) > k) := by
  rw [won_val b p d ha hm hc hk, istrue]

/-- Two candidates that have won with p and q promises, by lists that differ by one member at most, share a member: together they have
more voters than the longer list has members. It promises an epoch once, so an epoch has one primary. -/
theorem primaries_share_a_voter (p m q k : Int) (hp : num p) (hm : num m) (hq : num q) (hk : num k) (near : m <= k + 1 /\ k <= m + 1)
    (u : db_replica_rule_won_p (AVal.int p) (AVal.int m) (aBool true) (aBool true) (AVal.int 0) (AVal.int 0) (aBool false) = aTrue)
    (v : db_replica_rule_won_p (AVal.int 0) (AVal.int 0) (aBool false) (aBool false) (AVal.int q) (AVal.int k) (aBool true) = aTrue) :
    (p + 1) + (q + 1) > m /\ (p + 1) + (q + 1) > k := by
  have z : num 0 := by unfold num; omega
  rw [won_val _ _ _ hp hm z z, istrue] at u; rw [won_val _ _ _ z z hq hk, istrue] at v; omega

/-- A candidate leads exactly when it has won and still has the epoch and the log with which it has asked, and that epoch is in the range. -/
theorem winner_leads_with_the_log_it_showed (e h n f k m : Int) (w r : Bool) (he : num e) (hh : num h) (hn : num n) (hf : num f)
    (hk : num k) (hm : num m) :
    db_replica_rule_lead_code (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int f) (AVal.int k) (AVal.int m) (aBool w) (aBool r) = AVal.int 2
      <-> 1 <= e /\ e < 1048575 /\ (e = f /\ h = k /\ n = m) /\ w = true := by
  rw [lead_val w r he hh hn hf hk hm]
  by_cases out : e < 1 \/ e >= 1048575
  . rw [ite_eq_left (by omega)]; exact Iff.intro (fun h => by injection h with h; omega) (fun h => by omega)
  simp only [show Not (e < 1) by omega, show Not (e >= 1048575) by omega, false_or, show 1 <= e by omega, show e < 1048575 by omega, true_and]
  by_cases a : e = f /\ h = k /\ n = m <;> by_cases c : h >= 0 <;> cases w <;> cases r <;> simp [a, c] <;> split <;> simp

/-- Without a majority only a member of an unchanged pair that knows its history becomes anything: a primary that
reads. -/
theorem only_a_pair_reads_alone (e h n f k m : Int) (w r : Bool) (he : num e) (hh : num h) (hn : num n) (hf : num f)
    (hk : num k) (hm : num m) :
    db_replica_rule_lead_code (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int f) (AVal.int k) (AVal.int m) (aBool w) (aBool r) = AVal.int 1
      <-> 1 <= e /\ e < 1048575 /\ (e = f /\ h = k /\ n = m) /\ w = false /\ r = true /\ h >= 0 := by
  rw [lead_val w r he hh hn hf hk hm]
  by_cases out : e < 1 \/ e >= 1048575
  . rw [ite_eq_left (by omega)]; exact Iff.intro (fun h => by injection h with h; omega) (fun h => by omega)
  simp only [show Not (e < 1) by omega, show Not (e >= 1048575) by omega, false_or, show 1 <= e by omega, show e < 1048575 by omega, true_and]
  by_cases a : e = f /\ h = k /\ n = m <;> by_cases c : h >= 0 <;> cases w <;> cases r <;> simp [a, c] <;> split <;> simp

/-- A replica stores a start exactly when it has another one or none, and has promised and stored nothing. -/
theorem start_is_taken_by_who_has_nothing (e h n : Int) (s l : Bool) (he : num e) (hh : num h) (hn : num n) :
    db_replica_rule_start_code (AVal.int e) (AVal.int h) (AVal.int n) (aBool s) (aBool l) = AVal.int 2 <-> s = false /\ e = 0 /\ h < 0 /\ n = 0 := by
  rw [start_val s l he hh hn]
  by_cases a : e = 0 /\ h < 0 /\ n = 0 <;> cases s <;> cases l <;> simp [a]

/-- It says yes to the start that it has, whatever has happened since, and to no other list under the same id. -/
theorem repeated_start_is_confirmed (e h n : Int) (s l : Bool) (he : num e) (hh : num h) (hn : num n) :
    db_replica_rule_start_code (AVal.int e) (AVal.int h) (AVal.int n) (aBool s) (aBool l) = AVal.int 1 <-> s = true /\ l = true := by
  rw [start_val s l he hh hn]
  by_cases a : e = 0 /\ h < 0 /\ n = 0 <;> cases s <;> cases l <;> simp [a]

/-- Only a primary attaches anybody. A follower counts as one with the same log only in the epoch of the primary, with the history of that epoch and no
entry more than the primary has. -/
theorem follower_has_the_same_log (l e b s n fe fh fn : Int) (q : Bool) (hl : num l) (he : num e) (hb : num b) (hs : num s) (hn : num
    n)
    (h1 : num fe) (h2 : num fh) (h3 : num fn) :
    db_replica_rule_attach_code (AVal.int l) (AVal.int e) (AVal.int b) (AVal.int s) (AVal.int n) (AVal.int fe) (AVal.int fh)
      (AVal.int fn) (aBool q) = AVal.int 2 <-> l = e /\ fe = e /\ fh = e /\ fn <= n := by
  rw [attach_val q hl he hb hs hn h1 h2 h3]
  by_cases z : l = e
  case neg => simp only [z, not_false_eq_true, reduceIte, false_and, iff_false]; intro h; injection h with h; omega
  simp only [z, not_true, reduceIte, true_and]
  by_cases a : fe = e /\ fh = e
  . by_cases c : fn <= n <;> simp [a, c]
  . simp only [a, reduceIte]
    constructor
    . intro h; injection h with h; revert h; split <;> omega
    . intro h; exact absurd (And.intro h.1 h.2.1) a

/-- A follower is brought forward exactly when it has promised the epoch and holds the log that the primary had
    before its
promotion, no longer than it was then. When that log has no known history, the follower has to be complete, and to have shown
equal data unless there is none. -/
theorem follower_had_the_old_log (l e b s n fe fh fn : Int) (q : Bool) (hl : num l) (he : num e) (hb : num b) (hs : num s) (hn : num n)
    (h1 : num fe) (h2 : num fh) (h3 : num fn) :
    db_replica_rule_attach_code (AVal.int l) (AVal.int e) (AVal.int b) (AVal.int s) (AVal.int n) (AVal.int fe) (AVal.int fh)
      (AVal.int fn) (aBool q) = AVal.int 1 <->
      l = e /\ Not (fe = e /\ fh = e) /\ fe = e /\ fh = b /\ ((b >= 0 /\ fn <= s) \/ (b < 0 /\ fn = s /\ (s = 0 \/ q = true))) := by
  rw [attach_val q hl he hb hs hn h1 h2 h3]
  by_cases z : l = e
  case neg => simp only [z, not_false_eq_true, reduceIte, false_and, iff_false]; intro h; injection h with h; omega
  simp only [z, not_true, reduceIte, true_and]
  by_cases a : fe = e /\ fh = e
  . simp only [a, and_self, reduceIte, not_true, false_and, iff_false]
    intro h; injection h with h; revert h; split <;> omega
  . simp only [a, reduceIte, not_false_eq_true, true_and]
    by_cases c : fe = e /\ fh = b /\ ((b >= 0 /\ fn <= s) \/ (b < 0 /\ fn = s /\ (s = 0 \/ q = true)))
    . simp only [c, and_self, reduceIte]
    . simp only [c, reduceIte, iff_false]; intro h; injection h with h; omega

/-- An entry of a message for this directory is appended only by a follower in the epoch of the sender, to the log it was planned for, directly after
the last one. -/
theorem entry_extends_its_own_log (e h n fe sq pe op l : Int) (y : Bool) (hl : num l) (he : num e) (hh : num h) (hn : num n) (h1 :
    num fe)
    (h2 : num sq) (h3 : num pe) (h4 : num op) :
    db_replica_rule_take_code (aBool y) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int l) (AVal.int fe) (AVal.int sq) (AVal.int pe)
      (AVal.int op) = AVal.int 1 <->
      y = true /\ Not (l = e) /\ fe = e /\ Not (op = 0) /\ h >= 0 /\ pe = h /\ sq = n + 1 := by
  cases y with
  | false => rw [take_no hl he hh hn h1 h2 h3 h4]; exact Iff.intro (fun h => by injection h with h; omega) (fun h => absurd h.1 (by decide))
  | true =>
    have k : db_replica_rule_take_code (aBool true) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int l) (AVal.int fe) (AVal.int sq) (AVal.int pe)
      (AVal.int op) = AVal.int 1 <-> Not (l = e) /\ fe = e /\ Not (op = 0) /\ h >= 0 /\ pe = h /\ sq = n + 1 := by
      rw [take_yes hl he hh hn h1 h2 h3 h4]
      by_cases a : l = e \/ Not (fe = e)
      . simp only [a, reduceIte]; constructor
        . intro h; injection h with h; omega
        . intro h; rcases a with (a | a)
          . exact absurd a h.1
          . exact absurd h.2.1 a
      . have b : Not (l = e) /\ fe = e := by omega
        by_cases c : op = 0
        . simp only [a, c, not_true, reduceIte, b, false_and, and_false, iff_false]
          intro h; injection h with h; revert h; repeat (first | split | omega)
        . simp only [a, c, not_false_eq_true, reduceIte, b, true_and]
          by_cases d : h >= 0 /\ pe = h /\ sq = n + 1 <;> simp [d]
    exact Iff.intro (fun h => And.intro rfl (k.1 h)) (fun h => k.2 h.2)

/-- A follower takes the epoch of the sender, whose message is for it, as the history of its log only when it has every entry of the log that
the sender had before. -/
theorem history_changes_with_the_whole_log (e h n fe sq pe op l : Int) (y : Bool) (hl : num l) (he : num e) (hh : num h) (hn : num n)
    (h1 : num fe) (h2 : num sq) (h3 : num pe) (h4 : num op) :
    db_replica_rule_take_code (aBool y) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int l) (AVal.int fe) (AVal.int sq) (AVal.int pe)
      (AVal.int op) = AVal.int 2 <->
      y = true /\ Not (l = e) /\ fe = e /\ op = 0 /\ Not (h = fe) /\ pe = h /\ sq = n := by
  cases y with
  | false => rw [take_no hl he hh hn h1 h2 h3 h4]; exact Iff.intro (fun h => by injection h with h; omega) (fun h => absurd h.1 (by decide))
  | true =>
    have k : db_replica_rule_take_code (aBool true) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int l) (AVal.int fe) (AVal.int sq) (AVal.int pe)
      (AVal.int op) = AVal.int 2 <-> Not (l = e) /\ fe = e /\ op = 0 /\ Not (h = fe) /\ pe = h /\ sq = n := by
      rw [take_yes hl he hh hn h1 h2 h3 h4]
      by_cases a : l = e \/ Not (fe = e)
      . simp only [a, reduceIte]; constructor
        . intro h; injection h with h; omega
        . intro h; rcases a with (a | a)
          . exact absurd a h.1
          . exact absurd h.2.1 a
      . have b : Not (l = e) /\ fe = e := by omega
        by_cases c : op = 0
        . by_cases d : h = fe
          . simp only [a, c, d, not_true, reduceIte, false_and, and_false, iff_false]
            intro h; injection h with h; revert h; split <;> omega
          . simp only [a, c, d, not_true, not_false_eq_true, reduceIte, b, true_and]
            have g : Not (h = e) := by rw [<- b.2]; exact d
            by_cases f : pe = h /\ sq = n <;> simp [f, g]
        . simp only [a, c, not_false_eq_true, reduceIte, false_and, and_false, iff_false]
          intro h; injection h with h; revert h; split <;> omega
    exact Iff.intro (fun h => And.intro rfl (k.1 h)) (fun h => k.2 h.2)

/-- A repeated "take my epoch" is confirmed exactly by a follower that has done it and has the entries it was sent
    after. No
other frame gets that answer. -/
theorem repeated_epoch_is_confirmed (e h n fe sq pe op l : Int) (y : Bool) (hl : num l) (he : num e) (hh : num h) (hn : num n)
    (h1 : num fe) (h2 : num sq) (h3 : num pe) (h4 : num op) :
    db_replica_rule_take_code (aBool y) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int l) (AVal.int fe) (AVal.int sq) (AVal.int pe)
      (AVal.int op) = AVal.int 3 <->
      y = true /\ Not (l = e) /\ fe = e /\ op = 0 /\ h = fe /\ sq <= n := by
  cases y with
  | false => rw [take_no hl he hh hn h1 h2 h3 h4]; exact Iff.intro (fun h => by injection h with h; omega) (fun h => absurd h.1 (by decide))
  | true =>
    have k : db_replica_rule_take_code (aBool true) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int l) (AVal.int fe) (AVal.int sq) (AVal.int pe)
      (AVal.int op) = AVal.int 3 <-> Not (l = e) /\ fe = e /\ op = 0 /\ h = fe /\ sq <= n := by
      rw [take_yes hl he hh hn h1 h2 h3 h4]
      by_cases a : l = e \/ Not (fe = e)
      . simp only [a, reduceIte]; constructor
        . intro h; injection h with h; omega
        . intro h; rcases a with (a | a)
          . exact absurd a h.1
          . exact absurd h.2.1 a
      . have b : Not (l = e) /\ fe = e := by omega
        by_cases c : op = 0
        . simp only [a, c, not_true, reduceIte, b, true_and]
          by_cases d : h = e
          . by_cases f : sq <= n <;> simp [d, f]
          . simp only [d, or_self, reduceIte, false_and, and_false, iff_false]
            intro h; injection h with h; revert h; split <;> omega
        . simp only [a, c, not_false_eq_true, reduceIte, false_and, and_false, iff_false]
          intro h; injection h with h; revert h; split <;> omega
    exact Iff.intro (fun h => And.intro rfl (k.1 h)) (fun h => k.2 h.2)

/-- The first i entries in the log of a replica are permanent exactly when it leads its epoch, its history is that epoch, i goes back at least to
its promotion, and a majority of the members has them. A primary that is no member of its group any more does not count itself. -/
theorem settled_log_is_on_a_majority (l e h s i f m : Int) (b : Bool) (hl : num l) (he : num e) (hh : num h) (hs : num s) (hi : num i)
    (hf : num f) (hm : num m) :
    db_replica_rule_settled_p (AVal.int l) (AVal.int e) (AVal.int h) (AVal.int s) (AVal.int i) (AVal.int f) (AVal.int m) (aBool b) = aTrue <->
      l = e /\ h = e /\ s <= i /\ f + (if b = true then 1 else 0) <= m /\ 2 * (f + (if b = true then 1 else 0)) > m := by
  rw [settled_val b hl he hh hs hi hf hm, istrue]

/-- An answer of a follower counts exactly when it comes from the directory that is asked, had promised this epoch and held the log of it at that moment. -/
theorem answer_is_about_the_log_of_the_epoch (e f k : Int) (y : Bool) (he : num e) (hf : num f) (hk : num k) :
    db_replica_rule_counts_p (aBool y) (AVal.int e) (AVal.int f) (AVal.int k) = aTrue <-> y = true /\ f = e /\ k = e := by
  rw [counts_val y he hf hk, istrue]

/-- A promise counts exactly when it is for this candidate and for the epoch for which it has asked, and comes from the directory that is asked. -/
theorem promise_answers_the_question (m o a b : Int) (y : Bool) (hm : num m) (ho : num o) (ha : num a) (hb : num b) :
    db_replica_rule_vote_p (aBool y) (AVal.int m) (AVal.int o) (AVal.int a) (AVal.int b) = aTrue <-> y = true /\ o = m /\ b = a := by
  rw [vote_val y hm ho ha hb, istrue]

/-- A candidacy always takes a new epoch: above the one that the replica has stored, which it can have promised to somebody else, and above the
highest one that it has seen when one step reaches that. -/
theorem candidate_takes_a_new_epoch (e m r : Int) (he : num e) (hm : num m) (m0 : m + 1 < 576460752303423488)
    (h : db_replica_rule_next_epoch (AVal.int e) (AVal.int m) = AVal.int r) :
    r = -1 \/ (e < r /\ r <= e + 65536 /\ r < 1048575 /\ (m < e + 65536 -> m < r) /\ (e + 65536 <= m -> r = e + 65536)) := by
  rw [next_val he hm m0] at h; injection h with h; subst h
  split
  . left; rfl
  . split
    . split
      . left; rfl
      . right; omega
    . split
      . left; rfl
      . right; split <;> omega

/-- It gets none exactly below epoch 0 and at the end of the range. -/
theorem candidacy_is_refused_at_the_end_of_the_range (e m : Int) (he : num e) (hm : num m) (m0 : m + 1 < 576460752303423488) :
    db_replica_rule_next_epoch (AVal.int e) (AVal.int m) = AVal.int (-1) <->
      (e < 0 \/ e + 1 >= 1048575 \/ (m >= e + 65536 /\ e + 65536 >= 1048575) \/ (m < e + 65536 /\ m + 1 >= 1048575)) := by
  rw [next_val he hm m0]; constructor
  . intro h; injection h with h; revert h; repeat (first | omega | split)
  . intro h; congr 1; repeat (first | omega | split)

/-- A replica that is asked to catch up comes at most one largest step closer and never as far as the epoch that is wanted. When it
can promise that epoch it stays where it is, so it doesn't matter how often it is asked. -/
theorem catching_up_stops_below_the_target (e w r : Int) (he : num e) (hw : num w) (e0 : 0 <= e) (h1 : e < w) (h2 : w < 1048575)
    (h : db_replica_rule_raise_epoch (AVal.int e) (AVal.int w) = AVal.int r) :
    e <= r /\ r < w /\ r <= e + 65536 /\ (w <= e + 65536 -> r = e) /\ (w > e + 65536 -> r = e + 65536) := by
  rw [raise_val he hw] at h; injection h with h; subst h
  split <;> (try split) <;> omega

/-- It is refused exactly outside of the range. -/
theorem catching_up_is_refused_outside_the_range (e w : Int) (he : num e) (hw : num w) :
    db_replica_rule_raise_epoch (AVal.int e) (AVal.int w) = AVal.int (-1) <-> (e < 0 \/ w >= 1048575) := by
  rw [raise_val he hw]; constructor
  . intro h; injection h with h; split at h
    . assumption
    . split at h <;> omega
  . intro h; simp only [h, reduceIte]

/-- Those who have a settled log and those who made a later primary, by a list that differs by one member at most, share a member. -/
theorem settled_log_meets_every_later_vote (l e h s i f m p k : Int) (b : Bool) (hl : num l) (he : num e) (hh : num h) (hs : num s) (hi : num i) (hf : num f)
    (hm : num m) (hp : num p) (hk : num k) (near : m <= k + 1 /\ k <= m + 1)
    (u : db_replica_rule_settled_p (AVal.int l) (AVal.int e) (AVal.int h) (AVal.int s) (AVal.int i) (AVal.int f) (AVal.int m) (aBool b) = aTrue)
    (v : db_replica_rule_won_p (AVal.int p) (AVal.int k) (aBool true) (aBool true) (AVal.int 0) (AVal.int 0) (aBool false) = aTrue) :
    (f + (if b = true then 1 else 0)) + (p + 1) > m /\ (f + (if b = true then 1 else 0)) + (p + 1) > k := by
  have z : num 0 := by unfold num; omega
  rw [settled_val b hl he hh hs hi hf hm, istrue] at u; rw [won_val _ _ _ hp hk z z, istrue] at v; omega

/-- A replica stores a request exactly when it leads its epoch, is a member, its history is that epoch, a majority has followed it in it, and no
move of an interval in its log is still open. -/
theorem nothing_is_stored_too_early (l e h o : Int) (b v : Bool) (hl : num l) (he : num e) (hh : num h) (ho : num o) :
    db_replica_rule_store_p (AVal.int l) (AVal.int e) (AVal.int h) (aBool b) (AVal.int o) (aBool v) = aTrue <->
      l = e /\ h = e /\ b = true /\ o = e /\ v = false := by
  rw [store_val b v hl he hh ho, istrue]

/-- A later epoch ends everything that a primary may do in its old one, without anybody ending its role: it settles nothing, stores nothing and
attaches nobody. And it promises, takes frames and takes a copy exactly like one that has never led. -/
theorem later_epoch_ends_the_role (l e h s i f m o b n fe fh fn : Int) (k v q : Bool) (hl : num l) (he : num e) (hh : num h) (hs : num s)
    (hi : num i) (hf : num f) (hm : num m) (ho : num o) (hb : num b) (hn : num n) (h1 : num fe) (h2 : num fh) (h3 : num fn) (up : l < e) :
    Not (db_replica_rule_settled_p (AVal.int l) (AVal.int e) (AVal.int h) (AVal.int s) (AVal.int i) (AVal.int f) (AVal.int m) (aBool k) = aTrue) /\
    Not (db_replica_rule_store_p (AVal.int l) (AVal.int e) (AVal.int h) (aBool k) (AVal.int o) (aBool v) = aTrue) /\
    db_replica_rule_attach_code (AVal.int l) (AVal.int e) (AVal.int b) (AVal.int s) (AVal.int n) (AVal.int fe) (AVal.int fh) (AVal.int fn)
      (aBool q) = AVal.int 0 /\
    db_replica_rule_promise_p (aBool k) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int l) (AVal.int fe) (AVal.int fh) (AVal.int fn) (aBool q) =
      db_replica_rule_promise_p (aBool k) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int (-1)) (AVal.int fe) (AVal.int fh) (AVal.int fn)
        (aBool q) /\
    db_replica_rule_take_code (aBool k) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int l) (AVal.int fe) (AVal.int fn) (AVal.int fh) (AVal.int o) =
      db_replica_rule_take_code (aBool k) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int (-1)) (AVal.int fe) (AVal.int fn) (AVal.int fh)
        (AVal.int o) /\
    db_replica_rule_install_p (aBool k) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int l) (AVal.int fe) (AVal.int fh) (AVal.int fn) =
      db_replica_rule_install_p (aBool k) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int (-1)) (AVal.int fe) (AVal.int fh) (AVal.int fn) := by
  have z : num (-1) := by unfold num; omega
  have a : Not (l = e) := by omega
  have b : Not (-1 = e) := by unfold num at hl; omega
  rw [settled_val k hl he hh hs hi hf hm, store_val k v hl he hh ho, attach_val q hl he hb hs hn h1 h2 h3, istrue, istrue,
    promise_val k q hl he hh hn h1 h2 h3, promise_val k q z he hh hn h1 h2 h3, take_val k hl he hh hn h1 h3 h2 ho, take_val k z he hh hn h1 h3 h2 ho,
    install_val k hl he hh hn h1 h2 h3, install_val k z he hh hn h1 h2 h3]
  refine .intro (by omega) (.intro (by omega) (.intro ?_ (.intro ?_ (.intro ?_ ?_)))); rw [ite_eq_left (by omega)]
  all_goals simp only [a, b]

/-- What is allowed only to a pair is allowed only to its members, and ends with the first membership change, also with one that is only
announced. -/
theorem pair_ends_with_a_change (k c : Int) (m p : Bool) (hk : num k) (hc : num c) :
    db_replica_rule_pair_p (aBool m) (AVal.int k) (AVal.int c) (aBool p) = aTrue <-> m = true /\ k = 2 /\ c = 0 /\ p = false := by
  rw [pair_val m p hk hc, istrue]

/-- An operator can let a replica go on alone exactly when it is one of an unchanged pair (pair-p), the directory that its list names as
the other one does not answer, it has a history or data, and there is a next epoch. -/
theorem last_of_a_pair_goes_on_alone (e h n : Int) (p o : Bool) (he : num e) (hh : num h) (hn : num n) :
    db_replica_rule_alone_p (AVal.int e) (AVal.int h) (AVal.int n) (aBool p) (aBool o) = aTrue <->
      p = true /\ o = false /\ (h >= 0 \/ n > 0) /\ 0 <= e /\ e + 1 < 1048575 := by
  rw [alone_val p o he hh hn, istrue]

/-- A connection of a group that wants a directory reaches exactly the directory with that id, in the group with that id, whatever
else answers at its port. So a replica that has lost its disk is no member any more, and neither is one that another group has, or one
without ids. -/
theorem member_is_a_directory_of_the_group (g k w i : Int) (hg : num g) (hk : num k) (hw : num w) (hi : num i) :
    db_replica_rule_speaks_p (AVal.int g) (AVal.int k) (AVal.int w) (AVal.int i) = aTrue <->
      Not (g = 0) /\ Not (w = 0) /\ g = k /\ w = i := by
  rw [speaks_val hg hk hw hi, istrue]

/-- Data is given exactly by a primary whose history is its own epoch, to a replica that has promised no later epoch and
whose log it covers. -/
theorem data_goes_only_to_older_logs (e h n fe fh fn : Int) (he : num e) (hh : num h) (hn : num n)
    (h1 : num fe) (h2 : num fh) (h3 : num fn) :
    db_replica_rule_give_p (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int fe) (AVal.int fh) (AVal.int fn) = aTrue <->
      h = e /\ Not (fe = -1) /\ fe <= e /\ 0 <= h /\ (h > fh \/ (h = fh /\ n >= fn)) := by
  rw [give_val he hh hn h1 h2 h3, istrue]; omega

/-- What a primary gives can be installed at that moment: no copy starts that can't end. -/
theorem given_copy_can_be_installed (e h n fe fh fn : Int) (he : num e) (hh : num h) (hn : num n)
    (h1 : num fe) (h2 : num fh) (h3 : num fn)
    (g : db_replica_rule_give_p (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int fe) (AVal.int fh) (AVal.int fn) = aTrue) :
    db_replica_rule_install_p (aBool true) (AVal.int fe) (AVal.int fh) (AVal.int fn) (AVal.int (-1)) (AVal.int e) (AVal.int h)
      (AVal.int n) = aTrue := by
  rw [give_val he hh hn h1 h2 h3, istrue] at g
  rw [install_val true (by unfold num; omega) h1 h2 h3 he hh hn, istrue]
  exact And.intro rfl g.2

/-- A complete copy replaces the log of a replica exactly when the replica does not lead, the copy was offered to this
directory, no later epoch than the one of the copy was promised, and the copy covers the log: neither a promise nor a log
ever goes back. -/
theorem copy_undoes_neither_promise_nor_log (e h n fe fh fn l : Int) (y : Bool) (hl : num l) (he : num e) (hh : num h) (hn : num n)
    (h1 : num fe) (h2 : num fh) (h3 : num fn) :
    db_replica_rule_install_p (aBool y) (AVal.int e) (AVal.int h) (AVal.int n) (AVal.int l) (AVal.int fe) (AVal.int fh)
        (AVal.int fn) = aTrue <->
      y = true /\ Not (l = e) /\ e <= fe /\ 0 <= fh /\ (fh > h \/ (fh = h /\ fn >= n)) := by
  rw [install_val y hl he hh hn h1 h2 h3, istrue]

/-- A change is announced exactly when no other one is pending, a majority has the whole log, and it adds a replica that
is no member or removes a member that is not the primary itself. -/
theorem one_valid_change_at_a_time (s p a b f : Bool) :
    db_replica_rule_announce_code (aBool s) (aBool p) (aBool a) (aBool b) (aBool f) = AVal.int 1 <->
      p = false /\ s = true /\ ((a = true /\ b = false) \/ (a = false /\ b = true /\ f = false)) := by
  rw [announce_val]; cases s <;> cases p <;> cases a <;> cases b <;> cases f <;> simp

/-- With nothing pending a change is refused for good exactly when it adds a member, or removes the primary itself or a
replica that is none. -/
theorem impossible_change_is_refused (s p a b f : Bool) :
    db_replica_rule_announce_code (aBool s) (aBool p) (aBool a) (aBool b) (aBool f) = AVal.int (-1) <->
      p = false /\ ((a = true /\ b = true) \/ (a = false /\ (b = false \/ f = true))) := by
  rw [announce_val]; cases s <;> cases p <;> cases a <;> cases b <;> cases f <;> simp

/-- The change is made exactly when a majority has its announcement, those after the change are ready, and the caller hasn't given up. -/
theorem change_follows_its_announcement (s r q : Bool) :
    db_replica_rule_change_code (aBool s) (aBool r) (aBool q) = AVal.int 2 <-> s = true /\ r = true /\ q = false := by
  rw [change_val]; cases s <;> cases r <;> cases q <;> simp

/-- An announcement is withdrawn exactly when a majority has it and the caller gives up. A replica that isn't ready yet only makes it
wait. -/
theorem announcement_is_withdrawn_on_demand (s r q : Bool) :
    db_replica_rule_change_code (aBool s) (aBool r) (aBool q) = AVal.int 3 <-> s = true /\ q = true := by
  rw [change_val]; cases s <;> cases r <;> cases q <;> simp

/-- The last change is taken back exactly when a majority has the whole log and no other one is announced. -/
theorem last_change_can_be_taken_back (s p : Bool) :
    db_replica_rule_undo_p (aBool s) (aBool p) = aTrue <-> s = true /\ p = false := by
  rw [undo_val, istrue]

/-- There are no other answers than those named above and 0, which does nothing: with the other claims that fixes every
answer of every function. -/
theorem every_other_answer_is_no (d e b s n fe fh fn : Int) (q l r u v : Bool) (hd : num d) (he : num e) (hb : num b)
    (hs : num s) (hn : num n) (h1 : num fe) (h2 : num fh) (h3 : num fn) :
    (exists c : Int, db_replica_rule_lead_code (AVal.int e) (AVal.int b) (AVal.int s) (AVal.int fe) (AVal.int fh) (AVal.int fn) (aBool q)
      (aBool l) = AVal.int c /\ 0 <= c /\ c <= 2) /\
    (exists c : Int, db_replica_rule_attach_code (AVal.int d) (AVal.int e) (AVal.int b) (AVal.int s) (AVal.int n) (AVal.int fe)
      (AVal.int fh) (AVal.int fn) (aBool q) = AVal.int c /\ 0 <= c /\ c <= 2) /\
    (exists c : Int, db_replica_rule_take_code (aBool l) (AVal.int e) (AVal.int b) (AVal.int s) (AVal.int d) (AVal.int fe)
        (AVal.int fh) (AVal.int fn) (AVal.int n) = AVal.int c /\ 0 <= c /\ c <= 3) /\
    (exists c : Int, db_replica_rule_announce_code (aBool q) (aBool l) (aBool r) (aBool u) (aBool v) = AVal.int c /\
      -1 <= c /\ c <= 1) /\
    (exists c : Int, db_replica_rule_change_code (aBool q) (aBool l) (aBool r) = AVal.int c /\
      (c = 0 \/ c = 2 \/ c = 3)) /\
    (exists c : Int, db_replica_rule_start_code (AVal.int e) (AVal.int b) (AVal.int s) (aBool q) (aBool l) = AVal.int c /\ 0 <= c /\ c <= 2) := by
  rw [lead_val q l he hb hs h1 h2 h3, attach_val q hd he hb hs hn h1 h2 h3, take_val l hd he hb hs h1 h2 h3 hn, announce_val, change_val,
    start_val q l he hb hs]
  refine .intro (.intro _ (.intro rfl ?_)) (.intro (.intro _ (.intro rfl ?_)) (.intro (.intro _ (.intro rfl ?_)) (.intro (.intro _ (.intro rfl ?_))
    (.intro (.intro _ (.intro rfl ?_)) (.intro _ (.intro rfl ?_))))))
  all_goals repeat (first | split | omega)

end DbReplicaRuleProofs
