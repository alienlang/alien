-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace DcnWideExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

/-- Alien type: (a : Int) -> (b : Int) -> Int -/
def ml_cuda_attn_util_ceil_div (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aRet61 (aFxDiv (aFxAdd __xal_var_a (aFxSub __xal_var_b (AVal.int 1))) __xal_var_b))))

/-- Alien type: (n : Int) -> Int -/
def ml_cuda_dcn_tc_bwd_dcn_tc_bwd_prep8w_grid_x (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aRet61 (let __xal_var_g := (ml_cuda_attn_util_ceil_div __xal_var_n (AVal.int 256)); (if aTruth (aFxLt __xal_var_g (AVal.int 1)) then (AVal.int 1) else __xal_var_g))))

/-- Alien type: (m : Int) -> (n : Int) -> Int -/
def ml_cuda_dcn_tc_bwd_dcn_tc_bwd_prep8w_grid_y (__xal_var_m : AVal) (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_m) (aGuard (aIn61 __xal_var_n) (aRet61 (let __xal_var_cap := (if aTruth (aFxGe __xal_var_n (AVal.int 2048)) then (AVal.int 16) else (if aTruth (if aTruth (aFxGe __xal_var_n (AVal.int 1024)) then (aFxGe __xal_var_m (AVal.int 4096)) else AVal.nil) then (AVal.int 28) else (if aTruth (aFxGe __xal_var_n (AVal.int 1024)) then (AVal.int 14) else (if aTruth (if aTruth (aFxGe __xal_var_n (AVal.int 512)) then (aFxGe __xal_var_m (AVal.int 4096)) else AVal.nil) then (AVal.int 54) else (AVal.int 16))))); (let __xal_var_step := (if aTruth (aFxGe __xal_var_n (AVal.int 2048)) then (AVal.int 64) else (if aTruth (aFxGe __xal_var_n (AVal.int 1024)) then (AVal.int 128) else (AVal.int 32))); (let __xal_var_g := (ml_cuda_attn_util_ceil_div __xal_var_m __xal_var_step); (if aTruth (aFxGt __xal_var_g __xal_var_cap) then __xal_var_cap else (if aTruth (aFxLt __xal_var_g (AVal.int 1)) then (AVal.int 1) else __xal_var_g))))))))

/-- Alien type: (m : Int) -> (n : Int) -> (k : Int) -> Int -/
def ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_splits (__xal_var_m : AVal) (__xal_var_n : AVal) (__xal_var_k : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_m) (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_k) (aRet61 (let __xal_var_tiles := (aFxMul (ml_cuda_attn_util_ceil_div __xal_var_m (AVal.int 64)) (ml_cuda_attn_util_ceil_div __xal_var_n (AVal.int 128))); (let __xal_var_max_45_s := (aFxDiv (ml_cuda_attn_util_ceil_div __xal_var_k (AVal.int 64)) (AVal.int 4)); (if aTruth (let __xal_or := (aFxLe __xal_var_tiles (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGe __xal_var_tiles (AVal.int 96)); if aTruth __xal_or then __xal_or else (aFxLe __xal_var_max_45_s (AVal.int 1)))) then (AVal.int 1) else (let __xal_var_want := (ml_cuda_attn_util_ceil_div (AVal.int 96) __xal_var_tiles); (let __xal_var_s1 := (if aTruth (aFxLt __xal_var_want __xal_var_max_45_s) then __xal_var_want else __xal_var_max_45_s); (if aTruth (aFxGt __xal_var_s1 (AVal.int 16)) then (AVal.int 16) else (if aTruth (aFxLt __xal_var_s1 (AVal.int 1)) then (AVal.int 1) else __xal_var_s1)))))))))))

/-- Alien type: (m : Int) -> (n : Int) -> Int -/
def ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_grid_x (__xal_var_m : AVal) (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_m) (aGuard (aIn61 __xal_var_n) (aRet61 (aFxMul (ml_cuda_attn_util_ceil_div __xal_var_m (AVal.int 64)) (ml_cuda_attn_util_ceil_div __xal_var_n (AVal.int 128))))))

/-- Alien type: (m : Int) -> (n : Int) -> (k : Int) -> Int -/
def ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_grid_y (__xal_var_m : AVal) (__xal_var_n : AVal) (__xal_var_k : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_m) (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_k) (aRet61 (ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_splits __xal_var_m __xal_var_n __xal_var_k)))))

/-- Alien type: Int -/
def ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_block : AVal :=
  (aRet61 (AVal.int 128))

def ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_block_int : Int :=
  128

@[simp] def ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_block_typed : Int :=
  128

/-- Alien type: Int -/
def ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_smem_bytes : AVal :=
  (aRet61 (AVal.int 73728))

def ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_smem_bytes_int : Int :=
  73728

@[simp] def ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_smem_bytes_typed : Int :=
  73728

/-- Alien type: (m : Int) -> (n : Int) -> (k : Int) -> Int -/
def ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_ws_elems (__xal_var_m : AVal) (__xal_var_n : AVal) (__xal_var_k : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_m) (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_k) (aRet61 (let __xal_var_s := (ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_splits __xal_var_m __xal_var_n __xal_var_k); (if aTruth (aFxLe __xal_var_s (AVal.int 1)) then (AVal.int 1) else (aFxMul (aFxMul (ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_grid_x __xal_var_m __xal_var_n) __xal_var_s) (AVal.int 8192))))))))

/-- Alien type: (m : Int) -> (n : Int) -> Int -/
def ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_red_grid_x (__xal_var_m : AVal) (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_m) (aGuard (aIn61 __xal_var_n) (aRet61 (aFxMul (ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_grid_x __xal_var_m __xal_var_n) (AVal.int 8)))))

/-- Alien type: (m : Int) -> (n : Int) -> Int -/
def ml_cuda_dcn_tc_wide_dcn_tc_wide_grid_x (__xal_var_m : AVal) (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_m) (aGuard (aIn61 __xal_var_n) (aRet61 (aFxMul (ml_cuda_attn_util_ceil_div __xal_var_m (AVal.int 64)) (ml_cuda_attn_util_ceil_div __xal_var_n (AVal.int 128))))))

/-- Alien type: Int -/
def ml_cuda_dcn_tc_wide_dcn_tc_wide_block : AVal :=
  (aRet61 (AVal.int 128))

def ml_cuda_dcn_tc_wide_dcn_tc_wide_block_int : Int :=
  128

@[simp] def ml_cuda_dcn_tc_wide_dcn_tc_wide_block_typed : Int :=
  128

/-- Alien type: (d : Int) -> Int -/
def ml_cuda_dcn_tc_wide_dcn_tc_wide_zero_db_grid_x (__xal_var_d : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_d) (aRet61 (ml_cuda_attn_util_ceil_div __xal_var_d (AVal.int 512))))

/-- Alien type: Int -/
def ml_cuda_dcn_tc_wide_dcn_tc_wide_zero_db_block : AVal :=
  (aRet61 (AVal.int 128))

def ml_cuda_dcn_tc_wide_dcn_tc_wide_zero_db_block_int : Int :=
  128

@[simp] def ml_cuda_dcn_tc_wide_dcn_tc_wide_zero_db_block_typed : Int :=
  128

namespace AlienNative

def ml_cuda_attn_util_ceil_div (__xal_var_a : _root_.Int64) (__xal_var_b : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61Div ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_a) ((_root_.AlienTypedPrelude.aFx61Sub (__xal_var_b) ((_root_.Int64.ofInt ((1 : _root_.Int)))))))) (__xal_var_b))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_attn_util_ceil_div outside total auto-bridge fragment]

def ml_cuda_dcn_tc_bwd_dcn_tc_bwd_prep8w_grid_x (__xal_var_n : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt (let __xal_var_g := (_root_.DcnWideExtracted.AlienNative.ml_cuda_attn_util_ceil_div __xal_var_n (_root_.Int64.ofInt ((256 : _root_.Int)))); (if ((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_g) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) then ((1 : _root_.Int)) else ((__xal_var_g).toInt))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_dcn_tc_bwd_dcn_tc_bwd_prep8w_grid_x outside total auto-bridge fragment]

def ml_cuda_dcn_tc_bwd_dcn_tc_bwd_prep8w_grid_y (__xal_var_m : _root_.Int64) (__xal_var_n : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt (let __xal_var_cap := (if ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_n) ((_root_.Int64.ofInt ((2048 : _root_.Int)))))) then ((16 : _root_.Int)) else ((if ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_n) ((_root_.Int64.ofInt ((1024 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_m) ((_root_.Int64.ofInt ((4096 : _root_.Int)))))))) then ((28 : _root_.Int)) else ((if ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_n) ((_root_.Int64.ofInt ((1024 : _root_.Int)))))) then ((14 : _root_.Int)) else ((if ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_n) ((_root_.Int64.ofInt ((512 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_m) ((_root_.Int64.ofInt ((4096 : _root_.Int)))))))) then ((54 : _root_.Int)) else ((16 : _root_.Int))))))))); let __xal_var_step := (if ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_n) ((_root_.Int64.ofInt ((2048 : _root_.Int)))))) then ((64 : _root_.Int)) else ((if ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_n) ((_root_.Int64.ofInt ((1024 : _root_.Int)))))) then ((128 : _root_.Int)) else ((32 : _root_.Int))))); let __xal_var_g := (_root_.DcnWideExtracted.AlienNative.ml_cuda_attn_util_ceil_div __xal_var_m (_root_.Int64.ofInt (__xal_var_step))); (if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_g) ((_root_.Int64.ofInt (__xal_var_cap))))) then (__xal_var_cap) else ((if ((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_g) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) then ((1 : _root_.Int)) else ((__xal_var_g).toInt))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_dcn_tc_bwd_dcn_tc_bwd_prep8w_grid_y outside total auto-bridge fragment]

def ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_splits (__xal_var_m : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_k : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt (let __xal_var_tiles := (_root_.AlienTypedPrelude.aFx61Mul ((_root_.DcnWideExtracted.AlienNative.ml_cuda_attn_util_ceil_div __xal_var_m (_root_.Int64.ofInt ((64 : _root_.Int))))) ((_root_.DcnWideExtracted.AlienNative.ml_cuda_attn_util_ceil_div __xal_var_n (_root_.Int64.ofInt ((128 : _root_.Int)))))); let __xal_var_max_45_s := (_root_.AlienTypedPrelude.aFx61Div ((_root_.DcnWideExtracted.AlienNative.ml_cuda_attn_util_ceil_div __xal_var_k (_root_.Int64.ofInt ((64 : _root_.Int))))) ((_root_.Int64.ofInt ((4 : _root_.Int))))); (if ((((_root_.AlienTypedPrelude.aFx61Le (__xal_var_tiles) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) || (((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_tiles) ((_root_.Int64.ofInt ((96 : _root_.Int)))))) || ((_root_.AlienTypedPrelude.aFx61Le (__xal_var_max_45_s) ((_root_.Int64.ofInt ((1 : _root_.Int))))))))) then ((1 : _root_.Int)) else (let __xal_var_want := (_root_.DcnWideExtracted.AlienNative.ml_cuda_attn_util_ceil_div (_root_.Int64.ofInt ((96 : _root_.Int))) __xal_var_tiles); let __xal_var_s1 := (if ((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_want) (__xal_var_max_45_s))) then (__xal_var_want) else (__xal_var_max_45_s)); (if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_s1) ((_root_.Int64.ofInt ((16 : _root_.Int)))))) then ((16 : _root_.Int)) else ((if ((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_s1) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) then ((1 : _root_.Int)) else ((__xal_var_s1).toInt))))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_splits outside total auto-bridge fragment]

def ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_grid_x (__xal_var_m : _root_.Int64) (__xal_var_n : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61Mul ((_root_.DcnWideExtracted.AlienNative.ml_cuda_attn_util_ceil_div __xal_var_m (_root_.Int64.ofInt ((64 : _root_.Int))))) ((_root_.DcnWideExtracted.AlienNative.ml_cuda_attn_util_ceil_div __xal_var_n (_root_.Int64.ofInt ((128 : _root_.Int))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_grid_x outside total auto-bridge fragment]

def ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_grid_y (__xal_var_m : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_k : _root_.Int64) : _root_.Int64 :=
  (_root_.DcnWideExtracted.AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_splits __xal_var_m __xal_var_n __xal_var_k)

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_grid_y outside total auto-bridge fragment]

def ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_block : _root_.Int64 :=
  (_root_.Int64.ofInt ((128 : _root_.Int)))

theorem ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_block_aval_bridge :
    _root_.DcnWideExtracted.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_block = _root_.AlienTypedPrelude.aOfI64 (ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_block) := by
  have _he0 : (_root_.Int64.ofInt 128).toInt = 128 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 128 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 128) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 128) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.DcnWideExtracted.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_block, ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_block, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_smem_bytes : _root_.Int64 :=
  (_root_.Int64.ofInt ((73728 : _root_.Int)))

theorem ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_smem_bytes_aval_bridge :
    _root_.DcnWideExtracted.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_smem_bytes = _root_.AlienTypedPrelude.aOfI64 (ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_smem_bytes) := by
  have _he0 : (_root_.Int64.ofInt 73728).toInt = 73728 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 73728 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 73728) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 73728) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.DcnWideExtracted.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_smem_bytes, ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_smem_bytes, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_ws_elems (__xal_var_m : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_k : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt (let __xal_var_s := (_root_.DcnWideExtracted.AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_splits __xal_var_m __xal_var_n __xal_var_k); (if ((_root_.AlienTypedPrelude.aFx61Le (__xal_var_s) ((_root_.Int64.ofInt ((1 : _root_.Int)))))) then ((1 : _root_.Int)) else (((_root_.AlienTypedPrelude.aFx61Mul ((_root_.AlienTypedPrelude.aFx61Mul ((_root_.DcnWideExtracted.AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_grid_x __xal_var_m __xal_var_n)) (__xal_var_s))) ((_root_.Int64.ofInt ((8192 : _root_.Int)))))).toInt))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_ws_elems outside total auto-bridge fragment]

def ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_red_grid_x (__xal_var_m : _root_.Int64) (__xal_var_n : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61Mul ((_root_.DcnWideExtracted.AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_grid_x __xal_var_m __xal_var_n)) ((_root_.Int64.ofInt ((8 : _root_.Int)))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_red_grid_x outside total auto-bridge fragment]

def ml_cuda_dcn_tc_wide_dcn_tc_wide_grid_x (__xal_var_m : _root_.Int64) (__xal_var_n : _root_.Int64) : _root_.Int64 :=
  (_root_.AlienTypedPrelude.aFx61Mul ((_root_.DcnWideExtracted.AlienNative.ml_cuda_attn_util_ceil_div __xal_var_m (_root_.Int64.ofInt ((64 : _root_.Int))))) ((_root_.DcnWideExtracted.AlienNative.ml_cuda_attn_util_ceil_div __xal_var_n (_root_.Int64.ofInt ((128 : _root_.Int))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_dcn_tc_wide_dcn_tc_wide_grid_x outside total auto-bridge fragment]

def ml_cuda_dcn_tc_wide_dcn_tc_wide_block : _root_.Int64 :=
  (_root_.Int64.ofInt ((128 : _root_.Int)))

theorem ml_cuda_dcn_tc_wide_dcn_tc_wide_block_aval_bridge :
    _root_.DcnWideExtracted.ml_cuda_dcn_tc_wide_dcn_tc_wide_block = _root_.AlienTypedPrelude.aOfI64 (ml_cuda_dcn_tc_wide_dcn_tc_wide_block) := by
  have _he0 : (_root_.Int64.ofInt 128).toInt = 128 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 128 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 128) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 128) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.DcnWideExtracted.ml_cuda_dcn_tc_wide_dcn_tc_wide_block, ml_cuda_dcn_tc_wide_dcn_tc_wide_block, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def ml_cuda_dcn_tc_wide_dcn_tc_wide_zero_db_grid_x (__xal_var_d : _root_.Int64) : _root_.Int64 :=
  (_root_.DcnWideExtracted.AlienNative.ml_cuda_attn_util_ceil_div __xal_var_d (_root_.Int64.ofInt ((512 : _root_.Int))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_cuda_dcn_tc_wide_dcn_tc_wide_zero_db_grid_x outside total auto-bridge fragment]

def ml_cuda_dcn_tc_wide_dcn_tc_wide_zero_db_block : _root_.Int64 :=
  (_root_.Int64.ofInt ((128 : _root_.Int)))

theorem ml_cuda_dcn_tc_wide_dcn_tc_wide_zero_db_block_aval_bridge :
    _root_.DcnWideExtracted.ml_cuda_dcn_tc_wide_dcn_tc_wide_zero_db_block = _root_.AlienTypedPrelude.aOfI64 (ml_cuda_dcn_tc_wide_dcn_tc_wide_zero_db_block) := by
  have _he0 : (_root_.Int64.ofInt 128).toInt = 128 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have _hl0 : _root_.AlienPrelude.AVal.int 128 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 128) := by rw [_root_.AlienTypedPrelude.aOfI64, _he0]
  have _hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 128) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals simp only [_root_.DcnWideExtracted.ml_cuda_dcn_tc_wide_dcn_tc_wide_zero_db_block, ml_cuda_dcn_tc_wide_dcn_tc_wide_zero_db_block, _hl0, _he0, _hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfI64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61Shl, _root_.AlienTypedPrelude.aFx61Shr, _root_.AlienTypedPrelude.aFx61ShlLit, _root_.AlienTypedPrelude.aFx61ShrLit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hl0, _he0, _hb0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

end AlienNative

end DcnWideExtracted
