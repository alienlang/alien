-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace AlienDbExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

structure Shardrange where
  shard_id : Int
  pk_min : Int
  pk_max : Int
  deriving Repr, DecidableEq

@[simp] def make_shardrange (__xal_var_shard_45_id : AVal) (__xal_var_pk_45_min : AVal) (__xal_var_pk_45_max : AVal) : AVal := (aGuard (aIn64 __xal_var_shard_45_id) (aGuard (aIn64 __xal_var_pk_45_min) (aGuard (aIn64 __xal_var_pk_45_max) (AVal.rawStruct 0 "__struct_shardrange" [__xal_var_shard_45_id, __xal_var_pk_45_min, __xal_var_pk_45_max]))))
@[simp] def shardrange_p : AVal -> AVal
  | AVal.rawStruct 0 "__struct_shardrange" [_, _, _] => aTrue
  | _ => AVal.nil
@[simp] def shardrange_shard_id (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsRawStruct 0 "__struct_shardrange" 3) v) v (aVecRef v (AVal.int 1))
@[simp] def shardrange_with_shard_id (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_shardrange" 3) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def shardrange_pk_min (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsRawStruct 0 "__struct_shardrange" 3) v) v (aVecRef v (AVal.int 2))
@[simp] def shardrange_with_pk_min (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_shardrange" 3) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def shardrange_pk_max (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsRawStruct 0 "__struct_shardrange" 3) v) v (aVecRef v (AVal.int 3))
@[simp] def shardrange_with_pk_max (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_shardrange" 3) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 3) nv))

structure Danroute where
  gid : Int
  port : Int
  lo : Int
  hi : Int
  flo : Int
  fhi : Int
  deriving Repr, DecidableEq

@[simp] def make_danroute (__xal_var_gid : AVal) (__xal_var_port : AVal) (__xal_var_lo : AVal) (__xal_var_hi : AVal) (__xal_var_flo : AVal) (__xal_var_fhi : AVal) : AVal := (aGuard (aIn64 __xal_var_gid) (aGuard (aIn64 __xal_var_port) (aGuard (aIn64 __xal_var_lo) (aGuard (aIn64 __xal_var_hi) (aGuard (aIn64 __xal_var_flo) (aGuard (aIn64 __xal_var_fhi) (AVal.rawStruct 0 "__struct_danroute" [__xal_var_gid, __xal_var_port, __xal_var_lo, __xal_var_hi, __xal_var_flo, __xal_var_fhi])))))))
@[simp] def danroute_p : AVal -> AVal
  | AVal.rawStruct 0 "__struct_danroute" [_, _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def danroute_gid (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 1) | _ => aGuardTy ((aIsRawStruct 0 "__struct_danroute" 6) v) v (aVecRef v (AVal.int 1))
@[simp] def danroute_with_gid (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_danroute" 6) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 1) nv))
@[simp] def danroute_port (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 2) | _ => aGuardTy ((aIsRawStruct 0 "__struct_danroute" 6) v) v (aVecRef v (AVal.int 2))
@[simp] def danroute_with_port (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_danroute" 6) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def danroute_lo (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 3) | _ => aGuardTy ((aIsRawStruct 0 "__struct_danroute" 6) v) v (aVecRef v (AVal.int 3))
@[simp] def danroute_with_lo (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_danroute" 6) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 3) nv))
@[simp] def danroute_hi (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 4) | _ => aGuardTy ((aIsRawStruct 0 "__struct_danroute" 6) v) v (aVecRef v (AVal.int 4))
@[simp] def danroute_with_hi (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_danroute" 6) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 4) nv))
@[simp] def danroute_flo (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 5) | _ => aGuardTy ((aIsRawStruct 0 "__struct_danroute" 6) v) v (aVecRef v (AVal.int 5))
@[simp] def danroute_with_flo (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_danroute" 6) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 5) nv))
@[simp] def danroute_fhi (v : AVal) : AVal := match v with | AVal.err _ => aVecRef v (AVal.int 6) | _ => aGuardTy ((aIsRawStruct 0 "__struct_danroute" 6) v) v (aVecRef v (AVal.int 6))
@[simp] def danroute_with_fhi (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsRawStruct 0 "__struct_danroute" 6) v) v (aGuard (aIn64 nv) (aVecSet v (AVal.int 6) nv))

/-- Alien type: Int -/
def backup_version : AVal :=
  (aRet61 (AVal.int 1))

def backup_version_int : Int :=
  1

@[simp] def backup_version_typed : Int :=
  1

/-- Alien type: Int -/
def backup_cipher_chacha20_poly1305 : AVal :=
  (aRet61 (AVal.int 1))

def backup_cipher_chacha20_poly1305_int : Int :=
  1

@[simp] def backup_cipher_chacha20_poly1305_typed : Int :=
  1

/-- Alien type: Int -/
def backup_cipher_aes256_gcm_siv : AVal :=
  (aRet61 (AVal.int 2))

def backup_cipher_aes256_gcm_siv_int : Int :=
  2

@[simp] def backup_cipher_aes256_gcm_siv_typed : Int :=
  2

/-- Alien type: Int -/
def backup_default_chunk_size : AVal :=
  (aRet61 (AVal.int 65536))

def backup_default_chunk_size_int : Int :=
  65536

@[simp] def backup_default_chunk_size_typed : Int :=
  65536

/-- Alien type: Int -/
def backup_max_chunk_size : AVal :=
  (aRet61 (AVal.int 16777216))

def backup_max_chunk_size_int : Int :=
  16777216

@[simp] def backup_max_chunk_size_typed : Int :=
  16777216

/-- Alien type: Int -/
def backup_header_len : AVal :=
  (aRet61 (AVal.int 64))

def backup_header_len_int : Int :=
  64

@[simp] def backup_header_len_typed : Int :=
  64

/-- Alien type: Int -/
def backup_tag_len : AVal :=
  (aRet61 (AVal.int 16))

def backup_tag_len_int : Int :=
  16

@[simp] def backup_tag_len_typed : Int :=
  16

/-- Alien type: (v : Int) -> Bool -/
def u32_valid_p (__xal_var_v : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_v) (if aTruth (aFxGe __xal_var_v (AVal.int 0)) then (aFxLt __xal_var_v (AVal.int 4294967296)) else AVal.nil))

@[simp] def u32_valid_p_typed (__xal_var_v : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_v) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_v) < (aFxWrap 4294967296))))

/-- Alien type: (suite : Int) -> Bool -/
def suite_valid_p (__xal_var_suite : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_suite) (let __xal_or := (aFxEq __xal_var_suite backup_cipher_chacha20_poly1305); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_suite backup_cipher_aes256_gcm_siv)))

@[simp] def suite_valid_p_typed (__xal_var_suite : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_suite) = (aFxWrap backup_cipher_chacha20_poly1305_typed) then true else (decide ((aFxWrap __xal_var_suite) = (aFxWrap backup_cipher_aes256_gcm_siv_typed))))

/-- Alien type: (plaintext_len : Int) -> (chunk_size : Int) -> Int -/
def compute_chunk_count (__xal_var_plaintext_45_len : AVal) (__xal_var_chunk_45_size : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_plaintext_45_len) (aGuard (aIn61 __xal_var_chunk_45_size) (aRet61 (if aTruth (aFxEq __xal_var_plaintext_45_len (AVal.int 0)) then (AVal.int 1) else (aFxAdd (aFxDiv (aFxSub __xal_var_plaintext_45_len (AVal.int 1)) __xal_var_chunk_45_size) (AVal.int 1))))))

/-- Alien type: Int -/
def wal_max_bytes : AVal :=
  (aRet61 (AVal.int 16777216))

def wal_max_bytes_int : Int :=
  16777216

@[simp] def wal_max_bytes_typed : Int :=
  16777216

/-- Alien type: (n : Int) -> Bool -/
def u32_p (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (if aTruth (aFxGe __xal_var_n (AVal.int 0)) then (aFxLe __xal_var_n (AVal.int 4294967295)) else AVal.nil))

@[simp] def u32_p_typed (__xal_var_n : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_n) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_n) <= (aFxWrap 4294967295))))

/-- Alien type: (op : Int) -> (n : Int) -> Bool -/
def valid_length_p (__xal_var_op : AVal) (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_op) (aGuard (aIn61 __xal_var_n) (if aTruth (aFxLe __xal_var_n wal_max_bytes) then (if aTruth (aFxEq __xal_var_op (AVal.int 1)) then (aFxGe __xal_var_n (AVal.int 22)) else (if aTruth (aFxEq __xal_var_op (AVal.int 2)) then (aFxEq __xal_var_n (AVal.int 16)) else (if aTruth (aFxEq __xal_var_op (AVal.int 3)) then (aFxGe __xal_var_n (AVal.int 4)) else AVal.nil))) else AVal.nil)))

@[simp] def valid_length_p_typed (__xal_var_op : Int) (__xal_var_n : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_n) <= (aFxWrap wal_max_bytes_typed))) && (if _h : (aFxWrap __xal_var_op) = (aFxWrap 1) then (decide ((aFxWrap __xal_var_n) >= (aFxWrap 22))) else (if _h : (aFxWrap __xal_var_op) = (aFxWrap 2) then (decide ((aFxWrap __xal_var_n) = (aFxWrap 16))) else (if _h : (aFxWrap __xal_var_op) = (aFxWrap 3) then (decide ((aFxWrap __xal_var_n) >= (aFxWrap 4))) else false))))

/-- Alien type: Int -/
def db_u60_max : AVal :=
  (aRet61 (AVal.int 1152921504606846975))

def db_u60_max_int : Int :=
  1152921504606846975

@[simp] def db_u60_max_typed : Int :=
  1152921504606846975

/-- Alien type: Int -/
def db_i61_max : AVal :=
  (aRet61 (AVal.int 1152921504606846975))

def db_i61_max_int : Int :=
  1152921504606846975

@[simp] def db_i61_max_typed : Int :=
  1152921504606846975

/-- Alien type: Int -/
def db_i61_min : AVal :=
  (aRet61 (aFxSub (AVal.int (-1152921504606846975)) (AVal.int 1)))

def db_i61_min_int : Int :=
  (aFxSubInt (-1152921504606846975) 1)

@[simp] def db_i61_min_typed : Int :=
  (aFxSubInt (-1152921504606846975) 1)

/-- Alien type: Int -/
def db_max_row_bytes : AVal :=
  (aRet61 (AVal.int 4194304))

def db_max_row_bytes_int : Int :=
  4194304

@[simp] def db_max_row_bytes_typed : Int :=
  4194304

/-- Alien type: Int -/
def db_max_str_bytes : AVal :=
  (aRet61 (AVal.int 4194304))

def db_max_str_bytes_int : Int :=
  4194304

@[simp] def db_max_str_bytes_typed : Int :=
  4194304

/-- Alien type: (n : Int) -> Bool -/
def db_u60_valid_p (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (if aTruth (aGe __xal_var_n (AVal.int 0)) then (aLe __xal_var_n db_u60_max) else AVal.nil))

@[simp] def db_u60_valid_p_typed (__xal_var_n : Int) : Bool :=
  (if _h : __xal_var_n >= 0 then (decide (__xal_var_n <= db_u60_max_typed)) else false)

/-- Alien type: (n : Int) -> Bool -/
def db_i61_valid_p (__xal_var_n : AVal) : AVal :=
  (aGuardTy (aIsInt __xal_var_n) __xal_var_n (if aTruth (aGe __xal_var_n db_i61_min) then (aLe __xal_var_n db_i61_max) else AVal.nil))

@[simp] def db_i61_valid_p_typed (__xal_var_n : Int) : Bool :=
  (if _h : __xal_var_n >= db_i61_min_typed then (decide (__xal_var_n <= db_i61_max_typed)) else false)

/-- Alien type: (x : Int) -> Bool -/
def fixp (__xal_var_x : AVal) : AVal :=
  (aGuardTy (aIsInt __xal_var_x) __xal_var_x (if aTruth (aGe __xal_var_x (AVal.int (-1152921504606846976))) then (aLe __xal_var_x (AVal.int 1152921504606846975)) else AVal.nil))

@[simp] def fixp_typed (__xal_var_x : Int) : Bool :=
  ((decide (__xal_var_x >= (-1152921504606846976))) && (decide (__xal_var_x <= 1152921504606846975)))

/-- Alien type: (n : Int) -> (start : Int) -> Int -/
def layout_word (__xal_var_n : AVal) (__xal_var_start : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_start) (aRet61 (aFxAdd (aFxAdd (aFxAdd (AVal.int 64) (aFxMul (aFxAdd __xal_var_start __xal_var_n) (AVal.int 16))) (aFxMul (AVal.int 4096) (AVal.int 65536))) (aFxMul __xal_var_start (AVal.int 4294967296))))))

def layout_word_int (__xal_var_n : Int) (__xal_var_start : Int) : Int :=
  (aFxAddInt (aFxAddInt (aFxAddInt 64 (aFxMulInt (aFxAddInt __xal_var_start __xal_var_n) 16)) (aFxMulInt 4096 65536)) (aFxMulInt __xal_var_start 4294967296))

@[simp] def layout_word_typed (__xal_var_n : Int) (__xal_var_start : Int) : Int :=
  (aFxAddInt (aFxAddInt (aFxAddInt 64 (aFxMulInt (aFxAddInt __xal_var_start __xal_var_n) 16)) (aFxMulInt 4096 65536)) (aFxMulInt __xal_var_start 4294967296))

/-- Alien type: Int -/
def pv_err_read : AVal :=
  (aRet61 (AVal.int 1))

def pv_err_read_int : Int :=
  1

@[simp] def pv_err_read_typed : Int :=
  1

/-- Alien type: Int -/
def pv_err_count : AVal :=
  (aRet61 (AVal.int 2))

def pv_err_count_int : Int :=
  2

@[simp] def pv_err_count_typed : Int :=
  2

/-- Alien type: Int -/
def pv_err_write : AVal :=
  (aRet61 (AVal.int 3))

def pv_err_write_int : Int :=
  3

@[simp] def pv_err_write_typed : Int :=
  3

/-- Alien type: Int -/
def pv_err_swap : AVal :=
  (aRet61 (AVal.int 4))

def pv_err_swap_int : Int :=
  4

@[simp] def pv_err_swap_typed : Int :=
  4

/-- Alien type: Int -/
def pv_err_inject : AVal :=
  (aRet61 (AVal.int 5))

def pv_err_inject_int : Int :=
  5

@[simp] def pv_err_inject_typed : Int :=
  5

/-- Alien type: (sr : Shardrange) -> (pk : Int) -> Bool -/
def pk_in_range_p (__xal_var_sr : AVal) (__xal_var_pk : AVal) : AVal :=
  (aGuardTy ((aIsRawStruct 0 "__struct_shardrange" 3) __xal_var_sr) __xal_var_sr (aGuard (aIn61 __xal_var_pk) (if aTruth (aFxGe __xal_var_pk (shardrange_pk_min __xal_var_sr)) then (aFxLe __xal_var_pk (shardrange_pk_max __xal_var_sr)) else AVal.nil)))

/-- Alien type: (a : Shardrange) -> (b : Shardrange) -> Bool -/
def ranges_overlap_p (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuardTy ((aIsRawStruct 0 "__struct_shardrange" 3) __xal_var_a) __xal_var_a (aGuardTy ((aIsRawStruct 0 "__struct_shardrange" 3) __xal_var_b) __xal_var_b (if aTruth (aFxLe (shardrange_pk_min __xal_var_a) (shardrange_pk_max __xal_var_b)) then (aFxLe (shardrange_pk_min __xal_var_b) (shardrange_pk_max __xal_var_a)) else AVal.nil)))

/-- Alien type: Int -/
def tables : AVal :=
  (aRet61 (AVal.int 32))

def tables_int : Int :=
  32

@[simp] def tables_typed : Int :=
  32

/-- Alien type: Int -/
def subscriptions : AVal :=
  (aRet61 (AVal.int 64))

def subscriptions_int : Int :=
  64

@[simp] def subscriptions_typed : Int :=
  64

/-- Alien type: Int -/
def rows : AVal :=
  (aRet61 (AVal.int 256))

def rows_int : Int :=
  256

@[simp] def rows_typed : Int :=
  256

/-- Alien type: (id : Int) -> Int -/
def sub_offset (__xal_var_id : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_id) (aRet61 (aFxAdd (AVal.int 24) (aFxMul (aFxSub __xal_var_id (AVal.int 1)) (AVal.int 88)))))

def sub_offset_int (__xal_var_id : Int) : Int :=
  (aFxAddInt 24 (aFxMulInt (aFxSubInt __xal_var_id 1) 88))

@[simp] def sub_offset_typed (__xal_var_id : Int) : Int :=
  (aFxAddInt 24 (aFxMulInt (aFxSubInt __xal_var_id 1) 88))

/-- Alien type: (id : Int) -> Int -/
def table_offset (__xal_var_id : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_id) (aRet61 (aFxAdd (sub_offset (aFxAdd subscriptions (AVal.int 1))) (aFxMul __xal_var_id (aFxAdd (AVal.int 24) (aFxMul rows (AVal.int 16)))))))

@[simp] def table_offset_typed (__xal_var_id : Int) : Int :=
  (aFxAddInt (sub_offset_typed (aFxAddInt subscriptions_typed 1)) (aFxMulInt __xal_var_id (aFxAddInt 24 (aFxMulInt rows_typed 16))))

/-- Alien type: (table : Int) -> (index : Int) -> Int -/
def row_offset (__xal_var_table : AVal) (__xal_var_index : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_table) (aGuard (aIn61 __xal_var_index) (aRet61 (aFxAdd (aFxAdd __xal_var_table (AVal.int 24)) (aFxMul __xal_var_index (AVal.int 16))))))

def row_offset_int (__xal_var_table : Int) (__xal_var_index : Int) : Int :=
  (aFxAddInt (aFxAddInt __xal_var_table 24) (aFxMulInt __xal_var_index 16))

@[simp] def row_offset_typed (__xal_var_table : Int) (__xal_var_index : Int) : Int :=
  (aFxAddInt (aFxAddInt __xal_var_table 24) (aFxMulInt __xal_var_index 16))

/-- Alien type: (x : Int) -> Bool -/
def signed_word_p (__xal_var_x : AVal) : AVal :=
  (aGuardTy (aIsInt __xal_var_x) __xal_var_x (let __xal_or := (aIsFix61 __xal_var_x); if aTruth __xal_or then __xal_or else (if aTruth (aGe __xal_var_x (AVal.int (-9223372036854775808))) then (aLe __xal_var_x (AVal.int 9223372036854775807)) else AVal.nil)))

/-- Alien type: (kind : Int) -> (a : Int) -> (b : Int) -> (value : Int) -> Int -/
def contribution (__xal_var_kind : AVal) (__xal_var_a : AVal) (__xal_var_b : AVal) (__xal_var_value : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_kind) (aGuardTy (aIsInt __xal_var_a) __xal_var_a (aGuardTy (aIsInt __xal_var_b) __xal_var_b (aGuardTy (aIsInt __xal_var_value) __xal_var_value (let __xal_ret := (if aTruth (if aTruth (aLe __xal_var_a __xal_var_value) then (aLe __xal_var_value __xal_var_b) else AVal.nil) then (if aTruth (aFxEq __xal_var_kind (AVal.int 2)) then (AVal.int 1) else __xal_var_value) else (AVal.int 0)); (aGuardTy (aIsInt __xal_ret) __xal_ret __xal_ret))))))

@[simp] def contribution_typed (__xal_var_kind : Int) (__xal_var_a : Int) (__xal_var_b : Int) (__xal_var_value : Int) : Int :=
  (if _h : ((decide (__xal_var_a <= __xal_var_value)) && (decide (__xal_var_value <= __xal_var_b))) then (if _h : (aFxWrap __xal_var_kind) = (aFxWrap 2) then 1 else __xal_var_value) else 0)

/-- Alien type: (lo : Int) -> (hi : Int) -> Int -/
def join_sum (__xal_var_lo : AVal) (__xal_var_hi : AVal) : AVal :=
  (aGuardTy (aIsInt __xal_var_lo) __xal_var_lo (aGuard (aIn61 __xal_var_hi) (let __xal_ret := (if aTruth (if aTruth (aLt __xal_var_lo (AVal.int 0)) then (aFxEq __xal_var_hi (AVal.int (-1))) else (aFxEq __xal_var_hi (AVal.int 0))) then __xal_var_lo else (aAdd __xal_var_lo (aMul (aAdd __xal_var_hi (if aTruth (aLt __xal_var_lo (AVal.int 0)) then (AVal.int 1) else (AVal.int 0))) (AVal.int 18446744073709551616)))); (aGuardTy (aIsInt __xal_ret) __xal_ret __xal_ret))))

@[simp] def join_sum_typed (__xal_var_lo : Int) (__xal_var_hi : Int) : Int :=
  (if _h : (if _h : __xal_var_lo < 0 then (decide ((aFxWrap __xal_var_hi) = (aFxWrap (-1)))) else (decide ((aFxWrap __xal_var_hi) = (aFxWrap 0)))) then __xal_var_lo else (__xal_var_lo + ((__xal_var_hi + (if _h : __xal_var_lo < 0 then 1 else 0)) * 18446744073709551616)))

/-- Alien type: Int -/
def max_rows : AVal :=
  (aRet61 (AVal.int 200000))

def max_rows_int : Int :=
  200000

@[simp] def max_rows_typed : Int :=
  200000

/-- Alien type: (n : Int) -> Bool -/
def valid_rows_p (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (if aTruth (aGt __xal_var_n (AVal.int 0)) then (aLe __xal_var_n max_rows) else AVal.nil))

@[simp] def valid_rows_p_typed (__xal_var_n : Int) : Bool :=
  (if _h : __xal_var_n > 0 then (decide (__xal_var_n <= max_rows_typed)) else false)

/-- Alien type: Int -/
def not_sent : AVal :=
  (aRet61 (AVal.int 254))

def not_sent_int : Int :=
  254

@[simp] def not_sent_typed : Int :=
  254

/-- Alien type: Int -/
def lost : AVal :=
  (aRet61 (AVal.int 255))

def lost_int : Int :=
  255

@[simp] def lost_typed : Int :=
  255

/-- Alien type: (rk : Int) -> (lo : Int) -> (hi : Int) -> Bool -/
def in_p (__xal_var_rk : AVal) (__xal_var_lo : AVal) (__xal_var_hi : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_rk) (aGuard (aIn61 __xal_var_lo) (aGuard (aIn61 __xal_var_hi) (if aTruth (aFxLe __xal_var_lo __xal_var_rk) then (aFxLe __xal_var_rk __xal_var_hi) else AVal.nil))))

@[simp] def in_p_typed (__xal_var_rk : Int) (__xal_var_lo : Int) (__xal_var_hi : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_lo) <= (aFxWrap __xal_var_rk))) && (decide ((aFxWrap __xal_var_rk) <= (aFxWrap __xal_var_hi))))

/-- Alien type: (st : Int) -> Bool -/
def reroute_p (__xal_var_st : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_st) (let __xal_or := (aFxEq __xal_var_st (AVal.int 6)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_st (AVal.int 7)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_st (AVal.int 8)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_st not_sent)))))

@[simp] def reroute_p_typed (__xal_var_st : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_st) = (aFxWrap 6) then true else (if _h : (aFxWrap __xal_var_st) = (aFxWrap 7) then true else (if _h : (aFxWrap __xal_var_st) = (aFxWrap 8) then true else (decide ((aFxWrap __xal_var_st) = (aFxWrap not_sent_typed))))))

/-- Alien type: (src : Danroute) -> (dst : Danroute) -> (lo : Int) -> (hi : Int) -> AVal -/
def move_ranges (__xal_var_src : AVal) (__xal_var_dst : AVal) (__xal_var_lo : AVal) (__xal_var_hi : AVal) : AVal :=
  (aGuardTy ((aIsRawStruct 0 "__struct_danroute" 6) __xal_var_src) __xal_var_src (aGuardTy ((aIsRawStruct 0 "__struct_danroute" 6) __xal_var_dst) __xal_var_dst (aGuard (aIn61 __xal_var_lo) (aGuard (aIn61 __xal_var_hi) (let __xal_ret := (let __xal_var_slo := (danroute_lo __xal_var_src); (let __xal_var_shi := (danroute_hi __xal_var_src); (let __xal_var_dlo := (danroute_lo __xal_var_dst); (let __xal_var_dhi := (danroute_hi __xal_var_dst); (let __xal_var_ns := (if aTruth (let __xal_or := (aFxGt __xal_var_lo __xal_var_hi); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_lo __xal_var_slo); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_hi __xal_var_shi))) then AVal.nil else (if aTruth (if aTruth (aFxEq __xal_var_lo __xal_var_slo) then (aFxEq __xal_var_hi __xal_var_shi) else AVal.nil) then (aCons (AVal.int 1) (AVal.int 0)) else (if aTruth (aFxEq __xal_var_lo __xal_var_slo) then (aCons (aFxAdd __xal_var_hi (AVal.int 1)) __xal_var_shi) else (if aTruth (aFxEq __xal_var_hi __xal_var_shi) then (aCons __xal_var_slo (aFxSub __xal_var_lo (AVal.int 1))) else AVal.nil)))); (let __xal_var_nd := (if aTruth (aFxGt __xal_var_dlo __xal_var_dhi) then (aCons __xal_var_lo __xal_var_hi) else (if aTruth (if aTruth (aFxLt __xal_var_dhi __xal_var_lo) then (aFxEq (aFxAdd __xal_var_dhi (AVal.int 1)) __xal_var_lo) else AVal.nil) then (aCons __xal_var_dlo __xal_var_hi) else (if aTruth (if aTruth (aFxLt __xal_var_hi __xal_var_dlo) then (aFxEq (aFxAdd __xal_var_hi (AVal.int 1)) __xal_var_dlo) else AVal.nil) then (aCons __xal_var_lo __xal_var_dhi) else AVal.nil))); (if aTruth (let __xal_or := (aNull __xal_var_ns); if aTruth __xal_or then __xal_or else (aNull __xal_var_nd)) then AVal.nil else (AVal.vec [(aCar __xal_var_ns), (aCdr __xal_var_ns), (aCar __xal_var_nd), (aCdr __xal_var_nd)])))))))); (aGuardTy (aIsOpt (aIsTuple 4) __xal_ret) __xal_ret __xal_ret))))))

/-- Alien type: (b : Int) -> Bool -/
def ident_start_p (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_b) (let __xal_or := (if aTruth (aFxGe __xal_var_b (AVal.int 65)) then (aFxLe __xal_var_b (AVal.int 90)) else AVal.nil); if aTruth __xal_or then __xal_or else (let __xal_or := (if aTruth (aFxGe __xal_var_b (AVal.int 97)) then (aFxLe __xal_var_b (AVal.int 122)) else AVal.nil); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_b (AVal.int 95)))))

@[simp] def ident_start_p_typed (__xal_var_b : Int) : Bool :=
  ((((decide ((aFxWrap __xal_var_b) >= (aFxWrap 65))) && (decide ((aFxWrap __xal_var_b) <= (aFxWrap 90)))) || ((decide ((aFxWrap __xal_var_b) >= (aFxWrap 97))) && (decide ((aFxWrap __xal_var_b) <= (aFxWrap 122))))) || (decide ((aFxWrap __xal_var_b) = (aFxWrap 95))))

/-- Alien type: (b : Int) -> Bool -/
def ident_cont_p (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_b) (let __xal_or := (ident_start_p __xal_var_b); if aTruth __xal_or then __xal_or else (if aTruth (aFxGe __xal_var_b (AVal.int 48)) then (aFxLe __xal_var_b (AVal.int 57)) else AVal.nil)))

@[simp] def ident_cont_p_typed (__xal_var_b : Int) : Bool :=
  ((ident_start_p_typed __xal_var_b) || ((decide ((aFxWrap __xal_var_b) >= (aFxWrap 48))) && (decide ((aFxWrap __xal_var_b) <= (aFxWrap 57)))))

/-- Alien type: Int -/
def inl_max : AVal :=
  (aRet61 (AVal.int 64))

def inl_max_int : Int :=
  64

@[simp] def inl_max_typed : Int :=
  64

/-- Alien type: (ln : Int) -> Int -/
def inl_count (__xal_var_ln : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ln) (aRet61 (if aTruth (aFxLe __xal_var_ln (AVal.int 6)) then (AVal.int 1) else (aFxAdd (AVal.int 1) (aFxDiv (aFxAdd (aFxSub __xal_var_ln (AVal.int 6)) (AVal.int 6)) (AVal.int 7))))))

def inl_count_int (__xal_var_ln : Int) : Int :=
  (if (aFxWrap __xal_var_ln) <= (aFxWrap 6) then 1 else (aFxAddInt 1 (aFxDivInt (aFxAddInt (aFxSubInt __xal_var_ln 6) 6) 7)))

@[simp] def inl_count_typed (__xal_var_ln : Int) : Int :=
  (if _h : (aFxWrap __xal_var_ln) <= (aFxWrap 6) then 1 else (aFxAddInt 1 (aFxDivInt (aFxAddInt (aFxSubInt __xal_var_ln 6) 6) 7)))

/-- Alien type: (h : Int) -> Int -/
def inl_head_count (__xal_var_h : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h) (aRet61 (aFxAnd (aFxShr (aFxXor __xal_var_h (AVal.int (-1152921504606846976))) (AVal.int 48)) (AVal.int 15))))

def inl_head_count_int (__xal_var_h : Int) : Int :=
  (aFxAndInt (aFxShrInt (aFxXorInt __xal_var_h (-1152921504606846976)) 48) 15)

@[simp] def inl_head_count_typed (__xal_var_h : Int) : Int :=
  (aFxAndInt (aFxShrInt (aFxXorInt __xal_var_h (-1152921504606846976)) 48) 15)

/-- Alien type: (h : Int) -> Int -/
def inl_head_base (__xal_var_h : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h) (aRet61 (aFxAnd (aFxShr (aFxXor __xal_var_h (AVal.int (-1152921504606846976))) (AVal.int 52)) (AVal.int 31))))

def inl_head_base_int (__xal_var_h : Int) : Int :=
  (aFxAndInt (aFxShrInt (aFxXorInt __xal_var_h (-1152921504606846976)) 52) 31)

@[simp] def inl_head_base_typed (__xal_var_h : Int) : Int :=
  (aFxAndInt (aFxShrInt (aFxXorInt __xal_var_h (-1152921504606846976)) 52) 31)

/-- Alien type: (h : Int) -> Bool -/
def inl_head_ok_p (__xal_var_h : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h) ((fun __xal_var_k __xal_var_b => (if aTruth (aFxLt __xal_var_h (AVal.int 0)) then (if aTruth (aFxLt (aFxXor __xal_var_h (AVal.int (-1152921504606846976))) (AVal.int 144115188075855872)) then (if aTruth (aFxGe __xal_var_k (AVal.int 1)) then (if aTruth (aFxLe __xal_var_k (AVal.int 10)) then (aFxLe (aFxAdd __xal_var_b (aFxSub __xal_var_k (AVal.int 1))) (AVal.int 31)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)) (inl_head_count __xal_var_h) (inl_head_base __xal_var_h)))

def inl_head_ok_p_typed (__xal_var_h : Int) : Bool :=
  (let __xal_pb_0 := (inl_head_count_typed __xal_var_h); (let __xal_pb_1 := (inl_head_base_typed __xal_var_h); (let __xal_var_k := __xal_pb_0; (let __xal_var_b := __xal_pb_1; (((((decide ((aFxWrap __xal_var_h) < (aFxWrap 0))) && (decide ((aFxWrap (aFxXorInt __xal_var_h (-1152921504606846976))) < (aFxWrap 144115188075855872)))) && (decide ((aFxWrap __xal_var_k) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_k) <= (aFxWrap 10)))) && (decide ((aFxWrap (aFxAddInt __xal_var_b (aFxSubInt __xal_var_k 1))) <= (aFxWrap 31))))))))

/-- Alien type: (w : Int) -> Bool -/
def inl_word_ok_p (__xal_var_w : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (if aTruth (aFxGe __xal_var_w (AVal.int 0)) then (aFxLt __xal_var_w (AVal.int 72057594037927936)) else AVal.nil))

@[simp] def inl_word_ok_p_typed (__xal_var_w : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_w) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_w) < (aFxWrap 72057594037927936))))

mutual
/-- Alien type: (sr : Shardrange) -> (prior : List Shardrange) -> Bool -/
def check_disjoint_against (fuel : Nat) (__xal_var_sr : AVal) (__xal_var_prior : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy ((aIsRawStruct 0 "__struct_shardrange" 3) __xal_var_sr) __xal_var_sr (aGuardTy (aIsList __xal_var_prior) __xal_var_prior (if aTruth (aNull __xal_var_prior) then aTrue else (if aTruth (ranges_overlap_p __xal_var_sr (aCar __xal_var_prior)) then AVal.nil else (check_disjoint_against fuel __xal_var_sr (aCdr __xal_var_prior))))))

/-- Alien type: (rs : List Danroute) -> (rk : Int) -> (fallback : AVal) -> AVal -/
def route_for (fuel : Nat) (__xal_var_rs : AVal) (__xal_var_rk : AVal) (__xal_var_fallback : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_rs) __xal_var_rs (aGuard (aIn61 __xal_var_rk) (aGuardTy (aIsOpt (aIsRawStruct 0 "__struct_danroute" 6) __xal_var_fallback) __xal_var_fallback (let __xal_ret := (if aTruth (aNull __xal_var_rs) then __xal_var_fallback else (let __xal_var_r := (aCar __xal_var_rs); (if aTruth (aNot (in_p __xal_var_rk (danroute_lo __xal_var_r) (danroute_hi __xal_var_r))) then (route_for fuel (aCdr __xal_var_rs) __xal_var_rk __xal_var_fallback) else (if aTruth (in_p __xal_var_rk (danroute_flo __xal_var_r) (danroute_fhi __xal_var_r)) then (route_for fuel (aCdr __xal_var_rs) __xal_var_rk (if aTruth (aNull __xal_var_fallback) then __xal_var_r else __xal_var_fallback)) else __xal_var_r)))); (aGuardTy (aIsOpt (aIsRawStruct 0 "__struct_danroute" 6) __xal_ret) __xal_ret __xal_ret)))))

/-- Alien type: (rs : List Danroute) -> (gid : Int) -> AVal -/
def route_gid (fuel : Nat) (__xal_var_rs : AVal) (__xal_var_gid : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_rs) __xal_var_rs (aGuard (aIn61 __xal_var_gid) (let __xal_ret := (if aTruth (aNull __xal_var_rs) then AVal.nil else (if aTruth (aFxEq (danroute_gid (aCar __xal_var_rs)) __xal_var_gid) then (aCar __xal_var_rs) else (route_gid fuel (aCdr __xal_var_rs) __xal_var_gid))); (aGuardTy (aIsOpt (aIsRawStruct 0 "__struct_danroute" 6) __xal_ret) __xal_ret __xal_ret))))

end

end AlienDbExtracted
