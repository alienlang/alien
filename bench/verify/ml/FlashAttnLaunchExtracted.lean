-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace FlashAttnLaunchExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

/-- Alien type: (dt : AVal) -> Bool -/
def ml_cuda_flash_attn_plan_fa_dt_ok_p (__xal_var_dt : AVal) : AVal :=
  (aGuardTy (aIsSym __xal_var_dt) __xal_var_dt (let __xal_or := (aEq __xal_var_dt (AVal.sym "f32")); if aTruth __xal_or then __xal_or else (let __xal_or := (aEq __xal_var_dt (AVal.sym "bf16")); if aTruth __xal_or then __xal_or else (aEq __xal_var_dt (AVal.sym "f16")))))

@[simp] def ml_cuda_flash_attn_plan_fa_dt_ok_p_typed (__xal_var_dt : AVal) : Bool :=
  (((decide (__xal_var_dt = (AVal.sym "f32"))) || (decide (__xal_var_dt = (AVal.sym "bf16")))) || (decide (__xal_var_dt = (AVal.sym "f16"))))

/-- Alien type: (dt : AVal) -> (s : Int) -> (d : Int) -> Bool -/
def ml_cuda_flash_attn_plan_fa_shape_ok_p (__xal_var_dt : AVal) (__xal_var_s : AVal) (__xal_var_d : AVal) : AVal :=
  (aGuardTy (aIsSym __xal_var_dt) __xal_var_dt (aGuard (aIn61 __xal_var_s) (aGuard (aIn61 __xal_var_d) (if aTruth (ml_cuda_flash_attn_plan_fa_dt_ok_p __xal_var_dt) then (if aTruth (aFxGe __xal_var_s (AVal.int 1)) then (if aTruth (aFxLe __xal_var_s (AVal.int 64)) then (if aTruth (aFxGe __xal_var_d (AVal.int 32)) then (if aTruth (aFxLe __xal_var_d (AVal.int 256)) then (aFxEq (AVal.int 0) (aFxMod __xal_var_d (if aTruth (aEq __xal_var_dt (AVal.sym "f32")) then (AVal.int 64) else (AVal.int 32)))) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))

/-- Alien type: (rows : Int) -> (ld : Int) -> (cols : Int) -> Bool -/
def ml_cuda_flash_attn_plan_fa_index_ok_p (__xal_var_rows : AVal) (__xal_var_ld : AVal) (__xal_var_cols : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_rows) (aGuard (aIn61 __xal_var_ld) (aGuard (aIn61 __xal_var_cols) (if aTruth (aFxGe __xal_var_rows (AVal.int 0)) then (if aTruth (aFxGe __xal_var_ld (AVal.int 0)) then (if aTruth (aFxGe __xal_var_cols (AVal.int 0)) then (if aTruth (aFxLt __xal_var_rows (AVal.int 4294967296)) then (if aTruth (aFxLt __xal_var_ld (AVal.int 4294967296)) then (if aTruth (aFxLt __xal_var_cols (AVal.int 4294967296)) then (let __xal_or := (aFxEq __xal_var_ld (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxLe __xal_var_rows (aFxDiv (aFxSub (AVal.int 4294967295) __xal_var_cols) __xal_var_ld))) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))

/-- Alien type: (s : Int) -> Int -/
def ml_cuda_flash_attn_plan_fa_sp (__xal_var_s : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_s) (aRet61 (aFxMul (AVal.int 16) (aFxDiv (aFxAdd __xal_var_s (AVal.int 15)) (AVal.int 16)))))

def ml_cuda_flash_attn_plan_fa_sp_int (__xal_var_s : Int) : Int :=
  (aFxMulInt 16 (aFxDivInt (aFxAddInt __xal_var_s 15) 16))

@[simp] def ml_cuda_flash_attn_plan_fa_sp_typed (__xal_var_s : Int) : Int :=
  (aFxMulInt 16 (aFxDivInt (aFxAddInt __xal_var_s 15) 16))

/-- Alien type: (dt : AVal) -> (s : Int) -> Int -/
def ml_cuda_flash_attn_plan_fa_threads (__xal_var_dt : AVal) (__xal_var_s : AVal) : AVal :=
  (aGuardTy (aIsSym __xal_var_dt) __xal_var_dt (aGuard (aIn61 __xal_var_s) (aRet61 (if aTruth (aEq __xal_var_dt (AVal.sym "f32")) then (AVal.int 256) else (aFxMul (AVal.int 2) (ml_cuda_flash_attn_plan_fa_sp __xal_var_s))))))

@[simp] def ml_cuda_flash_attn_plan_fa_threads_typed (__xal_var_dt : AVal) (__xal_var_s : Int) : Int :=
  (if _h : __xal_var_dt = (AVal.sym "f32") then 256 else (aFxMulInt 2 (ml_cuda_flash_attn_plan_fa_sp_typed __xal_var_s)))

/-- Alien type: (d : Int) -> (bwd : Bool) -> Int -/
def ml_cuda_flash_attn_plan_dc16 (__xal_var_d : AVal) (__xal_var_bwd : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_d) (aRet61 (if aTruth (let __xal_or := __xal_var_bwd; if aTruth __xal_or then __xal_or else (aNot (aFxEq (AVal.int 0) (aFxMod __xal_var_d (AVal.int 64))))) then (AVal.int 32) else (AVal.int 64))))

@[simp] def ml_cuda_flash_attn_plan_dc16_typed (__xal_var_d : Int) (__xal_var_bwd : Bool) : Int :=
  (if _h : (__xal_var_bwd || (!(decide ((aFxWrap 0) = (aFxWrap (aFxModInt __xal_var_d 64)))))) then 32 else 64)

/-- Alien type: (sp : Int) -> (d : Int) -> (pooled : Bool) -> Int -/
def ml_cuda_flash_attn_plan_fa16_bwd_maxreg (__xal_var_sp : AVal) (__xal_var_d : AVal) (__xal_var_pooled : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_sp) (aGuard (aIn61 __xal_var_d) (aRet61 (if aTruth (if aTruth __xal_var_pooled then (aFxGe __xal_var_sp (AVal.int 48)) else AVal.nil) then (AVal.int 136) else (if aTruth (if aTruth (aNot __xal_var_pooled) then (if aTruth (aFxEq __xal_var_sp (AVal.int 32)) then (aFxEq __xal_var_d (AVal.int 128)) else AVal.nil) else AVal.nil) then (AVal.int 112) else (AVal.int 0))))))

@[simp] def ml_cuda_flash_attn_plan_fa16_bwd_maxreg_typed (__xal_var_sp : Int) (__xal_var_d : Int) (__xal_var_pooled : Bool) : Int :=
  (if _h : (__xal_var_pooled && (decide ((aFxWrap __xal_var_sp) >= (aFxWrap 48)))) then 136 else (if _h : (((!__xal_var_pooled) && (decide ((aFxWrap __xal_var_sp) = (aFxWrap 32)))) && (decide ((aFxWrap __xal_var_d) = (aFxWrap 128)))) then 112 else 0))

/-- Alien type: (s : Int) -> (rm : Int) -> (pooled : Bool) -> (bias : Bool) -> Int -/
def ml_cuda_flash_attn_plan_fa32_bwd_maxreg (__xal_var_s : AVal) (__xal_var_rm : AVal) (__xal_var_pooled : AVal) (__xal_var_bias : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_s) (aGuard (aIn61 __xal_var_rm) (aRet61 (if aTruth (aFxEq __xal_var_s (AVal.int 64)) then (if aTruth __xal_var_pooled then (AVal.int 128) else (AVal.int 168)) else (if aTruth (if aTruth __xal_var_pooled then (if aTruth __xal_var_bias then (aFxEq __xal_var_rm (AVal.int 1)) else AVal.nil) else AVal.nil) then (AVal.int 64) else (if aTruth (if aTruth (aNot __xal_var_pooled) then (if aTruth __xal_var_bias then (aFxEq __xal_var_rm (AVal.int 2)) else AVal.nil) else AVal.nil) then (AVal.int 80) else (if aTruth (if aTruth __xal_var_pooled then (if aTruth __xal_var_bias then (aFxEq __xal_var_rm (AVal.int 3)) else AVal.nil) else AVal.nil) then (AVal.int 96) else (AVal.int 0))))))))

@[simp] def ml_cuda_flash_attn_plan_fa32_bwd_maxreg_typed (__xal_var_s : Int) (__xal_var_rm : Int) (__xal_var_pooled : Bool) (__xal_var_bias : Bool) : Int :=
  (if _h : (aFxWrap __xal_var_s) = (aFxWrap 64) then (if _h : __xal_var_pooled then 128 else 168) else (if _h : ((__xal_var_pooled && __xal_var_bias) && (decide ((aFxWrap __xal_var_rm) = (aFxWrap 1)))) then 64 else (if _h : (((!__xal_var_pooled) && __xal_var_bias) && (decide ((aFxWrap __xal_var_rm) = (aFxWrap 2)))) then 80 else (if _h : ((__xal_var_pooled && __xal_var_bias) && (decide ((aFxWrap __xal_var_rm) = (aFxWrap 3)))) then 96 else 0))))

/-- Alien type: Int -/
def ml_cuda_flash_attn_plan_ln_bwd_nb : AVal :=
  (aRet61 (AVal.int 8))

def ml_cuda_flash_attn_plan_ln_bwd_nb_int : Int :=
  8

@[simp] def ml_cuda_flash_attn_plan_ln_bwd_nb_typed : Int :=
  8

/-- Alien type: (n : Int) -> Int -/
def ml_plan_pattern_fuse_grid_of (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aRet61 (let __xal_var_g := (aFxDiv (aFxAdd __xal_var_n (AVal.int 255)) (AVal.int 256)); (if aTruth (aFxLt __xal_var_g (AVal.int 1)) then (AVal.int 1) else (if aTruth (aFxGt __xal_var_g (AVal.int 4096)) then (AVal.int 4096) else __xal_var_g)))))

@[simp] def ml_plan_pattern_fuse_grid_of_typed (__xal_var_n : Int) : Int :=
  (let __xal_var_g := (aFxDivInt (aFxAddInt __xal_var_n 255) 256); (if _h : (aFxWrap __xal_var_g) < (aFxWrap 1) then 1 else (if _h : (aFxWrap __xal_var_g) > (aFxWrap 4096) then 4096 else __xal_var_g)))

namespace AlienNative

-- [alien-lean --typed] omitted FlashAttnLaunchExtracted.AlienNative.ml_cuda_flash_attn_plan_fa_dt_ok_p: unsupported parameter or return type
-- [alien-lean --typed] omitted FlashAttnLaunchExtracted.AlienNative.ml_cuda_flash_attn_plan_fa_shape_ok_p: unsupported parameter or return type
def ml_cuda_flash_attn_plan_fa_index_ok_p (__xal_var_rows : _root_.Int64) (__xal_var_ld : _root_.Int64) (__xal_var_cols : _root_.Int64) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_rows) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_ld) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_cols) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_rows) ((_root_.Int64.ofInt ((4294967296 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_ld) ((_root_.Int64.ofInt ((4294967296 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_cols) ((_root_.Int64.ofInt ((4294967296 : _root_.Int)))))) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_ld) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) || ((_root_.AlienTypedPrelude.aFx61Le (__xal_var_rows) ((_root_.AlienTypedPrelude.aFx61Div ((_root_.AlienTypedPrelude.aFx61Sub ((_root_.Int64.ofInt ((4294967295 : _root_.Int)))) (__xal_var_cols))) (__xal_var_ld))))))))))))))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_flash_attn_plan_fa_index_ok_p outside total auto-bridge fragment]

def ml_cuda_flash_attn_plan_fa_sp (__xal_var_s : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61Mul ((_root_.Int64.ofInt ((16 : _root_.Int)))) ((_root_.AlienTypedPrelude.aFx61Div ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_s) ((_root_.Int64.ofInt ((15 : _root_.Int)))))) ((_root_.Int64.ofInt ((16 : _root_.Int)))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_flash_attn_plan_fa_sp outside total auto-bridge fragment]

-- [alien-lean --typed] omitted FlashAttnLaunchExtracted.AlienNative.ml_cuda_flash_attn_plan_fa_threads: unsupported parameter or return type
def ml_cuda_flash_attn_plan_dc16 (__xal_var_d : _root_.Int64) (__xal_var_bwd : _root_.Bool) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if (((__xal_var_bwd) || ((!(_root_.AlienTypedPrelude.aFx61Eq ((_root_.Int64.ofInt ((0 : _root_.Int)))) ((_root_.AlienTypedPrelude.aFx61Mod (__xal_var_d) ((_root_.Int64.ofInt ((64 : _root_.Int))))))))))) then ((32 : _root_.Int)) else ((64 : _root_.Int)))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_flash_attn_plan_dc16 outside total auto-bridge fragment]

def ml_cuda_flash_attn_plan_fa16_bwd_maxreg (__xal_var_sp : _root_.Int64) (__xal_var_d : _root_.Int64) (__xal_var_pooled : _root_.Bool) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if (((__xal_var_pooled) && ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_sp) ((_root_.Int64.ofInt ((48 : _root_.Int)))))))) then ((136 : _root_.Int)) else ((if ((((!__xal_var_pooled)) && ((((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_sp) ((_root_.Int64.ofInt ((32 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_d) ((_root_.Int64.ofInt ((128 : _root_.Int)))))))))) then ((112 : _root_.Int)) else ((0 : _root_.Int)))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_flash_attn_plan_fa16_bwd_maxreg outside total auto-bridge fragment]

def ml_cuda_flash_attn_plan_fa32_bwd_maxreg (__xal_var_s : _root_.Int64) (__xal_var_rm : _root_.Int64) (__xal_var_pooled : _root_.Bool) (__xal_var_bias : _root_.Bool) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_s) ((_root_.Int64.ofInt ((64 : _root_.Int)))))) then ((if (__xal_var_pooled) then ((128 : _root_.Int)) else ((168 : _root_.Int)))) else ((if (((__xal_var_pooled) && (((__xal_var_bias) && ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_rm) ((_root_.Int64.ofInt ((1 : _root_.Int)))))))))) then ((64 : _root_.Int)) else ((if ((((!__xal_var_pooled)) && (((__xal_var_bias) && ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_rm) ((_root_.Int64.ofInt ((2 : _root_.Int)))))))))) then ((80 : _root_.Int)) else ((if (((__xal_var_pooled) && (((__xal_var_bias) && ((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_rm) ((_root_.Int64.ofInt ((3 : _root_.Int)))))))))) then ((96 : _root_.Int)) else ((0 : _root_.Int)))))))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_flash_attn_plan_fa32_bwd_maxreg outside total auto-bridge fragment]

def ml_cuda_flash_attn_plan_ln_bwd_nb : _root_.Int64 :=
  (_root_.Int64.ofInt ((8 : _root_.Int)))

theorem ml_cuda_flash_attn_plan_ln_bwd_nb_aval_bridge :
    _root_.FlashAttnLaunchExtracted.ml_cuda_flash_attn_plan_ln_bwd_nb = _root_.AlienTypedPrelude.aOfI64 (ml_cuda_flash_attn_plan_ln_bwd_nb) := by
  have __xal_he0 : (_root_.Int64.ofInt 8).toInt = 8 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl0 : _root_.AlienPrelude.AVal.int 8 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 8) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he0]
  have __xal_hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 8) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals try simp only [_root_.FlashAttnLaunchExtracted.ml_cuda_flash_attn_plan_ln_bwd_nb, ml_cuda_flash_attn_plan_ln_bwd_nb, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.alien_aBool_or_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_false, _root_.AlienTypedPrelude.aBool_true, _root_.AlienTypedPrelude.aOfBool_false, _root_.AlienTypedPrelude.aOfBool_true, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r]
  all_goals try simp only [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.FlashAttnLaunchExtracted.ml_cuda_flash_attn_plan_ln_bwd_nb, ml_cuda_flash_attn_plan_ln_bwd_nb, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.alien_aBool_or_ite, _root_.AlienTypedPrelude.aBool_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self]
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)

def ml_plan_pattern_fuse_grid_of (__xal_var_n : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((let __xal_var_g := (_root_.AlienTypedPrelude.aFx61Div ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_n) ((_root_.Int64.ofInt ((255 : _root_.Int)))))) ((_root_.Int64.ofInt ((256 : _root_.Int))))); (if ((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_g) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) then ((1 : _root_.Int)) else ((if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_g) ((_root_.Int64.ofInt ((4096 : _root_.Int)))))) then ((4096 : _root_.Int)) else ((__xal_var_g).toInt)))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_plan_pattern_fuse_grid_of outside total auto-bridge fragment]

end AlienNative

end FlashAttnLaunchExtracted
