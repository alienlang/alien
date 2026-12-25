-- @alien-proof: extracted
-- @alien-extraction-check: bench/verify/app_bind/check-acr-extraction.aln
/- Which HTTP/3 frames may appear on a request stream, proved over code extracted from `lib/acr_h3.aln`.

   Shipped caller of `message-frame-error`: `message-loop`, which parses every request and response.
   `request-frame-code` calls it too, but only the test hook `h3-request-frame-check` reaches that.
   `bench/verify/app_bind/live_callers.sexp` pins the expression each caller uses. The gate finds the callers in `lib/`
   and `examples/` itself, and fails when one is not listed or its text changes. That is an alarm for edits. It is no
   proof that a caller acts on the answer.

   `scan-chunk-loop`, the budget scan over a stream that is still arriving, calls `req-forbidden` directly and stops the
   scan by a rule of its own. The parser then decides with `message-frame-error`.

   Not covered:
   - Actor scheduling, stream delivery, flow control and IO.
   - The loops themselves. `tests/acr/net/quic/t38_acr_quic_h3.aln` tests how frame headers are decoded, and the budget
     of 8192 frames that carry nothing in `message-loop`. `t_w13h_h3_browser_echo.aln` tests that budget in
     `scan-chunk-loop`, and the body cap and the deadline of a response. No test covers the 16 MiB limit and the 30 s
     deadline of a request.
   - `ignorable-frame`. The bridge lemma `alien-lean --typed` writes for it does not compile.
   - The older model in `AdaptiveNurseryEpollH3Safety.lean` has no frame budget, so its verdict differs from
     that of `request-frame-code` on a stream that exceeds the budget. -/
import Init
import AlienPrelude
import AlienTypedPrelude
import AcrH3FrameExtracted

namespace AcrH3FrameProof

open AlienPrelude AlienTypedPrelude AcrH3FrameExtracted

abbrev frameError := AlienNative.message_frame_error

/-- Frame types that RFC 9114 Section 7.2 keeps off a request stream when push is not enabled: the reserved
    HTTP/2 types, CANCEL_PUSH, SETTINGS, PUSH_PROMISE, GOAWAY and MAX_PUSH_ID. -/
abbrev forbidden (ft : Int) : Prop := (2 <= ft /\ ft <= 9) \/ ft = 13

private theorem value (ft : Int64) (valid response : Bool) :
    (frameError ft valid response).toInt =
      if ft.toInt = 5 then (if response = true then 264 else 261)
      else if forbidden ft.toInt then 261 else if valid = true then 0 else 262 := by
  have l : forall n : Int, 0 <= n -> n < 1000 -> (Int64.ofInt n).toInt = n := fun n h1 h2 =>
    alien_i64_ofInt_toInt (by omega) (by omega)
  have q : forall n : Int, 0 <= n -> n < 1000 -> (ft = Int64.ofInt n <-> ft.toInt = n) := fun n h1 h2 =>
    Iff.intro (fun e => by rw [e, l n h1 h2]) (fun e => Int64.toInt_inj.mp (by rw [e, l n h1 h2]))
  simp only [frameError, AlienNative.message_frame_error, AlienNative.req_forbidden, aFx61Eq, aFx61Ge,
    aFx61Le, forbidden, l 2 (by omega) (by omega), l 9 (by omega) (by omega), l 5 (by omega) (by omega),
    l 13 (by omega) (by omega),
    decide_eq_true_eq, Bool.or_eq_true, Bool.and_eq_true]
  cases valid <;> cases response <;> (repeat' split) <;> first | rfl | omega | simp_all

/-- A frame is let through exactly when its header and payload are complete and its type is allowed. -/
theorem frame_accepted_iff (ft : Int64) (valid response : Bool) :
    (AlienNative.message_frame_error ft valid response).toInt = 0 <->
      valid = true /\ (forbidden ft.toInt -> False) := by
  show (frameError ft valid response).toInt = 0 <-> _
  rw [value]; unfold forbidden
  cases valid <;> cases response <;> simp <;> (repeat' split) <;> omega

/-- A forbidden type is reported as such even when the frame is also cut short: H3_ID_ERROR for a pushed
    promise from a server, H3_FRAME_UNEXPECTED for everything else. -/
theorem forbidden_frame_code (ft : Int64) (valid response : Bool) (h : forbidden ft.toInt) :
    (frameError ft valid response).toInt = if ft.toInt = 5 /\ response = true then 264 else 261 := by
  rw [value]
  cases response <;> simp [h]

/-- An allowed frame that is cut short is H3_FRAME_ERROR. -/
theorem truncated_frame_code (ft : Int64) (response : Bool) (h : forbidden ft.toInt -> False) :
    (frameError ft false response).toInt = 262 := by
  have n : ft.toInt = 5 -> False := fun e => h (by unfold forbidden; omega)
  rw [value, ite_eq_right n, ite_eq_right h]; rfl

/-! ## Representation bridge

The one link to the runtime value model that the extractor leaves open. It holds for whatever the source says,
so no production fault can break it. It is private and not counted as a claim. -/

variable [AValModel]

private theorem frame_error_bridge (ft : Int64) (valid response : Bool) (h : alienInFix61I64 ft) :
    message_frame_error (aOfI64 ft) (aOfBool valid) (aOfBool response) = aOfI64 (frameError ft valid response) := by
  have litv : forall n : Int, 0 <= n -> n < 1000 -> AVal.int n = aOfI64 (Int64.ofInt n) := fun n h1 h2 => by
    rw [aOfI64, alien_i64_ofInt_toInt (by omega) (by omega)]
  have litf : forall n : Int, 0 <= n -> n < 1000 -> alienInFix61I64 (Int64.ofInt n) := fun n h1 h2 =>
    alien_inFix61I64_ofInt _ (by unfold aFxHalf; omega) (by unfold aFxHalf; omega)
  simp only [message_frame_error, frameError, AlienNative.message_frame_error, litv 5 (by omega) (by omega),
    litv 264 (by omega) (by omega), litv 261 (by omega) (by omega), litv 262 (by omega) (by omega),
    litv 0 (by omega) (by omega), AlienNative.req_forbidden_aval_bridge ft h, aIn61_aOfI64 h, aGuard, reduceIte,
    aFxEq_aOfI64 _ _ h (litf 5 (by omega) (by omega)), aTruth_aOfBool, aNot_aOfBool]
  repeat' split
  all_goals exact aRet61_aOfI64 (litf _ (by omega) (by omega))

end AcrH3FrameProof
