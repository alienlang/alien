;;; Native/AArch64 imports execute the audited standalone object with enforced leaf signatures.
(extern-leaf am_prim_pull_step ((s i64) (e usize) (drag i64)) -> i64)
(extern-leaf am_prim_sheet_anchor ((detent i64) (h i64) (kb i64) (peek i64) (low i64)) -> i64)

;; Independent scalar goldens exercise two imports, including negative and out-of-range detents.
(def am_core_import_checks () -> i64
  (if (!= (call-leaf am_prim_pull_step 0 0 -1) 0) (return 1))
  (if (!= (call-leaf am_prim_pull_step 2 1 0) 8195) (return 2))
  (if (!= (call-leaf am_prim_pull_step 3 3 0) 4) (return 3))
  (if (!= (call-leaf am_prim_sheet_anchor 0 10000 3000 1600 400) 5400) (return 4))
  (if (!= (call-leaf am_prim_sheet_anchor 1 10000 3000 1600 400) 3500) (return 5))
  (if (!= (call-leaf am_prim_sheet_anchor 2 10000 3000 1600 400) 400) (return 6))
  (if (!= (call-leaf am_prim_sheet_anchor -1 10000 3000 1600 400) 10000) (return 7))
  (return 0))
