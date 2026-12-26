-- @alien-proof: proof-of-extracted
/-
  QuicCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 sorryAx)
  formal proofs for `lib/quic_checked.aln` (RFC 9000 QUIC v1/v2 varint 62-bit limb
  codec, Long & Short packet headers, RFC 3629 UTF-8 reason phrases, and decrypted
  frame validator/encoders), extracted directly into `QuicCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import AlienTypedPrelude
import AlienSimp
import QuicCheckedExtracted

namespace QuicCheckedProof
open AlienPrelude AlienTypedPrelude AlienSimp QuicCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Shared Byte-Buffer & Big-Endian Helpers -/

private theorem check_span_iff (n pos k : Int) : quic_checked_check_span_typed n pos k = true <-> 0 <= n /\ 0 <= pos /\
    pos <= n /\ 0 <= k /\ k <= n - pos := by
  grind [quic_checked_check_span_typed, alien_fdiv_pos_eq, alien_fmod_pos_eq]

private theorem quic_get_eq (xs : List Int) (i : Int) (h0 : 0 <= i) (h1 : i < aU8VecLenTyped xs) :
    quic_checked_get_u8_typed xs i = aU8VecRefTyped xs i := by
  grind [quic_checked_get_u8_typed, alien_fdiv_pos_eq, alien_fmod_pos_eq]

private theorem quic_get_bounds (xs : List Int) (i : Int) : 0 <= quic_checked_get_u8_typed xs i /\
    quic_checked_get_u8_typed xs i <= 255 := by
  unfold quic_checked_get_u8_typed; split <;> first | exact alien_u8Ref_bounds xs i | omega

private theorem quic_put_len (out : List Int) (wp b : Int) : aU8VecLenTyped (quic_checked_put_u8_typed out wp b) =
    aU8VecLenTyped out := by
  unfold quic_checked_put_u8_typed; split <;> first | exact alien_u8Len_set out wp b | rfl

private theorem quic_put_same (out : List Int) (wp b : Int) (h0 : 0 <= wp) (h1 : wp < aU8VecLenTyped out) (hb0 : 0 <= b)
    (hb1 : b <= 255) : quic_checked_get_u8_typed (quic_checked_put_u8_typed out wp b) wp = b := by
  rw [quic_get_eq _ wp h0 (by rw [quic_put_len]; omega), quic_checked_put_u8_typed, dite_eq_left
      (by simp only [Bool.and_eq_true, decide_eq_true_eq, ge_iff_le]; omega)]
  exact alien_u8Ref_set_same out wp b h0 h1 hb0 hb1

private theorem quic_put_ne (out : List Int) (wp j b : Int) (h0 : 0 <= wp) (hj0 : 0 <= j) (hj1 : j < aU8VecLenTyped out)
    (hne : Ne j wp) : quic_checked_get_u8_typed (quic_checked_put_u8_typed out wp b) j = quic_checked_get_u8_typed out j
    := by
  rw [quic_get_eq _ j hj0 (by rw [quic_put_len]; omega), quic_get_eq _ j hj0 hj1]
  unfold quic_checked_put_u8_typed; split <;> first | exact alien_u8Ref_set_ne out wp j b h0 hj0 hne | rfl

private theorem quic_put_u32be_len (out : List Int) (wp v : Int) : aU8VecLenTyped (quic_checked_put_u32be_typed out wp
    v) = aU8VecLenTyped out := by
  unfold quic_checked_put_u32be_typed; repeat' split
  all_goals simp only [quic_put_len]

private theorem quic_put_u32be_ne (out : List Int) (wp v j : Int) (hwp : 0 <= wp) (hj0 : 0 <= j) (hj1 : j <
    aU8VecLenTyped out) (hne : j < wp \/ j >= wp + 4) : quic_checked_get_u8_typed (quic_checked_put_u32be_typed out wp
    v) j = quic_checked_get_u8_typed out j := by
  unfold quic_checked_put_u32be_typed; repeat' split
  all_goals simp (disch := ((try simp only [quic_put_len]); omega)) only [quic_put_ne]

private theorem quic_get_put_u32be_roundtrip (out : List Int) (wp v : Int) (hv0 : 0 <= v) (hv1 : v <= 4294967295) (hspan
    : quic_checked_check_span_typed (aU8VecLenTyped out) wp 4 = true) : quic_checked_get_u32be_typed
    (quic_checked_put_u32be_typed out wp v) wp = v := by
  have hsp := (check_span_iff _ _ _).mp hspan
  rw [quic_checked_get_u32be_typed, dite_eq_left (by rw [quic_put_u32be_len]; exact hspan),
      quic_checked_put_u32be_typed,
    dite_eq_left (by simp only [ge_iff_le, hv0, hv1, hspan, dite_true])]
  (simp (disch := ((try simp only [quic_put_len, quic_put_u32be_len]); omega)) only [quic_put_ne, quic_put_same,
      quic_put_u32be_ne, quic_put_len, quic_put_u32be_len, alien_fdiv_pos_eq, alien_fmod_pos_eq]); omega

/-! ## Section 2: RFC 9000 Sec. 16 62-bit Limb Helpers & Variable-Length Integer Codec -/

def u62Val (hi lo : Int) : Int := hi * 4294967296 + lo

theorem quic_u62_valid_iff (hi lo : Int) : quic_checked_quic_u62_valid_p_typed hi lo = true <-> 0 <= hi /\ hi <=
    1073741823 /\ 0 <= lo /\ lo <= 4294967295 := by
      (grind [quic_checked_check_span_typed, quic_checked_get_u8_typed, quic_checked_get_u32be_typed,
          quic_checked_quic_u62_valid_p_typed, quic_checked_quic_u62_le_p_typed, quic_checked_quic_u62_add_fits_p_typed,
              quic_checked_u62_add_hi_typed, quic_checked_u62_add_lo_typed, quic_checked_u62_sub_hi_typed,
              quic_checked_u62_sub_lo_typed, quic_checked_quic_u62_le_2p60_p_typed, quic_checked_u62_fits_rem_p_typed,
              quic_checked_quic_varint_size_u62_typed, quic_checked_varint_hi_typed, quic_checked_varint_lo_typed,
              quic_checked_scan_varint_next_typed, quic_checked_quic_scan_varint_typed,
              quic_checked_quic_long_pkt_type_typed, quic_checked_long_hdr_err_typed,
              quic_checked_quic_validate_long_hdr_typed, quic_checked_quic_validate_short_hdr_typed,
              quic_checked_utf8_cont_p_typed, quic_checked_utf8_step_typed, u62Val, alien_fdiv_pos_eq,
              alien_fmod_pos_eq])

theorem quic_u62_le_iff_val (ahi alo bhi blo : Int) : quic_checked_quic_u62_le_p_typed ahi alo bhi blo = true <->
    quic_checked_quic_u62_valid_p_typed ahi alo = true /\ quic_checked_quic_u62_valid_p_typed bhi blo = true /\ u62Val
    ahi alo <= u62Val bhi blo := by
      (grind [quic_checked_check_span_typed, quic_checked_get_u8_typed, quic_checked_get_u32be_typed,
          quic_checked_quic_u62_valid_p_typed, quic_checked_quic_u62_le_p_typed, quic_checked_quic_u62_add_fits_p_typed,
              quic_checked_u62_add_hi_typed, quic_checked_u62_add_lo_typed, quic_checked_u62_sub_hi_typed,
              quic_checked_u62_sub_lo_typed, quic_checked_quic_u62_le_2p60_p_typed, quic_checked_u62_fits_rem_p_typed,
              quic_checked_quic_varint_size_u62_typed, quic_checked_varint_hi_typed, quic_checked_varint_lo_typed,
              quic_checked_scan_varint_next_typed, quic_checked_quic_scan_varint_typed,
              quic_checked_quic_long_pkt_type_typed, quic_checked_long_hdr_err_typed,
              quic_checked_quic_validate_long_hdr_typed, quic_checked_quic_validate_short_hdr_typed,
              quic_checked_utf8_cont_p_typed, quic_checked_utf8_step_typed, u62Val, alien_fdiv_pos_eq,
              alien_fmod_pos_eq])

theorem quic_u62_add_fits_iff_val (ahi alo bhi blo : Int) : quic_checked_quic_u62_add_fits_p_typed ahi alo bhi blo =
    true <-> quic_checked_quic_u62_valid_p_typed ahi alo = true /\ quic_checked_quic_u62_valid_p_typed bhi blo = true /\
    u62Val ahi alo + u62Val bhi blo <= 4611686018427387903 := by
      (grind [quic_checked_check_span_typed, quic_checked_get_u8_typed, quic_checked_get_u32be_typed,
          quic_checked_quic_u62_valid_p_typed, quic_checked_quic_u62_le_p_typed, quic_checked_quic_u62_add_fits_p_typed,
              quic_checked_u62_add_hi_typed, quic_checked_u62_add_lo_typed, quic_checked_u62_sub_hi_typed,
              quic_checked_u62_sub_lo_typed, quic_checked_quic_u62_le_2p60_p_typed, quic_checked_u62_fits_rem_p_typed,
              quic_checked_quic_varint_size_u62_typed, quic_checked_varint_hi_typed, quic_checked_varint_lo_typed,
              quic_checked_scan_varint_next_typed, quic_checked_quic_scan_varint_typed,
              quic_checked_quic_long_pkt_type_typed, quic_checked_long_hdr_err_typed,
              quic_checked_quic_validate_long_hdr_typed, quic_checked_quic_validate_short_hdr_typed,
              quic_checked_utf8_cont_p_typed, quic_checked_utf8_step_typed, u62Val, alien_fdiv_pos_eq,
              alien_fmod_pos_eq])

theorem quic_u62_le_2p60_iff_val (hi lo : Int) : quic_checked_quic_u62_le_2p60_p_typed hi lo = true <->
    quic_checked_quic_u62_valid_p_typed hi lo = true /\ u62Val hi lo <= 1152921504606846976 := by
      (grind [quic_checked_check_span_typed, quic_checked_get_u8_typed, quic_checked_get_u32be_typed,
          quic_checked_quic_u62_valid_p_typed, quic_checked_quic_u62_le_p_typed, quic_checked_quic_u62_add_fits_p_typed,
              quic_checked_u62_add_hi_typed, quic_checked_u62_add_lo_typed, quic_checked_u62_sub_hi_typed,
              quic_checked_u62_sub_lo_typed, quic_checked_quic_u62_le_2p60_p_typed, quic_checked_u62_fits_rem_p_typed,
              quic_checked_quic_varint_size_u62_typed, quic_checked_varint_hi_typed, quic_checked_varint_lo_typed,
              quic_checked_scan_varint_next_typed, quic_checked_quic_scan_varint_typed,
              quic_checked_quic_long_pkt_type_typed, quic_checked_long_hdr_err_typed,
              quic_checked_quic_validate_long_hdr_typed, quic_checked_quic_validate_short_hdr_typed,
              quic_checked_utf8_cont_p_typed, quic_checked_utf8_step_typed, u62Val, alien_fdiv_pos_eq,
              alien_fmod_pos_eq])

theorem quic_u62_sub_no_underflow (ahi alo bhi blo : Int) (hle : quic_checked_quic_u62_le_p_typed bhi blo ahi alo =
    true) : quic_checked_quic_u62_valid_p_typed (quic_checked_u62_sub_hi_typed ahi alo bhi blo)
    (quic_checked_u62_sub_lo_typed alo blo) = true /\ u62Val (quic_checked_u62_sub_hi_typed ahi alo bhi blo)
    (quic_checked_u62_sub_lo_typed alo blo) = u62Val ahi alo - u62Val bhi blo /\ aRet61 (AVal.int
    (quic_checked_u62_sub_hi_typed ahi alo bhi blo)) = AVal.int (quic_checked_u62_sub_hi_typed ahi alo bhi blo) /\
    aRet61 (AVal.int (quic_checked_u62_sub_lo_typed alo blo)) = AVal.int (quic_checked_u62_sub_lo_typed alo blo) := by
  have h := (quic_u62_le_iff_val bhi blo ahi alo).mp hle; simp only [quic_u62_valid_iff, u62Val] at h
  simp only [quic_checked_u62_sub_hi_typed, quic_checked_u62_sub_lo_typed, u62Val, quic_u62_valid_iff, aRet61, aIn61,
    decide_eq_true_eq]
  split <;> simp_all <;> omega

theorem quic_varint_size_u62_classification (hi lo : Int) : (quic_checked_quic_varint_size_u62_typed hi lo = 0 <->
    quic_checked_quic_u62_valid_p_typed hi lo = false) /\ (quic_checked_quic_varint_size_u62_typed hi lo = 1 <->
    quic_checked_quic_u62_valid_p_typed hi lo = true /\ u62Val hi lo < 64) /\ (quic_checked_quic_varint_size_u62_typed
    hi lo = 2 <-> quic_checked_quic_u62_valid_p_typed hi lo = true /\ 64 <= u62Val hi lo /\ u62Val hi lo < 16384) /\
    (quic_checked_quic_varint_size_u62_typed hi lo = 4 <-> quic_checked_quic_u62_valid_p_typed hi lo = true /\ 16384 <=
    u62Val hi lo /\ u62Val hi lo < 1073741824) /\ (quic_checked_quic_varint_size_u62_typed hi lo = 8 <->
    quic_checked_quic_u62_valid_p_typed hi lo = true /\ 1073741824 <= u62Val hi lo) := by
      (grind [quic_checked_check_span_typed, quic_checked_get_u8_typed, quic_checked_get_u32be_typed,
          quic_checked_quic_u62_valid_p_typed, quic_checked_quic_u62_le_p_typed, quic_checked_quic_u62_add_fits_p_typed,
              quic_checked_u62_add_hi_typed, quic_checked_u62_add_lo_typed, quic_checked_u62_sub_hi_typed,
              quic_checked_u62_sub_lo_typed, quic_checked_quic_u62_le_2p60_p_typed, quic_checked_u62_fits_rem_p_typed,
              quic_checked_quic_varint_size_u62_typed, quic_checked_varint_hi_typed, quic_checked_varint_lo_typed,
              quic_checked_scan_varint_next_typed, quic_checked_quic_scan_varint_typed,
              quic_checked_quic_long_pkt_type_typed, quic_checked_long_hdr_err_typed,
              quic_checked_quic_validate_long_hdr_typed, quic_checked_quic_validate_short_hdr_typed,
              quic_checked_utf8_cont_p_typed, quic_checked_utf8_step_typed, u62Val, alien_fdiv_pos_eq,
              alien_fmod_pos_eq])

private theorem quic_size_cases (hi lo : Int) : quic_checked_quic_varint_size_u62_typed hi lo = 0 \/
    quic_checked_quic_varint_size_u62_typed hi lo = 1 \/ quic_checked_quic_varint_size_u62_typed hi lo = 2 \/
    quic_checked_quic_varint_size_u62_typed hi lo = 4 \/ quic_checked_quic_varint_size_u62_typed hi lo = 8 := by
  unfold quic_checked_quic_varint_size_u62_typed; repeat' split
  all_goals omega

private theorem quic_size_valid (hi lo : Int) (hv : quic_checked_quic_u62_valid_p_typed hi lo = true) :
    (quic_checked_quic_varint_size_u62_typed hi lo = 1 /\ hi = 0 /\ lo < 64) \/ (quic_checked_quic_varint_size_u62_typed
    hi lo = 2 /\ hi = 0 /\ 64 <= lo /\ lo < 16384) \/ (quic_checked_quic_varint_size_u62_typed hi lo = 4 /\ hi = 0 /\
    16384 <= lo /\ lo < 1073741824) \/ (quic_checked_quic_varint_size_u62_typed hi lo = 8 /\ (0 < hi \/ 1073741824 <=
    lo)) := by
  (grind [quic_checked_check_span_typed, quic_checked_get_u8_typed, quic_checked_get_u32be_typed,
      quic_checked_quic_u62_valid_p_typed, quic_checked_quic_u62_le_p_typed, quic_checked_quic_u62_add_fits_p_typed,
          quic_checked_u62_add_hi_typed, quic_checked_u62_add_lo_typed, quic_checked_u62_sub_hi_typed,
          quic_checked_u62_sub_lo_typed, quic_checked_quic_u62_le_2p60_p_typed, quic_checked_u62_fits_rem_p_typed,
          quic_checked_quic_varint_size_u62_typed, quic_checked_varint_hi_typed, quic_checked_varint_lo_typed,
          quic_checked_scan_varint_next_typed, quic_checked_quic_scan_varint_typed,
          quic_checked_quic_long_pkt_type_typed, quic_checked_long_hdr_err_typed,
          quic_checked_quic_validate_long_hdr_typed, quic_checked_quic_validate_short_hdr_typed,
          quic_checked_utf8_cont_p_typed, quic_checked_utf8_step_typed, u62Val, alien_fdiv_pos_eq, alien_fmod_pos_eq])

private theorem quic_encode_varint_u62_len (out : List Int) (wp hi lo : Int) : aU8VecLenTyped
    (quic_checked_quic_encode_varint_u62_typed out wp hi lo) = aU8VecLenTyped out := by
  unfold quic_checked_quic_encode_varint_u62_typed; dsimp only; repeat' split
  all_goals simp only [quic_put_len, quic_put_u32be_len]

private theorem quic_encode_varint_u62_ne (out : List Int) (wp hi lo j : Int) (hwp : 0 <= wp) (hj0 : 0 <= j) (hj1 : j <
    aU8VecLenTyped out) (hne : j < wp \/ j >= wp + quic_checked_quic_varint_size_u62_typed hi lo) :
    quic_checked_get_u8_typed (quic_checked_quic_encode_varint_u62_typed out wp hi lo) j = quic_checked_get_u8_typed out
    j := by
  have hs := quic_size_cases hi lo; unfold quic_checked_quic_encode_varint_u62_typed; dsimp only; repeat' split
  all_goals first | rfl | contradiction |
    simp (disch := ((try simp only [quic_put_len]); omega)) only [quic_put_ne, quic_put_u32be_ne]

private theorem varint_hi_lo_valid (buf : List Int) (pos : Int) : quic_checked_quic_u62_valid_p_typed
    (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) = true := by
  have := quic_get_bounds buf pos; have := quic_get_bounds buf (pos + 1); have := quic_get_bounds buf (pos + 2)
  have := quic_get_bounds buf (pos + 3); have := quic_get_bounds buf (pos + 4)
  have := quic_get_bounds buf (pos + 4 + 1); have := quic_get_bounds buf (pos + 4 + 2)
  have := quic_get_bounds buf (pos + 4 + 3)
  simp only [quic_u62_valid_iff, quic_checked_varint_hi_typed, quic_checked_varint_lo_typed,
    quic_checked_get_u32be_typed, alien_fdiv_pos_eq _ 64 (by omega), alien_fmod_pos_eq _ 64 (by omega)]
  repeat (first | omega | split)

private theorem aRet61_of_bounds {v : Int} (h0 : -1152921504606846976 <= v) (h1 : v <= 1152921504606846975) : aRet61
    (AVal.int v) = AVal.int v := by
  simp only [aRet61, aIn61, show decide (-1152921504606846976 <= v /\ v <= 1152921504606846975) = true by
    simp only [decide_eq_true_eq]; omega, reduceIte]

theorem quic_varint_encode_scan_roundtrip (out : List Int) (wp end_v hi lo : Int) (strict : Bool) (hv :
    quic_checked_quic_u62_valid_p_typed hi lo = true) (hwp : 0 <= wp) (hend : wp +
    quic_checked_quic_varint_size_u62_typed hi lo <= end_v) (hlen : end_v <= aU8VecLenTyped out) :
    let sz := quic_checked_quic_varint_size_u62_typed hi lo;
    let enc := quic_checked_quic_encode_varint_u62_typed out wp hi lo; aU8VecLenTyped enc = aU8VecLenTyped out /\
    quic_checked_quic_scan_varint_typed enc wp end_v strict = QuicCheckedQuicvarintres.quic_checked_quicvarintres hi lo
    (wp + sz) 0 := by
  have hr := (quic_u62_valid_iff hi lo).mp hv; have hL := quic_encode_varint_u62_len out wp hi lo
  have hE : quic_checked_quic_encode_varint_u62_typed out wp hi lo = _ :=
    quic_checked_quic_encode_varint_u62_typed.eq_1 out wp hi lo
  dsimp only; refine And.intro hL ?_
  generalize quic_checked_quic_encode_varint_u62_typed out wp hi lo = enc at hL hE |-
  have h1 : 1 <= quic_checked_quic_varint_size_u62_typed hi lo := by
    rcases quic_size_valid hi lo hv with h | h | h | h <;> omega
  have hsp := (check_span_iff (aU8VecLenTyped out) wp (quic_checked_quic_varint_size_u62_typed hi lo)).mpr
  have hb : (decide (wp < 0) || decide (end_v < 0) || decide (wp > end_v) || decide (end_v > aU8VecLenTyped out)) =
    false := by simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  unfold quic_checked_quic_scan_varint_typed quic_checked_scan_varint_next_typed
  simp only [hL, hb, Bool.false_eq_true, reduceDIte, show Not (wp = end_v) by omega,
    alien_fdiv_pos_eq _ 64 (by decide), alien_fmod_pos_eq _ 64 (by decide)]
  rcases quic_size_valid hi lo hv with h | h | h | h <;> rw [h.1] at hend hsp <;>
    simp only [h.1, hsp (by have := alien_u8Len_nonneg out; omega), reduceDIte, Int.reduceEq, Bool.not_true,
      Bool.false_eq_true] at hE <;> rw [h.1]
  . have h0 : quic_checked_get_u8_typed enc wp = lo := by
      rw [hE]; (simp (disch := ((try simp only [quic_put_len, quic_put_u32be_len]); omega)) only [quic_put_ne,
          quic_put_same, quic_put_u32be_ne, quic_put_len, quic_put_u32be_len, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    have hhi : quic_checked_varint_hi_typed enc wp = hi := by
      simp (disch := omega) only [quic_checked_varint_hi_typed, h0, alien_fdiv_pos_eq]; split <;> omega
    have hlo : quic_checked_varint_lo_typed enc wp = lo := by
      simp (disch := omega) only [quic_checked_varint_lo_typed, h0, alien_fdiv_pos_eq, alien_fmod_pos_eq]
      (repeat' split) <;> omega
    simp only [hhi, hlo, show quic_checked_get_u8_typed enc wp / 64 = 0 by omega, reduceDIte,
      show Not (wp + 1 < 0) by omega]
  . have h0 : quic_checked_get_u8_typed enc wp = 64 + lo / 256 := by
      rw [hE]; (simp (disch := ((try simp only [quic_put_len, quic_put_u32be_len]); omega)) only [quic_put_ne,
          quic_put_same, quic_put_u32be_ne, quic_put_len, quic_put_u32be_len, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    have h1 : quic_checked_get_u8_typed enc (wp + 1) = lo % 256 := by
      rw [hE]; (simp (disch := ((try simp only [quic_put_len, quic_put_u32be_len]); omega)) only [quic_put_ne,
          quic_put_same, quic_put_u32be_ne, quic_put_len, quic_put_u32be_len, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    have hhi : quic_checked_varint_hi_typed enc wp = hi := by
      simp (disch := omega) only [quic_checked_varint_hi_typed, h0, alien_fdiv_pos_eq]; split <;> omega
    have hlo : quic_checked_varint_lo_typed enc wp = lo := by
      simp (disch := omega) only [quic_checked_varint_lo_typed, h0, h1, alien_fdiv_pos_eq, alien_fmod_pos_eq]
      (repeat' split) <;> omega
    simp only [hhi, hlo, show quic_checked_get_u8_typed enc wp / 64 = 1 by omega, reduceDIte, Int.reduceEq, show Not
      (end_v - wp < 2) by omega, show Not (lo < 64) by omega, decide_false, dite_eq_ite, ite_self, reduceIte,
      Bool.false_eq_true, show Not (wp + 2 < 0) by omega]
  . have h0 : quic_checked_get_u8_typed enc wp = 128 + lo / 16777216 := by
      rw [hE]; (simp (disch := ((try simp only [quic_put_len, quic_put_u32be_len]); omega)) only [quic_put_ne,
          quic_put_same, quic_put_u32be_ne, quic_put_len, quic_put_u32be_len, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    have h1 : quic_checked_get_u8_typed enc (wp + 1) = lo / 65536 % 256 := by
      rw [hE]; (simp (disch := ((try simp only [quic_put_len, quic_put_u32be_len]); omega)) only [quic_put_ne,
          quic_put_same, quic_put_u32be_ne, quic_put_len, quic_put_u32be_len, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    have h2 : quic_checked_get_u8_typed enc (wp + 2) = lo / 256 % 256 := by
      rw [hE]; (simp (disch := ((try simp only [quic_put_len, quic_put_u32be_len]); omega)) only [quic_put_ne,
          quic_put_same, quic_put_u32be_ne, quic_put_len, quic_put_u32be_len, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    have h3 : quic_checked_get_u8_typed enc (wp + 3) = lo % 256 := by
      rw [hE]; (simp (disch := ((try simp only [quic_put_len, quic_put_u32be_len]); omega)) only [quic_put_ne,
          quic_put_same, quic_put_u32be_ne, quic_put_len, quic_put_u32be_len, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    have hhi : quic_checked_varint_hi_typed enc wp = hi := by
      simp (disch := omega) only [quic_checked_varint_hi_typed, h0, alien_fdiv_pos_eq]; split <;> omega
    have hlo : quic_checked_varint_lo_typed enc wp = lo := by
      simp (disch := omega) only [quic_checked_varint_lo_typed, h0, h1, h2, h3, alien_fdiv_pos_eq, alien_fmod_pos_eq]
      (repeat' split) <;> omega
    simp only [hhi, hlo, show quic_checked_get_u8_typed enc wp / 64 = 2 by omega, reduceDIte, Int.reduceEq, show Not
      (end_v - wp < 4) by omega, show Not (lo < 16384) by omega, decide_false, dite_eq_ite, ite_self, reduceIte,
      Bool.false_eq_true, show Not (wp + 4 < 0) by omega]
  . have h0 : quic_checked_get_u8_typed enc wp = 192 + hi / 16777216 := by
      rw [hE]; (simp (disch := ((try simp only [quic_put_len, quic_put_u32be_len]); omega)) only [quic_put_ne,
          quic_put_same, quic_put_u32be_ne, quic_put_len, quic_put_u32be_len, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    have h1 : quic_checked_get_u8_typed enc (wp + 1) = hi / 65536 % 256 := by
      rw [hE]; (simp (disch := ((try simp only [quic_put_len, quic_put_u32be_len]); omega)) only [quic_put_ne,
          quic_put_same, quic_put_u32be_ne, quic_put_len, quic_put_u32be_len, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    have h2 : quic_checked_get_u8_typed enc (wp + 2) = hi / 256 % 256 := by
      rw [hE]; (simp (disch := ((try simp only [quic_put_len, quic_put_u32be_len]); omega)) only [quic_put_ne,
          quic_put_same, quic_put_u32be_ne, quic_put_len, quic_put_u32be_len, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    have h3 : quic_checked_get_u8_typed enc (wp + 3) = hi % 256 := by
      rw [hE]; (simp (disch := ((try simp only [quic_put_len, quic_put_u32be_len]); omega)) only [quic_put_ne,
          quic_put_same, quic_put_u32be_ne, quic_put_len, quic_put_u32be_len, alien_fdiv_pos_eq, alien_fmod_pos_eq])
    have hu : quic_checked_get_u32be_typed enc (wp + 4) = lo := by
      rw [hE]; exact quic_get_put_u32be_roundtrip _ _ _ (by omega) (by omega)
        (by rw [check_span_iff]; simp only [quic_put_len]; omega)
    have hhi : quic_checked_varint_hi_typed enc wp = hi := by
      simp (disch := omega) only [quic_checked_varint_hi_typed, h0, h1, h2, h3, alien_fdiv_pos_eq, alien_fmod_pos_eq]
      split <;> omega
    have hlo : quic_checked_varint_lo_typed enc wp = lo := by
      simp (disch := omega) only [quic_checked_varint_lo_typed, h0, hu, alien_fdiv_pos_eq]; (repeat' split) <;> omega
    have hs8 : (if _h : hi = 0 then decide (lo < 1073741824) else false) = false := by
      split <;> first | rfl | (simp only [decide_eq_false_iff_not]; omega)
    simp only [hhi, hlo, show quic_checked_get_u8_typed enc wp / 64 = 3 by omega, reduceDIte, Int.reduceEq,
      show Not (end_v - wp < 8) by omega, hs8, dite_eq_ite, ite_self, reduceIte, Bool.false_eq_true,
      show Not (wp + 8 < 0) by omega]

theorem quic_scan_varint_strict_rejects_nonminimal (buf : List Int) (pos end_v : Int) (hpos : 0 <= pos) (hend : end_v <=
    aU8VecLenTyped buf) (hlt : pos < end_v) (hnm : ((quic_checked_get_u8_typed buf pos / 64 = 1 /\ 2 <= end_v - pos /\
    quic_checked_varint_lo_typed buf pos < 64) \/ (quic_checked_get_u8_typed buf pos / 64 = 2 /\ 4 <= end_v - pos /\
    quic_checked_varint_lo_typed buf pos < 16384) \/ (quic_checked_get_u8_typed buf pos / 64 = 3 /\ 8 <= end_v - pos /\
    quic_checked_varint_hi_typed buf pos = 0 /\ quic_checked_varint_lo_typed buf pos < 1073741824))) :
    quic_checked_quic_scan_varint_typed buf pos end_v true = QuicCheckedQuicvarintres.quic_checked_quicvarintres 0 0
    (-1) (-3) := by
      (grind [quic_checked_check_span_typed, quic_checked_get_u8_typed, quic_checked_get_u32be_typed,
          quic_checked_quic_u62_valid_p_typed, quic_checked_quic_u62_le_p_typed, quic_checked_quic_u62_add_fits_p_typed,
              quic_checked_u62_add_hi_typed, quic_checked_u62_add_lo_typed, quic_checked_u62_sub_hi_typed,
              quic_checked_u62_sub_lo_typed, quic_checked_quic_u62_le_2p60_p_typed, quic_checked_u62_fits_rem_p_typed,
              quic_checked_quic_varint_size_u62_typed, quic_checked_varint_hi_typed, quic_checked_varint_lo_typed,
              quic_checked_scan_varint_next_typed, quic_checked_quic_scan_varint_typed,
              quic_checked_quic_long_pkt_type_typed, quic_checked_long_hdr_err_typed,
              quic_checked_quic_validate_long_hdr_typed, quic_checked_quic_validate_short_hdr_typed,
              quic_checked_utf8_cont_p_typed, quic_checked_utf8_step_typed, u62Val, alien_fdiv_pos_eq,
              alien_fmod_pos_eq])

private theorem scan_next_cases (buf : List Int) (pos end_v : Int) (strict : Bool) (hok : 0 <=
    quic_checked_scan_varint_next_typed buf pos end_v strict) : 0 <= pos /\ pos < quic_checked_scan_varint_next_typed
    buf pos end_v strict /\ quic_checked_scan_varint_next_typed buf pos end_v strict <= end_v /\ end_v <= aU8VecLenTyped
    buf /\ (quic_checked_scan_varint_next_typed buf pos end_v strict = pos + 1 \/ quic_checked_scan_varint_next_typed
    buf pos end_v strict = pos + 2 \/ quic_checked_scan_varint_next_typed buf pos end_v strict = pos + 4 \/
    quic_checked_scan_varint_next_typed buf pos end_v strict = pos + 8) := by
  revert hok; unfold quic_checked_scan_varint_next_typed; dsimp only; repeat' split
  all_goals simp only [Bool.or_eq_true, decide_eq_true_eq, true_or, or_true, and_true] at * <;> omega

private theorem scan_next_disj (buf : List Int) (pos end_v : Int) (strict : Bool) : quic_checked_scan_varint_next_typed
    buf pos end_v strict < 0 \/ (0 <= pos /\ pos < quic_checked_scan_varint_next_typed buf pos end_v strict /\
    quic_checked_scan_varint_next_typed buf pos end_v strict <= end_v /\ end_v <= aU8VecLenTyped buf) := by
  by_cases h : quic_checked_scan_varint_next_typed buf pos end_v strict < 0
  . exact Or.inl h
  . have := scan_next_cases buf pos end_v strict (by omega); omega

theorem quic_scan_varint_bounds_and_aRet61 (buf : List Int) (pos end_v : Int) (strict : Bool) (hok : 0 <=
    quic_checked_scan_varint_next_typed buf pos end_v strict) :
    let nx := quic_checked_scan_varint_next_typed buf pos end_v strict; let hi := quic_checked_varint_hi_typed buf pos;
    let lo := quic_checked_varint_lo_typed buf pos; 0 <= pos /\ pos < nx /\ nx <= end_v /\ end_v <= aU8VecLenTyped buf
    /\ (nx = pos + 1 \/ nx = pos + 2 \/ nx = pos + 4 \/ nx = pos + 8) /\ quic_checked_quic_u62_valid_p_typed hi lo =
    true /\ aRet61 (AVal.int hi) = AVal.int hi /\ aRet61 (AVal.int lo) = AVal.int lo := by
  have hv := varint_hi_lo_valid buf pos; have hr := (quic_u62_valid_iff _ _).mp hv
  -- Unfold the shipped scanner here, not only in a lemma, so a changed body is rejected by this theorem itself.
  have hm : 0 <= pos /\ pos < quic_checked_scan_varint_next_typed buf pos end_v strict /\
      quic_checked_scan_varint_next_typed buf pos end_v strict <= end_v /\ end_v <= aU8VecLenTyped buf /\
      (quic_checked_scan_varint_next_typed buf pos end_v strict = pos + 1 \/
       quic_checked_scan_varint_next_typed buf pos end_v strict = pos + 2 \/
       quic_checked_scan_varint_next_typed buf pos end_v strict = pos + 4 \/
       quic_checked_scan_varint_next_typed buf pos end_v strict = pos + 8) := by
    revert hok; unfold quic_checked_scan_varint_next_typed; dsimp only; repeat' split
    all_goals simp only [Bool.or_eq_true, decide_eq_true_eq, true_or, or_true, and_true] at * <;> omega
  exact And.intro hm.1 (And.intro hm.2.1 (And.intro hm.2.2.1 (And.intro hm.2.2.2.1 (And.intro hm.2.2.2.2
    (And.intro hv (And.intro (aRet61_of_bounds (by omega) (by omega)) (aRet61_of_bounds (by omega) (by omega))))))))

theorem quic_scan_varint_rejects_invalid_and_truncated (buf : List Int) (pos end_v : Int) (strict : Bool) : ((pos < 0 \/
    end_v < 0 \/ pos > end_v \/ end_v > aU8VecLenTyped buf) -> quic_checked_scan_varint_next_typed buf pos end_v strict
    = -1) /\ (0 <= pos /\ pos = end_v /\ end_v <= aU8VecLenTyped buf -> quic_checked_scan_varint_next_typed buf pos
    end_v strict = -2) := by
      (grind [quic_checked_check_span_typed, quic_checked_get_u8_typed, quic_checked_get_u32be_typed,
          quic_checked_quic_u62_valid_p_typed, quic_checked_quic_u62_le_p_typed, quic_checked_quic_u62_add_fits_p_typed,
              quic_checked_u62_add_hi_typed, quic_checked_u62_add_lo_typed, quic_checked_u62_sub_hi_typed,
              quic_checked_u62_sub_lo_typed, quic_checked_quic_u62_le_2p60_p_typed, quic_checked_u62_fits_rem_p_typed,
              quic_checked_quic_varint_size_u62_typed, quic_checked_varint_hi_typed, quic_checked_varint_lo_typed,
              quic_checked_scan_varint_next_typed, quic_checked_quic_scan_varint_typed,
              quic_checked_quic_long_pkt_type_typed, quic_checked_long_hdr_err_typed,
              quic_checked_quic_validate_long_hdr_typed, quic_checked_quic_validate_short_hdr_typed,
              quic_checked_utf8_cont_p_typed, quic_checked_utf8_step_typed, u62Val, alien_fdiv_pos_eq,
              alien_fmod_pos_eq])

/-! ## Section 3: RFC 9000 Sec. 17 Long & Short Headers & RFC 3629 UTF-8 -/

theorem quic_long_pkt_type_v1_v2 (ver raw : Int) : (Ne ver 1798521807 -> quic_checked_quic_long_pkt_type_typed ver raw =
    raw) /\ (ver = 1798521807 -> (raw = 1 -> quic_checked_quic_long_pkt_type_typed ver raw = 0) /\ (raw = 2 ->
    quic_checked_quic_long_pkt_type_typed ver raw = 1) /\ (raw = 3 -> quic_checked_quic_long_pkt_type_typed ver raw = 2)
    /\ (raw = 0 -> quic_checked_quic_long_pkt_type_typed ver raw = 3)) := by
      (grind [quic_checked_check_span_typed, quic_checked_get_u8_typed, quic_checked_get_u32be_typed,
          quic_checked_quic_u62_valid_p_typed, quic_checked_quic_u62_le_p_typed, quic_checked_quic_u62_add_fits_p_typed,
              quic_checked_u62_add_hi_typed, quic_checked_u62_add_lo_typed, quic_checked_u62_sub_hi_typed,
              quic_checked_u62_sub_lo_typed, quic_checked_quic_u62_le_2p60_p_typed, quic_checked_u62_fits_rem_p_typed,
              quic_checked_quic_varint_size_u62_typed, quic_checked_varint_hi_typed, quic_checked_varint_lo_typed,
              quic_checked_scan_varint_next_typed, quic_checked_quic_scan_varint_typed,
              quic_checked_quic_long_pkt_type_typed, quic_checked_long_hdr_err_typed,
              quic_checked_quic_validate_long_hdr_typed, quic_checked_quic_validate_short_hdr_typed,
              quic_checked_utf8_cont_p_typed, quic_checked_utf8_step_typed, u62Val, alien_fdiv_pos_eq,
              alien_fmod_pos_eq])

theorem quic_validate_short_hdr_exact (buf : List Int) (pos n dcid_len : Int) : ((pos < 0 \/ n <= 0 \/
    quic_checked_check_span_typed (aU8VecLenTyped buf) pos n = false) -> quic_checked_quic_validate_short_hdr_typed buf
    pos n dcid_len = -1) /\ (0 <= pos /\ 0 < n /\ quic_checked_check_span_typed (aU8VecLenTyped buf) pos n = true ->
    ((dcid_len < 0 \/ dcid_len > 20) -> quic_checked_quic_validate_short_hdr_typed buf pos n dcid_len = -6) /\ (0 <=
    dcid_len /\ dcid_len <= 20 /\ n < dcid_len + 2 -> quic_checked_quic_validate_short_hdr_typed buf pos n dcid_len =
    -2) /\ (0 <= dcid_len /\ dcid_len <= 20 /\ dcid_len + 2 <= n /\ quic_checked_get_u8_typed buf pos >= 128 ->
    quic_checked_quic_validate_short_hdr_typed buf pos n dcid_len = -4) /\ (0 <= dcid_len /\ dcid_len <= 20 /\ dcid_len
    + 2 <= n /\ quic_checked_get_u8_typed buf pos < 128 /\ Ne ((quic_checked_get_u8_typed buf pos / 64) % 2) 1 ->
    quic_checked_quic_validate_short_hdr_typed buf pos n dcid_len = -5) /\ (0 <= dcid_len /\ dcid_len <= 20 /\ dcid_len
    + 2 <= n /\ quic_checked_get_u8_typed buf pos < 128 /\ (quic_checked_get_u8_typed buf pos / 64) % 2 = 1 ->
    quic_checked_quic_validate_short_hdr_typed buf pos n dcid_len = pos + 1 + dcid_len)) := by
      (grind [quic_checked_check_span_typed, quic_checked_get_u8_typed, quic_checked_get_u32be_typed,
          quic_checked_quic_u62_valid_p_typed, quic_checked_quic_u62_le_p_typed, quic_checked_quic_u62_add_fits_p_typed,
              quic_checked_u62_add_hi_typed, quic_checked_u62_add_lo_typed, quic_checked_u62_sub_hi_typed,
              quic_checked_u62_sub_lo_typed, quic_checked_quic_u62_le_2p60_p_typed, quic_checked_u62_fits_rem_p_typed,
              quic_checked_quic_varint_size_u62_typed, quic_checked_varint_hi_typed, quic_checked_varint_lo_typed,
              quic_checked_scan_varint_next_typed, quic_checked_quic_scan_varint_typed,
              quic_checked_quic_long_pkt_type_typed, quic_checked_long_hdr_err_typed,
              quic_checked_quic_validate_long_hdr_typed, quic_checked_quic_validate_short_hdr_typed,
              quic_checked_utf8_cont_p_typed, quic_checked_utf8_step_typed, u62Val, alien_fdiv_pos_eq,
              alien_fmod_pos_eq])

theorem quic_validate_long_hdr_rejects_form_fixed_cid (buf : List Int) (pos end_v : Int) : ((pos < 0 \/ end_v < 0 \/ pos
    > end_v \/ end_v > aU8VecLenTyped buf) -> quic_checked_quic_validate_long_hdr_typed buf pos end_v =
    quic_checked_long_hdr_err_typed (-1)) /\ (0 <= pos /\ pos <= end_v /\ end_v <= aU8VecLenTyped buf /\ end_v - pos < 6
    -> quic_checked_quic_validate_long_hdr_typed buf pos end_v = quic_checked_long_hdr_err_typed (-2)) /\ (0 <= pos /\
    pos + 6 <= end_v /\ end_v <= aU8VecLenTyped buf -> let b0 := quic_checked_get_u8_typed buf pos;
    let ver := quic_checked_get_u32be_typed buf (pos + 1); let dlen := quic_checked_get_u8_typed buf (pos + 5); (b0 <
    128 -> quic_checked_quic_validate_long_hdr_typed buf pos end_v = quic_checked_long_hdr_err_typed (-4)) /\ (b0 >= 128
    /\ (ver = 1 \/ ver = 1798521807) /\ Ne ((b0 / 64) % 2) 1 -> quic_checked_quic_validate_long_hdr_typed buf pos end_v
    = quic_checked_long_hdr_err_typed (-5)) /\ (b0 >= 128 /\ (ver = 1 \/ ver = 1798521807) /\ (b0 / 64) % 2 = 1 /\ dlen
    > 20 -> quic_checked_quic_validate_long_hdr_typed buf pos end_v = quic_checked_long_hdr_err_typed (-6)) /\ (b0 >=
    128 /\ (ver = 1 \/ ver = 1798521807) /\ (b0 / 64) % 2 = 1 /\ dlen <= 20 /\ dlen + 1 <= end_v - (pos + 6) /\
    quic_checked_get_u8_typed buf (pos + 6 + dlen) > 20 -> quic_checked_quic_validate_long_hdr_typed buf pos end_v =
    quic_checked_long_hdr_err_typed (-6))) := by
      (grind [quic_checked_check_span_typed, quic_checked_get_u8_typed, quic_checked_get_u32be_typed,
          quic_checked_quic_u62_valid_p_typed, quic_checked_quic_u62_le_p_typed, quic_checked_quic_u62_add_fits_p_typed,
              quic_checked_u62_add_hi_typed, quic_checked_u62_add_lo_typed, quic_checked_u62_sub_hi_typed,
              quic_checked_u62_sub_lo_typed, quic_checked_quic_u62_le_2p60_p_typed, quic_checked_u62_fits_rem_p_typed,
              quic_checked_quic_varint_size_u62_typed, quic_checked_varint_hi_typed, quic_checked_varint_lo_typed,
              quic_checked_scan_varint_next_typed, quic_checked_quic_scan_varint_typed,
              quic_checked_quic_long_pkt_type_typed, quic_checked_long_hdr_err_typed,
              quic_checked_quic_validate_long_hdr_typed, quic_checked_quic_validate_short_hdr_typed,
              quic_checked_utf8_cont_p_typed, quic_checked_utf8_step_typed, u62Val, alien_fdiv_pos_eq,
              alien_fmod_pos_eq])

theorem quic_validate_long_hdr_rejects_unsupported_version (buf : List Int) (pos end_v : Int) (h0 : 0 <= pos) (h6 : pos
    + 6 <= end_v) (hlen : end_v <= aU8VecLenTyped buf) (hb0 : quic_checked_get_u8_typed buf pos >= 128) (hv0 : Ne
    (quic_checked_get_u32be_typed buf (pos + 1)) 0) (hv1 : Ne (quic_checked_get_u32be_typed buf (pos + 1)) 1) (hv2 : Ne
    (quic_checked_get_u32be_typed buf (pos + 1)) 1798521807) : quic_checked_quic_validate_long_hdr_typed buf pos end_v =
    quic_checked_long_hdr_err_typed (-14) := by
      (grind [quic_checked_check_span_typed, quic_checked_get_u8_typed, quic_checked_get_u32be_typed,
          quic_checked_quic_u62_valid_p_typed, quic_checked_quic_u62_le_p_typed, quic_checked_quic_u62_add_fits_p_typed,
              quic_checked_u62_add_hi_typed, quic_checked_u62_add_lo_typed, quic_checked_u62_sub_hi_typed,
              quic_checked_u62_sub_lo_typed, quic_checked_quic_u62_le_2p60_p_typed, quic_checked_u62_fits_rem_p_typed,
              quic_checked_quic_varint_size_u62_typed, quic_checked_varint_hi_typed, quic_checked_varint_lo_typed,
              quic_checked_scan_varint_next_typed, quic_checked_quic_scan_varint_typed,
              quic_checked_quic_long_pkt_type_typed, quic_checked_long_hdr_err_typed,
              quic_checked_quic_validate_long_hdr_typed, quic_checked_quic_validate_short_hdr_typed,
              quic_checked_utf8_cont_p_typed, quic_checked_utf8_step_typed, u62Val, alien_fdiv_pos_eq,
              alien_fmod_pos_eq])

theorem quic_validate_long_hdr_vn_exact (buf : List Int) (pos end_v : Int) (h0 : 0 <= pos) (h6 : pos + 6 <= end_v) (hlen
    : end_v <= aU8VecLenTyped buf) (hb0 : quic_checked_get_u8_typed buf pos >= 128) (hver : quic_checked_get_u32be_typed
    buf (pos + 1) = 0) (hd_room : quic_checked_get_u8_typed buf (pos + 5) + 1 <= end_v - (pos + 6)) (hs_room :
    quic_checked_get_u8_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5)) <= end_v - (pos + 6 +
    quic_checked_get_u8_typed buf (pos + 5) + 1)) : let dlen := quic_checked_get_u8_typed buf (pos + 5);
    let slen := quic_checked_get_u8_typed buf (pos + 6 + dlen); let after := pos + 6 + dlen + 1 + slen;
    let rem := end_v - after; ((rem < 4 \/ Ne (rem % 4) 0) -> quic_checked_quic_validate_long_hdr_typed buf pos end_v =
    quic_checked_long_hdr_err_typed (-2)) /\ (4 <= rem /\ rem % 4 = 0 -> quic_checked_quic_validate_long_hdr_typed buf
    pos end_v = QuicCheckedQuiclonghdrres.quic_checked_quiclonghdrres 0 4 (pos + 6) dlen (pos + 6 + dlen + 1) slen (-1)
    0 after rem end_v 0) := by
      (grind [quic_checked_check_span_typed, quic_checked_get_u8_typed, quic_checked_get_u32be_typed,
          quic_checked_quic_u62_valid_p_typed, quic_checked_quic_u62_le_p_typed, quic_checked_quic_u62_add_fits_p_typed,
              quic_checked_u62_add_hi_typed, quic_checked_u62_add_lo_typed, quic_checked_u62_sub_hi_typed,
              quic_checked_u62_sub_lo_typed, quic_checked_quic_u62_le_2p60_p_typed, quic_checked_u62_fits_rem_p_typed,
              quic_checked_quic_varint_size_u62_typed, quic_checked_varint_hi_typed, quic_checked_varint_lo_typed,
              quic_checked_scan_varint_next_typed, quic_checked_quic_scan_varint_typed,
              quic_checked_quic_long_pkt_type_typed, quic_checked_long_hdr_err_typed,
              quic_checked_quic_validate_long_hdr_typed, quic_checked_quic_validate_short_hdr_typed,
              quic_checked_utf8_cont_p_typed, quic_checked_utf8_step_typed, u62Val, alien_fdiv_pos_eq,
              alien_fmod_pos_eq])

theorem quic_validate_long_hdr_retry_min_tag (buf : List Int) (pos end_v : Int) (h0 : 0 <= pos) (h6 : pos + 6 <= end_v)
    (hlen : end_v <= aU8VecLenTyped buf) (hb0 : quic_checked_get_u8_typed buf pos >= 128) (hver :
    quic_checked_get_u32be_typed buf (pos + 1) = 1 \/ quic_checked_get_u32be_typed buf (pos + 1) = 1798521807) (hfix :
    (quic_checked_get_u8_typed buf pos / 64) % 2 = 1) (hd20 : quic_checked_get_u8_typed buf (pos + 5) <= 20) (hd_room :
    quic_checked_get_u8_typed buf (pos + 5) + 1 <= end_v - (pos + 6)) (hs20 : quic_checked_get_u8_typed buf (pos + 6 +
    quic_checked_get_u8_typed buf (pos + 5)) <= 20) (hs_room : quic_checked_get_u8_typed buf (pos + 6 +
    quic_checked_get_u8_typed buf (pos + 5)) <= end_v - (pos + 6 + quic_checked_get_u8_typed buf (pos + 5) + 1)) (hretry
    : quic_checked_quic_long_pkt_type_typed (quic_checked_get_u32be_typed buf (pos + 1)) ((quic_checked_get_u8_typed buf
    pos / 16) % 4) = 3) : let dlen := quic_checked_get_u8_typed buf (pos + 5);
    let slen := quic_checked_get_u8_typed buf (pos + 6 + dlen); let after := pos + 6 + dlen + 1 + slen;
    let rem := end_v - after; (rem < 17 -> quic_checked_quic_validate_long_hdr_typed buf pos end_v =
    quic_checked_long_hdr_err_typed (-2)) /\ (17 <= rem -> quic_checked_quic_validate_long_hdr_typed buf pos end_v =
    QuicCheckedQuiclonghdrres.quic_checked_quiclonghdrres (quic_checked_get_u32be_typed buf (pos + 1)) 3 (pos + 6) dlen
    (pos + 6 + dlen + 1) slen after (rem - 16) (after + (rem - 16)) 16 end_v 0) := by
      (grind [quic_checked_check_span_typed, quic_checked_get_u8_typed, quic_checked_get_u32be_typed,
          quic_checked_quic_u62_valid_p_typed, quic_checked_quic_u62_le_p_typed, quic_checked_quic_u62_add_fits_p_typed,
              quic_checked_u62_add_hi_typed, quic_checked_u62_add_lo_typed, quic_checked_u62_sub_hi_typed,
              quic_checked_u62_sub_lo_typed, quic_checked_quic_u62_le_2p60_p_typed, quic_checked_u62_fits_rem_p_typed,
              quic_checked_quic_varint_size_u62_typed, quic_checked_varint_hi_typed, quic_checked_varint_lo_typed,
              quic_checked_scan_varint_next_typed, quic_checked_quic_scan_varint_typed,
              quic_checked_quic_long_pkt_type_typed, quic_checked_long_hdr_err_typed,
              quic_checked_quic_validate_long_hdr_typed, quic_checked_quic_validate_short_hdr_typed,
              quic_checked_utf8_cont_p_typed, quic_checked_utf8_step_typed, u62Val, alien_fdiv_pos_eq,
              alien_fmod_pos_eq])

theorem quic_validate_long_hdr_ok_bounds (buf : List Int) (pos end_v : Int) (ver ptype dpos dlen spos slen tpos tlen
    ppos plen nx : Int) (hok : quic_checked_quic_validate_long_hdr_typed buf pos end_v =
    QuicCheckedQuiclonghdrres.quic_checked_quiclonghdrres ver ptype dpos dlen spos slen tpos tlen ppos plen nx 0) : 0 <=
    pos /\ pos + 6 = dpos /\ 0 <= dlen /\ dpos + dlen + 1 = spos /\ 0 <= slen /\ spos + slen <= ppos /\ 1 <= plen /\
    ppos + plen = nx /\ nx <= end_v /\ end_v <= aU8VecLenTyped buf /\ (ver = 0 \/ ver = 1 \/ ver = 1798521807) /\ (ptype
    = 3 -> 1 <= tlen) /\ (Ne ver 0 -> dlen <= 20 /\ slen <= 20) := by
  have hd_b := quic_get_bounds buf (pos + 5)
  have hs_b := quic_get_bounds buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5))
  have hT := scan_next_disj buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5) + 1 +
    quic_checked_get_u8_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5))) end_v false
  have hP := scan_next_disj buf (quic_checked_scan_varint_next_typed buf (pos + 6 + quic_checked_get_u8_typed buf
    (pos + 5) + 1 + quic_checked_get_u8_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5))) end_v false +
    quic_checked_varint_lo_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5) + 1 +
    quic_checked_get_u8_typed buf (pos + 6 + quic_checked_get_u8_typed buf (pos + 5)))) end_v false
  unfold quic_checked_quic_validate_long_hdr_typed at hok; simp only at hok
  simp only [quic_checked_long_hdr_err_typed] at hok
  generalize quic_checked_get_u8_typed buf (pos + 5) = dl at hok hd_b hs_b hT hP
  generalize quic_checked_get_u8_typed buf (pos + 6 + dl) = sl at hok hs_b hT hP
  generalize quic_checked_scan_varint_next_typed buf (pos + 6 + dl + 1 + sl) end_v false = tp at hok hT hP
  generalize quic_checked_varint_lo_typed buf (pos + 6 + dl + 1 + sl) = tlo at hok hP
  generalize quic_checked_scan_varint_next_typed buf (tp + tlo) end_v false = pp at hok hP
  generalize quic_checked_get_u8_typed buf pos = b0 at hok
  generalize quic_checked_get_u32be_typed buf (pos + 1) = vv at hok
  grind (splits := 40) [quic_checked_u62_fits_rem_p_typed]

private theorem utf8_cont_iff (b : Int) : quic_checked_utf8_cont_p_typed b = true <-> 128 <= b /\ b <= 191 := by
  (grind [quic_checked_check_span_typed, quic_checked_get_u8_typed, quic_checked_get_u32be_typed,
      quic_checked_quic_u62_valid_p_typed, quic_checked_quic_u62_le_p_typed, quic_checked_quic_u62_add_fits_p_typed,
          quic_checked_u62_add_hi_typed, quic_checked_u62_add_lo_typed, quic_checked_u62_sub_hi_typed,
          quic_checked_u62_sub_lo_typed, quic_checked_quic_u62_le_2p60_p_typed, quic_checked_u62_fits_rem_p_typed,
          quic_checked_quic_varint_size_u62_typed, quic_checked_varint_hi_typed, quic_checked_varint_lo_typed,
          quic_checked_scan_varint_next_typed, quic_checked_quic_scan_varint_typed,
          quic_checked_quic_long_pkt_type_typed, quic_checked_long_hdr_err_typed,
          quic_checked_quic_validate_long_hdr_typed, quic_checked_quic_validate_short_hdr_typed,
          quic_checked_utf8_cont_p_typed, quic_checked_utf8_step_typed, u62Val, alien_fdiv_pos_eq, alien_fmod_pos_eq])

private theorem dite_nonneg {P : Prop} [Decidable P] {a : P -> Int} {b : Not P -> Int} (ha : forall h, 0 <= a h) (hb :
    forall h, 0 <= b h) : 0 <= (if h : P then a h else b h) := by
  split <;> first | exact ha _ | exact hb _

/-- Flatten a Boolean `if c then b else false` guard into a conjunction. -/
private theorem ite_false_true {c : Prop} [Decidable c] {b : Bool} : ((if c then b else false) = true) = (c /\ b = true)
    := by
  by_cases h : c <;> simp [h]

/-- RFC 3629 width-`w` character classification of the bytes at `pos` (mirrors `quic_utf8_step_rfc3629_sound`). -/
private def utf8CharOk (buf : List Int) (pos w : Int) : Prop :=
  let b0 := quic_checked_get_u8_typed buf pos
  let b1 := quic_checked_get_u8_typed buf (pos + 1)
  let b2 := quic_checked_get_u8_typed buf (pos + 2)
  let b3 := quic_checked_get_u8_typed buf (pos + 3)
  (w = 1 /\ 0 <= b0 /\ b0 <= 127) \/ (w = 2 /\ 194 <= b0 /\ b0 <= 223 /\ 128 <= b1 /\ b1 <= 191) \/
  (w = 3 /\ 128 <= b2 /\ b2 <= 191 /\ ((b0 = 224 /\ 160 <= b1 /\ b1 <= 191) \/
    (((225 <= b0 /\ b0 <= 236) \/ (238 <= b0 /\ b0 <= 239)) /\ 128 <= b1 /\ b1 <= 191) \/
    (b0 = 237 /\ 128 <= b1 /\ b1 <= 159))) \/
  (w = 4 /\ 128 <= b2 /\ b2 <= 191 /\ 128 <= b3 /\ b3 <= 191 /\ ((b0 = 240 /\ 144 <= b1 /\ b1 <= 191) \/
    (241 <= b0 /\ b0 <= 243 /\ 128 <= b1 /\ b1 <= 191) \/ (b0 = 244 /\ 128 <= b1 /\ b1 <= 143)))

theorem quic_utf8_step_rfc3629_sound (buf : List Int) (pos end_v : Int) (hlt : pos < end_v) (hok : 0 <
    quic_checked_utf8_step_typed buf pos end_v) : let k := quic_checked_utf8_step_typed buf pos end_v;
    let b0 := quic_checked_get_u8_typed buf pos; let b1 := quic_checked_get_u8_typed buf (pos + 1);
    let b2 := quic_checked_get_u8_typed buf (pos + 2); let b3 := quic_checked_get_u8_typed buf (pos + 3); pos + k <=
    end_v /\ ((k = 1 /\ 0 <= b0 /\ b0 <= 127) \/ (k = 2 /\ 194 <= b0 /\ b0 <= 223 /\ 128 <= b1 /\ b1 <= 191) \/ (k = 3
    /\ 128 <= b2 /\ b2 <= 191 /\ ((b0 = 224 /\ 160 <= b1 /\ b1 <= 191) \/ (((225 <= b0 /\ b0 <= 236) \/ (238 <= b0 /\ b0
    <= 239)) /\ 128 <= b1 /\ b1 <= 191) \/ (b0 = 237 /\ 128 <= b1 /\ b1 <= 159))) \/ (k = 4 /\ 128 <= b2 /\ b2 <= 191 /\
    128 <= b3 /\ b3 <= 191 /\ ((b0 = 240 /\ 144 <= b1 /\ b1 <= 191) \/ (241 <= b0 /\ b0 <= 243 /\ 128 <= b1 /\ b1 <=
    191) \/ (b0 = 244 /\ 128 <= b1 /\ b1 <= 143)))) := by
  have hstep : forall w : Int, 0 < w ->
      (quic_checked_utf8_step_typed buf pos end_v = w <-> pos + w <= end_v /\ utf8CharOk buf pos w) := by
    intro w hw; have := quic_get_bounds buf pos
    unfold utf8CharOk quic_checked_utf8_step_typed; dsimp only; simp only [dite_eq_ite]
    simp only [ite_false_true, quic_checked_utf8_cont_p_typed, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]
    repeat' split
    all_goals (constructor <;> intro h <;> (try subst h) <;>
      (try simp only [Int.reduceEq, false_and, and_false, false_or, or_false, true_and, and_true] at *) <;> omega)
  have h := (hstep _ hok).mp rfl
  unfold utf8CharOk at h; exact h

private theorem utf8_step_nonneg (buf : List Int) (pos end_v : Int) : 0 <= quic_checked_utf8_step_typed buf pos end_v
    := by
      (grind [quic_checked_check_span_typed, quic_checked_get_u8_typed, quic_checked_get_u32be_typed,
          quic_checked_quic_u62_valid_p_typed, quic_checked_quic_u62_le_p_typed, quic_checked_quic_u62_add_fits_p_typed,
              quic_checked_u62_add_hi_typed, quic_checked_u62_add_lo_typed, quic_checked_u62_sub_hi_typed,
              quic_checked_u62_sub_lo_typed, quic_checked_quic_u62_le_2p60_p_typed, quic_checked_u62_fits_rem_p_typed,
              quic_checked_quic_varint_size_u62_typed, quic_checked_varint_hi_typed, quic_checked_varint_lo_typed,
              quic_checked_scan_varint_next_typed, quic_checked_quic_scan_varint_typed,
              quic_checked_quic_long_pkt_type_typed, quic_checked_long_hdr_err_typed,
              quic_checked_quic_validate_long_hdr_typed, quic_checked_quic_validate_short_hdr_typed,
              quic_checked_utf8_cont_p_typed, quic_checked_utf8_step_typed, u62Val, alien_fdiv_pos_eq,
              alien_fmod_pos_eq])

theorem quic_utf8_rejects_overlong_and_surrogates (buf : List Int) (pos end_v : Int) (hlt : pos < end_v) :
    let b0 := quic_checked_get_u8_typed buf pos; let b1 := quic_checked_get_u8_typed buf (pos + 1); ((128 <= b0 /\ b0 <=
    193) \/ (b0 = 224 /\ b1 < 160) \/ (b0 = 237 /\ b1 >= 160) \/ (b0 = 240 /\ b1 < 144) \/ (b0 = 244 /\ b1 >= 144) \/
    (245 <= b0)) -> quic_checked_utf8_step_typed buf pos end_v = 0 := by
      (grind [quic_checked_check_span_typed, quic_checked_get_u8_typed, quic_checked_get_u32be_typed,
          quic_checked_quic_u62_valid_p_typed, quic_checked_quic_u62_le_p_typed, quic_checked_quic_u62_add_fits_p_typed,
              quic_checked_u62_add_hi_typed, quic_checked_u62_add_lo_typed, quic_checked_u62_sub_hi_typed,
              quic_checked_u62_sub_lo_typed, quic_checked_quic_u62_le_2p60_p_typed, quic_checked_u62_fits_rem_p_typed,
              quic_checked_quic_varint_size_u62_typed, quic_checked_varint_hi_typed, quic_checked_varint_lo_typed,
              quic_checked_scan_varint_next_typed, quic_checked_quic_scan_varint_typed,
              quic_checked_quic_long_pkt_type_typed, quic_checked_long_hdr_err_typed,
              quic_checked_quic_validate_long_hdr_typed, quic_checked_quic_validate_short_hdr_typed,
              quic_checked_utf8_cont_p_typed, quic_checked_utf8_step_typed, u62Val, alien_fdiv_pos_eq,
              alien_fmod_pos_eq])

/-- Independent RFC 3629 Sec. 4 UTF-8 continuation byte (`0x80..0xBF`). -/
def rfc3629Tail (b : Int) : Prop := 128 <= b /\ b <= 191

/-- One accepted `utf8-valid-loop` step of width `w` from an in-bounds, non-final position. -/
private theorem loop_step_eq (buf : List Int) (pos end_v rem : Int) (hrem : rem >= 0) (h1 : 0 <= pos) (h2 : pos < end_v)
    (h3 : end_v <= aU8VecLenTyped buf) (h4 : 1 <= rem) (w : Int) (hw : 0 < w) (hs : quic_checked_utf8_step_typed buf pos
    end_v = w) : quic_checked_utf8_valid_loop_typed buf pos end_v rem hrem = quic_checked_utf8_valid_loop_typed buf (pos
    + w) end_v (rem - 1) (by omega) := by
  have hb : ((decide (pos < 0) || decide (pos > end_v)) || decide (pos >= aU8VecLenTyped buf)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  rw [quic_checked_utf8_valid_loop_typed]
  simp only [show Not (pos = end_v) by omega, show Not (rem <= 0) by omega, hb, Bool.false_eq_true, hs,
    show Not (w <= 0) by omega, reduceDIte]

private theorem utf8_valid_loop_ascii (buf : List Int) (pos end_v rem : Int) (hrem : 0 <= rem) (hpos : 0 <= pos) (hle :
    pos <= end_v) (hend : end_v <= aU8VecLenTyped buf) (hfit : end_v - pos <= rem) (hascii : forall i, pos <= i -> i <
    end_v -> quic_checked_get_u8_typed buf i <= 127) : quic_checked_utf8_valid_loop_typed buf pos end_v rem hrem = true
    := by
  induction hn : (end_v - pos).toNat generalizing pos rem with
  | zero => rw [quic_checked_utf8_valid_loop_typed]; simp only [show pos = end_v by omega, reduceDIte]
  | succ k ih =>
    have := quic_get_bounds buf pos; have := hascii pos (by omega) (by omega)
    have hs1 : quic_checked_utf8_step_typed buf pos end_v = 1 := by
      unfold quic_checked_utf8_step_typed
      have ha : (decide (quic_checked_get_u8_typed buf pos >= 0) &&
          decide (quic_checked_get_u8_typed buf pos <= 127)) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      simp only [ha, reduceDIte]
    rw [loop_step_eq buf pos end_v rem hrem hpos (by omega) hend (by omega) 1 (by omega) hs1]
    exact ih (pos + 1) (rem - 1) (by omega) (by omega) (by omega) (by omega)
      (fun i hi0 hi1 => hascii i (by omega) hi1) (by omega)

/-- Independent RFC 3629 Sec. 4 UTF-8 grammar. -/
inductive Rfc3629Valid : List Int -> Prop where
  | nil : Rfc3629Valid []
  | one {b0 : Int} {rest : List Int} :
      0 <= b0 -> b0 <= 127 ->
      Rfc3629Valid rest -> Rfc3629Valid (b0 :: rest)
  | two {b0 b1 : Int} {rest : List Int} :
      194 <= b0 -> b0 <= 223 -> rfc3629Tail b1 ->
      Rfc3629Valid rest -> Rfc3629Valid (b0 :: b1 :: rest)
  | three_e0 {b1 b2 : Int} {rest : List Int} :
      160 <= b1 -> b1 <= 191 -> rfc3629Tail b2 ->
      Rfc3629Valid rest -> Rfc3629Valid (224 :: b1 :: b2 :: rest)
  | three_mid {b0 b1 b2 : Int} {rest : List Int} :
      ((225 <= b0 /\ b0 <= 236) \/ (238 <= b0 /\ b0 <= 239)) ->
      rfc3629Tail b1 -> rfc3629Tail b2 ->
      Rfc3629Valid rest -> Rfc3629Valid (b0 :: b1 :: b2 :: rest)
  | three_ed {b1 b2 : Int} {rest : List Int} :
      128 <= b1 -> b1 <= 159 -> rfc3629Tail b2 ->
      Rfc3629Valid rest -> Rfc3629Valid (237 :: b1 :: b2 :: rest)
  | four_f0 {b1 b2 b3 : Int} {rest : List Int} :
      144 <= b1 -> b1 <= 191 -> rfc3629Tail b2 -> rfc3629Tail b3 ->
      Rfc3629Valid rest -> Rfc3629Valid (240 :: b1 :: b2 :: b3 :: rest)
  | four_mid {b0 b1 b2 b3 : Int} {rest : List Int} :
      241 <= b0 -> b0 <= 243 ->
      rfc3629Tail b1 -> rfc3629Tail b2 -> rfc3629Tail b3 ->
      Rfc3629Valid rest -> Rfc3629Valid (b0 :: b1 :: b2 :: b3 :: rest)
  | four_f4 {b1 b2 b3 : Int} {rest : List Int} :
      128 <= b1 -> b1 <= 143 -> rfc3629Tail b2 -> rfc3629Tail b3 ->
      Rfc3629Valid rest -> Rfc3629Valid (244 :: b1 :: b2 :: b3 :: rest)

/-- Pure byte slice `buf[pos..pos+n)` under safe `u8` semantics. -/
def quicBufSlice (buf : List Int) (pos : Int) : Nat -> List Int
  | 0 => []
  | n + 1 => quic_checked_get_u8_typed buf pos :: quicBufSlice buf (pos + 1) n

private theorem slice_cons {buf : List Int} {pos : Int} {k : Nat} {b : Int} {rest : List Int} (h : quicBufSlice buf pos
    k = b :: rest) : 1 <= k /\ quic_checked_get_u8_typed buf pos = b /\ quicBufSlice buf (pos + 1) (k - 1) = rest := by
  cases k with
  | zero => cases h
  | succ k =>
    simp only [quicBufSlice, List.cons.injEq] at h; exact And.intro (by omega) (And.intro h.1 (by simpa using h.2))

/-- Prepend one RFC 3629 character of width `w` to a valid slice. -/
private theorem rfc_cons (buf : List Int) (pos w : Int) (n : Nat) (hc : utf8CharOk buf pos w) (hr : Rfc3629Valid
    (quicBufSlice buf (pos + w) n)) : Rfc3629Valid (quicBufSlice buf pos (w.toNat + n)) := by
  simp only [utf8CharOk] at hc; rcases hc with h | h | h | h <;> rw [h.1] at hr |-
  . rw [show (1 : Int).toNat + n = n + 1 by omega]; simp only [quicBufSlice]; exact Rfc3629Valid.one h.2.1 h.2.2 hr
  . rw [show (2 : Int).toNat + n = n + 1 + 1 by omega]; simp only [quicBufSlice, Int.add_assoc, Int.reduceAdd]
    exact Rfc3629Valid.two h.2.1 h.2.2.1 (And.intro h.2.2.2.1 h.2.2.2.2) hr
  . rw [show (3 : Int).toNat + n = n + 1 + 1 + 1 by omega]; simp only [quicBufSlice, Int.add_assoc, Int.reduceAdd]
    rcases h.2.2.2 with g | g | g
    . rw [g.1]; exact Rfc3629Valid.three_e0 g.2.1 g.2.2 (And.intro h.2.1 h.2.2.1) hr
    . exact Rfc3629Valid.three_mid g.1 (And.intro g.2.1 g.2.2) (And.intro h.2.1 h.2.2.1) hr
    . rw [g.1]; exact Rfc3629Valid.three_ed g.2.1 g.2.2 (And.intro h.2.1 h.2.2.1) hr
  . rw [show (4 : Int).toNat + n = n + 1 + 1 + 1 + 1 by omega]; simp only [quicBufSlice, Int.add_assoc, Int.reduceAdd]
    have t2 := And.intro h.2.1 h.2.2.1; have t3 := And.intro h.2.2.2.1 h.2.2.2.2.1; rcases h.2.2.2.2.2 with g | g | g
    . rw [g.1]; exact Rfc3629Valid.four_f0 g.2.1 g.2.2 t2 t3 hr
    . exact Rfc3629Valid.four_mid g.1 g.2.1 (And.intro g.2.2.1 g.2.2.2) t2 t3 hr
    . rw [g.1]; exact Rfc3629Valid.four_f4 g.2.1 g.2.2 t2 t3 hr

private theorem utf8_loop_complete
    (hstep : forall (buf : List Int) (pos end_v w : Int), pos < end_v -> 0 < w ->
      (quic_checked_utf8_step_typed buf pos end_v = w <-> pos + w <= end_v /\ utf8CharOk buf pos w))
    (buf : List Int) (end_v : Int) (xs : List Int) (hv : Rfc3629Valid xs) : forall (pos :
    Int) (k : Nat) (rem : Int) (hrem : rem >= 0), quicBufSlice buf pos k = xs -> 0 <= pos -> end_v <= aU8VecLenTyped buf
    -> pos + (k : Int) = end_v -> (k : Int) <= rem -> quic_checked_utf8_valid_loop_typed buf pos end_v rem hrem = true
    := by
  induction hv with
  | nil =>
    intro pos k rem hrem hx hp hl he hk
    cases k with
    | zero => rw [quic_checked_utf8_valid_loop_typed]; simp only [show pos = end_v by omega, reduceDIte]
    | succ k => cases hx
  | _ =>
    rename_i ih; intro pos k rem hrem hx hp hl he hk; have s1 := slice_cons hx
    first
    | (have s2 := slice_cons s1.2.2; have s3 := slice_cons s2.2.2; have s4 := slice_cons s3.2.2
       simp only [Int.add_assoc, Int.reduceAdd] at s1 s2 s3 s4
       have hc : utf8CharOk buf pos 4 := by
         (((try unfold rfc3629Tail at *); simp only [utf8CharOk,
             true_and]; repeat (first | exact Or.inl (by omega) | apply Or.inr | omega)))
       rw [loop_step_eq buf pos end_v rem hrem hp (by omega) hl (by omega) 4 (by omega)
         ((hstep buf pos end_v 4 (by omega) (by omega)).mpr (And.intro (by omega) hc))]
       exact ih (pos + 4) (k - 1 - 1 - 1 - 1) (rem - 1) (by omega) s4.2.2 (by omega) hl (by omega) (by omega))
    | (have s2 := slice_cons s1.2.2; have s3 := slice_cons s2.2.2
       simp only [Int.add_assoc, Int.reduceAdd] at s1 s2 s3
       have hc : utf8CharOk buf pos 3 := by
         (((try unfold rfc3629Tail at *); simp only [utf8CharOk,
             true_and]; repeat (first | exact Or.inl (by omega) | apply Or.inr | omega)))
       rw [loop_step_eq buf pos end_v rem hrem hp (by omega) hl (by omega) 3 (by omega)
         ((hstep buf pos end_v 3 (by omega) (by omega)).mpr (And.intro (by omega) hc))]
       exact ih (pos + 3) (k - 1 - 1 - 1) (rem - 1) (by omega) s3.2.2 (by omega) hl (by omega) (by omega))
    | (have s2 := slice_cons s1.2.2; simp only [Int.add_assoc, Int.reduceAdd] at s1 s2
       have hc : utf8CharOk buf pos 2 := by
         (((try unfold rfc3629Tail at *); simp only [utf8CharOk,
             true_and]; repeat (first | exact Or.inl (by omega) | apply Or.inr | omega)))
       rw [loop_step_eq buf pos end_v rem hrem hp (by omega) hl (by omega) 2 (by omega)
         ((hstep buf pos end_v 2 (by omega) (by omega)).mpr (And.intro (by omega) hc))]
       exact ih (pos + 2) (k - 1 - 1) (rem - 1) (by omega) s2.2.2 (by omega) hl (by omega) (by omega))
    | (have hc : utf8CharOk buf pos 1 := by
         (((try unfold rfc3629Tail at *); simp only [utf8CharOk,
             true_and]; repeat (first | exact Or.inl (by omega) | apply Or.inr | omega)))
       rw [loop_step_eq buf pos end_v rem hrem hp (by omega) hl (by omega) 1 (by omega)
         ((hstep buf pos end_v 1 (by omega) (by omega)).mpr (And.intro (by omega) hc))]
       exact ih (pos + 1) (k - 1) (rem - 1) (by omega) s1.2.2 (by omega) hl (by omega) (by omega))

private theorem utf8_loop_sound
    (hinv : forall (buf : List Int) (pos end_v rem : Int) (hrem : rem >= 0),
      quic_checked_utf8_valid_loop_typed buf pos end_v rem hrem = true -> Not (pos = end_v) ->
      1 <= rem /\ 0 <= pos /\ pos < end_v /\ pos < aU8VecLenTyped buf /\
      0 < quic_checked_utf8_step_typed buf pos end_v /\ forall h,
      quic_checked_utf8_valid_loop_typed buf (pos + quic_checked_utf8_step_typed buf pos end_v) end_v (rem - 1) h =
        true)
    (m : Nat) : forall (buf : List Int) (pos end_v : Int) (hrem : (m : Int) >= 0),
    quic_checked_utf8_valid_loop_typed buf pos end_v (m : Int) hrem = true -> pos <= end_v /\ Rfc3629Valid (quicBufSlice
    buf pos (end_v - pos).toNat) := by
  induction m with
  | zero =>
    intro buf pos end_v hrem hok
    by_cases heq : pos = end_v
    . subst heq; simp only [Int.sub_self, Int.toNat_zero, quicBufSlice]; exact And.intro (Int.le_refl _) .nil
    . have := (hinv buf pos end_v _ hrem hok heq).1; omega
  | succ m ih =>
    intro buf pos end_v hrem hok
    by_cases heq : pos = end_v
    . subst heq; simp only [Int.sub_self, Int.toNat_zero, quicBufSlice]; exact And.intro (Int.le_refl _) .nil
    . have hi := hinv buf pos end_v _ hrem hok heq
      have hc := quic_utf8_step_rfc3629_sound buf pos end_v hi.2.2.1 hi.2.2.2.2.1
      have h5 := hi.2.2.2.2.2 (by omega)
      simp only [show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega] at h5
      have hr := ih buf _ end_v (by omega) h5
      have hv := rfc_cons buf pos _ _ hc.2 hr.2
      rw [show (quic_checked_utf8_step_typed buf pos end_v).toNat +
        (end_v - (pos + quic_checked_utf8_step_typed buf pos end_v)).toNat = (end_v - pos).toNat by omega] at hv
      exact And.intro (by omega) hv

/-- Full bidirectional soundness & completeness of `quic-utf8-valid?` against RFC 3629 Sec. 4. -/
theorem quic_utf8_valid_iff_rfc3629 (buf : List Int) (pos n : Int) : quic_checked_quic_utf8_valid_p_typed buf pos n =
    true <-> 0 <= pos /\ 0 <= n /\ pos + n <= aU8VecLenTyped buf /\ Rfc3629Valid (quicBufSlice buf pos n.toNat) := by
  have hinv : forall (b : List Int) (p e rem : Int) (hrem : rem >= 0),
      quic_checked_utf8_valid_loop_typed b p e rem hrem = true -> Not (p = e) ->
      1 <= rem /\ 0 <= p /\ p < e /\ p < aU8VecLenTyped b /\
      0 < quic_checked_utf8_step_typed b p e /\ forall h,
      quic_checked_utf8_valid_loop_typed b (p + quic_checked_utf8_step_typed b p e) e (rem - 1) h = true := by
    intro b p e rem hrem hok hne
    rw [quic_checked_utf8_valid_loop_typed] at hok; simp only [hne, reduceDIte] at hok; by_cases h1 : rem <= 0
    . simp only [h1, reduceDIte] at hok; cases hok
    by_cases h2 : ((decide (p < 0) || decide (p > e)) || decide (p >= aU8VecLenTyped b)) = true
    . simp only [h1, h2, reduceDIte] at hok; cases hok
    by_cases h3 : quic_checked_utf8_step_typed b p e <= 0
    . simp only [h1, h2, h3, reduceDIte] at hok; cases hok
    simp only [h1, h2, h3, Bool.false_eq_true, reduceDIte] at hok; simp only [Bool.or_eq_true, decide_eq_true_eq] at h2
    exact And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
      (And.intro (by omega) (fun _ => hok)))))
  have hstep : forall (b : List Int) (p e w : Int), p < e -> 0 < w ->
      (quic_checked_utf8_step_typed b p e = w <-> p + w <= e /\ utf8CharOk b p w) := by
    intro b p e w hlt hw; have := quic_get_bounds b p
    unfold utf8CharOk quic_checked_utf8_step_typed; dsimp only; simp only [dite_eq_ite]
    simp only [ite_false_true, quic_checked_utf8_cont_p_typed, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]
    repeat' split
    all_goals (constructor <;> intro h <;> (try subst h) <;>
      (try simp only [Int.reduceEq, false_and, and_false, false_or, or_false, true_and, and_true] at *) <;> omega)
  unfold quic_checked_quic_utf8_valid_p_typed
  by_cases hsp : quic_checked_check_span_typed (aU8VecLenTyped buf) pos n = true
  . have hr := (check_span_iff _ _ _).mp hsp; simp only [hsp, Bool.not_true, Bool.false_eq_true, reduceDIte]
    constructor
    . intro hok
      have hs := utf8_loop_sound hinv n.toNat buf pos (pos + n) (by omega)
        (by simpa [show (n.toNat : Int) = n by omega])
      rw [show (pos + n - pos).toNat = n.toNat by omega] at hs
      exact And.intro hr.2.1 (And.intro hr.2.2.2.1 (And.intro (by omega) hs.2))
    . intro h
      exact utf8_loop_complete hstep buf (pos + n) _ h.2.2.2 pos n.toNat n _ rfl hr.2.1 (by omega) (by omega) (by omega)
  . have := alien_u8Len_nonneg buf
    simp only [Bool.eq_false_iff.mpr hsp, Bool.not_false, reduceDIte, Bool.false_eq_true, false_iff]
    intro h; exact hsp ((check_span_iff _ _ _).mpr (by omega))

theorem quic_utf8_valid_bounds_and_ascii (buf : List Int) (pos n : Int) : (quic_checked_quic_utf8_valid_p_typed buf pos
    n = true -> quic_checked_check_span_typed (aU8VecLenTyped buf) pos n = true) /\ (quic_checked_check_span_typed
    (aU8VecLenTyped buf) pos n = true -> (forall i, pos <= i -> i < pos + n -> quic_checked_get_u8_typed buf i <= 127)
    -> quic_checked_quic_utf8_valid_p_typed buf pos n = true) := by
  unfold quic_checked_quic_utf8_valid_p_typed; constructor
  . intro h; split at h
    . cases h
    . rename_i hc; simpa [-quic_checked_check_span_typed] using hc
  . intro hsp hascii; have hr := (check_span_iff _ _ _).mp hsp
    simp only [hsp, Bool.not_true, Bool.false_eq_true, reduceDIte]
    exact utf8_valid_loop_ascii buf pos (pos + n) n (by omega) hr.2.1 (by omega) (by omega) (by omega) hascii

/-! ## Section 4: RFC 9000 Sec. 19 Decrypted Frame Validator Invariants -/

theorem quic_ack_range_no_underflow (ghi glo rhi rlo shi slo : Int) : (quic_checked_ack_range_valid_p_typed ghi glo rhi
    rlo shi slo = true <-> quic_checked_quic_u62_valid_p_typed ghi glo = true /\ quic_checked_quic_u62_valid_p_typed rhi
    rlo = true /\ quic_checked_quic_u62_valid_p_typed shi slo = true /\ u62Val ghi glo + 2 + u62Val rhi rlo <= u62Val
    shi slo) /\ (quic_checked_ack_range_valid_p_typed ghi glo rhi rlo shi slo = true ->
    let nhi := quic_checked_ack_next_shi_typed ghi glo rhi rlo shi slo;
    let nlo := quic_checked_ack_next_slo_typed glo rlo slo; quic_checked_quic_u62_valid_p_typed nhi nlo = true /\ u62Val
    nhi nlo = u62Val shi slo - (u62Val ghi glo + 2 + u62Val rhi rlo) /\ aRet61 (AVal.int nhi) = AVal.int nhi /\ aRet61
    (AVal.int nlo) = AVal.int nlo) := by
  have hp : (quic_checked_quic_u62_add_fits_p_typed ghi glo 0 2 = true ->
      quic_checked_quic_u62_valid_p_typed (quic_checked_u62_add_hi_typed ghi glo 0 2)
        (quic_checked_u62_add_lo_typed glo 2) = true /\
      u62Val (quic_checked_u62_add_hi_typed ghi glo 0 2) (quic_checked_u62_add_lo_typed glo 2) =
        u62Val ghi glo + 2) /\
      (quic_checked_ack_range_valid_p_typed ghi glo rhi rlo shi slo = true <->
        quic_checked_quic_u62_add_fits_p_typed ghi glo 0 2 = true /\
        quic_checked_quic_u62_le_p_typed (quic_checked_u62_add_hi_typed ghi glo 0 2)
          (quic_checked_u62_add_lo_typed glo 2) shi slo = true /\
        quic_checked_quic_u62_le_p_typed rhi rlo
          (quic_checked_u62_sub_hi_typed shi slo (quic_checked_u62_add_hi_typed ghi glo 0 2)
            (quic_checked_u62_add_lo_typed glo 2))
          (quic_checked_u62_sub_lo_typed slo (quic_checked_u62_add_lo_typed glo 2)) = true) := by
    constructor
    . intro hf; have := (quic_u62_add_fits_iff_val ghi glo 0 2).mp hf
      simp only [quic_u62_valid_iff, u62Val, quic_checked_u62_add_hi_typed, quic_checked_u62_add_lo_typed] at this |-
      split <;> omega
    . unfold quic_checked_ack_range_valid_p_typed; dsimp only
      cases quic_checked_quic_u62_add_fits_p_typed ghi glo 0 2 <;>
        cases quic_checked_quic_u62_le_p_typed (quic_checked_u62_add_hi_typed ghi glo 0 2)
          (quic_checked_u62_add_lo_typed glo 2) shi slo <;> simp
  dsimp only at hp |-
  have hf := quic_u62_add_fits_iff_val ghi glo 0 2
  simp only [quic_checked_ack_next_shi_typed, quic_checked_ack_next_slo_typed]
  generalize quic_checked_u62_add_hi_typed ghi glo 0 2 = ah at hp |-
  generalize quic_checked_u62_add_lo_typed glo 2 = al at hp |-
  rw [hp.2]; refine And.intro (Iff.intro (fun h => ?_) (fun h => ?_)) (fun h => ?_)
  . have := hf.mp h.1; have := hp.1 h.1; have := quic_u62_sub_no_underflow shi slo ah al h.2.1
    have := (quic_u62_le_iff_val _ _ _ _).mp h.2.2; have := (quic_u62_le_iff_val _ _ _ _).mp h.2.1
    simp only [quic_u62_valid_iff, u62Val] at *; omega
  . have hfit := hf.mpr (by simp only [quic_u62_valid_iff, u62Val] at *; omega); have := hp.1 hfit
    have hl := (quic_u62_le_iff_val ah al shi slo).mpr (by simp only [quic_u62_valid_iff, u62Val] at *; omega)
    have := quic_u62_sub_no_underflow shi slo ah al hl
    exact And.intro hfit (And.intro hl ((quic_u62_le_iff_val _ _ _ _).mpr
      (by simp only [quic_u62_valid_iff, u62Val] at *; omega)))
  . have hS := quic_u62_sub_no_underflow shi slo ah al h.2.1; have hT := quic_u62_sub_no_underflow _ _ rhi rlo h.2.2
    exact And.intro hT.1 (And.intro (by rw [hT.2.1, hS.2.1, (hp.1 h.1).2]; omega) hT.2.2)

/-- Independent multi-range ACK monotonicity specification (RFC 9000 Sec. 19.3.1). -/
inductive QuicValidAckRanges (buf : List Int) (end_v : Int) (strict : Bool) :
    Int -> Int -> Nat -> Int -> Prop where
  | nil {pos s : Int} : QuicValidAckRanges buf end_v strict pos s 0 pos
  | cons {pos p1 p2 s nx : Int} {rem : Nat} :
      quic_checked_scan_varint_next_typed buf pos end_v strict = p1 -> 0 <= p1 ->
      quic_checked_scan_varint_next_typed buf p1 end_v strict = p2 -> 0 <= p2 ->
      u62Val (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) + 2 +
        u62Val (quic_checked_varint_hi_typed buf p1) (quic_checked_varint_lo_typed buf p1) <= s ->
      QuicValidAckRanges buf end_v strict p2
        (s - (u62Val (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) + 2 +
              u62Val (quic_checked_varint_hi_typed buf p1) (quic_checked_varint_lo_typed buf p1)))
        rem nx ->
      QuicValidAckRanges buf end_v strict pos s (rem + 1) nx

/-- Complete inductive multi-range monotonicity soundness of `ack-ranges-loop`. -/
theorem quic_ack_ranges_loop_sound (m : Nat) : forall (buf : List Int) (pos end_v : Int) (strict : Bool) (shi slo : Int)
    (hrem : (m : Int) >= 0), quic_checked_quic_u62_valid_p_typed shi slo = true -> 0 <=
    quic_checked_ack_ranges_loop_typed buf pos end_v strict shi slo (m : Int) hrem ->
    let nx := quic_checked_ack_ranges_loop_typed buf pos end_v strict shi slo (m : Int) hrem; QuicValidAckRanges buf
    end_v strict pos (u62Val shi slo) m nx /\ pos <= nx /\ (0 < m -> pos < nx /\ nx <= end_v) := by
  induction m with
  | zero =>
    intro buf pos end_v strict shi slo hrem _ _; rw [quic_checked_ack_ranges_loop_typed]
    simp only [show ((0 : Nat) : Int) <= 0 by omega, reduceDIte]
    exact And.intro .nil (And.intro (by omega) (fun h => by omega))
  | succ m ih =>
    intro buf pos end_v strict shi slo hrem hsv hok
    rw [quic_checked_ack_ranges_loop_typed] at hok |-
    simp only [show Not (((m + 1 : Nat) : Int) <= 0) by omega, show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega,
      reduceDIte] at hok |-
    have hd1 := scan_next_disj buf pos end_v strict
    generalize hp1 : quic_checked_scan_varint_next_typed buf pos end_v strict = p1 at hok hd1 |-
    have hd2 := scan_next_disj buf p1 end_v strict
    generalize hp2 : quic_checked_scan_varint_next_typed buf p1 end_v strict = p2 at hok hd2 |-
    by_cases h1 : p1 < 0; . simp only [h1, reduceDIte] at hok; omega
    by_cases h2 : p2 < 0; . simp only [h1, h2, reduceDIte] at hok; omega
    simp only [h1, h2, reduceDIte] at hok |-
    split at hok; . omega
    rename_i hrv; simp only [Bool.not_eq_true', Bool.not_eq_false] at hrv; simp only [hrv, Bool.not_true,
        Bool.false_eq_true, reduceDIte] at hok |-
    have hle := ((quic_ack_range_no_underflow _ _ _ _ _ _).1.mp hrv).2.2.2
    have hnxt := (quic_ack_range_no_underflow _ _ _ _ _ _).2 hrv; dsimp only at hnxt
    have hrec := ih buf p2 end_v strict _ _ (by omega) hnxt.1 hok; dsimp only at hrec; rw [hnxt.2.1] at hrec
    refine And.intro (.cons hp1 (by omega) hp2 (by omega) hle hrec.1) (And.intro (by omega) (fun _ => ?_))
    cases m with
    | zero => rw [quic_checked_ack_ranges_loop_typed]; simp only [show ((0 : Nat) : Int) <= 0 by omega,
        reduceDIte]; omega
    | succ m' => have := hrec.2.2 (by omega); omega

theorem quic_scan_ack_frame_rejects_underflow_and_excess_ranges (buf : List Int) (pos end_v : Int) (strict has_ecn :
    Bool) : let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict;
    let lhi := quic_checked_varint_hi_typed buf pos; let llo := quic_checked_varint_lo_typed buf pos;
    let p2 := quic_checked_scan_varint_next_typed buf p1 end_v strict;
    let p3 := quic_checked_scan_varint_next_typed buf p2 end_v strict; let chi := quic_checked_varint_hi_typed buf p2;
    let clo := quic_checked_varint_lo_typed buf p2; let p4 := quic_checked_scan_varint_next_typed buf p3 end_v strict;
    let fhi := quic_checked_varint_hi_typed buf p3; let flo := quic_checked_varint_lo_typed buf p3; 0 <= p1 -> 0 <= p2
    -> 0 <= p3 -> 0 <= p4 -> ((u62Val lhi llo < u62Val fhi flo -> quic_checked_scan_ack_frame_typed buf pos end_v strict
    has_ecn = -7) /\ (u62Val fhi flo <= u62Val lhi llo /\ (chi > 0 \/ clo > (end_v - p4) / 2) ->
    quic_checked_scan_ack_frame_typed buf pos end_v strict has_ecn = -2)) := by
  intros; (grind [quic_checked_scan_ack_frame_typed, quic_checked_scan_crypto_frame_typed,
      quic_checked_scan_stream_frame_typed, quic_checked_scan_new_cid_frame_typed,
          quic_checked_scan_max_streams_frame_typed, quic_checked_scan_new_token_frame_typed,
          quic_checked_scan_close_frame_typed, quic_checked_u62_fits_rem_p_typed, quic_u62_le_iff_val, scan_next_disj,
          quic_u62_add_fits_iff_val, quic_u62_le_2p60_iff_val, quic_u62_valid_iff, varint_hi_lo_valid, u62Val,
          alien_fdiv_pos_eq, alien_fmod_pos_eq])

theorem quic_scan_crypto_frame_rejects_u62_overflow_and_truncation (buf : List Int) (pos end_v : Int) (strict : Bool) :
    let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict; let ohi := quic_checked_varint_hi_typed buf pos;
    let olo := quic_checked_varint_lo_typed buf pos; let p2 := quic_checked_scan_varint_next_typed buf p1 end_v strict;
    let lhi := quic_checked_varint_hi_typed buf p1; let llo := quic_checked_varint_lo_typed buf p1; (0 <= p1 -> 0 <= p2
    -> (u62Val ohi olo + u62Val lhi llo > 4611686018427387903 -> quic_checked_scan_crypto_frame_typed buf pos end_v
    strict = -8) /\ (u62Val ohi olo + u62Val lhi llo <= 4611686018427387903 /\ quic_checked_u62_fits_rem_p_typed lhi llo
    (end_v - p2) = false -> quic_checked_scan_crypto_frame_typed buf pos end_v strict = -2)) /\ (0 <=
    quic_checked_scan_crypto_frame_typed buf pos end_v strict -> pos < quic_checked_scan_crypto_frame_typed buf pos
    end_v strict /\ quic_checked_scan_crypto_frame_typed buf pos end_v strict <= end_v /\ u62Val ohi olo + u62Val lhi
    llo <= 4611686018427387903) := by
  intros; (grind [quic_checked_scan_ack_frame_typed, quic_checked_scan_crypto_frame_typed,
      quic_checked_scan_stream_frame_typed, quic_checked_scan_new_cid_frame_typed,
          quic_checked_scan_max_streams_frame_typed, quic_checked_scan_new_token_frame_typed,
          quic_checked_scan_close_frame_typed, quic_checked_u62_fits_rem_p_typed, quic_u62_le_iff_val, scan_next_disj,
          quic_u62_add_fits_iff_val, quic_u62_le_2p60_iff_val, quic_u62_valid_iff, varint_hi_lo_valid, u62Val,
          alien_fdiv_pos_eq, alien_fmod_pos_eq])

theorem quic_scan_stream_frame_rejects_u62_overflow_and_bounds
    (buf : List Int) (pos end_v flags : Int) (strict : Bool) :
    (0 <= quic_checked_scan_stream_frame_typed buf pos end_v strict flags ->
      pos < quic_checked_scan_stream_frame_typed buf pos end_v strict flags /\
      quic_checked_scan_stream_frame_typed buf pos end_v strict flags <= end_v) /\
    (let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
     let p2 := quic_checked_scan_varint_next_typed buf p1 end_v strict
     let p3 := quic_checked_scan_varint_next_typed buf p2 end_v strict
     flags >= 4 -> (flags / 2) % 2 = 1 -> 0 <= p1 -> 0 <= p2 -> 0 <= p3 ->
     u62Val (quic_checked_varint_hi_typed buf p1) (quic_checked_varint_lo_typed buf p1) +
     u62Val (quic_checked_varint_hi_typed buf p2) (quic_checked_varint_lo_typed buf p2) >
       4611686018427387903 ->
     quic_checked_scan_stream_frame_typed buf pos end_v strict flags = -8) := by
  intros; (grind [quic_checked_scan_ack_frame_typed, quic_checked_scan_crypto_frame_typed,
      quic_checked_scan_stream_frame_typed, quic_checked_scan_new_cid_frame_typed,
          quic_checked_scan_max_streams_frame_typed, quic_checked_scan_new_token_frame_typed,
          quic_checked_scan_close_frame_typed, quic_checked_u62_fits_rem_p_typed, quic_u62_le_iff_val, scan_next_disj,
          quic_u62_add_fits_iff_val, quic_u62_le_2p60_iff_val, quic_u62_valid_iff, varint_hi_lo_valid, u62Val,
          alien_fdiv_pos_eq, alien_fmod_pos_eq])

theorem quic_scan_max_streams_rejects_over_2p60 (buf : List Int) (pos end_v : Int) (strict : Bool) (hp1 : 0 <=
    quic_checked_scan_varint_next_typed buf pos end_v strict) : let hi := quic_checked_varint_hi_typed buf pos;
    let lo := quic_checked_varint_lo_typed buf pos; (u62Val hi lo > 1152921504606846976 ->
    quic_checked_scan_max_streams_frame_typed buf pos end_v strict = -10) /\ (u62Val hi lo <= 1152921504606846976 ->
    quic_checked_scan_max_streams_frame_typed buf pos end_v strict = quic_checked_scan_varint_next_typed buf pos end_v
    strict) := by
  intros; (grind [quic_checked_scan_ack_frame_typed, quic_checked_scan_crypto_frame_typed,
      quic_checked_scan_stream_frame_typed, quic_checked_scan_new_cid_frame_typed,
          quic_checked_scan_max_streams_frame_typed, quic_checked_scan_new_token_frame_typed,
          quic_checked_scan_close_frame_typed, quic_checked_u62_fits_rem_p_typed, quic_u62_le_iff_val, scan_next_disj,
          quic_u62_add_fits_iff_val, quic_u62_le_2p60_iff_val, quic_u62_valid_iff, varint_hi_lo_valid, u62Val,
          alien_fdiv_pos_eq, alien_fmod_pos_eq])

theorem quic_scan_new_cid_enforces_retire_and_cid_len (buf : List Int) (pos end_v : Int) (strict : Bool) :
    let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict; let shi := quic_checked_varint_hi_typed buf pos;
    let slo := quic_checked_varint_lo_typed buf pos; let p2 := quic_checked_scan_varint_next_typed buf p1 end_v strict;
    let rhi := quic_checked_varint_hi_typed buf p1; let rlo := quic_checked_varint_lo_typed buf p1; 0 <= p1 -> 0 <= p2
    -> ((u62Val rhi rlo > u62Val shi slo -> quic_checked_scan_new_cid_frame_typed buf pos end_v strict = -11) /\ (u62Val
    rhi rlo <= u62Val shi slo /\ p2 < end_v /\ (quic_checked_get_u8_typed buf p2 < 1 \/ quic_checked_get_u8_typed buf p2
    > 20) -> quic_checked_scan_new_cid_frame_typed buf pos end_v strict = -6) /\ (u62Val rhi rlo <= u62Val shi slo /\ p2
    < end_v /\ 1 <= quic_checked_get_u8_typed buf p2 /\ quic_checked_get_u8_typed buf p2 <= 20 /\ end_v - (p2 + 1) <
    quic_checked_get_u8_typed buf p2 + 16 -> quic_checked_scan_new_cid_frame_typed buf pos end_v strict = -2)) := by
  intros; (grind [quic_checked_scan_ack_frame_typed, quic_checked_scan_crypto_frame_typed,
      quic_checked_scan_stream_frame_typed, quic_checked_scan_new_cid_frame_typed,
          quic_checked_scan_max_streams_frame_typed, quic_checked_scan_new_token_frame_typed,
          quic_checked_scan_close_frame_typed, quic_checked_u62_fits_rem_p_typed, quic_u62_le_iff_val, scan_next_disj,
          quic_u62_add_fits_iff_val, quic_u62_le_2p60_iff_val, quic_u62_valid_iff, varint_hi_lo_valid, u62Val,
          alien_fdiv_pos_eq, alien_fmod_pos_eq])

theorem quic_scan_new_token_rejects_zero_len (buf : List Int) (pos end_v : Int) (strict : Bool) (hp1 : 0 <=
    quic_checked_scan_varint_next_typed buf pos end_v strict) (hhi0 : quic_checked_varint_hi_typed buf pos = 0) (hlo0 :
    quic_checked_varint_lo_typed buf pos = 0) : quic_checked_scan_new_token_frame_typed buf pos end_v strict = -9 := by
  intros; (grind [quic_checked_scan_ack_frame_typed, quic_checked_scan_crypto_frame_typed,
      quic_checked_scan_stream_frame_typed, quic_checked_scan_new_cid_frame_typed,
          quic_checked_scan_max_streams_frame_typed, quic_checked_scan_new_token_frame_typed,
          quic_checked_scan_close_frame_typed, quic_checked_u62_fits_rem_p_typed, quic_u62_le_iff_val, scan_next_disj,
          quic_u62_add_fits_iff_val, quic_u62_le_2p60_iff_val, quic_u62_valid_iff, varint_hi_lo_valid, u62Val,
          alien_fdiv_pos_eq, alien_fmod_pos_eq])

/-- Independent RFC 9000 Sec. 19.19 CONNECTION_CLOSE (`0x1C` transport vs `0x1D` application) layout + UTF-8 spec. -/
def QuicValidCloseFrame (buf : List Int) (pos end_v : Int)
    (strict is_transport check_utf8 : Bool) (nx : Int) : Prop :=
  let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
  if is_transport = true then
    let p2 := quic_checked_scan_varint_next_typed buf p1 end_v strict
    let p3 := quic_checked_scan_varint_next_typed buf p2 end_v strict
    let lhi := quic_checked_varint_hi_typed buf p2
    let llo := quic_checked_varint_lo_typed buf p2
    0 <= p1 /\ 0 <= p2 /\ 0 <= p3 /\ lhi = 0 /\ 0 <= llo /\ llo <= end_v - p3 /\
    nx = p3 + llo /\ (check_utf8 = true -> Rfc3629Valid (quicBufSlice buf p3 llo.toNat))
  else
    let p3 := quic_checked_scan_varint_next_typed buf p1 end_v strict
    let lhi := quic_checked_varint_hi_typed buf p1
    let llo := quic_checked_varint_lo_typed buf p1
    0 <= p1 /\ 0 <= p3 /\ lhi = 0 /\ 0 <= llo /\ llo <= end_v - p3 /\
    nx = p3 + llo /\ (check_utf8 = true -> Rfc3629Valid (quicBufSlice buf p3 llo.toNat))

/-- Complete soundness of `scan-close-frame` (`0x1C` 3 varints vs `0x1D` 2 varints + strict `-12` UTF-8 gate). -/
theorem quic_scan_close_frame_exact (buf : List Int) (pos end_v : Int)
    (strict is_transport check_utf8 : Bool) :
    (0 <= quic_checked_scan_close_frame_typed buf pos end_v strict is_transport check_utf8 ->
      let nx := quic_checked_scan_close_frame_typed buf pos end_v strict is_transport check_utf8
      QuicValidCloseFrame buf pos end_v strict is_transport check_utf8 nx /\
      pos < nx /\ nx <= end_v) /\
    (let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
     let p2 := if is_transport = true then quic_checked_scan_varint_next_typed buf p1 end_v strict else p1
     let p3 := quic_checked_scan_varint_next_typed buf p2 end_v strict
     let lhi := quic_checked_varint_hi_typed buf p2
     let llo := quic_checked_varint_lo_typed buf p2
     0 <= p1 -> 0 <= p2 -> 0 <= p3 -> lhi = 0 -> 0 <= llo -> llo <= end_v - p3 ->
     check_utf8 = true -> Not (Rfc3629Valid (quicBufSlice buf p3 llo.toNat)) ->
     quic_checked_scan_close_frame_typed buf pos end_v strict is_transport check_utf8 = -12) := by
  simp only [QuicValidCloseFrame]; cases is_transport <;> cases check_utf8 <;> (try dsimp only) <;>
  grind (splits := 30) [quic_checked_scan_close_frame_typed, quic_utf8_valid_iff_rfc3629, scan_next_disj,
    quic_checked_u62_fits_rem_p_typed]

/-- Independent specification of consuming exactly `k` RFC 9000 varints. -/
inductive QuicSkipVarints (buf : List Int) (end_v : Int) (strict : Bool) :
    Int -> Nat -> Int -> Prop where
  | zero {pos : Int} : QuicSkipVarints buf end_v strict pos 0 pos
  | step {pos p1 nx : Int} {k : Nat} :
      quic_checked_scan_varint_next_typed buf pos end_v strict = p1 -> 0 <= p1 ->
      QuicSkipVarints buf end_v strict p1 k nx ->
      QuicSkipVarints buf end_v strict pos (k + 1) nx

private theorem skip_varints_sound (k : Nat) : forall (buf : List Int) (pos end_v : Int) (strict : Bool) (hk : (k : Int)
    >= 0), 0 <= quic_checked_skip_varints_typed buf pos end_v strict (k : Int) hk ->
    let nx := quic_checked_skip_varints_typed buf pos end_v strict (k : Int) hk; QuicSkipVarints buf end_v strict pos k
    nx /\ pos <= nx /\ (0 < k -> pos < nx /\ nx <= end_v) := by
  induction k with
  | zero =>
    intro buf pos end_v strict hk _; rw [quic_checked_skip_varints_typed]
    simp only [show ((0 : Nat) : Int) <= 0 by omega, reduceDIte]
    exact And.intro .zero (And.intro (by omega) (fun h => by omega))
  | succ k ih =>
    intro buf pos end_v strict hk hok
    rw [quic_checked_skip_varints_typed] at hok |-
    simp only [show Not (((k + 1 : Nat) : Int) <= 0) by omega, show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega,
      reduceDIte] at hok |-
    have hd := scan_next_disj buf pos end_v strict
    generalize hp1 : quic_checked_scan_varint_next_typed buf pos end_v strict = p1 at hok hd |-
    by_cases h1 : p1 < 0; . simp only [h1, reduceDIte] at hok; omega
    simp only [h1, reduceDIte] at hok |-
    have hrec := ih buf p1 end_v strict (by omega) hok; dsimp only at hrec
    refine And.intro (.step hp1 (by omega) hrec.1) (And.intro (by omega) (fun _ => ?_))
    cases k with
    | zero => rw [quic_checked_skip_varints_typed]; simp only [show ((0 : Nat) : Int) <= 0 by omega, reduceDIte]; omega
    | succ k' => have := hrec.2.2 (by omega); omega

/-- Independent RFC 9000 Sec. 19.3 ACK (`0x02`) / ACK_ECN (`0x03`, exact 3 ECN varints) frame body spec. -/
def QuicValidAckFrame (buf : List Int) (pos end_v : Int) (strict has_ecn : Bool) (nx : Int) : Prop :=
  let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
  let p2 := quic_checked_scan_varint_next_typed buf p1 end_v strict
  let p3 := quic_checked_scan_varint_next_typed buf p2 end_v strict
  let p4 := quic_checked_scan_varint_next_typed buf p3 end_v strict
  let lhi := quic_checked_varint_hi_typed buf pos
  let llo := quic_checked_varint_lo_typed buf pos
  let chi := quic_checked_varint_hi_typed buf p2
  let clo := quic_checked_varint_lo_typed buf p2
  let fhi := quic_checked_varint_hi_typed buf p3
  let flo := quic_checked_varint_lo_typed buf p3
  0 <= p1 /\ 0 <= p2 /\ 0 <= p3 /\ 0 <= p4 /\
  u62Val fhi flo <= u62Val lhi llo /\ chi = 0 /\ 0 <= clo /\ clo <= (end_v - p4) / 2 /\
  exists p5, QuicValidAckRanges buf end_v strict p4 (u62Val lhi llo - u62Val fhi flo) clo.toNat p5 /\
        (if has_ecn = true then QuicSkipVarints buf end_v strict p5 3 nx else nx = p5)

private theorem ack_loop_sound' {buf : List Int} {pos end_v : Int} {strict : Bool} {shi slo rem : Int} {hrem : rem >= 0}
    (hsv : quic_checked_quic_u62_valid_p_typed shi slo = true) (hok : Not (quic_checked_ack_ranges_loop_typed buf pos
    end_v strict shi slo rem hrem < 0)) : QuicValidAckRanges buf end_v strict pos (u62Val shi slo) rem.toNat
    (quic_checked_ack_ranges_loop_typed buf pos end_v strict shi slo rem hrem) /\ pos <=
    quic_checked_ack_ranges_loop_typed buf pos end_v strict shi slo rem hrem /\ (rem = 0 ->
    quic_checked_ack_ranges_loop_typed buf pos end_v strict shi slo rem hrem = pos) /\ (0 < rem ->
    quic_checked_ack_ranges_loop_typed buf pos end_v strict shi slo rem hrem <= end_v) := by
  have h := quic_ack_ranges_loop_sound rem.toNat buf pos end_v strict shi slo (by omega) hsv
  simp only [show (rem.toNat : Int) = rem by omega] at h; have h := h (by omega)
  refine And.intro h.1 (And.intro h.2.1 (And.intro (fun hz => ?_) (fun hp => (h.2.2 (by omega)).2)))
  subst hz; rw [quic_checked_ack_ranges_loop_typed]; simp

private theorem skipk_sound {buf : List Int} {pos end_v nx : Int} {strict : Bool} (k : Nat) {h : (k : Int) >= 0} (hnx :
    quic_checked_skip_varints_typed buf pos end_v strict (k : Int) h = nx) (hok : 0 <= nx) (hk : 0 < k) :
    QuicSkipVarints buf end_v strict pos k nx /\ pos < nx /\ nx <= end_v := by
  have hs := skip_varints_sound k buf pos end_v strict h (by rw [hnx]; exact hok)
  simp only [hnx] at hs; exact And.intro hs.1 (hs.2.2 (by omega))

private theorem hi_nonneg_of_lo {buf : List Int} {p : Int} (h : Not (quic_checked_varint_lo_typed buf p < 0)) : 0 <=
    quic_checked_varint_hi_typed buf p := ((quic_u62_valid_iff _ _).mp (varint_hi_lo_valid buf p)).1

/-- Complete soundness of `scan-ack-frame` (`0x02` ACK & `0x03` ACK_ECN with exact 3 ECN varints). -/
theorem quic_scan_ack_frame_sound (buf : List Int) (pos end_v : Int) (strict has_ecn : Bool) (hok : 0 <=
    quic_checked_scan_ack_frame_typed buf pos end_v strict has_ecn) :
    let nx := quic_checked_scan_ack_frame_typed buf pos end_v strict has_ecn; QuicValidAckFrame buf pos end_v strict
    has_ecn nx /\ pos < nx /\ nx <= end_v := by
  dsimp only; generalize hnx : quic_checked_scan_ack_frame_typed buf pos end_v strict has_ecn = nx at hok |-
  unfold quic_checked_scan_ack_frame_typed at hnx; simp only at hnx
  split at hnx; . omega
  rename_i h1; have d1 := (scan_next_disj buf _ end_v strict).resolve_left h1
  split at hnx; . omega
  rename_i h2; have d2 := (scan_next_disj buf _ end_v strict).resolve_left h2
  split at hnx; . omega
  rename_i h3; have d3 := (scan_next_disj buf _ end_v strict).resolve_left h3
  split at hnx; . omega
  rename_i h4; have d4 := (scan_next_disj buf _ end_v strict).resolve_left h4
  split at hnx; . omega
  rename_i hle; simp only [Bool.not_eq_true', Bool.not_eq_false] at hle
  have hlv := (quic_u62_le_iff_val _ _ _ _).mp hle; have hsub := quic_u62_sub_no_underflow _ _ _ _ hle
  split at hnx; . omega
  rename_i hc
  split at hnx; . omega
  rename_i hb; simp only [Bool.or_eq_true, decide_eq_true_eq, not_or, alien_fdiv_pos_eq _ 2 (by omega)] at hb
  split at hnx; . omega
  rename_i h5; have har := ack_loop_sound' hsub.1 h5; rw [hsub.2.1] at har
  have hc0 := hi_nonneg_of_lo hc
  have hle5 := (Int.lt_or_eq_of_le (Int.not_lt.mp hc)).elim (fun h => har.2.2.2 h)
    (fun h => by rw [har.2.2.1 h.symm]; omega)
  simp only [QuicValidAckFrame]
  cases has_ecn
  case false =>
    simp only [Bool.false_eq_true, reduceDIte, reduceIte] at hnx |-; subst hnx
    exact And.intro (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
      (And.intro hlv.2.2 (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
      (Exists.intro _ (And.intro har.1 rfl)))))))))) (And.intro (by omega) (by omega))
  case true =>
    simp only [reduceDIte, reduceIte] at hnx |-; have hs := skipk_sound 3 hnx hok (by decide)
    exact And.intro (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
      (And.intro hlv.2.2 (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
      (Exists.intro _ (And.intro har.1 hs.1)))))))))) (And.intro (by omega) (by omega))

/-- Independent RFC 9000 Sec. 19.6 CRYPTO (`0x06`) frame body spec. -/
def QuicValidCryptoFrame (buf : List Int) (pos end_v : Int) (strict : Bool) (nx : Int) : Prop :=
  let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
  let p2 := quic_checked_scan_varint_next_typed buf p1 end_v strict
  let ohi := quic_checked_varint_hi_typed buf pos
  let olo := quic_checked_varint_lo_typed buf pos
  let lhi := quic_checked_varint_hi_typed buf p1
  let llo := quic_checked_varint_lo_typed buf p1
  0 <= p1 /\ 0 <= p2 /\ u62Val ohi olo + u62Val lhi llo <= 4611686018427387903 /\
  lhi = 0 /\ 0 <= llo /\ llo <= end_v - p2 /\ nx = p2 + llo

private theorem scan_crypto_frame_sound (buf : List Int) (pos end_v : Int) (strict : Bool) (hok : 0 <=
    quic_checked_scan_crypto_frame_typed buf pos end_v strict) :
    let nx := quic_checked_scan_crypto_frame_typed buf pos end_v strict; QuicValidCryptoFrame buf pos end_v strict nx /\
    pos < nx /\ nx <= end_v := by
  dsimp only; simp only [QuicValidCryptoFrame]; (grind (splits := 30) [quic_checked_scan_ack_frame_typed,
      quic_checked_scan_crypto_frame_typed, quic_checked_scan_stream_frame_typed, quic_checked_scan_new_cid_frame_typed,
          quic_checked_scan_max_streams_frame_typed, quic_checked_scan_new_token_frame_typed,
          quic_checked_scan_close_frame_typed, quic_checked_u62_fits_rem_p_typed, quic_u62_le_iff_val, scan_next_disj,
          quic_u62_add_fits_iff_val, quic_u62_le_2p60_iff_val, quic_u62_valid_iff, varint_hi_lo_valid, u62Val,
          alien_fdiv_pos_eq, alien_fmod_pos_eq])

/-- Independent RFC 9000 Sec. 19.7 NEW_TOKEN (`0x07`, `1 <= token_len <= rem`) frame body spec. -/
def QuicValidNewTokenFrame (buf : List Int) (pos end_v : Int) (strict : Bool) (nx : Int) : Prop :=
  let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
  let lhi := quic_checked_varint_hi_typed buf pos
  let llo := quic_checked_varint_lo_typed buf pos
  0 <= p1 /\ lhi = 0 /\ 1 <= llo /\ llo <= end_v - p1 /\ nx = p1 + llo

private theorem scan_new_token_frame_sound (buf : List Int) (pos end_v : Int) (strict : Bool) (hok : 0 <=
    quic_checked_scan_new_token_frame_typed buf pos end_v strict) :
    let nx := quic_checked_scan_new_token_frame_typed buf pos end_v strict; QuicValidNewTokenFrame buf pos end_v strict
    nx /\ pos < nx /\ nx <= end_v := by
  dsimp only; simp only [QuicValidNewTokenFrame]; (grind [quic_checked_scan_ack_frame_typed,
      quic_checked_scan_crypto_frame_typed, quic_checked_scan_stream_frame_typed, quic_checked_scan_new_cid_frame_typed,
          quic_checked_scan_max_streams_frame_typed, quic_checked_scan_new_token_frame_typed,
          quic_checked_scan_close_frame_typed, quic_checked_u62_fits_rem_p_typed, quic_u62_le_iff_val, scan_next_disj,
          quic_u62_add_fits_iff_val, quic_u62_le_2p60_iff_val, quic_u62_valid_iff, varint_hi_lo_valid, u62Val,
          alien_fdiv_pos_eq, alien_fmod_pos_eq])

/-- Independent RFC 9000 Sec. 19.8 STREAM (`0x08..0x0F`) frame body spec. -/
def QuicValidStreamFrame (buf : List Int) (pos end_v flags : Int) (strict : Bool) (nx : Int) : Prop :=
  let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
  let has_off := decide (flags >= 4)
  let has_len := decide ((flags / 2) % 2 = 1)
  let p2 := if has_off = true then quic_checked_scan_varint_next_typed buf p1 end_v strict else p1
  let ohi := if has_off = true then quic_checked_varint_hi_typed buf p1 else 0
  let olo := if has_off = true then quic_checked_varint_lo_typed buf p1 else 0
  0 <= p1 /\ 0 <= p2 /\
  if has_len = true then
    let p3 := quic_checked_scan_varint_next_typed buf p2 end_v strict
    let lhi := quic_checked_varint_hi_typed buf p2
    let llo := quic_checked_varint_lo_typed buf p2
    0 <= p3 /\ u62Val ohi olo + u62Val lhi llo <= 4611686018427387903 /\
    lhi = 0 /\ 0 <= llo /\ llo <= end_v - p3 /\ nx = p3 + llo
  else
    u62Val ohi olo + (end_v - p2) <= 4611686018427387903 /\ nx = end_v

private theorem scan_stream_frame_sound (buf : List Int) (pos end_v flags : Int) (strict : Bool) (hok : 0 <=
    quic_checked_scan_stream_frame_typed buf pos end_v strict flags) :
    let nx := quic_checked_scan_stream_frame_typed buf pos end_v strict flags; QuicValidStreamFrame buf pos end_v flags
    strict nx /\ pos < nx /\ nx <= end_v := by
  dsimp only; simp only [QuicValidStreamFrame]; (grind (splits := 30) [quic_checked_scan_ack_frame_typed,
      quic_checked_scan_crypto_frame_typed, quic_checked_scan_stream_frame_typed, quic_checked_scan_new_cid_frame_typed,
          quic_checked_scan_max_streams_frame_typed, quic_checked_scan_new_token_frame_typed,
          quic_checked_scan_close_frame_typed, quic_checked_u62_fits_rem_p_typed, quic_u62_le_iff_val, scan_next_disj,
          quic_u62_add_fits_iff_val, quic_u62_le_2p60_iff_val, quic_u62_valid_iff, varint_hi_lo_valid, u62Val,
          alien_fdiv_pos_eq, alien_fmod_pos_eq])

/-- Independent RFC 9000 Sec. 19.11 / Sec. 19.14 MAX_STREAMS & STREAMS_BLOCKED (`<= 2^60`) body spec. -/
def QuicValidMaxStreamsFrame (buf : List Int) (pos end_v : Int) (strict : Bool) (nx : Int) : Prop :=
  let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
  0 <= p1 /\ u62Val (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) <=
    1152921504606846976 /\ nx = p1

private theorem scan_max_streams_frame_sound (buf : List Int) (pos end_v : Int) (strict : Bool) (hok : 0 <=
    quic_checked_scan_max_streams_frame_typed buf pos end_v strict) :
    let nx := quic_checked_scan_max_streams_frame_typed buf pos end_v strict; QuicValidMaxStreamsFrame buf pos end_v
    strict nx /\ pos < nx /\ nx <= end_v := by
  dsimp only; simp only [QuicValidMaxStreamsFrame]; (grind [quic_checked_scan_ack_frame_typed,
      quic_checked_scan_crypto_frame_typed, quic_checked_scan_stream_frame_typed, quic_checked_scan_new_cid_frame_typed,
          quic_checked_scan_max_streams_frame_typed, quic_checked_scan_new_token_frame_typed,
          quic_checked_scan_close_frame_typed, quic_checked_u62_fits_rem_p_typed, quic_u62_le_iff_val, scan_next_disj,
          quic_u62_add_fits_iff_val, quic_u62_le_2p60_iff_val, quic_u62_valid_iff, varint_hi_lo_valid, u62Val,
          alien_fdiv_pos_eq, alien_fmod_pos_eq])

/-- Independent RFC 9000 Sec. 19.15 NEW_CONNECTION_ID (`0x18`) frame body spec. -/
def QuicValidNewCidFrame (buf : List Int) (pos end_v : Int) (strict : Bool) (nx : Int) : Prop :=
  let p1 := quic_checked_scan_varint_next_typed buf pos end_v strict
  let p2 := quic_checked_scan_varint_next_typed buf p1 end_v strict
  let clen := quic_checked_get_u8_typed buf p2
  0 <= p1 /\ 0 <= p2 /\ p2 < end_v /\
  u62Val (quic_checked_varint_hi_typed buf p1) (quic_checked_varint_lo_typed buf p1) <=
    u62Val (quic_checked_varint_hi_typed buf pos) (quic_checked_varint_lo_typed buf pos) /\
  1 <= clen /\ clen <= 20 /\ clen + 16 <= end_v - (p2 + 1) /\ nx = p2 + 1 + (clen + 16)

private theorem scan_new_cid_frame_sound (buf : List Int) (pos end_v : Int) (strict : Bool) (hok : 0 <=
    quic_checked_scan_new_cid_frame_typed buf pos end_v strict) :
    let nx := quic_checked_scan_new_cid_frame_typed buf pos end_v strict; QuicValidNewCidFrame buf pos end_v strict nx
    /\ pos < nx /\ nx <= end_v := by
  dsimp only; simp only [QuicValidNewCidFrame]; (grind (splits := 30) [quic_checked_scan_ack_frame_typed,
      quic_checked_scan_crypto_frame_typed, quic_checked_scan_stream_frame_typed, quic_checked_scan_new_cid_frame_typed,
          quic_checked_scan_max_streams_frame_typed, quic_checked_scan_new_token_frame_typed,
          quic_checked_scan_close_frame_typed, quic_checked_u62_fits_rem_p_typed, quic_u62_le_iff_val, scan_next_disj,
          quic_u62_add_fits_iff_val, quic_u62_le_2p60_iff_val, quic_u62_valid_iff, varint_hi_lo_valid, u62Val,
          alien_fdiv_pos_eq, alien_fmod_pos_eq])

/-- Complete independent inductive RFC 9000 Sec. 19 frame grammar (`0x00..0x1E`, unconditional minimal Frame Type). -/
inductive QuicValidFrame (buf : List Int) (end_v : Int) (strict check_utf8 : Bool) (pos nx : Int) : Prop where
  | padding_ping_done {p0 ft : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 -> 0 <= p0 ->
      quic_checked_varint_hi_typed buf pos = 0 ->
      quic_checked_varint_lo_typed buf pos = ft ->
      (ft = 0 \/ ft = 1 \/ ft = 30) -> nx = p0 ->
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | ack {p0 : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 -> 0 <= p0 ->
      quic_checked_varint_hi_typed buf pos = 0 -> quic_checked_varint_lo_typed buf pos = 2 ->
      QuicValidAckFrame buf p0 end_v strict false nx ->
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | ack_ecn {p0 : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 -> 0 <= p0 ->
      quic_checked_varint_hi_typed buf pos = 0 -> quic_checked_varint_lo_typed buf pos = 3 ->
      QuicValidAckFrame buf p0 end_v strict true nx ->
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | reset_stream {p0 : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 -> 0 <= p0 ->
      quic_checked_varint_hi_typed buf pos = 0 -> quic_checked_varint_lo_typed buf pos = 4 ->
      QuicSkipVarints buf end_v strict p0 3 nx ->
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | stop_sending {p0 : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 -> 0 <= p0 ->
      quic_checked_varint_hi_typed buf pos = 0 -> quic_checked_varint_lo_typed buf pos = 5 ->
      QuicSkipVarints buf end_v strict p0 2 nx ->
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | crypto {p0 : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 -> 0 <= p0 ->
      quic_checked_varint_hi_typed buf pos = 0 -> quic_checked_varint_lo_typed buf pos = 6 ->
      QuicValidCryptoFrame buf p0 end_v strict nx ->
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | new_token {p0 : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 -> 0 <= p0 ->
      quic_checked_varint_hi_typed buf pos = 0 -> quic_checked_varint_lo_typed buf pos = 7 ->
      QuicValidNewTokenFrame buf p0 end_v strict nx ->
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | stream {p0 ft : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 -> 0 <= p0 ->
      quic_checked_varint_hi_typed buf pos = 0 -> quic_checked_varint_lo_typed buf pos = ft ->
      8 <= ft -> ft <= 15 ->
      QuicValidStreamFrame buf p0 end_v (ft - 8) strict nx ->
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | one_varint {p0 ft : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 -> 0 <= p0 ->
      quic_checked_varint_hi_typed buf pos = 0 -> quic_checked_varint_lo_typed buf pos = ft ->
      (ft = 16 \/ ft = 20 \/ ft = 25) ->
      QuicSkipVarints buf end_v strict p0 1 nx ->
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | two_varints {p0 ft : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 -> 0 <= p0 ->
      quic_checked_varint_hi_typed buf pos = 0 -> quic_checked_varint_lo_typed buf pos = ft ->
      (ft = 17 \/ ft = 21) ->
      QuicSkipVarints buf end_v strict p0 2 nx ->
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | max_streams {p0 ft : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 -> 0 <= p0 ->
      quic_checked_varint_hi_typed buf pos = 0 -> quic_checked_varint_lo_typed buf pos = ft ->
      (ft = 18 \/ ft = 19 \/ ft = 22 \/ ft = 23) ->
      QuicValidMaxStreamsFrame buf p0 end_v strict nx ->
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | new_cid {p0 : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 -> 0 <= p0 ->
      quic_checked_varint_hi_typed buf pos = 0 -> quic_checked_varint_lo_typed buf pos = 24 ->
      QuicValidNewCidFrame buf p0 end_v strict nx ->
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | path_chal_resp {p0 ft : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 -> 0 <= p0 ->
      quic_checked_varint_hi_typed buf pos = 0 -> quic_checked_varint_lo_typed buf pos = ft ->
      (ft = 26 \/ ft = 27) -> 8 <= end_v - p0 -> nx = p0 + 8 ->
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | close_transport {p0 : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 -> 0 <= p0 ->
      quic_checked_varint_hi_typed buf pos = 0 -> quic_checked_varint_lo_typed buf pos = 28 ->
      QuicValidCloseFrame buf p0 end_v strict true check_utf8 nx ->
      QuicValidFrame buf end_v strict check_utf8 pos nx
  | close_app {p0 : Int} :
      quic_checked_scan_varint_next_typed buf pos end_v true = p0 -> 0 <= p0 ->
      quic_checked_varint_hi_typed buf pos = 0 -> quic_checked_varint_lo_typed buf pos = 29 ->
      QuicValidCloseFrame buf p0 end_v strict false check_utf8 nx ->
      QuicValidFrame buf end_v strict check_utf8 pos nx

/-- RFC 9000 Sec. 12.4 / Sec. 16: `quic-scan-frame` rejects non-minimal Frame Type varints even when `strict = false`.
    -/
theorem quic_scan_frame_rejects_nonminimal_type (buf : List Int) (pos end_v : Int) (strict check_utf8 : Bool) (hpos : 0
    <= pos) (hend : end_v <= aU8VecLenTyped buf) (hlt : pos < end_v) (hnm : ((quic_checked_get_u8_typed buf pos / 64 = 1
    /\ 2 <= end_v - pos /\ quic_checked_varint_lo_typed buf pos < 64) \/ (quic_checked_get_u8_typed buf pos / 64 = 2 /\
    4 <= end_v - pos /\ quic_checked_varint_lo_typed buf pos < 16384) \/ (quic_checked_get_u8_typed buf pos / 64 = 3 /\
    8 <= end_v - pos /\ quic_checked_varint_hi_typed buf pos = 0 /\ quic_checked_varint_lo_typed buf pos < 1073741824)))
    : quic_checked_quic_scan_frame_typed buf pos end_v strict check_utf8 = -3 := by
  have hsv := quic_scan_varint_strict_rejects_nonminimal buf pos end_v hpos hend hlt hnm
  have hp0 : quic_checked_scan_varint_next_typed buf pos end_v true = -3 := by
    grind [quic_checked_quic_scan_varint_typed]
  unfold quic_checked_quic_scan_frame_typed; simp only [hp0, show (-3 : Int) < 0 by decide, reduceDIte]

/-- End-to-end single-frame soundness: every accepted `quic-scan-frame` satisfies `QuicValidFrame` across `0x00..0x1E`.
    -/
theorem quic_scan_frame_sound (buf : List Int) (pos end_v : Int) (strict check_utf8 : Bool) (hok : 0 <=
    quic_checked_quic_scan_frame_typed buf pos end_v strict check_utf8) :
    let nx := quic_checked_quic_scan_frame_typed buf pos end_v strict check_utf8; QuicValidFrame buf end_v strict
    check_utf8 pos nx /\ pos < nx /\ nx <= end_v := by
  dsimp only; generalize hnx : quic_checked_quic_scan_frame_typed buf pos end_v strict check_utf8 = nx at hok |-
  unfold quic_checked_quic_scan_frame_typed at hnx; simp only at hnx
  have d0 := scan_next_disj buf pos end_v true
  generalize hp0 : quic_checked_scan_varint_next_typed buf pos end_v true = p0 at hnx d0
  generalize hft : quic_checked_varint_lo_typed buf pos = ft at hnx
  generalize hhi : quic_checked_varint_hi_typed buf pos = fhi at hnx
  simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not] at hnx
  by_cases h0 : p0 < 0; . simp only [h0, reduceDIte] at hnx; omega
  by_cases h1 : fhi = 0
  case neg => simp only [h0, h1, reduceDIte, not_false_eq_true] at hnx; omega
  simp only [h0, h1, reduceDIte, not_true_eq_false] at hnx
  by_cases h : (ft = 0 \/ ft = 1) \/ ft = 30
  . simp only [h, and_self, reduceDIte] at hnx; subst hnx; exact And.intro (.padding_ping_done hp0 (by omega) (by omega)
        hft (by omega) rfl) (And.intro (by omega) (by omega))
  simp only [h, and_self, reduceDIte] at hnx
  by_cases h : ft = 2
  . simp only [h, and_self,
        reduceDIte] at hnx; subst hnx; have hs := quic_scan_ack_frame_sound buf p0 end_v strict false hok
    exact And.intro (.ack hp0 (by omega) (by omega) (by omega) hs.1) (And.intro (by omega) hs.2.2)
  simp only [h, and_self, reduceDIte] at hnx
  by_cases h : ft = 3
  . simp only [h, and_self,
        reduceDIte] at hnx; subst hnx; have hs := quic_scan_ack_frame_sound buf p0 end_v strict true hok
    exact And.intro (.ack_ecn hp0 (by omega) (by omega) (by omega) hs.1) (And.intro (by omega) hs.2.2)
  simp only [h, and_self, reduceDIte] at hnx
  by_cases h : ft = 4
  . simp only [h, and_self, reduceDIte] at hnx; have hs := skipk_sound 3 hnx hok (by decide)
    exact And.intro (.reset_stream hp0 (by omega) (by omega) (by omega) hs.1) (And.intro (by omega) hs.2.2)
  simp only [h, and_self, reduceDIte] at hnx
  by_cases h : ft = 5
  . simp only [h, and_self, reduceDIte] at hnx; have hs := skipk_sound 2 hnx hok (by decide)
    exact And.intro (.stop_sending hp0 (by omega) (by omega) (by omega) hs.1) (And.intro (by omega) hs.2.2)
  simp only [h, and_self, reduceDIte] at hnx
  by_cases h : ft = 6
  . simp only [h, and_self, reduceDIte] at hnx; subst hnx; have hs := scan_crypto_frame_sound buf p0 end_v strict hok
    exact And.intro (.crypto hp0 (by omega) (by omega) (by omega) hs.1) (And.intro (by omega) hs.2.2)
  simp only [h, and_self, reduceDIte] at hnx
  by_cases h : ft = 7
  . simp only [h, and_self, reduceDIte] at hnx; subst hnx; have hs := scan_new_token_frame_sound buf p0 end_v strict hok
    exact And.intro (.new_token hp0 (by omega) (by omega) (by omega) hs.1) (And.intro (by omega) hs.2.2)
  simp only [h, and_self, reduceDIte] at hnx
  by_cases h : ft >= 8 /\ ft <= 15
  . simp only [h, and_self, reduceDIte] at hnx; subst hnx; have hs := scan_stream_frame_sound buf p0 end_v (ft -
        8) strict hok
    exact And.intro (.stream hp0 (by omega) (by omega) hft (by omega) (by omega) hs.1) (And.intro (by omega) hs.2.2)
  simp only [h, and_self, reduceDIte] at hnx
  by_cases h : (ft = 16 \/ ft = 20) \/ ft = 25
  . simp only [h, and_self, reduceDIte] at hnx; have hs := skipk_sound 1 hnx hok (by decide)
    exact And.intro (.one_varint hp0 (by omega) (by omega) hft (by omega) hs.1) (And.intro (by omega) hs.2.2)
  simp only [h, and_self, reduceDIte] at hnx
  by_cases h : ft = 17 \/ ft = 21
  . simp only [h, and_self, reduceDIte] at hnx; have hs := skipk_sound 2 hnx hok (by decide)
    exact And.intro (.two_varints hp0 (by omega) (by omega) hft (by omega) hs.1) (And.intro (by omega) hs.2.2)
  simp only [h, and_self, reduceDIte] at hnx
  by_cases h : ((ft = 18 \/ ft = 19) \/ ft = 22) \/ ft = 23
  . simp only [h, and_self,
        reduceDIte] at hnx; subst hnx; have hs := scan_max_streams_frame_sound buf p0 end_v strict hok
    exact And.intro (.max_streams hp0 (by omega) (by omega) hft (by omega) hs.1) (And.intro (by omega) hs.2.2)
  simp only [h, and_self, reduceDIte] at hnx
  by_cases h : ft = 24
  . simp only [h, and_self, reduceDIte] at hnx; subst hnx; have hs := scan_new_cid_frame_sound buf p0 end_v strict hok
    exact And.intro (.new_cid hp0 (by omega) (by omega) (by omega) hs.1) (And.intro (by omega) hs.2.2)
  simp only [h, and_self, reduceDIte] at hnx
  by_cases h : ft = 26 \/ ft = 27
  . simp only [h, and_self, reduceDIte] at hnx; split at hnx; . omega
    subst hnx; exact And.intro (.path_chal_resp hp0 (by omega) (by omega) hft (by omega) (by omega) rfl)
      (And.intro (by omega) (by omega))
  simp only [h, and_self, reduceDIte] at hnx
  by_cases h : ft = 28
  . simp only [h, and_self, reduceDIte] at hnx; subst hnx; have hs := (quic_scan_close_frame_exact buf p0 end_v strict
        true check_utf8).1 hok
    exact And.intro (.close_transport hp0 (by omega) (by omega) (by omega) hs.1) (And.intro (by omega) hs.2.2)
  simp only [h, and_self, reduceDIte] at hnx
  by_cases h : ft = 29
  . simp only [h, and_self, reduceDIte] at hnx; subst hnx; have hs := (quic_scan_close_frame_exact buf p0 end_v strict
        false check_utf8).1 hok
    exact And.intro (.close_app hp0 (by omega) (by omega) (by omega) hs.1) (And.intro (by omega) hs.2.2)
  simp only [h, and_self, reduceDIte] at hnx
  omega

/-- Independent inductive decrypted RFC 9000 frame-stream specification partitioning `[pos, end_v)`. -/
inductive QuicValidFrameStream (buf : List Int) (end_v : Int) (strict check_utf8 : Bool) :
    Int -> Nat -> Prop where
  | done : QuicValidFrameStream buf end_v strict check_utf8 end_v 0
  | cons {pos nx : Int} {k : Nat} :
      QuicValidFrame buf end_v strict check_utf8 pos nx ->
      pos < nx -> nx <= end_v ->
      QuicValidFrameStream buf end_v strict check_utf8 nx k ->
      QuicValidFrameStream buf end_v strict check_utf8 pos (k + 1)

private theorem frames_loop_stream_sound (m : Nat) : forall (buf : List Int) (pos end_v : Int) (strict check_utf8 :
    Bool) (hrem : (m : Int) >= 0), 0 <= quic_checked_frames_loop_typed buf pos end_v strict check_utf8 (m : Int) hrem ->
    exists k, k <= m /\ QuicValidFrameStream buf end_v strict check_utf8 pos k /\ (pos < end_v -> 1 <= k) := by
  induction m with
  | zero =>
    intro buf pos end_v strict check_utf8 hrem hok; rw [quic_checked_frames_loop_typed] at hok
    by_cases heq : pos = end_v
    . subst heq; exact Exists.intro 0 (And.intro (by omega) (And.intro .done (fun h => by omega)))
    . simp only [heq, show ((0 : Nat) : Int) <= 0 by omega, reduceDIte] at hok; omega
  | succ m ih =>
    intro buf pos end_v strict check_utf8 hrem hok
    by_cases heq : pos = end_v
    . subst heq; exact Exists.intro 0 (And.intro (by omega) (And.intro .done (fun h => by omega)))
    rw [quic_checked_frames_loop_typed] at hok
    simp only [heq, show Not (((m + 1 : Nat) : Int) <= 0) by omega,
      show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega, reduceDIte] at hok
    split at hok; . omega
    split at hok; . omega
    have hf := quic_scan_frame_sound buf pos end_v strict check_utf8 (by omega)
    cases ih buf _ end_v strict check_utf8 (by omega) hok with
    | intro k hk => exact Exists.intro (k + 1) (And.intro (by omega) (And.intro (.cons hf.1 hf.2.1 hf.2.2 hk.2.1)
        (fun _ => by omega)))

private theorem vf_guard (buf : List Int) (off n mf : Int) (hc : Not ((if _h : off < 0 then true else if _h : n < 0 then
    true else if _h : (!quic_checked_check_span_typed (aU8VecLenTyped buf) off n) = true then true else if _h : mf < 1
    then true else decide (mf > 1048576)) = true)) : 0 <= off /\ 0 <= n /\ off + n <= aU8VecLenTyped buf /\ 1 <= mf /\
    mf <= 1048576 := by
  have := alien_u8Len_nonneg buf; have hs := check_span_iff (aU8VecLenTyped buf) off n; revert hc; repeat' split
  all_goals simp only [Bool.not_eq_true', Bool.not_eq_false, decide_eq_true_eq, hs, not_true_eq_false,
    Bool.false_eq_true, not_false_eq_true, true_implies, false_implies] at * <;> omega

private theorem vf_sound (buf : List Int) (off n mf : Int) (req_ne strict utf8 : Bool) (hok : 0 <=
    quic_checked_quic_validate_frames_typed buf off n mf req_ne strict utf8) : 0 <= off /\ 0 <= n /\ off + n <=
    aU8VecLenTyped buf /\ 1 <= mf /\ mf <= 1048576 /\ (req_ne = true -> 0 < n) /\ exists k, k <= mf.toNat /\
    QuicValidFrameStream buf (off + n) strict utf8 off k /\ (0 < n -> 1 <= k) := by
  unfold quic_checked_quic_validate_frames_typed at hok
  by_cases hc : (if _h : off < 0 then true else if _h : n < 0 then true else if _h : (!quic_checked_check_span_typed
    (aU8VecLenTyped buf) off n) = true then true else if _h : mf < 1 then true else decide (mf > 1048576)) = true
  . simp only [hc, reduceDIte] at hok; omega
  simp only [hc, Bool.false_eq_true, reduceDIte] at hok; have hg := vf_guard buf off n mf hc
  split at hok
  . rename_i hn0; subst hn0; split at hok; . omega
    rename_i hr; simp only [Bool.not_eq_true] at hr
    refine And.intro hg.1 (And.intro hg.2.1 (And.intro hg.2.2.1 (And.intro hg.2.2.2.1 (And.intro hg.2.2.2.2
      (And.intro (fun h => by simp_all) (Exists.intro 0 (And.intro (by omega) (And.intro ?_ (fun h => by omega)))))))))
    rw [Int.add_zero]; exact .done
  . rename_i hn0
    have hs := frames_loop_stream_sound mf.toNat buf off (off + n) strict utf8 (by omega)
      (by simpa [show (mf.toNat : Int) = mf by omega] using hok)
    cases hs with
    | intro k hk => exact And.intro hg.1 (And.intro hg.2.1 (And.intro hg.2.2.1 (And.intro hg.2.2.2.1
        (And.intro hg.2.2.2.2 (And.intro (fun _ => by omega) (Exists.intro k (And.intro hk.1 (And.intro hk.2.1
        (fun h => hk.2.2 (by omega))))))))))

/-- End-to-end inductive frame-stream soundness for `quic-validate-frames` and `quic-valid?`. -/
theorem quic_validate_frames_stream_sound (buf : List Int) (off n max_frames : Int) (req_ne strict utf8 : Bool) : (0 <=
    quic_checked_quic_validate_frames_typed buf off n max_frames req_ne strict utf8 -> 0 <= off /\ 0 <= n /\ off + n <=
    aU8VecLenTyped buf /\ 1 <= max_frames /\ max_frames <= 1048576 /\ (req_ne = true -> 0 < n) /\ exists k, k <=
    max_frames.toNat /\ QuicValidFrameStream buf (off + n) strict utf8 off k) /\ (quic_checked_quic_valid_p_typed buf
    off n max_frames = true -> 0 <= off /\ 0 < n /\ off + n <= aU8VecLenTyped buf /\ 1 <= max_frames /\ max_frames <=
    1048576 /\ exists k, 1 <= k /\ k <= max_frames.toNat /\ QuicValidFrameStream buf (off + n) false true off k) := by
  constructor
  . intro hok; have h := vf_sound _ _ _ _ _ _ _ hok; cases h.2.2.2.2.2.2 with
    | intro k hk => exact And.intro h.1 (And.intro h.2.1 (And.intro h.2.2.1 (And.intro h.2.2.2.1
        (And.intro h.2.2.2.2.1 (And.intro h.2.2.2.2.2.1 (Exists.intro k (And.intro hk.1 hk.2.1)))))))
  . intro hok; unfold quic_checked_quic_valid_p_typed at hok
    by_cases hpre : (if _h : off < 0 then true else if _h : n <= 0 then true else
      !(quic_checked_check_span_typed (aU8VecLenTyped buf) off n)) = true
    . simp only [hpre, reduceDIte] at hok; cases hok
    simp only [hpre, Bool.false_eq_true, reduceDIte, Bool.and_eq_true, decide_eq_true_eq] at hok; have hn : 0 < n := by
      revert hpre; repeat' split
      all_goals (try simp only [not_true_eq_false, false_implies, Bool.false_eq_true]) <;> omega
    have h := vf_sound _ _ _ _ _ _ _ hok.1; cases h.2.2.2.2.2.2 with
    | intro k hk => exact And.intro h.1 (And.intro hn (And.intro h.2.2.1 (And.intro h.2.2.2.1
        (And.intro h.2.2.2.2.1 (Exists.intro k (And.intro (hk.2.2 hn) (And.intro hk.1 hk.2.1)))))))

theorem quic_scan_frame_rejects_unknown (buf : List Int) (pos end_v : Int) (strict check_utf8 : Bool) (hp0 : 0 <=
    quic_checked_scan_varint_next_typed buf pos end_v true) (hunk : Ne (quic_checked_varint_hi_typed buf pos) 0 \/
    quic_checked_varint_lo_typed buf pos > 30) : quic_checked_quic_scan_frame_typed buf pos end_v strict check_utf8 =
    -13 := by
  have hv := (quic_u62_valid_iff _ _).mp (varint_hi_lo_valid buf pos)
  unfold quic_checked_quic_scan_frame_typed; simp only
  generalize quic_checked_scan_varint_next_typed buf pos end_v true = p0 at hp0 |-
  generalize quic_checked_varint_lo_typed buf pos = ft at hunk hv |-
  generalize quic_checked_varint_hi_typed buf pos = fhi at hunk hv |-
  simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not]
  rcases hunk with h | h <;> simp (disch := omega) only [dite_eq_left, dite_eq_right, dite_eq_ite, ite_self]

private theorem frames_loop_exact_end (buf : List Int) (pos end_v : Int) (strict check_utf8 : Bool) (rem : Int) (hrem :
    0 <= rem) (hok : 0 <= quic_checked_frames_loop_typed buf pos end_v strict check_utf8 rem hrem) :
    quic_checked_frames_loop_typed buf pos end_v strict check_utf8 rem hrem = end_v := by
  induction hn : rem.toNat generalizing pos rem with
  | zero => unfold quic_checked_frames_loop_typed at hok |-; split <;> simp_all <;> omega
  | succ k ih =>
    unfold quic_checked_frames_loop_typed at hok |-
    by_cases heq : pos = end_v; . simp only [heq, reduceDIte]
    simp only [heq, show Not (rem <= 0) by omega, reduceDIte] at hok |-
    split at hok; . omega
    split at hok; . omega
    rename_i h1 h2; simp only [h1, h2, reduceDIte]; exact ih _ (rem - 1) (by omega) hok (by omega)

theorem quic_validate_frames_exact_and_fail_closed (buf : List Int) (off n max_frames : Int) (req_ne strict utf8 : Bool)
    : ((off < 0 \/ n < 0 \/ quic_checked_check_span_typed (aU8VecLenTyped buf) off n = false \/ max_frames < 1 \/
    max_frames > 1048576) -> quic_checked_quic_validate_frames_typed buf off n max_frames req_ne strict utf8 = -1) /\ (0
    <= off /\ n = 0 /\ off <= aU8VecLenTyped buf /\ 1 <= max_frames /\ max_frames <= 1048576 /\ req_ne = true ->
    quic_checked_quic_validate_frames_typed buf off n max_frames req_ne strict utf8 = -14) /\ (0 <=
    quic_checked_quic_validate_frames_typed buf off n max_frames req_ne strict utf8 ->
    quic_checked_quic_validate_frames_typed buf off n max_frames req_ne strict utf8 = off + n) /\ ((off < 0 \/ n <= 0 \/
    quic_checked_check_span_typed (aU8VecLenTyped buf) off n = false \/ max_frames < 1 \/ max_frames > 1048576) ->
    quic_checked_quic_valid_p_typed buf off n max_frames = false) := by
  have hs := check_span_iff (aU8VecLenTyped buf) off n; have := alien_u8Len_nonneg buf
  refine And.intro (fun h => ?_) (And.intro (fun h => ?_) (And.intro (fun hok => ?_) (fun h => ?_)))
  . grind (splits := 20) [quic_checked_quic_validate_frames_typed]
  . grind (splits := 20) [quic_checked_quic_validate_frames_typed]
  . generalize hv : quic_checked_quic_validate_frames_typed buf off n max_frames req_ne strict utf8 = v at hok |-
    unfold quic_checked_quic_validate_frames_typed at hv
    by_cases hc : (if _h : off < 0 then true else if _h : n < 0 then true else
        if _h : (!quic_checked_check_span_typed (aU8VecLenTyped buf) off n) = true then true else
        if _h : max_frames < 1 then true else decide (max_frames > 1048576)) = true
    . simp only [hc, reduceDIte] at hv; omega
    simp only [hc, Bool.false_eq_true, reduceDIte] at hv; have hg := vf_guard buf off n max_frames hc; split at hv
    . split at hv <;> omega
    . rw [<- hv]; exact frames_loop_exact_end buf off (off + n) strict utf8 _ _ (by rw [hv]; exact hok)
  . grind (splits := 20) [quic_checked_quic_valid_p_typed, quic_checked_quic_validate_frames_typed]

/-! ## Section 5: Checked Result Encoders & Frame Roundtrips -/

theorem quic_encode_varint_u62_checked_roundtrip (hi lo : Int) : (quic_checked_quic_u62_valid_p_typed hi lo = false ->
    exists msg, quic_checked_quic_encode_varint_u62_checked_typed hi lo = ResultResult.result_err msg) /\
    (quic_checked_quic_u62_valid_p_typed hi lo = true -> exists enc, quic_checked_quic_encode_varint_u62_checked_typed
    hi lo = ResultResult.result_ok enc /\ aU8VecLenTyped enc = quic_checked_quic_varint_size_u62_typed hi lo /\
    quic_checked_quic_scan_varint_typed enc 0 (aU8VecLenTyped enc) true =
    QuicCheckedQuicvarintres.quic_checked_quicvarintres hi lo (aU8VecLenTyped enc) 0) := by
  have hcl := quic_varint_size_u62_classification hi lo; constructor
  . intro hinv; have hsz0 : quic_checked_quic_varint_size_u62_typed hi lo = 0 := hcl.1.mpr hinv
    unfold quic_checked_quic_encode_varint_u62_checked_typed
    simp only [hsz0, show (0 : Int) < 1 by omega, decide_true, Bool.true_or, reduceDIte]; exact (.intro _ rfl)
  . intro hv; have hsz_rng : 1 <= quic_checked_quic_varint_size_u62_typed hi lo /\
                   quic_checked_quic_varint_size_u62_typed hi lo <= 8 := by
      unfold quic_checked_quic_varint_size_u62_typed; simp only [hv, Bool.not_true, Bool.false_eq_true, reduceDIte]
      repeat (split <;> try omega)
    let sz := quic_checked_quic_varint_size_u62_typed hi lo
    let enc := quic_checked_quic_encode_varint_u62_typed (aU8VecMakeTyped sz 0) 0 hi lo
    have hbad : (decide (sz < 1) || decide (sz > 8)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hrt := quic_varint_encode_scan_roundtrip (aU8VecMakeTyped sz 0) 0 sz hi lo true
      hv (by omega) (by omega) (by rw [alien_u8Len_make sz 0 (by omega)]; omega)
    refine (.intro enc (.intro ?_ (.intro ?_ ?_)))
    . unfold quic_checked_quic_encode_varint_u62_checked_typed; dsimp only [sz] at hbad
      simp only [hbad, Bool.false_eq_true, reduceDIte]; rfl
    . rw [hrt.1, alien_u8Len_make sz 0 (by omega)]
    . rw [hrt.1, alien_u8Len_make sz 0 (by omega)]; have h2 := hrt.2; simp only [Int.zero_add] at h2; exact h2

theorem quic_encode_crypto_hdr_checked_roundtrip (ohi olo lhi llo : Int) : (quic_checked_quic_u62_add_fits_p_typed ohi
    olo lhi llo = false -> exists msg, quic_checked_quic_encode_crypto_hdr_checked_typed ohi olo lhi llo =
    ResultResult.result_err msg) /\ (quic_checked_quic_u62_add_fits_p_typed ohi olo lhi llo = true -> exists enc,
    quic_checked_quic_encode_crypto_hdr_checked_typed ohi olo lhi llo = ResultResult.result_ok enc /\ aU8VecLenTyped enc
    = quic_checked_quic_crypto_hdr_size_typed ohi olo lhi llo /\ quic_checked_get_u8_typed enc 0 = 6 /\
    quic_checked_quic_scan_varint_typed enc 1 (aU8VecLenTyped enc) true =
    QuicCheckedQuicvarintres.quic_checked_quicvarintres ohi olo (1 + quic_checked_quic_varint_size_u62_typed ohi olo) 0
    /\ quic_checked_quic_scan_varint_typed enc (1 + quic_checked_quic_varint_size_u62_typed ohi olo) (aU8VecLenTyped
    enc) true = QuicCheckedQuicvarintres.quic_checked_quicvarintres lhi llo (aU8VecLenTyped enc) 0) := by
  constructor
  . intro hnf
    have hsz0 : quic_checked_quic_crypto_hdr_size_typed ohi olo lhi llo = 0 := by
      unfold quic_checked_quic_crypto_hdr_size_typed; simp only [hnf, Bool.not_false, reduceDIte]
    unfold quic_checked_quic_encode_crypto_hdr_checked_typed
    simp only [hsz0, show (0 : Int) < 3 by omega, decide_true, Bool.true_or, reduceDIte]
    exact (.intro _ rfl)
  . intro hfit
    have (.intro hov (.intro hlv _)) := (quic_u62_add_fits_iff_val ohi olo lhi llo).mp hfit
    have hosz_rng : 1 <= quic_checked_quic_varint_size_u62_typed ohi olo /\
                    quic_checked_quic_varint_size_u62_typed ohi olo <= 8 := by
      unfold quic_checked_quic_varint_size_u62_typed
      simp only [hov, Bool.not_true, Bool.false_eq_true, reduceDIte]; repeat (split <;> try omega)
    have hlsz_rng : 1 <= quic_checked_quic_varint_size_u62_typed lhi llo /\
                    quic_checked_quic_varint_size_u62_typed lhi llo <= 8 := by
      unfold quic_checked_quic_varint_size_u62_typed
      simp only [hlv, Bool.not_true, Bool.false_eq_true, reduceDIte]; repeat (split <;> try omega)
    have hsz_eq : quic_checked_quic_crypto_hdr_size_typed ohi olo lhi llo =
        1 + (quic_checked_quic_varint_size_u62_typed ohi olo + quic_checked_quic_varint_size_u62_typed lhi llo) := by
      unfold quic_checked_quic_crypto_hdr_size_typed
      simp only [hfit, Bool.not_true, Bool.false_eq_true, reduceDIte]
    let sz := quic_checked_quic_crypto_hdr_size_typed ohi olo lhi llo
    let osz := quic_checked_quic_varint_size_u62_typed ohi olo
    let lsz := quic_checked_quic_varint_size_u62_typed lhi llo
    let o0 := quic_checked_put_u8_typed (aU8VecMakeTyped sz 0) 0 6
    let o1 := quic_checked_quic_encode_varint_u62_typed o0 1 ohi olo
    let enc := quic_checked_quic_encode_varint_u62_typed o1 (1 + osz) lhi llo
    have ho0_len : aU8VecLenTyped o0 = sz := by rw [quic_put_len, alien_u8Len_make sz 0 (by omega)]
    have ho1_len : aU8VecLenTyped o1 = sz := by rw [quic_encode_varint_u62_len, ho0_len]
    have henc_len : aU8VecLenTyped enc = sz := by rw [quic_encode_varint_u62_len, ho1_len]
    have henc_eq : quic_checked_quic_encode_crypto_hdr_typed (aU8VecMakeTyped sz 0) 0 ohi olo lhi llo = enc := by
      unfold quic_checked_quic_encode_crypto_hdr_typed
      have hsp : quic_checked_check_span_typed (aU8VecLenTyped (aU8VecMakeTyped sz 0)) 0 sz = true := by
        rw [alien_u8Len_make sz 0 (by omega), check_span_iff]; omega
      have hsz_ne : Not (sz = 0) := by omega
      change (if _h : (if _h : sz = 0 then true else !(quic_checked_check_span_typed (aU8VecLenTyped (aU8VecMakeTyped sz
          0)) 0 sz)) = true then _ else _) = enc
      simp only [hsz_ne, hsp, Bool.not_true, Bool.false_eq_true, Int.zero_add, reduceDIte]; rfl
    have hbad : (decide (sz < 3) || decide (sz > 17)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hb0 : quic_checked_get_u8_typed enc 0 = 6 := by
      rw [quic_encode_varint_u62_ne o1 (1 + osz) lhi llo 0 (by omega) (by omega) (by rw [ho1_len]; omega) (by omega)]
      rw [quic_encode_varint_u62_ne o0 1 ohi olo 0 (by omega) (by omega) (by rw [ho0_len]; omega) (by omega)]
      exact quic_put_same (aU8VecMakeTyped sz 0) 0 6 (by omega) (by rw [alien_u8Len_make sz 0 (by omega)]; omega)
          (by omega) (by omega)
    have hrt_l := quic_varint_encode_scan_roundtrip o1 (1 + osz) sz lhi llo true
      hlv (by omega) (by omega) (by rw [ho1_len]; omega)
    have hrt_o := quic_varint_encode_scan_roundtrip o0 1 (1 + osz) ohi olo true
      hov (by omega) (by omega) (by rw [ho0_len]; omega)
    have hbytes_o : forall j, 1 <= j -> j < 1 + osz ->
        quic_checked_get_u8_typed enc j = quic_checked_get_u8_typed o1 j := fun j hj0 hj1 =>
      quic_encode_varint_u62_ne o1 (1 + osz) lhi llo j (by omega) (by omega) (by rw [ho1_len]; omega) (Or.inl hj1)
    have hnx_o1 : quic_checked_scan_varint_next_typed o1 1 (1 + osz) true = 1 + osz := by
      have h1 := hrt_o.2; unfold quic_checked_quic_scan_varint_typed at h1
      change (if _h : quic_checked_scan_varint_next_typed o1 1 (1 + osz) true < 0 then _ else _) = _ at h1
      by_cases hneg : quic_checked_scan_varint_next_typed o1 1 (1 + osz) true < 0
      . simp only [hneg, reduceDIte] at h1; injection h1 with _ _ hnext _; omega
      . simp only [hneg, reduceDIte] at h1; injection h1 with _ _ hnx
    have hnb_o1 : ((((decide ((1 : Int) < 0)) || (decide (1 + osz < 0))) || (decide (1 > 1 + osz))) ||
        (decide (1 + osz > aU8VecLenTyped o1))) = false := by
      rw [ho1_len]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hscan_o : quic_checked_quic_scan_varint_typed enc 1 sz true =
        QuicCheckedQuicvarintres.quic_checked_quicvarintres ohi olo (1 + osz) 0 := by
      have hrt_o2 := quic_varint_encode_scan_roundtrip o0 1 sz ohi olo true
        hov (by omega) (by omega) (by rw [ho0_len]; omega)
      have hhi_eq : quic_checked_varint_hi_typed enc 1 = quic_checked_varint_hi_typed o1 1 := by
        unfold quic_checked_varint_hi_typed
        rw [hbytes_o 1 (by omega) (by omega)]
        by_cases h3 : (quic_checked_get_u8_typed o1 1).fdiv 64 = 3
        . have hosz8 : osz = 8 := by
            have h1 := hnx_o1; unfold quic_checked_scan_varint_next_typed at h1
            simp only [hnb_o1, Bool.false_eq_true, show Not ((1 : Int) = 1 + osz) by omega, h3, show Not ((3 : Int) = 0)
              by omega, show Not ((3 : Int) = 1) by omega, show Not ((3 : Int) = 2) by omega, reduceDIte] at h1
            by_cases hr8 : 1 + osz - 1 < 8
            . simp only [hr8, reduceDIte] at h1; omega
            . omega
          simp only [h3, reduceDIte, hbytes_o (1 + 1) (by omega) (by omega),
                     hbytes_o (1 + 2) (by omega) (by omega), hbytes_o (1 + 3) (by omega) (by omega)]
        . simp only [h3, reduceDIte]
      have hlo_eq : quic_checked_varint_lo_typed enc 1 = quic_checked_varint_lo_typed o1 1 := by
        unfold quic_checked_varint_lo_typed
        rw [hbytes_o 1 (by omega) (by omega)]
        have h1 := hnx_o1; unfold quic_checked_scan_varint_next_typed at h1
        simp only [hnb_o1, Bool.false_eq_true, show Not ((1 : Int) = 1 + osz) by omega, reduceDIte] at h1
        by_cases ht0 : (quic_checked_get_u8_typed o1 1).fdiv 64 = 0
        . simp only [ht0, reduceDIte]
        . simp only [ht0, reduceDIte] at h1 |-
          by_cases ht1 : (quic_checked_get_u8_typed o1 1).fdiv 64 = 1
          . simp only [ht1, reduceDIte] at h1 |-
            have hge2 : 2 <= osz := by
              by_cases hlt : 1 + osz - 1 < 2
              . simp only [hlt, reduceDIte] at h1; omega
              . omega
            rw [hbytes_o (1 + 1) (by omega) (by omega)]
          . simp only [ht1, reduceDIte] at h1 |-
            by_cases ht2 : (quic_checked_get_u8_typed o1 1).fdiv 64 = 2
            . simp only [ht2, reduceDIte] at h1 |-
              have hge4 : 4 <= osz := by
                by_cases hlt : 1 + osz - 1 < 4
                . simp only [hlt, reduceDIte] at h1; omega
                . omega
              rw [hbytes_o (1 + 1) (by omega) (by omega), hbytes_o (1 + 2) (by omega) (by omega),
                  hbytes_o (1 + 3) (by omega) (by omega)]
            . simp only [ht2, reduceDIte] at h1 |-
              have hge8 : 8 <= osz := by
                by_cases hlt : 1 + osz - 1 < 8
                . simp only [hlt, reduceDIte] at h1; omega
                . omega
              unfold quic_checked_get_u32be_typed
              rw [henc_len, ho1_len, hbytes_o (1 + 4) (by omega) (by omega), hbytes_o (1 + 4 + 1) (by omega) (by omega),
                hbytes_o (1 + 4 + 2) (by omega) (by omega), hbytes_o (1 + 4 + 3) (by omega) (by omega)]
      have hnx_eq : quic_checked_scan_varint_next_typed enc 1 sz true =
          quic_checked_scan_varint_next_typed o1 1 sz true := by
        unfold quic_checked_scan_varint_next_typed
        rw [henc_len, ho1_len, hbytes_o 1 (by omega) (by omega), hhi_eq, hlo_eq]
      unfold quic_checked_quic_scan_varint_typed
      rw [hnx_eq, hhi_eq, hlo_eq]
      exact hrt_o2.2
    refine (.intro enc (.intro ?_ (.intro henc_len (.intro hb0 (.intro ?_ ?_)))))
    . unfold quic_checked_quic_encode_crypto_hdr_checked_typed
      dsimp only [sz] at hbad
      simp only [hbad, Bool.false_eq_true, reduceDIte]; rw [henc_eq]
    . rw [henc_len]; exact hscan_o
    . rw [henc_len]; have h2 := hrt_l.2
      have hsum_sz : 1 + osz + lsz = sz := by omega
      rw [hsum_sz] at h2; exact h2

theorem quic_encode_stream_hdr_checked_bounds (fin has_off has_len : Bool) (shi slo ohi olo lhi llo : Int) :
    (quic_checked_quic_stream_hdr_size_typed has_off has_len shi slo ohi olo lhi llo = 0 -> exists msg,
    quic_checked_quic_encode_stream_hdr_checked_typed fin has_off has_len shi slo ohi olo lhi llo =
    ResultResult.result_err msg) /\ (quic_checked_quic_u62_valid_p_typed shi slo = true -> (has_off = true ->
    quic_checked_quic_u62_valid_p_typed ohi olo = true) -> (has_len = true -> quic_checked_quic_u62_valid_p_typed lhi
    llo = true) -> (has_off = true -> has_len = true -> quic_checked_quic_u62_add_fits_p_typed ohi olo lhi llo = true)
    -> exists enc, quic_checked_quic_encode_stream_hdr_checked_typed fin has_off has_len shi slo ohi olo lhi llo =
    ResultResult.result_ok enc /\ aU8VecLenTyped enc = quic_checked_quic_stream_hdr_size_typed has_off has_len shi slo
    ohi olo lhi llo /\ quic_checked_get_u8_typed enc 0 = ((8 + (if has_off = true then 4 else 0)) + (if has_len = true
    then 2 else 0)) + (if fin = true then 1 else 0)) := by
  constructor
  . intro hsz0
    unfold quic_checked_quic_encode_stream_hdr_checked_typed
    simp only [hsz0, show (0 : Int) < 2 by omega, decide_true, Bool.true_or, reduceDIte]
    exact (.intro _ rfl)
  . intro hsv hov hlv hsum
    have hssz_rng : 1 <= quic_checked_quic_varint_size_u62_typed shi slo /\
                    quic_checked_quic_varint_size_u62_typed shi slo <= 8 := by
      unfold quic_checked_quic_varint_size_u62_typed
      simp only [hsv, Bool.not_true, Bool.false_eq_true, reduceDIte]; repeat (split <;> try omega)
    have hosz_rng : 0 <= (if has_off = true then quic_checked_quic_varint_size_u62_typed ohi olo else 0) /\
                    (if has_off = true then quic_checked_quic_varint_size_u62_typed ohi olo else 0) <= 8 := by
      cases has_off
      . simp only [Bool.false_eq_true, reduceIte]; omega
      . simp only [reduceIte]
        have hv := hov rfl
        unfold quic_checked_quic_varint_size_u62_typed
        simp only [hv, Bool.not_true, Bool.false_eq_true, reduceDIte]; repeat (split <;> try omega)
    have hlsz_rng : 0 <= (if has_len = true then quic_checked_quic_varint_size_u62_typed lhi llo else 0) /\
                    (if has_len = true then quic_checked_quic_varint_size_u62_typed lhi llo else 0) <= 8 := by
      cases has_len
      . simp only [Bool.false_eq_true, reduceIte]; omega
      . simp only [reduceIte]
        have hv := hlv rfl
        unfold quic_checked_quic_varint_size_u62_typed
        simp only [hv, Bool.not_true, Bool.false_eq_true, reduceDIte]; repeat (split <;> try omega)
    have hsz_eq : quic_checked_quic_stream_hdr_size_typed has_off has_len shi slo ohi olo lhi llo =
        (1 + quic_checked_quic_varint_size_u62_typed shi slo) +
        ((if has_off = true then quic_checked_quic_varint_size_u62_typed ohi olo else 0) +
         (if has_len = true then quic_checked_quic_varint_size_u62_typed lhi llo else 0)) := by
      unfold quic_checked_quic_stream_hdr_size_typed
      have ho_ok : (if _h : has_off = true then quic_checked_quic_u62_valid_p_typed ohi olo else true) = true := by
        cases has_off
        . rfl
        . exact hov rfl
      have hl_ok : (if _h : has_len = true then quic_checked_quic_u62_valid_p_typed lhi llo else true) = true := by
        cases has_len
        . rfl
        . exact hlv rfl
      have hs_ok : (if _h : (has_off && has_len) = true then quic_checked_quic_u62_add_fits_p_typed ohi olo lhi llo else
          true) = true := by
        cases has_off <;> cases has_len
        . rfl
        . rfl
        . rfl
        . exact hsum rfl rfl
      simp only [hsv, ho_ok, hl_ok, hs_ok, Bool.not_true, Bool.or_self, Bool.false_eq_true, reduceDIte]
      cases has_off <;> cases has_len <;> simp only [Bool.false_eq_true, reduceDIte, reduceIte]
    let sz : Int := quic_checked_quic_stream_hdr_size_typed has_off has_len shi slo ohi olo lhi llo
    have hsz_rng : 2 <= sz /\ sz <= 25 := by omega
    have hbad : (decide (sz < 2) || decide (sz > 25)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    let ft : Int := (((8 + (if has_off = true then 4 else 0)) + (if has_len = true then 2 else 0)) +
               (if fin = true then 1 else 0))
    let ssz : Int := quic_checked_quic_varint_size_u62_typed shi slo
    let osz : Int := if has_off = true then quic_checked_quic_varint_size_u62_typed ohi olo else 0
    let o0 := quic_checked_put_u8_typed (aU8VecMakeTyped sz 0) 0 ft
    let o1 := quic_checked_quic_encode_varint_u62_typed o0 1 shi slo
    let o2 := if has_off = true then quic_checked_quic_encode_varint_u62_typed o1 (1 + ssz) ohi olo else o1
    let enc := if has_len = true then quic_checked_quic_encode_varint_u62_typed o2 (1 + ssz + osz) lhi llo else o2
    have ho0_len : aU8VecLenTyped o0 = sz := by rw [quic_put_len, alien_u8Len_make sz 0 (by omega)]
    have ho1_len : aU8VecLenTyped o1 = sz := by rw [quic_encode_varint_u62_len, ho0_len]
    have ho2_len : aU8VecLenTyped o2 = sz := by
      change aU8VecLenTyped (if has_off = true then _ else _) = sz
      cases has_off <;> simp only [Bool.false_eq_true, reduceIte, quic_encode_varint_u62_len, ho1_len]
    have henc_len : aU8VecLenTyped enc = sz := by
      change aU8VecLenTyped (if has_len = true then _ else _) = sz
      cases has_len <;> simp only [Bool.false_eq_true, reduceIte, quic_encode_varint_u62_len, ho2_len]
    have henc_eq : quic_checked_quic_encode_stream_hdr_typed (aU8VecMakeTyped sz 0) 0
        fin has_off has_len shi slo ohi olo lhi llo = enc := by
      unfold quic_checked_quic_encode_stream_hdr_typed
      have hsp : quic_checked_check_span_typed (aU8VecLenTyped (aU8VecMakeTyped sz 0)) 0 sz = true := by
        rw [alien_u8Len_make sz 0 (by omega), check_span_iff]; omega
      have hsz_ne : Not (sz = 0) := by omega
      change (if _h : (if _h : sz = 0 then true else !(quic_checked_check_span_typed (aU8VecLenTyped (aU8VecMakeTyped sz
          0)) 0 sz)) = true then _ else _) = enc
      simp only [hsz_ne, hsp, Bool.not_true, Bool.false_eq_true, Int.zero_add, reduceDIte]
      cases fin <;> cases has_off <;> cases has_len <;>
        simp only [Bool.false_eq_true, reduceDIte, reduceIte, enc, o2, o1, o0, ft, osz, ssz]
    have hft_rng : 0 <= ft /\ ft <= 255 := by
      dsimp only [ft]; cases fin <;> cases has_off <;> cases has_len <;> simp only [Bool.false_eq_true,
          reduceIte] <;> omega
    have hb0 : quic_checked_get_u8_typed enc 0 = ft := by
      have h2 : quic_checked_get_u8_typed enc 0 = quic_checked_get_u8_typed o2 0 := by
        change quic_checked_get_u8_typed (if has_len = true then _ else _) 0 = _
        cases has_len
        . rfl
        . simp only [reduceIte]
          exact quic_encode_varint_u62_ne o2 (1 + ssz + osz) lhi llo 0 (by omega) (by omega) (by rw [ho2_len]; omega)
              (by omega)
      have h1 : quic_checked_get_u8_typed o2 0 = quic_checked_get_u8_typed o1 0 := by
        change quic_checked_get_u8_typed (if has_off = true then _ else _) 0 = _
        cases has_off
        . rfl
        . simp only [reduceIte]
          exact quic_encode_varint_u62_ne o1 (1 + ssz) ohi olo 0 (by omega) (by omega) (by rw [ho1_len]; omega)
              (by omega)
      have h0 : quic_checked_get_u8_typed o1 0 = quic_checked_get_u8_typed o0 0 :=
        quic_encode_varint_u62_ne o0 1 shi slo 0 (by omega) (by omega) (by rw [ho0_len]; omega) (by omega)
      rw [h2, h1, h0]
      exact quic_put_same (aU8VecMakeTyped sz 0) 0 ft (by omega) (by rw [alien_u8Len_make sz 0 (by omega)]; omega)
          hft_rng.1 hft_rng.2
    refine (.intro enc (.intro ?_ (.intro henc_len hb0)))
    unfold quic_checked_quic_encode_stream_hdr_checked_typed
    dsimp only [sz] at hbad
    simp only [hbad, Bool.false_eq_true, reduceDIte]; rw [henc_eq]

theorem quic_encode_ping_valid_frame (out : List Int) (wp : Int) (hwp : 0 <= wp) (hlen : wp + 1 <= aU8VecLenTyped out) :
    let enc := quic_checked_quic_encode_ping_typed out wp; aU8VecLenTyped enc = aU8VecLenTyped out /\
    quic_checked_get_u8_typed enc wp = 1 /\ quic_checked_quic_valid_p_typed enc wp 1 1 = true := by
  have hsp : quic_checked_check_span_typed (aU8VecLenTyped out) wp 1 = true := by
    rw [check_span_iff]; omega
  let enc := quic_checked_quic_encode_ping_typed out wp; have henc_eq : enc = quic_checked_put_u8_typed out wp 1 := by
    change quic_checked_quic_encode_ping_typed out wp = _; unfold quic_checked_quic_encode_ping_typed
    simp only [hsp, Bool.not_true, Bool.false_eq_true, reduceDIte]
  have henc_len : aU8VecLenTyped enc = aU8VecLenTyped out := by rw [henc_eq, quic_put_len]
  have hb0 : quic_checked_get_u8_typed enc wp = 1 := by
    rw [henc_eq]; exact quic_put_same out wp 1 hwp (by omega) (by omega) (by omega)
  refine (.intro henc_len (.intro hb0 ?_))
  have hsp2 : quic_checked_check_span_typed (aU8VecLenTyped enc) wp 1 = true := by
    rw [henc_len]; exact hsp
  have hscan_v : quic_checked_scan_varint_next_typed enc wp (wp + 1) true = wp + 1 := by
    unfold quic_checked_scan_varint_next_typed
    have hnb : ((((decide (wp < 0)) || (decide (wp + 1 < 0))) || (decide (wp > wp + 1))) ||
        (decide (wp + 1 > aU8VecLenTyped enc))) = false := by
      rw [henc_len]; simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hnb, Bool.false_eq_true, show Not (wp = wp + 1) by omega, hb0,
               alien_fdiv_pos_eq 1 64 (by omega), show (1 : Int) / 64 = 0 by omega, reduceDIte]
  have hhi0 : quic_checked_varint_hi_typed enc wp = 0 := by
    unfold quic_checked_varint_hi_typed; rw [hb0]
    simp only [alien_fdiv_pos_eq 1 64 (by omega), show Not ((1 : Int) / 64 = 3) by omega, reduceDIte]
  have hlo1 : quic_checked_varint_lo_typed enc wp = 1 := by
    unfold quic_checked_varint_lo_typed; rw [hb0]
    simp only [alien_fdiv_pos_eq 1 64 (by omega), alien_fmod_pos_eq 1 64 (by omega),
               show (1 : Int) / 64 = 0 by omega, show (1 : Int) % 64 = 1 by omega, reduceDIte]
  have hscan_f : quic_checked_quic_scan_frame_typed enc wp (wp + 1) false true = wp + 1 := by
    unfold quic_checked_quic_scan_frame_typed; rw [hscan_v, hhi0, hlo1]
    simp only [show Not (wp + 1 < 0) by omega, decide_true, Bool.not_true, Bool.false_eq_true,
               Bool.or_true, Bool.true_or, reduceDIte]
  have hloop : quic_checked_frames_loop_typed enc wp (wp + 1) false true 1 (by omega) = wp + 1 := by
    unfold quic_checked_frames_loop_typed
    simp only [show Not (wp = wp + 1) by omega, show Not ((1 : Int) <= 0) by omega, hscan_f,
               show Not (wp + 1 < 0) by omega, show Not (wp + 1 <= wp) by omega, reduceDIte]
    unfold quic_checked_frames_loop_typed; simp only [reduceDIte]
  have hval : quic_checked_quic_validate_frames_typed enc wp 1 1 true false true = wp + 1 := by
    unfold quic_checked_quic_validate_frames_typed
    simp only [show Not (wp < 0) by omega, show Not ((1 : Int) < 0) by omega, hsp2, Bool.not_true, Bool.false_eq_true,
      show Not ((1 : Int) < 1) by omega, show decide ((1 : Int) > 1048576) = false by decide, show Not ((1 : Int) = 0)
      by omega, reduceDIte]
    exact hloop
  unfold quic_checked_quic_valid_p_typed
  change (if _h : (if _h : wp < 0 then true else if _h : (1 : Int) <= 0 then true else !(quic_checked_check_span_typed
      (aU8VecLenTyped enc) wp 1)) = true then false else
    (decide (quic_checked_quic_validate_frames_typed enc wp 1 1 true false true >= 0) &&
     decide (quic_checked_quic_validate_frames_typed enc wp 1 1 true false true = wp + 1))) = true
  simp only [show Not (wp < 0) by omega, show Not ((1 : Int) <= 0) by omega, hsp2,
             Bool.not_true, Bool.false_eq_true, reduceDIte, Bool.and_eq_true, decide_eq_true_eq]
  rw [hval]; omega

/-! ## Section 6: 61-Bit `aRet61` Guarded-to-Typed `AVal` Correspondence -/

private theorem aval_in61_of_range {v : Int} (h0 : -1152921504606846976 <= v) (h1 : v <= 1152921504606846975) : aIn61
    (AVal.int v) = true := by
  unfold aIn61; simp only [decide_eq_true_eq]; exact (.intro h0 h1)

private theorem aval_check_span_eq [AValModel] (n pos k : Int) (hn : -1152921504606846976 <= n /\ n <=
    1152921504606846975) (hp : -1152921504606846976 <= pos /\ pos <= 1152921504606846975) (hk : -1152921504606846976 <=
    k /\ k <= 1152921504606846975) : quic_checked_check_span (AVal.int n) (AVal.int pos) (AVal.int k) = aBool
    (quic_checked_check_span_typed n pos k) := by
  unfold quic_checked_check_span quic_checked_check_span_typed
  simp only [aval_in61_of_range hn.1 hn.2, aval_in61_of_range hp.1 hp.2, aval_in61_of_range hk.1 hk.2,
             aGuard, reduceIte, aGe, aLe, aSub, aBool, aTruth]
  by_cases h1 : n >= 0 <;> by_cases h2 : pos >= 0 <;> by_cases h3 : pos <= n <;>
    by_cases h4 : k >= 0 <;> by_cases h5 : k <= n - pos <;> simp [h1, h2, h3, h4, h5]

private theorem aval_get_u8_eq [AValModel] (buf : List Int) (i : Int) (hi : -1152921504606846976 <= i /\ i <=
    1152921504606846975) : quic_checked_get_u8 (AVal.u8vec buf) (AVal.int i) = AVal.int (quic_checked_get_u8_typed buf
    i) := by
  have hb := alien_u8Ref_bounds buf i
  unfold quic_checked_get_u8 quic_checked_get_u8_typed
  simp only [aIsU8Vec, aGuardTy, aval_in61_of_range hi.1 hi.2, aGuard, reduceIte,
             aGe, aLt, aU8VecLen, aU8VecLenTyped, aBool, aTruth, Int.ofNat_eq_natCast]
  by_cases h1 : i >= 0
  . by_cases h2 : i < (buf.length : Int)
    . have href : aU8VecRef (AVal.u8vec buf) (AVal.int i) = AVal.int (aU8VecRefTyped buf i) := by
        have hlt : i.toNat < buf.length := by omega
        unfold aU8VecRef aU8VecRefTyped
        simp only [show Not (i < 0) by omega, reduceIte, List.getElem?_eq_getElem hlt, Option.getD_some]
      simp only [h1, h2, reduceIte, Bool.and_self, reduceDIte, href, aTrue]
      exact aRet61_of_bounds (by omega) (by omega)
    . simp only [h1, h2, reduceIte, Bool.and_false, Bool.false_eq_true, reduceDIte, aTrue]
      exact aRet61_of_bounds (by omega) (by omega)
  . simp only [h1, reduceIte, Bool.false_and, Bool.false_eq_true, reduceDIte]
    exact aRet61_of_bounds (by omega) (by omega)

/-- 61-bit `aRet61` guarded-to-typed correspondence across core `quic_checked` `AVal` entrypoints:
    for all 61-bit in-range inputs, the runtime-guarded `AVal` functions never fault with
    `AVal.err "i64-range"` and match their `_typed` counterparts identically. -/
theorem quic_aval_guarded_correspondence [AValModel] : (forall n pos k : Int, (-1152921504606846976 <= n /\ n <=
    1152921504606846975) -> (-1152921504606846976 <= pos /\ pos <= 1152921504606846975) -> (-1152921504606846976 <= k /\
    k <= 1152921504606846975) -> quic_checked_check_span (AVal.int n) (AVal.int pos) (AVal.int k) = aBool
    (quic_checked_check_span_typed n pos k)) /\ (forall hi lo : Int, (-1152921504606846976 <= hi /\ hi <=
    1152921504606846975) -> (-1152921504606846976 <= lo /\ lo <= 1152921504606846975) -> quic_checked_quic_u62_valid_p
    (AVal.int hi) (AVal.int lo) = aBool (quic_checked_quic_u62_valid_p_typed hi lo) /\ quic_checked_quic_varint_size_u62
    (AVal.int hi) (AVal.int lo) = AVal.int (quic_checked_quic_varint_size_u62_typed hi lo)) /\ (forall ver raw : Int,
    (-1152921504606846976 <= ver /\ ver <= 1152921504606846975) -> (-1152921504606846976 <= raw /\ raw <=
    1152921504606846975) -> quic_checked_quic_long_pkt_type (AVal.int ver) (AVal.int raw) = AVal.int
    (quic_checked_quic_long_pkt_type_typed ver raw)) /\ (forall (buf : List Int) (pos n dcid_len : Int), aU8VecLenTyped
    buf <= 1152921504606846975 -> (-1152921504606846976 <= pos /\ pos <= 1152921504606846975) -> (-1152921504606846976
    <= n /\ n <= 1152921504606846975) -> (-1152921504606846976 <= dcid_len /\ dcid_len <= 1152921504606846975) ->
    quic_checked_quic_validate_short_hdr (AVal.u8vec buf) (AVal.int pos) (AVal.int n) (AVal.int dcid_len) = AVal.int
    (quic_checked_quic_validate_short_hdr_typed buf pos n dcid_len)) := by
  refine (.intro aval_check_span_eq (.intro ?_ (.intro ?_ ?_)))
  . intro hi lo hhi hlo; have hvalid : quic_checked_quic_u62_valid_p (AVal.int hi) (AVal.int lo) =
        aBool (quic_checked_quic_u62_valid_p_typed hi lo) := by
      unfold quic_checked_quic_u62_valid_p quic_checked_quic_u62_valid_p_typed
      simp only [aval_in61_of_range hhi.1 hhi.2, aval_in61_of_range hlo.1 hlo.2,
                 aGuard, reduceIte, aGe, aLe, aBool, aTruth]
      by_cases h1 : hi >= 0 <;> by_cases h2 : hi <= 1073741823 <;>
        by_cases h3 : lo >= 0 <;> by_cases h4 : lo <= 4294967295 <;> simp [h1, h2, h3, h4]
    refine (.intro hvalid ?_); unfold quic_checked_quic_varint_size_u62 quic_checked_quic_varint_size_u62_typed
    rw [hvalid]; simp only [aval_in61_of_range hhi.1 hhi.2, aval_in61_of_range hlo.1 hlo.2, aGuard, reduceIte]
    cases hv : quic_checked_quic_u62_valid_p_typed hi lo
    . simp only [aBool, aNot, aTruth, Bool.not_false, reduceIte, reduceDIte]
      exact aRet61_of_bounds (by omega) (by omega)
    . simp only [aBool, aNot, aTruth, aTrue, Bool.not_true, Bool.false_eq_true, reduceIte, reduceDIte, aGt, aLt]
      by_cases h1 : hi > 0
      . simp only [h1, reduceIte, reduceDIte]; exact aRet61_of_bounds (by omega) (by omega)
      . simp only [h1, reduceIte, reduceDIte]; by_cases h2 : lo < 64
        . simp only [h2, reduceIte, reduceDIte]; exact aRet61_of_bounds (by omega) (by omega)
        . simp only [h2, reduceIte, reduceDIte]; by_cases h3 : lo < 16384
          . simp only [h3, reduceIte, reduceDIte]; exact aRet61_of_bounds (by omega) (by omega)
          . simp only [h3, reduceIte, reduceDIte]; by_cases h4 : lo < 1073741824
            . simp only [h4, reduceIte, reduceDIte]; exact aRet61_of_bounds (by omega) (by omega)
            . simp only [h4, reduceIte, reduceDIte]; exact aRet61_of_bounds (by omega) (by omega)
  . intro ver raw hver hraw; unfold quic_checked_quic_long_pkt_type quic_checked_quic_long_pkt_type_typed
    simp only [aval_in61_of_range hver.1 hver.2, aval_in61_of_range hraw.1 hraw.2,
               aGuard, reduceIte, aNumEq, aBool, aTruth]
    by_cases hv : ver = 1798521807
    . simp only [hv, reduceIte, reduceDIte]; by_cases r1 : raw = 1
      . simp only [r1, reduceIte, reduceDIte]; exact aRet61_of_bounds (by omega) (by omega)
      . simp only [r1, reduceIte, reduceDIte]; by_cases r2 : raw = 2
        . simp only [r2, reduceIte, reduceDIte]; exact aRet61_of_bounds (by omega) (by omega)
        . simp only [r2, reduceIte, reduceDIte]; by_cases r3 : raw = 3
          . simp only [r3, reduceIte, reduceDIte]; exact aRet61_of_bounds (by omega) (by omega)
          . simp only [r3, reduceIte, reduceDIte]; exact aRet61_of_bounds (by omega) (by omega)
    . simp only [hv, reduceIte, reduceDIte]; exact aRet61_of_bounds hraw.1 hraw.2
  . intro buf pos n dcid_len hblen hpos hn hd; have hblen0 : 0 <= aU8VecLenTyped buf := alien_u8Len_nonneg buf
    have hcs := aval_check_span_eq (aU8VecLenTyped buf) pos n (.intro (by omega) hblen) hpos hn
    have hgu := aval_get_u8_eq buf pos hpos
    unfold quic_checked_quic_validate_short_hdr quic_checked_quic_validate_short_hdr_typed
    simp only [aIsU8Vec, aGuardTy, aval_in61_of_range hpos.1 hpos.2,
               aval_in61_of_range hn.1 hn.2, aval_in61_of_range hd.1 hd.2, aGuard, reduceIte]
    have hlen_eq : aU8VecLen (AVal.u8vec buf) = AVal.int (aU8VecLenTyped buf) := rfl; rw [hlen_eq, hcs]
    by_cases hp0 : pos < 0
    . simp only [aLt, hp0, aBool, aTruth, aTrue, reduceIte, reduceDIte]; exact aRet61_of_bounds (by omega) (by omega)
    . by_cases hn0 : n <= 0
      . simp only [aLt, aLe, hp0, hn0, aBool, aTruth, aTrue, reduceIte, reduceDIte]
        exact aRet61_of_bounds (by omega) (by omega)
      . cases hsp : quic_checked_check_span_typed (aU8VecLenTyped buf) pos n
        . simp only [aLt, aLe, hp0, hn0, aBool, aNot, aTruth, aTrue, Bool.not_false, reduceIte, reduceDIte]
          exact aRet61_of_bounds (by omega) (by omega)
        . have hspr := (check_span_iff _ _ _).mp hsp
          simp only [aLt, aLe, hp0, hn0, aBool, aNot, aTruth, aTrue, Bool.not_true, Bool.false_eq_true,
                     reduceIte, reduceDIte]
          by_cases hd0 : dcid_len < 0
          . simp only [aLt, hd0, aBool, aTruth, aTrue, decide_true, Bool.true_or, reduceIte, reduceDIte]
            exact aRet61_of_bounds (by omega) (by omega)
          . by_cases hd20 : dcid_len > 20
            . simp only [aLt, aGt, hd0, hd20, aBool, aTruth, aTrue, decide_true, Bool.or_true, reduceIte, reduceDIte]
              exact aRet61_of_bounds (by omega) (by omega)
            . have hdo : (decide (dcid_len < 0) || decide (dcid_len > 20)) = false := by
                simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
              simp only [aLt, aGt, aAdd, hd0, hd20, hdo, aBool, aTruth, Bool.false_eq_true, reduceIte, reduceDIte]
              by_cases htr : n < dcid_len + 2
              . simp only [htr, aTrue, reduceIte, reduceDIte]; exact aRet61_of_bounds (by omega) (by omega)
              . simp only [htr, reduceIte, reduceDIte]; rw [hgu]
                by_cases hb128 : quic_checked_get_u8_typed buf pos >= 128
                . simp only [aGe, hb128, aBool, aTruth, aTrue, reduceIte, reduceDIte]
                  exact aRet61_of_bounds (by omega) (by omega)
                . generalize quic_checked_get_u8_typed buf pos = b0 at hb128 |-
                  by_cases hfix : (b0.fdiv 64).fmod 2 = 1
                  . simp [hfix, hb128, aTrue, aRet61, aIn61]; omega
                  . simp [hfix, hb128, aTrue, aRet61, aIn61]

end QuicCheckedProof

-- Axiom audit for every public theorem in QuicCheckedProof (Init-only, zero sorry/custom axioms).
#print axioms QuicCheckedProof.quic_u62_valid_iff
#print axioms QuicCheckedProof.quic_u62_le_iff_val
#print axioms QuicCheckedProof.quic_u62_add_fits_iff_val
#print axioms QuicCheckedProof.quic_u62_le_2p60_iff_val
#print axioms QuicCheckedProof.quic_u62_sub_no_underflow
#print axioms QuicCheckedProof.quic_varint_size_u62_classification
#print axioms QuicCheckedProof.quic_varint_encode_scan_roundtrip
#print axioms QuicCheckedProof.quic_scan_varint_strict_rejects_nonminimal
#print axioms QuicCheckedProof.quic_scan_varint_bounds_and_aRet61
#print axioms QuicCheckedProof.quic_scan_varint_rejects_invalid_and_truncated
#print axioms QuicCheckedProof.quic_long_pkt_type_v1_v2
#print axioms QuicCheckedProof.quic_validate_short_hdr_exact
#print axioms QuicCheckedProof.quic_validate_long_hdr_rejects_form_fixed_cid
#print axioms QuicCheckedProof.quic_validate_long_hdr_rejects_unsupported_version
#print axioms QuicCheckedProof.quic_validate_long_hdr_vn_exact
#print axioms QuicCheckedProof.quic_validate_long_hdr_retry_min_tag
#print axioms QuicCheckedProof.quic_validate_long_hdr_ok_bounds
#print axioms QuicCheckedProof.quic_utf8_step_rfc3629_sound
#print axioms QuicCheckedProof.quic_utf8_rejects_overlong_and_surrogates
#print axioms QuicCheckedProof.quic_utf8_valid_iff_rfc3629
#print axioms QuicCheckedProof.quic_utf8_valid_bounds_and_ascii
#print axioms QuicCheckedProof.quic_ack_range_no_underflow
#print axioms QuicCheckedProof.quic_ack_ranges_loop_sound
#print axioms QuicCheckedProof.quic_scan_ack_frame_rejects_underflow_and_excess_ranges
#print axioms QuicCheckedProof.quic_scan_crypto_frame_rejects_u62_overflow_and_truncation
#print axioms QuicCheckedProof.quic_scan_stream_frame_rejects_u62_overflow_and_bounds
#print axioms QuicCheckedProof.quic_scan_max_streams_rejects_over_2p60
#print axioms QuicCheckedProof.quic_scan_new_cid_enforces_retire_and_cid_len
#print axioms QuicCheckedProof.quic_scan_new_token_rejects_zero_len
#print axioms QuicCheckedProof.quic_scan_close_frame_exact
#print axioms QuicCheckedProof.quic_scan_ack_frame_sound
#print axioms QuicCheckedProof.quic_scan_frame_rejects_nonminimal_type
#print axioms QuicCheckedProof.quic_scan_frame_sound
#print axioms QuicCheckedProof.quic_validate_frames_stream_sound
#print axioms QuicCheckedProof.quic_scan_frame_rejects_unknown
#print axioms QuicCheckedProof.quic_validate_frames_exact_and_fail_closed
#print axioms QuicCheckedProof.quic_encode_varint_u62_checked_roundtrip
#print axioms QuicCheckedProof.quic_encode_crypto_hdr_checked_roundtrip
#print axioms QuicCheckedProof.quic_encode_stream_hdr_checked_bounds
#print axioms QuicCheckedProof.quic_encode_ping_valid_frame
#print axioms QuicCheckedProof.quic_aval_guarded_correspondence
