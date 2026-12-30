;;; tests/multi_target/leaf_cabi/abi_caller/leaves.als -- Functions under test for cabi_abi_caller_test.aln that take part in
;;; no arity family; kit.aln generates the others.

;; Return the argument unchanged, all 64 bits. A C function that returns int32_t may leave the upper half of the register
;; like this.
(def ac_word ((v i64)) -> i64 (return v))

;; Call back twice, so that a register lost in the first call spoils the second, and keep x across both.
(def ac_apply ((f (c-fn ((x i64) (y i32)) -> i64)) (x i64) (y i32)) -> i64
  (let ((a i64 (call-fn-ptr f x y)))
    (let ((b i64 (call-fn-ptr f a (- 0 7))))
      (return (+ (* x 3) (+ a b))))))

;; A callback for ac_apply that extends its second argument itself: 31 (31 * 7 + x) + y.
(def ac_cb ((x i64) (y i32)) -> i64 (return (+ (* (+ 217 x) 31) y)))

;; f32 parameters and an f32 result. The value is exact for small arguments: 3 v + x for each argument x, from v = 7.
(def ac_single ((a f32) (b f32) (c f32) (d f32) (e f32) (f f32) (g f32) (h f32)) -> f32
  (return (f32+ (f32* (f32+ (f32* (f32+ (f32* (f32+ (f32* (f32+ (f32* (f32+ (f32* (f32+ (f32* (f32+ (f32* 7.0 3.0)
    a) 3.0) b) 3.0) c) 3.0) d) 3.0) e) 3.0) f) 3.0) g) 3.0) h)))
