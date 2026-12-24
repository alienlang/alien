-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace DcnLaunchExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

/-- Alien type: (a : Int) -> (b : Int) -> Int -/
def ml_cuda_attn_util_ceil_div (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aRet61 (aFxDiv (aFxAdd __xal_var_a (aFxSub __xal_var_b (AVal.int 1))) __xal_var_b))))

/-- Alien type: (a : Int) -> (b : Int) -> Bool -/
def ml_cuda_attn_util_dcn_index_ok_p (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (if aTruth (aFxGt __xal_var_a (AVal.int 0)) then (if aTruth (aFxGt __xal_var_b (AVal.int 0)) then (if aTruth (aFxLe __xal_var_a (AVal.int 1073741823)) then (if aTruth (aFxLe __xal_var_b (AVal.int 1073741823)) then (aFxLe __xal_var_a (aFxDiv (AVal.int 1073741823) __xal_var_b)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))

/-- Alien type: (m : Int) -> (n : Int) -> (k : Int) -> Bool -/
def ml_cuda_dcn_tc_gemm_dcn_tc_fast_p (__xal_var_m : AVal) (__xal_var_n : AVal) (__xal_var_k : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_m) (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_k) (if aTruth (aFxGt __xal_var_m (AVal.int 0)) then (if aTruth (aFxGt __xal_var_n (AVal.int 0)) then (if aTruth (aFxGt __xal_var_k (AVal.int 0)) then (if aTruth (aFxEq (aFxMod __xal_var_n (AVal.int 8)) (AVal.int 0)) then (if aTruth (aFxEq (aFxMod __xal_var_k (AVal.int 8)) (AVal.int 0)) then (if aTruth (ml_cuda_attn_util_dcn_index_ok_p __xal_var_m __xal_var_k) then (if aTruth (ml_cuda_attn_util_dcn_index_ok_p __xal_var_m __xal_var_n) then (ml_cuda_attn_util_dcn_index_ok_p __xal_var_n __xal_var_k) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))

/-- Alien type: (m : Int) -> (n : Int) -> Int -/
def ml_cuda_dcn_tc_gemm_dcn_tc_grid_x (__xal_var_m : AVal) (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_m) (aGuard (aIn61 __xal_var_n) (aRet61 (aFxMul (ml_cuda_attn_util_ceil_div __xal_var_m (AVal.int 128)) (ml_cuda_attn_util_ceil_div __xal_var_n (AVal.int 128))))))

/-- Alien type: (n : Int) -> Int -/
def ml_cuda_dcn_tc_gemm_dcn_tc_bwd_prep_grid_x (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aRet61 (if aTruth (aFxEq (aFxMod __xal_var_n (AVal.int 2)) (AVal.int 0)) then (ml_cuda_attn_util_ceil_div (aFxDiv __xal_var_n (AVal.int 2)) (AVal.int 256)) else (ml_cuda_attn_util_ceil_div __xal_var_n (AVal.int 256)))))

/-- Alien type: (m : Int) -> Int -/
def ml_cuda_dcn_tc_gemm_dcn_tc_bwd_prep_grid_y (__xal_var_m : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_m) (aRet61 (let __xal_var_g := (ml_cuda_attn_util_ceil_div __xal_var_m (AVal.int 128)); (if aTruth (aFxGt __xal_var_g (AVal.int 64)) then (AVal.int 64) else __xal_var_g))))

/-- Alien type: (n : Int) -> Int -/
def ml_cuda_dcn_tc_gemm_dcn_tc_general_grid_x (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aRet61 (ml_cuda_attn_util_ceil_div __xal_var_n (AVal.int 16))))

/-- Alien type: (m : Int) -> Int -/
def ml_cuda_dcn_tc_gemm_dcn_tc_general_grid_y (__xal_var_m : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_m) (aRet61 (let __xal_var_g := (ml_cuda_attn_util_ceil_div __xal_var_m (AVal.int 16)); (if aTruth (aFxGt __xal_var_g (AVal.int 65535)) then (AVal.int 65535) else (if aTruth (aFxLt __xal_var_g (AVal.int 1)) then (AVal.int 1) else __xal_var_g)))))

/-- Alien type: (m : Int) -> (n : Int) -> (k : Int) -> Bool -/
def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_fast_p (__xal_var_m : AVal) (__xal_var_n : AVal) (__xal_var_k : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_m) (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_k) (if aTruth (aFxGt __xal_var_m (AVal.int 0)) then (if aTruth (aFxGt __xal_var_n (AVal.int 0)) then (if aTruth (aFxGt __xal_var_k (AVal.int 0)) then (if aTruth (aFxEq (aFxMod __xal_var_n (AVal.int 8)) (AVal.int 0)) then (if aTruth (aFxEq (aFxMod __xal_var_k (AVal.int 8)) (AVal.int 0)) then (if aTruth (ml_cuda_attn_util_dcn_index_ok_p __xal_var_m __xal_var_k) then (if aTruth (ml_cuda_attn_util_dcn_index_ok_p __xal_var_m __xal_var_n) then (ml_cuda_attn_util_dcn_index_ok_p __xal_var_n __xal_var_k) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))

/-- Alien type: (m : Int) -> (n : Int) -> Int -/
def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_grid_x (__xal_var_m : AVal) (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_m) (aGuard (aIn61 __xal_var_n) (aRet61 (aFxMul (ml_cuda_attn_util_ceil_div __xal_var_m (AVal.int 128)) (ml_cuda_attn_util_ceil_div __xal_var_n (AVal.int 128))))))

/-- Alien type: Int -/
def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_block : AVal :=
  (aRet61 (AVal.int 128))

def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_block_int : Int :=
  128

@[simp] def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_block_typed : Int :=
  128

/-- Alien type: Int -/
def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_smem_bytes : AVal :=
  (aRet61 (AVal.int 65536))

def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_smem_bytes_int : Int :=
  65536

@[simp] def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_smem_bytes_typed : Int :=
  65536

/-- Alien type: (n : Int) -> Int -/
def ml_cuda_dcn_tc_dyn_bwd_prep_vec_width (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aRet61 (if aTruth (aFxEq (aFxMod __xal_var_n (AVal.int 8)) (AVal.int 0)) then (AVal.int 8) else (if aTruth (aFxEq (aFxMod __xal_var_n (AVal.int 2)) (AVal.int 0)) then (AVal.int 2) else (AVal.int 1)))))

@[simp] def ml_cuda_dcn_tc_dyn_bwd_prep_vec_width_typed (__xal_var_n : Int) : Int :=
  (if _h : (aFxWrap (aFxModInt __xal_var_n 8)) = (aFxWrap 0) then 8 else (if _h : (aFxWrap (aFxModInt __xal_var_n 2)) = (aFxWrap 0) then 2 else 1))

/-- Alien type: (n : Int) -> Int -/
def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_bwd_prep_grid_x (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aRet61 (ml_cuda_attn_util_ceil_div (aFxDiv __xal_var_n (ml_cuda_dcn_tc_dyn_bwd_prep_vec_width __xal_var_n)) (AVal.int 256))))

/-- Alien type: (m : Int) -> Int -/
def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_bwd_prep_grid_y (__xal_var_m : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_m) (aRet61 (let __xal_var_g := (ml_cuda_attn_util_ceil_div __xal_var_m (AVal.int 32)); (if aTruth (aFxGt __xal_var_g (AVal.int 64)) then (AVal.int 64) else __xal_var_g))))

/-- Alien type: (n : Int) -> Int -/
def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_general_grid_x (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aRet61 (ml_cuda_attn_util_ceil_div __xal_var_n (AVal.int 16))))

/-- Alien type: (m : Int) -> Int -/
def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_general_grid_y (__xal_var_m : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_m) (aRet61 (let __xal_var_g := (ml_cuda_attn_util_ceil_div __xal_var_m (AVal.int 16)); (if aTruth (aFxGt __xal_var_g (AVal.int 65535)) then (AVal.int 65535) else (if aTruth (aFxLt __xal_var_g (AVal.int 1)) then (AVal.int 1) else __xal_var_g)))))

/-- Alien type: Int -/
def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_general_block : AVal :=
  (aRet61 (AVal.int 256))

def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_general_block_int : Int :=
  256

@[simp] def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_general_block_typed : Int :=
  256

namespace AlienNative

def ml_cuda_attn_util_ceil_div (__xal_var_a : _root_.Int64) (__xal_var_b : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61Div ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_a) ((_root_.AlienTypedPrelude.aFx61Sub (__xal_var_b) ((_root_.Int64.ofInt ((1 : _root_.Int)))))))) (__xal_var_b))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_attn_util_ceil_div outside total auto-bridge fragment]

def ml_cuda_attn_util_dcn_index_ok_p (__xal_var_a : _root_.Int64) (__xal_var_b : _root_.Int64) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_a) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_b) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Le (__xal_var_a) ((_root_.Int64.ofInt ((1073741823 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Le (__xal_var_b) ((_root_.Int64.ofInt ((1073741823 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Le (__xal_var_a) ((_root_.AlienTypedPrelude.aFx61Div ((_root_.Int64.ofInt ((1073741823 : _root_.Int)))) (__xal_var_b)))))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_attn_util_dcn_index_ok_p outside total auto-bridge fragment]

def ml_cuda_dcn_tc_gemm_dcn_tc_fast_p (__xal_var_m : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_k : _root_.Int64) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_m) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_n) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_k) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61Mod (__xal_var_n) ((_root_.Int64.ofInt ((8 : _root_.Int)))))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61Mod (__xal_var_k) ((_root_.Int64.ofInt ((8 : _root_.Int)))))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && (((_root_.DcnLaunchExtracted.AlienNative.ml_cuda_attn_util_dcn_index_ok_p __xal_var_m __xal_var_k)) && (((_root_.DcnLaunchExtracted.AlienNative.ml_cuda_attn_util_dcn_index_ok_p __xal_var_m __xal_var_n)) && ((_root_.DcnLaunchExtracted.AlienNative.ml_cuda_attn_util_dcn_index_ok_p __xal_var_n __xal_var_k)))))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_dcn_tc_gemm_dcn_tc_fast_p outside total auto-bridge fragment]

def ml_cuda_dcn_tc_gemm_dcn_tc_grid_x (__xal_var_m : _root_.Int64) (__xal_var_n : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61Mul ((_root_.DcnLaunchExtracted.AlienNative.ml_cuda_attn_util_ceil_div __xal_var_m (_root_.Int64.ofInt ((128 : _root_.Int))))) ((_root_.DcnLaunchExtracted.AlienNative.ml_cuda_attn_util_ceil_div __xal_var_n (_root_.Int64.ofInt ((128 : _root_.Int))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_dcn_tc_gemm_dcn_tc_grid_x outside total auto-bridge fragment]

def ml_cuda_dcn_tc_gemm_dcn_tc_bwd_prep_grid_x (__xal_var_n : _root_.Int64) : _root_.Int64 :=
  (if ((_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61Mod (__xal_var_n) ((_root_.Int64.ofInt ((2 : _root_.Int)))))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) then ((_root_.DcnLaunchExtracted.AlienNative.ml_cuda_attn_util_ceil_div (_root_.AlienTypedPrelude.aFx61Div (__xal_var_n) ((_root_.Int64.ofInt ((2 : _root_.Int))))) (_root_.Int64.ofInt ((256 : _root_.Int))))) else ((_root_.DcnLaunchExtracted.AlienNative.ml_cuda_attn_util_ceil_div __xal_var_n (_root_.Int64.ofInt ((256 : _root_.Int))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_dcn_tc_gemm_dcn_tc_bwd_prep_grid_x outside total auto-bridge fragment]

def ml_cuda_dcn_tc_gemm_dcn_tc_bwd_prep_grid_y (__xal_var_m : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt (let __xal_var_g := (_root_.DcnLaunchExtracted.AlienNative.ml_cuda_attn_util_ceil_div __xal_var_m (_root_.Int64.ofInt ((128 : _root_.Int)))); (if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_g) ((_root_.Int64.ofInt ((64 : _root_.Int)))))) then ((64 : _root_.Int)) else ((__xal_var_g).toInt))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_dcn_tc_gemm_dcn_tc_bwd_prep_grid_y outside total auto-bridge fragment]

def ml_cuda_dcn_tc_gemm_dcn_tc_general_grid_x (__xal_var_n : _root_.Int64) : _root_.Int64 :=
  (_root_.DcnLaunchExtracted.AlienNative.ml_cuda_attn_util_ceil_div __xal_var_n (_root_.Int64.ofInt ((16 : _root_.Int))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_dcn_tc_gemm_dcn_tc_general_grid_x outside total auto-bridge fragment]

def ml_cuda_dcn_tc_gemm_dcn_tc_general_grid_y (__xal_var_m : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt (let __xal_var_g := (_root_.DcnLaunchExtracted.AlienNative.ml_cuda_attn_util_ceil_div __xal_var_m (_root_.Int64.ofInt ((16 : _root_.Int)))); (if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_g) ((_root_.Int64.ofInt ((65535 : _root_.Int)))))) then ((65535 : _root_.Int)) else ((if ((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_g) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) then ((1 : _root_.Int)) else ((__xal_var_g).toInt))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_dcn_tc_gemm_dcn_tc_general_grid_y outside total auto-bridge fragment]

def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_fast_p (__xal_var_m : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_k : _root_.Int64) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_m) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_n) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_k) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61Mod (__xal_var_n) ((_root_.Int64.ofInt ((8 : _root_.Int)))))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && (((_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61Mod (__xal_var_k) ((_root_.Int64.ofInt ((8 : _root_.Int)))))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) && (((_root_.DcnLaunchExtracted.AlienNative.ml_cuda_attn_util_dcn_index_ok_p __xal_var_m __xal_var_k)) && (((_root_.DcnLaunchExtracted.AlienNative.ml_cuda_attn_util_dcn_index_ok_p __xal_var_m __xal_var_n)) && ((_root_.DcnLaunchExtracted.AlienNative.ml_cuda_attn_util_dcn_index_ok_p __xal_var_n __xal_var_k)))))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_dcn_tc_dyn_dcn_tc_dyn_fast_p outside total auto-bridge fragment]

def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_grid_x (__xal_var_m : _root_.Int64) (__xal_var_n : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61Mul ((_root_.DcnLaunchExtracted.AlienNative.ml_cuda_attn_util_ceil_div __xal_var_m (_root_.Int64.ofInt ((128 : _root_.Int))))) ((_root_.DcnLaunchExtracted.AlienNative.ml_cuda_attn_util_ceil_div __xal_var_n (_root_.Int64.ofInt ((128 : _root_.Int))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_dcn_tc_dyn_dcn_tc_dyn_grid_x outside total auto-bridge fragment]

def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_block : _root_.Int64 :=
  (_root_.Int64.ofInt ((128 : _root_.Int)))

theorem ml_cuda_dcn_tc_dyn_dcn_tc_dyn_block_aval_bridge :
    _root_.DcnLaunchExtracted.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_block = _root_.AlienTypedPrelude.aOfI64 (ml_cuda_dcn_tc_dyn_dcn_tc_dyn_block) := by
  have _he0 : (_root_.Int64.ofInt 128).toInt = 128 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 128 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 128) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 128) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.DcnLaunchExtracted.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_block, ml_cuda_dcn_tc_dyn_dcn_tc_dyn_block, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_smem_bytes : _root_.Int64 :=
  (_root_.Int64.ofInt ((65536 : _root_.Int)))

theorem ml_cuda_dcn_tc_dyn_dcn_tc_dyn_smem_bytes_aval_bridge :
    _root_.DcnLaunchExtracted.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_smem_bytes = _root_.AlienTypedPrelude.aOfI64 (ml_cuda_dcn_tc_dyn_dcn_tc_dyn_smem_bytes) := by
  have _he0 : (_root_.Int64.ofInt 65536).toInt = 65536 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 65536 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 65536) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 65536) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.DcnLaunchExtracted.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_smem_bytes, ml_cuda_dcn_tc_dyn_dcn_tc_dyn_smem_bytes, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def ml_cuda_dcn_tc_dyn_bwd_prep_vec_width (__xal_var_n : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61Mod (__xal_var_n) ((_root_.Int64.ofInt ((8 : _root_.Int)))))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) then ((8 : _root_.Int)) else ((if ((_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61Mod (__xal_var_n) ((_root_.Int64.ofInt ((2 : _root_.Int)))))) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) then ((2 : _root_.Int)) else ((1 : _root_.Int)))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_dcn_tc_dyn_bwd_prep_vec_width outside total auto-bridge fragment]

def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_bwd_prep_grid_x (__xal_var_n : _root_.Int64) : _root_.Int64 :=
  (_root_.DcnLaunchExtracted.AlienNative.ml_cuda_attn_util_ceil_div (_root_.AlienTypedPrelude.aFx61Div (__xal_var_n) ((_root_.DcnLaunchExtracted.AlienNative.ml_cuda_dcn_tc_dyn_bwd_prep_vec_width __xal_var_n))) (_root_.Int64.ofInt ((256 : _root_.Int))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_dcn_tc_dyn_dcn_tc_dyn_bwd_prep_grid_x outside total auto-bridge fragment]

def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_bwd_prep_grid_y (__xal_var_m : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt (let __xal_var_g := (_root_.DcnLaunchExtracted.AlienNative.ml_cuda_attn_util_ceil_div __xal_var_m (_root_.Int64.ofInt ((32 : _root_.Int)))); (if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_g) ((_root_.Int64.ofInt ((64 : _root_.Int)))))) then ((64 : _root_.Int)) else ((__xal_var_g).toInt))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_dcn_tc_dyn_dcn_tc_dyn_bwd_prep_grid_y outside total auto-bridge fragment]

def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_general_grid_x (__xal_var_n : _root_.Int64) : _root_.Int64 :=
  (_root_.DcnLaunchExtracted.AlienNative.ml_cuda_attn_util_ceil_div __xal_var_n (_root_.Int64.ofInt ((16 : _root_.Int))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_dcn_tc_dyn_dcn_tc_dyn_general_grid_x outside total auto-bridge fragment]

def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_general_grid_y (__xal_var_m : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt (let __xal_var_g := (_root_.DcnLaunchExtracted.AlienNative.ml_cuda_attn_util_ceil_div __xal_var_m (_root_.Int64.ofInt ((16 : _root_.Int)))); (if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_g) ((_root_.Int64.ofInt ((65535 : _root_.Int)))))) then ((65535 : _root_.Int)) else ((if ((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_g) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) then ((1 : _root_.Int)) else ((__xal_var_g).toInt))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_dcn_tc_dyn_dcn_tc_dyn_general_grid_y outside total auto-bridge fragment]

def ml_cuda_dcn_tc_dyn_dcn_tc_dyn_general_block : _root_.Int64 :=
  (_root_.Int64.ofInt ((256 : _root_.Int)))

theorem ml_cuda_dcn_tc_dyn_dcn_tc_dyn_general_block_aval_bridge :
    _root_.DcnLaunchExtracted.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_general_block = _root_.AlienTypedPrelude.aOfI64 (ml_cuda_dcn_tc_dyn_dcn_tc_dyn_general_block) := by
  have _he0 : (_root_.Int64.ofInt 256).toInt = 256 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 256 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 256) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 256) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.DcnLaunchExtracted.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_general_block, ml_cuda_dcn_tc_dyn_dcn_tc_dyn_general_block, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

end AlienNative

end DcnLaunchExtracted
