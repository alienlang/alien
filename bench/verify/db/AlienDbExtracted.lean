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
  (aRet61 (aSub (AVal.int (-1152921504606846975)) (AVal.int 1)))

def db_i61_min_int : Int :=
  ((-1152921504606846975) - 1)

@[simp] def db_i61_min_typed : Int :=
  ((-1152921504606846975) - 1)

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

/-- Alien type: (sr : Shardrange) -> (prior : List Shardrange) -> Bool -/
def check_disjoint_against (fuel : Nat) (__xal_var_sr : AVal) (__xal_var_prior : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy ((aIsRawStruct 0 "__struct_shardrange" 3) __xal_var_sr) __xal_var_sr (aGuardTy (aIsList __xal_var_prior) __xal_var_prior (if aTruth (aNull __xal_var_prior) then aTrue else (if aTruth (ranges_overlap_p __xal_var_sr (aCar __xal_var_prior)) then AVal.nil else (check_disjoint_against fuel __xal_var_sr (aCdr __xal_var_prior))))))

end AlienDbExtracted
