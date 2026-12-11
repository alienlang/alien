-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace Crc8FrameExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

/-- Alien type: (c : Int) -> Int -/
def crc8_bit (__xal_var_c : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_c) (aRet61 (if aTruth (aFxEq (aFxAnd __xal_var_c (AVal.int 128)) (AVal.int 0)) then (aFxAnd (aFxShl __xal_var_c (AVal.int 1)) (AVal.int 255)) else (aFxAnd (aFxXor (aFxShl __xal_var_c (AVal.int 1)) (AVal.int 7)) (AVal.int 255)))))

def crc8_bit_int (__xal_var_c : Int) : Int :=
  (if (aFxWrap (aFxAndInt __xal_var_c 128)) = (aFxWrap 0) then (aFxAndInt (aFxShlInt __xal_var_c 1) 255) else (aFxAndInt (aFxXorInt (aFxShlInt __xal_var_c 1) 7) 255))

@[simp] def crc8_bit_typed (__xal_var_c : Int) : Int :=
  (if _h : (aFxWrap (aFxAndInt __xal_var_c 128)) = (aFxWrap 0) then (aFxAndInt (aFxShlInt __xal_var_c 1) 255) else (aFxAndInt (aFxXorInt (aFxShlInt __xal_var_c 1) 7) 255))

/-- Alien type: (crc : Int) -> (b : Int) -> Int -/
def crc8_byte (__xal_var_crc : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_crc) (aGuard (aIn61 __xal_var_b) (aRet61 (let __xal_var_c0 := (aFxXor (aFxAnd __xal_var_crc (AVal.int 255)) (aFxAnd __xal_var_b (AVal.int 255))); (let __xal_var_c1 := (crc8_bit __xal_var_c0); (let __xal_var_c2 := (crc8_bit __xal_var_c1); (let __xal_var_c3 := (crc8_bit __xal_var_c2); (let __xal_var_c4 := (crc8_bit __xal_var_c3); (let __xal_var_c5 := (crc8_bit __xal_var_c4); (let __xal_var_c6 := (crc8_bit __xal_var_c5); (let __xal_var_c7 := (crc8_bit __xal_var_c6); (crc8_bit __xal_var_c7))))))))))))

@[simp] def crc8_byte_typed (__xal_var_crc : Int) (__xal_var_b : Int) : Int :=
  (let __xal_var_c0 := (aFxXorInt (aFxAndInt __xal_var_crc 255) (aFxAndInt __xal_var_b 255)); (let __xal_var_c1 := (crc8_bit_typed __xal_var_c0); (let __xal_var_c2 := (crc8_bit_typed __xal_var_c1); (let __xal_var_c3 := (crc8_bit_typed __xal_var_c2); (let __xal_var_c4 := (crc8_bit_typed __xal_var_c3); (let __xal_var_c5 := (crc8_bit_typed __xal_var_c4); (let __xal_var_c6 := (crc8_bit_typed __xal_var_c5); (let __xal_var_c7 := (crc8_bit_typed __xal_var_c6); (crc8_bit_typed __xal_var_c7)))))))))

/-- Alien type: (b0 : Int) -> (b1 : Int) -> (b2 : Int) -> Int -/
def crc8_hdr24 (__xal_var_b0 : AVal) (__xal_var_b1 : AVal) (__xal_var_b2 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_b0) (aGuard (aIn61 __xal_var_b1) (aGuard (aIn61 __xal_var_b2) (aRet61 (crc8_byte (crc8_byte (crc8_byte (AVal.int 0) __xal_var_b0) __xal_var_b1) __xal_var_b2)))))

@[simp] def crc8_hdr24_typed (__xal_var_b0 : Int) (__xal_var_b1 : Int) (__xal_var_b2 : Int) : Int :=
  (crc8_byte_typed (crc8_byte_typed (crc8_byte_typed 0 __xal_var_b0) __xal_var_b1) __xal_var_b2)

/-- Alien type: (msg_type : Int) -> (seq : Int) -> (plen : Int) -> Int -/
def frame_pack_hdr (__xal_var_msg_45_type : AVal) (__xal_var_seq : AVal) (__xal_var_plen : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_msg_45_type) (aGuard (aIn61 __xal_var_seq) (aGuard (aIn61 __xal_var_plen) (aRet61 (let __xal_var_b0 := (aFxAnd __xal_var_msg_45_type (AVal.int 255)); (let __xal_var_b1 := (aFxAnd __xal_var_seq (AVal.int 255)); (let __xal_var_b2 := (aFxAnd __xal_var_plen (AVal.int 255)); (let __xal_var_crc := (crc8_hdr24 __xal_var_b0 __xal_var_b1 __xal_var_b2); (aFxOr __xal_var_b0 (aFxOr (aFxShl __xal_var_b1 (AVal.int 8)) (aFxOr (aFxShl __xal_var_b2 (AVal.int 16)) (aFxShl __xal_var_crc (AVal.int 24)))))))))))))

@[simp] def frame_pack_hdr_typed (__xal_var_msg_45_type : Int) (__xal_var_seq : Int) (__xal_var_plen : Int) : Int :=
  (let __xal_var_b0 := (aFxAndInt __xal_var_msg_45_type 255); (let __xal_var_b1 := (aFxAndInt __xal_var_seq 255); (let __xal_var_b2 := (aFxAndInt __xal_var_plen 255); (let __xal_var_crc := (crc8_hdr24_typed __xal_var_b0 __xal_var_b1 __xal_var_b2); (aFxOrInt __xal_var_b0 (aFxOrInt (aFxShlInt __xal_var_b1 8) (aFxOrInt (aFxShlInt __xal_var_b2 16) (aFxShlInt __xal_var_crc 24))))))))

/-- Alien type: (hdr : Int) -> Int -/
def frame_verify_hdr (__xal_var_hdr : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hdr) (aRet61 (let __xal_var_b0 := (aFxAnd __xal_var_hdr (AVal.int 255)); (let __xal_var_b1 := (aFxAnd (aFxShr __xal_var_hdr (AVal.int 8)) (AVal.int 255)); (let __xal_var_b2 := (aFxAnd (aFxShr __xal_var_hdr (AVal.int 16)) (AVal.int 255)); (let __xal_var_got := (aFxAnd (aFxShr __xal_var_hdr (AVal.int 24)) (AVal.int 255)); (let __xal_var_want := (crc8_hdr24 __xal_var_b0 __xal_var_b1 __xal_var_b2); (if aTruth (aFxEq __xal_var_got __xal_var_want) then (AVal.int 1) else (AVal.int 0)))))))))

@[simp] def frame_verify_hdr_typed (__xal_var_hdr : Int) : Int :=
  (let __xal_var_b0 := (aFxAndInt __xal_var_hdr 255); (let __xal_var_b1 := (aFxAndInt (aFxShrInt __xal_var_hdr 8) 255); (let __xal_var_b2 := (aFxAndInt (aFxShrInt __xal_var_hdr 16) 255); (let __xal_var_got := (aFxAndInt (aFxShrInt __xal_var_hdr 24) 255); (let __xal_var_want := (crc8_hdr24_typed __xal_var_b0 __xal_var_b1 __xal_var_b2); (if _h : (aFxWrap __xal_var_got) = (aFxWrap __xal_var_want) then 1 else 0))))))

/-- Alien type: (high_water : Int) -> (seen_mask : Int) -> (seq : Int) -> Int -/
def replay_window_accept (__xal_var_high_45_water : AVal) (__xal_var_seen_45_mask : AVal) (__xal_var_seq : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_high_45_water) (aGuard (aIn61 __xal_var_seen_45_mask) (aGuard (aIn61 __xal_var_seq) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_high_45_water (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxLt __xal_var_seq (AVal.int 0))) then (AVal.int 0) else (if aTruth (aFxGt __xal_var_seq __xal_var_high_45_water) then (AVal.int 1) else (let __xal_var_off := (aFxSub __xal_var_high_45_water __xal_var_seq); (if aTruth (aFxGt __xal_var_off (AVal.int 31)) then (AVal.int 0) else (if aTruth (aFxEq (aFxAnd (aFxShr __xal_var_seen_45_mask __xal_var_off) (AVal.int 1)) (AVal.int 0)) then (AVal.int 1) else (AVal.int 0))))))))))

@[simp] def replay_window_accept_typed (__xal_var_high_45_water : Int) (__xal_var_seen_45_mask : Int) (__xal_var_seq : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_high_45_water) < (aFxWrap 0))) || (decide ((aFxWrap __xal_var_seq) < (aFxWrap 0)))) then 0 else (if _h : (aFxWrap __xal_var_seq) > (aFxWrap __xal_var_high_45_water) then 1 else (let __xal_var_off := (aFxSubInt __xal_var_high_45_water __xal_var_seq); (if _h : (aFxWrap __xal_var_off) > (aFxWrap 31) then 0 else (if _h : (aFxWrap (aFxAndInt (aFxShrInt __xal_var_seen_45_mask __xal_var_off) 1)) = (aFxWrap 0) then 1 else 0)))))

end Crc8FrameExtracted
