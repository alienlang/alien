import Std.Tactic

/-! Mechanized bitwise capability lattice, nonlinear pixel-budget, BIPC cumulative
    stream bound, and frame-quarantine safety proofs for AlienBrowser
    (`docs/ALIEN-BROWSER-DESIGN.md` §4.4, companion to `lib/exp/browser/verify_sec.aln`).
    Checked with `bench/verify/run_verify.aln --verify-acr-file` (0 sorry,
    -DwarningAsError=true, axioms restricted to propext/Classical.choice/Quot.sound). -/

namespace AlienBrowserSec

/-- Attenuate a capability bitmask against a parent mask. -/
def capAttenuate (parent mask : BitVec 32) : BitVec 32 :=
  parent &&& mask

/-- One-shot AlienOS derivation strips both GRANT (32) and REVOKE (64), i.e., mask 96. -/
def capOneShotStripGK (rights : BitVec 32) : BitVec 32 :=
  rights &&& (~~~(96#32))

/-- Effective capability bitmask intersecting document, policy, and broker grant masks. -/
def capEffective (docMask policyMask grantMask : BitVec 32) : BitVec 32 :=
  docMask &&& policyMask &&& grantMask

/-- Whether all bits in `req` are granted (non-empty request required). -/
def capAllows (docMask policyMask grantMask req : BitVec 32) : Bool :=
  req != 0#32 && ((capEffective docMask policyMask grantMask &&& req) == req)

/-- Attenuation never introduces any bit absent from `parent`. -/
theorem cap_attenuate_subset (parent mask : BitVec 32) :
    (capAttenuate parent mask &&& ~~~parent) = 0#32 := by
  unfold capAttenuate
  apply BitVec.eq_of_getLsbD_eq
  intro i _hi
  simp only [BitVec.getLsbD_and, BitVec.getLsbD_not, BitVec.getLsbD_zero]
  cases decide (i < 32) <;> cases parent.getLsbD i <;> cases mask.getLsbD i <;> rfl

/-- Attenuation is idempotent. -/
theorem cap_attenuate_idempotent (parent mask : BitVec 32) :
    capAttenuate (capAttenuate parent mask) mask = capAttenuate parent mask := by
  unfold capAttenuate
  apply BitVec.eq_of_getLsbD_eq
  intro i _hi
  simp only [BitVec.getLsbD_and]
  cases parent.getLsbD i <;> cases mask.getLsbD i <;> rfl

/-- Attenuation is monotone with respect to subset order (`a ⊆ b`). -/
theorem cap_attenuate_monotone (a b mask : BitVec 32) (hsub : (a &&& ~~~b) = 0#32) :
    (capAttenuate a mask &&& ~~~(capAttenuate b mask)) = 0#32 := by
  unfold capAttenuate
  apply BitVec.eq_of_getLsbD_eq
  intro i _hi
  have hbit := congrArg (fun v => v.getLsbD i) hsub
  simp only [BitVec.getLsbD_and, BitVec.getLsbD_not, BitVec.getLsbD_zero] at hbit ⊢
  cases decide (i < 32) <;> cases ha : a.getLsbD i <;> cases hb : b.getLsbD i <;>
    cases hm : mask.getLsbD i <;> simp_all

/-- One-shot derivation strips BOTH G (32) and K (64) bits unconditionally. -/
theorem cap_oneshot_strips_grant_and_revoke (rights : BitVec 32) :
    (capOneShotStripGK rights &&& 96#32) = 0#32 := by
  unfold capOneShotStripGK
  apply BitVec.eq_of_getLsbD_eq
  intro i _hi
  simp only [BitVec.getLsbD_and, BitVec.getLsbD_not, BitVec.getLsbD_zero]
  cases decide (i < 32) <;> cases rights.getLsbD i <;> cases (96#32).getLsbD i <;> rfl

/-- One-shot derivation is a subset of the original rights. -/
theorem cap_oneshot_subset (rights : BitVec 32) :
    (capOneShotStripGK rights &&& ~~~rights) = 0#32 := by
  unfold capOneShotStripGK
  apply BitVec.eq_of_getLsbD_eq
  intro i _hi
  simp only [BitVec.getLsbD_and, BitVec.getLsbD_not, BitVec.getLsbD_zero]
  cases decide (i < 32) <;> cases rights.getLsbD i <;> cases (96#32).getLsbD i <;> rfl

/-- A `(caps none)` document (`docMask = 0`) never allows any non-zero capability request. -/
theorem cap_allows_zero_doc_mask (policyMask grantMask req : BitVec 32) :
    capAllows 0#32 policyMask grantMask req = false := by
  unfold capAllows capEffective
  by_cases h0 : req = 0#32
  · subst h0; simp
  · have hne : (0#32 &&& policyMask &&& grantMask &&& req) = 0#32 := by
      apply BitVec.eq_of_getLsbD_eq
      intro i _hi
      simp
    rw [hne]
    have hbeq : (0#32 == req) = false := beq_false_of_ne (Ne.symm h0)
    simp [hbeq]

/-- Attenuating `docMask` can never grant a capability that the parent mask denied. -/
theorem cap_allows_attenuated_implies_parent (parent mask policyMask grantMask req : BitVec 32)
    (h : capAllows (capAttenuate parent mask) policyMask grantMask req = true) :
    capAllows parent policyMask grantMask req = true := by
  unfold capAllows capEffective capAttenuate at *
  rw [Bool.and_eq_true] at h ⊢
  refine ⟨h.1, ?_⟩
  rw [beq_iff_eq] at h ⊢
  apply BitVec.eq_of_getLsbD_eq
  intro i _hi
  have hbit := congrArg (fun v => v.getLsbD i) h.2
  simp only [BitVec.getLsbD_and] at hbit ⊢
  cases hp : parent.getLsbD i <;> cases hm : mask.getLsbD i <;>
    cases hpo : policyMask.getLsbD i <;> cases hg : grantMask.getLsbD i <;>
    cases hr : req.getLsbD i <;> simp_all

/-- Nonlinear pixel-budget safety: checked division guarantees `w * h <= maxPx`. -/
theorem pixel_budget_mul_bound (w h maxPx : Nat) (_hh : 0 < h) (hle : w ≤ maxPx / h) :
    w * h ≤ maxPx := by
  have h1 : w * h ≤ (maxPx / h) * h := Nat.mul_le_mul_right h hle
  have h2 : (maxPx / h) * h ≤ maxPx := by
    have hdiv := Nat.div_add_mod maxPx h
    rw [Nat.mul_comm]
    omega
  exact Nat.le_trans h1 h2

/-- BIPC v1 cumulative checked-addition stream bound (covers partial final chunks). -/
theorem bipc_stream_add_bound (acc chunkDataLen maxStreamBytes : Nat)
    (hacc : acc ≤ maxStreamBytes) (hchunk : chunkDataLen ≤ 4056)
    (hfit : chunkDataLen ≤ maxStreamBytes - acc) :
    acc + chunkDataLen ≤ maxStreamBytes ∧ chunkDataLen ≤ 4056 := by
  exact ⟨by omega, hchunk⟩

/-- BIPC v1 chunk ceiling (`4137` chunks of `4056 B`) covers `16 MiB + 32 B` SHA-256 trailer. -/
theorem bipc_max_chunks_covers_16mib_plus_trailer :
    16777216 + 32 ≤ 4137 * 4056 := by
  decide

/-- 7-state frame transition model matching `lib/exp/browser/verify_sec.aln`. -/
def frameStep (state ownerGen callerGen op : Int) : Int :=
  if op = 0 then (if state = 0 then 1 else -3)
  else if op = 9 then (if state = 0 then 0 else 4)
  else if op = 1 ∨ op = 2 ∨ op = 5 ∨ op = 6 then
    if callerGen ≠ ownerGen then -1
    else if op = 1 then (if state = 1 then 1 else if state ≥ 2 then -2 else -3)
    else if op = 2 then (if state = 1 then 2 else if state ≥ 2 then -2 else -3)
    else if op = 5 then (if state = 1 then 5 else if state ≥ 2 then -2 else -3)
    else (if state = 5 then 1 else -3)
  else if op = 7 then (if state = 5 then 2 else -3)
  else if op = 8 then (if state = 5 then 6 else -3)
  else if op = 3 then (if state = 2 then 3 else -3)
  else if op = 4 then (if state = 3 ∨ state = 4 then 0 else -3)
  else -3

/-- A quarantined frame (state 6) can never be received by compositor or written/sent by a tab. -/
theorem frame_quarantined_never_published (ownerGen callerGen op : Int)
    (hop : op = 1 ∨ op = 2 ∨ op = 3 ∨ op = 5 ∨ op = 6 ∨ op = 7) :
    frameStep 6 ownerGen callerGen op < 0 := by
  unfold frameStep
  rcases hop with rfl | rfl | rfl | rfl | rfl | rfl <;>
    (try split) <;> (try split) <;> omega

/-- Every non-crash operation on a quarantined frame either rejects (< 0) or reclaims (4) via op 9. -/
theorem frame_quarantined_escape_only_crash (ownerGen callerGen op : Int)
    (hop : 0 ≤ op ∧ op ≤ 9) (hres : 0 ≤ frameStep 6 ownerGen callerGen op) :
    op = 9 ∧ frameStep 6 ownerGen callerGen op = 4 := by
  have hcases :
      op = 0 ∨ op = 1 ∨ op = 2 ∨ op = 3 ∨ op = 4 ∨
      op = 5 ∨ op = 6 ∨ op = 7 ∨ op = 8 ∨ op = 9 := by omega
  rcases hcases with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
  · simp [frameStep] at hres
  · unfold frameStep at hres; split at hres <;> omega
  · unfold frameStep at hres; split at hres <;> omega
  · simp [frameStep] at hres
  · simp [frameStep] at hres
  · unfold frameStep at hres; split at hres <;> omega
  · unfold frameStep at hres; split at hres <;> omega
  · simp [frameStep] at hres
  · simp [frameStep] at hres
  · simp [frameStep]

end AlienBrowserSec
