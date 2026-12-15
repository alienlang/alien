import TlsQuicKeyScheduleExtracted

/-
  Proofs about production TLS and QUIC declarations extracted by alien-lean.
  TLS coverage includes suite parameters, record budgets, and record sequence epochs.
  QUIC coverage includes traffic-secret widths, packet guards, and AEAD counters.

  The extractor stops at the SHA/HMAC operations used by HKDF and the bytes-concat
  used by TLS nonce construction. Key derivation, AEAD, header protection, the
  authenticated Key Update transition, and the socket owner CAS are outside this
  extraction. The extractor emits a reserved Lean field name for TLSConnection, so its copy
  and direction-selection helpers are excluded. The theorems concern the
  extracted values and guards. Socket ownership, record transmission, and
  cryptographic security remain outside these results. Traffic-secret guard fixtures
  cover sizes independently of suite binding. The packet replay theorem assumes
  enough extractor recursion fuel for the supplied list and fixnum endpoints.
-/

set_option maxRecDepth 4096
set_option linter.unusedSimpArgs false
set_option linter.unusedSectionVars false

namespace TlsQuicKeyScheduleExtractedProof

open AlienPrelude
open TlsQuicKeyScheduleExtracted

variable [AValModel]

private def Fix (n : Int) : Prop := -aFxHalf ≤ n ∧ n < aFxHalf

private theorem fix_true {n : Int} (h : Fix n) : aIsFix n = true := by
  simpa only [aIsFix, decide_eq_true_eq, ge_iff_le, Fix] using h

private theorem wrap_eq {n : Int} (h : Fix n) : aFxWrap n = n := by
  unfold aFxWrap Fix at *
  change (if n % 2305843009213693952 ≥ 1152921504606846976 then
    n % 2305843009213693952 - 2305843009213693952 else n % 2305843009213693952) = n
  change -1152921504606846976 ≤ n ∧ n < 1152921504606846976 at h
  split <;> omega

private theorem fix_add {a b : Int} (ha : Fix a) (hb : Fix b) (hab : Fix (a + b)) :
    aFxAdd (AVal.int a) (AVal.int b) = AVal.int (a + b) := by
  simp only [aFxAdd, fix_true ha, fix_true hb, Bool.and_self, ite_true,
    aFxAddInt, wrap_eq ha, wrap_eq hb, wrap_eq hab]

private theorem in61_true {n : Int} (h : aIsFix n = true) : aIn61 (AVal.int n) = true := by
  simp only [aIn61, aIsFix, aFxHalf, decide_eq_true_eq] at *
  omega

private theorem in64_true {n : Int} (h : aIsFix n = true) : aIn64 (AVal.int n) = true := by
  simp only [aIn64, aIsFix, aFxHalf, decide_eq_true_eq] at *
  omega

private theorem fx_eq {a b : Int} (ha : aIsFix a = true) (hb : aIsFix b = true) :
    aFxEq (AVal.int a) (AVal.int b) = aBool (decide (a = b)) := by
  simp only [aFxEq, ha, hb, Bool.and_self, ite_true]

/-- Only AES-256-GCM selects the 48-byte TLS transcript hash and HKDF width. -/
theorem tls_hash_width_48_iff (suite : Int) (h : aIsFix suite = true) :
    tls_cipher_hash_len (AVal.int suite) = AVal.int 48 ↔ suite = 4866 := by
  simp only [tls_cipher_hash_len, aGuard, in61_true h, ite_true, fx_eq h (by rfl : aIsFix 4866 = true), aTruth_aBool]
  by_cases hs : suite = 4866 <;> simp [hs, aFxHalf]

/-- TLS and QUIC request the same raw key width for every fixnum suite identifier. -/
theorem tls_quic_raw_key_width (suite : Int) :
    tls_cipher_key_len (AVal.int suite) = quic_key_len (AVal.int suite) := by
  rfl

/-- Zero-filled fixtures pass at both supported QUIC secret widths and fail at adjacent widths. -/
theorem quic_secret_width_edges :
    quic_secret_len_ok (AVal.str (List.replicate 31 0)) = AVal.nil ∧
    quic_secret_len_ok (AVal.str (List.replicate 32 0)) = aTrue ∧
    quic_secret_len_ok (AVal.str (List.replicate 33 0)) = AVal.nil ∧
    quic_secret_len_ok (AVal.str (List.replicate 47 0)) = AVal.nil ∧
    quic_secret_len_ok (AVal.str (List.replicate 48 0)) = aTrue ∧
    quic_secret_len_ok (AVal.str (List.replicate 49 0)) = AVal.nil := by
  exact ⟨rfl, rfl, rfl, rfl, rfl, rfl⟩

/-- For an empty record with a 12-byte nonce, the 33-byte fixture passes with tag 2 and fails with tag 3. -/
theorem tls_aes256_tag_guard :
    record_inputs_ok (AVal.str (List.replicate 32 0 ++ [2]))
      (AVal.str (List.replicate 12 0)) (AVal.int 0) = aTrue ∧
    record_inputs_ok (AVal.str (List.replicate 32 0 ++ [3]))
      (AVal.str (List.replicate 12 0)) (AVal.int 0) = AVal.nil := by
  exact ⟨rfl, rfl⟩

/-- Each fixed receive key passes just below its budget and fails at its budget. -/
theorem tls_receive_budget_edges :
    tls_rx_budget_ok (make_word64 (AVal.int 0) (AVal.int 8388607))
        (AVal.str (List.replicate 16 0)) = aTrue ∧
    tls_rx_budget_ok (make_word64 (AVal.int 0) (AVal.int 8388608))
        (AVal.str (List.replicate 16 0)) = AVal.nil ∧
    tls_rx_budget_ok (make_word64 (AVal.int 0) (AVal.int 8388607))
        (AVal.str (List.replicate 32 0 ++ [2])) = aTrue ∧
    tls_rx_budget_ok (make_word64 (AVal.int 0) (AVal.int 8388608))
        (AVal.str (List.replicate 32 0 ++ [2])) = AVal.nil ∧
    tls_rx_budget_ok (make_word64 (AVal.int 15) (AVal.int 4294967295))
        (AVal.str (List.replicate 32 0)) = aTrue ∧
    tls_rx_budget_ok (make_word64 (AVal.int 16) (AVal.int 0))
        (AVal.str (List.replicate 32 0)) = AVal.nil := by exact ⟨rfl, rfl, rfl, rfl, rfl, rfl⟩

/-- A valid record-sequence high lane of at least 16 saturates the count regardless of the low lane. -/
theorem tls_sequence_count_saturates (hi lo : Int)
    (hh : 16 ≤ hi) (hhi : aIsFix hi = true) (hlo : aIsFix lo = true) :
    tls_seq_count (make_word64 (AVal.int hi) (AVal.int lo)) = AVal.int 68719476736 := by
  have hg : aFxGe (AVal.int hi) (AVal.int 16) = aTrue := by
    simp only [aFxGe, hhi, show aIsFix 16 = true by rfl, Bool.and_self, ite_true,
      ge_iff_le, hh, decide_true, aBool]
  simp [tls_seq_count, in64_true hhi, in64_true hlo, in61_true hhi, hg, -aIn64, -aIn61, -aIsFix,
    -aFxGe, show aIn61 (AVal.int 68719476736) = true by rfl]

/-- With strict checking off, the two live QUIC reserved-bit tests are complements. -/
theorem quic_reserved_checks_agree (long : Bool) (firstByte : Int) :
    reserved_ok_typed firstByte long false = !reserved_set_typed long firstByte := by
  cases long <;> simp

/-- An established connection chooses 1-RTT whenever those close keys are available. -/
theorem quic_close_prefers_established_1rtt (initial handshake : Bool) :
    close_space_idx_typed initial handshake true 1 = 2 := by
  simp

/-- Below the replay floor the decision is independent of the range list and its scan fuel. -/
theorem quic_replay_below_floor (rs : AVal) (floor pn : Int) (fuel : Nat)
    (hr : aIsList rs = true) (hf : aIsFix floor = true) (hp : aIsFix pn = true) (hlt : pn < floor) :
    pn_window_dup fuel rs (AVal.int floor) (AVal.int pn) = aTrue := by
  simp [pn_window_dup, hr, hf, hp, in61_true hf, in61_true hp, hlt, aBool, -aIn61, -aIsFix, -aIsList]

/-- Encode the receive window's inclusive high/low pairs in the extracted list representation. -/
def encodeRanges : List (Int × Int) → AVal
  | [] => AVal.nil
  | (hi, lo) :: rest => AVal.pair (AVal.pair (AVal.int hi) (AVal.int lo)) (encodeRanges rest)

private theorem rangeListValid (rs : List (Int × Int)) : aIsList (encodeRanges rs) = true := by
  cases rs with
  | nil => rfl
  | cons r rs => cases r; rfl

private theorem range_scan (rs : List (Int × Int)) (pn : Int) (fuel : Nat)
    (hfit : rs.length ≤ fuel) (hp : aIsFix pn = true)
    (hrs : ∀ r ∈ rs, aIsFix r.1 = true ∧ aIsFix r.2 = true) :
    ranges_has fuel (encodeRanges rs) (AVal.int pn) = aTrue ↔
      ∃ r ∈ rs, r.2 ≤ pn ∧ pn ≤ r.1 := by
  induction rs generalizing fuel with
  | nil => cases fuel <;> simp [ranges_has, encodeRanges, in61_true hp, -aIn61]
  | cons r rs ih =>
    cases fuel with
    | zero => simp at hfit
    | succ fuel =>
      obtain ⟨hi, lo⟩ := r
      obtain ⟨hh, hl⟩ := hrs (hi, lo) (List.mem_cons_self)
      have hfit' : rs.length ≤ fuel := by
        simp only [List.length_cons] at hfit
        omega
      have hrs' : ∀ r ∈ rs, aIsFix r.1 = true ∧ aIsFix r.2 = true :=
        fun r hr => hrs r (List.mem_cons_of_mem _ hr)
      have hle : aFxLe (AVal.int pn) (AVal.int hi) = aBool (decide (pn ≤ hi)) := by
        simp only [aFxLe, hp, hh, Bool.and_self, ite_true]
      have hge : aFxGe (AVal.int pn) (AVal.int lo) = aBool (decide (lo ≤ pn)) := by
        simp only [aFxGe, hp, hl, Bool.and_self, ite_true]
      simp only [ranges_has, encodeRanges, aIsList, aGuardTy, ite_true, in61_true hp,
        aGuard, aNull, aTruth, Bool.false_eq_true, ite_false, aCar, aCdr, hle, hge, aTruth_aBool]
      have hmem : (∃ r ∈ (hi, lo) :: rs, r.2 ≤ pn ∧ pn ≤ r.1) ↔
          (lo ≤ pn ∧ pn ≤ hi) ∨ (∃ r ∈ rs, r.2 ≤ pn ∧ pn ≤ r.1) := by
        constructor
        · rintro ⟨r, hm, hr⟩
          rcases List.mem_cons.mp hm with he | ht
          · subst r
            exact Or.inl hr
          · exact Or.inr ⟨r, ht, hr⟩
        · rintro (hhit | ⟨r, hr, hhit⟩)
          · exact ⟨(hi, lo), List.mem_cons_self, hhit⟩
          · exact ⟨r, List.mem_cons_of_mem _ hr, hhit⟩
      rw [hmem]
      by_cases hph : pn ≤ hi <;> by_cases hpl : lo ≤ pn <;>
        simp only [hph, hpl, decide_true, decide_false, ite_true, ite_false, aBool, aTruth,
          Bool.false_eq_true, ih fuel hfit' hrs',
          true_and, false_and, true_or, false_or, and_false, and_true]

/-- With enough fuel for the recorded intervals, the live replay guard implements the floor or interval rule. -/
theorem quic_replay_window_iff (rs : List (Int × Int)) (floor pn : Int) (fuel : Nat)
    (hf : aIsFix floor = true) (hp : aIsFix pn = true) (hfit : rs.length ≤ fuel)
    (hrs : ∀ r ∈ rs, aIsFix r.1 = true ∧ aIsFix r.2 = true) :
    pn_window_dup fuel (encodeRanges rs) (AVal.int floor) (AVal.int pn) = aTrue ↔
      pn < floor ∨ (∃ r ∈ rs, r.2 ≤ pn ∧ pn ≤ r.1) := by
  have hlt : aFxLt (AVal.int pn) (AVal.int floor) = aBool (decide (pn < floor)) := by
    simp only [aFxLt, hp, hf, Bool.and_self, ite_true]
  simp only [pn_window_dup, rangeListValid rs, aGuardTy, ite_true, in61_true hf,
    in61_true hp, aGuard, hlt, aTruth_aBool]
  by_cases hd : pn < floor <;> simp [hd, range_scan rs pn fuel hfit hp hrs]

/-- One packet number/IV fixture checks nonce byte order across the 32-bit boundary. -/
theorem quic_nonce_crosses_word_boundary :
    pn_nonce (AVal.str [11, 22, 33, 44, 1, 2, 3, 4, 5, 6, 7, 8]) (AVal.int 4328719365) =
      AVal.str [11, 22, 33, 44, 1, 2, 3, 5, 7, 5, 3, 13] := by rfl

/-- The failure helper changes only the failure count and returns no key, IV, or rotation request. -/
theorem quic_failure_changes_only_failure_count
    (txSecret rxSecret txPhase rxPhase updates firstTx firstRx previousKey previousIv txCount integrityLimit
      confidentialityLimit : AVal)
    (rxFails : Int) (h0 : 0 ≤ rxFails) (hmax : rxFails + 1 < aFxHalf) :
    let ku := AVal.vec [AVal.sym "__struct_qkeyup", txSecret, rxSecret, txPhase, rxPhase, updates,
      firstTx, firstRx, previousKey, previousIv, txCount, AVal.int rxFails, integrityLimit,
      confidentialityLimit]
    let next := AVal.vec [AVal.sym "__struct_qkeyup", txSecret, rxSecret, txPhase, rxPhase, updates,
      firstTx, firstRx, previousKey, previousIv, txCount, AVal.int (rxFails + 1), integrityLimit,
      confidentialityLimit]
    ku_fail ku = make_kuopenres (AVal.int 0) (AVal.int (-1)) (AVal.str []) (AVal.int 0)
      next (AVal.str []) (AVal.str []) AVal.nil := by
  have hc : Fix rxFails := by unfold Fix; omega
  have hn : Fix (rxFails + 1) := by unfold Fix; omega
  have hsum := fix_add hc (by unfold Fix; decide : Fix 1) hn
  have hr : aIn61 (AVal.int rxFails) = true := by
    apply in61_true
    exact fix_true hc
  have hs : aIn61 (AVal.int (rxFails + 1)) = true := by
    apply in61_true
    exact fix_true hn
  simp [ku_fail, hsum, hr, hs, -aIn61, -aFxAdd,
    show aIn61 (AVal.int 0) = true by rfl, show aIn61 (AVal.int (-1)) = true by rfl]

/-- The transmit counter helper leaves the existing key phase and all other fields unchanged. -/
theorem quic_transmit_changes_only_transmit_count
    (txSecret rxSecret txPhase rxPhase updates firstTx firstRx previousKey previousIv rxFails integrityLimit
      confidentialityLimit : AVal)
    (txCount : Int) (h0 : 0 ≤ txCount) (hmax : txCount + 1 < aFxHalf) :
    let ku := AVal.vec [AVal.sym "__struct_qkeyup", txSecret, rxSecret, txPhase, rxPhase, updates,
      firstTx, firstRx, previousKey, previousIv, AVal.int txCount, rxFails, integrityLimit,
      confidentialityLimit]
    ku_inc_tx_pkts ku = AVal.vec [AVal.sym "__struct_qkeyup", txSecret, rxSecret, txPhase, rxPhase,
      updates, firstTx, firstRx, previousKey, previousIv, AVal.int (txCount + 1), rxFails,
      integrityLimit, confidentialityLimit] := by
  have hc : Fix txCount := by unfold Fix; omega
  have hn : Fix (txCount + 1) := by unfold Fix; omega
  have hsum := fix_add hc (by unfold Fix; decide : Fix 1) hn
  have hr : aIn61 (AVal.int txCount) = true := by
    apply in61_true
    exact fix_true hc
  have hs : aIn61 (AVal.int (txCount + 1)) = true := by
    apply in61_true
    exact fix_true hn
  simp [ku_inc_tx_pkts, hsum, hr, hs, -aIn61, -aFxAdd]

/-- Check sequence reset and the first increment, a low-lane carry, and the exhaustion guard. -/
theorem tls_record_epoch_reset_and_carry :
    tls_seq_zero = make_word64 (AVal.int 0) (AVal.int 0) ∧
    tls_seq_next tls_seq_zero = make_word64 (AVal.int 0) (AVal.int 1) ∧
    tls_seq_next (make_word64 (AVal.int 7) (AVal.int 4294967295)) =
      make_word64 (AVal.int 8) (AVal.int 0) ∧
    tls_seq_ok (make_word64 (AVal.int 4294967295) (AVal.int 4294967295)) = AVal.nil := by exact ⟨rfl, rfl, rfl, rfl⟩

/-- Only AES-128-GCM (4865) uses a 16-byte key; all other suites use 32-byte keys. -/
theorem tls_key_width_16_iff (suite : Int) (h : aIsFix suite = true) :
    tls_cipher_key_len (AVal.int suite) = AVal.int 16 ↔ suite = 4865 := by
  simp only [tls_cipher_key_len, aGuard, in61_true h, ite_true,
    fx_eq h (by rfl : aIsFix 4865 = true), aTruth_aBool]
  by_cases hs : suite = 4865 <;> simp [hs, aRet61, aIn61, aIsFix, aFxHalf]

private theorem fix_of_bounds {x : Int} (h1 : -1152921504606846976 ≤ x) (h2 : x < 1152921504606846976) :
    Fix x := ⟨h1, h2⟩

private theorem isfix_of_bounds {x : Int} (h1 : -1152921504606846976 ≤ x) (h2 : x < 1152921504606846976) :
    aIsFix x = true := fix_true ⟨h1, h2⟩

/-- TLS key-length dispatch selects AES-128-GCM (16 B), AES-256-GCM (33 B tagged), or ChaCha20 (else). -/
theorem tls_key_cipher_classification (bs : List UInt8) (hlen : bs.length < 2 ^ 60) :
    tls_key_cipher (AVal.str bs) =
      if bs.length = 16 then AVal.int 4865
      else if bs.length = 33 then AVal.int 4866
      else AVal.int 4867 := by
  have hfix : aIsFix (bs.length : Int) = true := isfix_of_bounds (by omega) (by omega)
  have he16 : aFxEq (AVal.int (bs.length : Int)) (AVal.int 16) = aBool (decide (bs.length = 16)) := by
    rw [fx_eq hfix (by rfl : aIsFix 16 = true)]
    by_cases h : bs.length = 16
    · rw [h]; rfl
    · have hi : ¬((bs.length : Int) = 16) := by omega
      simp only [h, hi, decide_false]
  have he33 : aFxEq (AVal.int (bs.length : Int)) (AVal.int 33) = aBool (decide (bs.length = 33)) := by
    rw [fx_eq hfix (by rfl : aIsFix 33 = true)]
    by_cases h : bs.length = 33
    · rw [h]; rfl
    · have hi : ¬((bs.length : Int) = 33) := by omega
      simp only [h, hi, decide_false]
  have hlen_eq : aLen (AVal.str bs) = AVal.int (bs.length : Int) := rfl
  simp only [tls_key_cipher, aGuardTy, aIsStr, ite_true, hlen_eq, he16, he33, aTruth_aBool]
  by_cases h16 : bs.length = 16
  · simp only [h16, decide_true, ite_true, aRet61, show aIn61 (AVal.int 4865) = true by rfl]
  · by_cases h33 : bs.length = 33
    · simp only [h16, h33, decide_false, decide_true, Bool.false_eq_true, ite_false, ite_true,
        aRet61, show aIn61 (AVal.int 4866) = true by rfl]
      rfl
    · simp only [h16, h33, decide_false, Bool.false_eq_true, ite_false,
        aRet61, show aIn61 (AVal.int 4867) = true by rfl, ite_true]

/-- QUIC suite-for-key resolution binds 16-byte keys to AES-128-GCM and otherwise distinguishes AES-256-GCM vs ChaCha20. -/
theorem quic_suite_for_key_classification (cipher : Int) (hc : aIsFix cipher = true)
    (bs : List UInt8) (hlen : bs.length < 2 ^ 60) :
    quic_suite_for_key (AVal.int cipher) (AVal.str bs) =
      if bs.length = 16 then AVal.int 4865
      else if cipher = 4866 then AVal.int 4866
      else AVal.int 4867 := by
  have hfix : aIsFix (bs.length : Int) = true := isfix_of_bounds (by omega) (by omega)
  have he16 : aFxEq (AVal.int (bs.length : Int)) (AVal.int 16) = aBool (decide (bs.length = 16)) := by
    rw [fx_eq hfix (by rfl : aIsFix 16 = true)]
    by_cases h : bs.length = 16
    · rw [h]; rfl
    · have hi : ¬((bs.length : Int) = 16) := by omega
      simp only [h, hi, decide_false]
  have he256 : aFxEq (AVal.int cipher) (AVal.int 4866) = aBool (decide (cipher = 4866)) :=
    fx_eq hc (by rfl : aIsFix 4866 = true)
  have hlen_eq : aLen (AVal.str bs) = AVal.int (bs.length : Int) := rfl
  simp only [quic_suite_for_key, aGuard, aGuardTy, in61_true hc, aIsStr, ite_true, hlen_eq,
    show cipher_aes_128_gcm = AVal.int 4865 by rfl,
    show cipher_aes_256_gcm = AVal.int 4866 by rfl,
    show cipher_chacha20_poly1305 = AVal.int 4867 by rfl,
    he16, he256, aTruth_aBool]
  by_cases h16 : bs.length = 16
  · simp only [h16, decide_true, ite_true, aRet61, show aIn61 (AVal.int 4865) = true by rfl]
  · by_cases h256 : cipher = 4866
    · simp only [h16, h256, decide_false, decide_true, Bool.false_eq_true, ite_false, ite_true,
        aRet61, show aIn61 (AVal.int 4866) = true by rfl]
    · simp only [h16, h256, decide_false, Bool.false_eq_true, ite_false, ite_true,
        aRet61, show aIn61 (AVal.int 4867) = true by rfl]

/-- TLS record limit enforces the 2^23 AES-GCM ceiling on 16-byte and 33-byte keys, and 2^36 for ChaCha20. -/
theorem tls_record_limit_spec (keyLen : Int) (rx : Bool) (h : Fix keyLen) :
    tls_record_limit_typed keyLen rx =
      if keyLen = 16 ∨ keyLen = 33 then 8388608 else 68719476736 := by
  simp only [tls_record_limit_typed, wrap_eq h,
    show aFxWrap 16 = 16 by rfl, show aFxWrap 33 = 33 by rfl]
  by_cases h16 : keyLen = 16 <;> by_cases h33 : keyLen = 33 <;> simp [h16, h33]

/-- QUIC RFC 9001 AEAD confidentiality and integrity limits for all three supported suites, always positive. -/
theorem quic_aead_limits_spec (cipher : Int) (h : Fix cipher) :
    quic_aead_conf_limit_typed cipher = (if cipher = 4867 then 9007199254740991 else 8388608) ∧
    quic_aead_integ_limit_typed cipher = (if cipher = 4867 then 68719476736 else 4503599627370496) ∧
    0 < quic_aead_conf_limit_typed cipher ∧
    0 < quic_aead_integ_limit_typed cipher := by
  simp only [quic_aead_conf_limit_typed, quic_aead_integ_limit_typed, cipher_chacha20_poly1305_typed,
    wrap_eq h, show aFxWrap 4867 = 4867 by rfl]
  by_cases hc : cipher = 4867 <;> simp [hc]

/-- TLS 1.3 handshake message type guard accepts exact matches or Certificate/CertificateRequest when sentinel 1311 is expected. -/
theorem tls_hs_type_ok_spec (got want : Int) (hg : Fix got) (hw : Fix want) :
    tls_hs_type_ok_typed got want = true ↔
      got = want ∨ (want = 1311 ∧ (got = 13 ∨ got = 11)) := by
  simp only [tls_hs_type_ok_typed, wrap_eq hg, wrap_eq hw,
    show aFxWrap 1311 = 1311 by rfl, show aFxWrap 13 = 13 by rfl, show aFxWrap 11 = 11 by rfl,
    Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]

private theorem w64_is_raw (hi lo : Int) (hh : aIsFix hi = true) (hl : aIsFix lo = true) :
    aIsRawStruct 0 "__struct_word64" 2 (make_word64 (AVal.int hi) (AVal.int lo)) = true := by
  simp [make_word64, in64_true hh, in64_true hl, -aIn64]

private theorem w64_hi (hi lo : Int) (hh : aIsFix hi = true) (hl : aIsFix lo = true) :
    word64_hi (make_word64 (AVal.int hi) (AVal.int lo)) = AVal.int hi := by
  simp [word64_hi, make_word64, in64_true hh, in64_true hl, -aIn64]

private theorem w64_lo (hi lo : Int) (hh : aIsFix hi = true) (hl : aIsFix lo = true) :
    word64_lo (make_word64 (AVal.int hi) (AVal.int lo)) = AVal.int lo := by
  simp [word64_lo, make_word64, in64_true hh, in64_true hl, -aIn64]

/-- A 64-bit TLS sequence number is valid iff it has not reached the 2^64 - 1 exhaustion sentinel. -/
theorem tls_seq_ok_iff (hi lo : Int) (hhi : 0 ≤ hi ∧ hi < 4294967296) (hlo : 0 ≤ lo ∧ lo < 4294967296) :
    tls_seq_ok (make_word64 (AVal.int hi) (AVal.int lo)) = aTrue ↔
      ¬(hi = 4294967295 ∧ lo = 4294967295) := by
  have hf_hi : aIsFix hi = true := isfix_of_bounds (by omega) (by omega)
  have hf_lo : aIsFix lo = true := isfix_of_bounds (by omega) (by omega)
  have hm_hi : aFxEq (AVal.int hi) (AVal.int 4294967295) = aBool (decide (hi = 4294967295)) :=
    fx_eq hf_hi (by rfl)
  have hm_lo : aFxEq (AVal.int lo) (AVal.int 4294967295) = aBool (decide (lo = 4294967295)) :=
    fx_eq hf_lo (by rfl)
  simp only [tls_seq_ok, aGuardTy, w64_is_raw hi lo hf_hi hf_lo, ite_true,
    w64_hi hi lo hf_hi hf_lo, w64_lo hi lo hf_hi hf_lo, hm_hi, hm_lo, aTruth_aBool]
  by_cases hh : hi = 4294967295 <;> by_cases hl : lo = 4294967295 <;>
    simp only [hh, hl, decide_true, decide_false, Bool.false_eq_true, ite_true, ite_false,
      aBool, aNot, aTruth, and_self, and_false, false_and, not_true_eq_false, not_false_eq_true,
      iff_true, iff_false]
  · intro h; cases h
  · rfl
  · rfl
  · rfl

private theorem u32_id (x : Int) (h0 : 0 ≤ x) (h1 : x < 4294967296) :
    u32 (AVal.int x) = AVal.int x := by
  have hfix : aIsFix x = true := isfix_of_bounds (by omega) (by omega)
  have hand : aFxAndInt x 4294967295 = x := by
    change aFxWrap (Int.ofNat ((x % 2305843009213693952).toNat &&& (2 ^ 32 - 1))) = x
    rw [Nat.and_two_pow_sub_one_eq_mod, Int.emod_eq_of_lt h0 (by omega),
      Nat.mod_eq_of_lt (by omega), Int.ofNat_eq_natCast, Int.toNat_of_nonneg h0]
    exact wrap_eq (fix_of_bounds (by omega) (by omega))
  simp only [u32, aGuard, in61_true hfix, ite_true, aFxAnd, hfix,
    show aIsFix 4294967295 = true by rfl, Bool.and_self, hand, aRet61]

private theorem shr32_eq (x : Int) (h0 : 0 ≤ x) (h1 : x < 8589934592) :
    aFxShr (AVal.int x) (AVal.int 32) = AVal.int (x / 4294967296) := by
  have hfix : aIsFix x = true := isfix_of_bounds (by omega) (by omega)
  have hsh : aFxShrInt x 32 = x / 4294967296 := by
    change aFxWrap (Int.fdiv (aFxWrap x) (2 ^ (aFxWrap 32 % 64).toNat)) = x / 4294967296
    have hw : aFxWrap x = x := wrap_eq (fix_of_bounds (by omega) (by omega))
    rw [hw, show (aFxWrap 32 % 64).toNat = 32 by rfl,
      Int.fdiv_eq_ediv_of_nonneg _ (by decide)]
    exact wrap_eq (fix_of_bounds (by omega) (by omega))
  simp only [aFxShr, hfix, show aIsFix 32 = true by rfl, Bool.and_self, ite_true, hsh]

/-- Sequence increment without low-lane overflow advances lo by 1 and leaves hi unchanged. -/
theorem tls_seq_next_no_carry (hi lo : Int)
    (hhi : 0 ≤ hi ∧ hi < 4294967296) (hlo : 0 ≤ lo ∧ lo < 4294967295) :
    tls_seq_next (make_word64 (AVal.int hi) (AVal.int lo)) =
      make_word64 (AVal.int hi) (AVal.int (lo + 1)) := by
  have hf_hi : aIsFix hi = true := isfix_of_bounds (by omega) (by omega)
  have hf_lo : aIsFix lo = true := isfix_of_bounds (by omega) (by omega)
  have hf_lo1 : aIsFix (lo + 1) = true := isfix_of_bounds (by omega) (by omega)
  have hadd_lo : aFxAdd (AVal.int lo) (AVal.int 1) = AVal.int (lo + 1) :=
    fix_add (a := lo) (b := 1) (fix_of_bounds (by omega) (by omega)) (fix_of_bounds (by omega) (by omega))
      (fix_of_bounds (by omega) (by omega))
  have hadd_hi0 : aFxAdd (AVal.int hi) (AVal.int 0) = AVal.int hi := by
    have := fix_add (a := hi) (b := 0) (fix_of_bounds (by omega) (by omega)) (fix_of_bounds (by omega) (by omega))
      (fix_of_bounds (by omega) (by omega))
    simpa using this
  have hdiv0 : (lo + 1) / 4294967296 = 0 := by omega
  simp only [tls_seq_next, word64_add, aGuardTy,
    w64_is_raw hi lo hf_hi hf_lo, w64_is_raw 0 1 (by rfl) (by rfl), ite_true,
    w64_hi hi lo hf_hi hf_lo, w64_lo hi lo hf_hi hf_lo,
    w64_hi 0 1 (by rfl) (by rfl), w64_lo 0 1 (by rfl) (by rfl),
    hadd_lo, hadd_hi0, shr32_eq (lo + 1) (by omega) (by omega), hdiv0,
    u32_id hi hhi.1 hhi.2, u32_id (lo + 1) (by omega) (by omega),
    w64_is_raw hi (lo + 1) hf_hi hf_lo1]

/-- Sequence increment at lo = 2^32 - 1 carries cleanly into hi + 1 and resets lo to 0. -/
theorem tls_seq_next_carry (hi : Int) (hhi : 0 ≤ hi ∧ hi < 4294967295) :
    tls_seq_next (make_word64 (AVal.int hi) (AVal.int 4294967295)) =
      make_word64 (AVal.int (hi + 1)) (AVal.int 0) := by
  have hf_hi : aIsFix hi = true := isfix_of_bounds (by omega) (by omega)
  have hf_hi1 : aIsFix (hi + 1) = true := isfix_of_bounds (by omega) (by omega)
  have hadd_hi0 : aFxAdd (AVal.int hi) (AVal.int 0) = AVal.int hi := by
    have := fix_add (a := hi) (b := 0) (fix_of_bounds (by omega) (by omega)) (fix_of_bounds (by omega) (by omega))
      (fix_of_bounds (by omega) (by omega))
    simpa using this
  have hadd_hi1 : aFxAdd (AVal.int hi) (AVal.int 1) = AVal.int (hi + 1) :=
    fix_add (a := hi) (b := 1) (fix_of_bounds (by omega) (by omega)) (fix_of_bounds (by omega) (by omega))
      (fix_of_bounds (by omega) (by omega))
  simp only [tls_seq_next, word64_add, aGuardTy,
    w64_is_raw hi 4294967295 hf_hi (by rfl), w64_is_raw 0 1 (by rfl) (by rfl), ite_true,
    w64_hi hi 4294967295 hf_hi (by rfl), w64_lo hi 4294967295 hf_hi (by rfl),
    w64_hi 0 1 (by rfl) (by rfl), w64_lo 0 1 (by rfl) (by rfl),
    show aFxAdd (AVal.int 4294967295) (AVal.int 1) = AVal.int 4294967296 by rfl,
    show aFxShr (AVal.int 4294967296) (AVal.int 32) = AVal.int 1 by rfl,
    hadd_hi0, hadd_hi1, u32_id (hi + 1) (by omega) (by omega),
    show u32 (AVal.int 4294967296) = AVal.int 0 by rfl,
    w64_is_raw (hi + 1) 0 hf_hi1 (by rfl)]

/-- Below the 2^36 saturation threshold, tls_seq_count computes the exact 64-bit count hi * 2^32 + lo. -/
theorem tls_seq_count_exact (hi lo : Int)
    (hhi : 0 ≤ hi ∧ hi < 16) (hlo : 0 ≤ lo ∧ lo < 4294967296) :
    tls_seq_count (make_word64 (AVal.int hi) (AVal.int lo)) = AVal.int (hi * 4294967296 + lo) := by
  have hf_hi : aIsFix hi = true := isfix_of_bounds (by omega) (by omega)
  have hf_lo : aIsFix lo = true := isfix_of_bounds (by omega) (by omega)
  have hf_tot : aIsFix (hi * 4294967296 + lo) = true := isfix_of_bounds (by omega) (by omega)
  have hge_f : aFxGe (AVal.int hi) (AVal.int 16) = AVal.nil := by
    simp only [aFxGe, hf_hi, show aIsFix 16 = true by rfl, Bool.and_self, ite_true, aBool]
    have : ¬(hi ≥ 16) := by omega
    simp only [this, decide_false, Bool.false_eq_true, ite_false]
  have hmul : aFxMul (AVal.int hi) (AVal.int 4294967296) = AVal.int (hi * 4294967296) := by
    have hwhi : aFxWrap hi = hi := wrap_eq (fix_of_bounds (by omega) (by omega))
    have hwp : aFxWrap (hi * 4294967296) = hi * 4294967296 := wrap_eq (fix_of_bounds (by omega) (by omega))
    simp only [aFxMul, hf_hi, show aIsFix 4294967296 = true by rfl, Bool.and_self, ite_true,
      aFxMulInt, hwhi, show aFxWrap 4294967296 = 4294967296 by rfl, hwp]
  have hadd : aFxAdd (AVal.int (hi * 4294967296)) (AVal.int lo) = AVal.int (hi * 4294967296 + lo) :=
    fix_add (a := hi * 4294967296) (b := lo) (fix_of_bounds (by omega) (by omega))
      (fix_of_bounds (by omega) (by omega))
      (fix_of_bounds (by omega) (by omega))
  simp only [tls_seq_count, aGuardTy, w64_is_raw hi lo hf_hi hf_lo, ite_true,
    w64_hi hi lo hf_hi hf_lo, w64_lo hi lo hf_hi hf_lo,
    hge_f, aTruth, Bool.false_eq_true, ite_false,
    hmul, hadd, aRet61, in61_true hf_tot]

/-- Initial QUIC Key Update state starts at phase 0/0 with zero updates, zero packets/failures, and RFC 9001 AES-GCM limits. -/
theorem quic_ku_empty_invariants :
    ku_empty_typed.tx_phase = 0 ∧ ku_empty_typed.rx_phase = 0 ∧ ku_empty_typed.updates = 0 ∧
    ku_empty_typed.first_tx_pn = -1 ∧ ku_empty_typed.tx_pkts = 0 ∧ ku_empty_typed.rx_fails = 0 ∧
    ku_empty_typed.integ_limit = 4503599627370496 ∧ ku_empty_typed.conf_limit = 8388608 := by
  exact ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩

/-- Clearing previous-phase 1-RTT receive keys wipes prev_rx_key and prev_rx_iv to empty while preserving all other fields. -/
theorem quic_ku_clear_prev_preserves
    (txSecret rxSecret txPhase rxPhase updates firstTx firstRx txCount rxFails integrityLimit
      confidentialityLimit : AVal)
    (prevKey prevIv : List UInt8) (hlen : prevKey.length < 2 ^ 60) :
    let ku := AVal.vec [AVal.sym "__struct_qkeyup", txSecret, rxSecret, txPhase, rxPhase, updates,
      firstTx, firstRx, AVal.str prevKey, AVal.str prevIv, txCount, rxFails, integrityLimit,
      confidentialityLimit]
    ku_clear_prev ku =
      if prevKey.length = 0 then ku
      else AVal.vec [AVal.sym "__struct_qkeyup", txSecret, rxSecret, txPhase, rxPhase, updates,
        firstTx, firstRx, AVal.str [], AVal.str [], txCount, rxFails, integrityLimit,
        confidentialityLimit] := by
  have hfix : aIsFix (prevKey.length : Int) = true := isfix_of_bounds (by omega) (by omega)
  have he0 : aFxEq (AVal.int (prevKey.length : Int)) (AVal.int 0) = aBool (decide (prevKey.length = 0)) := by
    rw [fx_eq hfix (by rfl : aIsFix 0 = true)]
    by_cases h : prevKey.length = 0
    · rw [h]; rfl
    · have hi : ¬((prevKey.length : Int) = 0) := by omega
      simp only [h, hi, decide_false]
  have hlen_eq : aLen (AVal.str prevKey) = AVal.int (prevKey.length : Int) := rfl
  have hprev : qkeyup_prev_rx_key (AVal.vec [AVal.sym "__struct_qkeyup", txSecret, rxSecret, txPhase,
      rxPhase, updates, firstTx, firstRx, AVal.str prevKey, AVal.str prevIv, txCount, rxFails,
      integrityLimit, confidentialityLimit]) = AVal.str prevKey := by
    simp [qkeyup_prev_rx_key]
  have hbox : aIsBoxedStruct "__struct_qkeyup" 13 (AVal.vec [AVal.sym "__struct_qkeyup", txSecret,
      rxSecret, txPhase, rxPhase, updates, firstTx, firstRx, AVal.str prevKey, AVal.str prevIv,
      txCount, rxFails, integrityLimit, confidentialityLimit]) = true := by
    simp [aIsBoxedStruct]
  have hbox2 : aIsBoxedStruct "__struct_qkeyup" 13 (AVal.vec [AVal.sym "__struct_qkeyup", txSecret,
      rxSecret, txPhase, rxPhase, updates, firstTx, firstRx, AVal.str [], AVal.str [],
      txCount, rxFails, integrityLimit, confidentialityLimit]) = true := by
    simp [aIsBoxedStruct]
  have hw1 : qkeyup_with_prev_rx_iv (qkeyup_with_prev_rx_key (AVal.vec [AVal.sym "__struct_qkeyup",
      txSecret, rxSecret, txPhase, rxPhase, updates, firstTx, firstRx, AVal.str prevKey, AVal.str prevIv,
      txCount, rxFails, integrityLimit, confidentialityLimit]) (AVal.str [])) (AVal.str []) =
      AVal.vec [AVal.sym "__struct_qkeyup", txSecret, rxSecret, txPhase, rxPhase, updates,
        firstTx, firstRx, AVal.str [], AVal.str [], txCount, rxFails, integrityLimit, confidentialityLimit] := by
    simp [qkeyup_with_prev_rx_key, qkeyup_with_prev_rx_iv]
  dsimp only
  simp only [ku_clear_prev, aGuardTy, hbox, ite_true, hprev, hlen_eq, he0, aTruth_aBool, hw1]
  by_cases h0 : prevKey.length = 0
  · simp only [h0, decide_true, ite_true, hbox]
  · simp only [h0, decide_false, Bool.false_eq_true, ite_false, hbox2, ite_true]

/-- Selecting classic-only KEX preference disables both PQ-only and PQ-offer modes. -/
theorem quic_pref_classic_disables_pq (pref : Int) (h : pref_classic_typed pref = true) :
    pref_pq_only_typed pref = false ∧ pref_offer_pq_typed pref = false := by
  constructor
  · unfold pref_pq_only_typed; rw [h]; rfl
  · unfold pref_offer_pq_typed; rw [h]; rfl

/-- Selecting PQ-only KEX preference implies PQ is offered and classic-only is false. -/
theorem quic_pref_pq_only_implies_offer_pq (pref : Int) (h : pref_pq_only_typed pref = true) :
    pref_offer_pq_typed pref = true ∧ pref_classic_typed pref = false := by
  have hc : pref_classic_typed pref = false := by
    have h1 := h
    unfold pref_pq_only_typed at h1
    cases hc0 : pref_classic_typed pref
    · rfl
    · rw [hc0] at h1; contradiction
  constructor
  · unfold pref_offer_pq_typed; rw [hc, h]; rfl
  · exact hc

private theorem u8_toNat_ofNat (n : Nat) (h : n < 256) : (UInt8.ofNat n).toNat = n := by
  simp [UInt8.ofNat, UInt8.toNat, BitVec.toNat_ofNat, Nat.mod_eq_of_lt h]

/-- Encoding any 16-bit unsigned integer with bytes_u16_be and reading back with u16_be_at is an exact round-trip. -/
theorem tls_u16_be_roundtrip (v : Int) (hv0 : 0 ≤ v) (hv1 : v < 65536) :
    u16_be_at (bytes_u16_be (AVal.int v)) (AVal.int 0) = AVal.int v := by
  have hfv : aIsFix v = true := isfix_of_bounds (by omega) (by omega)
  have hsh : aFxShrInt v 8 = v / 256 := by
    change aFxWrap (Int.fdiv (aFxWrap v) (2 ^ (aFxWrap 8 % 64).toNat)) = v / 256
    have hw : aFxWrap v = v := wrap_eq (fix_of_bounds (by omega) (by omega))
    rw [hw, show (aFxWrap 8 % 64).toNat = 8 by rfl, Int.fdiv_eq_ediv_of_nonneg _ (by decide)]
    exact wrap_eq (fix_of_bounds (by omega) (by omega))
  have ha1 : aFxAndInt (v / 256) 255 = v / 256 := by
    change aFxWrap (Int.ofNat (((v / 256) % 2305843009213693952).toNat &&& (2 ^ 8 - 1))) = v / 256
    rw [Nat.and_two_pow_sub_one_eq_mod, Int.emod_eq_of_lt (by omega) (by omega),
      Nat.mod_eq_of_lt (by omega), Int.ofNat_eq_natCast, Int.toNat_of_nonneg (by omega)]
    exact wrap_eq (fix_of_bounds (by omega) (by omega))
  have ha2 : aFxAndInt v 255 = v % 256 := by
    change aFxWrap (Int.ofNat ((v % 2305843009213693952).toNat &&& (2 ^ 8 - 1))) = v % 256
    rw [Nat.and_two_pow_sub_one_eq_mod, Int.emod_eq_of_lt hv0 (by omega),
      Int.ofNat_eq_natCast, Int.natCast_emod, Int.toNat_of_nonneg hv0]
    exact wrap_eq (fix_of_bounds (by omega) (by omega))
  have hf_hi : aIsFix (v / 256) = true := isfix_of_bounds (by omega) (by omega)
  have hbe : bytes_u16_be (AVal.int v) =
      AVal.str [UInt8.ofNat (v / 256).toNat, UInt8.ofNat (v % 256).toNat] := by
    have hm1 : (v / 256) % 256 = v / 256 := by omega
    have hm2 : (v % 256) % 256 = v % 256 := by omega
    have hn1 : (v / 256).toNat % 256 = (v / 256).toNat := Nat.mod_eq_of_lt (by omega)
    have hn2 : (v % 256).toNat % 256 = (v % 256).toNat := Nat.mod_eq_of_lt (by omega)
    simp only [bytes_u16_be, aGuard, in61_true hfv, ite_true, aFxShr, hfv,
      show aIsFix 8 = true by rfl, Bool.and_self, hsh, aFxAnd, hf_hi,
      show aIsFix 255 = true by rfl, ha1, ha2, aBytesByte, aBytesOfInt, aLowBytes, aLeBytes,
      show ((2 : Int) ^ (8 * 1)) = 256 by decide, hm1, hm2, hn1, hn2, aStrAppend,
      List.cons_append, List.nil_append, aGuardTy, aIsStr]
  rw [hbe]
  simp only [u16_be_at, aGuardTy, aIsStr, ite_true, aGuard,
    show aIn61 (AVal.int 0) = true by rfl, aBytesU16BeAt, aBytesLoad,
    show aIsFix 0 = true by rfl, Bool.not_true, Bool.false_eq_true, ite_false,
    List.length_cons, List.length_nil, Int.toNat_zero,
    show ((0 : Int) < 0 ∨ (0 + 1 + 1 : Nat) < 0 + 2) = False by decide,
    List.drop_zero, List.take_succ_cons, List.take_zero,
    List.reverse_cons, List.reverse_nil, List.nil_append, List.cons_append, aLeNat,
    u8_toNat_ofNat (v / 256).toNat (by omega), u8_toNat_ofNat (v % 256).toNat (by omega)]
  have hrec : Int.ofNat ((v % 256).toNat + 256 * ((v / 256).toNat + 256 * 0)) = v := by
    rw [Int.ofNat_eq_natCast, Int.natCast_add, Int.natCast_mul, Int.natCast_add, Int.natCast_mul]; omega
  rw [hrec]
  simp only [aRet61, in61_true hfv, ite_true]

private theorem nat_or_eq_add_of_disj (a b : Nat) (h : ∀ i : Nat, (a.testBit i && b.testBit i) = false) :
    a ||| b = a + b := by
  have hb : ∀ k : Nat, ∀ a b : Nat, a < 2 ^ k → b < 2 ^ k → (∀ i : Nat, (a.testBit i && b.testBit i) = false) → a ||| b = a + b := by
    intro k
    induction k with
    | zero =>
      intro a b ha hb _
      have ha0 : a = 0 := by omega
      have hb0 : b = 0 := by omega
      rw [ha0, hb0]; rfl
    | succ k ih =>
      intro a b ha hb hd
      have hdiv : (a / 2) ||| (b / 2) = a / 2 + b / 2 := ih (a / 2) (b / 2) (by omega) (by omega) (fun i => by
        have := hd (i + 1)
        rwa [Nat.testBit_succ, Nat.testBit_succ] at this)
      have h0 := hd 0
      simp only [Nat.testBit_zero] at h0
      have hmod : (a % 2) ||| (b % 2) = a % 2 + b % 2 := by
        have ha2 : a % 2 = 0 ∨ a % 2 = 1 := by omega
        have hb2 : b % 2 = 0 ∨ b % 2 = 1 := by omega
        rcases ha2 with ha0 | ha1 <;> rcases hb2 with hb0 | hb1
        · rw [ha0, hb0]; decide
        · rw [ha0, hb1]; decide
        · rw [ha1, hb0]; decide
        · simp [ha1, hb1] at h0
      have hmod_lt : (a % 2) ||| (b % 2) < 2 := by
        rw [hmod]
        have ha2 : a % 2 = 0 ∨ a % 2 = 1 := by omega
        have hb2 : b % 2 = 0 ∨ b % 2 = 1 := by omega
        rcases ha2 with ha | ha <;> rcases hb2 with hb | hb <;> simp [ha, hb] at h0 ⊢
      have hsplit : a ||| b = 2 * ((a / 2) ||| (b / 2)) + ((a % 2) ||| (b % 2)) := by
        apply Nat.eq_of_testBit_eq
        intro i
        cases i with
        | zero =>
          rw [Nat.testBit_or, Nat.testBit_zero, Nat.testBit_zero, Nat.testBit_zero]
          have : (2 * (a / 2 ||| b / 2) + (a % 2 ||| b % 2)) % 2 = (a % 2 ||| b % 2) := by omega
          rw [this, hmod]
          have ha2 : a % 2 = 0 ∨ a % 2 = 1 := by omega
          have hb2 : b % 2 = 0 ∨ b % 2 = 1 := by omega
          rcases ha2 with ha | ha <;> rcases hb2 with hb | hb <;> simp [ha, hb] at h0 ⊢
        | succ i =>
          rw [Nat.testBit_or, Nat.testBit_succ, Nat.testBit_succ, Nat.testBit_succ]
          have : (2 * (a / 2 ||| b / 2) + (a % 2 ||| b % 2)) / 2 = (a / 2 ||| b / 2) := by omega
          rw [this, Nat.testBit_or]
      rw [hsplit, hdiv, hmod]
      omega
  have hka : a < 2 ^ (a + b + 1) := by
    have : a + 1 ≤ 2 ^ (a + b + 1) := Nat.le_trans (by omega) (Nat.lt_two_pow_self (n := a + b + 1))
    omega
  have hkb : b < 2 ^ (a + b + 1) := by
    have : b + 1 ≤ 2 ^ (a + b + 1) := Nat.le_trans (by omega) (Nat.lt_two_pow_self (n := a + b + 1))
    omega
  exact hb (a + b + 1) a b hka hkb h

private theorem swap32_nat (x : Int) (hx0 : 0 ≤ x) (hx1 : x < 2 ^ 60) :
    swap32 (AVal.int x) =
      AVal.int ((((x % 256) * 2 ^ 24 + ((x / 2 ^ 8) % 256) * 2 ^ 16) +
                (((x / 2 ^ 16) % 256) * 2 ^ 8 + (x / 2 ^ 24) % 256))) := by
  have hfx : aIsFix x = true := by simp only [aIsFix, aFxHalf, decide_eq_true_eq]; omega
  have hbyte : ∀ k : Nat, k < 64 → aFxShrInt x k = x / 2 ^ k := by
    intro k hk
    change aFxWrap (Int.fdiv (aFxWrap x) (2 ^ (aFxWrap (k : Int) % 64).toNat)) = x / 2 ^ k
    have hwx : aFxWrap x = x := wrap_eq ⟨by unfold aFxHalf; omega, by unfold aFxHalf; omega⟩
    have hwk : aFxWrap (k : Int) = k := wrap_eq ⟨by unfold aFxHalf; omega, by unfold aFxHalf; omega⟩
    rw [hwx, hwk, Int.emod_eq_of_lt (by omega) (by omega), Int.toNat_natCast,
      Int.fdiv_eq_ediv_of_nonneg _ (Int.le_of_lt (by
        have : 0 < (2 : Nat) ^ k := Nat.pos_of_ne_zero (by simp)
        exact_mod_cast this))]
    have hp : (0 : Int) < 2 ^ k := by
      have : 0 < (2 : Nat) ^ k := Nat.pos_of_ne_zero (by simp); exact_mod_cast this
    have hq0 : 0 ≤ x / 2 ^ k := Int.ediv_nonneg hx0 (Int.le_of_lt hp)
    have hq1 : x / 2 ^ k ≤ x := Int.ediv_le_self _ hx0
    exact wrap_eq ⟨by unfold aFxHalf; omega, by unfold aFxHalf; omega⟩
  have hand_ff : ∀ y : Int, 0 ≤ y → y < 2 ^ 60 → aFxAndInt y 255 = y % 256 := by
    intro y hy0 hy1
    change aFxWrap (Int.ofNat ((y % 2305843009213693952).toNat &&& (2 ^ 8 - 1))) = y % 256
    rw [Nat.and_two_pow_sub_one_eq_mod, Int.emod_eq_of_lt hy0 (by omega),
      Int.ofNat_eq_natCast, Int.natCast_emod, Int.toNat_of_nonneg hy0]
    exact wrap_eq ⟨by unfold aFxHalf; omega, by unfold aFxHalf; omega⟩
  have hand_ff00 : ∀ y : Int, 0 ≤ y → y < 2 ^ 60 → aFxAndInt y 65280 = ((y / 256) % 256) * 256 := by
    intro y hy0 hy1
    change aFxWrap (Int.ofNat ((y % 2305843009213693952).toNat &&& 65280)) = ((y / 256) % 256) * 256
    rw [Int.emod_eq_of_lt hy0 (by omega)]
    have hn : y.toNat &&& 65280 = ((y.toNat / 256) % 256) * 256 := by
      apply Nat.eq_of_testBit_eq
      intro i
      rw [Nat.testBit_and]
      have h1 : (((y.toNat / 256) % 256) * 256) = ((y.toNat >>> 8) &&& (2 ^ 8 - 1)) <<< 8 := by
        rw [Nat.shiftLeft_eq, Nat.shiftRight_eq_div_pow, Nat.and_two_pow_sub_one_eq_mod]
      rw [h1, Nat.testBit_shiftLeft, Nat.testBit_and, Nat.testBit_shiftRight]
      by_cases hi : i < 8
      · have h65 : Nat.testBit 65280 i = false := by
          have : i = 0 ∨ i = 1 ∨ i = 2 ∨ i = 3 ∨ i = 4 ∨ i = 5 ∨ i = 6 ∨ i = 7 := by omega
          rcases this with h | h | h | h | h | h | h | h <;> (rw [h]; decide)
        simp [show ¬(8 ≤ i) by omega, h65]
      · by_cases hi16 : i < 16
        · have h65 : Nat.testBit 65280 i = true := by
            have : i = 8 ∨ i = 9 ∨ i = 10 ∨ i = 11 ∨ i = 12 ∨ i = 13 ∨ i = 14 ∨ i = 15 := by omega
            rcases this with h | h | h | h | h | h | h | h <;> (rw [h]; decide)
          have h255 : Nat.testBit (2 ^ 8 - 1) (i - 8) = true := by
            have : i - 8 = 0 ∨ i - 8 = 1 ∨ i - 8 = 2 ∨ i - 8 = 3 ∨ i - 8 = 4 ∨ i - 8 = 5 ∨ i - 8 = 6 ∨ i - 8 = 7 := by omega
            rcases this with h | h | h | h | h | h | h | h <;> (rw [h]; decide)
          have hidx : 8 + (i - 8) = i := by omega
          simp [show 8 ≤ i by omega, h65, h255, hidx]
        · have h65 : Nat.testBit 65280 i = false := Nat.testBit_lt_two_pow (by
            have : 2 ^ 16 ≤ 2 ^ i := Nat.pow_le_pow_right (by decide) (by omega); omega)
          have h255 : Nat.testBit (2 ^ 8 - 1) (i - 8) = false := Nat.testBit_lt_two_pow (by
            have : 2 ^ 8 ≤ 2 ^ (i - 8) := Nat.pow_le_pow_right (by decide) (by omega); omega)
          simp [show 8 ≤ i by omega, h65, h255]
    rw [hn, Int.ofNat_eq_natCast, Int.natCast_mul, Int.natCast_emod, Int.natCast_ediv, Int.toNat_of_nonneg hy0]
    exact wrap_eq ⟨by unfold aFxHalf; omega, by unfold aFxHalf; omega⟩
  have hshl_nat : ∀ (y : Int) (k : Nat), 0 ≤ y → y < 2 ^ 16 → k ≤ 24 → aFxShlInt y k = y * 2 ^ k := by
    intro y k hy0 hy1 hk
    change aFxWrap (Int.ofNat ((y % 2305843009213693952).toNat <<< (aFxWrap (k : Int) % 64).toNat)) = y * 2 ^ k
    have hwk : aFxWrap (k : Int) = k := wrap_eq ⟨by unfold aFxHalf; omega, by unfold aFxHalf; omega⟩
    rw [Int.emod_eq_of_lt hy0 (by omega), hwk,
      Int.emod_eq_of_lt (by omega) (by omega), Int.toNat_natCast,
      Nat.shiftLeft_eq, Int.ofNat_eq_natCast, Int.natCast_mul, Int.toNat_of_nonneg hy0, Int.natCast_pow]
    change aFxWrap (y * (2 : Int) ^ k) = y * 2 ^ k
    have hpk : (2 : Int) ^ k ≤ 2 ^ 24 := by
      have : (2 : Nat) ^ k ≤ 2 ^ 24 := Nat.pow_le_pow_right (by decide) hk; exact_mod_cast this
    have hp0 : (0 : Int) ≤ (2 : Int) ^ k := by
      have : 0 < (2 : Nat) ^ k := Nat.pos_of_ne_zero (by simp); exact_mod_cast Nat.le_of_lt this
    have hyk : y * (2 : Int) ^ k ≤ 2 ^ 16 * 2 ^ 24 := Int.mul_le_mul (by omega) hpk hp0 (by omega)
    have hyk0 : 0 ≤ y * (2 : Int) ^ k := Int.mul_nonneg hy0 hp0
    exact wrap_eq (fix_of_bounds (by omega) (by omega))
  have hor_disj : ∀ (a b : Int), 0 ≤ a → 0 ≤ b → a < 2 ^ 32 → b < 2 ^ 32 →
      (∀ i : Nat, (a.toNat.testBit i && b.toNat.testBit i) = false) →
      aFxOrInt a b = a + b := by
    intro a b ha0 hb0 ha1 hb1 hdisj
    change aFxWrap (Int.ofNat ((a % 2305843009213693952).toNat ||| (b % 2305843009213693952).toNat)) = a + b
    rw [Int.emod_eq_of_lt ha0 (by omega), Int.emod_eq_of_lt hb0 (by omega),
      nat_or_eq_add_of_disj a.toNat b.toNat hdisj,
      Int.ofNat_eq_natCast, Int.natCast_add, Int.toNat_of_nonneg ha0, Int.toNat_of_nonneg hb0]
    exact wrap_eq (fix_of_bounds (by omega) (by omega))
  let c0 := x % 256
  let c1 := (x / 256) % 256
  let c2 := (x / 65536) % 256
  let c3 := (x / 16777216) % 256
  have hc0 : 0 ≤ c0 ∧ c0 < 256 := ⟨Int.emod_nonneg _ (by decide), Int.emod_lt_of_pos _ (by decide)⟩
  have hc1 : 0 ≤ c1 ∧ c1 < 256 := ⟨Int.emod_nonneg _ (by decide), Int.emod_lt_of_pos _ (by decide)⟩
  have hc2 : 0 ≤ c2 ∧ c2 < 256 := ⟨Int.emod_nonneg _ (by decide), Int.emod_lt_of_pos _ (by decide)⟩
  have hc3 : 0 ≤ c3 ∧ c3 < 256 := ⟨Int.emod_nonneg _ (by decide), Int.emod_lt_of_pos _ (by decide)⟩
  have hs8 : aFxShrInt x 8 = x / 256 := hbyte 8 (by decide)
  have hs24 : aFxShrInt x 24 = x / 16777216 := hbyte 24 (by decide)
  have ht1 : aFxShlInt (aFxAndInt x 255) 24 = c0 * 2 ^ 24 := by
    rw [hand_ff x hx0 hx1]; exact hshl_nat c0 24 hc0.1 (by omega) (by decide)
  have ht2 : aFxShlInt (aFxAndInt x 65280) 8 = c1 * 2 ^ 16 := by
    rw [hand_ff00 x hx0 hx1]
    have hsh8 : aFxShlInt (c1 * 256) 8 = (c1 * 256) * 2 ^ 8 := hshl_nat (c1 * 256) 8 (by omega) (by omega) (by decide)
    rw [hsh8]; omega
  have ht3 : aFxAndInt (aFxShrInt x 8) 65280 = c2 * 2 ^ 8 := by
    rw [hs8, hand_ff00 (x / 256) (by omega) (by omega)]
    have : x / 256 / 256 = x / 65536 := by omega
    rw [this]; rfl
  have ht4 : aFxAndInt (aFxShrInt x 24) 255 = c3 := by
    rw [hs24, hand_ff (x / 16777216) (by omega) (by omega)]
  have hdisj1 : ∀ i : Nat, ((c0 * 2 ^ 24).toNat.testBit i && (c1 * 2 ^ 16).toNat.testBit i) = false := by
    intro i
    by_cases hi : i < 24
    · have h0 : (c0 * 2 ^ 24).toNat.testBit i = false := by
        have he : (c0 * 2 ^ 24).toNat = c0.toNat <<< 24 := by rw [Nat.shiftLeft_eq]; omega
        rw [he, Nat.testBit_shiftLeft]; simp [show ¬(24 ≤ i) by omega]
      rw [h0]; rfl
    · have hlt : (c1 * 2 ^ 16).toNat < 2 ^ i := by
        have : 2 ^ 24 ≤ 2 ^ i := Nat.pow_le_pow_right (by decide) (by omega); omega
      rw [Nat.testBit_lt_two_pow hlt]; exact Bool.and_false _
  have hdisj2 : ∀ i : Nat, ((c2 * 2 ^ 8).toNat.testBit i && c3.toNat.testBit i) = false := by
    intro i
    by_cases hi : i < 8
    · have h0 : (c2 * 2 ^ 8).toNat.testBit i = false := by
        have he : (c2 * 2 ^ 8).toNat = c2.toNat <<< 8 := by rw [Nat.shiftLeft_eq]; omega
        rw [he, Nat.testBit_shiftLeft]; simp [show ¬(8 ≤ i) by omega]
      rw [h0]; rfl
    · have hlt : c3.toNat < 2 ^ i := by
        have : 2 ^ 8 ≤ 2 ^ i := Nat.pow_le_pow_right (by decide) (by omega); omega
      rw [Nat.testBit_lt_two_pow hlt]; exact Bool.and_false _
  have hdisj3 : ∀ i : Nat, ((c0 * 2 ^ 24 + c1 * 2 ^ 16).toNat.testBit i &&
      (c2 * 2 ^ 8 + c3).toNat.testBit i) = false := by
    intro i
    by_cases hi : i < 16
    · have h0 : (c0 * 2 ^ 24 + c1 * 2 ^ 16).toNat.testBit i = false := by
        have he : (c0 * 2 ^ 24 + c1 * 2 ^ 16).toNat = (c0.toNat * 256 + c1.toNat) <<< 16 := by
          rw [Nat.shiftLeft_eq]; omega
        rw [he, Nat.testBit_shiftLeft]; simp [show ¬(16 ≤ i) by omega]
      rw [h0]; rfl
    · have hlt : (c2 * 2 ^ 8 + c3).toNat < 2 ^ i := by
        have : 2 ^ 16 ≤ 2 ^ i := Nat.pow_le_pow_right (by decide) (by omega); omega
      rw [Nat.testBit_lt_two_pow hlt]; exact Bool.and_false _
  have hhi_or : aFxOrInt (c0 * 2 ^ 24) (c1 * 2 ^ 16) = c0 * 2 ^ 24 + c1 * 2 ^ 16 :=
    hor_disj _ _ (by omega) (by omega) (by omega) (by omega) hdisj1
  have hlo_or : aFxOrInt (c2 * 2 ^ 8) c3 = c2 * 2 ^ 8 + c3 :=
    hor_disj _ _ (by omega) (by omega) (by omega) (by omega) hdisj2
  have htot_or : aFxOrInt (c0 * 2 ^ 24 + c1 * 2 ^ 16) (c2 * 2 ^ 8 + c3) =
      (c0 * 2 ^ 24 + c1 * 2 ^ 16) + (c2 * 2 ^ 8 + c3) :=
    hor_disj _ _ (by omega) (by omega) (by omega) (by omega) hdisj3
  have hfix_c0 : aIsFix (aFxAndInt x 255) = true := by rw [hand_ff x hx0 hx1]; exact isfix_of_bounds (by omega) (by omega)
  have hfix_c1 : aIsFix (aFxAndInt x 65280) = true := by rw [hand_ff00 x hx0 hx1]; exact isfix_of_bounds (by omega) (by omega)
  have hfix_s8 : aIsFix (aFxShrInt x 8) = true := by rw [hs8]; exact isfix_of_bounds (by omega) (by omega)
  have hfix_s24 : aIsFix (aFxShrInt x 24) = true := by rw [hs24]; exact isfix_of_bounds (by omega) (by omega)
  have hfix_t1 : aIsFix (c0 * 2 ^ 24) = true := by simp only [aIsFix, aFxHalf, decide_eq_true_eq]; omega
  have hfix_t2 : aIsFix (c1 * 2 ^ 16) = true := by simp only [aIsFix, aFxHalf, decide_eq_true_eq]; omega
  have hfix_t3 : aIsFix (c2 * 2 ^ 8) = true := by simp only [aIsFix, aFxHalf, decide_eq_true_eq]; omega
  have hfix_t4 : aIsFix c3 = true := by simp only [aIsFix, aFxHalf, decide_eq_true_eq]; omega
  have hfix_hi : aIsFix (c0 * 2 ^ 24 + c1 * 2 ^ 16) = true := by simp only [aIsFix, aFxHalf, decide_eq_true_eq]; omega
  have hfix_lo : aIsFix (c2 * 2 ^ 8 + c3) = true := by simp only [aIsFix, aFxHalf, decide_eq_true_eq]; omega
  have hfix_tot : aIsFix ((c0 * 2 ^ 24 + c1 * 2 ^ 16) + (c2 * 2 ^ 8 + c3)) = true := by simp only [aIsFix, aFxHalf, decide_eq_true_eq]; omega
  simp only [swap32, aGuard, in61_true hfx, ite_true, aFxAnd, aFxShl, aFxShr, aFxOr,
    hfx, hfix_c0, hfix_c1, hfix_s8, hfix_s24, hfix_t1, hfix_t2, hfix_t3, hfix_t4, hfix_hi, hfix_lo,
    show aIsFix 255 = true by rfl, show aIsFix 65280 = true by rfl,
    show aIsFix 8 = true by rfl, show aIsFix 24 = true by rfl,
    Bool.and_self, ht1, ht2, ht3, ht4, hhi_or, hlo_or, htot_or, aRet61, in61_true hfix_tot]
  rfl

private theorem byte4_testBit (x0 x1 x2 x3 : UInt8) (i : Nat) :
    (x0.toNat + x1.toNat * 256 + x2.toNat * 65536 + x3.toNat * 16777216).testBit i =
      if i < 8 then x0.toNat.testBit i
      else if i < 16 then x1.toNat.testBit (i - 8)
      else if i < 24 then x2.toNat.testBit (i - 16)
      else if i < 32 then x3.toNat.testBit (i - 24)
      else false := by
  have hx0 := x0.toNat_lt; have hx1 := x1.toNat_lt; have hx2 := x2.toNat_lt; have hx3 := x3.toNat_lt
  rw [Nat.testBit_eq_decide_div_mod_eq]
  by_cases h8 : i < 8
  · simp only [h8, ite_true, Nat.testBit_eq_decide_div_mod_eq]
    have hd : 2 ^ i ∣ 256 := show 2 ^ i ∣ 2 ^ 8 from Nat.pow_dvd_pow 2 (by omega)
    obtain ⟨m, hm⟩ := hd
    have hm_even : 2 ∣ m := by
      have : 2 ^ (i + 1) ∣ 2 ^ 8 := Nat.pow_dvd_pow 2 (by omega)
      rw [Nat.pow_succ] at this
      have : 2 ^ i * 2 ∣ 2 ^ i * m := by rw [← hm]; exact this
      exact (Nat.mul_dvd_mul_iff_left (Nat.pos_of_ne_zero (by simp))).mp this
    obtain ⟨m', rfl⟩ := hm_even
    have hq : x0.toNat + x1.toNat * 256 + x2.toNat * 65536 + x3.toNat * 16777216 =
        x0.toNat + 2 ^ i * (2 * (x1.toNat * m' + x2.toNat * (m' * 256) + x3.toNat * (m' * 65536))) := by
      have h1 : x1.toNat * 256 = 2 ^ i * (2 * (x1.toNat * m')) := by rw [hm]; ac_rfl
      have h2 : x2.toNat * 65536 = 2 ^ i * (2 * (x2.toNat * (m' * 256))) := by
        have : 65536 = 256 * 256 := rfl; rw [this, hm]; ac_rfl
      have h3 : x3.toNat * 16777216 = 2 ^ i * (2 * (x3.toNat * (m' * 65536))) := by
        have : 16777216 = 256 * 65536 := rfl; rw [this, hm]; ac_rfl
      rw [Nat.add_assoc, Nat.add_assoc, h1, h2, h3, ← Nat.mul_add, ← Nat.mul_add, ← Nat.mul_add, ← Nat.mul_add, ← Nat.add_assoc]
    rw [hq, Nat.add_mul_div_left _ _ (Nat.pos_of_ne_zero (by simp)), Nat.add_mul_mod_self_left]
  · by_cases h16 : i < 16
    · simp only [h8, h16, ite_false, ite_true, Nat.testBit_eq_decide_div_mod_eq]
      have hpow : 2 ^ i = 256 * 2 ^ (i - 8) := by
        have : i = 8 + (i - 8) := by omega
        conv => lhs; rw [this, Nat.pow_add]; rfl
      rw [hpow, ← Nat.div_div_eq_div_mul]
      have hdiv1 : (x0.toNat + x1.toNat * 256 + x2.toNat * 65536 + x3.toNat * 16777216) / 256 =
          x1.toNat + x2.toNat * 256 + x3.toNat * 65536 := by omega
      rw [hdiv1]
      have hd : 2 ^ (i - 8) ∣ 256 := show 2 ^ (i - 8) ∣ 2 ^ 8 from Nat.pow_dvd_pow 2 (by omega)
      obtain ⟨m, hm⟩ := hd
      have hm_even : 2 ∣ m := by
        have : 2 ^ (i - 8 + 1) ∣ 2 ^ 8 := Nat.pow_dvd_pow 2 (by omega)
        rw [Nat.pow_succ] at this
        have : 2 ^ (i - 8) * 2 ∣ 2 ^ (i - 8) * m := by rw [← hm]; exact this
        exact (Nat.mul_dvd_mul_iff_left (Nat.pos_of_ne_zero (by simp))).mp this
      obtain ⟨m', rfl⟩ := hm_even
      have hq : x1.toNat + x2.toNat * 256 + x3.toNat * 65536 =
          x1.toNat + 2 ^ (i - 8) * (2 * (x2.toNat * m' + x3.toNat * (m' * 256))) := by
        have h1 : x2.toNat * 256 = 2 ^ (i - 8) * (2 * (x2.toNat * m')) := by rw [hm]; ac_rfl
        have h2 : x3.toNat * 65536 = 2 ^ (i - 8) * (2 * (x3.toNat * (m' * 256))) := by
          have : 65536 = 256 * 256 := rfl; rw [this, hm]; ac_rfl
        rw [Nat.add_assoc, h1, h2, ← Nat.mul_add, ← Nat.mul_add]
      rw [hq, Nat.add_mul_div_left _ _ (Nat.pos_of_ne_zero (by simp)), Nat.add_mul_mod_self_left]
    · by_cases h24 : i < 24
      · simp only [h8, h16, h24, ite_false, ite_true, Nat.testBit_eq_decide_div_mod_eq]
        have hpow : 2 ^ i = 65536 * 2 ^ (i - 16) := by
          have : i = 16 + (i - 16) := by omega
          conv => lhs; rw [this, Nat.pow_add]; rfl
        rw [hpow, ← Nat.div_div_eq_div_mul]
        have hdiv1 : (x0.toNat + x1.toNat * 256 + x2.toNat * 65536 + x3.toNat * 16777216) / 65536 =
            x2.toNat + x3.toNat * 256 := by omega
        rw [hdiv1]
        have hd : 2 ^ (i - 16) ∣ 256 := show 2 ^ (i - 16) ∣ 2 ^ 8 from Nat.pow_dvd_pow 2 (by omega)
        obtain ⟨m, hm⟩ := hd
        have hm_even : 2 ∣ m := by
          have : 2 ^ (i - 16 + 1) ∣ 2 ^ 8 := Nat.pow_dvd_pow 2 (by omega)
          rw [Nat.pow_succ] at this
          have : 2 ^ (i - 16) * 2 ∣ 2 ^ (i - 16) * m := by rw [← hm]; exact this
          exact (Nat.mul_dvd_mul_iff_left (Nat.pos_of_ne_zero (by simp))).mp this
        obtain ⟨m', rfl⟩ := hm_even
        have hq : x2.toNat + x3.toNat * 256 = x2.toNat + 2 ^ (i - 16) * (2 * (x3.toNat * m')) := by
          have h1 : x3.toNat * 256 = 2 ^ (i - 16) * (2 * (x3.toNat * m')) := by rw [hm]; ac_rfl
          rw [h1]
        rw [hq, Nat.add_mul_div_left _ _ (Nat.pos_of_ne_zero (by simp)), Nat.add_mul_mod_self_left]
      · by_cases h32 : i < 32
        · simp only [h8, h16, h24, h32, ite_false, ite_true, Nat.testBit_eq_decide_div_mod_eq]
          have hpow : 2 ^ i = 16777216 * 2 ^ (i - 24) := by
            have : i = 24 + (i - 24) := by omega
            conv => lhs; rw [this, Nat.pow_add]; rfl
          rw [hpow, ← Nat.div_div_eq_div_mul]
          have hdiv1 : (x0.toNat + x1.toNat * 256 + x2.toNat * 65536 + x3.toNat * 16777216) / 16777216 =
              x3.toNat := by omega
          rw [hdiv1]
        · simp only [h8, h16, h24, h32, ite_false]
          have : 2 ^ 32 ≤ 2 ^ i := Nat.pow_le_pow_right (by decide) (by omega)
          have hq0 : (x0.toNat + x1.toNat * 256 + x2.toNat * 65536 + x3.toNat * 16777216) / 2 ^ i = 0 :=
            Nat.div_eq_of_lt (by omega)
          simp [hq0]

private theorem aLeBytes4 (r0 r1 r2 r3 : UInt8) :
    aLeBytes 4 (r0.toNat + r1.toNat * 256 + r2.toNat * 65536 + r3.toNat * 16777216) = [r0, r1, r2, r3] := by
  have hr0 := r0.toNat_lt; have hr1 := r1.toNat_lt; have hr2 := r2.toNat_lt; have hr3 := r3.toNat_lt
  let w := r0.toNat + r1.toNat * 256 + r2.toNat * 65536 + r3.toNat * 16777216
  have he0 : w % 256 = r0.toNat := by omega
  have he1 : w / 256 % 256 = r1.toNat := by omega
  have he2 : w / 256 / 256 % 256 = r2.toNat := by omega
  have he3 : w / 256 / 256 / 256 % 256 = r3.toNat := by omega
  change [UInt8.ofNat (w % 256), UInt8.ofNat (w / 256 % 256),
          UInt8.ofNat (w / 256 / 256 % 256), UInt8.ofNat (w / 256 / 256 / 256 % 256)] = [r0, r1, r2, r3]
  rw [he0, he1, he2, he3, UInt8.ofNat_toNat, UInt8.ofNat_toNat, UInt8.ofNat_toNat, UInt8.ofNat_toNat]

private theorem pack_xor_u32 (a0 a1 a2 a3 c0 c1 c2 c3 : UInt8) :
    aBytesU32 (aFxXor
      (AVal.int (Int.ofNat (a0.toNat + a1.toNat * 256 + a2.toNat * 65536 + a3.toNat * 16777216)))
      (AVal.int ((c3.toNat : Int) * 2 ^ 24 + (c2.toNat : Int) * 2 ^ 16 +
                 ((c1.toNat : Int) * 2 ^ 8 + (c0.toNat : Int))))) =
    AVal.str [a0 ^^^ c0, a1 ^^^ c1, a2 ^^^ c2, a3 ^^^ c3] := by
  have ha0 := a0.toNat_lt; have ha1 := a1.toNat_lt; have ha2 := a2.toNat_lt; have ha3 := a3.toNat_lt
  have hc0 := c0.toNat_lt; have hc1 := c1.toNat_lt; have hc2 := c2.toNat_lt; have hc3 := c3.toNat_lt
  let wa : Nat := a0.toNat + a1.toNat * 256 + a2.toNat * 65536 + a3.toNat * 16777216
  let wc : Nat := c0.toNat + c1.toNat * 256 + c2.toNat * 65536 + c3.toNat * 16777216
  have hwc_eq : ((c3.toNat : Int) * 2 ^ 24 + (c2.toNat : Int) * 2 ^ 16 +
      ((c1.toNat : Int) * 2 ^ 8 + (c0.toNat : Int))) = Int.ofNat wc := by
    simp only [wc, Int.ofNat_eq_natCast, Int.natCast_add, Int.natCast_mul]; omega
  rw [hwc_eq]
  have hfa : aIsFix (Int.ofNat wa) = true := by simp only [aIsFix, aFxHalf, decide_eq_true_eq, Int.ofNat_eq_natCast]; omega
  have hfc : aIsFix (Int.ofNat wc) = true := by simp only [aIsFix, aFxHalf, decide_eq_true_eq, Int.ofNat_eq_natCast]; omega
  have hxor_nat : wa ^^^ wc = (a0 ^^^ c0).toNat + (a1 ^^^ c1).toNat * 256 +
      (a2 ^^^ c2).toNat * 65536 + (a3 ^^^ c3).toNat * 16777216 := by
    apply Nat.eq_of_testBit_eq; intro i
    rw [Nat.testBit_xor, byte4_testBit a0 a1 a2 a3 i, byte4_testBit c0 c1 c2 c3 i,
      byte4_testBit (a0 ^^^ c0) (a1 ^^^ c1) (a2 ^^^ c2) (a3 ^^^ c3) i]
    by_cases h8 : i < 8
    · simp [h8, UInt8.toNat_xor, Nat.testBit_xor]
    · by_cases h16 : i < 16
      · simp [h8, h16, UInt8.toNat_xor, Nat.testBit_xor]
      · by_cases h24 : i < 24
        · simp [h8, h16, h24, UInt8.toNat_xor, Nat.testBit_xor]
        · by_cases h32 : i < 32
          · simp [h8, h16, h24, h32, UInt8.toNat_xor, Nat.testBit_xor]
          · simp [h8, h16, h24, h32]
  have hfxor : aFxXorInt (Int.ofNat wa) (Int.ofNat wc) = Int.ofNat (wa ^^^ wc) := by
    change aFxWrap (Int.ofNat (((Int.ofNat wa) % 2305843009213693952).toNat ^^^
                               ((Int.ofNat wc) % 2305843009213693952).toNat)) = Int.ofNat (wa ^^^ wc)
    have hma : (Int.ofNat wa) % 2305843009213693952 = Int.ofNat wa := by
      rw [Int.ofNat_eq_natCast]; exact Int.emod_eq_of_lt (by omega) (by omega)
    have hmc : (Int.ofNat wc) % 2305843009213693952 = Int.ofNat wc := by
      rw [Int.ofNat_eq_natCast]; exact Int.emod_eq_of_lt (by omega) (by omega)
    rw [hma, hmc]
    simp only [Int.ofNat_eq_natCast, Int.toNat_natCast]
    have hlt : wa ^^^ wc < 2 ^ 32 := Nat.xor_lt_two_pow (by omega) (by omega)
    exact wrap_eq (n := ((wa ^^^ wc : Nat) : Int)) (fix_of_bounds (by omega) (by omega))
  let w := (a0 ^^^ c0).toNat + (a1 ^^^ c1).toNat * 256 + (a2 ^^^ c2).toNat * 65536 + (a3 ^^^ c3).toNat * 16777216
  have hr0 := (a0 ^^^ c0).toNat_lt; have hr1 := (a1 ^^^ c1).toNat_lt
  have hr2 := (a2 ^^^ c2).toNat_lt; have hr3 := (a3 ^^^ c3).toNat_lt
  have h232 : ((2 : Int) ^ (8 * 4)) = 4294967296 := by decide
  have hwm : (Int.ofNat w) % 4294967296 = Int.ofNat w := by
    rw [Int.ofNat_eq_natCast]; exact Int.emod_eq_of_lt (by omega) (by omega)
  have hwt : (Int.ofNat w).toNat = w := by rw [Int.ofNat_eq_natCast, Int.toNat_natCast]
  have hl4 : aLowBytes 4 (Int.ofNat w) = [a0 ^^^ c0, a1 ^^^ c1, a2 ^^^ c2, a3 ^^^ c3] := by
    unfold aLowBytes; rw [h232, hwm, hwt]; exact aLeBytes4 (a0 ^^^ c0) (a1 ^^^ c1) (a2 ^^^ c2) (a3 ^^^ c3)
  rw [show aFxXor (AVal.int (Int.ofNat wa)) (AVal.int (Int.ofNat wc)) = AVal.int (Int.ofNat w) by
    simp only [aFxXor, hfa, hfc, Bool.and_self, ite_true, hfxor, hxor_nat]; rfl]
  exact congrArg AVal.str hl4

private theorem div_2p32_splits (x : Int) :
    x / 2 ^ 32 / 2 ^ 24 = x / 2 ^ 56 ∧
    x / 2 ^ 32 / 2 ^ 16 = x / 2 ^ 48 ∧
    x / 2 ^ 32 / 2 ^ 8 = x / 2 ^ 40 := by omega

private theorem pn_nonce_bytes (b0 b1 b2 b3 b4 b5 b6 b7 b8 b9 b10 b11 : UInt8)
    (pn : Int) (hpn0 : 0 ≤ pn) (hpn1 : pn < 2 ^ 60) :
    ∃ r4 r5 r6 r7 r8 r9 r10 r11 : UInt8,
      pn_nonce (AVal.str [b0, b1, b2, b3, b4, b5, b6, b7, b8, b9, b10, b11]) (AVal.int pn) =
        AVal.str [b0, b1, b2, b3, r4, r5, r6, r7, r8, r9, r10, r11] ∧
      r4 = b4 ^^^ UInt8.ofNat ((pn / 2 ^ 56) % 256).toNat ∧
      r5 = b5 ^^^ UInt8.ofNat ((pn / 2 ^ 48) % 256).toNat ∧
      r6 = b6 ^^^ UInt8.ofNat ((pn / 2 ^ 40) % 256).toNat ∧
      r7 = b7 ^^^ UInt8.ofNat ((pn / 2 ^ 32) % 256).toNat ∧
      r8 = b8 ^^^ UInt8.ofNat ((pn / 2 ^ 24) % 256).toNat ∧
      r9 = b9 ^^^ UInt8.ofNat ((pn / 2 ^ 16) % 256).toNat ∧
      r10 = b10 ^^^ UInt8.ofNat ((pn / 2 ^ 8) % 256).toNat ∧
      r11 = b11 ^^^ UInt8.ofNat (pn % 256).toNat := by
  have hfpn : aIsFix pn = true := by simp only [aIsFix, aFxHalf, decide_eq_true_eq]; omega
  have hsh32 : aFxShr (AVal.int pn) (AVal.int 32) = AVal.int (pn / 2 ^ 32) := by
    have hsh : aFxShrInt pn 32 = pn / 2 ^ 32 := by
      change aFxWrap (Int.fdiv (aFxWrap pn) (2 ^ (aFxWrap 32 % 64).toNat)) = pn / 2 ^ 32
      have hw : aFxWrap pn = pn := wrap_eq ⟨by unfold aFxHalf; omega, by unfold aFxHalf; omega⟩
      rw [hw, show (aFxWrap 32 % 64).toNat = 32 by rfl, Int.fdiv_eq_ediv_of_nonneg _ (by decide)]
      exact wrap_eq ⟨by unfold aFxHalf; omega, by unfold aFxHalf; omega⟩
    simp only [aFxShr, hfpn, show aIsFix 32 = true by rfl, Bool.and_self, ite_true, hsh]
  let c4 := UInt8.ofNat ((pn / 2 ^ 56) % 256).toNat
  let c5 := UInt8.ofNat ((pn / 2 ^ 48) % 256).toNat
  let c6 := UInt8.ofNat ((pn / 2 ^ 40) % 256).toNat
  let c7 := UInt8.ofNat ((pn / 2 ^ 32) % 256).toNat
  let c8 := UInt8.ofNat ((pn / 2 ^ 24) % 256).toNat
  let c9 := UInt8.ofNat ((pn / 2 ^ 16) % 256).toNat
  let c10 := UInt8.ofNat ((pn / 2 ^ 8) % 256).toNat
  let c11 := UInt8.ofNat (pn % 256).toNat
  refine ⟨b4 ^^^ c4, b5 ^^^ c5, b6 ^^^ c6, b7 ^^^ c7, b8 ^^^ c8, b9 ^^^ c9, b10 ^^^ c10, b11 ^^^ c11,
    ?_, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩
  have hsub04 : aSubstring (AVal.str [b0, b1, b2, b3, b4, b5, b6, b7, b8, b9, b10, b11]) (AVal.int 0) (AVal.int 4) =
      AVal.str [b0, b1, b2, b3] := by rfl
  have hu32_4 : aBytesU32At (AVal.str [b0, b1, b2, b3, b4, b5, b6, b7, b8, b9, b10, b11]) (AVal.int 4) =
      AVal.int (Int.ofNat (b4.toNat + b5.toNat * 256 + b6.toNat * 65536 + b7.toNat * 16777216)) := by
    simp only [aBytesU32At, aBytesLoad, show aIsFix 4 = true by rfl, Bool.not_true, Bool.false_eq_true, ite_false,
      List.length_cons, List.length_nil, show ((4 : Int) < 0 ∨ (12 : Nat) < (4 : Int).toNat + 4) = False by decide,
      show (4 : Int).toNat = 4 by rfl, List.drop_succ_cons, List.drop_zero, List.take_succ_cons, List.take_zero, aLeNat]
    apply congrArg AVal.int; apply congrArg Int.ofNat; omega
  have hu32_8 : aBytesU32At (AVal.str [b0, b1, b2, b3, b4, b5, b6, b7, b8, b9, b10, b11]) (AVal.int 8) =
      AVal.int (Int.ofNat (b8.toNat + b9.toNat * 256 + b10.toNat * 65536 + b11.toNat * 16777216)) := by
    simp only [aBytesU32At, aBytesLoad, show aIsFix 8 = true by rfl, Bool.not_true, Bool.false_eq_true, ite_false,
      List.length_cons, List.length_nil, show ((8 : Int) < 0 ∨ (12 : Nat) < (8 : Int).toNat + 4) = False by decide,
      show (8 : Int).toNat = 8 by rfl, List.drop_succ_cons, List.drop_zero, List.take_succ_cons, List.take_zero, aLeNat]
    apply congrArg AVal.int; apply congrArg Int.ofNat; omega
  have hsw1 := swap32_nat (pn / 2 ^ 32) (by omega) (by omega)
  have hsw2 := swap32_nat pn hpn0 hpn1
  obtain ⟨hd56, hd48, hd40⟩ := div_2p32_splits pn
  have hc4_e : (c4.toNat : Int) = (pn / 2 ^ 32 / 2 ^ 24) % 256 := by
    rw [hd56]; dsimp only [c4]; rw [u8_toNat_ofNat _ (by omega)]; omega
  have hc5_e : (c5.toNat : Int) = (pn / 2 ^ 32 / 2 ^ 16) % 256 := by
    rw [hd48]; dsimp only [c5]; rw [u8_toNat_ofNat _ (by omega)]; omega
  have hc6_e : (c6.toNat : Int) = (pn / 2 ^ 32 / 2 ^ 8) % 256 := by
    rw [hd40]; dsimp only [c6]; rw [u8_toNat_ofNat _ (by omega)]; omega
  have hc7_e : (c7.toNat : Int) = (pn / 2 ^ 32) % 256 := by
    dsimp only [c7]; rw [u8_toNat_ofNat _ (by omega)]; omega
  have hc8_e : (c8.toNat : Int) = (pn / 2 ^ 24) % 256 := by
    dsimp only [c8]; rw [u8_toNat_ofNat _ (by omega)]; omega
  have hc9_e : (c9.toNat : Int) = (pn / 2 ^ 16) % 256 := by
    dsimp only [c9]; rw [u8_toNat_ofNat _ (by omega)]; omega
  have hc10_e : (c10.toNat : Int) = (pn / 2 ^ 8) % 256 := by
    dsimp only [c10]; rw [u8_toNat_ofNat _ (by omega)]; omega
  have hc11_e : (c11.toNat : Int) = pn % 256 := by
    dsimp only [c11]; rw [u8_toNat_ofNat _ (by omega)]; omega
  have hlen12 : aNot (aFxEq (aLen (AVal.str [b0, b1, b2, b3, b4, b5, b6, b7, b8, b9, b10, b11])) (AVal.int 12)) = AVal.nil := by
    have h12f : aIsFix (Int.ofNat 12) = true := by simp only [aIsFix, aFxHalf, decide_eq_true_eq, Int.ofNat_eq_natCast]; omega
    have h12f' : aIsFix 12 = true := by simp only [aIsFix, aFxHalf, decide_eq_true_eq]; omega
    simp only [aLen, List.length_cons, List.length_nil, Nat.reduceAdd, aFxEq, h12f, h12f', Bool.and_self, ite_true,
      Int.ofNat_eq_natCast, show ((12 : Nat) : Int) = 12 by rfl, decide_true, aBool, aNot, aTruth, aTrue,
      Bool.not_true, Bool.false_eq_true, ite_false]
  have hlt0 : aFxLt (AVal.int pn) (AVal.int 0) = AVal.nil := by
    have h0f : aIsFix 0 = true := by simp only [aIsFix, aFxHalf, decide_eq_true_eq]; omega
    simp only [aFxLt, hfpn, h0f, Bool.and_self, ite_true,
      show ¬ (pn < 0) by omega, decide_false, aBool, Bool.false_eq_true, ite_false]
  simp only [pn_nonce, aGuardTy, aIsStr, ite_true, aGuard, in61_true hfpn,
    hlen12, hlt0, aTruth, Bool.false_eq_true, ite_false,
    hsub04, hu32_4, hu32_8, hsh32, hsw1, hsw2]
  rw [← hc7_e, ← hc6_e, ← hc5_e, ← hc4_e, ← hc11_e, ← hc10_e, ← hc9_e, ← hc8_e,
      pack_xor_u32 b4 b5 b6 b7 c4 c5 c6 c7, pack_xor_u32 b8 b9 b10 b11 c8 c9 c10 c11]
  simp only [aStrAppend, List.cons_append, List.nil_append, aGuardTy, aIsStr, ite_true]

private theorem list12_elim (iv : List UInt8) (hiv : iv.length = 12) :
    ∃ b0 b1 b2 b3 b4 b5 b6 b7 b8 b9 b10 b11, iv = [b0, b1, b2, b3, b4, b5, b6, b7, b8, b9, b10, b11] := by
  rcases iv with _ | ⟨b0, _ | ⟨b1, _ | ⟨b2, _ | ⟨b3, _ | ⟨b4, _ | ⟨b5, _ | ⟨b6, _ | ⟨b7, _ | ⟨b8, _ | ⟨b9, _ | ⟨b10, _ | ⟨b11, _ | _⟩⟩⟩⟩⟩⟩⟩⟩⟩⟩⟩⟩
  all_goals first | (exact ⟨b0, b1, b2, b3, b4, b5, b6, b7, b8, b9, b10, b11, rfl⟩) | (simp at hiv)

/-- QUIC RFC 9001 Section 5.3 nonce construction preserves the 12-byte length and leaves the 4-byte IV prefix untouched. -/
theorem quic_pn_nonce_len_and_prefix (iv : List UInt8) (hiv : iv.length = 12)
    (pn : Int) (hpn0 : 0 ≤ pn) (hpn1 : pn < 2 ^ 60) :
    ∃ out : List UInt8,
      pn_nonce (AVal.str iv) (AVal.int pn) = AVal.str out ∧
      out.length = 12 ∧ out.take 4 = iv.take 4 := by
  obtain ⟨b0, b1, b2, b3, b4, b5, b6, b7, b8, b9, b10, b11, rfl⟩ := list12_elim iv hiv
  obtain ⟨r4, r5, r6, r7, r8, r9, r10, r11, heq, _⟩ := pn_nonce_bytes b0 b1 b2 b3 b4 b5 b6 b7 b8 b9 b10 b11 pn hpn0 hpn1
  exact ⟨[b0, b1, b2, b3, r4, r5, r6, r7, r8, r9, r10, r11], heq, rfl, rfl⟩

/-- QUIC nonce construction with packet number 0 returns the original 12-byte IV unchanged. -/
theorem quic_pn_nonce_zero (iv : List UInt8) (hiv : iv.length = 12) :
    pn_nonce (AVal.str iv) (AVal.int 0) = AVal.str iv := by
  obtain ⟨b0, b1, b2, b3, b4, b5, b6, b7, b8, b9, b10, b11, rfl⟩ := list12_elim iv hiv
  obtain ⟨r4, r5, r6, r7, r8, r9, r10, r11, heq, h4, h5, h6, h7, h8, h9, h10, h11⟩ :=
    pn_nonce_bytes b0 b1 b2 b3 b4 b5 b6 b7 b8 b9 b10 b11 0 (by decide) (by decide)
  rw [heq, h4, h5, h6, h7, h8, h9, h10, h11]
  simp

/-- QUIC nonce construction is an involution: XORing the same packet number twice recovers the exact 12-byte IV. -/
theorem quic_pn_nonce_involution (iv : List UInt8) (hiv : iv.length = 12)
    (pn : Int) (hpn0 : 0 ≤ pn) (hpn1 : pn < 2 ^ 60) :
    pn_nonce (pn_nonce (AVal.str iv) (AVal.int pn)) (AVal.int pn) = AVal.str iv := by
  obtain ⟨b0, b1, b2, b3, b4, b5, b6, b7, b8, b9, b10, b11, rfl⟩ := list12_elim iv hiv
  obtain ⟨r4, r5, r6, r7, r8, r9, r10, r11, heq1, h4, h5, h6, h7, h8, h9, h10, h11⟩ :=
    pn_nonce_bytes b0 b1 b2 b3 b4 b5 b6 b7 b8 b9 b10 b11 pn hpn0 hpn1
  rw [heq1]
  obtain ⟨s4, s5, s6, s7, s8, s9, s10, s11, heq2, g4, g5, g6, g7, g8, g9, g10, g11⟩ :=
    pn_nonce_bytes b0 b1 b2 b3 r4 r5 r6 r7 r8 r9 r10 r11 pn hpn0 hpn1
  rw [heq2, g4, g5, g6, g7, g8, g9, g10, g11, h4, h5, h6, h7, h8, h9, h10, h11]
  have hcancel : ∀ a c : UInt8, (a ^^^ c) ^^^ c = a := by
    intro a c; apply UInt8.eq_of_toBitVec_eq; simp [BitVec.xor_assoc]
  simp only [hcancel]

private theorem int_eq_of_4bytes (a b : Int)
    (ha : 0 ≤ a ∧ a < 4294967296) (hb : 0 ≤ b ∧ b < 4294967296)
    (h0 : a % 256 = b % 256) (h1 : (a / 256) % 256 = (b / 256) % 256)
    (h2 : (a / 65536) % 256 = (b / 65536) % 256)
    (h3 : (a / 16777216) % 256 = (b / 16777216) % 256) : a = b := by omega

private theorem mod_2p32_bytes (x : Int) :
    x % 4294967296 % 256 = x % 256 ∧
    x % 4294967296 / 256 % 256 = x / 2 ^ 8 % 256 ∧
    x % 4294967296 / 65536 % 256 = x / 2 ^ 16 % 256 ∧
    x % 4294967296 / 16777216 % 256 = x / 2 ^ 24 % 256 := by omega

private theorem div_2p32_range (x : Int) (h0 : 0 ≤ x) (h1 : x < 2 ^ 60) :
    0 ≤ x / 2 ^ 32 ∧ x / 2 ^ 32 < 4294967296 := by omega

private theorem int_eq_of_div_mod_2p32 (x y : Int)
    (h1 : x / 2 ^ 32 = y / 2 ^ 32) (h2 : x % 4294967296 = y % 4294967296) : x = y := by omega

/-- QUIC nonce construction is injective in the packet number: distinct packet numbers never produce colliding AEAD nonces. -/
theorem quic_pn_nonce_injective (iv : List UInt8) (hiv : iv.length = 12)
    (pn1 pn2 : Int) (h1 : 0 ≤ pn1 ∧ pn1 < 2 ^ 60) (h2 : 0 ≤ pn2 ∧ pn2 < 2 ^ 60)
    (heq : pn_nonce (AVal.str iv) (AVal.int pn1) = pn_nonce (AVal.str iv) (AVal.int pn2)) :
    pn1 = pn2 := by
  obtain ⟨b0, b1, b2, b3, b4, b5, b6, b7, b8, b9, b10, b11, rfl⟩ := list12_elim iv hiv
  obtain ⟨r4, r5, r6, r7, r8, r9, r10, r11, he1, h4, h5, h6, h7, h8, h9, h10, h11⟩ :=
    pn_nonce_bytes b0 b1 b2 b3 b4 b5 b6 b7 b8 b9 b10 b11 pn1 h1.1 h1.2
  obtain ⟨s4, s5, s6, s7, s8, s9, s10, s11, he2, g4, g5, g6, g7, g8, g9, g10, g11⟩ :=
    pn_nonce_bytes b0 b1 b2 b3 b4 b5 b6 b7 b8 b9 b10 b11 pn2 h2.1 h2.2
  rw [he1, he2] at heq
  injection heq with hlist
  have hxor_inj : ∀ b x y : UInt8, b ^^^ x = b ^^^ y → x = y := by
    intro b x y h
    have := congrArg (fun z => b ^^^ z) h
    have hc : ∀ a c : UInt8, a ^^^ (a ^^^ c) = c := by
      intro a c; apply UInt8.eq_of_toBitVec_eq; simp [← BitVec.xor_assoc]
    simpa [hc] using this
  have hbe : ∀ x y : Int, 0 ≤ x → x < 256 → 0 ≤ y → y < 256 →
      UInt8.ofNat x.toNat = UInt8.ofNat y.toNat → x = y := by
    intro x y hx0 hx1 hy0 hy1 h
    have := congrArg UInt8.toNat h
    rw [u8_toNat_ofNat _ (by omega), u8_toNat_ofNat _ (by omega)] at this
    omega
  simp only [List.cons.injEq] at hlist
  obtain ⟨_, _, _, _, e4, e5, e6, e7, e8, e9, e10, e11, _⟩ := hlist
  have q4 := hbe _ _ (Int.emod_nonneg _ (by decide)) (Int.emod_lt_of_pos _ (by decide))
    (Int.emod_nonneg _ (by decide)) (Int.emod_lt_of_pos _ (by decide)) (hxor_inj b4 _ _ (h4 ▸ g4 ▸ e4))
  have q5 := hbe _ _ (Int.emod_nonneg _ (by decide)) (Int.emod_lt_of_pos _ (by decide))
    (Int.emod_nonneg _ (by decide)) (Int.emod_lt_of_pos _ (by decide)) (hxor_inj b5 _ _ (h5 ▸ g5 ▸ e5))
  have q6 := hbe _ _ (Int.emod_nonneg _ (by decide)) (Int.emod_lt_of_pos _ (by decide))
    (Int.emod_nonneg _ (by decide)) (Int.emod_lt_of_pos _ (by decide)) (hxor_inj b6 _ _ (h6 ▸ g6 ▸ e6))
  have q7 := hbe _ _ (Int.emod_nonneg _ (by decide)) (Int.emod_lt_of_pos _ (by decide))
    (Int.emod_nonneg _ (by decide)) (Int.emod_lt_of_pos _ (by decide)) (hxor_inj b7 _ _ (h7 ▸ g7 ▸ e7))
  have q8 := hbe _ _ (Int.emod_nonneg _ (by decide)) (Int.emod_lt_of_pos _ (by decide))
    (Int.emod_nonneg _ (by decide)) (Int.emod_lt_of_pos _ (by decide)) (hxor_inj b8 _ _ (h8 ▸ g8 ▸ e8))
  have q9 := hbe _ _ (Int.emod_nonneg _ (by decide)) (Int.emod_lt_of_pos _ (by decide))
    (Int.emod_nonneg _ (by decide)) (Int.emod_lt_of_pos _ (by decide)) (hxor_inj b9 _ _ (h9 ▸ g9 ▸ e9))
  have q10 := hbe _ _ (Int.emod_nonneg _ (by decide)) (Int.emod_lt_of_pos _ (by decide))
    (Int.emod_nonneg _ (by decide)) (Int.emod_lt_of_pos _ (by decide)) (hxor_inj b10 _ _ (h10 ▸ g10 ▸ e10))
  have q11 := hbe _ _ (Int.emod_nonneg _ (by decide)) (Int.emod_lt_of_pos _ (by decide))
    (Int.emod_nonneg _ (by decide)) (Int.emod_lt_of_pos _ (by decide)) (hxor_inj b11 _ _ (h11 ▸ g11 ▸ e11))
  have hhi_eq : pn1 / 2 ^ 32 = pn2 / 2 ^ 32 := by
    obtain ⟨d4, d5, d6⟩ := div_2p32_splits pn1
    obtain ⟨d4', d5', d6'⟩ := div_2p32_splits pn2
    rw [← d4, ← d4'] at q4; rw [← d5, ← d5'] at q5; rw [← d6, ← d6'] at q6
    exact int_eq_of_4bytes (pn1 / 2 ^ 32) (pn2 / 2 ^ 32)
      (div_2p32_range pn1 h1.1 h1.2) (div_2p32_range pn2 h2.1 h2.2) q7 q6 q5 q4
  have hlo_eq : pn1 % 4294967296 = pn2 % 4294967296 := by
    obtain ⟨m0, m1, m2, m3⟩ := mod_2p32_bytes pn1
    obtain ⟨m0', m1', m2', m3'⟩ := mod_2p32_bytes pn2
    exact int_eq_of_4bytes (pn1 % 4294967296) (pn2 % 4294967296)
      ⟨Int.emod_nonneg _ (by decide), Int.emod_lt_of_pos _ (by decide)⟩
      ⟨Int.emod_nonneg _ (by decide), Int.emod_lt_of_pos _ (by decide)⟩
      (by rw [m0, m0']; exact q11) (by rw [m1, m1']; exact q10)
      (by rw [m2, m2']; exact q9) (by rw [m3, m3']; exact q8)
  exact int_eq_of_div_mod_2p32 pn1 pn2 hhi_eq hlo_eq

#print axioms tls_hash_width_48_iff
#print axioms tls_quic_raw_key_width
#print axioms quic_secret_width_edges
#print axioms tls_aes256_tag_guard
#print axioms tls_receive_budget_edges
#print axioms tls_sequence_count_saturates
#print axioms quic_reserved_checks_agree
#print axioms quic_close_prefers_established_1rtt
#print axioms quic_replay_below_floor
#print axioms quic_replay_window_iff
#print axioms quic_nonce_crosses_word_boundary

#print axioms quic_failure_changes_only_failure_count
#print axioms quic_transmit_changes_only_transmit_count
#print axioms tls_record_epoch_reset_and_carry
#print axioms tls_key_width_16_iff
#print axioms tls_key_cipher_classification
#print axioms quic_suite_for_key_classification
#print axioms tls_record_limit_spec
#print axioms quic_aead_limits_spec
#print axioms tls_hs_type_ok_spec
#print axioms tls_seq_ok_iff
#print axioms tls_seq_next_no_carry
#print axioms tls_seq_next_carry
#print axioms tls_seq_count_exact
#print axioms quic_ku_empty_invariants
#print axioms quic_ku_clear_prev_preserves
#print axioms quic_pref_classic_disables_pq
#print axioms quic_pref_pq_only_implies_offer_pq
#print axioms tls_u16_be_roundtrip
#print axioms quic_pn_nonce_len_and_prefix
#print axioms quic_pn_nonce_zero
#print axioms quic_pn_nonce_involution
#print axioms quic_pn_nonce_injective

end TlsQuicKeyScheduleExtractedProof
