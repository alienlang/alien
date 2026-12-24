-- @alien-proof: extracted
import Init
import AlienPrelude
import AlienTypedPrelude
import AlienSimp
import AlienDbTypedExtracted
namespace AlienDbTypedPilot
open AlienPrelude AlienTypedPrelude AlienSimp AlienDbTypedExtracted
def inFix61 (n : Int) : Prop := -aFxHalf <= n /\ n < aFxHalf
private abbrev I61 := inFix61
private abbrev aI := AVal.int
private abbrev fxF := @alien_fx61_facts
private theorem in61S {n : Int} (h : I61 n) :
    aFxWrap n = n /\ aIsFix n = true /\ aIn61 (aI n) = true /\ (Int64.ofInt n).toInt = n := fxF h.1 h.2
private theorem aOf64 {n : Int} (h : I61 n) : aOfI64 (Int64.ofInt n) = aI n := alien_aOfI64_ofInt_in61 h
private theorem eqT {p : Prop} (h : p) : p = True := propext (Iff.intro (fun _ => trivial) fun _ => h)
private theorem eqF {p : Prop} (h : Not p) : p = False := propext (Iff.intro h False.elim)
private theorem fxI64 {n : Int} (h : I61 n) : alienInFix61I64 (Int64.ofInt n) := alien_inFix61I64_ofInt n h.1 h.2
private theorem bf_of {b : Bool} (h : b = true -> False) : b = false := Bool.eq_false_iff.mpr h
theorem backup_u32_valid_iff (v : Int) (hv : I61 v) : u32_valid_p_typed v = true <-> 0 <= v /\ v < 4294967296 := by
  simp (discharger := omega) only [u32_valid_p_typed, in61S hv, fxF, Bool.and_eq_true, decide_eq_true_eq, ge_iff_le]
theorem backup_u32_boundary_edges : u32_valid_p_typed (-1) = false /\ u32_valid_p_typed 0 = true /\
    u32_valid_p_typed 4294967295 = true /\ u32_valid_p_typed 4294967296 = false := by decide
theorem backup_suite_valid_iff (suite : Int) (hs : I61 suite) :
    suite_valid_p_typed suite = true <-> suite = 1 \/ suite = 2 := by
  simp (discharger := omega) only [suite_valid_p_typed, backup_cipher_chacha20_poly1305_typed,
    backup_cipher_aes256_gcm_siv_typed, in61S hs, fxF]; split <;> simp_all
theorem backup_suites_distinct_and_valid : Ne backup_cipher_chacha20_poly1305_typed
    backup_cipher_aes256_gcm_siv_typed /\ suite_valid_p_typed backup_cipher_chacha20_poly1305_typed = true /\
    suite_valid_p_typed backup_cipher_aes256_gcm_siv_typed = true := by decide
theorem backup_constants_well_formed : backup_version_typed = 1 /\ backup_header_len_typed = 64 /\
    backup_tag_len_typed = 16 /\ backup_default_chunk_size_typed = 65536 /\ backup_max_chunk_size_typed = 16777216 /\
    1 <= backup_default_chunk_size_typed /\ backup_default_chunk_size_typed <= backup_max_chunk_size_typed := by decide
theorem backup_chunk_count_zero_is_one (csize : Int) (hc : I61 csize) :
    compute_chunk_count (aI 0) (aI csize) = aI 1 := by
  simp (discharger := omega) only [compute_chunk_count, aGuard, aRet61, aFxEq, in61S hc, fxF, Bool.and_self,
    decide_true, aBool, aTruth, ite_true]
theorem backup_chunk_count_positive_exact (ptlen csize : Int) (hpt0 : 0 < ptlen) (hpt : I61 ptlen)
    (hc0 : 0 < csize) (hcm : csize <= backup_max_chunk_size_typed) :
    compute_chunk_count (aI ptlen) (aI csize) = aI (Int.fdiv (ptlen - 1) csize + 1) /\
    1 <= Int.fdiv (ptlen - 1) csize + 1 /\ ptlen <= (Int.fdiv (ptlen - 1) csize + 1) * csize := by
  simp only [backup_max_chunk_size_typed] at hcm; unfold I61 inFix61 aFxHalf at hpt
  have hfb := alien_fdiv_nonneg (a := ptlen - 1) (b := csize) (by omega) hc0
  have := Int.emod_lt_of_pos (ptlen - 1) hc0; have := Int.mul_ediv_add_emod (ptlen - 1) csize
  exact And.intro (by simp (discharger := omega) only [compute_chunk_count, aGuard, aRet61, aFxEq, aFxSub, aFxDiv,
    aFxAdd, aFxSubInt, aFxAddInt, fxF, eqF, beq_false_of_ne (by omega : Ne csize 0), Bool.and_self, Bool.not_true,
    Bool.false_eq_true, decide_false, aBool, aTruth, ite_true, ite_false])
    (And.intro (by omega) (by rw [hfb.1, Int.add_mul, Int.one_mul, Int.mul_comm]; omega))
theorem backup_total_ciphertext_no_fix61_overflow (ptlen csize : Int) (hpt0 : 0 <= ptlen)
    (hptm : ptlen <= 1125899906842624) (hc0 : 0 < csize) (hcm : csize <= backup_max_chunk_size_typed) :
    let ccnt := if ptlen = 0 then 1 else Int.fdiv (ptlen - 1) csize + 1
    compute_chunk_count (aI ptlen) (aI csize) = aI ccnt /\
    I61 (backup_header_len_typed + ptlen + ccnt * backup_tag_len_typed) := by
  have hc : I61 csize := by simp only [backup_max_chunk_size_typed] at hcm; unfold I61 inFix61 aFxHalf; omega
  by_cases hz : ptlen = 0
  case pos => subst hz; exact And.intro (backup_chunk_count_zero_is_one csize hc) (by simp [I61, inFix61, aFxHalf])
  case neg =>
    have hex := backup_chunk_count_positive_exact ptlen csize (by omega) (by unfold I61 inFix61 aFxHalf; omega) hc0 hcm
    have := alien_fdiv_nonneg (a := ptlen - 1) (b := csize) (by omega) hc0
    exact And.intro (by simp only [hz, ite_false]; exact hex.1)
      (by simp only [hz, ite_false, backup_header_len_typed, backup_tag_len_typed]; unfold I61 inFix61 aFxHalf; omega)
theorem wasm_wal_u32_iff (n : Int) (hn : I61 n) : u32_p_typed n = true <-> 0 <= n /\ n <= 4294967295 := by
  simp (discharger := omega) only [u32_p_typed, in61S hn, fxF, Bool.and_eq_true, decide_eq_true_eq, ge_iff_le]
theorem wasm_wal_u32_agrees_with_backup_u32 (n : Int) (hn : I61 n) : u32_p_typed n = u32_valid_p_typed n :=
  Bool.eq_iff_iff.mpr (by rw [wasm_wal_u32_iff n hn, backup_u32_valid_iff n hn]; omega)
section WalLen
variable (op n : Int)
theorem wasm_wal_valid_length_iff (hop : I61 op) (hn : I61 n) : valid_length_p_typed op n = true <->
    n <= wal_max_bytes_typed /\ ((op = 1 /\ 22 <= n) \/ (op = 2 /\ n = 16) \/ (op = 3 /\ 4 <= n)) := by
  simp (discharger := omega) only [valid_length_p_typed, wal_max_bytes_typed, in61S hop, in61S hn, fxF,
    Bool.and_eq_true, decide_eq_true_eq, ge_iff_le]; split <;> simp_all; split <;> simp_all
theorem wasm_wal_valid_length_rejects_zero (hop : I61 op) : valid_length_p_typed op 0 = false :=
  bf_of fun h => by have := (wasm_wal_valid_length_iff op 0 hop (by unfold I61 inFix61 aFxHalf; omega)).mp h; omega
theorem wasm_wal_valid_length_rejects_oversized (hop : I61 op) (hn : I61 n) (hbig : wal_max_bytes_typed < n) :
    valid_length_p_typed op n = false := bf_of fun h => by have := (wasm_wal_valid_length_iff op n hop hn).mp h; omega
theorem wasm_wal_valid_length_rejects_unknown_op (hop : I61 op) (hn : I61 n) (h1 : Ne op 1) (h2 : Ne op 2)
    (h3 : Ne op 3) : valid_length_p_typed op n = false :=
  bf_of fun h => by have := (wasm_wal_valid_length_iff op n hop hn).mp h; omega
theorem wasm_wal_frame_size_no_i61_overflow (hop : I61 op) (hn : I61 n) (hvalid : valid_length_p_typed op n = true) :
    4 <= n /\ n <= 16777216 /\ I61 (n + 24) := by
  have := (wasm_wal_valid_length_iff op n hop hn).mp hvalid; unfold I61 inFix61 aFxHalf
  simp only [wal_max_bytes_typed] at *; omega
end WalLen
theorem db_u60_valid_iff (n : Int) : db_u60_valid_p_typed n = true <-> 0 <= n /\ n <= 1152921504606846975 := by
  unfold db_u60_valid_p_typed db_u60_max_typed; split <;> simp <;> omega
theorem db_i61_valid_iff (n : Int) : db_i61_valid_p_typed n = true <->
    -1152921504606846976 <= n /\ n <= 1152921504606846975 := by
  unfold db_i61_valid_p_typed db_i61_max_typed; rw [show db_i61_min_typed = -1152921504606846976 by decide]
  split <;> simp <;> omega
theorem db_u60_implies_i61 (n : Int) (h : db_u60_valid_p_typed n = true) : db_i61_valid_p_typed n = true := by
  rw [db_u60_valid_iff] at h; rw [db_i61_valid_iff]; omega
theorem pager_fixp_eq_db_i61_valid (x : Int) : fixp_typed x = db_i61_valid_p_typed x :=
  Bool.eq_iff_iff.mpr (by rw [db_i61_valid_iff]; simp [fixp_typed, ge_iff_le])
theorem db_row_cap_fits_wal_and_backup_max : db_max_row_bytes_typed = db_max_str_bytes_typed /\
    db_max_row_bytes_typed < wal_max_bytes_typed /\ db_max_row_bytes_typed < backup_max_chunk_size_typed := by decide
theorem pager_layout_word_exact_and_no_overflow (n start : Int) (hn0 : 0 <= n) (hs0 : 0 <= start)
    (hfit : start + n <= 252) : layout_word_typed n start = 64 + (start + n) * 16 + 4096 * 65536 + start * 4294967296
    /\ 0 <= layout_word_typed n start /\ layout_word_typed n start < 1099511627776 := by
  have : layout_word_typed n start = 64 + (start + n) * 16 + 4096 * 65536 + start * 4294967296 := by
    simp (discharger := omega) only [layout_word_typed, aFxAddInt, aFxMulInt, fxF]
  omega
theorem pager_layout_word_bitfields_roundtrip (n start : Int) (hn0 : 0 <= n) (hs0 : 0 <= start)
    (hfit : start + n <= 252) : let w := layout_word_typed n start; w % 65536 = 64 + (start + n) * 16 /\
    64 <= w % 65536 /\ w % 65536 <= 4096 /\ (w / 65536) % 65536 = 4096 /\ (w / 4294967296) % 65536 = start := by
  dsimp only; rw [(pager_layout_word_exact_and_no_overflow n start hn0 hs0 hfit).1]; omega
theorem pager_layout_word_injective (n1 s1 n2 s2 : Int) (hn1 : 0 <= n1) (hs1 : 0 <= s1) (hf1 : s1 + n1 <= 252)
    (hn2 : 0 <= n2) (hs2 : 0 <= s2) (hf2 : s2 + n2 <= 252) (heq : layout_word_typed n1 s1 = layout_word_typed n2 s2) :
    n1 = n2 /\ s1 = s2 := by rw [(pager_layout_word_exact_and_no_overflow n1 s1 hn1 hs1 hf1).1,
      (pager_layout_word_exact_and_no_overflow n2 s2 hn2 hs2 hf2).1] at heq; omega
theorem pager_vacuum_err_codes_positive : 1 <= pv_err_read_typed /\ pv_err_read_typed <= 5 /\ 1 <= pv_err_count_typed /\
    pv_err_count_typed <= 5 /\ 1 <= pv_err_write_typed /\ pv_err_write_typed <= 5 /\ 1 <= pv_err_swap_typed /\
    pv_err_swap_typed <= 5 /\ 1 <= pv_err_inject_typed /\ pv_err_inject_typed <= 5 := by decide
theorem pager_vacuum_err_codes_pairwise_distinct : Ne pv_err_read_typed pv_err_count_typed /\
    Ne pv_err_read_typed pv_err_write_typed /\ Ne pv_err_read_typed pv_err_swap_typed /\
    Ne pv_err_read_typed pv_err_inject_typed /\ Ne pv_err_count_typed pv_err_write_typed /\
    Ne pv_err_count_typed pv_err_swap_typed /\ Ne pv_err_count_typed pv_err_inject_typed /\
    Ne pv_err_write_typed pv_err_swap_typed /\ Ne pv_err_write_typed pv_err_inject_typed /\
    Ne pv_err_swap_typed pv_err_inject_typed := by decide
private abbrev mkSR (s l h : Int) : AVal := make_shardrange (aI s) (aI l) (aI h)
def encodeShardRanges : List (Prod Int (Prod Int Int)) -> AVal
  | [] => AVal.nil | (sid, lo, hi) :: rest => AVal.pair (mkSR sid lo hi) (encodeShardRanges rest)
private theorem sr_proj [AValModel] (s l h : Int64) :
    let v := AlienNative.aOf_Shardrange (AlienNative.Shardrange.mk s l h)
    aIsRawStruct 0 "__struct_shardrange" 3 v = true /\ shardrange_pk_min v = aOfI64 l /\
    shardrange_pk_max v = aOfI64 h := And.intro rfl (And.intro rfl rfl)
private theorem mk_sr_eq {s l h : Int} (hs : I61 s) (hl : I61 l) (hh : I61 h) : mkSR s l h =
    AlienNative.aOf_Shardrange (AlienNative.Shardrange.mk (Int64.ofInt s) (Int64.ofInt l) (Int64.ofInt h)) := by
  simp only [mkSR, make_shardrange, <- aOf64 hs, <- aOf64 hl, <- aOf64 hh, aIn64_aOfI64, aGuard, ite_true,
    AlienNative.aOf_Shardrange]
private abbrev ovSR [AValModel] (s1 l1 h1 s2 l2 h2 : Int) : AVal := ranges_overlap_p (mkSR s1 l1 h1) (mkSR s2 l2 h2)
private theorem sr_ov_eval [AValModel] {s1 l1 h1 s2 l2 h2 : Int} (hs1 : I61 s1) (hl1 : I61 l1) (hh1 : I61 h1)
    (hs2 : I61 s2) (hl2 : I61 l2) (hh2 : I61 h2) :
    ovSR s1 l1 h1 s2 l2 h2 = aOfBool (decide (l1 <= h2 /\ l2 <= h1)) := by
  rw [ovSR, mk_sr_eq hs1 hl1 hh1, mk_sr_eq hs2 hl2 hh2]
  simp only [ranges_overlap_p, sr_proj, aGuardTy, ite_true, aFxLe_aOfI64 _ _ (fxI64 hl1) (fxI64 hh2),
    aFxLe_aOfI64 _ _ (fxI64 hl2) (fxI64 hh1), aTruth_aOfBool, aOfBool_and_ite, aFx61Le, in61S hl1, in61S hh1,
    in61S hl2, in61S hh2]
  apply congrArg aOfBool; apply Bool.eq_iff_iff.mpr; simp only [Bool.and_eq_true, decide_eq_true_eq]
theorem htap_pk_in_range_iff [AValModel] (sid lo hi pk : Int) (hsid : I61 sid) (hlo : I61 lo) (hhi : I61 hi)
    (hpk : I61 pk) : pk_in_range_p (mkSR sid lo hi) (aI pk) = aTrue <-> lo <= pk /\ pk <= hi := by
  rw [mk_sr_eq hsid hlo hhi, <- aOf64 hpk]; simp only [pk_in_range_p, sr_proj, aIn61_aOfI64 (fxI64 hpk), aGuardTy,
    aGuard, ite_true, aFxGe_aOfI64 _ _ (fxI64 hpk) (fxI64 hlo), aFxLe_aOfI64 _ _ (fxI64 hpk) (fxI64 hhi),
    aTruth_aOfBool, aFx61Ge, aFx61Le, in61S hlo, in61S hhi, in61S hpk, decide_eq_true_eq, ge_iff_le]
  by_cases h1 : lo <= pk <;> simp [h1, aOfBool, aBool, aTrue]
section HtapOv
variable [AValModel] (sid1 lo1 hi1 sid2 lo2 hi2 : Int)
theorem htap_ranges_overlap_iff (hs1 : I61 sid1) (hl1 : I61 lo1) (hh1 : I61 hi1) (hs2 : I61 sid2) (hl2 : I61 lo2)
    (hh2 : I61 hi2) : ovSR sid1 lo1 hi1 sid2 lo2 hi2 = aTrue <-> lo1 <= hi2 /\ lo2 <= hi1 := by
  rw [sr_ov_eval hs1 hl1 hh1 hs2 hl2 hh2, alien_aOfBool_eq_aTrue, decide_eq_true_eq]
theorem htap_ranges_overlap_symm (hs1 : I61 sid1) (hl1 : I61 lo1) (hh1 : I61 hi1) (hs2 : I61 sid2) (hl2 : I61 lo2)
    (hh2 : I61 hi2) : ovSR sid1 lo1 hi1 sid2 lo2 hi2 = aTrue <-> ovSR sid2 lo2 hi2 sid1 lo1 hi1 = aTrue := by
  rw [htap_ranges_overlap_iff sid1 lo1 hi1 sid2 lo2 hi2 hs1 hl1 hh1 hs2 hl2 hh2,
      htap_ranges_overlap_iff sid2 lo2 hi2 sid1 lo1 hi1 hs2 hl2 hh2 hs1 hl1 hh1]; exact and_comm
theorem htap_ranges_overlap_witness_iff (hs1 : I61 sid1) (hl1 : I61 lo1) (hh1 : I61 hi1) (hs2 : I61 sid2)
    (hl2 : I61 lo2) (hh2 : I61 hi2) (hne1 : lo1 <= hi1) (hne2 : lo2 <= hi2) :
    ovSR sid1 lo1 hi1 sid2 lo2 hi2 = aTrue <-> exists pk : Int, I61 pk /\
      pk_in_range_p (mkSR sid1 lo1 hi1) (aI pk) = aTrue /\ pk_in_range_p (mkSR sid2 lo2 hi2) (aI pk) = aTrue := by
  rw [htap_ranges_overlap_iff sid1 lo1 hi1 sid2 lo2 hi2 hs1 hl1 hh1 hs2 hl2 hh2]
  refine Iff.intro (fun h => ?_) fun (Exists.intro pk h) => by
    dsimp only at h; rw [htap_pk_in_range_iff sid1 lo1 hi1 pk hs1 hl1 hh1 h.1,
      htap_pk_in_range_iff sid2 lo2 hi2 pk hs2 hl2 hh2 h.1] at h; omega
  let pk := if lo1 <= lo2 then lo2 else lo1; have hpk : I61 pk := by simp only [pk]; split <;> assumption
  exact Exists.intro pk (And.intro hpk (And.intro
    ((htap_pk_in_range_iff sid1 lo1 hi1 pk hs1 hl1 hh1 hpk).mpr (by simp only [pk]; split <;> omega))
    ((htap_pk_in_range_iff sid2 lo2 hi2 pk hs2 hl2 hh2 hpk).mpr (by simp only [pk]; split <;> omega))))
end HtapOv
private theorem nil_simp [AValModel] : aIsOpt (aIsRawStruct 0 "__struct_danroute" 6) AVal.nil = true /\
    aTruth (aNull AVal.nil) = true /\ (forall a b, aTruth (aNull (AVal.pair a b)) = false) := by
  repeat (first | rfl | intro _ | constructor)
theorem htap_check_disjoint_against_iff [AValModel] (sid lo hi : Int) (hs : I61 sid) (hl : I61 lo) (hh : I61 hi)
    (prior : List (Prod Int (Prod Int Int))) (fuel : Nat) (hfuel : prior.length + 1 <= fuel)
    (hprior : forall r, Membership.mem prior r -> I61 r.1 /\ I61 r.2.1 /\ I61 r.2.2) :
    check_disjoint_against fuel (mkSR sid lo hi) (encodeShardRanges prior) = aTrue <->
      forall r, Membership.mem prior r -> Not (lo <= r.2.2 /\ r.2.1 <= hi) := by
  have his : aIsRawStruct 0 "__struct_shardrange" 3 (mkSR sid lo hi) = true := by rw [mk_sr_eq hs hl hh]; rfl
  induction prior generalizing fuel with
  | nil => cases fuel with | zero => omega | succ f =>
    simp only [check_disjoint_against, encodeShardRanges, his, aGuardTy, aIsList, aNull, aTruth, ite_true]
    exact Iff.intro (fun _ _ h => nomatch h) fun _ => trivial
  | cons r tl ih => cases fuel with | zero => omega | succ f =>
    have hr := hprior r (List.Mem.head tl)
    have htl := ih f (by simp at hfuel; omega) fun x hx => hprior x (List.Mem.tail _ hx)
    simp only [check_disjoint_against, encodeShardRanges, his, aGuardTy, aIsList, nil_simp, Bool.false_eq_true,
      ite_true, ite_false, aCar, aCdr, sr_ov_eval hs hl hh hr.1 hr.2.1 hr.2.2, aTruth_aOfBool]
    by_cases hov : lo <= r.2.2 /\ r.2.1 <= hi
    case pos =>
      simp only [hov, aTrue]; exact Iff.intro (fun h => nomatch h) fun h => False.elim (h r (List.Mem.head tl) hov)
    case neg =>
      simp only [hov, decide_false, Bool.false_eq_true, ite_false, htl]
      exact Iff.intro (fun h x hx => by cases hx with | head => exact hov | tail _ hm => exact h x hm)
        fun h x hx => h x (List.Mem.tail r hx)
theorem reactive_sub_offset_exact (id : Int) (hlo : 1 <= id) (hhi : id <= 65) :
    sub_offset_typed id = 24 + (id - 1) * 88 := by
  simp (discharger := omega) only [sub_offset_typed, aFxAddInt, aFxSubInt, aFxMulInt, fxF]
private theorem tbl_off_eq (t : Int) (h0 : 0 <= t) (h1 : t <= 32) : table_offset_typed t = 5656 + t * 4120 := by
  simp only [table_offset_typed, show sub_offset_typed (aFxAddInt subscriptions_typed 1) = 5656 by decide,
    show aFxAddInt 24 (aFxMulInt rows_typed 16) = 4120 by decide]
  simp (discharger := omega) only [aFxAddInt, aFxMulInt, fxF]
theorem reactive_sub_offset_bounds_and_disjoint (id1 id2 : Int) (h1 : 1 <= id1 /\ id1 <= subscriptions_typed)
    (h2 : 1 <= id2 /\ id2 <= subscriptions_typed) : 24 <= sub_offset_typed id1 /\
    sub_offset_typed id1 + 88 <= table_offset_typed 0 /\ sub_offset_typed id1 % 8 = 0 /\ (Ne id1 id2 ->
      sub_offset_typed id1 + 88 <= sub_offset_typed id2 \/ sub_offset_typed id2 + 88 <= sub_offset_typed id1) := by
  simp only [subscriptions_typed] at h1 h2; rw [tbl_off_eq 0 (by omega) (by omega),
    reactive_sub_offset_exact id1 h1.1 (by omega), reactive_sub_offset_exact id2 h2.1 (by omega)]; omega
theorem reactive_table_offset_exact_and_disjoint (t1 t2 : Int) (ht1 : 0 <= t1 /\ t1 <= tables_typed)
    (ht2 : 0 <= t2 /\ t2 <= tables_typed) : table_offset_typed t1 = 5656 + t1 * 4120 /\
    table_offset_typed tables_typed = 137496 /\ table_offset_typed t1 % 8 = 0 /\
    (t1 < t2 -> table_offset_typed t1 + 4120 <= table_offset_typed t2) := by
  simp only [tables_typed] at ht1 ht2; change table_offset_typed t1 = _ /\ table_offset_typed 32 = _ /\ _ /\ _
  rw [tbl_off_eq t1 ht1.1 ht1.2, tbl_off_eq t2 ht2.1 ht2.2, tbl_off_eq 32 (by omega) (by omega)]; omega
theorem reactive_row_offset_bounds_and_disjoint (tid1 idx1 tid2 idx2 : Int) (ht1 : 0 <= tid1 /\ tid1 < tables_typed)
    (hi1 : 0 <= idx1 /\ idx1 < rows_typed) (ht2 : 0 <= tid2 /\ tid2 < tables_typed)
    (hi2 : 0 <= idx2 /\ idx2 < rows_typed) :
    table_offset_typed tid1 + 24 <= row_offset_typed (table_offset_typed tid1) idx1 /\
    row_offset_typed (table_offset_typed tid1) idx1 + 16 <= table_offset_typed (tid1 + 1) /\
    row_offset_typed (table_offset_typed tid1) idx1 + 16 <= table_offset_typed tables_typed /\
    row_offset_typed (table_offset_typed tid1) idx1 % 8 = 0 /\ ((Ne tid1 tid2 \/ Ne idx1 idx2) ->
      row_offset_typed (table_offset_typed tid1) idx1 + 16 <= row_offset_typed (table_offset_typed tid2) idx2 \/
      row_offset_typed (table_offset_typed tid2) idx2 + 16 <= row_offset_typed (table_offset_typed tid1) idx1) := by
  have hrow : forall tbl idx : Int, 0 <= tbl -> tbl <= 137496 -> 0 <= idx -> idx < 256 ->
      row_offset_typed tbl idx = tbl + 24 + idx * 16 :=
    fun _ _ _ _ _ _ => by simp (discharger := omega) only [row_offset_typed, aFxAddInt, aFxMulInt, fxF]
  simp only [tables_typed, rows_typed] at ht1 hi1 ht2 hi2; rw [show table_offset_typed tables_typed = 137496 by decide,
    tbl_off_eq tid1 ht1.1 (by omega), tbl_off_eq (tid1 + 1) (by omega) (by omega), tbl_off_eq tid2 ht2.1 (by omega),
    hrow _ idx1 (by omega) (by omega) hi1.1 hi1.2, hrow _ idx2 (by omega) (by omega) hi2.1 hi2.2]
  repeat (first | exact And.intro (by omega) _ | refine And.intro (by omega) ?_)
  intro h; rcases (by omega : tid1 < tid2 \/ tid1 = tid2 \/ tid2 < tid1) with h1 | rfl | h1 <;> rcases h <;> omega
theorem reactive_signed_word_iff [AValModel] (x : Int) :
    signed_word_p (aI x) = aTrue <-> -9223372036854775808 <= x /\ x <= 9223372036854775807 := by
  rw [show signed_word_p (aI x) = aOfBool (AlienNative.signed_word_p x) by
    simp only [signed_word_p, AlienNative.signed_word_p, aI, aIsInt, aGuardTy, ite_true, alien_aIsFix61_aInt, aGe, aLe,
      aTruth_aBool, alien_aBool_and_ite, alien_aBool_or_ite, aOfBool], alien_aOfBool_eq_aTrue]
  simp only [AlienNative.signed_word_p, aIsFix, aFxHalf, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq,
    ge_iff_le]; omega
theorem reactive_contribution_spec (kind a b v : Int) (hk : I61 kind) :
    contribution_typed kind a b v = if a <= v /\ v <= b then (if kind = 2 then 1 else v) else 0 := by
  simp (discharger := omega) only [contribution_typed, in61S hk, fxF]; split <;> split <;> simp_all
theorem reactive_join_sum_exact_formula (lo hi : Int) (hhi : I61 hi) :
    join_sum_typed lo hi = lo + (hi + (if lo < 0 then 1 else 0)) * 18446744073709551616 := by
  simp (discharger := omega) only [join_sum_typed, in61S hhi, fxF]; split <;> split <;> simp_all <;> omega
theorem reactive_join_sum_split_roundtrip (n : Int) (hlo : -2361183241434822606848 <= n)
    (hhi : n <= 2361183241434822606848) : let r := n % 18446744073709551616; let q := n / 18446744073709551616
    let lo := if r > 9223372036854775807 then r - 18446744073709551616 else r
    (-9223372036854775808 <= lo /\ lo <= 9223372036854775807) /\ I61 q /\ join_sum_typed lo q = n := by
  dsimp only; have hq : I61 (n / 18446744073709551616) := by unfold I61 inFix61 aFxHalf; omega
  rw [reactive_join_sum_exact_formula _ _ hq]; have := Int.emod_nonneg n (by decide : Ne (18446744073709551616 : Int) 0)
  have := Int.emod_lt_of_pos n (by decide : (0 : Int) < 18446744073709551616)
  split <;> split <;> exact And.intro (And.intro (by omega) (by omega)) (And.intro hq (by omega))
theorem reactive_join_sum_injective (lo1 hi1 lo2 hi2 : Int)
    (hlo1 : -9223372036854775808 <= lo1 /\ lo1 <= 9223372036854775807)
    (hlo2 : -9223372036854775808 <= lo2 /\ lo2 <= 9223372036854775807) (hhi1 : I61 hi1) (hhi2 : I61 hi2)
    (heq : join_sum_typed lo1 hi1 = join_sum_typed lo2 hi2) : lo1 = lo2 /\ hi1 = hi2 := by
  rw [reactive_join_sum_exact_formula lo1 hi1 hhi1, reactive_join_sum_exact_formula lo2 hi2 hhi2] at heq
  split at heq <;> split at heq <;> omega
theorem wasm_valid_rows_iff (n : Int) : valid_rows_p_typed n = true <-> 1 <= n /\ n <= 200000 := by
  unfold valid_rows_p_typed max_rows_typed; split <;> simp <;> omega
theorem wasm_valid_rows_staging_byte_bound (n : Int) (h : valid_rows_p_typed n = true) : 24 <= n * 24 /\
    n * 24 <= 4800000 /\ n * 24 < 4294967296 /\ n * 3 <= 600000 := by rw [wasm_valid_rows_iff] at h; omega
theorem wasm_valid_rows_rejects_nonpositive_and_overflow (n : Int) (h : n <= 0 \/ n > max_rows_typed) :
    valid_rows_p_typed n = false := bf_of fun hv => by rw [wasm_valid_rows_iff] at hv; simp [max_rows_typed] at h; omega
theorem alnr_in_p_iff (rk lo hi : Int) (hrk : I61 rk) (hlo : I61 lo) (hhi : I61 hi) :
    in_p_typed rk lo hi = true <-> lo <= rk /\ rk <= hi := by
  simp only [in_p_typed, in61S hrk, in61S hlo, in61S hhi, Bool.and_eq_true, decide_eq_true_eq]
theorem alnr_in_p_empty_interval (rk lo hi : Int) (hrk : I61 rk) (hlo : I61 lo) (hhi : I61 hi) (hempty : hi < lo) :
    in_p_typed rk lo hi = false := bf_of fun h => by have := (alnr_in_p_iff rk lo hi hrk hlo hhi).mp h; omega
theorem alnr_in_p_disjoint_adjacent (rk lo1 hi1 lo2 hi2 : Int) (hrk : I61 rk) (hlo1 : I61 lo1) (hhi1 : I61 hi1)
    (hlo2 : I61 lo2) (hhi2 : I61 hi2) (hsep : hi1 < lo2) :
    Not (in_p_typed rk lo1 hi1 = true /\ in_p_typed rk lo2 hi2 = true) := by
  rw [alnr_in_p_iff rk lo1 hi1 hrk hlo1 hhi1, alnr_in_p_iff rk lo2 hi2 hrk hlo2 hhi2]; omega
theorem alnr_in_p_partition_cover (rk lo1 hi1 hi2 : Int) (hrk : I61 rk) (hlo1 : I61 lo1) (hhi1 : I61 hi1)
    (hlo2 : I61 (hi1 + 1)) (hhi2 : I61 hi2) (hord : lo1 <= hi1 + 1 /\ hi1 + 1 <= hi2) :
    in_p_typed rk lo1 hi2 = true <-> in_p_typed rk lo1 hi1 = true \/ in_p_typed rk (hi1 + 1) hi2 = true := by
  rw [alnr_in_p_iff rk lo1 hi2 hrk hlo1 hhi2, alnr_in_p_iff rk lo1 hi1 hrk hlo1 hhi1,
      alnr_in_p_iff rk (hi1 + 1) hi2 hrk hlo2 hhi2]; omega
theorem alnr_reroute_p_iff (st : Int) (hst : I61 st) :
    reroute_p_typed st = true <-> st = 6 \/ st = 7 \/ st = 8 \/ st = 254 := by
  simp (discharger := omega) only [reroute_p_typed, not_sent_typed, in61S hst, fxF]; split <;> simp_all
theorem alnr_reroute_excludes_lost_and_ok : reroute_p_typed lost_typed = false /\ reroute_p_typed 0 = false /\
    not_sent_typed = 254 /\ lost_typed = 255 /\ Ne not_sent_typed lost_typed := by decide
def mkDanRouteVal (g p lo hi flo fhi : Int) : AVal :=
  AVal.rawStruct 0 "__struct_danroute" [aI g, aI p, aI lo, aI hi, aI flo, aI fhi]
private abbrev mkDR := mkDanRouteVal
private abbrev DRTuple := Prod Int (Prod Int (Prod Int (Prod Int (Prod Int Int))))
private abbrev optPair := aOfOpt (aOfPair aOfInt aOfInt)
private theorem opt_pair_ite (p : Prop) [Decidable p] (a b : Option (Prod Int Int)) :
    (if p then optPair a else optPair b) = optPair (if p then a else b) := by by_cases h : p <;> simp [h]
private def moveNs (slo shi lo hi : Int) : Option (Prod Int Int) := if lo > hi \/ lo < slo \/ hi > shi then none else
  if lo = slo /\ hi = shi then some (1, 0) else if lo = slo then some (aFxAddInt hi 1, shi) else
  if hi = shi then some (slo, aFxSubInt lo 1) else none
private def moveNd (dlo dhi lo hi : Int) : Option (Prod Int Int) := if dlo > dhi then some (lo, hi) else
  if dhi < lo /\ aFxAddInt dhi 1 = lo then some (dlo, hi) else
  if hi < dlo /\ aFxAddInt hi 1 = dlo then some (lo, dhi) else none
private theorem dan_simp [AValModel] (g p l h fl fh : Int) : let r := mkDR g p l h fl fh
    aIsRawStruct 0 "__struct_danroute" 6 r = true /\ aIsOpt (aIsRawStruct 0 "__struct_danroute" 6) r = true /\
    danroute_gid r = aI g /\ danroute_lo r = aI l /\ danroute_hi r = aI h /\ danroute_flo r = aI fl /\
    danroute_fhi r = aI fh /\ aTruth (aNull r) = false := by repeat (first | rfl | constructor)
private abbrev moveR [AValModel] (sg sp slo shi sflo sfhi dg dp dlo dhi dflo dfhi lo hi : Int) : AVal :=
  move_ranges (mkDR sg sp slo shi sflo sfhi) (mkDR dg dp dlo dhi dflo dfhi) (aI lo) (aI hi)
private theorem move_ranges_bridge [AValModel] {sg sp slo shi sflo sfhi dg dp dlo dhi dflo dfhi lo hi : Int}
    (hslo : I61 slo) (hshi : I61 shi) (hdlo : I61 dlo) (hdhi : I61 dhi) (hlo : I61 lo) (hhi : I61 hi) :
    moveR sg sp slo shi sflo sfhi dg dp dlo dhi dflo dfhi lo hi =
      aOfOpt (aOfTuple4 aOfInt aOfInt aOfInt aOfInt) (match moveNs slo shi lo hi, moveNd dlo dhi lo hi
        with | some p, some q => some (p.1, p.2, q.1, q.2) | _, _ => none) := by
  have hc : forall x y, aCons (aI x) (aI y) = optPair (some (x, y)) := fun _ _ => rfl
  simp only [moveR, move_ranges, dan_simp, aGuardTy, aGuard, in61S hlo, in61S hhi, in61S hslo, in61S hshi, in61S hdlo,
    in61S hdhi, aFxGt, aFxLt, aFxEq, aFxAdd, aFxSub, show aIsFix 1 = true from rfl,
    show forall a b, aIsFix (aFxAddInt a b) = true from fun _ _ => alien_isFix_fxWrap _, Bool.and_self, aTruth_aBool,
    alien_aBool_and_ite, alien_aBool_or_ite, ite_true]
  simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, hc, show AVal.nil = optPair none from rfl,
    opt_pair_ite]
  exact alien_aOfOpt_pair_tuple4 (moveNs slo shi lo hi) (moveNd dlo dhi lo hi)
private theorem in_p_part {a b c d : Int} (ha : I61 a) (hb : I61 b) (hc : I61 c) (hd : I61 d)
    (h : a <= b /\ b + 1 = c /\ c <= d) : forall rk : Int, I61 rk ->
    (in_p_typed rk a d = true <-> in_p_typed rk a b = true \/ in_p_typed rk c d = true) /\
    Not (in_p_typed rk a b = true /\ in_p_typed rk c d = true) := fun rk hrk => by
  rw [alnr_in_p_iff rk a d hrk ha hd, alnr_in_p_iff rk a b hrk ha hb, alnr_in_p_iff rk c d hrk hc hd]; omega
section AlnrMove
variable [AValModel] (sg sp slo shi sflo sfhi dg dp dlo dhi dflo dfhi : Int)
theorem alnr_move_ranges_rejects_inverted (lo hi : Int) (hlo : I61 lo) (hhi : I61 hi) (hinv : hi < lo) :
    moveR sg sp slo shi sflo sfhi dg dp dlo dhi dflo dfhi lo hi = AVal.nil := by
  simp only [moveR, move_ranges, dan_simp, aGuardTy, aGuard, in61S hlo, in61S hhi, aFxGt, Bool.and_self,
    decide_eq_true (by omega : lo > hi), aBool, aTruth, aNull, aIsOpt, ite_true]
theorem alnr_move_ranges_rejects_out_of_bounds (lo hi : Int) (hslo : I61 slo) (hshi : I61 shi) (hlo : I61 lo)
    (hhi : I61 hi) (hoob : lo < slo \/ shi < hi \/ (slo < lo /\ hi < shi)) :
    moveR sg sp slo shi sflo sfhi dg dp dlo dhi dflo dfhi lo hi = AVal.nil := by
  by_cases hin : lo <= hi /\ slo < lo /\ hi < shi
  case pos =>
    have hc : (decide (lo > hi) || (decide (lo < slo) || decide (hi > shi))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [moveR, move_ranges, dan_simp, aGuardTy, aGuard, in61S hlo, in61S hhi, in61S hslo, in61S hshi, aFxGt,
      aFxLt, aFxEq, Bool.and_self, aTruth_aBool, alien_aBool_or_ite, hc,
      decide_eq_false (by omega : Not (lo = slo)), decide_eq_false (by omega : Not (hi = shi)),
      show aTruth AVal.nil = false from rfl, Bool.false_eq_true, ite_true, ite_false, ite_self]; rfl
  have hc : (decide (lo > hi) || (decide (lo < slo) || decide (hi > shi))) = true := by
    simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
  simp only [moveR, move_ranges, dan_simp, aGuardTy, aGuard, in61S hlo, in61S hhi, in61S hslo, in61S hshi, aFxGt, aFxLt,
    Bool.and_self, aTruth_aBool, alien_aBool_or_ite, hc, ite_true]; rfl
theorem alnr_move_ranges_prefix_split_conserves_keyspace (hi : Int) (hslo : I61 slo) (hshi : I61 shi) (hdlo : I61 dlo)
    (hdhi : I61 dhi) (hhi : I61 hi) (hhi1 : I61 (hi + 1)) (hord : slo <= hi /\ hi < shi) (hempty : dhi < dlo) :
    moveR sg sp slo shi sflo sfhi dg dp dlo dhi dflo dfhi slo hi = AVal.vec [aI (hi + 1), aI shi, aI slo, aI hi] /\
    (forall rk : Int, I61 rk -> (in_p_typed rk slo shi = true <-> in_p_typed rk (hi + 1) shi = true \/
      in_p_typed rk slo hi = true) /\ Not (in_p_typed rk (hi + 1) shi = true /\ in_p_typed rk slo hi = true)) :=
  And.intro (by rw [move_ranges_bridge hslo hshi hdlo hdhi hslo hhi]; simp (discharger := omega) only [moveNs, moveNd,
    aFxAddInt, in61S hhi, in61S hhi1, fxF, eqT, eqF, or_false, and_false, ite_true, ite_false, aOfOpt, aOfTuple4,
    aOfInt]) fun rk hrk => let hp := in_p_part hslo hhi hhi1 hshi (by omega) rk hrk;
      And.intro (hp.1.trans or_comm) fun h => hp.2 (And.intro h.2 h.1)
theorem alnr_move_ranges_suffix_split_conserves_keyspace (lo : Int) (hslo : I61 slo) (hshi : I61 shi) (hdlo : I61 dlo)
    (hdhi : I61 dhi) (hlo : I61 lo) (hlo1 : I61 (lo - 1)) (hord : slo < lo /\ lo <= shi) (hempty : dhi < dlo) :
    moveR sg sp slo shi sflo sfhi dg dp dlo dhi dflo dfhi lo shi = AVal.vec [aI slo, aI (lo - 1), aI lo, aI shi] /\
    (forall rk : Int, I61 rk -> (in_p_typed rk slo shi = true <-> in_p_typed rk slo (lo - 1) = true \/
      in_p_typed rk lo shi = true) /\ Not (in_p_typed rk slo (lo - 1) = true /\ in_p_typed rk lo shi = true)) :=
  And.intro (by rw [move_ranges_bridge hslo hshi hdlo hdhi hlo hshi]; simp (discharger := omega) only [moveNs, moveNd,
    aFxSubInt, in61S hlo, in61S hlo1, fxF, eqT, eqF, or_false, false_and, ite_true, ite_false, aOfOpt, aOfTuple4,
    aOfInt]) (in_p_part hslo hlo1 hlo hshi (by omega))
theorem alnr_move_ranges_full_merge_conserves_keyspace (hslo : I61 slo) (hshi : I61 shi) (hdlo : I61 dlo)
    (hdhi : I61 dhi) (hord : dlo <= dhi /\ slo <= shi) (hadj : dhi + 1 = slo) :
    moveR sg sp slo shi sflo sfhi dg dp dlo dhi dflo dfhi slo shi = AVal.vec [aI 1, aI 0, aI dlo, aI shi] /\
    (forall rk : Int, I61 rk -> (in_p_typed rk dlo shi = true <->
      in_p_typed rk dlo dhi = true \/ in_p_typed rk slo shi = true)) /\
    (forall e : Int, I61 e -> dlo <= e -> e + 1 < slo ->
      moveR sg sp slo shi sflo sfhi dg dp dlo e dflo dfhi slo shi = AVal.nil) :=
  And.intro (by rw [move_ranges_bridge hslo hshi hdlo hdhi hslo hshi]; simp (discharger := omega) only [moveNs, moveNd,
    aFxAddInt, in61S hdhi, in61S (by rw [hadj]; exact hslo : I61 (dhi + 1)), fxF, eqT, eqF, or_false, and_true,
    ite_true, ite_false, aOfOpt, aOfTuple4, aOfInt])
    (And.intro (fun rk hrk => (in_p_part hdlo hdhi hslo hshi (by omega) rk hrk).1) fun e he hde hgap => by
      have he1 : I61 (e + 1) := by unfold I61 inFix61 aFxHalf at *; omega
      rw [move_ranges_bridge hslo hshi hdlo he hslo hshi]; simp (discharger := omega) only [moveNs, moveNd, aFxAddInt,
        in61S he, in61S he1, fxF, eqT, eqF, or_false, and_false, false_and, and_true, ite_true, ite_false, aOfOpt])
theorem alnr_move_ranges_right_merge_conserves_keyspace (hslo : I61 slo) (hshi : I61 shi) (hdlo : I61 dlo)
    (hdhi : I61 dhi) (hord : slo <= shi /\ dlo <= dhi) (hadj : shi + 1 = dlo) :
    moveR sg sp slo shi sflo sfhi dg dp dlo dhi dflo dfhi slo shi = AVal.vec [aI 1, aI 0, aI slo, aI dhi] /\
    (forall rk : Int, I61 rk -> (in_p_typed rk slo dhi = true <->
      in_p_typed rk slo shi = true \/ in_p_typed rk dlo dhi = true)) :=
  And.intro (by rw [move_ranges_bridge hslo hshi hdlo hdhi hslo hshi]; simp (discharger := omega) only [moveNs, moveNd,
    aFxAddInt, in61S hshi, in61S (by rw [hadj]; exact hdlo : I61 (shi + 1)), fxF, eqT, eqF, or_false, false_and,
    and_true, ite_true, ite_false, aOfOpt, aOfTuple4, aOfInt]) fun rk hrk =>
      (in_p_part hslo hshi hdlo hdhi (by omega) rk hrk).1
end AlnrMove
theorem alnr_move_ranges_rejects_wraparound_merge [AValModel] (sg sp sflo sfhi dg dp dlo dflo dfhi hi : Int)
    (hdlo : I61 dlo) (hhi : I61 hi) (hdnonempty : dlo <= 1152921504606846975) (hhi_lt : hi < dlo - 1) :
    moveR sg sp (-1152921504606846976) hi sflo sfhi dg dp dlo 1152921504606846975 dflo dfhi (-1152921504606846976)
      hi = AVal.nil := by
  rw [move_ranges_bridge (by simp [I61, inFix61, aFxHalf]) hhi hdlo (by simp [I61, inFix61, aFxHalf])
    (by simp [I61, inFix61, aFxHalf]) hhi]; have _ := hdnonempty; unfold I61 inFix61 aFxHalf at hdlo hhi
  simp (discharger := omega) only [moveNs, moveNd, aFxAddInt, fxF, eqT, eqF, or_false, and_false, false_and, and_true,
    ite_true, ite_false, aOfOpt]
def encodeDanRoutes : List DRTuple -> AVal
  | [] => AVal.nil | (g, p, lo, hi, flo, fhi) :: rest => AVal.pair (mkDR g p lo hi flo fhi) (encodeDanRoutes rest)
theorem alnr_route_gid_spec [AValModel] (rs : List DRTuple) (gid : Int) (fuel : Nat) (hgid : I61 gid)
    (hfuel : rs.length + 1 <= fuel) (hvalid : forall r, Membership.mem rs r -> I61 r.1) :
    route_gid fuel (encodeDanRoutes rs) (aI gid) = match rs.find? (fun r => decide (r.1 = gid)) with
      | some (g, p, lo, hi, flo, fhi) => mkDR g p lo hi flo fhi | none => AVal.nil := by
  induction rs generalizing fuel with
  | nil => cases fuel with | zero => omega | succ f =>
    simp only [route_gid, encodeDanRoutes, List.find?_nil, aIsList, aGuardTy, aGuard, in61S hgid, aNull, aTruth, aIsOpt,
      ite_true]
  | cons r rest ih => cases fuel with | zero => omega | succ f =>
    simp only [route_gid, encodeDanRoutes, List.find?_cons, dan_simp, aIsList, aGuardTy, aGuard, in61S hgid,
      in61S (hvalid r (List.Mem.head rest)), aNull, aTruth, Bool.false_eq_true, ite_true, ite_false, aCar, aCdr, aFxEq,
      Bool.and_self]
    by_cases heq : r.1 = gid
    case pos => simp only [heq, decide_true, aBool, dan_simp, ite_true]
    case neg =>
      simp only [heq, decide_false, aBool, Bool.false_eq_true, ite_false,
        ih f (by simp at hfuel; omega) fun x hx => hvalid x (List.Mem.tail r hx)]
      cases rest.find? (fun r => decide (r.1 = gid)) with | none => rfl | some _ => simp only [dan_simp, ite_true]
theorem alnr_route_for_prefers_unfrozen [AValModel] (rs : List DRTuple) (rk : Int) (fuel : Nat) (hrk : I61 rk)
    (hfuel : rs.length + 1 <= fuel) (hvalid : forall r, Membership.mem rs r ->
      I61 r.2.2.1 /\ I61 r.2.2.2.1 /\ I61 r.2.2.2.2.1 /\ I61 r.2.2.2.2.2) :
    route_for fuel (encodeDanRoutes rs) (aI rk) AVal.nil =
      match (rs.find? (fun r => decide ((r.2.2.1 <= rk /\ rk <= r.2.2.2.1) /\
          Not (r.2.2.2.2.1 <= rk /\ rk <= r.2.2.2.2.2)))).or
        (rs.find? (fun r => decide (r.2.2.1 <= rk /\ rk <= r.2.2.2.1))) with
      | some (g, p, lo, hi, flo, fhi) => mkDR g p lo hi flo fhi | none => AVal.nil := by
  have hip : forall a b : Int, I61 a -> I61 b -> in_p (aI rk) (aI a) (aI b) = aOfBool (decide (a <= rk /\ rk <= b)) :=
    fun a b ha hb => by rw [<- aOf64 hrk, <- aOf64 ha, <- aOf64 hb, AlienNative.in_p_aval_bridge _ _ _ (fxI64 hrk)
      (fxI64 ha) (fxI64 hb)]; apply congrArg aOfBool; apply Bool.eq_iff_iff.mpr; simp [AlienNative.in_p, aFx61Le,
      in61S hrk, in61S ha, in61S hb]
  have hopt : forall o : Option DRTuple, aIsOpt (aIsRawStruct 0 "__struct_danroute" 6) (match o with
      | some (g, p, lo, hi, flo, fhi) => mkDR g p lo hi flo fhi | none => AVal.nil) = true := fun o => by
    cases o with | none => rfl | some _ => rfl
  suffices key : forall (rs : List DRTuple) (fuel : Nat) (fb : Option DRTuple), rs.length + 1 <= fuel ->
      (forall r, Membership.mem rs r -> I61 r.2.2.1 /\ I61 r.2.2.2.1 /\ I61 r.2.2.2.2.1 /\ I61 r.2.2.2.2.2) ->
      route_for fuel (encodeDanRoutes rs) (aI rk) (match fb with
        | some (g, p, lo, hi, flo, fhi) => mkDR g p lo hi flo fhi | none => AVal.nil) =
      match (rs.find? (fun r => decide ((r.2.2.1 <= rk /\ rk <= r.2.2.2.1) /\
          Not (r.2.2.2.2.1 <= rk /\ rk <= r.2.2.2.2.2)))).or
        (fb.or (rs.find? (fun r => decide (r.2.2.1 <= rk /\ rk <= r.2.2.2.1)))) with
      | some (g, p, lo, hi, flo, fhi) => mkDR g p lo hi flo fhi | none => AVal.nil from key rs fuel none hfuel hvalid
  intro rs; induction rs with
  | nil => intro fuel fb hfuel _; cases fuel with | zero => simp at hfuel | succ f =>
    simp only [route_for, encodeDanRoutes, aIsList, aGuardTy, aGuard, in61S hrk, hopt fb, nil_simp, ite_true,
      List.find?_nil, Option.or_none, Option.none_or]
  | cons r rest ih => intro fuel fb hfuel hvalid; cases fuel with | zero => simp at hfuel | succ f =>
    have hv := hvalid r (List.Mem.head rest)
    have hrest := fun fb => ih f fb (by simp at hfuel; omega) fun x hx => hvalid x (List.Mem.tail r hx)
    have hskip := hrest fb; have hfirst := hrest (some r)
    by_cases hown : r.2.2.1 <= rk /\ rk <= r.2.2.2.1 <;>
      by_cases hfrz : r.2.2.2.2.1 <= rk /\ rk <= r.2.2.2.2.2 <;> cases fb <;>
      simp only [route_for, encodeDanRoutes, dan_simp, nil_simp, aIsList, aGuardTy, aGuard, in61S hrk, aCar, aCdr,
        hip _ _ hv.1 hv.2.1, hip _ _ hv.2.2.1 hv.2.2.2, hown, hfrz, aNot_aOfBool, aTruth_aOfBool, decide_true,
        decide_false, Bool.not_true, Bool.not_false, Bool.false_eq_true, not_true_eq_false, not_false_eq_true,
        and_true, and_false, and_self, ite_true, ite_false, List.find?_cons,
        Option.some_or, Option.none_or] at hskip hfirst |- <;>
      simp only [hskip, hfirst, hopt, ite_true]
section SqlId
variable (b : Int)
theorem sql_ident_start_iff (hb : I61 b) : ident_start_p_typed b = true <->
    (65 <= b /\ b <= 90) \/ (97 <= b /\ b <= 122) \/ b = 95 := by
  simp (discharger := omega) only [ident_start_p_typed, in61S hb, fxF, Bool.or_eq_true, Bool.and_eq_true,
    decide_eq_true_eq, ge_iff_le]; omega
theorem sql_ident_cont_iff (hb : I61 b) : ident_cont_p_typed b = true <->
    ident_start_p_typed b = true \/ (48 <= b /\ b <= 57) := by
  simp (discharger := omega) only [ident_cont_p_typed, in61S hb, fxF, Bool.or_eq_true, Bool.and_eq_true,
    decide_eq_true_eq, ge_iff_le]
theorem sql_ident_start_subset_cont (hb : I61 b) : (ident_start_p_typed b = true -> ident_cont_p_typed b = true) /\
    (48 <= b /\ b <= 57 -> ident_start_p_typed b = false /\ ident_cont_p_typed b = true) := by
  have hs := sql_ident_start_iff b hb; have hc := sql_ident_cont_iff b hb
  exact And.intro (fun h => hc.mpr (Or.inl h)) fun hd =>
    And.intro (bf_of fun h => by have := hs.mp h; omega) (hc.mpr (Or.inr hd))
theorem sql_ident_cont_printable_ascii_only (hb : I61 b) (hok : ident_cont_p_typed b = true) :
    48 <= b /\ b <= 122 /\ Ne b 0 /\ b >= 32 /\ Ne b 127 /\ b < 128 := by
  rw [sql_ident_cont_iff b hb, sql_ident_start_iff b hb] at hok; omega
theorem sql_ident_cont_excludes_sqli_metachars (hb : I61 b) (hok : ident_cont_p_typed b = true) :
    Ne b 0 /\ Ne b 10 /\ Ne b 13 /\ Ne b 32 /\ Ne b 34 /\ Ne b 39 /\ Ne b 40 /\ Ne b 41 /\ Ne b 42 /\ Ne b 45 /\
    Ne b 46 /\ Ne b 47 /\ Ne b 59 /\ Ne b 92 /\ Ne b 96 := by
  rw [sql_ident_cont_iff b hb, sql_ident_start_iff b hb] at hok; omega
end SqlId
theorem pager_inl_count_exact (ln : Int) (hlo : 0 <= ln) (hhi : ln <= inl_max_typed) :
    inl_count_typed ln = if ln <= 6 then 1 else 1 + ln / 7 := by
  simp only [inl_max_typed] at hhi; have hfb := alien_fdiv_nonneg (a := ln) (b := 7) hlo (by omega)
  unfold inl_count_typed; simp (discharger := omega) only [fxF]; split
  case isTrue _ => simp
  case isFalse _ =>
    simp (discharger := omega) only [aFxAddInt, aFxSubInt, aFxDivInt, fxF]; rw [show ln - 6 + 6 = ln by omega, hfb.1]
    simp (discharger := omega) only [show (7 == (0 : Int)) = false from rfl, Bool.false_eq_true, ite_false, fxF]
theorem pager_inl_count_bounds_and_minimal : inl_max_typed = 64 /\ forall ln : Int, 0 <= ln -> ln <= inl_max_typed ->
    1 <= inl_count_typed ln /\ inl_count_typed ln <= 10 /\ ln <= 6 + 7 * (inl_count_typed ln - 1) /\
    (6 < ln -> 6 + 7 * (inl_count_typed ln - 2) < ln) := by
  refine And.intro rfl fun ln hlo hhi => ?_
  rw [pager_inl_count_exact ln hlo hhi]; simp only [inl_max_typed] at hhi; split <;> omega
theorem pager_inl_count_monotone (ln1 ln2 : Int) (h1 : 0 <= ln1) (h12 : ln1 <= ln2) (h2 : ln2 <= inl_max_typed) :
    inl_count_typed ln1 <= inl_count_typed ln2 := by
  simp only [inl_max_typed] at h2; rw [pager_inl_count_exact ln1 h1 (by simp only [inl_max_typed]; omega),
      pager_inl_count_exact ln2 (by omega) (by simp only [inl_max_typed]; omega)]; split <;> split <;> omega
theorem pager_inl_word_ok_iff (w : Int) (hw : I61 w) :
    inl_word_ok_p_typed w = true <-> 0 <= w /\ w < 72057594037927936 := by
  simp (discharger := omega) only [inl_word_ok_p_typed, in61S hw, fxF, Bool.and_eq_true, decide_eq_true_eq, ge_iff_le]
theorem pager_inl_head_ok_implies_negative_and_bounded (h : Int) (hh : I61 h) (hok : inl_head_ok_p_typed h = true) :
    h < 0 /\ 1 <= inl_head_count_typed h /\ inl_head_count_typed h <= 10 /\
    inl_head_base_typed h + (inl_head_count_typed h - 1) <= 31 := by
  have hkb : 0 <= inl_head_count_typed h /\ inl_head_count_typed h <= 15 := alien_fxAndInt_mask_bounds _ 15 (by omega)
  have hbb : 0 <= inl_head_base_typed h /\ inl_head_base_typed h <= 31 := alien_fxAndInt_mask_bounds _ 31 (by omega)
  simp (discharger := omega) only [inl_head_ok_p_typed, aFxAddInt, aFxSubInt, in61S hh, fxF, Bool.and_eq_true,
    decide_eq_true_eq, ge_iff_le] at hok; omega
theorem pager_inl_head_pack_roundtrip (d k b : Int) (hd : 0 <= d /\ d < 281474976710656) (hk : 1 <= k /\ k <= 10)
    (hb : 0 <= b /\ b + (k - 1) <= 31) : let h := -1152921504606846976 + d + k * 281474976710656 + b * 4503599627370496
    I61 h /\ inl_head_count_typed h = k /\ inl_head_base_typed h = b /\ inl_head_ok_p_typed h = true := by
  intro h; let v : Nat := (d + k * 281474976710656 + b * 4503599627370496).toNat
  have hv : Int.ofNat v = d + k * 281474976710656 + b * 4503599627370496 := by alien_bounds
  have hxor : aFxXorInt h (-1152921504606846976) = Int.ofNat v := by
    rw [alien_fxXorInt_neg_half (by omega) (by omega), hv]; omega
  have hkc : inl_head_count_typed h = k := by simp only [inl_head_count_typed, hxor]; rw [show (48 : Int) = Int.ofNat 48
    from rfl, show (15 : Int) = Int.ofNat (2 ^ 4 - 1) from rfl, alien_fxShrInt_and_mask (by simp only [v]; omega)
    (by decide) (by omega), Int.ofNat_eq_natCast]; omega
  have hbc : inl_head_base_typed h = b := by simp only [inl_head_base_typed, hxor]; rw [show (52 : Int) = Int.ofNat 52
    from rfl, show (31 : Int) = Int.ofNat (2 ^ 5 - 1) from rfl, alien_fxShrInt_and_mask (by simp only [v]; omega)
    (by decide) (by omega), Int.ofNat_eq_natCast]; omega
  refine And.intro (by unfold I61 inFix61 aFxHalf; omega) (And.intro hkc (And.intro hbc ?_))
  simp (discharger := omega) only [inl_head_ok_p_typed, hkc, hbc, hxor, hv, aFxAddInt, aFxSubInt, fxF,
    Bool.and_eq_true, decide_eq_true_eq, ge_iff_le]; omega
end AlienDbTypedPilot
#print axioms AlienDbTypedPilot.backup_u32_valid_iff
#print axioms AlienDbTypedPilot.backup_u32_boundary_edges
#print axioms AlienDbTypedPilot.backup_suite_valid_iff
#print axioms AlienDbTypedPilot.backup_suites_distinct_and_valid
#print axioms AlienDbTypedPilot.backup_constants_well_formed
#print axioms AlienDbTypedPilot.backup_chunk_count_zero_is_one
#print axioms AlienDbTypedPilot.backup_chunk_count_positive_exact
#print axioms AlienDbTypedPilot.backup_total_ciphertext_no_fix61_overflow
#print axioms AlienDbTypedPilot.wasm_wal_u32_iff
#print axioms AlienDbTypedPilot.wasm_wal_u32_agrees_with_backup_u32
#print axioms AlienDbTypedPilot.wasm_wal_valid_length_iff
#print axioms AlienDbTypedPilot.wasm_wal_valid_length_rejects_zero
#print axioms AlienDbTypedPilot.wasm_wal_valid_length_rejects_oversized
#print axioms AlienDbTypedPilot.wasm_wal_valid_length_rejects_unknown_op
#print axioms AlienDbTypedPilot.wasm_wal_frame_size_no_i61_overflow
#print axioms AlienDbTypedPilot.db_u60_valid_iff
#print axioms AlienDbTypedPilot.db_i61_valid_iff
#print axioms AlienDbTypedPilot.db_u60_implies_i61
#print axioms AlienDbTypedPilot.pager_fixp_eq_db_i61_valid
#print axioms AlienDbTypedPilot.db_row_cap_fits_wal_and_backup_max
#print axioms AlienDbTypedPilot.pager_layout_word_exact_and_no_overflow
#print axioms AlienDbTypedPilot.pager_layout_word_bitfields_roundtrip
#print axioms AlienDbTypedPilot.pager_layout_word_injective
#print axioms AlienDbTypedPilot.pager_vacuum_err_codes_positive
#print axioms AlienDbTypedPilot.pager_vacuum_err_codes_pairwise_distinct
#print axioms AlienDbTypedPilot.htap_pk_in_range_iff
#print axioms AlienDbTypedPilot.htap_ranges_overlap_iff
#print axioms AlienDbTypedPilot.htap_ranges_overlap_symm
#print axioms AlienDbTypedPilot.htap_ranges_overlap_witness_iff
#print axioms AlienDbTypedPilot.htap_check_disjoint_against_iff
#print axioms AlienDbTypedPilot.reactive_sub_offset_exact
#print axioms AlienDbTypedPilot.reactive_sub_offset_bounds_and_disjoint
#print axioms AlienDbTypedPilot.reactive_table_offset_exact_and_disjoint
#print axioms AlienDbTypedPilot.reactive_row_offset_bounds_and_disjoint
#print axioms AlienDbTypedPilot.reactive_signed_word_iff
#print axioms AlienDbTypedPilot.reactive_contribution_spec
#print axioms AlienDbTypedPilot.reactive_join_sum_exact_formula
#print axioms AlienDbTypedPilot.reactive_join_sum_split_roundtrip
#print axioms AlienDbTypedPilot.reactive_join_sum_injective
#print axioms AlienDbTypedPilot.wasm_valid_rows_iff
#print axioms AlienDbTypedPilot.wasm_valid_rows_staging_byte_bound
#print axioms AlienDbTypedPilot.wasm_valid_rows_rejects_nonpositive_and_overflow
#print axioms AlienDbTypedPilot.alnr_in_p_iff
#print axioms AlienDbTypedPilot.alnr_in_p_empty_interval
#print axioms AlienDbTypedPilot.alnr_in_p_disjoint_adjacent
#print axioms AlienDbTypedPilot.alnr_in_p_partition_cover
#print axioms AlienDbTypedPilot.alnr_reroute_p_iff
#print axioms AlienDbTypedPilot.alnr_reroute_excludes_lost_and_ok
#print axioms AlienDbTypedPilot.alnr_move_ranges_rejects_inverted
#print axioms AlienDbTypedPilot.alnr_move_ranges_rejects_out_of_bounds
#print axioms AlienDbTypedPilot.alnr_move_ranges_rejects_wraparound_merge
#print axioms AlienDbTypedPilot.alnr_move_ranges_prefix_split_conserves_keyspace
#print axioms AlienDbTypedPilot.alnr_move_ranges_suffix_split_conserves_keyspace
#print axioms AlienDbTypedPilot.alnr_move_ranges_full_merge_conserves_keyspace
#print axioms AlienDbTypedPilot.alnr_move_ranges_right_merge_conserves_keyspace
#print axioms AlienDbTypedPilot.alnr_route_gid_spec
#print axioms AlienDbTypedPilot.alnr_route_for_prefers_unfrozen
#print axioms AlienDbTypedPilot.sql_ident_start_iff
#print axioms AlienDbTypedPilot.sql_ident_cont_iff
#print axioms AlienDbTypedPilot.sql_ident_start_subset_cont
#print axioms AlienDbTypedPilot.sql_ident_cont_printable_ascii_only
#print axioms AlienDbTypedPilot.sql_ident_cont_excludes_sqli_metachars
#print axioms AlienDbTypedPilot.pager_inl_count_exact
#print axioms AlienDbTypedPilot.pager_inl_count_bounds_and_minimal
#print axioms AlienDbTypedPilot.pager_inl_count_monotone
#print axioms AlienDbTypedPilot.pager_inl_word_ok_iff
#print axioms AlienDbTypedPilot.pager_inl_head_ok_implies_negative_and_bounded
#print axioms AlienDbTypedPilot.pager_inl_head_pack_roundtrip
