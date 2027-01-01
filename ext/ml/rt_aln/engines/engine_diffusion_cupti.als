;;; Freestanding callback classification and hit counters of the diffusion CUPTI gate. The Pure-Alien gate
;;; (ext/ml/rt_aln/cuda/ad_cupti_gate_pure.aln) calls it on CUDA driver threads with a table it matches by CUPTI
;;; name, so CUPTI itself stays the authority for ids.
;;; State words (u64) in the 88-byte slice: [0] armed, [1..10] hits of the ten CUDA families. Table entries are 12 bytes:
;;; u32 domain class (0 runtime API, 1 driver API), u32 callback id, u32 family.

;; Zeroes all ten family counters with sequentially-consistent stores, then arms the window.
(def ad_cgl_arm ((st (slice u8 mut))) -> i64
  (let ((i i64 1))
    (while (<= i 10)
      (atomic-store-u64! st (* i 8) 0 :seq-cst)
      (set! i (+ i 1))))
  (atomic-store-u64! st 0 1 :seq-cst)
  (return 0))

;; Returns 1 iff the window is armed, so the callback can skip touching driver data when it is not.
(def ad_cgl_armed ((st (slice u8 mut))) -> i64
  (return (atomic-load-u64 st 0 :relaxed)))

;; Disarms the window and keeps the counters for inspection.
(def ad_cgl_disarm ((st (slice u8 mut))) -> i64
  (atomic-store-u64! st 0 0 :seq-cst)
  (return 0))

;; Returns the hits of family fam, or 0 when fam is outside the ten CUDA families.
(def ad_cgl_hits ((st (slice u8 mut)) (fam i64)) -> i64
  (if (or (< fam 0) (> fam 9))
    (return 0))
  (return (atomic-load-u64 st (* (+ fam 1) 8) :seq-cst)))

;; Classifies one API-enter callback against the header-built table and counts its family when armed.
;; Returns the family, or -1 when disarmed or the callback is not an allocation entry point.
(def ad_cgl_record ((st (slice u8 mut)) (tab (slice u8)) (dom i64) (id i64)) -> i64
  (if (= (atomic-load-u64 st 0 :relaxed) 0)
    (return -1))
  (let ((off i64 0))
    (while (<= (+ off 12) (len tab))
      (if (and (= (load-u32 tab off) dom) (= (load-u32 tab (+ off 4)) id))
        (let ((fam i64 (load-u32 tab (+ off 8))))
          (if (u> fam 9)
            (return -1))
          (atomic-xadd-u64! st (* (+ fam 1) 8) 1 :relaxed)
          (return fam)))
      (set! off (+ off 12))))
  (return -1))
