;;; A stand-in for the CUDA driver library, for moe_align_driver.aln and zero_copy_driver.aln on hosts without a GPU. Every
;;; device address and handle has the top byte 0xb4, as tagged ones on ARM64 do. A call returns an error, and does nothing,
;;; unless it gives back every bit of a live one. Kernels compute on the host what the MoE kernels leave comparable: a
;;; permutation of rows, or integer products of the raw elements.
;;;
;;; To plant a fault, run_driver.aln replaces the 0 of fault below. With tracing 1, each call is a line on standard error.

(extern-leaf c_malloc "malloc" ((n i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_memcpy "memcpy" ((d i64) (s i64) (n i64)) -> i64)
(extern-leaf c_write "write" ((fd i64) (p i64) (n i64)) -> i64)
(extern-leaf c_clock "clock_gettime" ((clock i64) (ts i64)) -> i64)
(extern-leaf c_usleep "usleep" ((us i64)) -> i64)
(extern-leaf t_create "pthread_create" ((th i64) (attr i64) (fn i64) (arg i64)) -> i64)
(extern-leaf t_try_join "pthread_tryjoin_np" ((th i64) (ret i64)) -> i64)

(static-i64 fault 0)
(static-i64 tracing 0)

;; Whether cuInit ran, the current context, the one below it, and the primary context with its users.
(static-i64 ready 0)
(static-i64 current 0)
(static-i64 pushed 0)
(static-i64 primary 0)
(static-i64 users 0)
;; Whether a kernel has trapped, and how many launches and waits there were.
(static-i64 trapped 0)
(static-i64 launches 0)
(static-i64 waits 0)

;; Device memory: address, size and host memory of each block. A freed block has address 0.
(struct-layout Block (base i64) (size i64) (host i64) (pad i64))
(static-buf blocks 2048 :align 8)
(static-i64 next-base 0xb400000000010000)

;; Handle n is the tag, its kind and n: 1 a context, 2 a module, 3 a kernel and 4 a stream. A dead one has kind 0. A module
;; keeps its text in a. A kernel has the bytes of an element in a, its shape in b and its limit of shared bytes in c. A
;; stream has the thread of its host function in a, 1 in b while it is busy, and the time the function started in c.
(struct-layout Handle (kind i64) (a i64) (b i64) (c i64))
(static-buf handles 2048 :align 8)
(static-i64 handle-count 0)

;; ---- Memory by address, and C arguments ----

(def- as_u64p ((p i64)) -> (values (ptr u64 mut) i64) (return (values p 0)))
(def- as_u32p ((p i64)) -> (values (ptr u32 mut) i64) (return (values p 0)))
(def- as_u8p ((p i64)) -> (values (ptr u8 mut) i64) (return (values p 0)))
(def- ld64 ((p i64)) -> i64
  (let-mv ((q (ptr u64 mut)) (z i64)) (call-leaf as_u64p p) (return (ptr-load-u64 q z))))
(def- ld32 ((p i64)) -> i64
  (let-mv ((q (ptr u32 mut)) (z i64)) (call-leaf as_u32p p) (return (ptr-load-u32 q z))))
(def- ld8 ((p i64)) -> i64
  (let-mv ((q (ptr u8 mut)) (z i64)) (call-leaf as_u8p p) (return (ptr-load-u8 q z))))
(def- st8 ((p i64) (v i64)) -> i64
  (let-mv ((q (ptr u8 mut)) (z i64)) (call-leaf as_u8p p) (ptr-put-u8! q z (bit-and v 255)) (return 0)))
;; Stores a result and returns CUDA_SUCCESS.
(def- give64 ((p i64) (v i64)) -> i64
  (let-mv ((q (ptr u64 mut)) (z i64)) (call-leaf as_u64p p) (ptr-put-u64! q z v) (return 0)))
(def- give32 ((p i64) (v i64)) -> i64
  (let-mv ((q (ptr u32 mut)) (z i64)) (call-leaf as_u32p p) (ptr-put-u32! q z v) (return 0)))
;; The low 32 bits of an int argument. Callers leave the others undefined.
(def- low ((v i64)) -> i64 (return (bit-and v 0xffffffff)))
;; Element of w bytes at p, unsigned.
(def- element ((p i64) (w i64)) -> i64
  (return (if (= w 4) (call-leaf ld32 p) (+ (call-leaf ld8 p) (shl (call-leaf ld8 (+ p 1)) 8)))))

;; ---- Trace ----

(static-buf line 512)
(static-i64 line-end 0)
(def- put_byte ((c i64)) -> i64
  (let ((n i64 (static-get line-end)))
    (if (and (>= n 0) (< n 511)) (progn (put! line n c) (static-set! line-end (+ n 1))))
    (return 0)))
(def- put_text ((s (slice u8))) -> i64
  (let ((i i64 0)) (while (< i (len s)) (call-leaf put_byte (at s i)) (set! i (+ i 1))) (return 0)))
;; A space and v in hexadecimal.
(def- put_hex ((v i64)) -> i64
  (let ((k i64 60))
    (call-leaf put_byte 32)
    (while (and (> k 0) (= (shr v k) 0)) (set! k (- k 4)))
    (while (>= k 0)
      (let ((d i64 (bit-and (shr v k) 15))) (call-leaf put_byte (+ d (if (< d 10) 48 87))))
      (set! k (- k 4)))
    (return 0)))
;; Writes the line.
(def- end_line () -> i64
  (let* ((n i64 (static-get line-end)) (p i64 (call-leaf c_malloc 512)) (i i64 0))
    (while (and (< i n) (< i 511)) (call-leaf st8 (+ p i) (at line i)) (set! i (+ i 1)))
    (call-leaf st8 (+ p n) 10)
    (call-leaf c_write 2 p (+ n 1))
    (call-leaf c_free p)
    (static-set! line-end 0)
    (return 0)))
;; One call with its first n arguments.
(def- trace ((name (slice u8)) (n i64) (a i64) (b i64) (c i64)) -> i64
  (if (= (static-get tracing) 0) (return 0))
  (call-leaf put_text name)
  (if (> n 0) (call-leaf put_hex a))
  (if (> n 1) (call-leaf put_hex b))
  (if (> n 2) (call-leaf put_hex c))
  (return (call-leaf end_line)))
;; The same for call number id of the library that uses CUDA.
(def fake_cuda_note ((id i64) (a i64) (b i64)) -> i64 (return (call-leaf trace (bytes "runtime") 3 id a b)))
;; The first 8 of the n bytes at p as a number, or 0 without a trace.
(def fake_cuda_prefix ((p i64) (n i64)) -> i64
  (let ((v i64 0) (i i64 0))
    (if (= (static-get tracing) 0) (return 0))
    (while (and (< i n) (< i 8)) (set! v (bit-or v (shl (call-leaf ld8 (+ p i)) (* i 8)))) (set! i (+ i 1)))
    (return v)))
;; A hash of n bytes at p, or 0 without a trace.
(def fake_cuda_digest ((p i64) (n i64)) -> i64
  (let ((h i64 0xcbf29ce484222325) (i i64 0))
    (if (= (static-get tracing) 0) (return 0))
    (while (< i n)
      (set! h (* (bit-xor h (call-leaf ld8 (+ p i))) 0x100000001b3))
      (set! i (+ i 1)))
    (return h)))

;; ---- Handles ----

;; A new handle, or 0 when there is no room.
(def- new_handle ((kind i64) (a i64) (b i64) (c i64)) -> i64
  (let ((n i64 (static-get handle-count)))
    (if (or (< n 0) (>= n 64)) (return 0))
    (static-set! handle-count (+ n 1))
    (field-put! Handle kind handles (* n 32) kind)
    (field-put! Handle a handles (* n 32) a)
    (field-put! Handle b handles (* n 32) b)
    (field-put! Handle c handles (* n 32) c)
    (return (bit-or 0xb400000000000000 (bit-or (shl kind 48) (shl n 4))))))
;; Where the table has the live handle h of this kind, or -1.
(def- find_handle ((h i64) (kind i64)) -> i64
  (let ((n i64 (bit-and (shr h 4) 63)))
    (if (!= h (bit-or 0xb400000000000000 (bit-or (shl kind 48) (shl n 4)))) (return -1))
    (return (if (= (field-get Handle kind handles (* n 32)) kind) (* n 32) -1))))
;; Ends the module at m in the table with its text, or gives CUDA_ERROR_INVALID_HANDLE.
(def- end_module ((m i64)) -> i64
  (if (or (< m 0) (> m 2016)) (return 400))
  (if (!= (field-get Handle kind handles m) 2) (return 400))
  (call-leaf c_free (field-get Handle a handles m))
  (field-put! Handle kind handles m 0)
  (return 0))

;; ---- Device memory ----

;; A new block of n bytes, or 0.
(def fake_cuda_alloc ((n i64)) -> i64
  (let ((k i64 0) (base i64 (static-get next-base)))
    (while (and (< k 64) (!= (field-get Block base blocks (* k 32)) 0)) (set! k (+ k 1)))
    (if (or (>= k 64) (<= n 0)) (return 0))
    (field-put! Block host blocks (* k 32) (call-leaf c_malloc n))
    (field-put! Block size blocks (* k 32) n)
    (field-put! Block base blocks (* k 32) base)
    (static-set! next-base (+ base (bit-and (+ n 0x1ffff) -0x10000)))
    (return base)))
;; Where the table has the live block that starts at p, or -1.
(def- find_block ((p i64)) -> i64
  (let ((k i64 0))
    (while (< k 64)
      (if (and (!= p 0) (= (field-get Block base blocks (* k 32)) p)) (return (* k 32)))
      (set! k (+ k 1)))
    (return -1)))
;; Frees the block at p. Anything but the start of a live block is an invalid value.
(def fake_cuda_free ((p i64)) -> i64
  (let ((k i64 (call-leaf find_block p)))
    (if (or (< k 0) (> k 2016)) (return 1))
    (call-leaf c_free (field-get Block host blocks k))
    (field-put! Block base blocks k 0)
    (return 0)))
;; Host memory of the n bytes at device address p, or 0 when they don't lie in one live block.
(def fake_cuda_at ((p i64) (n i64)) -> i64
  (let ((k i64 0))
    (while (< k 64)
      (let ((off i64 (- p (field-get Block base blocks (* k 32)))) (size i64 (field-get Block size blocks (* k 32))))
        (if (and (!= (field-get Block base blocks (* k 32)) 0) (>= n 0) (u<= off size) (<= n (- size off)))
          (return (+ (field-get Block host blocks (* k 32)) off))))
      (set! k (+ k 1)))
    (return 0)))

;; Status of a call that needs a context: none is current, or a kernel has trapped.
(def- usable () -> i64
  (return (cond ((= (static-get current) 0) 201) ((= (static-get trapped) 1) 719) (else 0))))

(def fake_alloc ((out i64) (n i64)) -> i64
  (attrs (link-name "cuMemAlloc_v2"))
  (let ((rc i64 (call-leaf usable)) (p i64 0))
    (if (!= rc 0) (return rc))
    (set! p (call-leaf fake_cuda_alloc n))
    (call-leaf trace (bytes "cuMemAlloc") 2 n p 0)
    (return (if (= p 0) 2 (call-leaf give64 out p)))))
(def fake_free ((p i64)) -> i64
  (attrs (link-name "cuMemFree_v2"))
  (let ((rc i64 (call-leaf usable)))
    (call-leaf trace (bytes "cuMemFree") 1 p 0 0)
    (if (= (static-get fault) 8) (return 1))
    (return (if (!= rc 0) rc (call-leaf fake_cuda_free p)))))
(def fake_upload ((to i64) (from i64) (n i64)) -> i64
  (attrs (link-name "cuMemcpyHtoD_v2"))
  (let ((rc i64 (call-leaf usable)) (host i64 (call-leaf fake_cuda_at to n)))
    (call-leaf trace (bytes "cuMemcpyHtoD") 3 to n (call-leaf fake_cuda_digest from n))
    (if (or (!= rc 0) (= host 0)) (return (if (= host 0) 1 rc)))
    (call-leaf c_memcpy host from n)
    (return 0)))
(def fake_download ((to i64) (from i64) (n i64)) -> i64
  (attrs (link-name "cuMemcpyDtoH_v2"))
  (let ((rc i64 (call-leaf usable)) (host i64 (call-leaf fake_cuda_at from n)))
    (call-leaf trace (bytes "cuMemcpyDtoH") 2 from n 0)
    (if (or (!= rc 0) (= host 0)) (return (if (= host 0) 1 rc)))
    (call-leaf c_memcpy to host n)
    (return 0)))

;; ---- Devices and contexts ----

;; The only device is number 5, so that neither the ordinal nor a forgotten 0 passes for it.
(def fake_init ((flags i64)) -> i64
  (attrs (link-name "cuInit"))
  (call-leaf trace (bytes "cuInit") 1 (call-leaf low flags) 0 0)
  (if (or (!= (call-leaf low flags) 0) (= (static-get fault) 1)) (return 1))
  (static-set! ready 1)
  (return 0))
(def fake_device ((out i64) (ordinal i64)) -> i64
  (attrs (link-name "cuDeviceGet"))
  (call-leaf trace (bytes "cuDeviceGet") 1 (call-leaf low ordinal) 0 0)
  (if (= (static-get ready) 0) (return 3))
  (return (if (= (call-leaf low ordinal) 0) (call-leaf give32 out 5) 101)))
(def fake_context ((out i64) (flags i64) (dev i64)) -> i64
  (attrs (link-name "cuCtxCreate_v2"))
  (call-leaf trace (bytes "cuCtxCreate") 2 (call-leaf low flags) (call-leaf low dev) 0)
  (if (!= (call-leaf low dev) 5) (return 101))
  (static-set! current (call-leaf new_handle 1 0 0 0))
  (return (call-leaf give64 out (static-get current))))
(def fake_retain ((out i64) (dev i64)) -> i64
  (attrs (link-name "cuDevicePrimaryCtxRetain"))
  (call-leaf trace (bytes "cuDevicePrimaryCtxRetain") 1 (call-leaf low dev) 0 0)
  (if (!= (call-leaf low dev) 5) (return 101))
  (if (= (static-get users) 0) (static-set! primary (call-leaf new_handle 1 0 0 0)))
  (static-set! users (+ (static-get users) 1))
  (return (call-leaf give64 out (static-get primary))))
;; The last release also ends the modules.
(def fake_release ((dev i64)) -> i64
  (attrs (link-name "cuDevicePrimaryCtxRelease_v2"))
  (call-leaf trace (bytes "cuDevicePrimaryCtxRelease") 1 (call-leaf low dev) 0 0)
  (if (or (!= (call-leaf low dev) 5) (<= (static-get users) 0)) (return 101))
  (static-set! users (- (static-get users) 1))
  (let ((m i64 0))
    (while (and (= (static-get users) 0) (< m 2048)) (call-leaf end_module m) (set! m (+ m 32)))
    (return 0)))
(def fake_push ((c i64)) -> i64
  (attrs (link-name "cuCtxPushCurrent_v2"))
  (call-leaf trace (bytes "cuCtxPushCurrent") 1 c 0 0)
  (if (or (< (call-leaf find_handle c 1) 0) (= (static-get users) 0) (!= (static-get pushed) 0)) (return 201))
  (static-set! pushed c)
  (static-set! current c)
  (return 0))
(def fake_pop ((out i64)) -> i64
  (attrs (link-name "cuCtxPopCurrent_v2"))
  (call-leaf trace (bytes "cuCtxPopCurrent") 0 0 0 0)
  (if (= (static-get pushed) 0) (return 201))
  (call-leaf give64 out (static-get pushed))
  (static-set! pushed 0)
  (static-set! current 0)
  (return 0))
;; Waits for the kernels, which have run already. Reports a trap.
(def fake_sync () -> i64
  (attrs (link-name "cuCtxSynchronize"))
  (call-leaf trace (bytes "cuCtxSynchronize") 0 0 0 0)
  (static-set! waits (+ (static-get waits) 1))
  (return (if (and (= (static-get fault) 5) (= (static-get waits) 2)) 700 (call-leaf usable))))

;; ---- Modules and kernels ----

;; First place of the text pat, which may have no NUL, in the C string at p, or 0.
(def- find_text ((p i64) (pat (slice u8))) -> i64
  (while (!= (call-leaf ld8 p) 0)
    (let ((i i64 0))
      (while (and (< i (len pat)) (= (call-leaf ld8 (+ p i)) (at pat i))) (set! i (+ i 1)))
      (if (= i (len pat)) (return p)))
    (set! p (+ p 1)))
  (return 0))
;; Whether the C string at p has the C string at name in it.
(def- has_name ((p i64) (name i64)) -> i64
  (while (!= (call-leaf ld8 p) 0)
    (let ((i i64 0))
      (while (and (!= (call-leaf ld8 (+ name i)) 0) (= (call-leaf ld8 (+ p i)) (call-leaf ld8 (+ name i))))
        (set! i (+ i 1)))
      (if (= (call-leaf ld8 (+ name i)) 0) (return 1)))
    (set! p (+ p 1)))
  (return 0))

;; Keeps a copy of the module's text.
(def fake_load ((out i64) (image i64)) -> i64
  (attrs (link-name "cuModuleLoadData"))
  (let ((n i64 0) (copy i64 0) (rc i64 (call-leaf usable)))
    (call-leaf trace (bytes "cuModuleLoadData") 0 0 0 0)
    (while (!= (call-leaf ld8 (+ image n)) 0) (set! n (+ n 1)))
    (if (or (= n 0) (= (static-get fault) 2)) (return 218))
    (if (!= rc 0) (return rc))
    (set! copy (call-leaf c_malloc (+ n 1)))
    (call-leaf c_memcpy copy image (+ n 1))
    (return (call-leaf give64 out (call-leaf new_handle 2 copy 0 0)))))
(def fake_unload ((module i64)) -> i64
  (attrs (link-name "cuModuleUnload"))
  (call-leaf trace (bytes "cuModuleUnload") 1 module 0 0)
  (return (call-leaf end_module (call-leaf find_handle module 2))))
;; Shape 1 permutes rows. The others multiply, by a matrix that is twice as wide in shape 2. Shape 3 needs shared memory.
(def fake_kernel ((out i64) (module i64) (name i64)) -> i64
  (attrs (link-name "cuModuleGetFunction"))
  (let ((m i64 (call-leaf find_handle module 2)))
    (call-leaf trace (bytes "cuModuleGetFunction") 1 module 0 0)
    (if (or (< m 0) (> m 2016)) (return 400))
    (if (or (= (call-leaf ld8 name) 0) (= (call-leaf has_name (field-get Handle a handles m) name) 0)) (return 500))
    (return
      (call-leaf give64 out
        (call-leaf new_handle 3 (if (!= (call-leaf find_text name (bytes "f32")) 0) 4 2)
          (cond ((!= (call-leaf find_text name (bytes "permute")) 0) 1)
                ((!= (call-leaf find_text name (bytes "swiglu")) 0) 2)
                ((!= (call-leaf find_text name (bytes "tc_down")) 0) 3) (else 0))
          49152)))))
;; Attribute 8 is the limit of dynamic shared memory.
(def fake_attribute ((kernel i64) (attr i64) (v i64)) -> i64
  (attrs (link-name "cuFuncSetAttribute"))
  (let ((k i64 (call-leaf find_handle kernel 3)))
    (call-leaf trace (bytes "cuFuncSetAttribute") 3 kernel (call-leaf low attr) (call-leaf low v))
    (if (or (< k 0) (> k 2016)) (return 400))
    (if (or (!= (call-leaf low attr) 8) (= (static-get fault) 3)) (return 1))
    (field-put! Handle c handles k (call-leaf low v))
    (return 0)))

;; Argument i of a launch, of 64 or 32 bits.
(def- wide ((args i64) (i i64)) -> i64 (return (call-leaf ld64 (call-leaf ld64 (+ args (* i 8))))))
(def- narrow ((args i64) (i i64)) -> i64 (return (call-leaf ld32 (call-leaf ld64 (+ args (* i 8))))))
;; Host memory of the array in arguments i and i + 1, which must have n elements of w bytes. An address that is no multiple
;; of w traps.
(def- array ((args i64) (i i64) (n i64) (w i64)) -> i64
  (let ((p i64 (call-leaf wide args i)))
    (if (and (!= (urem p w) 0) (!= (static-get fault) 7)) (static-set! trapped 1))
    (return (if (= (call-leaf wide args (+ i 1)) n) (call-leaf fake_cuda_at p (* n w)) 0))))

;; Copies row s / kk of x to row slot[s] of out, for each slot that is not negative.
(def- permute ((args i64) (w i64) (gx i64)) -> i64
  (let* ((tt i64 (call-leaf narrow args 6)) (dd i64 (call-leaf narrow args 7)) (kk i64 (call-leaf narrow args 8))
         (rows i64 (call-leaf narrow args 9)) (n i64 (* dd w)) (x i64 (call-leaf array args 0 (* tt dd) w))
         (slots i64 (call-leaf array args 2 (* tt kk) 4)) (out i64 (call-leaf array args 4 (* rows dd) w)) (s i64 0))
    (if (or (= x 0) (= slots 0) (= out 0) (!= gx tt)) (return 1))
    (while (and (< s (* tt kk)) (= (static-get trapped) 0))
      (let ((r i64 (call-leaf ld32 (+ slots (* 4 s)))))
        (if (< r rows) (call-leaf c_memcpy (+ out (* r n)) (+ x (* (udiv s kk) n)) n)))
      (set! s (+ s 1)))
    (if (= (static-get fault) 6) (call-leaf st8 out (+ (call-leaf ld8 out) (static-get launches))))
    (return 0)))

;; Sum of the products of kk elements at x and those at m, which are step bytes apart.
(def- dot ((x i64) (m i64) (step i64) (kk i64) (w i64)) -> i64
  (let ((k i64 0) (sum i64 0))
    (while (< k kk)
      (set! sum (+ sum (* (call-leaf element (+ x (* k w)) w) (call-leaf element (+ m (* k step)) w))))
      (set! k (+ k 1)))
    (return sum)))
;; Multiplies the first count[e] rows of each expert e. A matrix of twice the width adds both products.
(def- multiply ((args i64) (w i64) (twice i64) (gz i64)) -> i64
  (let* ((ee i64 (call-leaf narrow args 8)) (cap i64 (call-leaf narrow args 9)) (nn i64 (call-leaf narrow args 10))
         (kk i64 (call-leaf narrow args 11)) (width i64 (* nn (+ twice 1)))
         (x i64 (call-leaf array args 0 (* (* ee cap) kk) w))
         (m i64 (call-leaf array args 2 (* (* ee kk) width) w)) (counts i64 (call-leaf array args 4 ee 4))
         (out i64 (call-leaf array args 6 (* (* ee cap) nn) w)) (e i64 0) (r i64 0) (n i64 0))
    (if (or (= x 0) (= m 0) (= counts 0) (= out 0) (!= gz ee)) (return 1))
    (while (and (< e ee) (= (static-get trapped) 0))
      (set! r 0)
      (while (< r (call-leaf ld32 (+ counts (* 4 e))))
        (set! n 0)
        (while (< n nn)
          (let* ((row i64 (+ x (* (* (+ (* e cap) r) kk) w))) (col i64 (+ m (* (+ (* (* e kk) width) n) w)))
                 (sum i64 (call-leaf dot row col (* width w) kk
                                     w)) (to i64 (+ out (* (+ (* (+ (* e cap) r) nn) n) w))) (b i64 0))
            (if (= twice 1) (set! sum (+ sum (call-leaf dot row (+ col (* nn w)) (* width w) kk w))))
            (while (< b w) (call-leaf st8 (+ to b) (shr sum (* 8 b))) (set! b (+ b 1))))
          (set! n (+ n 1)))
        (set! r (+ r 1)))
      (set! e (+ e 1)))
    (if (= (static-get fault) 6) (call-leaf st8 out (+ (call-leaf ld8 out) (static-get launches))))
    (return 0)))

;; Traces a launch with the values of its arguments: words of 64 bits first, and then four of 32.
(def- trace_launch ((f i64) (gx i64) (gy i64) (gz i64) (shared i64) (args i64) (words i64)) -> i64
  (let ((i i64 0))
    (if (= (static-get tracing) 0) (return 0))
    (call-leaf put_text (bytes "cuLaunchKernel"))
    (call-leaf put_hex f) (call-leaf put_hex gx) (call-leaf put_hex
                                                            gy) (call-leaf put_hex gz) (call-leaf put_hex shared)
    (while (< i (+ words 4))
      (call-leaf put_hex (if (< i words) (call-leaf wide args i) (call-leaf narrow args i)))
      (set! i (+ i 1)))
    (return (call-leaf end_line))))
;; Runs kernel f at once, on a grid of blocks of 128 threads.
(def fake_launch
  ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64)
   (shared i64) (stream i64) (args i64) (extra i64)) -> i64
  (attrs (link-name "cuLaunchKernel"))
  (let ((k i64 (call-leaf find_handle f 3)) (rc i64 (call-leaf usable))
        (shape i64 0) (w i64 0) (bytes-shared i64 (call-leaf low shared)))
    (if (!= rc 0) (return rc))
    (if (or (< k 0) (> k 2016)) (return 400))
    (set! shape (field-get Handle b handles k))
    (set! w (field-get Handle a handles k))
    (static-set! launches (+ (static-get launches) 1))
    (call-leaf trace_launch f (call-leaf low gx) (call-leaf low gy)
               (call-leaf low gz) bytes-shared args (if (= shape 1) 6 8))
    (if (or (!= (call-leaf low bx) 128) (!= (call-leaf low by) 1) (!= (call-leaf low bz) 1) (!= stream 0) (!= extra 0))
        (return 1))
    (if (or (> bytes-shared (field-get Handle c handles k))
            (!= bytes-shared (if (= shape 3) 49280 0)) (!= (call-leaf low gy) 1)) (return 1))
    (if (= (static-get fault) 4) (return 1))
    (if (= shape 1) (return (if (= (call-leaf low gz) 1) (call-leaf permute args w (call-leaf low gx)) 1)))
    (return (if (= (call-leaf low gx) 1) (call-leaf multiply args w (if (= shape 2) 1 0) (call-leaf low gz)) 1))))

;; ---- Streams ----

;; Microseconds of CLOCK_MONOTONIC, which also pass while a thread sleeps.
(def- now () -> i64
  (let ((ts i64 (call-leaf c_malloc 16)) (us i64 0))
    (call-leaf c_clock 1 ts)
    (set! us (+ (* (call-leaf ld64 ts) 1000000) (udiv (call-leaf ld64 (+ ts 8)) 1000)))
    (call-leaf c_free ts)
    (return us)))

(def fake_stream ((out i64) (flags i64)) -> i64
  (attrs (link-name "cuStreamCreate"))
  (call-leaf trace (bytes "cuStreamCreate") 1 (call-leaf low flags) 0 0)
  (if (= (static-get current) 0) (return 201))
  (return (call-leaf give64 out (call-leaf new_handle 4 0 0 0))))
;; Runs a host function on a thread of its own, as CUDA does. The stream is busy until someone waits for it.
(def fake_host ((stream i64) (fn i64) (arg i64)) -> i64
  (attrs (link-name "cuLaunchHostFunc"))
  (let ((k i64 (call-leaf find_handle stream 4)) (cell i64 (call-leaf c_malloc 8)))
    (call-leaf trace (bytes "cuLaunchHostFunc") 1 stream 0 0)
    (if (or (< k 0) (> k 2016)) (return 400))
    (field-put! Handle c handles k (call-leaf now))
    (if (!= (call-leaf low (call-leaf t_create cell 0 fn arg)) 0) (return 999))
    (field-put! Handle a handles k (call-leaf ld64 cell))
    (field-put! Handle b handles k 1)
    (call-leaf c_free cell)
    (return 0)))
;; Waits for the stream, which stays busy if the host function takes more than 10 s, or with fault 9. The function must have
;; kept it busy for 100 ms.
(def fake_cuda_join ((stream i64)) -> i64
  (let ((k i64 (call-leaf find_handle stream 4)) (start i64 0))
    (if (or (< k 0) (> k 2016)) (return 400))
    (if (= (field-get Handle b handles k) 0) (return 0))
    (set! start (field-get Handle c handles k))
    (if (= (static-get fault) 9) (return 999))
    (while (!= (call-leaf low (call-leaf t_try_join (field-get Handle a handles k) 0)) 0)
      (if (> (- (call-leaf now) start) 10000000) (return 999))
      (call-leaf c_usleep 1000))
    (field-put! Handle b handles k 0)
    (return (if (< (- (call-leaf now) start) 100000) 999 0))))
;; A stream for the library that uses CUDA, and whether a stream is live.
(def fake_cuda_new_stream () -> i64 (return (call-leaf new_handle 4 0 0 0)))
(def fake_cuda_stream_ok ((stream i64)) -> i64 (return (if (>= (call-leaf find_handle stream 4) 0) 1 0)))
(def fake_query ((stream i64)) -> i64
  (attrs (link-name "cuStreamQuery"))
  (let ((k i64 (call-leaf find_handle stream 4)))
    (call-leaf trace (bytes "cuStreamQuery") 1 stream 0 0)
    (if (or (< k 0) (> k 2016)) (return 400))
    (return (if (= (field-get Handle b handles k) 0) 0 600))))
(def fake_end_stream ((stream i64)) -> i64
  (attrs (link-name "cuStreamDestroy_v2"))
  (let ((k i64 (call-leaf find_handle stream 4)) (rc i64 (call-leaf fake_cuda_join stream)))
    (call-leaf trace (bytes "cuStreamDestroy") 1 stream 0 0)
    (if (or (< k 0) (> k 2016) (!= rc 0)) (return 400))
    (field-put! Handle kind handles k 0)
    (return 0)))
