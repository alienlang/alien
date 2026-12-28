;;; tests/ml/recsys_perf/dcn_dlrm/dlrm_probe_drivers/libcuda_stand_in.als
;;; A strict libcuda.so.1 for hosts without a GPU. It has the 11 entry points that dlrm_probe.aln uses and the 6 DLRM training
;;; kernels, computed in double precision, behind the launch guards of their PTX. Handles and device addresses are no host
;;; addresses and carry an ARM64 tag in the top byte; a call with any other handle, with an address outside a live block, or out of
;;; order returns the driver's error. A launch that a guard refuses is accepted, and the wait after it reports status 719.
;;;
;;; DLRM_STAND_IN_TRACE names a file that receives, for each call, a running digest of the calls so far: function, arguments,
;;; uploaded bytes and status. DLRM_STAND_IN_FAULT selects one deliberate fault, 1 to 8 (see `faulty`).
;;;
;;; Build: --alien-s --allow-static-mut --allow-fp-simd --verify-ir --allow-extern-leaf malloc,free,memcpy,getenv:b1,creat,write:b2.

(extern-leaf c-malloc "malloc" ((n i64)) -> i64)
(extern-leaf c-free "free" ((p i64)) -> i64)
(extern-leaf c-memcpy "memcpy" ((d i64) (s i64) (n i64)) -> i64)
(extern-leaf c-getenv "getenv" ((name (slice u8) :borrowed)) -> i64)
(extern-leaf c-creat "creat" ((path i64) (mode i64)) -> i64)
(extern-leaf c-write "write" ((fd i64) (rec (slice u8) :borrowed)) -> i64)

(static-data trace-name (array u8 20) (68 76 82 77 95 83 84 65 78 68 95 73 78 95 84 82 65 67 69 0) :ro) ; "DLRM_STAND_IN_TRACE"
(static-data fault-name (array u8 20) (68 76 82 77 95 83 84 65 78 68 95 73 78 95 70 65 85 76 84 0) :ro) ; "DLRM_STAND_IN_FAULT"

;; Calls made so far of cuInit, cuDevicePrimaryCtxRetain and cuCtxSetCurrent, which must come in this order; the status that the next
;; wait reports; and the environment's settings.
(static-i64 phase 0)
(static-i64 pending 0)
(static-i64 trace-fd -1)
(static-i64 fault 0)
;; Running digest, and the record written for each call: number of the function and digest.
(static-i64 digest 0xcbf29ce484222325)
(static-buf record 16 :align 8)
;; 64 device blocks: address (0 for a free row), size and host copy. Addresses are never reused.
(static-buf blocks 1536 :align 8)
(static-i64 next-block 0xb400000000010000)
;; 64 loaded kernels: kind, element type, parameters, their widths (one bit each, 1 for 64 bits) and name.
(static-buf kernels 10240 :align 8)
(static-i64 n-kernels 0)
;; Kernel of the launch in hand, and its arguments.
(static-i64 kind 0)
(static-i64 dtype 0)
(static-i64 n-bufs 0)
(static-buf args 512 :align 8)

;; Typed views of an address.
(def- p64 ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- p32 ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- p16 ((a i64)) -> (values (ptr u16 mut) i64) (return (values a 0)))
(def- p8 ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
;; Loads of 64, 32 and 8 bits, and a store of 64.
(def- ld64 ((a i64)) -> i64 (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf p64 a) (return (ptr-load-u64 p z))))
(def- ld32 ((a i64)) -> i64 (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf p32 a) (return (ptr-load-u32 p z))))
(def- ld8 ((a i64)) -> i64 (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf p8 a) (return (ptr-load-u8 p z))))
(def- st64 ((a i64) (v i64)) -> i64 (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf p64 a) (ptr-put-u64! p z v) (return 0)))

;; ---- Trace ----

;; Adds v to the digest.
(def- mix ((v i64)) -> i64 (static-set! digest (* (bit-xor (static-get digest) v) 0x100000001b3)) (return 0))
;; Ends call number id: adds it, a, b and status rc to the digest, and writes the record. Returns rc.
(def- done ((id i64) (a i64) (b i64) (rc i64)) -> i64
  (call-leaf mix id) (call-leaf mix a) (call-leaf mix b) (call-leaf mix rc)
  (put-u64! record 0 id)
  (put-u64! record 8 (static-get digest))
  (if (>= (static-get trace-fd) 0) (call-leaf c-write (static-get trace-fd) record))
  (return rc))

;; ---- Context ----

;; Handles of the context and of kernel i's module and function.
(def- context () -> i64 (return 0xb4000000000c0000))
(def- module-of ((i i64)) -> i64 (return (+ 0xb4000000000d0000 (* i 64))))
(def- function-of ((i i64)) -> i64 (return (+ 0xb4000000000e0000 (* i 64))))

;; Reads the settings.
(def cu_init ((flags i64)) -> i64
  (let ((path i64 (call-leaf c-getenv trace-name)) (f i64 (call-leaf c-getenv fault-name)))
    (if (!= path 0) (static-set! trace-fd (bit-and (call-leaf c-creat path 384) 0xffffffff)))
    (if (!= f 0) (static-set! fault (- (call-leaf ld8 f) 48)))
    (if (!= (bit-and flags 0xffffffff) 0) (return (call-leaf done 1 flags 0 1)))
    (static-set! phase 1)
    (return (call-leaf done 1 0 0 0))))
(def cu_retain ((out i64) (dev i64)) -> i64
  (if (or (!= (static-get phase) 1) (!= (bit-and dev 0xffffffff) 0)) (return (call-leaf done 2 dev 0 101)))
  (static-set! phase 2)
  (call-leaf st64 out (call-leaf context))
  (return (call-leaf done 2 0 0 0)))
(def cu_set_current ((ctx i64)) -> i64
  (if (or (!= (static-get phase) 2) (!= ctx (call-leaf context))) (return (call-leaf done 3 ctx 0 201)))
  (static-set! phase 3)
  (return (call-leaf done 3 ctx 0 0)))
;; Status of the launches so far; a trap stays.
(def cu_wait () -> i64
  (return (call-leaf done 11 0 0 (if (= (static-get phase) 3) (static-get pending) 201))))

;; ---- Memory ----

;; Host address of device bytes [a, a + n), which must lie in one live block, or 0.
(def- host-of ((a i64) (n i64)) -> i64
  (let ((r i64 0))
    (if (!= (shr a 56) 0xb4) (return 0))
    (while (< r 1536)
      (let ((base i64 (load-u64 blocks r))
            (size i64 (load-u64 blocks (+ r 8))))
        (if (and (!= base 0) (>= (- a base) 0) (<= (+ (- a base) n) size))
          (return (+ (load-u64 blocks (+ r 16)) (- a base)))))
      (set! r (+ r 24)))
    (return 0)))

(def cu_alloc ((out i64) (n i64)) -> i64
  (let ((r i64 0) (h i64 0) (base i64 (static-get next-block)))
    (if (or (!= (static-get phase) 3) (<= n 0)) (return (call-leaf done 4 n 0 1)))
    (while (and (< r 1536) (!= (load-u64 blocks r) 0)) (set! r (+ r 24)))
    (if (and (< r 1536) (!= (static-get fault) 6)) (set! h (call-leaf c-malloc n)))
    (if (= h 0) (return (call-leaf done 4 n 0 2)))
    (put-u64! blocks r base) (put-u64! blocks (+ r 8) n) (put-u64! blocks (+ r 16) h)
    (static-set! next-block (+ base (bit-and (+ n 0x1ffff) (bit-not 0xffff))))
    (call-leaf st64 out base)
    (return (call-leaf done 4 n base 0))))
;; Frees the block that starts at a.
(def cu_free ((a i64)) -> i64
  (let ((r i64 0))
    (while (< r 1536)
      (if (and (!= a 0) (= (load-u64 blocks r) a))
        (progn
          (call-leaf c-free (load-u64 blocks (+ r 16)))
          (put-u64! blocks r 0)
          (return (call-leaf done 5 a 0 0))))
      (set! r (+ r 24)))
    (return (call-leaf done 5 a 0 1))))
;; Digests the bytes that it copies.
(def cu_upload ((d i64) (s i64) (n i64)) -> i64
  (let ((h i64 (call-leaf host-of d n)) (i i64 0))
    (if (or (= h 0) (= (static-get fault) 8)) (return (call-leaf done 6 d n 1)))
    (while (< i n) (call-leaf mix (call-leaf ld8 (+ s i))) (set! i (+ i 1)))
    (call-leaf c-memcpy h s n)
    (return (call-leaf done 6 d n 0))))
(def cu_download ((d i64) (s i64) (n i64)) -> i64
  (let ((h i64 (call-leaf host-of s n)))
    (if (= h 0) (return (call-leaf done 7 s n 1)))
    (call-leaf c-memcpy d h n)
    (return (call-leaf done 7 s n 0))))

;; ---- Modules ----

;; 1 when the text at p starts with s.
(def- starts ((p i64) (s (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len s))
      (if (!= (call-leaf ld8 (+ p i)) (at s i)) (return 0))
      (set! i (+ i 1)))
    (return 1)))
;; Kernel number of the name at p, or -1.
(def- kind-of ((p i64)) -> i64
  (if (= (call-leaf starts p (bytes "dlrm_smallk_bias_relu_")) 1) (return 0))
  (if (= (call-leaf starts p (bytes "dlrm_out_bwd_relu_colsum_")) 1) (return 1))
  (if (= (call-leaf starts p (bytes "dlrm_relu_bwd_colsum_")) 1) (return 2))
  (if (= (call-leaf starts p (bytes "dlrm_dot_interact_concat_")) 1) (return 3))
  (if (= (call-leaf starts p (bytes "dlrm_dot_interact_bwd_")) 1) (return 4))
  (if (= (call-leaf starts p (bytes "dlrm_copy_cols_")) 1) (return 5))
  (return -1))
;; Number of arrays that kernel k takes, each as address and length.
(def- arrays-of ((k i64)) -> i64
  (return (cond ((= k 0) 4) ((= k 1) 6) ((= k 2) 4) ((= k 3) 3) ((= k 4) 5) (else 2))))
;; Element type of a name that ends at e: 0 for f32, 1 for bf16, 2 for f16.
(def- type-of ((e i64)) -> i64
  (if (= (call-leaf starts (- e 4) (bytes "_f32")) 1) (return 0))
  (return (if (= (call-leaf starts (- e 4) (bytes "bf16")) 1) 1 2)))

;; Reads the one kernel of the PTX text at p: its name, and the width of each parameter.
(def cu_load ((out i64) (p i64)) -> i64
  (let ((i i64 (static-get n-kernels)) (row i64 0) (k i64 0) (n i64 0) (j i64 0) (wide i64 0))
    (set! row (* i 160))
    (if (or (!= (static-get phase) 3) (>= i 64)) (return (call-leaf done 8 0 0 1)))
    (while (and (!= (call-leaf ld8 p) 0) (= (call-leaf starts p (bytes ".visible .entry ")) 0)) (set! p (+ p 1)))
    (if (= (call-leaf ld8 p) 0) (return (call-leaf done 8 0 0 218)))
    (set! p (+ p 16))
    (set! k (call-leaf kind-of p))
    (while (and (< j 127) (!= (call-leaf ld8 (+ p j)) 40)) ; up to the parenthesis
      (put-u8! kernels (+ row (+ 32 j)) (call-leaf ld8 (+ p j)))
      (call-leaf mix (call-leaf ld8 (+ p j)))
      (set! j (+ j 1)))
    (put-u8! kernels (+ row (+ 32 j)) 0)
    (set! p (+ p j))
    (put-u64! kernels (+ row 8) (call-leaf type-of p))
    (while (and (!= (call-leaf ld8 p) 41) (!= (call-leaf ld8 p) 0))
      (if (= (call-leaf starts p (bytes ".param .u")) 1)
        (progn
          (if (= (call-leaf starts (+ p 9) (bytes "64 ")) 1) (set! wide (bit-or wide (shl 1 (bit-and n 63)))))
          (set! n (+ n 1))))
      (set! p (+ p 1)))
    (if (or (< k 0) (> n 64)) (return (call-leaf done 8 n 0 218)))
    (put-u64! kernels row k) (put-u64! kernels (+ row 16) n) (put-u64! kernels (+ row 24) wide)
    (static-set! n-kernels (+ i 1))
    (call-leaf st64 out (call-leaf module-of i))
    (return (call-leaf done 8 n wide 0))))
;; Finds the kernel called name in module m.
(def cu_function ((out i64) (m i64) (name i64)) -> i64
  (let ((i i64 0) (j i64 0))
    (while (and (< i (static-get n-kernels)) (!= (call-leaf module-of i) m)) (set! i (+ i 1)))
    (if (= i (static-get n-kernels)) (return (call-leaf done 9 m 0 400)))
    (while (and (< j 128) (= (call-leaf ld8 (+ name j)) (load-u8 kernels (+ (* i 160) (+ 32 j)))))
      (if (= (call-leaf ld8 (+ name j)) 0)
        (progn (call-leaf st64 out (call-leaf function-of i)) (return (call-leaf done 9 m (call-leaf function-of i) 0))))
      (set! j (+ j 1)))
    (return (call-leaf done 9 m 0 500))))

;; ---- Elements of the launch's arrays ----

;; Argument i, and dimension d, which follows the arrays.
(def- arg ((i i64)) -> i64 (return (load-u64 args (* (bit-and i 63) 8))))
(def- dim ((d i64)) -> i64 (return (call-leaf arg (+ (* 2 (static-get n-bufs)) d))))
;; Element type of array b: the partial sums of kernels 1 and 2 are f32 whatever the kernel's type is.
(def- type-at ((b i64)) -> i64
  (return (if (or (and (= (static-get kind) 1) (>= b 4)) (and (= (static-get kind) 2) (= b 3))) 0 (static-get dtype))))

;; f32 to a 16-bit float, rounded to nearest with ties to even; results below the normal range become a signed zero.
(def- half-bits ((u i64) (ty i64)) -> i64
  (if (= ty 1) (return (bit-and (shr (+ u (+ 0x7fff (bit-and (shr u 16) 1))) 16) 0xffff)))
  (let ((s i64 (bit-and (shr u 16) 0x8000)) (e i64 (- (bit-and (shr u 23) 0xff) 112)) (m i64 (bit-and u 0x7fffff)))
    (if (> (bit-and u 0x7fffffff) 0x7f800000) (return (bit-or s 0x7e00)))
    (if (<= e 0) (return s))
    (if (>= e 31) (return (bit-or s 0x7c00)))
    (return (+ s (+ (shl e 10) (shr (+ m (+ 0xfff (bit-and (shr m 13) 1))) 13))))))
;; Bits of the f32 that equals normal, infinite or zero 16-bit float h.
(def- full-bits ((h i64) (ty i64)) -> i64
  (if (= ty 1) (return (shl h 16)))
  (let ((s i64 (shl (bit-and h 0x8000) 16)) (e i64 (bit-and (shr h 10) 31)))
    (if (= e 0) (return s))
    (return (bit-or s (bit-or (shl (if (= e 31) 255 (+ e 112)) 23) (shl (bit-and h 0x3ff) 13))))))

;; Host address of element i of array b; one outside its block makes the wait report an illegal address, and is 0.
(def- place ((b i64) (i i64)) -> i64
  (let* ((w i64 (if (= (call-leaf type-at b) 0) 4 2)) (h i64 (call-leaf host-of (+ (call-leaf arg (* 2 b)) (* i w)) w)))
    (if (= h 0) (static-set! pending 700))
    (return h)))
(def- get ((b i64) (i i64)) -> f64
  (let ((h i64 (call-leaf place b i)) (ty i64 (call-leaf type-at b)))
    (if (= h 0) (return 0.0))
    (if (= ty 0) (return (f32->f64 (bits->f32 (call-leaf ld32 h)))))
    (let-mv ((p (ptr u16 mut)) (z i64)) (call-leaf p16 h) (return (f32->f64 (bits->f32 (call-leaf full-bits (ptr-load-u16 p z) ty)))))))
(def- put ((b i64) (i i64) (v f64)) -> i64
  (let ((h i64 (call-leaf place b i)) (ty i64 (call-leaf type-at b)) (u i64 (bit-and (f32->bits (f64->f32 v)) 0xffffffff)))
    (if (= h 0) (return 0))
    (if (= ty 0) (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf p32 h) (ptr-put-u32! p z u) (return 0)))
    (let-mv ((p (ptr u16 mut)) (z i64)) (call-leaf p16 h) (ptr-put-u16! p z (call-leaf half-bits u ty)) (return 0))))
;; Sum over i < n of a[a0 + i] b[b0 + i].
(def- dot ((a i64) (a0 i64) (b i64) (b0 i64) (n i64)) -> f64
  (let ((acc f64 0.0) (i i64 0))
    (while (< i n)
      (set! acc (f64+ acc (f64* (call-leaf get a (+ a0 i)) (call-leaf get b (+ b0 i)))))
      (set! i (+ i 1)))
    (return acc)))

;; ---- Guards, as the PTX states them before its first load ----

;; 1 when array b is shorter than n elements or not aligned to its element.
(def- bad ((b i64) (n i64)) -> i64
  (let ((w i64 (if (= (call-leaf type-at b) 0) 4 2)))
    (return (if (or (< (call-leaf arg (+ (* 2 b) 1)) n) (!= (bit-and (call-leaf arg (* 2 b)) (- w 1)) 0)) 1 0))))
;; Number of guards that refuse grid gx by gy for the kernel in hand.
(def- refusals ((gx i64) (gy i64)) -> i64
  (let ((k i64 (static-get kind))
        (a i64 (call-leaf dim 0))
        (b i64 (call-leaf dim 1))
        (c i64 (call-leaf dim 2))
        (n i64 0))
    (if (or (= a 0) (= b 0) (= c 0))
      (return 1))
    (cond
      ((= k 0)
       (set! n (+ (+ (call-leaf bad 0 (* a c)) (call-leaf bad 1 (* b c))) (+ (call-leaf bad 2 b) (call-leaf bad 3 (* a b)))))
       (if (or (< (* gx 32) a) (< (* gy 64) b) (> c 32))
         (set! n (+ n 1))))
      ((= k 1)
       (set! n (+ (+ (call-leaf bad 0 a) (call-leaf bad 1 (* a b))) (+ (call-leaf bad 2 b) (call-leaf bad 3 (* a b)))))
       (set! n (+ n (+ (call-leaf bad 4 (* c b)) (call-leaf bad 5 (* c b)))))
       (if (or (!= gy c) (< (* gx 256) b)) (set! n (+ n 1))))
      ((= k 2)
       (set! n (+ (+ (call-leaf bad 0 (* a b)) (call-leaf bad 1 (* a b))) (+ (call-leaf bad 2 (* a b)) (call-leaf bad 3 (* c b)))))
       (if (or (!= gy c) (< (* gx 256) b)) (set! n (+ n 1))))
      ((= k 5)
       (set! n (+ (call-leaf bad 0 (* a b)) (call-leaf bad 1 (* a c))))
       (if (or (!= gy 1) (> gx 16777216)) (set! n (+ n 1))))
      (else
       (let ((stride i64 (call-leaf dim 3)))
         (if (= k 3)
           (set! n (+ (call-leaf bad 0 (* a c)) (+ (call-leaf bad 1 (* a (* b c))) (call-leaf bad 2 (* a stride)))))
           (progn
             (set! n (+ (call-leaf bad 0 (* a stride)) (+ (call-leaf bad 1 (* a c)) (call-leaf bad 2 (* a (* b c))))))
             (set! n (+ n (+ (call-leaf bad 3 (* a c)) (call-leaf bad 4 (* a (* b c))))))))
         (if (or (!= gy 1) (< gx a) (< stride (+ c (shr (* b (+ b 1)) 1))))
           (set! n (+ n 1))))))
    (return n)))

;; ---- Kernels ----

;; 0: y = max(0, x w^T + bias) for b rows, n columns and k terms.
(def- run-smallk ((b i64) (n i64) (k i64)) -> i64
  (let ((e i64 0))
    (while (< e (* b n))
      (let* ((c i64 (urem e n)) (v f64 (f64+ (call-leaf dot 0 (* (udiv e n) k) 1 (* c k) k) (call-leaf get 2 c))))
        (call-leaf put 3 e (if (= (f64-gt v 0.0) 1) v 0.0)))
      (set! e (+ e 1)))
    (return 0)))
;; 1: dz = (h > 0) dl w, and per split of rows the column sums of dl h and of dz. 2: dz = (h > 0) dx, and the column sums of dz.
(def- run-relu-bwd ((m i64) (n i64) (s i64)) -> i64
  (let ((c i64 0) (rows i64 (udiv m s)) (out-dl i64 (if (= (static-get kind) 1) 1 0)))
    (while (< c (* s n))
      (let ((sw f64 0.0) (sb f64 0.0) (r i64 (* (udiv c n) rows)) (end i64 (* (+ (udiv c n) 1) rows)) (col i64 (urem c n)))
        (while (< r end)
          (let* ((e i64 (+ (* r n) col)) (h f64 (call-leaf get 1 e)) (z f64 0.0))
            (if (= (f64-gt h 0.0) 1)
              (set! z (if (= out-dl 1) (f64* (call-leaf get 0 r) (call-leaf get 2 col)) (call-leaf get 0 e))))
            (if (= out-dl 1) (set! sw (f64+ sw (f64* (call-leaf get 0 r) h))))
            (set! sb (f64+ sb z))
            (call-leaf put (+ 2 out-dl) e z))
          (set! r (+ r 1)))
        (if (= out-dl 1) (call-leaf put 4 c sw))
        (call-leaf put (+ 3 (* 2 out-dl)) c sb))
      (set! c (+ c 1)))
    (return 0)))

;; Vector q of row b, as the array that holds it (dense or sparse) and the position of its first element: 0 is the dense one.
(def- vector-at ((dense i64) (b i64) (q i64) (nt i64) (d i64)) -> (values i64 i64)
  (if (= q 0) (return (values dense (* b d))))
  (return (values (+ dense 1) (* (+ (* b nt) (- q 1)) d))))
;; 3: the dense vector of each row, then the products of all pairs of its nt + 1 vectors, then zeros up to the stride.
(def- run-interact ((b i64) (nt i64) (d i64) (stride i64)) -> i64
  (let ((row i64 0))
    (while (< row b)
      (let ((i i64 0) (r i64 0) (p i64 (+ (* row stride) d)))
        (while (< i d) (call-leaf put 2 (+ (* row stride) i) (call-leaf get 0 (+ (* row d) i))) (set! i (+ i 1)))
        (while (<= r nt)
          (let ((q i64 (+ r 1)))
            (while (<= q nt)
              (let-mv ((ab i64) (a0 i64)) (call-leaf vector-at 0 row r nt d)
                (let-mv ((bb i64) (b0 i64)) (call-leaf vector-at 0 row q nt d)
                  (call-leaf put 2 p (call-leaf dot ab a0 bb b0 d))))
              (set! p (+ p 1))
              (set! q (+ q 1))))
          (set! r (+ r 1)))
        (while (< p (* (+ row 1) stride)) (call-leaf put 2 p 0.0) (set! p (+ p 1))))
      (set! row (+ row 1)))
    (return 0)))
;; 4: the gradient of kernel 3: each vector's is the sum over the others of the pair's gradient times the other vector.
(def- run-interact-bwd ((b i64) (nt i64) (d i64) (stride i64)) -> i64
  (let ((e i64 0))
    (while (< e (* (* b (+ nt 1)) d))
      (let* ((j i64 (urem e d)) (u i64 (urem (udiv e d) (+ nt 1))) (row i64 (udiv e (* (+ nt 1) d))) (v i64 0) (acc f64 0.0))
        (if (= u 0) (set! acc (call-leaf get 0 (+ (* row stride) j))))
        (while (<= v nt)
          (if (!= v u)
            (let* ((lo i64 (if (< u v) u v)) (hi i64 (if (< u v) v u)) (p i64 (+ (- (* lo nt) (shr (* lo (- lo 1)) 1)) (- (- hi lo) 1))))
              (let-mv ((vb i64) (v0 i64)) (call-leaf vector-at 1 row v nt d)
                (set! acc (f64+ acc (f64* (call-leaf get 0 (+ (+ (* row stride) d) p)) (call-leaf get vb (+ v0 j))))))))
          (set! v (+ v 1)))
        (let-mv ((ob i64) (o0 i64)) (call-leaf vector-at 3 row u nt d) (call-leaf put ob (+ o0 j) acc)))
      (set! e (+ e 1)))
    (return 0)))
;; 5: copies m rows of sn columns into rows of dn columns, dropping columns or adding zeros.
(def- run-copy ((m i64) (sn i64) (dn i64)) -> i64
  (let ((e i64 0))
    (while (< e (* m dn))
      (let ((c i64 (urem e dn)))
        (if (< c sn) (call-leaf put 1 e (call-leaf get 0 (+ (* (udiv e dn) sn) c)))
          (call-leaf put 1 e (if (= (static-get fault) 7) 0.00000095367431640625 0.0))))
      (set! e (+ e 1)))
    (return 0)))

;; Applies a fault to a finished launch: 1 makes the first output element NaN and 5 moves the sixth by 1. The others are 2, guards that
;; never trap; 3, a trap at every launch; 4, a trap that the launch itself reports; 6, failing allocations; 7, padding that is not
;; zero but far below any tolerance; 8, failing uploads.
(def- faulty () -> i64
  (let ((out i64 (if (= (static-get kind) 5) 1 (if (or (= (static-get kind) 2) (= (static-get kind) 3)) 2 3))))
    (if (= (static-get fault) 1) (call-leaf put out 0 (bits->f64 0x7ff8000000000000)))
    (if (= (static-get fault) 5) (call-leaf put out 5 (f64+ (call-leaf get out 5) 1.0)))
    (return 0)))

;; Reads the arguments through ps, which holds the address of each argument's own cell, and runs the kernel.
(def cu_launch ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (smem i64) (stream i64) (ps i64) (extra i64)) -> i64
  (let ((i i64 0)
        (j i64 0)
        (row i64 0)
        (n i64 0)
        (trap i64 0)
        (x i64 (bit-and gx 0xffffffff))
        (y i64 (bit-and gy 0xffffffff)))
    (while (and (< i (static-get n-kernels)) (!= (call-leaf function-of i) f)) (set! i (+ i 1)))
    (if (= i (static-get n-kernels)) (return (call-leaf done 10 f 0 400)))
    (set! row (* i 160))
    (set! n (load-u64 kernels (+ row 16)))
    (if (or (= ps 0)
          (!= (bit-or stream extra) 0)
          (!= (bit-and smem 0xffffffff) 0))
      (return (call-leaf done 10 f 0 1)))
    (static-set! kind (load-u64 kernels row))
    (static-set! dtype (load-u64 kernels (+ row 8)))
    (static-set! n-bufs (call-leaf arrays-of (static-get kind)))
    (while (< j n)
      (let ((cell i64 (call-leaf ld64 (+ ps (* j 8)))) (v i64 0))
        (if (= cell 0) (return (call-leaf done 10 f j 1)))
        (set! v (if (= (bit-and (shr (load-u64 kernels (+ row 24)) j) 1) 1) (call-leaf ld64 cell) (call-leaf ld32 cell)))
        (put-u64! args (* (bit-and j 63) 8) v)
        (call-leaf mix v))
      (set! j (+ j 1)))
    (call-leaf mix x)
    (call-leaf mix y)
    (call-leaf mix (bit-and gz 0xffffffff))
    (set! trap (call-leaf refusals x y))
    (if (or (!= (bit-and gz 0xffffffff) 1)
          (!= (bit-and bx 0xffffffff) 256)
          (!= (bit-and by 0xffffffff) 1)
          (!= (bit-and bz 0xffffffff) 1))
      (set! trap 1))
    (if (= (static-get fault) 4) (return (call-leaf done 10 f bx 719)))
    (cond
      ((!= (static-get pending) 0) (return (call-leaf done 10 f bx (static-get pending))))
      ((= (static-get fault) 3) (static-set! pending 719))
      ((!= trap 0) (if (!= (static-get fault) 2) (static-set! pending 719)))
      ((= (static-get kind) 0) (call-leaf run-smallk (call-leaf dim 0) (call-leaf dim 1) (call-leaf dim 2)))
      ((<= (static-get kind) 2) (call-leaf run-relu-bwd (call-leaf dim 0) (call-leaf dim 1) (call-leaf dim 2)))
      ((= (static-get kind) 3) (call-leaf run-interact (call-leaf dim 0) (call-leaf dim 1) (call-leaf dim 2) (call-leaf dim 3)))
      ((= (static-get kind) 4) (call-leaf run-interact-bwd (call-leaf dim 0) (call-leaf dim 1) (call-leaf dim 2) (call-leaf dim 3)))
      (else (call-leaf run-copy (call-leaf dim 0) (call-leaf dim 1) (call-leaf dim 2))))
    (if (= trap 0) (call-leaf faulty))
    (return (call-leaf done 10 f bx 0))))
