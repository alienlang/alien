;;; tests/ml/ffi/host_leaves/w11_pure_drivers/w7b_state.als -- Process-wide words and exact f32 math.
;;; Plain Alien has no mutable globals, so the fake driver keeps its queue and counters here.
;;; The f32 helpers matter just as much: plain Alien arithmetic is f64, and rounding a quotient or
;;; a square root twice doesn't always give the f32 answer production computed.

(static-buf w7b_words 8192 :align 8)

;; Word i; an index outside the block traps.
(def w7b_word ((i i64)) -> i64
  (return (atomic-load-acq-u64 w7b_words (* i 8))))

;; Stores v in word i.
(def w7b_word_set ((i i64) (v i64)) -> i64
  (atomic-store-rel-u64! w7b_words (* i 8) v)
  (return 0))

;; One f32 operation on bit patterns, so NaNs and subnormals survive the trip.
(def w7b_f32_add ((a i64) (b i64)) -> i64
  (return (f32->bits (f32+ (bits->f32 a) (bits->f32 b)))))
(def w7b_f32_sub ((a i64) (b i64)) -> i64
  (return (f32->bits (f32- (bits->f32 a) (bits->f32 b)))))
(def w7b_f32_mul ((a i64) (b i64)) -> i64
  (return (f32->bits (f32* (bits->f32 a) (bits->f32 b)))))
(def w7b_f32_div ((a i64) (b i64)) -> i64
  (return (f32->bits (f32/ (bits->f32 a) (bits->f32 b)))))
(def w7b_f32_sqrt ((a i64)) -> i64
  (return (f32->bits (f32-sqrt (bits->f32 a)))))
(def w7b_i64_f32 ((a i64)) -> i64
  (return (f32->bits (i64->f32 a))))
