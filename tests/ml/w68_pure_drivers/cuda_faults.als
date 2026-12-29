;;; Fault injection in front of ext/ml/mock_libcuda.c, for tests/ml/gpu/plan/m39_plan_optim_prof_test.aln. The build renames four
;;; functions of the mock to mock_base_NAME, and the ones here take their place. A fault is on while the file named by its
;;; environment variable exists, and the call then reports CUDA_ERROR_UNKNOWN. Handles and addresses pass through unchanged.
;;;   M39_FAIL_QUERY   each cuStreamQuery fails after the mock has run it
;;;   M39_FAIL_D2H     each cuMemcpyDtoH_v2 fails without a copy
;;;   M39_FAIL_SYNC    cuStreamSynchronize fails after the mock has run it, from the call on whose number is in the file
;;;   M39_FAIL_LAUNCH  cuLaunchKernel fails without a launch, from the call on whose number is in the file

(extern-leaf base_query "mock_base_cuStreamQuery" ((stream c-ptr)) -> i32)
(extern-leaf base_sync "mock_base_cuStreamSynchronize" ((stream c-ptr)) -> i32)
(extern-leaf base_download "mock_base_cuMemcpyDtoH_v2" ((dst c-ptr) (src u64) (n usize)) -> i32)
(extern-leaf base_launch "mock_base_cuLaunchKernel"
  ((f c-ptr) (gx u32) (gy u32) (gz u32) (bx u32) (by u32) (bz u32) (shared u32) (stream c-ptr) (params c-ptr) (extra c-ptr)) -> i32)

;; A slice passes its address and then its length, which is the buffer size of fgets. getenv, fopen and atoi ignore it.
(extern-leaf c_getenv "getenv" ((name (slice u8))) -> c-ptr)
(extern-leaf c_access "access" ((path c-ptr) (mode i32)) -> i32)
(extern-leaf c_fopen "fopen" ((path c-ptr) (mode (slice u8))) -> c-ptr)
(extern-leaf c_fgetc "fgetc" ((file c-ptr)) -> i32)
(extern-leaf c_ungetc "ungetc" ((c i32) (file c-ptr)) -> void)
(extern-leaf c_fgets "fgets" ((line (slice u8 mut) :borrowed) (file c-ptr)) -> c-ptr)
(extern-leaf c_fclose "fclose" ((file c-ptr)) -> void)
(extern-leaf c_atoi "atoi" ((text (slice u8) :borrowed)) -> i32)

(const-cstr query-var "M39_FAIL_QUERY")
(const-cstr download-var "M39_FAIL_D2H")
(const-cstr sync-var "M39_FAIL_SYNC")
(const-cstr launch-var "M39_FAIL_LAUNCH")
(const-cstr read-mode "r")
(static-buf line 32)

;; Calls since the fault file appeared.
(static-i64 syncs 0)
(static-i64 launches 0)

;; CUDA_ERROR_UNKNOWN when the fault file exists, else 0.
(def- fault_code ((name (slice u8))) -> i64
  (let ((path i64 (call-leaf c_getenv name)))
    (if (= path 0) (return 0))
    (return (if (= (call-leaf c_access path 0) 0) 999 0))))

;; Number of the first call that has to fail, or 0 when there is no fault file. It may stand after white space of any length. A file
;; without a number means the first.
(def- first_bad ((name (slice u8))) -> i64
  (let ((path i64 (call-leaf c_getenv name)) (file i64 0) (n i64 0) (c i64 32))
    (if (= path 0) (return 0))
    (set! file (call-leaf c_fopen path read-mode))
    (if (= file 0) (return 0))
    (while (or (= c 32) (and (>= c 9) (<= c 13))) (set! c (call-leaf c_fgetc file)))
    (call-leaf c_ungetc c file)
    (put! line 0 0)
    (if (!= (call-leaf c_fgets line file) 0) (set! n (call-leaf c_atoi line)))
    (call-leaf c_fclose file)
    (return (if (< n 1) 1 n))))

(def query_or_fail ((stream c-ptr)) -> i32 (attrs (link-name "cuStreamQuery"))
  (let ((rc i64 (call-leaf base_query stream)) (fault i64 (call-leaf fault_code query-var)))
    (return (if (= fault 0) rc fault))))

(def download_or_fail ((dst c-ptr) (src u64) (n usize)) -> i32 (attrs (link-name "cuMemcpyDtoH_v2"))
  (let ((fault i64 (call-leaf fault_code download-var)))
    (if (!= fault 0) (return fault))
    (return (call-leaf base_download dst src n))))

(def sync_or_fail ((stream c-ptr)) -> i32 (attrs (link-name "cuStreamSynchronize"))
  (let ((rc i64 (call-leaf base_sync stream)) (bad i64 (call-leaf first_bad sync-var)))
    (static-set! syncs (if (= bad 0) 0 (+ (static-get syncs) 1)))
    (return (if (and (> bad 0) (>= (static-get syncs) bad)) 999 rc))))

(def launch_or_fail ((f c-ptr) (gx u32) (gy u32) (gz u32) (bx u32) (by u32) (bz u32) (shared u32) (stream c-ptr) (params c-ptr)
                     (extra c-ptr)) -> i32 (attrs (link-name "cuLaunchKernel"))
  (let ((bad i64 (call-leaf first_bad launch-var)))
    (static-set! launches (if (= bad 0) 0 (+ (static-get launches) 1)))
    (if (and (> bad 0) (>= (static-get launches) bad)) (return 999))
    (return (call-leaf base_launch f gx gy gz bx by bz shared stream params extra))))
