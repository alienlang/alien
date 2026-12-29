;;; The AlienOS platform layer for an ordinary AArch64 Linux process, written in Typed Alien-S.
;;; Build it with --alien-s --target aarch64-linux --allow-syscall --allow-static-mut -O2 --verify-ir.
;;; It gives the runtime real kernel mappings, entropy, clocks and output, so a GC-managed role is
;;; not limited to a fixed pool. Syscall numbers come from the asm-generic table that AArch64 shares.
;;;
;;; The closed 13-symbol ABI and every parameter count match src/xa_air_rt_pal_lib.aln. In
;;; particular, the runtime passes a caller stack address (sp) to several calls and it does not
;;; pass Linux flags to mmap. A process has one Alien thread: the AlienOS runtime starts no
;;; workers, while fork and exec remain available to role code through its own syscall leaves.
;;; That single-thread contract is why the thread context can live in one static word and why it
;;; needs no TPIDR_EL0 setup, libc thread state, or lazy initialization race.

;; The attached Alien thread context, or zero before attachment and after detach.
(static-i64 pal_tc 0)

;; The stack pointer the kernel supplied to _start. A nonzero value publishes startup state.
(static-i64 pal_init_sp 0)

;; The page-aligned end of the startup strings.
(static-i64 pal_stack_top 0)

;; The kernel argument count. It stays zero when the startup stack was not well formed.
(static-i64 pal_argc 0)

;; The address of the first environment pointer, or zero for a malformed startup stack.
(static-i64 pal_envp 0)

;; The kernel page size from AT_PAGESZ, defaulting to 4 KiB when auxv is unavailable.
(static-i64 pal_pagesz 4096)

;; A second context page holding the CLOCK_REALTIME timespec, so the two clocks
;; never share words 0..1 even if a signal lands between their reads.
(static-i64 pal_rt_page 0)

;; Live mmap intervals in a dense array of (live start, live end) pairs. The kernel
;; span is the live span rounded down and up to page boundaries. The process has only one Alien thread.
(static-buf pal_maps 65536 :align 8)
(static-i64 pal_map_count 0)

;; Round an address up to its kernel page boundary. Callers check for wrap.
(def- page_up ((addr i64) (ps i64)) -> i64
  (return (bit-and (+ addr (- ps 1)) (- 0 ps))))

;; Linux mmap errors occupy the top 4095 unsigned values. Zero is reserved by the PAL.
(def- mmap_failed ((addr i64)) -> i64
  (return (if (or (= addr 0) (u>= addr -4095)) 1 0)))

;; Validate one of the argv or envp strings and keep the highest start address.
;; The kernel packs nonoverlapping strings, so only the highest string needs a NUL scan.
(def- highest_string ((sp (ptr i64)) (lo i64) (hi i64) (floor i64) (ceiling i64) (highest i64)) -> i64
  (while (< lo hi)
    (let ((addr i64 (ptr-load-i64 sp lo)))
      (if (or (u< addr floor) (u>= addr ceiling)) (return 0))
      (if (u> addr highest) (set! highest addr)))
    (set! lo (+ lo 1)))
  (return highest))

;; Scan the highest string within Linux's per-string limit and align its end.
(def- stack_string_top ((high i64) (ceiling i64) (pagesz i64)) -> i64
  (let* ((avail i64 (- ceiling high))
         (max_len i64 (if (< avail (* pagesz 32)) avail (* pagesz 32))))
    (let ((name (slice u8) (slice-from-addr high max_len)))
      (let ((n i64 0))
        (while (and (< n max_len) (!= (at name n) 0)) (set! n (+ n 1)))
        (if (= n max_len) (return 0))
        (let* ((end i64 (+ high (+ n 1)))
               (top i64 (call-leaf page_up end pagesz)))
          (return (if (u< top end) 0 top)))))))

;; Validate the kernel vectors before publishing any startup state. The address
;; window covers Linux's 6 MiB argument limit plus auxv and alignment padding.
(def- scan_stack ((sp (ptr i64)) (out (slice u8 mut) :borrowed)) -> i64
  (let* ((base i64 (ptr-addr sp))
         (ceiling i64 (+ base 8388608))
         (argc i64 (ptr-load-i64 sp 0)))
    (if (or (u<= ceiling base) (u> argc 786432)) (return 0))
    (if (!= (ptr-load-i64 sp (+ argc 1)) 0) (return 0))
    (let* ((env i64 (+ argc 2))
           (env_end i64 env)
           (execfn i64 0)
           (pagesz i64 4096))
      (while (!= (ptr-load-i64 sp env_end) 0)
        (set! env_end (+ env_end 1))
        (if (>= env_end 786432) (return 0)))
      (let* ((aux i64 (+ env_end 1))
             (i i64 aux)
             (kind i64 (ptr-load-i64 sp i)))
        (while (!= kind 0)
          (if (>= i (+ aux 512)) (return 0))
          (if (= kind 31) (set! execfn (ptr-load-i64 sp (+ i 1))))
          (if (= kind 6) (set! pagesz (ptr-load-i64 sp (+ i 1))))
          (set! i (+ i 2))
          (set! kind (ptr-load-i64 sp i)))
        (if (not (or (= pagesz 4096) (= pagesz 16384) (= pagesz 65536)))
          (return 0))
        (let* ((floor i64 (+ base (* (+ i 2) 8)))
               (eff_execfn i64 (if (and (!= execfn 0) (or (u< execfn floor) (u>= execfn ceiling))) 0 execfn)))
          (let ((arg_high i64 (call-leaf highest_string sp 1 (+ argc 1) floor ceiling eff_execfn)))
            (if (and (> argc 0) (= arg_high 0)) (return 0))
            (let ((high i64 (call-leaf highest_string sp env env_end floor ceiling arg_high))
                  (envc i64 (- env_end env)))
              (if (and (= argc 0) (= envc 0) (= eff_execfn 0) (= high 0))
                (let ((top i64 (call-leaf page_up floor pagesz)))
                  (if (or (u< top floor) (= top 0)) (return 0))
                  (put-u64! out 0 argc)
                  (put-u64! out 8 (+ base (* env 8)))
                  (put-u64! out 16 pagesz)
                  (return top))
                (let ((top i64 (if (= high 0) 0 (call-leaf stack_string_top high ceiling pagesz))))
                  (if (or (= high 0) (= top 0)) (return 0))
                  (put-u64! out 0 argc)
                  (put-u64! out 8 (+ base (* env 8)))
                  (put-u64! out 16 pagesz)
                  (return top))))))))))

;; Validate startup and allocate two private context pages before publishing the
;; stack, vectors and page size. The realtime and monotonic timespecs stay disjoint.
(def alienos_linux_set_init_sp ((sp (ptr i64))) -> i64
  (if (or (ptr-null? sp) (!= (bit-and (ptr-addr sp) 7) 0) (!= (static-get pal_init_sp) 0))
    (return 0))
  (local-buf stack_info 24)
  (let ((top i64 (call-leaf scan_stack sp stack_info))
        (pagesz i64 (load-u64 stack_info 16)))
    (if (= top 0) (return 0))
    (let ((page i64 (linux-syscall 222 0 pagesz 3 34 -1 0)))
      (if (!= (call-leaf mmap_failed page) 0) (return 0))
      (let ((page2 i64 (linux-syscall 222 0 pagesz 3 34 -1 0)))
        (if (!= (call-leaf mmap_failed page2) 0)
          (let ((r i64 (linux-syscall 215 page pagesz))) (return 0)))
        (static-set! pal_argc (load-u64 stack_info 0))
        (static-set! pal_envp (load-u64 stack_info 8))
        (static-set! pal_pagesz pagesz)
        (static-set! pal_rt_page page2)
        (static-set! pal_stack_top top)
        (static-set! pal_init_sp (ptr-addr sp))
        (return page)))))

;; Return how many arguments the kernel supplied, including the program name.
(def alienos_linux_argc () -> i64
  (return (if (= (static-get pal_init_sp) 0) 0 (static-get pal_argc))))

;; Return the address of the null-terminated argv pointer array, or zero before startup.
(def alienos_linux_argv () -> i64
  (let ((sp i64 (static-get pal_init_sp)))
    (return (if (= sp 0) 0 (+ sp 8)))))

;; Return the address of the null-terminated environment pointer array, or zero when unavailable.
(def alienos_linux_envp () -> i64
  (return (if (= (static-get pal_init_sp) 0) 0 (static-get pal_envp))))

;; Append a live interval to the dense table. The caller reserves space first.
(def- record_map ((base i64) (end i64)) -> i64
  (let* ((count i64 (static-get pal_map_count))
         (off i64 (* count 16)))
    (if (u> off 65520) (return -12))
    (put-u64! pal_maps off base)
    (put-u64! pal_maps (+ off 8) end)
    (static-set! pal_map_count (+ count 1))
    (return 0)))

;; Map fresh private anonymous pages. Refuse before mmap if the table is full
;; so every successful allocation can release its kernel padding.
(def alienos_pal_mmap ((ctx (ptr i64 mut)) (size i64) (sp i64)) -> i64
  (if (or (ptr-null? ctx) (= sp 0) (<= size 0) (= (static-get pal_map_count) 4096)) (return 0))
  (let ((page i64 (linux-syscall 222 0 size 3 34 -1 0)))
    (if (!= (call-leaf mmap_failed page) 0) (return 0))
    (call-leaf record_map page (+ page size))
    (return page)))

;; Release one whole-page span. The probe adapts this site to the synthetic page size.
(def- do_unmap ((start i64) (stop i64)) -> i64
  (return (linux-syscall 215 start (- stop start))))

;; Unmap whole pages for one live interval and update both live bounds exactly. A final
;; free releases the kernel span and compacts the dense table, so sub-page front and tail
;; trims still retire their backing page once no live bytes remain.
(def- unmap_tracked ((off i64) (addr i64) (end i64) (ps i64)) -> i64
  (if (u> off 65520) (return -22))
  (let* ((live_start i64 (load-u64 pal_maps off))
         (live_end i64 (load-u64 pal_maps (+ off 8)))
         (k_start i64 (bit-and live_start (- 0 ps)))
         (k_end i64 (call-leaf page_up live_end ps))
         (count i64 (static-get pal_map_count)))
    (if (or (u<= live_end live_start) (u< k_end live_end)) (return -22))
    (cond
      ((and (u<= addr live_start) (u>= end live_end))
       (let ((rc i64 (call-leaf do_unmap k_start k_end)))
         (if (!= rc 0) (return rc)))
       (let ((last i64 (* (- count 1) 16)))
         (if (u> last 65520) (return -22))
         (put-u64! pal_maps off (load-u64 pal_maps last))
         (put-u64! pal_maps (+ off 8) (load-u64 pal_maps (+ last 8)))
         (static-set! pal_map_count (- count 1))))
      ((u<= addr live_start)
       (let* ((start i64 k_start)
              (stop i64 (bit-and end (- 0 ps))))
         (if (u< start stop)
           (let ((rc i64 (call-leaf do_unmap start stop)))
             (if (!= rc 0) (return rc))))
         (put-u64! pal_maps off end)))
      ((u>= end live_end)
       (let* ((start i64 (call-leaf page_up addr ps))
              (stop i64 k_end))
         (if (u< start addr) (return -22))
         (if (u< start stop)
           (let ((rc i64 (call-leaf do_unmap start stop)))
             (if (!= rc 0) (return rc))))
         (put-u64! pal_maps (+ off 8) addr)))
      (t
       (let* ((start i64 (call-leaf page_up addr ps))
              (stop i64 (bit-and end (- 0 ps))))
         (if (u< start addr) (return -22))
         (if (u>= start stop) (return -22))
         (if (u< start stop)
           (progn
             (if (= count 4096) (return -12))
             (let ((rc i64 (call-leaf do_unmap start stop)))
               (if (!= rc 0) (return rc)))
             (put-u64! pal_maps (+ off 8) addr)
             (call-leaf record_map end live_end))))))
    (return 0)))

;; Free every tracked interval overlapping the range. An unknown range can only release
;; interior whole pages and must not overlap a tracked mapping from below its kernel start.
(def alienos_pal_munmap ((ctx (ptr i64 mut)) (addr i64) (size i64) (sp i64)) -> i64
  (if (or (ptr-null? ctx) (= sp 0) (= addr 0) (<= size 0)) (return -22))
  (let* ((ps i64 (static-get pal_pagesz))
         (end i64 (+ addr size)))
    (if (u<= end addr) (return -22))
    (let ((slot i64 0)
          (limit i64 (* (static-get pal_map_count) 16))
          (starts_at i64 0)
          (below i64 0)
          (splits i64 0))
      (while (and (< slot limit) (u<= slot 65520))
        (let* ((live_start i64 (load-u64 pal_maps slot))
               (live_end i64 (load-u64 pal_maps (+ slot 8)))
               (k_start i64 (bit-and live_start (- 0 ps))))
          (if (or (= live_start addr) (= k_start addr)) (set! starts_at 1))
          (if (and (u< addr k_start) (u> end k_start)) (set! below 1))
          (if (and (u> addr live_start) (u< end live_end))
            (let ((up i64 (call-leaf page_up addr ps))
                  (dn i64 (bit-and end (- 0 ps))))
              (if (u< up dn) (set! splits (+ splits 1))))))
        (set! slot (+ slot 16)))
      (if (and (= below 1) (= starts_at 0)) (return -22))
      (if (u> (+ (static-get pal_map_count) splits) 4096) (return -12))
      (let ((i i64 0) (overlapped i64 0))
        (while (< i (static-get pal_map_count))
          (let ((off i64 (* i 16)))
            (if (u> off 65520) (return -22))
            (let* ((live_start i64 (load-u64 pal_maps off))
                   (live_end i64 (load-u64 pal_maps (+ off 8))))
              (if (and (u< addr live_end) (u> end live_start))
                (progn
                  (set! overlapped 1)
                  (let ((before i64 (static-get pal_map_count))
                        (rc i64 (call-leaf unmap_tracked off addr end ps)))
                    (if (!= rc 0) (return rc))
                    (let ((after i64 (static-get pal_map_count)))
                      (if (u>= after before) (set! i (+ i 1))))))
                (set! i (+ i 1))))))
        (if (= overlapped 1) (return 0)))
      (let ((start i64 (call-leaf page_up addr ps))
            (stop i64 (bit-and end (- 0 ps))))
        (if (u< start addr) (return -22))
        (if (u>= start stop) (return 0))
        (return (linux-syscall 215 start (- stop start)))))))

;; Change page permissions with mprotect, but never grant execution. The linked image therefore
;; keeps its W^X segments, and runtime heap mappings can't become code through this layer.
(def alienos_pal_mprotect ((ctx (ptr i64)) (addr i64) (size i64) (prot i64)) -> i64
  (if (or (ptr-null? ctx) (= addr 0) (<= size 0)) (return -22))
  (if (!= (bit-and prot 4) 0) (return -13))
  (return (linux-syscall 226 addr size prot)))

;; Read one Linux clock into the context page and convert its timespec without overflowing i64.
;; The runtime treats a negative result as ENOSYS, so a failed syscall needs no invented time.
(def- clock_ns ((ctx (ptr i64 mut)) (clock i64)) -> i64
  (if (ptr-null? ctx) (return -38))
  (if (!= (linux-syscall 113 clock ctx) 0) (return -38))
  (let ((sec i64 (ptr-load-i64 ctx 0)) (nsec i64 (ptr-load-i64 ctx 1)))
    (if (or (< sec 0) (> sec 9223372035) (< nsec 0) (>= nsec 1000000000)) (return -38))
    (return (+ (* sec 1000000000) nsec))))

;; Turn a caller-owned address back into a readable word pointer.
(def- addr-to-i64 ((addr i64)) -> (values (ptr i64) i64)
  (return (values addr 0)))

;; Return CLOCK_MONOTONIC in nanoseconds for deadlines and elapsed-time work.
(def alienos_pal_clock_ns ((ctx (ptr i64 mut))) -> i64
  (return (call-leaf clock_ns ctx 1)))

;; Return CLOCK_REALTIME in nanoseconds from its own page, disjoint from the
;; monotonic slot. Roles that don't trust it can still ignore the result.
(def alienos_pal_realtime_ns ((ctx (ptr i64 mut))) -> i64
  (if (ptr-null? ctx) (return -38))
  (let ((pg i64 (static-get pal_rt_page)))
    (if (= pg 0) (return -38))
    (if (!= (linux-syscall 113 0 pg) 0) (return -38))
    (let-mv ((ts (ptr i64)) (d i64)) (call-leaf addr-to-i64 pg)
      (let ((sec i64 (ptr-load-i64 ts 0)) (nsec i64 (ptr-load-i64 ts 1)))
        (if (or (< sec 0) (> sec 9223372035) (< nsec 0) (>= nsec 1000000000)) (return -38))
        (return (+ (* sec 1000000000) nsec))))))

;; Fill a buffer from getrandom, retrying EINTR directly and resuming after short reads.
;; Another error returns the bytes already delivered when there are any, so the
;; caller never mistakes a partial fill for none. EINTR never surfaces as a zero
;; read, which the callers take for end-of-input.
(def alienos_pal_getrandom ((ctx (ptr i64)) (buf (ptr u8 mut)) (n i64) (sp i64)) -> i64
  (if (or (ptr-null? ctx) (= sp 0) (< n 0)) (return -22))
  (if (= n 0) (return 0))
  (if (ptr-null? buf) (return -22))
  (let ((got i64 0))
    (while (< got n)
      (let ((rc i64 (linux-syscall 278 (+ (ptr-addr buf) got) (- n got) 0)))
        (if (= rc -4) (continue))
        (if (< rc 0) (return (if (> got 0) got rc)))
        (if (= rc 0) (return got))
        (set! got (+ got rc))))
    (return got)))

;; Write the whole buffer when the descriptor accepts it, retrying EINTR directly and
;; resuming after short writes. A later error such as EAGAIN returns the partial
;; count, which is the useful result for a pipe. EINTR never surfaces as a zero
;; write, which the runtime would take for a closed descriptor and stop on.
(def alienos_pal_write ((ctx (ptr i64)) (fd i64) (buf (ptr u8)) (n i64)) -> i64
  (if (or (ptr-null? ctx) (< fd 0) (< n 0)) (return -22))
  (if (= n 0) (return 0))
  (if (ptr-null? buf) (return -22))
  (let ((sent i64 0))
    (while (< sent n)
      (let ((rc i64 (linux-syscall 64 fd (+ (ptr-addr buf) sent) (- n sent))))
        (if (= rc -4) (continue))
        (if (< rc 0) (return (if (> sent 0) sent rc)))
        (if (= rc 0) (return sent))
        (set! sent (+ sent rc))))
    (return sent)))

;; End the whole process with exit_group. The loop only matters if a broken kernel returns.
(def alienos_pal_exit ((ctx (ptr i64)) (code i64) (sp i64)) -> i64
  (while (= 1 1)
    (let ((rc i64 (linux-syscall 94 code)))
      (if (!= rc 0) (set! code 1))))
  (return 0))

;; Give another runnable task a chance through sched_yield.
(def alienos_pal_yield ((ctx (ptr i64))) -> i64
  (if (ptr-null? ctx) (return -22))
  (return (linux-syscall 124)))

;; Return the kernel thread id from gettid.
(def alienos_pal_tid ((ctx (ptr i64)) (sp i64)) -> i64
  (if (or (ptr-null? ctx) (= sp 0)) (return -22))
  (return (linux-syscall 178)))

;; Return the stack address that Alien's own overflow checks must stay above.
;; prlimit64 supplies RLIMIT_STACK, while the reserve leaves room for traps and cleanup. An
;; unlimited stack still gets a finite 64 MiB budget, because the kernel won't grow it forever.
(def alienos_pal_stack_limit ((ctx (ptr i64 mut)) (sp i64)) -> i64
  (if (or (ptr-null? ctx) (= sp 0) (= (static-get pal_init_sp) 0)) (return -1))
  (let* ((rc i64 (linux-syscall 261 0 3 0 (+ (ptr-addr ctx) 32)))
         (rlim i64 (if (= rc 0) (ptr-load-i64 ctx 4) 8388608))
         (budget i64 (cond ((= rlim -1) 67108864)
                           ((u> rlim 268435456) 268435456)
                           ((u<= rlim 0) 8388608)
                           (t rlim)))
         (reserve i64 (if (< budget 786432) (/ budget 4) 262144))
         (top i64 (static-get pal_stack_top))
         (limit i64 (+ (- top budget) reserve)))
    (if (or (u<= limit 0) (u>= limit (static-get pal_init_sp))) (return -1))
    (return limit)))

;; Return the attached thread context, or zero before attachment.
(def alienos_pal_tc_get ((ctx (ptr i64)) (sp i64)) -> i64
  (if (or (ptr-null? ctx) (= sp 0)) (return 0))
  (return (static-get pal_tc)))

;; Attach or detach the process's one Alien thread context. Forked children inherit a copy, just
;; as they inherit the runtime state it names, and an exec starts with zeroed .bss again.
(def alienos_pal_tc_set ((ctx (ptr i64 mut)) (sp i64) (tc i64)) -> i64
  (if (or (ptr-null? ctx) (= sp 0)) (return -22))
  (static-set! pal_tc tc)
  (return 0))
