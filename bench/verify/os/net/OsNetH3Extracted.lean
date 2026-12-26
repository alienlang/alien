-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace OsNetH3Extracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

/-- Alien type: Int -/
def os_net_h3_access_h3_vlq_hi30_max : AVal :=
  (aRet61 (AVal.int 1073741823))

def os_net_h3_access_h3_vlq_hi30_max_int : Int :=
  1073741823

@[simp] def os_net_h3_access_h3_vlq_hi30_max_typed : Int :=
  1073741823

/-- Alien type: Int -/
def os_net_h3_access_h3_vlq_lo32_max : AVal :=
  (aRet61 (AVal.int 4294967295))

def os_net_h3_access_h3_vlq_lo32_max_int : Int :=
  4294967295

@[simp] def os_net_h3_access_h3_vlq_lo32_max_typed : Int :=
  4294967295

/-- Alien type: Int -/
def os_net_h3_access_h3_vlq_hi20_max : AVal :=
  (aRet61 (AVal.int 1048575))

def os_net_h3_access_h3_vlq_hi20_max_int : Int :=
  1048575

@[simp] def os_net_h3_access_h3_vlq_hi20_max_typed : Int :=
  1048575

/-- Alien type: Int -/
def os_net_h3_access_h3_max_id : AVal :=
  (aRet61 (AVal.int 4503599627370495))

def os_net_h3_access_h3_max_id_int : Int :=
  4503599627370495

@[simp] def os_net_h3_access_h3_max_id_typed : Int :=
  4503599627370495

/-- Alien type: Int -/
def os_net_h3_access_h3_vlq_invalid : AVal :=
  (aRet61 (AVal.int (-1)))

def os_net_h3_access_h3_vlq_invalid_int : Int :=
  (-1)

@[simp] def os_net_h3_access_h3_vlq_invalid_typed : Int :=
  (-1)

/-- Alien type: Int -/
def os_net_h3_access_h3_vlq_unknown_sentinel : AVal :=
  (aRet61 (AVal.int (-2)))

def os_net_h3_access_h3_vlq_unknown_sentinel_int : Int :=
  (-2)

@[simp] def os_net_h3_access_h3_vlq_unknown_sentinel_typed : Int :=
  (-2)

/-- Alien type: Int -/
def os_net_h3_access_h3_acc_frame_data : AVal :=
  (aRet61 (AVal.int 0))

def os_net_h3_access_h3_acc_frame_data_int : Int :=
  0

@[simp] def os_net_h3_access_h3_acc_frame_data_typed : Int :=
  0

/-- Alien type: Int -/
def os_net_h3_access_h3_acc_frame_headers : AVal :=
  (aRet61 (AVal.int 1))

def os_net_h3_access_h3_acc_frame_headers_int : Int :=
  1

@[simp] def os_net_h3_access_h3_acc_frame_headers_typed : Int :=
  1

/-- Alien type: Int -/
def os_net_h3_access_h3_acc_frame_cancel_push : AVal :=
  (aRet61 (AVal.int 3))

def os_net_h3_access_h3_acc_frame_cancel_push_int : Int :=
  3

@[simp] def os_net_h3_access_h3_acc_frame_cancel_push_typed : Int :=
  3

/-- Alien type: Int -/
def os_net_h3_access_h3_acc_frame_settings : AVal :=
  (aRet61 (AVal.int 4))

def os_net_h3_access_h3_acc_frame_settings_int : Int :=
  4

@[simp] def os_net_h3_access_h3_acc_frame_settings_typed : Int :=
  4

/-- Alien type: Int -/
def os_net_h3_access_h3_acc_frame_push_promise : AVal :=
  (aRet61 (AVal.int 5))

def os_net_h3_access_h3_acc_frame_push_promise_int : Int :=
  5

@[simp] def os_net_h3_access_h3_acc_frame_push_promise_typed : Int :=
  5

/-- Alien type: Int -/
def os_net_h3_access_h3_acc_frame_goaway : AVal :=
  (aRet61 (AVal.int 7))

def os_net_h3_access_h3_acc_frame_goaway_int : Int :=
  7

@[simp] def os_net_h3_access_h3_acc_frame_goaway_typed : Int :=
  7

/-- Alien type: Int -/
def os_net_h3_access_h3_acc_stream_ctrl : AVal :=
  (aRet61 (AVal.int 0))

def os_net_h3_access_h3_acc_stream_ctrl_int : Int :=
  0

@[simp] def os_net_h3_access_h3_acc_stream_ctrl_typed : Int :=
  0

/-- Alien type: Int -/
def os_net_h3_access_h3_acc_stream_req : AVal :=
  (aRet61 (AVal.int 1))

def os_net_h3_access_h3_acc_stream_req_int : Int :=
  1

@[simp] def os_net_h3_access_h3_acc_stream_req_typed : Int :=
  1

/-- Alien type: Int -/
def os_net_h3_access_h3_acc_uni_control : AVal :=
  (aRet61 (AVal.int 0))

def os_net_h3_access_h3_acc_uni_control_int : Int :=
  0

@[simp] def os_net_h3_access_h3_acc_uni_control_typed : Int :=
  0

/-- Alien type: Int -/
def os_net_h3_access_h3_acc_uni_push : AVal :=
  (aRet61 (AVal.int 1))

def os_net_h3_access_h3_acc_uni_push_int : Int :=
  1

@[simp] def os_net_h3_access_h3_acc_uni_push_typed : Int :=
  1

/-- Alien type: Int -/
def os_net_h3_access_h3_acc_uni_qpack_enc : AVal :=
  (aRet61 (AVal.int 2))

def os_net_h3_access_h3_acc_uni_qpack_enc_int : Int :=
  2

@[simp] def os_net_h3_access_h3_acc_uni_qpack_enc_typed : Int :=
  2

/-- Alien type: Int -/
def os_net_h3_access_h3_acc_uni_qpack_dec : AVal :=
  (aRet61 (AVal.int 3))

def os_net_h3_access_h3_acc_uni_qpack_dec_int : Int :=
  3

@[simp] def os_net_h3_access_h3_acc_uni_qpack_dec_typed : Int :=
  3

/-- Alien type: Int -/
def os_net_h3_access_h3_acc_max_unknown_uni : AVal :=
  (aRet61 (AVal.int 4))

def os_net_h3_access_h3_acc_max_unknown_uni_int : Int :=
  4

@[simp] def os_net_h3_access_h3_acc_max_unknown_uni_typed : Int :=
  4

/-- Alien type: (x : Int) -> Bool -/
def os_net_h3_access_os_net_h3_flag_p (__xal_var_x : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (let __xal_or := (aFxEq __xal_var_x (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_x (AVal.int 1))))

@[simp] def os_net_h3_access_os_net_h3_flag_p_typed (__xal_var_x : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_x) = (aFxWrap 0))) || (decide ((aFxWrap __xal_var_x) = (aFxWrap 1))))

/-- Alien type: (hi30 : Int) -> (lo32 : Int) -> Bool -/
def os_net_h3_access_os_net_h3_vlq_limbs_ok (__xal_var_hi30 : AVal) (__xal_var_lo32 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hi30) (aGuard (aIn61 __xal_var_lo32) (if aTruth (aFxGe __xal_var_hi30 (AVal.int 0)) then (if aTruth (aFxLe __xal_var_hi30 os_net_h3_access_h3_vlq_hi30_max) then (if aTruth (aFxGe __xal_var_lo32 (AVal.int 0)) then (aFxLe __xal_var_lo32 os_net_h3_access_h3_vlq_lo32_max) else AVal.nil) else AVal.nil) else AVal.nil)))

@[simp] def os_net_h3_access_os_net_h3_vlq_limbs_ok_typed (__xal_var_hi30 : Int) (__xal_var_lo32 : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_hi30) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_hi30) <= (aFxWrap os_net_h3_access_h3_vlq_hi30_max_typed) then (if _h : (aFxWrap __xal_var_lo32) >= (aFxWrap 0) then (decide ((aFxWrap __xal_var_lo32) <= (aFxWrap os_net_h3_access_h3_vlq_lo32_max_typed))) else false) else false) else false)

/-- Alien type: (hi30 : Int) -> (lo32 : Int) -> (max_len : Int) -> Int -/
def os_net_h3_access_os_net_h3_vlq_proj_len (__xal_var_hi30 : AVal) (__xal_var_lo32 : AVal) (__xal_var_max_45_len : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hi30) (aGuard (aIn61 __xal_var_lo32) (aGuard (aIn61 __xal_var_max_45_len) (aRet61 (if aTruth (aNot (os_net_h3_access_os_net_h3_vlq_limbs_ok __xal_var_hi30 __xal_var_lo32)) then os_net_h3_access_h3_vlq_invalid else (if aTruth (let __xal_or := (aFxLt __xal_var_max_45_len (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_max_45_len os_net_h3_access_h3_max_id)) then os_net_h3_access_h3_vlq_invalid else (if aTruth (aFxGt __xal_var_hi30 os_net_h3_access_h3_vlq_hi20_max) then os_net_h3_access_h3_vlq_invalid else (let __xal_var_val := (aFxAdd (aFxMul __xal_var_hi30 (AVal.int 4294967296)) __xal_var_lo32); (if aTruth (if aTruth (aFxGe __xal_var_val (AVal.int 0)) then (aFxLe __xal_var_val __xal_var_max_45_len) else AVal.nil) then __xal_var_val else os_net_h3_access_h3_vlq_invalid)))))))))

def os_net_h3_access_os_net_h3_vlq_proj_len_typed (__xal_var_hi30 : Int) (__xal_var_lo32 : Int) (__xal_var_max_45_len : Int) : Int :=
  (if _h : (!(os_net_h3_access_os_net_h3_vlq_limbs_ok_typed __xal_var_hi30 __xal_var_lo32)) then os_net_h3_access_h3_vlq_invalid_typed else (if _h : (if _h : (aFxWrap __xal_var_max_45_len) < (aFxWrap 0) then true else (decide ((aFxWrap __xal_var_max_45_len) > (aFxWrap os_net_h3_access_h3_max_id_typed)))) then os_net_h3_access_h3_vlq_invalid_typed else (if _h : (aFxWrap __xal_var_hi30) > (aFxWrap os_net_h3_access_h3_vlq_hi20_max_typed) then os_net_h3_access_h3_vlq_invalid_typed else (let __xal_var_val := (aFxAddInt (aFxMulInt __xal_var_hi30 4294967296) __xal_var_lo32); (if _h : ((decide ((aFxWrap __xal_var_val) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_val) <= (aFxWrap __xal_var_max_45_len)))) then __xal_var_val else os_net_h3_access_h3_vlq_invalid_typed)))))

/-- Alien type: (hi30 : Int) -> (lo32 : Int) -> (max_len : Int) -> Bool -/
def os_net_h3_access_os_net_h3_vlq_len_ok (__xal_var_hi30 : AVal) (__xal_var_lo32 : AVal) (__xal_var_max_45_len : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hi30) (aGuard (aIn61 __xal_var_lo32) (aGuard (aIn61 __xal_var_max_45_len) (aFxGe (os_net_h3_access_os_net_h3_vlq_proj_len __xal_var_hi30 __xal_var_lo32 __xal_var_max_45_len) (AVal.int 0)))))

@[simp] def os_net_h3_access_os_net_h3_vlq_len_ok_typed (__xal_var_hi30 : Int) (__xal_var_lo32 : Int) (__xal_var_max_45_len : Int) : Bool :=
  (decide ((aFxWrap (os_net_h3_access_os_net_h3_vlq_proj_len_typed __xal_var_hi30 __xal_var_lo32 __xal_var_max_45_len)) >= (aFxWrap 0)))

/-- Alien type: (hi30 : Int) -> (lo32 : Int) -> Int -/
def os_net_h3_access_os_net_h3_vlq_proj_stream_id (__xal_var_hi30 : AVal) (__xal_var_lo32 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hi30) (aGuard (aIn61 __xal_var_lo32) (aRet61 (if aTruth (aNot (os_net_h3_access_os_net_h3_vlq_limbs_ok __xal_var_hi30 __xal_var_lo32)) then os_net_h3_access_h3_vlq_invalid else (if aTruth (aFxGt __xal_var_hi30 os_net_h3_access_h3_vlq_hi20_max) then os_net_h3_access_h3_vlq_invalid else (let __xal_var_val := (aFxAdd (aFxMul __xal_var_hi30 (AVal.int 4294967296)) __xal_var_lo32); (if aTruth (if aTruth (aFxGe __xal_var_val (AVal.int 0)) then (aFxLe __xal_var_val os_net_h3_access_h3_max_id) else AVal.nil) then __xal_var_val else os_net_h3_access_h3_vlq_invalid)))))))

def os_net_h3_access_os_net_h3_vlq_proj_stream_id_typed (__xal_var_hi30 : Int) (__xal_var_lo32 : Int) : Int :=
  (if _h : (!(os_net_h3_access_os_net_h3_vlq_limbs_ok_typed __xal_var_hi30 __xal_var_lo32)) then os_net_h3_access_h3_vlq_invalid_typed else (if _h : (aFxWrap __xal_var_hi30) > (aFxWrap os_net_h3_access_h3_vlq_hi20_max_typed) then os_net_h3_access_h3_vlq_invalid_typed else (let __xal_var_val := (aFxAddInt (aFxMulInt __xal_var_hi30 4294967296) __xal_var_lo32); (if _h : (if _h : (aFxWrap __xal_var_val) >= (aFxWrap 0) then (decide ((aFxWrap __xal_var_val) <= (aFxWrap os_net_h3_access_h3_max_id_typed))) else false) then __xal_var_val else os_net_h3_access_h3_vlq_invalid_typed))))

/-- Alien type: (hi30 : Int) -> (lo32 : Int) -> Bool -/
def os_net_h3_access_os_net_h3_vlq_id_ok (__xal_var_hi30 : AVal) (__xal_var_lo32 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hi30) (aGuard (aIn61 __xal_var_lo32) (aFxGe (os_net_h3_access_os_net_h3_vlq_proj_stream_id __xal_var_hi30 __xal_var_lo32) (AVal.int 0))))

@[simp] def os_net_h3_access_os_net_h3_vlq_id_ok_typed (__xal_var_hi30 : Int) (__xal_var_lo32 : Int) : Bool :=
  (decide ((aFxWrap (os_net_h3_access_os_net_h3_vlq_proj_stream_id_typed __xal_var_hi30 __xal_var_lo32)) >= (aFxWrap 0)))

/-- Alien type: (hi30 : Int) -> (lo32 : Int) -> Int -/
def os_net_h3_access_os_net_h3_vlq_proj_goaway (__xal_var_hi30 : AVal) (__xal_var_lo32 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hi30) (aGuard (aIn61 __xal_var_lo32) (aRet61 (let __xal_var_val := (os_net_h3_access_os_net_h3_vlq_proj_stream_id __xal_var_hi30 __xal_var_lo32); (if aTruth (if aTruth (aFxGe __xal_var_val (AVal.int 0)) then (aFxEq (aFxAnd __xal_var_lo32 (AVal.int 3)) (AVal.int 0)) else AVal.nil) then __xal_var_val else os_net_h3_access_h3_vlq_invalid)))))

@[simp] def os_net_h3_access_os_net_h3_vlq_proj_goaway_typed (__xal_var_hi30 : Int) (__xal_var_lo32 : Int) : Int :=
  (let __xal_var_val := (os_net_h3_access_os_net_h3_vlq_proj_stream_id_typed __xal_var_hi30 __xal_var_lo32); (if _h : ((decide ((aFxWrap __xal_var_val) >= (aFxWrap 0))) && (decide ((aFxWrap (aFxAndInt __xal_var_lo32 3)) = (aFxWrap 0)))) then __xal_var_val else os_net_h3_access_h3_vlq_invalid_typed))

/-- Alien type: (hi30 : Int) -> (lo32 : Int) -> Int -/
def os_net_h3_access_os_net_h3_vlq_proj_type (__xal_var_hi30 : AVal) (__xal_var_lo32 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hi30) (aGuard (aIn61 __xal_var_lo32) (aRet61 (if aTruth (aNot (os_net_h3_access_os_net_h3_vlq_limbs_ok __xal_var_hi30 __xal_var_lo32)) then os_net_h3_access_h3_vlq_invalid else (if aTruth (if aTruth (aFxEq __xal_var_hi30 (AVal.int 0)) then (aFxLe __xal_var_lo32 (AVal.int 9)) else AVal.nil) then __xal_var_lo32 else os_net_h3_access_h3_vlq_unknown_sentinel)))))

@[simp] def os_net_h3_access_os_net_h3_vlq_proj_type_typed (__xal_var_hi30 : Int) (__xal_var_lo32 : Int) : Int :=
  (if _h : (!(os_net_h3_access_os_net_h3_vlq_limbs_ok_typed __xal_var_hi30 __xal_var_lo32)) then os_net_h3_access_h3_vlq_invalid_typed else (if _h : ((decide ((aFxWrap __xal_var_hi30) = (aFxWrap 0))) && (decide ((aFxWrap __xal_var_lo32) <= (aFxWrap 9)))) then __xal_var_lo32 else os_net_h3_access_h3_vlq_unknown_sentinel_typed))

/-- Alien type: (hi30 : Int) -> (lo32 : Int) -> Int -/
def os_net_h3_access_os_net_h3_vlq_frame_type_proj (__xal_var_hi30 : AVal) (__xal_var_lo32 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hi30) (aGuard (aIn61 __xal_var_lo32) (aRet61 (os_net_h3_access_os_net_h3_vlq_proj_type __xal_var_hi30 __xal_var_lo32))))

@[simp] def os_net_h3_access_os_net_h3_vlq_frame_type_proj_typed (__xal_var_hi30 : Int) (__xal_var_lo32 : Int) : Int :=
  (os_net_h3_access_os_net_h3_vlq_proj_type_typed __xal_var_hi30 __xal_var_lo32)

/-- Alien type: (a_hi30 : Int) -> (a_lo32 : Int) -> (b_hi30 : Int) -> (b_lo32 : Int) -> Bool -/
def os_net_h3_access_os_net_h3_settings_key_eq (__xal_var_a_45_hi30 : AVal) (__xal_var_a_45_lo32 : AVal) (__xal_var_b_45_hi30 : AVal) (__xal_var_b_45_lo32 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a_45_hi30) (aGuard (aIn61 __xal_var_a_45_lo32) (aGuard (aIn61 __xal_var_b_45_hi30) (aGuard (aIn61 __xal_var_b_45_lo32) (if aTruth (os_net_h3_access_os_net_h3_vlq_limbs_ok __xal_var_a_45_hi30 __xal_var_a_45_lo32) then (if aTruth (os_net_h3_access_os_net_h3_vlq_limbs_ok __xal_var_b_45_hi30 __xal_var_b_45_lo32) then (if aTruth (aFxEq __xal_var_a_45_hi30 __xal_var_b_45_hi30) then (aFxEq __xal_var_a_45_lo32 __xal_var_b_45_lo32) else AVal.nil) else AVal.nil) else AVal.nil)))))

@[simp] def os_net_h3_access_os_net_h3_settings_key_eq_typed (__xal_var_a_45_hi30 : Int) (__xal_var_a_45_lo32 : Int) (__xal_var_b_45_hi30 : Int) (__xal_var_b_45_lo32 : Int) : Bool :=
  (if _h : (os_net_h3_access_os_net_h3_vlq_limbs_ok_typed __xal_var_a_45_hi30 __xal_var_a_45_lo32) then (if _h : (os_net_h3_access_os_net_h3_vlq_limbs_ok_typed __xal_var_b_45_hi30 __xal_var_b_45_lo32) then (if _h : (aFxWrap __xal_var_a_45_hi30) = (aFxWrap __xal_var_b_45_hi30) then (decide ((aFxWrap __xal_var_a_45_lo32) = (aFxWrap __xal_var_b_45_lo32))) else false) else false) else false)

/-- Alien type: (uni_type : Int) -> (already_seen : Int) -> (unknown_cnt : Int) -> Bool -/
def os_net_h3_access_os_net_h3_uni_stream_ok (__xal_var_uni_45_type : AVal) (__xal_var_already_45_seen : AVal) (__xal_var_unknown_45_cnt : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_uni_45_type) (aGuard (aIn61 __xal_var_already_45_seen) (aGuard (aIn61 __xal_var_unknown_45_cnt) (if aTruth (aNot (os_net_h3_access_os_net_h3_flag_p __xal_var_already_45_seen)) then AVal.nil else (if aTruth (let __xal_or := (aFxLt __xal_var_unknown_45_cnt (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_unknown_45_cnt os_net_h3_access_h3_acc_max_unknown_uni)) then AVal.nil else (if aTruth (aFxEq __xal_var_uni_45_type os_net_h3_access_h3_acc_uni_push) then AVal.nil else (if aTruth (let __xal_or := (aFxEq __xal_var_uni_45_type os_net_h3_access_h3_acc_uni_control); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_uni_45_type os_net_h3_access_h3_acc_uni_qpack_enc); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_uni_45_type os_net_h3_access_h3_acc_uni_qpack_dec))) then (aFxEq __xal_var_already_45_seen (AVal.int 0)) else (if aTruth (let __xal_or := (aFxGe __xal_var_uni_45_type (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_uni_45_type os_net_h3_access_h3_vlq_unknown_sentinel)) then (aFxLt __xal_var_unknown_45_cnt os_net_h3_access_h3_acc_max_unknown_uni) else AVal.nil))))))))

def os_net_h3_access_os_net_h3_uni_stream_ok_typed (__xal_var_uni_45_type : Int) (__xal_var_already_45_seen : Int) (__xal_var_unknown_45_cnt : Int) : Bool :=
  (if _h : (!(os_net_h3_access_os_net_h3_flag_p_typed __xal_var_already_45_seen)) then false else (if _h : (if _h : (aFxWrap __xal_var_unknown_45_cnt) < (aFxWrap 0) then true else (decide ((aFxWrap __xal_var_unknown_45_cnt) > (aFxWrap os_net_h3_access_h3_acc_max_unknown_uni_typed)))) then false else (if _h : (aFxWrap __xal_var_uni_45_type) = (aFxWrap os_net_h3_access_h3_acc_uni_push_typed) then false else (if _h : (if _h : (aFxWrap __xal_var_uni_45_type) = (aFxWrap os_net_h3_access_h3_acc_uni_control_typed) then true else (if _h : (aFxWrap __xal_var_uni_45_type) = (aFxWrap os_net_h3_access_h3_acc_uni_qpack_enc_typed) then true else (decide ((aFxWrap __xal_var_uni_45_type) = (aFxWrap os_net_h3_access_h3_acc_uni_qpack_dec_typed))))) then (decide ((aFxWrap __xal_var_already_45_seen) = (aFxWrap 0))) else (if _h : (if _h : (aFxWrap __xal_var_uni_45_type) >= (aFxWrap 0) then true else (decide ((aFxWrap __xal_var_uni_45_type) = (aFxWrap os_net_h3_access_h3_vlq_unknown_sentinel_typed)))) then (decide ((aFxWrap __xal_var_unknown_45_cnt) < (aFxWrap os_net_h3_access_h3_acc_max_unknown_uni_typed))) else false)))))

/-- Alien type: (is_critical : Int) -> Bool -/
def os_net_h3_access_os_net_h3_uni_close_ok (__xal_var_is_45_critical : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_is_45_critical) (aFxEq __xal_var_is_45_critical (AVal.int 0)))

@[simp] def os_net_h3_access_os_net_h3_uni_close_ok_typed (__xal_var_is_45_critical : Int) : Bool :=
  (decide ((aFxWrap __xal_var_is_45_critical) = (aFxWrap 0)))

/-- Alien type: (uni_type : Int) -> (already_seen : Int) -> (unknown_cnt : Int) -> (is_close : Int) -> Bool -/
def os_net_h3_access_os_net_h3_crit_uni_ok (__xal_var_uni_45_type : AVal) (__xal_var_already_45_seen : AVal) (__xal_var_unknown_45_cnt : AVal) (__xal_var_is_45_close : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_uni_45_type) (aGuard (aIn61 __xal_var_already_45_seen) (aGuard (aIn61 __xal_var_unknown_45_cnt) (aGuard (aIn61 __xal_var_is_45_close) (if aTruth (aNot (os_net_h3_access_os_net_h3_flag_p __xal_var_is_45_close)) then AVal.nil else (if aTruth (aFxEq __xal_var_is_45_close (AVal.int 1)) then (if aTruth (let __xal_or := (aFxEq __xal_var_uni_45_type os_net_h3_access_h3_acc_uni_control); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_uni_45_type os_net_h3_access_h3_acc_uni_qpack_enc); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_uni_45_type os_net_h3_access_h3_acc_uni_qpack_dec))) then AVal.nil else aTrue) else (os_net_h3_access_os_net_h3_uni_stream_ok __xal_var_uni_45_type __xal_var_already_45_seen __xal_var_unknown_45_cnt)))))))

def os_net_h3_access_os_net_h3_crit_uni_ok_typed (__xal_var_uni_45_type : Int) (__xal_var_already_45_seen : Int) (__xal_var_unknown_45_cnt : Int) (__xal_var_is_45_close : Int) : Bool :=
  (if _h : (!(os_net_h3_access_os_net_h3_flag_p_typed __xal_var_is_45_close)) then false else (if _h : (aFxWrap __xal_var_is_45_close) = (aFxWrap 1) then (if _h : (if _h : (aFxWrap __xal_var_uni_45_type) = (aFxWrap os_net_h3_access_h3_acc_uni_control_typed) then true else (if _h : (aFxWrap __xal_var_uni_45_type) = (aFxWrap os_net_h3_access_h3_acc_uni_qpack_enc_typed) then true else (decide ((aFxWrap __xal_var_uni_45_type) = (aFxWrap os_net_h3_access_h3_acc_uni_qpack_dec_typed))))) then false else true) else (os_net_h3_access_os_net_h3_uni_stream_ok_typed __xal_var_uni_45_type __xal_var_already_45_seen __xal_var_unknown_45_cnt)))

/-- Alien type: (prev_id : Int) -> (new_id : Int) -> Bool -/
def os_net_h3_access_os_net_h3_goaway_ok (__xal_var_prev_45_id : AVal) (__xal_var_new_45_id : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_prev_45_id) (aGuard (aIn61 __xal_var_new_45_id) (if aTruth (aFxGe __xal_var_new_45_id (AVal.int 0)) then (if aTruth (aFxLe __xal_var_new_45_id os_net_h3_access_h3_max_id) then (if aTruth (aFxEq (aFxAnd __xal_var_new_45_id (AVal.int 3)) (AVal.int 0)) then (let __xal_or := (aFxEq __xal_var_prev_45_id (AVal.int (-1))); if aTruth __xal_or then __xal_or else (if aTruth (aFxGe __xal_var_prev_45_id (AVal.int 0)) then (if aTruth (aFxLe __xal_var_prev_45_id os_net_h3_access_h3_max_id) then (if aTruth (aFxEq (aFxAnd __xal_var_prev_45_id (AVal.int 3)) (AVal.int 0)) then (aFxLe __xal_var_new_45_id __xal_var_prev_45_id) else AVal.nil) else AVal.nil) else AVal.nil)) else AVal.nil) else AVal.nil) else AVal.nil)))

def os_net_h3_access_os_net_h3_goaway_ok_typed (__xal_var_prev_45_id : Int) (__xal_var_new_45_id : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_new_45_id) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_new_45_id) <= (aFxWrap os_net_h3_access_h3_max_id_typed) then (if _h : (aFxWrap (aFxAndInt __xal_var_new_45_id 3)) = (aFxWrap 0) then (if _h : (aFxWrap __xal_var_prev_45_id) = (aFxWrap (-1)) then true else (if _h : (aFxWrap __xal_var_prev_45_id) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_prev_45_id) <= (aFxWrap os_net_h3_access_h3_max_id_typed) then (if _h : (aFxWrap (aFxAndInt __xal_var_prev_45_id 3)) = (aFxWrap 0) then (decide ((aFxWrap __xal_var_new_45_id) <= (aFxWrap __xal_var_prev_45_id))) else false) else false) else false)) else false) else false) else false)

/-- Alien type: (settings_seen : Int) -> (prev_id : Int) -> (new_id : Int) -> Bool -/
def os_net_h3_access_os_net_h3_goaway_step_ok (__xal_var_settings_45_seen : AVal) (__xal_var_prev_45_id : AVal) (__xal_var_new_45_id : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_settings_45_seen) (aGuard (aIn61 __xal_var_prev_45_id) (aGuard (aIn61 __xal_var_new_45_id) (if aTruth (aFxEq __xal_var_settings_45_seen (AVal.int 1)) then (os_net_h3_access_os_net_h3_goaway_ok __xal_var_prev_45_id __xal_var_new_45_id) else AVal.nil))))

@[simp] def os_net_h3_access_os_net_h3_goaway_step_ok_typed (__xal_var_settings_45_seen : Int) (__xal_var_prev_45_id : Int) (__xal_var_new_45_id : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_settings_45_seen) = (aFxWrap 1) then (os_net_h3_access_os_net_h3_goaway_ok_typed __xal_var_prev_45_id __xal_var_new_45_id) else false)

/-- Alien type: (goaway_id : Int) -> (next_stream_id : Int) -> Bool -/
def os_net_h3_access_os_net_h3_goaway_admit_ok (__xal_var_goaway_45_id : AVal) (__xal_var_next_45_stream_45_id : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_goaway_45_id) (aGuard (aIn61 __xal_var_next_45_stream_45_id) (if aTruth (aFxGe __xal_var_next_45_stream_45_id (AVal.int 0)) then (if aTruth (aFxLe __xal_var_next_45_stream_45_id os_net_h3_access_h3_max_id) then (if aTruth (aFxEq (aFxAnd __xal_var_next_45_stream_45_id (AVal.int 3)) (AVal.int 0)) then (let __xal_or := (aFxEq __xal_var_goaway_45_id (AVal.int (-1))); if aTruth __xal_or then __xal_or else (if aTruth (aFxGe __xal_var_goaway_45_id (AVal.int 0)) then (if aTruth (aFxLe __xal_var_goaway_45_id os_net_h3_access_h3_max_id) then (aFxLt __xal_var_next_45_stream_45_id __xal_var_goaway_45_id) else AVal.nil) else AVal.nil)) else AVal.nil) else AVal.nil) else AVal.nil)))

def os_net_h3_access_os_net_h3_goaway_admit_ok_typed (__xal_var_goaway_45_id : Int) (__xal_var_next_45_stream_45_id : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_next_45_stream_45_id) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_next_45_stream_45_id) <= (aFxWrap os_net_h3_access_h3_max_id_typed) then (if _h : (aFxWrap (aFxAndInt __xal_var_next_45_stream_45_id 3)) = (aFxWrap 0) then (if _h : (aFxWrap __xal_var_goaway_45_id) = (aFxWrap (-1)) then true else (if _h : (aFxWrap __xal_var_goaway_45_id) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_goaway_45_id) <= (aFxWrap os_net_h3_access_h3_max_id_typed) then (decide ((aFxWrap __xal_var_next_45_stream_45_id) < (aFxWrap __xal_var_goaway_45_id))) else false) else false)) else false) else false) else false)

/-- Alien type: (ric : Int) -> (delta_base : Int) -> Bool -/
def os_net_h3_access_os_net_h3_qpack_prefix_ok (__xal_var_ric : AVal) (__xal_var_delta_45_base : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ric) (aGuard (aIn61 __xal_var_delta_45_base) (if aTruth (aFxEq __xal_var_ric (AVal.int 0)) then (aFxEq __xal_var_delta_45_base (AVal.int 0)) else AVal.nil)))

@[simp] def os_net_h3_access_os_net_h3_qpack_prefix_ok_typed (__xal_var_ric : Int) (__xal_var_delta_45_base : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_ric) = (aFxWrap 0))) && (decide ((aFxWrap __xal_var_delta_45_base) = (aFxWrap 0))))

/-- Alien type: (ric : Int) -> (sign_bit : Int) -> (delta_base : Int) -> Bool -/
def os_net_h3_access_os_net_h3_qpack_static_ok (__xal_var_ric : AVal) (__xal_var_sign_45_bit : AVal) (__xal_var_delta_45_base : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ric) (aGuard (aIn61 __xal_var_sign_45_bit) (aGuard (aIn61 __xal_var_delta_45_base) (if aTruth (aFxEq __xal_var_ric (AVal.int 0)) then (if aTruth (aFxEq __xal_var_sign_45_bit (AVal.int 0)) then (aFxEq __xal_var_delta_45_base (AVal.int 0)) else AVal.nil) else AVal.nil))))

@[simp] def os_net_h3_access_os_net_h3_qpack_static_ok_typed (__xal_var_ric : Int) (__xal_var_sign_45_bit : Int) (__xal_var_delta_45_base : Int) : Bool :=
  (((decide ((aFxWrap __xal_var_ric) = (aFxWrap 0))) && (decide ((aFxWrap __xal_var_sign_45_bit) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_delta_45_base) = (aFxWrap 0))))

/-- Alien type: (hi30 : Int) -> (lo32 : Int) -> Bool -/
def os_net_h3_access_os_net_h3_settings_key_forbidden_p (__xal_var_hi30 : AVal) (__xal_var_lo32 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hi30) (aGuard (aIn61 __xal_var_lo32) (if aTruth (aFxEq __xal_var_hi30 (AVal.int 0)) then (if aTruth (aFxGe __xal_var_lo32 (AVal.int 2)) then (aFxLe __xal_var_lo32 (AVal.int 5)) else AVal.nil) else AVal.nil)))

@[simp] def os_net_h3_access_os_net_h3_settings_key_forbidden_p_typed (__xal_var_hi30 : Int) (__xal_var_lo32 : Int) : Bool :=
  (((decide ((aFxWrap __xal_var_hi30) = (aFxWrap 0))) && (decide ((aFxWrap __xal_var_lo32) >= (aFxWrap 2)))) && (decide ((aFxWrap __xal_var_lo32) <= (aFxWrap 5))))

/-- Alien type: (settings_seen : Int) -> (is_dup : Int) -> (key_hi30 : Int) -> (key_lo32 : Int) -> Bool -/
def os_net_h3_access_os_net_h3_settings_ok (__xal_var_settings_45_seen : AVal) (__xal_var_is_45_dup : AVal) (__xal_var_key_45_hi30 : AVal) (__xal_var_key_45_lo32 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_settings_45_seen) (aGuard (aIn61 __xal_var_is_45_dup) (aGuard (aIn61 __xal_var_key_45_hi30) (aGuard (aIn61 __xal_var_key_45_lo32) (if aTruth (aFxEq __xal_var_settings_45_seen (AVal.int 0)) then (if aTruth (aFxEq __xal_var_is_45_dup (AVal.int 0)) then (if aTruth (os_net_h3_access_os_net_h3_vlq_limbs_ok __xal_var_key_45_hi30 __xal_var_key_45_lo32) then (aNot (os_net_h3_access_os_net_h3_settings_key_forbidden_p __xal_var_key_45_hi30 __xal_var_key_45_lo32)) else AVal.nil) else AVal.nil) else AVal.nil)))))

@[simp] def os_net_h3_access_os_net_h3_settings_ok_typed (__xal_var_settings_45_seen : Int) (__xal_var_is_45_dup : Int) (__xal_var_key_45_hi30 : Int) (__xal_var_key_45_lo32 : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_settings_45_seen) = (aFxWrap 0) then (if _h : (aFxWrap __xal_var_is_45_dup) = (aFxWrap 0) then (if _h : (os_net_h3_access_os_net_h3_vlq_limbs_ok_typed __xal_var_key_45_hi30 __xal_var_key_45_lo32) then (!(os_net_h3_access_os_net_h3_settings_key_forbidden_p_typed __xal_var_key_45_hi30 __xal_var_key_45_lo32)) else false) else false) else false)

/-- Alien type: (ft : Int) -> Bool -/
def os_net_h3_access_os_net_h3_frame_reserved_acc_p (__xal_var_ft : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ft) (let __xal_or := (aFxEq __xal_var_ft (AVal.int 2)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_ft (AVal.int 6)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_ft (AVal.int 8)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_ft (AVal.int 9))))))

@[simp] def os_net_h3_access_os_net_h3_frame_reserved_acc_p_typed (__xal_var_ft : Int) : Bool :=
  ((((decide ((aFxWrap __xal_var_ft) = (aFxWrap 2))) || (decide ((aFxWrap __xal_var_ft) = (aFxWrap 6)))) || (decide ((aFxWrap __xal_var_ft) = (aFxWrap 8)))) || (decide ((aFxWrap __xal_var_ft) = (aFxWrap 9))))

/-- Alien type: (stream_kind : Int) -> (frame_type : Int) -> Bool -/
def os_net_h3_access_os_net_h3_frame_allowed_ok (__xal_var_stream_45_kind : AVal) (__xal_var_frame_45_type : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_stream_45_kind) (aGuard (aIn61 __xal_var_frame_45_type) (if aTruth (aFxEq __xal_var_frame_45_type os_net_h3_access_h3_vlq_invalid) then AVal.nil else (if aTruth (os_net_h3_access_os_net_h3_frame_reserved_acc_p __xal_var_frame_45_type) then AVal.nil else (if aTruth (aFxEq __xal_var_frame_45_type os_net_h3_access_h3_acc_frame_push_promise) then AVal.nil else (if aTruth (aFxEq __xal_var_stream_45_kind os_net_h3_access_h3_acc_stream_ctrl) then (let __xal_or := (aFxEq __xal_var_frame_45_type os_net_h3_access_h3_acc_frame_settings); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_frame_45_type os_net_h3_access_h3_acc_frame_goaway); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_frame_45_type os_net_h3_access_h3_acc_frame_cancel_push); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_frame_45_type os_net_h3_access_h3_vlq_unknown_sentinel)))) else (if aTruth (aFxEq __xal_var_stream_45_kind os_net_h3_access_h3_acc_stream_req) then (let __xal_or := (aFxEq __xal_var_frame_45_type os_net_h3_access_h3_acc_frame_data); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_frame_45_type os_net_h3_access_h3_acc_frame_headers); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_frame_45_type os_net_h3_access_h3_vlq_unknown_sentinel))) else AVal.nil)))))))

def os_net_h3_access_os_net_h3_frame_allowed_ok_typed (__xal_var_stream_45_kind : Int) (__xal_var_frame_45_type : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_frame_45_type) = (aFxWrap os_net_h3_access_h3_vlq_invalid_typed) then false else (if _h : (os_net_h3_access_os_net_h3_frame_reserved_acc_p_typed __xal_var_frame_45_type) then false else (if _h : (aFxWrap __xal_var_frame_45_type) = (aFxWrap os_net_h3_access_h3_acc_frame_push_promise_typed) then false else (if _h : (aFxWrap __xal_var_stream_45_kind) = (aFxWrap os_net_h3_access_h3_acc_stream_ctrl_typed) then (if _h : (aFxWrap __xal_var_frame_45_type) = (aFxWrap os_net_h3_access_h3_acc_frame_settings_typed) then true else (if _h : (aFxWrap __xal_var_frame_45_type) = (aFxWrap os_net_h3_access_h3_acc_frame_goaway_typed) then true else (if _h : (aFxWrap __xal_var_frame_45_type) = (aFxWrap os_net_h3_access_h3_acc_frame_cancel_push_typed) then true else (decide ((aFxWrap __xal_var_frame_45_type) = (aFxWrap os_net_h3_access_h3_vlq_unknown_sentinel_typed)))))) else (if _h : (aFxWrap __xal_var_stream_45_kind) = (aFxWrap os_net_h3_access_h3_acc_stream_req_typed) then (if _h : (aFxWrap __xal_var_frame_45_type) = (aFxWrap os_net_h3_access_h3_acc_frame_data_typed) then true else (if _h : (aFxWrap __xal_var_frame_45_type) = (aFxWrap os_net_h3_access_h3_acc_frame_headers_typed) then true else (decide ((aFxWrap __xal_var_frame_45_type) = (aFxWrap os_net_h3_access_h3_vlq_unknown_sentinel_typed))))) else false)))))

/-- Alien type: (worker_done : Int) -> (transport_done : Int) -> Bool -/
def os_net_h3_access_os_net_h3_k7_credit_ok (__xal_var_worker_45_done : AVal) (__xal_var_transport_45_done : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_worker_45_done) (aGuard (aIn61 __xal_var_transport_45_done) (if aTruth (aFxEq __xal_var_worker_45_done (AVal.int 1)) then (aFxEq __xal_var_transport_45_done (AVal.int 1)) else AVal.nil)))

@[simp] def os_net_h3_access_os_net_h3_k7_credit_ok_typed (__xal_var_worker_45_done : Int) (__xal_var_transport_45_done : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_worker_45_done) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_transport_45_done) = (aFxWrap 1))))

end OsNetH3Extracted
