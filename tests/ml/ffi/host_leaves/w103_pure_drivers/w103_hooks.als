;;; tests/ml/ffi/host_leaves/w103_pure_drivers/w103_hooks.als
;;; Freestanding Typed Alien-S callback hooks for W2F/W2H pure-Alien host drivers.
;;; Zero C; cross-compiles cleanly for x86-64-linux and aarch64-linux with --verify-ir.

(static-i64 h2d_count 0)
(static-buf h2d_vals 64 :align 8)
(static-i64 h2d_expect_len 64)
(static-i64 h2d_bad 0)
(static-i64 h2d_last_dev 0)
(static-i64 optim_img_size 0)
(static-i64 optim_step_off 0)
(static-i64 optim_sync_cnt 0)
(static-i64 optim_read_cnt 0)
(static-i64 optim_read_bad 0)

;; Configure expected HtoD byte count and reset recorded words.
(def w103_h2d_reset ((expect_len i64)) -> i64
  (static-set! h2d_count 0)
  (static-set! h2d_expect_len expect_len)
  (static-set! h2d_bad 0)
  (static-set! h2d_last_dev 0)
  (let ((i i64 0))
    (while (< i 64)
      (put-u64! h2d_vals i 0)
      (set! i (+ i 8))))
  (return 0))

;; View a raw pointer address as a readable byte pointer.
(def- as_u8p ((a i64)) -> (values (ptr u8) i64) (return (values a 0)))

;; View a raw pointer address as a mutable byte pointer.
(def- as_u8p_mut ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))

;; Fake cuMemcpyHtoD_v2: checks byte length, copies 16 i32 values into h2d_vals, records dev ptr.
(def w103_fake_h2d ((dev i64) (src i64) (n i64)) -> i32
  (static-set! h2d_last_dev dev)
  (if (!= n (static-get h2d_expect_len))
    (progn
      (static-set! h2d_bad 1)
      (return 1)))
  (let-mv ((p (ptr u8)) (z i64)) (call-leaf as_u8p src)
    (let ((i i64 z))
      (while (and (< i n) (< i 64))
        (put-u8! h2d_vals i (ptr-load-u8 p i))
        (set! i (+ i 1)))))
  (static-set! h2d_count (shr n 2))
  (return 0))

;; Number of i32 words uploaded by the last w103_fake_h2d call.
(def w103_h2d_count () -> i64
  (return (static-get h2d_count)))

;; Non-zero if w103_fake_h2d saw an unexpected byte count.
(def w103_h2d_bad () -> i64
  (return (static-get h2d_bad)))

;; Last device pointer passed to w103_fake_h2d (unsigned 64-bit bits).
(def w103_h2d_last_dev () -> i64
  (return (static-get h2d_last_dev)))

;; Read uploaded i32 value at index i.
(def w103_h2d_val ((i i64)) -> i64
  (if (or (< i 0) (>= i 16)) (return -1))
  (let ((v i64 (load-u32 h2d_vals (shl i 2))))
    (if (>= v 2147483648) (return (- v 4294967296)))
    (return v)))

;; Configure RtOptimStateImg size and step field offset for w103_plan_read.
(def w103_optim_cfg ((img_size i64) (step_off i64)) -> i64
  (static-set! optim_img_size img_size)
  (static-set! optim_step_off step_off)
  (static-set! optim_sync_cnt 0)
  (static-set! optim_read_cnt 0)
  (static-set! optim_read_bad 0)
  (return 0))

;; Fake cuStreamSynchronize returning CUDA_SUCCESS.
(def w103_plan_sync ((stream i64)) -> i32
  (static-set! optim_sync_cnt (+ (static-get optim_sync_cnt) 1))
  (return 0))

;; Fake cuMemcpyDtoH_v2 returning an RtOptimStateImg with step = 16777216.0f (0x4b800000).
(def w103_plan_read ((dst i64) (dev i64) (n i64)) -> i32
  (let ((sz i64 (static-get optim_img_size))
        (off i64 (static-get optim_step_off)))
    (if (!= n sz)
      (progn
        (static-set! optim_read_bad 1)
        (return 1)))
    (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8p_mut dst)
      (let ((i i64 z))
        (while (< i n)
          (ptr-put-u8! p i 0)
          (set! i (+ i 1))))
      (if (and (>= off 0) (<= (+ off 4) n))
        (progn
          (ptr-put-u8! p off 0)
          (ptr-put-u8! p (+ off 1) 0)
          (ptr-put-u8! p (+ off 2) 128)
          (ptr-put-u8! p (+ off 3) 75))))
    (static-set! optim_read_cnt (+ (static-get optim_read_cnt) 1))
    (return 0)))

;; Count of w103_plan_read calls.
(def w103_optim_read_cnt () -> i64
  (return (static-get optim_read_cnt)))

;; Non-zero if w103_plan_read saw an unexpected byte count.
(def w103_optim_read_bad () -> i64
  (return (static-get optim_read_bad)))
