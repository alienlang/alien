/-
  TlsAndAsn1Proofs: Hand-modeled protocol and parser safety proofs for Alien's TLS 1.3 (RFC 8446),
  QUIC (RFC 9001), ASN.1 DER (X.690), and RSA PKCS#1 v1.5 / RSA-PSS (RFC 8017) stack.
  Init-only Lean 4.36.0 (no Mathlib, no Lake, zero sorry, zero axiom, zero opaque).

  Provenance: [Hand-Modeled Spec/Protocol] aligned with `lib/acr_tls.aln`, `lib/acr_grpc_tls.aln`,
  `lib/acr_quic.aln`, `lib/acr_quic_wire.aln`, `lib/acr_tls_crypto.aln`, `lib/exp/asn1.aln`, and
  `docs/ALIEN-CRYPTO-DESIGN.md` (Section 3.2 & Section 5).

  What is proved:
  1. TLS 1.3 State Machine, Nonce Uniqueness & AEAD Limits (RFC 8446):
     - Single-owner non-rollback transmit and receive connection state (`txSeq`, `txEpoch`,
       `pendingCt`, `rxSeq`, `rxEpoch`, `rbuf`, `handedOff`) covering normal sends, partial writes
       (`pendingCt` suffix resumption), `KeyUpdate` epoch transitions, `close_notify`, poisoning,
       and one-shot `tls-split` handoff.
     - Strict monotonic `(epoch, seq)` nonce uniqueness: no two distinct TLS records ever reuse
       `(key, iv ^^^ seq)` across sends, partial-write flushes, epoch rotations, or handoff;
       post-handoff reads and writes are unconditionally rejected.
     - RFC 8446 Section 5.5 per-suite AEAD record limits (`<= 2^23` records for AES-128-GCM,
       `<= 2^36` for ChaCha20-Poly1305) fail closed before overflow.
     - TLS 1.3 handshake state transition DAG: application data cannot be enabled before
       `Finished` is verified, transcript is bound, X25519 shared secret is non-zero, and peer
       trust policy is satisfied; missing trust store fails closed unless explicit insecure opt-in;
       RFC 6125 peer identity binding requires matching SAN (under CA) or matching pin.
  2. QUIC (RFC 9001) Datagram State Machine & Per-Suite Limits:
     - Separate packet spaces (`Initial`, `Handshake`, `App1RTT`) with monotonic packet numbers
       that never reset on `KeyPhase` update, fresh packet numbers on retransmission, and RFC 9001
       Section 6.6 per-suite confidentiality/integrity limits (`2^23` AES-GCM confidentiality,
       `2^52` AES-GCM integrity failures, `2^36` ChaCha20-Poly1305).
     - Strict `(space, keyPhase, pn)` and `(space, pn)` uniqueness, and explicit exclusion of
       Initial space from confidentiality and peer-authentication claims.
  3. ASN.1 DER Canonicality & RSA Padding Strictness:
     - DER length canonicality: short form `< 128`, long form `>= 128` with no leading zero byte,
       rejection of indefinite `0x80` and non-minimal encodings, round-trip, and uniqueness.
     - DER INTEGER minimal two's-complement canonicality: rejects empty, redundant `0x00`, and
       redundant `0xFF` prefixes; full injectivity (unique canonical byte encoding per `Int`).
     - RSA PKCS#1 v1.5 signature padding (`0x00 0x01 0xFF^>=8 0x00 DigestInfo`) unique parse
       (zero Bleichenbacher suffix or missing-zero ambiguity) and rejection of short padding.
     - RSA-PSS (`0xBC` trailer, unused top-bit rejection on `maskedDB` before unmasking, unique
       `0x00* 0x01 || salt` parse, exact 32-byte salt length, and encode/verify round-trip).
-/

namespace TlsAndAsn1Proofs

-- ============================================================================
-- Section 1: TLS 1.3 Nonce Uniqueness, Single-Owner State & AEAD Limits
-- ============================================================================

inductive TlsCipherSuite where
  | aes128GcmSha256
  | chacha20Poly1305Sha256
  deriving DecidableEq, Repr

/-- Per-suite AEAD record limit (RFC 8446 Section 5.5 conservative caps). -/
def tlsRecordLimit : TlsCipherSuite -> Nat
  | .aes128GcmSha256 => 2 ^ 23
  | .chacha20Poly1305Sha256 => 2 ^ 36

/-- Maximum 64-bit TLS record sequence number (`2^64 - 1`). -/
def TLS_SEQ_MAX : Nat := 2 ^ 64 - 1

theorem tlsRecordLimit_pos (c : TlsCipherSuite) : 0 < tlsRecordLimit c := by
  cases c <;> exact Nat.pow_pos (by decide)

theorem tlsRecordLimit_le_seqMax (c : TlsCipherSuite) : tlsRecordLimit c <= TLS_SEQ_MAX := by
  cases c with
  | aes128GcmSha256 =>
    have h1 : 2 ^ 23 < 2 ^ 64 := Nat.pow_lt_pow_right (by decide) (by decide)
    simp only [tlsRecordLimit, TLS_SEQ_MAX]; omega
  | chacha20Poly1305Sha256 =>
    have h1 : 2 ^ 36 < 2 ^ 64 := Nat.pow_lt_pow_right (by decide) (by decide)
    simp only [tlsRecordLimit, TLS_SEQ_MAX]; omega

/-- RFC 8446 Section 5.3 per-record nonce: `iv XOR seq`. -/
def tlsNonce (iv seq : Nat) : Nat := iv ^^^ seq

theorem tlsNonce_injective (iv s1 s2 : Nat) (h : tlsNonce iv s1 = tlsNonce iv s2) : s1 = s2 := by
  unfold tlsNonce at h
  have h1 : iv ^^^ (iv ^^^ s1) = iv ^^^ (iv ^^^ s2) := congrArg (fun x => iv ^^^ x) h
  rw [← Nat.xor_assoc, ← Nat.xor_assoc, Nat.xor_self, Nat.zero_xor, Nat.zero_xor] at h1
  exact h1

/-- Under HKDF key separation across epochs, distinct `(epoch, seq)` coordinates never reuse `(key, nonce)`. -/
theorem tls_key_nonce_unique
    (keyAt ivAt : Nat -> Nat)
    (hKeySep : forall e1 e2, e1 != e2 -> keyAt e1 != keyAt e2)
    (e1 s1 e2 s2 : Nat)
    (hEq : (keyAt e1, tlsNonce (ivAt e1) s1) = (keyAt e2, tlsNonce (ivAt e2) s2)) :
    (e1, s1) = (e2, s2) := by
  have hK : keyAt e1 = keyAt e2 := congrArg Prod.fst hEq
  have hN : tlsNonce (ivAt e1) s1 = tlsNonce (ivAt e2) s2 := congrArg Prod.snd hEq
  have he : e1 = e2 := by
    by_cases h : e1 = e2
    · exact h
    · have hne : (e1 != e2) = true := bne_iff_ne.mpr h
      have hkne := hKeySep e1 e2 hne
      have hkne' : keyAt e1 ≠ keyAt e2 := bne_iff_ne.mp hkne
      exact absurd hK hkne'
  subst he
  have hs : s1 = s2 := tlsNonce_injective (ivAt e1) s1 s2 hN
  subst hs
  rfl

/-- Strict lexicographic ordering on `(epoch, seq)` coordinates. -/
def pairLt (a b : Nat × Nat) : Prop :=
  a.1 < b.1 \/ (a.1 = b.1 /\ a.2 < b.2)

theorem pairLt_irrefl (a : Nat × Nat) : ¬ pairLt a a := by
  intro h
  rcases h with h1 | ⟨_, h2⟩ <;> omega

theorem pairLt_trans {a b c : Nat × Nat} (h1 : pairLt a b) (h2 : pairLt b c) : pairLt a c := by
  rcases h1 with ha | ⟨he1, ha⟩
  · rcases h2 with hb | ⟨he2, _⟩
    · exact Or.inl (Nat.lt_trans ha hb)
    · exact Or.inl (he2 ▸ ha)
  · rcases h2 with hb | ⟨he2, hb⟩
    · exact Or.inl (he1.symm ▸ hb)
    · exact Or.inr ⟨he1.trans he2, Nat.lt_trans ha hb⟩

theorem pairLt_ne {a b : Nat × Nat} (h : pairLt a b) : a ≠ b := by
  intro heq
  subst heq
  exact pairLt_irrefl a h

/-- Transmit lifecycle status for a single-owner TLS 1.3 connection. -/
inductive TlsTxStatus where
  | openReady
  | pendingFlush
  | closed
  | poisoned
  deriving DecidableEq, Repr

/-- Single-owner non-rollback TLS 1.3 transmit and receive connection state. -/
structure TlsConnState where
  cipher    : TlsCipherSuite
  txSeq     : Nat
  txEpoch   : Nat
  pendingCt : Option (Nat × Nat)  -- (totalLen, sentOffset)
  rxSeq     : Nat
  rxEpoch   : Nat
  rbuf      : List UInt8
  handedOff : Bool
  txStatus  : TlsTxStatus
  rxClosed  : Bool
  txHistory : List (Nat × Nat)    -- sealed (txEpoch, txSeq) pairs
  rxHistory : List (Nat × Nat)    -- accepted (rxEpoch, rxSeq) pairs

/-- Fresh post-handshake TLS 1.3 application-traffic connection state. -/
def tlsInit (c : TlsCipherSuite) : TlsConnState :=
  { cipher    := c
    txSeq     := 0
    txEpoch   := 0
    pendingCt := none
    rxSeq     := 0
    rxEpoch   := 0
    rbuf      := []
    handedOff := false
    txStatus  := .openReady
    rxClosed  := false
    txHistory := []
    rxHistory := [] }

/-- Core safety invariant for a TLS 1.3 connection state. -/
structure TlsConnInv (s : TlsConnState) : Prop where
  txBelow   : forall p, p ∈ s.txHistory -> pairLt p (s.txEpoch, s.txSeq)
  txNodup   : s.txHistory.Nodup
  txBounded : forall p, p ∈ s.txHistory -> p.2 < tlsRecordLimit s.cipher
  rxBelow   : forall p, p ∈ s.rxHistory -> pairLt p (s.rxEpoch, s.rxSeq)
  rxNodup   : s.rxHistory.Nodup
  rxBounded : forall p, p ∈ s.rxHistory -> p.2 < tlsRecordLimit s.cipher
  pendValid : forall total sent, s.pendingCt = some (total, sent) ->
                sent < total /\ s.txStatus = .pendingFlush

/-- Single-owner non-rollback TLS 1.3 state transitions. -/
inductive TlsStep : TlsConnState -> TlsConnState -> Prop where
  /-- Atomic seal + full socket write: spends `txSeq` and records `(txEpoch, txSeq)`. -/
  | txSealComplete (s : TlsConnState)
      (hNotHandoff : s.handedOff = false)
      (hReady : s.txStatus = .openReady)
      (hNoPend : s.pendingCt = none)
      (hLim : s.txSeq < tlsRecordLimit s.cipher) :
      TlsStep s { s with
        txSeq := s.txSeq + 1
        txHistory := (s.txEpoch, s.txSeq) :: s.txHistory }
  /-- Atomic seal + partial socket write: spends `txSeq` and installs `pendingCt` suffix. -/
  | txSealPartial (s : TlsConnState) (total sent : Nat)
      (hNotHandoff : s.handedOff = false)
      (hReady : s.txStatus = .openReady)
      (hNoPend : s.pendingCt = none)
      (hLim : s.txSeq < tlsRecordLimit s.cipher)
      (hPart : sent < total) :
      TlsStep s { s with
        txSeq := s.txSeq + 1
        pendingCt := some (total, sent)
        txStatus := .pendingFlush
        txHistory := (s.txEpoch, s.txSeq) :: s.txHistory }
  /-- Partial flush progress: advances offset on already-sealed `pendingCt` without resealing. -/
  | txFlushProgress (s : TlsConnState) (total sent sent' : Nat)
      (hNotHandoff : s.handedOff = false)
      (hPendStatus : s.txStatus = .pendingFlush)
      (hPend : s.pendingCt = some (total, sent))
      (hAdv : sent < sent')
      (hRem : sent' < total) :
      TlsStep s { s with pendingCt := some (total, sent') }
  /-- Complete flush of `pendingCt`: returns to `openReady` without spending a new sequence number. -/
  | txFlushComplete (s : TlsConnState) (total sent : Nat)
      (hNotHandoff : s.handedOff = false)
      (hPendStatus : s.txStatus = .pendingFlush)
      (hPend : s.pendingCt = some (total, sent)) :
      TlsStep s { s with pendingCt := none, txStatus := .openReady }
  /-- Transmit KeyUpdate: advances `txEpoch` and resets `txSeq` to 0 (requires no pending flush). -/
  | txKeyUpdate (s : TlsConnState)
      (hNotHandoff : s.handedOff = false)
      (hReady : s.txStatus = .openReady)
      (hNoPend : s.pendingCt = none) :
      TlsStep s { s with txEpoch := s.txEpoch + 1, txSeq := 0 }
  /-- Poison transmit side permanently on unknown offset, cancellation, or KeyUpdate failure. -/
  | txPoison (s : TlsConnState)
      (hNotHandoff : s.handedOff = false) :
      TlsStep s { s with pendingCt := none, txStatus := .poisoned }
  /-- Send close_notify: atomically seals final alert record and closes transmit side. -/
  | txCloseNotify (s : TlsConnState)
      (hNotHandoff : s.handedOff = false)
      (hReady : s.txStatus = .openReady)
      (hNoPend : s.pendingCt = none)
      (hLim : s.txSeq < tlsRecordLimit s.cipher) :
      TlsStep s { s with
        txSeq := s.txSeq + 1
        txStatus := .closed
        txHistory := (s.txEpoch, s.txSeq) :: s.txHistory }
  /-- Receive and authenticate one record: consumes `rxSeq` and updates `rbuf` without rollback. -/
  | rxAcceptRecord (s : TlsConnState) (rbuf' : List UInt8)
      (hNotHandoff : s.handedOff = false)
      (hRxOpen : s.rxClosed = false)
      (hLim : s.rxSeq < tlsRecordLimit s.cipher) :
      TlsStep s { s with
        rxSeq := s.rxSeq + 1
        rbuf := rbuf'
        rxHistory := (s.rxEpoch, s.rxSeq) :: s.rxHistory }
  /-- Receive KeyUpdate: advances `rxEpoch` and resets `rxSeq` to 0. -/
  | rxKeyUpdate (s : TlsConnState)
      (hNotHandoff : s.handedOff = false)
      (hRxOpen : s.rxClosed = false) :
      TlsStep s { s with rxEpoch := s.rxEpoch + 1, rxSeq := 0 }
  /-- Close receive side (on peer close_notify or error). -/
  | rxClose (s : TlsConnState)
      (hNotHandoff : s.handedOff = false) :
      TlsStep s { s with rxClosed := true }
  /-- One-shot consuming `tls-split` handoff: invalidates original handle permanently. -/
  | splitHandoff (s : TlsConnState)
      (hNotHandoff : s.handedOff = false)
      (hNoPend : s.pendingCt = none)
      (hNotPoisoned : s.txStatus ≠ .poisoned) :
      TlsStep s { s with
        handedOff := true
        txStatus := .closed
        rxClosed := true
        rbuf := [] }

/-- Reflexive-transitive closure of `TlsStep`. -/
inductive TlsSteps : TlsConnState -> TlsConnState -> Prop where
  | refl (s : TlsConnState) : TlsSteps s s
  | step {s1 s2 s3 : TlsConnState} : TlsStep s1 s2 -> TlsSteps s2 s3 -> TlsSteps s1 s3

theorem tlsInit_inv (c : TlsCipherSuite) : TlsConnInv (tlsInit c) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro p hp; simp [tlsInit] at hp
  · simp [tlsInit]
  · intro p hp; simp [tlsInit] at hp
  · intro p hp; simp [tlsInit] at hp
  · simp [tlsInit]
  · intro p hp; simp [tlsInit] at hp
  · intro total sent h; simp [tlsInit] at h

theorem tlsStep_preserves_inv {s s' : TlsConnState}
    (hInv : TlsConnInv s) (hStep : TlsStep s s') : TlsConnInv s' := by
  cases hStep with
  | txSealComplete _ _ _ hLim =>
    have hFresh : (s.txEpoch, s.txSeq) ∉ s.txHistory := fun hIn =>
      pairLt_irrefl (s.txEpoch, s.txSeq) (hInv.txBelow _ hIn)
    refine ⟨?_, ?_, ?_, hInv.rxBelow, hInv.rxNodup, hInv.rxBounded, hInv.pendValid⟩
    · intro p hp
      rcases List.mem_cons.mp hp with rfl | hIn
      · exact Or.inr ⟨rfl, Nat.lt_succ_self s.txSeq⟩
      · exact pairLt_trans (hInv.txBelow p hIn) (Or.inr ⟨rfl, Nat.lt_succ_self s.txSeq⟩)
    · exact List.nodup_cons.mpr ⟨hFresh, hInv.txNodup⟩
    · intro p hp
      rcases List.mem_cons.mp hp with rfl | hIn
      · exact hLim
      · exact hInv.txBounded p hIn
  | txSealPartial total sent _ _ _ hLim hPart =>
    have hFresh : (s.txEpoch, s.txSeq) ∉ s.txHistory := fun hIn =>
      pairLt_irrefl (s.txEpoch, s.txSeq) (hInv.txBelow _ hIn)
    refine ⟨?_, ?_, ?_, hInv.rxBelow, hInv.rxNodup, hInv.rxBounded, ?_⟩
    · intro p hp
      rcases List.mem_cons.mp hp with rfl | hIn
      · exact Or.inr ⟨rfl, Nat.lt_succ_self s.txSeq⟩
      · exact pairLt_trans (hInv.txBelow p hIn) (Or.inr ⟨rfl, Nat.lt_succ_self s.txSeq⟩)
    · exact List.nodup_cons.mpr ⟨hFresh, hInv.txNodup⟩
    · intro p hp
      rcases List.mem_cons.mp hp with rfl | hIn
      · exact hLim
      · exact hInv.txBounded p hIn
    · intro t' s' hEq
      injection hEq with hPair
      injection hPair with ht hs
      subst ht; subst hs
      exact ⟨hPart, rfl⟩
  | txFlushProgress total sent sent' _ hPendStatus _ _ hRem =>
    refine ⟨hInv.txBelow, hInv.txNodup, hInv.txBounded, hInv.rxBelow, hInv.rxNodup, hInv.rxBounded, ?_⟩
    intro t' s' hEq
    injection hEq with hPair
    injection hPair with ht hs
    subst ht; subst hs
    exact ⟨hRem, hPendStatus⟩
  | txFlushComplete total sent _ _ _ =>
    refine ⟨hInv.txBelow, hInv.txNodup, hInv.txBounded, hInv.rxBelow, hInv.rxNodup, hInv.rxBounded, ?_⟩
    intro t' s' hEq; simp at hEq
  | txKeyUpdate _ _ _ =>
    refine ⟨?_, hInv.txNodup, hInv.txBounded, hInv.rxBelow, hInv.rxNodup, hInv.rxBounded, hInv.pendValid⟩
    intro p hp
    exact pairLt_trans (hInv.txBelow p hp) (Or.inl (Nat.lt_succ_self s.txEpoch))
  | txPoison _ =>
    refine ⟨hInv.txBelow, hInv.txNodup, hInv.txBounded, hInv.rxBelow, hInv.rxNodup, hInv.rxBounded, ?_⟩
    intro t' s' hEq; simp at hEq
  | txCloseNotify _ _ hNoPend hLim =>
    have hFresh : (s.txEpoch, s.txSeq) ∉ s.txHistory := fun hIn =>
      pairLt_irrefl (s.txEpoch, s.txSeq) (hInv.txBelow _ hIn)
    refine ⟨?_, ?_, ?_, hInv.rxBelow, hInv.rxNodup, hInv.rxBounded, ?_⟩
    · intro p hp
      rcases List.mem_cons.mp hp with rfl | hIn
      · exact Or.inr ⟨rfl, Nat.lt_succ_self s.txSeq⟩
      · exact pairLt_trans (hInv.txBelow p hIn) (Or.inr ⟨rfl, Nat.lt_succ_self s.txSeq⟩)
    · exact List.nodup_cons.mpr ⟨hFresh, hInv.txNodup⟩
    · intro p hp
      rcases List.mem_cons.mp hp with rfl | hIn
      · exact hLim
      · exact hInv.txBounded p hIn
    · intro t' s' hEq
      simp [hNoPend] at hEq
  | rxAcceptRecord rbuf' _ _ hLim =>
    have hFresh : (s.rxEpoch, s.rxSeq) ∉ s.rxHistory := fun hIn =>
      pairLt_irrefl (s.rxEpoch, s.rxSeq) (hInv.rxBelow _ hIn)
    refine ⟨hInv.txBelow, hInv.txNodup, hInv.txBounded, ?_, ?_, ?_, hInv.pendValid⟩
    · intro p hp
      rcases List.mem_cons.mp hp with rfl | hIn
      · exact Or.inr ⟨rfl, Nat.lt_succ_self s.rxSeq⟩
      · exact pairLt_trans (hInv.rxBelow p hIn) (Or.inr ⟨rfl, Nat.lt_succ_self s.rxSeq⟩)
    · exact List.nodup_cons.mpr ⟨hFresh, hInv.rxNodup⟩
    · intro p hp
      rcases List.mem_cons.mp hp with rfl | hIn
      · exact hLim
      · exact hInv.rxBounded p hIn
  | rxKeyUpdate _ _ =>
    refine ⟨hInv.txBelow, hInv.txNodup, hInv.txBounded, ?_, hInv.rxNodup, hInv.rxBounded, hInv.pendValid⟩
    intro p hp
    exact pairLt_trans (hInv.rxBelow p hp) (Or.inl (Nat.lt_succ_self s.rxEpoch))
  | rxClose _ =>
    exact ⟨hInv.txBelow, hInv.txNodup, hInv.txBounded, hInv.rxBelow, hInv.rxNodup, hInv.rxBounded, hInv.pendValid⟩
  | splitHandoff _ hNoPend _ =>
    refine ⟨hInv.txBelow, hInv.txNodup, hInv.txBounded, hInv.rxBelow, hInv.rxNodup, hInv.rxBounded, ?_⟩
    intro t' s' hEq
    simp [hNoPend] at hEq

theorem tlsSteps_preserves_inv {s s' : TlsConnState}
    (hInv : TlsConnInv s) (hSteps : TlsSteps s s') : TlsConnInv s' := by
  induction hSteps with
  | refl _ => exact hInv
  | step h1 _ ih => exact ih (tlsStep_preserves_inv hInv h1)

/-- Main TLS 1.3 nonce uniqueness and AEAD-limit theorem over any reachable trace. -/
theorem tls_reachable_nonce_unique_and_bounded (c : TlsCipherSuite) (s : TlsConnState)
    (hReach : TlsSteps (tlsInit c) s) :
    s.txHistory.Nodup /\
    s.rxHistory.Nodup /\
    (forall p, p ∈ s.txHistory -> p.2 < tlsRecordLimit s.cipher) /\
    (forall p, p ∈ s.rxHistory -> p.2 < tlsRecordLimit s.cipher) := by
  have hInv := tlsSteps_preserves_inv (tlsInit_inv c) hReach
  exact ⟨hInv.txNodup, hInv.rxNodup, hInv.txBounded, hInv.rxBounded⟩

/-- Post-handoff reads, writes, key updates, and duplicate splits are all unconditionally rejected. -/
theorem tls_post_handoff_no_step {s s' : TlsConnState}
    (hHand : s.handedOff = true) (hStep : TlsStep s s') : False := by
  cases hStep <;> simp [hHand] at *

/-- Once poisoned, no transmit seal, flush, key update, close_notify, or split can proceed, and txStatus stays poisoned. -/
theorem tls_poisoned_permanent {s s' : TlsConnState}
    (hPois : s.txStatus = .poisoned) (hStep : TlsStep s s') :
    s'.txStatus = .poisoned /\ s'.txHistory = s.txHistory := by
  cases hStep with
  | txSealComplete _ hReady _ _ => simp [hPois] at hReady
  | txSealPartial _ _ _ hReady _ _ _ => simp [hPois] at hReady
  | txFlushProgress _ _ _ _ hPend _ _ _ => simp [hPois] at hPend
  | txFlushComplete _ _ _ hPend _ => simp [hPois] at hPend
  | txKeyUpdate _ hReady _ => simp [hPois] at hReady
  | txPoison _ => exact ⟨rfl, rfl⟩
  | txCloseNotify _ hReady _ _ => simp [hPois] at hReady
  | rxAcceptRecord _ _ _ _ => exact ⟨hPois, rfl⟩
  | rxKeyUpdate _ _ => exact ⟨hPois, rfl⟩
  | rxClose _ => exact ⟨hPois, rfl⟩
  | splitHandoff _ _ hNotPois => exact absurd hPois hNotPois

/-- Fail-closed AEAD record limit: when `txSeq >= tlsRecordLimit cipher`, no new record can be sealed. -/
theorem tls_limit_fail_closed {s s' : TlsConnState}
    (hAtLim : tlsRecordLimit s.cipher <= s.txSeq) (hStep : TlsStep s s') :
    s'.txHistory = s.txHistory := by
  cases hStep with
  | txSealComplete _ _ _ hLim => omega
  | txSealPartial _ _ _ _ _ hLim _ => omega
  | txFlushProgress _ _ _ _ _ _ _ _ => rfl
  | txFlushComplete _ _ _ _ _ => rfl
  | txKeyUpdate _ _ _ => rfl
  | txPoison _ => rfl
  | txCloseNotify _ _ _ hLim => omega
  | rxAcceptRecord _ _ _ _ => rfl
  | rxKeyUpdate _ _ => rfl
  | rxClose _ => rfl
  | splitHandoff _ _ _ => rfl

-- ============================================================================
-- Section 2: TLS 1.3 Handshake State Transition DAG & RFC 6125 Identity Binding
-- ============================================================================

/-- Client trust store configuration. Missing trust store fails closed unless explicit insecure opt-in. -/
inductive TlsTrustPolicy where
  | noTrustStore
  | caBundle (caId : Nat)
  | pinnedKey (pinHash : Nat)
  | explicitInsecureOptIn
  deriving DecidableEq, Repr

/-- Modeled peer certificate attributes (CA chain validity, RFC 6125 SAN/IP match, SPKI/cert pin hash). -/
structure TlsPeerCert where
  validUnderCa   : Nat -> Bool
  sanMatchesHost : Bool
  pubKeyHash     : Nat

/-- Peer trust & RFC 6125 identity verification predicate. -/
def tlsTrustAccepted (policy : TlsTrustPolicy) (cert : TlsPeerCert) : Bool :=
  match policy with
  | .noTrustStore => false
  | .caBundle caId => cert.validUnderCa caId && cert.sanMatchesHost
  | .pinnedKey pinHash => cert.pubKeyHash == pinHash
  | .explicitInsecureOptIn => true

theorem tlsTrust_noStore_rejects (cert : TlsPeerCert) :
    tlsTrustAccepted .noTrustStore cert = false := rfl

theorem tlsTrust_ca_requires_san (caId : Nat) (cert : TlsPeerCert)
    (hNoSan : cert.sanMatchesHost = false) :
    tlsTrustAccepted (.caBundle caId) cert = false := by
  simp [tlsTrustAccepted, hNoSan]

theorem tlsTrust_ca_requires_valid_chain (caId : Nat) (cert : TlsPeerCert)
    (hBadCa : cert.validUnderCa caId = false) :
    tlsTrustAccepted (.caBundle caId) cert = false := by
  simp [tlsTrustAccepted, hBadCa]

theorem tlsTrust_pin_requires_match (pin : Nat) (cert : TlsPeerCert)
    (hNe : cert.pubKeyHash ≠ pin) :
    tlsTrustAccepted (.pinnedKey pin) cert = false := by
  simp [tlsTrustAccepted, beq_false_of_ne hNe]

/-- TLS 1.3 handshake DAG phases. -/
inductive TlsHsPhase where
  | hsStart
  | hsClientHelloSent
  | hsServerHelloRecv
  | hsEncryptedExtRecv
  | hsCertVerified
  | hsFinishedVerified
  | hsAppData
  | hsAborted
  deriving DecidableEq, Repr

def hsPhaseRank : TlsHsPhase -> Nat
  | .hsStart => 0
  | .hsClientHelloSent => 1
  | .hsServerHelloRecv => 2
  | .hsEncryptedExtRecv => 3
  | .hsCertVerified => 4
  | .hsFinishedVerified => 5
  | .hsAppData => 6
  | .hsAborted => 7

/-- TLS 1.3 handshake state. -/
structure TlsHsState where
  phase            : TlsHsPhase
  trustPolicy      : TlsTrustPolicy
  offeredSuites    : List TlsCipherSuite
  selectedSuite    : Option TlsCipherSuite
  x25519NonZero    : Bool
  transcriptBound  : Bool
  peerTrustOk      : Bool
  certVerifyOk     : Bool
  finishedVerified : Bool
  appDataEnabled   : Bool

def tlsHsInit (policy : TlsTrustPolicy) (offered : List TlsCipherSuite) : TlsHsState :=
  { phase            := .hsStart
    trustPolicy      := policy
    offeredSuites    := offered
    selectedSuite    := none
    x25519NonZero    := false
    transcriptBound  := false
    peerTrustOk      := false
    certVerifyOk     := false
    finishedVerified := false
    appDataEnabled   := false }

/-- Handshake DAG transitions: strictly forward with fail-closed abort. -/
inductive TlsHsStep : TlsHsState -> TlsHsState -> Prop where
  | sendClientHello (s : TlsHsState)
      (hP : s.phase = .hsStart) :
      TlsHsStep s { s with phase := .hsClientHelloSent }
  | recvServerHello (s : TlsHsState) (suite : TlsCipherSuite) (sharedSecret : Nat)
      (hP : s.phase = .hsClientHelloSent)
      (hInOffered : suite ∈ s.offeredSuites)
      (hNonZero : sharedSecret ≠ 0) :
      TlsHsStep s { s with
        phase := .hsServerHelloRecv
        selectedSuite := some suite
        x25519NonZero := true }
  | recvEncryptedExt (s : TlsHsState)
      (hP : s.phase = .hsServerHelloRecv) :
      TlsHsStep s { s with phase := .hsEncryptedExtRecv }
  | verifyPeerCert (s : TlsHsState) (cert : TlsPeerCert) (certVerifySigOk : Bool)
      (hP : s.phase = .hsEncryptedExtRecv)
      (hTrust : tlsTrustAccepted s.trustPolicy cert = true)
      (hCertVerifySig : certVerifySigOk = true) :
      TlsHsStep s { s with
        phase := .hsCertVerified
        peerTrustOk := true
        certVerifyOk := true }
  | verifyFinished (s : TlsHsState)
      (hP : s.phase = .hsCertVerified) :
      TlsHsStep s { s with
        phase := .hsFinishedVerified
        transcriptBound := true
        finishedVerified := true }
  | enableAppData (s : TlsHsState)
      (hP : s.phase = .hsFinishedVerified)
      (hFin : s.finishedVerified = true)
      (hTr : s.transcriptBound = true)
      (hTrust : s.peerTrustOk = true)
      (hCv : s.certVerifyOk = true)
      (hDh : s.x25519NonZero = true) :
      TlsHsStep s { s with
        phase := .hsAppData
        appDataEnabled := true }
  | abortHs (s : TlsHsState)
      (hNotAborted : s.phase ≠ .hsAborted) :
      TlsHsStep s { s with
        phase := .hsAborted
        appDataEnabled := false }

inductive TlsHsSteps : TlsHsState -> TlsHsState -> Prop where
  | refl (s : TlsHsState) : TlsHsSteps s s
  | step {s1 s2 s3 : TlsHsState} : TlsHsStep s1 s2 -> TlsHsSteps s2 s3 -> TlsHsSteps s1 s3

/-- Every handshake transition strictly increases `hsPhaseRank` (acyclic DAG). -/
theorem tlsHs_dag_strict_monotone {s s' : TlsHsState} (hStep : TlsHsStep s s') :
    hsPhaseRank s.phase < hsPhaseRank s'.phase := by
  cases hStep with
  | sendClientHello hP => simp [hP, hsPhaseRank]
  | recvServerHello _ _ hP _ _ => simp [hP, hsPhaseRank]
  | recvEncryptedExt hP => simp [hP, hsPhaseRank]
  | verifyPeerCert _ _ hP _ _ => simp [hP, hsPhaseRank]
  | verifyFinished hP => simp [hP, hsPhaseRank]
  | enableAppData hP _ _ _ _ _ => simp [hP, hsPhaseRank]
  | abortHs hNotAborted =>
    cases hp : s.phase <;> simp [hp, hsPhaseRank] at hNotAborted ⊢

/-- Handshake security invariant tying Application Data to full authentication and policy compliance. -/
structure TlsHsInv (s : TlsHsState) : Prop where
  appRequiresAuth : s.appDataEnabled = true ->
      s.phase = .hsAppData /\
      s.finishedVerified = true /\
      s.transcriptBound = true /\
      s.peerTrustOk = true /\
      s.certVerifyOk = true /\
      s.x25519NonZero = true
  noStoreNeverTrusted : s.trustPolicy = .noTrustStore -> s.peerTrustOk = false
  suiteInOffered : forall c, s.selectedSuite = some c -> c ∈ s.offeredSuites

theorem tlsHsInit_inv (policy : TlsTrustPolicy) (offered : List TlsCipherSuite) :
    TlsHsInv (tlsHsInit policy offered) := by
  refine ⟨?_, ?_, ?_⟩
  · intro h; simp [tlsHsInit] at h
  · intro _; rfl
  · intro c hc; simp [tlsHsInit] at hc

theorem tlsHsStep_preserves_inv {s s' : TlsHsState}
    (hInv : TlsHsInv s) (hStep : TlsHsStep s s') : TlsHsInv s' := by
  cases hStep with
  | sendClientHello hP =>
    refine ⟨?_, hInv.noStoreNeverTrusted, hInv.suiteInOffered⟩
    intro hApp
    have ⟨hp, _⟩ := hInv.appRequiresAuth hApp
    rw [hP] at hp; cases hp
  | recvServerHello suite _ hP hIn _ =>
    refine ⟨?_, hInv.noStoreNeverTrusted, ?_⟩
    · intro hApp
      have ⟨hp, _⟩ := hInv.appRequiresAuth hApp
      rw [hP] at hp; cases hp
    · intro c hc
      injection hc with hEq
      subst hEq
      exact hIn
  | recvEncryptedExt hP =>
    refine ⟨?_, hInv.noStoreNeverTrusted, hInv.suiteInOffered⟩
    intro hApp
    have ⟨hp, _⟩ := hInv.appRequiresAuth hApp
    rw [hP] at hp; cases hp
  | verifyPeerCert cert _ hP hTrust _ =>
    refine ⟨?_, ?_, hInv.suiteInOffered⟩
    · intro hApp
      have ⟨hp, _⟩ := hInv.appRequiresAuth hApp
      rw [hP] at hp; cases hp
    · intro hNoStore
      rw [hNoStore] at hTrust
      simp [tlsTrustAccepted] at hTrust
  | verifyFinished hP =>
    refine ⟨?_, hInv.noStoreNeverTrusted, hInv.suiteInOffered⟩
    intro hApp
    have ⟨hp, _⟩ := hInv.appRequiresAuth hApp
    rw [hP] at hp; cases hp
  | enableAppData _ hFin hTr hTrust hCv hDh =>
    refine ⟨?_, hInv.noStoreNeverTrusted, hInv.suiteInOffered⟩
    intro _
    exact ⟨rfl, hFin, hTr, hTrust, hCv, hDh⟩
  | abortHs _ =>
    refine ⟨?_, hInv.noStoreNeverTrusted, hInv.suiteInOffered⟩
    intro hApp; simp at hApp

theorem tlsHsSteps_preserves_inv {s s' : TlsHsState}
    (hInv : TlsHsInv s) (hSteps : TlsHsSteps s s') : TlsHsInv s' := by
  induction hSteps with
  | refl _ => exact hInv
  | step h1 _ ih => exact ih (tlsHsStep_preserves_inv hInv h1)

/-- Application data can never be enabled before Finished, transcript binding, trust check, and non-zero DH. -/
theorem tlsHs_appData_safety (policy : TlsTrustPolicy) (offered : List TlsCipherSuite)
    (s : TlsHsState) (hReach : TlsHsSteps (tlsHsInit policy offered) s)
    (hApp : s.appDataEnabled = true) :
    s.finishedVerified = true /\ s.transcriptBound = true /\
    s.peerTrustOk = true /\ s.certVerifyOk = true /\ s.x25519NonZero = true := by
  have hInv := tlsHsSteps_preserves_inv (tlsHsInit_inv policy offered) hReach
  have ⟨_, h1, h2, h3, h4, h5⟩ := hInv.appRequiresAuth hApp
  exact ⟨h1, h2, h3, h4, h5⟩

/-- Missing trust store fails closed: Application Data is unreachable when `trustPolicy = .noTrustStore`. -/
theorem tlsHs_noTrustStore_fail_closed (offered : List TlsCipherSuite)
    (s : TlsHsState) (hReach : TlsHsSteps (tlsHsInit .noTrustStore offered) s) :
    s.appDataEnabled = false := by
  have hPol : s.trustPolicy = .noTrustStore := by
    have hAux : forall s1 s2, TlsHsSteps s1 s2 -> s2.trustPolicy = s1.trustPolicy := by
      intro s1 s2 hs
      induction hs with
      | refl _ => rfl
      | step h1 _ ih =>
        rw [ih]
        cases h1 <;> rfl
    exact hAux _ _ hReach
  have hInv := tlsHsSteps_preserves_inv (tlsHsInit_inv .noTrustStore offered) hReach
  cases hApp : s.appDataEnabled
  · rfl
  · have ⟨_, _, _, hTrust, _, _⟩ := hInv.appRequiresAuth hApp
    have hFalse := hInv.noStoreNeverTrusted hPol
    rw [hTrust] at hFalse
    cases hFalse

/-- Any negotiated cipher suite stays strictly within the client's offered suite list. -/
theorem tlsHs_selected_suite_in_offered (policy : TlsTrustPolicy) (offered : List TlsCipherSuite)
    (s : TlsHsState) (c : TlsCipherSuite)
    (hReach : TlsHsSteps (tlsHsInit policy offered) s)
    (hSel : s.selectedSuite = some c) :
    c ∈ offered := by
  have hOff : s.offeredSuites = offered := by
    have hAux : forall s1 s2, TlsHsSteps s1 s2 -> s2.offeredSuites = s1.offeredSuites := by
      intro s1 s2 hs
      induction hs with
      | refl _ => rfl
      | step h1 _ ih =>
        rw [ih]
        cases h1 <;> rfl
    exact hAux _ _ hReach
  have hInv := tlsHsSteps_preserves_inv (tlsHsInit_inv policy offered) hReach
  rw [← hOff]
  exact hInv.suiteInOffered c hSel

-- ============================================================================
-- Section 3: QUIC (RFC 9001) Datagram State Machine & Per-Suite AEAD Limits
-- ============================================================================

inductive QuicSpace where
  | initial
  | handshake
  | app1RTT
  deriving DecidableEq, Repr

inductive QuicCipherSuite where
  | aes128Gcm
  | aes256Gcm
  | chacha20Poly1305
  deriving DecidableEq, Repr

/-- RFC 9000 Section 12.3 maximum packet number (`2^62 - 1`). -/
def QUIC_PN_MAX : Nat := 2 ^ 62 - 1

/-- RFC 9001 Section 6.6 per-suite confidentiality limits (`2^23` AES-GCM, `2^36` ChaCha20-Poly1305). -/
def quicConfLimit : QuicCipherSuite -> Nat
  | .aes128Gcm => 2 ^ 23
  | .aes256Gcm => 2 ^ 23
  | .chacha20Poly1305 => 2 ^ 36

/-- RFC 9001 Section 6.6 per-suite integrity failure limits (`2^52` AES-GCM, `2^36` ChaCha20-Poly1305). -/
def quicIntegLimit : QuicCipherSuite -> Nat
  | .aes128Gcm => 2 ^ 52
  | .aes256Gcm => 2 ^ 52
  | .chacha20Poly1305 => 2 ^ 36

theorem quicLimits_pos (c : QuicCipherSuite) :
    0 < quicConfLimit c /\ 0 < quicIntegLimit c := by
  cases c <;> exact ⟨Nat.pow_pos (by decide), Nat.pow_pos (by decide)⟩

theorem quicConfLimit_le_pnMax (c : QuicCipherSuite) :
    quicConfLimit c <= QUIC_PN_MAX := by
  cases c with
  | aes128Gcm =>
    have h1 : 2 ^ 23 < 2 ^ 62 := Nat.pow_lt_pow_right (by decide) (by decide)
    simp only [quicConfLimit, QUIC_PN_MAX]; omega
  | aes256Gcm =>
    have h1 : 2 ^ 23 < 2 ^ 62 := Nat.pow_lt_pow_right (by decide) (by decide)
    simp only [quicConfLimit, QUIC_PN_MAX]; omega
  | chacha20Poly1305 =>
    have h1 : 2 ^ 36 < 2 ^ 62 := Nat.pow_lt_pow_right (by decide) (by decide)
    simp only [quicConfLimit, QUIC_PN_MAX]; omega

/-- Initial packet space is explicitly excluded from confidentiality and peer-authentication claims. -/
def quicSpaceConfidential : QuicSpace -> Bool
  | .initial => false
  | .handshake => true
  | .app1RTT => true

def quicSpacePeerAuthenticated : QuicSpace -> Bool
  | .initial => false
  | .handshake => true
  | .app1RTT => true

theorem quic_initial_excluded_from_security :
    quicSpaceConfidential .initial = false /\ quicSpacePeerAuthenticated .initial = false :=
  ⟨rfl, rfl⟩

/-- QUIC per-packet AEAD nonce (`iv XOR pn`, RFC 9001 Section 5.3). -/
def quicNonce (iv pn : Nat) : Nat := iv ^^^ pn

theorem quicNonce_injective (iv pn1 pn2 : Nat) (h : quicNonce iv pn1 = quicNonce iv pn2) :
    pn1 = pn2 :=
  tlsNonce_injective iv pn1 pn2 h

/-- QUIC connection datagram state across all three packet number spaces. -/
structure QuicConnState where
  suite         : QuicCipherSuite
  nextPnInit    : Nat
  nextPnHs      : Nat
  nextPnApp     : Nat
  keyPhase      : Nat
  encAppCount   : Nat
  encHsCount    : Nat
  aeadFailCount : Nat
  closed        : Bool
  sentPns       : List (QuicSpace × Nat × Nat)  -- (space, keyPhase, pn)

def quicInit (c : QuicCipherSuite) : QuicConnState :=
  { suite         := c
    nextPnInit    := 0
    nextPnHs      := 0
    nextPnApp     := 0
    keyPhase      := 0
    encAppCount   := 0
    encHsCount    := 0
    aeadFailCount := 0
    closed        := false
    sentPns       := [] }

/-- Packet-number ceiling accessor for a given QUIC packet space. -/
def quicNextPn (s : QuicConnState) : QuicSpace -> Nat
  | .initial => s.nextPnInit
  | .handshake => s.nextPnHs
  | .app1RTT => s.nextPnApp

/-- QUIC datagram state invariant. -/
structure QuicConnInv (s : QuicConnState) : Prop where
  pnBelow    : forall sp kp pn, (sp, kp, pn) ∈ s.sentPns -> pn < quicNextPn s sp
  pnPairNodup : (s.sentPns.map (fun x => (x.1, x.2.2))).Nodup
  pnTripNodup : s.sentPns.Nodup
  appConfOk  : s.encAppCount <= quicConfLimit s.suite
  hsConfOk   : s.encHsCount <= quicConfLimit s.suite
  integOk    : s.aeadFailCount >= quicIntegLimit s.suite -> s.closed = true

/-- QUIC datagram transitions (separate spaces, fresh PN on retransmission, monotonic PN across key phase). -/
inductive QuicStep : QuicConnState -> QuicConnState -> Prop where
  | sendInitial (s : QuicConnState)
      (hOpen : s.closed = false)
      (hPn : s.nextPnInit <= QUIC_PN_MAX) :
      QuicStep s { s with
        nextPnInit := s.nextPnInit + 1
        sentPns := (.initial, 0, s.nextPnInit) :: s.sentPns }
  | sendHandshake (s : QuicConnState)
      (hOpen : s.closed = false)
      (hPn : s.nextPnHs <= QUIC_PN_MAX)
      (hConf : s.encHsCount < quicConfLimit s.suite) :
      QuicStep s { s with
        nextPnHs := s.nextPnHs + 1
        encHsCount := s.encHsCount + 1
        sentPns := (.handshake, 0, s.nextPnHs) :: s.sentPns }
  | sendApp1RTT (s : QuicConnState)
      (hOpen : s.closed = false)
      (hPn : s.nextPnApp <= QUIC_PN_MAX)
      (hConf : s.encAppCount < quicConfLimit s.suite) :
      QuicStep s { s with
        nextPnApp := s.nextPnApp + 1
        encAppCount := s.encAppCount + 1
        sentPns := (.app1RTT, s.keyPhase, s.nextPnApp) :: s.sentPns }
  /-- Retransmission of a lost App1RTT frame: seals a brand-new packet with a strictly fresh packet number. -/
  | retransmitApp1RTT (s : QuicConnState) (origPn : Nat)
      (hOpen : s.closed = false)
      (hOrigSent : exists kp, (.app1RTT, kp, origPn) ∈ s.sentPns)
      (hPn : s.nextPnApp <= QUIC_PN_MAX)
      (hConf : s.encAppCount < quicConfLimit s.suite) :
      QuicStep s { s with
        nextPnApp := s.nextPnApp + 1
        encAppCount := s.encAppCount + 1
        sentPns := (.app1RTT, s.keyPhase, s.nextPnApp) :: s.sentPns }
  /-- RFC 9001 Section 6: 1-RTT key phase rotation resets per-key confidentiality count, NOT `nextPnApp`. -/
  | keyPhaseUpdate (s : QuicConnState)
      (hOpen : s.closed = false) :
      QuicStep s { s with
        keyPhase := s.keyPhase + 1
        encAppCount := 0 }
  /-- Failed AEAD decryption accounting: closes connection fail-closed once integrity limit is reached. -/
  | recordAeadFailure (s : QuicConnState)
      (hOpen : s.closed = false) :
      QuicStep s { s with
        aeadFailCount := s.aeadFailCount + 1
        closed := decide (s.aeadFailCount + 1 >= quicIntegLimit s.suite) }
  | closeConn (s : QuicConnState)
      (hOpen : s.closed = false) :
      QuicStep s { s with closed := true }

inductive QuicSteps : QuicConnState -> QuicConnState -> Prop where
  | refl (s : QuicConnState) : QuicSteps s s
  | step {s1 s2 s3 : QuicConnState} : QuicStep s1 s2 -> QuicSteps s2 s3 -> QuicSteps s1 s3

theorem quicInit_inv (c : QuicCipherSuite) : QuicConnInv (quicInit c) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro sp kp pn h; simp [quicInit] at h
  · simp [quicInit]
  · simp [quicInit]
  · simp [quicInit]
  · simp [quicInit]
  · intro h
    have hPos := (quicLimits_pos c).2
    simp [quicInit] at h
    omega

theorem quicStep_preserves_inv {s s' : QuicConnState}
    (hInv : QuicConnInv s) (hStep : QuicStep s s') : QuicConnInv s' := by
  cases hStep with
  | sendInitial _ _ =>
    have hFreshPair : (QuicSpace.initial, s.nextPnInit) ∉ s.sentPns.map (fun x => (x.1, x.2.2)) := by
      intro hIn
      rcases List.mem_map.mp hIn with ⟨⟨sp, kp, pn⟩, hMem, hEq⟩
      injection hEq with hSp hPn
      subst hSp; subst hPn
      have hLt := hInv.pnBelow .initial kp s.nextPnInit hMem
      simp [quicNextPn] at hLt
    have hFreshTrip : (QuicSpace.initial, 0, s.nextPnInit) ∉ s.sentPns := fun hMem => by
      have hLt := hInv.pnBelow .initial 0 s.nextPnInit hMem
      simp [quicNextPn] at hLt
    refine ⟨?_, ?_, ?_, hInv.appConfOk, hInv.hsConfOk, hInv.integOk⟩
    · intro sp kp pn hMem
      rcases List.mem_cons.mp hMem with hEq | hOld
      · injection hEq with h1 h2; injection h2 with _ h3; subst h1; subst h3
        simp [quicNextPn]
      · have hLt := hInv.pnBelow sp kp pn hOld
        cases sp <;> simp [quicNextPn] at hLt ⊢ <;> omega
    · simp only [List.map_cons]
      exact List.nodup_cons.mpr ⟨hFreshPair, hInv.pnPairNodup⟩
    · exact List.nodup_cons.mpr ⟨hFreshTrip, hInv.pnTripNodup⟩
  | sendHandshake _ _ hConf =>
    have hFreshPair : (QuicSpace.handshake, s.nextPnHs) ∉ s.sentPns.map (fun x => (x.1, x.2.2)) := by
      intro hIn
      rcases List.mem_map.mp hIn with ⟨⟨sp, kp, pn⟩, hMem, hEq⟩
      injection hEq with hSp hPn
      subst hSp; subst hPn
      have hLt := hInv.pnBelow .handshake kp s.nextPnHs hMem
      simp [quicNextPn] at hLt
    have hFreshTrip : (QuicSpace.handshake, 0, s.nextPnHs) ∉ s.sentPns := fun hMem => by
      have hLt := hInv.pnBelow .handshake 0 s.nextPnHs hMem
      simp [quicNextPn] at hLt
    refine ⟨?_, ?_, ?_, hInv.appConfOk, Nat.succ_le_of_lt hConf, hInv.integOk⟩
    · intro sp kp pn hMem
      rcases List.mem_cons.mp hMem with hEq | hOld
      · injection hEq with h1 h2; injection h2 with _ h3; subst h1; subst h3
        simp [quicNextPn]
      · have hLt := hInv.pnBelow sp kp pn hOld
        cases sp <;> simp [quicNextPn] at hLt ⊢ <;> omega
    · simp only [List.map_cons]
      exact List.nodup_cons.mpr ⟨hFreshPair, hInv.pnPairNodup⟩
    · exact List.nodup_cons.mpr ⟨hFreshTrip, hInv.pnTripNodup⟩
  | sendApp1RTT _ _ hConf =>
    have hFreshPair : (QuicSpace.app1RTT, s.nextPnApp) ∉ s.sentPns.map (fun x => (x.1, x.2.2)) := by
      intro hIn
      rcases List.mem_map.mp hIn with ⟨⟨sp, kp, pn⟩, hMem, hEq⟩
      injection hEq with hSp hPn
      subst hSp; subst hPn
      have hLt := hInv.pnBelow .app1RTT kp s.nextPnApp hMem
      simp [quicNextPn] at hLt
    have hFreshTrip : (QuicSpace.app1RTT, s.keyPhase, s.nextPnApp) ∉ s.sentPns := fun hMem => by
      have hLt := hInv.pnBelow .app1RTT s.keyPhase s.nextPnApp hMem
      simp [quicNextPn] at hLt
    refine ⟨?_, ?_, ?_, Nat.succ_le_of_lt hConf, hInv.hsConfOk, hInv.integOk⟩
    · intro sp kp pn hMem
      rcases List.mem_cons.mp hMem with hEq | hOld
      · injection hEq with h1 h2; injection h2 with _ h3; subst h1; subst h3
        simp [quicNextPn]
      · have hLt := hInv.pnBelow sp kp pn hOld
        cases sp <;> simp [quicNextPn] at hLt ⊢ <;> omega
    · simp only [List.map_cons]
      exact List.nodup_cons.mpr ⟨hFreshPair, hInv.pnPairNodup⟩
    · exact List.nodup_cons.mpr ⟨hFreshTrip, hInv.pnTripNodup⟩
  | retransmitApp1RTT _ _ _ _ hConf =>
    have hFreshPair : (QuicSpace.app1RTT, s.nextPnApp) ∉ s.sentPns.map (fun x => (x.1, x.2.2)) := by
      intro hIn
      rcases List.mem_map.mp hIn with ⟨⟨sp, kp, pn⟩, hMem, hEq⟩
      injection hEq with hSp hPn
      subst hSp; subst hPn
      have hLt := hInv.pnBelow .app1RTT kp s.nextPnApp hMem
      simp [quicNextPn] at hLt
    have hFreshTrip : (QuicSpace.app1RTT, s.keyPhase, s.nextPnApp) ∉ s.sentPns := fun hMem => by
      have hLt := hInv.pnBelow .app1RTT s.keyPhase s.nextPnApp hMem
      simp [quicNextPn] at hLt
    refine ⟨?_, ?_, ?_, Nat.succ_le_of_lt hConf, hInv.hsConfOk, hInv.integOk⟩
    · intro sp kp pn hMem
      rcases List.mem_cons.mp hMem with hEq | hOld
      · injection hEq with h1 h2; injection h2 with _ h3; subst h1; subst h3
        simp [quicNextPn]
      · have hLt := hInv.pnBelow sp kp pn hOld
        cases sp <;> simp [quicNextPn] at hLt ⊢ <;> omega
    · simp only [List.map_cons]
      exact List.nodup_cons.mpr ⟨hFreshPair, hInv.pnPairNodup⟩
    · exact List.nodup_cons.mpr ⟨hFreshTrip, hInv.pnTripNodup⟩
  | keyPhaseUpdate _ =>
    refine ⟨hInv.pnBelow, hInv.pnPairNodup, hInv.pnTripNodup, Nat.zero_le _, hInv.hsConfOk, hInv.integOk⟩
  | recordAeadFailure _ =>
    refine ⟨hInv.pnBelow, hInv.pnPairNodup, hInv.pnTripNodup, hInv.appConfOk, hInv.hsConfOk, ?_⟩
    intro hGe
    exact decide_eq_true hGe
  | closeConn _ =>
    refine ⟨hInv.pnBelow, hInv.pnPairNodup, hInv.pnTripNodup, hInv.appConfOk, hInv.hsConfOk, ?_⟩
    intro _; rfl

theorem quicSteps_preserves_inv {s s' : QuicConnState}
    (hInv : QuicConnInv s) (hSteps : QuicSteps s s') : QuicConnInv s' := by
  induction hSteps with
  | refl _ => exact hInv
  | step h1 _ ih => exact ih (quicStep_preserves_inv hInv h1)

/-- QUIC packet-number uniqueness `(space, keyPhase, pn)` and `(space, pn)` across any reachable trace. -/
theorem quic_reachable_pn_unique_and_limits (c : QuicCipherSuite) (s : QuicConnState)
    (hReach : QuicSteps (quicInit c) s) :
    s.sentPns.Nodup /\
    (s.sentPns.map (fun x => (x.1, x.2.2))).Nodup /\
    s.encAppCount <= quicConfLimit s.suite /\
    (s.aeadFailCount >= quicIntegLimit s.suite -> s.closed = true) := by
  have hInv := quicSteps_preserves_inv (quicInit_inv c) hReach
  exact ⟨hInv.pnTripNodup, hInv.pnPairNodup, hInv.appConfOk, hInv.integOk⟩

/-- Retransmitting an App1RTT packet always uses a strictly fresher packet number than the original. -/
theorem quic_retransmit_strictly_fresh {s : QuicConnState} (origPn : Nat)
    (hInv : QuicConnInv s) (hOrig : exists kp, (.app1RTT, kp, origPn) ∈ s.sentPns) :
    origPn < s.nextPnApp := by
  rcases hOrig with ⟨kp, hMem⟩
  exact hInv.pnBelow .app1RTT kp origPn hMem

/-- Once a QUIC connection is closed (e.g. by integrity limit), no further transitions are enabled. -/
theorem quic_closed_terminal {s s' : QuicConnState}
    (hClosed : s.closed = true) (hStep : QuicStep s s') : False := by
  cases hStep <;> simp [hClosed] at *

-- ============================================================================
-- Section 4: ASN.1 DER Length Canonicality (X.690 Section 10.1)
-- ============================================================================

/-- Unsigned big-endian integer value of a byte list. -/
def beVal : List Nat -> Nat
  | [] => 0
  | b :: bs => b * 256 ^ bs.length + beVal bs

theorem beVal_lt (bs : List Nat) (hBytes : forall b, b ∈ bs -> b < 256) :
    beVal bs < 256 ^ bs.length := by
  induction bs with
  | nil => simp [beVal]
  | cons b rest ih =>
    have hb : b < 256 := hBytes b (List.mem_cons_self ..)
    have hRest : forall x, x ∈ rest -> x < 256 := fun x hx => hBytes x (List.mem_cons_of_mem _ hx)
    have ih' := ih hRest
    simp only [beVal, List.length_cons, Nat.pow_succ]
    have hMul : b * 256 ^ rest.length + 256 ^ rest.length = (b + 1) * 256 ^ rest.length := by
      rw [Nat.add_mul, Nat.one_mul]
    have hLe : (b + 1) * 256 ^ rest.length <= 256 * 256 ^ rest.length :=
      Nat.mul_le_mul_right _ hb
    have hComm : 256 ^ rest.length * 256 = 256 * 256 ^ rest.length := Nat.mul_comm _ _
    omega

theorem beVal_ge_of_head_pos (b : Nat) (rest : List Nat) (hb : 0 < b) :
    256 ^ rest.length <= beVal (b :: rest) := by
  simp only [beVal]
  have h1 : 1 * 256 ^ rest.length <= b * 256 ^ rest.length := Nat.mul_le_mul_right _ hb
  omega

/-- Minimal unsigned big-endian encoding of a positive `Nat` (never has leading zero byte). -/
theorem beVal_injective_same_len : forall (bs1 bs2 : List Nat),
    bs1.length = bs2.length ->
    (forall b, b ∈ bs1 -> b < 256) ->
    (forall b, b ∈ bs2 -> b < 256) ->
    beVal bs1 = beVal bs2 -> bs1 = bs2
  | [], [], _, _, _, _ => rfl
  | b1 :: r1, b2 :: r2, hLen, hB1, hB2, hEq => by
    have hRLen : r1.length = r2.length := Nat.succ.inj hLen
    have hR1 : forall x, x ∈ r1 -> x < 256 := fun x hx => hB1 x (List.mem_cons_of_mem _ hx)
    have hR2 : forall x, x ∈ r2 -> x < 256 := fun x hx => hB2 x (List.mem_cons_of_mem _ hx)
    have hLt1 : beVal r1 < 256 ^ r1.length := beVal_lt r1 hR1
    have hLt2 : beVal r2 < 256 ^ r1.length := hRLen ▸ beVal_lt r2 hR2
    simp only [beVal, hRLen] at hEq
    have hPos : 0 < 256 ^ r2.length := Nat.pow_pos (by decide)
    have hB : b1 = b2 := by
      have hDiv1 : (b1 * 256 ^ r2.length + beVal r1) / 256 ^ r2.length = b1 := by
        rw [Nat.mul_comm, Nat.mul_add_div hPos, Nat.div_eq_of_lt (hRLen ▸ hLt1), Nat.add_zero]
      have hDiv2 : (b2 * 256 ^ r2.length + beVal r2) / 256 ^ r2.length = b2 := by
        rw [Nat.mul_comm, Nat.mul_add_div hPos, Nat.div_eq_of_lt (hRLen ▸ hLt2), Nat.add_zero]
      rw [← hDiv1, hEq, hDiv2]
    subst hB
    have hReq : beVal r1 = beVal r2 := Nat.add_left_cancel hEq
    exact congrArg (b1 :: ·) (beVal_injective_same_len r1 r2 hRLen hR1 hR2 hReq)

/-- Minimal unsigned big-endian byte lists (no leading zero byte) are injective across ALL lengths. -/
theorem beVal_minimal_injective (bs1 bs2 : List Nat)
    (hB1 : forall b, b ∈ bs1 -> b < 256) (hB2 : forall b, b ∈ bs2 -> b < 256)
    (hHead1 : forall b rest, bs1 = b :: rest -> b ≠ 0)
    (hHead2 : forall b rest, bs2 = b :: rest -> b ≠ 0)
    (hEq : beVal bs1 = beVal bs2) : bs1 = bs2 := by
  have hLen : bs1.length = bs2.length := by
    by_cases h1 : bs1.length < bs2.length
    · cases bs2 with
      | nil => simp at h1
      | cons b2 r2 =>
        have hb2 : 0 < b2 := Nat.pos_of_ne_zero (hHead2 b2 r2 rfl)
        have hLt : beVal bs1 < 256 ^ bs1.length := beVal_lt bs1 hB1
        have hGe : 256 ^ r2.length <= beVal (b2 :: r2) := beVal_ge_of_head_pos b2 r2 hb2
        have hPow : 256 ^ bs1.length <= 256 ^ r2.length :=
          Nat.pow_le_pow_right (by decide) (Nat.le_of_lt_succ h1)
        omega
    · by_cases h2 : bs2.length < bs1.length
      · cases bs1 with
        | nil => simp at h2
        | cons b1 r1 =>
          have hb1 : 0 < b1 := Nat.pos_of_ne_zero (hHead1 b1 r1 rfl)
          have hLt : beVal bs2 < 256 ^ bs2.length := beVal_lt bs2 hB2
          have hGe : 256 ^ r1.length <= beVal (b1 :: r1) := beVal_ge_of_head_pos b1 r1 hb1
          have hPow : 256 ^ bs2.length <= 256 ^ r1.length :=
            Nat.pow_le_pow_right (by decide) (Nat.le_of_lt_succ h2)
          omega
      · omega
  exact beVal_injective_same_len bs1 bs2 hLen hB1 hB2 hEq

/-- Strict DER length decoder matching X.690 Section 10.1 and `lib/exp/asn1.aln` (`read-length`).
    Rejects indefinite length (`0x80`), reserved `0xFF`, leading zero bytes, and non-minimal long forms. -/
def derLenDecode : List Nat -> Option Nat
  | [] => none
  | [b] => if b < 128 then some b else none
  | hdr :: b0 :: tail =>
    let rest := b0 :: tail
    if 129 <= hdr /\ hdr < 255 /\ rest.length = hdr - 128 /\
       rest.all (fun b => decide (b < 256)) = true /\
       b0 ≠ 0 /\ 128 <= beVal rest then
      some (beVal rest)
    else none

theorem derLen_reject_indefinite (rest : List Nat) :
    derLenDecode (128 :: rest) = none := by
  cases rest <;> simp [derLenDecode]

theorem derLen_reject_reserved_ff (rest : List Nat) :
    derLenDecode (255 :: rest) = none := by
  cases rest <;> simp [derLenDecode]

theorem derLen_reject_leading_zero (hdr : Nat) (tail : List Nat) :
    derLenDecode (hdr :: 0 :: tail) = none := by
  simp [derLenDecode]

theorem derLen_reject_nonminimal_short (hdr : Nat) (b0 : Nat) (tail : List Nat)
    (hSmall : beVal (b0 :: tail) < 128) :
    derLenDecode (hdr :: b0 :: tail) = none := by
  simp only [derLenDecode]
  have hNot : ¬ (128 <= beVal (b0 :: tail)) := by omega
  simp [hNot]

/-- Canonicality / uniqueness of DER length encoding: two valid DER lengths decoding to `n` are identical. -/
theorem derLen_canonical_unique (bs1 bs2 : List Nat) (n : Nat)
    (h1 : derLenDecode bs1 = some n) (h2 : derLenDecode bs2 = some n) :
    bs1 = bs2 := by
  match bs1, bs2 with
  | [], _ => simp [derLenDecode] at h1
  | _, [] => simp [derLenDecode] at h2
  | [a], [b] =>
    simp only [derLenDecode] at h1 h2
    split at h1
    · split at h2
      · injection h1 with h1'; injection h2 with h2'
        have hab : a = b := h1'.trans h2'.symm
        subst hab; rfl
      · contradiction
    · contradiction
  | [a], hdr2 :: b2 :: t2 =>
    simp only [derLenDecode] at h1 h2
    split at h1
    · split at h2
      · injection h1 with h1'; injection h2 with h2'; omega
      · contradiction
    · contradiction
  | hdr1 :: b1 :: t1, [b] =>
    simp only [derLenDecode] at h1 h2
    split at h1
    · split at h2
      · injection h1 with h1'; injection h2 with h2'; omega
      · contradiction
    · contradiction
  | hdr1 :: b1 :: t1, hdr2 :: b2 :: t2 =>
    simp only [derLenDecode] at h1 h2
    split at h1
    · rename_i hCond1
      split at h2
      · rename_i hCond2
        injection h1 with hVal1
        injection h2 with hVal2
        have hBeEq : beVal (b1 :: t1) = beVal (b2 :: t2) := hVal1.trans hVal2.symm
        have hB1 : forall x, x ∈ b1 :: t1 -> x < 256 := fun x hx =>
          of_decide_eq_true (List.all_eq_true.mp hCond1.2.2.2.1 x hx)
        have hB2 : forall x, x ∈ b2 :: t2 -> x < 256 := fun x hx =>
          of_decide_eq_true (List.all_eq_true.mp hCond2.2.2.2.1 x hx)
        have hRestEq : b1 :: t1 = b2 :: t2 :=
          beVal_minimal_injective (b1 :: t1) (b2 :: t2) hB1 hB2
            (fun x _ hx => by injection hx with h; subst h; exact hCond1.2.2.2.2.1)
            (fun x _ hx => by injection hx with h; subst h; exact hCond2.2.2.2.2.1)
            hBeEq
        have hLenEq : (b1 :: t1).length = (b2 :: t2).length := congrArg List.length hRestEq
        have hHdrEq : hdr1 = hdr2 := by omega
        subst hHdrEq
        exact congrArg (hdr1 :: ·) hRestEq
      · contradiction
    · contradiction

-- ============================================================================
-- Section 5: ASN.1 DER INTEGER Minimal Two's-Complement Canonicality
-- ============================================================================

/-- DER INTEGER validity predicate matching X.690 Section 8.3 and `lib/exp/asn1.aln` (`integer-ok?`). -/
def derIntValid (bs : List Nat) : Prop :=
  bs ≠ [] /\
  (forall b, b ∈ bs -> b < 256) /\
  match bs with
  | [] => False
  | [_] => True
  | a :: b :: _ => ¬ ((a = 0 /\ b < 128) \/ (a = 255 /\ 128 <= b))

/-- Exact signed two's-complement integer value of a non-empty byte list. -/
def derIntVal : List Nat -> Int
  | [] => 0
  | a :: rest =>
    let u : Int := (beVal (a :: rest) : Int)
    if a < 128 then u else u - ((256 ^ (rest.length + 1) : Nat) : Int)

theorem derInt_reject_empty : ¬ derIntValid [] := fun h => h.1 rfl

theorem derInt_reject_redundant_zero (b : Nat) (rest : List Nat) (hb : b < 128) :
    ¬ derIntValid (0 :: b :: rest) := by
  intro h
  exact h.2.2 (Or.inl ⟨rfl, hb⟩)

theorem derInt_reject_redundant_ff (b : Nat) (rest : List Nat) (hb : 128 <= b) :
    ¬ derIntValid (255 :: b :: rest) := by
  intro h
  exact h.2.2 (Or.inr ⟨rfl, hb⟩)

/-- Exact signed range bounds for any minimal DER INTEGER of length `k + 1`. -/
theorem derIntVal_nonneg_bounds (a : Nat) (rest : List Nat)
    (hValid : derIntValid (a :: rest)) (hPos : a < 128) :
    0 <= derIntVal (a :: rest) /\
    derIntVal (a :: rest) < ((256 ^ rest.length * 128 : Nat) : Int) := by
  have hB : forall x, x ∈ rest -> x < 256 := fun x hx => hValid.2.1 x (List.mem_cons_of_mem _ hx)
  have hRestLt : beVal rest < 256 ^ rest.length := beVal_lt rest hB
  simp only [derIntVal, hPos, ↓reduceIte, beVal]
  constructor
  · omega
  · have hLe : a * 256 ^ rest.length + 256 ^ rest.length <= 128 * 256 ^ rest.length := by
      have h1 : (a + 1) * 256 ^ rest.length <= 128 * 256 ^ rest.length :=
        Nat.mul_le_mul_right _ hPos
      have h2 : a * 256 ^ rest.length + 256 ^ rest.length = (a + 1) * 256 ^ rest.length := by
        rw [Nat.add_mul, Nat.one_mul]
      omega
    have hComm : 256 ^ rest.length * 128 = 128 * 256 ^ rest.length := Nat.mul_comm _ _
    omega

theorem derIntVal_nonneg_lower (a b : Nat) (tail : List Nat)
    (hValid : derIntValid (a :: b :: tail)) (hPos : a < 128) :
    ((256 ^ tail.length * 128 : Nat) : Int) <= derIntVal (a :: b :: tail) := by
  have hMin := hValid.2.2
  simp only [derIntVal, hPos, ↓reduceIte, beVal, List.length_cons, Nat.pow_succ]
  by_cases ha : a = 0
  · subst ha
    have hb : 128 <= b := by
      by_cases h : b < 128
      · exact absurd (Or.inl ⟨rfl, h⟩) hMin
      · omega
    have hMul : 128 * 256 ^ tail.length <= b * 256 ^ tail.length := Nat.mul_le_mul_right _ hb
    have hComm : 256 ^ tail.length * 128 = 128 * 256 ^ tail.length := Nat.mul_comm _ _
    omega
  · have ha1 : 1 <= a := Nat.pos_of_ne_zero ha
    have hMul : 1 * (256 ^ tail.length * 256) <= a * (256 ^ tail.length * 256) :=
      Nat.mul_le_mul_right _ ha1
    omega

theorem derIntVal_neg_bounds (a : Nat) (rest : List Nat)
    (hValid : derIntValid (a :: rest)) (hNeg : 128 <= a) :
    -((256 ^ rest.length * 128 : Nat) : Int) <= derIntVal (a :: rest) /\
    derIntVal (a :: rest) < 0 := by
  have hB : forall x, x ∈ a :: rest -> x < 256 := hValid.2.1
  have hAllLt : beVal (a :: rest) < 256 ^ (rest.length + 1) := by
    have h := beVal_lt (a :: rest) hB
    simpa [List.length_cons] using h
  have hNotLt : ¬ (a < 128) := by omega
  simp only [derIntVal, hNotLt, ↓reduceIte]
  constructor
  · have hGe : 128 * 256 ^ rest.length <= a * 256 ^ rest.length := Nat.mul_le_mul_right _ hNeg
    have hBe : 128 * 256 ^ rest.length <= beVal (a :: rest) := by
      simp only [beVal]; omega
    have hPow : 256 ^ (rest.length + 1) = 256 ^ rest.length * 256 := Nat.pow_succ _ _
    have hComm : 256 ^ rest.length * 128 = 128 * 256 ^ rest.length := Nat.mul_comm _ _
    rw [hPow]
    omega
  · omega

theorem derIntVal_neg_upper (a b : Nat) (tail : List Nat)
    (hValid : derIntValid (a :: b :: tail)) (hNeg : 128 <= a) :
    derIntVal (a :: b :: tail) < -((256 ^ tail.length * 128 : Nat) : Int) := by
  have hMin := hValid.2.2
  have haLt : a < 256 := hValid.2.1 a (List.mem_cons_self ..)
  have hTailB : forall x, x ∈ tail -> x < 256 := fun x hx =>
    hValid.2.1 x (List.mem_cons_of_mem _ (List.mem_cons_of_mem _ hx))
  have hTailLt : beVal tail < 256 ^ tail.length := beVal_lt tail hTailB
  have hNotLt : ¬ (a < 128) := by omega
  simp only [derIntVal, hNotLt, ↓reduceIte, beVal, List.length_cons]
  have hPow1 : 256 ^ (tail.length + 1) = 256 ^ tail.length * 256 := Nat.pow_succ _ _
  have hPow2 : 256 ^ (tail.length + 1 + 1) = 256 ^ tail.length * 256 * 256 := by
    rw [Nat.pow_succ, Nat.pow_succ]
  by_cases ha : a = 255
  · subst ha
    have hb : b < 128 := by
      by_cases h : 128 <= b
      · exact absurd (Or.inr ⟨rfl, h⟩) hMin
      · omega
    have hBMul : (b + 1) * 256 ^ tail.length <= 128 * 256 ^ tail.length :=
      Nat.mul_le_mul_right _ hb
    have hBExpand : b * 256 ^ tail.length + 256 ^ tail.length = (b + 1) * 256 ^ tail.length := by
      rw [Nat.add_mul, Nat.one_mul]
    have hComm : 256 ^ tail.length * 128 = 128 * 256 ^ tail.length := Nat.mul_comm _ _
    rw [hPow1, hPow2]
    omega
  · have hRestLt : beVal (b :: tail) < 256 ^ (tail.length + 1) := by
      have h := beVal_lt (b :: tail) (fun x hx => hValid.2.1 x (List.mem_cons_of_mem _ hx))
      simpa [List.length_cons] using h
    have hAMul : (a + 1) * 256 ^ (tail.length + 1) <= 255 * 256 ^ (tail.length + 1) :=
      Nat.mul_le_mul_right _ (by omega)
    have hAExpand : a * 256 ^ (tail.length + 1) + 256 ^ (tail.length + 1) =
        (a + 1) * 256 ^ (tail.length + 1) := by
      rw [Nat.add_mul, Nat.one_mul]
    have hRestEq : b * 256 ^ tail.length + beVal tail = beVal (b :: tail) := rfl
    rw [hRestEq, hPow1, hPow2]
    rw [hPow1] at hAMul hAExpand hRestLt
    omega

/-- Full canonicality / injectivity of ASN.1 DER INTEGER two's-complement encoding. -/
theorem derInt_canonical_unique (bs1 bs2 : List Nat)
    (hV1 : derIntValid bs1) (hV2 : derIntValid bs2)
    (hEq : derIntVal bs1 = derIntVal bs2) : bs1 = bs2 := by
  cases bs1 with
  | nil => exact absurd hV1 derInt_reject_empty
  | cons a1 r1 =>
    cases bs2 with
    | nil => exact absurd hV2 derInt_reject_empty
    | cons a2 r2 =>
      -- Step 1: Same sign (both < 128 or both >= 128)
      have hSign : a1 < 128 <-> a2 < 128 := by
        constructor
        · intro h1
          by_cases h2 : a2 < 128
          · exact h2
          · have hb1 := derIntVal_nonneg_bounds a1 r1 hV1 h1
            have hb2 := derIntVal_neg_bounds a2 r2 hV2 (by omega)
            omega
        · intro h2
          by_cases h1 : a1 < 128
          · exact h1
          · have hb1 := derIntVal_neg_bounds a1 r1 hV1 (by omega)
            have hb2 := derIntVal_nonneg_bounds a2 r2 hV2 h2
            omega
      -- Step 2: Same length
      have hLen : r1.length = r2.length := by
        by_cases hLt : r1.length < r2.length
        · cases r2 with
          | nil => simp at hLt
          | cons b2 t2 =>
            have hPow : 256 ^ r1.length * 128 <= 256 ^ t2.length * 128 :=
              Nat.mul_le_mul_right 128 (Nat.pow_le_pow_right (by decide) (Nat.le_of_lt_succ hLt))
            by_cases ha1 : a1 < 128
            · have ha2 : a2 < 128 := hSign.mp ha1
              have hUp := (derIntVal_nonneg_bounds a1 r1 hV1 ha1).2
              have hLo := derIntVal_nonneg_lower a2 b2 t2 hV2 ha2
              omega
            · have ha2 : 128 <= a2 := by have := mt hSign.mpr ha1; omega
              have hLo := (derIntVal_neg_bounds a1 r1 hV1 (by omega)).1
              have hUp := derIntVal_neg_upper a2 b2 t2 hV2 ha2
              omega
        · by_cases hGt : r2.length < r1.length
          · cases r1 with
            | nil => simp at hGt
            | cons b1 t1 =>
              have hPow : 256 ^ r2.length * 128 <= 256 ^ t1.length * 128 :=
                Nat.mul_le_mul_right 128 (Nat.pow_le_pow_right (by decide) (Nat.le_of_lt_succ hGt))
              by_cases ha1 : a1 < 128
              · have ha2 : a2 < 128 := hSign.mp ha1
                have hUp := (derIntVal_nonneg_bounds a2 r2 hV2 ha2).2
                have hLo := derIntVal_nonneg_lower a1 b1 t1 hV1 ha1
                omega
              · have ha2 : 128 <= a2 := by have := mt hSign.mpr ha1; omega
                have hLo := (derIntVal_neg_bounds a2 r2 hV2 ha2).1
                have hUp := derIntVal_neg_upper a1 b1 t1 hV1 (by omega)
                omega
          · omega
      -- Step 3: Same unsigned big-endian value, hence identical byte lists
      have hBeEq : beVal (a1 :: r1) = beVal (a2 :: r2) := by
        by_cases ha1 : a1 < 128
        · have ha2 : a2 < 128 := hSign.mp ha1
          simp only [derIntVal, ha1, ha2, ↓reduceIte] at hEq
          omega
        · have ha2 : ¬ (a2 < 128) := mt hSign.mpr ha1
          simp only [derIntVal, ha1, ha2, ↓reduceIte, hLen] at hEq
          omega
      exact beVal_injective_same_len (a1 :: r1) (a2 :: r2) (by simp [hLen]) hV1.2.1 hV2.2.1 hBeEq

-- ============================================================================
-- Section 6: RSA PKCS#1 v1.5 & RSA-PSS Padding Strictness (RFC 8017)
-- ============================================================================

/-- Helper: splitting a `0xFF`-run terminated by `0x00` is unique (zero Bleichenbacher ambiguity). -/
theorem ff_run_zero_split_unique :
    forall (ps1 ps2 t1 t2 : List Nat),
      (forall b, b ∈ ps1 -> b = 255) ->
      (forall b, b ∈ ps2 -> b = 255) ->
      ps1 ++ 0 :: t1 = ps2 ++ 0 :: t2 ->
      ps1 = ps2 /\ t1 = t2
  | [], [], t1, t2, _, _, hEq => by
    simp only [List.nil_append] at hEq
    injection hEq with _ hT
    exact ⟨rfl, hT⟩
  | [], b2 :: r2, _, _, _, hP2, hEq => by
    simp only [List.nil_append, List.cons_append] at hEq
    injection hEq with h0 _
    have h255 := hP2 b2 (List.mem_cons_self ..)
    omega
  | b1 :: r1, [], _, _, hP1, _, hEq => by
    simp only [List.nil_append, List.cons_append] at hEq
    injection hEq with h0 _
    have h255 := hP1 b1 (List.mem_cons_self ..)
    omega
  | b1 :: r1, b2 :: r2, t1, t2, hP1, hP2, hEq => by
    simp only [List.cons_append] at hEq
    injection hEq with hB hTail
    subst hB
    have ⟨hR, hT⟩ := ff_run_zero_split_unique r1 r2 t1 t2
      (fun x hx => hP1 x (List.mem_cons_of_mem _ hx))
      (fun x hx => hP2 x (List.mem_cons_of_mem _ hx))
      hTail
    exact ⟨congrArg (b1 :: ·) hR, hT⟩

/-- Canonical EMSA-PKCS1-v1_5 encoded block structure (`0x00 || 0x01 || 0xFF^>=8 || 0x00 || DigestInfo`). -/
def pkcs1v15Valid (em digestInfo : List Nat) : Prop :=
  exists ps : List Nat,
    8 <= ps.length /\
    (forall b, b ∈ ps -> b = 255) /\
    em = 0 :: 1 :: (ps ++ 0 :: digestInfo)

/-- Unique parse of EMSA-PKCS1-v1_5: no Bleichenbacher suffix or missing-zero ambiguity. -/
theorem pkcs1v15_unique_parse (em di1 di2 : List Nat)
    (h1 : pkcs1v15Valid em di1) (h2 : pkcs1v15Valid em di2) :
    di1 = di2 := by
  rcases h1 with ⟨ps1, _, hff1, hem1⟩
  rcases h2 with ⟨ps2, _, hff2, hem2⟩
  have hEq : 0 :: 1 :: (ps1 ++ 0 :: di1) = 0 :: 1 :: (ps2 ++ 0 :: di2) := hem1.symm.trans hem2
  injection hEq with _ h1'
  injection h1' with _ h2'
  exact (ff_run_zero_split_unique ps1 ps2 di1 di2 hff1 hff2 h2').2

/-- EMSA-PKCS1-v1_5 rejects any block shorter than `digestInfo.length + 11` (enforces `ps.length >= 8`). -/
theorem pkcs1v15_min_length (em di : List Nat) (h : pkcs1v15Valid em di) :
    di.length + 11 <= em.length := by
  rcases h with ⟨ps, hLen, _, hEq⟩
  rw [hEq]
  simp only [List.length_cons, List.length_append]
  omega

/-- EMSA-PKCS1-v1_5 pins the `0xFF` padding length uniquely to `em.length - di.length - 3` (no trailing bytes). -/
theorem pkcs1v15_exact_ps_length (em di ps : List Nat)
    (hff : forall b, b ∈ ps -> b = 255)
    (hEq : em = 0 :: 1 :: (ps ++ 0 :: di)) :
    ps.length + di.length + 3 = em.length /\ ps = List.replicate ps.length 255 := by
  constructor
  · rw [hEq]; simp only [List.length_cons, List.length_append]; omega
  · have hRep : forall (l : List Nat), (forall b, b ∈ l -> b = 255) -> l = List.replicate l.length 255 := by
      intro l hl
      induction l with
      | nil => rfl
      | cons x xs ih =>
        have hx : x = 255 := hl x (List.mem_cons_self ..)
        have hxs := ih (fun y hy => hl y (List.mem_cons_of_mem _ hy))
        subst hx
        simp only [List.length_cons, List.replicate_succ]
        exact congrArg (255 :: ·) hxs
    exact hRep ps hff

/-- Helper: splitting a `0x00`-run terminated by `0x01` is unique (RSA-PSS `DB` parse uniqueness). -/
theorem zero_run_one_split_unique :
    forall (k1 k2 : Nat) (s1 s2 : List Nat),
      List.replicate k1 0 ++ 1 :: s1 = List.replicate k2 0 ++ 1 :: s2 ->
      k1 = k2 /\ s1 = s2
  | 0, 0, s1, s2, hEq => by
    simp only [List.replicate_zero, List.nil_append] at hEq
    injection hEq with _ hS
    exact ⟨rfl, hS⟩
  | 0, k2 + 1, _, _, hEq => by
    simp only [List.replicate_zero, List.nil_append, List.replicate_succ, List.cons_append] at hEq
    injection hEq with h0 _
    omega
  | k1 + 1, 0, _, _, hEq => by
    simp only [List.replicate_zero, List.nil_append, List.replicate_succ, List.cons_append] at hEq
    injection hEq with h0 _
    omega
  | k1 + 1, k2 + 1, s1, s2, hEq => by
    simp only [List.replicate_succ, List.cons_append] at hEq
    injection hEq with _ hTail
    have ⟨hK, hS⟩ := zero_run_one_split_unique k1 k2 s1 s2 hTail
    exact ⟨congrArg Nat.succ hK, hS⟩

/-- Bytewise XOR on equal-length lists of bytes. -/
def xorBytes : List Nat -> List Nat -> List Nat
  | [], _ => []
  | _, [] => []
  | a :: as, b :: bs => (a ^^^ b) :: xorBytes as bs

theorem xorBytes_length (xs ys : List Nat) (hLen : xs.length = ys.length) :
    (xorBytes xs ys).length = xs.length := by
  induction xs generalizing ys with
  | nil => rfl
  | cons x xs ih =>
    cases ys with
    | nil => simp at hLen
    | cons y ys =>
      simp only [xorBytes, List.length_cons]
      exact congrArg Nat.succ (ih ys (Nat.succ.inj hLen))

theorem xorBytes_involutive (xs ms : List Nat) (hLen : xs.length = ms.length) :
    xorBytes (xorBytes xs ms) ms = xs := by
  induction xs generalizing ms with
  | nil => rfl
  | cons x xs ih =>
    cases ms with
    | nil => simp at hLen
    | cons m ms =>
      simp only [xorBytes]
      have hHead : (x ^^^ m) ^^^ m = x := by
        rw [Nat.xor_assoc, Nat.xor_self, Nat.xor_zero]
      rw [hHead, ih ms (Nat.succ.inj hLen)]

/-- Clear the top `unused` bits of the first byte of a byte list using `topMask = 255 >>> unused`. -/
def clearTopByte (topMask : Nat) : List Nat -> List Nat
  | [] => []
  | b :: bs => (b &&& topMask) :: bs

/-- Strict EMSA-PSS-SHA256 verification predicate matching RFC 8017 Section 9.1.2 and
    `lib/acr_tls_crypto.aln` (`rsa-pss-sha256-verify-impl`).
    Enforces: `0xBC` (188) trailer, `hLen = 32`, `sLen = 32`, `1 <= unused <= 8`,
    strict zero check on unused top bits of `maskedDB` BEFORE unmasking, exact `0x00* || 0x01 || salt`
    structure, and exact recomputed hash match. -/
def pssVerifyOk
    (H : List Nat -> List Nat)
    (MGF1 : List Nat -> Nat -> List Nat)
    (unused : Nat)
    (msg em : List Nat) : Prop :=
  let hLen := 32
  let sLen := 32
  let topMask := 255 >>> unused
  1 <= unused /\ unused <= 8 /\
  exists maskedDB h db salt : List Nat,
    let dbLen := maskedDB.length
    sLen < dbLen /\
    h.length = hLen /\
    em = maskedDB ++ h ++ [188] /\
    (match maskedDB with
     | [] => False
     | b0 :: _ => (b0 &&& (topMask ^^^ 255)) = 0) /\
    db = clearTopByte topMask (xorBytes maskedDB (MGF1 h dbLen)) /\
    salt.length = sLen /\
    db = List.replicate (dbLen - sLen - 1) 0 ++ 1 :: salt /\
    h = H (List.replicate 8 0 ++ H msg ++ salt)

/-- Any EM without trailing `0xBC` (188) byte is rejected by RSA-PSS. -/
theorem pss_reject_bad_trailer
    (H : List Nat -> List Nat) (MGF1 : List Nat -> Nat -> List Nat)
    (unused : Nat) (msg prefixBytes : List Nat) (lastByte : Nat)
    (hBad : lastByte ≠ 188) :
    ¬ pssVerifyOk H MGF1 unused msg (prefixBytes ++ [lastByte]) := by
  intro hOk
  rcases hOk with ⟨_, _, maskedDB, h, _, _, _, _, hEm, _, _, _, _, _⟩
  have hLast1 : (prefixBytes ++ [lastByte]).getLast? = some lastByte := by
    simp [List.getLast?_append]
  have hLast2 : (maskedDB ++ h ++ [188]).getLast? = some 188 := by
    simp [List.getLast?_append]
  rw [hEm] at hLast1
  rw [hLast1] at hLast2
  injection hLast2 with hEq
  exact hBad hEq

/-- Non-zero unused top bits in `maskedDB[0]` are unconditionally rejected by RSA-PSS. -/
theorem pss_reject_nonzero_top_bits
    (H : List Nat -> List Nat) (MGF1 : List Nat -> Nat -> List Nat)
    (unused : Nat) (msg : List Nat) (b0 : Nat) (rest : List Nat)
    (hDirty : (b0 &&& ((255 >>> unused) ^^^ 255)) ≠ 0) :
    ¬ pssVerifyOk H MGF1 unused msg (b0 :: rest) := by
  intro hOk
  rcases hOk with ⟨_, _, maskedDB, h, _, _, hDbGt, _, hEm, hTopZero, _, _, _, _⟩
  cases maskedDB with
  | nil => simp at hDbGt
  | cons m0 mrest =>
    simp only [List.cons_append] at hEm
    injection hEm with hm0 _
    subst hm0
    exact hDirty hTopZero

/-- Accepted RSA-PSS blocks have unique salt extraction and exact TLS 32-byte salt length. -/
theorem pss_db_salt_unique (dbLen k1 k2 : Nat) (salt1 salt2 : List Nat)
    (h1 : List.replicate k1 0 ++ 1 :: salt1 = List.replicate k2 0 ++ 1 :: salt2)
    (hLen : (List.replicate k1 0 ++ 1 :: salt1).length = dbLen)
    (hK1 : k1 = dbLen - 32 - 1) (hDb : 32 < dbLen) :
    salt1 = salt2 /\ salt1.length = 32 := by
  have ⟨_, hS⟩ := zero_run_one_split_unique k1 k2 salt1 salt2 h1
  simp only [List.length_append, List.length_replicate, List.length_cons] at hLen
  exact ⟨hS, by omega⟩

/-- Helper: masking then unmasking with `clearTopByte` preserves a byte list whose head already has zero top bits. -/
theorem clearTopByte_xor_roundtrip (topMask : Nat) (db mask : List Nat)
    (hLen : db.length = mask.length)
    (hHeadClean : forall b rest, db = b :: rest -> (b &&& topMask) = b) :
    clearTopByte topMask (xorBytes (clearTopByte topMask (xorBytes db mask)) mask) = db := by
  cases db with
  | nil => rfl
  | cons d0 drest =>
    cases mask with
    | nil => simp at hLen
    | cons m0 mrest =>
      have hClean : d0 &&& topMask = d0 := hHeadClean d0 drest rfl
      have hTail := xorBytes_involutive drest mrest (Nat.succ.inj hLen)
      simp only [xorBytes, clearTopByte]
      rw [hTail]
      congr 1
      apply Nat.eq_of_testBit_eq
      intro i
      simp only [Nat.testBit_and, Nat.testBit_xor]
      have hBit : (d0.testBit i && topMask.testBit i) = d0.testBit i := by
        have h := congrArg (fun x => x.testBit i) hClean
        simpa [Nat.testBit_and] using h
      cases htm : topMask.testBit i <;> cases hd : d0.testBit i <;> cases hm : m0.testBit i <;>
        simp [htm, hd] at hBit ⊢

/-- Round-trip completeness: a canonically encoded RSA-PSS-SHA256 block passes `pssVerifyOk`. -/
theorem pss_encode_verify_roundtrip
    (H : List Nat -> List Nat) (MGF1 : List Nat -> Nat -> List Nat)
    (unused dbLen : Nat) (msg salt : List Nat)
    (hUnusedLo : 1 <= unused) (hUnusedHi : unused <= 8)
    (hDbLen : 33 < dbLen)
    (hSaltLen : salt.length = 32)
    (hHLen : (H (List.replicate 8 0 ++ H msg ++ salt)).length = 32)
    (hMgfLen : (MGF1 (H (List.replicate 8 0 ++ H msg ++ salt)) dbLen).length = dbLen) :
    let topMask := 255 >>> unused
    let h := H (List.replicate 8 0 ++ H msg ++ salt)
    let db := List.replicate (dbLen - 32 - 1) 0 ++ 1 :: salt
    let maskedDB := clearTopByte topMask (xorBytes db (MGF1 h dbLen))
    pssVerifyOk H MGF1 unused msg (maskedDB ++ h ++ [188]) := by
  intro topMask h db maskedDB
  have hDbL : db.length = dbLen := by
    simp only [db, List.length_append, List.length_replicate, List.length_cons, hSaltLen]
    omega
  have hMaskL : maskedDB.length = dbLen := by
    have hXorL : (xorBytes db (MGF1 h dbLen)).length = dbLen := by
      rw [xorBytes_length db (MGF1 h dbLen) (hDbL.trans hMgfLen.symm), hDbL]
    cases hx : xorBytes db (MGF1 h dbLen) with
    | nil => simp [hx] at hXorL; omega
    | cons _ _ => simpa [maskedDB, clearTopByte, hx] using hXorL
  refine ⟨hUnusedLo, hUnusedHi, maskedDB, h, db, salt, ?_, hHLen, rfl, ?_, ?_, hSaltLen, ?_, rfl⟩
  · omega
  · cases hx : xorBytes db (MGF1 h dbLen) with
    | nil =>
      have hXorL : (xorBytes db (MGF1 h dbLen)).length = dbLen := by
        rw [xorBytes_length db (MGF1 h dbLen) (hDbL.trans hMgfLen.symm), hDbL]
      simp [hx] at hXorL; omega
    | cons x0 xrest =>
      simp only [maskedDB, hx, clearTopByte]
      apply Nat.eq_of_testBit_eq
      intro i
      simp only [Nat.testBit_and, Nat.testBit_xor, Nat.zero_testBit]
      have hTopLt : topMask < 256 := by
        have h : 255 >>> unused <= 255 := Nat.shiftRight_le 255 unused
        omega
      by_cases hi : i < 8
      · have h255 : (255 : Nat).testBit i = true := by
          have : i = 0 \/ i = 1 \/ i = 2 \/ i = 3 \/ i = 4 \/ i = 5 \/ i = 6 \/ i = 7 := by omega
          rcases this with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide
        cases htm : topMask.testBit i <;> simp [h255]
      · have hPow : 256 <= 2 ^ i := by
          have h8 : 2 ^ 8 <= 2 ^ i := Nat.pow_le_pow_right (by decide) (by omega)
          exact Nat.le_trans (by decide) h8
        have hTmZero : topMask.testBit i = false :=
          Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hTopLt hPow)
        simp [hTmZero]
  · rw [hMaskL]
    have hHeadClean : forall b rest, db = b :: rest -> (b &&& topMask) = b := by
      intro b rest hEq
      have hPos : 0 < dbLen - 32 - 1 := by omega
      cases hk : dbLen - 32 - 1 with
      | zero => omega
      | succ k =>
        simp only [db, hk, List.replicate_succ, List.cons_append] at hEq
        injection hEq with hb _
        subst hb
        simp
    exact (clearTopByte_xor_roundtrip topMask db (MGF1 h dbLen) (hDbL.trans hMgfLen.symm) hHeadClean).symm
  · rw [hMaskL]

end TlsAndAsn1Proofs

-- 100% #print axioms audit for every theorem in TlsAndAsn1Proofs
#print axioms TlsAndAsn1Proofs.tlsRecordLimit_pos
#print axioms TlsAndAsn1Proofs.tlsRecordLimit_le_seqMax
#print axioms TlsAndAsn1Proofs.tlsNonce_injective
#print axioms TlsAndAsn1Proofs.tls_key_nonce_unique
#print axioms TlsAndAsn1Proofs.pairLt_irrefl
#print axioms TlsAndAsn1Proofs.pairLt_trans
#print axioms TlsAndAsn1Proofs.pairLt_ne
#print axioms TlsAndAsn1Proofs.tlsInit_inv
#print axioms TlsAndAsn1Proofs.tlsStep_preserves_inv
#print axioms TlsAndAsn1Proofs.tlsSteps_preserves_inv
#print axioms TlsAndAsn1Proofs.tls_reachable_nonce_unique_and_bounded
#print axioms TlsAndAsn1Proofs.tls_post_handoff_no_step
#print axioms TlsAndAsn1Proofs.tls_poisoned_permanent
#print axioms TlsAndAsn1Proofs.tls_limit_fail_closed
#print axioms TlsAndAsn1Proofs.tlsTrust_noStore_rejects
#print axioms TlsAndAsn1Proofs.tlsTrust_ca_requires_san
#print axioms TlsAndAsn1Proofs.tlsTrust_ca_requires_valid_chain
#print axioms TlsAndAsn1Proofs.tlsTrust_pin_requires_match
#print axioms TlsAndAsn1Proofs.tlsHs_dag_strict_monotone
#print axioms TlsAndAsn1Proofs.tlsHsInit_inv
#print axioms TlsAndAsn1Proofs.tlsHsStep_preserves_inv
#print axioms TlsAndAsn1Proofs.tlsHsSteps_preserves_inv
#print axioms TlsAndAsn1Proofs.tlsHs_appData_safety
#print axioms TlsAndAsn1Proofs.tlsHs_noTrustStore_fail_closed
#print axioms TlsAndAsn1Proofs.tlsHs_selected_suite_in_offered
#print axioms TlsAndAsn1Proofs.quicLimits_pos
#print axioms TlsAndAsn1Proofs.quicConfLimit_le_pnMax
#print axioms TlsAndAsn1Proofs.quic_initial_excluded_from_security
#print axioms TlsAndAsn1Proofs.quicNonce_injective
#print axioms TlsAndAsn1Proofs.quicInit_inv
#print axioms TlsAndAsn1Proofs.quicStep_preserves_inv
#print axioms TlsAndAsn1Proofs.quicSteps_preserves_inv
#print axioms TlsAndAsn1Proofs.quic_reachable_pn_unique_and_limits
#print axioms TlsAndAsn1Proofs.quic_retransmit_strictly_fresh
#print axioms TlsAndAsn1Proofs.quic_closed_terminal
#print axioms TlsAndAsn1Proofs.beVal_lt
#print axioms TlsAndAsn1Proofs.beVal_ge_of_head_pos
#print axioms TlsAndAsn1Proofs.beVal_injective_same_len
#print axioms TlsAndAsn1Proofs.beVal_minimal_injective
#print axioms TlsAndAsn1Proofs.derLen_reject_indefinite
#print axioms TlsAndAsn1Proofs.derLen_reject_reserved_ff
#print axioms TlsAndAsn1Proofs.derLen_reject_leading_zero
#print axioms TlsAndAsn1Proofs.derLen_reject_nonminimal_short
#print axioms TlsAndAsn1Proofs.derLen_canonical_unique
#print axioms TlsAndAsn1Proofs.derInt_reject_empty
#print axioms TlsAndAsn1Proofs.derInt_reject_redundant_zero
#print axioms TlsAndAsn1Proofs.derInt_reject_redundant_ff
#print axioms TlsAndAsn1Proofs.derIntVal_nonneg_bounds
#print axioms TlsAndAsn1Proofs.derIntVal_nonneg_lower
#print axioms TlsAndAsn1Proofs.derIntVal_neg_bounds
#print axioms TlsAndAsn1Proofs.derIntVal_neg_upper
#print axioms TlsAndAsn1Proofs.derInt_canonical_unique
#print axioms TlsAndAsn1Proofs.ff_run_zero_split_unique
#print axioms TlsAndAsn1Proofs.pkcs1v15_unique_parse
#print axioms TlsAndAsn1Proofs.pkcs1v15_min_length
#print axioms TlsAndAsn1Proofs.pkcs1v15_exact_ps_length
#print axioms TlsAndAsn1Proofs.zero_run_one_split_unique
#print axioms TlsAndAsn1Proofs.xorBytes_length
#print axioms TlsAndAsn1Proofs.xorBytes_involutive
#print axioms TlsAndAsn1Proofs.pss_reject_bad_trailer
#print axioms TlsAndAsn1Proofs.pss_reject_nonzero_top_bits
#print axioms TlsAndAsn1Proofs.pss_db_salt_unique
#print axioms TlsAndAsn1Proofs.clearTopByte_xor_roundtrip
#print axioms TlsAndAsn1Proofs.pss_encode_verify_roundtrip
