;;; A strict stand-in for the 14 CUDA driver calls of the drivers in this directory and in dcn_dlrm/w55_pure_drivers. It is
;;; linked as libcuda.so.1 on hosts without a GPU.
;;;
;;; Device addresses, the context, the module and the function carry the tag 0xb4 in their top byte, as AArch64 heap
;;; pointers do. No such address is mapped, so a caller that treats one as host memory crashes. Every call checks its
;;; handles and spans. A launch reads each value through params[i] and faults as the kernels' own guards do. It does not
;;; compute the kernel: each output gets bytes that depend on all input bytes and scalars, so two launches agree only when
;;; they read equal inputs. The PTX comments //fault:stale, //fault:sentinel and //fault:notrap make it misbehave, and
;;; //fault:nofirst and //fault:nolast make every download skip its first or last byte and still report success.
;;;
;;; The trace holds every call with its arguments, uploads as a hash, for comparison with another caller.

(static-i64 state 0)      ; 0 loaded, 1 cuInit done, 2 context current
(static-i64 fault 0)      ; sticky result of cuCtxSynchronize
(static-i64 image_len 0)
(static-i64 nparam 0)
(static-i64 wide 0)       ; bit i: parameter i has 64 bits, not 32
(static-i64 name_at 0)    ; offset of the entry name in the image
(static-i64 nalloc 0)
(static-i64 ntrace 0)
(static-buf image 262144)
(static-buf allocs 1024)  ; per allocation: size, live
(static-buf arena 262144) ; 4 KiB behind each allocation
(static-buf args 256)     ; values of the last launch
(static-buf trace 262144)

;; Typed views of an address.
(def- p8 ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- p32 ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- p64 ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
;; Loads and stores by address.
(def- ld8 ((a i64)) -> i64 (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf p8 a) (return (ptr-load-u8 p z))))
(def- ld32 ((a i64)) -> i64 (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf p32 a) (return (ptr-load-u32 p z))))
(def- ld64 ((a i64)) -> i64 (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf p64 a) (return (ptr-load-u64 p z))))
(def- st8 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf p8 a) (ptr-put-u8! p z v) (return 0)))
(def- st32 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf p32 a) (ptr-put-u32! p z v) (return 0)))
(def- st64 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf p64 a) (ptr-put-u64! p z v) (return 0)))
;; Low 32 bits of a C int.
(def- lo32 ((v i64)) -> i64 (return (bit-and v 0xffffffff)))

;; Appends one word to the trace.
(def- log1 ((v i64)) -> i64
  (let ((n i64 (static-get ntrace)))
    (if (< n 32768) (put-u64! trace (shl n 3) v))
    (static-set! ntrace (+ n 1))
    (return 0)))
;; Appends call number id and three arguments.
(def- log4 ((id i64) (a i64) (b i64) (c i64)) -> i64
  (call-leaf log1 id) (call-leaf log1 a) (call-leaf log1 b) (return (call-leaf log1 c)))
;; One FNV-1a step.
(def- mix ((h i64) (b i64)) -> i64 (return (* (bit-xor h b) 0x100000001b3)))

;; Words in the trace, and their hash.
(def mock_trace_size () -> i64 (attrs (link-name "mock_trace_size")) (return (static-get ntrace)))
(def mock_trace_hash () -> i64 (attrs (link-name "mock_trace_hash"))
  (let ((i i64 0) (h i64 0xcbf29ce484222325))
    (while (and (< i (static-get ntrace)) (< i 32768))
      (set! h (call-leaf mix h (load-u64 trace (shl i 3))))
      (set! i (+ i 1)))
    (return h)))
;; Word i of the trace.
(def mock_trace_word ((i i64)) -> i64 (attrs (link-name "mock_trace_word"))
  (return (if (u< i 32768) (load-u64 trace (shl i 3)) 0)))

;; Arena offset of n bytes at device address d, or -1 unless they lie in one live allocation.
(def- span ((d i64) (n i64)) -> i64
  (let* ((r i64 (- d 0xb400000000010000)) (row i64 (shr r 20)) (off i64 (bit-and r 0xfffff)))
    (if (or (u>= row (static-get nalloc)) (u>= row 64)) (return -1))
    (if (or (= (load-u64 allocs (+ (shl row 4) 8)) 0) (u> n 4096) (u> (+ off n) (load-u64 allocs (shl row 4)))) (return -1))
    (return (+ (shl row 12) off))))

;; ---- Setup ----

(def cu_init ((flags i64)) -> i64 (attrs (link-name "cuInit"))
  (call-leaf log4 1 (call-leaf lo32 flags) 0 0)
  (if (!= (call-leaf lo32 flags) 0) (return 1))
  (static-set! state 1)
  (return 0))
(def cu_device_get ((out i64) (ordinal i64)) -> i64 (attrs (link-name "cuDeviceGet"))
  (call-leaf log4 2 (call-leaf lo32 ordinal) 0 0)
  (if (= (static-get state) 0) (return 3))
  (if (!= (call-leaf lo32 ordinal) 0) (return 101))
  (return (call-leaf st32 out 0)))
;; Both ways to get the context. Only the first makes it current.
(def cu_ctx_create ((out i64) (flags i64) (dev i64)) -> i64 (attrs (link-name "cuCtxCreate_v2"))
  (call-leaf log4 3 (call-leaf lo32 flags) (call-leaf lo32 dev) 0)
  (if (= (static-get state) 0) (return 3))
  (if (!= (call-leaf lo32 dev) 0) (return 101))
  (static-set! state 2)
  (return (call-leaf st64 out 0xb400000c00000000)))
(def cu_ctx_retain ((out i64) (dev i64)) -> i64 (attrs (link-name "cuDevicePrimaryCtxRetain"))
  (call-leaf log4 4 (call-leaf lo32 dev) 0 0)
  (if (= (static-get state) 0) (return 3))
  (if (!= (call-leaf lo32 dev) 0) (return 101))
  (return (call-leaf st64 out 0xb400000c00000000)))
(def cu_ctx_set ((ctx i64)) -> i64 (attrs (link-name "cuCtxSetCurrent"))
  (call-leaf log4 5 ctx 0 0)
  (if (!= ctx 0xb400000c00000000) (return 201))
  (static-set! state 2)
  (return 0))

;; ---- Modules ----

;; Offset at or after i where the image holds pat, or -1.
(def- find ((pat (slice u8)) (i i64)) -> i64
  (while (<= (+ i (len pat)) (static-get image_len))
    (if (<= (+ i (len pat)) 262144)
      (if (= (slice-memcmp image i pat 0 (len pat)) 0) (return i)))
    (set! i (+ i 1)))
  (return -1))
(def cu_module_load ((out i64) (text i64)) -> i64 (attrs (link-name "cuModuleLoadData"))
  (let ((n i64 0) (c i64 1) (h i64 0))
    (while (!= c 0)
      (set! c (call-leaf ld8 (+ text n)))
      (if (>= n 262144) (return 218))
      (put! image n c)
      (set! h (call-leaf mix h c))
      (set! n (+ n 1)))
    (static-set! image_len (- n 1))
    (call-leaf log4 6 n h 0)
    (if (!= (static-get state) 2) (return 201))
    (if (= (call-leaf find (bytes ".visible .entry ") 0) -1) (return 218))
    (return (call-leaf st64 out 0xb400000d00000000))))
;; Reads the parameter list at offset i of the image. A list longer than the width mask is refused.
(def- parse_params ((i i64)) -> i64
  (let ((n i64 0) (mask i64 0) (end i64 (call-leaf find (bytes ")") i)))
    (set! i (call-leaf find (bytes ".param .u") i))
    (while (and (>= i 0) (< i end))
      (if (or (>= n 32) (> i 262000)) (return -1))
      (if (= (at image (+ i 9)) 54) (set! mask (bit-or mask (shl 1 n)))) ; 6 of u64
      (set! n (+ n 1))
      (set! i (call-leaf find (bytes ".param .u") (+ i 9))))
    (static-set! nparam n)
    (static-set! wide mask)
    (return n)))
(def cu_module_function ((out i64) (mod i64) (name i64)) -> i64 (attrs (link-name "cuModuleGetFunction"))
  (let ((i i64 0) (k i64 0) (c i64 0) (h i64 0))
    (while (!= (call-leaf ld8 (+ name k)) 0)
      (set! h (call-leaf mix h (call-leaf ld8 (+ name k))))
      (set! k (+ k 1)))
    (call-leaf log4 7 mod h 0)
    (if (!= mod 0xb400000d00000000) (return 400))
    (set! i (call-leaf find (bytes ".visible .entry ") 0))
    (while (>= i 0)
      (set! i (+ i 16))
      (set! k 0)
      (set! c (call-leaf ld8 name))
      (while (and (!= c 0) (< (+ i k) 262143) (>= i 0) (>= k 0))
        (if (!= (at image (+ i k)) c) (break))
        (set! k (+ k 1))
        (set! c (call-leaf ld8 (+ name k))))
      (if (and (= c 0) (< (+ i k) 262143) (>= (+ i k) 0))
        (if (= (at image (+ i k)) 40)
          (progn
            (static-set! name_at i)
            (if (< (call-leaf parse_params i) 1) (return 1))
            (return (call-leaf st64 out 0xb400000e00000000)))))
      (set! i (call-leaf find (bytes ".visible .entry ") i)))
    (return 500)))

;; ---- Memory ----

(def cu_mem_alloc ((out i64) (n i64)) -> i64 (attrs (link-name "cuMemAlloc_v2"))
  (let ((row i64 (static-get nalloc)))
    (call-leaf log4 8 n 0 0)
    (if (!= (static-get state) 2) (return 201))
    (if (or (= n 0) (u> n 4096)) (return 1))
    (if (or (< row 0) (>= row 64)) (return 2))
    (put-u64! allocs (shl row 4) n)
    (put-u64! allocs (+ (shl row 4) 8) 1)
    (static-set! nalloc (+ row 1))
    (return (call-leaf st64 out (+ 0xb400000000010000 (shl row 20))))))
(def cu_mem_free ((d i64)) -> i64 (attrs (link-name "cuMemFree_v2"))
  (let ((at i64 (call-leaf span d 1)))
    (call-leaf log4 9 d 0 0)
    (if (or (< at 0) (!= (bit-and at 4095) 0) (>= at 262144)) (return 1))
    (put-u64! allocs (+ (shl (shr at 12) 4) 8) 0)
    (return (static-get fault))))
(def cu_upload ((d i64) (src i64) (n i64)) -> i64 (attrs (link-name "cuMemcpyHtoD_v2"))
  (let ((at i64 (call-leaf span d n)) (i i64 0) (h i64 0))
    (while (< i n)
      (set! h (call-leaf mix h (call-leaf ld8 (+ src i))))
      (if (and (>= at 0) (< (+ at i) 262144) (>= (+ at i) 0)) (put! arena (+ at i) (call-leaf ld8 (+ src i))))
      (set! i (+ i 1)))
    (call-leaf log4 10 d n h)
    (return (if (< at 0) 1 (static-get fault)))))
(def cu_download ((dst i64) (d i64) (n i64)) -> i64 (attrs (link-name "cuMemcpyDtoH_v2"))
  (let ((at i64 (call-leaf span d n)) (i i64 (call-leaf asked (bytes "//fault:nofirst"))))
    (call-leaf log4 11 d n 0)
    (if (< at 0) (return 1))
    (set! n (- n (call-leaf asked (bytes "//fault:nolast"))))
    (while (and (< i n) (< (+ at i) 262144) (>= (+ at i) 0))
      (call-leaf st8 (+ dst i) (at arena (+ at i)))
      (set! i (+ i 1)))
    (return (static-get fault))))
(def cu_fill ((d i64) (v i64) (n i64)) -> i64 (attrs (link-name "cuMemsetD8_v2"))
  (let ((at i64 (call-leaf span d n)))
    (call-leaf log4 12 d (bit-and v 255) n)
    (if (< at 0) (return 1))
    (slice-memset! arena at (bit-and v 255) n)
    (return (static-get fault))))

;; ---- Launches ----

;; Whether the entry name, before its parameter list, contains pat.
(def- named ((pat (slice u8))) -> i64
  (let ((i i64 (call-leaf find pat (static-get name_at))))
    (return (if (and (>= i 0) (< i (call-leaf find (bytes "(") (static-get name_at)))) 1 0))))
;; Whether the PTX asks for a misbehaviour.
(def- asked ((pat (slice u8))) -> i64 (return (if (>= (call-leaf find pat 0) 0) 1 0)))
;; Bytes per element of buffer k of the launched kernel, plus 8 if the kernel writes it. A row has one digit per buffer.
(def- buffer_kind ((k i64)) -> i64
  (let ((elt i64 (if (= (call-leaf named (bytes "f32")) 1) 4 2)) (out i64 0) (word i64 0))
    (cond
      ((= (call-leaf named (bytes "fast_scan")) 1) (set! word 15) (set! out 12))
      ((= (call-leaf named (bytes "permute")) 1) (set! word 6) (set! out 8))
      ((= (call-leaf named (bytes "nodx0")) 1) (set! word 8) (set! out 12))
      ((= (call-leaf named (bytes "prep8w")) 1) (set! word 32) (set! out 56))
      ((= (call-leaf named (bytes "split_bwd")) 1) (set! out 4))
      (else (set! out 2)))
    (return (+ (if (= (bit-and (shr word k) 1) 1) 4 elt) (shl (bit-and (shr out k) 1) 3)))))
;; Value i of the launch.
(def- arg ((i i64)) -> i64 (return (if (u< i 32) (load-u64 args (shl i 3)) 0)))

;; 719 if a guard of the kernel would trap, 700 for a buffer outside its allocation, else 0.
(def- guards ((nbuf i64) (gx i64) (bx i64)) -> i64
  (let ((k i64 0) (size i64 0) (m i64 (call-leaf arg (shl nbuf 1))) (n i64 (call-leaf arg (+ (shl nbuf 1) 1))))
    (if (!= bx (if (or (= (call-leaf named (bytes "prep8w")) 1) (= (call-leaf named (bytes "fast_scan")) 1)) 256 128))
      (return 719))
    (if (or (= m 0) (= n 0)) (return 719))
    (while (< k nbuf)
      (set! size (bit-and (call-leaf buffer_kind k) 7))
      (if (!= (bit-and (call-leaf arg (shl k 1)) (- size 1)) 0) (return 719))
      (if (= (call-leaf named (bytes "prep8w")) 1)
        (if (u< (call-leaf arg (+ (shl k 1) 1)) (if (= k (- nbuf 1)) n (* m n))) (return 719)))
      (if (< (call-leaf span (call-leaf arg (shl k 1)) (* size (call-leaf arg (+ (shl k 1) 1)))) 0) (return 700))
      (set! k (+ k 1)))
    (if (= (call-leaf named (bytes "prep8w")) 1) (if (u< (shl gx 8) n) (return 719)))
    (return 0)))
;; Fills the outputs from a hash of the inputs and scalars, with bytes below 128.
(def- run_kernel ((nbuf i64)) -> i64
  (let ((k i64 0) (i i64 0) (h i64 0) (at i64 0) (n i64 0) (kind i64 0))
    (set! k (shl nbuf 1))
    (while (< k (static-get nparam))
      (set! h (call-leaf mix h (call-leaf arg k)))
      (set! k (+ k 1)))
    (set! k 0)
    (while (< k (shl nbuf 1)) ; the first round reads the inputs, the second one writes the outputs
      (set! i (if (>= k nbuf) (- k nbuf) k))
      (set! kind (call-leaf buffer_kind i))
      (set! n (* (bit-and kind 7) (call-leaf arg (+ (shl i 1) 1))))
      (set! at (call-leaf span (call-leaf arg (shl i 1)) n))
      (if (= (if (>= k nbuf) 1 0) (shr kind 3))
        (progn
          (set! i (if (and (>= k nbuf) (= (call-leaf asked (bytes "//fault:sentinel")) 1)) 1 0))
          (if (and (>= k nbuf) (!= (bit-and at 15) 0) (= (call-leaf asked (bytes "//fault:stale")) 1)) (set! h (+ h 1)))
          (while (and (< i n) (>= at 0) (>= i 0) (< (+ at i) 262144) (>= (+ at i) 0))
            (if (>= k nbuf)
              (put! arena (+ at i) (bit-and (shr (call-leaf mix h i) 9) 127))
              (set! h (call-leaf mix h (at arena (+ at i)))))
            (set! i (+ i 1)))))
      (set! k (+ k 1)))
    (return 0)))
(def cu_launch ((fn i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (smem i64) (stream i64) (params i64)
                (extra i64)) -> i64 (attrs (link-name "cuLaunchKernel"))
  (let ((i i64 0) (cell i64 0) (v i64 0) (rc i64 0))
    (call-leaf log4 13 fn (call-leaf lo32 gx) (call-leaf lo32 gy))
    (call-leaf log4 (call-leaf lo32 gz) (call-leaf lo32 bx) (call-leaf lo32 by) (call-leaf lo32 bz))
    (call-leaf log4 (call-leaf lo32 smem) stream extra (static-get nparam))
    (if (or (!= fn 0xb400000e00000000) (!= stream 0)) (return 400))
    (if (or (= params 0) (!= extra 0) (!= (call-leaf lo32 gy) 1) (!= (call-leaf lo32 gz) 1)) (return 1))
    (while (and (< i (static-get nparam)) (< i 32))
      (set! cell (call-leaf ld64 (+ params (shl i 3))))
      (if (= cell 0) (return 1))
      (set! v (if (= (bit-and (shr (static-get wide) i) 1) 1) (call-leaf ld64 cell) (call-leaf ld32 cell)))
      (put-u64! args (shl i 3) v)
      (call-leaf log1 v)
      (set! i (+ i 1)))
    (set! i (shr (popcnt-swar (static-get wide)) 1))
    (set! rc (call-leaf guards i (call-leaf lo32 gx) (call-leaf lo32 bx)))
    (if (= rc 0) (call-leaf run_kernel i))
    (if (= (call-leaf asked (bytes "//fault:notrap")) 0) (static-set! fault rc))
    (return 0)))
(def cu_sync () -> i64 (attrs (link-name "cuCtxSynchronize"))
  (call-leaf log4 14 0 0 0)
  (return (if (= (static-get state) 2) (static-get fault) 201)))
