-- @alien-proof: design-spec
/-
  QuicTlsStateProofs: state-machine safety of the RFC 9001 Section 6 QUIC 1-RTT Key Update and Section 6.6 AEAD
  limits (lib/acr_quic_tx.aln `ku-unprotect-1rtt`, `ku-rotate-tx`, `ku-can-initiate`, `ku-inc-tx-pkts`, and
  lib/acr_quic.aln `on-1rtt-packet`, `commit-1rtt-ku`, `build-packet`, `api-key-update`), and of the TLS 1.3
  dual-hash key schedule, PSK suite binding, HelloRetryRequest transcript compression and the X25519MLKEM768
  hybrid key exchange (lib/acr_tls.aln `tls-server-retry`, lib/acr_tls_crypto.aln `tls-cipher-hash-len`,
  lib/acr_tls_psk.aln `tls-psk-select-loop`, lib/acr_tls_msg.aln / lib/crypto_mlkem.aln
  `x25519-mlkem768-*`). Init-only Lean 4 (no Mathlib, no Lake).

  What is proved:
  1. QUIC Key Update (`unprotect`, `on1rtt`). A key-phase commit (status 2, `updates + 1`, new read secret)
     happens only after AEAD authentication under the next-phase key succeeds, with the packet's key phase
     different from the current read phase, `pn >= first_rx_pn` and a 32-byte read secret
     (`unprotect_commit_iff`); the connection applies it only in state Established, with reserved bits
     `b0 &&& 0x18 = 0` and a non-duplicate packet number (`on1rtt_commit_requires`). An older packet
     (`pn < first_rx_pn`) never triggers an update and, with no retained previous read key, fails closed
     (`older_pn_no_update`, `older_pn_no_prev_fails`). Authentication failures change only `rx_fails`
     (`fail_preserves_keys`). `updates` is monotone and grows by at most one per packet; the invariant
     `rx_phase = updates mod 2` (with phase bits in {0, 1}) holds on every reachable state
     (`reachable_inv`). Key Update initiation (`buildPacket` limit path and `apiKeyUpdate`) requires the
     RFC 9001 6.2 guard `tx_phase = rx_phase` and `largest_acked >= first_tx_pn >= 0`, and right after a
     local update the guard is false until the peer answers (`rotate_blocks_reinit`).
  2. QUIC AEAD limits (RFC 9001 6.6). A packet is sealed only while `tx_pkts < conf_limit` for the current
     write key (`build_sealed_below_limit`); at the limit the endpoint either rotates (fresh key, counter 0)
     or closes with AEAD_LIMIT_REACHED (0x0f), and a closed connection seals nothing ever after
     (`closed_absorbing`, `closed_never_seals`). Along any run, the number of packets sealed under one key
     generation never exceeds `conf_limit` (`run_gen_count_le`). Once `rx_fails >= integ_limit` the
     connection is closed with code 0x0f (`integ_limit_closes`) and `rx_fails` is never reset by a Key
     Update (`unprotect_rx_fails_mono`).
  3. TLS 1.3 dual hash. `hashLen` maps 0x1301 / 0x1303 to 32 (SHA-256) and 0x1302 to 48 (SHA-384) and
     nothing else to 48 (`hashLen_48_iff`). Handshake and application secret derivation both thread the
     suite's hash and length through the abstract HKDF (`handshake_widths`, `application_widths`).
     A selected PSK ticket always has the chosen suite and so the
     chosen hash, and a ticket of the other hash is never selected (`psk_select_cipher`,
     `psk_cross_hash_rejected`); a failing binder aborts (`psk_bad_binder_abort`).
  4. HelloRetryRequest. The synthetic `message_hash` is `0xFE || u24(Hash.length) || Hash(CH1)`. The
     transcript `message_hash || HRR || CH2` with framed handshake messages determines CH1's digest, the
     HRR and CH2 (`hrr_transcript_inj_digest`); hence any transcript collision with distinct first
     ClientHellos is a collision of the hash (`hrr_collision_transfer`). Even after hashing the compressed
     transcript, different inputs imply a collision at the inner or outer hash (`hrr_digest_collision_transfer`). A compressed
     transcript never equals one that starts with a ClientHello (type 1) and the SHA-256 and SHA-384 forms
     never coincide (`hrr_no_downgrade_ch`, `hrr_hash_len_bound`). The server accepts CH2 only with the
     requested group share, the same session id and a still offered suite (`retry_accept_requires`).
  5. X25519MLKEM768 (0x11EC). Client shares are exactly 1216 bytes (1184 ek + 32), server shares exactly
     1120 bytes (1088 ct + 32), and every other size and an all-zero X25519 secret fail closed
     (`server_encaps_size`, `client_decaps_size`, `zero_x25519_rejected`). The combined secret
     `ss_mlkem || ss_x25519` (64 bytes) splits back into both halves, so an adversary that computes it
     computes each half (`combine_break_both`). Over any finite set of trial outcomes, the whole-secret
     guessing success count is bounded by the success count of each projected guess, even when the
     component secrets and adversary view are correlated (`hybrid_guess_count_bound`).

  This is a hand-written abstraction, not an extracted refinement. The QUIC sealing theorem covers the
  ordinary application-space `build-packet` path, not the separate migration probe or CONNECTION_CLOSE
  paths. AEAD open, header unmasking and the hash are oracles; counters are unbounded. The TLS proof
  models HKDF lengths and transcript framing, not the hash or TLS record implementation. The hybrid
  results concern exact guessing of the concatenation, not IND-CCA2 or pseudorandomness. A proof of
  those stronger properties needs a computational game and assumptions on the KDF and components.
-/

namespace QuicTlsStateProofs

/-! ## Part 1: RFC 9001 Section 6 QUIC 1-RTT Key Update -/

/-- `QKeyUp` of lib/acr_quic_tx.aln, with key material abstracted to generation counters. -/
structure KU where
  txPhase : Nat
  rxPhase : Nat
  updates : Nat
  firstTxPn : Int
  firstRxPn : Int
  hasPrev : Bool
  txPkts : Nat
  rxFails : Nat
  integLimit : Nat
  confLimit : Nat
  rxSecOk : Bool
  txSecOk : Bool
  rxGen : Nat
  txGen : Nat
  deriving Repr, DecidableEq

/-- One received 1-RTT packet: header unmask result, key-phase bit, packet number, first byte, and the AEAD
open oracle under the current, previous and next-phase read keys. -/
structure Pkt where
  unmaskOk : Bool
  kp : Nat
  pn : Int
  b0 : Nat
  authCur : Bool
  authPrev : Bool
  authNext : Bool
  deriving Repr, DecidableEq

/-- `KuOpenRes`: status 0 failure, 1 current/previous phase accepted, 2 key update committed. -/
structure Res where
  status : Nat
  ku : KU
  rotTx : Bool
  deriving Repr, DecidableEq

/-- `ku-fail`: count one authentication failure, touching nothing else. -/
def kuFail (k : KU) : Res := ⟨0, { k with rxFails := k.rxFails + 1 }, false⟩

/-- `ku-unprotect-1rtt`. -/
def unprotect (k : KU) (p : Pkt) : Res :=
  if !p.unmaskOk then kuFail k
  else if p.kp = k.rxPhase then
    if p.authCur then ⟨1, if p.pn < k.firstRxPn then { k with firstRxPn := p.pn } else k, false⟩ else kuFail k
  else if p.pn < k.firstRxPn then
    if k.hasPrev then (if p.authPrev then ⟨1, k, false⟩ else kuFail k) else kuFail k
  else if !k.rxSecOk then kuFail k
  else if p.authNext then
    ⟨2, { k with rxPhase := p.kp, updates := k.updates + 1, firstRxPn := p.pn, hasPrev := true,
                 rxGen := k.rxGen + 1 }, decide (k.txPhase ≠ p.kp)⟩
  else kuFail k

/-- `ku-can-initiate` (RFC 9001 6.2). -/
def canInitiate (k : KU) (largestAcked : Int) : Bool :=
  k.txSecOk && k.txPhase == k.rxPhase && decide (0 ≤ k.firstTxPn) && decide (k.firstTxPn ≤ largestAcked)

/-- `ku-rotate-tx`: next write secret and phase, new first PN, counter reset. -/
def rotateTx (k : KU) (nextPn : Int) : KU :=
  { k with txPhase := (k.txPhase + 1) % 2, firstTxPn := nextPn, txPkts := 0, txGen := k.txGen + 1 }

/-- `ku-inc-tx-pkts`. -/
def incTx (k : KU) : KU := { k with txPkts := k.txPkts + 1 }

/-- The connection fields the 1-RTT path reads: state (1 = Established), close code (0 = open), the key update
state, next packet number and largest acknowledged packet number of the application space. -/
structure Conn where
  state : Nat
  closed : Nat
  ku : KU
  nextPn : Int
  largestAcked : Int
  deriving Repr, DecidableEq

/-- `fail c code`: close the connection with an error code (0x0e KEY_UPDATE_ERROR, 0x0f AEAD_LIMIT_REACHED,
0x0a reserved bits); a closed connection is done. -/
def failC (c : Conn) (code : Nat) : Conn := { c with closed := code + 1 }

def reservedSet (b0 : Nat) : Bool := (b0 &&& 0x18) != 0

/-- `commit-1rtt-ku`: status 1 keeps the connection unless first_rx_pn moved; status 2 installs the new read
keys and answers a peer-initiated update with a local rotation. -/
def commit (c : Conn) (r : Res) : Conn :=
  if r.status = 1 then { c with ku := r.ku }
  else
    let c1 := { c with ku := r.ku }
    if r.rotTx then { c1 with ku := rotateTx c1.ku c1.nextPn } else c1

/-- `on-1rtt-packet`; `dup` is `quic-pn-window-dup` of the packet number. -/
def on1rtt (c : Conn) (p : Pkt) (dup : Bool) : Conn :=
  let r := unprotect c.ku p
  if r.status = 0 then
    let c1 := { c with ku := r.ku }
    if c1.ku.integLimit ≤ c1.ku.rxFails then failC c1 15 else c1
  else if r.status = 2 ∧ c.state ≠ 1 then failC c 14
  else if r.status = 2 ∧ reservedSet p.b0 then failC c 10
  else if r.status = 2 ∧ dup then c
  else commit c r

def isDone (c : Conn) : Bool := c.closed != 0

/-- `build-packet` for the application space: the RFC 9001 6.6 confidentiality limit check, then sealing
under the current write key. Returns the new connection and the write key generation used (none = dropped). -/
def buildPacket (c0 : Conn) : Conn × Option Nat :=
  let c := if isDone c0 then c0
    else if c0.ku.confLimit ≤ c0.ku.txPkts then
      (if canInitiate c0.ku c0.largestAcked then { c0 with ku := rotateTx c0.ku c0.nextPn } else failC c0 15)
    else c0
  if isDone c then (c, none)
  else ({ c with ku := incTx c.ku, nextPn := c.nextPn + 1 }, some c.ku.txGen)

/-- `api-key-update`. -/
def apiKeyUpdate (c : Conn) : Conn × Bool :=
  if c.state ≠ 1 ∨ !canInitiate c.ku c.largestAcked then (c, false)
  else ({ c with ku := rotateTx c.ku c.nextPn }, true)

/-! ### Authentication before commit -/

theorem unprotect_commit_iff (k : KU) (p : Pkt) :
    (unprotect k p).status = 2 ↔
      (p.unmaskOk = true ∧ p.kp ≠ k.rxPhase ∧ ¬ p.pn < k.firstRxPn ∧ k.rxSecOk = true ∧ p.authNext = true) := by
  unfold unprotect kuFail
  repeat' split
  all_goals simp_all

theorem unprotect_commit_auth (k : KU) (p : Pkt) (h : (unprotect k p).status = 2) : p.authNext = true :=
  ((unprotect_commit_iff k p).1 h).2.2.2.2

theorem unprotect_status_le (k : KU) (p : Pkt) : (unprotect k p).status ≤ 2 := by
  unfold unprotect kuFail
  repeat' split
  all_goals simp

theorem unprotect_accept_auth (k : KU) (p : Pkt) (h : (unprotect k p).status = 1) :
    p.unmaskOk = true ∧ ((p.kp = k.rxPhase ∧ p.authCur = true) ∨
      (p.kp ≠ k.rxPhase ∧ p.pn < k.firstRxPn ∧ k.hasPrev = true ∧ p.authPrev = true)) := by
  unfold unprotect kuFail at h
  cases hu : p.unmaskOk <;> cases hc : p.authCur <;> cases hp : p.authPrev <;> cases hh : k.hasPrev <;>
    cases hs : k.rxSecOk <;> cases ha : p.authNext <;>
    by_cases h1 : p.kp = k.rxPhase <;> by_cases h2 : p.pn < k.firstRxPn <;> simp_all

theorem unprotect_fail_iff_status0 (k : KU) (p : Pkt) :
    (unprotect k p).status = 0 → unprotect k p = kuFail k := by
  unfold unprotect kuFail
  repeat' split
  all_goals simp

theorem fail_preserves_keys (k : KU) :
    let r := kuFail k
    r.ku.rxPhase = k.rxPhase ∧ r.ku.txPhase = k.txPhase ∧ r.ku.updates = k.updates ∧ r.ku.rxGen = k.rxGen ∧
      r.ku.txGen = k.txGen ∧ r.ku.firstRxPn = k.firstRxPn ∧ r.ku.rxFails = k.rxFails + 1 ∧ r.rotTx = false := by
  simp [kuFail]

theorem on1rtt_commit_requires (c : Conn) (p : Pkt) (dup : Bool)
    (h : (on1rtt c p dup).ku.updates ≠ c.ku.updates) :
    c.state = 1 ∧ reservedSet p.b0 = false ∧ dup = false ∧ p.authNext = true ∧ p.unmaskOk = true ∧
      (on1rtt c p dup).closed = c.closed := by
  have hst : (unprotect c.ku p).status = 2 := by
    rcases Nat.lt_or_ge (unprotect c.ku p).status 2 with hl | hl
    · exfalso; apply h
      rcases Nat.lt_or_ge (unprotect c.ku p).status 1 with h0 | h1
      · have h0' : (unprotect c.ku p).status = 0 := by omega
        have hf := unprotect_fail_iff_status0 c.ku p h0'
        dsimp only [on1rtt]
        rw [hf]
        simp only [kuFail, failC, ite_true]
        by_cases hle : c.ku.integLimit ≤ c.ku.rxFails + 1 <;> simp [hle]
      · have h1' : (unprotect c.ku p).status = 1 := by omega
        dsimp only [on1rtt, commit]
        simp only [h1', show (1 : Nat) ≠ 0 from by decide, show (1 : Nat) ≠ 2 from by decide, false_and,
          ite_false, ite_true]
        unfold unprotect kuFail at h1' ⊢
        repeat' split
        all_goals simp_all
    · exact Nat.le_antisymm (unprotect_status_le _ _) hl
  have hc := (unprotect_commit_iff c.ku p).1 hst
  by_cases hs1 : c.state = 1
  · by_cases hr : reservedSet p.b0 = true
    · exfalso; apply h; unfold on1rtt failC; simp [hst, hs1, hr]
    · cases hd : dup
      · refine ⟨hs1, by simpa using hr, rfl, hc.2.2.2.2, hc.1, ?_⟩
        unfold on1rtt commit rotateTx; simp [hst, hs1, hr]; split <;> rfl
      · exfalso; apply h; unfold on1rtt; simp [hst, hs1, hr, hd]
  · exfalso; apply h; unfold on1rtt failC; simp [hst, hs1]

/-! ### Older packet numbers -/

theorem older_pn_no_update (k : KU) (p : Pkt) (h : p.pn < k.firstRxPn) : (unprotect k p).status ≠ 2 := by
  intro h2
  exact ((unprotect_commit_iff k p).1 h2).2.2.1 h

theorem older_pn_no_prev_fails (k : KU) (p : Pkt) (h : p.pn < k.firstRxPn) (hp : k.hasPrev = false)
    (hk : p.kp ≠ k.rxPhase) : unprotect k p = kuFail k := by
  unfold unprotect
  cases hu : p.unmaskOk <;> simp [hk, h, hp]

theorem older_pn_updates_unchanged (k : KU) (p : Pkt) (h : p.pn < k.firstRxPn) :
    (unprotect k p).ku.updates = k.updates ∧ (unprotect k p).ku.rxPhase = k.rxPhase ∧
      (unprotect k p).ku.rxGen = k.rxGen := by
  unfold unprotect kuFail
  repeat' split
  all_goals simp_all

theorem older_pn_conn_no_update (c : Conn) (p : Pkt) (dup : Bool) (h : p.pn < c.ku.firstRxPn) :
    (on1rtt c p dup).ku.updates = c.ku.updates := by
  have hu := (older_pn_updates_unchanged c.ku p h).1
  dsimp only [on1rtt, commit, failC, rotateTx]
  repeat' split
  all_goals simp_all

/-! ### Monotone counter and phase parity -/

theorem unprotect_updates_mono (k : KU) (p : Pkt) :
    k.updates ≤ (unprotect k p).ku.updates ∧ (unprotect k p).ku.updates ≤ k.updates + 1 := by
  unfold unprotect kuFail
  repeat' split
  all_goals simp_all

theorem unprotect_rx_fails_mono (k : KU) (p : Pkt) : k.rxFails ≤ (unprotect k p).ku.rxFails := by
  unfold unprotect kuFail
  repeat' split
  all_goals simp_all

theorem unprotect_limits_const (k : KU) (p : Pkt) :
    (unprotect k p).ku.integLimit = k.integLimit ∧ (unprotect k p).ku.confLimit = k.confLimit ∧
      (unprotect k p).ku.txPkts = k.txPkts ∧ (unprotect k p).ku.txPhase = k.txPhase := by
  unfold unprotect kuFail
  repeat' split
  all_goals simp_all

/-- The phase invariant of every reachable Key Update state. -/
def Inv (k : KU) : Prop := k.rxPhase = k.updates % 2 ∧ k.txPhase < 2

/-- The packet's key phase is the header bit `(b0 >> 2) & 1`, so it is 0 or 1. -/
def WellFormed (p : Pkt) : Prop := p.kp < 2

theorem unprotect_inv (k : KU) (p : Pkt) (hk : Inv k) (hp : WellFormed p) : Inv (unprotect k p).ku := by
  unfold Inv at *; unfold WellFormed at hp
  unfold unprotect kuFail
  repeat' split
  all_goals simp_all
  all_goals omega

theorem rotate_inv (k : KU) (n : Int) (hk : Inv k) : Inv (rotateTx k n) := by
  unfold Inv rotateTx at *; simp only; exact ⟨hk.1, Nat.mod_lt _ (by decide)⟩

theorem incTx_inv (k : KU) (hk : Inv k) : Inv (incTx k) := hk

theorem init_inv (k : KU) (h0 : k.rxPhase = 0) (h1 : k.txPhase = 0) (h2 : k.updates = 0) : Inv k := by
  unfold Inv; simp [h0, h1, h2]

theorem commit_phase_flip (k : KU) (p : Pkt) (hp : WellFormed p) (hk : Inv k)
    (h : (unprotect k p).status = 2) : (unprotect k p).ku.rxPhase = 1 - k.rxPhase := by
  have hc := (unprotect_commit_iff k p).1 h
  unfold WellFormed at hp; unfold Inv at hk
  have hr : k.rxPhase < 2 := by rw [hk.1]; exact Nat.mod_lt _ (by decide)
  unfold unprotect; simp [hc.1, hc.2.1, hc.2.2.1, hc.2.2.2.1, hc.2.2.2.2]; omega

/-! ### Initiation guard (RFC 9001 6.2) -/

theorem canInitiate_spec (k : KU) (la : Int) :
    canInitiate k la = true ↔
      (k.txSecOk = true ∧ k.txPhase = k.rxPhase ∧ 0 ≤ k.firstTxPn ∧ k.firstTxPn ≤ la) := by
  unfold canInitiate; simp [Bool.and_eq_true, beq_iff_eq, and_assoc]

theorem rotate_blocks_reinit (k : KU) (n la : Int) (hk : Inv k) (hs : canInitiate k la = true) :
    canInitiate (rotateTx k n) la = false := by
  have h := (canInitiate_spec k la).1 hs
  unfold Inv at hk
  cases hc : canInitiate (rotateTx k n) la
  · rfl
  · have h2 := (canInitiate_spec _ la).1 hc
    unfold rotateTx at h2; simp only at h2
    omega

theorem apiKeyUpdate_guard (c : Conn) (h : (apiKeyUpdate c).2 = true) :
    c.state = 1 ∧ c.ku.txPhase = c.ku.rxPhase ∧ 0 ≤ c.ku.firstTxPn ∧ c.ku.firstTxPn ≤ c.largestAcked := by
  unfold apiKeyUpdate at h
  split at h
  · simp at h
  · rename_i hn
    simp only [not_or, Bool.not_eq_true', Bool.not_eq_false] at hn
    have := (canInitiate_spec c.ku c.largestAcked).1 (by simpa using hn.2)
    exact ⟨Classical.byContradiction fun h' => hn.1 h', this.2.1, this.2.2.1, this.2.2.2⟩

theorem apiKeyUpdate_flips (c : Conn) (h : (apiKeyUpdate c).2 = true) :
    (apiKeyUpdate c).1.ku.txGen = c.ku.txGen + 1 ∧ (apiKeyUpdate c).1.ku.txPkts = 0 := by
  unfold apiKeyUpdate at h ⊢
  split at h
  · simp at h
  · rename_i hn
    rw [ite_eq_right hn]
    simp [rotateTx]

theorem build_rotate_guard (c : Conn) (hopen : isDone c = false) (hlim : c.ku.confLimit ≤ c.ku.txPkts)
    (hok : isDone (buildPacket c).1 = false) :
    canInitiate c.ku c.largestAcked = true ∧ (buildPacket c).1.ku.txGen = c.ku.txGen + 1 := by
  have hcl : c.closed = 0 := by simpa [isDone] using hopen
  cases hc : canInitiate c.ku c.largestAcked
  · simp [buildPacket, hlim, hc, failC, isDone, hcl] at hok
  · simp [buildPacket, hlim, hc, isDone, hcl, rotateTx, incTx]

/-! ### AEAD limits (RFC 9001 6.6) -/

theorem closed_absorbing (c : Conn) (p : Pkt) (dup : Bool) (h : isDone c = true) :
    isDone (on1rtt c p dup) = true := by
  dsimp only [on1rtt, commit, failC, rotateTx]
  repeat' split
  all_goals simp_all [isDone]

theorem closed_never_seals (c : Conn) (h : isDone c = true) : (buildPacket c).2 = none ∧ (buildPacket c).1 = c := by
  unfold buildPacket; simp [h]

theorem build_sealed_below_limit (c : Conn) (g : Nat) (h : (buildPacket c).2 = some g) (hc : 0 < c.ku.confLimit) :
    ∃ k : KU, k.txGen = g ∧ k.txPkts < k.confLimit ∧ (buildPacket c).1.ku = incTx k := by
  by_cases hd : isDone c = true
  · simp [buildPacket, hd] at h
  · have hd' : isDone c = false := by simpa using hd
    have hcl : c.closed = 0 := by simpa [isDone] using hd'
    by_cases hl : c.ku.confLimit ≤ c.ku.txPkts
    · cases hci : canInitiate c.ku c.largestAcked
      · simp [buildPacket, hl, hci, failC, isDone, hcl] at h
      · simp [buildPacket, hl, hci, isDone, hcl] at h ⊢
        exact ⟨rotateTx c.ku c.nextPn, h, by simp [rotateTx]; exact hc, rfl⟩
    · simp [buildPacket, hd', hl] at h ⊢
      exact ⟨c.ku, h, by omega, rfl⟩

theorem build_limit_no_guard_closes (c : Conn) (hopen : isDone c = false) (hlim : c.ku.confLimit ≤ c.ku.txPkts)
    (hg : canInitiate c.ku c.largestAcked = false) :
    (buildPacket c).2 = none ∧ (buildPacket c).1.closed = 16 := by
  have hcl : c.closed = 0 := by simpa [isDone] using hopen
  simp [buildPacket, hlim, hg, failC, isDone, hcl]

theorem integ_limit_closes (c : Conn) (p : Pkt) (dup : Bool) (_hopen : isDone c = false)
    (hs : (unprotect c.ku p).status = 0) (hl : c.ku.integLimit ≤ c.ku.rxFails + 1) :
    (on1rtt c p dup).closed = 16 := by
  have hf := unprotect_fail_iff_status0 c.ku p hs
  dsimp only [on1rtt]
  rw [hf]
  simp [kuFail, failC, hl]

theorem integ_below_limit_open (c : Conn) (p : Pkt) (dup : Bool) (hs : (unprotect c.ku p).status = 0)
    (hl : c.ku.rxFails + 1 < c.ku.integLimit) : (on1rtt c p dup).closed = c.closed := by
  have hf := unprotect_fail_iff_status0 c.ku p hs
  have hle : ¬ c.ku.integLimit ≤ c.ku.rxFails + 1 := by omega
  dsimp only [on1rtt]
  rw [hf]
  simp [kuFail, hle]

theorem key_update_keeps_rx_fails (k : KU) (p : Pkt) (h : (unprotect k p).status = 2) :
    (unprotect k p).ku.rxFails = k.rxFails := by
  have hc := (unprotect_commit_iff k p).1 h
  unfold unprotect; simp [hc.1, hc.2.1, hc.2.2.1, hc.2.2.2.1, hc.2.2.2.2]

/-! ### Packets sealed per key generation over a run -/

/-- Seal `n` packets in a row; returns the final connection and the generations used. -/
def run : Nat → Conn → Conn × List Nat
  | 0, c => (c, [])
  | n + 1, c =>
    let r := buildPacket c
    let rest := run n r.1
    (rest.1, (match r.2 with | some g => [g] | none => []) ++ rest.2)

/-- Remaining sealing budget for generation g: 0 for retired generations, `confLimit - txPkts` for the live
generation, and `confLimit` for future generations. -/
def budget (c : Conn) (g : Nat) : Nat :=
  if g < c.ku.txGen then 0 else if c.ku.txGen = g then c.ku.confLimit - c.ku.txPkts else c.ku.confLimit

theorem build_txGen_mono (c : Conn) : c.ku.txGen ≤ (buildPacket c).1.ku.txGen := by
  dsimp only [buildPacket]
  repeat' split
  all_goals simp_all [rotateTx, incTx, failC]

theorem build_confLimit_const (c : Conn) : (buildPacket c).1.ku.confLimit = c.ku.confLimit := by
  dsimp only [buildPacket]
  repeat' split
  all_goals simp_all [rotateTx, incTx, failC]

theorem run_txGen_mono (n : Nat) : ∀ c : Conn, c.ku.txGen ≤ (run n c).1.ku.txGen := by
  induction n with
  | zero => intro c; simp [run]
  | succ n ih => intro c; simp only [run]; exact Nat.le_trans (build_txGen_mono c) (ih _)

theorem run_gens_ge (n : Nat) : ∀ c : Conn, ∀ g ∈ (run n c).2, c.ku.txGen ≤ g := by
  induction n with
  | zero => intro c g h; simp [run] at h
  | succ n ih =>
    intro c g h
    simp only [run, List.mem_append] at h
    rcases h with h | h
    · cases hb : (buildPacket c).2 with
      | none => simp [hb] at h
      | some g' =>
        simp [hb] at h; subst h
        dsimp only [buildPacket] at hb
        repeat' split at hb
        all_goals simp_all [rotateTx, failC]
        all_goals omega
    · exact Nat.le_trans (build_txGen_mono c) (ih _ g h)

theorem build_count (c : Conn) (g : Nat) (hc : 0 < c.ku.confLimit) :
    ((match (buildPacket c).2 with | some g' => [g'] | none => []).count g) + budget (buildPacket c).1 g ≤
      budget c g := by
  by_cases hd : isDone c = true
  · simp [buildPacket, budget, hd]
  · have hd' : isDone c = false := by simpa using hd
    have hcl : c.closed = 0 := by simpa [isDone] using hd'
    by_cases hl : c.ku.confLimit ≤ c.ku.txPkts
    · cases hci : canInitiate c.ku c.largestAcked
      · simp [buildPacket, budget, hl, hci, failC, isDone, hcl]
      · simp only [buildPacket, budget, hl, hci, isDone, hcl, ite_true, ite_false, Bool.false_eq_true,
          bne_self_eq_false, rotateTx, incTx]
        by_cases hlt : g < c.ku.txGen
        · have hlt1 : g < c.ku.txGen + 1 := by omega
          have hne : c.ku.txGen + 1 ≠ g := by omega
          simp [hlt, hlt1, hne]
        · by_cases heq : c.ku.txGen = g
          · subst heq
            have hlt1 : c.ku.txGen < c.ku.txGen + 1 := by omega
            simp [hlt, hlt1]
          · by_cases heq1 : c.ku.txGen + 1 = g
            · subst heq1
              simp [hlt]
              omega
            · have hlt1 : ¬ g < c.ku.txGen + 1 := by omega
              simp [hlt, hlt1, heq, heq1]
    · simp only [buildPacket, budget, hd', hl, ite_false, Bool.false_eq_true, incTx]
      by_cases hlt : g < c.ku.txGen
      · have hne : c.ku.txGen ≠ g := by omega
        simp [hlt, hne]
      · by_cases heq : c.ku.txGen = g
        · subst heq; simp [hlt]; omega
        · simp [hlt, heq]

/-- Every run seals at most the remaining budget of generation g. -/
theorem run_count_le_budget (n : Nat) : ∀ c : Conn, 0 < c.ku.confLimit → ∀ g : Nat,
    ((run n c).2.count g) ≤ budget c g := by
  induction n with
  | zero => intro c _ g; simp [run]
  | succ n ih =>
    intro c hc g
    simp only [run, List.count_append]
    have hb := build_count c g hc
    have hcl := build_confLimit_const c
    have hrest := ih (buildPacket c).1 (by omega) g
    omega

/-- RFC 9001 6.6: along any run with positive confidentiality limit, at most `conf_limit` packets are sealed
under any one write key generation. -/
theorem run_gen_count_le (n : Nat) (c : Conn) (hc : 0 < c.ku.confLimit) (g : Nat) :
    ((run n c).2.count g) ≤ c.ku.confLimit := by
  have h := run_count_le_budget n c hc g
  unfold budget at h
  split at h
  · omega
  · split at h <;> omega

/-! ### Reachability -/

/-- Reachable Key Update states from a fresh `ku-init` state. -/
inductive Reach : KU → Prop
  | init (k : KU) : k.rxPhase = 0 → k.txPhase = 0 → k.updates = 0 → Reach k
  | recv (k : KU) (p : Pkt) : Reach k → WellFormed p → Reach (unprotect k p).ku
  | rotate (k : KU) (n : Int) : Reach k → Reach (rotateTx k n)
  | inc (k : KU) : Reach k → Reach (incTx k)

theorem reachable_inv (k : KU) (h : Reach k) : Inv k := by
  induction h with
  | init k h0 h1 h2 => exact init_inv k h0 h1 h2
  | recv k p _ hp ih => exact unprotect_inv k p ih hp
  | rotate k n _ ih => exact rotate_inv k n ih
  | inc k _ ih => exact incTx_inv k ih

theorem reachable_phase_parity (k : KU) (h : Reach k) : k.rxPhase = k.updates % 2 := (reachable_inv k h).1

theorem quic_witness :
    let k0 : KU := ⟨0, 0, 0, 0, 0, false, 0, 0, 3, 2, true, true, 0, 0⟩
    let p : Pkt := ⟨true, 1, 5, 0x44, false, false, true⟩
    let r := unprotect k0 p
    r.status = 2 ∧ r.ku.updates = 1 ∧ r.ku.rxPhase = 1 ∧ r.rotTx = true ∧
      (on1rtt ⟨1, 0, k0, 7, 3⟩ p false).ku.txPhase = 1 ∧
      (on1rtt ⟨1, 0, k0, 7, 3⟩ ⟨true, 1, 5, 0x5c, false, false, true⟩ false).closed = 11 ∧
      (on1rtt ⟨0, 0, k0, 7, 3⟩ p false).closed = 15 ∧
      (on1rtt ⟨1, 0, k0, 7, 3⟩ p true).ku.updates = 0 := by
  decide

/-! ## Part 2: TLS 1.3 dual hash, PSK suite binding -/

def TLS_AES_128_GCM_SHA256 : Nat := 0x1301
def TLS_AES_256_GCM_SHA384 : Nat := 0x1302
def TLS_CHACHA20_POLY1305_SHA256 : Nat := 0x1303

/-- `tls-cipher-hash-len`. -/
def hashLen (cipher : Nat) : Nat := if cipher = 0x1302 then 48 else 32

def supported (c : Nat) : Bool := c == 0x1301 || c == 0x1302 || c == 0x1303

theorem hashLen_1301 : hashLen TLS_AES_128_GCM_SHA256 = 32 := by decide
theorem hashLen_1302 : hashLen TLS_AES_256_GCM_SHA384 = 48 := by decide
theorem hashLen_1303 : hashLen TLS_CHACHA20_POLY1305_SHA256 = 32 := by decide

theorem hashLen_cases (c : Nat) : hashLen c = 32 ∨ hashLen c = 48 := by
  unfold hashLen; split <;> simp

theorem hashLen_48_iff (c : Nat) : hashLen c = 48 ↔ c = 0x1302 := by
  unfold hashLen; split <;> simp_all

theorem hashLen_supported_32 (c : Nat) (h : supported c = true) : hashLen c = 32 ↔ (c = 0x1301 ∨ c = 0x1303) := by
  unfold supported at h; unfold hashLen
  simp only [Bool.or_eq_true, beq_iff_eq] at h
  rcases h with (h | h) | h <;> subst h <;> decide

/-- Cipher selection determines the hash used by every HKDF call, not just the output length. -/
inductive Digest where
  | sha256 | sha384
  deriving DecidableEq

def suiteDigest (cipher : Nat) : Digest := if cipher = 0x1302 then .sha384 else .sha256

def digestWidth : Digest → Nat
  | .sha256 => 32
  | .sha384 => 48

theorem suite_digest_width (cipher : Nat) : digestWidth (suiteDigest cipher) = hashLen cipher := by
  unfold suiteDigest hashLen; split <;> rfl

/-- HKDF and the transcript hash are length-preserving interfaces at the requested widths. -/
structure ScheduleOps where
  transcriptHash : Digest → List Nat → List Nat
  hkdfExtract : Digest → List Nat → List Nat → List Nat
  hkdfExpand : Digest → List Nat → String → List Nat → Nat → List Nat
  hashWidth : ∀ d m, (transcriptHash d m).length = digestWidth d
  extractWidth : ∀ d salt ikm, (hkdfExtract d salt ikm).length = digestWidth d
  expandWidth : ∀ d prk label ctx n, (hkdfExpand d prk label ctx n).length = n

/-- `tls-psk-derive-hs-secrets`: handshake secret and the two handshake traffic secrets. -/
def hsSchedule (o : ScheduleOps) (suite : Nat) (psk shared transcript : List Nat) :
    List Nat × List Nat × List Nat :=
  let d := suiteDigest suite
  let width := digestWidth d
  let zero := List.replicate width 0
  let early := o.hkdfExtract d zero (if psk.isEmpty then zero else psk)
  let derived := o.hkdfExpand d early "derived" (o.transcriptHash d []) width
  let hs := o.hkdfExtract d derived shared
  let th := o.transcriptHash d transcript
  (hs, o.hkdfExpand d hs "c hs traffic" th width, o.hkdfExpand d hs "s hs traffic" th width)

/-- `tls13-derive-app-secrets`: master secret and the two application traffic secrets. -/
def appSchedule (o : ScheduleOps) (suite : Nat) (hs transcript : List Nat) :
    List Nat × List Nat × List Nat :=
  let d := suiteDigest suite
  let width := digestWidth d
  let derived := o.hkdfExpand d hs "derived" (o.transcriptHash d []) width
  let master := o.hkdfExtract d derived (List.replicate width 0)
  let th := o.transcriptHash d transcript
  (master, o.hkdfExpand d master "c ap traffic" th width, o.hkdfExpand d master "s ap traffic" th width)

theorem handshake_widths (o : ScheduleOps) (suite : Nat) (psk shared transcript : List Nat) :
    let (hs, c, s) := hsSchedule o suite psk shared transcript
    hs.length = hashLen suite ∧ c.length = hashLen suite ∧ s.length = hashLen suite := by
  simp only [hsSchedule, o.extractWidth, o.expandWidth, suite_digest_width, and_self]

theorem application_widths (o : ScheduleOps) (suite : Nat) (hs transcript : List Nat) :
    let (master, c, s) := appSchedule o suite hs transcript
    master.length = hashLen suite ∧ c.length = hashLen suite ∧ s.length = hashLen suite := by
  simp only [appSchedule, o.extractWidth, o.expandWidth, suite_digest_width, and_self]

theorem handshake_cross_hash_distinct (o : ScheduleOps) (a b : Nat) (h : hashLen a ≠ hashLen b)
    (psk shared tr psk' shared' tr' : List Nat) : hsSchedule o a psk shared tr ≠ hsSchedule o b psk' shared' tr' := by
  intro eq
  have ha := (handshake_widths o a psk shared tr).1
  have hb := (handshake_widths o b psk' shared' tr').1
  exact h (ha.symm.trans ((congrArg (fun s => s.1.length) eq).trans hb))

/-- A server ticket: suite, ALPN, whether the client certificate was present, age validity, binder check. -/
structure Ticket where
  cipher : Nat
  alpn : Nat
  hasPeer : Bool
  ageOk : Bool
  opens : Bool
  binderOk : Bool
  deriving Repr, DecidableEq

def usable (t : Ticket) (cipher alpn : Nat) (requireClient : Bool) : Bool :=
  t.opens && t.ageOk && t.cipher == cipher && t.alpn == alpn && (!requireClient || t.hasPeer)

/-- `tls-psk-select-loop`: index and ticket of the first usable identity, index -1 on a failed binder. -/
def pskSelect : List Ticket → Int → Nat → Nat → Bool → Option (Int × Ticket)
  | [], _, _, _, _ => none
  | t :: ts, idx, cipher, alpn, rc =>
    if usable t cipher alpn rc then (if t.binderOk then some (idx, t) else some (-1, t))
    else pskSelect ts (idx + 1) cipher alpn rc

theorem psk_select_cipher (ts : List Ticket) (idx : Int) (c a : Nat) (rc : Bool) (i : Int) (t : Ticket)
    (h : pskSelect ts idx c a rc = some (i, t)) : t.cipher = c ∧ t.alpn = a ∧ hashLen t.cipher = hashLen c := by
  induction ts generalizing idx with
  | nil => simp [pskSelect] at h
  | cons t0 ts ih =>
    unfold pskSelect at h
    split at h
    · rename_i hu
      unfold usable at hu
      simp only [Bool.and_eq_true, beq_iff_eq] at hu
      split at h <;> (simp at h; obtain ⟨_, rfl⟩ := h; exact ⟨hu.1.1.2, hu.1.2, by rw [hu.1.1.2]⟩)
    · exact ih _ h

theorem psk_cross_hash_rejected (ts : List Ticket) (idx : Int) (c a : Nat) (rc : Bool) (i : Int) (t : Ticket)
    (h : pskSelect ts idx c a rc = some (i, t)) : ¬ hashLen t.cipher ≠ hashLen c :=
  fun hn => hn (psk_select_cipher ts idx c a rc i t h).2.2

theorem psk_cross_hash_never_selected (ts : List Ticket) (c a : Nat) (rc : Bool)
    (hall : ∀ t ∈ ts, hashLen t.cipher ≠ hashLen c) : pskSelect ts 0 c a rc = none := by
  suffices ∀ idx, pskSelect ts idx c a rc = none from this 0
  induction ts with
  | nil => intro idx; rfl
  | cons t0 ts ih =>
    intro idx
    unfold pskSelect
    have h0 := hall t0 (List.mem_cons_self ..)
    have hu : usable t0 c a rc = false := by
      unfold usable
      cases hc : (t0.cipher == c)
      · simp
      · simp only [beq_iff_eq] at hc; exact absurd (by rw [hc]) h0
    simp only [hu, Bool.false_eq_true, ite_false]
    exact ih (fun t ht => hall t (List.mem_cons_of_mem _ ht)) _

theorem psk_bad_binder_abort (ts : List Ticket) (idx : Int) (c a : Nat) (rc : Bool) (i : Int) (t : Ticket)
    (hidx : 0 ≤ idx) (h : pskSelect ts idx c a rc = some (i, t)) : i < 0 ↔ t.binderOk = false := by
  induction ts generalizing idx with
  | nil => simp [pskSelect] at h
  | cons t0 ts ih =>
    unfold pskSelect at h
    split at h
    · split at h
      · rename_i hb; simp at h; obtain ⟨rfl, rfl⟩ := h; simp [hb]; omega
      · rename_i hb; simp at h; obtain ⟨rfl, rfl⟩ := h; simp at hb; simp [hb]
    · exact ih (idx + 1) (by omega) h

theorem psk_select_index_ok (ts : List Ticket) (idx : Int) (c a : Nat) (rc : Bool) (i : Int) (t : Ticket)
    (h : pskSelect ts idx c a rc = some (i, t)) (hb : t.binderOk = true) : idx ≤ i ∧ i < idx + ts.length := by
  induction ts generalizing idx with
  | nil => simp [pskSelect] at h
  | cons t0 ts ih =>
    unfold pskSelect at h
    split at h
    · split at h
      · simp at h; obtain ⟨rfl, rfl⟩ := h; simp; omega
      · simp at h; obtain ⟨rfl, rfl⟩ := h; simp_all
    · have := ih (idx + 1) h; simp; omega

/-! ## Part 3: HelloRetryRequest transcript compression -/

/-- 24-bit big-endian length. -/
def u24 (n : Nat) : List Nat := [n / 65536 % 256, n / 256 % 256, n % 256]

/-- `message_hash` (RFC 8446 4.4.1): `0xFE || u24(Hash.length) || Hash(CH1)`. -/
def messageHash (H : List Nat → List Nat) (hl : Nat) (ch1 : List Nat) : List Nat := 254 :: u24 hl ++ H ch1

/-- A framed handshake message: type byte, u24 body length, body. -/
def frame (ty : Nat) (body : List Nat) : List Nat := ty :: u24 body.length ++ body

/-- The server's transcript after HRR: `message_hash || HRR || CH2` (HRR type 2, ClientHello type 1). -/
def hrrTranscript (H : List Nat → List Nat) (hl : Nat) (ch1 hrr ch2 : List Nat) : List Nat :=
  messageHash H hl ch1 ++ frame 2 hrr ++ frame 1 ch2

/-- Digests of the hash have the declared length. -/
def HashLen (H : List Nat → List Nat) (hl : Nat) : Prop := ∀ m, (H m).length = hl

theorem u24_length (n : Nat) : (u24 n).length = 3 := rfl

theorem u24_inj (a b : Nat) (ha : a < 2 ^ 24) (hb : b < 2 ^ 24) (h : u24 a = u24 b) : a = b := by
  unfold u24 at h
  simp only [List.cons.injEq, and_true] at h
  omega

theorem messageHash_length (H : List Nat → List Nat) (hl : Nat) (ch1 : List Nat) (hH : HashLen H hl) :
    (messageHash H hl ch1).length = 4 + hl := by
  simp [messageHash, u24, hH ch1]; omega

theorem messageHash_header (H : List Nat → List Nat) (hl : Nat) (ch1 : List Nat) :
    (messageHash H hl ch1).take 4 = 254 :: u24 hl ∧ (messageHash H hl ch1).head? = some 254 := by
  simp [messageHash, u24]

theorem append_inj_len {α : Type} (a b c d : List α) (h : a ++ b = c ++ d) (hl : a.length = c.length) :
    a = c ∧ b = d := List.append_inj h hl

theorem frame_inj (t1 t2 : Nat) (b1 b2 r1 r2 : List Nat) (hb1 : b1.length < 2 ^ 24) (hb2 : b2.length < 2 ^ 24)
    (h : frame t1 b1 ++ r1 = frame t2 b2 ++ r2) : t1 = t2 ∧ b1 = b2 ∧ r1 = r2 := by
  unfold frame at h
  simp only [List.cons_append, List.cons.injEq, List.append_assoc] at h
  obtain ⟨ht, h⟩ := h
  have hu := List.append_inj h rfl
  have hlen := u24_inj _ _ hb1 hb2 hu.1
  have hr := List.append_inj hu.2 hlen
  exact ⟨ht, hr.1, hr.2⟩

theorem hrr_transcript_inj_digest (H : List Nat → List Nat) (hl : Nat) (hH : HashLen H hl)
    (ch1 hrr ch2 ch1' hrr' ch2' : List Nat)
    (h1 : hrr.length < 2 ^ 24) (h2 : ch2.length < 2 ^ 24) (h1' : hrr'.length < 2 ^ 24) (h2' : ch2'.length < 2 ^ 24)
    (h : hrrTranscript H hl ch1 hrr ch2 = hrrTranscript H hl ch1' hrr' ch2') :
    H ch1 = H ch1' ∧ hrr = hrr' ∧ ch2 = ch2' := by
  unfold hrrTranscript at h
  simp only [List.append_assoc] at h
  have hm := List.append_inj h (by rw [messageHash_length H hl ch1 hH, messageHash_length H hl ch1' hH])
  have hd : H ch1 = H ch1' := by
    have := hm.1; unfold messageHash at this
    simp only [List.cons_append, List.cons.injEq, true_and] at this
    exact List.append_cancel_left this
  have hf := frame_inj 2 2 hrr hrr' _ _ h1 h1' hm.2
  have hc := frame_inj 1 1 ch2 ch2' [] [] h2 h2' (by simpa using hf.2.2)
  exact ⟨hd, hf.2.1, hc.2.1⟩

/-- Any transcript collision with distinct first ClientHellos is a collision of the hash. -/
theorem hrr_collision_transfer (H : List Nat → List Nat) (hl : Nat) (hH : HashLen H hl)
    (ch1 hrr ch2 ch1' hrr' ch2' : List Nat)
    (h1 : hrr.length < 2 ^ 24) (h2 : ch2.length < 2 ^ 24) (h1' : hrr'.length < 2 ^ 24) (h2' : ch2'.length < 2 ^ 24)
    (h : hrrTranscript H hl ch1 hrr ch2 = hrrTranscript H hl ch1' hrr' ch2') (hne : ch1 ≠ ch1') :
    ∃ m m', m ≠ m' ∧ H m = H m' :=
  ⟨ch1, ch1', hne, (hrr_transcript_inj_digest H hl hH _ _ _ _ _ _ h1 h2 h1' h2' h).1⟩

/-- Unless these two CH1 candidates collide, equal framed transcripts bind all three messages. -/
theorem hrr_transcript_binds (H : List Nat → List Nat) (hl : Nat) (hH : HashLen H hl)
    (ch1 hrr ch2 ch1' hrr' ch2' : List Nat) (hinj : H ch1 = H ch1' → ch1 = ch1')
    (h1 : hrr.length < 2 ^ 24) (h2 : ch2.length < 2 ^ 24) (h1' : hrr'.length < 2 ^ 24) (h2' : ch2'.length < 2 ^ 24)
    (h : hrrTranscript H hl ch1 hrr ch2 = hrrTranscript H hl ch1' hrr' ch2') :
    ch1 = ch1' ∧ hrr = hrr' ∧ ch2 = ch2' := by
  have := hrr_transcript_inj_digest H hl hH _ _ _ _ _ _ h1 h2 h1' h2' h
  exact ⟨hinj this.1, this.2.1, this.2.2⟩

/-- Equal Finished transcript digests of distinct triples give an inner or outer hash collision. -/
theorem hrr_digest_collision_transfer (H : List Nat → List Nat) (hl : Nat) (hH : HashLen H hl)
    (ch1 hrr ch2 ch1' hrr' ch2' : List Nat)
    (h1 : hrr.length < 2 ^ 24) (h2 : ch2.length < 2 ^ 24) (h1' : hrr'.length < 2 ^ 24) (h2' : ch2'.length < 2 ^ 24)
    (hne : (ch1, hrr, ch2) ≠ (ch1', hrr', ch2'))
    (h : H (hrrTranscript H hl ch1 hrr ch2) = H (hrrTranscript H hl ch1' hrr' ch2')) :
    ∃ m m', m ≠ m' ∧ H m = H m' := by
  by_cases ht : hrrTranscript H hl ch1 hrr ch2 = hrrTranscript H hl ch1' hrr' ch2'
  · obtain ⟨hd, rfl, rfl⟩ := hrr_transcript_inj_digest H hl hH _ _ _ _ _ _ h1 h2 h1' h2' ht
    exact ⟨ch1, ch1', fun e => hne (by rw [e]), hd⟩
  · exact ⟨_, _, ht, h⟩

/-- A compressed HRR transcript never equals a transcript that starts with a ClientHello frame. -/
theorem hrr_no_downgrade_ch (H : List Nat → List Nat) (hl : Nat) (ch1 hrr ch2 body rest : List Nat) :
    hrrTranscript H hl ch1 hrr ch2 ≠ frame 1 body ++ rest := by
  unfold hrrTranscript messageHash frame
  simp

/-- The message_hash header records the hash length, so SHA-256 and SHA-384 compressions never coincide. -/
theorem hrr_hash_len_bound (H H' : List Nat → List Nat) (ch1 hrr ch2 ch1' hrr' ch2' : List Nat) :
    hrrTranscript H 32 ch1 hrr ch2 ≠ hrrTranscript H' 48 ch1' hrr' ch2' := by
  unfold hrrTranscript messageHash
  simp [u24]

theorem hrr_suite_hash_len (c : Nat) : (u24 (hashLen c)) = [0, 0, hashLen c] := by
  rcases hashLen_cases c with h | h <;> rw [h] <;> decide

/-- `tls-server-retry` acceptance of the second ClientHello. -/
structure Hello2 where
  shares : List (Nat × List Nat)
  sid : List Nat
  ciphers : List Nat
  pickOk : Bool
  deriving Repr, DecidableEq

/-- `tls-hello-share`: look up the HRR-selected group, with an empty sentinel on absence. -/
def retryShare (requested : Nat) (h : Hello2) : List Nat :=
  ((h.shares.find? (fun entry => entry.1 == requested)).map Prod.snd).getD []

def retryAccept (sid1 : List Nat) (cipher requested : Nat) (h : Hello2) : Bool :=
  !((retryShare requested h).isEmpty) && h.sid == sid1 && h.pickOk && h.ciphers.contains cipher

theorem retry_accept_requires (sid1 : List Nat) (cipher requested : Nat) (h : Hello2)
    (ha : retryAccept sid1 cipher requested h = true) :
    retryShare requested h ≠ [] ∧ h.sid = sid1 ∧ cipher ∈ h.ciphers := by
  unfold retryAccept at ha
  simp only [Bool.and_eq_true, beq_iff_eq, List.contains_iff_mem] at ha
  obtain ⟨⟨⟨hnonempty, hsid⟩, _⟩, hsuite⟩ := ha
  exact ⟨fun empty => by simp [empty] at hnonempty, hsid, hsuite⟩

theorem retry_reject_cipher_drop (sid1 : List Nat) (cipher requested : Nat) (h : Hello2) (hc : cipher ∉ h.ciphers) :
    retryAccept sid1 cipher requested h = false := by
  unfold retryAccept
  have hc' : h.ciphers.contains cipher = false := by
    cases hmem : h.ciphers.contains cipher
    · rfl
    · exact absurd (List.contains_iff_mem.1 hmem) hc
  rw [hc']
  simp

theorem retry_reject_missing_group (sid1 : List Nat) (cipher requested : Nat) (h : Hello2)
    (hnone : ∀ entry ∈ h.shares, entry.1 ≠ requested) : retryAccept sid1 cipher requested h = false := by
  have hfind : h.shares.find? (fun entry => entry.1 == requested) = none := by
    apply List.find?_eq_none.mpr
    intro entry hm
    simpa only [beq_iff_eq] using hnone entry hm
  simp [retryAccept, retryShare, hfind]

/-! ## Part 4: X25519MLKEM768 (0x11EC) -/

def X25519MLKEM768 : Nat := 0x11EC

theorem group_id : X25519MLKEM768 = 4588 := rfl

/-- `x25519` with RFC 7748 all-zero shared secret rejection. -/
def x25519Checked (dh : List Nat → List Nat → List Nat) (sk pk : List Nat) : Option (List Nat) :=
  let s := dh sk pk
  if s.all (· == 0) then none else some s

/-- `x25519-mlkem768-server-encaps`: share = ek (1184) || X25519 pk (32). -/
def serverEncaps (encaps : List Nat → Option (List Nat × List Nat)) (dh : List Nat → List Nat → List Nat)
    (xpk : List Nat) (share sk : List Nat) : Option (List Nat × List Nat) :=
  if share.length ≠ 1216 then none
  else match encaps (share.take 1184) with
    | none => none
    | some (ct, ssk) =>
      match x25519Checked dh sk (share.drop 1184) with
      | none => none
      | some ssx => some (ct ++ xpk, ssk ++ ssx)

/-- `x25519-mlkem768-client-decaps`: share = ct (1088) || X25519 pk (32). -/
def clientDecaps (decaps : List Nat → Option (List Nat)) (dh : List Nat → List Nat → List Nat)
    (share sk : List Nat) : Option (List Nat) :=
  if share.length ≠ 1120 then none
  else match decaps (share.take 1088) with
    | none => none
    | some ssk => (x25519Checked dh sk (share.drop 1088)).map (ssk ++ ·)

theorem share_sizes : 1184 + 32 = 1216 ∧ 1088 + 32 = 1120 ∧ 32 + 32 = 64 := by decide

theorem server_encaps_size (e : List Nat → Option (List Nat × List Nat)) (dh : List Nat → List Nat → List Nat)
    (xpk share sk : List Nat) (h : share.length ≠ 1216) : serverEncaps e dh xpk share sk = none := by
  unfold serverEncaps; simp [h]

theorem client_decaps_size (d : List Nat → Option (List Nat)) (dh : List Nat → List Nat → List Nat) (share sk : List Nat)
    (h : share.length ≠ 1120) : clientDecaps d dh share sk = none := by
  unfold clientDecaps; simp [h]

theorem zero_x25519_rejected (dh : List Nat → List Nat → List Nat) (sk pk : List Nat)
    (h : ∀ x ∈ dh sk pk, x = 0) : x25519Checked dh sk pk = none := by
  unfold x25519Checked
  have : (dh sk pk).all (· == 0) = true := by
    rw [List.all_eq_true]; intro x hx; simp [h x hx]
  simp [this]

theorem x25519Checked_nonzero (dh : List Nat → List Nat → List Nat) (sk pk s : List Nat)
    (h : x25519Checked dh sk pk = some s) : ∃ x ∈ s, x ≠ 0 := by
  dsimp only [x25519Checked] at h
  split at h
  · simp at h
  · rename_i hn
    simp at h; subst h
    exact Classical.byContradiction fun hne =>
      hn (List.all_eq_true.2 fun x hx => by
        simp only [beq_iff_eq]
        exact Classical.byContradiction fun hx0 => hne ⟨x, hx, hx0⟩)

theorem client_decaps_zero_rejected (d : List Nat → Option (List Nat)) (dh : List Nat → List Nat → List Nat)
    (share sk : List Nat) (h : ∀ x ∈ dh sk (share.drop 1088), x = 0) : clientDecaps d dh share sk = none := by
  unfold clientDecaps
  rw [zero_x25519_rejected dh sk _ h]
  split <;> cases d (share.take 1088) <;> rfl

theorem server_encaps_zero_rejected (e : List Nat → Option (List Nat × List Nat)) (dh : List Nat → List Nat → List Nat)
    (xpk share sk : List Nat) (h : ∀ x ∈ dh sk (share.drop 1184), x = 0) : serverEncaps e dh xpk share sk = none := by
  unfold serverEncaps
  rw [zero_x25519_rejected dh sk _ h]
  split <;> cases e (share.take 1184) <;> rfl

/-- HRR lookup only selects the share. The selected hybrid share must still pass KEM validation. -/
def hybridRetry (sid1 : List Nat) (suite : Nat) (hello : Hello2)
    (e : List Nat → Option (List Nat × List Nat)) (dh : List Nat → List Nat → List Nat) (xpk sk : List Nat) :
    Option (List Nat × List Nat) :=
  if retryAccept sid1 suite X25519MLKEM768 hello then
    serverEncaps e dh xpk (retryShare X25519MLKEM768 hello) sk
  else none

theorem hybrid_retry_wrong_size (sid1 : List Nat) (suite : Nat) (hello : Hello2)
    (e : List Nat → Option (List Nat × List Nat)) (dh : List Nat → List Nat → List Nat) (xpk sk : List Nat)
    (h : (retryShare X25519MLKEM768 hello).length ≠ 1216) : hybridRetry sid1 suite hello e dh xpk sk = none := by
  unfold hybridRetry
  rw [server_encaps_size e dh xpk _ sk h]
  split <;> rfl

theorem server_encaps_ok_sizes (e : List Nat → Option (List Nat × List Nat)) (dh : List Nat → List Nat → List Nat)
    (xpk share sk ct ss : List Nat) (h : serverEncaps e dh xpk share sk = some (ct, ss)) :
    share.length = 1216 ∧ ∃ ctk ssk ssx, ct = ctk ++ xpk ∧ ss = ssk ++ ssx ∧ (∃ x ∈ ssx, x ≠ 0) := by
  unfold serverEncaps at h
  split at h
  · simp at h
  · rename_i hl
    refine ⟨by omega, ?_⟩
    split at h
    · simp at h
    · rename_i ctk ssk _
      split at h
      · simp at h
      · rename_i ssx hx
        simp at h
        exact ⟨ctk, ssk, ssx, h.1.symm, h.2.symm, x25519Checked_nonzero dh sk _ ssx hx⟩

/-- The hybrid combiner: `ss_mlkem768 || ss_x25519`. -/
def combine (k x : List Nat) : List Nat := k ++ x

theorem combine_length (k x : List Nat) (hk : k.length = 32) (hx : x.length = 32) : (combine k x).length = 64 := by
  simp [combine, hk, hx]

theorem combine_split (k x : List Nat) (hk : k.length = 32) :
    (combine k x).take 32 = k ∧ (combine k x).drop 32 = x := by
  unfold combine; constructor
  · rw [List.take_append_of_le_length (by omega), List.take_of_length_le (by omega)]
  · rw [List.drop_append_of_le_length (by omega), List.drop_of_length_le (by omega)]; rfl

theorem combine_inj (k x k' x' : List Nat) (hk : k.length = 32) (hk' : k'.length = 32)
    (h : combine k x = combine k' x') : k = k' ∧ x = x' := List.append_inj h (by rw [hk, hk'])

/-- An adversary computing the combined secret from its view computes each half. -/
theorem combine_break_both {V : Type} (k x : List Nat) (hk : k.length = 32) (v : V) (B : V → List Nat)
    (h : B v = combine k x) : (fun w => (B w).take 32) v = k ∧ (fun w => (B w).drop 32) v = x := by
  simp only [h]; exact combine_split k x hk

/-- A per-trial success implication gives the same inequality for counts in any list of trials. -/
private theorem filter_count_le {W : Type} (trials : List W) (p q : W → Bool)
    (h : ∀ w, p w = true → q w = true) : (trials.filter p).length ≤ (trials.filter q).length := by
  induction trials with
  | nil => simp
  | cons w ws ih =>
    cases hp : p w <;> cases hq : q w <;> simp_all <;> omega

/-- Each projected guess succeeds at least as often as the joint guess. For a uniform finite
sample this bounds the joint guessing probability by either component's guessing probability. -/
theorem hybrid_guess_count_bound {W V : Type} (trials : List W) (view : W → V)
    (k x : W → List Nat) (hk : ∀ w, (k w).length = 32) (guess : V → List Nat) :
    let both := (trials.filter (fun w => decide (guess (view w) = combine (k w) (x w)))).length
    both ≤ (trials.filter (fun w => decide ((guess (view w)).take 32 = k w))).length ∧
    both ≤ (trials.filter (fun w => decide ((guess (view w)).drop 32 = x w))).length := by
  constructor
  · apply filter_count_le
    intro w h
    exact decide_eq_true ((combine_break_both (k w) (x w) (hk w) (view w) guess (of_decide_eq_true h)).1)
  · apply filter_count_le
    intro w h
    exact decide_eq_true ((combine_break_both (k w) (x w) (hk w) (view w) guess (of_decide_eq_true h)).2)

theorem count_le_one_of_inj {α β : Type} [DecidableEq β] (f : α → β) (hf : ∀ a b, f a = f b → a = b)
    (S : List α) (hS : S.Nodup) (y : β) : (S.filter (fun a => decide (f a = y))).length ≤ 1 := by
  induction S with
  | nil => simp
  | cons a S ih =>
    rw [List.nodup_cons] at hS
    simp only [List.filter_cons]
    split
    · rename_i ha
      have h0 : S.filter (fun b => decide (f b = y)) = [] := by
        rw [List.filter_eq_nil_iff]
        intro b hb hfb
        have : f b = f a := by simp at ha hfb; rw [ha, hfb]
        exact hS.1 (hf b a this ▸ hb)
      simp [h0]
    · exact ih hS.2

/-- Guessing bound: for a duplicate-free candidate set of ML-KEM secrets and a fixed X25519 secret, a single
combined-secret guess matches at most one candidate (min-entropy of the ML-KEM half is preserved). -/
theorem hybrid_guess_le_one_mlkem (S : List (List Nat)) (hS : S.Nodup) (hl : ∀ k ∈ S, k.length = 32)
    (x g : List Nat) : (S.filter (fun k => decide (combine k x = g))).length ≤ 1 := by
  induction S with
  | nil => simp
  | cons a S ih =>
    rw [List.nodup_cons] at hS
    simp only [List.filter_cons]
    split
    · rename_i ha
      have h0 : S.filter (fun b => decide (combine b x = g)) = [] := by
        rw [List.filter_eq_nil_iff]
        intro b hb hfb
        have heq : combine b x = combine a x := by simp at ha hfb; rw [ha, hfb]
        have hba := (combine_inj b x a x (hl b (List.mem_cons_of_mem _ hb)) (hl a (List.mem_cons_self ..)) heq).1
        exact hS.1 (hba ▸ hb)
      simp [h0]
    · exact ih hS.2 (fun k hk => hl k (List.mem_cons_of_mem _ hk))

/-- Guessing bound for the X25519 half with the ML-KEM secret fixed. -/
theorem hybrid_guess_le_one_x25519 (S : List (List Nat)) (hS : S.Nodup) (k g : List Nat) :
    (S.filter (fun x => decide (combine k x = g))).length ≤ 1 :=
  count_le_one_of_inj (fun x => combine k x) (fun _ _ h => List.append_cancel_left h) S hS g

theorem hybrid_witness :
    combine (List.replicate 32 1) (List.replicate 32 2) = List.replicate 32 1 ++ List.replicate 32 2 ∧
      (combine (List.replicate 32 1) (List.replicate 32 2)).length = 64 ∧
      x25519Checked (fun _ _ => List.replicate 32 0) [] [] = none ∧
      x25519Checked (fun _ _ => 7 :: List.replicate 31 0) [] [] = some (7 :: List.replicate 31 0) := by
  decide

#print axioms unprotect_commit_iff
#print axioms unprotect_commit_auth
#print axioms unprotect_status_le
#print axioms unprotect_accept_auth
#print axioms unprotect_fail_iff_status0
#print axioms fail_preserves_keys
#print axioms on1rtt_commit_requires
#print axioms older_pn_no_update
#print axioms older_pn_no_prev_fails
#print axioms older_pn_updates_unchanged
#print axioms older_pn_conn_no_update
#print axioms unprotect_updates_mono
#print axioms unprotect_rx_fails_mono
#print axioms unprotect_limits_const
#print axioms unprotect_inv
#print axioms rotate_inv
#print axioms incTx_inv
#print axioms init_inv
#print axioms commit_phase_flip
#print axioms canInitiate_spec
#print axioms rotate_blocks_reinit
#print axioms apiKeyUpdate_guard
#print axioms apiKeyUpdate_flips
#print axioms build_rotate_guard
#print axioms closed_absorbing
#print axioms closed_never_seals
#print axioms build_sealed_below_limit
#print axioms build_limit_no_guard_closes
#print axioms integ_limit_closes
#print axioms integ_below_limit_open
#print axioms key_update_keeps_rx_fails
#print axioms build_txGen_mono
#print axioms build_confLimit_const
#print axioms run_txGen_mono
#print axioms run_gens_ge
#print axioms build_count
#print axioms run_count_le_budget
#print axioms run_gen_count_le
#print axioms reachable_inv
#print axioms reachable_phase_parity
#print axioms quic_witness
#print axioms hashLen_1301
#print axioms hashLen_1302
#print axioms hashLen_1303
#print axioms hashLen_cases
#print axioms hashLen_48_iff
#print axioms hashLen_supported_32
#print axioms suite_digest_width
#print axioms handshake_widths
#print axioms application_widths
#print axioms handshake_cross_hash_distinct
#print axioms psk_select_cipher
#print axioms psk_cross_hash_rejected
#print axioms psk_cross_hash_never_selected
#print axioms psk_bad_binder_abort
#print axioms psk_select_index_ok
#print axioms u24_length
#print axioms u24_inj
#print axioms messageHash_length
#print axioms messageHash_header
#print axioms append_inj_len
#print axioms frame_inj
#print axioms hrr_transcript_inj_digest
#print axioms hrr_collision_transfer
#print axioms hrr_transcript_binds
#print axioms hrr_digest_collision_transfer
#print axioms hrr_no_downgrade_ch
#print axioms hrr_hash_len_bound
#print axioms hrr_suite_hash_len
#print axioms retry_accept_requires
#print axioms retry_reject_cipher_drop
#print axioms retry_reject_missing_group
#print axioms group_id
#print axioms share_sizes
#print axioms server_encaps_size
#print axioms client_decaps_size
#print axioms zero_x25519_rejected
#print axioms x25519Checked_nonzero
#print axioms client_decaps_zero_rejected
#print axioms server_encaps_zero_rejected
#print axioms hybrid_retry_wrong_size
#print axioms server_encaps_ok_sizes
#print axioms combine_length
#print axioms combine_split
#print axioms combine_inj
#print axioms combine_break_both
#print axioms hybrid_guess_count_bound
#print axioms count_le_one_of_inj
#print axioms hybrid_guess_le_one_mlkem
#print axioms hybrid_guess_le_one_x25519
#print axioms hybrid_witness

end QuicTlsStateProofs
