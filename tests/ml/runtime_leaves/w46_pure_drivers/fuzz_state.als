;;; State that needs wrapping 64-bit arithmetic or must not allocate: the generator of the fuzz tests, and the CUDA
;;; event wait that the snapshot writer calls on a thread of its own, where no Alien callback may run.

(static-i64 state 0)
(static-i64 synced 0)
(static-i64 known_a 0)
(static-i64 known_b 0)

;; Starts the generator.
(def w46_seed ((v i64)) -> i64
  (static-set! state v)
  (return 0))

;; Next word of the linear congruential generator, modulo 2^64.
(def w46_next () -> i64
  (static-set! state (+ (* (static-get state) 6364136223846793005) 1442695040888963407))
  (return (static-get state)))

;; Fills p with the low bytes of the next words.
(def w46_fill_bytes ((p (slice u8 mut))) -> i64
  (let ((i i64 0))
    (while (< i (len p))
      (put! p i (bit-and (call-leaf w46_next) 255))
      (set! i (+ i 1)))
    (return 0)))

;; Fills p with operand words: three of four are below 32, and the others have any size.
(def w46_fill_operand ((p (slice u8 mut))) -> i64
  (let ((i i64 0))
    (while (<= (+ i 8) (len p))
      (let ((r i64 (call-leaf w46_next)))
        (put-u64! p i (if (!= (bit-and r 24) 0) (bit-and (shr r 5) 31) (shr r (bit-and r 7)))))
      (set! i (+ i 8)))
    (return 0)))

;; Fills p with call frame words. Half of the operand descriptions are valid ones of a CUDA tensor.
(def w46_fill_frame ((p (slice u8 mut))) -> i64
  (let ((k i64 0))
    (while (<= (+ (* k 8) 8) (len p))
      (let ((r i64 (call-leaf w46_next)))
        (put-u64! p (* k 8)
          (cond
            ((and (>= k 21) (= (urem k 3) 0) (!= (bit-and r 64) 0)) (bit-or 3 (shl (bit-and (shr r 7) 1) 11)))
            ((!= (bit-and r 7) 0) (bit-and (shr r 3) 31))
            (else (shr r (bit-and (shr r 3) 31))))))
      (set! k (+ k 1)))
    (return 0)))

;; The events that a snapshot may wait for.
(def w46_know_events ((a i64) (b i64)) -> i64
  (static-set! known_a a)
  (static-set! known_b b)
  (return 0))

;; cuEventSynchronize: CUDA_ERROR_INVALID_HANDLE for any other event.
(def w46_event_sync ((event i64)) -> i64
  (if (and (!= event (static-get known_a)) (!= event (static-get known_b))) (return 400))
  (static-set! synced (+ (static-get synced) 1))
  (return 0))

;; How often it succeeded. The writer thread is idle when the driver asks.
(def w46_events_synced () -> i64 (return (static-get synced)))
