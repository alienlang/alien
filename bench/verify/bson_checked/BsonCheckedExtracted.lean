-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace BsonCheckedExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

/-- Alien type: (c : Int) -> (lo : Int) -> (hi : Int) -> Bool -/
def bson_checked_between (__xal_var_c : AVal) (__xal_var_lo : AVal) (__xal_var_hi : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_c) (aGuard (aIn61 __xal_var_lo) (aGuard (aIn61 __xal_var_hi) (if aTruth (aGe __xal_var_c __xal_var_lo) then (aLe __xal_var_c __xal_var_hi) else AVal.nil))))

@[simp] def bson_checked_between_typed (__xal_var_c : Int) (__xal_var_lo : Int) (__xal_var_hi : Int) : Bool :=
  ((decide (__xal_var_c >= __xal_var_lo)) && (decide (__xal_var_c <= __xal_var_hi)))

/-- Alien type: (max_depth : Int) -> Int -/
def bson_checked_slots (__xal_var_max_45_depth : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_max_45_depth) (aRet61 (if aTruth (bson_checked_between __xal_var_max_45_depth (AVal.int 1) (AVal.int 1024)) then (aAdd (AVal.int 6) (aMul (AVal.int 2) __xal_var_max_45_depth)) else (AVal.int (-1)))))

@[simp] def bson_checked_slots_typed (__xal_var_max_45_depth : Int) : Int :=
  (if _h : (bson_checked_between_typed __xal_var_max_45_depth 1 1024) then (6 + (2 * __xal_var_max_45_depth)) else (-1))

/-- Alien type: (max_depth : Int) -> List Int -/
def bson_checked_bson_meta_new (__xal_var_max_45_depth : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_max_45_depth) (let __xal_ret := (let __xal_var_n := (bson_checked_slots __xal_var_max_45_depth); (if aTruth (if aTruth (aGe __xal_var_n (AVal.int 0)) then (aLe __xal_var_n (AVal.int 2054)) else AVal.nil) then (aI64VecMake __xal_var_n (AVal.int 0)) else (aI64VecMake (AVal.int 8) (AVal.int 0)))); (aGuardTy (aIsI64Vec __xal_ret) __xal_ret __xal_ret)))

@[simp] def bson_checked_bson_meta_new_typed (__xal_var_max_45_depth : Int) : List Int :=
  (let __xal_var_n := (bson_checked_slots_typed __xal_var_max_45_depth); (if _h : ((decide (__xal_var_n >= 0)) && (decide (__xal_var_n <= 2054))) then (aI64VecMakeTyped __xal_var_n 0) else (aI64VecMakeTyped 8 0)))

/-- Alien type: (m : List Int) -> (i : Int) -> Int -/
def bson_checked_field (__xal_var_m : AVal) (__xal_var_i : AVal) : AVal :=
  (aGuardTy (aIsI64Vec __xal_var_m) __xal_var_m (aGuard (aIn61 __xal_var_i) (aRet61 (if aTruth (if aTruth (aGe (aI64VecLen __xal_var_m) (AVal.int 8)) then (if aTruth (aGe __xal_var_i (AVal.int 0)) then (aLt __xal_var_i (aI64VecLen __xal_var_m)) else AVal.nil) else AVal.nil) then (aI64VecRef __xal_var_m __xal_var_i) else (AVal.int (-1))))))

@[simp] def bson_checked_field_typed (__xal_var_m : List Int) (__xal_var_i : Int) : Int :=
  (if _h : (((decide ((aI64VecLenTyped __xal_var_m) >= 8)) && (decide (__xal_var_i >= 0))) && (decide (__xal_var_i < (aI64VecLenTyped __xal_var_m)))) then (aI64VecRefTyped __xal_var_m __xal_var_i) else (-1))

/-- Alien type: (m : List Int) -> (i : Int) -> (v : Int) -> List Int -/
def bson_checked_store (__xal_var_m : AVal) (__xal_var_i : AVal) (__xal_var_v : AVal) : AVal :=
  (aGuardTy (aIsI64Vec __xal_var_m) __xal_var_m (aGuard (aIn61 __xal_var_i) (aGuard (aIn61 __xal_var_v) (let __xal_ret := (if aTruth (if aTruth (aGe __xal_var_i (AVal.int 0)) then (aLt __xal_var_i (aI64VecLen __xal_var_m)) else AVal.nil) then (aI64VecSet __xal_var_m __xal_var_i __xal_var_v) else __xal_var_m); (aGuardTy (aIsI64Vec __xal_ret) __xal_ret __xal_ret)))))

@[simp] def bson_checked_store_typed (__xal_var_m : List Int) (__xal_var_i : Int) (__xal_var_v : Int) : List Int :=
  (if _h : ((decide (__xal_var_i >= 0)) && (decide (__xal_var_i < (aI64VecLenTyped __xal_var_m)))) then (aI64VecSetTyped __xal_var_m __xal_var_i __xal_var_v) else __xal_var_m)

/-- Alien type: (b : List Int) -> (i : Int) -> Int -/
def bson_checked_load (__xal_var_b : AVal) (__xal_var_i : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_i) (aRet61 (if aTruth (if aTruth (aGe __xal_var_i (AVal.int 0)) then (aLt __xal_var_i (aU8VecLen __xal_var_b)) else AVal.nil) then (aU8VecRef __xal_var_b __xal_var_i) else (AVal.int (-1))))))

@[simp] def bson_checked_load_typed (__xal_var_b : List Int) (__xal_var_i : Int) : Int :=
  (if _h : ((decide (__xal_var_i >= 0)) && (decide (__xal_var_i < (aU8VecLenTyped __xal_var_b)))) then (aU8VecRefTyped __xal_var_b __xal_var_i) else (-1))

/-- Alien type: (b : List Int) -> (i : Int) -> (v : Int) -> List Int -/
def bson_checked_write_byte (__xal_var_b : AVal) (__xal_var_i : AVal) (__xal_var_v : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_i) (aGuard (aIn61 __xal_var_v) (let __xal_ret := (if aTruth (if aTruth (aGe __xal_var_i (AVal.int 0)) then (if aTruth (aLt __xal_var_i (aU8VecLen __xal_var_b)) then (if aTruth (aGe __xal_var_v (AVal.int 0)) then (aLe __xal_var_v (AVal.int 255)) else AVal.nil) else AVal.nil) else AVal.nil) then (aU8VecSet __xal_var_b __xal_var_i __xal_var_v) else __xal_var_b); (aGuardTy (aIsU8Vec __xal_ret) __xal_ret __xal_ret)))))

@[simp] def bson_checked_write_byte_typed (__xal_var_b : List Int) (__xal_var_i : Int) (__xal_var_v : Int) : List Int :=
  (if _h : ((((decide (__xal_var_i >= 0)) && (decide (__xal_var_i < (aU8VecLenTyped __xal_var_b)))) && (decide (__xal_var_v >= 0))) && (decide (__xal_var_v <= 255))) then (aU8VecSetTyped __xal_var_b __xal_var_i __xal_var_v) else __xal_var_b)

/-- Alien type: (m : List Int) -> Int -/
def bson_checked_bson_meta_rc (__xal_var_m : AVal) : AVal :=
  (aGuardTy (aIsI64Vec __xal_var_m) __xal_var_m (aRet61 (bson_checked_field __xal_var_m (AVal.int 0))))

@[simp] def bson_checked_bson_meta_rc_typed (__xal_var_m : List Int) : Int :=
  (bson_checked_field_typed __xal_var_m 0)

/-- Alien type: (m : List Int) -> Int -/
def bson_checked_bson_meta_docs (__xal_var_m : AVal) : AVal :=
  (aGuardTy (aIsI64Vec __xal_var_m) __xal_var_m (aRet61 (bson_checked_field __xal_var_m (AVal.int 1))))

@[simp] def bson_checked_bson_meta_docs_typed (__xal_var_m : List Int) : Int :=
  (bson_checked_field_typed __xal_var_m 1)

/-- Alien type: (m : List Int) -> Int -/
def bson_checked_bson_meta_consumed (__xal_var_m : AVal) : AVal :=
  (aGuardTy (aIsI64Vec __xal_var_m) __xal_var_m (aRet61 (bson_checked_field __xal_var_m (AVal.int 2))))

@[simp] def bson_checked_bson_meta_consumed_typed (__xal_var_m : List Int) : Int :=
  (bson_checked_field_typed __xal_var_m 2)

/-- Alien type: (m : List Int) -> Int -/
def bson_checked_bson_meta_elems (__xal_var_m : AVal) : AVal :=
  (aGuardTy (aIsI64Vec __xal_var_m) __xal_var_m (aRet61 (bson_checked_field __xal_var_m (AVal.int 3))))

@[simp] def bson_checked_bson_meta_elems_typed (__xal_var_m : List Int) : Int :=
  (bson_checked_field_typed __xal_var_m 3)

/-- Alien type: (m : List Int) -> Int -/
def bson_checked_bson_meta_depth (__xal_var_m : AVal) : AVal :=
  (aGuardTy (aIsI64Vec __xal_var_m) __xal_var_m (aRet61 (bson_checked_field __xal_var_m (AVal.int 4))))

@[simp] def bson_checked_bson_meta_depth_typed (__xal_var_m : List Int) : Int :=
  (bson_checked_field_typed __xal_var_m 4)

/-- Alien type: (m : List Int) -> Int -/
def bson_checked_bson_meta_first_type (__xal_var_m : AVal) : AVal :=
  (aGuardTy (aIsI64Vec __xal_var_m) __xal_var_m (aRet61 (bson_checked_field __xal_var_m (AVal.int 5))))

@[simp] def bson_checked_bson_meta_first_type_typed (__xal_var_m : List Int) : Int :=
  (bson_checked_field_typed __xal_var_m 5)

/-- Alien type: (m : List Int) -> Int -/
def bson_checked_bson_meta_bin_bytes (__xal_var_m : AVal) : AVal :=
  (aGuardTy (aIsI64Vec __xal_var_m) __xal_var_m (aRet61 (bson_checked_field __xal_var_m (AVal.int 6))))

@[simp] def bson_checked_bson_meta_bin_bytes_typed (__xal_var_m : List Int) : Int :=
  (bson_checked_field_typed __xal_var_m 6)

/-- Alien type: (m : List Int) -> Int -/
def bson_checked_bson_meta_flags_seen (__xal_var_m : AVal) : AVal :=
  (aGuardTy (aIsI64Vec __xal_var_m) __xal_var_m (aRet61 (bson_checked_field __xal_var_m (AVal.int 7))))

@[simp] def bson_checked_bson_meta_flags_seen_typed (__xal_var_m : List Int) : Int :=
  (bson_checked_field_typed __xal_var_m 7)

/-- Alien type: (m : List Int) -> (rc : Int) -> (docs : Int) -> (used : Int) -> (elems : Int) -> (peak : Int) -> (first : Int) -> (bins : Int) -> (seen : Int) -> List Int -/
def bson_checked_record (__xal_var_m : AVal) (__xal_var_rc : AVal) (__xal_var_docs : AVal) (__xal_var_used : AVal) (__xal_var_elems : AVal) (__xal_var_peak : AVal) (__xal_var_first : AVal) (__xal_var_bins : AVal) (__xal_var_seen : AVal) : AVal :=
  (aGuardTy (aIsI64Vec __xal_var_m) __xal_var_m (aGuard (aIn61 __xal_var_rc) (aGuard (aIn61 __xal_var_docs) (aGuard (aIn61 __xal_var_used) (aGuard (aIn61 __xal_var_elems) (aGuard (aIn61 __xal_var_peak) (aGuard (aIn61 __xal_var_first) (aGuard (aIn61 __xal_var_bins) (aGuard (aIn61 __xal_var_seen) (let __xal_ret := (bson_checked_store (bson_checked_store (bson_checked_store (bson_checked_store (bson_checked_store (bson_checked_store (bson_checked_store (bson_checked_store __xal_var_m (AVal.int 0) __xal_var_rc) (AVal.int 1) __xal_var_docs) (AVal.int 2) __xal_var_used) (AVal.int 3) __xal_var_elems) (AVal.int 4) __xal_var_peak) (AVal.int 5) __xal_var_first) (AVal.int 6) __xal_var_bins) (AVal.int 7) __xal_var_seen); (aGuardTy (aIsI64Vec __xal_ret) __xal_ret __xal_ret)))))))))))

@[simp] def bson_checked_record_typed (__xal_var_m : List Int) (__xal_var_rc : Int) (__xal_var_docs : Int) (__xal_var_used : Int) (__xal_var_elems : Int) (__xal_var_peak : Int) (__xal_var_first : Int) (__xal_var_bins : Int) (__xal_var_seen : Int) : List Int :=
  (bson_checked_store_typed (bson_checked_store_typed (bson_checked_store_typed (bson_checked_store_typed (bson_checked_store_typed (bson_checked_store_typed (bson_checked_store_typed (bson_checked_store_typed __xal_var_m 0 __xal_var_rc) 1 __xal_var_docs) 2 __xal_var_used) 3 __xal_var_elems) 4 __xal_var_peak) 5 __xal_var_first) 6 __xal_var_bins) 7 __xal_var_seen)

/-- Alien type: (f : Int) -> (mask : Int) -> Bool -/
def bson_checked_enabled_p (__xal_var_f : AVal) (__xal_var_mask : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_f) (aGuard (aIn61 __xal_var_mask) (aNot (aNumEq (aFxAnd __xal_var_f __xal_var_mask) (AVal.int 0)))))

@[simp] def bson_checked_enabled_p_typed (__xal_var_f : Int) (__xal_var_mask : Int) : Bool :=
  (!(decide ((aFxAndInt __xal_var_f __xal_var_mask) = 0)))

/-- Alien type: (b : List Int) -> (p : Int) -> Int -/
def bson_checked_int32 (__xal_var_b : AVal) (__xal_var_p : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_p) (aRet61 (let __xal_var_w := (aAdd (aAdd (bson_checked_load __xal_var_b __xal_var_p) (aMul (AVal.int 256) (bson_checked_load __xal_var_b (aAdd __xal_var_p (AVal.int 1))))) (aAdd (aMul (AVal.int 65536) (bson_checked_load __xal_var_b (aAdd __xal_var_p (AVal.int 2)))) (aMul (AVal.int 16777216) (bson_checked_load __xal_var_b (aAdd __xal_var_p (AVal.int 3)))))); (if aTruth (aGe __xal_var_w (AVal.int 2147483648)) then (aSub __xal_var_w (AVal.int 4294967296)) else __xal_var_w)))))

@[simp] def bson_checked_int32_typed (__xal_var_b : List Int) (__xal_var_p : Int) : Int :=
  (let __xal_var_w := (((bson_checked_load_typed __xal_var_b __xal_var_p) + (256 * (bson_checked_load_typed __xal_var_b (__xal_var_p + 1)))) + ((65536 * (bson_checked_load_typed __xal_var_b (__xal_var_p + 2))) + (16777216 * (bson_checked_load_typed __xal_var_b (__xal_var_p + 3))))); (if _h : __xal_var_w >= 2147483648 then (__xal_var_w - 4294967296) else __xal_var_w))

/-- Alien type: (a : Int) -> (b : Int) -> (c : Int) -> (d : Int) -> Int -/
def bson_checked_width (__xal_var_a : AVal) (__xal_var_b : AVal) (__xal_var_c : AVal) (__xal_var_d : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aGuard (aIn61 __xal_var_c) (aGuard (aIn61 __xal_var_d) (aRet61 (if aTruth (bson_checked_between __xal_var_a (AVal.int 0) (AVal.int 127)) then (AVal.int 1) else (if aTruth (if aTruth (bson_checked_between __xal_var_a (AVal.int 194) (AVal.int 223)) then (bson_checked_between __xal_var_b (AVal.int 128) (AVal.int 191)) else AVal.nil) then (AVal.int 2) else (if aTruth (if aTruth (bson_checked_between __xal_var_a (AVal.int 224) (AVal.int 239)) then (if aTruth (bson_checked_between __xal_var_b (if aTruth (aNumEq __xal_var_a (AVal.int 224)) then (AVal.int 160) else (AVal.int 128)) (if aTruth (aNumEq __xal_var_a (AVal.int 237)) then (AVal.int 159) else (AVal.int 191))) then (bson_checked_between __xal_var_c (AVal.int 128) (AVal.int 191)) else AVal.nil) else AVal.nil) then (AVal.int 3) else (if aTruth (if aTruth (bson_checked_between __xal_var_a (AVal.int 240) (AVal.int 244)) then (if aTruth (bson_checked_between __xal_var_b (if aTruth (aNumEq __xal_var_a (AVal.int 240)) then (AVal.int 144) else (AVal.int 128)) (if aTruth (aNumEq __xal_var_a (AVal.int 244)) then (AVal.int 143) else (AVal.int 191))) then (if aTruth (bson_checked_between __xal_var_c (AVal.int 128) (AVal.int 191)) then (bson_checked_between __xal_var_d (AVal.int 128) (AVal.int 191)) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int 4) else (AVal.int 0))))))))))

def bson_checked_width_typed (__xal_var_a : Int) (__xal_var_b : Int) (__xal_var_c : Int) (__xal_var_d : Int) : Int :=
  (if _h : (bson_checked_between_typed __xal_var_a 0 127) then 1 else (if _h : (if _h : (bson_checked_between_typed __xal_var_a 194 223) then (bson_checked_between_typed __xal_var_b 128 191) else false) then 2 else (if _h : (if _h : (bson_checked_between_typed __xal_var_a 224 239) then (if _h : (bson_checked_between_typed __xal_var_b (if _h : __xal_var_a = 224 then 160 else 128) (if _h : __xal_var_a = 237 then 159 else 191)) then (bson_checked_between_typed __xal_var_c 128 191) else false) else false) then 3 else (if _h : (if _h : (bson_checked_between_typed __xal_var_a 240 244) then (if _h : (bson_checked_between_typed __xal_var_b (if _h : __xal_var_a = 240 then 144 else 128) (if _h : __xal_var_a = 244 then 143 else 191)) then (if _h : (bson_checked_between_typed __xal_var_c 128 191) then (bson_checked_between_typed __xal_var_d 128 191) else false) else false) else false) then 4 else 0))))

/-- Alien type: (b : List Int) -> (p : Int) -> (e : Int) -> (cap : Int) -> Int -/
def bson_checked_size (__xal_var_b : AVal) (__xal_var_p : AVal) (__xal_var_e : AVal) (__xal_var_cap : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_e) (aGuard (aIn61 __xal_var_cap) (aRet61 (if aTruth (aLt (aSub __xal_var_e __xal_var_p) (AVal.int 4)) then (AVal.int (-2)) else (let __xal_var_n := (bson_checked_int32 __xal_var_b __xal_var_p); (if aTruth (aLt __xal_var_n (AVal.int 5)) then (AVal.int (-4)) else (if aTruth (aGt __xal_var_n __xal_var_cap) then (AVal.int (-6)) else (if aTruth (aGt __xal_var_n (aSub __xal_var_e __xal_var_p)) then (AVal.int (-2)) else __xal_var_n))))))))))

@[simp] def bson_checked_size_typed (__xal_var_b : List Int) (__xal_var_p : Int) (__xal_var_e : Int) (__xal_var_cap : Int) : Int :=
  (if _h : (__xal_var_e - __xal_var_p) < 4 then (-2) else (let __xal_var_n := (bson_checked_int32_typed __xal_var_b __xal_var_p); (if _h : __xal_var_n < 5 then (-4) else (if _h : __xal_var_n > __xal_var_cap then (-6) else (if _h : __xal_var_n > (__xal_var_e - __xal_var_p) then (-2) else __xal_var_n)))))

/-- Alien type: (p : Int) -> (n : Int) -> (z : Int) -> Int -/
def bson_checked_skip (__xal_var_p : AVal) (__xal_var_n : AVal) (__xal_var_z : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_z) (aRet61 (if aTruth (aLt __xal_var_p (AVal.int 0)) then __xal_var_p else (if aTruth (aGt (aAdd __xal_var_p __xal_var_n) __xal_var_z) then (AVal.int (-4)) else (aAdd __xal_var_p __xal_var_n)))))))

@[simp] def bson_checked_skip_typed (__xal_var_p : Int) (__xal_var_n : Int) (__xal_var_z : Int) : Int :=
  (if _h : __xal_var_p < 0 then __xal_var_p else (if _h : (__xal_var_p + __xal_var_n) > __xal_var_z then (-4) else (__xal_var_p + __xal_var_n)))

/-- Alien type: (b : List Int) -> (p : Int) -> (z : Int) -> (f : Int) -> Int -/
def bson_checked_binary (__xal_var_b : AVal) (__xal_var_p : AVal) (__xal_var_z : AVal) (__xal_var_f : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_z) (aGuard (aIn61 __xal_var_f) (aRet61 ((fun __xal_var_n __xal_var_sub __xal_var_q => (if aTruth (let __xal_or := (aLt __xal_var_n (AVal.int 0)); if aTruth __xal_or then __xal_or else (aGt (aAdd __xal_var_q __xal_var_n) __xal_var_z)) then (AVal.int (-4)) else (if aTruth (bson_checked_between __xal_var_sub (AVal.int 10) (AVal.int 127)) then (AVal.int (-13)) else (if aTruth (if aTruth (aNumEq __xal_var_sub (AVal.int 2)) then (bson_checked_enabled_p __xal_var_f (AVal.int 4)) else AVal.nil) then (AVal.int (-10)) else (if aTruth (if aTruth (aNumEq __xal_var_sub (AVal.int 2)) then (let __xal_or := (aLt __xal_var_n (AVal.int 4)); if aTruth __xal_or then __xal_or else (aNot (aNumEq (bson_checked_int32 __xal_var_b __xal_var_q) (aSub __xal_var_n (AVal.int 4))))) else AVal.nil) then (AVal.int (-13)) else (if aTruth (if aTruth (let __xal_or := (aNumEq __xal_var_sub (AVal.int 3)); if aTruth __xal_or then __xal_or else (aNumEq __xal_var_sub (AVal.int 4))) then (aNot (aNumEq __xal_var_n (AVal.int 16))) else AVal.nil) then (AVal.int (-13)) else (aAdd __xal_var_q __xal_var_n))))))) (bson_checked_int32 __xal_var_b __xal_var_p) (bson_checked_load __xal_var_b (aAdd __xal_var_p (AVal.int 4))) (aAdd __xal_var_p (AVal.int 5))))))))

def bson_checked_binary_typed (__xal_var_b : List Int) (__xal_var_p : Int) (__xal_var_z : Int) (__xal_var_f : Int) : Int :=
  (let __xal_pb_0 := (bson_checked_int32_typed __xal_var_b __xal_var_p); (let __xal_pb_1 := (bson_checked_load_typed __xal_var_b (__xal_var_p + 4)); (let __xal_pb_2 := (__xal_var_p + 5); (let __xal_var_n := __xal_pb_0; (let __xal_var_sub := __xal_pb_1; (let __xal_var_q := __xal_pb_2; (if _h : ((decide (__xal_var_n < 0)) || (decide ((__xal_var_q + __xal_var_n) > __xal_var_z))) then (-4) else (if _h : (bson_checked_between_typed __xal_var_sub 10 127) then (-13) else (if _h : (if _h : __xal_var_sub = 2 then (bson_checked_enabled_p_typed __xal_var_f 4) else false) then (-10) else (if _h : (if _h : __xal_var_sub = 2 then (if _h : __xal_var_n < 4 then true else (!(decide ((bson_checked_int32_typed __xal_var_b __xal_var_q) = (__xal_var_n - 4))))) else false) then (-13) else (if _h : (((decide (__xal_var_sub = 3)) || (decide (__xal_var_sub = 4))) && (!(decide (__xal_var_n = 16)))) then (-13) else (__xal_var_q + __xal_var_n))))))))))))

/-- Alien type: (b : List Int) -> (p : Int) -> Bool -/
def bson_checked_nonfinite_p (__xal_var_b : AVal) (__xal_var_p : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_p) (if aTruth (aNumEq (aFxAnd (bson_checked_load __xal_var_b (aAdd __xal_var_p (AVal.int 7))) (AVal.int 127)) (AVal.int 127)) then (aGe (bson_checked_load __xal_var_b (aAdd __xal_var_p (AVal.int 6))) (AVal.int 240)) else AVal.nil)))

@[simp] def bson_checked_nonfinite_p_typed (__xal_var_b : List Int) (__xal_var_p : Int) : Bool :=
  (if _h : (aFxAndInt (bson_checked_load_typed __xal_var_b (__xal_var_p + 7)) 127) = 127 then (decide ((bson_checked_load_typed __xal_var_b (__xal_var_p + 6)) >= 240)) else false)

/-- Alien type: (tag : Int) -> Bool -/
def bson_checked_deprecated_p (__xal_var_tag : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_tag) (let __xal_or := (aNumEq __xal_var_tag (AVal.int 6)); if aTruth __xal_or then __xal_or else (let __xal_or := (aNumEq __xal_var_tag (AVal.int 12)); if aTruth __xal_or then __xal_or else (aNumEq __xal_var_tag (AVal.int 14)))))

@[simp] def bson_checked_deprecated_p_typed (__xal_var_tag : Int) : Bool :=
  (((decide (__xal_var_tag = 6)) || (decide (__xal_var_tag = 12))) || (decide (__xal_var_tag = 14)))

/-- Alien type: (tag : Int) -> (f : Int) -> Int -/
def bson_checked_kind (__xal_var_tag : AVal) (__xal_var_f : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_tag) (aGuard (aIn61 __xal_var_f) (aRet61 (if aTruth (aNumEq __xal_var_tag (AVal.int 0)) then (AVal.int (-5)) else (if aTruth (aNot (let __xal_or := (bson_checked_between __xal_var_tag (AVal.int 1) (AVal.int 19)); if aTruth __xal_or then __xal_or else (let __xal_or := (aNumEq __xal_var_tag (AVal.int 127)); if aTruth __xal_or then __xal_or else (aNumEq __xal_var_tag (AVal.int 255))))) then (AVal.int (-3)) else (if aTruth (if aTruth (bson_checked_enabled_p __xal_var_f (AVal.int 4)) then (bson_checked_deprecated_p __xal_var_tag) else AVal.nil) then (AVal.int (-10)) else (AVal.int 0)))))))

@[simp] def bson_checked_kind_typed (__xal_var_tag : Int) (__xal_var_f : Int) : Int :=
  (if _h : __xal_var_tag = 0 then (-5) else (if _h : (!(((bson_checked_between_typed __xal_var_tag 1 19) || (decide (__xal_var_tag = 127))) || (decide (__xal_var_tag = 255)))) then (-3) else (if _h : (if _h : (bson_checked_enabled_p_typed __xal_var_f 4) then (bson_checked_deprecated_p_typed __xal_var_tag) else false) then (-10) else 0)))

/-- Alien type: (tag : Int) -> Int -/
def bson_checked_fixed (__xal_var_tag : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_tag) (aRet61 (if aTruth (let __xal_or := (aNumEq __xal_var_tag (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aNumEq __xal_var_tag (AVal.int 9)); if aTruth __xal_or then __xal_or else (let __xal_or := (aNumEq __xal_var_tag (AVal.int 17)); if aTruth __xal_or then __xal_or else (aNumEq __xal_var_tag (AVal.int 18))))) then (AVal.int 8) else (if aTruth (aNumEq __xal_var_tag (AVal.int 7)) then (AVal.int 12) else (if aTruth (aNumEq __xal_var_tag (AVal.int 8)) then (AVal.int 1) else (if aTruth (aNumEq __xal_var_tag (AVal.int 16)) then (AVal.int 4) else (if aTruth (aNumEq __xal_var_tag (AVal.int 19)) then (AVal.int 16) else (AVal.int 0))))))))

@[simp] def bson_checked_fixed_typed (__xal_var_tag : Int) : Int :=
  (if _h : ((((decide (__xal_var_tag = 1)) || (decide (__xal_var_tag = 9))) || (decide (__xal_var_tag = 17))) || (decide (__xal_var_tag = 18))) then 8 else (if _h : __xal_var_tag = 7 then 12 else (if _h : __xal_var_tag = 8 then 1 else (if _h : __xal_var_tag = 16 then 4 else (if _h : __xal_var_tag = 19 then 16 else 0)))))

/-- Alien type: (tag : Int) -> Int -/
def bson_checked_feature (__xal_var_tag : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_tag) (aRet61 (if aTruth (aNumEq __xal_var_tag (AVal.int 3)) then (AVal.int 1) else (if aTruth (aNumEq __xal_var_tag (AVal.int 4)) then (AVal.int 2) else (if aTruth (bson_checked_deprecated_p __xal_var_tag) then (AVal.int 4) else (if aTruth (let __xal_or := (aNumEq __xal_var_tag (AVal.int 13)); if aTruth __xal_or then __xal_or else (aNumEq __xal_var_tag (AVal.int 15))) then (AVal.int 8) else (if aTruth (aNumEq __xal_var_tag (AVal.int 11)) then (AVal.int 16) else (if aTruth (aNumEq __xal_var_tag (AVal.int 5)) then (AVal.int 32) else (if aTruth (let __xal_or := (aNumEq __xal_var_tag (AVal.int 127)); if aTruth __xal_or then __xal_or else (aNumEq __xal_var_tag (AVal.int 255))) then (AVal.int 64) else (AVal.int 0))))))))))

@[simp] def bson_checked_feature_typed (__xal_var_tag : Int) : Int :=
  (if _h : __xal_var_tag = 3 then 1 else (if _h : __xal_var_tag = 4 then 2 else (if _h : (bson_checked_deprecated_p_typed __xal_var_tag) then 4 else (if _h : ((decide (__xal_var_tag = 13)) || (decide (__xal_var_tag = 15))) then 8 else (if _h : __xal_var_tag = 11 then 16 else (if _h : __xal_var_tag = 5 then 32 else (if _h : ((decide (__xal_var_tag = 127)) || (decide (__xal_var_tag = 255))) then 64 else 0)))))))

/-- Alien type: (m : List Int) -> (tag : Int) -> (dep : Int) -> (bytes : Int) -> List Int -/
def bson_checked_tally (__xal_var_m : AVal) (__xal_var_tag : AVal) (__xal_var_dep : AVal) (__xal_var_bytes : AVal) : AVal :=
  (aGuardTy (aIsI64Vec __xal_var_m) __xal_var_m (aGuard (aIn61 __xal_var_tag) (aGuard (aIn61 __xal_var_dep) (aGuard (aIn61 __xal_var_bytes) (let __xal_ret := ((fun __xal_var_elems __xal_var_peak __xal_var_first __xal_var_bins __xal_var_seen => (bson_checked_store (bson_checked_store (bson_checked_store (bson_checked_store (bson_checked_store __xal_var_m (AVal.int 3) (aAdd __xal_var_elems (AVal.int 1))) (AVal.int 4) (if aTruth (aGt __xal_var_dep __xal_var_peak) then __xal_var_dep else __xal_var_peak)) (AVal.int 5) (if aTruth (aNumEq __xal_var_elems (AVal.int 0)) then __xal_var_tag else __xal_var_first)) (AVal.int 6) (aAdd __xal_var_bins __xal_var_bytes)) (AVal.int 7) (aFxOr __xal_var_seen (bson_checked_feature __xal_var_tag)))) (bson_checked_field __xal_var_m (AVal.int 3)) (bson_checked_field __xal_var_m (AVal.int 4)) (bson_checked_field __xal_var_m (AVal.int 5)) (bson_checked_field __xal_var_m (AVal.int 6)) (bson_checked_field __xal_var_m (AVal.int 7))); (aGuardTy (aIsI64Vec __xal_ret) __xal_ret __xal_ret))))))

def bson_checked_tally_typed (__xal_var_m : List Int) (__xal_var_tag : Int) (__xal_var_dep : Int) (__xal_var_bytes : Int) : List Int :=
  (let __xal_pb_0 := (bson_checked_field_typed __xal_var_m 3); (let __xal_pb_1 := (bson_checked_field_typed __xal_var_m 4); (let __xal_pb_2 := (bson_checked_field_typed __xal_var_m 5); (let __xal_pb_3 := (bson_checked_field_typed __xal_var_m 6); (let __xal_pb_4 := (bson_checked_field_typed __xal_var_m 7); (let __xal_var_elems := __xal_pb_0; (let __xal_var_peak := __xal_pb_1; (let __xal_var_first := __xal_pb_2; (let __xal_var_bins := __xal_pb_3; (let __xal_var_seen := __xal_pb_4; (bson_checked_store_typed (bson_checked_store_typed (bson_checked_store_typed (bson_checked_store_typed (bson_checked_store_typed __xal_var_m 3 (__xal_var_elems + 1)) 4 (if _h : __xal_var_dep > __xal_var_peak then __xal_var_dep else __xal_var_peak)) 5 (if _h : __xal_var_elems = 0 then __xal_var_tag else __xal_var_first)) 6 (__xal_var_bins + __xal_var_bytes)) 7 (aFxOrInt __xal_var_seen (bson_checked_feature_typed __xal_var_tag)))))))))))))

/-- Alien type: (m : List Int) -> (dep : Int) -> (z : Int) -> (index : Int) -> List Int -/
def bson_checked_push (__xal_var_m : AVal) (__xal_var_dep : AVal) (__xal_var_z : AVal) (__xal_var_index : AVal) : AVal :=
  (aGuardTy (aIsI64Vec __xal_var_m) __xal_var_m (aGuard (aIn61 __xal_var_dep) (aGuard (aIn61 __xal_var_z) (aGuard (aIn61 __xal_var_index) (let __xal_ret := (bson_checked_store (bson_checked_store __xal_var_m (aAdd (AVal.int 6) (aMul (AVal.int 2) __xal_var_dep)) __xal_var_z) (aAdd (AVal.int 7) (aMul (AVal.int 2) __xal_var_dep)) __xal_var_index); (aGuardTy (aIsI64Vec __xal_ret) __xal_ret __xal_ret))))))

@[simp] def bson_checked_push_typed (__xal_var_m : List Int) (__xal_var_dep : Int) (__xal_var_z : Int) (__xal_var_index : Int) : List Int :=
  (bson_checked_store_typed (bson_checked_store_typed __xal_var_m (6 + (2 * __xal_var_dep)) __xal_var_z) (7 + (2 * __xal_var_dep)) __xal_var_index)

/-- Alien type: (n : Int) -> (off : Int) -> (end_v : Int) -> (flags : Int) -> (cap : Int) -> (docs : Int) -> (elems : Int) -> Bool -/
def bson_checked_valid_p (__xal_var_n : AVal) (__xal_var_off : AVal) (__xal_var_end : AVal) (__xal_var_flags : AVal) (__xal_var_cap : AVal) (__xal_var_docs : AVal) (__xal_var_elems : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_off) (aGuard (aIn61 __xal_var_end) (aGuard (aIn61 __xal_var_flags) (aGuard (aIn61 __xal_var_cap) (aGuard (aIn61 __xal_var_docs) (aGuard (aIn61 __xal_var_elems) (if aTruth (aGe __xal_var_off (AVal.int 0)) then (if aTruth (aGe __xal_var_end __xal_var_off) then (if aTruth (aLe __xal_var_end __xal_var_n) then (if aTruth (bson_checked_between __xal_var_flags (AVal.int 0) (AVal.int 31)) then (if aTruth (aGe __xal_var_cap (AVal.int 0)) then (if aTruth (aGe __xal_var_docs (AVal.int 0)) then (aGe __xal_var_elems (AVal.int 0)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))))

@[simp] def bson_checked_valid_p_typed (__xal_var_n : Int) (__xal_var_off : Int) (__xal_var_end : Int) (__xal_var_flags : Int) (__xal_var_cap : Int) (__xal_var_docs : Int) (__xal_var_elems : Int) : Bool :=
  (if _h : __xal_var_off >= 0 then (if _h : __xal_var_end >= __xal_var_off then (if _h : __xal_var_end <= __xal_var_n then (if _h : (bson_checked_between_typed __xal_var_flags 0 31) then (if _h : __xal_var_cap >= 0 then (if _h : __xal_var_docs >= 0 then (decide (__xal_var_elems >= 0)) else false) else false) else false) else false) else false) else false)

/-- Alien type: (key_len : Int) -> (value_len : Int) -> Int -/
def bson_checked_bson_element_size (__xal_var_key_45_len : AVal) (__xal_var_value_45_len : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_key_45_len) (aGuard (aIn61 __xal_var_value_45_len) (aRet61 (if aTruth (if aTruth (bson_checked_between __xal_var_key_45_len (AVal.int 0) (AVal.int 268435454)) then (bson_checked_between __xal_var_value_45_len (AVal.int 0) (aSub (AVal.int 268435454) __xal_var_key_45_len)) else AVal.nil) then (aAdd (aAdd __xal_var_key_45_len __xal_var_value_45_len) (AVal.int 2)) else (AVal.int (-1))))))

@[simp] def bson_checked_bson_element_size_typed (__xal_var_key_45_len : Int) (__xal_var_value_45_len : Int) : Int :=
  (if _h : (if _h : (bson_checked_between_typed __xal_var_key_45_len 0 268435454) then (bson_checked_between_typed __xal_var_value_45_len 0 (268435454 - __xal_var_key_45_len)) else false) then ((__xal_var_key_45_len + __xal_var_value_45_len) + 2) else (-1))

/-- Alien type: (list_len : Int) -> Int -/
def bson_checked_bson_doc_size (__xal_var_list_45_len : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_list_45_len) (aRet61 (if aTruth (bson_checked_between __xal_var_list_45_len (AVal.int 0) (AVal.int 268435451)) then (aAdd __xal_var_list_45_len (AVal.int 5)) else (AVal.int (-1)))))

@[simp] def bson_checked_bson_doc_size_typed (__xal_var_list_45_len : Int) : Int :=
  (if _h : (bson_checked_between_typed __xal_var_list_45_len 0 268435451) then (__xal_var_list_45_len + 5) else (-1))

/-- Alien type: (out : List Int) -> (wp : Int) -> (n : Int) -> Bool -/
def bson_checked_fits_p (__xal_var_out : AVal) (__xal_var_wp : AVal) (__xal_var_n : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_out) __xal_var_out (aGuard (aIn61 __xal_var_wp) (aGuard (aIn61 __xal_var_n) (if aTruth (aGe __xal_var_n (AVal.int 0)) then (if aTruth (aGe __xal_var_wp (AVal.int 0)) then (if aTruth (aLe __xal_var_wp (aU8VecLen __xal_var_out)) then (aLe __xal_var_n (aSub (aU8VecLen __xal_var_out) __xal_var_wp)) else AVal.nil) else AVal.nil) else AVal.nil))))

@[simp] def bson_checked_fits_p_typed (__xal_var_out : List Int) (__xal_var_wp : Int) (__xal_var_n : Int) : Bool :=
  ((((decide (__xal_var_n >= 0)) && (decide (__xal_var_wp >= 0))) && (decide (__xal_var_wp <= (aU8VecLenTyped __xal_var_out)))) && (decide (__xal_var_n <= ((aU8VecLenTyped __xal_var_out) - __xal_var_wp))))

/-- Alien type: (out : List Int) -> (p : Int) -> (v : Int) -> List Int -/
def bson_checked_word (__xal_var_out : AVal) (__xal_var_p : AVal) (__xal_var_v : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_out) __xal_var_out (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_v) (let __xal_ret := (bson_checked_write_byte (bson_checked_write_byte (bson_checked_write_byte (bson_checked_write_byte __xal_var_out __xal_var_p (aMod __xal_var_v (AVal.int 256))) (aAdd __xal_var_p (AVal.int 1)) (aMod (aDiv __xal_var_v (AVal.int 256)) (AVal.int 256))) (aAdd __xal_var_p (AVal.int 2)) (aMod (aDiv __xal_var_v (AVal.int 65536)) (AVal.int 256))) (aAdd __xal_var_p (AVal.int 3)) (aMod (aDiv __xal_var_v (AVal.int 16777216)) (AVal.int 256))); (aGuardTy (aIsU8Vec __xal_ret) __xal_ret __xal_ret)))))

@[simp] def bson_checked_word_typed (__xal_var_out : List Int) (__xal_var_p : Int) (__xal_var_v : Int) : List Int :=
  (bson_checked_write_byte_typed (bson_checked_write_byte_typed (bson_checked_write_byte_typed (bson_checked_write_byte_typed __xal_var_out __xal_var_p (Int.fmod __xal_var_v 256)) (__xal_var_p + 1) (Int.fmod (Int.fdiv __xal_var_v 256) 256)) (__xal_var_p + 2) (Int.fmod (Int.fdiv __xal_var_v 65536) 256)) (__xal_var_p + 3) (Int.fmod (Int.fdiv __xal_var_v 16777216) 256))

/-- Alien type: (n : Int) -> List Int -/
def bson_checked_zeroed (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (let __xal_ret := (if aTruth (if aTruth (aGe __xal_var_n (AVal.int 0)) then (aLe __xal_var_n (AVal.int 268435456)) else AVal.nil) then (aU8VecMake __xal_var_n (AVal.int 0)) else (aU8VecMake (AVal.int 0) (AVal.int 0))); (aGuardTy (aIsU8Vec __xal_ret) __xal_ret __xal_ret)))

@[simp] def bson_checked_zeroed_typed (__xal_var_n : Int) : List Int :=
  (if _h : ((decide (__xal_var_n >= 0)) && (decide (__xal_var_n <= 268435456))) then (aU8VecMakeTyped __xal_var_n 0) else (aU8VecMakeTyped 0 0))

/-- Alien type: (wp : Int) -> (key : List Int) -> Int -/
def bson_checked_after (__xal_var_wp : AVal) (__xal_var_key : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_wp) (aGuardTy (aIsU8Vec __xal_var_key) __xal_var_key (aRet61 (aAdd (aAdd __xal_var_wp (AVal.int 2)) (aU8VecLen __xal_var_key)))))

@[simp] def bson_checked_after_typed (__xal_var_wp : Int) (__xal_var_key : List Int) : Int :=
  ((__xal_var_wp + 2) + (aU8VecLenTyped __xal_var_key))

/-- Alien type: (out : List Int) -> (wp : Int) -> List Int -/
def bson_checked_bson_encode_empty_doc_into (__xal_var_out : AVal) (__xal_var_wp : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_out) __xal_var_out (aGuard (aIn61 __xal_var_wp) (let __xal_ret := (if aTruth (bson_checked_fits_p __xal_var_out __xal_var_wp (AVal.int 5)) then (bson_checked_write_byte (bson_checked_word __xal_var_out __xal_var_wp (AVal.int 5)) (aAdd __xal_var_wp (AVal.int 4)) (AVal.int 0)) else __xal_var_out); (aGuardTy (aIsU8Vec __xal_ret) __xal_ret __xal_ret))))

@[simp] def bson_checked_bson_encode_empty_doc_into_typed (__xal_var_out : List Int) (__xal_var_wp : Int) : List Int :=
  (if _h : (bson_checked_fits_p_typed __xal_var_out __xal_var_wp 5) then (bson_checked_write_byte_typed (bson_checked_word_typed __xal_var_out __xal_var_wp 5) (__xal_var_wp + 4) 0) else __xal_var_out)

/-- Alien type: List Int -/
def bson_checked_bson_encode_empty_doc : AVal :=
  (let __xal_ret := (bson_checked_bson_encode_empty_doc_into (bson_checked_zeroed (AVal.int 5)) (AVal.int 0)); (aGuardTy (aIsU8Vec __xal_ret) __xal_ret __xal_ret))

@[simp] def bson_checked_bson_encode_empty_doc_typed : List Int :=
  (bson_checked_bson_encode_empty_doc_into_typed (bson_checked_zeroed_typed 5) 0)

mutual
/-- Alien type: (b : List Int) -> (p : Int) -> (e : Int) -> Int -/
def bson_checked_nul (fuel : Nat) (__xal_var_b : AVal) (__xal_var_p : AVal) (__xal_var_e : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_e) (aRet61 (if aTruth (aGe __xal_var_p __xal_var_e) then __xal_var_e else (if aTruth (aNumEq (bson_checked_load __xal_var_b __xal_var_p) (AVal.int 0)) then __xal_var_p else (bson_checked_nul fuel __xal_var_b (aAdd __xal_var_p (AVal.int 1)) __xal_var_e)))))))

/-- Alien type: (b : List Int) -> (p : Int) -> (e : Int) -> (left : Int) -> Bool -/
def bson_checked_chars_p (fuel : Nat) (__xal_var_b : AVal) (__xal_var_p : AVal) (__xal_var_e : AVal) (__xal_var_left : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_e) (aGuard (aIn61 __xal_var_left) (if aTruth (aGe __xal_var_p __xal_var_e) then aTrue else (if aTruth (aLe __xal_var_left (AVal.int 0)) then AVal.nil else (let __xal_var_n := (bson_checked_width (bson_checked_load __xal_var_b __xal_var_p) (bson_checked_load __xal_var_b (aAdd __xal_var_p (AVal.int 1))) (bson_checked_load __xal_var_b (aAdd __xal_var_p (AVal.int 2))) (bson_checked_load __xal_var_b (aAdd __xal_var_p (AVal.int 3)))); (if aTruth (aGt __xal_var_n (AVal.int 0)) then (bson_checked_chars_p fuel __xal_var_b (aAdd __xal_var_p __xal_var_n) __xal_var_e (aSub __xal_var_left (AVal.int 1))) else AVal.nil))))))))

/-- Alien type: (b : List Int) -> (p : Int) -> (e : Int) -> Bool -/
def bson_checked_utf8_p (fuel : Nat) (__xal_var_b : AVal) (__xal_var_p : AVal) (__xal_var_e : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_e) (bson_checked_chars_p fuel __xal_var_b __xal_var_p __xal_var_e (aU8VecLen __xal_var_b)))))

/-- Alien type: (b : List Int) -> (p : Int) -> (e : Int) -> (n : Int) -> Bool -/
def bson_checked_index_p (fuel : Nat) (__xal_var_b : AVal) (__xal_var_p : AVal) (__xal_var_e : AVal) (__xal_var_n : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_e) (aGuard (aIn61 __xal_var_n) (if aTruth (aLt __xal_var_p __xal_var_e) then (if aTruth (aNumEq (bson_checked_load __xal_var_b (aSub __xal_var_e (AVal.int 1))) (aAdd (AVal.int 48) (aMod __xal_var_n (AVal.int 10)))) then (if aTruth (aLt __xal_var_n (AVal.int 10)) then (aNumEq (aSub __xal_var_e __xal_var_p) (AVal.int 1)) else (bson_checked_index_p fuel __xal_var_b __xal_var_p (aSub __xal_var_e (AVal.int 1)) (aDiv __xal_var_n (AVal.int 10)))) else AVal.nil) else AVal.nil)))))

/-- Alien type: (b : List Int) -> (p : Int) -> (e : Int) -> (last : Int) -> Bool -/
def bson_checked_options_p (fuel : Nat) (__xal_var_b : AVal) (__xal_var_p : AVal) (__xal_var_e : AVal) (__xal_var_last : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_e) (aGuard (aIn61 __xal_var_last) (if aTruth (aGe __xal_var_p __xal_var_e) then aTrue else (let __xal_var_c := (bson_checked_load __xal_var_b __xal_var_p); (if aTruth (aGt __xal_var_c __xal_var_last) then (if aTruth (let __xal_or := (aNumEq __xal_var_c (AVal.int 105)); if aTruth __xal_or then __xal_or else (let __xal_or := (aNumEq __xal_var_c (AVal.int 108)); if aTruth __xal_or then __xal_or else (let __xal_or := (aNumEq __xal_var_c (AVal.int 109)); if aTruth __xal_or then __xal_or else (let __xal_or := (aNumEq __xal_var_c (AVal.int 115)); if aTruth __xal_or then __xal_or else (let __xal_or := (aNumEq __xal_var_c (AVal.int 117)); if aTruth __xal_or then __xal_or else (aNumEq __xal_var_c (AVal.int 120))))))) then (bson_checked_options_p fuel __xal_var_b (aAdd __xal_var_p (AVal.int 1)) __xal_var_e __xal_var_c) else AVal.nil) else AVal.nil)))))))

/-- Alien type: (b : List Int) -> (p : Int) -> (z : Int) -> (f : Int) -> Int -/
def bson_checked_cstring (fuel : Nat) (__xal_var_b : AVal) (__xal_var_p : AVal) (__xal_var_z : AVal) (__xal_var_f : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_z) (aGuard (aIn61 __xal_var_f) (aRet61 (let __xal_var_q := (bson_checked_nul fuel __xal_var_b __xal_var_p __xal_var_z); (if aTruth (aNot (aLt __xal_var_q __xal_var_z)) then (AVal.int (-5)) else (if aTruth (if aTruth (bson_checked_enabled_p __xal_var_f (AVal.int 1)) then (aNot (bson_checked_utf8_p fuel __xal_var_b __xal_var_p __xal_var_q)) else AVal.nil) then (AVal.int (-11)) else (aAdd __xal_var_q (AVal.int 1))))))))))

/-- Alien type: (b : List Int) -> (p : Int) -> (z : Int) -> (f : Int) -> Int -/
def bson_checked_text (fuel : Nat) (__xal_var_b : AVal) (__xal_var_p : AVal) (__xal_var_z : AVal) (__xal_var_f : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_z) (aGuard (aIn61 __xal_var_f) (aRet61 (let __xal_var_n := (bson_checked_int32 __xal_var_b __xal_var_p); (let __xal_var_e := (aAdd (aAdd __xal_var_p (AVal.int 3)) __xal_var_n); (if aTruth (let __xal_or := (aLt __xal_var_n (AVal.int 1)); if aTruth __xal_or then __xal_or else (aGe __xal_var_e __xal_var_z)) then (AVal.int (-4)) else (if aTruth (aNot (aNumEq (bson_checked_load __xal_var_b __xal_var_e) (AVal.int 0))) then (AVal.int (-5)) else (if aTruth (if aTruth (bson_checked_enabled_p __xal_var_f (AVal.int 1)) then (aNot (bson_checked_utf8_p fuel __xal_var_b (aAdd __xal_var_p (AVal.int 4)) __xal_var_e)) else AVal.nil) then (AVal.int (-11)) else (aAdd __xal_var_e (AVal.int 1))))))))))))

/-- Alien type: (b : List Int) -> (p : Int) -> (z : Int) -> (f : Int) -> Int -/
def bson_checked_regex (fuel : Nat) (__xal_var_b : AVal) (__xal_var_p : AVal) (__xal_var_z : AVal) (__xal_var_f : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_z) (aGuard (aIn61 __xal_var_f) (aRet61 (let __xal_var_q := (bson_checked_cstring fuel __xal_var_b __xal_var_p __xal_var_z __xal_var_f); (if aTruth (aLt __xal_var_q (AVal.int 0)) then __xal_var_q else (let __xal_var_r := (bson_checked_cstring fuel __xal_var_b __xal_var_q __xal_var_z __xal_var_f); (if aTruth (aLt __xal_var_r (AVal.int 0)) then __xal_var_r else (if aTruth (if aTruth (bson_checked_enabled_p __xal_var_f (AVal.int 16)) then (aNot (bson_checked_options_p fuel __xal_var_b __xal_var_q (aSub __xal_var_r (AVal.int 1)) (AVal.int 0))) else AVal.nil) then (AVal.int (-10)) else __xal_var_r))))))))))

/-- Alien type: (b : List Int) -> (p : Int) -> (z : Int) -> (f : Int) -> Int -/
def bson_checked_scoped (fuel : Nat) (__xal_var_b : AVal) (__xal_var_p : AVal) (__xal_var_z : AVal) (__xal_var_f : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_z) (aGuard (aIn61 __xal_var_f) (aRet61 (let __xal_var_e := (aAdd __xal_var_p (bson_checked_int32 __xal_var_b __xal_var_p)); (if aTruth (aGt __xal_var_e __xal_var_z) then (AVal.int (-4)) else (let __xal_var_q := (bson_checked_text fuel __xal_var_b (aAdd __xal_var_p (AVal.int 4)) (aSub __xal_var_e (AVal.int 5)) __xal_var_f); (if aTruth (aLt __xal_var_q (AVal.int 0)) then __xal_var_q else (if aTruth (aNumEq (bson_checked_int32 __xal_var_b __xal_var_q) (aSub __xal_var_e __xal_var_q)) then __xal_var_q else (AVal.int (-4))))))))))))

/-- Alien type: (b : List Int) -> (tag : Int) -> (p : Int) -> (z : Int) -> (f : Int) -> Int -/
def bson_checked_value (fuel : Nat) (__xal_var_b : AVal) (__xal_var_tag : AVal) (__xal_var_p : AVal) (__xal_var_z : AVal) (__xal_var_f : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_tag) (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_z) (aGuard (aIn61 __xal_var_f) (aRet61 (if aTruth (let __xal_or := (aNumEq __xal_var_tag (AVal.int 3)); if aTruth __xal_or then __xal_or else (aNumEq __xal_var_tag (AVal.int 4))) then (if aTruth (aLt (bson_checked_size __xal_var_b __xal_var_p __xal_var_z (aSub __xal_var_z __xal_var_p)) (AVal.int 0)) then (AVal.int (-4)) else __xal_var_p) else (if aTruth (let __xal_or := (aNumEq __xal_var_tag (AVal.int 2)); if aTruth __xal_or then __xal_or else (let __xal_or := (aNumEq __xal_var_tag (AVal.int 13)); if aTruth __xal_or then __xal_or else (aNumEq __xal_var_tag (AVal.int 14)))) then (bson_checked_text fuel __xal_var_b __xal_var_p __xal_var_z __xal_var_f) else (if aTruth (aNumEq __xal_var_tag (AVal.int 5)) then (bson_checked_binary __xal_var_b __xal_var_p __xal_var_z __xal_var_f) else (if aTruth (aNumEq __xal_var_tag (AVal.int 11)) then (bson_checked_regex fuel __xal_var_b __xal_var_p __xal_var_z __xal_var_f) else (if aTruth (aNumEq __xal_var_tag (AVal.int 12)) then (bson_checked_skip (bson_checked_text fuel __xal_var_b __xal_var_p __xal_var_z __xal_var_f) (AVal.int 12) __xal_var_z) else (if aTruth (aNumEq __xal_var_tag (AVal.int 15)) then (bson_checked_scoped fuel __xal_var_b __xal_var_p __xal_var_z __xal_var_f) else (if aTruth (if aTruth (aNumEq __xal_var_tag (AVal.int 8)) then (if aTruth (aLt __xal_var_p __xal_var_z) then (aGt (bson_checked_load __xal_var_b __xal_var_p) (AVal.int 1)) else AVal.nil) else AVal.nil) then (AVal.int (-13)) else (if aTruth (if aTruth (aNumEq __xal_var_tag (AVal.int 1)) then (if aTruth (aLe (aAdd __xal_var_p (AVal.int 8)) __xal_var_z) then (if aTruth (bson_checked_enabled_p __xal_var_f (AVal.int 8)) then (bson_checked_nonfinite_p __xal_var_b __xal_var_p) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int (-10)) else (bson_checked_skip __xal_var_p (bson_checked_fixed __xal_var_tag) __xal_var_z)))))))))))))))

/-- Alien type: (b : List Int) -> (p : Int) -> (z : Int) -> (index : Int) -> (f : Int) -> Int -/
def bson_checked_header (fuel : Nat) (__xal_var_b : AVal) (__xal_var_p : AVal) (__xal_var_z : AVal) (__xal_var_index : AVal) (__xal_var_f : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_z) (aGuard (aIn61 __xal_var_index) (aGuard (aIn61 __xal_var_f) (aRet61 (let __xal_var_err := (bson_checked_kind (bson_checked_load __xal_var_b __xal_var_p) __xal_var_f); (if aTruth (aLt __xal_var_err (AVal.int 0)) then __xal_var_err else (let __xal_var_q := (bson_checked_cstring fuel __xal_var_b (aAdd __xal_var_p (AVal.int 1)) __xal_var_z __xal_var_f); (if aTruth (if aTruth (aGe __xal_var_q (AVal.int 0)) then (if aTruth (aGe __xal_var_index (AVal.int 0)) then (if aTruth (bson_checked_enabled_p __xal_var_f (AVal.int 2)) then (aNot (bson_checked_index_p fuel __xal_var_b (aAdd __xal_var_p (AVal.int 1)) (aSub __xal_var_q (AVal.int 1)) __xal_var_index)) else AVal.nil) else AVal.nil) else AVal.nil) then (AVal.int (-12)) else __xal_var_q))))))))))

/-- Alien type: (b : List Int) -> (p : Int) -> (z : Int) -> (index : Int) -> (dep : Int) -> (f : Int) -> (max_elems : Int) -> (max_depth : Int) -> (m : List Int) -> (fuel_v : Int) -> List Int -/
def bson_checked_walk (fuel : Nat) (__xal_var_b : AVal) (__xal_var_p : AVal) (__xal_var_z : AVal) (__xal_var_index : AVal) (__xal_var_dep : AVal) (__xal_var_f : AVal) (__xal_var_max_45_elems : AVal) (__xal_var_max_45_depth : AVal) (__xal_var_m : AVal) (__xal_var_fuel : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_z) (aGuard (aIn61 __xal_var_index) (aGuard (aIn61 __xal_var_dep) (aGuard (aIn61 __xal_var_f) (aGuard (aIn61 __xal_var_max_45_elems) (aGuard (aIn61 __xal_var_max_45_depth) (aGuardTy (aIsI64Vec __xal_var_m) __xal_var_m (aGuard (aIn61 __xal_var_fuel) (let __xal_ret := (if aTruth (aLe __xal_var_fuel (AVal.int 0)) then (bson_checked_store __xal_var_m (AVal.int 0) (AVal.int (-2))) else (if aTruth (aGe __xal_var_p __xal_var_z) then (if aTruth (aNot (aNumEq (bson_checked_load __xal_var_b __xal_var_z) (AVal.int 0))) then (bson_checked_store __xal_var_m (AVal.int 0) (AVal.int (-5))) else (if aTruth (aLe __xal_var_dep (AVal.int 1)) then (bson_checked_store __xal_var_m (AVal.int 0) (aAdd __xal_var_z (AVal.int 1))) else ((fun __xal_var_up __xal_var_next => (bson_checked_walk fuel __xal_var_b (aAdd __xal_var_z (AVal.int 1)) __xal_var_up __xal_var_next (aSub __xal_var_dep (AVal.int 1)) __xal_var_f __xal_var_max_45_elems __xal_var_max_45_depth __xal_var_m (aSub __xal_var_fuel (AVal.int 1)))) (bson_checked_field __xal_var_m (aAdd (AVal.int 4) (aMul (AVal.int 2) __xal_var_dep))) (bson_checked_field __xal_var_m (aAdd (AVal.int 5) (aMul (AVal.int 2) __xal_var_dep)))))) else (if aTruth (aGe (bson_checked_field __xal_var_m (AVal.int 3)) __xal_var_max_45_elems) then (bson_checked_store __xal_var_m (AVal.int 0) (AVal.int (-8))) else (let __xal_var_tag := (bson_checked_load __xal_var_b __xal_var_p); (let __xal_var_q := (bson_checked_header fuel __xal_var_b __xal_var_p __xal_var_z __xal_var_index __xal_var_f); (let __xal_var_r := (if aTruth (aLt __xal_var_q (AVal.int 0)) then __xal_var_q else (bson_checked_value fuel __xal_var_b __xal_var_tag __xal_var_q __xal_var_z __xal_var_f)); (let __xal_var_next := (if aTruth (aLt __xal_var_index (AVal.int 0)) then __xal_var_index else (aAdd __xal_var_index (AVal.int 1))); (if aTruth (aLt __xal_var_r (AVal.int 0)) then (bson_checked_store __xal_var_m (AVal.int 0) __xal_var_r) else (if aTruth (aNot (let __xal_or := (aNumEq __xal_var_tag (AVal.int 3)); if aTruth __xal_or then __xal_or else (let __xal_or := (aNumEq __xal_var_tag (AVal.int 4)); if aTruth __xal_or then __xal_or else (aNumEq __xal_var_tag (AVal.int 15))))) then (bson_checked_walk fuel __xal_var_b __xal_var_r __xal_var_z __xal_var_next __xal_var_dep __xal_var_f __xal_var_max_45_elems __xal_var_max_45_depth (bson_checked_tally __xal_var_m __xal_var_tag __xal_var_dep (if aTruth (aNumEq __xal_var_tag (AVal.int 5)) then (bson_checked_int32 __xal_var_b __xal_var_q) else (AVal.int 0))) (aSub __xal_var_fuel (AVal.int 1))) else (if aTruth (aGe __xal_var_dep __xal_var_max_45_depth) then (bson_checked_store __xal_var_m (AVal.int 0) (AVal.int (-9))) else (bson_checked_walk fuel __xal_var_b (aAdd __xal_var_r (AVal.int 4)) (aSub (aAdd __xal_var_r (bson_checked_int32 __xal_var_b __xal_var_r)) (AVal.int 1)) (if aTruth (aNumEq __xal_var_tag (AVal.int 4)) then (AVal.int 0) else (AVal.int (-1))) (aAdd __xal_var_dep (AVal.int 1)) __xal_var_f __xal_var_max_45_elems __xal_var_max_45_depth (bson_checked_push (bson_checked_tally __xal_var_m __xal_var_tag (aAdd __xal_var_dep (AVal.int 1)) (AVal.int 0)) __xal_var_dep __xal_var_z __xal_var_next) (aSub __xal_var_fuel (AVal.int 1))))))))))))); (aGuardTy (aIsI64Vec __xal_ret) __xal_ret __xal_ret))))))))))))

/-- Alien type: (b : List Int) -> (off : Int) -> (p : Int) -> (e : Int) -> (f : Int) -> (cap : Int) -> (max_elems : Int) -> (max_depth : Int) -> (m : List Int) -> List Int -/
def bson_checked_document (fuel : Nat) (__xal_var_b : AVal) (__xal_var_off : AVal) (__xal_var_p : AVal) (__xal_var_e : AVal) (__xal_var_f : AVal) (__xal_var_cap : AVal) (__xal_var_max_45_elems : AVal) (__xal_var_max_45_depth : AVal) (__xal_var_m : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_off) (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_e) (aGuard (aIn61 __xal_var_f) (aGuard (aIn61 __xal_var_cap) (aGuard (aIn61 __xal_var_max_45_elems) (aGuard (aIn61 __xal_var_max_45_depth) (aGuardTy (aIsI64Vec __xal_var_m) __xal_var_m (let __xal_ret := ((fun __xal_var_docs __xal_var_used __xal_var_elems __xal_var_peak __xal_var_first __xal_var_bins __xal_var_seen __xal_var_n => (if aTruth (aLt __xal_var_n (AVal.int 0)) then (bson_checked_store __xal_var_m (AVal.int 0) __xal_var_n) else (let __xal_var_a := (bson_checked_walk fuel __xal_var_b (aAdd __xal_var_p (AVal.int 4)) (aSub (aAdd __xal_var_p __xal_var_n) (AVal.int 1)) (AVal.int (-1)) (AVal.int 1) __xal_var_f __xal_var_max_45_elems __xal_var_max_45_depth (bson_checked_store __xal_var_m (AVal.int 4) (if aTruth (aLt __xal_var_peak (AVal.int 1)) then (AVal.int 1) else __xal_var_peak)) __xal_var_n); (let __xal_var_q := (bson_checked_field __xal_var_a (AVal.int 0)); (if aTruth (aLt __xal_var_q (AVal.int 0)) then (bson_checked_record __xal_var_a __xal_var_q __xal_var_docs __xal_var_used __xal_var_elems __xal_var_peak __xal_var_first __xal_var_bins __xal_var_seen) else (bson_checked_store (bson_checked_store (bson_checked_store __xal_var_a (AVal.int 0) (AVal.int 0)) (AVal.int 1) (aAdd __xal_var_docs (AVal.int 1))) (AVal.int 2) (aSub __xal_var_q __xal_var_off))))))) (bson_checked_field __xal_var_m (AVal.int 1)) (bson_checked_field __xal_var_m (AVal.int 2)) (bson_checked_field __xal_var_m (AVal.int 3)) (bson_checked_field __xal_var_m (AVal.int 4)) (bson_checked_field __xal_var_m (AVal.int 5)) (bson_checked_field __xal_var_m (AVal.int 6)) (bson_checked_field __xal_var_m (AVal.int 7)) (bson_checked_size __xal_var_b __xal_var_p __xal_var_e __xal_var_cap)); (aGuardTy (aIsI64Vec __xal_ret) __xal_ret __xal_ret)))))))))))

/-- Alien type: (b : List Int) -> (off : Int) -> (p : Int) -> (e : Int) -> (f : Int) -> (cap : Int) -> (max_docs : Int) -> (max_elems : Int) -> (max_depth : Int) -> (m : List Int) -> (fuel_v : Int) -> List Int -/
def bson_checked_stream (fuel : Nat) (__xal_var_b : AVal) (__xal_var_off : AVal) (__xal_var_p : AVal) (__xal_var_e : AVal) (__xal_var_f : AVal) (__xal_var_cap : AVal) (__xal_var_max_45_docs : AVal) (__xal_var_max_45_elems : AVal) (__xal_var_max_45_depth : AVal) (__xal_var_m : AVal) (__xal_var_fuel : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_off) (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_e) (aGuard (aIn61 __xal_var_f) (aGuard (aIn61 __xal_var_cap) (aGuard (aIn61 __xal_var_max_45_docs) (aGuard (aIn61 __xal_var_max_45_elems) (aGuard (aIn61 __xal_var_max_45_depth) (aGuardTy (aIsI64Vec __xal_var_m) __xal_var_m (aGuard (aIn61 __xal_var_fuel) (let __xal_ret := (if aTruth (aGe __xal_var_p __xal_var_e) then __xal_var_m else (if aTruth (aGe (bson_checked_field __xal_var_m (AVal.int 1)) __xal_var_max_45_docs) then (bson_checked_store __xal_var_m (AVal.int 0) (AVal.int (-7))) else (if aTruth (aLe __xal_var_fuel (AVal.int 0)) then (bson_checked_store __xal_var_m (AVal.int 0) (AVal.int (-2))) else (let __xal_var_a := (bson_checked_document fuel __xal_var_b __xal_var_off __xal_var_p __xal_var_e __xal_var_f __xal_var_cap __xal_var_max_45_elems __xal_var_max_45_depth __xal_var_m); (let __xal_var_rc := (bson_checked_field __xal_var_a (AVal.int 0)); (let __xal_var_q := (bson_checked_field __xal_var_a (AVal.int 2)); (if aTruth (aLt __xal_var_rc (AVal.int 0)) then __xal_var_a else (bson_checked_stream fuel __xal_var_b __xal_var_off (aAdd __xal_var_off __xal_var_q) __xal_var_e __xal_var_f __xal_var_cap __xal_var_max_45_docs __xal_var_max_45_elems __xal_var_max_45_depth __xal_var_a (aSub __xal_var_fuel (AVal.int 1)))))))))); (aGuardTy (aIsI64Vec __xal_ret) __xal_ret __xal_ret)))))))))))))

/-- Alien type: (b : List Int) -> (out : List Int) -> (p : Int) -> (i : Int) -> (left : Int) -> List Int -/
def bson_checked_copy (fuel : Nat) (__xal_var_b : AVal) (__xal_var_out : AVal) (__xal_var_p : AVal) (__xal_var_i : AVal) (__xal_var_left : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuardTy (aIsU8Vec __xal_var_out) __xal_var_out (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_i) (aGuard (aIn61 __xal_var_left) (let __xal_ret := (if aTruth (aLe __xal_var_left (AVal.int 0)) then __xal_var_out else (bson_checked_copy fuel __xal_var_b (bson_checked_write_byte __xal_var_out __xal_var_p (bson_checked_load __xal_var_b __xal_var_i)) (aAdd __xal_var_p (AVal.int 1)) (aAdd __xal_var_i (AVal.int 1)) (aSub __xal_var_left (AVal.int 1)))); (aGuardTy (aIsU8Vec __xal_ret) __xal_ret __xal_ret)))))))

/-- Alien type: (b : List Int) -> (p : Int) -> (z : Int) -> (f : Int) -> (fuel_v : Int) -> Int -/
def bson_checked_flat_ok (fuel : Nat) (__xal_var_b : AVal) (__xal_var_p : AVal) (__xal_var_z : AVal) (__xal_var_f : AVal) (__xal_var_fuel : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_z) (aGuard (aIn61 __xal_var_f) (aGuard (aIn61 __xal_var_fuel) (aRet61 (if aTruth (aGe __xal_var_p __xal_var_z) then (AVal.int 1) else (if aTruth (aLe __xal_var_fuel (AVal.int 0)) then (AVal.int 0) else (let __xal_var_tag := (bson_checked_load __xal_var_b __xal_var_p); (let __xal_var_q := (bson_checked_header fuel __xal_var_b __xal_var_p __xal_var_z (AVal.int (-1)) __xal_var_f); (let __xal_var_r := (if aTruth (aLt __xal_var_q (AVal.int 0)) then __xal_var_q else (bson_checked_value fuel __xal_var_b __xal_var_tag __xal_var_q __xal_var_z __xal_var_f)); (if aTruth (aLt __xal_var_r (AVal.int 0)) then (AVal.int 0) else (if aTruth (let __xal_or := (aNumEq __xal_var_tag (AVal.int 3)); if aTruth __xal_or then __xal_or else (let __xal_or := (aNumEq __xal_var_tag (AVal.int 4)); if aTruth __xal_or then __xal_or else (aNumEq __xal_var_tag (AVal.int 15)))) then (AVal.int 2) else (bson_checked_flat_ok fuel __xal_var_b __xal_var_r __xal_var_z __xal_var_f (aSub __xal_var_fuel (AVal.int 1))))))))))))))))

end

/-- Alien type: (b : List Int) -> (off : Int) -> (end_v : Int) -> (flags : Int) -> (max_doc_bytes : Int) -> (max_docs : Int) -> (max_elems : Int) -> (max_depth : Int) -> (m : List Int) -> List Int -/
def bson_checked_bson_validate_into (fuel : Nat) (__xal_var_b : AVal) (__xal_var_off : AVal) (__xal_var_end : AVal) (__xal_var_flags : AVal) (__xal_var_max_45_doc_45_bytes : AVal) (__xal_var_max_45_docs : AVal) (__xal_var_max_45_elems : AVal) (__xal_var_max_45_depth : AVal) (__xal_var_m : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_off) (aGuard (aIn61 __xal_var_end) (aGuard (aIn61 __xal_var_flags) (aGuard (aIn61 __xal_var_max_45_doc_45_bytes) (aGuard (aIn61 __xal_var_max_45_docs) (aGuard (aIn61 __xal_var_max_45_elems) (aGuard (aIn61 __xal_var_max_45_depth) (aGuardTy (aIsI64Vec __xal_var_m) __xal_var_m (let __xal_ret := (let __xal_var_need := (bson_checked_slots __xal_var_max_45_depth); (if aTruth (aLt (aI64VecLen __xal_var_m) (AVal.int 8)) then (bson_checked_store __xal_var_m (AVal.int 0) (AVal.int (-1))) else (if aTruth (let __xal_or := (aLt __xal_var_need (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aLt (aI64VecLen __xal_var_m) __xal_var_need); if aTruth __xal_or then __xal_or else (aNot (bson_checked_valid_p (aU8VecLen __xal_var_b) __xal_var_off __xal_var_end __xal_var_flags __xal_var_max_45_doc_45_bytes __xal_var_max_45_docs __xal_var_max_45_elems)))) then (bson_checked_record __xal_var_m (AVal.int (-1)) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0)) else (bson_checked_stream fuel __xal_var_b __xal_var_off __xal_var_off __xal_var_end __xal_var_flags __xal_var_max_45_doc_45_bytes __xal_var_max_45_docs __xal_var_max_45_elems __xal_var_max_45_depth (bson_checked_record __xal_var_m (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 0)) (aSub __xal_var_end __xal_var_off))))); (aGuardTy (aIsI64Vec __xal_ret) __xal_ret __xal_ret)))))))))))

/-- Alien type: (b : List Int) -> (off : Int) -> (end_v : Int) -> (flags : Int) -> (max_doc_bytes : Int) -> (max_docs : Int) -> (max_elems : Int) -> (max_depth : Int) -> List Int -/
def bson_checked_bson_validate (fuel : Nat) (__xal_var_b : AVal) (__xal_var_off : AVal) (__xal_var_end : AVal) (__xal_var_flags : AVal) (__xal_var_max_45_doc_45_bytes : AVal) (__xal_var_max_45_docs : AVal) (__xal_var_max_45_elems : AVal) (__xal_var_max_45_depth : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_off) (aGuard (aIn61 __xal_var_end) (aGuard (aIn61 __xal_var_flags) (aGuard (aIn61 __xal_var_max_45_doc_45_bytes) (aGuard (aIn61 __xal_var_max_45_docs) (aGuard (aIn61 __xal_var_max_45_elems) (aGuard (aIn61 __xal_var_max_45_depth) (let __xal_ret := (let __xal_var_w := (bson_checked_bson_validate_into fuel __xal_var_b __xal_var_off __xal_var_end __xal_var_flags __xal_var_max_45_doc_45_bytes __xal_var_max_45_docs __xal_var_max_45_elems __xal_var_max_45_depth (bson_checked_bson_meta_new __xal_var_max_45_depth)); (bson_checked_record (aI64VecMake (AVal.int 8) (AVal.int 0)) (bson_checked_field __xal_var_w (AVal.int 0)) (bson_checked_field __xal_var_w (AVal.int 1)) (bson_checked_field __xal_var_w (AVal.int 2)) (bson_checked_field __xal_var_w (AVal.int 3)) (bson_checked_field __xal_var_w (AVal.int 4)) (bson_checked_field __xal_var_w (AVal.int 5)) (bson_checked_field __xal_var_w (AVal.int 6)) (bson_checked_field __xal_var_w (AVal.int 7)))); (aGuardTy (aIsI64Vec __xal_ret) __xal_ret __xal_ret))))))))))

/-- Alien type: (key : List Int) -> (value_len : Int) -> Int -/
def bson_checked_keyed (fuel : Nat) (__xal_var_key : AVal) (__xal_var_value_45_len : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_key) __xal_var_key (aGuard (aIn61 __xal_var_value_45_len) (aRet61 (let __xal_var_n := (aU8VecLen __xal_var_key); (if aTruth (if aTruth (aNumEq (bson_checked_nul fuel __xal_var_key (AVal.int 0) __xal_var_n) __xal_var_n) then (bson_checked_utf8_p fuel __xal_var_key (AVal.int 0) __xal_var_n) else AVal.nil) then (bson_checked_bson_element_size __xal_var_n __xal_var_value_45_len) else (AVal.int (-1)))))))

/-- Alien type: (key : List Int) -> (v : Int) -> Int -/
def bson_checked_bson_kv_int32_size (fuel : Nat) (__xal_var_key : AVal) (__xal_var_v : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_key) __xal_var_key (aGuard (aIn61 __xal_var_v) (aRet61 (if aTruth (bson_checked_between __xal_var_v (AVal.int (-2147483648)) (AVal.int 2147483647)) then (bson_checked_keyed fuel __xal_var_key (AVal.int 4)) else (AVal.int (-1))))))

/-- Alien type: (key : List Int) -> (hi : Int) -> (lo : Int) -> Int -/
def bson_checked_bson_kv_int64_size (fuel : Nat) (__xal_var_key : AVal) (__xal_var_hi : AVal) (__xal_var_lo : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_key) __xal_var_key (aGuard (aIn61 __xal_var_hi) (aGuard (aIn61 __xal_var_lo) (aRet61 (if aTruth (if aTruth (bson_checked_between __xal_var_hi (AVal.int (-2147483648)) (AVal.int 2147483647)) then (bson_checked_between __xal_var_lo (AVal.int 0) (AVal.int 4294967295)) else AVal.nil) then (bson_checked_keyed fuel __xal_var_key (AVal.int 8)) else (AVal.int (-1)))))))

/-- Alien type: (key : List Int) -> (v : Int) -> Int -/
def bson_checked_bson_kv_bool_size (fuel : Nat) (__xal_var_key : AVal) (__xal_var_v : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_key) __xal_var_key (aGuard (aIn61 __xal_var_v) (aRet61 (if aTruth (bson_checked_between __xal_var_v (AVal.int 0) (AVal.int 1)) then (bson_checked_keyed fuel __xal_var_key (AVal.int 1)) else (AVal.int (-1))))))

/-- Alien type: (key : List Int) -> (s : List Int) -> Int -/
def bson_checked_bson_kv_str_size (fuel : Nat) (__xal_var_key : AVal) (__xal_var_s : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_key) __xal_var_key (aGuardTy (aIsU8Vec __xal_var_s) __xal_var_s (aRet61 (if aTruth (bson_checked_utf8_p fuel __xal_var_s (AVal.int 0) (aU8VecLen __xal_var_s)) then (bson_checked_keyed fuel __xal_var_key (aAdd (aU8VecLen __xal_var_s) (AVal.int 5))) else (AVal.int (-1))))))

/-- Alien type: (key : List Int) -> (sub : Int) -> (d : List Int) -> Int -/
def bson_checked_bson_kv_bin_size (fuel : Nat) (__xal_var_key : AVal) (__xal_var_sub : AVal) (__xal_var_d : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_key) __xal_var_key (aGuard (aIn61 __xal_var_sub) (aGuardTy (aIsU8Vec __xal_var_d) __xal_var_d (aRet61 (if aTruth (if aTruth (bson_checked_between __xal_var_sub (AVal.int 0) (AVal.int 255)) then (if aTruth (aNot (aNumEq __xal_var_sub (AVal.int 2))) then (if aTruth (aNot (bson_checked_between __xal_var_sub (AVal.int 10) (AVal.int 127))) then (let __xal_or := (aNot (bson_checked_between __xal_var_sub (AVal.int 3) (AVal.int 4))); if aTruth __xal_or then __xal_or else (aNumEq (aU8VecLen __xal_var_d) (AVal.int 16))) else AVal.nil) else AVal.nil) else AVal.nil) then (bson_checked_keyed fuel __xal_var_key (aAdd (aU8VecLen __xal_var_d) (AVal.int 5))) else (AVal.int (-1)))))))

/-- Alien type: (key : List Int) -> Int -/
def bson_checked_bson_kv_null_size (fuel : Nat) (__xal_var_key : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_key) __xal_var_key (aRet61 (bson_checked_keyed fuel __xal_var_key (AVal.int 0))))

/-- Alien type: (elements : List Int) -> (total : Int) -> Bool -/
def bson_checked_nested_ok_p (fuel : Nat) (__xal_var_elements : AVal) (__xal_var_total : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_elements) __xal_var_elements (aGuard (aIn61 __xal_var_total) (let __xal_var_n := (aU8VecLen __xal_var_elements); (let __xal_var_z := (bson_checked_zeroed __xal_var_total); (let __xal_var_doc := (bson_checked_write_byte (bson_checked_copy fuel __xal_var_elements (bson_checked_word __xal_var_z (AVal.int 0) __xal_var_total) (AVal.int 4) (AVal.int 0) __xal_var_n) (aAdd (AVal.int 4) __xal_var_n) (AVal.int 0)); (let __xal_var_meta := (bson_checked_bson_validate_into fuel __xal_var_doc (AVal.int 0) __xal_var_total (AVal.int 31) __xal_var_total (AVal.int 1) __xal_var_total (AVal.int 1024) (bson_checked_bson_meta_new (AVal.int 1024))); (aNumEq (bson_checked_bson_meta_rc __xal_var_meta) (AVal.int 0))))))))

/-- Alien type: (elements : List Int) -> Int -/
def bson_checked_wrap_size (fuel : Nat) (__xal_var_elements : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_elements) __xal_var_elements (aRet61 (let __xal_var_n := (aU8VecLen __xal_var_elements); (let __xal_var_total := (bson_checked_bson_doc_size __xal_var_n); (if aTruth (aLt __xal_var_total (AVal.int 0)) then (AVal.int (-1)) else (let __xal_var_k := (bson_checked_flat_ok fuel __xal_var_elements (AVal.int 0) __xal_var_n (AVal.int 31) __xal_var_n); (if aTruth (aNumEq __xal_var_k (AVal.int 1)) then __xal_var_total else (if aTruth (if aTruth (aNumEq __xal_var_k (AVal.int 2)) then (bson_checked_nested_ok_p fuel __xal_var_elements __xal_var_total) else AVal.nil) then __xal_var_total else (AVal.int (-1))))))))))

/-- Alien type: (out : List Int) -> (wp : Int) -> (tag : Int) -> (key : List Int) -> List Int -/
def bson_checked_open (fuel : Nat) (__xal_var_out : AVal) (__xal_var_wp : AVal) (__xal_var_tag : AVal) (__xal_var_key : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_out) __xal_var_out (aGuard (aIn61 __xal_var_wp) (aGuard (aIn61 __xal_var_tag) (aGuardTy (aIsU8Vec __xal_var_key) __xal_var_key (let __xal_ret := (let __xal_var_n := (aU8VecLen __xal_var_key); (bson_checked_write_byte (bson_checked_copy fuel __xal_var_key (bson_checked_write_byte __xal_var_out __xal_var_wp __xal_var_tag) (aAdd __xal_var_wp (AVal.int 1)) (AVal.int 0) __xal_var_n) (aAdd (aAdd __xal_var_wp (AVal.int 1)) __xal_var_n) (AVal.int 0))); (aGuardTy (aIsU8Vec __xal_ret) __xal_ret __xal_ret))))))

/-- Alien type: (out : List Int) -> (wp : Int) -> (elements : List Int) -> List Int -/
def bson_checked_bson_encode_doc_wrap_into (fuel : Nat) (__xal_var_out : AVal) (__xal_var_wp : AVal) (__xal_var_elements : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_out) __xal_var_out (aGuard (aIn61 __xal_var_wp) (aGuardTy (aIsU8Vec __xal_var_elements) __xal_var_elements (let __xal_ret := (let __xal_var_total := (bson_checked_wrap_size fuel __xal_var_elements); (if aTruth (bson_checked_fits_p __xal_var_out __xal_var_wp __xal_var_total) then (let __xal_var_n := (aU8VecLen __xal_var_elements); (bson_checked_write_byte (bson_checked_copy fuel __xal_var_elements (bson_checked_word __xal_var_out __xal_var_wp __xal_var_total) (aAdd __xal_var_wp (AVal.int 4)) (AVal.int 0) __xal_var_n) (aAdd (aAdd __xal_var_wp (AVal.int 4)) __xal_var_n) (AVal.int 0))) else __xal_var_out)); (aGuardTy (aIsU8Vec __xal_ret) __xal_ret __xal_ret)))))

/-- Alien type: (out : List Int) -> (wp : Int) -> (key : List Int) -> (v : Int) -> List Int -/
def bson_checked_bson_encode_kv_int32_into (fuel : Nat) (__xal_var_out : AVal) (__xal_var_wp : AVal) (__xal_var_key : AVal) (__xal_var_v : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_out) __xal_var_out (aGuard (aIn61 __xal_var_wp) (aGuardTy (aIsU8Vec __xal_var_key) __xal_var_key (aGuard (aIn61 __xal_var_v) (let __xal_ret := (if aTruth (bson_checked_fits_p __xal_var_out __xal_var_wp (bson_checked_bson_kv_int32_size fuel __xal_var_key __xal_var_v)) then (bson_checked_word (bson_checked_open fuel __xal_var_out __xal_var_wp (AVal.int 16) __xal_var_key) (bson_checked_after __xal_var_wp __xal_var_key) __xal_var_v) else __xal_var_out); (aGuardTy (aIsU8Vec __xal_ret) __xal_ret __xal_ret))))))

/-- Alien type: (out : List Int) -> (wp : Int) -> (key : List Int) -> (hi : Int) -> (lo : Int) -> List Int -/
def bson_checked_bson_encode_kv_int64_into (fuel : Nat) (__xal_var_out : AVal) (__xal_var_wp : AVal) (__xal_var_key : AVal) (__xal_var_hi : AVal) (__xal_var_lo : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_out) __xal_var_out (aGuard (aIn61 __xal_var_wp) (aGuardTy (aIsU8Vec __xal_var_key) __xal_var_key (aGuard (aIn61 __xal_var_hi) (aGuard (aIn61 __xal_var_lo) (let __xal_ret := (if aTruth (bson_checked_fits_p __xal_var_out __xal_var_wp (bson_checked_bson_kv_int64_size fuel __xal_var_key __xal_var_hi __xal_var_lo)) then (bson_checked_word (bson_checked_word (bson_checked_open fuel __xal_var_out __xal_var_wp (AVal.int 18) __xal_var_key) (bson_checked_after __xal_var_wp __xal_var_key) __xal_var_lo) (aAdd (bson_checked_after __xal_var_wp __xal_var_key) (AVal.int 4)) __xal_var_hi) else __xal_var_out); (aGuardTy (aIsU8Vec __xal_ret) __xal_ret __xal_ret)))))))

/-- Alien type: (out : List Int) -> (wp : Int) -> (key : List Int) -> (v : Int) -> List Int -/
def bson_checked_bson_encode_kv_bool_into (fuel : Nat) (__xal_var_out : AVal) (__xal_var_wp : AVal) (__xal_var_key : AVal) (__xal_var_v : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_out) __xal_var_out (aGuard (aIn61 __xal_var_wp) (aGuardTy (aIsU8Vec __xal_var_key) __xal_var_key (aGuard (aIn61 __xal_var_v) (let __xal_ret := (if aTruth (bson_checked_fits_p __xal_var_out __xal_var_wp (bson_checked_bson_kv_bool_size fuel __xal_var_key __xal_var_v)) then (bson_checked_write_byte (bson_checked_open fuel __xal_var_out __xal_var_wp (AVal.int 8) __xal_var_key) (bson_checked_after __xal_var_wp __xal_var_key) __xal_var_v) else __xal_var_out); (aGuardTy (aIsU8Vec __xal_ret) __xal_ret __xal_ret))))))

/-- Alien type: (out : List Int) -> (wp : Int) -> (key : List Int) -> (s : List Int) -> List Int -/
def bson_checked_bson_encode_kv_str_into (fuel : Nat) (__xal_var_out : AVal) (__xal_var_wp : AVal) (__xal_var_key : AVal) (__xal_var_s : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_out) __xal_var_out (aGuard (aIn61 __xal_var_wp) (aGuardTy (aIsU8Vec __xal_var_key) __xal_var_key (aGuardTy (aIsU8Vec __xal_var_s) __xal_var_s (let __xal_ret := (if aTruth (bson_checked_fits_p __xal_var_out __xal_var_wp (bson_checked_bson_kv_str_size fuel __xal_var_key __xal_var_s)) then ((fun __xal_var_n __xal_var_p => (bson_checked_write_byte (bson_checked_copy fuel __xal_var_s (bson_checked_word (bson_checked_open fuel __xal_var_out __xal_var_wp (AVal.int 2) __xal_var_key) __xal_var_p (aAdd __xal_var_n (AVal.int 1))) (aAdd __xal_var_p (AVal.int 4)) (AVal.int 0) __xal_var_n) (aAdd (aAdd __xal_var_p (AVal.int 4)) __xal_var_n) (AVal.int 0))) (aU8VecLen __xal_var_s) (bson_checked_after __xal_var_wp __xal_var_key)) else __xal_var_out); (aGuardTy (aIsU8Vec __xal_ret) __xal_ret __xal_ret))))))

/-- Alien type: (out : List Int) -> (wp : Int) -> (key : List Int) -> (sub : Int) -> (d : List Int) -> List Int -/
def bson_checked_bson_encode_kv_bin_into (fuel : Nat) (__xal_var_out : AVal) (__xal_var_wp : AVal) (__xal_var_key : AVal) (__xal_var_sub : AVal) (__xal_var_d : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_out) __xal_var_out (aGuard (aIn61 __xal_var_wp) (aGuardTy (aIsU8Vec __xal_var_key) __xal_var_key (aGuard (aIn61 __xal_var_sub) (aGuardTy (aIsU8Vec __xal_var_d) __xal_var_d (let __xal_ret := (if aTruth (bson_checked_fits_p __xal_var_out __xal_var_wp (bson_checked_bson_kv_bin_size fuel __xal_var_key __xal_var_sub __xal_var_d)) then ((fun __xal_var_n __xal_var_p => (bson_checked_copy fuel __xal_var_d (bson_checked_write_byte (bson_checked_word (bson_checked_open fuel __xal_var_out __xal_var_wp (AVal.int 5) __xal_var_key) __xal_var_p __xal_var_n) (aAdd __xal_var_p (AVal.int 4)) __xal_var_sub) (aAdd __xal_var_p (AVal.int 5)) (AVal.int 0) __xal_var_n)) (aU8VecLen __xal_var_d) (bson_checked_after __xal_var_wp __xal_var_key)) else __xal_var_out); (aGuardTy (aIsU8Vec __xal_ret) __xal_ret __xal_ret)))))))

/-- Alien type: (out : List Int) -> (wp : Int) -> (key : List Int) -> List Int -/
def bson_checked_bson_encode_kv_null_into (fuel : Nat) (__xal_var_out : AVal) (__xal_var_wp : AVal) (__xal_var_key : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_out) __xal_var_out (aGuard (aIn61 __xal_var_wp) (aGuardTy (aIsU8Vec __xal_var_key) __xal_var_key (let __xal_ret := (if aTruth (bson_checked_fits_p __xal_var_out __xal_var_wp (bson_checked_bson_kv_null_size fuel __xal_var_key)) then (bson_checked_open fuel __xal_var_out __xal_var_wp (AVal.int 10) __xal_var_key) else __xal_var_out); (aGuardTy (aIsU8Vec __xal_ret) __xal_ret __xal_ret)))))

/-- Alien type: (elements : List Int) -> List Int -/
def bson_checked_bson_encode_doc_wrap (fuel : Nat) (__xal_var_elements : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_elements) __xal_var_elements (let __xal_ret := (bson_checked_bson_encode_doc_wrap_into fuel (bson_checked_zeroed (bson_checked_wrap_size fuel __xal_var_elements)) (AVal.int 0) __xal_var_elements); (aGuardTy (aIsU8Vec __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: (key : List Int) -> (v : Int) -> List Int -/
def bson_checked_bson_encode_kv_int32 (fuel : Nat) (__xal_var_key : AVal) (__xal_var_v : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_key) __xal_var_key (aGuard (aIn61 __xal_var_v) (let __xal_ret := (bson_checked_bson_encode_kv_int32_into fuel (bson_checked_zeroed (bson_checked_bson_kv_int32_size fuel __xal_var_key __xal_var_v)) (AVal.int 0) __xal_var_key __xal_var_v); (aGuardTy (aIsU8Vec __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (key : List Int) -> (hi : Int) -> (lo : Int) -> List Int -/
def bson_checked_bson_encode_kv_int64 (fuel : Nat) (__xal_var_key : AVal) (__xal_var_hi : AVal) (__xal_var_lo : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_key) __xal_var_key (aGuard (aIn61 __xal_var_hi) (aGuard (aIn61 __xal_var_lo) (let __xal_ret := (bson_checked_bson_encode_kv_int64_into fuel (bson_checked_zeroed (bson_checked_bson_kv_int64_size fuel __xal_var_key __xal_var_hi __xal_var_lo)) (AVal.int 0) __xal_var_key __xal_var_hi __xal_var_lo); (aGuardTy (aIsU8Vec __xal_ret) __xal_ret __xal_ret)))))

/-- Alien type: (key : List Int) -> (v : Int) -> List Int -/
def bson_checked_bson_encode_kv_bool (fuel : Nat) (__xal_var_key : AVal) (__xal_var_v : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_key) __xal_var_key (aGuard (aIn61 __xal_var_v) (let __xal_ret := (bson_checked_bson_encode_kv_bool_into fuel (bson_checked_zeroed (bson_checked_bson_kv_bool_size fuel __xal_var_key __xal_var_v)) (AVal.int 0) __xal_var_key __xal_var_v); (aGuardTy (aIsU8Vec __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (key : List Int) -> (s : List Int) -> List Int -/
def bson_checked_bson_encode_kv_str (fuel : Nat) (__xal_var_key : AVal) (__xal_var_s : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_key) __xal_var_key (aGuardTy (aIsU8Vec __xal_var_s) __xal_var_s (let __xal_ret := (bson_checked_bson_encode_kv_str_into fuel (bson_checked_zeroed (bson_checked_bson_kv_str_size fuel __xal_var_key __xal_var_s)) (AVal.int 0) __xal_var_key __xal_var_s); (aGuardTy (aIsU8Vec __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (key : List Int) -> (sub : Int) -> (d : List Int) -> List Int -/
def bson_checked_bson_encode_kv_bin (fuel : Nat) (__xal_var_key : AVal) (__xal_var_sub : AVal) (__xal_var_d : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_key) __xal_var_key (aGuard (aIn61 __xal_var_sub) (aGuardTy (aIsU8Vec __xal_var_d) __xal_var_d (let __xal_ret := (bson_checked_bson_encode_kv_bin_into fuel (bson_checked_zeroed (bson_checked_bson_kv_bin_size fuel __xal_var_key __xal_var_sub __xal_var_d)) (AVal.int 0) __xal_var_key __xal_var_sub __xal_var_d); (aGuardTy (aIsU8Vec __xal_ret) __xal_ret __xal_ret)))))

/-- Alien type: (key : List Int) -> List Int -/
def bson_checked_bson_encode_kv_null (fuel : Nat) (__xal_var_key : AVal) : AVal :=
  (aGuardTy (aIsU8Vec __xal_var_key) __xal_var_key (let __xal_ret := (bson_checked_bson_encode_kv_null_into fuel (bson_checked_zeroed (bson_checked_bson_kv_null_size fuel __xal_var_key)) (AVal.int 0) __xal_var_key); (aGuardTy (aIsU8Vec __xal_ret) __xal_ret __xal_ret)))

def bson_checked_nul_typed (__xal_var_b : List Int) (__xal_var_p : Int) (__xal_var_e : Int) : Int :=
  (if _h : __xal_var_p >= __xal_var_e then __xal_var_e else (if _h : (bson_checked_load_typed __xal_var_b __xal_var_p) = 0 then __xal_var_p else (bson_checked_nul_typed __xal_var_b (__xal_var_p + 1) __xal_var_e)))
termination_by (if _h : __xal_var_p < __xal_var_e then (__xal_var_e - __xal_var_p) else 0).toNat
decreasing_by all_goals (try simp_wf); first | omega | simp_all | (simp_all; omega)

set_option linter.unusedSimpArgs false in
theorem bson_checked_nul_spec (__xal_var_b : List Int) (__xal_var_p : Int) (__xal_var_e : Int) :
    let _ := bson_checked_nul_typed __xal_var_b __xal_var_p __xal_var_e
    (if _h : __xal_var_p < __xal_var_e then (__xal_var_e - __xal_var_p) else 0) ≥ 0 := by
  fun_induction bson_checked_nul_typed __xal_var_b __xal_var_p __xal_var_e <;> (try simp_all +zetaDelta) <;>
    (repeat (first | rfl | omega | apply And.intro | (split <;> try dsimp only) | simp_all +zetaDelta | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega) | decide | grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]));
    all_goals (try omega); all_goals (try (simp_all +zetaDelta; omega)); all_goals (try decide); all_goals (try grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc])
#print axioms bson_checked_nul_spec

def bson_checked_chars_p_typed (__xal_var_b : List Int) (__xal_var_p : Int) (__xal_var_e : Int) (__xal_var_left : Int) (_h_req0 : __xal_var_left ≥ 0 := by first | rfl | decide | omega | (simp_all; done) | (simp_all; omega) | (grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]) | (simp_all [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)) : Bool :=
  (if _h : __xal_var_p >= __xal_var_e then true else (if _h : __xal_var_left <= 0 then false else (let __xal_var_n := (bson_checked_width_typed (bson_checked_load_typed __xal_var_b __xal_var_p) (bson_checked_load_typed __xal_var_b (__xal_var_p + 1)) (bson_checked_load_typed __xal_var_b (__xal_var_p + 2)) (bson_checked_load_typed __xal_var_b (__xal_var_p + 3))); (if _h : __xal_var_n > 0 then (bson_checked_chars_p_typed __xal_var_b (__xal_var_p + __xal_var_n) __xal_var_e (__xal_var_left - 1)) else false))))
termination_by __xal_var_left.toNat
decreasing_by all_goals (try simp_wf); first | omega | simp_all | (simp_all; omega)

set_option linter.unusedSimpArgs false in
theorem bson_checked_chars_p_spec (__xal_var_b : List Int) (__xal_var_p : Int) (__xal_var_e : Int) (__xal_var_left : Int) (_h_req0 : __xal_var_left ≥ 0) :
    let _ := bson_checked_chars_p_typed __xal_var_b __xal_var_p __xal_var_e __xal_var_left _h_req0
    __xal_var_left ≥ 0 := by
  fun_induction bson_checked_chars_p_typed __xal_var_b __xal_var_p __xal_var_e __xal_var_left _h_req0 <;> (try simp_all +zetaDelta) <;>
    (repeat (first | rfl | omega | apply And.intro | (split <;> try dsimp only) | simp_all +zetaDelta | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega) | decide | grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]));
    all_goals (try omega); all_goals (try (simp_all +zetaDelta; omega)); all_goals (try decide); all_goals (try grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc])
#print axioms bson_checked_chars_p_spec

@[simp] def bson_checked_utf8_p_typed (__xal_var_b : List Int) (__xal_var_p : Int) (__xal_var_e : Int) : Bool :=
  (bson_checked_chars_p_typed __xal_var_b __xal_var_p __xal_var_e (aU8VecLenTyped __xal_var_b))

def bson_checked_index_p_typed (__xal_var_b : List Int) (__xal_var_p : Int) (__xal_var_e : Int) (__xal_var_n : Int) : Bool :=
  (if _h : __xal_var_p < __xal_var_e then (if _h : (bson_checked_load_typed __xal_var_b (__xal_var_e - 1)) = (48 + (Int.fmod __xal_var_n 10)) then (if _h : __xal_var_n < 10 then (decide ((__xal_var_e - __xal_var_p) = 1)) else (bson_checked_index_p_typed __xal_var_b __xal_var_p (__xal_var_e - 1) (Int.fdiv __xal_var_n 10))) else false) else false)
termination_by (if _h : __xal_var_p < __xal_var_e then (__xal_var_e - __xal_var_p) else 0).toNat
decreasing_by all_goals (try simp_wf); first | omega | simp_all | (simp_all; omega)

set_option linter.unusedSimpArgs false in
theorem bson_checked_index_p_spec (__xal_var_b : List Int) (__xal_var_p : Int) (__xal_var_e : Int) (__xal_var_n : Int) :
    let _ := bson_checked_index_p_typed __xal_var_b __xal_var_p __xal_var_e __xal_var_n
    (if _h : __xal_var_p < __xal_var_e then (__xal_var_e - __xal_var_p) else 0) ≥ 0 := by
  fun_induction bson_checked_index_p_typed __xal_var_b __xal_var_p __xal_var_e __xal_var_n <;> (try simp_all +zetaDelta) <;>
    (repeat (first | rfl | omega | apply And.intro | (split <;> try dsimp only) | simp_all +zetaDelta | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega) | decide | grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]));
    all_goals (try omega); all_goals (try (simp_all +zetaDelta; omega)); all_goals (try decide); all_goals (try grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc])
#print axioms bson_checked_index_p_spec

def bson_checked_options_p_typed (__xal_var_b : List Int) (__xal_var_p : Int) (__xal_var_e : Int) (__xal_var_last : Int) : Bool :=
  (if _h : __xal_var_p >= __xal_var_e then true else (let __xal_var_c := (bson_checked_load_typed __xal_var_b __xal_var_p); (if _h : __xal_var_c > __xal_var_last then (if _h : ((((((decide (__xal_var_c = 105)) || (decide (__xal_var_c = 108))) || (decide (__xal_var_c = 109))) || (decide (__xal_var_c = 115))) || (decide (__xal_var_c = 117))) || (decide (__xal_var_c = 120))) then (bson_checked_options_p_typed __xal_var_b (__xal_var_p + 1) __xal_var_e __xal_var_c) else false) else false)))
termination_by (if _h : __xal_var_p < __xal_var_e then (__xal_var_e - __xal_var_p) else 0).toNat
decreasing_by all_goals (try simp_wf); first | omega | simp_all | (simp_all; omega)

set_option linter.unusedSimpArgs false in
theorem bson_checked_options_p_spec (__xal_var_b : List Int) (__xal_var_p : Int) (__xal_var_e : Int) (__xal_var_last : Int) :
    let _ := bson_checked_options_p_typed __xal_var_b __xal_var_p __xal_var_e __xal_var_last
    (if _h : __xal_var_p < __xal_var_e then (__xal_var_e - __xal_var_p) else 0) ≥ 0 := by
  fun_induction bson_checked_options_p_typed __xal_var_b __xal_var_p __xal_var_e __xal_var_last <;> (try simp_all +zetaDelta) <;>
    (repeat (first | rfl | omega | apply And.intro | (split <;> try dsimp only) | simp_all +zetaDelta | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega) | decide | grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]));
    all_goals (try omega); all_goals (try (simp_all +zetaDelta; omega)); all_goals (try decide); all_goals (try grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc])
#print axioms bson_checked_options_p_spec

@[simp] def bson_checked_cstring_typed (__xal_var_b : List Int) (__xal_var_p : Int) (__xal_var_z : Int) (__xal_var_f : Int) : Int :=
  (let __xal_var_q := (bson_checked_nul_typed __xal_var_b __xal_var_p __xal_var_z); (if _h : (!(decide (__xal_var_q < __xal_var_z))) then (-5) else (if _h : (if _h : (bson_checked_enabled_p_typed __xal_var_f 1) then (!(bson_checked_utf8_p_typed __xal_var_b __xal_var_p __xal_var_q)) else false) then (-11) else (__xal_var_q + 1))))

@[simp] def bson_checked_text_typed (__xal_var_b : List Int) (__xal_var_p : Int) (__xal_var_z : Int) (__xal_var_f : Int) : Int :=
  (let __xal_var_n := (bson_checked_int32_typed __xal_var_b __xal_var_p); (let __xal_var_e := ((__xal_var_p + 3) + __xal_var_n); (if _h : ((decide (__xal_var_n < 1)) || (decide (__xal_var_e >= __xal_var_z))) then (-4) else (if _h : (!(decide ((bson_checked_load_typed __xal_var_b __xal_var_e) = 0))) then (-5) else (if _h : (if _h : (bson_checked_enabled_p_typed __xal_var_f 1) then (!(bson_checked_utf8_p_typed __xal_var_b (__xal_var_p + 4) __xal_var_e)) else false) then (-11) else (__xal_var_e + 1))))))

@[simp] def bson_checked_regex_typed (__xal_var_b : List Int) (__xal_var_p : Int) (__xal_var_z : Int) (__xal_var_f : Int) : Int :=
  (let __xal_var_q := (bson_checked_cstring_typed __xal_var_b __xal_var_p __xal_var_z __xal_var_f); (if _h : __xal_var_q < 0 then __xal_var_q else (let __xal_var_r := (bson_checked_cstring_typed __xal_var_b __xal_var_q __xal_var_z __xal_var_f); (if _h : __xal_var_r < 0 then __xal_var_r else (if _h : (if _h : (bson_checked_enabled_p_typed __xal_var_f 16) then (!(bson_checked_options_p_typed __xal_var_b __xal_var_q (__xal_var_r - 1) 0)) else false) then (-10) else __xal_var_r)))))

@[simp] def bson_checked_scoped_typed (__xal_var_b : List Int) (__xal_var_p : Int) (__xal_var_z : Int) (__xal_var_f : Int) : Int :=
  (let __xal_var_e := (__xal_var_p + (bson_checked_int32_typed __xal_var_b __xal_var_p)); (if _h : __xal_var_e > __xal_var_z then (-4) else (let __xal_var_q := (bson_checked_text_typed __xal_var_b (__xal_var_p + 4) (__xal_var_e - 5) __xal_var_f); (if _h : __xal_var_q < 0 then __xal_var_q else (if _h : (bson_checked_int32_typed __xal_var_b __xal_var_q) = (__xal_var_e - __xal_var_q) then __xal_var_q else (-4))))))

def bson_checked_value_typed (__xal_var_b : List Int) (__xal_var_tag : Int) (__xal_var_p : Int) (__xal_var_z : Int) (__xal_var_f : Int) : Int :=
  (if _h : ((decide (__xal_var_tag = 3)) || (decide (__xal_var_tag = 4))) then (if _h : (bson_checked_size_typed __xal_var_b __xal_var_p __xal_var_z (__xal_var_z - __xal_var_p)) < 0 then (-4) else __xal_var_p) else (if _h : (((decide (__xal_var_tag = 2)) || (decide (__xal_var_tag = 13))) || (decide (__xal_var_tag = 14))) then (bson_checked_text_typed __xal_var_b __xal_var_p __xal_var_z __xal_var_f) else (if _h : __xal_var_tag = 5 then (bson_checked_binary_typed __xal_var_b __xal_var_p __xal_var_z __xal_var_f) else (if _h : __xal_var_tag = 11 then (bson_checked_regex_typed __xal_var_b __xal_var_p __xal_var_z __xal_var_f) else (if _h : __xal_var_tag = 12 then (bson_checked_skip_typed (bson_checked_text_typed __xal_var_b __xal_var_p __xal_var_z __xal_var_f) 12 __xal_var_z) else (if _h : __xal_var_tag = 15 then (bson_checked_scoped_typed __xal_var_b __xal_var_p __xal_var_z __xal_var_f) else (if _h : (if _h : __xal_var_tag = 8 then (if _h : __xal_var_p < __xal_var_z then (decide ((bson_checked_load_typed __xal_var_b __xal_var_p) > 1)) else false) else false) then (-13) else (if _h : (if _h : __xal_var_tag = 1 then (if _h : (__xal_var_p + 8) <= __xal_var_z then (if _h : (bson_checked_enabled_p_typed __xal_var_f 8) then (bson_checked_nonfinite_p_typed __xal_var_b __xal_var_p) else false) else false) else false) then (-10) else (bson_checked_skip_typed __xal_var_p (bson_checked_fixed_typed __xal_var_tag) __xal_var_z)))))))))

def bson_checked_header_typed (__xal_var_b : List Int) (__xal_var_p : Int) (__xal_var_z : Int) (__xal_var_index : Int) (__xal_var_f : Int) : Int :=
  (let __xal_var_err := (bson_checked_kind_typed (bson_checked_load_typed __xal_var_b __xal_var_p) __xal_var_f); (if _h : __xal_var_err < 0 then __xal_var_err else (let __xal_var_q := (bson_checked_cstring_typed __xal_var_b (__xal_var_p + 1) __xal_var_z __xal_var_f); (if _h : (if _h : __xal_var_q >= 0 then (if _h : __xal_var_index >= 0 then (if _h : (bson_checked_enabled_p_typed __xal_var_f 2) then (!(bson_checked_index_p_typed __xal_var_b (__xal_var_p + 1) (__xal_var_q - 1) __xal_var_index)) else false) else false) else false) then (-12) else __xal_var_q))))

def bson_checked_walk_typed (__xal_var_b : List Int) (__xal_var_p : Int) (__xal_var_z : Int) (__xal_var_index : Int) (__xal_var_dep : Int) (__xal_var_f : Int) (__xal_var_max_45_elems : Int) (__xal_var_max_45_depth : Int) (__xal_var_m : List Int) (__xal_var_fuel : Int) (_h_req0 : __xal_var_fuel ≥ 0 := by first | rfl | decide | omega | (simp_all; done) | (simp_all; omega) | (grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]) | (simp_all [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)) : List Int :=
  (if _h : __xal_var_fuel <= 0 then (bson_checked_store_typed __xal_var_m 0 (-2)) else (if _h : __xal_var_p >= __xal_var_z then (if _h : (!(decide ((bson_checked_load_typed __xal_var_b __xal_var_z) = 0))) then (bson_checked_store_typed __xal_var_m 0 (-5)) else (if _h : __xal_var_dep <= 1 then (bson_checked_store_typed __xal_var_m 0 (__xal_var_z + 1)) else (let __xal_pb_0 := (bson_checked_field_typed __xal_var_m (4 + (2 * __xal_var_dep))); (let __xal_pb_1 := (bson_checked_field_typed __xal_var_m (5 + (2 * __xal_var_dep))); (let __xal_var_up := __xal_pb_0; (let __xal_var_next := __xal_pb_1; (bson_checked_walk_typed __xal_var_b (__xal_var_z + 1) __xal_var_up __xal_var_next (__xal_var_dep - 1) __xal_var_f __xal_var_max_45_elems __xal_var_max_45_depth __xal_var_m (__xal_var_fuel - 1)))))))) else (if _h : (bson_checked_field_typed __xal_var_m 3) >= __xal_var_max_45_elems then (bson_checked_store_typed __xal_var_m 0 (-8)) else (let __xal_var_tag := (bson_checked_load_typed __xal_var_b __xal_var_p); (let __xal_var_q := (bson_checked_header_typed __xal_var_b __xal_var_p __xal_var_z __xal_var_index __xal_var_f); (let __xal_var_r := (if _h : __xal_var_q < 0 then __xal_var_q else (bson_checked_value_typed __xal_var_b __xal_var_tag __xal_var_q __xal_var_z __xal_var_f)); (let __xal_var_next := (if _h : __xal_var_index < 0 then __xal_var_index else (__xal_var_index + 1)); (if _h : __xal_var_r < 0 then (bson_checked_store_typed __xal_var_m 0 __xal_var_r) else (if _h : (!(((decide (__xal_var_tag = 3)) || (decide (__xal_var_tag = 4))) || (decide (__xal_var_tag = 15)))) then (bson_checked_walk_typed __xal_var_b __xal_var_r __xal_var_z __xal_var_next __xal_var_dep __xal_var_f __xal_var_max_45_elems __xal_var_max_45_depth (bson_checked_tally_typed __xal_var_m __xal_var_tag __xal_var_dep (if _h : __xal_var_tag = 5 then (bson_checked_int32_typed __xal_var_b __xal_var_q) else 0)) (__xal_var_fuel - 1)) else (if _h : __xal_var_dep >= __xal_var_max_45_depth then (bson_checked_store_typed __xal_var_m 0 (-9)) else (bson_checked_walk_typed __xal_var_b (__xal_var_r + 4) ((__xal_var_r + (bson_checked_int32_typed __xal_var_b __xal_var_r)) - 1) (if _h : __xal_var_tag = 4 then 0 else (-1)) (__xal_var_dep + 1) __xal_var_f __xal_var_max_45_elems __xal_var_max_45_depth (bson_checked_push_typed (bson_checked_tally_typed __xal_var_m __xal_var_tag (__xal_var_dep + 1) 0) __xal_var_dep __xal_var_z __xal_var_next) (__xal_var_fuel - 1))))))))))))
termination_by __xal_var_fuel.toNat
decreasing_by all_goals (try simp_wf); first | omega | simp_all | (simp_all; omega)

set_option linter.unusedSimpArgs false in
theorem bson_checked_walk_spec (__xal_var_b : List Int) (__xal_var_p : Int) (__xal_var_z : Int) (__xal_var_index : Int) (__xal_var_dep : Int) (__xal_var_f : Int) (__xal_var_max_45_elems : Int) (__xal_var_max_45_depth : Int) (__xal_var_m : List Int) (__xal_var_fuel : Int) (_h_req0 : __xal_var_fuel ≥ 0) :
    let _ := bson_checked_walk_typed __xal_var_b __xal_var_p __xal_var_z __xal_var_index __xal_var_dep __xal_var_f __xal_var_max_45_elems __xal_var_max_45_depth __xal_var_m __xal_var_fuel _h_req0
    __xal_var_fuel ≥ 0 := by
  fun_induction bson_checked_walk_typed __xal_var_b __xal_var_p __xal_var_z __xal_var_index __xal_var_dep __xal_var_f __xal_var_max_45_elems __xal_var_max_45_depth __xal_var_m __xal_var_fuel _h_req0 <;> (try simp_all +zetaDelta) <;>
    (repeat (first | rfl | omega | apply And.intro | (split <;> try dsimp only) | simp_all +zetaDelta | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega) | decide | grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]));
    all_goals (try omega); all_goals (try (simp_all +zetaDelta; omega)); all_goals (try decide); all_goals (try grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc])
#print axioms bson_checked_walk_spec

def bson_checked_document_typed (__xal_var_b : List Int) (__xal_var_off : Int) (__xal_var_p : Int) (__xal_var_e : Int) (__xal_var_f : Int) (__xal_var_cap : Int) (__xal_var_max_45_elems : Int) (__xal_var_max_45_depth : Int) (__xal_var_m : List Int) : List Int :=
  (let __xal_pb_0 := (bson_checked_field_typed __xal_var_m 1); (let __xal_pb_1 := (bson_checked_field_typed __xal_var_m 2); (let __xal_pb_2 := (bson_checked_field_typed __xal_var_m 3); (let __xal_pb_3 := (bson_checked_field_typed __xal_var_m 4); (let __xal_pb_4 := (bson_checked_field_typed __xal_var_m 5); (let __xal_pb_5 := (bson_checked_field_typed __xal_var_m 6); (let __xal_pb_6 := (bson_checked_field_typed __xal_var_m 7); (let __xal_pb_7 := (bson_checked_size_typed __xal_var_b __xal_var_p __xal_var_e __xal_var_cap); (let __xal_var_docs := __xal_pb_0; (let __xal_var_used := __xal_pb_1; (let __xal_var_elems := __xal_pb_2; (let __xal_var_peak := __xal_pb_3; (let __xal_var_first := __xal_pb_4; (let __xal_var_bins := __xal_pb_5; (let __xal_var_seen := __xal_pb_6; (let __xal_var_n := __xal_pb_7; (if _h : __xal_var_n < 0 then (bson_checked_store_typed __xal_var_m 0 __xal_var_n) else (let __xal_var_a := (bson_checked_walk_typed __xal_var_b (__xal_var_p + 4) ((__xal_var_p + __xal_var_n) - 1) (-1) 1 __xal_var_f __xal_var_max_45_elems __xal_var_max_45_depth (bson_checked_store_typed __xal_var_m 4 (if _h : __xal_var_peak < 1 then 1 else __xal_var_peak)) __xal_var_n); (let __xal_var_q := (bson_checked_field_typed __xal_var_a 0); (if _h : __xal_var_q < 0 then (bson_checked_record_typed __xal_var_a __xal_var_q __xal_var_docs __xal_var_used __xal_var_elems __xal_var_peak __xal_var_first __xal_var_bins __xal_var_seen) else (bson_checked_store_typed (bson_checked_store_typed (bson_checked_store_typed __xal_var_a 0 0) 1 (__xal_var_docs + 1)) 2 (__xal_var_q - __xal_var_off))))))))))))))))))))))

def bson_checked_stream_typed (__xal_var_b : List Int) (__xal_var_off : Int) (__xal_var_p : Int) (__xal_var_e : Int) (__xal_var_f : Int) (__xal_var_cap : Int) (__xal_var_max_45_docs : Int) (__xal_var_max_45_elems : Int) (__xal_var_max_45_depth : Int) (__xal_var_m : List Int) (__xal_var_fuel : Int) (_h_req0 : __xal_var_fuel ≥ 0 := by first | rfl | decide | omega | (simp_all; done) | (simp_all; omega) | (grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]) | (simp_all [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)) : List Int :=
  (if _h : __xal_var_p >= __xal_var_e then __xal_var_m else (if _h : (bson_checked_field_typed __xal_var_m 1) >= __xal_var_max_45_docs then (bson_checked_store_typed __xal_var_m 0 (-7)) else (if _h : __xal_var_fuel <= 0 then (bson_checked_store_typed __xal_var_m 0 (-2)) else (let __xal_var_a := (bson_checked_document_typed __xal_var_b __xal_var_off __xal_var_p __xal_var_e __xal_var_f __xal_var_cap __xal_var_max_45_elems __xal_var_max_45_depth __xal_var_m); (let __xal_var_rc := (bson_checked_field_typed __xal_var_a 0); (let __xal_var_q := (bson_checked_field_typed __xal_var_a 2); (if _h : __xal_var_rc < 0 then __xal_var_a else (bson_checked_stream_typed __xal_var_b __xal_var_off (__xal_var_off + __xal_var_q) __xal_var_e __xal_var_f __xal_var_cap __xal_var_max_45_docs __xal_var_max_45_elems __xal_var_max_45_depth __xal_var_a (__xal_var_fuel - 1)))))))))
termination_by __xal_var_fuel.toNat
decreasing_by all_goals (try simp_wf); first | omega | simp_all | (simp_all; omega)

set_option linter.unusedSimpArgs false in
theorem bson_checked_stream_spec (__xal_var_b : List Int) (__xal_var_off : Int) (__xal_var_p : Int) (__xal_var_e : Int) (__xal_var_f : Int) (__xal_var_cap : Int) (__xal_var_max_45_docs : Int) (__xal_var_max_45_elems : Int) (__xal_var_max_45_depth : Int) (__xal_var_m : List Int) (__xal_var_fuel : Int) (_h_req0 : __xal_var_fuel ≥ 0) :
    let _ := bson_checked_stream_typed __xal_var_b __xal_var_off __xal_var_p __xal_var_e __xal_var_f __xal_var_cap __xal_var_max_45_docs __xal_var_max_45_elems __xal_var_max_45_depth __xal_var_m __xal_var_fuel _h_req0
    __xal_var_fuel ≥ 0 := by
  fun_induction bson_checked_stream_typed __xal_var_b __xal_var_off __xal_var_p __xal_var_e __xal_var_f __xal_var_cap __xal_var_max_45_docs __xal_var_max_45_elems __xal_var_max_45_depth __xal_var_m __xal_var_fuel _h_req0 <;> (try simp_all +zetaDelta) <;>
    (repeat (first | rfl | omega | apply And.intro | (split <;> try dsimp only) | simp_all +zetaDelta | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega) | decide | grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]));
    all_goals (try omega); all_goals (try (simp_all +zetaDelta; omega)); all_goals (try decide); all_goals (try grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc])
#print axioms bson_checked_stream_spec

def bson_checked_copy_typed (__xal_var_b : List Int) (__xal_var_out : List Int) (__xal_var_p : Int) (__xal_var_i : Int) (__xal_var_left : Int) (_h_req0 : __xal_var_left ≥ 0 := by first | rfl | decide | omega | (simp_all; done) | (simp_all; omega) | (grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]) | (simp_all [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)) : List Int :=
  (if _h : __xal_var_left <= 0 then __xal_var_out else (bson_checked_copy_typed __xal_var_b (bson_checked_write_byte_typed __xal_var_out __xal_var_p (bson_checked_load_typed __xal_var_b __xal_var_i)) (__xal_var_p + 1) (__xal_var_i + 1) (__xal_var_left - 1)))
termination_by __xal_var_left.toNat
decreasing_by all_goals (try simp_wf); first | omega | simp_all | (simp_all; omega)

set_option linter.unusedSimpArgs false in
theorem bson_checked_copy_spec (__xal_var_b : List Int) (__xal_var_out : List Int) (__xal_var_p : Int) (__xal_var_i : Int) (__xal_var_left : Int) (_h_req0 : __xal_var_left ≥ 0) :
    let _ := bson_checked_copy_typed __xal_var_b __xal_var_out __xal_var_p __xal_var_i __xal_var_left _h_req0
    __xal_var_left ≥ 0 := by
  fun_induction bson_checked_copy_typed __xal_var_b __xal_var_out __xal_var_p __xal_var_i __xal_var_left _h_req0 <;> (try simp_all +zetaDelta) <;>
    (repeat (first | rfl | omega | apply And.intro | (split <;> try dsimp only) | simp_all +zetaDelta | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega) | decide | grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]));
    all_goals (try omega); all_goals (try (simp_all +zetaDelta; omega)); all_goals (try decide); all_goals (try grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc])
#print axioms bson_checked_copy_spec

def bson_checked_flat_ok_typed (__xal_var_b : List Int) (__xal_var_p : Int) (__xal_var_z : Int) (__xal_var_f : Int) (__xal_var_fuel : Int) (_h_req0 : __xal_var_fuel ≥ 0 := by first | rfl | decide | omega | (simp_all; done) | (simp_all; omega) | (grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]) | (simp_all [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)) : Int :=
  (if _h : __xal_var_p >= __xal_var_z then 1 else (if _h : __xal_var_fuel <= 0 then 0 else (let __xal_var_tag := (bson_checked_load_typed __xal_var_b __xal_var_p); (let __xal_var_q := (bson_checked_header_typed __xal_var_b __xal_var_p __xal_var_z (-1) __xal_var_f); (let __xal_var_r := (if _h : __xal_var_q < 0 then __xal_var_q else (bson_checked_value_typed __xal_var_b __xal_var_tag __xal_var_q __xal_var_z __xal_var_f)); (if _h : __xal_var_r < 0 then 0 else (if _h : (((decide (__xal_var_tag = 3)) || (decide (__xal_var_tag = 4))) || (decide (__xal_var_tag = 15))) then 2 else (bson_checked_flat_ok_typed __xal_var_b __xal_var_r __xal_var_z __xal_var_f (__xal_var_fuel - 1)))))))))
termination_by __xal_var_fuel.toNat
decreasing_by all_goals (try simp_wf); first | omega | simp_all | (simp_all; omega)

set_option linter.unusedSimpArgs false in
theorem bson_checked_flat_ok_spec (__xal_var_b : List Int) (__xal_var_p : Int) (__xal_var_z : Int) (__xal_var_f : Int) (__xal_var_fuel : Int) (_h_req0 : __xal_var_fuel ≥ 0) :
    let _ := bson_checked_flat_ok_typed __xal_var_b __xal_var_p __xal_var_z __xal_var_f __xal_var_fuel _h_req0
    __xal_var_fuel ≥ 0 := by
  fun_induction bson_checked_flat_ok_typed __xal_var_b __xal_var_p __xal_var_z __xal_var_f __xal_var_fuel _h_req0 <;> (try simp_all +zetaDelta) <;>
    (repeat (first | rfl | omega | apply And.intro | (split <;> try dsimp only) | simp_all +zetaDelta | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega) | decide | grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]));
    all_goals (try omega); all_goals (try (simp_all +zetaDelta; omega)); all_goals (try decide); all_goals (try grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc])
#print axioms bson_checked_flat_ok_spec

def bson_checked_bson_validate_into_typed (__xal_var_b : List Int) (__xal_var_off : Int) (__xal_var_end : Int) (__xal_var_flags : Int) (__xal_var_max_45_doc_45_bytes : Int) (__xal_var_max_45_docs : Int) (__xal_var_max_45_elems : Int) (__xal_var_max_45_depth : Int) (__xal_var_m : List Int) : List Int :=
  (let __xal_var_need := (bson_checked_slots_typed __xal_var_max_45_depth); (if _h : (aI64VecLenTyped __xal_var_m) < 8 then (bson_checked_store_typed __xal_var_m 0 (-1)) else (if _h : (if _h : __xal_var_need < 0 then true else (if _h : (aI64VecLenTyped __xal_var_m) < __xal_var_need then true else (!(bson_checked_valid_p_typed (aU8VecLenTyped __xal_var_b) __xal_var_off __xal_var_end __xal_var_flags __xal_var_max_45_doc_45_bytes __xal_var_max_45_docs __xal_var_max_45_elems)))) then (bson_checked_record_typed __xal_var_m (-1) 0 0 0 0 0 0 0) else (bson_checked_stream_typed __xal_var_b __xal_var_off __xal_var_off __xal_var_end __xal_var_flags __xal_var_max_45_doc_45_bytes __xal_var_max_45_docs __xal_var_max_45_elems __xal_var_max_45_depth (bson_checked_record_typed __xal_var_m 0 0 0 0 0 0 0 0) (__xal_var_end - __xal_var_off)))))

def bson_checked_bson_validate_typed (__xal_var_b : List Int) (__xal_var_off : Int) (__xal_var_end : Int) (__xal_var_flags : Int) (__xal_var_max_45_doc_45_bytes : Int) (__xal_var_max_45_docs : Int) (__xal_var_max_45_elems : Int) (__xal_var_max_45_depth : Int) : List Int :=
  (let __xal_var_w := (bson_checked_bson_validate_into_typed __xal_var_b __xal_var_off __xal_var_end __xal_var_flags __xal_var_max_45_doc_45_bytes __xal_var_max_45_docs __xal_var_max_45_elems __xal_var_max_45_depth (bson_checked_bson_meta_new_typed __xal_var_max_45_depth)); (bson_checked_record_typed (aI64VecMakeTyped 8 0) (bson_checked_field_typed __xal_var_w 0) (bson_checked_field_typed __xal_var_w 1) (bson_checked_field_typed __xal_var_w 2) (bson_checked_field_typed __xal_var_w 3) (bson_checked_field_typed __xal_var_w 4) (bson_checked_field_typed __xal_var_w 5) (bson_checked_field_typed __xal_var_w 6) (bson_checked_field_typed __xal_var_w 7)))

@[simp] def bson_checked_keyed_typed (__xal_var_key : List Int) (__xal_var_value_45_len : Int) : Int :=
  (let __xal_var_n := (aU8VecLenTyped __xal_var_key); (if _h : (if _h : (bson_checked_nul_typed __xal_var_key 0 __xal_var_n) = __xal_var_n then (bson_checked_utf8_p_typed __xal_var_key 0 __xal_var_n) else false) then (bson_checked_bson_element_size_typed __xal_var_n __xal_var_value_45_len) else (-1)))

@[simp] def bson_checked_bson_kv_int32_size_typed (__xal_var_key : List Int) (__xal_var_v : Int) : Int :=
  (if _h : (bson_checked_between_typed __xal_var_v (-2147483648) 2147483647) then (bson_checked_keyed_typed __xal_var_key 4) else (-1))

@[simp] def bson_checked_bson_kv_int64_size_typed (__xal_var_key : List Int) (__xal_var_hi : Int) (__xal_var_lo : Int) : Int :=
  (if _h : (if _h : (bson_checked_between_typed __xal_var_hi (-2147483648) 2147483647) then (bson_checked_between_typed __xal_var_lo 0 4294967295) else false) then (bson_checked_keyed_typed __xal_var_key 8) else (-1))

@[simp] def bson_checked_bson_kv_bool_size_typed (__xal_var_key : List Int) (__xal_var_v : Int) : Int :=
  (if _h : (bson_checked_between_typed __xal_var_v 0 1) then (bson_checked_keyed_typed __xal_var_key 1) else (-1))

@[simp] def bson_checked_bson_kv_str_size_typed (__xal_var_key : List Int) (__xal_var_s : List Int) : Int :=
  (if _h : (bson_checked_utf8_p_typed __xal_var_s 0 (aU8VecLenTyped __xal_var_s)) then (bson_checked_keyed_typed __xal_var_key ((aU8VecLenTyped __xal_var_s) + 5)) else (-1))

@[simp] def bson_checked_bson_kv_bin_size_typed (__xal_var_key : List Int) (__xal_var_sub : Int) (__xal_var_d : List Int) : Int :=
  (if _h : (if _h : (bson_checked_between_typed __xal_var_sub 0 255) then (if _h : (!(decide (__xal_var_sub = 2))) then (if _h : (!(bson_checked_between_typed __xal_var_sub 10 127)) then ((!(bson_checked_between_typed __xal_var_sub 3 4)) || (decide ((aU8VecLenTyped __xal_var_d) = 16))) else false) else false) else false) then (bson_checked_keyed_typed __xal_var_key ((aU8VecLenTyped __xal_var_d) + 5)) else (-1))

@[simp] def bson_checked_bson_kv_null_size_typed (__xal_var_key : List Int) : Int :=
  (bson_checked_keyed_typed __xal_var_key 0)

def bson_checked_nested_ok_p_typed (__xal_var_elements : List Int) (__xal_var_total : Int) : Bool :=
  (let __xal_var_n := (aU8VecLenTyped __xal_var_elements); (let __xal_var_z := (bson_checked_zeroed_typed __xal_var_total); (let __xal_var_doc := (bson_checked_write_byte_typed (bson_checked_copy_typed __xal_var_elements (bson_checked_word_typed __xal_var_z 0 __xal_var_total) 4 0 __xal_var_n) (4 + __xal_var_n) 0); (let __xal_var_meta := (bson_checked_bson_validate_into_typed __xal_var_doc 0 __xal_var_total 31 __xal_var_total 1 __xal_var_total 1024 (bson_checked_bson_meta_new_typed 1024)); (decide ((bson_checked_bson_meta_rc_typed __xal_var_meta) = 0))))))

@[simp] def bson_checked_wrap_size_typed (__xal_var_elements : List Int) : Int :=
  (let __xal_var_n := (aU8VecLenTyped __xal_var_elements); (let __xal_var_total := (bson_checked_bson_doc_size_typed __xal_var_n); (if _h : __xal_var_total < 0 then (-1) else (let __xal_var_k := (bson_checked_flat_ok_typed __xal_var_elements 0 __xal_var_n 31 __xal_var_n); (if _h : __xal_var_k = 1 then __xal_var_total else (if _h : (if _h : __xal_var_k = 2 then (bson_checked_nested_ok_p_typed __xal_var_elements __xal_var_total) else false) then __xal_var_total else (-1)))))))

@[simp] def bson_checked_open_typed (__xal_var_out : List Int) (__xal_var_wp : Int) (__xal_var_tag : Int) (__xal_var_key : List Int) : List Int :=
  (let __xal_var_n := (aU8VecLenTyped __xal_var_key); (bson_checked_write_byte_typed (bson_checked_copy_typed __xal_var_key (bson_checked_write_byte_typed __xal_var_out __xal_var_wp __xal_var_tag) (__xal_var_wp + 1) 0 __xal_var_n) ((__xal_var_wp + 1) + __xal_var_n) 0))

@[simp] def bson_checked_bson_encode_doc_wrap_into_typed (__xal_var_out : List Int) (__xal_var_wp : Int) (__xal_var_elements : List Int) : List Int :=
  (let __xal_var_total := (bson_checked_wrap_size_typed __xal_var_elements); (if _h : (bson_checked_fits_p_typed __xal_var_out __xal_var_wp __xal_var_total) then (let __xal_var_n := (aU8VecLenTyped __xal_var_elements); (bson_checked_write_byte_typed (bson_checked_copy_typed __xal_var_elements (bson_checked_word_typed __xal_var_out __xal_var_wp __xal_var_total) (__xal_var_wp + 4) 0 __xal_var_n) ((__xal_var_wp + 4) + __xal_var_n) 0)) else __xal_var_out))

@[simp] def bson_checked_bson_encode_kv_int32_into_typed (__xal_var_out : List Int) (__xal_var_wp : Int) (__xal_var_key : List Int) (__xal_var_v : Int) : List Int :=
  (if _h : (bson_checked_fits_p_typed __xal_var_out __xal_var_wp (bson_checked_bson_kv_int32_size_typed __xal_var_key __xal_var_v)) then (bson_checked_word_typed (bson_checked_open_typed __xal_var_out __xal_var_wp 16 __xal_var_key) (bson_checked_after_typed __xal_var_wp __xal_var_key) __xal_var_v) else __xal_var_out)

@[simp] def bson_checked_bson_encode_kv_int64_into_typed (__xal_var_out : List Int) (__xal_var_wp : Int) (__xal_var_key : List Int) (__xal_var_hi : Int) (__xal_var_lo : Int) : List Int :=
  (if _h : (bson_checked_fits_p_typed __xal_var_out __xal_var_wp (bson_checked_bson_kv_int64_size_typed __xal_var_key __xal_var_hi __xal_var_lo)) then (bson_checked_word_typed (bson_checked_word_typed (bson_checked_open_typed __xal_var_out __xal_var_wp 18 __xal_var_key) (bson_checked_after_typed __xal_var_wp __xal_var_key) __xal_var_lo) ((bson_checked_after_typed __xal_var_wp __xal_var_key) + 4) __xal_var_hi) else __xal_var_out)

@[simp] def bson_checked_bson_encode_kv_bool_into_typed (__xal_var_out : List Int) (__xal_var_wp : Int) (__xal_var_key : List Int) (__xal_var_v : Int) : List Int :=
  (if _h : (bson_checked_fits_p_typed __xal_var_out __xal_var_wp (bson_checked_bson_kv_bool_size_typed __xal_var_key __xal_var_v)) then (bson_checked_write_byte_typed (bson_checked_open_typed __xal_var_out __xal_var_wp 8 __xal_var_key) (bson_checked_after_typed __xal_var_wp __xal_var_key) __xal_var_v) else __xal_var_out)

def bson_checked_bson_encode_kv_str_into_typed (__xal_var_out : List Int) (__xal_var_wp : Int) (__xal_var_key : List Int) (__xal_var_s : List Int) : List Int :=
  (if _h : (bson_checked_fits_p_typed __xal_var_out __xal_var_wp (bson_checked_bson_kv_str_size_typed __xal_var_key __xal_var_s)) then (let __xal_pb_0 := (aU8VecLenTyped __xal_var_s); (let __xal_pb_1 := (bson_checked_after_typed __xal_var_wp __xal_var_key); (let __xal_var_n := __xal_pb_0; (let __xal_var_p := __xal_pb_1; (bson_checked_write_byte_typed (bson_checked_copy_typed __xal_var_s (bson_checked_word_typed (bson_checked_open_typed __xal_var_out __xal_var_wp 2 __xal_var_key) __xal_var_p (__xal_var_n + 1)) (__xal_var_p + 4) 0 __xal_var_n) ((__xal_var_p + 4) + __xal_var_n) 0))))) else __xal_var_out)

def bson_checked_bson_encode_kv_bin_into_typed (__xal_var_out : List Int) (__xal_var_wp : Int) (__xal_var_key : List Int) (__xal_var_sub : Int) (__xal_var_d : List Int) : List Int :=
  (if _h : (bson_checked_fits_p_typed __xal_var_out __xal_var_wp (bson_checked_bson_kv_bin_size_typed __xal_var_key __xal_var_sub __xal_var_d)) then (let __xal_pb_0 := (aU8VecLenTyped __xal_var_d); (let __xal_pb_1 := (bson_checked_after_typed __xal_var_wp __xal_var_key); (let __xal_var_n := __xal_pb_0; (let __xal_var_p := __xal_pb_1; (bson_checked_copy_typed __xal_var_d (bson_checked_write_byte_typed (bson_checked_word_typed (bson_checked_open_typed __xal_var_out __xal_var_wp 5 __xal_var_key) __xal_var_p __xal_var_n) (__xal_var_p + 4) __xal_var_sub) (__xal_var_p + 5) 0 __xal_var_n))))) else __xal_var_out)

@[simp] def bson_checked_bson_encode_kv_null_into_typed (__xal_var_out : List Int) (__xal_var_wp : Int) (__xal_var_key : List Int) : List Int :=
  (if _h : (bson_checked_fits_p_typed __xal_var_out __xal_var_wp (bson_checked_bson_kv_null_size_typed __xal_var_key)) then (bson_checked_open_typed __xal_var_out __xal_var_wp 10 __xal_var_key) else __xal_var_out)

@[simp] def bson_checked_bson_encode_doc_wrap_typed (__xal_var_elements : List Int) : List Int :=
  (bson_checked_bson_encode_doc_wrap_into_typed (bson_checked_zeroed_typed (bson_checked_wrap_size_typed __xal_var_elements)) 0 __xal_var_elements)

@[simp] def bson_checked_bson_encode_kv_int32_typed (__xal_var_key : List Int) (__xal_var_v : Int) : List Int :=
  (bson_checked_bson_encode_kv_int32_into_typed (bson_checked_zeroed_typed (bson_checked_bson_kv_int32_size_typed __xal_var_key __xal_var_v)) 0 __xal_var_key __xal_var_v)

@[simp] def bson_checked_bson_encode_kv_int64_typed (__xal_var_key : List Int) (__xal_var_hi : Int) (__xal_var_lo : Int) : List Int :=
  (bson_checked_bson_encode_kv_int64_into_typed (bson_checked_zeroed_typed (bson_checked_bson_kv_int64_size_typed __xal_var_key __xal_var_hi __xal_var_lo)) 0 __xal_var_key __xal_var_hi __xal_var_lo)

@[simp] def bson_checked_bson_encode_kv_bool_typed (__xal_var_key : List Int) (__xal_var_v : Int) : List Int :=
  (bson_checked_bson_encode_kv_bool_into_typed (bson_checked_zeroed_typed (bson_checked_bson_kv_bool_size_typed __xal_var_key __xal_var_v)) 0 __xal_var_key __xal_var_v)

@[simp] def bson_checked_bson_encode_kv_str_typed (__xal_var_key : List Int) (__xal_var_s : List Int) : List Int :=
  (bson_checked_bson_encode_kv_str_into_typed (bson_checked_zeroed_typed (bson_checked_bson_kv_str_size_typed __xal_var_key __xal_var_s)) 0 __xal_var_key __xal_var_s)

@[simp] def bson_checked_bson_encode_kv_bin_typed (__xal_var_key : List Int) (__xal_var_sub : Int) (__xal_var_d : List Int) : List Int :=
  (bson_checked_bson_encode_kv_bin_into_typed (bson_checked_zeroed_typed (bson_checked_bson_kv_bin_size_typed __xal_var_key __xal_var_sub __xal_var_d)) 0 __xal_var_key __xal_var_sub __xal_var_d)

@[simp] def bson_checked_bson_encode_kv_null_typed (__xal_var_key : List Int) : List Int :=
  (bson_checked_bson_encode_kv_null_into_typed (bson_checked_zeroed_typed (bson_checked_bson_kv_null_size_typed __xal_var_key)) 0 __xal_var_key)

namespace AlienNative

def bson_checked_between (__xal_var_c : _root_.Int64) (__xal_var_lo : _root_.Int64) (__xal_var_hi : _root_.Int64) : _root_.Bool :=
  (((_root_.Decidable.decide (((__xal_var_c).toInt) >= ((__xal_var_lo).toInt)))) && ((_root_.Decidable.decide (((__xal_var_c).toInt) <= ((__xal_var_hi).toInt)))))

theorem bson_checked_between_aval_bridge (__xal_var_c : _root_.Int64) (__xal_var_lo : _root_.Int64) (__xal_var_hi : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_c) (_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_lo) (_hfx2 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_hi) :
    _root_.BsonCheckedExtracted.bson_checked_between (_root_.AlienTypedPrelude.aOfI64 __xal_var_c) (_root_.AlienTypedPrelude.aOfI64 __xal_var_lo) (_root_.AlienTypedPrelude.aOfI64 __xal_var_hi) = _root_.AlienTypedPrelude.aOfBool (bson_checked_between __xal_var_c __xal_var_lo __xal_var_hi) := by
  simp only [_root_.BsonCheckedExtracted.bson_checked_between, bson_checked_between, _hfx0, _hfx1, _hfx2, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienPrelude.aGuard, _root_.ite_true, _root_.ite_false]
  all_goals simp only [_root_.BsonCheckedExtracted.bson_checked_between, bson_checked_between, _hfx0, _hfx1, _hfx2, _root_.AlienTypedPrelude.aOfI64, _root_.AlienTypedPrelude.aOfInt, _root_.AlienTypedPrelude.aOfU64, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.aOfTuple1, _root_.AlienTypedPrelude.aOfTuple2, _root_.AlienTypedPrelude.aOfTuple3, _root_.AlienTypedPrelude.aOfTuple4, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aU64MulHiN, _root_.AlienTypedPrelude.aU64AddCarryN, _root_.AlienTypedPrelude.aU64SubBorrowN, _root_.AlienTypedPrelude.aU64SarN, _root_.AlienTypedPrelude.aU64RotlN, _root_.AlienTypedPrelude.aU64RotrN, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aBool_and_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aGuardTy, _root_.AlienPrelude.aIsInt, _root_.AlienPrelude.aIsTuple, _root_.AlienPrelude.aAdd, _root_.AlienPrelude.aSub, _root_.AlienPrelude.aMul, _root_.AlienPrelude.aLt, _root_.AlienPrelude.aGt, _root_.AlienPrelude.aLe, _root_.AlienPrelude.aGe, _root_.AlienPrelude.aNumEq, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aU64, _root_.AlienPrelude.aU64Val, _root_.AlienPrelude.aU64Not, _root_.AlienPrelude.aU64Bswap, _root_.AlienPrelude.aU64Add, _root_.AlienPrelude.aU64Sub, _root_.AlienPrelude.aU64Mul, _root_.AlienPrelude.aU64MulHi, _root_.AlienPrelude.aU64AddCarry, _root_.AlienPrelude.aU64SubBorrow, _root_.AlienPrelude.aU64And, _root_.AlienPrelude.aU64Or, _root_.AlienPrelude.aU64Xor, _root_.AlienPrelude.aU64Shl, _root_.AlienPrelude.aU64Shr, _root_.AlienPrelude.aU64Sar, _root_.AlienPrelude.aU64Rotl, _root_.AlienPrelude.aU64Rotr, _root_.AlienPrelude.aU64Eq, _root_.AlienPrelude.aU64Lt, _root_.AlienPrelude.aU64Le, _root_.AlienPrelude.aU64Gt, _root_.AlienPrelude.aU64Ge, _root_.Int.zero_sub, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hfx2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hfx2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _hfx1, _hfx2, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def bson_checked_slots (__xal_var_max_45_depth : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.BsonCheckedExtracted.AlienNative.bson_checked_between __xal_var_max_45_depth (_root_.Int64.ofInt ((1 : _root_.Int))) (_root_.Int64.ofInt ((1024 : _root_.Int))))) then ((((6 : _root_.Int)) + ((((2 : _root_.Int)) * ((__xal_var_max_45_depth).toInt))))) else (((-1) : _root_.Int)))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_slots outside total auto-bridge fragment]

-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_meta_new: unsupported parameter or return type
def bson_checked_field (__xal_var_m : (_root_.Array _root_.Int64)) (__xal_var_i : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((((_root_.Decidable.decide (((_root_.Int.ofNat (__xal_var_m).size)) >= ((8 : _root_.Int))))) && (((_root_.Decidable.decide (((__xal_var_i).toInt) >= ((0 : _root_.Int))))) && ((_root_.Decidable.decide (((__xal_var_i).toInt) < ((_root_.Int.ofNat (__xal_var_m).size)))))))) then (((_root_.AlienTypedPrelude.aI64ArrRefI (__xal_var_m) ((__xal_var_i).toInt))).toInt) else (((-1) : _root_.Int)))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_field outside total auto-bridge fragment]

-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_store: unsupported parameter or return type
def bson_checked_load (__xal_var_b : (_root_.Array _root_.UInt8)) (__xal_var_i : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((((_root_.Decidable.decide (((__xal_var_i).toInt) >= ((0 : _root_.Int))))) && ((_root_.Decidable.decide (((__xal_var_i).toInt) < ((_root_.Int.ofNat (__xal_var_b).size))))))) then ((_root_.Int.ofNat ((_root_.AlienTypedPrelude.aU8ArrRefI (__xal_var_b) ((__xal_var_i).toInt))).toNat)) else (((-1) : _root_.Int)))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_load outside total auto-bridge fragment]

-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_write_byte: unsupported parameter or return type
def bson_checked_bson_meta_rc (__xal_var_m : (_root_.Array _root_.Int64)) : _root_.Int64 :=
  (_root_.BsonCheckedExtracted.AlienNative.bson_checked_field __xal_var_m (_root_.Int64.ofInt ((0 : _root_.Int))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_bson_meta_rc outside total auto-bridge fragment]

def bson_checked_bson_meta_docs (__xal_var_m : (_root_.Array _root_.Int64)) : _root_.Int64 :=
  (_root_.BsonCheckedExtracted.AlienNative.bson_checked_field __xal_var_m (_root_.Int64.ofInt ((1 : _root_.Int))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_bson_meta_docs outside total auto-bridge fragment]

def bson_checked_bson_meta_consumed (__xal_var_m : (_root_.Array _root_.Int64)) : _root_.Int64 :=
  (_root_.BsonCheckedExtracted.AlienNative.bson_checked_field __xal_var_m (_root_.Int64.ofInt ((2 : _root_.Int))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_bson_meta_consumed outside total auto-bridge fragment]

def bson_checked_bson_meta_elems (__xal_var_m : (_root_.Array _root_.Int64)) : _root_.Int64 :=
  (_root_.BsonCheckedExtracted.AlienNative.bson_checked_field __xal_var_m (_root_.Int64.ofInt ((3 : _root_.Int))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_bson_meta_elems outside total auto-bridge fragment]

def bson_checked_bson_meta_depth (__xal_var_m : (_root_.Array _root_.Int64)) : _root_.Int64 :=
  (_root_.BsonCheckedExtracted.AlienNative.bson_checked_field __xal_var_m (_root_.Int64.ofInt ((4 : _root_.Int))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_bson_meta_depth outside total auto-bridge fragment]

def bson_checked_bson_meta_first_type (__xal_var_m : (_root_.Array _root_.Int64)) : _root_.Int64 :=
  (_root_.BsonCheckedExtracted.AlienNative.bson_checked_field __xal_var_m (_root_.Int64.ofInt ((5 : _root_.Int))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_bson_meta_first_type outside total auto-bridge fragment]

def bson_checked_bson_meta_bin_bytes (__xal_var_m : (_root_.Array _root_.Int64)) : _root_.Int64 :=
  (_root_.BsonCheckedExtracted.AlienNative.bson_checked_field __xal_var_m (_root_.Int64.ofInt ((6 : _root_.Int))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_bson_meta_bin_bytes outside total auto-bridge fragment]

def bson_checked_bson_meta_flags_seen (__xal_var_m : (_root_.Array _root_.Int64)) : _root_.Int64 :=
  (_root_.BsonCheckedExtracted.AlienNative.bson_checked_field __xal_var_m (_root_.Int64.ofInt ((7 : _root_.Int))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_bson_meta_flags_seen outside total auto-bridge fragment]

-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_record: unsupported parameter or return type
def bson_checked_enabled_p (__xal_var_f : _root_.Int64) (__xal_var_mask : _root_.Int64) : _root_.Bool :=
  (!(_root_.Decidable.decide ((((_root_.AlienTypedPrelude.aFx61And (__xal_var_f) (__xal_var_mask))).toInt) = ((0 : _root_.Int)))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_enabled_p outside total auto-bridge fragment]

def bson_checked_int32 (__xal_var_b : (_root_.Array _root_.UInt8)) (__xal_var_p : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt (let __xal_var_w := ((((((_root_.BsonCheckedExtracted.AlienNative.bson_checked_load __xal_var_b __xal_var_p)).toInt) + ((((256 : _root_.Int)) * (((_root_.BsonCheckedExtracted.AlienNative.bson_checked_load __xal_var_b (_root_.Int64.ofInt ((((__xal_var_p).toInt) + ((1 : _root_.Int))))))).toInt))))) + ((((((65536 : _root_.Int)) * (((_root_.BsonCheckedExtracted.AlienNative.bson_checked_load __xal_var_b (_root_.Int64.ofInt ((((__xal_var_p).toInt) + ((2 : _root_.Int))))))).toInt))) + ((((16777216 : _root_.Int)) * (((_root_.BsonCheckedExtracted.AlienNative.bson_checked_load __xal_var_b (_root_.Int64.ofInt ((((__xal_var_p).toInt) + ((3 : _root_.Int))))))).toInt)))))); (if ((_root_.Decidable.decide ((__xal_var_w) >= ((2147483648 : _root_.Int))))) then (((__xal_var_w) - ((4294967296 : _root_.Int)))) else (__xal_var_w))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_int32 outside total auto-bridge fragment]

def bson_checked_width (__xal_var_a : _root_.Int64) (__xal_var_b : _root_.Int64) (__xal_var_c : _root_.Int64) (__xal_var_d : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.BsonCheckedExtracted.AlienNative.bson_checked_between __xal_var_a (_root_.Int64.ofInt ((0 : _root_.Int))) (_root_.Int64.ofInt ((127 : _root_.Int))))) then ((1 : _root_.Int)) else ((if ((((_root_.BsonCheckedExtracted.AlienNative.bson_checked_between __xal_var_a (_root_.Int64.ofInt ((194 : _root_.Int))) (_root_.Int64.ofInt ((223 : _root_.Int))))) && ((_root_.BsonCheckedExtracted.AlienNative.bson_checked_between __xal_var_b (_root_.Int64.ofInt ((128 : _root_.Int))) (_root_.Int64.ofInt ((191 : _root_.Int))))))) then ((2 : _root_.Int)) else ((if ((((_root_.BsonCheckedExtracted.AlienNative.bson_checked_between __xal_var_a (_root_.Int64.ofInt ((224 : _root_.Int))) (_root_.Int64.ofInt ((239 : _root_.Int))))) && (((_root_.BsonCheckedExtracted.AlienNative.bson_checked_between __xal_var_b (_root_.Int64.ofInt ((if ((_root_.Decidable.decide (((__xal_var_a).toInt) = ((224 : _root_.Int))))) then ((160 : _root_.Int)) else ((128 : _root_.Int))))) (_root_.Int64.ofInt ((if ((_root_.Decidable.decide (((__xal_var_a).toInt) = ((237 : _root_.Int))))) then ((159 : _root_.Int)) else ((191 : _root_.Int))))))) && ((_root_.BsonCheckedExtracted.AlienNative.bson_checked_between __xal_var_c (_root_.Int64.ofInt ((128 : _root_.Int))) (_root_.Int64.ofInt ((191 : _root_.Int)))))))) then ((3 : _root_.Int)) else ((if ((((_root_.BsonCheckedExtracted.AlienNative.bson_checked_between __xal_var_a (_root_.Int64.ofInt ((240 : _root_.Int))) (_root_.Int64.ofInt ((244 : _root_.Int))))) && (((_root_.BsonCheckedExtracted.AlienNative.bson_checked_between __xal_var_b (_root_.Int64.ofInt ((if ((_root_.Decidable.decide (((__xal_var_a).toInt) = ((240 : _root_.Int))))) then ((144 : _root_.Int)) else ((128 : _root_.Int))))) (_root_.Int64.ofInt ((if ((_root_.Decidable.decide (((__xal_var_a).toInt) = ((244 : _root_.Int))))) then ((143 : _root_.Int)) else ((191 : _root_.Int))))))) && (((_root_.BsonCheckedExtracted.AlienNative.bson_checked_between __xal_var_c (_root_.Int64.ofInt ((128 : _root_.Int))) (_root_.Int64.ofInt ((191 : _root_.Int))))) && ((_root_.BsonCheckedExtracted.AlienNative.bson_checked_between __xal_var_d (_root_.Int64.ofInt ((128 : _root_.Int))) (_root_.Int64.ofInt ((191 : _root_.Int))))))))) then ((4 : _root_.Int)) else ((0 : _root_.Int)))))))))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_width outside total auto-bridge fragment]

def bson_checked_size (__xal_var_b : (_root_.Array _root_.UInt8)) (__xal_var_p : _root_.Int64) (__xal_var_e : _root_.Int64) (__xal_var_cap : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.Decidable.decide (((((__xal_var_e).toInt) - ((__xal_var_p).toInt))) < ((4 : _root_.Int))))) then (((-2) : _root_.Int)) else (let __xal_var_n := (_root_.BsonCheckedExtracted.AlienNative.bson_checked_int32 __xal_var_b __xal_var_p); (if ((_root_.Decidable.decide (((__xal_var_n).toInt) < ((5 : _root_.Int))))) then (((-4) : _root_.Int)) else ((if ((_root_.Decidable.decide (((__xal_var_n).toInt) > ((__xal_var_cap).toInt)))) then (((-6) : _root_.Int)) else ((if ((_root_.Decidable.decide (((__xal_var_n).toInt) > ((((__xal_var_e).toInt) - ((__xal_var_p).toInt)))))) then (((-2) : _root_.Int)) else ((__xal_var_n).toInt))))))))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_size outside total auto-bridge fragment]

def bson_checked_skip (__xal_var_p : _root_.Int64) (__xal_var_n : _root_.Int64) (__xal_var_z : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.Decidable.decide (((__xal_var_p).toInt) < ((0 : _root_.Int))))) then ((__xal_var_p).toInt) else ((if ((_root_.Decidable.decide (((((__xal_var_p).toInt) + ((__xal_var_n).toInt))) > ((__xal_var_z).toInt)))) then (((-4) : _root_.Int)) else ((((__xal_var_p).toInt) + ((__xal_var_n).toInt))))))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_skip outside total auto-bridge fragment]

def bson_checked_binary (__xal_var_b : (_root_.Array _root_.UInt8)) (__xal_var_p : _root_.Int64) (__xal_var_z : _root_.Int64) (__xal_var_f : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt (((fun __xal_var_n __xal_var_sub __xal_var_q => (if ((((_root_.Decidable.decide (((__xal_var_n).toInt) < ((0 : _root_.Int))))) || ((_root_.Decidable.decide ((((__xal_var_q) + ((__xal_var_n).toInt))) > ((__xal_var_z).toInt)))))) then (((-4) : _root_.Int)) else ((if ((_root_.BsonCheckedExtracted.AlienNative.bson_checked_between __xal_var_sub (_root_.Int64.ofInt ((10 : _root_.Int))) (_root_.Int64.ofInt ((127 : _root_.Int))))) then (((-13) : _root_.Int)) else ((if ((((_root_.Decidable.decide (((__xal_var_sub).toInt) = ((2 : _root_.Int))))) && ((_root_.BsonCheckedExtracted.AlienNative.bson_checked_enabled_p __xal_var_f (_root_.Int64.ofInt ((4 : _root_.Int))))))) then (((-10) : _root_.Int)) else ((if ((((_root_.Decidable.decide (((__xal_var_sub).toInt) = ((2 : _root_.Int))))) && ((((_root_.Decidable.decide (((__xal_var_n).toInt) < ((4 : _root_.Int))))) || ((!(_root_.Decidable.decide ((((_root_.BsonCheckedExtracted.AlienNative.bson_checked_int32 __xal_var_b (_root_.Int64.ofInt (__xal_var_q)))).toInt) = ((((__xal_var_n).toInt) - ((4 : _root_.Int)))))))))))) then (((-13) : _root_.Int)) else ((if ((((((_root_.Decidable.decide (((__xal_var_sub).toInt) = ((3 : _root_.Int))))) || ((_root_.Decidable.decide (((__xal_var_sub).toInt) = ((4 : _root_.Int))))))) && ((!(_root_.Decidable.decide (((__xal_var_n).toInt) = ((16 : _root_.Int)))))))) then (((-13) : _root_.Int)) else (((__xal_var_q) + ((__xal_var_n).toInt))))))))))))) ((_root_.BsonCheckedExtracted.AlienNative.bson_checked_int32 __xal_var_b __xal_var_p)) ((_root_.BsonCheckedExtracted.AlienNative.bson_checked_load __xal_var_b (_root_.Int64.ofInt ((((__xal_var_p).toInt) + ((4 : _root_.Int))))))) ((((__xal_var_p).toInt) + ((5 : _root_.Int)))))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_binary outside total auto-bridge fragment]

def bson_checked_nonfinite_p (__xal_var_b : (_root_.Array _root_.UInt8)) (__xal_var_p : _root_.Int64) : _root_.Bool :=
  (((_root_.Decidable.decide ((((_root_.AlienTypedPrelude.aFx61And ((_root_.BsonCheckedExtracted.AlienNative.bson_checked_load __xal_var_b (_root_.Int64.ofInt ((((__xal_var_p).toInt) + ((7 : _root_.Int))))))) ((_root_.Int64.ofInt ((127 : _root_.Int)))))).toInt) = ((127 : _root_.Int))))) && ((_root_.Decidable.decide ((((_root_.BsonCheckedExtracted.AlienNative.bson_checked_load __xal_var_b (_root_.Int64.ofInt ((((__xal_var_p).toInt) + ((6 : _root_.Int))))))).toInt) >= ((240 : _root_.Int))))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_nonfinite_p outside total auto-bridge fragment]

def bson_checked_deprecated_p (__xal_var_tag : _root_.Int64) : _root_.Bool :=
  (((_root_.Decidable.decide (((__xal_var_tag).toInt) = ((6 : _root_.Int))))) || (((_root_.Decidable.decide (((__xal_var_tag).toInt) = ((12 : _root_.Int))))) || ((_root_.Decidable.decide (((__xal_var_tag).toInt) = ((14 : _root_.Int)))))))

theorem bson_checked_deprecated_p_aval_bridge (__xal_var_tag : _root_.Int64) (_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_tag) :
    _root_.BsonCheckedExtracted.bson_checked_deprecated_p (_root_.AlienTypedPrelude.aOfI64 __xal_var_tag) = _root_.AlienTypedPrelude.aOfBool (bson_checked_deprecated_p __xal_var_tag) := by
  simp only [_root_.BsonCheckedExtracted.bson_checked_deprecated_p, bson_checked_deprecated_p, _hfx0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienPrelude.aGuard, _root_.ite_true, _root_.ite_false]
  all_goals simp only [_root_.BsonCheckedExtracted.bson_checked_deprecated_p, bson_checked_deprecated_p, _hfx0, _root_.AlienTypedPrelude.aOfI64, _root_.AlienTypedPrelude.aOfInt, _root_.AlienTypedPrelude.aOfU64, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.aOfTuple1, _root_.AlienTypedPrelude.aOfTuple2, _root_.AlienTypedPrelude.aOfTuple3, _root_.AlienTypedPrelude.aOfTuple4, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aU64MulHiN, _root_.AlienTypedPrelude.aU64AddCarryN, _root_.AlienTypedPrelude.aU64SubBorrowN, _root_.AlienTypedPrelude.aU64SarN, _root_.AlienTypedPrelude.aU64RotlN, _root_.AlienTypedPrelude.aU64RotrN, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aBool_and_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aGuardTy, _root_.AlienPrelude.aIsInt, _root_.AlienPrelude.aIsTuple, _root_.AlienPrelude.aAdd, _root_.AlienPrelude.aSub, _root_.AlienPrelude.aMul, _root_.AlienPrelude.aLt, _root_.AlienPrelude.aGt, _root_.AlienPrelude.aLe, _root_.AlienPrelude.aGe, _root_.AlienPrelude.aNumEq, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aU64, _root_.AlienPrelude.aU64Val, _root_.AlienPrelude.aU64Not, _root_.AlienPrelude.aU64Bswap, _root_.AlienPrelude.aU64Add, _root_.AlienPrelude.aU64Sub, _root_.AlienPrelude.aU64Mul, _root_.AlienPrelude.aU64MulHi, _root_.AlienPrelude.aU64AddCarry, _root_.AlienPrelude.aU64SubBorrow, _root_.AlienPrelude.aU64And, _root_.AlienPrelude.aU64Or, _root_.AlienPrelude.aU64Xor, _root_.AlienPrelude.aU64Shl, _root_.AlienPrelude.aU64Shr, _root_.AlienPrelude.aU64Sar, _root_.AlienPrelude.aU64Rotl, _root_.AlienPrelude.aU64Rotr, _root_.AlienPrelude.aU64Eq, _root_.AlienPrelude.aU64Lt, _root_.AlienPrelude.aU64Le, _root_.AlienPrelude.aU64Gt, _root_.AlienPrelude.aU64Ge, _root_.Int.zero_sub, _root_.ite_true, _root_.ite_false]
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))
  all_goals repeat (first | rfl | omega | (split <;> simp_all [_hfx0, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienPrelude.aTruth_aBool]))

def bson_checked_kind (__xal_var_tag : _root_.Int64) (__xal_var_f : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.Decidable.decide (((__xal_var_tag).toInt) = ((0 : _root_.Int))))) then (((-5) : _root_.Int)) else ((if ((!(((_root_.BsonCheckedExtracted.AlienNative.bson_checked_between __xal_var_tag (_root_.Int64.ofInt ((1 : _root_.Int))) (_root_.Int64.ofInt ((19 : _root_.Int))))) || (((_root_.Decidable.decide (((__xal_var_tag).toInt) = ((127 : _root_.Int))))) || ((_root_.Decidable.decide (((__xal_var_tag).toInt) = ((255 : _root_.Int))))))))) then (((-3) : _root_.Int)) else ((if ((((_root_.BsonCheckedExtracted.AlienNative.bson_checked_enabled_p __xal_var_f (_root_.Int64.ofInt ((4 : _root_.Int))))) && ((_root_.BsonCheckedExtracted.AlienNative.bson_checked_deprecated_p __xal_var_tag)))) then (((-10) : _root_.Int)) else ((0 : _root_.Int)))))))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_kind outside total auto-bridge fragment]

def bson_checked_fixed (__xal_var_tag : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((((_root_.Decidable.decide (((__xal_var_tag).toInt) = ((1 : _root_.Int))))) || (((_root_.Decidable.decide (((__xal_var_tag).toInt) = ((9 : _root_.Int))))) || (((_root_.Decidable.decide (((__xal_var_tag).toInt) = ((17 : _root_.Int))))) || ((_root_.Decidable.decide (((__xal_var_tag).toInt) = ((18 : _root_.Int))))))))) then ((8 : _root_.Int)) else ((if ((_root_.Decidable.decide (((__xal_var_tag).toInt) = ((7 : _root_.Int))))) then ((12 : _root_.Int)) else ((if ((_root_.Decidable.decide (((__xal_var_tag).toInt) = ((8 : _root_.Int))))) then ((1 : _root_.Int)) else ((if ((_root_.Decidable.decide (((__xal_var_tag).toInt) = ((16 : _root_.Int))))) then ((4 : _root_.Int)) else ((if ((_root_.Decidable.decide (((__xal_var_tag).toInt) = ((19 : _root_.Int))))) then ((16 : _root_.Int)) else ((0 : _root_.Int)))))))))))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_fixed outside total auto-bridge fragment]

def bson_checked_feature (__xal_var_tag : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.Decidable.decide (((__xal_var_tag).toInt) = ((3 : _root_.Int))))) then ((1 : _root_.Int)) else ((if ((_root_.Decidable.decide (((__xal_var_tag).toInt) = ((4 : _root_.Int))))) then ((2 : _root_.Int)) else ((if ((_root_.BsonCheckedExtracted.AlienNative.bson_checked_deprecated_p __xal_var_tag)) then ((4 : _root_.Int)) else ((if ((((_root_.Decidable.decide (((__xal_var_tag).toInt) = ((13 : _root_.Int))))) || ((_root_.Decidable.decide (((__xal_var_tag).toInt) = ((15 : _root_.Int))))))) then ((8 : _root_.Int)) else ((if ((_root_.Decidable.decide (((__xal_var_tag).toInt) = ((11 : _root_.Int))))) then ((16 : _root_.Int)) else ((if ((_root_.Decidable.decide (((__xal_var_tag).toInt) = ((5 : _root_.Int))))) then ((32 : _root_.Int)) else ((if ((((_root_.Decidable.decide (((__xal_var_tag).toInt) = ((127 : _root_.Int))))) || ((_root_.Decidable.decide (((__xal_var_tag).toInt) = ((255 : _root_.Int))))))) then ((64 : _root_.Int)) else ((0 : _root_.Int)))))))))))))))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_feature outside total auto-bridge fragment]

-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_tally: unsupported parameter or return type
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_push: unsupported parameter or return type
def bson_checked_valid_p (__xal_var_n : _root_.Int64) (__xal_var_off : _root_.Int64) (__xal_var_end : _root_.Int64) (__xal_var_flags : _root_.Int64) (__xal_var_cap : _root_.Int64) (__xal_var_docs : _root_.Int64) (__xal_var_elems : _root_.Int64) : _root_.Bool :=
  (((_root_.Decidable.decide (((__xal_var_off).toInt) >= ((0 : _root_.Int))))) && (((_root_.Decidable.decide (((__xal_var_end).toInt) >= ((__xal_var_off).toInt)))) && (((_root_.Decidable.decide (((__xal_var_end).toInt) <= ((__xal_var_n).toInt)))) && (((_root_.BsonCheckedExtracted.AlienNative.bson_checked_between __xal_var_flags (_root_.Int64.ofInt ((0 : _root_.Int))) (_root_.Int64.ofInt ((31 : _root_.Int))))) && (((_root_.Decidable.decide (((__xal_var_cap).toInt) >= ((0 : _root_.Int))))) && (((_root_.Decidable.decide (((__xal_var_docs).toInt) >= ((0 : _root_.Int))))) && ((_root_.Decidable.decide (((__xal_var_elems).toInt) >= ((0 : _root_.Int)))))))))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_valid_p outside total auto-bridge fragment]

def bson_checked_bson_element_size (__xal_var_key_45_len : _root_.Int64) (__xal_var_value_45_len : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((((_root_.BsonCheckedExtracted.AlienNative.bson_checked_between __xal_var_key_45_len (_root_.Int64.ofInt ((0 : _root_.Int))) (_root_.Int64.ofInt ((268435454 : _root_.Int))))) && ((_root_.BsonCheckedExtracted.AlienNative.bson_checked_between __xal_var_value_45_len (_root_.Int64.ofInt ((0 : _root_.Int))) (_root_.Int64.ofInt ((((268435454 : _root_.Int)) - ((__xal_var_key_45_len).toInt)))))))) then ((((((__xal_var_key_45_len).toInt) + ((__xal_var_value_45_len).toInt))) + ((2 : _root_.Int)))) else (((-1) : _root_.Int)))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_bson_element_size outside total auto-bridge fragment]

def bson_checked_bson_doc_size (__xal_var_list_45_len : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.BsonCheckedExtracted.AlienNative.bson_checked_between __xal_var_list_45_len (_root_.Int64.ofInt ((0 : _root_.Int))) (_root_.Int64.ofInt ((268435451 : _root_.Int))))) then ((((__xal_var_list_45_len).toInt) + ((5 : _root_.Int)))) else (((-1) : _root_.Int)))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_bson_doc_size outside total auto-bridge fragment]

def bson_checked_fits_p (__xal_var_out : (_root_.Array _root_.UInt8)) (__xal_var_wp : _root_.Int64) (__xal_var_n : _root_.Int64) : _root_.Bool :=
  (((_root_.Decidable.decide (((__xal_var_n).toInt) >= ((0 : _root_.Int))))) && (((_root_.Decidable.decide (((__xal_var_wp).toInt) >= ((0 : _root_.Int))))) && (((_root_.Decidable.decide (((__xal_var_wp).toInt) <= ((_root_.Int.ofNat (__xal_var_out).size))))) && ((_root_.Decidable.decide (((__xal_var_n).toInt) <= ((((_root_.Int.ofNat (__xal_var_out).size)) - ((__xal_var_wp).toInt)))))))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_fits_p outside total auto-bridge fragment]

-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_word: unsupported parameter or return type
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_zeroed: unsupported parameter or return type
def bson_checked_after (__xal_var_wp : _root_.Int64) (__xal_var_key : (_root_.Array _root_.UInt8)) : _root_.Int64 :=
  (_root_.Int64.ofInt ((((((__xal_var_wp).toInt) + ((2 : _root_.Int)))) + ((_root_.Int.ofNat (__xal_var_key).size)))))

-- [unbridged: manual conditional AVal bridge required; reason: bson_checked_after outside total auto-bridge fragment]

-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_encode_empty_doc_into: unsupported parameter or return type
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_encode_empty_doc: unsupported parameter or return type
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_nul: unclassified or mutual recursive loop
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_chars_p: unclassified or mutual recursive loop
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_utf8_p: unclassified or mutual recursive loop
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_index_p: unclassified or mutual recursive loop
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_options_p: unclassified or mutual recursive loop
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_cstring: unclassified or mutual recursive loop
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_text: unclassified or mutual recursive loop
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_regex: unclassified or mutual recursive loop
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_scoped: unclassified or mutual recursive loop
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_value: unclassified or mutual recursive loop
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_header: unclassified or mutual recursive loop
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_walk: unclassified or mutual recursive loop
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_document: unclassified or mutual recursive loop
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_stream: unclassified or mutual recursive loop
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_copy: unclassified or mutual recursive loop
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_flat_ok: unclassified or mutual recursive loop
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_validate_into: unsupported parameter or return type
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_validate: unsupported parameter or return type
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_keyed: unsupported body expression or callee
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_kv_int32_size: unsupported body expression or callee
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_kv_int64_size: unsupported body expression or callee
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_kv_bool_size: unsupported body expression or callee
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_kv_str_size: unsupported body expression or callee
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_kv_bin_size: unsupported body expression or callee
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_kv_null_size: unsupported body expression or callee
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_nested_ok_p: unsupported body expression or callee
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_wrap_size: unsupported body expression or callee
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_open: unsupported parameter or return type
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_encode_doc_wrap_into: unsupported parameter or return type
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_encode_kv_int32_into: unsupported parameter or return type
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_encode_kv_int64_into: unsupported parameter or return type
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_encode_kv_bool_into: unsupported parameter or return type
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_encode_kv_str_into: unsupported parameter or return type
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_encode_kv_bin_into: unsupported parameter or return type
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_encode_kv_null_into: unsupported parameter or return type
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_encode_doc_wrap: unsupported parameter or return type
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_encode_kv_int32: unsupported parameter or return type
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_encode_kv_int64: unsupported parameter or return type
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_encode_kv_bool: unsupported parameter or return type
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_encode_kv_str: unsupported parameter or return type
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_encode_kv_bin: unsupported parameter or return type
-- [alien-lean --typed] omitted BsonCheckedExtracted.AlienNative.bson_checked_bson_encode_kv_null: unsupported parameter or return type
end AlienNative

-- Axiom audits of emitted AlienNative bridge theorems
#print axioms AlienNative.bson_checked_between_aval_bridge
#print axioms AlienNative.bson_checked_deprecated_p_aval_bridge

end BsonCheckedExtracted
