-- @alien-proof: design-model-only
-- This file does not detect regressions in shipped .aln code.
-- It holds no theorem. It prints the axioms of the three AlienFSM model files.
/-
  AlienFSM/Audit.lean
  Mechanically audits EVERY theorem's axiom dependencies under Lean 4.36.0.
  Requires ONLY standard Lean core axioms: `{propext, Quot.sound, Classical.choice}`.
  ZERO `sorryAx`, ZERO `Lean.ofReduceBool` (`native_decide`), ZERO custom axioms.
-/
import AlienFSM.Spec
import AlienFSM.Bitmask
import AlienFSM.RollbackSpeculative

#print axioms AlienFSM.canAcceptEof_eq_stackEofOk
#print axioms AlienFSM.stepByte_fuel_sufficient
#print axioms AlienFSM.utf8_dfa_sound_complete
#print axioms AlienFSM.utf8_split_token_composition
#print axioms AlienFSM.Bitmask.getBit_setBit
#print axioms AlienFSM.bulk_self_loop_certificate
#print axioms AlienFSM.mask_soundness
#print axioms AlienFSM.accepted_seq_sound
#print axioms AlienFSM.mask_completeness
#print axioms AlienFSM.delta_cache_insert_lookup_equiv
#print axioms AlienFSM.low_water_rollback_exact
#print axioms AlienFSM.failed_accept_zero_mutation
#print axioms AlienFSM.pruned_subtree_soundness
#print axioms AlienFSM.speculative_tree_equivalence
#print axioms AlienFSM.commit_tree_path_equiv
