-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace SwissMapExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

structure SwissMapSwissmapi64 where
  val : List Int
  deriving Repr, DecidableEq

@[simp] def swiss_map_make_swissmapi64 (__xal_var_val : AVal) : AVal := (aGuardTy (aIsU8Vec __xal_var_val) __xal_var_val __xal_var_val)
@[simp] def swiss_map_swissmapi64_p (v : AVal) : AVal := if aIsU8Vec v then aTrue else AVal.nil
@[simp] def swiss_map_swissmapi64_val (v : AVal) : AVal := (aGuardTy (aIsU8Vec v) v v)
@[simp] def swiss_map_swissmapi64_with_val (v : AVal) (nv : AVal) : AVal := (aGuardTy (aIsU8Vec v) v (aGuardTy (aIsU8Vec nv) nv nv))

/-- Alien type: Int -/
def swiss_map_ctrl_empty : AVal :=
  (aRet61 (AVal.int 128))

def swiss_map_ctrl_empty_int : Int :=
  128

@[simp] def swiss_map_ctrl_empty_typed : Int :=
  128

/-- Alien type: Int -/
def swiss_map_ctrl_deleted : AVal :=
  (aRet61 (AVal.int 254))

def swiss_map_ctrl_deleted_int : Int :=
  254

@[simp] def swiss_map_ctrl_deleted_typed : Int :=
  254

/-- Alien type: Int -/
def swiss_map_max_cap : AVal :=
  (aRet61 (AVal.int 8388608))

def swiss_map_max_cap_int : Int :=
  8388608

@[simp] def swiss_map_max_cap_typed : Int :=
  8388608

/-- Alien type: (x : Int) -> Int -/
def swiss_map_swiss_hash (__xal_var_x : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aRet61 (let __xal_var__95__95_mg_95_3_95_x := __xal_var_x; (let __xal_var__95__95_mg_95_3_95_k1 := (aFxXor __xal_var__95__95_mg_95_3_95_x (aFxAnd (aFxShr __xal_var__95__95_mg_95_3_95_x (AVal.int 31)) (AVal.int 1073741823))); (let __xal_var__95__95_mg_95_3_95_k2 := (aFxMul __xal_var__95__95_mg_95_3_95_k1 (AVal.int 861740826845236827)); (aFxXor __xal_var__95__95_mg_95_3_95_k2 (aFxAnd (aFxShr __xal_var__95__95_mg_95_3_95_k2 (AVal.int 30)) (AVal.int 2147483647))))))))

def swiss_map_swiss_hash_int (__xal_var_x : Int) : Int :=
  (let __xal_var__95__95_mg_95_3_95_x := __xal_var_x; (let __xal_var__95__95_mg_95_3_95_k1 := (aFxXorInt __xal_var__95__95_mg_95_3_95_x (aFxAndInt (aFxShrInt __xal_var__95__95_mg_95_3_95_x 31) 1073741823)); (let __xal_var__95__95_mg_95_3_95_k2 := (aFxMulInt __xal_var__95__95_mg_95_3_95_k1 861740826845236827); (aFxXorInt __xal_var__95__95_mg_95_3_95_k2 (aFxAndInt (aFxShrInt __xal_var__95__95_mg_95_3_95_k2 30) 2147483647)))))

@[simp] def swiss_map_swiss_hash_typed (__xal_var_x : Int) : Int :=
  (let __xal_var__95__95_mg_95_3_95_x := __xal_var_x; (let __xal_var__95__95_mg_95_3_95_k1 := (aFxXorInt __xal_var__95__95_mg_95_3_95_x (aFxAndInt (aFxShrInt __xal_var__95__95_mg_95_3_95_x 31) 1073741823)); (let __xal_var__95__95_mg_95_3_95_k2 := (aFxMulInt __xal_var__95__95_mg_95_3_95_k1 861740826845236827); (aFxXorInt __xal_var__95__95_mg_95_3_95_k2 (aFxAndInt (aFxShrInt __xal_var__95__95_mg_95_3_95_k2 30) 2147483647)))))

/-- Alien type: (h : Int) -> (gmask : Int) -> Int -/
def swiss_map_swiss_h1 (__xal_var_h : AVal) (__xal_var_gmask : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_gmask) (aRet61 (aFxAnd (aFxShr __xal_var_h (AVal.int 7)) __xal_var_gmask))))

def swiss_map_swiss_h1_int (__xal_var_h : Int) (__xal_var_gmask : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_h 7) __xal_var_gmask)

@[simp] def swiss_map_swiss_h1_typed (__xal_var_h : Int) (__xal_var_gmask : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_h 7) __xal_var_gmask)

/-- Alien type: (h : Int) -> Int -/
def swiss_map_swiss_h2 (__xal_var_h : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h) (aRet61 (aFxAnd __xal_var_h (AVal.int 127))))

def swiss_map_swiss_h2_int (__xal_var_h : Int) : Int :=
  (aFxAndInt __xal_var_h 127)

@[simp] def swiss_map_swiss_h2_typed (__xal_var_h : Int) : Int :=
  (aFxAndInt __xal_var_h 127)

/-- Alien type: (g : Int) -> (step : Int) -> (gmask : Int) -> Int -/
def swiss_map_swiss_next_group (__xal_var_g : AVal) (__xal_var_step : AVal) (__xal_var_gmask : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_g) (aGuard (aIn61 __xal_var_step) (aGuard (aIn61 __xal_var_gmask) (aRet61 (aFxAnd (aFxAdd __xal_var_g __xal_var_step) __xal_var_gmask)))))

def swiss_map_swiss_next_group_int (__xal_var_g : Int) (__xal_var_step : Int) (__xal_var_gmask : Int) : Int :=
  (aFxAndInt (aFxAddInt __xal_var_g __xal_var_step) __xal_var_gmask)

@[simp] def swiss_map_swiss_next_group_typed (__xal_var_g : Int) (__xal_var_step : Int) (__xal_var_gmask : Int) : Int :=
  (aFxAndInt (aFxAddInt __xal_var_g __xal_var_step) __xal_var_gmask)

/-- Alien type: (g : Int) -> Int -/
def swiss_map_swiss_group_base (__xal_var_g : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_g) (aRet61 (aFxShl __xal_var_g (AVal.int 4))))

def swiss_map_swiss_group_base_int (__xal_var_g : Int) : Int :=
  (aFxShlInt __xal_var_g 4)

@[simp] def swiss_map_swiss_group_base_typed (__xal_var_g : Int) : Int :=
  (aFxShlInt __xal_var_g 4)

/-- Alien type: (slot : Int) -> Int -/
def swiss_map_swiss_ctrl_off (__xal_var_slot : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_slot) (aRet61 (aFxAdd (AVal.int 16) __xal_var_slot)))

def swiss_map_swiss_ctrl_off_int (__xal_var_slot : Int) : Int :=
  (aFxAddInt 16 __xal_var_slot)

@[simp] def swiss_map_swiss_ctrl_off_typed (__xal_var_slot : Int) : Int :=
  (aFxAddInt 16 __xal_var_slot)

/-- Alien type: (gmask : Int) -> (slot : Int) -> Int -/
def swiss_map_swiss_kv_off (__xal_var_gmask : AVal) (__xal_var_slot : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_gmask) (aGuard (aIn61 __xal_var_slot) (aRet61 (aFxShl (aFxAdd (aFxAdd __xal_var_gmask (AVal.int 2)) __xal_var_slot) (AVal.int 4)))))

def swiss_map_swiss_kv_off_int (__xal_var_gmask : Int) (__xal_var_slot : Int) : Int :=
  (aFxShlInt (aFxAddInt (aFxAddInt __xal_var_gmask 2) __xal_var_slot) 4)

@[simp] def swiss_map_swiss_kv_off_typed (__xal_var_gmask : Int) (__xal_var_slot : Int) : Int :=
  (aFxShlInt (aFxAddInt (aFxAddInt __xal_var_gmask 2) __xal_var_slot) 4)

/-- Alien type: (gmask : Int) -> (slot : Int) -> Int -/
def swiss_map_swiss_val_off (__xal_var_gmask : AVal) (__xal_var_slot : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_gmask) (aGuard (aIn61 __xal_var_slot) (aRet61 (aFxAdd (aFxShl (aFxAdd (aFxAdd __xal_var_gmask (AVal.int 2)) __xal_var_slot) (AVal.int 4)) (AVal.int 8)))))

def swiss_map_swiss_val_off_int (__xal_var_gmask : Int) (__xal_var_slot : Int) : Int :=
  (aFxAddInt (aFxShlInt (aFxAddInt (aFxAddInt __xal_var_gmask 2) __xal_var_slot) 4) 8)

@[simp] def swiss_map_swiss_val_off_typed (__xal_var_gmask : Int) (__xal_var_slot : Int) : Int :=
  (aFxAddInt (aFxShlInt (aFxAddInt (aFxAddInt __xal_var_gmask 2) __xal_var_slot) 4) 8)

/-- Alien type: (cap : Int) -> Int -/
def swiss_map_swiss_max_load (__xal_var_cap : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cap) (aRet61 (aSub __xal_var_cap (aDiv __xal_var_cap (AVal.int 8)))))

def swiss_map_swiss_max_load_int (__xal_var_cap : Int) : Int :=
  (__xal_var_cap - (Int.fdiv __xal_var_cap 8))

@[simp] def swiss_map_swiss_max_load_typed (__xal_var_cap : Int) : Int :=
  (__xal_var_cap - (Int.fdiv __xal_var_cap 8))

/-- Alien type: (nlen : Int) -> (cap : Int) -> Int -/
def swiss_map_swiss_rehash_cap (__xal_var_nlen : AVal) (__xal_var_cap : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_nlen) (aGuard (aIn61 __xal_var_cap) (aRet61 (if aTruth (aFxLt (aFxShl __xal_var_nlen (AVal.int 1)) __xal_var_cap) then __xal_var_cap else (if aTruth (if aTruth (aFxEq __xal_var_cap (AVal.int 8388608)) then (aFxLt __xal_var_nlen (AVal.int 7340032)) else AVal.nil) then (AVal.int 8388608) else (aFxShl __xal_var_cap (AVal.int 1)))))))

@[simp] def swiss_map_swiss_rehash_cap_typed (__xal_var_nlen : Int) (__xal_var_cap : Int) : Int :=
  (if _h : (aFxWrap (aFxShlInt __xal_var_nlen 1)) < (aFxWrap __xal_var_cap) then __xal_var_cap else (if _h : ((decide ((aFxWrap __xal_var_cap) = (aFxWrap 8388608))) && (decide ((aFxWrap __xal_var_nlen) < (aFxWrap 7340032)))) then 8388608 else (aFxShlInt __xal_var_cap 1)))

/-- Alien type: (b : Int) -> Bool -/
def swiss_map_swiss_ctrl_full_p (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_b) (if aTruth (aFxGe __xal_var_b (AVal.int 0)) then (aFxLt __xal_var_b (AVal.int 128)) else AVal.nil))

@[simp] def swiss_map_swiss_ctrl_full_p_typed (__xal_var_b : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_b) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_b) < (aFxWrap 128))))

/-- Alien type: (b : Int) -> Bool -/
def swiss_map_swiss_ctrl_empty_p (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_b) (aFxEq __xal_var_b (AVal.int 128)))

@[simp] def swiss_map_swiss_ctrl_empty_p_typed (__xal_var_b : Int) : Bool :=
  (decide ((aFxWrap __xal_var_b) = (aFxWrap 128)))

/-- Alien type: (b : Int) -> Bool -/
def swiss_map_swiss_ctrl_deleted_p (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_b) (aFxEq __xal_var_b (AVal.int 254)))

@[simp] def swiss_map_swiss_ctrl_deleted_p_typed (__xal_var_b : Int) : Bool :=
  (decide ((aFxWrap __xal_var_b) = (aFxWrap 254)))

/-- Alien type: (b : Int) -> Bool -/
def swiss_map_swiss_ctrl_msb_p (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_b) (aFxGe (aFxAnd __xal_var_b (AVal.int 255)) (AVal.int 128)))

@[simp] def swiss_map_swiss_ctrl_msb_p_typed (__xal_var_b : Int) : Bool :=
  (decide ((aFxWrap (aFxAndInt __xal_var_b 255)) >= (aFxWrap 128)))

/-- Alien type: (m : Int) -> Int -/
def swiss_map_swiss_mask16_clear_lsb (__xal_var_m : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_m) (aRet61 (let __xal_var__95__95_mg_95_16_95_m := __xal_var_m; (aFxAnd __xal_var__95__95_mg_95_16_95_m (aFxSub __xal_var__95__95_mg_95_16_95_m (AVal.int 1))))))

def swiss_map_swiss_mask16_clear_lsb_int (__xal_var_m : Int) : Int :=
  (let __xal_var__95__95_mg_95_16_95_m := __xal_var_m; (aFxAndInt __xal_var__95__95_mg_95_16_95_m (aFxSubInt __xal_var__95__95_mg_95_16_95_m 1)))

@[simp] def swiss_map_swiss_mask16_clear_lsb_typed (__xal_var_m : Int) : Int :=
  (let __xal_var__95__95_mg_95_16_95_m := __xal_var_m; (aFxAndInt __xal_var__95__95_mg_95_16_95_m (aFxSubInt __xal_var__95__95_mg_95_16_95_m 1)))

/-- Alien type: (av : Int) -> (em : Int) -> Int -/
def swiss_map_swiss_mask16_deleted (__xal_var_av : AVal) (__xal_var_em : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_av) (aGuard (aIn61 __xal_var_em) (aRet61 (aFxXor __xal_var_av __xal_var_em))))

def swiss_map_swiss_mask16_deleted_int (__xal_var_av : Int) (__xal_var_em : Int) : Int :=
  (aFxXorInt __xal_var_av __xal_var_em)

@[simp] def swiss_map_swiss_mask16_deleted_typed (__xal_var_av : Int) (__xal_var_em : Int) : Int :=
  (aFxXorInt __xal_var_av __xal_var_em)

/-- Alien type: (av : Int) -> Int -/
def swiss_map_swiss_mask16_full (__xal_var_av : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_av) (aRet61 (aFxXor __xal_var_av (AVal.int 65535))))

def swiss_map_swiss_mask16_full_int (__xal_var_av : Int) : Int :=
  (aFxXorInt __xal_var_av 65535)

@[simp] def swiss_map_swiss_mask16_full_typed (__xal_var_av : Int) : Int :=
  (aFxXorInt __xal_var_av 65535)

/-- Alien type: (h2 : Int) -> (step : Int) -> Int -/
def swiss_map_swiss_h2s_pack (__xal_var_h2 : AVal) (__xal_var_step : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h2) (aGuard (aIn61 __xal_var_step) (aRet61 (aFxOr __xal_var_h2 (aFxShl __xal_var_step (AVal.int 7))))))

def swiss_map_swiss_h2s_pack_int (__xal_var_h2 : Int) (__xal_var_step : Int) : Int :=
  (aFxOrInt __xal_var_h2 (aFxShlInt __xal_var_step 7))

@[simp] def swiss_map_swiss_h2s_pack_typed (__xal_var_h2 : Int) (__xal_var_step : Int) : Int :=
  (aFxOrInt __xal_var_h2 (aFxShlInt __xal_var_step 7))

/-- Alien type: (h2s : Int) -> Int -/
def swiss_map_swiss_h2s_h2 (__xal_var_h2s : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h2s) (aRet61 (aFxAnd __xal_var_h2s (AVal.int 127))))

def swiss_map_swiss_h2s_h2_int (__xal_var_h2s : Int) : Int :=
  (aFxAndInt __xal_var_h2s 127)

@[simp] def swiss_map_swiss_h2s_h2_typed (__xal_var_h2s : Int) : Int :=
  (aFxAndInt __xal_var_h2s 127)

/-- Alien type: (h2s : Int) -> Int -/
def swiss_map_swiss_h2s_step (__xal_var_h2s : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h2s) (aRet61 (aFxShr __xal_var_h2s (AVal.int 7))))

def swiss_map_swiss_h2s_step_int (__xal_var_h2s : Int) : Int :=
  (aFxShrInt __xal_var_h2s 7)

@[simp] def swiss_map_swiss_h2s_step_typed (__xal_var_h2s : Int) : Int :=
  (aFxShrInt __xal_var_h2s 7)

/-- Alien type: (h2s : Int) -> Int -/
def swiss_map_swiss_h2s_inc (__xal_var_h2s : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h2s) (aRet61 (aFxAdd __xal_var_h2s (AVal.int 128))))

def swiss_map_swiss_h2s_inc_int (__xal_var_h2s : Int) : Int :=
  (aFxAddInt __xal_var_h2s 128)

@[simp] def swiss_map_swiss_h2s_inc_typed (__xal_var_h2s : Int) : Int :=
  (aFxAddInt __xal_var_h2s 128)

/-- Alien type: (x : Int) -> Int -/
def swiss_map_swiss_i64_lo32 (__xal_var_x : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aRet61 (aFxAnd __xal_var_x (AVal.int 4294967295))))

def swiss_map_swiss_i64_lo32_int (__xal_var_x : Int) : Int :=
  (aFxAndInt __xal_var_x 4294967295)

@[simp] def swiss_map_swiss_i64_lo32_typed (__xal_var_x : Int) : Int :=
  (aFxAndInt __xal_var_x 4294967295)

/-- Alien type: (x : Int) -> Int -/
def swiss_map_swiss_i64_hi32 (__xal_var_x : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aRet61 (aFxAnd (aFxShr __xal_var_x (AVal.int 32)) (AVal.int 4294967295))))

def swiss_map_swiss_i64_hi32_int (__xal_var_x : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_x 32) 4294967295)

@[simp] def swiss_map_swiss_i64_hi32_typed (__xal_var_x : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_x 32) 4294967295)

/-- Alien type: (lo : Int) -> (hi : Int) -> Int -/
def swiss_map_swiss_i64_from_u32s (__xal_var_lo : AVal) (__xal_var_hi : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_lo) (aGuard (aIn61 __xal_var_hi) (aRet61 (aFxOr __xal_var_lo (aFxShl __xal_var_hi (AVal.int 32))))))

def swiss_map_swiss_i64_from_u32s_int (__xal_var_lo : Int) (__xal_var_hi : Int) : Int :=
  (aFxOrInt __xal_var_lo (aFxShlInt __xal_var_hi 32))

@[simp] def swiss_map_swiss_i64_from_u32s_typed (__xal_var_lo : Int) (__xal_var_hi : Int) : Int :=
  (aFxOrInt __xal_var_lo (aFxShlInt __xal_var_hi 32))

/-- Alien type: (cap : Int) -> (need : Int) -> (rem : Int) -> Int -/
def swiss_map_pow2_cap_loop (fuel : Nat) (__xal_var_cap : AVal) (__xal_var_need : AVal) (__xal_var_rem : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuard (aIn61 __xal_var_cap) (aGuard (aIn61 __xal_var_need) (aGuard (aIn61 __xal_var_rem) (aRet61 (if aTruth (aLe __xal_var_rem (AVal.int 0)) then __xal_var_cap else (if aTruth (let __xal_or := (aGe (swiss_map_swiss_max_load __xal_var_cap) __xal_var_need); if aTruth __xal_or then __xal_or else (aGt (aAdd __xal_var_cap __xal_var_cap) (AVal.int 8388608))) then __xal_var_cap else (swiss_map_pow2_cap_loop fuel (aAdd __xal_var_cap __xal_var_cap) __xal_var_need (aSub __xal_var_rem (AVal.int 1)))))))))

/-- Alien type: (need : Int) -> Int -/
def swiss_map_swiss_pow2_cap (fuel : Nat) (__xal_var_need : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_need) (aRet61 (if aTruth (aFxGt __xal_var_need (AVal.int 7340032)) then (AVal.int 0) else (if aTruth (aFxLe __xal_var_need (AVal.int 14)) then (AVal.int 16) else (swiss_map_pow2_cap_loop fuel (AVal.int 16) __xal_var_need (AVal.int 19))))))

def swiss_map_pow2_cap_loop_typed (__xal_var_cap : Int) (__xal_var_need : Int) (__xal_var_rem : Int) (_h_req0 : __xal_var_rem ≥ 0 := by first | rfl | decide | omega | (simp_all; done) | (simp_all; omega) | (grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]) | (simp_all [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)) : Int :=
  (if _h : __xal_var_rem <= 0 then __xal_var_cap else (if _h : ((decide ((swiss_map_swiss_max_load_typed __xal_var_cap) >= __xal_var_need)) || (decide ((__xal_var_cap + __xal_var_cap) > 8388608))) then __xal_var_cap else (swiss_map_pow2_cap_loop_typed (__xal_var_cap + __xal_var_cap) __xal_var_need (__xal_var_rem - 1))))
termination_by __xal_var_rem.toNat
decreasing_by all_goals (try simp_wf); first | omega | simp_all | (simp_all; omega)

set_option linter.unusedSimpArgs false in
theorem swiss_map_pow2_cap_loop_spec (__xal_var_cap : Int) (__xal_var_need : Int) (__xal_var_rem : Int) (_h_req0 : __xal_var_rem ≥ 0) :
    let _ := swiss_map_pow2_cap_loop_typed __xal_var_cap __xal_var_need __xal_var_rem _h_req0
    __xal_var_rem ≥ 0 := by
  fun_induction swiss_map_pow2_cap_loop_typed __xal_var_cap __xal_var_need __xal_var_rem _h_req0 <;> (try simp_all +zetaDelta) <;>
    (repeat (first | rfl | omega | apply And.intro | (split <;> try dsimp only) | simp_all +zetaDelta | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega) | decide | grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]));
    all_goals (try omega); all_goals (try (simp_all +zetaDelta; omega)); all_goals (try decide); all_goals (try grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc])
#print axioms swiss_map_pow2_cap_loop_spec

@[simp] def swiss_map_swiss_pow2_cap_typed (__xal_var_need : Int) : Int :=
  (if _h : (aFxWrap __xal_var_need) > (aFxWrap 7340032) then 0 else (if _h : (aFxWrap __xal_var_need) <= (aFxWrap 14) then 16 else (swiss_map_pow2_cap_loop_typed 16 __xal_var_need 19)))

end SwissMapExtracted
