;;; tests/os/kvm_hosts/k4_trap.als -- The scripted KVM of the K4 host-exit driver.
;;; A seccomp filter turns every ioctl and exit_group into SIGSYS, and the handler here answers the ioctls from a
;;; prepared exit record, then reports the exit code, the timed_out flag and the descriptors still open. One system
;;; call number can instead fail with EPERM. x86-64 only, like the VMM: the filter, the register offsets in
;;; ucontext_t (gregs at 40, so rdi is 104, rsi 112, rdx 136 and rax 144) and si_syscall at 24 in siginfo_t are
;;; that architecture's, and the suite's UAPI asserts pin the KVM record layouts this file writes by offset.

(extern-c c_sigaction ((sig i32) (act i64) (old i64)) -> i32 "sigaction")
(extern-c c_memcpy ((d i64) (s i64) (n i64)) -> i64 "memcpy")
(extern-c c_memfd ((name i64) (flags i32)) -> i32 "memfd_create")
(extern-c c_ftruncate ((fd i32) (n i64)) -> i32 "ftruncate")
(extern-c c_dprintf ((fd i32) (fmt i64) (a i64) (b i64) (c i64)) -> i32 "dprintf" :variadic 2)
(extern-c k_word ((a i64) (off i64)) -> i64 "kvm_host_word")
(extern-c k_word_set ((a i64) (off i64) (v i64)) -> void "kvm_host_word_set")
(extern-c k_u32 ((a i64) (off i64)) -> i64 "kvm_host_u32")
(extern-c k_u32_set ((a i64) (off i64) (v i64)) -> void "kvm_host_u32_set")
(extern-c k_u16_set ((a i64) (off i64) (v i64)) -> void "kvm_host_u16_set")
(extern-c k_byte ((a i64) (off i64)) -> i64 "kvm_host_byte")
(extern-c k_byte_set ((a i64) (off i64) (v i64)) -> void "kvm_host_byte_set")

;; The VMM arenas, the descriptor count at the start, and what KVM_RUN should say next. The exit record is a
;; struct kvm_run of 2352 bytes whose exit_reason (8) the driver leaves at KVM_EXIT_IO (2).
(static-buf state 64 :align 64)
(static-buf next_run 2352 :align 64)
(static-buf act 152 :align 64)
(static-buf filter 56 :align 64)
(static-buf prog 16 :align 16)
(static-data bases (array u64 5) ((static-addr state) (static-addr next_run) (static-addr act) (static-addr filter)
                                  (static-addr prog)) :ro)
(const-cstr s_name "k4")
(const-cstr s_fmt "exit=%d timed_out=%d fds=%d\n")
(const-ptr-table strs ((const-addr s_name) (const-addr s_fmt)))

;; State word i: 0 io, 1 run, 2 descriptors at the start, 3 guest status byte, 4 the mmap size to report.
(def- st ((i i64)) -> i64 (return (k_word (table-ref bases 0) (* i 8))))
;; Stores v in state word i.
(def- st_set ((i i64) (v i64)) -> void (k_word_set (table-ref bases 0) (* i 8) v) (return))

;; Descriptors this process holds, by fcntl F_GETFD (72, 1) over the first 1024.
(def- fds () -> i64
  (let ((i i64 0) (n i64 0))
    (while (< i 1024)
      (if (>= (linux-syscall 72 i 1 0) 0) (set! n (+ n 1)))
      (set! i (+ i 1)))
    (return n)))

;; SIGALRM only has to interrupt the sleep.
(def- on_alarm ((sig i64)) -> void (return))

;; A fresh descriptor of 8192 bytes, as KVM_CREATE_VM and KVM_CREATE_VCPU answer, or -1 when even that fails.
(def- page ((x i64)) -> i64
  (let ((fd i64 (c_memfd (table-ref strs 0) 0)))
    (if (or (< fd 0) (!= (c_ftruncate fd 8192) 0)) (return -1))
    (return fd)))

;; Answers one trapped ioctl. The CPUID answer carries one entry (function 7, ebx SMEP and SMAP), because that
;; is all the host asks about.
(def- kvm ((req i64) (arg i64)) -> i64
  (cond
    ((= req 0xae00) (return 12))
    ((or (= req 0xae01) (= req 0xae41)) (return (call-leaf page 0)))
    ((= req 0xae04) (return (call-leaf st 4)))
    ((= req 0xc008ae05)
     (k_u32_set arg 0 1)
     (k_u32_set arg 8 7)
     (k_u32_set arg 24 (bit-or (shl 1 7) (shl 1 20)))
     (return 0))
    ((= req 0xae80)
     (let ((_m i64 (c_memcpy (call-leaf st 1) (table-ref bases 1) 2352))) (set! _m 0))
     (k_byte_set (call-leaf st 1) 4096 (call-leaf st 3))
     (return 0))
    (else (return 0))))

;; Reports the exit and ends the child. timed_out sits at 200 in the host record, which the suite pins against
;; the generated header before it runs this driver.
(def- report_exit ((code i64)) -> void
  (let ((_d i64 (c_dprintf 2 (table-ref strs 1) code (k_byte (call-leaf st 0) 200) (- (call-leaf fds) (call-leaf st 2))))
        (_e i64 (linux-syscall 60 0)))
    (set! _d _e))
  (return))

;; SIGSYS: reports exit_group, and answers every ioctl from the scripted KVM.
(def- on_trap ((sig i64) (si i64) (ctx i64)) -> void
  (if (= (k_u32 si 24) 231) (call-leaf report_exit (k_word ctx 104)))
  (k_word_set ctx 144 (call-leaf kvm (bit-and (k_word ctx 112) 0xffffffff) (k_word ctx 136)))
  (return))

(const-ptr-table handlers ((leaf-addr on_trap) (leaf-addr on_alarm)))

;; Installs the SIGSYS and SIGALRM handlers and remembers the descriptor count and arenas.
(def k4t_handlers ((io i64) (run i64)) -> i64
  (call-leaf st_set 0 io)
  (call-leaf st_set 1 run)
  (k_u32_set (table-ref bases 1) 8 2)
  (let ((a i64 (table-ref bases 2)) (i i64 0))
    (while (< i 152) (k_byte_set a i 0) (set! i (+ i 1)))
    (k_word_set a 0 (table-ref handlers 0))
    (k_u32_set a 136 4)
    (if (!= (c_sigaction 31 a 0) 0) (return 1))
    (set! i 0)
    (while (< i 152) (k_byte_set a i 0) (set! i (+ i 1)))
    (k_word_set a 0 (table-ref handlers 1))
    (if (!= (c_sigaction 14 a 0) 0) (return 1)))
  (call-leaf st_set 2 (call-leaf fds))
  (return 0))

;; One sock_filter entry: u16 code, u8 jt, u8 jf, u32 k.
(def- insn ((i i64) (code i64) (jt i64) (jf i64) (k i64)) -> void
  (k_word_set (table-ref bases 3) (* i 8)
              (bit-or (bit-or code (shl jt 16)) (bit-or (shl jf 24) (shl (bit-and k 0xffffffff) 32))))
  (return))

;; Installs the filter: deny fails with EPERM (1), ioctl (16) and exit_group (231) trap, the rest runs. 32 loads
;; the call number, 21 compares, 6 returns. Returns 0, or 1 when prctl refuses.
(def k4t_filter ((deny i64)) -> i64
  (call-leaf insn 0 32 0 0 0)
  (call-leaf insn 1 21 0 1 deny)
  (call-leaf insn 2 6 0 0 0x50001)
  (call-leaf insn 3 21 1 0 16)
  (call-leaf insn 4 21 0 1 231)
  (call-leaf insn 5 6 0 0 0x30000)
  (call-leaf insn 6 6 0 0 0x7fff0000)
  (k_u32_set (table-ref bases 4) 0 7)
  (k_word_set (table-ref bases 4) 8 (table-ref bases 3))
  (if (!= (linux-syscall 157 38 1 0 0 0) 0) (return 1))
  (return (if (= (linux-syscall 157 22 2 (table-ref bases 4) 0 0) 0) 0 1)))

;; What KVM_GET_VCPU_MMAP_SIZE and the status byte of the next run should say.
(def k4t_set ((map_size i64) (status i64)) -> void
  (call-leaf st_set 4 map_size)
  (call-leaf st_set 3 status)
  (return))

;; Prepares a one-port OUT exit: direction 1 at 32, size at 33, port 0xe9 at 34, count at 36, payload offset at 40.
(def k4t_io ((size i64) (count i64) (off i64)) -> void
  (let ((r i64 (table-ref bases 1)))
    (k_byte_set r 32 1)
    (k_byte_set r 33 size)
    (k_u16_set r 34 0xe9)
    (k_u32_set r 36 count)
    (k_word_set r 40 off))
  (return))
