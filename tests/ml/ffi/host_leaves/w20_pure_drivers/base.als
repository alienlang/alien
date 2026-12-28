;;; tests/ml/ffi/host_leaves/w20_pure_drivers/base.als -- Shared first part of the host leaf drivers: C library imports,
;;; memory access by address, exact-size allocations, a text builder and assertions.
;;; als_build.aln joins this file and the parts of one driver into a single Typed Alien-S module. Every buffer that a
;;; leaf reads or writes gets its own malloc (outputs, so Memcheck knows that they hold nothing yet) or calloc (zeros).

(extern-leaf c_malloc "malloc" ((n i64)) -> i64)
(extern-leaf c_calloc "calloc" ((n i64) (w i64)) -> i64)
(extern-leaf c_realloc "realloc" ((p i64) (n i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_memcpy "memcpy" ((d i64) (s i64) (n i64)) -> i64)
(extern-leaf c_memset "memset" ((d i64) (v i64) (n i64)) -> i64)
(extern-leaf c_memcmp "memcmp" ((a i64) (b i64) (n i64)) -> i64)
(extern-leaf c_strlen "strlen" ((s i64)) -> i64)
(extern-leaf c_strcmp "strcmp" ((a i64) (b i64)) -> i64)
(extern-leaf c_strstr "strstr" ((s i64) (pat i64)) -> i64)
(extern-leaf c_write "write" ((fd i64) (p i64) (n i64)) -> i64)
(extern-leaf c_exit "exit" ((rc i64)) -> i64)

;; ---- Memory access by address. Address 0 traps. ----

(def- as_u64 ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as_u32 ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- as_u8 ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))

;; Loads of 64, 32 and 8 bits. The narrow ones extend with zeros, except lds32.
(def- ld64 ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64 a) (return (ptr-load-u64 p z))))
(def- ld32 ((a i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32 a) (return (ptr-load-u32 p z))))
(def- lds32 ((a i64)) -> i64 (return (sar (shl (call-leaf ld32 a) 32) 32)))
(def- ld8 ((a i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8 a) (return (ptr-load-u8 p z))))

;; Stores of the low 64, 32 and 8 bits of v.
(def- st64 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64 a) (ptr-put-u64! p z v) (return 0)))
(def- st32 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32 a) (ptr-put-u32! p z (bit-and v 0xffffffff)) (return 0)))
(def- st8 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8 a) (ptr-put-u8! p z (bit-and v 255)) (return 0)))

;; A C int argument or result: the callee may leave the upper half of the register undefined.
(def- c_int ((v i64)) -> i64 (return (sar (shl v 32) 32)))

;; ---- Driver state ----

;; All mutable state is one zeroed block in state.als, laid out as the driver's struct-layout G. A module without statics of
;; its own keeps the IR verifier from following their addresses through every call.
(extern-leaf drv_state "drv_state" () -> i64)
(def- gat ((off i64)) -> i64 (return (+ (call-leaf drv_state) off)))
(def- gget ((off i64)) -> i64 (return (call-leaf ld64 (+ (call-leaf drv_state) off))))
(def- gset ((off i64) (v i64)) -> i64 (return (call-leaf st64 (+ (call-leaf drv_state) off) v)))
(def- gadd ((off i64) (v i64)) -> i64 (return (call-leaf gset off (+ (call-leaf gget off) v))))

;; ---- Text builder: one line of text at a time, for requests, replies and messages. ----

;; The text is G.txt, and G.txt_n is its length.
(def- t_reset () -> i64 (return (call-leaf gset (offsetof G txt_n) 0)))
(def- t_byte ((c i64)) -> i64
  (let ((g i64 (call-leaf drv_state)) (n i64 0))
    (set! n (call-leaf ld64 (+ g (offsetof G txt_n))))
    (if (>= n (countof G txt)) (progn (call-leaf c_exit 4) (return 0)))
    (call-leaf st8 (+ g (+ (offsetof G txt) n)) c)
    (return (call-leaf st64 (+ g (offsetof G txt_n)) (+ n 1)))))
(def- t_s ((s (slice u8))) -> i64
  (let ((i i64 0)) (while (< i (len s)) (call-leaf t_byte (at s i)) (set! i (+ i 1))) (return 0)))
(def- t_z ((s i64)) -> i64
  (let ((c i64 (call-leaf ld8 s)))
    (while (!= c 0) (call-leaf t_byte c) (set! s (+ s 1)) (set! c (call-leaf ld8 s)))
    (return 0)))
;; Unsigned decimal, from the highest power of ten down.
(def- t_u ((v i64)) -> i64
  (let ((p i64 1))
    (while (u<= p (udiv v 10)) (set! p (* p 10)))
    (while (!= p 0)
      (call-leaf t_byte (+ 48 (urem (udiv v p) 10)))
      (set! p (udiv p 10)))
    (return 0)))
;; Signed decimal.
(def- t_i ((v i64)) -> i64
  (if (< v 0) (progn (call-leaf t_byte 45) (set! v (- 0 v))))
  (return (call-leaf t_u v)))
;; Sixteen hexadecimal digits.
(def- t_x16 ((v i64)) -> i64
  (let ((i i64 60))
    (while (>= i 0)
      (let ((d i64 (bit-and (shr v i) 15))) (call-leaf t_byte (+ d (if (< d 10) 48 87))))
      (set! i (- i 4)))
    (return 0)))

;; ---- Assertions and allocations ----

;; Write the text to a file descriptor and clear it.
(def- t_out ((fd i64)) -> i64
  (call-leaf c_write fd (call-leaf gat (offsetof G txt)) (call-leaf gget (offsetof G txt_n)))
  (return (call-leaf t_reset)))
;; Report a failure on standard error and exit with status 1.
(def- die ((what (slice u8))) -> i64
  (call-leaf t_reset) (call-leaf t_s (bytes "FAIL: ")) (call-leaf t_s what) (call-leaf t_byte 10)
  (call-leaf t_out 2) (call-leaf c_exit 1) (return 0))

;; A block of exactly n bytes for a leaf to fill. At least one byte, so that the address is unique. With G.fill, the block
;; starts with bytes of 0xCC, which show what a leaf left out. A run under Memcheck leaves that out, because Memcheck knows
;; which bytes nobody wrote.
(def- alloc ((n i64)) -> i64
  (let ((p i64 (call-leaf c_malloc (if (= n 0) 1 n))))
    (if (= p 0) (call-leaf die (bytes "malloc")))
    (if (= (call-leaf gget (offsetof G fill)) 1) (call-leaf c_memset p 0xCC (if (= n 0) 1 n)))
    (return p)))
;; A block of n zero bytes.
(def- zalloc ((n i64)) -> i64
  (let ((p i64 (call-leaf c_calloc 1 n)))
    (if (= p 0) (call-leaf die (bytes "calloc")))
    (return p)))
;; An exact copy of n bytes.
(def- dup ((src i64) (n i64)) -> i64
  (let ((p i64 (call-leaf alloc n))) (if (> n 0) (call-leaf c_memcpy p src n)) (return p)))
;; The built text as a NUL-terminated string in its own exact block.
(def- t_dup () -> i64
  (call-leaf t_byte 0)
  (let ((p i64 (call-leaf dup (call-leaf gat (offsetof G txt)) (call-leaf gget (offsetof G txt_n)))))
    (call-leaf t_reset) (return p)))
;; A literal as a NUL-terminated string in its own exact block.
(def- cstr ((s (slice u8))) -> i64
  (let ((n i64 (len s)) (i i64 0) (p i64 0))
    (set! p (call-leaf alloc (+ n 1)))
    (while (< i n) (call-leaf st8 (+ p i) (at s i)) (set! i (+ i 1)))
    (call-leaf st8 (+ p n) 0)
    (return p)))

;; 1 if the C string at a equals the literal.
(def- is_text ((a i64) (s (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len s)) (if (!= (call-leaf ld8 (+ a i)) (at s i)) (return 0)) (set! i (+ i 1)))
    (return (if (= (call-leaf ld8 (+ a i)) 0) 1 0))))
;; 1 if the C string at a contains the literal.
(def- has_text ((a i64) (s (slice u8))) -> i64
  (let ((p i64 (call-leaf cstr s)) (r i64 0))
    (if (!= (call-leaf c_strstr a p) 0) (set! r 1))
    (call-leaf c_free p)
    (return r)))
;; Reads an unsigned decimal at the C string a, like strtoull without signs.
(def- parse_u ((a i64)) -> i64
  (let ((v i64 0) (c i64 0))
    (while (= (call-leaf ld8 a) 32) (set! a (+ a 1)))
    (set! c (- (call-leaf ld8 a) 48))
    (while (u< c 10) (set! v (+ (* v 10) c)) (set! a (+ a 1)) (set! c (- (call-leaf ld8 a) 48)))
    (return v)))
