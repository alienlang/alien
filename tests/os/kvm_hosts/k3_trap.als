;;; tests/os/kvm_hosts/k3_trap.als -- Preloaded library that runs the real kvm_md_bench under a seccomp filter.
;;; Without /dev/kvm every ioctl traps into a scripted KVM whose KVM_RUN returns a prepared OUT record or hangs
;;; until a signal, after what the guest's preflight would leave in RAM and SREGS. clock_gettime works T_CLOCK
;;; times; one system call (T_DENY) can fail with EPERM or do nothing, and one ioctl (T_FAIL) with a given errno.
;;; T_RAISE sends SIGALRM when the device is opened and from inside KVM_RUN. CLOCK_MONOTONIC jumps ahead by s
;;; seconds in the k-th KVM_RUN (T_LATE) or after its k-th reading (T_JUMP), while T_KVM leaves the real KVM and
;;; exit_group alone. Otherwise exit_group traps to report the exit code and the descriptors still open. A Linux
;;; arm's process inherits the filter and needs only the handler, which is why the handler goes in before the
;;; program name is even checked. x86-64 only, like the VMM; the suite's UAPI asserts pin the record layouts
;;; this file writes by offset, and it pins G_IDT0, G_IDT1, G_PCPU0, PC_CR4_FEATS and SYS_EXIT against kvm_md.h.

(extern-c c_sigaction ((sig i32) (act i64) (old i64)) -> i32 "sigaction")
(extern-c c_memcpy ((d i64) (s i64) (n i64)) -> i64 "memcpy")
(extern-c c_memset ((d i64) (v i32) (n i64)) -> i64 "memset")
(extern-c c_memfd ((name i64) (flags i32)) -> i32 "memfd_create")
(extern-c c_ftruncate ((fd i32) (n i64)) -> i32 "ftruncate")
(extern-c c_dprintf ((fd i32) (fmt i64) (a i64) (b i64)) -> i32 "dprintf" :variadic 2)
(extern-c c_getenv ((n i64)) -> i64 "getenv")
(extern-c c_atoi ((s i64)) -> i32 "atoi")
(extern-c c_strcmp ((a i64) (b i64)) -> i32 "strcmp")
(extern-c c_strrchr ((s i64) (c i32)) -> i64 "strrchr")
(extern-c c_getauxval ((ty i64)) -> i64 "getauxval")
(extern-c c_clock ((id i32) (ts i64)) -> i32 "clock_gettime")
(extern-c c_nanosleep ((ts i64) (r i64)) -> i32 "nanosleep")
(extern-c c_mmap ((a i64) (n i64) (p i32) (f i32) (fd i32) (o i64)) -> i64 "mmap")
(extern-c c_munmap ((a i64) (n i64)) -> i32 "munmap")
(extern-c c_raise ((sig i32)) -> i32 "raise")
(extern-c c_errno () -> i64 "__errno_location")
(extern-c c_abort () -> void "abort")
(extern-c c_scan2 ((s i64) (fmt i64) (a i64) (b i64)) -> i32 "sscanf" :variadic 2)
(extern-c c_scan6 ((s i64) (fmt i64) (a i64) (b i64) (c i64) (d i64) (e i64) (f i64)) -> i32 "sscanf" :variadic 2)
(extern-c k_word ((a i64) (off i64)) -> i64 "kvm_host_word")
(extern-c k_word_set ((a i64) (off i64) (v i64)) -> void "kvm_host_word_set")
(extern-c k_u32 ((a i64) (off i64)) -> i64 "kvm_host_u32")
(extern-c k_u32_set ((a i64) (off i64) (v i64)) -> void "kvm_host_u32_set")
(extern-c k_u16_set ((a i64) (off i64) (v i64)) -> void "kvm_host_u16_set")
(extern-c k_byte_set ((a i64) (off i64) (v i64)) -> void "kvm_host_byte_set")

(static-buf state 256 :align 64)
(static-buf idt 1024 :align 64)
(static-buf sregs 312 :align 64)
(static-buf msrs 256 :align 64)
(static-buf act 152 :align 64)
(static-buf filter 64 :align 64)
(static-buf prog 16 :align 16)
(static-buf tick 16 :align 16)
(static-data bases (array u64 8) ((static-addr state) (static-addr idt) (static-addr sregs) (static-addr msrs)
                                  (static-addr act) (static-addr filter) (static-addr prog) (static-addr tick)) :ro)
(const-cstr s_bench "kvm_md_bench")
(const-cstr s_name "kvm")
(const-cstr s_fmt "exit=%d fds=%d\n")
(const-cstr s_deny "T_DENY")
(const-cstr s_late "T_LATE")
(const-cstr s_jump "T_JUMP")
(const-cstr s_clock "T_CLOCK")
(const-cstr s_hang "T_HANG")
(const-cstr s_raise "T_RAISE")
(const-cstr s_fail "T_FAIL")
(const-cstr s_io "T_IO")
(const-cstr s_kvm "T_KVM")
(const-cstr s_uu "%u %u")
(const-cstr s_dd "%d %d")
(const-cstr s_xu "%x %u")
(const-cstr s_io_fmt "%u %u %x %u %u %u")
(const-ptr-table strs ((const-addr s_bench) (const-addr s_name) (const-addr s_fmt) (const-addr s_deny)
                       (const-addr s_late) (const-addr s_jump) (const-addr s_clock) (const-addr s_hang)
                       (const-addr s_raise) (const-addr s_fail) (const-addr s_io) (const-addr s_kvm)
                       (const-addr s_uu) (const-addr s_dd) (const-addr s_xu) (const-addr s_io_fmt)))

;; A broken fixture ends here, in a leaf of its own so no table address rides along.
(def- die ((x i64)) -> void (c_abort) (return))

;; State word i. 0 ram, 1 late_at, 2 late_s, 3 jump_at, 4 jump_s, 5 runs, 6 reads, 7 skew, 8 nmsr, 9 descriptors
;; at the start, 10 hang, 11 raises, 12 clocks left, 13 fail_req, 14 fail_err, 15 dir, 16 size, 17 port, 18 count,
;; 19 payload offset, 20 the byte to leave there, 21 deny, 22 deny_err.
(def- st ((i i64)) -> i64 (return (k_word (table-ref bases 0) (* i 8))))
;; Stores v in state word i.
(def- st_set ((i i64) (v i64)) -> void (k_word_set (table-ref bases 0) (* i 8) v) (return))
;; The address of state word i, for sscanf to write into.
(def- st_at ((i i64)) -> i64 (return (+ (table-ref bases 0) (* i 8))))
;; The setting strs[i], or 0.
(def- env ((i i64)) -> i64 (return (c_getenv (table-ref strs i))))

;; Descriptors this process holds, by fcntl F_GETFD (72, 1) over the first 1024.
(def- fds () -> i64
  (let ((i i64 0) (n i64 0))
    (while (< i 1024)
      (if (>= (linux-syscall 72 i 1 0) 0) (set! n (+ n 1)))
      (set! i (+ i 1)))
    (return n)))

;; A descriptor of 12288 bytes for the VM or a vCPU. Anything else is a broken fixture, so it aborts.
(def- page ((x i64)) -> i64
  (let ((fd i64 (c_memfd (table-ref strs 1) 0)))
    (if (or (< fd 0) (!= (c_ftruncate fd 12288) 0)) (call-leaf die 0))
    (return fd)))

;; The scripted clock. It works only as many times as T_CLOCK said, and CLOCK_MONOTONIC (1) carries the skew that
;; T_LATE and T_JUMP add. libc clock_gettime is the vDSO, so reading it here doesn't trap again.
(def- now ((id i64) (ts i64)) -> i64
  (let ((left i64 (call-leaf st 12)))
    (call-leaf st_set 12 (- left 1))
    (if (<= left 0) (return -1))
    (let ((rc i64 (c_clock id ts)))
      (if (= id 1)
        (progn
          (if (= (call-leaf st 6) (call-leaf st 3)) (call-leaf st_set 7 (+ (call-leaf st 7) (call-leaf st 4))))
          (call-leaf st_set 6 (+ (call-leaf st 6) 1))
          (k_word_set ts 0 (+ (k_word ts 0) (call-leaf st 7)))))
      (return rc))))

;; One KVM_RUN. The guest's preflight witness goes back into RAM first (the IDT pages, idt.base and limit in
;; SREGS, and cr4 features 3, 32 vectors and no error at PC_CR4_FEATS), because the host checks it after every run.
(def- run ((fd i64)) -> i64
  (call-leaf st_set 5 (+ (call-leaf st 5) 1))
  (if (= (call-leaf st 5) (call-leaf st 1)) (call-leaf st_set 7 (+ (call-leaf st 7) (call-leaf st 2))))
  (let* ((ram i64 (call-leaf st 0)) (_a i64 (c_memcpy (+ ram 0x6000) (table-ref bases 1) 512))
        (_b i64 (c_memcpy (+ ram 0x7000) (+ (table-ref bases 1) 512) 512)))
    (k_word_set (table-ref bases 2) 208 0x6000)
    (k_u16_set (table-ref bases 2) 216 4095)
    (k_word_set ram (+ 0x9100 0x90) 3)
    (k_word_set ram (+ 0x9100 0x98) 32)
    (k_word_set ram (+ 0x9100 0xa0) 0)
    (while (> (call-leaf st 11) 0)
      (call-leaf st_set 11 (- (call-leaf st 11) 1))
      (let ((_r i64 (c_raise 14))) (set! _r 0)))
    (if (!= (call-leaf st 10) 0)
      (progn (k_word_set (table-ref bases 7) 0 20) (k_word_set (table-ref bases 7) 8 0)
             (let ((_n i64 (c_nanosleep (table-ref bases 7) 0))) (set! _n 0))
             (return -4)))
    (let ((p i64 (c_mmap 0 12288 3 1 fd 0)))
      (k_u32_set p 8 2)
      (k_byte_set p 32 (call-leaf st 15))
      (k_byte_set p 33 (call-leaf st 16))
      (k_u16_set p 34 (call-leaf st 17))
      (k_u32_set p 36 (call-leaf st 18))
      (k_word_set p 40 (call-leaf st 19))
      (if (< (call-leaf st 19) 12288) (k_byte_set p (call-leaf st 19) (call-leaf st 20)))
      (let ((_u i64 (c_munmap p 12288))) (set! _u 0))
      (return 0))))

;; The four CPUID entries the host reads its features from, 40 bytes each behind the count.
(def- cpuid ((c i64)) -> i64
  (let ((_z i64 (c_memset c 0 168)))
    (k_u32_set c 0 4)
    (k_u32_set c 8 1) (k_u32_set c 28 (bit-or (shl 1 26) (shl 1 17)))
    (k_u32_set c 48 7) (k_u32_set c 64 (bit-or (bit-or (shl 1 7) (shl 1 20)) (shl 1 10)))
    (k_u32_set c 88 0xd) (k_u32_set c 100 7)
    (k_u32_set c 128 0x80000001) (k_u32_set c 152 (bit-or (bit-or (shl 1 29) (shl 1 20)) (shl 1 11)))
    (return 0)))

;; KVM_GET_MSRS: every index the host set earlier answers with the data it set.
(def- get_msrs ((m i64)) -> i64
  (let ((i i64 0) (n i64 (k_u32 m 0)))
    (while (< i n)
      (let ((j i64 0))
        (while (and (< j (call-leaf st 8)) (< j 16))
          (if (= (k_u32 (table-ref bases 3) (* j 16)) (k_u32 m (+ 8 (* i 16))))
            (k_word_set m (+ 16 (* i 16)) (k_word (table-ref bases 3) (+ 8 (* j 16)))))
          (set! j (+ j 1))))
      (set! i (+ i 1)))
    (return n)))

;; Answers one trapped ioctl, or the errno T_FAIL asked for.
(def- kvm ((fd i64) (req i64) (arg i64)) -> i64
  (if (= req (call-leaf st 13)) (return (neg (call-leaf st 14))))
  (cond
    ((= req 0xae00)
     (if (> (call-leaf st 11) 0) (let ((_r i64 (c_raise 14))) (set! _r 0)))
     (return 12))
    ((= req 0xae03) (return 1))
    ((= req 0x4020ae46) (call-leaf st_set 0 (k_word arg 24)) (return 0))
    ((= req 0xae41)
     (let ((_a i64 (c_memcpy (table-ref bases 1) (+ (call-leaf st 0) 0x6000) 512))
           (_b i64 (c_memcpy (+ (table-ref bases 1) 512) (+ (call-leaf st 0) 0x7000) 512)))
       (return (call-leaf page 0))))
    ((= req 0xae01) (return (call-leaf page 0)))
    ((= req 0xae04) (return 12288))
    ((= req 0xc008ae05) (return (call-leaf cpuid arg)))
    ((= req 0x8138ae83) (let ((_m i64 (c_memcpy arg (table-ref bases 2) 312))) (return 0)))
    ((= req 0x4138ae84) (let ((_m i64 (c_memcpy (table-ref bases 2) arg 312))) (return 0)))
    ((= req 0x4008ae89)
     (let ((_m i64 (c_memcpy (+ (table-ref bases 3) (* (bit-and (call-leaf st 8) 15) 16)) (+ arg 8) 16)))
       (call-leaf st_set 8 (+ (call-leaf st 8) 1))
       (return 1)))
    ((= req 0xc008ae88) (return (call-leaf get_msrs arg)))
    ((= req 0x8090ae81)
     (let ((_z i64 (c_memset arg 0 144))) (k_word_set arg 0 0x100) (return 0)))
    ((= req 0xaea3) (return 1000000))
    ((= req 0xae80) (return (call-leaf run fd)))
    (else (return 0))))

;; Reports the exit code and descriptor drift, then ends the process for real.
(def- report_exit ((code i64)) -> void
  (let ((_d i64 (c_dprintf 2 (table-ref strs 2) code (- (call-leaf fds) (call-leaf st 9))))
        (_e i64 (linux-syscall 60 code)))
    (set! _d _e))
  (return))

;; SIGSYS. errno is the interrupted program's, so it comes back exactly as it was.
(def- on_trap ((sig i64) (si i64) (ctx i64)) -> void
  (let ((saved i64 (k_u32 (c_errno) 0)))
    (if (= (k_u32 si 24) 231) (call-leaf report_exit (k_word ctx 104)))
    (if (= (k_u32 si 24) 228)
      (k_word_set ctx 144 (call-leaf now (k_word ctx 104) (k_word ctx 112)))
      (k_word_set ctx 144 (call-leaf kvm (k_word ctx 104) (bit-and (k_word ctx 112) 0xffffffff) (k_word ctx 136))))
    (k_u32_set (c_errno) 0 saved))
  (return))

(const-ptr-table handlers ((leaf-addr on_trap)))

;; One sock_filter entry: u16 code, u8 jt, u8 jf, u32 k.
(def- insn ((i i64) (code i64) (jt i64) (jf i64) (k i64)) -> void
  (k_word_set (table-ref bases 5) (* i 8)
              (bit-or (bit-or code (shl jt 16)) (bit-or (shl jf 24) (shl (bit-and k 0xffffffff) 32))))
  (return))

;; Reads one "a b" setting into two state words, aborting on a malformed one so a case can't pass by accident.
(def- pair_env ((i i64) (fmt i64) (a i64) (b i64) (want i64)) -> void
  (let ((v i64 (call-leaf env i)))
    (if (!= v 0)
      (if (< (c_scan2 v (table-ref strs fmt) (call-leaf st_at a) (call-leaf st_at b)) want) (call-leaf die 0))))
  (return))

;; The base name of the program being run, from AT_EXECFN (31).
(def- program ((x i64)) -> i64
  (let* ((p i64 (c_getauxval 31)) (slash i64 (if (= p 0) 0 (c_strrchr p 47))))
    (return (if (= slash 0) p (+ slash 1)))))

;; Runs at load, through the linker's -init. The handler and the descriptor count come first, for every program;
;; only the bench itself then reads its settings and installs the filter.
(def k3t_start () -> void
  ;; jump_at starts past any reading count. It can't start at -1, because sscanf writes only the low
  ;; 32 bits of the word and would leave the rest set.
  (call-leaf st_set 3 4294967295)
  (call-leaf st_set 12 (shl 1 30))
  (call-leaf st_set 15 1) (call-leaf st_set 16 1) (call-leaf st_set 17 0xf4)
  (call-leaf st_set 18 1) (call-leaf st_set 19 4096) (call-leaf st_set 21 4294967295) (call-leaf st_set 22 1)
  (let ((a i64 (table-ref bases 4)) (i i64 0))
    (while (< i 152) (k_byte_set a i 0) (set! i (+ i 1)))
    (k_word_set a 0 (table-ref handlers 0))
    (k_u32_set a 136 (bit-or 4 0x40000000))
    (let ((_s i64 (c_sigaction 31 a 0))) (set! _s 0)))
  (call-leaf st_set 9 (call-leaf fds))
  (if (!= (c_strcmp (call-leaf program 0) (table-ref strs 0)) 0) (return))
  (let ((real i64 (if (= (call-leaf env 11) 0) 0 1)))
    (call-leaf pair_env 3 12 21 22 1)
    (call-leaf pair_env 4 13 1 2 2)
    (call-leaf pair_env 5 13 3 4 2)
    (if (!= (call-leaf env 6) 0) (call-leaf st_set 12 (c_atoi (call-leaf env 6))))
    (if (!= (call-leaf env 7) 0) (call-leaf st_set 10 1))
    (if (!= (call-leaf env 8) 0) (call-leaf st_set 11 (c_atoi (call-leaf env 8))))
    (call-leaf pair_env 9 14 13 14 2)
    (if (!= (call-leaf env 10) 0)
      (if (!= (c_scan6 (call-leaf env 10) (table-ref strs 15) (call-leaf st_at 15) (call-leaf st_at 16)
                       (call-leaf st_at 17) (call-leaf st_at 18) (call-leaf st_at 19) (call-leaf st_at 20)) 6)
        (call-leaf die 0)))
    ;; deny fails with its errno; ioctl (16), clock_gettime (228) and exit_group (231) trap, the first and last
    ;; only when the KVM is scripted. 32 loads the call number, 21 compares, 6 returns.
    (call-leaf insn 0 32 0 0 0)
    (call-leaf insn 1 21 0 1 (call-leaf st 21))
    (call-leaf insn 2 6 0 0 (bit-or 0x50000 (bit-and (call-leaf st 22) 0xffff)))
    (call-leaf insn 3 21 2 0 (if (= real 1) 4294967295 16))
    (call-leaf insn 4 21 1 0 228)
    (call-leaf insn 5 21 0 1 (if (= real 1) 4294967295 231))
    (call-leaf insn 6 6 0 0 0x30000)
    (call-leaf insn 7 6 0 0 0x7fff0000)
    (k_u32_set (table-ref bases 6) 0 8)
    (k_word_set (table-ref bases 6) 8 (table-ref bases 5))
    (if (or (!= (linux-syscall 157 38 1 0 0 0) 0) (!= (linux-syscall 157 22 2 (table-ref bases 6) 0 0) 0))
      (call-leaf die 0)))
  (return))
