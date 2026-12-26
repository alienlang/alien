;; Production faults for bench/verify/dw/DwZonePruneProofs.lean.
;; (kind id file needle replacement mode ((claim tactics) ...)); see bench/verify/bound/check-bound-extraction.aln.
(fault "int-eq-low-edge" "lib/dw/column.aln"
  "(ZmEq (and (<= mn k1) (<= k1 mx)))"
  "(ZmEq (and (< mn k1) (<= k1 mx)))" ""
  (("int_zone_prune_sound"
    "have k : Not (aTruth (dw_column_int_zone_may_match (.int 1) (.int 5) (.int 1) (.int 0) (ofOp .dw_column_zmeq) (ofVal (.dw_schema_dwvali64 1)) (ofVal .dw_schema_dwvalnull)) = false) :=\n    fun q => claim 1 5 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) .dw_column_zmeq (.dw_schema_dwvali64 1) .dw_schema_dwvalnull [some 1] (by simp [IntZoneCovers]) q (fun _ => True) (some 1)\n      (by simp) (by simp [intRowMatches, isNull, litInt, intCmp])\n  exact k (by decide +kernel)")))
(fault "int-eq-high-edge" "lib/dw/column.aln"
  "(ZmEq (and (<= mn k1) (<= k1 mx)))"
  "(ZmEq (and (<= mn k1) (< k1 mx)))" ""
  (("int_zone_prune_sound"
    "exact claim (1) (5) 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) .dw_column_zmeq (.dw_schema_dwvali64 (5)) .dw_schema_dwvalnull [(some (5))] (by simp [IntZoneCovers]) (by rfl) (fun _ => True) (some (5))\n    (by simp) (by simp [intRowMatches, isNull, litInt, intCmp])")))
(fault "int-eq-never-prunes" "lib/dw/column.aln"
  "(ZmEq (and (<= mn k1) (<= k1 mx)))"
  "(ZmEq (<= mn k1))" ""
  (("int_zone_keep_exact"
    "have g := claim (1) (5) 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by omega) .dw_column_zmeq (.dw_schema_dwvali64 (9)) (.dw_schema_dwvali64 (0)) (9) (0) rfl rfl (fun _ => False) (by rfl)\n  simp [intRowMatches, isNull, litInt, intCmp] at g <;> omega")))
(fault "int-ne-one-bound" "lib/dw/column.aln"
  "(ZmNe (not (and (= mn k1) (= mx k1))))"
  "(ZmNe (not (= mn k1)))" ""
  (("int_zone_prune_sound"
    "exact claim (1) (2) 2 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) .dw_column_zmne (.dw_schema_dwvali64 (1)) .dw_schema_dwvalnull [(some (2))] (by simp [IntZoneCovers]) (by rfl) (fun _ => True) (some (2))\n    (by simp) (by simp [intRowMatches, isNull, litInt, intCmp])")))
(fault "int-lt-uses-max" "lib/dw/column.aln"
  "(ZmLt (< mn k1))"
  "(ZmLt (< mx k1))" ""
  (("int_zone_prune_sound"
    "exact claim (1) (5) 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) .dw_column_zmlt (.dw_schema_dwvali64 (3)) .dw_schema_dwvalnull [(some (1))] (by simp [IntZoneCovers]) (by rfl) (fun _ => True) (some (1))\n    (by simp) (by simp [intRowMatches, isNull, litInt, intCmp])")))
(fault "int-le-strict" "lib/dw/column.aln"
  "(ZmLe (<= mn k1))"
  "(ZmLe (< mn k1))" ""
  (("int_zone_prune_sound"
    "exact claim (1) (5) 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) .dw_column_zmle (.dw_schema_dwvali64 (1)) .dw_schema_dwvalnull [(some (1))] (by simp [IntZoneCovers]) (by rfl) (fun _ => True) (some (1))\n    (by simp) (by simp [intRowMatches, isNull, litInt, intCmp])")))
(fault "int-gt-uses-min" "lib/dw/column.aln"
  "(ZmGt (> mx k1))"
  "(ZmGt (> mn k1))" ""
  (("int_zone_prune_sound"
    "exact claim (1) (5) 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) .dw_column_zmgt (.dw_schema_dwvali64 (3)) .dw_schema_dwvalnull [(some (5))] (by simp [IntZoneCovers]) (by rfl) (fun _ => True) (some (5))\n    (by simp) (by simp [intRowMatches, isNull, litInt, intCmp])")))
(fault "int-ge-strict" "lib/dw/column.aln"
  "(ZmGe (>= mx k1))"
  "(ZmGe (> mx k1))" ""
  (("int_zone_prune_sound"
    "exact claim (1) (5) 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) .dw_column_zmge (.dw_schema_dwvali64 (5)) .dw_schema_dwvalnull [(some (5))] (by simp [IntZoneCovers]) (by rfl) (fun _ => True) (some (5))\n    (by simp) (by simp [intRowMatches, isNull, litInt, intCmp])")))
(fault "int-between-low-edge" "lib/dw/column.aln"
  "(and (<= k1 k2) (<= mn k2) (>= mx k1))"
  "(and (<= k1 k2) (< mn k2) (>= mx k1))" ""
  (("int_zone_prune_sound"
    "exact claim (1) (5) 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) .dw_column_zmbetween (.dw_schema_dwvali64 (-3)) (.dw_schema_dwvali64 (1)) [(some (1))] (by simp [IntZoneCovers]) (by rfl) (fun _ => True) (some (1))\n    (by simp) (by simp [intRowMatches, isNull, litInt, intCmp])")))
(fault "int-between-high-edge" "lib/dw/column.aln"
  "(and (<= k1 k2) (<= mn k2) (>= mx k1))"
  "(and (<= k1 k2) (<= mn k2) (> mx k1))" ""
  (("int_zone_prune_sound"
    "exact claim (1) (5) 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) .dw_column_zmbetween (.dw_schema_dwvali64 (5)) (.dw_schema_dwvali64 (9)) [(some (5))] (by simp [IntZoneCovers]) (by rfl) (fun _ => True) (some (5))\n    (by simp) (by simp [intRowMatches, isNull, litInt, intCmp])")))
(fault "int-is-null-one-row" "lib/dw/column.aln"
  "((mn i64) (mx i64) (nn i64) (nc i64) (op DwZoneOp) (v1 s/DwVal) (v2 s/DwVal)) -> bool\n    (match op\n      (ZmIsNull (fx> nc 0))\n      (ZmIsNotNull (fx> nn 0))"
  "((mn i64) (mx i64) (nn i64) (nc i64) (op DwZoneOp) (v1 s/DwVal) (v2 s/DwVal)) -> bool\n    (match op\n      (ZmIsNull (fx> nc 1))\n      (ZmIsNotNull (fx> nn 0))" ""
  (("int_zone_prune_sound"
    "exact claim (0) (0) 0 1 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) .dw_column_zmisnull .dw_schema_dwvalnull .dw_schema_dwvalnull [none] (by simp [IntZoneCovers]) (by rfl) (fun _ => True) none\n    (by simp) (by simp [intRowMatches, isNull, litInt, intCmp])")))
(fault "int-is-not-null-one-row" "lib/dw/column.aln"
  "((mn i64) (mx i64) (nn i64) (nc i64) (op DwZoneOp) (v1 s/DwVal) (v2 s/DwVal)) -> bool\n    (match op\n      (ZmIsNull (fx> nc 0))\n      (ZmIsNotNull (fx> nn 0))"
  "((mn i64) (mx i64) (nn i64) (nc i64) (op DwZoneOp) (v1 s/DwVal) (v2 s/DwVal)) -> bool\n    (match op\n      (ZmIsNull (fx> nc 0))\n      (ZmIsNotNull (fx> nn 1))" ""
  (("int_zone_prune_sound"
    "exact claim (7) (7) 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) .dw_column_zmisnotnull .dw_schema_dwvalnull .dw_schema_dwvalnull [(some (7))] (by simp [IntZoneCovers]) (by rfl) (fun _ => True) (some (7))\n    (by simp) (by simp [intRowMatches, isNull, litInt, intCmp])")))
(fault "int-one-row-is-empty" "lib/dw/column.aln"
  "((fx= nn 0) nil)\n           ((and (not (null k1)) (or (not bt) (zone-int-lit-p v2)))"
  "((fx< nn 2) nil)\n           ((and (not (null k1)) (or (not bt) (zone-int-lit-p v2)))" ""
  (("int_zone_prune_sound"
    "exact claim (7) (7) 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) .dw_column_zmeq (.dw_schema_dwvali64 (7)) .dw_schema_dwvalnull [(some (7))] (by simp [IntZoneCovers]) (by rfl) (fun _ => True) (some (7))\n    (by simp) (by simp [intRowMatches, isNull, litInt, intCmp])")))
(fault "int-i32-literal-read-as-zero" "lib/dw/column.aln"
  "(k1 (match v1 ((s/DwValI64 x) x) ((s/DwValI32 x) x) (_ nil)))"
  "(k1 (match v1 ((s/DwValI64 x) x) ((s/DwValI32 _) 0) (_ nil)))" ""
  (("int_zone_prune_sound"
    "exact claim (1) (5) 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) .dw_column_zmeq (.dw_schema_dwvali32 (3)) .dw_schema_dwvalnull [(some (3))] (by simp [IntZoneCovers]) (by rfl) (fun _ => True) (some (3))\n    (by simp) (by simp [intRowMatches, isNull, litInt, intCmp])")))
(masked "int-foreign-literal-prunes" "lib/dw/column.aln"
  "(t (not (or (s/dw-val-null-p v1) (and bt (s/dw-val-null-p v2)))))"
  "(t nil)" ""
  (("int_zone_prune_sound"
    "exact claim (1) (5) 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) .dw_column_zmeq (.dw_schema_dwvalbool true) .dw_schema_dwvalnull [(some (3))] (by simp [IntZoneCovers]) (by rfl) (fun _ => True) (some (3))\n    (by simp) (by simp [intRowMatches, isNull, litInt, intCmp])")))
(fault "str-eq-high-edge" "lib/dw/column.aln"
  "\n                (ZmEq (and (fx<= c-lo 0) (fx>= c-hi 0)))"
  "\n                (ZmEq (and (fx<= c-lo 0) (fx> c-hi 0)))" ""
  (("str_zone_prune_sound"
    "exact claim [97] [99] 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) 9 true .dw_column_zmeq (.dw_schema_dwvalstr [99]) .dw_schema_dwvalnull (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) [(some ([99]))] (by\n    refine .intro (fun x hx => ?_) (fun h => ?_)\n    . simp at hx; subst hx; decide\n    . simp at h) (by rfl) (fun _ => True) (some ([99]))\n    (by simp) (by simp [strRowMatches, isNull, isStr, sameStrKind, strOf, strCmp] <;> decide)")))
(fault "str-eq-never-prunes" "lib/dw/column.aln"
  "\n                (ZmEq (and (fx<= c-lo 0) (fx>= c-hi 0)))"
  "\n                (ZmEq (fx<= c-lo 0))" ""
  (("str_zone_keep_exact"
    "have g := claim [97] [98] 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) 9 .dw_column_zmeq (.dw_schema_dwvalstr [99]) (.dw_schema_dwvalstr [99]) (by decide) (by rfl) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (fun _ => False) (by rfl)\n  simp [strRowMatches, isNull, isStr, strOf, strCmp] at g\n  exact absurd g (by decide)")))
(fault "str-ne-prunes" "lib/dw/column.aln"
  "(ZmNe t)"
  "(ZmNe nil)" ""
  (("str_zone_prune_sound"
    "exact claim [97] [99] 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) 9 true .dw_column_zmne (.dw_schema_dwvalstr [98]) .dw_schema_dwvalnull (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) [(some ([97]))] (by\n    refine .intro (fun x hx => ?_) (fun h => ?_)\n    . simp at hx; subst hx; decide\n    . simp at h) (by rfl) (fun _ => True) (some ([97]))\n    (by simp) (by simp [strRowMatches, isNull, isStr, sameStrKind, strOf, strCmp] <;> decide)")))
(fault "str-lt-prunes" "lib/dw/column.aln"
  "(ZmNe t)\n                (ZmLt (fx< c-lo 0))"
  "(ZmNe t)\n                (ZmLt (fx< c-lo -1))" ""
  (("str_zone_prune_sound"
    "exact claim [97] [99] 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) 9 true .dw_column_zmlt (.dw_schema_dwvalstr [98]) .dw_schema_dwvalnull (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) [(some ([97]))] (by\n    refine .intro (fun x hx => ?_) (fun h => ?_)\n    . simp at hx; subst hx; decide\n    . simp at h) (by rfl) (fun _ => True) (some ([97]))\n    (by simp) (by simp [strRowMatches, isNull, isStr, sameStrKind, strOf, strCmp] <;> decide)")))
(fault "str-unbounded-prunes" "lib/dw/column.aln"
  "(c-hi (if hm (s/dw-str-cmp mx k1) 1))"
  "(c-hi (if hm (s/dw-str-cmp mx k1) -1))" ""
  (("str_zone_prune_sound"
    "exact claim [97] [] 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) 9 false .dw_column_zmge (.dw_schema_dwvalstr [98]) .dw_schema_dwvalnull (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) [(some ([99]))] (by\n    refine .intro (fun x hx => ?_) (fun h => ?_)\n    . simp at hx; subst hx; decide\n    . simp at h) (by rfl) (fun _ => True) (some ([99]))\n    (by simp) (by simp [strRowMatches, isNull, isStr, sameStrKind, strOf, strCmp] <;> decide)")))
(fault "str-between-high-edge" "lib/dw/column.aln"
  "(fx<= (s/dw-str-cmp mn k2) 0)"
  "(fx< (s/dw-str-cmp mn k2) 0)" ""
  (("str_zone_prune_sound"
    "exact claim [98] [99] 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) 9 true .dw_column_zmbetween (.dw_schema_dwvalstr [97]) (.dw_schema_dwvalstr [98]) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) [(some ([98]))] (by\n    refine .intro (fun x hx => ?_) (fun h => ?_)\n    . simp at hx; subst hx; decide\n    . simp at h) (by rfl) (fun _ => True) (some ([98]))\n    (by simp) (by simp [strRowMatches, isNull, isStr, sameStrKind, strOf, strCmp] <;> decide)")))
(fault "str-is-null-one-row" "lib/dw/column.aln"
  "(hm bool) (nn i64) (nc i64) (op DwZoneOp) (v1 s/DwVal) (v2 s/DwVal)) -> bool\n    (match op\n      (ZmIsNull (fx> nc 0))\n      (ZmIsNotNull (fx> nn 0))"
  "(hm bool) (nn i64) (nc i64) (op DwZoneOp) (v1 s/DwVal) (v2 s/DwVal)) -> bool\n    (match op\n      (ZmIsNull (fx> nc 1))\n      (ZmIsNotNull (fx> nn 0))" ""
  (("str_zone_prune_sound"
    "exact claim [] [] 0 1 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) 9 false .dw_column_zmisnull .dw_schema_dwvalnull .dw_schema_dwvalnull (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) [none] (by\n    refine .intro (fun x hx => ?_) (fun h => ?_)\n    . simp at hx\n    . decide) (by rfl) (fun _ => True) none\n    (by simp) (by simp [strRowMatches, isNull, isStr, sameStrKind, strOf, strCmp] <;> decide)")))
(fault "str-is-not-null-one-row" "lib/dw/column.aln"
  "(hm bool) (nn i64) (nc i64) (op DwZoneOp) (v1 s/DwVal) (v2 s/DwVal)) -> bool\n    (match op\n      (ZmIsNull (fx> nc 0))\n      (ZmIsNotNull (fx> nn 0))"
  "(hm bool) (nn i64) (nc i64) (op DwZoneOp) (v1 s/DwVal) (v2 s/DwVal)) -> bool\n    (match op\n      (ZmIsNull (fx> nc 0))\n      (ZmIsNotNull (fx> nn 1))" ""
  (("str_zone_prune_sound"
    "exact claim [97] [97] 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) 9 true .dw_column_zmisnotnull .dw_schema_dwvalnull .dw_schema_dwvalnull (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) [(some ([97]))] (by\n    refine .intro (fun x hx => ?_) (fun h => ?_)\n    . simp at hx; subst hx; decide\n    . simp at h) (by rfl) (fun _ => True) (some ([97]))\n    (by simp) (by simp [strRowMatches, isNull, isStr, sameStrKind, strOf, strCmp] <;> decide)")))
(masked "str-mixed-kinds-prune" "lib/dw/column.aln"
  "(or (not bt) (zone-str-same-kind-p v1 v2))"
  "(or (not bt) (not (s/dw-val-null-p v2)))" ""
  (("str_zone_prune_sound"
    "exact claim [99] [99] 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) 9 true .dw_column_zmbetween (.dw_schema_dwvalstr [97]) (.dw_schema_dwvalbytes [98]) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) [(some ([99]))] (by\n    refine .intro (fun x hx => ?_) (fun h => ?_)\n    . simp at hx; subst hx; decide\n    . simp at h) (by rfl) (fun _ => True) (some ([99]))\n    (by simp) (by simp [strRowMatches, isNull, isStr, sameStrKind, strOf, strCmp] <;> decide)")))
(fault "str-cmp-ignores-length" "lib/dw/schema.aln"
  "(cond ((fx< al bl) -1) ((fx> al bl) 1) (t 0))"
  "(cond ((fx< al bl) 0) ((fx> al bl) 1) (t 0))" ""
  (("str_cmp_byte_order"
    "refine (claim 9 [97] [97, 98] (by decide) (by decide) (by decide)).elim (fun c h => ?_)\n  have e := AVal.int.inj ((show dw_schema_dw_str_cmp 9 (.str [97]) (.str [97, 98]) = .int 0 by rfl).symm.trans h.1)\n  have k := h.2.1.mpr (by decide)\n  omega")))
(fault "str-lower-bound-raised" "lib/dw/column.aln"
  "(if (fx<= (len st) 64) st (sub st 0 64))"
  "(if (fx<= (len st) 64) st (cat (sub st 0 64) (bytes-byte 255)))" ""
  (("str_zone_min_below"
    "exact absurd (claim (List.replicate 65 97) (List.replicate 64 97 ++ [255]) (by simp) (by rfl)) (by decide)")))
(fault "str-upper-bound-not-raised" "lib/dw/column.aln"
  "(bytes-byte (fx+ (byte pfx idx) 1))"
  "(bytes-byte (byte pfx idx))" ""
  (("str_zone_max_above"
    "exact absurd (claim 70 (List.replicate 65 97) (List.replicate 64 97) aTrue (by simp) (by rfl) rfl) (by decide)")))
(fault "str-upper-bound-wraps" "lib/dw/column.aln"
  "((not (fx= (byte s pos) 255)) pos)"
  "((not (fx= (byte s pos) 254)) pos)" ""
  (("str_zone_max_above"
    "exact absurd (claim 70 (List.replicate 65 255) (List.replicate 63 255 ++ [0]) aTrue (by simp) (by rfl) rfl) (by decide)")))
(fault "flt-eq-high-edge" "lib/dw/column.aln"
  "\n      (ZmEq (and (fx<= c-lo 0) (fx>= c-hi 0)))"
  "\n      (ZmEq (and (fx<= c-lo 0) (fx> c-hi 0)))" ""
  (("flt_zone_prune_sound"
    "exact claim (V := Fin 8) sampleOrder [some 3] 1 3 3 3 .dw_column_zmeq (0) (0) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by decide)\n    (fun x hx => by simp at hx; subst hx; decide) (by first | (intro h; cases h; done) | (intro _; decide)) (by rfl) (some 3) (by simp)\n    (by simp [fltRowMatches] <;> decide)")))
(fault "flt-ne-one-bound" "lib/dw/column.aln"
  "(ZmNe (not (and (fx= c-lo 0) (fx= c-hi 0))))"
  "(ZmNe (not (fx= c-lo 0)))" ""
  (("flt_zone_prune_sound"
    "exact claim (V := Fin 8) sampleOrder [some 3] 1 3 1 1 .dw_column_zmne (0) (0) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by decide)\n    (fun x hx => by simp at hx; subst hx; decide) (by first | (intro h; cases h; done) | (intro _; decide)) (by rfl) (some 3) (by simp)\n    (by simp [fltRowMatches] <;> decide)")))
(fault "flt-lt-never-prunes" "lib/dw/column.aln"
  "(ZmNe (not (and (fx= c-lo 0) (fx= c-hi 0))))\n      (ZmLt (fx< c-lo 0))"
  "(ZmNe (not (and (fx= c-lo 0) (fx= c-hi 0))))\n      (ZmLt (fx<= c-lo 0))" ""
  (("flt_zone_keep_exact"
    "refine (claim (V := Fin 8) sampleOrder 1 3 1 1 .dw_column_zmlt (0) (0) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by decide) (by decide)\n    (by first | (intro h; cases h; done) | (intro _; decide)) (by rfl)).elim (fun x h => ?_)\n  revert h; simp only [fltRowMatches]; revert x; decide")))
(fault "flt-ge-strict" "lib/dw/column.aln"
  "(ZmGe (fx>= c-hi 0))\n      (ZmBetween (and (fx<= c-12 0)"
  "(ZmGe (fx> c-hi 0))\n      (ZmBetween (and (fx<= c-12 0)" ""
  (("flt_zone_prune_sound"
    "exact claim (V := Fin 8) sampleOrder [some 3] 1 3 3 3 .dw_column_zmge (0) (0) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by decide)\n    (fun x hx => by simp at hx; subst hx; decide) (by first | (intro h; cases h; done) | (intro _; decide)) (by rfl) (some 3) (by simp)\n    (by simp [fltRowMatches] <;> decide)")))
(fault "flt-between-low-edge" "lib/dw/column.aln"
  "(ZmBetween (and (fx<= c-12 0) (fx<= c-lo2 0) (fx>= c-hi 0)))"
  "(ZmBetween (and (fx<= c-12 0) (fx< c-lo2 0) (fx>= c-hi 0)))" ""
  (("flt_zone_prune_sound"
    "exact claim (V := Fin 8) sampleOrder [some 2] 2 3 1 2 .dw_column_zmbetween (-1) (0) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by decide)\n    (fun x hx => by simp at hx; subst hx; decide) (by first | (intro h; cases h; done) | (intro _; decide)) (by rfl) (some 2) (by simp)\n    (by simp [fltRowMatches] <;> decide)")))
(fault "flt-low-rank-hides-neg-inf" "lib/dw/column.aln"
  "(cond ((not (fx= (fxand flags (ZM-FLAG-HAS-NEG-INF)) 0)) 0)\n          ((fx> fc 0) 1)"
  "(cond ((fx> fc 0) 1)\n          ((not (fx= (fxand flags (ZM-FLAG-HAS-NEG-INF)) 0)) 0)" ""
  (("flt_zone_ranks_bound"
    "exact absurd (claim (V := Fin 8) sampleOrder [some 0] 2 3 1 0 32 (by unfold alienInFix61 aFxHalf; omega) (by decide) (by unfold alienInFix61 aFxHalf; omega) (by\n    refine .intro (by decide) (fun x hx => ?_)\n    simp at hx; subst hx; decide) 1 1 (by rfl) (by rfl) 0 (by simp)) (by decide)")))
(fault "flt-high-rank-hides-one-nan" "lib/dw/column.aln"
  "(cond ((fx> nanc 0) 3)"
  "(cond ((fx> nanc 1) 3)" ""
  (("flt_zone_ranks_bound"
    "exact absurd (claim (V := Fin 8) sampleOrder [some 7] 2 3 1 1 0 (by unfold alienInFix61 aFxHalf; omega) (by decide) (by unfold alienInFix61 aFxHalf; omega) (by\n    refine .intro (by decide) (fun x hx => ?_)\n    simp at hx; subst hx; decide) 1 1 (by rfl) (by rfl) 7 (by simp)) (by decide)")))
(fault "flt-infinity-only-is-empty" "lib/dw/column.aln"
  "(or (fx> fc 0) (fx> nanc 0) (dw-zone-flt-inf-p flags))"
  "(or (fx> fc 0) (fx> nanc 0))" ""
  (("flt_zone_nonnull_sound"
    "exact claim (V := Fin 8) sampleOrder [some 6] 2 2 0 0 16 (by unfold alienInFix61 aFxHalf; omega) (by decide) (by unfold alienInFix61 aFxHalf; omega) (by\n    refine .intro (by decide) (fun x hx => ?_)\n    simp at hx; subst hx; decide) (by rfl) 6 (by simp)")
   ("flt_zone_nonnull_exact"
    "exact absurd ((claim 0 0 16 (by unfold alienInFix61 aFxHalf; omega) (by decide) (by unfold alienInFix61 aFxHalf; omega)).mpr (by decide)) (by decide)")))
(fault "span-wraps" "lib/dw/column.aln"
  "(if (or (fx>= mn 0) (fx< mx 0))\n      (fx< (fx- mx mn) lim)"
  "(if t\n      (fx< (fx- mx mn) lim)" ""
  (("zone_span_exact"
    "exact absurd (congrArg aTruth (claim (-1152921504606846976) (1152921504606846975) 4096 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by omega) (by omega) (by omega))) (by decide)")))
(fault "span-one-too-wide" "lib/dw/column.aln"
  "(if (or (fx>= mn 0) (fx< mx 0))\n      (fx< (fx- mx mn) lim)"
  "(if (or (fx>= mn 0) (fx< mx 0))\n      (fx<= (fx- mx mn) lim)" ""
  (("zone_span_exact"
    "exact absurd (congrArg aTruth (claim (0) (4096) 4096 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by omega) (by omega) (by omega))) (by decide)")))
(fault "full-match-skips-nulls" "lib/dw/column.aln"
  "(if (and (fx> nn 0) (fx= nl 0))\n      (match m1"
  "(if (fx> nn 0)\n      (match m1" ""
  (("int_zone_full_sound"
    "have g := claim (1) (1) 1 1 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) .dw_column_zmeq (.dw_schema_dwvali64 (1)) .dw_schema_dwvalnull [some 1, none] (by simp [IntZoneCovers]) (by rfl) (fun _ => False) none (by simp)\n  simp [intRowMatches, isNull, litInt, intCmp] at g")))
(fault "full-match-lt-edge" "lib/dw/column.aln"
  "(ZmLt (< mx k1))"
  "(ZmLt (<= mx k1))" ""
  (("int_zone_full_sound"
    "have g := claim (1) (5) 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) .dw_column_zmlt (.dw_schema_dwvali64 (5)) .dw_schema_dwvalnull [some 5] (by simp [IntZoneCovers]) (by rfl) (fun _ => False) (some (5)) (by simp)\n  simp [intRowMatches, isNull, litInt, intCmp] at g")))
(fault "full-match-ne-edge" "lib/dw/column.aln"
  "(ZmNe (or (< mx k1) (> mn k1)))"
  "(ZmNe (or (<= mx k1) (> mn k1)))" ""
  (("int_zone_full_sound"
    "have g := claim (1) (5) 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) .dw_column_zmne (.dw_schema_dwvali64 (5)) .dw_schema_dwvalnull [some 5] (by simp [IntZoneCovers]) (by rfl) (fun _ => False) (some (5)) (by simp)\n  simp [intRowMatches, isNull, litInt, intCmp] at g")))
(fault "full-match-between-one-end" "lib/dw/column.aln"
  "(and (>= mn k1) (<= mx k2))"
  "(>= mn k1)" ""
  (("int_zone_full_sound"
    "have g := claim (1) (5) 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) .dw_column_zmbetween (.dw_schema_dwvali64 (0)) (.dw_schema_dwvali64 (3)) [some 5] (by simp [IntZoneCovers]) (by rfl) (fun _ => False) (some (5)) (by simp)\n  simp [intRowMatches, isNull, litInt, intCmp] at g")))
(control "int-arms-other-order" "lib/dw/column.aln"
  "(ZmLt (< mn k1))\n                (ZmLe (<= mn k1))"
  "(ZmLe (<= mn k1))\n                (ZmLt (< mn k1))" ""
  (("int_zone_prune_sound"
    "have k : Not (aTruth (dw_column_int_zone_may_match (.int 1) (.int 5) (.int 1) (.int 0) (ofOp .dw_column_zmeq) (ofVal (.dw_schema_dwvali64 1)) (ofVal .dw_schema_dwvalnull)) = false) :=\n    fun q => claim 1 5 1 0 (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) .dw_column_zmeq (.dw_schema_dwvali64 1) .dw_schema_dwvalnull [some 1] (by simp [IntZoneCovers]) q (fun _ => True) (some 1)\n      (by simp) (by simp [intRowMatches, isNull, litInt, intCmp])\n  exact k (by decide +kernel)")))
