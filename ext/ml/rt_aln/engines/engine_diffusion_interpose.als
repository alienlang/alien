;;; Freestanding policy of the diffusion LD_PRELOAD allocation audit: one-time resolver state, the armed window, hit
;;; counters, the bootstrap pool and the driver caller filter. ext/ml/diffusion/ad_malloc_interpose.als calls it from inside
;;; malloc, so nothing here may allocate, call out or take a lock.
;;; State words (u64) in the 128-byte slice: [0] armed, [1] init (0 uninit, 1 resolving, 2 ready), [2] boot_off, [3..9] hits.

;; Acquire-loads the resolver state word (0 uninit, 1 resolving, 2 ready).
(def ad_ia_init_state ((st (slice u8 mut))) -> i64
  (return (atomic-load-acq-u64 st 8)))

;; Claims the one-time symbol resolution (CAS 0 -> 1): returns 1 for the winning thread, else 0.
(def ad_ia_init_begin ((st (slice u8 mut))) -> i64
  (if (= (atomic-cas-u64! st 8 0 1) 0)
    (return 1))
  (return 0))

;; Publishes the resolved real_* pointers with release semantics (state 2).
(def ad_ia_init_done ((st (slice u8 mut))) -> i64
  (atomic-store-rel-u64! st 8 2)
  (return 0))

;; Returns 1 iff the replay window is armed (acquire load).
(def ad_ia_armed ((st (slice u8 mut))) -> i64
  (return (atomic-load-acq-u64 st 0)))

;; Zeroes all 7 per-family hit counters, then arms the replay window.
(def ad_ia_arm ((st (slice u8 mut))) -> i64
  (let ((i i64 0))
    (while (< i 7)
      (atomic-store-rel-u64! st (+ 24 (* i 8)) 0)
      (set! i (+ i 1))))
  (atomic-store-rel-u64! st 0 1)
  (return 0))

;; Disarms the replay window (counters are kept for inspection).
(def ad_ia_disarm ((st (slice u8 mut))) -> i64
  (atomic-store-rel-u64! st 0 0)
  (return 0))

;; Records one hit for allocation family fam in [0, 7).
(def ad_ia_hit ((st (slice u8 mut)) (fam i64)) -> i64
  (if (or (< fam 0) (>= fam 7))
    (return 0))
  (atomic-xadd-u64! st (+ 24 (* fam 8)) 1)
  (return 1))

;; Returns the hit count of family fam, or the sum over all 7 families when fam is out of range.
(def ad_ia_hits ((st (slice u8 mut)) (fam i64)) -> i64
  (if (and (>= fam 0) (< fam 7))
    (return (atomic-load-acq-u64 st (+ 24 (* fam 8)))))
  (let ((i i64 0)
        (tot i64 0))
    (while (< i 7)
      (set! tot (+ tot (atomic-load-acq-u64 st (+ 24 (* i 8)))))
      (set! i (+ i 1)))
    (return tot)))

;; Carves a 16-byte-rounded block (raw == 0 takes 16 B) from a pool of pool bytes via CAS on boot_off.
;; Returns the byte offset of the block, or -1 when raw/total exceeds the pool or the cursor is corrupted.
(def ad_ia_boot_alloc ((st (slice u8 mut)) (raw i64) (pool i64)) -> i64
  (if (u> raw pool)
    (return -1))
  (let ((tot i64 (if (= raw 0) 16 (bit-and (+ raw 15) (bit-not 15)))))
    (if (u> tot pool)
      (return -1))
    (let ((cur i64 (atomic-load-acq-u64 st 16)))
      (while (>= pool 0)
        (if (or (u> cur pool) (u> tot (- pool cur)))
          (return -1))
        (let ((prev i64 (atomic-cas-u64! st 16 cur (+ cur tot))))
          (if (= prev cur)
            (return cur))
          (set! cur prev)))
      (return -1))))

;; Returns the byte index just after the last '/' in path (0 when none).
(def- ad_ia_base_start ((path (slice u8))) -> i64
  (let ((i i64 0)
        (b i64 0))
    (while (< i (len path))
      (if (= (load-u8 path i) 47)
        (set! b (+ i 1)))
      (set! i (+ i 1)))
    (return b)))

;; Returns 1 iff path has basename "libcuda.*" or "libcupti.*" (NVIDIA driver / CUPTI trampoline callers whose
;; own allocations are excluded from the audit); every other caller is counted. C ABI: (const char *, int64_t len).
(def ad_ia_is_driver_lib ((path (slice u8))) -> i64
  (let* ((n i64 (len path))
         (b i64 (call-leaf ad_ia_base_start path)))
    (if (< (- n b) 8)
      (return 0))
    (if (and (= (load-u8 path b) 108) (= (load-u8 path (+ b 1)) 105) (= (load-u8 path (+ b 2)) 98)
             (= (load-u8 path (+ b 3)) 99) (= (load-u8 path (+ b 4)) 117))
      (progn
        (if (and (= (load-u8 path (+ b 5)) 100) (= (load-u8 path (+ b 6)) 97) (= (load-u8 path (+ b 7)) 46))
          (return 1))
        (if (and (>= (- n b) 9) (= (load-u8 path (+ b 5)) 112) (= (load-u8 path (+ b 6)) 116)
                 (= (load-u8 path (+ b 7)) 105) (= (load-u8 path (+ b 8)) 46))
          (return 1))))
    (return 0)))

;; Returns the offset of p inside a pool of pool bytes at base, or -1 when p points elsewhere.
;; Addresses arrive as words, so the comparison has no cross-object pointer semantics to worry about.
(def ad_ia_pool_off ((base i64) (p i64) (pool i64)) -> i64
  (if (and (u>= p base) (u< p (+ base pool)))
    (return (- p base)))
  (return -1))

;; Returns n * sz for a bootstrap calloc, or -1 when the product would wrap (any product too large
;; for the pool fails the same way in the caller).
(def ad_ia_calloc_bytes ((n i64) (sz i64)) -> i64
  (if (and (!= n 0) (u> sz (udiv 0xffffffffffffffff n)))
    (return -1))
  (return (* n sz)))

;; Copies a bootstrap realloc within the pool: at most sz bytes, and never past the new block when
;; it follows the old one, nor past the pool end. So no byte is written before it is read, in whatever order the blocks
;; lie. Returns the byte count copied.
(def ad_ia_boot_copy ((pool (slice u8 mut)) (p i64) (np i64) (sz i64)) -> i64
  (let* ((avail i64 (- (if (> np p) np (len pool)) p))
         (n i64 (if (u< sz avail) sz avail))
         (i i64 0))
    (while (< i n)
      (put! pool (+ np i) (at pool (+ p i)))
      (set! i (+ i 1)))
    (return n)))

;; Copies a bootstrap block at p out to the room bytes at dst, clamped unsigned to the pool end. dst is an address from the
;; real allocator, so it arrives as a pointer: a leaf can't make a writable slice of one.
(def ad_ia_pool_copy_out ((dst (ptr u8 mut)) (room i64) (pool (slice u8)) (p i64)) -> i64
  (if (or (< p 0) (> p (len pool)))
    (return 0))
  (let* ((avail i64 (- (len pool) p))
         (n i64 (if (u< room avail) room avail))
         (i i64 0))
    (while (< i n)
      (ptr-put-u8! dst i (at pool (+ p i)))
      (set! i (+ i 1)))
    (return n)))
