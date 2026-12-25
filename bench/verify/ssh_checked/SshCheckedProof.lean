-- @alien-proof: extracted
/-
  SshCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms)
  formal proofs for `lib/ssh_checked.aln` (RFC 4251 / 4253 / 4252 / 5647 / 5656 / 8332 / 8709
  SSHv2 Transport, Terrapin CVE-2023-48795 Strict-KEX, KEXINIT, Wire Public-Key /
  Signature, Canonical MPINT Anti-CVE Validator & Checked Encoders), extracted
  mechanically into `SshCheckedExtracted.lean`.
  Honest scope:
  - `FLAG-ETM-AEAD` (16) strictly selects the EtM/AEAD alignment rule (`packet_length`
    is a multiple of `block-size` -- 8 or 16 bytes -- vs `4 + packet_length`). The packet
    validator inspects decoded plaintext `packet_length + padding_length + payload` bytes;
    it does NOT decrypt OpenSSH ChaCha20-Poly1305 encrypted length fields or verify MAC/AEAD
    authentication tags.
  - `FLAG-STRICT-KEX` enforces the stateless per-packet strict-KEX message-type allowlist
    (`{1, 20, 21, 30..49}`, blocking `IGNORE=2`/`UNIMPLEMENTED=3`/`DEBUG=4`/post-KEX)
    and KEXINIT detects `kex-strict-{c,s}-v00@openssh.com`, while stateful message ordering
    (`KEXINIT` first, no duplicates, sequence-number reset on `NEWKEYS`) is the caller's
    transport state-machine obligation.
  - ECDSA public-key validation checks wire shape (`"nistp256"`, 65-byte `0x04 || X || Y`);
    point-on-curve validation belongs to the crypto layer.
  - RSA signature validation enforces the 256-byte wire-format floor; callers validating
    against a known peer RSA key must also check signature length equals the peer key's
    modulus byte length.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienTypedPrelude
import SshCheckedExtracted

namespace SshCheckedProof
open AlienPrelude AlienTypedPrelude SshCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Universal Core, Flags, Bounds, 61-Bit Fixnum Arithmetic & Meta Hygiene -/

private theorem put_i64_len (m : List Int) (i v : Int) :
    aI64VecLenTyped (ssh_checked_put_i64_typed m i v) = aI64VecLenTyped m := by
  unfold ssh_checked_put_i64_typed; split <;> simp only [alien_i64Len_set]

private theorem put_i64_ref_same (m : List Int) (i v : Int) (h0 : 0 <= i) (h1 : i < aI64VecLenTyped m) :
    aI64VecRefTyped (ssh_checked_put_i64_typed m i v) i = v := by
  simp only [ssh_checked_put_i64_typed, h0, h1, decide_true, Bool.and_self, reduceDIte, ge_iff_le,
    alien_i64Ref_set_same m i v h0 h1]

private theorem put_i64_ref_ne (m : List Int) (i j v : Int) (hj : 0 <= j) (hne : Ne j i) :
    aI64VecRefTyped (ssh_checked_put_i64_typed m i v) j = aI64VecRefTyped m j := by
  unfold ssh_checked_put_i64_typed; split
  . rename_i h; simp only [Bool.and_eq_true,
      decide_eq_true_eq] at h; exact alien_i64Ref_set_ne m i j v (by omega) hj hne
  . rfl

private theorem get_i64_eq (m : List Int) (i : Int) (h0 : 0 <= i) (h1 : i < aI64VecLenTyped m) :
    ssh_checked_get_i64_typed m i = aI64VecRefTyped m i := by
  unfold ssh_checked_get_i64_typed; rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]

private theorem meta_write_lo_len (m : List Int) (s0 s1 s2 s3 s4 s5 : Int) :
    aI64VecLenTyped (ssh_checked_meta_write_lo_typed m s0 s1 s2 s3 s4 s5) = aI64VecLenTyped m := by
  unfold ssh_checked_meta_write_lo_typed; split; rfl; simp only [put_i64_len]

private theorem meta_write_len (m : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 : Int) :
    aI64VecLenTyped (ssh_checked_meta_write_typed m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11) = aI64VecLenTyped m := by
  unfold ssh_checked_meta_write_typed ssh_checked_meta_write_hi_typed; split; rw [meta_write_lo_len]
  simp only [put_i64_len, meta_write_lo_len]

/-- Universal flags validity: strictly bits `0..4` (`0 <= flags <= 31`, including `FLAG-ETM-AEAD = 16`). -/
theorem ssh_flags_valid_iff (flags : Int) :
    ssh_checked_ssh_flags_valid_p_typed flags = true <-> 0 <= flags /\ flags <= 31 := by
  unfold ssh_checked_ssh_flags_valid_p_typed
  simp only [Bool.and_eq_true, decide_eq_true_eq]

/-- Universal cipher block-size validity: strictly `{8, 16}` (RFC 4253 s6). -/
theorem ssh_block_size_valid_iff (bs : Int) : ssh_checked_block_size_valid_p_typed bs = true <-> bs = 8 \/ bs = 16 := by
  unfold ssh_checked_block_size_valid_p_typed
  simp only [Bool.or_eq_true, decide_eq_true_eq]

/-- Universal MAC length validity: strictly `{0, 16, 20, 32, 48, 64}` bytes. -/
theorem ssh_mac_len_valid_iff (ml : Int) : ssh_checked_mac_len_valid_p_typed ml = true <->
      ml = 0 \/ ml = 16 \/ ml = 20 \/ ml = 32 \/ ml = 48 \/ ml = 64 := by
  unfold ssh_checked_mac_len_valid_p_typed
  by_cases h : ml = 0 \/ ml = 16 \/ ml = 20 \/ ml = 32 \/ ml = 48 \/ ml = 64
  . rcases h with rfl | rfl | rfl | rfl | rfl | rfl <;> decide
  . simp only [not_or] at h; simp [h]

/-- Universal 61-bit fixnum overflow-free bounded addition (`add-bounded`). -/
theorem ssh_add_bounded_no_overflow (a b : Int) : (0 <= a /\ 0 <= b /\ a + b <= ssh_checked_max_fixnum_typed ->
      ssh_checked_add_bounded_typed a b = a + b) /\ (a < 0 \/ b < 0 \/ a + b > ssh_checked_max_fixnum_typed ->
      ssh_checked_add_bounded_typed a b = -1) := by
  unfold ssh_checked_add_bounded_typed ssh_checked_max_fixnum_typed
  refine .intro (fun h => ?_) (fun h => ?_)
  . rw [dite_eq_right]; simp only [show Not (a < 0) by omega, show Not (b < 0) by omega, reduceDIte,
      decide_eq_true_eq]; omega
  . rw [dite_eq_left]; split; rfl; split; rfl; simp only [decide_eq_true_eq]; omega

/-- Fresh metadata buffer has length 12, status `-1`, and all 12 slots initialized to `-1`. -/
theorem ssh_meta_new_hygiene : aI64VecLenTyped ssh_checked_ssh_meta_new_typed = 12 /\
    ssh_checked_ssh_meta_rc_typed ssh_checked_ssh_meta_new_typed = -1 /\
    (forall j : Int, 0 <= j -> j < 12 -> aI64VecRefTyped ssh_checked_ssh_meta_new_typed j = -1) := by
  have hlen : aI64VecLenTyped ssh_checked_ssh_meta_new_typed = 12 := alien_i64Len_make 12 (-1) (by omega)
  have href : forall j : Int, 0 <= j -> j < 12 -> aI64VecRefTyped ssh_checked_ssh_meta_new_typed j = -1 :=
    fun j hj0 hj1 => alien_i64Ref_make 12 (-1) j hj0 hj1
  refine .intro hlen (.intro ?_ href)
  unfold ssh_checked_ssh_meta_rc_typed
  simp only [hlen, show Not ((12 : Int) < 12) by omega, reduceDIte]
  rw [get_i64_eq _ 0 (by omega) (by omega)]; exact href 0 (by omega) (by omega)

/-- Universal `meta-fail` zero-stale-slot hygiene: on any error `err < 0` with `len(m) >= 12`,
    slot `0` records `err` and every slot `1..11` is cleared to `-1`. -/
theorem ssh_meta_fail_clears_stale_slots (m : List Int) (err : Int) (hm : 12 <= aI64VecLenTyped m) (herr : err < 0) :
    aI64VecLenTyped (ssh_checked_meta_fail_typed m err) = aI64VecLenTyped m /\
    ssh_checked_ssh_meta_rc_typed (ssh_checked_meta_fail_typed m err) = err /\
    (forall j : Int, 1 <= j -> j < 12 -> aI64VecRefTyped (ssh_checked_meta_fail_typed m err) j = -1) := by
  have hlen : aI64VecLenTyped (ssh_checked_meta_fail_typed m err) = aI64VecLenTyped m :=
    meta_write_len m err (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)
  have hslot : forall j : Int, 0 <= j -> j < 12 ->
      aI64VecRefTyped (ssh_checked_meta_fail_typed m err) j = if j = 0 then err else -1 := by
    intro j hj0 hj1
    unfold ssh_checked_meta_fail_typed ssh_checked_meta_write_typed ssh_checked_meta_write_hi_typed
    simp only [meta_write_lo_len, show Not (aI64VecLenTyped m < 12) by omega, reduceDIte]
    unfold ssh_checked_meta_write_lo_typed; simp only [show Not (aI64VecLenTyped m < 12) by omega, reduceDIte]
    rcases (show j = 0 \/ j = 1 \/ j = 2 \/ j = 3 \/ j = 4 \/ j = 5 \/ j = 6 \/ j = 7 \/ j = 8 \/ j = 9 \/ j = 10 \/ j
        = 11
      by omega) with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
    (repeat first
      | (rw [put_i64_ref_same _ _ _ (by omega) (by (repeat rw [put_i64_len]); omega)]; simp)
      | rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
  refine .intro hlen (.intro ?_ (fun j hj1 hj2 => by simpa [show Ne j 0 by omega] using hslot j (by omega) hj2))
  unfold ssh_checked_ssh_meta_rc_typed
  simp only [hlen, show Not (aI64VecLenTyped m < 12) by omega, reduceDIte]
  rw [get_i64_eq _ 0 (by omega) (by omega)]; simpa using hslot 0 (by omega) (by omega)

/-! ## Section 2: Universal Security & Structural Invariants -/

/-- Universal Terrapin (`CVE-2023-48795`) strict-KEX stateless per-packet message-type
    allowlist characterization: only `DISCONNECT(1)`, `KEXINIT(20)`, `NEWKEYS(21)`, and
    KEX method messages `30..49` are permitted; in particular `IGNORE(2)`, `UNIMPLEMENTED(3)`,
    and `DEBUG(4)` are forbidden. (Stateful KEX ordering & seq reset on NEWKEYS belong to caller.) -/
theorem ssh_strict_kex_msg_allowed_iff (mt : Int) : ssh_checked_strict_kex_msg_allowed_p_typed mt = true <->
      mt = 1 \/ mt = 20 \/ mt = 21 \/ (30 <= mt /\ mt <= 49) := by
  unfold ssh_checked_strict_kex_msg_allowed_p_typed
  simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
  constructor <;> intro h <;> omega

private theorem validate_packet_rc_of_into (buf : List Int) (pos end_v bs ml max_pkt flags : Int)
    (h_b : ssh_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true)
    (h_f : ssh_checked_ssh_flags_valid_p_typed flags = true) (h_bs : ssh_checked_block_size_valid_p_typed bs = true)
    (h_ml : ssh_checked_mac_len_valid_p_typed ml = true)
    (h_mp0 : 0 <= max_pkt) (h_mp1 : max_pkt <= ssh_checked_max_cap_typed) :
    ssh_checked_ssh_validate_packet_typed buf pos end_v bs ml max_pkt flags = ssh_checked_ssh_meta_rc_typed
        (ssh_checked_ssh_validate_packet_into_typed buf pos end_v bs ml max_pkt flags
          ssh_checked_ssh_meta_new_typed) := by
  unfold ssh_checked_ssh_validate_packet_typed
  simp only [h_b, h_f, h_bs, h_ml, Bool.not_true, Bool.false_eq_true, reduceDIte,
             show Not (max_pkt < 0) by omega,
             show (decide (max_pkt > ssh_checked_max_cap_typed)) = false by
               simp only [decide_eq_false_iff_not]; omega]

private theorem meta_fail_rc_new (err : Int) (herr : err < 0) :
    ssh_checked_ssh_meta_rc_typed (ssh_checked_meta_fail_typed ssh_checked_ssh_meta_new_typed err) = err :=
  (ssh_meta_fail_clears_stale_slots ssh_checked_ssh_meta_new_typed err
    (by rw [ssh_meta_new_hygiene.1]; omega) herr).2.1

/-- Universal Terrapin (`CVE-2023-48795`) strict-KEX impossibility:
    whenever `FLAG-STRICT-KEX` (bit 1) is set on a validly framed packet whose message type
    `mt = buf[pos+5]` is disallowed (including `IGNORE=2`, `UNIMPLEMENTED=3`, `DEBUG=4`,
    and any out-of-phase message outside `{1, 20, 21, 30..49}`), `ssh-validate-packet`
    universally rejects it with `-7`. -/
theorem ssh_terrapin_strict_kex_rejects_disallowed (buf : List Int) (pos end_v bs ml max_pkt flags : Int)
    (h_b : ssh_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true)
    (h_f : ssh_checked_ssh_flags_valid_p_typed flags = true) (h_bs : ssh_checked_block_size_valid_p_typed bs = true)
    (h_ml : ssh_checked_mac_len_valid_p_typed ml = true)
    (h_mp0 : 0 <= max_pkt) (h_mp1 : max_pkt <= ssh_checked_max_cap_typed) (h_avail : 5 <= end_v - pos)
    (h_plen_le : ssh_checked_read_u32_be_typed buf pos <= max_pkt)
    (h_plen_ge : 12 <= ssh_checked_read_u32_be_typed buf pos)
    (h_align : ssh_checked_pkt_aligned_p_typed (ssh_checked_read_u32_be_typed buf pos) bs
        (ssh_checked_bit_set_p_typed flags 16) = true) (h_tot0 : 0 <= ssh_checked_add_bounded_typed
        (ssh_checked_add_bounded_typed 4 (ssh_checked_read_u32_be_typed buf pos)) ml)
    (h_tot_le : ssh_checked_add_bounded_typed
        (ssh_checked_add_bounded_typed 4 (ssh_checked_read_u32_be_typed buf pos)) ml <= end_v - pos)
    (h_pad0 : 4 <= ssh_checked_get_u8_typed buf (pos + 4))
    (h_pad1 : ssh_checked_get_u8_typed buf (pos + 4) < ssh_checked_read_u32_be_typed buf pos)
    (h_pay : 1 <= ssh_checked_read_u32_be_typed buf pos - ssh_checked_get_u8_typed buf (pos + 4) - 1)
    (h_strict : ssh_checked_bit_set_p_typed flags 1 = true)
    (h_bad_mt : ssh_checked_strict_kex_msg_allowed_p_typed (ssh_checked_get_u8_typed buf (pos + 5)) = false) :
    ssh_checked_ssh_validate_packet_typed buf pos end_v bs ml max_pkt flags = -7 := by
  rw [validate_packet_rc_of_into buf pos end_v bs ml max_pkt flags h_b h_f h_bs h_ml h_mp0 h_mp1]
  unfold ssh_checked_ssh_validate_packet_into_typed
  simp only [ssh_meta_new_hygiene.1, show Not ((12 : Int) < 12) by omega, h_b, h_f, h_bs, h_ml,
             Bool.not_true, Bool.false_eq_true, reduceDIte,
             show Not (max_pkt < 0) by omega,
             show (decide (max_pkt > ssh_checked_max_cap_typed)) = false by
               simp only [decide_eq_false_iff_not]; omega,
             show Not (end_v - pos < 5) by omega,
             show Not (ssh_checked_read_u32_be_typed buf pos > max_pkt) by omega,
             show Not (ssh_checked_read_u32_be_typed buf pos < 12) by omega,
             h_align,
             show Not (ssh_checked_add_bounded_typed
               (ssh_checked_add_bounded_typed 4 (ssh_checked_read_u32_be_typed buf pos)) ml < 0) by omega,
             show Not (ssh_checked_add_bounded_typed
               (ssh_checked_add_bounded_typed 4 (ssh_checked_read_u32_be_typed buf pos)) ml > end_v - pos) by omega,
             show ((decide (ssh_checked_get_u8_typed buf (pos + 4) < 4)) ||
                   (decide (ssh_checked_get_u8_typed buf (pos + 4) >= ssh_checked_read_u32_be_typed buf
                       pos))) = false by
               simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
             show Not (ssh_checked_read_u32_be_typed buf pos - ssh_checked_get_u8_typed buf (pos + 4) - 1 < 1) by omega,
             h_strict, h_bad_mt, Bool.not_false]
  rw [meta_fail_rc_new (-7) (by omega)]

/-- Universal RFC 4253 s6 oversize binary packet rejection:
    any packet with `packet_length > max_pkt` is rejected with `-3`. -/
theorem ssh_packet_framing_rejects_oversize (buf : List Int) (pos end_v bs ml max_pkt flags : Int)
    (h_b : ssh_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true)
    (h_f : ssh_checked_ssh_flags_valid_p_typed flags = true) (h_bs : ssh_checked_block_size_valid_p_typed bs = true)
    (h_ml : ssh_checked_mac_len_valid_p_typed ml = true)
    (h_mp0 : 0 <= max_pkt) (h_mp1 : max_pkt <= ssh_checked_max_cap_typed) (h_avail : 5 <= end_v - pos)
    (h_over : ssh_checked_read_u32_be_typed buf pos > max_pkt) :
    ssh_checked_ssh_validate_packet_typed buf pos end_v bs ml max_pkt flags = -3 := by
  rw [validate_packet_rc_of_into buf pos end_v bs ml max_pkt flags h_b h_f h_bs h_ml h_mp0 h_mp1]
  unfold ssh_checked_ssh_validate_packet_into_typed
  simp only [ssh_meta_new_hygiene.1, show Not ((12 : Int) < 12) by omega, h_b, h_f, h_bs, h_ml,
             Bool.not_true, Bool.false_eq_true, reduceDIte,
             show Not (max_pkt < 0) by omega,
             show (decide (max_pkt > ssh_checked_max_cap_typed)) = false by
               simp only [decide_eq_false_iff_not]; omega,
             show Not (end_v - pos < 5) by omega, h_over]
  -- `rw`, not `exact`: a changed bound or code then fails at once instead of timing out in unification
  rw [meta_fail_rc_new (-3) (by omega)]

/-- Universal RFC 4253 s6 / RFC 5647 binary packet length/alignment soundness:
    if `packet_length < 12` or `pkt_aligned packet_length block_size (FLAG-ETM-AEAD) = false`,
    `ssh-validate-packet` universally rejects the packet with `-6`. -/
theorem ssh_packet_framing_rejects_bad_len_or_align (buf : List Int) (pos end_v bs ml max_pkt flags : Int)
    (h_b : ssh_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true)
    (h_f : ssh_checked_ssh_flags_valid_p_typed flags = true) (h_bs : ssh_checked_block_size_valid_p_typed bs = true)
    (h_ml : ssh_checked_mac_len_valid_p_typed ml = true)
    (h_mp0 : 0 <= max_pkt) (h_mp1 : max_pkt <= ssh_checked_max_cap_typed) (h_avail : 5 <= end_v - pos)
    (h_plen_le : ssh_checked_read_u32_be_typed buf pos <= max_pkt)
    (h_bad : ssh_checked_read_u32_be_typed buf pos < 12 \/
             ssh_checked_pkt_aligned_p_typed (ssh_checked_read_u32_be_typed buf pos) bs
               (ssh_checked_bit_set_p_typed flags 16) = false) :
    ssh_checked_ssh_validate_packet_typed buf pos end_v bs ml max_pkt flags = -6 := by
  rw [validate_packet_rc_of_into buf pos end_v bs ml max_pkt flags h_b h_f h_bs h_ml h_mp0 h_mp1]
  unfold ssh_checked_ssh_validate_packet_into_typed
  have hcond : (if _h : ssh_checked_read_u32_be_typed buf pos < 12 then true
                else !(ssh_checked_pkt_aligned_p_typed (ssh_checked_read_u32_be_typed buf pos) bs
                  (ssh_checked_bit_set_p_typed flags 16))) = true := by
    rcases h_bad with hlt | hna
    . simp only [hlt, reduceDIte]
    . by_cases hlt : ssh_checked_read_u32_be_typed buf pos < 12
      . simp only [hlt, reduceDIte]
      . simp only [hlt, hna, Bool.not_false, reduceDIte]
  simp only [ssh_meta_new_hygiene.1, show Not ((12 : Int) < 12) by omega, h_b, h_f, h_bs, h_ml,
             Bool.not_true, Bool.false_eq_true, reduceDIte,
             show Not (max_pkt < 0) by omega,
             show (decide (max_pkt > ssh_checked_max_cap_typed)) = false by
               simp only [decide_eq_false_iff_not]; omega,
             show Not (end_v - pos < 5) by omega,
             show Not (ssh_checked_read_u32_be_typed buf pos > max_pkt) by omega]
  rw [dite_eq_left hcond]
  rw [meta_fail_rc_new (-6) (by omega)]

/-- Universal RFC 5647 / OpenSSH `FLAG-ETM-AEAD` (bit 4 = `16`) binary packet alignment
    characterization: when `FLAG-ETM-AEAD` is set, the 4-byte length is AAD so `pkt_len % bs = 0`
    is required; when clear, cleartext / Encrypt-and-MAC requires `(4 + pkt_len) % bs = 0`.
    Violating the active alignment mode universally rejects with `-6`. -/
theorem ssh_packet_etm_aead_alignment (pkt_len bs : Int) (h_p0 : 0 <= pkt_len) (h_bs : bs = 8 \/ bs = 16) :
    ssh_checked_flag_etm_aead_typed = 16 /\
    (ssh_checked_pkt_aligned_p_typed pkt_len bs true = true <-> pkt_len % bs = 0) /\
    (ssh_checked_pkt_aligned_p_typed pkt_len bs false = true <-> (4 + pkt_len) % bs = 0) /\
    (forall (buf : List Int) (pos end_v ml max_pkt flags : Int),
      ssh_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true ->
      ssh_checked_ssh_flags_valid_p_typed flags = true -> ssh_checked_mac_len_valid_p_typed ml = true ->
      0 <= max_pkt -> max_pkt <= ssh_checked_max_cap_typed -> 5 <= end_v - pos ->
      ssh_checked_read_u32_be_typed buf pos = pkt_len -> pkt_len <= max_pkt ->
      ((ssh_checked_bit_set_p_typed flags 16 = true /\ Ne (pkt_len % bs) 0) \/
       (ssh_checked_bit_set_p_typed flags 16 = false /\ Ne ((4 + pkt_len) % bs) 0)) ->
      ssh_checked_ssh_validate_packet_typed buf pos end_v bs ml max_pkt flags = -6) := by
  have ht : ssh_checked_pkt_aligned_p_typed pkt_len bs true = true <-> pkt_len % bs = 0 := by
    unfold ssh_checked_pkt_aligned_p_typed
    rcases h_bs with rfl | rfl <;> simp only [Int.reduceEq, reduceDIte, Int.fmod_eq_emod, decide_eq_true_eq] <;> omega
  have hf : ssh_checked_pkt_aligned_p_typed pkt_len bs false = true <-> (4 + pkt_len) % bs = 0 := by
    unfold ssh_checked_pkt_aligned_p_typed
    rcases h_bs with rfl | rfl <;> simp only [Bool.false_eq_true, Int.reduceEq, reduceDIte, Int.fmod_eq_emod,
      decide_eq_true_eq] <;> omega
  refine .intro rfl (.intro ht (.intro hf ?_))
  intro buf pos end_v ml max_pkt flags h_b h_f h_ml h_mp0 h_mp1 h_avail h_rd h_le h_mis
  apply ssh_packet_framing_rejects_bad_len_or_align buf pos end_v bs ml max_pkt flags
    h_b h_f ((ssh_block_size_valid_iff bs).2 h_bs) h_ml h_mp0 h_mp1 h_avail (by omega)
  right; rw [h_rd]
  rcases h_mis with h | h
  . rw [h.1]; exact Bool.eq_false_iff.mpr (fun h' => h.2 (ht.1 h'))
  . rw [h.1]; exact Bool.eq_false_iff.mpr (fun h' => h.2 (hf.1 h'))

/-- Universal RFC 4253 s6 binary packet padding/payload soundness:
    if `padding_length < 4`, `padding_length >= packet_length`, or `payload_len < 1`,
    `ssh-validate-packet` universally rejects the packet with `-6`. -/
theorem ssh_packet_framing_rejects_bad_padding (buf : List Int) (pos end_v bs ml max_pkt flags : Int)
    (h_b : ssh_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true)
    (h_f : ssh_checked_ssh_flags_valid_p_typed flags = true) (h_bs : ssh_checked_block_size_valid_p_typed bs = true)
    (h_ml : ssh_checked_mac_len_valid_p_typed ml = true)
    (h_mp0 : 0 <= max_pkt) (h_mp1 : max_pkt <= ssh_checked_max_cap_typed) (h_avail : 5 <= end_v - pos)
    (h_plen_le : ssh_checked_read_u32_be_typed buf pos <= max_pkt)
    (h_plen_ge : 12 <= ssh_checked_read_u32_be_typed buf pos)
    (h_align : ssh_checked_pkt_aligned_p_typed (ssh_checked_read_u32_be_typed buf pos) bs
        (ssh_checked_bit_set_p_typed flags 16) = true) (h_tot0 : 0 <= ssh_checked_add_bounded_typed
        (ssh_checked_add_bounded_typed 4 (ssh_checked_read_u32_be_typed buf pos)) ml)
    (h_tot_le : ssh_checked_add_bounded_typed
        (ssh_checked_add_bounded_typed 4 (ssh_checked_read_u32_be_typed buf pos)) ml <= end_v - pos)
    (h_bad : ssh_checked_get_u8_typed buf (pos + 4) < 4 \/
             ssh_checked_get_u8_typed buf (pos + 4) >= ssh_checked_read_u32_be_typed buf pos \/
             ssh_checked_read_u32_be_typed buf pos - ssh_checked_get_u8_typed buf (pos + 4) - 1 < 1) :
    ssh_checked_ssh_validate_packet_typed buf pos end_v bs ml max_pkt flags = -6 := by
  rw [validate_packet_rc_of_into buf pos end_v bs ml max_pkt flags h_b h_f h_bs h_ml h_mp0 h_mp1]
  unfold ssh_checked_ssh_validate_packet_into_typed
  have hmlen : aI64VecLenTyped ssh_checked_ssh_meta_new_typed = 12 := ssh_meta_new_hygiene.1
  simp only [hmlen, show Not ((12 : Int) < 12) by omega, h_b, h_f, h_bs, h_ml,
             Bool.not_true, Bool.false_eq_true, reduceDIte,
             show Not (max_pkt < 0) by omega,
             show (decide (max_pkt > ssh_checked_max_cap_typed)) = false by
               simp only [decide_eq_false_iff_not]; omega,
             show Not (end_v - pos < 5) by omega,
             show Not (ssh_checked_read_u32_be_typed buf pos > max_pkt) by omega,
             show Not (ssh_checked_read_u32_be_typed buf pos < 12) by omega,
             h_align,
             show Not (ssh_checked_add_bounded_typed
               (ssh_checked_add_bounded_typed 4 (ssh_checked_read_u32_be_typed buf pos)) ml < 0) by omega,
             show Not (ssh_checked_add_bounded_typed
               (ssh_checked_add_bounded_typed 4 (ssh_checked_read_u32_be_typed buf pos)) ml > end_v - pos) by omega]
  by_cases h1 : ssh_checked_get_u8_typed buf (pos + 4) < 4 \/
                ssh_checked_get_u8_typed buf (pos + 4) >= ssh_checked_read_u32_be_typed buf pos
  . have hcond : ((decide (ssh_checked_get_u8_typed buf (pos + 4) < 4)) ||
                  (decide (ssh_checked_get_u8_typed buf (pos + 4) >= ssh_checked_read_u32_be_typed buf
                      pos))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h1
    simp only [hcond, reduceDIte]
    rw [meta_fail_rc_new (-6) (by omega)]
  . have hcond : ((decide (ssh_checked_get_u8_typed buf (pos + 4) < 4)) ||
                  (decide (ssh_checked_get_u8_typed buf (pos + 4) >= ssh_checked_read_u32_be_typed buf
                      pos))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hpay : ssh_checked_read_u32_be_typed buf pos - ssh_checked_get_u8_typed buf (pos + 4) - 1 < 1 := by
      rcases h_bad with hlt | hge | hp
      . exact False.elim (h1 (Or.inl hlt))
      . exact False.elim (h1 (Or.inr hge))
      . exact hp
    simp only [hcond, Bool.false_eq_true, reduceDIte]
    rw [dite_eq_left hpay]
    rw [meta_fail_rc_new (-6) (by omega)]

/-- Universal RFC 4253 s4.2 truncated banner consistency (including CR/LF split at EOF):
    1. `scan-banner-loop` positioned at EOF (`i >= end_v`) with fewer than 255 scanned bytes (`i - pos < 255`)
       returns `-2` for any remaining budget `rem` and regardless of whether `softwareversion` is empty.
    2. A trailing CR (`0x0D`) at EOF (`i + 1 >= end_v`) with total scanned banner bytes `(i + 1) - pos < 255`,
       non-empty `softwareversion` (`sw_len > 0`), and non-empty comment if SP was seen (`c_state != 1`)
       returns `-2` (peer packet split between `\r` and `\n`) from `banner-step`, and also from
       `scan-banner-loop` when the CR lies before EOF (`i < end_v`) and budget remains (`rem > 0`).
    3. A trailing CR at EOF after empty `softwareversion` (`sw_len <= 0`) or empty comment (`c_state = 1`),
       or with `(i + 1) - pos >= 255`, makes `banner-step` return `-5`; a CR followed by any non-LF byte
       (`buf[i+1] != 10`) also makes `banner-step` return `-5` (malformed). -/
theorem ssh_banner_truncated_returns_m2 (buf : List Int) (i pos end_v c_state sw_len rem : Int) (hrem : rem >= 0) :
    (i >= end_v -> i - pos < 255 -> ssh_checked_scan_banner_loop_typed buf i pos end_v c_state sw_len rem hrem = -2) /\
    (ssh_checked_get_u8_typed buf i = 13 -> i + 1 >= end_v -> i + 1 - pos < 255 -> sw_len > 0 -> Ne c_state 1 ->
      ssh_checked_banner_step_typed buf i pos end_v c_state sw_len = -2 /\ (i < end_v -> rem > 0 ->
        ssh_checked_scan_banner_loop_typed buf i pos end_v c_state sw_len rem hrem = -2)) /\
    (ssh_checked_get_u8_typed buf i = 13 -> i + 1 >= end_v -> (i + 1 - pos >= 255 \/ sw_len <= 0 \/ c_state = 1) ->
      ssh_checked_banner_step_typed buf i pos end_v c_state sw_len = -5) /\
    (ssh_checked_get_u8_typed buf i = 13 -> i + 1 < end_v -> Ne (ssh_checked_get_u8_typed buf (i + 1)) 10 ->
      ssh_checked_banner_step_typed buf i pos end_v c_state sw_len = -5) := by
  refine (.intro ?_ (.intro ?_ (.intro ?_ ?_)))
  . intro h_end h_lt255
    rw [ssh_checked_scan_banner_loop_typed]
    simp only [show Not (i - pos >= 255) by omega, h_end, reduceDIte]
  . intro h13 heof hlt hsw hcs
    have hstep : ssh_checked_banner_step_typed buf i pos end_v c_state sw_len = -2 := by
      unfold ssh_checked_banner_step_typed
      have hc : (((decide (i + 1 - pos < 255)) && (decide (sw_len > 0))) && (!decide (c_state = 1))) = true := by
        simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]
        exact (.intro (.intro hlt hsw) hcs)
      simp only [h13, heof, hc, reduceDIte]
    refine (.intro hstep ?_)
    intro hi hr
    rw [ssh_checked_scan_banner_loop_typed]
    simp only [show Not (i - pos >= 255) by omega, show Not (i >= end_v) by omega,
               show Not (rem <= 0) by omega, hstep,
               show Not ((-2 : Int) = 0) by omega, show Not ((-2 : Int) = 1) by omega,
               show Not ((-2 : Int) = 2) by omega, reduceDIte]
  . intro h13 heof hbad
    unfold ssh_checked_banner_step_typed
    have hc : (((decide (i + 1 - pos < 255)) && (decide (sw_len > 0))) && (!decide (c_state = 1))) = false := by
      simp only [Bool.and_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not, decide_eq_true_eq]
      rcases hbad with h1 | h2 | h3
      . exact Or.inl (Or.inl (by omega))
      . exact Or.inl (Or.inr (by omega))
      . exact Or.inr h3
    simp only [h13, heof, hc, Bool.false_eq_true, reduceDIte]
  . intro h13 hlt hne
    unfold ssh_checked_banner_step_typed
    simp only [h13, show Not (i + 1 >= end_v) by omega, hne, decide_false, Bool.not_false, reduceDIte]

/-- Universal RFC 4253 s4.2 banner `softwareversion` hyphen prohibition & empty-comment rejection:
    - Byte `45` (`'-'`) is universally forbidden in `softwareversion` (`banner-step` returns `-5`)
      and universally permitted in `comments` after SP (`banner-step` returns `2`).
    - Empty `comments` after SP (`c-state = 1` followed by `\r\n`) is universally rejected (`-5`).
    - `all-sw-char?` universally returns `false` (and `ssh-encode-banner-check` returns `-14`)
      whenever `softwareversion` contains byte `45` (`'-'`). -/
theorem ssh_banner_softwareversion_forbids_hyphen (buf : List Int) (i pos end_v c_state sw_len : Int) :
    ssh_checked_sw_char_p_typed 45 = false /\ ssh_checked_ascii_print_p_typed 45 = true /\
    (ssh_checked_get_u8_typed buf i = 45 -> ssh_checked_banner_step_typed buf i pos end_v 0 sw_len = -5) /\
    (ssh_checked_get_u8_typed buf i = 45 -> c_state > 0 ->
      ssh_checked_banner_step_typed buf i pos end_v c_state sw_len = 2) /\
    (ssh_checked_get_u8_typed buf i = 13 -> i + 1 < end_v -> ssh_checked_get_u8_typed buf (i + 1) = 10 ->
      i + 2 - pos <= 255 -> sw_len > 0 -> ssh_checked_banner_step_typed buf i pos end_v 1 sw_len = -5) /\
    (forall (sw : List Int) (sw_pos sw_len_e k : Int), 0 <= k -> k < sw_len_e ->
      ssh_checked_get_u8_typed sw (sw_pos + k) = 45 -> ssh_checked_all_sw_char_p_typed sw sw_pos sw_len_e = false) := by
  have hall : forall (sw : List Int) (n : Nat) (p end_s rem k : Int) (hrem : rem >= 0),
      rem.toNat = n -> 0 <= k -> p + k < end_s ->
      ssh_checked_get_u8_typed sw (p + k) = 45 ->
      ssh_checked_all_ascii_loop_typed sw p end_s 33 true rem hrem = false := by
    intro sw n
    induction n with
    | zero =>
      intro p end_s rem k hrem htn hk hlt _
      rw [ssh_checked_all_ascii_loop_typed]
      simp only [show Not (p >= end_s) by omega, show rem <= 0 by omega, reduceDIte]
    | succ m ih =>
      intro p end_s rem k hrem htn hk hlt h45
      rw [ssh_checked_all_ascii_loop_typed]
      simp only [show Not (p >= end_s) by omega, show Not (rem <= 0) by omega, reduceDIte]
      by_cases hk0 : k = 0
      . subst hk0
        have hb : ssh_checked_get_u8_typed sw p = 45 := by rw [show p = p + 0 by omega]; exact h45
        simp only [hb, decide_true, Bool.not_true, Bool.or_self, Bool.and_false, Bool.false_eq_true, reduceDIte]
      . split
        . have h45' : ssh_checked_get_u8_typed sw (p + 1 + (k - 1)) = 45 := by
            rw [show p + 1 + (k - 1) = p + k by omega]; exact h45
          exact ih (p + 1) end_s (rem - 1) (k - 1) (by omega) (by omega) (by omega) (by omega) h45'
        . rfl
  refine (.intro (by decide) (.intro (by decide) (.intro ?_ (.intro ?_ (.intro ?_ ?_)))))
  . intro h45
    unfold ssh_checked_banner_step_typed ssh_checked_sw_char_p_typed
    simp only [h45, show Not ((45 : Int) = 13) by omega, show Not ((45 : Int) = 10) by omega,
               show Not ((0 : Int) > 0) by omega, show Not ((45 : Int) = 32) by omega,
               decide_true, Bool.not_true, Bool.and_false, Bool.false_eq_true, reduceDIte]
  . intro h45 hcs
    unfold ssh_checked_banner_step_typed ssh_checked_ascii_print_p_typed
    simp only [h45, show Not ((45 : Int) = 13) by omega, show Not ((45 : Int) = 10) by omega,
               hcs, show (45 : Int) >= 32 by omega, show (45 : Int) <= 126 by omega,
               decide_true, Bool.and_self, reduceDIte]
  . intro h13 hlt h10 h255 hsw
    unfold ssh_checked_banner_step_typed
    simp only [h13, show Not (i + 1 >= end_v) by omega, h10, decide_true, Bool.not_true,
               Bool.false_eq_true, show Not (i + 2 - pos > 255) by omega,
               show Not (sw_len <= 0) by omega, reduceDIte]
  . intro sw sw_pos sw_len_e k hk0 hk1 h45
    unfold ssh_checked_all_sw_char_p_typed
    simp only [show Not (sw_len_e < 0) by omega, reduceDIte]
    exact hall sw sw_len_e.toNat sw_pos (sw_pos + sw_len_e) sw_len_e k (by omega) rfl hk0 (by omega) h45

private theorem match_alg_len_ne (buf : List Int) (p n : Int) :
    (ssh_checked_match_ed25519_p_typed buf p n = true -> n = 11) /\
    (ssh_checked_match_ecdsa_p256_p_typed buf p n = true -> n = 19) /\
    (ssh_checked_match_ssh_rsa_p_typed buf p n = true -> n = 7) /\
    (ssh_checked_match_rsa_sha2_p_typed buf p n = true -> n = 12) := by
  refine (.intro ?_ (.intro ?_ (.intro ?_ ?_)))
  . intro h; unfold ssh_checked_match_ed25519_p_typed at h
    by_cases hn : n = 11
    . exact hn
    . simp only [hn, reduceDIte, Bool.false_eq_true] at h
  . intro h; unfold ssh_checked_match_ecdsa_p256_p_typed at h
    by_cases hn : n = 19
    . exact hn
    . simp only [hn, reduceDIte, Bool.false_eq_true] at h
  . intro h; unfold ssh_checked_match_ssh_rsa_p_typed at h
    by_cases hn : n = 7
    . exact hn
    . simp only [hn, reduceDIte, Bool.false_eq_true] at h
  . intro h; unfold ssh_checked_match_rsa_sha2_p_typed at h
    by_cases hn : n = 12
    . exact hn
    . simp only [hn, reduceDIte, Bool.false_eq_true] at h

/-- Universal RFC 8332 s3 public-key format classifier soundness:
    `"ssh-rsa"` public-key blobs are accepted unconditionally (independent of `flags`),
    while signature-only `"rsa-sha2-256"` / `"rsa-sha2-512"` headers are universally
    rejected with `-12` by both `classify-pubkey-alg` and `ssh-validate-pubkey`. -/
theorem ssh_pubkey_accepts_ssh_rsa_rejects_rsa_sha2 (buf : List Int) (p n : Int) :
    (ssh_checked_match_ssh_rsa_p_typed buf p n = true -> ssh_checked_classify_pubkey_alg_typed buf p n = 3) /\
    (ssh_checked_match_rsa_sha2_p_typed buf p n = true -> ssh_checked_classify_pubkey_alg_typed buf p n = -12) /\
    (forall (pos end_v flags : Int), ssh_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true ->
      ssh_checked_ssh_flags_valid_p_typed flags = true -> Ne pos end_v ->
      ssh_checked_read_wire_str_len_typed buf pos end_v = n -> 0 <= n ->
      ssh_checked_match_rsa_sha2_p_typed buf (pos + 4) n = true ->
      ssh_checked_ssh_validate_pubkey_typed buf pos end_v flags = -12) := by
  have h1 : ssh_checked_match_ssh_rsa_p_typed buf p n = true ->
      ssh_checked_classify_pubkey_alg_typed buf p n = 3 := by
    intro h
    have hn : n = 7 := (match_alg_len_ne buf p n).2.2.1 h
    have hne1 : ssh_checked_match_ed25519_p_typed buf p n = false :=
      Bool.eq_false_iff.mpr (fun he => by have := (match_alg_len_ne buf p n).1 he; omega)
    have hne2 : ssh_checked_match_ecdsa_p256_p_typed buf p n = false :=
      Bool.eq_false_iff.mpr (fun he => by have := (match_alg_len_ne buf p n).2.1 he; omega)
    unfold ssh_checked_classify_pubkey_alg_typed
    simp only [hne1, hne2, h, Bool.false_eq_true, reduceDIte]
  have h2 : forall (q : Int), ssh_checked_match_rsa_sha2_p_typed buf q n = true ->
      ssh_checked_classify_pubkey_alg_typed buf q n = -12 := by
    intro q h
    have hn : n = 12 := (match_alg_len_ne buf q n).2.2.2 h
    have hne1 : ssh_checked_match_ed25519_p_typed buf q n = false :=
      Bool.eq_false_iff.mpr (fun he => by have := (match_alg_len_ne buf q n).1 he; omega)
    have hne2 : ssh_checked_match_ecdsa_p256_p_typed buf q n = false :=
      Bool.eq_false_iff.mpr (fun he => by have := (match_alg_len_ne buf q n).2.1 he; omega)
    have hne3 : ssh_checked_match_ssh_rsa_p_typed buf q n = false :=
      Bool.eq_false_iff.mpr (fun he => by have := (match_alg_len_ne buf q n).2.2.1 he; omega)
    unfold ssh_checked_classify_pubkey_alg_typed
    simp only [hne1, hne2, hne3, Bool.false_eq_true, reduceDIte]
  refine (.intro h1 (.intro (h2 p) ?_))
  intro pos end_v flags hb hf hne hrd hn0 hm
  unfold ssh_checked_ssh_validate_pubkey_typed ssh_checked_ssh_validate_pubkey_into_typed
  have hmlen : aI64VecLenTyped ssh_checked_ssh_meta_new_typed = 12 := ssh_meta_new_hygiene.1
  simp only [hb, hf, Bool.not_true, Bool.false_eq_true, reduceDIte, hmlen,
             show Not ((12 : Int) < 12) by omega, hne, hrd, show Not (n < 0) by omega,
             h2 (pos + 4) hm, show Not ((-12 : Int) = 1) by omega,
             show Not ((-12 : Int) = 2) by omega, show Not ((-12 : Int) = 3) by omega]
  rw [meta_fail_rc_new (-12) (by omega)]

/-- Universal RFC 8332 s3 signature algorithm classifier soundness:
    `"rsa-sha2-256"` and `"rsa-sha2-512"` signatures are accepted unconditionally,
    while legacy SHA-1 `"ssh-rsa"` signatures are accepted ONLY when `FLAG-ALLOW-SHA1-RSA`
    (bit 3 = `8`) is set and universally rejected with `-12` otherwise. -/
theorem ssh_sig_rejects_legacy_ssh_rsa_without_flag (buf : List Int) (p n flags : Int) :
    (ssh_checked_match_rsa_sha2_p_typed buf p n = true -> ssh_checked_classify_sig_alg_typed buf p n flags = 3) /\
    (ssh_checked_match_ssh_rsa_p_typed buf p n = true -> (ssh_checked_bit_set_p_typed flags 8 = true ->
        ssh_checked_classify_sig_alg_typed buf p n flags = 3) /\ (ssh_checked_bit_set_p_typed flags 8 = false ->
        ssh_checked_classify_sig_alg_typed buf p n flags = -12)) /\ (forall (pos end_v : Int),
      ssh_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true ->
      ssh_checked_ssh_flags_valid_p_typed flags = true -> ssh_checked_bit_set_p_typed flags 8 = false -> Ne pos end_v ->
      ssh_checked_read_wire_str_len_typed buf pos end_v = n -> 0 <= n ->
      ssh_checked_match_ssh_rsa_p_typed buf (pos + 4) n = true ->
      ssh_checked_ssh_validate_sig_typed buf pos end_v flags = -12) := by
  have h1 : ssh_checked_match_rsa_sha2_p_typed buf p n = true ->
      ssh_checked_classify_sig_alg_typed buf p n flags = 3 := by
    intro h
    have hn : n = 12 := (match_alg_len_ne buf p n).2.2.2 h
    have hne1 : ssh_checked_match_ed25519_p_typed buf p n = false :=
      Bool.eq_false_iff.mpr (fun he => by have := (match_alg_len_ne buf p n).1 he; omega)
    have hne2 : ssh_checked_match_ecdsa_p256_p_typed buf p n = false :=
      Bool.eq_false_iff.mpr (fun he => by have := (match_alg_len_ne buf p n).2.1 he; omega)
    unfold ssh_checked_classify_sig_alg_typed
    simp only [hne1, hne2, h, Bool.false_eq_true, reduceDIte]
  have h2 : forall (q : Int), ssh_checked_match_ssh_rsa_p_typed buf q n = true ->
      (ssh_checked_bit_set_p_typed flags 8 = true ->
        ssh_checked_classify_sig_alg_typed buf q n flags = 3) /\
      (ssh_checked_bit_set_p_typed flags 8 = false ->
        ssh_checked_classify_sig_alg_typed buf q n flags = -12) := by
    intro q h
    have hn : n = 7 := (match_alg_len_ne buf q n).2.2.1 h
    have hne1 : ssh_checked_match_ed25519_p_typed buf q n = false :=
      Bool.eq_false_iff.mpr (fun he => by have := (match_alg_len_ne buf q n).1 he; omega)
    have hne2 : ssh_checked_match_ecdsa_p256_p_typed buf q n = false :=
      Bool.eq_false_iff.mpr (fun he => by have := (match_alg_len_ne buf q n).2.1 he; omega)
    have hne3 : ssh_checked_match_rsa_sha2_p_typed buf q n = false :=
      Bool.eq_false_iff.mpr (fun he => by have := (match_alg_len_ne buf q n).2.2.2 he; omega)
    constructor
    . intro hf8; unfold ssh_checked_classify_sig_alg_typed
      simp only [hne1, hne2, hne3, h, hf8, Bool.false_eq_true, reduceDIte]
    . intro hf8; unfold ssh_checked_classify_sig_alg_typed
      simp only [hne1, hne2, hne3, h, hf8, Bool.false_eq_true, reduceDIte]
  refine (.intro h1 (.intro (h2 p) ?_))
  intro pos end_v hb hf hf8 hne hrd hn0 hm
  unfold ssh_checked_ssh_validate_sig_typed ssh_checked_ssh_validate_sig_into_typed
  have hmlen : aI64VecLenTyped ssh_checked_ssh_meta_new_typed = 12 := ssh_meta_new_hygiene.1
  simp only [hb, hf, Bool.not_true, Bool.false_eq_true, reduceDIte, hmlen,
             show Not ((12 : Int) < 12) by omega, hne, hrd, show Not (n < 0) by omega,
             (h2 (pos + 4) hm).2 hf8, show Not ((-12 : Int) = 1) by omega,
             show Not ((-12 : Int) = 2) by omega, show Not ((-12 : Int) = 3) by omega]
  exact meta_fail_rc_new (-12) (by omega)

/-- Universal `"none"` cipher/MAC downgrade impossibility in KEXINIT name-lists 2..5:
    whenever `FLAG-ALLOW-NONE-ALG` (bit 2) is clear and a non-empty name-list at index
    `idx in {2, 3, 4, 5}` (enc-c2s, enc-s2c, mac-c2s, mac-s2c) records `"none"` in its
    scanned `none_mask`, `validate-namelist-at` universally rejects it with `-10`. -/
theorem ssh_none_alg_downgrade_impossible (buf : List Int) (cur end_v idx flags kf nm : Int)
    (h_idx : 2 <= idx /\ idx <= 5) (h_no_none : ssh_checked_bit_set_p_typed flags 2 = false)
    (h_avail : 4 <= end_v - cur) (h_n_pos : 0 < ssh_checked_read_u32_be_typed buf cur)
    (h_n_le : ssh_checked_read_u32_be_typed buf cur <= end_v - cur - 4)
    (h_st_nn : 0 <= ssh_checked_scan_namelist_loop_typed buf (cur + 4)
        (cur + 4 + ssh_checked_read_u32_be_typed buf cur) (cur + 4) 0 idx kf nm (ssh_checked_read_u32_be_typed buf cur))
    (h_none_set : ssh_checked_bit_set_p_typed (Int.fdiv (ssh_checked_scan_namelist_loop_typed buf (cur + 4)
          (cur + 4 + ssh_checked_read_u32_be_typed buf cur) (cur + 4) 0 idx kf nm
          (ssh_checked_read_u32_be_typed buf cur)) 64) (ssh_checked_none_bit_for_list_typed idx) = true) :
    ssh_checked_validate_namelist_at_typed buf cur end_v idx flags kf nm = -10 := by
  unfold ssh_checked_validate_namelist_at_typed
  have h_nb_pos : 0 < ssh_checked_none_bit_for_list_typed idx := by
    have : idx = 2 \/ idx = 3 \/ idx = 4 \/ idx = 5 := by omega
    rcases this with rfl | rfl | rfl | rfl <;> decide
  simp only [show Not (end_v - cur < 4) by omega,
             show ((decide (ssh_checked_read_u32_be_typed buf cur < 0)) ||
                   (decide (ssh_checked_read_u32_be_typed buf cur > end_v - cur - 4))) = false by
               simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
             show Not (ssh_checked_read_u32_be_typed buf cur = 0) by omega,
             show Not (ssh_checked_scan_namelist_loop_typed buf (cur + 4)
               (cur + 4 + ssh_checked_read_u32_be_typed buf cur) (cur + 4) 0 idx kf nm
               (ssh_checked_read_u32_be_typed buf cur) < 0) by omega,
             show ssh_checked_none_bit_for_list_typed idx > 0 by omega,
             h_none_set, h_no_none, Bool.not_false, Bool.false_eq_true, reduceDIte]

private theorem set_bit_sets_bit (nm b : Int) (hnm : 0 <= nm /\ nm < 16) (hb : b = 1 \/ b = 2 \/ b = 4 \/ b = 8) :
    0 <= ssh_checked_set_bit_typed nm b /\ ssh_checked_set_bit_typed nm b < 16 /\
    ssh_checked_bit_set_p_typed (ssh_checked_set_bit_typed nm b) b = true := by
  unfold ssh_checked_set_bit_typed ssh_checked_bit_set_p_typed
  rcases hb with rfl | rfl | rfl | rfl <;>
  . simp only [show Not ((2 : Int) = 1) by omega, show Not ((4 : Int) = 1) by omega,
               show Not ((4 : Int) = 2) by omega, show Not ((8 : Int) = 1) by omega,
               show Not ((8 : Int) = 2) by omega, show Not ((8 : Int) = 4) by omega,
               reduceDIte, Int.fdiv_eq_ediv, Int.fmod_eq_emod, decide_eq_true_eq]
    simp only [show (0 : Int) <= 2 by omega, show (0 : Int) <= 4 by omega, show (0 : Int) <= 8 by omega,
               true_or, reduceIte, Int.sub_zero, Int.add_zero]
    refine (.intro ?_ (.intro ?_ ?_)) <;> (split <;> omega)

private theorem none_bit_mem (idx : Int) (h_idx : 2 <= idx /\ idx <= 5) : ssh_checked_none_bit_for_list_typed idx = 1 \/
    ssh_checked_none_bit_for_list_typed idx = 2 \/ ssh_checked_none_bit_for_list_typed idx = 4 \/
    ssh_checked_none_bit_for_list_typed idx = 8 := by
  have : idx = 2 \/ idx = 3 \/ idx = 4 \/ idx = 5 := by omega
  rcases this with rfl | rfl | rfl | rfl
  . exact Or.inl rfl
  . exact Or.inr (Or.inl rfl)
  . exact Or.inr (Or.inr (Or.inl rfl))
  . exact Or.inr (Or.inr (Or.inr rfl))

private theorem finish_tok_bounds_and_mono (buf : List Int) (ts tl idx kf nm : Int)
    (h_idx : 2 <= idx /\ idx <= 5) (h_kf : 0 <= kf /\ kf < 64) (h_nm : 0 <= nm /\ nm < 16) :
    let st := ssh_checked_finish_namelist_tok_typed buf ts tl idx kf nm
    (0 <= st -> 0 <= Int.fmod st 64 /\ Int.fmod st 64 < 64 /\ 0 <= Int.fdiv st 64 /\ Int.fdiv st 64 < 16 /\
      (ssh_checked_bit_set_p_typed nm (ssh_checked_none_bit_for_list_typed idx) = true ->
        ssh_checked_bit_set_p_typed (Int.fdiv st 64) (ssh_checked_none_bit_for_list_typed idx) = true)) := by
  dsimp only
  intro hnn
  unfold ssh_checked_finish_namelist_tok_typed at hnn |-
  by_cases hbad : tl <= 0 \/ tl > 64
  . have hb : ((decide (tl <= 0)) || (decide (tl > 64))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
    simp only [hb, reduceDIte] at hnn; omega
  . have hb : ((decide (tl <= 0)) || (decide (tl > 64))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hb, Bool.false_eq_true, show Not (idx = 0) by omega,
               show idx >= 2 by omega, show idx <= 5 by omega, reduceDIte] at hnn |-
    by_cases hm : ssh_checked_match_none_p_typed buf ts tl = true
    . simp only [hm, reduceDIte]
      unfold ssh_checked_pack_kex_state_typed
      have hnb := none_bit_mem idx h_idx
      have (.intro hs0 (.intro hs1 hs2)) := set_bit_sets_bit nm (ssh_checked_none_bit_for_list_typed idx) h_nm hnb
      have hmod : Int.fmod (kf + ssh_checked_set_bit_typed nm (ssh_checked_none_bit_for_list_typed idx) *
          64) 64 = kf := by
        rw [Int.fmod_eq_emod]; omega
      have hdiv : Int.fdiv (kf + ssh_checked_set_bit_typed nm (ssh_checked_none_bit_for_list_typed idx) * 64) 64 =
          ssh_checked_set_bit_typed nm (ssh_checked_none_bit_for_list_typed idx) := by
        rw [Int.fdiv_eq_ediv]; omega
      rw [hmod, hdiv]
      exact (.intro h_kf.1 (.intro h_kf.2 (.intro hs0 (.intro hs1 (fun _ => hs2)))))
    . simp only [hm, Bool.false_eq_true, reduceDIte]
      unfold ssh_checked_pack_kex_state_typed
      have hmod : Int.fmod (kf + nm * 64) 64 = kf := by rw [Int.fmod_eq_emod]; omega
      have hdiv : Int.fdiv (kf + nm * 64) 64 = nm := by rw [Int.fdiv_eq_ediv]; omega
      rw [hmod, hdiv]
      exact (.intro h_kf.1 (.intro h_kf.2 (.intro h_nm.1 (.intro h_nm.2 (fun hset => hset)))))

/-- Universal `"none"` token detection: in cipher/MAC lists `idx in {2, 3, 4, 5}`,
    whenever `match-none?` matches a token, `finish-namelist-tok` sets that list's
    dedicated bit in `none_mask`. -/
theorem ssh_finish_namelist_tok_marks_none (buf : List Int) (ts tl idx kf nm : Int) (h_idx : 2 <= idx /\ idx <= 5)
    (h_tl : 1 <= tl /\ tl <= 64) (h_kf : 0 <= kf /\ kf < 64) (h_nm : 0 <= nm /\ nm < 16)
    (h_match : ssh_checked_match_none_p_typed buf ts tl = true) :
    let st := ssh_checked_finish_namelist_tok_typed buf ts tl idx kf nm
    0 <= st /\ ssh_checked_bit_set_p_typed (Int.fdiv st 64) (ssh_checked_none_bit_for_list_typed idx) = true := by
  dsimp only
  unfold ssh_checked_finish_namelist_tok_typed
  simp only [show ((decide (tl <= 0)) || (decide (tl > 64))) = false by
               simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
             show Not (idx = 0) by omega,
             show idx >= 2 by omega, show idx <= 5 by omega,
             h_match, Bool.false_eq_true, reduceDIte]
  unfold ssh_checked_pack_kex_state_typed
  have (.intro h0 (.intro _ h2)) := set_bit_sets_bit nm (ssh_checked_none_bit_for_list_typed idx) h_nm (none_bit_mem
      idx h_idx)
  have hdiv : Int.fdiv (kf + ssh_checked_set_bit_typed nm (ssh_checked_none_bit_for_list_typed idx) * 64) 64 =
      ssh_checked_set_bit_typed nm (ssh_checked_none_bit_for_list_typed idx) := by
    rw [Int.fdiv_eq_ediv]; omega
  exact (.intro (by omega) (by rw [hdiv]; exact h2))

private theorem scan_namelist_loop_mono (buf : List Int) (idx : Int) (h_idx : 2 <= idx /\ idx <= 5) :
    forall (n : Nat) (i end_v ts tl kf nm rem : Int) (hrem : rem >= 0),
      rem.toNat = n -> 0 <= kf /\ kf < 64 -> 0 <= nm /\ nm < 16 ->
      ssh_checked_bit_set_p_typed nm (ssh_checked_none_bit_for_list_typed idx) = true ->
      0 <= ssh_checked_scan_namelist_loop_typed buf i end_v ts tl idx kf nm rem hrem -> ssh_checked_bit_set_p_typed
        (Int.fdiv (ssh_checked_scan_namelist_loop_typed buf i end_v ts tl idx kf nm rem hrem) 64)
        (ssh_checked_none_bit_for_list_typed idx) = true := by
  intro n
  induction n with
  | zero =>
    intro i end_v ts tl kf nm rem hrem htn hkf hnm hset hnn
    rw [ssh_checked_scan_namelist_loop_typed] at hnn |-
    by_cases hge : i >= end_v
    . simp only [hge, reduceDIte] at hnn |-
      exact (finish_tok_bounds_and_mono buf ts tl idx kf nm h_idx hkf hnm hnn).2.2.2.2 hset
    . simp only [hge, show rem <= 0 by omega, reduceDIte] at hnn; omega
  | succ k ih =>
    intro i end_v ts tl kf nm rem hrem htn hkf hnm hset hnn
    rw [ssh_checked_scan_namelist_loop_typed] at hnn |-
    by_cases hge : i >= end_v
    . simp only [hge, reduceDIte] at hnn |-
      exact (finish_tok_bounds_and_mono buf ts tl idx kf nm h_idx hkf hnm hnn).2.2.2.2 hset
    . simp only [hge, show Not (rem <= 0) by omega, reduceDIte] at hnn |-
      by_cases hc : ssh_checked_get_u8_typed buf i = 44
      . simp only [hc, reduceDIte] at hnn |-
        by_cases hst : ssh_checked_finish_namelist_tok_typed buf ts tl idx kf nm < 0
        . simp only [hst, reduceDIte] at hnn; omega
        . simp only [hst, reduceDIte] at hnn |-
          have hst0 : 0 <= ssh_checked_finish_namelist_tok_typed buf ts tl idx kf nm := by omega
          have (.intro hk0 (.intro hk1 (.intro hn0 (.intro hn1
              hmono)))) := finish_tok_bounds_and_mono buf ts tl idx kf nm h_idx hkf hnm hst0
          exact ih (i + 1) end_v (i + 1) 0 _ _ (rem - 1) (by omega) (by omega) (.intro hk0 hk1) (.intro hn0
              hn1) (hmono hset) hnn
      . simp only [hc, reduceDIte] at hnn |-
        by_cases hch : (ssh_checked_namelist_char_p_typed (ssh_checked_get_u8_typed buf i) && decide (tl < 64)) = true
        . simp only [hch, reduceDIte] at hnn |-
          exact ih (i + 1) end_v ts (tl + 1) kf nm (rem - 1) (by omega) (by omega) hkf hnm hset hnn
        . simp only [hch, Bool.false_eq_true, reduceDIte] at hnn; omega

/-- Universal name-list scanner `"none"` detection theorem (linking `scan-namelist-loop`
    all the way through `validate-namelist-at` with zero assumed `h_none_set` hypothesis):
    1. Once `none_mask` records list `idx`'s bit, `scan-namelist-loop` monotonically preserves it.
    2. Whenever `scan-namelist-loop` reaches a token boundary (`i >= end_v` or comma `','`)
       whose token matches `"none"`, any non-negative scan result has list `idx`'s bit set.
    3. For any KEXINIT cipher/MAC list `idx in {2..5}` whose wire string is `"none"`,
       `validate-namelist-at` with `FLAG-ALLOW-NONE-ALG` clear universally returns `-10`. -/
theorem ssh_scan_nl_detects_none (buf : List Int) (idx : Int) (h_idx : 2 <= idx /\ idx <= 5) :
    (forall (i end_v ts tl kf nm rem : Int) (hrem : rem >= 0), 0 <= kf /\ kf < 64 -> 0 <= nm /\ nm < 16 ->
      ssh_checked_bit_set_p_typed nm (ssh_checked_none_bit_for_list_typed idx) = true ->
      0 <= ssh_checked_scan_namelist_loop_typed buf i end_v ts tl idx kf nm rem hrem -> ssh_checked_bit_set_p_typed
        (Int.fdiv (ssh_checked_scan_namelist_loop_typed buf i end_v ts tl idx kf nm rem hrem) 64)
        (ssh_checked_none_bit_for_list_typed idx) = true) /\ (forall (i end_v ts tl kf nm rem : Int) (hrem : rem >= 0),
      0 <= kf /\ kf < 64 -> 0 <= nm /\ nm < 16 -> 1 <= tl /\ tl <= 64 ->
      ssh_checked_match_none_p_typed buf ts tl = true ->
      (i >= end_v \/ (i < end_v /\ rem > 0 /\ ssh_checked_get_u8_typed buf i = 44)) ->
      0 <= ssh_checked_scan_namelist_loop_typed buf i end_v ts tl idx kf nm rem hrem -> ssh_checked_bit_set_p_typed
        (Int.fdiv (ssh_checked_scan_namelist_loop_typed buf i end_v ts tl idx kf nm rem hrem) 64)
        (ssh_checked_none_bit_for_list_typed idx) = true) /\ (forall (cur end_v flags kf nm : Int),
      0 <= kf /\ kf < 64 -> 0 <= nm /\ nm < 16 -> ssh_checked_bit_set_p_typed flags 2 = false -> 4 <= end_v - cur ->
      ssh_checked_read_u32_be_typed buf cur = 4 -> 4 <= end_v - cur - 4 ->
      ssh_checked_match_none_p_typed buf (cur + 4) 4 = true ->
      ssh_checked_validate_namelist_at_typed buf cur end_v idx flags kf nm = -10) := by
  refine (.intro ?_ (.intro ?_ ?_))
  . intro i end_v ts tl kf nm rem hrem hkf hnm hset hnn
    exact scan_namelist_loop_mono buf idx h_idx rem.toNat i end_v ts tl kf nm rem hrem rfl hkf hnm hset hnn
  . intro i end_v ts tl kf nm rem hrem hkf hnm htl hm hbd hnn
    have (.intro hst0 hbit) := ssh_finish_namelist_tok_marks_none buf ts tl idx kf nm h_idx htl hkf hnm hm
    rw [ssh_checked_scan_namelist_loop_typed] at hnn |-
    rcases hbd with hge | hbd
    . simp only [hge, reduceDIte] at hnn |-
      exact hbit
    . have (.intro hlt (.intro hrm hc)) := hbd
      simp only [show Not (i >= end_v) by omega, show Not (rem <= 0) by omega, hc,
                 show Not (ssh_checked_finish_namelist_tok_typed buf ts tl idx kf nm < 0) by omega,
                 reduceDIte] at hnn |-
      have (.intro hk0 (.intro hk1 (.intro hn0 (.intro hn1
          _)))) := finish_tok_bounds_and_mono buf ts tl idx kf nm h_idx hkf hnm hst0
      exact scan_namelist_loop_mono buf idx h_idx (rem - 1).toNat (i + 1) end_v (i + 1) 0 _ _ (rem - 1)
        (by omega) rfl (.intro hk0 hk1) (.intro hn0 hn1) hbit hnn
  . intro cur end_v flags kf nm hkf hnm hf2 hav hrd hle hm
    have hbytes : ssh_checked_get_u8_typed buf (cur + 4) = 110 /\
                  ssh_checked_get_u8_typed buf (cur + 4 + 1) = 111 /\
                  ssh_checked_get_u8_typed buf (cur + 4 + 2) = 110 /\
                  ssh_checked_get_u8_typed buf (cur + 4 + 3) = 101 := by
      unfold ssh_checked_match_none_p_typed at hm
      simp only [reduceDIte] at hm
      by_cases h0 : ssh_checked_get_u8_typed buf (cur + 4) = 110
      . simp only [h0, reduceDIte] at hm
        by_cases h1 : ssh_checked_get_u8_typed buf (cur + 4 + 1) = 111
        . simp only [h1, reduceDIte] at hm
          by_cases h2 : ssh_checked_get_u8_typed buf (cur + 4 + 2) = 110
          . simp only [h2, reduceDIte, decide_eq_true_eq] at hm
            exact (.intro h0 (.intro h1 (.intro h2 hm)))
          . simp only [h2, reduceDIte, Bool.false_eq_true] at hm
        . simp only [h1, reduceDIte, Bool.false_eq_true] at hm
      . simp only [h0, reduceDIte, Bool.false_eq_true] at hm
    have hstep : ssh_checked_scan_namelist_loop_typed buf (cur + 4) (cur + 4 + 4) (cur + 4) 0 idx kf nm 4 (by omega) =
        ssh_checked_finish_namelist_tok_typed buf (cur + 4) 4 idx kf nm := by
      rw [ssh_checked_scan_namelist_loop_typed]
      simp only [show Not (cur + 4 >= cur + 4 + 4) by omega, show Not ((4 : Int) <= 0) by omega,
                 hbytes.1, show Not ((110 : Int) = 44) by omega, ssh_checked_namelist_char_p_typed,
                 show (110 : Int) >= 33 by omega, show (110 : Int) <= 126 by omega,
                 show (0 : Int) < 64 by omega, decide_true, decide_false, Bool.not_false, Bool.and_self, reduceDIte]
      rw [ssh_checked_scan_namelist_loop_typed]
      simp only [show Not (cur + 4 + 1 >= cur + 4 + 4) by omega, show Not ((4 - 1 : Int) <= 0) by omega,
                 hbytes.2.1, show Not ((111 : Int) = 44) by omega, ssh_checked_namelist_char_p_typed,
                 show (111 : Int) >= 33 by omega, show (111 : Int) <= 126 by omega,
                 show (0 + 1 : Int) < 64 by omega, decide_true, decide_false, Bool.not_false, Bool.and_self, reduceDIte]
      rw [ssh_checked_scan_namelist_loop_typed]
      have h2eq : cur + 4 + 1 + 1 = cur + 4 + 2 := by omega
      simp only [h2eq, show Not (cur + 4 + 2 >= cur + 4 + 4) by omega, show Not ((4 - 1 - 1 : Int) <= 0) by omega,
                 hbytes.2.2.1, show Not ((110 : Int) = 44) by omega, ssh_checked_namelist_char_p_typed,
                 show (110 : Int) >= 33 by omega, show (110 : Int) <= 126 by omega,
                 show (0 + 1 + 1 :
                     Int) < 64 by omega, decide_true, decide_false, Bool.not_false, Bool.and_self, reduceDIte]
      rw [ssh_checked_scan_namelist_loop_typed]
      have h3eq : cur + 4 + 2 + 1 = cur + 4 + 3 := by omega
      simp only [h3eq, show Not (cur + 4 + 3 >= cur + 4 + 4) by omega, show Not ((4 - 1 - 1 - 1 : Int) <= 0) by omega,
                 hbytes.2.2.2, show Not ((101 : Int) = 44) by omega, ssh_checked_namelist_char_p_typed,
                 show (101 : Int) >= 33 by omega, show (101 : Int) <= 126 by omega,
                 show (0 + 1 + 1 + 1 :
                     Int) < 64 by omega, decide_true, decide_false, Bool.not_false, Bool.and_self, reduceDIte]
      rw [ssh_checked_scan_namelist_loop_typed]
      simp only [show cur + 4 + 3 + 1 >= cur + 4 + 4 by omega, show (0 + 1 + 1 + 1 + 1 : Int) = 4 by omega, reduceDIte]
    have (.intro hst0 hbit) := ssh_finish_namelist_tok_marks_none buf (cur + 4) 4 idx kf nm h_idx (by omega) hkf hnm hm
    unfold ssh_checked_validate_namelist_at_typed
    have h_nb_pos : 0 < ssh_checked_none_bit_for_list_typed idx := by
      have : idx = 2 \/ idx = 3 \/ idx = 4 \/ idx = 5 := by omega
      rcases this with rfl | rfl | rfl | rfl <;> decide
    simp only [show Not (end_v - cur < 4) by omega, hrd,
               show ((decide ((4 : Int) < 0)) || (decide ((4 : Int) > end_v - cur - 4))) = false by
                 simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
               show Not ((4 : Int) = 0) by omega, hstep,
               show Not (ssh_checked_finish_namelist_tok_typed buf (cur + 4) 4 idx kf nm < 0) by omega,
               show ssh_checked_none_bit_for_list_typed idx > 0 by omega,
               hbit, hf2, Bool.not_false, Bool.false_eq_true, reduceDIte]

/-- Universal RFC 4251 s5 canonical `mpint` non-malleability:
    any non-minimal encoding (oversized length `> max_cap` -- even on a tiny buffer with no
    `h_mlen_le` requirement! -- zero in strictly-positive mode 2, non-minimal zero `[0x00]`,
    redundant leading `0x00` before `< 0x80`, redundant leading `0xFF` before `>= 0x80`, or
    negative value in non-negative/positive modes `1..2`) is universally rejected with `-11`. -/
theorem ssh_mpint_canonical_rejects_non_minimal (buf : List Int) (pos end_v mode : Int)
    (h_b : ssh_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true) (h_m0 : 0 <= mode) (h_m1 : mode <= 2)
    (h_avail : 4 <= end_v - pos) (h_bad : ssh_checked_read_u32_be_typed buf pos > ssh_checked_max_cap_typed \/
      (ssh_checked_read_u32_be_typed buf pos <= end_v - pos - 4 /\
        ((ssh_checked_read_u32_be_typed buf pos = 0 /\ mode = 2) \/
         (ssh_checked_read_u32_be_typed buf pos = 1 /\ ssh_checked_get_u8_typed buf (pos + 4) = 0) \/
         (Ne (ssh_checked_read_u32_be_typed buf pos) 0 /\ ssh_checked_get_u8_typed buf (pos + 4) = 0 /\
           ssh_checked_get_u8_typed buf (pos + 4 + 1) < 128) \/
         (2 <= ssh_checked_read_u32_be_typed buf pos /\ ssh_checked_get_u8_typed buf (pos + 4) = 255 /\
           128 <= ssh_checked_get_u8_typed buf (pos + 4 + 1)) \/
         (Ne (ssh_checked_read_u32_be_typed buf pos) 0 /\ 1 <= mode /\
           128 <= ssh_checked_get_u8_typed buf (pos + 4))))) :
    ssh_checked_ssh_validate_mpint_typed buf pos end_v mode = -11 := by
  unfold ssh_checked_ssh_validate_mpint_typed
  simp only [h_b, Bool.not_true, show (decide (mode < 0)) = false by simp; omega,
    show (decide (mode > 2)) = false by simp; omega, Bool.or_self, Bool.false_eq_true,
    reduceDIte, show Not (end_v - pos < 4) by omega]
  by_cases hcap : ssh_checked_read_u32_be_typed buf pos > ssh_checked_max_cap_typed
  . simp only [hcap, reduceDIte]
  rcases h_bad with h1 | h_bad
  . exact absurd h1 hcap
  simp only [hcap, reduceDIte, show Not (ssh_checked_read_u32_be_typed buf pos > end_v - pos - 4) by omega]
  have hb0 := h_bad.2
  rcases hb0 with hb | hb | hb | hb | hb <;>
    simp (disch := omega) only [dite_eq_left, dite_eq_right, Bool.and_eq_true, decide_eq_true_eq] <;>
    simp only [dite_eq_ite, ite_self]

/-- Universal encoder error-leaves-`dst`-untouched guarantee across all four `-into` encoders:
    whenever `*-check` returns `< 0`, `dst` is returned byte-for-byte identical. -/
theorem ssh_encoders_error_leaves_dst_untouched (sw comment payload pk src dst : List Int)
    (sw_pos sw_len c_pos c_len pos plen bs pad_byte pk_len n dst_off : Int) :
    (ssh_checked_ssh_encode_banner_check_typed sw sw_pos sw_len comment c_pos c_len (aU8VecLenTyped dst) dst_off < 0 ->
      ssh_checked_ssh_encode_banner_into_typed sw sw_pos sw_len comment c_pos c_len dst dst_off = dst) /\
    (ssh_checked_ssh_encode_packet_check_typed payload pos plen bs pad_byte (aU8VecLenTyped dst) dst_off < 0 ->
      ssh_checked_ssh_encode_packet_into_typed payload pos plen bs pad_byte dst dst_off = dst) /\
    (ssh_checked_ssh_encode_ed25519_pubkey_check_typed pk pos pk_len (aU8VecLenTyped dst) dst_off < 0 ->
      ssh_checked_ssh_encode_ed25519_pubkey_into_typed pk pos pk_len dst dst_off = dst) /\
    (ssh_checked_ssh_encode_string_check_typed src pos n (aU8VecLenTyped dst) dst_off < 0 ->
      ssh_checked_ssh_encode_string_into_typed src pos n dst dst_off = dst) := by
  refine (.intro ?_ (.intro ?_ (.intro ?_ ?_)))
  . intro h; unfold ssh_checked_ssh_encode_banner_into_typed; simp only [h, reduceDIte]
  . intro h; unfold ssh_checked_ssh_encode_packet_into_typed; simp only [h, reduceDIte]
  . intro h; unfold ssh_checked_ssh_encode_ed25519_pubkey_into_typed; simp only [h, reduceDIte]
  . intro h; unfold ssh_checked_ssh_encode_string_into_typed; simp only [h, reduceDIte]

/-- Universal RFC 4253 s6 padded packet size, `max-cap` (`2^30`) bound & block-size alignment soundness:
    for `block_size in {8, 16}`:
    - whenever `1 <= payload_len <= max_cap - 9`, the computed pad satisfies `4 <= pad <= bs + 3`,
      total encoded size `sz = 5 + payload_len + pad >= 16`, `sz - 4 <= max_cap`, and
      `pkt_aligned (sz - 4) block_size false = true` (`sz % block_size = 0`);
    - whenever `payload_len < 1` or `payload_len > max_cap - 9` (including the overflow window
      `2^30 - 8 .. 2^30`), `ssh-encode-packet-size` universally returns `-14`. -/
theorem ssh_encode_packet_size_aligned (payload_len bs : Int) (h_bs : bs = 8 \/ bs = 16) :
    let pad := ssh_checked_packet_pad_len_typed payload_len bs
    let sz := ssh_checked_ssh_encode_packet_size_typed payload_len bs
    (1 <= payload_len /\ payload_len <= ssh_checked_max_cap_typed - 9 ->
      4 <= pad /\ pad <= bs + 3 /\ sz = 5 + payload_len + pad /\ 16 <= sz /\ sz - 4 <= ssh_checked_max_cap_typed /\
      ssh_checked_pkt_aligned_p_typed (sz - 4) bs false = true) /\
    (payload_len < 1 \/ payload_len > ssh_checked_max_cap_typed - 9 -> sz = -14) := by
  dsimp only
  have hcap : ssh_checked_max_cap_typed = 1073741824 := rfl
  have hfix : ssh_checked_max_fixnum_typed = 1152921504606846975 := rfl
  have hbv : ssh_checked_block_size_valid_p_typed bs = true := (ssh_block_size_valid_iff bs).2 h_bs
  have hpad : 4 <= ssh_checked_packet_pad_len_typed payload_len bs /\ ssh_checked_packet_pad_len_typed payload_len bs <=
      bs + 3 /\ (5 + payload_len + ssh_checked_packet_pad_len_typed payload_len bs) % bs = 0 := by
    unfold ssh_checked_packet_pad_len_typed
    rcases h_bs with rfl | rfl <;> simp only [Int.reduceEq, reduceDIte, alien_fmod_pos_eq _ 8 (by omega),
      alien_fmod_pos_eq _ 16 (by omega)] <;> split <;> omega
  unfold ssh_checked_ssh_encode_packet_size_typed
  refine .intro (fun h => ?_) (fun hbad => ?_)
  . simp only [show Not (payload_len < 1) by omega, show Not (payload_len > ssh_checked_max_cap_typed) by omega,
      reduceDIte, hbv, Bool.not_true, Bool.false_eq_true]
    rw [(ssh_add_bounded_no_overflow 5 payload_len).1 (by omega),
      (ssh_add_bounded_no_overflow (5 + payload_len) _).1 (by omega)]
    have hle : 16 <= 5 + payload_len + ssh_checked_packet_pad_len_typed payload_len bs /\
        5 + payload_len + ssh_checked_packet_pad_len_typed payload_len bs <= 1073741824 := by
      rcases h_bs with rfl | rfl <;> omega
    simp only [show Not (5 + payload_len + ssh_checked_packet_pad_len_typed payload_len bs < 16) by omega,
      show (decide (5 + payload_len + ssh_checked_packet_pad_len_typed payload_len bs - 4 > ssh_checked_max_cap_typed))
        = false by simp only [decide_eq_false_iff_not]; omega, Bool.false_eq_true, reduceDIte]
    refine .intro hpad.1 (.intro hpad.2.1 (.intro trivial (.intro (by omega) (.intro (by rcases h_bs with rfl | rfl <;>
      omega) ?_))))
    unfold ssh_checked_pkt_aligned_p_typed
    rcases h_bs with rfl | rfl <;> simp only [Bool.false_eq_true, Int.reduceEq, reduceDIte,
      alien_fmod_pos_eq _ 8 (by omega), alien_fmod_pos_eq _ 16 (by omega), decide_eq_true_eq] <;> omega
  . by_cases hlt1 : payload_len < 1
    . simp only [hlt1, reduceDIte]
    by_cases hgt : payload_len > ssh_checked_max_cap_typed
    . simp only [hlt1, hgt, reduceDIte]
    simp only [hlt1, hgt, hbv, Bool.not_true, Bool.false_eq_true, reduceDIte]
    rw [(ssh_add_bounded_no_overflow 5 payload_len).1 (by omega),
      (ssh_add_bounded_no_overflow (5 + payload_len) _).1 (by rcases h_bs with rfl | rfl <;> omega)]
    simp only [show Not (5 + payload_len + ssh_checked_packet_pad_len_typed payload_len bs < 16) by
        rcases h_bs with rfl | rfl <;> omega,
      show (decide (5 + payload_len + ssh_checked_packet_pad_len_typed payload_len bs - 4 > ssh_checked_max_cap_typed))
        = true by simp only [decide_eq_true_eq]; rcases h_bs with rfl | rfl <;> omega, reduceDIte]

/-- Universal ECDSA-P256 empty curve name (`clen = 0`) rejection:
    whenever `read-wire-str-len` returns `0` (`clen = 0`), `validate-ecdsa-pubkey-into`
    universally returns explicit `-13` (and NEVER `0`!). -/
theorem ssh_ecdsa_pubkey_empty_curve_rejects_m13 (buf : List Int) (pos p end_v flags : Int) (m : List Int)
    (hm : 12 <= aI64VecLenTyped m) (hclen : ssh_checked_read_wire_str_len_typed buf p end_v = 0) :
    ssh_checked_ssh_meta_rc_typed (ssh_checked_validate_ecdsa_pubkey_into_typed buf pos p end_v flags m) = -13 := by
  unfold ssh_checked_validate_ecdsa_pubkey_into_typed
  have hnm : ssh_checked_match_nistp256_p_typed buf (p + 4) 0 = false := by
    unfold ssh_checked_match_nistp256_p_typed
    simp only [show Not ((0 : Int) = 8) by omega, reduceDIte]
  simp only [hclen, show Not ((0 : Int) < 0) by omega, hnm, Bool.not_false, reduceDIte]
  rw [(ssh_meta_fail_clears_stale_slots m (-13) hm (by omega)).2.1]

/-- Universal RFC 4251 s5 wire `string` encoder size bound matching the validator's `max-cap` (`2^30`):
    - for `0 <= data_len <= max_cap`, `ssh-encode-string-size` returns `4 + data_len`;
    - for `data_len < 0` or `data_len > max_cap`, `ssh-encode-string-size` universally returns `-14`. -/
theorem ssh_encode_string_size_bounded (data_len : Int) : (0 <= data_len /\ data_len <= ssh_checked_max_cap_typed ->
      ssh_checked_ssh_encode_string_size_typed data_len = 4 + data_len) /\
    (data_len < 0 \/ data_len > ssh_checked_max_cap_typed ->
      ssh_checked_ssh_encode_string_size_typed data_len = -14) := by
  have hcap : ssh_checked_max_cap_typed = 1073741824 := rfl
  have hfix : ssh_checked_max_fixnum_typed = 1152921504606846975 := rfl
  constructor
  . intro (.intro h0 h1)
    unfold ssh_checked_ssh_encode_string_size_typed
    simp only [show Not (data_len < 0) by omega,
               show (decide (data_len > ssh_checked_max_cap_typed)) = false by
                 simp only [decide_eq_false_iff_not]; omega,
               Bool.false_eq_true, reduceDIte]
    rw [(ssh_add_bounded_no_overflow 4 data_len).1 (by omega)]
    simp only [show Not (4 + data_len < 4) by omega, reduceDIte]
  . intro hbad
    unfold ssh_checked_ssh_encode_string_size_typed
    by_cases hneg : data_len < 0
    . simp only [hneg, reduceDIte]
    . have hgt : data_len > ssh_checked_max_cap_typed := by omega
      simp only [hneg, hgt, decide_true, reduceDIte]

/-! ## Section 3: Concrete End-to-End Extracted Witnesses (Direct Extracted Reduction) -/

private def bytesOf (s : String) : List Int := s.toList.map (fun c => (c.toNat : Int))

private def u32be (n : Int) : List Int := [(n / 16777216) % 256, (n / 65536) % 256, (n / 256) % 256, n % 256]

private def wireStr (bs : List Int) : List Int := u32be (bs.length : Int) ++ bs

private def wireStrAscii (s : String) : List Int := wireStr (bytesOf s)

/-- Real NIST P-256 base generator point G (`0x04 || Gx || Gy`, 65 bytes). -/
private def nistP256GeneratorG : List Int := [ 4,
    107, 23, 209, 242, 225, 44, 66, 71, 248, 188, 230, 229, 99, 164, 64, 242,
    119, 3, 125, 129, 45, 235, 51, 160, 244, 161, 57, 69, 216, 152, 194, 150,
    79, 227, 66, 226, 254, 26, 127, 155, 142, 231, 235, 74, 124, 15, 158, 22,
    43, 206, 51, 87, 107, 49, 94, 206, 203, 182, 64, 104, 55, 191, 81, 245 ]

private def kexinitPacket (encC2S : String) : List Int :=
  let cookie : List Int := List.replicate 16 1
  let lists : List Int := wireStrAscii "kex-strict-c-v00@openssh.com,a" ++ wireStrAscii "b" ++ wireStrAscii encC2S ++
    wireStrAscii "c" ++ wireStrAscii "d" ++ wireStrAscii "e" ++ wireStrAscii "none" ++ wireStrAscii "none" ++
    wireStrAscii "" ++ wireStrAscii ""
  [20] ++ cookie ++ lists ++ [0, 0, 0, 0, 0]

/-- Concrete witness: valid RFC 4253 s4.2 banners (including `'-'` in comments, 1-char
    `softwareversion`, and `'!'` / `'~'` boundary chars) accepted; trailing CR split at EOF
    `< 255` returns `-2`; CR+non-LF, 255-byte non-terminated CR, NUL smuggling, bare LF,
    `'-'` in `softwareversion`, and empty comments after SP rejected with `-5`; truncated sw
    without CRLF returns `-2`; over-255-byte banner rejected with `-3`. -/
theorem witness_banner_valid_and_smuggling_rejected :
    let valid := bytesOf "SSH-2.0-OpenSSH_9.9 Ubuntu-3\r\n"
    let min1 := bytesOf "SSH-2.0-!\r\n"
    let edgeSw := bytesOf "SSH-2.0-!~\r\n"
    let splitCr := bytesOf "SSH-2.0-a\r"
    let emptySwCr := bytesOf "SSH-2.0-\r"
    let emptyCmCr := bytesOf "SSH-2.0-x \r"
    let crNonLf := bytesOf "SSH-2.0-a\rX"
    let cr255 := bytesOf "SSH-2.0-" ++ List.replicate 246 97 ++ [13]
    let nulSmuggle := bytesOf "SSH-2.0-X" ++ [0, 13, 10]
    let bareLf := bytesOf "SSH-2.0-X\n"
    let dashSw := bytesOf "SSH-2.0-OpenSSH-9.9\r\n"
    let emptyCm := bytesOf "SSH-2.0-OpenSSH_9.9 \r\n"
    let truncSw := bytesOf "SSH-2.0-OpenSSH_9.9"
    let over255 := bytesOf "SSH-2.0-" ++ List.replicate 246 65 ++ [13, 10]
    ssh_checked_ssh_validate_banner_typed valid 0 30 0 = 30 /\
    ssh_checked_ssh_banner_valid_p_typed valid 0 30 0 = true /\
    ssh_checked_ssh_validate_banner_typed min1 0 11 0 = 11 /\
    ssh_checked_ssh_validate_banner_typed edgeSw 0 12 0 = 12 /\
    ssh_checked_ssh_validate_banner_typed splitCr 0 10 0 = -2 /\
    ssh_checked_ssh_validate_banner_typed emptySwCr 0 9 0 = -5 /\
    ssh_checked_ssh_validate_banner_typed emptyCmCr 0 11 0 = -5 /\
    ssh_checked_ssh_validate_banner_typed crNonLf 0 11 0 = -5 /\
    ssh_checked_ssh_validate_banner_typed cr255 0 255 0 = -5 /\
    ssh_checked_ssh_validate_banner_typed nulSmuggle 0 12 0 = -5 /\
    ssh_checked_ssh_validate_banner_typed bareLf 0 10 0 = -5 /\
    ssh_checked_ssh_validate_banner_typed dashSw 0 21 0 = -5 /\
    ssh_checked_ssh_validate_banner_typed emptyCm 0 22 0 = -5 /\
    ssh_checked_ssh_validate_banner_typed truncSw 0 19 0 = -2 /\
    ssh_checked_ssh_validate_banner_typed over255 0 256 0 = -3 := by decide +kernel

/-- Concrete witness: valid RFC 4253 s6 binary packet (`NEWKEYS=21`) and boundary
    `padding_length = 255` accepted under `FLAG-STRICT-KEX`, Terrapin `SSH_MSG_IGNORE(2)`
    and `SSH_MSG_DEBUG(4)` rejected (`-7`), and RFC 5647 `FLAG-ETM-AEAD`
    (`pkt_len=32, pad=10, mt=94, mac=16`) rejected (`-6`) with `flags=0` and accepted (`52`)
    with `flags=16`. -/
theorem witness_packet_valid_and_terrapin_strict_kex :
    let mkPkt (mt : Int) : List Int := [0, 0, 0, 12, 6, mt, 1, 2, 3, 4, 0, 0, 0, 0, 0, 0]
    let etmPkt : List Int := [0, 0, 0, 32, 10, 94] ++ List.replicate 46 0
    let pad255Pkt : List Int := [0, 0, 1, 4, 255, 21, 1, 2, 3] ++ List.replicate 255 0
    ssh_checked_ssh_validate_packet_typed (mkPkt 21) 0 16 8 0 32768 1 = 16 /\
    ssh_checked_ssh_packet_valid_p_typed (mkPkt 21) 0 16 8 0 32768 1 = true /\
    ssh_checked_ssh_validate_packet_typed pad255Pkt 0 264 8 0 32768 1 = 264 /\
    ssh_checked_ssh_validate_packet_typed (mkPkt 2) 0 16 8 0 32768 1 = -7 /\
    ssh_checked_ssh_validate_packet_typed (mkPkt 4) 0 16 8 0 32768 1 = -7 /\
    ssh_checked_ssh_validate_packet_typed etmPkt 0 52 16 16 32768 0 = -6 /\
    ssh_checked_ssh_validate_packet_typed etmPkt 0 52 16 16 32768 16 = 52 := by
  decide +kernel

/-- Concrete witness: valid 10-list OpenSSH `SSH_MSG_KEXINIT` with
    `kex-strict-c-v00@openssh.com` is accepted and sets `kex-flags` bit 1 in `meta[7]`. -/
theorem witness_kexinit_valid_openssh_strict_kex :
    let pkt := kexinitPacket "aes256-gcm@openssh.com"
    let n : Int := (pkt.length : Int)
    let m := ssh_checked_ssh_validate_kexinit_into_typed pkt 0 n 0 ssh_checked_ssh_meta_new_typed
    ssh_checked_ssh_meta_rc_typed m = n /\ ssh_checked_get_i64_typed m 1 = 20 /\ ssh_checked_get_i64_typed m 7 = 1 := by
  decide +kernel

/-- Concrete witness: `"none"` cipher downgrade in KEXINIT list 2 is rejected with `-10`
    when `FLAG-ALLOW-NONE-ALG` is clear (`flags = 0`) and permitted only when explicitly
    opted in (`flags = 2`). -/
theorem witness_kexinit_none_cipher_downgrade_rejected :
    let pkt := kexinitPacket "none"
    let n : Int := (pkt.length : Int)
    ssh_checked_ssh_validate_kexinit_typed pkt 0 n 0 = -10 /\ ssh_checked_ssh_validate_kexinit_typed pkt 0 n 2 = n := by
  decide +kernel

/-- Concrete witness: valid RFC 8709 `ssh-ed25519` 51-byte wire public key and
    83-byte wire signature are accepted. -/
theorem witness_ed25519_pubkey_and_sig_valid :
    let pk := wireStrAscii "ssh-ed25519" ++ wireStr (List.replicate 32 7)
    let sig := wireStrAscii "ssh-ed25519" ++ wireStr (List.replicate 64 9)
    ssh_checked_ssh_validate_pubkey_typed pk 0 51 0 = 51 /\ ssh_checked_ssh_validate_sig_typed sig 0 83 0 = 83 := by
  decide +kernel

/-- Concrete witness: valid RFC 5656 `ecdsa-sha2-nistp256` wire public key using the
    real NIST P-256 base generator point `G` (`0x04 || Gx || Gy`, 65 bytes) and wire
    signature (canonical `(r, s)` mpints) are accepted, and `clen = 0` (empty curve string)
    returns explicit `-13` (not `0`). -/
theorem witness_ecdsa_p256_pubkey_and_sig_valid :
    let pk := wireStrAscii "ecdsa-sha2-nistp256" ++ wireStrAscii "nistp256" ++ wireStr nistP256GeneratorG
    let pkEmptyCurve := wireStrAscii "ecdsa-sha2-nistp256" ++ wireStr [] ++ wireStr nistP256GeneratorG
    let rsBlob := wireStr ([1, 2, 3, 4]) ++ wireStr ([5, 6, 7, 8])
    let sig := wireStrAscii "ecdsa-sha2-nistp256" ++ wireStr rsBlob
    nistP256GeneratorG.length = 65 /\
    ssh_checked_ssh_validate_pubkey_typed pk 0 (pk.length : Int) 0 = (pk.length : Int) /\
    ssh_checked_ssh_validate_pubkey_typed pkEmptyCurve 0 (pkEmptyCurve.length : Int) 0 = -13 /\
    ssh_checked_ssh_validate_sig_typed sig 0 (sig.length : Int) 0 = (sig.length : Int) := by
  decide +kernel

/-- Concrete witness: RFC 8332 s3 pubkey vs signature split and RSA-2048 floor:
    standard `"ssh-rsa"` 2048-bit pubkey (both `e = 65537` and boundary `e = 3`) is ACCEPTED
    at `flags=0`; weak RSA-1024 `"ssh-rsa"` pubkey and `"rsa-sha2-256"` pubkey header are
    REJECTED (`-12`); `"rsa-sha2-256"` signature is ACCEPTED at `flags=0`; legacy `"ssh-rsa"`
    signature is REJECTED (`-12`) at `flags=0` and ACCEPTED at `flags=8` (`FLAG-ALLOW-SHA1-RSA`). -/
theorem witness_weak_rsa1024_and_legacy_ssh_rsa_rejected :
    let eMpint := wireStr [1, 0, 1]
    let e3Mpint := wireStr [3]
    let n2048 := wireStr ([0, 128] ++ List.replicate 255 1)
    let n1024 := wireStr ([0, 128] ++ List.replicate 127 1)
    let validRsaPk := wireStrAscii "ssh-rsa" ++ eMpint ++ n2048
    let validRsaE3Pk := wireStrAscii "ssh-rsa" ++ e3Mpint ++ n2048
    let badSha2Pk := wireStrAscii "rsa-sha2-256" ++ eMpint ++ n2048
    let weakRsaPk := wireStrAscii "ssh-rsa" ++ eMpint ++ n1024
    let sha2Sig := wireStrAscii "rsa-sha2-256" ++ wireStr (List.replicate 256 7)
    let legacySig := wireStrAscii "ssh-rsa" ++ wireStr (List.replicate 256 7)
    ssh_checked_ssh_validate_pubkey_typed validRsaPk 0 (validRsaPk.length : Int) 0 = (validRsaPk.length : Int) /\
    ssh_checked_ssh_validate_pubkey_typed validRsaE3Pk 0 (validRsaE3Pk.length : Int) 0 = (validRsaE3Pk.length : Int) /\
    ssh_checked_ssh_validate_pubkey_typed badSha2Pk 0 (badSha2Pk.length : Int) 0 = -12 /\
    ssh_checked_ssh_validate_pubkey_typed weakRsaPk 0 (weakRsaPk.length : Int) 0 = -12 /\
    ssh_checked_ssh_validate_sig_typed sha2Sig 0 (sha2Sig.length : Int) 0 = (sha2Sig.length : Int) /\
    ssh_checked_ssh_validate_sig_typed legacySig 0 (legacySig.length : Int) 0 = -12 /\
    ssh_checked_ssh_validate_sig_typed legacySig 0 (legacySig.length : Int) 8 = (legacySig.length : Int) := by
  decide +kernel

/-- Concrete witness: `ssh-encode-banner-into` and `ssh-encode-packet-into` round-trip
    cleanly into `0xAA` (`170`)-filled output buffers (verifying every `0x00` and `0xFF`
    byte is explicitly written, with zero stale `0xAA` leaks) through `ssh-validate-banner`
    and `ssh-validate-packet`, and `ssh-encode-banner-check` rejects `'-'` in `softwareversion`
    while allowing `'-'` in `comments`. -/
theorem witness_encode_banner_and_packet_roundtrip :
    let sw := bytesOf "OpenSSH_9.9"
    let swDash := bytesOf "OpenSSH-9.9"
    let cm := bytesOf "test-r2"
    let bsz := ssh_checked_ssh_encode_banner_size_typed 11 7
    let bdst := ssh_checked_ssh_encode_banner_into_typed sw 0 11 cm 0 7 (List.replicate 29 170) 0
    let pay : List Int := [21, 0, 255, 0]
    let psz := ssh_checked_ssh_encode_packet_size_typed 4 8
    let pdst := ssh_checked_ssh_encode_packet_into_typed pay 0 4 8 0 (List.replicate 16 170) 0
    bsz = 29 /\
    bdst = bytesOf "SSH-2.0-OpenSSH_9.9 test-r2\r\n" /\
    ssh_checked_ssh_validate_banner_typed bdst 0 29 0 = 29 /\
    ssh_checked_ssh_encode_banner_check_typed swDash 0 11 cm 0 7 64 0 = -14 /\
    psz = 16 /\
    pdst = [0, 0, 0, 12, 7, 21, 0, 255, 0, 0, 0, 0, 0, 0, 0, 0] /\
    ssh_checked_ssh_validate_packet_typed pdst 0 16 8 0 32768 1 = 16 := by decide +kernel

/-- Concrete witness: `ssh-encode-ed25519-pubkey-into` and `ssh-encode-string-into`
    (including both `0x00`/`0xFF` bytes and empty `len = 0` wire string) round-trip cleanly
    into `0xAA` (`170`)-filled output buffers through `ssh-validate-pubkey` and `read-wire-str-len`. -/
theorem witness_encode_ed25519_pubkey_and_string_roundtrip :
    let rawPk : List Int := [255, 0] ++ List.replicate 29 11 ++ [255]
    let pkDst := ssh_checked_ssh_encode_ed25519_pubkey_into_typed rawPk 0 32 (List.replicate 51 170) 0
    let rawStr : List Int := [0, 255, 0]
    let sDst := ssh_checked_ssh_encode_string_into_typed rawStr 0 3 (List.replicate 7 170) 0
    let empDst := ssh_checked_ssh_encode_string_into_typed [] 0 0 (List.replicate 4 170) 0
    pkDst = wireStrAscii "ssh-ed25519" ++ wireStr rawPk /\ ssh_checked_ssh_validate_pubkey_typed pkDst 0 51 0 = 51 /\
    sDst = [0, 0, 0, 3, 0, 255, 0] /\ ssh_checked_read_wire_str_len_typed sDst 0 7 = 3 /\ empDst = [0, 0, 0, 0] /\
    ssh_checked_read_wire_str_len_typed empDst 0 4 = 0 := by
  decide +kernel

/-! ## Section 4: Axiom Audit (100% of Public Theorems) -/

#print axioms ssh_flags_valid_iff
#print axioms ssh_block_size_valid_iff
#print axioms ssh_mac_len_valid_iff
#print axioms ssh_add_bounded_no_overflow
#print axioms ssh_meta_new_hygiene
#print axioms ssh_meta_fail_clears_stale_slots
#print axioms ssh_strict_kex_msg_allowed_iff
#print axioms ssh_terrapin_strict_kex_rejects_disallowed
#print axioms ssh_packet_framing_rejects_oversize
#print axioms ssh_packet_framing_rejects_bad_len_or_align
#print axioms ssh_packet_etm_aead_alignment
#print axioms ssh_packet_framing_rejects_bad_padding
#print axioms ssh_banner_truncated_returns_m2
#print axioms ssh_banner_softwareversion_forbids_hyphen
#print axioms ssh_pubkey_accepts_ssh_rsa_rejects_rsa_sha2
#print axioms ssh_sig_rejects_legacy_ssh_rsa_without_flag
#print axioms ssh_none_alg_downgrade_impossible
#print axioms ssh_finish_namelist_tok_marks_none
#print axioms ssh_scan_nl_detects_none
#print axioms ssh_mpint_canonical_rejects_non_minimal
#print axioms ssh_encoders_error_leaves_dst_untouched
#print axioms ssh_encode_packet_size_aligned
#print axioms ssh_ecdsa_pubkey_empty_curve_rejects_m13
#print axioms ssh_encode_string_size_bounded
#print axioms witness_banner_valid_and_smuggling_rejected
#print axioms witness_packet_valid_and_terrapin_strict_kex
#print axioms witness_kexinit_valid_openssh_strict_kex
#print axioms witness_kexinit_none_cipher_downgrade_rejected
#print axioms witness_ed25519_pubkey_and_sig_valid
#print axioms witness_ecdsa_p256_pubkey_and_sig_valid
#print axioms witness_weak_rsa1024_and_legacy_ssh_rsa_rejected
#print axioms witness_encode_banner_and_packet_roundtrip
#print axioms witness_encode_ed25519_pubkey_and_string_roundtrip

end SshCheckedProof
