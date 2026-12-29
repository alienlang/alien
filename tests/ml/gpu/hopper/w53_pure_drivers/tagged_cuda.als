;;; Memory, module and launch calls of the CUDA stand-in ext/ml/mock_libcuda.c with addresses that aren't host pointers. That
;;; library is compiled with each cuXxx below renamed to mock_cuXxx, and this file takes the real names. An address carries the
;;; top byte 0xb4, as an address with a pointer tag does, so host code that touches device memory crashes, and an address
;;; that lost its tag on the way back is refused. So is one that isn't in a live block: a second free or a use after free
;;; fails instead of reaching the C heap, even when a new block has the same place. The host address behind each device address
;;; is kept in a table and never computed from it. Modules and functions have such handles, too, and end with cuModuleUnload.
;;; A refused call still goes to that library, with 0 in place of the bad address or handle, so its log has every call.
;;; MISALIGN_MOCK=N moves every block N bytes up, which breaks its alignment.

(extern-leaf mock_alloc "mock_cuMemAlloc_v2" ((out i64) (n i64)) -> i64)
(extern-leaf mock_free "mock_cuMemFree_v2" ((p i64)) -> i64)
(extern-leaf mock_upload "mock_cuMemcpyHtoD_v2" ((dst i64) (src i64) (n i64)) -> i64)
(extern-leaf mock_upload_async "mock_cuMemcpyHtoDAsync_v2" ((dst i64) (src i64) (n i64) (stream i64)) -> i64)
(extern-leaf mock_download "mock_cuMemcpyDtoH_v2" ((dst i64) (src i64) (n i64)) -> i64)
(extern-leaf mock_download_async "mock_cuMemcpyDtoHAsync_v2" ((dst i64) (src i64) (n i64) (stream i64)) -> i64)
(extern-leaf mock_copy "mock_cuMemcpyDtoD_v2" ((dst i64) (src i64) (n i64)) -> i64)
(extern-leaf mock_copy_async "mock_cuMemcpyDtoDAsync_v2" ((dst i64) (src i64) (n i64) (stream i64)) -> i64)
(extern-leaf mock_fill8 "mock_cuMemsetD8_v2" ((dst i64) (v i64) (n i64)) -> i64)
(extern-leaf mock_fill16 "mock_cuMemsetD16_v2" ((dst i64) (v i64) (n i64)) -> i64)
(extern-leaf mock_fill32 "mock_cuMemsetD32_v2" ((dst i64) (v i64) (n i64)) -> i64)
(extern-leaf mock_fill8_async "mock_cuMemsetD8Async" ((dst i64) (v i64) (n i64) (stream i64)) -> i64)
(extern-leaf mock_fill16_async "mock_cuMemsetD16Async" ((dst i64) (v i64) (n i64) (stream i64)) -> i64)
(extern-leaf mock_fill32_async "mock_cuMemsetD32Async" ((dst i64) (v i64) (n i64) (stream i64)) -> i64)
(extern-leaf mock_load "mock_cuModuleLoadDataEx" ((out i64) (image i64) (n i64) (opts i64) (vals i64)) -> i64)
(extern-leaf mock_unload "mock_cuModuleUnload" ((module i64)) -> i64)
(extern-leaf mock_get_attribute "mock_cuFuncGetAttribute" ((out i64) (attribute i64) (f i64)) -> i64)
(extern-leaf mock_set_attribute "mock_cuFuncSetAttribute" ((f i64) (attribute i64) (v i64)) -> i64)
(extern-leaf mock_function "mock_cuModuleGetFunction" ((out i64) (module i64) (name i64)) -> i64)
(extern-leaf mock_launch "mock_cuLaunchKernel"
  ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (smem i64) (stream i64) (params i64) (extra i64)) -> i64)
(extern-leaf c_getenv "getenv" ((name (slice u8))) -> i64)
(extern-leaf c_atoi "atoi" ((s i64)) -> i64)
(extern-leaf c_strstr "strstr" ((s i64) (pattern (slice u8))) -> i64)
(const-cstr misalign "MISALIGN_MOCK")
(const-cstr entry ".entry")
(const-cstr param-word ".param")
;; Device address (0 for a free row), size, host address and what mock_alloc returned for each block, 32 bytes a row, and the end
;; of the rows ever in use.
(static-buf blocks 131072 :align 8)
(static-i64 rows 0)
;; How many addresses and handles there have been, modulo 256.
(static-i64 count 0)
;; Handle (0 for a free row) and address in the stand-in of each module and function, then for a function its module, the number of
;; its parameters, the set of the 64-bit ones and the set of those with .ptr. 48 bytes a row.
(static-buf handles 98304 :align 8)
;; What mock_launch gets for the parameters: their values, and the addresses of these.
(static-buf cells 512 :align 8)
(static-buf vector 512 :align 8)
(static-data homes (array u64 2) ((static-addr cells) (static-addr vector)) :ro)

(def- as_u64p ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as_u8p ((a i64)) -> (values (ptr u8) i64) (return (values a 0)))
(def- load ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (return (ptr-load-u64 p z))))
(def- store ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (ptr-put-u64! p z v) (return 0)))
(def- load8 ((a i64)) -> i64
  (let-mv ((p (ptr u8)) (z i64)) (call-leaf as_u8p a) (return (ptr-load-u8 p z))))
;; The status in a 32-bit result of C, which leaves the upper half of the register open.
(def- status ((rc i64)) -> i64 (return (bit-and rc 0xffffffff)))
;; Address p with the tag in place of the top byte, whatever the C heap has there, and the count in bits 48 to 55.
(def- tagged ((p i64)) -> i64
  (let ((n i64 (static-get count)))
    (static-set! count (bit-and (+ n 1) 255))
    (return (bit-or (bit-and p 0x0000ffffffffffff) (bit-or 0xb400000000000000 (shl n 48))))))

;; ---- Blocks ----

;; Bytes from the start of the host block to the address that the caller gets.
(def- shift () -> i64
  (let ((v i64 (call-leaf c_getenv misalign))) (return (if (= v 0) 0 (bit-and (call-leaf c_atoi v) 15)))))
;; Row of the block that starts at a, or the first free row for 0. The end of the table if there is none.
(def- find ((a i64)) -> i64
  (let ((row i64 0))
    (while (and (< row 131072) (!= (load-u64 blocks row) a)) (set! row (+ row 32)))
    (return row)))
;; Host address behind the n device bytes at a, or 0 unless they lie in one live block.
(def- host ((a i64) (n i64)) -> i64
  (let ((row i64 0) (end i64 (static-get rows)) (off i64 0) (size i64 0))
    (while (< row end)
      (set! off (- a (load-u64 blocks row)))
      (set! size (load-u64 blocks (+ row 8)))
      (if (and (!= (load-u64 blocks row) 0) (u<= off size) (u<= n (- size off))) (return (+ (load-u64 blocks (+ row 16)) off)))
      (set! row (+ row 32)))
    (return 0)))
;; The same for a copy or fill, where 0 makes the stand-in refuse the call. An empty range passes as it is, for it to judge.
(def- reach ((a i64) (n i64)) -> i64 (return (if (= n 0) a (call-leaf host a n))))

(def tagged_alloc ((out i64) (n i64)) -> i64 (attrs (link-name "cuMemAlloc_v2"))
  (let ((row i64 (call-leaf find 0)) (rc i64 2) (p i64 0) (a i64 0))
    (if (= row 131072) (progn (call-leaf mock_alloc 0 n) (return 2)))
    (set! rc (call-leaf status (call-leaf mock_alloc out (+ n 16))))
    (if (!= rc 0) (return rc))
    (set! p (+ (call-leaf load out) (call-leaf shift)))
    (set! a (call-leaf tagged p))
    (put-u64! blocks row a)
    (put-u64! blocks (+ row 8) n)
    (put-u64! blocks (+ row 16) p)
    (put-u64! blocks (+ row 24) (call-leaf load out))
    (if (>= row (static-get rows)) (static-set! rows (+ row 32)))
    (return (call-leaf store out a))))
(def tagged_free ((a i64)) -> i64 (attrs (link-name "cuMemFree_v2"))
  (if (= a 0) (return (call-leaf mock_free 0)))
  (let ((row i64 (call-leaf find a)) (rc i64 0))
    (if (= row 131072) (progn (call-leaf mock_free 0) (return 1)))
    (set! rc (call-leaf status (call-leaf mock_free (load-u64 blocks (+ row 24)))))
    (if (= rc 0) (put-u64! blocks row 0))
    (return rc)))

;; ---- Copies and fills ----

(def tagged_upload ((dst i64) (src i64) (n i64)) -> i64 (attrs (link-name "cuMemcpyHtoD_v2"))
  (return (call-leaf mock_upload (call-leaf reach dst n) src n)))
(def tagged_upload_async ((dst i64) (src i64) (n i64) (stream i64)) -> i64 (attrs (link-name "cuMemcpyHtoDAsync_v2"))
  (return (call-leaf mock_upload_async (call-leaf reach dst n) src n stream)))
(def tagged_download ((dst i64) (src i64) (n i64)) -> i64 (attrs (link-name "cuMemcpyDtoH_v2"))
  (return (call-leaf mock_download dst (call-leaf reach src n) n)))
(def tagged_download_async ((dst i64) (src i64) (n i64) (stream i64)) -> i64 (attrs (link-name "cuMemcpyDtoHAsync_v2"))
  (return (call-leaf mock_download_async dst (call-leaf reach src n) n stream)))
(def tagged_copy ((dst i64) (src i64) (n i64)) -> i64 (attrs (link-name "cuMemcpyDtoD_v2"))
  (return (call-leaf mock_copy (call-leaf reach dst n) (call-leaf reach src n) n)))
(def tagged_copy_async ((dst i64) (src i64) (n i64) (stream i64)) -> i64 (attrs (link-name "cuMemcpyDtoDAsync_v2"))
  (return (call-leaf mock_copy_async (call-leaf reach dst n) (call-leaf reach src n) n stream)))

;; The same for n elements of size bytes. A byte count above 2^48 is in no block.
(def- span ((a i64) (n i64) (size i64)) -> i64
  (return (if (u> n 0x1000000000000) 0 (call-leaf reach a (* n size)))))
(def tagged_fill8 ((dst i64) (v i64) (n i64)) -> i64 (attrs (link-name "cuMemsetD8_v2"))
  (return (call-leaf mock_fill8 (call-leaf span dst n 1) v n)))
(def tagged_fill16 ((dst i64) (v i64) (n i64)) -> i64 (attrs (link-name "cuMemsetD16_v2"))
  (return (call-leaf mock_fill16 (call-leaf span dst n 2) v n)))
(def tagged_fill32 ((dst i64) (v i64) (n i64)) -> i64 (attrs (link-name "cuMemsetD32_v2"))
  (return (call-leaf mock_fill32 (call-leaf span dst n 4) v n)))
(def tagged_fill8_async ((dst i64) (v i64) (n i64) (stream i64)) -> i64 (attrs (link-name "cuMemsetD8Async"))
  (return (call-leaf mock_fill8_async (call-leaf span dst n 1) v n stream)))
(def tagged_fill16_async ((dst i64) (v i64) (n i64) (stream i64)) -> i64 (attrs (link-name "cuMemsetD16Async"))
  (return (call-leaf mock_fill16_async (call-leaf span dst n 2) v n stream)))
(def tagged_fill32_async ((dst i64) (v i64) (n i64) (stream i64)) -> i64 (attrs (link-name "cuMemsetD32Async"))
  (return (call-leaf mock_fill32_async (call-leaf span dst n 4) v n stream)))

;; ---- Kernel parameters ----

;; Whether the C string name is the next word in the PTX at p.
(def- named ((p i64) (name i64)) -> i64
  (let ((c i64 (call-leaf load8 name)))
    (while (and (!= c 0) (= (call-leaf load8 p) c))
      (set! p (+ p 1))
      (set! name (+ name 1))
      (set! c (call-leaf load8 name)))
    (set! p (call-leaf load8 p))
    (return (if (and (= c 0) (or (<= p 32) (= p 40) (= p 123))) 1 0))))
;; End of the line comment at p, or p itself where there is none.
(def- after_comment ((p i64)) -> i64
  (if (and (= (call-leaf load8 p) 47) (= (call-leaf load8 (+ p 1)) 47))
    (while (and (!= (call-leaf load8 p) 10) (!= (call-leaf load8 p) 0)) (set! p (+ p 1))))
  (return p))
;; Whether the word at p is .u64, .b64 or .s64.
(def- type64 ((p i64)) -> i64
  (if (or (!= (call-leaf load8 p) 46) (= (call-leaf load8 (+ p 1)) 0)) (return 0))
  (let ((c i64 (call-leaf load8 (+ p 1))))
    (return (if (and (or (= c 117) (= c 98) (= c 115)) (= (call-leaf load8 (+ p 2)) 54)) 1 0))))
;; Whether the word at p, which starts with a dot, is .ptr.
(def- marked ((p i64)) -> i64
  (return (if (and (= (call-leaf load8 (+ p 1)) 112) (= (call-leaf load8 (+ p 2)) 116) (= (call-leaf load8 (+ p 3)) 114)) 1 0)))

;; Row of handle h, or the first free one for 0. The end of the table if there is none.
(def- seek ((h i64)) -> i64
  (let ((row i64 0))
    (while (and (< row 98304) (!= (load-u64 handles row) h)) (set! row (+ row 48)))
    (return row)))
;; Address in the stand-in of the live module (kind 0) or function (kind 1) with handle h, or 0.
(def- real ((h i64) (kind i64)) -> i64
  (let ((row i64 (call-leaf seek h)))
    (if (or (= h 0) (= row 98304)) (return 0))
    (return (if (= (if (= (load-u64 handles (+ row 16)) 0) 0 1) kind) (load-u64 handles (+ row 8)) 0))))
;; Enters the address at out, of a module or of a function of module, in a free row and puts its handle there.
(def- enter ((row i64) (out i64) (module i64)) -> i64
  (let ((p i64 (call-leaf load out)))
    (put-u64! handles row (call-leaf tagged p))
    (put-u64! handles (+ row 8) p)
    (put-u64! handles (+ row 16) module)
    (return (call-leaf store out (load-u64 handles row)))))

;; Puts the handle of the function at out in its place. Its parameter list starts behind p, and each parameter is a .param with
;; its type. Returns 0, or 2 for a full table or more than 64 parameters.
(def- describe ((out i64) (module i64) (p i64)) -> i64
  (let ((row i64 0) (f i64 (call-leaf load out)) (n i64 0) (wide i64 0) (ptrs i64 0) (c i64 1))
    (while (and (< row 98304) (or (!= (load-u64 handles (+ row 8)) f) (!= (load-u64 handles (+ row 16)) module)))
      (set! row (+ row 48)))
    (if (< row 98304) (return (call-leaf store out (load-u64 handles row))))
    (set! row (call-leaf seek 0))
    (if (= row 98304) (return 2))
    (while (and (!= c 0) (!= c 41) (!= c 123))
      (set! p (call-leaf after_comment p))
      (set! c (call-leaf load8 p))
      (if (and (= c 46) (= (call-leaf c_strstr p param-word) p)) (set! n (+ n 1)))
      (if (> n 64) (return 2))
      (if (and (> n 0) (= (call-leaf type64 p) 1)) (set! wide (bit-or wide (shl 1 (- n 1)))))
      (if (and (> n 0) (= c 46) (= (call-leaf marked p) 1)) (set! ptrs (bit-or ptrs (shl 1 (- n 1)))))
      (set! p (+ p 1)))
    (put-u64! handles (+ row 24) n)
    (put-u64! handles (+ row 32) wide)
    (put-u64! handles (+ row 40) ptrs)
    (return (call-leaf enter row out module))))

;; ---- Modules and functions ----

(def tagged_load ((out i64) (image i64) (n i64) (opts i64) (vals i64)) -> i64 (attrs (link-name "cuModuleLoadDataEx"))
  (let ((rc i64 (call-leaf status (call-leaf mock_load out image n opts vals))) (row i64 (call-leaf seek 0)))
    (if (!= rc 0) (return rc))
    (if (= row 98304) (progn (call-leaf mock_unload (call-leaf load out)) (return 2)))
    (return (call-leaf enter row out 0))))
;; The PTX of a module of the stand-in is behind its second word.
(def tagged_function ((out i64) (module i64) (name i64)) -> i64 (attrs (link-name "cuModuleGetFunction"))
  (let* ((m i64 (call-leaf real module 0)) (rc i64 (call-leaf status (call-leaf mock_function out m name))) (p i64 0))
    (if (!= rc 0) (return rc))
    (set! p (call-leaf c_strstr (call-leaf load (+ m 8)) entry))
    (while (!= p 0)
      (set! p (+ p 6))
      (while (and (<= (call-leaf load8 p) 32) (!= (call-leaf load8 p) 0)) (set! p (+ p 1)))
      (if (= (call-leaf named p name) 1) (return (call-leaf describe out module p)))
      (set! p (call-leaf c_strstr p entry)))
    (return 500)))
(def tagged_get_attribute ((out i64) (attribute i64) (f i64)) -> i64 (attrs (link-name "cuFuncGetAttribute"))
  (return (call-leaf mock_get_attribute out attribute (call-leaf real f 1))))
(def tagged_set_attribute ((f i64) (attribute i64) (v i64)) -> i64 (attrs (link-name "cuFuncSetAttribute"))
  (return (call-leaf mock_set_attribute (call-leaf real f 1) attribute v)))
;; Frees the rows of the module and all its functions.
(def tagged_unload ((module i64)) -> i64 (attrs (link-name "cuModuleUnload"))
  (let ((rc i64 (call-leaf status (call-leaf mock_unload (call-leaf real module 0)))) (row i64 0))
    (while (and (= rc 0) (< row 98304))
      (if (or (= (load-u64 handles row) module) (= (load-u64 handles (+ row 16)) module))
        (progn (put-u64! handles row 0) (put-u64! handles (+ row 8) 0) (put-u64! handles (+ row 16) 0)))
      (set! row (+ row 48)))
    (return rc)))

;; Whether v, which is in no live block, was made from a device address: it has the tag, or a live block has its lower 48 bits.
(def- damaged ((v i64)) -> i64
  (let ((row i64 0) (end i64 (static-get rows)) (low i64 0x0000ffffffffffff))
    (if (= (shr v 56) 0xb4) (return 1))
    (while (< row end)
      (if (and (!= (load-u64 blocks row) 0)
               (u< (- (bit-and v low) (bit-and (load-u64 blocks row) low)) (load-u64 blocks (+ row 8)))) (return 1))
      (set! row (+ row 32)))
    (return 0)))
;; Launches f with the host address in place of each device address among the 64-bit parameters. The first parameter, which is a
;; buffer in every kernel of these gates, and each one with .ptr must be in a live block. Any other is a plain number, unless it
;; is a damaged address. The vector holds addresses of cells, not the values themselves.
(def tagged_launch ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (smem i64) (stream i64) (params i64)
                    (extra i64)) -> i64 (attrs (link-name "cuLaunchKernel"))
  (let* ((g i64 (call-leaf real f 1)) (row i64 (call-leaf seek f)) (rc i64 (if (= g 0) 400 0)) (i i64 0) (cell i64 0) (v i64 0)
         (p i64 0) (n i64 (if (= g 0) 0 (load-u64 handles (+ row 24)))) (wide i64 (if (= g 0) 0 (load-u64 handles (+ row 32))))
         (ptrs i64 (if (= g 0) 0 (bit-or (load-u64 handles (+ row 40)) 1))))
    (while (< i n)
      (set! cell (call-leaf load (+ params (shl i 3))))
      (if (= (bit-and (shr wide i) 1) 1)
        (progn
          (set! v (call-leaf load cell))
          (set! p (call-leaf host v 1))
          (if (and (= p 0) (or (= (bit-and (shr ptrs i) 1) 1) (= (call-leaf damaged v) 1))) (set! rc 1))
          (put-u64! cells (shl i 3) (if (= p 0) v p))
          (set! cell (+ (table-ref homes 0) (shl i 3)))))
      (put-u64! vector (shl i 3) cell)
      (set! i (+ i 1)))
    (if (= rc 0) (return (call-leaf mock_launch g gx gy gz bx by bz smem stream (table-ref homes 1) extra)))
    (call-leaf mock_launch 0 gx gy gz bx by bz smem stream (table-ref homes 1) extra)
    (return rc)))
