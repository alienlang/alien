-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace PrivacyPolicyExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

inductive ResultOption (a : Type) where
  | result_none : ResultOption a
  | result_some (val : a) : ResultOption a
  deriving Repr, DecidableEq

inductive ResultResult (ok : Type) (err : Type) where
  | result_ok (val : ok) : ResultResult ok err
  | result_err (__xal_f_err : err) : ResultResult ok err
  deriving Repr, DecidableEq

structure PrivacyPolicyFieldprivacyrule where
  name : List UInt8
  vis : Int
  purposes : Int
  req_roles : Int
  req_consent : Bool
  deriving Repr, DecidableEq

@[simp] def privacy_policy_make_fieldprivacyrule (__xal_var_name : AVal) (__xal_var_vis : AVal) (__xal_var_purposes : AVal) (__xal_var_req_45_roles : AVal) (__xal_var_req_45_consent : AVal) : AVal := (aGuardTy (aIsStr __xal_var_name) __xal_var_name (aGuard (aIn61 __xal_var_vis) (aGuard (aIn61 __xal_var_purposes) (aGuard (aIn61 __xal_var_req_45_roles) (AVal.vec [AVal.sym "__struct_privacy.policy/fieldprivacyrule", __xal_var_name, __xal_var_vis, __xal_var_purposes, __xal_var_req_45_roles, __xal_var_req_45_consent])))))
@[simp] def privacy_policy_fieldprivacyrule_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_privacy.policy/fieldprivacyrule", _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def privacy_policy_fieldprivacyrule_name (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/fieldprivacyrule" 5) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def privacy_policy_fieldprivacyrule_with_name (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/fieldprivacyrule" 5) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def privacy_policy_fieldprivacyrule_vis (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/fieldprivacyrule" 5) v) v (aRet61 (aVecRef v (AVal.int 2)))
@[simp] def privacy_policy_fieldprivacyrule_with_vis (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/fieldprivacyrule" 5) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def privacy_policy_fieldprivacyrule_purposes (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/fieldprivacyrule" 5) v) v (aRet61 (aVecRef v (AVal.int 3)))
@[simp] def privacy_policy_fieldprivacyrule_with_purposes (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/fieldprivacyrule" 5) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 3) nv))
@[simp] def privacy_policy_fieldprivacyrule_req_roles (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/fieldprivacyrule" 5) v) v (aRet61 (aVecRef v (AVal.int 4)))
@[simp] def privacy_policy_fieldprivacyrule_with_req_roles (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/fieldprivacyrule" 5) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 4) nv))
@[simp] def privacy_policy_fieldprivacyrule_req_consent (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/fieldprivacyrule" 5) v) v (aVecRef v (AVal.int 5))
@[simp] def privacy_policy_fieldprivacyrule_with_req_consent (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/fieldprivacyrule" 5) v) v (aVecSet v (AVal.int 5) nv)

structure PrivacyPolicyPrivacypolicy where
  name : List UInt8
  table_id : Int
  owner_field : List UInt8
  rules : List PrivacyPolicyFieldprivacyrule
  deriving Repr, DecidableEq

@[simp] def privacy_policy_make_privacypolicy (__xal_var_name : AVal) (__xal_var_table_45_id : AVal) (__xal_var_owner_45_field : AVal) (__xal_var_rules : AVal) : AVal := (aGuardTy (aIsStr __xal_var_name) __xal_var_name (aGuard (aIn61 __xal_var_table_45_id) (aGuardTy (aIsStr __xal_var_owner_45_field) __xal_var_owner_45_field (aGuardTy (aIsList __xal_var_rules) __xal_var_rules (AVal.vec [AVal.sym "__struct_privacy.policy/privacypolicy", __xal_var_name, __xal_var_table_45_id, __xal_var_owner_45_field, __xal_var_rules])))))
@[simp] def privacy_policy_privacypolicy_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_privacy.policy/privacypolicy", _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def privacy_policy_privacypolicy_name (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/privacypolicy" 4) v) v (let __xal_ret := (aVecRef v (AVal.int 1)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def privacy_policy_privacypolicy_with_name (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/privacypolicy" 4) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def privacy_policy_privacypolicy_table_id (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/privacypolicy" 4) v) v (aRet61 (aVecRef v (AVal.int 2)))
@[simp] def privacy_policy_privacypolicy_with_table_id (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/privacypolicy" 4) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def privacy_policy_privacypolicy_owner_field (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/privacypolicy" 4) v) v (let __xal_ret := (aVecRef v (AVal.int 3)); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret))
@[simp] def privacy_policy_privacypolicy_with_owner_field (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/privacypolicy" 4) v) v (aGuardTy (aIsStr nv) nv (aVecSet v (AVal.int 3) nv))
@[simp] def privacy_policy_privacypolicy_rules (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/privacypolicy" 4) v) v (let __xal_ret := (aVecRef v (AVal.int 4)); (aGuardTy (aIsList __xal_ret) __xal_ret __xal_ret))
@[simp] def privacy_policy_privacypolicy_with_rules (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/privacypolicy" 4) v) v (aGuardTy (aIsList nv) nv (aVecSet v (AVal.int 4) nv))

structure PrivacyPolicyViewerauth where
  viewer_id : Int
  viewer_roles : Int
  deriving Repr, DecidableEq

@[simp] def privacy_policy_make_viewerauth (__xal_var_viewer_45_id : AVal) (__xal_var_viewer_45_roles : AVal) : AVal := (aGuard (aIn64 __xal_var_viewer_45_id) (aGuard (aIn64 __xal_var_viewer_45_roles) (AVal.rawStruct 0 "__struct_privacy.policy/viewerauth" [__xal_var_viewer_45_id, __xal_var_viewer_45_roles])))
@[simp] def privacy_policy_viewerauth_p : AVal -> AVal
  | AVal.rawStruct 0 "__struct_privacy.policy/viewerauth" [_, _] => aTrue
  | _ => AVal.nil
@[simp] def privacy_policy_viewerauth_viewer_id (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsRawStruct 0 "__struct_privacy.policy/viewerauth" 2) v) v (aVecRef v (AVal.int 1))
@[simp] def privacy_policy_viewerauth_with_viewer_id (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_privacy.policy/viewerauth" 2) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def privacy_policy_viewerauth_viewer_roles (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsRawStruct 0 "__struct_privacy.policy/viewerauth" 2) v) v (aVecRef v (AVal.int 2))
@[simp] def privacy_policy_viewerauth_with_viewer_roles (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_privacy.policy/viewerauth" 2) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 2) nv))

structure PrivacyPolicySubjectmeta where
  owner_id : Int
  consent_mask : Int
  consent_epoch : Int
  erased : Bool
  deriving Repr, DecidableEq

@[simp] def privacy_policy_make_subjectmeta (__xal_var_owner_45_id : AVal) (__xal_var_consent_45_mask : AVal) (__xal_var_consent_45_epoch : AVal) (__xal_var_erased : AVal) : AVal := (aGuard (aIn61 __xal_var_owner_45_id) (aGuard (aIn61 __xal_var_consent_45_mask) (aGuard (aIn61 __xal_var_consent_45_epoch) (AVal.vec [AVal.sym "__struct_privacy.policy/subjectmeta", __xal_var_owner_45_id, __xal_var_consent_45_mask, __xal_var_consent_45_epoch, __xal_var_erased]))))
@[simp] def privacy_policy_subjectmeta_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_privacy.policy/subjectmeta", _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def privacy_policy_subjectmeta_owner_id (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/subjectmeta" 4) v) v (aRet61 (aVecRef v (AVal.int 1)))
@[simp] def privacy_policy_subjectmeta_with_owner_id (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/subjectmeta" 4) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def privacy_policy_subjectmeta_consent_mask (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/subjectmeta" 4) v) v (aRet61 (aVecRef v (AVal.int 2)))
@[simp] def privacy_policy_subjectmeta_with_consent_mask (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/subjectmeta" 4) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def privacy_policy_subjectmeta_consent_epoch (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/subjectmeta" 4) v) v (aRet61 (aVecRef v (AVal.int 3)))
@[simp] def privacy_policy_subjectmeta_with_consent_epoch (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/subjectmeta" 4) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 3) nv))
@[simp] def privacy_policy_subjectmeta_erased (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/subjectmeta" 4) v) v (aVecRef v (AVal.int 4))
@[simp] def privacy_policy_subjectmeta_with_erased (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct "__struct_privacy.policy/subjectmeta" 4) v) v (aVecSet v (AVal.int 4) nv)

/-- Alien type: (p : Int) -> Bool -/
def privacy_policy_privacy_single_purpose_p (__xal_var_p : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_p) (let __xal_or := (aFxEq __xal_var_p (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_p (AVal.int 2)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_p (AVal.int 4)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_p (AVal.int 8)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_p (AVal.int 16)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_p (AVal.int 32))))))))

@[simp] def privacy_policy_privacy_single_purpose_p_typed (__xal_var_p : Int) : Bool :=
  ((((((decide ((aFxWrap __xal_var_p) = (aFxWrap 1))) || (decide ((aFxWrap __xal_var_p) = (aFxWrap 2)))) || (decide ((aFxWrap __xal_var_p) = (aFxWrap 4)))) || (decide ((aFxWrap __xal_var_p) = (aFxWrap 8)))) || (decide ((aFxWrap __xal_var_p) = (aFxWrap 16)))) || (decide ((aFxWrap __xal_var_p) = (aFxWrap 32))))

/-- Alien type: (id : Int) -> Bool -/
def privacy_policy_privacy_valid_id_p (__xal_var_id : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_id) (if aTruth (aFxGe __xal_var_id (AVal.int 1)) then (aFxLe __xal_var_id (AVal.int 4503599627370495)) else AVal.nil))

@[simp] def privacy_policy_privacy_valid_id_p_typed (__xal_var_id : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_id) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_id) <= (aFxWrap 4503599627370495))))

/-- Alien type: (m : Int) -> Bool -/
def privacy_policy_privacy_valid_purp_mask_p (__xal_var_m : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_m) (if aTruth (aFxGe __xal_var_m (AVal.int 0)) then (aFxLe __xal_var_m (AVal.int 63)) else AVal.nil))

@[simp] def privacy_policy_privacy_valid_purp_mask_p_typed (__xal_var_m : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_m) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_m) <= (aFxWrap 63))))

/-- Alien type: (m : Int) -> Bool -/
def privacy_policy_privacy_valid_role_mask_p (__xal_var_m : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_m) (if aTruth (aFxGe __xal_var_m (AVal.int 0)) then (aFxLe __xal_var_m (AVal.int 1073741823)) else AVal.nil))

@[simp] def privacy_policy_privacy_valid_role_mask_p_typed (__xal_var_m : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_m) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_m) <= (aFxWrap 1073741823))))

/-- Alien type: (vis : Int) -> (viewer_id : Int) -> (owner_id : Int) -> (viewer_roles : Int) -> (req_roles : Int) -> Bool -/
def privacy_policy_privacy_vis_code_ok (__xal_var_vis : AVal) (__xal_var_viewer_45_id : AVal) (__xal_var_owner_45_id : AVal) (__xal_var_viewer_45_roles : AVal) (__xal_var_req_45_roles : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_vis) (aGuard (aIn61 __xal_var_viewer_45_id) (aGuard (aIn61 __xal_var_owner_45_id) (aGuard (aIn61 __xal_var_viewer_45_roles) (aGuard (aIn61 __xal_var_req_45_roles) (if aTruth (aNot (if aTruth (privacy_policy_privacy_valid_role_mask_p __xal_var_viewer_45_roles) then (privacy_policy_privacy_valid_role_mask_p __xal_var_req_45_roles) else AVal.nil)) then AVal.nil else (if aTruth (aFxEq __xal_var_vis (AVal.int 0)) then aTrue else (if aTruth (aFxEq __xal_var_vis (AVal.int 1)) then (privacy_policy_privacy_valid_id_p __xal_var_viewer_45_id) else (if aTruth (aFxEq __xal_var_vis (AVal.int 2)) then (if aTruth (privacy_policy_privacy_valid_id_p __xal_var_viewer_45_id) then (if aTruth (privacy_policy_privacy_valid_id_p __xal_var_owner_45_id) then (aFxEq __xal_var_viewer_45_id __xal_var_owner_45_id) else AVal.nil) else AVal.nil) else (if aTruth (aFxEq __xal_var_vis (AVal.int 3)) then (if aTruth (privacy_policy_privacy_valid_id_p __xal_var_viewer_45_id) then (let __xal_or := (if aTruth (privacy_policy_privacy_valid_id_p __xal_var_owner_45_id) then (aFxEq __xal_var_viewer_45_id __xal_var_owner_45_id) else AVal.nil); if aTruth __xal_or then __xal_or else (if aTruth (aFxGt __xal_var_req_45_roles (AVal.int 0)) then (aFxEq (aFxAnd __xal_var_viewer_45_roles __xal_var_req_45_roles) __xal_var_req_45_roles) else AVal.nil)) else AVal.nil) else (if aTruth (aFxEq __xal_var_vis (AVal.int 4)) then (if aTruth (privacy_policy_privacy_valid_id_p __xal_var_viewer_45_id) then (if aTruth (aFxGt __xal_var_req_45_roles (AVal.int 0)) then (aFxEq (aFxAnd __xal_var_viewer_45_roles __xal_var_req_45_roles) __xal_var_req_45_roles) else AVal.nil) else AVal.nil) else AVal.nil)))))))))))

def privacy_policy_privacy_vis_code_ok_typed (__xal_var_vis : Int) (__xal_var_viewer_45_id : Int) (__xal_var_owner_45_id : Int) (__xal_var_viewer_45_roles : Int) (__xal_var_req_45_roles : Int) : Bool :=
  (if _h : (!(if _h : (privacy_policy_privacy_valid_role_mask_p_typed __xal_var_viewer_45_roles) then (privacy_policy_privacy_valid_role_mask_p_typed __xal_var_req_45_roles) else false)) then false else (if _h : (aFxWrap __xal_var_vis) = (aFxWrap 0) then true else (if _h : (aFxWrap __xal_var_vis) = (aFxWrap 1) then (privacy_policy_privacy_valid_id_p_typed __xal_var_viewer_45_id) else (if _h : (aFxWrap __xal_var_vis) = (aFxWrap 2) then (if _h : (privacy_policy_privacy_valid_id_p_typed __xal_var_viewer_45_id) then (if _h : (privacy_policy_privacy_valid_id_p_typed __xal_var_owner_45_id) then (decide ((aFxWrap __xal_var_viewer_45_id) = (aFxWrap __xal_var_owner_45_id))) else false) else false) else (if _h : (aFxWrap __xal_var_vis) = (aFxWrap 3) then (if _h : (privacy_policy_privacy_valid_id_p_typed __xal_var_viewer_45_id) then (((privacy_policy_privacy_valid_id_p_typed __xal_var_owner_45_id) && (decide ((aFxWrap __xal_var_viewer_45_id) = (aFxWrap __xal_var_owner_45_id)))) || ((decide ((aFxWrap __xal_var_req_45_roles) > (aFxWrap 0))) && (decide ((aFxWrap (aFxAndInt __xal_var_viewer_45_roles __xal_var_req_45_roles)) = (aFxWrap __xal_var_req_45_roles))))) else false) else (if _h : (aFxWrap __xal_var_vis) = (aFxWrap 4) then (((privacy_policy_privacy_valid_id_p_typed __xal_var_viewer_45_id) && (decide ((aFxWrap __xal_var_req_45_roles) > (aFxWrap 0)))) && (decide ((aFxWrap (aFxAndInt __xal_var_viewer_45_roles __xal_var_req_45_roles)) = (aFxWrap __xal_var_req_45_roles)))) else false))))))

/-- Alien type: (allowed_purposes : Int) -> (req_purpose : Int) -> Bool -/
def privacy_policy_privacy_purpose_ok (__xal_var_allowed_45_purposes : AVal) (__xal_var_req_45_purpose : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_allowed_45_purposes) (aGuard (aIn61 __xal_var_req_45_purpose) (if aTruth (privacy_policy_privacy_valid_purp_mask_p __xal_var_allowed_45_purposes) then (if aTruth (privacy_policy_privacy_single_purpose_p __xal_var_req_45_purpose) then (aFxEq (aFxAnd __xal_var_allowed_45_purposes __xal_var_req_45_purpose) __xal_var_req_45_purpose) else AVal.nil) else AVal.nil)))

@[simp] def privacy_policy_privacy_purpose_ok_typed (__xal_var_allowed_45_purposes : Int) (__xal_var_req_45_purpose : Int) : Bool :=
  (if _h : (privacy_policy_privacy_valid_purp_mask_p_typed __xal_var_allowed_45_purposes) then (if _h : (privacy_policy_privacy_single_purpose_p_typed __xal_var_req_45_purpose) then (decide ((aFxWrap (aFxAndInt __xal_var_allowed_45_purposes __xal_var_req_45_purpose)) = (aFxWrap __xal_var_req_45_purpose))) else false) else false)

/-- Alien type: (req_consent : Int) -> (consent_mask : Int) -> (req_purpose : Int) -> Bool -/
def privacy_policy_privacy_consent_ok (__xal_var_req_45_consent : AVal) (__xal_var_consent_45_mask : AVal) (__xal_var_req_45_purpose : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_req_45_consent) (aGuard (aIn61 __xal_var_consent_45_mask) (aGuard (aIn61 __xal_var_req_45_purpose) (if aTruth (aNot (if aTruth (privacy_policy_privacy_single_purpose_p __xal_var_req_45_purpose) then (if aTruth (privacy_policy_privacy_valid_purp_mask_p __xal_var_consent_45_mask) then (let __xal_or := (aFxEq __xal_var_req_45_consent (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_req_45_consent (AVal.int 1))) else AVal.nil) else AVal.nil)) then AVal.nil else (if aTruth (let __xal_or := (aFxEq __xal_var_req_45_consent (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_req_45_purpose (AVal.int 1)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_req_45_purpose (AVal.int 32)))) then aTrue else (aFxEq (aFxAnd __xal_var_consent_45_mask __xal_var_req_45_purpose) __xal_var_req_45_purpose))))))

def privacy_policy_privacy_consent_ok_typed (__xal_var_req_45_consent : Int) (__xal_var_consent_45_mask : Int) (__xal_var_req_45_purpose : Int) : Bool :=
  (if _h : (!(if _h : (privacy_policy_privacy_single_purpose_p_typed __xal_var_req_45_purpose) then (if _h : (privacy_policy_privacy_valid_purp_mask_p_typed __xal_var_consent_45_mask) then ((decide ((aFxWrap __xal_var_req_45_consent) = (aFxWrap 0))) || (decide ((aFxWrap __xal_var_req_45_consent) = (aFxWrap 1)))) else false) else false)) then false else (if _h : (((decide ((aFxWrap __xal_var_req_45_consent) = (aFxWrap 0))) || (decide ((aFxWrap __xal_var_req_45_purpose) = (aFxWrap 1)))) || (decide ((aFxWrap __xal_var_req_45_purpose) = (aFxWrap 32)))) then true else (decide ((aFxWrap (aFxAndInt __xal_var_consent_45_mask __xal_var_req_45_purpose)) = (aFxWrap __xal_var_req_45_purpose)))))

/-- Alien type: (vis : Int) -> (allowed_purposes : Int) -> (req_roles : Int) -> (req_consent : Int) -> (viewer_id : Int) -> (owner_id : Int) -> (viewer_roles : Int) -> (req_purpose : Int) -> (subject_consent_mask : Int) -> Bool -/
def privacy_policy_privacy_field_allowed_core (__xal_var_vis : AVal) (__xal_var_allowed_45_purposes : AVal) (__xal_var_req_45_roles : AVal) (__xal_var_req_45_consent : AVal) (__xal_var_viewer_45_id : AVal) (__xal_var_owner_45_id : AVal) (__xal_var_viewer_45_roles : AVal) (__xal_var_req_45_purpose : AVal) (__xal_var_subject_45_consent_45_mask : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_vis) (aGuard (aIn61 __xal_var_allowed_45_purposes) (aGuard (aIn61 __xal_var_req_45_roles) (aGuard (aIn61 __xal_var_req_45_consent) (aGuard (aIn61 __xal_var_viewer_45_id) (aGuard (aIn61 __xal_var_owner_45_id) (aGuard (aIn61 __xal_var_viewer_45_roles) (aGuard (aIn61 __xal_var_req_45_purpose) (aGuard (aIn61 __xal_var_subject_45_consent_45_mask) (if aTruth (privacy_policy_privacy_vis_code_ok __xal_var_vis __xal_var_viewer_45_id __xal_var_owner_45_id __xal_var_viewer_45_roles __xal_var_req_45_roles) then (if aTruth (privacy_policy_privacy_purpose_ok __xal_var_allowed_45_purposes __xal_var_req_45_purpose) then (privacy_policy_privacy_consent_ok __xal_var_req_45_consent __xal_var_subject_45_consent_45_mask __xal_var_req_45_purpose) else AVal.nil) else AVal.nil))))))))))

@[simp] def privacy_policy_privacy_field_allowed_core_typed (__xal_var_vis : Int) (__xal_var_allowed_45_purposes : Int) (__xal_var_req_45_roles : Int) (__xal_var_req_45_consent : Int) (__xal_var_viewer_45_id : Int) (__xal_var_owner_45_id : Int) (__xal_var_viewer_45_roles : Int) (__xal_var_req_45_purpose : Int) (__xal_var_subject_45_consent_45_mask : Int) : Bool :=
  (if _h : (privacy_policy_privacy_vis_code_ok_typed __xal_var_vis __xal_var_viewer_45_id __xal_var_owner_45_id __xal_var_viewer_45_roles __xal_var_req_45_roles) then (if _h : (privacy_policy_privacy_purpose_ok_typed __xal_var_allowed_45_purposes __xal_var_req_45_purpose) then (privacy_policy_privacy_consent_ok_typed __xal_var_req_45_consent __xal_var_subject_45_consent_45_mask __xal_var_req_45_purpose) else false) else false)

/-- Alien type: (vis : Int) -> (allowed_purposes : Int) -> (req_consent : Int) -> (req_purpose : Int) -> (subject_consent_mask : Int) -> Bool -/
def privacy_policy_privacy_public_sink_allowed_core (__xal_var_vis : AVal) (__xal_var_allowed_45_purposes : AVal) (__xal_var_req_45_consent : AVal) (__xal_var_req_45_purpose : AVal) (__xal_var_subject_45_consent_45_mask : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_vis) (aGuard (aIn61 __xal_var_allowed_45_purposes) (aGuard (aIn61 __xal_var_req_45_consent) (aGuard (aIn61 __xal_var_req_45_purpose) (aGuard (aIn61 __xal_var_subject_45_consent_45_mask) (if aTruth (aFxEq __xal_var_vis (AVal.int 0)) then (if aTruth (privacy_policy_privacy_purpose_ok __xal_var_allowed_45_purposes __xal_var_req_45_purpose) then (privacy_policy_privacy_consent_ok __xal_var_req_45_consent __xal_var_subject_45_consent_45_mask __xal_var_req_45_purpose) else AVal.nil) else AVal.nil))))))

@[simp] def privacy_policy_privacy_public_sink_allowed_core_typed (__xal_var_vis : Int) (__xal_var_allowed_45_purposes : Int) (__xal_var_req_45_consent : Int) (__xal_var_req_45_purpose : Int) (__xal_var_subject_45_consent_45_mask : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_vis) = (aFxWrap 0) then (if _h : (privacy_policy_privacy_purpose_ok_typed __xal_var_allowed_45_purposes __xal_var_req_45_purpose) then (privacy_policy_privacy_consent_ok_typed __xal_var_req_45_consent __xal_var_subject_45_consent_45_mask __xal_var_req_45_purpose) else false) else false)

/-- Alien type: (vis : Int) -> (allowed_purposes : Int) -> (req_consent : Int) -> (req_purpose : Int) -> (subject_consent_mask : Int) -> Bool -/
def privacy_policy_privacy_shared_export_allowed_core (__xal_var_vis : AVal) (__xal_var_allowed_45_purposes : AVal) (__xal_var_req_45_consent : AVal) (__xal_var_req_45_purpose : AVal) (__xal_var_subject_45_consent_45_mask : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_vis) (aGuard (aIn61 __xal_var_allowed_45_purposes) (aGuard (aIn61 __xal_var_req_45_consent) (aGuard (aIn61 __xal_var_req_45_purpose) (aGuard (aIn61 __xal_var_subject_45_consent_45_mask) (if aTruth (let __xal_or := (aFxEq __xal_var_vis (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_vis (AVal.int 1))) then (if aTruth (privacy_policy_privacy_purpose_ok __xal_var_allowed_45_purposes __xal_var_req_45_purpose) then (privacy_policy_privacy_consent_ok __xal_var_req_45_consent __xal_var_subject_45_consent_45_mask __xal_var_req_45_purpose) else AVal.nil) else AVal.nil))))))

@[simp] def privacy_policy_privacy_shared_export_allowed_core_typed (__xal_var_vis : Int) (__xal_var_allowed_45_purposes : Int) (__xal_var_req_45_consent : Int) (__xal_var_req_45_purpose : Int) (__xal_var_subject_45_consent_45_mask : Int) : Bool :=
  (if _h : ((decide ((aFxWrap __xal_var_vis) = (aFxWrap 0))) || (decide ((aFxWrap __xal_var_vis) = (aFxWrap 1)))) then (if _h : (privacy_policy_privacy_purpose_ok_typed __xal_var_allowed_45_purposes __xal_var_req_45_purpose) then (privacy_policy_privacy_consent_ok_typed __xal_var_req_45_consent __xal_var_subject_45_consent_45_mask __xal_var_req_45_purpose) else false) else false)

mutual
/-- Alien type: (rules_enc : List AVal) -> (k : List UInt8) -> (viewer_id : Int) -> (owner_id : Int) -> (viewer_roles : Int) -> (req_purpose : Int) -> (subject_consent_mask : Int) -> Bool -/
def privacy_policy_rule_enc_allows_key (fuel : Nat) (__xal_var_rules_45_enc : AVal) (__xal_var_k : AVal) (__xal_var_viewer_45_id : AVal) (__xal_var_owner_45_id : AVal) (__xal_var_viewer_45_roles : AVal) (__xal_var_req_45_purpose : AVal) (__xal_var_subject_45_consent_45_mask : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_rules_45_enc) __xal_var_rules_45_enc (aGuardTy (aIsStr __xal_var_k) __xal_var_k (aGuard (aIn61 __xal_var_viewer_45_id) (aGuard (aIn61 __xal_var_owner_45_id) (aGuard (aIn61 __xal_var_viewer_45_roles) (aGuard (aIn61 __xal_var_req_45_purpose) (aGuard (aIn61 __xal_var_subject_45_consent_45_mask) (if aTruth (aNull __xal_var_rules_45_enc) then AVal.nil else (let __xal_var_r := (aCar __xal_var_rules_45_enc); (let __xal_var_rname := (aCar __xal_var_r); (let __xal_var_d1 := (aCdr __xal_var_r); (let __xal_var_d2 := (aCdr __xal_var_d1); (let __xal_var_d3 := (aCdr __xal_var_d2); (if aTruth (aEqual __xal_var_rname __xal_var_k) then (privacy_policy_privacy_field_allowed_core (aCar __xal_var_d1) (aCar __xal_var_d2) (aCar __xal_var_d3) (aCdr __xal_var_d3) __xal_var_viewer_45_id __xal_var_owner_45_id __xal_var_viewer_45_roles __xal_var_req_45_purpose __xal_var_subject_45_consent_45_mask) else (privacy_policy_rule_enc_allows_key fuel (aCdr __xal_var_rules_45_enc) __xal_var_k __xal_var_viewer_45_id __xal_var_owner_45_id __xal_var_viewer_45_roles __xal_var_req_45_purpose __xal_var_subject_45_consent_45_mask)))))))))))))))

/-- Alien type: (rules_enc : List AVal) -> (pairs : List AVal) -> (viewer_id : Int) -> (owner_id : Int) -> (viewer_roles : Int) -> (req_purpose : Int) -> (subject_consent_mask : Int) -> List AVal -/
def privacy_policy_privacy_filter_field_pairs (fuel : Nat) (__xal_var_rules_45_enc : AVal) (__xal_var_pairs : AVal) (__xal_var_viewer_45_id : AVal) (__xal_var_owner_45_id : AVal) (__xal_var_viewer_45_roles : AVal) (__xal_var_req_45_purpose : AVal) (__xal_var_subject_45_consent_45_mask : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_rules_45_enc) __xal_var_rules_45_enc (aGuardTy (aIsList __xal_var_pairs) __xal_var_pairs (aGuard (aIn61 __xal_var_viewer_45_id) (aGuard (aIn61 __xal_var_owner_45_id) (aGuard (aIn61 __xal_var_viewer_45_roles) (aGuard (aIn61 __xal_var_req_45_purpose) (aGuard (aIn61 __xal_var_subject_45_consent_45_mask) (let __xal_ret := (if aTruth (aNull __xal_var_pairs) then AVal.nil else (let __xal_var_kv := (aCar __xal_var_pairs); (let __xal_var_rest := (privacy_policy_privacy_filter_field_pairs fuel __xal_var_rules_45_enc (aCdr __xal_var_pairs) __xal_var_viewer_45_id __xal_var_owner_45_id __xal_var_viewer_45_roles __xal_var_req_45_purpose __xal_var_subject_45_consent_45_mask); (if aTruth (privacy_policy_rule_enc_allows_key fuel __xal_var_rules_45_enc (aCar __xal_var_kv) __xal_var_viewer_45_id __xal_var_owner_45_id __xal_var_viewer_45_roles __xal_var_req_45_purpose __xal_var_subject_45_consent_45_mask) then (aCons __xal_var_kv __xal_var_rest) else __xal_var_rest)))); (aGuardTy (aIsList __xal_ret) __xal_ret __xal_ret)))))))))

end

end PrivacyPolicyExtracted
