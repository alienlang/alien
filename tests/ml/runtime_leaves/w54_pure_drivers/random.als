;;; tests/ml/runtime_leaves/w54_pure_drivers/random.als -- The xorshift64* generator of the drivers, which needs
;;; wrapping multiplication and one word of state.

(static-i64 state 1)

;; Seeds the generator.
(def w54_seed ((v i64)) -> i64
  (static-set! state v)
  (return 0))

;; The state, which tells how many numbers were drawn.
(def w54_state () -> i64 (return (static-get state)))

;; Next word.
(def w54_rnd () -> i64
  (let ((x i64 (static-get state)))
    (set! x (bit-xor x (shr x 12)))
    (set! x (bit-xor x (shl x 25)))
    (set! x (bit-xor x (shr x 27)))
    (static-set! state x)
    (return (* x 2685821657736338717))))

;; Next word modulo n, both unsigned.
(def w54_pick ((n i64)) -> i64 (return (urem (call-leaf w54_rnd) n)))
