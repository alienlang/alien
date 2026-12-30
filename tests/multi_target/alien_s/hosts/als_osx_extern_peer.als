;;; Pure-Alien C-ABI peer for als_osx_extern_test.aln's live lane. Implements
;;; the `objc_msgSend` and `c_add_f64` stand-ins that the old `run-multi.c`
;;; provided, over two words of static storage. The SUT links its
;;; `objc_msgSend` reference to `guard_objc_msgSend` (via
;;; `-Wl,--defsym=objc_msgSend=guard_objc_msgSend`), whose guard calls
;;; `objc_msgSend_real` here; likewise for `c_add_f64`. No C is compiled.
;;;
;;; Everything is 64-bit integer arithmetic, which is bit-identical to the
;;; old `unsigned long` peer, so no int/uint conversions appear anywhere.
;;; `g` accumulates the third word (low-32-bit-masked when the selector is
;;; 999), `r` is the running sum (recomputed from the masked word plus
;;; `d * 100` for selector 999, gated on the first word being 10), and
;;; `last_a` records the first word.

(static-i64 g 0)
(static-i64 last_a 0)

;; Low 32 bits of `c` as a signed value (the old `(int32_t)c`).
(def- mask32 ((c i64)) -> i64
  (let ((w i64 (bit-and c 4294967295)))
    (return (if (>= w 2147483648) (- w 4294967296) w))))

(def objc_msgSend_real ((a i64) (b i64) (c i64) (d f64)) -> i64
  (if (= b 999)
    (progn
      (static-set! g (+ (static-get g) (call-leaf mask32 c)))
      (let ((m i64 (+ (call-leaf mask32 c) (f64->i64 (f64* d 100.0)))))
        (static-set! last_a a)
        (return (if (= a 10) m 0))))
    (progn
      (static-set! g (+ (static-get g) c))
      (static-set! last_a a)
      (return (+ (+ (+ a b) c) (static-get g))))))

(def c_add_f64_real ((a f64) (b f64)) -> f64
  (return (f64+ a b)))

(def get_g () -> i64 (return (static-get g)))
(def get_last_a () -> i64 (return (static-get last_a)))
