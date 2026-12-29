;;; tests/ml/ffi/dw_stream_drivers/mock_cuda.als -- CUDA driver for rt_dw_stream.c on a host without a GPU.
;;;
;;; m15_dw_stream_ffi_test.aln links this module as libcuda.so.1. It checks call arguments, counts live allocations and
;;; handles, runs the three stream kernels on the CPU, and fails one chosen call: call k of function `sym`, counted
;;; separately for the thread that called mock_reset (role 0) and for all others (role 1). Device memory is host memory
;;; that starts as 0xEE bytes. A failed free still frees, as the caller can't use the memory either way.
;;;
;;; Alien reads names without case, so each cu... leaf is lower case here and the linker gives it its exact C name. Every
;;; function returns 0 or 1. Its number is the argument of `hit`.

(extern-leaf c_lock "pthread_mutex_lock" ((m (slice u8 mut) :borrowed)) -> i64)
(extern-leaf c_unlock "pthread_mutex_unlock" ((m (slice u8 mut) :borrowed)) -> i64)
(extern-leaf c_self "pthread_self" () -> i64)
(extern-leaf c_memalign "posix_memalign" ((out i64) (align i64) (n i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_memset "memset" ((p i64) (v i64) (n i64)) -> i64)
(extern-leaf c_memcpy "memcpy" ((to i64) (from i64) (n i64)) -> i64)
(extern-leaf c_log1p "log1p" ((x f64)) -> f64)

;; Zero bytes are an unlocked glibc mutex.
(static-buf mu 64 :align 8)
;; Calls so far of each function: 24 words for role 0, then 24 for role 1.
(static-buf calls 384 :align 8)
;; Addresses of the live allocations, or 0. The stream keeps device memory that a faulted batch may still use, and the next
;; mock_reset frees it.
(static-buf blocks 512 :align 8)
;; Live allocations, live handles, and whether the chosen call failed.
(static-buf state 24 :align 8)
(static-i64 main_thread 0)
(static-i64 next_handle 0)
(static-i64 fail_sym 0)
(static-i64 fail_k 0)
(static-i64 fail_role 0)
(const-cstr dense_name "dw_stream_dense_preproc_bf16")
(const-cstr hash_name "dw_stream_jagged_hash_mod")
(const-cstr uhm_name "dw_stream_uhm_trunc_pad")

;; ---- Memory by address ----

(def- as64 ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as32 ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- as8 ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- as16 ((a i64)) -> (values (ptr u16 mut) i64) (return (values a 0)))
(def- ld ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as64 a) (return (ptr-load-u64 p z))))
(def- ld32 ((a i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as32 a) (return (ptr-load-u32 p z))))
(def- ldf ((a i64)) -> f32 (return (bits->f32 (call-leaf ld32 a))))
(def- st ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as64 a) (ptr-put-u64! p z v) (return 0)))
(def- st32 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as32 a) (ptr-put-u32! p z v) (return 0)))
(def- st16 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u16 mut)) (z i64)) (call-leaf as16 a) (ptr-put-u16! p z v) (return 0)))
;; Whether the C string at p is name, which includes its terminator.
(def- same_name ((p i64) (name (slice u8))) -> i64
  (let ((i i64 0) (c i64 0))
    (while (< i (len name))
      (let-mv ((q (ptr u8 mut)) (z i64)) (call-leaf as8 (+ p i)) (set! c (ptr-load-u8 q z)))
      (if (!= c (at name i)) (return 0))
      (set! i (+ i 1)))
    (return 1)))
;; A C int or unsigned argument, whose upper half is undefined.
(def- int32 ((v i64)) -> i64 (return (sar (shl v 32) 32)))
(def- uint32 ((v i64)) -> i64 (return (bit-and v 0xffffffff)))

;; ---- Controls and accounting ----

;; Frees all memory, clears all counts and chooses the call to fail.
(def mock_reset ((sym i64) (k i64) (role i64)) -> i64
  (let ((i i64 0))
    (while (< i 64)
      (if (!= (load-u64 blocks (shl i 3)) 0) (call-leaf c_free (load-u64 blocks (shl i 3))))
      (put-u64! blocks (shl i 3) 0)
      (set! i (+ i 1))))
  (static-set! main_thread (call-leaf c_self))
  (static-set! next_handle 0x1000)
  (slice-memset! calls 0 0 384)
  (slice-memset! state 0 0 24)
  (static-set! fail_sym (call-leaf int32 sym))
  (static-set! fail_k (call-leaf int32 k))
  (static-set! fail_role (call-leaf int32 role))
  (return 0))
;; Word i of state.
(def mock_state ((i i64)) -> i64 (return (load-u64 state (shl i 3))))

;; Counts a call of function sym. Returns 1 if it is the one to fail.
(def- hit ((sym i64)) -> i64
  (let ((role i64 (if (= (call-leaf c_self) (static-get main_thread)) 0 1))
        (n i64 0)
        (bad i64 0)
        (at i64 0))
    (set! at (shl (+ (* role 24) sym) 3))
    (call-leaf c_lock mu)
    (set! n (load-u64 calls at))
    (put-u64! calls at (+ n 1))
    (if (and (= n (static-get fail_k))
          (= sym (static-get fail_sym))
          (= role (static-get fail_role)))
      (progn (set! bad 1) (put-u64! state 16 1)))
    (call-leaf c_unlock mu)
    (return bad)))
;; Adds n to word i of state.
(def- add ((i i64) (n i64)) -> i64
  (call-leaf c_lock mu)
  (put-u64! state (shl i 3) (+ (load-u64 state (shl i 3)) n))
  (call-leaf c_unlock mu)
  (return 0))

;; Replaces address a in blocks by b. Returns 1 if a was there. Address 0 stands for a free place.
(def- swap_block ((a i64) (b i64)) -> i64
  (let ((i i64 0) (found i64 0))
    (call-leaf c_lock mu)
    (while (< i 64)
      (if (and (= found 0) (= (load-u64 blocks (shl i 3)) a))
        (progn (put-u64! blocks (shl i 3) b) (set! found 1)))
      (set! i (+ i 1)))
    (call-leaf c_unlock mu)
    (return found)))

;; Allocates n bytes for *out.
(def- mem ((sym i64) (out i64) (n i64)) -> i64
  (if (= (call-leaf hit sym) 1) (return 1))
  (if (!= (call-leaf int32 (call-leaf c_memalign out 256 n)) 0) (return 1))
  (call-leaf c_memset (call-leaf ld out) 238 n)
  (if (= (call-leaf swap_block 0 (call-leaf ld out)) 0) (return 1))
  (return (call-leaf add 0 1)))
;; Frees p, unless it isn't a live allocation.
(def- drop ((sym i64) (p i64)) -> i64
  (if (= p 0) (return 1))
  (if (= (call-leaf swap_block p 0) 0) (return 1))
  (call-leaf c_free p)
  (call-leaf add 0 -1)
  (return (call-leaf hit sym)))
;; Makes a handle for *out.
(def- make ((sym i64) (out i64)) -> i64
  (let ((h i64 0))
    (if (= (call-leaf hit sym) 1) (return 1))
    (call-leaf add 1 1)
    (set! h (static-get next_handle))
    (static-set! next_handle (+ h 1))
    (return (call-leaf st out h))))
(def- gone ((sym i64)) -> i64
  (call-leaf add 1 -1)
  (return (call-leaf hit sym)))
;; 1 if x is 0.
(def- null ((x i64)) -> i64 (return (if (= x 0) 1 0)))

;; ---- Driver, context and memory ----

(def cuinit ((flags i64)) -> i64
  (return (bit-or (call-leaf hit 0) (if (= (call-leaf uint32 flags) 0) 0 1))))
(def cuctxgetcurrent ((out i64)) -> i64 (call-leaf st out 0xc7) (return (call-leaf hit 1)))
(def cuctxgetdevice ((out i64)) -> i64 (call-leaf st32 out 3) (return (call-leaf hit 2)))
(def cudevicegetattribute ((out i64) (attr i64) (dev i64)) -> i64
  (call-leaf st32 out 8)
  (return (bit-or (call-leaf hit 3) (if (and (= (call-leaf int32 attr) 75) (= (call-leaf int32 dev) 3)) 0 1))))
(def cuctxpushcurrent_v2 ((c i64)) -> i64 (return (bit-or (call-leaf hit 4) (if (= c 0xc7) 0 1))))
(def cuctxpopcurrent_v2 ((out i64)) -> i64 (call-leaf st out 0xc7) (return (call-leaf hit 5)))
;; Portable, write-combined memory only.
(def cumemhostalloc ((out i64) (n i64) (flags i64)) -> i64
  (return (if (= (call-leaf uint32 flags) 5) (call-leaf mem 6 out n) 1)))
(def cumemfreehost ((p i64)) -> i64 (return (call-leaf drop 7 p)))
(def cumemalloc_v2 ((out i64) (n i64)) -> i64 (return (call-leaf mem 8 out n)))
(def cumemfree_v2 ((p i64)) -> i64 (return (call-leaf drop 9 p)))
(def cumemcpyhtod_v2 ((d i64) (s i64) (n i64)) -> i64
  (if (= (call-leaf hit 10) 1) (return 1))
  (call-leaf c_memcpy d s n)
  (return 0))
(def cumemcpyhtodasync_v2 ((d i64) (s i64) (n i64) (q i64)) -> i64
  (if (= (call-leaf hit 11) 1) (return 1))
  (if (or (= q 0) (= n 0)) (return 1))
  (call-leaf c_memcpy d s n)
  (return 0))

;; ---- Modules, streams and events ----

(def cumoduleloaddataex ((out i64) (image i64) (n i64) (opts i64) (vals i64)) -> i64
  (return
    (if (and (!= image 0) (= (call-leaf uint32 n) 0) (= opts 0) (= vals 0))
      (call-leaf make 12 out)
      1)))
(def cumoduleunload ((m i64)) -> i64 (return (if (= m 0) 1 (call-leaf gone 13))))
;; Kernel handles are 0xd0, 0xd1 and 0xd2.
(def cumodulegetfunction ((out i64) (m i64) (name i64)) -> i64
  (if (= (call-leaf hit 14) 1) (return 1))
  (if (= m 0) (return 1))
  (if (= (call-leaf same_name name dense_name) 1) (return (call-leaf st out 0xd0)))
  (if (= (call-leaf same_name name hash_name) 1) (return (call-leaf st out 0xd1)))
  (if (= (call-leaf same_name name uhm_name) 1) (return (call-leaf st out 0xd2)))
  (return 1))
(def custreamcreate ((out i64) (flags i64)) -> i64
  (return (if (= (call-leaf uint32 flags) 1) (call-leaf make 15 out) 1)))
(def custreamdestroy_v2 ((s i64)) -> i64 (return (if (= s 0) 1 (call-leaf gone 16))))
(def custreamsynchronize ((s i64)) -> i64 (return (bit-or (call-leaf hit 17) (call-leaf null s))))
(def custreamwaitevent ((s i64) (e i64) (flags i64)) -> i64
  (return
    (bit-or (call-leaf hit 18)
      (if (and (!= s 0) (!= e 0) (= (call-leaf uint32 flags) 0))
        0
        1))))
(def cueventcreate ((out i64) (flags i64)) -> i64
  (return (if (= (call-leaf uint32 flags) 2) (call-leaf make 19 out) 1)))
(def cueventdestroy_v2 ((e i64)) -> i64 (return (if (= e 0) 1 (call-leaf gone 20))))
(def cueventrecord ((e i64) (s i64)) -> i64
  (return (bit-or (call-leaf hit 21) (if (and (!= e 0) (!= s 0)) 0 1))))
(def cueventsynchronize ((e i64)) -> i64 (return (bit-or (call-leaf hit 22) (call-leaf null e))))

;; ---- Kernels ----

;; Imputes x, takes log(1 + x), normalizes and clamps it, and rounds to bf16, ties to even.
(def- dense ((x f32) (mean f32) (inv f32)) -> i64
  (let ((v f32 x) (s f32 0.0) (u i64 0))
    ;; Negative, infinite or NaN values count as 0.
    (if (or (= (f32-lt x 0.0) 1) (= (bit-and (f32->bits x) 0x7f800000) 0x7f800000)) (set! v (f32 0.0)))
    (if (= (f32-gt v (f32 1000000.0)) 1) (set! v (f32 1000000.0)))
    (set! s (f32* (f32- (f64->f32 (call-leaf c_log1p (f32->f64 v))) mean) inv))
    (cond
      ((!= (f32-ge s (f32 -10.0)) 1) (set! s (f32 -10.0)))
      ((= (f32-gt s (f32 10.0)) 1) (set! s (f32 10.0))))
    (set! u (f32->bits s))
    (return (bit-and (shr (bit-and (+ (+ u 0x7fff) (bit-and (shr u 16) 1)) 0xffffffff) 16) 0xffff))))
;; MurmurHash3 finalizer of x, modulo rows.
(def- hash_mod ((x i64) (rows i64)) -> i64
  (let ((h i64 x))
    (set! h (* (bit-xor h (shr h 33)) 0xff51afd7ed558ccd))
    (set! h (* (bit-xor h (shr h 33)) 0xc4ceb9fe1a85ec53))
    (return (urem (bit-xor h (shr h 33)) rows))))
;; Entry i of the offsets at p, which are 64-bit when wide.
(def- offset_at ((p i64) (wide i64) (i i64)) -> i64
  (return (if (!= wide 0) (call-leaf ld (+ p (shl i 3))) (call-leaf ld32 (+ p (shl i 2))))))

;; n values at x, normalized with the cyclic tables mean[nm] and inv[ni], to out.
(def- run_dense ((x i64) (n i64) (mean i64) (nm i64) (inv i64) (ni i64) (out i64)) -> i64
  (let ((i i64 0))
    (while (u< i n)
      (call-leaf st16 (+ out (shl i 1))
        (call-leaf dense (call-leaf ldf (+ x (shl i 2))) (call-leaf ldf (+ mean (shl (urem i nm) 2)))
                         (call-leaf ldf (+ inv (shl (urem i ni) 2)))))
      (set! i (+ i 1)))
    (return 0)))
;; Hashes the IDs of each of nt tables into its row count. Table t owns the rows from offs[t * batch] on.
(def- run_hash ((ids i64) (offs i64) (rows i64) (nt i64) (out i64) (batch i64) (seed i64) (wide i64)) -> i64
  (let ((t0 i64 0) (i i64 0) (hi i64 0))
    (while (u< t0 nt)
      (set! i (call-leaf offset_at offs wide (* t0 batch)))
      (set! hi (call-leaf offset_at offs wide (* (+ t0 1) batch)))
      (while (u< i hi)
        (call-leaf st (+ out (shl i 3))
          (call-leaf hash_mod (bit-xor (call-leaf ld (+ ids (shl i 3))) seed) (call-leaf ld (+ rows (shl t0 3)))))
        (set! i (+ i 1)))
      (set! t0 (+ t0 1)))
    (return 0)))
;; Keeps the last `width` IDs of each sequence and pads with zeros. offs has n entries.
(def- run_uhm ((offs i64) (n i64) (ids i64) (out i64) (width i64)) -> i64
  (let ((r i64 0) (lo i64 0) (hi i64 0) (take i64 0) (c i64 0))
    (while (u< (+ r 1) n)
      (set! lo (call-leaf ld (+ offs (shl r 3))))
      (set! hi (call-leaf ld (+ offs (shl (+ r 1) 3))))
      (set! take (if (u< (- hi lo) width) (- hi lo) width))
      (set! c 0)
      (while (u< c width)
        (call-leaf st (+ out (shl (+ (* r width) c) 3))
          (if (u< c take) (call-leaf ld (+ ids (shl (+ (- hi take) c) 3))) 0))
        (set! c (+ c 1)))
      (set! r (+ r 1)))
    (return 0)))

;; Runs a kernel on the parameters in the order of its PTX. The last one is a fault cell, which must be null. Parameter 10
;; of the hash kernel, the offset width, is 4 bytes wide and all others are 8.
(def culaunchkernel ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (shared i64) (s i64) (pv i64) (extra i64)) -> i64
  (local-buf v 96)
  (let ((k i64 (- f 0xd0))
        (n i64 0)
        (i i64 0)
        (bad i64 (call-leaf hit 23)))
    (if (= bad 1) (return 1))
    (if (or (= (call-leaf uint32 gx) 0)
          (!= (call-leaf uint32 gy) 1)
          (!= (call-leaf uint32 gz) 1))
      (return 1))
    (if (or (!= (call-leaf uint32 bx) 256)
          (!= (call-leaf uint32 by) 1)
          (!= (call-leaf uint32 bz) 1))
      (return 1))
    (if (or (!= (call-leaf uint32 shared) 0) (= s 0) (!= extra 0))
      (return 1))
    (set! n (cond ((= k 0) 9) ((= k 1) 12) (else 8)))
    (while (< i n)
      (put-u64! v (shl i 3)
        (if (and (= k 1) (= i 10)) (call-leaf ld32 (call-leaf ld (+ pv (shl i 3)))) (call-leaf ld (call-leaf ld (+ pv (shl i 3))))))
      (set! i (+ i 1)))
    (if (!= (load-u64 v (shl (- n 1) 3)) 0) (return 1))
    (cond
      ((= k 0)
       (call-leaf run_dense (load-u64 v 0) (load-u64 v 8) (load-u64 v 16) (load-u64 v 24) (load-u64 v 32) (load-u64 v 40)
                            (load-u64 v 48)))
      ((= k 1)
       (call-leaf run_hash (load-u64 v 0) (load-u64 v 16) (load-u64 v 32) (load-u64 v 40) (load-u64 v 48) (load-u64 v 64)
                           (load-u64 v 72) (load-u64 v 80)))
      ((= k 2)
       (call-leaf run_uhm (load-u64 v 0) (load-u64 v 8) (load-u64 v 16) (load-u64 v 32) (load-u64 v 48))))
    (return 0)))
