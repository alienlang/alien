;;; A stand-in for the runtime library libalien_ml_rt.so on top of fake_cuda.als, for zero_copy_driver.aln on hosts without a
;;; GPU. It knows the one plan of that driver, x + y and its BF16 copy, and follows the rules of the real library that the
;;; driver checks: contexts share nothing, patched runs count which buffers they stage, a pool keeps freed blocks up to
;;; its cap, and a block above the cap is freed only after the stream that uses it is done.
;;;
;;; To plant a fault, run_driver.aln replaces the 0 of fault below.

(extern-leaf c_memcpy "memcpy" ((d i64) (s i64) (n i64)) -> i64)
(extern-leaf c_strnlen "strnlen" ((s i64) (n i64)) -> i64)
(extern-leaf cuda_init "cuInit" ((flags i64)) -> i64)
(extern-leaf cuda_alloc "fake_cuda_alloc" ((n i64)) -> i64)
(extern-leaf cuda_free "fake_cuda_free" ((p i64)) -> i64)
(extern-leaf cuda_at "fake_cuda_at" ((p i64) (n i64)) -> i64)
(extern-leaf cuda_stream "fake_cuda_new_stream" () -> i64)
(extern-leaf cuda_stream_ok "fake_cuda_stream_ok" ((stream i64)) -> i64)
(extern-leaf cuda_join "fake_cuda_join" ((stream i64)) -> i64)
(extern-leaf note "fake_cuda_note" ((id i64) (a i64) (b i64)) -> i64)
(extern-leaf prefix "fake_cuda_prefix" ((p i64) (n i64)) -> i64)
(extern-leaf digest "fake_cuda_digest" ((p i64) (n i64)) -> i64)

(static-i64 fault 0)

;; A session: its cap and the bytes and blocks in its pool, what trims did, its own stream, the one it uses, and one with
;; unfinished work, and the counters of patched runs.
(struct-layout Context
  (live i64) (cap i64) (pool i64) (entries i64) (trims i64) (trimmed i64) (evictions i64) (own i64) (stream i64) (busy i64)
  (plan i64) (patched i64) (hits i64) (fallbacks i64) (saved i64) (pad i64))
(static-buf contexts 256 :align 8)
;; A tensor: its session, or 0 when it is dead, its device address, or 0 when only its size matters, and its size.
(struct-layout Tensor (owner i64) (dev i64) (nbytes i64) (numel i64) (dtype i64) (width i64))
(static-buf tensors 6144 :align 8)
(static-i64 tensor-count 0)

(def- as_u64p ((p i64)) -> (values (ptr u64 mut) i64) (return (values p 0)))
(def- as_u32p ((p i64)) -> (values (ptr u32 mut) i64) (return (values p 0)))
(def- as_u16p ((p i64)) -> (values (ptr u16 mut) i64) (return (values p 0)))
(def- as_u8p ((p i64)) -> (values (ptr u8 mut) i64) (return (values p 0)))
(def- as_f32p ((p i64)) -> (values (ptr f32 mut) i64) (return (values p 0)))
(def- ld64 ((p i64)) -> i64
  (let-mv ((q (ptr u64 mut)) (z i64)) (call-leaf as_u64p p) (return (ptr-load-u64 q z))))
(def- ld32 ((p i64)) -> i64
  (let-mv ((q (ptr u32 mut)) (z i64)) (call-leaf as_u32p p) (return (ptr-load-u32 q z))))
(def- ld8 ((p i64)) -> i64
  (let-mv ((q (ptr u8 mut)) (z i64)) (call-leaf as_u8p p) (return (ptr-load-u8 q z))))
(def- st64 ((p i64) (v i64)) -> i64
  (let-mv ((q (ptr u64 mut)) (z i64)) (call-leaf as_u64p p) (ptr-put-u64! q z v) (return 0)))
(def- st32 ((p i64) (v i64)) -> i64
  (let-mv ((q (ptr u32 mut)) (z i64)) (call-leaf as_u32p p) (ptr-put-u32! q z (bit-and v 0xffffffff)) (return 0)))
(def- st8 ((p i64) (v i64)) -> i64
  (let-mv ((q (ptr u8 mut)) (z i64)) (call-leaf as_u8p p) (ptr-put-u8! q z v) (return 0)))
(def- low ((v i64)) -> i64 (return (bit-and v 0xffffffff)))

;; Session i is the handle 0xb40a000000001000 * (i + 1). Its place in the table, or -1 for one that is not live.
(def- find_context ((st i64)) -> i64
  (let ((i i64 (- (shr (bit-and st 0xffff) 12) 1)))
    (if (or (< i 0) (> i 1) (!= st (+ 0xb40a000000000000 (shl (+ i 1) 12)))) (return -1))
    (return (if (= (field-get Context live contexts (* i 128)) 1) (* i 128) -1))))
;; Place of live tensor h of the session st, or -1. Handle 32768 + n is tensor n.
(def- find_tensor ((st i64) (h i64)) -> i64
  (let ((n i64 (- h 32768)))
    (if (or (< n 0) (> n 127) (< (call-leaf find_context st) 0)) (return -1))
    (return (if (= (field-get Tensor owner tensors (* n 48)) st) (* n 48) -1))))

(def create ((backend i64) (device i64) (threads i64)) -> i64
  (attrs (link-name "alien_ml_ffi_gpu_create"))
  (call-leaf note 1 (call-leaf low device) (call-leaf low threads))
  (let ((c i64 (if (= (field-get Context live contexts 0) 0) 0 128)))
    (if (or (!= (call-leaf ld32 backend) 0x61647563) (!= (call-leaf low device) 0) (!= (call-leaf low threads) 2))
        (return 0))
    (if (or (= (field-get Context live contexts c) 1) (!= (call-leaf low (call-leaf cuda_init 0)) 0)) (return 0))
    (field-put! Context live contexts c 1)
    (field-put! Context own contexts c (call-leaf cuda_stream))
    (field-put! Context stream contexts c (field-get Context own contexts c))
    (return (+ 0xb40a000000000000 (shl (+ (shr c 7) 1) 12)))))
(def destroy ((st i64)) -> i64
  (attrs (link-name "alien_ml_ffi_destroy"))
  (call-leaf note 2 st 0)
  (let ((c i64 (call-leaf find_context st)) (n i64 0))
    (if (or (< c 0) (> c 128) (= (static-get fault) 13)) (return -3))
    (while (< n 128)
      (if (= (field-get Tensor owner tensors (* n 48)) st)
          (call-leaf cuda_free (field-get Tensor dev tensors (* n 48))))
      (set! n (+ n 1)))
    (field-put! Context live contexts c 0)
    (return 0)))
;; The text of the last error, which is always the same one.
(static-data error-text (array u64 1) (0x656b6166) :ro)
(static-data error-addr (array u64 1) ((static-addr error-text)) :ro)
(def last_error () -> i64
  (attrs (link-name "alien_ml_ffi_last_error"))
  (return (table-ref error-addr 0)))

;; A new tensor of n elements, on the device when real is 1. Gives its handle, or 0.
(def- new_tensor ((st i64) (dtype i64) (n i64) (real i64)) -> i64
  (let ((t0 i64 (static-get tensor-count)) (w i64 (if (= dtype 0) 4 2)) (dev i64 0))
    (if (or (< t0 0) (> t0 127) (<= n 0) (and (!= dtype 0) (!= dtype 8))) (return 0))
    (if (= real 1) (progn (set! dev (call-leaf cuda_alloc (* n w))) (if (= dev 0) (return 0))))
    (static-set! tensor-count (+ t0 1))
    (field-put! Tensor owner tensors (* t0 48) st)
    (field-put! Tensor dev tensors (* t0 48) dev)
    (field-put! Tensor nbytes tensors (* t0 48) (* n w))
    (field-put! Tensor numel tensors (* t0 48) n)
    (field-put! Tensor dtype tensors (* t0 48) dtype)
    (field-put! Tensor width tensors (* t0 48) w)
    (return (+ 32768 t0))))

(def upload ((st i64) (dtype i64) (src i64) (n i64) (out i64)) -> i64
  (attrs (link-name "alien_ml_ffi_upload"))
  (call-leaf note 3 (call-leaf low dtype) (call-leaf digest src (* n (if (= (call-leaf low dtype) 0) 4 2))))
  (let ((h i64 (if (< (call-leaf find_context st) 0) 0 (call-leaf new_tensor st (call-leaf low dtype) n 1))) (k i64 0))
    (if (= h 0) (return -1))
    (set! k (call-leaf find_tensor st h))
    (if (or (< k 0) (> k 6096)) (return -7))
    (call-leaf c_memcpy (call-leaf cuda_at (field-get Tensor dev tensors k) (field-get Tensor nbytes tensors k))
               src (field-get Tensor nbytes tensors k))
    (return (call-leaf st64 out h))))
(def download ((st i64) (h i64) (dst i64) (cap i64) (out i64)) -> i64
  (attrs (link-name "alien_ml_ffi_download"))
  (call-leaf note 4 h cap)
  (let ((k i64 (call-leaf find_tensor st h)) (n i64 0))
    (if (or (< k 0) (> k 6096)) (return -7))
    (set! n (field-get Tensor nbytes tensors k))
    (if (u< cap n) (return -4))
    (call-leaf c_memcpy dst (call-leaf cuda_at (field-get Tensor dev tensors k) n) n)
    (return (call-leaf st64 out (if (= (static-get fault) 14) (- n 4) n)))))
;; The fields of RtFfiTensorView in order: host address, device address, handle, elements, bytes, and six of 32 bits.
(def view ((st i64) (h i64) (out i64)) -> i64
  (attrs (link-name "alien_ml_ffi_tensor_view"))
  (call-leaf note 5 st h)
  (let ((k i64 (call-leaf find_tensor st h)))
    (if (or (< k 0) (> k 6096)) (return -7))
    (call-leaf st64 out 0)
    (call-leaf st64 (+ out 8) (field-get Tensor dev tensors k))
    (call-leaf st64 (+ out 16) h)
    (call-leaf st64 (+ out 24) (field-get Tensor numel tensors k))
    (call-leaf st64 (+ out 32) (field-get Tensor nbytes tensors k))
    (call-leaf st32 (+ out 40) (field-get Tensor dtype tensors k))
    (call-leaf st32 (+ out 44) (field-get Tensor width tensors k))
    (call-leaf st32 (+ out 48) 2)
    (call-leaf st64 (+ out 52) 0)
    (return (call-leaf st32 (+ out 60) 0))))

;; ---- Pool ----

;; Returns every pooled block of the session at c to the driver.
(def- empty_pool ((c i64)) -> i64
  (let ((n i64 (field-get Context pool contexts c)))
    (field-put! Context trimmed contexts c (+ (field-get Context trimmed contexts c) n))
    (field-put! Context evictions contexts c
                (+ (field-get Context evictions contexts c) (field-get Context entries contexts c)))
    (field-put! Context trims contexts c (+ (field-get Context trims contexts c) 1))
    (field-put! Context pool contexts c 0)
    (field-put! Context entries contexts c 0)
    (return n)))
;; A freed block goes to the pool, after the others left if it doesn't fit beside them. One above the cap goes to the driver.
(def free_tensor ((st i64) (h i64)) -> i64
  (attrs (link-name "alien_ml_ffi_free"))
  (call-leaf note 6 st h)
  (let ((k i64 (call-leaf find_tensor st h)) (c i64 (call-leaf find_context st)) (n i64 0) (cap i64 0))
    (if (or (< k 0) (> k 6096) (< c 0) (> c 128)) (return -7))
    (set! n (field-get Tensor nbytes tensors k))
    (set! cap (field-get Context cap contexts c))
    (if (and (!= cap 0) (> n cap) (!= (field-get Context busy contexts c) 0) (!= (static-get fault) 11))
      (progn
        (if (!= (call-leaf cuda_join (field-get Context busy contexts c)) 0) (return -10))
        (field-put! Context busy contexts c 0)))
    (field-put! Tensor owner tensors k 0)
    (if (and (!= cap 0) (> n cap))
      (progn
        (field-put! Context trimmed contexts c (+ (field-get Context trimmed contexts c) n))
        (field-put! Context evictions contexts c
                    (+ (field-get Context evictions contexts c) (if (= (static-get fault) 12) 2 1))))
      (progn
        (if (and (!= cap 0) (> (+ (field-get Context pool contexts c) n) cap) (!= (static-get fault) 8))
            (call-leaf empty_pool c))
        (field-put! Context pool contexts c (+ (field-get Context pool contexts c) n))
        (field-put! Context entries contexts c (+ (field-get Context entries contexts c) 1))))
    (if (!= (field-get Tensor dev tensors k) 0) (call-leaf cuda_free (field-get Tensor dev tensors k)))
    (return 0)))
(def set_cap ((st i64) (mb i64)) -> i64
  (attrs (link-name "alien_ml_ctx_set_pool_cap_mb"))
  (call-leaf note 7 st mb)
  (let ((c i64 (call-leaf find_context st)))
    (if (or (< c 0) (> c 128) (and (u> mb 0x1000000) (!= (static-get fault) 7))) (return -1))
    (field-put! Context cap contexts c (shl mb 20))
    (if (> (field-get Context pool contexts c) (shl mb 20)) (call-leaf empty_pool c))
    (return 0)))
(def trim ((st i64) (target i64) (out i64)) -> i64
  (attrs (link-name "alien_ml_ctx_trim_pool"))
  (call-leaf note 8 st target)
  (let ((c i64 (call-leaf find_context st)))
    (if (or (< c 0) (> c 128) (!= target 0)) (return -1))
    (if (= (static-get fault) 10) (field-put! Context cap contexts (- 128 c) 4096))
    (return (call-leaf st64 out (if (= (static-get fault) 9) 0 (call-leaf empty_pool c))))))
;; The fields of RtDlPoolStats in order.
(def pool_stats ((st i64) (out i64)) -> i64
  (attrs (link-name "alien_ml_ctx_pool_stats"))
  (call-leaf note 9 st 0)
  (let ((c i64 (call-leaf find_context st)))
    (if (or (< c 0) (> c 128)) (return -1))
    (call-leaf st64 out (field-get Context pool contexts c))
    (call-leaf st64 (+ out 8) (field-get Context cap contexts c))
    (call-leaf st64 (+ out 16) (field-get Context entries contexts c))
    (call-leaf st64 (+ out 24) (field-get Context trims contexts c))
    (call-leaf st64 (+ out 32) (field-get Context trimmed contexts c))
    (call-leaf st64 (+ out 40) (field-get Context evictions contexts c))
    (return (call-leaf st64 (+ out 48) 0))))

;; ---- Requests in text ----

;; Whether the n bytes at p start with the literal, and the number after it.
(def- starts ((p i64) (n i64) (s (slice u8))) -> i64
  (let ((i i64 0))
    (if (< n (len s)) (return 0))
    (while (< i (len s)) (if (!= (call-leaf ld8 (+ p i)) (at s i)) (return 0)) (set! i (+ i 1)))
    (return 1)))
(def- number ((p i64) (end i64)) -> i64
  (let ((v i64 0))
    (while (and (< p end) (u< (- (call-leaf ld8 p) 48) 10))
      (set! v (+ (* v 10) (- (call-leaf ld8 p) 48))) (set! p (+ p 1)))
    (return (if (= p end) v -1))))
;; Writes "OK 1 v\n" and returns its length.
(def- reply ((out i64) (cap i64) (v i64)) -> i64
  (let ((n i64 1) (x i64 (udiv v 10)) (i i64 0))
    (while (!= x 0) (set! n (+ n 1)) (set! x (udiv x 10)))
    (if (< cap (+ n 7)) (return -4))
    (call-leaf st32 out 0x31204b4f)
    (call-leaf st8 (+ out 4) 32)
    (set! i n)
    (while (> i 0) (set! i (- i 1)) (call-leaf st8 (+ (+ out 5) i) (+ 48 (urem v 10))) (set! v (udiv v 10)))
    (call-leaf st8 (+ (+ out 5) n) 10)
    (call-leaf st8 (+ (+ out 6) n) 0)
    (return (+ n 6))))
;; Plan 7 of a session, tensors that have a size only, and their release.
(def request ((st i64) (cmd i64) (n i64) (out i64) (cap i64)) -> i64
  (attrs (link-name "alien_ml_ffi_exec_cmd"))
  (call-leaf note 10 n (call-leaf prefix cmd n))
  (let ((c i64 (call-leaf find_context st)) (v i64 0))
    (if (or (< c 0) (> c 128) (!= (call-leaf c_strnlen cmd n) n)) (return -1))
    (cond
      ((= (call-leaf starts cmd n
            (bytes "PLAN_CREATE_INLINE INPUTS 2;OUTPUTS 2 0 1;NOPS 2;EW_BINARY add p:0 p:1;CAST bf16 r:0")) 1)
       (field-put! Context plan contexts c 7)
       (set! v 7))
      ((= (call-leaf starts cmd n (bytes "ALLOC f32 ")) 1)
       (set! v (call-leaf new_tensor st 0 (call-leaf number (+ cmd 10) (+ cmd n)) 0)))
      ((= (call-leaf starts cmd n (bytes "FREE ")) 1)
       (if (!= (call-leaf free_tensor st (call-leaf number (+ cmd 5) (+ cmd n))) 0) (return -5))
       (set! v 1)))
    (return (if (= v 0) -5 (call-leaf reply out cap v)))))

;; ---- Plan runs ----

(def get_stream ((st i64) (out i64)) -> i64
  (attrs (link-name "alien_ml_dlpack_get_stream"))
  (call-leaf note 11 st 0)
  (let ((c i64 (call-leaf find_context st)))
    (if (or (< c 0) (> c 128)) (return -1))
    (return (call-leaf st64 out (field-get Context stream contexts c)))))
(def set_stream ((st i64) (stream i64)) -> i64
  (attrs (link-name "alien_ml_dlpack_set_stream"))
  (call-leaf note 12 st stream)
  (let ((c i64 (call-leaf find_context st)))
    (if (or (< c 0) (> c 128) (and (!= stream -1) (= (call-leaf cuda_stream_ok stream) 0))) (return -1))
    (field-put! Context stream contexts c (if (= stream -1) (field-get Context own contexts c) stream))
    (return 0)))

;; Host memory of the buffer that the RtDlPtrArg at p describes, or 0 when it isn't n elements of this type.
(def- buffer ((p i64) (n i64) (dtype i64)) -> i64
  (let ((dev i64 (call-leaf ld64 p)) (w i64 (if (= dtype 0) 4 2)))
    (if (or (!= (call-leaf ld64 (+ p 8)) n) (!= (call-leaf ld32 (+ p 16)) dtype)
            (!= (call-leaf ld32 (+ p 20)) 0) (!= (urem dev w) 0)) (return 0))
    (return (call-leaf cuda_at dev (* n w)))))
;; Counts whether a patched run reads or writes the buffer at p in place, which takes a multiple of 256, or stages it.
(def- count_buffer ((c i64) (p i64) (nbytes i64) (aliased i64)) -> i64
  (if (and (= (urem (call-leaf ld64 p) 256) 0) (= aliased 0))
    (progn
      (field-put! Context hits contexts c (+ (field-get Context hits contexts c) (if (= (static-get fault) 2) 0 1)))
      (field-put! Context saved contexts c (+ (field-get Context saved contexts c) nbytes)))
    (if (!= (static-get fault) 5)
        (field-put! Context fallbacks contexts c (+ (field-get Context fallbacks contexts c) 1))))
  (return 0))
;; Element i of out gets the sum, and that of half its BF16 value, rounded to even.
(def- add ((x i64) (y i64) (out i64) (half i64) (n i64)) -> i64
  (let ((i i64 0))
    (let-mv ((xs (ptr f32 mut)) (z0 i64)) (call-leaf as_f32p x)
      (let-mv ((ys (ptr f32 mut)) (z1 i64)) (call-leaf as_f32p y)
        (let-mv ((os (ptr f32 mut)) (z2 i64)) (call-leaf as_f32p out)
          (let-mv ((hs (ptr u16 mut)) (z3 i64)) (call-leaf as_u16p half)
            (while (< i n)
              (let* ((sum f32 (f32+ (ptr-load-f32 xs i) (ptr-load-f32 ys i))) (u i64 (f32->bits sum)))
                (ptr-put-f32! os i sum)
                (ptr-put-u16! hs i (bit-and (shr (+ (+ u 0x7fff) (bit-and (shr u 16) 1)) 16) 0xffff)))
              (set! i (+ i 1)))
            (return 0)))))))
;; Flags are 1 for a run that nobody waits for, 2 for one without a graph and 4 for a patched one.
(def run ((st i64) (plan i64) (stream i64) (nin i64) (in i64) (nout i64) (out i64) (flags i64)) -> i64
  (attrs (link-name "alien_ml_dlpack_plan_run_ptrs"))
  (call-leaf note 13 (+ (shl plan 8) (call-leaf low flags)) stream)
  (call-leaf note 13 (call-leaf ld64 in) (call-leaf ld64 (+ in 24)))
  (call-leaf note 13 (call-leaf ld64 out) (call-leaf ld64 (+ out 24)))
  (let* ((c i64 (call-leaf find_context st)) (bits i64 (call-leaf low flags))
         (n i64 0x400000) (x i64 (call-leaf buffer in n 0))
         (y i64 (call-leaf buffer (+ in 24) n 0)) (o0 i64 (call-leaf buffer out n 0))
         (o1 i64 (call-leaf buffer (+ out 24) n 8))
         (alias i64
                (if (or (= (call-leaf ld64 out) (call-leaf ld64 in))
                        (= (call-leaf ld64 out) (call-leaf ld64 (+ in 24)))) 1 0)))
    (if (or (< c 0) (> c 128) (!= (call-leaf low nin) 2) (!= (call-leaf low nout) 2)) (return -1))
    (if (and (!= (field-get Context plan contexts c) plan) (!= (static-get fault) 6)) (return -7))
    (if (or (= x 0) (= y 0) (= o0 0) (= o1 0) (and (!= stream 0) (= (call-leaf cuda_stream_ok stream) 0))) (return -1))
    (if (and (!= bits 2) (!= bits 4) (!= bits 5)) (return -1))
    (if (and (= (static-get fault) 3) (!= (urem (call-leaf ld64 out) 256) 0)) (set! o0 (- o0 4)))
    (if (and (= (static-get fault) 4) (= alias 1)) (return 0))
    (call-leaf add x y o0 o1 n)
    (if (and (= (static-get fault) 1) (!= bits 2))
        (call-leaf st32 (+ o0 0xfffffc) (+ (call-leaf ld32 (+ o0 0xfffffc)) 1)))
    (if (= bits 5) (field-put! Context busy contexts c stream))
    (if (!= bits 2)
      (progn
        (field-put! Context patched contexts c 1)
        (call-leaf count_buffer c in 0x1000000 0)
        (call-leaf count_buffer c (+ in 24) 0x1000000 0)
        (call-leaf count_buffer c out 0x1000000 alias)
        (call-leaf count_buffer c (+ out 24) 0x800000 0)))
    (return 0)))
;; The fields of RtDlPlanPatchStats in order: whether patching is on and live, patched inputs and outputs, and counters.
(def patch_stats ((st i64) (plan i64) (out i64)) -> i64
  (attrs (link-name "alien_ml_dlpack_plan_patch_stats"))
  (call-leaf note 14 st plan)
  (let* ((c i64 (call-leaf find_context st)) (p i64 0))
    (if (or (< c 0) (> c 128) (!= plan 7)) (return -7))
    (set! p (field-get Context patched contexts c))
    (call-leaf st32 out p)
    (call-leaf st32 (+ out 4) p)
    (call-leaf st32 (+ out 8) (* p 2))
    (call-leaf st32 (+ out 12) (* p 2))
    (call-leaf st64 (+ out 16) (field-get Context hits contexts c))
    (call-leaf st64 (+ out 24) (field-get Context fallbacks contexts c))
    (call-leaf st64 (+ out 32) (field-get Context saved contexts c))
    (call-leaf st64 (+ out 40) 0)
    (return (call-leaf st64 (+ out 48) 0))))
