;;; Linux LD_PRELOAD RT-safety interposer (`ext/audio_rt/linux/adsp_rt_interpose_s.als`): the libc functions it replaces that
;;; can't be canceled, the choice of what the others call, the lookup of the real symbols, the bootstrap allocator's storage
;;; and the callback hooks that `../native/adsp_gate.h` declares.
;;; `../native/adsp_interpose_s.aln` and `adsp_rt_interpose_leaf_s.aln` decide what a call does, and this module carries it
;;; out. Leaves have no unwind tables, so none may be on the stack where a thread can be canceled: the forced unwinding would
;;; stop there, and neither C++ destructors nor cleanup handlers would run. `adsp_rt_interpose.c` therefore defines every
;;; function that POSIX lets be a cancellation point. It asks the leaf `adsp_ip_<name>` for the function to call and calls that
;;; itself. The C file also holds what Typed Alien-S can't express: thread-local storage in a shared library, the load-time
;;; constructor, variadic definitions, symbols with a leading underscore and the target's <sys/syscall.h> numbers.
;;; Its first lines have the build command. Leaves are hidden unless they say otherwise.
;;;
;;; The wrappers never look behind an address that they only pass on, so those are plain i64 words. A C int keeps its
;;; width. `mremap` is variadic in C, but both Linux ABIs pass its optional argument in the register it would have as a named
;;; one, so it is read there, and only when the flags say that the caller set it.

;; This thread's words: callback depth, and nonzero while it resolves symbols.
(struct-layout Tls (depth i32) (resolving i32))

;; System call numbers, which differ between targets. The C file takes them from the headers.
(struct-layout Host
  (mmap i32) (munmap i32) (mremap i32) (nanosleep i32) (clock_nanosleep i32) (sched_yield i32) (openat i32)
  (close i32) (read i32) (pread64 i32) (write i32) (pwrite64 i32) (writev i32))

;; The real symbols, null until the gate opens. Every replaced function passes its own field's offset to `arrive`, so there
;; is a field for each name that a violation can report, also for `printf` and those after it, which are never called. Only
;; the ones that this module calls have a type.
(struct-layout Real
  (malloc (c-fn ((n i64)) -> i64))
  (calloc (c-fn ((count i64) (size i64)) -> i64))
  (realloc (c-fn ((p i64) (n i64)) -> i64))
  (reallocarray (c-fn ((p i64) (count i64) (size i64)) -> i64))
  (free (c-fn ((p i64)) -> void))
  (posix_memalign (c-fn ((out i64) (align i64) (n i64)) -> i32))
  (aligned_alloc (c-fn ((align i64) (n i64)) -> i64))
  (memalign (c-fn ((align i64) (n i64)) -> i64))
  (valloc (c-fn ((n i64)) -> i64))
  (mmap (c-fn ((p i64) (n i64) (prot i32) (flags i32) (fd i32) (off i64)) -> i64))
  (mmap64 (c-fn ((p i64) (n i64) (prot i32) (flags i32) (fd i32) (off i64)) -> i64))
  (munmap (c-fn ((p i64) (n i64)) -> i32))
  (mremap (c-fn ((p i64) (old i64) (n i64) (flags i32) (to i64)) -> i64))
  (pthread_mutex_lock (c-fn ((m i64)) -> i32))
  (pthread_mutex_trylock (c-fn ((m i64)) -> i32))
  (pthread_mutex_timedlock (c-fn ((m i64) (ts i64)) -> i32))
  (pthread_rwlock_rdlock u64) (pthread_rwlock_wrlock u64) (pthread_rwlock_timedrdlock u64) (pthread_rwlock_timedwrlock u64)
  (pthread_spin_lock (c-fn ((l i64)) -> i32))
  (pthread_cond_wait u64) (pthread_cond_timedwait u64) (sem_wait u64) (sem_timedwait u64) (pthread_join u64) (nanosleep u64)
  (clock_nanosleep u64) (usleep u64) (sleep u64)
  (sched_yield (c-fn () -> i32))
  (poll u64) (__poll_chk u64) (ppoll u64) (__ppoll_chk u64) (select u64) (epoll_wait u64) (pause u64) (open u64)
  (open64 u64) (openat u64) (openat64 u64) (__open_2 u64) (__open64_2 u64) (__openat_2 u64) (__openat64_2 u64) (close u64)
  (read u64) (__read_chk u64) (pread u64) (pread64 u64) (__pread_chk u64) (__pread64_chk u64) (write u64) (pwrite u64)
  (pwrite64 u64) (writev u64) (fopen u64) (fopen64 u64) (fclose u64) (fwrite u64) (fread u64) (__fread_chk u64)
  (fread_unlocked u64) (__fread_unlocked_chk u64) (vfprintf u64) (__vfprintf_chk u64) (vdprintf u64) (__vdprintf_chk u64)
  (puts u64) (fputs u64) (putchar u64) (fputc u64) (putc u64) (_IO_putc u64) (fflush u64) (printf u64) (fprintf u64)
  (dprintf u64) (vprintf u64) (__printf_chk u64) (__fprintf_chk u64) (__vprintf_chk u64) (__dprintf_chk u64))

;; The name of each field above, in the same order.
(const-cstr s_malloc "malloc") (const-cstr s_calloc "calloc") (const-cstr s_realloc "realloc")
(const-cstr s_reallocarray "reallocarray") (const-cstr s_free "free") (const-cstr s_posix_memalign "posix_memalign")
(const-cstr s_aligned_alloc "aligned_alloc") (const-cstr s_memalign "memalign") (const-cstr s_valloc "valloc")
(const-cstr s_mmap "mmap") (const-cstr s_mmap64 "mmap64") (const-cstr s_munmap "munmap")
(const-cstr s_mremap "mremap") (const-cstr s_pthread_mutex_lock "pthread_mutex_lock")
(const-cstr s_pthread_mutex_trylock "pthread_mutex_trylock")
(const-cstr s_pthread_mutex_timedlock "pthread_mutex_timedlock")
(const-cstr s_pthread_rwlock_rdlock "pthread_rwlock_rdlock")
(const-cstr s_pthread_rwlock_wrlock "pthread_rwlock_wrlock")
(const-cstr s_pthread_rwlock_timedrdlock "pthread_rwlock_timedrdlock")
(const-cstr s_pthread_rwlock_timedwrlock "pthread_rwlock_timedwrlock")
(const-cstr s_pthread_spin_lock "pthread_spin_lock") (const-cstr s_pthread_cond_wait "pthread_cond_wait")
(const-cstr s_pthread_cond_timedwait "pthread_cond_timedwait") (const-cstr s_sem_wait "sem_wait")
(const-cstr s_sem_timedwait "sem_timedwait") (const-cstr s_pthread_join "pthread_join")
(const-cstr s_nanosleep "nanosleep") (const-cstr s_clock_nanosleep "clock_nanosleep") (const-cstr s_usleep "usleep")
(const-cstr s_sleep "sleep") (const-cstr s_sched_yield "sched_yield") (const-cstr s_poll "poll")
(const-cstr s__poll_chk "__poll_chk") (const-cstr s_ppoll "ppoll") (const-cstr s__ppoll_chk "__ppoll_chk")
(const-cstr s_select "select") (const-cstr s_epoll_wait "epoll_wait") (const-cstr s_pause "pause")
(const-cstr s_open "open") (const-cstr s_open64 "open64") (const-cstr s_openat "openat")
(const-cstr s_openat64 "openat64") (const-cstr s__open_2 "__open_2") (const-cstr s__open64_2 "__open64_2")
(const-cstr s__openat_2 "__openat_2") (const-cstr s__openat64_2 "__openat64_2") (const-cstr s_close "close")
(const-cstr s_read "read") (const-cstr s__read_chk "__read_chk") (const-cstr s_pread "pread")
(const-cstr s_pread64 "pread64") (const-cstr s__pread_chk "__pread_chk") (const-cstr s__pread64_chk "__pread64_chk")
(const-cstr s_write "write") (const-cstr s_pwrite "pwrite") (const-cstr s_pwrite64 "pwrite64")
(const-cstr s_writev "writev") (const-cstr s_fopen "fopen") (const-cstr s_fopen64 "fopen64")
(const-cstr s_fclose "fclose") (const-cstr s_fwrite "fwrite") (const-cstr s_fread "fread")
(const-cstr s__fread_chk "__fread_chk") (const-cstr s_fread_unlocked "fread_unlocked")
(const-cstr s__fread_unlocked_chk "__fread_unlocked_chk") (const-cstr s_vfprintf "vfprintf")
(const-cstr s__vfprintf_chk "__vfprintf_chk") (const-cstr s_vdprintf "vdprintf")
(const-cstr s__vdprintf_chk "__vdprintf_chk") (const-cstr s_puts "puts") (const-cstr s_fputs "fputs")
(const-cstr s_putchar "putchar") (const-cstr s_fputc "fputc") (const-cstr s_putc "putc")
(const-cstr s_IO_putc "_IO_putc") (const-cstr s_fflush "fflush") (const-cstr s_printf "printf")
(const-cstr s_fprintf "fprintf") (const-cstr s_dprintf "dprintf") (const-cstr s_vprintf "vprintf")
(const-cstr s__printf_chk "__printf_chk") (const-cstr s__fprintf_chk "__fprintf_chk")
(const-cstr s__vprintf_chk "__vprintf_chk") (const-cstr s__dprintf_chk "__dprintf_chk")
(const-ptr-table names
  ((const-addr s_malloc) (const-addr s_calloc) (const-addr s_realloc) (const-addr s_reallocarray) (const-addr s_free)
   (const-addr s_posix_memalign) (const-addr s_aligned_alloc) (const-addr s_memalign) (const-addr s_valloc)
   (const-addr s_mmap) (const-addr s_mmap64) (const-addr s_munmap) (const-addr s_mremap)
   (const-addr s_pthread_mutex_lock) (const-addr s_pthread_mutex_trylock) (const-addr s_pthread_mutex_timedlock)
   (const-addr s_pthread_rwlock_rdlock) (const-addr s_pthread_rwlock_wrlock) (const-addr s_pthread_rwlock_timedrdlock)
   (const-addr s_pthread_rwlock_timedwrlock) (const-addr s_pthread_spin_lock) (const-addr s_pthread_cond_wait)
   (const-addr s_pthread_cond_timedwait) (const-addr s_sem_wait) (const-addr s_sem_timedwait)
   (const-addr s_pthread_join) (const-addr s_nanosleep) (const-addr s_clock_nanosleep) (const-addr s_usleep)
   (const-addr s_sleep) (const-addr s_sched_yield) (const-addr s_poll) (const-addr s__poll_chk) (const-addr s_ppoll)
   (const-addr s__ppoll_chk) (const-addr s_select) (const-addr s_epoll_wait) (const-addr s_pause) (const-addr s_open)
   (const-addr s_open64) (const-addr s_openat) (const-addr s_openat64) (const-addr s__open_2) (const-addr s__open64_2)
   (const-addr s__openat_2) (const-addr s__openat64_2) (const-addr s_close) (const-addr s_read)
   (const-addr s__read_chk) (const-addr s_pread) (const-addr s_pread64) (const-addr s__pread_chk)
   (const-addr s__pread64_chk) (const-addr s_write) (const-addr s_pwrite) (const-addr s_pwrite64)
   (const-addr s_writev) (const-addr s_fopen) (const-addr s_fopen64) (const-addr s_fclose) (const-addr s_fwrite)
   (const-addr s_fread) (const-addr s__fread_chk) (const-addr s_fread_unlocked) (const-addr s__fread_unlocked_chk)
   (const-addr s_vfprintf) (const-addr s__vfprintf_chk) (const-addr s_vdprintf) (const-addr s__vdprintf_chk)
   (const-addr s_puts) (const-addr s_fputs) (const-addr s_putchar) (const-addr s_fputc) (const-addr s_putc)
   (const-addr s_IO_putc) (const-addr s_fflush) (const-addr s_printf) (const-addr s_fprintf) (const-addr s_dprintf)
   (const-addr s_vprintf) (const-addr s__printf_chk) (const-addr s__fprintf_chk) (const-addr s__vprintf_chk)
   (const-addr s__dprintf_chk)))

(extern-object c_host "adsp_ip_host" Host :linker)
(static-buf real_table 672 :align 16)
(static-buf arena 65536 :align 16)
(static-buf cursor 8 :align 8)
(static-buf gate 8 :align 8)
;; Where this module's storage is. The arena's leaves take these addresses as plain words.
(static-data bases (array u64 4) ((static-addr real_table) (static-addr arena) (static-addr cursor) (static-addr gate)) :ro)
;; Where the C file's constants are.
(const-ptr-table links ((link-addr c_host)))

(extern-c c_tls () -> i64 "adsp_ip_tls")
(extern-c c_errno () -> i64 "__errno_location")
(extern-c c_abort () -> void "abort")
(extern-c c_dlsym ((handle i64) (name i64)) -> i64 "dlsym")
(extern-c c_syscall ((nr i64) (a i64) (b i64) (c i64) (d i64) (e i64) (f i64)) -> i64 "syscall" :variadic 1)
(extern-c c_report ((nr i64) (fd i64) (text (slice u8))) -> i64 "syscall" :variadic 1)

(extern-c boot_in_range ((p i64) (lo i64) (cap i64)) -> i64 "adsp_s_ip_boot_in_range")
(extern-c boot_carve ((a i64) (a_len i64) (used i64) (used_len i64) (n i64) (zero i64)) -> i64 "adsp_s_ip_boot_alloc")
(extern-c boot_size ((a i64) (a_len i64) (p i64) (lo i64)) -> i64 "adsp_s_ip_boot_size")
(extern-c copy_u8 ((dst i64) (src i64) (n i64)) -> i64 "adsp_s_ip_copy_u8")
(extern-c mul_ovf ((a i64) (b i64)) -> i64 "adsp_s_ip_mul_ovf")
(extern-c chk_bounds ((count i64) (size i64) (cap i64)) -> i64 "adsp_s_ip_chk_bounds")
(extern-c gate_try ((g i64) (g_len i64)) -> i64 "adsp_s_ip_init_try")
(extern-c gate_open ((g i64) (g_len i64)) -> i64 "adsp_s_ip_init_finish")
(extern-c gate_is_open ((g i64) (g_len i64)) -> i64 "adsp_s_ip_init_is_ready")
(extern-c depth_step ((depth i64) (delta i64)) -> i64 "adsp_s_ip_depth_step")
(extern-c should_trap ((depth i64) (resolving i64)) -> i64 "adsp_s_ip_should_trap")
(extern-c fmt_violation ((out (slice u8 mut)) (name c-ptr)) -> i64 "adsp_s_ip_fmt_violation")

;; The routes: 0 real symbol, 1 arena, 2 no symbol, 3 arena pointer, 4 out of memory, 5 second choice, 6 abort, 7 fallback.
(extern-c alloc_route ((resolving i64) (has_real i64)) -> i64 "adsp_rt_ip_alloc_route")
(extern-c calloc_route ((resolving i64) (has_real i64) (ovf i64)) -> i64 "adsp_rt_ip_calloc_route")
(extern-c realloc_route ((is_boot i64) (resolving i64) (has_real i64) (has_ptr i64)) -> i64 "adsp_rt_ip_realloc_route")
(extern-c array_route ((ovf i64) (is_boot i64) (resolving i64) (has_ptr i64) (has_array i64) (has_realloc i64)) -> i64
  "adsp_rt_ip_reallocarray_route")
(extern-c free_early ((has_ptr i64) (is_boot i64)) -> i64 "adsp_rt_ip_free_early")
(extern-c copy_len ((new_n i64) (old_n i64)) -> i64 "adsp_rt_ip_copy_len")
(extern-c chk_route ((has_chk i64) (in_bounds i64)) -> i64 "adsp_rt_ip_chk_route")
(extern-c chain_route ((has_first i64) (has_second i64)) -> i64 "adsp_rt_ip_chain_route")
(extern-c mremap_fixed ((flags i64) (mask i64)) -> i64 "adsp_rt_ip_mremap_fixed")
(extern-c clock_result ((rc i64) (err i64) (enosys i64)) -> i64 "adsp_rt_ip_clock_nanosleep_result")

;; --- State ---

;; The real symbols.
(def- real_at () -> c-ptr (return (table-ref bases 0)))
(def- real () -> (ptr Real) (return (ptr-cast (call-leaf real_at) (ptr Real))))
;; The target's constants.
(def- host_at () -> c-ptr (return (table-ref links 0)))
(def- host () -> (ptr Host) (return (ptr-cast (call-leaf host_at) (ptr Host))))
;; This thread's words. Leaves ask for them before any other call and keep the address as `mine`, because `--verify-ir` can't
;; tell a later result from a pointer that the earlier call was given.
(def- tls_at () -> c-ptr (return (c_tls)))
(def- tls () -> (ptr Tls mut) (return (ptr-cast (call-leaf tls_at) (ptr Tls mut))))
;; Address of errno.
(def- errno_at () -> c-ptr (return (c_errno)))
;; A system call through libc's own wrapper, which sets errno and returns -1 on failure. The kernel ignores spare arguments.
(def- sys ((nr i64) (a i64) (b i64) (c i64) (d i64) (e i64) (f i64)) -> i64 (return (c_syscall nr a b c d e f)))
;; Set errno and return -1 for a call that has no fallback.
(def- no_symbol () -> i32 (ptr-put-i32! (ptr-cast (call-leaf errno_at) (ptr i32 mut)) 0 38) (return -1))

;; --- Callback scope and symbol lookup ---

;; Report the function whose field is at byte `off`, then abort.
(def- violation ((off i64)) -> void
  (local-buf msg 128)
  (let* ((nr i64 (field-get Host write (call-leaf host))) (n i64 (fmt_violation msg (call-leaf name_at (shr off 3)))))
    (slice-sub text msg 0 n)
    (if (> n 0) (c_report nr 2 text))
    (while (= 0 0) (c_abort))))
;; Name i.
(def- name_at ((i i64)) -> c-ptr (return (table-ref names i)))

;; Refuse the call inside an audio callback, unless this thread is resolving symbols, and return whether it is. The depth
;; drops before the report, so that abort may call libc.
(def- check ((mine (ptr Tls mut)) (off i64)) -> i64
  (let ((busy i64 (field-get Tls resolving mine)))
    (if (!= (should_trap (field-get Tls depth mine) busy) 0) (progn (field-put! Tls depth mine 0) (call-leaf violation off)))
    (return busy)))

;; Nonzero once every symbol is there.
(def- is_open () -> i64 (return (gate_is_open (table-ref bases 3) (len gate))))
;; Look every symbol up behind this library, then open the gate.
(def- resolve () -> void
  (let ((i i64 0))
    (while (< i (len names))
      (put-u64! real_table (* i 8) (c_dlsym -1 (table-ref names i)))
      (set! i (+ i 1))))
  (gate_open (table-ref bases 3) (len gate)))

;; Resolve the symbols once. The mark is up for as long as the gate says "resolving", so a signal handler on the resolving
;; thread takes the arena path instead of waiting for itself. A thread that lost the race drops its mark and waits.
(def- resolve_once ((mine (ptr Tls mut))) -> void
  (field-put! Tls resolving mine 1)
  (let ((turn i64 (gate_try (table-ref bases 3) (len gate))))
    (if (= turn 0) (call-leaf resolve))
    (field-put! Tls resolving mine 0)
    (if (= turn 1)
      (while (= (call-leaf is_open) 0)
        (call-leaf sys (field-get Host sched_yield (call-leaf host)) 0 0 0 0 0 0)))))
;; Make sure that they are, unless this thread is already at it.
(def- ensure_ready ((mine (ptr Tls mut))) -> void
  (if (= (call-leaf is_open) 0) (if (= (field-get Tls resolving mine) 0) (call-leaf resolve_once mine))))

;; What every replaced function but `free` does first: `check` and `ensure_ready` in one leaf, because each saved call counts here.
;; Returns whether this thread is resolving symbols, which only allocators ask and which `resolve_once` leaves as it was.
(def- arrive ((off i64)) -> i64
  (let* ((mine (ptr Tls mut) (ptr-cast (call-leaf tls_at) (ptr Tls mut))) (busy i64 (field-get Tls resolving mine)))
    (if (!= (should_trap (field-get Tls depth mine) busy) 0) (progn (field-put! Tls depth mine 0) (call-leaf violation off)))
    (if (= (call-leaf is_open) 0) (if (= busy 0) (call-leaf resolve_once mine)))
    (return busy)))
;; The same, returning the real symbols.
(def- enter ((off i64)) -> (ptr Real) (call-leaf arrive off) (return (ptr-cast (call-leaf real_at) (ptr Real))))

;; Resolve at load time, from the C file's constructor.
(def adsp_ip_start () -> void (call-leaf ensure_ready (call-leaf tls)))
;; Enter a callback scope on this thread. Scopes nest.
(def adsp_rt_enter_callback () -> void (attrs (visibility default))
  (let ((mine (ptr Tls mut) (call-leaf tls)))
    (call-leaf ensure_ready mine)
    (field-put! Tls depth mine (depth_step (field-get Tls depth mine) 1))))
;; Leave the innermost scope.
(def adsp_rt_leave_callback () -> void (attrs (visibility default))
  (let ((mine (ptr Tls mut) (call-leaf tls))) (field-put! Tls depth mine (depth_step (field-get Tls depth mine) -1))))
;; 1 inside a scope, else 0.
(def adsp_rt_in_callback () -> i32 (attrs (visibility default)) (return (depth_step (field-get Tls depth (call-leaf tls)) 0)))

;; --- Allocations ---

;; Address of the arena.
(def- arena_at () -> i64 (return (table-ref bases 1)))
;; Whether p points into the arena.
(def- is_boot ((p i64)) -> i64 (return (boot_in_range p (call-leaf arena_at) (len arena))))
;; An arena block of n bytes, or null.
(def- boot_alloc ((n i64) (zero i64)) -> i64
  (let ((off i64 (boot_carve (call-leaf arena_at) (len arena) (table-ref bases 2) (len cursor) n zero)))
    (return (if (< off 0) 0 (+ (call-leaf arena_at) off)))))
;; A block from malloc, or from the arena while malloc isn't there.
(def- fresh ((r (ptr Real)) (busy i64) (n i64)) -> i64
  (if (= (alloc_route busy (if (ptr-null? (field-get Real malloc r)) 0 1)) 1) (return (call-leaf boot_alloc n 0)))
  (return (call-fn-ptr (field-get Real malloc r) n)))

;; Allocate.
(def malloc ((n i64)) -> i64 (attrs (visibility default))
  (let ((busy i64 (call-leaf arrive (offsetof Real malloc)))) (return (call-leaf fresh (call-leaf real) busy n))))

;; Allocate zeros.
(def calloc ((count i64) (size i64)) -> i64 (attrs (visibility default))
  (let* ((busy i64 (call-leaf arrive (offsetof Real calloc))) (r (ptr Real) (call-leaf real))
         (route i64 (calloc_route busy (if (ptr-null? (field-get Real calloc r)) 0 1) (mul_ovf count size))))
    (if (= route 0) (return (call-fn-ptr (field-get Real calloc r) count size)))
    (return (if (= route 1) (call-leaf boot_alloc (* count size) 1) 0))))

;; `realloc` after its checks. A block of the arena moves to the heap and is never given back.
(def- resize ((r (ptr Real)) (busy i64) (p i64) (n i64)) -> i64
  (let ((route i64 (realloc_route (call-leaf is_boot p) busy (if (ptr-null? (field-get Real realloc r)) 0 1) p)))
    (if (= route 3)
      (let ((moved i64 (call-leaf fresh r busy n)))
        (if (!= moved 0) (copy_u8 moved p (copy_len n (boot_size (call-leaf arena_at) (len arena) p (call-leaf arena_at)))))
        (return moved)))
    (if (= route 0) (return (call-fn-ptr (field-get Real realloc r) p n)))
    (return (if (= route 1) (call-leaf boot_alloc n 0) 0))))

;; Resize a block.
(def realloc ((p i64) (n i64)) -> i64 (attrs (visibility default))
  (let ((busy i64 (call-leaf arrive (offsetof Real realloc)))) (return (call-leaf resize (call-leaf real) busy p n))))

;; Resize an array. The route has refused a product that overflows before it is used.
(def reallocarray ((p i64) (count i64) (size i64)) -> i64 (attrs (visibility default))
  (let* ((busy i64 (call-leaf arrive (offsetof Real reallocarray))) (r (ptr Real) (call-leaf real))
         (route i64 (array_route (mul_ovf count size) (call-leaf is_boot p) busy p
                                 (if (ptr-null? (field-get Real reallocarray r)) 0 1) (if (ptr-null? (field-get Real realloc r)) 0 1)))
         (total i64 (* count size)))
    (if (= route 4) (progn (ptr-put-i32! (ptr-cast (call-leaf errno_at) (ptr i32 mut)) 0 12) (return 0)))
    (if (= route 3) (return (call-leaf resize r busy p total)))
    (if (= route 0) (return (call-fn-ptr (field-get Real reallocarray r) p count size)))
    (if (= route 5) (return (call-fn-ptr (field-get Real realloc r) p total)))
    (return (if (= route 1) (call-leaf boot_alloc total 0) 0))))

;; Free a block. Null and arena pointers are done before any symbol lookup, because the loader may free one that early.
(def free ((p i64)) -> void (attrs (visibility default))
  (let* ((mine (ptr Tls mut) (call-leaf tls)) (busy i64 (call-leaf check mine (offsetof Real free))))
    (if (!= (free_early p (call-leaf is_boot p)) 0) (return))
    (call-leaf ensure_ready mine)
    (let ((r (ptr Real) (call-leaf real)))
      (if (= (alloc_route busy (if (ptr-null? (field-get Real free r)) 0 1)) 0) (call-fn-ptr (field-get Real free r) p)))))

;; Aligned allocations. libc serves them all, so without its symbol they fail.
(def posix_memalign ((out i64) (align i64) (n i64)) -> i32 (attrs (visibility default))
  (let ((r (ptr Real) (call-leaf enter (offsetof Real posix_memalign))))
    (if (ptr-null? (field-get Real posix_memalign r)) (return 12))
    (return (call-fn-ptr (field-get Real posix_memalign r) out align n))))

;; C11 aligned allocation.
(def aligned_alloc ((align i64) (n i64)) -> i64 (attrs (visibility default))
  (let ((r (ptr Real) (call-leaf enter (offsetof Real aligned_alloc))))
    (if (ptr-null? (field-get Real aligned_alloc r)) (return 0))
    (return (call-fn-ptr (field-get Real aligned_alloc r) align n))))

;; Its older form.
(def memalign ((align i64) (n i64)) -> i64 (attrs (visibility default))
  (let ((r (ptr Real) (call-leaf enter (offsetof Real memalign))))
    (if (ptr-null? (field-get Real memalign r)) (return 0))
    (return (call-fn-ptr (field-get Real memalign r) align n))))

;; Page-aligned allocation.
(def valloc ((n i64)) -> i64 (attrs (visibility default))
  (let ((r (ptr Real) (call-leaf enter (offsetof Real valloc))))
    (if (ptr-null? (field-get Real valloc r)) (return 0))
    (return (call-fn-ptr (field-get Real valloc r) n))))

;; Mappings. The loader maps libraries while symbols resolve, so these fall back to the system call.
(def mmap ((p i64) (n i64) (prot i32) (flags i32) (fd i32) (off i64)) -> i64 (attrs (visibility default))
  (let ((r (ptr Real) (call-leaf enter (offsetof Real mmap))))
    (if (ptr-null? (field-get Real mmap r)) (return (call-leaf sys (field-get Host mmap (call-leaf host)) p n prot flags fd off)))
    (return (call-fn-ptr (field-get Real mmap r) p n prot flags fd off))))

;; mmap under its large-file name.
(def mmap64 ((p i64) (n i64) (prot i32) (flags i32) (fd i32) (off i64)) -> i64 (attrs (visibility default))
  (let ((r (ptr Real) (call-leaf enter (offsetof Real mmap64))))
    (if (ptr-null? (field-get Real mmap64 r)) (return (call-leaf sys (field-get Host mmap (call-leaf host)) p n prot flags fd off)))
    (return (call-fn-ptr (field-get Real mmap64 r) p n prot flags fd off))))

;; Unmap, which the loader needs too.
(def munmap ((p i64) (n i64)) -> i32 (attrs (visibility default))
  (let ((r (ptr Real) (call-leaf enter (offsetof Real munmap))))
    (if (ptr-null? (field-get Real munmap r)) (return (call-leaf sys (field-get Host munmap (call-leaf host)) p n 0 0 0 0)))
    (return (call-fn-ptr (field-get Real munmap r) p n))))

;; Move a mapping. Only MREMAP_FIXED (2) comes with a new address.
(def mremap ((p i64) (old i64) (n i64) (flags i32) (addr i64)) -> i64 (attrs (visibility default))
  (let ((r (ptr Real) (call-leaf enter (offsetof Real mremap))) (to i64 (if (!= (mremap_fixed flags 2) 0) addr 0)))
    (if (ptr-null? (field-get Real mremap r))
      (return (call-leaf sys (field-get Host mremap (call-leaf host)) p old n flags to 0)))
    (return (call-fn-ptr (field-get Real mremap r) p old n flags to))))

;; --- Locks that can't be canceled, and yielding ---

;; Locks report ENOSYS without a libc symbol, since they return the error itself.
(def pthread_mutex_lock ((m i64)) -> i32 (attrs (visibility default))
  (let ((r (ptr Real) (call-leaf enter (offsetof Real pthread_mutex_lock))))
    (if (ptr-null? (field-get Real pthread_mutex_lock r)) (return 38))
    (return (call-fn-ptr (field-get Real pthread_mutex_lock r) m))))

;; Lock a mutex if it is free.
(def pthread_mutex_trylock ((m i64)) -> i32 (attrs (visibility default))
  (let ((r (ptr Real) (call-leaf enter (offsetof Real pthread_mutex_trylock))))
    (if (ptr-null? (field-get Real pthread_mutex_trylock r)) (return 38))
    (return (call-fn-ptr (field-get Real pthread_mutex_trylock r) m))))

;; Lock a mutex before a deadline.
(def pthread_mutex_timedlock ((m i64) (ts i64)) -> i32 (attrs (visibility default))
  (let ((r (ptr Real) (call-leaf enter (offsetof Real pthread_mutex_timedlock))))
    (if (ptr-null? (field-get Real pthread_mutex_timedlock r)) (return 38))
    (return (call-fn-ptr (field-get Real pthread_mutex_timedlock r) m ts))))

;; Take a spin lock.
(def pthread_spin_lock ((l i64)) -> i32 (attrs (visibility default))
  (let ((r (ptr Real) (call-leaf enter (offsetof Real pthread_spin_lock))))
    (if (ptr-null? (field-get Real pthread_spin_lock r)) (return 38))
    (return (call-fn-ptr (field-get Real pthread_spin_lock r) l))))

;; Give up the processor.
(def sched_yield () -> i32 (attrs (visibility default))
  (let ((r (ptr Real) (call-leaf enter (offsetof Real sched_yield))))
    (if (ptr-null? (field-get Real sched_yield r)) (return (call-leaf sys (field-get Host sched_yield (call-leaf host)) 0 0 0 0 0 0)))
    (return (call-fn-ptr (field-get Real sched_yield r)))))

;; --- What the C file calls ---
;; The leaves below run before the call and have returned when it starts. Each returns the address of the function that has
;; the C file's arguments passed on, which is libc's when it is there. Otherwise it is one of these fallbacks. They may
;; have fewer parameters than the call has arguments, because these all travel in registers.

;; Without a system call to use, locks return ENOSYS themselves, a stream is null, items are 0 and the rest is EOF.
(def- no_lock () -> i32 (return 38))
(def- no_items () -> i64 (return 0))
(def- no_output () -> i32 (return -1))
;; Nothing slept, so every second is left over.
(def- no_sleep ((s u32)) -> u32 (return s))

;; The sleeps as system calls. `clock_nanosleep` returns the error, so errno becomes the result.
(def- raw_nanosleep ((req i64) (rem i64)) -> i32 (return (call-leaf sys (field-get Host nanosleep (call-leaf host)) req rem 0 0 0 0)))
(def- raw_clock_nanosleep ((id i32) (flags i32) (req i64) (rem i64)) -> i32
  (let ((rc i64 (call-leaf sys (field-get Host clock_nanosleep (call-leaf host)) id flags req rem 0 0)))
    (return (clock_result rc (ptr-load-i32 (ptr-cast (call-leaf errno_at) (ptr i32)) 0) 38))))

;; The openat system call. A directory of -100 (AT_FDCWD) makes it `open`, and the fortified opens have no mode.
(def- raw_openat ((dir i32) (path i64) (flags i32) (mode u32)) -> i32
  (return (call-leaf sys (field-get Host openat (call-leaf host)) dir path flags mode 0 0)))
(def- raw_open ((path i64) (flags i32) (mode u32)) -> i32 (return (call-leaf raw_openat -100 path flags mode)))
(def- raw_openat_2 ((dir i32) (path i64) (flags i32)) -> i32 (return (call-leaf raw_openat dir path flags 0)))
(def- raw_open_2 ((path i64) (flags i32)) -> i32 (return (call-leaf raw_openat -100 path flags 0)))

;; The other descriptor calls. The large-file names have the same system calls.
(def- raw_close ((fd i32)) -> i32 (return (call-leaf sys (field-get Host close (call-leaf host)) fd 0 0 0 0 0)))
(def- raw_read ((fd i32) (buf i64) (n i64)) -> i64 (return (call-leaf sys (field-get Host read (call-leaf host)) fd buf n 0 0 0)))
(def- raw_pread ((fd i32) (buf i64) (n i64) (off i64)) -> i64
  (return (call-leaf sys (field-get Host pread64 (call-leaf host)) fd buf n off 0 0)))
(def- raw_write ((fd i32) (buf i64) (n i64)) -> i64 (return (call-leaf sys (field-get Host write (call-leaf host)) fd buf n 0 0 0)))
(def- raw_pwrite ((fd i32) (buf i64) (n i64) (off i64)) -> i64
  (return (call-leaf sys (field-get Host pwrite64 (call-leaf host)) fd buf n off 0 0)))
(def- raw_writev ((fd i32) (iov i64) (n i32)) -> i64 (return (call-leaf sys (field-get Host writev (call-leaf host)) fd iov n 0 0 0)))

;; The fallbacks by name, in the order of the table that holds their addresses.
(struct-layout Fallback (no_lock u64) (no_symbol u64) (no_sleep u64) (no_items u64) (no_output u64) (raw_nanosleep u64)
  (raw_clock_nanosleep u64) (raw_open u64) (raw_openat u64) (raw_open_2 u64) (raw_openat_2 u64) (raw_close u64)
  (raw_read u64) (raw_pread u64) (raw_write u64) (raw_pwrite u64) (raw_writev u64))
(const-ptr-table fallbacks
  ((leaf-addr no_lock) (leaf-addr no_symbol) (leaf-addr no_sleep) (leaf-addr no_items)
   (leaf-addr no_output) (leaf-addr raw_nanosleep) (leaf-addr raw_clock_nanosleep) (leaf-addr raw_open)
   (leaf-addr raw_openat) (leaf-addr raw_open_2) (leaf-addr raw_openat_2) (leaf-addr raw_close) (leaf-addr raw_read)
   (leaf-addr raw_pread) (leaf-addr raw_write) (leaf-addr raw_pwrite) (leaf-addr raw_writev)))

;; The symbol in the field at byte `slot`, or null, and the fallback at byte `spare` of its table. They are leaves of their own
;; because `--verify-ir` refuses a leaf that keeps a table's address in a register while it calls `arrive`.
(def- symbol_at ((slot i64)) -> i64 (return (load-u64 real_table slot)))
(def- fallback_at ((spare i64)) -> c-ptr (return (table-ref fallbacks (shr spare 3))))
;; The symbol at `slot` for the function whose name is at `off`, after the check that it may run.
(def- find ((off i64) (slot i64)) -> i64 (call-leaf arrive off) (return (call-leaf symbol_at slot)))
;; The same, or the fallback at `spare`.
(def- pick_as ((off i64) (slot i64) (spare i64)) -> c-ptr
  (let ((f i64 (call-leaf find off slot))) (if (!= f 0) (return f)) (return (call-leaf fallback_at spare))))
;; A function's own symbol, or its fallback.
(def- pick ((off i64) (spare i64)) -> c-ptr (return (call-leaf pick_as off off spare)))
;; A fortified function's checked symbol, or null, after which the C file makes the plain call. Without the symbol, a buffer
;; that is too small aborts here.
(def- pick_chk ((off i64) (count i64) (size i64) (cap i64)) -> c-ptr
  (let* ((f i64 (call-leaf find off off)) (route i64 (chk_route f (chk_bounds count size cap))))
    (if (= route 6) (c_abort))
    (return f)))

;; Locks and waits that return their error.
(def adsp_ip_pthread_rwlock_rdlock () -> c-ptr
  (return (call-leaf pick (offsetof Real pthread_rwlock_rdlock) (offsetof Fallback no_lock))))
(def adsp_ip_pthread_rwlock_wrlock () -> c-ptr
  (return (call-leaf pick (offsetof Real pthread_rwlock_wrlock) (offsetof Fallback no_lock))))
(def adsp_ip_pthread_rwlock_timedrdlock () -> c-ptr
  (return (call-leaf pick (offsetof Real pthread_rwlock_timedrdlock) (offsetof Fallback no_lock))))
(def adsp_ip_pthread_rwlock_timedwrlock () -> c-ptr
  (return (call-leaf pick (offsetof Real pthread_rwlock_timedwrlock) (offsetof Fallback no_lock))))
(def adsp_ip_pthread_cond_wait () -> c-ptr
  (return (call-leaf pick (offsetof Real pthread_cond_wait) (offsetof Fallback no_lock))))
(def adsp_ip_pthread_cond_timedwait () -> c-ptr
  (return (call-leaf pick (offsetof Real pthread_cond_timedwait) (offsetof Fallback no_lock))))
(def adsp_ip_pthread_join () -> c-ptr (return (call-leaf pick (offsetof Real pthread_join) (offsetof Fallback no_lock))))

;; Waits that report ENOSYS through errno.
(def adsp_ip_sem_wait () -> c-ptr (return (call-leaf pick (offsetof Real sem_wait) (offsetof Fallback no_symbol))))
(def adsp_ip_sem_timedwait () -> c-ptr
  (return (call-leaf pick (offsetof Real sem_timedwait) (offsetof Fallback no_symbol))))
(def adsp_ip_usleep () -> c-ptr (return (call-leaf pick (offsetof Real usleep) (offsetof Fallback no_symbol))))
(def adsp_ip_poll () -> c-ptr (return (call-leaf pick (offsetof Real poll) (offsetof Fallback no_symbol))))
(def adsp_ip_ppoll () -> c-ptr (return (call-leaf pick (offsetof Real ppoll) (offsetof Fallback no_symbol))))
(def adsp_ip_select () -> c-ptr (return (call-leaf pick (offsetof Real select) (offsetof Fallback no_symbol))))
(def adsp_ip_epoll_wait () -> c-ptr (return (call-leaf pick (offsetof Real epoll_wait) (offsetof Fallback no_symbol))))
(def adsp_ip_pause () -> c-ptr (return (call-leaf pick (offsetof Real pause) (offsetof Fallback no_symbol))))

;; Sleeps.
(def adsp_ip_nanosleep () -> c-ptr (return (call-leaf pick (offsetof Real nanosleep) (offsetof Fallback raw_nanosleep))))
(def adsp_ip_clock_nanosleep () -> c-ptr
  (return (call-leaf pick (offsetof Real clock_nanosleep) (offsetof Fallback raw_clock_nanosleep))))
(def adsp_ip_sleep () -> c-ptr (return (call-leaf pick (offsetof Real sleep) (offsetof Fallback no_sleep))))

;; Opens.
(def adsp_ip_open () -> c-ptr (return (call-leaf pick (offsetof Real open) (offsetof Fallback raw_open))))
(def adsp_ip_open64 () -> c-ptr (return (call-leaf pick (offsetof Real open64) (offsetof Fallback raw_open))))
(def adsp_ip_openat () -> c-ptr (return (call-leaf pick (offsetof Real openat) (offsetof Fallback raw_openat))))
(def adsp_ip_openat64 () -> c-ptr (return (call-leaf pick (offsetof Real openat64) (offsetof Fallback raw_openat))))
(def adsp_ip___open_2 () -> c-ptr (return (call-leaf pick (offsetof Real __open_2) (offsetof Fallback raw_open_2))))
(def adsp_ip___open64_2 () -> c-ptr (return (call-leaf pick (offsetof Real __open64_2) (offsetof Fallback raw_open_2))))
(def adsp_ip___openat_2 () -> c-ptr (return (call-leaf pick (offsetof Real __openat_2) (offsetof Fallback raw_openat_2))))
(def adsp_ip___openat64_2 () -> c-ptr
  (return (call-leaf pick (offsetof Real __openat64_2) (offsetof Fallback raw_openat_2))))

;; Reads, writes and closing.
(def adsp_ip_close () -> c-ptr (return (call-leaf pick (offsetof Real close) (offsetof Fallback raw_close))))
(def adsp_ip_read () -> c-ptr (return (call-leaf pick (offsetof Real read) (offsetof Fallback raw_read))))
(def adsp_ip_pread () -> c-ptr (return (call-leaf pick (offsetof Real pread) (offsetof Fallback raw_pread))))
(def adsp_ip_pread64 () -> c-ptr (return (call-leaf pick (offsetof Real pread64) (offsetof Fallback raw_pread))))
(def adsp_ip_write () -> c-ptr (return (call-leaf pick (offsetof Real write) (offsetof Fallback raw_write))))
(def adsp_ip_pwrite () -> c-ptr (return (call-leaf pick (offsetof Real pwrite) (offsetof Fallback raw_pwrite))))
(def adsp_ip_pwrite64 () -> c-ptr (return (call-leaf pick (offsetof Real pwrite64) (offsetof Fallback raw_pwrite))))
(def adsp_ip_writev () -> c-ptr (return (call-leaf pick (offsetof Real writev) (offsetof Fallback raw_writev))))

;; Streams.
(def adsp_ip_fopen () -> c-ptr (return (call-leaf pick (offsetof Real fopen) (offsetof Fallback no_items))))
(def adsp_ip_fopen64 () -> c-ptr (return (call-leaf pick (offsetof Real fopen64) (offsetof Fallback no_items))))
(def adsp_ip_fread () -> c-ptr (return (call-leaf pick (offsetof Real fread) (offsetof Fallback no_items))))
(def adsp_ip_fwrite () -> c-ptr (return (call-leaf pick (offsetof Real fwrite) (offsetof Fallback no_items))))
(def adsp_ip_fclose () -> c-ptr (return (call-leaf pick (offsetof Real fclose) (offsetof Fallback no_output))))
(def adsp_ip_fflush () -> c-ptr (return (call-leaf pick (offsetof Real fflush) (offsetof Fallback no_output))))
(def adsp_ip_puts () -> c-ptr (return (call-leaf pick (offsetof Real puts) (offsetof Fallback no_output))))
(def adsp_ip_fputs () -> c-ptr (return (call-leaf pick (offsetof Real fputs) (offsetof Fallback no_output))))
(def adsp_ip_putchar () -> c-ptr (return (call-leaf pick (offsetof Real putchar) (offsetof Fallback no_output))))
(def adsp_ip_fputc () -> c-ptr (return (call-leaf pick (offsetof Real fputc) (offsetof Fallback no_output))))
(def adsp_ip_putc () -> c-ptr (return (call-leaf pick (offsetof Real putc) (offsetof Fallback no_output))))
(def adsp_ip_io_putc () -> c-ptr (return (call-leaf pick (offsetof Real _IO_putc) (offsetof Fallback no_output))))

;; fread_unlocked, from the best symbol there is.
(def adsp_ip_fread_unlocked () -> c-ptr
  (let* ((f i64 (call-leaf find (offsetof Real fread_unlocked) (offsetof Real fread_unlocked)))
         (locked i64 (call-leaf symbol_at (offsetof Real fread))) (route i64 (chain_route f locked)))
    (if (= route 2) (return (call-leaf fallback_at (offsetof Fallback no_items))))
    (return (if (= route 5) locked f))))

;; Fortified reads and polls: `count` items of `size` bytes into a buffer of `cap` bytes.
(def adsp_ip___poll_chk ((count i64) (size i64) (cap i64)) -> c-ptr
  (return (call-leaf pick_chk (offsetof Real __poll_chk) count size cap)))
(def adsp_ip___ppoll_chk ((count i64) (size i64) (cap i64)) -> c-ptr
  (return (call-leaf pick_chk (offsetof Real __ppoll_chk) count size cap)))
(def adsp_ip___read_chk ((count i64) (size i64) (cap i64)) -> c-ptr
  (return (call-leaf pick_chk (offsetof Real __read_chk) count size cap)))
(def adsp_ip___pread_chk ((count i64) (size i64) (cap i64)) -> c-ptr
  (return (call-leaf pick_chk (offsetof Real __pread_chk) count size cap)))
(def adsp_ip___pread64_chk ((count i64) (size i64) (cap i64)) -> c-ptr
  (return (call-leaf pick_chk (offsetof Real __pread64_chk) count size cap)))
(def adsp_ip___fread_chk ((count i64) (size i64) (cap i64)) -> c-ptr
  (return (call-leaf pick_chk (offsetof Real __fread_chk) count size cap)))
(def adsp_ip___fread_unlocked_chk ((count i64) (size i64) (cap i64)) -> c-ptr
  (return (call-leaf pick_chk (offsetof Real __fread_unlocked_chk) count size cap)))

;; Formatted output. Each function hands its arguments to the va_list form for a stream or a descriptor.
(def adsp_ip_vfprintf () -> c-ptr
  (return (call-leaf pick_as (offsetof Real vfprintf) (offsetof Real vfprintf) (offsetof Fallback no_output))))
(def adsp_ip_fprintf () -> c-ptr
  (return (call-leaf pick_as (offsetof Real fprintf) (offsetof Real vfprintf) (offsetof Fallback no_output))))
(def adsp_ip_vprintf () -> c-ptr
  (return (call-leaf pick_as (offsetof Real vprintf) (offsetof Real vfprintf) (offsetof Fallback no_output))))
(def adsp_ip_printf () -> c-ptr
  (return (call-leaf pick_as (offsetof Real printf) (offsetof Real vfprintf) (offsetof Fallback no_output))))
(def adsp_ip_vdprintf () -> c-ptr
  (return (call-leaf pick_as (offsetof Real vdprintf) (offsetof Real vdprintf) (offsetof Fallback no_output))))
(def adsp_ip_dprintf () -> c-ptr
  (return (call-leaf pick_as (offsetof Real dprintf) (offsetof Real vdprintf) (offsetof Fallback no_output))))
;; The fortified forms: the checked symbol, or null for the plain call.
(def adsp_ip___vfprintf_chk () -> c-ptr
  (return (call-leaf find (offsetof Real __vfprintf_chk) (offsetof Real __vfprintf_chk))))
(def adsp_ip___fprintf_chk () -> c-ptr
  (return (call-leaf find (offsetof Real __fprintf_chk) (offsetof Real __vfprintf_chk))))
(def adsp_ip___vprintf_chk () -> c-ptr
  (return (call-leaf find (offsetof Real __vprintf_chk) (offsetof Real __vfprintf_chk))))
(def adsp_ip___printf_chk () -> c-ptr
  (return (call-leaf find (offsetof Real __printf_chk) (offsetof Real __vfprintf_chk))))
(def adsp_ip___vdprintf_chk () -> c-ptr
  (return (call-leaf find (offsetof Real __vdprintf_chk) (offsetof Real __vdprintf_chk))))
(def adsp_ip___dprintf_chk () -> c-ptr
  (return (call-leaf find (offsetof Real __dprintf_chk) (offsetof Real __vdprintf_chk))))
