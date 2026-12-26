;; Production faults for bench/verify/db/DbPageLayoutProofs.lean.
;; (kind id file needle replacement mode ((claim tactics) ...)); see bench/verify/bound/check-bound-extraction.aln.
(fault "one-slot-past-the-page" "lib/db/pager_wb.aln"
  "(and (fx<= (fx+ start n) (MAXE)) (fx= w4 (layout-word n start)))"
  "(and (fx<= (fx+ start n) 253) (fx= w4 (layout-word n start)))" ""
  (("accepted_slots_stay_in_page"
    "have k : Not (slots_fit_p (AVal.int 252) (AVal.int (64 + 253 * 16 + 268435456 + 4294967296)) = aTrue) := by\n    intro h; have g := claim 252 (64 + 253 * 16 + 268435456 + 4294967296) (by decide) (by decide) h; revert g; decide\n  exact k (by decide +kernel)")))
(fault "free-start-unchecked" "lib/db/pager_wb.aln"
  "(and (fx<= (fx+ start n) (MAXE)) (fx= w4 (layout-word n start)))"
  "(and (fx<= (fx+ start n) (MAXE)) (fx= (fxshr w4 16) (fxshr (layout-word n start) 16)))" ""
  (("accepted_word_is_canonical"
    "have g := claim 1 (64 + 268435456) (by decide) (by decide) (by decide +kernel)\n  revert g; decide")))
(fault "free-start-moved" "lib/db/pager_wb.aln"
  "(fx+ (fx+ (fx+ 64 (fx* (fx+ start n) 16)) (fx* 4096 65536))"
  "(fx+ (fx+ (fx+ 80 (fx* (fx+ start n) 16)) (fx* 4096 65536))" ""
  (("accepted_word_is_canonical"
    "have g := claim 0 (80 + 268435456) (by decide) (by decide) (by decide +kernel)\n  revert g; decide")))
(fault "full-page-refused" "lib/db/pager_wb.aln"
  "(and (fx<= (fx+ start n) (MAXE)) (fx= w4 (layout-word n start)))"
  "(and (fx< (fx+ start n) (MAXE)) (fx= w4 (layout-word n start)))" ""
  (("written_layout_is_accepted"
    "have g := claim 252 0 (by decide) (by decide) (by decide) (64 + 252 * 16 + 268435456) (by decide +kernel)\n  revert g; decide +kernel")))
(control "same-word-other-order" "lib/db/pager_wb.aln"
  "(and (fx<= (fx+ start n) (MAXE)) (fx= w4 (layout-word n start)))"
  "(and (fx<= (fx+ start n) (MAXE)) (fx= (layout-word n start) w4))" ""
  (("accepted_slots_stay_in_page"
    "have k : Not (slots_fit_p (AVal.int 252) (AVal.int (64 + 253 * 16 + 268435456 + 4294967296)) = aTrue) := by\n    intro h; have g := claim 252 (64 + 253 * 16 + 268435456 + 4294967296) (by decide) (by decide) h; revert g; decide\n  exact k (by decide +kernel)")))
