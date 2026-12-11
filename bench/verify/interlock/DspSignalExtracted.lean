-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace DspSignalExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

/-- Alien type: (prev : Int) -> (cur : Int) -> Int -/
def dsp_ema_step (__xal_var_prev : AVal) (__xal_var_cur : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_prev) (aGuard (aIn61 __xal_var_cur) (aRet61 (aFxShr (aFxAdd (aFxMul __xal_var_prev (AVal.int 7)) __xal_var_cur) (AVal.int 3)))))

def dsp_ema_step_int (__xal_var_prev : Int) (__xal_var_cur : Int) : Int :=
  (aFxShrInt (aFxAddInt (aFxMulInt __xal_var_prev 7) __xal_var_cur) 3)

@[simp] def dsp_ema_step_typed (__xal_var_prev : Int) (__xal_var_cur : Int) : Int :=
  (aFxShrInt (aFxAddInt (aFxMulInt __xal_var_prev 7) __xal_var_cur) 3)

/-- Alien type: (v : Int) -> (lo : Int) -> (hi : Int) -> Int -/
def dsp_clamp (__xal_var_v : AVal) (__xal_var_lo : AVal) (__xal_var_hi : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_v) (aGuard (aIn61 __xal_var_lo) (aGuard (aIn61 __xal_var_hi) (aRet61 (if aTruth (aFxLt __xal_var_v __xal_var_lo) then __xal_var_lo else (if aTruth (aFxGt __xal_var_v __xal_var_hi) then __xal_var_hi else __xal_var_v))))))

@[simp] def dsp_clamp_typed (__xal_var_v : Int) (__xal_var_lo : Int) (__xal_var_hi : Int) : Int :=
  (if _h : (aFxWrap __xal_var_v) < (aFxWrap __xal_var_lo) then __xal_var_lo else (if _h : (aFxWrap __xal_var_v) > (aFxWrap __xal_var_hi) then __xal_var_hi else __xal_var_v))

end DspSignalExtracted
