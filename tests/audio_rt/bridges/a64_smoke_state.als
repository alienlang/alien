;;; tests/audio_rt/bridges/a64_smoke_state.als -- Storage for the SIGPROF frame-pointer sampler.
;;; A signal handler gets no argument of its own, so its SmokeBt record (a64_smoke_s.aln) needs a
;;; link name. adsp_a64_smoke_sigprof in a64_smoke_abi.aln addresses it directly.
;;; Built with --alien-s --hidden --allow-static-mut -O2 --verify-ir by platform_cert_test.aln.

(static-buf smoke_bt_words 48 :align 8 :export)

;; Word `i` of the record: 0 start, 1 end, 2 caller, 3 hits, 4 good chains, 5 bad chains.
(def smoke_bt_word ((i i64)) -> i64
  (return (load-u64 smoke_bt_words (shl i 3))))
