;;; tests/ml/ffi/host_leaves/w20_pure_drivers/c7b_interact.als -- Part 1 of the C7B leaf oracle: the plan and error leaves of
;;; the CPU dot interaction operations, compared with the C code that they replaced.

;; Driver state.
(struct-layout G (txt (array u8 4096)) (txt_n i64) (fill i64) (g_rng i64))

(extern-leaf w7_dims "w7in_compute_dims" ((b i64) (ty i64) (d i64) (bwd i64) (out i64) (n i64)) -> i64)
(extern-leaf w7_threads "w7in_choose_threads" ((b i64) (od i64) (d i64) (pool i64) (max i64)) -> i64)
(extern-leaf validate_op "c7b_interact_validate_op"
  ((bwd i64) (cuda i64) (live i64) (float i64) (valid i64) (nd i64) (ns i64) (ng i64) (dims i64) (n i64)) -> i64)
(extern-leaf format_err "c7b_interact_format_err" ((bwd i64) (kind i64) (code i64) (cn i64) (msg i64) (mn i64)) -> i64)

(def- rnd () -> i64
  (let ((x i64 (call-leaf gget (offsetof G g_rng))))
    (set! x (bit-xor x (shl x 13))) (set! x (bit-xor x (shr x 7))) (set! x (bit-xor x (shl x 17)))
    (call-leaf gset (offsetof G g_rng) x)
    (return x)))
;; A random number below n, plus base.
(def- pick ((n i64) (base i64)) -> i64 (return (+ (urem (call-leaf rnd) n) base)))

;; 1 if the signed product or sum does not fit 64 bits.
(def- mul_over ((a i64) (b i64)) -> i64 (return (if (= (mulh a b) (sar (* a b) 63)) 0 1)))
(def- add_over ((a i64) (b i64)) -> i64
  (let ((r i64 (+ a b))) (return (if (< (bit-and (bit-xor a r) (bit-xor b r)) 0) 1 0))))

;; A request, and the eight plan words of the C code.
(struct-layout Req (bwd i64) (cuda i64) (live i64) (float i64) (b i64) (n i64) (d i64) (nd i64) (ns i64) (ng i64))
(struct-layout Plan (pairs i64) (out i64) (dense i64) (sparse i64) (fwd i64) (size i64) (pool i64) (err i64))
(def- req_of ((r i64) (off i64)) -> i64 (return (call-leaf ld64 (+ r off))))
(def- fail_plan ((out i64) (e i64)) -> i64 (call-leaf st64 (+ out (offsetof Plan err)) e) (return e))

;; The checks, dimensions and pool decision of the C code before the port. Returns the error, 0 for none.
(def- ref_validate ((r i64) (out i64)) -> i64
  (let ((b i64 (call-leaf req_of r (offsetof Req b))) (n i64 (call-leaf req_of r (offsetof Req n)))
        (d i64 (call-leaf req_of r (offsetof Req d))) (m i64 0) (ha i64 0) (hb i64 0) (p i64 0) (od i64 0) (dn i64 0)
        (bt i64 0)
        (sn i64 0) (fn i64 0) (work i64 0) (np i64 0) (short i64 0))
    (if (!= (call-leaf req_of r (offsetof Req cuda)) 0) (return (call-leaf fail_plan out 1)))
    (if (= (call-leaf req_of r (offsetof Req live)) 0) (return (call-leaf fail_plan out 2)))
    (if (= (call-leaf req_of r (offsetof Req float)) 0) (return (call-leaf fail_plan out 3)))
    (if (or (< b 0) (< n 0) (< d 0) (= (call-leaf add_over n 1) 1)) (return (call-leaf fail_plan out 4)))
    (set! m (+ n 1))
    (set! ha (if (= (bit-and n 1) 1) n (sar n 1)))
    (set! hb (if (= (bit-and n 1) 1) (sar m 1) m))
    (set! p (* ha hb)) (set! od (+ d p)) (set! dn (* b d)) (set! bt (* b n)) (set! sn (* bt d)) (set! fn (* b od))
    (if (or (= (call-leaf mul_over ha hb) 1) (= (call-leaf add_over d p) 1) (= (call-leaf mul_over b d) 1)
            (= (call-leaf mul_over b n) 1) (= (call-leaf mul_over bt d) 1) (= (call-leaf mul_over b od) 1))
      (return (call-leaf fail_plan out 4)))
    (if (>= b 4)
      (progn
        (set! work fn)
        (if (> d 0) (progn (if (= (call-leaf mul_over fn d) 1) (set! np 1)) (set! work (* fn d))))
        (if (>= work 8192) (set! np 1))))
    (call-leaf st64 (+ out (offsetof Plan pairs)) p) (call-leaf st64 (+ out (offsetof Plan out)) od)
    (call-leaf st64 (+ out (offsetof Plan dense)) dn) (call-leaf st64 (+ out (offsetof Plan sparse)) sn)
    (call-leaf st64 (+ out (offsetof Plan fwd)) fn) (call-leaf st64 (+ out (offsetof Plan size)) fn)
    (call-leaf st64 (+ out (offsetof Plan pool)) np)
    (if (!= (call-leaf req_of r (offsetof Req bwd)) 0)
      (progn
        (if (= (call-leaf add_over dn sn) 1) (return (call-leaf fail_plan out 4)))
        (call-leaf st64 (+ out (offsetof Plan size)) (+ dn sn))
        (if (< (call-leaf req_of r (offsetof Req ng)) fn) (set! short 1))))
    (if (or (< (call-leaf req_of r (offsetof Req nd)) dn) (< (call-leaf req_of r (offsetof Req ns)) sn)) (set! short 1))
    (return (call-leaf fail_plan out (if (= short 1) 5 0)))))

(def- ref_threads ((b i64) (pool i64) (max i64)) -> i64
  (let ((nt i64 pool))
    (if (or (< b 4) (<= pool 1)) (return 1))
    (if (and (> max 0) (> nt max)) (set! nt max))
    (if (> nt b) (set! nt b))
    (return (if (< nt 1) 1 nt))))

;; The same plan from the leaves, as rt_interact_ops.h combines them. The leaves write the first six words.
(def- validate ((r i64) (pl i64)) -> i64
  (let ((dims i64 (call-leaf alloc 48)) (valid i64 0) (e i64 0) (bwd i64 (call-leaf req_of r (offsetof Req bwd)))
        (b i64 (call-leaf req_of r (offsetof Req b))) (d i64 (call-leaf req_of r (offsetof Req d))))
    (set! valid (call-leaf w7_dims b (call-leaf req_of r (offsetof Req n)) d bwd dims 48))
    (set! e (call-leaf validate_op bwd (call-leaf req_of r (offsetof Req cuda)) (call-leaf req_of r (offsetof Req live))
                       (call-leaf req_of r (offsetof Req float)) valid (call-leaf req_of r (offsetof Req nd))
                       (call-leaf req_of r (offsetof Req ns)) (call-leaf req_of r (offsetof Req ng)) dims 48))
    (if (= e 0)
      (progn
        (call-leaf c_memcpy pl dims 48)
        (if (= bwd 0) (call-leaf st64 (+ pl (offsetof Plan size)) (call-leaf ld64 (+ pl (offsetof Plan fwd)))))
        (call-leaf st64 (+ pl (offsetof Plan pool))
                   (if (= (call-leaf w7_threads b (call-leaf ld64 (+ pl (offsetof Plan out))) d 0 64) 0) 1 0))))
    (call-leaf st64 (+ pl (offsetof Plan err)) e)
    (call-leaf c_free dims)
    (return e)))
;; Compare both on one request. Rejected requests only agree on the error.
(def- validate_case ((r i64)) -> i64
  (let ((pl i64 (call-leaf alloc (sizeof Plan))) (want i64 (call-leaf alloc (sizeof Plan))) (e i64 0))
    (set! e (call-leaf ref_validate r want))
    (if (!= (call-leaf validate r pl) e) (call-leaf die (bytes "val rc")))
    (if (= e 0)
      (if (!= (call-leaf c_int (call-leaf c_memcmp pl want (sizeof Plan))) 0) (call-leaf die (bytes "val field"))))
    (call-leaf c_free pl) (call-leaf c_free want)
    (return 0)))

(def- set_req ((r i64) (bwd i64) (cuda i64) (live i64) (float i64) (b i64) (n i64) (d i64) (nd i64) (ns i64) (ng i64))
      -> i64
  (call-leaf st64 (+ r (offsetof Req bwd)) bwd) (call-leaf st64 (+ r (offsetof Req cuda)) cuda)
  (call-leaf st64 (+ r (offsetof Req live)) live) (call-leaf st64 (+ r (offsetof Req float)) float)
  (call-leaf st64 (+ r (offsetof Req b)) b) (call-leaf st64 (+ r (offsetof Req n)) n)
  (call-leaf st64 (+ r (offsetof Req d)) d)
  (call-leaf st64 (+ r (offsetof Req nd)) nd) (call-leaf st64 (+ r (offsetof Req ns)) ns)
  (return (call-leaf st64 (+ r (offsetof Req ng)) ng)))
(const-table edges (array i64 16)
  (-1 0 1 2 3 4 7 16 26 64 1024 65536 3037000500 4294967296 0x7ffffffffffffffe 0x7fffffffffffffff))
;; Every triple of edge dimensions, forward and backward, with tensors of any size.
(def- validate_edges ((r i64)) -> i64
  (let ((bwd i64 0) (i i64 0) (j i64 0) (k i64 0) (big i64 0x7fffffffffffffff))
    (while (< bwd 2)
      (set! i 0)
      (while (< i 16)
        (set! j 0)
        (while (< j 16)
          (set! k 0)
          (while (< k 16)
            (call-leaf set_req r bwd 0 1 1 (table-ref edges i) (table-ref edges j) (table-ref edges k) big big big)
            (call-leaf validate_case r)
            (set! k (+ k 1)))
          (set! j (+ j 1)))
        (set! i (+ i 1)))
      (set! bwd (+ bwd 1)))
    (return 0)))
(def- validate_random ((r i64)) -> i64
  (let ((it i64 0) (b i64 0) (n i64 0) (d i64 0) (bwd i64 0) (cuda i64 0) (live i64 0) (float i64 0) (nd i64 0)
        (ns i64 0)
        (nt i64 0) (pool i64 0) (max i64 0))
    (while (< it 512)
      (set! bwd (call-leaf pick 2 0))
      (set! cuda (if (= (call-leaf pick 11 0) 0) 1 0))
      (set! live (if (= (call-leaf pick 11 0) 0) 0 1))
      (set! float (if (= (call-leaf pick 11 0) 0) 0 1))
      (set! b (call-leaf pick 130 -2)) (set! n (call-leaf pick 66 -2)) (set! d (call-leaf pick 130 -2))
      (set! nd (call-leaf pick 4096 0)) (set! ns (call-leaf pick 65536 0))
      (call-leaf set_req r bwd cuda live float b n d nd ns (call-leaf pick 65536 0))
      (call-leaf validate_case r)
      (set! b (call-leaf pick 128 -4)) (set! pool (call-leaf pick 64 -2)) (set! max (call-leaf pick 32 -1))
      (set! nt (call-leaf w7_threads b 8192 1 pool max))
      (if (!= (if (> nt 1) nt 1) (call-leaf ref_threads b pool max)) (call-leaf die (bytes "threads fuzz")))
      (set! it (+ it 1)))
    (return 0)))

;; Exact error codes and messages.
(def- code_ok ((s i64) (kind i64)) -> i64
  (cond
    ((= kind 2) (return (call-leaf is_text s (bytes "ERR_STALE_HANDLE"))))
    ((= kind 5) (return (call-leaf is_text s (bytes "ERR_RANGE"))))
    (else (return (call-leaf is_text s (bytes "ERR_INVALID_ARG"))))))
(def- msg_ok ((s i64) (kind i64)) -> i64
  (cond
    ((= kind 1) (return (call-leaf is_text s (bytes "CPU INTERACT_DOT_FWD not supported on CUDA backend"))))
    ((= kind 2) (return (call-leaf is_text s (bytes "stale INTERACT_DOT_FWD handle"))))
    ((= kind 3) (return (call-leaf is_text s (bytes "INTERACT_DOT_FWD requires f32 inputs"))))
    ((= kind 4) (return (call-leaf is_text s (bytes "INTERACT_DOT_FWD invalid or overflowing dims"))))
    ((= kind 5) (return (call-leaf is_text s (bytes "INTERACT_DOT_FWD input tensor too small"))))
    ((= kind 6) (return (call-leaf is_text s (bytes "CPU INTERACT_DOT_BWD not supported on CUDA backend"))))
    ((= kind 7) (return (call-leaf is_text s (bytes "stale INTERACT_DOT_BWD handle"))))
    ((= kind 8) (return (call-leaf is_text s (bytes "INTERACT_DOT_BWD requires f32 inputs"))))
    ((= kind 9) (return (call-leaf is_text s (bytes "INTERACT_DOT_BWD invalid or overflowing dims"))))
    (else (return (call-leaf is_text s (bytes "INTERACT_DOT_BWD input tensor too small"))))))
(def- error_texts () -> i64
  (let ((i i64 0) (kind i64 0) (code i64 0) (msg i64 0))
    (while (< i 10)
      (set! kind (+ (urem i 5) 1))
      (set! code (call-leaf alloc 24)) (set! msg (call-leaf alloc 64))
      (if (!= (call-leaf format_err (udiv i 5) kind code 24 msg 64) 1) (call-leaf die (bytes "fmt err")))
      (if (= (call-leaf code_ok code kind) 0) (call-leaf die (bytes "err code")))
      (if (= (call-leaf msg_ok msg (+ i 1)) 0) (call-leaf die (bytes "err msg")))
      (call-leaf c_free code) (call-leaf c_free msg)
      (set! i (+ i 1)))
    (set! code (call-leaf alloc 24)) (set! msg (call-leaf alloc 64))
    (if (or (!= (call-leaf format_err 0 0 code 24 msg 64) 0) (!= (call-leaf format_err 1 6 code 24 msg 64) 0)
            (!= (call-leaf format_err 0 1 code 23 msg 64) 0))
      (call-leaf die (bytes "fmt err bad")))
    (call-leaf c_free code)
    (return (call-leaf c_free msg))))

(def- test_interact () -> i64
  (let ((r i64 (call-leaf alloc (sizeof Req))) (short i64 (call-leaf zalloc 47)))
    (if (!= (call-leaf validate_op 0 0 1 1 1 0 0 0 0 48) -1) (call-leaf die (bytes "val null")))
    (if (!= (call-leaf validate_op 0 0 1 1 1 0 0 0 short 47) -1) (call-leaf die (bytes "val short")))
    (call-leaf validate_edges r)
    (call-leaf validate_random r)
    (call-leaf error_texts)
    (call-leaf c_free short)
    (return (call-leaf c_free r))))
