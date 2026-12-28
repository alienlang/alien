;;; tests/ml/core/w23_pure_drivers/prelude.als -- Shared first part of the Typed Alien-S test drivers: memory access by
;;; address, owned test buffers, text output, check counting and the test RNG. build_als.aln joins it with a driver.

(extern-leaf c_malloc "malloc" ((n i64)) -> i64)
(extern-leaf c_calloc "calloc" ((n i64) (size i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_memset "memset" ((p i64) (v i64) (n i64)) -> i64)
(extern-leaf c_memcpy "memcpy" ((d i64) (s i64) (n i64)) -> i64)
(extern-leaf c_copy_in "memmove" ((d i64) (s (slice u8))) -> i64)
(extern-leaf c_memcmp "memcmp" ((a i64) (b i64) (n i64)) -> i64)
(extern-leaf c_strlen "strlen" ((s i64)) -> i64)
(extern-leaf c_write "write" ((fd i64) (p i64) (n i64)) -> i64)
(extern-leaf c_exit "exit" ((rc i64)) -> i64)

;; ---- Memory access by address. Address 0 traps ----

(def- as_u64p ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as_u32p ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- as_u16p ((a i64)) -> (values (ptr u16 mut) i64) (return (values a 0)))
(def- as_u8p ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- as_f32p ((a i64)) -> (values (ptr f32 mut) i64) (return (values a 0)))

;; 64-bit load and store.
(def- ld ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (return (ptr-load-u64 p z))))
(def- st ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (ptr-put-u64! p z v) (return 0)))
;; Signed 32-bit load, 32-bit load of raw bits, and a store of the low half of v.
(def- ldi ((a i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (return (sar (shl (ptr-load-u32 p z) 32) 32))))
(def- ldw ((a i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (return (ptr-load-u32 p z))))
(def- sti ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (ptr-put-u32! p z (bit-and v 0xffffffff)) (return 0)))
;; 16-bit store.
(def- sth ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u16 mut)) (z i64)) (call-leaf as_u16p a) (ptr-put-u16! p z (bit-and v 65535)) (return 0)))
;; Byte load and store.
(def- ldb ((a i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8p a) (return (ptr-load-u8 p z))))
(def- stb ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8p a) (ptr-put-u8! p z (bit-and v 255)) (return 0)))
;; Float load and store.
(def- ldf ((a i64)) -> f32
  (let-mv ((p (ptr f32 mut)) (z i64)) (call-leaf as_f32p a) (return (ptr-load-f32 p z))))
(def- stf ((a i64) (v f32)) -> i64
  (let-mv ((p (ptr f32 mut)) (z i64)) (call-leaf as_f32p a) (ptr-put-f32! p z v) (return 0)))
;; Low 32 bits of a C int result, sign-extended. The callee leaves the upper half undefined.
(def- sx ((v i64)) -> i64 (return (sar (shl v 32) 32)))

;; ---- Owned buffers. Each has its own exact-size block, so Memcheck sees a one-byte overrun and an unwritten output ----

(static-buf owned 65536)
(static-i64 owned-n 0)

;; Records p, which drop frees. A failed allocation ends the process with status 97, a full table with 98.
(def- own ((p i64)) -> i64
  (let ((k i64 (static-get owned-n)))
    (if (= p 0) (call-leaf c_exit 97))
    (if (>= k 8192) (call-leaf c_exit 98))
    (put-u64! owned (* k 8) p)
    (static-set! owned-n (+ k 1))
    (return p)))
;; A block of n bytes that nothing has written, and a zeroed one.
(def- raw ((n i64)) -> i64 (return (call-leaf own (call-leaf c_malloc n))))
(def- zeroed ((n i64)) -> i64 (return (call-leaf own (call-leaf c_calloc n 1))))
;; Position in the table, and a release of every block taken since that position.
(def- mark () -> i64 (return (static-get owned-n)))
(def- drop ((to i64)) -> i64
  (let ((k i64 (static-get owned-n)))
    (while (> k to)
      (set! k (- k 1))
      (call-leaf c_free (load-u64 owned (* k 8))))
    (static-set! owned-n to)
    (return 0)))

;; Blocks of 64-bit words.
(def- q1 ((a i64)) -> i64 (let ((p i64 (call-leaf raw 8))) (call-leaf st p a) (return p)))
(def- q2 ((a i64) (b i64)) -> i64
  (let ((p i64 (call-leaf raw 16))) (call-leaf st p a) (call-leaf st (+ p 8) b) (return p)))
(def- q3 ((a i64) (b i64) (c i64)) -> i64
  (let ((p i64 (call-leaf raw 24))) (call-leaf st p a) (call-leaf st (+ p 8) b) (call-leaf st (+ p 16) c) (return p)))
;; Blocks of 32-bit words.
(def- w1 ((a i64)) -> i64 (let ((p i64 (call-leaf raw 4))) (call-leaf sti p a) (return p)))
(def- w2 ((a i64) (b i64)) -> i64
  (let ((p i64 (call-leaf raw 8))) (call-leaf sti p a) (call-leaf sti (+ p 4) b) (return p)))
(def- w3 ((a i64) (b i64) (c i64)) -> i64
  (let ((p i64 (call-leaf raw 12))) (call-leaf sti p a) (call-leaf sti (+ p 4) b) (call-leaf sti (+ p 8) c) (return p)))
(def- w6 ((a i64) (b i64) (c i64) (d i64) (e i64) (f i64)) -> i64
  (let ((p i64 (call-leaf raw 24)))
    (call-leaf sti p a) (call-leaf sti (+ p 4) b) (call-leaf sti (+ p 8) c)
    (call-leaf sti (+ p 12) d) (call-leaf sti (+ p 16) e) (call-leaf sti (+ p 20) f)
    (return p)))
;; A C string copy of a literal.
(def- cstr ((s (slice u8))) -> i64
  (let ((p i64 (call-leaf raw (+ (len s) 1))))
    (call-leaf c_copy_in p s)
    (call-leaf stb (+ p (len s)) 0)
    (return p)))

;; ---- Text. An append writes at p and returns the new end ----

(def- app ((p i64) (s (slice u8))) -> i64
  (call-leaf c_copy_in p s)
  (return (+ p (len s))))
(def- appz ((p i64) (s i64)) -> i64
  (let ((n i64 (call-leaf c_strlen s))) (call-leaf c_memcpy p s n) (return (+ p n))))
;; "[PASS] " or "[FAIL] ".
(def- appok ((p i64) (ok i64)) -> i64
  (if (= ok 0) (return (call-leaf app p (bytes "[FAIL] "))))
  (return (call-leaf app p (bytes "[PASS] "))))
;; Unsigned and signed decimal.
(def- appu ((p i64) (v i64)) -> i64
  (let ((n i64 1) (x i64 (udiv v 10)) (i i64 0))
    (while (!= x 0) (set! n (+ n 1)) (set! x (udiv x 10)))
    (set! i n)
    (while (> i 0)
      (set! i (- i 1))
      (call-leaf stb (+ p i) (+ 48 (urem v 10)))
      (set! v (udiv v 10)))
    (return (+ p n))))
(def- appd ((p i64) (v i64)) -> i64
  (if (>= v 0) (return (call-leaf appu p v)))
  (call-leaf stb p 45)
  (return (call-leaf appu (+ p 1) (- 0 v))))
;; Writes [p, e) to descriptor fd.
(def- emit ((fd i64) (p i64) (e i64)) -> i64
  (let ((w i64 0))
    (while (< p e)
      (set! w (call-leaf c_write fd p (- e p)))
      (if (<= w 0) (call-leaf c_exit 96))
      (set! p (+ p w)))
    (return 0)))

;; ---- Checks ----

(static-i64 checks 0)
(static-i64 fails 0)

;; Counts one check. A failed one is reported on stderr, up to 20 of them.
(def- chk ((ok i64) (what (slice u8))) -> i64
  (static-set! checks (+ (static-get checks) 1))
  (if (= ok 0)
    (progn
      (static-set! fails (+ (static-get fails) 1))
      (if (<= (static-get fails) 20)
        (let* ((b i64 (call-leaf c_malloc (+ (len what) 64))) (e i64 (call-leaf app b (bytes "FAIL: "))))
          (set! e (call-leaf app e what))
          (set! e (call-leaf app e (bytes " (check ")))
          (set! e (call-leaf appd e (static-get checks)))
          (set! e (call-leaf app e (bytes ")\n")))
          (call-leaf emit 2 b e)
          (call-leaf c_free b)))))
  (return ok))
;; chk that a equals b.
(def- eq ((a i64) (b i64) (what (slice u8))) -> i64
  (return (call-leaf chk (if (= a b) 1 0) what)))

;; ---- xorshift64 ----

(static-i64 rng 0x9e3779b97f4a7c15)
(def- rnd () -> i64
  (let ((x i64 (static-get rng)))
    (set! x (bit-xor x (shl x 13)))
    (set! x (bit-xor x (shr x 7)))
    (set! x (bit-xor x (shl x 17)))
    (static-set! rng x)
    (return x)))
;; A value below n, and 1 in one of n cases.
(def- below ((n i64)) -> i64 (return (urem (call-leaf rnd) n)))
(def- one_in ((n i64)) -> i64 (return (if (= (call-leaf below n) 0) 1 0)))
