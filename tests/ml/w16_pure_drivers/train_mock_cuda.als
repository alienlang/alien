;;; CUDA and cuBLASLt stand-in for the training engine, called by tests/ml/llm/engine_abi_drivers/train_driver.aln. It runs
;;; no kernel except the write of the FA3 probe. cuda_handles.als gives out tagged handles and device addresses and refuses
;;; stale ones, and driver_host.als holds the registry.

(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_memcpy "memcpy" ((dst i64) (src i64) (n i64)) -> i64)
(extern-leaf c_memset "memset" ((dst i64) (v i64) (n i64)) -> i64)

;; Handles and memory blocks of cuda_handles.als. The kinds of handles are listed there.
(extern-leaf cu_open ((out i64) (kind i64) (a i64) (b i64) (c i64)) -> i64)
(extern-leaf cu_check ((kind i64) (h i64)) -> i64)
(extern-leaf cu_close ((kind i64) (h i64)) -> i64)
(extern-leaf cu_close_owned ((kind i64) (owner i64)) -> i64)
(extern-leaf cu_word ((kind i64) (h i64) (i i64)) -> i64)
(extern-leaf cu_alloc ((out i64) (kind i64) (n i64) (backed i64)) -> i64)
(extern-leaf cu_free ((kind i64) (p i64)) -> i64)
(extern-leaf cu_span ((p i64) (n i64)) -> i64)
(extern-leaf cu_note ((a i64) (b i64) (c i64)) -> i64)

(const-bytes fa3_probe_name "k_fa3_sm90a_probe")

(static-i64 sm_major 8 :atomic)
(static-i64 fail_sync 0 :atomic)
(static-i64 fail_dtoh 0 :atomic)
(static-i64 pin4_rc 0 :atomic)
(static-i64 probe_rc 0 :atomic)
(static-i64 defer_dtoh 0 :atomic)
(static-i64 defer_htod 0 :atomic)
(static-i64 virtual_mode 0 :atomic)
(static-i64 live_slab 0 :atomic)
(static-i64 live_host 0 :atomic)
(static-i64 alloc_calls 0 :atomic)
(static-i64 launches 0 :atomic)
(static-i64 graphs 0 :atomic)
(static-i64 matmuls 0 :atomic)

;; Pending DMA is driven synchronously by the fault-injection test.
(static-i64 dtoh_dev 0)
(static-i64 dtoh_host 0)
(static-i64 dtoh_n 0)
(static-i64 dtoh_active 0)
(static-i64 dtoh_dev_freed 0)
(static-i64 dtoh_host_freed 0)
(static-i64 htod_dev 0)
(static-i64 htod_host 0)
(static-i64 htod_n 0)
(static-i64 htod_active 0)
(static-i64 htod_host_freed 0)
(static-i64 htod_caller_hits 0)
(static-i64 watch_lo 0)
(static-i64 watch_hi 0)

(static-i64 lay_bf16_small 0)
(static-i64 lay_bf16_large 0)
(static-i64 mm_bf16_small 0)
(static-i64 mm_bf16_large 0)
(static-i64 lay_fp8_small 0)
(static-i64 lay_fp8_large 0)
(static-i64 mm_fp8_small 0)
(static-i64 mm_fp8_large 0)

;; Recover raw CUDA C pointers without extending their allocation extents.
(def- addr64 ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- addr32 ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- addr8 ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))

;; Store exactly one native pointer or size_t.
(def- put64 ((p i64) (v i64)) -> i64
  (let-mv ((a (ptr u64 mut)) (z i64)) (call-leaf addr64 p)
    (ptr-put-u64! a z v)
    (return 0)))

;; Store exactly one CUDA int or f32 bit pattern.
(def- put32 ((p i64) (v i64)) -> i64
  (let-mv ((a (ptr u32 mut)) (z i64)) (call-leaf addr32 p)
    (ptr-put-u32! a z (bit-and v 0xffffffff))
    (return 0)))

;; Load exactly one native pointer or size_t.
(def- get64 ((p i64)) -> i64
  (let-mv ((a (ptr u64 mut)) (z i64)) (call-leaf addr64 p) (return (ptr-load-u64 a z))))

;; Read the first byte of the module path.
(def- get8 ((p i64)) -> i64
  (let-mv ((a (ptr u8 mut)) (z i64)) (call-leaf addr8 p) (return (ptr-load-u8 a z))))

;; Module 4 has its own injected error; an empty path creates no module.
(def h100_cu_pin_mod ((id i32) (p i64) (s i64)) -> i64
  (let ((rc i64 (static-atomic-load pin4_rc :seq-cst)))
    (return (cond
              ((and (= id 4) (< rc 0)) rc)
              ((or (= p 0) (= (call-leaf get8 p) 0)) 0)
              ((and (>= id 1) (<= id 4)) id)
              (else -1)))))

;; Compare the C name without reading beyond its first mismatch or terminator.
(def- is_fa3_probe ((fn i64)) -> i64
  (let ((i i64 0))
    (while (< i (len fa3_probe_name))
      (if (!= (call-leaf get8 (+ fn i)) (at fa3_probe_name i)) (return 0))
      (set! i (+ i 1)))
    (return (if (= (call-leaf get8 (+ fn i)) 0) 1 0))))

;; Run the FA3 probe write before recording the launch; other kernels are trace-only. The probe's first parameter is a
;; device address, read through the pointer to its cell.
(def h100_cu_launch ((token i64) (fn i64) (gx i32) (gy i32) (gz i32) (bx i32) (by i32) (bz i32)
                    (sm i32) (stream i64) (params i64)) -> i64
  (if (or (< token 1) (> token 4) (= fn 0) (= params 0) (!= (call-leaf on_stream stream) 0)) (return 400))
  (call-leaf cu_note (+ token (shl gx 32)) (+ gy (shl gz 32)) (+ bx (+ (shl by 16) (+ (shl bz 24) (shl sm 32)))))
  (if (= (call-leaf is_fa3_probe fn) 1)
    (let ((rc i64 (static-atomic-load probe_rc :seq-cst)))
      (if (< rc 0) (return rc))
      (let ((out i64 (call-leaf cu_span (call-leaf get64 (call-leaf get64 params)) 4)))
        (if (= out -1) (return 1))
        (call-leaf put32 out 1))))
  (static-atomic-xadd! launches 1 :seq-cst)
  (return 0))

;; Control-plane knobs are atomic, matching the original mock's test-thread ordering.
(def at_mock_set_sm ((v i32)) -> i64 (static-atomic-store! sm_major v :seq-cst) (return 0))
(def at_mock_fail_sync ((v i32)) -> i64 (static-atomic-store! fail_sync v :seq-cst) (return 0))
(def at_mock_fail_dtoh ((v i32)) -> i64 (static-atomic-store! fail_dtoh v :seq-cst) (return 0))
(def at_mock_pin4_rc ((v i32)) -> i64 (static-atomic-store! pin4_rc v :seq-cst) (return 0))
(def at_mock_probe_lrc ((v i32)) -> i64 (static-atomic-store! probe_rc v :seq-cst) (return 0))

;; Arm a fresh deferred DtoH transfer and clear its free observations.
(def at_mock_sync_after_dtoh ((on i32)) -> i64
  (let ((v i64 on))
    (static-atomic-store! defer_dtoh v :seq-cst)
    (if (!= v 0)
      (progn
        (static-set! dtoh_dev 0) (static-set! dtoh_host 0) (static-set! dtoh_n 0)
        (static-set! dtoh_active 0) (static-set! dtoh_dev_freed 0) (static-set! dtoh_host_freed 0)))
    (return 0)))

;; Arm a fresh deferred HtoD transfer and clear its free observations.
(def at_mock_sync_after_htod ((on i32)) -> i64
  (let ((v i64 on))
    (static-atomic-store! defer_htod v :seq-cst)
    (if (!= v 0)
      (progn
        (static-set! htod_dev 0) (static-set! htod_host 0) (static-set! htod_n 0)
        (static-set! htod_active 0) (static-set! htod_host_freed 0)))
    (return 0)))

;; Flag any asynchronous copy that still uses the caller's original source allocation.
(def at_mock_htod_watch ((p i64) (n i64)) -> i64
  (static-set! watch_lo p)
  (static-set! watch_hi (if (= p 0) 0 (+ p n)))
  (static-set! htod_caller_hits 0)
  (return 0))

;; Public observations used by the C caller and the direct cache-key oracle.
(def at_mock_htod_caller_hits () -> i64 (return (static-get htod_caller_hits)))
(def at_mock_htod_pend_active () -> i64 (return (static-get htod_active)))
(def at_mock_htod_pend_host () -> i64 (return (static-get htod_host)))
(def at_mock_htod_pend_host_freed () -> i64 (return (static-get htod_host_freed)))
(def at_mock_pend_dev () -> i64 (return (static-get dtoh_dev)))
(def at_mock_pend_host () -> i64 (return (static-get dtoh_host)))
(def at_mock_pend_active () -> i64 (return (static-get dtoh_active)))
(def at_mock_pend_dev_freed () -> i64 (return (static-get dtoh_dev_freed)))
(def at_mock_pend_host_freed () -> i64 (return (static-get dtoh_host_freed)))
(def at_mock_alloc_calls () -> i64 (return (static-atomic-load alloc_calls :seq-cst)))
(def at_mock_live_slab () -> i64 (return (static-atomic-load live_slab :seq-cst)))
(def at_mock_live_host () -> i64 (return (static-atomic-load live_host :seq-cst)))
(def at_mock_launches () -> i64 (return (static-atomic-load launches :seq-cst)))
(def at_mock_graphs () -> i64 (return (static-atomic-load graphs :seq-cst)))
(def at_mock_mm () -> i64 (return (static-atomic-load matmuls :seq-cst)))
(def at_mock_lay_saw_256 () -> i64 (return (static-get lay_bf16_small)))
(def at_mock_lay_saw_big () -> i64 (return (static-get lay_bf16_large)))
(def at_mock_mm_saw_256 () -> i64 (return (static-get mm_bf16_small)))
(def at_mock_mm_saw_big () -> i64 (return (static-get mm_bf16_large)))
(def at_mock_fp8_lay_256 () -> i64 (return (static-get lay_fp8_small)))
(def at_mock_fp8_lay_big () -> i64 (return (static-get lay_fp8_large)))
(def at_mock_fp8_mm_256 () -> i64 (return (static-get mm_fp8_small)))
(def at_mock_fp8_mm_big () -> i64 (return (static-get mm_fp8_large)))

;; Switch the huge-model allocation policy and reset all layout-key observations.
(def at_mock_set_virt_huge ((on i32)) -> i64
  (static-atomic-store! virtual_mode on :seq-cst)
  (static-set! lay_bf16_small 0) (static-set! lay_bf16_large 0)
  (static-set! mm_bf16_small 0) (static-set! mm_bf16_large 0)
  (static-set! lay_fp8_small 0) (static-set! lay_fp8_large 0)
  (static-set! mm_fp8_small 0) (static-set! mm_fp8_large 0)
  (return 0))

;; The linker binds __wrap_free here only for the engine, not for mock frees.
(def train_wrap_free ((p i64)) -> i64
  (if (!= p 0)
    (progn
      (if (= p (static-get dtoh_host)) (static-set! dtoh_host_freed (+ (static-get dtoh_host_freed) 1)))
      (if (= p (static-get htod_host)) (static-set! htod_host_freed (+ (static-get htod_host_freed) 1)))))
  (call-leaf c_free p)
  (return 0))

;; Device 0 and its primary context, which lives while someone retains it.
(static-buf context 8 :align 8)
(const-ptr-table context-cell ((static-addr context)))
(static-i64 retains 0)
(def cuinit ((flags i64)) -> i64 (return 0))
(def cudeviceget ((out i64) (ordinal i32)) -> i64
  (if (!= ordinal 0) (return 101))
  (return (call-leaf put32 out ordinal)))
(def cudevicegetattribute ((out i64) (attr i32) (dev i32)) -> i64
  (if (!= dev 0) (return 101))
  (return (call-leaf put32 out (cond ((= attr 75) (static-atomic-load sm_major :seq-cst)) ((= attr 76) 0) (else 108)))))
(def cudeviceprimaryctxretain ((out i64) (dev i32)) -> i64
  (if (!= dev 0) (return 101))
  (if (= (static-get retains) 0) (call-leaf cu_open (table-ref context-cell 0) 1 dev 0 0))
  (static-set! retains (+ (static-get retains) 1))
  (return (call-leaf put64 out (load-u64 context 0))))
(def cudeviceprimaryctxrelease_v2 ((dev i32)) -> i64
  (if (or (!= dev 0) (= (static-get retains) 0)) (return (call-leaf cu_check 1 0)))
  (static-set! retains (- (static-get retains) 1))
  (if (> (static-get retains) 0) (return 0))
  ;; The last release ends the context with its streams, events and graphs.
  (let ((ctx i64 (load-u64 context 0)) (kind i64 2))
    (while (<= kind 7)
      (call-leaf cu_close_owned kind ctx)
      (set! kind (+ kind 1)))
    (return (call-leaf cu_close 1 ctx))))
;; Contexts pushed and not popped yet, over all threads.
(static-i64 pushed 0 :atomic)
(def at_mock_pushed () -> i64 (return (static-atomic-load pushed)))
(def cuctxgetcurrent ((out i64)) -> i64 (return (call-leaf put64 out 0)))
(def cuctxpushcurrent_v2 ((ctx i64)) -> i64
  (let ((rc i64 (call-leaf cu_check 1 ctx)))
    (if (= rc 0) (static-atomic-xadd! pushed 1))
    (return rc)))
(def cuctxpopcurrent_v2 ((out i64)) -> i64
  (if (<= (static-atomic-xadd! pushed -1) 0) (return (call-leaf cu_check 1 0)))
  (return (call-leaf put64 out (load-u64 context 0))))

;; Each block is as large as the engine asks for. In virtual mode a giant slab gets an address but no memory: copies to it
;; do nothing, and copies from it give zeros.
(def cumemgetinfo_v2 ((free i64) (total i64)) -> i64
  (let ((n i64 (shl (if (!= (static-atomic-load virtual_mode :seq-cst) 0) 1024 80) 30)))
    (call-leaf put64 free n)
    (return (call-leaf put64 total n))))
(def cumemalloc_v2 ((out i64) (n i64)) -> i64
  (static-atomic-xadd! alloc_calls 1 :seq-cst)
  (let ((rc i64 (call-leaf cu_alloc out 1 n
                           (if (and (!= (static-atomic-load virtual_mode :seq-cst) 0) (u< 268435456 n)) 0 1))))
    (if (= rc 0) (static-atomic-xadd! live_slab 1 :seq-cst))
    (return rc)))
(def cumemfree_v2 ((p i64)) -> i64
  (if (= p (static-get dtoh_dev)) (static-set! dtoh_dev_freed (+ (static-get dtoh_dev_freed) 1)))
  (static-atomic-xadd! live_slab -1 :seq-cst)
  (return (call-leaf cu_free 1 p)))
(def cumemallochost_v2 ((out i64) (n i64)) -> i64
  (static-atomic-xadd! live_host 1 :seq-cst)
  (return (call-leaf cu_alloc out 2 n 1)))
(def cumemfreehost ((p i64)) -> i64
  (static-atomic-xadd! live_host -1 :seq-cst)
  (return (call-leaf cu_free 2 p)))

;; Status of a call on a stream: 0 is the default one.
(def- on_stream ((s i64)) -> i64 (return (if (= s 0) 0 (call-leaf cu_check 2 s))))
(def cumemsetd8_v2 ((p i64) (v i64) (n i64)) -> i64
  (let ((host i64 (call-leaf cu_span p n)))
    (if (= host -1) (return 1))
    (if (!= host 0) (call-leaf c_memset host (bit-and v 255) n))
    (return 0)))
(def cumemsetd8async ((p i64) (v i64) (n i64) (stream i64)) -> i64
  (if (!= (call-leaf on_stream stream) 0) (return 400))
  (return (call-leaf cumemsetd8_v2 p v n)))
;; Keep the watch observation separate from the raw DMA call.
(def- count_htod_caller ((src i64) (n i64)) -> i64
  (if (and (!= (static-get watch_lo) 0) (!= n 0)
           (u< (static-get watch_lo) (+ src n)) (u< src (static-get watch_hi)))
    (static-set! htod_caller_hits (+ (static-get htod_caller_hits) 1)))
  (return 0))
(def- copy_in ((dst i64) (src i64) (n i64)) -> i64
  (let ((host i64 (call-leaf cu_span dst n)))
    (if (or (= host -1) (= src 0)) (return 1))
    (if (!= host 0) (call-leaf c_memcpy host src n))
    (return 0)))
(def cumemcpyhtodasync_v2 ((dst i64) (src i64) (n i64) (stream i64)) -> i64
  (if (!= (call-leaf on_stream stream) 0) (return 400))
  (call-leaf count_htod_caller src n)
  (if (and (!= (static-atomic-load defer_htod :seq-cst) 0) (= (static-get htod_active) 0))
    (progn
      (static-set! htod_dev dst) (static-set! htod_host src) (static-set! htod_n n)
      (static-set! htod_active 1) (static-atomic-store! fail_sync 1 :seq-cst)
      (return 0)))
  (return (call-leaf copy_in dst src n)))
(def cumemcpydtoh_v2 ((dst i64) (src i64) (n i64)) -> i64
  (let ((host i64 (call-leaf cu_span src n)))
    (if (or (= host -1) (= dst 0)) (return 1))
    (if (= host 0) (call-leaf c_memset dst 0 n) (call-leaf c_memcpy dst host n))
    (return 0)))
(def cumemcpydtohasync_v2 ((dst i64) (src i64) (n i64) (stream i64)) -> i64
  (if (!= (static-atomic-load fail_dtoh :seq-cst) 0) (return 700))
  (if (!= (call-leaf on_stream stream) 0) (return 400))
  (if (!= (static-atomic-load defer_dtoh :seq-cst) 0)
    (progn
      (static-set! dtoh_dev src) (static-set! dtoh_host dst) (static-set! dtoh_n n)
      (static-set! dtoh_active 1) (static-atomic-store! fail_sync 1 :seq-cst)
      (return 0)))
  (return (call-leaf cumemcpydtoh_v2 dst src n)))

(def custreamcreate ((out i64) (flags i64)) -> i64 (return (call-leaf cu_open out 2 (load-u64 context 0) 0 0)))
(def custreamdestroy_v2 ((s i64)) -> i64 (return (call-leaf cu_close 2 s)))

;; Drain the pending DtoH transfer unless one of its endpoints was freed.
(def- drain_dtoh () -> i64
  (if (= (static-get dtoh_active) 0) (return 0))
  (if (or (!= (static-get dtoh_dev_freed) 0) (!= (static-get dtoh_host_freed) 0)) (return 700))
  (static-set! dtoh_active 0)
  (return (call-leaf cumemcpydtoh_v2 (static-get dtoh_host) (static-get dtoh_dev) (static-get dtoh_n))))

;; Drain the pending HtoD transfer unless the source was freed.
(def- drain_htod () -> i64
  (if (= (static-get htod_active) 0) (return 0))
  (if (!= (static-get htod_host_freed) 0) (return 700))
  (static-set! htod_active 0)
  (return (call-leaf copy_in (static-get htod_dev) (static-get htod_host) (static-get htod_n))))

;; Complete queued DMA in the original order, and only after successful sync.
(def custreamsynchronize ((s i64)) -> i64
  (if (!= (static-atomic-load fail_sync :seq-cst) 0) (return 700))
  (if (!= (call-leaf on_stream s) 0) (return 400))
  (if (!= (call-leaf drain_dtoh) 0) (return 700))
  (return (call-leaf drain_htod)))

;; Stream, event and graph accounting mirroring the engine's lifecycle calls. An event is recorded on a live stream.
(def- on_stream_and ((s i64) (kind i64) (h i64)) -> i64
  (if (!= (call-leaf on_stream s) 0) (return 400))
  (return (call-leaf cu_check kind h)))
(def custreamwaitevent ((s i64) (e i64) (flags i64)) -> i64 (return (call-leaf on_stream_and s 3 e)))
(def custreamiscapturing ((s i64) (out i64)) -> i64
  (if (!= (call-leaf on_stream s) 0) (return 400))
  (return (call-leaf put32 out 0)))
(def cueventcreate ((out i64) (flags i64)) -> i64 (return (call-leaf cu_open out 3 (load-u64 context 0) 0 0)))
(def cueventdestroy_v2 ((e i64)) -> i64 (return (call-leaf cu_close 3 e)))
(def cueventrecord ((e i64) (s i64)) -> i64 (return (call-leaf on_stream_and s 3 e)))
(def cueventsynchronize ((e i64)) -> i64 (return (call-leaf cu_check 3 e)))
(def cueventelapsedtime ((out i64) (a i64) (b i64)) -> i64
  (if (or (!= (call-leaf cu_check 3 a) 0) (!= (call-leaf cu_check 3 b) 0)) (return 400))
  (return (call-leaf put32 out 0x3fa00000)))
(def custreambegincapture_v2 ((s i64) (mode i64)) -> i64 (return (call-leaf cu_check 2 s)))
(def custreamendcapture ((s i64) (out i64)) -> i64
  (if (!= (call-leaf cu_check 2 s) 0) (return 400))
  (return (call-leaf cu_open out 6 (load-u64 context 0) 0 0)))
(def cugraphdestroy ((g i64)) -> i64 (return (call-leaf cu_close 6 g)))
(def cugraphinstantiatewithflags ((out i64) (g i64) (flags i64)) -> i64
  (if (!= (call-leaf cu_check 6 g) 0) (return 400))
  (static-atomic-xadd! graphs 1 :seq-cst)
  (return (call-leaf cu_open out 7 (load-u64 context 0) 0 0)))
(def cugraphupload ((g i64) (s i64)) -> i64 (return (call-leaf on_stream_and s 7 g)))
(def cugraphlaunch ((g i64) (s i64)) -> i64 (return (call-leaf on_stream_and s 7 g)))
(def cugraphexecdestroy ((g i64)) -> i64 (return (call-leaf cu_close 7 g)))

;; BLASLt descriptors are opaque except layout dimensions and type, which the oracle counts.
(def cublasltcreate ((out i64)) -> i64 (return (call-leaf cu_open out 8 0 0 0)))
(def cublasltdestroy ((h i64)) -> i64 (return (call-leaf cu_close 8 h)))
(def cublasltmatmuldesccreate ((out i64) (compute i64) (scale i64)) -> i64 (return (call-leaf cu_open out 9 0 0 0)))
(def cublasltmatmuldescsetattribute ((d i64) (attr i64) (buf i64) (n i64)) -> i64 (return (call-leaf cu_check 9 d)))
(def cublasltmatmuldescdestroy ((d i64)) -> i64 (return (call-leaf cu_close 9 d)))
(def cublasltmatmulpreferencecreate ((out i64)) -> i64 (return (call-leaf cu_open out 11 0 0 0)))
(def cublasltmatmulpreferencesetattribute ((p i64) (attr i64) (buf i64) (n i64)) -> i64 (return (call-leaf cu_check 11 p)))
(def cublasltmatmulpreferencedestroy ((p i64)) -> i64 (return (call-leaf cu_close 11 p)))
;; Status of a call with a library, a product and four layouts, one of which may be used twice.
(def- on_product ((h i64) (op i64) (a i64) (b i64) (c i64) (d i64)) -> i64
  (return (if (and (= (call-leaf cu_check 8 h) 0) (= (call-leaf cu_check 9 op) 0) (= (call-leaf cu_check 10 a) 0)
                   (= (call-leaf cu_check 10 b) 0) (= (call-leaf cu_check 10 c) 0) (= (call-leaf cu_check 10 d) 0)) 0 7)))
(def cublasltmatmulalgogetheuristic ((h i64) (op i64) (a i64) (b i64) (c i64) (d i64) (pref i64) (req i64)
                                    (res i64) (out i64)) -> i64
  (if (or (!= (call-leaf on_product h op a b c d) 0) (!= (call-leaf cu_check 11 pref) 0)) (return 7))
  (return (call-leaf put32 out 1)))
(def cublasltmatrixlayoutdestroy ((l i64)) -> i64 (return (call-leaf cu_close 10 l)))

;; Keep full-width dimensions for the cache-key non-collision cases (256 and 2^28+256).
(def cublasltmatrixlayoutcreate ((out i64) (dt i32) (rows i64) (cols i64) (ld i64)) -> i64
  (cond
    ((and (= dt 14) (or (= cols 1) (= cols 16)))
     (if (= rows 256) (static-set! lay_bf16_small (+ (static-get lay_bf16_small) 1)))
     (if (= rows 268435712) (static-set! lay_bf16_large (+ (static-get lay_bf16_large) 1))))
    ((and (= dt 28) (= rows 64))
     (if (= cols 256) (static-set! lay_fp8_small (+ (static-get lay_fp8_small) 1)))
     (if (= cols 268435712) (static-set! lay_fp8_large (+ (static-get lay_fp8_large) 1)))))
  (return (call-leaf cu_open out 10 rows cols dt)))

;; Count FP8 and BF16 matmuls by the output descriptor, not by guessed allocation size.
(def cublasltmatmul ((h i64) (op i64) (alpha i64) (a i64) (la i64) (b i64) (lb i64) (beta i64)
                    (c i64) (lc i64) (d i64) (ld i64) (algo i64) (ws i64) (wsb i64) (stream i64)) -> i64
  (if (or (!= (call-leaf on_product h op la lb lc ld) 0) (!= (call-leaf on_stream stream) 0)) (return 7))
  (let ((dt i64 (call-leaf cu_word 10 la 2)) (rows i64 (call-leaf cu_word 10 lc 0)) (cols i64 (call-leaf cu_word 10 lc 1)))
    (cond
      ((and (= dt 14) (or (= cols 1) (= cols 16)))
       (if (= rows 256) (static-set! mm_bf16_small (+ (static-get mm_bf16_small) 1)))
       (if (= rows 268435712) (static-set! mm_bf16_large (+ (static-get mm_bf16_large) 1))))
      ((and (= dt 28) (= cols 16))
       (if (= rows 256) (static-set! mm_fp8_small (+ (static-get mm_fp8_small) 1)))
       (if (= rows 268435712) (static-set! mm_fp8_large (+ (static-get mm_fp8_large) 1))))))
  (static-atomic-xadd! matmuls 1 :seq-cst)
  (return 0))
