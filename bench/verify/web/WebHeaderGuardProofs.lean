-- @alien-proof: extracted
-- @alien-extraction-check: bench/verify/app_bind/check-app-bind-extraction.aln
/- Response header value admission, proved over the shipped code.

   `web.types/valid-header-val-p` decides whether a header value may be emitted. HTTP/2 and HTTP/3 responses, the
   reverse proxy, the response cache, mail and webhooks call it, mostly through `validate-resp-headers`. The block
   below is its whole pure closure (byte test, scan and length bound), extracted from lib/web/types.aln.
   `bench/verify/app_bind/live_callers.sexp` pins the expression each caller uses. The gate finds the callers in `lib/`
   and `examples/` itself, and fails when one is not listed or its text changes. That is an alarm for edits. It is no
   proof that a caller acts on the answer.

   Limits: the HTTP/1.1 parser and serializer in lib/web/h1.aln have copies of the rule: `slice-hval-fast`, a
   word-at-a-time scanner with its own 8192 bound, and `slice-hval-loop` for its tail.
   These theorems do not cover them. tests/web/pure/header_guard_boundary_test.aln compares the serializer with this function
   on every byte value at every offset of a 24-byte value and at the length edges.
   Four more copies of the byte rule are not covered either: `hdr-value-ok-loop` in lib/acr_h2_conn.aln, `value-byte`
   in lib/acr_h3.aln and `field-value-ok` in lib/web/h3_server.aln, which check HTTP/2 and HTTP/3 fields on their way
   in and out and add rules of their own, and `valid-http-val-p` in lib/dw/server_wire.aln. The HTTP codecs in
   lib/http/http1_lex.aln and lib/os are separate stacks with their own byte tests.
   Runtime strings are shorter than 2^60 bytes, which `hs` states. `fuel` bounds the extracted loop: running out of it
   rejects, and `header_value_accept_exact` shows that a fuel above the length never runs out.
-/

-- BEGIN EXTRACTED APP_BIND
-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace WebHeaderGuardProofs

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

/-- Alien type: (b : Int) -> Bool -/
def web_types_header_val_byte_ok_p (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_b) (let __xal_or := (aFxEq __xal_var_b (AVal.int 9)); if aTruth __xal_or then __xal_or else (let __xal_or := (if aTruth (aFxGe __xal_var_b (AVal.int 32)) then (aFxLe __xal_var_b (AVal.int 126)) else AVal.nil); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_b (AVal.int 128)))))

@[simp] def web_types_header_val_byte_ok_p_typed (__xal_var_b : Int) : Bool :=
  (((decide ((aFxWrap __xal_var_b) = (aFxWrap 9))) || ((decide ((aFxWrap __xal_var_b) >= (aFxWrap 32))) && (decide ((aFxWrap __xal_var_b) <= (aFxWrap 126))))) || (decide ((aFxWrap __xal_var_b) >= (aFxWrap 128))))

/-- Alien type: (s : List UInt8) -> (i : Int) -> (n : Int) -> Bool -/
def web_types_header_val_loop (fuel : Nat) (__xal_var_s : AVal) (__xal_var_i : AVal) (__xal_var_n : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsStr __xal_var_s) __xal_var_s (aGuard (aIn61 __xal_var_i) (aGuard (aIn61 __xal_var_n) (if aTruth (aFxGe __xal_var_i __xal_var_n) then aTrue else (if aTruth (aNot (web_types_header_val_byte_ok_p (aCharCodeAt __xal_var_s __xal_var_i))) then AVal.nil else (web_types_header_val_loop fuel __xal_var_s (aFxAdd __xal_var_i (AVal.int 1)) __xal_var_n))))))

/-- Alien type: (val : List UInt8) -> Bool -/
def web_types_valid_header_val_p (fuel : Nat) (__xal_var_val : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_val) __xal_var_val (if aTruth (aFxLe (aLen __xal_var_val) (AVal.int 8192)) then (web_types_header_val_loop fuel __xal_var_val (AVal.int 0) (aLen __xal_var_val)) else AVal.nil))

namespace AlienNative

def web_types_header_val_byte_ok_p (__xal_var_b : _root_.Int64) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Eq (__xal_var_b) ((_root_.Int64.ofInt ((9 : _root_.Int)))))) || ((((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_b) ((_root_.Int64.ofInt ((32 : _root_.Int)))))) && ((_root_.AlienTypedPrelude.aFx61Le (__xal_var_b) ((_root_.Int64.ofInt ((126 : _root_.Int)))))))) || ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_b) ((_root_.Int64.ofInt ((128 : _root_.Int)))))))))

theorem web_types_header_val_byte_ok_p_aval_bridge (__xal_var_b : _root_.Int64) (__xal_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_b) :
    _root_.WebHeaderGuardProofs.web_types_header_val_byte_ok_p (_root_.AlienTypedPrelude.aOfI64 __xal_var_b) = _root_.AlienTypedPrelude.aOfBool (web_types_header_val_byte_ok_p __xal_var_b) := by
  have __xal_he0 : (_root_.Int64.ofInt 9).toInt = 9 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl0 : _root_.AlienPrelude.AVal.int 9 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 9) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he0]
  have __xal_hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 9) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have __xal_he1 : (_root_.Int64.ofInt 32).toInt = 32 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl1 : _root_.AlienPrelude.AVal.int 32 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 32) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he1]
  have __xal_hb1 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 32) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have __xal_he2 : (_root_.Int64.ofInt 126).toInt = 126 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl2 : _root_.AlienPrelude.AVal.int 126 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 126) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he2]
  have __xal_hb2 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 126) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  have __xal_he3 : (_root_.Int64.ofInt 128).toInt = 128 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl3 : _root_.AlienPrelude.AVal.int 128 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 128) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he3]
  have __xal_hb3 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 128) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals try simp only [_root_.WebHeaderGuardProofs.web_types_header_val_byte_ok_p, web_types_header_val_byte_ok_p, __xal_hfx0, __xal_hl0, __xal_he0, __xal_hb0, __xal_hl1, __xal_he1, __xal_hb1, __xal_hl2, __xal_he2, __xal_hb2, __xal_hl3, __xal_he3, __xal_hb3, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.alien_aBool_or_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_false, _root_.AlienTypedPrelude.aBool_true, _root_.AlienTypedPrelude.aOfBool_false, _root_.AlienTypedPrelude.aOfBool_true, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r]
  all_goals try simp only [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.WebHeaderGuardProofs.web_types_header_val_byte_ok_p, web_types_header_val_byte_ok_p, __xal_hfx0, __xal_hl0, __xal_he0, __xal_hb0, __xal_hl1, __xal_he1, __xal_hb1, __xal_hl2, __xal_he2, __xal_hb2, __xal_hl3, __xal_he3, __xal_hb3, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.alien_aBool_or_ite, _root_.AlienTypedPrelude.aBool_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self]
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hl0, __xal_he0, __xal_hb0, __xal_hl1, __xal_he1, __xal_hb1, __xal_hl2, __xal_he2, __xal_hb2, __xal_hl3, __xal_he3, __xal_hb3, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hl0, __xal_he0, __xal_hb0, __xal_hl1, __xal_he1, __xal_hb1, __xal_hl2, __xal_he2, __xal_hb2, __xal_hl3, __xal_he3, __xal_hb3, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hl0, __xal_he0, __xal_hb0, __xal_hl1, __xal_he1, __xal_hb1, __xal_hl2, __xal_he2, __xal_hb2, __xal_hl3, __xal_he3, __xal_hb3, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)

def web_types_header_val_loop (fuel : _root_.Nat) (__xal_var_s : (_root_.Array _root_.UInt8)) (__xal_var_i : _root_.Int64) (__xal_var_n : _root_.Int64) : _root_.Bool :=
  match fuel with
  | 0 => false
  | __xal_fuel + 1 =>
    (if ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_i) (__xal_var_n))) then (true) else ((if ((!(_root_.WebHeaderGuardProofs.AlienNative.web_types_header_val_byte_ok_p (_root_.Int64.ofInt ((_root_.Int.ofNat ((_root_.AlienTypedPrelude.aStrByteAtI (__xal_var_s) ((__xal_var_i).toInt))).toNat)))))) then (false) else ((web_types_header_val_loop __xal_fuel __xal_var_s (_root_.AlienTypedPrelude.aFx61Add (__xal_var_i) ((_root_.Int64.ofInt ((1 : _root_.Int))))) __xal_var_n)))))

-- [unbridged: manual conditional AVal/fuel bridge required; fueled native def web_types_header_val_loop]

def web_types_valid_header_val_p (fuel : _root_.Nat) (__xal_var_val : (_root_.Array _root_.UInt8)) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Le ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_val).size)))) ((_root_.Int64.ofInt ((8192 : _root_.Int)))))) && ((web_types_header_val_loop fuel __xal_var_val (_root_.Int64.ofInt ((0 : _root_.Int))) (_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_val).size))))))

-- [unbridged: manual conditional AVal bridge required; reason: web_types_valid_header_val_p outside total auto-bridge fragment]

end AlienNative

end WebHeaderGuardProofs
-- END EXTRACTED APP_BIND

namespace WebHeaderGuardProofs

open AlienPrelude AlienTypedPrelude

-- BEGIN SUPPORT
/-! ## Support: facts that hold for any byte test the loop is given -/

/-- Two fixnums compare with `fx<=` as integers do. -/
private theorem fxLe_int {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b) :
    aFxLe (AVal.int a) (AVal.int b) = aBool (decide (a <= b)) := by
  simp only [aFxLe, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb, Bool.and_self, ite_true]

/-- Two fixnums compare with `fx>=` as integers do. -/
private theorem fxGe_int {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b) :
    aFxGe (AVal.int a) (AVal.int b) = aBool (decide (a >= b)) := by
  simp only [aFxGe, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb, Bool.and_self, ite_true]

/-- Two fixnums compare with `fx=` as integers do. -/
private theorem fxEq_int {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b) :
    aFxEq (AVal.int a) (AVal.int b) = aBool (decide (a = b)) := by
  simp only [aFxEq, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb, Bool.and_self, ite_true]

/-- A natural number below 2^60 is a fixnum. -/
private theorem fix_nat {n : Nat} (h : n < 1152921504606846976) : alienInFix61 (Int.ofNat n) := by
  unfold alienInFix61 aFxHalf; simp only [Int.ofNat_eq_natCast]; omega

/-- A nonnegative literal below 2^60 is a fixnum. -/
private theorem fix_lit (n : Int) (h : 0 <= n /\ n < 1152921504606846976) : alienInFix61 n := by
  unfold alienInFix61 aFxHalf; omega

/-- An embedded byte string passes the extracted `str` parameter guard. -/
private theorem aOfStr_guard (s : Array UInt8) : aIsStr (aOfStr s) = true := rfl

/-- The value of an extracted three-way `or` whose middle arm is an `and`. -/
private theorem or_and_shape (p q r u : Bool) :
    (if aTruth (aBool p) then aBool p else
      if aTruth (if aTruth (aBool q) then aBool r else AVal.nil) then
        (if aTruth (aBool q) then aBool r else AVal.nil) else aBool u) =
    aBool (p || (q && r) || u) := by
  cases p <;> cases q <;> cases r <;> cases u <;> rfl

variable [AValModel]

/-- The extracted byte test read back as a Boolean for one string byte. -/
def byteOk (b : UInt8) : Bool := aTruth (web_types_header_val_byte_ok_p (aOfU8 b))

/-- The extracted loop accepts exactly when it has fuel to reach the end and every remaining byte passes. -/
private theorem loop_spec (s : Array UInt8) (hs : s.size < 1152921504606846976) (fuel : Nat) :
    forall i : Nat, i <= s.size ->
      web_types_header_val_loop fuel (aOfStr s) (AVal.int (Int.ofNat i))
        (AVal.int (Int.ofNat s.size)) =
      aBool (decide (s.size - i < fuel) && (s.toList.drop i).all byteOk) := by
  induction fuel with
  | zero => intro i hi; simp [web_types_header_val_loop]
  | succ fuel ih =>
    intro i hi
    have fi : alienInFix61 (Int.ofNat i) := fix_nat (by omega)
    have fn : alienInFix61 (Int.ofNat s.size) := fix_nat hs
    have hstr : aIsStr (aOfStr s) = true := rfl
    have hge : aFxGe (AVal.int (Int.ofNat i)) (AVal.int (Int.ofNat s.size)) = aBool (decide (s.size <= i)) := by
      rw [fxGe_int fi fn]
      congr 1; apply Bool.eq_iff_iff.mpr; simp only [decide_eq_true_eq, Int.ofNat_eq_natCast]; omega
    unfold web_types_header_val_loop
    simp only [hstr, alien_in61_of_bounds fi, alien_in61_of_bounds fn,
      aGuard, aGuardTy, ite_true, hge, aTruth_aBool]
    by_cases hend : s.size <= i
    case pos =>
      have hnil : s.toList.drop i = [] := List.drop_eq_nil_of_le (by simpa using hend)
      have hf : s.size - i < fuel + 1 := by omega
      simp only [hend, hnil, hf, decide_true, ite_true, List.all_nil, Bool.and_self]
      rfl
    case neg =>
      have hlt : i < s.size := by omega
      have hnext : aFxAdd (AVal.int (Int.ofNat i)) (AVal.int 1) = AVal.int (Int.ofNat (i + 1)) := by
        have h1 : alienInFix61 (1 : Int) := by
          unfold alienInFix61 aFxHalf; omega
        have h2 : alienInFix61 (Int.ofNat i + 1) := by
          unfold alienInFix61 aFxHalf; simp only [Int.ofNat_eq_natCast]; omega
        simp only [aFxAdd, alien_isFix_of_bounds fi, alien_isFix_of_bounds h1,
          Bool.and_self, ite_true, aFxAddInt, alien_fxWrap_of_bounds fi,
          alien_fxWrap_of_bounds h1, alien_fxWrap_of_bounds h2]
        rfl
      have hdrop : s.toList.drop i = aStrByteAt s i :: s.toList.drop (i + 1) := by
        rw [List.drop_eq_getElem_cons (by simpa using hlt)]
        simp [aStrByteAt, Array.getD, hlt]
      rw [aCharCodeAt_aOfStr s i fi hlt, hnext, ih (i + 1) (by omega), hdrop]
      simp only [hend, decide_false, Bool.false_eq_true, ite_false, List.all_cons]
      have hf : decide (s.size - i < fuel + 1) = decide (s.size - (i + 1) < fuel) := by
        apply Bool.eq_iff_iff.mpr; simp only [decide_eq_true_eq]; omega
      rw [hf]
      have hnot : forall v : AVal, aTruth (aNot v) = !(aTruth v) := by
        intro v; cases v <;> rfl
      rw [hnot]
      show (if (!(byteOk (aStrByteAt s i))) = true then _ else _) = _
      cases byteOk (aStrByteAt s i) <;> simp

/-- One failing byte anywhere makes the extracted scan return nil, whatever the fuel. -/
private theorem loop_rejects (s : Array UInt8) (hs : s.size < 1152921504606846976) (fuel : Nat) (i : Nat)
    (b : UInt8) (hb : s[i]? = some b) (hbad : byteOk b = false) :
    web_types_header_val_loop fuel (aOfStr s) (AVal.int 0) (AVal.int (Int.ofNat s.size)) = AVal.nil := by
  have h := loop_spec s hs fuel 0 (Nat.zero_le _)
  have hall : (s.toList.drop 0).all byteOk = false := by
    rw [List.drop_zero, List.all_eq_false]
    have hmem : s.toList[i]? = some b := by rw [Array.getElem?_toList]; exact hb
    exact Exists.intro b (And.intro (List.mem_of_getElem? hmem) (by simp [hbad]))
  rw [hall, Bool.and_false] at h
  exact h

-- BEGIN CLAIMS
/-! ## Claims over the shipped `valid-header-val-p`, `header-val-loop` and `header-val-byte-ok-p` -/

omit [AValModel] in
/-- The byte test admits exactly HTAB, printable ASCII and obs-text, so no DEL and no C0 control other than HTAB. -/
theorem header_byte_admission_exact (b : UInt8) :
    web_types_header_val_byte_ok_p (aOfU8 b) =
      aBool (decide (b.toNat = 9 \/ (32 <= b.toNat /\ Not (b.toNat = 127)))) := by
  have hb := alien_u8_toNat_lt b
  have fb : alienInFix61 (Int.ofNat b.toNat) := fix_nat (by omega)
  have hint : aOfU8 b = AVal.int (Int.ofNat b.toNat) := rfl
  rw [hint]
  unfold web_types_header_val_byte_ok_p
  rw [alien_in61_of_bounds fb, alien_aGuard_true]
  rw [fxEq_int fb (fix_lit 9 (by decide)), fxGe_int fb (fix_lit 32 (by decide)),
    fxLe_int fb (fix_lit 126 (by decide)), fxGe_int fb (fix_lit 128 (by decide))]
  rw [or_and_shape]
  refine congrArg aBool (Bool.eq_iff_iff.mpr ?_)
  simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, Int.ofNat_eq_natCast]
  omega

/-- A value holding a carriage return is rejected. -/
theorem header_value_rejects_cr (s : Array UInt8) (hs : s.size < 1152921504606846976) (fuel : Nat)
    (i : Nat) (h : s[i]? = some 13) : web_types_valid_header_val_p fuel (aOfStr s) = AVal.nil := by
  unfold web_types_valid_header_val_p
  rw [aLen_aOfStr]
  simp only [aOfStr_guard, aGuardTy, ite_true]
  split
  . exact loop_rejects s hs fuel i 13 h (by decide)
  . rfl

/-- A value holding a line feed is rejected. -/
theorem header_value_rejects_lf (s : Array UInt8) (hs : s.size < 1152921504606846976) (fuel : Nat)
    (i : Nat) (h : s[i]? = some 10) : web_types_valid_header_val_p fuel (aOfStr s) = AVal.nil := by
  unfold web_types_valid_header_val_p
  rw [aLen_aOfStr]
  simp only [aOfStr_guard, aGuardTy, ite_true]
  split
  . exact loop_rejects s hs fuel i 10 h (by decide)
  . rfl

/-- A value holding a NUL is rejected. -/
theorem header_value_rejects_nul (s : Array UInt8) (hs : s.size < 1152921504606846976) (fuel : Nat)
    (i : Nat) (h : s[i]? = some 0) : web_types_valid_header_val_p fuel (aOfStr s) = AVal.nil := by
  unfold web_types_valid_header_val_p
  rw [aLen_aOfStr]
  simp only [aOfStr_guard, aGuardTy, ite_true]
  split
  . exact loop_rejects s hs fuel i 0 h (by decide)
  . rfl

/-- A value holding a DEL is rejected. -/
theorem header_value_rejects_del (s : Array UInt8) (hs : s.size < 1152921504606846976) (fuel : Nat)
    (i : Nat) (h : s[i]? = some 127) : web_types_valid_header_val_p fuel (aOfStr s) = AVal.nil := by
  unfold web_types_valid_header_val_p
  rw [aLen_aOfStr]
  simp only [aOfStr_guard, aGuardTy, ite_true]
  split
  . exact loop_rejects s hs fuel i 127 h (by decide)
  . rfl

/-- A value longer than 8192 bytes is rejected, whatever its bytes. -/
theorem header_value_length_bound (s : Array UInt8) (hs : s.size < 1152921504606846976) (fuel : Nat)
    (h : 8192 < s.size) : web_types_valid_header_val_p fuel (aOfStr s) = AVal.nil := by
  unfold web_types_valid_header_val_p
  rw [aLen_aOfStr]
  simp only [aOfStr_guard, aGuardTy, ite_true]
  have hle : aTruth (aFxLe (aOfInt (Int.ofNat s.size)) (AVal.int 8192)) = false := by
    rw [aOfInt, fxLe_int (fix_nat hs) (fix_lit 8192 (by decide)), aTruth_aBool]
    simp only [decide_eq_false_iff_not, Int.ofNat_eq_natCast]; omega
  rw [hle]; rfl

/-- With fuel for the whole value, acceptance is exactly the length bound plus the byte rule: nothing valid is lost. -/
theorem header_value_accept_exact (s : Array UInt8) (hs : s.size < 1152921504606846976) (fuel : Nat)
    (hf : s.size < fuel) :
    web_types_valid_header_val_p fuel (aOfStr s) =
      aBool (decide (s.size <= 8192) &&
        s.toList.all (fun b => decide (b.toNat = 9 \/ (32 <= b.toNat /\ Not (b.toNat = 127))))) := by
  have hle : aTruth (aFxLe (aOfInt (Int.ofNat s.size)) (AVal.int 8192)) = decide (s.size <= 8192) := by
    rw [aOfInt, fxLe_int (fix_nat hs) (fix_lit 8192 (by decide)), aTruth_aBool]
    apply Bool.eq_iff_iff.mpr; simp only [decide_eq_true_eq, Int.ofNat_eq_natCast]; omega
  have hloop := loop_spec s hs fuel 0 (Nat.zero_le _)
  have hbyte : byteOk = fun b => decide (b.toNat = 9 \/ (32 <= b.toNat /\ Not (b.toNat = 127))) := by
    funext b; unfold byteOk; rw [header_byte_admission_exact, aTruth_aBool]
  have hfuel : decide (s.size - 0 < fuel) = true := by simpa using hf
  rw [List.drop_zero, hbyte, hfuel, Bool.true_and] at hloop
  unfold web_types_valid_header_val_p
  rw [aLen_aOfStr]
  simp only [aOfStr_guard, aGuardTy, ite_true]
  rw [hle]; simp only [decide_eq_true_eq]
  by_cases hlen : s.size <= 8192
  . simp only [hlen, ite_true, decide_true, Bool.true_and]; exact hloop
  . simp only [hlen, ite_false, decide_false, Bool.false_and]; rfl

end WebHeaderGuardProofs
