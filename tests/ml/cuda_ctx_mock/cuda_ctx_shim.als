;;; tests/ml/cuda_ctx_mock/cuda_ctx_shim.als -- Context tracking over the mock CUDA driver ext/ml/mock_libcuda.c.
;;;
;;; cuda_ctx_mock_fixture.aln compiles the mock with its context-dependent entry points renamed to mock_impl_*, and links this
;;; module in front of them. As the real driver does, it keeps one current context per thread, and refuses a
;;; context-dependent call with CUDA_ERROR_INVALID_CONTEXT unless the primary context is bound on the calling thread. It counts
;;; the refused calls, and separately those made with a foreign context bound. It also counts how often the primary context is
;;; retained, for cuDevicePrimaryCtxGetState, and can fail the next binds of a context.
;;;
;;; Alien reads names without case, so each cu... leaf is lower case here and the linker gives it its exact C name.
;;; ctx_shim_selftest.aln checks every entry point.

(extern-leaf impl_retain "mock_impl_cuDevicePrimaryCtxRetain" ((out i64) (dev i64)) -> i64)
(extern-leaf impl_release "mock_impl_cuDevicePrimaryCtxRelease" ((dev i64)) -> i64)
(extern-leaf impl_set_current "mock_impl_cuCtxSetCurrent" ((ctx i64)) -> i64)
(extern-leaf impl_mem_alloc "mock_impl_cuMemAlloc_v2" ((out i64) (n i64)) -> i64)
(extern-leaf impl_mem_free "mock_impl_cuMemFree_v2" ((p i64)) -> i64)
(extern-leaf impl_htod "mock_impl_cuMemcpyHtoD_v2" ((dst i64) (src i64) (n i64)) -> i64)
(extern-leaf impl_dtoh "mock_impl_cuMemcpyDtoH_v2" ((dst i64) (src i64) (n i64)) -> i64)
(extern-leaf impl_stream_sync "mock_impl_cuStreamSynchronize" ((stream i64)) -> i64)
(extern-leaf impl_host_alloc "mock_impl_cuMemHostAlloc" ((out i64) (n i64) (flags i64)) -> i64)
(extern-leaf impl_host_free "mock_impl_cuMemFreeHost" ((p i64)) -> i64)
(extern-leaf c_key_create "pthread_key_create" ((out i64) (destroy i64)) -> i64)
(extern-leaf c_key_delete "pthread_key_delete" ((key i64)) -> i64)
(extern-leaf c_getspecific "pthread_getspecific" ((key i64)) -> i64)
(extern-leaf c_setspecific "pthread_setspecific" ((key i64) (v i64)) -> i64)
(extern-leaf c_malloc "malloc" ((n i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_abort "abort" () -> i64)

;; The pthread key of each thread's current context, plus 1. A shared library can't have thread-local Alien-S words.
(static-i64 key_plus_1 0 :atomic)
(static-i64 primary 0 :atomic)
(static-i64 primary_refs 0 :atomic)
(static-i64 unbound 0 :atomic)
(static-i64 foreign 0 :atomic)
(static-i64 fail_binds 0 :atomic)

;; The value of C int v, sign-extended. The upper half of its register is unspecified, so the status of every mock_impl_* call goes
;; through this before it is compared or returned.
(def- int32 ((v i64)) -> i64 (return (sar (shl v 32) 32)))
;; Typed views of an address.
(def- p64 ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- p32 ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- get64 ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf p64 a) (return (ptr-load-u64 p z))))
(def- put64 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf p64 a) (ptr-put-u64! p z v) (return 0)))
(def- put32 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf p32 a) (ptr-put-u32! p z v) (return 0)))

;; A new pthread key without a destructor. pthread_key_t has 4 bytes on Linux and 8 on Darwin.
(def- new_key () -> i64
  (let ((cell i64 (call-leaf c_malloc 8)) (k i64 0))
    (if (= cell 0) (call-leaf c_abort))
    (call-leaf put64 cell 0)
    (if (!= (call-leaf int32 (call-leaf c_key_create cell 0)) 0) (call-leaf c_abort))
    (set! k (call-leaf get64 cell))
    (call-leaf c_free cell)
    (return k)))
;; The key of the current context. The first caller makes it, and a thread that loses that race drops its own.
(def- current_key () -> i64
  (let ((k i64 (static-atomic-load key_plus_1)))
    (if (!= k 0) (return (- k 1)))
    (set! k (call-leaf new_key))
    (if (!= (static-atomic-cas! key_plus_1 0 (+ k 1)) 0) (call-leaf c_key_delete k))
    (return (- (static-atomic-load key_plus_1) 1))))
(def- current () -> i64 (return (call-leaf c_getspecific (call-leaf current_key))))

;; 1 when this thread has the primary context bound. Otherwise it counts the refused call and returns 0.
(def- bound () -> i64
  (let ((ctx i64 (call-leaf current)) (want i64 (static-atomic-load primary)))
    (if (and (!= ctx 0) (= ctx want)) (return 1))
    (static-atomic-xadd! unbound 1)
    (if (!= ctx 0) (static-atomic-xadd! foreign 1))
    (return 0)))

;; ---- Controls of the test suites ----

(def mock_unbound_calls () -> i64 (return (static-atomic-load unbound)))
(def mock_foreign_calls () -> i64 (return (static-atomic-load foreign)))
;; Makes the next n binds of a context fail.
(def mock_fail_ctx_set ((n i64)) -> i64 (static-atomic-store! fail_binds (call-leaf int32 n)) (return 0))

;; ---- Contexts ----

(def cudeviceprimaryctxretain ((out i64) (dev i64)) -> i64
  (let ((r i64 (call-leaf int32 (call-leaf impl_retain out dev))))
    (if (and (= r 0) (!= out 0))
      (progn (static-atomic-store! primary (call-leaf get64 out)) (static-atomic-xadd! primary_refs 1)))
    (return r)))

(def cudeviceprimaryctxrelease ((dev i64)) -> i64
  (if (> (static-atomic-load primary_refs) 0) (static-atomic-xadd! primary_refs -1))
  (return (call-leaf int32 (call-leaf impl_release dev))))
(def cudeviceprimaryctxrelease_v2 ((dev i64)) -> i64 (return (call-leaf cudeviceprimaryctxrelease dev)))

(def cudeviceprimaryctxgetstate ((dev i64) (flags i64) (active i64)) -> i64
  (if (!= flags 0) (call-leaf put32 flags 0))
  (if (!= active 0) (call-leaf put32 active (if (> (static-atomic-load primary_refs) 0) 1 0)))
  (return 0))

(def cuctxsetcurrent ((ctx i64)) -> i64
  (if (and (!= ctx 0) (> (static-atomic-load fail_binds) 0))
    (progn (static-atomic-xadd! fail_binds -1) (return 201)))
  (if (!= (call-leaf int32 (call-leaf c_setspecific (call-leaf current_key) ctx)) 0) (call-leaf c_abort))
  (return (call-leaf int32 (call-leaf impl_set_current ctx))))

(def cuctxgetcurrent ((out i64)) -> i64
  (if (= out 0) (return 1))
  (return (call-leaf put64 out (call-leaf current))))

;; ---- Calls that need the primary context ----

(def cumemalloc_v2 ((out i64) (n i64)) -> i64
  (return (if (= (call-leaf bound) 1) (call-leaf int32 (call-leaf impl_mem_alloc out n)) 201)))
(def cumemfree_v2 ((p i64)) -> i64
  (return (if (= (call-leaf bound) 1) (call-leaf int32 (call-leaf impl_mem_free p)) 201)))
(def cumemcpyhtod_v2 ((dst i64) (src i64) (n i64)) -> i64
  (return (if (= (call-leaf bound) 1) (call-leaf int32 (call-leaf impl_htod dst src n)) 201)))
(def cumemcpydtoh_v2 ((dst i64) (src i64) (n i64)) -> i64
  (return (if (= (call-leaf bound) 1) (call-leaf int32 (call-leaf impl_dtoh dst src n)) 201)))
(def custreamsynchronize ((stream i64)) -> i64
  (return (if (= (call-leaf bound) 1) (call-leaf int32 (call-leaf impl_stream_sync stream)) 201)))
(def cumemhostalloc ((out i64) (n i64) (flags i64)) -> i64
  (return (if (= (call-leaf bound) 1) (call-leaf int32 (call-leaf impl_host_alloc out n flags)) 201)))
(def cumemfreehost ((p i64)) -> i64
  (return (if (= (call-leaf bound) 1) (call-leaf int32 (call-leaf impl_host_free p)) 201)))
