;;; tests/otel/lib_hosts/shard_unmap_host.als -- Native host that refuses up to two worker-shard unmaps while a failed alien_lib_init
;;; rolls back. It checks that the refused shards hold spans of worker threads, and that the next run gives back those very
;;; mappings. Shards are 2,101,248, 1,576,960, 1,052,672 or 790,528 bytes long. Refusal is content-addressed: a shard unmap
;;; is refused only when the mapping itself holds worker spans and no main span, so the refused set is deterministic no
;;; matter in which order the rollback unmaps the shards.

(extern-leaf lib_init "c_alien_lib_init" () -> i32)
(extern-leaf lib_thread_detach "c_alien_lib_thread_detach" () -> i32)
(extern-leaf lib_shutdown "c_alien_lib_shutdown" () -> i32)
(extern-leaf ps_recover_and_drain () -> i64)

(extern-leaf c_munmap "munmap" ((a i64) (n i64)) -> i32)
(extern-leaf ask_for_workers () -> i64)
(extern-leaf span_name_in ((a c-ptr) (n u64) (main-span i64)) -> i64)
(extern-leaf cell_get ((i i64)) -> i64)
(extern-leaf cell_set ((i i64) (v i64)) -> void)
(extern-leaf cell_count ((i i64)) -> i64)
(extern-leaf trap_arg0 ((uc c-ptr)) -> i64)
(extern-leaf trap_arg1 ((uc c-ptr)) -> i64)
(extern-leaf trap_result ((uc c-ptr) (v i64)) -> void)
(extern-leaf trap_munmap ((handler c-ptr) (len0 i64) (len1 i64) (len2 i64) (len3 i64)) -> i64)

;; Shared words: 0 the library should fail to start, 1 refusing, 2 shard unmaps so far, 3 refused ones, 4 and 6 their addresses,
;; 5 and 7 their lengths, 8 later unmaps of shards, 9 which refused ones are among them (bits 0 and 1).
(def host_fail_init () -> i64 (return (call-leaf cell_get 0)))
(def host_arm_deny () -> i64 (call-leaf cell_set 1 1) (return 0))

;; Unmaps [a, a+n) in calls of at most 65,536 bytes, which the filter lets through. Returns 0, or -EPERM if one failed.
(def- unmap-pieces ((a i64) (n i64)) -> i64
  (let ((off i64 0) (rc i64 0))
    (while (< off n)
      (if (!= (call-leaf c_munmap (+ a off) (if (> (- n off) 65536) 65536 (- n off))) 0) (set! rc -1))
      (set! off (+ off 65536)))
    (return rc)))

;; Notes that [a, a+n) was unmapped after a refusal, and whether it is refused mapping 0 or 1.
(def- note-reclaimed ((a i64) (n i64)) -> void
  (call-leaf cell_count 8)
  (if (and (= a (call-leaf cell_get 4)) (= n (call-leaf cell_get 5))) (call-leaf cell_set 9 (bit-or (call-leaf cell_get 9) 1)))
  (if (and (= a (call-leaf cell_get 6)) (= n (call-leaf cell_get 7))) (call-leaf cell_set 9 (bit-or (call-leaf cell_get 9) 2)))
  (return))

;; A byte pointer to address a, for pure reads of a mapping the kernel is about to unmap.
(def- byte-ptr ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))

;; 1 when the n bytes at a hold the worker span name "xw.s" but not the main span name "xw.main". Pure reads
;; only, so it is safe in the trap handler. "xw.s" is bytes 120 119 46 115, "xw.main" is 120 119 46 109 97 105 110.
(def- holds-worker-only ((a i64) (n i64)) -> i64
  (let-mv ((q (ptr u8 mut)) (unused i64)) (call-leaf byte-ptr a)
    (let ((i i64 0) (s i64 0))
      (while (< i n)
        (if (= (ptr-load-u8 q i) 120)
          (progn
            (if (and (<= (+ i 7) n)
                     (= (ptr-load-u8 q (+ i 1)) 119) (= (ptr-load-u8 q (+ i 2)) 46)
                     (= (ptr-load-u8 q (+ i 3)) 109) (= (ptr-load-u8 q (+ i 4)) 97)
                     (= (ptr-load-u8 q (+ i 5)) 105) (= (ptr-load-u8 q (+ i 6)) 110))
              (return 0))
            (if (and (<= (+ i 4) n)
                     (= (ptr-load-u8 q (+ i 1)) 119) (= (ptr-load-u8 q (+ i 2)) 46)
                     (= (ptr-load-u8 q (+ i 3)) 115))
              (set! s 1))))
        (set! i (+ i 1)))
      (return s))))

;; Result of a shard unmap at [a, a+n): -1 (refuse) for the first two worker-only shards while refusing, else 1.
(def- refusal ((a i64) (n i64)) -> i64
  (if (= (call-leaf cell_get 1) 0) (return 1))
  (if (>= (call-leaf cell_get 3) 2) (return 1))
  (if (= (call-leaf holds-worker-only a n) 0) (return 1))
  (let ((i i64 (call-leaf cell_get 3)))
    (if (< i 2) (progn (call-leaf cell_set (+ 4 (* 2 i)) a) (call-leaf cell_set (+ 5 (* 2 i)) n))))
  (call-leaf cell_count 3)
  (return -1))

;; SIGSYS handler. Another length than that of a shard gets -ENOSYS.
(def- on_munmap ((sig i32) (info c-ptr) (uc c-ptr)) -> void
  (let ((a i64 (call-leaf trap_arg0 uc))
        (n i64 (call-leaf trap_arg1 uc))
        (r i64 -38))
    (if (or (= n 2101248) (= n 1576960) (= n 1052672) (= n 790528))
      (progn
        (set! r (call-leaf refusal a n))
        (call-leaf cell_count 2)
        (if (= r 1)
          (progn
            (set! r (call-leaf unmap-pieces a n))
            (if (and (= r 0)
                  (= (call-leaf cell_get 1) 0)
                  (> (call-leaf cell_get 3) 0))
              (call-leaf note-reclaimed a n))))))
    (call-leaf trap_result uc r))
  (return))
(const-ptr-table handlers ((leaf-addr on_munmap)))

;; Each refused mapping is still there, holds the span name of the workers and not that of the main thread. 0, or 8 or 9.
(def- check-refused ((refused i64)) -> i64
  (let ((i i64 0) (a i64 0) (n i64 0))
    (while (< i refused)
      (set! a (call-leaf cell_get (+ 4 (* 2 i))))
      (set! n (call-leaf cell_get (+ 5 (* 2 i))))
      (if (= a 0) (return 8))
      (if (!= (call-leaf span_name_in a n 0) 1) (return 8))
      (if (!= (call-leaf span_name_in a n 1) 0) (return 9))
      (set! i (+ i 1)))
    (return 0)))

;; Entry of the program. Returns 0, 77 without seccomp, or the number of the first check that failed.
(def host_main () -> i32
  (if (!= (call-leaf ask_for_workers) 1) (return 10))
  (call-leaf cell_set 0 1)
  ;; trap_munmap answers 1 on success, 0 without kernel filters, or the 77 skip sentinel on AArch64.
  (if (!= (call-leaf trap_munmap (table-ref handlers 0) 2101248 1576960 1052672 790528) 1) (return 77))
  (if (= (call-leaf lib_init) 0) (return 1))
  (let ((refused i64 (call-leaf cell_get 3))
        (bad i64 0))
    (if (or (< refused 1) (> refused 2) (< (call-leaf cell_get 2) 2))
      (return 2))
    (set! bad (call-leaf check-refused refused))
    (if (!= bad 0) (return bad))
    (call-leaf cell_set 0 0)
    (call-leaf cell_set 1 0)
    (if (!= (call-leaf lib_init) 0) (return 3))
    (if (!= (call-leaf ps_recover_and_drain) 1) (return 4))
    (if (< (call-leaf cell_get 8) refused) (return 5))
    (if (!= (call-leaf cell_get 9) (- (shl 1 refused) 1)) (return 5)))
  (if (!= (call-leaf lib_thread_detach) 0) (return 6))
  (return (if (= (call-leaf lib_shutdown) 0) 0 7)))
