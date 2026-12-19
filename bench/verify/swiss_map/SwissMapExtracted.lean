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
  (aGuard (aIn61 __xal_var_x) (aRet61 (let __xal_var__95__95_mg_95_1_95_x := __xal_var_x; (let __xal_var__95__95_mg_95_1_95_k1 := (aFxXor __xal_var__95__95_mg_95_1_95_x (aFxAnd (aFxShr __xal_var__95__95_mg_95_1_95_x (AVal.int 31)) (AVal.int 1073741823))); (let __xal_var__95__95_mg_95_1_95_k2 := (aFxMul __xal_var__95__95_mg_95_1_95_k1 (AVal.int 861740826845236827)); (aFxXor __xal_var__95__95_mg_95_1_95_k2 (aFxAnd (aFxShr __xal_var__95__95_mg_95_1_95_k2 (AVal.int 30)) (AVal.int 2147483647))))))))

def swiss_map_swiss_hash_int (__xal_var_x : Int) : Int :=
  (let __xal_var__95__95_mg_95_1_95_x := __xal_var_x; (let __xal_var__95__95_mg_95_1_95_k1 := (aFxXorInt __xal_var__95__95_mg_95_1_95_x (aFxAndInt (aFxShrInt __xal_var__95__95_mg_95_1_95_x 31) 1073741823)); (let __xal_var__95__95_mg_95_1_95_k2 := (aFxMulInt __xal_var__95__95_mg_95_1_95_k1 861740826845236827); (aFxXorInt __xal_var__95__95_mg_95_1_95_k2 (aFxAndInt (aFxShrInt __xal_var__95__95_mg_95_1_95_k2 30) 2147483647)))))

@[simp] def swiss_map_swiss_hash_typed (__xal_var_x : Int) : Int :=
  (let __xal_var__95__95_mg_95_1_95_x := __xal_var_x; (let __xal_var__95__95_mg_95_1_95_k1 := (aFxXorInt __xal_var__95__95_mg_95_1_95_x (aFxAndInt (aFxShrInt __xal_var__95__95_mg_95_1_95_x 31) 1073741823)); (let __xal_var__95__95_mg_95_1_95_k2 := (aFxMulInt __xal_var__95__95_mg_95_1_95_k1 861740826845236827); (aFxXorInt __xal_var__95__95_mg_95_1_95_k2 (aFxAndInt (aFxShrInt __xal_var__95__95_mg_95_1_95_k2 30) 2147483647)))))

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

/-- Alien type: (w : Int) -> (pat : Int) -> Int -/
def swiss_map_swiss_swar_nm4 (__xal_var_w : AVal) (__xal_var_pat : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_pat) (aRet61 (let __xal_var__95__95_mg_95_6_95_x := (aFxXor __xal_var_w __xal_var_pat); (aFxOr (aFxAdd (aFxAnd __xal_var__95__95_mg_95_6_95_x (AVal.int 2139062143)) (AVal.int 2139062143)) __xal_var__95__95_mg_95_6_95_x)))))

def swiss_map_swiss_swar_nm4_int (__xal_var_w : Int) (__xal_var_pat : Int) : Int :=
  (let __xal_var__95__95_mg_95_6_95_x := (aFxXorInt __xal_var_w __xal_var_pat); (aFxOrInt (aFxAddInt (aFxAndInt __xal_var__95__95_mg_95_6_95_x 2139062143) 2139062143) __xal_var__95__95_mg_95_6_95_x))

@[simp] def swiss_map_swiss_swar_nm4_typed (__xal_var_w : Int) (__xal_var_pat : Int) : Int :=
  (let __xal_var__95__95_mg_95_6_95_x := (aFxXorInt __xal_var_w __xal_var_pat); (aFxOrInt (aFxAddInt (aFxAndInt __xal_var__95__95_mg_95_6_95_x 2139062143) 2139062143) __xal_var__95__95_mg_95_6_95_x))

/-- Alien type: (w : Int) -> (tag : Int) -> Int -/
def swiss_map_swiss_swar_match4 (__xal_var_w : AVal) (__xal_var_tag : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_tag) (aRet61 (let __xal_var_pat := (aFxMul (aFxAnd __xal_var_tag (AVal.int 255)) (AVal.int 16843009)); (let __xal_var_nm := (swiss_map_swiss_swar_nm4 __xal_var_w __xal_var_pat); (aFxXor (aFxAnd __xal_var_nm (AVal.int 2155905152)) (AVal.int 2155905152)))))))

@[simp] def swiss_map_swiss_swar_match4_typed (__xal_var_w : Int) (__xal_var_tag : Int) : Int :=
  (let __xal_var_pat := (aFxMulInt (aFxAndInt __xal_var_tag 255) 16843009); (let __xal_var_nm := (swiss_map_swiss_swar_nm4_typed __xal_var_w __xal_var_pat); (aFxXorInt (aFxAndInt __xal_var_nm 2155905152) 2155905152)))

/-- Alien type: (w : Int) -> Int -/
def swiss_map_swiss_swar_empty4 (__xal_var_w : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aRet61 (swiss_map_swiss_swar_match4 __xal_var_w (AVal.int 128))))

@[simp] def swiss_map_swiss_swar_empty4_typed (__xal_var_w : Int) : Int :=
  (swiss_map_swiss_swar_match4_typed __xal_var_w 128)

/-- Alien type: (w : Int) -> Int -/
def swiss_map_swiss_swar_empty4_valid (__xal_var_w : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aRet61 (aFxAnd (aFxAnd __xal_var_w (aFxXor (aFxShl __xal_var_w (AVal.int 1)) (AVal.int (-1)))) (AVal.int 2155905152))))

def swiss_map_swiss_swar_empty4_valid_int (__xal_var_w : Int) : Int :=
  (aFxAndInt (aFxAndInt __xal_var_w (aFxXorInt (aFxShlInt __xal_var_w 1) (-1))) 2155905152)

@[simp] def swiss_map_swiss_swar_empty4_valid_typed (__xal_var_w : Int) : Int :=
  (aFxAndInt (aFxAndInt __xal_var_w (aFxXorInt (aFxShlInt __xal_var_w 1) (-1))) 2155905152)

/-- Alien type: (w : Int) -> Int -/
def swiss_map_swiss_swar_avail4 (__xal_var_w : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aRet61 (aFxAnd __xal_var_w (AVal.int 2155905152))))

def swiss_map_swiss_swar_avail4_int (__xal_var_w : Int) : Int :=
  (aFxAndInt __xal_var_w 2155905152)

@[simp] def swiss_map_swiss_swar_avail4_typed (__xal_var_w : Int) : Int :=
  (aFxAndInt __xal_var_w 2155905152)

/-- Alien type: (m0 : Int) -> (m1 : Int) -> (m2 : Int) -> (m3 : Int) -> Int -/
def swiss_map_swiss_pack16 (__xal_var_m0 : AVal) (__xal_var_m1 : AVal) (__xal_var_m2 : AVal) (__xal_var_m3 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_m0) (aGuard (aIn61 __xal_var_m1) (aGuard (aIn61 __xal_var_m2) (aGuard (aIn61 __xal_var_m3) (aRet61 (aFxOr (aFxOr (aFxOr (aFxAnd (aFxShr __xal_var_m0 (AVal.int 7)) (AVal.int 16843009)) (aFxAnd (aFxShr __xal_var_m1 (AVal.int 6)) (AVal.int 33686018))) (aFxAnd (aFxShr __xal_var_m2 (AVal.int 5)) (AVal.int 67372036))) (aFxAnd (aFxShr __xal_var_m3 (AVal.int 4)) (AVal.int 134744072))))))))

def swiss_map_swiss_pack16_int (__xal_var_m0 : Int) (__xal_var_m1 : Int) (__xal_var_m2 : Int) (__xal_var_m3 : Int) : Int :=
  (aFxOrInt (aFxOrInt (aFxOrInt (aFxAndInt (aFxShrInt __xal_var_m0 7) 16843009) (aFxAndInt (aFxShrInt __xal_var_m1 6) 33686018)) (aFxAndInt (aFxShrInt __xal_var_m2 5) 67372036)) (aFxAndInt (aFxShrInt __xal_var_m3 4) 134744072))

@[simp] def swiss_map_swiss_pack16_typed (__xal_var_m0 : Int) (__xal_var_m1 : Int) (__xal_var_m2 : Int) (__xal_var_m3 : Int) : Int :=
  (aFxOrInt (aFxOrInt (aFxOrInt (aFxAndInt (aFxShrInt __xal_var_m0 7) 16843009) (aFxAndInt (aFxShrInt __xal_var_m1 6) 33686018)) (aFxAndInt (aFxShrInt __xal_var_m2 5) 67372036)) (aFxAndInt (aFxShrInt __xal_var_m3 4) 134744072))

/-- Alien type: (n0 : Int) -> (n1 : Int) -> (n2 : Int) -> (n3 : Int) -> Int -/
def swiss_map_swiss_pack_cm16 (__xal_var_n0 : AVal) (__xal_var_n1 : AVal) (__xal_var_n2 : AVal) (__xal_var_n3 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n0) (aGuard (aIn61 __xal_var_n1) (aGuard (aIn61 __xal_var_n2) (aGuard (aIn61 __xal_var_n3) (aRet61 (aFxXor (aFxOr (aFxOr (aFxOr (aFxAnd (aFxShr __xal_var_n0 (AVal.int 7)) (AVal.int 16843009)) (aFxAnd (aFxShr __xal_var_n1 (AVal.int 6)) (AVal.int 33686018))) (aFxAnd (aFxShr __xal_var_n2 (AVal.int 5)) (AVal.int 67372036))) (aFxAnd (aFxShr __xal_var_n3 (AVal.int 4)) (AVal.int 134744072))) (AVal.int 252645135)))))))

def swiss_map_swiss_pack_cm16_int (__xal_var_n0 : Int) (__xal_var_n1 : Int) (__xal_var_n2 : Int) (__xal_var_n3 : Int) : Int :=
  (aFxXorInt (aFxOrInt (aFxOrInt (aFxOrInt (aFxAndInt (aFxShrInt __xal_var_n0 7) 16843009) (aFxAndInt (aFxShrInt __xal_var_n1 6) 33686018)) (aFxAndInt (aFxShrInt __xal_var_n2 5) 67372036)) (aFxAndInt (aFxShrInt __xal_var_n3 4) 134744072)) 252645135)

@[simp] def swiss_map_swiss_pack_cm16_typed (__xal_var_n0 : Int) (__xal_var_n1 : Int) (__xal_var_n2 : Int) (__xal_var_n3 : Int) : Int :=
  (aFxXorInt (aFxOrInt (aFxOrInt (aFxOrInt (aFxAndInt (aFxShrInt __xal_var_n0 7) 16843009) (aFxAndInt (aFxShrInt __xal_var_n1 6) 33686018)) (aFxAndInt (aFxShrInt __xal_var_n2 5) 67372036)) (aFxAndInt (aFxShrInt __xal_var_n3 4) 134744072)) 252645135)

/-- Alien type: (tz : Int) -> Int -/
def swiss_map_swiss_lane16_of_tz (__xal_var_tz : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_tz) (aRet61 (aFxAdd (aFxShl (aFxAnd __xal_var_tz (AVal.int 3)) (AVal.int 2)) (aFxShr __xal_var_tz (AVal.int 3)))))

def swiss_map_swiss_lane16_of_tz_int (__xal_var_tz : Int) : Int :=
  (aFxAddInt (aFxShlInt (aFxAndInt __xal_var_tz 3) 2) (aFxShrInt __xal_var_tz 3))

@[simp] def swiss_map_swiss_lane16_of_tz_typed (__xal_var_tz : Int) : Int :=
  (aFxAddInt (aFxShlInt (aFxAndInt __xal_var_tz 3) 2) (aFxShrInt __xal_var_tz 3))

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
