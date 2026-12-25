-- @alien-proof: extracted
-- @alien-extraction-check: bench/verify/app_bind/check-acr-extraction.aln
/- QUIC congestion, loss, amplification and packet-number rules proved over code extracted from
   `lib/acr_quic_wire.aln`.

   Shipped callers of the extracted functions:
   - `amp-ok-p`: `amp-ok` in `lib/acr_quic.aln`, asked before an unvalidated server flushes, closes or pads a packet,
     and `path-amp-ok` in `lib/acr_quic_cc.aln`, asked before every probe to a new address.
   - `can-send-p`: the 1-RTT and handshake flush in `lib/acr_quic.aln`.
   - `bif-release`: `cubic-on-ack`, `declare-lost`, `probe-space` and `discard-space`.
   - `loss-cwnd`, `mul-ratio`, `in-recovery-p`: `cubic-on-loss` and `cubic-on-ack` in `lib/acr_quic_cc.aln`.
   - `pkt-lost-p`: `lost-packets`. `loss-delay-ns`, `pto-ns`: `loss-delay`, `pto-period`.
   - `srtt-next`, `rttvar-next`: `rtt-update`, called by `cubic-rtt-update`.
   - `pn-encode-len`, `pn-decode`: packet protection and removal in `lib/acr_quic_crypto.aln`, and the exported
     `quic-pn-encode-len` and `quic-pn-decode`.
   - `window-end`: `flow-consume-credit`.
   - `fx-sat-add`, `fx-sat-sub`, `fx-sat-mul-pos`: deadlines, byte counters, stream totals and CUBIC growth in the four
     QUIC modules. The other arithmetic around them is not proved.
   `bench/verify/app_bind/live_callers.sexp` pins the expression each caller uses. The gate finds the callers in `lib/`
   and `examples/` itself, and fails when one is not listed or its text changes. That is an alarm for edits. It is no
   proof that a caller acts on the answer.

   Decisions made without these functions, so the theorems do not cover them:
   - `cc-on-ack` and `cc-on-loss` in `lib/acr_quic_wire.aln`, the NewReno rules, test the recovery period and release
     bytes inline. No shipped connection calls them.
   - The QUIC stack of AlienOS under `lib/os` is separate code.

   Not covered:
   - Actor scheduling, timers, datagram IO, loss and reordering on the network, and packet protection.
   - The effectful callers: which packets are in flight, and that every sent byte is counted.
   - The balanced tree of sent packets, ACK range handling and CUBIC growth between losses. The tree and the
     ranges are recursive or polymorphic code for which the extractor emits no native definition.
   - The older model `QuicH2Safety.lean` proves NewReno rules (halve on loss, 1200 * acked / cwnd growth).
     Shipped connections run CUBIC, so those theorems do not describe them. -/
import Init
import AlienPrelude
import AlienTypedPrelude
import AcrQuicRulesExtracted

namespace AcrQuicRulesProof

open AlienPrelude AlienTypedPrelude AcrQuicRulesExtracted

set_option linter.unusedSimpArgs false
set_option linter.unusedSectionVars false

/-- A 61-bit fixnum, the domain on which every extracted integer argument is guarded at run time. -/
abbrev Fix := alienInFix61I64

/-! ## Fixnum support -/

private theorem lit {n : Int} (h1 : -1152921504606846976 <= n) (h2 : n < 1152921504606846976) :
    (Int64.ofInt n).toInt = n := alien_i64_ofInt_toInt (by omega) (by omega)

private theorem fix_iff (x : Int64) :
    Fix x <-> (-1152921504606846976 <= x.toInt /\ x.toInt < 1152921504606846976) := by
  unfold Fix alienInFix61I64 alienInFix61 aFxHalf; omega

private theorem fixL {n : Int} (h1 : -1152921504606846976 <= n) (h2 : n < 1152921504606846976) :
    Fix (Int64.ofInt n) := (fix_iff _).2 (by rw [lit h1 h2]; omega)

private theorem add {a b : Int64} (ha : Fix a) (hb : Fix b)
    (h : -1152921504606846976 <= a.toInt + b.toInt /\ a.toInt + b.toInt < 1152921504606846976) :
    (aFx61Add a b).toInt = a.toInt + b.toInt :=
  aFx61Add_no_wrap a b ha hb (by unfold alienInFix61 aFxHalf; omega)

private theorem sub {a b : Int64} (ha : Fix a) (hb : Fix b)
    (h : -1152921504606846976 <= a.toInt - b.toInt /\ a.toInt - b.toInt < 1152921504606846976) :
    (aFx61Sub a b).toInt = a.toInt - b.toInt :=
  aFx61Sub_no_wrap a b ha hb (by unfold alienInFix61 aFxHalf; omega)

private theorem wrap_id {a : Int} (h0 : -1152921504606846976 <= a) (h : a < 1152921504606846976) :
    aFxWrap a = a := alien_fxWrap_of_bounds (by unfold alienInFix61 aFxHalf; omega)

private theorem mul {a b : Int64} (ha : Fix a) (hb : Fix b)
    (h : -1152921504606846976 <= a.toInt * b.toInt /\ a.toInt * b.toInt < 1152921504606846976) :
    (aFx61Mul a b).toInt = a.toInt * b.toInt := by
  have a1 := (fix_iff a).1 ha
  have b1 := (fix_iff b).1 hb
  simp only [aFx61Mul, aFx61OfInt_toInt, aFxMulInt, wrap_id a1.1 a1.2, wrap_id b1.1 b1.2, wrap_id h.1 h.2]

private theorem div {a b : Int64} (ha : 0 <= a.toInt) (h : a.toInt < 1152921504606846976) (hb : 0 < b.toInt) :
    (aFx61Div a b).toInt = a.toInt / b.toInt := by
  have e : Int.fdiv a.toInt b.toInt = a.toInt / b.toInt := by
    rw [Int.fdiv_eq_ediv]; simp [show 0 <= b.toInt by omega]
  have h1 : 0 <= a.toInt / b.toInt := Int.ediv_nonneg ha (by omega)
  have h2 : a.toInt / b.toInt <= a.toInt := Int.ediv_le_self _ ha
  simp only [aFx61Div, aFx61OfInt_toInt, e]
  exact wrap_id (by omega) (by omega)

private theorem mod {a b : Int64} (hb : 0 < b.toInt) (h : b.toInt < 1152921504606846976) :
    (aFx61Mod a b).toInt = a.toInt % b.toInt := by
  have e : Int.fmod a.toInt b.toInt = a.toInt % b.toInt := by
    rw [Int.fmod_eq_emod]; simp [show 0 <= b.toInt by omega]
  have h1 := Int.emod_nonneg a.toInt (show b.toInt = 0 -> False by omega)
  have h2 := Int.emod_lt_of_pos a.toInt hb
  simp only [aFx61Mod, aFx61OfInt_toInt, e]
  exact wrap_id (by omega) (by omega)

private theorem max_value (a b : Int64) : (AlienNative.imax a b).toInt = max a.toInt b.toInt := by
  simp only [AlienNative.imax, aFx61Gt, decide_eq_true_eq]; split <;> omega

private theorem max_fix {a b : Int64} (ha : Fix a) (hb : Fix b) : Fix (AlienNative.imax a b) := by
  unfold AlienNative.imax; split; exact ha; exact hb

private theorem l0 : (Int64.ofInt 0).toInt = 0 := lit (by omega) (by omega)
private theorem lmax : (Int64.ofInt 1152921504606846975).toInt = 1152921504606846975 := lit (by omega) (by omega)
private theorem lmin : (Int64.ofInt (-1152921504606846976)).toInt = -1152921504606846976 := lit (by omega) (by omega)

/-! ## Saturating arithmetic -/

/-- Addition clamps to the fixnum range instead of wrapping. -/
theorem sat_add_exact (a b : Int64) (ha : Fix a) (hb : Fix b) :
    (AlienNative.fx_sat_add a b).toInt =
      max (-1152921504606846976) (min 1152921504606846975 (a.toInt + b.toInt)) := by
  have a1 := (fix_iff a).1 ha
  have b1 := (fix_iff b).1 hb
  have fM := fixL (n := 1152921504606846975) (by omega) (by omega)
  have fm := fixL (n := -1152921504606846976) (by omega) (by omega)
  simp only [AlienNative.fx_sat_add, aFx61Gt, aFx61Lt, l0, Bool.and_eq_true, decide_eq_true_eq]
  by_cases h : 0 < b.toInt
  case pos =>
    have e := sub fM hb (by rw [lmax]; omega)
    rw [lmax] at e
    split
    next => rw [lit (by omega) (by omega)]; omega
    next => rw [ite_eq_right (by omega), lit]; rw [add ha hb (by omega)]; omega
            rw [add ha hb (by omega)]; omega
            rw [add ha hb (by omega)]; omega
  case neg =>
    rw [ite_eq_right (by omega)]
    by_cases g : b.toInt < 0
    case pos =>
      have e := sub fm hb (by rw [lmin]; omega)
      rw [lmin] at e
      split
      next => rw [lit (by omega) (by omega)]; omega
      next => rw [lit]; rw [add ha hb (by omega)]; omega
              rw [add ha hb (by omega)]; omega
              rw [add ha hb (by omega)]; omega
    case neg =>
      rw [ite_eq_right (by omega), lit]; rw [add ha hb (by omega)]; omega
      rw [add ha hb (by omega)]; omega
      rw [add ha hb (by omega)]; omega

/-- Subtraction clamps to the fixnum range instead of wrapping. -/
theorem sat_sub_exact (a b : Int64) (ha : Fix a) (hb : Fix b) :
    (AlienNative.fx_sat_sub a b).toInt =
      max (-1152921504606846976) (min 1152921504606846975 (a.toInt - b.toInt)) := by
  have a1 := (fix_iff a).1 ha
  have b1 := (fix_iff b).1 hb
  have fM := fixL (n := 1152921504606846975) (by omega) (by omega)
  have fm := fixL (n := -1152921504606846976) (by omega) (by omega)
  simp only [AlienNative.fx_sat_sub, aFx61Gt, aFx61Lt, l0, Bool.and_eq_true, decide_eq_true_eq]
  by_cases h : b.toInt < 0
  case pos =>
    have e := add fM hb (by rw [lmax]; omega)
    rw [lmax] at e
    split
    next => rw [lit (by omega) (by omega)]; omega
    next =>
      have r := sub ha hb (by omega)
      rw [ite_eq_right (by omega), lit (by omega) (by omega)]; omega
  case neg =>
    rw [ite_eq_right (by omega)]
    by_cases g : 0 < b.toInt
    case pos =>
      have e := add fm hb (by rw [lmin]; omega)
      rw [lmin] at e
      split
      next => rw [lit (by omega) (by omega)]; omega
      next =>
        have r := sub ha hb (by omega)
        rw [lit (by omega) (by omega)]; omega
    case neg =>
      have r := sub ha hb (by omega)
      rw [ite_eq_right (by omega), lit (by omega) (by omega)]; omega

/-- Multiplication of positive values clamps at 2^60 - 1 instead of wrapping. -/
theorem sat_mul_exact (a b : Int64) (ha : Fix a) (hb : Fix b) (h1 : 0 < a.toInt) (h2 : 0 < b.toInt) :
    (AlienNative.fx_sat_mul_pos a b).toInt = min 1152921504606846975 (a.toInt * b.toInt) := by
  have a1 := (fix_iff a).1 ha
  have b1 := (fix_iff b).1 hb
  have e := div (a := Int64.ofInt 1152921504606846975) (b := b) (by rw [lmax]; omega) (by rw [lmax]; omega) h2
  rw [lmax] at e
  have k : a.toInt <= 1152921504606846975 / b.toInt <-> a.toInt * b.toInt <= 1152921504606846975 :=
    Int.le_ediv_iff_mul_le h2
  have hp : 0 <= a.toInt * b.toInt := Int.mul_nonneg (by omega) (by omega)
  simp only [AlienNative.fx_sat_mul_pos, aFx61Gt, aFx61Le, l0, e, Bool.or_eq_true, decide_eq_true_eq]
  rw [ite_eq_right (by omega)]
  split
  next h => rw [lit (by omega) (by omega)]; omega
  next h =>
    have r := mul ha hb (by omega)
    rw [lit (by omega) (by omega)]; omega

/-! ## Sending limits -/

/-- Anti-amplification (RFC 9000 Section 8.1): n more bytes go to an unvalidated address exactly when the
    total stays within three times the bytes received from it. -/
theorem amp_limit_iff (rx tx n : Int64) (hr : 0 <= rx.toInt /\ rx.toInt < 288230376151711744)
    (ht : 0 <= tx.toInt /\ tx.toInt < 288230376151711744) (hn : Fix n) (hn2 : n.toInt < 288230376151711744) :
    AlienNative.amp_ok_p rx tx n = true <-> 0 <= n.toInt /\ tx.toInt + n.toInt <= 3 * rx.toInt := by
  have n1 := (fix_iff n).1 hn
  have f0 := fixL (n := 0) (by omega) (by omega)
  have f3 := fixL (n := 3) (by omega) (by omega)
  have l3 : (Int64.ofInt 3).toInt = 3 := lit (by omega) (by omega)
  have frx : Fix rx := (fix_iff _).2 (by omega)
  have ftx : Fix tx := (fix_iff _).2 (by omega)
  have m1 := max_value (Int64.ofInt 0) tx
  have m2 := max_value (Int64.ofInt 0) rx
  rw [l0] at m1 m2
  have e1 := sat_add_exact _ n (max_fix f0 ftx) hn
  simp only [AlienNative.amp_ok_p, aFx61Ge, aFx61Le, l0, e1, Bool.and_eq_true, decide_eq_true_eq]
  by_cases h : 0 < rx.toInt
  case pos =>
    rw [sat_mul_exact _ _ f3 (max_fix f0 frx) (by omega) (by omega), l3]; omega
  case neg =>
    have z : (AlienNative.fx_sat_mul_pos (Int64.ofInt 3) (AlienNative.imax (Int64.ofInt 0) rx)).toInt = 0 := by
      simp only [AlienNative.fx_sat_mul_pos, aFx61Le, l0, l3, Bool.or_eq_true, decide_eq_true_eq]
      rw [ite_eq_left (by omega), l0]
    rw [z]; omega

/-- Without a probe allowance, a packet is sent only while 1200 more bytes fit the window. A packet of up to 1200
    bytes therefore never overshoots the congestion window, and a larger one overshoots it by at most its excess over
    1200: 252 bytes for 1452, the largest datagram that `quicconfig-max-dgram` allows. -/
theorem send_bounded (probes inflight cwnd size : Int64) (hp : probes.toInt <= 0)
    (hi : 0 <= inflight.toInt /\ inflight.toInt < 576460752303423488)
    (h : AlienNative.can_send_p probes inflight cwnd = true) :
    inflight.toInt + size.toInt <= cwnd.toInt + max 0 (size.toInt - 1200) := by
  have l : (Int64.ofInt 1200).toInt = 1200 := lit (by omega) (by omega)
  have e := add (a := inflight) (b := Int64.ofInt 1200) ((fix_iff _).2 (by omega))
    (fixL (by omega) (by omega)) (by rw [l]; omega)
  simp only [AlienNative.can_send_p, aFx61Gt, aFx61Le, l0, e, l, Bool.or_eq_true, decide_eq_true_eq] at h
  omega

/-- A probe is always allowed, and so is a full datagram that fits the window. -/
theorem send_allowed (probes inflight cwnd : Int64) (hi : 0 <= inflight.toInt /\ inflight.toInt < 576460752303423488)
    (h : 0 < probes.toInt \/ inflight.toInt + 1200 <= cwnd.toInt) :
    AlienNative.can_send_p probes inflight cwnd = true := by
  have l : (Int64.ofInt 1200).toInt = 1200 := lit (by omega) (by omega)
  have e := add (a := inflight) (b := Int64.ofInt 1200) ((fix_iff _).2 (by omega))
    (fixL (by omega) (by omega)) (by rw [l]; omega)
  simp only [AlienNative.can_send_p, aFx61Gt, aFx61Le, l0, e, l, Bool.or_eq_true, decide_eq_true_eq]
  omega

/-- Releasing a packet subtracts exactly its size, and the counter never goes below zero. -/
theorem inflight_release_exact (inflight size : Int64) (hi : 0 <= inflight.toInt) (hf : Fix inflight)
    (hs : 0 <= size.toInt) (hg : Fix size) :
    (AlienNative.bif_release inflight size).toInt = max 0 (inflight.toInt - size.toInt) := by
  have a1 := (fix_iff _).1 hf
  have b1 := (fix_iff _).1 hg
  simp only [AlienNative.bif_release, max_value, l0, sat_sub_exact _ _ hf hg]; omega

/-! ## Loss -/

/-- A packet is declared lost exactly when the largest acknowledged packet number is at least three higher, or when it
    was sent at or before the time cutoff (RFC 9002 Section 6.1). The packets between need not be acknowledged. -/
theorem lost_iff (la pn sent cutoff : Int64) (h1 : 0 <= la.toInt) (h2 : Fix la) (h3 : 0 <= pn.toInt) (h4 : Fix pn) :
    AlienNative.pkt_lost_p la pn sent cutoff = true <->
      pn.toInt + 3 <= la.toInt \/ sent.toInt <= cutoff.toInt := by
  have a1 := (fix_iff _).1 h2
  have b1 := (fix_iff _).1 h4
  have l3 : (Int64.ofInt 3).toInt = 3 := lit (by omega) (by omega)
  have e := sub h2 h4 (by omega)
  simp only [AlienNative.pkt_lost_p, aFx61Ge, aFx61Le, l3, e, Bool.or_eq_true, decide_eq_true_eq]; omega

/-- The time threshold is 9/8 of the larger round-trip estimate and at least one millisecond. -/
theorem loss_delay_exact (srtt latest : Int64) (h1 : 0 <= srtt.toInt /\ srtt.toInt < 576460752303423488)
    (h2 : 0 <= latest.toInt /\ latest.toInt < 576460752303423488) :
    (AlienNative.loss_delay_ns srtt latest).toInt =
      max 1000000 (max srtt.toInt latest.toInt * 9 / 8) := by
  have m1 := max_value srtt latest
  have m := max_value (Int64.ofInt 0) (AlienNative.imax srtt latest)
  rw [l0, m1] at m
  have l8 : (Int64.ofInt 8).toInt = 8 := lit (by omega) (by omega)
  have l6 : (Int64.ofInt 1000000).toInt = 1000000 := lit (by omega) (by omega)
  simp only [AlienNative.loss_delay_ns, max_value (Int64.ofInt 1000000), l6]
  generalize AlienNative.imax (Int64.ofInt 0) (AlienNative.imax srtt latest) = r at *
  have d := div (a := r) (b := Int64.ofInt 8) (by omega) (by omega) (by rw [l8]; omega)
  rw [l8] at d
  rw [sat_add_exact r _ ((fix_iff _).2 (by omega)) ((fix_iff _).2 (by omega)), d]; omega

/-- The probe timeout is the smoothed round trip, plus the larger of four variations and one millisecond,
    plus 5 ms of peer delay in the 1-RTT space only (RFC 9002 Section 6.2.1). -/
theorem pto_exact (srtt var i : Int64) (h1 : 0 <= srtt.toInt /\ srtt.toInt < 72057594037927936)
    (h2 : 0 <= var.toInt /\ var.toInt < 72057594037927936) :
    (AlienNative.pto_ns srtt var i).toInt =
      srtt.toInt + max (4 * var.toInt) 1000000 + (if i.toInt = 2 then 5000000 else 0) := by
  have l2 : (Int64.ofInt 2).toInt = 2 := lit (by omega) (by omega)
  have l4 : (Int64.ofInt 4).toInt = 4 := lit (by omega) (by omega)
  have l6 : (Int64.ofInt 1000000).toInt = 1000000 := lit (by omega) (by omega)
  have m1 := max_value (Int64.ofInt 0) srtt
  have m2 := max_value (Int64.ofInt 0) var
  rw [l0] at m1 m2
  have q : (AlienNative.fx_sat_mul_pos (Int64.ofInt 4) (AlienNative.imax (Int64.ofInt 0) var)).toInt =
      4 * var.toInt := by
    by_cases h : 0 < var.toInt
    case pos =>
      rw [sat_mul_exact _ _ (fixL (by omega) (by omega)) ((fix_iff _).2 (by omega)) (by omega) (by omega), l4]; omega
    case neg =>
      simp only [AlienNative.fx_sat_mul_pos, aFx61Le, l0, l4, Bool.or_eq_true, decide_eq_true_eq]
      rw [ite_eq_left (by omega), l0]; omega
  have m3 := max_value (AlienNative.fx_sat_mul_pos (Int64.ofInt 4) (AlienNative.imax (Int64.ofInt 0) var))
    (Int64.ofInt 1000000)
  rw [q, l6] at m3
  have t : (Int64.ofInt (if i.toInt = 2 then (5000000 : Int) else 0)).toInt =
      if i.toInt = 2 then 5000000 else 0 := by split; exact lit (by omega) (by omega); exact l0
  simp only [AlienNative.pto_ns, aFx61Eq, l2, decide_eq_true_eq]
  have s1 := sat_add_exact (AlienNative.imax (AlienNative.fx_sat_mul_pos (Int64.ofInt 4)
    (AlienNative.imax (Int64.ofInt 0) var)) (Int64.ofInt 1000000))
    (Int64.ofInt (if i.toInt = 2 then (5000000 : Int) else 0)) ((fix_iff _).2 (by omega))
    ((fix_iff _).2 (by rw [t]; split <;> omega))
  rw [t, m3] at s1
  have s2 : 0 <= (if i.toInt = 2 then (5000000 : Int) else 0) /\
      (if i.toInt = 2 then (5000000 : Int) else 0) <= 5000000 := by
    split <;> omega
  rw [sat_add_exact _ _ ((fix_iff _).2 (by omega)) ((fix_iff _).2 (by omega)), s1, m1]; omega

/-- A packet sent during the current recovery period does not start another congestion event. -/
theorem recovery_iff (sent recovery : Int64) :
    AlienNative.in_recovery_p sent recovery = true <-> sent.toInt <= recovery.toInt := by
  simp only [AlienNative.in_recovery_p, aFx61Le, decide_eq_true_eq]

/-- `mul-ratio` is the exact quotient, rounded down, for every fraction n / d <= 1 with d <= 20. `cubic-on-loss` takes
    17/20 of the window for fast convergence, and `loss-cwnd` takes 7/10 of it. -/
theorem mul_ratio_exact (c n d : Int64) (hc : 0 <= c.toInt) (hf : Fix c) (hn : 0 <= n.toInt /\ n.toInt <= 20)
    (hd : 0 < d.toInt /\ d.toInt <= 20) (hnd : n.toInt <= d.toInt) :
    (AlienNative.mul_ratio c n d).toInt = c.toInt * n.toInt / d.toInt := by
  have a1 := (fix_iff _).1 hf
  have m := max_value (Int64.ofInt 0) c
  rw [l0] at m
  have fn : Fix n := (fix_iff _).2 (by omega)
  simp only [AlienNative.mul_ratio]
  generalize AlienNative.imax (Int64.ofInt 0) c = x at *
  have mx : x.toInt = c.toInt := by omega
  have q := div (a := x) (b := d) (by omega) (by omega) hd.1
  have r := mod (a := x) (b := d) hd.1 (by omega)
  have dm : d.toInt * (x.toInt / d.toInt) + x.toInt % d.toInt = x.toInt := Int.mul_ediv_add_emod _ _
  have q1 : x.toInt / d.toInt <= x.toInt := Int.ediv_le_self _ (by omega)
  have q0 : 0 <= x.toInt / d.toInt := Int.ediv_nonneg (by omega) (by omega)
  have r0 := Int.emod_nonneg x.toInt (show d.toInt = 0 -> False by omega)
  have r1 := Int.emod_lt_of_pos x.toInt hd.1
  have b1 : x.toInt / d.toInt * n.toInt <= x.toInt / d.toInt * d.toInt := Int.mul_le_mul_of_nonneg_left hnd q0
  have b2 : x.toInt / d.toInt * d.toInt = d.toInt * (x.toInt / d.toInt) := Int.mul_comm _ _
  have b3 : 0 <= x.toInt / d.toInt * n.toInt := Int.mul_nonneg q0 hn.1
  have c1 : x.toInt % d.toInt * n.toInt <= 20 * 20 :=
    Int.mul_le_mul (by omega) hn.2 hn.1 (by omega)
  have c2 : 0 <= x.toInt % d.toInt * n.toInt := Int.mul_nonneg r0 hn.1
  have p1 := mul (a := aFx61Div x d) (b := n) ((fix_iff _).2 (by omega)) fn (by rw [q]; omega)
  have p2 := mul (a := aFx61Mod x d) (b := n) ((fix_iff _).2 (by omega)) fn (by rw [r]; omega)
  rw [q] at p1
  rw [r] at p2
  have p3 := div (a := aFx61Mul (aFx61Mod x d) n) (b := d) (by omega) (by omega) hd.1
  have c3 : x.toInt % d.toInt * n.toInt / d.toInt <= x.toInt % d.toInt :=
    Int.ediv_le_of_le_mul hd.1 (Int.mul_le_mul_of_nonneg_left hnd r0)
  have c4 : 0 <= x.toInt % d.toInt * n.toInt / d.toInt := Int.ediv_nonneg c2 (by omega)
  rw [p2] at p3
  rw [add ((fix_iff _).2 (by omega)) ((fix_iff _).2 (by omega)) (by omega), p1, p3, <- mx]
  have e : x.toInt * n.toInt = x.toInt % d.toInt * n.toInt + x.toInt / d.toInt * n.toInt * d.toInt := by
    conv => lhs; rw [<- dm]
    rw [Int.add_mul, Int.mul_assoc, Int.mul_comm d.toInt]; omega
  rw [e, Int.add_mul_ediv_right _ _ (show d.toInt = 0 -> False by omega)]; omega

/-- After a loss the window is exactly 0.7 of the old one, rounded down, and at least 2400 bytes. -/
theorem loss_cwnd_exact (cwnd : Int64) (hc : 0 <= cwnd.toInt) (hf : Fix cwnd) :
    (AlienNative.loss_cwnd cwnd).toInt = max 2400 (cwnd.toInt * 7 / 10) := by
  have l7 : (Int64.ofInt 7).toInt = 7 := lit (by omega) (by omega)
  have l10 : (Int64.ofInt 10).toInt = 10 := lit (by omega) (by omega)
  have l24 : (Int64.ofInt 2400).toInt = 2400 := lit (by omega) (by omega)
  simp only [AlienNative.loss_cwnd, max_value, l24]
  rw [mul_ratio_exact cwnd _ _ hc hf (by rw [l7]; omega) (by rw [l10]; omega) (by rw [l7, l10]; omega), l7, l10]

/-! ## Bit masks -/

private theorem emod_id {a : Int} (h0 : 0 <= a) (h : a < 1152921504606846976) :
    (Int.emod a aFxModVal).toNat = a.toNat := by
  have : Int.emod a aFxModVal = a := Int.emod_eq_of_lt h0 (by unfold aFxModVal; omega)
  rw [this]

private theorem mask (x : Int64) (k : Nat) (m : Int) (hm : m = (2 ^ k : Nat) - 1)
    (hs : m < 1152921504606846976) (h0 : 0 <= x.toInt) (h1 : x.toInt < 1152921504606846976) :
    (aFx61And x (Int64.ofInt m)).toInt = x.toInt % (2 ^ k : Nat) := by
  have hp : 0 < 2 ^ k := Nat.two_pow_pos k
  have hm0 : 0 <= m := by omega
  have hl : (Int64.ofInt m).toInt = m := lit (by omega) hs
  have e : Int.ofNat (x.toInt.toNat &&& m.toNat) = x.toInt % ((2 ^ k : Nat) : Int) := by
    have e1 : m.toNat = 2 ^ k - 1 := by omega
    rw [e1, Nat.and_two_pow_sub_one_eq_mod]
    show ((x.toInt.toNat % 2 ^ k : Nat) : Int) = _
    rw [Int.natCast_emod, Int.toNat_of_nonneg h0]
  have hn : 0 <= x.toInt % ((2 ^ k : Nat) : Int) := Int.emod_nonneg _ (by omega)
  have hu : x.toInt % ((2 ^ k : Nat) : Int) < ((2 ^ k : Nat) : Int) := Int.emod_lt_of_pos _ (by omega)
  simp only [aFx61And, aFx61OfInt_toInt, aFxAndInt, hl, emod_id h0 h1, emod_id hm0 hs, e]
  have hr : -1152921504606846976 <= x.toInt % ((2 ^ k : Nat) : Int) := by omega
  rw [wrap_id hr (by omega), wrap_id hr (by omega)]

private theorem or_low (a b : Int64) (k : Nat) (c : Int) (hc : 0 <= c) (ha : a.toInt = c * (2 ^ k : Nat))
    (h0 : 0 <= b.toInt) (hb : b.toInt < (2 ^ k : Nat)) (h : a.toInt + b.toInt < 1152921504606846976) :
    (aFx61Or a b).toInt = a.toInt + b.toInt := by
  have ha0 : 0 <= a.toInt := by rw [ha]; exact Int.mul_nonneg hc (Int.natCast_nonneg _)
  have e : Int.ofNat (a.toInt.toNat ||| b.toInt.toNat) = a.toInt + b.toInt := by
    have e1 : a.toInt.toNat = c.toNat <<< k := by
      rw [ha, Nat.shiftLeft_eq, Int.toNat_mul hc (Int.natCast_nonneg _)]; rfl
    rw [e1, <- Nat.shiftLeft_add_eq_or_of_lt (by omega), <- e1]
    show ((a.toInt.toNat + b.toInt.toNat : Nat) : Int) = _
    omega
  simp only [aFx61Or, aFx61OfInt_toInt, aFxOrInt, emod_id ha0 (by omega : a.toInt < 1152921504606846976),
    emod_id h0 (by omega : b.toInt < 1152921504606846976), e]
  rw [wrap_id (by omega) h, wrap_id (by omega) h]

/-! ## Round-trip time -/

/-- The smoothed round trip moves by one eighth of each sample (RFC 9002 Section 5.3). -/
theorem srtt_exact (srtt s : Int64) (h1 : 0 <= srtt.toInt /\ srtt.toInt < 288230376151711744)
    (h2 : 0 <= s.toInt /\ s.toInt < 288230376151711744) :
    (AlienNative.srtt_next srtt s).toInt = srtt.toInt * 7 / 8 + s.toInt / 8 := by
  have l7 : (Int64.ofInt 7).toInt = 7 := lit (by omega) (by omega)
  have l8 : (Int64.ofInt 8).toInt = 8 := lit (by omega) (by omega)
  have d1 := div (a := srtt) (b := Int64.ofInt 8) (by omega) (by omega) (by rw [l8]; omega)
  have d2 := div (a := s) (b := Int64.ofInt 8) (by omega) (by omega) (by rw [l8]; omega)
  have m : (aFx61And srtt (Int64.ofInt 7)).toInt = srtt.toInt % 8 := mask srtt 3 7 rfl (by omega) (by omega) (by omega)
  rw [l8] at d1 d2
  have f7 := fixL (n := 7) (by omega) (by omega)
  have p1 := mul (a := aFx61Div srtt (Int64.ofInt 8)) ((fix_iff _).2 (by omega)) f7 (by rw [d1, l7]; omega)
  have p2 := mul (a := aFx61And srtt (Int64.ofInt 7)) ((fix_iff _).2 (by omega)) f7 (by rw [m, l7]; omega)
  rw [d1, l7] at p1
  rw [m, l7] at p2
  have d3 := div (a := aFx61Mul (aFx61And srtt (Int64.ofInt 7)) (Int64.ofInt 7)) (b := Int64.ofInt 8) (by omega)
    (by omega) (by rw [l8]; omega)
  rw [l8, p2] at d3
  simp only [AlienNative.srtt_next]
  have a1 := add (a := aFx61Mul (aFx61Div srtt (Int64.ofInt 8)) (Int64.ofInt 7))
    (b := aFx61Div (aFx61Mul (aFx61And srtt (Int64.ofInt 7)) (Int64.ofInt 7)) (Int64.ofInt 8))
    ((fix_iff _).2 (by omega)) ((fix_iff _).2 (by omega)) (by omega)
  rw [add ((fix_iff _).2 (by omega)) ((fix_iff _).2 (by omega)) (by omega), a1, p1, d3, d2]; omega

/-- The variation moves by one quarter of the distance between the sample and the old smoothed value. -/
theorem rttvar_exact (var srtt s : Int64) (h0 : 0 <= var.toInt /\ var.toInt < 288230376151711744)
    (h1 : 0 <= srtt.toInt /\ srtt.toInt < 288230376151711744) (h2 : 0 <= s.toInt /\ s.toInt < 288230376151711744) :
    (AlienNative.rttvar_next var srtt s).toInt =
      var.toInt * 3 / 4 + (max srtt.toInt s.toInt - min srtt.toInt s.toInt) / 4 := by
  have l3 : (Int64.ofInt 3).toInt = 3 := lit (by omega) (by omega)
  have l4 : (Int64.ofInt 4).toInt = 4 := lit (by omega) (by omega)
  have d1 := div (a := var) (b := Int64.ofInt 4) (by omega) (by omega) (by rw [l4]; omega)
  have m : (aFx61And var (Int64.ofInt 3)).toInt = var.toInt % 4 := mask var 2 3 rfl (by omega) (by omega) (by omega)
  rw [l4] at d1
  have f3 := fixL (n := 3) (by omega) (by omega)
  have p1 := mul (a := aFx61Div var (Int64.ofInt 4)) ((fix_iff _).2 (by omega)) f3 (by rw [d1, l3]; omega)
  have p2 := mul (a := aFx61And var (Int64.ofInt 3)) ((fix_iff _).2 (by omega)) f3 (by rw [m, l3]; omega)
  rw [d1, l3] at p1
  rw [m, l3] at p2
  have d3 := div (a := aFx61Mul (aFx61And var (Int64.ofInt 3)) (Int64.ofInt 3)) (b := Int64.ofInt 4) (by omega)
    (by omega) (by rw [l4]; omega)
  rw [l4, p2] at d3
  have s1 := sub (a := srtt) (b := s) ((fix_iff _).2 (by omega)) ((fix_iff _).2 (by omega)) (by omega)
  have s2 := sub (a := s) (b := srtt) ((fix_iff _).2 (by omega)) ((fix_iff _).2 (by omega)) (by omega)
  have a1 := add (a := aFx61Mul (aFx61Div var (Int64.ofInt 4)) (Int64.ofInt 3))
    (b := aFx61Div (aFx61Mul (aFx61And var (Int64.ofInt 3)) (Int64.ofInt 3)) (Int64.ofInt 4))
    ((fix_iff _).2 (by omega)) ((fix_iff _).2 (by omega)) (by omega)
  have df : (if aFx61Ge srtt s = true then aFx61Sub srtt s else aFx61Sub s srtt).toInt =
      max srtt.toInt s.toInt - min srtt.toInt s.toInt := by
    simp only [aFx61Ge, decide_eq_true_eq]; split <;> omega
  simp only [AlienNative.rttvar_next]
  generalize (if aFx61Ge srtt s = true then aFx61Sub srtt s else aFx61Sub s srtt) = w at *
  have d4 := div (a := w) (b := Int64.ofInt 4) (by omega) (by omega) (by rw [l4]; omega)
  rw [l4] at d4
  rw [add ((fix_iff _).2 (by omega)) ((fix_iff _).2 (by omega)) (by omega), a1, p1, d3, d4, df]; omega

/-! ## Flow-control credit -/

/-- The advertised limit is the bytes consumed plus the window, held at the largest varint. -/
theorem window_end_exact (consumed w : Int64) (h1 : 0 <= consumed.toInt) (h2 : Fix consumed) (h3 : 0 <= w.toInt)
    (h4 : Fix w) :
    (AlienNative.window_end consumed w).toInt = min 1152921504606846975 (consumed.toInt + w.toInt) := by
  have a1 := (fix_iff _).1 h2
  have b1 := (fix_iff _).1 h4
  have m1 := max_value (Int64.ofInt 0) consumed
  have m2 := max_value (Int64.ofInt 0) w
  rw [l0] at m1 m2
  have e : (aFx61Sub AlienNative.vlq_ceiling (AlienNative.imax (Int64.ofInt 0) consumed)).toInt =
      1152921504606846975 - consumed.toInt := by
    unfold AlienNative.vlq_ceiling
    rw [sub (fixL (by omega) (by omega)) ((fix_iff _).2 (by omega)) (by rw [lmax]; omega), lmax]; omega
  have g : aFx61Gt (AlienNative.imax (Int64.ofInt 0) w)
      (aFx61Sub AlienNative.vlq_ceiling (AlienNative.imax (Int64.ofInt 0) consumed)) = true <->
      1152921504606846975 - consumed.toInt < w.toInt := by
    simp only [aFx61Gt, decide_eq_true_eq, e]; omega
  unfold AlienNative.window_end
  dsimp only
  split
  next h => rw [g] at h; unfold AlienNative.vlq_ceiling; rw [lmax]; omega
  next h =>
    rw [g] at h
    rw [add ((fix_iff _).2 (by omega)) ((fix_iff _).2 (by omega)) (by omega)]; omega

/-! ## Packet numbers -/

/-- Recovery of a packet number from its low k bits, for a window of W = 2^k numbers. -/
private theorem decode_core (L t bits : Int64) (p W H : Int) (k : Nat) (hW : W = (2 ^ k : Nat)) (hH : W = 2 * H)
    (hWm : W <= 4294967296) (hH1 : 1 <= H)
    (hwin : aFx61Shl (Int64.ofInt 1) (AlienNative.imax (Int64.ofInt 1) (AlienNative.imin (Int64.ofInt 32) bits)) =
      Int64.ofInt W)
    (hh : aFx61ShrLit (Int64.ofInt W) 1 = Int64.ofInt H) (hd : Exists fun c => 1152921504606846976 = W * c)
    (hL : -1 <= L.toInt /\ L.toInt < 1152921504606846975) (hp : 0 <= p /\ p < 1152921504606846975)
    (ht : t.toInt = p % W) (lo : L.toInt + 1 - H < p) (hi : p <= L.toInt + 1 + H) :
    (AlienNative.pn_decode L t bits).toInt = p := by
  have lW : (Int64.ofInt W).toInt = W := lit (by omega) (by omega)
  have lH : (Int64.ofInt H).toInt = H := lit (by omega) (by omega)
  have l1 : (Int64.ofInt 1).toInt = 1 := lit (by omega) (by omega)
  have ex : (if aFx61Lt L (Int64.ofInt 0) = true then (0 : Int)
      else if aFx61Ge L AlienNative.vlq_ceiling = true then AlienNative.vlq_ceiling.toInt
      else (aFx61Add L (Int64.ofInt 1)).toInt) = L.toInt + 1 := by
    simp only [aFx61Lt, aFx61Ge, AlienNative.vlq_ceiling, l0, lmax, decide_eq_true_eq]
    split
    next => omega
    next =>
      rw [ite_eq_right (by omega), add ((fix_iff _).2 (by omega)) (fixL (by omega) (by omega)) (by rw [l1]; omega), l1]
  have hm : aFx61Sub (Int64.ofInt W) (Int64.ofInt 1) = Int64.ofInt (W - 1) := by
    apply Int64.toInt_inj.mp
    rw [sub (fixL (by omega) (by omega)) (fixL (by omega) (by omega)) (by rw [lW, l1]; omega), lW, l1,
      lit (by omega) (by omega)]
  simp only [AlienNative.pn_decode, ex, hwin, hh, hm]
  have hE0 : (Int64.ofInt (L.toInt + 1)).toInt = L.toInt + 1 := lit (by omega) (by omega)
  generalize hg : Int64.ofInt (L.toInt + 1) = E at *
  have hW0 : 0 < W := by omega
  have u0 : 0 <= p % W := Int.emod_nonneg _ (by omega)
  have u1 : p % W < W := Int.emod_lt_of_pos _ hW0
  have me := mask E k (W - 1) (by omega) (by omega) (by omega) (by omega)
  have mt := mask t k (W - 1) (by omega) (by omega) (by omega) (by omega)
  rw [<- hW] at me mt
  rw [ht, Int.emod_emod_of_dvd p (Int.dvd_refl W)] at mt
  have r0 : 0 <= E.toInt % W := Int.emod_nonneg _ (by omega)
  have r1 : E.toInt % W < W := Int.emod_lt_of_pos _ hW0
  have dE : W * (E.toInt / W) + E.toInt % W = E.toInt := Int.mul_ediv_add_emod _ _
  have dp : W * (p / W) + p % W = p := Int.mul_ediv_add_emod _ _
  have q0 : 0 <= E.toInt / W := Int.ediv_nonneg (by omega) (by omega)
  have sE := sub (a := E) (b := aFx61And E (Int64.ofInt (W - 1))) ((fix_iff _).2 (by omega))
    ((fix_iff _).2 (by omega)) (by omega)
  have top : W * (E.toInt / W) + W <= 1152921504606846976 := by
    cases hd with
    | intro c hc =>
      have : E.toInt / W < c := Int.lt_of_mul_lt_mul_left (a := W) (by omega) (by omega)
      have g : W * (E.toInt / W + 1) <= W * c := Int.mul_le_mul_of_nonneg_left (by omega) (by omega)
      rw [Int.mul_add] at g; omega
  have oc := or_low (aFx61Sub E (aFx61And E (Int64.ofInt (W - 1)))) (aFx61And t (Int64.ofInt (W - 1))) k (E.toInt / W)
    q0 (by rw [sE, me, <- hW, Int.mul_comm]; omega) (by omega) (by omega) (by omega)
  rw [sE, me, mt] at oc
  generalize aFx61Or (aFx61Sub E (aFx61And E (Int64.ofInt (W - 1)))) (aFx61And t (Int64.ofInt (W - 1))) = cand at *
  have hc0 : cand.toInt = W * (E.toInt / W) + p % W := by omega
  have three : W * (p / W) = W * (E.toInt / W) \/ W * (p / W) = W * (E.toInt / W) + W \/
      W * (p / W) = W * (E.toInt / W) - W := by
    have b1 : p / W <= E.toInt / W + 1 := by
      apply Int.le_of_lt_add_one
      apply Int.lt_of_mul_lt_mul_left (a := W) _ (by omega)
      rw [Int.mul_add, Int.mul_add]; omega
    have b2 : E.toInt / W - 1 <= p / W := by
      apply Int.le_of_lt_add_one
      apply Int.lt_of_mul_lt_mul_left (a := W) _ (by omega)
      rw [Int.mul_add, Int.mul_sub]; omega
    have : p / W = E.toInt / W \/ p / W = E.toInt / W + 1 \/ p / W = E.toInt / W - 1 := by omega
    rcases this with h | h | h
    case inl => exact Or.inl (by rw [h])
    case inr.inl => exact Or.inr (Or.inl (by rw [h, Int.mul_add]; omega))
    case inr.inr => exact Or.inr (Or.inr (by rw [h, Int.mul_sub]; omega))
  have fc : Fix cand := (fix_iff _).2 (by omega)
  have fW := fixL (n := W) (by omega) (by omega)
  have fH := fixL (n := H) (by omega) (by omega)
  have s1 := sub (a := E) (b := Int64.ofInt H) ((fix_iff _).2 (by omega)) fH (by rw [lH]; omega)
  have s2 := sub (a := Int64.ofInt 1152921504606846975) (b := Int64.ofInt W) (fixL (by omega) (by omega)) fW
    (by rw [lmax, lW]; omega)
  have s3 := sub fc fH (by rw [lH]; omega)
  rw [lH] at s1 s3
  rw [lmax, lW] at s2
  simp only [aFx61Le, aFx61Lt, aFx61Gt, aFx61Ge, AlienNative.vlq_ceiling, s1, s2, s3, lW, Bool.and_eq_true,
    decide_eq_true_eq]
  split
  next h => rw [add fc fW (by rw [lW]; omega), lW]; omega
  next h =>
    split
    next g => rw [sub fc fW (by rw [lW]; omega), lW]; omega
    next g => omega

/-- The receiver recovers every packet number whose distance from the next expected one is less than half
    the window of its 1 to 4 byte encoding (RFC 9000 Appendix A.3). -/
theorem pn_decode_exact (largest pn : Int64) (n : Nat) (hn : n = 1 \/ n = 2 \/ n = 3 \/ n = 4)
    (hL : -1 <= largest.toInt /\ largest.toInt < 1152921504606846975)
    (hp : 0 <= pn.toInt /\ pn.toInt < 1152921504606846975)
    (lo : largest.toInt + 1 - (2 ^ (8 * n - 1) : Nat) < pn.toInt)
    (hi : pn.toInt <= largest.toInt + 1 + (2 ^ (8 * n - 1) : Nat)) :
    (AlienNative.pn_decode largest (Int64.ofInt (pn.toInt % (2 ^ (8 * n) : Nat))) (Int64.ofInt (8 * n))).toInt =
      pn.toInt := by
  rcases hn with h | h | h | h <;> subst h
  case inl =>
    have b : 0 <= pn.toInt % 256 /\ pn.toInt % 256 < 256 := by omega
    exact decode_core largest _ _ pn.toInt 256 128 8 rfl rfl (by omega) (by omega) (by decide) (by decide)
      (Exists.intro 4503599627370496 rfl) hL hp (lit (by simp <;> omega) (by simp <;> omega)) lo hi
  case inr.inl =>
    exact decode_core largest _ _ pn.toInt 65536 32768 16 rfl rfl (by omega) (by omega) (by decide) (by decide)
      (Exists.intro 17592186044416 rfl) hL hp (lit (by simp <;> omega) (by simp <;> omega)) lo hi
  case inr.inr.inl =>
    exact decode_core largest _ _ pn.toInt 16777216 8388608 24 rfl rfl (by omega) (by omega) (by decide) (by decide)
      (Exists.intro 68719476736 rfl) hL hp (lit (by simp <;> omega) (by simp <;> omega)) lo hi
  case inr.inr.inr =>
    exact decode_core largest _ _ pn.toInt 4294967296 2147483648 32 rfl rfl (by omega) (by omega) (by decide)
      (by decide) (Exists.intro 268435456 rfl) hL hp (lit (by simp <;> omega) (by simp <;> omega)) lo hi

/-- The chosen length is always 1 to 4 bytes. The packet header has two bits for it, so a longer one would
    be announced as a shorter one. -/
theorem pn_length_in_header (pn acked : Int64) :
    1 <= (AlienNative.pn_encode_len pn acked).toInt /\ (AlienNative.pn_encode_len pn acked).toInt <= 4 := by
  have n1 : (Int64.ofInt 1).toInt = 1 := lit (by omega) (by omega)
  have n2 : (Int64.ofInt 2).toInt = 2 := lit (by omega) (by omega)
  have n3 : (Int64.ofInt 3).toInt = 3 := lit (by omega) (by omega)
  have n4 : (Int64.ofInt 4).toInt = 4 := lit (by omega) (by omega)
  unfold AlienNative.pn_encode_len
  dsimp only
  repeat' split
  all_goals first | (rw [n1]; omega) | (rw [n2]; omega) | (rw [n3]; omega) | (rw [n4]; omega)

/-- End to end: the length chosen by the sender always lets the receiver recover the packet number, for any
    receiver that has seen at least what the sender knows was acknowledged and nothing as new as this packet. -/
theorem pn_roundtrip (pn acked largest : Int64) (h1 : -1 <= acked.toInt) (h2 : acked.toInt <= largest.toInt)
    (h3 : largest.toInt < pn.toInt) (h4 : pn.toInt - acked.toInt < 2147483648) (h5 : pn.toInt < 1152921504606846975) :
    Exists fun n : Nat => (AlienNative.pn_encode_len pn acked).toInt = n /\
      (AlienNative.pn_decode largest (Int64.ofInt (pn.toInt % (2 ^ (8 * n) : Nat))) (Int64.ofInt (8 * n))).toInt =
        pn.toInt := by
  have l1 : (Int64.ofInt 1).toInt = 1 := lit (by omega) (by omega)
  have fp : Fix pn := (fix_iff _).2 (by omega)
  have fa : Fix acked := (fix_iff _).2 (by omega)
  have m := max_value (Int64.ofInt 0) pn
  rw [l0] at m
  have num : (if aFx61Lt acked (Int64.ofInt 0) = true then
        AlienNative.fx_sat_add (AlienNative.imax (Int64.ofInt 0) pn) (Int64.ofInt 1)
      else AlienNative.imax (Int64.ofInt 0) (AlienNative.fx_sat_sub pn acked)).toInt = pn.toInt - acked.toInt := by
    simp only [aFx61Lt, l0, decide_eq_true_eq]
    split
    next => rw [sat_add_exact _ _ ((fix_iff _).2 (by omega)) (fixL (by omega) (by omega)), l1]; omega
    next => rw [max_value, l0, sat_sub_exact _ _ fp fa]; omega
  have v : (AlienNative.pn_encode_len pn acked).toInt = if pn.toInt - acked.toInt < 128 then 1
      else if pn.toInt - acked.toInt < 32768 then 2 else if pn.toInt - acked.toInt < 8388608 then 3 else 4 := by
    unfold AlienNative.pn_encode_len
    dsimp only
    generalize (if aFx61Lt acked (Int64.ofInt 0) = true then
        AlienNative.fx_sat_add (AlienNative.imax (Int64.ofInt 0) pn) (Int64.ofInt 1)
      else AlienNative.imax (Int64.ofInt 0) (AlienNative.fx_sat_sub pn acked)) = d at *
    simp (disch := omega) only [aFx61Lt, lit, decide_eq_true_eq, num]
    repeat' split
    all_goals exact lit (by omega) (by omega)
  have dec := pn_decode_exact largest pn
  by_cases c1 : pn.toInt - acked.toInt < 128
  case pos =>
    exact Exists.intro 1 (And.intro (by rw [v, ite_eq_left c1]; rfl)
      (dec 1 (by omega) (by omega) (by omega) (by simp <;> omega) (by simp <;> omega)))
  case neg =>
    by_cases c2 : pn.toInt - acked.toInt < 32768
    case pos =>
      exact Exists.intro 2 (And.intro (by rw [v, ite_eq_right c1, ite_eq_left c2]; rfl)
        (dec 2 (by omega) (by omega) (by omega) (by simp <;> omega) (by simp <;> omega)))
    case neg =>
      by_cases c3 : pn.toInt - acked.toInt < 8388608
      case pos =>
        exact Exists.intro 3 (And.intro (by rw [v, ite_eq_right c1, ite_eq_right c2, ite_eq_left c3]; rfl)
          (dec 3 (by omega) (by omega) (by omega) (by simp <;> omega) (by simp <;> omega)))
      case neg =>
        exact Exists.intro 4 (And.intro (by rw [v, ite_eq_right c1, ite_eq_right c2, ite_eq_right c3]; rfl)
          (dec 4 (by omega) (by omega) (by omega) (by simp <;> omega) (by simp <;> omega)))

/-! ## Representation bridges

Links from the runtime value model to the native definitions that the extractor leaves open. They hold for
whatever the source says, so no production fault can break them. They are private and not counted as claims. -/

variable [AValModel]

private theorem litv (n : Int) (h1 : -1152921504606846976 <= n) (h2 : n < 1152921504606846976) :
    AVal.int n = aOfI64 (Int64.ofInt n) := by rw [aOfI64, lit h1 h2]

private theorem ite_and (a b : Bool) : (if a = true then aOfBool b else AVal.nil) = aOfBool (a && b) := by
  cases a <;> rfl

private theorem ite_val (c : Bool) (a b : Int64) :
    (if c = true then aOfI64 a else aOfI64 b) = aOfI64 (if c = true then a else b) := by cases c <;> rfl

private theorem ofInt_ite (c : Bool) (a b : Int64) :
    Int64.ofInt (if c = true then a.toInt else b.toInt) = if c = true then a else b := by
  cases c <;> exact Int64.ofInt_toInt _

private theorem ite_fix (c : Bool) {a b : Int64} (ha : Fix a) (hb : Fix b) : Fix (if c = true then a else b) := by
  cases c; exact hb; exact ha

private theorem mul_pos_bridge (a b : Int64) (ha : Fix a) (hb : Fix b) :
    fx_sat_mul_pos (aOfI64 a) (aOfI64 b) = aOfI64 (AlienNative.fx_sat_mul_pos a b) := by
  have f0 := fixL (n := 0) (by omega) (by omega)
  have fM := fixL (n := 1152921504606846975) (by omega) (by omega)
  have b1 := (fix_iff b).1 hb
  simp only [fx_sat_mul_pos, AlienNative.fx_sat_mul_pos, litv 0 (by omega) (by omega),
    litv 1152921504606846975 (by omega) (by omega), aIn61_aOfI64 ha, aIn61_aOfI64 hb, aGuard, reduceIte,
    aFxLe_aOfI64 _ _ ha f0, aFxLe_aOfI64 _ _ hb f0, aFxMul_aOfI64 _ _ ha hb, aTruth_aOfBool, aOfBool_or_ite]
  by_cases h : (aFx61Le a (Int64.ofInt 0) || aFx61Le b (Int64.ofInt 0)) = true
  case pos => simp only [h, reduceIte]; exact aRet61_aOfI64 f0
  case neg =>
    have nz : b.toInt = 0 -> False := by
      intro e; apply h; simp only [aFx61Le, l0, e, Bool.or_eq_true, decide_eq_true_eq]; omega
    have g : (aFx61Le a (Int64.ofInt 0) || aFx61Le b (Int64.ofInt 0)) = false := Bool.eq_false_iff.mpr h
    simp only [g, Bool.false_eq_true, reduceIte, aFxDiv_aOfI64 _ _ fM hb nz,
      aFxGt_aOfI64 _ _ ha (aFx61Div_inFix61 _ _), aTruth_aOfBool]
    split
    next => exact aRet61_aOfI64 fM
    next => rw [Int64.ofInt_toInt]; exact aRet61_aOfI64 (aFx61Mul_inFix61 _ _)

private theorem f0 : Fix (Int64.ofInt 0) := fixL (by omega) (by omega)
private theorem mul_pos_fix (a b : Int64) : Fix (AlienNative.fx_sat_mul_pos a b) := by
  unfold AlienNative.fx_sat_mul_pos
  split; exact f0
  split; exact fixL (by omega) (by omega)
  rw [Int64.ofInt_toInt]; exact aFx61Mul_inFix61 _ _
private theorem sat_add_fix (a b : Int64) : Fix (AlienNative.fx_sat_add a b) := by
  unfold AlienNative.fx_sat_add
  split; exact fixL (by omega) (by omega)
  split; exact fixL (by omega) (by omega)
  rw [Int64.ofInt_toInt]; exact aFx61Add_inFix61 _ _
private theorem sat_sub_fix (a b : Int64) : Fix (AlienNative.fx_sat_sub a b) := by
  unfold AlienNative.fx_sat_sub
  split; exact fixL (by omega) (by omega)
  split; exact fixL (by omega) (by omega)
  rw [Int64.ofInt_toInt]; exact aFx61Sub_inFix61 _ _

private theorem ratio_bridge (c n d : Int64) (hc : Fix c) (hn : Fix n) (hd : Fix d) (nz : d.toInt = 0 -> False) :
    mul_ratio (aOfI64 c) (aOfI64 n) (aOfI64 d) = aOfI64 (AlienNative.mul_ratio c n d) := by
  simp only [mul_ratio, AlienNative.mul_ratio, litv 0 (by omega) (by omega), aIn61_aOfI64 hc, aIn61_aOfI64 hn,
    aIn61_aOfI64 hd, aGuard, reduceIte, AlienNative.imax_aval_bridge _ _ f0 hc,
    aFxDiv_aOfI64 _ _ (max_fix f0 hc) hd nz, aFxMod_aOfI64 _ _ (max_fix f0 hc) hd nz,
    aFxMul_aOfI64 _ _ (aFx61Div_inFix61 _ _) hn, aFxMul_aOfI64 _ _ (aFx61Mod_inFix61 _ _) hn,
    aFxDiv_aOfI64 _ _ (aFx61Mul_inFix61 _ _) hd nz, aFxAdd_aOfI64 _ _ (aFx61Mul_inFix61 _ _) (aFx61Div_inFix61 _ _),
    aRet61_aOfI64 (aFx61Add_inFix61 _ _)]

private theorem loss_cwnd_bridge (c : Int64) (hc : Fix c) :
    loss_cwnd (aOfI64 c) = aOfI64 (AlienNative.loss_cwnd c) := by
  have f7 := fixL (n := 7) (by omega) (by omega)
  have f10 := fixL (n := 10) (by omega) (by omega)
  have f24 := fixL (n := 2400) (by omega) (by omega)
  have fr : Fix (AlienNative.mul_ratio c (Int64.ofInt 7) (Int64.ofInt 10)) := aFx61Add_inFix61 _ _
  simp only [loss_cwnd, AlienNative.loss_cwnd, litv 2400 (by omega) (by omega), litv 7 (by omega) (by omega),
    litv 10 (by omega) (by omega), aIn61_aOfI64 hc, aGuard, reduceIte,
    ratio_bridge _ _ _ hc f7 f10 (by rw [lit (by omega) (by omega)]; omega),
    AlienNative.imax_aval_bridge _ _ f24 fr, aRet61_aOfI64 (max_fix f24 fr)]

private theorem release_bridge (a b : Int64) (ha : Fix a) (hb : Fix b) :
    bif_release (aOfI64 a) (aOfI64 b) = aOfI64 (AlienNative.bif_release a b) := by
  simp only [bif_release, AlienNative.bif_release, litv 0 (by omega) (by omega), aIn61_aOfI64 ha, aIn61_aOfI64 hb,
    aGuard, reduceIte, AlienNative.fx_sat_sub_aval_bridge _ _ ha hb,
    AlienNative.imax_aval_bridge _ _ f0 (sat_sub_fix a b), aRet61_aOfI64 (max_fix f0 (sat_sub_fix a b))]

private theorem amp_bridge (r t n : Int64) (hr : Fix r) (ht : Fix t) (hn : Fix n) :
    amp_ok_p (aOfI64 r) (aOfI64 t) (aOfI64 n) = aOfBool (AlienNative.amp_ok_p r t n) := by
  have f3 := fixL (n := 3) (by omega) (by omega)
  simp only [amp_ok_p, AlienNative.amp_ok_p, litv 0 (by omega) (by omega), litv 3 (by omega) (by omega),
    aIn61_aOfI64 hr, aIn61_aOfI64 ht, aIn61_aOfI64 hn, aGuard, reduceIte, AlienNative.imax_aval_bridge _ _ f0 ht,
    AlienNative.imax_aval_bridge _ _ f0 hr, AlienNative.fx_sat_add_aval_bridge _ _ (max_fix f0 ht) hn,
    mul_pos_bridge _ _ f3 (max_fix f0 hr), aFxLe_aOfI64 _ _ (sat_add_fix _ _) (mul_pos_fix _ _),
    aFxGe_aOfI64 _ _ hn f0, aTruth_aOfBool, ite_and]

private theorem loss_delay_bridge (a b : Int64) (ha : Fix a) (hb : Fix b) :
    loss_delay_ns (aOfI64 a) (aOfI64 b) = aOfI64 (AlienNative.loss_delay_ns a b) := by
  have f8 := fixL (n := 8) (by omega) (by omega)
  have f6 := fixL (n := 1000000) (by omega) (by omega)
  have fr := max_fix f0 (max_fix ha hb)
  simp only [loss_delay_ns, AlienNative.loss_delay_ns, litv 0 (by omega) (by omega), litv 8 (by omega) (by omega),
    litv 1000000 (by omega) (by omega), aIn61_aOfI64 ha, aIn61_aOfI64 hb, aGuard, reduceIte,
    AlienNative.imax_aval_bridge _ _ ha hb, AlienNative.imax_aval_bridge _ _ f0 (max_fix ha hb),
    aFxDiv_aOfI64 _ _ fr f8 (by rw [lit (by omega) (by omega)]; omega),
    AlienNative.fx_sat_add_aval_bridge _ _ fr (aFx61Div_inFix61 _ _),
    AlienNative.imax_aval_bridge _ _ f6 (sat_add_fix _ _), aRet61_aOfI64 (max_fix f6 (sat_add_fix _ _))]

private theorem pto_bridge (a b i : Int64) (ha : Fix a) (hb : Fix b) (hi : Fix i) :
    pto_ns (aOfI64 a) (aOfI64 b) (aOfI64 i) = aOfI64 (AlienNative.pto_ns a b i) := by
  have f2 := fixL (n := 2) (by omega) (by omega)
  have f4 := fixL (n := 4) (by omega) (by omega)
  have f5 := fixL (n := 5000000) (by omega) (by omega)
  have f6 := fixL (n := 1000000) (by omega) (by omega)
  have e : (if aFx61Eq i (Int64.ofInt 2) = true then aOfI64 (Int64.ofInt 5000000) else aOfI64 (Int64.ofInt 0)) =
      aOfI64 (Int64.ofInt (if aFx61Eq i (Int64.ofInt 2) = true then 5000000 else 0)) := by split <;> rfl
  have fe : Fix (Int64.ofInt (if aFx61Eq i (Int64.ofInt 2) = true then 5000000 else 0)) := by
    split; exact f5; exact f0
  simp only [pto_ns, AlienNative.pto_ns, litv 0 (by omega) (by omega), litv 2 (by omega) (by omega),
    litv 4 (by omega) (by omega), litv 5000000 (by omega) (by omega), litv 1000000 (by omega) (by omega),
    aIn61_aOfI64 ha, aIn61_aOfI64 hb, aIn61_aOfI64 hi, aGuard, reduceIte, aFxEq_aOfI64 _ _ hi f2, aTruth_aOfBool, e,
    AlienNative.imax_aval_bridge _ _ f0 ha, AlienNative.imax_aval_bridge _ _ f0 hb,
    mul_pos_bridge _ _ f4 (max_fix f0 hb), AlienNative.imax_aval_bridge _ _ (mul_pos_fix _ _) f6,
    AlienNative.fx_sat_add_aval_bridge _ _ (max_fix (mul_pos_fix _ _) f6) fe,
    AlienNative.fx_sat_add_aval_bridge _ _ (max_fix f0 ha) (sat_add_fix _ _), aRet61_aOfI64 (sat_add_fix _ _)]

private theorem srtt_bridge (a b : Int64) (ha : Fix a) (hb : Fix b) :
    srtt_next (aOfI64 a) (aOfI64 b) = aOfI64 (AlienNative.srtt_next a b) := by
  have f7 := fixL (n := 7) (by omega) (by omega)
  have f8 := fixL (n := 8) (by omega) (by omega)
  have nz : (Int64.ofInt 8).toInt = 0 -> False := by rw [lit (by omega) (by omega)]; omega
  simp only [srtt_next, AlienNative.srtt_next, litv 7 (by omega) (by omega), litv 8 (by omega) (by omega),
    aIn61_aOfI64 ha, aIn61_aOfI64 hb, aGuard, reduceIte, aFxDiv_aOfI64 _ _ ha f8 nz, aFxDiv_aOfI64 _ _ hb f8 nz,
    aFxAnd_aOfI64 _ _ ha f7, aFxMul_aOfI64 _ _ (aFx61Div_inFix61 _ _) f7, aFxMul_aOfI64 _ _ (aFx61And_inFix61 _ _) f7,
    aFxDiv_aOfI64 _ _ (aFx61Mul_inFix61 _ _) f8 nz, aFxAdd_aOfI64 _ _ (aFx61Mul_inFix61 _ _) (aFx61Div_inFix61 _ _),
    aFxAdd_aOfI64 _ _ (aFx61Add_inFix61 _ _) (aFx61Div_inFix61 _ _), aRet61_aOfI64 (aFx61Add_inFix61 _ _)]

private theorem rttvar_bridge (v a b : Int64) (hv : Fix v) (ha : Fix a) (hb : Fix b) :
    rttvar_next (aOfI64 v) (aOfI64 a) (aOfI64 b) = aOfI64 (AlienNative.rttvar_next v a b) := by
  have f3 := fixL (n := 3) (by omega) (by omega)
  have f4 := fixL (n := 4) (by omega) (by omega)
  have nz : (Int64.ofInt 4).toInt = 0 -> False := by rw [lit (by omega) (by omega)]; omega
  have fd : Fix (if aFx61Ge a b = true then aFx61Sub a b else aFx61Sub b a) :=
    ite_fix _ (aFx61Sub_inFix61 _ _) (aFx61Sub_inFix61 _ _)
  simp only [rttvar_next, AlienNative.rttvar_next, litv 3 (by omega) (by omega), litv 4 (by omega) (by omega),
    aIn61_aOfI64 hv, aIn61_aOfI64 ha, aIn61_aOfI64 hb, aGuard, reduceIte, aFxDiv_aOfI64 _ _ hv f4 nz,
    aFxAnd_aOfI64 _ _ hv f3, aFxMul_aOfI64 _ _ (aFx61Div_inFix61 _ _) f3, aFxMul_aOfI64 _ _ (aFx61And_inFix61 _ _) f3,
    aFxDiv_aOfI64 _ _ (aFx61Mul_inFix61 _ _) f4 nz, aFxAdd_aOfI64 _ _ (aFx61Mul_inFix61 _ _) (aFx61Div_inFix61 _ _),
    aFxGe_aOfI64 _ _ ha hb, aFxSub_aOfI64 _ _ ha hb, aFxSub_aOfI64 _ _ hb ha, aTruth_aOfBool, ite_val,
    aFxDiv_aOfI64 _ _ fd f4 nz, aFxAdd_aOfI64 _ _ (aFx61Add_inFix61 _ _) (aFx61Div_inFix61 _ _),
    aRet61_aOfI64 (aFx61Add_inFix61 _ _)]

private theorem len_bridge (p a : Int64) (hp : Fix p) (ha : Fix a) :
    pn_encode_len (aOfI64 p) (aOfI64 a) = aOfI64 (AlienNative.pn_encode_len p a) := by
  have f1 := fixL (n := 1) (by omega) (by omega)
  have fd : Fix (if aFx61Lt a (Int64.ofInt 0) = true then
        AlienNative.fx_sat_add (AlienNative.imax (Int64.ofInt 0) p) (Int64.ofInt 1)
      else AlienNative.imax (Int64.ofInt 0) (AlienNative.fx_sat_sub p a)) :=
    ite_fix _ (sat_add_fix _ _) (max_fix f0 (sat_sub_fix _ _))
  have below : forall n : Int, -1152921504606846976 <= n -> n < 1152921504606846976 -> _ := fun n h1 h2 =>
    aFxLt_aOfI64 _ (Int64.ofInt n) fd (fixL h1 h2)
  simp (disch := omega) only [pn_encode_len, AlienNative.pn_encode_len, litv, aIn61_aOfI64 hp, aIn61_aOfI64 ha,
    aGuard, reduceIte, aFxLt_aOfI64 _ _ ha f0, AlienNative.imax_aval_bridge _ _ f0 hp,
    AlienNative.fx_sat_add_aval_bridge _ _ (max_fix f0 hp) f1, AlienNative.fx_sat_sub_aval_bridge _ _ hp ha,
    AlienNative.imax_aval_bridge _ _ f0 (sat_sub_fix p a), aTruth_aOfBool, ite_val, below]
  generalize aFx61Lt (if aFx61Lt a (Int64.ofInt 0) = true then
        AlienNative.fx_sat_add (AlienNative.imax (Int64.ofInt 0) p) (Int64.ofInt 1)
      else AlienNative.imax (Int64.ofInt 0) (AlienNative.fx_sat_sub p a)) = lt
  repeat' split
  all_goals exact aRet61_aOfI64 (fixL (by omega) (by omega))

private theorem ceiling_fix : Fix AlienNative.vlq_ceiling := fixL (by omega) (by omega)

private theorem window_bridge (c w : Int64) (hc : Fix c) (hw : Fix w) :
    window_end (aOfI64 c) (aOfI64 w) = aOfI64 (AlienNative.window_end c w) := by
  simp only [window_end, AlienNative.window_end, litv 0 (by omega) (by omega), aIn61_aOfI64 hc, aIn61_aOfI64 hw, aGuard,
    reduceIte, AlienNative.imax_aval_bridge _ _ f0 hc, AlienNative.imax_aval_bridge _ _ f0 hw,
    AlienNative.vlq_ceiling_aval_bridge, aFxSub_aOfI64 _ _ ceiling_fix (max_fix f0 hc),
    aFxGt_aOfI64 _ _ (max_fix f0 hw) (aFx61Sub_inFix61 _ _), aFxAdd_aOfI64 _ _ (max_fix f0 hc) (max_fix f0 hw),
    aTruth_aOfBool, ite_val]
  exact aRet61_aOfI64 (ite_fix _ ceiling_fix (aFx61Add_inFix61 _ _))

private theorem shl_v (a b : Int64) (ha : Fix a) (hb : Fix b) :
    aFxShl (aOfI64 a) (aOfI64 b) = aOfI64 (aFx61Shl a b) := aFxShl_aOfI64 a b ha hb

private theorem shr_lit (x : Int64) (h : Fix x) : aFxShr (aOfI64 x) (AVal.int 1) = aOfI64 (aFx61ShrLit x 1) := by
  rw [<- aFxShrLit_aOfI64 x 1 h]
  simp only [aFxShr, aFxShrLit, aOfI64, alien_isFix_of_bounds h,
    alien_isFix_of_bounds (show alienInFix61 1 by unfold alienInFix61 aFxHalf; omega), Bool.and_self, reduceIte]

private theorem three (c d : Bool) (x y : Int64) :
    (if c = true then aOfI64 (Int64.ofInt 0) else if d = true then aOfI64 x else aOfI64 y) =
      aOfI64 (Int64.ofInt (if c = true then 0 else if d = true then x.toInt else y.toInt)) := by
  cases c <;> cases d <;> simp only [Bool.false_eq_true, reduceIte, Int64.ofInt_toInt]

private theorem three_fix (c d : Bool) (x y : Int64) (hx : Fix x) (hy : Fix y) :
    Fix (Int64.ofInt (if c = true then 0 else if d = true then x.toInt else y.toInt)) := by
  cases c <;> cases d <;> simp only [Bool.false_eq_true, reduceIte, Int64.ofInt_toInt]
  exact hy; exact hx; exact f0; exact f0

private theorem decode_bridge (l t n : Int64) (hl : Fix l) (ht : Fix t) (hn : Fix n) :
    pn_decode (aOfI64 l) (aOfI64 t) (aOfI64 n) = aOfI64 (AlienNative.pn_decode l t n) := by
  have f1 := fixL (n := 1) (by omega) (by omega)
  have f32 := fixL (n := 32) (by omega) (by omega)
  have mf : Fix (AlienNative.imin (Int64.ofInt 32) n) := by unfold AlienNative.imin; split; exact f32; exact hn
  have fe := three_fix (aFx61Lt l (Int64.ofInt 0)) (aFx61Ge l AlienNative.vlq_ceiling) AlienNative.vlq_ceiling
    (aFx61Add l (Int64.ofInt 1)) ceiling_fix (aFx61Add_inFix61 _ _)
  have fw := aFx61Shl_inFix61 (Int64.ofInt 1) (AlienNative.imax (Int64.ofInt 1) (AlienNative.imin (Int64.ofInt 32) n))
  simp only [pn_decode, litv 0 (by omega) (by omega), litv 32 (by omega) (by omega), aIn61_aOfI64 hl, aIn61_aOfI64 ht,
    aIn61_aOfI64 hn, aGuard, reduceIte, AlienNative.vlq_ceiling_aval_bridge, aFxLt_aOfI64 _ _ hl f0,
    aFxGe_aOfI64 _ _ hl ceiling_fix, aTruth_aOfBool, AlienNative.imin_aval_bridge _ _ f32 hn]
  have w1 : aFxShl (AVal.int 1) (imax (AVal.int 1) (aOfI64 (AlienNative.imin (Int64.ofInt 32) n))) =
      aOfI64 (aFx61Shl (Int64.ofInt 1) (AlienNative.imax (Int64.ofInt 1) (AlienNative.imin (Int64.ofInt 32) n))) := by
    rw [litv 1 (by omega) (by omega), AlienNative.imax_aval_bridge _ _ f1 mf, shl_v _ _ f1 (max_fix f1 mf)]
  rw [w1, shr_lit _ fw, litv 1 (by omega) (by omega)]
  simp only [aFxAdd_aOfI64 _ _ hl f1, three, AlienNative.pn_decode]
  generalize Int64.ofInt (if aFx61Lt l (Int64.ofInt 0) = true then 0
        else if aFx61Ge l AlienNative.vlq_ceiling = true then AlienNative.vlq_ceiling.toInt
        else (aFx61Add l (Int64.ofInt 1)).toInt) = e at *
  generalize aFx61Shl (Int64.ofInt 1) (AlienNative.imax (Int64.ofInt 1) (AlienNative.imin (Int64.ofInt 32) n)) = w at *
  have fh := aFx61ShrLit_inFix61 w 1
  have fm := aFx61Sub_inFix61 w (Int64.ofInt 1)
  simp only [aFxSub_aOfI64 _ _ fw f1, aFxAnd_aOfI64 _ _ fe fm, aFxAnd_aOfI64 _ _ ht fm,
    aFxSub_aOfI64 _ _ fe (aFx61And_inFix61 _ _), aFxOr_aOfI64 _ _ (aFx61Sub_inFix61 _ _) (aFx61And_inFix61 _ _),
    aFxSub_aOfI64 _ _ fe fh, aFxSub_aOfI64 _ _ ceiling_fix fw]
  generalize hc : aFx61Or (aFx61Sub e (aFx61And e (aFx61Sub w (Int64.ofInt 1))))
    (aFx61And t (aFx61Sub w (Int64.ofInt 1))) = c at *
  have fc : Fix c := by rw [<- hc]; exact aFx61Or_inFix61 _ _
  simp only [aFxLe_aOfI64 _ _ fc (aFx61Sub_inFix61 _ _), aFxLt_aOfI64 _ _ fc (aFx61Sub_inFix61 _ _),
    aFxSub_aOfI64 _ _ fc fh, aFxGt_aOfI64 _ _ (aFx61Sub_inFix61 _ _) fe, aFxGe_aOfI64 _ _ fc fw,
    aFxAdd_aOfI64 _ _ fc fw, aFxSub_aOfI64 _ _ fc fw, aTruth_aOfBool, ite_and]
  split; exact aRet61_aOfI64 (aFx61Add_inFix61 _ _)
  split; exact aRet61_aOfI64 (aFx61Sub_inFix61 _ _); exact aRet61_aOfI64 fc

end AcrQuicRulesProof
