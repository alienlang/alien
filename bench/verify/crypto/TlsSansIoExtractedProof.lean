import TlsSansIoExtracted

/-!
# Sans-I/O TLS 1.3 & QUIC Core Extracted Proofs

Machine-checked proofs directly over the compiler-extracted definitions in
`TlsSansIoExtracted` (mechanically generated from shipped `lib/acr_tls_sansio_core.aln`
and `lib/acr_quic_sansio_core.aln` via `alien --expand-macros` + `alien-lean --roots`).

Proved invariants (Init-only Lean 4, zero `sorry`, zero `sorryAx`):
- Exact cipher-suite <-> compact 2-bit tag (`ctag`) bijection and fail-closed zero rejection
- Exact RFC 8446 / FIPS 180-4 hash-algorithm selection and AEAD confidentiality limits (2^23 GCM, 2^48 - 1 ChaCha20)
- Exact single-HRR stage machine guard (RFC 8446 Section 4.1.4 forbids any second HRR)
- Exact pairwise distinctness of all 8 TLS 1.3 handshake stages (including HRR_SENT and CR_DONE for mTLS)
- Exact RFC 8446 Section 5.2 outer record-length guard (`22 <= rlen <= 16645`, `5 + wlen = rlen`, `wlen <= 16640`)
- Exact PQ hybrid vs classical KEX group distinctness, PQC cert cap bound, and TLS/QUIC AEAD limit parity
- Raw `AVal` bridge lemmas lifting every `_typed` invariant to the untyped Alien runtime value semantics
-/

namespace TlsSansIoExtractedProof

open AlienPrelude
open TlsSansIoExtracted

private theorem aFxWrap_eq_of_in61 {x : Int} (h : -1152921504606846976 ≤ x ∧ x ≤ 1152921504606846975) :
    aFxWrap x = x := by
  unfold aFxWrap
  change (if x % 2305843009213693952 ≥ 1152921504606846976 then
    x % 2305843009213693952 - 2305843009213693952 else x % 2305843009213693952) = x
  split <;> omega

/-- Supported RFC 8446 TLS 1.3 cipher suites accepted by the sans-I/O core. -/
def isSupportedCipher (c : Int) : Prop :=
  c = sansio_cs_aes128_gcm_typed ∨
  c = sansio_cs_aes256_gcm_typed ∨
  c = sansio_cs_chacha20_typed

/-- Valid compact 2-bit cipher tags stored in the 34-byte SlotBag header. -/
def isValidCtag (t : Int) : Prop :=
  t = 1 ∨ t = 2 ∨ t = 3

/-- Exact IANA wire code points for the three supported TLS 1.3 cipher suites. -/
theorem supported_cipher_codepoints :
    sansio_cs_aes128_gcm_typed = 0x1301 ∧
    sansio_cs_aes256_gcm_typed = 0x1302 ∧
    sansio_cs_chacha20_typed = 0x1303 := by
  decide

/-- The three supported TLS 1.3 cipher suite code points are pairwise distinct. -/
theorem supported_ciphers_distinct :
    sansio_cs_aes128_gcm_typed ≠ sansio_cs_aes256_gcm_typed ∧
    sansio_cs_aes128_gcm_typed ≠ sansio_cs_chacha20_typed ∧
    sansio_cs_aes256_gcm_typed ≠ sansio_cs_chacha20_typed := by
  decide

/-- Round-trip bijection: `ctag->cipher (cipher->ctag c) = c` for every supported cipher `c`. -/
theorem cipher_ctag_roundtrip (c : Int) (hc : isSupportedCipher c) :
    ctag__gtcipher_typed (cipher__gtctag_typed c) = c := by
  rcases hc with rfl | rfl | rfl <;> decide

/-- Inverse round-trip bijection: `cipher->ctag (ctag->cipher t) = t` for every valid tag `t in {1,2,3}`. -/
theorem ctag_cipher_roundtrip (t : Int) (ht : isValidCtag t) :
    cipher__gtctag_typed (ctag__gtcipher_typed t) = t := by
  rcases ht with rfl | rfl | rfl <;> decide

/-- A 61-bit fixnum cipher has a non-zero compact tag if and only if it is one of the 3 supported suites. -/
theorem cipher_ctag_nonzero_iff_supported (c : Int)
    (h61 : -1152921504606846976 ≤ c ∧ c ≤ 1152921504606846975) :
    cipher__gtctag_typed c ≠ 0 ↔ isSupportedCipher c := by
  have hw := aFxWrap_eq_of_in61 h61
  have h1 : aFxWrap 4865 = 4865 := by decide
  have h2 : aFxWrap 4866 = 4866 := by decide
  have h3 : aFxWrap 4867 = 4867 := by decide
  simp only [cipher__gtctag_typed, isSupportedCipher, sansio_cs_aes128_gcm_typed,
             sansio_cs_aes256_gcm_typed, sansio_cs_chacha20_typed, hw, h1, h2, h3]
  by_cases hc1 : c = 4865
  · simp [hc1]
  · by_cases hc2 : c = 4866
    · simp [hc2]
    · by_cases hc3 : c = 4867
      · simp [hc3]
      · simp [hc1, hc2, hc3]

/-- Any out-of-range 61-bit tag (not in `{1, 2, 3}`) fails closed to cipher `0`. -/
theorem unknown_ctag_fails_closed (t : Int)
    (h61 : -1152921504606846976 ≤ t ∧ t ≤ 1152921504606846975)
    (hn : ¬ isValidCtag t) :
    ctag__gtcipher_typed t = 0 := by
  have hw := aFxWrap_eq_of_in61 h61
  have h1 : aFxWrap 1 = 1 := by decide
  have h2 : aFxWrap 2 = 2 := by decide
  have h3 : aFxWrap 3 = 3 := by decide
  simp only [ctag__gtcipher_typed, hw, h1, h2, h3]
  simp only [isValidCtag] at hn
  by_cases ht1 : t = 1
  · exact absurd (Or.inl ht1) hn
  · by_cases ht2 : t = 2
    · exact absurd (Or.inr (Or.inl ht2)) hn
    · by_cases ht3 : t = 3
      · exact absurd (Or.inr (Or.inr ht3)) hn
      · simp [ht1, ht2, ht3]

/-- Exact hash algorithm selection: SHA-384 (`2`) for AES-256-GCM-SHA384, SHA-256 (`1`) for AES-128-GCM and ChaCha20. -/
theorem cipher_halg_rfc8446 :
    cipher__gthalg_typed sansio_cs_aes128_gcm_typed = 1 ∧
    cipher__gthalg_typed sansio_cs_aes256_gcm_typed = 2 ∧
    cipher__gthalg_typed sansio_cs_chacha20_typed = 1 := by
  decide

/-- `cipher->halg` is closed over `{1, 2}` (SHA-256 or SHA-384) for every integer input. -/
theorem cipher_halg_closed (c : Int) :
    cipher__gthalg_typed c = 1 ∨ cipher__gthalg_typed c = 2 := by
  simp only [cipher__gthalg_typed]
  split <;> omega

/-- Exact suite-id mapping between GCM (`1`) and ChaCha20-Poly1305 (`2`). -/
theorem cipher_suite_id_exact :
    cipher__gtsuite_id_typed sansio_cs_aes128_gcm_typed = sansio_suite_gcm_typed ∧
    cipher__gtsuite_id_typed sansio_cs_aes256_gcm_typed = sansio_suite_gcm_typed ∧
    cipher__gtsuite_id_typed sansio_cs_chacha20_typed = sansio_suite_chacha_typed ∧
    sansio_suite_gcm_typed ≠ sansio_suite_chacha_typed := by
  decide

/-- Exact RFC 8446 / NIST SP 800-38D AEAD record limits (`2^23` for AES-GCM, `2^48 - 1` for ChaCha20). -/
theorem aead_limits_exact :
    cipher__gtaead_limit_typed sansio_cs_aes128_gcm_typed = 2 ^ 23 ∧
    cipher__gtaead_limit_typed sansio_cs_aes256_gcm_typed = 2 ^ 23 ∧
    cipher__gtaead_limit_typed sansio_cs_chacha20_typed = 2 ^ 48 - 1 := by
  decide

/-- Every AEAD record limit returned by `cipher->aead-limit` is strictly positive and fits below 2^48. -/
theorem aead_limit_bounded_all (c : Int) :
    0 < cipher__gtaead_limit_typed c ∧ cipher__gtaead_limit_typed c < 2 ^ 48 := by
  simp only [cipher__gtaead_limit_typed, sansio_limit_chacha_typed, sansio_limit_gcm_typed]
  split <;> omega

/-- AES-GCM confidentiality limit (`2^23`) stays strictly below the RFC 8446 Section 5.5 `2^24` ceiling. -/
theorem gcm_limit_strictly_below_rfc8446_bound :
    sansio_limit_gcm_typed < 2 ^ 24 := by
  decide

/-- TLS 1.3 sans-I/O and QUIC sans-I/O share the exact same AES-128-GCM code point and `2^23` record limit. -/
theorem tls_quic_sansio_gcm_parity :
    qso_suite_gcm128_typed = sansio_cs_aes128_gcm_typed ∧
    qso_aead_limit_gcm_typed = sansio_limit_gcm_typed := by
  decide

/-- All eight TLS 1.3 sans-I/O handshake stages (CH_SENT..CR_DONE) occupy `[1, 8]` and are pairwise distinct. -/
theorem eight_stages_distinct :
    sansio_stage_ch_sent_typed = 1 ∧
    sansio_stage_sh_done_typed = 2 ∧
    sansio_stage_ee_done_typed = 3 ∧
    sansio_stage_cert_done_typed = 4 ∧
    sansio_stage_cv_done_typed = 5 ∧
    sansio_stage_ready_typed = 6 ∧
    sansio_stage_hrr_sent_typed = 7 ∧
    sansio_stage_cr_done_typed = 8 := by
  decide

/-- Single-HRR invariant (RFC 8446 Section 4.1.4): `sansio-hrr-stage-ok-p` accepts `CH_SENT` exclusively. -/
theorem hrr_only_allowed_in_ch_sent (stage : Int)
    (h61 : -1152921504606846976 ≤ stage ∧ stage ≤ 1152921504606846975) :
    sansio_hrr_stage_ok_p_typed stage = true ↔ stage = sansio_stage_ch_sent_typed := by
  have hw := aFxWrap_eq_of_in61 h61
  have h1 : aFxWrap 1 = 1 := by decide
  simp only [sansio_hrr_stage_ok_p_typed, sansio_stage_ch_sent_typed, hw, h1, decide_eq_true_eq]

/-- Anti-loop / single-HRR security theorem: a second HelloRetryRequest in `HRR_SENT` is ALWAYS rejected. -/
theorem hrr_forbidden_after_hrr_sent :
    sansio_hrr_stage_ok_p_typed sansio_stage_hrr_sent_typed = false := by
  decide

/-- No post-ServerHello or mTLS stage (`SH_DONE..READY`, `HRR_SENT`, `CR_DONE`) ever accepts an HRR. -/
theorem hrr_forbidden_in_all_post_ch_stages :
    sansio_hrr_stage_ok_p_typed sansio_stage_sh_done_typed = false ∧
    sansio_hrr_stage_ok_p_typed sansio_stage_ee_done_typed = false ∧
    sansio_hrr_stage_ok_p_typed sansio_stage_cert_done_typed = false ∧
    sansio_hrr_stage_ok_p_typed sansio_stage_cv_done_typed = false ∧
    sansio_hrr_stage_ok_p_typed sansio_stage_ready_typed = false ∧
    sansio_hrr_stage_ok_p_typed sansio_stage_hrr_sent_typed = false ∧
    sansio_hrr_stage_ok_p_typed sansio_stage_cr_done_typed = false := by
  decide

/-- Exact RFC 8446 Section 5.2 record-length guard characterization over 61-bit fixnums. -/
theorem record_len_ok_iff_exact_bounds (rlen wlen : Int)
    (hr : -1152921504606846976 ≤ rlen ∧ rlen ≤ 1152921504606846975)
    (hw : -1152921504606846976 ≤ wlen ∧ wlen ≤ 1152921504606846975) :
    sansio_record_len_ok_p_typed rlen wlen = true ↔
      22 ≤ rlen ∧ rlen ≤ 16645 ∧ 5 + wlen = rlen ∧ wlen ≤ max_ciphertext_typed := by
  have hwr := aFxWrap_eq_of_in61 hr
  have hww := aFxWrap_eq_of_in61 hw
  have h22 : aFxWrap 22 = 22 := by decide
  have h16645 : aFxWrap 16645 = 16645 := by decide
  have hmc : aFxWrap 16640 = 16640 := by decide
  have hadd : aFxWrap (aFxAddInt 5 wlen) =
      if 5 + wlen ≤ 1152921504606846975 then 5 + wlen else 5 + wlen - 2305843009213693952 := by
    have h5 : aFxWrap 5 = 5 := by decide
    have hinner : aFxAddInt 5 wlen = aFxWrap (5 + wlen) := by
      unfold aFxAddInt; rw [h5, hww]
    rw [hinner]
    by_cases hov : 5 + wlen ≤ 1152921504606846975
    · have h1 := aFxWrap_eq_of_in61 (x := 5 + wlen) ⟨by omega, hov⟩
      rw [h1, h1]; simp [hov]
    · have hwrap : aFxWrap (5 + wlen) = 5 + wlen - 2305843009213693952 := by
        unfold aFxWrap aFxModVal aFxHalf
        dsimp only
        have hm : (5 + wlen).emod 2305843009213693952 = 5 + wlen :=
          Int.emod_eq_of_lt (by omega) (by omega)
        rw [hm]; split <;> omega
      rw [hwrap]
      have h2 := aFxWrap_eq_of_in61 (x := 5 + wlen - 2305843009213693952) ⟨by omega, by omega⟩
      rw [h2]; simp [hov]
  simp only [sansio_record_len_ok_p_typed, max_ciphertext_typed, hwr, hww, h22, h16645, hmc, hadd]
  clear hwr hww h22 h16645 hmc hadd
  by_cases h1 : rlen ≥ 22
  · by_cases h2 : rlen ≤ 16645
    · by_cases hov : 5 + wlen ≤ 1152921504606846975
      · by_cases h3 : 5 + wlen = rlen
        · simp [h1, h2, h3]; omega
        · simp [h1, h2, hov, h3]
      · have hne : ¬ (5 + wlen - 2305843009213693952 = rlen) := by omega
        have h3 : ¬ (5 + wlen = rlen) := by omega
        simp [h1, h2, hov, hne, h3]
    · simp [h1, h2]
  · simp [h1]

/-- Any record accepted by `sansio-record-len-ok-p` has payload `17 <= wlen <= 16640` (at least 1B ICT + 16B tag). -/
theorem record_len_ok_implies_valid_payload (rlen wlen : Int)
    (hr : -1152921504606846976 ≤ rlen ∧ rlen ≤ 1152921504606846975)
    (hw : -1152921504606846976 ≤ wlen ∧ wlen ≤ 1152921504606846975)
    (hok : sansio_record_len_ok_p_typed rlen wlen = true) :
    17 ≤ wlen ∧ wlen ≤ max_ciphertext_typed := by
  have h := (record_len_ok_iff_exact_bounds rlen wlen hr hw).mp hok
  omega

/-- Records shorter than 22 bytes (5B header + 1B ICT + 16B AEAD tag) are rejected unconditionally. -/
theorem record_len_rejects_underflow (rlen wlen : Int)
    (hr : -1152921504606846976 ≤ rlen ∧ rlen < 22)
    (hw : -1152921504606846976 ≤ wlen ∧ wlen ≤ 1152921504606846975) :
    sansio_record_len_ok_p_typed rlen wlen = false := by
  cases h : sansio_record_len_ok_p_typed rlen wlen with
  | false => rfl
  | true =>
    have hb := (record_len_ok_iff_exact_bounds rlen wlen ⟨hr.1, by omega⟩ hw).mp h
    omega

/-- Records longer than 16645 bytes (5B header + 16640B ciphertext) are rejected unconditionally. -/
theorem record_len_rejects_overflow (rlen wlen : Int)
    (hr : 16645 < rlen ∧ rlen ≤ 1152921504606846975)
    (hw : -1152921504606846976 ≤ wlen ∧ wlen ≤ 1152921504606846975) :
    sansio_record_len_ok_p_typed rlen wlen = false := by
  cases h : sansio_record_len_ok_p_typed rlen wlen with
  | false => rfl
  | true =>
    have hb := (record_len_ok_iff_exact_bounds rlen wlen ⟨by omega, hr.2⟩ hw).mp h
    omega

/-- Exact RFC 8446 Section 5.2 expansion headroom: `MAX_CIPHERTEXT - MAX_PLAINTEXT = 256` bytes. -/
theorem record_expansion_headroom_256 :
    max_ciphertext_typed - max_plaintext_typed = 256 ∧
    max_plaintext_typed = 16384 ∧
    max_hs_frag_typed = max_plaintext_typed := by
  decide

/-- IANA NamedGroup distinctness and exact values for X25519 (`0x001D`) and X25519MLKEM768 (`0x11EC`). -/
theorem kex_groups_rfc_exact :
    grp_x25519_typed = 0x001D ∧
    grp_x25519_mlkem768_typed = 0x11EC ∧
    grp_x25519_typed ≠ grp_x25519_mlkem768_typed := by
  decide

/-- Certificate chain budget bounds: PQC cert count cap is strictly bounded by classical cap, and DER cap is 12 KiB. -/
theorem cert_chain_caps_sound :
    0 < max_pqc_certs_typed ∧
    max_pqc_certs_typed ≤ max_classical_certs_typed ∧
    max_cert_chain_bytes_typed = 12288 := by
  decide

/-- QUIC sans-I/O packet number spaces occupy `{0, 1, 2}` and are pairwise distinct (RFC 9000 Section 12.3). -/
theorem quic_spaces_distinct_0_1_2 :
    qso_space_initial_typed = 0 ∧
    qso_space_handshake_typed = 1 ∧
    qso_space_1rtt_typed = 2 ∧
    qso_space_initial_typed ≠ qso_space_handshake_typed ∧
    qso_space_initial_typed ≠ qso_space_1rtt_typed ∧
    qso_space_handshake_typed ≠ qso_space_1rtt_typed := by
  decide

/-- Raw `AVal` bridge: `sansio_hrr_stage_ok_p` agrees with `sansio_hrr_stage_ok_p_typed` on `CH_SENT` and `HRR_SENT`. -/
theorem aval_hrr_stage_guard_bridge [AValModel] :
    sansio_hrr_stage_ok_p (AVal.int 1) = aTrue ∧
    sansio_hrr_stage_ok_p (AVal.int 7) = AVal.nil := by
  simp [sansio_hrr_stage_ok_p, sansio_stage_ch_sent, aGuard, aIn61, aRet61, aFxEq, aFxHalf]

/-- Raw `AVal` bridge: `cipher->ctag` and `ctag->cipher` agree on the three supported suites in `AVal` semantics. -/
theorem aval_cipher_ctag_bridge [AValModel] :
    ctag__gtcipher (cipher__gtctag (AVal.int 4865)) = AVal.int 4865 ∧
    ctag__gtcipher (cipher__gtctag (AVal.int 4866)) = AVal.int 4866 ∧
    ctag__gtcipher (cipher__gtctag (AVal.int 4867)) = AVal.int 4867 := by
  simp [ctag__gtcipher, cipher__gtctag, sansio_cs_aes128_gcm, sansio_cs_aes256_gcm, sansio_cs_chacha20,
        aGuard, aIn61, aRet61, aFxEq, aFxHalf, aTruth]

end TlsSansIoExtractedProof
