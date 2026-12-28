;;; malloc, calloc, realloc, posix_memalign and aligned_alloc for the AlienMoE driver, in front of those of glibc. They
;;; count calls from every thread while the driver watches, and refuse one calloc on request. The build binds the glibc_
;;; names. memalign, valloc, pvalloc and mmap are not counted: the engine calls none of them.
;;;
;;; This file is skipped under Valgrind, which puts its own allocator in place of these five functions. AddressSanitizer does
;;; not start with them, so a build for it must rename them with objcopy. In both cases nothing is counted or refused: the
;;; driver sees that and skips the checks of the race and of the refusal, and its checks for zero calls prove nothing. The
;;; suite pins the number of checks, so it cannot pass that way.

(extern-leaf glibc_malloc ((n i64)) -> i64)
(extern-leaf glibc_calloc ((n i64) (size i64)) -> i64)
(extern-leaf glibc_realloc ((p i64) (n i64)) -> i64)
(extern-leaf glibc_memalign ((align i64) (n i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_yield "sched_yield" () -> i64)
(extern-leaf c_thread "pthread_create" ((th i64) (attr i64) (body i64) (arg i64)) -> i64)
(extern-leaf c_join "pthread_join" ((th i64) (ret i64)) -> i64)
(extern-leaf moe_mock_count ((k i64)) -> i64)

;; Any thread may allocate, so these two are atomic. The rest belongs to the thread of the driver.
(static-i64 watching 0 :atomic)
(static-i64 calls 0 :atomic)
(static-i64 armed 0)
(static-i64 queries 0)
(static-i64 refusals 0)

;; Starts to count calls from zero when on is 1. Always returns the count so far.
(def alloc_watch ((on i64)) -> i64
  (if (= on 1) (static-atomic-store! calls 0))
  (static-atomic-store! watching on)
  (return (static-atomic-load calls)))
;; Counts one call if the driver watches.
(def- count () -> i64 (return (static-atomic-xadd! calls (static-atomic-load watching))))

;; Refuses the first calloc(1, 8) that comes after another query of device attribute 16, the first scratch cell of
;; cuCtxGetCurrent in a create call.
(def alloc_refuse_one () -> i64
  (static-set! queries (call-leaf moe_mock_count 2))
  (static-set! armed 1)
  (return 0))

;; How many blocks have been refused.
(def alloc_refusals () -> i64 (return (static-get refusals)))

(def malloc ((n i64)) -> i64
  (call-leaf count)
  (return (call-leaf glibc_malloc n)))
(def realloc ((p i64) (n i64)) -> i64
  (call-leaf count)
  (return (call-leaf glibc_realloc p n)))
(def calloc ((n i64) (size i64)) -> i64
  (call-leaf count)
  (if (and (= (static-get armed) 1) (= n 1) (= size 8))
    (if (> (call-leaf moe_mock_count 2) (static-get queries))
      (progn
        (static-set! armed 0)
        (static-set! refusals (+ (static-get refusals) 1))
        (return 0))))
  (return (call-leaf glibc_calloc n size)))
;; Stores a block of n bytes, aligned to align, at out. Returns 0, EINVAL or ENOMEM.
(def posix_memalign ((out (ptr u64 mut)) (align i64) (n i64)) -> i64
  (call-leaf count)
  (if (or (u< align 8) (!= (bit-and align (- align 1)) 0)) (return 22))
  (let ((p i64 (call-leaf glibc_memalign align n)))
    (if (= p 0) (return 12))
    (ptr-put-u64! out 0 p)
    (return 0)))
(def aligned_alloc ((align i64) (n i64)) -> i64
  (call-leaf count)
  (return (call-leaf glibc_memalign align n)))

;; ---- Four threads that allocate at once ----

(static-i64 ready 0 :atomic)
(static-i64 failed 0 :atomic)
(static-buf threads 32 :align 8)
(def- words ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))

;; Calls each of the five functions rounds times, once all threads and the driver are ready.
(def- allocate ((rounds i64)) -> i64
  (static-atomic-xadd! ready 1)
  (while (< (static-atomic-load ready) 5) (call-leaf c_yield))
  (let ((i i64 0) (p i64 0) (q i64 0))
    (while (< i rounds)
      (set! p (call-leaf realloc (call-leaf malloc 8) 16))
      (let-mv ((cell (ptr u64 mut)) (z i64)) (call-leaf words p)
        (if (!= (call-leaf posix_memalign cell 64 64) 0) (static-atomic-xadd! failed 1))
        (set! q (ptr-load-u64 cell z)))
      (if (!= (bit-and q 63) 0) (static-atomic-xadd! failed 1))
      (call-leaf c_free q)
      (call-leaf c_free p)
      (call-leaf c_free (call-leaf calloc 2 8))
      (call-leaf c_free (call-leaf aligned_alloc 64 64))
      (set! i (+ i 1)))
    (return 0)))
(const-ptr-table race ((static-addr threads) (leaf-addr allocate)))

;; Runs four threads of 5 * rounds calls each. Returns how many calls were counted, or -1 if anything failed.
(def alloc_watch_race ((rounds i64)) -> i64
  (let ((i i64 0) (n i64 0))
    (static-atomic-store! ready 0)
    (while (< i 4)
      (if (!= (bit-and (call-leaf c_thread (+ (table-ref race 0) (shl i 3)) 0 (table-ref race 1) rounds) 0xffffffff) 0)
        (return -1))
      (set! i (+ i 1)))
    (call-leaf alloc_watch 1)
    (static-atomic-xadd! ready 1)
    (set! i 0)
    (while (< i 4)
      (call-leaf c_join (load-u64 threads (shl i 3)) 0)
      (set! i (+ i 1)))
    (set! n (call-leaf alloc_watch 0))
    (return (if (= (static-atomic-load failed) 0) n -1))))
