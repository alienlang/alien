;;; tests/otel/lib_hosts/munmap_trap.als -- Lets a host decide the fate of munmap calls of certain lengths. A seccomp filter turns
;;; them into SIGSYS, and the host's handler reads the arguments of the call and puts a result in their place. x86-64 only: the
;;; filter lets every call of another architecture through, so on AArch64 trap_munmap returns the skip sentinel 77 instead.

(extern-leaf c_calloc "calloc" ((n u64) (size u64)) -> c-ptr)
(extern-leaf c_free "free" ((p c-ptr)) -> void)
(extern-leaf c_sigaction "sigaction" ((sig i32) (act c-ptr) (old c-ptr)) -> i32)
(extern-leaf c_prctl "prctl" ((option i64) (a i64) (b c-ptr) (c i64) (d i64)) -> i32)
(extern-leaf kit_word ((a c-ptr) (off i64)) -> i64)
(extern-leaf kit_word_set ((a c-ptr) (off i64) (v i64)) -> void)
(extern-leaf kit_aarch64 () -> i64)

;; struct sigaction of glibc. Flags are an int, and the bytes behind them are zero here.
(struct-layout Sigaction (handler i64) (mask (array u8 128)) (flags i64) (restorer i64))
;; ucontext_t up to the registers, which are 64-bit words: rdi is number 8, rsi 9 and rax 13.
(struct-layout Ucontext (flags i64) (link i64) (stack (array u8 24)) (gregs (array i64 23)))
;; struct sock_fprog.
(struct-layout Program (count i64) (insns i64))

;; First and second argument of the call that raised SIGSYS, and the result it is going to have.
(def trap_arg0 ((uc c-ptr)) -> i64 (return (call-leaf kit_word uc (+ (offsetof Ucontext gregs) 64))))
(def trap_arg1 ((uc c-ptr)) -> i64 (return (call-leaf kit_word uc (+ (offsetof Ucontext gregs) 72))))
(def trap_result ((uc c-ptr) (v i64)) -> void
  (call-leaf kit_word_set uc (+ (offsetof Ucontext gregs) 104) v)
  (return))

;; Stores one struct sock_filter {u16 code, u8 jt, u8 jf, u32 k} as entry i.
(def- insn ((to c-ptr) (i i64) (code i64) (jt i64) (jf i64) (k i64)) -> void
  (call-leaf kit_word_set to (* i 8) (bit-or (bit-or code (shl jt 16)) (bit-or (shl jf 24) (shl k 32))))
  (return))

;; Writes a filter that traps munmap calls whose length has the low word len0, len1, len2 or len3, and allows everything else. 32 loads
;; a word of struct seccomp_data (0 is the call number, 4 the architecture, 24 the length), 21 compares, and 6 returns
;; SECCOMP_RET_ALLOW or SECCOMP_RET_TRAP. Returns the number of instructions.
(def- write-filter ((to c-ptr) (len0 i64) (len1 i64) (len2 i64) (len3 i64)) -> i64
  (call-leaf insn to 0 32 0 0 4)
  (call-leaf insn to 1 21 1 0 0xc000003e)
  (call-leaf insn to 2 6 0 0 0x7fff0000)
  (call-leaf insn to 3 32 0 0 0)
  (call-leaf insn to 4 21 1 0 11)
  (call-leaf insn to 5 6 0 0 0x7fff0000)
  (call-leaf insn to 6 32 0 0 24)
  (call-leaf insn to 7 21 4 0 len0)
  (call-leaf insn to 8 21 3 0 len1)
  (call-leaf insn to 9 21 2 0 len2)
  (call-leaf insn to 10 21 1 0 len3)
  (call-leaf insn to 11 6 0 0 0x7fff0000)
  (call-leaf insn to 12 6 0 0 0x30000)
  (return 13))

;; Installs handler for SIGSYS (31) with SA_SIGINFO (4). Returns 1 on success.
(def- set-handler ((handler c-ptr)) -> i64
  (let ((act c-ptr (call-leaf c_calloc 1 (sizeof Sigaction))) (rc i64 -1))
    (if (= act 0) (return 0))
    (call-leaf kit_word_set act (offsetof Sigaction handler) handler)
    (call-leaf kit_word_set act (offsetof Sigaction flags) 4)
    (set! rc (call-leaf c_sigaction 31 act 0))
    (call-leaf c_free act)
    (return (if (= rc 0) 1 0))))

;; Traps munmap calls of these four lengths, which may repeat, in this thread and all it starts. Returns 1, 77 on an
;; architecture the x86-64 filter cannot trap (AArch64: it would let everything through), or 0 where the kernel does
;; not allow filters. 38 is PR_SET_NO_NEW_PRIVS, 22 PR_SET_SECCOMP and 2 SECCOMP_MODE_FILTER.
(def trap_munmap ((handler c-ptr) (len0 i64) (len1 i64) (len2 i64) (len3 i64)) -> i64
  (if (= (call-leaf kit_aarch64) 1) (return 77))
  (let ((prog c-ptr 0) (filter c-ptr 0) (ok i64 0))
    (if (= (call-leaf set-handler handler) 0) (return 0))
    (set! prog (call-leaf c_calloc 1 (sizeof Program)))
    (set! filter (call-leaf c_calloc 13 8))
    (if (and (!= prog 0) (!= filter 0))
      (progn
        (call-leaf kit_word_set prog (offsetof Program count) (call-leaf write-filter filter len0 len1 len2 len3))
        (call-leaf kit_word_set prog (offsetof Program insns) filter)
        (if (= (call-leaf c_prctl 38 1 0 0 0) 0)
          (if (= (call-leaf c_prctl 22 2 prog 0 0) 0) (set! ok 1)))))
    (call-leaf c_free prog)
    (call-leaf c_free filter)
    (return ok)))
