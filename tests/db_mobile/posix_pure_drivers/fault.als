;;; Signal handler for the guard-page overscan check, in Typed Alien-S.
;;; A signal handler can't safely enter the GC runtime, so this leaf does the only two things the check
;;; needs: it writes the armed mismatch line and exits. The driver arms it with the target's system call
;;; numbers, because those differ between x86-64 and AArch64 while nothing else here does.

(static-buf pleaf_fault_words 32 :align 8)

;; Record the write and exit system call numbers and the message the handler must print.
(def pleaf_fault_arm ((write_nr i64) (exit_nr i64) (msg c-ptr) (n i64)) -> i64
  (put-u64! pleaf_fault_words 0 write_nr)
  (put-u64! pleaf_fault_words 8 exit_nr)
  (put-u64! pleaf_fault_words 16 msg)
  (put-u64! pleaf_fault_words 24 n)
  (return 0))

;; Write the armed line to stdout and exit 3, or 4 when the write itself fails. The unbounded-scan mutant
;; reaches this by faulting on a page without access, and the gate needs its exact mismatch rather than a
;; signal death.
(def pleaf_fault_handler ((sig i64)) -> i64
  (let ((rc i64 (linux-syscall (load-u64 pleaf_fault_words 0) 1 (load-u64 pleaf_fault_words 16)
                               (load-u64 pleaf_fault_words 24))))
    (return (linux-syscall (load-u64 pleaf_fault_words 8) (if (< rc 0) 4 3)))))
