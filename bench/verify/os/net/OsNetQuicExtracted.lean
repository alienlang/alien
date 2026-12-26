-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace OsNetQuicExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

/-- Alien type: Int -/
def os_net_quic_access_quic_space_initial : AVal :=
  (aRet61 (AVal.int 0))

def os_net_quic_access_quic_space_initial_int : Int :=
  0

@[simp] def os_net_quic_access_quic_space_initial_typed : Int :=
  0

/-- Alien type: Int -/
def os_net_quic_access_quic_space_1rtt : AVal :=
  (aRet61 (AVal.int 2))

def os_net_quic_access_quic_space_1rtt_int : Int :=
  2

@[simp] def os_net_quic_access_quic_space_1rtt_typed : Int :=
  2

/-- Alien type: Int -/
def os_net_quic_access_quic_state_init : AVal :=
  (aRet61 (AVal.int 0))

def os_net_quic_access_quic_state_init_int : Int :=
  0

@[simp] def os_net_quic_access_quic_state_init_typed : Int :=
  0

/-- Alien type: Int -/
def os_net_quic_access_quic_state_initial_sent : AVal :=
  (aRet61 (AVal.int 1))

def os_net_quic_access_quic_state_initial_sent_int : Int :=
  1

@[simp] def os_net_quic_access_quic_state_initial_sent_typed : Int :=
  1

/-- Alien type: Int -/
def os_net_quic_access_quic_state_established : AVal :=
  (aRet61 (AVal.int 3))

def os_net_quic_access_quic_state_established_int : Int :=
  3

@[simp] def os_net_quic_access_quic_state_established_typed : Int :=
  3

/-- Alien type: Int -/
def os_net_quic_access_quic_state_closing : AVal :=
  (aRet61 (AVal.int 4))

def os_net_quic_access_quic_state_closing_int : Int :=
  4

@[simp] def os_net_quic_access_quic_state_closing_typed : Int :=
  4

/-- Alien type: Int -/
def os_net_quic_access_quic_state_closed : AVal :=
  (aRet61 (AVal.int 5))

def os_net_quic_access_quic_state_closed_int : Int :=
  5

@[simp] def os_net_quic_access_quic_state_closed_typed : Int :=
  5

/-- Alien type: Int -/
def os_net_quic_access_quic_rx_disp_reject : AVal :=
  (aRet61 (AVal.int 0))

def os_net_quic_access_quic_rx_disp_reject_int : Int :=
  0

@[simp] def os_net_quic_access_quic_rx_disp_reject_typed : Int :=
  0

/-- Alien type: Int -/
def os_net_quic_access_quic_rx_disp_cur : AVal :=
  (aRet61 (AVal.int 1))

def os_net_quic_access_quic_rx_disp_cur_int : Int :=
  1

@[simp] def os_net_quic_access_quic_rx_disp_cur_typed : Int :=
  1

/-- Alien type: Int -/
def os_net_quic_access_quic_rx_disp_prev : AVal :=
  (aRet61 (AVal.int 2))

def os_net_quic_access_quic_rx_disp_prev_int : Int :=
  2

@[simp] def os_net_quic_access_quic_rx_disp_prev_typed : Int :=
  2

/-- Alien type: Int -/
def os_net_quic_access_quic_rx_disp_cand : AVal :=
  (aRet61 (AVal.int 3))

def os_net_quic_access_quic_rx_disp_cand_int : Int :=
  3

@[simp] def os_net_quic_access_quic_rx_disp_cand_typed : Int :=
  3

/-- Alien type: Int -/
def os_net_quic_access_quic_max_pn : AVal :=
  (aRet61 (AVal.int 4503599627370495))

def os_net_quic_access_quic_max_pn_int : Int :=
  4503599627370495

@[simp] def os_net_quic_access_quic_max_pn_typed : Int :=
  4503599627370495

/-- Alien type: Int -/
def os_net_quic_access_quic_replay_window : AVal :=
  (aRet61 (AVal.int 64))

def os_net_quic_access_quic_replay_window_int : Int :=
  64

@[simp] def os_net_quic_access_quic_replay_window_typed : Int :=
  64

/-- Alien type: Int -/
def os_net_quic_access_quic_initial_min_dgram : AVal :=
  (aRet61 (AVal.int 1200))

def os_net_quic_access_quic_initial_min_dgram_int : Int :=
  1200

@[simp] def os_net_quic_access_quic_initial_min_dgram_typed : Int :=
  1200

/-- Alien type: Int -/
def os_net_quic_access_quic_pre_ver_initial_budget : AVal :=
  (aRet61 (AVal.int 16384))

def os_net_quic_access_quic_pre_ver_initial_budget_int : Int :=
  16384

@[simp] def os_net_quic_access_quic_pre_ver_initial_budget_typed : Int :=
  16384

/-- Alien type: Int -/
def os_net_quic_access_quic_pre_ver_hs_budget : AVal :=
  (aRet61 (AVal.int 8192))

def os_net_quic_access_quic_pre_ver_hs_budget_int : Int :=
  8192

@[simp] def os_net_quic_access_quic_pre_ver_hs_budget_typed : Int :=
  8192

/-- Alien type: Int -/
def os_net_quic_access_quic_max_pto_probes : AVal :=
  (aRet61 (AVal.int 6))

def os_net_quic_access_quic_max_pto_probes_int : Int :=
  6

@[simp] def os_net_quic_access_quic_max_pto_probes_typed : Int :=
  6

/-- Alien type: Int -/
def os_net_quic_access_quic_pto_max_ms : AVal :=
  (aRet61 (AVal.int 60000))

def os_net_quic_access_quic_pto_max_ms_int : Int :=
  60000

@[simp] def os_net_quic_access_quic_pto_max_ms_typed : Int :=
  60000

/-- Alien type: Int -/
def os_net_quic_access_quic_local_max_data : AVal :=
  (aRet61 (AVal.int 2097152))

def os_net_quic_access_quic_local_max_data_int : Int :=
  2097152

@[simp] def os_net_quic_access_quic_local_max_data_typed : Int :=
  2097152

/-- Alien type: Int -/
def os_net_quic_access_quic_local_stream_max_data : AVal :=
  (aRet61 (AVal.int 262144))

def os_net_quic_access_quic_local_stream_max_data_int : Int :=
  262144

@[simp] def os_net_quic_access_quic_local_stream_max_data_typed : Int :=
  262144

/-- Alien type: Int -/
def os_net_quic_access_quic_max_bidi_streams : AVal :=
  (aRet61 (AVal.int 8))

def os_net_quic_access_quic_max_bidi_streams_int : Int :=
  8

@[simp] def os_net_quic_access_quic_max_bidi_streams_typed : Int :=
  8

/-- Alien type: Int -/
def os_net_quic_access_quic_max_crit_uni_streams : AVal :=
  (aRet61 (AVal.int 3))

def os_net_quic_access_quic_max_crit_uni_streams_int : Int :=
  3

@[simp] def os_net_quic_access_quic_max_crit_uni_streams_typed : Int :=
  3

/-- Alien type: Int -/
def os_net_quic_access_quic_max_unknown_uni_streams : AVal :=
  (aRet61 (AVal.int 4))

def os_net_quic_access_quic_max_unknown_uni_streams_int : Int :=
  4

@[simp] def os_net_quic_access_quic_max_unknown_uni_streams_typed : Int :=
  4

/-- Alien type: Int -/
def os_net_quic_access_quic_aead_limit_chacha : AVal :=
  (aRet61 (AVal.int 281474976710655))

def os_net_quic_access_quic_aead_limit_chacha_int : Int :=
  281474976710655

@[simp] def os_net_quic_access_quic_aead_limit_chacha_typed : Int :=
  281474976710655

/-- Alien type: Int -/
def os_net_quic_access_quic_aead_fail_limit : AVal :=
  (aRet61 (AVal.int 1024))

def os_net_quic_access_quic_aead_fail_limit_int : Int :=
  1024

@[simp] def os_net_quic_access_quic_aead_fail_limit_typed : Int :=
  1024

/-- Alien type: Int -/
def os_net_quic_access_quic_prev_key_max_pkts : AVal :=
  (aRet61 (AVal.int 64))

def os_net_quic_access_quic_prev_key_max_pkts_int : Int :=
  64

@[simp] def os_net_quic_access_quic_prev_key_max_pkts_typed : Int :=
  64

/-- Alien type: Int -/
def os_net_quic_access_quic_stateless_reset_min_len : AVal :=
  (aRet61 (AVal.int 21))

def os_net_quic_access_quic_stateless_reset_min_len_int : Int :=
  21

@[simp] def os_net_quic_access_quic_stateless_reset_min_len_typed : Int :=
  21

/-- Alien type: (x : Int) -> Bool -/
def os_net_quic_access_os_net_quic_flag_p (__xal_var_x : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (let __xal_or := (aFxEq __xal_var_x (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_x (AVal.int 1))))

@[simp] def os_net_quic_access_os_net_quic_flag_p_typed (__xal_var_x : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_x) = (aFxWrap 0))) || (decide ((aFxWrap __xal_var_x) = (aFxWrap 1))))

/-- Alien type: (space : Int) -> Bool -/
def os_net_quic_access_os_net_quic_space_ok (__xal_var_space : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_space) (if aTruth (aFxGe __xal_var_space os_net_quic_access_quic_space_initial) then (aFxLe __xal_var_space os_net_quic_access_quic_space_1rtt) else AVal.nil))

@[simp] def os_net_quic_access_os_net_quic_space_ok_typed (__xal_var_space : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_space) >= (aFxWrap os_net_quic_access_quic_space_initial_typed) then (decide ((aFxWrap __xal_var_space) <= (aFxWrap os_net_quic_access_quic_space_1rtt_typed))) else false)

/-- Alien type: (state : Int) -> Bool -/
def os_net_quic_access_os_net_quic_state_ok (__xal_var_state : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_state) (if aTruth (aFxGe __xal_var_state os_net_quic_access_quic_state_init) then (aFxLe __xal_var_state os_net_quic_access_quic_state_closed) else AVal.nil))

@[simp] def os_net_quic_access_os_net_quic_state_ok_typed (__xal_var_state : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_state) >= (aFxWrap os_net_quic_access_quic_state_init_typed) then (decide ((aFxWrap __xal_var_state) <= (aFxWrap os_net_quic_access_quic_state_closed_typed))) else false)

/-- Alien type: (pn : Int) -> Bool -/
def os_net_quic_access_os_net_quic_pn_valid_p (__xal_var_pn : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pn) (if aTruth (aFxGe __xal_var_pn (AVal.int 0)) then (aFxLt __xal_var_pn os_net_quic_access_quic_max_pn) else AVal.nil))

@[simp] def os_net_quic_access_os_net_quic_pn_valid_p_typed (__xal_var_pn : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_pn) >= (aFxWrap 0) then (decide ((aFxWrap __xal_var_pn) < (aFxWrap os_net_quic_access_quic_max_pn_typed))) else false)

/-- Alien type: (pn_bits : Int) -> Int -/
def os_net_quic_access_pn_window_size (__xal_var_pn_45_bits : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pn_45_bits) (aRet61 (if aTruth (aFxEq __xal_var_pn_45_bits (AVal.int 8)) then (AVal.int 256) else (if aTruth (aFxEq __xal_var_pn_45_bits (AVal.int 16)) then (AVal.int 65536) else (if aTruth (aFxEq __xal_var_pn_45_bits (AVal.int 24)) then (AVal.int 16777216) else (if aTruth (aFxEq __xal_var_pn_45_bits (AVal.int 32)) then (AVal.int 4294967296) else (AVal.int (-1))))))))

@[simp] def os_net_quic_access_pn_window_size_typed (__xal_var_pn_45_bits : Int) : Int :=
  (if _h : (aFxWrap __xal_var_pn_45_bits) = (aFxWrap 8) then 256 else (if _h : (aFxWrap __xal_var_pn_45_bits) = (aFxWrap 16) then 65536 else (if _h : (aFxWrap __xal_var_pn_45_bits) = (aFxWrap 24) then 16777216 else (if _h : (aFxWrap __xal_var_pn_45_bits) = (aFxWrap 32) then 4294967296 else (-1)))))

/-- Alien type: (largest_pn : Int) -> (trunc_pn : Int) -> (pn_bits : Int) -> Int -/
def os_net_quic_access_os_net_quic_pn_reconstruct (__xal_var_largest_45_pn : AVal) (__xal_var_trunc_45_pn : AVal) (__xal_var_pn_45_bits : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_largest_45_pn) (aGuard (aIn61 __xal_var_trunc_45_pn) (aGuard (aIn61 __xal_var_pn_45_bits) (aRet61 (let __xal_var_pn_45_win := (os_net_quic_access_pn_window_size __xal_var_pn_45_bits); (if aTruth (aFxLt __xal_var_pn_45_win (AVal.int 0)) then (AVal.int (-1)) else (if aTruth (let __xal_or := (aFxLt __xal_var_largest_45_pn (AVal.int (-1))); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_largest_45_pn os_net_quic_access_quic_max_pn)) then (AVal.int (-1)) else (if aTruth (let __xal_or := (aFxLt __xal_var_trunc_45_pn (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_trunc_45_pn __xal_var_pn_45_win)) then (AVal.int (-1)) else (if aTruth (aFxEq __xal_var_largest_45_pn (AVal.int (-1))) then __xal_var_trunc_45_pn else (let __xal_var_expected := (aFxAdd __xal_var_largest_45_pn (AVal.int 1)); (let __xal_var_half := (aFxShr __xal_var_pn_45_win (AVal.int 1)); (let __xal_var_mask := (aFxSub __xal_var_pn_45_win (AVal.int 1)); (let __xal_var_base := (aFxSub __xal_var_expected (aFxAnd __xal_var_expected __xal_var_mask)); (let __xal_var_cand0 := (aFxAdd __xal_var_base __xal_var_trunc_45_pn); (let __xal_var_cand1 := (if aTruth (if aTruth (aFxLe __xal_var_cand0 (aFxSub __xal_var_expected __xal_var_half)) then (aFxLt __xal_var_cand0 (aFxSub os_net_quic_access_quic_max_pn __xal_var_pn_45_win)) else AVal.nil) then (aFxAdd __xal_var_cand0 __xal_var_pn_45_win) else (if aTruth (if aTruth (aFxGt __xal_var_cand0 (aFxAdd __xal_var_expected __xal_var_half)) then (aFxGe __xal_var_cand0 __xal_var_pn_45_win) else AVal.nil) then (aFxSub __xal_var_cand0 __xal_var_pn_45_win) else __xal_var_cand0)); (if aTruth (os_net_quic_access_os_net_quic_pn_valid_p __xal_var_cand1) then __xal_var_cand1 else (AVal.int (-1))))))))))))))))))

def os_net_quic_access_os_net_quic_pn_reconstruct_typed (__xal_var_largest_45_pn : Int) (__xal_var_trunc_45_pn : Int) (__xal_var_pn_45_bits : Int) : Int :=
  (let __xal_var_pn_45_win := (os_net_quic_access_pn_window_size_typed __xal_var_pn_45_bits); (if _h : (aFxWrap __xal_var_pn_45_win) < (aFxWrap 0) then (-1) else (if _h : (if _h : (aFxWrap __xal_var_largest_45_pn) < (aFxWrap (-1)) then true else (decide ((aFxWrap __xal_var_largest_45_pn) >= (aFxWrap os_net_quic_access_quic_max_pn_typed)))) then (-1) else (if _h : ((decide ((aFxWrap __xal_var_trunc_45_pn) < (aFxWrap 0))) || (decide ((aFxWrap __xal_var_trunc_45_pn) >= (aFxWrap __xal_var_pn_45_win)))) then (-1) else (if _h : (aFxWrap __xal_var_largest_45_pn) = (aFxWrap (-1)) then __xal_var_trunc_45_pn else (let __xal_var_expected := (aFxAddInt __xal_var_largest_45_pn 1); (let __xal_var_half := (aFxShrInt __xal_var_pn_45_win 1); (let __xal_var_mask := (aFxSubInt __xal_var_pn_45_win 1); (let __xal_var_base := (aFxSubInt __xal_var_expected (aFxAndInt __xal_var_expected __xal_var_mask)); (let __xal_var_cand0 := (aFxAddInt __xal_var_base __xal_var_trunc_45_pn); (let __xal_var_cand1 := (if _h : (if _h : (aFxWrap __xal_var_cand0) <= (aFxWrap (aFxSubInt __xal_var_expected __xal_var_half)) then (decide ((aFxWrap __xal_var_cand0) < (aFxWrap (aFxSubInt os_net_quic_access_quic_max_pn_typed __xal_var_pn_45_win)))) else false) then (aFxAddInt __xal_var_cand0 __xal_var_pn_45_win) else (if _h : ((decide ((aFxWrap __xal_var_cand0) > (aFxWrap (aFxAddInt __xal_var_expected __xal_var_half)))) && (decide ((aFxWrap __xal_var_cand0) >= (aFxWrap __xal_var_pn_45_win)))) then (aFxSubInt __xal_var_cand0 __xal_var_pn_45_win) else __xal_var_cand0)); (if _h : (os_net_quic_access_os_net_quic_pn_valid_p_typed __xal_var_cand1) then __xal_var_cand1 else (-1)))))))))))))

/-- Alien type: (largest_pn : Int) -> (window_mask : Int) -> (pn : Int) -> Bool -/
def os_net_quic_access_os_net_quic_replay_ok (__xal_var_largest_45_pn : AVal) (__xal_var_window_45_mask : AVal) (__xal_var_pn : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_largest_45_pn) (aGuard (aIn61 __xal_var_window_45_mask) (aGuard (aIn61 __xal_var_pn) (if aTruth (aNot (os_net_quic_access_os_net_quic_pn_valid_p __xal_var_pn)) then AVal.nil else (if aTruth (let __xal_or := (aFxLt __xal_var_largest_45_pn (AVal.int (-1))); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_largest_45_pn os_net_quic_access_quic_max_pn)) then AVal.nil else (if aTruth (aFxLt __xal_var_window_45_mask (AVal.int 0)) then AVal.nil else (if aTruth (aFxEq __xal_var_largest_45_pn (AVal.int (-1))) then aTrue else (if aTruth (aFxGt __xal_var_pn __xal_var_largest_45_pn) then aTrue else (let __xal_var_diff := (aFxSub __xal_var_largest_45_pn __xal_var_pn); (if aTruth (let __xal_or := (aFxLe __xal_var_diff (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_diff (AVal.int 60))) then AVal.nil else (aFxEq (aFxAnd (aFxShr __xal_var_window_45_mask __xal_var_diff) (AVal.int 1)) (AVal.int 0))))))))))))

def os_net_quic_access_os_net_quic_replay_ok_typed (__xal_var_largest_45_pn : Int) (__xal_var_window_45_mask : Int) (__xal_var_pn : Int) : Bool :=
  (if _h : (!(os_net_quic_access_os_net_quic_pn_valid_p_typed __xal_var_pn)) then false else (if _h : (if _h : (aFxWrap __xal_var_largest_45_pn) < (aFxWrap (-1)) then true else (decide ((aFxWrap __xal_var_largest_45_pn) >= (aFxWrap os_net_quic_access_quic_max_pn_typed)))) then false else (if _h : (aFxWrap __xal_var_window_45_mask) < (aFxWrap 0) then false else (if _h : (aFxWrap __xal_var_largest_45_pn) = (aFxWrap (-1)) then true else (if _h : (aFxWrap __xal_var_pn) > (aFxWrap __xal_var_largest_45_pn) then true else (let __xal_var_diff := (aFxSubInt __xal_var_largest_45_pn __xal_var_pn); (if _h : ((decide ((aFxWrap __xal_var_diff) <= (aFxWrap 0))) || (decide ((aFxWrap __xal_var_diff) >= (aFxWrap 60)))) then false else (decide ((aFxWrap (aFxAndInt (aFxShrInt __xal_var_window_45_mask __xal_var_diff) 1)) = (aFxWrap 0))))))))))

/-- Alien type: (largest_pn : Int) -> (win_lo : Int) -> (win_hi : Int) -> (pn : Int) -> Bool -/
def os_net_quic_access_os_net_quic_pn_replay_ok (__xal_var_largest_45_pn : AVal) (__xal_var_win_45_lo : AVal) (__xal_var_win_45_hi : AVal) (__xal_var_pn : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_largest_45_pn) (aGuard (aIn61 __xal_var_win_45_lo) (aGuard (aIn61 __xal_var_win_45_hi) (aGuard (aIn61 __xal_var_pn) (if aTruth (aNot (os_net_quic_access_os_net_quic_pn_valid_p __xal_var_pn)) then AVal.nil else (if aTruth (let __xal_or := (aFxLt __xal_var_largest_45_pn (AVal.int (-1))); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_largest_45_pn os_net_quic_access_quic_max_pn)) then AVal.nil else (if aTruth (let __xal_or := (aFxLt __xal_var_win_45_lo (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_win_45_lo (AVal.int 4294967295))) then AVal.nil else (if aTruth (let __xal_or := (aFxLt __xal_var_win_45_hi (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_win_45_hi (AVal.int 4294967295))) then AVal.nil else (if aTruth (aFxEq __xal_var_largest_45_pn (AVal.int (-1))) then aTrue else (if aTruth (aFxGt __xal_var_pn __xal_var_largest_45_pn) then aTrue else (let __xal_var_diff := (aFxSub __xal_var_largest_45_pn __xal_var_pn); (if aTruth (let __xal_or := (aFxLe __xal_var_diff (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_diff os_net_quic_access_quic_replay_window)) then AVal.nil else (if aTruth (aFxLt __xal_var_diff (AVal.int 32)) then (aFxEq (aFxAnd (aFxShr __xal_var_win_45_lo __xal_var_diff) (AVal.int 1)) (AVal.int 0)) else (aFxEq (aFxAnd (aFxShr __xal_var_win_45_hi (aFxSub __xal_var_diff (AVal.int 32))) (AVal.int 1)) (AVal.int 0)))))))))))))))

def os_net_quic_access_os_net_quic_pn_replay_ok_typed (__xal_var_largest_45_pn : Int) (__xal_var_win_45_lo : Int) (__xal_var_win_45_hi : Int) (__xal_var_pn : Int) : Bool :=
  (if _h : (!(os_net_quic_access_os_net_quic_pn_valid_p_typed __xal_var_pn)) then false else (if _h : (if _h : (aFxWrap __xal_var_largest_45_pn) < (aFxWrap (-1)) then true else (decide ((aFxWrap __xal_var_largest_45_pn) >= (aFxWrap os_net_quic_access_quic_max_pn_typed)))) then false else (if _h : ((decide ((aFxWrap __xal_var_win_45_lo) < (aFxWrap 0))) || (decide ((aFxWrap __xal_var_win_45_lo) > (aFxWrap 4294967295)))) then false else (if _h : ((decide ((aFxWrap __xal_var_win_45_hi) < (aFxWrap 0))) || (decide ((aFxWrap __xal_var_win_45_hi) > (aFxWrap 4294967295)))) then false else (if _h : (aFxWrap __xal_var_largest_45_pn) = (aFxWrap (-1)) then true else (if _h : (aFxWrap __xal_var_pn) > (aFxWrap __xal_var_largest_45_pn) then true else (let __xal_var_diff := (aFxSubInt __xal_var_largest_45_pn __xal_var_pn); (if _h : (if _h : (aFxWrap __xal_var_diff) <= (aFxWrap 0) then true else (decide ((aFxWrap __xal_var_diff) >= (aFxWrap os_net_quic_access_quic_replay_window_typed)))) then false else (if _h : (aFxWrap __xal_var_diff) < (aFxWrap 32) then (decide ((aFxWrap (aFxAndInt (aFxShrInt __xal_var_win_45_lo __xal_var_diff) 1)) = (aFxWrap 0))) else (decide ((aFxWrap (aFxAndInt (aFxShrInt __xal_var_win_45_hi (aFxSubInt __xal_var_diff 32)) 1)) = (aFxWrap 0))))))))))))

/-- Alien type: (spin_bit : Int) -> Bool -/
def os_net_quic_access_os_net_quic_spin_zero_ok (__xal_var_spin_45_bit : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_spin_45_bit) (aFxEq __xal_var_spin_45_bit (AVal.int 0)))

@[simp] def os_net_quic_access_os_net_quic_spin_zero_ok_typed (__xal_var_spin_45_bit : Int) : Bool :=
  (decide ((aFxWrap __xal_var_spin_45_bit) = (aFxWrap 0)))

/-- Alien type: (dgram_len : Int) -> (pre_ver_sent : Int) -> (pto_probes : Int) -> Bool -/
def os_net_quic_access_os_net_quic_initial_tx_ok (__xal_var_dgram_45_len : AVal) (__xal_var_pre_45_ver_45_sent : AVal) (__xal_var_pto_45_probes : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_dgram_45_len) (aGuard (aIn61 __xal_var_pre_45_ver_45_sent) (aGuard (aIn61 __xal_var_pto_45_probes) (if aTruth (aFxGe __xal_var_dgram_45_len os_net_quic_access_quic_initial_min_dgram) then (if aTruth (aFxLe __xal_var_dgram_45_len os_net_quic_access_quic_pre_ver_initial_budget) then (if aTruth (aFxGe __xal_var_pre_45_ver_45_sent (AVal.int 0)) then (if aTruth (aFxLe __xal_var_pre_45_ver_45_sent os_net_quic_access_quic_pre_ver_initial_budget) then (if aTruth (aFxLe (aFxAdd __xal_var_pre_45_ver_45_sent __xal_var_dgram_45_len) os_net_quic_access_quic_pre_ver_initial_budget) then (if aTruth (aFxGe __xal_var_pto_45_probes (AVal.int 0)) then (aFxLe __xal_var_pto_45_probes os_net_quic_access_quic_max_pto_probes) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))

def os_net_quic_access_os_net_quic_initial_tx_ok_typed (__xal_var_dgram_45_len : Int) (__xal_var_pre_45_ver_45_sent : Int) (__xal_var_pto_45_probes : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_dgram_45_len) >= (aFxWrap os_net_quic_access_quic_initial_min_dgram_typed) then (if _h : (aFxWrap __xal_var_dgram_45_len) <= (aFxWrap os_net_quic_access_quic_pre_ver_initial_budget_typed) then (if _h : (aFxWrap __xal_var_pre_45_ver_45_sent) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_pre_45_ver_45_sent) <= (aFxWrap os_net_quic_access_quic_pre_ver_initial_budget_typed) then (if _h : (aFxWrap (aFxAddInt __xal_var_pre_45_ver_45_sent __xal_var_dgram_45_len)) <= (aFxWrap os_net_quic_access_quic_pre_ver_initial_budget_typed) then (if _h : (aFxWrap __xal_var_pto_45_probes) >= (aFxWrap 0) then (decide ((aFxWrap __xal_var_pto_45_probes) <= (aFxWrap os_net_quic_access_quic_max_pto_probes_typed))) else false) else false) else false) else false) else false) else false)

/-- Alien type: (verified_id_fin : Int) -> (is_initial : Int) -> (dgram_len : Int) -> (pre_ver_sent : Int) -> (hs_pre_auth_sent : Int) -> (pto_probes : Int) -> Bool -/
def os_net_quic_access_os_net_quic_pre_verified_ok (__xal_var_verified_45_id_45_fin : AVal) (__xal_var_is_45_initial : AVal) (__xal_var_dgram_45_len : AVal) (__xal_var_pre_45_ver_45_sent : AVal) (__xal_var_hs_45_pre_45_auth_45_sent : AVal) (__xal_var_pto_45_probes : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_verified_45_id_45_fin) (aGuard (aIn61 __xal_var_is_45_initial) (aGuard (aIn61 __xal_var_dgram_45_len) (aGuard (aIn61 __xal_var_pre_45_ver_45_sent) (aGuard (aIn61 __xal_var_hs_45_pre_45_auth_45_sent) (aGuard (aIn61 __xal_var_pto_45_probes) (if aTruth (aNot (if aTruth (os_net_quic_access_os_net_quic_flag_p __xal_var_verified_45_id_45_fin) then (os_net_quic_access_os_net_quic_flag_p __xal_var_is_45_initial) else AVal.nil)) then AVal.nil else (if aTruth (let __xal_or := (aFxLe __xal_var_dgram_45_len (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_dgram_45_len (AVal.int 65535))) then AVal.nil else (if aTruth (let __xal_or := (aFxLt __xal_var_pto_45_probes (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_pto_45_probes os_net_quic_access_quic_max_pto_probes)) then AVal.nil else (if aTruth (aFxEq __xal_var_verified_45_id_45_fin (AVal.int 1)) then (if aTruth (aFxEq __xal_var_is_45_initial (AVal.int 1)) then (aFxGe __xal_var_dgram_45_len os_net_quic_access_quic_initial_min_dgram) else aTrue) else (if aTruth (aFxEq __xal_var_is_45_initial (AVal.int 1)) then (os_net_quic_access_os_net_quic_initial_tx_ok __xal_var_dgram_45_len __xal_var_pre_45_ver_45_sent __xal_var_pto_45_probes) else (if aTruth (aFxGe __xal_var_hs_45_pre_45_auth_45_sent (AVal.int 0)) then (if aTruth (aFxLe __xal_var_hs_45_pre_45_auth_45_sent os_net_quic_access_quic_pre_ver_hs_budget) then (aFxLe (aFxAdd __xal_var_hs_45_pre_45_auth_45_sent __xal_var_dgram_45_len) os_net_quic_access_quic_pre_ver_hs_budget) else AVal.nil) else AVal.nil))))))))))))

def os_net_quic_access_os_net_quic_pre_verified_ok_typed (__xal_var_verified_45_id_45_fin : Int) (__xal_var_is_45_initial : Int) (__xal_var_dgram_45_len : Int) (__xal_var_pre_45_ver_45_sent : Int) (__xal_var_hs_45_pre_45_auth_45_sent : Int) (__xal_var_pto_45_probes : Int) : Bool :=
  (if _h : (!(if _h : (os_net_quic_access_os_net_quic_flag_p_typed __xal_var_verified_45_id_45_fin) then (os_net_quic_access_os_net_quic_flag_p_typed __xal_var_is_45_initial) else false)) then false else (if _h : ((decide ((aFxWrap __xal_var_dgram_45_len) <= (aFxWrap 0))) || (decide ((aFxWrap __xal_var_dgram_45_len) > (aFxWrap 65535)))) then false else (if _h : (if _h : (aFxWrap __xal_var_pto_45_probes) < (aFxWrap 0) then true else (decide ((aFxWrap __xal_var_pto_45_probes) > (aFxWrap os_net_quic_access_quic_max_pto_probes_typed)))) then false else (if _h : (aFxWrap __xal_var_verified_45_id_45_fin) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_is_45_initial) = (aFxWrap 1) then (decide ((aFxWrap __xal_var_dgram_45_len) >= (aFxWrap os_net_quic_access_quic_initial_min_dgram_typed))) else true) else (if _h : (aFxWrap __xal_var_is_45_initial) = (aFxWrap 1) then (os_net_quic_access_os_net_quic_initial_tx_ok_typed __xal_var_dgram_45_len __xal_var_pre_45_ver_45_sent __xal_var_pto_45_probes) else (if _h : (aFxWrap __xal_var_hs_45_pre_45_auth_45_sent) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_hs_45_pre_45_auth_45_sent) <= (aFxWrap os_net_quic_access_quic_pre_ver_hs_budget_typed) then (decide ((aFxWrap (aFxAddInt __xal_var_hs_45_pre_45_auth_45_sent __xal_var_dgram_45_len)) <= (aFxWrap os_net_quic_access_quic_pre_ver_hs_budget_typed))) else false) else false))))))

/-- Alien type: (verified_id_fin : Int) -> (dgram_len : Int) -> (pre_ver_sent : Int) -> (pto_probes : Int) -> (is_initial : Int) -> (spin_bit : Int) -> Bool -/
def os_net_quic_access_os_net_quic_client_tx_budget_ok (__xal_var_verified_45_id_45_fin : AVal) (__xal_var_dgram_45_len : AVal) (__xal_var_pre_45_ver_45_sent : AVal) (__xal_var_pto_45_probes : AVal) (__xal_var_is_45_initial : AVal) (__xal_var_spin_45_bit : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_verified_45_id_45_fin) (aGuard (aIn61 __xal_var_dgram_45_len) (aGuard (aIn61 __xal_var_pre_45_ver_45_sent) (aGuard (aIn61 __xal_var_pto_45_probes) (aGuard (aIn61 __xal_var_is_45_initial) (aGuard (aIn61 __xal_var_spin_45_bit) (if aTruth (os_net_quic_access_os_net_quic_spin_zero_ok __xal_var_spin_45_bit) then (os_net_quic_access_os_net_quic_pre_verified_ok __xal_var_verified_45_id_45_fin __xal_var_is_45_initial __xal_var_dgram_45_len __xal_var_pre_45_ver_45_sent __xal_var_pre_45_ver_45_sent __xal_var_pto_45_probes) else AVal.nil)))))))

@[simp] def os_net_quic_access_os_net_quic_client_tx_budget_ok_typed (__xal_var_verified_45_id_45_fin : Int) (__xal_var_dgram_45_len : Int) (__xal_var_pre_45_ver_45_sent : Int) (__xal_var_pto_45_probes : Int) (__xal_var_is_45_initial : Int) (__xal_var_spin_45_bit : Int) : Bool :=
  (if _h : (os_net_quic_access_os_net_quic_spin_zero_ok_typed __xal_var_spin_45_bit) then (os_net_quic_access_os_net_quic_pre_verified_ok_typed __xal_var_verified_45_id_45_fin __xal_var_is_45_initial __xal_var_dgram_45_len __xal_var_pre_45_ver_45_sent __xal_var_pre_45_ver_45_sent __xal_var_pto_45_probes) else false)

/-- Alien type: (sent : Int) -> (peer_max : Int) -> (recvd : Int) -> (local_max : Int) -> Bool -/
def os_net_quic_access_os_net_quic_flow_ok (__xal_var_sent : AVal) (__xal_var_peer_45_max : AVal) (__xal_var_recvd : AVal) (__xal_var_local_45_max : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_sent) (aGuard (aIn61 __xal_var_peer_45_max) (aGuard (aIn61 __xal_var_recvd) (aGuard (aIn61 __xal_var_local_45_max) (if aTruth (aFxGe __xal_var_sent (AVal.int 0)) then (if aTruth (aFxGe __xal_var_peer_45_max (AVal.int 0)) then (if aTruth (aFxLe __xal_var_peer_45_max os_net_quic_access_quic_max_pn) then (if aTruth (aFxLe __xal_var_sent __xal_var_peer_45_max) then (if aTruth (aFxGe __xal_var_recvd (AVal.int 0)) then (if aTruth (aFxGe __xal_var_local_45_max (AVal.int 0)) then (if aTruth (aFxLe __xal_var_local_45_max os_net_quic_access_quic_local_max_data) then (aFxLe __xal_var_recvd __xal_var_local_45_max) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))

def os_net_quic_access_os_net_quic_flow_ok_typed (__xal_var_sent : Int) (__xal_var_peer_45_max : Int) (__xal_var_recvd : Int) (__xal_var_local_45_max : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_sent) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_peer_45_max) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_peer_45_max) <= (aFxWrap os_net_quic_access_quic_max_pn_typed) then (if _h : (aFxWrap __xal_var_sent) <= (aFxWrap __xal_var_peer_45_max) then (if _h : (aFxWrap __xal_var_recvd) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_local_45_max) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_local_45_max) <= (aFxWrap os_net_quic_access_quic_local_max_data_typed) then (decide ((aFxWrap __xal_var_recvd) <= (aFxWrap __xal_var_local_45_max))) else false) else false) else false) else false) else false) else false) else false)

/-- Alien type: (prev_max : Int) -> (next_max : Int) -> (ceiling : Int) -> Bool -/
def os_net_quic_access_os_net_quic_flow_mono_ok (__xal_var_prev_45_max : AVal) (__xal_var_next_45_max : AVal) (__xal_var_ceiling : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_prev_45_max) (aGuard (aIn61 __xal_var_next_45_max) (aGuard (aIn61 __xal_var_ceiling) (if aTruth (aFxGe __xal_var_prev_45_max (AVal.int 0)) then (if aTruth (aFxGe __xal_var_next_45_max __xal_var_prev_45_max) then (if aTruth (aFxLe __xal_var_next_45_max __xal_var_ceiling) then (aFxLe __xal_var_ceiling os_net_quic_access_quic_max_pn) else AVal.nil) else AVal.nil) else AVal.nil))))

@[simp] def os_net_quic_access_os_net_quic_flow_mono_ok_typed (__xal_var_prev_45_max : Int) (__xal_var_next_45_max : Int) (__xal_var_ceiling : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_prev_45_max) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_next_45_max) >= (aFxWrap __xal_var_prev_45_max) then (if _h : (aFxWrap __xal_var_next_45_max) <= (aFxWrap __xal_var_ceiling) then (decide ((aFxWrap __xal_var_ceiling) <= (aFxWrap os_net_quic_access_quic_max_pn_typed))) else false) else false) else false)

/-- Alien type: (prev_max : Int) -> (next_max : Int) -> (cum_opened : Int) -> (active_cnt : Int) -> (active_cap : Int) -> Bool -/
def os_net_quic_access_os_net_quic_max_streams_ok (__xal_var_prev_45_max : AVal) (__xal_var_next_45_max : AVal) (__xal_var_cum_45_opened : AVal) (__xal_var_active_45_cnt : AVal) (__xal_var_active_45_cap : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_prev_45_max) (aGuard (aIn61 __xal_var_next_45_max) (aGuard (aIn61 __xal_var_cum_45_opened) (aGuard (aIn61 __xal_var_active_45_cnt) (aGuard (aIn61 __xal_var_active_45_cap) (if aTruth (aFxGe __xal_var_prev_45_max (AVal.int 0)) then (if aTruth (aFxGe __xal_var_next_45_max __xal_var_prev_45_max) then (if aTruth (aFxLe __xal_var_next_45_max os_net_quic_access_quic_max_pn) then (if aTruth (aFxGe __xal_var_cum_45_opened (AVal.int 0)) then (if aTruth (aFxLe __xal_var_cum_45_opened __xal_var_next_45_max) then (if aTruth (aFxGe __xal_var_active_45_cnt (AVal.int 0)) then (if aTruth (aFxGe __xal_var_active_45_cap (AVal.int 0)) then (aFxLe __xal_var_active_45_cnt __xal_var_active_45_cap) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))

def os_net_quic_access_os_net_quic_max_streams_ok_typed (__xal_var_prev_45_max : Int) (__xal_var_next_45_max : Int) (__xal_var_cum_45_opened : Int) (__xal_var_active_45_cnt : Int) (__xal_var_active_45_cap : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_prev_45_max) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_next_45_max) >= (aFxWrap __xal_var_prev_45_max) then (if _h : (aFxWrap __xal_var_next_45_max) <= (aFxWrap os_net_quic_access_quic_max_pn_typed) then (if _h : (aFxWrap __xal_var_cum_45_opened) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_cum_45_opened) <= (aFxWrap __xal_var_next_45_max) then (if _h : (aFxWrap __xal_var_active_45_cnt) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_active_45_cap) >= (aFxWrap 0) then (decide ((aFxWrap __xal_var_active_45_cnt) <= (aFxWrap __xal_var_active_45_cap))) else false) else false) else false) else false) else false) else false) else false)

/-- Alien type: (has_final : Int) -> (prev_final : Int) -> (next_final : Int) -> (max_recvd : Int) -> Bool -/
def os_net_quic_access_os_net_quic_final_size_ok (__xal_var_has_45_final : AVal) (__xal_var_prev_45_final : AVal) (__xal_var_next_45_final : AVal) (__xal_var_max_45_recvd : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_has_45_final) (aGuard (aIn61 __xal_var_prev_45_final) (aGuard (aIn61 __xal_var_next_45_final) (aGuard (aIn61 __xal_var_max_45_recvd) (if aTruth (os_net_quic_access_os_net_quic_flag_p __xal_var_has_45_final) then (if aTruth (aFxGe __xal_var_next_45_final (AVal.int 0)) then (if aTruth (aFxLe __xal_var_next_45_final os_net_quic_access_quic_local_stream_max_data) then (if aTruth (aFxGe __xal_var_max_45_recvd (AVal.int 0)) then (if aTruth (aFxLe __xal_var_max_45_recvd __xal_var_next_45_final) then (if aTruth (aFxEq __xal_var_has_45_final (AVal.int 1)) then (aFxEq __xal_var_next_45_final __xal_var_prev_45_final) else aTrue) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))

def os_net_quic_access_os_net_quic_final_size_ok_typed (__xal_var_has_45_final : Int) (__xal_var_prev_45_final : Int) (__xal_var_next_45_final : Int) (__xal_var_max_45_recvd : Int) : Bool :=
  (if _h : (os_net_quic_access_os_net_quic_flag_p_typed __xal_var_has_45_final) then (if _h : (aFxWrap __xal_var_next_45_final) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_next_45_final) <= (aFxWrap os_net_quic_access_quic_local_stream_max_data_typed) then (if _h : (aFxWrap __xal_var_max_45_recvd) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_max_45_recvd) <= (aFxWrap __xal_var_next_45_final) then (if _h : (aFxWrap __xal_var_has_45_final) = (aFxWrap 1) then (decide ((aFxWrap __xal_var_next_45_final) = (aFxWrap __xal_var_prev_45_final))) else true) else false) else false) else false) else false) else false)

/-- Alien type: (pto_ms : Int) -> (probes : Int) -> Bool -/
def os_net_quic_access_os_net_quic_pto_ok (__xal_var_pto_45_ms : AVal) (__xal_var_probes : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pto_45_ms) (aGuard (aIn61 __xal_var_probes) (if aTruth (aFxGe __xal_var_pto_45_ms (AVal.int 1)) then (if aTruth (aFxLe __xal_var_pto_45_ms os_net_quic_access_quic_pto_max_ms) then (if aTruth (aFxGe __xal_var_probes (AVal.int 0)) then (aFxLe __xal_var_probes os_net_quic_access_quic_max_pto_probes) else AVal.nil) else AVal.nil) else AVal.nil)))

@[simp] def os_net_quic_access_os_net_quic_pto_ok_typed (__xal_var_pto_45_ms : Int) (__xal_var_probes : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_pto_45_ms) >= (aFxWrap 1) then (if _h : (aFxWrap __xal_var_pto_45_ms) <= (aFxWrap os_net_quic_access_quic_pto_max_ms_typed) then (if _h : (aFxWrap __xal_var_probes) >= (aFxWrap 0) then (decide ((aFxWrap __xal_var_probes) <= (aFxWrap os_net_quic_access_quic_max_pto_probes_typed))) else false) else false) else false)

/-- Alien type: (src_ip_match : Int) -> (src_port_match : Int) -> Bool -/
def os_net_quic_access_os_net_quic_path_ok (__xal_var_src_45_ip_45_match : AVal) (__xal_var_src_45_port_45_match : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_src_45_ip_45_match) (aGuard (aIn61 __xal_var_src_45_port_45_match) (if aTruth (aFxEq __xal_var_src_45_ip_45_match (AVal.int 1)) then (aFxEq __xal_var_src_45_port_45_match (AVal.int 1)) else AVal.nil)))

@[simp] def os_net_quic_access_os_net_quic_path_ok_typed (__xal_var_src_45_ip_45_match : Int) (__xal_var_src_45_port_45_match : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_src_45_ip_45_match) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_src_45_port_45_match) = (aFxWrap 1))))

/-- Alien type: (pkts_sealed : Int) -> (aead_limit : Int) -> Bool -/
def os_net_quic_access_os_net_quic_aead_limit_ok (__xal_var_pkts_45_sealed : AVal) (__xal_var_aead_45_limit : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pkts_45_sealed) (aGuard (aIn61 __xal_var_aead_45_limit) (if aTruth (aFxGe __xal_var_pkts_45_sealed (AVal.int 0)) then (if aTruth (aFxGe __xal_var_aead_45_limit (AVal.int 1)) then (if aTruth (aFxLe __xal_var_aead_45_limit os_net_quic_access_quic_aead_limit_chacha) then (aFxLt __xal_var_pkts_45_sealed __xal_var_aead_45_limit) else AVal.nil) else AVal.nil) else AVal.nil)))

@[simp] def os_net_quic_access_os_net_quic_aead_limit_ok_typed (__xal_var_pkts_45_sealed : Int) (__xal_var_aead_45_limit : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_pkts_45_sealed) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_aead_45_limit) >= (aFxWrap 1) then (if _h : (aFxWrap __xal_var_aead_45_limit) <= (aFxWrap os_net_quic_access_quic_aead_limit_chacha_typed) then (decide ((aFxWrap __xal_var_pkts_45_sealed) < (aFxWrap __xal_var_aead_45_limit))) else false) else false) else false)

/-- Alien type: (conn_aead_fail_count : Int) -> (limit : Int) -> Bool -/
def os_net_quic_access_os_net_quic_aead_fail_ok (__xal_var_conn_45_aead_45_fail_45_count : AVal) (__xal_var_limit : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_conn_45_aead_45_fail_45_count) (aGuard (aIn61 __xal_var_limit) (if aTruth (aFxGe __xal_var_conn_45_aead_45_fail_45_count (AVal.int 0)) then (if aTruth (aFxGe __xal_var_limit (AVal.int 1)) then (if aTruth (aFxLe __xal_var_limit os_net_quic_access_quic_aead_fail_limit) then (aFxLt __xal_var_conn_45_aead_45_fail_45_count __xal_var_limit) else AVal.nil) else AVal.nil) else AVal.nil)))

@[simp] def os_net_quic_access_os_net_quic_aead_fail_ok_typed (__xal_var_conn_45_aead_45_fail_45_count : Int) (__xal_var_limit : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_conn_45_aead_45_fail_45_count) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_limit) >= (aFxWrap 1) then (if _h : (aFxWrap __xal_var_limit) <= (aFxWrap os_net_quic_access_quic_aead_fail_limit_typed) then (decide ((aFxWrap __xal_var_conn_45_aead_45_fail_45_count) < (aFxWrap __xal_var_limit))) else false) else false) else false)

/-- Alien type: (conn_aead_fail_count : Int) -> (limit : Int) -> Int -/
def os_net_quic_access_os_net_quic_aead_fail_inc (__xal_var_conn_45_aead_45_fail_45_count : AVal) (__xal_var_limit : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_conn_45_aead_45_fail_45_count) (aGuard (aIn61 __xal_var_limit) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_limit (AVal.int 1)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_limit os_net_quic_access_quic_aead_fail_limit)) then os_net_quic_access_quic_aead_fail_limit else (if aTruth (aFxLt __xal_var_conn_45_aead_45_fail_45_count (AVal.int 0)) then (AVal.int 1) else (if aTruth (aFxGe __xal_var_conn_45_aead_45_fail_45_count __xal_var_limit) then __xal_var_limit else (aFxAdd __xal_var_conn_45_aead_45_fail_45_count (AVal.int 1))))))))

@[simp] def os_net_quic_access_os_net_quic_aead_fail_inc_typed (__xal_var_conn_45_aead_45_fail_45_count : Int) (__xal_var_limit : Int) : Int :=
  (if _h : (if _h : (aFxWrap __xal_var_limit) < (aFxWrap 1) then true else (decide ((aFxWrap __xal_var_limit) > (aFxWrap os_net_quic_access_quic_aead_fail_limit_typed)))) then os_net_quic_access_quic_aead_fail_limit_typed else (if _h : (aFxWrap __xal_var_conn_45_aead_45_fail_45_count) < (aFxWrap 0) then 1 else (if _h : (aFxWrap __xal_var_conn_45_aead_45_fail_45_count) >= (aFxWrap __xal_var_limit) then __xal_var_limit else (aFxAddInt __xal_var_conn_45_aead_45_fail_45_count 1))))

/-- Alien type: (state : Int) -> (slot_live : Int) -> (lease_ok : Int) -> (net_ep_match : Int) -> (quarantined : Int) -> Bool -/
def os_net_quic_access_os_net_quic_tx_auth_ok (__xal_var_state : AVal) (__xal_var_slot_45_live : AVal) (__xal_var_lease_45_ok : AVal) (__xal_var_net_45_ep_45_match : AVal) (__xal_var_quarantined : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_state) (aGuard (aIn61 __xal_var_slot_45_live) (aGuard (aIn61 __xal_var_lease_45_ok) (aGuard (aIn61 __xal_var_net_45_ep_45_match) (aGuard (aIn61 __xal_var_quarantined) (if aTruth (aFxGe __xal_var_state os_net_quic_access_quic_state_initial_sent) then (if aTruth (aFxLe __xal_var_state os_net_quic_access_quic_state_established) then (if aTruth (aFxEq __xal_var_slot_45_live (AVal.int 1)) then (if aTruth (aFxEq __xal_var_lease_45_ok (AVal.int 1)) then (if aTruth (aFxEq __xal_var_net_45_ep_45_match (AVal.int 1)) then (aFxEq __xal_var_quarantined (AVal.int 0)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))

@[simp] def os_net_quic_access_os_net_quic_tx_auth_ok_typed (__xal_var_state : Int) (__xal_var_slot_45_live : Int) (__xal_var_lease_45_ok : Int) (__xal_var_net_45_ep_45_match : Int) (__xal_var_quarantined : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_state) >= (aFxWrap os_net_quic_access_quic_state_initial_sent_typed) then (if _h : (aFxWrap __xal_var_state) <= (aFxWrap os_net_quic_access_quic_state_established_typed) then (if _h : (aFxWrap __xal_var_slot_45_live) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_lease_45_ok) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_net_45_ep_45_match) = (aFxWrap 1) then (decide ((aFxWrap __xal_var_quarantined) = (aFxWrap 0))) else false) else false) else false) else false) else false)

/-- Alien type: (state : Int) -> (slot_live : Int) -> (lease_ok : Int) -> (net_ep_match : Int) -> (quarantined : Int) -> (orderly_close_auth : Int) -> (close_already_sent : Int) -> Bool -/
def os_net_quic_access_os_net_quic_close_emit_ok (__xal_var_state : AVal) (__xal_var_slot_45_live : AVal) (__xal_var_lease_45_ok : AVal) (__xal_var_net_45_ep_45_match : AVal) (__xal_var_quarantined : AVal) (__xal_var_orderly_45_close_45_auth : AVal) (__xal_var_close_45_already_45_sent : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_state) (aGuard (aIn61 __xal_var_slot_45_live) (aGuard (aIn61 __xal_var_lease_45_ok) (aGuard (aIn61 __xal_var_net_45_ep_45_match) (aGuard (aIn61 __xal_var_quarantined) (aGuard (aIn61 __xal_var_orderly_45_close_45_auth) (aGuard (aIn61 __xal_var_close_45_already_45_sent) (if aTruth (aFxGe __xal_var_state os_net_quic_access_quic_state_initial_sent) then (if aTruth (aFxLe __xal_var_state os_net_quic_access_quic_state_closing) then (if aTruth (aFxEq __xal_var_slot_45_live (AVal.int 1)) then (if aTruth (aFxEq __xal_var_lease_45_ok (AVal.int 1)) then (if aTruth (aFxEq __xal_var_net_45_ep_45_match (AVal.int 1)) then (if aTruth (aFxEq __xal_var_quarantined (AVal.int 0)) then (if aTruth (aFxEq __xal_var_orderly_45_close_45_auth (AVal.int 1)) then (aFxEq __xal_var_close_45_already_45_sent (AVal.int 0)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))))

def os_net_quic_access_os_net_quic_close_emit_ok_typed (__xal_var_state : Int) (__xal_var_slot_45_live : Int) (__xal_var_lease_45_ok : Int) (__xal_var_net_45_ep_45_match : Int) (__xal_var_quarantined : Int) (__xal_var_orderly_45_close_45_auth : Int) (__xal_var_close_45_already_45_sent : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_state) >= (aFxWrap os_net_quic_access_quic_state_initial_sent_typed) then (if _h : (aFxWrap __xal_var_state) <= (aFxWrap os_net_quic_access_quic_state_closing_typed) then (if _h : (aFxWrap __xal_var_slot_45_live) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_lease_45_ok) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_net_45_ep_45_match) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_quarantined) = (aFxWrap 0) then (if _h : (aFxWrap __xal_var_orderly_45_close_45_auth) = (aFxWrap 1) then (decide ((aFxWrap __xal_var_close_45_already_45_sent) = (aFxWrap 0))) else false) else false) else false) else false) else false) else false) else false)

/-- Alien type: (slot_live : Int) -> (lease_ok : Int) -> (net_ep_match : Int) -> (quarantined : Int) -> (tls_mode_is_pin : Int) -> (orderly_close_auth : Int) -> Bool -/
def os_net_quic_access_os_net_quic_post_ok (__xal_var_slot_45_live : AVal) (__xal_var_lease_45_ok : AVal) (__xal_var_net_45_ep_45_match : AVal) (__xal_var_quarantined : AVal) (__xal_var_tls_45_mode_45_is_45_pin : AVal) (__xal_var_orderly_45_close_45_auth : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_slot_45_live) (aGuard (aIn61 __xal_var_lease_45_ok) (aGuard (aIn61 __xal_var_net_45_ep_45_match) (aGuard (aIn61 __xal_var_quarantined) (aGuard (aIn61 __xal_var_tls_45_mode_45_is_45_pin) (aGuard (aIn61 __xal_var_orderly_45_close_45_auth) (if aTruth (aFxEq __xal_var_slot_45_live (AVal.int 1)) then (if aTruth (aFxEq __xal_var_lease_45_ok (AVal.int 1)) then (if aTruth (aFxEq __xal_var_net_45_ep_45_match (AVal.int 1)) then (if aTruth (aFxEq __xal_var_quarantined (AVal.int 0)) then (if aTruth (aFxEq __xal_var_tls_45_mode_45_is_45_pin (AVal.int 1)) then (os_net_quic_access_os_net_quic_flag_p __xal_var_orderly_45_close_45_auth) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))))

@[simp] def os_net_quic_access_os_net_quic_post_ok_typed (__xal_var_slot_45_live : Int) (__xal_var_lease_45_ok : Int) (__xal_var_net_45_ep_45_match : Int) (__xal_var_quarantined : Int) (__xal_var_tls_45_mode_45_is_45_pin : Int) (__xal_var_orderly_45_close_45_auth : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_slot_45_live) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_lease_45_ok) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_net_45_ep_45_match) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_quarantined) = (aFxWrap 0) then (if _h : (aFxWrap __xal_var_tls_45_mode_45_is_45_pin) = (aFxWrap 1) then (os_net_quic_access_os_net_quic_flag_p_typed __xal_var_orderly_45_close_45_auth) else false) else false) else false) else false) else false)

/-- Alien type: (active_bidi : Int) -> (cum_bidi : Int) -> (peer_max_bidi : Int) -> (k7_slots : Int) -> (max_conns : Int) -> Bool -/
def os_net_quic_access_os_net_quic_stream_admit_ok (__xal_var_active_45_bidi : AVal) (__xal_var_cum_45_bidi : AVal) (__xal_var_peer_45_max_45_bidi : AVal) (__xal_var_k7_45_slots : AVal) (__xal_var_max_45_conns : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_active_45_bidi) (aGuard (aIn61 __xal_var_cum_45_bidi) (aGuard (aIn61 __xal_var_peer_45_max_45_bidi) (aGuard (aIn61 __xal_var_k7_45_slots) (aGuard (aIn61 __xal_var_max_45_conns) (if aTruth (aFxGe __xal_var_active_45_bidi (AVal.int 0)) then (if aTruth (aFxLt __xal_var_active_45_bidi os_net_quic_access_quic_max_bidi_streams) then (if aTruth (aFxGe __xal_var_cum_45_bidi (AVal.int 0)) then (if aTruth (aFxGe __xal_var_peer_45_max_45_bidi (AVal.int 0)) then (if aTruth (aFxLe __xal_var_peer_45_max_45_bidi os_net_quic_access_quic_max_pn) then (if aTruth (aFxLt __xal_var_cum_45_bidi __xal_var_peer_45_max_45_bidi) then (if aTruth (aFxGe __xal_var_max_45_conns (AVal.int 1)) then (if aTruth (aFxLe __xal_var_max_45_conns os_net_quic_access_quic_max_pn) then (if aTruth (aFxGe __xal_var_k7_45_slots (AVal.int 1)) then (aFxLt __xal_var_k7_45_slots __xal_var_max_45_conns) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))

def os_net_quic_access_os_net_quic_stream_admit_ok_typed (__xal_var_active_45_bidi : Int) (__xal_var_cum_45_bidi : Int) (__xal_var_peer_45_max_45_bidi : Int) (__xal_var_k7_45_slots : Int) (__xal_var_max_45_conns : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_active_45_bidi) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_active_45_bidi) < (aFxWrap os_net_quic_access_quic_max_bidi_streams_typed) then (if _h : (aFxWrap __xal_var_cum_45_bidi) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_peer_45_max_45_bidi) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_peer_45_max_45_bidi) <= (aFxWrap os_net_quic_access_quic_max_pn_typed) then (if _h : (aFxWrap __xal_var_cum_45_bidi) < (aFxWrap __xal_var_peer_45_max_45_bidi) then (if _h : (aFxWrap __xal_var_max_45_conns) >= (aFxWrap 1) then (if _h : (aFxWrap __xal_var_max_45_conns) <= (aFxWrap os_net_quic_access_quic_max_pn_typed) then (if _h : (aFxWrap __xal_var_k7_45_slots) >= (aFxWrap 1) then (decide ((aFxWrap __xal_var_k7_45_slots) < (aFxWrap __xal_var_max_45_conns))) else false) else false) else false) else false) else false) else false) else false) else false) else false)

/-- Alien type: (is_critical : Int) -> (crit_cnt : Int) -> (unknown_cnt : Int) -> Bool -/
def os_net_quic_access_os_net_quic_uni_admit_ok (__xal_var_is_45_critical : AVal) (__xal_var_crit_45_cnt : AVal) (__xal_var_unknown_45_cnt : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_is_45_critical) (aGuard (aIn61 __xal_var_crit_45_cnt) (aGuard (aIn61 __xal_var_unknown_45_cnt) (if aTruth (aNot (os_net_quic_access_os_net_quic_flag_p __xal_var_is_45_critical)) then AVal.nil else (if aTruth (aFxEq __xal_var_is_45_critical (AVal.int 1)) then (if aTruth (aFxGe __xal_var_crit_45_cnt (AVal.int 0)) then (aFxLt __xal_var_crit_45_cnt os_net_quic_access_quic_max_crit_uni_streams) else AVal.nil) else (if aTruth (aFxGe __xal_var_unknown_45_cnt (AVal.int 0)) then (aFxLt __xal_var_unknown_45_cnt os_net_quic_access_quic_max_unknown_uni_streams) else AVal.nil))))))

def os_net_quic_access_os_net_quic_uni_admit_ok_typed (__xal_var_is_45_critical : Int) (__xal_var_crit_45_cnt : Int) (__xal_var_unknown_45_cnt : Int) : Bool :=
  (if _h : (!(os_net_quic_access_os_net_quic_flag_p_typed __xal_var_is_45_critical)) then false else (if _h : (aFxWrap __xal_var_is_45_critical) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_crit_45_cnt) >= (aFxWrap 0) then (decide ((aFxWrap __xal_var_crit_45_cnt) < (aFxWrap os_net_quic_access_quic_max_crit_uni_streams_typed))) else false) else (if _h : (aFxWrap __xal_var_unknown_45_cnt) >= (aFxWrap 0) then (decide ((aFxWrap __xal_var_unknown_45_cnt) < (aFxWrap os_net_quic_access_quic_max_unknown_uni_streams_typed))) else false)))

/-- Alien type: (state : Int) -> (server_initial_seen : Int) -> (retry_count : Int) -> (token_len : Int) -> (dcid_eq_client_scid : Int) -> (scid_neq_orig_dcid : Int) -> (tag_valid : Int) -> Bool -/
def os_net_quic_access_os_net_quic_retry_ok (__xal_var_state : AVal) (__xal_var_server_45_initial_45_seen : AVal) (__xal_var_retry_45_count : AVal) (__xal_var_token_45_len : AVal) (__xal_var_dcid_45_eq_45_client_45_scid : AVal) (__xal_var_scid_45_neq_45_orig_45_dcid : AVal) (__xal_var_tag_45_valid : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_state) (aGuard (aIn61 __xal_var_server_45_initial_45_seen) (aGuard (aIn61 __xal_var_retry_45_count) (aGuard (aIn61 __xal_var_token_45_len) (aGuard (aIn61 __xal_var_dcid_45_eq_45_client_45_scid) (aGuard (aIn61 __xal_var_scid_45_neq_45_orig_45_dcid) (aGuard (aIn61 __xal_var_tag_45_valid) (if aTruth (aFxEq __xal_var_state os_net_quic_access_quic_state_initial_sent) then (if aTruth (aFxEq __xal_var_server_45_initial_45_seen (AVal.int 0)) then (if aTruth (aFxEq __xal_var_retry_45_count (AVal.int 0)) then (if aTruth (aFxGt __xal_var_token_45_len (AVal.int 0)) then (if aTruth (aFxLe __xal_var_token_45_len (AVal.int 1024)) then (if aTruth (aFxEq __xal_var_dcid_45_eq_45_client_45_scid (AVal.int 1)) then (if aTruth (aFxEq __xal_var_scid_45_neq_45_orig_45_dcid (AVal.int 1)) then (aFxEq __xal_var_tag_45_valid (AVal.int 1)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))))

def os_net_quic_access_os_net_quic_retry_ok_typed (__xal_var_state : Int) (__xal_var_server_45_initial_45_seen : Int) (__xal_var_retry_45_count : Int) (__xal_var_token_45_len : Int) (__xal_var_dcid_45_eq_45_client_45_scid : Int) (__xal_var_scid_45_neq_45_orig_45_dcid : Int) (__xal_var_tag_45_valid : Int) : Bool :=
  ((((((((decide ((aFxWrap __xal_var_state) = (aFxWrap os_net_quic_access_quic_state_initial_sent_typed))) && (decide ((aFxWrap __xal_var_server_45_initial_45_seen) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_retry_45_count) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_token_45_len) > (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_token_45_len) <= (aFxWrap 1024)))) && (decide ((aFxWrap __xal_var_dcid_45_eq_45_client_45_scid) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_scid_45_neq_45_orig_45_dcid) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_tag_45_valid) = (aFxWrap 1))))

/-- Alien type: (retry_used : Int) -> (init_scid_match : Int) -> (orig_dcid_match : Int) -> (retry_scid_match : Int) -> Bool -/
def os_net_quic_access_os_net_quic_retry_tp_ok (__xal_var_retry_45_used : AVal) (__xal_var_init_45_scid_45_match : AVal) (__xal_var_orig_45_dcid_45_match : AVal) (__xal_var_retry_45_scid_45_match : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_retry_45_used) (aGuard (aIn61 __xal_var_init_45_scid_45_match) (aGuard (aIn61 __xal_var_orig_45_dcid_45_match) (aGuard (aIn61 __xal_var_retry_45_scid_45_match) (if aTruth (os_net_quic_access_os_net_quic_flag_p __xal_var_retry_45_used) then (if aTruth (aFxEq __xal_var_init_45_scid_45_match (AVal.int 1)) then (if aTruth (aFxEq __xal_var_orig_45_dcid_45_match (AVal.int 1)) then (if aTruth (aFxEq __xal_var_retry_45_used (AVal.int 1)) then (aFxEq __xal_var_retry_45_scid_45_match (AVal.int 1)) else aTrue) else AVal.nil) else AVal.nil) else AVal.nil)))))

@[simp] def os_net_quic_access_os_net_quic_retry_tp_ok_typed (__xal_var_retry_45_used : Int) (__xal_var_init_45_scid_45_match : Int) (__xal_var_orig_45_dcid_45_match : Int) (__xal_var_retry_45_scid_45_match : Int) : Bool :=
  ((((os_net_quic_access_os_net_quic_flag_p_typed __xal_var_retry_45_used) && (decide ((aFxWrap __xal_var_init_45_scid_45_match) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_orig_45_dcid_45_match) = (aFxWrap 1)))) && (if _h : (aFxWrap __xal_var_retry_45_used) = (aFxWrap 1) then (decide ((aFxWrap __xal_var_retry_45_scid_45_match) = (aFxWrap 1))) else true))

/-- Alien type: (state : Int) -> (server_pkt_seen : Int) -> (dcid_echo_ok : Int) -> (scid_echo_ok : Int) -> (has_v1 : Int) -> Bool -/
def os_net_quic_access_os_net_quic_vn_ok (__xal_var_state : AVal) (__xal_var_server_45_pkt_45_seen : AVal) (__xal_var_dcid_45_echo_45_ok : AVal) (__xal_var_scid_45_echo_45_ok : AVal) (__xal_var_has_45_v1 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_state) (aGuard (aIn61 __xal_var_server_45_pkt_45_seen) (aGuard (aIn61 __xal_var_dcid_45_echo_45_ok) (aGuard (aIn61 __xal_var_scid_45_echo_45_ok) (aGuard (aIn61 __xal_var_has_45_v1) (if aTruth (aFxEq __xal_var_state os_net_quic_access_quic_state_initial_sent) then (if aTruth (aFxEq __xal_var_server_45_pkt_45_seen (AVal.int 0)) then (if aTruth (aFxEq __xal_var_dcid_45_echo_45_ok (AVal.int 1)) then (if aTruth (aFxEq __xal_var_scid_45_echo_45_ok (AVal.int 1)) then (aFxEq __xal_var_has_45_v1 (AVal.int 0)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))

@[simp] def os_net_quic_access_os_net_quic_vn_ok_typed (__xal_var_state : Int) (__xal_var_server_45_pkt_45_seen : Int) (__xal_var_dcid_45_echo_45_ok : Int) (__xal_var_scid_45_echo_45_ok : Int) (__xal_var_has_45_v1 : Int) : Bool :=
  (((((decide ((aFxWrap __xal_var_state) = (aFxWrap os_net_quic_access_quic_state_initial_sent_typed))) && (decide ((aFxWrap __xal_var_server_45_pkt_45_seen) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_dcid_45_echo_45_ok) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_scid_45_echo_45_ok) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_has_45_v1) = (aFxWrap 0))))

/-- Alien type: (peer_path_match : Int) -> (is_short_hdr : Int) -> (fixed_bit : Int) -> (dgram_len : Int) -> (pkt_processed : Int) -> (token_match : Int) -> Bool -/
def os_net_quic_access_os_net_quic_stateless_reset_ok (__xal_var_peer_45_path_45_match : AVal) (__xal_var_is_45_short_45_hdr : AVal) (__xal_var_fixed_45_bit : AVal) (__xal_var_dgram_45_len : AVal) (__xal_var_pkt_45_processed : AVal) (__xal_var_token_45_match : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_peer_45_path_45_match) (aGuard (aIn61 __xal_var_is_45_short_45_hdr) (aGuard (aIn61 __xal_var_fixed_45_bit) (aGuard (aIn61 __xal_var_dgram_45_len) (aGuard (aIn61 __xal_var_pkt_45_processed) (aGuard (aIn61 __xal_var_token_45_match) (if aTruth (aFxEq __xal_var_peer_45_path_45_match (AVal.int 1)) then (if aTruth (aFxEq __xal_var_is_45_short_45_hdr (AVal.int 1)) then (if aTruth (aFxEq __xal_var_fixed_45_bit (AVal.int 1)) then (if aTruth (aFxGe __xal_var_dgram_45_len os_net_quic_access_quic_stateless_reset_min_len) then (if aTruth (aFxEq __xal_var_pkt_45_processed (AVal.int 0)) then (aFxEq __xal_var_token_45_match (AVal.int 1)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))))

@[simp] def os_net_quic_access_os_net_quic_stateless_reset_ok_typed (__xal_var_peer_45_path_45_match : Int) (__xal_var_is_45_short_45_hdr : Int) (__xal_var_fixed_45_bit : Int) (__xal_var_dgram_45_len : Int) (__xal_var_pkt_45_processed : Int) (__xal_var_token_45_match : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_peer_45_path_45_match) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_is_45_short_45_hdr) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_fixed_45_bit) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_dgram_45_len) >= (aFxWrap os_net_quic_access_quic_stateless_reset_min_len_typed) then (if _h : (aFxWrap __xal_var_pkt_45_processed) = (aFxWrap 0) then (decide ((aFxWrap __xal_var_token_45_match) = (aFxWrap 1))) else false) else false) else false) else false) else false)

/-- Alien type: (pn : Int) -> (prev_epoch_max_pn : Int) -> (cur_epoch_min_pn : Int) -> (cur_epoch_max_pn : Int) -> Bool -/
def os_net_quic_access_os_net_quic_cur_commit_ok (__xal_var_pn : AVal) (__xal_var_prev_45_epoch_45_max_45_pn : AVal) (__xal_var_cur_45_epoch_45_min_45_pn : AVal) (__xal_var_cur_45_epoch_45_max_45_pn : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pn) (aGuard (aIn61 __xal_var_prev_45_epoch_45_max_45_pn) (aGuard (aIn61 __xal_var_cur_45_epoch_45_min_45_pn) (aGuard (aIn61 __xal_var_cur_45_epoch_45_max_45_pn) (if aTruth (aNot (os_net_quic_access_os_net_quic_pn_valid_p __xal_var_pn)) then AVal.nil else (if aTruth (let __xal_or := (aFxLt __xal_var_prev_45_epoch_45_max_45_pn (AVal.int (-1))); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_prev_45_epoch_45_max_45_pn os_net_quic_access_quic_max_pn)) then AVal.nil else (if aTruth (if aTruth (aFxEq __xal_var_cur_45_epoch_45_min_45_pn (AVal.int (-1))) then (aFxEq __xal_var_cur_45_epoch_45_max_45_pn (AVal.int (-1))) else AVal.nil) then (if aTruth (aFxEq __xal_var_prev_45_epoch_45_max_45_pn (AVal.int (-1))) then (aFxGt __xal_var_pn __xal_var_prev_45_epoch_45_max_45_pn) else AVal.nil) else (if aTruth (os_net_quic_access_os_net_quic_pn_valid_p __xal_var_cur_45_epoch_45_min_45_pn) then (if aTruth (os_net_quic_access_os_net_quic_pn_valid_p __xal_var_cur_45_epoch_45_max_45_pn) then (if aTruth (aFxLe __xal_var_cur_45_epoch_45_min_45_pn __xal_var_cur_45_epoch_45_max_45_pn) then (if aTruth (aFxLt __xal_var_prev_45_epoch_45_max_45_pn __xal_var_cur_45_epoch_45_min_45_pn) then (aFxGt __xal_var_pn __xal_var_prev_45_epoch_45_max_45_pn) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))))

def os_net_quic_access_os_net_quic_cur_commit_ok_typed (__xal_var_pn : Int) (__xal_var_prev_45_epoch_45_max_45_pn : Int) (__xal_var_cur_45_epoch_45_min_45_pn : Int) (__xal_var_cur_45_epoch_45_max_45_pn : Int) : Bool :=
  (if _h : (!(os_net_quic_access_os_net_quic_pn_valid_p_typed __xal_var_pn)) then false else (if _h : (if _h : (aFxWrap __xal_var_prev_45_epoch_45_max_45_pn) < (aFxWrap (-1)) then true else (decide ((aFxWrap __xal_var_prev_45_epoch_45_max_45_pn) >= (aFxWrap os_net_quic_access_quic_max_pn_typed)))) then false else (if _h : ((decide ((aFxWrap __xal_var_cur_45_epoch_45_min_45_pn) = (aFxWrap (-1)))) && (decide ((aFxWrap __xal_var_cur_45_epoch_45_max_45_pn) = (aFxWrap (-1))))) then ((decide ((aFxWrap __xal_var_prev_45_epoch_45_max_45_pn) = (aFxWrap (-1)))) && (decide ((aFxWrap __xal_var_pn) > (aFxWrap __xal_var_prev_45_epoch_45_max_45_pn)))) else (if _h : (os_net_quic_access_os_net_quic_pn_valid_p_typed __xal_var_cur_45_epoch_45_min_45_pn) then (if _h : (os_net_quic_access_os_net_quic_pn_valid_p_typed __xal_var_cur_45_epoch_45_max_45_pn) then (if _h : (aFxWrap __xal_var_cur_45_epoch_45_min_45_pn) <= (aFxWrap __xal_var_cur_45_epoch_45_max_45_pn) then (if _h : (aFxWrap __xal_var_prev_45_epoch_45_max_45_pn) < (aFxWrap __xal_var_cur_45_epoch_45_min_45_pn) then (decide ((aFxWrap __xal_var_pn) > (aFxWrap __xal_var_prev_45_epoch_45_max_45_pn))) else false) else false) else false) else false))))

/-- Alien type: (pn : Int) -> (prev_epoch_max_pn : Int) -> (cur_epoch_min_pn : Int) -> (prev_key_live : Int) -> Bool -/
def os_net_quic_access_os_net_quic_prev_commit_ok (__xal_var_pn : AVal) (__xal_var_prev_45_epoch_45_max_45_pn : AVal) (__xal_var_cur_45_epoch_45_min_45_pn : AVal) (__xal_var_prev_45_key_45_live : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pn) (aGuard (aIn61 __xal_var_prev_45_epoch_45_max_45_pn) (aGuard (aIn61 __xal_var_cur_45_epoch_45_min_45_pn) (aGuard (aIn61 __xal_var_prev_45_key_45_live) (if aTruth (aFxEq __xal_var_prev_45_key_45_live (AVal.int 1)) then (if aTruth (os_net_quic_access_os_net_quic_pn_valid_p __xal_var_pn) then (if aTruth (os_net_quic_access_os_net_quic_pn_valid_p __xal_var_prev_45_epoch_45_max_45_pn) then (if aTruth (os_net_quic_access_os_net_quic_pn_valid_p __xal_var_cur_45_epoch_45_min_45_pn) then (if aTruth (aFxLt __xal_var_prev_45_epoch_45_max_45_pn __xal_var_cur_45_epoch_45_min_45_pn) then (aFxLt __xal_var_pn __xal_var_cur_45_epoch_45_min_45_pn) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))

def os_net_quic_access_os_net_quic_prev_commit_ok_typed (__xal_var_pn : Int) (__xal_var_prev_45_epoch_45_max_45_pn : Int) (__xal_var_cur_45_epoch_45_min_45_pn : Int) (__xal_var_prev_45_key_45_live : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_prev_45_key_45_live) = (aFxWrap 1) then (if _h : (os_net_quic_access_os_net_quic_pn_valid_p_typed __xal_var_pn) then (if _h : (os_net_quic_access_os_net_quic_pn_valid_p_typed __xal_var_prev_45_epoch_45_max_45_pn) then (if _h : (os_net_quic_access_os_net_quic_pn_valid_p_typed __xal_var_cur_45_epoch_45_min_45_pn) then (if _h : (aFxWrap __xal_var_prev_45_epoch_45_max_45_pn) < (aFxWrap __xal_var_cur_45_epoch_45_min_45_pn) then (decide ((aFxWrap __xal_var_pn) < (aFxWrap __xal_var_cur_45_epoch_45_min_45_pn))) else false) else false) else false) else false) else false)

/-- Alien type: (token_valid : Int) -> (rx_epoch : Int) -> (cand_epoch : Int) -> (cand_pn : Int) -> (prev_epoch_max_pn : Int) -> (cur_epoch_min_pn : Int) -> (cur_epoch_max_pn : Int) -> Bool -/
def os_net_quic_access_os_net_quic_ku_commit_ok (__xal_var_token_45_valid : AVal) (__xal_var_rx_45_epoch : AVal) (__xal_var_cand_45_epoch : AVal) (__xal_var_cand_45_pn : AVal) (__xal_var_prev_45_epoch_45_max_45_pn : AVal) (__xal_var_cur_45_epoch_45_min_45_pn : AVal) (__xal_var_cur_45_epoch_45_max_45_pn : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_token_45_valid) (aGuard (aIn61 __xal_var_rx_45_epoch) (aGuard (aIn61 __xal_var_cand_45_epoch) (aGuard (aIn61 __xal_var_cand_45_pn) (aGuard (aIn61 __xal_var_prev_45_epoch_45_max_45_pn) (aGuard (aIn61 __xal_var_cur_45_epoch_45_min_45_pn) (aGuard (aIn61 __xal_var_cur_45_epoch_45_max_45_pn) (if aTruth (aFxEq __xal_var_token_45_valid (AVal.int 1)) then (if aTruth (aFxGe __xal_var_rx_45_epoch (AVal.int 0)) then (if aTruth (aFxLt __xal_var_rx_45_epoch os_net_quic_access_quic_max_pn) then (if aTruth (aFxEq __xal_var_cand_45_epoch (aFxAdd __xal_var_rx_45_epoch (AVal.int 1))) then (if aTruth (os_net_quic_access_os_net_quic_pn_valid_p __xal_var_cand_45_pn) then (if aTruth (aFxGe __xal_var_prev_45_epoch_45_max_45_pn (AVal.int (-1))) then (if aTruth (aFxLt __xal_var_prev_45_epoch_45_max_45_pn os_net_quic_access_quic_max_pn) then (if aTruth (os_net_quic_access_os_net_quic_pn_valid_p __xal_var_cur_45_epoch_45_min_45_pn) then (if aTruth (os_net_quic_access_os_net_quic_pn_valid_p __xal_var_cur_45_epoch_45_max_45_pn) then (if aTruth (aFxLt __xal_var_prev_45_epoch_45_max_45_pn __xal_var_cur_45_epoch_45_min_45_pn) then (if aTruth (aFxLe __xal_var_cur_45_epoch_45_min_45_pn __xal_var_cur_45_epoch_45_max_45_pn) then (aFxGt __xal_var_cand_45_pn __xal_var_cur_45_epoch_45_max_45_pn) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))))

def os_net_quic_access_os_net_quic_ku_commit_ok_typed (__xal_var_token_45_valid : Int) (__xal_var_rx_45_epoch : Int) (__xal_var_cand_45_epoch : Int) (__xal_var_cand_45_pn : Int) (__xal_var_prev_45_epoch_45_max_45_pn : Int) (__xal_var_cur_45_epoch_45_min_45_pn : Int) (__xal_var_cur_45_epoch_45_max_45_pn : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_token_45_valid) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_rx_45_epoch) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_rx_45_epoch) < (aFxWrap os_net_quic_access_quic_max_pn_typed) then (if _h : (aFxWrap __xal_var_cand_45_epoch) = (aFxWrap (aFxAddInt __xal_var_rx_45_epoch 1)) then (if _h : (os_net_quic_access_os_net_quic_pn_valid_p_typed __xal_var_cand_45_pn) then (if _h : (aFxWrap __xal_var_prev_45_epoch_45_max_45_pn) >= (aFxWrap (-1)) then (if _h : (aFxWrap __xal_var_prev_45_epoch_45_max_45_pn) < (aFxWrap os_net_quic_access_quic_max_pn_typed) then (if _h : (os_net_quic_access_os_net_quic_pn_valid_p_typed __xal_var_cur_45_epoch_45_min_45_pn) then (if _h : (os_net_quic_access_os_net_quic_pn_valid_p_typed __xal_var_cur_45_epoch_45_max_45_pn) then (if _h : (aFxWrap __xal_var_prev_45_epoch_45_max_45_pn) < (aFxWrap __xal_var_cur_45_epoch_45_min_45_pn) then (if _h : (aFxWrap __xal_var_cur_45_epoch_45_min_45_pn) <= (aFxWrap __xal_var_cur_45_epoch_45_max_45_pn) then (decide ((aFxWrap __xal_var_cand_45_pn) > (aFxWrap __xal_var_cur_45_epoch_45_max_45_pn))) else false) else false) else false) else false) else false) else false) else false) else false) else false) else false) else false)

/-- Alien type: (pkt_phase : Int) -> (cur_rx_phase : Int) -> (pn : Int) -> (prev_epoch_max_pn : Int) -> (cur_epoch_min_pn : Int) -> (cur_epoch_max_pn : Int) -> (prev_key_live : Int) -> Int -/
def os_net_quic_access_os_net_quic_rx_ku_dispatch (__xal_var_pkt_45_phase : AVal) (__xal_var_cur_45_rx_45_phase : AVal) (__xal_var_pn : AVal) (__xal_var_prev_45_epoch_45_max_45_pn : AVal) (__xal_var_cur_45_epoch_45_min_45_pn : AVal) (__xal_var_cur_45_epoch_45_max_45_pn : AVal) (__xal_var_prev_45_key_45_live : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pkt_45_phase) (aGuard (aIn61 __xal_var_cur_45_rx_45_phase) (aGuard (aIn61 __xal_var_pn) (aGuard (aIn61 __xal_var_prev_45_epoch_45_max_45_pn) (aGuard (aIn61 __xal_var_cur_45_epoch_45_min_45_pn) (aGuard (aIn61 __xal_var_cur_45_epoch_45_max_45_pn) (aGuard (aIn61 __xal_var_prev_45_key_45_live) (aRet61 (if aTruth (aNot (if aTruth (os_net_quic_access_os_net_quic_flag_p __xal_var_pkt_45_phase) then (if aTruth (os_net_quic_access_os_net_quic_flag_p __xal_var_cur_45_rx_45_phase) then (os_net_quic_access_os_net_quic_flag_p __xal_var_prev_45_key_45_live) else AVal.nil) else AVal.nil)) then os_net_quic_access_quic_rx_disp_reject else (if aTruth (aNot (os_net_quic_access_os_net_quic_pn_valid_p __xal_var_pn)) then os_net_quic_access_quic_rx_disp_reject else (if aTruth (aFxEq __xal_var_pkt_45_phase __xal_var_cur_45_rx_45_phase) then (if aTruth (os_net_quic_access_os_net_quic_cur_commit_ok __xal_var_pn __xal_var_prev_45_epoch_45_max_45_pn __xal_var_cur_45_epoch_45_min_45_pn __xal_var_cur_45_epoch_45_max_45_pn) then os_net_quic_access_quic_rx_disp_cur else os_net_quic_access_quic_rx_disp_reject) else (if aTruth (let __xal_or := (aFxLt __xal_var_cur_45_epoch_45_min_45_pn (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxLt __xal_var_cur_45_epoch_45_max_45_pn (AVal.int 0))) then os_net_quic_access_quic_rx_disp_reject else (if aTruth (aFxLt __xal_var_pn __xal_var_cur_45_epoch_45_min_45_pn) then (if aTruth (os_net_quic_access_os_net_quic_prev_commit_ok __xal_var_pn __xal_var_prev_45_epoch_45_max_45_pn __xal_var_cur_45_epoch_45_min_45_pn __xal_var_prev_45_key_45_live) then os_net_quic_access_quic_rx_disp_prev else os_net_quic_access_quic_rx_disp_reject) else (if aTruth (aFxGt __xal_var_pn __xal_var_cur_45_epoch_45_max_45_pn) then (if aTruth (if aTruth (aFxGe __xal_var_prev_45_epoch_45_max_45_pn (AVal.int (-1))) then (if aTruth (os_net_quic_access_os_net_quic_pn_valid_p __xal_var_cur_45_epoch_45_min_45_pn) then (if aTruth (os_net_quic_access_os_net_quic_pn_valid_p __xal_var_cur_45_epoch_45_max_45_pn) then (if aTruth (aFxLt __xal_var_prev_45_epoch_45_max_45_pn __xal_var_cur_45_epoch_45_min_45_pn) then (aFxLe __xal_var_cur_45_epoch_45_min_45_pn __xal_var_cur_45_epoch_45_max_45_pn) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then os_net_quic_access_quic_rx_disp_cand else os_net_quic_access_quic_rx_disp_reject) else os_net_quic_access_quic_rx_disp_reject))))))))))))))

def os_net_quic_access_os_net_quic_rx_ku_dispatch_typed (__xal_var_pkt_45_phase : Int) (__xal_var_cur_45_rx_45_phase : Int) (__xal_var_pn : Int) (__xal_var_prev_45_epoch_45_max_45_pn : Int) (__xal_var_cur_45_epoch_45_min_45_pn : Int) (__xal_var_cur_45_epoch_45_max_45_pn : Int) (__xal_var_prev_45_key_45_live : Int) : Int :=
  (if _h : (!(if _h : (os_net_quic_access_os_net_quic_flag_p_typed __xal_var_pkt_45_phase) then (if _h : (os_net_quic_access_os_net_quic_flag_p_typed __xal_var_cur_45_rx_45_phase) then (os_net_quic_access_os_net_quic_flag_p_typed __xal_var_prev_45_key_45_live) else false) else false)) then os_net_quic_access_quic_rx_disp_reject_typed else (if _h : (!(os_net_quic_access_os_net_quic_pn_valid_p_typed __xal_var_pn)) then os_net_quic_access_quic_rx_disp_reject_typed else (if _h : (aFxWrap __xal_var_pkt_45_phase) = (aFxWrap __xal_var_cur_45_rx_45_phase) then (if _h : (os_net_quic_access_os_net_quic_cur_commit_ok_typed __xal_var_pn __xal_var_prev_45_epoch_45_max_45_pn __xal_var_cur_45_epoch_45_min_45_pn __xal_var_cur_45_epoch_45_max_45_pn) then os_net_quic_access_quic_rx_disp_cur_typed else os_net_quic_access_quic_rx_disp_reject_typed) else (if _h : ((decide ((aFxWrap __xal_var_cur_45_epoch_45_min_45_pn) < (aFxWrap 0))) || (decide ((aFxWrap __xal_var_cur_45_epoch_45_max_45_pn) < (aFxWrap 0)))) then os_net_quic_access_quic_rx_disp_reject_typed else (if _h : (aFxWrap __xal_var_pn) < (aFxWrap __xal_var_cur_45_epoch_45_min_45_pn) then (if _h : (os_net_quic_access_os_net_quic_prev_commit_ok_typed __xal_var_pn __xal_var_prev_45_epoch_45_max_45_pn __xal_var_cur_45_epoch_45_min_45_pn __xal_var_prev_45_key_45_live) then os_net_quic_access_quic_rx_disp_prev_typed else os_net_quic_access_quic_rx_disp_reject_typed) else (if _h : (aFxWrap __xal_var_pn) > (aFxWrap __xal_var_cur_45_epoch_45_max_45_pn) then (if _h : (if _h : (aFxWrap __xal_var_prev_45_epoch_45_max_45_pn) >= (aFxWrap (-1)) then (if _h : (os_net_quic_access_os_net_quic_pn_valid_p_typed __xal_var_cur_45_epoch_45_min_45_pn) then (if _h : (os_net_quic_access_os_net_quic_pn_valid_p_typed __xal_var_cur_45_epoch_45_max_45_pn) then (if _h : (aFxWrap __xal_var_prev_45_epoch_45_max_45_pn) < (aFxWrap __xal_var_cur_45_epoch_45_min_45_pn) then (decide ((aFxWrap __xal_var_cur_45_epoch_45_min_45_pn) <= (aFxWrap __xal_var_cur_45_epoch_45_max_45_pn))) else false) else false) else false) else false) then os_net_quic_access_quic_rx_disp_cand_typed else os_net_quic_access_quic_rx_disp_reject_typed) else os_net_quic_access_quic_rx_disp_reject_typed))))))

/-- Alien type: (rx_ku_epoch_next : Int) -> (tx_ku_epoch : Int) -> Bool -/
def os_net_quic_access_os_net_quic_peer_tx_ku_required_p (__xal_var_rx_45_ku_45_epoch_45_next : AVal) (__xal_var_tx_45_ku_45_epoch : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_rx_45_ku_45_epoch_45_next) (aGuard (aIn61 __xal_var_tx_45_ku_45_epoch) (if aTruth (aFxGe __xal_var_rx_45_ku_45_epoch_45_next (AVal.int 1)) then (if aTruth (aFxLe __xal_var_rx_45_ku_45_epoch_45_next os_net_quic_access_quic_max_pn) then (if aTruth (aFxGe __xal_var_tx_45_ku_45_epoch (AVal.int 0)) then (aFxLt __xal_var_tx_45_ku_45_epoch __xal_var_rx_45_ku_45_epoch_45_next) else AVal.nil) else AVal.nil) else AVal.nil)))

@[simp] def os_net_quic_access_os_net_quic_peer_tx_ku_required_p_typed (__xal_var_rx_45_ku_45_epoch_45_next : Int) (__xal_var_tx_45_ku_45_epoch : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_rx_45_ku_45_epoch_45_next) >= (aFxWrap 1) then (if _h : (aFxWrap __xal_var_rx_45_ku_45_epoch_45_next) <= (aFxWrap os_net_quic_access_quic_max_pn_typed) then (if _h : (aFxWrap __xal_var_tx_45_ku_45_epoch) >= (aFxWrap 0) then (decide ((aFxWrap __xal_var_tx_45_ku_45_epoch) < (aFxWrap __xal_var_rx_45_ku_45_epoch_45_next))) else false) else false) else false)

/-- Alien type: (hs_confirmed : Int) -> (cur_tx_phase_acked : Int) -> (tx_ku_epoch : Int) -> (rx_ku_epoch : Int) -> Bool -/
def os_net_quic_access_os_net_quic_local_tx_ku_ok (__xal_var_hs_45_confirmed : AVal) (__xal_var_cur_45_tx_45_phase_45_acked : AVal) (__xal_var_tx_45_ku_45_epoch : AVal) (__xal_var_rx_45_ku_45_epoch : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hs_45_confirmed) (aGuard (aIn61 __xal_var_cur_45_tx_45_phase_45_acked) (aGuard (aIn61 __xal_var_tx_45_ku_45_epoch) (aGuard (aIn61 __xal_var_rx_45_ku_45_epoch) (if aTruth (aFxEq __xal_var_hs_45_confirmed (AVal.int 1)) then (if aTruth (aFxEq __xal_var_cur_45_tx_45_phase_45_acked (AVal.int 1)) then (if aTruth (aFxGe __xal_var_tx_45_ku_45_epoch (AVal.int 0)) then (if aTruth (aFxLt __xal_var_tx_45_ku_45_epoch os_net_quic_access_quic_max_pn) then (if aTruth (aFxGe __xal_var_rx_45_ku_45_epoch (AVal.int 0)) then (aFxLe __xal_var_tx_45_ku_45_epoch __xal_var_rx_45_ku_45_epoch) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))

def os_net_quic_access_os_net_quic_local_tx_ku_ok_typed (__xal_var_hs_45_confirmed : Int) (__xal_var_cur_45_tx_45_phase_45_acked : Int) (__xal_var_tx_45_ku_45_epoch : Int) (__xal_var_rx_45_ku_45_epoch : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_hs_45_confirmed) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_cur_45_tx_45_phase_45_acked) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_tx_45_ku_45_epoch) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_tx_45_ku_45_epoch) < (aFxWrap os_net_quic_access_quic_max_pn_typed) then (if _h : (aFxWrap __xal_var_rx_45_ku_45_epoch) >= (aFxWrap 0) then (decide ((aFxWrap __xal_var_tx_45_ku_45_epoch) <= (aFxWrap __xal_var_rx_45_ku_45_epoch))) else false) else false) else false) else false) else false)

/-- Alien type: (elapsed_ms : Int) -> (pto_ms : Int) -> (prev_pkts_used : Int) -> Bool -/
def os_net_quic_access_os_net_quic_prev_key_retain_ok (__xal_var_elapsed_45_ms : AVal) (__xal_var_pto_45_ms : AVal) (__xal_var_prev_45_pkts_45_used : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_elapsed_45_ms) (aGuard (aIn61 __xal_var_pto_45_ms) (aGuard (aIn61 __xal_var_prev_45_pkts_45_used) (if aTruth (aFxGe __xal_var_elapsed_45_ms (AVal.int 0)) then (if aTruth (aFxGe __xal_var_pto_45_ms (AVal.int 1)) then (if aTruth (aFxLe __xal_var_pto_45_ms os_net_quic_access_quic_pto_max_ms) then (if aTruth (aFxLe __xal_var_elapsed_45_ms (aFxAdd __xal_var_pto_45_ms (aFxAdd __xal_var_pto_45_ms __xal_var_pto_45_ms))) then (if aTruth (aFxGe __xal_var_prev_45_pkts_45_used (AVal.int 0)) then (aFxLt __xal_var_prev_45_pkts_45_used os_net_quic_access_quic_prev_key_max_pkts) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))

def os_net_quic_access_os_net_quic_prev_key_retain_ok_typed (__xal_var_elapsed_45_ms : Int) (__xal_var_pto_45_ms : Int) (__xal_var_prev_45_pkts_45_used : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_elapsed_45_ms) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_pto_45_ms) >= (aFxWrap 1) then (if _h : (aFxWrap __xal_var_pto_45_ms) <= (aFxWrap os_net_quic_access_quic_pto_max_ms_typed) then (if _h : (aFxWrap __xal_var_elapsed_45_ms) <= (aFxWrap (aFxAddInt __xal_var_pto_45_ms (aFxAddInt __xal_var_pto_45_ms __xal_var_pto_45_ms))) then (if _h : (aFxWrap __xal_var_prev_45_pkts_45_used) >= (aFxWrap 0) then (decide ((aFxWrap __xal_var_prev_45_pkts_45_used) < (aFxWrap os_net_quic_access_quic_prev_key_max_pkts_typed))) else false) else false) else false) else false) else false)

end OsNetQuicExtracted
