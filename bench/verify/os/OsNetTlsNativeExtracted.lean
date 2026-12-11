-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace OsNetTlsNativeExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

/-- Alien type: Int -/
def os_net_tls_access_tls_init : AVal :=
  (aRet61 (AVal.int 0))

def os_net_tls_access_tls_init_int : Int :=
  0

@[simp] def os_net_tls_access_tls_init_typed : Int :=
  0

/-- Alien type: Int -/
def os_net_tls_access_tls_ch_sent : AVal :=
  (aRet61 (AVal.int 1))

def os_net_tls_access_tls_ch_sent_int : Int :=
  1

@[simp] def os_net_tls_access_tls_ch_sent_typed : Int :=
  1

/-- Alien type: Int -/
def os_net_tls_access_tls_fin_queued : AVal :=
  (aRet61 (AVal.int 2))

def os_net_tls_access_tls_fin_queued_int : Int :=
  2

@[simp] def os_net_tls_access_tls_fin_queued_typed : Int :=
  2

/-- Alien type: Int -/
def os_net_tls_access_tls_app_ready : AVal :=
  (aRet61 (AVal.int 3))

def os_net_tls_access_tls_app_ready_int : Int :=
  3

@[simp] def os_net_tls_access_tls_app_ready_typed : Int :=
  3

/-- Alien type: Int -/
def os_net_tls_access_tls_closing : AVal :=
  (aRet61 (AVal.int 4))

def os_net_tls_access_tls_closing_int : Int :=
  4

@[simp] def os_net_tls_access_tls_closing_typed : Int :=
  4

/-- Alien type: Int -/
def os_net_tls_access_tls_closed : AVal :=
  (aRet61 (AVal.int 5))

def os_net_tls_access_tls_closed_int : Int :=
  5

@[simp] def os_net_tls_access_tls_closed_typed : Int :=
  5

/-- Alien type: Int -/
def os_net_tls_access_tls_scrubbed_abort : AVal :=
  (aRet61 (AVal.int 6))

def os_net_tls_access_tls_scrubbed_abort_int : Int :=
  6

@[simp] def os_net_tls_access_tls_scrubbed_abort_typed : Int :=
  6

/-- Alien type: Int -/
def os_net_tls_access_tls_aead_limit_chacha : AVal :=
  (aRet61 (AVal.int 281474976710655))

def os_net_tls_access_tls_aead_limit_chacha_int : Int :=
  281474976710655

@[simp] def os_net_tls_access_tls_aead_limit_chacha_typed : Int :=
  281474976710655

/-- Alien type: Int -/
def os_net_tls_access_tls_max_id : AVal :=
  (aRet61 (AVal.int 4503599627370495))

def os_net_tls_access_tls_max_id_int : Int :=
  4503599627370495

@[simp] def os_net_tls_access_tls_max_id_typed : Int :=
  4503599627370495

/-- Alien type: Int -/
def os_net_tls_access_tls_min_time_quality : AVal :=
  (aRet61 (AVal.int 3))

def os_net_tls_access_tls_min_time_quality_int : Int :=
  3

@[simp] def os_net_tls_access_tls_min_time_quality_typed : Int :=
  3

/-- Alien type: Int -/
def os_net_tls_access_tls_cls_hs : AVal :=
  (aRet61 (AVal.int 1))

def os_net_tls_access_tls_cls_hs_int : Int :=
  1

@[simp] def os_net_tls_access_tls_cls_hs_typed : Int :=
  1

/-- Alien type: Int -/
def os_net_tls_access_tls_cls_app : AVal :=
  (aRet61 (AVal.int 2))

def os_net_tls_access_tls_cls_app_int : Int :=
  2

@[simp] def os_net_tls_access_tls_cls_app_typed : Int :=
  2

/-- Alien type: Int -/
def os_net_tls_access_tls_cls_session_ctl : AVal :=
  (aRet61 (AVal.int 3))

def os_net_tls_access_tls_cls_session_ctl_int : Int :=
  3

@[simp] def os_net_tls_access_tls_cls_session_ctl_typed : Int :=
  3

/-- Alien type: Int -/
def os_net_tls_access_tls_close_none : AVal :=
  (aRet61 (AVal.int 0))

def os_net_tls_access_tls_close_none_int : Int :=
  0

@[simp] def os_net_tls_access_tls_close_none_typed : Int :=
  0

/-- Alien type: Int -/
def os_net_tls_access_tls_close_auth_eof : AVal :=
  (aRet61 (AVal.int 1))

def os_net_tls_access_tls_close_auth_eof_int : Int :=
  1

@[simp] def os_net_tls_access_tls_close_auth_eof_typed : Int :=
  1

/-- Alien type: Int -/
def os_net_tls_access_tls_close_truncated : AVal :=
  (aRet61 (AVal.int 2))

def os_net_tls_access_tls_close_truncated_int : Int :=
  2

@[simp] def os_net_tls_access_tls_close_truncated_typed : Int :=
  2

/-- Alien type: (x : Int) -> Bool -/
def os_net_tls_access_os_net_tls_flag_p (__xal_var_x : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (let __xal_or := (aFxEq __xal_var_x (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_x (AVal.int 1))))

@[simp] def os_net_tls_access_os_net_tls_flag_p_typed (__xal_var_x : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_x) = (aFxWrap 0))) || (decide ((aFxWrap __xal_var_x) = (aFxWrap 1))))

/-- Alien type: (state : Int) -> Bool -/
def os_net_tls_access_os_net_tls_state_ok (__xal_var_state : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_state) (if aTruth (aFxGe __xal_var_state os_net_tls_access_tls_init) then (aFxLe __xal_var_state os_net_tls_access_tls_scrubbed_abort) else AVal.nil))

@[simp] def os_net_tls_access_os_net_tls_state_ok_typed (__xal_var_state : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_state) >= (aFxWrap os_net_tls_access_tls_init_typed) then (decide ((aFxWrap __xal_var_state) <= (aFxWrap os_net_tls_access_tls_scrubbed_abort_typed))) else false)

/-- Alien type: (state : Int) -> Bool -/
def os_net_tls_access_os_net_tls_terminal_p (__xal_var_state : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_state) (let __xal_or := (aFxEq __xal_var_state os_net_tls_access_tls_closed); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_state os_net_tls_access_tls_scrubbed_abort)))

@[simp] def os_net_tls_access_os_net_tls_terminal_p_typed (__xal_var_state : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_state) = (aFxWrap os_net_tls_access_tls_closed_typed) then true else (decide ((aFxWrap __xal_var_state) = (aFxWrap os_net_tls_access_tls_scrubbed_abort_typed))))

/-- Alien type: (cur_state : Int) -> (next_state : Int) -> (scrubbed : Int) -> Bool -/
def os_net_tls_access_os_net_tls_state_step (__xal_var_cur_45_state : AVal) (__xal_var_next_45_state : AVal) (__xal_var_scrubbed : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cur_45_state) (aGuard (aIn61 __xal_var_next_45_state) (aGuard (aIn61 __xal_var_scrubbed) (if aTruth (aNot (if aTruth (os_net_tls_access_os_net_tls_state_ok __xal_var_cur_45_state) then (if aTruth (os_net_tls_access_os_net_tls_state_ok __xal_var_next_45_state) then (os_net_tls_access_os_net_tls_flag_p __xal_var_scrubbed) else AVal.nil) else AVal.nil)) then AVal.nil else (if aTruth (os_net_tls_access_os_net_tls_terminal_p __xal_var_cur_45_state) then (if aTruth (aFxEq __xal_var_next_45_state __xal_var_cur_45_state) then (aFxEq __xal_var_scrubbed (AVal.int 1)) else AVal.nil) else (if aTruth (if aTruth (os_net_tls_access_os_net_tls_terminal_p __xal_var_next_45_state) then (aNot (aFxEq __xal_var_scrubbed (AVal.int 1))) else AVal.nil) then AVal.nil else (if aTruth (aFxEq __xal_var_cur_45_state os_net_tls_access_tls_init) then (let __xal_or := (aFxEq __xal_var_next_45_state os_net_tls_access_tls_init); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_next_45_state os_net_tls_access_tls_ch_sent); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_next_45_state os_net_tls_access_tls_scrubbed_abort))) else (if aTruth (aFxEq __xal_var_cur_45_state os_net_tls_access_tls_ch_sent) then (let __xal_or := (aFxEq __xal_var_next_45_state os_net_tls_access_tls_ch_sent); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_next_45_state os_net_tls_access_tls_fin_queued); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_next_45_state os_net_tls_access_tls_scrubbed_abort))) else (if aTruth (aFxEq __xal_var_cur_45_state os_net_tls_access_tls_fin_queued) then (let __xal_or := (aFxEq __xal_var_next_45_state os_net_tls_access_tls_fin_queued); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_next_45_state os_net_tls_access_tls_app_ready); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_next_45_state os_net_tls_access_tls_scrubbed_abort))) else (if aTruth (aFxEq __xal_var_cur_45_state os_net_tls_access_tls_app_ready) then (let __xal_or := (aFxEq __xal_var_next_45_state os_net_tls_access_tls_app_ready); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_next_45_state os_net_tls_access_tls_closing); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_next_45_state os_net_tls_access_tls_closed); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_next_45_state os_net_tls_access_tls_scrubbed_abort)))) else (if aTruth (aFxEq __xal_var_cur_45_state os_net_tls_access_tls_closing) then (let __xal_or := (aFxEq __xal_var_next_45_state os_net_tls_access_tls_closing); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_next_45_state os_net_tls_access_tls_closed); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_next_45_state os_net_tls_access_tls_scrubbed_abort))) else AVal.nil)))))))))))

def os_net_tls_access_os_net_tls_state_step_typed (__xal_var_cur_45_state : Int) (__xal_var_next_45_state : Int) (__xal_var_scrubbed : Int) : Bool :=
  (if _h : (!(if _h : (os_net_tls_access_os_net_tls_state_ok_typed __xal_var_cur_45_state) then (if _h : (os_net_tls_access_os_net_tls_state_ok_typed __xal_var_next_45_state) then (os_net_tls_access_os_net_tls_flag_p_typed __xal_var_scrubbed) else false) else false)) then false else (if _h : (os_net_tls_access_os_net_tls_terminal_p_typed __xal_var_cur_45_state) then ((decide ((aFxWrap __xal_var_next_45_state) = (aFxWrap __xal_var_cur_45_state))) && (decide ((aFxWrap __xal_var_scrubbed) = (aFxWrap 1)))) else (if _h : ((os_net_tls_access_os_net_tls_terminal_p_typed __xal_var_next_45_state) && (!(decide ((aFxWrap __xal_var_scrubbed) = (aFxWrap 1))))) then false else (if _h : (aFxWrap __xal_var_cur_45_state) = (aFxWrap os_net_tls_access_tls_init_typed) then (if _h : (aFxWrap __xal_var_next_45_state) = (aFxWrap os_net_tls_access_tls_init_typed) then true else (if _h : (aFxWrap __xal_var_next_45_state) = (aFxWrap os_net_tls_access_tls_ch_sent_typed) then true else (decide ((aFxWrap __xal_var_next_45_state) = (aFxWrap os_net_tls_access_tls_scrubbed_abort_typed))))) else (if _h : (aFxWrap __xal_var_cur_45_state) = (aFxWrap os_net_tls_access_tls_ch_sent_typed) then (if _h : (aFxWrap __xal_var_next_45_state) = (aFxWrap os_net_tls_access_tls_ch_sent_typed) then true else (if _h : (aFxWrap __xal_var_next_45_state) = (aFxWrap os_net_tls_access_tls_fin_queued_typed) then true else (decide ((aFxWrap __xal_var_next_45_state) = (aFxWrap os_net_tls_access_tls_scrubbed_abort_typed))))) else (if _h : (aFxWrap __xal_var_cur_45_state) = (aFxWrap os_net_tls_access_tls_fin_queued_typed) then (if _h : (aFxWrap __xal_var_next_45_state) = (aFxWrap os_net_tls_access_tls_fin_queued_typed) then true else (if _h : (aFxWrap __xal_var_next_45_state) = (aFxWrap os_net_tls_access_tls_app_ready_typed) then true else (decide ((aFxWrap __xal_var_next_45_state) = (aFxWrap os_net_tls_access_tls_scrubbed_abort_typed))))) else (if _h : (aFxWrap __xal_var_cur_45_state) = (aFxWrap os_net_tls_access_tls_app_ready_typed) then (if _h : (aFxWrap __xal_var_next_45_state) = (aFxWrap os_net_tls_access_tls_app_ready_typed) then true else (if _h : (aFxWrap __xal_var_next_45_state) = (aFxWrap os_net_tls_access_tls_closing_typed) then true else (if _h : (aFxWrap __xal_var_next_45_state) = (aFxWrap os_net_tls_access_tls_closed_typed) then true else (decide ((aFxWrap __xal_var_next_45_state) = (aFxWrap os_net_tls_access_tls_scrubbed_abort_typed)))))) else (if _h : (aFxWrap __xal_var_cur_45_state) = (aFxWrap os_net_tls_access_tls_closing_typed) then (if _h : (aFxWrap __xal_var_next_45_state) = (aFxWrap os_net_tls_access_tls_closing_typed) then true else (if _h : (aFxWrap __xal_var_next_45_state) = (aFxWrap os_net_tls_access_tls_closed_typed) then true else (decide ((aFxWrap __xal_var_next_45_state) = (aFxWrap os_net_tls_access_tls_scrubbed_abort_typed))))) else false))))))))

/-- Alien type: (state : Int) -> (hs_verified : Int) -> (pin_or_ca_ok : Int) -> (time_ok : Int) -> Bool -/
def os_net_tls_access_os_net_tls_ready_ok (__xal_var_state : AVal) (__xal_var_hs_45_verified : AVal) (__xal_var_pin_45_or_45_ca_45_ok : AVal) (__xal_var_time_45_ok : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_state) (aGuard (aIn61 __xal_var_hs_45_verified) (aGuard (aIn61 __xal_var_pin_45_or_45_ca_45_ok) (aGuard (aIn61 __xal_var_time_45_ok) (if aTruth (aFxEq __xal_var_state os_net_tls_access_tls_app_ready) then (if aTruth (aFxEq __xal_var_hs_45_verified (AVal.int 1)) then (if aTruth (aFxEq __xal_var_pin_45_or_45_ca_45_ok (AVal.int 1)) then (aFxEq __xal_var_time_45_ok (AVal.int 1)) else AVal.nil) else AVal.nil) else AVal.nil)))))

@[simp] def os_net_tls_access_os_net_tls_ready_ok_typed (__xal_var_state : Int) (__xal_var_hs_45_verified : Int) (__xal_var_pin_45_or_45_ca_45_ok : Int) (__xal_var_time_45_ok : Int) : Bool :=
  ((((decide ((aFxWrap __xal_var_state) = (aFxWrap os_net_tls_access_tls_app_ready_typed))) && (decide ((aFxWrap __xal_var_hs_45_verified) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_pin_45_or_45_ca_45_ok) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_time_45_ok) = (aFxWrap 1))))

/-- Alien type: (state : Int) -> (hs_pending : Int) -> (hs_verified : Int) -> (pin_or_ca_ok : Int) -> (time_ok : Int) -> (auth_eof : Int) -> Bool -/
def os_net_tls_access_os_net_tls_ready_cut_ok (__xal_var_state : AVal) (__xal_var_hs_45_pending : AVal) (__xal_var_hs_45_verified : AVal) (__xal_var_pin_45_or_45_ca_45_ok : AVal) (__xal_var_time_45_ok : AVal) (__xal_var_auth_45_eof : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_state) (aGuard (aIn61 __xal_var_hs_45_pending) (aGuard (aIn61 __xal_var_hs_45_verified) (aGuard (aIn61 __xal_var_pin_45_or_45_ca_45_ok) (aGuard (aIn61 __xal_var_time_45_ok) (aGuard (aIn61 __xal_var_auth_45_eof) (if aTruth (aFxEq __xal_var_state os_net_tls_access_tls_fin_queued) then (if aTruth (aFxEq __xal_var_hs_45_pending (AVal.int 0)) then (if aTruth (aFxEq __xal_var_hs_45_verified (AVal.int 1)) then (if aTruth (aFxEq __xal_var_pin_45_or_45_ca_45_ok (AVal.int 1)) then (if aTruth (aFxEq __xal_var_time_45_ok (AVal.int 1)) then (aFxEq __xal_var_auth_45_eof (AVal.int 0)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))))

@[simp] def os_net_tls_access_os_net_tls_ready_cut_ok_typed (__xal_var_state : Int) (__xal_var_hs_45_pending : Int) (__xal_var_hs_45_verified : Int) (__xal_var_pin_45_or_45_ca_45_ok : Int) (__xal_var_time_45_ok : Int) (__xal_var_auth_45_eof : Int) : Bool :=
  ((((((decide ((aFxWrap __xal_var_state) = (aFxWrap os_net_tls_access_tls_fin_queued_typed))) && (decide ((aFxWrap __xal_var_hs_45_pending) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_hs_45_verified) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_pin_45_or_45_ca_45_ok) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_time_45_ok) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_auth_45_eof) = (aFxWrap 0))))

/-- Alien type: (state : Int) -> (session_ok : Int) -> (key_ok : Int) -> (live_auth_ok : Int) -> (key_scrubbed : Int) -> Bool -/
def os_net_tls_access_os_net_tls_app_tx_ok (__xal_var_state : AVal) (__xal_var_session_45_ok : AVal) (__xal_var_key_45_ok : AVal) (__xal_var_live_45_auth_45_ok : AVal) (__xal_var_key_45_scrubbed : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_state) (aGuard (aIn61 __xal_var_session_45_ok) (aGuard (aIn61 __xal_var_key_45_ok) (aGuard (aIn61 __xal_var_live_45_auth_45_ok) (aGuard (aIn61 __xal_var_key_45_scrubbed) (if aTruth (aFxEq __xal_var_state os_net_tls_access_tls_app_ready) then (if aTruth (aFxEq __xal_var_session_45_ok (AVal.int 1)) then (if aTruth (aFxEq __xal_var_key_45_ok (AVal.int 1)) then (if aTruth (aFxEq __xal_var_live_45_auth_45_ok (AVal.int 1)) then (aFxEq __xal_var_key_45_scrubbed (AVal.int 0)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))

@[simp] def os_net_tls_access_os_net_tls_app_tx_ok_typed (__xal_var_state : Int) (__xal_var_session_45_ok : Int) (__xal_var_key_45_ok : Int) (__xal_var_live_45_auth_45_ok : Int) (__xal_var_key_45_scrubbed : Int) : Bool :=
  (((((decide ((aFxWrap __xal_var_state) = (aFxWrap os_net_tls_access_tls_app_ready_typed))) && (decide ((aFxWrap __xal_var_session_45_ok) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_key_45_ok) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_live_45_auth_45_ok) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_key_45_scrubbed) = (aFxWrap 0))))

/-- Alien type: (state : Int) -> (session_ok : Int) -> (key_ok : Int) -> (live_auth_ok : Int) -> (key_scrubbed : Int) -> Bool -/
def os_net_tls_access_os_net_tls_app_rx_ok (__xal_var_state : AVal) (__xal_var_session_45_ok : AVal) (__xal_var_key_45_ok : AVal) (__xal_var_live_45_auth_45_ok : AVal) (__xal_var_key_45_scrubbed : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_state) (aGuard (aIn61 __xal_var_session_45_ok) (aGuard (aIn61 __xal_var_key_45_ok) (aGuard (aIn61 __xal_var_live_45_auth_45_ok) (aGuard (aIn61 __xal_var_key_45_scrubbed) (if aTruth (aFxEq __xal_var_state os_net_tls_access_tls_app_ready) then (if aTruth (aFxEq __xal_var_session_45_ok (AVal.int 1)) then (if aTruth (aFxEq __xal_var_key_45_ok (AVal.int 1)) then (if aTruth (aFxEq __xal_var_live_45_auth_45_ok (AVal.int 1)) then (aFxEq __xal_var_key_45_scrubbed (AVal.int 0)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))

@[simp] def os_net_tls_access_os_net_tls_app_rx_ok_typed (__xal_var_state : Int) (__xal_var_session_45_ok : Int) (__xal_var_key_45_ok : Int) (__xal_var_live_45_auth_45_ok : Int) (__xal_var_key_45_scrubbed : Int) : Bool :=
  (((((decide ((aFxWrap __xal_var_state) = (aFxWrap os_net_tls_access_tls_app_ready_typed))) && (decide ((aFxWrap __xal_var_session_45_ok) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_key_45_ok) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_live_45_auth_45_ok) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_key_45_scrubbed) = (aFxWrap 0))))

/-- Alien type: (state : Int) -> (auth_close_notify : Int) -> (tcp_fin : Int) -> (rem_ct_len : Int) -> Int -/
def os_net_tls_access_os_net_tls_close_classify (__xal_var_state : AVal) (__xal_var_auth_45_close_45_notify : AVal) (__xal_var_tcp_45_fin : AVal) (__xal_var_rem_45_ct_45_len : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_state) (aGuard (aIn61 __xal_var_auth_45_close_45_notify) (aGuard (aIn61 __xal_var_tcp_45_fin) (aGuard (aIn61 __xal_var_rem_45_ct_45_len) (aRet61 (if aTruth (aNot (if aTruth (os_net_tls_access_os_net_tls_state_ok __xal_var_state) then (if aTruth (os_net_tls_access_os_net_tls_flag_p __xal_var_auth_45_close_45_notify) then (if aTruth (os_net_tls_access_os_net_tls_flag_p __xal_var_tcp_45_fin) then (aFxGe __xal_var_rem_45_ct_45_len (AVal.int 0)) else AVal.nil) else AVal.nil) else AVal.nil)) then os_net_tls_access_tls_close_truncated else (if aTruth (if aTruth (aFxEq __xal_var_auth_45_close_45_notify (AVal.int 0)) then (aFxEq __xal_var_tcp_45_fin (AVal.int 0)) else AVal.nil) then os_net_tls_access_tls_close_none else (if aTruth (if aTruth (let __xal_or := (aFxEq __xal_var_state os_net_tls_access_tls_app_ready); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_state os_net_tls_access_tls_closing)) then (if aTruth (aFxEq __xal_var_auth_45_close_45_notify (AVal.int 1)) then (aFxEq __xal_var_rem_45_ct_45_len (AVal.int 0)) else AVal.nil) else AVal.nil) then os_net_tls_access_tls_close_auth_eof else os_net_tls_access_tls_close_truncated))))))))

def os_net_tls_access_os_net_tls_close_classify_typed (__xal_var_state : Int) (__xal_var_auth_45_close_45_notify : Int) (__xal_var_tcp_45_fin : Int) (__xal_var_rem_45_ct_45_len : Int) : Int :=
  (if _h : (!(if _h : (os_net_tls_access_os_net_tls_state_ok_typed __xal_var_state) then (if _h : (os_net_tls_access_os_net_tls_flag_p_typed __xal_var_auth_45_close_45_notify) then (if _h : (os_net_tls_access_os_net_tls_flag_p_typed __xal_var_tcp_45_fin) then (decide ((aFxWrap __xal_var_rem_45_ct_45_len) >= (aFxWrap 0))) else false) else false) else false)) then os_net_tls_access_tls_close_truncated_typed else (if _h : ((decide ((aFxWrap __xal_var_auth_45_close_45_notify) = (aFxWrap 0))) && (decide ((aFxWrap __xal_var_tcp_45_fin) = (aFxWrap 0)))) then os_net_tls_access_tls_close_none_typed else (if _h : (((if _h : (aFxWrap __xal_var_state) = (aFxWrap os_net_tls_access_tls_app_ready_typed) then true else (decide ((aFxWrap __xal_var_state) = (aFxWrap os_net_tls_access_tls_closing_typed)))) && (decide ((aFxWrap __xal_var_auth_45_close_45_notify) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_rem_45_ct_45_len) = (aFxWrap 0)))) then os_net_tls_access_tls_close_auth_eof_typed else os_net_tls_access_tls_close_truncated_typed)))

/-- Alien type: (state : Int) -> (auth_close_notify : Int) -> (tcp_fin : Int) -> Bool -/
def os_net_tls_access_os_net_tls_close_ok (__xal_var_state : AVal) (__xal_var_auth_45_close_45_notify : AVal) (__xal_var_tcp_45_fin : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_state) (aGuard (aIn61 __xal_var_auth_45_close_45_notify) (aGuard (aIn61 __xal_var_tcp_45_fin) (if aTruth (os_net_tls_access_os_net_tls_flag_p __xal_var_auth_45_close_45_notify) then (if aTruth (os_net_tls_access_os_net_tls_flag_p __xal_var_tcp_45_fin) then (if aTruth (let __xal_or := (aFxEq __xal_var_state os_net_tls_access_tls_app_ready); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_state os_net_tls_access_tls_closing)) then (aFxEq __xal_var_auth_45_close_45_notify (AVal.int 1)) else AVal.nil) else AVal.nil) else AVal.nil))))

@[simp] def os_net_tls_access_os_net_tls_close_ok_typed (__xal_var_state : Int) (__xal_var_auth_45_close_45_notify : Int) (__xal_var_tcp_45_fin : Int) : Bool :=
  (if _h : (os_net_tls_access_os_net_tls_flag_p_typed __xal_var_auth_45_close_45_notify) then (if _h : (os_net_tls_access_os_net_tls_flag_p_typed __xal_var_tcp_45_fin) then (if _h : (if _h : (aFxWrap __xal_var_state) = (aFxWrap os_net_tls_access_tls_app_ready_typed) then true else (decide ((aFxWrap __xal_var_state) = (aFxWrap os_net_tls_access_tls_closing_typed)))) then (decide ((aFxWrap __xal_var_auth_45_close_45_notify) = (aFxWrap 1))) else false) else false) else false)

/-- Alien type: (seq : Int) -> (aead_limit : Int) -> Bool -/
def os_net_tls_access_os_net_tls_seq_ok (__xal_var_seq : AVal) (__xal_var_aead_45_limit : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_seq) (aGuard (aIn61 __xal_var_aead_45_limit) (if aTruth (aFxGe __xal_var_seq (AVal.int 0)) then (if aTruth (aFxGe __xal_var_aead_45_limit (AVal.int 1)) then (if aTruth (aFxLe __xal_var_aead_45_limit os_net_tls_access_tls_aead_limit_chacha) then (aFxLt __xal_var_seq __xal_var_aead_45_limit) else AVal.nil) else AVal.nil) else AVal.nil)))

@[simp] def os_net_tls_access_os_net_tls_seq_ok_typed (__xal_var_seq : Int) (__xal_var_aead_45_limit : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_seq) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_aead_45_limit) >= (aFxWrap 1) then (if _h : (aFxWrap __xal_var_aead_45_limit) <= (aFxWrap os_net_tls_access_tls_aead_limit_chacha_typed) then (decide ((aFxWrap __xal_var_seq) < (aFxWrap __xal_var_aead_45_limit))) else false) else false) else false)

/-- Alien type: (seq : Int) -> (aead_limit : Int) -> Bool -/
def os_net_tls_access_os_net_tls_seq_limit_ok (__xal_var_seq : AVal) (__xal_var_aead_45_limit : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_seq) (aGuard (aIn61 __xal_var_aead_45_limit) (os_net_tls_access_os_net_tls_seq_ok __xal_var_seq __xal_var_aead_45_limit)))

@[simp] def os_net_tls_access_os_net_tls_seq_limit_ok_typed (__xal_var_seq : Int) (__xal_var_aead_45_limit : Int) : Bool :=
  (os_net_tls_access_os_net_tls_seq_ok_typed __xal_var_seq __xal_var_aead_45_limit)

/-- Alien type: (cert_not_before : Int) -> (cert_not_after : Int) -> (interval_lo_ms : Int) -> (interval_hi_ms : Int) -> (time_quality : Int) -> Bool -/
def os_net_tls_access_os_net_tls_chain_time_ok (__xal_var_cert_45_not_45_before : AVal) (__xal_var_cert_45_not_45_after : AVal) (__xal_var_interval_45_lo_45_ms : AVal) (__xal_var_interval_45_hi_45_ms : AVal) (__xal_var_time_45_quality : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cert_45_not_45_before) (aGuard (aIn61 __xal_var_cert_45_not_45_after) (aGuard (aIn61 __xal_var_interval_45_lo_45_ms) (aGuard (aIn61 __xal_var_interval_45_hi_45_ms) (aGuard (aIn61 __xal_var_time_45_quality) (if aTruth (aFxEq __xal_var_time_45_quality os_net_tls_access_tls_min_time_quality) then (if aTruth (aFxGe __xal_var_cert_45_not_45_before (AVal.int 0)) then (if aTruth (aFxLe __xal_var_cert_45_not_45_before __xal_var_cert_45_not_45_after) then (if aTruth (aFxLe __xal_var_cert_45_not_45_after os_net_tls_access_tls_max_id) then (if aTruth (aFxGe __xal_var_interval_45_lo_45_ms (AVal.int 0)) then (if aTruth (aFxLe __xal_var_interval_45_lo_45_ms __xal_var_interval_45_hi_45_ms) then (if aTruth (aFxLe __xal_var_interval_45_hi_45_ms os_net_tls_access_tls_max_id) then (if aTruth (aFxLe __xal_var_cert_45_not_45_before __xal_var_interval_45_lo_45_ms) then (aFxLe __xal_var_interval_45_hi_45_ms __xal_var_cert_45_not_45_after) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))

def os_net_tls_access_os_net_tls_chain_time_ok_typed (__xal_var_cert_45_not_45_before : Int) (__xal_var_cert_45_not_45_after : Int) (__xal_var_interval_45_lo_45_ms : Int) (__xal_var_interval_45_hi_45_ms : Int) (__xal_var_time_45_quality : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_time_45_quality) = (aFxWrap os_net_tls_access_tls_min_time_quality_typed) then (if _h : (aFxWrap __xal_var_cert_45_not_45_before) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_cert_45_not_45_before) <= (aFxWrap __xal_var_cert_45_not_45_after) then (if _h : (aFxWrap __xal_var_cert_45_not_45_after) <= (aFxWrap os_net_tls_access_tls_max_id_typed) then (if _h : (aFxWrap __xal_var_interval_45_lo_45_ms) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_interval_45_lo_45_ms) <= (aFxWrap __xal_var_interval_45_hi_45_ms) then (if _h : (aFxWrap __xal_var_interval_45_hi_45_ms) <= (aFxWrap os_net_tls_access_tls_max_id_typed) then (if _h : (aFxWrap __xal_var_cert_45_not_45_before) <= (aFxWrap __xal_var_interval_45_lo_45_ms) then (decide ((aFxWrap __xal_var_interval_45_hi_45_ms) <= (aFxWrap __xal_var_cert_45_not_45_after))) else false) else false) else false) else false) else false) else false) else false) else false)

/-- Alien type: (cert_not_before : Int) -> (cert_not_after : Int) -> (t_lo : Int) -> (t_hi : Int) -> (trust_ok : Int) -> Bool -/
def os_net_tls_access_os_net_tls_cert_interval_ok (__xal_var_cert_45_not_45_before : AVal) (__xal_var_cert_45_not_45_after : AVal) (__xal_var_t_45_lo : AVal) (__xal_var_t_45_hi : AVal) (__xal_var_trust_45_ok : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cert_45_not_45_before) (aGuard (aIn61 __xal_var_cert_45_not_45_after) (aGuard (aIn61 __xal_var_t_45_lo) (aGuard (aIn61 __xal_var_t_45_hi) (aGuard (aIn61 __xal_var_trust_45_ok) (os_net_tls_access_os_net_tls_chain_time_ok __xal_var_cert_45_not_45_before __xal_var_cert_45_not_45_after __xal_var_t_45_lo __xal_var_t_45_hi __xal_var_trust_45_ok))))))

@[simp] def os_net_tls_access_os_net_tls_cert_interval_ok_typed (__xal_var_cert_45_not_45_before : Int) (__xal_var_cert_45_not_45_after : Int) (__xal_var_t_45_lo : Int) (__xal_var_t_45_hi : Int) (__xal_var_trust_45_ok : Int) : Bool :=
  (os_net_tls_access_os_net_tls_chain_time_ok_typed __xal_var_cert_45_not_45_before __xal_var_cert_45_not_45_after __xal_var_t_45_lo __xal_var_t_45_hi __xal_var_trust_45_ok)

/-- Alien type: (peer_ku_pending : Int) -> (tx_uncommitted_cipher_len : Int) -> (sealing_ku : Int) -> Bool -/
def os_net_tls_access_os_net_tls_ku_order_ok (__xal_var_peer_45_ku_45_pending : AVal) (__xal_var_tx_45_uncommitted_45_cipher_45_len : AVal) (__xal_var_sealing_45_ku : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_peer_45_ku_45_pending) (aGuard (aIn61 __xal_var_tx_45_uncommitted_45_cipher_45_len) (aGuard (aIn61 __xal_var_sealing_45_ku) (if aTruth (os_net_tls_access_os_net_tls_flag_p __xal_var_peer_45_ku_45_pending) then (if aTruth (os_net_tls_access_os_net_tls_flag_p __xal_var_sealing_45_ku) then (if aTruth (aFxEq __xal_var_tx_45_uncommitted_45_cipher_45_len (AVal.int 0)) then (let __xal_or := (aFxEq __xal_var_peer_45_ku_45_pending (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_sealing_45_ku (AVal.int 1))) else AVal.nil) else AVal.nil) else AVal.nil))))

@[simp] def os_net_tls_access_os_net_tls_ku_order_ok_typed (__xal_var_peer_45_ku_45_pending : Int) (__xal_var_tx_45_uncommitted_45_cipher_45_len : Int) (__xal_var_sealing_45_ku : Int) : Bool :=
  (if _h : (os_net_tls_access_os_net_tls_flag_p_typed __xal_var_peer_45_ku_45_pending) then (if _h : (os_net_tls_access_os_net_tls_flag_p_typed __xal_var_sealing_45_ku) then (if _h : (aFxWrap __xal_var_tx_45_uncommitted_45_cipher_45_len) = (aFxWrap 0) then ((decide ((aFxWrap __xal_var_peer_45_ku_45_pending) = (aFxWrap 0))) || (decide ((aFxWrap __xal_var_sealing_45_ku) = (aFxWrap 1)))) else false) else false) else false)

/-- Alien type: (tx_class : Int) -> (conn_ready : Int) -> Bool -/
def os_net_tls_access_os_net_tls_tx_drain_ok (__xal_var_tx_45_class : AVal) (__xal_var_conn_45_ready : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_tx_45_class) (aGuard (aIn61 __xal_var_conn_45_ready) (if aTruth (os_net_tls_access_os_net_tls_flag_p __xal_var_conn_45_ready) then (if aTruth (aFxEq __xal_var_tx_45_class os_net_tls_access_tls_cls_hs) then (aFxEq __xal_var_conn_45_ready (AVal.int 0)) else (if aTruth (let __xal_or := (aFxEq __xal_var_tx_45_class os_net_tls_access_tls_cls_app); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_tx_45_class os_net_tls_access_tls_cls_session_ctl)) then (aFxEq __xal_var_conn_45_ready (AVal.int 1)) else AVal.nil)) else AVal.nil)))

def os_net_tls_access_os_net_tls_tx_drain_ok_typed (__xal_var_tx_45_class : Int) (__xal_var_conn_45_ready : Int) : Bool :=
  (if _h : (os_net_tls_access_os_net_tls_flag_p_typed __xal_var_conn_45_ready) then (if _h : (aFxWrap __xal_var_tx_45_class) = (aFxWrap os_net_tls_access_tls_cls_hs_typed) then (decide ((aFxWrap __xal_var_conn_45_ready) = (aFxWrap 0))) else (if _h : (if _h : (aFxWrap __xal_var_tx_45_class) = (aFxWrap os_net_tls_access_tls_cls_app_typed) then true else (decide ((aFxWrap __xal_var_tx_45_class) = (aFxWrap os_net_tls_access_tls_cls_session_ctl_typed)))) then (decide ((aFxWrap __xal_var_conn_45_ready) = (aFxWrap 1))) else false)) else false)

/-- Alien type: (cls_a : Int) -> (cls_b : Int) -> Bool -/
def os_net_tls_access_os_net_tls_tx_homogeneous_ok (__xal_var_cls_45_a : AVal) (__xal_var_cls_45_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cls_45_a) (aGuard (aIn61 __xal_var_cls_45_b) (if aTruth (aFxGe __xal_var_cls_45_a os_net_tls_access_tls_cls_hs) then (if aTruth (aFxLe __xal_var_cls_45_a os_net_tls_access_tls_cls_session_ctl) then (aFxEq __xal_var_cls_45_a __xal_var_cls_45_b) else AVal.nil) else AVal.nil)))

@[simp] def os_net_tls_access_os_net_tls_tx_homogeneous_ok_typed (__xal_var_cls_45_a : Int) (__xal_var_cls_45_b : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_cls_45_a) >= (aFxWrap os_net_tls_access_tls_cls_hs_typed) then (if _h : (aFxWrap __xal_var_cls_45_a) <= (aFxWrap os_net_tls_access_tls_cls_session_ctl_typed) then (decide ((aFxWrap __xal_var_cls_45_a) = (aFxWrap __xal_var_cls_45_b))) else false) else false)

/-- Alien type: (next_state : Int) -> (scrubbed : Int) -> Bool -/
def os_net_tls_access_os_net_tls_scrub_ok (__xal_var_next_45_state : AVal) (__xal_var_scrubbed : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_next_45_state) (aGuard (aIn61 __xal_var_scrubbed) (if aTruth (os_net_tls_access_os_net_tls_state_ok __xal_var_next_45_state) then (if aTruth (os_net_tls_access_os_net_tls_flag_p __xal_var_scrubbed) then (let __xal_or := (aNot (os_net_tls_access_os_net_tls_terminal_p __xal_var_next_45_state)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_scrubbed (AVal.int 1))) else AVal.nil) else AVal.nil)))

@[simp] def os_net_tls_access_os_net_tls_scrub_ok_typed (__xal_var_next_45_state : Int) (__xal_var_scrubbed : Int) : Bool :=
  (if _h : (os_net_tls_access_os_net_tls_state_ok_typed __xal_var_next_45_state) then (if _h : (os_net_tls_access_os_net_tls_flag_p_typed __xal_var_scrubbed) then ((!(os_net_tls_access_os_net_tls_terminal_p_typed __xal_var_next_45_state)) || (decide ((aFxWrap __xal_var_scrubbed) = (aFxWrap 1)))) else false) else false)

/-- Alien type: (invalidated : Int) -> (fatal_err : Int) -> (next_state : Int) -> (scrubbed : Int) -> (wire_alert_bytes : Int) -> Bool -/
def os_net_tls_access_os_net_tls_abort_scrub_ok (__xal_var_invalidated : AVal) (__xal_var_fatal_45_err : AVal) (__xal_var_next_45_state : AVal) (__xal_var_scrubbed : AVal) (__xal_var_wire_45_alert_45_bytes : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_invalidated) (aGuard (aIn61 __xal_var_fatal_45_err) (aGuard (aIn61 __xal_var_next_45_state) (aGuard (aIn61 __xal_var_scrubbed) (aGuard (aIn61 __xal_var_wire_45_alert_45_bytes) (if aTruth (os_net_tls_access_os_net_tls_flag_p __xal_var_invalidated) then (if aTruth (os_net_tls_access_os_net_tls_flag_p __xal_var_fatal_45_err) then (if aTruth (os_net_tls_access_os_net_tls_state_ok __xal_var_next_45_state) then (if aTruth (os_net_tls_access_os_net_tls_flag_p __xal_var_scrubbed) then (if aTruth (aFxGe __xal_var_wire_45_alert_45_bytes (AVal.int 0)) then (if aTruth (let __xal_or := (aFxEq __xal_var_invalidated (AVal.int 1)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_fatal_45_err (AVal.int 1))) then (if aTruth (aFxEq __xal_var_next_45_state os_net_tls_access_tls_scrubbed_abort) then (if aTruth (aFxEq __xal_var_scrubbed (AVal.int 1)) then (aFxEq __xal_var_wire_45_alert_45_bytes (AVal.int 0)) else AVal.nil) else AVal.nil) else (os_net_tls_access_os_net_tls_scrub_ok __xal_var_next_45_state __xal_var_scrubbed)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))

def os_net_tls_access_os_net_tls_abort_scrub_ok_typed (__xal_var_invalidated : Int) (__xal_var_fatal_45_err : Int) (__xal_var_next_45_state : Int) (__xal_var_scrubbed : Int) (__xal_var_wire_45_alert_45_bytes : Int) : Bool :=
  (if _h : (os_net_tls_access_os_net_tls_flag_p_typed __xal_var_invalidated) then (if _h : (os_net_tls_access_os_net_tls_flag_p_typed __xal_var_fatal_45_err) then (if _h : (os_net_tls_access_os_net_tls_state_ok_typed __xal_var_next_45_state) then (if _h : (os_net_tls_access_os_net_tls_flag_p_typed __xal_var_scrubbed) then (if _h : (aFxWrap __xal_var_wire_45_alert_45_bytes) >= (aFxWrap 0) then (if _h : ((decide ((aFxWrap __xal_var_invalidated) = (aFxWrap 1))) || (decide ((aFxWrap __xal_var_fatal_45_err) = (aFxWrap 1)))) then (((decide ((aFxWrap __xal_var_next_45_state) = (aFxWrap os_net_tls_access_tls_scrubbed_abort_typed))) && (decide ((aFxWrap __xal_var_scrubbed) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_wire_45_alert_45_bytes) = (aFxWrap 0)))) else (os_net_tls_access_os_net_tls_scrub_ok_typed __xal_var_next_45_state __xal_var_scrubbed)) else false) else false) else false) else false) else false)

/-- Alien type: (orderly_close_auth : Int) -> (cap_live : Int) -> (lease_ok : Int) -> (quarantined : Int) -> (ifc_epoch_match : Int) -> (alert_queued : Int) -> Bool -/
def os_net_tls_access_os_net_tls_alert_post_ok (__xal_var_orderly_45_close_45_auth : AVal) (__xal_var_cap_45_live : AVal) (__xal_var_lease_45_ok : AVal) (__xal_var_quarantined : AVal) (__xal_var_ifc_45_epoch_45_match : AVal) (__xal_var_alert_45_queued : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_orderly_45_close_45_auth) (aGuard (aIn61 __xal_var_cap_45_live) (aGuard (aIn61 __xal_var_lease_45_ok) (aGuard (aIn61 __xal_var_quarantined) (aGuard (aIn61 __xal_var_ifc_45_epoch_45_match) (aGuard (aIn61 __xal_var_alert_45_queued) (if aTruth (os_net_tls_access_os_net_tls_flag_p __xal_var_orderly_45_close_45_auth) then (if aTruth (os_net_tls_access_os_net_tls_flag_p __xal_var_cap_45_live) then (if aTruth (os_net_tls_access_os_net_tls_flag_p __xal_var_lease_45_ok) then (if aTruth (os_net_tls_access_os_net_tls_flag_p __xal_var_quarantined) then (if aTruth (os_net_tls_access_os_net_tls_flag_p __xal_var_ifc_45_epoch_45_match) then (if aTruth (os_net_tls_access_os_net_tls_flag_p __xal_var_alert_45_queued) then (if aTruth (aFxEq __xal_var_orderly_45_close_45_auth (AVal.int 1)) then (if aTruth (aFxEq __xal_var_cap_45_live (AVal.int 1)) then (if aTruth (aFxEq __xal_var_lease_45_ok (AVal.int 1)) then (if aTruth (aFxEq __xal_var_quarantined (AVal.int 0)) then (if aTruth (aFxEq __xal_var_ifc_45_epoch_45_match (AVal.int 1)) then (aFxEq __xal_var_alert_45_queued (AVal.int 1)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))))

def os_net_tls_access_os_net_tls_alert_post_ok_typed (__xal_var_orderly_45_close_45_auth : Int) (__xal_var_cap_45_live : Int) (__xal_var_lease_45_ok : Int) (__xal_var_quarantined : Int) (__xal_var_ifc_45_epoch_45_match : Int) (__xal_var_alert_45_queued : Int) : Bool :=
  (if _h : (os_net_tls_access_os_net_tls_flag_p_typed __xal_var_orderly_45_close_45_auth) then (if _h : (os_net_tls_access_os_net_tls_flag_p_typed __xal_var_cap_45_live) then (if _h : (os_net_tls_access_os_net_tls_flag_p_typed __xal_var_lease_45_ok) then (if _h : (os_net_tls_access_os_net_tls_flag_p_typed __xal_var_quarantined) then (if _h : (os_net_tls_access_os_net_tls_flag_p_typed __xal_var_ifc_45_epoch_45_match) then (if _h : (os_net_tls_access_os_net_tls_flag_p_typed __xal_var_alert_45_queued) then (if _h : (aFxWrap __xal_var_orderly_45_close_45_auth) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_cap_45_live) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_lease_45_ok) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_quarantined) = (aFxWrap 0) then (if _h : (aFxWrap __xal_var_ifc_45_epoch_45_match) = (aFxWrap 1) then (decide ((aFxWrap __xal_var_alert_45_queued) = (aFxWrap 1))) else false) else false) else false) else false) else false) else false) else false) else false) else false) else false) else false)

end OsNetTlsNativeExtracted
