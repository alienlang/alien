-- @alien-proof: extracted
/-
  SshCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms)
  formal proofs for `lib/ssh_checked.aln` (RFC 4251 / 4253 / 4252 / 5656 / 8332 / 8709
  SSHv2 Transport, Terrapin CVE-2023-48795 Strict-KEX, KEXINIT, Wire Public-Key /
  Signature, Canonical MPINT Anti-CVE Validator & Checked Encoders), extracted
  mechanically into `SshCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import SshCheckedExtracted

namespace SshCheckedProof
open AlienPrelude SshCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Universal Core, Flags, Bounds, 61-Bit Fixnum Arithmetic & Meta Hygiene -/

private theorem i64Len_set (xs : List Int) (i v : Int) :
    aI64VecLenTyped (aI64VecSetTyped xs i v) = aI64VecLenTyped xs := by
  unfold aI64VecLenTyped aI64VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem i64Len_make (n v : Int) (hn : 0 ≤ n) :
    aI64VecLenTyped (aI64VecMakeTyped n v) = n := by
  unfold aI64VecLenTyped aI64VecMakeTyped
  simp only [show ¬ (n < 0) by omega, ↓reduceIte, List.length_replicate, Int.ofNat_eq_natCast]; omega

private theorem i64Ref_make (n v i : Int) (hn : 0 ≤ n) (hi0 : 0 ≤ i) (hi1 : i < n) :
    aI64VecRefTyped (aI64VecMakeTyped n v) i = v := by
  unfold aI64VecRefTyped aI64VecMakeTyped
  have hlt : i.toNat < n.toNat := by omega
  simp only [show ¬ (n < 0) by omega, show ¬ (i < 0) by omega, ↓reduceIte,
             List.getElem?_replicate, hlt, ↓reduceIte, Option.getD_some]

private theorem i64Ref_set_same (xs : List Int) (i v : Int) (hi0 : 0 ≤ i)
    (hi1 : i < aI64VecLenTyped xs) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) i = v := by
  rw [show aI64VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aI64VecRefTyped aI64VecSetTyped; have hlt : i.toNat < xs.length := by omega
  simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some]

private theorem i64Ref_set_ne (xs : List Int) (i j v : Int) (hi0 : 0 ≤ i) (hj0 : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (aI64VecSetTyped xs i v) j = aI64VecRefTyped xs j := by
  unfold aI64VecRefTyped aI64VecSetTyped
  simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
             List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]

private theorem put_i64_len (m : List Int) (i v : Int) :
    aI64VecLenTyped (ssh_checked_put_i64_typed m i v) = aI64VecLenTyped m := by
  unfold ssh_checked_put_i64_typed; split
  · exact i64Len_set m i v
  · rfl

private theorem put_i64_eq (m : List Int) (i v : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped m) :
    ssh_checked_put_i64_typed m i v = aI64VecSetTyped m i v := by
  unfold ssh_checked_put_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped m))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem put_i64_ref_same (m : List Int) (i v : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped m) :
    aI64VecRefTyped (ssh_checked_put_i64_typed m i v) i = v := by
  rw [put_i64_eq m i v h0 h1]; exact i64Ref_set_same m i v h0 h1

private theorem put_i64_ref_ne (m : List Int) (i j v : Int) (hj : 0 ≤ j) (hne : j ≠ i) :
    aI64VecRefTyped (ssh_checked_put_i64_typed m i v) j = aI64VecRefTyped m j := by
  unfold ssh_checked_put_i64_typed; split
  · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact i64Ref_set_ne m i j v (by omega) hj hne
  · rfl

private theorem get_i64_eq (m : List Int) (i : Int) (h0 : 0 ≤ i) (h1 : i < aI64VecLenTyped m) :
    ssh_checked_get_i64_typed m i = aI64VecRefTyped m i := by
  unfold ssh_checked_get_i64_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aI64VecLenTyped m))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem meta_write_lo_len (m : List Int) (s0 s1 s2 s3 s4 s5 : Int) :
    aI64VecLenTyped (ssh_checked_meta_write_lo_typed m s0 s1 s2 s3 s4 s5) = aI64VecLenTyped m := by
  unfold ssh_checked_meta_write_lo_typed; split
  · rfl
  · repeat rw [put_i64_len]

private theorem meta_write_hi_len (m : List Int) (s6 s7 s8 s9 s10 s11 : Int) :
    aI64VecLenTyped (ssh_checked_meta_write_hi_typed m s6 s7 s8 s9 s10 s11) = aI64VecLenTyped m := by
  unfold ssh_checked_meta_write_hi_typed; split
  · rfl
  · repeat rw [put_i64_len]

private theorem meta_write_len (m : List Int) (s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 : Int) :
    aI64VecLenTyped (ssh_checked_meta_write_typed m s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11) =
      aI64VecLenTyped m := by
  unfold ssh_checked_meta_write_typed
  rw [meta_write_hi_len, meta_write_lo_len]

/-- Universal flags validity: strictly bits `0..3` (`0 <= flags <= 15`). -/
theorem ssh_flags_valid_iff (flags : Int) :
    ssh_checked_ssh_flags_valid_p_typed flags = true ↔ 0 ≤ flags ∧ flags ≤ 15 := by
  unfold ssh_checked_ssh_flags_valid_p_typed
  simp only [Bool.and_eq_true, decide_eq_true_eq]

/-- Universal cipher block-size validity: strictly `{8, 16}` (RFC 4253 s6). -/
theorem ssh_block_size_valid_iff (bs : Int) :
    ssh_checked_block_size_valid_p_typed bs = true ↔ bs = 8 ∨ bs = 16 := by
  unfold ssh_checked_block_size_valid_p_typed
  simp only [Bool.or_eq_true, decide_eq_true_eq]

/-- Universal MAC length validity: strictly `{0, 16, 20, 32, 48, 64}` bytes. -/
theorem ssh_mac_len_valid_iff (ml : Int) :
    ssh_checked_mac_len_valid_p_typed ml = true ↔
      ml = 0 ∨ ml = 16 ∨ ml = 20 ∨ ml = 32 ∨ ml = 48 ∨ ml = 64 := by
  unfold ssh_checked_mac_len_valid_p_typed
  constructor
  · intro h
    by_cases h0 : ml = 0
    · exact Or.inl h0
    · by_cases h16 : ml = 16
      · exact Or.inr (Or.inl h16)
      · by_cases h20 : ml = 20
        · exact Or.inr (Or.inr (Or.inl h20))
        · by_cases h32 : ml = 32
          · exact Or.inr (Or.inr (Or.inr (Or.inl h32)))
          · by_cases h48 : ml = 48
            · exact Or.inr (Or.inr (Or.inr (Or.inr (Or.inl h48))))
            · by_cases h64 : ml = 64
              · exact Or.inr (Or.inr (Or.inr (Or.inr (Or.inr h64))))
              · simp [h0, h16, h20, h32, h48, h64] at h
  · intro h
    rcases h with rfl | rfl | rfl | rfl | rfl | rfl <;> decide

/-- Universal 61-bit fixnum overflow-free bounded addition (`add-bounded`). -/
theorem ssh_add_bounded_no_overflow (a b : Int) :
    (0 ≤ a ∧ 0 ≤ b ∧ a + b ≤ ssh_checked_max_fixnum_typed →
      ssh_checked_add_bounded_typed a b = a + b) ∧
    (a < 0 ∨ b < 0 ∨ a + b > ssh_checked_max_fixnum_typed →
      ssh_checked_add_bounded_typed a b = -1) := by
  unfold ssh_checked_add_bounded_typed ssh_checked_max_fixnum_typed
  constructor
  · intro ⟨ha, hb, hab⟩
    simp only [show ¬ (a < 0) by omega, show ¬ (b < 0) by omega, ↓reduceDIte,
               show (decide (a > 1152921504606846975 - b)) = false by
                 simp only [decide_eq_false_iff_not]; omega]
    rfl
  · intro h
    by_cases ha : a < 0
    · simp [ha]
    · by_cases hb : b < 0
      · simp [ha, hb]
      · have hgt : a > 1152921504606846975 - b := by omega
        simp [ha, hb, hgt]

/-- Fresh metadata buffer has length 12, status `-1`, and all 12 slots initialized to `-1`. -/
theorem ssh_meta_new_hygiene :
    aI64VecLenTyped ssh_checked_ssh_meta_new_typed = 12 ∧
    ssh_checked_ssh_meta_rc_typed ssh_checked_ssh_meta_new_typed = -1 ∧
    (∀ j : Int, 0 ≤ j → j < 12 → aI64VecRefTyped ssh_checked_ssh_meta_new_typed j = -1) := by
  have hlen : aI64VecLenTyped ssh_checked_ssh_meta_new_typed = 12 := by
    unfold ssh_checked_ssh_meta_new_typed; exact i64Len_make 12 (-1) (by omega)
  have href : ∀ j : Int, 0 ≤ j → j < 12 → aI64VecRefTyped ssh_checked_ssh_meta_new_typed j = -1 := by
    intro j hj0 hj1; unfold ssh_checked_ssh_meta_new_typed
    exact i64Ref_make 12 (-1) j (by omega) hj0 hj1
  refine ⟨hlen, ?_, href⟩
  unfold ssh_checked_ssh_meta_rc_typed
  simp only [hlen, show ¬ ((12 : Int) < 12) by omega, ↓reduceDIte]
  rw [get_i64_eq _ 0 (by omega) (by omega)]
  exact href 0 (by omega) (by omega)

/-- Universal `meta-fail` zero-stale-slot hygiene: on any error `err < 0` with `len(m) >= 12`,
    slot `0` records `err` and every slot `1..11` is cleared to `-1`. -/
theorem ssh_meta_fail_clears_stale_slots (m : List Int) (err : Int)
    (hm : 12 ≤ aI64VecLenTyped m) (herr : err < 0) :
    aI64VecLenTyped (ssh_checked_meta_fail_typed m err) = aI64VecLenTyped m ∧
    ssh_checked_ssh_meta_rc_typed (ssh_checked_meta_fail_typed m err) = err ∧
    (∀ j : Int, 1 ≤ j → j < 12 → aI64VecRefTyped (ssh_checked_meta_fail_typed m err) j = -1) := by
  have hlen : aI64VecLenTyped (ssh_checked_meta_fail_typed m err) = aI64VecLenTyped m := by
    unfold ssh_checked_meta_fail_typed; exact meta_write_len m err (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1) (-1)
  have hslot : ∀ j : Int, 0 ≤ j → j < 12 →
      aI64VecRefTyped (ssh_checked_meta_fail_typed m err) j = if j = 0 then err else -1 := by
    intro j hj0 hj1
    unfold ssh_checked_meta_fail_typed ssh_checked_meta_write_typed
    have hloLen : aI64VecLenTyped (ssh_checked_meta_write_lo_typed m err (-1) (-1) (-1) (-1) (-1)) = aI64VecLenTyped m :=
      meta_write_lo_len m err (-1) (-1) (-1) (-1) (-1)
    unfold ssh_checked_meta_write_hi_typed
    simp only [hloLen, show ¬ (aI64VecLenTyped m < 12) by omega, ↓reduceDIte]
    unfold ssh_checked_meta_write_lo_typed
    simp only [show ¬ (aI64VecLenTyped m < 12) by omega, ↓reduceDIte]
    have h_or : j = 0 ∨ j = 1 ∨ j = 2 ∨ j = 3 ∨ j = 4 ∨ j = 5 ∨
                j = 6 ∨ j = 7 ∨ j = 8 ∨ j = 9 ∨ j = 10 ∨ j = 11 := by omega
    rcases h_or with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
    all_goals
      (repeat first
        | (rw [put_i64_ref_same _ _ _ (by omega) (by (repeat rw [put_i64_len]); omega)]; simp)
        | rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
  refine ⟨hlen, ?_, ?_⟩
  · unfold ssh_checked_ssh_meta_rc_typed
    simp only [hlen, show ¬ (aI64VecLenTyped m < 12) by omega, ↓reduceDIte]
    rw [get_i64_eq _ 0 (by omega) (by omega)]
    simpa using hslot 0 (by omega) (by omega)
  · intro j hj1 hj2
    have := hslot j (by omega) hj2
    simpa [show j ≠ 0 by omega] using this

/-! ## Section 2: Universal Security & Structural Invariants -/

/-- Universal Terrapin (`CVE-2023-48795`) strict-KEX message-type whitelist characterization:
    only `DISCONNECT(1)`, `KEXINIT(20)`, `NEWKEYS(21)`, and KEX method messages `30..49`
    are permitted; in particular `IGNORE(2)`, `UNIMPLEMENTED(3)`, and `DEBUG(4)` are forbidden. -/
theorem ssh_strict_kex_msg_allowed_iff (mt : Int) :
    ssh_checked_strict_kex_msg_allowed_p_typed mt = true ↔
      mt = 1 ∨ mt = 20 ∨ mt = 21 ∨ (30 ≤ mt ∧ mt ≤ 49) := by
  unfold ssh_checked_strict_kex_msg_allowed_p_typed
  simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
  constructor <;> intro h <;> omega

private theorem validate_packet_rc_of_into (buf : List Int) (pos end_v bs ml max_pkt flags : Int)
    (h_b : ssh_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true)
    (h_f : ssh_checked_ssh_flags_valid_p_typed flags = true)
    (h_bs : ssh_checked_block_size_valid_p_typed bs = true)
    (h_ml : ssh_checked_mac_len_valid_p_typed ml = true)
    (h_mp0 : 0 ≤ max_pkt) (h_mp1 : max_pkt ≤ ssh_checked_max_cap_typed) :
    ssh_checked_ssh_validate_packet_typed buf pos end_v bs ml max_pkt flags =
      ssh_checked_ssh_meta_rc_typed
        (ssh_checked_ssh_validate_packet_into_typed buf pos end_v bs ml max_pkt flags
          ssh_checked_ssh_meta_new_typed) := by
  unfold ssh_checked_ssh_validate_packet_typed
  simp only [h_b, h_f, h_bs, h_ml, Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
             show ¬ (max_pkt < 0) by omega,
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
theorem ssh_terrapin_strict_kex_rejects_disallowed
    (buf : List Int) (pos end_v bs ml max_pkt flags : Int)
    (h_b : ssh_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true)
    (h_f : ssh_checked_ssh_flags_valid_p_typed flags = true)
    (h_bs : ssh_checked_block_size_valid_p_typed bs = true)
    (h_ml : ssh_checked_mac_len_valid_p_typed ml = true)
    (h_mp0 : 0 ≤ max_pkt) (h_mp1 : max_pkt ≤ ssh_checked_max_cap_typed)
    (h_avail : 5 ≤ end_v - pos)
    (h_plen_le : ssh_checked_read_u32_be_typed buf pos ≤ max_pkt)
    (h_plen_ge : 12 ≤ ssh_checked_read_u32_be_typed buf pos)
    (h_align : ssh_checked_pkt_aligned_p_typed (ssh_checked_read_u32_be_typed buf pos) bs = true)
    (h_tot0 : 0 ≤ ssh_checked_add_bounded_typed
        (ssh_checked_add_bounded_typed 4 (ssh_checked_read_u32_be_typed buf pos)) ml)
    (h_tot_le : ssh_checked_add_bounded_typed
        (ssh_checked_add_bounded_typed 4 (ssh_checked_read_u32_be_typed buf pos)) ml ≤ end_v - pos)
    (h_pad0 : 4 ≤ ssh_checked_get_u8_typed buf (pos + 4))
    (h_pad1 : ssh_checked_get_u8_typed buf (pos + 4) < ssh_checked_read_u32_be_typed buf pos)
    (h_pay : 1 ≤ ssh_checked_read_u32_be_typed buf pos - ssh_checked_get_u8_typed buf (pos + 4) - 1)
    (h_strict : ssh_checked_bit_set_p_typed flags 1 = true)
    (h_bad_mt : ssh_checked_strict_kex_msg_allowed_p_typed (ssh_checked_get_u8_typed buf (pos + 5)) = false) :
    ssh_checked_ssh_validate_packet_typed buf pos end_v bs ml max_pkt flags = -7 := by
  rw [validate_packet_rc_of_into buf pos end_v bs ml max_pkt flags h_b h_f h_bs h_ml h_mp0 h_mp1]
  unfold ssh_checked_ssh_validate_packet_into_typed
  have hmlen : aI64VecLenTyped ssh_checked_ssh_meta_new_typed = 12 := ssh_meta_new_hygiene.1
  simp only [hmlen, show ¬ ((12 : Int) < 12) by omega, h_b, h_f, h_bs, h_ml,
             Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
             show ¬ (max_pkt < 0) by omega,
             show (decide (max_pkt > ssh_checked_max_cap_typed)) = false by
               simp only [decide_eq_false_iff_not]; omega,
             show ¬ (end_v - pos < 5) by omega,
             show ¬ (ssh_checked_read_u32_be_typed buf pos > max_pkt) by omega,
             show ¬ (ssh_checked_read_u32_be_typed buf pos < 12) by omega,
             h_align,
             show ¬ (ssh_checked_add_bounded_typed
               (ssh_checked_add_bounded_typed 4 (ssh_checked_read_u32_be_typed buf pos)) ml < 0) by omega,
             show ¬ (ssh_checked_add_bounded_typed
               (ssh_checked_add_bounded_typed 4 (ssh_checked_read_u32_be_typed buf pos)) ml > end_v - pos) by omega,
             show ((decide (ssh_checked_get_u8_typed buf (pos + 4) < 4)) ||
                   (decide (ssh_checked_get_u8_typed buf (pos + 4) ≥ ssh_checked_read_u32_be_typed buf pos))) = false by
               simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
             show ¬ (ssh_checked_read_u32_be_typed buf pos - ssh_checked_get_u8_typed buf (pos + 4) - 1 < 1) by omega,
             h_strict, h_bad_mt, Bool.not_false]
  exact meta_fail_rc_new (-7) (by omega)

/-- Universal RFC 4253 s6 oversize binary packet rejection:
    any packet with `packet_length > max_pkt` is rejected with `-3`. -/
theorem ssh_packet_framing_rejects_oversize
    (buf : List Int) (pos end_v bs ml max_pkt flags : Int)
    (h_b : ssh_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true)
    (h_f : ssh_checked_ssh_flags_valid_p_typed flags = true)
    (h_bs : ssh_checked_block_size_valid_p_typed bs = true)
    (h_ml : ssh_checked_mac_len_valid_p_typed ml = true)
    (h_mp0 : 0 ≤ max_pkt) (h_mp1 : max_pkt ≤ ssh_checked_max_cap_typed)
    (h_avail : 5 ≤ end_v - pos)
    (h_over : ssh_checked_read_u32_be_typed buf pos > max_pkt) :
    ssh_checked_ssh_validate_packet_typed buf pos end_v bs ml max_pkt flags = -3 := by
  rw [validate_packet_rc_of_into buf pos end_v bs ml max_pkt flags h_b h_f h_bs h_ml h_mp0 h_mp1]
  unfold ssh_checked_ssh_validate_packet_into_typed
  have hmlen : aI64VecLenTyped ssh_checked_ssh_meta_new_typed = 12 := ssh_meta_new_hygiene.1
  simp only [hmlen, show ¬ ((12 : Int) < 12) by omega, h_b, h_f, h_bs, h_ml,
             Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
             show ¬ (max_pkt < 0) by omega,
             show (decide (max_pkt > ssh_checked_max_cap_typed)) = false by
               simp only [decide_eq_false_iff_not]; omega,
             show ¬ (end_v - pos < 5) by omega, h_over]
  exact meta_fail_rc_new (-3) (by omega)

/-- Universal RFC 4253 s6 binary packet length/alignment soundness:
    if `packet_length < 12` or `(4 + packet_length) % block_size != 0`,
    `ssh-validate-packet` universally rejects the packet with `-6`. -/
theorem ssh_packet_framing_rejects_bad_len_or_align
    (buf : List Int) (pos end_v bs ml max_pkt flags : Int)
    (h_b : ssh_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true)
    (h_f : ssh_checked_ssh_flags_valid_p_typed flags = true)
    (h_bs : ssh_checked_block_size_valid_p_typed bs = true)
    (h_ml : ssh_checked_mac_len_valid_p_typed ml = true)
    (h_mp0 : 0 ≤ max_pkt) (h_mp1 : max_pkt ≤ ssh_checked_max_cap_typed)
    (h_avail : 5 ≤ end_v - pos)
    (h_plen_le : ssh_checked_read_u32_be_typed buf pos ≤ max_pkt)
    (h_bad : ssh_checked_read_u32_be_typed buf pos < 12 ∨
             ssh_checked_pkt_aligned_p_typed (ssh_checked_read_u32_be_typed buf pos) bs = false) :
    ssh_checked_ssh_validate_packet_typed buf pos end_v bs ml max_pkt flags = -6 := by
  rw [validate_packet_rc_of_into buf pos end_v bs ml max_pkt flags h_b h_f h_bs h_ml h_mp0 h_mp1]
  unfold ssh_checked_ssh_validate_packet_into_typed
  have hmlen : aI64VecLenTyped ssh_checked_ssh_meta_new_typed = 12 := ssh_meta_new_hygiene.1
  have hcond : (if _h : ssh_checked_read_u32_be_typed buf pos < 12 then true
                else !(ssh_checked_pkt_aligned_p_typed (ssh_checked_read_u32_be_typed buf pos) bs)) = true := by
    rcases h_bad with hlt | hna
    · simp only [hlt, ↓reduceDIte]
    · by_cases hlt : ssh_checked_read_u32_be_typed buf pos < 12
      · simp only [hlt, ↓reduceDIte]
      · simp only [hlt, hna, Bool.not_false, ↓reduceDIte]
  simp only [hmlen, show ¬ ((12 : Int) < 12) by omega, h_b, h_f, h_bs, h_ml,
             Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
             show ¬ (max_pkt < 0) by omega,
             show (decide (max_pkt > ssh_checked_max_cap_typed)) = false by
               simp only [decide_eq_false_iff_not]; omega,
             show ¬ (end_v - pos < 5) by omega,
             show ¬ (ssh_checked_read_u32_be_typed buf pos > max_pkt) by omega,
             hcond]
  exact meta_fail_rc_new (-6) (by omega)

/-- Universal RFC 4253 s6 binary packet padding/payload soundness:
    if `padding_length < 4`, `padding_length >= packet_length`, or `payload_len < 1`,
    `ssh-validate-packet` universally rejects the packet with `-6`. -/
theorem ssh_packet_framing_rejects_bad_padding
    (buf : List Int) (pos end_v bs ml max_pkt flags : Int)
    (h_b : ssh_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true)
    (h_f : ssh_checked_ssh_flags_valid_p_typed flags = true)
    (h_bs : ssh_checked_block_size_valid_p_typed bs = true)
    (h_ml : ssh_checked_mac_len_valid_p_typed ml = true)
    (h_mp0 : 0 ≤ max_pkt) (h_mp1 : max_pkt ≤ ssh_checked_max_cap_typed)
    (h_avail : 5 ≤ end_v - pos)
    (h_plen_le : ssh_checked_read_u32_be_typed buf pos ≤ max_pkt)
    (h_plen_ge : 12 ≤ ssh_checked_read_u32_be_typed buf pos)
    (h_align : ssh_checked_pkt_aligned_p_typed (ssh_checked_read_u32_be_typed buf pos) bs = true)
    (h_tot0 : 0 ≤ ssh_checked_add_bounded_typed
        (ssh_checked_add_bounded_typed 4 (ssh_checked_read_u32_be_typed buf pos)) ml)
    (h_tot_le : ssh_checked_add_bounded_typed
        (ssh_checked_add_bounded_typed 4 (ssh_checked_read_u32_be_typed buf pos)) ml ≤ end_v - pos)
    (h_bad : ssh_checked_get_u8_typed buf (pos + 4) < 4 ∨
             ssh_checked_get_u8_typed buf (pos + 4) ≥ ssh_checked_read_u32_be_typed buf pos ∨
             ssh_checked_read_u32_be_typed buf pos - ssh_checked_get_u8_typed buf (pos + 4) - 1 < 1) :
    ssh_checked_ssh_validate_packet_typed buf pos end_v bs ml max_pkt flags = -6 := by
  rw [validate_packet_rc_of_into buf pos end_v bs ml max_pkt flags h_b h_f h_bs h_ml h_mp0 h_mp1]
  unfold ssh_checked_ssh_validate_packet_into_typed
  have hmlen : aI64VecLenTyped ssh_checked_ssh_meta_new_typed = 12 := ssh_meta_new_hygiene.1
  simp only [hmlen, show ¬ ((12 : Int) < 12) by omega, h_b, h_f, h_bs, h_ml,
             Bool.not_true, Bool.false_eq_true, ↓reduceDIte,
             show ¬ (max_pkt < 0) by omega,
             show (decide (max_pkt > ssh_checked_max_cap_typed)) = false by
               simp only [decide_eq_false_iff_not]; omega,
             show ¬ (end_v - pos < 5) by omega,
             show ¬ (ssh_checked_read_u32_be_typed buf pos > max_pkt) by omega,
             show ¬ (ssh_checked_read_u32_be_typed buf pos < 12) by omega,
             h_align,
             show ¬ (ssh_checked_add_bounded_typed
               (ssh_checked_add_bounded_typed 4 (ssh_checked_read_u32_be_typed buf pos)) ml < 0) by omega,
             show ¬ (ssh_checked_add_bounded_typed
               (ssh_checked_add_bounded_typed 4 (ssh_checked_read_u32_be_typed buf pos)) ml > end_v - pos) by omega]
  by_cases h1 : ssh_checked_get_u8_typed buf (pos + 4) < 4 ∨
                ssh_checked_get_u8_typed buf (pos + 4) ≥ ssh_checked_read_u32_be_typed buf pos
  · have hcond : ((decide (ssh_checked_get_u8_typed buf (pos + 4) < 4)) ||
                  (decide (ssh_checked_get_u8_typed buf (pos + 4) ≥ ssh_checked_read_u32_be_typed buf pos))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h1
    simp only [hcond, ↓reduceDIte]
    exact meta_fail_rc_new (-6) (by omega)
  · have hcond : ((decide (ssh_checked_get_u8_typed buf (pos + 4) < 4)) ||
                  (decide (ssh_checked_get_u8_typed buf (pos + 4) ≥ ssh_checked_read_u32_be_typed buf pos))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hpay : ssh_checked_read_u32_be_typed buf pos - ssh_checked_get_u8_typed buf (pos + 4) - 1 < 1 := by
      rcases h_bad with hlt | hge | hp
      · exact False.elim (h1 (Or.inl hlt))
      · exact False.elim (h1 (Or.inr hge))
      · exact hp
    simp only [hcond, Bool.false_eq_true, ↓reduceDIte, hpay]
    exact meta_fail_rc_new (-6) (by omega)

/-- Universal `"none"` cipher/MAC downgrade impossibility in KEXINIT name-lists 2..5:
    whenever `FLAG-ALLOW-NONE-ALG` (bit 2) is clear and a non-empty name-list at index
    `idx in {2, 3, 4, 5}` (enc-c2s, enc-s2c, mac-c2s, mac-s2c) records `"none"` in its
    scanned `none_mask`, `validate-namelist-at` universally rejects it with `-10`. -/
theorem ssh_none_alg_downgrade_impossible
    (buf : List Int) (cur end_v idx flags kf nm : Int)
    (h_idx : 2 ≤ idx ∧ idx ≤ 5)
    (h_no_none : ssh_checked_bit_set_p_typed flags 2 = false)
    (h_avail : 4 ≤ end_v - cur)
    (h_n_pos : 0 < ssh_checked_read_u32_be_typed buf cur)
    (h_n_le : ssh_checked_read_u32_be_typed buf cur ≤ end_v - cur - 4)
    (h_st_nn : 0 ≤ ssh_checked_scan_namelist_loop_typed buf (cur + 4)
        (cur + 4 + ssh_checked_read_u32_be_typed buf cur) (cur + 4) 0 idx kf nm
        (ssh_checked_read_u32_be_typed buf cur))
    (h_none_set : ssh_checked_bit_set_p_typed
        (Int.fdiv (ssh_checked_scan_namelist_loop_typed buf (cur + 4)
          (cur + 4 + ssh_checked_read_u32_be_typed buf cur) (cur + 4) 0 idx kf nm
          (ssh_checked_read_u32_be_typed buf cur)) 64)
        (ssh_checked_none_bit_for_list_typed idx) = true) :
    ssh_checked_validate_namelist_at_typed buf cur end_v idx flags kf nm = -10 := by
  unfold ssh_checked_validate_namelist_at_typed
  have h_nb_pos : 0 < ssh_checked_none_bit_for_list_typed idx := by
    have : idx = 2 ∨ idx = 3 ∨ idx = 4 ∨ idx = 5 := by omega
    rcases this with rfl | rfl | rfl | rfl <;> decide
  simp only [show ¬ (end_v - cur < 4) by omega,
             show ((decide (ssh_checked_read_u32_be_typed buf cur < 0)) ||
                   (decide (ssh_checked_read_u32_be_typed buf cur > end_v - cur - 4))) = false by
               simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
             show ¬ (ssh_checked_read_u32_be_typed buf cur = 0) by omega,
             show ¬ (ssh_checked_scan_namelist_loop_typed buf (cur + 4)
               (cur + 4 + ssh_checked_read_u32_be_typed buf cur) (cur + 4) 0 idx kf nm
               (ssh_checked_read_u32_be_typed buf cur) < 0) by omega,
             show ssh_checked_none_bit_for_list_typed idx > 0 by omega,
             h_none_set, h_no_none, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]

private theorem set_bit_sets_bit (nm b : Int) (hnm : 0 ≤ nm ∧ nm < 16)
    (hb : b = 1 ∨ b = 2 ∨ b = 4 ∨ b = 8) :
    0 ≤ ssh_checked_set_bit_typed nm b ∧
    ssh_checked_bit_set_p_typed (ssh_checked_set_bit_typed nm b) b = true := by
  have hnm' : nm = 0 ∨ nm = 1 ∨ nm = 2 ∨ nm = 3 ∨ nm = 4 ∨ nm = 5 ∨ nm = 6 ∨ nm = 7 ∨
              nm = 8 ∨ nm = 9 ∨ nm = 10 ∨ nm = 11 ∨ nm = 12 ∨ nm = 13 ∨ nm = 14 ∨ nm = 15 := by omega
  rcases hb with rfl | rfl | rfl | rfl <;>
  rcases hnm' with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
                   rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
  exact ⟨by decide, by decide⟩

/-- Universal `"none"` token detection: in cipher/MAC lists `idx in {2, 3, 4, 5}`,
    whenever `match-none?` matches a token, `finish-namelist-tok` sets that list's
    dedicated bit in `none_mask`. -/
theorem ssh_finish_namelist_tok_marks_none
    (buf : List Int) (ts tl idx kf nm : Int)
    (h_idx : 2 ≤ idx ∧ idx ≤ 5)
    (h_tl : 1 ≤ tl ∧ tl ≤ 64)
    (h_kf : 0 ≤ kf ∧ kf < 64)
    (h_nm : 0 ≤ nm ∧ nm < 16)
    (h_match : ssh_checked_match_none_p_typed buf ts tl = true) :
    let st := ssh_checked_finish_namelist_tok_typed buf ts tl idx kf nm
    0 ≤ st ∧ ssh_checked_bit_set_p_typed (Int.fdiv st 64) (ssh_checked_none_bit_for_list_typed idx) = true := by
  dsimp only
  unfold ssh_checked_finish_namelist_tok_typed
  simp only [show ((decide (tl ≤ 0)) || (decide (tl > 64))) = false by
               simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
             show ¬ (idx = 0) by omega,
             show idx ≥ 2 by omega, show idx ≤ 5 by omega,
             h_match, Bool.false_eq_true, ↓reduceDIte]
  unfold ssh_checked_pack_kex_state_typed
  have hnb : ssh_checked_none_bit_for_list_typed idx = 1 ∨
             ssh_checked_none_bit_for_list_typed idx = 2 ∨
             ssh_checked_none_bit_for_list_typed idx = 4 ∨
             ssh_checked_none_bit_for_list_typed idx = 8 := by
    have : idx = 2 ∨ idx = 3 ∨ idx = 4 ∨ idx = 5 := by omega
    rcases this with rfl | rfl | rfl | rfl
    · exact Or.inl rfl
    · exact Or.inr (Or.inl rfl)
    · exact Or.inr (Or.inr (Or.inl rfl))
    · exact Or.inr (Or.inr (Or.inr rfl))
  have ⟨h0, h1⟩ := set_bit_sets_bit nm (ssh_checked_none_bit_for_list_typed idx) h_nm hnb
  have hdiv : Int.fdiv (kf + ssh_checked_set_bit_typed nm (ssh_checked_none_bit_for_list_typed idx) * 64) 64 =
      ssh_checked_set_bit_typed nm (ssh_checked_none_bit_for_list_typed idx) := by
    rw [Int.fdiv_eq_ediv]; omega
  exact ⟨by omega, by rw [hdiv]; exact h1⟩

/-- Universal RFC 4251 s5 canonical `mpint` non-malleability:
    any non-minimal encoding (oversized length `> max_cap`, zero in strictly-positive mode 2,
    non-minimal zero `[0x00]`, redundant leading `0x00` before `< 0x80`, redundant leading
    `0xFF` before `>= 0x80`, or negative value in non-negative/positive modes `1..2`)
    is universally rejected with `-11`. -/
theorem ssh_mpint_canonical_rejects_non_minimal
    (buf : List Int) (pos end_v mode : Int)
    (h_b : ssh_checked_check_bounds_typed (aU8VecLenTyped buf) pos end_v = true)
    (h_m0 : 0 ≤ mode) (h_m1 : mode ≤ 2)
    (h_avail : 4 ≤ end_v - pos)
    (h_mlen_le : ssh_checked_read_u32_be_typed buf pos ≤ end_v - pos - 4)
    (h_bad :
      ssh_checked_read_u32_be_typed buf pos > ssh_checked_max_cap_typed ∨
      (ssh_checked_read_u32_be_typed buf pos = 0 ∧ mode = 2) ∨
      (ssh_checked_read_u32_be_typed buf pos = 1 ∧ ssh_checked_get_u8_typed buf (pos + 4) = 0) ∨
      (ssh_checked_read_u32_be_typed buf pos ≠ 0 ∧ ssh_checked_get_u8_typed buf (pos + 4) = 0 ∧
        ssh_checked_get_u8_typed buf (pos + 4 + 1) < 128) ∨
      (2 ≤ ssh_checked_read_u32_be_typed buf pos ∧ ssh_checked_get_u8_typed buf (pos + 4) = 255 ∧
        128 ≤ ssh_checked_get_u8_typed buf (pos + 4 + 1)) ∨
      (ssh_checked_read_u32_be_typed buf pos ≠ 0 ∧ 1 ≤ mode ∧
        128 ≤ ssh_checked_get_u8_typed buf (pos + 4))) :
    ssh_checked_ssh_validate_mpint_typed buf pos end_v mode = -11 := by
  unfold ssh_checked_ssh_validate_mpint_typed
  simp only [h_b, Bool.not_true, show (decide (mode < 0)) = false by simp; omega,
             show (decide (mode > 2)) = false by simp; omega, Bool.or_self, Bool.false_eq_true,
             ↓reduceDIte, show ¬ (end_v - pos < 4) by omega]
  by_cases hcap : ssh_checked_read_u32_be_typed buf pos > ssh_checked_max_cap_typed
  · simp only [hcap, ↓reduceDIte]
  · simp only [hcap, ↓reduceDIte, show ¬ (ssh_checked_read_u32_be_typed buf pos > end_v - pos - 4) by omega]
    by_cases hzero : ssh_checked_read_u32_be_typed buf pos = 0
    · rcases h_bad with h1 | ⟨_, hm2⟩ | ⟨h1, _⟩ | ⟨hne, _⟩ | ⟨h2, _⟩ | ⟨hne, _⟩
      · exact False.elim (hcap h1)
      · simp only [hzero, hm2, ↓reduceDIte]
      · omega
      · exact False.elim (hne hzero)
      · omega
      · exact False.elim (hne hzero)
    · simp only [hzero, ↓reduceDIte]
      by_cases h_z1 : ssh_checked_get_u8_typed buf (pos + 4) = 0 ∧ ssh_checked_read_u32_be_typed buf pos = 1
      · simp only [h_z1.1, h_z1.2, decide_true, Bool.and_self, ↓reduceDIte]
      · have h_z1f : ((decide (ssh_checked_get_u8_typed buf (pos + 4) = 0)) &&
                      (decide (ssh_checked_read_u32_be_typed buf pos = 1))) = false := by
          simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [h_z1f, Bool.false_eq_true, ↓reduceDIte]
        by_cases h_00 : ssh_checked_get_u8_typed buf (pos + 4) = 0 ∧
                        ssh_checked_get_u8_typed buf (pos + 4 + 1) < 128
        · simp only [h_00.1, h_00.2, decide_true, ↓reduceDIte]
        · have h_00f : (if _h : ssh_checked_get_u8_typed buf (pos + 4) = 0 then
                          decide (ssh_checked_get_u8_typed buf (pos + 4 + 1) < 128) else false) = false := by
            by_cases hb0 : ssh_checked_get_u8_typed buf (pos + 4) = 0
            · simp only [hb0, show ¬ (ssh_checked_get_u8_typed buf (pos + 4 + 1) < 128) by omega,
                         decide_false, ↓reduceDIte]
            · simp only [hb0, ↓reduceDIte]
          simp only [h_00f, Bool.false_eq_true, ↓reduceDIte]
          by_cases h_ff : ssh_checked_get_u8_typed buf (pos + 4) = 255 ∧
                          2 ≤ ssh_checked_read_u32_be_typed buf pos ∧
                          128 ≤ ssh_checked_get_u8_typed buf (pos + 4 + 1)
          · simp only [h_ff.1, show ssh_checked_read_u32_be_typed buf pos ≥ 2 by omega,
                       show ssh_checked_get_u8_typed buf (pos + 4 + 1) ≥ 128 by omega,
                       decide_true, ↓reduceDIte]
          · have h_fff : (if _h : ssh_checked_get_u8_typed buf (pos + 4) = 255 then
                            if _h : ssh_checked_read_u32_be_typed buf pos ≥ 2 then
                              decide (ssh_checked_get_u8_typed buf (pos + 4 + 1) ≥ 128)
                            else false else false) = false := by
              by_cases hb : ssh_checked_get_u8_typed buf (pos + 4) = 255
              · by_cases hl : ssh_checked_read_u32_be_typed buf pos ≥ 2
                · simp only [hb, hl, show ¬ (ssh_checked_get_u8_typed buf (pos + 4 + 1) ≥ 128) by omega,
                             decide_false, ↓reduceDIte]
                · simp only [hb, hl, ↓reduceDIte]
              · simp only [hb, ↓reduceDIte]
            simp only [h_fff, Bool.false_eq_true, ↓reduceDIte]
            rcases h_bad with h1 | ⟨h0, _⟩ | ⟨h1, hb0⟩ | ⟨_, hb0, hb1⟩ | ⟨hl, hb0, hb1⟩ | ⟨_, hm1, hb0⟩
            · exact False.elim (hcap h1)
            · exact False.elim (hzero h0)
            · exact False.elim (h_z1 ⟨hb0, h1⟩)
            · exact False.elim (h_00 ⟨hb0, hb1⟩)
            · exact False.elim (h_ff ⟨hb0, hl, hb1⟩)
            · simp only [show mode ≥ 1 by omega, show ssh_checked_get_u8_typed buf (pos + 4) ≥ 128 by omega,
                         decide_true, Bool.and_self, ↓reduceDIte]

/-- Universal encoder error-leaves-`dst`-untouched guarantee across all four `-into` encoders:
    whenever `*-check` returns `< 0`, `dst` is returned byte-for-byte identical. -/
theorem ssh_encoders_error_leaves_dst_untouched
    (sw comment payload pk src dst : List Int)
    (sw_pos sw_len c_pos c_len pos plen bs pad_byte pk_len n dst_off : Int) :
    (ssh_checked_ssh_encode_banner_check_typed sw sw_pos sw_len comment c_pos c_len
        (aU8VecLenTyped dst) dst_off < 0 →
      ssh_checked_ssh_encode_banner_into_typed sw sw_pos sw_len comment c_pos c_len dst dst_off = dst) ∧
    (ssh_checked_ssh_encode_packet_check_typed payload pos plen bs pad_byte
        (aU8VecLenTyped dst) dst_off < 0 →
      ssh_checked_ssh_encode_packet_into_typed payload pos plen bs pad_byte dst dst_off = dst) ∧
    (ssh_checked_ssh_encode_ed25519_pubkey_check_typed pk pos pk_len
        (aU8VecLenTyped dst) dst_off < 0 →
      ssh_checked_ssh_encode_ed25519_pubkey_into_typed pk pos pk_len dst dst_off = dst) ∧
    (ssh_checked_ssh_encode_string_check_typed src pos n
        (aU8VecLenTyped dst) dst_off < 0 →
      ssh_checked_ssh_encode_string_into_typed src pos n dst dst_off = dst) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro h; unfold ssh_checked_ssh_encode_banner_into_typed; simp only [h, ↓reduceDIte]
  · intro h; unfold ssh_checked_ssh_encode_packet_into_typed; simp only [h, ↓reduceDIte]
  · intro h; unfold ssh_checked_ssh_encode_ed25519_pubkey_into_typed; simp only [h, ↓reduceDIte]
  · intro h; unfold ssh_checked_ssh_encode_string_into_typed; simp only [h, ↓reduceDIte]

/-- Universal RFC 4253 s6 padded packet size & block-size alignment soundness:
    for any `1 <= payload_len <= max_cap` and `block_size in {8, 16}`, the computed pad
    satisfies `4 <= pad <= block_size + 3`, total encoded size `sz = 5 + payload_len + pad >= 16`,
    and `pkt_aligned (sz - 4) block_size = true` (`sz % block_size = 0`). -/
theorem ssh_encode_packet_size_aligned (payload_len bs : Int)
    (h_p0 : 1 ≤ payload_len) (h_p1 : payload_len ≤ ssh_checked_max_cap_typed)
    (h_bs : bs = 8 ∨ bs = 16) :
    let pad := ssh_checked_packet_pad_len_typed payload_len bs
    let sz := ssh_checked_ssh_encode_packet_size_typed payload_len bs
    4 ≤ pad ∧ pad ≤ bs + 3 ∧ sz = 5 + payload_len + pad ∧ 16 ≤ sz ∧
    ssh_checked_pkt_aligned_p_typed (sz - 4) bs = true := by
  dsimp only
  have hcap : ssh_checked_max_cap_typed = 1073741824 := rfl
  have hfix : ssh_checked_max_fixnum_typed = 1152921504606846975 := rfl
  rcases h_bs with rfl | rfl
  · have hpad : 4 ≤ ssh_checked_packet_pad_len_typed payload_len 8 ∧
                ssh_checked_packet_pad_len_typed payload_len 8 ≤ 11 ∧
                (5 + payload_len + ssh_checked_packet_pad_len_typed payload_len 8) % 8 = 0 := by
      unfold ssh_checked_packet_pad_len_typed
      have hf : Int.fmod (5 + payload_len) 8 = (5 + payload_len) % 8 := by
        rw [Int.fmod_eq_emod]; omega
      simp only [show ¬ ((8 : Int) = 16) by omega, ↓reduceDIte, hf]
      by_cases hlt : 8 - (5 + payload_len) % 8 < 4 <;> simp only [hlt, ↓reduceDIte] <;> omega
    have hsz : ssh_checked_ssh_encode_packet_size_typed payload_len 8 =
               5 + payload_len + ssh_checked_packet_pad_len_typed payload_len 8 := by
      unfold ssh_checked_ssh_encode_packet_size_typed ssh_checked_block_size_valid_p_typed
      simp only [show ¬ (payload_len < 1) by omega, show ¬ (payload_len > ssh_checked_max_cap_typed) by omega,
                 ↓reduceDIte, decide_true, Bool.true_or, Bool.not_true, Bool.false_eq_true]
      rw [(ssh_add_bounded_no_overflow 5 payload_len).1 (by omega)]
      rw [(ssh_add_bounded_no_overflow (5 + payload_len) _).1 (by omega)]
      simp only [show ¬ (5 + payload_len + ssh_checked_packet_pad_len_typed payload_len 8 < 16) by omega, ↓reduceDIte]
    refine ⟨hpad.1, hpad.2.1, hsz, by omega, ?_⟩
    rw [hsz]; unfold ssh_checked_pkt_aligned_p_typed
    simp only [show ¬ ((8 : Int) = 16) by omega, ↓reduceDIte, Int.fmod_eq_emod, decide_eq_true_eq]
    omega
  · have hpad : 4 ≤ ssh_checked_packet_pad_len_typed payload_len 16 ∧
                ssh_checked_packet_pad_len_typed payload_len 16 ≤ 19 ∧
                (5 + payload_len + ssh_checked_packet_pad_len_typed payload_len 16) % 16 = 0 := by
      unfold ssh_checked_packet_pad_len_typed
      have hf : Int.fmod (5 + payload_len) 16 = (5 + payload_len) % 16 := by
        rw [Int.fmod_eq_emod]; omega
      simp only [↓reduceDIte, hf]
      by_cases hlt : 16 - (5 + payload_len) % 16 < 4 <;> simp only [hlt, ↓reduceDIte] <;> omega
    have hsz : ssh_checked_ssh_encode_packet_size_typed payload_len 16 =
               5 + payload_len + ssh_checked_packet_pad_len_typed payload_len 16 := by
      unfold ssh_checked_ssh_encode_packet_size_typed ssh_checked_block_size_valid_p_typed
      simp only [show ¬ (payload_len < 1) by omega, show ¬ (payload_len > ssh_checked_max_cap_typed) by omega,
                 ↓reduceDIte, decide_true, Bool.or_true, Bool.not_true, Bool.false_eq_true]
      rw [(ssh_add_bounded_no_overflow 5 payload_len).1 (by omega)]
      rw [(ssh_add_bounded_no_overflow (5 + payload_len) _).1 (by omega)]
      simp only [show ¬ (5 + payload_len + ssh_checked_packet_pad_len_typed payload_len 16 < 16) by omega, ↓reduceDIte]
    refine ⟨hpad.1, hpad.2.1, hsz, by omega, ?_⟩
    rw [hsz]; unfold ssh_checked_pkt_aligned_p_typed
    simp only [↓reduceDIte, Int.fmod_eq_emod, decide_eq_true_eq]
    omega

/-! ## Section 3: Concrete End-to-End Extracted Witnesses -/

private def evalCopyU8 (src : List Int) (i end_v : Int) (dst : List Int) (wp : Int) : Nat → List Int
  | 0 => dst
  | n + 1 =>
    if i ≥ end_v then dst
    else evalCopyU8 src (i + 1) end_v
      (ssh_checked_put_u8_typed dst wp (ssh_checked_get_u8_typed src i)) (wp + 1) n

private theorem evalCopyU8_eq (src : List Int) (i end_v : Int) (dst : List Int) (wp rem : Int)
    (h : rem ≥ 0) :
    ssh_checked_copy_u8_loop_typed src i end_v dst wp rem h =
      evalCopyU8 src i end_v dst wp rem.toNat := by
  induction hn : rem.toNat generalizing i dst wp rem with
  | zero =>
    rw [ssh_checked_copy_u8_loop_typed]
    have hrem : rem = 0 := by omega
    subst hrem; by_cases hge : i ≥ end_v <;> simp only [hge, ↓reduceDIte, evalCopyU8]
    simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte]
  | succ k ih =>
    rw [ssh_checked_copy_u8_loop_typed, evalCopyU8]
    by_cases hge : i ≥ end_v
    · simp only [hge, ↓reduceDIte, ↓reduceIte]
    · simp only [hge, show ¬ (rem ≤ 0) by omega, ↓reduceDIte, ↓reduceIte]
      exact ih (i + 1) _ (wp + 1) (rem - 1) (by omega) (by omega)

private def evalFillU8 (dst : List Int) (wp b : Int) : Nat → List Int
  | 0 => dst
  | n + 1 => evalFillU8 (ssh_checked_put_u8_typed dst wp b) (wp + 1) b n

private theorem evalFillU8_eq (dst : List Int) (wp b rem : Int) (h : rem ≥ 0) :
    ssh_checked_fill_u8_loop_typed dst wp b rem h = evalFillU8 dst wp b rem.toNat := by
  induction hn : rem.toNat generalizing dst wp rem with
  | zero =>
    rw [ssh_checked_fill_u8_loop_typed]
    have hrem : rem = 0 := by omega
    subst hrem; simp only [show (0 : Int) ≤ 0 by omega, ↓reduceDIte, evalFillU8]
  | succ k ih =>
    rw [ssh_checked_fill_u8_loop_typed, evalFillU8]
    simp only [show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
    exact ih _ (wp + 1) (rem - 1) (by omega) (by omega)

private def evalAllAscii (buf : List Int) (i end_v min_b : Int) : Nat → Bool
  | 0 => if i ≥ end_v then true else false
  | n + 1 =>
    if i ≥ end_v then true
    else
      let b := ssh_checked_get_u8_typed buf i
      if b ≥ min_b ∧ b ≤ 126 then evalAllAscii buf (i + 1) end_v min_b n else false

private theorem evalAllAscii_eq (buf : List Int) (i end_v min_b rem : Int) (h : rem ≥ 0) :
    ssh_checked_all_ascii_loop_typed buf i end_v min_b rem h =
      evalAllAscii buf i end_v min_b rem.toNat := by
  induction hn : rem.toNat generalizing i rem with
  | zero =>
    rw [ssh_checked_all_ascii_loop_typed, evalAllAscii]
    have hrem : rem = 0 := by omega
    subst hrem; by_cases hge : i ≥ end_v
    · simp only [hge, ↓reduceDIte, ↓reduceIte]
    · simp only [hge, show (0 : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ k ih =>
    rw [ssh_checked_all_ascii_loop_typed, evalAllAscii]
    by_cases hge : i ≥ end_v
    · simp only [hge, ↓reduceDIte, ↓reduceIte]
    · simp only [hge, show ¬ (rem ≤ 0) by omega, ↓reduceDIte, ↓reduceIte]
      by_cases hb : ssh_checked_get_u8_typed buf i ≥ min_b ∧ ssh_checked_get_u8_typed buf i ≤ 126
      · simp only [hb, show ((decide (ssh_checked_get_u8_typed buf i ≥ min_b)) &&
                             (decide (ssh_checked_get_u8_typed buf i ≤ 126))) = true by
                     simp only [Bool.and_eq_true, decide_eq_true_eq]; exact hb,
                   ↓reduceDIte, ↓reduceIte]
        exact ih (i + 1) (rem - 1) (by omega) (by omega)
      · simp only [hb, show ((decide (ssh_checked_get_u8_typed buf i ≥ min_b)) &&
                             (decide (ssh_checked_get_u8_typed buf i ≤ 126))) = false by
                     simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega,
                   Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]

private def evalScanBanner (buf : List Int) (i pos end_v : Int) (in_c : Bool) (sw_len : Int) : Nat → Int
  | 0 => if i ≥ end_v then (if sw_len = 0 then -2 else -5) else -3
  | n + 1 =>
    if i ≥ end_v then (if sw_len = 0 then -2 else -5)
    else if i - pos ≥ 255 then -3
    else
      let st := ssh_checked_banner_step_typed buf i pos end_v in_c sw_len
      if st = 0 then evalScanBanner buf (i + 1) pos end_v false (sw_len + 1) n
      else if st = 1 then evalScanBanner buf (i + 1) pos end_v true sw_len n
      else st

private theorem evalScanBanner_eq (buf : List Int) (i pos end_v : Int) (in_c : Bool) (sw_len rem : Int)
    (h : rem ≥ 0) :
    ssh_checked_scan_banner_loop_typed buf i pos end_v in_c sw_len rem h =
      evalScanBanner buf i pos end_v in_c sw_len rem.toNat := by
  induction hn : rem.toNat generalizing i in_c sw_len rem with
  | zero =>
    rw [ssh_checked_scan_banner_loop_typed, evalScanBanner]
    have hrem : rem = 0 := by omega
    subst hrem
    by_cases hge : i ≥ end_v
    · simp only [hge, ↓reduceDIte, ↓reduceIte]
      by_cases hsw : sw_len = 0 <;> simp only [hsw, ↓reduceDIte, ↓reduceIte]
    · by_cases h255 : i - pos ≥ 255
      · simp only [hge, h255, ↓reduceDIte, ↓reduceIte]
      · simp only [hge, h255, show (0 : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ k ih =>
    rw [ssh_checked_scan_banner_loop_typed, evalScanBanner]
    by_cases hge : i ≥ end_v
    · simp only [hge, ↓reduceDIte, ↓reduceIte]
      by_cases hsw : sw_len = 0 <;> simp only [hsw, ↓reduceDIte, ↓reduceIte]
    · by_cases h255 : i - pos ≥ 255
      · simp only [hge, h255, ↓reduceDIte, ↓reduceIte]
      · simp only [hge, h255, show ¬ (rem ≤ 0) by omega, ↓reduceDIte, ↓reduceIte]
        by_cases h0 : ssh_checked_banner_step_typed buf i pos end_v in_c sw_len = 0
        · simp only [h0, ↓reduceDIte, ↓reduceIte]
          exact ih (i + 1) false (sw_len + 1) (rem - 1) (by omega) (by omega)
        · by_cases h1 : ssh_checked_banner_step_typed buf i pos end_v in_c sw_len = 1
          · simp only [h0, h1, ↓reduceDIte, ↓reduceIte]
            exact ih (i + 1) true sw_len (rem - 1) (by omega) (by omega)
          · simp only [h0, h1, ↓reduceDIte, ↓reduceIte]

private def evalScanNamelist (buf : List Int) (i end_v ts tl idx kf nm : Int) : Nat → Int
  | 0 => if i ≥ end_v then ssh_checked_finish_namelist_tok_typed buf ts tl idx kf nm else -9
  | n + 1 =>
    if i ≥ end_v then ssh_checked_finish_namelist_tok_typed buf ts tl idx kf nm
    else
      let b := ssh_checked_get_u8_typed buf i
      if b = 44 then
        let st := ssh_checked_finish_namelist_tok_typed buf ts tl idx kf nm
        if st < 0 then st
        else evalScanNamelist buf (i + 1) end_v (i + 1) 0 idx (Int.fmod st 64) (Int.fdiv st 64) n
      else if ssh_checked_namelist_char_p_typed b = true ∧ tl < 64 then
        evalScanNamelist buf (i + 1) end_v ts (tl + 1) idx kf nm n
      else -9

private theorem evalScanNamelist_eq (buf : List Int) (i end_v ts tl idx kf nm rem : Int) (h : rem ≥ 0) :
    ssh_checked_scan_namelist_loop_typed buf i end_v ts tl idx kf nm rem h =
      evalScanNamelist buf i end_v ts tl idx kf nm rem.toNat := by
  induction hn : rem.toNat generalizing i ts tl kf nm rem with
  | zero =>
    rw [ssh_checked_scan_namelist_loop_typed, evalScanNamelist]
    have hrem : rem = 0 := by omega
    subst hrem; by_cases hge : i ≥ end_v
    · simp only [hge, ↓reduceDIte, ↓reduceIte]
    · simp only [hge, show (0 : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ k ih =>
    rw [ssh_checked_scan_namelist_loop_typed, evalScanNamelist]
    by_cases hge : i ≥ end_v
    · simp only [hge, ↓reduceDIte, ↓reduceIte]
    · simp only [hge, show ¬ (rem ≤ 0) by omega, ↓reduceDIte, ↓reduceIte]
      by_cases hc : ssh_checked_get_u8_typed buf i = 44
      · simp only [hc, ↓reduceDIte, ↓reduceIte]
        by_cases hneg : ssh_checked_finish_namelist_tok_typed buf ts tl idx kf nm < 0
        · simp only [hneg, ↓reduceDIte, ↓reduceIte]
        · simp only [hneg, ↓reduceDIte, ↓reduceIte]
          exact ih (i + 1) (i + 1) 0 _ _ (rem - 1) (by omega) (by omega)
      · simp only [hc, ↓reduceDIte, ↓reduceIte]
        by_cases hok : ssh_checked_namelist_char_p_typed (ssh_checked_get_u8_typed buf i) = true ∧ tl < 64
        · simp only [hok, show (ssh_checked_namelist_char_p_typed (ssh_checked_get_u8_typed buf i) &&
                                decide (tl < 64)) = true by
                       simp only [Bool.and_eq_true, decide_eq_true_eq]; exact hok,
                     ↓reduceDIte, ↓reduceIte]
          exact ih (i + 1) ts (tl + 1) kf nm (rem - 1) (by omega) (by omega)
        · simp only [hok, show (ssh_checked_namelist_char_p_typed (ssh_checked_get_u8_typed buf i) &&
                                decide (tl < 64)) = false by
                       simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]
                       by_cases hch : ssh_checked_namelist_char_p_typed (ssh_checked_get_u8_typed buf i) = true
                       · exact Or.inr (fun hlt => hok ⟨hch, hlt⟩)
                       · exact Or.inl (Bool.eq_false_iff.mpr hch),
                     Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]

private def evalValidateNamelistAt (buf : List Int) (cur end_v idx flags kf nm : Int) : Int :=
  if end_v - cur < 4 then -8
  else
    let n := ssh_checked_read_u32_be_typed buf cur
    if n < 0 ∨ n > end_v - cur - 4 then -8
    else if n = 0 then
      if idx < 8 then -9
      else
        let nxt := cur + 4
        if nxt > 1125899906842623 then -1
        else nxt * 1024 + ssh_checked_pack_kex_state_typed kf nm
    else
      let start := cur + 4
      let nxt := start + n
      let st := evalScanNamelist buf start nxt start 0 idx kf nm n.toNat
      if st < 0 then st
      else
        let nnm := Int.fdiv st 64
        let nb := ssh_checked_none_bit_for_list_typed idx
        if nb > 0 ∧ ssh_checked_bit_set_p_typed nnm nb = true ∧
           ssh_checked_bit_set_p_typed flags 2 = false then -10
        else if nxt > 1125899906842623 then -1
        else nxt * 1024 + st

private theorem evalValidateNamelistAt_eq (buf : List Int) (cur end_v idx flags kf nm : Int) :
    ssh_checked_validate_namelist_at_typed buf cur end_v idx flags kf nm =
      evalValidateNamelistAt buf cur end_v idx flags kf nm := by
  unfold ssh_checked_validate_namelist_at_typed evalValidateNamelistAt
  by_cases h1 : end_v - cur < 4
  · simp only [h1, ↓reduceDIte, ↓reduceIte]
  · simp only [h1, ↓reduceDIte, ↓reduceIte]
    by_cases h2 : ssh_checked_read_u32_be_typed buf cur < 0 ∨
                  ssh_checked_read_u32_be_typed buf cur > end_v - cur - 4
    · simp only [h2, show ((decide (ssh_checked_read_u32_be_typed buf cur < 0)) ||
                           (decide (ssh_checked_read_u32_be_typed buf cur > end_v - cur - 4))) = true by
                   simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h2, ↓reduceDIte, ↓reduceIte]
    · simp only [h2, show ((decide (ssh_checked_read_u32_be_typed buf cur < 0)) ||
                           (decide (ssh_checked_read_u32_be_typed buf cur > end_v - cur - 4))) = false by
                   simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                 Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
      by_cases h3 : ssh_checked_read_u32_be_typed buf cur = 0
      · simp only [h3, ↓reduceDIte, ↓reduceIte]
        by_cases hidx : idx < 8
        · simp only [hidx, ↓reduceDIte, ↓reduceIte]
        · simp only [hidx, ↓reduceDIte, ↓reduceIte]
          by_cases hlim : cur + 4 > 1125899906842623 <;> simp only [hlim, ↓reduceDIte, ↓reduceIte]
      · simp only [h3, ↓reduceDIte, ↓reduceIte, evalScanNamelist_eq]
        by_cases h4 : evalScanNamelist buf (cur + 4) (cur + 4 + ssh_checked_read_u32_be_typed buf cur)
            (cur + 4) 0 idx kf nm (ssh_checked_read_u32_be_typed buf cur).toNat < 0
        · simp only [h4, ↓reduceDIte, ↓reduceIte]
        · simp only [h4, ↓reduceDIte, ↓reduceIte]
          by_cases hnb : ssh_checked_none_bit_for_list_typed idx > 0
          · by_cases hset : ssh_checked_bit_set_p_typed
                (Int.fdiv (evalScanNamelist buf (cur + 4) (cur + 4 + ssh_checked_read_u32_be_typed buf cur)
                  (cur + 4) 0 idx kf nm (ssh_checked_read_u32_be_typed buf cur).toNat) 64)
                (ssh_checked_none_bit_for_list_typed idx) = true
            · by_cases hf2 : ssh_checked_bit_set_p_typed flags 2 = false
              · simp only [hnb, hset, hf2, Bool.not_false, ↓reduceDIte, ↓reduceIte, and_self]
              · have hf2t : ssh_checked_bit_set_p_typed flags 2 = true := by
                  cases h : ssh_checked_bit_set_p_typed flags 2 <;> simp_all
                simp only [hnb, hset, hf2, hf2t, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte,
                           Bool.true_eq_false, and_false]
                by_cases hlim : cur + 4 + ssh_checked_read_u32_be_typed buf cur > 1125899906842623 <;>
                  simp only [hlim, ↓reduceDIte, ↓reduceIte]
            · have hsetf : ssh_checked_bit_set_p_typed
                (Int.fdiv (evalScanNamelist buf (cur + 4) (cur + 4 + ssh_checked_read_u32_be_typed buf cur)
                  (cur + 4) 0 idx kf nm (ssh_checked_read_u32_be_typed buf cur).toNat) 64)
                (ssh_checked_none_bit_for_list_typed idx) = false := Bool.eq_false_iff.mpr hset
              simp only [hnb, hset, hsetf, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte, false_and, and_false]
              by_cases hlim : cur + 4 + ssh_checked_read_u32_be_typed buf cur > 1125899906842623 <;>
                simp only [hlim, ↓reduceDIte, ↓reduceIte]
          · simp only [hnb, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte, false_and]
            by_cases hlim : cur + 4 + ssh_checked_read_u32_be_typed buf cur > 1125899906842623 <;>
              simp only [hlim, ↓reduceDIte, ↓reduceIte]

private def evalScanKexinitLists (buf : List Int) (cur end_v idx flags kf nm : Int) : Nat → Int
  | 0 => if idx ≥ 10 then
           if cur > 1125899906842623 then -1 else cur * 1024 + ssh_checked_pack_kex_state_typed kf nm
         else -8
  | n + 1 =>
    if idx ≥ 10 then
      if cur > 1125899906842623 then -1 else cur * 1024 + ssh_checked_pack_kex_state_typed kf nm
    else
      let pk := evalValidateNamelistAt buf cur end_v idx flags kf nm
      if pk < 0 then pk
      else
        let nxt := Int.fdiv pk 1024
        let st := Int.fmod pk 1024
        evalScanKexinitLists buf nxt end_v (idx + 1) flags (Int.fmod st 64) (Int.fdiv st 64) n

private theorem evalScanKexinitLists_eq (buf : List Int) (cur end_v idx flags kf nm rem : Int)
    (h : rem ≥ 0) :
    ssh_checked_scan_kexinit_lists_typed buf cur end_v idx flags kf nm rem h =
      evalScanKexinitLists buf cur end_v idx flags kf nm rem.toNat := by
  induction hn : rem.toNat generalizing cur idx kf nm rem with
  | zero =>
    rw [ssh_checked_scan_kexinit_lists_typed, evalScanKexinitLists]
    have hrem : rem = 0 := by omega
    subst hrem; by_cases h10 : idx ≥ 10
    · simp only [h10, ↓reduceDIte, ↓reduceIte]
      by_cases hlim : cur > 1125899906842623 <;> simp only [hlim, ↓reduceDIte, ↓reduceIte]
    · simp only [h10, show (0 : Int) ≤ 0 by omega, ↓reduceDIte, ↓reduceIte]
  | succ k ih =>
    rw [ssh_checked_scan_kexinit_lists_typed, evalScanKexinitLists]
    by_cases h10 : idx ≥ 10
    · simp only [h10, ↓reduceDIte, ↓reduceIte]
      by_cases hlim : cur > 1125899906842623 <;> simp only [hlim, ↓reduceDIte, ↓reduceIte]
    · simp only [h10, show ¬ (rem ≤ 0) by omega, evalValidateNamelistAt_eq, ↓reduceDIte, ↓reduceIte]
      by_cases hneg : evalValidateNamelistAt buf cur end_v idx flags kf nm < 0
      · simp only [hneg, ↓reduceDIte, ↓reduceIte]
      · simp only [hneg, ↓reduceDIte, ↓reduceIte]
        exact ih _ (idx + 1) _ _ (rem - 1) (by omega) (by omega)

private def bytesOf (s : String) : List Int :=
  s.toList.map (fun c => (c.toNat : Int))

private def u32be (n : Int) : List Int :=
  [(n / 16777216) % 256, (n / 65536) % 256, (n / 256) % 256, n % 256]

private def wireStr (bs : List Int) : List Int :=
  u32be (bs.length : Int) ++ bs

private def wireStrAscii (s : String) : List Int :=
  wireStr (bytesOf s)

private def kexinitPacket (encC2S : String) : List Int :=
  let cookie : List Int := List.replicate 16 1
  let lists : List Int :=
    wireStrAscii "kex-strict-c-v00@openssh.com,curve25519-sha256" ++
    wireStrAscii "ssh-ed25519" ++
    wireStrAscii encC2S ++
    wireStrAscii "chacha20-poly1305@openssh.com" ++
    wireStrAscii "hmac-sha2-256" ++
    wireStrAscii "hmac-sha2-256" ++
    wireStrAscii "none" ++
    wireStrAscii "none" ++
    wireStrAscii "" ++
    wireStrAscii ""
  [20] ++ cookie ++ lists ++ [0, 0, 0, 0, 0]

set_option maxRecDepth 4096 in
/-- Concrete witness: valid RFC 4253 s4.2 banner accepted; NUL smuggling (`-5`),
    bare LF (`-5`), and over-255-byte banner (`-3`) rejected. -/
theorem witness_banner_valid_and_smuggling_rejected :
    let valid := bytesOf "SSH-2.0-OpenSSH_9.9\r\n"
    let nulSmuggle := bytesOf "SSH-2.0-X" ++ [0, 13, 10]
    let bareLf := bytesOf "SSH-2.0-X\n"
    let over255 := bytesOf "SSH-2.0-" ++ List.replicate 246 65 ++ [13, 10]
    ssh_checked_ssh_validate_banner_typed valid 0 21 0 = 21 ∧
    ssh_checked_ssh_banner_valid_p_typed valid 0 21 0 = true ∧
    ssh_checked_ssh_validate_banner_typed nulSmuggle 0 12 0 = -5 ∧
    ssh_checked_ssh_validate_banner_typed bareLf 0 10 0 = -5 ∧
    ssh_checked_ssh_validate_banner_typed over255 0 256 0 = -3 := by
  dsimp only
  simp only [ssh_checked_ssh_banner_valid_p_typed, ssh_checked_ssh_validate_banner_typed,
             ssh_checked_ssh_validate_banner_into_typed, evalScanBanner_eq]
  decide

/-- Concrete witness: valid RFC 4253 s6 binary packet (`NEWKEYS=21`) accepted under
    `FLAG-STRICT-KEX`, while Terrapin `SSH_MSG_IGNORE(2)` and `SSH_MSG_DEBUG(4)`
    are rejected with `-7`. -/
theorem witness_packet_valid_and_terrapin_strict_kex :
    let mkPkt (mt : Int) : List Int := [0, 0, 0, 12, 6, mt, 1, 2, 3, 4, 0, 0, 0, 0, 0, 0]
    ssh_checked_ssh_validate_packet_typed (mkPkt 21) 0 16 8 0 32768 1 = 16 ∧
    ssh_checked_ssh_packet_valid_p_typed (mkPkt 21) 0 16 8 0 32768 1 = true ∧
    ssh_checked_ssh_validate_packet_typed (mkPkt 2) 0 16 8 0 32768 1 = -7 ∧
    ssh_checked_ssh_validate_packet_typed (mkPkt 4) 0 16 8 0 32768 1 = -7 := by
  decide

set_option maxRecDepth 4096 in
/-- Concrete witness: valid 10-list OpenSSH `SSH_MSG_KEXINIT` with
    `kex-strict-c-v00@openssh.com` is accepted and sets `kex-flags` bit 1 in `meta[7]`. -/
theorem witness_kexinit_valid_openssh_strict_kex :
    let pkt := kexinitPacket "chacha20-poly1305@openssh.com"
    let n : Int := (pkt.length : Int)
    let m := ssh_checked_ssh_validate_kexinit_into_typed pkt 0 n 0 ssh_checked_ssh_meta_new_typed
    ssh_checked_ssh_meta_rc_typed m = n ∧
    ssh_checked_get_i64_typed m 1 = 20 ∧
    ssh_checked_get_i64_typed m 7 = 1 := by
  dsimp only
  simp only [ssh_checked_ssh_validate_kexinit_into_typed, evalScanKexinitLists_eq]
  decide

set_option maxRecDepth 4096 in
/-- Concrete witness: `"none"` cipher downgrade in KEXINIT list 2 is rejected with `-10`
    when `FLAG-ALLOW-NONE-ALG` is clear (`flags = 0`) and permitted only when explicitly
    opted in (`flags = 2`). -/
theorem witness_kexinit_none_cipher_downgrade_rejected :
    let pkt := kexinitPacket "none"
    let n : Int := (pkt.length : Int)
    ssh_checked_ssh_validate_kexinit_typed pkt 0 n 0 = -10 ∧
    ssh_checked_ssh_validate_kexinit_typed pkt 0 n 2 = n := by
  dsimp only
  simp only [ssh_checked_ssh_validate_kexinit_typed, ssh_checked_ssh_validate_kexinit_into_typed,
             evalScanKexinitLists_eq]
  decide

/-- Concrete witness: valid RFC 8709 `ssh-ed25519` 51-byte wire public key and
    83-byte wire signature are accepted. -/
theorem witness_ed25519_pubkey_and_sig_valid :
    let pk := wireStrAscii "ssh-ed25519" ++ wireStr (List.replicate 32 7)
    let sig := wireStrAscii "ssh-ed25519" ++ wireStr (List.replicate 64 9)
    ssh_checked_ssh_validate_pubkey_typed pk 0 51 0 = 51 ∧
    ssh_checked_ssh_validate_sig_typed sig 0 83 0 = 83 := by
  decide

/-- Concrete witness: valid RFC 5656 `ecdsa-sha2-nistp256` wire public key (65-byte
    uncompressed `0x04 || X || Y` point) and wire signature (canonical `(r, s)` mpints)
    are accepted. -/
theorem witness_ecdsa_p256_pubkey_and_sig_valid :
    let pk := wireStrAscii "ecdsa-sha2-nistp256" ++
              wireStrAscii "nistp256" ++
              wireStr ([4] ++ List.replicate 64 5)
    let rsBlob := wireStr ([1, 2, 3, 4]) ++ wireStr ([5, 6, 7, 8])
    let sig := wireStrAscii "ecdsa-sha2-nistp256" ++ wireStr rsBlob
    ssh_checked_ssh_validate_pubkey_typed pk 0 (pk.length : Int) 0 = (pk.length : Int) ∧
    ssh_checked_ssh_validate_sig_typed sig 0 (sig.length : Int) 0 = (sig.length : Int) := by
  decide

set_option maxRecDepth 4096 in
/-- Concrete witness: weak RSA-1024 key (`rsa-sha2-256` with 128-byte modulus `< 2048` bits)
    and legacy SHA-1 `ssh-rsa` key without `FLAG-ALLOW-SHA1-RSA` are both rejected with `-12`. -/
theorem witness_weak_rsa1024_and_legacy_ssh_rsa_rejected :
    let eMpint := wireStr [1, 0, 1]
    let n1024 := wireStr ([0, 128] ++ List.replicate 127 1)
    let weakRsa := wireStrAscii "rsa-sha2-256" ++ eMpint ++ n1024
    let legacySha1 := wireStrAscii "ssh-rsa" ++ eMpint ++ n1024
    ssh_checked_ssh_validate_pubkey_typed weakRsa 0 (weakRsa.length : Int) 0 = -12 ∧
    ssh_checked_ssh_validate_pubkey_typed legacySha1 0 (legacySha1.length : Int) 0 = -12 := by
  decide

set_option maxRecDepth 4096 in
/-- Concrete witness: `ssh-encode-banner-into` and `ssh-encode-packet-into` round-trip
    cleanly through `ssh-validate-banner` and `ssh-validate-packet`. -/
theorem witness_encode_banner_and_packet_roundtrip :
    let sw := bytesOf "OpenSSH_9.9"
    let cm := bytesOf "test"
    let bsz := ssh_checked_ssh_encode_banner_size_typed 11 4
    let bdst := ssh_checked_ssh_encode_banner_into_typed sw 0 11 cm 0 4 (List.replicate 26 0) 0
    let pay : List Int := [21, 1, 2, 3]
    let psz := ssh_checked_ssh_encode_packet_size_typed 4 8
    let pdst := ssh_checked_ssh_encode_packet_into_typed pay 0 4 8 0 (List.replicate 16 0) 0
    bsz = 26 ∧
    ssh_checked_ssh_validate_banner_typed bdst 0 26 0 = 26 ∧
    psz = 16 ∧
    ssh_checked_ssh_validate_packet_typed pdst 0 16 8 0 32768 1 = 16 := by
  dsimp only
  simp only [ssh_checked_ssh_validate_banner_typed, ssh_checked_ssh_validate_banner_into_typed,
             ssh_checked_ssh_encode_banner_into_typed, ssh_checked_ssh_encode_banner_check_typed,
             ssh_checked_ssh_encode_packet_into_typed,
             ssh_checked_copy_u8_typed, ssh_checked_fill_u8_typed,
             ssh_checked_all_vchar_p_typed, ssh_checked_all_print_p_typed,
             evalCopyU8_eq, evalFillU8_eq, evalAllAscii_eq, evalScanBanner_eq]
  decide

set_option maxRecDepth 4096 in
/-- Concrete witness: `ssh-encode-ed25519-pubkey-into` and `ssh-encode-string-into`
    round-trip cleanly through `ssh-validate-pubkey` and `read-wire-str-len`. -/
theorem witness_encode_ed25519_pubkey_and_string_roundtrip :
    let rawPk : List Int := List.replicate 32 11
    let pkDst := ssh_checked_ssh_encode_ed25519_pubkey_into_typed rawPk 0 32 (List.replicate 51 0) 0
    let rawStr := bytesOf "ssh"
    let sDst := ssh_checked_ssh_encode_string_into_typed rawStr 0 3 (List.replicate 7 0) 0
    ssh_checked_ssh_validate_pubkey_typed pkDst 0 51 0 = 51 ∧
    ssh_checked_read_wire_str_len_typed sDst 0 7 = 3 := by
  dsimp only
  simp only [ssh_checked_ssh_encode_ed25519_pubkey_into_typed,
             ssh_checked_ssh_encode_string_into_typed,
             ssh_checked_copy_u8_typed, evalCopyU8_eq]
  decide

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
#print axioms ssh_packet_framing_rejects_bad_padding
#print axioms ssh_none_alg_downgrade_impossible
#print axioms ssh_finish_namelist_tok_marks_none
#print axioms ssh_mpint_canonical_rejects_non_minimal
#print axioms ssh_encoders_error_leaves_dst_untouched
#print axioms ssh_encode_packet_size_aligned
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
