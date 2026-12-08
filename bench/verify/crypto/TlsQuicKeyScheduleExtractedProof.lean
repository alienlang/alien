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

end TlsQuicKeyScheduleExtractedProof
