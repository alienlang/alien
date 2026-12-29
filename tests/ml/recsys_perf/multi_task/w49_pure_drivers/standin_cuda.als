;;; Stand-in for libcuda.so.1 that runs the packed MMoE kernels for mmoe_probe.aln on a host without a GPU.
;;;
;;; It hands out handles and device addresses that are no host addresses, with the top byte 0xb4 of a tagged AArch64 pointer,
;;; and accepts only the values it gave. A launch takes its parameter sizes from the kernel's PTX, reads every value through
;;; the array of addresses, and applies the kernels' guards: a null or misaligned slice, a length past 32 bits, an output that
;;; overlaps another slice or a wrong block size is a trap, which cuCtxSynchronize reports as 719. The two tower kernels
;;; compute their real result. The others mix all their inputs, which is enough to compare two runs. Each call writes one line
;;; to stderr, with the hash of the bytes that it copies, so two drivers can be compared call for call. After cuCtxDestroy the
;;; module, the kernel and the memory are gone, and every call that needs a context fails. A context created next starts as the
;;; first one did, also after a trap or a planted fault.
;;;
;;; The end of the PTX image can plant a fault. "=1" makes a launch that should trap succeed. "=2" and "=3" put a wrong number or
;;; a NaN at the end of every output from the second launch on, "=4" a NaN only in the last output, and "=5" a wrong number from
;;; the third launch on.

(extern-leaf c_write "write" ((fd i64) (s (slice u8) :borrowed)) -> i64)

(static-buf mem 1048576 :align 256)
(static-buf blocks 256)
(static-i64 nblocks 0)
(static-i64 top 0)
(static-buf line 1024)
(static-i64 nline 0)
(static-i64 context 0)
(static-i64 image 0)
(static-i64 fault 0)
;; Loaded kernel: family, element type (0 f32, 1 bf16, 2 f16), parameter count, their sizes, and the values of a launch.
(static-i64 family -1)
(static-i64 dtype 0)
(static-i64 nparams 0)
(static-buf sizes 256)
(static-buf values 256)
(static-i64 launches 0)
(static-i64 poisoned 0)

;; Families: name after "mmoe_", block size, slices, first output, and the slice that is always f32 or -1.
(const-bytes N0 "gate_combine_packed_")
(const-bytes N1 "gate_combine_mmoe4_")
(const-bytes N2 "gate_combine_bwd_fused_")
(const-bytes N3 "tower01_tc_fwd_")
(const-bytes N4 "tower01_tc_fwd_train_")
(const-bytes N5 "dxgate_add_dx_")
(const-bytes N6 "dymix_bmm_tc_")
(const-table Families (array i64 28) (256 4 2 3  256 4 2 3  256 5 3 2  256 4 3 -1  256 5 3 -1  256 4 3 -1  128 3 2 -1))
(def- fact ((i i64)) -> i64 (return (table-ref Families (+ (* (static-get family) 4) i))))

;; Host memory by address.
(def- as8 ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- as32 ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- as64 ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- host8 ((a i64)) -> i64 (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as8 a) (return (ptr-load-u8 p z))))
(def- host32 ((a i64)) -> i64 (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as32 a) (return (ptr-load-u32 p z))))
(def- host64 ((a i64)) -> i64 (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as64 a) (return (ptr-load-u64 p z))))
(def- set_host8 ((a i64) (x i64)) -> i64 (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as8 a) (ptr-put-u8! p z x) (return 0)))
(def- set_host32 ((a i64) (x i64)) -> i64 (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as32 a) (ptr-put-u32! p z x) (return 0)))
(def- set_host64 ((a i64) (x i64)) -> i64 (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as64 a) (ptr-put-u64! p z x) (return 0)))

;; ---- Log ----

(def- text ((s (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len s))
      (if (< (static-get nline) 1000)
          (progn (put! line (static-get nline) (at s i)) (static-set! nline (+ (static-get nline) 1))))
      (set! i (+ i 1)))
    (return 0)))
(def- hex ((x i64)) -> i64
  (local-buf d 17)
  (let ((shift i64 (- 60 (bit-and (clz (bit-or x 1)) 60))) (i i64 1))
    (put! d 0 32)
    (while (>= shift 0)
      (let ((n i64 (bit-and (shr x shift) 15)))
        (if (and (> i 0) (< i 17)) (put! d i (bit-and (if (< n 10) (+ n 48) (+ n 87)) 255))))
      (set! i (+ i 1))
      (set! shift (- shift 4)))
    (slice-sub used d 0 i)
    (return (call-leaf text used))))
;; Ends the line with the call's status and returns that. After a trap every call fails.
(def- done ((status i64)) -> i64
  (let ((rc i64 (if (= (static-get poisoned) 0) status 719)))
    (call-leaf text (bytes " ="))
    (call-leaf hex rc)
    (call-leaf text (bytes "\n"))
    (slice-sub used line 0 (static-get nline))
    (call-leaf c_write 2 used)
    (static-set! nline 0)
    (return rc)))

;; ---- Memory ----

(def- low32 ((x i64)) -> i64 (return (bit-and x 0xffffffff)))
;; Offset in mem of the n bytes at device address d, or -1 when they are not all in one block.
(def- offset ((d i64) (n i64)) -> i64
  (let ((i i64 0) (x i64 (- d 0xb400000000010000)))
    (while (< i (static-get nblocks))
      (let ((b i64 (load-u64 blocks (* i 16))) (size i64 (load-u64 blocks (+ (* i 16) 8))))
        (if (and (u<= b x) (u<= n size) (u<= (- x b) (- size n))) (return x)))
      (set! i (+ i 1)))
    (return -1)))
(def cu_alloc ((out i64) (n i64)) -> i64
  (attrs (link-name "cuMemAlloc_v2"))
  (call-leaf text (bytes "alloc")) (call-leaf hex n)
  (let ((k i64 (static-get nblocks)) (b i64 (static-get top)))
    (if (or (= (static-get context) 0) (>= k 16) (u> n 400000) (> (+ b n) 1048576)) (return (call-leaf done 2)))
    (put-u64! blocks (* k 16) b)
    (put-u64! blocks (+ (* k 16) 8) n)
    (static-set! nblocks (+ k 1))
    (static-set! top (+ (bit-and (+ b (+ n 255)) -256) 4096))
    (call-leaf set_host64 out (+ 0xb400000000010000 b))
    (return (call-leaf done 0))))

;; Copies n bytes from host address h to device address d, or back when back is 1, and logs their FNV-1a hash.
(def- copy ((d i64) (h i64) (n i64) (back i64)) -> i64
  (let ((x i64 (call-leaf offset d n)) (i i64 0) (b i64 0) (sum i64 0xcbf29ce484222325))
    (call-leaf hex d) (call-leaf hex n)
    (if (or (< x 0) (= h 0) (= (static-get context) 0)) (return (call-leaf done 1)))
    (while (< i n)
      (if (= back 0) (progn (set! b (call-leaf host8 (+ h i))) (put! mem (+ x i) b))
          (progn (set! b (at mem (+ x i))) (call-leaf set_host8 (+ h i) b)))
      (set! sum (* (bit-xor sum b) 1099511628211))
      (set! i (+ i 1)))
    (call-leaf hex sum)
    (return (call-leaf done 0))))
(def cu_upload ((d i64) (h i64) (n i64)) -> i64
  (attrs (link-name "cuMemcpyHtoD_v2")) (call-leaf text (bytes "h2d")) (return (call-leaf copy d h n 0)))
(def cu_download ((h i64) (d i64) (n i64)) -> i64
  (attrs (link-name "cuMemcpyDtoH_v2")) (call-leaf text (bytes "d2h")) (return (call-leaf copy d h n 1)))

;; ---- Device, context and module ----

(def cu_init ((flags i64)) -> i64
  (attrs (link-name "cuInit")) (call-leaf text (bytes "init")) (call-leaf hex (call-leaf low32 flags))
  (return (call-leaf done 0)))
(def cu_device ((out i64) (n i64)) -> i64
  (attrs (link-name "cuDeviceGet")) (call-leaf text (bytes "device")) (call-leaf hex (call-leaf low32 n))
  (call-leaf set_host32 out 5)
  (return (call-leaf done 0)))
(def cu_context ((out i64) (flags i64) (dev i64)) -> i64
  (attrs (link-name "cuCtxCreate_v2")) (call-leaf text (bytes "context")) (call-leaf hex (call-leaf low32 flags))
  (call-leaf hex (call-leaf low32 dev))
  (if (or (!= (call-leaf low32 dev) 5) (!= (static-get context) 0)) (return (call-leaf done 101)))
  (static-set! context 0xb4000000000c0000)
  (call-leaf set_host64 out (static-get context))
  (return (call-leaf done 0)))
;; Puts every static but the log's line and nline back to its value at program start.
(def- reset_ctx_state () -> i64
  (static-set! context 0) (static-set! image 0) (static-set! fault 0) (static-set! launches 0) (static-set! poisoned 0)
  (static-set! family -1) (static-set! dtype 0) (static-set! nparams 0) (static-set! nblocks 0) (static-set! top 0)
  (let ((i i64 0))
    (while (< i 1048576) (put-u64! mem i 0) (set! i (+ i 8)))
    (set! i 0)
    (while (< i 256) (put-u64! blocks i 0) (put-u64! sizes i 0) (put-u64! values i 0) (set! i (+ i 8)))
    (return 0)))
(def cu_destroy ((c i64)) -> i64
  (attrs (link-name "cuCtxDestroy_v2")) (call-leaf text (bytes "destroy")) (call-leaf hex c)
  (if (or (= c 0) (!= c (static-get context))) (return (call-leaf done 201)))
  (let ((rc i64 (call-leaf done 0)))
    (call-leaf reset_ctx_state)
    (return rc)))
(def cu_load ((out i64) (ptx i64)) -> i64
  (attrs (link-name "cuModuleLoadData")) (call-leaf text (bytes "load"))
  (let ((n i64 0))
    (while (!= (call-leaf host8 (+ ptx n)) 0) (set! n (+ n 1)))
    (if (or (< n 2) (= (static-get context) 0)) (return (call-leaf done 201)))
    (if (= (call-leaf host8 (+ ptx (- n 2))) 61) (static-set! fault (- (call-leaf host8 (+ ptx (- n 1))) 48))))
  (static-set! image ptx)
  (call-leaf set_host64 out 0xb4000000000a0000)
  (return (call-leaf done 0)))

;; Whether the host bytes at a start with s, and whether the C string at a is s followed by an element type, which is stored.
(def- starts ((a i64) (s (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len s)) (if (!= (call-leaf host8 (+ a i)) (at s i)) (return 0)) (set! i (+ i 1)))
    (return 1)))
(def- named ((a i64) (s (slice u8)) (k i64)) -> i64
  (if (= (call-leaf starts a s) 0) (return 0))
  (let ((e i64 (+ a (len s)))
        (c i64 (call-leaf host8 (+ a (len s)))))
    (if (and (!= c 98) (!= c 102)) (return 0))
    (static-set! family k)
    (static-set! dtype
      (cond
        ((= c 98) 1)
        ((= (call-leaf host8 (+ e 1)) 51) 0)
        (t 2)))
    (return 1)))
;; Whether the C string at s, a kernel name without "mmoe_", belongs to one of the families.
(def- known ((s i64)) -> i64
  (return (if (or (= (call-leaf named s N0 0) 1) (= (call-leaf named s N1 1) 1) (= (call-leaf named s N2 2) 1)
                  (= (call-leaf named s N3 3) 1) (= (call-leaf named s N4 4) 1) (= (call-leaf named s N5 5) 1)
                  (= (call-leaf named s N6 6) 1)) 1 0)))
;; Address of the parameter list of kernel name in the image, or 0. The image names it after ".entry ".
(def- entry ((name i64)) -> i64
  (let ((p i64 (static-get image)) (i i64 0))
    (while (!= (call-leaf host8 p) 0)
      (if (= (call-leaf starts p (bytes ".entry ")) 1)
        (progn
          (set! i 0)
          (while (and (!= (call-leaf host8 (+ name i)) 0) (= (call-leaf host8 (+ p (+ 7 i))) (call-leaf host8 (+ name i))))
            (set! i (+ i 1)))
          (if (and (= (call-leaf host8 (+ name i)) 0) (= (call-leaf host8 (+ p (+ 7 i))) 40)) (return (+ p (+ 7 i))))))
      (set! p (+ p 1)))
    (return 0)))
(def cu_function ((out i64) (m i64) (name i64)) -> i64
  (attrs (link-name "cuModuleGetFunction")) (call-leaf text (bytes "function")) (call-leaf hex m)
  (let ((p i64 0) (n i64 0))
    (if (or (!= m 0xb4000000000a0000) (= (static-get image) 0)) (return (call-leaf done 400)))
    (set! p (call-leaf entry name))
    (if (or (= p 0) (= (call-leaf starts name (bytes "mmoe_")) 0) (= (call-leaf known (+ name 5)) 0)) (return (call-leaf done 500)))
    (while (!= (call-leaf host8 p) 41)
      (if (= (call-leaf starts p (bytes ".param .u")) 1)
        (progn (if (>= n 32) (return (call-leaf done 1)))
               (put-u64! sizes (* n 8) (if (= (call-leaf host8 (+ p 9)) 54) 8 4))
               (set! n (+ n 1))))
      (set! p (+ p 1)))
    (static-set! nparams n)
    (call-leaf hex (static-get family)) (call-leaf hex (static-get dtype)) (call-leaf hex n)
    (call-leaf set_host64 out 0xb4000000000b0000)
    (return (call-leaf done 0))))

;; ---- Launches ----

(def- value ((i i64)) -> i64 (if (or (< i 0) (>= i 32)) (return 0)) (return (load-u64 values (* i 8))))
;; Bytes of an element of slice s, and its element i as a float and back.
(def- slice_type ((s i64)) -> i64 (return (if (= s (call-leaf fact 3)) 0 (static-get dtype))))
(def- width ((s i64)) -> i64 (return (if (= (call-leaf slice_type s) 0) 4 2)))
(def- place ((s i64) (i i64)) -> i64
  (return (- (+ (call-leaf value (* s 2)) (* i (call-leaf width s))) 0xb400000000010000)))
(def- load ((s i64) (i i64)) -> f32
  (let ((ty i64 (call-leaf slice_type s)) (x i64 (call-leaf place s i)))
    (if (= ty 0) (return (bits->f32 (load-u32 mem x))))
    (if (= ty 1) (return (bf16-bits->f32 (load-u16 mem x))))
    (return (f16-bits->f32 (load-u16 mem x)))))
(def- store ((s i64) (i i64) (v f32)) -> i64
  (let ((ty i64 (call-leaf slice_type s)) (x i64 (call-leaf place s i)))
    (if (= ty 0) (put-u32! mem x (f32->bits v)) (put-u16! mem x (if (= ty 1) (f32->bf16-bits v) (f32->f16-bits v))))
    (return 0)))

;; Whether the block size, a slice or an overlap makes the kernel trap.
(def- traps ((bx i64)) -> i64
  (let ((n i64 (call-leaf fact 1)) (i i64 0) (j i64 0))
    (if (!= bx (call-leaf fact 0)) (return 1))
    (while (< i n)
      (let ((p i64 (call-leaf value (* i 2))) (count i64 (call-leaf value (+ (* i 2) 1))) (w i64 (call-leaf width i)))
        (if (or (= p 0) (!= (bit-and p (- w 1)) 0) (u> count 0xffffffff)) (return 1))
        (set! j (call-leaf fact 2))
        (while (< j n)
          (let ((q i64 (call-leaf value (* j 2)))
                (end i64 (+ (call-leaf value (* j 2)) (* (call-leaf value (+ (* j 2) 1)) (call-leaf width j)))))
            (if (and (!= i j) (u< p end) (u< q (+ p (* count w))) (not (and (= (static-get family) 5) (= i 0) (= p q))))
                (return 1)))
          (set! j (+ j 1))))
      (set! i (+ i 1)))
    (return 0)))
;; Whether every slice lies in one block.
(def- mapped () -> i64
  (let ((i i64 0))
    (while (< i (call-leaf fact 1))
      (if (< (call-leaf offset (call-leaf value (* i 2)) (* (call-leaf value (+ (* i 2) 1)) (call-leaf width i))) 0) (return 0))
      (set! i (+ i 1)))
    (return 1)))

;; Tower: pre = y * w0 in the element type, then the sum of relu(pre) * w1.
(def- tower () -> i64
  (let* ((d i64 (* 2 (call-leaf fact 1)))
         (nt i64 (call-leaf value d))
         (nb i64 (call-leaf value (+ d 1)))
         (nd i64 (call-leaf value (+ d 2)))
         (nw i64 (call-leaf value (+ d 3))) (u i64 0) (b i64 0) (w i64 0) (i i64 0) (scratch i64 (- (call-leaf fact 1) 1)))
    (while (< u nt)
      (set! b 0)
      (while (< b nb)
        (let ((sum f32 0.0))
          (set! w 0)
          (while (< w nw)
            (let ((pre f32 0.0))
              (set! i 0)
              (while (< i nd)
                (set! pre (f32+ pre (f32* (call-leaf load 0 (+ (* (+ (* u nb) b) nd) i))
                                          (call-leaf load 1 (+ (* (+ (* u nw) w) nd) i)))))
                (set! i (+ i 1)))
              (set! pre (if (= (static-get dtype) 1) (bf16-bits->f32 (f32->bf16-bits pre)) (f16-bits->f32 (f32->f16-bits pre))))
              (if (= (static-get family) 4) (call-leaf store scratch (+ (* (+ (* u nb) b) nw) w) pre))
              (if (= (f32-lt 0.0 pre) 1) (set! sum (f32+ sum (f32* pre (call-leaf load 2 (+ (* u nw) w)))))))
            (set! w (+ w 1)))
          (call-leaf store 3 (+ (* u nb) b) sum))
        (set! b (+ b 1)))
      (set! u (+ u 1)))
    (return 0)))
;; Element i of every output is element i, modulo the length, of input i modulo the number of inputs.
(def- mix () -> i64
  (let ((s i64 (call-leaf fact 2)) (i i64 0))
    (while (< s (call-leaf fact 1))
      (set! i 0)
      (while (< i (call-leaf value (+ (* s 2) 1)))
        (let ((k i64 (urem i (call-leaf fact 2))))
          (call-leaf store s i (call-leaf load k (urem i (call-leaf value (+ (* k 2) 1))))))
        (set! i (+ i 1)))
      (set! s (+ s 1)))
    (return 0)))
;; Spoils the last element of the outputs for faults 2 to 5.
(def- spoil () -> i64
  (let* ((kind i64 (static-get fault)) (s i64 (if (= kind 4) (- (call-leaf fact 1) 1) (call-leaf fact 2))))
    (while (< s (call-leaf fact 1))
      (call-leaf store s (- (call-leaf value (+ (* s 2) 1)) 1) (if (or (= kind 2) (= kind 5)) 32.0 (bits->f32 0x7fc00000)))
      (set! s (+ s 1)))
    (return 0)))

(def cu_launch ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (shared i64) (stream i64) (ps i64) (extra i64))
    -> i64
  (attrs (link-name "cuLaunchKernel"))
  (call-leaf text (bytes "launch")) (call-leaf hex f)
  (call-leaf hex (call-leaf low32 gx)) (call-leaf hex (call-leaf low32 gy)) (call-leaf hex (call-leaf low32 gz))
  (call-leaf hex (call-leaf low32 bx)) (call-leaf hex (call-leaf low32 by)) (call-leaf hex (call-leaf low32 bz))
  (call-leaf hex (call-leaf low32 shared)) (call-leaf hex stream) (call-leaf hex extra)
  (if (= (static-get context) 0) (return (call-leaf done 201)))
  (if (or (!= f 0xb4000000000b0000) (< (static-get family) 0) (= ps 0) (!= stream 0) (!= extra 0)) (return (call-leaf done 400)))
  (let ((i i64 0) (p i64 0))
    (while (< i (static-get nparams))
      (set! p (call-leaf host64 (+ ps (* i 8))))
      (if (or (= p 0) (>= i 32)) (return (call-leaf done 1)))
      (put-u64! values (* i 8) (if (= (load-u64 sizes (* i 8)) 8) (call-leaf host64 p) (call-leaf host32 p)))
      (call-leaf hex (call-leaf value i))
      (set! i (+ i 1))))
  (static-set! launches (+ (static-get launches) 1))
  (if (= (call-leaf traps (call-leaf low32 bx)) 1)
    (progn (if (= (static-get fault) 1) (return (call-leaf done 0)))
           (let ((rc i64 (call-leaf done 0))) (static-set! poisoned 1) (return rc))))
  (if (= (call-leaf mapped) 0) (return (call-leaf done 1)))
  (if (or (= (static-get family) 3) (= (static-get family) 4)) (call-leaf tower) (call-leaf mix))
  (if (and (> (static-get fault) 1) (> (static-get launches) (if (= (static-get fault) 5) 2 1))) (call-leaf spoil))
  (return (call-leaf done 0)))
(def cu_sync () -> i64
  (attrs (link-name "cuCtxSynchronize")) (call-leaf text (bytes "sync"))
  (return (call-leaf done (if (= (static-get context) 0) 201 0))))
