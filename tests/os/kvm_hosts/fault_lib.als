;;; tests/os/kvm_hosts/fault_lib.als -- Preloaded library that makes one libc call fail, for the OS entry-fault checks.
;;; F_THREAD=1 fails pthread_setspecific in every thread but the main one, F_MMAP=n fails mapping n bytes, and
;;; F_SYM=name hides that symbol. Everything else reaches the real function. x86-64 only, like the VMMs it faults:
;;; mmap forwards through system call 9 and the thread id is system call 186.

(extern-c c_getenv ((n i64)) -> i64 "getenv")
(extern-c c_strcmp ((a i64) (b i64)) -> i32 "strcmp")
(extern-c c_strtol ((s i64) (end i64) (base i32)) -> i64 "strtol")
(extern-c c_dlvsym ((h i64) (n i64) (v i64)) -> i64 "dlvsym")
(extern-c c_errno () -> i64 "__errno_location")
(extern-c c_getpid () -> i32 "getpid")
(extern-c k_u32_set ((a i64) (off i64) (v i64)) -> void "kvm_host_u32_set")
(extern-c k_call2 ((fn i64) (a i64) (b i64)) -> i64 "kvm_host_call2")

(const-cstr s_fsym "F_SYM")
(const-cstr s_fthread "F_THREAD")
(const-cstr s_fmmap "F_MMAP")
(const-cstr s_dlsym "dlsym")
(const-cstr s_setspecific "pthread_setspecific")
(const-cstr s_ver "GLIBC_2.2.5")
(const-ptr-table strs ((const-addr s_fsym) (const-addr s_fthread) (const-addr s_fmmap) (const-addr s_dlsym)
                       (const-addr s_setspecific) (const-addr s_ver)))

;; The next library's function of name strs[i], at the version the C library first shipped it in. -1 is RTLD_NEXT.
(def- next ((i i64)) -> i64 (return (c_dlvsym -1 (table-ref strs i) (table-ref strs 5))))

;; The setting strs[i], or 0.
(def- env ((i i64)) -> i64 (return (c_getenv (table-ref strs i))))

;; Calls the real function strs[i] with two words.
(def- forward ((i i64) (a i64) (b i64)) -> i64 (return (k_call2 (call-leaf next i) a b)))

;; void *dlsym(void *, const char *), hiding F_SYM.
(def dlsym ((h i64) (name i64)) -> i64
  (let ((f i64 (call-leaf env 0)))
    (if (and (!= f 0) (= (c_strcmp f name) 0)) (return 0))
    (return (call-leaf forward 3 h name))))

;; int pthread_setspecific(pthread_key_t, const void *). Under F_THREAD a started thread cannot attach, which
;; the caller sees as ENOMEM (12).
(def pthread_setspecific ((key i64) (v i64)) -> i32
  (if (and (!= (call-leaf env 1) 0) (!= (c_getpid) (linux-syscall 186))) (return 12))
  (return (call-leaf forward 4 key v)))

;; Sets errno and answers MAP_FAILED.
(def- failed ((e i64)) -> i64 (k_u32_set (c_errno) 0 e) (return -1))

;; void *mmap(void *, size_t, int, int, int, off_t). A faulted length fails with ENOMEM; the rest is the kernel's
;; answer, with a negative error turned into errno and MAP_FAILED as libc does.
(def mmap ((a i64) (n i64) (prot i32) (flags i32) (fd i32) (off i64)) -> i64
  (let ((f i64 (call-leaf env 2)) (r i64 0))
    (if (and (!= f 0) (= (c_strtol f 0 10) n))
      (return (call-leaf failed 12)))
    (set! r (linux-syscall 9 a n prot flags fd off))
    (if (and (< r 0) (> r -4096))
      (return (call-leaf failed (neg r))))
    (return r)))
