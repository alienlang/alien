;;; tests/ml/pure_drivers/base.als
;;; Shared first part of the Typed Alien-S test drivers: C library imports, memory access by address, exact-size blocks and text.
;;; Nothing here keeps state, so several threads may use all of it at once. als_object.aln joins this file with a driver.

(extern-leaf c_malloc "malloc" ((n i64)) -> i64)
(extern-leaf c_calloc "calloc" ((n i64) (size i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> void)
(extern-leaf c_memset "memset" ((p i64) (v i64) (n i64)) -> i64)
(extern-leaf c_memcpy "memcpy" ((d i64) (s i64) (n i64)) -> i64)
(extern-leaf c_memcmp "memcmp" ((a i64) (b i64) (n i64)) -> i32)
(extern-leaf c_strlen "strlen" ((s i64)) -> i64)
(extern-leaf c_setenv "setenv" ((name i64) (v i64) (over i32)) -> i32)
(extern-leaf c_write "write" ((fd i32) (p i64) (n i64)) -> i64)
(extern-leaf c_exit "exit" ((rc i32)) -> void)
(extern-leaf t_create "pthread_create" ((thread i64) (attr i64) (body i64) (arg i64)) -> i32)
(extern-leaf t_join "pthread_join" ((thread i64) (result i64)) -> i32)

;; ---- Memory access by address. Address 0 traps ----

(def- as_u64 ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as_u32 ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- as_u8 ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- as_f32 ((a i64)) -> (values (ptr f32 mut) i64) (return (values a 0)))
(def- as_f64 ((a i64)) -> (values (ptr f64 mut) i64) (return (values a 0)))

;; Word i of the array at a: 64 bits, 32 bits with zeros above them, a signed 32-bit number, and a byte.
(def- ld64 ((a i64) (i i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64 (+ a (shl i 3))) (return (ptr-load-u64 p z))))
(def- ld32 ((a i64) (i i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32 (+ a (shl i 2))) (return (ptr-load-u32 p z))))
(def- lds32 ((a i64) (i i64)) -> i64 (return (sar (shl (call-leaf ld32 a i) 32) 32)))
(def- ld8 ((a i64) (i i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8 (+ a i)) (return (ptr-load-u8 p z))))
;; The same stores; the narrow ones keep the low bits of v.
(def- st64 ((a i64) (i i64) (v i64)) -> void
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64 (+ a (shl i 3))) (ptr-put-u64! p z v)))
(def- st32 ((a i64) (i i64) (v i64)) -> void
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32 (+ a (shl i 2))) (ptr-put-u32! p z (bit-and v 0xffffffff))))
(def- st8 ((a i64) (i i64) (v i64)) -> void
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8 (+ a i)) (ptr-put-u8! p z (bit-and v 255))))
;; Element i of an array of floats or doubles.
(def- ldf ((a i64) (i i64)) -> f32
  (let-mv ((p (ptr f32 mut)) (z i64)) (call-leaf as_f32 (+ a (shl i 2))) (return (ptr-load-f32 p z))))
(def- stf ((a i64) (i i64) (v f32)) -> void
  (let-mv ((p (ptr f32 mut)) (z i64)) (call-leaf as_f32 (+ a (shl i 2))) (ptr-put-f32! p z v)))
(def- ldd ((a i64) (i i64)) -> f64
  (let-mv ((p (ptr f64 mut)) (z i64)) (call-leaf as_f64 (+ a (shl i 3))) (return (ptr-load-f64 p z))))
(def- std ((a i64) (i i64) (v f64)) -> void
  (let-mv ((p (ptr f64 mut)) (z i64)) (call-leaf as_f64 (+ a (shl i 3))) (ptr-put-f64! p z v)))

;; ---- Text. Each function writes at p and returns the end of what it wrote ----

(def- txt ((p i64) (s (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len s)) (call-leaf st8 p i (at s i)) (set! i (+ i 1)))
    (return (+ p i))))
;; A C string without its terminator.
(def- str ((p i64) (s i64)) -> i64
  (let ((n i64 (call-leaf c_strlen s))) (call-leaf c_memcpy p s n) (return (+ p n))))
;; Decimal digits of v as an unsigned and as a signed number.
(def- num ((p i64) (v i64)) -> i64
  (let ((n i64 1) (x i64 (udiv v 10)) (i i64 0))
    (while (!= x 0) (set! n (+ n 1)) (set! x (udiv x 10)))
    (set! i n)
    (while (> i 0) (set! i (- i 1)) (call-leaf st8 p i (+ 48 (urem v 10))) (set! v (udiv v 10)))
    (return (+ p n))))
(def- int ((p i64) (v i64)) -> i64
  (if (>= v 0) (return (call-leaf num p v)))
  (call-leaf st8 p 0 45)
  (return (call-leaf num (+ p 1) (- 0 v))))
;; Sixteen hexadecimal digits.
(def- hex ((p i64) (v i64)) -> i64
  (let ((i i64 0))
    (while (< i 16)
      (let ((x i64 (bit-and (shr v (- 60 (* i 4))) 15))) (call-leaf st8 p i (+ x (if (< x 10) 48 87))))
      (set! i (+ i 1)))
    (return (+ p 16))))
;; The unsigned decimal number at p, without wrapping checks: 0 when there is no digit.
(def- parsed ((p i64)) -> i64
  (let ((v i64 0) (c i64 (- (call-leaf ld8 p 0) 48)))
    (while (u< c 10) (set! v (+ (* v 10) c)) (set! p (+ p 1)) (set! c (- (call-leaf ld8 p 0) 48)))
    (return v)))
;; Writes the text from p to e and a line end to descriptor fd. Room for the line end must follow the text.
(def- line ((fd i64) (p i64) (e i64)) -> void
  (call-leaf st8 e 0 10)
  (if (!= (call-leaf c_write fd p (+ (- e p) 1)) (+ (- e p) 1)) (call-leaf c_exit 96)))

;; ---- Blocks, each of exactly the size its user is told ----

;; n bytes that nobody has written yet, and n zeros. A program without memory ends with status 97.
(def- raw ((n i64)) -> i64
  (let ((p i64 (call-leaf c_malloc n))) (if (= p 0) (call-leaf c_exit 97)) (return p)))
(def- zeros ((n i64)) -> i64
  (let ((p i64 (call-leaf c_calloc 1 n))) (if (= p 0) (call-leaf c_exit 97)) (return p)))
;; n bytes of 0x5a, for text buffers: a terminator found there was written.
(def- marked ((n i64)) -> i64
  (let ((p i64 (call-leaf raw n))) (call-leaf c_memset p 0x5a n) (return p)))
;; 1 when the n bytes at a and x are equal.
(def- same ((a i64) (x i64) (n i64)) -> i64
  (if (= n 0) (return 1))
  (return (if (= (call-leaf c_memcmp a x n) 0) 1 0)))
