;;; GPU-free mock for the training engine's CUDA and cuBLASLt imports.
;;; The C11 test caller still owns the ABI assertions and real pthread cancellation checks.

(extern-leaf c_calloc "calloc" ((n i64) (sz i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_memcpy "memcpy" ((dst i64) (src i64) (n i64)) -> i64)
(extern-leaf c_memset "memset" ((dst i64) (v i64) (n i64)) -> i64)

(const-bytes fa3_probe_name "k_fa3_sm90a_probe")

;; These are glibc's all-zero default mutex and condition variable initializers.
;; Reserve enough aligned storage for either of the Linux host architectures.
(static-buf reg_mu 64 :align 8)
(static-buf reg_cv 48 :align 8)
;; Keep the canary immediately after the 8 KiB registry so the caller can detect overruns.
(static-buf registry 8200 :align 8)
(const-ptr-table reg_addresses ((static-addr reg_mu) (static-addr reg_cv) (static-addr registry)))
(static-i64 reg_ready 0 :atomic)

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
(static-i64 virtual_lo 0)
(static-i64 virtual_hi 0)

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

;; Preserve the C int ABI even when a caller does not extend the register.
(def- signed32 ((n i64)) -> i64 (return (sar (shl n 32) 32)))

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

;; Initialize the guard on first access without ever overwriting a damaged guard.
(def- init_registry () -> i64
  (if (= (static-atomic-cas! reg_ready 0 1 :seq-cst) 0)
    (progn
      (put-u64! registry 8192 0xcafebabe12345678)
      (static-atomic-store! reg_ready 2 :seq-cst))
    (while (!= (static-atomic-load reg_ready :seq-cst) 2) (progn)))
  (return 0))

;; The engine and C caller share the registry and its pthread primitives.
(def h100_cu_reg_mu () -> i64 (return (table-ref reg_addresses 0)))
(def h100_cu_reg_cv () -> i64 (return (table-ref reg_addresses 1)))
(def h100_cu_reg_buf () -> i64
  (call-leaf init_registry)
  (return (table-ref reg_addresses 2)))

;; Expose the adjacent guard even before the engine requests the registry.
(def at_mock_reg_canary () -> i64
  (call-leaf init_registry)
  (return (load-u64 registry 8192)))

;; Let the C caller seed the slot rollover boundary.
(def at_mock_seed_slot0_gen ((gen i64)) -> i64
  (put-u32! registry 72 (bit-and gen 0xffffffff))
  (return 0))

;; Module 4 has its own injected error; an empty path creates no module.
(def h100_cu_pin_mod ((mid i64) (p i64) (s i64)) -> i64
  (let ((id i64 (call-leaf signed32 mid)) (rc i64 (static-atomic-load pin4_rc :seq-cst)))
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

;; Run the FA3 probe write before recording the launch; other kernels are trace-only.
(def h100_cu_launch ((token i64) (fn i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64)
                    (sm i64) (stream i64) (params i64)) -> i64
  (if (and (!= fn 0) (= (call-leaf is_fa3_probe fn) 1))
    (let ((rc i64 (static-atomic-load probe_rc :seq-cst)))
      (if (< rc 0) (return rc))
      (if (!= params 0)
        (let ((out i64 (call-leaf get64 (call-leaf get64 params))))
          (if (!= out 0) (call-leaf put32 out 1))))))
  (static-atomic-xadd! launches 1 :seq-cst)
  (return 0))

;; Control-plane knobs are atomic, matching the original mock's test-thread ordering.
(def at_mock_set_sm ((v i64)) -> i64 (static-atomic-store! sm_major (call-leaf signed32 v) :seq-cst) (return 0))
(def at_mock_fail_sync ((v i64)) -> i64 (static-atomic-store! fail_sync (call-leaf signed32 v) :seq-cst) (return 0))
(def at_mock_fail_dtoh ((v i64)) -> i64 (static-atomic-store! fail_dtoh (call-leaf signed32 v) :seq-cst) (return 0))
(def at_mock_pin4_rc ((v i64)) -> i64 (static-atomic-store! pin4_rc (call-leaf signed32 v) :seq-cst) (return 0))
(def at_mock_probe_lrc ((v i64)) -> i64 (static-atomic-store! probe_rc (call-leaf signed32 v) :seq-cst) (return 0))

;; Arm a fresh deferred DtoH transfer and clear its free observations.
(def at_mock_sync_after_dtoh ((on i64)) -> i64
  (let ((v i64 (call-leaf signed32 on)))
    (static-atomic-store! defer_dtoh v :seq-cst)
    (if (!= v 0)
      (progn
        (static-set! dtoh_dev 0) (static-set! dtoh_host 0) (static-set! dtoh_n 0)
        (static-set! dtoh_active 0) (static-set! dtoh_dev_freed 0) (static-set! dtoh_host_freed 0)))
    (return 0)))

;; Arm a fresh deferred HtoD transfer and clear its free observations.
(def at_mock_sync_after_htod ((on i64)) -> i64
  (let ((v i64 (call-leaf signed32 on)))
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
(def at_mock_set_virt_huge ((on i64)) -> i64
  (static-atomic-store! virtual_mode (call-leaf signed32 on) :seq-cst)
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

;; Inert context/device controls with the same synthetic values as the real caller expects.
(def cuinit ((flags i64)) -> i64 (return 0))
(def cudeviceget ((out i64) (ordinal i64)) -> i64 (return (call-leaf put32 out ordinal)))
(def cudevicegetattribute ((out i64) (attr i64) (dev i64)) -> i64
  (let ((a i64 (call-leaf signed32 attr)))
    (return (call-leaf put32 out (cond ((= a 75) (static-atomic-load sm_major :seq-cst)) ((= a 76) 0) (else 108))))))
(def cudeviceprimaryctxretain ((out i64) (dev i64)) -> i64 (return (call-leaf put64 out 0x2000)))
(def cudeviceprimaryctxrelease_v2 ((dev i64)) -> i64 (return 0))
(def cuctxgetcurrent ((out i64)) -> i64 (return (call-leaf put64 out 0)))
(def cuctxpushcurrent_v2 ((p i64)) -> i64 (return 0))
(def cuctxpopcurrent_v2 ((out i64)) -> i64 (return (call-leaf put64 out 0)))

;; A synthetic giant slab stands in for an allocation too large for a CPU test.
(def- virtual_addr ((p i64)) -> i64
  (let ((lo i64 (static-get virtual_lo)))
    (return (if (and (!= lo 0) (not (u< p lo)) (u< p (static-get virtual_hi))) 1 0))))
(def cumemgetinfo_v2 ((free i64) (total i64)) -> i64
  (let ((n i64 (shl (if (!= (static-atomic-load virtual_mode :seq-cst) 0) 1024 80) 30)))
    (call-leaf put64 free n)
    (return (call-leaf put64 total n))))
(def cumemalloc_v2 ((out i64) (n i64)) -> i64
  (static-atomic-xadd! alloc_calls 1 :seq-cst)
  (let ((p i64 0))
    (if (and (!= (static-atomic-load virtual_mode :seq-cst) 0) (u< 268435456 n))
      (progn (set! p 0x4000000000) (static-set! virtual_lo p) (static-set! virtual_hi (+ p n)))
      (set! p (call-leaf c_calloc 1 (if (= n 0) 16 n))))
    (call-leaf put64 out p)
    (static-atomic-xadd! live_slab 1 :seq-cst)
    (return 0)))
(def cumemfree_v2 ((p i64)) -> i64
  (if (!= p 0)
    (progn
      (if (= p (static-get dtoh_dev)) (static-set! dtoh_dev_freed (+ (static-get dtoh_dev_freed) 1)))
      (static-atomic-xadd! live_slab -1 :seq-cst)
      (if (= p (static-get virtual_lo))
        (progn (static-set! virtual_lo 0) (static-set! virtual_hi 0))
        (call-leaf c_free p))))
  (return 0))
(def cumemallochost_v2 ((out i64) (n i64)) -> i64
  (call-leaf put64 out (call-leaf c_calloc 1 (if (= n 0) 16 n)))
  (static-atomic-xadd! live_host 1 :seq-cst)
  (return 0))
(def cumemfreehost ((p i64)) -> i64
  (if (!= p 0) (progn (static-atomic-xadd! live_host -1 :seq-cst) (call-leaf c_free p)))
  (return 0))

;; Virtual slab addresses are never dereferenced.
(def cumemsetd8_v2 ((p i64) (v i64) (n i64)) -> i64
  (if (= (call-leaf virtual_addr p) 0) (call-leaf c_memset p (bit-and v 255) n))
  (return 0))
(def cumemsetd8async ((p i64) (v i64) (n i64) (stream i64)) -> i64
  (return (call-leaf cumemsetd8_v2 p v n)))
;; Keep the watch observation separate from the raw DMA call.
(def- count_htod_caller ((src i64) (n i64)) -> i64
  (if (and (!= (static-get watch_lo) 0) (!= n 0)
           (u< (static-get watch_lo) (+ src n)) (u< src (static-get watch_hi)))
    (static-set! htod_caller_hits (+ (static-get htod_caller_hits) 1)))
  (return 0))
(def cumemcpyhtodasync_v2 ((dst i64) (src i64) (n i64) (stream i64)) -> i64
  (call-leaf count_htod_caller src n)
  (if (and (!= (static-atomic-load defer_htod :seq-cst) 0) (= (static-get htod_active) 0))
    (progn
      (static-set! htod_dev dst) (static-set! htod_host src) (static-set! htod_n n)
      (static-set! htod_active 1) (static-atomic-store! fail_sync 1 :seq-cst)
      (return 0)))
  (if (= (call-leaf virtual_addr dst) 0) (call-leaf c_memcpy dst src n))
  (return 0))
(def cumemcpydtoh_v2 ((dst i64) (src i64) (n i64)) -> i64
  (if (= (call-leaf virtual_addr src) 1) (call-leaf c_memset dst 0 n) (call-leaf c_memcpy dst src n))
  (return 0))
(def cumemcpydtohasync_v2 ((dst i64) (src i64) (n i64) (stream i64)) -> i64
  (if (!= (static-atomic-load fail_dtoh :seq-cst) 0) (return 700))
  (if (!= (static-atomic-load defer_dtoh :seq-cst) 0)
    (progn
      (static-set! dtoh_dev src) (static-set! dtoh_host dst) (static-set! dtoh_n n)
      (static-set! dtoh_active 1) (static-atomic-store! fail_sync 1 :seq-cst)
      (return 0)))
  (return (call-leaf cumemcpydtoh_v2 dst src n)))

;; Each opaque stream/event/graph/descriptor token owns an independent allocation.
(def- new_token ((out i64)) -> i64 (return (call-leaf put64 out (call-leaf c_calloc 1 8))))
(def- drop_token ((p i64)) -> i64 (call-leaf c_free p) (return 0))
(def custreamcreate ((out i64) (flags i64)) -> i64 (return (call-leaf new_token out)))
(def custreamdestroy_v2 ((s i64)) -> i64 (return (call-leaf drop_token s)))

;; Drain the pending DtoH transfer unless one of its endpoints was freed.
(def- drain_dtoh () -> i64
  (if (= (static-get dtoh_active) 0) (return 0))
  (if (or (!= (static-get dtoh_dev_freed) 0) (!= (static-get dtoh_host_freed) 0)) (return 700))
  (call-leaf c_memcpy (static-get dtoh_host) (static-get dtoh_dev) (static-get dtoh_n))
  (static-set! dtoh_active 0)
  (return 0))

;; Drain the pending HtoD transfer unless the source was freed; a virtual destination is inert.
(def- drain_htod () -> i64
  (if (= (static-get htod_active) 0) (return 0))
  (if (!= (static-get htod_host_freed) 0) (return 700))
  (if (= (call-leaf virtual_addr (static-get htod_dev)) 0)
    (call-leaf c_memcpy (static-get htod_dev) (static-get htod_host) (static-get htod_n)))
  (static-set! htod_active 0)
  (return 0))

;; Complete queued DMA in the original order, and only after successful sync.
(def custreamsynchronize ((s i64)) -> i64
  (if (!= (static-atomic-load fail_sync :seq-cst) 0) (return 700))
  (if (!= (call-leaf drain_dtoh) 0) (return 700))
  (return (call-leaf drain_htod)))

;; Stream, event and graph accounting mirroring the engine's lifecycle calls.
(def custreamwaitevent ((s i64) (e i64) (flags i64)) -> i64 (return 0))
(def custreamiscapturing ((s i64) (out i64)) -> i64 (return (call-leaf put32 out 0)))
(def cueventcreate ((out i64) (flags i64)) -> i64 (return (call-leaf new_token out)))
(def cueventdestroy_v2 ((e i64)) -> i64 (return (call-leaf drop_token e)))
(def cueventrecord ((e i64) (s i64)) -> i64 (return 0))
(def cueventsynchronize ((e i64)) -> i64 (return 0))
(def cueventelapsedtime ((out i64) (a i64) (b i64)) -> i64 (return (call-leaf put32 out 0x3fa00000)))
(def custreambegincapture_v2 ((s i64) (mode i64)) -> i64 (return 0))
(def custreamendcapture ((s i64) (out i64)) -> i64 (return (call-leaf new_token out)))
(def cugraphdestroy ((g i64)) -> i64 (return (call-leaf drop_token g)))
(def cugraphinstantiatewithflags ((out i64) (g i64) (flags i64)) -> i64
  (call-leaf new_token out)
  (static-atomic-xadd! graphs 1 :seq-cst)
  (return 0))
(def cugraphupload ((g i64) (s i64)) -> i64 (return 0))
(def cugraphlaunch ((g i64) (s i64)) -> i64 (return 0))
(def cugraphexecdestroy ((g i64)) -> i64 (return (call-leaf drop_token g)))

;; BLASLt descriptors are opaque except layout dimensions and type, which the oracle counts.
(def cublasltcreate ((out i64)) -> i64 (return (call-leaf new_token out)))
(def cublasltdestroy ((h i64)) -> i64 (return (call-leaf drop_token h)))
(def cublasltmatmuldesccreate ((out i64) (compute i64) (scale i64)) -> i64 (return (call-leaf new_token out)))
(def cublasltmatmuldescsetattribute ((d i64) (attr i64) (buf i64) (n i64)) -> i64 (return 0))
(def cublasltmatmuldescdestroy ((d i64)) -> i64 (return (call-leaf drop_token d)))
(def cublasltmatmulpreferencecreate ((out i64)) -> i64 (return (call-leaf new_token out)))
(def cublasltmatmulpreferencesetattribute ((p i64) (attr i64) (buf i64) (n i64)) -> i64 (return 0))
(def cublasltmatmulpreferencedestroy ((p i64)) -> i64 (return (call-leaf drop_token p)))
(def cublasltmatmulalgogetheuristic ((h i64) (op i64) (a i64) (b i64) (c i64) (d i64) (pref i64) (req i64)
                                    (res i64) (out i64)) -> i64
  (return (call-leaf put32 out 1)))
(def cublasltmatrixlayoutdestroy ((l i64)) -> i64 (return (call-leaf drop_token l)))

;; Keep full-width dimensions for the cache-key non-collision cases (256 and 2^28+256).
(def cublasltmatrixlayoutcreate ((out i64) (dtype i64) (rows i64) (cols i64) (ld i64)) -> i64
  (let ((p i64 (call-leaf c_calloc 1 32)) (dt i64 (call-leaf signed32 dtype)))
    (call-leaf put64 p rows)
    (call-leaf put64 (+ p 8) cols)
    (call-leaf put64 (+ p 16) ld)
    (call-leaf put32 (+ p 24) dt)
    (call-leaf put64 out p)
    (cond
      ((and (= dt 14) (or (= cols 1) (= cols 16)))
       (if (= rows 256) (static-set! lay_bf16_small (+ (static-get lay_bf16_small) 1)))
       (if (= rows 268435712) (static-set! lay_bf16_large (+ (static-get lay_bf16_large) 1))))
      ((and (= dt 28) (= rows 64))
       (if (= cols 256) (static-set! lay_fp8_small (+ (static-get lay_fp8_small) 1)))
       (if (= cols 268435712) (static-set! lay_fp8_large (+ (static-get lay_fp8_large) 1)))))
    (return 0)))

;; Count FP8 and BF16 matmuls by the output descriptor, not by guessed allocation size.
(def cublasltmatmul ((h i64) (op i64) (alpha i64) (a i64) (la i64) (b i64) (lb i64) (beta i64)
                    (c i64) (lc i64) (d i64) (ld i64) (algo i64) (ws i64) (wsb i64) (stream i64)) -> i64
  (if (and (!= la 0) (!= lc 0))
    (let ((dt i64 (bit-and (call-leaf get64 (+ la 24)) 0xffffffff))
          (rows i64 (call-leaf get64 lc)) (cols i64 (call-leaf get64 (+ lc 8))))
      (cond
        ((and (= dt 14) (or (= cols 1) (= cols 16)))
         (if (= rows 256) (static-set! mm_bf16_small (+ (static-get mm_bf16_small) 1)))
         (if (= rows 268435712) (static-set! mm_bf16_large (+ (static-get mm_bf16_large) 1))))
        ((and (= dt 28) (= cols 16))
         (if (= rows 256) (static-set! mm_fp8_small (+ (static-get mm_fp8_small) 1)))
         (if (= rows 268435712) (static-set! mm_fp8_large (+ (static-get mm_fp8_large) 1)))))))
  (static-atomic-xadd! matmuls 1 :seq-cst)
  (return 0))
