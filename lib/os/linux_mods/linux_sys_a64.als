;;; lib/os/linux_mods/linux_sys_a64.als -- Linux system calls for AArch64 as C-ABI leaves, without libc.
;;;
;;; Every als_linux_NAME leaf passes 64-bit argument words to the kernel and returns the raw result: a value, or -errno
;;; in -4095..-1. Pointers are plain address words that only the kernel checks. linux_sys_x64.als has the same leaves
;;; with the x86-64 numbers, and linux_sys_ffi.aln has the typed wrappers for Alien callers. The numbers come from
;;; asm-generic/unistd.h. Struct layouts and open(2) flags differ between the two machines; als_linux_arch tells which
;;; one a program runs on.
;;;
;;;   build/alien --alien-s --target aarch64-linux --allow-syscall -O2 --verify-ir \
;;;     --file lib/os/linux_mods/linux_sys_a64.als --out-obj linux_sys_a64.o

;; ELF machine number of this object: 183, EM_AARCH64.
(def als_linux_arch () -> i64
  (return 183))

;; ---- Memory ----

;; Typed view of an address that the caller vouches for.
(def- linux_u64_ptr ((addr i64)) -> (values (ptr u64 mut) i64)
  (return (values addr 0)))

;; Typed view of a byte address that the caller vouches for.
(def- linux_u8_ptr ((addr i64)) -> (values (ptr u8 mut) i64)
  (return (values addr 0)))

;; Loads the 64-bit word at addr + off, which needs no alignment. Traps if that address is 0.
(def als_linux_buf_read_u64 ((addr i64) (off i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf linux_u64_ptr (+ addr off))
    (return (ptr-load-u64 p z))))

;; Stores val at addr + off and returns 0. Traps if that address is 0.
(def als_linux_buf_write_u64 ((addr i64) (off i64) (val i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf linux_u64_ptr (+ addr off))
    (ptr-put-u64! p z val)
    (return 0)))

;; Copies n bytes and returns n: -EINVAL if n is negative, a range wraps or the ranges overlap, -EFAULT for address 0.
(def- linux_copy ((dst i64) (src i64) (n i64)) -> i64
  (if (= n 0) (return 0))
  (if (or (< n 0) (u< (+ dst n) dst) (u< (+ src n) src)) (return -22))
  (if (or (= dst 0) (= src 0)) (return -14))
  (if (and (u< dst (+ src n)) (u< src (+ dst n))) (return -22))
  (let-mv ((d (ptr u64 mut)) (z i64)) (call-leaf linux_u64_ptr dst)
    (let-mv ((s (ptr u64 mut)) (y i64)) (call-leaf linux_u64_ptr src)
      (let-mv ((db (ptr u8 mut)) (x i64)) (call-leaf linux_u8_ptr dst)
        (let-mv ((sb (ptr u8 mut)) (w i64)) (call-leaf linux_u8_ptr src)
          (let* ((words i64 (shr n 3)) (i i64 0) (j i64 (shl words 3)))
            (while (< i words)
              (ptr-put-u64! d i (ptr-load-u64 s i))
              (set! i (+ i 1)))
            (while (< j n)
              (ptr-put-u8! db j (ptr-load-u8 sb j))
              (set! j (+ j 1)))
            (return n)))))))

;; Copies n bytes from foreign memory src, such as a mapping, into the caller's buffer dst.
(def als_linux_buf_copy_from_ptr ((dst i64) (src i64) (n i64)) -> i64
  (return (call-leaf linux_copy dst src n)))

;; Copies n bytes from the caller's buffer src into foreign memory dst, such as a mapping.
(def als_linux_buf_copy_to_ptr ((dst i64) (src i64) (n i64)) -> i64
  (return (call-leaf linux_copy dst src n)))

;; ---- File systems and power ----

;; mount(2).
(def als_linux_mount ((src i64) (target i64) (fstype i64) (flags i64) (data i64)) -> i64
  (return (linux-syscall 40 src target fstype flags data)))

;; umount2(2).
(def als_linux_umount2 ((target i64) (flags i64)) -> i64
  (return (linux-syscall 39 target flags)))

;; sync(2), which always returns 0.
(def als_linux_sync () -> i64
  (return (linux-syscall 81)))

;; reboot(2) with the caller's magic numbers.
(def als_linux_reboot ((magic1 i64) (magic2 i64) (cmd i64) (arg i64)) -> i64
  (return (linux-syscall 142 magic1 magic2 cmd arg)))

;; ---- Processes ----

;; clone(2) as a fork: 0 in the child, its pid in the parent. The child needs a private copy of the caller's stack.
;; Refuse a child stack and CLONE_VM, CLONE_THREAD, CLONE_SETTLS, CLONE_PIDFD, CLONE_PARENT_SETTID,
;; CLONE_CHILD_SETTID and CLONE_CHILD_CLEARTID: this leaf does not supply their arguments or shared state.
;; In a GC'd program, only a single-threaded caller may run runtime code in the child. Otherwise the child must
;; go directly to raw execve with prepared arguments or exit_group, without entering the runtime.
(def als_linux_clone_fork ((flags i64) (child_stack i64)) -> i64
  (if (or (!= child_stack 0) (!= (bit-and flags 0x01391100) 0)) (return -22))
  (return (linux-syscall 220 flags 0 0 0 0)))

;; execve(2). Returns only on failure.
(def als_linux_execve ((path i64) (argv i64) (envp i64)) -> i64
  (return (linux-syscall 221 path argv envp)))

;; wait4(2).
(def als_linux_wait4 ((pid i64) (wstatus i64) (options i64) (rusage i64)) -> i64
  (return (linux-syscall 260 pid wstatus options rusage)))

;; kill(2).
(def als_linux_kill ((pid i64) (sig i64)) -> i64
  (return (linux-syscall 129 pid sig)))

;; exit_group(2). Doesn't return.
(def als_linux_exit_group ((code i64)) -> i64
  (return (linux-syscall 94 code)))

;; getpid(2).
(def als_linux_getpid () -> i64
  (return (linux-syscall 172)))

;; sched_yield(2).
(def als_linux_sched_yield () -> i64
  (return (linux-syscall 124)))

;; ---- Credentials and limits ----

;; setgroups(2).
(def als_linux_setgroups ((size i64) (list_ptr i64)) -> i64
  (return (linux-syscall 159 size list_ptr)))

;; setresgid(2).
(def als_linux_setresgid ((rgid i64) (egid i64) (sgid i64)) -> i64
  (return (linux-syscall 149 rgid egid sgid)))

;; setresuid(2).
(def als_linux_setresuid ((ruid i64) (euid i64) (suid i64)) -> i64
  (return (linux-syscall 147 ruid euid suid)))

;; capset(2).
(def als_linux_capset ((hdr i64) (data i64)) -> i64
  (return (linux-syscall 91 hdr data)))

;; prctl(2).
(def als_linux_prctl ((opt i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64
  (return (linux-syscall 167 opt a2 a3 a4 a5)))

;; prlimit64(2). Either pointer may be 0.
(def als_linux_prlimit64 ((pid i64) (resource i64) (new_ptr i64) (old_ptr i64)) -> i64
  (return (linux-syscall 261 pid resource new_ptr old_ptr)))

;; setrlimit(2) for the calling process, through prlimit64.
(def als_linux_setrlimit ((resource i64) (rlim i64)) -> i64
  (return (linux-syscall 261 0 resource rlim 0)))

;; ---- Descriptors and files ----

;; openat(2).
(def als_linux_openat ((dirfd i64) (path i64) (flags i64) (mode i64)) -> i64
  (return (linux-syscall 56 dirfd path flags mode)))

;; renameat2(2) atomically moves or exchanges two directory entries.
(def als_linux_renameat2 ((olddirfd i64) (oldpath i64) (newdirfd i64) (newpath i64) (flags i64)) -> i64
  (return (linux-syscall 276 olddirfd oldpath newdirfd newpath flags)))

;; close(2). The descriptor is gone even after -EINTR.
(def als_linux_close ((fd i64)) -> i64
  (return (linux-syscall 57 fd)))

;; read(2).
(def als_linux_read ((fd i64) (buf i64) (n i64)) -> i64
  (return (linux-syscall 63 fd buf n)))

;; write(2).
(def als_linux_write ((fd i64) (buf i64) (n i64)) -> i64
  (return (linux-syscall 64 fd buf n)))

;; memfd_create(2) with a NUL-terminated name; MFD_ALLOW_SEALING permits later fcntl seals.
(def als_linux_memfd_create ((name i64) (flags i64)) -> i64
  (return (linux-syscall 279 name flags)))

;; ftruncate(2) with a signed 64-bit length.
(def als_linux_ftruncate ((fd i64) (length i64)) -> i64
  (return (linux-syscall 46 fd length)))

;; lseek(2), returning the new 64-bit offset.
(def als_linux_lseek ((fd i64) (offset i64) (whence i64)) -> i64
  (return (linux-syscall 62 fd offset whence)))

;; fcntl(2) with one command-specific argument word.
(def als_linux_fcntl ((fd i64) (cmd i64) (arg i64)) -> i64
  (return (linux-syscall 25 fd cmd arg)))

;; fstat(2) into the kernel's 128-byte struct stat of this machine.
(def als_linux_fstat ((fd i64) (stat i64)) -> i64
  (return (linux-syscall 80 fd stat)))

;; mkdirat(2).
(def als_linux_mkdirat ((dirfd i64) (path i64) (mode i64)) -> i64
  (return (linux-syscall 34 dirfd path mode)))

;; fsync(2).
(def als_linux_fsync ((fd i64)) -> i64
  (return (linux-syscall 82 fd)))

;; dup3(2).
(def als_linux_dup3 ((oldfd i64) (newfd i64) (flags i64)) -> i64
  (return (linux-syscall 24 oldfd newfd flags)))

;; close_range(2).
(def als_linux_close_range ((first i64) (last i64) (flags i64)) -> i64
  (return (linux-syscall 436 first last flags)))

;; ioctl(2).
(def als_linux_ioctl ((fd i64) (req i64) (arg i64)) -> i64
  (return (linux-syscall 29 fd req arg)))

;; mmap(2): the address, or -errno.
(def als_linux_mmap ((addr i64) (n i64) (prot i64) (flags i64) (fd i64) (off i64)) -> i64
  (return (linux-syscall 222 addr n prot flags fd off)))

;; munmap(2).
(def als_linux_munmap ((addr i64) (n i64)) -> i64
  (return (linux-syscall 215 addr n)))

;; ---- Events and signals ----

;; ppoll(2). The kernel writes the remaining time back to the timespec at ts. 0 for ts waits forever.
(def als_linux_ppoll ((fds i64) (nfds i64) (ts i64) (sigmask i64) (sigsetsize i64)) -> i64
  (return (linux-syscall 73 fds nfds ts sigmask sigsetsize)))

;; poll(2) through ppoll, as AArch64 has no poll. A negative timeout waits forever; a timeout above 2^31 - 1 ms is
;; clamped to 2^31 - 1 ms. A stack buffer can't go to a system call, so a finite timeout maps a page for its timespec
;; and unmaps it again: two more calls, but safe in threads. Frequent callers can use als_linux_ppoll directly.
(def als_linux_poll ((fds i64) (nfds i64) (timeout_ms i64)) -> i64
  (if (< timeout_ms 0) (return (linux-syscall 73 fds nfds 0 0 0)))
  (let* ((ms i64 (if (> timeout_ms 2147483647) 2147483647 timeout_ms))
         (ts i64 (linux-syscall 222 0 4096 3 34 -1 0)))
    (if (and (< ts 0) (>= ts -4095)) (return ts))
    (call-leaf als_linux_buf_write_u64 ts 0 (/ ms 1000))
    (call-leaf als_linux_buf_write_u64 ts 8 (* (mod ms 1000) 1000000))
    (let* ((rc i64 (linux-syscall 73 fds nfds ts 0 0)) (unmapped i64 (linux-syscall 215 ts 4096)))
      (return rc))))

;; signalfd4(2). mask_sz is 8.
(def als_linux_signalfd4 ((fd i64) (mask i64) (mask_sz i64) (flags i64)) -> i64
  (return (linux-syscall 74 fd mask mask_sz flags)))

;; rt_sigprocmask(2). sigsetsize is 8.
(def als_linux_rt_sigprocmask ((how i64) (set_ptr i64) (oldset i64) (sigsetsize i64)) -> i64
  (return (linux-syscall 135 how set_ptr oldset sigsetsize)))

;; ---- Sockets ----

;; socketpair(2).
(def als_linux_socketpair ((domain i64) (type i64) (proto i64) (sv i64)) -> i64
  (return (linux-syscall 199 domain type proto sv)))

;; recvfrom(2).
(def als_linux_recvfrom ((fd i64) (buf i64) (n i64) (flags i64) (src i64) (addrlen i64)) -> i64
  (return (linux-syscall 207 fd buf n flags src addrlen)))

;; sendmsg(2), also with an SCM_RIGHTS control message.
(def als_linux_sendmsg ((fd i64) (msg i64) (flags i64)) -> i64
  (return (linux-syscall 211 fd msg flags)))

;; recvmsg(2), also with an SCM_RIGHTS control message.
(def als_linux_recvmsg ((fd i64) (msg i64) (flags i64)) -> i64
  (return (linux-syscall 212 fd msg flags)))

;; ---- Time and randomness ----

;; clock_gettime(2).
(def als_linux_clock_gettime ((clk i64) (ts i64)) -> i64
  (return (linux-syscall 113 clk ts)))

;; nanosleep(2).
(def als_linux_nanosleep ((req i64) (rem i64)) -> i64
  (return (linux-syscall 101 req rem)))

;; getrandom(2).
(def als_linux_getrandom ((buf i64) (n i64) (flags i64)) -> i64
  (return (linux-syscall 278 buf n flags)))
