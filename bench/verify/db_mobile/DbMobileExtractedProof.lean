-- @alien-proof: extracted
import DbMobileExtracted
import AlienTypedPrelude

/-
  Formal safety and algebraic proofs directly over shipped AlienDB Mobile code
  mechanically extracted by `alien-lean` from seven production `lib/db_mobile/*.aln`
  modules (zero hand-transcribed models, Init-only Lean 4.36.0):
    1. `lib/db_mobile/scalar.aln`    -- 60-bit u60 / 61-bit i61 scalar bounds & predicate
    2. `lib/db_mobile/registers.aln` -- HLC ceiling/validity/total order, RegVer total order,
       `LiveReg` delete-dominant join semilattice (commutative, associative, idempotent,
       bottom identity), 120-bit `RowDigest` XOR Abelian group, and 61-bit `MixedKey`
       `xorshr31` involution & `mul-mod-2p61` exact modular bijection
    3. `lib/db_mobile/sync_tree.aln` -- Fingerprint-tree leaf/merge/depth invariants
    4. `lib/db_mobile/log.aln`       -- ADML v1 size caps and 1..5 opcode partition
    5. `lib/db_mobile/proto.aln`     -- ADMQ/ADMR v1 caps, 5-range opcode partition, status
       bounds, and wasm32 12 MiB combined wire + decode budget safety (`admq-wasm-budget`)
    6. `lib/db_mobile/admit.aln`     -- Log/segment/frame admission caps & `fresh-ckpt-net-gain`
    7. `lib/db_mobile/sync.aln`      -- ADMC v1 sync protocol limits and pass caps
-/

set_option maxRecDepth 4096
set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedSectionVars false

namespace DbMobileExtractedProof

open AlienPrelude
open AlienTypedPrelude
open DbMobileExtracted

variable [AValModel]

-- ---------------------------------------------------------------------------
-- Shared 61-bit fixnum, AVal struct accessor, and bitwise helpers
-- ---------------------------------------------------------------------------

/-- Signed 61-bit Alien fixnum domain: `[-2^60, 2^60 - 1]`. -/
def inFix61 (n : Int) : Prop := -aFxHalf <= n /\ n < aFxHalf

/-- Canonical `AVal` tag for `Liveness.livealive`. -/
def avalLiveAlive : AVal := AVal.vec [AVal.err "__data_8:liveness:livealive"]

/-- Canonical `AVal` tag for `Liveness.livedeleted`. -/
def avalLiveDeleted : AVal := AVal.vec [AVal.err "__data_8:liveness:livedeleted"]

/-- Embed `Liveness` into its exact extracted `AVal` representation. -/
def livenessToAVal : Liveness -> AVal
  | .livealive => avalLiveAlive
  | .livedeleted => avalLiveDeleted

/-- Construct a valid boxed `LiveReg` `AVal` from fix61 `(hlc, replica)` and `Liveness`. -/
def mkLiveRegAVal (h r : Int) (st : Liveness) : AVal :=
  make_livereg (make_regver (AVal.int h) (AVal.int r)) (livenessToAVal st)

/-- 61-bit unsigned integer value of `(hi31, lo30)`. -/
def mkVal (hi31 lo30 : Nat) : Nat := hi31 * 1073741824 + lo30

private theorem f61 {n : Int} (h1 : -1152921504606846976 <= n) (h2 : n < 1152921504606846976) : inFix61 n :=
  And.intro h1 h2

private theorem fix {n : Int} (h : inFix61 n) : aIsFix n = true := alien_isFix_of_bounds h

private theorem in61 {n : Int} (h : inFix61 n) : aIn61 (AVal.int n) = true := alien_in61_of_bounds h

private theorem in64 {n : Int} (h : inFix61 n) : aIn64 (AVal.int n) = true := by
  unfold inFix61 aFxHalf at h; simp only [aIn64, decide_eq_true_eq]; omega

private theorem fxW {n : Int} (h : inFix61 n) : aFxWrap n = n := alien_fxWrap_of_bounds h

private theorem ret61 {n : Int} (h : inFix61 n) : aRet61 (AVal.int n) = AVal.int n := alien_ret61_of_bounds h

private theorem raw2 (tag : String) (x y : AVal) : aIsRawStruct 0 tag 2 (AVal.rawStruct 0 tag [x, y]) = true := by
  simp [aIsRawStruct]

private theorem box2 (tag : String) (x y : AVal) : aIsBoxedStruct tag 2 (AVal.vec [AVal.sym tag, x, y]) = true := by
  simp [aIsBoxedStruct]

private theorem acc (a b : Int) :
    hlc_ms (AVal.rawStruct 0 "__struct_hlc" [AVal.int a, AVal.int b]) = AVal.int a /\
    hlc_counter (AVal.rawStruct 0 "__struct_hlc" [AVal.int a, AVal.int b]) = AVal.int b /\
    regver_hlc (AVal.rawStruct 0 "__struct_regver" [AVal.int a, AVal.int b]) = AVal.int a /\
    regver_replica (AVal.rawStruct 0 "__struct_regver" [AVal.int a, AVal.int b]) = AVal.int b /\
    rowdigest_hi60 (AVal.rawStruct 0 "__struct_rowdigest" [AVal.int a, AVal.int b]) = AVal.int a /\
    rowdigest_lo60 (AVal.rawStruct 0 "__struct_rowdigest" [AVal.int a, AVal.int b]) = AVal.int b /\
    mixedkey_hi31 (AVal.rawStruct 0 "__struct_mixedkey" [AVal.int a, AVal.int b]) = AVal.int a /\
    mixedkey_lo30 (AVal.rawStruct 0 "__struct_mixedkey" [AVal.int a, AVal.int b]) = AVal.int b :=
  And.intro rfl (And.intro rfl (And.intro rfl (And.intro rfl (And.intro rfl (And.intro rfl (And.intro rfl rfl))))))

private theorem fxCmp {a b : Int} (ha : inFix61 a) (hb : inFix61 b) :
    aFxLt (AVal.int a) (AVal.int b) = aBool (decide (a < b)) /\ aFxGt (AVal.int a) (AVal.int b) = aBool (decide (a >
      b)) /\
    aFxLe (AVal.int a) (AVal.int b) = aBool (decide (a <= b)) /\
    aFxGe (AVal.int a) (AVal.int b) = aBool (decide (a >= b)) /\ aFxEq (AVal.int a) (AVal.int b) = aBool (decide (a =
      b)) /\
    aFxXor (AVal.int a) (AVal.int b) = AVal.int (aFxXorInt a b) /\ aFxShr (AVal.int a) (AVal.int b) = AVal.int
      (aFxShrInt a b) /\
    aFxSub (AVal.int a) (AVal.int b) = AVal.int (aFxSubInt a b) := by
  simp only [aFxLt, aFxGt, aFxLe, aFxGe, aFxEq, aFxXor, aFxShr, aFxSub, fix ha, fix hb, Bool.and_self, reduceIte,
    and_self]

private theorem bAndP {p : Prop} [Decidable p] (b : Bool) : (if p then aBool b else AVal.nil) = aBool (decide p && b)
    := by
  by_cases h : p <;> simp [h]

-- ===========================================================================
-- Section 1: Scalar Bounds (`lib/db_mobile/scalar.aln`)
-- ===========================================================================

/-- 1. Extracted scalar boundary constants equal exact `2^60 - 1` and `-2^60`. -/
theorem dbm_scalar_constants_exact :
    dbm_u60_max_typed = 1152921504606846975 /\
    dbm_i61_max_typed = 1152921504606846975 /\
    dbm_i61_min_typed = -1152921504606846976 /\
    dbm_i61_min_typed = -aFxHalf := by decide

/-- 2. `dbm_u60_valid_p_typed` characterizes `[0, 2^60 - 1]` exactly on `inFix61`. -/
theorem dbm_u60_valid_p_iff (n : Int) (hn : inFix61 n) :
    dbm_u60_valid_p_typed n = true <-> 0 <= n /\ n <= 1152921504606846975 := by
  simp only [dbm_u60_valid_p_typed, dbm_u60_max_typed, fxW hn, fxW (f61 (n := 0) (by omega) (by omega)),
    fxW (f61 (n := 1152921504606846975) (by omega) (by omega))]
  split <;> simp <;> omega

/-- 3. Boxed `AVal` `dbm_u60_valid_p` agrees with `dbm_u60_valid_p_typed` on all `inFix61`. -/
theorem dbm_u60_valid_p_aval_bridge (n : Int) (hn : inFix61 n) :
    aTruth (dbm_u60_valid_p (AVal.int n)) = dbm_u60_valid_p_typed n := by
  have h0 := f61 (n := 0) (by omega) (by omega); have hm := f61 (n := 1152921504606846975) (by omega) (by omega)
  simp only [dbm_u60_valid_p, dbm_u60_valid_p_typed, dbm_u60_max, dbm_u60_max_typed, in61 hn, ret61 hm,
    alien_aGuard_true, fxW hn, fxW h0, fxW hm, (fxCmp hn h0).2.2.2.1, (fxCmp hn hm).2.2.1, aTruth_aBool,
    alien_aBool_and_ite]
  by_cases hge : n >= 0 <;> simp [hge]

/-- 4. Concrete boundary checks for `dbm_u60_valid_p_typed`. -/
theorem dbm_u60_boundary_edges :
    dbm_u60_valid_p_typed (-1) = false /\
    dbm_u60_valid_p_typed 0 = true /\
    dbm_u60_valid_p_typed 1152921504606846975 = true := by decide

-- ===========================================================================
-- Section 2: HLC Validity & Total Order (`lib/db_mobile/registers.aln`)
-- ===========================================================================

/-- 5. Extracted HLC ceiling (`2^44 - 2^36`), max counter (`0xFFFF`), default skew, and u60 pack fit. -/
theorem hlc_constants_exact :
    hlc_ceiling_ms_typed = 2 ^ 44 - 2 ^ 36 /\
    hlc_max_counter_typed = 65535 /\
    hlc_default_max_skew_ms_typed = 86400000 /\
    (hlc_ceiling_ms_typed - 1) * 65536 + hlc_max_counter_typed <= dbm_u60_max_typed := by decide

/-- 6. Extracted `hlc_valid_p` holds iff `0 <= ms < HLC_CEILING_MS` and `0 <= counter <= 65535`. -/
theorem hlc_valid_p_iff (ms c : Int) (hms : inFix61 ms) (hc : inFix61 c) :
    aTruth (hlc_valid_p (make_hlc (AVal.int ms) (AVal.int c))) = true <->
    0 <= ms /\ ms < 17523466567680 /\ 0 <= c /\ c <= 65535 := by
  have h0 := f61 (n := 0) (by omega) (by omega); have hce := f61 (n := 17523466567680) (by omega) (by omega)
  have hmc := f61 (n := 65535) (by omega) (by omega)
  simp only [hlc_valid_p, hlc_ceiling_ms, hlc_max_counter, hlc_ceiling_ms_typed, hlc_max_counter_typed, make_hlc,
    in64 hms, in64 hc, alien_aGuard_true, raw2, alien_aGuardTy_true, (acc ms c).1, (acc ms c).2.1, ret61 hce, ret61 hmc,
    (fxCmp hms h0).2.2.2.1, (fxCmp hms hce).1, (fxCmp hc h0).2.2.2.1, (fxCmp hc hmc).2.2.1, aTruth_aBool,
    alien_aBool_and_ite, Bool.and_eq_true, decide_eq_true_eq, bAndP]

/-- 7. `hlc_zero` is exactly `(0, 0)`; boundary edges of extracted `hlc_valid_p`: zero &
    `(C-1, 0xFFFF)` valid; ceiling/overflow/negative rejected. -/
theorem hlc_valid_boundaries :
    hlc_zero_typed = Hlc.mk 0 0 /\
    hlc_zero = make_hlc (AVal.int 0) (AVal.int 0) /\
    aTruth (hlc_valid_p hlc_zero) = true /\
    aTruth (hlc_valid_p (make_hlc (AVal.int (hlc_ceiling_ms_typed - 1)) (AVal.int 65535))) = true /\
    aTruth (hlc_valid_p (make_hlc (AVal.int hlc_ceiling_ms_typed) (AVal.int 0))) = false /\
    aTruth (hlc_valid_p (make_hlc (AVal.int 0) (AVal.int 65536))) = false /\
    aTruth (hlc_valid_p (make_hlc (AVal.int (-1)) (AVal.int 0))) = false := by
  exact And.intro rfl (And.intro rfl (And.intro rfl (And.intro rfl (And.intro rfl (And.intro rfl rfl)))))

private theorem cmp_lt (x0 x1 y0 y1 : Int) : (if _h : x0 < y0 then (-1 : Int) else if _h : x0 > y0 then 1
    else if _h : x1 < y1 then -1 else if _h : x1 > y1 then 1 else 0) = if x0 < y0 \/ (x0 = y0 /\ x1 < y1) then -1
    else if x0 > y0 \/ (x0 = y0 /\ x1 > y1) then 1 else 0 := by
  by_cases h1 : x0 < y0 <;> by_cases h2 : x0 > y0 <;> by_cases h3 : x1 < y1 <;> by_cases h4 : x1 > y1 <;>
    simp [h1, h2, h3, h4] <;> omega

/-- 8. Extracted `cmp_pair_typed` is the ascending lexicographic total order (`-1 | 0 | 1`) on `inFix61` pairs. -/
theorem cmp_pair_total_order (a0 a1 b0 b1 c0 c1 : Int)
    (ha0 : inFix61 a0) (ha1 : inFix61 a1) (hb0 : inFix61 b0) (hb1 : inFix61 b1)
    (hc0 : inFix61 c0) (hc1 : inFix61 c1) :
    (cmp_pair_typed a0 a1 b0 b1 = -1 \/ cmp_pair_typed a0 a1 b0 b1 = 0 \/ cmp_pair_typed a0 a1 b0 b1 = 1) /\
    (cmp_pair_typed a0 a1 b0 b1 = 0 <-> a0 = b0 /\ a1 = b1) /\
    cmp_pair_typed a0 a1 b0 b1 = -cmp_pair_typed b0 b1 a0 a1 /\
    (cmp_pair_typed a0 a1 b0 b1 < 0 -> cmp_pair_typed b0 b1 c0 c1 < 0 -> cmp_pair_typed a0 a1 c0 c1 < 0) /\
    (cmp_pair_typed a0 a1 b0 b1 = -1 <-> a0 < b0 \/ (a0 = b0 /\ a1 < b1)) := by
  simp only [cmp_pair_typed, fxW ha0, fxW ha1, fxW hb0, fxW hb1, fxW hc0, fxW hc1, cmp_lt]
  refine And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ ?_))) <;> (repeat' split) <;> omega

private theorem cmp_pair_aval_eq {a0 a1 b0 b1 : Int}
    (ha0 : inFix61 a0) (ha1 : inFix61 a1) (hb0 : inFix61 b0) (hb1 : inFix61 b1) :
    cmp_pair (AVal.int a0) (AVal.int a1) (AVal.int b0) (AVal.int b1) = AVal.int (cmp_pair_typed a0 a1 b0 b1) := by
  simp only [cmp_pair, cmp_pair_typed, in61 ha0, in61 ha1, in61 hb0, in61 hb1, alien_aGuard_true, fxW ha0, fxW ha1,
    fxW hb0, fxW hb1, (fxCmp ha0 hb0).1, (fxCmp ha0 hb0).2.1, (fxCmp ha1 hb1).1, (fxCmp ha1 hb1).2.1, aTruth_aBool]
  by_cases c1 : a0 < b0 <;> by_cases c2 : a0 > b0 <;> by_cases c3 : a1 < b1 <;> by_cases c4 : a1 > b1 <;>
    simp [c1, c2, c3, c4, ret61 (f61 (n := -1) (by omega) (by omega)), ret61 (f61 (n := 1) (by omega) (by omega)),
      ret61 (f61 (n := 0) (by omega) (by omega))]

private theorem cmp_fix (a0 a1 b0 b1 : Int) : inFix61 (cmp_pair_typed a0 a1 b0 b1) := by
  unfold cmp_pair_typed inFix61 aFxHalf; repeat (split <;> try omega)

/-- 9. Extracted `hlc_cmp_typed` is a strict total order on `inFix61` HLCs and bridges to `AVal` `hlc_cmp`. -/
theorem hlc_cmp_strict_total_order (a b c : Hlc)
    (ham : inFix61 a.ms) (hac : inFix61 a.counter)
    (hbm : inFix61 b.ms) (hbc : inFix61 b.counter)
    (hcm : inFix61 c.ms) (hcc : inFix61 c.counter) :
    (hlc_cmp_typed a b = 0 <-> a = b) /\
    hlc_cmp_typed a b = -hlc_cmp_typed b a /\
    (hlc_cmp_typed a b < 0 -> hlc_cmp_typed b c < 0 -> hlc_cmp_typed a c < 0) /\
    (hlc_cmp_typed a b = -1 <-> a.ms < b.ms \/ (a.ms = b.ms /\ a.counter < b.counter)) /\
    hlc_cmp (make_hlc (AVal.int a.ms) (AVal.int a.counter))
            (make_hlc (AVal.int b.ms) (AVal.int b.counter)) = AVal.int (hlc_cmp_typed a b) := by
  have ht := cmp_pair_total_order a.ms a.counter b.ms b.counter c.ms c.counter ham hac hbm hbc hcm hcc
  refine And.intro ?_ (And.intro ht.2.2.1 (And.intro ht.2.2.2.1 (And.intro ht.2.2.2.2 ?_)))
  . cases a; cases b; simp only [hlc_cmp_typed] at ht |-; rw [ht.2.1]; simp
  simp only [hlc_cmp, hlc_cmp_typed, make_hlc, in64 ham, in64 hac, in64 hbm, in64 hbc, alien_aGuard_true, raw2,
    alien_aGuardTy_true, (acc a.ms a.counter).1, (acc a.ms a.counter).2.1, (acc b.ms b.counter).1,
    (acc b.ms b.counter).2.1, cmp_pair_aval_eq ham hac hbm hbc, ret61 (cmp_fix _ _ _ _)]

-- ===========================================================================
-- Section 3: LWW Register Version & `LiveReg` Semilattice (`registers.aln`)
-- ===========================================================================

/-- 10. `regver_bottom_p` holds iff `(hlc, replica) = (0, 0)`, and `regver_bottom` satisfies it. -/
theorem regver_bottom_p_iff (h r : Int) (hh : inFix61 h) (hr : inFix61 r) :
    (aTruth (regver_bottom_p (make_regver (AVal.int h) (AVal.int r))) = true <-> h = 0 /\ r = 0) /\
    aTruth (regver_bottom_p regver_bottom) = true := by
  refine And.intro ?_ rfl
  have h0 := f61 (n := 0) (by omega) (by omega)
  simp only [regver_bottom_p, make_regver, in64 hh, in64 hr, alien_aGuard_true, raw2, alien_aGuardTy_true,
    (acc h r).2.2.1, (acc h r).2.2.2.1, (fxCmp hh h0).2.2.2.2.1, (fxCmp hr h0).2.2.2.2.1, aTruth_aBool,
    alien_aBool_and_ite, Bool.and_eq_true, decide_eq_true_eq, bAndP]

/-- 11. Extracted `regver_cmp_typed` is a strict total order on `inFix61` register versions. -/
theorem regver_cmp_strict_total_order (a b c : Regver)
    (hah : inFix61 a.hlc) (har : inFix61 a.replica)
    (hbh : inFix61 b.hlc) (hbr : inFix61 b.replica)
    (hch : inFix61 c.hlc) (hcr : inFix61 c.replica) :
    (regver_cmp_typed a b = 0 <-> a = b) /\
    regver_cmp_typed a b = -regver_cmp_typed b a /\
    (regver_cmp_typed a b < 0 -> regver_cmp_typed b c < 0 -> regver_cmp_typed a c < 0) /\
    (regver_cmp_typed a b = -1 <-> a.hlc < b.hlc \/ (a.hlc = b.hlc /\ a.replica < b.replica)) := by
  have ht := cmp_pair_total_order a.hlc a.replica b.hlc b.replica c.hlc c.replica hah har hbh hbr hch hcr
  refine And.intro ?_ (And.intro ht.2.2.1 ht.2.2.2)
  cases a; cases b; simp only [regver_cmp_typed] at ht |-; rw [ht.2.1]; simp

/-- 12. Extracted `liveness_rank` maps `LiveAlive -> 0` and `LiveDeleted -> 1` in both typed and `AVal` views. -/
theorem liveness_rank_exact :
    liveness_rank_typed .livealive = 0 /\
    liveness_rank_typed .livedeleted = 1 /\
    liveness_rank avalLiveAlive = AVal.int 0 /\
    liveness_rank avalLiveDeleted = AVal.int 1 := by
  exact And.intro rfl (And.intro rfl (And.intro rfl rfl))

private theorem lr_facts {h r : Int} (hh : inFix61 h) (hr : inFix61 r) (st : Liveness) :
    aIsBoxedStruct "__struct_livereg" 2 (mkLiveRegAVal h r st) = true /\
    livereg_ver (mkLiveRegAVal h r st) = AVal.rawStruct 0 "__struct_regver" [AVal.int h, AVal.int r] /\
    livereg_state (mkLiveRegAVal h r st) = livenessToAVal st /\
    liveness_rank (livenessToAVal st) = AVal.int (liveness_rank_typed st) /\ inFix61 (liveness_rank_typed st) := by
  have e : mkLiveRegAVal h r st = AVal.vec [AVal.sym "__struct_livereg",
      AVal.rawStruct 0 "__struct_regver" [AVal.int h, AVal.int r], livenessToAVal st] := by
    simp only [mkLiveRegAVal, make_livereg, make_regver, in64 hh, in64 hr, alien_aGuard_true, raw2,
      alien_aGuardTy_true]; cases st <;> rfl
  rw [e]; cases st <;> exact And.intro rfl (And.intro rfl (And.intro rfl (And.intro rfl (f61 (by decide) (by decide)))))

private theorem live_reg_join_eval {ha ra hb rb : Int} (hha : inFix61 ha) (hra : inFix61 ra)
    (hhb : inFix61 hb) (hrb : inFix61 rb) (sa sb : Liveness) :
    live_reg_join (mkLiveRegAVal ha ra sa) (mkLiveRegAVal hb rb sb) =
    if ha > hb \/ (ha = hb /\ ra > rb) then mkLiveRegAVal ha ra sa
    else if ha < hb \/ (ha = hb /\ ra < rb) then mkLiveRegAVal hb rb sb
    else if liveness_rank_typed sa >= liveness_rank_typed sb then mkLiveRegAVal ha ra sa
    else mkLiveRegAVal hb rb sb := by
  have A := lr_facts hha hra sa; have B := lr_facts hhb hrb sb; have C := cmp_fix ha ra hb rb
  have h0 := f61 (n := 0) (by omega) (by omega)
  unfold live_reg_join
  simp only [A.1, B.1, alien_aGuardTy_true, A.2.1, B.2.1, A.2.2.1, B.2.2.1, A.2.2.2.1, B.2.2.2.1, regver_cmp, raw2,
    (acc ha ra).2.2.1, (acc ha ra).2.2.2.1, (acc hb rb).2.2.1, (acc hb rb).2.2.2.1, cmp_pair_aval_eq hha hra hhb hrb,
    ret61 C, (fxCmp C h0).1, (fxCmp C h0).2.1, (fxCmp A.2.2.2.2 B.2.2.2.2).2.2.2.1, aTruth_aBool]
  simp only [cmp_pair_typed, fxW hha, fxW hra, fxW hhb, fxW hrb, cmp_lt]
  by_cases c1 : ha > hb \/ (ha = hb /\ ra > rb)
  . simp only [c1, show Not (ha < hb \/ (ha = hb /\ ra < rb)) by omega, reduceIte, Int.reduceGT, Int.reduceLT,
      decide_true, decide_false, A.1, alien_aGuardTy_true]
  by_cases c2 : ha < hb \/ (ha = hb /\ ra < rb)
  . simp only [c1, c2, reduceIte, Int.reduceGT, Int.reduceLT, decide_true, decide_false, Bool.false_eq_true, B.1,
      alien_aGuardTy_true]
  by_cases c3 : liveness_rank_typed sa >= liveness_rank_typed sb <;> simp only [c1, c2, c3, reduceIte, Int.reduceGT,
    Int.reduceLT, decide_true, decide_false, Bool.false_eq_true, A.1, B.1, alien_aGuardTy_true]
/-- 13. Extracted `live_reg_join` is strictly commutative on all `inFix61` liveness registers. -/
theorem live_reg_join_comm (ha ra hb rb : Int) (sa sb : Liveness)
    (hha : inFix61 ha) (hra : inFix61 ra) (hhb : inFix61 hb) (hrb : inFix61 rb) :
    live_reg_join (mkLiveRegAVal ha ra sa) (mkLiveRegAVal hb rb sb) =
    live_reg_join (mkLiveRegAVal hb rb sb) (mkLiveRegAVal ha ra sa) := by
  rw [live_reg_join_eval hha hra hhb hrb sa sb, live_reg_join_eval hhb hrb hha hra sb sa]
  by_cases hgt : ha > hb \/ (ha = hb /\ ra > rb)
  . simp [hgt, show hb < ha \/ (hb = ha /\ rb < ra) by omega, show Not (hb > ha \/ (hb = ha /\ rb > ra)) by omega]
  by_cases hlt : ha < hb \/ (ha = hb /\ ra < rb)
  . simp [hgt, hlt, show hb > ha \/ (hb = ha /\ rb > ra) by omega]
  have e1 : ha = hb := by omega
  have e2 : ra = rb := by omega
  subst e1 e2; cases sa <;> cases sb <;> simp [liveness_rank_typed]
/-- 14. Extracted `live_reg_join` is strictly idempotent on all `inFix61` liveness registers. -/
theorem live_reg_join_idem (ha ra : Int) (sa : Liveness)
    (hha : inFix61 ha) (hra : inFix61 ra) :
    live_reg_join (mkLiveRegAVal ha ra sa) (mkLiveRegAVal ha ra sa) = mkLiveRegAVal ha ra sa := by
  rw [live_reg_join_eval hha hra hha hra sa sa]; simp
/-- 15. Extracted `live_reg_join` is strictly associative on all `inFix61` liveness registers. -/
theorem live_reg_join_assoc (ha ra hb rb hc rc : Int) (sa sb sc : Liveness)
    (hha : inFix61 ha) (hra : inFix61 ra) (hhb : inFix61 hb) (hrb : inFix61 rb)
    (hhc : inFix61 hc) (hrc : inFix61 rc) :
    live_reg_join (live_reg_join (mkLiveRegAVal ha ra sa) (mkLiveRegAVal hb rb sb)) (mkLiveRegAVal hc rc sc) =
    live_reg_join (mkLiveRegAVal ha ra sa) (live_reg_join (mkLiveRegAVal hb rb sb) (mkLiveRegAVal hc rc sc)) := by
  -- Reduce to total-order max on (hlc, replica, rank)
  let leq (h1 r1 : Int) (s1 : Liveness) (h2 r2 : Int) (s2 : Liveness) : Prop :=
    h1 < h2 \/ (h1 = h2 /\ r1 < r2) \/ (h1 = h2 /\ r1 = r2 /\ liveness_rank_typed s1 <= liveness_rank_typed s2)
  have hmax : forall (h1 r1 h2 r2 : Int) (s1 s2 : Liveness),
      inFix61 h1 -> inFix61 r1 -> inFix61 h2 -> inFix61 r2 ->
      live_reg_join (mkLiveRegAVal h1 r1 s1) (mkLiveRegAVal h2 r2 s2) =
      if leq h2 r2 s2 h1 r1 s1 then mkLiveRegAVal h1 r1 s1 else mkLiveRegAVal h2 r2 s2 := by
    intro h1 r1 h2 r2 s1 s2 hh1 hr1 hh2 hr2
    rw [live_reg_join_eval hh1 hr1 hh2 hr2 s1 s2]
    by_cases c1 : h1 > h2 \/ (h1 = h2 /\ r1 > r2)
    . have hl : leq h2 r2 s2 h1 r1 s1 := by dsimp [leq]; omega
      simp [c1, hl]
    . by_cases c2 : h1 < h2 \/ (h1 = h2 /\ r1 < r2)
      . have nl : Not (leq h2 r2 s2 h1 r1 s1) := by dsimp [leq]; omega
        simp [c1, c2, nl]
      . have eh : h1 = h2 := by omega
        have er : r1 = r2 := by omega
        subst eh; subst er
        by_cases c3 : liveness_rank_typed s1 >= liveness_rank_typed s2
        . have hl : leq h1 r1 s2 h1 r1 s1 := by dsimp only [leq]; omega
          rw [ite_eq_right c1, ite_eq_right c2, ite_eq_left c3, ite_eq_left hl]
        . have nl : Not (leq h1 r1 s2 h1 r1 s1) := by dsimp only [leq]; omega
          rw [ite_eq_right c1, ite_eq_right c2, ite_eq_right c3, ite_eq_right nl]
  have htrans : forall (h1 r1 h2 r2 h3 r3 : Int) (s1 s2 s3 : Liveness),
      leq h1 r1 s1 h2 r2 s2 -> leq h2 r2 s2 h3 r3 s3 -> leq h1 r1 s1 h3 r3 s3 := by
    intro h1 r1 h2 r2 h3 r3 s1 s2 s3 h12 h23
    dsimp only [leq] at h12 h23 |-; omega
  have htot : forall (h1 r1 h2 r2 : Int) (s1 s2 : Liveness),
      leq h1 r1 s1 h2 r2 s2 \/ leq h2 r2 s2 h1 r1 s1 := by
    intro h1 r1 h2 r2 s1 s2; dsimp only [leq]; omega
  have hanti : forall (h1 r1 h2 r2 : Int) (s1 s2 : Liveness),
      leq h1 r1 s1 h2 r2 s2 -> leq h2 r2 s2 h1 r1 s1 -> mkLiveRegAVal h1 r1 s1 = mkLiveRegAVal h2 r2 s2 := by
    intro h1 r1 h2 r2 s1 s2 h12 h21
    dsimp only [leq] at h12 h21
    have eh : h1 = h2 := by omega
    have er : r1 = r2 := by omega
    have es : s1 = s2 := by cases s1 <;> cases s2 <;> simp [liveness_rank_typed] at h12 h21 <;> first | rfl | omega
    subst eh; subst er; subst es; rfl
  rw [hmax ha ra hb rb sa sb hha hra hhb hrb, hmax hb rb hc rc sb sc hhb hrb hhc hrc]
  by_cases hab : leq hb rb sb ha ra sa
  . by_cases hbc : leq hc rc sc hb rb sb
    . have hac := htrans _ _ _ _ _ _ _ _ _ hbc hab
      simp only [hab, hbc, reduceIte]
      rw [hmax ha ra hc rc sa sc hha hra hhc hrc, hmax ha ra hb rb sa sb hha hra hhb hrb]
      simp only [hac, hab, reduceIte]
    . simp only [hab, hbc, reduceIte]
  . by_cases hbc : leq hc rc sc hb rb sb
    . simp only [hab, hbc, reduceIte]
      rw [hmax hb rb hc rc sb sc hhb hrb hhc hrc, hmax ha ra hb rb sa sb hha hra hhb hrb]
      simp only [hbc, hab, reduceIte]
    . have hba : leq ha ra sa hb rb sb := (htot _ _ _ _ _ _).resolve_right hab
      have hcb : leq hb rb sb hc rc sc := (htot _ _ _ _ _ _).resolve_right hbc
      have hca := htrans _ _ _ _ _ _ _ _ _ hba hcb
      simp only [hab, hbc, reduceIte]
      rw [hmax hb rb hc rc sb sc hhb hrb hhc hrc, hmax ha ra hc rc sa sc hha hra hhc hrc]
      by_cases hca' : leq hc rc sc ha ra sa
      . simp only [hbc, hca', reduceIte]
        exact (hanti _ _ _ _ _ _ hca hca').symm
      . simp only [hbc, hca', reduceIte]

/-- 16. Delete-dominance: on equal versions, `LiveDeleted` beats `LiveAlive` in both argument orders. -/
theorem live_reg_join_delete_dominant (h r : Int) (hh : inFix61 h) (hr : inFix61 r) :
    live_reg_join (mkLiveRegAVal h r .livealive) (mkLiveRegAVal h r .livedeleted) =
      mkLiveRegAVal h r .livedeleted /\
    live_reg_join (mkLiveRegAVal h r .livedeleted) (mkLiveRegAVal h r .livealive) =
      mkLiveRegAVal h r .livedeleted := by
  rw [live_reg_join_eval hh hr hh hr .livealive .livedeleted, live_reg_join_eval hh hr hh hr .livedeleted .livealive]
  simp [liveness_rank_typed]
/-- 17. `livereg_bottom` is a two-sided identity for `live_reg_join` on all non-negative `inFix61` registers. -/
theorem live_reg_join_bottom_ident (h r : Int) (sa : Liveness)
    (hh0 : 0 <= h) (hh : inFix61 h) (hr0 : 0 <= r) (hr : inFix61 r) :
    live_reg_join (mkLiveRegAVal h r sa) livereg_bottom = mkLiveRegAVal h r sa /\
    live_reg_join livereg_bottom (mkLiveRegAVal h r sa) = mkLiveRegAVal h r sa := by
  have h0 := f61 (n := 0) (by omega) (by omega)
  rw [show livereg_bottom = mkLiveRegAVal 0 0 .livealive from rfl, live_reg_join_eval hh hr h0 h0 sa .livealive,
    live_reg_join_eval h0 h0 hh hr .livealive sa]
  by_cases hgt : h > 0 \/ (h = 0 /\ r > 0)
  . simp [hgt, show Not (0 > h \/ (0 = h /\ 0 > r)) by omega, show 0 < h \/ (0 = h /\ 0 < r) by omega]
  have e1 : h = 0 := by omega
  have e2 : r = 0 := by omega
  subst e1 e2; cases sa <;> simp [liveness_rank_typed]

-- ===========================================================================
-- Section 4: 120-bit `RowDigest` XOR Abelian Group (`registers.aln`)
-- ===========================================================================

private theorem digest_xor_eval {ha la hb lb : Int} (hha : inFix61 ha) (hla : inFix61 la)
    (hhb : inFix61 hb) (hlb : inFix61 lb) :
    digest_xor (make_rowdigest (AVal.int ha) (AVal.int la)) (make_rowdigest (AVal.int hb) (AVal.int lb)) =
    make_rowdigest (AVal.int (aFxXorInt ha hb)) (AVal.int (aFxXorInt la lb)) := by
  have hx1 : inFix61 (aFxXorInt ha hb) := alien_fxWrap_bounds _
  have hx2 : inFix61 (aFxXorInt la lb) := alien_fxWrap_bounds _
  simp only [digest_xor, make_rowdigest, in64 hha, in64 hla, in64 hhb, in64 hlb, in64 hx1, in64 hx2, alien_aGuard_true,
    raw2, alien_aGuardTy_true, (acc ha la).2.2.2.2.1, (acc ha la).2.2.2.2.2.1, (acc hb lb).2.2.2.2.1,
    (acc hb lb).2.2.2.2.2.1, (fxCmp hha hhb).2.2.2.2.2.1, (fxCmp hla hlb).2.2.2.2.2.1]

private theorem aFxXorInt_comm (a b : Int) : aFxXorInt a b = aFxXorInt b a := by unfold aFxXorInt; rw [Nat.xor_comm]

private theorem aFxXorInt_self (a : Int) : aFxXorInt a a = 0 := by unfold aFxXorInt; rw [Nat.xor_self]; rfl

private theorem em (x : Int) : Int.emod x 2305843009213693952 = x % 2305843009213693952 := rfl

private theorem aFxXorInt_zero_right {a : Int} (ha : inFix61 a) : aFxXorInt a 0 = a := by
  unfold inFix61 aFxHalf at ha
  simp only [aFxXorInt, aFxModVal, aFxHalf, em, Int.zero_emod, Int.toNat_zero, Nat.xor_zero, aFxWrap,
    Int.ofNat_eq_natCast]
  rw [Int.toNat_of_nonneg (Int.emod_nonneg a (by omega))]; split <;> omega

private theorem aFxXorInt_assoc (a b c : Int) : aFxXorInt (aFxXorInt a b) c = aFxXorInt a (aFxXorInt b c) := by
  have hb : forall x : Int, (x % 2305843009213693952).toNat < 2305843009213693952 := fun x => by
    have := Int.emod_nonneg x (show Ne (2305843009213693952 : Int) 0 by decide)
    have := Int.emod_lt_of_pos x (show (0 : Int) < 2305843009213693952 by decide); omega
  have hs : forall x y : Int, ((aFxXorInt x y) % 2305843009213693952).toNat =
      (x % 2305843009213693952).toNat ^^^ (y % 2305843009213693952).toNat := fun x y => by
    have := Nat.xor_lt_two_pow (n := 61) (hb x) (hb y)
    simp only [aFxXorInt, aFxModVal, em, aFxWrap, Int.ofNat_eq_natCast]; split <;> omega
  simp only [aFxXorInt, aFxModVal, em] at hs |-
  rw [hs a b, hs b c, Nat.xor_assoc]

/-- 18. Extracted 120-bit `digest_xor` is commutative. -/
theorem digest_xor_comm (ha la hb lb : Int)
    (hha : inFix61 ha) (hla : inFix61 la) (hhb : inFix61 hb) (hlb : inFix61 lb) :
    digest_xor (make_rowdigest (AVal.int ha) (AVal.int la))
               (make_rowdigest (AVal.int hb) (AVal.int lb)) =
    digest_xor (make_rowdigest (AVal.int hb) (AVal.int lb))
               (make_rowdigest (AVal.int ha) (AVal.int la)) := by
  rw [digest_xor_eval hha hla hhb hlb, digest_xor_eval hhb hlb hha hla, aFxXorInt_comm ha hb, aFxXorInt_comm la lb]

/-- 19. Extracted 120-bit `digest_xor` is associative. -/
theorem digest_xor_assoc (ha la hb lb hc lc : Int)
    (hha : inFix61 ha) (hla : inFix61 la) (hhb : inFix61 hb) (hlb : inFix61 lb)
    (hhc : inFix61 hc) (hlc : inFix61 lc) :
    digest_xor (digest_xor (make_rowdigest (AVal.int ha) (AVal.int la))
                           (make_rowdigest (AVal.int hb) (AVal.int lb)))
               (make_rowdigest (AVal.int hc) (AVal.int lc)) =
    digest_xor (make_rowdigest (AVal.int ha) (AVal.int la))
               (digest_xor (make_rowdigest (AVal.int hb) (AVal.int lb))
                           (make_rowdigest (AVal.int hc) (AVal.int lc))) := by
  have w : forall x y : Int, inFix61 (aFxXorInt x y) := fun _ _ => alien_fxWrap_bounds _
  rw [digest_xor_eval hha hla hhb hlb, digest_xor_eval (w ha hb) (w la lb) hhc hlc, digest_xor_eval hhb hlb hhc hlc,
    digest_xor_eval hha hla (w hb hc) (w lb lc), aFxXorInt_assoc, aFxXorInt_assoc]

/-- 20. Extracted 120-bit `digest_xor` is self-inverse (`a ^ a = 0`). -/
theorem digest_xor_self_zero (ha la : Int) (hha : inFix61 ha) (hla : inFix61 la) :
    digest_xor (make_rowdigest (AVal.int ha) (AVal.int la))
               (make_rowdigest (AVal.int ha) (AVal.int la)) = rowdigest_zero := by
  rw [digest_xor_eval hha hla hha hla, aFxXorInt_self, aFxXorInt_self]; rfl

/-- 21. `rowdigest_zero` is a two-sided identity for extracted `digest_xor`. -/
theorem digest_xor_zero_ident (ha la : Int) (hha : inFix61 ha) (hla : inFix61 la) :
    digest_xor (make_rowdigest (AVal.int ha) (AVal.int la)) rowdigest_zero =
      make_rowdigest (AVal.int ha) (AVal.int la) /\
    digest_xor rowdigest_zero (make_rowdigest (AVal.int ha) (AVal.int la)) =
      make_rowdigest (AVal.int ha) (AVal.int la) := by
  have h0 := f61 (n := 0) (by omega) (by omega)
  rw [show rowdigest_zero = make_rowdigest (AVal.int 0) (AVal.int 0) from rfl, digest_xor_eval hha hla h0 h0,
    digest_xor_eval h0 h0 hha hla, aFxXorInt_comm 0 ha, aFxXorInt_comm 0 la, aFxXorInt_zero_right hha,
    aFxXorInt_zero_right hla]
  exact And.intro rfl rfl

/-- 22. Extracted `digest_eq` characterizes exact componentwise equality of 120-bit digests. -/
theorem digest_eq_iff (ha la hb lb : Int)
    (hha : inFix61 ha) (hla : inFix61 la) (hhb : inFix61 hb) (hlb : inFix61 lb) :
    aTruth (digest_eq (make_rowdigest (AVal.int ha) (AVal.int la))
                      (make_rowdigest (AVal.int hb) (AVal.int lb))) = true <->
    ha = hb /\ la = lb := by
  simp only [digest_eq, make_rowdigest, in64 hha, in64 hla, in64 hhb, in64 hlb, alien_aGuard_true, raw2,
    alien_aGuardTy_true, (acc ha la).2.2.2.2.1, (acc ha la).2.2.2.2.2.1, (acc hb lb).2.2.2.2.1, (acc hb lb).2.2.2.2.2.1,
    (fxCmp hha hhb).2.2.2.2.1, (fxCmp hla hlb).2.2.2.2.1, aTruth_aBool, decide_eq_true_eq, bAndP, Bool.and_eq_true]

-- ---------------------------------------------------------------------------
-- Unsigned fixnum word arithmetic on non-negative `Int` values below `2^60`
-- ---------------------------------------------------------------------------

private theorem wrapN (n : Nat) (h : n < 1152921504606846976) : aFxWrap (Int.ofNat n) = (n : Int) :=
  alien_fxWrap_ofNat h

private theorem emodN {x : Int} (h0 : 0 <= x) (h1 : x < 1152921504606846976) : Int.emod x aFxModVal = x :=
  Int.emod_eq_of_lt h0 (by unfold aFxModVal; omega)

private theorem iAnd (k : Nat) {x m : Int} (hm : m = 2 ^ k - 1) (hk : k < 60) (h0 : 0 <= x)
    (h1 : x < 1152921504606846976) : aFxAndInt x m = x % 2 ^ k := by
  cases Int.eq_ofNat_of_zero_le h0; rename_i a ha; subst ha hm
  have hp : ((2 ^ k : Nat) : Int) = 2 ^ k := Int.natCast_pow 2 k
  have hk' : 2 ^ k < 1152921504606846976 := Nat.lt_of_lt_of_le (Nat.pow_lt_pow_right (by omega) hk) (by decide)
  have := Nat.two_pow_pos k; have := Nat.mod_lt a (Nat.two_pow_pos k)
  rw [<- hp, show ((2 ^ k : Nat) : Int) - 1 = ((2 ^ k - 1 : Nat) : Int) by omega]
  simp only [aFxAndInt, emodN (Int.natCast_nonneg a) h1, emodN (Int.natCast_nonneg (2 ^ k - 1)) (by omega),
    Int.toNat_natCast, Nat.and_two_pow_sub_one_eq_mod, wrapN _ (show a % 2 ^ k < 1152921504606846976 by omega)]
  rfl

private theorem iShr (s : Nat) {x t : Int} (ht : t = s) (hs : s < 64) (h0 : 0 <= x) (h1 : x < 1152921504606846976) :
    aFxShrInt x t = x / 2 ^ s := by
  subst ht
  have hs' : (Int.emod (aFxWrap (s : Int)) 64).toNat = s := by
    rw [fxW (f61 (by omega) (by omega))]; change ((s : Int) % 64).toNat = s
    rw [Int.emod_eq_of_lt (by omega) (by omega), Int.toNat_natCast]
  have hq := Int.ediv_nonneg h0 (Int.pow_nonneg (show (0 : Int) <= 2 by decide) : (0 : Int) <= 2 ^ s)
  have hq2 := Int.ediv_le_self (2 ^ s) h0
  simp only [aFxShrInt, hs', fxW (f61 (by omega) h1), Int.fdiv_eq_ediv_of_nonneg _ (Int.pow_nonneg
    (show (0 : Int) <= 2 by decide))]
  exact fxW (f61 (by omega) (by omega))

private theorem iShl (s : Nat) {x t : Int} (ht : t = s) (hs : s < 64) (h0 : 0 <= x)
    (hx : x * 2 ^ s < 1152921504606846976) : aFxShlInt x t = x * 2 ^ s := by
  cases Int.eq_ofNat_of_zero_le h0; rename_i a ha; subst ha ht
  have hp : ((2 ^ s : Nat) : Int) = 2 ^ s := Int.natCast_pow 2 s
  rw [<- hp, <- Int.natCast_mul] at hx |-
  have hs' : (Int.emod (aFxWrap (s : Int)) 64).toNat = s := by
    rw [fxW (f61 (by omega) (by omega))]; change ((s : Int) % 64).toNat = s
    rw [Int.emod_eq_of_lt (by omega) (by omega), Int.toNat_natCast]
  have := Nat.le_mul_of_pos_right a (Nat.two_pow_pos s)
  simp only [aFxShlInt, hs', emodN (Int.natCast_nonneg a) (show (a : Int) < 1152921504606846976 by omega),
    Int.toNat_natCast, Nat.shiftLeft_eq, wrapN _ (show a * 2 ^ s < 1152921504606846976 by omega)]

private theorem iOr (k : Nat) {x y : Int} (h0 : 0 <= x) (hx : x < 2 ^ k) (h1 : 0 <= y)
    (hy : y < 1152921504606846976) (hyk : y % 2 ^ k = 0) (hxy : x + y < 1152921504606846976) :
    aFxOrInt x y = x + y := by
  cases Int.eq_ofNat_of_zero_le h0; rename_i a ha; cases Int.eq_ofNat_of_zero_le h1; rename_i b hb; subst ha hb
  have hp : ((2 ^ k : Nat) : Int) = 2 ^ k := Int.natCast_pow 2 k
  rw [<- hp] at hx hyk; rw [<- Int.natCast_emod] at hyk
  have eb : b = 2 ^ k * (b / 2 ^ k) := by have := Nat.div_add_mod b (2 ^ k); omega
  have hor : a ||| b = a + b := by
    rw [Nat.or_comm, eb, Nat.add_comm]; exact (Nat.two_pow_add_eq_or_of_lt (by omega) _).symm
  simp only [aFxOrInt, emodN (Int.natCast_nonneg a) (by omega), emodN (Int.natCast_nonneg b) hy, Int.toNat_natCast,
    hor, wrapN _ (show a + b < 1152921504606846976 by omega)]
  omega

private theorem iAndN {a b : Nat} (ha : a < 1152921504606846976) (hb : b < 1152921504606846976) :
    aFxAndInt (a : Int) (b : Int) = ((a &&& b : Nat) : Int) := by
  have := Nat.and_le_left (n := a) (m := b)
  simp only [aFxAndInt, emodN (Int.natCast_nonneg a) (by omega), emodN (Int.natCast_nonneg b) (by omega),
    Int.toNat_natCast, wrapN _ (show a &&& b < 1152921504606846976 by omega)]

private theorem iXorN {a b : Nat} (ha : a < 1152921504606846976) (hb : b < 1152921504606846976) :
    aFxXorInt (a : Int) (b : Int) = ((a ^^^ b : Nat) : Int) := by
  have := Nat.xor_lt_two_pow (n := 60) (show a < 2 ^ 60 by omega) (show b < 2 ^ 60 by omega)
  simp only [aFxXorInt, emodN (Int.natCast_nonneg a) (by omega), emodN (Int.natCast_nonneg b) (by omega),
    Int.toNat_natCast, wrapN _ (show a ^^^ b < 1152921504606846976 by omega)]

private theorem iB60 (a b c d : Nat) (ha : a < 1152921504606846976) (hb : b < 1152921504606846976)
    (hc : c < 1152921504606846976) (hd : d < 1152921504606846976) :
    aFxAndInt (aFxXorInt (aFxAndInt (a : Int) (b : Int)) (aFxAndInt (c : Int) (d : Int))) 1 =
      ((a : Int) * b + c * d) % 2 := by
  have l1 := Nat.and_le_left (n := a) (m := b); have l2 := Nat.and_le_left (n := c) (m := d)
  have l3 := Nat.xor_lt_two_pow (n := 60) (show a &&& b < 2 ^ 60 by omega) (show c &&& d < 2 ^ 60 by omega)
  rw [iAndN ha hb, iAndN hc hd, iXorN (by omega) (by omega), iAnd 1 (m := 1) (by decide) (by decide) (by omega) (by
    omega)]
  have e : ((a &&& b) ^^^ (c &&& d)) % 2 = (a * b + c * d) % 2 := by
    rw [show (2 : Nat) = 2 ^ 1 from rfl, Nat.xor_mod_two_pow, Nat.and_mod_two_pow, Nat.and_mod_two_pow]
    rcases Nat.mod_two_eq_zero_or_one a with h1 | h1 <;> rcases Nat.mod_two_eq_zero_or_one b with h2 | h2 <;>
      rcases Nat.mod_two_eq_zero_or_one c with h3 | h3 <;> rcases Nat.mod_two_eq_zero_or_one d with h4 | h4 <;>
      simp [Nat.add_mod, Nat.mul_mod, h1, h2, h3, h4]
  rw [show (2 : Int) ^ 1 = ((2 : Nat) : Int) from rfl, <- Int.natCast_emod, e]; simp

private theorem iB60I {a b c d : Int} (ha : 0 <= a) (ha1 : a < 1152921504606846976) (hb : 0 <= b)
    (hb1 : b < 1152921504606846976) (hc : 0 <= c) (hc1 : c < 1152921504606846976) (hd : 0 <= d)
    (hd1 : d < 1152921504606846976) : aFxAndInt (aFxXorInt (aFxAndInt a b) (aFxAndInt c d)) 1 = (a * b + c * d) % 2 :=
      by
  cases Int.eq_ofNat_of_zero_le ha; rename_i a' e1; cases Int.eq_ofNat_of_zero_le hb; rename_i b' e2
  cases Int.eq_ofNat_of_zero_le hc; rename_i c' e3; cases Int.eq_ofNat_of_zero_le hd; rename_i d' e4
  subst e1 e2 e3 e4; exact iB60 a' b' c' d' (by omega) (by omega) (by omega) (by omega)

private theorem mulB (x y : Int) (hx : 0 <= x /\ x <= 2097151) (hy : 0 <= y /\ y <= 2097151) :
    0 <= x * y /\ x * y <= 4398042316801 :=
  And.intro (Int.mul_nonneg hx.1 hy.1) (Int.le_trans (Int.mul_le_mul_of_nonneg_right hx.2 hy.1)
    (Int.mul_le_mul_of_nonneg_left hy.2 (by decide)))

private theorem and20 {x : Int} (h0 : 0 <= x) (h1 : x < 1152921504606846976) : aFxAndInt x 1048575 = x % 1048576 :=
  iAnd 20 (by decide) (by decide) h0 h1
private theorem and10 {x : Int} (h0 : 0 <= x) (h1 : x < 1152921504606846976) : aFxAndInt x 1023 = x % 1024 :=
  iAnd 10 (by decide) (by decide) h0 h1
private theorem and21 {x : Int} (h0 : 0 <= x) (h1 : x < 1152921504606846976) : aFxAndInt x 2097151 = x % 2097152 :=
  iAnd 21 (by decide) (by decide) h0 h1
private theorem shr20 {x : Int} (h0 : 0 <= x) (h1 : x < 1152921504606846976) : aFxShrInt x 20 = x / 1048576 :=
  iShr 20 rfl (by decide) h0 h1
private theorem shr10 {x : Int} (h0 : 0 <= x) (h1 : x < 1152921504606846976) : aFxShrInt x 10 = x / 1024 :=
  iShr 10 rfl (by decide) h0 h1
private theorem shl10 {x : Int} (h0 : 0 <= x) (h1 : x * 1024 < 1152921504606846976) : aFxShlInt x 10 = x * 1024 :=
  iShl 10 rfl (by decide) h0 h1
private theorem shl20 {x : Int} (h0 : 0 <= x) (h1 : x * 1048576 < 1152921504606846976) :
    aFxShlInt x 20 = x * 1048576 := iShl 20 rfl (by decide) h0 h1
private theorem or10 {x y : Int} (h0 : 0 <= x) (hx : x < 1024) (h1 : 0 <= y) (hy : y < 1152921504606846976)
    (hyk : y % 1024 = 0) (hxy : x + y < 1152921504606846976) : aFxOrInt x y = x + y := iOr 10 h0 hx h1 hy hyk hxy
private theorem or20 {x y : Int} (h0 : 0 <= x) (hx : x < 1048576) (h1 : 0 <= y) (hy : y < 1152921504606846976)
    (hyk : y % 1048576 = 0) (hxy : x + y < 1152921504606846976) : aFxOrInt x y = x + y := iOr 20 h0 hx h1 hy hyk hxy
private theorem fAdd {x y : Int} (hx : inFix61 x) (hy : inFix61 y) (h : inFix61 (x + y)) : aFxAddInt x y = x + y := by
  simp only [aFxAddInt, fxW hx, fxW hy, fxW h]
private theorem fMul {x y : Int} (hx : inFix61 x) (hy : inFix61 y) (h : inFix61 (x * y)) : aFxMulInt x y = x * y := by
  simp only [aFxMulInt, fxW hx, fxW hy, fxW h]

private theorem mm_exact (hi lo m2 m1 m0 : Int) (h1 : 0 <= hi) (h2 : hi < 2147483648) (h3 : 0 <= lo)
    (h4 : lo < 1073741824) (h5 : 0 <= m2) (h6 : m2 < 2097152) (h7 : 0 <= m1) (h8 : m1 < 1048576) (h9 : 0 <= m0)
    (h10 : m0 < 1048576) :
    (mul_mod_2p61_typed hi lo m2 m1 m0).hi31 =
      (hi * 1073741824 + lo) * (m2 * 1099511627776 + m1 * 1048576 + m0) % 2305843009213693952 / 1073741824 /\
    (mul_mod_2p61_typed hi lo m2 m1 m0).lo30 =
      (hi * 1073741824 + lo) * (m2 * 1099511627776 + m1 * 1048576 + m0) % 2305843009213693952 % 1073741824 := by
  simp only [mul_mod_2p61_typed]
  simp (disch := omega) only [and20, and10, shr20, shr10, shl10, or10]
  generalize e0 : lo % 1048576 = A0 at *; generalize e1 : lo / 1048576 + hi % 1024 * 1024 = A1 at *
  generalize e2 : hi / 1024 = A2 at *
  have b00 := mulB A0 m0 (by omega) (by omega); have b01 := mulB A0 m1 (by omega) (by omega)
  have b02 := mulB A0 m2 (by omega) (by omega); have b10 := mulB A1 m0 (by omega) (by omega)
  have b11 := mulB A1 m1 (by omega) (by omega); have b12 := mulB A1 m2 (by omega) (by omega)
  have b20 := mulB A2 m0 (by omega) (by omega); have b21 := mulB A2 m1 (by omega) (by omega)
  simp (disch := first | omega | (apply f61 <;> omega)) only [fMul, fAdd, and20, shr20, iB60I, shl20, and21, and10,
    shr10, shl10, or20, or10]
  have hu : hi * 1073741824 + lo = A0 + A1 * 1048576 + A2 * 1099511627776 := by omega
  have hx : (A0 + A1 * 1048576 + A2 * 1099511627776) * (m2 * 1099511627776 + m1 * 1048576 + m0) =
      A0 * m0 + (A0 * m1 + A1 * m0) * 1048576 + (A0 * m2 + (A1 * m1 + A2 * m0)) * 1099511627776 +
      (A1 * m2 + A2 * m1) * 1152921504606846976 + A2 * m2 * 1208925819614629174706176 := by grind
  rw [hu, hx]
  generalize A0 * m0 = X0 at *; generalize A0 * m1 = X1 at *; generalize A1 * m0 = X2 at *
  generalize A0 * m2 = X3 at *; generalize A1 * m1 = X4 at *; generalize A2 * m0 = X5 at *
  generalize A1 * m2 = X6 at *; generalize A2 * m1 = X7 at *; generalize A2 * m2 = X8 at *
  omega

-- ===========================================================================
-- Section 5: 61-bit `MixedKey` Bijection (`lib/db_mobile/registers.aln`)
-- ===========================================================================

/-- 23. Extracted `xorshr31` computes exactly `lo30 ^ (hi31 >> 1)` and is an involution on all
    valid 61-bit `(hi31, lo30)`. -/
theorem xorshr31_involutive (hi31 lo30 : Nat) (hhi : hi31 < 2147483648) (hlo : lo30 < 1073741824) :
    xorshr31 (make_mixedkey (AVal.int (hi31 : Int)) (AVal.int (lo30 : Int))) =
      make_mixedkey (AVal.int (hi31 : Int)) (AVal.int ((lo30 ^^^ (hi31 / 2) : Nat) : Int)) /\
    xorshr31 (xorshr31 (make_mixedkey (AVal.int (hi31 : Int)) (AVal.int (lo30 : Int)))) =
    make_mixedkey (AVal.int (hi31 : Int)) (AVal.int (lo30 : Int)) := by
  have h1 : inFix61 (hi31 : Int) := f61 (by omega) (by omega)
  have hs : aFxShrInt (hi31 : Int) 1 = ((hi31 / 2 : Nat) : Int) := by
    rw [iShr 1 (x := (hi31 : Int)) (t := 1) rfl (by decide) (by omega) (by omega)]; omega
  have hx : (lo30 ^^^ (hi31 / 2)) < 1073741824 := Nat.xor_lt_two_pow (n := 30) hlo (by omega)
  have step : forall x : Nat, x < 1073741824 -> xorshr31 (make_mixedkey (AVal.int (hi31 : Int)) (AVal.int (x : Int))) =
      make_mixedkey (AVal.int (hi31 : Int)) (AVal.int ((x ^^^ (hi31 / 2) : Nat) : Int)) := fun x hx' => by
    have hxf : inFix61 (x : Int) := f61 (by omega) (by omega)
    have hyf : inFix61 ((x ^^^ (hi31 / 2) : Nat) : Int) := f61 (by omega)
      (by have := Nat.xor_lt_two_pow (n := 30) hx' (show hi31 / 2 < 2 ^ 30 by omega); omega)
    simp only [xorshr31, make_mixedkey, in64 h1, in64 hxf, in64 hyf, alien_aGuard_true, raw2, alien_aGuardTy_true,
      (acc (hi31 : Int) (x : Int)).2.2.2.2.2.2.1, (acc (hi31 : Int) (x : Int)).2.2.2.2.2.2.2,
      (fxCmp h1 (f61 (n := 1) (by omega) (by omega))).2.2.2.2.2.2.1, hs,
      (fxCmp hxf (f61 (n := ((hi31 / 2 : Nat) : Int)) (by omega) (by omega))).2.2.2.2.2.1, iXorN (a := x) (b := hi31 /
        2) (by omega) (by omega)]
  refine And.intro (step lo30 hlo) ?_
  rw [step lo30 hlo, step _ hx, Nat.xor_assoc, Nat.xor_self, Nat.xor_zero]

/-- 24. Extracted `mul_mod_2p61_typed` stays in `[0, 2^31-1] x [0, 2^30-1]` and computes `(u * m) % 2^61` exactly. -/
theorem mul_mod_2p61_in_range (hi31 lo30 m2 m1 m0 : Nat)
    (hhi : hi31 < 2147483648) (hlo : lo30 < 1073741824)
    (hm2 : m2 < 2097152) (hm1 : m1 < 1048576) (hm0 : m0 < 1048576) :
    let out := mul_mod_2p61_typed (hi31 : Int) (lo30 : Int) (m2 : Int) (m1 : Int) (m0 : Int)
    let prod := (mkVal hi31 lo30 * (m2 * 1099511627776 + m1 * 1048576 + m0)) % 2305843009213693952
    0 <= out.hi31 /\ out.hi31 < 2147483648 /\
    0 <= out.lo30 /\ out.lo30 < 1073741824 /\
    out.hi31 * 1073741824 + out.lo30 = (prod : Int) := by
  have he := mm_exact hi31 lo30 m2 m1 m0 (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
    (by omega) (by omega) (by omega)
  have e : ((mkVal hi31 lo30 * (m2 * 1099511627776 + m1 * 1048576 + m0) % 2305843009213693952 : Nat) : Int) =
      ((hi31 : Int) * 1073741824 + lo30) * (m2 * 1099511627776 + m1 * 1048576 + m0) % 2305843009213693952 := by
    simp only [mkVal, Int.natCast_emod, Int.natCast_mul, Int.natCast_add]; rfl
  dsimp only; rw [he.1, he.2, e]
  generalize ((hi31 : Int) * 1073741824 + lo30) * (m2 * 1099511627776 + m1 * 1048576 + m0) = P at *
  omega

private theorem mod_cancel {u a b : Int} (h0 : 0 <= u) (h1 : u < 2305843009213693952)
    (hab : (a * b) % 2305843009213693952 = 1) : ((u * a) % 2305843009213693952 * b) % 2305843009213693952 = u := by
  rw [Int.mul_emod, Int.emod_emod, <- Int.mul_emod, Int.mul_assoc, Int.mul_emod, hab, Int.mul_one, Int.emod_emod,
    Int.emod_eq_of_lt h0 h1]

private theorem mm_back (hi lo a2 a1 a0 b2 b1 b0 : Int) (h1 : 0 <= hi) (h2 : hi < 2147483648) (h3 : 0 <= lo)
    (h4 : lo < 1073741824) (ha2 : 0 <= a2 /\ a2 < 2097152) (ha1 : 0 <= a1 /\ a1 < 1048576)
    (ha0 : 0 <= a0 /\ a0 < 1048576) (hb2 : 0 <= b2 /\ b2 < 2097152) (hb1 : 0 <= b1 /\ b1 < 1048576)
    (hb0 : 0 <= b0 /\ b0 < 1048576)
    (hab : ((a2 * 1099511627776 + a1 * 1048576 + a0) * (b2 * 1099511627776 + b1 * 1048576 + b0)) %
      2305843009213693952 = 1) :
    mul_mod_2p61_typed (mul_mod_2p61_typed hi lo a2 a1 a0).hi31 (mul_mod_2p61_typed hi lo a2 a1 a0).lo30 b2 b1 b0 =
      Mixedkey.mk hi lo := by
  have F := mm_exact hi lo a2 a1 a0 h1 h2 h3 h4 ha2.1 ha2.2 ha1.1 ha1.2 ha0.1 ha0.2
  have X0 := Int.emod_nonneg ((hi * 1073741824 + lo) * (a2 * 1099511627776 + a1 * 1048576 + a0))
    (show Ne (2305843009213693952 : Int) 0 by decide)
  have X1 := Int.emod_lt_of_pos ((hi * 1073741824 + lo) * (a2 * 1099511627776 + a1 * 1048576 + a0))
    (show (0 : Int) < 2305843009213693952 by decide)
  have B := mm_exact (mul_mod_2p61_typed hi lo a2 a1 a0).hi31 (mul_mod_2p61_typed hi lo a2 a1 a0).lo30 b2 b1 b0
    (by omega) (by omega) (by omega) (by omega) hb2.1 hb2.2 hb1.1 hb1.2 hb0.1 hb0.2
  rw [show (mul_mod_2p61_typed hi lo a2 a1 a0).hi31 * 1073741824 + (mul_mod_2p61_typed hi lo a2 a1 a0).lo30 =
    (hi * 1073741824 + lo) * (a2 * 1099511627776 + a1 * 1048576 + a0) % 2305843009213693952 by omega,
    mod_cancel (by omega) (by omega) hab] at B
  cases h : mul_mod_2p61_typed (mul_mod_2p61_typed hi lo a2 a1 a0).hi31 (mul_mod_2p61_typed hi lo a2 a1 a0).lo30
    b2 b1 b0
  rw [h] at B; simp only [Mixedkey.mk.injEq] at B |-; omega

/-- 25. Shipped `mix-pk` / `unmix-pk` 61-bit multiplier pair `(1484928, 483, 489913)` and
    `(436010, 166212, 834697)` is an exact two-sided bijection under extracted `mul_mod_2p61_typed`. -/
theorem mul_mod_2p61_shipped_bijection (hi31 lo30 : Nat)
    (hhi : hi31 < 2147483648) (hlo : lo30 < 1073741824) :
    let fwd := mul_mod_2p61_typed (hi31 : Int) (lo30 : Int) 1484928 483 489913
    let inv := mul_mod_2p61_typed (hi31 : Int) (lo30 : Int) 436010 166212 834697
    mul_mod_2p61_typed fwd.hi31 fwd.lo30 436010 166212 834697 = Mixedkey.mk (hi31 : Int) (lo30 : Int) /\
    mul_mod_2p61_typed inv.hi31 inv.lo30 1484928 483 489913 = Mixedkey.mk (hi31 : Int) (lo30 : Int) := by
  exact And.intro (mm_back _ _ _ _ _ _ _ _ (by omega) (by omega) (by omega) (by omega) (by decide) (by decide)
    (by decide) (by decide) (by decide) (by decide) (by decide)) (mm_back _ _ _ _ _ _ _ _ (by omega) (by omega)
    (by omega) (by omega) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide))

/-- 26. Extracted `mixedkey_cmp_typed` is a strict total order on `inFix61` mixed keys. -/
theorem mixedkey_cmp_strict_total_order (a b c : Mixedkey)
    (hah : inFix61 a.hi31) (hal : inFix61 a.lo30)
    (hbh : inFix61 b.hi31) (hbl : inFix61 b.lo30)
    (hch : inFix61 c.hi31) (hcl : inFix61 c.lo30) :
    (mixedkey_cmp_typed a b = 0 <-> a = b) /\
    mixedkey_cmp_typed a b = -mixedkey_cmp_typed b a /\
    (mixedkey_cmp_typed a b < 0 -> mixedkey_cmp_typed b c < 0 -> mixedkey_cmp_typed a c < 0) /\
    (mixedkey_cmp_typed a b = -1 <-> a.hi31 < b.hi31 \/ (a.hi31 = b.hi31 /\ a.lo30 < b.lo30)) := by
  have ht := cmp_pair_total_order a.hi31 a.lo30 b.hi31 b.lo30 c.hi31 c.lo30 hah hal hbh hbl hch hcl
  refine And.intro ?_ (And.intro ht.2.2.1 ht.2.2.2)
  cases a; cases b; simp only [mixedkey_cmp_typed] at ht |-; rw [ht.2.1]; simp

-- ===========================================================================
-- Section 6: ADML Log Codec & ADMQ/ADMR Protocol (`log.aln`, `proto.aln`)
-- ===========================================================================

/-- 27. Extracted ADML v1 on-disk opcodes, header, overhead, frame, and log size bounds are well-formed. -/
theorem adml_constants_well_formed :
    adml_op_write_typed = 1 /\ adml_op_migrate_typed = 2 /\ adml_op_sync_merge_typed = 3 /\
    adml_op_group_typed = 4 /\ adml_op_checkpoint_marker_typed = 5 /\
    adml_version_typed = 1 /\
    adml_header_bytes_typed = 36 /\
    adml_frame_overhead_typed = 24 /\
    adml_max_frame_bytes_typed = 3670016 /\
    adml_max_log_bytes_typed = 16777216 /\
    adml_header_bytes_typed + adml_max_frame_bytes_typed < adml_max_log_bytes_typed := by
  repeat' apply And.intro
  all_goals first | rfl | decide

/-- 28. Extracted `adml_op_valid_p_typed` characterizes opcodes `1..5` and agrees with `AVal`. -/
theorem adml_op_valid_p_iff (op : Int) (hop : inFix61 op) :
    (adml_op_valid_p_typed op = true <-> 1 <= op /\ op <= 5) /\
    aTruth (adml_op_valid_p (AVal.int op)) = adml_op_valid_p_typed op := by
  have h1 := f61 (n := 1) (by omega) (by omega); have h5 := f61 (n := 5) (by omega) (by omega)
  simp only [adml_op_valid_p, adml_op_valid_p_typed, adml_op_write, adml_op_write_typed, adml_op_checkpoint_marker,
    adml_op_checkpoint_marker_typed, in61 hop, ret61 h1, ret61 h5, alien_aGuard_true, fxW hop, fxW h1, fxW h5,
    (fxCmp hop h1).2.2.2.1, (fxCmp hop h5).2.2.1, aTruth_aBool, decide_eq_true_eq, bAndP]
  by_cases h : op >= 1 <;> simp [h]

/-- 29. Extracted ADMQ/ADMR v1 message, depth, heap, total, and wasm32 caps are well-formed. -/
theorem admp_constants_well_formed :
    admp_version_typed = 1 /\
    admp_header_bytes_typed = 16 /\
    admp_min_bytes_typed = 21 /\
    admq_max_bytes_typed = 16777216 /\
    admr_max_bytes_typed = 4194304 /\
    admp_max_depth_typed = 8 /\
    admp_max_list_items_typed = 65536 /\
    admp_value_charge_typed = 64 /\
    admp_slot_charge_typed = 32 /\
    admp_max_heap_bytes_typed = 25165824 /\
    admp_max_total_bytes_typed = 35651584 /\
    admp_wasm_total_cap_typed = 12582912 /\
    admq_max_bytes_typed + admp_value_charge_typed <= admp_max_total_bytes_typed := by decide

/-- 30. Extracted `admq_wasm_budget_typed` enforces `0 <= res <= caller_budget`, `raw_len + res <= 12 MiB`,
    rejects negative/oversized inputs with `0`, never under-grants, and bridges to `AVal` `admq_wasm_budget`. -/
theorem admq_wasm_budget_sound (raw_len caller_budget : Int)
    (hr : inFix61 raw_len) (hb : inFix61 caller_budget)
    (hsub : inFix61 (admp_wasm_total_cap_typed - raw_len)) :
    let res := admq_wasm_budget_typed raw_len caller_budget
    0 <= res /\
    res <= admp_wasm_total_cap_typed /\
    ((raw_len < 0 \/ caller_budget < 0 \/ raw_len >= admp_wasm_total_cap_typed) -> res = 0) /\
    (0 <= raw_len -> raw_len <= admp_wasm_total_cap_typed -> raw_len + res <= admp_wasm_total_cap_typed) /\
    (0 <= caller_budget -> res <= caller_budget) /\
    (0 <= raw_len -> raw_len <= 12582912 -> 0 <= caller_budget -> res = caller_budget \/ raw_len + res = 12582912) /\
    admq_wasm_budget (AVal.int raw_len) (AVal.int caller_budget) = AVal.int res := by
  have h0 := f61 (n := 0) (by omega) (by omega); have hcap := f61 (n := 12582912) (by omega) (by omega)
  have hsub : inFix61 (12582912 - raw_len) := hsub
  have hs : aFxSubInt 12582912 raw_len = 12582912 - raw_len := by simp only [aFxSubInt, fxW hcap, fxW hr, fxW hsub]
  have hres : admq_wasm_budget_typed raw_len caller_budget = if raw_len < 0 \/ caller_budget < 0 then 0
      else if 12582912 - raw_len < 0 then 0 else if caller_budget < 12582912 - raw_len then caller_budget
      else 12582912 - raw_len := by
    simp only [admq_wasm_budget_typed, admp_wasm_total_cap_typed, fxW hr, fxW hb, fxW h0, hs, fxW hsub,
      Bool.or_eq_true, decide_eq_true_eq]
    by_cases c1 : raw_len < 0 \/ caller_budget < 0 <;> simp only [c1, reduceDIte, reduceIte]
    by_cases c2 : 12582912 - raw_len < 0 <;> simp only [c2, reduceDIte, reduceIte, fxW h0, fxW hsub, dite_eq_ite,
      show Not (caller_budget < 0) by omega]
  dsimp only; rw [hres]; unfold admp_wasm_total_cap_typed
  refine And.intro (by split <;> (try split) <;> (try split) <;> omega) (And.intro (by split <;> (try split) <;>
    (try split) <;> omega) (And.intro (fun h => by split <;> (try split) <;> (try split) <;> omega) (And.intro
    (fun h1 h2 => by split <;> (try split) <;> (try split) <;> omega) (And.intro (fun h1 => by split <;> (try split) <;>
    (try split) <;> omega) (And.intro (fun h1 h2 h3 => by split <;> (try split) <;> (try split) <;> omega) ?_)))))
  simp only [admq_wasm_budget, admp_wasm_total_cap, in61 hr, in61 hb, ret61 hcap, alien_aGuard_true,
    (fxCmp hr h0).1, (fxCmp hb h0).1, (fxCmp hcap hr).2.2.2.2.2.2.2, hs, aTruth_aBool, alien_aBool_or_ite]
  by_cases c1 : raw_len < 0 \/ caller_budget < 0
  . have e : (decide (raw_len < 0) || decide (caller_budget < 0)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact c1
    simp only [e, c1, reduceIte, ret61 h0]
  have e : (decide (raw_len < 0) || decide (caller_budget < 0)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [e, c1, Bool.false_eq_true, reduceIte, (fxCmp hsub h0).1, aTruth_aBool]
  by_cases c2 : 12582912 - raw_len < 0
  . simp only [c2, decide_true, reduceIte, (fxCmp hb h0).1, aTruth_aBool, show Not (caller_budget < 0) by omega,
      decide_false, Bool.false_eq_true, ret61 h0]
  simp only [c2, decide_false, Bool.false_eq_true, reduceIte, (fxCmp hb hsub).1, aTruth_aBool]
  by_cases c3 : caller_budget < 12582912 - raw_len <;> simp only [c3, decide_true, decide_false, Bool.false_eq_true,
    reduceIte, ret61 hb, ret61 hsub]

/-- 31. Extracted `admq_op_valid_p_typed` characterizes the exact 5 opcode bands and rejects every gap. -/
theorem admq_op_valid_p_iff (op : Int) (hop : inFix61 op) :
    (admq_op_valid_p_typed op = true <->
      (1 <= op /\ op <= 10) \/ (16 <= op /\ op <= 21) \/ (32 <= op /\ op <= 34) \/
      (48 <= op /\ op <= 52) \/ (64 <= op /\ op <= 72)) /\
    admq_op_valid_p_typed 0 = false /\ admq_op_valid_p_typed 11 = false /\
    admq_op_valid_p_typed 22 = false /\ admq_op_valid_p_typed 35 = false /\
    admq_op_valid_p_typed 53 = false /\ admq_op_valid_p_typed 73 = false := by
  refine And.intro ?_ (by decide)
  simp only [admq_op_valid_p_typed, fxW hop, show aFxWrap 1 = 1 from rfl, show aFxWrap 10 = 10 from rfl,
    show aFxWrap 16 = 16 from rfl, show aFxWrap 21 = 21 from rfl, show aFxWrap 32 = 32 from rfl,
    show aFxWrap 34 = 34 from rfl, show aFxWrap 48 = 48 from rfl, show aFxWrap 52 = 52 from rfl,
    show aFxWrap 64 = 64 from rfl, show aFxWrap 72 = 72 from rfl, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
  omega

/-- 32. Extracted `admr_status_valid_p_typed` characterizes `[0, 65535]` exactly on `inFix61`. -/
theorem admr_status_valid_p_iff (status : Int) (hs : inFix61 status) :
    (admr_status_valid_p_typed status = true <-> 0 <= status /\ status < 65536) /\
    admr_status_valid_p_typed (-1) = false /\
    admr_status_valid_p_typed 0 = true /\
    admr_status_valid_p_typed 65535 = true /\
    admr_status_valid_p_typed 65536 = false := by
  refine And.intro ?_ (by decide)
  simp only [admr_status_valid_p_typed, fxW hs, show aFxWrap 0 = 0 from rfl, show aFxWrap 65536 = 65536 from rfl,
    Bool.and_eq_true, decide_eq_true_eq]

-- ===========================================================================
-- Section 7: Admission, Checkpoint Net-Gain & Sync/Fpt Bounds (`admit`, `sync`, `sync_tree`)
-- ===========================================================================

/-- 33. Extracted admission caps match ADML frame cap, preserve 4 spare recovery logs (`12 < 16`),
    and reserve manifest slot overhead inside rotation overhead. -/
theorem admit_constants_well_formed :
    admit_max_frame_bytes_typed = adml_max_frame_bytes_typed /\
    admit_max_staged_txns_typed = 64 /\
    admit_max_staged_bytes_typed = 4194304 /\
    admit_normal_max_frame_typed = 262144 /\
    admit_normal_window_bytes_typed = 1048576 /\
    admit_normal_window_txns_typed = 256 /\
    admit_log_rotate_bytes_typed = 8388608 /\
    admit_log_hard_bytes_typed = 16777216 /\
    admit_max_op_logs_typed = 12 /\
    admit_max_total_logs_typed = 16 /\
    admit_max_op_logs_typed + 4 = admit_max_total_logs_typed /\
    admit_max_segs_typed = 448 /\
    admit_max_table_rows_typed = 2147483647 /\
    admit_search_delta_docs_typed = 4096 /\
    admit_search_delta_bytes_typed = 4194304 /\
    admit_manifest_slot_bytes_typed = 65536 /\
    admit_rotation_overhead_typed = 69632 /\
    admit_manifest_slot_bytes_typed < admit_rotation_overhead_typed := by decide

/-- 34. Extracted `fresh_ckpt_net_gain_typed` is non-negative, positive iff checkpoint fits and
    reclaims more than it writes, equals `gross_drop - ckpt_sz` when positive, and bridges to `AVal`. -/
theorem fresh_ckpt_net_gain_sound (ckpt_sz avail_post gross_drop : Int)
    (hc0 : 0 <= ckpt_sz) (hc : inFix61 ckpt_sz)
    (ha : inFix61 avail_post)
    (hg0 : 0 <= gross_drop) (hg : inFix61 gross_drop) :
    let gain := fresh_ckpt_net_gain_typed ckpt_sz avail_post gross_drop
    0 <= gain /\
    (gain > 0 <-> ckpt_sz <= avail_post /\ ckpt_sz < gross_drop) /\
    (ckpt_sz <= avail_post -> ckpt_sz < gross_drop -> gain = gross_drop - ckpt_sz) /\
    fresh_ckpt_net_gain (AVal.int ckpt_sz) (AVal.int avail_post) (AVal.int gross_drop) = AVal.int gain := by
  have h0 := f61 (n := 0) (by omega) (by omega)
  have hd : ckpt_sz < gross_drop -> aFxSubInt gross_drop ckpt_sz = gross_drop - ckpt_sz /\
      inFix61 (gross_drop - ckpt_sz) := fun h => by
    unfold inFix61 aFxHalf at hc hg
    have := f61 (n := gross_drop - ckpt_sz) (by omega) (by omega)
    exact And.intro (by simp only [aFxSubInt, fxW hc, fxW hg, fxW this]) this
  have hg2 : fresh_ckpt_net_gain_typed ckpt_sz avail_post gross_drop =
      if ckpt_sz <= avail_post /\ ckpt_sz < gross_drop then gross_drop - ckpt_sz else 0 := by
    simp only [fresh_ckpt_net_gain_typed, fxW hc, fxW ha, fxW hg, Bool.and_eq_true, decide_eq_true_eq]
    by_cases h : ckpt_sz <= avail_post /\ ckpt_sz < gross_drop
    . simp only [h, show ckpt_sz <= avail_post /\ gross_drop > ckpt_sz from h, and_self, reduceDIte, reduceIte,
        (hd h.2).1]
    . simp only [h, show Not (ckpt_sz <= avail_post /\ gross_drop > ckpt_sz) by omega, reduceDIte, reduceIte]
  dsimp only; rw [hg2]
  refine And.intro (by split <;> omega) (And.intro (by split <;> omega) (And.intro (fun h1 h2 => by simp [h1, h2]) ?_))
  simp only [fresh_ckpt_net_gain, in61 hc, in61 ha, in61 hg, alien_aGuard_true, (fxCmp hc ha).2.2.1,
    (fxCmp hg hc).2.1, aTruth_aBool, alien_aBool_and_ite]
  by_cases h : ckpt_sz <= avail_post /\ ckpt_sz < gross_drop
  . simp only [h, show gross_drop > ckpt_sz by omega, decide_true, Bool.and_self, reduceIte, (fxCmp hg
    hc).2.2.2.2.2.2.2,
      (hd h.2).1, ret61 (hd h.2).2, and_self]
  . simp only [h, Bool.and_eq_true, decide_eq_true_eq, show Not (ckpt_sz <= avail_post /\ gross_drop > ckpt_sz) by
    omega,
      reduceIte, ret61 h0]

/-- 35. Extracted sync protocol and fingerprint-tree bounds match section 9.6 invariants (`FPT_LEAF_MAX = 64 =
    SYNC_MAX_SLICE_KEYS`, `FPT_MERGE_MAX = 32 < 64`, `FPT_MAX_DEPTH = 16`, `SYNC_MAX_FP_KEYS = 4096`). -/
theorem sync_and_fpt_bounds_well_formed :
    sync_proto_version_typed = 1 /\
    sync_max_tables_typed = 256 /\
    sync_max_batch_items_typed = 16 /\
    sync_max_slice_keys_typed = 64 /\
    sync_max_slice_keys_typed = fpt_leaf_max_typed /\
    fpt_merge_max_typed = 32 /\
    fpt_merge_max_typed < fpt_leaf_max_typed /\
    fpt_max_depth_typed = 16 /\
    sync_max_msg_rows_typed = 10000 /\
    sync_max_row_bytes_typed = 2621440 /\
    sync_max_fp_keys_typed = 4096 /\
    sync_max_passes_typed = 4 := by decide

end DbMobileExtractedProof

-- ===========================================================================
-- Axiom audits (100% of public theorems; Init-only, 0 sorry, 0 custom axioms)
-- ===========================================================================

#print axioms DbMobileExtractedProof.dbm_scalar_constants_exact
#print axioms DbMobileExtractedProof.dbm_u60_valid_p_iff
#print axioms DbMobileExtractedProof.dbm_u60_valid_p_aval_bridge
#print axioms DbMobileExtractedProof.dbm_u60_boundary_edges
#print axioms DbMobileExtractedProof.hlc_constants_exact
#print axioms DbMobileExtractedProof.hlc_valid_p_iff
#print axioms DbMobileExtractedProof.hlc_valid_boundaries
#print axioms DbMobileExtractedProof.cmp_pair_total_order
#print axioms DbMobileExtractedProof.hlc_cmp_strict_total_order
#print axioms DbMobileExtractedProof.regver_bottom_p_iff
#print axioms DbMobileExtractedProof.regver_cmp_strict_total_order
#print axioms DbMobileExtractedProof.liveness_rank_exact
#print axioms DbMobileExtractedProof.live_reg_join_comm
#print axioms DbMobileExtractedProof.live_reg_join_idem
#print axioms DbMobileExtractedProof.live_reg_join_assoc
#print axioms DbMobileExtractedProof.live_reg_join_delete_dominant
#print axioms DbMobileExtractedProof.live_reg_join_bottom_ident
#print axioms DbMobileExtractedProof.digest_xor_comm
#print axioms DbMobileExtractedProof.digest_xor_assoc
#print axioms DbMobileExtractedProof.digest_xor_self_zero
#print axioms DbMobileExtractedProof.digest_xor_zero_ident
#print axioms DbMobileExtractedProof.digest_eq_iff
#print axioms DbMobileExtractedProof.xorshr31_involutive
#print axioms DbMobileExtractedProof.mul_mod_2p61_in_range
#print axioms DbMobileExtractedProof.mul_mod_2p61_shipped_bijection
#print axioms DbMobileExtractedProof.mixedkey_cmp_strict_total_order
#print axioms DbMobileExtractedProof.adml_constants_well_formed
#print axioms DbMobileExtractedProof.adml_op_valid_p_iff
#print axioms DbMobileExtractedProof.admp_constants_well_formed
#print axioms DbMobileExtractedProof.admq_wasm_budget_sound
#print axioms DbMobileExtractedProof.admq_op_valid_p_iff
#print axioms DbMobileExtractedProof.admr_status_valid_p_iff
#print axioms DbMobileExtractedProof.admit_constants_well_formed
#print axioms DbMobileExtractedProof.fresh_ckpt_net_gain_sound
#print axioms DbMobileExtractedProof.sync_and_fpt_bounds_well_formed
