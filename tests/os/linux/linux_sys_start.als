;;; tests/os/linux/linux_sys_start.als -- Smallest AlienOS PAL and process entry over the als_linux_* leaves, for tests.
;;;
;;; test_linux_sys.aln links it with linux_sys_a64.als or linux_sys_x64.als, a _start thunk and the alienos build of
;;; linux_sys_live.aln into a static program without libc. One thread, so the context at ctx holds one word, the
;;; runtime's thread context, and a timespec at 16.

(extern-c als_linux_arch () -> i64 "als_linux_arch")
(extern-c als_linux_buf_read_u64 ((addr i64) (off i64)) -> i64 "als_linux_buf_read_u64")
(extern-c als_linux_buf_write_u64 ((addr i64) (off i64) (val i64)) -> i64 "als_linux_buf_write_u64")
(extern-c als_linux_mmap ((addr i64) (n i64) (prot i64) (flags i64) (fd i64) (off i64)) -> i64 "als_linux_mmap")
(extern-c als_linux_munmap ((addr i64) (n i64)) -> i64 "als_linux_munmap")
(extern-c als_linux_clock_gettime ((clk i64) (ts i64)) -> i64 "als_linux_clock_gettime")
(extern-c als_linux_getrandom ((buf i64) (n i64) (flags i64)) -> i64 "als_linux_getrandom")
(extern-c als_linux_write ((fd i64) (buf i64) (n i64)) -> i64 "als_linux_write")
(extern-c als_linux_exit_group ((code i64)) -> i64 "als_linux_exit_group")
(extern-c als_linux_sched_yield () -> i64 "als_linux_sched_yield")
(extern-c lt_set_ctx ((ctx i64)) -> i64 "lt_alienos_pal_set_ctx")
(extern-c lt_init () -> i32 "lt_alien_lib_init")
(extern-c lt_main () -> i64 "lt_main")

;; The 13 functions of the PAL (docs/designs/os/alien-os-target.md, Section 2.3). They pass on what the kernel returns.
(def alienos_pal_mmap ((ctx i64) (n i64) (sp i64)) -> i64
  (return (als_linux_mmap 0 n 3 34 -1 0)))

(def alienos_pal_munmap ((ctx i64) (addr i64) (n i64) (sp i64)) -> i64
  (return (als_linux_munmap addr n)))

(def alienos_pal_mprotect ((ctx i64) (addr i64) (n i64) (prot i64)) -> i64
  (return -38))

;; Nanoseconds of clock clk, or -errno.
(def- lt_clock ((ctx i64) (clk i64)) -> i64
  (let ((rc i64 (als_linux_clock_gettime clk (+ ctx 16))))
    (if (< rc 0) (return rc))
    (return (+ (* (als_linux_buf_read_u64 ctx 16) 1000000000) (als_linux_buf_read_u64 ctx 24)))))

(def alienos_pal_clock_ns ((ctx i64)) -> i64
  (return (call-leaf lt_clock ctx 1)))

(def alienos_pal_realtime_ns ((ctx i64)) -> i64
  (return (call-leaf lt_clock ctx 0)))

(def alienos_pal_getrandom ((ctx i64) (buf i64) (n i64) (sp i64)) -> i64
  (return (als_linux_getrandom buf n 0)))

(def alienos_pal_write ((ctx i64) (fd i64) (buf i64) (n i64)) -> i64
  (return (als_linux_write fd buf n)))

(def alienos_pal_exit ((ctx i64) (code i64) (sp i64)) -> i64
  (return (als_linux_exit_group code)))

(def alienos_pal_yield ((ctx i64)) -> i64
  (return (als_linux_sched_yield)))

(def alienos_pal_tid ((ctx i64) (sp i64)) -> i64
  (return 1))

(def alienos_pal_stack_limit ((ctx i64) (sp i64)) -> i64
  (return 0))

(def alienos_pal_tc_get ((ctx i64) (sp i64)) -> i64
  (return (als_linux_buf_read_u64 ctx 0)))

(def alienos_pal_tc_set ((ctx i64) (sp i64) (tc i64)) -> i64
  (return (als_linux_buf_write_u64 ctx 0 tc)))

;; Entry from _start: starts the runtime, runs the tests and exits with their result, or 90 to 93 if it can't.
(def lt_start ((sp i64) (machine i64)) -> i64
  (if (!= machine (als_linux_arch)) (return (als_linux_exit_group 90)))
  (let ((ctx i64 (als_linux_mmap 0 4096 3 34 -1 0)))
    (if (< ctx 0) (return (als_linux_exit_group 91)))
    (if (!= (lt_set_ctx ctx) 0) (return (als_linux_exit_group 92)))
    (if (!= (lt_init) 0) (return (als_linux_exit_group 93)))
    (return (als_linux_exit_group (lt_main)))))
