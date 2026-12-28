;;; Mock libcublasLt.so.12 for the CPU-only checks of tests/ml/ffi/m18_fp8_lt_ffi_test.aln. It allocates real handles,
;;; offers a workspace of 1 MiB when the preference allows one, and rejects misaligned scale and bias pointers.

(extern-leaf c_calloc "calloc" ((n i64) (size i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_memset "memset" ((p i64) (v i64) (n i64)) -> i64)
;; The slice passes its address and then its length, which getenv ignores.
(extern-leaf c_getenv "getenv" ((name (slice u8))) -> i64)

(const-cstr fail-create "ALIEN_ML_MOCK_LT_FAIL_CREATE")
(struct-layout Op (a_sm u64) (b_sm u64) (bias_p u64) (a_sc_p u64) (b_sc_p u64))
(struct-layout Heuristic (algo (array u64 8)) (workspace u64) (state u32) (waves u32) (reserved (array u32 4)))

;; Typed views of an address, with plain loads and stores.
(def- w64 ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- w32 ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- w8 ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- ld ((a i64)) -> i64 (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf w64 a) (return (ptr-load-u64 p z))))
(def- sto ((a i64) (v i64)) -> i64 (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf w64 a) (ptr-put-u64! p z v) (return 0)))
(def- ld32 ((a i64)) -> i64 (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf w32 a) (return (ptr-load-u32 p z))))
(def- sto32 ((a i64) (v i64)) -> i64 (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf w32 a) (ptr-put-u32! p z v) (return 0)))
(def- ld8 ((a i64)) -> i64 (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf w8 a) (return (ptr-load-u8 p z))))

;; Stores a zeroed object at out. Returns success, or 3 when out of memory.
(def- create ((out i64) (size i64)) -> i64
  (let ((p i64 (call-leaf c_calloc 1 size)))
    (call-leaf sto out p)
    (return (if (= p 0) 3 0))))

(def cublasltgetversion () -> i64 (return 120900))
;; Fails with status 1 when the environment asks for it.
(def cublasltcreate ((h i64)) -> i64
  (let ((e i64 (call-leaf c_getenv fail-create)))
    (if (!= e 0)
      (if (= (call-leaf ld8 e) 49)
        (if (= (call-leaf ld8 (+ e 1)) 0) (progn (call-leaf sto h 0) (return 1)))))
    (return (call-leaf create h 16))))
(def cublasltdestroy ((h i64)) -> i64 (call-leaf c_free h) (return 0))
(def cublasltmatmuldesccreate ((d i64) (compute i64) (scale i64)) -> i64 (return (call-leaf create d (sizeof Op))))
(def cublasltmatmuldescdestroy ((d i64)) -> i64 (call-leaf c_free d) (return 0))
;; Keeps the bias and scale pointers and the scale modes, and accepts every other attribute.
(def cublasltmatmuldescsetattribute ((d i64) (attr i64) (b i64) (n i64)) -> i64
  (let ((a i64 (bit-and attr 0xffffffff)))
    (if (or (= d 0) (= b 0)) (return 7))
    (cond
      ((and (= a 8) (= n 8)) (call-leaf sto (+ d (offsetof Op bias_p)) (call-leaf ld b)))
      ((and (= a 17) (= n 8)) (call-leaf sto (+ d (offsetof Op a_sc_p)) (call-leaf ld b)))
      ((and (= a 18) (= n 8)) (call-leaf sto (+ d (offsetof Op b_sc_p)) (call-leaf ld b)))
      ((and (= a 31) (= n 4)) (call-leaf sto (+ d (offsetof Op a_sm)) (call-leaf ld32 b)))
      ((and (= a 32) (= n 4)) (call-leaf sto (+ d (offsetof Op b_sm)) (call-leaf ld32 b))))
    (return 0)))
(def cublasltmatrixlayoutcreate ((out i64) (dt i64) (r i64) (c i64) (lead i64)) -> i64 (return (call-leaf create out 16)))
(def cublasltmatrixlayoutdestroy ((p i64)) -> i64 (call-leaf c_free p) (return 0))
(def cublasltmatmulpreferencecreate ((out i64)) -> i64 (return (call-leaf create out 8)))
(def cublasltmatmulpreferencedestroy ((p i64)) -> i64 (call-leaf c_free p) (return 0))
;; Attribute 1 is the largest workspace.
(def cublasltmatmulpreferencesetattribute ((p i64) (attr i64) (b i64) (n i64)) -> i64
  (if (and (!= p 0) (= (bit-and attr 0xffffffff) 1) (!= b 0) (= n 8)) (call-leaf sto p (call-leaf ld b)))
  (return 0))
(def cublasltmatrixtransformdesccreate ((out i64) (dt i64)) -> i64 (return (call-leaf create out 16)))
(def cublasltmatrixtransformdescdestroy ((p i64)) -> i64 (call-leaf c_free p) (return 0))
(def cublasltmatrixtransformdescsetattribute ((p i64) (attr i64) (b i64) (n i64)) -> i64 (return 0))
(def cublasltmatrixtransform ((h i64) (d i64) (a i64) (pa i64) (la i64) (b i64)) -> i64 (return 0))
;; Writes one heuristic. Like the real call, it leaves the rest of the array alone.
(def cublasltmatmulalgogetheuristic
  ((h i64) (op i64) (la i64) (lb i64) (lc i64) (ldd i64) (pref i64) (req i64) (res i64) (ret i64)) -> i64
  (if (or (= res 0) (= ret 0) (<= (sar (shl req 32) 32) 0)) (return 7))
  (call-leaf c_memset res 0 (sizeof Heuristic))
  (if (!= pref 0)
    (if (u>= (call-leaf ld pref) 1048576) (call-leaf sto (+ res (offsetof Heuristic workspace)) 1048576)))
  (call-leaf sto32 (+ res (offsetof Heuristic waves)) 0x3f800000)
  (call-leaf sto32 ret 1)
  (return 0))
;; Rejects a workspace size without a workspace, and pointers that are not 16-byte aligned.
(def cublasltmatmul
  ((h i64) (op i64) (al i64) (a i64) (la i64) (b i64) (lb i64) (be i64) (c i64) (lc i64) (d i64) (ldd i64) (algo i64)
   (ws i64) (wsb i64) (stream i64)) -> i64
  (if (and (!= wsb 0) (= ws 0)) (return 7))
  (if (= op 0) (return 0))
  (if (!= (bit-and (call-leaf ld (+ op (offsetof Op bias_p))) 15) 0) (return 7))
  (if (= (call-leaf ld (+ op (offsetof Op a_sm))) 3)
    (if (!= (bit-and (call-leaf ld (+ op (offsetof Op a_sc_p))) 15) 0) (return 7)))
  (if (= (call-leaf ld (+ op (offsetof Op b_sm))) 3)
    (if (!= (bit-and (call-leaf ld (+ op (offsetof Op b_sc_p))) 15) 0) (return 7)))
  (return 0))
