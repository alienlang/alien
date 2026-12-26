;;; tests/ml/fixtures/m13_r67_signals.als -- Async-signal-safe handlers of the R67 lifecycle harness
;;; (m13_bug_swarm_opus_rev2_r67_harness.aln). An Alien function may not run in a signal handler, so these leaves use only
;;; static words and raw system calls. The harness installs them by address (dlsym on the -rdynamic executable).
;;;
;;; Build: --alien-s --target <linux target> --allow-static-mut --allow-syscall --trap-mode inline.

;; What r67_on_fatal reports, in one word so that a handler on any thread reads a matching set: text address in bits 0..47,
;; length in bits 48..56, exit status in bits 57..59.
(static-i64 report 0 :atomic)
(static-i64 chain 0 :atomic)    ; the newest report block; each block starts with the address of the one before it
(static-i64 nr-write 0 :atomic) ; system call numbers of this architecture
(static-i64 nr-exit 0 :atomic)
(static-i64 host-hits 0 :atomic)

;; Sets the system call numbers used by the handlers.
(def r67_sig_init ((write-nr i64) (exit-nr i64)) -> i64
  (static-atomic-store! nr-write write-nr)
  (static-atomic-store! nr-exit exit-nr)
  (return 0))

;; The newest report block, for the next one to point at. Blocks are never freed: a handler may still be reading one.
(def r67_report_last () -> i64
  (return (static-atomic-load chain)))

;; Makes r67_on_fatal report word (layout above), whose text lies in block.
(def r67_sig_report ((block i64) (word i64)) -> i64
  (static-atomic-store! chain block)
  (static-atomic-store! report word)
  (return 0))

;; Fatal handler: writes the report to stdout and ends the process with the report's status.
(def r67_on_fatal ((sig i64)) -> i64
  (let* ((word i64 (static-atomic-load report))
         (p i64 (bit-and word 281474976710655))
         (n i64 (bit-and (shr word 48) 511)))
    (while (> n 0)
      (let ((w i64 (linux-syscall (static-atomic-load nr-write) 1 p n)))
        (if (<= w 0) (break))
        (set! p (+ p w))
        (set! n (- n w))))
    (return (linux-syscall (static-atomic-load nr-exit) (shr word 57)))))

;; The host application's own SIGBUS handler: counts the signal and returns.
(def r67_on_host_bus ((sig i64)) -> i64
  (static-atomic-xadd! host-hits 1)
  (return sig))

;; Signals seen by r67_on_host_bus in this process.
(def r67_host_hits () -> i64
  (return (static-atomic-load host-hits)))

;; ---- Callee-saved register probe (x86-64). The runtime binding starts a C call with a known value in every callee-saved
;; register and an unmapped return address, so the return faults with the registers as the C function left them. Register
;; numbers are 64-bit word indexes of ucontext_t; register i must hold ret-base + i. ----
(static-i64 ret-words 0 :atomic)  ; word indexes of rip, rsp, rax and rdi in bytes 0..3
(static-i64 ret-watch 0 :atomic)  ; bit i: word i is a callee-saved register
(static-i64 ret-base 0 :atomic)
(static-i64 ret-at 0 :atomic)     ; the unmapped return address
(static-i64 ret-resume 0 :atomic) ; address of setcontext(), and of the context that it resumes
(static-i64 ret-ctx 0 :atomic)
(static-i64 ret-damage 0 :atomic) ; bit i: word i was changed
(static-i64 ret-value 0 :atomic)

;; Prepares one probed call.
(def r67_ret_arm ((words i64) (watch i64) (base i64) (at-addr i64) (resume i64) (ctx i64)) -> i64
  (static-atomic-store! ret-words words)
  (static-atomic-store! ret-watch watch)
  (static-atomic-store! ret-base base)
  (static-atomic-store! ret-at at-addr)
  (static-atomic-store! ret-resume resume)
  (static-atomic-store! ret-ctx ctx)
  (static-atomic-store! ret-damage -1)
  (return 0))

;; SIGSEGV handler of the probe: records the damage and the return value, and resumes the caller by making the interrupted
;; context call setcontext(ctx). Any other fault ends the process with status 139.
(def r67_on_return ((sig i64) (info i64) (uc (ptr u64 mut))) -> i64
  (let* ((words i64 (static-atomic-load ret-words)) (rip i64 (bit-and words 255)) (rsp i64 (bit-and (shr words 8) 255))
         (at-addr i64 (static-atomic-load ret-at)) (watch i64 (static-atomic-load ret-watch))
         (base i64 (static-atomic-load ret-base)) (i i64 0) (damage i64 0))
    (if (!= (ptr-load-u64 uc rip) at-addr)
      (return (linux-syscall (static-atomic-load nr-exit) 139)))
    (while (< i 32)
      (if (and (= (bit-and (shr watch i) 1) 1) (!= (ptr-load-u64 uc i) (+ base i)))
        (set! damage (bit-or damage (shl 1 i))))
      (set! i (+ i 1)))
    (static-atomic-store! ret-damage damage)
    (static-atomic-store! ret-value (ptr-load-u64 uc (bit-and (shr words 16) 255)))
    (ptr-put-u64! uc rsp (- (bit-and (ptr-load-u64 uc rsp) -16) 136))
    (ptr-put-u64! uc (shr words 24) (static-atomic-load ret-ctx))
    (ptr-put-u64! uc rip (static-atomic-load ret-resume))
    (return 0)))

;; The damage (-1: the call never returned to the probe) and the return value of the last probed call.
(def r67_ret_damage () -> i64
  (return (static-atomic-load ret-damage)))
(def r67_ret_value () -> i64
  (return (static-atomic-load ret-value)))

;; The entry point that a planted fault of the harness stands in for.
(static-i64 real 0 :atomic)
(def r67_real_set ((p i64)) -> i64
  (static-atomic-store! real p)
  (return 0))
(def r67_real () -> i64
  (return (static-atomic-load real)))
