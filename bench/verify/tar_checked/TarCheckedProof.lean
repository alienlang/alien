-- @alien-proof: extracted
/-
  TarCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms)
  formal proofs for `lib/tar_checked.aln` (POSIX.1-1988 ustar + POSIX.1-2001 PAX Anti-CVE
  Tar Archive Validator, Entry Indexer, Tar-Slip/Link-Escape Guard & Canonical USTAR Encoders),
  extracted mechanically into `TarCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import AlienTypedPrelude
import TarCheckedExtracted

namespace TarCheckedProof
open AlienPrelude AlienTypedPrelude TarCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Universal Primitives, Bounds, 61-Bit Rounding & Hygiene -/

private theorem put_i64_len (mt : List Int) (i v : Int) :
    aI64VecLenTyped (tar_checked_put_i64_typed mt i v) = aI64VecLenTyped mt := by
  unfold tar_checked_put_i64_typed; split <;> simp only [alien_i64Len_set]

private theorem put_i64_ref_same (mt : List Int) (i v : Int) (h0 : 0 <= i) (h1 : i < aI64VecLenTyped mt) :
    aI64VecRefTyped (tar_checked_put_i64_typed mt i v) i = v := by
  unfold tar_checked_put_i64_typed
  rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
  exact alien_i64Ref_set_same mt i v h0 h1

private theorem put_i64_ref_ne (mt : List Int) (i j v : Int) (hj : 0 <= j) (hne : Ne j i) :
    aI64VecRefTyped (tar_checked_put_i64_typed mt i v) j = aI64VecRefTyped mt j := by
  unfold tar_checked_put_i64_typed; split
  . rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    exact alien_i64Ref_set_ne mt i j v (by omega) hj hne
  . rfl

/-- Universal exact specification of `tar-flags-valid?` (`flags in 0..15`) and flag bit constants. -/
theorem tar_flags_bounds_exact (flags : Int) :
    (tar_checked_tar_flags_valid_p_typed flags = true <-> 0 <= flags /\ flags <= 15) /\
    tar_checked_flag_allow_links_typed = 1 /\
    tar_checked_flag_allow_pax_typed = 2 /\
    tar_checked_flag_allow_gnu_magic_typed = 4 /\
    tar_checked_flag_allow_trailing_typed = 8 := by
  refine And.intro ?_ (by decide)
  simp only [tar_checked_tar_flags_valid_p_typed, Bool.and_eq_true, decide_eq_true_eq]

/-- Universal metadata failure hygiene: `meta-fail` preserves length, writes `err` to slot 0
    (`tar-meta-rc`), clears slots `1..7` to `-1` whenever `len(mt) >= 8`, and leaves
    undersized `mt` (`len(mt) < 8`) completely untouched. -/
theorem tar_meta_fail_clears_all_slots (mt : List Int) (err : Int) :
    aI64VecLenTyped (tar_checked_meta_fail_typed mt err) = aI64VecLenTyped mt /\
    (aI64VecLenTyped mt < 8 -> tar_checked_meta_fail_typed mt err = mt) /\
    (8 <= aI64VecLenTyped mt ->
      tar_checked_tar_meta_rc_typed (tar_checked_meta_fail_typed mt err) = err /\
      aI64VecRefTyped (tar_checked_meta_fail_typed mt err) 0 = err /\
      forall i : Int, 1 <= i -> i < 8 ->
        aI64VecRefTyped (tar_checked_meta_fail_typed mt err) i = -1) := by
  have hlen : aI64VecLenTyped (tar_checked_meta_fail_typed mt err) = aI64VecLenTyped mt := by
    unfold tar_checked_meta_fail_typed tar_checked_meta_write_typed; split <;> simp only [put_i64_len]
  refine And.intro hlen (And.intro (fun h => by simp only [tar_checked_meta_fail_typed,
    tar_checked_meta_write_typed, h, reduceDIte]) (fun hge => ?_))
  have href : forall i : Int, 0 <= i -> i < 8 ->
      aI64VecRefTyped (tar_checked_meta_fail_typed mt err) i = if i = 0 then err else -1 := by
    intro i hi0 hi1; unfold tar_checked_meta_fail_typed tar_checked_meta_write_typed
    rw [dite_eq_right (by omega)]
    have hc : i = 7 \/ i = 6 \/ i = 5 \/ i = 4 \/ i = 3 \/ i = 2 \/ i = 1 \/ i = 0 := by omega
    rcases hc with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
    . repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [put_i64_ref_same _ _ _ (by omega) (by (try simp only [put_i64_len]); omega)]; rfl
  have h0 := href 0 (by omega) (by omega)
  refine And.intro ?_ (And.intro (by simpa using h0) (fun i hi1 hi8 => by
    simpa [show Not (i = 0) by omega] using href i (by omega) hi8))
  unfold tar_checked_tar_meta_rc_typed tar_checked_get_i64_typed
  rw [hlen, dite_eq_right (by omega), dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
  simpa using h0

/-- Universal rejection of invalid arguments (`-1`) and sub-1024-byte truncated spans (`-2`):
    bad flags, out-of-bounds `[start, end)`, `max-entries` outside `1..65536`, or negative /
    overflowing byte caps always fail closed with `-1` and `tar-valid? = false`. -/
theorem tar_validate_bad_flags_and_bounds_rejected
    (buf : List Int) (start end_ flags max_entries max_entry max_total : Int) :
    ((flags < 0 \/ flags > 15 \/
      start < 0 \/ end_ < start \/ end_ > aU8VecLenTyped buf \/
      max_entries < 1 \/ max_entries > 65536 \/
      max_entry < 0 \/ max_entry > tar_checked_max_fixnum_typed \/
      max_total < 0 \/ max_total > tar_checked_max_fixnum_typed) ->
      tar_checked_tar_validate_typed buf start end_ flags max_entries max_entry max_total = -1 /\
      tar_checked_tar_valid_p_typed buf start end_ flags max_entries max_entry max_total = false) /\
    (0 <= flags -> flags <= 15 ->
     0 <= start -> start <= end_ -> end_ <= aU8VecLenTyped buf ->
     1 <= max_entries -> max_entries <= 65536 ->
     0 <= max_entry -> max_entry <= tar_checked_max_fixnum_typed ->
     0 <= max_total -> max_total <= tar_checked_max_fixnum_typed ->
     end_ - start < 1024 ->
      tar_checked_tar_validate_typed buf start end_ flags max_entries max_entry max_total = -2 /\
      tar_checked_tar_valid_p_typed buf start end_ flags max_entries max_entry max_total = false) := by
  have hmeta8 : aI64VecLenTyped tar_checked_tar_meta_new_typed = 8 := by decide
  have hrc := fun e => ((tar_meta_fail_clears_all_slots tar_checked_tar_meta_new_typed e).2.2 (by omega)).1
  have := alien_u8Len_nonneg buf
  unfold tar_checked_tar_valid_p_typed tar_checked_tar_validate_typed tar_checked_tar_validate_into_typed
    tar_checked_validate_core_into_typed tar_checked_fail_out_typed tar_checked_check_bounds_typed
    tar_checked_tar_flags_valid_p_typed
  simp only [show (-1 : Int) < 0 by omega, reduceDIte, hmeta8, hrc]
  refine And.intro (fun h => ?_) (fun hf0 hf1 hs0 hse he1 hme0 hme1 hmb0 hmb1 hmt0 hmt1 hshort => ?_)
  . rw [dite_eq_left (by grind)]; simp only [hrc]; decide
  . rw [dite_eq_right (by grind), dite_eq_right (by simp), dite_eq_left hshort]; simp only [hrc]; decide

/-- Universal 61-bit Tar-Bomb size-rounding safety: `ceil512-bounded` rejects negatives and
    61-bit overflows (`> 2^60 - 512`) with `-1`, and otherwise produces an exact 512-byte-aligned
    padded size in `[sz, sz + 511]` within `0..2^60 - 1`. -/
theorem tar_61bit_size_rounding_safe (sz : Int) :
    (sz < 0 -> tar_checked_ceil512_bounded_typed sz = -1) /\
    (0 <= sz -> sz <= tar_checked_max_fixnum_typed - 511 ->
      let padded := tar_checked_ceil512_bounded_typed sz
      sz <= padded /\ padded < sz + 512 /\
      Int.fmod padded 512 = 0 /\
      0 <= padded /\ padded <= tar_checked_max_fixnum_typed) /\
    (sz > tar_checked_max_fixnum_typed - 511 ->
      tar_checked_ceil512_bounded_typed sz = -1) := by
  unfold tar_checked_ceil512_bounded_typed tar_checked_add_bounded_typed tar_checked_max_fixnum_typed
  simp only [alien_fmod_pos_eq _ 512 (by omega)]; grind

/-- Universal SUID (`04000`), SGID (`02000`), sticky (`01000`), and out-of-range mode prohibition:
    any `mode < 0` or `mode > 511` (`0777`) is universally rejected with `-13` on every allowed
    typeflag in `validate-type-and-mode`, and with `-14` by `tar-encode-hdr-check`. -/
theorem tar_mode_suid_sgid_sticky_forbidden
    (tflag mode flags : Int) (has_pax : Bool)
    (hbad_mode : mode < 0 \/ mode > 511) :
    ((tflag = 0 \/ tflag = 48 \/ tflag = 53) ->
      tar_checked_validate_type_and_mode_typed tflag mode flags has_pax = -13) /\
    ((tflag = 49 \/ tflag = 50) -> tar_checked_flag_set_p_typed flags 1 = true ->
      tar_checked_validate_type_and_mode_typed tflag mode flags has_pax = -13) /\
    (tflag = 120 -> tar_checked_flag_set_p_typed flags 2 = true -> has_pax = false ->
      tar_checked_validate_type_and_mode_typed tflag mode flags has_pax = -13) /\
    (forall (name prefix_ linkname : List Int) (np nl pp pl lp ll uid gid sz mtime dlen doff : Int),
      tar_checked_tar_encode_hdr_check_typed name np nl prefix_ pp pl linkname lp ll
        mode uid gid sz mtime tflag dlen doff = -14) := by
  have hm : ((decide (mode < 0)) || (decide (mode > 511))) = true := by
    simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
  unfold tar_checked_validate_type_and_mode_typed
  refine And.intro (fun ht => ?_) (And.intro (fun ht hf => ?_) (And.intro (fun ht hf hp => ?_) (fun _ _ _ _ _ _
    _ _ _ _ _ _ _ _ _ => ?_)))
  . rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega), dite_eq_left hm]
  . rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega),
      dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega),
      dite_eq_right (by simp only [hf]; decide), dite_eq_left hm]
  . subst ht hp; simp [-tar_checked_flag_set_p_typed, hf, hm]
  . unfold tar_checked_tar_encode_hdr_check_typed; rcases hbad_mode with h | h <;> simp [h]

/-! ## Section 2: Universal Security Invariants (Anti-Tar-Slip, Links, Devices, PAX, Checksum, Encoders) -/

private theorem link_next_st_slash_zero (st : Int)
    (hge : Not (tar_checked_link_next_st_typed 47 st < 0)) :
    tar_checked_link_next_st_typed 47 st = 0 := by
  unfold tar_checked_link_next_st_typed at hge |-
  simp only [show tar_checked_path_byte_bad_p_typed 47 = false by decide, Bool.false_eq_true, reduceDIte] at hge |-
  split <;> simp_all

private theorem link_safe_loop_unfold (buf : List Int) (i st : Nat -> Int) (m : Nat) :
    tar_checked_link_safe_loop_typed buf (i m) (st m) ((m + 1 : Nat) : Int) (by omega) =
      if tar_checked_link_next_st_typed (tar_checked_get_u8_typed buf (i m)) (st m) < 0 then false
      else tar_checked_link_safe_loop_typed buf (i m + 1)
        (tar_checked_link_next_st_typed (tar_checked_get_u8_typed buf (i m)) (st m)) (m : Int) (by omega) := by
  rw [tar_checked_link_safe_loop_typed]
  simp only [dite_eq_right (show Not (((m + 1 : Nat) : Int) <= 0) by omega),
    show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega, dite_eq_ite]

private theorem link_safe_loop_step (buf : List Int) (i st rem : Int) (hrem : 0 < rem) :
    tar_checked_link_safe_loop_typed buf i st rem (by omega) =
      if tar_checked_link_next_st_typed (tar_checked_get_u8_typed buf i) st < 0 then false
      else tar_checked_link_safe_loop_typed buf (i + 1)
        (tar_checked_link_next_st_typed (tar_checked_get_u8_typed buf i) st) (rem - 1) (by omega) := by
  rw [tar_checked_link_safe_loop_typed]; simp only [dite_eq_right (show Not (rem <= 0) by omega), dite_eq_ite]

private theorem link_safe_loop_rejects_bad_byte_nat (k : Nat) :
    forall (buf : List Int) (i st : Int) (j : Int),
    0 <= j -> j < (k : Int) ->
    tar_checked_path_byte_bad_p_typed (tar_checked_get_u8_typed buf (i + j)) = true ->
    tar_checked_link_safe_loop_typed buf i st (k : Int) (by omega) = false := by
  induction k with
  | zero => intro _ _ _ j hj0 hj1; omega
  | succ m ih =>
    intro buf i st j hj0 hj1 hbad
    rw [link_safe_loop_unfold buf (fun _ => i) (fun _ => st) m]
    by_cases hjz : j = 0
    . subst hjz; simp only [Int.add_zero] at hbad
      simp only [tar_checked_link_next_st_typed, hbad, reduceDIte, show (-1 : Int) < 0 by omega, reduceIte]
    . split; rfl
      exact ih buf (i + 1) _ (j - 1) (by omega) (by omega) (by rw [show i + 1 + (j - 1) = i + j by omega]; exact hbad)

private theorem link_safe_loop_rejects_double_slash_nat (k : Nat) :
    forall (buf : List Int) (i st : Int) (j : Int),
    0 <= j -> j + 1 < (k : Int) ->
    tar_checked_get_u8_typed buf (i + j) = 47 ->
    tar_checked_get_u8_typed buf (i + j + 1) = 47 ->
    tar_checked_link_safe_loop_typed buf i st (k : Int) (by omega) = false := by
  induction k with
  | zero => intro _ _ _ j _ hj1; omega
  | succ m ih =>
    intro buf i st j hj0 hj1 h1 h2
    rw [link_safe_loop_unfold buf (fun _ => i) (fun _ => st) m]
    split; rfl
    rename_i hge
    by_cases hjz : j = 0
    . subst hjz; simp only [Int.add_zero] at h1 h2; rw [h1] at hge |-; rw [link_next_st_slash_zero st hge]
      refine Exists.elim (Nat.exists_eq_add_of_le' (show 1 <= m by omega)) (fun m' hm => ?_); subst hm
      rw [link_safe_loop_unfold buf (fun _ => i + 1) (fun _ => 0) m', h2]
      simp only [show tar_checked_link_next_st_typed 47 0 = -1 by decide, show (-1 : Int) < 0 by omega, reduceIte]
    . exact ih buf (i + 1) _ (j - 1) (by omega) (by omega)
        (by rw [show i + 1 + (j - 1) = i + j by omega]; exact h1)
        (by rw [show i + 1 + (j - 1) + 1 = i + j + 1 by omega]; exact h2)

private theorem link_safe_loop_rejects_trailing_slash_nat (k : Nat) :
    forall (buf : List Int) (i st : Int),
    1 <= k ->
    tar_checked_get_u8_typed buf (i + (k : Int) - 1) = 47 ->
    tar_checked_link_safe_loop_typed buf i st (k : Int) (by omega) = false := by
  induction k with
  | zero => intro _ _ _ h; omega
  | succ m ih =>
    intro buf i st hk hlast
    rw [link_safe_loop_unfold buf (fun _ => i) (fun _ => st) m]
    split; rfl
    rename_i hge
    cases m with
    | zero =>
      rw [show i + ((0 + 1 : Nat) : Int) - 1 = i by omega] at hlast; rw [hlast] at hge |-
      rw [link_next_st_slash_zero st hge, tar_checked_link_safe_loop_typed]; simp
    | succ m' =>
      exact ih buf (i + 1) _ (by omega)
        (by rw [show i + 1 + ((m' + 1 : Nat) : Int) - 1 = i + ((m' + 1 + 1 : Nat) : Int) - 1 by omega]; exact hlast)

private theorem link_safe_loop_rejects_dotdot_slash_nat (k : Nat) :
    forall (buf : List Int) (i st : Int) (j : Int),
    0 <= j -> j + 3 < (k : Int) ->
    tar_checked_get_u8_typed buf (i + j) = 47 ->
    tar_checked_get_u8_typed buf (i + j + 1) = 46 ->
    tar_checked_get_u8_typed buf (i + j + 2) = 46 ->
    tar_checked_get_u8_typed buf (i + j + 3) = 47 ->
    tar_checked_link_safe_loop_typed buf i st (k : Int) (by omega) = false := by
  induction k with
  | zero => intro _ _ _ j _ hj1; omega
  | succ m ih =>
    intro buf i st j hj0 hj1 h0 h1 h2 h3
    rw [link_safe_loop_unfold buf (fun _ => i) (fun _ => st) m]
    split; rfl
    rename_i hge
    by_cases hjz : j = 0
    . subst hjz; simp only [Int.add_zero] at h0 h1 h2 h3; rw [h0] at hge |-; rw [link_next_st_slash_zero st hge]
      refine Exists.elim (Nat.exists_eq_add_of_le' (show 3 <= m by omega)) (fun m' hm => ?_); subst hm
      rw [link_safe_loop_unfold buf (fun _ => i + 1) (fun _ => 0) (m' + 2), h1]
      simp only [show tar_checked_link_next_st_typed 46 0 = 1 by decide, show Not ((1 : Int) < 0) by omega, reduceIte]
      rw [link_safe_loop_unfold buf (fun _ => i + 1 + 1) (fun _ => 1) (m' + 1), show i + 1 + 1 = i + 2 by omega, h2]
      simp only [show tar_checked_link_next_st_typed 46 1 = 2 by decide, show Not ((2 : Int) < 0) by omega, reduceIte]
      rw [link_safe_loop_unfold buf (fun _ => i + 2 + 1) (fun _ => 2) m', show i + 2 + 1 = i + 3 by omega, h3]
      simp only [show tar_checked_link_next_st_typed 47 2 = -1 by decide, show (-1 : Int) < 0 by omega, reduceIte]
    . exact ih buf (i + 1) _ (j - 1) (by omega) (by omega)
        (by rw [show i + 1 + (j - 1) = i + j by omega]; exact h0)
        (by rw [show i + 1 + (j - 1) + 1 = i + j + 1 by omega]; exact h1)
        (by rw [show i + 1 + (j - 1) + 2 = i + j + 2 by omega]; exact h2)
        (by rw [show i + 1 + (j - 1) + 3 = i + j + 3 by omega]; exact h3)

/-- Universal CVE-2007-4559 Tar-Slip impossibility for `tar-path-safe?`:
    for ANY buffer `buf` and ANY slice `[pos, pos + plen)`, `tar-path-safe?` rejects:
    (1) empty/negative paths, (2) leading `'/'`, (3) any bad byte (NUL/CTL `< 0x20`, DEL `0x7F`,
    backslash `'\\'`, colon `':'`), (4) `"."` and `".."`, (5) leading `"./"` and `"../"`,
    (6) double slash `"//"`, (7) trailing `'/'`, and (8) interior `"/../"` traversal. -/
theorem tar_path_safe_rejects_tar_slip (buf : List Int) (pos plen : Int) :
    (plen <= 0 -> tar_checked_tar_path_safe_p_typed buf pos plen = false) /\
    (tar_checked_get_u8_typed buf pos = 47 ->
      tar_checked_tar_path_safe_p_typed buf pos plen = false) /\
    ((exists j : Int, 0 <= j /\ j < plen /\
        (tar_checked_get_u8_typed buf (pos + j) < 32 \/
         tar_checked_get_u8_typed buf (pos + j) = 127 \/
         tar_checked_get_u8_typed buf (pos + j) = 92 \/
         tar_checked_get_u8_typed buf (pos + j) = 58)) ->
      tar_checked_tar_path_safe_p_typed buf pos plen = false) /\
    (plen = 1 -> tar_checked_get_u8_typed buf pos = 46 ->
      tar_checked_tar_path_safe_p_typed buf pos plen = false) /\
    (plen = 2 -> tar_checked_get_u8_typed buf pos = 46 ->
      tar_checked_get_u8_typed buf (pos + 1) = 46 ->
      tar_checked_tar_path_safe_p_typed buf pos plen = false) /\
    (plen >= 2 -> tar_checked_get_u8_typed buf pos = 46 ->
      tar_checked_get_u8_typed buf (pos + 1) = 47 ->
      tar_checked_tar_path_safe_p_typed buf pos plen = false) /\
    (plen >= 3 -> tar_checked_get_u8_typed buf pos = 46 ->
      tar_checked_get_u8_typed buf (pos + 1) = 46 ->
      tar_checked_get_u8_typed buf (pos + 2) = 47 ->
      tar_checked_tar_path_safe_p_typed buf pos plen = false) /\
    ((exists j : Int, 0 <= j /\ j + 1 < plen /\
        tar_checked_get_u8_typed buf (pos + j) = 47 /\
        tar_checked_get_u8_typed buf (pos + j + 1) = 47) ->
      tar_checked_tar_path_safe_p_typed buf pos plen = false) /\
    (plen >= 1 -> tar_checked_get_u8_typed buf (pos + plen - 1) = 47 ->
      tar_checked_tar_path_safe_p_typed buf pos plen = false) /\
    ((exists j : Int, 0 <= j /\ j + 3 < plen /\
        tar_checked_get_u8_typed buf (pos + j) = 47 /\
        tar_checked_get_u8_typed buf (pos + j + 1) = 46 /\
        tar_checked_get_u8_typed buf (pos + j + 2) = 46 /\
        tar_checked_get_u8_typed buf (pos + j + 3) = 47) ->
      tar_checked_tar_path_safe_p_typed buf pos plen = false) := by
  have hps : forall p : Int, (hp : 0 < p) -> tar_checked_tar_path_safe_p_typed buf pos p =
      if tar_checked_check_span_typed (aU8VecLenTyped buf) pos p = true
      then tar_checked_link_safe_loop_typed buf pos 0 p (by omega) &&
        !tar_checked_path_device_loop_typed buf pos 0 false p (by omega) else false := by
    intro p hp; unfold tar_checked_tar_path_safe_p_typed tar_checked_tar_link_safe_p_typed
    simp only [show p > 0 by omega, show (0 : Int) >= 0 by omega, show (0 : Int) <= 1048576 by omega,
      reduceDIte, dite_eq_ite, reduceIte]
    cases tar_checked_link_safe_loop_typed buf pos 0 p (by omega) <;>
      simp only [Bool.true_and, Bool.false_and, reduceIte, Bool.false_eq_true]
  have hk : forall p : Int, 0 < p -> exists k : Nat, p = (k : Int) :=
    fun p hp => Exists.intro p.toNat (Int.toNat_of_nonneg (by omega)).symm
  have hz : forall i st : Int, tar_checked_link_safe_loop_typed buf i st 0 (by omega) = decide (st = 3) := by
    intro i st; rw [tar_checked_link_safe_loop_typed]; simp
  have hst := link_safe_loop_step buf
  refine And.intro (fun hle => ?_) (And.intro (fun h0 => ?_) (And.intro (fun hex => ?_) (And.intro (fun h1 h0 => ?_)
    (And.intro (fun h2 h0 h1 => ?_) (And.intro (fun h2 h0 h1 => ?_) (And.intro (fun h3 h0 h1 h2 => ?_)
    (And.intro (fun hex => ?_) (And.intro (fun h1 hl => ?_) (fun hex => ?_)))))))))
  . unfold tar_checked_tar_path_safe_p_typed tar_checked_tar_link_safe_p_typed
    simp only [show Not (plen > 0) by omega, reduceDIte]
  . by_cases hp : plen <= 0
    . unfold tar_checked_tar_path_safe_p_typed tar_checked_tar_link_safe_p_typed
      simp only [show Not (plen > 0) by omega, reduceDIte]
    . rw [hps plen (by omega), hst pos 0 plen (by omega), h0]
      simp only [show tar_checked_link_next_st_typed 47 0 = -1 by decide, show (-1 : Int) < 0 by omega,
        reduceIte, Bool.false_and, ite_self]
  . refine Exists.elim hex (fun j hj => ?_)
    refine Exists.elim (hk plen (by omega)) (fun k hk' => ?_); subst hk'
    rw [hps _ (by omega), link_safe_loop_rejects_bad_byte_nat k buf pos 0 j hj.1 hj.2.1
      (by simp only [tar_checked_path_byte_bad_p_typed, Bool.or_eq_true, decide_eq_true_eq]; omega), Bool.false_and, ite_self]
  . subst h1; rw [hps 1 (by omega), hst pos 0 1 (by omega), h0]
    simp only [show tar_checked_link_next_st_typed 46 0 = 1 by decide, show Not ((1 : Int) < 0) by omega,
      reduceIte, show (1 : Int) - 1 = 0 by rfl, hz]; simp
  . subst h2; rw [hps 2 (by omega), hst pos 0 2 (by omega), h0]
    simp only [show tar_checked_link_next_st_typed 46 0 = 1 by decide, show Not ((1 : Int) < 0) by omega,
      reduceIte, show (2 : Int) - 1 = 1 by rfl]
    rw [hst (pos + 1) 1 1 (by omega), h1]
    simp only [show tar_checked_link_next_st_typed 46 1 = 2 by decide, show Not ((2 : Int) < 0) by omega,
      reduceIte, show (1 : Int) - 1 = 0 by rfl, hz]; simp
  . rw [hps plen (by omega), hst pos 0 plen (by omega), h0]
    simp only [show tar_checked_link_next_st_typed 46 0 = 1 by decide, show Not ((1 : Int) < 0) by omega, reduceIte]
    rw [hst (pos + 1) 1 (plen - 1) (by omega), h1]
    simp only [show tar_checked_link_next_st_typed 47 1 = -1 by decide, show (-1 : Int) < 0 by omega,
      reduceIte, Bool.false_and, ite_self]
  . rw [hps plen (by omega), hst pos 0 plen (by omega), h0]
    simp only [show tar_checked_link_next_st_typed 46 0 = 1 by decide, show Not ((1 : Int) < 0) by omega, reduceIte]
    rw [hst (pos + 1) 1 (plen - 1) (by omega), h1]
    simp only [show tar_checked_link_next_st_typed 46 1 = 2 by decide, show Not ((2 : Int) < 0) by omega, reduceIte]
    rw [hst (pos + 1 + 1) 2 (plen - 1 - 1) (by omega), show pos + 1 + 1 = pos + 2 by omega, h2]
    simp only [show tar_checked_link_next_st_typed 47 2 = -1 by decide, show (-1 : Int) < 0 by omega,
      reduceIte, Bool.false_and, ite_self]
  . refine Exists.elim hex (fun j hj => ?_)
    refine Exists.elim (hk plen (by omega)) (fun k hk' => ?_); subst hk'
    rw [hps _ (by omega), link_safe_loop_rejects_double_slash_nat k buf pos 0 j hj.1 hj.2.1 hj.2.2.1 hj.2.2.2,
      Bool.false_and, ite_self]
  . refine Exists.elim (hk plen (by omega)) (fun k hk' => ?_); subst hk'
    rw [hps _ (by omega), link_safe_loop_rejects_trailing_slash_nat k buf pos 0 (by omega) hl, Bool.false_and, ite_self]
  . refine Exists.elim hex (fun j hj => ?_)
    refine Exists.elim (hk plen (by omega)) (fun k hk' => ?_); subst hk'
    rw [hps _ (by omega), link_safe_loop_rejects_dotdot_slash_nat k buf pos 0 j hj.1 hj.2.1 hj.2.2.1 hj.2.2.2.1
      hj.2.2.2.2.1 hj.2.2.2.2.2, Bool.false_and, ite_self]

private def strBytes (s : String) : List Int :=
  s.toList.map (fun c => (c.toNat : Int))

/-- What follows `COM` or `LPT` in a device name: a digit, or a superscript 1, 2 or 3 in UTF-8. -/
def windowsPortTails : List (List Int) :=
  (List.range 10).map (fun (d : Nat) => [48 + (d : Int)]) ++ [[194, 185], [194, 178], [194, 179]]

/-- Every Windows device name in lowercase bytes. -/
def windowsDeviceStems : List (List Int) :=
  ["con", "prn", "aux", "nul", "conin$", "conout$", "clock$"].map strBytes ++
  windowsPortTails.map (fun t => strBytes "com" ++ t) ++ windowsPortTails.map (fun t => strBytes "lpt" ++ t)

/-- ASCII lowercase of one byte. -/
def asciiLower (b : Int) : Int := if 65 <= b /\ b <= 90 then b + 32 else b

/-- Packed key that `path-device-loop` holds after reading the stem bytes `w`. -/
def deviceStemKey (key : Int) (w : List Int) : Int :=
  w.foldl (fun k b => tar_checked_device_key_step_typed b k false) key

/-- Spaces do not end a device stem: only the next `.`, `/` or the end of the name does. -/
private theorem device_loop_true_of_spaces (s : Nat) :
    forall (buf : List Int) (i key rem : Int) (gap : Bool) (h : rem >= 0),
    tar_checked_device_key_p_typed key = true ->
    (forall m : Nat, m < s -> tar_checked_get_u8_typed buf (i + (m : Int)) = 32) ->
    (s : Int) <= rem ->
    ((s : Int) = rem \/ tar_checked_get_u8_typed buf (i + (s : Int)) = 46 \/
      tar_checked_get_u8_typed buf (i + (s : Int)) = 47) ->
    tar_checked_path_device_loop_typed buf i key gap rem h = true := by
  induction s with
  | zero =>
    intro buf i key rem gap h hkey _ _ hend
    unfold tar_checked_path_device_loop_typed
    by_cases hr : rem <= 0
    . simp only [hr, reduceDIte]; exact hkey
    . simp only [Int.ofNat_zero, Int.add_zero] at hend
      have hb : tar_checked_get_u8_typed buf i = 46 \/ tar_checked_get_u8_typed buf i = 47 := by
        rcases hend with h0 | h0
        . omega
        . exact h0
      rcases hb with h0 | h0 <;> simp only [hr, h0, hkey, decide_true, Bool.true_or, Bool.or_true, reduceDIte]
  | succ m ih =>
    intro buf i key rem gap h hkey hsp hle hend
    unfold tar_checked_path_device_loop_typed
    have h32 : tar_checked_get_u8_typed buf i = 32 := by
      have h0 := hsp 0 (by omega)
      simpa only [Int.ofNat_zero, Int.add_zero] using h0
    simp only [show Not (rem <= 0) by omega, reduceDIte, h32]
    simp only [show Not ((32 : Int) = 47) by omega, show Not ((32 : Int) = 46) by omega, decide_false, Bool.or_false,
      Bool.false_eq_true, reduceDIte]
    apply ih buf (i + 1) key (rem - 1) true (by omega) hkey
    . intro q hq
      rw [show i + 1 + (q : Int) = i + ((q + 1 : Nat) : Int) by omega]
      exact hsp (q + 1) (by omega)
    . omega
    . rw [show i + 1 + (m : Int) = i + ((m + 1 : Nat) : Int) by omega]
      rcases hend with h0 | h0
      . left; omega
      . right; exact h0

private theorem dite_true_or (c : Bool) {b : Bool} (h : b = true) : (if _h : c = true then true else b) = true := by
  cases c
  . exact h
  . rfl

/-- Reading stem bytes `w` from key `key` leaves `path-device-loop` at key `deviceStemKey key w`. -/
private theorem device_loop_true_of_stem (w : List Int) :
    forall (buf : List Int) (i key rem : Int) (h : rem >= 0) (hle : (w.length : Int) <= rem),
    (forall x, List.Mem x w -> x != 32 /\ x != 46 /\ x != 47) ->
    (forall (m : Nat) (hm : m < w.length), tar_checked_get_u8_typed buf (i + (m : Int)) = w[m]) ->
    tar_checked_path_device_loop_typed buf (i + (w.length : Int)) (deviceStemKey key w) false
      (rem - (w.length : Int)) (by omega) = true ->
    tar_checked_path_device_loop_typed buf i key false rem h = true := by
  induction w with
  | nil =>
    intro buf i key rem h hle _ _ hloop
    simpa only [List.length_nil, Int.ofNat_zero, Int.add_zero, Int.sub_zero, deviceStemKey, List.foldl_nil] using hloop
  | cons a w ih =>
    intro buf i key rem h hle hsep hw hloop
    have ha : tar_checked_get_u8_typed buf i = a := by
      have h0 := hw 0 (by simp only [List.length_cons]; omega)
      simpa only [Int.ofNat_zero, Int.add_zero, List.getElem_cons_zero] using h0
    have hs := hsep a (List.Mem.head w)
    simp only [bne_iff_ne, ne_eq] at hs
    simp only [List.length_cons] at hle hloop
    unfold tar_checked_path_device_loop_typed
    simp only [show Not (rem <= 0) by omega, reduceDIte, ha, hs.1, hs.2.1, hs.2.2, decide_false, Bool.or_false,
      Bool.false_eq_true]
    refine dite_true_or _ ?_
    apply ih buf (i + 1) (tar_checked_device_key_step_typed a key false) (rem - 1) (by omega) (by omega)
    . intro x hx; exact hsep x (List.Mem.tail a hx)
    . intro m hm
      have h0 := hw (m + 1) (by simp only [List.length_cons]; omega)
      rw [show i + 1 + (m : Int) = i + ((m + 1 : Nat) : Int) by omega]
      simpa only [List.getElem_cons_succ] using h0
    . have e1 : i + 1 + (w.length : Int) = i + ((w.length + 1 : Nat) : Int) := by omega
      have e2 : rem - 1 - (w.length : Int) = rem - ((w.length + 1 : Nat) : Int) := by omega
      simp only [e1, e2]
      exact hloop

/-- A device found from the component after the `/` at offset `j` is found from any earlier state. -/
private theorem device_loop_true_of_later (j : Nat) :
    forall (buf : List Int) (i key rem : Int) (gap : Bool) (h : rem >= 0) (hj : (j : Int) < rem),
    tar_checked_get_u8_typed buf (i + (j : Int)) = 47 ->
    tar_checked_path_device_loop_typed buf (i + (j : Int) + 1) 0 false (rem - (j : Int) - 1) (by omega) = true ->
    tar_checked_path_device_loop_typed buf i key gap rem h = true := by
  induction j with
  | zero =>
    intro buf i key rem gap h hj h47 hloop
    simp only [Int.ofNat_zero, Int.add_zero, Int.sub_zero] at h47 hloop
    unfold tar_checked_path_device_loop_typed
    simp only [show Not (rem <= 0) by omega, reduceDIte, h47, hloop]
    repeat' (first | rfl | split)
  | succ m ih =>
    intro buf i key rem gap h hj h47 hloop
    have next : forall (key' : Int) (gap' : Bool),
        tar_checked_path_device_loop_typed buf (i + 1) key' gap' (rem - 1) (by omega) = true := by
      intro key' gap'
      apply ih buf (i + 1) key' (rem - 1) gap' (by omega) (by omega)
      . rw [show i + 1 + (m : Int) = i + ((m + 1 : Nat) : Int) by omega]; exact h47
      . have e1 : i + 1 + (m : Int) + 1 = i + ((m + 1 : Nat) : Int) + 1 := by omega
        have e2 : rem - 1 - (m : Int) - 1 = rem - ((m + 1 : Nat) : Int) - 1 := by omega
        simp only [e1, e2]
        exact hloop
    unfold tar_checked_path_device_loop_typed
    simp only [show Not (rem <= 0) by omega, reduceDIte, next]
    split <;> simp only [dite_eq_ite, ite_self]

private theorem device_key_step_lower (b k : Int) :
    tar_checked_device_key_step_typed (asciiLower b) k false = tar_checked_device_key_step_typed b k false := by
  unfold tar_checked_device_key_step_typed asciiLower
  by_cases h : 65 <= b /\ b <= 90
  . simp only [h, and_self, reduceIte, ge_iff_le, decide_true, Bool.and_self, reduceDIte,
      show Not (b + 32 <= 90) by omega, decide_false, Bool.and_false, Bool.false_eq_true]
  . simp only [h, reduceIte]

/-- The key of a stem does not depend on its letter case. -/
private theorem device_stem_key_lower (w : List Int) :
    forall k : Int, deviceStemKey k (w.map asciiLower) = deviceStemKey k w := by
  induction w with
  | nil => intro k; rfl
  | cons a w ih =>
    intro k
    simp only [deviceStemKey, List.map_cons, List.foldl_cons, device_key_step_lower]
    exact ih _

/-- Every device name is known: `device-key?` accepts the packed key of every name in
    `windowsDeviceStems` in any letter case, so the proof fails as soon as the code drops one of them. -/
theorem tar_device_key_covers_every_windows_name (w : List Int)
    (hdev : List.Mem (w.map asciiLower) windowsDeviceStems) :
    tar_checked_device_key_p_typed (deviceStemKey 0 w) = true := by
  have hall : windowsDeviceStems.all (fun s => tar_checked_device_key_p_typed (deviceStemKey 0 s)) = true := by
    decide +kernel
  rw [<- device_stem_key_lower w 0]
  exact List.all_eq_true.mp hall _ hdev

/-- No device name holds a space, a `.` or a `/`. -/
private theorem device_stem_no_separator (w : List Int) (hdev : List.Mem (w.map asciiLower) windowsDeviceStems) :
    forall x, List.Mem x w -> x != 32 /\ x != 46 /\ x != 47 := by
  have hall : windowsDeviceStems.all (fun s => s.all (fun b => b != 32 && b != 46 && b != 47)) = true := by
    decide +kernel
  intro x hx
  have hb := List.all_eq_true.mp (List.all_eq_true.mp hall _ hdev) _ (List.mem_map_of_mem (f := asciiLower) hx)
  have hfix : forall c : Int, c = 32 \/ c = 46 \/ c = 47 -> asciiLower c = c := by
    intro c hc; unfold asciiLower; rw [ite_eq_right (by omega)]
  simp only [Bool.and_eq_true, bne_iff_ne, ne_eq] at hb |-
  refine And.intro ?_ (And.intro ?_ ?_) <;> intro h <;> rw [hfix x (by omega)] at hb <;> omega

/-- A device in the component at offset `j` makes `tar-link-safe?` and `tar-path-safe?` reject the path. -/
private theorem link_safe_false_of_component (buf : List Int) (pos plen depth : Int) (is_sym : Bool) (j : Nat)
    (hj : (j : Int) <= plen) (h : plen - (j : Int) >= 0)
    (hstart : j = 0 \/ tar_checked_get_u8_typed buf (pos + (j : Int) - 1) = 47)
    (hcomp : tar_checked_path_device_loop_typed buf (pos + (j : Int)) 0 false (plen - (j : Int)) h = true) :
    tar_checked_tar_link_safe_p_typed buf pos plen depth is_sym = false /\
    tar_checked_tar_path_safe_p_typed buf pos plen = false := by
  have hloop : tar_checked_path_device_loop_typed buf pos 0 false plen (by omega) = true := by
    cases j with
    | zero => simpa only [Int.ofNat_zero, Int.add_zero, Int.sub_zero] using hcomp
    | succ q =>
      have h47 : tar_checked_get_u8_typed buf (pos + ((q + 1 : Nat) : Int) - 1) = 47 := by
        rcases hstart with h0 | h0
        . omega
        . exact h0
      apply device_loop_true_of_later q buf pos 0 plen false (by omega) (by omega)
      . rw [show pos + (q : Int) = pos + ((q + 1 : Nat) : Int) - 1 by omega]; exact h47
      . have e1 : pos + (q : Int) + 1 = pos + ((q + 1 : Nat) : Int) := by omega
        have e2 : plen - (q : Int) - 1 = plen - ((q + 1 : Nat) : Int) := by omega
        simp only [e1, e2]
        exact hcomp
  have hsafe : forall (d : Int) (b : Bool), tar_checked_tar_link_safe_p_typed buf pos plen d b = false := by
    intro d b
    unfold tar_checked_tar_link_safe_p_typed
    simp only [hloop, Bool.not_true, dite_eq_ite, ite_self]
  exact And.intro (hsafe depth is_sym) (by unfold tar_checked_tar_path_safe_p_typed; exact hsafe 0 false)

/-- Universal Windows device rejection for `tar-link-safe?`, which checks member names, ustar prefixes, PAX paths and
    link targets when reading and when encoding: a path with a component whose stem `w` is a Windows device name in any
    letter case is refused, for any component offset `j` and number `s` of trailing spaces,
    whether the stem ends at the end of the path, at a `/`, or at the `.` of an extension. -/
theorem tar_link_safe_rejects_windows_device (buf : List Int) (pos plen depth : Int) (is_sym : Bool) (j s : Nat) (w : List Int)
    (hdev : List.Mem (w.map asciiLower) windowsDeviceStems)
    (hstart : j = 0 \/ tar_checked_get_u8_typed buf (pos + (j : Int) - 1) = 47)
    (hw : forall (m : Nat) (hm : m < w.length), tar_checked_get_u8_typed buf (pos + (j : Int) + (m : Int)) = w[m])
    (hsp : forall m : Nat, m < s ->
      tar_checked_get_u8_typed buf (pos + (j : Int) + (w.length : Int) + (m : Int)) = 32)
    (hlen : (j : Int) + (w.length : Int) + (s : Int) <= plen)
    (hend : (j : Int) + (w.length : Int) + (s : Int) = plen \/
      tar_checked_get_u8_typed buf (pos + (j : Int) + (w.length : Int) + (s : Int)) = 46 \/
      tar_checked_get_u8_typed buf (pos + (j : Int) + (w.length : Int) + (s : Int)) = 47) :
    tar_checked_tar_link_safe_p_typed buf pos plen depth is_sym = false /\
    tar_checked_tar_path_safe_p_typed buf pos plen = false := by
  have hkey := tar_device_key_covers_every_windows_name w hdev
  have hsep := device_stem_no_separator w hdev
  have hcomp : tar_checked_path_device_loop_typed buf (pos + (j : Int)) 0 false (plen - (j : Int)) (by omega) = true := by
    apply device_loop_true_of_stem w buf (pos + (j : Int)) 0 (plen - (j : Int)) (by omega) (by omega) hsep hw
    apply device_loop_true_of_spaces s buf _ _ _ false (by omega) hkey hsp (by omega)
    rcases hend with h0 | h0
    . left; omega
    . right; exact h0
  exact link_safe_false_of_component buf pos plen depth is_sym j (by omega) (by omega) hstart hcomp

/-- UTF-8 bytes of the scalar value `c` (RFC 3629, section 3). -/
def utf8Char (c : Nat) : List Int :=
  if c < 128 then [(c : Int)]
  else if c < 2048 then [192 + (c : Int) / 64, 128 + (c : Int) % 64]
  else if c < 65536 then [224 + (c : Int) / 4096, 128 + (c : Int) / 64 % 64, 128 + (c : Int) % 64]
  else [240 + (c : Int) / 262144, 128 + (c : Int) / 4096 % 64, 128 + (c : Int) / 64 % 64, 128 + (c : Int) % 64]

/-- `w` is valid UTF-8: the bytes of some scalar values, which are at most U+10FFFF and not surrogates. -/
def IsUtf8 (w : List Int) : Prop :=
  Exists (fun cs : List Nat =>
    (forall c, List.Mem c cs -> c < 55296 \/ (57344 <= c /\ c < 1114112)) /\ w = cs.flatMap utf8Char)

/-- Whether `utf8-next-st` reads all of `w` from state `st` and ends between characters. -/
private def utf8Run (st : Int) : List Int -> Bool
  | [] => decide (st = 0)
  | b :: w => if tar_checked_utf8_next_st_typed b st < 0 then false else utf8Run (tar_checked_utf8_next_st_typed b st) w

private theorem utf8_run_cons {b st n : Int} (w : List Int) (h : tar_checked_utf8_next_st_typed b st = n) (hn : 0 <= n) :
    utf8Run st (b :: w) = utf8Run n w := by
  simp only [utf8Run, h, show Not (n < 0) by omega, reduceIte]

/-- Rows `(st, lo, hi, n)`: in state `st` the next byte must be from `lo` to `hi`, and then the state is `n`. -/
private def utf8More : List (Prod Int (Prod Int (Prod Int Int))) :=
  [(1, 128, 191, 0), (2, 128, 191, 1), (3, 128, 191, 2), (4, 160, 191, 1),
   (5, 128, 159, 1), (6, 144, 191, 2), (7, 128, 143, 2)]

/-- `utf8-next-st` is the UTF-8 grammar of RFC 3629, section 4: which first bytes there are, how many bytes follow, and
    which second bytes `E0`, `ED`, `F0` and `F4` allow. -/
theorem tar_utf8_next_st_exact (b : Int) :
    ((b < 128 -> tar_checked_utf8_next_st_typed b 0 = 0) /\
     (194 <= b -> b < 224 -> tar_checked_utf8_next_st_typed b 0 = 1) /\
     (b = 224 -> tar_checked_utf8_next_st_typed b 0 = 4) /\
     (b = 237 -> tar_checked_utf8_next_st_typed b 0 = 5) /\
     (224 < b -> b < 240 -> Not (b = 237) -> tar_checked_utf8_next_st_typed b 0 = 2) /\
     (b = 240 -> tar_checked_utf8_next_st_typed b 0 = 6) /\
     (240 < b -> b < 244 -> tar_checked_utf8_next_st_typed b 0 = 3) /\
     (b = 244 -> tar_checked_utf8_next_st_typed b 0 = 7) /\
     (128 <= b -> b < 194 -> tar_checked_utf8_next_st_typed b 0 = -1) /\
     (244 < b -> tar_checked_utf8_next_st_typed b 0 = -1)) /\
    (forall st lo hi n : Int, utf8More.elem (st, lo, hi, n) = true ->
      tar_checked_utf8_next_st_typed b st = if lo <= b /\ b <= hi then n else -1) := by
  constructor
  . unfold tar_checked_utf8_next_st_typed
    simp only [reduceDIte]
    refine And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_
      (And.intro ?_ (And.intro ?_ ?_)))))))) <;> intros <;> (repeat' split) <;> omega
  . intro st lo hi n h
    have h' := List.mem_of_elem_eq_true h
    simp only [utf8More, List.mem_cons, List.not_mem_nil, or_false] at h'
    rcases h' with h' | h' | h' | h' | h' | h' | h' <;>
      (cases h'; unfold tar_checked_utf8_next_st_typed
       simp only [reduceDIte, Int.reduceEq, decide_true, decide_false, Bool.or_false, Bool.or_true, Bool.false_eq_true]
       repeat' split
       all_goals first | rfl | omega)

private theorem utf8_run_more {b : Int} (w : List Int) (st lo hi n : Int)
    (h : utf8More.elem (st, lo, hi, n) = true) (hn : 0 <= n) (h1 : lo <= b) (h2 : b <= hi) :
    utf8Run st (b :: w) = utf8Run n w := by
  apply utf8_run_cons w _ hn
  rw [(tar_utf8_next_st_exact b).2 st lo hi n h, ite_eq_left (And.intro h1 h2)]

/-- Reading the bytes of one scalar value returns to state 0. -/
private theorem utf8_run_char (c : Nat) (w : List Int) (hc : c < 55296 \/ (57344 <= c /\ c < 1114112)) :
    utf8Run 0 (utf8Char c ++ w) = utf8Run 0 w := by
  have cont : forall (b : Int) (v : List Int), 128 <= b -> b <= 191 -> utf8Run 1 (b :: v) = utf8Run 0 v :=
    fun b v => utf8_run_more v 1 128 191 0 (by decide) (by decide)
  have cont2 : forall (b : Int) (v : List Int), 128 <= b -> b <= 191 -> utf8Run 2 (b :: v) = utf8Run 1 v :=
    fun b v => utf8_run_more v 2 128 191 1 (by decide) (by decide)
  unfold utf8Char
  by_cases h1 : c < 128
  . simp only [h1, reduceIte, List.cons_append, List.nil_append]
    exact utf8_run_cons w ((tar_utf8_next_st_exact c).1.1 (by omega)) (by decide)
  by_cases h2 : c < 2048
  . simp only [h1, h2, reduceIte, List.cons_append, List.nil_append]
    rw [utf8_run_cons _ ((tar_utf8_next_st_exact _).1.2.1 (by omega) (by omega)) (by decide), cont _ _ (by omega) (by omega)]
  by_cases h3 : c < 65536
  . simp only [h1, h2, h3, reduceIte, List.cons_append, List.nil_append]
    generalize ha : (224 : Int) + (c : Int) / 4096 = a
    generalize hb : (128 : Int) + (c : Int) / 64 % 64 = b
    have two : forall v, utf8Run 0 (a :: b :: v) = utf8Run 1 v := by
      intro v
      by_cases e1 : a = 224
      . rw [utf8_run_cons _ ((tar_utf8_next_st_exact a).1.2.2.1 e1) (by decide)]
        exact utf8_run_more v 4 160 191 1 (by decide) (by decide) (by omega) (by omega)
      by_cases e2 : a = 237
      . rw [utf8_run_cons _ ((tar_utf8_next_st_exact a).1.2.2.2.1 e2) (by decide)]
        exact utf8_run_more v 5 128 159 1 (by decide) (by decide) (by omega) (by omega)
      . rw [utf8_run_cons _ ((tar_utf8_next_st_exact a).1.2.2.2.2.1 (by omega) (by omega) e2) (by decide)]
        exact cont2 b v (by omega) (by omega)
    rw [two, cont _ _ (by omega) (by omega)]
  . simp only [h1, h2, h3, reduceIte, List.cons_append, List.nil_append]
    generalize ha : (240 : Int) + (c : Int) / 262144 = a
    generalize hb : (128 : Int) + (c : Int) / 4096 % 64 = b
    have two : forall v, utf8Run 0 (a :: b :: v) = utf8Run 2 v := by
      intro v
      by_cases e1 : a = 240
      . rw [utf8_run_cons _ ((tar_utf8_next_st_exact a).1.2.2.2.2.2.1 e1) (by decide)]
        exact utf8_run_more v 6 144 191 2 (by decide) (by decide) (by omega) (by omega)
      by_cases e2 : a = 244
      . rw [utf8_run_cons _ ((tar_utf8_next_st_exact a).1.2.2.2.2.2.2.2.1 e2) (by decide)]
        exact utf8_run_more v 7 128 143 2 (by decide) (by decide) (by omega) (by omega)
      . rw [utf8_run_cons _ ((tar_utf8_next_st_exact a).1.2.2.2.2.2.2.1 (by omega) (by omega)) (by decide)]
        exact utf8_run_more v 3 128 191 2 (by decide) (by decide) (by omega) (by omega)
    rw [two, cont2 _ _ (by omega) (by omega), cont _ _ (by omega) (by omega)]

/-- Valid UTF-8 is read to the end. -/
private theorem utf8_run_of_valid (cs : List Nat) (hcs : forall c, List.Mem c cs -> c < 55296 \/ (57344 <= c /\ c < 1114112)) :
    utf8Run 0 (cs.flatMap utf8Char) = true := by
  induction cs with
  | nil => rfl
  | cons c cs ih =>
    rw [List.flatMap_cons, utf8_run_char c _ (hcs c (List.Mem.head cs))]
    exact ih (fun x hx => hcs x (List.Mem.tail c hx))

/-- A state from 1 to 7 needs a next byte in its range. -/
private theorem utf8_run_need (w : List Int) (st lo hi n : Int)
    (h : utf8More.elem (st, lo, hi, n) = true) (hst : Not (st = 0)) (hrun : utf8Run st w = true) :
    Exists (fun b : Int => Exists (fun v : List Int => w = b :: v /\ lo <= b /\ b <= hi /\ utf8Run n v = true)) := by
  cases w with
  | nil => simp only [utf8Run, hst, decide_false, Bool.false_eq_true] at hrun
  | cons b v =>
    simp only [utf8Run, (tar_utf8_next_st_exact b).2 st lo hi n h] at hrun
    by_cases hb : lo <= b /\ b <= hi
    . refine Exists.intro b (Exists.intro v (And.intro rfl (And.intro hb.1 (And.intro hb.2 ?_))))
      simp only [hb, and_self, reduceIte] at hrun
      by_cases hn : n < 0
      . simp only [hn, reduceIte, Bool.false_eq_true] at hrun
      . simpa only [hn, reduceIte] using hrun
    . simp only [hb, reduceIte, show (-1 : Int) < 0 by decide, Bool.false_eq_true] at hrun

/-- What is read to the end is valid UTF-8. -/
private theorem utf8_valid_of_run (n : Nat) :
    forall w : List Int, w.length <= n -> (forall x, List.Mem x w -> 0 <= x) -> utf8Run 0 w = true -> IsUtf8 w := by
  induction n with
  | zero =>
    intro w hn _ _
    have : w = [] := List.eq_nil_of_length_eq_zero (by omega)
    subst this
    exact Exists.intro [] (And.intro (fun c hc => nomatch hc) rfl)
  | succ n ih =>
    intro w hn hpos hrun
    have add : forall (c : Nat) (v : List Int), (c < 55296 \/ (57344 <= c /\ c < 1114112)) -> w = utf8Char c ++ v ->
        v.length <= n -> utf8Run 0 v = true -> IsUtf8 w := by
      intro c v hc hw hv hr
      refine Exists.elim (ih v hv (fun x hx => hpos x (by rw [hw]; exact List.mem_append_right _ hx)) hr) (fun cs h => ?_)
      refine Exists.intro (c :: cs) (And.intro ?_ (by rw [List.flatMap_cons, <- h.2]; exact hw))
      intro x hx
      rcases List.mem_cons.mp hx with hx | hx
      . rw [hx]; exact hc
      . exact h.1 x hx
    cases w with
    | nil => exact Exists.intro [] (And.intro (fun c hc => nomatch hc) rfl)
    | cons a w =>
      have ha := hpos a (List.Mem.head w)
      have first := (tar_utf8_next_st_exact a).1
      simp only [List.length_cons] at hn
      have bad : Not (tar_checked_utf8_next_st_typed a 0 = -1) := by
        intro h; simp only [utf8Run, h, show (-1 : Int) < 0 by decide, reduceIte, Bool.false_eq_true] at hrun
      have step : forall k : Int, 0 <= k -> tar_checked_utf8_next_st_typed a 0 = k -> utf8Run k w = true := by
        intro k hk h; rw [utf8_run_cons w h hk] at hrun; exact hrun
      have low : a < 128 \/ 194 <= a := by
        rcases Int.lt_or_le a 128 with h | h
        . left; exact h
        . right; rcases Int.lt_or_le a 194 with h' | h'
          . exact absurd (first.2.2.2.2.2.2.2.2.1 h h') bad
          . exact h'
      have high : a <= 244 := by
        rcases Int.lt_or_le 244 a with h | h
        . exact absurd (first.2.2.2.2.2.2.2.2.2 h) bad
        . exact h
      by_cases h1 : a < 128
      . refine add a.toNat w (by omega) ?_ (by omega) (step 0 (by decide) (first.1 h1))
        simp only [utf8Char, show a.toNat < 128 by omega, reduceIte, List.cons_append, List.nil_append]
        rw [show ((a.toNat : Nat) : Int) = a by omega]
      by_cases h2 : a < 224
      . refine Exists.elim (utf8_run_need w 1 128 191 0 (by decide) (by decide) (step 1 (by decide) (first.2.1 (by omega) h2)))
          (fun b h => Exists.elim h (fun v h => ?_))
        have hw := h.1; subst hw
        simp only [List.length_cons] at hn
        refine add ((a - 192) * 64 + (b - 128)).toNat v (by omega) ?_ (by omega) h.2.2.2
        simp only [utf8Char, show Not (((a - 192) * 64 + (b - 128)).toNat < 128) by omega,
          show ((a - 192) * 64 + (b - 128)).toNat < 2048 by omega, reduceIte, List.cons_append, List.nil_append,
          List.cons.injEq, and_true]
        omega
      by_cases h3 : a < 240
      . have two : Exists (fun b : Int => Exists (fun v : List Int => w = b :: v /\ 128 <= b /\ b <= 191 /\
            (a = 224 -> 160 <= b) /\ (a = 237 -> b <= 159) /\ utf8Run 1 v = true)) := by
          by_cases e1 : a = 224
          . refine Exists.elim (utf8_run_need w 4 160 191 1 (by decide) (by decide) (step 4 (by decide) (first.2.2.1 e1)))
              (fun b h => Exists.elim h (fun v h => Exists.intro b (Exists.intro v ?_)))
            exact And.intro h.1 (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) h.2.2.2))))
          by_cases e2 : a = 237
          . refine Exists.elim (utf8_run_need w 5 128 159 1 (by decide) (by decide) (step 5 (by decide) (first.2.2.2.1 e2)))
              (fun b h => Exists.elim h (fun v h => Exists.intro b (Exists.intro v ?_)))
            exact And.intro h.1 (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) h.2.2.2))))
          . refine Exists.elim (utf8_run_need w 2 128 191 1 (by decide) (by decide)
              (step 2 (by decide) (first.2.2.2.2.1 (by omega) (by omega) e2)))
              (fun b h => Exists.elim h (fun v h => Exists.intro b (Exists.intro v ?_)))
            exact And.intro h.1 (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) h.2.2.2))))
        refine Exists.elim two (fun b h => Exists.elim h (fun v h => ?_))
        have hw := h.1; subst hw
        refine Exists.elim (utf8_run_need v 1 128 191 0 (by decide) (by decide) h.2.2.2.2.2) (fun d g => Exists.elim g (fun u g => ?_))
        have hv := g.1; subst hv
        simp only [List.length_cons] at hn
        generalize hc : ((a - 224) * 4096 + (b - 128) * 64 + (d - 128)).toNat = c
        refine add c u (by omega) ?_ (by omega) g.2.2.2
        simp only [utf8Char, show Not (c < 128) by omega, show Not (c < 2048) by omega, show c < 65536 by omega, reduceIte,
          List.cons_append, List.nil_append, List.cons.injEq, and_true]
        omega
      . have two : Exists (fun b : Int => Exists (fun v : List Int => w = b :: v /\ 128 <= b /\ b <= 191 /\
            (a = 240 -> 144 <= b) /\ (a = 244 -> b <= 143) /\ utf8Run 2 v = true)) := by
          by_cases e1 : a = 240
          . refine Exists.elim (utf8_run_need w 6 144 191 2 (by decide) (by decide) (step 6 (by decide) (first.2.2.2.2.2.1 e1)))
              (fun b h => Exists.elim h (fun v h => Exists.intro b (Exists.intro v ?_)))
            exact And.intro h.1 (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) h.2.2.2))))
          by_cases e2 : a = 244
          . refine Exists.elim (utf8_run_need w 7 128 143 2 (by decide) (by decide)
              (step 7 (by decide) (first.2.2.2.2.2.2.2.1 e2)))
              (fun b h => Exists.elim h (fun v h => Exists.intro b (Exists.intro v ?_)))
            exact And.intro h.1 (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) h.2.2.2))))
          . refine Exists.elim (utf8_run_need w 3 128 191 2 (by decide) (by decide)
              (step 3 (by decide) (first.2.2.2.2.2.2.1 (by omega) (by omega))))
              (fun b h => Exists.elim h (fun v h => Exists.intro b (Exists.intro v ?_)))
            exact And.intro h.1 (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) h.2.2.2))))
        refine Exists.elim two (fun b h => Exists.elim h (fun v h => ?_))
        have hw := h.1; subst hw
        refine Exists.elim (utf8_run_need v 2 128 191 1 (by decide) (by decide) h.2.2.2.2.2) (fun d g => Exists.elim g (fun u g => ?_))
        have hv := g.1; subst hv
        refine Exists.elim (utf8_run_need u 1 128 191 0 (by decide) (by decide) g.2.2.2) (fun e f => Exists.elim f (fun t f => ?_))
        have hu := f.1; subst hu
        simp only [List.length_cons] at hn
        generalize hc : ((a - 240) * 262144 + (b - 128) * 4096 + (d - 128) * 64 + (e - 128)).toNat = c
        refine add c t (by omega) ?_ (by omega) f.2.2.2
        simp only [utf8Char, show Not (c < 128) by omega, show Not (c < 2048) by omega, show Not (c < 65536) by omega, reduceIte,
          List.cons_append, List.nil_append, List.cons.injEq, and_true]
        omega

/-- `stem-not-utf8?` answers exactly whether the bytes `w` up to the next `.`, `/` or the end of the name are not valid
    UTF-8. So it never refuses a valid UTF-8 name. -/
theorem tar_stem_not_utf8_exact (buf : List Int) (i rem : Int) (h : rem >= 0) (w : List Int)
    (hbyte : forall x, List.Mem x w -> 0 <= x /\ Not (x = 46) /\ Not (x = 47))
    (hw : forall (m : Nat) (hm : m < w.length), tar_checked_get_u8_typed buf (i + (m : Int)) = w[m])
    (hle : (w.length : Int) <= rem)
    (hend : (w.length : Int) = rem \/ tar_checked_get_u8_typed buf (i + (w.length : Int)) = 46 \/
      tar_checked_get_u8_typed buf (i + (w.length : Int)) = 47) :
    tar_checked_stem_not_utf8_p_typed buf i 0 rem h = true <-> Not (IsUtf8 w) := by
  have run : forall (w : List Int) (buf : List Int) (i st rem : Int) (h : rem >= 0),
      (forall x, List.Mem x w -> Not (x = 46) /\ Not (x = 47)) ->
      (forall (m : Nat) (hm : m < w.length), tar_checked_get_u8_typed buf (i + (m : Int)) = w[m]) ->
      (w.length : Int) <= rem ->
      ((w.length : Int) = rem \/ tar_checked_get_u8_typed buf (i + (w.length : Int)) = 46 \/
        tar_checked_get_u8_typed buf (i + (w.length : Int)) = 47) ->
      tar_checked_stem_not_utf8_p_typed buf i st rem h = !utf8Run st w := by
    intro w
    induction w with
    | nil =>
      intro buf i st rem h _ _ _ hend
      unfold tar_checked_stem_not_utf8_p_typed
      simp only [List.length_nil, Int.ofNat_zero, Int.add_zero] at hend
      by_cases hr : rem <= 0
      . simp only [hr, reduceDIte, utf8Run]
      . rcases hend with h0 | h0 | h0
        . omega
        all_goals simp only [hr, h0, reduceDIte, utf8Run, decide_true, Bool.true_or, Bool.or_true]
    | cons a w ih =>
      intro buf i st rem h hsep hb hle hend
      have ha : tar_checked_get_u8_typed buf i = a := by
        have h0 := hb 0 (by simp only [List.length_cons]; omega)
        simpa only [Int.ofNat_zero, Int.add_zero, List.getElem_cons_zero] using h0
      have hs := hsep a (List.Mem.head w)
      simp only [List.length_cons] at hle hend
      unfold tar_checked_stem_not_utf8_p_typed
      simp only [show Not (rem <= 0) by omega, reduceDIte, ha, hs.1, hs.2, decide_false, Bool.or_false, Bool.false_eq_true, utf8Run]
      by_cases hn : tar_checked_utf8_next_st_typed a st < 0
      . simp only [hn, reduceDIte, reduceIte, Bool.not_false]
      . simp only [hn, reduceDIte, reduceIte]
        apply ih buf (i + 1) _ (rem - 1) (by omega) (fun x hx => hsep x (List.Mem.tail a hx))
        . intro m hm
          have h0 := hb (m + 1) (by simp only [List.length_cons]; omega)
          rw [show i + 1 + (m : Int) = i + ((m + 1 : Nat) : Int) by omega]
          simpa only [List.getElem_cons_succ] using h0
        . omega
        . rw [show i + 1 + (w.length : Int) = i + ((w.length + 1 : Nat) : Int) by omega]
          rcases hend with h0 | h0
          . left; omega
          . right; exact h0
  rw [run w buf i 0 rem h (fun x hx => (hbyte x hx).2) hw hle hend]
  constructor
  . intro hr hv
    refine Exists.elim hv (fun cs hcs => ?_)
    rw [hcs.2, utf8_run_of_valid cs hcs.1] at hr
    simp only [Bool.not_true, Bool.false_eq_true] at hr
  . intro hv
    cases hr : utf8Run 0 w
    . rfl
    . exact absurd (utf8_valid_of_run w.length w (Nat.le_refl _) (fun x hx => (hbyte x hx).1) hr) hv

/-- After `COM` or `LPT` in any letter case, `path-device-loop` reports a device when the rest of the stem is not UTF-8. -/
private theorem device_loop_true_of_port (p : List Int)
    (hp : p.map asciiLower = strBytes "com" \/ p.map asciiLower = strBytes "lpt") (buf : List Int) (i rem : Int) (h : rem >= 3)
    (hb : forall (m : Nat) (hm : m < p.length), tar_checked_get_u8_typed buf (i + (m : Int)) = p[m])
    (hscan : tar_checked_stem_not_utf8_p_typed buf (i + 3) 0 (rem - 3) (by omega) = true) :
    tar_checked_path_device_loop_typed buf i 0 false rem (by omega) = true := by
  have hlen : p.length = 3 := by
    rcases hp with hp | hp <;> (have h0 := congrArg List.length hp; rw [List.length_map] at h0; exact h0)
  have hkey : deviceStemKey 0 p = 6516589 \/ deviceStemKey 0 p = 7106676 := by
    rw [<- device_stem_key_lower p 0]
    rcases hp with hp | hp <;> rw [hp]
    . left; decide +kernel
    . right; decide +kernel
  have hsep : forall x, List.Mem x p -> x != 32 /\ x != 46 /\ x != 47 := by
    intro x hx
    have hall : (p.map asciiLower).all (fun b => decide (97 <= b)) = true := by
      rcases hp with hp | hp <;> rw [hp] <;> decide +kernel
    have h0 := of_decide_eq_true (List.all_eq_true.mp hall _ (List.mem_map_of_mem (f := asciiLower) hx))
    unfold asciiLower at h0
    simp only [bne_iff_ne, ne_eq]
    split at h0 <;> omega
  match p, hlen with
  | [a, b, c], _ =>
    apply device_loop_true_of_stem [a, b] buf i 0 rem (by omega) (by simp only [List.length_cons, List.length_nil]; omega)
    . intro x hx; exact hsep x (List.mem_append_left [c] hx)
    . intro m hm
      rw [hb m (by simp only [List.length_cons, List.length_nil] at hm |-; omega)]
      match m, hm with
      | 0, _ => rfl
      | 1, _ => rfl
    . have hc := hb 2 (by simp only [List.length_cons, List.length_nil]; omega)
      have hs := hsep c (List.Mem.tail a (List.Mem.tail b (List.Mem.head [])))
      simp only [bne_iff_ne, ne_eq] at hs
      have hk : tar_checked_device_key_step_typed c (deviceStemKey 0 [a, b]) false = deviceStemKey 0 [a, b, c] := rfl
      have hport : (decide (deviceStemKey 0 [a, b, c] = 6516589) || decide (deviceStemKey 0 [a, b, c] = 7106676)) = true := by
        rcases hkey with hk | hk <;> rw [hk] <;> decide
      have hc' : tar_checked_get_u8_typed buf (i + (([a, b] : List Int).length : Int)) = c := hc
      have e1 : i + (([a, b] : List Int).length : Int) + 1 = i + 3 := by
        simp only [List.length_cons, List.length_nil]; omega
      have e2 : rem - (([a, b] : List Int).length : Int) - 1 = rem - 3 := by
        simp only [List.length_cons, List.length_nil]; omega
      have hr : Not (rem - (([a, b] : List Int).length : Int) <= 0) := by
        simp only [List.length_cons, List.length_nil]; omega
      unfold tar_checked_path_device_loop_typed
      simp only [hr, hc', hk, hport, e1, e2, hscan, hs.1, hs.2.1, hs.2.2, decide_false, Bool.or_false, Bool.false_eq_true, reduceDIte]

/-- Universal rejection of `COM` and `LPT` in other character sets: `tar-link-safe?` and `tar-path-safe?` reject every path
    with a component whose stem is `COM` or `LPT` in any letter case followed by bytes `w` that are not valid UTF-8. That covers every
    character set that keeps ASCII letters and stores superscripts as invalid UTF-8, such as code pages 437, 850, 949
    and 1252, GB18030, Shift_JIS-2004 and EUC-JIS-2004. It does not cover EBCDIC (in code page 037, the bytes `C3 D6 D5`
    read as `CON`), Johab (its superscripts `DD 98`, `DD 99` and `DD 9A` are valid UTF-8 for U+0758, U+0759 and U+075A),
    UTF-7 or modified UTF-7 (both write the superscripts in ASCII). A caller that decodes names must check the final decoded
    path. -/
theorem tar_link_safe_rejects_port_before_non_utf8 (buf : List Int) (pos plen depth : Int) (is_sym : Bool) (j : Nat)
    (p w : List Int)
    (hp : p.map asciiLower = strBytes "com" \/ p.map asciiLower = strBytes "lpt")
    (hbyte : forall x, List.Mem x w -> 0 <= x /\ Not (x = 46) /\ Not (x = 47)) (hbad : Not (IsUtf8 w))
    (hstart : j = 0 \/ tar_checked_get_u8_typed buf (pos + (j : Int) - 1) = 47)
    (hport : forall (m : Nat) (hm : m < p.length), tar_checked_get_u8_typed buf (pos + (j : Int) + (m : Int)) = p[m])
    (hw : forall (m : Nat) (hm : m < w.length), tar_checked_get_u8_typed buf (pos + (j : Int) + 3 + (m : Int)) = w[m])
    (hlen : (j : Int) + 3 + (w.length : Int) <= plen)
    (hend : (j : Int) + 3 + (w.length : Int) = plen \/
      tar_checked_get_u8_typed buf (pos + (j : Int) + 3 + (w.length : Int)) = 46 \/
      tar_checked_get_u8_typed buf (pos + (j : Int) + 3 + (w.length : Int)) = 47) :
    tar_checked_tar_link_safe_p_typed buf pos plen depth is_sym = false /\
    tar_checked_tar_path_safe_p_typed buf pos plen = false := by
  apply link_safe_false_of_component buf pos plen depth is_sym j (by omega) (by omega) hstart
  apply device_loop_true_of_port p hp buf (pos + (j : Int)) (plen - (j : Int)) (by omega) hport
  refine (tar_stem_not_utf8_exact buf _ _ (by omega) w hbyte hw (by omega) ?_).mpr hbad
  rcases hend with h0 | h0
  . left; omega
  . right; exact h0

/-- 144 endings of `COM` and `LPT`: the 13 of `windowsPortTails`, the superscripts 1, 2 and 3 of code page 949, and every
    single byte from `80` to `FF`, among them the superscripts of the single-byte code pages. -/
def windowsLegacyPortTails : List (List Int) :=
  windowsPortTails ++ [[169, 246], [169, 247], [169, 248]] ++ (List.range 128).map (fun (b : Nat) => [128 + (b : Int)])

/-- Every Windows device name in lowercase bytes, with all 144 endings of `COM` and `LPT`. -/
def windowsLegacyDeviceStems : List (List Int) :=
  ["con", "prn", "aux", "nul", "conin$", "conout$", "clock$"].map strBytes ++
  windowsLegacyPortTails.map (fun t => strBytes "com" ++ t) ++ windowsLegacyPortTails.map (fun t => strBytes "lpt" ++ t)

/-- Whether `utf8-next-st` refuses a byte of `w` from state `st`. -/
private def utf8Stuck (st : Int) : List Int -> Bool
  | [] => false
  | b :: w => decide (tar_checked_utf8_next_st_typed b st < 0) || utf8Stuck (tar_checked_utf8_next_st_typed b st) w

/-- No later byte repairs a refused one. -/
private theorem utf8_run_stuck (w r : List Int) : forall st : Int, utf8Stuck st w = true -> utf8Run st (w ++ r) = false := by
  induction w with
  | nil => intro st h; exact Bool.noConfusion h
  | cons b w ih =>
    intro st h
    simp only [utf8Stuck, Bool.or_eq_true, decide_eq_true_eq] at h
    simp only [List.cons_append, utf8Run]
    split
    . rfl
    . rename_i hn; exact ih _ (h.resolve_left hn)

/-- Universal rejection of all 144 endings: `tar-link-safe?` and `tar-path-safe?` reject every path with a component whose
    stem `w` is in `windowsLegacyDeviceStems` in any letter case, for any component offset `j` and number `s` of trailing
    spaces. It follows from `tar_link_safe_rejects_windows_device` for the names in `windowsDeviceStems` and from
    `tar_link_safe_rejects_port_before_non_utf8` for the other 131 endings, which are not valid UTF-8. -/
theorem tar_link_safe_rejects_every_legacy_port_name (buf : List Int) (pos plen depth : Int) (is_sym : Bool)
    (j s : Nat) (w : List Int)
    (hdev : List.Mem (w.map asciiLower) windowsLegacyDeviceStems)
    (hstart : j = 0 \/ tar_checked_get_u8_typed buf (pos + (j : Int) - 1) = 47)
    (hw : forall (m : Nat) (hm : m < w.length), tar_checked_get_u8_typed buf (pos + (j : Int) + (m : Int)) = w[m])
    (hsp : forall m : Nat, m < s ->
      tar_checked_get_u8_typed buf (pos + (j : Int) + (w.length : Int) + (m : Int)) = 32)
    (hlen : (j : Int) + (w.length : Int) + (s : Int) <= plen)
    (hend : (j : Int) + (w.length : Int) + (s : Int) = plen \/
      tar_checked_get_u8_typed buf (pos + (j : Int) + (w.length : Int) + (s : Int)) = 46 \/
      tar_checked_get_u8_typed buf (pos + (j : Int) + (w.length : Int) + (s : Int)) = 47) :
    tar_checked_tar_link_safe_p_typed buf pos plen depth is_sym = false /\
    tar_checked_tar_path_safe_p_typed buf pos plen = false := by
  have hall : windowsLegacyDeviceStems.all (fun n => windowsDeviceStems.contains n ||
      ((n.take 3 == strBytes "com" || n.take 3 == strBytes "lpt") && (n.drop 3).all (fun b => decide (128 <= b)) &&
        !utf8Run 0 (n.drop 3) && utf8Stuck 0 (n.drop 3 ++ [32]))) = true := by decide +kernel
  have hn := List.all_eq_true.mp hall _ hdev
  simp only [Bool.or_eq_true, Bool.and_eq_true, Bool.not_eq_true', List.contains_iff_mem, beq_iff_eq,
    List.all_eq_true, decide_eq_true_eq] at hn
  rcases hn with hn | hn
  . exact tar_link_safe_rejects_windows_device buf pos plen depth is_sym j s w hn hstart hw hsp hlen hend
  . have hge : forall x, List.Mem x (w.drop 3) -> 128 <= x := by
      intro x hx
      have h0 := hn.1.1.2 (asciiLower x) (by rw [<- List.map_drop]; exact List.mem_map_of_mem hx)
      unfold asciiLower at h0; split at h0 <;> omega
    have hfix : (w.map asciiLower).drop 3 = w.drop 3 := by
      rw [<- List.map_drop]
      refine (List.map_congr_left (g := id) (fun x hx => ?_)).trans (List.map_id _)
      have h0 := hge x hx
      unfold asciiLower; rw [ite_eq_right (by omega)]; rfl
    have hthree : 3 <= w.length := by
      have h0 : ((w.map asciiLower).take 3).length = 3 := by
        rcases hn.1.1.1 with h | h <;> rw [h] <;> rfl
      simp only [List.length_take, List.length_map] at h0; omega
    have htake : (w.take 3).length = 3 := by rw [List.length_take]; omega
    have hdrop : (w.drop 3 ++ List.replicate s (32 : Int)).length = w.length - 3 + s := by
      rw [List.length_append, List.length_drop, List.length_replicate]
    have hbyte : forall x, List.Mem x (w.drop 3 ++ List.replicate s 32) -> 0 <= x /\ Not (x = 46) /\ Not (x = 47) := by
      intro x hx
      rcases List.mem_append.mp hx with h | h
      . have h0 := hge x h; omega
      . have h0 := List.eq_of_mem_replicate h; omega
    have hrun : utf8Run 0 (w.drop 3 ++ List.replicate s 32) = false := by
      rw [hfix] at hn
      cases s with
      | zero => rw [List.replicate_zero, List.append_nil]; exact hn.1.2
      | succ m =>
        rw [List.replicate_succ, <- List.singleton_append, <- List.append_assoc]
        exact utf8_run_stuck _ _ 0 hn.2
    apply tar_link_safe_rejects_port_before_non_utf8 buf pos plen depth is_sym j (w.take 3) (w.drop 3 ++ List.replicate s 32)
      (by rw [List.map_take]; exact hn.1.1.1) hbyte
    . intro hv
      refine Exists.elim hv (fun cs hcs => ?_)
      rw [hcs.2, utf8_run_of_valid cs hcs.1] at hrun
      exact Bool.noConfusion hrun
    . exact hstart
    . intro m hm
      rw [List.getElem_take]; exact hw m (by omega)
    . intro m hm
      rw [List.getElem_append]
      split
      . rename_i h0
        rw [List.length_drop] at h0
        rw [List.getElem_drop, <- hw (3 + m) (by omega), Int.natCast_add, <- Int.add_assoc]; rfl
      . rename_i h0
        rw [List.length_drop] at h0
        have h1 := hsp (m - (w.length - 3)) (by omega)
        rw [show pos + (j : Int) + (w.length : Int) + ((m - (w.length - 3) : Nat) : Int) = pos + (j : Int) + 3 + (m : Int) by
          omega] at h1
        rw [List.getElem_replicate, h1]
    . omega
    . rcases hend with h0 | h0
      . left; omega
      . right
        rw [show pos + (j : Int) + 3 + ((w.drop 3 ++ List.replicate s (32 : Int)).length : Int) =
          pos + (j : Int) + (w.length : Int) + (s : Int) by omega]
        exact h0

/-- Universal symlink (`'2'`) and hardlink (`'1'`) defense (sealing symlink chain root escape &
    PAX/ustar depth differential):
    (1) Without `FLAG-ALLOW-LINKS` (`bit 0`), `validate-type-and-mode` universally returns `-8`;
    (2) `tar-link-safe?` universally rejects absolute targets starting with `'/'`, exact `".."`,
    leading `"../"`, and interior `"/../"` for EVERY `parent_depth` and BOTH `is_sym = true/false`;
    (3) Even with `FLAG-ALLOW-LINKS`, `validate-entry-paths-and-links` rejects non-zero size
    with `-8` (when ustar path is valid and no PAX override applies). -/
theorem tar_symlink_hardlink_blocked_without_flag
    (tflag mode flags : Int) (has_pax : Bool) (ht : tflag = 49 \/ tflag = 50) :
    (tar_checked_flag_set_p_typed flags 1 = false ->
      tar_checked_validate_type_and_mode_typed tflag mode flags has_pax = -8) /\
    (forall (buf : List Int) (pos llen pdepth : Int) (is_sym : Bool),
      tar_checked_get_u8_typed buf pos = 47 ->
      tar_checked_tar_link_safe_p_typed buf pos llen pdepth is_sym = false) /\
    (forall (buf : List Int) (pos llen pdepth : Int) (is_sym : Bool),
      ((llen = 2 /\ tar_checked_get_u8_typed buf pos = 46 /\
        tar_checked_get_u8_typed buf (pos + 1) = 46) \/
       (llen >= 3 /\ tar_checked_get_u8_typed buf pos = 46 /\
        tar_checked_get_u8_typed buf (pos + 1) = 46 /\
        tar_checked_get_u8_typed buf (pos + 2) = 47) \/
       (exists j : Int, 0 <= j /\ j + 3 < llen /\
        tar_checked_get_u8_typed buf (pos + j) = 47 /\
        tar_checked_get_u8_typed buf (pos + j + 1) = 46 /\
        tar_checked_get_u8_typed buf (pos + j + 2) = 46 /\
        tar_checked_get_u8_typed buf (pos + j + 3) = 47)) ->
      tar_checked_tar_link_safe_p_typed buf pos llen pdepth is_sym = false) /\
    (forall (buf : List Int) (hdr eff_sz : Int),
      tar_checked_validate_ustar_path_typed buf hdr tflag = 0 ->
      Ne eff_sz 0 ->
      tar_checked_validate_entry_paths_and_links_typed buf hdr tflag eff_sz (-1) 0 = -8) := by
  have hlink : forall (buf : List Int) (pos llen pdepth : Int) (is_sym : Bool),
      tar_checked_tar_path_safe_p_typed buf pos llen = false ->
      tar_checked_tar_link_safe_p_typed buf pos llen pdepth is_sym = false := by
    intro buf pos llen pdepth is_sym hpf
    unfold tar_checked_tar_path_safe_p_typed at hpf; unfold tar_checked_tar_link_safe_p_typed at hpf |-
    split <;> (try split) <;> (try split) <;> (try split) <;> simp_all
  have hp := tar_path_safe_rejects_tar_slip
  have hl : ((decide (tflag = 49)) || (decide (tflag = 50))) = true := by
    simp only [Bool.or_eq_true, decide_eq_true_eq]; exact ht
  refine And.intro (fun hno => ?_) (And.intro (fun buf pos llen pdepth is_sym hs =>
    hlink buf pos llen pdepth is_sym ((hp buf pos llen).2.1 hs)) (And.intro (fun buf pos llen pdepth is_sym hdd => ?_)
    (fun buf hdr eff_sz hpath hnz => ?_)))
  . unfold tar_checked_validate_type_and_mode_typed
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega), dite_eq_left hl]
    simp only [hno, Bool.not_false, reduceDIte]
  . apply hlink buf pos llen pdepth is_sym
    rcases hdd with h | h | h
    . exact (hp buf pos llen).2.2.2.2.1 h.1 h.2.1 h.2.2
    . exact (hp buf pos llen).2.2.2.2.2.2.1 h.1 h.2.1 h.2.2.1 h.2.2.2
    . exact (hp buf pos llen).2.2.2.2.2.2.2.2.2 h
  . unfold tar_checked_validate_entry_paths_and_links_typed tar_checked_pax_lookup_typed
    simp only [show ((decide ((-1 : Int) < 0)) || (decide ((0 : Int) <= 0))) = true by decide,
      reduceDIte, show Not ((-1 : Int) >= 0) by omega, hpath, hl, show Not (tflag = 53) by omega,
      show Not (eff_sz = 0) by omega, decide_true, decide_false, Bool.not_true, Bool.not_false,
      Bool.false_and, Bool.false_eq_true]

/-- Universal prohibition of device nodes (`'3'` char dev, `'4'` block dev), FIFO (`'6'`),
    global PAX (`'g'`), GNU LongName/LongLink (`'L'`/`'K'`), and every other unknown typeflag
    (`tflag not in {0, 48, 49, 50, 53, 120}`) with exact error code `-6`. -/
theorem tar_forbidden_typeflag_devices_and_gnu_blocked
    (tflag mode flags : Int) (has_pax : Bool) :
    (Ne tflag 0 -> Ne tflag 48 -> Ne tflag 49 -> Ne tflag 50 -> Ne tflag 53 -> Ne tflag 120 ->
      tar_checked_validate_type_and_mode_typed tflag mode flags has_pax = -6) /\
    tar_checked_validate_type_and_mode_typed 51 mode flags has_pax = -6 /\
    tar_checked_validate_type_and_mode_typed 52 mode flags has_pax = -6 /\
    tar_checked_validate_type_and_mode_typed 54 mode flags has_pax = -6 /\
    tar_checked_validate_type_and_mode_typed 103 mode flags has_pax = -6 /\
    tar_checked_validate_type_and_mode_typed 76 mode flags has_pax = -6 /\
    tar_checked_validate_type_and_mode_typed 75 mode flags has_pax = -6 := by
  have hgen : forall tf : Int, Ne tf 0 -> Ne tf 48 -> Ne tf 49 -> Ne tf 50 -> Ne tf 53 -> Ne tf 120 ->
      tar_checked_validate_type_and_mode_typed tf mode flags has_pax = -6 := by
    intro tf h0 h48 h49 h50 h53 h120; unfold tar_checked_validate_type_and_mode_typed
    simp only [h0, h48, h49, h50, h53, h120, decide_false, Bool.or_self, Bool.false_eq_true, reduceDIte]
  refine And.intro (hgen tflag) ?_
  and_intros <;> exact hgen _ (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)

/-- Universal PAX `'x'` (`120`) defense:
    (1) Without `FLAG-ALLOW-PAX` (`bit 1`), PAX `'x'` is universally rejected with `-6`;
    (2) Chained/duplicate PAX (`has_pax = true`) is universally rejected with `-9`;
    (3) Orphan PAX before EOF (`pax_off >= 0`) is universally rejected by `finish-eof-into` with `-9`. -/
theorem tar_pax_forbidden_without_flag (mode flags : Int) (has_pax : Bool) :
    (tar_checked_flag_set_p_typed flags 2 = false ->
      tar_checked_validate_type_and_mode_typed 120 mode flags has_pax = -6) /\
    (tar_checked_flag_set_p_typed flags 2 = true ->
      tar_checked_validate_type_and_mode_typed 120 mode flags true = -9) /\
    (forall (buf : List Int) (start pos end_ max_entries ecount tot dcount lcount pcount fseen pax_off : Int)
       (mt : List Int),
      8 <= aI64VecLenTyped mt -> pax_off >= 0 ->
      tar_checked_tar_meta_rc_typed
        (tar_checked_finish_eof_into_typed buf start pos end_ flags max_entries ecount tot dcount lcount
          pcount fseen pax_off mt (-1)) = -9) := by
  refine And.intro (fun h => ?_) (And.intro (fun h => ?_) (fun buf _ _ _ _ _ _ _ _ _ _ pax_off mt hm hpax => ?_))
  . simp [tar_checked_validate_type_and_mode_typed, -tar_checked_flag_set_p_typed, h]
  . simp [tar_checked_validate_type_and_mode_typed, -tar_checked_flag_set_p_typed, h]
  . unfold tar_checked_finish_eof_into_typed tar_checked_fail_out_typed
    simp only [hpax, show (-1 : Int) < 0 by omega, reduceDIte]
    exact ((tar_meta_fail_clears_all_slots mt (-9)).2.2 hm).1

/-- Universal CVE-2025-62518 (TARmageddon) PAX/ustar `size` parity and `8^11 - 1` cap defense:
    (1) Whenever PAX specifies `size` (`pax-lookup >= 0`) that either exceeds `max-octal-11`
    (`8589934591`) or differs from the ustar octal `size` field, `entry-eff-size` universally
    returns `-9`;
    (2) Whenever PAX `size` parses to a value `> 8589934591`, `validate-pax-value` (`kid = 3`)
    universally returns `false`. -/
theorem tar_pax_size_desync_and_oversize_rejected_neg9
    (buf : List Int) (pos pax_off pax_len vpos vlen : Int) :
    (tar_checked_pax_lookup_typed buf pax_off pax_len 3 false >= 0 ->
      (tar_checked_pax_lookup_typed buf pax_off pax_len 3 false > tar_checked_max_octal_11_typed \/
       Ne (tar_checked_pax_lookup_typed buf pax_off pax_len 3 false)
         (tar_checked_parse_octal_field_typed buf (pos + 124) 12 false)) ->
      tar_checked_entry_eff_size_typed buf pos pax_off pax_len = -9) /\
    (tar_checked_parse_pax_uint_typed buf vpos vlen > tar_checked_max_octal_11_typed ->
      tar_checked_validate_pax_value_typed buf 3 vpos vlen = false) := by
  refine And.intro (fun hge hbad => ?_) (fun hov => ?_)
  . unfold tar_checked_entry_eff_size_typed
    rw [dite_eq_right (by omega), dite_eq_left (by simp only [Bool.or_eq_true, Bool.not_eq_true',
      decide_eq_true_eq, decide_eq_false_iff_not]; exact hbad)]
  . unfold tar_checked_validate_pax_value_typed
    simp only [show Not ((3 : Int) = 1) by omega, show Not ((3 : Int) = 2) by omega, reduceDIte, dite_eq_ite,
      reduceIte, show Not (tar_checked_parse_pax_uint_typed buf vpos vlen <= tar_checked_max_octal_11_typed) by
      omega, decide_false, ite_self]

/-- Universal buffer-reuse hygiene for `tar-index-entries-into` & `clear-entry-slots`:
    (1) For ANY dirty `out : List Int`, `ebase >= 0`, `0 <= from_entry <= max_entries <= 65536`,
    `clear-entry-slots` preserves length, preserves all slots `< ebase + 6 * from_entry`, and
    sets every trailing slot `j` in `[ebase + 6 * from_entry .. min(ebase + 6 * max_entries, len(out)))`
    to `-1` (covering shorter-archive reuse);
    (2) On early error with `end_ - start < 1024` (e.g. `end_ = 100`), `tar-index-entries-into`
    preserves length and clears EVERY slot `j` in `[0 .. min(6 * max_entries, len(out)))` to `-1`;
    (3) On invalid-cap error (`max_entries < 1 \/ max_entries > 65536`, e.g. `max_entries = 65537`),
    BOTH `tar-index-entries-into` (`[0 .. min(len(out), 262144))`) and `tar-parse-into`
    (`meta[0..7]` plus `[8 .. min(len(out), 8 + 262144))`) preserve length and clear all slots to `-1`. -/
theorem tar_index_entries_reuse_no_stale_rows
    (out buf : List Int) (start end_ flags max_entries max_entry max_total ebase from_entry : Int) :
    (1 <= max_entries -> max_entries <= 65536 -> 0 <= ebase -> 0 <= from_entry ->
      let res := tar_checked_clear_entry_slots_typed out ebase from_entry max_entries
      aI64VecLenTyped res = aI64VecLenTyped out /\
      (forall j : Int, 0 <= j -> j < aI64VecLenTyped out ->
        aI64VecRefTyped res j =
          if ebase + from_entry * 6 <= j /\ j < ebase + max_entries * 6 then -1
          else aI64VecRefTyped out j)) /\
    (1 <= max_entries -> max_entries <= 65536 ->
     0 <= flags -> flags <= 15 ->
     0 <= start -> start <= end_ -> end_ <= aU8VecLenTyped buf ->
     0 <= max_entry -> max_entry <= tar_checked_max_fixnum_typed ->
     0 <= max_total -> max_total <= tar_checked_max_fixnum_typed ->
     end_ - start < 1024 ->
      let res := tar_checked_tar_index_entries_into_typed buf start end_ flags max_entries max_entry max_total out
      aI64VecLenTyped res = aI64VecLenTyped out /\
      (forall j : Int, 0 <= j -> j < aI64VecLenTyped out -> j < max_entries * 6 ->
        aI64VecRefTyped res j = -1)) /\
    ((max_entries < 1 \/ max_entries > 65536) ->
      let resIdx := tar_checked_tar_index_entries_into_typed buf start end_ flags max_entries max_entry max_total out
      let resParse := tar_checked_tar_parse_into_typed buf start end_ flags max_entries max_entry max_total out
      aI64VecLenTyped resIdx = aI64VecLenTyped out /\
      (forall j : Int, 0 <= j -> j < aI64VecLenTyped out -> j < 262144 ->
        aI64VecRefTyped resIdx j = -1) /\
      (aI64VecLenTyped out >= 8 ->
        aI64VecLenTyped resParse = aI64VecLenTyped out /\
        aI64VecRefTyped resParse 0 = -1 /\
        (forall j : Int, 0 <= j -> j < aI64VecLenTyped out -> j < 8 + 262144 ->
          aI64VecRefTyped resParse j = -1))) := by
  have hspec : forall (k : Nat) (o : List Int) (i : Int), 0 <= i ->
      aI64VecLenTyped (tar_checked_clear_i64_loop_typed o i (k : Int) (by omega)) = aI64VecLenTyped o /\
      (forall j : Int, 0 <= j -> j < aI64VecLenTyped o ->
        aI64VecRefTyped (tar_checked_clear_i64_loop_typed o i (k : Int) (by omega)) j =
          if i <= j /\ j < i + (k : Int) then -1 else aI64VecRefTyped o j) := by
    intro k; induction k with
    | zero => intro o i _; rw [tar_checked_clear_i64_loop_typed]; simp only [Int.natCast_zero, Int.le_refl,
        reduceDIte]; exact And.intro trivial (fun j _ _ => by rw [ite_eq_right (by omega)])
    | succ m ih =>
      intro o i hi; rw [tar_checked_clear_i64_loop_typed]
      simp only [dite_eq_right (show Not (((m + 1 : Nat) : Int) <= 0) by omega),
        show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
      have hr := ih (tar_checked_put_i64_typed o i (-1)) (i + 1) (by omega)
      have hl := put_i64_len o i (-1)
      refine And.intro (by rw [hr.1, hl]) (fun j hj0 hj1 => ?_)
      rw [hr.2 j hj0 (by omega)]
      by_cases hji : j = i
      . subst hji; rw [ite_eq_right (by omega), ite_eq_left (by omega)]; exact put_i64_ref_same o j (-1) hj0 hj1
      . rw [put_i64_ref_ne o i j (-1) hj0 hji]; split <;> split <;> (first | rfl | omega)
  have hh : forall (s b cap : Int) (h0 : 0 <= s) (hc : 0 < cap), s + cap = min (aI64VecLenTyped out) b ->
      aI64VecLenTyped (tar_checked_clear_i64_loop_typed out s cap (by omega)) = aI64VecLenTyped out /\
      forall j : Int, 0 <= j -> j < aI64VecLenTyped out ->
        aI64VecRefTyped (tar_checked_clear_i64_loop_typed out s cap (by omega)) j =
          if s <= j /\ j < b then -1 else aI64VecRefTyped out j := by
    intro s b cap h0 hc hm
    refine Exists.elim (show exists k : Nat, cap = (k : Int) from Exists.intro cap.toNat
      (Int.toNat_of_nonneg (by omega)).symm) (fun k hk => ?_); subst hk
    have hs := hspec k out s h0
    refine And.intro hs.1 (fun j hj0 hj1 => ?_); rw [hs.2 j hj0 hj1]
    simp only [show (s <= j /\ j < s + (k : Int)) <-> (s <= j /\ j < b) by omega]
  have hclear : forall (eb fe : Int), 1 <= max_entries -> max_entries <= 65536 -> 0 <= eb -> 0 <= fe ->
      aI64VecLenTyped (tar_checked_clear_entry_slots_typed out eb fe max_entries) = aI64VecLenTyped out /\
      (forall j : Int, 0 <= j -> j < aI64VecLenTyped out ->
        aI64VecRefTyped (tar_checked_clear_entry_slots_typed out eb fe max_entries) j =
          if eb + fe * 6 <= j /\ j < eb + max_entries * 6 then -1 else aI64VecRefTyped out j) := by
    intro eb fe hme0 hme1 heb hfe; unfold tar_checked_clear_entry_slots_typed
    simp only [show Not (eb < 0) by omega, show Not (max_entries < 1) by omega, show Not (max_entries > 65536) by omega,
      decide_false, Bool.or_self, Bool.false_eq_true, reduceDIte]
    split
    . exact And.intro rfl (fun j _ _ => by rw [ite_eq_right (by omega)])
    split <;> split
    . exact And.intro rfl (fun j _ _ => by rw [ite_eq_right (by omega)])
    . exact hh _ _ _ (by omega) (by omega) (by omega)
    . exact And.intro rfl (fun j _ _ => by rw [ite_eq_right (by omega)])
    . exact hh _ _ _ (by omega) (by omega) (by omega)
  have hinv : forall (eb : Int), 0 <= eb -> (max_entries < 1 \/ max_entries > 65536) ->
      aI64VecLenTyped (tar_checked_clear_entry_slots_typed out eb 0 max_entries) = aI64VecLenTyped out /\
      (forall j : Int, 0 <= j -> j < aI64VecLenTyped out ->
        aI64VecRefTyped (tar_checked_clear_entry_slots_typed out eb 0 max_entries) j =
          if eb <= j /\ j < eb + 262144 then -1 else aI64VecRefTyped out j) := by
    intro eb heb hbad; unfold tar_checked_clear_entry_slots_typed
    rw [dite_eq_right (by omega), dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad)]
    dsimp only; split <;> split
    . exact And.intro rfl (fun j _ _ => by rw [ite_eq_right (by omega)])
    . exact hh _ _ _ (by omega) (by omega) (by omega)
    . exact And.intro rfl (fun j _ _ => by rw [ite_eq_right (by omega)])
    . exact hh _ _ _ (by omega) (by omega) (by omega)
  have := alien_u8Len_nonneg buf
  have hcore : forall eb : Int, Not (eb < 0) ->
      (Not (max_entries < 1 \/ max_entries > 65536) -> 0 <= flags -> flags <= 15 -> 0 <= start ->
        start <= end_ -> end_ <= aU8VecLenTyped buf -> 0 <= max_entry -> max_entry <= tar_checked_max_fixnum_typed ->
        0 <= max_total -> max_total <= tar_checked_max_fixnum_typed -> end_ - start < 1024 -> eb = 0 ->
        tar_checked_validate_core_into_typed buf start end_ flags max_entries max_entry max_total out eb =
          tar_checked_clear_entry_slots_typed out 0 0 max_entries) /\
      ((max_entries < 1 \/ max_entries > 65536) ->
        tar_checked_validate_core_into_typed buf start end_ flags max_entries max_entry max_total out eb =
          tar_checked_fail_out_typed out eb max_entries (-1)) := by
    intro eb heb; unfold tar_checked_validate_core_into_typed; dsimp only
    refine And.intro (fun hok hf0 hf1 hs0 hse he1 hmb0 hmb1 hmt0 hmt1 hshort he => ?_) (fun hbad => ?_)
    . subst he
      rw [dite_eq_right (by simp only [tar_checked_check_bounds_typed, tar_checked_tar_flags_valid_p_typed]; grind)]
      unfold tar_checked_fail_out_typed; simp only [show Not ((0 : Int) < 0) by omega, reduceDIte]
      split <;> simp only [hshort, reduceDIte]
    . rw [dite_eq_left (by grind)]
  refine And.intro (fun a b c d => hclear ebase from_entry a b c d) (And.intro
    (fun hme0 hme1 hf0 hf1 hs0 hse he1 hmb0 hmb1 hmt0 hmt1 hshort => ?_) (fun hbad => ?_))
  . dsimp only; unfold tar_checked_tar_index_entries_into_typed
    rw [(hcore 0 (by omega)).1 (by omega) hf0 hf1 hs0 hse he1 hmb0 hmb1 hmt0 hmt1 hshort rfl]
    have h0 := hclear 0 0 hme0 hme1 (by omega) (by omega)
    exact And.intro h0.1 (fun j hj0 hj1 hj2 => by rw [h0.2 j hj0 hj1, ite_eq_left (by omega)])
  . dsimp only; unfold tar_checked_tar_index_entries_into_typed tar_checked_tar_parse_into_typed
    rw [(hcore 0 (by omega)).2 hbad, (hcore 8 (by omega)).2 hbad]
    unfold tar_checked_fail_out_typed
    simp only [show Not ((0 : Int) < 0) by omega, show Not ((8 : Int) < 0) by omega, show Not ((8 : Int) = 0) by omega,
      reduceDIte]
    have h0 := hinv 0 (by omega) hbad
    have h8 := hinv 8 (by omega) hbad
    refine And.intro h0.1 (And.intro (fun j hj0 hj1 hj2 => by rw [h0.2 j hj0 hj1, ite_eq_left (by omega)])
      (fun hlen8 => ?_))
    have hmf := tar_meta_fail_clears_all_slots (tar_checked_clear_entry_slots_typed out 8 0 max_entries) (-1)
    have hm2 := hmf.2.2 (by omega)
    refine And.intro (by rw [hmf.1, h8.1]) (And.intro hm2.2.1 (fun j hj0 hj1 hj2 => ?_))
    by_cases hj8 : j < 8
    . by_cases h0j : j = 0
      . subst h0j; exact hm2.2.1
      . exact hm2.2.2 j (by omega) hj8
    . unfold tar_checked_meta_fail_typed tar_checked_meta_write_typed
      rw [dite_eq_right (by omega)]
      repeat (rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
      rw [h8.2 j hj0 hj1, ite_eq_left (by omega)]

/-- Universal header checksum mismatch rejection (`-4`): whenever magic is valid and the stored
    octal checksum parses to `chk >= 0` that differs from `tar-hdr-checksum`, `validate-hdr-core`,
    `hdr-precheck`, and `validate-step-at` all return `-4`. -/
theorem tar_checksum_mismatch_rejected_neg4
    (buf : List Int) (hdr end_ flags max_entries max_entry rem_tot ecount pax_off pax_len : Int)
    (has_pax : Bool)
    (hmagic : tar_checked_check_ustar_magic_typed buf hdr flags >= 0)
    (hchk_ok : tar_checked_parse_octal_field_typed buf (hdr + 148) 8 false >= 0)
    (hmismatch : Ne (tar_checked_parse_octal_field_typed buf (hdr + 148) 8 false)
      (tar_checked_tar_hdr_checksum_typed buf hdr)) :
    tar_checked_validate_hdr_core_typed buf hdr flags = -4 /\
    tar_checked_hdr_precheck_typed buf hdr flags has_pax = -4 /\
    tar_checked_validate_step_at_typed buf hdr end_ flags max_entries max_entry rem_tot
      ecount pax_off pax_len = -4 := by
  have hcore : tar_checked_validate_hdr_core_typed buf hdr flags = -4 := by
    unfold tar_checked_validate_hdr_core_typed
    simp only [show Not (tar_checked_check_ustar_magic_typed buf hdr flags < 0) by omega,
      show Not (tar_checked_parse_octal_field_typed buf (hdr + 148) 8 false < 0) by omega, hmismatch,
      decide_false, Bool.not_false, reduceDIte]
  have hpre : forall hp : Bool, tar_checked_hdr_precheck_typed buf hdr flags hp = -4 := by
    intro hp; unfold tar_checked_hdr_precheck_typed; rw [hcore]; rfl
  refine And.intro hcore (And.intro (hpre has_pax) ?_)
  unfold tar_checked_validate_step_at_typed; rw [hpre]; rfl

/-- Universal encoder error-preservation (`-14`): on ANY error, both `tar-encode-hdr-into` and
    `tar-encode-eof-into` leave `dst` completely untouched; `tar-encode-eof-check` returns `1024`
    iff `0 <= dst_off` and `dst_off + 1024 <= len(dst)`, and `-14` otherwise. -/
theorem tar_encoders_error_leave_dst_untouched
    (name prefix_ linkname dst : List Int)
    (np nl pp pl lp ll mode uid gid sz mtime tflag dst_off : Int) :
    (tar_checked_tar_encode_hdr_check_typed name np nl prefix_ pp pl linkname lp ll
        mode uid gid sz mtime tflag (aU8VecLenTyped dst) dst_off < 0 ->
      tar_checked_tar_encode_hdr_into_typed name np nl prefix_ pp pl linkname lp ll
        mode uid gid sz mtime tflag dst dst_off = dst) /\
    (tar_checked_tar_encode_eof_check_typed (aU8VecLenTyped dst) dst_off < 0 ->
      tar_checked_tar_encode_eof_check_typed (aU8VecLenTyped dst) dst_off = -14 /\
      tar_checked_tar_encode_eof_into_typed dst dst_off = dst) /\
    (dst_off < 0 \/ dst_off + 1024 > aU8VecLenTyped dst ->
      tar_checked_tar_encode_eof_check_typed (aU8VecLenTyped dst) dst_off = -14 /\
      tar_checked_tar_encode_eof_into_typed dst dst_off = dst) := by
  have := alien_u8Len_nonneg dst
  have heof : tar_checked_tar_encode_eof_check_typed (aU8VecLenTyped dst) dst_off < 0 ->
      tar_checked_tar_encode_eof_check_typed (aU8VecLenTyped dst) dst_off = -14 /\
      tar_checked_tar_encode_eof_into_typed dst dst_off = dst := by
    intro herr; unfold tar_checked_tar_encode_eof_into_typed
    refine And.intro ?_ (by rw [dite_eq_left herr])
    revert herr; unfold tar_checked_tar_encode_eof_check_typed; split <;> omega
  refine And.intro (fun herr => by unfold tar_checked_tar_encode_hdr_into_typed; rw [dite_eq_left herr])
    (And.intro heof (fun hbad => heof ?_))
  unfold tar_checked_tar_encode_eof_check_typed tar_checked_check_span_typed
  rw [dite_eq_right (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]; omega

/-! ## Section 3: Public Concrete End-to-End Extracted Witnesses (All Error Codes -1..-14 & Round-Trip) -/

private theorem sparseBuf_exists (n : Nat) (f : Nat -> Int) :
    exists l : List Int, l.length = n /\ forall j : Nat, j < n -> l[j]? = some (f j) :=
  Exists.intro ((List.range n).map f) (And.intro (by rw [List.length_map, List.length_range])
    (fun j hj => by rw [List.getElem?_map, List.getElem?_range hj, Option.map_some]))

private noncomputable def sparseBuf (n : Nat) (f : Nat -> Int) : List Int :=
  Classical.choose (sparseBuf_exists n f)

private theorem sparseBuf_eq (n : Nat) (f : Nat -> Int) : sparseBuf n f = (List.range n).map f := by
  have h := Classical.choose_spec (sparseBuf_exists n f)
  apply List.ext_getElem?; intro j; by_cases hj : j < n
  . rw [List.getElem?_map, List.getElem?_range hj, Option.map_some]; exact h.2 j hj
  . rw [List.getElem?_eq_none (by unfold sparseBuf; rw [h.1]; omega),
      List.getElem?_eq_none (by rw [List.length_map, List.length_range]; omega)]

private theorem sparseBuf_len (n : Nat) (f : Nat -> Int) : aU8VecLenTyped (sparseBuf n f) = (n : Int) := by
  rw [sparseBuf_eq]; simp

private theorem sparseBuf_get (n : Nat) (f : Nat -> Int) (j : Int) :
    tar_checked_get_u8_typed (sparseBuf n f) j = if 0 <= j /\ j < (n : Int) then f j.toNat % 256 else 0 := by
  unfold tar_checked_get_u8_typed; rw [sparseBuf_len, sparseBuf_eq]
  by_cases h : 0 <= j /\ j < (n : Int)
  . rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega), ite_eq_left h]
    simp only [aU8VecRefTyped, show Not (j < 0) by omega, reduceIte, aU8Wrap,
      List.getElem?_map, List.getElem?_range (show j.toNat < n by omega), Option.map_some, Option.getD_some]
  . rw [dite_eq_right (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega), ite_eq_right h]

private theorem all_bytes_mode_loop_zeros (k : Nat) :
    forall (buf : List Int) (i : Int),
    (forall j : Int, 0 <= j -> j < (k : Int) -> tar_checked_get_u8_typed buf (i + j) = 0) ->
    tar_checked_all_bytes_mode_loop_typed buf i 0 (k : Int) (by omega) = true := by
  induction k with
  | zero => intro buf i _; rw [tar_checked_all_bytes_mode_loop_typed]; simp
  | succ m ih =>
    intro buf i hz; rw [tar_checked_all_bytes_mode_loop_typed]
    rw [show i = i + 0 by omega, hz 0 (by omega) (by omega)]
    simp only [show tar_checked_byte_mode_ok_p_typed 0 0 = true by decide, Bool.not_true, Bool.false_eq_true,
      dite_eq_right (show Not (((m + 1 : Nat) : Int) <= 0) by omega), reduceDIte,
      show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega, Int.add_zero]
    exact ih buf (i + 1) (fun j hj0 hj1 => by
      rw [show i + 1 + j = i + (j + 1) by omega]; exact hz (j + 1) (by omega) (by omega))

private theorem sum_u8_4_loop_foldl_nat (buf : List Int) (k : Nat) : forall (i acc : Int),
    tar_checked_sum_u8_4_loop_typed buf i acc (k : Int) (by omega) =
      (List.range k).foldl (fun (a : Int) (m : Nat) =>
        a + ((tar_checked_get_u8_typed buf (i + 4 * (m : Int)) + tar_checked_get_u8_typed buf (i + 4 * (m : Int) + 1)) +
          (tar_checked_get_u8_typed buf (i + 4 * (m : Int) + 2) +
           tar_checked_get_u8_typed buf (i + 4 * (m : Int) + 3)))) acc := by
  induction k with
  | zero => intro i acc; rw [tar_checked_sum_u8_4_loop_typed]; simp
  | succ m ih =>
    intro i acc; rw [tar_checked_sum_u8_4_loop_typed]
    simp only [dite_eq_right (show Not (((m + 1 : Nat) : Int) <= 0) by omega),
      show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
    rw [ih, List.range_succ_eq_map, List.foldl_cons, List.foldl_map]
    simp only [Int.natCast_zero, Int.mul_zero, Int.add_zero]
    congr 1; funext a d; rw [show i + 4 * ((d.succ : Nat) : Int) = i + 4 + 4 * (d : Int) by omega]

private theorem sum_u8_4_loop_foldl (buf : List Int) (i acc rem : Int) (h : rem >= 0) :
    tar_checked_sum_u8_4_loop_typed buf i acc rem h =
      (List.range rem.toNat).foldl (fun (a : Int) (m : Nat) =>
        a + ((tar_checked_get_u8_typed buf (i + 4 * (m : Int)) + tar_checked_get_u8_typed buf (i + 4 * (m : Int) + 1)) +
          (tar_checked_get_u8_typed buf (i + 4 * (m : Int) + 2) +
           tar_checked_get_u8_typed buf (i + 4 * (m : Int) + 3)))) acc := by
  refine Exists.elim (show exists k : Nat, rem = (k : Int) from Exists.intro rem.toNat
    (Int.toNat_of_nonneg h).symm) (fun k hk => ?_); subst hk
  rw [Int.toNat_natCast]; exact sum_u8_4_loop_foldl_nat buf k i acc

private theorem zero_fill_4_loop_replicate (k : Nat) :
    forall (n : Nat) (wp : Int), 0 <= wp -> wp + 4 * (k : Int) <= (n : Int) ->
    tar_checked_zero_fill_4_loop_typed (List.replicate n 0) wp (k : Int) (by omega) = List.replicate n 0 := by
  have hput0 : forall (n : Nat) (p : Int), 0 <= p -> p < (n : Int) ->
      tar_checked_put_u8_typed (List.replicate n 0) p 0 = List.replicate n 0 := by
    intro n p hp0 hp1; unfold tar_checked_put_u8_typed
    rw [dite_eq_left (by simp; omega)]; simp only [aU8VecSetTyped, show Not (p < 0) by omega, reduceIte, aU8Wrap]
    apply List.ext_getElem?; intro i; by_cases h : i = p.toNat <;> simp [h, List.getElem?_set] <;> omega
  induction k with
  | zero => intro n wp _ _; rw [tar_checked_zero_fill_4_loop_typed]; simp
  | succ m ih =>
    intro n wp h0 h1; rw [tar_checked_zero_fill_4_loop_typed]
    simp only [dite_eq_right (show Not (((m + 1 : Nat) : Int) <= 0) by omega),
      show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
    rw [hput0 n wp (by omega) (by omega), hput0 n (wp + 1) (by omega) (by omega),
      hput0 n (wp + 2) (by omega) (by omega), hput0 n (wp + 3) (by omega) (by omega)]
    exact ih n (wp + 4) (by omega) (by omega)

-- Concrete 512-byte ustar header for file "a" (mode=0644, size=1, mtime=0, tflag='0', chksum=007337)
private def fileHdrByte (k : Nat) : Int :=
  if k = 0 then 97
  else if 100 <= k && k <= 103 then 48
  else if k = 104 then 54
  else if k = 105 || k = 106 then 52
  else if (108 <= k && k <= 114) || (116 <= k && k <= 122) || (124 <= k && k <= 133) then 48
  else if k = 134 then 49
  else if (136 <= k && k <= 146) || k = 148 || k = 149 then 48
  else if k = 150 || k = 153 then 55
  else if k = 151 || k = 152 then 51
  else if k = 155 then 32
  else if k = 156 then 48
  else if k = 257 then 117
  else if k = 258 then 115
  else if k = 259 then 116
  else if k = 260 then 97
  else if k = 261 then 114
  else if k = 263 || k = 264 then 48
  else if (329 <= k && k <= 335) || (337 <= k && k <= 343) then 48
  else 0

-- Concrete 512-byte ustar header for dir "d/" (mode=0755, size=0, mtime=0, tflag='5', chksum=007430)
private def dirHdrByte (k : Nat) : Int :=
  if k = 0 then 100
  else if k = 1 then 47
  else if 100 <= k && k <= 103 then 48
  else if k = 104 then 55
  else if k = 105 || k = 106 then 53
  else if (108 <= k && k <= 114) || (116 <= k && k <= 122) || (124 <= k && k <= 134) then 48
  else if (136 <= k && k <= 146) || k = 148 || k = 149 then 48
  else if k = 150 then 55
  else if k = 151 then 52
  else if k = 152 then 51
  else if k = 153 then 48
  else if k = 155 then 32
  else if k = 156 then 53
  else if k = 257 then 117
  else if k = 258 then 115
  else if k = 259 then 116
  else if k = 260 then 97
  else if k = 261 then 114
  else if k = 263 || k = 264 then 48
  else if (329 <= k && k <= 335) || (337 <= k && k <= 343) then 48
  else 0

private def gnuHdrByte (k : Nat) : Int :=
  if k = 257 then 117
  else if k = 258 then 115
  else if k = 259 then 116
  else if k = 260 then 97
  else if k = 261 then 114
  else if k = 262 || k = 263 then 32
  else 0

private def badChkByte (k : Nat) : Int :=
  if k = 148 then 48 else if k = 149 then 48 else if k = 150 then 48
  else if k = 151 then 48 else if k = 152 then 48 else if k = 153 then 49
  else if k = 155 then 32 else fileHdrByte k

-- Valid header without device numbers (NUL fields), with data in the last four bytes (chksum=006100)
private def lastByteHdrByte (k : Nat) : Int :=
  if k = 150 then 54 else if k = 151 then 49 else if k = 152 || k = 153 then 48
  else if k = 508 then 1 else if 329 <= k then 0 else fileHdrByte k

/-- Public concrete witness: valid empty 1024-byte archive (`tar-validate = 1024`, `tar-valid? = true`)
    and valid file+dir entry headers (`check-ustar-magic = 1`, `validate-type-and-mode = 0`,
    `write-entry-row` stride-6 layout). -/
theorem witness_valid_empty_and_multi_entry_index :
    tar_checked_tar_validate_typed (sparseBuf 1024 (fun _ => 0)) 0 1024 0 8 4096 4096 = 1024 /\
    tar_checked_tar_valid_p_typed (sparseBuf 1024 (fun _ => 0)) 0 1024 0 8 4096 4096 = true /\
    tar_checked_check_ustar_magic_typed (sparseBuf 512 fileHdrByte) 0 0 = 1 /\
    tar_checked_check_ustar_magic_typed (sparseBuf 512 dirHdrByte) 0 0 = 1 /\
    tar_checked_validate_type_and_mode_typed 48 420 0 false = 0 /\
    tar_checked_validate_type_and_mode_typed 53 493 0 false = 0 /\
    tar_checked_write_entry_row_typed (tar_checked_tar_entries_new_typed 2) 0 0 512 1 48 420 0 =
      [0, 512, 1, 48, 420, 0, -1, -1, -1, -1, -1, -1] := by
  have hz : forall j : Int, tar_checked_get_u8_typed (sparseBuf 1024 (fun _ => 0)) j = 0 := by
    intro j; rw [sparseBuf_get]; split <;> rfl
  have hbz : forall p : Int, tar_checked_block_all_zero_p_typed (sparseBuf 1024 (fun _ => 0)) p = true := by
    intro p; unfold tar_checked_block_all_zero_p_typed; rw [hz, dite_eq_left rfl]
    exact all_bytes_mode_loop_zeros 511 _ _ (fun j _ _ => hz _)
  have hv : tar_checked_tar_validate_typed (sparseBuf 1024 (fun _ => 0)) 0 1024 0 8 4096 4096 = 1024 := by
    unfold tar_checked_tar_validate_typed tar_checked_tar_validate_into_typed tar_checked_validate_core_into_typed
    rw [sparseBuf_len]
    simp only [show ((1024 : Nat) : Int) = 1024 by rfl, show Int.fdiv (1024 - 0) 512 + 1 = 3 by decide]
    simp +decide only [reduceDIte]
    unfold tar_checked_scan_entries_loop_typed tar_checked_finish_eof_into_typed
    simp only [hbz]; decide +kernel
  refine And.intro hv (And.intro (by unfold tar_checked_tar_valid_p_typed; rw [hv]; decide) ?_)
  rw [sparseBuf_eq, sparseBuf_eq]; decide +kernel

/-- Concrete witness: downward-only relative symlink `"sub/b"` accepted with `FLAG-ALLOW-LINKS`
    (`flags = 1`), while `"../b"` and `".."` are rejected even at `parent_depth >= 1`
    (blocking symlink chain root escapes and PAX/ustar depth differentials). -/
theorem witness_safe_relative_symlink_with_flag :
    tar_checked_validate_type_and_mode_typed 50 511 1 false = 0 /\
    tar_checked_validate_type_and_mode_typed 49 420 1 false = 0 /\
    tar_checked_tar_link_safe_p_typed (strBytes "sub/b") 0 5 1 true = true /\
    tar_checked_tar_link_safe_p_typed (strBytes "../b") 0 4 1 true = false /\
    tar_checked_tar_link_safe_p_typed (strBytes "..") 0 2 2 true = false := by
  decide +kernel

/-- Concrete witness: valid POSIX.1-2001 PAX `'x'` record `"12 path=a/b\n"` accepted
    with `FLAG-ALLOW-PAX` (`flags = 2`), key classified as `1` (`path`), and value located at `[8..11)`. -/
theorem witness_safe_pax_with_flag :
    tar_checked_validate_type_and_mode_typed 120 420 2 false = 0 /\
    tar_checked_classify_pax_key_typed (strBytes "12 path=a/b\n") 3 4 = 1 /\
    tar_checked_pax_step_one_typed (strBytes "12 path=a/b\n") 0 12 0 0 false = 1 /\
    tar_checked_pax_step_one_typed (strBytes "12 path=a/b\n") 0 12 0 1 false = 8 /\
    tar_checked_pax_step_one_typed (strBytes "12 path=a/b\n") 0 12 0 1 true = 3 := by
  decide +kernel

/-- Public concrete witness for error `-1` (invalid args: bad flags `16`, OOB end, `max-entries = 0`). -/
theorem witness_err_neg1_invalid_args :
    tar_checked_tar_validate_typed (sparseBuf 1024 (fun _ => 0)) 0 1024 16 8 4096 4096 = -1 /\
    tar_checked_tar_validate_typed (sparseBuf 1024 (fun _ => 0)) 0 2048 0 8 4096 4096 = -1 /\
    tar_checked_tar_validate_typed (sparseBuf 1024 (fun _ => 0)) 0 1024 0 0 4096 4096 = -1 := by
  -- evaluates the validator: a corollary of the general rejection theorem could not fail on its own
  rw [sparseBuf_eq]; decide +kernel

/-- Concrete witness for error `-2` (truncated `< 1024` B archive, short EOF block,
    and truncated data span). -/
theorem witness_err_neg2_truncated :
    tar_checked_tar_validate_typed (sparseBuf 512 (fun _ => 0)) 0 512 0 8 4096 4096 = -2 /\
    tar_checked_tar_meta_rc_typed
      (tar_checked_finish_eof_into_typed (sparseBuf 512 (fun _ => 0)) 0 0 512 0 8 0 0 0 0 0 0 (-1)
        tar_checked_tar_meta_new_typed (-1)) = -2 /\
    tar_checked_validate_data_span_typed (sparseBuf 512 (fun _ => 0)) 512 512 10 4096 4096 = -2 := by
  have h := (tar_validate_bad_flags_and_bounds_rejected (sparseBuf 512 (fun _ => 0)) 0 512 0 8 4096 4096).2
  rw [sparseBuf_len] at h
  refine And.intro (h (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    (by decide) (by omega) (by decide) (by omega)).1 ?_
  unfold tar_checked_finish_eof_into_typed tar_checked_validate_data_span_typed; decide +kernel

/-- Public concrete witness for error `-3` (bad ustar magic, GNU magic rejected without
    `FLAG-ALLOW-GNU-MAGIC`, and GNU magic accepted with `flags = 4`). -/
theorem witness_err_neg3_bad_magic :
    tar_checked_check_ustar_magic_typed (sparseBuf 512 (fun _ => 0)) 0 0 = -3 /\
    tar_checked_validate_hdr_core_typed (sparseBuf 512 (fun _ => 0)) 0 0 = -3 /\
    tar_checked_check_ustar_magic_typed (sparseBuf 512 gnuHdrByte) 0 0 = -3 /\
    tar_checked_check_ustar_magic_typed (sparseBuf 512 gnuHdrByte) 0 4 = 2 := by
  unfold tar_checked_validate_hdr_core_typed tar_checked_check_ustar_magic_typed
  simp only [sparseBuf_get]; decide +kernel

/-- Public concrete witness for error `-4` (header checksum mismatch rejected by `validate-hdr-core`). -/
theorem witness_err_neg4_bad_checksum :
    tar_checked_validate_hdr_core_typed (sparseBuf 512 badChkByte) 0 0 = -4 /\
    tar_checked_validate_hdr_core_typed (sparseBuf 512 lastByteHdrByte) 0 0 = 1 := by
  refine And.intro ?_ ?_ <;>
    (unfold tar_checked_validate_hdr_core_typed tar_checked_tar_hdr_checksum_typed
     rw [sparseBuf_len, sum_u8_4_loop_foldl _ 0 256 37, sum_u8_4_loop_foldl _ (0 + 156) _ 89]
     simp only [sparseBuf_get]
     rw [sparseBuf_eq]; decide +kernel)

/-- Public concrete witness for error `-5` (base-256 `0x80` smuggling, non-octal `'8'`,
    negative sign `'-'`, and zero-width field). -/
theorem witness_err_neg5_bad_octal_and_base256 :
    tar_checked_parse_octal_field_typed [128, 0, 0, 0, 0, 0, 0, 1] 0 8 false = -5 /\
    tar_checked_parse_octal_field_typed (strBytes "8000000\x00") 0 8 false = -5 /\
    tar_checked_parse_octal_field_typed (strBytes "-000001\x00") 0 8 false = -5 /\
    tar_checked_parse_octal_field_typed [] 0 0 false = -5 := by
  have h128 : tar_checked_get_u8_typed [128, 0, 0, 0, 0, 0, 0, 1] 0 = 128 := by decide
  refine And.intro ?_ (by decide +kernel)
  unfold tar_checked_parse_octal_field_typed; simp only [Int.reduceLE, reduceDIte, Bool.false_eq_true]
  rw [tar_checked_parse_octal_loop_typed, h128]; decide +kernel

/-- Public concrete witness for error `-6` (char dev `'3'`, block dev `'4'`, FIFO `'6'`,
    global PAX `'g'`, GNU `'L'`/`'K'`, and PAX `'x'` without `FLAG-ALLOW-PAX`). -/
theorem witness_err_neg6_devices_fifo_gnu :
    tar_checked_validate_type_and_mode_typed 51 420 15 false = -6 /\
    tar_checked_validate_type_and_mode_typed 52 420 15 false = -6 /\
    tar_checked_validate_type_and_mode_typed 54 420 15 false = -6 /\
    tar_checked_validate_type_and_mode_typed 103 420 15 false = -6 /\
    tar_checked_validate_type_and_mode_typed 76 420 15 false = -6 /\
    tar_checked_validate_type_and_mode_typed 75 420 15 false = -6 /\
    tar_checked_validate_type_and_mode_typed 120 420 0 false = -6 := by
  decide

/-- Public concrete witness for error `-7` (CVE-2007-4559 Tar-Slip `../etc/passwd`, `/etc/shadow`,
    `a/../b`, `a\\b`, `C:x`, and non-zero size on directory `'5'`). -/
theorem witness_err_neg7_tar_slip_paths :
    tar_checked_tar_path_safe_p_typed (strBytes "../etc/passwd") 0 13 = false /\
    tar_checked_tar_path_safe_p_typed (strBytes "/etc/shadow") 0 11 = false /\
    tar_checked_tar_path_safe_p_typed (strBytes "a/../b") 0 6 = false /\
    tar_checked_tar_path_safe_p_typed (strBytes "a\\b") 0 3 = false /\
    tar_checked_tar_path_safe_p_typed (strBytes "C:x") 0 3 = false /\
    tar_checked_validate_entry_paths_and_links_typed (sparseBuf 512 dirHdrByte) 0 53 1 (-1) 0 = -7 /\
    tar_checked_validate_entry_paths_and_links_typed (sparseBuf 512 dirHdrByte) 0 53 0 (-1) 0 = 0 := by
  have hup : tar_checked_validate_ustar_path_typed (sparseBuf 512 dirHdrByte) 0 53 = 0 := by
    rw [sparseBuf_eq]; decide +kernel
  unfold tar_checked_validate_entry_paths_and_links_typed; rw [hup]; decide +kernel

/-- Concrete witness for error `-8` (symlink/hardlink without `FLAG-ALLOW-LINKS`,
    absolute link target `/etc/passwd`, and escaping relative symlink `../../etc/passwd`). -/
theorem witness_err_neg8_symlink_escape :
    tar_checked_validate_type_and_mode_typed 50 511 0 false = -8 /\
    tar_checked_validate_type_and_mode_typed 49 420 0 false = -8 /\
    tar_checked_tar_link_safe_p_typed (strBytes "/etc/passwd") 0 11 2 true = false /\
    tar_checked_tar_link_safe_p_typed (strBytes "../../etc/passwd") 0 16 1 true = false := by
  decide +kernel

/-- Concrete witness for Windows device names (`-7`, `-8`, `-9`, `-14`): member names, a ustar prefix, PAX `path` and
    `linkpath`, link targets and the header encoder refuse them in any case, below a directory, as a directory, with an
    extension and with trailing spaces, and refuse `COM` and `LPT` before bytes that are not UTF-8, such as the superscripts
    of code pages 1252, 850, 437, 863, 869 and 949, GB18030, Shift_JIS-2004 and EUC-JIS-2004. Near misses, valid UTF-8 after
    `COM` or `LPT` and the Johab superscript `DD 99` (valid UTF-8 for U+0759, not covered) are accepted. -/
theorem witness_windows_device_names :
    let ok := fun (b : List Int) => tar_checked_tar_path_safe_p_typed b 0 (b.length : Int)
    let link := fun (b : List Int) => tar_checked_tar_link_safe_p_typed b 0 (b.length : Int) 1 true
    let com := strBytes "COM"
    let lpt := strBytes "lpt"
    let hdr := fun (n p : String) => strBytes n ++ List.replicate (345 - n.length) 0 ++ strBytes p ++ List.replicate 155 0
    let enc := fun (n p l : String) (tf : Int) => tar_checked_tar_encode_hdr_check_typed (strBytes n) 0 (n.length : Int)
      (strBytes p) 0 (p.length : Int) (strBytes l) 0 (l.length : Int) 420 0 0 0 0 tf 512 0
    ["CON", "con", "PRN", "aux", "Nul", "COM0", "com9", "LPT0", "lpt9", "CONIN$", "conout$", "Clock$", "d/CON/f",
      "dir/NUL.txt", "COM1.tar.gz", "Con  .txt", "PRN  ", "aux ."].all
      (fun n => ok (strBytes n) = false && link (strBytes n) = false) = true /\
    [com ++ [194, 185], com ++ [194, 178], lpt ++ [194, 179], com ++ [178], com ++ [179], com ++ [185], com ++ [251],
      lpt ++ [252], lpt ++ [253], lpt ++ [166], com ++ [153, 32], com ++ [154, 46, 97], lpt ++ [128], lpt ++ [255],
      com ++ [169, 246], lpt ++ [169, 247, 47, 97], com ++ [169, 248], com ++ [129, 48, 133, 53], lpt ++ [129, 48, 133, 54, 46],
      com ++ [133, 75], lpt ++ [133, 79], com ++ [169, 172], lpt ++ [169, 176], com ++ [233], com ++ [178, 49],
      com ++ [97, 32, 178], com ++ [194], lpt ++ [194, 46, 97], com ++ [224, 159, 191], lpt ++ [237, 160, 128]].all
      (fun b => ok b = false) = true /\
    ["COM", "COM10", "LPT/1", "console.txt", "nulls", "aux-data", "x.con", "CO N", "CON x", " CON", "_CON", "conin",
      "clock", "clock$$", "CONOUT$x"].all (fun n => ok (strBytes n) && link (strBytes n)) = true /\
    [com ++ [194, 180], com ++ [194, 185, 49], com ++ [126], com ++ [195, 169], lpt ++ [221, 153], com ++ [226, 130, 172],
      lpt ++ [32, 240, 159, 152, 128], strBytes "co" ++ [178], strBytes "nul" ++ [178]].all ok = true /\
    tar_checked_validate_ustar_path_typed (hdr "NUL.txt" "") 0 48 = -7 /\
    tar_checked_validate_ustar_path_typed (hdr "aux/" "") 0 53 = -7 /\
    tar_checked_validate_ustar_path_typed (hdr "a.txt" "d/con") 0 48 = -7 /\
    tar_checked_validate_ustar_path_typed (hdr "nulls" "d/cons") 0 48 = 0 /\
    tar_checked_pax_step_one_typed (strBytes "14 path=a/NUL\n") 0 14 0 0 false = -9 /\
    tar_checked_pax_step_one_typed (strBytes "16 linkpath=CON\n") 0 16 0 0 false = -9 /\
    enc "nul" "" "" 48 = -14 /\ enc "a" "Com1" "" 48 = -14 /\ enc "a" "" "AUX" 50 = -14 /\
    enc "a" "" "d/prn.x" 49 = -14 /\ enc "null" "com" "auxs" 50 = 512 := by
  decide +kernel

/-- Concrete witness for error `-9` (PAX path traversal `15 path=../a/b\n`, forbidden
    key `8 uid=0\n`, chained PAX `has_pax = true`, and orphan PAX at EOF). -/
theorem witness_err_neg9_pax_violations :
    tar_checked_pax_step_one_typed (strBytes "15 path=../a/b\n") 0 15 0 0 false = -9 /\
    tar_checked_pax_step_one_typed (strBytes "8 uid=0\n") 0 8 0 0 false = -9 /\
    tar_checked_validate_type_and_mode_typed 120 420 2 true = -9 /\
    tar_checked_tar_meta_rc_typed
      (tar_checked_finish_eof_into_typed (sparseBuf 1024 (fun _ => 0)) 0 0 1024 2 8 0 0 0 0 1 2 512
        tar_checked_tar_meta_new_typed (-1)) = -9 := by
  have huid : tar_checked_pax_step_one_typed (strBytes "8 uid=0\n") 0 8 0 0 false = -9 := by
    unfold tar_checked_pax_step_one_typed
    simp only [show tar_checked_parse_pax_reclen_typed (strBytes "8 uid=0\n") 0 8 = 8 by decide +kernel,
      show tar_checked_find_byte_typed (strBytes "8 uid=0\n") 0 32 8 = 1 by decide +kernel,
      show tar_checked_find_byte_typed (strBytes "8 uid=0\n") 2 61 5 = 5 by decide +kernel,
      show tar_checked_get_u8_typed (strBytes "8 uid=0\n") 7 = 10 by decide +kernel,
      show tar_checked_classify_pax_key_typed (strBytes "8 uid=0\n") 2 3 = 0 by decide +kernel, Int.reduceLT,
      Int.reduceAdd, Int.reduceSub, Int.reduceLE, Int.reduceEq, reduceDIte, decide_true,
      decide_false, Bool.not_true, Bool.or_false, Bool.false_eq_true]
  unfold tar_checked_finish_eof_into_typed; rw [huid]; decide +kernel

/-- Concrete witness for errors `-11` (`max-entry-bytes` / `max-total-bytes` exceeded),
    `-12` (non-zero tail pad & trailing bytes after EOF), and `-13` (SUID `04755` = `2541`,
    SGID `02755` = `1517`, sticky `01777` = `1023`). -/
theorem witness_err_neg10_neg11_neg12_neg13_caps_pad_suid :
    tar_checked_validate_data_span_typed (sparseBuf 1024 (fun _ => 0)) 0 1024 500 100 1000 = -11 /\
    tar_checked_validate_data_span_typed (sparseBuf 1024 (fun _ => 0)) 0 1024 500 1000 100 = -11 /\
    tar_checked_validate_data_span_typed (sparseBuf 512 (fun k => if k = 1 then 1 else 0)) 0 512 1 4096 4096 = -12 /\
    tar_checked_tar_meta_rc_typed
      (tar_checked_finish_eof_into_typed (sparseBuf 1536 (fun _ => 0)) 0 0 1536 0 8 0 0 0 0 0 0 (-1)
        tar_checked_tar_meta_new_typed (-1)) = -12 /\
    tar_checked_validate_type_and_mode_typed 48 2541 0 false = -13 /\
    tar_checked_validate_type_and_mode_typed 48 1517 0 false = -13 /\
    tar_checked_validate_type_and_mode_typed 53 1023 0 false = -13 := by
  have hz : forall j : Int, tar_checked_get_u8_typed (sparseBuf 1536 (fun _ => 0)) j = 0 := by
    intro j; rw [sparseBuf_get]; split <;> rfl
  have hbz : tar_checked_block_all_zero_p_typed (sparseBuf 1536 (fun _ => 0)) (0 + 512) = true := by
    unfold tar_checked_block_all_zero_p_typed; rw [hz, dite_eq_left rfl]
    exact all_bytes_mode_loop_zeros 511 _ _ (fun j _ _ => hz _)
  unfold tar_checked_validate_data_span_typed tar_checked_finish_eof_into_typed
  rw [hbz, sparseBuf_eq (n := 512)]; decide +kernel

/-- Public concrete witness for error `-10` (`max-entries` exceeded at `ecount >= max_entries`). -/
theorem witness_err_neg10_max_entries :
    tar_checked_validate_step_at_typed (sparseBuf 512 fileHdrByte) 0 1536 0 1 4096 4096 1 (-1) 0 = -10 := by
  have hdev : tar_checked_parse_octal_field_typed (sparseBuf 512 fileHdrByte) (0 + 329) 8 true = 0 := by
    rw [sparseBuf_eq]; decide +kernel
  unfold tar_checked_validate_step_at_typed tar_checked_hdr_precheck_typed tar_checked_validate_hdr_core_typed
    tar_checked_tar_hdr_checksum_typed
  rw [hdev, sparseBuf_len, sum_u8_4_loop_foldl _ 0 256 37, sum_u8_4_loop_foldl _ (0 + 156) _ 89]
  simp only [sparseBuf_get]; rw [sparseBuf_eq]; decide +kernel

/-- Concrete witness for error `-14` (encoder rejections leave `dst` untouched, plus
    valid `tar-encode-hdr-check = 512`, `tar-encode-eof-check = 1024`, and `tar-encode-eof-into`
    on a 1024-byte zero buffer). -/
theorem witness_err_neg14_encoder_and_roundtrip :
    tar_checked_tar_encode_hdr_check_typed (strBytes "a") 0 1 [] 0 0 [] 0 0 2541 0 0 0 0 48 512 0 = -14 /\
    tar_checked_tar_encode_hdr_check_typed (strBytes "../a") 0 4 [] 0 0 [] 0 0 420 0 0 0 0 48 512 0 = -14 /\
    tar_checked_tar_encode_hdr_check_typed (strBytes "a") 0 1 [] 0 0 [] 0 0 420 0 0 0 0 48 100 0 = -14 /\
    tar_checked_tar_encode_hdr_into_typed (strBytes "a") 0 1 [] 0 0 [] 0 0 2541 0 0 0 0 48 [9, 8, 7] 0 = [9, 8, 7] /\
    tar_checked_tar_encode_eof_check_typed 512 0 = -14 /\
    tar_checked_tar_encode_eof_into_typed [9, 8, 7] 0 = [9, 8, 7] /\
    tar_checked_tar_encode_hdr_check_typed (strBytes "a") 0 1 [] 0 0 [] 0 0 420 0 0 0 0 48 512 0 = 512 /\
    tar_checked_tar_encode_eof_check_typed 1024 0 = 1024 /\
    tar_checked_tar_encode_eof_into_typed (List.replicate 1024 0) 0 = List.replicate 1024 0 := by
  have heof : tar_checked_tar_encode_eof_into_typed (List.replicate 1024 0) 0 = List.replicate 1024 0 := by
    unfold tar_checked_tar_encode_eof_into_typed
    rw [show aU8VecLenTyped (List.replicate 1024 0) = 1024 by simp only [aU8VecLenTyped, List.length_replicate]; rfl,
      dite_eq_right (by decide)]
    exact zero_fill_4_loop_replicate 256 1024 0 (by omega) (by omega)
  simp only [heof, and_true]; decide +kernel

/-! ## Complete Axiom Audit (100% of Public Theorems) -/

#print axioms tar_flags_bounds_exact
#print axioms tar_meta_fail_clears_all_slots
#print axioms tar_validate_bad_flags_and_bounds_rejected
#print axioms tar_61bit_size_rounding_safe
#print axioms tar_mode_suid_sgid_sticky_forbidden
#print axioms tar_path_safe_rejects_tar_slip
#print axioms tar_device_key_covers_every_windows_name
#print axioms tar_link_safe_rejects_windows_device
#print axioms tar_utf8_next_st_exact
#print axioms tar_stem_not_utf8_exact
#print axioms tar_link_safe_rejects_port_before_non_utf8
#print axioms tar_link_safe_rejects_every_legacy_port_name
#print axioms tar_symlink_hardlink_blocked_without_flag
#print axioms tar_forbidden_typeflag_devices_and_gnu_blocked
#print axioms tar_pax_forbidden_without_flag
#print axioms tar_pax_size_desync_and_oversize_rejected_neg9
#print axioms tar_index_entries_reuse_no_stale_rows
#print axioms tar_checksum_mismatch_rejected_neg4
#print axioms tar_encoders_error_leave_dst_untouched
#print axioms witness_valid_empty_and_multi_entry_index
#print axioms witness_safe_relative_symlink_with_flag
#print axioms witness_safe_pax_with_flag
#print axioms witness_err_neg1_invalid_args
#print axioms witness_err_neg2_truncated
#print axioms witness_err_neg3_bad_magic
#print axioms witness_err_neg4_bad_checksum
#print axioms witness_err_neg5_bad_octal_and_base256
#print axioms witness_err_neg6_devices_fifo_gnu
#print axioms witness_err_neg7_tar_slip_paths
#print axioms witness_err_neg8_symlink_escape
#print axioms witness_windows_device_names
#print axioms witness_err_neg9_pax_violations
#print axioms witness_err_neg10_neg11_neg12_neg13_caps_pad_suid
#print axioms witness_err_neg10_max_entries
#print axioms witness_err_neg14_encoder_and_roundtrip

end TarCheckedProof
