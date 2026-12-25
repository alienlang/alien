-- @alien-proof: extracted
/-
  ElfCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 custom axioms)
  formal proofs for `lib/elf_checked.aln` (System V gABI ELF64 Anti-CVE Executable &
  Shared-Object Loader Validator and Canonical Checked Encoders), extracted mechanically
  into `ElfCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienTypedPrelude
import ElfCheckedExtracted

namespace ElfCheckedProof
open AlienPrelude AlienTypedPrelude ElfCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Section 1: Core Vector, Buffer & Bitwise Helpers -/

private theorem put_i64_len (m : List Int) (i v : Int) :
    aI64VecLenTyped (elf_checked_put_i64_typed m i v) = aI64VecLenTyped m :=
  alien_put_i64_len m i v

private theorem put_i64_ref_same (m : List Int) (i v : Int) (h0 : 0 <= i) (h1 : i < aI64VecLenTyped m) :
    aI64VecRefTyped (elf_checked_put_i64_typed m i v) i = v :=
  alien_put_i64_ref_same m i v h0 h1

private theorem put_i64_ref_ne (m : List Int) (i j v : Int) (hj : 0 <= j) (hne : Ne j i) :
    aI64VecRefTyped (elf_checked_put_i64_typed m i v) j = aI64VecRefTyped m j :=
  alien_put_i64_ref_ne m i j v hj hne

private theorem meta_write_lo_len (m : List Int) (s0 s1 s2 s3 s4 s5 s6 : Int) :
    aI64VecLenTyped (elf_checked_meta_write_lo_typed m s0 s1 s2 s3 s4 s5 s6) = aI64VecLenTyped m := by
  unfold elf_checked_meta_write_lo_typed; split; rfl; simp only [put_i64_len]

private theorem meta_write_hi_len (m : List Int) (s7 s8 s9 s10 s11 s12 s13 : Int) :
    aI64VecLenTyped (elf_checked_meta_write_hi_typed m s7 s8 s9 s10 s11 s12 s13) = aI64VecLenTyped m := by
  unfold elf_checked_meta_write_hi_typed; split; rfl; simp only [put_i64_len]

private theorem dite_or3 (a b : Prop) [Decidable a] [Decidable b] (c : Bool) (h : a \/ b \/ c = true) :
    (if _h : a then true else if _h : b then true else c) = true := by
  by_cases ha : a <;> by_cases hb : b <;> simp_all

private theorem dite_or3_and (a b : Prop) [Decidable a] [Decidable b] (c d : Bool)
    (h : a \/ b \/ (c = false /\ d = true)) :
    (if _h : a then true else if _h : b then true else if _h : (!c) = true then d else false) = true := by
  by_cases ha : a <;> by_cases hb : b <;> simp_all

private theorem get_u8_in_byte_range (buf : List Int) (i : Int) :
    0 <= elf_checked_get_u8_typed buf i /\ elf_checked_get_u8_typed buf i <= 255 :=
  alien_get_u8_bounds buf i

private theorem nat_and_pred_eq_zero_iff_pow2 :
    forall n : Nat, 0 < n -> (n &&& (n - 1) = 0 <-> exists k : Nat, n = 2 ^ k) := by
  intro n
  induction n using Nat.strongRecOn with
  | ind n ih =>
    intro hn
    by_cases h1 : n = 1
    . subst h1
      constructor
      . intro _; exact (.intro 0 rfl)
      . intro _; rfl
    . have hge2 : 2 <= n := by omega
      by_cases hodd : n % 2 = 1
      . constructor
        . intro hand
          have hdiv : (n &&& (n - 1)) / 2 = 0 := by rw [hand]
          rw [Nat.and_div_two_pow (n := 1)] at hdiv
          simp only [Nat.pow_one] at hdiv
          have hnd : (n - 1) / 2 = n / 2 := by omega
          rw [hnd, Nat.and_self] at hdiv
          omega
        . intro (.intro k hk)
          cases k with
          | zero => omega
          | succ k' =>
            have hev : (2 ^ (k' + 1)) % 2 = 0 := by rw [Nat.pow_succ]; omega
            omega
      . have hev : n % 2 = 0 := by omega
        have hmpos : 0 < n / 2 := by omega
        have hmlt : n / 2 < n := by omega
        have hstep : n &&& (n - 1) = 0 <-> (n / 2) &&& (n / 2 - 1) = 0 := by
          have hmod0 : (n &&& (n - 1)) % 2 = 0 := by
            rw [Nat.and_mod_two_pow (n := 1)]
            simp only [Nat.pow_one, hev, Nat.zero_and]
          have hdiv : (n &&& (n - 1)) / 2 = (n / 2) &&& (n / 2 - 1) := by
            rw [Nat.and_div_two_pow (n := 1)]
            simp only [Nat.pow_one]
            have hnd : (n - 1) / 2 = n / 2 - 1 := by omega
            rw [hnd]
          constructor
          . intro h0; rw [<- hdiv, h0]
          . intro h0; omega
        rw [hstep, ih (n / 2) hmlt hmpos]
        constructor
        . intro (.intro k hk)
          refine (.intro (k + 1) ?_)
          rw [Nat.pow_succ]
          omega
        . intro (.intro k hk)
          cases k with
          | zero => omega
          | succ k' =>
            refine (.intro k' ?_)
            rw [Nat.pow_succ] at hk
            omega

private theorem pow2_le_max_fixnum_exp (k : Nat) (h : (2 : Int) ^ k <= 1152921504606846975) : k <= 59 := by
  by_cases hk : k <= 59
  . exact hk
  . exfalso
    have h60 : 60 <= k := by omega
    have hnat : (2 : Nat) ^ 60 <= (2 : Nat) ^ k := Nat.pow_le_pow_right (by omega) h60
    have hpow : (2 : Int) ^ 60 <= (2 : Int) ^ k := by exact_mod_cast hnat
    have hval : (2 : Int) ^ 60 = 1152921504606846976 := by decide
    omega

private theorem pow2_le_59_bound (k : Nat) (hk : k <= 59) :
    0 < (2 : Int) ^ k /\ (2 : Int) ^ k <= 1152921504606846975 := by
  have hnat : (2 : Nat) ^ k <= (2 : Nat) ^ 59 := Nat.pow_le_pow_right (by omega) hk
  have hpos : (0 : Nat) < (2 : Nat) ^ k := Nat.pow_pos (by omega)
  have h59 : (2 : Nat) ^ 59 = 576460752303423488 := by decide
  have hcast : ((2 : Nat) ^ k : Int) = (2 : Int) ^ k := by simp
  omega

private theorem aFxWrap_eq_self (n : Int) (h1 : 0 <= n) (h2 : n < 1152921504606846976) : aFxWrap n = n :=
  alien_fxWrap_of_nonneg h1 h2

/-! ## Section 2: Pass 1 - Universal Primitives & Safety -/

/-- Exact flags validation bounds (`0 <= flags <= 31`), `FLAG-REQUIRE-GNU-STACK = 16`,
    and immediate `-1` rejection for any out-of-range flags value. -/
theorem elf64_flags_bounds_exact (flags : Int) : elf_checked_flag_require_gnu_stack_typed = 16 /\
    (elf_checked_elf64_flags_valid_p_typed flags = true <-> 0 <= flags /\ flags <= 31) /\
    (forall (buf : List Int) (pos n maxP maxS : Int), (flags < 0 \/ flags > 31) ->
      elf_checked_elf64_validate_typed buf pos n flags maxP maxS = -1) := by
  refine (.intro rfl (.intro ?_ ?_))
  . unfold elf_checked_elf64_flags_valid_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
  . intro buf pos n maxP maxS hbad
    unfold elf_checked_elf64_validate_typed elf_checked_elf64_flags_valid_p_typed
    have hfl : ((decide (flags >= 0)) && (decide (flags <= 31))) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hfl, Bool.not_false, reduceDIte, dite_eq_ite, ite_self, reduceIte]

/-- Zero-stale-slot hygiene: `meta-fail` preserves length, writes `err` to `meta[0]`
    (`elf64-meta-rc = err`), and resets every remaining metadata slot `1..13` to `-1`. -/
theorem elf64_meta_fail_clears_all_slots (m : List Int) (err : Int) (hlen : aI64VecLenTyped m >= 14) :
    aI64VecLenTyped (elf_checked_meta_fail_typed m err) = aI64VecLenTyped m /\
    elf_checked_elf64_meta_rc_typed (elf_checked_meta_fail_typed m err) = err /\
    aI64VecRefTyped (elf_checked_meta_fail_typed m err) 0 = err /\ (forall j : Int, 1 <= j -> j <= 13 ->
      aI64VecRefTyped (elf_checked_meta_fail_typed m err) j = -1) := by
  have hlen_f : aI64VecLenTyped (elf_checked_meta_fail_typed m err) = aI64VecLenTyped m := by
    unfold elf_checked_meta_fail_typed; rw [meta_write_hi_len, meta_write_lo_len]
  have hall : forall j : Int, 0 <= j -> j <= 13 ->
      aI64VecRefTyped (elf_checked_meta_fail_typed m err) j = if j = 0 then err else -1 := by
    intro j hj0 hj13
    unfold elf_checked_meta_fail_typed elf_checked_meta_write_hi_typed
    simp only [meta_write_lo_len, show Not (aI64VecLenTyped m < 14) by omega, reduceDIte]
    unfold elf_checked_meta_write_lo_typed; simp only [show Not (aI64VecLenTyped m < 14) by omega, reduceDIte]
    rcases (show j = 0 \/ j = 1 \/ j = 2 \/ j = 3 \/ j = 4 \/ j = 5 \/ j = 6 \/ j = 7 \/ j = 8 \/ j = 9 \/ j = 10 \/ j
        = 11 \/
      j = 12 \/ j = 13 by omega) with
      rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
    (repeat first
      | (rw [put_i64_ref_same _ _ _ (by omega) (by (repeat rw [put_i64_len]); omega)]; simp)
      | rw [put_i64_ref_ne _ _ _ _ (by omega) (by omega)])
  have hslot0 : aI64VecRefTyped (elf_checked_meta_fail_typed m
      err) 0 = err := by simpa using hall 0 (by omega) (by omega)
  refine .intro hlen_f (.intro ?_ (.intro hslot0 (fun j hj1 hj13 => ?_)))
  . unfold elf_checked_elf64_meta_rc_typed elf_checked_get_i64_typed
    simp only [hlen_f, show Not (aI64VecLenTyped m < 14) by omega, reduceDIte]
    rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]; exact hslot0
  . simpa [show Ne j 0 by omega] using hall j (by omega) hj13

/-- Universal 61-bit-safe u64 reader bounds: rejects OOB spans or top byte `>= 16` (`>= 2^60`)
    with `-1`, and returns a value in `[0, 2^60 - 1]` for every valid in-range 8-byte span. -/
theorem elf64_read_u64_safe_61bit_bounds (buf : List Int) (pos end_ : Int) (be : Bool) :
    ((pos < 0 \/ end_ < 0 \/ pos > end_ \/ end_ > aU8VecLenTyped buf \/ end_ - pos < 8 \/
      elf_checked_get_u8_typed buf (if be then pos else pos + 7) >= 16) ->
      elf_checked_elf64_read_u64_safe_typed buf pos end_ be = -1) /\
    ((0 <= pos /\ pos + 8 <= end_ /\ end_ <= aU8VecLenTyped buf /\
      elf_checked_get_u8_typed buf (if be then pos else pos + 7) < 16) ->
      0 <= elf_checked_elf64_read_u64_safe_typed buf pos end_ be /\
      elf_checked_elf64_read_u64_safe_typed buf pos end_ be <= 1152921504606846975) := by
  constructor
  . intro h
    unfold elf_checked_elf64_read_u64_safe_typed
    split
    . rfl
    . rename_i hnb
      simp only [Bool.or_eq_true, decide_eq_true_eq] at hnb
      have htop : elf_checked_get_u8_typed buf (if be then pos else pos + 7) >= 16 := by
        rcases h with h | h | h | h | h | h <;> first | exact h | exfalso; exact hnb (by omega)
      unfold elf_checked_read_u64_at_typed
      dsimp only
      have hcond : (if _h : be = true then pos else pos + 7) = (if be then pos else pos + 7) := by
        cases be <;> rfl
      rw [hcond]
      simp only [htop, reduceDIte]
  . intro (.intro hp0 (.intro hpe (.intro hend htop)))
    unfold elf_checked_elf64_read_u64_safe_typed
    have hnb : Not ((((((decide (pos < 0)) || (decide (end_ < 0))) || (decide (pos > end_))) ||
                   (decide (end_ > aU8VecLenTyped buf))) || (decide (end_ - pos < 8))) = true) := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hnb, reduceDIte]
    unfold elf_checked_read_u64_at_typed
    have h0 := get_u8_in_byte_range buf pos
    have h1 := get_u8_in_byte_range buf (pos + 1)
    have h2 := get_u8_in_byte_range buf (pos + 2)
    have h3 := get_u8_in_byte_range buf (pos + 3)
    have h4 := get_u8_in_byte_range buf (pos + 4)
    have h5 := get_u8_in_byte_range buf (pos + 5)
    have h6 := get_u8_in_byte_range buf (pos + 6)
    have h7 := get_u8_in_byte_range buf (pos + 7)
    cases be
    . simp only [Bool.false_eq_true, reduceIte] at htop
      dsimp only
      simp only [Bool.false_eq_true, reduceDIte,
                 show Not (elf_checked_get_u8_typed buf (pos + 7) >= 16) by omega]
      omega
    . simp only [reduceIte] at htop
      dsimp only
      simp only [Bool.false_eq_true, reduceDIte,
                 show Not (elf_checked_get_u8_typed buf pos >= 16) by omega]
      omega

/-- Exact specification of the O(1) bitwise `elf64-pow2?` predicate:
    `elf64-pow2?(x) = true <-> exists k <= 59, x = 2^k`. -/
theorem elf64_pow2_iff_exact_pow2 (x : Int) :
    elf_checked_elf64_pow2_p_typed x = true <-> exists k : Nat, k <= 59 /\ x = (2 : Int) ^ k := by
  unfold elf_checked_elf64_pow2_p_typed elf_checked_max_fixnum_typed
  by_cases hpos : x > 0
  . by_cases hle : x <= 1152921504606846975
    . simp only [hpos, hle, reduceDIte, decide_eq_true_eq]
      have hwx : aFxWrap x = x := aFxWrap_eq_self x (by omega) (by omega)
      have hw1 : aFxWrap 1 = 1 := by decide
      have hsub : aFxSubInt x 1 = x - 1 := by
        unfold aFxSubInt
        rw [hwx, hw1]
        exact aFxWrap_eq_self (x - 1) (by omega) (by omega)
      have hmodx : Int.emod x aFxModVal = x := Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
      have hmodxm1 : Int.emod (x - 1) aFxModVal = x - 1 :=
        Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
      have hnat_and_lt : (x.toNat &&& (x - 1).toNat) < 1152921504606846976 := by
        have hle1 : (x.toNat &&& (x - 1).toNat) <= x.toNat := Nat.and_le_left
        omega
      have hand_eq : aFxAndInt x (aFxSubInt x 1) = ((x.toNat &&& (x - 1).toNat : Nat) : Int) := by
        rw [hsub]
        unfold aFxAndInt
        rw [hmodx, hmodxm1, Int.ofNat_eq_natCast]
        exact aFxWrap_eq_self _ (by omega) (by omega)
      rw [hand_eq]
      have hpred : (x - 1).toNat = x.toNat - 1 := by omega
      rw [hpred]
      have hiff_nat : ((x.toNat &&& (x.toNat - 1) : Nat) : Int) = 0 <-> x.toNat &&& (x.toNat - 1) = 0 := by
        omega
      rw [hiff_nat, nat_and_pred_eq_zero_iff_pow2 x.toNat (by omega)]
      constructor
      . intro (.intro k hk)
        have hxk : x = (2 : Int) ^ k := by
          have : (x.toNat : Int) = x := by omega
          rw [<- this, hk]; simp
        exact (.intro k (.intro (pow2_le_max_fixnum_exp k (by omega)) hxk))
      . intro (.intro k (.intro _ hxk))
        refine (.intro k ?_)
        have : (x.toNat : Int) = ((2 : Nat) ^ k : Int) := by
          have h1 : (x.toNat : Int) = x := by omega
          rw [h1, hxk]; simp
        exact_mod_cast this
    . simp only [hpos, hle, reduceDIte, Bool.false_eq_true, false_iff]
      intro (.intro k (.intro hk hxe)); subst hxe
      have hb := pow2_le_59_bound k hk
      omega
  . simp only [hpos, reduceDIte, Bool.false_eq_true, false_iff]
    intro (.intro k (.intro hk hxe)); subst hxe
    have hb := pow2_le_59_bound k hk
    omega

/-- Exact specification of `load-align-ok?`: enforces unconditional 4 KiB page congruence
    `p_vaddr % 4096 = p_offset % 4096` even when `p_align = 0` or `p_align = 1`, and for
    `p_align > 1` requires `p_align` to be a power of 2 in `[4096, 2^30]` with
    `p_vaddr % p_align = p_offset % p_align`. -/
theorem elf64_load_align_ok_spec (p_vaddr p_offset p_align : Int) :
    elf_checked_load_align_ok_p_typed p_vaddr p_offset p_align = true <->
      Int.fmod p_vaddr 4096 = Int.fmod p_offset 4096 /\ (p_align = 0 \/ p_align = 1 \/
        (4096 <= p_align /\ p_align <= 1073741824 /\ (exists k : Nat, k <= 59 /\ p_align = (2 : Int) ^ k) /\
         Int.fmod p_vaddr p_align = Int.fmod p_offset p_align)) := by
  unfold elf_checked_load_align_ok_p_typed
  by_cases h4k : Int.fmod p_vaddr 4096 = Int.fmod p_offset 4096
  . simp only [h4k, decide_true, Bool.not_true, Bool.false_eq_true, reduceDIte, true_and]
    by_cases h01 : p_align = 0 \/ p_align = 1
    . have hb : ((decide (p_align = 0)) || (decide (p_align = 1))) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; exact h01
      simp only [hb, reduceDIte, true_iff]
      rcases h01 with rfl | rfl
      . exact Or.inl rfl
      . exact Or.inr (Or.inl rfl)
    . have hb : ((decide (p_align = 0)) || (decide (p_align = 1))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hb, Bool.false_eq_true, reduceDIte]
      have hnot01 : Not (p_align = 0) /\ Not (p_align = 1) := by omega
      by_cases hlo : p_align < 4096
      . simp only [hlo, reduceDIte, Bool.false_eq_true, false_iff]; omega
      . by_cases hhi : p_align > 1073741824
        . simp only [hlo, hhi, reduceDIte, Bool.false_eq_true, false_iff]; omega
        . simp only [hlo, hhi, reduceDIte]
          by_cases hp2 : elf_checked_elf64_pow2_p_typed p_align = true
          . simp only [hp2, Bool.not_true, Bool.false_eq_true, reduceDIte, decide_eq_true_eq]
            have hex := (elf64_pow2_iff_exact_pow2 p_align).mp hp2
            constructor
            . intro hmod; exact Or.inr (Or.inr (.intro (by omega) (.intro (by omega) (.intro hex hmod))))
            . intro h; rcases h with h | h | h
              . omega
              . omega
              . exact h.2.2.2
          . have hp2f : elf_checked_elf64_pow2_p_typed p_align = false := by
              cases h : elf_checked_elf64_pow2_p_typed p_align
              . rfl
              . contradiction
            simp only [hp2f, Bool.not_false, reduceDIte, Bool.false_eq_true, false_iff]
            intro h; rcases h with h | h | h
            . omega
            . omega
            . exact hp2 ((elf64_pow2_iff_exact_pow2 p_align).mpr h.2.2.1)
  . simp only [h4k, decide_false, Bool.not_false, reduceDIte, Bool.false_eq_true, false_iff]
    intro (.intro h _); exact h

/-- Universal W^X, `PT_GNU_STACK`, and `PT_GNU_RELRO` security specification:
    - `wx-forbidden?` holds iff `FLAG-ALLOW-WX` (bit 0) is clear and both `PF_W` (bit 1) and `PF_X` (bit 0) are set;
    - `PT_LOAD` with `p_flags not in [0..7]` or `wx-forbidden?` (W+X while `FLAG-ALLOW-WX` is clear) is never
      accepted (`validate-pt-load != 0`; an earlier bounds check may return `-6` before the `-7` permission check);
    - `PT_GNU_STACK` with no prior stack header (`seg_flags` bit 2 clear) and either `p_flags not in [0..7]` or
      `PF_X` set while `FLAG-ALLOW-WX` is clear is rejected with `-7`;
    - `PT_GNU_RELRO` with `p_flags not in [0..7]` or `wx-forbidden?` is rejected with `-7`. -/
theorem elf64_wx_forbidden_and_gnu_relro_spec : (forall p_flags flags : Int,
      elf_checked_wx_forbidden_p_typed p_flags flags = true <-> elf_checked_bit_set_p_typed flags 1 = false /\
        elf_checked_bit_set_p_typed p_flags 2 = true /\ elf_checked_bit_set_p_typed p_flags 1 = true) /\
    (forall (n flags p_flags p_offset p_vaddr p_filesz p_memsz p_align va_end load_cnt max_va pep ppf : Int),
      (p_flags < 0 \/ p_flags > 7 \/ elf_checked_wx_forbidden_p_typed p_flags flags = true) ->
      Ne (elf_checked_validate_pt_load_typed n flags p_flags p_offset p_vaddr p_filesz p_memsz
        p_align va_end load_cnt max_va pep ppf) 0) /\
    (forall (buf : List Int) (pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align
        : Int),
      elf_checked_bit_set_p_typed seg_flags 2 = false -> (p_flags < 0 \/ p_flags > 7 \/
        (elf_checked_bit_set_p_typed flags 1 = false /\ elf_checked_bit_set_p_typed p_flags 1 = true)) ->
      elf_checked_validate_other_phdr_typed buf pos n flags e_phoff e_phnum load_cnt seg_flags
        1685382481 p_flags p_offset p_filesz p_memsz p_align = -7) /\
    (forall (buf : List Int) (pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align
        : Int),
      (p_flags < 0 \/ p_flags > 7 \/ elf_checked_wx_forbidden_p_typed p_flags flags = true) ->
      elf_checked_validate_other_phdr_typed buf pos n flags e_phoff e_phnum load_cnt seg_flags
        1685382482 p_flags p_offset p_filesz p_memsz p_align = -7) := by
  refine (.intro ?_ (.intro ?_ (.intro ?_ ?_)))
  . intro p_flags flags
    unfold elf_checked_wx_forbidden_p_typed
    cases hf : elf_checked_bit_set_p_typed flags 1 <;>
    cases hw : elf_checked_bit_set_p_typed p_flags 2 <;>
    cases hx : elf_checked_bit_set_p_typed p_flags 1 <;>
    simp
  . intro n flags p_flags p_offset p_vaddr p_filesz p_memsz p_align va_end load_cnt max_va pep ppf hbad
    unfold elf_checked_validate_pt_load_typed
    simp only [dite_or3 _ _ _ hbad, reduceDIte]
    cases (if _h : p_filesz > p_memsz then true else
           if _h : p_memsz = 0 then true else
           if _h : p_offset > n then true else
           if _h : p_filesz > n - p_offset then true else
           if _h : elf_checked_bit_set_p_typed flags 4 = true then
             decide (va_end > elf_checked_user_va_limit_typed)
           else false) <;>
      simp only [Bool.false_eq_true, reduceDIte] <;> omega
  . intro buf pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align hndup hbad
    unfold elf_checked_validate_other_phdr_typed
    simp only [show Not ((1685382481 : Int) = 3) by omega,
               show Not ((1685382481 : Int) = 7) by omega,
               show Not ((1685382481 : Int) = 6) by omega,
               show Not ((1685382481 : Int) = 2) by omega,
               reduceDIte, hndup, Bool.false_eq_true]
    simp only [dite_or3_and _ _ _ _ hbad, reduceDIte]
  . intro buf pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align hbad
    unfold elf_checked_validate_other_phdr_typed
    simp only [show Not ((1685382482 : Int) = 3) by omega,
               show Not ((1685382482 : Int) = 7) by omega,
               show Not ((1685382482 : Int) = 6) by omega,
               show Not ((1685382482 : Int) = 2) by omega,
               show Not ((1685382482 : Int) = 1685382481) by omega,
               reduceDIte]
    simp only [dite_or3 _ _ _ hbad, reduceDIte]

/-! ## Section 3: Pass 2 - Universal Structural Security Invariants -/

/-- Page-level W^X conflict is impossible: if a `PT_LOAD` segment (`load_cnt > 0`) shares
    a 4 KiB virtual page (`p_vaddr / 4096 = prev_end_page`) with the previous `PT_LOAD`
    segment and their combined permissions (`prev_p_flags | p_flags`) are W+X forbidden
    (`FLAG-ALLOW-WX` clear), `validate-pt-load` never accepts (`!= 0`), and returns exact `-7`
    when earlier bounds/flags/align/ordering checks pass. -/
theorem elf64_page_wx_conflict_impossible (n flags p_flags p_offset p_vaddr p_filesz p_memsz p_align va_end
     load_cnt max_va prev_end_page prev_p_flags : Int) (hcnt : load_cnt > 0)
    (hpage : Int.fdiv p_vaddr 4096 = prev_end_page) (hwx : elf_checked_wx_forbidden_p_typed
             (elf_checked_or_flags_typed prev_p_flags p_flags) flags = true) :
    Ne (elf_checked_validate_pt_load_typed n flags p_flags p_offset p_vaddr p_filesz p_memsz
      p_align va_end load_cnt max_va prev_end_page prev_p_flags) 0 /\
    (p_filesz <= p_memsz -> Ne p_memsz 0 -> p_offset <= n -> p_filesz <= n - p_offset ->
     (elf_checked_bit_set_p_typed flags 4 = true -> va_end <= elf_checked_user_va_limit_typed) ->
     0 <= p_flags -> p_flags <= 7 -> elf_checked_wx_forbidden_p_typed p_flags flags = false ->
     elf_checked_load_align_ok_p_typed p_vaddr p_offset p_align = true -> max_va <= p_vaddr ->
     elf_checked_validate_pt_load_typed n flags p_flags p_offset p_vaddr p_filesz p_memsz
       p_align va_end load_cnt max_va prev_end_page prev_p_flags = -7) := by
  constructor
  . unfold elf_checked_validate_pt_load_typed
    simp only [hcnt, hpage, hwx, reduceDIte]
    cases (if _h : p_filesz > p_memsz then true else
           if _h : p_memsz = 0 then true else
           if _h : p_offset > n then true else
           if _h : p_filesz > n - p_offset then true else
           if _h : elf_checked_bit_set_p_typed flags 4 = true then
             decide (va_end > elf_checked_user_va_limit_typed)
           else false) <;> simp only [Bool.false_eq_true, reduceDIte]
    . cases (if _h : p_flags < 0 then true else
             if _h : p_flags > 7 then true else
             elf_checked_wx_forbidden_p_typed p_flags flags) <;> simp only [Bool.false_eq_true, reduceDIte]
      . cases elf_checked_load_align_ok_p_typed p_vaddr p_offset p_align <;> simp only [Bool.not_true, Bool.not_false,
          Bool.false_eq_true, reduceDIte]
        . omega
        . cases decide (p_vaddr < max_va) <;> simp only [Bool.and_true, Bool.and_false, Bool.false_eq_true,
            decide_true, reduceDIte] <;> omega
      . omega
    . omega
  . intro hfm hmz hon hfn huva hpf0 hpf7 hwx0 halign hord
    unfold elf_checked_validate_pt_load_typed
    have h6 : (if _h : p_filesz > p_memsz then true else
               if _h : p_memsz = 0 then true else
               if _h : p_offset > n then true else
               if _h : p_filesz > n - p_offset then true else
               if _h : elf_checked_bit_set_p_typed flags 4 = true then
                 decide (va_end > elf_checked_user_va_limit_typed)
               else false) = false := by
      simp only [show Not (p_filesz > p_memsz) by omega,
                 show Not (p_memsz = 0) by omega,
                 show Not (p_offset > n) by omega,
                 show Not (p_filesz > n - p_offset) by omega, reduceDIte]
      by_cases hb4 : elf_checked_bit_set_p_typed flags 4 = true
      . have hle := huva hb4
        simp only [hb4, reduceDIte, decide_eq_false_iff_not]; omega
      . simp only [hb4, Bool.false_eq_true, reduceDIte]
    have h7 : (if _h : p_flags < 0 then true else
               if _h : p_flags > 7 then true else
               elf_checked_wx_forbidden_p_typed p_flags flags) = false := by
      simp only [show Not (p_flags < 0) by omega, show Not (p_flags > 7) by omega, hwx0, reduceDIte]
    simp only [h6, h7, halign, show Not (p_vaddr < max_va) by omega, hcnt, hpage, hwx,
               decide_false, Bool.and_false, Bool.not_true, Bool.false_eq_true, reduceDIte]

/-- `finish-phdrs` rejects missing `PT_GNU_STACK` (`seg_flags` bit 2 clear) with `-7`
    whenever `FLAG-ALLOW-WX` is clear and either `e_type = ET_DYN (3)` or
    `FLAG-REQUIRE-GNU-STACK (16)` is set. -/
theorem elf64_et_dyn_and_flag_require_gnu_stack (e_type flags e_entry load_cnt min_va max_va seg_flags : Int)
    (entry_ok phdr_mapped : Bool) (interp_off interp_len : Int) (m : List Int) (hlen : aI64VecLenTyped m >= 14)
    (hphmap : elf_checked_bit_set_p_typed seg_flags 32 = true -> phdr_mapped = true)
    (hload : Ne e_type 1 -> Ne load_cnt 0) (hentry : e_entry > 0 -> entry_ok = true)
    (hnowx : elf_checked_bit_set_p_typed flags 1 = false)
    (hreq : e_type = 3 \/ elf_checked_bit_set_p_typed flags 16 = true)
    (hnostk : elf_checked_bit_set_p_typed seg_flags 2 = false) :
    elf_checked_finish_phdrs_typed e_type flags e_entry load_cnt min_va max_va seg_flags
      entry_ok phdr_mapped interp_off interp_len m = elf_checked_meta_fail_typed m (-7) /\
    elf_checked_elf64_meta_rc_typed
      (elf_checked_finish_phdrs_typed e_type flags e_entry load_cnt min_va max_va seg_flags
        entry_ok phdr_mapped interp_off interp_len m) = -7 := by
  have h12 : ((elf_checked_bit_set_p_typed seg_flags 32) && (!phdr_mapped)) = false := by
    cases hs : elf_checked_bit_set_p_typed seg_flags 32
    . rfl
    . have hp := hphmap hs; simp [hp]
  have h10a : ((!(decide (e_type = 1))) && (decide (load_cnt = 0))) = false := by
    by_cases h1 : e_type = 1
    . simp [h1]
    . have hl := hload h1; simp [h1, hl]
  have h10b : ((decide (e_entry > 0)) && (!entry_ok)) = false := by
    by_cases he : e_entry > 0
    . have hok := hentry he; simp [he, hok]
    . simp [he]
  have hreq' : (if _h : e_type = 3 then true else elf_checked_bit_set_p_typed flags 16) = true := by
    rcases hreq with rfl | h16
    . simp only [reduceDIte]
    . by_cases h3 : e_type = 3 <;> simp only [h3, h16, reduceDIte]
  have hres : elf_checked_finish_phdrs_typed e_type flags e_entry load_cnt min_va max_va seg_flags
      entry_ok phdr_mapped interp_off interp_len m = elf_checked_meta_fail_typed m (-7) := by
    unfold elf_checked_finish_phdrs_typed
    simp only [h12, h10a, h10b, hnowx, hreq', hnostk, Bool.not_false, Bool.false_eq_true, reduceDIte]
  refine (.intro hres ?_)
  rw [hres]
  exact (elf64_meta_fail_clears_all_slots m (-7) hlen).2.1

/-- Direct proof on the ACTUAL extracted `elf_checked_validate_pt_load_typed` and
    `elf_checked_scan_phdrs_loop_typed`:
    1. Accepting a `PT_LOAD` segment (`validate_pt_load_typed = 0`) implies nonzero `p_memsz` (`p_memsz != 0`),
       `p_filesz <= p_memsz`, `p_offset <= n`, `p_filesz <= n - p_offset`, `0 <= p_flags <= 7`,
       `load_align_ok? = true`, and `(load_cnt > 0 -> max_va <= p_vaddr)`.
    2. In `scan_phdrs_loop_typed` at a `PT_LOAD` step (`p_type = 1`, `i < e_phnum`, `rem > 0`) whose decoded
       `p_offset`, `p_vaddr`, `p_paddr`, `p_filesz`, `p_memsz`, `p_align`, and `va_end` are all nonnegative and
       which is accepted (`validate_pt_load_typed = 0`):
       - `va_end = p_vaddr + p_memsz` and `p_vaddr < va_end`;
       - when a previous load exists (`load_cnt > 0`): `max_va <= p_vaddr`, `max_va < va_end` (strict
         advancement), and `forall a, a < max_va -> not (p_vaddr <= a /\ a < va_end)`;
       - the loop takes exactly one step to `i + 1` with `load_cnt' = load_cnt + 1`, `max_va' = va_end`, and
         the updated `min_va`, page/permission accumulators, segment flags, entry, and PHDR-mapping state. -/
theorem elf64_scan_phdrs_pt_load_ascending_sound :
    (forall (n flags p_flags p_offset p_vaddr p_filesz p_memsz p_align va_end load_cnt max_va pep ppf : Int),
      elf_checked_validate_pt_load_typed n flags p_flags p_offset p_vaddr p_filesz p_memsz
        p_align va_end load_cnt max_va pep ppf = 0 ->
      p_filesz <= p_memsz /\ Ne p_memsz 0 /\ p_offset <= n /\ p_filesz <= n - p_offset /\
      0 <= p_flags /\ p_flags <= 7 /\ elf_checked_load_align_ok_p_typed p_vaddr p_offset p_align = true /\
      (load_cnt > 0 -> max_va <= p_vaddr)) /\ (forall (buf : List Int) (pos n : Int) (be : Bool)
       (flags e_type e_entry e_phoff e_phnum i load_cnt min_va max_va pep ppf seg_flags : Int)
       (entry_ok phdr_mapped : Bool) (phdr_va phdr_memsz interp_off interp_len : Int) (m : List Int)
       (rem : Int) (hrem : rem >= 0) (_hilt : i < e_phnum) (hrempos : rem > 0),
      let off := (pos + e_phoff) + i * 56
      let p_type := elf_checked_read_u32_typed buf off be
      let p_flags := elf_checked_read_u32_typed buf (off + 4) be
      let p_offset := elf_checked_read_u64_at_typed buf (off + 8) be
      let p_vaddr := elf_checked_read_u64_at_typed buf (off + 16) be
      let p_paddr := elf_checked_read_u64_at_typed buf (off + 24) be
      let p_filesz := elf_checked_read_u64_at_typed buf (off + 32) be
      let p_memsz := elf_checked_read_u64_at_typed buf (off + 40) be
      let p_align := elf_checked_read_u64_at_typed buf (off + 48) be
      let va_end := if _h : ((decide (p_vaddr < 0)) || (decide (p_memsz < 0))) = true then -1
                    else elf_checked_add_bounded_typed p_vaddr p_memsz
      p_type = 1 ->
      (p_offset >= 0 /\ p_vaddr >= 0 /\ p_paddr >= 0 /\ p_filesz >= 0 /\ p_memsz >= 0 /\ p_align >= 0 /\ va_end >= 0 ->
       elf_checked_validate_pt_load_typed n flags p_flags p_offset p_vaddr p_filesz p_memsz
         p_align va_end load_cnt max_va pep ppf = 0 -> va_end = p_vaddr + p_memsz /\ p_vaddr < va_end /\
       (load_cnt > 0 -> max_va <= p_vaddr /\ max_va < va_end /\
         (forall a : Int, a < max_va -> Not (p_vaddr <= a /\ a < va_end))) /\
       elf_checked_scan_phdrs_loop_typed buf pos n be flags e_type e_entry e_phoff e_phnum
         i load_cnt min_va max_va pep ppf seg_flags entry_ok phdr_mapped phdr_va phdr_memsz
         interp_off interp_len m rem hrem =
       elf_checked_scan_phdrs_loop_typed buf pos n be flags e_type e_entry e_phoff e_phnum
         (i + 1) (load_cnt + 1) (if load_cnt = 0 then p_vaddr else min_va) va_end (Int.fdiv (va_end - 1) 4096)
         (if (decide (load_cnt > 0) && decide (Int.fdiv (va_end - 1) 4096 = pep)) = true
          then elf_checked_or_flags_typed ppf p_flags else p_flags)
         (if elf_checked_phdr_seg_flag_bit_typed 1 p_flags > 0
          then elf_checked_set_bit_typed seg_flags (elf_checked_phdr_seg_flag_bit_typed 1 p_flags) else seg_flags)
         (if entry_ok = true then true else if elf_checked_bit_set_p_typed p_flags 1 = true then
            if e_entry > 0 then if p_vaddr <= e_entry then decide (e_entry < va_end) else false else false else false)
         (if phdr_mapped = true then true else if elf_checked_bit_set_p_typed seg_flags 32 = true then
            elf_checked_phdr_covered_by_load_p_typed p_offset p_vaddr p_filesz p_memsz
              e_phoff phdr_va (e_phnum * 56) phdr_memsz else false) phdr_va phdr_memsz
         interp_off interp_len m (rem - 1) (by omega))) := by
  refine (fun hload_ok => .intro hload_ok ?_) ?_
  . intro n flags p_flags p_offset p_vaddr p_filesz p_memsz p_align va_end load_cnt max_va pep ppf hok
    unfold elf_checked_validate_pt_load_typed at hok
    have hfm : p_filesz <= p_memsz := by
      by_cases hc : p_filesz > p_memsz
      . simp only [hc, reduceDIte] at hok; omega
      . omega
    simp only [show Not (p_filesz > p_memsz) by omega, reduceDIte] at hok
    have hmz : Ne p_memsz 0 := by
      by_cases hc : p_memsz = 0
      . simp only [hc, reduceDIte] at hok; omega
      . exact hc
    simp only [hmz, reduceDIte] at hok
    have hon : p_offset <= n := by
      by_cases hc : p_offset > n
      . simp only [hc, reduceDIte] at hok; omega
      . omega
    simp only [show Not (p_offset > n) by omega, reduceDIte] at hok
    have hfn : p_filesz <= n - p_offset := by
      by_cases hc : p_filesz > n - p_offset
      . simp only [hc, reduceDIte] at hok; omega
      . omega
    simp only [show Not (p_filesz > n - p_offset) by omega, reduceDIte] at hok
    have huva : (if _h : elf_checked_bit_set_p_typed flags 4 = true then
                   decide (va_end > elf_checked_user_va_limit_typed) else false) = false := by
      cases hc : (if _h : elf_checked_bit_set_p_typed flags 4 = true then
                    decide (va_end > elf_checked_user_va_limit_typed) else false)
      . rfl
      . simp only [hc, reduceDIte] at hok; omega
    simp only [huva, Bool.false_eq_true, reduceDIte] at hok
    have hpf0 : 0 <= p_flags := by
      by_cases hc : p_flags < 0
      . simp only [hc, reduceDIte] at hok; omega
      . omega
    simp only [show Not (p_flags < 0) by omega, reduceDIte] at hok
    have hpf7 : p_flags <= 7 := by
      by_cases hc : p_flags > 7
      . simp only [hc, reduceDIte] at hok; omega
      . omega
    simp only [show Not (p_flags > 7) by omega, reduceDIte] at hok
    have hwx : elf_checked_wx_forbidden_p_typed p_flags flags = false := by
      cases hc : elf_checked_wx_forbidden_p_typed p_flags flags
      . rfl
      . simp only [hc, reduceDIte] at hok; omega
    simp only [hwx, Bool.false_eq_true, reduceDIte] at hok
    have hal : elf_checked_load_align_ok_p_typed p_vaddr p_offset p_align = true := by
      cases hc : elf_checked_load_align_ok_p_typed p_vaddr p_offset p_align
      . simp only [hc, Bool.not_false, reduceDIte] at hok; omega
      . rfl
    simp only [hal, Bool.not_true, Bool.false_eq_true, reduceDIte] at hok
    have hord : load_cnt > 0 -> max_va <= p_vaddr := by
      intro hlc
      by_cases hc : p_vaddr < max_va
      . simp only [hlc, hc, decide_true, Bool.and_true, reduceDIte] at hok; omega
      . omega
    exact (.intro hfm (.intro hmz (.intro hon (.intro hfn (.intro hpf0 (.intro hpf7 (.intro hal hord)))))))
  . intro buf pos n be flags e_type e_entry e_phoff e_phnum i load_cnt min_va max_va pep ppf seg_flags
        entry_ok phdr_mapped phdr_va phdr_memsz interp_off interp_len m rem hrem hilt hrempos
        off p_type p_flags p_offset p_vaddr p_paddr p_filesz p_memsz p_align va_end hpt1
        (.intro ho0 (.intro hv0 (.intro hp0 (.intro hf0 (.intro hm0 (.intro ha0 hve0)))))) hval0
    have hinv := hload_ok n flags p_flags p_offset p_vaddr p_filesz p_memsz p_align va_end
                   load_cnt max_va pep ppf hval0
    have hva_eq : va_end = p_vaddr + p_memsz := by
      have hnb : ((decide (p_vaddr < 0)) || (decide (p_memsz < 0))) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      have hve' : va_end = elf_checked_add_bounded_typed p_vaddr p_memsz := by
        dsimp only [va_end]; simp only [hnb, Bool.false_eq_true, reduceDIte]
      rw [hve'] at hve0 |-
      unfold elf_checked_add_bounded_typed at hve0 |-
      simp only [show Not (p_vaddr < 0) by omega, show Not (p_memsz < 0) by omega, reduceDIte] at hve0 |-
      by_cases hov : p_vaddr > elf_checked_max_fixnum_typed - p_memsz
      . simp only [hov, decide_true, reduceDIte] at hve0; omega
      . simp only [hov, decide_false, Bool.false_eq_true, reduceDIte]
    have hvlt : p_vaddr < va_end := by omega
    have hdisj : load_cnt > 0 -> max_va <= p_vaddr /\ max_va < va_end /\
        (forall a : Int, a < max_va -> Not (p_vaddr <= a /\ a < va_end)) := by
      intro hlc
      have hle := hinv.2.2.2.2.2.2.2 hlc
      exact (.intro hle (.intro (by omega) (by intro a ha; omega)))
    refine (.intro hva_eq (.intro hvlt (.intro hdisj ?_)))
    rw [elf_checked_scan_phdrs_loop_typed]
    have hni : Not (i >= e_phnum) := by omega
    have hnr : Not (rem <= 0) := by omega
    have hnonneg : (((((((decide (p_offset < 0)) || (decide (p_vaddr < 0))) || (decide (p_paddr < 0))) ||
                       (decide (p_filesz < 0))) || (decide (p_memsz < 0))) || (decide (p_align < 0))) ||
                     (decide (va_end < 0))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    dsimp only [off, p_type, p_flags, p_offset, p_vaddr, p_paddr, p_filesz, p_memsz, p_align,
        va_end] at hpt1 hnonneg hval0 |-
    simp only [hni, hnr, hnonneg, hpt1, hval0, show Not ((0 : Int) < 0) by omega,
               show Not ((1 : Int) = 6) by omega, show Not ((1 : Int) = 3) by omega,
               Bool.false_eq_true, Bool.true_and, decide_true, reduceDIte]
    congr 1 <;> first | rfl | (by_cases hc : load_cnt = 0 <;> simp [hc]) | (cases entry_ok <;> rfl) | (cases
        phdr_mapped <;> rfl)

/-- Universal non-`PT_LOAD` PHDR security specification (`validate-other-phdr`):
    - `PT_INTERP` (3): duplicate, after `PT_LOAD`, `filesz < 2`, `filesz > 4096` -> `-11`;
      non-leading `'/'` or missing trailing NUL -> `validate-interp-str? = false`;
      `..` path traversal transitions (`'.'` -> `1`, `'..'` -> `2`, `'/'` after `'..'` -> `-1`);
    - `PT_TLS` (7): duplicate, `filesz > memsz`, or non-pow2 `p_align > 1` -> `-12`;
    - `PT_PHDR` (6): duplicate, after `PT_LOAD`, `p_offset != e_phoff`, `p_filesz != e_phnum * 56`, or oversized
      `p_memsz > e_phnum * 56` -> `-12`;
    - `PT_DYNAMIC` (2): duplicate -> `-12`;
    - `PT_GNU_STACK` (1685382481): duplicate -> `-12`. -/
theorem elf64_validate_other_phdr_security :
    (forall (buf : List Int) (pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align
        : Int),
      (elf_checked_bit_set_p_typed seg_flags 64 = true \/ load_cnt > 0 \/ p_filesz < 2 \/ p_filesz > 4096) ->
      elf_checked_validate_other_phdr_typed buf pos n flags e_phoff e_phnum load_cnt seg_flags
        3 p_flags p_offset p_filesz p_memsz p_align = -11) /\ (forall (buf : List Int) (start filesz : Int),
      (filesz < 2 \/ filesz > 4096 \/ Ne (elf_checked_get_u8_typed buf start) 47 \/
       Ne (elf_checked_get_u8_typed buf (start + (filesz - 1))) 0) ->
      elf_checked_validate_interp_str_p_typed buf start filesz = false) /\
    (elf_checked_interp_next_state_typed 46 0 = 1 /\ elf_checked_interp_next_state_typed 46 1 = 2 /\
     elf_checked_interp_next_state_typed 47 2 = -1) /\
    (forall (buf : List Int) (pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align
        : Int),
      (elf_checked_bit_set_p_typed seg_flags 16 = true \/ p_filesz > p_memsz \/
       (p_align > 1 /\ elf_checked_elf64_pow2_p_typed p_align = false)) ->
      elf_checked_validate_other_phdr_typed buf pos n flags e_phoff e_phnum load_cnt seg_flags
        7 p_flags p_offset p_filesz p_memsz p_align = -12) /\
    (forall (buf : List Int) (pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align
        : Int),
      (elf_checked_bit_set_p_typed seg_flags 32 = true \/ load_cnt > 0 \/
       Ne p_offset e_phoff \/ Ne p_filesz (e_phnum * 56) \/ p_memsz > e_phnum * 56) ->
      elf_checked_validate_other_phdr_typed buf pos n flags e_phoff e_phnum load_cnt seg_flags
        6 p_flags p_offset p_filesz p_memsz p_align = -12) /\
    (forall (buf : List Int) (pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align
        : Int),
      elf_checked_bit_set_p_typed seg_flags 8 = true ->
      elf_checked_validate_other_phdr_typed buf pos n flags e_phoff e_phnum load_cnt seg_flags
        2 p_flags p_offset p_filesz p_memsz p_align = -12) /\
    (forall (buf : List Int) (pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align
        : Int),
      elf_checked_bit_set_p_typed seg_flags 2 = true ->
      elf_checked_validate_other_phdr_typed buf pos n flags e_phoff e_phnum load_cnt seg_flags
        1685382481 p_flags p_offset p_filesz p_memsz p_align = -12) := by
  refine (.intro ?_ (.intro ?_ (.intro ?_ (.intro ?_ (.intro ?_ (.intro ?_ ?_))))))
  . intro buf pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align hbad
    unfold elf_checked_validate_other_phdr_typed
    have hc : ((((elf_checked_bit_set_p_typed seg_flags 64) || (decide (load_cnt > 0))) ||
                (decide (p_filesz < 2))) || (decide (p_filesz > 4096))) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      rcases hbad with h | h | h | h
      . exact Or.inl (Or.inl (Or.inl h))
      . exact Or.inl (Or.inl (Or.inr h))
      . exact Or.inl (Or.inr h)
      . exact Or.inr h
    simp only [hc, reduceDIte]
  . intro buf start filesz hbad
    unfold elf_checked_validate_interp_str_p_typed
    rcases hbad with h1 | h2 | h3 | h4
    . simp only [h1, reduceDIte]
    . by_cases h1 : filesz < 2 <;> simp only [h1, h2, reduceDIte]
    . by_cases h1 : filesz < 2 <;> by_cases h2 : filesz > 4096 <;>
      simp only [h1, h2, h3, decide_false, Bool.not_false, reduceDIte]
    . by_cases h1 : filesz < 2 <;> by_cases h2 : filesz > 4096 <;>
      by_cases h3 : elf_checked_get_u8_typed buf start = 47 <;>
      simp only [h1, h2, h3, h4, decide_true, decide_false, Bool.not_true, Bool.not_false,
                 Bool.false_eq_true, reduceDIte]
  . decide
  . intro buf pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align hbad
    unfold elf_checked_validate_other_phdr_typed
    simp only [show Not ((7 : Int) = 3) by omega, reduceDIte]
    have hc : (if _h : elf_checked_bit_set_p_typed seg_flags 16 = true then true else
               if _h : p_filesz > p_memsz then true else
               if _h : p_align > 1 then !elf_checked_elf64_pow2_p_typed p_align else false) = true := by
      rcases hbad with h1 | h2 | h34
      . simp only [h1, reduceDIte]
      . by_cases h1 : elf_checked_bit_set_p_typed seg_flags 16 = true <;>
        simp only [h1, h2, Bool.false_eq_true, reduceDIte]
      . by_cases h1 : elf_checked_bit_set_p_typed seg_flags 16 = true <;>
        by_cases h2 : p_filesz > p_memsz <;>
        simp only [h1, h2, h34.1, h34.2, Bool.not_false, Bool.false_eq_true, reduceDIte]
    simp only [hc, reduceDIte]
  . intro buf pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align hbad
    unfold elf_checked_validate_other_phdr_typed
    simp only [show Not ((6 : Int) = 3) by omega, show Not ((6 : Int) = 7) by omega, reduceDIte]
    by_cases hc : ((((elf_checked_bit_set_p_typed seg_flags 32) || (decide (load_cnt > 0))) ||
                    (!decide (p_offset = e_phoff))) || (!decide (p_filesz = e_phnum * 56))) = true
    . simp only [hc, reduceDIte]
    . simp only [Bool.not_eq_true, Bool.or_eq_false_iff, Bool.not_eq_false',
                 decide_eq_false_iff_not, decide_eq_true_eq] at hc
      have hgt : p_memsz > e_phnum * 56 := by
        rcases hbad with h | h | h | h | h
        . exact False.elim (by rw [hc.1.1.1] at h; cases h)
        . exact False.elim (hc.1.1.2 h)
        . exact False.elim (h hc.1.2)
        . exact False.elim (h hc.2)
        . exact h
      have h1 : ((((elf_checked_bit_set_p_typed seg_flags 32) || (decide (load_cnt > 0))) ||
                  (!decide (p_offset = e_phoff))) || (!decide (p_filesz = e_phnum * 56))) = false := by
        simp only [Bool.or_eq_false_iff, Bool.not_eq_false', decide_eq_false_iff_not, decide_eq_true_eq]
        exact hc
      simp only [h1, Bool.false_eq_true, reduceDIte,
                 show Not (p_filesz > p_memsz) by omega,
                 show Not (p_memsz = e_phnum * 56) by omega,
                 decide_false, Bool.not_false]
  . intro buf pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align hdup
    unfold elf_checked_validate_other_phdr_typed
    simp only [show Not ((2 : Int) = 3) by omega, show Not ((2 : Int) = 7) by omega,
               show Not ((2 : Int) = 6) by omega, hdup, reduceDIte]
  . intro buf pos n flags e_phoff e_phnum load_cnt seg_flags p_flags p_offset p_filesz p_memsz p_align hdup
    unfold elf_checked_validate_other_phdr_typed
    simp only [show Not ((1685382481 : Int) = 3) by omega, show Not ((1685382481 : Int) = 7) by omega,
               show Not ((1685382481 : Int) = 6) by omega, show Not ((1685382481 : Int) = 2) by omega,
               hdup, reduceDIte]

/-- Universal SHDR security specification directly on `elf_checked_scan_shdrs_loop_typed`:
    at any active section `i < e_shnum` (`rem > 0`), rejects with exact `-13` if any 64-bit
    field overflows 61-bit fixnum (`< 0`), `shdr[0]` (`SHT_NULL`) has any non-zero
    `sh_type`/`sh_flags`/`sh_offset`/`sh_size`, any non-`SHT_NOBITS` section is OOB, or
    `sh_addralign > 1` is not a power of 2 or does not divide `sh_addr`. -/
theorem elf64_shdr_security (buf : List Int) (pos n : Int) (be : Bool) (e_shoff e_shnum i rem : Int) (hrem : rem >= 0)
    (hilt : i < e_shnum) (hrempos : rem > 0) :
    let off := (pos + e_shoff) + i * 64
    let sh_type := elf_checked_read_u32_typed buf (off + 4) be
    let sh_flags := elf_checked_read_u64_at_typed buf (off + 8) be
    let sh_addr := elf_checked_read_u64_at_typed buf (off + 16) be
    let sh_offset := elf_checked_read_u64_at_typed buf (off + 24) be
    let sh_size := elf_checked_read_u64_at_typed buf (off + 32) be
    let sh_align := elf_checked_read_u64_at_typed buf (off + 48) be
    let sh_entsz := elf_checked_read_u64_at_typed buf (off + 56) be
    ((sh_flags < 0 \/ sh_addr < 0 \/ sh_offset < 0 \/ sh_size < 0 \/ sh_align < 0 \/ sh_entsz < 0) \/
     (i = 0 /\ (Ne sh_type 0 \/ Ne sh_flags 0 \/ Ne sh_offset 0 \/ Ne sh_size 0)) \/
     (Ne sh_type 8 /\ (sh_offset > n \/ sh_size > n - sh_offset)) \/
     (sh_align > 1 /\ (elf_checked_elf64_pow2_p_typed sh_align = false \/ Ne (Int.fmod sh_addr sh_align) 0))) ->
    elf_checked_scan_shdrs_loop_typed buf pos n be e_shoff e_shnum i rem hrem = -13 := by
  intro off sh_type sh_flags sh_addr sh_offset sh_size sh_align sh_entsz hbad
  rw [elf_checked_scan_shdrs_loop_typed]
  simp only [show Not (i >= e_shnum) by omega, show Not (rem <= 0) by omega, reduceDIte]
  dsimp only [off, sh_type, sh_flags, sh_addr, sh_offset, sh_size, sh_align, sh_entsz] at hbad |-
  rcases hbad with h | h | h | h
  . rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
  . split; rfl
    rw [dite_eq_left (by simp only [Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq,
      decide_eq_false_iff_not]; omega)]
  . split; rfl; split; rfl
    rw [dite_eq_left (by simp only [Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq,
      decide_eq_false_iff_not]; omega)]
  . split; rfl; split; rfl; split; rfl
    rw [dite_eq_left
        (by simp only [h.1, reduceDIte, Bool.or_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]; exact h.2)]

/-- All 3 checked ELF64 encoders (`ehdr`, `phdr`, `minimal-exec`) leave `dst` completely
    untouched (`= dst`) on any negative check result, and their checkers enforce
    `SHN_LORESERVE` (`>= 65280` -> `-4`) and `PT_GNU_STACK`/`PT_GNU_RELRO` W^X & `p_flags > 7` (`-7`). -/
theorem elf64_encoders_error_leave_dst_untouched :
    (forall (e_type e_machine e_entry e_phoff e_phnum e_shoff e_shnum e_shstrndx flags : Int)
       (dst : List Int) (dst_off : Int),
      elf_checked_elf64_encode_ehdr_check_typed e_type e_machine e_entry e_phoff e_phnum
        e_shoff e_shnum e_shstrndx flags (aU8VecLenTyped dst) dst_off < 0 ->
      elf_checked_elf64_encode_ehdr_into_typed e_type e_machine e_entry e_phoff e_phnum
        e_shoff e_shnum e_shstrndx flags dst dst_off = dst) /\
    (forall (p_type p_flags p_offset p_vaddr p_paddr p_filesz p_memsz p_align flags : Int)
       (dst : List Int) (dst_off : Int),
      elf_checked_elf64_encode_phdr_check_typed p_type p_flags p_offset p_vaddr p_paddr
        p_filesz p_memsz p_align flags (aU8VecLenTyped dst) dst_off < 0 ->
      elf_checked_elf64_encode_phdr_into_typed p_type p_flags p_offset p_vaddr p_paddr
        p_filesz p_memsz p_align flags dst dst_off = dst) /\
    (forall (e_machine base_vaddr : Int) (code : List Int) (code_pos code_len flags : Int)
       (dst : List Int) (dst_off : Int),
      elf_checked_elf64_encode_minimal_exec_check_typed e_machine base_vaddr code code_pos
        code_len flags (aU8VecLenTyped dst) dst_off < 0 ->
      elf_checked_elf64_encode_minimal_exec_into_typed e_machine base_vaddr code code_pos
        code_len flags dst dst_off = dst) /\
    (forall (e_type e_machine e_entry e_phoff e_phnum e_shoff e_shnum e_shstrndx flags dst_len dst_off : Int),
      elf_checked_elf64_flags_valid_p_typed flags = true -> elf_checked_check_span_typed dst_len dst_off 64 = true ->
      elf_checked_valid_e_type_p_typed e_type flags = true -> elf_checked_valid_e_machine_p_typed e_machine = true ->
      (e_shnum >= 65280 \/ e_shstrndx >= 65280) ->
      elf_checked_elf64_encode_ehdr_check_typed e_type e_machine e_entry e_phoff e_phnum
        e_shoff e_shnum e_shstrndx flags dst_len dst_off = -4) /\
    (forall (p_flags p_offset p_vaddr p_paddr p_filesz p_memsz p_align flags dst_len dst_off : Int),
      elf_checked_elf64_flags_valid_p_typed flags = true -> elf_checked_check_span_typed dst_len dst_off 56 = true ->
      0 <= p_flags -> p_flags <= 4294967295 -> 0 <= p_offset -> p_offset <= elf_checked_max_fixnum_typed ->
      0 <= p_vaddr -> p_vaddr <= elf_checked_max_fixnum_typed ->
      0 <= p_paddr -> p_paddr <= elf_checked_max_fixnum_typed ->
      0 <= p_filesz -> p_filesz <= elf_checked_max_fixnum_typed ->
      0 <= p_memsz -> p_memsz <= elf_checked_max_fixnum_typed ->
      0 <= p_align -> p_align <= elf_checked_max_fixnum_typed -> elf_checked_add_bounded_typed p_vaddr p_memsz >= 0 ->
      ((p_flags > 7 \/ (elf_checked_bit_set_p_typed flags 1 = false /\ elf_checked_bit_set_p_typed p_flags 1 = true)) ->
       elf_checked_elf64_encode_phdr_check_typed 1685382481 p_flags p_offset p_vaddr p_paddr
         p_filesz p_memsz p_align flags dst_len dst_off = -7) /\
      ((p_flags > 7 \/ elf_checked_wx_forbidden_p_typed p_flags flags = true) ->
       elf_checked_elf64_encode_phdr_check_typed 1685382482 p_flags p_offset p_vaddr p_paddr
         p_filesz p_memsz p_align flags dst_len dst_off = -7)) := by
  refine .intro ?_ (.intro ?_ (.intro ?_ (.intro ?_ ?_)))
  . intro e_type e_machine e_entry e_phoff e_phnum e_shoff e_shnum e_shstrndx flags dst dst_off hlt
    unfold elf_checked_elf64_encode_ehdr_into_typed; simp only [hlt, reduceDIte]
  . intro p_type p_flags p_offset p_vaddr p_paddr p_filesz p_memsz p_align flags dst dst_off hlt
    unfold elf_checked_elf64_encode_phdr_into_typed; simp only [hlt, reduceDIte]
  . intro e_machine base_vaddr code code_pos code_len flags dst dst_off hlt
    unfold elf_checked_elf64_encode_minimal_exec_into_typed; dsimp only; simp only [hlt, reduceDIte]
  . intro e_type e_machine e_entry e_phoff e_phnum e_shoff e_shnum e_shstrndx flags dst_len dst_off hfl hsp het hem hres
    unfold elf_checked_elf64_encode_ehdr_check_typed
    simp only [hfl, hsp, het, hem, Bool.not_true, Bool.false_eq_true, reduceDIte]
    rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq, Bool.and_eq_true]; omega)]
  . intro p_flags p_offset p_vaddr p_paddr p_filesz p_memsz p_align flags dst_len dst_off
      hfl hsp hpf0 hpfhi ho0 ho1 hv0 hv1 hp0 hp1 hf0 hf1 hm0 hm1 ha0 ha1 hadd
    constructor <;> intro hbad <;> unfold elf_checked_elf64_encode_phdr_check_typed <;>
      simp (disch := omega) only [dite_eq_left, dite_eq_right, hfl, hsp, Bool.not_true, Bool.false_eq_true,
        decide_eq_true_eq, reduceDIte]
    . rw [dite_eq_left]; rcases hbad with h | h
      . simp only [h, reduceDIte]
      . by_cases hgt : p_flags > 7 <;> simp only [hgt, h.1, h.2, Bool.not_false, reduceDIte]
    . rw [dite_eq_left]; rcases hbad with h | h
      . simp only [h, reduceDIte]
      . by_cases hgt : p_flags > 7 <;> simp only [hgt, h, reduceDIte]

/-! ## Section 4: Pass 3 - Public Concrete End-to-End Extracted Witnesses -/

private def zeroBuf (n : Nat) : List Int := List.replicate n 0

private def mkEhdrLE (e_type e_machine e_entry e_phoff e_shoff e_phnum e_shnum e_shstrndx : Nat) : List Int :=
  let phent : Nat := if e_phnum > 0 then 56 else 0
  let shent : Nat := if e_shnum > 0 then 64 else 0
  [ 127, 69, 76, 70, 2, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, Int.ofNat (e_type % 256), Int.ofNat ((e_type / 256) % 256),
    Int.ofNat (e_machine % 256), Int.ofNat ((e_machine / 256) % 256), 1, 0, 0, 0,
    Int.ofNat (e_entry % 256), Int.ofNat ((e_entry / 256) % 256),
    Int.ofNat ((e_entry / 65536) % 256), Int.ofNat ((e_entry / 16777216) % 256),
    Int.ofNat ((e_entry / 4294967296) % 256), Int.ofNat ((e_entry / 1099511627776) % 256),
    Int.ofNat ((e_entry / 281474976710656) % 256), Int.ofNat ((e_entry / 72057594037927936) % 256),
    Int.ofNat (e_phoff % 256), Int.ofNat ((e_phoff / 256) % 256),
    Int.ofNat ((e_phoff / 65536) % 256), Int.ofNat ((e_phoff / 16777216) % 256), 0, 0, 0, 0,
    Int.ofNat (e_shoff % 256), Int.ofNat ((e_shoff / 256) % 256),
    Int.ofNat ((e_shoff / 65536) % 256), Int.ofNat ((e_shoff / 16777216) % 256), 0, 0, 0, 0, 0, 0, 0, 0, 64, 0,
    Int.ofNat phent, 0, Int.ofNat (e_phnum % 256), Int.ofNat ((e_phnum / 256) % 256), Int.ofNat shent, 0,
    Int.ofNat (e_shnum % 256), Int.ofNat ((e_shnum / 256) % 256),
    Int.ofNat (e_shstrndx % 256), Int.ofNat ((e_shstrndx / 256) % 256) ]

private def mkPhdrLE (p_type p_flags p_offset p_vaddr p_paddr p_filesz p_memsz p_align : Nat) : List Int :=
  [ Int.ofNat (p_type % 256), Int.ofNat ((p_type / 256) % 256),
    Int.ofNat ((p_type / 65536) % 256), Int.ofNat ((p_type / 16777216) % 256),
    Int.ofNat (p_flags % 256), Int.ofNat ((p_flags / 256) % 256),
    Int.ofNat ((p_flags / 65536) % 256), Int.ofNat ((p_flags / 16777216) % 256),
    Int.ofNat (p_offset % 256), Int.ofNat ((p_offset / 256) % 256),
    Int.ofNat ((p_offset / 65536) % 256), Int.ofNat ((p_offset / 16777216) % 256), 0, 0, 0, 0,
    Int.ofNat (p_vaddr % 256), Int.ofNat ((p_vaddr / 256) % 256),
    Int.ofNat ((p_vaddr / 65536) % 256), Int.ofNat ((p_vaddr / 16777216) % 256),
    Int.ofNat ((p_vaddr / 4294967296) % 256), Int.ofNat ((p_vaddr / 1099511627776) % 256),
    Int.ofNat ((p_vaddr / 281474976710656) % 256), Int.ofNat ((p_vaddr / 72057594037927936) % 256),
    Int.ofNat (p_paddr % 256), Int.ofNat ((p_paddr / 256) % 256),
    Int.ofNat ((p_paddr / 65536) % 256), Int.ofNat ((p_paddr / 16777216) % 256),
    Int.ofNat ((p_paddr / 4294967296) % 256), Int.ofNat ((p_paddr / 1099511627776) % 256),
    Int.ofNat ((p_paddr / 281474976710656) % 256), Int.ofNat ((p_paddr / 72057594037927936) % 256),
    Int.ofNat (p_filesz % 256), Int.ofNat ((p_filesz / 256) % 256),
    Int.ofNat ((p_filesz / 65536) % 256), Int.ofNat ((p_filesz / 16777216) % 256), 0, 0, 0, 0,
    Int.ofNat (p_memsz % 256), Int.ofNat ((p_memsz / 256) % 256),
    Int.ofNat ((p_memsz / 65536) % 256), Int.ofNat ((p_memsz / 16777216) % 256), 0, 0, 0, 0,
    Int.ofNat (p_align % 256), Int.ofNat ((p_align / 256) % 256),
    Int.ofNat ((p_align / 65536) % 256), Int.ofNat ((p_align / 16777216) % 256), 0, 0, 0, 0 ]

private def mkShdrLE (sh_type sh_flags sh_addr sh_offset sh_size sh_align : Nat) : List Int := [ 0, 0, 0, 0,
    Int.ofNat (sh_type % 256), Int.ofNat ((sh_type / 256) % 256),
    Int.ofNat ((sh_type / 65536) % 256), Int.ofNat ((sh_type / 16777216) % 256),
    Int.ofNat (sh_flags % 256), Int.ofNat ((sh_flags / 256) % 256), 0, 0, 0, 0, 0, 0,
    Int.ofNat (sh_addr % 256), Int.ofNat ((sh_addr / 256) % 256),
    Int.ofNat ((sh_addr / 65536) % 256), Int.ofNat ((sh_addr / 16777216) % 256), 0, 0, 0, 0,
    Int.ofNat (sh_offset % 256), Int.ofNat ((sh_offset / 256) % 256),
    Int.ofNat ((sh_offset / 65536) % 256), Int.ofNat ((sh_offset / 16777216) % 256), 0, 0, 0, 0,
    Int.ofNat (sh_size % 256), Int.ofNat ((sh_size / 256) % 256),
    Int.ofNat ((sh_size / 65536) % 256), Int.ofNat ((sh_size / 16777216) % 256), 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    Int.ofNat (sh_align % 256), Int.ofNat ((sh_align / 256) % 256),
    Int.ofNat ((sh_align / 65536) % 256), Int.ofNat ((sh_align / 16777216) % 256), 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 ]

private def mkEhdrBE (e_type e_machine e_entry e_phoff e_shoff e_phnum e_shnum e_shstrndx : Nat) : List Int :=
  let phent : Nat := if e_phnum > 0 then 56 else 0
  let shent : Nat := if e_shnum > 0 then 64 else 0
  [ 127, 69, 76, 70, 2, 2, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, Int.ofNat ((e_type / 256) % 256), Int.ofNat (e_type % 256),
    Int.ofNat ((e_machine / 256) % 256), Int.ofNat (e_machine % 256), 0, 0, 0, 1,
    0, 0, 0, 0, Int.ofNat ((e_entry / 16777216) % 256), Int.ofNat ((e_entry / 65536) % 256),
    Int.ofNat ((e_entry / 256) % 256), Int.ofNat (e_entry % 256),
    0, 0, 0, 0, Int.ofNat ((e_phoff / 16777216) % 256), Int.ofNat ((e_phoff / 65536) % 256),
    Int.ofNat ((e_phoff / 256) % 256), Int.ofNat (e_phoff % 256),
    0, 0, 0, 0, Int.ofNat ((e_shoff / 16777216) % 256), Int.ofNat ((e_shoff / 65536) % 256),
    Int.ofNat ((e_shoff / 256) % 256), Int.ofNat (e_shoff % 256), 0, 0, 0, 0, 0, 64, 0, Int.ofNat phent,
    Int.ofNat ((e_phnum / 256) % 256), Int.ofNat (e_phnum % 256), 0, Int.ofNat shent,
    Int.ofNat ((e_shnum / 256) % 256), Int.ofNat (e_shnum % 256),
    Int.ofNat ((e_shstrndx / 256) % 256), Int.ofNat (e_shstrndx % 256) ]

private def mkPhdrBE (p_type p_flags p_offset p_vaddr p_paddr p_filesz p_memsz p_align : Nat) : List Int :=
  [ Int.ofNat ((p_type / 16777216) % 256), Int.ofNat ((p_type / 65536) % 256),
    Int.ofNat ((p_type / 256) % 256), Int.ofNat (p_type % 256),
    Int.ofNat ((p_flags / 16777216) % 256), Int.ofNat ((p_flags / 65536) % 256),
    Int.ofNat ((p_flags / 256) % 256), Int.ofNat (p_flags % 256),
    0, 0, 0, 0, Int.ofNat ((p_offset / 16777216) % 256), Int.ofNat ((p_offset / 65536) % 256),
    Int.ofNat ((p_offset / 256) % 256), Int.ofNat (p_offset % 256),
    0, 0, 0, 0, Int.ofNat ((p_vaddr / 16777216) % 256), Int.ofNat ((p_vaddr / 65536) % 256),
    Int.ofNat ((p_vaddr / 256) % 256), Int.ofNat (p_vaddr % 256),
    0, 0, 0, 0, Int.ofNat ((p_paddr / 16777216) % 256), Int.ofNat ((p_paddr / 65536) % 256),
    Int.ofNat ((p_paddr / 256) % 256), Int.ofNat (p_paddr % 256),
    0, 0, 0, 0, Int.ofNat ((p_filesz / 16777216) % 256), Int.ofNat ((p_filesz / 65536) % 256),
    Int.ofNat ((p_filesz / 256) % 256), Int.ofNat (p_filesz % 256),
    0, 0, 0, 0, Int.ofNat ((p_memsz / 16777216) % 256), Int.ofNat ((p_memsz / 65536) % 256),
    Int.ofNat ((p_memsz / 256) % 256), Int.ofNat (p_memsz % 256),
    0, 0, 0, 0, Int.ofNat ((p_align / 16777216) % 256), Int.ofNat ((p_align / 65536) % 256),
    Int.ofNat ((p_align / 256) % 256), Int.ofNat (p_align % 256) ]

private def mkMinExecLE : List Int := mkEhdrLE 2 62 4194480 64 0 2 0 0 ++ mkPhdrLE 1 5 0 4194304 4194304 177 177 4096 ++
  mkPhdrLE 1685382481 6 0 0 0 0 0 16 ++ [195]

private theorem read_u16_nonneg (buf : List Int) (off : Int) (be : Bool) :
    0 <= elf_checked_read_u16_typed buf off be := by
  unfold elf_checked_read_u16_typed
  have h0 := get_u8_in_byte_range buf off
  have h1 := get_u8_in_byte_range buf (off + 1)
  cases be <;> simp only [Bool.false_eq_true, reduceDIte] <;> omega

/-- Characterization of `elf64-validate-typed` after header validation succeeds (`validate-ehdr = 0`):
    reduces directly to `scan-phdrs-loop-typed` followed by `scan-shdrs-typed`. -/
theorem elf64_validate_after_ehdr (buf : List Int) (pos n flags maxP maxS : Int)
    (hspan : elf_checked_check_span_typed (aU8VecLenTyped buf) pos n = true)
    (hfl : elf_checked_elf64_flags_valid_p_typed flags = true)
    (hmp0 : 0 <= maxP) (hmp1 : maxP <= 65535) (hms0 : 0 <= maxS) (hms1 : maxS <= 65535)
    (hehdr : elf_checked_validate_ehdr_typed buf pos n flags (elf_checked_bit_set_p_typed flags 8) maxP maxS = 0) :
    let be := elf_checked_bit_set_p_typed flags 8
    let e_type := elf_checked_read_u16_typed buf (pos + 16) be
    let e_entry := elf_checked_read_u64_at_typed buf (pos + 24) be
    let e_phoff := elf_checked_read_u64_at_typed buf (pos + 32) be
    let e_shoff := elf_checked_read_u64_at_typed buf (pos + 40) be
    let e_phnum := elf_checked_read_u16_typed buf (pos + 56) be
    let e_shnum := elf_checked_read_u16_typed buf (pos + 60) be
    let m1 := elf_checked_scan_phdrs_loop_typed buf pos n be flags e_type e_entry e_phoff e_phnum
                0 0 (-1) (-1) (-1) 0 0 false false (-1) (-1) (-1) (-1) elf_checked_elf64_meta_new_typed e_phnum
                (read_u16_nonneg buf (pos + 56) be)
    elf_checked_elf64_validate_typed buf pos n flags maxP maxS = if elf_checked_get_i64_typed m1 0 < 0 then
        elf_checked_elf64_meta_rc_typed m1 else
        let sh_rc := elf_checked_scan_shdrs_typed buf pos n be e_shoff e_shnum
        if sh_rc < 0 then elf_checked_elf64_meta_rc_typed (elf_checked_meta_fail_typed m1 sh_rc) else
          elf_checked_elf64_meta_rc_typed (elf_checked_put_i64_typed (elf_checked_meta_write_lo_typed m1 n e_type
                (elf_checked_read_u16_typed buf (pos + 18) be) e_entry e_phoff e_phnum e_shoff) 7 e_shnum) := by
  have hbad : (if _h : (!elf_checked_check_span_typed (aU8VecLenTyped buf) pos n) = true then true else
               if _h : (!elf_checked_elf64_flags_valid_p_typed flags) = true then true else
               if _h : maxP < 0 then true else
               if _h : maxP > 65535 then true else
               if _h : maxS < 0 then true else decide (maxS > 65535)) = false := by
    simp only [hspan, hfl, Bool.not_true, Bool.false_eq_true,
               show Not (maxP < 0) by omega, show Not (maxP > 65535) by omega,
               show Not (maxS < 0) by omega, reduceDIte, decide_eq_false_iff_not]; omega
  have hmlen : Not (aI64VecLenTyped elf_checked_elf64_meta_new_typed < 14) := by decide
  have hpn0 : Not (elf_checked_read_u16_typed buf (pos + 56) (elf_checked_bit_set_p_typed flags 8) < 0) := by
    have := read_u16_nonneg buf (pos + 56) (elf_checked_bit_set_p_typed flags 8); omega
  unfold elf_checked_elf64_validate_typed elf_checked_elf64_validate_into_typed elf_checked_scan_phdrs_typed
  simp only [hbad, hmlen, hehdr, hpn0, show Not ((0 : Int) < 0) by omega, Bool.false_eq_true, reduceDIte]
  split
  . rfl
  . split <;> rfl

/-- Fast corollary: when header validation succeeds and `scan-phdrs-loop` produces `m1`
    with `m1[0] = rc < 0` and `len(m1) >= 14`, `elf64-validate` returns `rc` directly. -/
theorem elf64_validate_of_phdr_fail (buf : List Int) (pos n flags maxP maxS rc : Int)
    (be : Bool) (e_type e_entry e_phoff e_phnum : Int) (m1 : List Int)
    (hspan : elf_checked_check_span_typed (aU8VecLenTyped buf) pos n = true)
    (hfl : elf_checked_elf64_flags_valid_p_typed flags = true)
    (hmp0 : 0 <= maxP) (hmp1 : maxP <= 65535) (hms0 : 0 <= maxS) (hms1 : maxS <= 65535)
    (hbe : elf_checked_bit_set_p_typed flags 8 = be)
    (hehdr : elf_checked_validate_ehdr_typed buf pos n flags be maxP maxS = 0)
    (het : elf_checked_read_u16_typed buf (pos + 16) be = e_type)
    (hee : elf_checked_read_u64_at_typed buf (pos + 24) be = e_entry)
    (hpo : elf_checked_read_u64_at_typed buf (pos + 32) be = e_phoff)
    (hpn : elf_checked_read_u16_typed buf (pos + 56) be = e_phnum) (hpn0 : e_phnum >= 0)
    (hm1 : elf_checked_scan_phdrs_loop_typed buf pos n be flags e_type e_entry e_phoff e_phnum
             0 0 (-1) (-1) (-1) 0 0 false false (-1) (-1) (-1) (-1) elf_checked_elf64_meta_new_typed e_phnum hpn0 = m1)
    (hm1_len : aI64VecLenTyped m1 >= 14) (hm1_rc : elf_checked_get_i64_typed m1 0 = rc) (hrc : rc < 0) :
    elf_checked_elf64_validate_typed buf pos n flags maxP maxS = rc := by
  have hehdr' : elf_checked_validate_ehdr_typed buf pos n flags
                  (elf_checked_bit_set_p_typed flags 8) maxP maxS = 0 := by rw [hbe]; exact hehdr
  rw [elf64_validate_after_ehdr buf pos n flags maxP maxS hspan hfl hmp0 hmp1 hms0 hms1 hehdr']
  dsimp only
  simp only [hbe, het, hee, hpo, hpn, hm1, hm1_rc, hrc, reduceIte]
  unfold elf_checked_elf64_meta_rc_typed
  simp only [show Not (aI64VecLenTyped m1 < 14) by omega, reduceDIte, hm1_rc]

/-- Fast corollary: when header & PHDR validation succeed (`m1[0] >= 0`) and `scan-shdrs` fails
    with `sh_rc < 0`, `elf64-validate` returns `sh_rc`. -/
theorem elf64_validate_of_shdr_fail (buf : List Int) (pos n flags maxP maxS sh_rc : Int)
    (be : Bool) (e_type e_entry e_phoff e_phnum e_shoff e_shnum : Int) (m1 : List Int)
    (hspan : elf_checked_check_span_typed (aU8VecLenTyped buf) pos n = true)
    (hfl : elf_checked_elf64_flags_valid_p_typed flags = true)
    (hmp0 : 0 <= maxP) (hmp1 : maxP <= 65535) (hms0 : 0 <= maxS) (hms1 : maxS <= 65535)
    (hbe : elf_checked_bit_set_p_typed flags 8 = be)
    (hehdr : elf_checked_validate_ehdr_typed buf pos n flags be maxP maxS = 0)
    (het : elf_checked_read_u16_typed buf (pos + 16) be = e_type)
    (hee : elf_checked_read_u64_at_typed buf (pos + 24) be = e_entry)
    (hpo : elf_checked_read_u64_at_typed buf (pos + 32) be = e_phoff)
    (hso : elf_checked_read_u64_at_typed buf (pos + 40) be = e_shoff)
    (hpn : elf_checked_read_u16_typed buf (pos + 56) be = e_phnum)
    (hsn : elf_checked_read_u16_typed buf (pos + 60) be = e_shnum) (hpn0 : e_phnum >= 0)
    (hm1 : elf_checked_scan_phdrs_loop_typed buf pos n be flags e_type e_entry e_phoff e_phnum
             0 0 (-1) (-1) (-1) 0 0 false false (-1) (-1) (-1) (-1) elf_checked_elf64_meta_new_typed e_phnum hpn0 = m1)
    (hm1_len : aI64VecLenTyped m1 >= 14) (hm1_ok : elf_checked_get_i64_typed m1 0 >= 0)
    (hsh : elf_checked_scan_shdrs_typed buf pos n be e_shoff e_shnum = sh_rc) (hsh_neg : sh_rc < 0) :
    elf_checked_elf64_validate_typed buf pos n flags maxP maxS = sh_rc := by
  have hehdr' : elf_checked_validate_ehdr_typed buf pos n flags
                  (elf_checked_bit_set_p_typed flags 8) maxP maxS = 0 := by rw [hbe]; exact hehdr
  rw [elf64_validate_after_ehdr buf pos n flags maxP maxS hspan hfl hmp0 hmp1 hms0 hms1 hehdr']
  dsimp only
  simp only [hbe, het, hee, hpo, hso, hpn, hsn, hm1, hsh,
             show Not (elf_checked_get_i64_typed m1 0 < 0) by omega, hsh_neg, reduceIte]
  -- `elf64-meta-rc` is unfolded here, so a change to it fails this theorem itself
  have h := elf64_meta_fail_clears_all_slots m1 sh_rc hm1_len
  unfold elf_checked_elf64_meta_rc_typed
  simp only [show Not (aI64VecLenTyped (elf_checked_meta_fail_typed m1 sh_rc) < 14) by omega, reduceDIte,
    elf_checked_get_i64_typed, show (decide ((0 : Int) >= 0) && decide ((0 : Int) <
      aI64VecLenTyped (elf_checked_meta_fail_typed m1 sh_rc))) = true by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega]
  exact h.2.2.1

/-- Fast corollary: when header, PHDR (`m1[0] >= 0`, `len >= 14`), and SHDR (`= 0`) all succeed,
    `elf64-validate` returns `n`. -/
theorem elf64_validate_of_all_ok (buf : List Int) (pos n flags maxP maxS : Int)
    (be : Bool) (e_type e_entry e_phoff e_phnum e_shoff e_shnum : Int) (m1 : List Int)
    (hspan : elf_checked_check_span_typed (aU8VecLenTyped buf) pos n = true)
    (hfl : elf_checked_elf64_flags_valid_p_typed flags = true)
    (hmp0 : 0 <= maxP) (hmp1 : maxP <= 65535) (hms0 : 0 <= maxS) (hms1 : maxS <= 65535)
    (hbe : elf_checked_bit_set_p_typed flags 8 = be)
    (hehdr : elf_checked_validate_ehdr_typed buf pos n flags be maxP maxS = 0)
    (het : elf_checked_read_u16_typed buf (pos + 16) be = e_type)
    (hee : elf_checked_read_u64_at_typed buf (pos + 24) be = e_entry)
    (hpo : elf_checked_read_u64_at_typed buf (pos + 32) be = e_phoff)
    (hso : elf_checked_read_u64_at_typed buf (pos + 40) be = e_shoff)
    (hpn : elf_checked_read_u16_typed buf (pos + 56) be = e_phnum)
    (hsn : elf_checked_read_u16_typed buf (pos + 60) be = e_shnum) (hpn0 : e_phnum >= 0)
    (hm1 : elf_checked_scan_phdrs_loop_typed buf pos n be flags e_type e_entry e_phoff e_phnum
             0 0 (-1) (-1) (-1) 0 0 false false (-1) (-1) (-1) (-1) elf_checked_elf64_meta_new_typed e_phnum hpn0 = m1)
    (hm1_len : aI64VecLenTyped m1 >= 14) (hm1_ok : elf_checked_get_i64_typed m1 0 >= 0)
    (hsh : elf_checked_scan_shdrs_typed buf pos n be e_shoff e_shnum = 0) :
    elf_checked_elf64_validate_typed buf pos n flags maxP maxS = n := by
  have hehdr' : elf_checked_validate_ehdr_typed buf pos n flags
                  (elf_checked_bit_set_p_typed flags 8) maxP maxS = 0 := by rw [hbe]; exact hehdr
  rw [elf64_validate_after_ehdr buf pos n flags maxP maxS hspan hfl hmp0 hmp1 hms0 hms1 hehdr']
  dsimp only
  simp only [hbe, het, hee, hpo, hso, hpn, hsn, hm1, hsh,
             show Not (elf_checked_get_i64_typed m1 0 < 0) by omega,
             show Not ((0 : Int) < 0) by omega, reduceIte]
  unfold elf_checked_elf64_meta_rc_typed elf_checked_get_i64_typed
  have hlen' : aI64VecLenTyped
      (elf_checked_put_i64_typed
        (elf_checked_meta_write_lo_typed m1 n e_type
          (elf_checked_read_u16_typed buf (pos + 18) be) e_entry e_phoff e_phnum e_shoff)
        7 e_shnum) = aI64VecLenTyped m1 := by
    rw [put_i64_len, meta_write_lo_len]
  have hlt' : Not (aI64VecLenTyped
      (elf_checked_put_i64_typed
        (elf_checked_meta_write_lo_typed m1 n e_type
          (elf_checked_read_u16_typed buf (pos + 18) be) e_entry e_phoff e_phnum e_shoff)
        7 e_shnum) < 14) := by omega
  have hc : ((decide ((0 : Int) >= 0)) && (decide ((0 : Int) < aI64VecLenTyped
      (elf_checked_put_i64_typed
        (elf_checked_meta_write_lo_typed m1 n e_type
          (elf_checked_read_u16_typed buf (pos + 18) be) e_entry e_phoff e_phnum e_shoff)
        7 e_shnum)))) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hlt', hc, reduceDIte]
  rw [put_i64_ref_ne _ 7 0 _ (by omega) (by omega)]
  unfold elf_checked_meta_write_lo_typed
  simp only [show Not (aI64VecLenTyped m1 < 14) by omega, reduceDIte]
  repeat (rw [put_i64_ref_ne _ _ 0 _ (by omega) (by omega)])
  rw [put_i64_ref_same m1 0 n (by omega) (by omega)]

/-- Concrete witness (-1): OOB span, invalid flags (`-1`, `32`), and bad caps (`max_phdrs < 0`,
    `max_shdrs > 65535`) are rejected end-to-end with `-1`. -/
theorem witness_err_neg1_args_flags_caps : elf_checked_elf64_validate_typed (zeroBuf 64) 0 65 0 16 16 = -1 /\
    elf_checked_elf64_validate_typed (zeroBuf 64) 0 64 (-1) 16 16 = -1 /\
    elf_checked_elf64_validate_typed (zeroBuf 64) 0 64 32 16 16 = -1 /\
    elf_checked_elf64_validate_typed (zeroBuf 64) 0 64 0 (-1) 16 = -1 /\
    elf_checked_elf64_validate_typed (zeroBuf 64) 0 64 0 16 65536 = -1 := by
  decide +kernel

/-- Concrete witness (-2): truncated `< 64 B` buffer, bad ELF magic, bad `EI_CLASS`,
    endianness mismatch (`EI_DATA`), and non-zero `EI_PAD` byte are rejected with `-2`. -/
theorem witness_err_neg2_truncated_and_bad_ident :
    let eh := mkEhdrLE 2 62 0 0 0 0 0 0
    elf_checked_elf64_validate_typed (zeroBuf 63) 0 63 0 16 16 = -2 /\
    elf_checked_elf64_validate_typed (zeroBuf 64) 0 64 0 16 16 = -2 /\
    elf_checked_elf64_validate_typed (elf_checked_put_u8_typed eh 4 1) 0 64 0 16 16 = -2 /\
    elf_checked_elf64_validate_typed eh 0 64 8 16 16 = -2 /\
    elf_checked_elf64_validate_typed (elf_checked_put_u8_typed eh 15 1) 0 64 0 16 16 = -2 := by
  decide +kernel

/-- Concrete witness (-3): unsupported `e_type` (`ET_REL = 1` without `FLAG-ALLOW-ET-REL`,
    `ET_CORE = 4`), unsupported `e_machine = 3`, and `e_version = 2` are rejected with `-3`. -/
theorem witness_err_neg3_bad_type_machine_version :
    elf_checked_elf64_validate_typed (mkEhdrLE 1 62 0 0 0 0 0 0) 0 64 0 16 16 = -3 /\
    elf_checked_elf64_validate_typed (mkEhdrLE 4 62 0 0 0 0 0 0) 0 64 0 16 16 = -3 /\
    elf_checked_elf64_validate_typed (mkEhdrLE 2 3 0 0 0 0 0 0) 0 64 0 16 16 = -3 /\
    elf_checked_elf64_validate_typed (elf_checked_put_u8_typed (mkEhdrLE 2 62 0 0 0 0 0 0) 20 2) 0 64 0 16 16 = -3 := by
  decide +kernel

/-- Concrete witness (-4): bad `e_ehsize`, `PN_XNUM (65535)`, `SHN_LORESERVE (65280)` on
    `e_shnum` and `e_shstrndx`, and zero `e_phnum` with nonzero `e_phoff` are rejected with `-4`. -/
theorem witness_err_neg4_ehdr_sizes_and_shn_loreserve :
    elf_checked_elf64_validate_typed (elf_checked_put_u8_typed (mkEhdrLE 2 62 0 0 0 0 0 0) 52 60) 0 64 0 16 16 = -4 /\
    elf_checked_elf64_validate_typed (mkEhdrLE 2 62 0 64 0 65535 0 0) 0 64 0 65535 16 = -4 /\
    elf_checked_elf64_validate_typed (mkEhdrLE 2 62 0 0 64 0 65280 0) 0 64 0 16 65535 = -4 /\
    elf_checked_elf64_validate_typed (mkEhdrLE 2 62 0 0 0 0 0 65280) 0 64 0 16 16 = -4 /\
    elf_checked_elf64_validate_typed (mkEhdrLE 2 62 0 64 0 0 0 0) 0 64 0 16 16 = -4 := by
  decide +kernel

/-- Concrete witness (-5): PHDR table OOB, SHDR table OOB, `e_shstrndx >= e_shnum`,
    and header u64 `>= 2^60` (61-bit overflow) are rejected with `-5`. -/
theorem witness_err_neg5_table_oob_shstrndx_and_u64_overflow :
    elf_checked_elf64_validate_typed (mkEhdrLE 2 62 0 64 0 2 0 0) 0 64 0 16 16 = -5 /\
    elf_checked_elf64_validate_typed (mkEhdrLE 2 62 0 0 64 0 1 0) 0 64 0 16 16 = -5 /\
    elf_checked_elf64_validate_typed (mkEhdrLE 2 62 0 0 0 0 0 1) 0 64 0 16 16 = -5 /\
    elf_checked_elf64_validate_typed (elf_checked_put_u8_typed (mkEhdrLE 2 62 0 0 0 0 0 0) 31
        16) 0 64 0 16 16 = -5 := by
  decide +kernel

/-- Concrete witness (-6): 61-bit u64 overflow (`top byte = 16`) and `FLAG-USER-VA (4)`
    ceiling violation are rejected with `-6`. -/
theorem witness_err_neg6_segment_bounds_overflow_user_va :
    elf_checked_elf64_read_u64_safe_typed [0, 0, 0, 0, 0, 0, 0, 16] 0 8 false = -1 /\
    elf_checked_validate_pt_load_typed 120 4 5 0 140737488355328 120 120 4096 140737488355448 0 (-1) (-1) 0 = -6 := by
  decide +kernel

/-- Concrete witness (-7, part 1): W+X `PT_LOAD` (`p_flags = 7`) and two `PT_LOAD` segments
    sharing a 4 KiB virtual page with combined W+X flags (`RX` + `RW` on page `0x400000`)
    are rejected with `-7`. -/
theorem witness_err_neg7_wx_and_page_wx_conflict :
    elf_checked_validate_pt_load_typed 120 0 7 0 4194304 120 120 4096 4194424 0 (-1) (-1) 0 = -7 /\
    elf_checked_validate_pt_load_typed 176 0 6 176 4194480 0 16 4096 4194496 1 4194480 1024 5 = -7 := by
  decide +kernel

/-- Concrete witness (-7, part 2): executable `PT_GNU_STACK`, missing `PT_GNU_STACK` on `ET_DYN`
    and under `FLAG-REQUIRE-GNU-STACK (16)`, and `PT_GNU_RELRO` with `p_flags = 8` are rejected with `-7`. -/
theorem witness_err_neg7_gnu_stack_and_gnu_relro :
    elf_checked_validate_other_phdr_typed [] 0 120 0 64 1 0 0 1685382481 7 0 0 0 16 = -7 /\
    elf_checked_elf64_meta_rc_typed (elf_checked_finish_phdrs_typed 3 0 4194304 1 4194304 4194424 1 true false (-1) (-1)
        elf_checked_elf64_meta_new_typed) = -7 /\ elf_checked_elf64_meta_rc_typed
      (elf_checked_finish_phdrs_typed 2 16 4194304 1 4194304 4194424 1 true false (-1) (-1)
        elf_checked_elf64_meta_new_typed) = -7 /\
    elf_checked_validate_other_phdr_typed [] 0 120 0 64 1 0 0 1685382482 8 0 0 0 16 = -7 := by
  decide +kernel

/-- Concrete witness (-8): `PT_LOAD` page-congruence violation even when `p_align = 0`
    and non-pow2 `p_align = 6144` are rejected with `-8`. -/
theorem witness_err_neg8_p_align_and_congruence :
    elf_checked_validate_pt_load_typed 120 0 5 0 4194305 120 120 0 4194425 0 (-1) (-1) 0 = -8 /\
    elf_checked_validate_pt_load_typed 120 0 5 0 4194304 120 120 6144 4194424 0 (-1) (-1) 0 = -8 := by
  decide +kernel

/-- Concrete witness (-9): overlapping `PT_LOAD` virtual address ranges are rejected with `-9`. -/
theorem witness_err_neg9_overlapping_pt_load :
    elf_checked_validate_pt_load_typed 176 0 4 0 4194304 176 4096 4096 4198400 1 4198400 1024 5 = -9 := by
  decide +kernel

/-- Concrete witness (-10): `ET_EXEC` with zero `PT_LOAD` segments and non-zero `e_entry`
    outside any executable `PT_LOAD` are rejected with `-10`. -/
theorem witness_err_neg10_missing_load_and_bad_entry : elf_checked_elf64_meta_rc_typed
      (elf_checked_finish_phdrs_typed 2 0 0 0 (-1) (-1) 0 false false (-1) (-1)
        elf_checked_elf64_meta_new_typed) = -10 /\ elf_checked_elf64_meta_rc_typed
      (elf_checked_finish_phdrs_typed 2 0 5242880 1 4194304 4194424 1 false false (-1) (-1)
        elf_checked_elf64_meta_new_typed) = -10 := by
  decide +kernel

/-- Concrete witness (-11): relative `PT_INTERP` (`"ld\0"`), `..` traversal `PT_INTERP`
    (`"/../a\0"`), duplicate `PT_INTERP`, and `PT_INTERP` after `PT_LOAD` are rejected with `-11`. -/
theorem witness_err_neg11_pt_interp_security : elf_checked_validate_interp_str_p_typed [108, 100, 0] 0 3 = false /\
    elf_checked_validate_other_phdr_typed [47, 46, 46, 47, 97, 0] 0 6 0 64 1 0 0 3 4 0 6 6 1 = -11 /\
    elf_checked_validate_other_phdr_typed [] 0 180 0 64 2 0 64 3 4 176 3 3 1 = -11 /\
    elf_checked_validate_other_phdr_typed [] 0 180 0 64 2 1 0 3 4 176 3 3 1 = -11 := by
  decide +kernel

/-- Concrete witness (-12): `PT_TLS` bad align, `PT_PHDR` after `PT_LOAD` and unmapped `PT_PHDR`,
    duplicate `PT_DYNAMIC`, and duplicate `PT_GNU_STACK` are rejected with `-12`. -/
theorem witness_err_neg12_tls_phdr_dynamic_stack_dup :
    elf_checked_validate_other_phdr_typed [] 0 120 0 64 1 0 0 7 4 0 0 0 3 = -12 /\
    elf_checked_validate_other_phdr_typed [] 0 176 0 64 2 1 0 6 4 64 112 112 8 = -12 /\ elf_checked_elf64_meta_rc_typed
      (elf_checked_finish_phdrs_typed 2 0 4194480 1 4194480 4194481 32 true false (-1) (-1)
        elf_checked_elf64_meta_new_typed) = -12 /\
    elf_checked_validate_other_phdr_typed [] 0 176 0 64 2 0 8 2 6 0 0 0 8 = -12 /\
    elf_checked_validate_other_phdr_typed [] 0 176 0 64 2 0 2 1685382481 6 0 0 0 16 = -12 := by
  decide +kernel

/-- Concrete witness (-13): `SHT_NULL` with `sh_flags != 0`, non-pow2 `sh_addralign = 6`,
    misaligned `sh_addr = 3` under `sh_addralign = 16`, and non-`SHT_NOBITS` OOB are rejected with `-13`. -/
theorem witness_err_neg13_shdr_security :
    elf_checked_scan_shdrs_loop_typed (mkShdrLE 0 1 0 0 0 0) 0 64 false 0 1 0 1 (by omega) = -13 /\
    elf_checked_scan_shdrs_loop_typed (mkShdrLE 1 0 0 0 4 6) 0 64 false (-64) 2 1 1 (by omega) = -13 /\
    elf_checked_scan_shdrs_loop_typed (mkShdrLE 1 0 3 0 4 16) 0 64 false (-64) 2 1 1 (by omega) = -13 /\
    elf_checked_scan_shdrs_loop_typed (mkShdrLE 1 0 0 56 16 1) 0 64 false (-64) 2 1 1 (by omega) = -13 := by
  decide +kernel

/-- Concrete witness: checked encoder gates (`SHN_LORESERVE` -> `-4`, `PT_GNU_STACK`/`PT_GNU_RELRO`
    -> `-7`, bad minimal-exec align -> `-8`) and full `elf64-encode-minimal-exec-into` round-trip
    with 2 PHDRs (`PT_LOAD` RX + `PT_GNU_STACK` RW) accepted under both `flags = 0` and
    `FLAG-REQUIRE-GNU-STACK (16)` with exact 14-slot metadata verification. -/
theorem witness_encoders_and_minimal_exec_roundtrip :
    let code : List Int := [195]
    let img := elf_checked_elf64_encode_minimal_exec_into_typed 62 4194304 code 0 1 0 (List.replicate 177 170) 0
    let m := elf_checked_elf64_validate_into_typed img 0 177 16 16 16 elf_checked_elf64_meta_new_typed
    elf_checked_elf64_encode_ehdr_check_typed 2 62 4194480 64 2 180 65280 0 0 512 0 = -4 /\
    elf_checked_elf64_encode_phdr_check_typed 1685382481 7 0 0 0 0 0 16 0 128 0 = -7 /\
    elf_checked_elf64_encode_phdr_check_typed 1685382482 8 0 0 0 0 0 16 0 128 0 = -7 /\
    elf_checked_elf64_encode_minimal_exec_check_typed 62 4194305 code 0 1 0 177 0 = -8 /\
    elf_checked_elf64_encode_minimal_exec_size_typed 1 = 177 /\
    elf_checked_elf64_validate_typed img 0 177 16 16 16 = 177 /\
    elf_checked_elf64_valid_p_typed img 0 177 16 16 16 = true /\ elf_checked_elf64_meta_rc_typed m = 177 /\
    elf_checked_get_i64_typed m 1 = 2 /\ elf_checked_get_i64_typed m 2 = 62 /\ elf_checked_get_i64_typed m 5 = 2 /\
    elf_checked_get_i64_typed m 8 = 1 /\ elf_checked_get_i64_typed m 11 = 3 := by
  decide +kernel

/-- Concrete witness: valid BE `ET_EXEC` (AArch64 `e_machine = 183`) with `PT_LOAD` RX
    accepted under `FLAG-BIG-ENDIAN (8)`. -/
theorem witness_valid_rich_le_and_be_elfs :
    let validBE := mkEhdrBE 2 183 4194304 64 0 1 0 0 ++ mkPhdrBE 1 5 0 4194304 4194304 120 120 4096
    elf_checked_elf64_validate_typed validBE 0 120 8 16 16 = 120 := by
  decide +kernel

private def bufPhdrValid : List Int := mkEhdrLE 2 62 4194304 64 0 2 0 0 ++ mkPhdrLE 6 4 64 4194368 4194368 112 112 8 ++
  mkPhdrLE 1 5 0 4194304 4194304 176 176 4096

private def bufPhdrSpoofVa : List Int := mkEhdrLE 2 62 4194304 64 0 2 0 0 ++
  mkPhdrLE 6 4 64 125267968 125267968 112 112 8 ++ mkPhdrLE 1 5 0 4194304 4194304 176 176 4096

private def bufPhdrOversizeCov : List Int := mkEhdrLE 2 62 4194304 64 0 2 0 0 ++
  mkPhdrLE 6 4 64 4194368 4194368 112 113 8 ++ mkPhdrLE 1 5 0 4194304 4194304 176 177 4096

private def buf3LoadWRX : List Int := mkEhdrLE 2 62 4194520 64 0 3 0 0 ++ mkPhdrLE 1 2 0 4194304 4194304 200 200 4096 ++
  mkPhdrLE 1 4 200 4194504 4194504 16 16 4096 ++ mkPhdrLE 1 1 216 4194520 4194520 16 16 4096

private def bufExecOther : List Int := mkEhdrLE 2 62 4194592 64 0 4 0 0 ++
  mkPhdrLE 1 5 0 4194304 4194304 289 289 4096 ++ mkPhdrLE 4 4 288 4194592 4194592 1 1 4 ++
  mkPhdrLE 1685382480 4 288 4194592 4194592 1 1 4 ++ mkPhdrLE 1685382481 6 0 0 0 0 0 16 ++ [195]

/-- Universal + end-to-end `PT_PHDR` virtual address & memory span tie-in specification:
    1. `phdr-covered-by-load?` holds iff `phdr_va >= 0`, `phdr_memsz = phdr_filesz`,
       `load_off <= phdr_off`, `phdr_off + phdr_filesz <= load_off + load_filesz`,
       `load_va + (phdr_off - load_off) = phdr_va`, and
       `phdr_va + phdr_memsz <= load_va + load_memsz`.
    2. End-to-end `elf64-validate`:
       - valid `PT_PHDR` (`p_offset=64, p_vaddr=0x400040, p_filesz=112, p_memsz=112`) covered by
         `PT_LOAD` (`p_offset=0, p_vaddr=0x400000, p_filesz=176, p_memsz=176`) -> accepted (`176`);
       - spoofed `PT_PHDR.p_vaddr = 0x7777000` with valid file coverage (`p_offset=64`) -> `-12`;
       - oversized-but-covered `PT_PHDR.p_memsz = 113 > table_size = 112` inside covering
         `PT_LOAD` (`p_memsz = 176 >= 113`) -> `-12` (both `validate-other-phdr` and `elf64-validate`);
       - `PT_PHDR.p_memsz = 256` overflowing `PT_LOAD.p_memsz = 176` -> `phdr-covered-by-load? = false`;
       - `PT_PHDR.p_memsz = 100 < p_filesz = 112` -> `validate-other-phdr = -6`. -/
theorem elf64_phdr_vaddr_memsz_tiein_spec :
    (forall (load_off load_va load_filesz load_memsz phdr_off phdr_va phdr_filesz phdr_memsz : Int),
      elf_checked_phdr_covered_by_load_p_typed
        load_off load_va load_filesz load_memsz phdr_off phdr_va phdr_filesz phdr_memsz = true <-> phdr_va >= 0 /\
        phdr_memsz = phdr_filesz /\ load_off <= phdr_off /\ phdr_off + phdr_filesz <= load_off + load_filesz /\
        load_va + (phdr_off - load_off) = phdr_va /\ phdr_va + phdr_memsz <= load_va + load_memsz) /\
    elf_checked_phdr_covered_by_load_p_typed 0 4194304 176 176 64 4194368 112 256 = false /\
    elf_checked_phdr_covered_by_load_p_typed 0 4194304 176 176 64 4194368 112 113 = false /\
    elf_checked_validate_other_phdr_typed [] 0 176 0 64 2 0 0 6 4 64 112 100 8 = -6 /\
    elf_checked_validate_other_phdr_typed [] 0 176 0 64 2 0 0 6 4 64 112 113 8 = -12 /\
    elf_checked_elf64_validate_typed bufPhdrValid 0 176 0 16 16 = 176 /\
    elf_checked_elf64_validate_typed bufPhdrSpoofVa 0 176 0 16 16 = -12 /\
    elf_checked_elf64_validate_typed bufPhdrOversizeCov 0 176 0 16 16 = -12 := by
  refine (.intro ?_ (.intro rfl (.intro rfl (.intro rfl (.intro rfl (.intro ?_ (.intro ?_ ?_)))))))
  . intro load_off load_va load_filesz load_memsz phdr_off phdr_va phdr_filesz phdr_memsz
    unfold elf_checked_phdr_covered_by_load_p_typed
    simp only [Bool.and_eq_true, decide_eq_true_eq]
    constructor
    . intro (.intro (.intro (.intro (.intro (.intro h1 h2) h3) h4) h5) h6); exact (.intro h1 (.intro h2 (.intro h3
        (.intro h4 (.intro h5 h6)))))
    . intro (.intro h1 (.intro h2 (.intro h3 (.intro h4 (.intro h5 h6))))); exact (.intro (.intro (.intro (.intro
        (.intro h1 h2) h3) h4) h5) h6)
  all_goals decide +kernel

/-- Full 3-segment same-page W^X permission-accumulation invariant on the actual extracted
    `or-flags` and `scan-phdrs-loop`:
    1. Universal `or-flags` monotonicity on `0..7`: `or-flags a b` stays in `0..7` and
       preserves both `PF_X` (bit 1) and `PF_W` (bit 2) from either operand;
    2. Universal `scan-phdrs-loop` step preservation: when a `PT_LOAD` segment (`load_cnt > 0`)
       ends on the same 4 KiB page (`(va_end - 1) / 4096 = prev_end_page`), `scan-phdrs-loop`
       accumulates `prev_p_flags' = or-flags prev_p_flags p_flags` into the next step;
    3. End-to-end 3-segment same-page `PT_LOAD` rejection witness (`W` + `R` + `X` sharing
       one 4 KiB page `0x400`) rejected with exact `-7`. -/
theorem elf64_scan_phdrs_three_load_page_wx_accum : (forall a b : Int, 0 <= a -> a <= 7 -> 0 <= b -> b <= 7 ->
      0 <= elf_checked_or_flags_typed a b /\ elf_checked_or_flags_typed a b <= 7 /\
      ((elf_checked_bit_set_p_typed a 1 = true \/ elf_checked_bit_set_p_typed b 1 = true) ->
        elf_checked_bit_set_p_typed (elf_checked_or_flags_typed a b) 1 = true) /\
      ((elf_checked_bit_set_p_typed a 2 = true \/ elf_checked_bit_set_p_typed b 2 = true) ->
        elf_checked_bit_set_p_typed (elf_checked_or_flags_typed a b) 2 = true)) /\
    (forall (buf : List Int) (pos n : Int) (be : Bool)
       (flags e_type e_entry e_phoff e_phnum i load_cnt min_va max_va pep ppf seg_flags : Int)
       (entry_ok phdr_mapped : Bool) (phdr_va phdr_memsz interp_off interp_len : Int) (m : List Int)
       (rem : Int) (hrem : rem >= 0) (_hilt : i < e_phnum) (hrempos : rem > 0),
      let off := (pos + e_phoff) + i * 56
      let p_type := elf_checked_read_u32_typed buf off be
      let p_flags := elf_checked_read_u32_typed buf (off + 4) be
      let p_offset := elf_checked_read_u64_at_typed buf (off + 8) be
      let p_vaddr := elf_checked_read_u64_at_typed buf (off + 16) be
      let p_paddr := elf_checked_read_u64_at_typed buf (off + 24) be
      let p_filesz := elf_checked_read_u64_at_typed buf (off + 32) be
      let p_memsz := elf_checked_read_u64_at_typed buf (off + 40) be
      let p_align := elf_checked_read_u64_at_typed buf (off + 48) be
      let va_end := if _h : ((decide (p_vaddr < 0)) || (decide (p_memsz < 0))) = true then -1
                    else elf_checked_add_bounded_typed p_vaddr p_memsz
      p_type = 1 -> load_cnt > 0 -> Int.fdiv (va_end - 1) 4096 = pep ->
      p_offset >= 0 /\ p_vaddr >= 0 /\ p_paddr >= 0 /\ p_filesz >= 0 /\ p_memsz >= 0 /\ p_align >= 0 /\ va_end >= 0 ->
      elf_checked_validate_pt_load_typed n flags p_flags p_offset p_vaddr p_filesz p_memsz
        p_align va_end load_cnt max_va pep ppf = 0 ->
      elf_checked_scan_phdrs_loop_typed buf pos n be flags e_type e_entry e_phoff e_phnum
        i load_cnt min_va max_va pep ppf seg_flags entry_ok phdr_mapped phdr_va phdr_memsz
        interp_off interp_len m rem hrem =
      elf_checked_scan_phdrs_loop_typed buf pos n be flags e_type e_entry e_phoff e_phnum
        (i + 1) (load_cnt + 1) min_va va_end pep (elf_checked_or_flags_typed ppf p_flags)
        (if elf_checked_phdr_seg_flag_bit_typed 1 p_flags > 0
         then elf_checked_set_bit_typed seg_flags (elf_checked_phdr_seg_flag_bit_typed 1 p_flags) else seg_flags)
        (if entry_ok = true then true else if elf_checked_bit_set_p_typed p_flags 1 = true then
           if e_entry > 0 then if p_vaddr <= e_entry then decide (e_entry < va_end) else false else false else false)
        (if phdr_mapped = true then true else if elf_checked_bit_set_p_typed seg_flags 32 = true then
           elf_checked_phdr_covered_by_load_p_typed p_offset p_vaddr p_filesz p_memsz
             e_phoff phdr_va (e_phnum * 56) phdr_memsz else false)
        phdr_va phdr_memsz interp_off interp_len m (rem - 1) (by omega)) /\
    elf_checked_elf64_validate_typed buf3LoadWRX 0 232 0 16 16 = -7 := by
  refine (.intro ?_ (.intro ?_ ?_))
  . intro a b ha0 ha7 hb0 hb7
    have ha : a = 0 \/ a = 1 \/ a = 2 \/ a = 3 \/ a = 4 \/ a = 5 \/ a = 6 \/ a = 7 := by omega
    have hb : b = 0 \/ b = 1 \/ b = 2 \/ b = 3 \/ b = 4 \/ b = 5 \/ b = 6 \/ b = 7 := by omega
    rcases ha with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
    rcases hb with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;>
    decide
  . intro buf pos n be flags e_type e_entry e_phoff e_phnum i load_cnt min_va max_va pep ppf seg_flags
          entry_ok phdr_mapped phdr_va phdr_memsz interp_off interp_len m rem hrem hilt hrempos
          off p_type p_flags p_offset p_vaddr p_paddr p_filesz p_memsz p_align va_end
          hpt1 hlc hsame hnn hval0
    have hstep := (elf64_scan_phdrs_pt_load_ascending_sound.2
      buf pos n be flags e_type e_entry e_phoff e_phnum i load_cnt min_va max_va pep ppf seg_flags
      entry_ok phdr_mapped phdr_va phdr_memsz interp_off interp_len m rem hrem hilt hrempos
      hpt1 hnn hval0).2.2.2
    rw [hstep]
    have hlc0 : Not (load_cnt = 0) := by omega
    dsimp only [va_end, off, p_vaddr, p_memsz, p_flags, p_offset, p_filesz] at hsame |-
    simp only [hlc0, hsame, hlc, decide_true, Bool.and_true, reduceIte]
  . decide +kernel

/-- Concrete `ET_EXEC` witness pinning `validate-other-phdr` fallback branch (`PT_NOTE` ending
    exact EOF with `p_filesz == p_memsz`, `PT_GNU_EH_FRAME`, RX `PT_LOAD`, RW `PT_GNU_STACK`),
    plus exact `-6` rejection when `PT_NOTE` has `p_filesz > p_memsz` or exceeds EOF. -/
theorem witness_et_exec_other_phdrs_and_eof : elf_checked_elf64_validate_typed bufExecOther 0 289 16 16 16 = 289 /\
    elf_checked_validate_other_phdr_typed [] 0 289 0 64 4 1 1 4 4 280 2 1 4 = -6 /\
    elf_checked_validate_other_phdr_typed [] 0 289 0 64 4 1 1 4 4 289 1 1 4 = -6 := by
  decide +kernel

/-- Encoder `e_shstrndx` / `e_shoff = 64` bounds and `0xAA`-filled buffer round-trip witness
    with `0x00` and `0xFF` bytes (proving zero-byte and `0xFF`-byte `put-u8` writes
    overwrite dirty `0xAA` buffers accurately and validate cleanly). -/
theorem witness_encoders_aa_buf_and_shdr_bounds :
    let aaEhdr := elf_checked_elf64_encode_ehdr_into_typed 1 62 0 0 0 0 0 0 2 (List.replicate 64 170) 0
    elf_checked_elf64_encode_ehdr_check_typed 2 62 0 0 0 64 1 0 0 64 0 = 64 /\
    elf_checked_elf64_encode_ehdr_check_typed 2 62 0 0 0 63 1 0 0 64 0 = -5 /\
    elf_checked_elf64_encode_ehdr_check_typed 2 62 0 0 0 64 2 2 0 64 0 = -5 /\
    elf_checked_elf64_encode_ehdr_check_typed 2 62 0 0 0 64 2 (-1) 0 64 0 = -5 /\
    elf_checked_elf64_encode_ehdr_check_typed 2 62 0 0 0 0 0 1 0 64 0 = -5 /\ aaEhdr = mkEhdrLE 1 62 0 0 0 0 0 0 /\
    elf_checked_elf64_validate_typed aaEhdr 0 64 2 16 16 = 64 /\
    elf_checked_copy_u8_typed [0, 255] 0 [170, 170] 0 2 = [0, 255] := by
  decide +kernel

/-! ## Section 5: Kernel Image Profile (`elf64-validate-kernel-image`, 32-bit (hi, lo) Limbs) -/

/-- 64-bit value of a 32-bit `(hi, lo)` limb pair. -/
def kU64 (hi lo : Int) : Int := hi * 4294967296 + lo

/-- A 32-bit limb lies in `[0, 2^32)`. -/
def kLimb (x : Int) : Prop := 0 <= x /\ x < 4294967296

/-- Every little-endian `read-u32` result is a 32-bit limb in `[0, 2^32)`. -/
theorem kimg_read_u32_limb (buf : List Int) (off : Int) :
    kLimb (elf_checked_read_u32_typed buf off false) := by
  unfold kLimb elf_checked_read_u32_typed
  have h0 := get_u8_in_byte_range buf off
  have h1 := get_u8_in_byte_range buf (off + 1)
  have h2 := get_u8_in_byte_range buf (off + 2)
  have h3 := get_u8_in_byte_range buf (off + 3)
  simp only [Bool.false_eq_true, reduceDIte]
  omega

/-- Every kernel-profile PHDR word `kimg-u32` is a 32-bit limb in `[0, 2^32)`. -/
theorem kimg_u32_limb (buf : List Int) (base i fo : Int) :
    kLimb (elf_checked_kimg_u32_typed buf base i fo) := by
  unfold elf_checked_kimg_u32_typed; exact kimg_read_u32_limb buf _

/-- `kimg-page hi lo` is exactly the 4 KiB page index `floor((hi * 2^32 + lo) / 4096)`. -/
theorem kimg_page_spec (hi lo : Int) (hlo : kLimb lo) :
    elf_checked_kimg_page_typed hi lo = kU64 hi lo / 4096 := by
  unfold kLimb at hlo
  simp only [elf_checked_kimg_page_typed, kU64, alien_fdiv_pos_eq _ 4096 (by omega)]
  omega

/-- `kimg-last-page` is exactly the last 4 KiB page index `floor((a + m - 1) / 4096)` of `[a, a + m)`. -/
theorem kimg_last_page_spec (ahi alo mhi mlo : Int) :
    elf_checked_kimg_last_page_typed ahi alo mhi mlo = (kU64 ahi alo + kU64 mhi mlo - 1) / 4096 := by
  simp only [elf_checked_kimg_last_page_typed, kU64, alien_fdiv_pos_eq _ 4096 (by omega)]
  omega

/-- `kimg-le?` decides `a <= b` on full 64-bit limb-pair values. -/
theorem kimg_le_spec (ahi alo bhi blo : Int) (ha : kLimb alo) (hb : kLimb blo) :
    elf_checked_kimg_le_p_typed ahi alo bhi blo = true <-> kU64 ahi alo <= kU64 bhi blo := by
  unfold kLimb at ha hb
  simp only [elf_checked_kimg_le_p_typed, kU64, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
  omega

/-- `kimg-file-in?` implies the file range `[o, o + f)` ends inside the `n`-byte image, and for any fixnum
    image size `n < 2^60` it decides `o + f <= n` exactly (the folded carry never drops a `2^32`). -/
theorem kimg_file_in_spec (n ohi olo fhi flo : Int) :
    (elf_checked_kimg_file_in_p_typed n ohi olo fhi flo = true -> kU64 ohi olo + kU64 fhi flo <= n) /\
    (n < 1152921504606846976 -> kU64 ohi olo + kU64 fhi flo <= n ->
      elf_checked_kimg_file_in_p_typed n ohi olo fhi flo = true) := by
  simp only [elf_checked_kimg_file_in_p_typed, kU64, Bool.and_eq_true, decide_eq_true_eq,
    alien_fdiv_pos_eq _ 4294967296 (by omega), alien_fmod_pos_eq _ 4294967296 (by omega)]
  omega

/-- A value fits the signed 61-bit fixnum range `[-2^60, 2^60)`. -/
def kFix (x : Int) : Prop := -1152921504606846976 <= x /\ x < 1152921504606846976

/-- 61-bit fixnum safety of every `kimg-*` limb intermediate. The extracted bodies of `kimg-page`,
    `kimg-last-page`, and `kimg-file-in?` are pinned to their exact shapes, and for 32-bit limbs `a, b, c, d`
    every sum, product, quotient, and remainder they (and `kimg-in-span?` and the `kimg-load-file-rc`
    remainders) form lies in `[-2^60, 2^60)`, including the `kimg-file-in?` rejection path where `ohi + fhi`
    reaches `2^33 - 2` (its `shi * 2^32` product is formed only after `shi < 2^28`). -/
theorem kimg_limb_arith_61bit (a b c d : Int) (ha : kLimb a) (hb : kLimb b) (hc : kLimb c) (hd : kLimb d) :
    (forall hi lo : Int, elf_checked_kimg_page_typed hi lo = hi * 1048576 + lo / 4096) /\
    (forall ahi alo mhi mlo : Int, elf_checked_kimg_last_page_typed ahi alo mhi mlo =
      (ahi + mhi) * 1048576 + (alo + mlo + 4095) / 4096 - 1) /\
    (forall n ohi olo fhi flo : Int, elf_checked_kimg_file_in_p_typed n ohi olo fhi flo =
      (decide (ohi + fhi + (olo + flo) / 4294967296 < 268435456) &&
        decide ((ohi + fhi + (olo + flo) / 4294967296) * 4294967296 + (olo + flo) % 4294967296 <= n))) /\
    kFix (a * 1048576) /\ kFix (b / 4096) /\ kFix (a * 1048576 + b / 4096) /\
    kFix (a + c) /\ kFix ((a + c) * 1048576) /\ kFix (b + d) /\ kFix (b + d + 4095) /\
    kFix ((b + d + 4095) / 4096) /\ kFix ((a + c) * 1048576 + (b + d + 4095) / 4096) /\
    kFix ((a + c) * 1048576 + (b + d + 4095) / 4096 - 1) /\
    kFix ((b + d) / 4294967296) /\ kFix ((b + d) % 4294967296) /\ kFix (a + c + (b + d) / 4294967296) /\
    (a + c + (b + d) / 4294967296 < 268435456 ->
      kFix ((a + c + (b + d) / 4294967296) * 4294967296) /\
      kFix ((a + c + (b + d) / 4294967296) * 4294967296 + (b + d) % 4294967296)) /\
    kFix (b - d) /\ kFix (a - c) /\ kFix (a - c - 1) /\ kFix (b - d + 4294967296) /\
    kFix (b % 4096) /\ (4096 <= c -> kFix (b % c) /\ kFix (d % c)) := by
  unfold kLimb at ha hb hc hd
  refine .intro ?_ (.intro ?_ (.intro ?_ ?_))
  . intro hi lo
    simp only [elf_checked_kimg_page_typed, alien_fdiv_pos_eq _ 4096 (by omega)]
  . intro ahi alo mhi mlo
    simp only [elf_checked_kimg_last_page_typed, alien_fdiv_pos_eq _ 4096 (by omega), Int.add_assoc]
  . intro n ohi olo fhi flo
    simp only [elf_checked_kimg_file_in_p_typed, alien_fdiv_pos_eq _ 4294967296 (by omega),
      alien_fmod_pos_eq _ 4294967296 (by omega)]
  . unfold kFix
    have h1 : (b + d) / 4294967296 <= 1 := by omega
    refine .intro (by omega) (.intro (by omega) (.intro (by omega) (.intro (by omega) (.intro (by omega)
      (.intro (by omega) (.intro (by omega) (.intro (by omega) (.intro (by omega) (.intro (by omega)
      (.intro (by omega) (.intro (by omega) (.intro (by omega) (.intro ?_ (.intro (by omega) (.intro (by omega)
      (.intro (by omega) (.intro (by omega) (.intro (by omega) ?_))))))))))))))))))
    . intro hs; exact .intro (.intro (by omega) (by omega)) (.intro (by omega) (by omega))
    . intro hc4
      exact .intro (.intro (by have := Int.emod_nonneg b (by omega : c ≠ 0); omega)
          (by have := Int.emod_lt_of_pos b (by omega : 0 < c); omega))
        (.intro (by have := Int.emod_nonneg d (by omega : c ≠ 0); omega)
          (by have := Int.emod_lt_of_pos d (by omega : 0 < c); omega))

/-- `kimg-in-span?` decides `v <= e < v + f` on full 64-bit limb-pair values. -/
theorem kimg_in_span_spec (ehi elo vhi vlo fhi flo : Int) (he : kLimb elo) (hv : kLimb vlo) (hf : kLimb flo) :
    elf_checked_kimg_in_span_p_typed ehi elo vhi vlo fhi flo = true <->
      kU64 vhi vlo <= kU64 ehi elo /\ kU64 ehi elo < kU64 vhi vlo + kU64 fhi flo := by
  unfold kLimb at he hv hf
  unfold elf_checked_kimg_in_span_p_typed kU64
  by_cases hd : elo - vlo < 0
  . simp only [hd, reduceDIte, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]; omega
  . simp only [hd, reduceDIte, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]; omega


/-- `bit-set? pf 1` (`PF_X`) is exactly `pf % 2 = 1`. -/
theorem kimg_bit1_spec (pf : Int) : elf_checked_bit_set_p_typed pf 1 = decide (pf % 2 = 1) := by
  simp only [elf_checked_bit_set_p_typed, reduceDIte, alien_fmod_pos_eq _ 2 (by omega)]

/-- `bit-set? pf 2` (`PF_W`) is exactly `pf / 2 % 2 = 1`. -/
theorem kimg_bit2_spec (pf : Int) : elf_checked_bit_set_p_typed pf 2 = decide (pf / 2 % 2 = 1) := by
  simp only [elf_checked_bit_set_p_typed, reduceDIte, alien_fmod_pos_eq _ 2 (by omega),
    alien_fdiv_pos_eq _ 2 (by omega), show Not ((2 : Int) = 1) by omega]

/-- `bit-set? pf 4` (`PF_R`) is exactly `pf / 4 % 2 = 1`. -/
theorem kimg_bit4_spec (pf : Int) : elf_checked_bit_set_p_typed pf 4 = decide (pf / 4 % 2 = 1) := by
  simp only [elf_checked_bit_set_p_typed, reduceDIte, alien_fmod_pos_eq _ 2 (by omega),
    alien_fdiv_pos_eq _ 4 (by omega), show Not ((4 : Int) = 1) by omega, show Not ((4 : Int) = 2) by omega]

/-- `2^j` divides `2^k` for `j <= k`. -/
private theorem kpow2_dvd (j k : Nat) (h : j <= k) : (2 : Int) ^ j ∣ (2 : Int) ^ k := by
  have := Nat.pow_dvd_pow 2 h
  rw [show (2 : Int) = ((2 : Nat) : Int) by rfl, <- Int.natCast_pow, <- Int.natCast_pow]
  exact Int.natCast_dvd_natCast.mpr this

/-- `2^j <= 2^k` for `j <= k`. -/
private theorem kpow2_mono (j k : Nat) (h : j <= k) : (2 : Int) ^ j <= (2 : Int) ^ k := by
  have := Nat.pow_le_pow_right (show 0 < 2 by decide) h
  rw [show (2 : Int) = ((2 : Nat) : Int) by rfl, <- Int.natCast_pow, <- Int.natCast_pow]
  exact Int.ofNat_le.mpr this

/-- For `k <= 32`, `2^k` divides `2^32`, so the high limb never changes a value modulo `2^k`. -/
private theorem kimg_limb_mod_pow2 (hi lo : Int) (k : Nat) (hk : k <= 32) :
    (hi * 4294967296 + lo) % 2 ^ k = lo % 2 ^ k := by
  obtain ⟨c, hc⟩ := kpow2_dvd k 32 hk
  rw [show (4294967296 : Int) = 2 ^ 32 by decide, hc, Int.add_comm,
    show hi * (2 ^ k * c) = 2 ^ k * (hi * c) by rw [Int.mul_left_comm]]
  exact Int.add_mul_emod_self_left lo (2 ^ k) (hi * c)

/-- A power of 2 in `[4096, 2^32)` is `2^k` with `12 <= k <= 31`, so `4096` divides it. -/
private theorem kimg_pow2_align_range (k : Nat) (h1 : 4096 <= (2 : Int) ^ k) (h2 : (2 : Int) ^ k < 4294967296) :
    12 <= k /\ k <= 31 /\ (4096 : Int) ∣ 2 ^ k := by
  have hk1 : 12 <= k := by
    false_or_by_contra
    have := kpow2_mono k 11 (by omega)
    have : (2 : Int) ^ 11 = 2048 := by decide
    omega
  have hk2 : k <= 31 := by
    false_or_by_contra
    have := kpow2_mono 32 k (by omega)
    have : (2 : Int) ^ 32 = 4294967296 := by decide
    omega
  refine .intro hk1 (.intro hk2 ?_)
  rw [show (4096 : Int) = 2 ^ 12 by decide]; exact kpow2_dvd 12 k hk1

private theorem kdite_ok {c : Prop} [Decidable c] {e r : Int} (he : e < 0)
    (h : (if _h : c then e else r) = 0) : Not c /\ r = 0 := by
  by_cases hc : c
  . simp only [hc, reduceDIte] at h; omega
  . simp only [hc, reduceDIte] at h; exact .intro hc h

private theorem kor_false {a : Prop} [Decidable a] {b : Bool}
    (h : Not ((if _h : a then true else b) = true)) : Not a /\ b = false := by
  by_cases ha : a
  . simp only [ha, reduceDIte, not_true_eq_false] at h
  . simp only [ha, reduceDIte, Bool.not_eq_true] at h; exact .intro ha h

private theorem kor_false' {a : Prop} [Decidable a] {b : Bool}
    (h : (if _h : a then true else b) = false) : Not a /\ b = false := by
  by_cases ha : a
  . simp only [ha, reduceDIte, Bool.true_eq_false] at h
  . simp only [ha, reduceDIte] at h; exact .intro ha h

private theorem kand_false {a : Prop} [Decidable a] {b : Bool}
    (h : (if _h : a then b else false) = false) : a -> b = false := by
  intro ha; simp only [ha, reduceDIte] at h; exact h

private theorem kbang_false {b : Bool} (h : (!b) = false) : b = true := by
  cases b <;> simp_all

private theorem kbang_not {b : Bool} (h : Not ((!b) = true)) : b = true := by
  cases b <;> simp_all

/-- Accepted PT_LOAD limbs: `1 <= p_memsz`, `p_filesz <= p_memsz`, in-file range, `p_align` a power of 2
    in `[2^12, 2^32)`, `p_offset % p_align = p_vaddr % p_align` on the low limbs (hence the 4 KiB
    congruence `p_offset % 4096 = p_vaddr % 4096`), `p_paddr % 4096 = p_vaddr % 4096`, and W^X
    (`p_flags <= 7`, never `PF_W` and `PF_X`). -/
theorem kimg_load_file_rc_sound (n pf ohi olo vlo plo fhi flo mhi mlo ahi alo : Int)
    (hfl : kLimb flo) (hml : kLimb mlo) (hmh : 0 <= mhi) (hal : kLimb alo)
    (h : elf_checked_kimg_load_file_rc_typed n pf ohi olo vlo plo fhi flo mhi mlo ahi alo = 0) :
    1 <= kU64 mhi mlo /\ kU64 fhi flo <= kU64 mhi mlo /\ kU64 ohi olo + kU64 fhi flo <= n /\
    ahi = 0 /\ 4096 <= alo /\ (exists k : Nat, 12 <= k /\ k <= 31 /\ alo = 2 ^ k) /\
    olo % alo = vlo % alo /\ plo % 4096 = vlo % 4096 /\ olo % 4096 = vlo % 4096 /\
    pf <= 7 /\ Not (pf / 2 % 2 = 1 /\ pf % 2 = 1) := by
  unfold elf_checked_kimg_load_file_rc_typed at h
  have c6 := (kdite_ok (by decide) h).1
  replace h := (kdite_ok (by decide) h).2
  have c7 := (kdite_ok (by decide) h).1
  replace h := (kdite_ok (by decide) h).2
  have c8 := (kdite_ok (by decide) h).1
  replace h := (kdite_ok (by decide) h).2
  have c9 := (kdite_ok (by decide) h).1
  have c6a := (kor_false c6).1
  have c6b := (kor_false c6).2
  have hle := (kimg_le_spec fhi flo mhi mlo hfl hml).1 (kbang_false c6b)
  have hfile := (kimg_file_in_spec n ohi olo fhi flo).1 (kbang_not c7)
  have c8a := (kor_false c8).1
  replace c8 := (kor_false c8).2
  have c8b := (kor_false' c8).1
  replace c8 := (kor_false' c8).2
  have c8c := (kor_false' c8).1
  replace c8 := (kor_false' c8).2
  have c8d := kbang_not (kor_false' c8).1
  have c8e := kbang_false (kor_false' c8).2
  have hpow := (elf64_pow2_iff_exact_pow2 alo).1 (kbang_not c8c)
  have c9a := (kor_false c9).1
  have c9b := (kor_false c9).2
  have c9c := kand_false c9b
  rw [kimg_bit1_spec, kimg_bit2_spec] at c9c
  simp only [Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not,
    Decidable.not_not, alien_fmod_pos_eq _ 4096 (by omega)] at c6a c8a c8b c8e c9c
  have ha0 : 0 <= alo := by omega
  simp only [decide_eq_true_eq, alien_fmod_pos_eq _ alo ha0] at c8d
  unfold kLimb at hfl hml hal
  have hk : exists k : Nat, 12 <= k /\ k <= 31 /\ alo = 2 ^ k := by
    cases hpow with
    | intro k hk =>
      have hr := kimg_pow2_align_range k (by omega) (by omega)
      exact .intro k (.intro hr.1 (.intro hr.2.1 hk.2))
  have h4k : olo % 4096 = vlo % 4096 := by
    cases hk with
    | intro k hk =>
      have hd := (kimg_pow2_align_range k (by omega) (by omega)).2.2
      rw [<- hk.2.2] at hd
      rw [<- Int.emod_emod_of_dvd olo hd, <- Int.emod_emod_of_dvd vlo hd, c8d]
  refine .intro ?_ (.intro hle (.intro hfile (.intro c8a (.intro (by omega) (.intro hk
    (.intro c8d (.intro c8e (.intro h4k (.intro (by omega) ?_)))))))))
  . unfold kU64; by_cases hm0 : mhi = 0
    . have : Not (mlo = 0) := fun h0 => c6a (.intro hm0 h0)
      omega
    . omega
  . intro hwx; exact absurd hwx.2 (by simpa using c9c hwx.1)


private theorem kor_true {a : Prop} [Decidable a] {b : Bool}
    (h : (if _h : a then true else b) = true) : a \/ b = true := by
  by_cases ha : a
  . exact .inl ha
  . simp only [ha, reduceDIte] at h; exact .inr h

private theorem kand_true {a : Prop} [Decidable a] {b : Bool}
    (h : (if _h : a then b else false) = true) : a /\ b = true := by
  by_cases ha : a
  . simp only [ha, reduceDIte] at h; exact .intro ha h
  . simp only [ha, reduceDIte, Bool.false_eq_true] at h

/-- Accepted page spans: no 64-bit wrap (`last <= 2^52 - 1`), VA inside one canonical half,
    PA inside the low physical range starting at page 1. -/
theorem kimg_load_span_rc_sound (mach vs vl ps pl : Int)
    (h : elf_checked_kimg_load_span_rc_typed mach vs vl ps pl = 0) :
    vl <= 4503599627370495 /\ ((1 <= vs /\ vl <= elf_checked_kimg_low_max_page_typed mach) \/
      elf_checked_kimg_high_min_page_typed mach <= vs) /\ pl <= 4503599627370495 /\ 1 <= ps /\
    pl <= elf_checked_kimg_low_max_page_typed mach := by
  unfold elf_checked_kimg_load_span_rc_typed at h
  have c10 := (kdite_ok (by decide) h).1
  replace h := (kdite_ok (by decide) h).2
  have c11 := (kdite_ok (by decide) h).1
  replace h := (kdite_ok (by decide) h).2
  have c12 := (kdite_ok (by decide) h).1
  replace h := (kdite_ok (by decide) h).2
  have c13 := (kdite_ok (by decide) h).1
  have c11' := kor_true (kbang_not c11)
  have c13' : 1 <= ps /\ pl <= elf_checked_kimg_low_max_page_typed mach := by simpa using c13
  simp only [elf_checked_kimg_max_page_typed] at c10 c12
  refine .intro (by omega) (.intro ?_ (.intro (by omega) c13'))
  rcases c11' with hl | hh
  . have h1 := (kand_true hl).1
    have h2 := (kand_true hl).2
    exact .inl (.intro (by omega) (of_decide_eq_true h2))
  . exact .inr (of_decide_eq_true hh)

/-- Accepted PT_LOAD pairs share no virtual page and no physical page. -/
theorem kimg_pair_rc_sound (vs1 vl1 ps1 pl1 vs2 vl2 ps2 pl2 : Int)
    (h : elf_checked_kimg_pair_rc_typed vs1 vl1 ps1 pl1 vs2 vl2 ps2 pl2 = 0) :
    (vl1 < vs2 \/ vl2 < vs1) /\ (pl1 < ps2 \/ pl2 < ps1) := by
  unfold elf_checked_kimg_pair_rc_typed at h
  have c14 := (kdite_ok (by decide) h).1
  replace h := (kdite_ok (by decide) h).2
  have c15 := (kdite_ok (by decide) h).1
  simp only [Bool.and_eq_true, decide_eq_true_eq, not_and, Int.not_le] at c14 c15
  omega

private theorem kdite_le {c : Prop} [Decidable c] {e r : Int} (he : e <= 0) (hr : r <= 0) :
    (if _h : c then e else r) <= 0 := by
  by_cases hc : c
  . simp only [hc, reduceDIte]; exact he
  . simp only [hc, reduceDIte]; exact hr

private theorem kimg_pair_rc_nonpos (vs1 vl1 ps1 pl1 vs2 vl2 ps2 pl2 : Int) :
    elf_checked_kimg_pair_rc_typed vs1 vl1 ps1 pl1 vs2 vl2 ps2 pl2 <= 0 := by
  unfold elf_checked_kimg_pair_rc_typed
  repeat (first | apply kdite_le (by decide) | exact Int.le_refl 0)

private theorem kimg_load_file_rc_nonpos (n pf ohi olo vlo plo fhi flo mhi mlo ahi alo : Int) :
    elf_checked_kimg_load_file_rc_typed n pf ohi olo vlo plo fhi flo mhi mlo ahi alo <= 0 := by
  unfold elf_checked_kimg_load_file_rc_typed
  repeat (first | apply kdite_le (by decide) | exact Int.le_refl 0)

private theorem kimg_load_span_rc_nonpos (mach vs vl ps pl : Int) :
    elf_checked_kimg_load_span_rc_typed mach vs vl ps pl <= 0 := by
  unfold elf_checked_kimg_load_span_rc_typed
  repeat (first | apply kdite_le (by decide) | exact Int.le_refl 0)

private theorem kimg_pair_scan_nonpos (buf : List Int) (base vs vl ps pl : Int) :
    forall (m : Nat) (j rem : Int) (hrem : rem >= 0), rem = m ->
      elf_checked_kimg_pair_scan_typed buf base j vs vl ps pl rem hrem <= 0 := by
  intro m
  induction m with
  | zero =>
    intro j rem hrem hm
    rw [elf_checked_kimg_pair_scan_typed]; simp only [show rem <= 0 by omega, reduceDIte]; omega
  | succ m ih =>
    intro j rem hrem hm
    rw [elf_checked_kimg_pair_scan_typed]
    simp only [show Not (rem <= 0) by omega, reduceDIte]
    split
    . exact ih (j + 1) (rem - 1) (by omega) (by omega)
    . split
      . omega
      . exact ih (j + 1) (rem - 1) (by omega) (by omega)

/-- `kimg-pair-scan = 0` implies `kimg-pair-rc = 0` against every PT_LOAD in `[j, j + rem)`. -/
theorem kimg_pair_scan_sound (buf : List Int) (base vs vl ps pl : Int) :
    forall (m : Nat) (j rem : Int) (hrem : rem >= 0), rem = m ->
      elf_checked_kimg_pair_scan_typed buf base j vs vl ps pl rem hrem = 0 ->
      forall k : Int, j <= k -> k < j + rem -> elf_checked_kimg_u32_typed buf base k 0 = 1 ->
        elf_checked_kimg_pair_rc_typed (elf_checked_kimg_seg_vs_typed buf base k)
          (elf_checked_kimg_seg_vl_typed buf base k) (elf_checked_kimg_seg_ps_typed buf base k)
          (elf_checked_kimg_seg_pl_typed buf base k) vs vl ps pl = 0 := by
  intro m
  induction m with
  | zero => intro j rem hrem hm h k hk1 hk2; omega
  | succ m ih =>
    intro j rem hrem hm h k hk1 hk2 hload
    rw [elf_checked_kimg_pair_scan_typed] at h
    simp only [show Not (rem <= 0) by omega, reduceDIte] at h
    by_cases hj : elf_checked_kimg_u32_typed buf base j 0 = 1
    . simp only [hj, decide_true, Bool.not_true, Bool.false_eq_true, reduceDIte] at h
      by_cases hrc : elf_checked_kimg_pair_rc_typed (elf_checked_kimg_seg_vs_typed buf base j)
          (elf_checked_kimg_seg_vl_typed buf base j) (elf_checked_kimg_seg_ps_typed buf base j)
          (elf_checked_kimg_seg_pl_typed buf base j) vs vl ps pl < 0
      . simp only [hrc, reduceDIte] at h; omega
      . simp only [hrc, reduceDIte] at h
        by_cases hkj : k = j
        . subst hkj
          have := kimg_pair_rc_nonpos (elf_checked_kimg_seg_vs_typed buf base k)
            (elf_checked_kimg_seg_vl_typed buf base k) (elf_checked_kimg_seg_ps_typed buf base k)
            (elf_checked_kimg_seg_pl_typed buf base k) vs vl ps pl
          omega
        . exact ih (j + 1) (rem - 1) (by omega) (by omega) h k (by omega) (by omega) hload
    . simp only [hj, decide_false, Bool.not_false, reduceDIte] at h
      have hkj : Ne k j := fun e => hj (by rw [<- e]; exact hload)
      exact ih (j + 1) (rem - 1) (by omega) (by omega) h k (by omega) (by omega) hload


private theorem kimg_phdr_rc_nonpos (buf : List Int) (base n mach i : Int) :
    elf_checked_kimg_phdr_rc_typed buf base n mach i <= 0 := by
  unfold elf_checked_kimg_phdr_rc_typed
  split
  . exact Int.le_refl 0
  . dsimp only
    split
    . omega
    . split
      . omega
      . split
        . exact kimg_pair_scan_nonpos buf base _ _ _ _ i.toNat 0 i _ (by omega)
        . exact Int.le_refl 0

/-- An accepted PT_LOAD passes the file and span checks and is page-disjoint from every earlier PT_LOAD. -/
theorem kimg_phdr_rc_sound (buf : List Int) (base n mach i : Int)
    (h : elf_checked_kimg_phdr_rc_typed buf base n mach i = 0)
    (hl : elf_checked_kimg_u32_typed buf base i 0 = 1) :
    elf_checked_kimg_load_file_rc_typed n (elf_checked_kimg_u32_typed buf base i 4)
      (elf_checked_kimg_u32_typed buf base i 12) (elf_checked_kimg_u32_typed buf base i 8)
      (elf_checked_kimg_u32_typed buf base i 16) (elf_checked_kimg_u32_typed buf base i 24)
      (elf_checked_kimg_u32_typed buf base i 36)
      (elf_checked_kimg_u32_typed buf base i 32) (elf_checked_kimg_u32_typed buf base i 44)
      (elf_checked_kimg_u32_typed buf base i 40) (elf_checked_kimg_u32_typed buf base i 52)
      (elf_checked_kimg_u32_typed buf base i 48) = 0 /\
    elf_checked_kimg_load_span_rc_typed mach (elf_checked_kimg_seg_vs_typed buf base i)
      (elf_checked_kimg_seg_vl_typed buf base i) (elf_checked_kimg_seg_ps_typed buf base i)
      (elf_checked_kimg_seg_pl_typed buf base i) = 0 /\
    (forall k : Int, 0 <= k -> k < i -> elf_checked_kimg_u32_typed buf base k 0 = 1 ->
      elf_checked_kimg_pair_rc_typed (elf_checked_kimg_seg_vs_typed buf base k)
        (elf_checked_kimg_seg_vl_typed buf base k) (elf_checked_kimg_seg_ps_typed buf base k)
        (elf_checked_kimg_seg_pl_typed buf base k) (elf_checked_kimg_seg_vs_typed buf base i)
        (elf_checked_kimg_seg_vl_typed buf base i) (elf_checked_kimg_seg_ps_typed buf base i)
        (elf_checked_kimg_seg_pl_typed buf base i) = 0) := by
  unfold elf_checked_kimg_phdr_rc_typed at h
  simp only [hl, decide_true, Bool.not_true, Bool.false_eq_true, reduceDIte] at h
  generalize hf : elf_checked_kimg_load_file_rc_typed n (elf_checked_kimg_u32_typed buf base i 4)
      (elf_checked_kimg_u32_typed buf base i 12) (elf_checked_kimg_u32_typed buf base i 8)
      (elf_checked_kimg_u32_typed buf base i 16) (elf_checked_kimg_u32_typed buf base i 24)
      (elf_checked_kimg_u32_typed buf base i 36)
      (elf_checked_kimg_u32_typed buf base i 32) (elf_checked_kimg_u32_typed buf base i 44)
      (elf_checked_kimg_u32_typed buf base i 40) (elf_checked_kimg_u32_typed buf base i 52)
      (elf_checked_kimg_u32_typed buf base i 48) = frc at h
  have hfn : frc <= 0 := by rw [<- hf]; exact kimg_load_file_rc_nonpos _ _ _ _ _ _ _ _ _ _ _ _
  generalize hs : elf_checked_kimg_load_span_rc_typed mach (elf_checked_kimg_seg_vs_typed buf base i)
      (elf_checked_kimg_seg_vl_typed buf base i) (elf_checked_kimg_seg_ps_typed buf base i)
      (elf_checked_kimg_seg_pl_typed buf base i) = src at h
  have hsn : src <= 0 := by rw [<- hs]; exact kimg_load_span_rc_nonpos _ _ _ _ _
  by_cases hf0 : frc < 0
  . simp only [hf0, reduceDIte] at h; omega
  . simp only [hf0, reduceDIte] at h
    by_cases hs0 : src < 0
    . simp only [hs0, reduceDIte] at h; omega
    . simp only [hs0, reduceDIte] at h
      refine .intro (by omega) (.intro (by omega) ?_)
      intro k hk0 hki hkl
      by_cases hi0 : i > 0
      . simp only [hi0, reduceDIte] at h
        exact kimg_pair_scan_sound buf base _ _ _ _ i.toNat 0 i _ (by omega) h k hk0 (by omega) hkl
      . omega

private theorem kimg_scan_nonpos (buf : List Int) (base n mach phnum ehi elo : Int) :
    forall (m : Nat) (i rem : Int) (eok : Bool) (hrem : rem >= 0), rem = m ->
      elf_checked_kimg_scan_typed buf base n mach phnum i ehi elo eok rem hrem <= 0 := by
  intro m
  induction m with
  | zero =>
    intro i rem eok hrem hm
    rw [elf_checked_kimg_scan_typed]
    split
    . split <;> omega
    . simp only [show rem <= 0 by omega, reduceDIte]; omega
  | succ m ih =>
    intro i rem eok hrem hm
    rw [elf_checked_kimg_scan_typed]
    split
    . split <;> omega
    . simp only [show Not (rem <= 0) by omega, reduceDIte]
      split
      . omega
      . exact ih (i + 1) (rem - 1) _ (by omega) (by omega)

/-- `kimg-scan = 0` implies every remaining PHDR is accepted and some executable PT_LOAD holds the entry. -/
theorem kimg_scan_sound (buf : List Int) (base n mach phnum ehi elo : Int) :
    forall (m : Nat) (i rem : Int) (eok : Bool) (hrem : rem >= 0), rem = m ->
      elf_checked_kimg_scan_typed buf base n mach phnum i ehi elo eok rem hrem = 0 ->
      (forall k : Int, i <= k -> k < phnum -> elf_checked_kimg_phdr_rc_typed buf base n mach k = 0) /\
      (eok = true \/ exists k : Int, i <= k /\ k < phnum /\
        elf_checked_kimg_entry_in_p_typed buf base k ehi elo = true) := by
  intro m
  induction m with
  | zero =>
    intro i rem eok hrem hm h
    rw [elf_checked_kimg_scan_typed] at h
    by_cases hi : i >= phnum
    . simp only [hi, reduceDIte] at h
      cases eok
      . simp only [Bool.false_eq_true, reduceDIte] at h; omega
      . exact .intro (fun k hk1 hk2 => by omega) (.inl rfl)
    . simp only [hi, show rem <= 0 by omega, reduceDIte] at h; omega
  | succ m ih =>
    intro i rem eok hrem hm h
    rw [elf_checked_kimg_scan_typed] at h
    by_cases hi : i >= phnum
    . simp only [hi, reduceDIte] at h
      cases eok
      . simp only [Bool.false_eq_true, reduceDIte] at h; omega
      . exact .intro (fun k hk1 hk2 => by omega) (.inl rfl)
    . simp only [hi, show Not (rem <= 0) by omega, reduceDIte] at h
      have hpn := kimg_phdr_rc_nonpos buf base n mach i
      by_cases hrc : elf_checked_kimg_phdr_rc_typed buf base n mach i < 0
      . simp only [hrc, reduceDIte] at h; omega
      . simp only [hrc, reduceDIte] at h
        have hf16 := ih (i + 1) (rem - 1) _ (by omega) (by omega) h
        have hall := hf16.1
        have hent := hf16.2
        clear hf16
        refine .intro ?_ ?_
        . intro k hk1 hk2
          by_cases hki : k = i
          . subst hki; omega
          . exact hall k (by omega) hk2
        . cases eok
          . simp only [Bool.false_eq_true, reduceDIte] at hent
            rcases hent with he | hex
            . exact .inr (.intro i (.intro (Int.le_refl i) (.intro (by omega) he)))
            . exact hex.elim (fun k hk => .inr (.intro k (.intro (by omega) hk.2)))
          . exact .inl rfl


/-- Every little-endian `read-u16` result is non-negative. -/
theorem kimg_read_u16_nonneg (buf : List Int) (off : Int) :
    0 <= elf_checked_read_u16_typed buf off false := by
  unfold elf_checked_read_u16_typed
  have h0 := get_u8_in_byte_range buf off
  have h1 := get_u8_in_byte_range buf (off + 1)
  simp only [Bool.false_eq_true, reduceDIte]; omega

private theorem kimg_ehdr_rc_nonpos (buf : List Int) (pos n : Int) :
    elf_checked_kimg_ehdr_rc_typed buf pos n <= 0 := by
  unfold elf_checked_kimg_ehdr_rc_typed
  dsimp only
  repeat (first | apply kdite_le (by decide) | exact Int.le_refl 0)

/-- `kimg-ehdr-rc = 0` implies the exact kernel Elf64_Ehdr field constraints. -/
theorem kimg_ehdr_rc_sound (buf : List Int) (pos n : Int)
    (h : elf_checked_kimg_ehdr_rc_typed buf pos n = 0) :
    64 <= n /\ elf_checked_ident_ok_p_typed buf pos false = true /\
    elf_checked_read_u16_typed buf (pos + 16) false = 2 /\
    (elf_checked_read_u16_typed buf (pos + 18) false = 62 \/ elf_checked_read_u16_typed buf (pos + 18) false = 183) /\
    elf_checked_read_u32_typed buf (pos + 20) false = 1 /\
    elf_checked_read_u16_typed buf (pos + 52) false = 64 /\ elf_checked_read_u16_typed buf (pos + 54) false = 56 /\
    1 <= elf_checked_read_u16_typed buf (pos + 56) false /\ elf_checked_read_u16_typed buf (pos + 56) false <= 64 /\
    elf_checked_read_u32_typed buf (pos + 36) false = 0 /\ 64 <= elf_checked_read_u32_typed buf (pos + 32) false /\
    elf_checked_read_u32_typed buf (pos + 32) false + elf_checked_read_u16_typed buf (pos + 56) false * 56 <= n := by
  unfold elf_checked_kimg_ehdr_rc_typed at h
  dsimp only at h
  have c2 := (kdite_ok (by decide) h).1
  replace h := (kdite_ok (by decide) h).2
  have c3 := (kdite_ok (by decide) h).1
  replace h := (kdite_ok (by decide) h).2
  have c4 := (kdite_ok (by decide) h).1
  replace h := (kdite_ok (by decide) h).2
  have c5 := (kdite_ok (by decide) h).1
  have c2a := (kor_false c2).1
  have c2b := (kor_false c2).2
  have c3a := (kor_false c3).1
  replace c3 := (kor_false c3).2
  have c3b := (kor_false' c3).1
  have c3c := (kor_false' c3).2
  have c4a := (kor_false c4).1
  replace c4 := (kor_false c4).2
  have c4b := (kor_false' c4).1
  replace c4 := (kor_false' c4).2
  have c4c := (kor_false' c4).1
  have c4d := (kor_false' c4).2
  have hm := kbang_not c3b
  simp only [elf_checked_kimg_machine_ok_p_typed, Bool.or_eq_true, decide_eq_true_eq] at hm
  simp only [Bool.not_eq_true', decide_eq_false_iff_not, Decidable.not_not, Bool.or_eq_true,
    decide_eq_true_eq, not_or, Int.not_lt, Int.not_le, Bool.not_eq_false', Bool.not_eq_true]
    at c2b c3a c3c c4a c4b c4d c5
  refine .intro (by omega) (.intro c2b (.intro c3a (.intro hm (.intro c3c (.intro c4a (.intro c4b
    (.intro (by omega) (.intro (by omega) ?_))))))))
  omega


/-- A non-negative `elf64-validate-kernel-image` result is exactly `n` and implies an in-bounds span,
    an accepted header, and a zero `kimg-scan` over all `e_phnum` PHDRs. -/
theorem kimg_accept_core (buf : List Int) (pos n : Int)
    (h : elf_checked_elf64_validate_kernel_image_typed buf pos n >= 0) :
    elf_checked_elf64_validate_kernel_image_typed buf pos n = n /\
    elf_checked_check_span_typed (aU8VecLenTyped buf) pos n = true /\
    elf_checked_kimg_ehdr_rc_typed buf pos n = 0 /\
    elf_checked_kimg_scan_typed buf (pos + elf_checked_read_u32_typed buf (pos + 32) false) n
      (elf_checked_read_u16_typed buf (pos + 18) false) (elf_checked_read_u16_typed buf (pos + 56) false) 0
      (elf_checked_read_u32_typed buf (pos + 28) false) (elf_checked_read_u32_typed buf (pos + 24) false) false
      (elf_checked_read_u16_typed buf (pos + 56) false) (kimg_read_u16_nonneg buf (pos + 56)) = 0 := by
  have hen := kimg_ehdr_rc_nonpos buf pos n
  have hsn := kimg_scan_nonpos buf (pos + elf_checked_read_u32_typed buf (pos + 32) false) n
      (elf_checked_read_u16_typed buf (pos + 18) false) (elf_checked_read_u16_typed buf (pos + 56) false)
      (elf_checked_read_u32_typed buf (pos + 28) false) (elf_checked_read_u32_typed buf (pos + 24) false)
      (elf_checked_read_u16_typed buf (pos + 56) false).toNat 0 (elf_checked_read_u16_typed buf (pos + 56) false)
      false (kimg_read_u16_nonneg buf (pos + 56)) (by have := kimg_read_u16_nonneg buf (pos + 56); omega)
  unfold elf_checked_elf64_validate_kernel_image_typed at h |-
  by_cases hs : elf_checked_check_span_typed (aU8VecLenTyped buf) pos n = true
  . simp only [hs, Bool.not_true, Bool.false_eq_true, reduceDIte] at h |-
    by_cases he : elf_checked_kimg_ehdr_rc_typed buf pos n < 0
    . simp only [he, reduceDIte] at h; omega
    . simp only [he, reduceDIte] at h |-
      by_cases hp : elf_checked_read_u16_typed buf (pos + 56) false < 1
      . simp only [hp, reduceDIte] at h; omega
      . simp only [hp, reduceDIte] at h |-
        by_cases hr : elf_checked_kimg_scan_typed buf (pos + elf_checked_read_u32_typed buf (pos + 32) false) n
            (elf_checked_read_u16_typed buf (pos + 18) false) (elf_checked_read_u16_typed buf (pos + 56) false) 0
            (elf_checked_read_u32_typed buf (pos + 28) false) (elf_checked_read_u32_typed buf (pos + 24) false)
            false (elf_checked_read_u16_typed buf (pos + 56) false) (by omega) < 0
        . simp only [hr, reduceDIte] at h; omega
        . simp only [hr, reduceDIte]
          exact .intro trivial (.intro trivial (.intro (by omega) (by omega)))
  . simp only [hs, Bool.not_false, reduceDIte] at h; omega


/-- Start `pos + e_phoff` of the kernel image PHDR table (`e_phoff` low limb; its high limb is proved `0`). -/
def kBase (buf : List Int) (pos : Int) : Int := pos + elf_checked_read_u32_typed buf (pos + 32) false

/-- `e_phnum` of the kernel image at `pos`. -/
def kPhnum (buf : List Int) (pos : Int) : Int := elf_checked_read_u16_typed buf (pos + 56) false

/-- `e_machine` of the kernel image at `pos`. -/
def kMach (buf : List Int) (pos : Int) : Int := elf_checked_read_u16_typed buf (pos + 18) false

/-- Full unsigned 64-bit `e_entry` from its two 32-bit little-endian limbs. -/
def kEntry (buf : List Int) (pos : Int) : Int :=
  kU64 (elf_checked_read_u32_typed buf (pos + 28) false) (elf_checked_read_u32_typed buf (pos + 24) false)

/-- Full unsigned 64-bit PHDR field at byte `fo` of PHDR `i` from its two 32-bit limbs
    (`fo` = 8 `p_offset`, 16 `p_vaddr`, 24 `p_paddr`, 32 `p_filesz`, 40 `p_memsz`, 48 `p_align`). -/
def kFld (buf : List Int) (base i fo : Int) : Int :=
  kU64 (elf_checked_kimg_u32_typed buf base i (fo + 4)) (elf_checked_kimg_u32_typed buf base i fo)

/-- PHDR `i` of the kernel image at `pos` is a `PT_LOAD` (`p_type = 1`). -/
def kLoad (buf : List Int) (pos i : Int) : Prop :=
  0 <= i /\ i < kPhnum buf pos /\ elf_checked_kimg_u32_typed buf (kBase buf pos) i 0 = 1

private theorem kfld_range (buf : List Int) (base i fo : Int) :
    0 <= kFld buf base i fo /\ kFld buf base i fo < 18446744073709551616 := by
  have h1 := kimg_u32_limb buf base i (fo + 4)
  have h2 := kimg_u32_limb buf base i fo
  unfold kLimb at h1 h2; unfold kFld kU64; omega

private theorem kimg_seg_pages (buf : List Int) (base i : Int) :
    elf_checked_kimg_seg_vs_typed buf base i = kFld buf base i 16 / 4096 /\
    elf_checked_kimg_seg_vl_typed buf base i = (kFld buf base i 16 + kFld buf base i 40 - 1) / 4096 /\
    elf_checked_kimg_seg_ps_typed buf base i = kFld buf base i 24 / 4096 /\
    elf_checked_kimg_seg_pl_typed buf base i = (kFld buf base i 24 + kFld buf base i 40 - 1) / 4096 := by
  unfold elf_checked_kimg_seg_vs_typed elf_checked_kimg_seg_vl_typed elf_checked_kimg_seg_ps_typed
    elf_checked_kimg_seg_pl_typed kFld
  rw [kimg_page_spec _ _ (kimg_u32_limb buf base i 16), kimg_page_spec _ _ (kimg_u32_limb buf base i 24),
    kimg_last_page_spec, kimg_last_page_spec]
  exact .intro rfl (.intro rfl (.intro rfl rfl))

private theorem kimg_scan_all (buf : List Int) (pos n : Int)
    (hacc : elf_checked_elf64_validate_kernel_image_typed buf pos n >= 0) :
    (forall k : Int, 0 <= k -> k < kPhnum buf pos ->
      elf_checked_kimg_phdr_rc_typed buf (kBase buf pos) n (kMach buf pos) k = 0) /\
    (exists k : Int, 0 <= k /\ k < kPhnum buf pos /\ elf_checked_kimg_entry_in_p_typed buf (kBase buf pos) k
      (elf_checked_read_u32_typed buf (pos + 28) false) (elf_checked_read_u32_typed buf (pos + 24) false) = true) := by
  have hf27 := kimg_accept_core buf pos n hacc
  have hscan := hf27.2.2.2
  clear hf27
  have hp := kimg_read_u16_nonneg buf (pos + 56)
  have hf28 := kimg_scan_sound buf _ n _ _ _ _ (elf_checked_read_u16_typed buf (pos + 56) false).toNat
    0 _ false _ (by omega) hscan
  have hall := hf28.1
  have hent := hf28.2
  clear hf28
  refine .intro hall ?_
  rcases hent with he | he
  . exact absurd he (by decide)
  . exact he

private theorem kimg_load_rcs (buf : List Int) (pos n i : Int)
    (hacc : elf_checked_elf64_validate_kernel_image_typed buf pos n >= 0) (hl : kLoad buf pos i) :
    let base := kBase buf pos
    elf_checked_kimg_load_file_rc_typed n (elf_checked_kimg_u32_typed buf base i 4)
      (elf_checked_kimg_u32_typed buf base i 12) (elf_checked_kimg_u32_typed buf base i 8)
      (elf_checked_kimg_u32_typed buf base i 16) (elf_checked_kimg_u32_typed buf base i 24)
      (elf_checked_kimg_u32_typed buf base i 36)
      (elf_checked_kimg_u32_typed buf base i 32) (elf_checked_kimg_u32_typed buf base i 44)
      (elf_checked_kimg_u32_typed buf base i 40) (elf_checked_kimg_u32_typed buf base i 52)
      (elf_checked_kimg_u32_typed buf base i 48) = 0 /\
    elf_checked_kimg_load_span_rc_typed (kMach buf pos) (elf_checked_kimg_seg_vs_typed buf base i)
      (elf_checked_kimg_seg_vl_typed buf base i) (elf_checked_kimg_seg_ps_typed buf base i)
      (elf_checked_kimg_seg_pl_typed buf base i) = 0 := by
  have hf29 := hl
  have h0 := hf29.1
  have h1 := hf29.2.1
  have h2 := hf29.2.2
  clear hf29
  have hph := (kimg_scan_all buf pos n hacc).1 i h0 h1
  have hf30 := kimg_phdr_rc_sound buf _ n _ i hph h2
  have hf := hf30.1
  have hs := hf30.2.1
  clear hf30
  exact .intro hf hs

private theorem kimg_load_file_facts (buf : List Int) (pos n i : Int)
    (hacc : elf_checked_elf64_validate_kernel_image_typed buf pos n >= 0) (hl : kLoad buf pos i) :
    let base := kBase buf pos
    let pf := elf_checked_kimg_u32_typed buf base i 4
    1 <= kFld buf base i 40 /\ kFld buf base i 32 <= kFld buf base i 40 /\
    kFld buf base i 8 + kFld buf base i 32 <= n /\
    elf_checked_kimg_u32_typed buf base i 52 = 0 /\ 4096 <= elf_checked_kimg_u32_typed buf base i 48 /\
    (exists k : Nat, 12 <= k /\ k <= 31 /\ elf_checked_kimg_u32_typed buf base i 48 = 2 ^ k) /\
    elf_checked_kimg_u32_typed buf base i 8 % elf_checked_kimg_u32_typed buf base i 48 =
      elf_checked_kimg_u32_typed buf base i 16 % elf_checked_kimg_u32_typed buf base i 48 /\
    elf_checked_kimg_u32_typed buf base i 24 % 4096 = elf_checked_kimg_u32_typed buf base i 16 % 4096 /\
    elf_checked_kimg_u32_typed buf base i 8 % 4096 = elf_checked_kimg_u32_typed buf base i 16 % 4096 /\
    pf <= 7 /\ Not (pf / 2 % 2 = 1 /\ pf % 2 = 1) := by
  have hf := (kimg_load_rcs buf pos n i hacc hl).1
  have := kimg_load_file_rc_sound _ _ _ _ _ _ _ _ _ _ _ _ (kimg_u32_limb _ _ _ _) (kimg_u32_limb _ _ _ _)
    (kimg_u32_limb _ _ _ _).1 (kimg_u32_limb _ _ _ _) hf
  exact this


/-- Valid ELF64 kernel header: in-bounds `n >= 64` image, LE ident, `ET_EXEC`, `EM_X86_64` or `EM_AARCH64`,
    `e_version = 1`, `e_ehsize = 64`, `e_phentsize = 56`, `1 <= e_phnum <= 64`, and an in-file PHDR table. -/
theorem elf64_kernel_valid_ehdr (buf : List Int) (pos n : Int)
    (hacc : elf_checked_elf64_validate_kernel_image_typed buf pos n >= 0) :
    elf_checked_elf64_validate_kernel_image_typed buf pos n = n /\
    0 <= pos /\ 64 <= n /\ pos + n <= aU8VecLenTyped buf /\
    elf_checked_ident_ok_p_typed buf pos false = true /\
    elf_checked_read_u16_typed buf (pos + 16) false = 2 /\ (kMach buf pos = 62 \/ kMach buf pos = 183) /\
    elf_checked_read_u32_typed buf (pos + 20) false = 1 /\
    elf_checked_read_u16_typed buf (pos + 52) false = 64 /\ elf_checked_read_u16_typed buf (pos + 54) false = 56 /\
    1 <= kPhnum buf pos /\ kPhnum buf pos <= 64 /\ elf_checked_read_u32_typed buf (pos + 36) false = 0 /\
    pos + 64 <= kBase buf pos /\ kBase buf pos + kPhnum buf pos * 56 <= pos + n := by
  have hf31 := kimg_accept_core buf pos n hacc
  have hret := hf31.1
  have hspan := hf31.2.1
  have hehdr := hf31.2.2.1
  clear hf31
  have hf32 := kimg_ehdr_rc_sound buf pos n hehdr
  have h1 := hf32.1
  have h2 := hf32.2.1
  have h3 := hf32.2.2.1
  have h4 := hf32.2.2.2.1
  have h5 := hf32.2.2.2.2.1
  have h6 := hf32.2.2.2.2.2.1
  have h7 := hf32.2.2.2.2.2.2.1
  have h8 := hf32.2.2.2.2.2.2.2.1
  have h9 := hf32.2.2.2.2.2.2.2.2.1
  clear hf32
  -- `kimg-ehdr-rc` is also unfolded here (flags and table bounds), so a change to it fails this theorem itself
  have h := hehdr
  unfold elf_checked_kimg_ehdr_rc_typed at h
  dsimp only at h
  replace h := (kdite_ok (by decide) h).2
  replace h := (kdite_ok (by decide) h).2
  replace h := (kdite_ok (by decide) h).2
  have c5 := (kdite_ok (by decide) h).1
  simp only [Bool.not_eq_true', decide_eq_false_iff_not, Decidable.not_not, Bool.or_eq_true,
    decide_eq_true_eq, not_or, Int.not_lt, Int.not_le, Bool.not_eq_false', Bool.not_eq_true] at c5
  have h10 : elf_checked_read_u32_typed buf (pos + 36) false = 0 := by omega
  have h11 : 64 <= elf_checked_read_u32_typed buf (pos + 32) false := by omega
  have h12 : elf_checked_read_u32_typed buf (pos + 32) false +
      elf_checked_read_u16_typed buf (pos + 56) false * 56 <= n := by omega
  simp only [elf_checked_check_span_typed, Bool.and_eq_true, decide_eq_true_eq] at hspan
  unfold kMach kPhnum kBase
  exact .intro hret (.intro (by omega) (.intro h1 (.intro (by omega) (.intro h2 (.intro h3 (.intro h4 (.intro h5
    (.intro h6 (.intro h7 (.intro h8 (.intro h9 (.intro h10 (.intro (by omega) (by omega))))))))))))))

/-- Every accepted PT_LOAD has `1 <= p_memsz` and `p_filesz <= p_memsz` (full 64-bit values). -/
theorem elf64_kernel_load_filesz_le_memsz (buf : List Int) (pos n i : Int)
    (hacc : elf_checked_elf64_validate_kernel_image_typed buf pos n >= 0) (hl : kLoad buf pos i) :
    1 <= kFld buf (kBase buf pos) i 40 /\ kFld buf (kBase buf pos) i 32 <= kFld buf (kBase buf pos) i 40 := by
  -- `kimg-load-file-rc` is unfolded here, so a change to it fails this theorem itself
  have h := (kimg_load_rcs buf pos n i hacc hl).1
  unfold elf_checked_kimg_load_file_rc_typed at h
  have c6 := (kdite_ok (by decide) h).1
  have c6a := (kor_false c6).1
  have hle := (kimg_le_spec _ _ _ _ (kimg_u32_limb buf (kBase buf pos) i 32) (kimg_u32_limb buf (kBase buf pos) i 40)).1
    (kbang_false (kor_false c6).2)
  have hml := kimg_u32_limb buf (kBase buf pos) i 40
  have hmh := kimg_u32_limb buf (kBase buf pos) i 44
  simp only [Bool.and_eq_true, decide_eq_true_eq] at c6a
  simp only [kFld, show (40 : Int) + 4 = 44 by rfl, show (32 : Int) + 4 = 36 by rfl]
  unfold kU64 at hle |-; unfold kLimb at hml hmh
  refine .intro ?_ hle
  by_cases hm0 : elf_checked_kimg_u32_typed buf (kBase buf pos) i 44 = 0
  . have : Not (elf_checked_kimg_u32_typed buf (kBase buf pos) i 40 = 0) := fun h0 => c6a (.intro hm0 h0)
    omega
  . omega

/-- Every accepted PT_LOAD file range `[p_offset, p_offset + p_filesz)` lies inside the image with no wrap. -/
theorem elf64_kernel_load_file_range (buf : List Int) (pos n i : Int)
    (hacc : elf_checked_elf64_validate_kernel_image_typed buf pos n >= 0) (hl : kLoad buf pos i) :
    0 <= kFld buf (kBase buf pos) i 8 /\ 0 <= kFld buf (kBase buf pos) i 32 /\
    kFld buf (kBase buf pos) i 8 + kFld buf (kBase buf pos) i 32 <= n := by
  -- `kimg-load-file-rc` is unfolded here, so a change to it fails this theorem itself
  have h := (kimg_load_rcs buf pos n i hacc hl).1
  unfold elf_checked_kimg_load_file_rc_typed at h
  replace h := (kdite_ok (by decide) h).2
  have c7 := (kdite_ok (by decide) h).1
  have hfile := (kimg_file_in_spec n _ _ _ _).1 (kbang_not c7)
  refine .intro (kfld_range _ _ _ _).1 (.intro (kfld_range _ _ _ _).1 ?_)
  simp only [kFld, show (8 : Int) + 4 = 12 by rfl, show (32 : Int) + 4 = 36 by rfl]
  exact hfile

/-- Loader alignment: `p_align` is a power of 2 in `[4096, 2^32)`, `p_offset % p_align = p_vaddr % p_align`
    (System V gABI), `p_paddr % 4096 = p_vaddr % 4096` (equal VA and PA page offsets on 4 KiB MMUs), and
    the 4 KiB granule congruence `p_offset % 4096 = p_vaddr % 4096`, all on full 64-bit values. -/
theorem elf64_kernel_load_granule_alignment (buf : List Int) (pos n i : Int)
    (hacc : elf_checked_elf64_validate_kernel_image_typed buf pos n >= 0) (hl : kLoad buf pos i) :
    let base := kBase buf pos
    4096 <= kFld buf base i 48 /\ kFld buf base i 48 < 4294967296 /\
    (exists k : Nat, 12 <= k /\ k <= 31 /\ kFld buf base i 48 = 2 ^ k) /\
    kFld buf base i 8 % kFld buf base i 48 = kFld buf base i 16 % kFld buf base i 48 /\
    kFld buf base i 24 % 4096 = kFld buf base i 16 % 4096 /\
    kFld buf base i 8 % 4096 = kFld buf base i 16 % 4096 := by
  -- `kimg-load-file-rc` is unfolded here, so a change to it fails this theorem itself
  have h := (kimg_load_rcs buf pos n i hacc hl).1
  unfold elf_checked_kimg_load_file_rc_typed at h
  replace h := (kdite_ok (by decide) h).2
  replace h := (kdite_ok (by decide) h).2
  have c8 := (kdite_ok (by decide) h).1
  have c8a := (kor_false c8).1
  replace c8 := (kor_false c8).2
  have c8b := (kor_false' c8).1
  replace c8 := (kor_false' c8).2
  have c8c := (kor_false' c8).1
  replace c8 := (kor_false' c8).2
  have hoa := kbang_not (kor_false' c8).1
  have hpv := kbang_false (kor_false' c8).2
  have hpow := (elf64_pow2_iff_exact_pow2 _).1 (kbang_not c8c)
  simp only [Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not, Decidable.not_not,
    alien_fmod_pos_eq _ 4096 (by omega)] at c8a c8b hpv
  have h5 : 4096 <= elf_checked_kimg_u32_typed buf (kBase buf pos) i 48 := by omega
  have h4 := c8a
  have ha0 : 0 <= elf_checked_kimg_u32_typed buf (kBase buf pos) i 48 := by omega
  simp only [decide_eq_true_eq, alien_fmod_pos_eq _ _ ha0] at hoa
  have hkx : exists k : Nat, 12 <= k /\ k <= 31 /\ elf_checked_kimg_u32_typed buf (kBase buf pos) i 48 = 2 ^ k := by
    cases hpow with
    | intro k hk =>
      have hl48 := kimg_u32_limb buf (kBase buf pos) i 48
      unfold kLimb at hl48
      have hr := kimg_pow2_align_range k (by omega) (by omega)
      exact .intro k (.intro hr.1 (.intro hr.2.1 hk.2))
  have h7 : elf_checked_kimg_u32_typed buf (kBase buf pos) i 8 % 4096 =
      elf_checked_kimg_u32_typed buf (kBase buf pos) i 16 % 4096 := by
    cases hkx with
    | intro k hk =>
      have hd := (kimg_pow2_align_range k (by omega) (by
        have hl48 := kimg_u32_limb buf (kBase buf pos) i 48
        unfold kLimb at hl48; omega)).2.2
      rw [<- hk.2.2] at hd
      rw [<- Int.emod_emod_of_dvd (elf_checked_kimg_u32_typed buf (kBase buf pos) i 8) hd,
        <- Int.emod_emod_of_dvd (elf_checked_kimg_u32_typed buf (kBase buf pos) i 16) hd, hoa]
  dsimp only
  have hl48 := kimg_u32_limb buf (kBase buf pos) i 48
  have hl8 := kimg_u32_limb buf (kBase buf pos) i 8
  have hl16 := kimg_u32_limb buf (kBase buf pos) i 16
  have hl24 := kimg_u32_limb buf (kBase buf pos) i 24
  unfold kLimb at hl48 hl8 hl16 hl24
  have ha : kFld buf (kBase buf pos) i 48 = elf_checked_kimg_u32_typed buf (kBase buf pos) i 48 := by
    unfold kFld kU64; simp only [show (48 : Int) + 4 = 52 by rfl, h4]; omega
  cases hkx with
  | intro k hk =>
  refine .intro (by omega) (.intro (by omega) (.intro (.intro k (.intro hk.1 (.intro hk.2.1 (ha.trans hk.2.2))))
    (.intro ?_ (.intro ?_ ?_))))
  . rw [ha]; unfold kFld kU64
    rw [hk.2.2, kimg_limb_mod_pow2 _ _ k (by omega), kimg_limb_mod_pow2 _ _ k (by omega), <- hk.2.2]
    exact hoa
  . unfold kFld kU64; omega
  . unfold kFld kU64; omega

/-- W^X per segment: `p_flags <= 7` and never both `PF_W` and `PF_X`. -/
theorem elf64_kernel_load_wx (buf : List Int) (pos n i : Int)
    (hacc : elf_checked_elf64_validate_kernel_image_typed buf pos n >= 0) (hl : kLoad buf pos i) :
    let pf := elf_checked_kimg_u32_typed buf (kBase buf pos) i 4
    0 <= pf /\ pf <= 7 /\ Not (pf / 2 % 2 = 1 /\ pf % 2 = 1) := by
  -- `kimg-load-file-rc` is unfolded here, so a change to it fails this theorem itself
  have h := (kimg_load_rcs buf pos n i hacc hl).1
  unfold elf_checked_kimg_load_file_rc_typed at h
  replace h := (kdite_ok (by decide) h).2
  replace h := (kdite_ok (by decide) h).2
  replace h := (kdite_ok (by decide) h).2
  have c9 := (kdite_ok (by decide) h).1
  have c9a := (kor_false c9).1
  have c9c := kand_false (kor_false c9).2
  rw [kimg_bit1_spec, kimg_bit2_spec] at c9c
  simp only [Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not] at c9a c9c
  refine .intro (kimg_u32_limb _ _ _ _).1 (.intro (by omega) ?_)
  intro hwx; exact absurd hwx.2 (by simpa using c9c hwx.1)

private theorem kimg_load_span_facts (buf : List Int) (pos n i : Int)
    (hacc : elf_checked_elf64_validate_kernel_image_typed buf pos n >= 0) (hl : kLoad buf pos i) :
    let base := kBase buf pos
    let v := kFld buf base i 16
    let p := kFld buf base i 24
    let m := kFld buf base i 40
    (v + m - 1) / 4096 <= 4503599627370495 /\
    ((1 <= v / 4096 /\ (v + m - 1) / 4096 <= elf_checked_kimg_low_max_page_typed (kMach buf pos)) \/
      elf_checked_kimg_high_min_page_typed (kMach buf pos) <= v / 4096) /\
    (p + m - 1) / 4096 <= 4503599627370495 /\ 1 <= p / 4096 /\
    (p + m - 1) / 4096 <= elf_checked_kimg_low_max_page_typed (kMach buf pos) := by
  have hs := (kimg_load_rcs buf pos n i hacc hl).2
  have hf38 := kimg_seg_pages buf (kBase buf pos) i
  have e1 := hf38.1
  have e2 := hf38.2.1
  have e3 := hf38.2.2.1
  have e4 := hf38.2.2.2
  clear hf38
  rw [e1, e2, e3, e4] at hs
  exact kimg_load_span_rc_sound _ _ _ _ _ hs

/-- Checked 4 KiB page-rounded VA and PA spans cover `[p_vaddr, p_vaddr + p_memsz)` and
    `[p_paddr, p_paddr + p_memsz)` and end at or below `2^64` (zero 64-bit wraparound). -/
theorem elf64_kernel_load_rounded_spans_no_wrap (buf : List Int) (pos n i : Int)
    (hacc : elf_checked_elf64_validate_kernel_image_typed buf pos n >= 0) (hl : kLoad buf pos i) :
    let base := kBase buf pos
    let v := kFld buf base i 16
    let p := kFld buf base i 24
    let m := kFld buf base i 40
    v / 4096 * 4096 <= v /\ v + m <= ((v + m - 1) / 4096 + 1) * 4096 /\
    ((v + m - 1) / 4096 + 1) * 4096 <= 18446744073709551616 /\
    p / 4096 * 4096 <= p /\ p + m <= ((p + m - 1) / 4096 + 1) * 4096 /\
    ((p + m - 1) / 4096 + 1) * 4096 <= 18446744073709551616 := by
  -- `kimg-load-span-rc` is unfolded here, so a change to it fails this theorem itself
  have hs := (kimg_load_rcs buf pos n i hacc hl).2
  have hsp := kimg_seg_pages buf (kBase buf pos) i
  rw [hsp.1, hsp.2.1, hsp.2.2.1, hsp.2.2.2] at hs
  unfold elf_checked_kimg_load_span_rc_typed at hs
  have c10 := (kdite_ok (by decide) hs).1
  replace hs := (kdite_ok (by decide) hs).2
  replace hs := (kdite_ok (by decide) hs).2
  have c12 := (kdite_ok (by decide) hs).1
  simp only [elf_checked_kimg_max_page_typed] at c10 c12
  have hm := (elf64_kernel_load_filesz_le_memsz buf pos n i hacc hl).1
  have hv := kfld_range buf (kBase buf pos) i 16
  have hp := kfld_range buf (kBase buf pos) i 24
  dsimp only
  omega

/-- The page-rounded VA span lies in one canonical 48-bit half without crossing the hole
    (x86-64: `[4096, 2^47)` or `[0xffff800000000000, 2^64)`;
    AArch64: `[4096, 2^48)` or `[0xffff000000000000, 2^64)`). -/
theorem elf64_kernel_load_canonical_va (buf : List Int) (pos n i : Int)
    (hacc : elf_checked_elf64_validate_kernel_image_typed buf pos n >= 0) (hl : kLoad buf pos i) :
    let base := kBase buf pos
    let v := kFld buf base i 16
    let m := kFld buf base i 40
    let vstart := v / 4096 * 4096
    let vend := ((v + m - 1) / 4096 + 1) * 4096
    (kMach buf pos = 62 -> (4096 <= vstart /\ vend <= 140737488355328) \/
      (18446603336221196288 <= vstart /\ vend <= 18446744073709551616)) /\
    (kMach buf pos = 183 -> (4096 <= vstart /\ vend <= 281474976710656) \/
      (18446462598732840960 <= vstart /\ vend <= 18446744073709551616)) := by
  have hf40 := kimg_load_span_facts buf pos n i hacc hl
  have h1 := hf40.1
  have h2 := hf40.2.1
  clear hf40
  dsimp only at h1 h2 |-
  constructor
  . intro hmach
    simp only [elf_checked_kimg_low_max_page_typed, elf_checked_kimg_high_min_page_typed, hmach,
      reduceDIte] at h2
    omega
  . intro hmach
    simp only [elf_checked_kimg_low_max_page_typed, elf_checked_kimg_high_min_page_typed, hmach,
      reduceDIte, show Not ((183 : Int) = 62) by decide] at h2
    omega

/-- The page-rounded PA span lies in the low physical range (`[4096, 2^47)` x86-64, `[4096, 2^48)` AArch64). -/
theorem elf64_kernel_load_low_pa (buf : List Int) (pos n i : Int)
    (hacc : elf_checked_elf64_validate_kernel_image_typed buf pos n >= 0) (hl : kLoad buf pos i) :
    let base := kBase buf pos
    let p := kFld buf base i 24
    let m := kFld buf base i 40
    4096 <= p / 4096 * 4096 /\
    (kMach buf pos = 62 -> ((p + m - 1) / 4096 + 1) * 4096 <= 140737488355328) /\
    (kMach buf pos = 183 -> ((p + m - 1) / 4096 + 1) * 4096 <= 281474976710656) := by
  -- `kimg-load-span-rc` is unfolded here, so a change to it fails this theorem itself
  have hs := (kimg_load_rcs buf pos n i hacc hl).2
  have hsp := kimg_seg_pages buf (kBase buf pos) i
  rw [hsp.1, hsp.2.1, hsp.2.2.1, hsp.2.2.2] at hs
  unfold elf_checked_kimg_load_span_rc_typed at hs
  have c10 := (kdite_ok (by decide) hs).1
  replace hs := (kdite_ok (by decide) hs).2
  replace hs := (kdite_ok (by decide) hs).2
  have c12 := (kdite_ok (by decide) hs).1
  replace hs := (kdite_ok (by decide) hs).2
  have c13 := (kdite_ok (by decide) hs).1
  have h45 : 1 <= kFld buf (kBase buf pos) i 24 / 4096 /\
      (kFld buf (kBase buf pos) i 24 + kFld buf (kBase buf pos) i 40 - 1) / 4096 <=
        elf_checked_kimg_low_max_page_typed (kMach buf pos) := by simpa using c13
  have h4 := h45.1
  have h5 := h45.2
  dsimp only
  refine .intro (by omega) (.intro ?_ ?_)
  . intro hmach
    simp only [elf_checked_kimg_low_max_page_typed, hmach, reduceDIte] at h5; omega
  . intro hmach
    simp only [elf_checked_kimg_low_max_page_typed, hmach, reduceDIte,
      show Not ((183 : Int) = 62) by decide] at h5; omega

private theorem kimg_pair_rc0 (buf : List Int) (pos n i j : Int)
    (hacc : elf_checked_elf64_validate_kernel_image_typed buf pos n >= 0)
    (hi : kLoad buf pos i) (hj : kLoad buf pos j) (hij : i < j) :
    let base := kBase buf pos
    let vi := kFld buf base i 16
    let pi := kFld buf base i 24
    let mi := kFld buf base i 40
    let vj := kFld buf base j 16
    let pj := kFld buf base j 24
    let mj := kFld buf base j 40
    elf_checked_kimg_pair_rc_typed (vi / 4096) ((vi + mi - 1) / 4096) (pi / 4096) ((pi + mi - 1) / 4096)
      (vj / 4096) ((vj + mj - 1) / 4096) (pj / 4096) ((pj + mj - 1) / 4096) = 0 := by
  have hf42 := hj
  have hj0 := hf42.1
  have hj1 := hf42.2.1
  have hj2 := hf42.2.2
  clear hf42
  have hf43 := hi
  have hi0 := hf43.1
  have hi2 := hf43.2.2
  clear hf43
  have hph := (kimg_scan_all buf pos n hacc).1 j hj0 hj1
  have hf44 := kimg_phdr_rc_sound buf _ n _ j hph hj2
  have hpairs := hf44.2.2
  clear hf44
  have hp := hpairs i hi0 hij hi2
  have hf45 := kimg_seg_pages buf (kBase buf pos) i
  have a1 := hf45.1
  have a2 := hf45.2.1
  have a3 := hf45.2.2.1
  have a4 := hf45.2.2.2
  clear hf45
  have hf46 := kimg_seg_pages buf (kBase buf pos) j
  have b1 := hf46.1
  have b2 := hf46.2.1
  have b3 := hf46.2.2.1
  have b4 := hf46.2.2.2
  clear hf46
  rw [a1, a2, a3, a4, b1, b2, b3, b4] at hp
  exact hp

/-- Distinct accepted PT_LOAD segments never share a 4 KiB virtual page. -/
theorem elf64_kernel_va_page_disjoint (buf : List Int) (pos n i j : Int)
    (hacc : elf_checked_elf64_validate_kernel_image_typed buf pos n >= 0)
    (hi : kLoad buf pos i) (hj : kLoad buf pos j) (hij : Ne i j) :
    let base := kBase buf pos
    forall a b : Int, kFld buf base i 16 <= a -> a < kFld buf base i 16 + kFld buf base i 40 ->
      kFld buf base j 16 <= b -> b < kFld buf base j 16 + kFld buf base j 40 -> Ne (a / 4096) (b / 4096) := by
  dsimp only; intro a b ha1 ha2 hb1 hb2
  -- `kimg-pair-rc` is unfolded here, so a change to it fails this theorem itself
  have key : forall i j : Int, kLoad buf pos i -> kLoad buf pos j -> i < j ->
      (kFld buf (kBase buf pos) i 16 + kFld buf (kBase buf pos) i 40 - 1) / 4096 <
        kFld buf (kBase buf pos) j 16 / 4096 \/
      (kFld buf (kBase buf pos) j 16 + kFld buf (kBase buf pos) j 40 - 1) / 4096 <
        kFld buf (kBase buf pos) i 16 / 4096 := by
    intro i j hi hj hlt
    have h := kimg_pair_rc0 buf pos n i j hacc hi hj hlt
    unfold elf_checked_kimg_pair_rc_typed at h
    have c := (kdite_ok (by decide) h).1
    simp only [Bool.and_eq_true, decide_eq_true_eq, not_and, Int.not_le] at c
    omega
  rcases Int.lt_or_gt_of_ne hij with hlt | hgt
  . have h := key i j hi hj hlt
    omega
  . have h := key j i hj hi hgt
    omega

/-- Distinct accepted PT_LOAD segments never share a 4 KiB physical (`p_paddr`) page. -/
theorem elf64_kernel_pa_page_disjoint (buf : List Int) (pos n i j : Int)
    (hacc : elf_checked_elf64_validate_kernel_image_typed buf pos n >= 0)
    (hi : kLoad buf pos i) (hj : kLoad buf pos j) (hij : Ne i j) :
    let base := kBase buf pos
    forall a b : Int, kFld buf base i 24 <= a -> a < kFld buf base i 24 + kFld buf base i 40 ->
      kFld buf base j 24 <= b -> b < kFld buf base j 24 + kFld buf base j 40 -> Ne (a / 4096) (b / 4096) := by
  dsimp only; intro a b ha1 ha2 hb1 hb2
  -- `kimg-pair-rc` is unfolded here, so a change to it fails this theorem itself
  have key : forall i j : Int, kLoad buf pos i -> kLoad buf pos j -> i < j ->
      (kFld buf (kBase buf pos) i 24 + kFld buf (kBase buf pos) i 40 - 1) / 4096 <
        kFld buf (kBase buf pos) j 24 / 4096 \/
      (kFld buf (kBase buf pos) j 24 + kFld buf (kBase buf pos) j 40 - 1) / 4096 <
        kFld buf (kBase buf pos) i 24 / 4096 := by
    intro i j hi hj hlt
    have h := kimg_pair_rc0 buf pos n i j hacc hi hj hlt
    unfold elf_checked_kimg_pair_rc_typed at h
    replace h := (kdite_ok (by decide) h).2
    have c := (kdite_ok (by decide) h).1
    simp only [Bool.and_eq_true, decide_eq_true_eq, not_and, Int.not_le] at c
    omega
  rcases Int.lt_or_gt_of_ne hij with hlt | hgt
  . have h := key i j hi hj hlt
    omega
  . have h := key j i hj hi hgt
    omega

/-- Virtual-page W^X: an executable and a writable PT_LOAD are distinct and share no 4 KiB page. -/
theorem elf64_kernel_wx_no_shared_page (buf : List Int) (pos n i j : Int)
    (hacc : elf_checked_elf64_validate_kernel_image_typed buf pos n >= 0)
    (hi : kLoad buf pos i) (hj : kLoad buf pos j)
    (hx : elf_checked_kimg_u32_typed buf (kBase buf pos) i 4 % 2 = 1)
    (hw : elf_checked_kimg_u32_typed buf (kBase buf pos) j 4 / 2 % 2 = 1) :
    let base := kBase buf pos
    Ne i j /\ forall a b : Int, kFld buf base i 16 <= a -> a < kFld buf base i 16 + kFld buf base i 40 ->
      kFld buf base j 16 <= b -> b < kFld buf base j 16 + kFld buf base j 40 -> Ne (a / 4096) (b / 4096) := by
  have hne : Ne i j := by
    intro e; subst e
    exact (elf64_kernel_load_wx buf pos n i hacc hi).2.2 (.intro hw hx)
  -- `kimg-pair-rc` is unfolded here, so a change to it fails this theorem itself
  have key : forall i j : Int, kLoad buf pos i -> kLoad buf pos j -> i < j ->
      (kFld buf (kBase buf pos) i 16 + kFld buf (kBase buf pos) i 40 - 1) / 4096 <
        kFld buf (kBase buf pos) j 16 / 4096 \/
      (kFld buf (kBase buf pos) j 16 + kFld buf (kBase buf pos) j 40 - 1) / 4096 <
        kFld buf (kBase buf pos) i 16 / 4096 := by
    intro i j hi hj hlt
    have h := kimg_pair_rc0 buf pos n i j hacc hi hj hlt
    unfold elf_checked_kimg_pair_rc_typed at h
    have c := (kdite_ok (by decide) h).1
    simp only [Bool.and_eq_true, decide_eq_true_eq, not_and, Int.not_le] at c
    omega
  refine .intro hne ?_
  intro a b ha1 ha2 hb1 hb2
  rcases Int.lt_or_gt_of_ne hne with hlt | hgt
  . have h := key i j hi hj hlt
    omega
  . have h := key j i hj hi hgt
    omega

/-- File-backed `PF_R|PF_X` entry: `e_entry` lies in `[p_vaddr, p_vaddr + p_filesz)` of a PT_LOAD whose
    `p_flags` is exactly `5` (`PF_R|PF_X`, never `PF_W`, never execute-only `PF_X`). -/
theorem elf64_kernel_entry_file_backed_exec (buf : List Int) (pos n : Int)
    (hacc : elf_checked_elf64_validate_kernel_image_typed buf pos n >= 0) :
    exists i : Int, kLoad buf pos i /\ elf_checked_kimg_u32_typed buf (kBase buf pos) i 4 = 5 /\
      kFld buf (kBase buf pos) i 16 <= kEntry buf pos /\
      kEntry buf pos < kFld buf (kBase buf pos) i 16 + kFld buf (kBase buf pos) i 32 /\
      kFld buf (kBase buf pos) i 32 <= kFld buf (kBase buf pos) i 40 := by
  cases (kimg_scan_all buf pos n hacc).2 with
  | intro k hk =>
  have hk0 := hk.1
  have hk1 := hk.2.1
  have he := hk.2.2
  unfold elf_checked_kimg_entry_in_p_typed at he
  have hl := (kand_true he).1
  replace he := (kand_true he).2
  have hr := (kand_true he).1
  replace he := (kand_true he).2
  have hx := (kand_true he).1
  replace he := (kand_true he).2
  have hload : kLoad buf pos k := .intro hk0 (.intro hk1 hl)
  rw [kimg_bit1_spec] at hx
  rw [kimg_bit4_spec] at hr
  have hwx := elf64_kernel_load_wx buf pos n k hacc hload
  dsimp only at hwx
  have hx' := of_decide_eq_true hx
  have hr' := of_decide_eq_true hr
  have hpf : elf_checked_kimg_u32_typed buf (kBase buf pos) k 4 = 5 := by
    have hw : Not (elf_checked_kimg_u32_typed buf (kBase buf pos) k 4 / 2 % 2 = 1) :=
      fun hw => hwx.2.2 (.intro hw hx')
    omega
  have hs := (kimg_in_span_spec _ _ _ _ _ _ (kimg_read_u32_limb buf (pos + 24))
    (kimg_u32_limb _ _ _ _) (kimg_u32_limb _ _ _ _)).1 he
  refine .intro k (.intro hload (.intro hpf (.intro ?_ (.intro ?_
    (elf64_kernel_load_filesz_le_memsz buf pos n k hacc hload).2))))
  . unfold kEntry kFld; exact hs.1
  . unfold kEntry kFld; exact hs.2

/-! ## Section 6: Kernel Image Profile Concrete End-to-End Witnesses -/

/-- `k` little-endian bytes of `x`. -/
private def kle (k x : Nat) : List Int := (List.range k).map (fun b => Int.ofNat (x / 256 ^ b % 256))

/-- 64-byte LE `ET_EXEC` Elf64_Ehdr with `e_phoff = 64`, no section headers. -/
private def kEh (mach entry phnum : Nat) : List Int :=
  [127, 69, 76, 70, 2, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0] ++ kle 2 2 ++ kle 2 mach ++ kle 4 1 ++ kle 8 entry ++
  kle 8 64 ++ kle 8 0 ++ kle 4 0 ++ kle 2 64 ++ kle 2 56 ++ kle 2 phnum ++ kle 2 0 ++ kle 2 0 ++ kle 2 0

/-- 56-byte LE Elf64_Phdr of type `ty` with full 64-bit fields. -/
private def kPhT (ty fl off va pa fsz msz al : Nat) : List Int :=
  kle 4 ty ++ kle 4 fl ++ kle 8 off ++ kle 8 va ++ kle 8 pa ++ kle 8 fsz ++ kle 8 msz ++ kle 8 al

/-- 56-byte LE `PT_LOAD` Elf64_Phdr with full 64-bit fields. -/
private def kPh (fl off va pa fsz msz al : Nat) : List Int := kPhT 1 fl off va pa fsz msz al

/-- `elf64-validate-kernel-image` over the whole image `buf[0..n)`. -/
private def kV (buf : List Int) (n : Int) : Int := elf_checked_elf64_validate_kernel_image_typed buf 0 n

/-- 16 code bytes (`hlt`). -/
private def kCode : List Int := List.replicate 16 244

/-- Kernel image with `k` (1..3) PT_LOADs: RX `[va, va+n)` aligned to `al`, RW `.bss` page `va+0x1000`,
    R page `va+0x3000`. -/
private def kImgA (mach k va pa al : Nat) : List Int :=
  let n := 64 + 56 * k + 16
  let s0 := kPh 5 0 va pa n n al
  let s1 := kPh 6 0 (va + 4096) (pa + 4096) 0 8192 4096
  let s2 := kPh 4 0 (va + 12288) (pa + 12288) 64 64 4096
  kEh mach (va + 64 + 56 * k) k ++ (if k = 1 then s0 else if k = 2 then s0 ++ s1 else s0 ++ s1 ++ s2) ++ kCode

/-- `kImgA` with a 2 MiB RX `p_align`. -/
private def kImg (mach k va pa : Nat) : List Int := kImgA mach k va pa 2097152

private def kHi : Nat := 18446744071562067968

/-- Positive x86-64 kernel images with 1, 2, and 3 PT_LOADs (RX text, RW bss, R data) in the high half
    (`0xffffffff80000000`, PA 16 MiB) and the low half (`0x200000`) are accepted with `n`. -/
theorem witness_kernel_positive_x86_64 :
    kV (kImg 62 1 kHi 16777216) 136 = 136 /\
    kV (kImg 62 2 kHi 16777216) 192 = 192 /\
    kV (kImg 62 3 kHi 16777216) 248 = 248 /\
    kV (kImg 62 1 2097152 2097152) 136 = 136 /\
    kV (kImg 62 2 2097152 2097152) 192 = 192 /\
    kV (kImg 62 3 2097152 2097152) 248 = 248 := by
  decide +kernel

/-- Positive AArch64 kernel images with 1, 2, and 3 PT_LOADs in the high half (`0xffffffff80000000`, 2 MiB
    `p_align`) and the low half (`0x40080000`, PA `0x40080000`, 64 KiB and 4 KiB `p_align`) are accepted with `n`;
    the same low-half text with a 2 MiB `p_align` (`0x40080000 % 2 MiB != 0`) is rejected with `-8`. -/
theorem witness_kernel_positive_aarch64 :
    kV (kImg 183 1 kHi 1074266112) 136 = 136 /\
    kV (kImg 183 2 kHi 1074266112) 192 = 192 /\
    kV (kImg 183 3 kHi 1074266112) 248 = 248 /\
    kV (kImgA 183 1 1074266112 1074266112 65536) 136 = 136 /\
    kV (kImgA 183 2 1074266112 1074266112 65536) 192 = 192 /\
    kV (kImgA 183 3 1074266112 1074266112 4096) 248 = 248 /\
    kV (kImg 183 1 1074266112 1074266112) 136 = -8 := by
  decide +kernel

/-- Image from an explicit `e_entry` and PHDR list (`n = 64 + 56 * len + 16`). -/
private def kImgS (mach entry : Nat) (segs : List (List Int)) : List Int :=
  kEh mach entry segs.length ++ segs.flatten ++ kCode

/-- Valid x86-64 high-half RX segment `[kHi, kHi + 192)` (PA 16 MiB) for 2-PHDR images. -/
private def kRX : List Int := kPh 5 0 kHi 16777216 192 192 2097152

/-- x86-64 2-PHDR image (`n = 192`) with valid RX segment, entry `kHi + 176`, and second PT_LOAD `s`. -/
private def kTwo (s : List Int) : List Int := kImgS 62 (kHi + 176) [kRX, s]

/-- Non-PT_LOAD headers are ignored like real kernel loaders: a `PT_NOTE` and a `PT_GNU_STACK` flanking the
    RX PT_LOAD are accepted, and the same image prefixed by 7 bytes validates at `pos = 7`. -/
theorem witness_kernel_positive_flanked_and_pos :
    kV (kImgS 62 (kHi + 232) [kPhT 4 4 232 0 0 16 16 4, kPh 5 0 kHi 16777216 248 248 2097152,
      kPhT 1685382481 6 0 0 0 0 0 16]) 248 = 248 /\
    elf_checked_elf64_validate_kernel_image_typed (List.replicate 7 0 ++ kImg 62 2 kHi 16777216) 7 192 = 192 /\
    elf_checked_elf64_validate_kernel_image_typed (List.replicate 7 0 ++ kImg 62 2 kHi 16777216 ++ [0]) 7 192 = 192 /\
    elf_checked_elf64_validate_kernel_image_typed (List.replicate 7 0 ++ kImg 62 2 kHi 16777216) 6 193 = -2 := by
  decide +kernel

/-- `PF_W|PF_X` (`7`, `3`) and unknown `p_flags > 7` PT_LOADs are rejected with `-9`. -/
theorem witness_kernel_neg_wx_flags :
    kV (kImgS 62 (kHi + 120) [kPh 7 0 kHi 16777216 136 136 4096]) 136 = -9 /\
    kV (kTwo (kPh 3 0 (kHi + 4096) 16781312 0 4096 4096)) 192 = -9 /\
    kV (kTwo (kPh 13 0 (kHi + 4096) 16781312 0 4096 4096)) 192 = -9 := by
  decide +kernel

/-- An RW PT_LOAD sharing a 4 KiB virtual page with the RX PT_LOAD is rejected with `-14`. -/
theorem witness_kernel_neg_shared_va_page :
    kV (kTwo (kPh 6 64 (kHi + 64) 16781376 0 4096 4096)) 192 = -14 /\
    kV (kTwo (kPh 6 0 (kHi - 4096) 16781312 0 4097 4096)) 192 = -14 := by
  decide +kernel

/-- Two VA-disjoint PT_LOADs sharing a 4 KiB physical (`p_paddr`) page are rejected with `-15`. -/
theorem witness_kernel_neg_shared_pa_page :
    kV (kTwo (kPh 6 0 (kHi + 4096) 16777216 0 4096 4096)) 192 = -15 /\
    kV (kTwo (kPh 6 0 (kHi + 8192) 16773120 0 4097 4096)) 192 = -15 := by
  decide +kernel

/-- Page-rounded VA (`-10`) and PA (`-12`) spans wrapping past `2^64` are rejected. -/
theorem witness_kernel_neg_va_pa_wraparound :
    kV (kTwo (kPh 6 0 18446744073709547520 16781312 0 8192 4096)) 192 = -10 /\
    kV (kTwo (kPh 6 0 (kHi + 4096) 18446744073709547520 0 8192 4096)) 192 = -12 := by
  decide +kernel

/-- x86-64 hole crossing at `2^47`, VA page 0, and below-`0xffff800000000000` spans are rejected with `-11`;
    AArch64 hole crossing at `2^48` is rejected while its `2^47`-crossing low span is accepted. -/
theorem witness_kernel_neg_canonical_hole :
    kV (kTwo (kPh 6 0 140737488351232 16781312 0 8192 4096)) 192 = -11 /\
    kV (kTwo (kPh 6 0 0 16781312 0 4096 4096)) 192 = -11 /\
    kV (kTwo (kPh 6 0 18446603336221192192 16781312 0 4096 4096)) 192 = -11 /\
    kV (kImgS 183 (kHi + 176) [kPh 5 0 kHi 1074266112 192 192 4096,
      kPh 6 0 281474976706560 1074270208 0 8192 4096]) 192 = -11 /\
    kV (kImgS 183 (kHi + 176) [kPh 5 0 kHi 1074266112 192 192 4096,
      kPh 6 0 140737488351232 1074270208 0 8192 4096]) 192 = 192 := by
  decide +kernel

/-- x86-64 PA spans above `2^47` or on page 0 are rejected with `-13`; AArch64 accepts PA below `2^48`. -/
theorem witness_kernel_neg_low_pa :
    kV (kTwo (kPh 6 0 (kHi + 4096) 140737488351232 0 8192 4096)) 192 = -13 /\
    kV (kTwo (kPh 6 0 (kHi + 4096) 0 0 4096 4096)) 192 = -13 /\
    kV (kImgS 183 (kHi + 176) [kPh 5 0 kHi 1074266112 192 192 4096,
      kPh 6 0 (kHi + 4096) 140737488351232 0 8192 4096]) 192 = 192 := by
  decide +kernel

/-- `p_offset % 4096 != p_vaddr % 4096`, non-pow2 `p_align`, `p_align < 4096`, and `p_align >= 2^32` give `-8`;
    so do `p_offset % p_align != p_vaddr % p_align` with matching 4 KiB offsets (2 MiB `p_align`, `p_offset = 0`,
    `p_vaddr = 0x201000` or `0xffffffff80001000`) and `p_paddr % 4096 != p_vaddr % 4096`
    (`p_vaddr = 0xffffffff80001000` or `0xffffffff800010c0`, `p_paddr = 0x1001800`); matching nonzero page
    offsets (`0xc0` in `p_offset`, `p_vaddr`, and `p_paddr`) are accepted. -/
theorem witness_kernel_neg_alignment :
    kV (kImgS 62 2101368 [kPh 5 0 2101248 2101248 136 136 2097152]) 136 = -8 /\
    kV (kTwo (kPh 6 0 (kHi + 4096) 16781312 0 4096 2097152)) 192 = -8 /\
    kV (kTwo (kPh 6 0 (kHi + 4096) 16783360 0 4096 4096)) 192 = -8 /\
    kV (kTwo (kPh 6 192 (kHi + 4288) 16783360 0 4096 4096)) 192 = -8 /\
    kV (kTwo (kPh 6 192 (kHi + 4288) 16785600 0 4096 4096)) 192 = 192 /\
    kV (kTwo (kPh 6 1 (kHi + 4096) 16781312 0 4096 4096)) 192 = -8 /\
    kV (kTwo (kPh 6 0 (kHi + 4096) 16781312 0 4096 12288)) 192 = -8 /\
    kV (kTwo (kPh 6 0 (kHi + 4096) 16781312 0 4096 2048)) 192 = -8 /\
    kV (kTwo (kPh 6 0 (kHi + 4096) 16781312 0 4096 4294967296)) 192 = -8 := by
  decide +kernel

/-- `p_filesz > p_memsz` and `p_memsz = 0` give `-6`; file ranges past `n` (incl. high limbs) give `-7`;
    an empty range ending exactly at `n` is accepted. -/
theorem witness_kernel_neg_filesz_memsz_file_range :
    kV (kTwo (kPh 6 0 (kHi + 4096) 16781312 2 1 4096)) 192 = -6 /\
    kV (kTwo (kPh 6 0 (kHi + 4096) 16781312 0 0 4096)) 192 = -6 /\
    kV (kTwo (kPh 6 0 (kHi + 4096) 16781312 4294967296 4294967297 4096)) 192 = -7 /\
    kV (kTwo (kPh 6 0 (kHi + 4096) 16781312 193 4096 4096)) 192 = -7 /\
    kV (kTwo (kPh 6 4294967296 (kHi + 4096) 16781312 0 4096 4096)) 192 = -7 /\
    kV (kTwo (kPh 6 192 (kHi + 4288) 16781504 0 4096 4096)) 192 = 192 := by
  decide +kernel

/-- Carry-folded file range: `p_offset = 0x0fffffffffffffff` with `p_filesz = 1` or `2^32 - 1` (the low-limb
    carry lifts `shi` to `2^28`, where an unfolded sum would reach `2^60`) and `p_offset = 2^32 - 1` with
    `p_filesz = 1` (a dropped carry would wrap the sum to `0`) are rejected with `-7`. -/
theorem witness_kernel_neg_file_range_carry :
    kV (kTwo (kPh 6 1152921504606846975 (kHi + 4096) 16781312 1 4096 4096)) 192 = -7 /\
    kV (kTwo (kPh 6 1152921504606846975 (kHi + 4096) 16781312 4294967295 4294967295 4096)) 192 = -7 /\
    kV (kTwo (kPh 6 4294967295 (kHi + 8191) 16785407 1 4096 4096)) 192 = -7 := by
  decide +kernel

/-- Entry in a non-executable PT_LOAD, in execute-only (`PF_X`, `p_flags = 1`) text, in the bss tail past
    `p_filesz`, below `p_vaddr`, or with a differing high limb is rejected with `-16`; the last file-backed byte
    is accepted. -/
theorem witness_kernel_neg_entry :
    kV (kImgS 62 (kHi + 176) [kPh 1 0 kHi 16777216 192 192 2097152,
      kPh 6 0 (kHi + 4096) 16781312 0 4096 4096]) 192 = -16 /\
    kV (kImgS 62 (kHi + 120) [kPh 1 0 kHi 16777216 136 136 2097152]) 136 = -16 /\
    kV (kImgS 62 (kHi + 4096) [kRX,
      kPh 6 0 (kHi + 4096) 16781312 64 4096 4096]) 192 = -16 /\
    kV (kImgS 62 (kHi + 192) [kPh 5 0 kHi 16777216 192 4096 4096,
      kPh 6 0 (kHi + 4096) 16781312 0 4096 4096]) 192 = -16 /\
    kV (kImgS 62 (kHi - 1) [kRX,
      kPh 6 0 (kHi + 4096) 16781312 0 4096 4096]) 192 = -16 /\
    kV (kImgS 62 (kHi + 191) [kRX,
      kPh 6 0 (kHi + 4096) 16781312 0 4096 4096]) 192 = 192 /\
    kV (kImgS 62 (kHi + 4294967296) [kRX,
      kPh 6 0 (kHi + 4096) 16781312 0 4096 4096]) 192 = -16 := by
  decide +kernel

/-- Header gates: OOB span `-1`, truncated or big-endian ident `-2`, `ET_DYN`/RISC-V/version `-3`,
    `e_phentsize`/`e_phnum`/`e_ehsize` `-4`, and `e_phoff` high limb or OOB PHDR table `-5`. -/
theorem witness_kernel_neg_ehdr :
    kV (kImg 62 1 kHi 16777216) 137 = -1 /\
    kV (kImg 62 1 kHi 16777216) 63 = -2 /\
    kV (elf_checked_put_u8_typed (kImg 62 1 kHi 16777216) 5 2) 136 = -2 /\
    kV (elf_checked_put_u8_typed (kImg 62 1 kHi 16777216) 16 3) 136 = -3 /\
    kV (kImg 243 1 kHi 16777216) 136 = -3 /\
    kV (elf_checked_put_u8_typed (kImg 62 1 kHi 16777216) 20 2) 136 = -3 /\
    kV (elf_checked_put_u8_typed (kImg 62 1 kHi 16777216) 54 48) 136 = -4 /\
    kV (elf_checked_put_u8_typed (kImg 62 1 kHi 16777216) 56 0) 136 = -4 /\
    kV (elf_checked_put_u8_typed (kImg 62 1 kHi 16777216) 56 65) 136 = -4 /\
    kV (elf_checked_put_u8_typed (kImg 62 1 kHi 16777216) 36 1) 136 = -5 /\
    kV (elf_checked_put_u8_typed (kImg 62 1 kHi 16777216) 56 2) 136 = -5 /\
    kV (elf_checked_put_u8_typed (kImg 62 1 kHi 16777216) 52 60) 136 = -4 := by
  decide +kernel

/-! ## Section 7: Boxed `AVal` Runtime Root Correspondence (`elf64-validate-kernel-image`)

Every guarded `AVal` function on the kernel-image path is shown equal to its typed counterpart for in-range
arguments, bottom-up from `get-u8` to the fuel-indexed `kimg-pair-scan`, `kimg-phdr-rc`, and `kimg-scan` loops,
ending in `elf64_kernel_boxed_root_eq_typed` for the extracted boxed root. -/

private theorem kin61 {v : Int} (h1 : -1152921504606846976 <= v) (h2 : v <= 1152921504606846975) :
    aIn61 (AVal.int v) = true := by
  simp only [aIn61, decide_eq_true_eq]; exact .intro h1 h2

private theorem kret61 {v : Int} (h1 : -1152921504606846976 <= v) (h2 : v <= 1152921504606846975) :
    aRet61 (AVal.int v) = AVal.int v := by
  simp only [aRet61, kin61 h1 h2, ite_true]

private theorem bkadd (a b : Int) : aAdd (AVal.int a) (AVal.int b) = AVal.int (a + b) := rfl
private theorem bksub (a b : Int) : aSub (AVal.int a) (AVal.int b) = AVal.int (a - b) := rfl
private theorem bkmul (a b : Int) : aMul (AVal.int a) (AVal.int b) = AVal.int (a * b) := rfl
private theorem bklt (a b : Int) : aLt (AVal.int a) (AVal.int b) = aBool (decide (a < b)) := rfl
private theorem bkgt (a b : Int) : aGt (AVal.int a) (AVal.int b) = aBool (decide (a > b)) := rfl
private theorem bkle (a b : Int) : aLe (AVal.int a) (AVal.int b) = aBool (decide (a <= b)) := rfl
private theorem bkge (a b : Int) : aGe (AVal.int a) (AVal.int b) = aBool (decide (a >= b)) := rfl
private theorem bkeq (a b : Int) : aNumEq (AVal.int a) (AVal.int b) = aBool (decide (a = b)) := rfl
private theorem bknot (b : Bool) : aNot (aBool b) = aBool (!b) := by cases b <;> rfl
private theorem bknil : AVal.nil = aBool false := rfl
private theorem bkdiv (a b : Int) (hb : Ne b 0) : aDiv (AVal.int a) (AVal.int b) = AVal.int (Int.fdiv a b) := by
  simp only [aDiv, beq_iff_eq, hb, ite_false]
private theorem bkmod (a b : Int) (hb : Ne b 0) : aMod (AVal.int a) (AVal.int b) = AVal.int (Int.fmod a b) := by
  simp only [aMod, beq_iff_eq, hb, ite_false]

private theorem kite_cond {α : Type} (b : Bool) (x y : α) : (if b = true then x else y) = cond b x y := by
  cases b <;> rfl
private theorem kcond_bool (c x y : Bool) : cond c (aBool x) (aBool y) = aBool (cond c x y) := by
  cases c <;> rfl
private theorem kcond_int (c : Bool) (x y : Int) : cond c (AVal.int x) (AVal.int y) = AVal.int (cond c x y) := by
  cases c <;> rfl
private theorem kdite_cond {α : Type} (p : Prop) [Decidable p] (x y : α) :
    (if _h : p then x else y) = cond (decide p) x y := by
  by_cases h : p <;> simp [h]
private theorem ktruth_nil : aTruth AVal.nil = false := rfl
private theorem kret_cond (c : Bool) (x y : AVal) : aRet61 (cond c x y) = cond c (aRet61 x) (aRet61 y) := by
  cases c <;> rfl
private theorem kcond_self (a b : Bool) : cond a a b = (a || b) := by cases a <;> rfl
private theorem kcond_and (a b : Bool) : cond a b false = (a && b) := by cases a <;> rfl
private theorem kcond_or (a b : Bool) : cond a true b = (a || b) := by cases a <;> rfl
private theorem kdec_bool (b : Bool) : decide (b = true) = b := by cases b <;> rfl

private theorem bx_check_span [AValModel] (n pos k : Int) (h1 : -1152921504606846976 <= n) (h2 : n <= 1152921504606846975)
    (h3 : -1152921504606846976 <= pos) (h4 : pos <= 1152921504606846975)
    (h5 : -1152921504606846976 <= k) (h6 : k <= 1152921504606846975) :
    elf_checked_check_span (AVal.int n) (AVal.int pos) (AVal.int k) =
      aBool (elf_checked_check_span_typed n pos k) := by
  unfold elf_checked_check_span elf_checked_check_span_typed
  simp only [kin61 h1 h2, kin61 h3 h4, kin61 h5 h6, aGuard, ite_true, aGe, aLe, aSub, aTruth_aBool]
  by_cases c1 : n >= 0 <;> by_cases c2 : pos >= 0 <;> by_cases c3 : pos <= n <;>
    by_cases c4 : k >= 0 <;> simp [c1, c2, c3, c4]

private theorem bx_get_u8 [AValModel] (buf : List Int) (i : Int) (h1 : -1152921504606846976 <= i) (h2 : i <= 1152921504606846975) :
    elf_checked_get_u8 (AVal.u8vec buf) (AVal.int i) = AVal.int (elf_checked_get_u8_typed buf i) := by
  have hb := alien_u8Ref_bounds buf i
  unfold elf_checked_get_u8 elf_checked_get_u8_typed
  simp only [aIsU8Vec, aGuardTy, kin61 h1 h2, aGuard, ite_true, aGe, aLt, aU8VecLen, aTruth_aBool,
    Int.ofNat_eq_natCast, aU8VecLenTyped]
  by_cases c1 : i >= 0
  . by_cases c2 : i < (buf.length : Int)
    . have href : aU8VecRef (AVal.u8vec buf) (AVal.int i) = AVal.int (aU8VecRefTyped buf i) := by
        have hlt : i.toNat < buf.length := by omega
        unfold aU8VecRef aU8VecRefTyped
        simp only [show Not (i < 0) by omega, ite_false, List.getElem?_eq_getElem hlt, Option.getD_some]
      simp only [c1, c2, decide_true, Bool.and_self, ite_true, reduceDIte, href]
      exact kret61 (by omega) (by omega)
    . simp only [c1, c2, decide_true, decide_false, Bool.and_false, Bool.false_eq_true, reduceDIte]
      exact kret61 (by omega) (by omega)
  . simp only [c1, decide_false, Bool.false_and, Bool.false_eq_true, ite_false, reduceDIte]
    exact kret61 (by omega) (by omega)


private theorem bx_read_u16 [AValModel] (buf : List Int) (off : Int) (h1 : -1152921504606846976 <= off)
    (h2 : off + 1 <= 1152921504606846975) :
    elf_checked_read_u16 (AVal.u8vec buf) (AVal.int off) AVal.nil =
      AVal.int (elf_checked_read_u16_typed buf off false) := by
  have b0 := alien_u8Ref_bounds buf off
  unfold elf_checked_read_u16 elf_checked_read_u16_typed
  simp (disch := omega) only [aIsU8Vec, aGuardTy, kin61, aGuard, ite_true, aAdd, bx_get_u8, aMul, aTruth,
    Bool.false_eq_true, ite_false, reduceDIte]
  have := get_u8_in_byte_range buf off; have := get_u8_in_byte_range buf (off + 1)
  exact kret61 (by omega) (by omega)


private theorem bx_read_u32 [AValModel] (buf : List Int) (off : Int) (h1 : -1152921504606846976 <= off)
    (h2 : off + 3 <= 1152921504606846975) :
    elf_checked_read_u32 (AVal.u8vec buf) (AVal.int off) AVal.nil =
      AVal.int (elf_checked_read_u32_typed buf off false) := by
  unfold elf_checked_read_u32 elf_checked_read_u32_typed
  simp (disch := omega) only [aIsU8Vec, aGuardTy, kin61, aGuard, ite_true, aAdd, bx_get_u8, aMul, aTruth,
    Bool.false_eq_true, ite_false, reduceDIte]
  have := get_u8_in_byte_range buf off; have := get_u8_in_byte_range buf (off + 1)
  have := get_u8_in_byte_range buf (off + 2); have := get_u8_in_byte_range buf (off + 3)
  exact kret61 (by omega) (by omega)

private theorem bx_ident_ok [AValModel] (buf : List Int) (pos : Int) (h1 : -1152921504606846976 <= pos)
    (h2 : pos + 15 <= 1152921504606846975) :
    elf_checked_ident_ok_p (AVal.u8vec buf) (AVal.int pos) AVal.nil =
      aBool (elf_checked_ident_ok_p_typed buf pos false) := by
  unfold elf_checked_ident_ok_p elf_checked_ident_ok_p_typed
  simp only [kite_cond, kdite_cond, aGuard, aGuardTy, aIsU8Vec]
  simp (disch := omega) only [kin61, Bool.cond_true, bkadd, ktruth_nil, Bool.cond_false, bx_get_u8, bkeq,
    aTruth_aBool]
  simp only [bknil, kcond_bool, kcond_int, kcond_and, decide_false, Bool.false_eq_true, Bool.cond_false, reduceIte]

private theorem bx_machine_ok [AValModel] (m : Int) (h1 : -1152921504606846976 <= m) (h2 : m <= 1152921504606846975) :
    elf_checked_kimg_machine_ok_p (AVal.int m) = aBool (elf_checked_kimg_machine_ok_p_typed m) := by
  unfold elf_checked_kimg_machine_ok_p elf_checked_kimg_machine_ok_p_typed
  simp only [kin61 h1 h2, aGuard, ite_true, aNumEq, aTruth_aBool]
  by_cases c : m = 62 <;> simp [c]

private theorem bx_bit_set [AValModel] (m b : Int) (h1 : -1152921504606846976 <= m) (h2 : m <= 1152921504606846975)
    (hb : b = 1 \/ b = 2 \/ b = 4) :
    elf_checked_bit_set_p (AVal.int m) (AVal.int b) = aBool (elf_checked_bit_set_p_typed m b) := by
  unfold elf_checked_bit_set_p elf_checked_bit_set_p_typed
  simp only [kin61 h1 h2, aGuard, ite_true]
  rcases hb with hb | hb | hb <;> subst hb <;> simp [aCaseHit, aMod, aDiv, aNumEq]

private theorem bx_pow2 [AValModel] (x : Int) (h1 : -1152921504606846976 <= x) (h2 : x <= 1152921504606846975) :
    elf_checked_elf64_pow2_p (AVal.int x) = aBool (elf_checked_elf64_pow2_p_typed x) := by
  unfold elf_checked_elf64_pow2_p elf_checked_elf64_pow2_p_typed elf_checked_max_fixnum
  simp only [kite_cond, kdite_cond, aGuard]
  simp (disch := omega) only [kin61, Bool.cond_true, bkgt, bkle, aTruth_aBool, kret61, elf_checked_max_fixnum_typed]
  by_cases c1 : x > 0
  . have hf1 : aIsFix x = true := by simp only [aIsFix, aFxHalf, decide_eq_true_eq]; omega
    have hf2 : aIsFix 1 = true := by decide
    have hs : aFxSubInt x 1 = x - 1 := by
      simp only [aFxSubInt, aFxWrap_eq_self x (by omega) (by omega), aFxWrap_eq_self 1 (by omega) (by omega),
        aFxWrap_eq_self (x - 1) (by omega) (by omega)]
    have hf3 : aIsFix (aFxSubInt x 1) = true := by
      rw [hs]; simp only [aIsFix, aFxHalf, decide_eq_true_eq]; omega
    simp only [c1, decide_true, Bool.cond_true, h2, aFxSub, hf1, hf2, Bool.and_self, reduceIte, aFxAnd, hf3,
      bkeq, bknil, kcond_bool]
  . simp only [c1, decide_false, Bool.cond_false, bknil]

private theorem u32_rng (buf : List Int) (off : Int) :
    0 <= elf_checked_read_u32_typed buf off false /\ elf_checked_read_u32_typed buf off false < 4294967296 :=
  kimg_read_u32_limb buf off

private theorem u16_rng (buf : List Int) (off : Int) :
    0 <= elf_checked_read_u16_typed buf off false /\ elf_checked_read_u16_typed buf off false < 65536 := by
  unfold elf_checked_read_u16_typed
  have := get_u8_in_byte_range buf off; have := get_u8_in_byte_range buf (off + 1)
  simp only [Bool.false_eq_true, reduceDIte]; omega

private theorem ku32_rng (buf : List Int) (base i fo : Int) :
    0 <= elf_checked_kimg_u32_typed buf base i fo /\ elf_checked_kimg_u32_typed buf base i fo < 4294967296 :=
  kimg_u32_limb buf base i fo

private theorem bx_kimg_u32 [AValModel] (buf : List Int) (base i fo : Int) (hb0 : 0 <= base)
    (hb1 : base <= 576460752303423488) (hi0 : 0 <= i) (hi1 : i <= 64) (hf0 : 0 <= fo) (hf1 : fo <= 52) :
    elf_checked_kimg_u32 (AVal.u8vec buf) (AVal.int base) (AVal.int i) (AVal.int fo) =
      AVal.int (elf_checked_kimg_u32_typed buf base i fo) := by
  unfold elf_checked_kimg_u32 elf_checked_kimg_u32_typed
  simp only [kite_cond, aGuard, aGuardTy, aIsU8Vec]
  simp (disch := omega) only [kin61, Bool.cond_true, bkadd, bkmul, bx_read_u32, reduceIte]
  have := u32_rng buf (base + i * 56 + fo)
  exact kret61 (by omega) (by omega)

private theorem bx_kimg_page [AValModel] (hi lo : Int) (h1 : 0 <= hi) (h2 : hi < 4294967296) (h3 : 0 <= lo)
    (h4 : lo < 4294967296) :
    elf_checked_kimg_page (AVal.int hi) (AVal.int lo) = AVal.int (elf_checked_kimg_page_typed hi lo) := by
  unfold elf_checked_kimg_page elf_checked_kimg_page_typed
  simp only [kite_cond, aGuard]
  simp (disch := omega) only [kin61, Bool.cond_true, bkadd, bkmul, bkdiv]
  exact kret61 (by simp only [alien_fdiv_pos_eq _ 4096 (by omega)]; omega)
    (by simp only [alien_fdiv_pos_eq _ 4096 (by omega)]; omega)

private theorem bx_kimg_last_page [AValModel] (ahi alo mhi mlo : Int) (h1 : 0 <= ahi) (h2 : ahi < 4294967296)
    (h3 : 0 <= alo) (h4 : alo < 4294967296) (h5 : 0 <= mhi) (h6 : mhi < 4294967296) (h7 : 0 <= mlo)
    (h8 : mlo < 4294967296) :
    elf_checked_kimg_last_page (AVal.int ahi) (AVal.int alo) (AVal.int mhi) (AVal.int mlo) =
      AVal.int (elf_checked_kimg_last_page_typed ahi alo mhi mlo) := by
  unfold elf_checked_kimg_last_page elf_checked_kimg_last_page_typed
  simp only [kite_cond, aGuard]
  simp (disch := omega) only [kin61, Bool.cond_true, bkadd, bksub, bkmul, bkdiv]
  exact kret61 (by simp only [alien_fdiv_pos_eq _ 4096 (by omega)]; omega)
    (by simp only [alien_fdiv_pos_eq _ 4096 (by omega)]; omega)

private theorem bx_kimg_le [AValModel] (a b c d : Int) (h1 : -1152921504606846976 <= a) (h2 : a <= 1152921504606846975)
    (h3 : -1152921504606846976 <= b) (h4 : b <= 1152921504606846975) (h5 : -1152921504606846976 <= c)
    (h6 : c <= 1152921504606846975) (h7 : -1152921504606846976 <= d) (h8 : d <= 1152921504606846975) :
    elf_checked_kimg_le_p (AVal.int a) (AVal.int b) (AVal.int c) (AVal.int d) =
      aBool (elf_checked_kimg_le_p_typed a b c d) := by
  unfold elf_checked_kimg_le_p elf_checked_kimg_le_p_typed
  simp only [kite_cond, aGuard]
  simp (disch := omega) only [kin61, Bool.cond_true, bklt, bkle, bkeq, aTruth_aBool]
  simp only [bknil, kcond_bool, kcond_self, kcond_and]

private theorem bx_kimg_file_in [AValModel] (n ohi olo fhi flo : Int) (h1 : -1152921504606846976 <= n)
    (h2 : n <= 1152921504606846975) (h3 : 0 <= ohi) (h4 : ohi < 4294967296) (h5 : 0 <= olo) (h6 : olo < 4294967296)
    (h7 : 0 <= fhi) (h8 : fhi < 4294967296) (h9 : 0 <= flo) (h10 : flo < 4294967296) :
    elf_checked_kimg_file_in_p (AVal.int n) (AVal.int ohi) (AVal.int olo) (AVal.int fhi) (AVal.int flo) =
      aBool (elf_checked_kimg_file_in_p_typed n ohi olo fhi flo) := by
  unfold elf_checked_kimg_file_in_p elf_checked_kimg_file_in_p_typed
  simp only [kite_cond, aGuard]
  simp (disch := omega) only [kin61, Bool.cond_true, bkadd, bkmul, bkdiv, bkmod, bklt, bkle, aTruth_aBool]
  simp only [bknil, kcond_bool, kcond_and]

private theorem bx_kimg_in_span [AValModel] (ehi elo vhi vlo fhi flo : Int) (h1 : 0 <= ehi) (h2 : ehi < 4294967296)
    (h3 : 0 <= elo) (h4 : elo < 4294967296) (h5 : 0 <= vhi) (h6 : vhi < 4294967296) (h7 : 0 <= vlo)
    (h8 : vlo < 4294967296) (h9 : 0 <= fhi) (h10 : fhi < 4294967296) (h11 : 0 <= flo) (h12 : flo < 4294967296) :
    elf_checked_kimg_in_span_p (AVal.int ehi) (AVal.int elo) (AVal.int vhi) (AVal.int vlo) (AVal.int fhi)
      (AVal.int flo) = aBool (elf_checked_kimg_in_span_p_typed ehi elo vhi vlo fhi flo) := by
  unfold elf_checked_kimg_in_span_p elf_checked_kimg_in_span_p_typed
  simp only [kite_cond, kdite_cond, aGuard]
  simp (disch := omega) only [kin61, Bool.cond_true, bkadd, bksub, bklt, bkle, bkge, bkeq, aTruth_aBool]
  by_cases hd : elo - vlo < 0
  . simp only [hd, decide_true, Bool.cond_true, bkadd, bksub, bkge, bklt, bkeq, aTruth_aBool, bknil, kcond_bool,
      kcond_self, kcond_and, kcond_or]
  . simp only [hd, decide_false, Bool.cond_false, bkge, bklt, bkeq, aTruth_aBool, bknil, kcond_bool,
      kcond_self, kcond_and, kcond_or]

private theorem bx_kimg_consts [AValModel] (m : Int) (h1 : -1152921504606846976 <= m) (h2 : m <= 1152921504606846975) :
    elf_checked_kimg_low_max_page (AVal.int m) = AVal.int (elf_checked_kimg_low_max_page_typed m) /\
    elf_checked_kimg_high_min_page (AVal.int m) = AVal.int (elf_checked_kimg_high_min_page_typed m) /\
    elf_checked_kimg_max_page = AVal.int elf_checked_kimg_max_page_typed := by
  unfold elf_checked_kimg_low_max_page elf_checked_kimg_low_max_page_typed elf_checked_kimg_high_min_page
    elf_checked_kimg_high_min_page_typed elf_checked_kimg_max_page elf_checked_kimg_max_page_typed
  simp only [kite_cond, kdite_cond, aGuard]
  simp (disch := omega) only [kin61, Bool.cond_true, bkeq, aTruth_aBool, kret_cond, kret61]
  simp only [kcond_int, and_self]

private theorem bx_kimg_load_file_rc [AValModel] (n pf ohi olo vlo plo fhi flo mhi mlo ahi alo : Int)
    (hn1 : -1152921504606846976 <= n) (hn2 : n <= 1152921504606846975)
    (h1 : 0 <= pf) (h2 : pf < 4294967296) (h3 : 0 <= ohi) (h4 : ohi < 4294967296) (h5 : 0 <= olo)
    (h6 : olo < 4294967296) (h7 : 0 <= vlo) (h8 : vlo < 4294967296) (h9 : 0 <= plo) (h10 : plo < 4294967296)
    (h11 : 0 <= fhi) (h12 : fhi < 4294967296) (h13 : 0 <= flo) (h14 : flo < 4294967296) (h15 : 0 <= mhi)
    (h16 : mhi < 4294967296) (h17 : 0 <= mlo) (h18 : mlo < 4294967296) (h19 : 0 <= ahi) (h20 : ahi < 4294967296)
    (h21 : 0 <= alo) (h22 : alo < 4294967296) :
    elf_checked_kimg_load_file_rc (AVal.int n) (AVal.int pf) (AVal.int ohi) (AVal.int olo) (AVal.int vlo)
      (AVal.int plo) (AVal.int fhi) (AVal.int flo) (AVal.int mhi) (AVal.int mlo) (AVal.int ahi) (AVal.int alo) =
      AVal.int (elf_checked_kimg_load_file_rc_typed n pf ohi olo vlo plo fhi flo mhi mlo ahi alo) := by
  unfold elf_checked_kimg_load_file_rc elf_checked_kimg_load_file_rc_typed
  simp only [kite_cond, kdite_cond, aGuard]
  by_cases ha0 : alo = 0
  . subst ha0
    simp (disch := omega) only [kin61, Bool.cond_true, bkeq, bklt, bkgt, bknot, aTruth_aBool, bx_kimg_le,
      bx_kimg_file_in, bx_pow2, bx_bit_set, bkmod, Int.reduceLT, decide_true, Bool.cond_false, Bool.or_true,
      Bool.true_or, Bool.not_true]
    simp (disch := omega) only [bknil, kcond_bool, kcond_self, kcond_and, kcond_or, kdec_bool, kret_cond, aTruth_aBool, bknot,
      Int.reduceLT, decide_true, Bool.or_true, Bool.true_or, Bool.cond_true, kret61]
    simp only [kcond_int]
  . simp (disch := omega) only [kin61, Bool.cond_true, bkeq, bklt, bkgt, bknot, aTruth_aBool, bx_kimg_le,
      bx_kimg_file_in, bx_pow2, bx_bit_set, bkmod]
    simp (disch := omega) only [bknil, kcond_bool, kcond_self, kcond_and, kcond_or, kdec_bool, kret_cond, aTruth_aBool, bknot, kret61]
    simp only [kcond_int]

private theorem bx_kimg_load_span_rc [AValModel] (m vs vl ps pl : Int) (h1 : -1152921504606846976 <= m)
    (h2 : m <= 1152921504606846975) (h3 : -1152921504606846976 <= vs) (h4 : vs <= 1152921504606846975)
    (h5 : -1152921504606846976 <= vl) (h6 : vl <= 1152921504606846975) (h7 : -1152921504606846976 <= ps)
    (h8 : ps <= 1152921504606846975) (h9 : -1152921504606846976 <= pl) (h10 : pl <= 1152921504606846975) :
    elf_checked_kimg_load_span_rc (AVal.int m) (AVal.int vs) (AVal.int vl) (AVal.int ps) (AVal.int pl) =
      AVal.int (elf_checked_kimg_load_span_rc_typed m vs vl ps pl) := by
  have hc := bx_kimg_consts m h1 h2
  unfold elf_checked_kimg_load_span_rc elf_checked_kimg_load_span_rc_typed
  simp only [kite_cond, kdite_cond, aGuard, hc.1, hc.2.1, hc.2.2]
  simp (disch := omega) only [kin61, Bool.cond_true, bkge, bklt, bkgt, bkle, bknot, aTruth_aBool]
  simp (disch := omega) only [bknil, kcond_bool, kcond_self, kcond_and, kcond_or, kdec_bool, kret_cond, aTruth_aBool, bknot, kret61]
  simp only [kcond_int]

private theorem bx_kimg_pair_rc [AValModel] (a b c d e f g h : Int)
    (h1 : -1152921504606846976 <= a) (h2 : a <= 1152921504606846975) (h3 : -1152921504606846976 <= b)
    (h4 : b <= 1152921504606846975) (h5 : -1152921504606846976 <= c) (h6 : c <= 1152921504606846975)
    (h7 : -1152921504606846976 <= d) (h8 : d <= 1152921504606846975) (h9 : -1152921504606846976 <= e)
    (h10 : e <= 1152921504606846975) (h11 : -1152921504606846976 <= f) (h12 : f <= 1152921504606846975)
    (h13 : -1152921504606846976 <= g) (h14 : g <= 1152921504606846975) (h15 : -1152921504606846976 <= h)
    (h16 : h <= 1152921504606846975) :
    elf_checked_kimg_pair_rc (AVal.int a) (AVal.int b) (AVal.int c) (AVal.int d) (AVal.int e) (AVal.int f)
      (AVal.int g) (AVal.int h) = AVal.int (elf_checked_kimg_pair_rc_typed a b c d e f g h) := by
  unfold elf_checked_kimg_pair_rc elf_checked_kimg_pair_rc_typed
  simp only [kite_cond, kdite_cond, aGuard]
  simp (disch := omega) only [kin61, Bool.cond_true, bkle, aTruth_aBool]
  simp (disch := omega) only [bknil, kcond_bool, kcond_self, kcond_and, kcond_or, kdec_bool, kret_cond, aTruth_aBool, bknot, kret61]
  simp only [kcond_int]

private theorem bx_kimg_segs [AValModel] (buf : List Int) (base i : Int) (hb0 : 0 <= base)
    (hb1 : base <= 576460752303423488) (hi0 : 0 <= i) (hi1 : i <= 64) :
    elf_checked_kimg_seg_vs (AVal.u8vec buf) (AVal.int base) (AVal.int i) =
      AVal.int (elf_checked_kimg_seg_vs_typed buf base i) /\
    elf_checked_kimg_seg_vl (AVal.u8vec buf) (AVal.int base) (AVal.int i) =
      AVal.int (elf_checked_kimg_seg_vl_typed buf base i) /\
    elf_checked_kimg_seg_ps (AVal.u8vec buf) (AVal.int base) (AVal.int i) =
      AVal.int (elf_checked_kimg_seg_ps_typed buf base i) /\
    elf_checked_kimg_seg_pl (AVal.u8vec buf) (AVal.int base) (AVal.int i) =
      AVal.int (elf_checked_kimg_seg_pl_typed buf base i) := by
  have r16 := ku32_rng buf base i 16; have r20 := ku32_rng buf base i 20; have r24 := ku32_rng buf base i 24
  have r28 := ku32_rng buf base i 28; have r40 := ku32_rng buf base i 40; have r44 := ku32_rng buf base i 44
  unfold elf_checked_kimg_seg_vs elf_checked_kimg_seg_vs_typed elf_checked_kimg_seg_vl elf_checked_kimg_seg_vl_typed
    elf_checked_kimg_seg_ps elf_checked_kimg_seg_ps_typed elf_checked_kimg_seg_pl elf_checked_kimg_seg_pl_typed
  simp only [kite_cond, aGuard, aGuardTy, aIsU8Vec]
  simp (disch := omega) only [kin61, Bool.cond_true, reduceIte, bx_kimg_u32, bx_kimg_page, bx_kimg_last_page]
  simp only [elf_checked_kimg_page_typed, elf_checked_kimg_last_page_typed, alien_fdiv_pos_eq _ 4096 (by omega)]
  refine .intro (kret61 (by omega) (by omega)) (.intro (kret61 (by omega) (by omega))
    (.intro (kret61 (by omega) (by omega)) (kret61 (by omega) (by omega))))

private theorem bx_kimg_entry_in [AValModel] (buf : List Int) (base i ehi elo : Int) (hb0 : 0 <= base)
    (hb1 : base <= 576460752303423488) (hi0 : 0 <= i) (hi1 : i <= 64) (h1 : 0 <= ehi) (h2 : ehi < 4294967296)
    (h3 : 0 <= elo) (h4 : elo < 4294967296) :
    elf_checked_kimg_entry_in_p (AVal.u8vec buf) (AVal.int base) (AVal.int i) (AVal.int ehi) (AVal.int elo) =
      aBool (elf_checked_kimg_entry_in_p_typed buf base i ehi elo) := by
  have r4 := ku32_rng buf base i 4; have r16 := ku32_rng buf base i 16; have r20 := ku32_rng buf base i 20
  have r32 := ku32_rng buf base i 32; have r36 := ku32_rng buf base i 36
  unfold elf_checked_kimg_entry_in_p elf_checked_kimg_entry_in_p_typed
  simp only [kite_cond, kdite_cond, aGuard, aGuardTy, aIsU8Vec]
  simp (disch := omega) only [kin61, Bool.cond_true, reduceIte, bx_kimg_u32, bkeq, aTruth_aBool, bx_bit_set,
    bx_kimg_in_span]
  simp (disch := omega) only [bknil, kcond_bool, kcond_self, kcond_and, kcond_or, kdec_bool, aTruth_aBool, bknot]

private theorem bx_kimg_ehdr_rc [AValModel] (buf : List Int) (pos n : Int) (hp0 : 0 <= pos)
    (hp1 : pos <= 576460752303423488) (hn1 : -1152921504606846976 <= n) (hn2 : n <= 1152921504606846975) :
    elf_checked_kimg_ehdr_rc (AVal.u8vec buf) (AVal.int pos) (AVal.int n) =
      AVal.int (elf_checked_kimg_ehdr_rc_typed buf pos n) := by
  have r56 := u16_rng buf (pos + 56); have r32 := u32_rng buf (pos + 32); have r18 := u16_rng buf (pos + 18)
  unfold elf_checked_kimg_ehdr_rc elf_checked_kimg_ehdr_rc_typed
  simp only [kite_cond, kdite_cond, aGuard, aGuardTy, aIsU8Vec]
  simp (disch := omega) only [kin61, Bool.cond_true, reduceIte, bkadd, bksub, bkmul, bklt, bkgt, bkeq, bknot,
    aTruth_aBool, ktruth_nil, bx_read_u16, bx_read_u32, bx_ident_ok, bx_machine_ok]
  simp (disch := omega) only [bknil, kcond_bool, kcond_self, kcond_and, kcond_or, kdec_bool, kret_cond,
    aTruth_aBool, bknot, kret61]
  simp only [kcond_int, Bool.or_assoc]

private theorem kseg_rng (buf : List Int) (base i : Int) :
    (0 <= elf_checked_kimg_seg_vs_typed buf base i /\ elf_checked_kimg_seg_vs_typed buf base i < 4503599627370496) /\
    (-1 <= elf_checked_kimg_seg_vl_typed buf base i /\ elf_checked_kimg_seg_vl_typed buf base i < 9007199254740992) /\
    (0 <= elf_checked_kimg_seg_ps_typed buf base i /\ elf_checked_kimg_seg_ps_typed buf base i < 4503599627370496) /\
    (-1 <= elf_checked_kimg_seg_pl_typed buf base i /\ elf_checked_kimg_seg_pl_typed buf base i < 9007199254740992) := by
  have r16 := ku32_rng buf base i 16; have r20 := ku32_rng buf base i 20; have r24 := ku32_rng buf base i 24
  have r28 := ku32_rng buf base i 28; have r40 := ku32_rng buf base i 40; have r44 := ku32_rng buf base i 44
  simp only [elf_checked_kimg_seg_vs_typed, elf_checked_kimg_seg_vl_typed, elf_checked_kimg_seg_ps_typed,
    elf_checked_kimg_seg_pl_typed, elf_checked_kimg_page_typed, elf_checked_kimg_last_page_typed,
    alien_fdiv_pos_eq _ 4096 (by omega)] at *
  omega

private theorem kdite_ge {c : Prop} [Decidable c] {e r k : Int} (he : k <= e) (hr : k <= r) :
    k <= (if _h : c then e else r) := by
  by_cases hc : c
  . simp only [hc, reduceDIte]; exact he
  . simp only [hc, reduceDIte]; exact hr

private theorem kpair_rc_ge (a b c d e f g h : Int) : -15 <= elf_checked_kimg_pair_rc_typed a b c d e f g h := by
  unfold elf_checked_kimg_pair_rc_typed
  repeat (first | apply kdite_ge (by decide) | decide)

private theorem kload_file_rc_ge (n pf ohi olo vlo plo fhi flo mhi mlo ahi alo : Int) :
    -9 <= elf_checked_kimg_load_file_rc_typed n pf ohi olo vlo plo fhi flo mhi mlo ahi alo := by
  unfold elf_checked_kimg_load_file_rc_typed
  repeat (first | apply kdite_ge (by decide) | decide)

private theorem kload_span_rc_ge (m vs vl ps pl : Int) : -13 <= elf_checked_kimg_load_span_rc_typed m vs vl ps pl := by
  unfold elf_checked_kimg_load_span_rc_typed
  repeat (first | apply kdite_ge (by decide) | decide)

private theorem kpair_scan_rng (buf : List Int) (base vs vl ps pl : Int) :
    forall (m : Nat) (j rem : Int) (hrem : rem >= 0), rem = m ->
      -15 <= elf_checked_kimg_pair_scan_typed buf base j vs vl ps pl rem hrem /\
      elf_checked_kimg_pair_scan_typed buf base j vs vl ps pl rem hrem <= 0 := by
  intro m
  induction m with
  | zero =>
    intro j rem hrem hm
    rw [elf_checked_kimg_pair_scan_typed]; simp only [show rem <= 0 by omega, reduceDIte]; omega
  | succ m ih =>
    intro j rem hrem hm
    rw [elf_checked_kimg_pair_scan_typed]
    simp only [show Not (rem <= 0) by omega, reduceDIte]
    split
    . exact ih (j + 1) (rem - 1) (by omega) (by omega)
    . have := kpair_rc_ge (elf_checked_kimg_seg_vs_typed buf base j) (elf_checked_kimg_seg_vl_typed buf base j)
        (elf_checked_kimg_seg_ps_typed buf base j) (elf_checked_kimg_seg_pl_typed buf base j) vs vl ps pl
      split
      . omega
      . exact ih (j + 1) (rem - 1) (by omega) (by omega)

private theorem bx_kimg_pair_scan [AValModel] (buf : List Int) (base vs vl ps pl : Int) (hb0 : 0 <= base)
    (hb1 : base <= 576460752303423488) (h1 : -1 <= vs) (h2 : vs < 9007199254740992) (h3 : -1 <= vl)
    (h4 : vl < 9007199254740992) (h5 : -1 <= ps) (h6 : ps < 9007199254740992) (h7 : -1 <= pl)
    (h8 : pl < 9007199254740992) :
    forall (m fuel : Nat) (j rem : Int) (hrem : rem >= 0), rem = m -> m + 1 <= fuel -> 0 <= j -> j + rem <= 64 ->
      elf_checked_kimg_pair_scan fuel (AVal.u8vec buf) (AVal.int base) (AVal.int j) (AVal.int vs) (AVal.int vl)
        (AVal.int ps) (AVal.int pl) (AVal.int rem) =
      AVal.int (elf_checked_kimg_pair_scan_typed buf base j vs vl ps pl rem hrem) := by
  intro m
  induction m with
  | zero =>
    intro fuel j rem hrem hm hf hj hjr
    obtain ⟨f, rfl⟩ : exists f, fuel = f + 1 := .intro (fuel - 1) (by omega)
    rw [elf_checked_kimg_pair_scan_typed]
    simp only [elf_checked_kimg_pair_scan, kite_cond, aGuard, aGuardTy, aIsU8Vec, show rem <= 0 by omega,
      reduceDIte]
    simp (disch := omega) only [kin61, Bool.cond_true, reduceIte, bkle, aTruth_aBool, show rem <= 0 by omega,
      decide_true]
    exact kret61 (by omega) (by omega)
  | succ m ih =>
    intro fuel j rem hrem hm hf hj hjr
    obtain ⟨f, rfl⟩ : exists f, fuel = f + 1 := .intro (fuel - 1) (by omega)
    have hs := bx_kimg_segs buf base j hb0 hb1 hj (by omega)
    have hr := kseg_rng buf base j
    have hu := ku32_rng buf base j 0
    have hpr := kpair_scan_rng buf base vs vl ps pl m (j + 1) (rem - 1) (by omega) (by omega)
    rw [elf_checked_kimg_pair_scan_typed]
    simp only [elf_checked_kimg_pair_scan, kite_cond, aGuard, aGuardTy, aIsU8Vec, show Not (rem <= 0) by omega,
      reduceDIte]
    simp (disch := omega) only [kin61, Bool.cond_true, reduceIte, bkle, bklt, bkeq, bknot, bkadd, bksub, aTruth_aBool,
      show Not (rem <= 0) by omega, decide_false, Bool.cond_false, bx_kimg_u32, hs.1, hs.2.1, hs.2.2.1, hs.2.2.2,
      bx_kimg_pair_rc, ih]
    by_cases hu1 : elf_checked_kimg_u32_typed buf base j 0 = 1
    . have hpc := kpair_rc_ge (elf_checked_kimg_seg_vs_typed buf base j) (elf_checked_kimg_seg_vl_typed buf base j)
        (elf_checked_kimg_seg_ps_typed buf base j) (elf_checked_kimg_seg_pl_typed buf base j) vs vl ps pl
      simp only [hu1, decide_true, Bool.not_true, Bool.cond_false, Bool.false_eq_true, reduceDIte]
      by_cases hneg : elf_checked_kimg_pair_rc_typed (elf_checked_kimg_seg_vs_typed buf base j)
          (elf_checked_kimg_seg_vl_typed buf base j) (elf_checked_kimg_seg_ps_typed buf base j)
          (elf_checked_kimg_seg_pl_typed buf base j) vs vl ps pl < 0
      . simp only [hneg, decide_true, Bool.cond_true, reduceDIte]; exact kret61 (by omega) (by omega)
      . simp only [hneg, decide_false, Bool.cond_false, reduceDIte]; exact kret61 (by omega) (by omega)
    . simp only [hu1, decide_false, Bool.not_false, Bool.cond_true, reduceDIte]
      exact kret61 (by omega) (by omega)

private theorem kphdr_rc_rng (buf : List Int) (base n mach i : Int) :
    -15 <= elf_checked_kimg_phdr_rc_typed buf base n mach i /\ elf_checked_kimg_phdr_rc_typed buf base n mach i <= 0 := by
  unfold elf_checked_kimg_phdr_rc_typed
  split
  . omega
  . dsimp only
    split
    . rename_i h; have := kload_file_rc_ge n (elf_checked_kimg_u32_typed buf base i 4)
        (elf_checked_kimg_u32_typed buf base i 12) (elf_checked_kimg_u32_typed buf base i 8)
        (elf_checked_kimg_u32_typed buf base i 16) (elf_checked_kimg_u32_typed buf base i 24)
        (elf_checked_kimg_u32_typed buf base i 36) (elf_checked_kimg_u32_typed buf base i 32)
        (elf_checked_kimg_u32_typed buf base i 44) (elf_checked_kimg_u32_typed buf base i 40)
        (elf_checked_kimg_u32_typed buf base i 52) (elf_checked_kimg_u32_typed buf base i 48)
      omega
    . split
      . rename_i h1 h2; have := kload_span_rc_ge mach (elf_checked_kimg_seg_vs_typed buf base i)
          (elf_checked_kimg_seg_vl_typed buf base i) (elf_checked_kimg_seg_ps_typed buf base i)
          (elf_checked_kimg_seg_pl_typed buf base i)
        omega
      . split
        . exact kpair_scan_rng buf base _ _ _ _ i.toNat 0 i _ (by omega)
        . omega

private theorem bx_kimg_phdr_rc [AValModel] (buf : List Int) (base n mach i : Int) (fuel : Nat) (hb0 : 0 <= base)
    (hb1 : base <= 576460752303423488) (hn1 : -1152921504606846976 <= n) (hn2 : n <= 1152921504606846975)
    (hm1 : -1152921504606846976 <= mach) (hm2 : mach <= 1152921504606846975) (hi0 : 0 <= i) (hi1 : i <= 63)
    (hf : i + 2 <= fuel) :
    elf_checked_kimg_phdr_rc fuel (AVal.u8vec buf) (AVal.int base) (AVal.int n) (AVal.int mach) (AVal.int i) =
      AVal.int (elf_checked_kimg_phdr_rc_typed buf base n mach i) := by
  obtain ⟨f, rfl⟩ : exists f, fuel = f + 1 := .intro (fuel - 1) (by omega)
  have hs := bx_kimg_segs buf base i hb0 hb1 hi0 (by omega)
  have hr := kseg_rng buf base i
  have r0 := ku32_rng buf base i 0; have r4 := ku32_rng buf base i 4; have r8 := ku32_rng buf base i 8
  have r12 := ku32_rng buf base i 12; have r16 := ku32_rng buf base i 16; have r24 := ku32_rng buf base i 24
  have r32 := ku32_rng buf base i 32; have r36 := ku32_rng buf base i 36; have r40 := ku32_rng buf base i 40
  have r44 := ku32_rng buf base i 44; have r48 := ku32_rng buf base i 48; have r52 := ku32_rng buf base i 52
  have hrng := kphdr_rc_rng buf base n mach i
  have hps := bx_kimg_pair_scan buf base (elf_checked_kimg_seg_vs_typed buf base i)
    (elf_checked_kimg_seg_vl_typed buf base i) (elf_checked_kimg_seg_ps_typed buf base i)
    (elf_checked_kimg_seg_pl_typed buf base i) hb0 hb1 (by omega) (by omega) (by omega) (by omega) (by omega)
    (by omega) (by omega) (by omega) i.toNat f 0 i (by omega) (by omega) (by omega) (by omega) (by omega)
  simp only [elf_checked_kimg_phdr_rc, kite_cond, aGuard, aGuardTy, aIsU8Vec]
  simp (disch := omega) only [kin61, Bool.cond_true, reduceIte, bklt, bkgt, bkeq, bknot, aTruth_aBool,
    bx_kimg_u32, hs.1, hs.2.1, hs.2.2.1, hs.2.2.2, bx_kimg_load_file_rc, bx_kimg_load_span_rc,
    hps]
  revert hrng
  unfold elf_checked_kimg_phdr_rc_typed
  intro hrng
  by_cases hu : elf_checked_kimg_u32_typed buf base i 0 = 1
  . simp only [hu, decide_true, Bool.not_true, Bool.cond_false, Bool.false_eq_true, reduceDIte] at hrng |-
    generalize elf_checked_kimg_load_file_rc_typed n (elf_checked_kimg_u32_typed buf base i 4)
      (elf_checked_kimg_u32_typed buf base i 12) (elf_checked_kimg_u32_typed buf base i 8)
      (elf_checked_kimg_u32_typed buf base i 16) (elf_checked_kimg_u32_typed buf base i 24)
      (elf_checked_kimg_u32_typed buf base i 36) (elf_checked_kimg_u32_typed buf base i 32)
      (elf_checked_kimg_u32_typed buf base i 44) (elf_checked_kimg_u32_typed buf base i 40)
      (elf_checked_kimg_u32_typed buf base i 52) (elf_checked_kimg_u32_typed buf base i 48) = frc at hrng |-
    generalize elf_checked_kimg_load_span_rc_typed mach (elf_checked_kimg_seg_vs_typed buf base i)
      (elf_checked_kimg_seg_vl_typed buf base i) (elf_checked_kimg_seg_ps_typed buf base i)
      (elf_checked_kimg_seg_pl_typed buf base i) = src at hrng |-
    by_cases h1 : frc < 0
    . simp only [h1, decide_true, Bool.cond_true, reduceDIte] at hrng |-; exact kret61 (by omega) (by omega)
    . simp only [h1, decide_false, Bool.cond_false, reduceDIte] at hrng |-
      by_cases h2 : src < 0
      . simp only [h2, decide_true, Bool.cond_true, reduceDIte] at hrng |-; exact kret61 (by omega) (by omega)
      . simp only [h2, decide_false, Bool.cond_false, reduceDIte] at hrng |-
        by_cases h3 : i > 0
        . simp only [h3, decide_true, Bool.cond_true, reduceDIte] at hrng |-; exact kret61 (by omega) (by omega)
        . simp only [h3, decide_false, Bool.cond_false, reduceDIte] at hrng |-; exact kret61 (by omega) (by omega)
  . simp only [hu, decide_false, Bool.not_false, Bool.cond_true, reduceDIte]
    exact kret61 (by omega) (by omega)

private theorem kscan_rng (buf : List Int) (base n mach phnum ehi elo : Int) :
    forall (m : Nat) (i rem : Int) (eok : Bool) (hrem : rem >= 0), rem = m ->
      -16 <= elf_checked_kimg_scan_typed buf base n mach phnum i ehi elo eok rem hrem /\
      elf_checked_kimg_scan_typed buf base n mach phnum i ehi elo eok rem hrem <= 0 := by
  intro m
  induction m with
  | zero =>
    intro i rem eok hrem hm
    rw [elf_checked_kimg_scan_typed]
    split
    . split <;> omega
    . simp only [show rem <= 0 by omega, reduceDIte]; omega
  | succ m ih =>
    intro i rem eok hrem hm
    rw [elf_checked_kimg_scan_typed]
    split
    . split <;> omega
    . simp only [show Not (rem <= 0) by omega, reduceDIte]
      have := kphdr_rc_rng buf base n mach i
      split
      . omega
      . exact ih (i + 1) (rem - 1) _ (by omega) (by omega)

private theorem bx_kimg_scan [AValModel] (buf : List Int) (base n mach phnum ehi elo : Int) (hb0 : 0 <= base)
    (hb1 : base <= 576460752303423488) (hn1 : -1152921504606846976 <= n) (hn2 : n <= 1152921504606846975)
    (hm1 : -1152921504606846976 <= mach) (hm2 : mach <= 1152921504606846975) (hp0 : 0 <= phnum)
    (hp1 : phnum <= 64) (he1 : 0 <= ehi) (he2 : ehi < 4294967296) (he3 : 0 <= elo) (he4 : elo < 4294967296) :
    forall (m fuel : Nat) (i rem : Int) (eok : Bool) (hrem : rem >= 0), rem = m -> i + 2 * rem + 1 <= fuel ->
      0 <= i -> i <= 64 -> rem <= 64 ->
      elf_checked_kimg_scan fuel (AVal.u8vec buf) (AVal.int base) (AVal.int n) (AVal.int mach) (AVal.int phnum)
        (AVal.int i) (AVal.int ehi) (AVal.int elo) (aBool eok) (AVal.int rem) =
      AVal.int (elf_checked_kimg_scan_typed buf base n mach phnum i ehi elo eok rem hrem) := by
  intro m
  induction m with
  | zero =>
    intro fuel i rem eok hrem hm hf hi0 hi1 hr1
    obtain ⟨f, rfl⟩ : exists f, fuel = f + 1 := .intro (fuel - 1) (by omega)
    rw [elf_checked_kimg_scan_typed]
    simp only [elf_checked_kimg_scan, kite_cond, kdite_cond, aGuard, aGuardTy, aIsU8Vec]
    simp (disch := omega) only [kin61, Bool.cond_true, reduceIte, bkle, bkge, aTruth_aBool, show rem <= 0 by omega,
      decide_true, kdec_bool]
    by_cases h1 : i >= phnum
    . simp only [h1, decide_true, Bool.cond_true, reduceDIte]
      cases eok <;> simp only [Bool.cond_true, Bool.cond_false, Bool.false_eq_true, reduceDIte] <;> exact kret61 (by omega) (by omega)
    . simp only [h1, decide_false, Bool.cond_false, reduceDIte]; exact kret61 (by omega) (by omega)
  | succ m ih =>
    intro fuel i rem eok hrem hm hf hi0 hi1 hr1
    obtain ⟨f, rfl⟩ : exists f, fuel = f + 1 := .intro (fuel - 1) (by omega)
    rw [elf_checked_kimg_scan_typed]
    by_cases h1 : i >= phnum
    . simp only [elf_checked_kimg_scan, kite_cond, aGuard, aGuardTy, aIsU8Vec, h1, reduceDIte]
      simp (disch := omega) only [kin61, Bool.cond_true, reduceIte, bkge, aTruth_aBool, h1, decide_true]
      cases eok <;> simp only [Bool.cond_true, Bool.cond_false, Bool.false_eq_true, reduceDIte] <;> exact kret61 (by omega) (by omega)
    . have hph := bx_kimg_phdr_rc buf base n mach i f hb0 hb1 hn1 hn2 hm1 hm2 hi0 (by omega) (by omega)
      have hen := bx_kimg_entry_in buf base i ehi elo hb0 hb1 hi0 (by omega) he1 he2 he3 he4
      have hpr := kphdr_rc_rng buf base n mach i
      have hsr := kscan_rng buf base n mach phnum ehi elo m (i + 1) (rem - 1)
        (eok || elf_checked_kimg_entry_in_p_typed buf base i ehi elo) (by omega) (by omega)
      have hih := ih f (i + 1) (rem - 1) (eok || elf_checked_kimg_entry_in_p_typed buf base i ehi elo) (by omega)
        (by omega) (by omega) (by omega) (by omega) (by omega)
      simp only [elf_checked_kimg_scan, kite_cond, aGuard, aGuardTy, aIsU8Vec, h1, show Not (rem <= 0) by omega,
        reduceDIte]
      simp (disch := omega) only [kin61, Bool.cond_true, reduceIte, bkge, bkle, bklt, bkadd, bksub, aTruth_aBool, h1,
        decide_false, Bool.cond_false, show Not (rem <= 0) by omega, hph, hen, kcond_bool, kcond_self]
      simp only [kdite_cond, kdec_bool, kcond_or]
      rw [hih]
      by_cases h2 : elf_checked_kimg_phdr_rc_typed buf base n mach i < 0
      . simp only [h2, decide_true, Bool.cond_true]; exact kret61 (by omega) (by omega)
      . simp only [h2, decide_false, Bool.cond_false]; exact kret61 (by omega) (by omega)

private theorem kehdr_rc_ge (buf : List Int) (pos n : Int) : -5 <= elf_checked_kimg_ehdr_rc_typed buf pos n := by
  unfold elf_checked_kimg_ehdr_rc_typed
  dsimp only
  repeat (first | apply kdite_ge (by decide) | decide)

/-- Boxed-to-typed correspondence of the extracted runtime root: for every byte vector of length at most `2^58`,
    all fixnum `pos` and `n`, and any fuel `>= 129` (`kimg-scan` over up to 64 PHDRs, each running `kimg-pair-scan`
    over at most 63 earlier PHDRs), the guarded `AVal` root `elf_checked_elf64_validate_kernel_image` never faults
    (no `i64-range` guard fires) and returns exactly `AVal.int` of `elf_checked_elf64_validate_kernel_image_typed`,
    so every kernel-image theorem above holds for the boxed runtime model as well. -/
theorem elf64_kernel_boxed_root_eq_typed [AValModel] (buf : List Int) (pos n : Int) (fuel : Nat) (hf : 129 <= fuel)
    (hlen : aU8VecLenTyped buf <= 288230376151711744) (hp1 : -1152921504606846976 <= pos)
    (hp2 : pos <= 1152921504606846975) (hn1 : -1152921504606846976 <= n) (hn2 : n <= 1152921504606846975) :
    elf_checked_elf64_validate_kernel_image fuel (AVal.u8vec buf) (AVal.int pos) (AVal.int n) =
      AVal.int (elf_checked_elf64_validate_kernel_image_typed buf pos n) := by
  have hl0 := alien_u8Len_nonneg buf
  have hlv : aU8VecLen (AVal.u8vec buf) = AVal.int (aU8VecLenTyped buf) := rfl
  unfold elf_checked_elf64_validate_kernel_image elf_checked_elf64_validate_kernel_image_typed
  simp only [kite_cond, aGuard, aGuardTy, aIsU8Vec, hlv]
  simp (disch := omega) only [kin61, Bool.cond_true, reduceIte, bx_check_span, bknot, aTruth_aBool]
  by_cases hs : elf_checked_check_span_typed (aU8VecLenTyped buf) pos n = true
  . have hs' := hs
    simp only [elf_checked_check_span_typed, Bool.and_eq_true, decide_eq_true_eq] at hs'
    have hp0 := hs'.1.1.1.2
    have hpl := hs'.1.1.2
    have hn0 := hs'.1.2
    have hnl := hs'.2
    clear hs'
    have r56 := u16_rng buf (pos + 56); have r18 := u16_rng buf (pos + 18); have r32 := u32_rng buf (pos + 32)
    have r28 := u32_rng buf (pos + 28); have r24 := u32_rng buf (pos + 24)
    have hge := kehdr_rc_ge buf pos n
    simp (disch := omega) only [hs, Bool.not_true, Bool.cond_false, Bool.false_eq_true, reduceDIte,
      bx_kimg_ehdr_rc, bklt, aTruth_aBool]
    by_cases hh : elf_checked_kimg_ehdr_rc_typed buf pos n < 0
    . simp only [hh, decide_true, Bool.cond_true, reduceDIte]; exact kret61 (by omega) (by omega)
    . simp only [hh, decide_false, Bool.cond_false, reduceDIte]
      have h0 : elf_checked_kimg_ehdr_rc_typed buf pos n = 0 := by
        have := kimg_ehdr_rc_nonpos buf pos n; omega
      have hph := (kimg_ehdr_rc_sound buf pos n h0).2.2.2.2.2.2.2.2.1
      simp (disch := omega) only [bkadd, bx_read_u16, bklt, aTruth_aBool]
      by_cases hq : elf_checked_read_u16_typed buf (pos + 56) false < 1
      . simp only [hq, decide_true, Bool.cond_true, reduceDIte]; exact kret61 (by omega) (by omega)
      . simp only [hq, decide_false, Bool.cond_false, reduceDIte]
        have hsr := kscan_rng buf (pos + elf_checked_read_u32_typed buf (pos + 32) false) n
          (elf_checked_read_u16_typed buf (pos + 18) false) (elf_checked_read_u16_typed buf (pos + 56) false)
          (elf_checked_read_u32_typed buf (pos + 28) false) (elf_checked_read_u32_typed buf (pos + 24) false)
          (elf_checked_read_u16_typed buf (pos + 56) false).toNat 0 (elf_checked_read_u16_typed buf (pos + 56) false)
          false (by omega) (by omega)
        have hsc := bx_kimg_scan buf (pos + elf_checked_read_u32_typed buf (pos + 32) false) n
          (elf_checked_read_u16_typed buf (pos + 18) false) (elf_checked_read_u16_typed buf (pos + 56) false)
          (elf_checked_read_u32_typed buf (pos + 28) false) (elf_checked_read_u32_typed buf (pos + 24) false)
          (by omega) (by omega) hn1 hn2 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
          (by omega) (by omega) (elf_checked_read_u16_typed buf (pos + 56) false).toNat fuel 0
          (elf_checked_read_u16_typed buf (pos + 56) false) false (by omega) (by omega) (by omega) (by omega)
          (by omega) (by omega)
        simp (disch := omega) only [bx_read_u32, bx_read_u16, bkadd]
        rw [bknil, hsc]
        simp only [bklt, aTruth_aBool]
        by_cases hr : elf_checked_kimg_scan_typed buf (pos + elf_checked_read_u32_typed buf (pos + 32) false) n
            (elf_checked_read_u16_typed buf (pos + 18) false) (elf_checked_read_u16_typed buf (pos + 56) false) 0
            (elf_checked_read_u32_typed buf (pos + 28) false) (elf_checked_read_u32_typed buf (pos + 24) false)
            false (elf_checked_read_u16_typed buf (pos + 56) false) (by omega) < 0
        . simp only [hr, decide_true, Bool.cond_true, reduceDIte]; exact kret61 (by omega) (by omega)
        . simp only [hr, decide_false, Bool.cond_false, reduceDIte]; exact kret61 hn1 hn2
  . simp only [Bool.not_eq_true] at hs
    simp only [hs, Bool.not_false, Bool.cond_true, reduceDIte]
    exact kret61 (by omega) (by omega)

/-! ## Section 8: Axiom Audit for Every Public Theorem -/

#print axioms elf64_flags_bounds_exact
#print axioms elf64_meta_fail_clears_all_slots
#print axioms elf64_read_u64_safe_61bit_bounds
#print axioms elf64_pow2_iff_exact_pow2
#print axioms elf64_load_align_ok_spec
#print axioms elf64_wx_forbidden_and_gnu_relro_spec
#print axioms elf64_page_wx_conflict_impossible
#print axioms elf64_et_dyn_and_flag_require_gnu_stack
#print axioms elf64_scan_phdrs_pt_load_ascending_sound
#print axioms elf64_validate_other_phdr_security
#print axioms elf64_shdr_security
#print axioms elf64_encoders_error_leave_dst_untouched
#print axioms elf64_validate_after_ehdr
#print axioms elf64_validate_of_phdr_fail
#print axioms elf64_validate_of_shdr_fail
#print axioms elf64_validate_of_all_ok
#print axioms witness_err_neg1_args_flags_caps
#print axioms witness_err_neg2_truncated_and_bad_ident
#print axioms witness_err_neg3_bad_type_machine_version
#print axioms witness_err_neg4_ehdr_sizes_and_shn_loreserve
#print axioms witness_err_neg5_table_oob_shstrndx_and_u64_overflow
#print axioms witness_err_neg6_segment_bounds_overflow_user_va
#print axioms witness_err_neg7_wx_and_page_wx_conflict
#print axioms witness_err_neg7_gnu_stack_and_gnu_relro
#print axioms witness_err_neg8_p_align_and_congruence
#print axioms witness_err_neg9_overlapping_pt_load
#print axioms witness_err_neg10_missing_load_and_bad_entry
#print axioms witness_err_neg11_pt_interp_security
#print axioms witness_err_neg12_tls_phdr_dynamic_stack_dup
#print axioms witness_err_neg13_shdr_security
#print axioms witness_encoders_and_minimal_exec_roundtrip
#print axioms witness_valid_rich_le_and_be_elfs
#print axioms elf64_phdr_vaddr_memsz_tiein_spec
#print axioms elf64_scan_phdrs_three_load_page_wx_accum
#print axioms witness_et_exec_other_phdrs_and_eof
#print axioms witness_encoders_aa_buf_and_shdr_bounds

#print axioms kimg_read_u32_limb
#print axioms kimg_u32_limb
#print axioms kimg_page_spec
#print axioms kimg_last_page_spec
#print axioms kimg_le_spec
#print axioms kimg_file_in_spec
#print axioms kimg_in_span_spec
#print axioms kimg_bit1_spec
#print axioms kimg_bit2_spec
#print axioms kimg_bit4_spec
#print axioms kimg_limb_arith_61bit
#print axioms kimg_load_file_rc_sound
#print axioms kimg_load_span_rc_sound
#print axioms kimg_pair_rc_sound
#print axioms kimg_pair_scan_sound
#print axioms kimg_phdr_rc_sound
#print axioms kimg_scan_sound
#print axioms kimg_read_u16_nonneg
#print axioms kimg_ehdr_rc_sound
#print axioms kimg_accept_core
#print axioms elf64_kernel_valid_ehdr
#print axioms elf64_kernel_load_filesz_le_memsz
#print axioms elf64_kernel_load_file_range
#print axioms elf64_kernel_load_granule_alignment
#print axioms elf64_kernel_load_wx
#print axioms elf64_kernel_load_rounded_spans_no_wrap
#print axioms elf64_kernel_load_canonical_va
#print axioms elf64_kernel_load_low_pa
#print axioms elf64_kernel_va_page_disjoint
#print axioms elf64_kernel_pa_page_disjoint
#print axioms elf64_kernel_wx_no_shared_page
#print axioms elf64_kernel_entry_file_backed_exec
#print axioms witness_kernel_positive_x86_64
#print axioms witness_kernel_positive_aarch64
#print axioms witness_kernel_positive_flanked_and_pos
#print axioms witness_kernel_neg_wx_flags
#print axioms witness_kernel_neg_shared_va_page
#print axioms witness_kernel_neg_shared_pa_page
#print axioms witness_kernel_neg_va_pa_wraparound
#print axioms witness_kernel_neg_canonical_hole
#print axioms witness_kernel_neg_low_pa
#print axioms witness_kernel_neg_alignment
#print axioms witness_kernel_neg_filesz_memsz_file_range
#print axioms witness_kernel_neg_file_range_carry
#print axioms witness_kernel_neg_entry
#print axioms witness_kernel_neg_ehdr
#print axioms elf64_kernel_boxed_root_eq_typed

end ElfCheckedProof
