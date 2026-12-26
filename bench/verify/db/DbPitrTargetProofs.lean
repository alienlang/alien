-- @alien-proof: proof-of-extracted
-- @alien-extraction-check: bench/verify/bound/check-bound-extraction.aln
/- Stop test of point-in-time recovery, proved over the shipped code (lib/db/pitr.aln).

   Replay of archived and live log records stops at the first record for which `record-past-target-p` is true.

   Limits: this is the stop test, not the replay loop. Commit times need not rise with the LSN: a record after the first
   one past the target time is left out even when its own time is earlier.
-/

-- BEGIN EXTRACTED BOUND
-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace DbPitrTargetProofs

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

inductive DbPitrPitrtarget where
  | db_pitr_pitrtargetlsn (target_lsn : Int) : DbPitrPitrtarget
  | db_pitr_pitrtargetts (target_ts : Int) : DbPitrPitrtarget
  | db_pitr_pitrtargetlatest : DbPitrPitrtarget
  deriving Repr, DecidableEq

/-- Alien type: (target : DbPitrPitrtarget) -> (end_lsn : Int) -> (commit_ts : Int) -> Bool -/
def db_pitr_record_past_target_p (__xal_var_target : AVal) (__xal_var_end_45_lsn : AVal) (__xal_var_commit_45_ts : AVal) : AVal :=
  (aGuardTy ((fun __xal_v => aIsDataTag "__data_18:db.pitr/pitrtarget:db.pitr/pitrtargetlsn" __xal_v || aIsDataTag "__data_18:db.pitr/pitrtarget:db.pitr/pitrtargetts" __xal_v || aIsDataTag "__data_18:db.pitr/pitrtarget:db.pitr/pitrtargetlatest" __xal_v) __xal_var_target) __xal_var_target (aGuard (aIn61 __xal_var_end_45_lsn) (aGuard (aIn61 __xal_var_commit_45_ts) (let __xal_m := __xal_var_target; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 2)))) (aPatDataTag __xal_m "__data_18:db.pitr/pitrtarget:db.pitr/pitrtargetlsn")) (aUnmodelled "match:173-99-698-2569457542-3484138516-1165101370-3873741894" __xal_m)) then (let __xal_var_tlsn := (aVecRef __xal_m (AVal.int 1)); (aFxGt __xal_var_end_45_lsn __xal_var_tlsn)) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 2)))) (aPatDataTag __xal_m "__data_18:db.pitr/pitrtarget:db.pitr/pitrtargetts")) (aUnmodelled "match:172-99-307-3433267904-1904610282-2768533362-1968582088" __xal_m)) then (let __xal_var_tts := (aVecRef __xal_m (AVal.int 1)); (aFxGt __xal_var_commit_45_ts __xal_var_tts)) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:db.pitr/pitrtarget:db.pitr/pitrtargetlatest")) (aUnmodelled "match:176-8-8-392427700-1632359078-1371010358-628094732" __xal_m)) then AVal.nil else AVal.nil)))))))

namespace AlienNative

-- [alien-lean --typed] omitted DbPitrTargetProofs.AlienNative.db_pitr_record_past_target_p: unsupported parameter or return type
end AlienNative

end DbPitrTargetProofs
-- END EXTRACTED BOUND

namespace DbPitrTargetProofs

open AlienPrelude

set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

/-- A value of an `i64` parameter: a 61-bit fixnum. -/
def fix (n : Int) : Prop := -aFxHalf <= n /\ n < aFxHalf

variable [AValModel]

/-- The two forms in which simp leaves a fixnum guard. -/
private theorem raw {n : Int} (h : fix n) : (-1152921504606846976 <= n /\ n <= 1152921504606846975) := by
  have a := h.1; have b := h.2; unfold aFxHalf at a b; omega

private theorem pr {n : Int} (h : fix n) : (-aFxHalf <= n /\ n < aFxHalf) := h

-- BEGIN SUPPORT
-- BEGIN CLAIMS

/-- Replay to an LSN stops at the first record that ends after it. -/
theorem lsn_target_stops_after_target (target lsn ts : Int) (ht : fix target) (hl : fix lsn) (hs : fix ts) :
    db_pitr_record_past_target_p (AVal.vec [AVal.err "__data_18:db.pitr/pitrtarget:db.pitr/pitrtargetlsn",
      AVal.int target]) (AVal.int lsn) (AVal.int ts) = aTrue <-> lsn > target := by
  unfold db_pitr_record_past_target_p
  simp [raw hl, raw hs, pr ht, pr hl, pr hs]

/-- Replay to a timestamp stops at the first record committed after it. -/
theorem ts_target_stops_after_target (target lsn ts : Int) (ht : fix target) (hl : fix lsn) (hs : fix ts) :
    db_pitr_record_past_target_p (AVal.vec [AVal.err "__data_18:db.pitr/pitrtarget:db.pitr/pitrtargetts",
      AVal.int target]) (AVal.int lsn) (AVal.int ts) = aTrue <-> ts > target := by
  unfold db_pitr_record_past_target_p
  simp [raw hl, raw hs, pr ht, pr hl, pr hs]

/-- Replay to the latest state never stops early. -/
theorem latest_target_never_stops (lsn ts : Int) (hl : fix lsn) (hs : fix ts) :
    db_pitr_record_past_target_p (AVal.vec [AVal.err "__data_18:db.pitr/pitrtarget:db.pitr/pitrtargetlatest"])
      (AVal.int lsn) (AVal.int ts) = AVal.nil := by
  unfold db_pitr_record_past_target_p
  simp [raw hl, raw hs]

end DbPitrTargetProofs
