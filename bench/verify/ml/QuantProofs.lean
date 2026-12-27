-- @alien-proof: proof-of-extracted
-- @alien-source: lib/ml/quant.aln
-- @alien-extraction-check: bench/verify/ml/check-quant-extraction.aln
-- The generated block captures the host-side layout and scheme decisions.
-- The native quantization daemon computes element values and scale values.

-- BEGIN EXTRACTED Quant
-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace QuantExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

structure MlQuantQuantweight where
  scheme : AVal
  n : Int
  k : Int
  group_size : Int
  w_handle : Int
  s_handle : Int
  weight_bytes : Int
  deriving Repr, DecidableEq

@[simp] def ml_quant_make_quantweight (__xal_var_scheme : AVal) (__xal_var_n : AVal) (__xal_var_k : AVal)
    (__xal_var_group_45_size : AVal) (__xal_var_w_45_handle : AVal) (__xal_var_s_45_handle : AVal)
    (__xal_var_weight_45_bytes : AVal) : AVal := (aGuardTy (aIsSym __xal_var_scheme) __xal_var_scheme (aGuard
    (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_k) (aGuard (aIn61 __xal_var_group_45_size) (aGuard (aIn61
    __xal_var_w_45_handle) (aGuard (aIn61 __xal_var_s_45_handle) (aGuard (aIn61 __xal_var_weight_45_bytes)
    (AVal.vec [AVal.sym "__struct_ml.quant/quantweight", __xal_var_scheme, __xal_var_n, __xal_var_k,
    __xal_var_group_45_size, __xal_var_w_45_handle, __xal_var_s_45_handle, __xal_var_weight_45_bytes]))))))))
@[simp] def ml_quant_quantweight_p : AVal -> AVal
  | AVal.vec [AVal.sym "__struct_ml.quant/quantweight", _, _, _, _, _, _, _] => aTrue
  | _ => AVal.nil
@[simp] def ml_quant_quantweight_scheme (v : AVal) : AVal :=
  match v with
  | AVal.err _ => aVecRef v (AVal.int 1)
  | _ => aGuardTy ((aIsBoxedStruct "__struct_ml.quant/quantweight" 7) v) v (let __xal_ret := (aVecRef v (AVal.int
    1)); (aGuardTy (aIsSym __xal_ret) __xal_ret __xal_ret))
@[simp] def ml_quant_quantweight_with_scheme (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct
    "__struct_ml.quant/quantweight" 7) v) v (aGuardTy (aIsSym nv) nv (aVecSet v (AVal.int 1) nv))
@[simp] def ml_quant_quantweight_n (v : AVal) : AVal :=
  match v with
  | AVal.err _ => aVecRef v (AVal.int 2)
  | _ => aGuardTy ((aIsBoxedStruct "__struct_ml.quant/quantweight" 7) v) v (aRet61 (aVecRef v (AVal.int 2)))
@[simp] def ml_quant_quantweight_with_n (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct
    "__struct_ml.quant/quantweight" 7) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 2) nv))
@[simp] def ml_quant_quantweight_k (v : AVal) : AVal :=
  match v with
  | AVal.err _ => aVecRef v (AVal.int 3)
  | _ => aGuardTy ((aIsBoxedStruct "__struct_ml.quant/quantweight" 7) v) v (aRet61 (aVecRef v (AVal.int 3)))
@[simp] def ml_quant_quantweight_with_k (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct
    "__struct_ml.quant/quantweight" 7) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 3) nv))
@[simp] def ml_quant_quantweight_group_size (v : AVal) : AVal :=
  match v with
  | AVal.err _ => aVecRef v (AVal.int 4)
  | _ => aGuardTy ((aIsBoxedStruct "__struct_ml.quant/quantweight" 7) v) v (aRet61 (aVecRef v (AVal.int 4)))
@[simp] def ml_quant_quantweight_with_group_size (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct
    "__struct_ml.quant/quantweight" 7) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 4) nv))
@[simp] def ml_quant_quantweight_w_handle (v : AVal) : AVal :=
  match v with
  | AVal.err _ => aVecRef v (AVal.int 5)
  | _ => aGuardTy ((aIsBoxedStruct "__struct_ml.quant/quantweight" 7) v) v (aRet61 (aVecRef v (AVal.int 5)))
@[simp] def ml_quant_quantweight_with_w_handle (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct
    "__struct_ml.quant/quantweight" 7) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 5) nv))
@[simp] def ml_quant_quantweight_s_handle (v : AVal) : AVal :=
  match v with
  | AVal.err _ => aVecRef v (AVal.int 6)
  | _ => aGuardTy ((aIsBoxedStruct "__struct_ml.quant/quantweight" 7) v) v (aRet61 (aVecRef v (AVal.int 6)))
@[simp] def ml_quant_quantweight_with_s_handle (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct
    "__struct_ml.quant/quantweight" 7) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 6) nv))
@[simp] def ml_quant_quantweight_weight_bytes (v : AVal) : AVal :=
  match v with
  | AVal.err _ => aVecRef v (AVal.int 7)
  | _ => aGuardTy ((aIsBoxedStruct "__struct_ml.quant/quantweight" 7) v) v (aRet61 (aVecRef v (AVal.int 7)))
@[simp] def ml_quant_quantweight_with_weight_bytes (v : AVal) (nv : AVal) : AVal := aGuardTy ((aIsBoxedStruct
    "__struct_ml.quant/quantweight" 7) v) v (aGuard (aIn61 nv) (aVecSet v (AVal.int 7) nv))

/-- Alien type: (scheme : AVal) -> Bool -/
def ml_quant_quant_ggml_scheme_p (__xal_var_scheme : AVal) : AVal :=
  (aGuardTy (aIsSym __xal_var_scheme) __xal_var_scheme (let __xal_or := (aEq __xal_var_scheme (AVal.sym
    "ggml_q8_0")); if aTruth __xal_or then __xal_or else (aEq __xal_var_scheme (AVal.sym "ggml_q4_0"))))

@[simp] def ml_quant_quant_ggml_scheme_p_typed (__xal_var_scheme : AVal) : Bool :=
  ((decide (__xal_var_scheme = (AVal.sym "ggml_q8_0"))) || (decide (__xal_var_scheme = (AVal.sym "ggml_q4_0"))))

/-- Alien type: (scheme : AVal) -> AVal -/
def ml_quant_resolve_pack_scheme (__xal_var_scheme : AVal) : AVal :=
  (aGuardTy (aIsSym __xal_var_scheme) __xal_var_scheme (let __xal_ret := (if aTruth (let __xal_or := (aEq
    __xal_var_scheme (AVal.sym "q8_0")); if aTruth __xal_or then __xal_or else (aEq __xal_var_scheme (AVal.sym
    "q8_vnni"))) then (aCons (AVal.sym "ok") (aCons (AVal.sym "q8_0") (AVal.int 0))) else (if aTruth
    (ml_quant_quant_ggml_scheme_p __xal_var_scheme) then (aCons (AVal.sym "ok") (aCons __xal_var_scheme (AVal.int
    32))) else (if aTruth (aEq __xal_var_scheme (AVal.sym "q4_g32")) then (aCons (AVal.sym "ok") (aCons (AVal.sym
    "q4_g32") (AVal.int 32))) else (if aTruth (aEq __xal_var_scheme (AVal.sym "q4_g64")) then (aCons (AVal.sym
    "ok") (aCons (AVal.sym "q4_g64") (AVal.int 64))) else (if aTruth (aEq __xal_var_scheme (AVal.sym "q4_g128"))
    then (aCons (AVal.sym "ok") (aCons (AVal.sym "q4_g128") (AVal.int 128))) else (aCons (AVal.sym "err")
    (aStrAppend (AVal.str ([113, 117, 97, 110, 116, 105, 122, 101, 45, 119, 101, 105, 103, 104, 116, 33, 58, 32,
    117, 110, 115, 117, 112, 112, 111, 114, 116, 101, 100, 32, 115, 99, 104, 101, 109, 101, 32] : List UInt8))
    (aSymToStr __xal_var_scheme)))))))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: (scheme : AVal) -> (k : Int) -> (gsz : Int) -> AVal -/
def ml_quant_packed_row_bytes (__xal_var_scheme : AVal) (__xal_var_k : AVal) (__xal_var_gsz : AVal) : AVal :=
  (aGuardTy (aIsSym __xal_var_scheme) __xal_var_scheme (aGuard (aIn61 __xal_var_k) (aGuard (aIn61 __xal_var_gsz)
    (if aTruth (aEq __xal_var_scheme (AVal.sym "ggml_q8_0")) then (aMul (aFxShr __xal_var_k (AVal.int 5))
    (AVal.int 34)) else (if aTruth (aEq __xal_var_scheme (AVal.sym "ggml_q4_0")) then (aMul (aFxShr __xal_var_k
    (AVal.int 5)) (AVal.int 18)) else (if aTruth (aFxEq __xal_var_gsz (AVal.int 0)) then (aAdd __xal_var_k
    (AVal.int 4)) else (aAdd (aFxShr __xal_var_k (AVal.int 1)) (aMul (aFxDiv __xal_var_k __xal_var_gsz) (AVal.int
    4)))))))))

/-- Alien type: (n : Int) -> AVal -/
def ml_quant_ggml_alloc_rows (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (if aTruth (aFxEq (aFxAnd __xal_var_n (AVal.int (-33554432))) (AVal.int 0)) then
    (aFxShl (aFxShr (aFxAdd __xal_var_n (AVal.int 31)) (AVal.int 5)) (AVal.int 5)) else (aMul (AVal.int 32) (aDiv
    (aAdd __xal_var_n (AVal.int 31)) (AVal.int 32)))))

def ml_quant_ggml_alloc_rows_int (__xal_var_n : Int) : Int :=
  (if (aFxWrap (aFxAndInt __xal_var_n (-33554432))) = (aFxWrap 0) then (aFxShlInt (aFxShrInt (aFxAddInt
    __xal_var_n 31) 5) 5) else (32 * (Int.fdiv (__xal_var_n + 31) 32)))

/-- Alien type: (qw : MlQuantQuantweight) -> List AVal -/
def ml_quant_quant_packed_extents (__xal_var_qw : AVal) : AVal :=
  (aGuardTy ((aIsBoxedStruct "__struct_ml.quant/quantweight" 7) __xal_var_qw) __xal_var_qw (let __xal_ret := (let
    __xal_var_sch := (ml_quant_quantweight_scheme __xal_var_qw); (let __xal_var_n := (ml_quant_quantweight_n
    __xal_var_qw); (let __xal_var_k := (ml_quant_quantweight_k __xal_var_qw); (let __xal_var_gs :=
    (ml_quant_quantweight_group_size __xal_var_qw); (let __xal_var_fast := (aFxEq (aFxAnd (aFxOr __xal_var_n
    __xal_var_k) (AVal.int (-33554432))) (AVal.int 0)); (if aTruth (ml_quant_quant_ggml_scheme_p __xal_var_sch)
    then (if aTruth __xal_var_fast then (let __xal_var_blocks := (aFxMul (aFxShl (aFxShr (aFxAdd __xal_var_n
    (AVal.int 31)) (AVal.int 5)) (AVal.int 5)) (aFxShr __xal_var_k (AVal.int 5))); (aList [(AVal.str ([117, 56] :
    List UInt8)), (aFxShl __xal_var_blocks (if aTruth (aEq __xal_var_sch (AVal.sym "ggml_q8_0")) then (AVal.int 5)
    else (AVal.int 4))), (AVal.str ([102, 49, 54] : List UInt8)), __xal_var_blocks])) else (let __xal_var_blocks
    := (aMul (ml_quant_ggml_alloc_rows __xal_var_n) (aFxDiv __xal_var_k (AVal.int 32))); (aList [(AVal.str ([117,
    56] : List UInt8)), (aMul __xal_var_blocks (if aTruth (aEq __xal_var_sch (AVal.sym "ggml_q8_0")) then
    (AVal.int 32) else (AVal.int 16))), (AVal.str ([102, 49, 54] : List UInt8)), __xal_var_blocks]))) else (if
    aTruth (aFxEq __xal_var_gs (AVal.int 0)) then (aList [(AVal.str ([117, 56] : List UInt8)), (if aTruth
    __xal_var_fast then (aFxMul __xal_var_n __xal_var_k) else (aMul __xal_var_n __xal_var_k)), (AVal.str ([102,
    51, 50] : List UInt8)), __xal_var_n]) else (if aTruth __xal_var_fast then (aList [(AVal.str ([117, 56] : List
    UInt8)), (aFxMul __xal_var_n (aFxShr __xal_var_k (AVal.int 1))), (AVal.str ([102, 51, 50] : List UInt8)),
    (aFxMul __xal_var_n (aFxDiv __xal_var_k __xal_var_gs))]) else (aList [(AVal.str ([117, 56] : List UInt8)),
    (aMul __xal_var_n (aFxDiv __xal_var_k (AVal.int 2))), (AVal.str ([102, 51, 50] : List UInt8)), (aMul
    __xal_var_n (aFxDiv __xal_var_k __xal_var_gs))]))))))))); (aGuardTy (aIsList __xal_ret) __xal_ret __xal_ret)))

namespace AlienNative

-- [alien-lean --typed] omitted QuantExtracted.AlienNative.ml_quant_quant_ggml_scheme_p: unsupported parameter or
--  return type
-- [alien-lean --typed] omitted QuantExtracted.AlienNative.ml_quant_resolve_pack_scheme: unsupported parameter or
--  return type
-- [alien-lean --typed] omitted QuantExtracted.AlienNative.ml_quant_packed_row_bytes: unsupported parameter or
--  return type
def ml_quant_ggml_alloc_rows (__xal_var_n : _root_.Int64) : _root_.AlienPrelude.AVal :=
  (_root_.AlienTypedPrelude.aOfInt ((if ((_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61And
    (__xal_var_n) ((_root_.Int64.ofInt (((-33554432) : _root_.Int)))))) ((_root_.Int64.ofInt ((0 :
    _root_.Int)))))) then (((_root_.AlienTypedPrelude.aFx61ShlLit ((_root_.AlienTypedPrelude.aFx61ShrLit
    ((_root_.AlienTypedPrelude.aFx61Add (__xal_var_n) ((_root_.Int64.ofInt ((31 : _root_.Int)))))) 5)) 5)).toInt)
    else ((((32 : _root_.Int)) * ((_root_.Int.fdiv ((((__xal_var_n).toInt) + ((31 : _root_.Int)))) ((32 :
    _root_.Int)))))))))

-- [unbridged: manual conditional AVal bridge required; reason: ml_quant_ggml_alloc_rows outside total auto-bridge
--  fragment]

-- [alien-lean --typed] omitted QuantExtracted.AlienNative.ml_quant_quant_packed_extents: unsupported parameter or
--  return type
end AlienNative

end QuantExtracted
-- END EXTRACTED Quant

namespace QuantExtractedProofs

open AlienPrelude QuantExtracted
private abbrev rowBytes [AValModel] (scheme : String) (k gsz : Int) :=
  ml_quant_packed_row_bytes (.sym scheme) (.int k) (.int gsz)

private abbrev allocRows (n : Int) := ml_quant_ggml_alloc_rows (.int n)

private abbrev Fix (x : Int) := 0 <= x ∧ x < aFxHalf

private theorem in61 {x : Int} (h : Fix x) : aIn61 (.int x) = true := by
  simp only [aIn61, decide_eq_true_eq]
  unfold Fix aFxHalf at h
  omega

private theorem isFix {x : Int} (h : Fix x) : aIsFix x = true := by
  simp only [aIsFix, decide_eq_true_eq]
  omega

private theorem wrap [AValModel] {x : Int} (h : Fix x) : aFxWrap x = x :=
  aFxWrap_of_bounds (by omega) h.2

private theorem divFix {x d : Int} (hx : Fix x) (hd : 0 < d) : Fix (x / d) :=
  ⟨Int.ediv_nonneg hx.1 (by omega), Int.lt_of_le_of_lt (Int.ediv_le_self d hx.1) hx.2⟩

private theorem fdivPos (x : Int) {d : Int} (hd : 0 < d) : Int.fdiv x d = x / d := by
  rw [Int.fdiv_eq_ediv]
  simp [Int.le_of_lt hd]

private theorem shr1 [AValModel] {x : Int} (h : Fix x) : aFxShr (.int x) (.int 1) = .int (x / 2) := by
  simp only [aFxShr, isFix h, show aIsFix 1 = true by decide, Bool.and_self, ite_true,
    AVal.int.injEq, aFxShrInt, wrap h]
  change aFxWrap (Int.fdiv x 2) = x / 2
  rw [fdivPos x (by decide), wrap (divFix h (by decide))]

private theorem shr5 [AValModel] {x : Int} (h : Fix x) : aFxShr (.int x) (.int 5) = .int (x / 32) := by
  simp only [aFxShr, isFix h, show aIsFix 5 = true by decide, Bool.and_self, ite_true,
    AVal.int.injEq, aFxShrInt, wrap h]
  change aFxWrap (Int.fdiv x 32) = x / 32
  rw [fdivPos x (by decide), wrap (divFix h (by decide))]

private theorem divExact [AValModel] {x d : Int} (hx : Fix x) (hd : Fix d) (hp : 0 < d) :
    aFxDiv (.int x) (.int d) = .int (x / d) := by
  have nz : (d == 0) = false := by simpa using Int.ne_of_gt hp
  simp only [aFxDiv, isFix hx, isFix hd, Bool.and_self, Bool.not_true, Bool.false_eq_true,
    ite_false, nz, fdivPos x hp, wrap (divFix hx hp)]

variable [AValModel]

/-- The GGUF classifier accepts exactly the two shipped block schemes. -/
theorem ggml_scheme_iff (scheme : String) :
    aTruth (ml_quant_quant_ggml_scheme_p (.sym scheme)) = true ↔
      scheme = "ggml_q8_0" ∨ scheme = "ggml_q4_0" := by
  by_cases h8 : scheme = "ggml_q8_0"
  · simp [h8, ml_quant_quant_ggml_scheme_p]
  · by_cases h4 : scheme = "ggml_q4_0" <;> simp [h8, h4, ml_quant_quant_ggml_scheme_p]

/-- VNNI selects the ordinary Q8 pack and its per-row scale layout. -/
theorem q8_alias (scheme : String) (hs : scheme = "q8_0" ∨ scheme = "q8_vnni") :
    ml_quant_resolve_pack_scheme (.sym scheme) = .pair (.sym "ok") (.pair (.sym "q8_0") (.int 0)) := by
  rcases hs with rfl | rfl <;> rfl

/-- Each grouped Q4 scheme resolves to its own pack and group width. -/
theorem q4_groups (scheme : String) (g : Int)
    (hs : (scheme = "q4_g32" ∧ g = 32) ∨ (scheme = "q4_g64" ∧ g = 64) ∨ (scheme = "q4_g128" ∧ g = 128)) :
    ml_quant_resolve_pack_scheme (.sym scheme) = .pair (.sym "ok") (.pair (.sym scheme) (.int g)) := by
  rcases hs with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ <;> rfl

/-- Each complete GGUF block contributes its encoded weights and one two-byte scale. -/
theorem ggml_row_bytes (k : Int) (hk : Fix k) :
    rowBytes "ggml_q8_0" k 32 = .int (34 * (k / 32)) ∧
    rowBytes "ggml_q4_0" k 32 = .int (18 * (k / 32)) := by
  have hg : aIn61 (.int 32) = true := by decide
  have same8 : aTruth (aEq (.sym "ggml_q8_0") (.sym "ggml_q8_0")) = true := by decide
  have same4 : aTruth (aEq (.sym "ggml_q4_0") (.sym "ggml_q4_0")) = true := by decide
  have diff : aTruth (aEq (.sym "ggml_q4_0") (.sym "ggml_q8_0")) = false := by decide
  constructor <;>
    simp only [rowBytes, ml_quant_packed_row_bytes, aIsSym, aGuardTy, in61 hk, hg, aGuard,
      Bool.false_eq_true, ite_true, ite_false, same8, same4, diff, shr5 hk, aMul, AVal.int.injEq] <;> omega

/-- Q8 stores one byte per weight and one four-byte scale per row. -/
theorem q8_row_bytes (k : Int) (hk : Fix k) :
    rowBytes "q8_0" k 0 = .int (k + 4) := by
  have h0 : aIn61 (.int 0) = true := by decide
  simp only [rowBytes, ml_quant_packed_row_bytes, aIsSym, aGuardTy, in61 hk, h0, aGuard, ite_true]
  rfl

/-- Every scheme outside the GGML pair with a positive fixnum group size takes this branch, for any fixnum row
width. The size is exactly what production computes: one byte per complete pair plus four scale bytes per complete
group, with both divisions truncating, whether or not the row is aligned to the group. -/
theorem q4_row_bytes (scheme : String) (k g : Int) (hk : Fix k) (hg : Fix g) (hp : 0 < g)
    (h8 : scheme ≠ "ggml_q8_0") (h4 : scheme ≠ "ggml_q4_0") :
    rowBytes scheme k g = .int (k / 2 + 4 * (k / g)) := by
  have nz : aTruth (aFxEq (.int g) (.int 0)) = false := by
    simp only [aFxEq, isFix hg, show aIsFix 0 = true by decide, Bool.and_self, ite_true]
    simp [Int.ne_of_gt hp]
  have hne8 : aTruth (aEq (.sym scheme) (.sym "ggml_q8_0")) = false := by simp [h8]
  have hne4 : aTruth (aEq (.sym scheme) (.sym "ggml_q4_0")) = false := by simp [h4]
  simp only [rowBytes, ml_quant_packed_row_bytes, aIsSym, aGuardTy, aGuard, in61 hk, in61 hg,
    Bool.false_eq_true, ite_true,
    ite_false, hne8, hne4, nz, shr1 hk, divExact hk hg hp, aAdd, aMul, AVal.int.injEq]
  omega

private theorem add31 {n : Int} (hn : Fix n) (h : Fix (n + 31)) :
    aFxAdd (.int n) (.int 31) = .int (n + 31) := by
  simp only [aFxAdd, isFix hn, show aIsFix 31 = true by decide, Bool.and_self, ite_true, aFxAddInt,
    wrap hn, show aFxWrap 31 = 31 by decide, wrap h]

private theorem shl5 {x : Int} (hx : Fix x) (hp : Fix (32 * x)) :
    aFxShl (.int x) (.int 5) = .int (32 * x) := by
  simp only [aFxShl, isFix hx, show aIsFix 5 = true by decide, Bool.and_self, ite_true, AVal.int.injEq, aFxShlInt]
  change aFxWrap (Int.ofNat ((x % aFxModVal).toNat <<< 5)) = 32 * x
  have hmod : x % aFxModVal = x := Int.emod_eq_of_lt hx.1 (by have := hx.2; unfold aFxHalf aFxModVal at *; omega)
  rw [hmod, Nat.shiftLeft_eq]
  change aFxWrap (↑(x.toNat * 32)) = 32 * x
  rw [Int.natCast_mul, Int.toNat_of_nonneg hx.1]
  change aFxWrap (x * 32) = 32 * x
  rw [Int.mul_comm, wrap hp]

/-- Both allocation branches round up to a complete 32-row panel when the sum fits a fixnum. -/
theorem ggml_rows_exact (n : Int) (hn : Fix n) (h : Fix (n + 31)) :
    allocRows n = .int (32 * ((n + 31) / 32)) := by
  have rout : Fix (32 * ((n + 31) / 32)) := by
    unfold Fix at *
    omega
  simp only [allocRows, ml_quant_ggml_alloc_rows, aGuard, in61 hn, ite_true]
  split
  · rw [add31 hn h, shr5 h, shl5 (divFix h (by decide)) rout]
  · simp [fdivPos (n + 31) (show 0 < (32 : Int) by decide)]

private abbrev weight [AValModel] (scheme : String) (n k g : Int) :=
  ml_quant_make_quantweight (.sym scheme) (.int n) (.int k) (.int g) (.int 0) (.int 0) (.int 0)

private abbrev extents32 (weights scales : Int) :=
  aList [.str [117, 56], .int weights, .str [102, 51, 50], .int scales]

private theorem mulExact {a b : Int} (ha : Fix a) (hb : Fix b) (hp : Fix (a * b)) :
    aFxMul (.int a) (.int b) = .int (a * b) := by
  simp only [aFxMul, isFix ha, isFix hb, Bool.and_self, ite_true, aFxMulInt, wrap ha, wrap hb, wrap hp]

/-- Fast and fallback Q8 extents agree on the byte count and expose one f32 scale per row. -/
theorem q8_extents (n k : Int) (hn : Fix n) (hk : Fix k) (hp : Fix (n * k)) :
    ml_quant_quant_packed_extents (weight "q8_0" n k 0) = extents32 (n * k) n := by
  let boxed := AVal.vec [.sym "__struct_ml.quant/quantweight", .sym "q8_0", .int n, .int k,
    .int 0, .int 0, .int 0, .int 0]
  have ctor : weight "q8_0" n k 0 = boxed := by
    simp only [weight, ml_quant_make_quantweight, aIsSym, aGuardTy, aGuard, in61 hn, in61 hk,
      show aIn61 (.int 0) = true by decide, ite_true]
    rfl
  have guarded : aIsBoxedStruct "__struct_ml.quant/quantweight" 7 boxed = true := rfl
  have scheme : ml_quant_quantweight_scheme boxed = .sym "q8_0" := rfl
  have nr : ml_quant_quantweight_n boxed = .int n := by
    change aRet61 (.int n) = .int n
    simp only [aRet61, in61 hn, ite_true]
  have kr : ml_quant_quantweight_k boxed = .int k := by
    change aRet61 (.int k) = .int k
    simp only [aRet61, in61 hk, ite_true]
  have gr : ml_quant_quantweight_group_size boxed = .int 0 := rfl
  rw [ctor]
  simp only [ml_quant_quant_packed_extents, aGuardTy, guarded, ite_true, scheme, nr, kr, gr]
  have nonGgml : aTruth (ml_quant_quant_ggml_scheme_p (.sym "q8_0")) = false := rfl
  have noGroups : aTruth (aFxEq (.int 0) (.int 0)) = true := rfl
  simp only [nonGgml, noGroups, Bool.false_eq_true, ite_false, ite_true, mulExact hn hk hp, aMul, ite_self]
  rfl

end QuantExtractedProofs
