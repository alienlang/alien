-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace PowerBudgetExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

/-- Alien type: (v : Int) -> (lo : Int) -> (hi : Int) -> Int -/
def power_clamp (__xal_var_v : AVal) (__xal_var_lo : AVal) (__xal_var_hi : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_v) (aGuard (aIn61 __xal_var_lo) (aGuard (aIn61 __xal_var_hi) (aRet61 (if aTruth (aFxLt __xal_var_v __xal_var_lo) then __xal_var_lo else (if aTruth (aFxGt __xal_var_v __xal_var_hi) then __xal_var_hi else __xal_var_v))))))

@[simp] def power_clamp_typed (__xal_var_v : Int) (__xal_var_lo : Int) (__xal_var_hi : Int) : Int :=
  (if _h : (aFxWrap __xal_var_v) < (aFxWrap __xal_var_lo) then __xal_var_lo else (if _h : (aFxWrap __xal_var_v) > (aFxWrap __xal_var_hi) then __xal_var_hi else __xal_var_v))

/-- Alien type: (prev_mw : Int) -> (cur_mw : Int) -> Int -/
def power_ewma_step (__xal_var_prev_45_mw : AVal) (__xal_var_cur_45_mw : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_prev_45_mw) (aGuard (aIn61 __xal_var_cur_45_mw) (aRet61 (let __xal_var_p := (power_clamp __xal_var_prev_45_mw (AVal.int 0) (AVal.int 10000)); (let __xal_var_c := (power_clamp __xal_var_cur_45_mw (AVal.int 0) (AVal.int 10000)); (aFxShr (aFxAdd (aFxMul __xal_var_p (AVal.int 7)) __xal_var_c) (AVal.int 3)))))))

@[simp] def power_ewma_step_typed (__xal_var_prev_45_mw : Int) (__xal_var_cur_45_mw : Int) : Int :=
  (let __xal_var_p := (power_clamp_typed __xal_var_prev_45_mw 0 10000); (let __xal_var_c := (power_clamp_typed __xal_var_cur_45_mw 0 10000); (aFxShrInt (aFxAddInt (aFxMulInt __xal_var_p 7) __xal_var_c) 3)))

/-- Alien type: (temp_c : Int) -> (peak_mw : Int) -> Int -/
def power_duty_limit (__xal_var_temp_45_c : AVal) (__xal_var_peak_45_mw : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_temp_45_c) (aGuard (aIn61 __xal_var_peak_45_mw) (aRet61 (let __xal_var_t_45_duty := (if aTruth (aFxGe __xal_var_temp_45_c (AVal.int 85)) then (AVal.int 0) else (if aTruth (aFxLe __xal_var_temp_45_c (AVal.int 55)) then (AVal.int 1000) else (aFxMul (aFxSub (AVal.int 85) __xal_var_temp_45_c) (AVal.int 33)))); (let __xal_var_p_45_duty := (if aTruth (aFxGe __xal_var_peak_45_mw (AVal.int 3000)) then (AVal.int 0) else (if aTruth (aFxLe __xal_var_peak_45_mw (AVal.int 1000)) then (AVal.int 1000) else (aFxShr (aFxSub (AVal.int 3000) __xal_var_peak_45_mw) (AVal.int 1)))); (if aTruth (aFxLt __xal_var_t_45_duty __xal_var_p_45_duty) then __xal_var_t_45_duty else __xal_var_p_45_duty))))))

/-- Alien type: (used_mw : Int) -> (req_mw : Int) -> (cap_mw : Int) -> Int -/
def power_budget_admit (__xal_var_used_45_mw : AVal) (__xal_var_req_45_mw : AVal) (__xal_var_cap_45_mw : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_used_45_mw) (aGuard (aIn61 __xal_var_req_45_mw) (aGuard (aIn61 __xal_var_cap_45_mw) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_used_45_mw (AVal.int 0)) then (if aTruth (aFxGe __xal_var_req_45_mw (AVal.int 0)) then (if aTruth (aFxGe __xal_var_cap_45_mw (AVal.int 0)) then (if aTruth (aFxLe __xal_var_used_45_mw __xal_var_cap_45_mw) then (aFxLe __xal_var_req_45_mw (aFxSub __xal_var_cap_45_mw __xal_var_used_45_mw)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 1) else (AVal.int 0))))))

@[simp] def power_budget_admit_typed (__xal_var_used_45_mw : Int) (__xal_var_req_45_mw : Int) (__xal_var_cap_45_mw : Int) : Int :=
  (if _h : (((((decide ((aFxWrap __xal_var_used_45_mw) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_req_45_mw) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_cap_45_mw) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_used_45_mw) <= (aFxWrap __xal_var_cap_45_mw)))) && (decide ((aFxWrap __xal_var_req_45_mw) <= (aFxWrap (aFxSubInt __xal_var_cap_45_mw __xal_var_used_45_mw))))) then 1 else 0)

end PowerBudgetExtracted
