-- @alien-proof: design-model-only
-- Only some theorems in this file detect regressions in shipped .aln code.
-- Mixed file, so it takes the weaker class. P1 to P9 are about extracted definitions and can catch a change there.
-- P10a to P10d are about ErasureModelState, a hand-written model that nothing ties to the shipped code.
import PrivacyPolicyExtracted

/-!
  PrivacySafety.lean -- Formal Safety Proofs Directly Over Mechanically Extracted Alien Code
  (Init-only Lean 4.36.0, 0 sorry, 0 admit, 0 native_decide, 0 custom axioms).

  Theorems P1-P9 and P11 are proved directly over the actual executable Alien functions in
  `lib/privacy/policy.aln`, mechanically extracted by `build/alien-lean` into
  `bench/verify/privacy/PrivacyPolicyExtracted.lean`:
    - P1: Owner-only (`vis = 2`) requires `viewer_id = owner_id` and `1 <= viewer_id <= 2^52 - 1`.
    - P2: Owner-only unconditionally blocks unauthenticated / guest viewers (`viewer_id <= 0`).
    - P3: Owner-only unconditionally blocks any non-owner (`viewer_id != owner_id`), even with all roles.
    - P4: Owner-only (`vis = 2`) and every restricted visibility (`vis >= 2`) are NEVER admitted
          by public sinks (`privacy_public_sink_allowed_core`) or shared exports (`privacy_shared_export_allowed_core`).
    - P5: Purpose soundness (valid single purpose bit in {1,2,4,8,16,32}, mask in [0, 63], bit set).
    - P6: Consent soundness (valid consent mask in [0, 63], flag in {0, 1}, bit set for non-core/security).
    - P7: Deny-by-default & unconditional entry bounds per exact signature (including VIS-PUBLIC + rc=0).
    - P8: Role strictness (`vis = 4` requires valid viewer, `0 < req_roles <= 2^30-1`, all bits present).
    - P9: Projection non-leakage directly over the extracted `privacy_filter_field_pairs` function.
    - P11: Exact decision tables for all three gates; P9c, P9d: exact rule lookup and projection steps.
    - native_purpose_ok_iff: Exact native purpose admission, with a boxed representation bridge on fix61 inputs.
    - P10: Abstract durable erasure & consent-withdrawal state-machine model theorem (explicitly
           scoped as a model theorem, distinct from extracted P1-P9).
-/

namespace PrivacySafety

open AlienPrelude
open PrivacyPolicyExtracted

/-- Signed 61-bit fixnum range (`[-2^60, 2^60 - 1]`), matching Alien's `aIsFix` / `aIn61`. -/
def inFix61 (x : Int) : Prop :=
  -1152921504606846976 ≤ x ∧ x ≤ 1152921504606846975

/-- On any signed fix61 integer, `aFxWrap` is the identity. -/
theorem aFxWrap_eq_self {x : Int} (h : inFix61 x) : aFxWrap x = x := by
  unfold inFix61 at h
  change (if x % 2305843009213693952 ≥ 1152921504606846976 then x % 2305843009213693952 - 2305843009213693952 else x % 2305843009213693952) = x
  split <;> omega

#print axioms aFxWrap_eq_self

/-- `aFxWrap` always lands inside `inFix61`. -/
private theorem aFxWrap_inFix61 (x : Int) : inFix61 (aFxWrap x) := by
  unfold inFix61; dsimp only [aFxWrap, aFxModVal, aFxHalf]
  have hlo : 0 <= x.emod 2305843009213693952 := Int.emod_nonneg x (by decide)
  have hhi : x.emod 2305843009213693952 < 2305843009213693952 := Int.emod_lt_of_pos x (by decide)
  by_cases hc : x.emod 2305843009213693952 >= 1152921504606846976
  · simp only [hc, ↓reduceIte]; omega
  · simp only [hc, ↓reduceIte]; omega

/-- `aFxWrap` is idempotent, so `aFxWrap (aFxAndInt a b) = aFxAndInt a b`. -/
private theorem aFxWrap_aFxAndInt (a b : Int) : aFxWrap (aFxAndInt a b) = aFxAndInt a b :=
  aFxWrap_eq_self (aFxWrap_inFix61 _)

private theorem wrap0 : aFxWrap 0 = 0 := rfl
private theorem wrap1 : aFxWrap 1 = 1 := rfl
private theorem wrap2 : aFxWrap 2 = 2 := rfl
private theorem wrap3 : aFxWrap 3 = 3 := rfl
private theorem wrap4 : aFxWrap 4 = 4 := rfl
private theorem wrap8 : aFxWrap 8 = 8 := rfl
private theorem wrap16 : aFxWrap 16 = 16 := rfl
private theorem wrap32 : aFxWrap 32 = 32 := rfl
private theorem wrap63 : aFxWrap 63 = 63 := rfl
private theorem wrapRoleMax : aFxWrap 1073741823 = 1073741823 := rfl
private theorem wrapIdMax : aFxWrap 4503599627370495 = 4503599627370495 := rfl

/-- Convenience alias for the extracted typed per-field read decision. -/
abbrev fieldAllowed := privacy_policy_privacy_field_allowed_core_typed
/-- Convenience alias for the extracted typed public-sink gate. -/
abbrev publicSinkAllowed := privacy_policy_privacy_public_sink_allowed_core_typed
/-- Convenience alias for the extracted typed shared-export gate. -/
abbrev sharedExportAllowed := privacy_policy_privacy_shared_export_allowed_core_typed

/-- An authenticated principal: `1 <= id <= 2^52 - 1`. -/
def ValidId (id : Int) : Prop := 1 <= id /\ id <= 4503599627370495

/-- Viewers admitted by each visibility code: anyone, any principal, the owner, the owner or a full role holder, or a
    full role holder. Every other code admits nobody. -/
def VisAdmits (vis vid oid vroles rr : Int) : Prop :=
  (0 <= vroles /\ vroles <= 1073741823) /\ (0 <= rr /\ rr <= 1073741823) /\
  (vis = 0 \/ (vis = 1 /\ ValidId vid) \/ (vis = 2 /\ ValidId vid /\ vid = oid) \/
    (vis = 3 /\ ValidId vid /\ (vid = oid \/ (0 < rr /\ aFxAndInt vroles rr = rr))) \/
    (vis = 4 /\ ValidId vid /\ 0 < rr /\ aFxAndInt vroles rr = rr))

/-- One purpose bit in 1, 2, 4, 8, 16, 32 that a six-bit purpose mask allows. -/
def PurposeAdmits (ap purp : Int) : Prop :=
  (0 <= ap /\ ap <= 63) /\ (purp = 1 \/ purp = 2 \/ purp = 4 \/ purp = 8 \/ purp = 16 \/ purp = 32) /\
  aFxAndInt ap purp = purp

/-- Consent is not required, the purpose is core or security, or the subject opted in to the purpose. -/
def ConsentAdmits (rc cm purp : Int) : Prop :=
  (0 <= cm /\ cm <= 63) /\ (rc = 0 \/ (rc = 1 /\ (purp = 1 \/ purp = 32 \/ aFxAndInt cm purp = purp)))

/-- The native purpose gate admits only a known one-bit request contained in a valid six-bit mask.
    This is the common purpose check used by the field, public sink, and shared export decisions. -/
theorem native_purpose_ok_iff (mask purpose : Int64) :
    AlienNative.privacy_policy_privacy_purpose_ok mask purpose = true <->
    (0 <= mask.toInt /\ mask.toInt <= 63) /\
    (purpose.toInt = 1 \/ purpose.toInt = 2 \/ purpose.toInt = 4 \/
      purpose.toInt = 8 \/ purpose.toInt = 16 \/ purpose.toInt = 32) /\
    (mask.toInt.toNat &&& purpose.toInt.toNat) = purpose.toInt.toNat := by
  simp only [AlienNative.privacy_policy_privacy_purpose_ok,
    AlienNative.privacy_policy_privacy_valid_purp_mask_p, AlienNative.privacy_policy_privacy_single_purpose_p,
    AlienTypedPrelude.aFx61Ge, AlienTypedPrelude.aFx61Le, AlienTypedPrelude.aFx61Eq,
    Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]
  change ((0 <= mask.toInt /\ mask.toInt <= 63) /\
    (purpose.toInt = 1 \/ purpose.toInt = 2 \/ purpose.toInt = 4 \/
      purpose.toInt = 8 \/ purpose.toInt = 16 \/ purpose.toInt = 32) /\
    (AlienTypedPrelude.aFx61And mask purpose).toInt = purpose.toInt) <-> _
  refine and_congr_right (fun hm => and_congr_right (fun hp => ?_))
  have hp0 : 0 <= purpose.toInt := by omega
  have residue (n : Int) (h0 : 0 <= n) (h63 : n <= 63) : (Int.emod n aFxModVal).toNat = n.toNat := by
    change (n % aFxModVal).toNat = n.toNat
    rw [Int.emod_eq_of_lt h0 (by simp only [aFxModVal]; omega)]
  have hbits : mask.toInt.toNat &&& purpose.toInt.toNat <= 63 :=
    Nat.le_trans Nat.and_le_left (by omega)
  have hfix : AlienTypedPrelude.alienInFix61 ((mask.toInt.toNat &&& purpose.toInt.toNat : Nat) : Int) := by
    unfold AlienTypedPrelude.alienInFix61
    simp only [aFxHalf]
    omega
  simp only [AlienTypedPrelude.aFx61And, AlienTypedPrelude.aFx61OfInt_toInt, aFxAndInt,
    residue _ hm.1 hm.2, residue _ hp0 (by omega : purpose.toInt <= 63), Int.ofNat_eq_natCast,
    AlienTypedPrelude.alien_fxWrap_of_bounds hfix]
  conv => lhs; rhs; rw [<- Int.toNat_of_nonneg hp0]
  exact Int.ofNat_inj

#print axioms native_purpose_ok_iff

/-- Match the boxed purpose checker on its signed fix61 input domain, where neither entry guard traps. -/
private theorem privacy_purpose_ok_aval_bridge [AValModel] (mask purpose : Int64)
    (hm : AlienTypedPrelude.alienInFix61I64 mask) (hp : AlienTypedPrelude.alienInFix61I64 purpose) :
    privacy_policy_privacy_purpose_ok (AlienTypedPrelude.aOfI64 mask) (AlienTypedPrelude.aOfI64 purpose) =
      AlienTypedPrelude.aOfBool (AlienNative.privacy_policy_privacy_purpose_ok mask purpose) := by
  open AlienTypedPrelude in
  simp only [privacy_policy_privacy_purpose_ok, AlienNative.privacy_policy_privacy_purpose_ok,
    aIn61_aOfI64 hm, aIn61_aOfI64 hp, alien_aGuard_true,
    AlienNative.privacy_policy_privacy_valid_purp_mask_p_aval_bridge mask hm,
    AlienNative.privacy_policy_privacy_single_purpose_p_aval_bridge purpose hp, aTruth_aOfBool,
    aFxAnd_aOfI64 mask purpose hm hp, aFxEq_aOfI64 _ purpose (aFx61And_inFix61 mask purpose) hp,
    aOfBool_and_ite]

/-- The boxed purpose checker has the same exact admission rule on representable inputs. -/
theorem boxed_purpose_ok_iff [AValModel] (mask purpose : Int64)
    (hm : AlienTypedPrelude.alienInFix61I64 mask) (hp : AlienTypedPrelude.alienInFix61I64 purpose) :
    aTruth (privacy_policy_privacy_purpose_ok (AlienTypedPrelude.aOfI64 mask) (AlienTypedPrelude.aOfI64 purpose)) = true <->
    (0 <= mask.toInt /\ mask.toInt <= 63) /\
    (purpose.toInt = 1 \/ purpose.toInt = 2 \/ purpose.toInt = 4 \/
      purpose.toInt = 8 \/ purpose.toInt = 16 \/ purpose.toInt = 32) /\
    (mask.toInt.toNat &&& purpose.toInt.toNat) = purpose.toInt.toNat := by
  rw [privacy_purpose_ok_aval_bridge mask purpose hm hp, AlienTypedPrelude.aTruth_aOfBool]
  exact native_purpose_ok_iff mask purpose

#print axioms boxed_purpose_ok_iff

/-- Helper: `valid_id_p_typed` on fix61 implies `1 <= id <= 4503599627370495`. -/
private theorem valid_id_bounds {id : Int} (hf : inFix61 id)
    (h : privacy_policy_privacy_valid_id_p_typed id = true) :
    1 ≤ id ∧ id ≤ 4503599627370495 := by
  simp only [privacy_policy_privacy_valid_id_p_typed, aFxWrap_eq_self hf, wrap1, wrapIdMax,
    Bool.and_eq_true, decide_eq_true_eq] at h
  omega

/-- Helper: `valid_purp_mask_p_typed` on fix61 implies `0 <= m <= 63`. -/
private theorem valid_purp_bounds {m : Int} (hf : inFix61 m)
    (h : privacy_policy_privacy_valid_purp_mask_p_typed m = true) :
    0 ≤ m ∧ m ≤ 63 := by
  simp only [privacy_policy_privacy_valid_purp_mask_p_typed, aFxWrap_eq_self hf, wrap0, wrap63,
    Bool.and_eq_true, decide_eq_true_eq] at h
  omega

/-- Helper: `valid_role_mask_p_typed` on fix61 implies `0 <= m <= 1073741823`. -/
private theorem valid_role_bounds {m : Int} (hf : inFix61 m)
    (h : privacy_policy_privacy_valid_role_mask_p_typed m = true) :
    0 ≤ m ∧ m ≤ 1073741823 := by
  simp only [privacy_policy_privacy_valid_role_mask_p_typed, aFxWrap_eq_self hf, wrap0, wrapRoleMax,
    Bool.and_eq_true, decide_eq_true_eq] at h
  omega

/-- Helper: `single_purpose_p_typed` on fix61 implies `p ∈ {1, 2, 4, 8, 16, 32}`. -/
private theorem single_purpose_vals {p : Int} (hf : inFix61 p)
    (h : privacy_policy_privacy_single_purpose_p_typed p = true) :
    p = 1 ∨ p = 2 ∨ p = 4 ∨ p = 8 ∨ p = 16 ∨ p = 32 := by
  simp only [privacy_policy_privacy_single_purpose_p_typed, aFxWrap_eq_self hf,
    wrap1, wrap2, wrap4, wrap8, wrap16, wrap32, Bool.or_eq_true, decide_eq_true_eq] at h
  omega

/-- Helper: `fieldAllowed = true` unpacks all three sub-checks. -/
private theorem fieldAllowed_split {vis ap rr rc vid oid vroles purp cm : Int}
    (h : fieldAllowed vis ap rr rc vid oid vroles purp cm = true) :
    privacy_policy_privacy_vis_code_ok_typed vis vid oid vroles rr = true ∧
    privacy_policy_privacy_purpose_ok_typed ap purp = true ∧
    privacy_policy_privacy_consent_ok_typed rc cm purp = true := by
  unfold fieldAllowed privacy_policy_privacy_field_allowed_core_typed at h; split at h
  · split at h
    (. exact .intro (by assumption) (.intro (by assumption) h)); . cases h
  . cases h

/-- Helper: `vis_code_ok_typed = true` implies both role-mask checks passed. -/
private theorem vis_roles_bools {vis vid oid vroles rr : Int}
    (h : privacy_policy_privacy_vis_code_ok_typed vis vid oid vroles rr = true) :
    privacy_policy_privacy_valid_role_mask_p_typed vroles = true ∧
    privacy_policy_privacy_valid_role_mask_p_typed rr = true := by
  unfold privacy_policy_privacy_vis_code_ok_typed at h
  cases h1 : privacy_policy_privacy_valid_role_mask_p_typed vroles with
  | false =>
    rw [h1] at h
    simp only [Bool.false_eq_true, ↓reduceDIte, Bool.not_false] at h
  | true =>
    cases h2 : privacy_policy_privacy_valid_role_mask_p_typed rr with
    | false =>
      rw [h1, h2] at h
      simp only [↓reduceDIte, Bool.not_false] at h
      cases h
    | true => exact .intro rfl rfl

/-- Helper: `consent_ok_typed = true` unpacks valid `purp`, valid `cm`, and `rc ∈ {0, 1}`. -/
private theorem consent_pre_bools {rc cm purp : Int}
    (h : privacy_policy_privacy_consent_ok_typed rc cm purp = true) :
    privacy_policy_privacy_single_purpose_p_typed purp = true ∧
    privacy_policy_privacy_valid_purp_mask_p_typed cm = true ∧
    (decide (aFxWrap rc = aFxWrap 0) || decide (aFxWrap rc = aFxWrap 1)) = true := by
  unfold privacy_policy_privacy_consent_ok_typed at h
  cases hsp : privacy_policy_privacy_single_purpose_p_typed purp with
  | false =>
    rw [hsp] at h
    simp only [Bool.false_eq_true, ↓reduceDIte, Bool.not_false] at h
  | true =>
    cases hcm0 : privacy_policy_privacy_valid_purp_mask_p_typed cm with
    | false =>
      rw [hsp, hcm0] at h
      simp only [Bool.false_eq_true, ↓reduceDIte, Bool.not_false] at h
    | true =>
      cases hrc0 : (decide (aFxWrap rc = aFxWrap 0) || decide (aFxWrap rc = aFxWrap 1)) with
      | false =>
        rw [hsp, hcm0, hrc0] at h
        simp only [↓reduceDIte, Bool.not_false] at h
        cases h
      | true => exact .intro rfl (.intro rfl rfl)

/-- Helper: `consent_ok_typed = true` on fix61 yields numeric bounds. -/
private theorem consent_pre_ok {rc cm purp : Int}
    (hrc : inFix61 rc) (hcm : inFix61 cm) (hpurp : inFix61 purp)
    (h : privacy_policy_privacy_consent_ok_typed rc cm purp = true) :
    (purp = 1 ∨ purp = 2 ∨ purp = 4 ∨ purp = 8 ∨ purp = 16 ∨ purp = 32) ∧
    (0 ≤ cm ∧ cm ≤ 63) ∧ (rc = 0 ∨ rc = 1) := by
  have ⟨hsp, hcm0, hrc0⟩ := consent_pre_bools h
  simp only [aFxWrap_eq_self hrc, wrap0, wrap1, Bool.or_eq_true, decide_eq_true_eq] at hrc0
  exact .intro (single_purpose_vals hpurp hsp) (.intro (valid_purp_bounds hcm hcm0) hrc0)

/-- Helper: `vis_code_ok_typed = true` on fix61 yields role mask bounds. -/
private theorem vis_roles_pre_ok {vis vid oid vroles rr : Int}
    (hvr : inFix61 vroles) (hrr : inFix61 rr)
    (h : privacy_policy_privacy_vis_code_ok_typed vis vid oid vroles rr = true) :
    (0 ≤ vroles ∧ vroles ≤ 1073741823) ∧ (0 ≤ rr ∧ rr ≤ 1073741823) := by
  have ⟨h1, h2⟩ := vis_roles_bools h
  exact .intro (valid_role_bounds hvr h1) (valid_role_bounds hrr h2)

-- =============================================================================
-- P1-P3: Owner-Only Isolation (Directly Over Extracted Alien Code)
-- =============================================================================

/-- P1 (Owner-Only Isolation): For ANY policy parameters, roles, purpose, and consent,
    if the extracted Alien `privacy-field-allowed-core` admits an owner-only field (`vis = 2`),
    then `viewer_id = owner_id` AND `1 <= viewer_id <= 2^52 - 1`. -/
theorem P1_owner_only_requires_owner
    (ap rr rc vid oid vroles purp cm : Int)
    (hvid : inFix61 vid) (hoid : inFix61 oid)
    (h : fieldAllowed 2 ap rr rc vid oid vroles purp cm = true) :
    vid = oid ∧ 1 ≤ vid ∧ vid ≤ 4503599627370495 := by
  have hvis := (fieldAllowed_split h).1
  have ⟨hr1, hr2⟩ := vis_roles_bools hvis
  unfold privacy_policy_privacy_vis_code_ok_typed at hvis; rw [hr1, hr2] at hvis
  simp only [↓reduceDIte, Bool.not_true, Bool.false_eq_true, wrap2, wrap0, wrap1,
    show ¬((2 : Int) = 0) by decide, show ¬((2 : Int) = 1) by decide] at hvis
  cases hv1 : privacy_policy_privacy_valid_id_p_typed vid with
  | false => rw [hv1] at hvis; simp only [Bool.false_eq_true, ↓reduceDIte] at hvis
  | true =>
    cases ho1 : privacy_policy_privacy_valid_id_p_typed oid with
    | false => rw [hv1, ho1] at hvis; simp only [Bool.false_eq_true, ↓reduceDIte] at hvis
    | true =>
      rw [hv1, ho1] at hvis
      simp only [↓reduceDIte, aFxWrap_eq_self hvid, aFxWrap_eq_self hoid, decide_eq_true_eq] at hvis
      have hbv := valid_id_bounds hvid hv1; exact .intro hvis (.intro hbv.1 hbv.2)

#print axioms P1_owner_only_requires_owner

/-- P2 (Owner-Only Blocks Guests): Any unauthenticated / non-positive `viewer_id <= 0`
    is unconditionally rejected for owner-only fields (`vis = 2`). -/
theorem P2_owner_only_blocks_guest
    (ap rr rc vid oid vroles purp cm : Int)
    (hvid : inFix61 vid) (hguest : vid ≤ 0) :
    fieldAllowed 2 ap rr rc vid oid vroles purp cm = false := by
  cases h : fieldAllowed 2 ap rr rc vid oid vroles purp cm with
  | false => rfl
  | true =>
    have hvis := (fieldAllowed_split h).1
    have ⟨hr1, hr2⟩ := vis_roles_bools hvis
    unfold privacy_policy_privacy_vis_code_ok_typed at hvis; rw [hr1, hr2] at hvis
    simp only [↓reduceDIte, Bool.not_true, Bool.false_eq_true, wrap2, wrap0, wrap1,
      show ¬((2 : Int) = 0) by decide, show ¬((2 : Int) = 1) by decide] at hvis
    cases hv1 : privacy_policy_privacy_valid_id_p_typed vid with
    | false => rw [hv1] at hvis; simp only [Bool.false_eq_true, ↓reduceDIte] at hvis
    | true => have hbv := valid_id_bounds hvid hv1; omega

#print axioms P2_owner_only_blocks_guest

/-- P3 (Owner-Only Blocks Every Non-Owner, Regardless of Roles): Whenever `vid != oid`,
    `fieldAllowed` returns `false` for `vis = 2`, even if `vroles` holds every role bit. -/
theorem P3_owner_only_blocks_non_owner
    (ap rr rc vid oid vroles purp cm : Int)
    (hvid : inFix61 vid) (hoid : inFix61 oid) (hne : vid ≠ oid) :
    fieldAllowed 2 ap rr rc vid oid vroles purp cm = false := by
  cases h : fieldAllowed 2 ap rr rc vid oid vroles purp cm with
  | false => rfl
  | true =>
    have heq := (P1_owner_only_requires_owner ap rr rc vid oid vroles purp cm hvid hoid h).1; exact absurd heq hne

#print axioms P3_owner_only_blocks_non_owner

-- =============================================================================
-- P4: Non-Public / Private Fields Never Enter Public Sinks or Shared Exports
-- =============================================================================

/-- P4a: Owner-only (`vis = 2`) NEVER passes `publicSinkAllowed` (public views, public Sync). -/
theorem P4_owner_only_never_public_sink (ap rc purp cm : Int) :
    publicSinkAllowed 2 ap rc purp cm = false := by
  unfold publicSinkAllowed privacy_policy_privacy_public_sink_allowed_core_typed
  simp only [wrap2, wrap0, show ¬((2 : Int) = 0) by decide, ↓reduceDIte]

#print axioms P4_owner_only_never_public_sink

/-- P4c: Every restricted visibility code (`vis >= 2`) is blocked from shared exports. -/
theorem P4_restricted_vis_never_shared_export
    (vis ap rc purp cm : Int) (hvis : inFix61 vis) (hge : vis ≥ 2) :
    sharedExportAllowed vis ap rc purp cm = false := by
  unfold sharedExportAllowed privacy_policy_privacy_shared_export_allowed_core_typed; split
  . rename_i hc; simp only [aFxWrap_eq_self hvis, wrap0, wrap1, Bool.or_eq_true, decide_eq_true_eq] at hc; omega
  . rfl

#print axioms P4_restricted_vis_never_shared_export

/-- P4b: Owner-only (`vis = 2`) NEVER passes `sharedExportAllowed` (AlienDW CDC, offline ML). -/
theorem P4_owner_only_never_shared_export (ap rc purp cm : Int) :
    sharedExportAllowed 2 ap rc purp cm = false := by
  exact P4_restricted_vis_never_shared_export 2 ap rc purp cm (by unfold inFix61; omega) (by omega)

#print axioms P4_owner_only_never_shared_export

-- =============================================================================
-- P5 & P6: Purpose and Consent Soundness
-- =============================================================================

/-- P5: If `fieldAllowed` returns `true`, then `purp` is a valid single purpose bit in
    `{1,2,4,8,16,32}`, `0 <= ap <= 63`, and `aFxAndInt ap purp = purp`. -/
theorem P5_purpose_soundness
    (vis ap rr rc vid oid vroles purp cm : Int)
    (hap : inFix61 ap) (hpurp : inFix61 purp)
    (h : fieldAllowed vis ap rr rc vid oid vroles purp cm = true) :
    (purp = 1 ∨ purp = 2 ∨ purp = 4 ∨ purp = 8 ∨ purp = 16 ∨ purp = 32) ∧
    (0 ≤ ap ∧ ap ≤ 63) ∧
    aFxAndInt ap purp = purp := by
  have hp := (fieldAllowed_split h).2.1; unfold privacy_policy_privacy_purpose_ok_typed at hp; split at hp
  · split at hp
    . rename_i hmask hsp; simp only [aFxWrap_aFxAndInt, aFxWrap_eq_self hpurp,
        decide_eq_true_eq] at hp; exact .intro (single_purpose_vals hpurp hsp) (.intro (valid_purp_bounds hap hmask) hp)
    . cases hp
  . cases hp

#print axioms P5_purpose_soundness

/-- P6: When `rc = 1` and `purp` is a non-core/non-security purpose (`purp ≠ 1 ∧ purp ≠ 32`),
    `fieldAllowed = true` guarantees `0 <= cm <= 63` and `aFxAndInt cm purp = purp`. -/
theorem P6_consent_soundness
    (vis ap rr vid oid vroles purp cm : Int)
    (hpurp : inFix61 purp) (hcm : inFix61 cm)
    (hnc : purp ≠ 1) (hns : purp ≠ 32)
    (h : fieldAllowed vis ap rr 1 vid oid vroles purp cm = true) :
    (0 ≤ cm ∧ cm ≤ 63) ∧ aFxAndInt cm purp = purp := by
  have hc := (fieldAllowed_split h).2.2
  have ⟨hsp, hcm0, hrc0⟩ := consent_pre_bools hc
  have hcmb := valid_purp_bounds hcm hcm0; unfold privacy_policy_privacy_consent_ok_typed at hc
  rw [hsp, hcm0, hrc0] at hc
  simp only [↓reduceDIte, Bool.not_true, Bool.false_eq_true] at hc
  split at hc
  . rename_i hex; simp only [Bool.or_eq_true, decide_eq_true_eq] at hex; rw [wrap1, wrap0, wrap32,
      aFxWrap_eq_self hpurp] at hex; omega
  . simp only [aFxWrap_aFxAndInt, aFxWrap_eq_self hpurp, decide_eq_true_eq] at hc; exact .intro hcmb hc

#print axioms P6_consent_soundness

-- =============================================================================
-- P7: Deny-by-Default & Unconditional Entry Bounds (Per Exact Signature)
-- =============================================================================

/-- P7a: `fieldAllowed` rejects any `vis < 0` or `vis >= 5`. -/
theorem P7a_field_invalid_vis
    (vis ap rr rc vid oid vroles purp cm : Int)
    (hvis : inFix61 vis) (hbad : vis < 0 ∨ vis ≥ 5) :
    fieldAllowed vis ap rr rc vid oid vroles purp cm = false := by
  cases h : fieldAllowed vis ap rr rc vid oid vroles purp cm with
  | false => rfl
  | true =>
    have hv := (fieldAllowed_split h).1
    have ⟨hr1, hr2⟩ := vis_roles_bools hv
    unfold privacy_policy_privacy_vis_code_ok_typed at hv; rw [hr1, hr2] at hv
    simp only [↓reduceDIte, Bool.not_true, Bool.false_eq_true] at hv
    rw [aFxWrap_eq_self hvis, wrap0, wrap1, wrap2, wrap3, wrap4] at hv; have h0 : Not (vis = 0) := by omega
    have h1 : Not (vis = 1) := by omega
    have h2 : Not (vis = 2) := by omega
    have h3 : Not (vis = 3) := by omega
    have h4 : Not (vis = 4) := by omega
    simp only [h0, h1, h2, h3, h4, ↓reduceDIte] at hv
    cases hv

#print axioms P7a_field_invalid_vis

/-- P7b: `fieldAllowed` unconditionally rejects negative or out-of-range masks (`vroles`, `rr`,
    `ap`, `cm`, `rc`) or invalid `purp` even when `vis = 0` (`VIS-PUBLIC`) and `rc = 0`. -/
theorem P7b_field_invalid_masks
    (vis ap rr rc vid oid vroles purp cm : Int)
    (hap : inFix61 ap) (hrr : inFix61 rr) (hrc : inFix61 rc)
    (hvr : inFix61 vroles) (hpurp : inFix61 purp) (hcm : inFix61 cm)
    (hbad : ap < 0 ∨ ap > 63 ∨ cm < 0 ∨ cm > 63 ∨
            vroles < 0 ∨ vroles > 1073741823 ∨ rr < 0 ∨ rr > 1073741823 ∨
            (rc ≠ 0 ∧ rc ≠ 1) ∨
            (purp ≠ 1 ∧ purp ≠ 2 ∧ purp ≠ 4 ∧ purp ≠ 8 ∧ purp ≠ 16 ∧ purp ≠ 32)) :
    fieldAllowed vis ap rr rc vid oid vroles purp cm = false := by
  cases h : fieldAllowed vis ap rr rc vid oid vroles purp cm with
  | false => rfl
  | true =>
    have ⟨hv, _, hc⟩ := fieldAllowed_split h
    have _ := vis_roles_pre_ok hvr hrr hv
    have _ := P5_purpose_soundness vis ap rr rc vid oid vroles purp cm hap hpurp h
    have _ := consent_pre_ok hrc hcm hpurp hc; omega

#print axioms P7b_field_invalid_masks

/-- P7c: `publicSinkAllowed` rejects any `vis ≠ 0`, invalid `purp`, or out-of-range `ap`/`cm`/`rc`. -/
theorem P7c_public_sink_invalid
    (vis ap rc purp cm : Int)
    (hvis : inFix61 vis) (hap : inFix61 ap) (hrc : inFix61 rc) (hpurp : inFix61 purp) (hcm : inFix61 cm)
    (hbad : vis ≠ 0 ∨ ap < 0 ∨ ap > 63 ∨ cm < 0 ∨ cm > 63 ∨ (rc ≠ 0 ∧ rc ≠ 1) ∨
            (purp ≠ 1 ∧ purp ≠ 2 ∧ purp ≠ 4 ∧ purp ≠ 8 ∧ purp ≠ 16 ∧ purp ≠ 32)) :
    publicSinkAllowed vis ap rc purp cm = false := by
  cases h : publicSinkAllowed vis ap rc purp cm with
  | false => rfl
  | true =>
    unfold publicSinkAllowed privacy_policy_privacy_public_sink_allowed_core_typed at h
    rw [aFxWrap_eq_self hvis, wrap0] at h; split at h
    · rename_i hv0
      split at h
      · rename_i hp
        unfold privacy_policy_privacy_purpose_ok_typed at hp; split at hp
        · split at hp
          · rename_i hmask hsp
            have _ := valid_purp_bounds hap hmask; have _ := single_purpose_vals hpurp hsp
            have _ := consent_pre_ok hrc hcm hpurp h; omega
          . cases hp
        . cases hp
      . cases h
    . cases h

#print axioms P7c_public_sink_invalid

/-- P7d: `sharedExportAllowed` rejects any `vis ∉ {0, 1}`, invalid `purp`, or out-of-range `ap`/`cm`/`rc`. -/
theorem P7d_shared_export_invalid
    (vis ap rc purp cm : Int)
    (hvis : inFix61 vis) (hap : inFix61 ap) (hrc : inFix61 rc) (hpurp : inFix61 purp) (hcm : inFix61 cm)
    (hbad : (vis ≠ 0 ∧ vis ≠ 1) ∨ ap < 0 ∨ ap > 63 ∨ cm < 0 ∨ cm > 63 ∨ (rc ≠ 0 ∧ rc ≠ 1) ∨
            (purp ≠ 1 ∧ purp ≠ 2 ∧ purp ≠ 4 ∧ purp ≠ 8 ∧ purp ≠ 16 ∧ purp ≠ 32)) :
    sharedExportAllowed vis ap rc purp cm = false := by
  cases h : sharedExportAllowed vis ap rc purp cm with
  | false => rfl
  | true =>
    unfold sharedExportAllowed privacy_policy_privacy_shared_export_allowed_core_typed at h
    rw [aFxWrap_eq_self hvis, wrap0, wrap1] at h; split at h
    · rename_i hv01
      simp only [Bool.or_eq_true, decide_eq_true_eq] at hv01; split at h
      · rename_i hp
        unfold privacy_policy_privacy_purpose_ok_typed at hp; split at hp
        · split at hp
          · rename_i hmask hsp
            have _ := valid_purp_bounds hap hmask; have _ := single_purpose_vals hpurp hsp
            have _ := consent_pre_ok hrc hcm hpurp h; omega
          . cases hp
        . cases hp
      . cases h
    . cases h

#print axioms P7d_shared_export_invalid

-- =============================================================================
-- P8: Role Strictness (`vis = 4`)
-- =============================================================================

/-- P8: Role-only access (`vis = 4`) requires authenticated `vid`, strictly positive
    `0 < rr <= 2^30-1`, valid `0 <= vroles <= 2^30-1`, and `aFxAndInt vroles rr = rr`. -/
theorem P8_role_strictness
    (ap rr rc vid oid vroles purp cm : Int)
    (hvid : inFix61 vid) (hvr : inFix61 vroles) (hrr : inFix61 rr)
    (h : fieldAllowed 4 ap rr rc vid oid vroles purp cm = true) :
    (1 ≤ vid ∧ vid ≤ 4503599627370495) ∧
    (0 < rr ∧ rr ≤ 1073741823) ∧
    (0 ≤ vroles ∧ vroles ≤ 1073741823) ∧
    aFxAndInt vroles rr = rr := by
  have hv := (fieldAllowed_split h).1
  have ⟨hr1, hr2⟩ := vis_roles_bools hv
  have hrb1 := valid_role_bounds hvr hr1; have hrb2 := valid_role_bounds hrr hr2
  unfold privacy_policy_privacy_vis_code_ok_typed at hv; rw [hr1, hr2] at hv
  simp only [↓reduceDIte, Bool.not_true, Bool.false_eq_true, wrap4, wrap0, wrap1, wrap2, wrap3,
    show ¬((4 : Int) = 0) by decide, show ¬((4 : Int) = 1) by decide,
    show ¬((4 : Int) = 2) by decide, show ¬((4 : Int) = 3) by decide,
    Bool.and_eq_true, aFxWrap_eq_self hrr, aFxWrap_aFxAndInt, decide_eq_true_eq] at hv
  have hvb := valid_id_bounds hvid hv.1.1; exact .intro hvb (.intro (.intro hv.1.2 hrb2.2) (.intro hrb1 hv.2))

#print axioms P8_role_strictness

-- =============================================================================
-- P11: Exact Decision Tables (Every Visibility Code, Purpose and Consent Case)
-- =============================================================================

/-- Helper: a Boolean conditional is true exactly when the taken branch is. -/
private theorem dite_true_iff {c : Prop} [Decidable c] {x y : Bool} :
    (if _h : c then x else y) = true <-> (c /\ x = true) \/ (Not c /\ y = true) := by
  by_cases h : c <;> simp [h]

/-- Helper: a negated Boolean is true exactly when the Boolean is not. -/
private theorem bnot_true_iff {x : Bool} : (!x) = true <-> Not (x = true) := by cases x <;> simp

/-- Helper: the extracted visibility decision is exactly `VisAdmits`. -/
private theorem vis_exact {vis vid oid vroles rr : Int} (hvis : inFix61 vis) (hvid : inFix61 vid) (hoid : inFix61 oid)
    (hvr : inFix61 vroles) (hrr : inFix61 rr) :
    privacy_policy_privacy_vis_code_ok_typed vis vid oid vroles rr = true <-> VisAdmits vis vid oid vroles rr := by
  unfold privacy_policy_privacy_vis_code_ok_typed VisAdmits ValidId
  simp only [privacy_policy_privacy_valid_role_mask_p_typed, privacy_policy_privacy_valid_id_p_typed,
    aFxWrap_eq_self hvis, aFxWrap_eq_self hvid, aFxWrap_eq_self hoid, aFxWrap_eq_self hvr, aFxWrap_eq_self hrr,
    aFxWrap_aFxAndInt, wrap0, wrap1, wrap2, wrap3, wrap4, wrapRoleMax, wrapIdMax, dite_true_iff,
    bnot_true_iff, Bool.and_eq_true, Bool.or_eq_true,
    decide_eq_true_eq, Bool.false_eq_true, and_false, and_true, or_false, false_or]
  omega

/-- Helper: the extracted purpose decision is exactly `PurposeAdmits`. -/
private theorem purpose_exact {ap purp : Int} (hap : inFix61 ap) (hpurp : inFix61 purp) :
    privacy_policy_privacy_purpose_ok_typed ap purp = true <-> PurposeAdmits ap purp := by
  unfold PurposeAdmits
  simp only [privacy_policy_privacy_purpose_ok_typed, privacy_policy_privacy_valid_purp_mask_p_typed,
    privacy_policy_privacy_single_purpose_p_typed, aFxWrap_eq_self hap, aFxWrap_eq_self hpurp, aFxWrap_aFxAndInt, wrap0,
    wrap1, wrap2, wrap4, wrap8, wrap16, wrap32, wrap63, dite_true_iff, Bool.and_eq_true, Bool.or_eq_true,
    decide_eq_true_eq, Bool.false_eq_true, and_false, or_false]
  omega

/-- Helper: for a valid purpose the extracted consent decision is exactly `ConsentAdmits`. -/
private theorem consent_exact {rc cm purp : Int} (hrc : inFix61 rc) (hcm : inFix61 cm) (hpurp : inFix61 purp)
    (hp : purp = 1 \/ purp = 2 \/ purp = 4 \/ purp = 8 \/ purp = 16 \/ purp = 32) :
    privacy_policy_privacy_consent_ok_typed rc cm purp = true <-> ConsentAdmits rc cm purp := by
  unfold privacy_policy_privacy_consent_ok_typed ConsentAdmits
  simp only [privacy_policy_privacy_valid_purp_mask_p_typed, privacy_policy_privacy_single_purpose_p_typed,
    aFxWrap_eq_self hrc, aFxWrap_eq_self hcm, aFxWrap_eq_self hpurp, aFxWrap_aFxAndInt, wrap0, wrap1, wrap2,
    wrap4, wrap8, wrap16, wrap32, wrap63, dite_true_iff, bnot_true_iff, Bool.and_eq_true,
    Bool.or_eq_true, decide_eq_true_eq, Bool.false_eq_true, and_false, and_true, or_false, false_or]
  omega

/-- P11: The three extracted gates admit exactly the documented cases, so no code path admits more or less. This covers
    the authenticated (`vis = 1`) and owner-or-role (`vis = 3`) codes, which P1-P8 leave open. -/
theorem P11_decisions_exact
    (vis ap rr rc vid oid vroles purp cm : Int)
    (hvis : inFix61 vis) (hap : inFix61 ap) (hrr : inFix61 rr) (hrc : inFix61 rc) (hvid : inFix61 vid)
    (hoid : inFix61 oid) (hvr : inFix61 vroles) (hpurp : inFix61 purp) (hcm : inFix61 cm) :
    (fieldAllowed vis ap rr rc vid oid vroles purp cm = true <->
      VisAdmits vis vid oid vroles rr /\ PurposeAdmits ap purp /\ ConsentAdmits rc cm purp) /\
    (publicSinkAllowed vis ap rc purp cm = true <-> vis = 0 /\ PurposeAdmits ap purp /\ ConsentAdmits rc cm purp) /\
    (sharedExportAllowed vis ap rc purp cm = true <->
      (vis = 0 \/ vis = 1) /\ PurposeAdmits ap purp /\ ConsentAdmits rc cm purp) := by
  have hv := vis_exact hvis hvid hoid hvr hrr
  have hp := purpose_exact hap hpurp
  have hc := fun h : PurposeAdmits ap purp => consent_exact hrc hcm hpurp h.2.1
  unfold fieldAllowed publicSinkAllowed sharedExportAllowed privacy_policy_privacy_field_allowed_core_typed
    privacy_policy_privacy_public_sink_allowed_core_typed privacy_policy_privacy_shared_export_allowed_core_typed
  rw [aFxWrap_eq_self hvis, wrap0, wrap1]
  refine .intro ?_ (.intro ?_ ?_)
  all_goals (split <;> (try split) <;> simp_all)

#print axioms P11_decisions_exact

-- =============================================================================
-- Certificate Instantiation Helpers (Used by Auto-Emitted Per-App Lean Certs)
-- =============================================================================

/-- Helper for zero-boilerplate per-app certs: when a rule's `ap` lacks `purp`,
    `fieldAllowed` is `false` for all viewers/owners/roles/consents. -/
theorem cert_purpose_absent_read
    (vis ap rr rc vid oid vroles purp cm : Int)
    (hno : privacy_policy_privacy_purpose_ok_typed ap purp = false) :
    fieldAllowed vis ap rr rc vid oid vroles purp cm = false := by
  unfold fieldAllowed privacy_policy_privacy_field_allowed_core_typed; rw [hno]; split <;> rfl

#print axioms cert_purpose_absent_read

/-- Helper for zero-boilerplate per-app certs: when a rule's `ap` lacks `purp`,
    `sharedExportAllowed` is `false` for all consent masks. -/
theorem cert_purpose_absent_shared
    (vis ap rc purp cm : Int)
    (hno : privacy_policy_privacy_purpose_ok_typed ap purp = false) :
    sharedExportAllowed vis ap rc purp cm = false := by
  unfold sharedExportAllowed privacy_policy_privacy_shared_export_allowed_core_typed; rw [hno]; split <;> rfl

#print axioms cert_purpose_absent_shared

-- =============================================================================
-- P9: Extracted List-Projection Non-Leakage (`privacy_filter_field_pairs`)
-- =============================================================================

/-- Membership of an element inside an Alien cons-list (`AVal.pair`). -/
def aListMem (x : AVal) : AVal → Prop
  | AVal.pair h t => x = h ∨ aListMem x t
  | _ => False

/-- Well-formed proper Alien cons-list (nil-terminated spine). -/
def aProperList : AVal → Prop
  | AVal.nil => True
  | AVal.pair _ t => aProperList t
  | _ => False

/-- Any proper Alien cons-list satisfies the shallow `aIsList` guard. -/
private theorem aProperList_isList {v : AVal} (h : aProperList v) : aIsList v = true := by
  cases v with
  | nil => rfl
  | pair _ _ => rfl
  | _ => cases h

/-- Helper: `privacy_policy_privacy_filter_field_pairs` always returns a shallow list on proper lists. -/
private theorem filter_pairs_isList [AValModel]
    (fuel : Nat) (rules pairs vid oid vroles purp cm : AVal)
    (hr : aIsList rules = true) (hp : aProperList pairs)
    (h1 : aIn61 vid = true) (h2 : aIn61 oid = true) (h3 : aIn61 vroles = true)
    (h4 : aIn61 purp = true) (h5 : aIn61 cm = true) :
    aIsList (privacy_policy_privacy_filter_field_pairs fuel rules pairs vid oid vroles purp cm) = true := by
  induction fuel generalizing pairs with
  | zero => rfl
  | succ f ih =>
    unfold privacy_policy_privacy_filter_field_pairs; have hpl : aIsList pairs = true := aProperList_isList hp
    simp only [hr, hpl, h1, h2, h3, h4, h5, aGuardTy, aGuard, ↓reduceIte]
    cases pairs with
    | nil =>
      simp only [aNull, aTruth, aIsList, ↓reduceIte]
    | pair hd tl =>
      have hrest := ih tl hp; have hnull : aTruth (aNull (hd.pair tl)) = false := rfl; rw [hnull]
      simp only [Bool.false_eq_true, ↓reduceIte]
      have hcar : aCar (hd.pair tl) = hd := rfl; have hcdr : aCdr (hd.pair tl) = tl := rfl; rw [hcar, hcdr]
      by_cases hallow : aTruth (privacy_policy_rule_enc_allows_key f rules (aCar hd) vid oid vroles purp cm) = true
      · simp only [hallow, ↓reduceIte, aCons, aIsList]
      · simp only [hallow, Bool.false_eq_true, ↓reduceIte, hrest]
    | _ => cases hp

/-- P9 (Extracted Projection Soundness): On well-typed proper Alien lists (`aIsList`, `aProperList`, `aIn61`),
    every `(k . v)` pair surviving the mechanically extracted `privacy_filter_field_pairs`
    satisfies `aTruth (rule_enc_allows_key ...)` at some recursive depth. -/
theorem P9_projection_soundness [AValModel]
    (fuel : Nat) (rules pairs vid oid vroles purp cm x : AVal)
    (hr : aIsList rules = true) (hp : aProperList pairs)
    (h1 : aIn61 vid = true) (h2 : aIn61 oid = true) (h3 : aIn61 vroles = true)
    (h4 : aIn61 purp = true) (h5 : aIn61 cm = true)
    (hmem : aListMem x (privacy_policy_privacy_filter_field_pairs fuel rules pairs vid oid vroles purp cm)) :
    ∃ f', aTruth (privacy_policy_rule_enc_allows_key f' rules (aCar x) vid oid vroles purp cm) = true := by
  induction fuel generalizing pairs with
  | zero => simp only [privacy_policy_privacy_filter_field_pairs, aListMem] at hmem
  | succ f ih =>
    unfold privacy_policy_privacy_filter_field_pairs at hmem; have hpl : aIsList pairs = true := aProperList_isList hp
    simp only [hr, hpl, h1, h2, h3, h4, h5, aGuardTy, aGuard, ↓reduceIte] at hmem
    cases pairs with
    | nil =>
      simp only [aNull, aTruth, aIsList, ↓reduceIte, aListMem] at hmem
    | pair hd tl =>
      have hrest := filter_pairs_isList f rules tl vid oid vroles purp cm hr hp h1 h2 h3 h4 h5
      have hnull : aTruth (aNull (hd.pair tl)) = false := rfl; rw [hnull] at hmem
      simp only [Bool.false_eq_true, ↓reduceIte] at hmem
      have hcar : aCar (hd.pair tl) = hd := rfl; have hcdr : aCdr (hd.pair tl) = tl := rfl; rw [hcar, hcdr] at hmem
      by_cases hallow : aTruth (privacy_policy_rule_enc_allows_key f rules (aCar hd) vid oid vroles purp cm) = true
      · simp only [hallow, ↓reduceIte, aCons, aIsList, aListMem] at hmem
        cases hmem with
        | inl hx => subst hx; exact .intro f hallow
        | inr htail => exact ih tl hp htail
      · simp only [hallow, Bool.false_eq_true, ↓reduceIte, hrest] at hmem
        exact ih tl hp hmem
    | _ => cases hp

#print axioms P9_projection_soundness

/-- P9d (Exact Projection Step): the extracted projection keeps the head pair exactly when the rule lookup admits its
    key, keeps the order of the rest, and maps the empty list to itself. -/
theorem P9d_projection_step_exact [AValModel]
    (fuel : Nat) (rules kv tl vid oid vroles purp cm : AVal)
    (hr : aIsList rules = true) (hp : aProperList tl)
    (h1 : aIn61 vid = true) (h2 : aIn61 oid = true) (h3 : aIn61 vroles = true)
    (h4 : aIn61 purp = true) (h5 : aIn61 cm = true) :
    privacy_policy_privacy_filter_field_pairs (fuel + 1) rules AVal.nil vid oid vroles purp cm = AVal.nil /\
    privacy_policy_privacy_filter_field_pairs (fuel + 1) rules (AVal.pair kv tl) vid oid vroles purp cm =
      if aTruth (privacy_policy_rule_enc_allows_key fuel rules (aCar kv) vid oid vroles purp cm) then
        AVal.pair kv (privacy_policy_privacy_filter_field_pairs fuel rules tl vid oid vroles purp cm)
      else privacy_policy_privacy_filter_field_pairs fuel rules tl vid oid vroles purp cm := by
  have hrest := filter_pairs_isList fuel rules tl vid oid vroles purp cm hr hp h1 h2 h3 h4 h5
  have hn : aTruth AVal.nil = false := rfl
  refine .intro ?_ ?_
  . rw [privacy_policy_privacy_filter_field_pairs.eq_def]
    have hl : aIsList AVal.nil = true := rfl
    simp only [hr, hl, h1, h2, h3, h4, h5, aGuardTy, aGuard, aNull, aTruth, reduceIte]
  . rw [privacy_policy_privacy_filter_field_pairs.eq_def]
    have hl : aIsList (AVal.pair kv tl) = true := rfl
    have hcar : aCar (AVal.pair kv tl) = kv := rfl
    have hcdr : aCdr (AVal.pair kv tl) = tl := rfl
    simp only [hr, hl, hcar, hcdr, h1, h2, h3, h4, h5, aGuardTy, aGuard, aNull, hn, Bool.false_eq_true, reduceIte]
    by_cases ha : aTruth (privacy_policy_rule_enc_allows_key fuel rules (aCar kv) vid oid vroles purp cm) = true
    . simp only [ha, aCons, reduceIte]
      rfl
    . simp only [ha, hrest, Bool.false_eq_true, reduceIte]

#print axioms P9d_projection_step_exact

/-- Helper: `inFix61 x` directly implies `aIn61 (AVal.int x) = true`. -/
private theorem inFix61_aIn61 {x : Int} (h : inFix61 x) : aIn61 (AVal.int x) = true := by
  simp only [aIn61, decide_eq_true_eq]; exact h

/-- Helper: `inFix61 x` directly implies `aIsFix x = true`. -/
private theorem inFix61_aIsFix {x : Int} (h : inFix61 x) : aIsFix x = true := by
  unfold inFix61 at h; simp only [aIsFix, aFxHalf, decide_eq_true_eq]; omega

/-- P9b (End-to-End AVal Bridge to Owner-Only Isolation): For any encoded owner-only rule
    `(k . (2 . (ap . (rr . rc))))` at the head of `rules`, if the mechanically extracted
    `privacy_policy_rule_enc_allows_key` returns truthy on fix61 integer `AVal.int` inputs,
    then `vid = oid` AND `1 <= vid <= 2^52 - 1`. Combined with `P9_projection_soundness`, this
    bridges the extracted list-projection filter directly to `P1_owner_only_requires_owner`. -/
theorem P9b_rule_enc_owner_only_requires_owner [AValModel]
    (fuel : Nat) (k : List UInt8) (ap rr rc vid oid vroles purp cm : Int) (rest : AVal)
    (hap : inFix61 ap) (hrr : inFix61 rr) (hrc : inFix61 rc)
    (hvid : inFix61 vid) (hoid : inFix61 oid) (hvr : inFix61 vroles)
    (hpurp : inFix61 purp) (hcm : inFix61 cm)
    (h : aTruth (privacy_policy_rule_enc_allows_key (fuel + 1)
          (AVal.pair (AVal.pair (AVal.str k)
            (AVal.pair (AVal.int 2) (AVal.pair (AVal.int ap) (AVal.pair (AVal.int rr) (AVal.int rc))))) rest)
          (AVal.str k) (AVal.int vid) (AVal.int oid) (AVal.int vroles) (AVal.int purp) (AVal.int cm)) = true) :
    vid = oid ∧ 1 ≤ vid ∧ vid ≤ 4503599627370495 := by
  have hi2 : aIn61 (AVal.int 2) = true := by decide
  have hi_ap := inFix61_aIn61 hap; have hi_rr := inFix61_aIn61 hrr; have hi_rc := inFix61_aIn61 hrc
  have hi_vid := inFix61_aIn61 hvid; have hi_oid := inFix61_aIn61 hoid; have hi_vr := inFix61_aIn61 hvr
  have hi_purp := inFix61_aIn61 hpurp; have hi_cm := inFix61_aIn61 hcm
  have hTB : forall b : Bool, aTruth (aBool b) = b := fun b => by cases b <;> rfl
  have hIfNil : ∀ {c : Bool} {t : AVal}, aTruth (if c = true then t else AVal.nil) = true → c = true ∧ aTruth t = true := by
    intro c t ht; cases c with | false => simp [aTruth] at ht | true => exact .intro rfl (by simpa using ht)
  have hIfNilL : ∀ {c : Bool} {e : AVal}, aTruth (if c = true then AVal.nil else e) = true → c = false ∧ aTruth e = true := by
    intro c e ht; cases c with | true => simp [aTruth] at ht | false => exact .intro rfl (by simpa using ht)
  unfold privacy_policy_rule_enc_allows_key at h; have hnull_f : aTruth AVal.nil = false := rfl
  have heq_k : aTruth (aEqual (AVal.str k) (AVal.str k)) = true := by simp [aEqual, aValEq, aTruth, aTrue]
  simp only [aIsList, aIsStr, hi_vid, hi_oid, hi_vr, hi_purp, hi_cm, aGuardTy, aGuard,
    aNull, aCar, aCdr, hnull_f, heq_k, Bool.false_eq_true, ↓reduceIte] at h
  unfold privacy_policy_privacy_field_allowed_core at h
  simp only [hi2, hi_ap, hi_rr, hi_rc, hi_vid, hi_oid, hi_vr, hi_purp, hi_cm, aGuard, ↓reduceIte] at h
  have hvis_t := (hIfNil h).1; unfold privacy_policy_privacy_vis_code_ok at hvis_t
  have h20 : aTruth (aFxEq (AVal.int 2) (AVal.int 0)) = false := by decide
  have h21 : aTruth (aFxEq (AVal.int 2) (AVal.int 1)) = false := by decide
  have h22 : aTruth (aFxEq (AVal.int 2) (AVal.int 2)) = true := by decide
  simp only [hi2, hi_vid, hi_oid, hi_vr, hi_rr, aGuard, h20, h21, h22, Bool.false_eq_true, ↓reduceIte] at hvis_t
  have hstep1 := (hIfNilL hvis_t).2
  have ⟨hv, hstep2⟩ := hIfNil hstep1
  have ⟨_, heq_vo⟩ := hIfNil hstep2
  unfold privacy_policy_privacy_valid_id_p at hv
  simp only [hi_vid, aGuard, ↓reduceIte] at hv
  have ⟨hge1, hleM⟩ := hIfNil hv
  have hfx_v := inFix61_aIsFix hvid; have hfx_o := inFix61_aIsFix hoid; have hfx_1 : aIsFix 1 = true := by decide
  have hfx_m : aIsFix 4503599627370495 = true := by decide
  simp only [aFxGe, hfx_v, hfx_1, Bool.and_self, ↓reduceIte, hTB, decide_eq_true_eq] at hge1
  simp only [aFxLe, hfx_v, hfx_m, Bool.and_self, ↓reduceIte, hTB, decide_eq_true_eq] at hleM
  simp only [aFxEq, hfx_v, hfx_o, Bool.and_self, ↓reduceIte, hTB, decide_eq_true_eq] at heq_vo
  exact .intro heq_vo (.intro hge1 hleM)

#print axioms P9b_rule_enc_owner_only_requires_owner

/-- P9c (Exact Rule Lookup, Deny by Default): the extracted lookup admits nothing from an empty rule list, evaluates the
    head rule with its own four fields when its name matches, and otherwise only continues with the remaining rules. -/
theorem P9c_rule_lookup_exact [AValModel]
    (fuel : Nat) (j k : List UInt8) (vis ap rr rc vid oid vroles purp cm : Int) (rest : AVal)
    (hvid : inFix61 vid) (hoid : inFix61 oid) (hvr : inFix61 vroles) (hpurp : inFix61 purp) (hcm : inFix61 cm) :
    aTruth (privacy_policy_rule_enc_allows_key fuel AVal.nil (AVal.str k)
      (AVal.int vid) (AVal.int oid) (AVal.int vroles) (AVal.int purp) (AVal.int cm)) = false /\
    privacy_policy_rule_enc_allows_key (fuel + 1)
      (AVal.pair (AVal.pair (AVal.str j)
        (AVal.pair (AVal.int vis) (AVal.pair (AVal.int ap) (AVal.pair (AVal.int rr) (AVal.int rc))))) rest)
      (AVal.str k) (AVal.int vid) (AVal.int oid) (AVal.int vroles) (AVal.int purp) (AVal.int cm) =
      if j = k then
        privacy_policy_privacy_field_allowed_core (AVal.int vis) (AVal.int ap) (AVal.int rr) (AVal.int rc)
          (AVal.int vid) (AVal.int oid) (AVal.int vroles) (AVal.int purp) (AVal.int cm)
      else
        privacy_policy_rule_enc_allows_key fuel rest (AVal.str k)
          (AVal.int vid) (AVal.int oid) (AVal.int vroles) (AVal.int purp) (AVal.int cm) := by
  have h1 := inFix61_aIn61 hvid; have h2 := inFix61_aIn61 hoid; have h3 := inFix61_aIn61 hvr
  have h4 := inFix61_aIn61 hpurp; have h5 := inFix61_aIn61 hcm
  refine .intro ?_ ?_
  . cases fuel with
    | zero => rfl
    | succ f =>
      unfold privacy_policy_rule_enc_allows_key
      simp only [aIsList, aIsStr, h1, h2, h3, h4, h5, aGuardTy, aGuard, aNull, aTruth, reduceIte]
  . rw [privacy_policy_rule_enc_allows_key.eq_def]
    simp only [aIsList, aIsStr, h1, h2, h3, h4, h5, aGuardTy, aGuard, aNull, aCar, aCdr, reduceIte]
    have hn : aTruth AVal.nil = false := rfl
    by_cases hjk : j = k
    . have he : aTruth (aEqual (AVal.str j) (AVal.str k)) = true := by simp [aEqual, aValEq, aTruth, aTrue, hjk]
      simp only [hn, he, Bool.false_eq_true, reduceIte]
      rw [show (if j = k then _ else _) = _ from ite_eq_left hjk]
    . have he : aTruth (aEqual (AVal.str j) (AVal.str k)) = false := by simp [aEqual, aValEq, aTruth, hjk]
      simp only [hn, he, hjk, Bool.false_eq_true, reduceIte]

#print axioms P9c_rule_lookup_exact

-- =============================================================================
-- P10: Abstract Durable Erasure & Consent-Withdrawal State-Machine Model
-- (Explicitly scoped as a model theorem, distinct from extracted P1-P9)
-- =============================================================================

/-- Abstract cross-layer erasure state tracking durable OLTP deny fence and sink ack masks. -/
structure ErasureModelState where
  erasedIds : List Int
  requiredSinks : Nat
  ackedSinks : Nat
  deriving Repr, DecidableEq

/-- Logical read fence: blocks any row owned by a subject present in `erasedIds`. -/
def modelReadAllowed (st : ErasureModelState) (ownerId : Int) : Bool :=
  !(st.erasedIds.contains ownerId)

/-- Atomic OLTP erasure commit: inserts `uid` into `erasedIds` (idempotently). -/
def modelMarkErased (st : ErasureModelState) (uid : Int) : ErasureModelState :=
  if st.erasedIds.contains uid then st
  else { st with erasedIds := uid :: st.erasedIds }

/-- Acknowledge one sink bit in `ackedSinks`. -/
def modelAckSink (st : ErasureModelState) (sinkBit : Nat) : ErasureModelState :=
  { st with ackedSinks := st.ackedSinks ||| sinkBit }

/-- Erasure cleanup is complete iff every bit in `requiredSinks` is acknowledged. -/
def modelCleanupComplete (st : ErasureModelState) : Bool :=
  (st.ackedSinks &&& st.requiredSinks) == st.requiredSinks

/-- P10a: Immediately after `modelMarkErased` commits, reads for `uid` are blocked on every path. -/
theorem P10a_erasure_fence_immediate (st : ErasureModelState) (uid : Int) :
    modelReadAllowed (modelMarkErased st uid) uid = false := by
  unfold modelReadAllowed modelMarkErased; cases hc : st.erasedIds.contains uid with
  | true => simp only [↓reduceIte, hc, Bool.not_true]
  | false => simp only [Bool.false_eq_true, ↓reduceIte, List.contains_cons, beq_self_eq_true, Bool.true_or, Bool.not_true]

#print axioms P10a_erasure_fence_immediate

/-- P10b: Marking a subject erased twice is strictly idempotent. -/
theorem P10b_erasure_idempotent (st : ErasureModelState) (uid : Int) :
    modelMarkErased (modelMarkErased st uid) uid = modelMarkErased st uid := by
  unfold modelMarkErased; cases hc : st.erasedIds.contains uid with
  | true => simp only [↓reduceIte, hc]
  | false => simp only [Bool.false_eq_true, ↓reduceIte, List.contains_cons, beq_self_eq_true, Bool.true_or]

#print axioms P10b_erasure_idempotent

/-- P10c: Acknowledging sinks preserves the logical deny fence for every erased subject. -/
theorem P10c_ack_preserves_fence (st : ErasureModelState) (uid : Int) (sinkBit : Nat)
    (h : modelReadAllowed st uid = false) :
    modelReadAllowed (modelAckSink st sinkBit) uid = false := by simpa [modelReadAllowed, modelAckSink] using h

#print axioms P10c_ack_preserves_fence

/-- P10d: Once `requiredSinks` bits are all acked, `modelCleanupComplete` holds. -/
theorem P10d_ack_completes_cleanup (st : ErasureModelState) :
    modelCleanupComplete (modelAckSink st st.requiredSinks) = true := by
  simp only [modelCleanupComplete, modelAckSink, beq_iff_eq]; apply Nat.eq_of_testBit_eq; intro i
  simp [Nat.testBit_and, Nat.testBit_or]; cases st.requiredSinks.testBit i <;> simp

#print axioms P10d_ack_completes_cleanup

end PrivacySafety
