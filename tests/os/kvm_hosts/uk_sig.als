;;; tests/os/kvm_hosts/uk_sig.als -- A SIGALRM handler that counts its hits, for the VMM system-call unit.
;;; The handler is a freestanding leaf, so a signal can land on it at any point without a runtime to enter.

(static-i64 hits 0 :atomic)

;; Counts one SIGALRM, atomically and without a runtime.
(def- on_sigalrm ((sig i64)) -> void
  (static-atomic-xadd! hits 1)
  (return))

(const-ptr-table bodies ((leaf-addr on_sigalrm)))

;; The handler address, for sigaction.
(def w7e_sigalrm_handler () -> i64 (return (table-ref bodies 0)))
;; How many signals the handler counted.
(def w7e_sigalrm_hits () -> i64 (return (static-atomic-load hits)))
