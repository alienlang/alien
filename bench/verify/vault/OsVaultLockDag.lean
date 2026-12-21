-- @alien-proof: design-spec
-- Abstract lock-ordering DAG acyclicity specification for AlienKey Vault (zero concrete runtime constants; imported by extracted OsVaultObligations.lean).
/-
  OsVaultLockDag: formal Lean 4 proof of strict acyclicity and non-inversion of the
  AlienKey Vault lock DAG, including dom=18 user-space VaultStoreLock (rank 1) strictly
  outside all kernel locks (ConsentLedgerLock 3, VaultLeaseLock 4b, DomainProvLock 5,
  PermitLock 7) and disjoint from MediaSessionLock (4), without modifying bench/verify/os/.
  Init-only Lean 4.36.0, zero sorry, zero axiom, zero native_decide, 100% #print axioms audited.
  Specification: docs/ALIEN-OS-VAULT-DESIGN.md Sections 2.1, 6.3.
-/

namespace OsVaultLockDag

/-- Locks participating in the AlienKey Vault and Desktop Shell kernel fence transitions. -/
inductive VaultLock where
  | vaultStore     -- Rank 1: dom=18 user-space durable A/B I/O serialization (never acquired by kernel)
  | consentLedger  -- Rank 3: dom=1 kernel ConsentLedgerLock
  | mediaSession   -- Rank 4: dom=1 kernel MediaSessionLock (strictly disjoint from VaultLeaseLock)
  | vaultLease     -- Rank 4b: dom=1 kernel VaultLeaseLock
  | domainProv     -- Rank 5: dom=1 kernel DomainProvLock[dom]
  | permit         -- Rank 7: dom=1 kernel PermitLock (innermost leaf)
  deriving DecidableEq, Repr

/-- Scaled integer rank (2x Desktop rank so VaultLeaseLock sits cleanly at 4b = 9 between 3 and 5). -/
def lockRank : VaultLock -> Nat
  | .vaultStore    => 2
  | .consentLedger => 6
  | .mediaSession  => 8
  | .vaultLease    => 9
  | .domainProv    => 10
  | .permit        => 14

/-- True iff the lock resides inside the kernel compartment (dom = 1). -/
def isKernelLock : VaultLock -> Bool
  | .vaultStore => false
  | _           => true

/-- Allowed direct lock-nesting edges in the AlienKey Vault subsystem. -/
def allowedEdge (a b : VaultLock) : Bool :=
  match a, b with
  | .vaultStore, .vaultLease    => true  -- Bounded non-I/O anchor CAS epoch check (1 < 4b)
  | .consentLedger, .vaultLease => true  -- Receipt burn + lease mint / lock fence (3 < 4b)
  | .consentLedger, .domainProv => true  -- Desktop consent delivery (3 < 5)
  | .consentLedger, .permit     => true  -- Desktop consent publication (3 < 7)
  | .mediaSession, .domainProv  => true  -- Desktop media delivery (4 < 5)
  | .mediaSession, .permit      => true  -- Desktop media permit (4 < 7)
  | .vaultLease, .domainProv    => true  -- Reveal delivery cut into dom=19 (4b < 5)
  | .vaultLease, .permit        => true  -- Phase 1 reserve, Phase 3 publish, lock fence (4b < 7)
  | .domainProv, .permit        => true  -- Innermost publication fence (5 < 7)
  | _, _                        => false

/-- Reflexive-transitive reachability in the allowed lock-nesting graph (non-empty paths). -/
inductive Reaches : VaultLock -> VaultLock -> Prop where
  | step {a b : VaultLock} : allowedEdge a b = true -> Reaches a b
  | trans {a b c : VaultLock} : allowedEdge a b = true -> Reaches b c -> Reaches a c

/-- Every allowed direct edge strictly increases lockRank. -/
theorem edge_strictly_increasing : ∀ a b : VaultLock,
    allowedEdge a b = true -> lockRank a < lockRank b := by
  intro a b h
  cases a <;> cases b <;> simp [allowedEdge, lockRank] at h ⊢

/-- Every non-empty path in the lock DAG strictly increases lockRank. -/
theorem reaches_strictly_increasing {a b : VaultLock} (h : Reaches a b) :
    lockRank a < lockRank b := by
  induction h with
  | step e => exact edge_strictly_increasing _ _ e
  | trans e _ ih => exact Nat.lt_trans (edge_strictly_increasing _ _ e) ih

/-- Strict acyclicity: no lock can reach itself through any non-empty nesting chain. -/
theorem lock_dag_acyclic : ∀ l : VaultLock, ¬ Reaches l l := by
  intro l h
  exact Nat.lt_irrefl (lockRank l) (reaches_strictly_increasing h)

/-- Kernel-never-acquires-store: no kernel lock can directly or transitively acquire VaultStoreLock. -/
theorem kernel_never_acquires_vault_store : ∀ k : VaultLock,
    isKernelLock k = true -> ¬ Reaches k .vaultStore := by
  intro k hk hreach
  have hlt := reaches_strictly_increasing hreach
  cases k <;> simp [isKernelLock, lockRank] at hk hlt

/-- PermitLock is a strict innermost leaf: no lock may be acquired while holding PermitLock. -/
theorem permit_is_strict_leaf : ∀ b : VaultLock, allowedEdge .permit b = false := by
  intro b
  cases b <;> rfl

/-- Disjointness: VaultLeaseLock and MediaSessionLock can never reach each other in either direction. -/
theorem vault_lease_media_disjoint :
    (¬ Reaches .vaultLease .mediaSession) /\ (¬ Reaches .mediaSession .vaultLease) := by
  constructor
  · intro h
    have hlt := reaches_strictly_increasing h
    simp [lockRank] at hlt
  · intro h
    cases h with
    | step e => simp [allowedEdge] at e
    | trans e h2 =>
      cases ‹VaultLock› <;> simp [allowedEdge] at e
      · have hlt := reaches_strictly_increasing h2
        simp [lockRank] at hlt
      · have hlt := reaches_strictly_increasing h2
        simp [lockRank] at hlt

/-- Exact permitted canonical vault chains (receipt burn+mint, reveal cut, CAS check) are valid paths. -/
theorem canonical_vault_chains_admitted :
    Reaches .consentLedger .permit /\
    Reaches .vaultLease .permit /\
    Reaches .vaultStore .vaultLease /\
    allowedEdge .vaultLease .domainProv = true /\
    allowedEdge .domainProv .permit = true := by
  refine ⟨?_, ?_, ?_, rfl, rfl⟩
  · exact Reaches.trans (b := .vaultLease) rfl (Reaches.step rfl)
  · exact Reaches.step rfl
  · exact Reaches.step rfl

end OsVaultLockDag
