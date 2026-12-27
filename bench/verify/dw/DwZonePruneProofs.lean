-- @alien-proof: proof-of-extracted
-- @alien-extraction-check: bench/verify/bound/check-bound-extraction.aln
/- Zone-map pruning, proved over the shipped code.

   A stripe whose zone map cannot match a predicate is skipped without being read. If a skipped stripe held a matching
   row, the query would silently lose it. The block below holds the decisions behind `dw.column/dw-zone-may-match`
   (integer, string and float zones), the string bound truncation, `dw.column/dw-zone-span-below-p`, and
   `dw.column/int-zone-all-match-p`, which lets a scan drop a check that every row already passes. Production callers:
   `dw.exec_scan/dw-stripe-pruned-p` and `dw-simplify-pred-for-stripe`, the fixed-query kernels in dw/exec_agg,
   exec_join, exec_par, exec_stream and query_dsl, the join key ranges of dw/aql_exec_vec, db/dw_bridge and
   db/dw_htap_delta, and the dense group-by paths in dw/aql_exec_*.

   What the soundness theorems say. They take any list of rows that the zone covers (`IntZoneCovers`, `StrZoneCovers`,
   `FltZoneCovers`) and show that a refused stripe has no matching row.
   - Integer zones: rows and literals are integers of one kind. For a column of decimals both are the unscaled values.
   - String zones: rows and literals are byte strings of one kind, compared by their bytes. The model of a row does
     not say whether it is a string or bytes, although the row evaluator orders every string below every bytes value.
   - A literal of any other kind keeps the stripe unless it is NULL, whatever the row evaluator makes of it.
   So they say nothing about a caller that passes a literal of the wrong kind for its column.
   `dw.exec_scan/zone-literal` maps the literals of a query and refuses the wrong kinds. It is not extracted, and
   neither is the step from a predicate to its checks.
   - Float zones: only the choice of the least and greatest rank and the decision from comparison signs are proved,
     for signs that come from a total order (`FltOrder`), which is an assumption here because alien-lean does not
     model doubles. The step from a rank to its double, the comparison of doubles, the literal kind tests, NULL
     literals and IS NULL in the float arm are not covered.
   - `int-zone-all-match-p` is the integer case of dropping a check. The float case, in
     `dw.exec_scan/zone-all-match-check`, is not covered at all.
   Most claims are about safety only. A rule that never pruned would contradict the `keep_exact` claims, but a
   `truncate-str-max` that never gave a bound for a short string, or an `int-zone-all-match-p` that never dropped a
   check, would contradict nothing here. That the zone builders and `dw-zone-merge` establish `*ZoneCovers` is not
   proved, apart from the truncation of string bounds.

   tests/dw/dw_zone_prune_boundary_test.aln drives all of these through the scan planner, checks every verdict against
   the rows and counts the verdicts of each kind. tests/dw/dw_wide_domain_test.aln runs queries over columns that span
   the whole integer domain on the paths that ask `dw-zone-span-below-p`, the fixed queries at each edge of a zone,
   and the queries that count straight into an array with keys just outside it.

   Code that is not covered because it reads or builds zones itself. check-bound-callers.aln fails when a function
   under lib/ or examples/ takes a zone apart or makes one and is not named here.
   - Answers: `meta-agg-one` (dw/aql_exec_util) gives COUNT, MIN and MAX from zones alone. The wide-domain test asks it
     about NaN and infinities.
   - Sums: `dw-q1-eval-chunk` (dw/exec_agg) picks a shorter exact sum when the float bounds of the zone are finite and
     positive, and relies on them to hold every amount. `q3-bounds-loop` there tells `dw-q3-dense-bounds` whether every
     amount is positive, in which case only groups with a sum above zero are kept. The wide-domain test asks both
     engines with amounts that are not. `safe-int-sum-col-p` (dw/aql_exec_agg), `star-str2-zones-bounded`
     (dw/aql_exec_vec) and `stripe-sum-safe-p` (db/dw_bridge) skip an overflow check when all values are small.
   - NULL and NaN counts: `tbl-int-col-nonnull-p` (dw/aql_exec_ext), `col-nonnull-all-st` (dw/aql_exec_fast),
     `zm-has-nulls-p` (dw/exec_stream) and `dw-zone-flt-no-nan` (dw/query_dsl) choose loops without NULL or NaN tests.
   - Order: `disjoint-st-lp` (dw/aql_exec_ext), `col-sorted-asc-lp` (dw/aql_exec_semi) and `q6-stripes-streamable`
     (dw/exec_join) compare the zones of neighboring stripes.
   - Ranges of keys that ask `dw-zone-span-below-p` whether an array is small enough: `dense-int-dom`
     (dw/aql_exec_agg), `dw-fj-col-direct-range` and `dw-fj-mp-col-range` (dw/aql_exec_fused_join) and
     `dw-par-try-glob-unfilt-fast` (dw/aql_exec_par_ext).
   - Ranges of keys with a span test of their own, or whose caller has one: `stripe-key-bounds`, `st-range-having-lp`
     and `st-range-having-cols-lp` (dw/aql_exec_ext), `dw-fj-id-idx-prep` and `dw-fj-check-cd-ja-3i32`
     (dw/aql_exec_fused_join), `try-par-left-join-cnt-table` and `try-par-left-join-cnt-direct` (dw/aql_exec_par),
     `dw-par-cond-agg` (dw/aql_exec_par_ext), `key-range-lp` (dw/aql_exec_semi), `dw-q4-users-bounds` (dw/exec_join),
     `probe-key-bounds-loop` (dw/exec_stream), `footer-int-span-lp` (dw/parquet_scan) and `dense-i64-group-cap`
     (db/dw_bridge). `colchunk-range` (dw/aql_exec_fused_join), dw/aql_exec_vec, dist_exec and exec_window test the
     span of keys that they read from rows.
   - Merged zones: `dw-col-int-zone-st` and `build-join-zones-lp` (dw/aql_exec_util).
   - Files: `encode-zone-map`, `parse-zone-map`, `flt-zone-valid-p`, `zero-zone-valid-p`, `str-zone-valid-p` and
     `zone-valid-for-col-p` (dw/format_core) write, read and check zones. `pq-chunk->zonemap` (dw/codec_parquet),
     `zone-int-bounds`, `unknown-int-zone`, `reconcile-zone` and `zone-keeps-p` (dw/parquet_scan) take them from a
     Parquet footer or compare them with it.
   - `dist-q1-one-node` (dw/dist_exec) has no zone but skips a shard, or its time check, by the least and greatest time
     of the shard. The wide-domain test runs it at each edge.

   Integers are 61-bit fixnums and strings are shorter than 2^60 bytes, as in the runtime. `fuel` bounds an extracted
   loop.
-/

-- BEGIN EXTRACTED BOUND
-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace DwZonePruneProofs

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

inductive DwSchemaDwval where
  | dw_schema_dwvalnull : DwSchemaDwval
  | dw_schema_dwvali64 (v : Int) : DwSchemaDwval
  | dw_schema_dwvali32 (v : Int) : DwSchemaDwval
  | dw_schema_dwvalf64 (v : Float) : DwSchemaDwval
  | dw_schema_dwvalf32 (v : Float) : DwSchemaDwval
  | dw_schema_dwvalbool (v : Bool) : DwSchemaDwval
  | dw_schema_dwvaldec64 (v : Int) (scale : Int) : DwSchemaDwval
  | dw_schema_dwvalstr (v : List UInt8) : DwSchemaDwval
  | dw_schema_dwvalbytes (v : List UInt8) : DwSchemaDwval
  deriving Repr

inductive DwColumnDwzoneop where
  | dw_column_zmeq : DwColumnDwzoneop
  | dw_column_zmne : DwColumnDwzoneop
  | dw_column_zmlt : DwColumnDwzoneop
  | dw_column_zmle : DwColumnDwzoneop
  | dw_column_zmgt : DwColumnDwzoneop
  | dw_column_zmge : DwColumnDwzoneop
  | dw_column_zmbetween : DwColumnDwzoneop
  | dw_column_zmisnull : DwColumnDwzoneop
  | dw_column_zmisnotnull : DwColumnDwzoneop
  deriving Repr, DecidableEq

/-- Alien type: (v : DwSchemaDwval) -> Bool -/
def dw_schema_dw_val_null_p (__xal_var_v : AVal) : AVal :=
  (aGuardTy ((fun __xal_v => aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalnull" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvali64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvali32" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalf64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalf32" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalbool" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvaldec64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalstr" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalbytes" __xal_v) __xal_var_v) __xal_var_v (let __xal_m := __xal_var_v; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_15:dw.schema/dwval:dw.schema/dwvalnull")) (aUnmodelled "match:168-5-8-764874749-233285739-140173795-595242261" __xal_m)) then aTrue else AVal.nil)))

@[simp] def dw_schema_dw_val_null_p_typed (__xal_var_v : DwSchemaDwval) : Bool :=
  (match __xal_var_v with | .dw_schema_dwvalnull => true | _ => false)

/-- Alien type: Int -/
def dw_column_zm_flag_has_pos_inf : AVal :=
  (aRet61 (AVal.int 16))

def dw_column_zm_flag_has_pos_inf_int : Int :=
  16

@[simp] def dw_column_zm_flag_has_pos_inf_typed : Int :=
  16

/-- Alien type: Int -/
def dw_column_zm_flag_has_neg_inf : AVal :=
  (aRet61 (AVal.int 32))

def dw_column_zm_flag_has_neg_inf_int : Int :=
  32

@[simp] def dw_column_zm_flag_has_neg_inf_typed : Int :=
  32

/-- Alien type: (st : List UInt8) -> List UInt8 -/
def dw_column_truncate_str_min (__xal_var_st : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_st) __xal_var_st (let __xal_ret := (if aTruth (aFxLe (aLen __xal_var_st) (AVal.int 64)) then __xal_var_st else (aSubstring __xal_var_st (AVal.int 0) (AVal.int 64))); (aGuardTy (aIsStr __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: (mn : Int) -> (mx : Int) -> (lim : Int) -> Bool -/
def dw_column_dw_zone_span_below_p (__xal_var_mn : AVal) (__xal_var_mx : AVal) (__xal_var_lim : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_mn) (aGuard (aIn61 __xal_var_mx) (aGuard (aIn61 __xal_var_lim) (if aTruth (let __xal_or := (aFxGe __xal_var_mn (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxLt __xal_var_mx (AVal.int 0))) then (aFxLt (aFxSub __xal_var_mx __xal_var_mn) __xal_var_lim) else (if aTruth (aFxLt __xal_var_mx __xal_var_lim) then (if aTruth (aFxGt __xal_var_mn (aFxSub (AVal.int 0) __xal_var_lim)) then (aFxLt (aFxSub __xal_var_mx __xal_var_mn) __xal_var_lim) else AVal.nil) else AVal.nil)))))

@[simp] def dw_column_dw_zone_span_below_p_typed (__xal_var_mn : Int) (__xal_var_mx : Int) (__xal_var_lim : Int) : Bool :=
  (if _h : ((decide ((aFxWrap __xal_var_mn) >= (aFxWrap 0))) || (decide ((aFxWrap __xal_var_mx) < (aFxWrap 0)))) then (decide ((aFxWrap (aFxSubInt __xal_var_mx __xal_var_mn)) < (aFxWrap __xal_var_lim))) else (((decide ((aFxWrap __xal_var_mx) < (aFxWrap __xal_var_lim))) && (decide ((aFxWrap __xal_var_mn) > (aFxWrap (aFxSubInt 0 __xal_var_lim))))) && (decide ((aFxWrap (aFxSubInt __xal_var_mx __xal_var_mn)) < (aFxWrap __xal_var_lim)))))

/-- Alien type: (fl : Int) -> Bool -/
def dw_column_dw_zone_flt_inf_p (__xal_var_fl : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_fl) (aNot (aFxEq (aFxAnd __xal_var_fl (aFxOr dw_column_zm_flag_has_pos_inf dw_column_zm_flag_has_neg_inf)) (AVal.int 0))))

@[simp] def dw_column_dw_zone_flt_inf_p_typed (__xal_var_fl : Int) : Bool :=
  (!(decide ((aFxWrap (aFxAndInt __xal_var_fl (aFxOrInt dw_column_zm_flag_has_pos_inf_typed dw_column_zm_flag_has_neg_inf_typed))) = (aFxWrap 0))))

/-- Alien type: (fc : Int) -> (nanc : Int) -> (flags : Int) -> Bool -/
def dw_column_flt_zone_nonnull_p (__xal_var_fc : AVal) (__xal_var_nanc : AVal) (__xal_var_flags : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_fc) (aGuard (aIn61 __xal_var_nanc) (aGuard (aIn61 __xal_var_flags) (let __xal_or := (aFxGt __xal_var_fc (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_nanc (AVal.int 0)); if aTruth __xal_or then __xal_or else (dw_column_dw_zone_flt_inf_p __xal_var_flags))))))

@[simp] def dw_column_flt_zone_nonnull_p_typed (__xal_var_fc : Int) (__xal_var_nanc : Int) (__xal_var_flags : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_fc) > (aFxWrap 0) then true else (if _h : (aFxWrap __xal_var_nanc) > (aFxWrap 0) then true else (dw_column_dw_zone_flt_inf_p_typed __xal_var_flags)))

/-- Alien type: (fc : Int) -> (flags : Int) -> Int -/
def dw_column_flt_zone_lo_rank (__xal_var_fc : AVal) (__xal_var_flags : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_fc) (aGuard (aIn61 __xal_var_flags) (aRet61 (if aTruth (aNot (aFxEq (aFxAnd __xal_var_flags dw_column_zm_flag_has_neg_inf) (AVal.int 0))) then (AVal.int 0) else (if aTruth (aFxGt __xal_var_fc (AVal.int 0)) then (AVal.int 1) else (if aTruth (aNot (aFxEq (aFxAnd __xal_var_flags dw_column_zm_flag_has_pos_inf) (AVal.int 0))) then (AVal.int 2) else (AVal.int 3)))))))

@[simp] def dw_column_flt_zone_lo_rank_typed (__xal_var_fc : Int) (__xal_var_flags : Int) : Int :=
  (if _h : (!(decide ((aFxWrap (aFxAndInt __xal_var_flags dw_column_zm_flag_has_neg_inf_typed)) = (aFxWrap 0)))) then 0 else (if _h : (aFxWrap __xal_var_fc) > (aFxWrap 0) then 1 else (if _h : (!(decide ((aFxWrap (aFxAndInt __xal_var_flags dw_column_zm_flag_has_pos_inf_typed)) = (aFxWrap 0)))) then 2 else 3)))

/-- Alien type: (fc : Int) -> (nanc : Int) -> (flags : Int) -> Int -/
def dw_column_flt_zone_hi_rank (__xal_var_fc : AVal) (__xal_var_nanc : AVal) (__xal_var_flags : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_fc) (aGuard (aIn61 __xal_var_nanc) (aGuard (aIn61 __xal_var_flags) (aRet61 (if aTruth (aFxGt __xal_var_nanc (AVal.int 0)) then (AVal.int 3) else (if aTruth (aNot (aFxEq (aFxAnd __xal_var_flags dw_column_zm_flag_has_pos_inf) (AVal.int 0))) then (AVal.int 2) else (if aTruth (aFxGt __xal_var_fc (AVal.int 0)) then (AVal.int 1) else (AVal.int 0))))))))

@[simp] def dw_column_flt_zone_hi_rank_typed (__xal_var_fc : Int) (__xal_var_nanc : Int) (__xal_var_flags : Int) : Int :=
  (if _h : (aFxWrap __xal_var_nanc) > (aFxWrap 0) then 3 else (if _h : (!(decide ((aFxWrap (aFxAndInt __xal_var_flags dw_column_zm_flag_has_pos_inf_typed)) = (aFxWrap 0)))) then 2 else (if _h : (aFxWrap __xal_var_fc) > (aFxWrap 0) then 1 else 0)))

/-- Alien type: (op : DwColumnDwzoneop) -> (c_lo : Int) -> (c_hi : Int) -> (c_12 : Int) -> (c_lo2 : Int) -> Bool -/
def dw_column_flt_zone_keep_p (__xal_var_op : AVal) (__xal_var_c_45_lo : AVal) (__xal_var_c_45_hi : AVal) (__xal_var_c_45_12 : AVal) (__xal_var_c_45_lo2 : AVal) : AVal :=
  (aGuardTy ((fun __xal_v => aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmeq" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmne" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmlt" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmle" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmgt" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmge" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmbetween" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmisnull" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmisnotnull" __xal_v) __xal_var_op) __xal_var_op (aGuard (aIn61 __xal_var_c_45_lo) (aGuard (aIn61 __xal_var_c_45_hi) (aGuard (aIn61 __xal_var_c_45_12) (aGuard (aIn61 __xal_var_c_45_lo2) (let __xal_m := __xal_var_op; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmeq")) (aUnmodelled "match:166-108-2164-1016723556-564371942-2177746086-924722060" __xal_m)) then (if aTruth (aFxLe __xal_var_c_45_lo (AVal.int 0)) then (aFxGe __xal_var_c_45_hi (AVal.int 0)) else AVal.nil) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmne")) (aUnmodelled "match:166-115-1762-3278422913-128756119-3384188037-2569375457" __xal_m)) then (aNot (if aTruth (aFxEq __xal_var_c_45_lo (AVal.int 0)) then (aFxEq __xal_var_c_45_hi (AVal.int 0)) else AVal.nil)) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmlt")) (aUnmodelled "match:166-38-1438-1190041180-4260286846-2816557550-591799988" __xal_m)) then (aFxLt __xal_var_c_45_lo (AVal.int 0)) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmle")) (aUnmodelled "match:166-38-1117-194782440-61710822-2315045558-159602112" __xal_m)) then (aFxLe __xal_var_c_45_lo (AVal.int 0)) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmgt")) (aUnmodelled "match:166-38-795-573104390-3753122656-1432778658-518188198" __xal_m)) then (aFxGt __xal_var_c_45_hi (AVal.int 0)) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmge")) (aUnmodelled "match:166-38-473-608734740-4150758066-730520744-2726641668" __xal_m)) then (aFxGe __xal_var_c_45_hi (AVal.int 0)) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmbetween")) (aUnmodelled "match:171-179-5-1838348216-1237637326-3598625470-146337360" __xal_m)) then (if aTruth (aFxLe __xal_var_c_45_12 (AVal.int 0)) then (if aTruth (aFxLe __xal_var_c_45_lo2 (AVal.int 0)) then (aFxGe __xal_var_c_45_hi (AVal.int 0)) else AVal.nil) else AVal.nil) else aTrue)))))))))))))

def dw_column_flt_zone_keep_p_typed (__xal_var_op : DwColumnDwzoneop) (__xal_var_c_45_lo : Int) (__xal_var_c_45_hi : Int) (__xal_var_c_45_12 : Int) (__xal_var_c_45_lo2 : Int) : Bool :=
  (match __xal_var_op with | .dw_column_zmeq => ((decide ((aFxWrap __xal_var_c_45_lo) <= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_c_45_hi) >= (aFxWrap 0)))) | .dw_column_zmne => (!((decide ((aFxWrap __xal_var_c_45_lo) = (aFxWrap 0))) && (decide ((aFxWrap __xal_var_c_45_hi) = (aFxWrap 0))))) | .dw_column_zmlt => (decide ((aFxWrap __xal_var_c_45_lo) < (aFxWrap 0))) | .dw_column_zmle => (decide ((aFxWrap __xal_var_c_45_lo) <= (aFxWrap 0))) | .dw_column_zmgt => (decide ((aFxWrap __xal_var_c_45_hi) > (aFxWrap 0))) | .dw_column_zmge => (decide ((aFxWrap __xal_var_c_45_hi) >= (aFxWrap 0))) | .dw_column_zmbetween => (((decide ((aFxWrap __xal_var_c_45_12) <= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_c_45_lo2) <= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_c_45_hi) >= (aFxWrap 0)))) | _ => true)

/-- Alien type: (v : DwSchemaDwval) -> Bool -/
def dw_column_zone_int_lit_p (__xal_var_v : AVal) : AVal :=
  (aGuardTy ((fun __xal_v => aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalnull" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvali64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvali32" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalf64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalf32" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalbool" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvaldec64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalstr" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalbytes" __xal_v) __xal_var_v) __xal_var_v (let __xal_m := __xal_var_v; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 2)))) (aPatDataTag __xal_m "__data_15:dw.schema/dwval:dw.schema/dwvali64")) (aUnmodelled "match:167-5-297-1868828922-2758533900-3910390464-4164064738" __xal_m)) then aTrue else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 2)))) (aPatDataTag __xal_m "__data_15:dw.schema/dwval:dw.schema/dwvali32")) (aUnmodelled "match:167-5-8-2027934641-2754549723-2331047331-2398139977" __xal_m)) then aTrue else AVal.nil))))

@[simp] def dw_column_zone_int_lit_p_typed (__xal_var_v : DwSchemaDwval) : Bool :=
  (match __xal_var_v with | .dw_schema_dwvali64 _ => true | .dw_schema_dwvali32 _ => true | _ => false)

/-- Alien type: (v1 : DwSchemaDwval) -> (v2 : DwSchemaDwval) -> Bool -/
def dw_column_zone_str_same_kind_p (__xal_var_v1 : AVal) (__xal_var_v2 : AVal) : AVal :=
  (aGuardTy ((fun __xal_v => aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalnull" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvali64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvali32" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalf64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalf32" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalbool" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvaldec64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalstr" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalbytes" __xal_v) __xal_var_v1) __xal_var_v1 (aGuardTy ((fun __xal_v => aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalnull" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvali64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvali32" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalf64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalf32" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalbool" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvaldec64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalstr" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalbytes" __xal_v) __xal_var_v2) __xal_var_v2 (let __xal_m := __xal_var_v1; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 2)))) (aPatDataTag __xal_m "__data_15:dw.schema/dwval:dw.schema/dwvalstr")) (aUnmodelled "match:167-363-661-3894235161-680148751-786355471-4029938481" __xal_m)) then (let __xal_m := __xal_var_v2; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 2)))) (aPatDataTag __xal_m "__data_15:dw.schema/dwval:dw.schema/dwvalstr")) (aUnmodelled "match:167-5-8-4255846484-959549454-1530322022-4093814780" __xal_m)) then aTrue else AVal.nil)) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 2)))) (aPatDataTag __xal_m "__data_15:dw.schema/dwval:dw.schema/dwvalbytes")) (aUnmodelled "match:169-365-8-2815107737-4043432091-3641532073-3469032649" __xal_m)) then (let __xal_m := __xal_var_v2; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 2)))) (aPatDataTag __xal_m "__data_15:dw.schema/dwval:dw.schema/dwvalbytes")) (aUnmodelled "match:169-5-8-2981916608-1748001962-348705562-2603133896" __xal_m)) then aTrue else AVal.nil)) else AVal.nil)))))

@[simp] def dw_column_zone_str_same_kind_p_typed (__xal_var_v1 : DwSchemaDwval) (__xal_var_v2 : DwSchemaDwval) : Bool :=
  (match __xal_var_v1 with | .dw_schema_dwvalstr _ => (match __xal_var_v2 with | .dw_schema_dwvalstr _ => true | _ => false) | .dw_schema_dwvalbytes _ => (match __xal_var_v2 with | .dw_schema_dwvalbytes _ => true | _ => false) | _ => false)

/-- Alien type: (mn : Int) -> (mx : Int) -> (nn : Int) -> (nc : Int) -> (op : DwColumnDwzoneop) -> (v1 : DwSchemaDwval) -> (v2 : DwSchemaDwval) -> Bool -/
def dw_column_int_zone_may_match (__xal_var_mn : AVal) (__xal_var_mx : AVal) (__xal_var_nn : AVal) (__xal_var_nc : AVal) (__xal_var_op : AVal) (__xal_var_v1 : AVal) (__xal_var_v2 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_mn) (aGuard (aIn61 __xal_var_mx) (aGuard (aIn61 __xal_var_nn) (aGuard (aIn61 __xal_var_nc) (aGuardTy ((fun __xal_v => aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmeq" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmne" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmlt" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmle" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmgt" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmge" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmbetween" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmisnull" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmisnotnull" __xal_v) __xal_var_op) __xal_var_op (aGuardTy ((fun __xal_v => aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalnull" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvali64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvali32" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalf64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalf32" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalbool" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvaldec64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalstr" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalbytes" __xal_v) __xal_var_v1) __xal_var_v1 (aGuardTy ((fun __xal_v => aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalnull" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvali64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvali32" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalf64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalf32" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalbool" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvaldec64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalstr" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalbytes" __xal_v) __xal_var_v2) __xal_var_v2 (let __xal_m := __xal_var_op; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmisnull")) (aUnmodelled "match:170-33-5019-903479621-245146847-326430593-3146286709" __xal_m)) then (aFxGt __xal_var_nc (AVal.int 0)) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmisnotnull")) (aUnmodelled "match:173-33-4694-692787974-1849317060-4096443984-708518862" __xal_m)) then (aFxGt __xal_var_nn (AVal.int 0)) else ((fun __xal_var_bt __xal_var_k1 => (if aTruth (aFxEq __xal_var_nn (AVal.int 0)) then AVal.nil else (if aTruth (if aTruth (aNot (aNull __xal_var_k1)) then (let __xal_or := (aNot __xal_var_bt); if aTruth __xal_or then __xal_or else (dw_column_zone_int_lit_p __xal_var_v2)) else AVal.nil) then (let __xal_m := __xal_var_op; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmeq")) (aUnmodelled "match:166-94-2620-3805479746-4287470344-2596567344-757724842" __xal_m)) then (if aTruth (aLe __xal_var_mn __xal_var_k1) then (aLe __xal_var_k1 __xal_var_mx) else AVal.nil) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmne")) (aUnmodelled "match:166-107-2225-2397924448-3819313298-3556619414-3255851272" __xal_m)) then (aNot (if aTruth (aNumEq __xal_var_mn __xal_var_k1) then (aNumEq __xal_var_mx __xal_var_k1) else AVal.nil)) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmlt")) (aUnmodelled "match:166-31-1909-3229908426-3289846992-28828470-3503950266" __xal_m)) then (aLt __xal_var_mn __xal_var_k1) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmle")) (aUnmodelled "match:166-31-1592-3583997436-2203086234-2502653778-599041876" __xal_m)) then (aLe __xal_var_mn __xal_var_k1) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmgt")) (aUnmodelled "match:166-31-1274-2845401508-1538775802-1087379234-2118691100" __xal_m)) then (aGt __xal_var_mx __xal_var_k1) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmge")) (aUnmodelled "match:166-31-958-2715438590-2652662712-3603373972-249825446" __xal_m)) then (aGe __xal_var_mx __xal_var_k1) else (let __xal_var_k2 := (let __xal_m := __xal_var_v2; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 2)))) (aPatDataTag __xal_m "__data_15:dw.schema/dwval:dw.schema/dwvali64")) (aUnmodelled "match:167-64-361-259507001-4181205835-2557652079-974571905" __xal_m)) then (let __xal_var_x := (aVecRef __xal_m (AVal.int 1)); __xal_var_x) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 2)))) (aPatDataTag __xal_m "__data_15:dw.schema/dwval:dw.schema/dwvali32")) (aUnmodelled "match:167-64-12-3116176734-497188504-3304749652-1541970806" __xal_m)) then (let __xal_var_x := (aVecRef __xal_m (AVal.int 1)); __xal_var_x) else (AVal.int 0)))); (if aTruth (aLe __xal_var_k1 __xal_var_k2) then (if aTruth (aLe __xal_var_mn __xal_var_k2) then (aGe __xal_var_mx __xal_var_k1) else AVal.nil) else AVal.nil))))))))) else (aNot (let __xal_or := (dw_schema_dw_val_null_p __xal_var_v1); if aTruth __xal_or then __xal_or else (if aTruth __xal_var_bt then (dw_schema_dw_val_null_p __xal_var_v2) else AVal.nil)))))) (let __xal_m := __xal_var_op; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmbetween")) (aUnmodelled "match:171-5-8-3175434538-3393021256-2316080134-802604810" __xal_m)) then aTrue else AVal.nil)) (let __xal_m := __xal_var_v1; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 2)))) (aPatDataTag __xal_m "__data_15:dw.schema/dwval:dw.schema/dwvali64")) (aUnmodelled "match:167-64-356-855129231-1324549945-3859375793-788082999" __xal_m)) then (let __xal_var_x := (aVecRef __xal_m (AVal.int 1)); __xal_var_x) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 2)))) (aPatDataTag __xal_m "__data_15:dw.schema/dwval:dw.schema/dwvali32")) (aUnmodelled "match:167-64-8-1675976133-3101382411-3375447337-328881445" __xal_m)) then (let __xal_var_x := (aVecRef __xal_m (AVal.int 1)); __xal_var_x) else AVal.nil))))))))))))))

/-- Alien type: (mn : Int) -> (mx : Int) -> (nn : Int) -> (nl : Int) -> (op : DwColumnDwzoneop) -> (m1 : DwSchemaDwval) -> (m2 : DwSchemaDwval) -> Bool -/
def dw_column_int_zone_all_match_p (__xal_var_mn : AVal) (__xal_var_mx : AVal) (__xal_var_nn : AVal) (__xal_var_nl : AVal) (__xal_var_op : AVal) (__xal_var_m1 : AVal) (__xal_var_m2 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_mn) (aGuard (aIn61 __xal_var_mx) (aGuard (aIn61 __xal_var_nn) (aGuard (aIn61 __xal_var_nl) (aGuardTy ((fun __xal_v => aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmeq" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmne" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmlt" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmle" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmgt" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmge" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmbetween" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmisnull" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmisnotnull" __xal_v) __xal_var_op) __xal_var_op (aGuardTy ((fun __xal_v => aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalnull" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvali64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvali32" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalf64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalf32" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalbool" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvaldec64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalstr" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalbytes" __xal_v) __xal_var_m1) __xal_var_m1 (aGuardTy ((fun __xal_v => aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalnull" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvali64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvali32" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalf64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalf32" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalbool" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvaldec64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalstr" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalbytes" __xal_v) __xal_var_m2) __xal_var_m2 (if aTruth (if aTruth (aFxGt __xal_var_nn (AVal.int 0)) then (aFxEq __xal_var_nl (AVal.int 0)) else AVal.nil) then (let __xal_m := __xal_var_m1; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 2)))) (aPatDataTag __xal_m "__data_15:dw.schema/dwval:dw.schema/dwvali64")) (aUnmodelled "match:167-3285-368-3732716077-1000840327-3521096169-580372413" __xal_m)) then (let __xal_var_k1 := (aVecRef __xal_m (AVal.int 1)); (let __xal_m := __xal_var_op; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmeq")) (aUnmodelled "match:166-100-2777-105784383-1440335921-3645982447-2754713519" __xal_m)) then (if aTruth (aNumEq __xal_var_mn __xal_var_k1) then (aNumEq __xal_var_mx __xal_var_k1) else AVal.nil) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmne")) (aUnmodelled "match:166-120-2369-3446989115-2298158541-3736721477-3241535699" __xal_m)) then (let __xal_or := (aLt __xal_var_mx __xal_var_k1); if aTruth __xal_or then __xal_or else (aGt __xal_var_mn __xal_var_k1)) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmlt")) (aUnmodelled "match:166-31-2051-2022473976-2149628818-2976522772-3397510136" __xal_m)) then (aLt __xal_var_mx __xal_var_k1) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmle")) (aUnmodelled "match:166-31-1734-3058697357-2165053723-2544319361-512816941" __xal_m)) then (aLe __xal_var_mx __xal_var_k1) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmgt")) (aUnmodelled "match:166-31-1416-1985441541-2768749675-3648823971-2317961085" __xal_m)) then (aGt __xal_var_mn __xal_var_k1) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmge")) (aUnmodelled "match:166-31-1099-3719589917-600361535-3303626627-3370536309" __xal_m)) then (aGe __xal_var_mn __xal_var_k1) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmbetween")) (aUnmodelled "match:171-509-301-2210430768-506911294-206452902-661646664" __xal_m)) then (let __xal_m := __xal_var_m2; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 2)))) (aPatDataTag __xal_m "__data_15:dw.schema/dwval:dw.schema/dwvali64")) (aUnmodelled "match:167-148-8-3374401400-2114844782-3073893270-3558156128" __xal_m)) then (let __xal_var_k2 := (aVecRef __xal_m (AVal.int 1)); (if aTruth (aGe __xal_var_mn __xal_var_k1) then (aLe __xal_var_mx __xal_var_k2) else AVal.nil)) else AVal.nil)) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmisnotnull")) (aUnmodelled "match:173-5-8-1687425038-815676188-1458587868-565508646" __xal_m)) then aTrue else AVal.nil)))))))))) else (let __xal_m := __xal_var_op; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmisnotnull")) (aUnmodelled "match:173-5-8-1687425038-815676188-1458587868-565508646" __xal_m)) then aTrue else AVal.nil)))) else AVal.nil))))))))

def dw_column_int_zone_all_match_p_typed (__xal_var_mn : Int) (__xal_var_mx : Int) (__xal_var_nn : Int) (__xal_var_nl : Int) (__xal_var_op : DwColumnDwzoneop) (__xal_var_m1 : DwSchemaDwval) (__xal_var_m2 : DwSchemaDwval) : Bool :=
  (if _h : ((decide ((aFxWrap __xal_var_nn) > (aFxWrap 0))) && (decide ((aFxWrap __xal_var_nl) = (aFxWrap 0)))) then (match __xal_var_m1 with | .dw_schema_dwvali64 __xal_var_k1 => (match __xal_var_op with | .dw_column_zmeq => ((decide (__xal_var_mn = __xal_var_k1)) && (decide (__xal_var_mx = __xal_var_k1))) | .dw_column_zmne => ((decide (__xal_var_mx < __xal_var_k1)) || (decide (__xal_var_mn > __xal_var_k1))) | .dw_column_zmlt => (decide (__xal_var_mx < __xal_var_k1)) | .dw_column_zmle => (decide (__xal_var_mx <= __xal_var_k1)) | .dw_column_zmgt => (decide (__xal_var_mn > __xal_var_k1)) | .dw_column_zmge => (decide (__xal_var_mn >= __xal_var_k1)) | .dw_column_zmbetween => (match __xal_var_m2 with | .dw_schema_dwvali64 __xal_var_k2 => ((decide (__xal_var_mn >= __xal_var_k1)) && (decide (__xal_var_mx <= __xal_var_k2))) | _ => false) | .dw_column_zmisnotnull => true | _ => false) | _ => (match __xal_var_op with | .dw_column_zmisnotnull => true | _ => false)) else false)

mutual
/-- Alien type: (a : List UInt8) -> (ao : Int) -> (al : Int) -> (b : List UInt8) -> (bo : Int) -> (bl : Int) -> (i : Int) -> (m : Int) -> Int -/
def dw_schema_str_cmp_loop (fuel : Nat) (__xal_var_a : AVal) (__xal_var_ao : AVal) (__xal_var_al : AVal) (__xal_var_b : AVal) (__xal_var_bo : AVal) (__xal_var_bl : AVal) (__xal_var_i : AVal) (__xal_var_m : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsStr __xal_var_a) __xal_var_a (aGuard (aIn61 __xal_var_ao) (aGuard (aIn61 __xal_var_al) (aGuardTy (aIsStr __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_bo) (aGuard (aIn61 __xal_var_bl) (aGuard (aIn61 __xal_var_i) (aGuard (aIn61 __xal_var_m) (aRet61 (if aTruth (aFxGe __xal_var_i __xal_var_m) then (if aTruth (aFxLt __xal_var_al __xal_var_bl) then (AVal.int (-1)) else (if aTruth (aFxGt __xal_var_al __xal_var_bl) then (AVal.int 1) else (AVal.int 0))) else ((fun __xal_var_ba __xal_var_bb => (if aTruth (aFxLt __xal_var_ba __xal_var_bb) then (AVal.int (-1)) else (if aTruth (aFxGt __xal_var_ba __xal_var_bb) then (AVal.int 1) else (dw_schema_str_cmp_loop fuel __xal_var_a __xal_var_ao __xal_var_al __xal_var_b __xal_var_bo __xal_var_bl (aFxAdd __xal_var_i (AVal.int 1)) __xal_var_m)))) (aCharCodeAt __xal_var_a (aFxAdd __xal_var_ao __xal_var_i)) (aCharCodeAt __xal_var_b (aFxAdd __xal_var_bo __xal_var_i)))))))))))))

/-- Alien type: (s : List UInt8) -> (pos : Int) -> Int -/
def dw_column_find_non_ff_loop (fuel : Nat) (__xal_var_s : AVal) (__xal_var_pos : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsStr __xal_var_s) __xal_var_s (aGuard (aIn61 __xal_var_pos) (aRet61 (if aTruth (aFxLt __xal_var_pos (AVal.int 0)) then (AVal.int (-1)) else (if aTruth (aNot (aFxEq (aCharCodeAt __xal_var_s __xal_var_pos) (AVal.int 255))) then __xal_var_pos else (dw_column_find_non_ff_loop fuel __xal_var_s (aFxSub __xal_var_pos (AVal.int 1))))))))

end

/-- Alien type: (a : List UInt8) -> (ao : Int) -> (al : Int) -> (b : List UInt8) -> (bo : Int) -> (bl : Int) -> Int -/
def dw_schema_dw_str_cmp_slice (fuel : Nat) (__xal_var_a : AVal) (__xal_var_ao : AVal) (__xal_var_al : AVal) (__xal_var_b : AVal) (__xal_var_bo : AVal) (__xal_var_bl : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_a) __xal_var_a (aGuard (aIn61 __xal_var_ao) (aGuard (aIn61 __xal_var_al) (aGuardTy (aIsStr __xal_var_b) __xal_var_b (aGuard (aIn61 __xal_var_bo) (aGuard (aIn61 __xal_var_bl) (aRet61 (dw_schema_str_cmp_loop fuel __xal_var_a __xal_var_ao __xal_var_al __xal_var_b __xal_var_bo __xal_var_bl (AVal.int 0) (if aTruth (aFxLt __xal_var_al __xal_var_bl) then __xal_var_al else __xal_var_bl)))))))))

/-- Alien type: (a : List UInt8) -> (b : List UInt8) -> Int -/
def dw_schema_dw_str_cmp (fuel : Nat) (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_a) __xal_var_a (aGuardTy (aIsStr __xal_var_b) __xal_var_b (aRet61 (dw_schema_dw_str_cmp_slice fuel __xal_var_a (AVal.int 0) (aLen __xal_var_a) __xal_var_b (AVal.int 0) (aLen __xal_var_b)))))

/-- Alien type: (st : List UInt8) -> AVal -/
def dw_column_truncate_str_max (fuel : Nat) (__xal_var_st : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_st) __xal_var_st (let __xal_ret := (if aTruth (aFxLe (aLen __xal_var_st) (AVal.int 64)) then (aCons aTrue __xal_var_st) else (let __xal_var_pfx := (aSubstring __xal_var_st (AVal.int 0) (AVal.int 64)); (let __xal_var_idx := (dw_column_find_non_ff_loop fuel __xal_var_pfx (AVal.int 63)); (if aTruth (aFxLt __xal_var_idx (AVal.int 0)) then (aCons AVal.nil (AVal.str ([] : List UInt8))) else (aCons aTrue (aStrAppend (aSubstring __xal_var_pfx (AVal.int 0) __xal_var_idx) (aBytesByte (aFxAdd (aCharCodeAt __xal_var_pfx __xal_var_idx) (AVal.int 1))))))))); (aGuardTy (aIsPair __xal_ret) __xal_ret __xal_ret)))

/-- Alien type: (mn : List UInt8) -> (mx : List UInt8) -> (hm : Bool) -> (nn : Int) -> (nc : Int) -> (op : DwColumnDwzoneop) -> (v1 : DwSchemaDwval) -> (v2 : DwSchemaDwval) -> Bool -/
def dw_column_str_zone_may_match (fuel : Nat) (__xal_var_mn : AVal) (__xal_var_mx : AVal) (__xal_var_hm : AVal) (__xal_var_nn : AVal) (__xal_var_nc : AVal) (__xal_var_op : AVal) (__xal_var_v1 : AVal) (__xal_var_v2 : AVal) : AVal :=
  (aGuardTy (aIsStr __xal_var_mn) __xal_var_mn (aGuardTy (aIsStr __xal_var_mx) __xal_var_mx (aGuard (aIn61 __xal_var_nn) (aGuard (aIn61 __xal_var_nc) (aGuardTy ((fun __xal_v => aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmeq" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmne" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmlt" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmle" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmgt" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmge" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmbetween" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmisnull" __xal_v || aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmisnotnull" __xal_v) __xal_var_op) __xal_var_op (aGuardTy ((fun __xal_v => aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalnull" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvali64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvali32" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalf64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalf32" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalbool" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvaldec64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalstr" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalbytes" __xal_v) __xal_var_v1) __xal_var_v1 (aGuardTy ((fun __xal_v => aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalnull" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvali64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvali32" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalf64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalf32" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalbool" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvaldec64" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalstr" __xal_v || aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalbytes" __xal_v) __xal_var_v2) __xal_var_v2 (let __xal_m := __xal_var_op; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmisnull")) (aUnmodelled "match:170-33-5369-3079579526-1358354188-1129792928-2796068718" __xal_m)) then (aFxGt __xal_var_nc (AVal.int 0)) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmisnotnull")) (aUnmodelled "match:173-33-5043-734819661-2411238603-2826934049-1154598253" __xal_m)) then (aFxGt __xal_var_nn (AVal.int 0)) else ((fun __xal_var_bt __xal_var_k1 => (if aTruth (aFxEq __xal_var_nn (AVal.int 0)) then AVal.nil else (if aTruth (if aTruth (aNot (aNull __xal_var_k1)) then (let __xal_or := (aNot __xal_var_bt); if aTruth __xal_or then __xal_or else (dw_column_zone_str_same_kind_p __xal_var_v1 __xal_var_v2)) else AVal.nil) then (let __xal_var_c_45_lo := (dw_schema_dw_str_cmp fuel __xal_var_mn __xal_var_k1); (let __xal_var_c_45_hi := (if aTruth __xal_var_hm then (dw_schema_dw_str_cmp fuel __xal_var_mx __xal_var_k1) else (AVal.int 1)); (let __xal_m := __xal_var_op; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmeq")) (aUnmodelled "match:166-108-2656-1961017607-257212285-1712560519-1943069927" __xal_m)) then (if aTruth (aFxLe __xal_var_c_45_lo (AVal.int 0)) then (aFxGe __xal_var_c_45_hi (AVal.int 0)) else AVal.nil) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmne")) (aUnmodelled "match:166-5-2367-905337486-1915129916-182215264-1841832886" __xal_m)) then aTrue else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmlt")) (aUnmodelled "match:166-38-2045-3707274877-233063891-898884369-628484813" __xal_m)) then (aFxLt __xal_var_c_45_lo (AVal.int 0)) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmle")) (aUnmodelled "match:166-38-1721-1908723101-694490091-1124263235-3065281253" __xal_m)) then (aFxLe __xal_var_c_45_lo (AVal.int 0)) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmgt")) (aUnmodelled "match:166-38-1397-125001639-1551578193-1507284609-3451025407" __xal_m)) then (aFxGt __xal_var_c_45_hi (AVal.int 0)) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmge")) (aUnmodelled "match:166-38-1073-3346732302-2028877952-933234504-2439883718" __xal_m)) then (aFxGe __xal_var_c_45_hi (AVal.int 0)) else (let __xal_var_k2 := (let __xal_m := __xal_var_v2; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 2)))) (aPatDataTag __xal_m "__data_15:dw.schema/dwval:dw.schema/dwvalstr")) (aUnmodelled "match:167-66-380-3999053429-154024787-2219049885-2257379749" __xal_m)) then (let __xal_var_st := (aVecRef __xal_m (AVal.int 1)); __xal_var_st) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 2)))) (aPatDataTag __xal_m "__data_15:dw.schema/dwval:dw.schema/dwvalbytes")) (aUnmodelled "match:169-66-28-536004930-944374508-2468926566-4169220082" __xal_m)) then (let __xal_var_st := (aVecRef __xal_m (AVal.int 1)); __xal_var_st) else (AVal.str ([] : List UInt8))))); (if aTruth (aFxLe (dw_schema_dw_str_cmp fuel __xal_var_k1 __xal_var_k2) (AVal.int 0)) then (if aTruth (aFxLe (dw_schema_dw_str_cmp fuel __xal_var_mn __xal_var_k2) (AVal.int 0)) then (aFxGe __xal_var_c_45_hi (AVal.int 0)) else AVal.nil) else AVal.nil))))))))))) else (aNot (let __xal_or := (dw_schema_dw_val_null_p __xal_var_v1); if aTruth __xal_or then __xal_or else (if aTruth __xal_var_bt then (if aTruth (aNot (aNull __xal_var_k1)) then (dw_schema_dw_val_null_p __xal_var_v2) else AVal.nil) else AVal.nil)))))) (let __xal_m := __xal_var_op; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 1)))) (aPatDataTag __xal_m "__data_18:dw.column/dwzoneop:dw.column/zmbetween")) (aUnmodelled "match:171-5-8-3175434538-3393021256-2316080134-802604810" __xal_m)) then aTrue else AVal.nil)) (let __xal_m := __xal_var_v1; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 2)))) (aPatDataTag __xal_m "__data_15:dw.schema/dwval:dw.schema/dwvalstr")) (aUnmodelled "match:167-66-360-3752912495-3037296449-1550579185-1771031575" __xal_m)) then (let __xal_var_st := (aVecRef __xal_m (AVal.int 1)); __xal_var_st) else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 2)))) (aPatDataTag __xal_m "__data_15:dw.schema/dwval:dw.schema/dwvalbytes")) (aUnmodelled "match:169-66-8-1725063376-735146486-2013977936-3298061376" __xal_m)) then (let __xal_var_st := (aVecRef __xal_m (AVal.int 1)); __xal_var_st) else AVal.nil))))))))))))))

namespace AlienNative

-- [alien-lean --typed] omitted DwZonePruneProofs.AlienNative.dw_schema_dw_val_null_p: unsupported parameter or return type
def dw_column_zm_flag_has_pos_inf : _root_.Int64 :=
  (_root_.Int64.ofInt ((16 : _root_.Int)))

theorem dw_column_zm_flag_has_pos_inf_aval_bridge :
    _root_.DwZonePruneProofs.dw_column_zm_flag_has_pos_inf = _root_.AlienTypedPrelude.aOfI64 (dw_column_zm_flag_has_pos_inf) := by
  have __xal_he0 : (_root_.Int64.ofInt 16).toInt = 16 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl0 : _root_.AlienPrelude.AVal.int 16 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 16) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he0]
  have __xal_hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 16) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals try simp only [_root_.DwZonePruneProofs.dw_column_zm_flag_has_pos_inf, dw_column_zm_flag_has_pos_inf, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.alien_aBool_or_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_false, _root_.AlienTypedPrelude.aBool_true, _root_.AlienTypedPrelude.aOfBool_false, _root_.AlienTypedPrelude.aOfBool_true, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r]
  all_goals try simp only [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.DwZonePruneProofs.dw_column_zm_flag_has_pos_inf, dw_column_zm_flag_has_pos_inf, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.alien_aBool_or_ite, _root_.AlienTypedPrelude.aBool_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self]
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)

def dw_column_zm_flag_has_neg_inf : _root_.Int64 :=
  (_root_.Int64.ofInt ((32 : _root_.Int)))

theorem dw_column_zm_flag_has_neg_inf_aval_bridge :
    _root_.DwZonePruneProofs.dw_column_zm_flag_has_neg_inf = _root_.AlienTypedPrelude.aOfI64 (dw_column_zm_flag_has_neg_inf) := by
  have __xal_he0 : (_root_.Int64.ofInt 32).toInt = 32 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl0 : _root_.AlienPrelude.AVal.int 32 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 32) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he0]
  have __xal_hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 32) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals try simp only [_root_.DwZonePruneProofs.dw_column_zm_flag_has_neg_inf, dw_column_zm_flag_has_neg_inf, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.alien_aBool_or_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_false, _root_.AlienTypedPrelude.aBool_true, _root_.AlienTypedPrelude.aOfBool_false, _root_.AlienTypedPrelude.aOfBool_true, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r]
  all_goals try simp only [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.DwZonePruneProofs.dw_column_zm_flag_has_neg_inf, dw_column_zm_flag_has_neg_inf, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.alien_aBool_or_ite, _root_.AlienTypedPrelude.aBool_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self]
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)

-- [alien-lean --typed] omitted DwZonePruneProofs.AlienNative.dw_column_truncate_str_min: unsupported body expression or callee
def dw_column_dw_zone_span_below_p (__xal_var_mn : _root_.Int64) (__xal_var_mx : _root_.Int64) (__xal_var_lim : _root_.Int64) : _root_.Bool :=
  (if ((((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_mn) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) || ((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_mx) ((_root_.Int64.ofInt ((0 : _root_.Int)))))))) then ((_root_.AlienTypedPrelude.aFx61Lt ((_root_.AlienTypedPrelude.aFx61Sub (__xal_var_mx) (__xal_var_mn))) (__xal_var_lim))) else ((((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_mx) (__xal_var_lim))) && ((((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_mn) ((_root_.AlienTypedPrelude.aFx61Sub ((_root_.Int64.ofInt ((0 : _root_.Int)))) (__xal_var_lim))))) && ((_root_.AlienTypedPrelude.aFx61Lt ((_root_.AlienTypedPrelude.aFx61Sub (__xal_var_mx) (__xal_var_mn))) (__xal_var_lim))))))))

theorem dw_column_dw_zone_span_below_p_aval_bridge (__xal_var_mn : _root_.Int64) (__xal_var_mx : _root_.Int64) (__xal_var_lim : _root_.Int64) (__xal_hfx0 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_mn) (__xal_hfx1 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_mx) (__xal_hfx2 : _root_.AlienTypedPrelude.alienInFix61I64 __xal_var_lim) :
    _root_.DwZonePruneProofs.dw_column_dw_zone_span_below_p (_root_.AlienTypedPrelude.aOfI64 __xal_var_mn) (_root_.AlienTypedPrelude.aOfI64 __xal_var_mx) (_root_.AlienTypedPrelude.aOfI64 __xal_var_lim) = _root_.AlienTypedPrelude.aOfBool (dw_column_dw_zone_span_below_p __xal_var_mn __xal_var_mx __xal_var_lim) := by
  have __xal_he0 : (_root_.Int64.ofInt 0).toInt = 0 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl0 : _root_.AlienPrelude.AVal.int 0 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 0) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he0]
  have __xal_hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 0) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals try simp only [_root_.DwZonePruneProofs.dw_column_dw_zone_span_below_p, dw_column_dw_zone_span_below_p, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.alien_aBool_or_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_false, _root_.AlienTypedPrelude.aBool_true, _root_.AlienTypedPrelude.aOfBool_false, _root_.AlienTypedPrelude.aOfBool_true, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r]
  all_goals try simp only [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.DwZonePruneProofs.dw_column_dw_zone_span_below_p, dw_column_dw_zone_span_below_p, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.alien_aBool_or_ite, _root_.AlienTypedPrelude.aBool_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self]
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hfx0, __xal_hfx1, __xal_hfx2, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)

def dw_column_dw_zone_flt_inf_p (__xal_var_fl : _root_.Int64) : _root_.Bool :=
  (!(_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61And (__xal_var_fl) ((_root_.AlienTypedPrelude.aFx61Or (_root_.DwZonePruneProofs.AlienNative.dw_column_zm_flag_has_pos_inf) (_root_.DwZonePruneProofs.AlienNative.dw_column_zm_flag_has_neg_inf))))) ((_root_.Int64.ofInt ((0 : _root_.Int))))))

-- [unbridged: manual conditional AVal bridge required; reason: dw_column_dw_zone_flt_inf_p outside total auto-bridge fragment]

def dw_column_flt_zone_nonnull_p (__xal_var_fc : _root_.Int64) (__xal_var_nanc : _root_.Int64) (__xal_var_flags : _root_.Int64) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_fc) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) || ((((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_nanc) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) || ((_root_.DwZonePruneProofs.AlienNative.dw_column_dw_zone_flt_inf_p __xal_var_flags)))))

-- [unbridged: manual conditional AVal bridge required; reason: dw_column_flt_zone_nonnull_p outside total auto-bridge fragment]

def dw_column_flt_zone_lo_rank (__xal_var_fc : _root_.Int64) (__xal_var_flags : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((!(_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61And (__xal_var_flags) (_root_.DwZonePruneProofs.AlienNative.dw_column_zm_flag_has_neg_inf))) ((_root_.Int64.ofInt ((0 : _root_.Int))))))) then ((0 : _root_.Int)) else ((if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_fc) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) then ((1 : _root_.Int)) else ((if ((!(_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61And (__xal_var_flags) (_root_.DwZonePruneProofs.AlienNative.dw_column_zm_flag_has_pos_inf))) ((_root_.Int64.ofInt ((0 : _root_.Int))))))) then ((2 : _root_.Int)) else ((3 : _root_.Int)))))))))

-- [unbridged: manual conditional AVal bridge required; reason: dw_column_flt_zone_lo_rank outside total auto-bridge fragment]

def dw_column_flt_zone_hi_rank (__xal_var_fc : _root_.Int64) (__xal_var_nanc : _root_.Int64) (__xal_var_flags : _root_.Int64) : _root_.Int64 :=
  (_root_.Int64.ofInt ((if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_nanc) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) then ((3 : _root_.Int)) else ((if ((!(_root_.AlienTypedPrelude.aFx61Eq ((_root_.AlienTypedPrelude.aFx61And (__xal_var_flags) (_root_.DwZonePruneProofs.AlienNative.dw_column_zm_flag_has_pos_inf))) ((_root_.Int64.ofInt ((0 : _root_.Int))))))) then ((2 : _root_.Int)) else ((if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_fc) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) then ((1 : _root_.Int)) else ((0 : _root_.Int)))))))))

-- [unbridged: manual conditional AVal bridge required; reason: dw_column_flt_zone_hi_rank outside total auto-bridge fragment]

-- [alien-lean --typed] omitted DwZonePruneProofs.AlienNative.dw_column_flt_zone_keep_p: unsupported parameter or return type
-- [alien-lean --typed] omitted DwZonePruneProofs.AlienNative.dw_column_zone_int_lit_p: unsupported parameter or return type
-- [alien-lean --typed] omitted DwZonePruneProofs.AlienNative.dw_column_zone_str_same_kind_p: unsupported parameter or return type
-- [alien-lean --typed] omitted DwZonePruneProofs.AlienNative.dw_column_int_zone_may_match: unsupported parameter or return type
-- [alien-lean --typed] omitted DwZonePruneProofs.AlienNative.dw_column_int_zone_all_match_p: unsupported parameter or return type
def dw_schema_str_cmp_loop (fuel : _root_.Nat) (__xal_var_a : (_root_.Array _root_.UInt8)) (__xal_var_ao : _root_.Int64) (__xal_var_al : _root_.Int64) (__xal_var_b : (_root_.Array _root_.UInt8)) (__xal_var_bo : _root_.Int64) (__xal_var_bl : _root_.Int64) (__xal_var_i : _root_.Int64) (__xal_var_m : _root_.Int64) : _root_.Int64 :=
  match fuel with
  | 0 => (0 : _root_.Int64)
  | __xal_fuel + 1 =>
    (_root_.Int64.ofInt ((if ((_root_.AlienTypedPrelude.aFx61Ge (__xal_var_i) (__xal_var_m))) then ((if ((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_al) (__xal_var_bl))) then (((-1) : _root_.Int)) else ((if ((_root_.AlienTypedPrelude.aFx61Gt (__xal_var_al) (__xal_var_bl))) then ((1 : _root_.Int)) else ((0 : _root_.Int)))))) else (((fun (__xal_var_ba : _root_.UInt8) (__xal_var_bb : _root_.UInt8) => (if ((_root_.AlienTypedPrelude.aFx61Lt ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_ba).toNat)))) ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_bb).toNat)))))) then (((-1) : _root_.Int)) else ((if ((_root_.AlienTypedPrelude.aFx61Gt ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_ba).toNat)))) ((_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_bb).toNat)))))) then ((1 : _root_.Int)) else (((dw_schema_str_cmp_loop __xal_fuel __xal_var_a __xal_var_ao __xal_var_al __xal_var_b __xal_var_bo __xal_var_bl (_root_.AlienTypedPrelude.aFx61Add (__xal_var_i) ((_root_.Int64.ofInt ((1 : _root_.Int))))) __xal_var_m)).toInt))))) ((_root_.AlienTypedPrelude.aStrByteAtI (__xal_var_a) (((_root_.AlienTypedPrelude.aFx61Add (__xal_var_ao) (__xal_var_i))).toInt))) ((_root_.AlienTypedPrelude.aStrByteAtI (__xal_var_b) (((_root_.AlienTypedPrelude.aFx61Add (__xal_var_bo) (__xal_var_i))).toInt))))))))

def dw_column_find_non_ff_loop (fuel : _root_.Nat) (__xal_var_s : (_root_.Array _root_.UInt8)) (__xal_var_pos : _root_.Int64) : _root_.Int64 :=
  match fuel with
  | 0 => (0 : _root_.Int64)
  | __xal_fuel + 1 =>
    (_root_.Int64.ofInt ((if ((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_pos) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) then (((-1) : _root_.Int)) else ((if ((!(_root_.AlienTypedPrelude.aFx61Eq ((_root_.Int64.ofInt ((_root_.Int.ofNat ((_root_.AlienTypedPrelude.aStrByteAtI (__xal_var_s) ((__xal_var_pos).toInt))).toNat)))) ((_root_.Int64.ofInt ((255 : _root_.Int))))))) then ((__xal_var_pos).toInt) else (((dw_column_find_non_ff_loop __xal_fuel __xal_var_s (_root_.AlienTypedPrelude.aFx61Sub (__xal_var_pos) ((_root_.Int64.ofInt ((1 : _root_.Int))))))).toInt))))))

-- [unbridged: manual conditional AVal/fuel bridge required; fueled native def dw_schema_str_cmp_loop]
-- [unbridged: manual conditional AVal/fuel bridge required; fueled native def dw_column_find_non_ff_loop]

def dw_schema_dw_str_cmp_slice (fuel : _root_.Nat) (__xal_var_a : (_root_.Array _root_.UInt8)) (__xal_var_ao : _root_.Int64) (__xal_var_al : _root_.Int64) (__xal_var_b : (_root_.Array _root_.UInt8)) (__xal_var_bo : _root_.Int64) (__xal_var_bl : _root_.Int64) : _root_.Int64 :=
  (dw_schema_str_cmp_loop fuel __xal_var_a __xal_var_ao __xal_var_al __xal_var_b __xal_var_bo __xal_var_bl (_root_.Int64.ofInt ((0 : _root_.Int))) (if ((_root_.AlienTypedPrelude.aFx61Lt (__xal_var_al) (__xal_var_bl))) then (__xal_var_al) else (__xal_var_bl)))

-- [unbridged: manual conditional AVal bridge required; reason: dw_schema_dw_str_cmp_slice outside total auto-bridge fragment]

def dw_schema_dw_str_cmp (fuel : _root_.Nat) (__xal_var_a : (_root_.Array _root_.UInt8)) (__xal_var_b : (_root_.Array _root_.UInt8)) : _root_.Int64 :=
  (dw_schema_dw_str_cmp_slice fuel __xal_var_a (_root_.Int64.ofInt ((0 : _root_.Int))) (_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_a).size))) __xal_var_b (_root_.Int64.ofInt ((0 : _root_.Int))) (_root_.Int64.ofInt ((_root_.Int.ofNat (__xal_var_b).size))))

-- [unbridged: manual conditional AVal bridge required; reason: dw_schema_dw_str_cmp outside total auto-bridge fragment]

-- [alien-lean --typed] omitted DwZonePruneProofs.AlienNative.dw_column_truncate_str_max: unsupported body expression or callee
-- [alien-lean --typed] omitted DwZonePruneProofs.AlienNative.dw_column_str_zone_may_match: unsupported parameter or return type
end AlienNative

end DwZonePruneProofs
-- END EXTRACTED BOUND

namespace DwZonePruneProofs

open AlienPrelude AlienTypedPrelude
set_option linter.unusedSimpArgs false
set_option linter.unusedSectionVars false

-- BEGIN DEFINITIONS
/-- Runtime value of a literal, tag for tag as the compiler lays out `dw.schema/DwVal`. -/
def ofVal : DwSchemaDwval -> AVal
  | .dw_schema_dwvalnull => .vec [.err "__data_15:dw.schema/dwval:dw.schema/dwvalnull"]
  | .dw_schema_dwvali64 x => .vec [.err "__data_15:dw.schema/dwval:dw.schema/dwvali64", .int x]
  | .dw_schema_dwvali32 x => .vec [.err "__data_15:dw.schema/dwval:dw.schema/dwvali32", .int x]
  | .dw_schema_dwvalf64 x => .vec [.err "__data_15:dw.schema/dwval:dw.schema/dwvalf64", .float x.toBits]
  | .dw_schema_dwvalf32 x => .vec [.err "__data_15:dw.schema/dwval:dw.schema/dwvalf32", .float x.toBits]
  | .dw_schema_dwvalbool b => .vec [.err "__data_15:dw.schema/dwval:dw.schema/dwvalbool", aBool b]
  | .dw_schema_dwvaldec64 x s => .vec [.err "__data_15:dw.schema/dwval:dw.schema/dwvaldec64", .int x, .int s]
  | .dw_schema_dwvalstr s => .vec [.err "__data_15:dw.schema/dwval:dw.schema/dwvalstr", .str s]
  | .dw_schema_dwvalbytes s => .vec [.err "__data_15:dw.schema/dwval:dw.schema/dwvalbytes", .str s]

/-- Runtime value of a zone operator. -/
def ofOp : DwColumnDwzoneop -> AVal
  | .dw_column_zmeq => .vec [.err "__data_18:dw.column/dwzoneop:dw.column/zmeq"]
  | .dw_column_zmne => .vec [.err "__data_18:dw.column/dwzoneop:dw.column/zmne"]
  | .dw_column_zmlt => .vec [.err "__data_18:dw.column/dwzoneop:dw.column/zmlt"]
  | .dw_column_zmle => .vec [.err "__data_18:dw.column/dwzoneop:dw.column/zmle"]
  | .dw_column_zmgt => .vec [.err "__data_18:dw.column/dwzoneop:dw.column/zmgt"]
  | .dw_column_zmge => .vec [.err "__data_18:dw.column/dwzoneop:dw.column/zmge"]
  | .dw_column_zmbetween => .vec [.err "__data_18:dw.column/dwzoneop:dw.column/zmbetween"]
  | .dw_column_zmisnull => .vec [.err "__data_18:dw.column/dwzoneop:dw.column/zmisnull"]
  | .dw_column_zmisnotnull => .vec [.err "__data_18:dw.column/dwzoneop:dw.column/zmisnotnull"]

/-- True for the NULL literal. -/
def isNull : DwSchemaDwval -> Bool
  | .dw_schema_dwvalnull => true
  | _ => false

/-- Integer carried by an integer literal. -/
def litInt : DwSchemaDwval -> Option Int
  | .dw_schema_dwvali64 x => some x
  | .dw_schema_dwvali32 x => some x
  | _ => none

/-- Whether a comparison between two integers holds. -/
def intCmp (op : DwColumnDwzoneop) (x a : Int) : Prop :=
  match op with
  | .dw_column_zmeq => x = a
  | .dw_column_zmne => Not (x = a)
  | .dw_column_zmlt => x < a
  | .dw_column_zmle => x <= a
  | .dw_column_zmgt => a < x
  | .dw_column_zmge => a <= x
  | _ => False

/-- Whether an integer row (none = NULL) satisfies the predicate. A NULL row or literal never satisfies a comparison.
    `other` decides rows against a literal that is not an integer: nothing is assumed about it. -/
def intRowMatches (other : Int -> Prop) (op : DwColumnDwzoneop) (v1 v2 : DwSchemaDwval) : Option Int -> Prop
  | none => op = .dw_column_zmisnull
  | some x =>
    match op with
    | .dw_column_zmisnull => False
    | .dw_column_zmisnotnull => True
    | .dw_column_zmbetween =>
      isNull v1 = false /\ isNull v2 = false /\
        match litInt v1, litInt v2 with
        | some a, some b => a <= x /\ x <= b
        | _, _ => other x
    | o => isNull v1 = false /\ match litInt v1 with | some a => intCmp o x a | none => other x

/-- What an integer zone promises about its rows: the counts are zero only when nothing is counted, and every value
    lies in the bounds. -/
def IntZoneCovers (rows : List (Option Int)) (mn mx nn nc : Int) : Prop :=
  (forall x, Membership.mem rows (some x) -> 0 < nn /\ mn <= x /\ x <= mx) /\ (Membership.mem rows none -> 0 < nc)

/-- Bytes carried by a STR or BYTES literal, empty for any other kind. -/
def strOf : DwSchemaDwval -> List UInt8
  | .dw_schema_dwvalstr s => s
  | .dw_schema_dwvalbytes s => s
  | _ => []

/-- True for STR and BYTES literals. -/
def isStr : DwSchemaDwval -> Bool
  | .dw_schema_dwvalstr _ => true
  | .dw_schema_dwvalbytes _ => true
  | _ => false

/-- True when both literals are STR or both are BYTES. -/
def sameStrKind : DwSchemaDwval -> DwSchemaDwval -> Bool
  | .dw_schema_dwvalstr _, .dw_schema_dwvalstr _ => true
  | .dw_schema_dwvalbytes _, .dw_schema_dwvalbytes _ => true
  | _, _ => false

/-- Whether a comparison between two byte strings holds, in the byte order of `List UInt8`. -/
def strCmp (op : DwColumnDwzoneop) (x a : List UInt8) : Prop :=
  match op with
  | .dw_column_zmeq => x = a
  | .dw_column_zmne => Not (x = a)
  | .dw_column_zmlt => x < a
  | .dw_column_zmle => x <= a
  | .dw_column_zmgt => a < x
  | .dw_column_zmge => a <= x
  | _ => False

/-- Whether a string row (none = NULL) satisfies the predicate. `other` decides rows against a literal of another
    kind, or against BETWEEN bounds of mixed kinds: nothing is assumed about it. -/
def strRowMatches (other : List UInt8 -> Prop) (op : DwColumnDwzoneop) (v1 v2 : DwSchemaDwval) :
    Option (List UInt8) -> Prop
  | none => op = .dw_column_zmisnull
  | some x =>
    match op with
    | .dw_column_zmisnull => False
    | .dw_column_zmisnotnull => True
    | .dw_column_zmbetween =>
      isNull v1 = false /\ isNull v2 = false /\
        (if sameStrKind v1 v2 = true then strOf v1 <= x /\ x <= strOf v2 else other x)
    | o => isNull v1 = false /\ (if isStr v1 = true then strCmp o x (strOf v1) else other x)

/-- What a string zone promises about its rows. Its bounds may be truncated, so they need not be attained, and `hm`
    false means there is no upper bound. -/
def StrZoneCovers (rows : List (Option (List UInt8))) (mn mx : List UInt8) (hm : Bool) (nn nc : Int) : Prop :=
  (forall x, Membership.mem rows (some x) -> 0 < nn /\ mn <= x /\ (hm = true -> x <= mx)) /\
      (Membership.mem rows none -> 0 < nc)

/-- A total preorder on the values of a float column: what `dw.schema/dw-f64-cmp-total` is meant to be. `rank`
    places a value among -Inf (0), finite (1), +Inf (2) and NaN (3), and `special` is the value of ranks 0, 2 and 3.
    alien-lean does not model doubles, so that production satisfies this is an assumption here, tested by the
    boundary suite. -/
structure FltOrder (V : Type) where
  cmp : V -> V -> Int
  rank : V -> Int
  special : Int -> V
  cmp_range : forall a b, -1 <= cmp a b /\ cmp a b <= 1
  cmp_anti : forall a b, cmp b a = - cmp a b
  cmp_trans : forall a b c, cmp a b <= 0 -> cmp b c <= 0 -> cmp a c <= 0
  rank_range : forall a, 0 <= rank a /\ rank a <= 3
  rank_lt : forall a b, rank a < rank b -> cmp a b < 0
  rank_eq : forall a b, rank a = rank b -> Not (rank a = 1) -> cmp a b = 0
  special_rank : forall r, r = 0 \/ r = 2 \/ r = 3 -> rank (special r) = r

/-- One such order, on eight values: 0 is -Inf, 1 to 5 are finite, 6 is +Inf and 7 is NaN. It shows that the
    assumption can be met. -/
def sampleOrder : FltOrder (Fin 8) where
  cmp a b := if a < b then -1 else if b < a then 1 else 0
  rank a := if a = 0 then 0 else if a = 6 then 2 else if a = 7 then 3 else 1
  special r := if r = 0 then 0 else if r = 2 then 6 else 7
  cmp_range := by decide
  cmp_anti := by decide
  cmp_trans := by decide
  rank_range := by decide
  rank_lt := by decide
  rank_eq := by decide
  special_rank := by intro r h; rcases h with h | h | h <;> subst h <;> decide

/-- Value of a zone rank, with `fin` for the finite one (`flt-zone-rank-val`). -/
def rankVal {V : Type} (o : FltOrder V) (r : Int) (fin : V) : V := if r = 1 then fin else o.special r

/-- Whether a float row (none = NULL) satisfies the predicate against the float literals a and b. -/
def fltRowMatches {V : Type} (o : FltOrder V) (op : DwColumnDwzoneop) (a b : V) : Option V -> Prop
  | none => op = .dw_column_zmisnull
  | some x =>
    match op with
    | .dw_column_zmeq => o.cmp x a = 0
    | .dw_column_zmne => Not (o.cmp x a = 0)
    | .dw_column_zmlt => o.cmp x a < 0
    | .dw_column_zmle => o.cmp x a <= 0
    | .dw_column_zmgt => 0 < o.cmp x a
    | .dw_column_zmge => 0 <= o.cmp x a
    | .dw_column_zmbetween => 0 <= o.cmp x a /\ o.cmp x b <= 0
    | .dw_column_zmisnull => False
    | .dw_column_zmisnotnull => True

/-- What a float zone promises about its non-NULL rows: infinities set their flag bits (32 and 16), NaNs are counted
    apart, and the finite values are counted and lie in the finite bounds. -/
def FltZoneCovers {V : Type} (o : FltOrder V) (rows : List (Option V)) (mn mx : V) (fc nanc : Int) (flags : Nat) :
    Prop :=
  (0 < fc -> o.rank mn = 1 /\ o.rank mx = 1) /\
  forall x, Membership.mem rows (some x) ->
    (o.rank x = 0 -> Not (flags &&& 32 = 0)) /\
    (o.rank x = 1 -> 0 < fc /\ o.cmp mn x <= 0 /\ o.cmp x mx <= 0) /\
    (o.rank x = 2 -> Not (flags &&& 16 = 0)) /\
    (o.rank x = 3 -> 0 < nanc)

-- BEGIN SUPPORT
/-- A tag test on a tagged value compares the tags. -/
private theorem dataTag_vec [AValModel] {t u : String} {r : List AVal} (h : aIsDataTagStr t = true) :
    aIsDataTag u (.vec (.err t :: r)) = decide (t = u) := by simp only [aIsDataTag, h, ite_true]

/-- A constructor pattern on a tagged value compares the field count and the tag. -/
private theorem arm_vec [AValModel] {t u : String} {r : List AVal} {n : Int} {w : AVal} (h : aIsDataTagStr t = true) :
    aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP (.vec (.err t :: r)))))
      (some (decide (aVecLen (.vec (.err t :: r)) = AVal.int n)))) (aPatDataTag (.vec (.err t :: r)) u)) w) =
    (decide ((r.length : Int) + 1 = n) && decide (t = u)) := by
  have e : aVecLen (.vec (.err t :: r)) = AVal.int ((r.length : Int) + 1) := by simp [aVecLen]
  rw [e]
  have d : aPatDataTag (.vec (.err t :: r)) u = some (decide (t = u)) := by simp only [aPatDataTag, h, ite_true]
  rw [d]
  by_cases hn : (r.length : Int) + 1 = n <;> by_cases ht : t = u <;> simp [hn, ht]

/-- The same for a tag without fields. -/
private theorem arm_nil [AValModel] {t u : String} {w : AVal} (h : aIsDataTagStr t = true) :
    aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP (.vec [.err t]))))
      (some (decide (aVecLen (.vec [.err t]) = AVal.int 1)))) (aPatDataTag (.vec [.err t]) u)) w) =
    decide (t = u) := by
  rw [arm_vec h]; simp

private theorem tv_null : aIsDataTagStr "__data_15:dw.schema/dwval:dw.schema/dwvalnull" = true := by decide
private theorem tv_i64 : aIsDataTagStr "__data_15:dw.schema/dwval:dw.schema/dwvali64" = true := by decide
private theorem tv_i32 : aIsDataTagStr "__data_15:dw.schema/dwval:dw.schema/dwvali32" = true := by decide
private theorem tv_f64 : aIsDataTagStr "__data_15:dw.schema/dwval:dw.schema/dwvalf64" = true := by decide
private theorem tv_f32 : aIsDataTagStr "__data_15:dw.schema/dwval:dw.schema/dwvalf32" = true := by decide
private theorem tv_bool : aIsDataTagStr "__data_15:dw.schema/dwval:dw.schema/dwvalbool" = true := by decide
private theorem tv_dec64 : aIsDataTagStr "__data_15:dw.schema/dwval:dw.schema/dwvaldec64" = true := by decide
private theorem tv_str : aIsDataTagStr "__data_15:dw.schema/dwval:dw.schema/dwvalstr" = true := by decide
private theorem tv_bytes : aIsDataTagStr "__data_15:dw.schema/dwval:dw.schema/dwvalbytes" = true := by decide
private theorem to_eq : aIsDataTagStr "__data_18:dw.column/dwzoneop:dw.column/zmeq" = true := by decide
private theorem to_ne : aIsDataTagStr "__data_18:dw.column/dwzoneop:dw.column/zmne" = true := by decide
private theorem to_lt : aIsDataTagStr "__data_18:dw.column/dwzoneop:dw.column/zmlt" = true := by decide
private theorem to_le : aIsDataTagStr "__data_18:dw.column/dwzoneop:dw.column/zmle" = true := by decide
private theorem to_gt : aIsDataTagStr "__data_18:dw.column/dwzoneop:dw.column/zmgt" = true := by decide
private theorem to_ge : aIsDataTagStr "__data_18:dw.column/dwzoneop:dw.column/zmge" = true := by decide
private theorem to_between : aIsDataTagStr "__data_18:dw.column/dwzoneop:dw.column/zmbetween" = true := by decide
private theorem to_isnull : aIsDataTagStr "__data_18:dw.column/dwzoneop:dw.column/zmisnull" = true := by decide
private theorem to_isnotnull : aIsDataTagStr "__data_18:dw.column/dwzoneop:dw.column/zmisnotnull" = true := by decide

/-- Runtime tag of a literal, its field count plus one, and the tag of an operator. -/
private def valTag : DwSchemaDwval -> String
  | .dw_schema_dwvalnull => "__data_15:dw.schema/dwval:dw.schema/dwvalnull"
  | .dw_schema_dwvali64 _ => "__data_15:dw.schema/dwval:dw.schema/dwvali64"
  | .dw_schema_dwvali32 _ => "__data_15:dw.schema/dwval:dw.schema/dwvali32"
  | .dw_schema_dwvalf64 _ => "__data_15:dw.schema/dwval:dw.schema/dwvalf64"
  | .dw_schema_dwvalf32 _ => "__data_15:dw.schema/dwval:dw.schema/dwvalf32"
  | .dw_schema_dwvalbool _ => "__data_15:dw.schema/dwval:dw.schema/dwvalbool"
  | .dw_schema_dwvaldec64 _ _ => "__data_15:dw.schema/dwval:dw.schema/dwvaldec64"
  | .dw_schema_dwvalstr _ => "__data_15:dw.schema/dwval:dw.schema/dwvalstr"
  | .dw_schema_dwvalbytes _ => "__data_15:dw.schema/dwval:dw.schema/dwvalbytes"
private def valLen : DwSchemaDwval -> Int
  | .dw_schema_dwvalnull => 1
  | .dw_schema_dwvaldec64 _ _ => 3
  | _ => 2
private def opTag : DwColumnDwzoneop -> String
  | .dw_column_zmeq => "__data_18:dw.column/dwzoneop:dw.column/zmeq"
  | .dw_column_zmne => "__data_18:dw.column/dwzoneop:dw.column/zmne"
  | .dw_column_zmlt => "__data_18:dw.column/dwzoneop:dw.column/zmlt"
  | .dw_column_zmle => "__data_18:dw.column/dwzoneop:dw.column/zmle"
  | .dw_column_zmgt => "__data_18:dw.column/dwzoneop:dw.column/zmgt"
  | .dw_column_zmge => "__data_18:dw.column/dwzoneop:dw.column/zmge"
  | .dw_column_zmbetween => "__data_18:dw.column/dwzoneop:dw.column/zmbetween"
  | .dw_column_zmisnull => "__data_18:dw.column/dwzoneop:dw.column/zmisnull"
  | .dw_column_zmisnotnull => "__data_18:dw.column/dwzoneop:dw.column/zmisnotnull"

/-- A literal passes the extracted `DwVal` parameter guard. -/
private theorem val_ty [AValModel] (v : DwSchemaDwval) :
    (aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalnull" (ofVal v) ||
      aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvali64" (ofVal v) ||
      aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvali32" (ofVal v) ||
      aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalf64" (ofVal v) ||
      aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalf32" (ofVal v) ||
      aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalbool" (ofVal v) ||
      aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvaldec64" (ofVal v) ||
      aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalstr" (ofVal v) ||
      aIsDataTag "__data_15:dw.schema/dwval:dw.schema/dwvalbytes" (ofVal v)) = true := by
  cases v <;> simp only [ofVal, dataTag_vec tv_null, arm_vec tv_null, dataTag_vec tv_i64, arm_vec tv_i64,
      dataTag_vec tv_i32, arm_vec tv_i32,
    dataTag_vec tv_f64, arm_vec tv_f64, dataTag_vec tv_f32, arm_vec tv_f32, dataTag_vec tv_bool, arm_vec tv_bool,
    dataTag_vec tv_dec64, arm_vec tv_dec64, dataTag_vec tv_str, arm_vec tv_str, dataTag_vec tv_bytes, arm_vec
    tv_bytes,
    aIsErr, aGuardTy, String.reduceEq, decide_true, decide_false, Bool.or_true, Bool.or_false,
    Bool.true_or, Bool.false_or, List.length_cons, List.length_nil, Bool.and_true, Bool.and_false, Bool.true_and,
    Bool.false_and, Bool.false_eq_true, ite_true, ite_false, Int.reduceAdd, Int.reduceEq, Nat.zero_add,
    Nat.reduceAdd, Int.zero_add, Int.natCast_zero, Int.natCast_one, Int.cast_ofNat_Int, Int.natCast_add]

/-- An operator passes the extracted `DwZoneOp` parameter guard. -/
private theorem op_ty [AValModel] (o : DwColumnDwzoneop) :
    (aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmeq" (ofOp o) ||
      aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmne" (ofOp o) ||
      aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmlt" (ofOp o) ||
      aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmle" (ofOp o) ||
      aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmgt" (ofOp o) ||
      aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmge" (ofOp o) ||
      aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmbetween" (ofOp o) ||
      aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmisnull" (ofOp o) ||
      aIsDataTag "__data_18:dw.column/dwzoneop:dw.column/zmisnotnull" (ofOp o)) = true := by
  cases o <;> simp only [ofOp, dataTag_vec to_eq, arm_vec to_eq, dataTag_vec to_ne, arm_vec to_ne,
      dataTag_vec to_lt, arm_vec to_lt,
    dataTag_vec to_le, arm_vec to_le, dataTag_vec to_gt, arm_vec to_gt, dataTag_vec to_ge, arm_vec to_ge,
    dataTag_vec to_between, arm_vec to_between, dataTag_vec to_isnull, arm_vec to_isnull, dataTag_vec to_isnotnull,
    arm_vec to_isnotnull,
    aIsErr, aGuardTy, String.reduceEq, decide_true, decide_false, Bool.or_true, Bool.or_false,
    Bool.true_or, Bool.false_or, List.length_cons, List.length_nil, Bool.and_true, Bool.and_false, Bool.true_and,
    Bool.false_and, Bool.false_eq_true, ite_true, ite_false, Int.reduceAdd, Int.reduceEq, Nat.zero_add,
    Nat.reduceAdd, Int.zero_add, Int.natCast_zero, Int.natCast_one, Int.cast_ofNat_Int, Int.natCast_add]

/-- Tagged values are not runtime errors. -/
private theorem val_ne_err (v : DwSchemaDwval) : aIsErr (ofVal v) = false := by cases v <;> rfl
private theorem op_ne_err (o : DwColumnDwzoneop) : aIsErr (ofOp o) = false := by cases o <;> rfl

/-- What an extracted constructor pattern decides on a literal and on an operator. -/
private theorem val_arm [AValModel] (v : DwSchemaDwval) (u : String) (n : Int) (w : AVal) :
    aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP (ofVal v))))
      (some (decide (aVecLen (ofVal v) = AVal.int n)))) (aPatDataTag (ofVal v) u)) w) =
    (decide (valLen v = n) && decide (valTag v = u)) := by
  cases v
  . exact arm_vec tv_null
  . exact arm_vec tv_i64
  . exact arm_vec tv_i32
  . exact arm_vec tv_f64
  . exact arm_vec tv_f32
  . exact arm_vec tv_bool
  . exact arm_vec tv_dec64
  . exact arm_vec tv_str
  . exact arm_vec tv_bytes
private theorem op_arm [AValModel] (o : DwColumnDwzoneop) (u : String) (w : AVal) :
    aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP (ofOp o))))
      (some (decide (aVecLen (ofOp o) = AVal.int 1)))) (aPatDataTag (ofOp o) u)) w) =
    decide (opTag o = u) := by
  cases o
  . exact arm_nil to_eq
  . exact arm_nil to_ne
  . exact arm_nil to_lt
  . exact arm_nil to_le
  . exact arm_nil to_gt
  . exact arm_nil to_ge
  . exact arm_nil to_between
  . exact arm_nil to_isnull
  . exact arm_nil to_isnotnull

variable [AValModel]

private theorem null_spec (v : DwSchemaDwval) : dw_schema_dw_val_null_p (ofVal v) = aBool (isNull v) := by
  unfold dw_schema_dw_val_null_p
  simp only [val_ty v]
  simp only [val_ne_err, val_arm]
  cases v <;> simp only [valTag, valLen, isNull,
    aIsErr, aGuardTy, String.reduceEq, decide_true, decide_false, Bool.or_true, Bool.or_false,
    Bool.true_or, Bool.false_or, List.length_cons, List.length_nil, Bool.and_true, Bool.and_false, Bool.true_and,
    Bool.false_and, Bool.false_eq_true, ite_true, ite_false, Int.reduceAdd, Int.reduceEq, Nat.zero_add,
    Nat.reduceAdd, Int.zero_add, Int.natCast_zero, Int.natCast_one, Int.cast_ofNat_Int, Int.natCast_add] <;> rfl

private theorem int_lit_spec (v : DwSchemaDwval) : dw_column_zone_int_lit_p (ofVal v) = aBool (litInt v).isSome := by
  unfold dw_column_zone_int_lit_p
  simp only [val_ty v]
  simp only [val_ne_err, val_arm]
  cases v <;> simp only [valTag, valLen, litInt,
    aIsErr, aGuardTy, String.reduceEq, decide_true, decide_false, Bool.or_true, Bool.or_false,
    Bool.true_or, Bool.false_or, List.length_cons, List.length_nil, Bool.and_true, Bool.and_false, Bool.true_and,
    Bool.false_and, Bool.false_eq_true, ite_true, ite_false, Int.reduceAdd, Int.reduceEq, Nat.zero_add,
    Nat.reduceAdd, Int.zero_add, Int.natCast_zero, Int.natCast_one, Int.cast_ofNat_Int, Int.natCast_add] <;> rfl
/-- The integer the extracted literal match reads. -/
private theorem int_key (v : DwSchemaDwval) :
    (if (decide (valLen v = 2) && decide (valTag v = "__data_15:dw.schema/dwval:dw.schema/dwvali64")) = true then
      aVecRef (ofVal v) (AVal.int 1)
    else if (decide (valLen v = 2) && decide (valTag v = "__data_15:dw.schema/dwval:dw.schema/dwvali32")) = true then
      aVecRef (ofVal v) (AVal.int 1) else AVal.int 0) = AVal.int ((litInt v).getD 0) := by
  cases v <;> simp only [valTag, valLen, litInt,
    aIsErr, aGuardTy, String.reduceEq, decide_true, decide_false, Bool.or_true, Bool.or_false,
    Bool.true_or, Bool.false_or, List.length_cons, List.length_nil, Bool.and_true, Bool.and_false, Bool.true_and,
    Bool.false_and, Bool.false_eq_true, ite_true, ite_false, Int.reduceAdd, Int.reduceEq, Nat.zero_add,
    Nat.reduceAdd, Int.zero_add, Int.natCast_zero, Int.natCast_one, Int.cast_ofNat_Int, Int.natCast_add] <;> rfl

/-- The integer the extracted code reads from its first literal, nil for any other kind. -/
private theorem int_opt (v : DwSchemaDwval) :
    (if (decide (valLen v = 2) && decide (valTag v = "__data_15:dw.schema/dwval:dw.schema/dwvali64")) = true then
      aVecRef (ofVal v) (AVal.int 1)
    else if (decide (valLen v = 2) && decide (valTag v = "__data_15:dw.schema/dwval:dw.schema/dwvali32")) = true then
      aVecRef (ofVal v) (AVal.int 1) else AVal.nil) = (match litInt v with | some a => .int a | none => .nil) := by
  cases v <;> simp only [valTag, valLen, litInt,
    aIsErr, aGuardTy, String.reduceEq, decide_true, decide_false, Bool.or_true, Bool.or_false,
    Bool.true_or, Bool.false_or, List.length_cons, List.length_nil, Bool.and_true, Bool.and_false, Bool.true_and,
    Bool.false_and, Bool.false_eq_true, ite_true, ite_false, Int.reduceAdd, Int.reduceEq, Nat.zero_add,
    Nat.reduceAdd, Int.zero_add, Int.natCast_zero, Int.natCast_one, Int.cast_ofNat_Int, Int.natCast_add] <;> rfl

private theorem truth_and (a b : Bool) : (if a = true then aBool b else AVal.nil) = aBool (a && b) := by
  cases a <;> rfl

private theorem int_zone_eval {mn mx nn nc : Int} (h1 : alienInFix61 mn) (h2 : alienInFix61 mx) (h3 : alienInFix61 nn)
    (h4 : alienInFix61 nc) (op : DwColumnDwzoneop) (v1 v2 : DwSchemaDwval) :
    dw_column_int_zone_may_match (.int mn) (.int mx) (.int nn) (.int nc) (ofOp op) (ofVal v1) (ofVal v2) =
    aBool (match op with
      | .dw_column_zmisnull => decide (nc > 0)
      | .dw_column_zmisnotnull => decide (nn > 0)
      | .dw_column_zmbetween => !decide (nn = 0) && !isNull v1 && !isNull v2 &&
          (match litInt v1, litInt v2 with
            | some a, some b => decide (a <= b) && decide (mn <= b) && decide (mx >= a) | _, _ => true)
      | o => !decide (nn = 0) && !isNull v1 && (match litInt v1 with
          | some a => (match o with
            | .dw_column_zmeq => decide (mn <= a) && decide (a <= mx)
            | .dw_column_zmne => !(decide (mn = a) && decide (mx = a))
            | .dw_column_zmlt => decide (mn < a)
            | .dw_column_zmle => decide (mn <= a)
            | .dw_column_zmgt => decide (mx > a)
            | _ => decide (mx >= a))
          | none => true)) := by
  unfold dw_column_int_zone_may_match
  simp only [val_ty v1, val_ty v2, op_ty op, null_spec, int_lit_spec, alien_in61_of_bounds h1,
    alien_in61_of_bounds h2, alien_in61_of_bounds h3, alien_in61_of_bounds h4, aGuard, aGuardTy, ite_true]
  have b0 : alienInFix61 (0 : Int) := by unfold alienInFix61 aFxHalf; omega
  have e1 : aFxGt (.int nc) (.int 0) = aBool (decide (nc > 0)) := by
    simp only [aFxGt, alien_isFix_of_bounds h4, alien_isFix_of_bounds b0, Bool.and_self, ite_true]
  have e2 : aFxGt (.int nn) (.int 0) = aBool (decide (nn > 0)) := by
    simp only [aFxGt, alien_isFix_of_bounds h3, alien_isFix_of_bounds b0, Bool.and_self, ite_true]
  have e3 : aFxEq (.int nn) (.int 0) = aBool (decide (nn = 0)) := by
    simp only [aFxEq, alien_isFix_of_bounds h3, alien_isFix_of_bounds b0, Bool.and_self, ite_true]
  have tt : aTruth aTrue = true := rfl
  have tn : aTruth AVal.nil = false := rfl
  have nt : forall b, aNot (aBool b) = aBool (!b) := fun b => by simp only [aNot, aTruth_aBool]
  simp only [e1, e2, e3, aTruth_aBool, nt]
  have n0 : aNot AVal.nil = aTrue := rfl
  have n1 : aNot aTrue = AVal.nil := rfl
  have u0 : aNull AVal.nil = aTrue := rfl
  have u1 : forall a, aNull (AVal.int a) = AVal.nil := fun _ => rfl
  simp only [op_ne_err, op_arm, val_ne_err, val_arm, int_key, int_opt, e1, e2, e3, aTruth_aBool, nt]
  cases op <;> simp only [opTag, tt, tn, nt, n0, n1, aTruth_aBool,
    aIsErr, aGuardTy, String.reduceEq, decide_true, decide_false, Bool.or_true, Bool.or_false,
    Bool.true_or, Bool.false_or, List.length_cons, List.length_nil, Bool.and_true, Bool.and_false, Bool.true_and,
    Bool.false_and, Bool.false_eq_true, ite_true, ite_false, Int.reduceAdd, Int.reduceEq, Nat.zero_add,
    Nat.reduceAdd, Int.zero_add, Int.natCast_zero, Int.natCast_one, Int.cast_ofNat_Int, Int.natCast_add] <;>
    cases decide (nn = 0) <;> cases v1 <;>
    simp only [litInt, isNull, Option.isSome_some, Option.isSome_none, Option.getD_some, aLe, aLt, aGt, aGe, aNumEq,
      aTruth_aBool, truth_and, nt, tt, tn, Bool.false_eq_true, ite_true, ite_false, Bool.not_true, Bool.not_false,
      Bool.true_and, Bool.false_and, Bool.and_true, Bool.and_false, Bool.and_assoc, n0, n1, u0, u1] <;> (try rfl)
  all_goals
    cases v2 <;>
    simp only [litInt, isNull, Option.isSome_some, Option.isSome_none, Option.getD_some, aLe, aGe, aTruth_aBool,
      truth_and, nt, tt, tn, Bool.false_eq_true, ite_true, ite_false, Bool.not_true, Bool.not_false, Bool.true_and,
      Bool.and_true, Bool.and_assoc, n0, n1] <;> (try rfl)

/-- Reading a verdict of the extracted code as a Boolean. -/
private theorem fix_zero : alienInFix61 (0 : Int) := by unfold alienInFix61 aFxHalf; omega

/-- Three-way comparison of byte strings: first differing byte, then length. -/
private def byteCmp : List UInt8 -> List UInt8 -> Int
  | [], [] => 0
  | [], _ :: _ => -1
  | _ :: _, [] => 1
  | x :: xs, y :: ys => if x < y then -1 else if y < x then 1 else byteCmp xs ys

private theorem byteCmp_lt (a b : List UInt8) : byteCmp a b < 0 <-> a < b := by
  induction a generalizing b with
  | nil => cases b <;> simp [byteCmp]
  | cons x xs ih =>
    cases b with
    | nil => simp [byteCmp]
    | cons y ys =>
      simp only [byteCmp, List.cons_lt_cons_iff]
      by_cases h : x < y
      . simp [h]
      . by_cases k : y < x
        . have : Not (x = y) := fun e => by subst e; exact h k
          simp [h, k, this]
        . have e : x = y := UInt8.le_antisymm (UInt8.not_lt.mp k) (UInt8.not_lt.mp h)
          simp [h, k, ih, e]

private theorem byteCmp_neg (a b : List UInt8) : byteCmp b a = - byteCmp a b := by
  induction a generalizing b with
  | nil => cases b <;> simp [byteCmp]
  | cons x xs ih =>
    cases b with
    | nil => simp [byteCmp]
    | cons y ys =>
      simp only [byteCmp]
      by_cases h : x < y
      . have : Not (y < x) := fun k => UInt8.lt_irrefl _ (UInt8.lt_trans h k)
        simp [h, this]
      . by_cases k : y < x <;> simp [h, k, ih]

private theorem byteCmp_gt (a b : List UInt8) : 0 < byteCmp a b <-> b < a := by
  rw [<- byteCmp_lt b a, byteCmp_neg a b]; omega

private theorem byteCmp_le (a b : List UInt8) : byteCmp a b <= 0 <-> a <= b := by
  rw [<- List.not_lt, <- byteCmp_gt a b]; omega

private theorem byteCmp_ge (a b : List UInt8) : 0 <= byteCmp a b <-> b <= a := by
  rw [<- List.not_lt, <- byteCmp_lt a b]; omega

private theorem take_le (s : List UInt8) (n : Nat) : byteCmp (s.take n) s <= 0 := by
  induction s generalizing n with
  | nil => simp [byteCmp]
  | cons x xs ih =>
    cases n with
    | zero => simp [byteCmp]
    | succ n => simp only [List.take_succ_cons, byteCmp, UInt8.lt_irrefl, ite_false]; exact ih n

/-- Raising the byte after a shared prefix raises the string. -/
private theorem bump_lt (p r : List UInt8) (x y : UInt8) (h : x < y) : byteCmp (p ++ x :: r) (p ++ [y]) < 0 := by
  induction p with
  | nil => simp [byteCmp, h]
  | cons z zs ih => simp only [List.cons_append, byteCmp, UInt8.lt_irrefl, ite_false]; exact ih

private theorem byteCmp_range (a b : List UInt8) : -1 <= byteCmp a b /\ byteCmp a b <= 1 := by
  induction a generalizing b with
  | nil => cases b <;> simp [byteCmp]
  | cons x xs ih =>
    cases b with
    | nil => simp [byteCmp]
    | cons y ys => simp only [byteCmp]; repeat' split <;> try omega
                   exact ih ys

private theorem fix_nat {n : Nat} (h : n < 1152921504606846976) : alienInFix61 (n : Int) := by
  unfold alienInFix61 aFxHalf; omega

private theorem fxLt_int {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b) :
    aFxLt (.int a) (.int b) = aBool (decide (a < b)) := by
  simp only [aFxLt, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb, Bool.and_self, ite_true]
private theorem fxGt_int {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b) :
    aFxGt (.int a) (.int b) = aBool (decide (a > b)) := by
  simp only [aFxGt, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb, Bool.and_self, ite_true]
private theorem fxLe_int {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b) :
    aFxLe (.int a) (.int b) = aBool (decide (a <= b)) := by
  simp only [aFxLe, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb, Bool.and_self, ite_true]
private theorem fxGe_int {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b) :
    aFxGe (.int a) (.int b) = aBool (decide (a >= b)) := by
  simp only [aFxGe, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb, Bool.and_self, ite_true]
private theorem fxEq_int {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b) :
    aFxEq (.int a) (.int b) = aBool (decide (a = b)) := by
  simp only [aFxEq, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb, Bool.and_self, ite_true]
private theorem fxAdd_int {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b) (hs : alienInFix61 (a + b)) :
    aFxAdd (.int a) (.int b) = .int (a + b) := by
  simp only [aFxAdd, aFxAddInt, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb, Bool.and_self, ite_true,
    alien_fxWrap_of_bounds ha, alien_fxWrap_of_bounds hb, alien_fxWrap_of_bounds hs]

private theorem charAt (s : List UInt8) (i : Nat) (h : i < s.length) (hs : s.length < 1152921504606846976) :
    aCharCodeAt (.str s) (.int (i : Int)) = .int (s[i].toNat : Int) := by
  have k := aCharCodeAt_aOfStr s.toArray i (fix_nat (by omega)) (by simpa using h)
  simpa [aOfStr, aOfU8, aStrByteAt, h] using k

private theorem cmp_loop (a b : List UInt8) (ha : a.length < 1152921504606846976)
    (hb : b.length < 1152921504606846976) (m : Nat) (hm : m = min a.length b.length) (fuel : Nat) :
    forall i : Nat, i <= m -> m - i < fuel ->
      dw_schema_str_cmp_loop fuel (.str a) (.int 0) (.int (a.length : Int)) (.str b) (.int 0)
        (.int (b.length : Int)) (.int (i : Int)) (.int (m : Int)) = .int (byteCmp (a.drop i) (b.drop i)) := by
  induction fuel with
  | zero => intro i _ h; omega
  | succ fuel ih =>
    intro i hi hf
    have fa := fix_nat ha
    have fb := fix_nat hb
    have fi : alienInFix61 (i : Int) := fix_nat (by omega)
    have fm : alienInFix61 (m : Int) := fix_nat (by omega)
    have f1 : alienInFix61 (1 : Int) := by unfold alienInFix61 aFxHalf; omega
    have ez : (0 : Int) + (i : Int) = i := by omega
    unfold dw_schema_str_cmp_loop
    simp only [aGuardTy, aIsStr, aGuard, ite_true, alien_in61_of_bounds fix_zero, alien_in61_of_bounds fa,
      alien_in61_of_bounds fb, alien_in61_of_bounds fi, alien_in61_of_bounds fm, fxGe_int fi fm, fxLt_int fa fb,
      fxGt_int fa fb, aTruth_aBool, fxAdd_int fix_zero fi (by rw [ez]; exact fi), ez]
    by_cases hend : m <= i
    . have hge : ((i : Int) >= (m : Int)) := by omega
      simp only [hge, decide_true, ite_true]
      have key : byteCmp (a.drop i) (b.drop i) =
          if (a.length : Int) < (b.length : Int) then -1 else if (a.length : Int) > (b.length : Int) then 1 else 0
              := by
        by_cases h : a.length <= i
        . rw [List.drop_eq_nil_of_le h]
          by_cases k : b.length <= i
          . rw [List.drop_eq_nil_of_le k, ite_eq_right (by omega), ite_eq_right (by omega)]; rfl
          . rw [List.drop_eq_getElem_cons (by omega), ite_eq_left (by omega)]; rfl
        . have k : b.length <= i := by omega
          rw [List.drop_eq_nil_of_le k, List.drop_eq_getElem_cons (by omega), ite_eq_right (by omega),
              ite_eq_left (by omega)]
          rfl
      rw [key]
      simp only [decide_eq_true_eq]
      repeat' split
      all_goals first | rfl | omega
    . have hge : Not ((i : Int) >= (m : Int)) := by omega
      have la : i < a.length := by omega
      have lb : i < b.length := by omega
      simp only [hge, decide_false, Bool.false_eq_true, ite_false, charAt a i la ha, charAt b i lb hb]
      have fs : alienInFix61 ((i : Int) + 1) := by unfold alienInFix61 aFxHalf; omega
      have fx : alienInFix61 (a[i].toNat : Int) := fix_nat (by have := a[i].toNat_lt; omega)
      have fy : alienInFix61 (b[i].toNat : Int) := fix_nat (by have := b[i].toNat_lt; omega)
      have en : (i : Int) + 1 = ((i + 1 : Nat) : Int) := by omega
      rw [List.drop_eq_getElem_cons la, List.drop_eq_getElem_cons lb]
      simp only [fxLt_int fx fy, fxGt_int fx fy, aTruth_aBool, fxAdd_int fi f1 fs, byteCmp, UInt8.lt_iff_toNat_lt,
        decide_eq_true_eq, en, ih (i + 1) (by omega) (by omega)]
      have r := byteCmp_range (a.drop (i + 1)) (b.drop (i + 1))
      by_cases h : a[i].toNat < b[i].toNat
      . have h' : (a[i].toNat : Int) < (b[i].toNat : Int) := by omega
        simp only [h, h', ite_true]; rfl
      . have h' : Not ((a[i].toNat : Int) < (b[i].toNat : Int)) := by omega
        by_cases k : b[i].toNat < a[i].toNat
        . have k' : (a[i].toNat : Int) > (b[i].toNat : Int) := by omega
          simp only [h, h', k, k', ite_true, ite_false]; rfl
        . have k' : Not ((a[i].toNat : Int) > (b[i].toNat : Int)) := by omega
          simp only [h, h', k, k', ite_false]
          exact alien_ret61_of_bounds (by unfold alienInFix61 aFxHalf; omega)

/-- The extracted string comparison is the three-way byte order. -/
private theorem str_cmp_eval (fuel : Nat) (a b : List UInt8) (ha : a.length < 1152921504606846976)
    (hb : b.length < 1152921504606846976) (hf : a.length < fuel \/ b.length < fuel) :
    dw_schema_dw_str_cmp fuel (.str a) (.str b) = .int (byteCmp a b) := by
  have k := cmp_loop a b ha hb _ rfl fuel 0 (Nat.zero_le _) (by omega)
  have la : aLen (.str a) = .int (a.length : Int) := rfl
  have lb : aLen (.str b) = .int (b.length : Int) := rfl
  have fa := fix_nat ha
  have fb := fix_nat hb
  have r := byteCmp_range a b
  have em : (if aTruth (aBool (decide ((a.length : Int) < (b.length : Int)))) = true then AVal.int (a.length : Int)
      else AVal.int (b.length : Int)) = .int ((min a.length b.length : Nat) : Int) := by
    rw [aTruth_aBool]; simp only [decide_eq_true_eq]; split <;> (congr 1; omega)
  unfold dw_schema_dw_str_cmp dw_schema_dw_str_cmp_slice
  simp only [la, lb, aGuardTy, aIsStr, aGuard, ite_true, alien_in61_of_bounds fix_zero, alien_in61_of_bounds fa,
    alien_in61_of_bounds fb, fxLt_int fa fb, em]
  simp only [List.drop_zero, Int.natCast_zero] at k
  rw [k]
  have q := alien_ret61_of_bounds (n := byteCmp a b) (by unfold alienInFix61 aFxHalf; omega)
  rw [q, q]

private theorem str_kind_spec (v w : DwSchemaDwval) :
    dw_column_zone_str_same_kind_p (ofVal v) (ofVal w) = aBool (sameStrKind v w) := by
  unfold dw_column_zone_str_same_kind_p
  simp only [val_ty v, val_ty w]
  simp only [val_ne_err, val_arm]
  cases v <;> simp only [valTag, valLen, sameStrKind,
    aIsErr, aGuardTy, String.reduceEq, decide_true, decide_false, Bool.or_true, Bool.or_false,
    Bool.true_or, Bool.false_or, List.length_cons, List.length_nil, Bool.and_true, Bool.and_false, Bool.true_and,
    Bool.false_and, Bool.false_eq_true, ite_true, ite_false, Int.reduceAdd, Int.reduceEq, Nat.zero_add,
    Nat.reduceAdd, Int.zero_add, Int.natCast_zero, Int.natCast_one, Int.cast_ofNat_Int,
        Int.natCast_add] <;> (try rfl) <;>
  cases w <;> simp only [valTag, valLen, sameStrKind,
    aIsErr, aGuardTy, String.reduceEq, decide_true, decide_false, Bool.or_true, Bool.or_false,
    Bool.true_or, Bool.false_or, List.length_cons, List.length_nil, Bool.and_true, Bool.and_false, Bool.true_and,
    Bool.false_and, Bool.false_eq_true, ite_true, ite_false, Int.reduceAdd, Int.reduceEq, Nat.zero_add,
    Nat.reduceAdd, Int.zero_add, Int.natCast_zero, Int.natCast_one, Int.cast_ofNat_Int, Int.natCast_add] <;> rfl

/-- The bytes the extracted literal match reads. -/
private theorem str_key (v : DwSchemaDwval) :
    (if (decide (valLen v = 2) && decide (valTag v = "__data_15:dw.schema/dwval:dw.schema/dwvalstr")) = true then
      aVecRef (ofVal v) (AVal.int 1)
    else if (decide (valLen v = 2) && decide (valTag v = "__data_15:dw.schema/dwval:dw.schema/dwvalbytes")) = true
        then
      aVecRef (ofVal v) (AVal.int 1) else AVal.str []) = AVal.str (strOf v) := by
  cases v <;> simp only [valTag, valLen, strOf,
    aIsErr, aGuardTy, String.reduceEq, decide_true, decide_false, Bool.or_true, Bool.or_false,
    Bool.true_or, Bool.false_or, List.length_cons, List.length_nil, Bool.and_true, Bool.and_false, Bool.true_and,
    Bool.false_and, Bool.false_eq_true, ite_true, ite_false, Int.reduceAdd, Int.reduceEq, Nat.zero_add,
    Nat.reduceAdd, Int.zero_add, Int.natCast_zero, Int.natCast_one, Int.cast_ofNat_Int, Int.natCast_add] <;> rfl

/-- The bytes the extracted code reads from its first literal, nil for any other kind. -/
private theorem str_opt (v : DwSchemaDwval) :
    (if (decide (valLen v = 2) && decide (valTag v = "__data_15:dw.schema/dwval:dw.schema/dwvalstr")) = true then
      aVecRef (ofVal v) (AVal.int 1)
    else if (decide (valLen v = 2) && decide (valTag v = "__data_15:dw.schema/dwval:dw.schema/dwvalbytes")) = true
        then
      aVecRef (ofVal v) (AVal.int 1) else AVal.nil) = if isStr v = true then AVal.str (strOf v) else AVal.nil := by
  cases v <;> simp only [valTag, valLen, strOf, isStr,
    aIsErr, aGuardTy, String.reduceEq, decide_true, decide_false, Bool.or_true, Bool.or_false,
    Bool.true_or, Bool.false_or, List.length_cons, List.length_nil, Bool.and_true, Bool.and_false, Bool.true_and,
    Bool.false_and, Bool.false_eq_true, ite_true, ite_false, Int.reduceAdd, Int.reduceEq, Nat.zero_add,
    Nat.reduceAdd, Int.zero_add, Int.natCast_zero, Int.natCast_one, Int.cast_ofNat_Int, Int.natCast_add] <;> rfl

/-- A string literal is not NULL, and only string literals share a kind. -/
private theorem str_not_null {v : DwSchemaDwval} (h : isStr v = true) : isNull v = false := by
  cases v <;> simp [isStr, isNull] at h |-
private theorem kind_str {v w : DwSchemaDwval} (h : sameStrKind v w = true) : isStr v = true /\ isNull w = false := by
  cases v <;> cases w <;> simp [sameStrKind, isStr, isNull] at h |-

private theorem str_zone_eval {mn mx : List UInt8} {nn nc : Int} (h3 : alienInFix61 nn) (h4 : alienInFix61 nc)
    (fuel : Nat) (hm : Bool) (op : DwColumnDwzoneop) (v1 v2 : DwSchemaDwval)
    (z1 : mn.length < 1152921504606846976) (z2 : mx.length < 1152921504606846976)
    (z3 : (strOf v1).length < 1152921504606846976) (z4 : (strOf v2).length < 1152921504606846976)
    (f1 : mn.length < fuel) (f2 : mx.length < fuel) (f3 : (strOf v1).length < fuel) :
    dw_column_str_zone_may_match fuel (.str mn) (.str mx) (aBool hm) (.int nn) (.int nc) (ofOp op) (ofVal v1) (ofVal
        v2) =
    aBool (match op with
      | .dw_column_zmisnull => decide (nc > 0)
      | .dw_column_zmisnotnull => decide (nn > 0)
      | .dw_column_zmbetween => !decide (nn = 0) && !isNull v1 &&
          (!(isStr v1 && (isNull v2 || sameStrKind v1 v2)) ||
            (!isNull v2 && decide (byteCmp (strOf v1) (strOf v2) <= 0) && decide (byteCmp mn (strOf v2) <= 0) &&
              decide ((if hm = true then byteCmp mx (strOf v1) else 1) >= 0)))
      | o => !decide (nn = 0) && !isNull v1 && (!isStr v1 || (match o with
            | .dw_column_zmeq => decide (byteCmp mn (strOf v1) <= 0) &&
                decide ((if hm = true then byteCmp mx (strOf v1) else 1) >= 0)
            | .dw_column_zmne => true
            | .dw_column_zmlt => decide (byteCmp mn (strOf v1) < 0)
            | .dw_column_zmle => decide (byteCmp mn (strOf v1) <= 0)
            | .dw_column_zmgt => decide ((if hm = true then byteCmp mx (strOf v1) else 1) > 0)
            | _ => decide ((if hm = true then byteCmp mx (strOf v1) else 1) >= 0)))) := by
  have fc : forall a b, alienInFix61 (byteCmp a b) := fun a b => by
    have := byteCmp_range a b; unfold alienInFix61 aFxHalf; omega
  have hi : alienInFix61 (if hm = true then byteCmp mx (strOf v1) else 1) := by
    split
    . exact fc _ _
    . unfold alienInFix61 aFxHalf; omega
  have eh : (if hm = true then AVal.int (byteCmp mx (strOf v1)) else AVal.int 1) =
      .int (if hm = true then byteCmp mx (strOf v1) else 1) := by cases hm <;> rfl
  unfold dw_column_str_zone_may_match
  dsimp only
  simp only [val_ty v1, val_ty v2, op_ty op, null_spec, str_kind_spec, alien_in61_of_bounds h3,
    alien_in61_of_bounds h4, aGuard, aGuardTy, aIsStr, ite_true]
  have tt : aTruth aTrue = true := rfl
  have tn : aTruth AVal.nil = false := rfl
  have nt : forall b, aNot (aBool b) = aBool (!b) := fun b => by simp only [aNot, aTruth_aBool]
  have n0 : aNot AVal.nil = aTrue := rfl
  have n1 : aNot aTrue = AVal.nil := rfl
  have u0 : aNull AVal.nil = aTrue := rfl
  have u1 : forall a, aNull (AVal.str a) = AVal.nil := fun _ => rfl
  simp only [op_ne_err, op_arm, val_ne_err, val_arm, str_key, str_opt, aTruth_aBool, nt]
  simp only [fxGt_int h4 fix_zero, fxGt_int h3 fix_zero, fxEq_int h3 fix_zero, aTruth_aBool, nt]
  have q1 := str_not_null (v := v1)
  have q2 := kind_str (v := v1) (w := v2)
  revert q1 q2
  cases op <;> simp only [opTag, tt, tn, nt, n0, n1, aTruth_aBool,
    aIsErr, aGuardTy, String.reduceEq, decide_true, decide_false, Bool.or_true, Bool.or_false,
    Bool.true_or, Bool.false_or, List.length_cons, List.length_nil, Bool.and_true, Bool.and_false, Bool.true_and,
    Bool.false_and, Bool.false_eq_true, ite_true, ite_false, Int.reduceAdd, Int.reduceEq, Nat.zero_add,
    Nat.reduceAdd, Int.zero_add, Int.natCast_zero, Int.natCast_one, Int.cast_ofNat_Int, Int.natCast_add] <;>
    cases decide (nn = 0) <;> cases isStr v1 <;> cases isNull v1 <;> cases isNull v2 <;> cases sameStrKind v1 v2 <;>
    intro q1 q2 <;> (try exact absurd (q1 rfl) (by decide)) <;> (try exact absurd (q2 rfl).1 (by decide)) <;>
    (try exact absurd (q2 rfl).2 (by decide)) <;>
    simp only [aTruth_aBool, Bool.or_true, Bool.or_false, Bool.true_or, Bool.false_or, truth_and, nt, tt, tn,
      Bool.false_eq_true, ite_true, ite_false, Bool.not_true, Bool.not_false, Bool.true_and, Bool.false_and,
      Bool.and_true, Bool.and_false, Bool.and_assoc, n0, n1, u0, u1] <;> (try rfl)
  all_goals
    try rw [str_cmp_eval fuel mn (strOf v1) z1 z3 (.inl f1)]
    try rw [str_cmp_eval fuel mx (strOf v1) z2 z3 (.inl f2)]
    try rw [str_cmp_eval fuel (strOf v1) (strOf v2) z3 z4 (.inl f3)]
    try rw [str_cmp_eval fuel mn (strOf v2) z1 z4 (.inl f1)]
    try rw [eh]
    simp only [fxLe_int (fc _ _) fix_zero, fxLt_int (fc _ _) fix_zero, fxGe_int hi fix_zero, fxGt_int hi fix_zero,
      aTruth_aBool, truth_and, Bool.and_assoc]

private theorem fxAnd_nat {n k : Nat} (hn : n < 1152921504606846976) (hk : k < 1152921504606846976) :
    aFxAnd (.int (n : Int)) (.int (k : Int)) = .int ((n &&& k : Nat) : Int) := by
  have h1 := fix_nat hn
  have h2 := fix_nat hk
  have hle : n &&& k <= n := Nat.and_le_left
  simp only [aFxAnd, alien_isFix_of_bounds h1, alien_isFix_of_bounds h2, Bool.and_self, ite_true, aFxAndInt]
  simp only [<- Int.ofNat_eq_natCast, alien_emod_aFxModVal_ofNat hn, alien_emod_aFxModVal_ofNat hk,
    alien_fxWrap_ofNat (Nat.lt_of_le_of_lt hle hn)]

private theorem pos_bit : dw_column_zm_flag_has_pos_inf = .int 16 := by decide
private theorem neg_bit : dw_column_zm_flag_has_neg_inf = .int 32 := by decide

/-- Testing one flag bit. -/
private theorem bit_spec {n : Nat} (k : Nat) (hn : n < 1152921504606846976) (hk : k < 1152921504606846976) :
    aNot (aFxEq (aFxAnd (.int (n : Int)) (.int (k : Int))) (.int 0)) = aBool (!decide (n &&& k = 0)) := by
  have hle : n &&& k <= n := Nat.and_le_left
  rw [fxAnd_nat hn hk, fxEq_int (fix_nat (by omega)) fix_zero]
  have e : decide (((n &&& k : Nat) : Int) = 0) = decide (n &&& k = 0) := by
    apply Bool.eq_iff_iff.mpr; simp only [decide_eq_true_eq]; omega
  rw [e]; simp only [aNot, aTruth_aBool]

private theorem lo_rank_eval {fc : Int} {fl : Nat} (h1 : alienInFix61 fc) (h2 : fl < 1152921504606846976) :
    dw_column_flt_zone_lo_rank (.int fc) (.int (fl : Int)) =
    .int (if Not (fl &&& 32 = 0) then 0 else if fc > 0 then 1 else if Not (fl &&& 16 = 0) then 2 else 3) := by
  have b32 := bit_spec 32 h2 (by decide)
  have b16 := bit_spec 16 h2 (by decide)
  simp only [Int.cast_ofNat_Int] at b32 b16
  unfold dw_column_flt_zone_lo_rank
  simp only [aGuard, alien_in61_of_bounds h1, alien_in61_of_bounds (fix_nat h2), ite_true, pos_bit, neg_bit, b32, b16,
    fxGt_int h1 fix_zero, aTruth_aBool]
  by_cases x : fl &&& 32 = 0 <;> by_cases y : fl &&& 16 = 0 <;> by_cases z : fc > 0 <;> simp [x, y, z]

private theorem hi_rank_eval {fc nanc : Int} {fl : Nat} (h1 : alienInFix61 fc) (h2 : fl < 1152921504606846976)
    (h3 : alienInFix61 nanc) :
    dw_column_flt_zone_hi_rank (.int fc) (.int nanc) (.int (fl : Int)) =
    .int (if nanc > 0 then 3 else if Not (fl &&& 16 = 0) then 2 else if fc > 0 then 1 else 0) := by
  have b16 := bit_spec 16 h2 (by decide)
  simp only [Int.cast_ofNat_Int] at b16
  unfold dw_column_flt_zone_hi_rank
  simp only [aGuard, alien_in61_of_bounds h1, alien_in61_of_bounds (fix_nat h2), alien_in61_of_bounds h3, ite_true,
    pos_bit, b16, fxGt_int h1 fix_zero, fxGt_int h3 fix_zero, aTruth_aBool]
  by_cases x : nanc > 0 <;> by_cases y : fl &&& 16 = 0 <;> by_cases z : fc > 0 <;> simp [x, y, z]

private theorem or_48 (n : Nat) : n &&& 48 = 0 <-> (n &&& 16 = 0 /\ n &&& 32 = 0) := by
  have e : (48 : Nat) = 16 ||| 32 := by decide
  rw [e, Nat.and_or_distrib_left, Nat.or_eq_zero_iff]

private theorem nonnull_eval {fc nanc : Int} {fl : Nat} (h1 : alienInFix61 fc) (h2 : fl < 1152921504606846976)
    (h3 : alienInFix61 nanc) :
    dw_column_flt_zone_nonnull_p (.int fc) (.int nanc) (.int (fl : Int)) =
    aBool (decide (fc > 0 \/ nanc > 0 \/ Not (fl &&& 16 = 0) \/ Not (fl &&& 32 = 0))) := by
  have b48 := bit_spec 48 h2 (by decide)
  simp only [Int.cast_ofNat_Int] at b48
  have eo : aFxOr (.int 16) (.int 32) = .int 48 := by decide
  unfold dw_column_flt_zone_nonnull_p dw_column_dw_zone_flt_inf_p
  simp only [aGuard, alien_in61_of_bounds h1, alien_in61_of_bounds (fix_nat h2), alien_in61_of_bounds h3, ite_true,
    pos_bit, neg_bit, eo, b48, fxGt_int h1 fix_zero, fxGt_int h3 fix_zero, aTruth_aBool]
  have k := or_48 fl
  by_cases x : nanc > 0 <;> by_cases z : fc > 0 <;> by_cases y : fl &&& 48 = 0 <;> simp [x, y,
      z] <;> simp [k] at y <;>
    first | omega | simp [y]

private theorem keep_eval {p q r s : Int} (h1 : alienInFix61 p) (h2 : alienInFix61 q) (h3 : alienInFix61 r)
    (h4 : alienInFix61 s) (op : DwColumnDwzoneop) :
    dw_column_flt_zone_keep_p (ofOp op) (.int p) (.int q) (.int r) (.int s) =
    aBool (match op with
      | .dw_column_zmeq => decide (p <= 0) && decide (q >= 0)
      | .dw_column_zmne => !(decide (p = 0) && decide (q = 0))
      | .dw_column_zmlt => decide (p < 0)
      | .dw_column_zmle => decide (p <= 0)
      | .dw_column_zmgt => decide (q > 0)
      | .dw_column_zmge => decide (q >= 0)
      | .dw_column_zmbetween => decide (r <= 0) && decide (s <= 0) && decide (q >= 0)
      | _ => true) := by
  unfold dw_column_flt_zone_keep_p
  simp only [op_ty op, aGuard, aGuardTy, alien_in61_of_bounds h1, alien_in61_of_bounds h2, alien_in61_of_bounds h3,
    alien_in61_of_bounds h4, ite_true]
  have nt : forall b, aNot (aBool b) = aBool (!b) := fun b => by simp only [aNot, aTruth_aBool]
  simp only [op_ne_err, op_arm, fxLe_int h1 fix_zero, fxGe_int h2 fix_zero, fxEq_int h1 fix_zero,
    fxEq_int h2 fix_zero, fxLt_int h1 fix_zero, fxGt_int h2 fix_zero, fxLe_int h3 fix_zero, fxLe_int h4 fix_zero,
    aTruth_aBool, truth_and, nt]
  cases op <;> simp only [opTag, truth_and, Bool.and_assoc,
    aIsErr, aGuardTy, String.reduceEq, decide_true, decide_false, Bool.or_true, Bool.or_false,
    Bool.true_or, Bool.false_or, List.length_cons, List.length_nil, Bool.and_true, Bool.and_false, Bool.true_and,
    Bool.false_and, Bool.false_eq_true, ite_true, ite_false, Int.reduceAdd, Int.reduceEq, Nat.zero_add,
    Nat.reduceAdd, Int.zero_add, Int.natCast_zero, Int.natCast_one, Int.cast_ofNat_Int, Int.natCast_add] <;> rfl

/-- Integer of an I64 literal only: the kind the full-match check reads. -/
private def litI64 : DwSchemaDwval -> Option Int
  | .dw_schema_dwvali64 x => some x
  | _ => none

private theorem all_match_eval {mn mx nn nl : Int} (h1 : alienInFix61 mn) (h2 : alienInFix61 mx)
    (h3 : alienInFix61 nn) (h4 : alienInFix61 nl) (op : DwColumnDwzoneop) (v1 v2 : DwSchemaDwval) :
    dw_column_int_zone_all_match_p (.int mn) (.int mx) (.int nn) (.int nl) (ofOp op) (ofVal v1) (ofVal v2) =
    aBool ((decide (nn > 0) && decide (nl = 0)) && (match op, litI64 v1 with
      | .dw_column_zmisnotnull, _ => true
      | .dw_column_zmisnull, _ => false
      | _, none => false
      | .dw_column_zmeq, some a => decide (mn = a) && decide (mx = a)
      | .dw_column_zmne, some a => decide (mx < a) || decide (mn > a)
      | .dw_column_zmlt, some a => decide (mx < a)
      | .dw_column_zmle, some a => decide (mx <= a)
      | .dw_column_zmgt, some a => decide (mn > a)
      | .dw_column_zmge, some a => decide (mn >= a)
      | .dw_column_zmbetween, some a =>
        (match litI64 v2 with | some b => decide (mn >= a) && decide (mx <= b) | none => false))) := by
  have key : forall x : Int, aVecRef (ofVal (.dw_schema_dwvali64 x)) (AVal.int 1) = .int x := fun _ => rfl
  have tt : aTruth aTrue = true := rfl
  have tn : aTruth AVal.nil = false := rfl
  have or_let : forall a b : Bool, (if a = true then aBool a else aBool b) = aBool (a || b) := fun a b => by
    cases a <;> rfl
  unfold dw_column_int_zone_all_match_p
  dsimp only
  simp only [val_ty v1, val_ty v2, op_ty op, alien_in61_of_bounds h1, alien_in61_of_bounds h2,
    alien_in61_of_bounds h3, alien_in61_of_bounds h4, aGuard, aGuardTy, ite_true, fxGt_int h3 fix_zero,
    fxEq_int h4 fix_zero, op_ne_err, op_arm, val_ne_err, val_arm, aTruth_aBool, truth_and, or_let]
  cases hg : (decide (nn > 0) && decide (nl = 0))
  case false => simp only [Bool.false_eq_true, ite_false, Bool.false_and]; rfl
  case true =>
    cases op <;> cases v1 <;> simp only [opTag, valTag, valLen, litI64, tt, tn, key,
      aIsErr, aGuardTy, String.reduceEq, decide_true, decide_false, Bool.or_true, Bool.or_false,
    Bool.true_or, Bool.false_or, List.length_cons, List.length_nil, Bool.and_true, Bool.and_false, Bool.true_and,
    Bool.false_and, Bool.false_eq_true, ite_true, ite_false, Int.reduceAdd, Int.reduceEq, Nat.zero_add,
    Nat.reduceAdd, Int.zero_add, Int.natCast_zero, Int.natCast_one, Int.cast_ofNat_Int, Int.natCast_add] <;>
      (try rfl) <;> (try simp only [aLe, aLt, aGt, aGe, aNumEq, aTruth_aBool, truth_and, or_let, Bool.not_false,
        Bool.true_and]) <;> (try rfl)
    cases v2 <;> simp only [valTag, valLen, litI64, key,
      aIsErr, aGuardTy, String.reduceEq, decide_true, decide_false, Bool.or_true, Bool.or_false,
    Bool.true_or, Bool.false_or, List.length_cons, List.length_nil, Bool.and_true, Bool.and_false, Bool.true_and,
    Bool.false_and, Bool.false_eq_true, ite_true, ite_false, Int.reduceAdd, Int.reduceEq, Nat.zero_add,
    Nat.reduceAdd, Int.zero_add, Int.natCast_zero, Int.natCast_one, Int.cast_ofNat_Int, Int.natCast_add] <;> (try rfl)
    simp only [aLe, aGe, aTruth_aBool, truth_and, Bool.not_false, Bool.true_and]

private theorem sub_str {s : List UInt8} {j : Nat} (hs : s.length < 1152921504606846976) (hj : j <= s.length) :
    aSubstring (.str s) (.int 0) (.int (j : Int)) = .str (s.take j) := by
  have f0 : aIsFix 0 = true := alien_isFix_of_bounds fix_zero
  have fj : aIsFix (j : Int) = true := alien_isFix_of_bounds (fix_nat (by omega))
  simp only [aSubstring, f0, fj, Bool.and_self, Bool.not_true, Bool.false_eq_true, ite_false, Int.lt_irrefl,
    Int.ofNat_eq_natCast]
  have a1 : Not ((0 : Int) > (s.length : Int)) := by omega
  have a2 : Not ((j : Int) < 0) := by omega
  have a3 : Not ((j : Int) > (s.length : Int)) := by omega
  simp only [a1, a2, a3, ite_false, Int.toNat_zero, List.drop_zero, Int.sub_zero, Int.toNat_natCast]
  split
  . have : j = 0 := by omega
    subst this; rfl
  . rfl

private theorem len_str (s : List UInt8) : aLen (.str s) = .int (s.length : Int) := by simp only [aLen,
    Int.ofNat_eq_natCast]

private theorem guard_str (s : List UInt8) (x v : AVal) : aGuardTy (aIsStr (.str s)) x v = v := by
  simp only [aGuardTy, aIsStr, ite_true]
private theorem guard_pair (a b x v : AVal) : aGuardTy (aIsPair (.pair a b)) x v = v := by
  simp only [aGuardTy, aIsPair, ite_true]

private theorem sub_64 {s : List UInt8} (hs : s.length < 1152921504606846976) (hj : 64 <= s.length) :
    aSubstring (.str s) (.int 0) (.int 64) = .str (s.take 64) := by
  have h : ((64 : Nat) : Int) = 64 := by omega
  rw [<- h]; exact sub_str hs hj

private theorem split_at (p q : List UInt8) (n : Nat) (hn : n < p.length) :
    p ++ q = p.take n ++ p[n] :: (p.drop (n + 1) ++ q) := by
  have a : p.take n ++ p[n] :: p.drop (n + 1) = p := by
    rw [<- List.drop_eq_getElem_cons hn, List.take_append_drop]
  rw [<- List.cons_append, <- List.append_assoc, a]

private theorem raise_above (p q : List UInt8) (n : Nat) (hn : n < p.length) (hv : p[n].toNat < 255) :
    p ++ q <= p.take n ++ [UInt8.ofNat (p[n].toNat + 1)] := by
  rw [split_at p q n hn]
  have lt := bump_lt (p.take n) (p.drop (n + 1) ++ q) p[n] (UInt8.ofNat (p[n].toNat + 1)) (by
    rw [UInt8.lt_iff_toNat_lt, UInt8.toNat_ofNat']; omega)
  exact (byteCmp_le _ _).mp (by omega)

private theorem byte_str (n : Nat) (h : n < 256) : aBytesByte (.int (n : Int)) = .str [UInt8.ofNat n] := by
  have e : Int.toNat ((n : Int) % ((2 : Int) ^ (8 * 1))) = n := by
    have : (2 : Int) ^ (8 * 1) = 256 := by decide
    rw [this]; omega
  simp only [aBytesByte, aBytesOfInt, aLowBytes, e, aLeBytes, Nat.mod_eq_of_lt h]

/-- The branch of the extracted bound that raises byte n. -/
private theorem max_cut (p : List UInt8) (n : Nat) (hn : n < p.length) (hsz : p.length < 1152921504606846976)
    (hv : p[n].toNat < 255) :
    (if aTruth (aFxLt (.int (n : Int)) (.int 0)) = true then AVal.pair .nil (.str [])
      else .pair aTrue (aStrAppend (aSubstring (.str p) (.int 0) (.int (n : Int)))
        (aBytesByte (aFxAdd (aCharCodeAt (.str p) (.int (n : Int))) (.int 1))))) =
    .pair aTrue (.str (p.take n ++ [UInt8.ofNat (p[n].toNat + 1)])) := by
  have fq : alienInFix61 (n : Int) := fix_nat (by omega)
  have fc : alienInFix61 (p[n].toNat : Int) := fix_nat (by omega)
  have fo : alienInFix61 (1 : Int) := by unfold alienInFix61 aFxHalf; omega
  have fs : alienInFix61 ((p[n].toNat : Int) + 1) := by unfold alienInFix61 aFxHalf; omega
  have e1 : aTruth (aFxLt (.int (n : Int)) (.int 0)) = false := by
    rw [fxLt_int fq fix_zero, aTruth_aBool]; exact decide_eq_false (by omega)
  have e2 := byte_str (p[n].toNat + 1) (by omega)
  have e3 : ((p[n].toNat : Int) + 1) = ((p[n].toNat + 1 : Nat) : Int) := by omega
  rw [e1, sub_str hsz (Nat.le_of_lt hn), charAt _ n hn hsz, fxAdd_int fc fo fs, e3, e2]
  simp only [Bool.false_eq_true, ite_false, aStrAppend]

/-- The scan for the last byte below 255 returns such a position or a negative number. -/
private theorem non_ff (s : List UInt8) (hs : s.length < 1152921504606846976) (fuel : Nat) :
    forall p : Nat, p < s.length -> forall r, dw_column_find_non_ff_loop fuel (.str s) (.int (p : Int)) = .int r ->
      r = -1 \/ (Exists fun k : Nat => r = k /\ Exists fun h : k < s.length => Not (s[k] = 255)) := by
  induction fuel with
  | zero => intro p _ r h; simp [dw_column_find_non_ff_loop] at h
  | succ fuel ih =>
    intro p hp r h
    have fp : alienInFix61 (p : Int) := fix_nat (by omega)
    have f1 : alienInFix61 (1 : Int) := by unfold alienInFix61 aFxHalf; omega
    have fb : alienInFix61 (s[p].toNat : Int) := fix_nat (by have := s[p].toNat_lt; omega)
    have f255 : alienInFix61 (255 : Int) := by unfold alienInFix61 aFxHalf; omega
    have fm : alienInFix61 ((p : Int) - 1) := by unfold alienInFix61 aFxHalf; omega
    have sb : aFxSub (.int (p : Int)) (.int 1) = .int ((p : Int) - 1) := by
      simp only [aFxSub, aFxSubInt, alien_isFix_of_bounds fp, alien_isFix_of_bounds f1, Bool.and_self, ite_true,
        alien_fxWrap_of_bounds fp, alien_fxWrap_of_bounds f1, alien_fxWrap_of_bounds fm]
    unfold dw_column_find_non_ff_loop at h
    have np : Not ((p : Int) < 0) := by omega
    simp only [aGuardTy, aIsStr, aGuard, ite_true, alien_in61_of_bounds fp, fxLt_int fp fix_zero, aTruth_aBool, np,
      decide_false, Bool.false_eq_true, ite_false, charAt s p hp hs, fxEq_int fb f255, aNot, sb] at h
    by_cases e : s[p] = 255
    . have e' : decide ((s[p].toNat : Int) = 255) = true := by rw [e]; decide
      simp only [e', Bool.not_true, Bool.false_eq_true, ite_false] at h
      have un : forall v : AVal, aRet61 v = .int r -> v = .int r := fun v hv => by
        unfold aRet61 at hv; split at hv
        . exact hv
        . simp at hv
      have h := un _ h
      by_cases z : p = 0
      . subst z
        cases fuel with
        | zero => simp [dw_column_find_non_ff_loop] at h
        | succ f =>
          unfold dw_column_find_non_ff_loop at h
          have g : (((0 : Nat) : Int) - 1) = -1 := by omega
          rw [g] at h
          have fn : alienInFix61 (-1 : Int) := by unfold alienInFix61 aFxHalf; omega
          simp only [aGuardTy, aIsStr, aGuard, ite_true, alien_in61_of_bounds fn, fxLt_int fn fix_zero, aTruth_aBool,
            alien_ret61_of_bounds fn] at h
          exact .inl (AVal.int.inj h).symm
      . have g : ((p : Int) - 1) = ((p - 1 : Nat) : Int) := by omega
        rw [g] at h
        exact ih (p - 1) (by omega) r h
    . have e' : decide ((s[p].toNat : Int) = 255) = false := by
        apply decide_eq_false; intro k; apply e; apply UInt8.toNat_inj.mp; simp; omega
      simp only [e', Bool.not_false, ite_true, alien_ret61_of_bounds fp] at h
      exact .inr (.intro p (.intro (AVal.int.inj h).symm (.intro hp e)))

-- BEGIN CLAIMS
/-! ## Integer zones -/

/-- An integer zone never prunes a stripe of integers that holds a matching row, for every operator. An integer literal
    is compared with the rows, a NULL one matches none, and nothing is assumed about how any other literal compares. -/
theorem int_zone_prune_sound (mn mx nn nc : Int) (h1 : alienInFix61 mn) (h2 : alienInFix61 mx)
    (h3 : alienInFix61 nn) (h4 : alienInFix61 nc) (op : DwColumnDwzoneop) (v1 v2 : DwSchemaDwval)
    (rows : List (Option Int)) (cover : IntZoneCovers rows mn mx nn nc)
    (pruned : aTruth (dw_column_int_zone_may_match (.int mn) (.int mx) (.int nn) (.int nc)
      (ofOp op) (ofVal v1) (ofVal v2)) = false) (other : Int -> Prop) :
    forall r, Membership.mem rows r -> Not (intRowMatches other op v1 v2 r) := by
  intro r hr hm
  rw [int_zone_eval h1 h2 h3 h4, aTruth_aBool] at pruned
  cases r with
  | none =>
    have hc := cover.2 hr
    simp only [intRowMatches] at hm
    subst hm
    simp only [decide_eq_false_iff_not] at pruned
    omega
  | some x =>
    have hc := cover.1 x hr
    have h0 : decide (nn = 0) = false := decide_eq_false (by omega)
    cases op <;> simp only [intRowMatches, h0, Bool.not_false, Bool.true_and] at hm pruned
    case dw_column_zmisnotnull => simp only [decide_eq_false_iff_not] at pruned; omega
    case dw_column_zmbetween =>
      rw [hm.1, hm.2.1] at pruned
      have hp := hm.2.2
      revert hp pruned
      cases litInt v1 <;> cases litInt v2 <;> simp
      omega
    all_goals
      rw [hm.1] at pruned
      have hp := hm.2
      revert hp pruned
      cases litInt v1 <;> simp [intCmp] <;> omega

/-- With integer literals an integer zone prunes whenever no value inside its bounds could match, so a kept stripe
    is one whose bounds admit a match. -/
theorem int_zone_keep_exact (mn mx nn nc : Int) (h1 : alienInFix61 mn) (h2 : alienInFix61 mx)
    (h3 : alienInFix61 nn) (h4 : alienInFix61 nc) (ho : mn <= mx) (op : DwColumnDwzoneop)
    (v1 v2 : DwSchemaDwval) (a b : Int) (ha : litInt v1 = some a) (hb : litInt v2 = some b) (other : Int -> Prop)
    (kept : aTruth (dw_column_int_zone_may_match (.int mn) (.int mx) (.int nn) (.int nc)
      (ofOp op) (ofVal v1) (ofVal v2)) = true) :
    (op = .dw_column_zmisnull /\ 0 < nc) \/
    (Not (nn = 0) /\ Exists fun x => mn <= x /\ x <= mx /\
      intRowMatches other op v1 v2 (some x)) := by
  have na : isNull v1 = false := by cases v1 <;> simp [litInt, isNull] at ha |-
  have nb : isNull v2 = false := by cases v2 <;> simp [litInt, isNull] at hb |-
  rw [int_zone_eval h1 h2 h3 h4, aTruth_aBool] at kept
  cases op <;> simp [ha, hb, na, nb, intRowMatches, intCmp] at kept |-
  case dw_column_zmeq => exact .intro kept.1 kept.2
  case dw_column_zmne =>
    refine .intro kept.1 ?_
    by_cases h : mn = a
    . exact .intro mx (.intro ho (.intro (Int.le_refl _) (by omega)))
    . exact .intro mn (.intro (Int.le_refl _) (.intro ho h))
  case dw_column_zmlt => exact .intro kept.1 (.intro mn (.intro (Int.le_refl _) (.intro ho kept.2)))
  case dw_column_zmle => exact .intro kept.1 (.intro mn (.intro (Int.le_refl _) (.intro ho kept.2)))
  case dw_column_zmgt => exact .intro kept.1 (.intro mx (.intro ho (.intro (Int.le_refl _) kept.2)))
  case dw_column_zmge => exact .intro kept.1 (.intro mx (.intro ho (.intro (Int.le_refl _) kept.2)))
  case dw_column_zmbetween =>
    refine .intro kept.1 ?_
    by_cases h : a <= mn
    . exact .intro mn (by omega)
    . exact .intro a (by omega)
  case dw_column_zmisnull => exact kept
  case dw_column_zmisnotnull => exact .intro (by omega) (.intro mn (by omega))

/-! ## String and bytes zones -/

/-- The extracted string comparison is negative, zero or positive as the first string is below, equal to or above the
    second one in the byte order of `List UInt8`. -/
theorem str_cmp_byte_order (fuel : Nat) (a b : List UInt8) (ha : a.length < 1152921504606846976)
    (hb : b.length < 1152921504606846976) (hf : a.length < fuel \/ b.length < fuel) :
    Exists fun c => dw_schema_dw_str_cmp fuel (.str a) (.str b) = .int c /\ (c < 0 <-> a < b) /\ (0 < c <-> b < a) :=
  .intro _ (.intro (str_cmp_eval fuel a b ha hb hf) (.intro (byteCmp_lt a b) (byteCmp_gt a b)))

/-- A string zone never prunes a stripe that holds a matching row, for every operator, when the literals are of the
    column's own kind: a string or bytes literal is compared with every row in the order of `List UInt8`. A NULL literal
    matches no row, and nothing is assumed about how any other literal compares. `fuel` only has to exceed the bounds
    and the first literal. -/
theorem str_zone_prune_sound (mn mx : List UInt8) (nn nc : Int) (h3 : alienInFix61 nn) (h4 : alienInFix61 nc)
    (fuel : Nat) (hm : Bool) (op : DwColumnDwzoneop) (v1 v2 : DwSchemaDwval)
    (z1 : mn.length < 1152921504606846976) (z2 : mx.length < 1152921504606846976)
    (z3 : (strOf v1).length < 1152921504606846976) (z4 : (strOf v2).length < 1152921504606846976)
    (f1 : mn.length < fuel) (f2 : mx.length < fuel) (f3 : (strOf v1).length < fuel)
    (rows : List (Option (List UInt8))) (cover : StrZoneCovers rows mn mx hm nn nc)
    (pruned : aTruth (dw_column_str_zone_may_match fuel (.str mn) (.str mx) (aBool hm) (.int nn) (.int nc)
      (ofOp op) (ofVal v1) (ofVal v2)) = false) (other : List UInt8 -> Prop) :
    forall r, Membership.mem rows r -> Not (strRowMatches other op v1 v2 r) := by
  intro r hr hy
  rw [str_zone_eval h3 h4 fuel hm op v1 v2 z1 z2 z3 z4 f1 f2 f3, aTruth_aBool] at pruned
  cases r with
  | none =>
    have hc := cover.2 hr
    simp only [strRowMatches] at hy
    subst hy
    simp only [decide_eq_false_iff_not] at pruned
    omega
  | some x =>
    have hc := cover.1 x hr
    have h0 : decide (nn = 0) = false := decide_eq_false (by omega)
    have lo : forall a, x <= a -> byteCmp mn a <= 0 := fun a h => (byteCmp_le mn a).mpr (List.le_trans hc.2.1 h)
    have lo' : forall a, x < a -> byteCmp mn a < 0 := fun a h => (byteCmp_lt mn a).mpr (List.lt_of_le_of_lt hc.2.1 h)
    have up : forall a, a <= x -> 0 <= (if hm = true then byteCmp mx a else 1) := fun a h => by
      split
      next k => exact (byteCmp_ge mx a).mpr (List.le_trans h (hc.2.2 k))
      . decide
    have up' : forall a, a < x -> 0 < (if hm = true then byteCmp mx a else 1) := fun a h => by
      split
      next k => exact (byteCmp_gt mx a).mpr (List.not_le.mp fun e => List.lt_irrefl _ (List.lt_of_le_of_lt
          (List.le_trans (hc.2.2 k) e) h))
      . decide
    cases op <;> simp only [strRowMatches, h0, Bool.not_false, Bool.true_and] at hy pruned
    case dw_column_zmisnotnull => simp only [decide_eq_false_iff_not] at pruned; omega
    case dw_column_zmbetween =>
      simp only [hy.1, hy.2.1, Bool.not_false, Bool.true_and, Bool.false_or, Bool.or_eq_false_iff,
        Bool.and_eq_false_iff, decide_eq_false_iff_not, Bool.not_eq_false', Bool.and_eq_true] at pruned
      have hp := hy.2.2
      rw [pruned.1.2] at hp
      have hb : strOf v1 <= x /\ x <= strOf v2 := hp
      have g1 := (byteCmp_le (strOf v1) (strOf v2)).mpr (List.le_trans hb.1 hb.2)
      have g2 := lo _ hb.2
      have g3 := up _ hb.1
      omega
    all_goals
      simp only [hy.1, Bool.not_false, Bool.true_and, Bool.or_eq_false_iff, Bool.not_eq_false',
        Bool.and_eq_false_iff, decide_eq_false_iff_not, Bool.true_eq_false, and_false] at pruned
      try
        have hp := hy.2
        rw [pruned.1] at hp
        simp only [strCmp, ite_true] at hp
    case dw_column_zmeq =>
      subst hp
      have g1 := lo _ (List.le_refl _)
      have g2 := up _ (List.le_refl _)
      omega
    case dw_column_zmlt => have := lo' _ hp; omega
    case dw_column_zmle => have := lo _ hp; omega
    case dw_column_zmgt => have := up' _ hp; omega
    case dw_column_zmge => have := up _ hp; omega

/-- With same-kind string literals and an upper bound, a string zone prunes a comparison other than `<>` whenever no
    string inside its bounds could match, so a kept stripe is one whose bounds admit a match. -/
theorem str_zone_keep_exact (mn mx : List UInt8) (nn nc : Int) (h3 : alienInFix61 nn) (h4 : alienInFix61 nc)
    (fuel : Nat) (op : DwColumnDwzoneop) (v1 v2 : DwSchemaDwval) (ho : mn <= mx)
    (hk : sameStrKind v1 v2 = true) (hne : Not (op = .dw_column_zmne))
    (z1 : mn.length < 1152921504606846976) (z2 : mx.length < 1152921504606846976)
    (z3 : (strOf v1).length < 1152921504606846976) (z4 : (strOf v2).length < 1152921504606846976)
    (f1 : mn.length < fuel) (f2 : mx.length < fuel) (f3 : (strOf v1).length < fuel) (other : List UInt8 -> Prop)
    (kept : aTruth (dw_column_str_zone_may_match fuel (.str mn) (.str mx) (aBool true) (.int nn) (.int nc)
      (ofOp op) (ofVal v1) (ofVal v2)) = true) :
    (op = .dw_column_zmisnull /\ 0 < nc) \/
    (Not (nn = 0) /\ Exists fun x => mn <= x /\ x <= mx /\ strRowMatches other op v1 v2 (some x)) := by
  have s1 : isStr v1 = true := by cases v1 <;> cases v2 <;> simp [sameStrKind, isStr] at hk |-
  have na : isNull v1 = false := by cases v1 <;> simp [isStr, isNull] at s1 |-
  have nb : isNull v2 = false := by cases v2 <;> simp [isNull]; cases v1 <;> simp [sameStrKind] at hk
  rw [str_zone_eval h3 h4 fuel true op v1 v2 z1 z2 z3 z4 f1 f2 f3, aTruth_aBool] at kept
  cases op <;> simp [hk, s1, na, nb, strRowMatches, strCmp, byteCmp_le, byteCmp_lt, byteCmp_gt,
      byteCmp_ge] at kept hne |-
  case dw_column_zmeq => exact kept
  case dw_column_zmlt => exact .intro kept.1 (.intro mn (.intro (List.le_refl _) (.intro ho kept.2)))
  case dw_column_zmle => exact .intro kept.1 (.intro mn (.intro (List.le_refl _) (.intro ho kept.2)))
  case dw_column_zmgt => exact .intro kept.1 (.intro mx (.intro ho (.intro (List.le_refl _) kept.2)))
  case dw_column_zmge => exact .intro kept.1 (.intro mx (.intro ho (.intro (List.le_refl _) kept.2)))
  case dw_column_zmbetween =>
    refine .intro kept.1 ?_
    by_cases h : strOf v1 <= mn
    . exact .intro mn (.intro (List.le_refl _) (.intro ho (.intro h kept.2.1.2)))
    . exact .intro (strOf v1) (.intro (List.le_of_lt (List.not_le.mp h)) (.intro kept.2.2 (.intro (List.le_refl _)
          kept.2.1.1)))
  case dw_column_zmisnull => exact kept
  case dw_column_zmisnotnull => exact .intro (by omega) (.intro mn (.intro (List.le_refl _) ho))

/-- The truncated lower bound a string zone stores is never above the string it was made from. -/
theorem str_zone_min_below (s t : List UInt8) (hs : s.length < 1152921504606846976)
    (h : dw_column_truncate_str_min (.str s) = .str t) : t <= s := by
  have f64 : alienInFix61 (64 : Int) := by unfold alienInFix61 aFxHalf; omega
  unfold dw_column_truncate_str_min at h
  simp only [guard_str, len_str, fxLe_int (fix_nat hs) f64, aTruth_aBool, decide_eq_true_eq] at h
  by_cases k : (s.length : Int) <= 64
  . simp only [k, ite_true, guard_str] at h
    rw [AVal.str.inj h]; exact List.le_refl _
  . simp only [k, ite_false, sub_64 hs (by omega), guard_str] at h
    have e := AVal.str.inj h
    subst e
    exact (byteCmp_le _ _).mp (take_le s 64)

/-- The truncated upper bound a string zone stores, when it claims one, is never below the string it was made from:
    the last byte below 255 is raised, never a 255 that would wrap. -/
theorem str_zone_max_above (fuel : Nat) (s t : List UInt8) (h1 : AVal) (hs : s.length < 1152921504606846976)
    (h : dw_column_truncate_str_max fuel (.str s) = .pair h1 (.str t)) (has : aTruth h1 = true) : s <= t := by
  have f64 : alienInFix61 (64 : Int) := by unfold alienInFix61 aFxHalf; omega
  unfold dw_column_truncate_str_max at h
  simp only [guard_str, len_str, fxLe_int (fix_nat hs) f64, aTruth_aBool, decide_eq_true_eq, aCons] at h
  by_cases k : (s.length : Int) <= 64
  . simp only [k, ite_true, guard_pair, AVal.pair.injEq, AVal.str.injEq] at h
    rw [h.2]; exact List.le_refl _
  . simp only [k, ite_false, sub_64 hs (by omega)] at h
    have hl : (s.take 64).length = 64 := by rw [List.length_take]; omega
    have hsz : (s.take 64).length < 1152921504606846976 := by omega
    have n63 : ((63 : Nat) : Int) = 63 := by omega
    have nf := non_ff (s.take 64) hsz fuel 63 (by omega)
    rw [n63] at nf
    generalize hr : dw_column_find_non_ff_loop fuel (.str (s.take 64)) (.int 63) = r at h nf
    have lt0 : forall v : AVal, (forall q, Not (v = .int q)) -> aFxLt v (.int 0) = .err "not-fixnum" := by
      intro v hv
      cases v <;> first | rfl | exact absurd rfl (hv _)
    by_cases hi : Exists fun q => r = .int q
    . have hi := hi
      refine hi.elim (fun q hq => ?_)
      subst hq
      rcases nf q rfl with e | e
      . subst e
        have fn : alienInFix61 (-1 : Int) := by unfold alienInFix61 aFxHalf; omega
        have e1 : aTruth (aFxLt (.int (-1)) (.int 0)) = true := by rw [fxLt_int fn fix_zero]; rfl
        simp only [e1, ite_true, guard_pair, AVal.pair.injEq] at h
        rw [<- h.1] at has; exact absurd has (by decide)
      . refine e.elim (fun n en => ?_)
        have eq := en.1
        subst eq
        refine en.2.elim (fun hn hb => ?_)
        have hv : (s.take 64)[n].toNat < 255 := by
          have a := (s.take 64)[n].toNat_lt
          have c : Not ((s.take 64)[n].toNat = 255) := fun w => hb (UInt8.toNat_inj.mp (by simpa using w))
          omega
        rw [max_cut (s.take 64) n hn hsz hv] at h
        simp only [guard_pair, AVal.pair.injEq, AVal.str.injEq] at h
        rw [<- h.2]
        have k2 := raise_above (s.take 64) (s.drop 64) n hn hv
        have k3 := List.take_append_drop 64 s
        generalize s.take 64 ++ s.drop 64 = w at k2 k3
        rw [k3] at k2
        exact k2
    . rw [lt0 r (fun q e => hi (.intro q e))] at h
      have e1 : aTruth (.err "not-fixnum") = true := rfl
      simp only [e1, ite_true, guard_pair, AVal.pair.injEq] at h
      rw [<- h.1] at has; exact absurd has (by decide)

/-! ## Float zones -/

/-- A float zone called empty holds no non-NULL row. -/
theorem flt_zone_nonnull_sound {V : Type} (o : FltOrder V) (rows : List (Option V)) (mn mx : V) (fc nanc : Int)
    (flags : Nat) (h1 : alienInFix61 fc) (h2 : flags < 1152921504606846976) (h3 : alienInFix61 nanc)
    (cover : FltZoneCovers o rows mn mx fc nanc flags)
    (empty : aTruth (dw_column_flt_zone_nonnull_p (.int fc) (.int nanc) (.int (flags : Int))) = false) :
    forall x, Not (Membership.mem rows (some x)) := by
  intro x hx
  rw [nonnull_eval h1 h2 h3, aTruth_aBool, decide_eq_false_iff_not] at empty
  have c := cover.2 x hx
  have r := o.rank_range x
  have hr : o.rank x = 0 \/ o.rank x = 1 \/ o.rank x = 2 \/ o.rank x = 3 := by omega
  rcases hr with h | h | h | h
  . exact empty (.inr (.inr (.inr (c.1 h))))
  . exact empty (.inl (c.2.1 h).1)
  . exact empty (.inr (.inr (.inl (c.2.2.1 h))))
  . exact empty (.inr (.inl (c.2.2.2 h)))

/-- A float zone with no flag, NaN or finite value is called empty, so the test above does reject something. -/
theorem flt_zone_nonnull_exact (fc nanc : Int) (flags : Nat) (h1 : alienInFix61 fc)
    (h2 : flags < 1152921504606846976) (h3 : alienInFix61 nanc) :
    aTruth (dw_column_flt_zone_nonnull_p (.int fc) (.int nanc) (.int (flags : Int))) = true <->
      (0 < fc \/ 0 < nanc \/ Not (flags &&& 16 = 0) \/ Not (flags &&& 32 = 0)) := by
  rw [nonnull_eval h1 h2 h3, aTruth_aBool, decide_eq_true_eq]

/-- The two rank choices bound every non-NULL row, in the total order that puts -Inf first and NaN last. -/
theorem flt_zone_ranks_bound {V : Type} (o : FltOrder V) (rows : List (Option V)) (mn mx : V) (fc nanc : Int)
    (flags : Nat) (h1 : alienInFix61 fc) (h2 : flags < 1152921504606846976) (h3 : alienInFix61 nanc)
    (cover : FltZoneCovers o rows mn mx fc nanc flags) (lo hi : Int)
    (hlo : dw_column_flt_zone_lo_rank (.int fc) (.int (flags : Int)) = .int lo)
    (hhi : dw_column_flt_zone_hi_rank (.int fc) (.int nanc) (.int (flags : Int)) = .int hi) :
    forall x, Membership.mem rows (some x) -> o.cmp (rankVal o lo mn) x <= 0 /\ o.cmp x (rankVal o hi mx) <= 0 := by
  intro x hx
  rw [lo_rank_eval h1 h2] at hlo
  rw [hi_rank_eval h1 h2 h3] at hhi
  have hlo := AVal.int.inj hlo
  have hhi := AVal.int.inj hhi
  have c := cover.2 x hx
  have r := o.rank_range x
  have s0 := o.special_rank 0 (.inl rfl)
  have s2 := o.special_rank 2 (.inr (.inl rfl))
  have s3 := o.special_rank 3 (.inr (.inr rfl))
  have le : forall a b, o.rank a <= o.rank b -> (o.rank a = o.rank b -> Not (o.rank a = 1)) -> o.cmp a b <= 0 := by
    intro a b h k
    by_cases e : o.rank a = o.rank b
    . have := o.rank_eq a b e (k e); omega
    . have := o.rank_lt a b (by omega); omega
  constructor
  . by_cases f32 : flags &&& 32 = 0
    . by_cases f : fc > 0
      . have e : lo = 1 := by simp [f32, f] at hlo; omega
        subst e
        have hm := (cover.1 f).1
        by_cases h1x : o.rank x = 1
        . exact (c.2.1 h1x).2.1
        . have : Not (o.rank x = 0) := fun e => c.1 e f32
          exact le _ _ (by simp only [rankVal, ite_true]; omega) (by simp only [rankVal, ite_true]; omega)
      . by_cases f16 : flags &&& 16 = 0
        . have e : lo = 3 := by simp [f32, f, f16] at hlo; omega
          subst e
          have g0 : Not (o.rank x = 0) := fun e => c.1 e f32
          have g1 : Not (o.rank x = 1) := fun e => f (c.2.1 e).1
          have g2 : Not (o.rank x = 2) := fun e => c.2.2.1 e f16
          exact le _ _ (by simp [rankVal]; omega) (by simp [rankVal]; omega)
        . have e : lo = 2 := by simp [f32, f, f16] at hlo; omega
          subst e
          have g0 : Not (o.rank x = 0) := fun e => c.1 e f32
          have g1 : Not (o.rank x = 1) := fun e => f (c.2.1 e).1
          exact le _ _ (by simp [rankVal]; omega) (by simp [rankVal]; omega)
    . have e : lo = 0 := by simp [f32] at hlo; omega
      subst e
      exact le _ _ (by simp [rankVal]; omega) (by simp [rankVal]; omega)
  . by_cases f : nanc > 0
    . have e : hi = 3 := by simp [f] at hhi; omega
      subst e
      exact le _ _ (by simp [rankVal]; omega) (by simp [rankVal]; omega)
    . have g3 : Not (o.rank x = 3) := fun e => f (c.2.2.2 e)
      by_cases f16 : flags &&& 16 = 0
      . have g2 : Not (o.rank x = 2) := fun e => c.2.2.1 e f16
        by_cases g : fc > 0
        . have e : hi = 1 := by simp [f, f16, g] at hhi; omega
          subst e
          have hm := (cover.1 g).2
          by_cases h1x : o.rank x = 1
          . exact (c.2.1 h1x).2.2
          . exact le _ _ (by simp only [rankVal, ite_true]; omega) (by simp only [rankVal, ite_true]; omega)
        . have e : hi = 0 := by simp [f, f16, g] at hhi; omega
          subst e
          have g1 : Not (o.rank x = 1) := fun e => g (c.2.1 e).1
          exact le _ _ (by simp [rankVal]; omega) (by simp [rankVal]; omega)
      . have e : hi = 2 := by simp [f, f16] at hhi; omega
        subst e
        exact le _ _ (by simp [rankVal]; omega) (by simp [rankVal]; omega)

/-- With bounds lo and hi on its non-NULL rows, a float zone never prunes a stripe that holds a matching row. The four
    signs are the ones `dw-zone-may-match` computes; the last two matter to BETWEEN only. -/
theorem flt_zone_prune_sound {V : Type} (o : FltOrder V) (rows : List (Option V)) (lo hi a b : V)
    (op : DwColumnDwzoneop) (c12 c2 : Int) (h12 : alienInFix61 c12) (h2 : alienInFix61 c2)
    (hop : Not (op = .dw_column_zmisnull))
    (bounds : forall x, Membership.mem rows (some x) -> o.cmp lo x <= 0 /\ o.cmp x hi <= 0)
    (hb : op = .dw_column_zmbetween -> c12 = o.cmp a b /\ c2 = o.cmp lo b)
    (pruned : aTruth (dw_column_flt_zone_keep_p (ofOp op) (.int (o.cmp lo a)) (.int (o.cmp hi a))
      (.int c12) (.int c2)) = false) :
    forall r, Membership.mem rows r -> Not (fltRowMatches o op a b r) := by
  have fx : forall p q, alienInFix61 (o.cmp p q) := fun p q => by
    have := o.cmp_range p q; unfold alienInFix61 aFxHalf; omega
  intro r hr hm
  rw [keep_eval (fx _ _) (fx _ _) h12 h2, aTruth_aBool] at pruned
  cases r with
  | none => exact hop hm
  | some x =>
    have c := bounds x hr
    have t1 := o.cmp_trans lo x a c.1
    have t2 := o.cmp_trans a x hi
    have t3 := o.cmp_trans x lo a
    have t4 := o.cmp_trans a hi x
    have t5 := o.cmp_trans lo x b c.1
    have t6 := o.cmp_trans a x b
    have f1 := o.cmp_anti x a
    have f2 := o.cmp_anti hi a
    have f3 := o.cmp_anti lo x
    have f4 := o.cmp_anti x hi
    have f5 := o.cmp_anti lo a
    have t7 := o.cmp_trans x a lo
    have t8 := o.cmp_trans hi a x
    have t9 := o.cmp_trans a lo x
    have t10 := o.cmp_trans x hi a
    cases op <;> simp [fltRowMatches] at hm pruned
    case dw_column_zmbetween =>
      have e := hb rfl
      rw [e.1, e.2] at pruned
      have s1 := pruned (t6 (by omega) hm.2) (t5 hm.2)
      have s2 := t2 (by omega) c.2
      omega
    all_goals omega

/-- A kept float stripe is one whose bounds admit a match, when the bounds are themselves rows. -/
theorem flt_zone_keep_exact {V : Type} (o : FltOrder V) (lo hi a b : V) (op : DwColumnDwzoneop) (c12 c2 : Int)
    (h12 : alienInFix61 c12) (h2 : alienInFix61 c2) (hop : Not (op = .dw_column_zmisnull)) (ho : o.cmp lo hi <= 0)
    (hb : op = .dw_column_zmbetween -> c12 = o.cmp a b /\ c2 = o.cmp lo b)
    (kept : aTruth (dw_column_flt_zone_keep_p (ofOp op) (.int (o.cmp lo a)) (.int (o.cmp hi a))
      (.int c12) (.int c2)) = true) :
    Exists fun x => o.cmp lo x <= 0 /\ o.cmp x hi <= 0 /\ fltRowMatches o op a b (some x) := by
  have fx : forall p q, alienInFix61 (o.cmp p q) := fun p q => by
    have := o.cmp_range p q; unfold alienInFix61 aFxHalf; omega
  have rl : forall p, o.cmp p p = 0 := fun p => by have := o.cmp_anti p p; omega
  rw [keep_eval (fx _ _) (fx _ _) h12 h2, aTruth_aBool] at kept
  have f1 := o.cmp_anti hi a
  have f2 := o.cmp_anti lo a
  have rlo := rl lo
  have rhi := rl hi
  have ra := rl a
  cases op <;> simp [fltRowMatches] at kept hop |-
  case dw_column_zmeq => exact .intro a (by omega)
  case dw_column_zmne =>
    by_cases h : o.cmp lo a = 0
    . exact .intro hi (.intro ho (.intro (by omega) (by omega)))
    . exact .intro lo (.intro (by omega) (.intro ho h))
  case dw_column_zmlt => exact .intro lo (by omega)
  case dw_column_zmle => exact .intro lo (by omega)
  case dw_column_zmgt => exact .intro hi (by omega)
  case dw_column_zmge => exact .intro hi (by omega)
  case dw_column_zmbetween =>
    have e := hb rfl
    rw [e.1, e.2] at kept
    by_cases h : 0 <= o.cmp lo a
    . exact .intro lo (by omega)
    . exact .intro a (by omega)
  case dw_column_zmisnotnull => exact .intro lo (by omega)

/-! ## Zone span -/

/-- For limits up to 2^59 the span test is exact integer arithmetic: a zone too wide for a fixnum subtraction is never
    reported as narrow. -/
theorem zone_span_exact (mn mx lim : Int) (h1 : alienInFix61 mn) (h2 : alienInFix61 mx) (ho : mn <= mx)
    (l0 : 0 <= lim) (l1 : lim <= 576460752303423488) :
    dw_column_dw_zone_span_below_p (.int mn) (.int mx) (.int lim) = aBool (decide (mx - mn < lim)) := by
  unfold alienInFix61 aFxHalf at h1 h2
  have f1 : alienInFix61 mn := by unfold alienInFix61 aFxHalf; omega
  have f2 : alienInFix61 mx := by unfold alienInFix61 aFxHalf; omega
  have f3 : alienInFix61 lim := by unfold alienInFix61 aFxHalf; omega
  have f4 : alienInFix61 (0 - lim) := by unfold alienInFix61 aFxHalf; omega
  have sub : forall a b, alienInFix61 a -> alienInFix61 b -> aFxSub (.int a) (.int b) = .int (aFxWrap (a - b)) :=
    fun a b ha hb => by
      simp only [aFxSub, aFxSubInt, alien_isFix_of_bounds ha, alien_isFix_of_bounds hb, Bool.and_self, ite_true,
        alien_fxWrap_of_bounds ha, alien_fxWrap_of_bounds hb]
  unfold dw_column_dw_zone_span_below_p
  simp only [aGuard, alien_in61_of_bounds f1, alien_in61_of_bounds f2, alien_in61_of_bounds f3, ite_true,
    sub _ _ f2 f1, sub _ _ fix_zero f3, alien_fxWrap_of_bounds f4, fxGe_int f1 fix_zero, fxLt_int f2 fix_zero,
    fxLt_int f2 f3, fxGt_int f1 f4, fxLt_int (alien_fxWrap_bounds _) f3, aTruth_aBool, truth_and]
  by_cases hs : mn >= 0 \/ mx < 0
  . have fd : alienInFix61 (mx - mn) := by unfold alienInFix61 aFxHalf; omega
    rw [alien_fxWrap_of_bounds fd]
    by_cases h : mn >= 0
    . simp [h]
    . have k : mx < 0 := by omega
      simp [h, k]
  . have h : Not (mn >= 0) := by omega
    have k : Not (mx < 0) := by omega
    simp only [h, k, decide_false, Bool.false_eq_true, ite_false, aTruth_aBool]
    refine congrArg aBool (Bool.eq_iff_iff.mpr ?_)
    simp only [Bool.and_eq_true, decide_eq_true_eq]
    by_cases w : mx < lim /\ mn > 0 - lim
    . have fd : alienInFix61 (mx - mn) := by unfold alienInFix61 aFxHalf; omega
      rw [alien_fxWrap_of_bounds fd]; omega
    . constructor
      . intro e; exact absurd (.intro e.1 e.2.1) w
      . intro e; exact absurd (by omega) w

/-! ## Dropping a proven conjunct -/

/-- When the scan drops an integer check because the zone proves it, every row of the stripe satisfies it. -/
theorem int_zone_full_sound (mn mx nn nl : Int) (h1 : alienInFix61 mn) (h2 : alienInFix61 mx)
    (h3 : alienInFix61 nn) (h4 : alienInFix61 nl) (op : DwColumnDwzoneop) (v1 v2 : DwSchemaDwval)
    (rows : List (Option Int)) (cover : IntZoneCovers rows mn mx nn nl)
    (full : aTruth (dw_column_int_zone_all_match_p (.int mn) (.int mx) (.int nn) (.int nl)
      (ofOp op) (ofVal v1) (ofVal v2)) = true) (other : Int -> Prop) :
    forall r, Membership.mem rows r -> intRowMatches other op v1 v2 r := by
  intro r hr
  rw [all_match_eval h1 h2 h3 h4, aTruth_aBool] at full
  simp only [Bool.and_eq_true, decide_eq_true_eq] at full
  cases r with
  | none => have := cover.2 hr; omega
  | some x =>
    have hc := cover.1 x hr
    have hf := full.2
    cases op <;> cases v1 <;> simp [litI64, intRowMatches, isNull, litInt, intCmp] at hf |- <;> try omega
    cases v2 <;> simp at hf |- <;> omega

end DwZonePruneProofs
