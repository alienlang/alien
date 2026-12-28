;;; tests/ml/ffi/cuda_leaves/pure_drivers/base.als -- First part of the Typed Alien-S modules of the ETBE driver: C library
;;; imports, memory access by address, and assertions.
;;; driver_build.aln joins this file and the parts of a module into one source file.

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
(extern-leaf c_strchr "strchr" ((s i64) (c i64)) -> i64)
(extern-leaf c_atoi "atoi" ((s i64)) -> i64)
(extern-leaf c_atoll "atoll" ((s i64)) -> i64)
(extern-leaf c_write "write" ((fd i64) (p i64) (n i64)) -> i64)
(extern-leaf c_exit "exit" ((rc i64)) -> i64)
(extern-leaf c_pthread_self "pthread_self" () -> i64)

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

;; A C int or unsigned argument or result: the other side may leave the upper half of the register undefined.
(def- c_int ((v i64)) -> i64 (return (sar (shl v 32) 32)))
(def- c_uint ((v i64)) -> i64 (return (bit-and v 0xffffffff)))

;; ---- Driver state ----

;; All mutable state is one zeroed block in state.als, laid out as the struct-layout G. A module without statics of its own keeps
;; the IR verifier from following their addresses through every call.
(extern-leaf drv_state "drv_state" () -> i64)
(def- gat ((off i64)) -> i64 (return (+ (call-leaf drv_state) off)))
(def- gget ((off i64)) -> i64 (return (call-leaf ld64 (+ (call-leaf drv_state) off))))
(def- gset ((off i64) (v i64)) -> i64 (return (call-leaf st64 (+ (call-leaf drv_state) off) v)))

;; ---- Text and failures ----

;; A literal as a NUL-terminated string at p.
(def- put_cstr ((p i64) (s (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len s)) (call-leaf st8 (+ p i) (at s i)) (set! i (+ i 1)))
    (call-leaf st8 (+ p i) 0)
    (return p)))
;; The same in a block of its own.
(def- cstr ((s (slice u8))) -> i64
  (let ((p i64 0))
    (set! p (call-leaf c_malloc (+ (len s) 1)))
    (if (= p 0) (call-leaf c_exit 1))
    (return (call-leaf put_cstr p s))))
;; Write such a string to standard error and free it.
(def- complain ((p i64)) -> i64
  (call-leaf c_write 2 p (call-leaf c_strlen p))
  (return (call-leaf c_free p)))
;; Report a failure and exit with status 1.
(def- die ((what (slice u8))) -> i64
  (call-leaf complain (call-leaf cstr (bytes "FAIL: ")))
  (call-leaf complain (call-leaf cstr what))
  (call-leaf complain (call-leaf cstr (bytes "\n")))
  (call-leaf c_exit 1)
  (return 0))

;; ---- Allocations ----

;; A block of n zero bytes, and one of n bytes that nobody has written yet.
(def- zalloc ((n i64)) -> i64
  (let ((p i64 (call-leaf c_calloc 1 n)))
    (if (= p 0) (call-leaf die (bytes "calloc")))
    (return p)))
(def- alloc ((n i64)) -> i64
  (let ((p i64 (call-leaf c_malloc n)))
    (if (= p 0) (call-leaf die (bytes "malloc")))
    (return p)))
