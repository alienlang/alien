import AlienDbExtracted

/-
  Formal safety proofs directly over real shipped AlienDB code extracted by `alien-lean`
  from six production `lib/db/*.aln` modules (zero hand-transcribed models):
    1. `lib/db/backup_enc.aln`      -- ADBE v1 u32/suite/chunk-count/tag-overhead fix61 bounds
    2. `lib/db/embed_wasm_wal.aln`  -- ADBW v2/v3 frame u32/frame-length/opcode/overflow bounds
    3. `lib/db/types.aln`           -- Core u60/i61 range predicates & row/string size caps
    4. `lib/db/pager_wb.aln`        -- APG1 `fixp` parity & packed `layout_word` bitfield injectivity
    5. `lib/db/pager_vacuum.aln`    -- Online vacuum error-code positivity & pairwise distinctness
    6. `lib/db/dw_dist_htap.aln`    -- Multi-shard Zero-ETL HTAP `ShardRange` ownership & disjointness
-/

set_option maxRecDepth 4096
set_option linter.unusedSimpArgs false
set_option linter.unusedSectionVars false

namespace AlienDbExtractedProof

open AlienPrelude
open AlienDbExtracted

variable [AValModel]

-- ---------------------------------------------------------------------------
-- Shared 61-bit fixnum helpers
-- ---------------------------------------------------------------------------

/-- Signed 61-bit Alien fixnum domain: `[-2^60, 2^60 - 1]`. -/
def inFix61 (n : Int) : Prop := -aFxHalf ≤ n ∧ n < aFxHalf

private theorem isFix_of_inFix61 {n : Int} (h : inFix61 n) : aIsFix n = true := by
  simpa only [aIsFix, decide_eq_true_eq, ge_iff_le, inFix61] using h

private theorem in61_of_inFix61 {n : Int} (h : inFix61 n) : aIn61 (AVal.int n) = true := by
  have hf := isFix_of_inFix61 h
  simp only [aIn61, aIsFix, aFxHalf, decide_eq_true_eq] at *
  omega

private theorem in64_of_inFix61 {n : Int} (h : inFix61 n) : aIn64 (AVal.int n) = true := by
  have hf := isFix_of_inFix61 h
  simp only [aIn64, aIsFix, aFxHalf, decide_eq_true_eq] at *
  omega

private theorem aFxWrap_eq_self {n : Int} (h : inFix61 n) : aFxWrap n = n := by
  unfold aFxWrap inFix61 at *
  change (if n % 2305843009213693952 ≥ 1152921504606846976 then
    n % 2305843009213693952 - 2305843009213693952 else n % 2305843009213693952) = n
  change -1152921504606846976 ≤ n ∧ n < 1152921504606846976 at h
  split <;> omega

private theorem wrap_0 : aFxWrap 0 = 0 := rfl
private theorem wrap_1 : aFxWrap 1 = 1 := rfl
private theorem wrap_2 : aFxWrap 2 = 2 := rfl
private theorem wrap_3 : aFxWrap 3 = 3 := rfl
private theorem wrap_4 : aFxWrap 4 = 4 := rfl
private theorem wrap_16 : aFxWrap 16 = 16 := rfl
private theorem wrap_22 : aFxWrap 22 = 22 := rfl
private theorem wrap_64 : aFxWrap 64 = 64 := rfl
private theorem wrap_4096 : aFxWrap 4096 = 4096 := rfl
private theorem wrap_65536 : aFxWrap 65536 = 65536 := rfl
private theorem wrap_16777216 : aFxWrap 16777216 = 16777216 := rfl
private theorem wrap_4294967295 : aFxWrap 4294967295 = 4294967295 := rfl
private theorem wrap_4294967296 : aFxWrap 4294967296 = 4294967296 := rfl

private theorem fxAddInt_eq {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a + b)) :
    aFxAddInt a b = a + b := by
  simp only [aFxAddInt, aFxWrap_eq_self ha, aFxWrap_eq_self hb, aFxWrap_eq_self hab]

private theorem fxSubInt_eq {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a - b)) :
    aFxSubInt a b = a - b := by
  simp only [aFxSubInt, aFxWrap_eq_self ha, aFxWrap_eq_self hb, aFxWrap_eq_self hab]

private theorem fxMulInt_eq {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a * b)) :
    aFxMulInt a b = a * b := by
  simp only [aFxMulInt, aFxWrap_eq_self ha, aFxWrap_eq_self hb, aFxWrap_eq_self hab]

private theorem inFix61_of_bounds {n : Int} (hlo : -1152921504606846976 ≤ n) (hhi : n < 1152921504606846976) :
    inFix61 n := by
  exact ⟨hlo, hhi⟩

-- ===========================================================================
-- 1. `lib/db/backup_enc.aln` -- ADBE v1 Encrypted Backup Bounds & Suite Safety
-- ===========================================================================

/-- `backup_enc.u32-valid-p` accepts a 61-bit fixnum iff it lies in `[0, 2^32 - 1]`. -/
theorem backup_u32_valid_iff (v : Int) (hv : inFix61 v) :
    u32_valid_p_typed v = true ↔ 0 ≤ v ∧ v < 4294967296 := by
  simp only [u32_valid_p_typed, Bool.and_eq_true, decide_eq_true_eq,
    aFxWrap_eq_self hv, wrap_0, wrap_4294967296, ge_iff_le]

/-- `backup_enc.u32-valid-p` accepts 0 and 2^32 - 1 and rejects -1 and 2^32. -/
theorem backup_u32_boundary_edges :
    u32_valid_p_typed (-1) = false ∧
    u32_valid_p_typed 0 = true ∧
    u32_valid_p_typed 4294967295 = true ∧
    u32_valid_p_typed 4294967296 = false := by
  exact ⟨rfl, rfl, rfl, rfl⟩

/-- `backup_enc.suite-valid-p` accepts a 61-bit fixnum iff it is Suite 1 (ChaCha20-Poly1305) or Suite 2 (AES-256-GCM-SIV). -/
theorem backup_suite_valid_iff (suite : Int) (hs : inFix61 suite) :
    suite_valid_p_typed suite = true ↔ suite = 1 ∨ suite = 2 := by
  simp only [suite_valid_p_typed, backup_cipher_chacha20_poly1305_typed,
    backup_cipher_aes256_gcm_siv_typed, aFxWrap_eq_self hs, wrap_1, wrap_2]
  by_cases h1 : suite = 1
  · simp [h1]
  · simp [h1]

/-- ADBE v1 Suite 1 and Suite 2 identifiers are distinct and both accepted by `suite-valid-p`. -/
theorem backup_suites_distinct_and_valid :
    backup_cipher_chacha20_poly1305_typed ≠ backup_cipher_aes256_gcm_siv_typed ∧
    suite_valid_p_typed backup_cipher_chacha20_poly1305_typed = true ∧
    suite_valid_p_typed backup_cipher_aes256_gcm_siv_typed = true := by
  exact ⟨by decide, rfl, rfl⟩

/-- ADBE v1 header/tag/version constants and default/max chunk sizes are well-formed. -/
theorem backup_constants_well_formed :
    backup_version_typed = 1 ∧
    backup_header_len_typed = 64 ∧
    backup_tag_len_typed = 16 ∧
    1 ≤ backup_default_chunk_size_typed ∧
    backup_default_chunk_size_typed ≤ backup_max_chunk_size_typed := by
  exact ⟨rfl, rfl, rfl, by decide, by decide⟩

/-- An empty backup payload (`plaintext_len = 0`) produces exactly 1 authenticated chunk. -/
theorem backup_chunk_count_zero_is_one (csize : Int) (hc : inFix61 csize) :
    compute_chunk_count (AVal.int 0) (AVal.int csize) = AVal.int 1 := by
  simp only [compute_chunk_count, aGuard, aRet61, in61_of_inFix61 hc,
    show aIn61 (AVal.int 0) = true by rfl, show aIn61 (AVal.int 1) = true by rfl,
    show aFxEq (AVal.int 0) (AVal.int 0) = aTrue by rfl, aTruth, ite_true]

/-- For positive plaintext length and valid chunk size, `compute_chunk_count` computes exact ceiling division `((ptlen - 1) / csize) + 1 >= 1`, covering every plaintext byte. -/
theorem backup_chunk_count_positive_exact (ptlen csize : Int)
    (hpt0 : 0 < ptlen) (hpt : inFix61 ptlen)
    (hc0 : 0 < csize) (hcm : csize ≤ backup_max_chunk_size_typed) :
    compute_chunk_count (AVal.int ptlen) (AVal.int csize) = AVal.int (Int.fdiv (ptlen - 1) csize + 1) ∧
    1 ≤ Int.fdiv (ptlen - 1) csize + 1 ∧
    ptlen ≤ (Int.fdiv (ptlen - 1) csize + 1) * csize := by
  have hc : inFix61 csize := by
    simp only [backup_max_chunk_size_typed] at hcm
    exact inFix61_of_bounds (by omega) (by omega)
  have hpm1 : inFix61 (ptlen - 1) := by
    unfold inFix61 aFxHalf at *
    omega
  have hq_nonneg : 0 ≤ Int.fdiv (ptlen - 1) csize := Int.fdiv_nonneg (by omega) (by omega)
  have hq_le : Int.fdiv (ptlen - 1) csize ≤ ptlen - 1 := by
    have hmul : Int.fdiv (ptlen - 1) csize * csize ≤ ptlen - 1 := by
      have hdiv := Int.ediv_mul_le (ptlen - 1) (by omega : csize ≠ 0)
      have hfeq : Int.fdiv (ptlen - 1) csize = (ptlen - 1) / csize :=
        Int.fdiv_eq_ediv_of_nonneg (ptlen - 1) (by omega)
      rw [hfeq]
      exact hdiv
    have h1 : Int.fdiv (ptlen - 1) csize * 1 ≤ Int.fdiv (ptlen - 1) csize * csize :=
      Int.mul_le_mul_of_nonneg_left (by omega) hq_nonneg
    omega
  have hq_fix : inFix61 (Int.fdiv (ptlen - 1) csize) := by
    unfold inFix61 aFxHalf at *
    omega
  have hq1_fix : inFix61 (Int.fdiv (ptlen - 1) csize + 1) := by
    unfold inFix61 aFxHalf at *
    omega
  have hne0 : aFxEq (AVal.int ptlen) (AVal.int 0) = AVal.nil := by
    simp only [aFxEq, isFix_of_inFix61 hpt, show aIsFix 0 = true by rfl, Bool.and_self, ite_true]
    have hne : ptlen ≠ 0 := by omega
    simp [hne, aBool]
  have hsub : aFxSub (AVal.int ptlen) (AVal.int 1) = AVal.int (ptlen - 1) := by
    simp only [aFxSub, isFix_of_inFix61 hpt, show aIsFix 1 = true by rfl, Bool.and_self, ite_true,
      fxSubInt_eq hpt (inFix61_of_bounds (by omega) (by omega)) hpm1]
  have hdiv : aFxDiv (AVal.int (ptlen - 1)) (AVal.int csize) = AVal.int (Int.fdiv (ptlen - 1) csize) := by
    have hcb : (csize == 0) = false := by
      simp only [beq_eq_false_iff_ne]
      omega
    simp only [aFxDiv, isFix_of_inFix61 hpm1, isFix_of_inFix61 hc, Bool.and_self, Bool.not_true,
      Bool.false_eq_true, ite_false, hcb, aFxWrap_eq_self hq_fix]
  have hadd : aFxAdd (AVal.int (Int.fdiv (ptlen - 1) csize)) (AVal.int 1) =
      AVal.int (Int.fdiv (ptlen - 1) csize + 1) := by
    simp only [aFxAdd, isFix_of_inFix61 hq_fix, show aIsFix 1 = true by rfl, Bool.and_self, ite_true,
      fxAddInt_eq hq_fix (inFix61_of_bounds (by omega) (by omega)) hq1_fix]
  have hcov : ptlen ≤ (Int.fdiv (ptlen - 1) csize + 1) * csize := by
    have hfeq : Int.fdiv (ptlen - 1) csize = (ptlen - 1) / csize :=
      Int.fdiv_eq_ediv_of_nonneg (ptlen - 1) (by omega)
    rw [hfeq]
    have hmod_lt : (ptlen - 1) % csize < csize := Int.emod_lt_of_pos (ptlen - 1) hc0
    have hdm : csize * ((ptlen - 1) / csize) + (ptlen - 1) % csize = ptlen - 1 :=
      Int.mul_ediv_add_emod (ptlen - 1) csize
    have hcomm : ((ptlen - 1) / csize + 1) * csize = csize * ((ptlen - 1) / csize) + csize := by
      rw [Int.add_mul, Int.one_mul, Int.mul_comm]
    omega
  refine ⟨?_, by omega, hcov⟩
  simp only [compute_chunk_count, aGuard, aRet61, in61_of_inFix61 hpt, in61_of_inFix61 hc,
    ite_true, hne0, aTruth, Bool.false_eq_true, ite_false, hsub, hdiv, hadd,
    in61_of_inFix61 hq1_fix]

/-- For any payload up to `2^50` bytes (~1 PiB) and valid chunk size, the ADBE v1 header + ciphertext + per-chunk 16-byte AEAD tag overhead (Suites 1 & 2) never overflows 61-bit fixnums. -/
theorem backup_total_ciphertext_no_fix61_overflow (ptlen csize : Int)
    (hpt0 : 0 ≤ ptlen) (hptm : ptlen ≤ 1125899906842624)
    (hc0 : 0 < csize) (hcm : csize ≤ backup_max_chunk_size_typed) :
    let ccnt := if ptlen = 0 then 1 else Int.fdiv (ptlen - 1) csize + 1
    compute_chunk_count (AVal.int ptlen) (AVal.int csize) = AVal.int ccnt ∧
    inFix61 (backup_header_len_typed + ptlen + ccnt * backup_tag_len_typed) := by
  have hpt : inFix61 ptlen := inFix61_of_bounds (by omega) (by omega)
  have hc : inFix61 csize := by
    simp only [backup_max_chunk_size_typed] at hcm
    exact inFix61_of_bounds (by omega) (by omega)
  by_cases hz : ptlen = 0
  · subst hz
    simp only [ite_true, backup_header_len_typed, backup_tag_len_typed]
    exact ⟨backup_chunk_count_zero_is_one csize hc, inFix61_of_bounds (by omega) (by omega)⟩
  · have hpos : 0 < ptlen := by omega
    have hex := backup_chunk_count_positive_exact ptlen csize hpos hpt hc0 hcm
    have hq_nonneg : 0 ≤ Int.fdiv (ptlen - 1) csize := Int.fdiv_nonneg (by omega) (by omega)
    have hq_le : Int.fdiv (ptlen - 1) csize ≤ ptlen - 1 := by
      have hfeq : Int.fdiv (ptlen - 1) csize = (ptlen - 1) / csize :=
        Int.fdiv_eq_ediv_of_nonneg (ptlen - 1) (by omega)
      have hdiv := Int.ediv_mul_le (ptlen - 1) (by omega : csize ≠ 0)
      rw [hfeq]
      have h1 : (ptlen - 1) / csize * 1 ≤ (ptlen - 1) / csize * csize :=
        Int.mul_le_mul_of_nonneg_left (by omega) (by rw [← hfeq]; exact hq_nonneg)
      omega
    simp only [hz, ite_false, backup_header_len_typed, backup_tag_len_typed]
    exact ⟨hex.1, inFix61_of_bounds (by omega) (by omega)⟩

-- ===========================================================================
-- 2. `lib/db/embed_wasm_wal.aln` -- ADBW v2/v3 frame: Portable WAL Framing & Bounds
-- ===========================================================================

/-- `embed_wasm_wal.u32?` accepts a 61-bit fixnum iff it lies in `[0, 2^32 - 1]`. -/
theorem wasm_wal_u32_iff (n : Int) (hn : inFix61 n) :
    u32_p_typed n = true ↔ 0 ≤ n ∧ n ≤ 4294967295 := by
  simp only [u32_p_typed, Bool.and_eq_true, decide_eq_true_eq,
    aFxWrap_eq_self hn, wrap_0, wrap_4294967295, ge_iff_le]

/-- Cross-module parity: `embed_wasm_wal.u32?` and `backup_enc.u32-valid-p` agree on every 61-bit fixnum. -/
theorem wasm_wal_u32_agrees_with_backup_u32 (n : Int) (hn : inFix61 n) :
    u32_p_typed n = u32_valid_p_typed n := by
  apply Bool.eq_iff_iff.mpr
  rw [wasm_wal_u32_iff n hn, backup_u32_valid_iff n hn]
  omega

/-- Exact characterization of `embed_wasm_wal.valid-length?` across all opcodes and payload lengths. -/
theorem wasm_wal_valid_length_iff (op n : Int) (hop : inFix61 op) (hn : inFix61 n) :
    valid_length_p_typed op n = true ↔
      n ≤ wal_max_bytes_typed ∧
      ((op = 1 ∧ 22 ≤ n) ∨ (op = 2 ∧ n = 16) ∨ (op = 3 ∧ 4 ≤ n)) := by
  simp only [valid_length_p_typed, wal_max_bytes_typed, Bool.and_eq_true, decide_eq_true_eq,
    aFxWrap_eq_self hop, aFxWrap_eq_self hn, wrap_1, wrap_2, wrap_3, wrap_4, wrap_16, wrap_22,
    wrap_16777216]
  by_cases h1 : op = 1
  · subst h1; simp [ge_iff_le]
  · by_cases h2 : op = 2
    · subst h2; simp
    · by_cases h3 : op = 3
      · subst h3; simp [ge_iff_le]
      · simp [h1, h2, h3]

/-- `embed_wasm_wal.valid-length?` rejects zero-length payloads for every opcode. -/
theorem wasm_wal_valid_length_rejects_zero (op : Int) (hop : inFix61 op) :
    valid_length_p_typed op 0 = false := by
  cases h : valid_length_p_typed op 0 with
  | false => rfl
  | true =>
    have hiff := (wasm_wal_valid_length_iff op 0 hop (inFix61_of_bounds (by omega) (by omega))).mp h
    omega

/-- `embed_wasm_wal.valid-length?` rejects any payload larger than `WAL-MAX-BYTES` (16 MiB). -/
theorem wasm_wal_valid_length_rejects_oversized (op n : Int) (hop : inFix61 op) (hn : inFix61 n)
    (hbig : wal_max_bytes_typed < n) :
    valid_length_p_typed op n = false := by
  cases h : valid_length_p_typed op n with
  | false => rfl
  | true =>
    have hiff := (wasm_wal_valid_length_iff op n hop hn).mp h
    omega

/-- `embed_wasm_wal.valid-length?` rejects every unknown opcode outside `{1, 2, 3}`. -/
theorem wasm_wal_valid_length_rejects_unknown_op (op n : Int) (hop : inFix61 op) (hn : inFix61 n)
    (h1 : op ≠ 1) (h2 : op ≠ 2) (h3 : op ≠ 3) :
    valid_length_p_typed op n = false := by
  cases h : valid_length_p_typed op n with
  | false => rfl
  | true =>
    have hiff := (wasm_wal_valid_length_iff op n hop hn).mp h
    omega

/-- Any accepted ADBW v2/v3 frame payload has length in `[4, 16777216]`, so the total frame size `n + 24` never overflows 61-bit fixnums. -/
theorem wasm_wal_frame_size_no_i61_overflow (op n : Int) (hop : inFix61 op) (hn : inFix61 n)
    (hvalid : valid_length_p_typed op n = true) :
    4 ≤ n ∧ n ≤ 16777216 ∧ inFix61 (n + 24) := by
  have hiff := (wasm_wal_valid_length_iff op n hop hn).mp hvalid
  simp only [wal_max_bytes_typed] at hiff
  refine ⟨by omega, by omega, inFix61_of_bounds (by omega) (by omega)⟩

-- ===========================================================================
-- 3. `lib/db/types.aln` & `lib/db/pager_wb.aln` -- Range Parity & Page Layout Word
-- ===========================================================================

/-- `db.types.db-u60-valid-p` accepts an integer iff it lies in `[0, 2^60 - 1]`. -/
theorem db_u60_valid_iff (n : Int) :
    db_u60_valid_p_typed n = true ↔ 0 ≤ n ∧ n ≤ 1152921504606846975 := by
  unfold db_u60_valid_p_typed db_u60_max_typed
  split
  · simp only [decide_eq_true_eq]; constructor <;> intro h <;> omega
  · simp only [Bool.false_eq_true, false_iff]; omega

/-- `db.types.db-i61-valid-p` accepts an integer iff it lies in `[-2^60, 2^60 - 1]`. -/
theorem db_i61_valid_iff (n : Int) :
    db_i61_valid_p_typed n = true ↔ -1152921504606846976 ≤ n ∧ n ≤ 1152921504606846975 := by
  unfold db_i61_valid_p_typed db_i61_min_typed db_i61_max_typed
  split
  · simp only [decide_eq_true_eq]; constructor <;> intro h <;> omega
  · simp only [Bool.false_eq_true, false_iff]; omega

/-- Every valid unsigned 60-bit metadata value is also a valid signed 61-bit fixnum. -/
theorem db_u60_implies_i61 (n : Int) (h : db_u60_valid_p_typed n = true) :
    db_i61_valid_p_typed n = true := by
  rw [db_u60_valid_iff] at h
  rw [db_i61_valid_iff]
  omega

/-- Cross-module parity: `pager_wb.fixp` and `db.types.db-i61-valid-p` agree on every integer. -/
theorem pager_fixp_eq_db_i61_valid (x : Int) :
    fixp_typed x = db_i61_valid_p_typed x := by
  apply Bool.eq_iff_iff.mpr
  rw [db_i61_valid_iff]
  simp only [fixp_typed, Bool.and_eq_true, decide_eq_true_eq, ge_iff_le]

/-- Core row/string size limits (4 MiB) fit strictly inside both `WAL-MAX-BYTES` and `BACKUP-MAX-CHUNK-SIZE` (16 MiB). -/
theorem db_row_cap_fits_wal_and_backup_max :
    db_max_row_bytes_typed = db_max_str_bytes_typed ∧
    db_max_row_bytes_typed < wal_max_bytes_typed ∧
    db_max_row_bytes_typed < backup_max_chunk_size_typed := by
  exact ⟨rfl, by decide, by decide⟩

/-- For any valid APG1 slot range `0 <= n`, `0 <= start`, `start + n <= 252`, `pager_wb.layout-word` computes the exact unwrapping 40-bit packed header word `64 + (start + n) * 16 + 4096 * 65536 + start * 2^32`. -/
theorem pager_layout_word_exact_and_no_overflow (n start : Int)
    (hn0 : 0 ≤ n) (hs0 : 0 ≤ start) (hfit : start + n ≤ 252) :
    layout_word_typed n start = 64 + (start + n) * 16 + 4096 * 65536 + start * 4294967296 ∧
    0 ≤ layout_word_typed n start ∧
    layout_word_typed n start < 1099511627776 := by
  have hs_fix : inFix61 start := inFix61_of_bounds (by omega) (by omega)
  have hn_fix : inFix61 n := inFix61_of_bounds (by omega) (by omega)
  have hsn_fix : inFix61 (start + n) := inFix61_of_bounds (by omega) (by omega)
  have h16_fix : inFix61 16 := inFix61_of_bounds (by omega) (by omega)
  have h64_fix : inFix61 64 := inFix61_of_bounds (by omega) (by omega)
  have hmul16_fix : inFix61 ((start + n) * 16) := inFix61_of_bounds (by omega) (by omega)
  have hfs_fix : inFix61 (64 + (start + n) * 16) := inFix61_of_bounds (by omega) (by omega)
  have h4096_fix : inFix61 4096 := inFix61_of_bounds (by omega) (by omega)
  have h65536_fix : inFix61 65536 := inFix61_of_bounds (by omega) (by omega)
  have hfe_fix : inFix61 (4096 * 65536) := inFix61_of_bounds (by omega) (by omega)
  have hlo32_fix : inFix61 (64 + (start + n) * 16 + 4096 * 65536) := inFix61_of_bounds (by omega) (by omega)
  have h2p32_fix : inFix61 4294967296 := inFix61_of_bounds (by omega) (by omega)
  have hhi_fix : inFix61 (start * 4294967296) := inFix61_of_bounds (by omega) (by omega)
  have htot_fix : inFix61 (64 + (start + n) * 16 + 4096 * 65536 + start * 4294967296) :=
    inFix61_of_bounds (by omega) (by omega)
  have heq : layout_word_typed n start = 64 + (start + n) * 16 + 4096 * 65536 + start * 4294967296 := by
    simp only [layout_word_typed,
      fxAddInt_eq hs_fix hn_fix hsn_fix,
      fxMulInt_eq hsn_fix h16_fix hmul16_fix,
      fxAddInt_eq h64_fix hmul16_fix hfs_fix,
      fxMulInt_eq h4096_fix h65536_fix hfe_fix,
      fxAddInt_eq hfs_fix hfe_fix hlo32_fix,
      fxMulInt_eq hs_fix h2p32_fix hhi_fix,
      fxAddInt_eq hlo32_fix hhi_fix htot_fix]
  exact ⟨heq, by omega, by omega⟩

/-- The three 16-bit lanes of `pager_wb.layout-word` round-trip cleanly: `free_start` in `[64, 4096]`, `free_end = 4096`, and `start` in `[0, 252]`. -/
theorem pager_layout_word_bitfields_roundtrip (n start : Int)
    (hn0 : 0 ≤ n) (hs0 : 0 ≤ start) (hfit : start + n ≤ 252) :
    let w := layout_word_typed n start
    w % 65536 = 64 + (start + n) * 16 ∧
    64 ≤ w % 65536 ∧
    w % 65536 ≤ 4096 ∧
    (w / 65536) % 65536 = 4096 ∧
    (w / 4294967296) % 65536 = start := by
  have heq := (pager_layout_word_exact_and_no_overflow n start hn0 hs0 hfit).1
  dsimp only
  rw [heq]
  omega

/-- `pager_wb.layout-word` is injective on valid APG1 `(n, start)` pairs: a packed page layout word uniquely determines both `n` and `start`. -/
theorem pager_layout_word_injective (n1 s1 n2 s2 : Int)
    (hn1 : 0 ≤ n1) (hs1 : 0 ≤ s1) (hf1 : s1 + n1 ≤ 252)
    (hn2 : 0 ≤ n2) (hs2 : 0 ≤ s2) (hf2 : s2 + n2 ≤ 252)
    (heq : layout_word_typed n1 s1 = layout_word_typed n2 s2) :
    n1 = n2 ∧ s1 = s2 := by
  have h1 := (pager_layout_word_exact_and_no_overflow n1 s1 hn1 hs1 hf1).1
  have h2 := (pager_layout_word_exact_and_no_overflow n2 s2 hn2 hs2 hf2).1
  rw [h1, h2] at heq
  omega

-- ===========================================================================
-- 4. `lib/db/pager_vacuum.aln` -- Online Vacuum Error-Code Distinctness
-- ===========================================================================

/-- All five `pager_vacuum` failure codes are strictly positive and bounded in `[1, 5]`. -/
theorem pager_vacuum_err_codes_positive :
    1 ≤ pv_err_read_typed ∧ pv_err_read_typed ≤ 5 ∧
    1 ≤ pv_err_count_typed ∧ pv_err_count_typed ≤ 5 ∧
    1 ≤ pv_err_write_typed ∧ pv_err_write_typed ≤ 5 ∧
    1 ≤ pv_err_swap_typed ∧ pv_err_swap_typed ≤ 5 ∧
    1 ≤ pv_err_inject_typed ∧ pv_err_inject_typed ≤ 5 := by
  exact ⟨by decide, by decide, by decide, by decide, by decide, by decide, by decide, by decide, by decide, by decide⟩

/-- All five `pager_vacuum` failure codes are pairwise distinct, preventing any error-mode aliasing. -/
theorem pager_vacuum_err_codes_pairwise_distinct :
    pv_err_read_typed ≠ pv_err_count_typed ∧
    pv_err_read_typed ≠ pv_err_write_typed ∧
    pv_err_read_typed ≠ pv_err_swap_typed ∧
    pv_err_read_typed ≠ pv_err_inject_typed ∧
    pv_err_count_typed ≠ pv_err_write_typed ∧
    pv_err_count_typed ≠ pv_err_swap_typed ∧
    pv_err_count_typed ≠ pv_err_inject_typed ∧
    pv_err_write_typed ≠ pv_err_swap_typed ∧
    pv_err_write_typed ≠ pv_err_inject_typed ∧
    pv_err_swap_typed ≠ pv_err_inject_typed := by
  exact ⟨by decide, by decide, by decide, by decide, by decide,
         by decide, by decide, by decide, by decide, by decide⟩

-- ===========================================================================
-- 5. `lib/db/dw_dist_htap.aln` -- Multi-Shard Zero-ETL HTAP Disjoint Ownership
-- ===========================================================================

/-- Encode a pure list of `(shard_id, pk_min, pk_max)` triples into the extracted `ShardRange` AVal list. -/
def encodeShardRanges : List (Int × Int × Int) → AVal
  | [] => AVal.nil
  | (sid, lo, hi) :: rest =>
    AVal.pair (make_shardrange (AVal.int sid) (AVal.int lo) (AVal.int hi)) (encodeShardRanges rest)

private theorem shardRangesListValid (rs : List (Int × Int × Int)) :
    aIsList (encodeShardRanges rs) = true := by
  cases rs with
  | nil => rfl
  | cons r rs => rfl

private theorem make_shardrange_eval (sid lo hi : Int)
    (hsid : inFix61 sid) (hlo : inFix61 lo) (hhi : inFix61 hi) :
    make_shardrange (AVal.int sid) (AVal.int lo) (AVal.int hi) =
      AVal.rawStruct 0 "__struct_shardrange" [AVal.int sid, AVal.int lo, AVal.int hi] := by
  simp only [make_shardrange, aGuard, in64_of_inFix61 hsid, in64_of_inFix61 hlo,
    in64_of_inFix61 hhi, ite_true]

private theorem shardrange_pk_min_raw (sid lo hi : Int) :
    shardrange_pk_min (AVal.rawStruct 0 "__struct_shardrange" [AVal.int sid, AVal.int lo, AVal.int hi]) = AVal.int lo := rfl

private theorem shardrange_pk_max_raw (sid lo hi : Int) :
    shardrange_pk_max (AVal.rawStruct 0 "__struct_shardrange" [AVal.int sid, AVal.int lo, AVal.int hi]) = AVal.int hi := rfl

private theorem shardrange_is_raw (sid lo hi : Int) :
    (aIsRawStruct 0 "__struct_shardrange" 3)
      (AVal.rawStruct 0 "__struct_shardrange" [AVal.int sid, AVal.int lo, AVal.int hi]) = true := rfl

/-- `dw_dist_htap.pk-in-range-p` accepts a primary key iff it lies in the inclusive `[pk_min, pk_max]` interval. -/
theorem htap_pk_in_range_iff (sid lo hi pk : Int)
    (hsid : inFix61 sid) (hlo : inFix61 lo) (hhi : inFix61 hi) (hpk : inFix61 pk) :
    pk_in_range_p (make_shardrange (AVal.int sid) (AVal.int lo) (AVal.int hi)) (AVal.int pk) = aTrue ↔
      lo ≤ pk ∧ pk ≤ hi := by
  rw [make_shardrange_eval sid lo hi hsid hlo hhi]
  have hge : aFxGe (AVal.int pk) (AVal.int lo) = aBool (decide (lo ≤ pk)) := by
    simp only [aFxGe, isFix_of_inFix61 hpk, isFix_of_inFix61 hlo, Bool.and_self, ite_true, ge_iff_le]
  have hle : aFxLe (AVal.int pk) (AVal.int hi) = aBool (decide (pk ≤ hi)) := by
    simp only [aFxLe, isFix_of_inFix61 hpk, isFix_of_inFix61 hhi, Bool.and_self, ite_true]
  simp only [pk_in_range_p, shardrange_is_raw, aGuardTy, aGuard, in61_of_inFix61 hpk,
    shardrange_pk_min_raw, shardrange_pk_max_raw, ite_true, hge, hle, aTruth_aBool]
  by_cases h1 : lo ≤ pk <;> by_cases h2 : pk ≤ hi <;>
    simp [h1, h2, aBool]

private theorem ranges_overlap_eval (sid1 lo1 hi1 sid2 lo2 hi2 : Int)
    (hs1 : inFix61 sid1) (hl1 : inFix61 lo1) (hh1 : inFix61 hi1)
    (hs2 : inFix61 sid2) (hl2 : inFix61 lo2) (hh2 : inFix61 hi2) :
    ranges_overlap_p
      (make_shardrange (AVal.int sid1) (AVal.int lo1) (AVal.int hi1))
      (make_shardrange (AVal.int sid2) (AVal.int lo2) (AVal.int hi2)) =
      aBool (decide (lo1 ≤ hi2 ∧ lo2 ≤ hi1)) := by
  rw [make_shardrange_eval sid1 lo1 hi1 hs1 hl1 hh1,
      make_shardrange_eval sid2 lo2 hi2 hs2 hl2 hh2]
  have h12 : aFxLe (AVal.int lo1) (AVal.int hi2) = aBool (decide (lo1 ≤ hi2)) := by
    simp only [aFxLe, isFix_of_inFix61 hl1, isFix_of_inFix61 hh2, Bool.and_self, ite_true]
  have h21 : aFxLe (AVal.int lo2) (AVal.int hi1) = aBool (decide (lo2 ≤ hi1)) := by
    simp only [aFxLe, isFix_of_inFix61 hl2, isFix_of_inFix61 hh1, Bool.and_self, ite_true]
  simp only [ranges_overlap_p, shardrange_is_raw, aGuardTy, shardrange_pk_min_raw,
    shardrange_pk_max_raw, ite_true, h12, h21, aTruth_aBool]
  by_cases ha : lo1 ≤ hi2 <;> by_cases hb : lo2 ≤ hi1 <;>
    simp [ha, hb, aBool]

/-- `dw_dist_htap.ranges-overlap-p` returns true iff `[lo1, hi1]` and `[lo2, hi2]` satisfy `lo1 <= hi2 ∧ lo2 <= hi1`. -/
theorem htap_ranges_overlap_iff (sid1 lo1 hi1 sid2 lo2 hi2 : Int)
    (hs1 : inFix61 sid1) (hl1 : inFix61 lo1) (hh1 : inFix61 hi1)
    (hs2 : inFix61 sid2) (hl2 : inFix61 lo2) (hh2 : inFix61 hi2) :
    ranges_overlap_p
      (make_shardrange (AVal.int sid1) (AVal.int lo1) (AVal.int hi1))
      (make_shardrange (AVal.int sid2) (AVal.int lo2) (AVal.int hi2)) = aTrue ↔
      lo1 ≤ hi2 ∧ lo2 ≤ hi1 := by
  rw [ranges_overlap_eval sid1 lo1 hi1 sid2 lo2 hi2 hs1 hl1 hh1 hs2 hl2 hh2]
  by_cases h : lo1 ≤ hi2 ∧ lo2 ≤ hi1 <;> simp [h, aBool]

/-- `dw_dist_htap.ranges-overlap-p` is symmetric on all valid shard ranges. -/
theorem htap_ranges_overlap_symm (sid1 lo1 hi1 sid2 lo2 hi2 : Int)
    (hs1 : inFix61 sid1) (hl1 : inFix61 lo1) (hh1 : inFix61 hi1)
    (hs2 : inFix61 sid2) (hl2 : inFix61 lo2) (hh2 : inFix61 hi2) :
    ranges_overlap_p
      (make_shardrange (AVal.int sid1) (AVal.int lo1) (AVal.int hi1))
      (make_shardrange (AVal.int sid2) (AVal.int lo2) (AVal.int hi2)) = aTrue ↔
    ranges_overlap_p
      (make_shardrange (AVal.int sid2) (AVal.int lo2) (AVal.int hi2))
      (make_shardrange (AVal.int sid1) (AVal.int lo1) (AVal.int hi1)) = aTrue := by
  rw [htap_ranges_overlap_iff sid1 lo1 hi1 sid2 lo2 hi2 hs1 hl1 hh1 hs2 hl2 hh2,
      htap_ranges_overlap_iff sid2 lo2 hi2 sid1 lo1 hi1 hs2 hl2 hh2 hs1 hl1 hh1]
  exact and_comm

/-- Semantic soundness of `ranges-overlap-p`: two non-empty shard ranges overlap iff there exists a primary key owned by both shards. -/
theorem htap_ranges_overlap_witness_iff (sid1 lo1 hi1 sid2 lo2 hi2 : Int)
    (hs1 : inFix61 sid1) (hl1 : inFix61 lo1) (hh1 : inFix61 hi1)
    (hs2 : inFix61 sid2) (hl2 : inFix61 lo2) (hh2 : inFix61 hi2)
    (hne1 : lo1 ≤ hi1) (hne2 : lo2 ≤ hi2) :
    ranges_overlap_p
      (make_shardrange (AVal.int sid1) (AVal.int lo1) (AVal.int hi1))
      (make_shardrange (AVal.int sid2) (AVal.int lo2) (AVal.int hi2)) = aTrue ↔
      ∃ pk : Int, inFix61 pk ∧
        pk_in_range_p (make_shardrange (AVal.int sid1) (AVal.int lo1) (AVal.int hi1)) (AVal.int pk) = aTrue ∧
        pk_in_range_p (make_shardrange (AVal.int sid2) (AVal.int lo2) (AVal.int hi2)) (AVal.int pk) = aTrue := by
  rw [htap_ranges_overlap_iff sid1 lo1 hi1 sid2 lo2 hi2 hs1 hl1 hh1 hs2 hl2 hh2]
  constructor
  · rintro ⟨h12, h21⟩
    by_cases hlo : lo1 ≤ lo2
    · refine ⟨lo2, hl2, ?_, ?_⟩
      · rw [htap_pk_in_range_iff sid1 lo1 hi1 lo2 hs1 hl1 hh1 hl2]; omega
      · rw [htap_pk_in_range_iff sid2 lo2 hi2 lo2 hs2 hl2 hh2 hl2]; omega
    · refine ⟨lo1, hl1, ?_, ?_⟩
      · rw [htap_pk_in_range_iff sid1 lo1 hi1 lo1 hs1 hl1 hh1 hl1]; omega
      · rw [htap_pk_in_range_iff sid2 lo2 hi2 lo1 hs2 hl2 hh2 hl1]; omega
  · rintro ⟨pk, hpk, hp1, hp2⟩
    rw [htap_pk_in_range_iff sid1 lo1 hi1 pk hs1 hl1 hh1 hpk] at hp1
    rw [htap_pk_in_range_iff sid2 lo2 hi2 pk hs2 hl2 hh2 hpk] at hp2
    omega

/-- Exact soundness of `dw_dist_htap.check-disjoint-against`: with sufficient fuel, it accepts `sr` against `prior` iff no shard range in `prior` overlaps `sr`. -/
theorem htap_check_disjoint_against_iff (sid lo hi : Int)
    (hs : inFix61 sid) (hl : inFix61 lo) (hh : inFix61 hi)
    (prior : List (Int × Int × Int)) (fuel : Nat)
    (hfuel : prior.length + 1 ≤ fuel)
    (hprior : ∀ r ∈ prior, inFix61 r.1 ∧ inFix61 r.2.1 ∧ inFix61 r.2.2) :
    check_disjoint_against fuel
      (make_shardrange (AVal.int sid) (AVal.int lo) (AVal.int hi))
      (encodeShardRanges prior) = aTrue ↔
      ∀ r ∈ prior, ¬(lo ≤ r.2.2 ∧ r.2.1 ≤ hi) := by
  induction prior generalizing fuel with
  | nil =>
    cases fuel with
    | zero => simp at hfuel
    | succ f =>
      rw [make_shardrange_eval sid lo hi hs hl hh]
      simp [check_disjoint_against, encodeShardRanges, aIsRawStruct, aGuardTy, aIsList, aNull, aTruth]
  | cons r rs ih =>
    cases fuel with
    | zero => simp at hfuel
    | succ f =>
      obtain ⟨rsid, rlo, rhi⟩ := r
      obtain ⟨hrs, hrl, hrh⟩ := hprior (rsid, rlo, rhi) List.mem_cons_self
      have hfuel' : rs.length + 1 ≤ f := by
        simp only [List.length_cons] at hfuel
        omega
      have hprior' : ∀ x ∈ rs, inFix61 x.1 ∧ inFix61 x.2.1 ∧ inFix61 x.2.2 :=
        fun x hx => hprior x (List.mem_cons_of_mem _ hx)
      have hov_ev := ranges_overlap_eval sid lo hi rsid rlo rhi hs hl hh hrs hrl hrh
      have hsr_ev := make_shardrange_eval sid lo hi hs hl hh
      have hsr_is : (aIsRawStruct 0 "__struct_shardrange" 3)
          (make_shardrange (AVal.int sid) (AVal.int lo) (AVal.int hi)) = true := by
        rw [hsr_ev]
        rfl
      simp only [check_disjoint_against, encodeShardRanges, hsr_is, aGuardTy, aIsList, aNull,
        aTruth, Bool.false_eq_true, ite_true, ite_false, aCar, aCdr, hov_ev, aTruth_aBool]
      by_cases hcond : lo ≤ rhi ∧ rlo ≤ hi
      · simp only [hcond, decide_true, aBool, ite_true]
        constructor
        · intro hbad; cases hbad
        · intro hall
          exact False.elim (hall (rsid, rlo, rhi) List.mem_cons_self hcond)
      · simp only [hcond, decide_false, aBool, Bool.false_eq_true, ite_false, ih f hfuel' hprior']
        constructor
        · intro hall x hx
          rcases List.mem_cons.mp hx with rfl | hmem
          · exact hcond
          · exact hall x hmem
        · intro hall x hx
          exact hall x (List.mem_cons_of_mem _ hx)

-- ===========================================================================
-- 100% Public Theorem Axiom Audit (propext / Classical.choice / Quot.sound ONLY)
-- ===========================================================================

#print axioms backup_u32_valid_iff
#print axioms backup_u32_boundary_edges
#print axioms backup_suite_valid_iff
#print axioms backup_suites_distinct_and_valid
#print axioms backup_constants_well_formed
#print axioms backup_chunk_count_zero_is_one
#print axioms backup_chunk_count_positive_exact
#print axioms backup_total_ciphertext_no_fix61_overflow
#print axioms wasm_wal_u32_iff
#print axioms wasm_wal_u32_agrees_with_backup_u32
#print axioms wasm_wal_valid_length_iff
#print axioms wasm_wal_valid_length_rejects_zero
#print axioms wasm_wal_valid_length_rejects_oversized
#print axioms wasm_wal_valid_length_rejects_unknown_op
#print axioms wasm_wal_frame_size_no_i61_overflow
#print axioms db_u60_valid_iff
#print axioms db_i61_valid_iff
#print axioms db_u60_implies_i61
#print axioms pager_fixp_eq_db_i61_valid
#print axioms db_row_cap_fits_wal_and_backup_max
#print axioms pager_layout_word_exact_and_no_overflow
#print axioms pager_layout_word_bitfields_roundtrip
#print axioms pager_layout_word_injective
#print axioms pager_vacuum_err_codes_positive
#print axioms pager_vacuum_err_codes_pairwise_distinct
#print axioms htap_pk_in_range_iff
#print axioms htap_ranges_overlap_iff
#print axioms htap_ranges_overlap_symm
#print axioms htap_ranges_overlap_witness_iff
#print axioms htap_check_disjoint_against_iff

end AlienDbExtractedProof
