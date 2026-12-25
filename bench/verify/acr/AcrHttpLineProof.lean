-- @alien-proof: extracted
-- @alien-extraction-check: bench/verify/app_bind/check-acr-extraction.aln
/- Request-line validation of the HTTP client, proved over code extracted from `lib/acr_http_parse.aln`.

   Shipped callers: `wire-atom-p` checks every request target and Host value in `lib/acr_http.aln`,
   `lib/acr_http_client.aln` and `lib/acr_http_pool.aln` before a request is written.
   `bench/verify/app_bind/live_callers.sexp` pins the expression each caller uses. The gate finds the callers in `lib/`
   and `examples/` itself, and fails when one is not listed or its text changes. That is an alarm for edits. It is no
   proof that a caller acts on the answer.

   Copies of the same rule that production still uses, so the theorems do not cover them:
   - `wire-atom-loop` in `lib/acr_ws_wire.aln`, for WebSocket handshakes.
   - `https-wire-atom-loop` in `lib/acr_tls_msg.aln`, for requests that `lib/acr_tls.aln` sends over TLS.
   - `request-query-offset` in `lib/acr_http_parse.aln`, for the path of a request that a server receives.

   Not covered:
   - Actor scheduling, connection pooling and reuse, socket IO, TLS and response parsing.
   - The effectful callers. `tests/acr/net/t80_acr_wire_state_callers.aln` tests that each one refuses a bad target and
     a bad host. For the host it would pass without this check too, because the address is parsed again. It does not
     test that a refused request sends nothing.
   - The method check, `http-token-range-p`. The bridge lemma `alien-lean --typed` writes for `tchar-p` does
     not compile, so it cannot be extracted yet.
   - The other rules of `http-pool-dial-error` (port, address, authority, pins). They read option maps and
     call the TLS module, which this extraction does not reach. -/
import Init
import AlienPrelude
import AlienTypedPrelude
import AcrHttpLineExtracted

namespace AcrHttpLineProof

open AlienPrelude AlienTypedPrelude AcrHttpLineExtracted

set_option linter.unusedSimpArgs false
set_option linter.unusedSectionVars false

/-- A byte that may stand between the spaces of a request line: no control byte, space or DEL. -/
def visible (b : UInt8) : Bool := decide (32 < b.toNat /\ (b.toNat = 127 -> False))

variable [AValModel]

private theorem at_mid (pre rest : List UInt8) (b : UInt8) (h : pre.length < 1152921504606846975) :
    aCharCodeAt (AVal.str (pre ++ b :: rest)) (AVal.int pre.length) = AVal.int (Int.ofNat b.toNat) := by
  have f : aIsFix (pre.length : Int) = true := alien_isFix_of_bounds (by unfold alienInFix61 aFxHalf; omega)
  have g : ((pre.length : Int) < 0) = False := by simp
  simp only [aCharCodeAt, f, Bool.not_true, Bool.false_eq_true, reduceIte, g, Int.toNat_natCast,
    List.getElem?_append_right (Nat.le_refl _), Nat.sub_self, List.getElem?_cons_zero]

private theorem fixN (n : Nat) (h : n < 1152921504606846976) :
    aIsFix (n : Int) = true /\ aIn61 (AVal.int (n : Int)) = true := by
  refine And.intro (alien_isFix_of_bounds (by unfold alienInFix61 aFxHalf; omega)) ?_
  simp only [aIn61, decide_eq_true_eq]; omega

private theorem ge_nat (a b : Nat) (ha : a < 1152921504606846976) (hb : b < 1152921504606846976) :
    aFxGe (AVal.int (a : Int)) (AVal.int (b : Int)) = aBool (decide (b <= a)) := by
  simp only [aFxGe, (fixN a ha).1, (fixN b hb).1, Bool.and_self, reduceIte]
  congr 1; exact decide_eq_decide.mpr (by omega)

private theorem succ_nat (a : Nat) (ha : a < 1152921504606846975) :
    aFxAdd (AVal.int (a : Int)) (AVal.int 1) = AVal.int ((a + 1 : Nat) : Int) := by
  have o : aIsFix 1 = true := by decide
  have w : forall n : Int, 0 <= n -> n < 1152921504606846976 -> aFxWrap n = n := fun n h1 h2 =>
    aFxWrap_of_bounds (by unfold aFxHalf; omega) (by unfold aFxHalf; omega)
  simp only [aFxAdd, (fixN a (by omega)).1, o, Bool.and_self, reduceIte, aFxAddInt,
    w a (by omega) (by omega), w 1 (by omega) (by omega), w (a + 1) (by omega) (by omega)]
  rfl

/-- The byte test of the extracted loop, checked against the specification for all 256 bytes. -/
private theorem atom_byte (b : UInt8) :
    aTruth (if aTruth (aFxLe (AVal.int (Int.ofNat b.toNat)) (AVal.int 32)) then
        aFxLe (AVal.int (Int.ofNat b.toNat)) (AVal.int 32)
      else aFxEq (AVal.int (Int.ofNat b.toNat)) (AVal.int 127)) = !(visible b) := by
  have h := alien_u8_toNat_lt b
  have e1 : aIsFix (Int.ofNat b.toNat) = true := (fixN b.toNat (by omega)).1
  have e2 : aIsFix 32 = true := by decide
  have e3 : aIsFix 127 = true := by decide
  simp only [aFxLe, aFxEq, e1, e2, e3, Bool.and_self, reduceIte, aTruth_aBool, visible]
  have c1 : decide (Int.ofNat b.toNat <= 32) = decide (b.toNat <= 32) :=
    decide_eq_decide.mpr (by rw [Int.ofNat_eq_natCast]; omega)
  have c2 : decide (Int.ofNat b.toNat = 127) = decide (b.toNat = 127) :=
    decide_eq_decide.mpr (by rw [Int.ofNat_eq_natCast]; omega)
  rw [c1, c2]
  by_cases p : b.toNat <= 32
  case pos =>
    have v : (32 < b.toNat /\ (b.toNat = 127 -> False)) = False := eq_false (by omega)
    simp only [p, v, decide_true, decide_false, reduceIte, aTruth_aBool, Bool.not_false]
  case neg =>
    have v : (32 < b.toNat /\ (b.toNat = 127 -> False)) = (b.toNat = 127 -> False) :=
      propext (Iff.intro And.right (And.intro (by omega)))
    simp only [p, v, decide_false, Bool.false_eq_true, reduceIte, aTruth_aBool]
    by_cases q : b.toNat = 127 <;> simp [q]

/-- The loop started after `pre` accepts exactly when all remaining bytes are visible. -/
private theorem atom_go (pre rest : List UInt8) (i n : Nat) (fuel : Nat) (hi : i = pre.length)
    (hn : n = i + rest.length) (hf : rest.length < fuel) (hl : n < 1152921504606846975) :
    atom_loop fuel (AVal.str (pre ++ rest)) (AVal.int (i : Int)) (AVal.int (n : Int)) = aBool (rest.all visible) := by
  induction rest generalizing pre i fuel with
  | nil =>
    cases fuel with
    | zero => simp at hf
    | succ f =>
      have e : n = i := hn
      subst e
      have k : decide (n <= n) = true := decide_eq_true (Nat.le_refl n)
      simp only [atom_loop, aIsStr, aGuardTy, aGuard, reduceIte, (fixN n (by omega)).2,
        ge_nat n n (by omega) (by omega), aTruth_aBool, k, List.all_nil]
      rfl
  | cons b xs ih =>
    cases fuel with
    | zero => simp at hf
    | succ f =>
      simp only [List.length_cons] at hf hn
      have g := ih (pre ++ [b]) (i + 1) f (by simp [hi]) (by omega) (by omega)
      rw [List.append_assoc, List.singleton_append] at g
      have k : decide (n <= i) = false := decide_eq_false (by omega)
      have c := at_mid pre xs b (by omega)
      rw [<- hi] at c
      simp only [atom_loop, aIsStr, aGuardTy, aGuard, reduceIte, (fixN i (by omega)).2, (fixN n (by omega)).2,
        ge_nat i n (by omega) (by omega), k, aTruth_aBool, Bool.false_eq_true, c, atom_byte,
        succ_nat i (by omega), g, List.all_cons]
      cases visible b
      case false => simp only [Bool.not_false, Bool.false_and, reduceIte, aBool, Bool.false_eq_true]
      case true => simp only [Bool.not_true, Bool.true_and, reduceIte, Bool.false_eq_true]

/-- `wire-atom-p` accepts exactly the non-empty strings made of visible bytes. -/
theorem wire_atom_exact (s : List UInt8) (fuel : Nat) (hf : s.length < fuel) (hl : s.length < 1152921504606846975) :
    wire_atom_p fuel (AVal.str s) = aBool (decide (0 < s.length) && s.all visible) := by
  have g := atom_go [] s 0 s.length fuel rfl (Nat.zero_add _).symm hf hl
  rw [List.nil_append, Int.natCast_zero] at g
  have z : aIsFix 0 = true := by decide
  have p : decide ((s.length : Int) > 0) = decide (0 < s.length) := decide_eq_decide.mpr (by omega)
  simp only [wire_atom_p, aIsStr, aGuardTy, aStrP, reduceIte, aLen, aFxGt, Int.ofNat_eq_natCast,
    (fixN s.length (by omega)).1, z, Bool.and_self, p, g, aTruth_aBool]
  cases decide (0 < s.length) with
  | false => simp only [aBool, aTrue, aTruth, Bool.false_and, reduceIte, Bool.false_eq_true]
  | true => simp only [aBool, aTrue, aTruth, reduceIte, Bool.true_and]

/-- An accepted request target or host cannot end the request line or add a header: it holds no carriage
    return, line feed, space, tab or NUL. -/
theorem accepted_atom_cannot_split (s : List UInt8) (fuel : Nat) (hf : s.length < fuel)
    (hl : s.length < 1152921504606846975) (h : aTruth (wire_atom_p fuel (AVal.str s)) = true) :
    forall b, List.Mem b s -> b.toNat = 13 \/ b.toNat = 10 \/ b.toNat = 32 \/ b.toNat = 9 \/ b.toNat = 0 -> False := by
  rw [wire_atom_exact s fuel hf hl, aTruth_aBool, Bool.and_eq_true, List.all_eq_true] at h
  intro b m
  have v := h.2 b m
  simp only [visible, decide_eq_true_eq] at v
  omega

end AcrHttpLineProof
