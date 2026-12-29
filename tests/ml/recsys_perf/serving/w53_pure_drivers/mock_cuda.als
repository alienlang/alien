;;; Strict stand-in for libcuda.so.1 and libcublasLt.so.12 that runs the serving MLP kernels on the host, so that
;;; quant_mlp_driver.aln is checked without a GPU. It is not a CUDA emulator: it knows only the entry points and the 17
;;; parameters that this driver uses, and refuses everything else.
;;;
;;; Handles and device addresses are above 0xb400000000000000 and never host pointers, so passing a cell's address in place
;;; of its value, or dropping the top byte, is refused. A launch that breaks a guard of the kernels poisons the context with
;;; status 719. A destroyed handle or freed address is refused in the rest of its context, even when its place is taken again.
;;; cuCtxDestroy ends all that was made in the context and writes the number of calls and a hash of all their arguments and
;;; uploaded bytes to stderr. Refused calls count, too, and those without a context count towards the next one. Only addresses
;;; of host memory stay out of the hash, because they differ from run to run. Then every static is as at the start of the
;;; program again, so the same calls in the next context get the same handles and addresses and leave the same line.
;;; QMLP_MOCK_FAULT=N makes the device wrong in one way (see spoil and cuLaunchKernel), which the driver must notice.

(extern-leaf c_malloc "malloc" ((n i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_getenv "getenv" ((name (slice u8))) -> i64)
(extern-leaf c_atoi "atoi" ((s i64)) -> i64)
(extern-leaf c_write "write" ((fd i64) (text (slice u8) :borrowed)) -> i64)
(extern-leaf c_strstr "strstr" ((s i64) (pattern (slice u8))) -> i64)
(extern-leaf c_exp "exp" ((x f64)) -> f64)

(const-cstr fault-name "QMLP_MOCK_FAULT")
(const-cstr entry ".entry ")
(const-cstr param ".param .u")
(const-cstr calls-text "MOCK_CUDA calls=")
(const-cstr trace-text " trace=")
(static-i64 fault 0)
(static-i64 calls 0)
(static-i64 hash 0)
(static-i64 poison 0)
;; Place of the last event.
(static-i64 events 0)
;; Host block, size, device address (0 for a free row) and number of past addresses of each device block, 32 bytes a row.
(static-buf blocks 2048 :align 8)
;; The live handle in each of the 8 places of each kind, or 0, and how many handles each place has had.
(static-buf live 512 :align 8)
(static-buf used 64 :align 8)
;; Rows and columns of each cuBLASLt layout.
(static-buf layouts 64 :align 8)
;; Name of the kernel in each module, 64 bytes a row.
(static-buf names 512 :align 8)

;; The line that cuCtxDestroy writes.
(static-buf line 80 :align 8)

;; ---- C integers ----

;; A 32-bit parameter or result of C leaves the upper half of its register open.
(def- u32 ((v i64)) -> i64 (return (bit-and v 0xffffffff)))
(def- s32 ((v i64)) -> i64 (return (sar (shl v 32) 32)))

;; ---- Memory by address ----

(def- as_u64p ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as_u32p ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- as_u16p ((a i64)) -> (values (ptr u16 mut) i64) (return (values a 0)))
(def- as_u8p ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- as_f32p ((a i64)) -> (values (ptr f32 mut) i64) (return (values a 0)))
(def- ld64 ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (return (ptr-load-u64 p z))))
(def- st64 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (ptr-put-u64! p z v) (return 0)))
(def- ld32 ((a i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (return (ptr-load-u32 p z))))
(def- ld16 ((a i64)) -> i64
  (let-mv ((p (ptr u16 mut)) (z i64)) (call-leaf as_u16p a) (return (ptr-load-u16 p z))))
(def- st16 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u16 mut)) (z i64)) (call-leaf as_u16p a) (ptr-put-u16! p z v) (return 0)))
(def- ld8 ((a i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8p a) (return (ptr-load-u8 p z))))
(def- st8 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8p a) (ptr-put-u8! p z v) (return 0)))
(def- ldf ((a i64)) -> f32
  (let-mv ((p (ptr f32 mut)) (z i64)) (call-leaf as_f32p a) (return (ptr-load-f32 p z))))
(def- stf ((a i64) (v f32)) -> i64
  (let-mv ((p (ptr f32 mut)) (z i64)) (call-leaf as_f32p a) (ptr-put-f32! p z v) (return 0)))

;; Copies n bytes and hashes them.
(def- copy ((d i64) (s i64) (n i64)) -> i64
  (let ((i i64 0) (h i64 0) (w i64 0))
    (while (<= (+ i 8) n)
      (set! w (call-leaf ld64 (+ s i)))
      (call-leaf st64 (+ d i) w)
      (set! h (* (bit-xor h w) 0x100000001b3))
      (set! i (+ i 8)))
    (while (< i n)
      (set! w (call-leaf ld8 (+ s i)))
      (call-leaf st8 (+ d i) w)
      (set! h (* (bit-xor h w) 0x100000001b3))
      (set! i (+ i 1)))
    (return h)))

;; ---- The summary line ----

;; Each of these writes to line from byte i on and returns the end: a C string, and the lowest n digits of v in a base up to 16.
(def- put_text ((i i64) (text (slice u8))) -> i64
  (let ((k i64 0))
    (while (!= (at text k) 0) (put! line (+ i k) (at text k)) (set! k (+ k 1)))
    (return (+ i k))))
(def- put_digits ((i i64) (n i64) (v i64) (base i64)) -> i64
  (let ((k i64 (- n 1)) (d i64 0))
    (while (>= k 0)
      (set! d (urem v base))
      (put! line (+ i k) (+ d (if (< d 10) 48 87)))
      (set! v (udiv v base))
      (set! k (- k 1)))
    (return (+ i n))))
(def- digits ((v i64)) -> i64
  (let ((n i64 1)) (while (u> v 9) (set! v (udiv v 10)) (set! n (+ n 1))) (return n)))
;; Writes the number of calls and the hash to stderr.
(def- summary () -> i64
  (let ((n i64 (static-get calls)) (i i64 0))
    (set! i (call-leaf put_text 0 calls-text))
    (set! i (call-leaf put_digits i (call-leaf digits n) n 10))
    (set! i (call-leaf put_text i trace-text))
    (set! i (call-leaf put_digits i 16 (static-get hash) 16))
    (put! line i 10)
    (let ((text (slice u8) (slice-sub line 0 (+ i 1)))) (return (call-leaf c_write 2 text)))))

;; ---- Calls and handles ----

;; Puts every static of this file back to its bytes at the start of the program, those of the summary too.
(def- reset_ctx_state () -> i64
  (let ((i i64 0))
    (while (< i 2048) (put-u64! blocks i 0) (set! i (+ i 8)))
    (set! i 0)
    (while (< i 512) (put-u64! live i 0) (put-u64! names i 0) (set! i (+ i 8)))
    (set! i 0)
    (while (< i 64) (put-u64! used i 0) (put-u64! layouts i 0) (set! i (+ i 8)))
    (set! i 0)
    (while (< i 80) (put-u64! line i 0) (set! i (+ i 8)))
    (static-set! fault 0)
    (static-set! calls 0)
    (static-set! hash 0)
    (static-set! poison 0)
    (static-set! events 0)
    (return 0)))

;; A handle or device address without the count of past ones in its bits 40 to 47, so that the hash doesn't depend on it.
(def- plain ((h i64)) -> i64 (return (if (= (shr h 56) 0xb4) (bit-and h 0xffff00ffffffffff) h)))
;; Adds v to the hash, and counts call id with its arguments a and b.
(def- mix ((v i64)) -> i64 (static-set! hash (* (bit-xor (static-get hash) v) 0x100000001b3)) (return 0))
(def- called ((id i64) (a i64) (b i64)) -> i64
  (static-set! calls (+ (static-get calls) 1))
  (call-leaf mix id)
  (call-leaf mix (call-leaf plain a))
  (return (call-leaf mix (call-leaf plain b))))

;; Kinds of handles: 1 context, 2 module, 3 function, 4 event, 5 cuBLASLt session, 6 descriptor and 7 layout.
;; First free place of a kind from i on, or -1. A place is given up after 255 handles rather than repeat one.
(def- place ((kind i64) (i i64)) -> i64
  (let ((n i64 0) (row i64 (shl kind 3)))
    (while (< n 8)
      (if (and (= (load-u64 live (shl (+ row i) 3)) 0) (< (at used (+ row i)) 255)) (return i))
      (set! i (bit-and (+ i 1) 7))
      (set! n (+ n 1)))
    (return -1)))
;; Stores a new handle for place i of a kind at out.
(def- open ((kind i64) (i i64) (out i64)) -> i64
  (let* ((cell i64 (+ (shl kind 3) i)) (past i64 (at used cell))
         (h i64 (+ 0xb400000000000000 (+ (shl kind 48) (+ (shl past 40) (shl (+ i 1) 12))))))
    (put! used cell (+ past 1))
    (put-u64! live (shl cell 3) h)
    (return (call-leaf st64 out h))))
;; Place of a live handle of that kind, or -1.
(def- number ((kind i64) (h i64)) -> i64
  (let ((i i64 (- (bit-and (shr h 12) 15) 1)))
    (if (or (< i 0) (> i 7)) (return -1))
    (return (if (= (load-u64 live (shl (+ (shl kind 3) i) 3)) h) i -1))))
;; 0 for a live handle of that kind, or the status that CUDA or cuBLASLt has for a bad one.
(def- known ((kind i64) (h i64)) -> i64
  (cond ((>= (call-leaf number kind h) 0) (return 0)) ((= kind 1) (return 201)) ((< kind 5) (return 400)) (else (return 7))))
;; Ends a live handle of that kind. Returns the same as known.
(def- close ((kind i64) (h i64)) -> i64
  (let ((i i64 (call-leaf number kind h)))
    (if (< i 0) (return (call-leaf known kind h)))
    (put-u64! live (shl (+ (shl kind 3) i) 3) 0)
    (return 0)))
;; 0 while there is a context, or else status 201. Only calls that take nothing made in a context need to ask.
(def- current () -> i64 (return (if (= (load-u64 live 64) 0) 201 0)))

;; Host address of n device bytes at a, which must lie in one live block, or 0.
(def- host ((a i64) (n i64)) -> i64
  (let* ((i i64 (- (bit-and (shr a 33) 127) 1)) (off i64 (bit-and a 0x1ffffffff)) (row i64 (shl i 5)))
    (if (or (< i 0) (> i 63)) (return 0))
    (if (!= (load-u64 blocks (+ row 16)) (- a off)) (return 0))
    (let ((size i64 (load-u64 blocks (+ row 8))))
      (return (if (or (u> n size) (> (+ off n) size)) 0 (+ (load-u64 blocks row) off))))))

(def cu_init ((flags i64)) -> i64 (attrs (link-name "cuInit"))
  (return (call-leaf called 1 (call-leaf u32 flags) 0)))
(def cu_device_get ((out i64) (ordinal i64)) -> i64 (attrs (link-name "cuDeviceGet"))
  (call-leaf called 2 (call-leaf s32 ordinal) 0)
  (if (!= (call-leaf s32 ordinal) 0) (return 101))
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p out) (ptr-put-u32! p z 0) (return 0)))
(def cu_ctx_create ((out i64) (flags i64) (dev i64)) -> i64 (attrs (link-name "cuCtxCreate_v2"))
  (call-leaf called 3 (call-leaf u32 flags) (call-leaf u32 dev))
  (if (!= (call-leaf place 1 0) 0) (return 2))
  (let ((v i64 (call-leaf c_getenv fault-name))) (static-set! fault (if (= v 0) 0 (call-leaf s32 (call-leaf c_atoi v)))))
  (return (call-leaf open 1 0 out)))
;; Host blocks of device blocks that are still allocated stay behind, for Memcheck to report as the driver's leaks.
(def cu_ctx_destroy ((ctx i64)) -> i64 (attrs (link-name "cuCtxDestroy_v2"))
  (call-leaf called 4 ctx 0)
  (if (!= (call-leaf known 1 ctx) 0) (return 201))
  (call-leaf summary)
  (return (call-leaf reset_ctx_state)))
(def cu_ctx_sync () -> i64 (attrs (link-name "cuCtxSynchronize"))
  (call-leaf called 5 0 0)
  (return (if (= (call-leaf current) 0) (static-get poison) 201)))

;; ---- Modules ----

;; Whether the C string at p starts with the kernel name in row m.
(def- named ((p i64) (m i64)) -> i64
  (let ((i i64 0) (c i64 1))
    (while (!= c 0)
      (set! c (at names (+ (shl m 6) i)))
      (if (!= c (call-leaf ld8 (+ p i))) (return 0))
      (set! i (+ i 1)))
    (return 1)))

;; Byte 12 at p, which is 8 or 4 in the kernel names for the bits of a weight, or 0 where the text ends before it.
(def- bits_of ((p i64)) -> i64
  (let ((i i64 0))
    (if (= p 0) (return 0))
    (while (and (< i 12) (!= (call-leaf ld8 (+ p i)) 0)) (set! i (+ i 1)))
    (return (call-leaf ld8 (+ p i)))))
;; Keeps the name of the ".entry" of the PTX at image, which must declare the 17 parameters of this kernel family.
(def cu_module_load ((out i64) (image i64) (n i64) (opts i64) (vals i64)) -> i64 (attrs (link-name "cuModuleLoadDataEx"))
  (let ((m i64 (call-leaf place 2 0)) (p i64 (call-leaf c_strstr image entry)) (i i64 0) (params i64 0))
    (if (!= p 0) (set! p (+ p 7)))
    (call-leaf called 6 (call-leaf u32 n) (call-leaf bits_of p))
    (if (!= (call-leaf current) 0) (return 201))
    (if (< m 0) (return 2))
    (if (= p 0) (return 218))
    (while (and (< i 63) (!= (call-leaf ld8 (+ p i)) 40) (!= (call-leaf ld8 (+ p i)) 0))
      (put! names (+ (shl m 6) i) (call-leaf ld8 (+ p i)))
      (set! i (+ i 1)))
    (put! names (+ (shl m 6) i) 0)
    (set! p (call-leaf c_strstr p param))
    (while (!= p 0)
      (set! params (+ params 1))
      (set! p (call-leaf c_strstr (+ p 1) param)))
    (if (!= params 17) (return 218))
    (return (call-leaf open 2 m out))))
;; A function has the place and the count of its module, and ends with it.
(def cu_module_function ((out i64) (module i64) (name i64)) -> i64 (attrs (link-name "cuModuleGetFunction"))
  (let ((m i64 (call-leaf number 2 module)))
    (call-leaf called 7 module 0)
    (if (< m 0) (return 400))
    (if (= (call-leaf named name m) 0) (return 500))
    (put-u64! live (shl (+ 24 m) 3) (+ module 0x1000000000000))
    (return (call-leaf st64 out (+ module 0x1000000000000)))))
(def cu_module_unload ((module i64)) -> i64 (attrs (link-name "cuModuleUnload"))
  (call-leaf called 8 module 0)
  (call-leaf close 3 (+ module 0x1000000000000))
  (return (call-leaf close 2 module)))

;; ---- Memory and events ----

(def cu_mem_alloc ((out i64) (n i64)) -> i64 (attrs (link-name "cuMemAlloc_v2"))
  (let ((i i64 0) (row i64 0) (p i64 0) (a i64 0))
    (while (and (< i 64) (or (!= (load-u64 blocks (+ row 16)) 0) (= (load-u64 blocks (+ row 24)) 255)))
      (set! i (+ i 1))
      (set! row (shl i 5)))
    (call-leaf called 9 n i)
    (if (!= (call-leaf current) 0) (return 201))
    (if (or (= i 64) (u> (- n 1) 0x1ffffffff)) (return 2))
    (set! p (call-leaf c_malloc n))
    (if (= p 0) (return 2))
    (set! a (+ 0xb400000000000000 (+ (shl (load-u64 blocks (+ row 24)) 40) (shl (+ i 1) 33))))
    (put-u64! blocks row p)
    (put-u64! blocks (+ row 8) n)
    (put-u64! blocks (+ row 16) a)
    (put-u64! blocks (+ row 24) (+ (load-u64 blocks (+ row 24)) 1))
    (return (call-leaf st64 out a))))
(def cu_mem_free ((a i64)) -> i64 (attrs (link-name "cuMemFree_v2"))
  (let ((p i64 (call-leaf host a 1)))
    (call-leaf called 10 a 0)
    (if (or (= p 0) (!= (bit-and a 0x1ffffffff) 0)) (return 1))
    (call-leaf c_free p)
    (put-u64! blocks (+ (shl (- (bit-and (shr a 33) 127) 1) 5) 16) 0)
    (return 0)))
(def cu_upload ((dst i64) (src i64) (n i64)) -> i64 (attrs (link-name "cuMemcpyHtoD_v2"))
  (let ((p i64 (call-leaf host dst n)))
    (call-leaf called 11 dst n)
    (return (if (= p 0) 1 (call-leaf mix (call-leaf copy p src n))))))
(def cu_download ((dst i64) (src i64) (n i64)) -> i64 (attrs (link-name "cuMemcpyDtoH_v2"))
  (let ((p i64 (call-leaf host src n)))
    (call-leaf called 12 src n)
    (if (= p 0) (return 1))
    (call-leaf copy dst p n)
    (return 0)))

(def cu_event_create ((out i64) (flags i64)) -> i64 (attrs (link-name "cuEventCreate"))
  (let ((i i64 (call-leaf place 4 (bit-and (+ (static-get events) 1) 7))))
    (call-leaf called 13 (call-leaf u32 flags) 0)
    (if (!= (call-leaf current) 0) (return 201))
    (if (< i 0) (return 2))
    (static-set! events i)
    (return (call-leaf open 4 i out))))
(def cu_event_destroy ((e i64)) -> i64 (attrs (link-name "cuEventDestroy_v2"))
  (call-leaf called 14 e 0) (return (call-leaf close 4 e)))
(def cu_event_record ((e i64) (stream i64)) -> i64 (attrs (link-name "cuEventRecord"))
  (call-leaf called 15 e stream) (return (call-leaf known 4 e)))
(def cu_event_sync ((e i64)) -> i64 (attrs (link-name "cuEventSynchronize"))
  (call-leaf called 16 e 0) (return (call-leaf known 4 e)))
(def cu_event_elapsed ((ms i64) (e0 i64) (e1 i64)) -> i64 (attrs (link-name "cuEventElapsedTime"))
  (call-leaf called 17 e0 e1)
  (if (!= (bit-or (call-leaf known 4 e0) (call-leaf known 4 e1)) 0) (return 400))
  (return (call-leaf stf ms 1.5)))

;; ---- The kernels ----

;; Element i of type dt (0 f32, 1 bf16, 2 f16) at p.
(def- load ((dt i64) (p i64) (i i64)) -> f64
  (cond ((= dt 0) (return (f32->f64 (call-leaf ldf (+ p (shl i 2))))))
        ((= dt 1) (return (f32->f64 (bf16-bits->f32 (call-leaf ld16 (+ p (shl i 1)))))))
        (else (return (f32->f64 (f16-bits->f32 (call-leaf ld16 (+ p (shl i 1)))))))))
(def- store ((dt i64) (p i64) (i i64) (v f64)) -> i64
  (cond ((= dt 0) (return (call-leaf stf (+ p (shl i 2)) (f64->f32 v))))
        ((= dt 1) (return (call-leaf st16 (+ p (shl i 1)) (f32->bf16-bits (f64->f32 v)))))
        (else (return (call-leaf st16 (+ p (shl i 1)) (f32->f16-bits (f64->f32 v)))))))

;; Word i of the launch: an address or length below 12, a 32-bit scalar from there on, read through its own cell.
(def- arg ((params i64) (i i64)) -> i64
  (let ((cell i64 (call-leaf ld64 (+ params (shl i 3)))))
    (return (if (< i 12) (call-leaf ld64 cell) (call-leaf ld32 cell)))))

;; Host address of buffer i, which must have at least n elements of size bytes and be aligned to that. -1 for a launch that
;; the kernel's own guards refuse, and 0 for a bad address behind a valid launch.
(def- buffer ((params i64) (i i64) (n i64) (size i64) (align i64)) -> i64
  (let ((a i64 (call-leaf arg params (* i 2))))
    (if (or (= a 0) (u< (call-leaf arg params (+ (* i 2) 1)) n) (!= (bit-and a (- align 1)) 0)) (return -1))
    (return (call-leaf host a (* n size)))))

;; Output element (i, j) before the activation.
(def- element ((params i64) (x i64) (w i64) (qp i64) (dt i64) (q4 i64) (i i64) (j i64)) -> f64
  (let* ((n i64 (call-leaf arg params 14)) (row i64 (+ x (shl (* i n) (if (= dt 0) 2 1)))) (k i64 0) (q i64 0) (acc f64 0.0)
         (col i64 (+ w (* j (if (= q4 1) (shr (+ n 1) 1) n))))
         (scale f64 (f32->f64 (call-leaf ldf (+ qp (shl j 3)))))
         (offset f64 (f32->f64 (call-leaf ldf (+ qp (+ (shl j 3) 4))))))
    (while (< k n)
      (set! q (call-leaf ld8 (+ col (if (= q4 1) (shr k 1) k))))
      (if (= q4 1) (set! q (bit-and (shr q (shl (bit-and k 1) 2)) 15)))
      (set! acc (f64+ acc (f64* (call-leaf load dt row k) (f64+ (f64* (i64->f64 q) scale) offset))))
      (set! k (+ k 1)))
    (return acc)))
(def- activate ((act i64) (y f64)) -> f64
  (cond ((and (= act 1) (= (f64-lt y 0.0) 1)) (return 0.0))
        ((= act 2) (return (f64/ y (f64+ 1.0 (call-leaf c_exp (f64- 0.0 y))))))
        (else (return y))))

;; Applies fault 1 to 4 to an output of n elements at out: a NaN, a wrong value, or a write before or behind it.
(def- spoil ((dt i64) (out i64) (n i64) (size i64)) -> i64
  (let ((f i64 (static-get fault)) (last i64 (- n 1)))
    (cond ((= f 1) (call-leaf store dt out last (f64/ 0.0 0.0)))
          ((= f 2) (call-leaf store dt out last (f64+ (call-leaf load dt out last) 1.0)))
          ((= f 3) (call-leaf st8 (- out 1) 0))
          ((= f 4) (call-leaf st8 (+ out (* n size)) 0)))
    (return 0)))

;; Runs kernel m on host memory. 719 stands for the kernel's trap. Products from K = 1024 on, which only the benchmark uses,
;; get every check but no arithmetic.
(def- run ((m i64) (params i64) (blocked i64) (gx i64) (gy i64)) -> i64
  (let* ((name i64 (shl (bit-and m 7) 6)) (q4 i64 (if (= (at names (+ name 12)) 52) 1 0))
         (tc i64 (if (= (at names (+ name 14)) 116) 1 0)) (type i64 (+ name (if (= tc 1) 17 19)))
         (dt i64 (cond ((= (at names type) 98) 1) ((= (at names (+ type 1)) 51) 0) (else 2))) (eb i64 (if (= dt 0) 4 2))
         (rows i64 (call-leaf arg params 12)) (cols i64 (call-leaf arg params 13)) (k i64 (call-leaf arg params 14))
         (act i64 (call-leaf arg params 15)) (flags i64 (call-leaf arg params 16)) (i i64 0) (j i64 0) (y f64 0.0))
    (if (or (u> (- rows 1) 65534) (u> (- cols 1) 65535) (u> (- k 1) 65535) (> act 2) (> flags 3) (= blocked 0)) (return 719))
    (if (or (!= gx (shr (+ cols (if (= tc 1) 31 7)) (if (= tc 1) 5 3))) (!= gy (if (= tc 1) (shr (+ rows 63) 6) rows)))
      (return 719))
    (let* ((x i64 (call-leaf buffer params 0 (* rows k) eb eb))
           (w i64 (call-leaf buffer params 1 (* cols (if (= q4 1) (shr (+ k 1) 1) k)) 1 1))
           (qp i64 (call-leaf buffer params 2 (* cols 2) 4 8))
           (b i64 (if (= (bit-and flags 1) 0) 1 (call-leaf buffer params 3 cols eb eb)))
           (r i64 (if (= (bit-and flags 2) 0) 1 (call-leaf buffer params 4 (* rows cols) eb eb)))
           (out i64 (call-leaf buffer params 5 (* rows cols) eb eb)))
      (if (or (= x -1) (= w -1) (= qp -1) (= b -1) (= r -1) (= out -1)) (return 719))
      (if (or (= x 0) (= w 0) (= qp 0) (= b 0) (= r 0) (= out 0)) (return 700))
      (if (>= k 1024) (return 0))
      (while (< i rows)
        (set! j 0)
        (while (< j cols)
          (set! y (call-leaf element params x w qp dt q4 i j))
          (if (!= b 1) (set! y (f64+ y (call-leaf load dt b j))))
          (if (!= r 1) (set! y (f64+ y (call-leaf load dt r (+ (* i cols) j)))))
          (call-leaf store dt out (+ (* i cols) j) (call-leaf activate act y))
          (set! j (+ j 1)))
        (set! i (+ i 1)))
      (return (call-leaf spoil dt out (* rows cols) eb)))))

(def cu_launch ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (smem i64) (stream i64) (params i64)
                (extra i64)) -> i64 (attrs (link-name "cuLaunchKernel"))
  (let ((m i64 (call-leaf number 3 f)) (i i64 0) (rc i64 0) (u i64 0xffffffff))
    (call-leaf called 18 f (bit-or (shl (bit-and gx u) 32) (bit-and gy u)))
    (call-leaf mix (bit-or (shl (bit-and gz u) 48) (bit-and bx u)))
    (call-leaf mix (bit-or (shl (bit-and by u) 32) (bit-and bz u)))
    (while (< i 17) (call-leaf mix (call-leaf plain (call-leaf arg params i))) (set! i (+ i 1)))
    (if (or (< m 0) (!= (bit-or (bit-and smem u) (bit-or stream extra)) 0)) (return 400))
    (set! rc
      (call-leaf run m params
        (if (and (= (bit-and bx u) 128) (= (bit-and by u) 1) (= (bit-and bz u) 1) (= (bit-and gz u) 1)) 1 0)
        (bit-and gx u) (bit-and gy u)))
    ;; Fault 5 lets a launch pass that must trap, and 6 traps a valid one. As on a GPU, a trap shows at the next
    ;; synchronization.
    (if (and (= rc 719) (= (static-get fault) 5)) (return 0))
    (if (or (= rc 719) (= (static-get fault) 6)) (progn (static-set! poison 719) (return 0)))
    (return rc)))

;; ---- cuBLASLt ----

(def lt_create ((out i64)) -> i64 (attrs (link-name "cublasLtCreate"))
  (let ((i i64 (call-leaf place 5 0)))
    (call-leaf called 19 0 0)
    (return (if (or (!= (call-leaf current) 0) (< i 0)) 1 (call-leaf open 5 i out)))))
(def lt_destroy ((h i64)) -> i64 (attrs (link-name "cublasLtDestroy"))
  (call-leaf called 20 h 0) (return (call-leaf close 5 h)))
(def lt_desc_create ((out i64) (compute i64) (scale i64)) -> i64 (attrs (link-name "cublasLtMatmulDescCreate"))
  (let ((i i64 (call-leaf place 6 0)))
    (call-leaf called 21 (call-leaf u32 compute) (call-leaf u32 scale))
    (if (!= (call-leaf current) 0) (return 1))
    (return (if (< i 0) 3 (call-leaf open 6 i out)))))
(def lt_desc_destroy ((d i64)) -> i64 (attrs (link-name "cublasLtMatmulDescDestroy"))
  (call-leaf called 22 d 0) (return (call-leaf close 6 d)))
(def lt_desc_set ((d i64) (attribute i64) (p i64) (n i64)) -> i64 (attrs (link-name "cublasLtMatmulDescSetAttribute"))
  (call-leaf called 23 (call-leaf u32 attribute) n)
  (call-leaf mix (call-leaf plain d))
  (if (!= n 4) (return 1))
  (call-leaf mix (call-leaf ld32 p))
  (return (call-leaf known 6 d)))
(def lt_layout_create ((out i64) (dtype i64) (rows i64) (cols i64) (ld i64)) -> i64
  (attrs (link-name "cublasLtMatrixLayoutCreate"))
  (let ((i i64 (call-leaf place 7 0)))
    (call-leaf called 24 (call-leaf u32 dtype) (bit-or (shl rows 32) cols))
    (call-leaf mix ld)
    (if (!= (call-leaf current) 0) (return 1))
    (if (< i 0) (return 3))
    (put-u64! layouts (shl i 3) (bit-or (shl ld 32) cols))
    (return (call-leaf open 7 i out))))
(def lt_layout_destroy ((l i64)) -> i64 (attrs (link-name "cublasLtMatrixLayoutDestroy"))
  (call-leaf called 25 l 0) (return (call-leaf close 7 l)))
;; Whether a is an f16 matrix of layout l in device memory.
(def- matrix ((a i64) (l i64)) -> i64
  (let ((i i64 (call-leaf number 7 l)))
    (if (< i 0) (return 0))
    (let ((shape i64 (load-u64 layouts (shl i 3))))
      (return (if (= (call-leaf host a (* 2 (* (shr shape 32) (bit-and shape 0xffffffff)))) 0) 0 1)))))
(def lt_matmul ((h i64) (d i64) (alpha i64) (a i64) (la i64) (b i64) (lb i64) (beta i64) (c i64) (lc i64) (out i64) (lo i64)
                (algorithm i64) (ws i64) (n i64) (stream i64)) -> i64 (attrs (link-name "cublasLtMatmul"))
  ;; Each argument goes into the hash by itself, before any check: a wrong one also changes the hash of a call that passes.
  (call-leaf called 26 h d)
  (call-leaf mix (call-leaf plain a))
  (call-leaf mix (call-leaf plain la))
  (call-leaf mix (call-leaf plain b))
  (call-leaf mix (call-leaf plain lb))
  (call-leaf mix (call-leaf plain c))
  (call-leaf mix (call-leaf plain lc))
  (call-leaf mix (call-leaf plain out))
  (call-leaf mix (call-leaf plain lo))
  (call-leaf mix (call-leaf plain ws))
  (call-leaf mix n)
  (if (or (= alpha 0) (= beta 0) (!= (bit-or algorithm stream) 0)) (return 1))
  (call-leaf mix (bit-or (shl (call-leaf ld32 alpha) 32) (call-leaf ld32 beta)))
  (if (or (!= (call-leaf known 5 h) 0) (!= (call-leaf known 6 d) 0) (!= c out) (!= lc lo)) (return 1))
  (return (if (and (= (call-leaf matrix a la) 1) (= (call-leaf matrix b lb) 1) (= (call-leaf matrix c lc) 1)
                   (= (call-leaf matrix out lo) 1) (!= (call-leaf host ws n) 0)) 0 1)))
