-- @alien-proof: proof-of-extracted
import AlienDbExtracted

/-
  Formal safety proofs directly over real shipped AlienDB code extracted by `alien-lean`
  from eleven production `lib/db/*.aln` modules (zero hand-transcribed models):
    1. `lib/db/backup_enc.aln`           -- ADBE v1 u32/suite/chunk-count/tag-overhead fix61 bounds
    2. `lib/db/embed_wasm_wal.aln`       -- ADBW v2/v3 frame u32/frame-length/opcode/overflow bounds
    3. `lib/db/types.aln`                -- Core u60/i61 range predicates & row/string size caps
    4. `lib/db/pager_wb.aln`             -- APG1 `fixp` parity & packed `layout_word` bitfield injectivity
    5. `lib/db/pager_vacuum.aln`         -- Online vacuum error-code positivity & pairwise distinctness
    6. `lib/db/dw_dist_htap.aln`         -- Multi-shard Zero-ETL HTAP `ShardRange` ownership & disjointness
    7. `lib/db/embed_reactive_core.aln`  -- Reactive PAL buffer offset disjointness, int64 guard & 128-bit sum
    8. `lib/db/embed_wasm_accounts.aln`  -- Wasm32 staging row-count cap & linear-memory byte bounds
    9. `lib/db/acr_dist_alnr.aln`        -- Multi-process ALNR interval routing, reroute safety & `move-ranges`
   10. `lib/db/sql_render.aln`           -- SQL identifier whitelist excluding SQLi metacharacters & controls
   11. `lib/db/pager_inline.aln`         -- Inline-row entry-count bounds, data-word bounds & head-word packing
-/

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
    backup_default_chunk_size_typed = 65536 /\
    backup_max_chunk_size_typed = 16777216 /\
    1 ≤ backup_default_chunk_size_typed ∧
    backup_default_chunk_size_typed ≤ backup_max_chunk_size_typed := by
  decide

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
      n <= 16777216 /\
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

/-- `embed_wasm_wal.valid-length?` rejects any payload over the literal 16 MiB cap, not merely over `WAL-MAX-BYTES`. -/
theorem wasm_wal_valid_length_rejects_oversized (op n : Int) (hop : inFix61 op) (hn : inFix61 n)
    (hbig : 16777216 < n) :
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
  have hmin : db_i61_min_typed = -1152921504606846976 := by decide
  unfold db_i61_valid_p_typed db_i61_max_typed
  rw [hmin]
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
-- 7. `lib/db/embed_reactive_core.aln` -- PAL Buffer Disjointness & 128-Bit Sum
-- ===========================================================================

/-- Exact closed-form byte offset for 1-based reactive subscription slot `id` (`1 ≤ id ≤ 65`). -/
theorem reactive_sub_offset_exact (id : Int) (hlo : 1 ≤ id) (hhi : id ≤ 65) :
    sub_offset_typed id = 24 + (id - 1) * 88 := by
  have hid : inFix61 id := inFix61_of_bounds (by omega) (by omega)
  have h1 : inFix61 1 := inFix61_of_bounds (by omega) (by omega)
  have hsub : inFix61 (id - 1) := inFix61_of_bounds (by omega) (by omega)
  have h88 : inFix61 88 := inFix61_of_bounds (by omega) (by omega)
  have hmul : inFix61 ((id - 1) * 88) := inFix61_of_bounds (by omega) (by omega)
  have h24 : inFix61 24 := inFix61_of_bounds (by omega) (by omega)
  have hadd : inFix61 (24 + (id - 1) * 88) := inFix61_of_bounds (by omega) (by omega)
  simp only [sub_offset_typed, fxSubInt_eq hid h1 hsub, fxMulInt_eq hsub h88 hmul,
    fxAddInt_eq h24 hmul hadd]

/-- Every valid subscription slot `1 ≤ id ≤ 64` lies strictly past the 24-byte handle header,
    strictly before the table directory (`table_offset_typed 0`), is 8-byte aligned, and distinct
    subscription slots occupy pairwise disjoint 88-byte regions. -/
theorem reactive_sub_offset_bounds_and_disjoint (id1 id2 : Int)
    (h1 : 1 ≤ id1 ∧ id1 ≤ subscriptions_typed) (h2 : 1 ≤ id2 ∧ id2 ≤ subscriptions_typed) :
    24 ≤ sub_offset_typed id1 ∧
    sub_offset_typed id1 + 88 ≤ table_offset_typed 0 ∧
    sub_offset_typed id1 % 8 = 0 ∧
    (id1 ≠ id2 →
      sub_offset_typed id1 + 88 ≤ sub_offset_typed id2 ∨
      sub_offset_typed id2 + 88 ≤ sub_offset_typed id1) := by
  have ht0 : table_offset_typed 0 = 5656 := by decide
  have he1 := reactive_sub_offset_exact id1 h1.1 (by simp [subscriptions_typed] at h1; omega)
  have he2 := reactive_sub_offset_exact id2 h2.1 (by simp [subscriptions_typed] at h2; omega)
  simp only [subscriptions_typed] at h1 h2
  rw [ht0, he1, he2]
  refine ⟨by omega, by omega, by omega, ?_⟩
  intro hne
  omega

/-- Exact closed-form table byte offset `table_offset_typed id = 5656 + id * 4120` for `0 ≤ id ≤ 32`,
    exact total PAL allocation size `137496`, 8-byte alignment, and pairwise 4120-byte disjointness. -/
theorem reactive_table_offset_exact_and_disjoint (t1 t2 : Int)
    (ht1 : 0 ≤ t1 ∧ t1 ≤ tables_typed) (ht2 : 0 ≤ t2 ∧ t2 ≤ tables_typed) :
    table_offset_typed t1 = 5656 + t1 * 4120 ∧
    table_offset_typed tables_typed = 137496 ∧
    table_offset_typed t1 % 8 = 0 ∧
    (t1 < t2 → table_offset_typed t1 + 4120 ≤ table_offset_typed t2) := by
  have heq : ∀ t : Int, 0 ≤ t → t ≤ 32 → table_offset_typed t = 5656 + t * 4120 := by
    intro t hlo hhi
    have ht : inFix61 t := inFix61_of_bounds (by omega) (by omega)
    have h4120 : inFix61 4120 := inFix61_of_bounds (by omega) (by omega)
    have hmul : inFix61 (t * 4120) := inFix61_of_bounds (by omega) (by omega)
    have h5656 : inFix61 5656 := inFix61_of_bounds (by omega) (by omega)
    have hadd : inFix61 (5656 + t * 4120) := inFix61_of_bounds (by omega) (by omega)
    have hsub65 : sub_offset_typed (aFxAddInt subscriptions_typed 1) = 5656 := by decide
    have hstride : aFxAddInt 24 (aFxMulInt rows_typed 16) = 4120 := by decide
    simp only [table_offset_typed, hsub65, hstride, fxMulInt_eq ht h4120 hmul,
      fxAddInt_eq h5656 hmul hadd]
  simp only [tables_typed] at ht1 ht2 ⊢
  have h1 := heq t1 ht1.1 ht1.2
  have h2 := heq t2 ht2.1 ht2.2
  have htot : table_offset_typed 32 = 137496 := by decide
  rw [h1, h2, htot]
  refine ⟨rfl, rfl, by omega, ?_⟩
  intro hlt
  omega

/-- Every valid reactive row slot `(tid, idx)` (`0 ≤ tid < 32`, `0 ≤ idx < 256`) lies past its
    table's 24-byte metadata, strictly inside the PAL buffer `[0, table_offset_typed 32)`, is 8-byte
    aligned, and distinct `(tid, idx)` pairs occupy disjoint 16-byte `(key, value)` slots. -/
theorem reactive_row_offset_bounds_and_disjoint (tid1 idx1 tid2 idx2 : Int)
    (ht1 : 0 ≤ tid1 ∧ tid1 < tables_typed) (hi1 : 0 ≤ idx1 ∧ idx1 < rows_typed)
    (ht2 : 0 ≤ tid2 ∧ tid2 < tables_typed) (hi2 : 0 ≤ idx2 ∧ idx2 < rows_typed) :
    table_offset_typed tid1 + 24 ≤ row_offset_typed (table_offset_typed tid1) idx1 ∧
    row_offset_typed (table_offset_typed tid1) idx1 + 16 ≤ table_offset_typed (tid1 + 1) ∧
    row_offset_typed (table_offset_typed tid1) idx1 + 16 ≤ table_offset_typed tables_typed ∧
    row_offset_typed (table_offset_typed tid1) idx1 % 8 = 0 ∧
    ((tid1 ≠ tid2 ∨ idx1 ≠ idx2) →
      row_offset_typed (table_offset_typed tid1) idx1 + 16 ≤
        row_offset_typed (table_offset_typed tid2) idx2 ∨
      row_offset_typed (table_offset_typed tid2) idx2 + 16 ≤
        row_offset_typed (table_offset_typed tid1) idx1) := by
  have hrow : ∀ tbl idx : Int, 0 ≤ tbl → tbl ≤ 137496 → 0 ≤ idx → idx < 256 →
      row_offset_typed tbl idx = tbl + 24 + idx * 16 := by
    intro tbl idx htl hth hil hih
    have htbl : inFix61 tbl := inFix61_of_bounds (by omega) (by omega)
    have h24 : inFix61 24 := inFix61_of_bounds (by omega) (by omega)
    have ht24 : inFix61 (tbl + 24) := inFix61_of_bounds (by omega) (by omega)
    have hidx : inFix61 idx := inFix61_of_bounds (by omega) (by omega)
    have h16 : inFix61 16 := inFix61_of_bounds (by omega) (by omega)
    have hmul : inFix61 (idx * 16) := inFix61_of_bounds (by omega) (by omega)
    have hadd : inFix61 (tbl + 24 + idx * 16) := inFix61_of_bounds (by omega) (by omega)
    simp only [row_offset_typed, fxAddInt_eq htbl h24 ht24, fxMulInt_eq hidx h16 hmul,
      fxAddInt_eq ht24 hmul hadd]
  have hte1 := (reactive_table_offset_exact_and_disjoint tid1 tid1
    ⟨ht1.1, by simp [tables_typed] at ht1 ⊢; omega⟩ ⟨ht1.1, by simp [tables_typed] at ht1 ⊢; omega⟩).1
  have hte1n := (reactive_table_offset_exact_and_disjoint (tid1 + 1) (tid1 + 1)
    ⟨by omega, by simp [tables_typed] at ht1 ⊢; omega⟩ ⟨by omega, by simp [tables_typed] at ht1 ⊢; omega⟩).1
  have hte2 := (reactive_table_offset_exact_and_disjoint tid2 tid2
    ⟨ht2.1, by simp [tables_typed] at ht2 ⊢; omega⟩ ⟨ht2.1, by simp [tables_typed] at ht2 ⊢; omega⟩).1
  have htot : table_offset_typed tables_typed = 137496 := by decide
  simp only [tables_typed, rows_typed] at ht1 hi1 ht2 hi2
  rw [hrow (table_offset_typed tid1) idx1 (by omega) (by omega) hi1.1 hi1.2,
      hrow (table_offset_typed tid2) idx2 (by omega) (by omega) hi2.1 hi2.2,
      hte1, hte1n, hte2, htot]
  refine ⟨by omega, by omega, by omega, by omega, ?_⟩
  intro hne
  rcases hne with htn | hin
  · omega
  · by_cases hteq : tid1 = tid2
    · subst hteq; omega
    · omega

/-- `embed_reactive_core.signed-word?` accepts an integer `AVal.int x` iff `x` fits in signed
    64-bit C `int64_t` (`[-2^63, 2^63 - 1]`). -/
theorem reactive_signed_word_iff (x : Int) :
    signed_word_p (AVal.int x) = aTrue ↔
      -9223372036854775808 ≤ x ∧ x ≤ 9223372036854775807 := by
  simp only [signed_word_p, aIsInt, aGuardTy, aIsFix61, aGe, aLe, aBool, ge_iff_le]
  by_cases hf : -1152921504606846976 ≤ x ∧ x ≤ 1152921504606846975
  · simp only [hf, decide_true, ite_true, aTruth]
    constructor
    · intro _; omega
    · intro _; rfl
  · simp only [hf, decide_false, ite_false, aTruth, Bool.false_eq_true]
    by_cases hlo : -9223372036854775808 ≤ x
    · simp only [hlo, decide_true, ite_true, aTruth]
      by_cases hhi : x ≤ 9223372036854775807
      · simp [hhi, hlo]
      · simp [hhi]
    · simp [hlo]

/-- `embed_reactive_core.contribution` returns `0` outside `[a, b]`, `1` inside `[a, b]` for
    COUNT queries (`kind = 2`), and `v` inside `[a, b]` for SUM queries (`kind ≠ 2`). -/
theorem reactive_contribution_spec (kind a b v : Int) (hk : inFix61 kind) :
    contribution_typed kind a b v =
      if a ≤ v ∧ v ≤ b then (if kind = 2 then 1 else v) else 0 := by
  unfold contribution_typed
  rw [aFxWrap_eq_self hk, wrap_2]
  by_cases hr : a ≤ v ∧ v ≤ b
  · have hcond : (decide (a ≤ v) && decide (v ≤ b)) = true := by
      simp [Bool.and_eq_true, hr]
    simp only [hcond, dite_true, hr, ite_true]
    by_cases hk2 : kind = 2 <;> simp [hk2]
  · have hcond : (decide (a ≤ v) && decide (v ≤ b)) = false := by
      cases hc : (decide (a ≤ v) && decide (v ≤ b))
      · rfl
      · simp [Bool.and_eq_true] at hc; exact False.elim (hr hc)
    simp only [hcond, Bool.false_eq_true, dite_false, hr, ite_false]

/-- `embed_reactive_core.join-sum` satisfies the exact 128-bit two's-complement reconstruction
    formula `lo + (hi + (if lo < 0 then 1 else 0)) * 2^64` for every `lo : Int` and `inFix61 hi`. -/
theorem reactive_join_sum_exact_formula (lo hi : Int) (hhi : inFix61 hi) :
    join_sum_typed lo hi =
      lo + (hi + (if lo < 0 then 1 else 0)) * 18446744073709551616 := by
  have wrap_neg1 : aFxWrap (-1) = -1 := rfl
  simp only [join_sum_typed, aFxWrap_eq_self hhi, wrap_0, wrap_neg1]
  by_cases hlo : lo < 0
  · simp only [hlo, dite_true, decide_eq_true_eq]
    by_cases hh : hi = -1
    · subst hh; simp
    · simp [hh]
  · simp only [hlo, dite_false, decide_eq_true_eq]
    by_cases hh : hi = 0
    · subst hh; simp
    · simp [hh]

/-- Exact 128-bit split/join roundtrip for `embed_reactive_core.join-sum`: splitting any 256-row
    `int64_t` sum `n` into signed 64-bit `lo` and fixnum `hi` (matching `split-sum`) and passing
    `(lo, hi)` to `join_sum_typed` recovers `n` with zero precision loss. -/
theorem reactive_join_sum_split_roundtrip (n : Int)
    (hlo : -2361183241434822606848 ≤ n) (hhi : n ≤ 2361183241434822606848) :
    let r := n % 18446744073709551616
    let q := n / 18446744073709551616
    let lo := if r > 9223372036854775807 then r - 18446744073709551616 else r
    (-9223372036854775808 ≤ lo ∧ lo ≤ 9223372036854775807) ∧
    inFix61 q ∧
    join_sum_typed lo q = n := by
  dsimp only
  have hq : inFix61 (n / 18446744073709551616) := inFix61_of_bounds (by omega) (by omega)
  rw [reactive_join_sum_exact_formula _ _ hq]
  have hdiv : n = 18446744073709551616 * (n / 18446744073709551616) + n % 18446744073709551616 := by
    omega
  have hmod_lo : 0 ≤ n % 18446744073709551616 := Int.emod_nonneg n (by decide)
  have hmod_hi : n % 18446744073709551616 < 18446744073709551616 := Int.emod_lt_of_pos n (by decide)
  by_cases hr : n % 18446744073709551616 > 9223372036854775807
  · simp only [hr, ite_true]
    have hneg : n % 18446744073709551616 - 18446744073709551616 < 0 := by omega
    simp only [hneg, ite_true]
    exact ⟨⟨by omega, by omega⟩, hq, by omega⟩
  · simp only [hr, ite_false]
    have hnn : ¬(n % 18446744073709551616 < 0) := by omega
    simp only [hnn, ite_false]
    exact ⟨⟨by omega, by omega⟩, hq, by omega⟩

/-- Injectivity of `embed_reactive_core.join-sum` on canonical signed 64-bit low words: distinct
    `(lo, hi)` pairs never alias to the same 128-bit sum. -/
theorem reactive_join_sum_injective (lo1 hi1 lo2 hi2 : Int)
    (hlo1 : -9223372036854775808 ≤ lo1 ∧ lo1 ≤ 9223372036854775807)
    (hlo2 : -9223372036854775808 ≤ lo2 ∧ lo2 ≤ 9223372036854775807)
    (hhi1 : inFix61 hi1) (hhi2 : inFix61 hi2)
    (heq : join_sum_typed lo1 hi1 = join_sum_typed lo2 hi2) :
    lo1 = lo2 ∧ hi1 = hi2 := by
  rw [reactive_join_sum_exact_formula lo1 hi1 hhi1,
      reactive_join_sum_exact_formula lo2 hi2 hhi2] at heq
  split at heq <;> split at heq <;> omega

-- ===========================================================================
-- 8. `lib/db/embed_wasm_accounts.aln` -- Wasm32 Staging Row-Cap & Memory Bounds
-- ===========================================================================

/-- `embed_wasm_accounts.valid-rows-p` accepts a row count iff it lies in `[1, 200000]`. -/
theorem wasm_valid_rows_iff (n : Int) :
    valid_rows_p_typed n = true ↔ 1 ≤ n ∧ n ≤ 200000 := by
  unfold valid_rows_p_typed max_rows_typed
  by_cases hpos : n > 0
  · simp only [hpos, dite_true, decide_eq_true_eq]
    constructor
    · intro hle; omega
    · intro ⟨_, hle⟩; exact hle
  · simp only [hpos, dite_false, Bool.false_eq_true]
    constructor
    · intro h; cases h
    · intro ⟨h1, _⟩; omega

/-- Any batch accepted by `embed_wasm_accounts.valid-rows-p` fits within 4.8 MB of staged
    24-byte rows (zero wasm32 4 GiB wraparound) and 600,000 i64 lanes. -/
theorem wasm_valid_rows_staging_byte_bound (n : Int)
    (h : valid_rows_p_typed n = true) :
    24 ≤ n * 24 ∧ n * 24 ≤ 4800000 ∧ n * 24 < 4294967296 ∧ n * 3 ≤ 600000 := by
  rw [wasm_valid_rows_iff] at h
  omega

/-- `embed_wasm_accounts.valid-rows-p` rejects empty/negative batches (`n ≤ 0`) and oversized
    batches (`n > max_rows_typed`), preventing unbounded wasm32 linear-memory allocation. -/
theorem wasm_valid_rows_rejects_nonpositive_and_overflow (n : Int)
    (h : n ≤ 0 ∨ n > max_rows_typed) :
    valid_rows_p_typed n = false := by
  have hiff := wasm_valid_rows_iff n
  simp only [max_rows_typed] at h
  cases hval : valid_rows_p_typed n
  · rfl
  · have hok := hiff.mp hval; omega

-- ===========================================================================
-- 9. `lib/db/acr_dist_alnr.aln` -- Distributed ALNR Routing & Move-Ranges
-- ===========================================================================

private theorem wrap_6 : aFxWrap 6 = 6 := rfl
private theorem wrap_7 : aFxWrap 7 = 7 := rfl
private theorem wrap_8 : aFxWrap 8 = 8 := rfl
private theorem wrap_254 : aFxWrap 254 = 254 := rfl

/-- `acr_dist_alnr.in-p` accepts a 61-bit route key `rk` iff `lo ≤ rk ≤ hi`. -/
theorem alnr_in_p_iff (rk lo hi : Int)
    (hrk : inFix61 rk) (hlo : inFix61 lo) (hhi : inFix61 hi) :
    in_p_typed rk lo hi = true ↔ lo ≤ rk ∧ rk ≤ hi := by
  simp only [in_p_typed, Bool.and_eq_true, decide_eq_true_eq,
    aFxWrap_eq_self hrk, aFxWrap_eq_self hlo, aFxWrap_eq_self hhi]

/-- An empty shard interval (`lo > hi`, e.g. `(1, 0)` on spare shards) never matches any key. -/
theorem alnr_in_p_empty_interval (rk lo hi : Int)
    (hrk : inFix61 rk) (hlo : inFix61 lo) (hhi : inFix61 hi) (hempty : hi < lo) :
    in_p_typed rk lo hi = false := by
  have hiff := alnr_in_p_iff rk lo hi hrk hlo hhi
  cases h : in_p_typed rk lo hi
  · rfl
  · have := hiff.mp h; omega

/-- Separated shard intervals (`hi1 < lo2`) are strictly disjoint under `acr_dist_alnr.in-p`. -/
theorem alnr_in_p_disjoint_adjacent (rk lo1 hi1 lo2 hi2 : Int)
    (hrk : inFix61 rk) (hlo1 : inFix61 lo1) (hhi1 : inFix61 hi1)
    (hlo2 : inFix61 lo2) (hhi2 : inFix61 hi2) (hsep : hi1 < lo2) :
    ¬(in_p_typed rk lo1 hi1 = true ∧ in_p_typed rk lo2 hi2 = true) := by
  rw [alnr_in_p_iff rk lo1 hi1 hrk hlo1 hhi1, alnr_in_p_iff rk lo2 hi2 hrk hlo2 hhi2]
  omega

/-- Adjacent shard intervals `[lo1, hi1]` and `[hi1 + 1, hi2]` partition `[lo1, hi2]` with
    zero gaps under `acr_dist_alnr.in-p`. -/
theorem alnr_in_p_partition_cover (rk lo1 hi1 hi2 : Int)
    (hrk : inFix61 rk) (hlo1 : inFix61 lo1) (hhi1 : inFix61 hi1)
    (hlo2 : inFix61 (hi1 + 1)) (hhi2 : inFix61 hi2) (hord : lo1 ≤ hi1 + 1 ∧ hi1 + 1 ≤ hi2) :
    in_p_typed rk lo1 hi2 = true ↔
      in_p_typed rk lo1 hi1 = true ∨ in_p_typed rk (hi1 + 1) hi2 = true := by
  rw [alnr_in_p_iff rk lo1 hi2 hrk hlo1 hhi2,
      alnr_in_p_iff rk lo1 hi1 hrk hlo1 hhi1,
      alnr_in_p_iff rk (hi1 + 1) hi2 hrk hlo2 hhi2]
  omega

/-- `acr_dist_alnr.reroute-p` returns true iff status is one of the four refused/unsent codes
    `6` (NOT_OWNER), `7` (FROZEN), `8` (NOT_LEADER), or `254` (`NOT-SENT`). -/
theorem alnr_reroute_p_iff (st : Int) (hst : inFix61 st) :
    reroute_p_typed st = true ↔ st = 6 ∨ st = 7 ∨ st = 8 ∨ st = 254 := by
  simp only [reroute_p_typed, not_sent_typed, aFxWrap_eq_self hst, wrap_6, wrap_7, wrap_8, wrap_254]
  by_cases h6 : st = 6
  · simp [h6]
  · by_cases h7 : st = 7
    · simp [h6, h7]
    · by_cases h8 : st = 8
      · simp [h6, h7, h8]
      · simp [h6, h7, h8]

/-- `acr_dist_alnr.reroute-p` never blindly re-routes `LOST` (`255`, outcome unknown) or `0` (OK),
    and `NOT-SENT` is distinct from `LOST`. -/
theorem alnr_reroute_excludes_lost_and_ok :
    reroute_p_typed lost_typed = false ∧
    reroute_p_typed 0 = false ∧
    not_sent_typed = 254 /\
    lost_typed = 255 /\
    not_sent_typed ≠ lost_typed := by
  decide

private def mkDanRouteVal (gid port lo hi flo fhi : Int) : AVal :=
  AVal.rawStruct 0 "__struct_danroute"
    [AVal.int gid, AVal.int port, AVal.int lo, AVal.int hi, AVal.int flo, AVal.int fhi]

private theorem mkDanRoute_is (gid port lo hi flo fhi : Int) :
    (aIsRawStruct 0 "__struct_danroute" 6) (mkDanRouteVal gid port lo hi flo fhi) = true := rfl

private theorem isOpt_mkDanRoute (gid port lo hi flo fhi : Int) :
    aIsOpt (aIsRawStruct 0 "__struct_danroute" 6) (mkDanRouteVal gid port lo hi flo fhi) = true := rfl

private theorem isOpt_nil :
    aIsOpt (aIsRawStruct 0 "__struct_danroute" 6) AVal.nil = true := rfl

private theorem danroute_gid_mk (gid port lo hi flo fhi : Int) :
    danroute_gid (mkDanRouteVal gid port lo hi flo fhi) = AVal.int gid := rfl

private theorem danroute_lo_mk (gid port lo hi flo fhi : Int) :
    danroute_lo (mkDanRouteVal gid port lo hi flo fhi) = AVal.int lo := rfl

private theorem danroute_hi_mk (gid port lo hi flo fhi : Int) :
    danroute_hi (mkDanRouteVal gid port lo hi flo fhi) = AVal.int hi := rfl

private theorem danroute_flo_mk (gid port lo hi flo fhi : Int) :
    danroute_flo (mkDanRouteVal gid port lo hi flo fhi) = AVal.int flo := rfl

private theorem danroute_fhi_mk (gid port lo hi flo fhi : Int) :
    danroute_fhi (mkDanRouteVal gid port lo hi flo fhi) = AVal.int fhi := rfl

/-- `acr_dist_alnr.move-ranges` rejects any inverted range (`lo > hi`) with `AVal.nil`. -/
theorem alnr_move_ranges_rejects_inverted
    (sg sp slo shi sflo sfhi dg dp dlo dhi dflo dfhi lo hi : Int)
    (hlo : inFix61 lo) (hhi : inFix61 hi)
    (hinv : hi < lo) :
    move_ranges (mkDanRouteVal sg sp slo shi sflo sfhi)
                (mkDanRouteVal dg dp dlo dhi dflo dfhi)
                (AVal.int lo) (AVal.int hi) = AVal.nil := by
  have hgt : decide (lo > hi) = true := decide_eq_true (by omega)
  simp only [move_ranges, mkDanRoute_is, aGuardTy, in61_of_inFix61 hlo, in61_of_inFix61 hhi,
    aGuard, danroute_lo_mk, danroute_hi_mk,
    aFxGt, isFix_of_inFix61 hlo, isFix_of_inFix61 hhi, Bool.and_self, ite_true,
    hgt, aBool, aTruth, aNull, aIsOpt]

/-- `acr_dist_alnr.move-ranges` rejects any `[lo, hi]` extending outside `[slo, shi]` (including moves
    out of an empty source shard `shi < slo`), preventing split-brain double ownership. -/
theorem alnr_move_ranges_rejects_out_of_bounds
    (sg sp slo shi sflo sfhi dg dp dlo dhi dflo dfhi lo hi : Int)
    (hslo : inFix61 slo) (hshi : inFix61 shi)
    (hlo : inFix61 lo) (hhi : inFix61 hi)
    (hoob : lo < slo \/ shi < hi \/ (slo < lo /\ hi < shi)) :
    move_ranges (mkDanRouteVal sg sp slo shi sflo sfhi)
                (mkDanRouteVal dg dp dlo dhi dflo dfhi)
                (AVal.int lo) (AVal.int hi) = AVal.nil := by
  by_cases hinv : lo > hi
  · exact alnr_move_ranges_rejects_inverted sg sp slo shi sflo sfhi dg dp dlo dhi dflo dfhi lo hi hlo hhi (by omega)
  . rcases hoob with hlt | hgt | hin
    · have hlt_t : decide (lo < slo) = true := decide_eq_true hlt
      have hng : decide (lo > hi) = false := decide_eq_false hinv
      simp only [move_ranges, mkDanRoute_is, aGuardTy, in61_of_inFix61 hlo, in61_of_inFix61 hhi,
        aGuard, danroute_lo_mk, danroute_hi_mk,
        aFxGt, aFxLt, isFix_of_inFix61 hlo, isFix_of_inFix61 hhi, isFix_of_inFix61 hslo,
        Bool.and_self, ite_true, hng, hlt_t, aBool, aTruth, Bool.false_eq_true, ite_false,
        aNull, aIsOpt]
    · have hgt_t : decide (hi > shi) = true := decide_eq_true (by omega)
      have hng : decide (lo > hi) = false := decide_eq_false hinv
      by_cases hlt : lo < slo
      · have hlt_t : decide (lo < slo) = true := decide_eq_true hlt
        simp only [move_ranges, mkDanRoute_is, aGuardTy, in61_of_inFix61 hlo, in61_of_inFix61 hhi,
          aGuard, danroute_lo_mk, danroute_hi_mk,
          aFxGt, aFxLt, isFix_of_inFix61 hlo, isFix_of_inFix61 hhi, isFix_of_inFix61 hslo,
          Bool.and_self, ite_true, hng, hlt_t, aBool, aTruth, Bool.false_eq_true, ite_false,
          aNull, aIsOpt]
      · have hlt_f : decide (lo < slo) = false := decide_eq_false hlt
        simp only [move_ranges, mkDanRoute_is, aGuardTy, in61_of_inFix61 hlo, in61_of_inFix61 hhi,
          aGuard, danroute_lo_mk, danroute_hi_mk,
          aFxGt, aFxLt, isFix_of_inFix61 hlo, isFix_of_inFix61 hhi, isFix_of_inFix61 hslo,
          isFix_of_inFix61 hshi, Bool.and_self, ite_true, hng, hlt_f, hgt_t,
          aBool, aTruth, Bool.false_eq_true, ite_false, aNull, aIsOpt]
    . have hng : decide (lo > hi) = false := decide_eq_false hinv
      have hlt_f : decide (lo < slo) = false := decide_eq_false (by omega)
      have hgt_f : decide (hi > shi) = false := decide_eq_false (by omega)
      have hne_l : decide (lo = slo) = false := decide_eq_false (by omega)
      have hne_h : decide (hi = shi) = false := decide_eq_false (by omega)
      simp only [move_ranges, mkDanRoute_is, aGuardTy, in61_of_inFix61 hlo, in61_of_inFix61 hhi,
        aGuard, danroute_lo_mk, danroute_hi_mk,
        aFxEq, aFxGt, aFxLt, isFix_of_inFix61 hlo, isFix_of_inFix61 hhi, isFix_of_inFix61 hslo,
        isFix_of_inFix61 hshi, Bool.and_self, ite_true, hng, hlt_f, hgt_f, hne_l, hne_h,
        aBool, aTruth, Bool.false_eq_true, ite_false, aNull, aIsOpt]

/-- `acr_dist_alnr.move-ranges` rejects 61-bit fixnum wraparound adjacency (`dhi = 2^60 - 1`, `lo = -2^60`),
    preventing a non-adjacent destination from swallowing or dropping the moved keyspace. -/
theorem alnr_move_ranges_rejects_wraparound_merge
    (sg sp sflo sfhi dg dp dlo dflo dfhi hi : Int)
    (hdlo : inFix61 dlo) (hhi : inFix61 hi)
    (hdnonempty : dlo ≤ 1152921504606846975) (hhi_lt : hi < dlo - 1) :
    move_ranges (mkDanRouteVal sg sp (-1152921504606846976) hi sflo sfhi)
                (mkDanRouteVal dg dp dlo 1152921504606846975 dflo dfhi)
                (AVal.int (-1152921504606846976)) (AVal.int hi) = AVal.nil := by
  have hlo : inFix61 (-1152921504606846976) := inFix61_of_bounds (by omega) (by omega)
  have hdhi : inFix61 1152921504606846975 := inFix61_of_bounds (by omega) (by omega)
  have h1 : inFix61 1 := inFix61_of_bounds (by omega) (by omega)
  have hhi1 : inFix61 (hi + 1) := by
    unfold inFix61 aFxHalf at *
    omega
  have hnd : ¬(dlo > 1152921504606846975) := by omega
  have hnlt_dhi : ¬((1152921504606846975 : Int) < (-1152921504606846976)) := by omega
  have hlt_hi : hi < dlo := by omega
  have hne_adj : ¬(hi + 1 = dlo) := by omega
  have hng : ¬((-1152921504606846976 : Int) > hi) := by
    unfold inFix61 aFxHalf at hhi
    omega
  have hnl : ¬((-1152921504606846976 : Int) < (-1152921504606846976)) := by omega
  have hnh : ¬(hi > hi) := by omega
  simp only [move_ranges, mkDanRoute_is, aGuardTy, in61_of_inFix61 hlo, in61_of_inFix61 hhi,
    aGuard, danroute_lo_mk, danroute_hi_mk,
    aFxEq, aFxAdd, aFxGt, aFxLt,
    isFix_of_inFix61 hlo, isFix_of_inFix61 hhi, isFix_of_inFix61 hdlo,
    isFix_of_inFix61 hdhi, isFix_of_inFix61 h1, isFix_of_inFix61 hhi1,
    Bool.and_self, ite_true,
    fxAddInt_eq hhi h1 hhi1,
    hnd, hnlt_dhi, hlt_hi, hne_adj, hng, hnl, hnh,
    decide_true, decide_false, aBool, aTruth, Bool.false_eq_true, ite_false,
    aCons, aNull, aIsOpt]

/-- `acr_dist_alnr.move-ranges` prefix split (`[slo, hi]` with `slo ≤ hi < shi` moved to an empty
    spare `dst` with `dlo > dhi`): produces new intervals `[hi + 1, shi]` and `[slo, hi]`, which
    are pairwise disjoint and whose union is identically `[slo, shi]`. -/
theorem alnr_move_ranges_prefix_split_conserves_keyspace
    (sg sp slo shi sflo sfhi dg dp dlo dhi dflo dfhi hi : Int)
    (hslo : inFix61 slo) (hshi : inFix61 shi)
    (hdlo : inFix61 dlo) (hdhi : inFix61 dhi)
    (hhi : inFix61 hi) (hhi1 : inFix61 (hi + 1))
    (hord : slo ≤ hi ∧ hi < shi) (hempty : dhi < dlo) :
    move_ranges (mkDanRouteVal sg sp slo shi sflo sfhi)
                (mkDanRouteVal dg dp dlo dhi dflo dfhi)
                (AVal.int slo) (AVal.int hi) =
      AVal.vec [AVal.int (hi + 1), AVal.int shi, AVal.int slo, AVal.int hi] ∧
    (∀ rk : Int, inFix61 rk →
      (in_p_typed rk slo shi = true ↔
        in_p_typed rk (hi + 1) shi = true ∨ in_p_typed rk slo hi = true) ∧
      ¬(in_p_typed rk (hi + 1) shi = true ∧ in_p_typed rk slo hi = true)) := by
  have h1 : inFix61 1 := inFix61_of_bounds (by omega) (by omega)
  have hne_hi : ¬(hi = shi) := by omega
  have hgt_d : dlo > dhi := by omega
  have hng : ¬(slo > hi) := by omega
  have hnl : ¬(slo < slo) := by omega
  have hnh : ¬(hi > shi) := by omega
  constructor
  · simp only [move_ranges, mkDanRoute_is, aGuardTy, in61_of_inFix61 hslo, in61_of_inFix61 hhi,
      aGuard, danroute_lo_mk, danroute_hi_mk,
      aFxEq, aFxAdd, aFxGt, aFxLt,
      isFix_of_inFix61 hslo, isFix_of_inFix61 hshi, isFix_of_inFix61 hdlo,
      isFix_of_inFix61 hdhi, isFix_of_inFix61 hhi, isFix_of_inFix61 h1,
      Bool.and_self, ite_true,
      fxAddInt_eq hhi h1 hhi1,
      hne_hi, hgt_d, hng, hnl, hnh,
      decide_true, decide_false, aBool, aTruth, Bool.false_eq_true, ite_false,
      aCons, aNull, aCar, aCdr, aIsOpt, aIsTuple, List.length_cons, List.length_nil]
  · intro rk hrk
    rw [alnr_in_p_iff rk slo shi hrk hslo hshi,
        alnr_in_p_iff rk (hi + 1) shi hrk hhi1 hshi,
        alnr_in_p_iff rk slo hi hrk hslo hhi]
    omega

/-- `acr_dist_alnr.move-ranges` suffix split (`[lo, shi]` with `slo < lo ≤ shi` moved to an empty
    spare `dst` with `dlo > dhi`): produces new intervals `[slo, lo - 1]` and `[lo, shi]`, which
    are pairwise disjoint and whose union is identically `[slo, shi]`. -/
theorem alnr_move_ranges_suffix_split_conserves_keyspace
    (sg sp slo shi sflo sfhi dg dp dlo dhi dflo dfhi lo : Int)
    (hslo : inFix61 slo) (hshi : inFix61 shi)
    (hdlo : inFix61 dlo) (hdhi : inFix61 dhi)
    (hlo : inFix61 lo) (hlo1 : inFix61 (lo - 1))
    (hord : slo < lo ∧ lo ≤ shi) (hempty : dhi < dlo) :
    move_ranges (mkDanRouteVal sg sp slo shi sflo sfhi)
                (mkDanRouteVal dg dp dlo dhi dflo dfhi)
                (AVal.int lo) (AVal.int shi) =
      AVal.vec [AVal.int slo, AVal.int (lo - 1), AVal.int lo, AVal.int shi] ∧
    (∀ rk : Int, inFix61 rk →
      (in_p_typed rk slo shi = true ↔
        in_p_typed rk slo (lo - 1) = true ∨ in_p_typed rk lo shi = true) ∧
      ¬(in_p_typed rk slo (lo - 1) = true ∧ in_p_typed rk lo shi = true)) := by
  have h1 : inFix61 1 := inFix61_of_bounds (by omega) (by omega)
  have hne_lo : ¬(lo = slo) := by omega
  have hgt_d : dlo > dhi := by omega
  have hng : ¬(lo > shi) := by omega
  have hnl : ¬(lo < slo) := by omega
  have hnh : ¬(shi > shi) := by omega
  constructor
  · simp only [move_ranges, mkDanRoute_is, aGuardTy, in61_of_inFix61 hlo, in61_of_inFix61 hshi,
      aGuard, danroute_lo_mk, danroute_hi_mk,
      aFxEq, aFxSub, aFxGt, aFxLt,
      isFix_of_inFix61 hslo, isFix_of_inFix61 hshi, isFix_of_inFix61 hdlo,
      isFix_of_inFix61 hdhi, isFix_of_inFix61 hlo, isFix_of_inFix61 h1,
      Bool.and_self, ite_true,
      fxSubInt_eq hlo h1 hlo1,
      hne_lo, hgt_d, hng, hnl, hnh,
      decide_true, decide_false, aBool, aTruth, Bool.false_eq_true, ite_false,
      aCons, aNull, aCar, aCdr, aIsOpt, aIsTuple, List.length_cons, List.length_nil]
  · intro rk hrk
    rw [alnr_in_p_iff rk slo shi hrk hslo hshi,
        alnr_in_p_iff rk slo (lo - 1) hrk hslo hlo1,
        alnr_in_p_iff rk lo shi hrk hlo hshi]
    omega

/-- `acr_dist_alnr.move-ranges` full merge (`[slo, shi]` merged into adjacent left neighbor
    `[dlo, dhi]` with `dhi + 1 = slo`): drains `src` to empty `[1, 0]` and extends `dst` to
    `[dlo, shi]`, conserving every key in `[dlo, dhi] ∪ [slo, shi]`. -/
theorem alnr_move_ranges_full_merge_conserves_keyspace
    (sg sp slo shi sflo sfhi dg dp dlo dhi dflo dfhi : Int)
    (hslo : inFix61 slo) (hshi : inFix61 shi)
    (hdlo : inFix61 dlo) (hdhi : inFix61 dhi)
    (hord : dlo ≤ dhi ∧ slo ≤ shi) (hadj : dhi + 1 = slo) :
    move_ranges (mkDanRouteVal sg sp slo shi sflo sfhi)
                (mkDanRouteVal dg dp dlo dhi dflo dfhi)
                (AVal.int slo) (AVal.int shi) =
      AVal.vec [AVal.int 1, AVal.int 0, AVal.int dlo, AVal.int shi] ∧
    (∀ rk : Int, inFix61 rk →
      (in_p_typed rk dlo shi = true ↔
        in_p_typed rk dlo dhi = true \/ in_p_typed rk slo shi = true)) /\
    (forall e : Int, inFix61 e -> dlo <= e -> e + 1 < slo ->
      move_ranges (mkDanRouteVal sg sp slo shi sflo sfhi)
                  (mkDanRouteVal dg dp dlo e dflo dfhi)
                  (AVal.int slo) (AVal.int shi) = AVal.nil) := by
  have h1 : inFix61 1 := inFix61_of_bounds (by omega) (by omega)
  have hdhi1 : inFix61 (dhi + 1) := by rw [hadj]; exact hslo
  have hnd : ¬(dlo > dhi) := by omega
  have hns : ¬(slo > shi) := by omega
  have hnl : ¬(slo < slo) := by omega
  have hnh : ¬(shi > shi) := by omega
  have hlt : dhi < slo := by omega
  refine And.intro ?_ (And.intro ?_ ?_)
  · simp only [move_ranges, mkDanRoute_is, aGuardTy, in61_of_inFix61 hslo, in61_of_inFix61 hshi,
      aGuard, danroute_lo_mk, danroute_hi_mk,
      aFxEq, aFxAdd, aFxGt, aFxLt,
      isFix_of_inFix61 hslo, isFix_of_inFix61 hshi, isFix_of_inFix61 hdlo,
      isFix_of_inFix61 hdhi, isFix_of_inFix61 h1,
      Bool.and_self, ite_true,
      fxAddInt_eq hdhi h1 hdhi1, hadj, hnd, hns, hnl, hnh, hlt,
      decide_true, decide_false, aBool, aTruth, Bool.false_eq_true, ite_false,
      aCons, aNull, aCar, aCdr, aIsOpt, aIsTuple, List.length_cons, List.length_nil]
  · intro rk hrk
    rw [alnr_in_p_iff rk dlo shi hrk hdlo hshi,
        alnr_in_p_iff rk dlo dhi hrk hdlo hdhi,
        alnr_in_p_iff rk slo shi hrk hslo hshi]
    omega
  . intro e he hde hgap
    have he1 : inFix61 (e + 1) := inFix61_of_bounds (by have := he.1; unfold aFxHalf at this; omega)
      (by have := hslo.2; unfold aFxHalf at this; omega)
    have hne : Not (dlo > e) := by omega
    have hel : e < slo := by omega
    have hea : Not (e + 1 = slo) := by omega
    have hsd : Not (shi < dlo) := by omega
    simp only [move_ranges, mkDanRoute_is, aGuardTy, in61_of_inFix61 hslo, in61_of_inFix61 hshi,
      aGuard, danroute_lo_mk, danroute_hi_mk,
      aFxEq, aFxAdd, aFxGt, aFxLt,
      isFix_of_inFix61 hslo, isFix_of_inFix61 hshi, isFix_of_inFix61 hdlo,
      isFix_of_inFix61 he, isFix_of_inFix61 h1, isFix_of_inFix61 he1,
      Bool.and_self, ite_true,
      fxAddInt_eq he h1 he1, hne, hns, hnl, hnh, hel, hea, hsd,
      decide_true, decide_false, aBool, aTruth, Bool.false_eq_true, ite_false,
      aCons, aNull, aIsOpt]

/-- `acr_dist_alnr.move-ranges` full right-neighbor merge (`[slo, shi]` merged into adjacent right
    neighbor `[dlo, dhi]` with `shi + 1 = dlo`): drains `src` to empty `[1, 0]` and extends `dst`
    to `[slo, dhi]`, conserving every key in `[slo, shi] ∪ [dlo, dhi]`. -/
theorem alnr_move_ranges_right_merge_conserves_keyspace
    (sg sp slo shi sflo sfhi dg dp dlo dhi dflo dfhi : Int)
    (hslo : inFix61 slo) (hshi : inFix61 shi)
    (hdlo : inFix61 dlo) (hdhi : inFix61 dhi)
    (hord : slo ≤ shi ∧ dlo ≤ dhi) (hadj : shi + 1 = dlo) :
    move_ranges (mkDanRouteVal sg sp slo shi sflo sfhi)
                (mkDanRouteVal dg dp dlo dhi dflo dfhi)
                (AVal.int slo) (AVal.int shi) =
      AVal.vec [AVal.int 1, AVal.int 0, AVal.int slo, AVal.int dhi] ∧
    (∀ rk : Int, inFix61 rk →
      (in_p_typed rk slo dhi = true ↔
        in_p_typed rk slo shi = true ∨ in_p_typed rk dlo dhi = true)) := by
  have h1 : inFix61 1 := inFix61_of_bounds (by omega) (by omega)
  have hshi1 : inFix61 (shi + 1) := by rw [hadj]; exact hdlo
  have hnd : ¬(dlo > dhi) := by omega
  have hns : ¬(slo > shi) := by omega
  have hnl : ¬(slo < slo) := by omega
  have hnh : ¬(shi > shi) := by omega
  have hnlt_dhi : ¬(dhi < slo) := by omega
  have hlt_shi : shi < dlo := by omega
  constructor
  · simp only [move_ranges, mkDanRoute_is, aGuardTy, in61_of_inFix61 hslo, in61_of_inFix61 hshi,
      aGuard, danroute_lo_mk, danroute_hi_mk,
      aFxEq, aFxAdd, aFxGt, aFxLt,
      isFix_of_inFix61 hslo, isFix_of_inFix61 hshi, isFix_of_inFix61 hdlo,
      isFix_of_inFix61 hdhi, isFix_of_inFix61 h1,
      Bool.and_self, ite_true,
      fxAddInt_eq hshi h1 hshi1, hadj, hnd, hns, hnl, hnh, hnlt_dhi, hlt_shi,
      decide_true, decide_false, aBool, aTruth, Bool.false_eq_true, ite_false,
      aCons, aNull, aCar, aCdr, aIsOpt, aIsTuple, List.length_cons, List.length_nil]
  · intro rk hrk
    rw [alnr_in_p_iff rk slo dhi hrk hslo hdhi,
        alnr_in_p_iff rk slo shi hrk hslo hshi,
        alnr_in_p_iff rk dlo dhi hrk hdlo hdhi]
    omega

/-- Encode a pure list of 6-tuples `(gid, port, lo, hi, flo, fhi)` into an extracted `DanRoute` AVal list. -/
def encodeDanRoutes : List (Int × Int × Int × Int × Int × Int) → AVal
  | [] => AVal.nil
  | (g, p, lo, hi, flo, fhi) :: rest =>
    AVal.pair (mkDanRouteVal g p lo hi flo fhi) (encodeDanRoutes rest)

/-- Exact specification of `acr_dist_alnr.route-gid`: with sufficient fuel over valid `inFix61` routes,
    it returns the first route matching `gid`, or `AVal.nil` when no route has `gid`. -/
theorem alnr_route_gid_spec
    (rs : List (Int × Int × Int × Int × Int × Int)) (gid : Int) (fuel : Nat)
    (hgid : inFix61 gid) (hfuel : rs.length + 1 ≤ fuel)
    (hvalid : ∀ r ∈ rs, inFix61 r.1) :
    route_gid fuel (encodeDanRoutes rs) (AVal.int gid) =
      match rs.find? (fun r => decide (r.1 = gid)) with
      | some (g, p, lo, hi, flo, fhi) => mkDanRouteVal g p lo hi flo fhi
      | none => AVal.nil := by
  induction rs generalizing fuel with
  | nil =>
    cases fuel with
    | zero => simp at hfuel
    | succ f =>
      simp only [route_gid, encodeDanRoutes, List.find?_nil, aIsList, aGuardTy, aGuard,
        in61_of_inFix61 hgid, aNull, aTruth, isOpt_nil, ite_true]
  | cons r rest ih =>
    cases fuel with
    | zero => simp at hfuel
    | succ f =>
      obtain ⟨g, p, lo, hi, flo, fhi⟩ := r
      have hg : inFix61 g := hvalid (g, p, lo, hi, flo, fhi) List.mem_cons_self
      have hfuel' : rest.length + 1 ≤ f := by simp only [List.length_cons] at hfuel; omega
      have hvalid' : ∀ x ∈ rest, inFix61 x.1 := fun x hx => hvalid x (List.mem_cons_of_mem _ hx)
      by_cases heq : g = gid
      · subst heq
        simp only [route_gid, encodeDanRoutes, List.find?_cons, decide_true,
          aIsList, aGuardTy, aGuard, in61_of_inFix61 hgid, aNull, aTruth, Bool.false_eq_true,
          ite_true, ite_false, aCar, danroute_gid_mk, aFxEq, isFix_of_inFix61 hgid, Bool.and_self,
          aBool, isOpt_mkDanRoute]
      · simp only [route_gid, encodeDanRoutes, List.find?_cons, decide_eq_false heq,
          aIsList, aGuardTy, aGuard, in61_of_inFix61 hgid, aNull, aTruth, Bool.false_eq_true,
          ite_true, ite_false, aCar, aCdr, danroute_gid_mk, aFxEq,
          isFix_of_inFix61 hg, isFix_of_inFix61 hgid, Bool.and_self, aBool, ih f hfuel' hvalid']
        cases hfind : rest.find? (fun r => decide (r.1 = gid)) with
        | none => simp only [isOpt_nil, ite_true]
        | some t =>
          obtain ⟨tg, tp, tlo, thi, tflo, tfhi⟩ := t
          simp only [isOpt_mkDanRoute, ite_true]

private theorem in_p_eval_aval (rk lo hi : Int) (hrk : inFix61 rk) (hlo : inFix61 lo) (hhi : inFix61 hi) :
    in_p (AVal.int rk) (AVal.int lo) (AVal.int hi) = aBool (decide (lo ≤ rk ∧ rk ≤ hi)) := by
  have hle1 : aFxLe (AVal.int lo) (AVal.int rk) = aBool (decide (lo ≤ rk)) := by
    simp only [aFxLe, isFix_of_inFix61 hlo, isFix_of_inFix61 hrk, Bool.and_self, ite_true]
  have hle2 : aFxLe (AVal.int rk) (AVal.int hi) = aBool (decide (rk ≤ hi)) := by
    simp only [aFxLe, isFix_of_inFix61 hrk, isFix_of_inFix61 hhi, Bool.and_self, ite_true]
  simp only [in_p, aGuard, in61_of_inFix61 hrk, in61_of_inFix61 hlo, in61_of_inFix61 hhi,
    ite_true, hle1, hle2, aTruth_aBool]
  by_cases h1 : lo ≤ rk <;> by_cases h2 : rk ≤ hi <;> simp [h1, h2, aBool]

/-- Exact specification of `acr_dist_alnr.route-for` over any list of valid `inFix61` routes: the first
    unfrozen owner of `rk`, wherever it sits; else the FIRST frozen (migrating) owner; else `AVal.nil`.
    Hence non-owners are skipped, a leading unfrozen owner is returned at once, a later unfrozen owner
    beats an earlier frozen one, and a second frozen owner never replaces the first. -/
theorem alnr_route_for_prefers_unfrozen
    (rs : List (Prod Int (Prod Int (Prod Int (Prod Int (Prod Int Int)))))) (rk : Int) (fuel : Nat)
    (hrk : inFix61 rk) (hfuel : rs.length + 1 <= fuel)
    (hvalid : forall r, Membership.mem rs r ->
      inFix61 r.2.2.1 /\ inFix61 r.2.2.2.1 /\ inFix61 r.2.2.2.2.1 /\ inFix61 r.2.2.2.2.2) :
    route_for fuel (encodeDanRoutes rs) (AVal.int rk) AVal.nil =
      match (rs.find? (fun r => decide ((r.2.2.1 <= rk /\ rk <= r.2.2.2.1) /\
          Not (r.2.2.2.2.1 <= rk /\ rk <= r.2.2.2.2.2)))).or
        (rs.find? (fun r => decide (r.2.2.1 <= rk /\ rk <= r.2.2.2.1))) with
      | some (g, p, lo, hi, flo, fhi) => mkDanRouteVal g p lo hi flo fhi
      | none => AVal.nil := by
  have hopt : forall o : Option (Prod Int (Prod Int (Prod Int (Prod Int (Prod Int Int))))),
      aIsOpt (aIsRawStruct 0 "__struct_danroute" 6)
        (match o with
          | some (g, p, lo, hi, flo, fhi) => mkDanRouteVal g p lo hi flo fhi
          | none => AVal.nil) = true := fun o => by
    cases o with
    | none => exact isOpt_nil
    | some r => exact isOpt_mkDanRoute ..
  have hnull : aTruth (aNull AVal.nil) = true /\ (forall a b, aTruth (aNull (AVal.pair a b)) = false) /\
      forall g p lo hi flo fhi, aTruth (aNull (mkDanRouteVal g p lo hi flo fhi)) = false :=
    And.intro rfl (And.intro (fun _ _ => rfl) fun _ _ _ _ _ _ => rfl)
  have hnot : forall b, aNot (aBool b) = aBool (!b) := fun b => by cases b <;> rfl
  -- Generalized over the fallback `fb`: the first unfrozen owner, else `fb`, else the first owner.
  suffices key : forall (rs : List (Prod Int (Prod Int (Prod Int (Prod Int (Prod Int Int)))))) (fuel : Nat)
      (fb : Option (Prod Int (Prod Int (Prod Int (Prod Int (Prod Int Int)))))), rs.length + 1 <= fuel ->
      (forall r, Membership.mem rs r ->
        inFix61 r.2.2.1 /\ inFix61 r.2.2.2.1 /\ inFix61 r.2.2.2.2.1 /\ inFix61 r.2.2.2.2.2) ->
      route_for fuel (encodeDanRoutes rs) (AVal.int rk)
        (match fb with
          | some (g, p, lo, hi, flo, fhi) => mkDanRouteVal g p lo hi flo fhi
          | none => AVal.nil) =
        match (rs.find? (fun r => decide ((r.2.2.1 <= rk /\ rk <= r.2.2.2.1) /\
            Not (r.2.2.2.2.1 <= rk /\ rk <= r.2.2.2.2.2)))).or
          (fb.or (rs.find? (fun r => decide (r.2.2.1 <= rk /\ rk <= r.2.2.2.1)))) with
        | some (g, p, lo, hi, flo, fhi) => mkDanRouteVal g p lo hi flo fhi
        | none => AVal.nil from key rs fuel none hfuel hvalid
  intro rs
  induction rs with
  | nil =>
    intro fuel fb hfuel _
    cases fuel with
    | zero => simp at hfuel
    | succ f =>
      simp only [route_for, encodeDanRoutes, aIsList, aGuardTy, aGuard, in61_of_inFix61 hrk, hopt fb,
        hnull, ite_true, List.find?_nil, Option.or_none, Option.none_or]
  | cons r rest ih =>
    intro fuel fb hfuel hvalid
    cases fuel with
    | zero => simp at hfuel
    | succ f =>
      have hv := hvalid r List.mem_cons_self
      have hrest := fun fb => ih f fb (by simp only [List.length_cons] at hfuel; omega)
        (fun x hx => hvalid x (List.mem_cons_of_mem _ hx))
      have hskip := hrest fb
      have hfirst := hrest (some r)
      by_cases hown : r.2.2.1 <= rk /\ rk <= r.2.2.2.1 <;>
        by_cases hfrz : r.2.2.2.2.1 <= rk /\ rk <= r.2.2.2.2.2 <;> cases fb <;>
        simp only [route_for, encodeDanRoutes, aIsList, aGuardTy, aGuard, in61_of_inFix61 hrk,
          isOpt_nil, isOpt_mkDanRoute, aCar, aCdr, danroute_lo_mk, danroute_hi_mk, danroute_flo_mk,
          danroute_fhi_mk, in_p_eval_aval rk _ _ hrk hv.1 hv.2.1, in_p_eval_aval rk _ _ hrk hv.2.2.1 hv.2.2.2,
          hown, hfrz, hnull, hnot, aTruth_aBool, decide_true, decide_false, Bool.not_true, Bool.not_false,
          Bool.false_eq_true, not_true_eq_false, not_false_eq_true, and_true, and_false, and_self,
          ite_true, ite_false, List.find?_cons, Option.some_or, Option.none_or] at hskip hfirst |- <;>
        simp only [hskip, hfirst, hopt, ite_true]

-- ===========================================================================
-- 10. `lib/db/sql_render.aln` -- SQL Identifier Character Whitelist Safety
-- ===========================================================================

private theorem wrap_48 : aFxWrap 48 = 48 := rfl
private theorem wrap_57 : aFxWrap 57 = 57 := rfl
private theorem wrap_65 : aFxWrap 65 = 65 := rfl
private theorem wrap_90 : aFxWrap 90 = 90 := rfl
private theorem wrap_95 : aFxWrap 95 = 95 := rfl
private theorem wrap_97 : aFxWrap 97 = 97 := rfl
private theorem wrap_122 : aFxWrap 122 = 122 := rfl

/-- `sql_render.ident-start-p` accepts a 61-bit byte iff it is ASCII `A-Z`, `a-z`, or `_`. -/
theorem sql_ident_start_iff (b : Int) (hb : inFix61 b) :
    ident_start_p_typed b = true ↔
      (65 ≤ b ∧ b ≤ 90) ∨ (97 ≤ b ∧ b ≤ 122) ∨ b = 95 := by
  simp only [ident_start_p_typed, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq,
    aFxWrap_eq_self hb, wrap_65, wrap_90, wrap_95, wrap_97, wrap_122, ge_iff_le]
  omega

/-- `sql_render.ident-cont-p` accepts a 61-bit byte iff it is an identifier start byte or ASCII `0-9`. -/
theorem sql_ident_cont_iff (b : Int) (hb : inFix61 b) :
    ident_cont_p_typed b = true ↔
      ident_start_p_typed b = true ∨ (48 ≤ b ∧ b ≤ 57) := by
  simp only [ident_cont_p_typed, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq,
    aFxWrap_eq_self hb, wrap_48, wrap_57, ge_iff_le]

/-- Every identifier start character is a valid continuation character, while ASCII digits `'0'..'9'`
    are accepted as continuation characters and strictly rejected as identifier start characters. -/
theorem sql_ident_start_subset_cont (b : Int) (hb : inFix61 b) :
    (ident_start_p_typed b = true → ident_cont_p_typed b = true) ∧
    (48 ≤ b ∧ b ≤ 57 → ident_start_p_typed b = false ∧ ident_cont_p_typed b = true) := by
  have hs := sql_ident_start_iff b hb
  have hc := sql_ident_cont_iff b hb
  constructor
  · intro h; exact hc.mpr (Or.inl h)
  · intro hdig
    refine ⟨?_, hc.mpr (Or.inr hdig)⟩
    cases h : ident_start_p_typed b
    · rfl
    · have := hs.mp h; omega

/-- Every byte accepted by `sql_render.ident-cont-p` is printable ASCII in `[48, 122]`, strictly
    excluding NUL, control bytes `< 0x20`, DEL `0x7F`, and all non-ASCII bytes `≥ 0x80`. -/
theorem sql_ident_cont_printable_ascii_only (b : Int) (hb : inFix61 b)
    (hok : ident_cont_p_typed b = true) :
    48 ≤ b ∧ b ≤ 122 ∧ b ≠ 0 ∧ b ≥ 32 ∧ b ≠ 127 ∧ b < 128 := by
  rw [sql_ident_cont_iff b hb, sql_ident_start_iff b hb] at hok
  omega

/-- `sql_render.ident-cont-p` strictly excludes every SQL injection metacharacter: NUL (`0`),
    LF (`10`), CR (`13`), space (`32`), `"` (`34`), `'` (`39`), `(` (`40`), `)` (`41`), `*` (`42`),
    `-` (`45`), `.` (`46`), `/` (`47`), `;` (`59`), `\` (`92`), and `` ` `` (`96`). -/
theorem sql_ident_cont_excludes_sqli_metachars (b : Int) (hb : inFix61 b)
    (hok : ident_cont_p_typed b = true) :
    b ≠ 0 ∧ b ≠ 10 ∧ b ≠ 13 ∧ b ≠ 32 ∧ b ≠ 34 ∧ b ≠ 39 ∧
    b ≠ 40 ∧ b ≠ 41 ∧ b ≠ 42 ∧ b ≠ 45 ∧ b ≠ 46 ∧ b ≠ 47 ∧
    b ≠ 59 ∧ b ≠ 92 ∧ b ≠ 96 := by
  rw [sql_ident_cont_iff b hb, sql_ident_start_iff b hb] at hok
  omega

-- ===========================================================================
-- 11. `lib/db/pager_inline.aln` -- Inline-Row Entry Count & Head-Word Bounds
-- ===========================================================================

/-- Exact closed-form of `pager_inline.inl-count` for every inline row length `0 ≤ ln ≤ 64`. -/
theorem pager_inl_count_exact (ln : Int) (hlo : 0 ≤ ln) (hhi : ln ≤ inl_max_typed) :
    inl_count_typed ln = if ln ≤ 6 then 1 else 1 + ln / 7 := by
  simp only [inl_max_typed] at hhi
  have hln : inFix61 ln := inFix61_of_bounds (by omega) (by omega)
  have h6 : inFix61 6 := inFix61_of_bounds (by omega) (by omega)
  have h7 : inFix61 7 := inFix61_of_bounds (by omega) (by omega)
  have h1 : inFix61 1 := inFix61_of_bounds (by omega) (by omega)
  have hsub : inFix61 (ln - 6) := inFix61_of_bounds (by omega) (by omega)
  have hadd6 : inFix61 (ln - 6 + 6) := inFix61_of_bounds (by omega) (by omega)
  have hfdiv : Int.fdiv ln 7 = ln / 7 := Int.fdiv_eq_ediv_of_nonneg ln (by omega)
  have hdiv : inFix61 (ln / 7) := inFix61_of_bounds (by omega) (by omega)
  have hres : inFix61 (1 + ln / 7) := inFix61_of_bounds (by omega) (by omega)
  unfold inl_count_typed
  rw [aFxWrap_eq_self hln, wrap_6]
  by_cases hle : ln ≤ 6
  · simp [hle]
  · simp only [hle, dite_false, ite_false, fxSubInt_eq hln h6 hsub,
      fxAddInt_eq hsub h6 hadd6]
    have hsimp : ln - 6 + 6 = ln := by omega
    rw [hsimp]
    unfold aFxDivInt
    rw [aFxWrap_eq_self h7, aFxWrap_eq_self hln]
    dsimp only
    rw [hfdiv]
    have h7ne : (7 == (0 : Int)) = false := rfl
    simp only [h7ne, Bool.false_eq_true, ite_false, aFxWrap_eq_self hdiv, fxAddInt_eq h1 hdiv hres]

/-- `INL-MAX` is 64, stated outside the quantifier so that an empty length range cannot hide a change, and
    for every inline row length `0 <= ln <= INL-MAX`, `pager_inline.inl-count` returns an entry count `k` in
    `[1, 10]` with byte capacity `6 + 7 * (k - 1) >= ln` that is minimal (`6 + 7 * (k - 2) < ln` for `ln > 6`). -/
theorem pager_inl_count_bounds_and_minimal :
    inl_max_typed = 64 /\ forall ln : Int, 0 <= ln -> ln <= inl_max_typed ->
      1 <= inl_count_typed ln /\
      inl_count_typed ln <= 10 /\
      ln <= 6 + 7 * (inl_count_typed ln - 1) /\
      (6 < ln -> 6 + 7 * (inl_count_typed ln - 2) < ln) := by
  refine And.intro rfl fun ln hlo hhi => ?_
  rw [pager_inl_count_exact ln hlo hhi]
  simp only [inl_max_typed] at hhi
  by_cases hle : ln ≤ 6
  · simp only [hle, ite_true]; omega
  · simp only [hle, ite_false]; omega

/-- `pager_inline.inl-count` is monotone on `[0, INL-MAX]`. -/
theorem pager_inl_count_monotone (ln1 ln2 : Int)
    (h1 : 0 ≤ ln1) (h12 : ln1 ≤ ln2) (h2 : ln2 ≤ inl_max_typed) :
    inl_count_typed ln1 ≤ inl_count_typed ln2 := by
  simp only [inl_max_typed] at h2
  rw [pager_inl_count_exact ln1 h1 (by simp [inl_max_typed]; omega),
      pager_inl_count_exact ln2 (by omega) (by simp [inl_max_typed]; omega)]
  split <;> split <;> omega

/-- `pager_inline.inl-word-ok-p` accepts a 61-bit fixnum iff it lies in `[0, 2^56)`. -/
theorem pager_inl_word_ok_iff (w : Int) (hw : inFix61 w) :
    inl_word_ok_p_typed w = true ↔ 0 ≤ w ∧ w < 72057594037927936 := by
  have wrap_2p56 : aFxWrap 72057594037927936 = 72057594037927936 := rfl
  simp only [inl_word_ok_p_typed, Bool.and_eq_true, decide_eq_true_eq,
    aFxWrap_eq_self hw, wrap_0, wrap_2p56, ge_iff_le]

private theorem inFix61_aFxWrap (x : Int) : inFix61 (aFxWrap x) := by
  unfold aFxWrap inFix61 aFxHalf aFxModVal
  have hlo : 0 ≤ x % 2305843009213693952 := Int.emod_nonneg x (by decide)
  have hhi : x % 2305843009213693952 < 2305843009213693952 := Int.emod_lt_of_pos x (by decide)
  change -1152921504606846976 ≤
      (if x % 2305843009213693952 ≥ 1152921504606846976 then
        x % 2305843009213693952 - 2305843009213693952 else x % 2305843009213693952) ∧
    (if x % 2305843009213693952 ≥ 1152921504606846976 then
      x % 2305843009213693952 - 2305843009213693952 else x % 2305843009213693952) < 1152921504606846976
  split <;> omega

/-- Any head word accepted by `pager_inline.inl-head-ok-p` is strictly negative (so it never
    collides with a positive heap location), has entry count `k ∈ [1, 10]`, and places all
    `k - 1` data slots inside `0..30` (never colliding with slot 31). -/
theorem pager_inl_head_ok_implies_negative_and_bounded (h : Int) (hh : inFix61 h)
    (hok : inl_head_ok_p_typed h = true) :
    h < 0 ∧
    1 ≤ inl_head_count_typed h ∧
    inl_head_count_typed h ≤ 10 ∧
    inl_head_base_typed h + (inl_head_count_typed h - 1) ≤ 31 := by
  simp only [inl_head_ok_p_typed, Bool.and_eq_true, decide_eq_true_eq, ge_iff_le] at hok
  obtain ⟨⟨⟨⟨hneg, _⟩, hklo⟩, hkhi⟩, hslot⟩ := hok
  have hk_bound : inFix61 (inl_head_count_typed h) := inFix61_aFxWrap _
  have hb_bound : inFix61 (inl_head_base_typed h) := inFix61_aFxWrap _
  rw [aFxWrap_eq_self hh, wrap_0] at hneg
  rw [aFxWrap_eq_self hk_bound, wrap_1] at hklo
  have wrap_10 : aFxWrap 10 = 10 := rfl
  have wrap_31 : aFxWrap 31 = 31 := rfl
  rw [aFxWrap_eq_self hk_bound, wrap_10] at hkhi
  have h1 : inFix61 1 := inFix61_of_bounds (by omega) (by omega)
  have hk1 : inFix61 (inl_head_count_typed h - 1) := inFix61_of_bounds (by omega) (by omega)
  have hbk_small : 0 ≤ inl_head_base_typed h ∧ inl_head_base_typed h < 32 := by
    unfold inl_head_base_typed aFxAndInt
    have hmod31 : (Int.emod 31 aFxModVal).toNat = 31 := by decide
    rw [hmod31]
    have hle : ((Int.emod (aFxShrInt (aFxXorInt h (-1152921504606846976)) 52) aFxModVal).toNat &&& 31) ≤ 31 :=
      Nat.and_le_right
    have hwrap : inFix61 (Int.ofNat ((Int.emod (aFxShrInt (aFxXorInt h (-1152921504606846976)) 52) aFxModVal).toNat &&& 31)) := by
      rw [Int.ofNat_eq_natCast]
      exact inFix61_of_bounds (by omega) (by omega)
    rw [aFxWrap_eq_self hwrap, Int.ofNat_eq_natCast]
    omega
  have hsum : inFix61 (inl_head_base_typed h + (inl_head_count_typed h - 1)) :=
    inFix61_of_bounds (by omega) (by omega)
  rw [fxSubInt_eq hk_bound h1 hk1, fxAddInt_eq hb_bound hk1 hsum, aFxWrap_eq_self hsum, wrap_31] at hslot
  exact ⟨hneg, hklo, hkhi, hslot⟩

/-- Bitfield roundtrip and acceptance for `pager_inline` head words: packing any 6-byte payload
    `0 ≤ d < 2^48`, entry count `1 ≤ k ≤ 10`, and base slot `0 ≤ b` with `b + (k - 1) ≤ 31` into
    `h = -2^60 + d + k * 2^48 + b * 2^52` yields a valid fix61 head word whose unpacked count is
    `k`, unpacked base is `b`, and `inl_head_ok_p_typed h = true`. -/
theorem pager_inl_head_pack_roundtrip (d k b : Int)
    (hd : 0 ≤ d ∧ d < 281474976710656)
    (hk : 1 ≤ k ∧ k ≤ 10)
    (hb : 0 ≤ b ∧ b + (k - 1) ≤ 31) :
    let h := -1152921504606846976 + d + k * 281474976710656 + b * 4503599627370496
    inFix61 h ∧
    inl_head_count_typed h = k ∧
    inl_head_base_typed h = b ∧
    inl_head_ok_p_typed h = true := by
  intro h
  have hdef : h = -1152921504606846976 + d + k * 281474976710656 + b * 4503599627370496 := rfl
  have hfix : inFix61 h := inFix61_of_bounds (by omega) (by omega)
  have hm60 : inFix61 (-1152921504606846976) := inFix61_of_bounds (by omega) (by omega)
  have hdiff_eq : h - (-1152921504606846976) = d + k * 281474976710656 + b * 4503599627370496 := by omega
  have hdiff_fix : inFix61 (h - (-1152921504606846976)) := inFix61_of_bounds (by omega) (by omega)
  have hxor_eq : aFxXorInt h (-1152921504606846976) = d + k * 281474976710656 + b * 4503599627370496 := by
    have hlo : -1152921504606846976 ≤ h := hfix.1
    have hneg : h < 0 := by omega
    have hm_mod : (Int.emod (-1152921504606846976) aFxModVal).toNat = 1152921504606846976 := by decide
    have hh_mod : Int.emod h aFxModVal = h + 2305843009213693952 := by
      have h1 : Int.emod (h + aFxModVal) aFxModVal = Int.emod h aFxModVal := Int.add_emod_right h aFxModVal
      rw [← h1]
      exact Int.emod_eq_of_lt (by unfold aFxModVal; omega) (by unfold aFxModVal; omega)
    have hnat_xor : (h + 2305843009213693952).toNat ^^^ 1152921504606846976 = (h + 1152921504606846976).toNat := by
      let x : Nat := (h + 1152921504606846976).toNat
      have hsplit : (h + 2305843009213693952).toNat = 2 ^ 60 + x := by omega
      have hpow : (1152921504606846976 : Nat) = 2 ^ 60 := by decide
      have hlt : x < 2 ^ 60 := by omega
      change (h + 2305843009213693952).toNat ^^^ 1152921504606846976 = x
      rw [hsplit, hpow]
      apply Nat.eq_of_testBit_eq
      intro i
      rw [Nat.testBit_xor, Nat.testBit_two_pow]
      by_cases hi : i < 60
      · have hd : 2 ^ 60 = 2 ^ i * 2 ^ (60 - i) := by rw [← Nat.pow_add]; congr 1; omega
        have hdiv : (2 ^ 60 + x) / 2 ^ i = 2 ^ (60 - i) + x / 2 ^ i := by
          rw [hd, Nat.mul_add_div (Nat.two_pow_pos i)]
        have heven : 2 ^ (60 - i) % 2 = 0 := by
          have hk : 60 - i = (59 - i) + 1 := by omega
          rw [hk, Nat.pow_succ]; omega
        have hmod : (2 ^ (60 - i) + x / 2 ^ i) % 2 = (x / 2 ^ i) % 2 := by omega
        have hne60 : 60 ≠ i := by omega
        simp [Nat.testBit_eq_decide_div_mod_eq, hdiv, hmod, hne60]
      · by_cases heq : i = 60
        · subst heq
          have hdiv1 : (2 ^ 60 + x) / 2 ^ 60 = 1 := by
            have : (2 ^ 60 + x) / 2 ^ 60 = 1 + x / 2 ^ 60 := by
              rw [Nat.add_comm, Nat.add_div_right _ (Nat.two_pow_pos 60), Nat.add_comm]
            rw [this, Nat.div_eq_of_lt hlt]
          have hdiv2 : x / 2 ^ 60 = 0 := Nat.div_eq_of_lt hlt
          simp [Nat.testBit_eq_decide_div_mod_eq, hdiv1, hdiv2]
        · have hgt : 60 < i := by omega
          have hpow_lt : 2 ^ 60 + x < 2 ^ i := by
            have h2 : 2 ^ 61 ≤ 2 ^ i := Nat.pow_le_pow_right (by omega) (by omega)
            have : 2 ^ 60 + 2 ^ 60 = 2 ^ 61 := by decide
            omega
          have hx_lt : x < 2 ^ i := Nat.lt_of_le_of_lt (Nat.le_add_left x (2 ^ 60)) hpow_lt
          have hne60 : 60 ≠ i := by omega
          simp [Nat.testBit_eq_decide_div_mod_eq, Nat.div_eq_of_lt hpow_lt, Nat.div_eq_of_lt hx_lt, hne60]
    unfold aFxXorInt
    rw [hh_mod, hm_mod, hnat_xor, Int.ofNat_eq_natCast]
    have hcast : ((h + 1152921504606846976).toNat : Int) = d + k * 281474976710656 + b * 4503599627370496 := by omega
    rw [hcast, aFxWrap_eq_self (inFix61_of_bounds (by omega) (by omega))]
  have hkc : inl_head_count_typed h = k := by
    simp only [inl_head_count_typed, hxor_eq, aFxShrInt, aFxAndInt]
    have hs48 : (Int.emod (aFxWrap 48) 64).toNat = 48 := by decide
    have hp48 : ((2 : Int) ^ 48) = 281474976710656 := by decide
    have hmod15 : (Int.emod 15 aFxModVal).toNat = 15 := by decide
    rw [hs48, hp48, hmod15]
    have hinner : inFix61 (d + k * 281474976710656 + b * 4503599627370496) :=
      inFix61_of_bounds (by omega) (by omega)
    rw [aFxWrap_eq_self hinner]
    have hfdiv : Int.fdiv (d + k * 281474976710656 + b * 4503599627370496) 281474976710656 = k + b * 16 := by
      rw [Int.fdiv_eq_ediv_of_nonneg _ (by omega)]
      omega
    rw [hfdiv]
    have hkb_fix : inFix61 (k + b * 16) := inFix61_of_bounds (by omega) (by omega)
    rw [aFxWrap_eq_self hkb_fix]
    have hmod_kb : Int.emod (k + b * 16) aFxModVal = k + b * 16 :=
      Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
    rw [hmod_kb]
    have hnat : (k + b * 16).toNat &&& 15 = k.toNat := by
      have h1 : (k + b * 16).toNat = k.toNat + 16 * b.toNat := by omega
      rw [h1, Nat.and_two_pow_sub_one_eq_mod (k.toNat + 16 * b.toNat) 4]
      change (k.toNat + 16 * b.toNat) % 16 = k.toNat
      omega
    rw [hnat, Int.ofNat_eq_natCast]
    have hkn : (k.toNat : Int) = k := by omega
    rw [hkn, aFxWrap_eq_self (inFix61_of_bounds (by omega) (by omega))]
  have hbc : inl_head_base_typed h = b := by
    simp only [inl_head_base_typed, hxor_eq, aFxShrInt, aFxAndInt]
    have hs52 : (Int.emod (aFxWrap 52) 64).toNat = 52 := by decide
    have hp52 : ((2 : Int) ^ 52) = 4503599627370496 := by decide
    have hmod31 : (Int.emod 31 aFxModVal).toNat = 31 := by decide
    rw [hs52, hp52, hmod31]
    have hinner : inFix61 (d + k * 281474976710656 + b * 4503599627370496) :=
      inFix61_of_bounds (by omega) (by omega)
    rw [aFxWrap_eq_self hinner]
    have hfdiv : Int.fdiv (d + k * 281474976710656 + b * 4503599627370496) 4503599627370496 = b := by
      rw [Int.fdiv_eq_ediv_of_nonneg _ (by omega)]
      omega
    rw [hfdiv]
    have hb_fix : inFix61 b := inFix61_of_bounds (by omega) (by omega)
    rw [aFxWrap_eq_self hb_fix]
    have hmod_b : Int.emod b aFxModVal = b :=
      Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
    rw [hmod_b]
    have hnat : b.toNat &&& 31 = b.toNat := by
      rw [Nat.and_two_pow_sub_one_eq_mod b.toNat 5]
      change b.toNat % 32 = b.toNat
      omega
    rw [hnat, Int.ofNat_eq_natCast]
    have hbn : (b.toNat : Int) = b := by omega
    rw [hbn, aFxWrap_eq_self hb_fix]
  refine ⟨hfix, hkc, hbc, ?_⟩
  have h1 : inFix61 1 := inFix61_of_bounds (by omega) (by omega)
  have hk_fix : inFix61 k := inFix61_of_bounds (by omega) (by omega)
  have hb_fix : inFix61 b := inFix61_of_bounds (by omega) (by omega)
  have hk1_fix : inFix61 (k - 1) := inFix61_of_bounds (by omega) (by omega)
  have hbk_fix : inFix61 (b + (k - 1)) := inFix61_of_bounds (by omega) (by omega)
  have wrap_10 : aFxWrap 10 = 10 := rfl
  have wrap_31 : aFxWrap 31 = 31 := rfl
  have wrap_lim : aFxWrap 144115188075855872 = 144115188075855872 := rfl
  simp only [inl_head_ok_p_typed, hkc, hbc, hxor_eq,
    aFxWrap_eq_self hfix, wrap_0,
    aFxWrap_eq_self (inFix61_of_bounds (n := d + k * 281474976710656 + b * 4503599627370496) (by omega) (by omega)),
    wrap_lim, aFxWrap_eq_self hk_fix, wrap_1, wrap_10,
    fxSubInt_eq hk_fix h1 hk1_fix, fxAddInt_eq hb_fix hk1_fix hbk_fix,
    aFxWrap_eq_self hbk_fix, wrap_31,
    Bool.and_eq_true, decide_eq_true_eq, ge_iff_le]
  omega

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
#print axioms reactive_sub_offset_exact
#print axioms reactive_sub_offset_bounds_and_disjoint
#print axioms reactive_table_offset_exact_and_disjoint
#print axioms reactive_row_offset_bounds_and_disjoint
#print axioms reactive_signed_word_iff
#print axioms reactive_contribution_spec
#print axioms reactive_join_sum_exact_formula
#print axioms reactive_join_sum_split_roundtrip
#print axioms reactive_join_sum_injective
#print axioms wasm_valid_rows_iff
#print axioms wasm_valid_rows_staging_byte_bound
#print axioms wasm_valid_rows_rejects_nonpositive_and_overflow
#print axioms alnr_in_p_iff
#print axioms alnr_in_p_empty_interval
#print axioms alnr_in_p_disjoint_adjacent
#print axioms alnr_in_p_partition_cover
#print axioms alnr_reroute_p_iff
#print axioms alnr_reroute_excludes_lost_and_ok
#print axioms alnr_move_ranges_rejects_inverted
#print axioms alnr_move_ranges_rejects_out_of_bounds
#print axioms alnr_move_ranges_rejects_wraparound_merge
#print axioms alnr_move_ranges_prefix_split_conserves_keyspace
#print axioms alnr_move_ranges_suffix_split_conserves_keyspace
#print axioms alnr_move_ranges_full_merge_conserves_keyspace
#print axioms alnr_move_ranges_right_merge_conserves_keyspace
#print axioms alnr_route_gid_spec
#print axioms alnr_route_for_prefers_unfrozen
#print axioms sql_ident_start_iff
#print axioms sql_ident_cont_iff
#print axioms sql_ident_start_subset_cont
#print axioms sql_ident_cont_printable_ascii_only
#print axioms sql_ident_cont_excludes_sqli_metachars
#print axioms pager_inl_count_exact
#print axioms pager_inl_count_bounds_and_minimal
#print axioms pager_inl_count_monotone
#print axioms pager_inl_word_ok_iff
#print axioms pager_inl_head_ok_implies_negative_and_bounded
#print axioms pager_inl_head_pack_roundtrip

end AlienDbExtractedProof
