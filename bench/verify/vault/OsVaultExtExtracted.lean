-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace OsVaultExtExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

/-- Alien type: Int -/
def os_vault_ext_access_ext_dom_browser : AVal :=
  (aRet61 (AVal.int 5))

def os_vault_ext_access_ext_dom_browser_int : Int :=
  5

@[simp] def os_vault_ext_access_ext_dom_browser_typed : Int :=
  5

/-- Alien type: Int -/
def os_vault_ext_access_ext_dom_vaultd : AVal :=
  (aRet61 (AVal.int 18))

def os_vault_ext_access_ext_dom_vaultd_int : Int :=
  18

@[simp] def os_vault_ext_access_ext_dom_vaultd_typed : Int :=
  18

/-- Alien type: Int -/
def os_vault_ext_access_ext_dom_vault_ui : AVal :=
  (aRet61 (AVal.int 19))

def os_vault_ext_access_ext_dom_vault_ui_int : Int :=
  19

@[simp] def os_vault_ext_access_ext_dom_vault_ui_typed : Int :=
  19

/-- Alien type: Int -/
def os_vault_ext_access_ext_dom_agent : AVal :=
  (aRet61 (AVal.int 13))

def os_vault_ext_access_ext_dom_agent_int : Int :=
  13

@[simp] def os_vault_ext_access_ext_dom_agent_typed : Int :=
  13

/-- Alien type: Int -/
def os_vault_ext_access_ext_cred_os_ssh : AVal :=
  (aRet61 (AVal.int 4))

def os_vault_ext_access_ext_cred_os_ssh_int : Int :=
  4

@[simp] def os_vault_ext_access_ext_cred_os_ssh_typed : Int :=
  4

/-- Alien type: Int -/
def os_vault_ext_access_ext_rcpt_kind : AVal :=
  (aRet61 (AVal.int 7))

def os_vault_ext_access_ext_rcpt_kind_int : Int :=
  7

@[simp] def os_vault_ext_access_ext_rcpt_kind_typed : Int :=
  7

/-- Alien type: Int -/
def os_vault_ext_access_ext_op_ssh_sign : AVal :=
  (aRet61 (AVal.int 32))

def os_vault_ext_access_ext_op_ssh_sign_int : Int :=
  32

@[simp] def os_vault_ext_access_ext_op_ssh_sign_typed : Int :=
  32

/-- Alien type: Int -/
def os_vault_ext_access_ext_webauthn_flags_up_at : AVal :=
  (aRet61 (AVal.int 65))

def os_vault_ext_access_ext_webauthn_flags_up_at_int : Int :=
  65

@[simp] def os_vault_ext_access_ext_webauthn_flags_up_at_typed : Int :=
  65

/-- Alien type: Int -/
def os_vault_ext_access_ext_webauthn_flags_uv_at : AVal :=
  (aRet61 (AVal.int 69))

def os_vault_ext_access_ext_webauthn_flags_uv_at_int : Int :=
  69

@[simp] def os_vault_ext_access_ext_webauthn_flags_uv_at_typed : Int :=
  69

/-- Alien type: Int -/
def os_vault_ext_access_ext_uv_window_ms : AVal :=
  (aRet61 (AVal.int 300000))

def os_vault_ext_access_ext_uv_window_ms_int : Int :=
  300000

@[simp] def os_vault_ext_access_ext_uv_window_ms_typed : Int :=
  300000

/-- Alien type: Int -/
def os_vault_ext_access_ext_tls_max_record : AVal :=
  (aRet61 (AVal.int 16384))

def os_vault_ext_access_ext_tls_max_record_int : Int :=
  16384

@[simp] def os_vault_ext_access_ext_tls_max_record_typed : Int :=
  16384

/-- Alien type: Int -/
def os_vault_ext_access_ext_relay_max_pkt : AVal :=
  (aRet61 (AVal.int 132000))

def os_vault_ext_access_ext_relay_max_pkt_int : Int :=
  132000

@[simp] def os_vault_ext_access_ext_relay_max_pkt_typed : Int :=
  132000

/-- Alien type: (caller_dom : Int) -> (be_ready : Int) -> (sess_live : Int) -> (cred_kind : Int) -> (ssh_alg : Int) -> (host_match : Int) -> (purpose_ok : Int) -> (chal_len : Int) -> (rcpt_valid : Int) -> (rcpt_slot_live : Int) -> (rcpt_dom : Int) -> (rcpt_kind : Int) -> (rcpt_op : Int) -> (rcpt_entry_match : Int) -> (rcpt_digest_match : Int) -> (rcpt_boot_eq : Int) -> (rcpt_lock_eq : Int) -> (rcpt_disp_eq : Int) -> (rcpt_dec_ok : Int) -> (now_ms : Int) -> (rcpt_exp_ms : Int) -> (export_privkey : Int) -> Bool -/
def os_vault_ext_access_os_vlt_ext_ssh_sign_ok (__xal_var_caller_45_dom : AVal) (__xal_var_be_45_ready : AVal) (__xal_var_sess_45_live : AVal) (__xal_var_cred_45_kind : AVal) (__xal_var_ssh_45_alg : AVal) (__xal_var_host_45_match : AVal) (__xal_var_purpose_45_ok : AVal) (__xal_var_chal_45_len : AVal) (__xal_var_rcpt_45_valid : AVal) (__xal_var_rcpt_45_slot_45_live : AVal) (__xal_var_rcpt_45_dom : AVal) (__xal_var_rcpt_45_kind : AVal) (__xal_var_rcpt_45_op : AVal) (__xal_var_rcpt_45_entry_45_match : AVal) (__xal_var_rcpt_45_digest_45_match : AVal) (__xal_var_rcpt_45_boot_45_eq : AVal) (__xal_var_rcpt_45_lock_45_eq : AVal) (__xal_var_rcpt_45_disp_45_eq : AVal) (__xal_var_rcpt_45_dec_45_ok : AVal) (__xal_var_now_45_ms : AVal) (__xal_var_rcpt_45_exp_45_ms : AVal) (__xal_var_export_45_privkey : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_caller_45_dom) (aGuard (aIn61 __xal_var_be_45_ready) (aGuard (aIn61 __xal_var_sess_45_live) (aGuard (aIn61 __xal_var_cred_45_kind) (aGuard (aIn61 __xal_var_ssh_45_alg) (aGuard (aIn61 __xal_var_host_45_match) (aGuard (aIn61 __xal_var_purpose_45_ok) (aGuard (aIn61 __xal_var_chal_45_len) (aGuard (aIn61 __xal_var_rcpt_45_valid) (aGuard (aIn61 __xal_var_rcpt_45_slot_45_live) (aGuard (aIn61 __xal_var_rcpt_45_dom) (aGuard (aIn61 __xal_var_rcpt_45_kind) (aGuard (aIn61 __xal_var_rcpt_45_op) (aGuard (aIn61 __xal_var_rcpt_45_entry_45_match) (aGuard (aIn61 __xal_var_rcpt_45_digest_45_match) (aGuard (aIn61 __xal_var_rcpt_45_boot_45_eq) (aGuard (aIn61 __xal_var_rcpt_45_lock_45_eq) (aGuard (aIn61 __xal_var_rcpt_45_disp_45_eq) (aGuard (aIn61 __xal_var_rcpt_45_dec_45_ok) (aGuard (aIn61 __xal_var_now_45_ms) (aGuard (aIn61 __xal_var_rcpt_45_exp_45_ms) (aGuard (aIn61 __xal_var_export_45_privkey) (if aTruth (aFxEq __xal_var_caller_45_dom (AVal.int 18)) then (if aTruth (aFxEq __xal_var_be_45_ready (AVal.int 1)) then (if aTruth (aFxEq __xal_var_sess_45_live (AVal.int 1)) then (if aTruth (aFxEq __xal_var_cred_45_kind (AVal.int 4)) then (if aTruth (let __xal_or := (aFxEq __xal_var_ssh_45_alg (AVal.int 1)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_ssh_45_alg (AVal.int 2))) then (if aTruth (aFxEq __xal_var_host_45_match (AVal.int 1)) then (if aTruth (aFxEq __xal_var_purpose_45_ok (AVal.int 1)) then (if aTruth (aFxGe __xal_var_chal_45_len (AVal.int 16)) then (if aTruth (aFxLe __xal_var_chal_45_len (AVal.int 4096)) then (if aTruth (aFxEq __xal_var_rcpt_45_valid (AVal.int 1)) then (if aTruth (aFxEq __xal_var_rcpt_45_slot_45_live (AVal.int 1)) then (if aTruth (aFxEq __xal_var_rcpt_45_dom (AVal.int 18)) then (if aTruth (aFxEq __xal_var_rcpt_45_kind (AVal.int 7)) then (if aTruth (aFxEq __xal_var_rcpt_45_op (AVal.int 32)) then (if aTruth (aFxEq __xal_var_rcpt_45_entry_45_match (AVal.int 1)) then (if aTruth (aFxEq __xal_var_rcpt_45_digest_45_match (AVal.int 1)) then (if aTruth (aFxEq __xal_var_rcpt_45_boot_45_eq (AVal.int 1)) then (if aTruth (aFxEq __xal_var_rcpt_45_lock_45_eq (AVal.int 1)) then (if aTruth (aFxEq __xal_var_rcpt_45_disp_45_eq (AVal.int 1)) then (if aTruth (aFxEq __xal_var_rcpt_45_dec_45_ok (AVal.int 1)) then (if aTruth (aFxGe __xal_var_now_45_ms (AVal.int 1)) then (if aTruth (aFxLe __xal_var_now_45_ms __xal_var_rcpt_45_exp_45_ms) then (aFxEq __xal_var_export_45_privkey (AVal.int 0)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))))))))))))))))))))

def os_vault_ext_access_os_vlt_ext_ssh_sign_ok_typed (__xal_var_caller_45_dom : Int) (__xal_var_be_45_ready : Int) (__xal_var_sess_45_live : Int) (__xal_var_cred_45_kind : Int) (__xal_var_ssh_45_alg : Int) (__xal_var_host_45_match : Int) (__xal_var_purpose_45_ok : Int) (__xal_var_chal_45_len : Int) (__xal_var_rcpt_45_valid : Int) (__xal_var_rcpt_45_slot_45_live : Int) (__xal_var_rcpt_45_dom : Int) (__xal_var_rcpt_45_kind : Int) (__xal_var_rcpt_45_op : Int) (__xal_var_rcpt_45_entry_45_match : Int) (__xal_var_rcpt_45_digest_45_match : Int) (__xal_var_rcpt_45_boot_45_eq : Int) (__xal_var_rcpt_45_lock_45_eq : Int) (__xal_var_rcpt_45_disp_45_eq : Int) (__xal_var_rcpt_45_dec_45_ok : Int) (__xal_var_now_45_ms : Int) (__xal_var_rcpt_45_exp_45_ms : Int) (__xal_var_export_45_privkey : Int) : Bool :=
  (((((((((((((((((((((((decide ((aFxWrap __xal_var_caller_45_dom) = (aFxWrap 18))) && (decide ((aFxWrap __xal_var_be_45_ready) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_sess_45_live) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_cred_45_kind) = (aFxWrap 4)))) && ((decide ((aFxWrap __xal_var_ssh_45_alg) = (aFxWrap 1))) || (decide ((aFxWrap __xal_var_ssh_45_alg) = (aFxWrap 2))))) && (decide ((aFxWrap __xal_var_host_45_match) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_purpose_45_ok) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_chal_45_len) >= (aFxWrap 16)))) && (decide ((aFxWrap __xal_var_chal_45_len) <= (aFxWrap 4096)))) && (decide ((aFxWrap __xal_var_rcpt_45_valid) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_rcpt_45_slot_45_live) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_rcpt_45_dom) = (aFxWrap 18)))) && (decide ((aFxWrap __xal_var_rcpt_45_kind) = (aFxWrap 7)))) && (decide ((aFxWrap __xal_var_rcpt_45_op) = (aFxWrap 32)))) && (decide ((aFxWrap __xal_var_rcpt_45_entry_45_match) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_rcpt_45_digest_45_match) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_rcpt_45_boot_45_eq) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_rcpt_45_lock_45_eq) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_rcpt_45_disp_45_eq) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_rcpt_45_dec_45_ok) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_now_45_ms) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_now_45_ms) <= (aFxWrap __xal_var_rcpt_45_exp_45_ms)))) && (decide ((aFxWrap __xal_var_export_45_privkey) = (aFxWrap 0))))

/-- Alien type: (caller_dom : Int) -> (caller_untrusted : Int) -> (is_agent : Int) -> (chrome_cdj : Int) -> (ceremony_id : Int) -> (last_cid : Int) -> (rp_match : Int) -> (chal_len : Int) -> (uhandle_len : Int) -> (uv_req : Int) -> (uv_reg_match : Int) -> (uv_slot_live : Int) -> (uv_lock_eq : Int) -> (rcpt_valid : Int) -> (uv_ts : Int) -> (now_ms : Int) -> (post_now_ms : Int) -> (rcpt_exp_ms : Int) -> (emitted_flags : Int) -> Bool -/
def os_vault_ext_access_os_vlt_ext_webauthn_create_ok (__xal_var_caller_45_dom : AVal) (__xal_var_caller_45_untrusted : AVal) (__xal_var_is_45_agent : AVal) (__xal_var_chrome_45_cdj : AVal) (__xal_var_ceremony_45_id : AVal) (__xal_var_last_45_cid : AVal) (__xal_var_rp_45_match : AVal) (__xal_var_chal_45_len : AVal) (__xal_var_uhandle_45_len : AVal) (__xal_var_uv_45_req : AVal) (__xal_var_uv_45_reg_45_match : AVal) (__xal_var_uv_45_slot_45_live : AVal) (__xal_var_uv_45_lock_45_eq : AVal) (__xal_var_rcpt_45_valid : AVal) (__xal_var_uv_45_ts : AVal) (__xal_var_now_45_ms : AVal) (__xal_var_post_45_now_45_ms : AVal) (__xal_var_rcpt_45_exp_45_ms : AVal) (__xal_var_emitted_45_flags : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_caller_45_dom) (aGuard (aIn61 __xal_var_caller_45_untrusted) (aGuard (aIn61 __xal_var_is_45_agent) (aGuard (aIn61 __xal_var_chrome_45_cdj) (aGuard (aIn61 __xal_var_ceremony_45_id) (aGuard (aIn61 __xal_var_last_45_cid) (aGuard (aIn61 __xal_var_rp_45_match) (aGuard (aIn61 __xal_var_chal_45_len) (aGuard (aIn61 __xal_var_uhandle_45_len) (aGuard (aIn61 __xal_var_uv_45_req) (aGuard (aIn61 __xal_var_uv_45_reg_45_match) (aGuard (aIn61 __xal_var_uv_45_slot_45_live) (aGuard (aIn61 __xal_var_uv_45_lock_45_eq) (aGuard (aIn61 __xal_var_rcpt_45_valid) (aGuard (aIn61 __xal_var_uv_45_ts) (aGuard (aIn61 __xal_var_now_45_ms) (aGuard (aIn61 __xal_var_post_45_now_45_ms) (aGuard (aIn61 __xal_var_rcpt_45_exp_45_ms) (aGuard (aIn61 __xal_var_emitted_45_flags) (if aTruth (aFxEq __xal_var_chrome_45_cdj (AVal.int 1)) then (if aTruth (aFxEq __xal_var_caller_45_untrusted (AVal.int 0)) then (if aTruth (aFxEq __xal_var_is_45_agent (AVal.int 0)) then (if aTruth (aFxGt __xal_var_ceremony_45_id __xal_var_last_45_cid) then (if aTruth (aFxEq __xal_var_rp_45_match (AVal.int 1)) then (if aTruth (aFxGe __xal_var_chal_45_len (AVal.int 16)) then (if aTruth (aFxLe __xal_var_chal_45_len (AVal.int 128)) then (if aTruth (aFxGe __xal_var_uhandle_45_len (AVal.int 1)) then (if aTruth (aFxLe __xal_var_uhandle_45_len (AVal.int 64)) then (let __xal_or := (if aTruth (aFxEq __xal_var_uv_45_req (AVal.int 0)) then (if aTruth (let __xal_or := (aFxEq __xal_var_caller_45_dom (AVal.int 5)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_caller_45_dom (AVal.int 19))) then (aFxEq __xal_var_emitted_45_flags (AVal.int 65)) else AVal.nil) else AVal.nil); if aTruth __xal_or then __xal_or else (if aTruth (aFxEq __xal_var_uv_45_req (AVal.int 1)) then (if aTruth (aFxEq __xal_var_caller_45_dom (AVal.int 19)) then (if aTruth (aFxEq __xal_var_uv_45_reg_45_match (AVal.int 1)) then (if aTruth (aFxEq __xal_var_uv_45_slot_45_live (AVal.int 1)) then (if aTruth (aFxEq __xal_var_uv_45_lock_45_eq (AVal.int 1)) then (if aTruth (aFxEq __xal_var_rcpt_45_valid (AVal.int 1)) then (if aTruth (aFxGe __xal_var_now_45_ms (AVal.int 1)) then (if aTruth (aFxGe __xal_var_post_45_now_45_ms __xal_var_now_45_ms) then (if aTruth (aFxLe __xal_var_post_45_now_45_ms __xal_var_rcpt_45_exp_45_ms) then (if aTruth (aFxGe __xal_var_uv_45_ts (AVal.int 0)) then (if aTruth (aFxGe __xal_var_post_45_now_45_ms __xal_var_uv_45_ts) then (if aTruth (aFxLe (aFxSub __xal_var_post_45_now_45_ms __xal_var_uv_45_ts) (AVal.int 300000)) then (aFxEq __xal_var_emitted_45_flags (AVal.int 69)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))))))))))))))))

def os_vault_ext_access_os_vlt_ext_webauthn_create_ok_typed (__xal_var_caller_45_dom : Int) (__xal_var_caller_45_untrusted : Int) (__xal_var_is_45_agent : Int) (__xal_var_chrome_45_cdj : Int) (__xal_var_ceremony_45_id : Int) (__xal_var_last_45_cid : Int) (__xal_var_rp_45_match : Int) (__xal_var_chal_45_len : Int) (__xal_var_uhandle_45_len : Int) (__xal_var_uv_45_req : Int) (__xal_var_uv_45_reg_45_match : Int) (__xal_var_uv_45_slot_45_live : Int) (__xal_var_uv_45_lock_45_eq : Int) (__xal_var_rcpt_45_valid : Int) (__xal_var_uv_45_ts : Int) (__xal_var_now_45_ms : Int) (__xal_var_post_45_now_45_ms : Int) (__xal_var_rcpt_45_exp_45_ms : Int) (__xal_var_emitted_45_flags : Int) : Bool :=
  ((((((((((decide ((aFxWrap __xal_var_chrome_45_cdj) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_caller_45_untrusted) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_is_45_agent) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_ceremony_45_id) > (aFxWrap __xal_var_last_45_cid)))) && (decide ((aFxWrap __xal_var_rp_45_match) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_chal_45_len) >= (aFxWrap 16)))) && (decide ((aFxWrap __xal_var_chal_45_len) <= (aFxWrap 128)))) && (decide ((aFxWrap __xal_var_uhandle_45_len) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_uhandle_45_len) <= (aFxWrap 64)))) && ((((decide ((aFxWrap __xal_var_uv_45_req) = (aFxWrap 0))) && ((decide ((aFxWrap __xal_var_caller_45_dom) = (aFxWrap 5))) || (decide ((aFxWrap __xal_var_caller_45_dom) = (aFxWrap 19))))) && (decide ((aFxWrap __xal_var_emitted_45_flags) = (aFxWrap 65)))) || (((((((((((((decide ((aFxWrap __xal_var_uv_45_req) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_caller_45_dom) = (aFxWrap 19)))) && (decide ((aFxWrap __xal_var_uv_45_reg_45_match) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_uv_45_slot_45_live) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_uv_45_lock_45_eq) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_rcpt_45_valid) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_now_45_ms) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_post_45_now_45_ms) >= (aFxWrap __xal_var_now_45_ms)))) && (decide ((aFxWrap __xal_var_post_45_now_45_ms) <= (aFxWrap __xal_var_rcpt_45_exp_45_ms)))) && (decide ((aFxWrap __xal_var_uv_45_ts) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_post_45_now_45_ms) >= (aFxWrap __xal_var_uv_45_ts)))) && (decide ((aFxWrap (aFxSubInt __xal_var_post_45_now_45_ms __xal_var_uv_45_ts)) <= (aFxWrap 300000)))) && (decide ((aFxWrap __xal_var_emitted_45_flags) = (aFxWrap 69))))))

/-- Alien type: (slot_live : Int) -> (tx_guard_live : Int) -> (pinned_hybrid : Int) -> (pkt_len : Int) -> (chunk_len : Int) -> (http_status : Int) -> Bool -/
def os_vault_ext_access_os_vlt_ext_tls13_relay_ok (__xal_var_slot_45_live : AVal) (__xal_var_tx_45_guard_45_live : AVal) (__xal_var_pinned_45_hybrid : AVal) (__xal_var_pkt_45_len : AVal) (__xal_var_chunk_45_len : AVal) (__xal_var_http_45_status : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_slot_45_live) (aGuard (aIn61 __xal_var_tx_45_guard_45_live) (aGuard (aIn61 __xal_var_pinned_45_hybrid) (aGuard (aIn61 __xal_var_pkt_45_len) (aGuard (aIn61 __xal_var_chunk_45_len) (aGuard (aIn61 __xal_var_http_45_status) (if aTruth (aFxEq __xal_var_slot_45_live (AVal.int 1)) then (if aTruth (aFxEq __xal_var_tx_45_guard_45_live (AVal.int 1)) then (if aTruth (aFxEq __xal_var_pinned_45_hybrid (AVal.int 1)) then (if aTruth (aFxGe __xal_var_pkt_45_len (AVal.int 16)) then (if aTruth (aFxLe __xal_var_pkt_45_len (AVal.int 132000)) then (if aTruth (aFxGe __xal_var_chunk_45_len (AVal.int 1)) then (if aTruth (aFxLe __xal_var_chunk_45_len (AVal.int 16384)) then (if aTruth (aFxGe __xal_var_http_45_status (AVal.int 100)) then (aFxLe __xal_var_http_45_status (AVal.int 599)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))))

def os_vault_ext_access_os_vlt_ext_tls13_relay_ok_typed (__xal_var_slot_45_live : Int) (__xal_var_tx_45_guard_45_live : Int) (__xal_var_pinned_45_hybrid : Int) (__xal_var_pkt_45_len : Int) (__xal_var_chunk_45_len : Int) (__xal_var_http_45_status : Int) : Bool :=
  (((((((((decide ((aFxWrap __xal_var_slot_45_live) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_tx_45_guard_45_live) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_pinned_45_hybrid) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_pkt_45_len) >= (aFxWrap 16)))) && (decide ((aFxWrap __xal_var_pkt_45_len) <= (aFxWrap 132000)))) && (decide ((aFxWrap __xal_var_chunk_45_len) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_chunk_45_len) <= (aFxWrap 16384)))) && (decide ((aFxWrap __xal_var_http_45_status) >= (aFxWrap 100)))) && (decide ((aFxWrap __xal_var_http_45_status) <= (aFxWrap 599))))

end OsVaultExtExtracted
