;;; tests/db_mobile/c_core/c_hostile_fuzz_entry.als -- The libFuzzer entry of c_hostile_fuzz_suite.aln, which runs one input.
;;;
;;; libFuzzer ignores what its entry returns, so every failure must end the process. An export of a --lib object cannot do that when
;;; the library fails to start, because none of its code runs. This leaf needs no runtime: --trap-mode sym:abort sends its trap to
;;; abort(). c_core_objs.aln has its compiler and linker flags.

(extern-leaf adm_fuzz_one_input ((data i64) (size i64)) -> i64)

;; Aborts unless the input passed: for a failed oracle, a trap, or a library that did not start.
(def adm_fuzz_entry ((data i64) (size i64)) -> i64
  (if (= (call-leaf adm_fuzz_one_input data size) 0)
    (return 0)
    (return (udiv 1 0))))
