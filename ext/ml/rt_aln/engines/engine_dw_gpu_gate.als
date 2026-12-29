;;; Freestanding accounting of the DW-GPU Gate Z preload: armed host and CUDA counters, the caller log, the CUPTI buffer
;;; pool, callback and MEMORY2 classification, and fail-closed flush and drop errors. ext/ml/dw_gpu/dw_gate_z_preload.als
;;; calls it from inside malloc and CUPTI callbacks, so nothing here may allocate, call out or take a lock.
;;; State words (u64) in the 256-byte slice: [0] armed, [1] host allocs, [2] CUDA allocs, [3] CUPTI on, [4] CUPTI ok,
;;; [5] callbacks, [6] MEMORY2 records, [7] CUPTI errors, [8..15] host callers, [16..23] host sizes, [24..27] buffer used
;;; flags, [28] injected on, [29] injected flush rc, [30] injected drop rc, [31] injected dropped count.

;; Resets both allocation counters when arming, then publishes the armed flag with release semantics.
(def dw_gz_arm ((st (slice u8 mut)) (on i64)) -> i64
  (if (!= on 0)
    (progn
      (atomic-store-rel-u64! st 8 0)
      (atomic-store-rel-u64! st 16 0)))
  (atomic-store-rel-u64! st 0 (if (!= on 0) 1 0))
  (return 0))

;; Acquire-loads state word i, or 0 when i is out of range.
(def dw_gz_get ((st (slice u8 mut)) (i i64)) -> i64
  (if (or (< i 0) (> i 31))
    (return 0))
  (return (atomic-load-acq-u64 st (* i 8))))

;; Sequentially-consistent store of v into state word i (the CUPTI flags the C file used to hold as _Atomic int).
(def dw_gz_set ((st (slice u8 mut)) (i i64) (v i64)) -> i64
  (if (or (< i 0) (> i 31))
    (return 0))
  (atomic-store-u64! st (* i 8) v :seq-cst)
  (return 0))

;; Returns host caller i (which == 0) or its recorded size (which == 1); 0 outside the eight-entry log.
(def dw_gz_caller ((st (slice u8 mut)) (i i64) (which i64)) -> i64
  (if (or (< i 0) (> i 7))
    (return 0))
  (return (load-u64 st (* (+ (if (= which 0) 8 16) i) 8))))

;; Counts one host allocation when armed and not re-entrant, logging the first eight callers and sizes.
(def dw_gz_note_host ((st (slice u8 mut)) (ra i64) (sz i64) (in-hook i64)) -> i64
  (if (or (= (atomic-load-acq-u64 st 0) 0) (!= in-hook 0))
    (return 0))
  (let ((idx i64 (atomic-xadd-u64! st 8 1 :relaxed)))
    (if (u< idx 8)
      (progn
        (put-u64! st (* (+ 8 idx) 8) ra)
        (put-u64! st (* (+ 16 idx) 8) sz))))
  (return 1))

;; Counts one CUDA allocation when armed and not re-entrant.
(def dw_gz_note_cuda ((st (slice u8 mut)) (in-hook i64)) -> i64
  (if (or (= (atomic-load-acq-u64 st 0) 0) (!= in-hook 0))
    (return 0))
  (atomic-xadd-u64! st 16 1 :relaxed)
  (return 1))

;; Claims one of the four CUPTI activity buffers by CAS; returns its index, or -1 (and counts an error) when none is free.
(def dw_gz_cbuf_req ((st (slice u8 mut))) -> i64
  (let ((i i64 0))
    (while (< i 4)
      (if (= (atomic-cas-u64! st (* (+ 24 i) 8) 0 1) 0)
        (return i))
      (set! i (+ i 1))))
  (atomic-xadd-u64! st 56 1)
  (return -1))

;; Releases CUPTI buffer idx (ignored when out of range) and counts an error unless the record walk ended
;; with the CUPTI end-of-records status (12), exactly as the C callback did.
(def dw_gz_cbuf_done ((st (slice u8 mut)) (idx i64) (rc i64)) -> i64
  (if (!= rc 12)
    (atomic-xadd-u64! st 56 1))
  (if (and (>= idx 0) (< idx 4))
    (atomic-store-u64! st (* (+ 24 idx) 8) 0 :seq-cst))
  (return 0))

;; Counts one activity record when it is an armed MEMORY2 (kind 49) allocation (memory kind 1). The
;; record slice covers the two leading u32 words, and the second word is read only for MEMORY2 records.
(def dw_gz_rec ((st (slice u8 mut)) (rec (slice u8))) -> i64
  (if (or (< (len rec) 8) (!= (load-u32 rec 0) 49))
    (return 0))
  (if (and (= (load-u32 rec 4) 1) (!= (atomic-load-u64 st 24 :seq-cst) 0))
    (progn (atomic-xadd-u64! st 48 1) (return 1)))
  (return 0))

;; Counts one driver callback (domain 1, API-enter site 0) whose id is one of the six tracked
;; allocation entry points; the ids keep the numeric spelling the C callback used.
(def dw_gz_cb ((st (slice u8 mut)) (dom i64) (id i64) (site i64)) -> i64
  (if (or (= (atomic-load-u64 st 24 :seq-cst) 0) (!= site 0) (!= dom 1))
    (return 0))
  (if (or (= id 243) (= id 598) (= id 294) (= id 549) (= id 19) (= id 20))
    (progn (atomic-xadd-u64! st 40 1) (return 1)))
  (return 0))

;; Fail-closed flush/drop accounting: a flush error, a drop-query error, or any dropped records all count.
(def dw_gz_check_rc ((st (slice u8 mut)) (flush-rc i64) (drop-rc i64) (dropped i64)) -> i64
  (if (!= flush-rc 0)
    (atomic-xadd-u64! st 56 1))
  (cond
    ((!= drop-rc 0) (atomic-xadd-u64! st 56 1))
    ((u> dropped 0) (atomic-xadd-u64! st 56 dropped)))
  (return 0))

;; Zeroes the three CUPTI counters before a fresh armed window.
(def dw_gz_cupti_reset ((st (slice u8 mut))) -> i64
  (atomic-store-u64! st 40 0 :seq-cst)
  (atomic-store-u64! st 48 0 :seq-cst)
  (atomic-store-u64! st 56 0 :seq-cst)
  (return 0))

;; Stores one fault-injection setup (test-only flush/drop results) in the state slice.
(def dw_gz_inject ((st (slice u8 mut)) (on i64) (fr i64) (drc i64) (dr i64)) -> i64
  (atomic-store-u64! st 224 on :seq-cst)
  (atomic-store-u64! st 232 fr :seq-cst)
  (atomic-store-u64! st 240 drc :seq-cst)
  (atomic-store-u64! st 248 dr :seq-cst)
  (return 0))
