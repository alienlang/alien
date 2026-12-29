;;; Run the production PAL in a QEMU guest with synthetic Linux page sizes and
;;; deterministic getrandom replies. Only the syscall sites and the input to
;;; the startup scanner are adapted. The kernel still backs every test mapping.

(extern-leaf probe_set_init_sp ((sp (ptr i64))) -> i64)
(extern-leaf alienos_linux_argc () -> i64)
(extern-leaf alienos_linux_argv () -> i64)
(extern-leaf alienos_linux_envp () -> i64)
(extern-leaf alienos_pal_mmap ((ctx (ptr i64 mut)) (size i64) (sp i64)) -> i64)
(extern-leaf alienos_pal_munmap ((ctx (ptr i64 mut)) (addr i64) (size i64) (sp i64)) -> i64)
(extern-leaf alienos_pal_stack_limit ((ctx (ptr i64 mut)) (sp i64)) -> i64)
(extern-leaf alienos_pal_getrandom ((ctx (ptr i64)) (buf (ptr u8 mut)) (n i64) (sp i64)) -> i64)

(static-i64 test_ps 0)
(static-i64 live_bytes 0)
(static-i64 tag_maps 0)
(static-i64 entropy_step 0)
(static-i64 entropy_base 0)
(static-i64 test_context 0)

;; Bases for the full-table probe, one slot per mapping.
(static-buf test_bases 65536 :align 8)

;; Round the guest mapping size using the page size supplied by the fixture.
(def- round_size ((n i64) (ps i64)) -> i64
  (return (* (/ (+ n (- ps 1)) ps) ps)))

;; Reserve an aligned range with real QEMU/Linux pages and release the alignment padding.
(def- aligned_map ((n i64) (ps i64)) -> i64
  (let* ((raw i64 (linux-syscall 222 0 (+ n ps) 3 34 -1 0))
         (base i64 (call-leaf round_size raw ps)))
    (if (or (= raw 0) (u>= raw -4095)) (return 0))
    (if (and (> base raw) (!= (linux-syscall 215 raw (- base raw)) 0)) (return 0))
    (if (!= (linux-syscall 215 (+ base n) (- (+ raw ps) base)) 0) (return 0))
    (return base)))

;; Emulate the larger kernel page rounding. A tagged result tests bit 63 in the PAL.
(def probe_sys_mmap ((n i64)) -> i64
  (let* ((ps i64 (static-get test_ps))
         (size i64 (call-leaf round_size n ps))
         (base i64 (call-leaf aligned_map size ps)))
    (if (= base 0) (return -12))
    (static-set! live_bytes (+ (static-get live_bytes) size))
    (return (if (= (static-get tag_maps) 0) base (bit-or base 0xb400000000000000)))))

;; Enforce alignment independently and release real backing pages.
(def probe_sys_munmap ((addr i64) (size i64)) -> i64
  (let ((ps i64 (static-get test_ps)))
    (if (or (!= (mod (bit-and addr 0x00ffffffffffffff) ps) 0)
            (!= (mod size ps) 0) (<= size 0))
      (return -22))
    (let ((r i64 (linux-syscall 215 (bit-and addr 0x00ffffffffffffff) size)))
      (if (= r 0) (static-set! live_bytes (- (static-get live_bytes) size)))
      (return r))))

;; Forge argument and context pointers only from live mappings owned by the fixture.
(def- stack_ptr ((addr i64)) -> (values (ptr i64) i64)
  (return (values addr 0)))

;; Forge mutable pointers for the guest's mapped context and startup vector.
(def- words_ptr ((addr i64)) -> (values (ptr i64 mut) i64)
  (return (values addr 0)))

;; Expose mapped bytes to the getrandom probe.
(def- bytes_ptr ((addr i64)) -> (values (ptr u8 mut) i64)
  (return (values addr 0)))

;; Build a stack without AT_EXECFN and leave room between the vectors and strings.
;; The large case packs just under 6 MiB of argv bytes.
(def- fill_stack ((sp i64) (end i64) (ps i64) (argc i64) (width i64)) -> i64
  (let-mv ((v (ptr i64 mut)) (d i64)) (call-leaf words_ptr sp)
    (ptr-put-i64! v 0 argc)
    (let ((i i64 0))
      (while (< i argc)
        (let ((arg i64 (- end (* (- argc i) width))))
          (ptr-put-i64! v (+ i 1) arg)
          (let-mv ((str (ptr u8 mut)) (z i64)) (call-leaf bytes_ptr arg)
            (let ((j i64 0))
              (while (< j (- width 1))
                (ptr-put-u8! str j 65)
                (set! j (+ j 1))))))
        (set! i (+ i 1))))
    (ptr-put-i64! v (+ argc 3) 6)
    (ptr-put-i64! v (+ argc 4) ps)
    (return 0)))

;; Exercise a rejected stack before the valid one and read the published vectors
;; and exact stack limit. The launcher controls the actual guest RLIMIT_STACK.
(def- init_probe ((base i64) (end i64) (ps i64) (argc i64) (width i64) (budget i64)) -> i64
  (let ((sp i64 (+ base 128)))
    (call-leaf fill_stack sp end ps argc width)
    (let-mv ((v (ptr i64 mut)) (d i64)) (call-leaf words_ptr sp)
      (let-mv ((ro (ptr i64)) (d2 i64)) (call-leaf stack_ptr sp)
        (ptr-put-i64! v (+ argc 2) 123)
        (if (or (!= (call-leaf probe_set_init_sp ro) 0)
                (!= (call-leaf alienos_linux_argc) 0)
                (!= (call-leaf alienos_linux_argv) 0)
                (!= (call-leaf alienos_linux_envp) 0)) (return 55))
        (ptr-put-i64! v (+ argc 2) 0)
        (ptr-put-i64! v (+ argc 1) end)
        (if (or (!= (call-leaf probe_set_init_sp ro) 0)
                (!= (call-leaf alienos_linux_argc) 0)
                (!= (call-leaf alienos_linux_argv) 0)
                (!= (call-leaf alienos_linux_envp) 0)) (return 51))
        (ptr-put-i64! v (+ argc 1) 0)
        (let ((ctx i64 (call-leaf probe_set_init_sp ro)))
          (if (= ctx 0) (return 52))
          (if (or (!= (call-leaf alienos_linux_argc) argc)
                  (!= (call-leaf alienos_linux_argv) (+ sp 8))
                  (!= (call-leaf alienos_linux_envp) (+ sp (* (+ argc 2) 8)))) (return 53))
          (static-set! test_context ctx)
          (let-mv ((p (ptr i64 mut)) (d3 i64)) (call-leaf words_ptr ctx)
            (let* ((reserve i64 (if (< budget 786432) (/ budget 4) 262144))
                   (want i64 (+ (- (call-leaf round_size end ps) budget) reserve)))
              (if (!= (call-leaf alienos_pal_stack_limit p sp) want) (return 54))
              (return 0))))))))

;; Overwrite the auxiliary vector with an out-of-range AT_EXECFN before the valid init.
;; The PAL must fall back to argv and envp rather than rejecting the whole stack.
(def- patch_bad_exec ((sp i64) (argc i64) (ps i64) (bad i64)) -> i64
  (let-mv ((v (ptr i64 mut)) (d i64)) (call-leaf words_ptr sp)
    (ptr-put-i64! v (+ argc 3) 31)
    (ptr-put-i64! v (+ argc 4) bad)
    (ptr-put-i64! v (+ argc 5) 6)
    (ptr-put-i64! v (+ argc 6) ps)
    (ptr-put-i64! v (+ argc 7) 0)
    (return 0)))

;; Like init_probe, but the valid stack carries a bad AT_EXECFN.
(def- init_probe_badexec ((base i64) (end i64) (ps i64) (argc i64) (width i64) (budget i64) (bad i64)) -> i64
  (let ((sp i64 (+ base 128)))
    (call-leaf fill_stack sp end ps argc width)
    (call-leaf patch_bad_exec sp argc ps bad)
    (let-mv ((ro (ptr i64)) (d2 i64)) (call-leaf stack_ptr sp)
      (let ((ctx i64 (call-leaf probe_set_init_sp ro)))
        (if (= ctx 0) (return 52))
        (if (or (!= (call-leaf alienos_linux_argc) argc)
                (!= (call-leaf alienos_linux_argv) (+ sp 8))
                (!= (call-leaf alienos_linux_envp) (+ sp (* (+ argc 2) 8)))) (return 53))
        (static-set! test_context ctx)
        (let-mv ((p (ptr i64 mut)) (d3 i64)) (call-leaf words_ptr ctx)
          (let* ((reserve i64 (if (< budget 786432) (/ budget 4) 262144))
                 (want i64 (+ (- (call-leaf round_size end ps) budget) reserve)))
            (if (!= (call-leaf alienos_pal_stack_limit p sp) want) (return 54))
            (return 0)))))))

;; Verify that the kernel has removed the address as well as the byte accounting.
(def- unmapped ((addr i64) (ctx (ptr i64 mut))) -> i64
  (return (linux-syscall 232 (bit-and addr 0x00ffffffffffffff) 4096 ctx)))

;; Small allocations must recycle their interval even across 20,000 rounds.
(def- whole_frees ((ctx (ptr i64 mut))) -> i64
  (let ((i i64 0))
    (while (< i 20000)
      (let ((p i64 (call-leaf alienos_pal_mmap ctx 4096 8)))
        (if (or (= p 0) (!= (call-leaf alienos_pal_munmap ctx p 4096 8) 0)
                (!= (static-get live_bytes) 0) (!= (call-leaf unmapped p ctx) -12))
          (return 61)))
      (set! i (+ i 1))))
  (return 0))

;; Trim a 16 KiB tail, keeping the page with the last live byte below the cut.
;; Then free the remaining bytes, including the straddling kernel page.
(def- tail_free ((ctx (ptr i64 mut)) (ps i64)) -> i64
  (let* ((keep i64 (- (* 2 ps) 1))
         (base i64 (call-leaf alienos_pal_mmap ctx (+ keep 16384) 8))
         (cut i64 (+ base keep)))
    (if (= base 0) (return 62))
    (let-mv ((mark (ptr u8 mut)) (d i64)) (call-leaf bytes_ptr (- cut 1))
      (ptr-put-u8! mark 0 171)
      (if (or (!= (call-leaf alienos_pal_munmap ctx cut 16384 8) 0)
              (!= (static-get live_bytes) (* 2 ps))
              (!= (call-leaf unmapped (+ base (* 2 ps)) ctx) -12)
              (!= (ptr-load-u8 mark 0) 171))
        (return 63))
      (if (or (!= (call-leaf alienos_pal_munmap ctx base keep 8) 0)
              (!= (static-get live_bytes) 0)
              (!= (call-leaf unmapped (- (+ base (* 2 ps)) 4096) ctx) -12))
        (return 64)))
    (return 0)))

;; A tail that fits inside its live page still shortens the logical interval.
(def- within_page ((ctx (ptr i64 mut)) (ps i64)) -> i64
  (let ((base i64 (call-leaf alienos_pal_mmap ctx (- ps 4) 8)))
    (if (or (= base 0) (!= (call-leaf alienos_pal_munmap ctx (+ base (- ps 5)) 1 8) 0)
            (!= (static-get live_bytes) ps)
            (!= (call-leaf alienos_pal_munmap ctx base (- ps 5) 8) 0)
            (!= (static-get live_bytes) 0) (!= (call-leaf unmapped base ctx) -12))
      (return 65)))
  (return 0))

;; A prefix ending on the last page must not release the live bytes above it.
(def- partial_prefix ((ctx (ptr i64 mut)) (ps i64)) -> i64
  (let* ((n i64 (/ ps 2))
         (base i64 (call-leaf alienos_pal_mmap ctx (+ ps n) 8))
         (top i64 (+ base ps)))
    (if (or (= base 0) (!= (call-leaf alienos_pal_munmap ctx base (+ ps 1) 8) 0)
            (!= (static-get live_bytes) ps) (!= (call-leaf unmapped top ctx) 0)
            (!= (call-leaf alienos_pal_munmap ctx top n 8) 0)
            (!= (static-get live_bytes) 0))
      (return 66)))
  (return 0))

;; Three live mappings freed out of order exercise last-entry compaction and reuse.
(def- out_of_order ((ctx (ptr i64 mut)) (ps i64)) -> i64
  (let* ((a i64 (call-leaf alienos_pal_mmap ctx ps 8))
         (b i64 (call-leaf alienos_pal_mmap ctx ps 8))
         (c i64 (call-leaf alienos_pal_mmap ctx ps 8)))
    (if (or (= a 0) (= b 0) (= c 0)) (return 70))
    (if (!= (static-get live_bytes) (* 3 ps)) (return 71))
    (if (!= (call-leaf alienos_pal_munmap ctx b ps 8) 0) (return 72))
    (if (!= (static-get live_bytes) (* 2 ps)) (return 73))
    (if (!= (call-leaf unmapped b ctx) -12) (return 74))
    (if (!= (call-leaf alienos_pal_munmap ctx a ps 8) 0) (return 75))
    (if (!= (static-get live_bytes) ps) (return 76))
    (if (!= (call-leaf alienos_pal_munmap ctx c ps 8) 0) (return 77))
    (if (!= (static-get live_bytes) 0) (return 78))
    (let ((d i64 (call-leaf alienos_pal_mmap ctx ps 8)))
      (if (= d 0) (return 79))
      (if (!= (call-leaf alienos_pal_munmap ctx d ps 8) 0) (return 80))
      (if (!= (static-get live_bytes) 0) (return 81)))
    (return 0)))

;; Fill all 4,096 slots, refuse the next mmap and a middle split at full, then free all.
(def- full_table ((ctx (ptr i64 mut)) (ps i64)) -> i64
  (let ((i i64 0))
    (while (< i 4095)
      (let ((p i64 (call-leaf alienos_pal_mmap ctx ps 8)))
        (if (= p 0) (return 82))
        (put-u64! test_bases (* i 8) p))
      (set! i (+ i 1))))
  (let ((big i64 (call-leaf alienos_pal_mmap ctx (* 3 ps) 8)))
    (if (= big 0) (return 83))
    (put-u64! test_bases (* 4095 8) big)
    (if (!= (static-get live_bytes) (* 4098 ps)) (return 85))
    (if (!= (call-leaf alienos_pal_mmap ctx ps 8) 0) (return 84))
    (if (!= (static-get live_bytes) (* 4098 ps)) (return 85))
    (if (!= (call-leaf alienos_pal_munmap ctx (+ big ps) ps 8) -12) (return 86))
    (if (!= (static-get live_bytes) (* 4098 ps)) (return 87))
    (if (!= (call-leaf unmapped big ctx) 0) (return 88))
    (let ((j i64 0))
      (while (< j 4096)
        (let ((p i64 (load-u64 test_bases (* j 8)))
              (sz i64 (if (< j 4095) ps (* 3 ps))))
          (if (!= (call-leaf alienos_pal_munmap ctx p sz 8) 0) (return 89)))
        (set! j (+ j 1))))
    (if (!= (static-get live_bytes) 0) (return 90))
    (let ((p i64 (call-leaf alienos_pal_mmap ctx ps 8)))
      (if (= p 0) (return 91))
      (if (!= (call-leaf alienos_pal_munmap ctx p ps 8) 0) (return 92)))
    (return 0)))

;; One spanning free retires two mappings at once, and a whole free after a split
;; retires both survivors.
(def- multi_interval ((ctx (ptr i64 mut)) (ps i64)) -> i64
  (let* ((a i64 (call-leaf alienos_pal_mmap ctx ps 8))
         (b i64 (call-leaf alienos_pal_mmap ctx ps 8)))
    (if (or (= a 0) (= b 0)) (return 93))
    (if (!= (static-get live_bytes) (* 2 ps)) (return 94))
    (let* ((lo i64 (if (< a b) a b))
           (hi i64 (if (< a b) b a)))
      (if (!= (call-leaf alienos_pal_munmap ctx lo (- (+ hi ps) lo) 8) 0) (return 95)))
    (if (!= (static-get live_bytes) 0) (return 96))
    (if (or (!= (call-leaf unmapped a ctx) -12) (!= (call-leaf unmapped b ctx) -12)) (return 97)))
  (let ((big i64 (call-leaf alienos_pal_mmap ctx (* 3 ps) 8)))
    (if (= big 0) (return 99))
    (if (!= (call-leaf alienos_pal_munmap ctx (+ big ps) ps 8) 0) (return 100))
    (if (!= (static-get live_bytes) (* 2 ps)) (return 101))
    (if (!= (call-leaf alienos_pal_munmap ctx big (* 3 ps) 8) 0) (return 102))
    (if (!= (static-get live_bytes) 0) (return 103)))
  (return 0))

;; Front-to-back sub-page and unaligned frees recycle every slot past 4,096 rounds.
(def- front_to_back ((ctx (ptr i64 mut)) (ps i64)) -> i64
  (let ((i i64 0))
    (while (< i 4097)
      (let ((base i64 (call-leaf alienos_pal_mmap ctx 8192 8)))
        (if (= base 0) (return 104))
        (if (!= (call-leaf alienos_pal_munmap ctx base 4096 8) 0) (return 105))
        (if (!= (call-leaf alienos_pal_munmap ctx (+ base 4096) 4096 8) 0) (return 106))
        (if (!= (static-get live_bytes) 0) (return 107)))
      (set! i (+ i 1))))
  (let ((i i64 0))
    (while (< i 4097)
      (let* ((sz i64 (/ (* ps 3) 2))
             (base i64 (call-leaf alienos_pal_mmap ctx sz 8))
             (mid i64 (+ base (+ ps 1)))
             (tail i64 (- sz (+ ps 1))))
        (if (= base 0) (return 108))
        (if (!= (call-leaf alienos_pal_munmap ctx base (+ ps 1) 8) 0) (return 109))
        (if (!= (call-leaf alienos_pal_munmap ctx mid tail 8) 0) (return 110))
        (if (!= (static-get live_bytes) 0) (return 111)))
      (set! i (+ i 1))))
  (return 0))

;; A middle guard keeps both survivors and frees only the interior page.
(def- split_survivor ((ctx (ptr i64 mut)) (ps i64)) -> i64
  (let ((base i64 (call-leaf alienos_pal_mmap ctx (* 3 ps) 8)))
    (if (= base 0) (return 112))
    (if (!= (call-leaf alienos_pal_munmap ctx (+ base ps) ps 8) 0) (return 113))
    (if (!= (static-get live_bytes) (* 2 ps)) (return 114))
    (if (!= (call-leaf unmapped base ctx) 0) (return 115))
    (if (!= (call-leaf unmapped (+ base (* 2 ps)) ctx) 0) (return 116))
    (if (!= (call-leaf unmapped (+ base ps) ctx) -12) (return 117))
    (if (!= (call-leaf alienos_pal_munmap ctx (+ base (* 2 ps)) ps 8) 0) (return 118))
    (if (!= (static-get live_bytes) ps) (return 119))
    (if (!= (call-leaf unmapped base ctx) 0) (return 120))
    (if (!= (call-leaf alienos_pal_munmap ctx base ps 8) 0) (return 121))
    (if (!= (static-get live_bytes) 0) (return 122)))
  (return 0))

;; A range starting below the kernel start is rejected without touching the mapping.
(def- below_base ((ctx (ptr i64 mut)) (ps i64)) -> i64
  (let ((base i64 (call-leaf alienos_pal_mmap ctx ps 8)))
    (if (= base 0) (return 123))
    (if (!= (call-leaf alienos_pal_munmap ctx (- base ps) (* 2 ps) 8) -22) (return 124))
    (if (!= (static-get live_bytes) ps) (return 125))
    (if (!= (call-leaf unmapped base ctx) 0) (return 126))
    (if (!= (call-leaf alienos_pal_munmap ctx base ps 8) 0) (return 127))
    (if (!= (static-get live_bytes) 0) (return 128)))
  (return 0))

;; An interior hole covering no whole kernel page returns -22 with no mutation.
;; The 12,288-byte hole at 16 and 64 KiB pages still covers no kernel page.
(def- interior_hole ((ctx (ptr i64 mut)) (ps i64)) -> i64
  (let* ((base i64 (call-leaf alienos_pal_mmap ctx (* 3 ps) 8))
         (addr i64 (+ (+ base ps) 100))
         (size i64 (if (= ps 4096) 100 12288)))
    (if (= base 0) (return 200))
    (if (!= (call-leaf alienos_pal_munmap ctx addr size 8) -22) (return 201))
    (if (!= (static-get live_bytes) (* 3 ps)) (return 202))
    (if (!= (call-leaf unmapped base ctx) 0) (return 203))
    (if (!= (call-leaf alienos_pal_munmap ctx base (* 3 ps) 8) 0) (return 204))
    (if (!= (static-get live_bytes) 0) (return 205))
    (if (!= (call-leaf unmapped base ctx) -12) (return 206)))
  (return 0))

;; Give EINTR before and after a three-byte partial read. Check the exact next
;; address and requested count on every call before marking the returned bytes.
(def probe_sys_getrandom ((addr i64) (n i64) (flags i64)) -> i64
  (let* ((step i64 (static-get entropy_step))
         (off i64 (if (< step 2) 0 3))
         (count i64 (if (= step 1) 3 5)))
    (static-set! entropy_step (+ step 1))
    (if (or (> step 3) (!= flags 0) (!= n (- 8 off))
            (!= addr (+ (static-get entropy_base) off))) (return -5))
    (if (or (= step 0) (= step 2)) (return -4))
    (let-mv ((p (ptr u8 mut)) (d i64)) (call-leaf bytes_ptr addr)
      (let ((i i64 0))
        (while (< i count)
          (ptr-put-u8! p i (+ (+ off i) 101))
          (set! i (+ i 1)))))
    (return count)))

;; Require all eight bytes and all four syscall attempts.
(def- entropy_probe ((addr i64)) -> i64
  (let-mv ((ctx (ptr i64)) (d i64)) (call-leaf stack_ptr addr)
    (let-mv ((buf (ptr u8 mut)) (dz i64)) (call-leaf bytes_ptr (+ addr 128))
      (static-set! entropy_base (+ addr 128))
      (if (or (!= (call-leaf alienos_pal_getrandom ctx buf 8 8) 8)
              (!= (static-get entropy_step) 4)) (return 67))
      (let ((i i64 0))
        (while (< i 8)
          (if (!= (ptr-load-u8 buf i) (+ i 101)) (return 68))
          (set! i (+ i 1))))
      (return 0))))

;; Run allocation and entropy checks. The exit status names a failing step.
(def- probe_role () -> i64
  (let ((addr i64 (static-get test_context))
        (ps i64 (static-get test_ps)))
    (let-mv ((ctx (ptr i64 mut)) (d i64)) (call-leaf words_ptr addr)
      (let ((r i64 (call-leaf whole_frees ctx)))
        (if (!= r 0) (return r)))
      (let ((r i64 (call-leaf tail_free ctx ps)))
        (if (!= r 0) (return r)))
      (let ((r i64 (call-leaf within_page ctx ps)))
        (if (!= r 0) (return r)))
      (let ((r i64 (call-leaf partial_prefix ctx ps)))
        (if (!= r 0) (return r)))
      (let ((r i64 (call-leaf out_of_order ctx ps)))
        (if (!= r 0) (return r)))
      (let ((r i64 (call-leaf full_table ctx ps)))
        (if (!= r 0) (return r)))
      (let ((r i64 (call-leaf multi_interval ctx ps)))
        (if (!= r 0) (return r)))
      (let ((r i64 (call-leaf front_to_back ctx ps)))
        (if (!= r 0) (return r)))
      (let ((r i64 (call-leaf split_survivor ctx ps)))
        (if (!= r 0) (return r)))
      (let ((r i64 (call-leaf below_base ctx ps)))
        (if (!= r 0) (return r)))
      (let ((r i64 (call-leaf interior_hole ctx ps)))
        (if (!= r 0) (return r)))
      (static-set! tag_maps 1)
      (let ((base i64 (call-leaf alienos_pal_mmap ctx 532480 8)))
        (if (or (u< base 0xb400000000000000)
                (!= (call-leaf alienos_pal_munmap ctx base 532480 8) 0)
                (!= (static-get live_bytes) 0) (!= (call-leaf unmapped base ctx) -12))
          (return 69)))
      (return (call-leaf entropy_probe addr)))))

;; Enter through the normal _start and substitute a synthetic stack for its PAL call.
;; Exit before initializing the GC, whose own checks require the real stack.
(def alienos_linux_set_init_sp ((actual (ptr i64))) -> i64
  (let* ((mode i64 (ptr-load-i64 actual 0))
         (ps i64 (cond ((= mode 1) 4096) ((= mode 2) 16384) (t 65536)))
         (big i64 (if (= mode 4) 6291456 0))
         (base i64 (call-leaf aligned_map (+ big ps) ps))
         (end i64 (+ base (if (= big 0) (+ (/ ps 2) 55) big)))
         (argc i64 (cond ((= mode 5) 0) ((= big 0) 1) (t 48)))
         (width i64 (if (= big 0) 39 131056))
         (budget i64 (cond ((= mode 8) 819200) ((= mode 9) 268435456) ((= big 0) 131072) (t 8388608))))
    (if (= base 0) (return 0))
    (static-set! test_ps ps)
    (let* ((init i64 (if (or (= mode 6) (= mode 7)) (call-leaf init_probe_badexec base end ps argc width budget (if (= mode 7) (+ (+ base 128) 16777216) 12345))
                          (call-leaf init_probe base end ps argc width budget)))
           (status i64 (if (= init 0) (call-leaf probe_role) init))
           (ignored i64 (linux-syscall 94 status)))
      (return 0))))
