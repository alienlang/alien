-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace TlsSansIoExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

/-- Alien type: Int -/
def sansio_cs_aes128_gcm : AVal :=
  (aRet61 (AVal.int 4865))

def sansio_cs_aes128_gcm_int : Int :=
  4865

@[simp] def sansio_cs_aes128_gcm_typed : Int :=
  4865

/-- Alien type: Int -/
def sansio_cs_aes256_gcm : AVal :=
  (aRet61 (AVal.int 4866))

def sansio_cs_aes256_gcm_int : Int :=
  4866

@[simp] def sansio_cs_aes256_gcm_typed : Int :=
  4866

/-- Alien type: Int -/
def sansio_cs_chacha20 : AVal :=
  (aRet61 (AVal.int 4867))

def sansio_cs_chacha20_int : Int :=
  4867

@[simp] def sansio_cs_chacha20_typed : Int :=
  4867

/-- Alien type: Int -/
def sansio_suite_gcm : AVal :=
  (aRet61 (AVal.int 1))

def sansio_suite_gcm_int : Int :=
  1

@[simp] def sansio_suite_gcm_typed : Int :=
  1

/-- Alien type: Int -/
def sansio_suite_chacha : AVal :=
  (aRet61 (AVal.int 2))

def sansio_suite_chacha_int : Int :=
  2

@[simp] def sansio_suite_chacha_typed : Int :=
  2

/-- Alien type: Int -/
def sansio_limit_gcm : AVal :=
  (aRet61 (AVal.int 8388608))

def sansio_limit_gcm_int : Int :=
  8388608

@[simp] def sansio_limit_gcm_typed : Int :=
  8388608

/-- Alien type: Int -/
def sansio_limit_chacha : AVal :=
  (aRet61 (AVal.int 281474976710655))

def sansio_limit_chacha_int : Int :=
  281474976710655

@[simp] def sansio_limit_chacha_typed : Int :=
  281474976710655

/-- Alien type: Int -/
def sansio_stage_ch_sent : AVal :=
  (aRet61 (AVal.int 1))

def sansio_stage_ch_sent_int : Int :=
  1

@[simp] def sansio_stage_ch_sent_typed : Int :=
  1

/-- Alien type: Int -/
def sansio_stage_sh_done : AVal :=
  (aRet61 (AVal.int 2))

def sansio_stage_sh_done_int : Int :=
  2

@[simp] def sansio_stage_sh_done_typed : Int :=
  2

/-- Alien type: Int -/
def sansio_stage_ee_done : AVal :=
  (aRet61 (AVal.int 3))

def sansio_stage_ee_done_int : Int :=
  3

@[simp] def sansio_stage_ee_done_typed : Int :=
  3

/-- Alien type: Int -/
def sansio_stage_cert_done : AVal :=
  (aRet61 (AVal.int 4))

def sansio_stage_cert_done_int : Int :=
  4

@[simp] def sansio_stage_cert_done_typed : Int :=
  4

/-- Alien type: Int -/
def sansio_stage_cv_done : AVal :=
  (aRet61 (AVal.int 5))

def sansio_stage_cv_done_int : Int :=
  5

@[simp] def sansio_stage_cv_done_typed : Int :=
  5

/-- Alien type: Int -/
def sansio_stage_ready : AVal :=
  (aRet61 (AVal.int 6))

def sansio_stage_ready_int : Int :=
  6

@[simp] def sansio_stage_ready_typed : Int :=
  6

/-- Alien type: Int -/
def sansio_stage_hrr_sent : AVal :=
  (aRet61 (AVal.int 7))

def sansio_stage_hrr_sent_int : Int :=
  7

@[simp] def sansio_stage_hrr_sent_typed : Int :=
  7

/-- Alien type: Int -/
def sansio_stage_cr_done : AVal :=
  (aRet61 (AVal.int 8))

def sansio_stage_cr_done_int : Int :=
  8

@[simp] def sansio_stage_cr_done_typed : Int :=
  8

/-- Alien type: (stage : Int) -> Bool -/
def sansio_hrr_stage_ok_p (__xal_var_stage : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_stage) (aFxEq __xal_var_stage sansio_stage_ch_sent))

@[simp] def sansio_hrr_stage_ok_p_typed (__xal_var_stage : Int) : Bool :=
  (decide ((aFxWrap __xal_var_stage) = (aFxWrap sansio_stage_ch_sent_typed)))

/-- Alien type: Int -/
def max_plaintext : AVal :=
  (aRet61 (AVal.int 16384))

def max_plaintext_int : Int :=
  16384

@[simp] def max_plaintext_typed : Int :=
  16384

/-- Alien type: Int -/
def max_ciphertext : AVal :=
  (aRet61 (AVal.int 16640))

def max_ciphertext_int : Int :=
  16640

@[simp] def max_ciphertext_typed : Int :=
  16640

/-- Alien type: (rlen : Int) -> (wlen : Int) -> Bool -/
def sansio_record_len_ok_p (__xal_var_rlen : AVal) (__xal_var_wlen : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_rlen) (aGuard (aIn61 __xal_var_wlen) (if aTruth (aFxGe __xal_var_rlen (AVal.int 22)) then (if aTruth (aFxLe __xal_var_rlen (AVal.int 16645)) then (if aTruth (aFxEq (aFxAdd (AVal.int 5) __xal_var_wlen) __xal_var_rlen) then (aFxLe __xal_var_wlen max_ciphertext) else AVal.nil) else AVal.nil) else AVal.nil)))

@[simp] def sansio_record_len_ok_p_typed (__xal_var_rlen : Int) (__xal_var_wlen : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_rlen) >= (aFxWrap 22) then (if _h : (aFxWrap __xal_var_rlen) <= (aFxWrap 16645) then (if _h : (aFxWrap (aFxAddInt 5 __xal_var_wlen)) = (aFxWrap __xal_var_rlen) then (decide ((aFxWrap __xal_var_wlen) <= (aFxWrap max_ciphertext_typed))) else false) else false) else false)

/-- Alien type: Int -/
def max_hs_frag : AVal :=
  (aRet61 (AVal.int 16384))

def max_hs_frag_int : Int :=
  16384

@[simp] def max_hs_frag_typed : Int :=
  16384

/-- Alien type: Int -/
def max_cert_chain_bytes : AVal :=
  (aRet61 (AVal.int 12288))

def max_cert_chain_bytes_int : Int :=
  12288

@[simp] def max_cert_chain_bytes_typed : Int :=
  12288

/-- Alien type: Int -/
def max_classical_certs : AVal :=
  (aRet61 (AVal.int 4))

def max_classical_certs_int : Int :=
  4

@[simp] def max_classical_certs_typed : Int :=
  4

/-- Alien type: Int -/
def max_pqc_certs : AVal :=
  (aRet61 (AVal.int 2))

def max_pqc_certs_int : Int :=
  2

@[simp] def max_pqc_certs_typed : Int :=
  2

/-- Alien type: Int -/
def grp_x25519 : AVal :=
  (aRet61 (AVal.int 29))

def grp_x25519_int : Int :=
  29

@[simp] def grp_x25519_typed : Int :=
  29

/-- Alien type: Int -/
def grp_x25519_mlkem768 : AVal :=
  (aRet61 (AVal.int 4588))

def grp_x25519_mlkem768_int : Int :=
  4588

@[simp] def grp_x25519_mlkem768_typed : Int :=
  4588

/-- Alien type: (ctag : Int) -> Int -/
def ctag__gtcipher (__xal_var_ctag : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ctag) (aRet61 (if aTruth (aFxEq __xal_var_ctag (AVal.int 1)) then sansio_cs_aes128_gcm else (if aTruth (aFxEq __xal_var_ctag (AVal.int 2)) then sansio_cs_aes256_gcm else (if aTruth (aFxEq __xal_var_ctag (AVal.int 3)) then sansio_cs_chacha20 else (AVal.int 0))))))

@[simp] def ctag__gtcipher_typed (__xal_var_ctag : Int) : Int :=
  (if _h : (aFxWrap __xal_var_ctag) = (aFxWrap 1) then sansio_cs_aes128_gcm_typed else (if _h : (aFxWrap __xal_var_ctag) = (aFxWrap 2) then sansio_cs_aes256_gcm_typed else (if _h : (aFxWrap __xal_var_ctag) = (aFxWrap 3) then sansio_cs_chacha20_typed else 0)))

/-- Alien type: (cipher : Int) -> Int -/
def cipher__gtctag (__xal_var_cipher : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cipher) (aRet61 (if aTruth (aFxEq __xal_var_cipher sansio_cs_aes128_gcm) then (AVal.int 1) else (if aTruth (aFxEq __xal_var_cipher sansio_cs_aes256_gcm) then (AVal.int 2) else (if aTruth (aFxEq __xal_var_cipher sansio_cs_chacha20) then (AVal.int 3) else (AVal.int 0))))))

@[simp] def cipher__gtctag_typed (__xal_var_cipher : Int) : Int :=
  (if _h : (aFxWrap __xal_var_cipher) = (aFxWrap sansio_cs_aes128_gcm_typed) then 1 else (if _h : (aFxWrap __xal_var_cipher) = (aFxWrap sansio_cs_aes256_gcm_typed) then 2 else (if _h : (aFxWrap __xal_var_cipher) = (aFxWrap sansio_cs_chacha20_typed) then 3 else 0)))

/-- Alien type: (cipher : Int) -> Int -/
def cipher__gthalg (__xal_var_cipher : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cipher) (aRet61 (if aTruth (aFxEq __xal_var_cipher sansio_cs_aes256_gcm) then (AVal.int 2) else (AVal.int 1))))

@[simp] def cipher__gthalg_typed (__xal_var_cipher : Int) : Int :=
  (if _h : (aFxWrap __xal_var_cipher) = (aFxWrap sansio_cs_aes256_gcm_typed) then 2 else 1)

/-- Alien type: (cipher : Int) -> Int -/
def cipher__gtsuite_id (__xal_var_cipher : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cipher) (aRet61 (if aTruth (aFxEq __xal_var_cipher sansio_cs_chacha20) then sansio_suite_chacha else sansio_suite_gcm)))

@[simp] def cipher__gtsuite_id_typed (__xal_var_cipher : Int) : Int :=
  (if _h : (aFxWrap __xal_var_cipher) = (aFxWrap sansio_cs_chacha20_typed) then sansio_suite_chacha_typed else sansio_suite_gcm_typed)

/-- Alien type: (cipher : Int) -> Int -/
def cipher__gtaead_limit (__xal_var_cipher : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cipher) (aRet61 (if aTruth (aFxEq __xal_var_cipher sansio_cs_chacha20) then sansio_limit_chacha else sansio_limit_gcm)))

@[simp] def cipher__gtaead_limit_typed (__xal_var_cipher : Int) : Int :=
  (if _h : (aFxWrap __xal_var_cipher) = (aFxWrap sansio_cs_chacha20_typed) then sansio_limit_chacha_typed else sansio_limit_gcm_typed)

/-- Alien type: Int -/
def qso_suite_gcm128 : AVal :=
  (aRet61 (AVal.int 4865))

def qso_suite_gcm128_int : Int :=
  4865

@[simp] def qso_suite_gcm128_typed : Int :=
  4865

/-- Alien type: Int -/
def qso_aead_limit_gcm : AVal :=
  (aRet61 (AVal.int 8388608))

def qso_aead_limit_gcm_int : Int :=
  8388608

@[simp] def qso_aead_limit_gcm_typed : Int :=
  8388608

/-- Alien type: Int -/
def qso_space_initial : AVal :=
  (aRet61 (AVal.int 0))

def qso_space_initial_int : Int :=
  0

@[simp] def qso_space_initial_typed : Int :=
  0

/-- Alien type: Int -/
def qso_space_handshake : AVal :=
  (aRet61 (AVal.int 1))

def qso_space_handshake_int : Int :=
  1

@[simp] def qso_space_handshake_typed : Int :=
  1

/-- Alien type: Int -/
def qso_space_1rtt : AVal :=
  (aRet61 (AVal.int 2))

def qso_space_1rtt_int : Int :=
  2

@[simp] def qso_space_1rtt_typed : Int :=
  2

/-- Alien type: Int -/
def max_hs_buf : AVal :=
  (aRet61 (AVal.int 16384))

def max_hs_buf_int : Int :=
  16384

@[simp] def max_hs_buf_typed : Int :=
  16384

/-- Alien type: (x : Int) -> Int -/
def bswap32 (__xal_var_x : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aRet61 (aFxOr (aFxShl (aFxAnd __xal_var_x (AVal.int 255)) (AVal.int 24)) (aFxOr (aFxShl (aFxAnd (aFxShr __xal_var_x (AVal.int 8)) (AVal.int 255)) (AVal.int 16)) (aFxOr (aFxShl (aFxAnd (aFxShr __xal_var_x (AVal.int 16)) (AVal.int 255)) (AVal.int 8)) (aFxAnd (aFxShr __xal_var_x (AVal.int 24)) (AVal.int 255)))))))

def bswap32_int (__xal_var_x : Int) : Int :=
  (aFxOrInt (aFxShlInt (aFxAndInt __xal_var_x 255) 24) (aFxOrInt (aFxShlInt (aFxAndInt (aFxShrInt __xal_var_x 8) 255) 16) (aFxOrInt (aFxShlInt (aFxAndInt (aFxShrInt __xal_var_x 16) 255) 8) (aFxAndInt (aFxShrInt __xal_var_x 24) 255))))

@[simp] def bswap32_typed (__xal_var_x : Int) : Int :=
  (aFxOrInt (aFxShlInt (aFxAndInt __xal_var_x 255) 24) (aFxOrInt (aFxShlInt (aFxAndInt (aFxShrInt __xal_var_x 8) 255) 16) (aFxOrInt (aFxShlInt (aFxAndInt (aFxShrInt __xal_var_x 16) 255) 8) (aFxAndInt (aFxShrInt __xal_var_x 24) 255))))

end TlsSansIoExtracted
