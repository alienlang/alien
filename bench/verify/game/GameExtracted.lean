-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace GameExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

/-- Alien type: Int -/
def game_core_step_ag_fixed_dt_default : AVal :=
  (aRet61 (AVal.int 16667))

def game_core_step_ag_fixed_dt_default_int : Int :=
  16667

@[simp] def game_core_step_ag_fixed_dt_default_typed : Int :=
  16667

/-- Alien type: Int -/
def game_core_step_ag_max_dt_us : AVal :=
  (aRet61 (AVal.int 100000))

def game_core_step_ag_max_dt_us_int : Int :=
  100000

@[simp] def game_core_step_ag_max_dt_us_typed : Int :=
  100000

/-- Alien type: Int -/
def game_core_step_ag_max_substeps : AVal :=
  (aRet61 (AVal.int 4))

def game_core_step_ag_max_substeps_int : Int :=
  4

@[simp] def game_core_step_ag_max_substeps_typed : Int :=
  4

/-- Alien type: Int -/
def game_core_step_ag_checkpoint_period : AVal :=
  (aRet61 (AVal.int 60))

def game_core_step_ag_checkpoint_period_int : Int :=
  60

@[simp] def game_core_step_ag_checkpoint_period_typed : Int :=
  60

/-- Alien type: Int -/
def game_core_step_ag_probation_ticks : AVal :=
  (aRet61 (AVal.int 120))

def game_core_step_ag_probation_ticks_int : Int :=
  120

@[simp] def game_core_step_ag_probation_ticks_typed : Int :=
  120

/-- Alien type: (fixed_dt : Int) -> Bool -/
def game_core_step_ag_valid_fixed_dt_p (__xal_var_fixed_45_dt : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_fixed_45_dt) (if aTruth (aFxGe __xal_var_fixed_45_dt (AVal.int 4167)) then (aFxLe __xal_var_fixed_45_dt (AVal.int 33333)) else AVal.nil))

@[simp] def game_core_step_ag_valid_fixed_dt_p_typed (__xal_var_fixed_45_dt : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_fixed_45_dt) >= (aFxWrap 4167))) && (decide ((aFxWrap __xal_var_fixed_45_dt) <= (aFxWrap 33333))))

/-- Alien type: (dt_us : Int) -> Bool -/
def game_core_step_ag_valid_dt_p (__xal_var_dt_45_us : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_dt_45_us) (if aTruth (aFxGe __xal_var_dt_45_us (AVal.int 0)) then (aFxLe __xal_var_dt_45_us (AVal.int 100000)) else AVal.nil))

@[simp] def game_core_step_ag_valid_dt_p_typed (__xal_var_dt_45_us : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_dt_45_us) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_dt_45_us) <= (aFxWrap 100000))))

/-- Alien type: (dt_us : Int) -> Int -/
def game_core_step_ag_clamp_dt (__xal_var_dt_45_us : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_dt_45_us) (aRet61 (if aTruth (aFxLt __xal_var_dt_45_us (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxGt __xal_var_dt_45_us (AVal.int 100000)) then (AVal.int 100000) else __xal_var_dt_45_us))))

@[simp] def game_core_step_ag_clamp_dt_typed (__xal_var_dt_45_us : Int) : Int :=
  (if _h : (aFxWrap __xal_var_dt_45_us) < (aFxWrap 0) then 0 else (if _h : (aFxWrap __xal_var_dt_45_us) > (aFxWrap 100000) then 100000 else __xal_var_dt_45_us))

/-- Alien type: (accum : Int) -> (dt_us : Int) -> (fixed_dt : Int) -> (max_sub : Int) -> Int -/
def game_core_step_ag_step_count (__xal_var_accum : AVal) (__xal_var_dt_45_us : AVal) (__xal_var_fixed_45_dt : AVal) (__xal_var_max_45_sub : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_accum) (aGuard (aIn61 __xal_var_dt_45_us) (aGuard (aIn61 __xal_var_fixed_45_dt) (aGuard (aIn61 __xal_var_max_45_sub) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_accum (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_dt_45_us (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLe __xal_var_fixed_45_dt (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxLe __xal_var_max_45_sub (AVal.int 0))))) then (AVal.int 0) else (let __xal_var_raw := (aFxDiv (aFxAdd __xal_var_accum __xal_var_dt_45_us) __xal_var_fixed_45_dt); (if aTruth (aFxGt __xal_var_raw __xal_var_max_45_sub) then __xal_var_max_45_sub else __xal_var_raw))))))))

@[simp] def game_core_step_ag_step_count_typed (__xal_var_accum : Int) (__xal_var_dt_45_us : Int) (__xal_var_fixed_45_dt : Int) (__xal_var_max_45_sub : Int) : Int :=
  (if _h : ((((decide ((aFxWrap __xal_var_accum) < (aFxWrap 0))) || (decide ((aFxWrap __xal_var_dt_45_us) < (aFxWrap 0)))) || (decide ((aFxWrap __xal_var_fixed_45_dt) <= (aFxWrap 0)))) || (decide ((aFxWrap __xal_var_max_45_sub) <= (aFxWrap 0)))) then 0 else (let __xal_var_raw := (aFxDivInt (aFxAddInt __xal_var_accum __xal_var_dt_45_us) __xal_var_fixed_45_dt); (if _h : (aFxWrap __xal_var_raw) > (aFxWrap __xal_var_max_45_sub) then __xal_var_max_45_sub else __xal_var_raw)))

/-- Alien type: (accum : Int) -> (dt_us : Int) -> (fixed_dt : Int) -> (max_sub : Int) -> Int -/
def game_core_step_ag_next_accum (__xal_var_accum : AVal) (__xal_var_dt_45_us : AVal) (__xal_var_fixed_45_dt : AVal) (__xal_var_max_45_sub : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_accum) (aGuard (aIn61 __xal_var_dt_45_us) (aGuard (aIn61 __xal_var_fixed_45_dt) (aGuard (aIn61 __xal_var_max_45_sub) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_accum (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_dt_45_us (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLe __xal_var_fixed_45_dt (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxLe __xal_var_max_45_sub (AVal.int 0))))) then (AVal.int 0) else (let __xal_var_total := (aFxAdd __xal_var_accum __xal_var_dt_45_us); (let __xal_var_steps := (game_core_step_ag_step_count __xal_var_accum __xal_var_dt_45_us __xal_var_fixed_45_dt __xal_var_max_45_sub); (let __xal_var_rem := (aFxSub __xal_var_total (aFxMul __xal_var_steps __xal_var_fixed_45_dt)); (if aTruth (aFxGe __xal_var_rem __xal_var_fixed_45_dt) then (aFxSub __xal_var_fixed_45_dt (AVal.int 1)) else __xal_var_rem))))))))))

def game_core_step_ag_next_accum_typed (__xal_var_accum : Int) (__xal_var_dt_45_us : Int) (__xal_var_fixed_45_dt : Int) (__xal_var_max_45_sub : Int) : Int :=
  (if _h : ((((decide ((aFxWrap __xal_var_accum) < (aFxWrap 0))) || (decide ((aFxWrap __xal_var_dt_45_us) < (aFxWrap 0)))) || (decide ((aFxWrap __xal_var_fixed_45_dt) <= (aFxWrap 0)))) || (decide ((aFxWrap __xal_var_max_45_sub) <= (aFxWrap 0)))) then 0 else (let __xal_var_total := (aFxAddInt __xal_var_accum __xal_var_dt_45_us); (let __xal_var_steps := (game_core_step_ag_step_count_typed __xal_var_accum __xal_var_dt_45_us __xal_var_fixed_45_dt __xal_var_max_45_sub); (let __xal_var_rem := (aFxSubInt __xal_var_total (aFxMulInt __xal_var_steps __xal_var_fixed_45_dt)); (if _h : (aFxWrap __xal_var_rem) >= (aFxWrap __xal_var_fixed_45_dt) then (aFxSubInt __xal_var_fixed_45_dt 1) else __xal_var_rem)))))

/-- Alien type: (accum : Int) -> (fixed_dt : Int) -> Int -/
def game_core_step_ag_alpha_q16 (__xal_var_accum : AVal) (__xal_var_fixed_45_dt : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_accum) (aGuard (aIn61 __xal_var_fixed_45_dt) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_accum (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxLe __xal_var_fixed_45_dt (AVal.int 0))) then (AVal.int 0) else (let __xal_var_q := (aFxDiv (aFxMul __xal_var_accum (AVal.int 65536)) __xal_var_fixed_45_dt); (if aTruth (aFxGt __xal_var_q (AVal.int 65535)) then (AVal.int 65535) else __xal_var_q))))))

@[simp] def game_core_step_ag_alpha_q16_typed (__xal_var_accum : Int) (__xal_var_fixed_45_dt : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_accum) < (aFxWrap 0))) || (decide ((aFxWrap __xal_var_fixed_45_dt) <= (aFxWrap 0)))) then 0 else (let __xal_var_q := (aFxDivInt (aFxMulInt __xal_var_accum 65536) __xal_var_fixed_45_dt); (if _h : (aFxWrap __xal_var_q) > (aFxWrap 65535) then 65535 else __xal_var_q)))

/-- Alien type: (pending : Int) -> (incoming : Int) -> Int -/
def game_core_step_ag_latch_edges (__xal_var_pending : AVal) (__xal_var_incoming : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pending) (aGuard (aIn61 __xal_var_incoming) (aRet61 (aFxAnd (aFxOr __xal_var_pending __xal_var_incoming) (AVal.int 65535)))))

def game_core_step_ag_latch_edges_int (__xal_var_pending : Int) (__xal_var_incoming : Int) : Int :=
  (aFxAndInt (aFxOrInt __xal_var_pending __xal_var_incoming) 65535)

@[simp] def game_core_step_ag_latch_edges_typed (__xal_var_pending : Int) (__xal_var_incoming : Int) : Int :=
  (aFxAndInt (aFxOrInt __xal_var_pending __xal_var_incoming) 65535)

/-- Alien type: (cur_tick : Int) -> (last_tick : Int) -> Int -/
def game_core_step_ag_u32_delta (__xal_var_cur_45_tick : AVal) (__xal_var_last_45_tick : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cur_45_tick) (aGuard (aIn61 __xal_var_last_45_tick) (aRet61 (aFxAnd (aFxSub __xal_var_cur_45_tick __xal_var_last_45_tick) (AVal.int 4294967295)))))

def game_core_step_ag_u32_delta_int (__xal_var_cur_45_tick : Int) (__xal_var_last_45_tick : Int) : Int :=
  (aFxAndInt (aFxSubInt __xal_var_cur_45_tick __xal_var_last_45_tick) 4294967295)

@[simp] def game_core_step_ag_u32_delta_typed (__xal_var_cur_45_tick : Int) (__xal_var_last_45_tick : Int) : Int :=
  (aFxAndInt (aFxSubInt __xal_var_cur_45_tick __xal_var_last_45_tick) 4294967295)

/-- Alien type: (cur_tick : Int) -> (last_tick : Int) -> (period : Int) -> Bool -/
def game_core_step_ag_checkpoint_due_p (__xal_var_cur_45_tick : AVal) (__xal_var_last_45_tick : AVal) (__xal_var_period : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cur_45_tick) (aGuard (aIn61 __xal_var_last_45_tick) (aGuard (aIn61 __xal_var_period) (if aTruth (aFxGt __xal_var_period (AVal.int 0)) then (aFxGe (game_core_step_ag_u32_delta __xal_var_cur_45_tick __xal_var_last_45_tick) __xal_var_period) else AVal.nil))))

@[simp] def game_core_step_ag_checkpoint_due_p_typed (__xal_var_cur_45_tick : Int) (__xal_var_last_45_tick : Int) (__xal_var_period : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_period) > (aFxWrap 0) then (decide ((aFxWrap (game_core_step_ag_u32_delta_typed __xal_var_cur_45_tick __xal_var_last_45_tick)) >= (aFxWrap __xal_var_period))) else false)

/-- Alien type: (catchup_rem : Int) -> (single_tick : Int) -> (dt_us : Int) -> (steps : Int) -> Int -/
def game_core_step_ag_step_return_code (__xal_var_catchup_45_rem : AVal) (__xal_var_single_45_tick : AVal) (__xal_var_dt_45_us : AVal) (__xal_var_steps : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_catchup_45_rem) (aGuard (aIn61 __xal_var_single_45_tick) (aGuard (aIn61 __xal_var_dt_45_us) (aGuard (aIn61 __xal_var_steps) (aRet61 (if aTruth (aFxLt __xal_var_catchup_45_rem (AVal.int 0)) then (AVal.int (-2)) else (if aTruth (aFxGt __xal_var_catchup_45_rem (AVal.int 0)) then (if aTruth (let __xal_or := (aFxEq __xal_var_single_45_tick (AVal.int 0)); if aTruth __xal_or then __xal_or else (aNot (aFxEq __xal_var_dt_45_us (AVal.int 0)))) then (AVal.int (-2)) else (if aTruth (aFxGt __xal_var_catchup_45_rem (AVal.int 1)) then (AVal.int 2) else (AVal.int 1))) else (if aTruth (aNot (game_core_step_ag_valid_dt_p __xal_var_dt_45_us)) then (AVal.int (-2)) else (if aTruth (aFxEq __xal_var_single_45_tick (AVal.int 0)) then (if aTruth (aFxLt __xal_var_steps (AVal.int 0)) then (AVal.int (-2)) else __xal_var_steps) else (if aTruth (aFxLe __xal_var_steps (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxGt __xal_var_steps (AVal.int 1)) then (AVal.int 2) else (AVal.int 1))))))))))))

def game_core_step_ag_step_return_code_typed (__xal_var_catchup_45_rem : Int) (__xal_var_single_45_tick : Int) (__xal_var_dt_45_us : Int) (__xal_var_steps : Int) : Int :=
  (if _h : (aFxWrap __xal_var_catchup_45_rem) < (aFxWrap 0) then (-2) else (if _h : (aFxWrap __xal_var_catchup_45_rem) > (aFxWrap 0) then (if _h : ((decide ((aFxWrap __xal_var_single_45_tick) = (aFxWrap 0))) || (!(decide ((aFxWrap __xal_var_dt_45_us) = (aFxWrap 0))))) then (-2) else (if _h : (aFxWrap __xal_var_catchup_45_rem) > (aFxWrap 1) then 2 else 1)) else (if _h : (!(game_core_step_ag_valid_dt_p_typed __xal_var_dt_45_us)) then (-2) else (if _h : (aFxWrap __xal_var_single_45_tick) = (aFxWrap 0) then (if _h : (aFxWrap __xal_var_steps) < (aFxWrap 0) then (-2) else __xal_var_steps) else (if _h : (aFxWrap __xal_var_steps) <= (aFxWrap 0) then 0 else (if _h : (aFxWrap __xal_var_steps) > (aFxWrap 1) then 2 else 1))))))

/-- Alien type: Int -/
def game_agin_frame_agin_header_bytes : AVal :=
  (aRet61 (AVal.int 64))

def game_agin_frame_agin_header_bytes_int : Int :=
  64

@[simp] def game_agin_frame_agin_header_bytes_typed : Int :=
  64

/-- Alien type: Int -/
def game_agin_frame_agin_slot_bytes : AVal :=
  (aRet61 (AVal.int 16))

def game_agin_frame_agin_slot_bytes_int : Int :=
  16

@[simp] def game_agin_frame_agin_slot_bytes_typed : Int :=
  16

/-- Alien type: Int -/
def game_agin_frame_agin_max_touches : AVal :=
  (aRet61 (AVal.int 4))

def game_agin_frame_agin_max_touches_int : Int :=
  4

@[simp] def game_agin_frame_agin_max_touches_typed : Int :=
  4

/-- Alien type: Int -/
def game_agin_frame_agin_max_bytes : AVal :=
  (aRet61 (AVal.int 128))

def game_agin_frame_agin_max_bytes_int : Int :=
  128

@[simp] def game_agin_frame_agin_max_bytes_typed : Int :=
  128

/-- Alien type: (touch_count : Int) -> Int -/
def game_agin_frame_agin_expected_bytes (__xal_var_touch_45_count : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_touch_45_count) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_touch_45_count (AVal.int 0)) then (aFxLe __xal_var_touch_45_count (AVal.int 4)) else AVal.nil) then (aFxAdd (AVal.int 64) (aFxMul __xal_var_touch_45_count (AVal.int 16))) else (AVal.int (-2)))))

@[simp] def game_agin_frame_agin_expected_bytes_typed (__xal_var_touch_45_count : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_touch_45_count) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_touch_45_count) <= (aFxWrap 4)))) then (aFxAddInt 64 (aFxMulInt __xal_var_touch_45_count 16)) else (-2))

/-- Alien type: (version : Int) -> (flags : Int) -> (touch_count : Int) -> (in_len : Int) -> (pad0 : Int) -> Bool -/
def game_agin_frame_agin_valid_header_p (__xal_var_version : AVal) (__xal_var_flags : AVal) (__xal_var_touch_45_count : AVal) (__xal_var_in_45_len : AVal) (__xal_var_pad0 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_version) (aGuard (aIn61 __xal_var_flags) (aGuard (aIn61 __xal_var_touch_45_count) (aGuard (aIn61 __xal_var_in_45_len) (aGuard (aIn61 __xal_var_pad0) (if aTruth (aFxEq __xal_var_version (AVal.int 1)) then (if aTruth (aFxEq (aFxAnd __xal_var_flags (AVal.int 3)) __xal_var_flags) then (if aTruth (aFxGe __xal_var_flags (AVal.int 0)) then (if aTruth (aFxEq __xal_var_pad0 (AVal.int 0)) then (if aTruth (aFxGe __xal_var_touch_45_count (AVal.int 0)) then (if aTruth (aFxLe __xal_var_touch_45_count (AVal.int 4)) then (aFxEq __xal_var_in_45_len (game_agin_frame_agin_expected_bytes __xal_var_touch_45_count)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))

def game_agin_frame_agin_valid_header_p_typed (__xal_var_version : Int) (__xal_var_flags : Int) (__xal_var_touch_45_count : Int) (__xal_var_in_45_len : Int) (__xal_var_pad0 : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_version) = (aFxWrap 1) then (if _h : (aFxWrap (aFxAndInt __xal_var_flags 3)) = (aFxWrap __xal_var_flags) then (if _h : (aFxWrap __xal_var_flags) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_pad0) = (aFxWrap 0) then (if _h : (aFxWrap __xal_var_touch_45_count) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_touch_45_count) <= (aFxWrap 4) then (decide ((aFxWrap __xal_var_in_45_len) = (aFxWrap (game_agin_frame_agin_expected_bytes_typed __xal_var_touch_45_count)))) else false) else false) else false) else false) else false) else false)

/-- Alien type: (phase_flags : Int) -> Bool -/
def game_agin_frame_agin_valid_touch_phase_p (__xal_var_phase_45_flags : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_phase_45_flags) (if aTruth (aFxGe __xal_var_phase_45_flags (AVal.int 0)) then (aFxLe __xal_var_phase_45_flags (AVal.int 7)) else AVal.nil))

@[simp] def game_agin_frame_agin_valid_touch_phase_p_typed (__xal_var_phase_45_flags : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_phase_45_flags) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_phase_45_flags) <= (aFxWrap 7))))

/-- Alien type: (phase_flags : Int) -> Bool -/
def game_agin_frame_agin_slot_kept_on_continuation_p (__xal_var_phase_45_flags : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_phase_45_flags) (if aTruth (game_agin_frame_agin_valid_touch_phase_p __xal_var_phase_45_flags) then (aFxLe (aFxAnd __xal_var_phase_45_flags (AVal.int 3)) (AVal.int 1)) else AVal.nil))

@[simp] def game_agin_frame_agin_slot_kept_on_continuation_p_typed (__xal_var_phase_45_flags : Int) : Bool :=
  ((game_agin_frame_agin_valid_touch_phase_p_typed __xal_var_phase_45_flags) && (decide ((aFxWrap (aFxAndInt __xal_var_phase_45_flags 3)) <= (aFxWrap 1))))

/-- Alien type: (phase_flags : Int) -> Int -/
def game_agin_frame_agin_continuation_phase (__xal_var_phase_45_flags : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_phase_45_flags) (aRet61 (if aTruth (game_agin_frame_agin_slot_kept_on_continuation_p __xal_var_phase_45_flags) then (AVal.int 1) else (AVal.int (-1)))))

@[simp] def game_agin_frame_agin_continuation_phase_typed (__xal_var_phase_45_flags : Int) : Int :=
  (if _h : (game_agin_frame_agin_slot_kept_on_continuation_p_typed __xal_var_phase_45_flags) then 1 else (-1))

/-- Alien type: (ptr_flags : Int) -> Int -/
def game_agin_frame_agin_continuation_ptr_flags (__xal_var_ptr_45_flags : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ptr_45_flags) (aRet61 (aFxAnd __xal_var_ptr_45_flags (AVal.int 1))))

def game_agin_frame_agin_continuation_ptr_flags_int (__xal_var_ptr_45_flags : Int) : Int :=
  (aFxAndInt __xal_var_ptr_45_flags 1)

@[simp] def game_agin_frame_agin_continuation_ptr_flags_typed (__xal_var_ptr_45_flags : Int) : Int :=
  (aFxAndInt __xal_var_ptr_45_flags 1)

/-- Alien type: Int -/
def game_agdl_frame_agdl_header_bytes : AVal :=
  (aRet61 (AVal.int 40))

def game_agdl_frame_agdl_header_bytes_int : Int :=
  40

@[simp] def game_agdl_frame_agdl_header_bytes_typed : Int :=
  40

/-- Alien type: Int -/
def game_agdl_frame_agdl_max_cmds : AVal :=
  (aRet61 (AVal.int 4096))

def game_agdl_frame_agdl_max_cmds_int : Int :=
  4096

@[simp] def game_agdl_frame_agdl_max_cmds_typed : Int :=
  4096

/-- Alien type: Int -/
def game_agdl_frame_agdl_max_bytes : AVal :=
  (aRet61 (AVal.int 131072))

def game_agdl_frame_agdl_max_bytes_int : Int :=
  131072

@[simp] def game_agdl_frame_agdl_max_bytes_typed : Int :=
  131072

/-- Alien type: Int -/
def game_agdl_frame_agdl_max_text_len : AVal :=
  (aRet61 (AVal.int 128))

def game_agdl_frame_agdl_max_text_len_int : Int :=
  128

@[simp] def game_agdl_frame_agdl_max_text_len_typed : Int :=
  128

/-- Alien type: (n : Int) -> Bool -/
def game_agdl_frame_agdl_aligned4_p (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aFxEq (aFxAnd __xal_var_n (AVal.int 3)) (AVal.int 0)))

@[simp] def game_agdl_frame_agdl_aligned4_p_typed (__xal_var_n : Int) : Bool :=
  (decide ((aFxWrap (aFxAndInt __xal_var_n 3)) = (aFxWrap 0)))

/-- Alien type: (n : Int) -> Int -/
def game_agdl_frame_agdl_align4 (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aRet61 (if aTruth (aFxLt __xal_var_n (AVal.int 0)) then (AVal.int 0) else (aFxAnd (aFxAdd __xal_var_n (AVal.int 3)) (AVal.int 1073741820)))))

def game_agdl_frame_agdl_align4_int (__xal_var_n : Int) : Int :=
  (if (aFxWrap __xal_var_n) < (aFxWrap 0) then 0 else (aFxAndInt (aFxAddInt __xal_var_n 3) 1073741820))

@[simp] def game_agdl_frame_agdl_align4_typed (__xal_var_n : Int) : Int :=
  (if _h : (aFxWrap __xal_var_n) < (aFxWrap 0) then 0 else (aFxAndInt (aFxAddInt __xal_var_n 3) 1073741820))

/-- Alien type: (op : Int) -> Int -/
def game_agdl_frame_agdl_op_fixed_bytes (__xal_var_op : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_op) (aRet61 (if aTruth (aFxEq __xal_var_op (AVal.int 1)) then (AVal.int 8) else (if aTruth (aFxEq __xal_var_op (AVal.int 2)) then (AVal.int 28) else (if aTruth (aFxEq __xal_var_op (AVal.int 3)) then (AVal.int 24) else (if aTruth (aFxEq __xal_var_op (AVal.int 4)) then (AVal.int 28) else (if aTruth (aFxEq __xal_var_op (AVal.int 5)) then (AVal.int 32) else (if aTruth (aFxEq __xal_var_op (AVal.int 7)) then (AVal.int 20) else (if aTruth (aFxEq __xal_var_op (AVal.int 8)) then (AVal.int 28) else (if aTruth (aFxEq __xal_var_op (AVal.int 9)) then (AVal.int 36) else (if aTruth (aFxEq __xal_var_op (AVal.int 10)) then (AVal.int 20) else (if aTruth (aFxEq __xal_var_op (AVal.int 11)) then (AVal.int 12) else (if aTruth (aFxEq __xal_var_op (AVal.int 12)) then (AVal.int 20) else (AVal.int (-2)))))))))))))))

def game_agdl_frame_agdl_op_fixed_bytes_typed (__xal_var_op : Int) : Int :=
  (if _h : (aFxWrap __xal_var_op) = (aFxWrap 1) then 8 else (if _h : (aFxWrap __xal_var_op) = (aFxWrap 2) then 28 else (if _h : (aFxWrap __xal_var_op) = (aFxWrap 3) then 24 else (if _h : (aFxWrap __xal_var_op) = (aFxWrap 4) then 28 else (if _h : (aFxWrap __xal_var_op) = (aFxWrap 5) then 32 else (if _h : (aFxWrap __xal_var_op) = (aFxWrap 7) then 20 else (if _h : (aFxWrap __xal_var_op) = (aFxWrap 8) then 28 else (if _h : (aFxWrap __xal_var_op) = (aFxWrap 9) then 36 else (if _h : (aFxWrap __xal_var_op) = (aFxWrap 10) then 20 else (if _h : (aFxWrap __xal_var_op) = (aFxWrap 11) then 12 else (if _h : (aFxWrap __xal_var_op) = (aFxWrap 12) then 20 else (-2))))))))))))

/-- Alien type: (text_len : Int) -> Int -/
def game_agdl_frame_agdl_text_record_bytes (__xal_var_text_45_len : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_text_45_len) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_text_45_len (AVal.int 0)) then (aFxLe __xal_var_text_45_len (AVal.int 128)) else AVal.nil) then (aFxAdd (AVal.int 24) (game_agdl_frame_agdl_align4 __xal_var_text_45_len)) else (AVal.int (-2)))))

@[simp] def game_agdl_frame_agdl_text_record_bytes_typed (__xal_var_text_45_len : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_text_45_len) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_text_45_len) <= (aFxWrap 128)))) then (aFxAddInt 24 (game_agdl_frame_agdl_align4_typed __xal_var_text_45_len)) else (-2))

/-- Alien type: (op : Int) -> (aux_len : Int) -> Int -/
def game_agdl_frame_agdl_record_bytes (__xal_var_op : AVal) (__xal_var_aux_45_len : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_op) (aGuard (aIn61 __xal_var_aux_45_len) (aRet61 (if aTruth (aFxEq __xal_var_op (AVal.int 6)) then (game_agdl_frame_agdl_text_record_bytes __xal_var_aux_45_len) else (game_agdl_frame_agdl_op_fixed_bytes __xal_var_op)))))

@[simp] def game_agdl_frame_agdl_record_bytes_typed (__xal_var_op : Int) (__xal_var_aux_45_len : Int) : Int :=
  (if _h : (aFxWrap __xal_var_op) = (aFxWrap 6) then (game_agdl_frame_agdl_text_record_bytes_typed __xal_var_aux_45_len) else (game_agdl_frame_agdl_op_fixed_bytes_typed __xal_var_op))

/-- Alien type: (cur_bytes : Int) -> (cur_cmds : Int) -> (rec_bytes : Int) -> Bool -/
def game_agdl_frame_agdl_can_append_p (__xal_var_cur_45_bytes : AVal) (__xal_var_cur_45_cmds : AVal) (__xal_var_rec_45_bytes : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cur_45_bytes) (aGuard (aIn61 __xal_var_cur_45_cmds) (aGuard (aIn61 __xal_var_rec_45_bytes) (if aTruth (aFxGe __xal_var_cur_45_bytes (AVal.int 40)) then (if aTruth (aFxLe __xal_var_cur_45_bytes (AVal.int 131072)) then (if aTruth (game_agdl_frame_agdl_aligned4_p __xal_var_cur_45_bytes) then (if aTruth (aFxGe __xal_var_cur_45_cmds (AVal.int 0)) then (if aTruth (aFxLt __xal_var_cur_45_cmds (AVal.int 4096)) then (if aTruth (aFxGe __xal_var_rec_45_bytes (AVal.int 8)) then (if aTruth (aFxLe __xal_var_rec_45_bytes (AVal.int 152)) then (if aTruth (game_agdl_frame_agdl_aligned4_p __xal_var_rec_45_bytes) then (aFxLe (aFxAdd __xal_var_cur_45_bytes __xal_var_rec_45_bytes) (AVal.int 131072)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))

def game_agdl_frame_agdl_can_append_p_typed (__xal_var_cur_45_bytes : Int) (__xal_var_cur_45_cmds : Int) (__xal_var_rec_45_bytes : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_cur_45_bytes) >= (aFxWrap 40) then (if _h : (aFxWrap __xal_var_cur_45_bytes) <= (aFxWrap 131072) then (if _h : (game_agdl_frame_agdl_aligned4_p_typed __xal_var_cur_45_bytes) then (if _h : (aFxWrap __xal_var_cur_45_cmds) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_cur_45_cmds) < (aFxWrap 4096) then (if _h : (aFxWrap __xal_var_rec_45_bytes) >= (aFxWrap 8) then (if _h : (aFxWrap __xal_var_rec_45_bytes) <= (aFxWrap 152) then (if _h : (game_agdl_frame_agdl_aligned4_p_typed __xal_var_rec_45_bytes) then (decide ((aFxWrap (aFxAddInt __xal_var_cur_45_bytes __xal_var_rec_45_bytes)) <= (aFxWrap 131072))) else false) else false) else false) else false) else false) else false) else false) else false)

/-- Alien type: (version : Int) -> (cmd_count : Int) -> (total_bytes : Int) -> (vw : Int) -> (vh : Int) -> (alpha_q16 : Int) -> Bool -/
def game_agdl_frame_agdl_valid_header_p (__xal_var_version : AVal) (__xal_var_cmd_45_count : AVal) (__xal_var_total_45_bytes : AVal) (__xal_var_vw : AVal) (__xal_var_vh : AVal) (__xal_var_alpha_45_q16 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_version) (aGuard (aIn61 __xal_var_cmd_45_count) (aGuard (aIn61 __xal_var_total_45_bytes) (aGuard (aIn61 __xal_var_vw) (aGuard (aIn61 __xal_var_vh) (aGuard (aIn61 __xal_var_alpha_45_q16) (if aTruth (aFxEq __xal_var_version (AVal.int 1)) then (if aTruth (aFxGe __xal_var_cmd_45_count (AVal.int 0)) then (if aTruth (aFxLe __xal_var_cmd_45_count (AVal.int 4096)) then (if aTruth (aFxGe __xal_var_total_45_bytes (AVal.int 40)) then (if aTruth (aFxLe __xal_var_total_45_bytes (AVal.int 131072)) then (if aTruth (game_agdl_frame_agdl_aligned4_p __xal_var_total_45_bytes) then (if aTruth (aFxGt __xal_var_vw (AVal.int 0)) then (if aTruth (aFxLe __xal_var_vw (AVal.int 8192)) then (if aTruth (aFxGt __xal_var_vh (AVal.int 0)) then (if aTruth (aFxLe __xal_var_vh (AVal.int 8192)) then (if aTruth (aFxGe __xal_var_alpha_45_q16 (AVal.int 0)) then (aFxLe __xal_var_alpha_45_q16 (AVal.int 65535)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))))

def game_agdl_frame_agdl_valid_header_p_typed (__xal_var_version : Int) (__xal_var_cmd_45_count : Int) (__xal_var_total_45_bytes : Int) (__xal_var_vw : Int) (__xal_var_vh : Int) (__xal_var_alpha_45_q16 : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_version) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_cmd_45_count) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_cmd_45_count) <= (aFxWrap 4096) then (if _h : (aFxWrap __xal_var_total_45_bytes) >= (aFxWrap 40) then (if _h : (aFxWrap __xal_var_total_45_bytes) <= (aFxWrap 131072) then (if _h : (game_agdl_frame_agdl_aligned4_p_typed __xal_var_total_45_bytes) then (if _h : (aFxWrap __xal_var_vw) > (aFxWrap 0) then (if _h : (aFxWrap __xal_var_vw) <= (aFxWrap 8192) then (if _h : (aFxWrap __xal_var_vh) > (aFxWrap 0) then (if _h : (aFxWrap __xal_var_vh) <= (aFxWrap 8192) then (if _h : (aFxWrap __xal_var_alpha_45_q16) >= (aFxWrap 0) then (decide ((aFxWrap __xal_var_alpha_45_q16) <= (aFxWrap 65535))) else false) else false) else false) else false) else false) else false) else false) else false) else false) else false) else false)

/-- Alien type: Int -/
def game_agst_frame_agst_header_bytes : AVal :=
  (aRet61 (AVal.int 68))

def game_agst_frame_agst_header_bytes_int : Int :=
  68

@[simp] def game_agst_frame_agst_header_bytes_typed : Int :=
  68

/-- Alien type: Int -/
def game_agst_frame_agst_agov_bytes : AVal :=
  (aRet61 (AVal.int 528))

def game_agst_frame_agst_agov_bytes_int : Int :=
  528

@[simp] def game_agst_frame_agst_agov_bytes_typed : Int :=
  528

/-- Alien type: Int -/
def game_agst_frame_agst_trailer_bytes : AVal :=
  (aRet61 (AVal.int 4))

def game_agst_frame_agst_trailer_bytes_int : Int :=
  4

@[simp] def game_agst_frame_agst_trailer_bytes_typed : Int :=
  4

/-- Alien type: Int -/
def game_agst_frame_agst_max_bytes : AVal :=
  (aRet61 (AVal.int 262144))

def game_agst_frame_agst_max_bytes_int : Int :=
  262144

@[simp] def game_agst_frame_agst_max_bytes_typed : Int :=
  262144

/-- Alien type: (has_agov : Int) -> Int -/
def game_agst_frame_agst_body_offset (__xal_var_has_45_agov : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_has_45_agov) (aRet61 (if aTruth (aFxEq __xal_var_has_45_agov (AVal.int 0)) then (AVal.int 68) else (if aTruth (aFxEq __xal_var_has_45_agov (AVal.int 1)) then (AVal.int 596) else (AVal.int (-2))))))

@[simp] def game_agst_frame_agst_body_offset_typed (__xal_var_has_45_agov : Int) : Int :=
  (if _h : (aFxWrap __xal_var_has_45_agov) = (aFxWrap 0) then 68 else (if _h : (aFxWrap __xal_var_has_45_agov) = (aFxWrap 1) then 596 else (-2)))

/-- Alien type: (has_agov : Int) -> (body_len : Int) -> Int -/
def game_agst_frame_agst_expected_bytes (__xal_var_has_45_agov : AVal) (__xal_var_body_45_len : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_has_45_agov) (aGuard (aIn61 __xal_var_body_45_len) (aRet61 (let __xal_var_off := (game_agst_frame_agst_body_offset __xal_var_has_45_agov); (if aTruth (aFxLt __xal_var_off (AVal.int 0)) then (AVal.int (-2)) else (if aTruth (let __xal_or := (aFxLt __xal_var_body_45_len (AVal.int 0)); if aTruth __xal_or then __xal_or else (aNot (aFxEq (aFxAnd __xal_var_body_45_len (AVal.int 3)) (AVal.int 0)))) then (AVal.int (-2)) else (if aTruth (aFxGt __xal_var_body_45_len (aFxSub (AVal.int 262144) (aFxAdd __xal_var_off (AVal.int 4)))) then (AVal.int (-4)) else (aFxAdd (aFxAdd __xal_var_off __xal_var_body_45_len) (AVal.int 4)))))))))

@[simp] def game_agst_frame_agst_expected_bytes_typed (__xal_var_has_45_agov : Int) (__xal_var_body_45_len : Int) : Int :=
  (let __xal_var_off := (game_agst_frame_agst_body_offset_typed __xal_var_has_45_agov); (if _h : (aFxWrap __xal_var_off) < (aFxWrap 0) then (-2) else (if _h : ((decide ((aFxWrap __xal_var_body_45_len) < (aFxWrap 0))) || (!(decide ((aFxWrap (aFxAndInt __xal_var_body_45_len 3)) = (aFxWrap 0))))) then (-2) else (if _h : (aFxWrap __xal_var_body_45_len) > (aFxWrap (aFxSubInt 262144 (aFxAddInt __xal_var_off 4))) then (-4) else (aFxAddInt (aFxAddInt __xal_var_off __xal_var_body_45_len) 4)))))

/-- Alien type: (version : Int) -> (flags : Int) -> (accum_us : Int) -> (fixed_dt : Int) -> (catchup_rem : Int) -> (max_sub : Int) -> (pending_edges : Int) -> (body_len : Int) -> (total_len : Int) -> Bool -/
def game_agst_frame_agst_valid_header_p (__xal_var_version : AVal) (__xal_var_flags : AVal) (__xal_var_accum_45_us : AVal) (__xal_var_fixed_45_dt : AVal) (__xal_var_catchup_45_rem : AVal) (__xal_var_max_45_sub : AVal) (__xal_var_pending_45_edges : AVal) (__xal_var_body_45_len : AVal) (__xal_var_total_45_len : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_version) (aGuard (aIn61 __xal_var_flags) (aGuard (aIn61 __xal_var_accum_45_us) (aGuard (aIn61 __xal_var_fixed_45_dt) (aGuard (aIn61 __xal_var_catchup_45_rem) (aGuard (aIn61 __xal_var_max_45_sub) (aGuard (aIn61 __xal_var_pending_45_edges) (aGuard (aIn61 __xal_var_body_45_len) (aGuard (aIn61 __xal_var_total_45_len) (let __xal_var_has_45_agov := (aFxAnd __xal_var_flags (AVal.int 1)); (if aTruth (aFxEq __xal_var_version (AVal.int 1)) then (if aTruth (let __xal_or := (aFxEq __xal_var_flags (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_flags (AVal.int 1))) then (if aTruth (aFxGe __xal_var_fixed_45_dt (AVal.int 4167)) then (if aTruth (aFxLe __xal_var_fixed_45_dt (AVal.int 33333)) then (if aTruth (aFxGe __xal_var_accum_45_us (AVal.int 0)) then (if aTruth (aFxLt __xal_var_accum_45_us __xal_var_fixed_45_dt) then (if aTruth (aFxGe __xal_var_max_45_sub (AVal.int 1)) then (if aTruth (aFxLe __xal_var_max_45_sub (AVal.int 4)) then (if aTruth (aFxGe __xal_var_catchup_45_rem (AVal.int 0)) then (if aTruth (aFxLt __xal_var_catchup_45_rem __xal_var_max_45_sub) then (if aTruth (aFxGe __xal_var_pending_45_edges (AVal.int 0)) then (if aTruth (aFxLe __xal_var_pending_45_edges (AVal.int 65535)) then (if aTruth (aFxGe __xal_var_body_45_len (AVal.int 0)) then (if aTruth (aFxEq (aFxAnd __xal_var_body_45_len (AVal.int 3)) (AVal.int 0)) then (aFxEq __xal_var_total_45_len (game_agst_frame_agst_expected_bytes __xal_var_has_45_agov __xal_var_body_45_len)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))))))))

def game_agst_frame_agst_valid_header_p_typed (__xal_var_version : Int) (__xal_var_flags : Int) (__xal_var_accum_45_us : Int) (__xal_var_fixed_45_dt : Int) (__xal_var_catchup_45_rem : Int) (__xal_var_max_45_sub : Int) (__xal_var_pending_45_edges : Int) (__xal_var_body_45_len : Int) (__xal_var_total_45_len : Int) : Bool :=
  (let __xal_var_has_45_agov := (aFxAndInt __xal_var_flags 1); (if _h : (aFxWrap __xal_var_version) = (aFxWrap 1) then (if _h : ((decide ((aFxWrap __xal_var_flags) = (aFxWrap 0))) || (decide ((aFxWrap __xal_var_flags) = (aFxWrap 1)))) then (if _h : (aFxWrap __xal_var_fixed_45_dt) >= (aFxWrap 4167) then (if _h : (aFxWrap __xal_var_fixed_45_dt) <= (aFxWrap 33333) then (if _h : (aFxWrap __xal_var_accum_45_us) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_accum_45_us) < (aFxWrap __xal_var_fixed_45_dt) then (if _h : (aFxWrap __xal_var_max_45_sub) >= (aFxWrap 1) then (if _h : (aFxWrap __xal_var_max_45_sub) <= (aFxWrap 4) then (if _h : (aFxWrap __xal_var_catchup_45_rem) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_catchup_45_rem) < (aFxWrap __xal_var_max_45_sub) then (if _h : (aFxWrap __xal_var_pending_45_edges) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_pending_45_edges) <= (aFxWrap 65535) then (if _h : (aFxWrap __xal_var_body_45_len) >= (aFxWrap 0) then (if _h : (aFxWrap (aFxAndInt __xal_var_body_45_len 3)) = (aFxWrap 0) then (decide ((aFxWrap __xal_var_total_45_len) = (aFxWrap (game_agst_frame_agst_expected_bytes_typed __xal_var_has_45_agov __xal_var_body_45_len)))) else false) else false) else false) else false) else false) else false) else false) else false) else false) else false) else false) else false) else false) else false))

/-- Alien type: Int -/
def game_agmp_guard_agmp_max_fuel : AVal :=
  (aRet61 (AVal.int 250000))

def game_agmp_guard_agmp_max_fuel_int : Int :=
  250000

@[simp] def game_agmp_guard_agmp_max_fuel_typed : Int :=
  250000

/-- Alien type: Int -/
def game_agmp_guard_agmp_max_depth : AVal :=
  (aRet61 (AVal.int 32))

def game_agmp_guard_agmp_max_depth_int : Int :=
  32

@[simp] def game_agmp_guard_agmp_max_depth_typed : Int :=
  32

/-- Alien type: Int -/
def game_agmp_guard_agmp_w_wrap : AVal :=
  (aRet61 (AVal.int 14))

def game_agmp_guard_agmp_w_wrap_int : Int :=
  14

@[simp] def game_agmp_guard_agmp_w_wrap_typed : Int :=
  14

/-- Alien type: Int -/
def game_agmp_guard_agmp_w_trap : AVal :=
  (aRet61 (AVal.int 24))

def game_agmp_guard_agmp_w_trap_int : Int :=
  24

@[simp] def game_agmp_guard_agmp_w_trap_typed : Int :=
  24

/-- Alien type: Int -/
def game_agmp_guard_agmp_max_total_ops : AVal :=
  (aRet61 (AVal.int 250038))

def game_agmp_guard_agmp_max_total_ops_int : Int :=
  250038

@[simp] def game_agmp_guard_agmp_max_total_ops_typed : Int :=
  250038

/-- Alien type: Int -/
def game_agmp_guard_agmp_err_fuel : AVal :=
  (aRet61 (AVal.int (-10)))

def game_agmp_guard_agmp_err_fuel_int : Int :=
  (-10)

@[simp] def game_agmp_guard_agmp_err_fuel_typed : Int :=
  (-10)

/-- Alien type: Int -/
def game_agmp_guard_agmp_err_depth : AVal :=
  (aRet61 (AVal.int (-11)))

def game_agmp_guard_agmp_err_depth_int : Int :=
  (-11)

@[simp] def game_agmp_guard_agmp_err_depth_typed : Int :=
  (-11)

/-- Alien type: (fuel_v : Int) -> (w : Int) -> Int -/
def game_agmp_guard_agmp_fuel_step (__xal_var_fuel : AVal) (__xal_var_w : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_fuel) (aGuard (aIn61 __xal_var_w) (aRet61 (if aTruth (let __xal_or := (aFxLe __xal_var_w (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_fuel (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_fuel (AVal.int 250000)))) then (AVal.int (-1)) else (if aTruth (aFxLe (aFxSub __xal_var_fuel __xal_var_w) (AVal.int 0)) then (AVal.int (-10)) else (aFxSub __xal_var_fuel __xal_var_w))))))

@[simp] def game_agmp_guard_agmp_fuel_step_typed (__xal_var_fuel : Int) (__xal_var_w : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_w) <= (aFxWrap 0))) || (decide ((aFxWrap __xal_var_fuel) < (aFxWrap 0)))) || (decide ((aFxWrap __xal_var_fuel) > (aFxWrap 250000)))) then (-1) else (if _h : (aFxWrap (aFxSubInt __xal_var_fuel __xal_var_w)) <= (aFxWrap 0) then (-10) else (aFxSubInt __xal_var_fuel __xal_var_w)))

/-- Alien type: (depth : Int) -> Int -/
def game_agmp_guard_agmp_depth_enter (__xal_var_depth : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_depth) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_depth (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_depth (AVal.int 32))) then (AVal.int (-11)) else (aFxAdd __xal_var_depth (AVal.int 1)))))

@[simp] def game_agmp_guard_agmp_depth_enter_typed (__xal_var_depth : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_depth) < (aFxWrap 0))) || (decide ((aFxWrap __xal_var_depth) >= (aFxWrap 32)))) then (-11) else (aFxAddInt __xal_var_depth 1))

/-- Alien type: (fuel_spent : Int) -> Int -/
def game_agmp_guard_agmp_total_ops_bound (__xal_var_fuel_45_spent : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_fuel_45_spent) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_fuel_45_spent (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_fuel_45_spent (AVal.int 250000))) then (AVal.int (-1)) else (aFxAdd (aFxAdd __xal_var_fuel_45_spent (AVal.int 14)) (AVal.int 24)))))

@[simp] def game_agmp_guard_agmp_total_ops_bound_typed (__xal_var_fuel_45_spent : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_fuel_45_spent) < (aFxWrap 0))) || (decide ((aFxWrap __xal_var_fuel_45_spent) > (aFxWrap 250000)))) then (-1) else (aFxAddInt (aFxAddInt __xal_var_fuel_45_spent 14) 24))

/-- Alien type: (x : Int) -> Bool -/
def game_agmp_guard_agmp_u32_p (__xal_var_x : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (if aTruth (aFxGe __xal_var_x (AVal.int 0)) then (aFxLe __xal_var_x (AVal.int 4294967295)) else AVal.nil))

@[simp] def game_agmp_guard_agmp_u32_p_typed (__xal_var_x : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_x) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_x) <= (aFxWrap 4294967295))))

/-- Alien type: (hi32 : Int) -> Int -/
def game_agmp_guard_agmp_f64_exp (__xal_var_hi32 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hi32) (aRet61 (aFxAnd (aFxShr __xal_var_hi32 (AVal.int 20)) (AVal.int 2047))))

def game_agmp_guard_agmp_f64_exp_int (__xal_var_hi32 : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_hi32 20) 2047)

@[simp] def game_agmp_guard_agmp_f64_exp_typed (__xal_var_hi32 : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_hi32 20) 2047)

/-- Alien type: (hi32 : Int) -> Bool -/
def game_agmp_guard_agmp_f64_finite_p (__xal_var_hi32 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hi32) (if aTruth (game_agmp_guard_agmp_u32_p __xal_var_hi32) then (aFxLt (game_agmp_guard_agmp_f64_exp __xal_var_hi32) (AVal.int 2047)) else AVal.nil))

@[simp] def game_agmp_guard_agmp_f64_finite_p_typed (__xal_var_hi32 : Int) : Bool :=
  (if _h : (game_agmp_guard_agmp_u32_p_typed __xal_var_hi32) then (decide ((aFxWrap (game_agmp_guard_agmp_f64_exp_typed __xal_var_hi32)) < (aFxWrap 2047))) else false)

/-- Alien type: (hi32 : Int) -> (lo32 : Int) -> Bool -/
def game_agmp_guard_agmp_f64_neg_zero_p (__xal_var_hi32 : AVal) (__xal_var_lo32 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hi32) (aGuard (aIn61 __xal_var_lo32) (if aTruth (aFxEq __xal_var_hi32 (AVal.int 2147483648)) then (aFxEq __xal_var_lo32 (AVal.int 0)) else AVal.nil)))

@[simp] def game_agmp_guard_agmp_f64_neg_zero_p_typed (__xal_var_hi32 : Int) (__xal_var_lo32 : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_hi32) = (aFxWrap 2147483648))) && (decide ((aFxWrap __xal_var_lo32) = (aFxWrap 0))))

/-- Alien type: (hi32 : Int) -> (lo32 : Int) -> Int -/
def game_agmp_guard_agmp_f64_canon_hi (__xal_var_hi32 : AVal) (__xal_var_lo32 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hi32) (aGuard (aIn61 __xal_var_lo32) (aRet61 (if aTruth (if aTruth (game_agmp_guard_agmp_f64_finite_p __xal_var_hi32) then (if aTruth (game_agmp_guard_agmp_u32_p __xal_var_lo32) then (aNot (game_agmp_guard_agmp_f64_neg_zero_p __xal_var_hi32 __xal_var_lo32)) else AVal.nil) else AVal.nil) then __xal_var_hi32 else (AVal.int 0)))))

@[simp] def game_agmp_guard_agmp_f64_canon_hi_typed (__xal_var_hi32 : Int) (__xal_var_lo32 : Int) : Int :=
  (if _h : (if _h : (game_agmp_guard_agmp_f64_finite_p_typed __xal_var_hi32) then (if _h : (game_agmp_guard_agmp_u32_p_typed __xal_var_lo32) then (!(game_agmp_guard_agmp_f64_neg_zero_p_typed __xal_var_hi32 __xal_var_lo32)) else false) else false) then __xal_var_hi32 else 0)

/-- Alien type: (hi32 : Int) -> (lo32 : Int) -> Int -/
def game_agmp_guard_agmp_f64_canon_lo (__xal_var_hi32 : AVal) (__xal_var_lo32 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hi32) (aGuard (aIn61 __xal_var_lo32) (aRet61 (if aTruth (if aTruth (game_agmp_guard_agmp_f64_finite_p __xal_var_hi32) then (if aTruth (game_agmp_guard_agmp_u32_p __xal_var_lo32) then (aNot (game_agmp_guard_agmp_f64_neg_zero_p __xal_var_hi32 __xal_var_lo32)) else AVal.nil) else AVal.nil) then __xal_var_lo32 else (AVal.int 0)))))

@[simp] def game_agmp_guard_agmp_f64_canon_lo_typed (__xal_var_hi32 : Int) (__xal_var_lo32 : Int) : Int :=
  (if _h : (if _h : (game_agmp_guard_agmp_f64_finite_p_typed __xal_var_hi32) then (if _h : (game_agmp_guard_agmp_u32_p_typed __xal_var_lo32) then (!(game_agmp_guard_agmp_f64_neg_zero_p_typed __xal_var_hi32 __xal_var_lo32)) else false) else false) then __xal_var_lo32 else 0)

/-- Alien type: (hi32 : Int) -> (lo32 : Int) -> Bool -/
def game_agmp_guard_agmp_sanitize_f64_unchanged_p (__xal_var_hi32 : AVal) (__xal_var_lo32 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hi32) (aGuard (aIn61 __xal_var_lo32) (if aTruth (game_agmp_guard_agmp_f64_finite_p __xal_var_hi32) then (if aTruth (game_agmp_guard_agmp_u32_p __xal_var_lo32) then (aNot (game_agmp_guard_agmp_f64_neg_zero_p __xal_var_hi32 __xal_var_lo32)) else AVal.nil) else AVal.nil)))

@[simp] def game_agmp_guard_agmp_sanitize_f64_unchanged_p_typed (__xal_var_hi32 : Int) (__xal_var_lo32 : Int) : Bool :=
  (if _h : (game_agmp_guard_agmp_f64_finite_p_typed __xal_var_hi32) then (if _h : (game_agmp_guard_agmp_u32_p_typed __xal_var_lo32) then (!(game_agmp_guard_agmp_f64_neg_zero_p_typed __xal_var_hi32 __xal_var_lo32)) else false) else false)

/-- Alien type: Int -/
def game_rollback_rb_window : AVal :=
  (aRet61 (AVal.int 16))

def game_rollback_rb_window_int : Int :=
  16

@[simp] def game_rollback_rb_window_typed : Int :=
  16

/-- Alien type: (tick : Int) -> Int -/
def game_rollback_rb_slot (__xal_var_tick : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_tick) (aRet61 (if aTruth (aFxLt __xal_var_tick (AVal.int 0)) then (AVal.int 0) else (aFxAnd __xal_var_tick (AVal.int 15)))))

def game_rollback_rb_slot_int (__xal_var_tick : Int) : Int :=
  (if (aFxWrap __xal_var_tick) < (aFxWrap 0) then 0 else (aFxAndInt __xal_var_tick 15))

@[simp] def game_rollback_rb_slot_typed (__xal_var_tick : Int) : Int :=
  (if _h : (aFxWrap __xal_var_tick) < (aFxWrap 0) then 0 else (aFxAndInt __xal_var_tick 15))

/-- Alien type: (cur_tick : Int) -> (confirmed_tick : Int) -> (req_tick : Int) -> Int -/
def game_rollback_rb_clamp_rollback_target (__xal_var_cur_45_tick : AVal) (__xal_var_confirmed_45_tick : AVal) (__xal_var_req_45_tick : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cur_45_tick) (aGuard (aIn61 __xal_var_confirmed_45_tick) (aGuard (aIn61 __xal_var_req_45_tick) (aRet61 (let __xal_var_min_45_win := (if aTruth (aFxGt __xal_var_cur_45_tick (AVal.int 16)) then (aFxSub __xal_var_cur_45_tick (AVal.int 16)) else (AVal.int 0)); (let __xal_var_floor_45_t := (if aTruth (aFxGt __xal_var_confirmed_45_tick __xal_var_min_45_win) then __xal_var_confirmed_45_tick else __xal_var_min_45_win); (let __xal_var_lo := (if aTruth (aFxGt __xal_var_floor_45_t __xal_var_cur_45_tick) then __xal_var_cur_45_tick else __xal_var_floor_45_t); (if aTruth (aFxLt __xal_var_req_45_tick __xal_var_lo) then __xal_var_lo else (if aTruth (aFxGt __xal_var_req_45_tick __xal_var_cur_45_tick) then __xal_var_cur_45_tick else __xal_var_req_45_tick)))))))))

def game_rollback_rb_clamp_rollback_target_int (__xal_var_cur_45_tick : Int) (__xal_var_confirmed_45_tick : Int) (__xal_var_req_45_tick : Int) : Int :=
  (let __xal_var_min_45_win := (if (aFxWrap __xal_var_cur_45_tick) > (aFxWrap 16) then (aFxSubInt __xal_var_cur_45_tick 16) else 0); (let __xal_var_floor_45_t := (if (aFxWrap __xal_var_confirmed_45_tick) > (aFxWrap __xal_var_min_45_win) then __xal_var_confirmed_45_tick else __xal_var_min_45_win); (let __xal_var_lo := (if (aFxWrap __xal_var_floor_45_t) > (aFxWrap __xal_var_cur_45_tick) then __xal_var_cur_45_tick else __xal_var_floor_45_t); (if (aFxWrap __xal_var_req_45_tick) < (aFxWrap __xal_var_lo) then __xal_var_lo else (if (aFxWrap __xal_var_req_45_tick) > (aFxWrap __xal_var_cur_45_tick) then __xal_var_cur_45_tick else __xal_var_req_45_tick)))))

def game_rollback_rb_clamp_rollback_target_typed (__xal_var_cur_45_tick : Int) (__xal_var_confirmed_45_tick : Int) (__xal_var_req_45_tick : Int) : Int :=
  (let __xal_var_min_45_win := (if _h : (aFxWrap __xal_var_cur_45_tick) > (aFxWrap 16) then (aFxSubInt __xal_var_cur_45_tick 16) else 0); (let __xal_var_floor_45_t := (if _h : (aFxWrap __xal_var_confirmed_45_tick) > (aFxWrap __xal_var_min_45_win) then __xal_var_confirmed_45_tick else __xal_var_min_45_win); (let __xal_var_lo := (if _h : (aFxWrap __xal_var_floor_45_t) > (aFxWrap __xal_var_cur_45_tick) then __xal_var_cur_45_tick else __xal_var_floor_45_t); (if _h : (aFxWrap __xal_var_req_45_tick) < (aFxWrap __xal_var_lo) then __xal_var_lo else (if _h : (aFxWrap __xal_var_req_45_tick) > (aFxWrap __xal_var_cur_45_tick) then __xal_var_cur_45_tick else __xal_var_req_45_tick)))))

/-- Alien type: (cur_tick : Int) -> (confirmed_tick : Int) -> (ack_tick : Int) -> Int -/
def game_rollback_rb_next_confirmed (__xal_var_cur_45_tick : AVal) (__xal_var_confirmed_45_tick : AVal) (__xal_var_ack_45_tick : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cur_45_tick) (aGuard (aIn61 __xal_var_confirmed_45_tick) (aGuard (aIn61 __xal_var_ack_45_tick) (aRet61 (let __xal_var_capped := (if aTruth (aFxGt __xal_var_ack_45_tick __xal_var_cur_45_tick) then __xal_var_cur_45_tick else __xal_var_ack_45_tick); (if aTruth (aFxGt __xal_var_capped __xal_var_confirmed_45_tick) then __xal_var_capped else __xal_var_confirmed_45_tick))))))

def game_rollback_rb_next_confirmed_int (__xal_var_cur_45_tick : Int) (__xal_var_confirmed_45_tick : Int) (__xal_var_ack_45_tick : Int) : Int :=
  (let __xal_var_capped := (if (aFxWrap __xal_var_ack_45_tick) > (aFxWrap __xal_var_cur_45_tick) then __xal_var_cur_45_tick else __xal_var_ack_45_tick); (if (aFxWrap __xal_var_capped) > (aFxWrap __xal_var_confirmed_45_tick) then __xal_var_capped else __xal_var_confirmed_45_tick))

@[simp] def game_rollback_rb_next_confirmed_typed (__xal_var_cur_45_tick : Int) (__xal_var_confirmed_45_tick : Int) (__xal_var_ack_45_tick : Int) : Int :=
  (let __xal_var_capped := (if _h : (aFxWrap __xal_var_ack_45_tick) > (aFxWrap __xal_var_cur_45_tick) then __xal_var_cur_45_tick else __xal_var_ack_45_tick); (if _h : (aFxWrap __xal_var_capped) > (aFxWrap __xal_var_confirmed_45_tick) then __xal_var_capped else __xal_var_confirmed_45_tick))

/-- Alien type: (cur_tick : Int) -> (confirmed_tick : Int) -> (req_tick : Int) -> (mispredicted : Int) -> Int -/
def game_rollback_rb_resim_steps (__xal_var_cur_45_tick : AVal) (__xal_var_confirmed_45_tick : AVal) (__xal_var_req_45_tick : AVal) (__xal_var_mispredicted : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cur_45_tick) (aGuard (aIn61 __xal_var_confirmed_45_tick) (aGuard (aIn61 __xal_var_req_45_tick) (aGuard (aIn61 __xal_var_mispredicted) (aRet61 (if aTruth (aFxEq __xal_var_mispredicted (AVal.int 0)) then (AVal.int 0) else (let __xal_var_tgt := (game_rollback_rb_clamp_rollback_target __xal_var_cur_45_tick __xal_var_confirmed_45_tick __xal_var_req_45_tick); (if aTruth (aFxGt __xal_var_cur_45_tick __xal_var_tgt) then (aFxSub __xal_var_cur_45_tick __xal_var_tgt) else (AVal.int 0)))))))))

@[simp] def game_rollback_rb_resim_steps_typed (__xal_var_cur_45_tick : Int) (__xal_var_confirmed_45_tick : Int) (__xal_var_req_45_tick : Int) (__xal_var_mispredicted : Int) : Int :=
  (if _h : (aFxWrap __xal_var_mispredicted) = (aFxWrap 0) then 0 else (let __xal_var_tgt := (game_rollback_rb_clamp_rollback_target_typed __xal_var_cur_45_tick __xal_var_confirmed_45_tick __xal_var_req_45_tick); (if _h : (aFxWrap __xal_var_cur_45_tick) > (aFxWrap __xal_var_tgt) then (aFxSubInt __xal_var_cur_45_tick __xal_var_tgt) else 0)))

/-- Alien type: (pred_keys : Int) -> (conf_keys : Int) -> (pred_px : Int) -> (conf_px : Int) -> Bool -/
def game_rollback_rb_mispredict_p (__xal_var_pred_45_keys : AVal) (__xal_var_conf_45_keys : AVal) (__xal_var_pred_45_px : AVal) (__xal_var_conf_45_px : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pred_45_keys) (aGuard (aIn61 __xal_var_conf_45_keys) (aGuard (aIn61 __xal_var_pred_45_px) (aGuard (aIn61 __xal_var_conf_45_px) (let __xal_or := (aNot (aFxEq __xal_var_pred_45_keys __xal_var_conf_45_keys)); if aTruth __xal_or then __xal_or else (aNot (aFxEq __xal_var_pred_45_px __xal_var_conf_45_px)))))))

@[simp] def game_rollback_rb_mispredict_p_typed (__xal_var_pred_45_keys : Int) (__xal_var_conf_45_keys : Int) (__xal_var_pred_45_px : Int) (__xal_var_conf_45_px : Int) : Bool :=
  ((!(decide ((aFxWrap __xal_var_pred_45_keys) = (aFxWrap __xal_var_conf_45_keys)))) || (!(decide ((aFxWrap __xal_var_pred_45_px) = (aFxWrap __xal_var_conf_45_px)))))

/-- Alien type: (idx : Int) -> (total_frames : Int) -> Int -/
def game_rollback_rb_ghost_next_idx (__xal_var_idx : AVal) (__xal_var_total_45_frames : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_idx) (aGuard (aIn61 __xal_var_total_45_frames) (aRet61 (if aTruth (aFxLe __xal_var_total_45_frames (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxLt __xal_var_idx (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxLt __xal_var_idx __xal_var_total_45_frames) then (aFxAdd __xal_var_idx (AVal.int 1)) else __xal_var_total_45_frames))))))

def game_rollback_rb_ghost_next_idx_int (__xal_var_idx : Int) (__xal_var_total_45_frames : Int) : Int :=
  (if (aFxWrap __xal_var_total_45_frames) <= (aFxWrap 0) then 0 else (if (aFxWrap __xal_var_idx) < (aFxWrap 0) then 0 else (if (aFxWrap __xal_var_idx) < (aFxWrap __xal_var_total_45_frames) then (aFxAddInt __xal_var_idx 1) else __xal_var_total_45_frames)))

@[simp] def game_rollback_rb_ghost_next_idx_typed (__xal_var_idx : Int) (__xal_var_total_45_frames : Int) : Int :=
  (if _h : (aFxWrap __xal_var_total_45_frames) <= (aFxWrap 0) then 0 else (if _h : (aFxWrap __xal_var_idx) < (aFxWrap 0) then 0 else (if _h : (aFxWrap __xal_var_idx) < (aFxWrap __xal_var_total_45_frames) then (aFxAddInt __xal_var_idx 1) else __xal_var_total_45_frames)))

/-- Alien type: (cur_tick : Int) -> (confirmed_tick : Int) -> Bool -/
def game_rollback_rb_valid_window_p (__xal_var_cur_45_tick : AVal) (__xal_var_confirmed_45_tick : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cur_45_tick) (aGuard (aIn61 __xal_var_confirmed_45_tick) (if aTruth (aFxGe __xal_var_cur_45_tick (AVal.int 0)) then (if aTruth (aFxGe __xal_var_confirmed_45_tick (AVal.int 0)) then (if aTruth (aFxLe __xal_var_confirmed_45_tick __xal_var_cur_45_tick) then (aFxLe (aFxSub __xal_var_cur_45_tick __xal_var_confirmed_45_tick) (AVal.int 16)) else AVal.nil) else AVal.nil) else AVal.nil)))

@[simp] def game_rollback_rb_valid_window_p_typed (__xal_var_cur_45_tick : Int) (__xal_var_confirmed_45_tick : Int) : Bool :=
  ((((decide ((aFxWrap __xal_var_cur_45_tick) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_confirmed_45_tick) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_confirmed_45_tick) <= (aFxWrap __xal_var_cur_45_tick)))) && (decide ((aFxWrap (aFxSubInt __xal_var_cur_45_tick __xal_var_confirmed_45_tick)) <= (aFxWrap 16))))

/-- Alien type: Int -/
def game_math3d_guard_m3g_near_mm : AVal :=
  (aRet61 (AVal.int 500))

def game_math3d_guard_m3g_near_mm_int : Int :=
  500

@[simp] def game_math3d_guard_m3g_near_mm_typed : Int :=
  500

/-- Alien type: Int -/
def game_math3d_guard_m3g_far_mm : AVal :=
  (aRet61 (AVal.int 120000))

def game_math3d_guard_m3g_far_mm_int : Int :=
  120000

@[simp] def game_math3d_guard_m3g_far_mm_typed : Int :=
  120000

/-- Alien type: Int -/
def game_math3d_guard_m3g_max_tris : AVal :=
  (aRet61 (AVal.int 1024))

def game_math3d_guard_m3g_max_tris_int : Int :=
  1024

@[simp] def game_math3d_guard_m3g_max_tris_typed : Int :=
  1024

/-- Alien type: (z_mm : Int) -> Bool -/
def game_math3d_guard_m3g_z_visible_p (__xal_var_z_45_mm : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_z_45_mm) (if aTruth (aFxGe __xal_var_z_45_mm (AVal.int 500)) then (aFxLe __xal_var_z_45_mm (AVal.int 120000)) else AVal.nil))

@[simp] def game_math3d_guard_m3g_z_visible_p_typed (__xal_var_z_45_mm : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_z_45_mm) >= (aFxWrap 500))) && (decide ((aFxWrap __xal_var_z_45_mm) <= (aFxWrap 120000))))

/-- Alien type: (f_mm : Int) -> Int -/
def game_math3d_guard_m3g_clamp_focal_mm (__xal_var_f_45_mm : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_f_45_mm) (aRet61 (if aTruth (aFxLt __xal_var_f_45_mm (AVal.int 120000)) then (AVal.int 120000) else (if aTruth (aFxGt __xal_var_f_45_mm (AVal.int 420000)) then (AVal.int 420000) else __xal_var_f_45_mm))))

def game_math3d_guard_m3g_clamp_focal_mm_int (__xal_var_f_45_mm : Int) : Int :=
  (if (aFxWrap __xal_var_f_45_mm) < (aFxWrap 120000) then 120000 else (if (aFxWrap __xal_var_f_45_mm) > (aFxWrap 420000) then 420000 else __xal_var_f_45_mm))

@[simp] def game_math3d_guard_m3g_clamp_focal_mm_typed (__xal_var_f_45_mm : Int) : Int :=
  (if _h : (aFxWrap __xal_var_f_45_mm) < (aFxWrap 120000) then 120000 else (if _h : (aFxWrap __xal_var_f_45_mm) > (aFxWrap 420000) then 420000 else __xal_var_f_45_mm))

/-- Alien type: (px : Int) -> (dim : Int) -> Int -/
def game_math3d_guard_m3g_clamp_screen_px (__xal_var_px : AVal) (__xal_var_dim : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_px) (aGuard (aIn61 __xal_var_dim) (aRet61 (if aTruth (aFxLe __xal_var_dim (AVal.int 0)) then (AVal.int 0) else ((fun __xal_var_lo __xal_var_hi => (if aTruth (aFxLt __xal_var_px __xal_var_lo) then __xal_var_lo else (if aTruth (aFxGt __xal_var_px __xal_var_hi) then __xal_var_hi else __xal_var_px))) (aFxSub (AVal.int 0) (aFxMul __xal_var_dim (AVal.int 2))) (aFxMul __xal_var_dim (AVal.int 3)))))))

def game_math3d_guard_m3g_clamp_screen_px_int (__xal_var_px : Int) (__xal_var_dim : Int) : Int :=
  (if (aFxWrap __xal_var_dim) <= (aFxWrap 0) then 0 else ((fun __xal_var_lo __xal_var_hi => (if (aFxWrap __xal_var_px) < (aFxWrap __xal_var_lo) then __xal_var_lo else (if (aFxWrap __xal_var_px) > (aFxWrap __xal_var_hi) then __xal_var_hi else __xal_var_px))) (aFxSubInt 0 (aFxMulInt __xal_var_dim 2)) (aFxMulInt __xal_var_dim 3)))

@[simp] def game_math3d_guard_m3g_clamp_screen_px_typed (__xal_var_px : Int) (__xal_var_dim : Int) : Int :=
  (if _h : (aFxWrap __xal_var_dim) <= (aFxWrap 0) then 0 else (let __xal_pb_0 := (aFxSubInt 0 (aFxMulInt __xal_var_dim 2)); (let __xal_pb_1 := (aFxMulInt __xal_var_dim 3); (let __xal_var_lo := __xal_pb_0; (let __xal_var_hi := __xal_pb_1; (if _h : (aFxWrap __xal_var_px) < (aFxWrap __xal_var_lo) then __xal_var_lo else (if _h : (aFxWrap __xal_var_px) > (aFxWrap __xal_var_hi) then __xal_var_hi else __xal_var_px)))))))

/-- Alien type: (z_far_mm : Int) -> (z_near_mm : Int) -> Bool -/
def game_math3d_guard_m3g_depth_ordered_p (__xal_var_z_45_far_45_mm : AVal) (__xal_var_z_45_near_45_mm : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_z_45_far_45_mm) (aGuard (aIn61 __xal_var_z_45_near_45_mm) (if aTruth (aFxGe __xal_var_z_45_near_45_mm (AVal.int 500)) then (if aTruth (aFxLe __xal_var_z_45_far_45_mm (AVal.int 120000)) then (aFxGe __xal_var_z_45_far_45_mm __xal_var_z_45_near_45_mm) else AVal.nil) else AVal.nil)))

@[simp] def game_math3d_guard_m3g_depth_ordered_p_typed (__xal_var_z_45_far_45_mm : Int) (__xal_var_z_45_near_45_mm : Int) : Bool :=
  (((decide ((aFxWrap __xal_var_z_45_near_45_mm) >= (aFxWrap 500))) && (decide ((aFxWrap __xal_var_z_45_far_45_mm) <= (aFxWrap 120000)))) && (decide ((aFxWrap __xal_var_z_45_far_45_mm) >= (aFxWrap __xal_var_z_45_near_45_mm))))

/-- Alien type: (tri_count : Int) -> (byte_len : Int) -> Bool -/
def game_math3d_guard_m3g_can_emit_tri_p (__xal_var_tri_45_count : AVal) (__xal_var_byte_45_len : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_tri_45_count) (aGuard (aIn61 __xal_var_byte_45_len) (if aTruth (aFxGe __xal_var_tri_45_count (AVal.int 0)) then (if aTruth (aFxLt __xal_var_tri_45_count (AVal.int 1024)) then (if aTruth (aFxGe __xal_var_byte_45_len (AVal.int 40)) then (aFxLe (aFxAdd __xal_var_byte_45_len (AVal.int 32)) (AVal.int 131072)) else AVal.nil) else AVal.nil) else AVal.nil)))

@[simp] def game_math3d_guard_m3g_can_emit_tri_p_typed (__xal_var_tri_45_count : Int) (__xal_var_byte_45_len : Int) : Bool :=
  ((((decide ((aFxWrap __xal_var_tri_45_count) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_tri_45_count) < (aFxWrap 1024)))) && (decide ((aFxWrap __xal_var_byte_45_len) >= (aFxWrap 40)))) && (decide ((aFxWrap (aFxAddInt __xal_var_byte_45_len 32)) <= (aFxWrap 131072))))

/-- Alien type: (z_mm : Int) -> Int -/
def game_math3d_guard_m3g_fog_q8 (__xal_var_z_45_mm : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_z_45_mm) (aRet61 (if aTruth (aFxLe __xal_var_z_45_mm (AVal.int 500)) then (AVal.int 0) else (if aTruth (aFxGe __xal_var_z_45_mm (AVal.int 120000)) then (AVal.int 255) else (let __xal_var_q := (aFxDiv (aFxMul (aFxSub __xal_var_z_45_mm (AVal.int 500)) (AVal.int 255)) (AVal.int 119500)); (if aTruth (aFxLt __xal_var_q (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxGt __xal_var_q (AVal.int 255)) then (AVal.int 255) else __xal_var_q)))))))

def game_math3d_guard_m3g_fog_q8_int (__xal_var_z_45_mm : Int) : Int :=
  (if (aFxWrap __xal_var_z_45_mm) <= (aFxWrap 500) then 0 else (if (aFxWrap __xal_var_z_45_mm) >= (aFxWrap 120000) then 255 else (let __xal_var_q := (aFxDivInt (aFxMulInt (aFxSubInt __xal_var_z_45_mm 500) 255) 119500); (if (aFxWrap __xal_var_q) < (aFxWrap 0) then 0 else (if (aFxWrap __xal_var_q) > (aFxWrap 255) then 255 else __xal_var_q)))))

@[simp] def game_math3d_guard_m3g_fog_q8_typed (__xal_var_z_45_mm : Int) : Int :=
  (if _h : (aFxWrap __xal_var_z_45_mm) <= (aFxWrap 500) then 0 else (if _h : (aFxWrap __xal_var_z_45_mm) >= (aFxWrap 120000) then 255 else (let __xal_var_q := (aFxDivInt (aFxMulInt (aFxSubInt __xal_var_z_45_mm 500) 255) 119500); (if _h : (aFxWrap __xal_var_q) < (aFxWrap 0) then 0 else (if _h : (aFxWrap __xal_var_q) > (aFxWrap 255) then 255 else __xal_var_q)))))

/-- Alien type: (s : Int) -> Int -/
def game_math3d_guard_m3g_clamp_shade_q8 (__xal_var_s : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_s) (aRet61 (if aTruth (aFxLt __xal_var_s (AVal.int 32)) then (AVal.int 32) else (if aTruth (aFxGt __xal_var_s (AVal.int 255)) then (AVal.int 255) else __xal_var_s))))

def game_math3d_guard_m3g_clamp_shade_q8_int (__xal_var_s : Int) : Int :=
  (if (aFxWrap __xal_var_s) < (aFxWrap 32) then 32 else (if (aFxWrap __xal_var_s) > (aFxWrap 255) then 255 else __xal_var_s))

@[simp] def game_math3d_guard_m3g_clamp_shade_q8_typed (__xal_var_s : Int) : Int :=
  (if _h : (aFxWrap __xal_var_s) < (aFxWrap 32) then 32 else (if _h : (aFxWrap __xal_var_s) > (aFxWrap 255) then 255 else __xal_var_s))

/-- Alien type: Int -/
def game_net_frame_guard_nf_max_payload : AVal :=
  (aRet61 (AVal.int 16384))

def game_net_frame_guard_nf_max_payload_int : Int :=
  16384

@[simp] def game_net_frame_guard_nf_max_payload_typed : Int :=
  16384

/-- Alien type: Int -/
def game_net_frame_guard_nf_max_bundle : AVal :=
  (aRet61 (AVal.int 32))

def game_net_frame_guard_nf_max_bundle_int : Int :=
  32

@[simp] def game_net_frame_guard_nf_max_bundle_typed : Int :=
  32

/-- Alien type: Int -/
def game_net_frame_guard_nf_max_horizon : AVal :=
  (aRet61 (AVal.int 16))

def game_net_frame_guard_nf_max_horizon_int : Int :=
  16

@[simp] def game_net_frame_guard_nf_max_horizon_typed : Int :=
  16

/-- Alien type: (n : Int) -> Bool -/
def game_net_frame_guard_nf_payload_ok_p (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (if aTruth (aFxGt __xal_var_n (AVal.int 0)) then (aFxLe __xal_var_n (AVal.int 16384)) else AVal.nil))

@[simp] def game_net_frame_guard_nf_payload_ok_p_typed (__xal_var_n : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_n) > (aFxWrap 0))) && (decide ((aFxWrap __xal_var_n) <= (aFxWrap 16384))))

/-- Alien type: (n : Int) -> Bool -/
def game_net_frame_guard_nf_bundle_len_ok_p (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (if aTruth (aFxGt __xal_var_n (AVal.int 0)) then (aFxLe __xal_var_n (AVal.int 32)) else AVal.nil))

@[simp] def game_net_frame_guard_nf_bundle_len_ok_p_typed (__xal_var_n : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_n) > (aFxWrap 0))) && (decide ((aFxWrap __xal_var_n) <= (aFxWrap 32))))

/-- Alien type: (pkt_tick : Int) -> (cur_tick : Int) -> Bool -/
def game_net_frame_guard_nf_tick_in_horizon_p (__xal_var_pkt_45_tick : AVal) (__xal_var_cur_45_tick : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pkt_45_tick) (aGuard (aIn61 __xal_var_cur_45_tick) (if aTruth (let __xal_or := (aFxLt __xal_var_pkt_45_tick (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxLt __xal_var_cur_45_tick (AVal.int 0))) then AVal.nil else (if aTruth (aFxLe __xal_var_pkt_45_tick __xal_var_cur_45_tick) then aTrue else (aFxLe (aFxSub __xal_var_pkt_45_tick __xal_var_cur_45_tick) (AVal.int 16))))))

@[simp] def game_net_frame_guard_nf_tick_in_horizon_p_typed (__xal_var_pkt_45_tick : Int) (__xal_var_cur_45_tick : Int) : Bool :=
  (if _h : ((decide ((aFxWrap __xal_var_pkt_45_tick) < (aFxWrap 0))) || (decide ((aFxWrap __xal_var_cur_45_tick) < (aFxWrap 0)))) then false else (if _h : (aFxWrap __xal_var_pkt_45_tick) <= (aFxWrap __xal_var_cur_45_tick) then true else (decide ((aFxWrap (aFxSubInt __xal_var_pkt_45_tick __xal_var_cur_45_tick)) <= (aFxWrap 16)))))

/-- Alien type: (ticks : Int) -> Int -/
def game_net_frame_guard_nf_clamp_latency_ticks (__xal_var_ticks : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ticks) (aRet61 (if aTruth (aFxLt __xal_var_ticks (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxGt __xal_var_ticks (AVal.int 16)) then (AVal.int 16) else __xal_var_ticks))))

@[simp] def game_net_frame_guard_nf_clamp_latency_ticks_typed (__xal_var_ticks : Int) : Int :=
  (if _h : (aFxWrap __xal_var_ticks) < (aFxWrap 0) then 0 else (if _h : (aFxWrap __xal_var_ticks) > (aFxWrap 16) then 16 else __xal_var_ticks))

/-- Alien type: (p : Int) -> Int -/
def game_net_frame_guard_nf_clamp_loss_pct (__xal_var_p : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_p) (aRet61 (if aTruth (aFxLt __xal_var_p (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxGt __xal_var_p (AVal.int 50)) then (AVal.int 50) else __xal_var_p))))

@[simp] def game_net_frame_guard_nf_clamp_loss_pct_typed (__xal_var_p : Int) : Int :=
  (if _h : (aFxWrap __xal_var_p) < (aFxWrap 0) then 0 else (if _h : (aFxWrap __xal_var_p) > (aFxWrap 50) then 50 else __xal_var_p))

/-- Alien type: Int -/
def game_audio_guard_au_quantum_frames : AVal :=
  (aRet61 (AVal.int 128))

def game_audio_guard_au_quantum_frames_int : Int :=
  128

@[simp] def game_audio_guard_au_quantum_frames_typed : Int :=
  128

/-- Alien type: Int -/
def game_audio_guard_au_max_voices : AVal :=
  (aRet61 (AVal.int 64))

def game_audio_guard_au_max_voices_int : Int :=
  64

@[simp] def game_audio_guard_au_max_voices_typed : Int :=
  64

/-- Alien type: Int -/
def game_audio_guard_au_quantum_bytes : AVal :=
  (aRet61 (AVal.int 512))

def game_audio_guard_au_quantum_bytes_int : Int :=
  512

@[simp] def game_audio_guard_au_quantum_bytes_typed : Int :=
  512

/-- Alien type: (v : Int) -> Bool -/
def game_audio_guard_au_voice_valid_p (__xal_var_v : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_v) (if aTruth (aFxGe __xal_var_v (AVal.int 0)) then (aFxLt __xal_var_v (AVal.int 64)) else AVal.nil))

@[simp] def game_audio_guard_au_voice_valid_p_typed (__xal_var_v : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_v) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_v) < (aFxWrap 64))))

/-- Alien type: (g : Int) -> Int -/
def game_audio_guard_au_clamp_gain_milli (__xal_var_g : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_g) (aRet61 (if aTruth (aFxLt __xal_var_g (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxGt __xal_var_g (AVal.int 1000)) then (AVal.int 1000) else __xal_var_g))))

@[simp] def game_audio_guard_au_clamp_gain_milli_typed (__xal_var_g : Int) : Int :=
  (if _h : (aFxWrap __xal_var_g) < (aFxWrap 0) then 0 else (if _h : (aFxWrap __xal_var_g) > (aFxWrap 1000) then 1000 else __xal_var_g))

/-- Alien type: (sr : Int) -> Bool -/
def game_audio_guard_au_sample_rate_ok_p (__xal_var_sr : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_sr) (if aTruth (aFxGe __xal_var_sr (AVal.int 8000)) then (aFxLe __xal_var_sr (AVal.int 192000)) else AVal.nil))

@[simp] def game_audio_guard_au_sample_rate_ok_p_typed (__xal_var_sr : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_sr) >= (aFxWrap 8000))) && (decide ((aFxWrap __xal_var_sr) <= (aFxWrap 192000))))

/-- Alien type: (off : Int) -> (mem_bytes : Int) -> Bool -/
def game_audio_guard_au_wasm_out_valid_p (__xal_var_off : AVal) (__xal_var_mem_45_bytes : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_off) (aGuard (aIn61 __xal_var_mem_45_bytes) (if aTruth (let __xal_or := (aFxLt __xal_var_off (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxLt __xal_var_mem_45_bytes (AVal.int 512))) then AVal.nil else (if aTruth (aFxEq (aFxAnd __xal_var_off (AVal.int 3)) (AVal.int 0)) then (aFxLe __xal_var_off (aFxSub __xal_var_mem_45_bytes (AVal.int 512))) else AVal.nil))))

@[simp] def game_audio_guard_au_wasm_out_valid_p_typed (__xal_var_off : Int) (__xal_var_mem_45_bytes : Int) : Bool :=
  (if _h : ((decide ((aFxWrap __xal_var_off) < (aFxWrap 0))) || (decide ((aFxWrap __xal_var_mem_45_bytes) < (aFxWrap 512)))) then false else ((decide ((aFxWrap (aFxAndInt __xal_var_off 3)) = (aFxWrap 0))) && (decide ((aFxWrap __xal_var_off) <= (aFxWrap (aFxSubInt __xal_var_mem_45_bytes 512))))))

/-- Alien type: (bpm : Int) -> Int -/
def game_audio_guard_au_clamp_bpm (__xal_var_bpm : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_bpm) (aRet61 (if aTruth (aFxLt __xal_var_bpm (AVal.int 60)) then (AVal.int 60) else (if aTruth (aFxGt __xal_var_bpm (AVal.int 220)) then (AVal.int 220) else __xal_var_bpm))))

@[simp] def game_audio_guard_au_clamp_bpm_typed (__xal_var_bpm : Int) : Int :=
  (if _h : (aFxWrap __xal_var_bpm) < (aFxWrap 60) then 60 else (if _h : (aFxWrap __xal_var_bpm) > (aFxWrap 220) then 220 else __xal_var_bpm))

/-- Alien type: Int -/
def game_cam3d_guard_g9_max_bank_mrad : AVal :=
  (aRet61 (AVal.int 620))

def game_cam3d_guard_g9_max_bank_mrad_int : Int :=
  620

@[simp] def game_cam3d_guard_g9_max_bank_mrad_typed : Int :=
  620

/-- Alien type: Int -/
def game_cam3d_guard_g9_ring_near_mm : AVal :=
  (aRet61 (AVal.int 850))

def game_cam3d_guard_g9_ring_near_mm_int : Int :=
  850

@[simp] def game_cam3d_guard_g9_ring_near_mm_typed : Int :=
  850

/-- Alien type: Int -/
def game_cam3d_guard_g9_max_canyon_slices : AVal :=
  (aRet61 (AVal.int 16))

def game_cam3d_guard_g9_max_canyon_slices_int : Int :=
  16

@[simp] def game_cam3d_guard_g9_max_canyon_slices_typed : Int :=
  16

/-- Alien type: (b : Int) -> Int -/
def game_cam3d_guard_g9_clamp_bank_mrad (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_b) (aRet61 (if aTruth (aFxLt __xal_var_b (AVal.int (-620))) then (AVal.int (-620)) else (if aTruth (aFxGt __xal_var_b (AVal.int 620)) then (AVal.int 620) else __xal_var_b))))

def game_cam3d_guard_g9_clamp_bank_mrad_int (__xal_var_b : Int) : Int :=
  (if (aFxWrap __xal_var_b) < (aFxWrap (-620)) then (-620) else (if (aFxWrap __xal_var_b) > (aFxWrap 620) then 620 else __xal_var_b))

@[simp] def game_cam3d_guard_g9_clamp_bank_mrad_typed (__xal_var_b : Int) : Int :=
  (if _h : (aFxWrap __xal_var_b) < (aFxWrap (-620)) then (-620) else (if _h : (aFxWrap __xal_var_b) > (aFxWrap 620) then 620 else __xal_var_b))

/-- Alien type: (b : Int) -> Int -/
def game_cam3d_guard_g9_clamp_boost_permille (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_b) (aRet61 (if aTruth (aFxLt __xal_var_b (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxGt __xal_var_b (AVal.int 1000)) then (AVal.int 1000) else __xal_var_b))))

def game_cam3d_guard_g9_clamp_boost_permille_int (__xal_var_b : Int) : Int :=
  (if (aFxWrap __xal_var_b) < (aFxWrap 0) then 0 else (if (aFxWrap __xal_var_b) > (aFxWrap 1000) then 1000 else __xal_var_b))

@[simp] def game_cam3d_guard_g9_clamp_boost_permille_typed (__xal_var_b : Int) : Int :=
  (if _h : (aFxWrap __xal_var_b) < (aFxWrap 0) then 0 else (if _h : (aFxWrap __xal_var_b) > (aFxWrap 1000) then 1000 else __xal_var_b))

/-- Alien type: (c : Int) -> Int -/
def game_cam3d_guard_g9_clamp_combo (__xal_var_c : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_c) (aRet61 (if aTruth (aFxLt __xal_var_c (AVal.int 1)) then (AVal.int 1) else (if aTruth (aFxGt __xal_var_c (AVal.int 12)) then (AVal.int 12) else __xal_var_c))))

def game_cam3d_guard_g9_clamp_combo_int (__xal_var_c : Int) : Int :=
  (if (aFxWrap __xal_var_c) < (aFxWrap 1) then 1 else (if (aFxWrap __xal_var_c) > (aFxWrap 12) then 12 else __xal_var_c))

@[simp] def game_cam3d_guard_g9_clamp_combo_typed (__xal_var_c : Int) : Int :=
  (if _h : (aFxWrap __xal_var_c) < (aFxWrap 1) then 1 else (if _h : (aFxWrap __xal_var_c) > (aFxWrap 12) then 12 else __xal_var_c))

/-- Alien type: (z_mm : Int) -> Bool -/
def game_cam3d_guard_g9_ring_visible_p (__xal_var_z_45_mm : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_z_45_mm) (if aTruth (aFxGe __xal_var_z_45_mm (AVal.int 850)) then (aFxLe __xal_var_z_45_mm (AVal.int 60000)) else AVal.nil))

@[simp] def game_cam3d_guard_g9_ring_visible_p_typed (__xal_var_z_45_mm : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_z_45_mm) >= (aFxWrap 850))) && (decide ((aFxWrap __xal_var_z_45_mm) <= (aFxWrap 60000))))

/-- Alien type: (r : Int) -> Int -/
def game_cam3d_guard_g9_clamp_ring_rad_mm (__xal_var_r : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_r) (aRet61 (if aTruth (aFxLt __xal_var_r (AVal.int 750)) then (AVal.int 750) else (if aTruth (aFxGt __xal_var_r (AVal.int 1800)) then (AVal.int 1800) else __xal_var_r))))

def game_cam3d_guard_g9_clamp_ring_rad_mm_int (__xal_var_r : Int) : Int :=
  (if (aFxWrap __xal_var_r) < (aFxWrap 750) then 750 else (if (aFxWrap __xal_var_r) > (aFxWrap 1800) then 1800 else __xal_var_r))

@[simp] def game_cam3d_guard_g9_clamp_ring_rad_mm_typed (__xal_var_r : Int) : Int :=
  (if _h : (aFxWrap __xal_var_r) < (aFxWrap 750) then 750 else (if _h : (aFxWrap __xal_var_r) > (aFxWrap 1800) then 1800 else __xal_var_r))

/-- Alien type: (k : Int) -> Int -/
def game_cam3d_guard_g9_clamp_canyon_slices (__xal_var_k : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_k) (aRet61 (if aTruth (aFxLt __xal_var_k (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxGt __xal_var_k (AVal.int 16)) then (AVal.int 16) else __xal_var_k))))

def game_cam3d_guard_g9_clamp_canyon_slices_int (__xal_var_k : Int) : Int :=
  (if (aFxWrap __xal_var_k) < (aFxWrap 0) then 0 else (if (aFxWrap __xal_var_k) > (aFxWrap 16) then 16 else __xal_var_k))

@[simp] def game_cam3d_guard_g9_clamp_canyon_slices_typed (__xal_var_k : Int) : Int :=
  (if _h : (aFxWrap __xal_var_k) < (aFxWrap 0) then 0 else (if _h : (aFxWrap __xal_var_k) > (aFxWrap 16) then 16 else __xal_var_k))

/-- Alien type: (n : Int) -> Bool -/
def game_cam3d_guard_g9_particle_budget_ok_p (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (if aTruth (aFxGe __xal_var_n (AVal.int 0)) then (aFxLe __xal_var_n (AVal.int 64)) else AVal.nil))

@[simp] def game_cam3d_guard_g9_particle_budget_ok_p_typed (__xal_var_n : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_n) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_n) <= (aFxWrap 64))))

/-- Alien type: Int -/
def game_lockstep_guard_g10_ring_cap : AVal :=
  (aRet61 (AVal.int 16))

def game_lockstep_guard_g10_ring_cap_int : Int :=
  16

@[simp] def game_lockstep_guard_g10_ring_cap_typed : Int :=
  16

/-- Alien type: Int -/
def game_lockstep_guard_g10_max_replay_ticks : AVal :=
  (aRet61 (AVal.int 300))

def game_lockstep_guard_g10_max_replay_ticks_int : Int :=
  300

@[simp] def game_lockstep_guard_g10_max_replay_ticks_typed : Int :=
  300

/-- Alien type: (tick : Int) -> Int -/
def game_lockstep_guard_g10_ring_slot (__xal_var_tick : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_tick) (aRet61 (aFxMod (if aTruth (aFxLt __xal_var_tick (AVal.int 0)) then (AVal.int 0) else __xal_var_tick) (AVal.int 16))))

def game_lockstep_guard_g10_ring_slot_int (__xal_var_tick : Int) : Int :=
  (aFxModInt (if (aFxWrap __xal_var_tick) < (aFxWrap 0) then 0 else __xal_var_tick) 16)

@[simp] def game_lockstep_guard_g10_ring_slot_typed (__xal_var_tick : Int) : Int :=
  (aFxModInt (if _h : (aFxWrap __xal_var_tick) < (aFxWrap 0) then 0 else __xal_var_tick) 16)

/-- Alien type: (n : Int) -> Int -/
def game_lockstep_guard_g10_replay_wire_bytes (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aRet61 (aFxAdd (AVal.int 8) (aFxMul __xal_var_n (AVal.int 10)))))

def game_lockstep_guard_g10_replay_wire_bytes_int (__xal_var_n : Int) : Int :=
  (aFxAddInt 8 (aFxMulInt __xal_var_n 10))

@[simp] def game_lockstep_guard_g10_replay_wire_bytes_typed (__xal_var_n : Int) : Int :=
  (aFxAddInt 8 (aFxMulInt __xal_var_n 10))

/-- Alien type: (n : Int) -> (bytes : Int) -> Bool -/
def game_lockstep_guard_g10_replay_len_valid_p (__xal_var_n : AVal) (__xal_var_bytes : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_bytes) (if aTruth (aFxGe __xal_var_n (AVal.int 0)) then (if aTruth (aFxLe __xal_var_n (AVal.int 300)) then (aFxEq __xal_var_bytes (game_lockstep_guard_g10_replay_wire_bytes __xal_var_n)) else AVal.nil) else AVal.nil)))

@[simp] def game_lockstep_guard_g10_replay_len_valid_p_typed (__xal_var_n : Int) (__xal_var_bytes : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_n) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_n) <= (aFxWrap 300) then (decide ((aFxWrap __xal_var_bytes) = (aFxWrap (game_lockstep_guard_g10_replay_wire_bytes_typed __xal_var_n)))) else false) else false)

/-- Alien type: (dt : Int) -> Int -/
def game_lockstep_guard_g10_clamp_dt_us (__xal_var_dt : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_dt) (aRet61 (if aTruth (aFxLt __xal_var_dt (AVal.int 1000)) then (AVal.int 1000) else (if aTruth (aFxGt __xal_var_dt (AVal.int 50000)) then (AVal.int 50000) else __xal_var_dt))))

def game_lockstep_guard_g10_clamp_dt_us_int (__xal_var_dt : Int) : Int :=
  (if (aFxWrap __xal_var_dt) < (aFxWrap 1000) then 1000 else (if (aFxWrap __xal_var_dt) > (aFxWrap 50000) then 50000 else __xal_var_dt))

@[simp] def game_lockstep_guard_g10_clamp_dt_us_typed (__xal_var_dt : Int) : Int :=
  (if _h : (aFxWrap __xal_var_dt) < (aFxWrap 1000) then 1000 else (if _h : (aFxWrap __xal_var_dt) > (aFxWrap 50000) then 50000 else __xal_var_dt))

/-- Alien type: (s : Int) -> Int -/
def game_lockstep_guard_g10_norm_seed (__xal_var_s : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_s) (aRet61 (if aTruth (aFxEq __xal_var_s (AVal.int 0)) then (AVal.int 2049) else __xal_var_s)))

def game_lockstep_guard_g10_norm_seed_int (__xal_var_s : Int) : Int :=
  (if (aFxWrap __xal_var_s) = (aFxWrap 0) then 2049 else __xal_var_s)

@[simp] def game_lockstep_guard_g10_norm_seed_typed (__xal_var_s : Int) : Int :=
  (if _h : (aFxWrap __xal_var_s) = (aFxWrap 0) then 2049 else __xal_var_s)

/-- Alien type: (confirmed : Int) -> (current : Int) -> Bool -/
def game_lockstep_guard_g10_rollback_window_valid_p (__xal_var_confirmed : AVal) (__xal_var_current : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_confirmed) (aGuard (aIn61 __xal_var_current) (if aTruth (aFxGe __xal_var_confirmed (AVal.int 0)) then (if aTruth (aFxGe __xal_var_current __xal_var_confirmed) then (aFxLe (aFxSub __xal_var_current __xal_var_confirmed) (AVal.int 16)) else AVal.nil) else AVal.nil)))

@[simp] def game_lockstep_guard_g10_rollback_window_valid_p_typed (__xal_var_confirmed : Int) (__xal_var_current : Int) : Bool :=
  (((decide ((aFxWrap __xal_var_confirmed) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_current) >= (aFxWrap __xal_var_confirmed)))) && (decide ((aFxWrap (aFxSubInt __xal_var_current __xal_var_confirmed)) <= (aFxWrap 16))))

/-- Alien type: (w : Int) -> Int -/
def game_lockstep_guard_g10_pacer_window_clamp (__xal_var_w : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aRet61 (if aTruth (aFxLt __xal_var_w (AVal.int 16)) then (AVal.int 16) else (if aTruth (aFxGt __xal_var_w (AVal.int 240)) then (AVal.int 240) else __xal_var_w))))

def game_lockstep_guard_g10_pacer_window_clamp_int (__xal_var_w : Int) : Int :=
  (if (aFxWrap __xal_var_w) < (aFxWrap 16) then 16 else (if (aFxWrap __xal_var_w) > (aFxWrap 240) then 240 else __xal_var_w))

@[simp] def game_lockstep_guard_g10_pacer_window_clamp_typed (__xal_var_w : Int) : Int :=
  (if _h : (aFxWrap __xal_var_w) < (aFxWrap 16) then 16 else (if _h : (aFxWrap __xal_var_w) > (aFxWrap 240) then 240 else __xal_var_w))

/-- Alien type: Int -/
def game_agmp_v2_guard_g11_max_tel_alias : AVal :=
  (aRet61 (AVal.int 6))

def game_agmp_v2_guard_g11_max_tel_alias_int : Int :=
  6

@[simp] def game_agmp_v2_guard_g11_max_tel_alias_typed : Int :=
  6

/-- Alien type: Int -/
def game_agmp_v2_guard_g11_max_cond_depth : AVal :=
  (aRet61 (AVal.int 28))

def game_agmp_v2_guard_g11_max_cond_depth_int : Int :=
  28

@[simp] def game_agmp_v2_guard_g11_max_cond_depth_typed : Int :=
  28

/-- Alien type: Int -/
def game_agmp_v2_guard_g11_max_ast_nodes : AVal :=
  (aRet61 (AVal.int 512))

def game_agmp_v2_guard_g11_max_ast_nodes_int : Int :=
  512

@[simp] def game_agmp_v2_guard_g11_max_ast_nodes_typed : Int :=
  512

/-- Alien type: (idx : Int) -> Bool -/
def game_agmp_v2_guard_g11_tel_alias_valid_p (__xal_var_idx : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_idx) (if aTruth (aFxGe __xal_var_idx (AVal.int 0)) then (aFxLe __xal_var_idx (AVal.int 6)) else AVal.nil))

@[simp] def game_agmp_v2_guard_g11_tel_alias_valid_p_typed (__xal_var_idx : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_idx) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_idx) <= (aFxWrap 6))))

/-- Alien type: (d : Int) -> Bool -/
def game_agmp_v2_guard_g11_cond_depth_ok_p (__xal_var_d : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_d) (if aTruth (aFxGe __xal_var_d (AVal.int 0)) then (aFxLe __xal_var_d (AVal.int 28)) else AVal.nil))

@[simp] def game_agmp_v2_guard_g11_cond_depth_ok_p_typed (__xal_var_d : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_d) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_d) <= (aFxWrap 28))))

/-- Alien type: (fuel_v : Int) -> (cost : Int) -> Bool -/
def game_agmp_v2_guard_g11_branch_fuel_ok_p (__xal_var_fuel : AVal) (__xal_var_cost : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_fuel) (aGuard (aIn61 __xal_var_cost) (if aTruth (aFxGe __xal_var_fuel (AVal.int 0)) then (if aTruth (aFxLe __xal_var_fuel (AVal.int 250000)) then (if aTruth (aFxGt __xal_var_cost (AVal.int 0)) then (aFxLt __xal_var_cost __xal_var_fuel) else AVal.nil) else AVal.nil) else AVal.nil)))

@[simp] def game_agmp_v2_guard_g11_branch_fuel_ok_p_typed (__xal_var_fuel : Int) (__xal_var_cost : Int) : Bool :=
  ((((decide ((aFxWrap __xal_var_fuel) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_fuel) <= (aFxWrap 250000)))) && (decide ((aFxWrap __xal_var_cost) > (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_cost) < (aFxWrap __xal_var_fuel))))

/-- Alien type: (na : Int) -> (nb : Int) -> (nt : Int) -> Int -/
def game_agmp_v2_guard_g11_lerp_node_cost (__xal_var_na : AVal) (__xal_var_nb : AVal) (__xal_var_nt : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_na) (aGuard (aIn61 __xal_var_nb) (aGuard (aIn61 __xal_var_nt) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_na (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_nb (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_nt (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_na (AVal.int 128)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_nb (AVal.int 128)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_nt (AVal.int 128))))))) then (AVal.int (-1)) else (aFxAdd (AVal.int 11) (aFxAdd __xal_var_na (aFxAdd __xal_var_nb __xal_var_nt))))))))

@[simp] def game_agmp_v2_guard_g11_lerp_node_cost_typed (__xal_var_na : Int) (__xal_var_nb : Int) (__xal_var_nt : Int) : Int :=
  (if _h : ((((((decide ((aFxWrap __xal_var_na) < (aFxWrap 1))) || (decide ((aFxWrap __xal_var_nb) < (aFxWrap 1)))) || (decide ((aFxWrap __xal_var_nt) < (aFxWrap 1)))) || (decide ((aFxWrap __xal_var_na) > (aFxWrap 128)))) || (decide ((aFxWrap __xal_var_nb) > (aFxWrap 128)))) || (decide ((aFxWrap __xal_var_nt) > (aFxWrap 128)))) then (-1) else (aFxAddInt 11 (aFxAddInt __xal_var_na (aFxAddInt __xal_var_nb __xal_var_nt))))

/-- Alien type: (nf : Int) -> (nlo : Int) -> (nhi : Int) -> Int -/
def game_agmp_v2_guard_g11_pulse_node_cost (__xal_var_nf : AVal) (__xal_var_nlo : AVal) (__xal_var_nhi : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_nf) (aGuard (aIn61 __xal_var_nlo) (aGuard (aIn61 __xal_var_nhi) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_nf (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_nlo (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_nhi (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_nf (AVal.int 128)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_nlo (AVal.int 128)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_nhi (AVal.int 128))))))) then (AVal.int (-1)) else (aFxAdd (AVal.int 13) (aFxAdd __xal_var_nf (aFxAdd __xal_var_nlo __xal_var_nhi))))))))

@[simp] def game_agmp_v2_guard_g11_pulse_node_cost_typed (__xal_var_nf : Int) (__xal_var_nlo : Int) (__xal_var_nhi : Int) : Int :=
  (if _h : ((((((decide ((aFxWrap __xal_var_nf) < (aFxWrap 1))) || (decide ((aFxWrap __xal_var_nlo) < (aFxWrap 1)))) || (decide ((aFxWrap __xal_var_nhi) < (aFxWrap 1)))) || (decide ((aFxWrap __xal_var_nf) > (aFxWrap 128)))) || (decide ((aFxWrap __xal_var_nlo) > (aFxWrap 128)))) || (decide ((aFxWrap __xal_var_nhi) > (aFxWrap 128)))) then (-1) else (aFxAddInt 13 (aFxAddInt __xal_var_nf (aFxAddInt __xal_var_nlo __xal_var_nhi))))

/-- Alien type: (n : Int) -> Int -/
def game_agmp_v2_guard_g11_clamp_node_budget (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aRet61 (if aTruth (aFxLt __xal_var_n (AVal.int 1)) then (AVal.int 1) else (if aTruth (aFxGt __xal_var_n (AVal.int 512)) then (AVal.int 512) else __xal_var_n))))

def game_agmp_v2_guard_g11_clamp_node_budget_int (__xal_var_n : Int) : Int :=
  (if (aFxWrap __xal_var_n) < (aFxWrap 1) then 1 else (if (aFxWrap __xal_var_n) > (aFxWrap 512) then 512 else __xal_var_n))

@[simp] def game_agmp_v2_guard_g11_clamp_node_budget_typed (__xal_var_n : Int) : Int :=
  (if _h : (aFxWrap __xal_var_n) < (aFxWrap 1) then 1 else (if _h : (aFxWrap __xal_var_n) > (aFxWrap 512) then 512 else __xal_var_n))

/-- Alien type: (nodes : Int) -> Bool -/
def game_agmp_v2_guard_g11_desugar_nodes_ok_p (__xal_var_nodes : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_nodes) (if aTruth (aFxGe __xal_var_nodes (AVal.int 1)) then (aFxLe __xal_var_nodes (AVal.int 512)) else AVal.nil))

@[simp] def game_agmp_v2_guard_g11_desugar_nodes_ok_p_typed (__xal_var_nodes : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_nodes) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_nodes) <= (aFxWrap 512))))

/-- Alien type: (gen : Int) -> Int -/
def game_agmp_v2_guard_g11_reactive_gen_next (__xal_var_gen : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_gen) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_gen (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_gen (AVal.int 1000000000))) then (AVal.int 1) else (aFxAdd __xal_var_gen (AVal.int 1)))))

@[simp] def game_agmp_v2_guard_g11_reactive_gen_next_typed (__xal_var_gen : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_gen) < (aFxWrap 0))) || (decide ((aFxWrap __xal_var_gen) >= (aFxWrap 1000000000)))) then 1 else (aFxAddInt __xal_var_gen 1))

/-- Alien type: Int -/
def game_depth3d_guard_g12_z16_min : AVal :=
  (aRet61 (AVal.int 1))

def game_depth3d_guard_g12_z16_min_int : Int :=
  1

@[simp] def game_depth3d_guard_g12_z16_min_typed : Int :=
  1

/-- Alien type: Int -/
def game_depth3d_guard_g12_z16_max : AVal :=
  (aRet61 (AVal.int 65535))

def game_depth3d_guard_g12_z16_max_int : Int :=
  65535

@[simp] def game_depth3d_guard_g12_z16_max_typed : Int :=
  65535

/-- Alien type: Int -/
def game_depth3d_guard_g12_max_bolts : AVal :=
  (aRet61 (AVal.int 28))

def game_depth3d_guard_g12_max_bolts_int : Int :=
  28

@[simp] def game_depth3d_guard_g12_max_bolts_typed : Int :=
  28

/-- Alien type: Int -/
def game_depth3d_guard_g12_shield_count : AVal :=
  (aRet61 (AVal.int 4))

def game_depth3d_guard_g12_shield_count_int : Int :=
  4

@[simp] def game_depth3d_guard_g12_shield_count_typed : Int :=
  4

/-- Alien type: (z : Int) -> Int -/
def game_depth3d_guard_g12_clamp_z16 (__xal_var_z : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_z) (aRet61 (if aTruth (aFxLt __xal_var_z (AVal.int 1)) then (AVal.int 1) else (if aTruth (aFxGt __xal_var_z (AVal.int 65535)) then (AVal.int 65535) else __xal_var_z))))

def game_depth3d_guard_g12_clamp_z16_int (__xal_var_z : Int) : Int :=
  (if (aFxWrap __xal_var_z) < (aFxWrap 1) then 1 else (if (aFxWrap __xal_var_z) > (aFxWrap 65535) then 65535 else __xal_var_z))

@[simp] def game_depth3d_guard_g12_clamp_z16_typed (__xal_var_z : Int) : Int :=
  (if _h : (aFxWrap __xal_var_z) < (aFxWrap 1) then 1 else (if _h : (aFxWrap __xal_var_z) > (aFxWrap 65535) then 65535 else __xal_var_z))

/-- Alien type: (z_near : Int) -> (z_far : Int) -> Bool -/
def game_depth3d_guard_g12_depth_ordered_p (__xal_var_z_45_near : AVal) (__xal_var_z_45_far : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_z_45_near) (aGuard (aIn61 __xal_var_z_45_far) (if aTruth (aFxGe __xal_var_z_45_near (AVal.int 1)) then (if aTruth (aFxLt __xal_var_z_45_near __xal_var_z_45_far) then (aFxLe __xal_var_z_45_far (AVal.int 65535)) else AVal.nil) else AVal.nil)))

@[simp] def game_depth3d_guard_g12_depth_ordered_p_typed (__xal_var_z_45_near : Int) (__xal_var_z_45_far : Int) : Bool :=
  (((decide ((aFxWrap __xal_var_z_45_near) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_z_45_near) < (aFxWrap __xal_var_z_45_far)))) && (decide ((aFxWrap __xal_var_z_45_far) <= (aFxWrap 65535))))

/-- Alien type: (r_px : Int) -> (vw : Int) -> Bool -/
def game_depth3d_guard_g12_light_radius_ok_p (__xal_var_r_45_px : AVal) (__xal_var_vw : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_r_45_px) (aGuard (aIn61 __xal_var_vw) (if aTruth (aFxGt __xal_var_r_45_px (AVal.int 0)) then (if aTruth (aFxGe __xal_var_vw (AVal.int 240)) then (if aTruth (aFxLe __xal_var_vw (AVal.int 4096)) then (aFxLt (aFxMul __xal_var_r_45_px (AVal.int 2)) __xal_var_vw) else AVal.nil) else AVal.nil) else AVal.nil)))

@[simp] def game_depth3d_guard_g12_light_radius_ok_p_typed (__xal_var_r_45_px : Int) (__xal_var_vw : Int) : Bool :=
  ((((decide ((aFxWrap __xal_var_r_45_px) > (aFxWrap 0))) && (decide ((aFxWrap __xal_var_vw) >= (aFxWrap 240)))) && (decide ((aFxWrap __xal_var_vw) <= (aFxWrap 4096)))) && (decide ((aFxWrap (aFxMulInt __xal_var_r_45_px 2)) < (aFxWrap __xal_var_vw))))

/-- Alien type: (hp : Int) -> Int -/
def game_depth3d_guard_g12_clamp_shield_hp (__xal_var_hp : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hp) (aRet61 (if aTruth (aFxLt __xal_var_hp (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxGt __xal_var_hp (AVal.int 64)) then (AVal.int 64) else __xal_var_hp))))

def game_depth3d_guard_g12_clamp_shield_hp_int (__xal_var_hp : Int) : Int :=
  (if (aFxWrap __xal_var_hp) < (aFxWrap 0) then 0 else (if (aFxWrap __xal_var_hp) > (aFxWrap 64) then 64 else __xal_var_hp))

@[simp] def game_depth3d_guard_g12_clamp_shield_hp_typed (__xal_var_hp : Int) : Int :=
  (if _h : (aFxWrap __xal_var_hp) < (aFxWrap 0) then 0 else (if _h : (aFxWrap __xal_var_hp) > (aFxWrap 64) then 64 else __xal_var_hp))

/-- Alien type: (tier : Int) -> Int -/
def game_depth3d_guard_g12_boss_max_hp (__xal_var_tier : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_tier) (aRet61 (let __xal_var_tc := (if aTruth (aFxLt __xal_var_tier (AVal.int 1)) then (AVal.int 1) else (if aTruth (aFxGt __xal_var_tier (AVal.int 100)) then (AVal.int 100) else __xal_var_tier)); (aFxAdd (AVal.int 40) (aFxMul __xal_var_tc (AVal.int 16))))))

def game_depth3d_guard_g12_boss_max_hp_int (__xal_var_tier : Int) : Int :=
  (let __xal_var_tc := (if (aFxWrap __xal_var_tier) < (aFxWrap 1) then 1 else (if (aFxWrap __xal_var_tier) > (aFxWrap 100) then 100 else __xal_var_tier)); (aFxAddInt 40 (aFxMulInt __xal_var_tc 16)))

@[simp] def game_depth3d_guard_g12_boss_max_hp_typed (__xal_var_tier : Int) : Int :=
  (let __xal_var_tc := (if _h : (aFxWrap __xal_var_tier) < (aFxWrap 1) then 1 else (if _h : (aFxWrap __xal_var_tier) > (aFxWrap 100) then 100 else __xal_var_tier)); (aFxAddInt 40 (aFxMulInt __xal_var_tc 16)))

/-- Alien type: (n : Int) -> Int -/
def game_depth3d_guard_g12_clamp_bolt_count (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aRet61 (if aTruth (aFxLt __xal_var_n (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxGt __xal_var_n (AVal.int 28)) then (AVal.int 28) else __xal_var_n))))

def game_depth3d_guard_g12_clamp_bolt_count_int (__xal_var_n : Int) : Int :=
  (if (aFxWrap __xal_var_n) < (aFxWrap 0) then 0 else (if (aFxWrap __xal_var_n) > (aFxWrap 28) then 28 else __xal_var_n))

@[simp] def game_depth3d_guard_g12_clamp_bolt_count_typed (__xal_var_n : Int) : Int :=
  (if _h : (aFxWrap __xal_var_n) < (aFxWrap 0) then 0 else (if _h : (aFxWrap __xal_var_n) > (aFxWrap 28) then 28 else __xal_var_n))

/-- Alien type: (n : Int) -> Bool -/
def game_depth3d_guard_g12_pwa_cache_entries_ok_p (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (if aTruth (aFxGe __xal_var_n (AVal.int 1)) then (aFxLe __xal_var_n (AVal.int 128)) else AVal.nil))

@[simp] def game_depth3d_guard_g12_pwa_cache_entries_ok_p_typed (__xal_var_n : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_n) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_n) <= (aFxWrap 128))))

/-- Alien type: (z16 : Int) -> Int -/
def game_metal_depth_guard_g13_depth32_u16_valid (__xal_var_z16 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_z16) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_z16 (AVal.int 1)) then (aFxLe __xal_var_z16 (AVal.int 65535)) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))

@[simp] def game_metal_depth_guard_g13_depth32_u16_valid_typed (__xal_var_z16 : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_z16) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_z16) <= (aFxWrap 65535)))) then 1 else 0)

/-- Alien type: (tris : Int) -> Int -/
def game_metal_depth_guard_g13_metal_vert_cap (__xal_var_tris : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_tris) (aRet61 (if aTruth (aFxLt __xal_var_tris (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxGt __xal_var_tris (AVal.int 16384)) then (AVal.int 49152) else (aFxMul __xal_var_tris (AVal.int 3))))))

def game_metal_depth_guard_g13_metal_vert_cap_int (__xal_var_tris : Int) : Int :=
  (if (aFxWrap __xal_var_tris) < (aFxWrap 0) then 0 else (if (aFxWrap __xal_var_tris) > (aFxWrap 16384) then 49152 else (aFxMulInt __xal_var_tris 3)))

@[simp] def game_metal_depth_guard_g13_metal_vert_cap_typed (__xal_var_tris : Int) : Int :=
  (if _h : (aFxWrap __xal_var_tris) < (aFxWrap 0) then 0 else (if _h : (aFxWrap __xal_var_tris) > (aFxWrap 16384) then 49152 else (aFxMulInt __xal_var_tris 3)))

/-- Alien type: (frames : Int) -> Int -/
def game_metal_depth_guard_g13_audio_pcm_frames (__xal_var_frames : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_frames) (aRet61 (if aTruth (aFxLt __xal_var_frames (AVal.int 64)) then (AVal.int 64) else (if aTruth (aFxGt __xal_var_frames (AVal.int 16384)) then (AVal.int 16384) else __xal_var_frames))))

def game_metal_depth_guard_g13_audio_pcm_frames_int (__xal_var_frames : Int) : Int :=
  (if (aFxWrap __xal_var_frames) < (aFxWrap 64) then 64 else (if (aFxWrap __xal_var_frames) > (aFxWrap 16384) then 16384 else __xal_var_frames))

@[simp] def game_metal_depth_guard_g13_audio_pcm_frames_typed (__xal_var_frames : Int) : Int :=
  (if _h : (aFxWrap __xal_var_frames) < (aFxWrap 64) then 64 else (if _h : (aFxWrap __xal_var_frames) > (aFxWrap 16384) then 16384 else __xal_var_frames))

/-- Alien type: (sr : Int) -> Int -/
def game_metal_depth_guard_g13_audio_sr_clamp (__xal_var_sr : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_sr) (aRet61 (if aTruth (aFxLt __xal_var_sr (AVal.int 8000)) then (AVal.int 44100) else (if aTruth (aFxGt __xal_var_sr (AVal.int 96000)) then (AVal.int 96000) else __xal_var_sr))))

def game_metal_depth_guard_g13_audio_sr_clamp_int (__xal_var_sr : Int) : Int :=
  (if (aFxWrap __xal_var_sr) < (aFxWrap 8000) then 44100 else (if (aFxWrap __xal_var_sr) > (aFxWrap 96000) then 96000 else __xal_var_sr))

@[simp] def game_metal_depth_guard_g13_audio_sr_clamp_typed (__xal_var_sr : Int) : Int :=
  (if _h : (aFxWrap __xal_var_sr) < (aFxWrap 8000) then 44100 else (if _h : (aFxWrap __xal_var_sr) > (aFxWrap 96000) then 96000 else __xal_var_sr))

/-- Alien type: (sfx_id : Int) -> Int -/
def game_metal_depth_guard_g13_sfx_freq_hz (__xal_var_sfx_45_id : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_sfx_45_id) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_sfx_45_id (AVal.int 1)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_sfx_45_id (AVal.int 32))) then (AVal.int (-1)) else (aFxAdd (AVal.int 220) (aFxMul __xal_var_sfx_45_id (AVal.int 95))))))

@[simp] def game_metal_depth_guard_g13_sfx_freq_hz_typed (__xal_var_sfx_45_id : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_sfx_45_id) < (aFxWrap 1))) || (decide ((aFxWrap __xal_var_sfx_45_id) > (aFxWrap 32)))) then (-1) else (aFxAddInt 220 (aFxMulInt __xal_var_sfx_45_id 95)))

/-- Alien type: (seed : Int) -> Int -/
def game_metal_depth_guard_g13_game_slot_mod (__xal_var_seed : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_seed) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_seed (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_seed (AVal.int 2147483647))) then (AVal.int 0) else (aFxMod __xal_var_seed (AVal.int 3)))))

@[simp] def game_metal_depth_guard_g13_game_slot_mod_typed (__xal_var_seed : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_seed) < (aFxWrap 0))) || (decide ((aFxWrap __xal_var_seed) > (aFxWrap 2147483647)))) then 0 else (aFxModInt __xal_var_seed 3))

/-- Alien type: (n : Int) -> Int -/
def game_metal_depth_guard_g13_gles3_dl_bounds (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_n (AVal.int 40)) then (aFxLe __xal_var_n (AVal.int 524288)) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))

@[simp] def game_metal_depth_guard_g13_gles3_dl_bounds_typed (__xal_var_n : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_n) >= (aFxWrap 40))) && (decide ((aFxWrap __xal_var_n) <= (aFxWrap 524288)))) then 1 else 0)

/-- Alien type: (mask : Int) -> Int -/
def game_metal_depth_guard_g13_gamepad_mask_valid (__xal_var_mask : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_mask) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_mask (AVal.int 0)) then (aFxLe __xal_var_mask (AVal.int 31)) else AVal.nil) then __xal_var_mask else (AVal.int 0))))

@[simp] def game_metal_depth_guard_g13_gamepad_mask_valid_typed (__xal_var_mask : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_mask) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_mask) <= (aFxWrap 31)))) then __xal_var_mask else 0)

/-- Alien type: (idx : Int) -> Int -/
def game_remote_agmp_guard_g14_remote_game_id_valid (__xal_var_idx : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_idx) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_idx (AVal.int 0)) then (aFxLe __xal_var_idx (AVal.int 6)) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))

@[simp] def game_remote_agmp_guard_g14_remote_game_id_valid_typed (__xal_var_idx : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_idx) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_idx) <= (aFxWrap 6)))) then 1 else 0)

/-- Alien type: (prev : Int) -> (next : Int) -> Int -/
def game_remote_agmp_guard_g14_remote_seq_monotonic (__xal_var_prev : AVal) (__xal_var_next : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_prev) (aGuard (aIn61 __xal_var_next) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_prev (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_prev (AVal.int 1000000000))) then (AVal.int 0) else (if aTruth (if aTruth (aFxGt __xal_var_next __xal_var_prev) then (aFxLe __xal_var_next (aFxAdd __xal_var_prev (AVal.int 1024))) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))))

@[simp] def game_remote_agmp_guard_g14_remote_seq_monotonic_typed (__xal_var_prev : Int) (__xal_var_next : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_prev) < (aFxWrap 0))) || (decide ((aFxWrap __xal_var_prev) > (aFxWrap 1000000000)))) then 0 else (if _h : ((decide ((aFxWrap __xal_var_next) > (aFxWrap __xal_var_prev))) && (decide ((aFxWrap __xal_var_next) <= (aFxWrap (aFxAddInt __xal_var_prev 1024))))) then 1 else 0))

/-- Alien type: (sig_bytes : Int) -> Int -/
def game_remote_agmp_guard_g14_remote_sig_len (__xal_var_sig_45_bytes : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_sig_45_bytes) (aRet61 (if aTruth (aFxEq __xal_var_sig_45_bytes (AVal.int 64)) then (AVal.int 1) else (AVal.int 0))))

def game_remote_agmp_guard_g14_remote_sig_len_int (__xal_var_sig_45_bytes : Int) : Int :=
  (if (aFxWrap __xal_var_sig_45_bytes) = (aFxWrap 64) then 1 else 0)

@[simp] def game_remote_agmp_guard_g14_remote_sig_len_typed (__xal_var_sig_45_bytes : Int) : Int :=
  (if _h : (aFxWrap __xal_var_sig_45_bytes) = (aFxWrap 64) then 1 else 0)

/-- Alien type: (n : Int) -> Int -/
def game_remote_agmp_guard_g14_remote_payload_cap (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_n (AVal.int 1)) then (aFxLe __xal_var_n (AVal.int 4096)) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))

@[simp] def game_remote_agmp_guard_g14_remote_payload_cap_typed (__xal_var_n : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_n) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_n) <= (aFxWrap 4096)))) then 1 else 0)

/-- Alien type: (local_sid : Int) -> (req_sid : Int) -> Int -/
def game_remote_agmp_guard_g14_remote_session_match (__xal_var_local_45_sid : AVal) (__xal_var_req_45_sid : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_local_45_sid) (aGuard (aIn61 __xal_var_req_45_sid) (aRet61 (if aTruth (if aTruth (aFxGt __xal_var_local_45_sid (AVal.int 0)) then (aFxEq __xal_var_local_45_sid __xal_var_req_45_sid) else AVal.nil) then (AVal.int 1) else (AVal.int 0)))))

@[simp] def game_remote_agmp_guard_g14_remote_session_match_typed (__xal_var_local_45_sid : Int) (__xal_var_req_45_sid : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_local_45_sid) > (aFxWrap 0))) && (decide ((aFxWrap __xal_var_local_45_sid) = (aFxWrap __xal_var_req_45_sid)))) then 1 else 0)

/-- Alien type: (px : Int) -> Int -/
def game_remote_agmp_guard_g14_pwa_icon_size_valid (__xal_var_px : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_px) (aRet61 (if aTruth (let __xal_or := (aFxEq __xal_var_px (AVal.int 180)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_px (AVal.int 192)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_px (AVal.int 512)))) then (AVal.int 1) else (AVal.int 0))))

@[simp] def game_remote_agmp_guard_g14_pwa_icon_size_valid_typed (__xal_var_px : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_px) = (aFxWrap 180))) || (decide ((aFxWrap __xal_var_px) = (aFxWrap 192)))) || (decide ((aFxWrap __xal_var_px) = (aFxWrap 512)))) then 1 else 0)

/-- Alien type: (reduced : Int) -> Int -/
def game_remote_agmp_guard_g14_bloom_reduced_pct (__xal_var_reduced : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_reduced) (aRet61 (if aTruth (aFxEq __xal_var_reduced (AVal.int 1)) then (AVal.int 45) else (AVal.int 100))))

def game_remote_agmp_guard_g14_bloom_reduced_pct_int (__xal_var_reduced : Int) : Int :=
  (if (aFxWrap __xal_var_reduced) = (aFxWrap 1) then 45 else 100)

@[simp] def game_remote_agmp_guard_g14_bloom_reduced_pct_typed (__xal_var_reduced : Int) : Int :=
  (if _h : (aFxWrap __xal_var_reduced) = (aFxWrap 1) then 45 else 100)

/-- Alien type: (n : Int) -> Int -/
def game_studio_replay_guard_g15_snap_ring_cap_ok (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_n (AVal.int 1)) then (aFxLe __xal_var_n (AVal.int 30)) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))

@[simp] def game_studio_replay_guard_g15_snap_ring_cap_ok_typed (__xal_var_n : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_n) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_n) <= (aFxWrap 30)))) then 1 else 0)

/-- Alien type: (idx : Int) -> (n : Int) -> Int -/
def game_studio_replay_guard_g15_scrub_idx_clamp (__xal_var_idx : AVal) (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_idx) (aGuard (aIn61 __xal_var_n) (aRet61 (if aTruth (aFxLe __xal_var_n (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxLt __xal_var_idx (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxGe __xal_var_idx __xal_var_n) then (aFxSub __xal_var_n (AVal.int 1)) else __xal_var_idx))))))

def game_studio_replay_guard_g15_scrub_idx_clamp_int (__xal_var_idx : Int) (__xal_var_n : Int) : Int :=
  (if (aFxWrap __xal_var_n) <= (aFxWrap 0) then 0 else (if (aFxWrap __xal_var_idx) < (aFxWrap 0) then 0 else (if (aFxWrap __xal_var_idx) >= (aFxWrap __xal_var_n) then (aFxSubInt __xal_var_n 1) else __xal_var_idx)))

@[simp] def game_studio_replay_guard_g15_scrub_idx_clamp_typed (__xal_var_idx : Int) (__xal_var_n : Int) : Int :=
  (if _h : (aFxWrap __xal_var_n) <= (aFxWrap 0) then 0 else (if _h : (aFxWrap __xal_var_idx) < (aFxWrap 0) then 0 else (if _h : (aFxWrap __xal_var_idx) >= (aFxWrap __xal_var_n) then (aFxSubInt __xal_var_n 1) else __xal_var_idx)))

/-- Alien type: (n : Int) -> Int -/
def game_studio_replay_guard_g15_replay_log_cap_ok (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_n (AVal.int 0)) then (aFxLe __xal_var_n (AVal.int 300)) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))

@[simp] def game_studio_replay_guard_g15_replay_log_cap_ok_typed (__xal_var_n : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_n) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_n) <= (aFxWrap 300)))) then 1 else 0)

/-- Alien type: (slot : Int) -> Int -/
def game_studio_replay_guard_g15_tel_slot_valid (__xal_var_slot : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_slot) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_slot (AVal.int 0)) then (aFxLe __xal_var_slot (AVal.int 7)) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))

@[simp] def game_studio_replay_guard_g15_tel_slot_valid_typed (__xal_var_slot : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_slot) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_slot) <= (aFxWrap 7)))) then 1 else 0)

/-- Alien type: (s : Int) -> Int -/
def game_studio_replay_guard_g15_snap_stride_ok (__xal_var_s : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_s) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_s (AVal.int 5)) then (aFxLe __xal_var_s (AVal.int 60)) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))

@[simp] def game_studio_replay_guard_g15_snap_stride_ok_typed (__xal_var_s : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_s) >= (aFxWrap 5))) && (decide ((aFxWrap __xal_var_s) <= (aFxWrap 60)))) then 1 else 0)

/-- Alien type: (bytes : Int) -> Int -/
def game_studio_replay_guard_g15_gif_size_ok (__xal_var_bytes : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_bytes) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_bytes (AVal.int 1)) then (aFxLe __xal_var_bytes (AVal.int 1572864)) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))

@[simp] def game_studio_replay_guard_g15_gif_size_ok_typed (__xal_var_bytes : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_bytes) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_bytes) <= (aFxWrap 1572864)))) then 1 else 0)

/-- Alien type: (a : Int) -> Int -/
def game_studio_replay_guard_g15_alpha_q16_valid (__xal_var_a : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_a (AVal.int 0)) then (aFxLe __xal_var_a (AVal.int 65535)) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))

@[simp] def game_studio_replay_guard_g15_alpha_q16_valid_typed (__xal_var_a : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_a) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_a) <= (aFxWrap 65535)))) then 1 else 0)

/-- Alien type: (e : Int) -> Int -/
def game_studio_replay_guard_g15_studio_epoch_inc (__xal_var_e : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_e) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_e (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_e (AVal.int 1000000000))) then (AVal.int 1) else (aFxAdd __xal_var_e (AVal.int 1)))))

@[simp] def game_studio_replay_guard_g15_studio_epoch_inc_typed (__xal_var_e : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_e) < (aFxWrap 0))) || (decide ((aFxWrap __xal_var_e) >= (aFxWrap 1000000000)))) then 1 else (aFxAddInt __xal_var_e 1))

/-- Alien type: (k : Int) -> Int -/
def game_wasm_iv32_guard_g16_b32_slot_limit (__xal_var_k : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_k) (aRet61 (if aTruth (aFxLt __xal_var_k (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxGt __xal_var_k (AVal.int 2)) then (AVal.int 2) else __xal_var_k))))

def game_wasm_iv32_guard_g16_b32_slot_limit_int (__xal_var_k : Int) : Int :=
  (if (aFxWrap __xal_var_k) < (aFxWrap 0) then 0 else (if (aFxWrap __xal_var_k) > (aFxWrap 2) then 2 else __xal_var_k))

@[simp] def game_wasm_iv32_guard_g16_b32_slot_limit_typed (__xal_var_k : Int) : Int :=
  (if _h : (aFxWrap __xal_var_k) < (aFxWrap 0) then 0 else (if _h : (aFxWrap __xal_var_k) > (aFxWrap 2) then 2 else __xal_var_k))

/-- Alien type: (idx : Int) -> Int -/
def game_wasm_iv32_guard_g16_iv32_byte_offset_safe (__xal_var_idx : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_idx) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_idx (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_idx (AVal.int 268435455))) then (AVal.int (-1)) else (aFxMul __xal_var_idx (AVal.int 8)))))

@[simp] def game_wasm_iv32_guard_g16_iv32_byte_offset_safe_typed (__xal_var_idx : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_idx) < (aFxWrap 0))) || (decide ((aFxWrap __xal_var_idx) > (aFxWrap 268435455)))) then (-1) else (aFxMulInt __xal_var_idx 8))

/-- Alien type: (s : Int) -> Int -/
def game_wasm_iv32_guard_g16_stride_pow2_ok (__xal_var_s : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_s) (aRet61 (if aTruth (let __xal_or := (aFxEq __xal_var_s (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_s (AVal.int 2)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_s (AVal.int 4)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_s (AVal.int 8))))) then (AVal.int 1) else (AVal.int 0))))

@[simp] def game_wasm_iv32_guard_g16_stride_pow2_ok_typed (__xal_var_s : Int) : Int :=
  (if _h : ((((decide ((aFxWrap __xal_var_s) = (aFxWrap 1))) || (decide ((aFxWrap __xal_var_s) = (aFxWrap 2)))) || (decide ((aFxWrap __xal_var_s) = (aFxWrap 4)))) || (decide ((aFxWrap __xal_var_s) = (aFxWrap 8)))) then 1 else 0)

/-- Alien type: (k : Int) -> Int -/
def game_wasm_iv32_guard_g16_moff_inline_ok (__xal_var_k : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_k) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_k (AVal.int 0)) then (aFxLe __xal_var_k (AVal.int 4096)) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))

@[simp] def game_wasm_iv32_guard_g16_moff_inline_ok_typed (__xal_var_k : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_k) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_k) <= (aFxWrap 4096)))) then 1 else 0)

/-- Alien type: (addr : Int) -> Int -/
def game_wasm_iv32_guard_g16_tlim8_guard_page (__xal_var_addr : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_addr) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_addr (AVal.int 4096)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_addr (AVal.int 1073741824))) then (AVal.int (-1)) else (aFxSub __xal_var_addr (AVal.int 4096)))))

@[simp] def game_wasm_iv32_guard_g16_tlim8_guard_page_typed (__xal_var_addr : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_addr) < (aFxWrap 4096))) || (decide ((aFxWrap __xal_var_addr) > (aFxWrap 1073741824)))) then (-1) else (aFxSubInt __xal_var_addr 4096))

/-- Alien type: (n : Int) -> Int -/
def game_wasm_iv32_guard_g16_diff_cases_valid (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_n (AVal.int 1000)) then (aFxLe __xal_var_n (AVal.int 20000)) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))

@[simp] def game_wasm_iv32_guard_g16_diff_cases_valid_typed (__xal_var_n : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_n) >= (aFxWrap 1000))) && (decide ((aFxWrap __xal_var_n) <= (aFxWrap 20000)))) then 1 else 0)

/-- Alien type: (mismatches : Int) -> Int -/
def game_wasm_iv32_guard_g16_diff_ulp_zero (__xal_var_mismatches : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_mismatches) (aRet61 (if aTruth (aFxEq __xal_var_mismatches (AVal.int 0)) then (AVal.int 1) else (AVal.int 0))))

def game_wasm_iv32_guard_g16_diff_ulp_zero_int (__xal_var_mismatches : Int) : Int :=
  (if (aFxWrap __xal_var_mismatches) = (aFxWrap 0) then 1 else 0)

@[simp] def game_wasm_iv32_guard_g16_diff_ulp_zero_typed (__xal_var_mismatches : Int) : Int :=
  (if _h : (aFxWrap __xal_var_mismatches) = (aFxWrap 0) then 1 else 0)

/-- Alien type: (k : Int) -> (s : Int) -> (r : Int) -> (nat : Int) -> (has_eh : Int) -> (nogc_callees : Int) -> Int -/
def game_wasm_frame_elision_guard_g17_frame_elide_ok_p (__xal_var_k : AVal) (__xal_var_s : AVal) (__xal_var_r : AVal) (__xal_var_nat : AVal) (__xal_var_has_45_eh : AVal) (__xal_var_nogc_45_callees : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_k) (aGuard (aIn61 __xal_var_s) (aGuard (aIn61 __xal_var_r) (aGuard (aIn61 __xal_var_nat) (aGuard (aIn61 __xal_var_has_45_eh) (aGuard (aIn61 __xal_var_nogc_45_callees) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_k (AVal.int 0)) then (if aTruth (aFxEq __xal_var_s (AVal.int 0)) then (if aTruth (aFxEq __xal_var_r (AVal.int 0)) then (if aTruth (aFxEq __xal_var_nat (AVal.int 0)) then (if aTruth (aFxEq __xal_var_has_45_eh (AVal.int 0)) then (aFxEq __xal_var_nogc_45_callees (AVal.int 1)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0)))))))))

@[simp] def game_wasm_frame_elision_guard_g17_frame_elide_ok_p_typed (__xal_var_k : Int) (__xal_var_s : Int) (__xal_var_r : Int) (__xal_var_nat : Int) (__xal_var_has_45_eh : Int) (__xal_var_nogc_45_callees : Int) : Int :=
  (if _h : ((((((decide ((aFxWrap __xal_var_k) = (aFxWrap 0))) && (decide ((aFxWrap __xal_var_s) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_r) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_nat) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_has_45_eh) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_nogc_45_callees) = (aFxWrap 1)))) then 1 else 0)

/-- Alien type: (w : Int) -> (h : Int) -> (cells_len : Int) -> Int -/
def game_wasm_frame_elision_guard_g17_bfs_grid_valid_p (__xal_var_w : AVal) (__xal_var_h : AVal) (__xal_var_cells_45_len : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_cells_45_len) (aRet61 (if aTruth (if aTruth (aFxGt __xal_var_w (AVal.int 0)) then (if aTruth (aFxGt __xal_var_h (AVal.int 0)) then (if aTruth (aFxLe (aFxMul __xal_var_w __xal_var_h) (AVal.int 4096)) then (aFxGe __xal_var_cells_45_len (aFxMul __xal_var_w __xal_var_h)) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))))

@[simp] def game_wasm_frame_elision_guard_g17_bfs_grid_valid_p_typed (__xal_var_w : Int) (__xal_var_h : Int) (__xal_var_cells_45_len : Int) : Int :=
  (if _h : ((((decide ((aFxWrap __xal_var_w) > (aFxWrap 0))) && (decide ((aFxWrap __xal_var_h) > (aFxWrap 0)))) && (decide ((aFxWrap (aFxMulInt __xal_var_w __xal_var_h)) <= (aFxWrap 4096)))) && (decide ((aFxWrap __xal_var_cells_45_len) >= (aFxWrap (aFxMulInt __xal_var_w __xal_var_h))))) then 1 else 0)

/-- Alien type: (w : Int) -> (h : Int) -> (x : Int) -> (y : Int) -> Int -/
def game_wasm_frame_elision_guard_g17_bfs_idx_ok_p (__xal_var_w : AVal) (__xal_var_h : AVal) (__xal_var_x : AVal) (__xal_var_y : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_x) (aGuard (aIn61 __xal_var_y) (aRet61 (if aTruth (if aTruth (aFxGt __xal_var_w (AVal.int 0)) then (if aTruth (aFxGt __xal_var_h (AVal.int 0)) then (if aTruth (aFxGe __xal_var_x (AVal.int 0)) then (if aTruth (aFxLt __xal_var_x __xal_var_w) then (if aTruth (aFxGe __xal_var_y (AVal.int 0)) then (aFxLt __xal_var_y __xal_var_h) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0)))))))

@[simp] def game_wasm_frame_elision_guard_g17_bfs_idx_ok_p_typed (__xal_var_w : Int) (__xal_var_h : Int) (__xal_var_x : Int) (__xal_var_y : Int) : Int :=
  (if _h : ((((((decide ((aFxWrap __xal_var_w) > (aFxWrap 0))) && (decide ((aFxWrap __xal_var_h) > (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_x) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_x) < (aFxWrap __xal_var_w)))) && (decide ((aFxWrap __xal_var_y) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_y) < (aFxWrap __xal_var_h)))) then 1 else 0)

/-- Alien type: (dx : Int) -> (dy : Int) -> Int -/
def game_wasm_frame_elision_guard_g17_bfs_step_cardinal_p (__xal_var_dx : AVal) (__xal_var_dy : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_dx) (aGuard (aIn61 __xal_var_dy) (aRet61 ((fun __xal_var_ax __xal_var_ay => (if aTruth (aFxEq (aFxAdd __xal_var_ax __xal_var_ay) (AVal.int 1)) then (AVal.int 1) else (AVal.int 0))) (if aTruth (aFxLt __xal_var_dx (AVal.int 0)) then (aFxSub (AVal.int 0) __xal_var_dx) else __xal_var_dx) (if aTruth (aFxLt __xal_var_dy (AVal.int 0)) then (aFxSub (AVal.int 0) __xal_var_dy) else __xal_var_dy)))))

def game_wasm_frame_elision_guard_g17_bfs_step_cardinal_p_int (__xal_var_dx : Int) (__xal_var_dy : Int) : Int :=
  ((fun __xal_var_ax __xal_var_ay => (if (aFxWrap (aFxAddInt __xal_var_ax __xal_var_ay)) = (aFxWrap 1) then 1 else 0)) (if (aFxWrap __xal_var_dx) < (aFxWrap 0) then (aFxSubInt 0 __xal_var_dx) else __xal_var_dx) (if (aFxWrap __xal_var_dy) < (aFxWrap 0) then (aFxSubInt 0 __xal_var_dy) else __xal_var_dy))

@[simp] def game_wasm_frame_elision_guard_g17_bfs_step_cardinal_p_typed (__xal_var_dx : Int) (__xal_var_dy : Int) : Int :=
  (let __xal_pb_0 := (if _h : (aFxWrap __xal_var_dx) < (aFxWrap 0) then (aFxSubInt 0 __xal_var_dx) else __xal_var_dx); (let __xal_pb_1 := (if _h : (aFxWrap __xal_var_dy) < (aFxWrap 0) then (aFxSubInt 0 __xal_var_dy) else __xal_var_dy); (let __xal_var_ax := __xal_pb_0; (let __xal_var_ay := __xal_pb_1; (if _h : (aFxWrap (aFxAddInt __xal_var_ax __xal_var_ay)) = (aFxWrap 1) then 1 else 0)))))

/-- Alien type: (gz_bytes : Int) -> Int -/
def game_wasm_frame_elision_guard_g17_wasm_size_ok_p (__xal_var_gz_45_bytes : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_gz_45_bytes) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_gz_45_bytes (AVal.int 1024)) then (aFxLe __xal_var_gz_45_bytes (AVal.int 65536)) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))

@[simp] def game_wasm_frame_elision_guard_g17_wasm_size_ok_p_typed (__xal_var_gz_45_bytes : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_gz_45_bytes) >= (aFxWrap 1024))) && (decide ((aFxWrap __xal_var_gz_45_bytes) <= (aFxWrap 65536)))) then 1 else 0)

/-- Alien type: (n : Int) -> Int -/
def game_android_jni_guard_g18_jni_agin_ok_p (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_n (AVal.int 64)) then (aFxLe __xal_var_n (AVal.int 128)) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))

@[simp] def game_android_jni_guard_g18_jni_agin_ok_p_typed (__xal_var_n : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_n) >= (aFxWrap 64))) && (decide ((aFxWrap __xal_var_n) <= (aFxWrap 128)))) then 1 else 0)

/-- Alien type: (n : Int) -> Int -/
def game_android_jni_guard_g18_jni_agov_ok_p (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aRet61 (if aTruth (let __xal_or := (aFxEq __xal_var_n (AVal.int 0)); if aTruth __xal_or then __xal_or else (if aTruth (aFxGe __xal_var_n (AVal.int 16)) then (aFxLe __xal_var_n (AVal.int 2320)) else AVal.nil)) then (AVal.int 1) else (AVal.int 0))))

@[simp] def game_android_jni_guard_g18_jni_agov_ok_p_typed (__xal_var_n : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_n) = (aFxWrap 0))) || ((decide ((aFxWrap __xal_var_n) >= (aFxWrap 16))) && (decide ((aFxWrap __xal_var_n) <= (aFxWrap 2320))))) then 1 else 0)

/-- Alien type: (need : Int) -> Int -/
def game_android_jni_guard_g18_jni_agdl_retry_ok_p (__xal_var_need : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_need) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_need (AVal.int 40)) then (aFxLe __xal_var_need (AVal.int 524288)) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))

@[simp] def game_android_jni_guard_g18_jni_agdl_retry_ok_p_typed (__xal_var_need : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_need) >= (aFxWrap 40))) && (decide ((aFxWrap __xal_var_need) <= (aFxWrap 524288)))) then 1 else 0)

/-- Alien type: (n : Int) -> Int -/
def game_android_jni_guard_g18_jni_pcm_len_ok_p (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_n (AVal.int 64)) then (aFxLe __xal_var_n (AVal.int 16384)) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))

@[simp] def game_android_jni_guard_g18_jni_pcm_len_ok_p_typed (__xal_var_n : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_n) >= (aFxWrap 64))) && (decide ((aFxWrap __xal_var_n) <= (aFxWrap 16384)))) then 1 else 0)

/-- Alien type: (sfx_id : Int) -> Int -/
def game_android_jni_guard_g18_jni_sfx_clamp (__xal_var_sfx_45_id : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_sfx_45_id) (aRet61 (if aTruth (aFxLt __xal_var_sfx_45_id (AVal.int 1)) then (AVal.int 0) else (if aTruth (aFxGt __xal_var_sfx_45_id (AVal.int 32)) then (AVal.int 32) else __xal_var_sfx_45_id))))

@[simp] def game_android_jni_guard_g18_jni_sfx_clamp_typed (__xal_var_sfx_45_id : Int) : Int :=
  (if _h : (aFxWrap __xal_var_sfx_45_id) < (aFxWrap 1) then 0 else (if _h : (aFxWrap __xal_var_sfx_45_id) > (aFxWrap 32) then 32 else __xal_var_sfx_45_id))

/-- Alien type: (sr : Int) -> Int -/
def game_android_jni_guard_g18_jni_sr_clamp (__xal_var_sr : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_sr) (aRet61 (if aTruth (aFxLt __xal_var_sr (AVal.int 8000)) then (AVal.int 44100) else (if aTruth (aFxGt __xal_var_sr (AVal.int 96000)) then (AVal.int 96000) else __xal_var_sr))))

@[simp] def game_android_jni_guard_g18_jni_sr_clamp_typed (__xal_var_sr : Int) : Int :=
  (if _h : (aFxWrap __xal_var_sr) < (aFxWrap 8000) then 44100 else (if _h : (aFxWrap __xal_var_sr) > (aFxWrap 96000) then 96000 else __xal_var_sr))

/-- Alien type: (iv : Int) -> (end_b : Int) -> Int -/
def game_wasm_f64x2_guard_g19_u32_no_wrap_p (__xal_var_iv : AVal) (__xal_var_end_45_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_iv) (aGuard (aIn61 __xal_var_end_45_b) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_iv (AVal.int 0)) then (if aTruth (aFxLe __xal_var_iv (AVal.int 2147483632)) then (if aTruth (aFxGe __xal_var_end_45_b (AVal.int 0)) then (aFxLe __xal_var_end_45_b (AVal.int 2147483632)) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0)))))

@[simp] def game_wasm_f64x2_guard_g19_u32_no_wrap_p_typed (__xal_var_iv : Int) (__xal_var_end_45_b : Int) : Int :=
  (if _h : ((((decide ((aFxWrap __xal_var_iv) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_iv) <= (aFxWrap 2147483632)))) && (decide ((aFxWrap __xal_var_end_45_b) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_end_45_b) <= (aFxWrap 2147483632)))) then 1 else 0)

/-- Alien type: (tiv : Int) -> (end_b : Int) -> Int -/
def game_wasm_f64x2_guard_g19_tlim_safe_p (__xal_var_tiv : AVal) (__xal_var_end_45_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_tiv) (aGuard (aIn61 __xal_var_end_45_b) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_tiv (AVal.int 0)) then (if aTruth (aFxLe (aFxAdd __xal_var_tiv (AVal.int 16)) __xal_var_end_45_b) then (aFxLe __xal_var_end_45_b (AVal.int 2147483632)) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0)))))

@[simp] def game_wasm_f64x2_guard_g19_tlim_safe_p_typed (__xal_var_tiv : Int) (__xal_var_end_45_b : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_tiv) >= (aFxWrap 0))) && (decide ((aFxWrap (aFxAddInt __xal_var_tiv 16)) <= (aFxWrap __xal_var_end_45_b)))) && (decide ((aFxWrap __xal_var_end_45_b) <= (aFxWrap 2147483632)))) then 1 else 0)

/-- Alien type: (tiv : Int) -> (m : Int) -> Int -/
def game_wasm_f64x2_guard_g19_bitmask_hit_offset (__xal_var_tiv : AVal) (__xal_var_m : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_tiv) (aGuard (aIn61 __xal_var_m) (aRet61 (if aTruth (aFxEq (aFxMod __xal_var_m (AVal.int 2)) (AVal.int 1)) then __xal_var_tiv else (aFxAdd __xal_var_tiv (AVal.int 8))))))

def game_wasm_f64x2_guard_g19_bitmask_hit_offset_int (__xal_var_tiv : Int) (__xal_var_m : Int) : Int :=
  (if (aFxWrap (aFxModInt __xal_var_m 2)) = (aFxWrap 1) then __xal_var_tiv else (aFxAddInt __xal_var_tiv 8))

@[simp] def game_wasm_f64x2_guard_g19_bitmask_hit_offset_typed (__xal_var_tiv : Int) (__xal_var_m : Int) : Int :=
  (if _h : (aFxWrap (aFxModInt __xal_var_m 2)) = (aFxWrap 1) then __xal_var_tiv else (aFxAddInt __xal_var_tiv 8))

/-- Alien type: (tiv : Int) -> (end_b : Int) -> (vlen : Int) -> Int -/
def game_wasm_f64x2_guard_g19_lane_pair_in_bounds_p (__xal_var_tiv : AVal) (__xal_var_end_45_b : AVal) (__xal_var_vlen : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_tiv) (aGuard (aIn61 __xal_var_end_45_b) (aGuard (aIn61 __xal_var_vlen) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_tiv (AVal.int 0)) then (if aTruth (aFxEq (aFxMod __xal_var_tiv (AVal.int 8)) (AVal.int 0)) then (if aTruth (aFxEq (aFxMod __xal_var_end_45_b (AVal.int 8)) (AVal.int 0)) then (if aTruth (aFxLe (aFxAdd __xal_var_tiv (AVal.int 16)) __xal_var_end_45_b) then (aFxLe __xal_var_end_45_b (aFxMul __xal_var_vlen (AVal.int 8))) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))))

@[simp] def game_wasm_f64x2_guard_g19_lane_pair_in_bounds_p_typed (__xal_var_tiv : Int) (__xal_var_end_45_b : Int) (__xal_var_vlen : Int) : Int :=
  (if _h : (((((decide ((aFxWrap __xal_var_tiv) >= (aFxWrap 0))) && (decide ((aFxWrap (aFxModInt __xal_var_tiv 8)) = (aFxWrap 0)))) && (decide ((aFxWrap (aFxModInt __xal_var_end_45_b 8)) = (aFxWrap 0)))) && (decide ((aFxWrap (aFxAddInt __xal_var_tiv 16)) <= (aFxWrap __xal_var_end_45_b)))) && (decide ((aFxWrap __xal_var_end_45_b) <= (aFxWrap (aFxMulInt __xal_var_vlen 8))))) then 1 else 0)

/-- Alien type: (tiv : Int) -> (end_b : Int) -> Int -/
def game_wasm_f64x2_guard_g19_tail_at_most_one_p (__xal_var_tiv : AVal) (__xal_var_end_45_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_tiv) (aGuard (aIn61 __xal_var_end_45_b) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_tiv (AVal.int 0)) then (if aTruth (aFxEq (aFxMod __xal_var_tiv (AVal.int 8)) (AVal.int 0)) then (if aTruth (aFxEq (aFxMod __xal_var_end_45_b (AVal.int 8)) (AVal.int 0)) then (if aTruth (aFxLe __xal_var_tiv __xal_var_end_45_b) then (aFxLt __xal_var_end_45_b (aFxAdd __xal_var_tiv (AVal.int 16))) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0)))))

@[simp] def game_wasm_f64x2_guard_g19_tail_at_most_one_p_typed (__xal_var_tiv : Int) (__xal_var_end_45_b : Int) : Int :=
  (if _h : (((((decide ((aFxWrap __xal_var_tiv) >= (aFxWrap 0))) && (decide ((aFxWrap (aFxModInt __xal_var_tiv 8)) = (aFxWrap 0)))) && (decide ((aFxWrap (aFxModInt __xal_var_end_45_b 8)) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_tiv) <= (aFxWrap __xal_var_end_45_b)))) && (decide ((aFxWrap __xal_var_end_45_b) < (aFxWrap (aFxAddInt __xal_var_tiv 16))))) then 1 else 0)

/-- Alien type: (writes : Int) -> (allocs : Int) -> (calls : Int) -> (handlers : Int) -> Int -/
def game_ptw_ipa_guard_g20_ro_callee_preserves_pwf_p (__xal_var_writes : AVal) (__xal_var_allocs : AVal) (__xal_var_calls : AVal) (__xal_var_handlers : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_writes) (aGuard (aIn61 __xal_var_allocs) (aGuard (aIn61 __xal_var_calls) (aGuard (aIn61 __xal_var_handlers) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_writes (AVal.int 0)) then (if aTruth (aFxEq __xal_var_allocs (AVal.int 0)) then (if aTruth (aFxEq __xal_var_calls (AVal.int 0)) then (aFxEq __xal_var_handlers (AVal.int 0)) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0)))))))

@[simp] def game_ptw_ipa_guard_g20_ro_callee_preserves_pwf_p_typed (__xal_var_writes : Int) (__xal_var_allocs : Int) (__xal_var_calls : Int) (__xal_var_handlers : Int) : Int :=
  (if _h : ((((decide ((aFxWrap __xal_var_writes) = (aFxWrap 0))) && (decide ((aFxWrap __xal_var_allocs) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_calls) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_handlers) = (aFxWrap 0)))) then 1 else 0)

/-- Alien type: (sb : Int) -> (t0 : Int) -> (s0 : Int) -> (w0 : Int) -> (t1 : Int) -> (s1 : Int) -> (w1 : Int) -> (sub : Int) -> Int -/
def game_ptw_ipa_guard_g20_ptw_two_param_ok_p (__xal_var_sb : AVal) (__xal_var_t0 : AVal) (__xal_var_s0 : AVal) (__xal_var_w0 : AVal) (__xal_var_t1 : AVal) (__xal_var_s1 : AVal) (__xal_var_w1 : AVal) (__xal_var_sub : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_sb) (aGuard (aIn61 __xal_var_t0) (aGuard (aIn61 __xal_var_s0) (aGuard (aIn61 __xal_var_w0) (aGuard (aIn61 __xal_var_t1) (aGuard (aIn61 __xal_var_s1) (aGuard (aIn61 __xal_var_w1) (aGuard (aIn61 __xal_var_sub) (aRet61 (if aTruth (if aTruth (aNot (aFxEq __xal_var_sb (AVal.int 2))) then (if aTruth (aFxEq __xal_var_t0 (AVal.int 5)) then (if aTruth (aFxEq __xal_var_s0 __xal_var_sub) then (if aTruth (aNot (aFxEq __xal_var_w0 (AVal.int 0))) then (if aTruth (aFxEq __xal_var_t1 (AVal.int 5)) then (if aTruth (aFxEq __xal_var_s1 __xal_var_sub) then (aNot (aFxEq __xal_var_w1 (AVal.int 0))) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0)))))))))))

@[simp] def game_ptw_ipa_guard_g20_ptw_two_param_ok_p_typed (__xal_var_sb : Int) (__xal_var_t0 : Int) (__xal_var_s0 : Int) (__xal_var_w0 : Int) (__xal_var_t1 : Int) (__xal_var_s1 : Int) (__xal_var_w1 : Int) (__xal_var_sub : Int) : Int :=
  (if _h : (((((((!(decide ((aFxWrap __xal_var_sb) = (aFxWrap 2)))) && (decide ((aFxWrap __xal_var_t0) = (aFxWrap 5)))) && (decide ((aFxWrap __xal_var_s0) = (aFxWrap __xal_var_sub)))) && (!(decide ((aFxWrap __xal_var_w0) = (aFxWrap 0))))) && (decide ((aFxWrap __xal_var_t1) = (aFxWrap 5)))) && (decide ((aFxWrap __xal_var_s1) = (aFxWrap __xal_var_sub)))) && (!(decide ((aFxWrap __xal_var_w1) = (aFxWrap 0))))) then 1 else 0)

/-- Alien type: (in_cands : Int) -> (callee_rk : Int) -> Int -/
def game_ptw_ipa_guard_g20_ptw_ext_tailcall_retk (__xal_var_in_45_cands : AVal) (__xal_var_callee_45_rk : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_in_45_cands) (aGuard (aIn61 __xal_var_callee_45_rk) (aRet61 (if aTruth (aFxEq __xal_var_in_45_cands (AVal.int 1)) then __xal_var_callee_45_rk else (AVal.int 0)))))

def game_ptw_ipa_guard_g20_ptw_ext_tailcall_retk_int (__xal_var_in_45_cands : Int) (__xal_var_callee_45_rk : Int) : Int :=
  (if (aFxWrap __xal_var_in_45_cands) = (aFxWrap 1) then __xal_var_callee_45_rk else 0)

@[simp] def game_ptw_ipa_guard_g20_ptw_ext_tailcall_retk_typed (__xal_var_in_45_cands : Int) (__xal_var_callee_45_rk : Int) : Int :=
  (if _h : (aFxWrap __xal_var_in_45_cands) = (aFxWrap 1) then __xal_var_callee_45_rk else 0)

/-- Alien type: (lpres : Int) -> (arg_len : Int) -> (ret_len : Int) -> Int -/
def game_ptw_ipa_guard_g20_lpres_len_ok_p (__xal_var_lpres : AVal) (__xal_var_arg_45_len : AVal) (__xal_var_ret_45_len : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_lpres) (aGuard (aIn61 __xal_var_arg_45_len) (aGuard (aIn61 __xal_var_ret_45_len) (aRet61 (if aTruth (if aTruth (aFxEq __xal_var_lpres (AVal.int 1)) then (if aTruth (aFxGe __xal_var_arg_45_len (AVal.int 0)) then (aFxEq __xal_var_ret_45_len __xal_var_arg_45_len) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))))

@[simp] def game_ptw_ipa_guard_g20_lpres_len_ok_p_typed (__xal_var_lpres : Int) (__xal_var_arg_45_len : Int) (__xal_var_ret_45_len : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_lpres) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_arg_45_len) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_ret_45_len) = (aFxWrap __xal_var_arg_45_len)))) then 1 else 0)

/-- Alien type: (hi : Int) -> Int -/
def game_ptw_ipa_guard_g20_widen_hi_thresh (__xal_var_hi : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hi) (aRet61 (if aTruth (aFxLe __xal_var_hi (AVal.int 1048576)) then (AVal.int 1048576) else (AVal.int (-1)))))

def game_ptw_ipa_guard_g20_widen_hi_thresh_int (__xal_var_hi : Int) : Int :=
  (if (aFxWrap __xal_var_hi) <= (aFxWrap 1048576) then 1048576 else (-1))

@[simp] def game_ptw_ipa_guard_g20_widen_hi_thresh_typed (__xal_var_hi : Int) : Int :=
  (if _h : (aFxWrap __xal_var_hi) <= (aFxWrap 1048576) then 1048576 else (-1))

end GameExtracted
