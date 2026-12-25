-- @alien-proof: extracted
import QuicKeyUpdateExtracted

/-
  Proofs about the production RFC 9001 Section 6.2 QUIC 1-RTT Key Update initiation guard
  (`sku-can-initiate-phase-ok`) mechanically extracted from shipped `lib/acr_quic_tx.aln`
  by `alien-lean --typed`.

  Scope:
  - Exact biconditional for phase parity (`tx-phase = rx-phase`), sent-packet floor
    (`0 <= first-tx-pn`), and acknowledgement before local key-update advance
    (`first-tx-pn <= largest-acked`) on `sku_can_initiate_phase_ok_typed` and raw `AVal`
    `sku_can_initiate_phase_ok` (with auto-generated `AlienNative` bridge in
    `QuicKeyUpdateExtracted.lean`).
  - Blocking of local key-update initiation before acknowledgement (`quic_sku_no_advance_before_ack`)
    and blocking of immediate re-initiation after a local TX phase flip
    (`quic_sku_phase_flip_blocks_reinit`).

  Out of scope: live SecretSlot handle/liveness checks (`sku-live-p`, `secret-slot-live-p` in
  `sku-can-initiate`), HKDF secret derivation, AEAD header/packet unprotect, and multi-packet
  connection traces (covered by `tests/acr/net/quic/t_w11d_quic_gso_qpack_ku.aln`).
-/

set_option linter.unusedSimpArgs false
set_option linter.unusedSectionVars false

namespace QuicKeyUpdateExtractedProof

open AlienPrelude
open QuicKeyUpdateExtracted

variable [AValModel]

private def Fix (n : Int) : Prop := -aFxHalf <= n /\ n < aFxHalf

private theorem fix_true {n : Int} (h : Fix n) : aIsFix n = true := by
  simpa only [aIsFix, decide_eq_true_eq, ge_iff_le, Fix] using h

private theorem wrap_eq {n : Int} (h : Fix n) : aFxWrap n = n := by
  unfold aFxWrap Fix at *
  change (if n % 2305843009213693952 >= 1152921504606846976 then
    n % 2305843009213693952 - 2305843009213693952 else n % 2305843009213693952) = n
  change -1152921504606846976 <= n /\ n < 1152921504606846976 at h
  split <;> omega

private theorem in61_true {n : Int} (h : aIsFix n = true) : aIn61 (AVal.int n) = true := by
  simp only [aIn61, aIsFix, aFxHalf, decide_eq_true_eq] at *
  omega

private theorem fx_eq {a b : Int} (ha : aIsFix a = true) (hb : aIsFix b = true) :
    aFxEq (AVal.int a) (AVal.int b) = aBool (decide (a = b)) := by
  simp only [aFxEq, ha, hb, Bool.and_self, ite_true]

/-- RFC 9001 Section 6.2 pure phase-parity, first-sent-PN, and acknowledgement gate for 1-RTT Key Update initiation. -/
theorem quic_sku_can_initiate_phase_ok_iff (txPhase rxPhase firstTxPn largestAcked : Int)
    (ht : Fix txPhase) (hr : Fix rxPhase) (hf : Fix firstTxPn) (hl : Fix largestAcked) :
    sku_can_initiate_phase_ok_typed txPhase rxPhase firstTxPn largestAcked = true <->
      (txPhase = rxPhase /\ 0 <= firstTxPn /\ firstTxPn <= largestAcked) := by
  have h0 : Fix 0 := by unfold Fix aFxHalf; omega
  simp only [sku_can_initiate_phase_ok_typed, wrap_eq ht, wrap_eq hr, wrap_eq hf, wrap_eq hl, wrap_eq h0,
    Bool.and_eq_true, decide_eq_true_eq, ge_iff_le]
  omega

/-- No local 1-RTT Key Update initiation before a packet in the current phase has been sent and acknowledged. -/
theorem quic_sku_no_advance_before_ack (txPhase rxPhase firstTxPn largestAcked : Int)
    (ht : Fix txPhase) (hr : Fix rxPhase) (hf : Fix firstTxPn) (hl : Fix largestAcked)
    (hno : largestAcked < firstTxPn \/ firstTxPn < 0) :
    sku_can_initiate_phase_ok_typed txPhase rxPhase firstTxPn largestAcked = false := by
  cases h : sku_can_initiate_phase_ok_typed txPhase rxPhase firstTxPn largestAcked with
  | false => rfl
  | true =>
    have hiff := (quic_sku_can_initiate_phase_ok_iff txPhase rxPhase firstTxPn largestAcked ht hr hf hl).mp h
    omega

/-- Rotating local TX phase (`txPhase = 1 - rxPhase`) blocks immediate re-initiation until RX commits the peer flip. -/
theorem quic_sku_phase_flip_blocks_reinit (rxPhase nextPn largestAcked : Int)
    (hr : rxPhase = 0 \/ rxPhase = 1) (hn : Fix nextPn) (hl : Fix largestAcked) :
    sku_can_initiate_phase_ok_typed (1 - rxPhase) rxPhase nextPn largestAcked = false := by
  have htx : Fix (1 - rxPhase) := by unfold Fix aFxHalf; omega
  have hrx : Fix rxPhase := by unfold Fix aFxHalf; omega
  cases h : sku_can_initiate_phase_ok_typed (1 - rxPhase) rxPhase nextPn largestAcked with
  | false => rfl
  | true =>
    have hiff := (quic_sku_can_initiate_phase_ok_iff (1 - rxPhase) rxPhase nextPn largestAcked htx hrx hn hl).mp h
    omega

/-- Direct AVal evaluator equivalence for live extracted `sku-can-initiate-phase-ok` on fixnum inputs. -/
theorem quic_sku_can_initiate_aval_iff (txPhase rxPhase firstTxPn largestAcked : Int)
    (ht : Fix txPhase) (hr : Fix rxPhase) (hf : Fix firstTxPn) (hl : Fix largestAcked) :
    sku_can_initiate_phase_ok (AVal.int txPhase) (AVal.int rxPhase) (AVal.int firstTxPn) (AVal.int largestAcked) = aTrue <->
      (txPhase = rxPhase /\ 0 <= firstTxPn /\ firstTxPn <= largestAcked) := by
  have h0 : aIsFix 0 = true := by decide
  have ht' := fix_true ht; have hr' := fix_true hr; have hf' := fix_true hf; have hl' := fix_true hl
  have hge0 : aFxGe (AVal.int firstTxPn) (AVal.int 0) = aBool (decide (firstTxPn >= 0)) := by
    simp only [aFxGe, hf', h0, Bool.and_self, ite_true]
  have hge1 : aFxGe (AVal.int largestAcked) (AVal.int firstTxPn) = aBool (decide (largestAcked >= firstTxPn)) := by
    simp only [aFxGe, hl', hf', Bool.and_self, ite_true]
  simp only [sku_can_initiate_phase_ok, aGuard, in61_true ht', in61_true hr', in61_true hf', in61_true hl', ite_true,
    fx_eq ht' hr', hge0, hge1, aTruth_aBool]
  by_cases heq : txPhase = rxPhase
  . by_cases hnn : firstTxPn >= 0
    . by_cases hack : largestAcked >= firstTxPn
      . simp [heq, hnn, hack, aBool, ge_iff_le]
      . simp [heq, hnn, hack, aBool, aTrue]
    . simp [heq, hnn, aTrue]
  . simp [heq, aTrue]

#print axioms quic_sku_can_initiate_phase_ok_iff
#print axioms quic_sku_no_advance_before_ack
#print axioms quic_sku_phase_flip_blocks_reinit
#print axioms quic_sku_can_initiate_aval_iff

end QuicKeyUpdateExtractedProof
