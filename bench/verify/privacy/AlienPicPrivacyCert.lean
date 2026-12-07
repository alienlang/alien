import PrivacyPolicyExtracted
import PrivacySafety

-- Auto-generated per-app Lean 4 privacy certificate (Init-only, 0 sorry).
-- Generated directly from runtime PrivacyPolicy definitions (proofs free as a byproduct of checks).
-- Scope: certifies policy decision properties directly over the extracted Alien kernel.

namespace AlienPicPrivacyCert

open PrivacyPolicyExtracted

-- Policy: alienpic_photo (table_id=10, owner_field=creator_id, sha256=b3a079d7f12289d061e86a906064141acfa82e5c6997561997b42d2e47e84b12)

theorem alienpic_photo_id_never_in_ai_prompt (vid oid vroles cm : Int) :
    exp_privacy_policy_privacy_field_allowed_core_typed 0 15 0 0 vid oid vroles 16 cm = false :=
  PrivacySafety.cert_purpose_absent_read 0 15 0 0 vid oid vroles 16 cm (by decide)
#print axioms alienpic_photo_id_never_in_ai_prompt

theorem alienpic_photo_world_id_never_in_ai_prompt (vid oid vroles cm : Int) :
    exp_privacy_policy_privacy_field_allowed_core_typed 0 15 0 1 vid oid vroles 16 cm = false :=
  PrivacySafety.cert_purpose_absent_read 0 15 0 1 vid oid vroles 16 cm (by decide)
#print axioms alienpic_photo_world_id_never_in_ai_prompt

theorem alienpic_photo_creator_id_never_in_ai_prompt (vid oid vroles cm : Int) :
    exp_privacy_policy_privacy_field_allowed_core_typed 0 15 0 0 vid oid vroles 16 cm = false :=
  PrivacySafety.cert_purpose_absent_read 0 15 0 0 vid oid vroles 16 cm (by decide)
#print axioms alienpic_photo_creator_id_never_in_ai_prompt

theorem alienpic_photo_asset_idx_never_in_ml_ranking_read (vid oid vroles cm : Int) :
    exp_privacy_policy_privacy_field_allowed_core_typed 0 3 0 0 vid oid vroles 4 cm = false :=
  PrivacySafety.cert_purpose_absent_read 0 3 0 0 vid oid vroles 4 cm (by decide)
#print axioms alienpic_photo_asset_idx_never_in_ml_ranking_read

theorem alienpic_photo_asset_idx_never_in_ml_ranking_shared (cm : Int) :
    exp_privacy_policy_privacy_shared_export_allowed_core_typed 0 3 0 4 cm = false :=
  PrivacySafety.cert_purpose_absent_shared 0 3 0 4 cm (by decide)
#print axioms alienpic_photo_asset_idx_never_in_ml_ranking_shared

theorem alienpic_photo_asset_idx_never_in_ai_prompt (vid oid vroles cm : Int) :
    exp_privacy_policy_privacy_field_allowed_core_typed 0 3 0 0 vid oid vroles 16 cm = false :=
  PrivacySafety.cert_purpose_absent_read 0 3 0 0 vid oid vroles 16 cm (by decide)
#print axioms alienpic_photo_asset_idx_never_in_ai_prompt

theorem alienpic_photo_likes_count_never_in_ai_prompt (vid oid vroles cm : Int) :
    exp_privacy_policy_privacy_field_allowed_core_typed 0 15 0 1 vid oid vroles 16 cm = false :=
  PrivacySafety.cert_purpose_absent_read 0 15 0 1 vid oid vroles 16 cm (by decide)
#print axioms alienpic_photo_likes_count_never_in_ai_prompt

theorem alienpic_photo_row_ver_never_in_ml_ranking_read (vid oid vroles cm : Int) :
    exp_privacy_policy_privacy_field_allowed_core_typed 0 3 0 0 vid oid vroles 4 cm = false :=
  PrivacySafety.cert_purpose_absent_read 0 3 0 0 vid oid vroles 4 cm (by decide)
#print axioms alienpic_photo_row_ver_never_in_ml_ranking_read

theorem alienpic_photo_row_ver_never_in_ml_ranking_shared (cm : Int) :
    exp_privacy_policy_privacy_shared_export_allowed_core_typed 0 3 0 4 cm = false :=
  PrivacySafety.cert_purpose_absent_shared 0 3 0 4 cm (by decide)
#print axioms alienpic_photo_row_ver_never_in_ml_ranking_shared

theorem alienpic_photo_row_ver_never_in_ai_prompt (vid oid vroles cm : Int) :
    exp_privacy_policy_privacy_field_allowed_core_typed 0 3 0 0 vid oid vroles 16 cm = false :=
  PrivacySafety.cert_purpose_absent_read 0 3 0 0 vid oid vroles 16 cm (by decide)
#print axioms alienpic_photo_row_ver_never_in_ai_prompt

theorem alienpic_photo_created_at_never_in_ml_ranking_read (vid oid vroles cm : Int) :
    exp_privacy_policy_privacy_field_allowed_core_typed 0 3 0 0 vid oid vroles 4 cm = false :=
  PrivacySafety.cert_purpose_absent_read 0 3 0 0 vid oid vroles 4 cm (by decide)
#print axioms alienpic_photo_created_at_never_in_ml_ranking_read

theorem alienpic_photo_created_at_never_in_ml_ranking_shared (cm : Int) :
    exp_privacy_policy_privacy_shared_export_allowed_core_typed 0 3 0 4 cm = false :=
  PrivacySafety.cert_purpose_absent_shared 0 3 0 4 cm (by decide)
#print axioms alienpic_photo_created_at_never_in_ml_ranking_shared

theorem alienpic_photo_created_at_never_in_ai_prompt (vid oid vroles cm : Int) :
    exp_privacy_policy_privacy_field_allowed_core_typed 0 3 0 0 vid oid vroles 16 cm = false :=
  PrivacySafety.cert_purpose_absent_read 0 3 0 0 vid oid vroles 16 cm (by decide)
#print axioms alienpic_photo_created_at_never_in_ai_prompt

theorem alienpic_photo_private_notes_only_owner
    (vid oid vroles purp cm : Int)
    (hvid : PrivacySafety.inFix61 vid) (hoid : PrivacySafety.inFix61 oid)
    (h : exp_privacy_policy_privacy_field_allowed_core_typed 2 1 0 0 vid oid vroles purp cm = true) :
    vid = oid ∧ 1 ≤ vid ∧ vid ≤ 4503599627370495 :=
  PrivacySafety.P1_owner_only_requires_owner 1 0 0 vid oid vroles purp cm hvid hoid h
#print axioms alienpic_photo_private_notes_only_owner

theorem alienpic_photo_private_notes_blocks_non_owner
    (vid oid vroles purp cm : Int)
    (hvid : PrivacySafety.inFix61 vid) (hoid : PrivacySafety.inFix61 oid) (hne : vid ≠ oid) :
    exp_privacy_policy_privacy_field_allowed_core_typed 2 1 0 0 vid oid vroles purp cm = false :=
  PrivacySafety.P3_owner_only_blocks_non_owner 1 0 0 vid oid vroles purp cm hvid hoid hne
#print axioms alienpic_photo_private_notes_blocks_non_owner

theorem alienpic_photo_private_notes_never_in_warehouse_or_ml_train
    (purp cm : Int) :
    exp_privacy_policy_privacy_shared_export_allowed_core_typed 2 1 0 purp cm = false :=
  PrivacySafety.P4_owner_only_never_shared_export 1 0 purp cm
#print axioms alienpic_photo_private_notes_never_in_warehouse_or_ml_train

theorem alienpic_photo_private_notes_never_in_public_sync
    (purp cm : Int) :
    exp_privacy_policy_privacy_public_sink_allowed_core_typed 2 1 0 purp cm = false :=
  PrivacySafety.P4_owner_only_never_public_sink 1 0 purp cm
#print axioms alienpic_photo_private_notes_never_in_public_sync

theorem alienpic_photo_private_notes_never_in_ml_ranking_read (vid oid vroles cm : Int) :
    exp_privacy_policy_privacy_field_allowed_core_typed 2 1 0 0 vid oid vroles 4 cm = false :=
  PrivacySafety.cert_purpose_absent_read 2 1 0 0 vid oid vroles 4 cm (by decide)
#print axioms alienpic_photo_private_notes_never_in_ml_ranking_read

theorem alienpic_photo_private_notes_never_in_ml_ranking_shared (cm : Int) :
    exp_privacy_policy_privacy_shared_export_allowed_core_typed 2 1 0 4 cm = false :=
  PrivacySafety.cert_purpose_absent_shared 2 1 0 4 cm (by decide)
#print axioms alienpic_photo_private_notes_never_in_ml_ranking_shared

theorem alienpic_photo_private_notes_never_in_ai_prompt (vid oid vroles cm : Int) :
    exp_privacy_policy_privacy_field_allowed_core_typed 2 1 0 0 vid oid vroles 16 cm = false :=
  PrivacySafety.cert_purpose_absent_read 2 1 0 0 vid oid vroles 16 cm (by decide)
#print axioms alienpic_photo_private_notes_never_in_ai_prompt

-- Policy: alienpic_user (table_id=15, owner_field=id, sha256=46a4fca5da273a2c70fcb8037e5c49f2b3c03c82ac82a1ae4c7998855db735c0)

theorem alienpic_user_id_never_in_ml_ranking_read (vid oid vroles cm : Int) :
    exp_privacy_policy_privacy_field_allowed_core_typed 0 3 0 0 vid oid vroles 4 cm = false :=
  PrivacySafety.cert_purpose_absent_read 0 3 0 0 vid oid vroles 4 cm (by decide)
#print axioms alienpic_user_id_never_in_ml_ranking_read

theorem alienpic_user_id_never_in_ml_ranking_shared (cm : Int) :
    exp_privacy_policy_privacy_shared_export_allowed_core_typed 0 3 0 4 cm = false :=
  PrivacySafety.cert_purpose_absent_shared 0 3 0 4 cm (by decide)
#print axioms alienpic_user_id_never_in_ml_ranking_shared

theorem alienpic_user_id_never_in_ai_prompt (vid oid vroles cm : Int) :
    exp_privacy_policy_privacy_field_allowed_core_typed 0 3 0 0 vid oid vroles 16 cm = false :=
  PrivacySafety.cert_purpose_absent_read 0 3 0 0 vid oid vroles 16 cm (by decide)
#print axioms alienpic_user_id_never_in_ai_prompt

theorem alienpic_user_handle_never_in_ml_ranking_read (vid oid vroles cm : Int) :
    exp_privacy_policy_privacy_field_allowed_core_typed 0 3 0 0 vid oid vroles 4 cm = false :=
  PrivacySafety.cert_purpose_absent_read 0 3 0 0 vid oid vroles 4 cm (by decide)
#print axioms alienpic_user_handle_never_in_ml_ranking_read

theorem alienpic_user_handle_never_in_ml_ranking_shared (cm : Int) :
    exp_privacy_policy_privacy_shared_export_allowed_core_typed 0 3 0 4 cm = false :=
  PrivacySafety.cert_purpose_absent_shared 0 3 0 4 cm (by decide)
#print axioms alienpic_user_handle_never_in_ml_ranking_shared

theorem alienpic_user_handle_never_in_ai_prompt (vid oid vroles cm : Int) :
    exp_privacy_policy_privacy_field_allowed_core_typed 0 3 0 0 vid oid vroles 16 cm = false :=
  PrivacySafety.cert_purpose_absent_read 0 3 0 0 vid oid vroles 16 cm (by decide)
#print axioms alienpic_user_handle_never_in_ai_prompt

theorem alienpic_user_email_only_owner
    (vid oid vroles purp cm : Int)
    (hvid : PrivacySafety.inFix61 vid) (hoid : PrivacySafety.inFix61 oid)
    (h : exp_privacy_policy_privacy_field_allowed_core_typed 2 1 0 0 vid oid vroles purp cm = true) :
    vid = oid ∧ 1 ≤ vid ∧ vid ≤ 4503599627370495 :=
  PrivacySafety.P1_owner_only_requires_owner 1 0 0 vid oid vroles purp cm hvid hoid h
#print axioms alienpic_user_email_only_owner

theorem alienpic_user_email_blocks_non_owner
    (vid oid vroles purp cm : Int)
    (hvid : PrivacySafety.inFix61 vid) (hoid : PrivacySafety.inFix61 oid) (hne : vid ≠ oid) :
    exp_privacy_policy_privacy_field_allowed_core_typed 2 1 0 0 vid oid vroles purp cm = false :=
  PrivacySafety.P3_owner_only_blocks_non_owner 1 0 0 vid oid vroles purp cm hvid hoid hne
#print axioms alienpic_user_email_blocks_non_owner

theorem alienpic_user_email_never_in_warehouse_or_ml_train
    (purp cm : Int) :
    exp_privacy_policy_privacy_shared_export_allowed_core_typed 2 1 0 purp cm = false :=
  PrivacySafety.P4_owner_only_never_shared_export 1 0 purp cm
#print axioms alienpic_user_email_never_in_warehouse_or_ml_train

theorem alienpic_user_email_never_in_public_sync
    (purp cm : Int) :
    exp_privacy_policy_privacy_public_sink_allowed_core_typed 2 1 0 purp cm = false :=
  PrivacySafety.P4_owner_only_never_public_sink 1 0 purp cm
#print axioms alienpic_user_email_never_in_public_sync

theorem alienpic_user_email_never_in_ml_ranking_read (vid oid vroles cm : Int) :
    exp_privacy_policy_privacy_field_allowed_core_typed 2 1 0 0 vid oid vroles 4 cm = false :=
  PrivacySafety.cert_purpose_absent_read 2 1 0 0 vid oid vroles 4 cm (by decide)
#print axioms alienpic_user_email_never_in_ml_ranking_read

theorem alienpic_user_email_never_in_ml_ranking_shared (cm : Int) :
    exp_privacy_policy_privacy_shared_export_allowed_core_typed 2 1 0 4 cm = false :=
  PrivacySafety.cert_purpose_absent_shared 2 1 0 4 cm (by decide)
#print axioms alienpic_user_email_never_in_ml_ranking_shared

theorem alienpic_user_email_never_in_ai_prompt (vid oid vroles cm : Int) :
    exp_privacy_policy_privacy_field_allowed_core_typed 2 1 0 0 vid oid vroles 16 cm = false :=
  PrivacySafety.cert_purpose_absent_read 2 1 0 0 vid oid vroles 16 cm (by decide)
#print axioms alienpic_user_email_never_in_ai_prompt

theorem alienpic_user_consent_mask_only_owner
    (vid oid vroles purp cm : Int)
    (hvid : PrivacySafety.inFix61 vid) (hoid : PrivacySafety.inFix61 oid)
    (h : exp_privacy_policy_privacy_field_allowed_core_typed 2 1 0 0 vid oid vroles purp cm = true) :
    vid = oid ∧ 1 ≤ vid ∧ vid ≤ 4503599627370495 :=
  PrivacySafety.P1_owner_only_requires_owner 1 0 0 vid oid vroles purp cm hvid hoid h
#print axioms alienpic_user_consent_mask_only_owner

theorem alienpic_user_consent_mask_blocks_non_owner
    (vid oid vroles purp cm : Int)
    (hvid : PrivacySafety.inFix61 vid) (hoid : PrivacySafety.inFix61 oid) (hne : vid ≠ oid) :
    exp_privacy_policy_privacy_field_allowed_core_typed 2 1 0 0 vid oid vroles purp cm = false :=
  PrivacySafety.P3_owner_only_blocks_non_owner 1 0 0 vid oid vroles purp cm hvid hoid hne
#print axioms alienpic_user_consent_mask_blocks_non_owner

theorem alienpic_user_consent_mask_never_in_warehouse_or_ml_train
    (purp cm : Int) :
    exp_privacy_policy_privacy_shared_export_allowed_core_typed 2 1 0 purp cm = false :=
  PrivacySafety.P4_owner_only_never_shared_export 1 0 purp cm
#print axioms alienpic_user_consent_mask_never_in_warehouse_or_ml_train

theorem alienpic_user_consent_mask_never_in_public_sync
    (purp cm : Int) :
    exp_privacy_policy_privacy_public_sink_allowed_core_typed 2 1 0 purp cm = false :=
  PrivacySafety.P4_owner_only_never_public_sink 1 0 purp cm
#print axioms alienpic_user_consent_mask_never_in_public_sync

theorem alienpic_user_consent_mask_never_in_ml_ranking_read (vid oid vroles cm : Int) :
    exp_privacy_policy_privacy_field_allowed_core_typed 2 1 0 0 vid oid vroles 4 cm = false :=
  PrivacySafety.cert_purpose_absent_read 2 1 0 0 vid oid vroles 4 cm (by decide)
#print axioms alienpic_user_consent_mask_never_in_ml_ranking_read

theorem alienpic_user_consent_mask_never_in_ml_ranking_shared (cm : Int) :
    exp_privacy_policy_privacy_shared_export_allowed_core_typed 2 1 0 4 cm = false :=
  PrivacySafety.cert_purpose_absent_shared 2 1 0 4 cm (by decide)
#print axioms alienpic_user_consent_mask_never_in_ml_ranking_shared

theorem alienpic_user_consent_mask_never_in_ai_prompt (vid oid vroles cm : Int) :
    exp_privacy_policy_privacy_field_allowed_core_typed 2 1 0 0 vid oid vroles 16 cm = false :=
  PrivacySafety.cert_purpose_absent_read 2 1 0 0 vid oid vroles 16 cm (by decide)
#print axioms alienpic_user_consent_mask_never_in_ai_prompt

theorem alienpic_user_consent_epoch_only_owner
    (vid oid vroles purp cm : Int)
    (hvid : PrivacySafety.inFix61 vid) (hoid : PrivacySafety.inFix61 oid)
    (h : exp_privacy_policy_privacy_field_allowed_core_typed 2 1 0 0 vid oid vroles purp cm = true) :
    vid = oid ∧ 1 ≤ vid ∧ vid ≤ 4503599627370495 :=
  PrivacySafety.P1_owner_only_requires_owner 1 0 0 vid oid vroles purp cm hvid hoid h
#print axioms alienpic_user_consent_epoch_only_owner

theorem alienpic_user_consent_epoch_blocks_non_owner
    (vid oid vroles purp cm : Int)
    (hvid : PrivacySafety.inFix61 vid) (hoid : PrivacySafety.inFix61 oid) (hne : vid ≠ oid) :
    exp_privacy_policy_privacy_field_allowed_core_typed 2 1 0 0 vid oid vroles purp cm = false :=
  PrivacySafety.P3_owner_only_blocks_non_owner 1 0 0 vid oid vroles purp cm hvid hoid hne
#print axioms alienpic_user_consent_epoch_blocks_non_owner

theorem alienpic_user_consent_epoch_never_in_warehouse_or_ml_train
    (purp cm : Int) :
    exp_privacy_policy_privacy_shared_export_allowed_core_typed 2 1 0 purp cm = false :=
  PrivacySafety.P4_owner_only_never_shared_export 1 0 purp cm
#print axioms alienpic_user_consent_epoch_never_in_warehouse_or_ml_train

theorem alienpic_user_consent_epoch_never_in_public_sync
    (purp cm : Int) :
    exp_privacy_policy_privacy_public_sink_allowed_core_typed 2 1 0 purp cm = false :=
  PrivacySafety.P4_owner_only_never_public_sink 1 0 purp cm
#print axioms alienpic_user_consent_epoch_never_in_public_sync

theorem alienpic_user_consent_epoch_never_in_ml_ranking_read (vid oid vroles cm : Int) :
    exp_privacy_policy_privacy_field_allowed_core_typed 2 1 0 0 vid oid vroles 4 cm = false :=
  PrivacySafety.cert_purpose_absent_read 2 1 0 0 vid oid vroles 4 cm (by decide)
#print axioms alienpic_user_consent_epoch_never_in_ml_ranking_read

theorem alienpic_user_consent_epoch_never_in_ml_ranking_shared (cm : Int) :
    exp_privacy_policy_privacy_shared_export_allowed_core_typed 2 1 0 4 cm = false :=
  PrivacySafety.cert_purpose_absent_shared 2 1 0 4 cm (by decide)
#print axioms alienpic_user_consent_epoch_never_in_ml_ranking_shared

theorem alienpic_user_consent_epoch_never_in_ai_prompt (vid oid vroles cm : Int) :
    exp_privacy_policy_privacy_field_allowed_core_typed 2 1 0 0 vid oid vroles 16 cm = false :=
  PrivacySafety.cert_purpose_absent_read 2 1 0 0 vid oid vroles 16 cm (by decide)
#print axioms alienpic_user_consent_epoch_never_in_ai_prompt

end AlienPicPrivacyCert
