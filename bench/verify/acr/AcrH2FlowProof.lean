-- @alien-proof: extracted
-- @alien-extraction-check: bench/verify/app_bind/check-acr-extraction.aln
/- HTTP/2 flow-control arithmetic proved over code extracted from `lib/acr_h2_hpack.aln`.

   Shipped callers of the extracted functions, in `lib/acr_h2.aln` unless noted:
   - `credit-over-p`: `writer-window-update`, and `stream-wins-overflow-p` in `lib/acr_h2_conn.aln`.
   - `send-quota`: `drain-pending-pass`, once per DATA frame. `body-fits-p`: `writer-emit-block`.
   - `batch-room`: `outbuf-data-limit` in `lib/acr_h2_conn.aln`, which feeds `send-quota`.
   - `recv-over-p`, `recv-credit`, `recv-refill-p`, `recv-win-next`, `recv-owed-next`: `srv-on-data` and
     `cli-on-data`, for the connection window and for each stream window.
   - `hpack-entry-size`: `hpack-insert`, `hpack-evict` and `hpack-decode-loop`.
   `bench/verify/app_bind/live_callers.sexp` pins the expression each caller uses. The gate finds the callers in `lib/`
   and `examples/` itself, and fails when one is not listed or its text changes. That is an alarm for edits. It is no
   proof that a caller acts on the answer.

   Decisions that production still makes without these functions, so the theorems do not cover them:
   - The gRPC server and client have flow control of their own. `gs-send-one`, `gs-on-window-update` and the receive
     windows in `lib/acr_grpc.aln`, and `gc-send-one` and the client's windows in `lib/acr_grpc_stream.aln`, compute
     quotas, overflow and credit inline.

   Not covered:
   - Actor scheduling, message order between reader, coordinator and writer, and socket IO.
   - The effectful callers. That a sent frame has exactly the quota's length, and that the stream window is debited
     by it, is tested by `tests/acr/net/http2/t_w9c_h2_coalesce.aln`. That the connection window is debited too, also for a
     body that `writer-emit-block` writes in one frame, is tested by `t79_acr_h2_recv_flow.aln`.
   - `adjust-stream-wins` and the HPACK table. They use maps with integer keys and multiple return values,
     which `alien-lean` cannot extract. Stream lifecycle and header validation are not covered either. -/
import Init
import AlienPrelude
import AlienTypedPrelude
import AcrH2FlowExtracted

namespace AcrH2FlowProof

open AlienPrelude AlienTypedPrelude AcrH2FlowExtracted

set_option linter.unusedSimpArgs false
set_option linter.unusedSectionVars false

abbrev creditOverP := AlienNative.acr_h2_hpack_credit_over_p
abbrev sendQuota := AlienNative.acr_h2_hpack_send_quota
abbrev bodyFitsP := AlienNative.acr_h2_hpack_body_fits_p
abbrev batchRoom := AlienNative.acr_h2_hpack_batch_room
abbrev recvOverP := AlienNative.acr_h2_hpack_recv_over_p
abbrev recvCredit := AlienNative.acr_h2_hpack_recv_credit
abbrev recvRefillP := AlienNative.acr_h2_hpack_recv_refill_p
abbrev recvWinNext := AlienNative.acr_h2_hpack_recv_win_next
abbrev recvOwedNext := AlienNative.acr_h2_hpack_recv_owed_next
abbrev entrySize := AlienNative.acr_h2_hpack_hpack_entry_size

/-- Windows, frame lengths and credits are 32-bit quantities. A send window can be negative after SETTINGS. -/
abbrev Small (x : Int64) : Prop := -2147483648 <= x.toInt /\ x.toInt <= 2147483647

/-! ## Fixnum support -/

private theorem lit {n : Int} (h1 : -1152921504606846976 <= n) (h2 : n < 1152921504606846976) :
    (Int64.ofInt n).toInt = n := alien_i64_ofInt_toInt (by omega) (by omega)

private theorem l0 : (Int64.ofInt 0).toInt = 0 := lit (by omega) (by omega)
private theorem l1 : (Int64.ofInt 1).toInt = 1 := lit (by omega) (by omega)
private theorem l9 : (Int64.ofInt 9).toInt = 9 := lit (by omega) (by omega)
private theorem l32 : (Int64.ofInt 32).toInt = 32 := lit (by omega) (by omega)
private theorem lk : (Int64.ofInt 1024).toInt = 1024 := lit (by omega) (by omega)
private theorem l16k : (Int64.ofInt 16384).toInt = 16384 := lit (by omega) (by omega)
private theorem lmax : (Int64.ofInt 2147483647).toInt = 2147483647 := lit (by omega) (by omega)

private theorem fixR {x : Int64} (h1 : -1152921504606846976 <= x.toInt) (h2 : x.toInt < 1152921504606846976) :
    alienInFix61I64 x := by unfold alienInFix61I64 alienInFix61 aFxHalf; omega

private theorem add {a b : Int64} (ha : -4611686018427387904 / 8 <= a.toInt /\ a.toInt <= 4611686018427387904 / 16)
    (hb : -4611686018427387904 / 16 <= b.toInt /\ b.toInt <= 4611686018427387904 / 16) :
    (aFx61Add a b).toInt = a.toInt + b.toInt :=
  aFx61Add_no_wrap a b (fixR (by omega) (by omega)) (fixR (by omega) (by omega))
    (by unfold alienInFix61 aFxHalf; omega)

private theorem sub {a b : Int64} (ha : -4611686018427387904 / 16 <= a.toInt /\ a.toInt <= 4611686018427387904 / 16)
    (hb : -4611686018427387904 / 16 <= b.toInt /\ b.toInt <= 4611686018427387904 / 16) :
    (aFx61Sub a b).toInt = a.toInt - b.toInt :=
  aFx61Sub_no_wrap a b (fixR (by omega) (by omega)) (fixR (by omega) (by omega))
    (by unfold alienInFix61 aFxHalf; omega)

/-! ## Send side -/

/-- A WINDOW_UPDATE is refused exactly when it would push the window above 2^31 - 1. -/
theorem credit_over_iff (win inc : Int64) (hw : Small win) (hi : Small inc) :
    AlienNative.acr_h2_hpack_credit_over_p win inc = true <-> 2147483647 < win.toInt + inc.toInt := by
  simp only [creditOverP, AlienNative.acr_h2_hpack_credit_over_p, aFx61Gt, lmax, decide_eq_true_eq]
  rw [add (by omega) (by omega)]

private theorem fx_min_value (a b : Int64) :
    (AlienNative.acr_h2_hpack_fx_min a b).toInt = min a.toInt b.toInt := by
  simp only [AlienNative.acr_h2_hpack_fx_min, aFx61Lt, decide_eq_true_eq]
  split <;> omega

private theorem quota_value (c s f r b : Int64) :
    (sendQuota c s f r b).toInt = min (min c.toInt s.toInt) (min (min f.toInt r.toInt) b.toInt) := by
  simp only [sendQuota, AlienNative.acr_h2_hpack_send_quota, fx_min_value]

/-- DATA never exceeds the connection window or the stream window, so neither is driven below zero. -/
theorem send_within_windows (conn stream frame rem room : Int64) :
    (sendQuota conn stream frame rem room).toInt <= conn.toInt /\
    (sendQuota conn stream frame rem room).toInt <= stream.toInt := by
  rw [quota_value]; omega

/-- DATA never exceeds the peer's frame limit, the rest of the body, or the batch room. -/
theorem send_within_frame (conn stream frame rem room : Int64) :
    (sendQuota conn stream frame rem room).toInt <= frame.toInt /\
    (sendQuota conn stream frame rem room).toInt <= rem.toInt /\
    (sendQuota conn stream frame rem room).toInt <= room.toInt := by
  rw [quota_value]; omega

/-- The batch room is always positive, so a full batch never blocks a stream. -/
theorem batch_room_positive (used cap rem : Int64) (hu : Small used) (hc : Small cap) :
    0 < (batchRoom used cap rem).toInt := by
  have e1 := sub (a := cap) (b := used) (by omega) (by omega)
  have e2 := sub (a := aFx61Sub cap used) (b := Int64.ofInt 9) (by omega) (by rw [l9]; omega)
  have e3 := sub (a := cap) (b := Int64.ofInt 9) (by omega) (by rw [l9]; omega)
  rw [l9] at e2 e3
  simp only [batchRoom, AlienNative.acr_h2_hpack_batch_room, aFx61Gt, aFx61Ge, l0, l9, lk, Bool.and_eq_true,
    Bool.or_eq_true, decide_eq_true_eq]
  split
  next h => rw [lit (by omega) (by omega)]; omega
  next h =>
    split
    next => rw [lit (by omega) (by omega)]; omega
    next => rw [lit (by omega) (by omega)]; omega

/-- The frame and its 9-octet header fit the current batch, or a fresh one. -/
theorem batch_room_fits (used cap rem : Int64) (hu : Small used) (hc : Small cap) (h9 : 9 < cap.toInt) :
    used.toInt + (batchRoom used cap rem).toInt + 9 <= cap.toInt \/
    (batchRoom used cap rem).toInt + 9 <= cap.toInt := by
  have e1 := sub (a := cap) (b := used) (by omega) (by omega)
  have e2 := sub (a := aFx61Sub cap used) (b := Int64.ofInt 9) (by omega) (by rw [l9]; omega)
  have e3 := sub (a := cap) (b := Int64.ofInt 9) (by omega) (by rw [l9]; omega)
  rw [l9] at e2 e3
  simp only [batchRoom, AlienNative.acr_h2_hpack_batch_room, aFx61Gt, aFx61Ge, l0, l9, lk, Bool.and_eq_true,
    Bool.or_eq_true, decide_eq_true_eq, gt_iff_lt, h9, reduceIte]
  split
  next h => rw [lit (by omega) (by omega)]; omega
  next h => rw [lit (by omega) (by omega)]; omega

/-- The batch rule, exactly: fill the batch when the body ends in it or at least 1 KiB is left, else size the frame for
    a fresh batch. A frame of a few octets at the end of a batch is therefore never the first part of a longer body. -/
theorem batch_room_exact (used cap rem : Int64) (hu : Small used) (hc : Small cap) :
    (batchRoom used cap rem).toInt =
      if 0 < cap.toInt - used.toInt - 9 /\
          (rem.toInt <= cap.toInt - used.toInt - 9 \/ 1024 <= cap.toInt - used.toInt - 9)
      then cap.toInt - used.toInt - 9
      else if 9 < cap.toInt then cap.toInt - 9 else 1 := by
  have e1 := sub (a := cap) (b := used) (by omega) (by omega)
  have e2 := sub (a := aFx61Sub cap used) (b := Int64.ofInt 9) (by omega) (by rw [l9]; omega)
  have e3 := sub (a := cap) (b := Int64.ofInt 9) (by omega) (by rw [l9]; omega)
  rw [l9] at e2 e3
  simp only [batchRoom, AlienNative.acr_h2_hpack_batch_room, aFx61Gt, aFx61Ge, l0, l9, lk, Bool.and_eq_true,
    Bool.or_eq_true, decide_eq_true_eq, e1, e2, gt_iff_lt, ge_iff_le]
  split
  next => rw [lit (by omega) (by omega)]
  next =>
    split
    next => rw [lit (by omega) (by omega)]; exact e3
    next => rw [lit (by omega) (by omega)]

/-- A stream with data, a positive frame limit and open windows always makes progress, whatever the batch
    already holds. -/
theorem send_progress (conn stream frame rem used cap : Int64) (hu : Small used) (hc : Small cap)
    (h1 : 0 < conn.toInt) (h2 : 0 < stream.toInt) (h3 : 0 < frame.toInt) (h4 : 0 < rem.toInt) :
    0 < (sendQuota conn stream frame rem (batchRoom used cap rem)).toInt := by
  have := batch_room_positive used cap rem hu hc
  rw [quota_value]; omega

/-- A body is written in one frame only when it fits both windows and the frame limit. -/
theorem body_fits_iff (blen conn stream frame : Int64) :
    bodyFitsP blen conn stream frame = true <->
      blen.toInt <= conn.toInt /\ blen.toInt <= stream.toInt /\ blen.toInt <= frame.toInt := by
  simp only [bodyFitsP, AlienNative.acr_h2_hpack_body_fits_p, aFx61Le, Bool.and_eq_true, decide_eq_true_eq]

/-! ## Receive side -/

/-- A frame is a flow-control error exactly when it is longer than the receive window. -/
theorem recv_over_iff (flen win : Int64) : recvOverP flen win = true <-> win.toInt < flen.toInt := by
  simp only [recvOverP, AlienNative.acr_h2_hpack_recv_over_p, aFx61Gt, decide_eq_true_eq]

/-- The accepted case, as a bound. -/
private theorem recv_ok {flen win : Int64} (h : recvOverP flen win = false) : flen.toInt <= win.toInt :=
  Int.not_lt.mp fun g => by have k := (recv_over_iff flen win).2 g; rw [h] at k; exact absurd k (by decide)

private theorem recv_value (win owed flen : Int64) (r : Bool) (hw : Small win) (ho : Small owed) (hf : Small flen) :
    (recvWinNext win flen (recvCredit owed flen) r).toInt = (if r = true then win.toInt + owed.toInt
      else win.toInt - flen.toInt) /\
    (recvOwedNext (recvCredit owed flen) r).toInt = (if r = true then 0 else owed.toInt + flen.toInt) := by
  have e1 := sub (a := win) (b := flen) (by omega) (by omega)
  have e2 := add (a := owed) (b := flen) (by omega) (by omega)
  have e3 := add (a := aFx61Sub win flen) (b := aFx61Add owed flen) (by omega) (by omega)
  simp only [recvWinNext, recvOwedNext, recvCredit, AlienNative.acr_h2_hpack_recv_win_next,
    AlienNative.acr_h2_hpack_recv_owed_next, AlienNative.acr_h2_hpack_recv_credit]
  cases r
  case false => simp only [Bool.false_eq_true, reduceIte]; rw [lit (by omega) (by omega)]; omega
  case true => simp only [reduceIte]; rw [l0]; omega

/-- No credit is lost or invented: the window plus the octets still owed is the same before and after every
    frame, with or without a WINDOW_UPDATE. -/
theorem recv_credit_conserved (win owed flen : Int64) (refill : Bool) (hw : Small win) (ho : Small owed)
    (hf : Small flen) :
    (recvWinNext win flen (recvCredit owed flen) refill).toInt +
      (recvOwedNext (recvCredit owed flen) refill).toInt = win.toInt + owed.toInt := by
  have h := recv_value win owed flen refill hw ho hf
  rw [h.1, h.2]; split <;> omega

/-- Credit is given back exactly when the refill flag says so. With the flag, which also sends the WINDOW_UPDATE, the
    window regains every octet owed and nothing stays owed. Without it the window shrinks by the frame, and the frame
    is owed. -/
theorem recv_credit_returned_on_refill (win owed flen : Int64) (hw : Small win) (ho : Small owed) (hf : Small flen) :
    ((recvWinNext win flen (recvCredit owed flen) true).toInt = win.toInt + owed.toInt /\
      (recvOwedNext (recvCredit owed flen) true).toInt = 0) /\
    ((recvWinNext win flen (recvCredit owed flen) false).toInt = win.toInt - flen.toInt /\
      (recvOwedNext (recvCredit owed flen) false).toInt = owed.toInt + flen.toInt) :=
  And.intro (recv_value win owed flen true hw ho hf) (recv_value win owed flen false hw ho hf)

/-- An accepted frame never drives the receive window below zero. -/
theorem recv_window_nonneg (win owed flen : Int64) (refill : Bool) (hw : Small win) (ho : Small owed)
    (hf : Small flen) (h0 : 0 <= owed.toInt) (hl : 0 <= flen.toInt) (h : recvOverP flen win = false) :
    0 <= (recvWinNext win flen (recvCredit owed flen) refill).toInt := by
  have h1 := recv_ok h
  rw [(recv_value win owed flen refill hw ho hf).1]; split <;> omega

/-- The peer never starves while `recv-refill-p` alone decides: starting from the 65535-octet default window, the window
    after any accepted frame stays above 49151 octets, which is room for three maximum-size default frames. This is the
    rule of the server's windows and of the client's connection window. The client also withholds the refill of a
    stream on the frame that ends it, after which the peer may not send more on that stream. -/
theorem recv_window_never_starves (win owed flen : Int64) (h0 : 0 <= owed.toInt) (hl : 0 <= flen.toInt)
    (hs : win.toInt + owed.toInt = 65535) (h : recvOverP flen win = false) :
    49151 < (recvWinNext win flen (recvCredit owed flen) (recvRefillP (recvCredit owed flen))).toInt /\
    (recvWinNext win flen (recvCredit owed flen) (recvRefillP (recvCredit owed flen))).toInt <= 65535 := by
  have h1 := recv_ok h
  have e := add (a := owed) (b := flen) (by omega) (by omega)
  have hr : recvRefillP (recvCredit owed flen) = true <-> 16384 <= owed.toInt + flen.toInt := by
    simp only [recvRefillP, recvCredit, AlienNative.acr_h2_hpack_recv_refill_p,
      AlienNative.acr_h2_hpack_recv_credit, aFx61Ge, l16k, decide_eq_true_eq, e]
  rw [(recv_value win owed flen _ (by omega) (by omega) (by omega)).1]
  split
  next => omega
  next g => rw [hr] at g; omega

/-! ## Header table size -/

/-- An HPACK entry is charged its name, its value and 32 octets (RFC 7541 Section 4.1). -/
theorem entry_size_exact (name val : Array UInt8) (hn : name.size < 1073741824) (hv : val.size < 1073741824) :
    (entrySize name val).toInt = name.size + val.size + 32 := by
  have e1 : (Int64.ofInt (Int.ofNat name.size)).toInt = name.size := lit (by simp <;> omega) (by simp <;> omega)
  have e2 : (Int64.ofInt (Int.ofNat val.size)).toInt = val.size := lit (by simp <;> omega) (by simp <;> omega)
  have e3 := add (a := Int64.ofInt (Int.ofNat name.size)) (b := Int64.ofInt (Int.ofNat val.size))
    (by rw [e1]; omega) (by rw [e2]; omega)
  simp only [entrySize, AlienNative.acr_h2_hpack_hpack_entry_size]
  rw [add (by rw [e3, e1, e2]; omega) (by rw [l32]; omega), e3, e1, e2, l32]

/-! ## Representation bridges

Links from the runtime value model to the native definitions that the extractor leaves open. They hold for
whatever the source says, so no production fault can break them. They are private and not counted as claims. -/

variable [AValModel]

private theorem litv (n : Int) (h1 : -1152921504606846976 <= n) (h2 : n < 1152921504606846976) :
    AVal.int n = aOfI64 (Int64.ofInt n) := by rw [aOfI64, lit h1 h2]

private theorem quota_bridge (c s f r b : Int64) (h1 : alienInFix61I64 c) (h2 : alienInFix61I64 s)
    (h3 : alienInFix61I64 f) (h4 : alienInFix61I64 r) (h5 : alienInFix61I64 b) :
    acr_h2_hpack_send_quota (aOfI64 c) (aOfI64 s) (aOfI64 f) (aOfI64 r) (aOfI64 b) =
      aOfI64 (AlienNative.acr_h2_hpack_send_quota c s f r b) := by
  have fm : forall a b : Int64, alienInFix61I64 a -> alienInFix61I64 b ->
      alienInFix61I64 (AlienNative.acr_h2_hpack_fx_min a b) := by
    intro a b ha hb; unfold AlienNative.acr_h2_hpack_fx_min; split; exact ha; exact hb
  have m := AlienNative.acr_h2_hpack_fx_min_aval_bridge
  simp only [acr_h2_hpack_send_quota, AlienNative.acr_h2_hpack_send_quota, aIn61_aOfI64 h1, aIn61_aOfI64 h2,
    aIn61_aOfI64 h3, aIn61_aOfI64 h4, aIn61_aOfI64 h5, aGuard, reduceIte, m _ _ h1 h2, m _ _ h3 h4,
    m _ _ (fm _ _ h3 h4) h5, m _ _ (fm _ _ h1 h2) (fm _ _ (fm _ _ h3 h4) h5),
    aRet61_aOfI64 (fm _ _ (fm _ _ h1 h2) (fm _ _ (fm _ _ h3 h4) h5))]

private theorem recv_win_bridge (w f c : Int64) (r : Bool) (h1 : alienInFix61I64 w) (h2 : alienInFix61I64 f)
    (h3 : alienInFix61I64 c) :
    acr_h2_hpack_recv_win_next (aOfI64 w) (aOfI64 f) (aOfI64 c) (aOfBool r) =
      aOfI64 (AlienNative.acr_h2_hpack_recv_win_next w f c r) := by
  simp only [acr_h2_hpack_recv_win_next, AlienNative.acr_h2_hpack_recv_win_next, aIn61_aOfI64 h1, aIn61_aOfI64 h2,
    aIn61_aOfI64 h3, aGuard, reduceIte, aFxSub_aOfI64 _ _ h1 h2, aFxAdd_aOfI64 _ _ (aFx61Sub_inFix61 _ _) h3,
    aTruth_aOfBool]
  split; exact aRet61_aOfI64 (aFx61Add_inFix61 _ _); exact aRet61_aOfI64 (aFx61Sub_inFix61 _ _)

private theorem recv_owed_bridge (c : Int64) (r : Bool) (h : alienInFix61I64 c) :
    acr_h2_hpack_recv_owed_next (aOfI64 c) (aOfBool r) =
      aOfI64 (AlienNative.acr_h2_hpack_recv_owed_next c r) := by
  simp only [acr_h2_hpack_recv_owed_next, AlienNative.acr_h2_hpack_recv_owed_next, aIn61_aOfI64 h, aGuard,
    reduceIte, aTruth_aOfBool, litv 0 (by omega) (by omega)]
  split
  next => exact aRet61_aOfI64 (fixR (by rw [l0]; omega) (by rw [l0]; omega))
  next => rw [aRet61_aOfI64 h, aOfI64, aOfI64, lit]; exact h.1; exact h.2

private theorem entry_size_bridge (name val : Array UInt8) (hn : name.size < 1073741824)
    (hv : val.size < 1073741824) :
    acr_h2_hpack_hpack_entry_size (aOfStr name) (aOfStr val) =
      aOfI64 (AlienNative.acr_h2_hpack_hpack_entry_size name val) := by
  have sk : forall x : Array UInt8, aIsStr (aOfStr x) = true := fun _ => rfl
  have f : forall x : Array UInt8, x.size < 1073741824 -> alienInFix61I64 (Int64.ofInt (Int.ofNat x.size)) := by
    intro x h
    have e : (Int64.ofInt (Int.ofNat x.size)).toInt = x.size := lit (by simp <;> omega) (by simp <;> omega)
    exact fixR (by rw [e]; omega) (by rw [e]; omega)
  have e : forall x : Array UInt8, x.size < 1073741824 ->
      aLen (aOfStr x) = aOfI64 (Int64.ofInt (Int.ofNat x.size)) := by
    intro x h
    rw [aLen_aOfStr, aOfI64, lit (by simp <;> omega) (by simp <;> omega), aOfInt]
  simp only [acr_h2_hpack_hpack_entry_size, AlienNative.acr_h2_hpack_hpack_entry_size, sk, aGuardTy, reduceIte,
    e name hn, e val hv, litv 32 (by omega) (by omega), aFxAdd_aOfI64 _ _ (f name hn) (f val hv),
    aFxAdd_aOfI64 _ _ (aFx61Add_inFix61 _ _) (fixR (x := Int64.ofInt 32) (by rw [l32]; omega) (by rw [l32]; omega)),
    aRet61_aOfI64 (aFx61Add_inFix61 _ _)]

end AcrH2FlowProof
