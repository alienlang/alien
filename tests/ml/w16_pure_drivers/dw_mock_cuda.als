;;; CUDA driver stand-in for the DW engine, called by tests/ml/llm/engine_abi_drivers/dw_driver.aln. It runs no kernel: a
;;; launch succeeds and changes no memory. cuda_handles.als gives out tagged handles and device addresses and refuses stale
;;; ones, and driver_host.als holds the registry. The Gate-Z interposer is a library of its own.

(extern-leaf c_memcpy "memcpy" ((d i64) (s i64) (n i64)) -> i64)
(extern-leaf c_memset "memset" ((d i64) (v i64) (n i64)) -> i64)
(extern-leaf c_strstr "strstr" ((s i64) (pattern (slice u8) :borrowed)) -> i64)
;; Handles and memory blocks of cuda_handles.als. The kinds of handles are listed there.
(extern-leaf cu_open ((out i64) (kind i64) (a i64) (b i64) (c i64)) -> i64)
(extern-leaf cu_check ((kind i64) (h i64)) -> i64)
(extern-leaf cu_close ((kind i64) (h i64)) -> i64)
(extern-leaf cu_alloc ((out i64) (kind i64) (n i64) (backed i64)) -> i64)
(extern-leaf cu_free ((kind i64) (p i64)) -> i64)
(extern-leaf cu_span ((p i64) (n i64)) -> i64)
(extern-leaf cu_note ((a i64) (b i64) (c i64)) -> i64)
(extern-leaf cu_close_owned ((kind i64) (owner i64)) -> i64)

;; NUL-terminated .target sm_90a and .target sm_80 strings for libc strstr.
(static-data sm90 (array u8 15) (46 116 97 114 103 101 116 32 115 109 95 57 48 97 0) :ro)
(static-data sm80 (array u8 14) (46 116 97 114 103 101 116 32 115 109 95 56 48 0) :ro)

(static-i64 sm_major 8)
(static-i64 sm_optin 166912)
(static-i64 fail_event 0)
(static-i64 fail_sync 0)
(static-i64 fail_push 0)
(static-i64 fail_ctxsync 0)
(static-i64 fail_launch 0)
(static-i64 sync_calls 0)
(static-i64 freed_host 0)
(static-i64 launches 0)
(static-i64 mod_sm80 0)
(static-i64 mod_sm90 0)
(static-i64 mod_unloads 0)
(static-i64 dev_allocs 0)
(static-i64 dev_frees 0)

;; The output addresses denote a single native pointer or scalar, not a shared slab.
(def- addr64 ((p i64)) -> (values (ptr u64 mut) i64) (return (values p 0)))
(def- addr32 ((p i64)) -> (values (ptr u32 mut) i64) (return (values p 0)))
(def- put64 ((p i64) (v i64)) -> i64
  (let-mv ((a (ptr u64 mut)) (z i64)) (call-leaf addr64 p)
    (ptr-put-u64! a z v)
    (return 0)))
(def- get64 ((p i64)) -> i64
  (let-mv ((a (ptr u64 mut)) (z i64)) (call-leaf addr64 p) (return (ptr-load-u64 a z))))
(def- put32 ((p i64) (v i64)) -> i64
  (let-mv ((a (ptr u32 mut)) (z i64)) (call-leaf addr32 p)
    (ptr-put-u32! a z (bit-and v 0xffffffff))
    (return 0)))

;; Reset the observation window without replacing the registry or pthread primitives.
(def dw_mock_reset () -> i64
  (static-set! sm_major 8) (static-set! sm_optin 166912)
  (static-set! fail_event 0) (static-set! fail_sync 0) (static-set! fail_push 0)
  (static-set! fail_ctxsync 0) (static-set! fail_launch 0)
  (static-set! sync_calls 0) (static-set! freed_host 0) (static-set! launches 0)
  (static-set! mod_sm80 0) (static-set! mod_sm90 0) (static-set! mod_unloads 0)
  (static-set! dev_allocs 0) (static-set! dev_frees 0)
  (return 0))
(def dw_mock_set_sm ((major i32) (optin i32)) -> i64
  (static-set! sm_major major)
  (static-set! sm_optin optin)
  (return 0))
(def dw_mock_fail_ev_rec ((v i32)) -> i64 (static-set! fail_event v) (return 0))
(def dw_mock_fail_sync ((v i32)) -> i64 (static-set! fail_sync v) (return 0))
(def dw_mock_fail_push ((v i32)) -> i64 (static-set! fail_push v) (return 0))
(def dw_mock_fail_ctxsync ((v i32)) -> i64 (static-set! fail_ctxsync v) (return 0))
(def dw_mock_fail_launch ((v i32)) -> i64 (static-set! fail_launch v) (return 0))
(def dw_mock_sync_calls () -> i64 (return (static-get sync_calls)))
(def dw_mock_freed_host () -> i64 (return (static-get freed_host)))
(def dw_mock_launches () -> i64 (return (static-get launches)))
(def dw_mock_mod_sm80 () -> i64 (return (static-get mod_sm80)))
(def dw_mock_mod_sm90 () -> i64 (return (static-get mod_sm90)))
(def dw_mock_mod_unloads () -> i64 (return (static-get mod_unloads)))
(def dw_mock_dev_allocs () -> i64 (return (static-get dev_allocs)))
(def dw_mock_dev_frees () -> i64 (return (static-get dev_frees)))

;; The primary context of each of the two devices, which lives while someone retains it.
(static-buf contexts 16 :align 8)
(static-buf retains 16 :align 8)
;; Contexts pushed and not popped yet, over all threads.
(static-i64 pushed 0 :atomic)
(def dw_mock_pushed () -> i64 (return (static-atomic-load pushed)))

(def cuinit ((flags i64)) -> i64 (return 0))
(def cudevicegetcount ((out i64)) -> i64 (return (call-leaf put32 out 2)))
(def cudeviceget ((out i64) (ordinal i32)) -> i64
  (if (u>= ordinal 2) (return 101))
  (return (call-leaf put32 out ordinal)))
(def cudevicegetattribute ((out i64) (attr i32) (dev i32)) -> i64
  (if (u>= dev 2) (return 101))
  (return (call-leaf put32 out (cond ((= attr 75) (static-get sm_major)) ((= attr 16) 108) ((= attr 38) 41943040)
                                     ((= attr 97) (static-get sm_optin)) (else 0)))))
(def- context_cell ((dev i64)) -> i64 (return (+ (table-ref context-cells 0) (* 8 dev))))
(const-ptr-table context-cells ((static-addr contexts)))
(def cudeviceprimaryctxretain ((out i64) (dev i32)) -> i64
  (if (u>= dev 2) (return 101))
  (let ((n i64 (load-u64 retains (* 8 dev))))
    (if (= n 0) (call-leaf cu_open (call-leaf context_cell dev) 1 dev 0 0))
    (put-u64! retains (* 8 dev) (+ n 1))
    (return (call-leaf put64 out (load-u64 contexts (* 8 dev))))))
(def cudeviceprimaryctxrelease_v2 ((dev i32)) -> i64
  (if (u>= dev 2) (return 101))
  (let ((n i64 (load-u64 retains (* 8 dev))))
    (if (= n 0) (return (call-leaf cu_check 1 0)))
    (put-u64! retains (* 8 dev) (- n 1))
    (if (> n 1) (return 0))
    ;; The last release ends the context with its streams, events and modules.
    (let ((ctx i64 (load-u64 contexts (* 8 dev))) (kind i64 2))
      (while (<= kind 4)
        (call-leaf cu_close_owned kind ctx)
        (set! kind (+ kind 1)))
      (return (call-leaf cu_close 1 ctx)))))
(def cuctxpushcurrent_v2 ((ctx i64)) -> i64
  (if (!= (static-get fail_push) 0) (return 101))
  (let ((rc i64 (call-leaf cu_check 1 ctx)))
    (if (= rc 0) (static-atomic-xadd! pushed 1))
    (return rc)))
(def cuctxpopcurrent_v2 ((out i64)) -> i64
  (if (<= (static-atomic-xadd! pushed -1) 0) (return (call-leaf cu_check 1 0)))
  (return (call-leaf put64 out (load-u64 contexts 0))))
(def cuctxsynchronize () -> i64
  (return (if (= (static-get fail_ctxsync) 0) 0 700)))
(def cumemgetinfo_v2 ((avail i64) (total i64)) -> i64
  (call-leaf put64 avail 68719476736)
  (return (call-leaf put64 total 68719476736)))

;; Each block is as large as the engine asks for, so Memcheck and cu_span see an access past its end.
(def cumemalloc_v2 ((out i64) (n i64)) -> i64
  (static-set! dev_allocs (+ (static-get dev_allocs) 1))
  (return (call-leaf cu_alloc out 1 n 1)))
(def cumemfree_v2 ((p i64)) -> i64
  (static-set! dev_frees (+ (static-get dev_frees) 1))
  (return (call-leaf cu_free 1 p)))
(def cumemallochost_v2 ((out i64) (n i64)) -> i64 (return (call-leaf cu_alloc out 2 n 1)))
(def cumemfreehost ((p i64)) -> i64
  (static-set! freed_host (+ (static-get freed_host) 1))
  (return (call-leaf cu_free 2 p)))

;; Status of a call on a stream: 0 is the default one.
(def- on_stream ((s i64)) -> i64 (return (if (= s 0) 0 (call-leaf cu_check 2 s))))
(def cumemsetd8async ((d i64) (v i64) (n i64) (s i64)) -> i64
  (if (!= (call-leaf on_stream s) 0) (return 400))
  (let ((host i64 (call-leaf cu_span d n)))
    (if (= host -1) (return 1))
    (call-leaf c_memset host (bit-and v 255) n)
    (return 0)))
(def cumemcpyhtodasync_v2 ((d i64) (p i64) (n i64) (s i64)) -> i64
  (if (!= (call-leaf on_stream s) 0) (return 400))
  (let ((host i64 (call-leaf cu_span d n)))
    (if (or (= host -1) (= p 0)) (return 1))
    (call-leaf c_memcpy host p n)
    (return 0)))
(def cumemcpydtohasync_v2 ((p i64) (d i64) (n i64) (s i64)) -> i64
  (if (!= (call-leaf on_stream s) 0) (return 400))
  (let ((host i64 (call-leaf cu_span d n)))
    (if (or (= host -1) (= p 0)) (return 1))
    (call-leaf c_memcpy p host n)
    (return 0)))
(def cumemcpy2dasync_v2 ((params i64) (s i64)) -> i64 (return (call-leaf on_stream s)))

(def custreamcreate ((out i64) (flags i64)) -> i64 (return (call-leaf cu_open out 2 (load-u64 contexts 0) 0 0)))
(def custreamdestroy_v2 ((s i64)) -> i64 (return (call-leaf cu_close 2 s)))
(def custreamsynchronize ((s i64)) -> i64
  (static-set! sync_calls (+ (static-get sync_calls) 1))
  (if (!= (static-get fail_sync) 0) (return 700))
  (return (call-leaf on_stream s)))
(def custreamwaitevent ((s i64) (ev i64) (flags i64)) -> i64
  (if (!= (call-leaf on_stream s) 0) (return 400))
  (return (call-leaf cu_check 3 ev)))
(def cueventcreate ((out i64) (flags i64)) -> i64 (return (call-leaf cu_open out 3 (load-u64 contexts 0) 0 0)))
(def cueventdestroy_v2 ((e i64)) -> i64 (return (call-leaf cu_close 3 e)))
(def cueventrecord ((e i64) (s i64)) -> i64
  (if (!= (static-get fail_event) 0) (return 700))
  (if (!= (call-leaf on_stream s) 0) (return 400))
  (return (call-leaf cu_check 3 e)))
(def cueventelapsedtime ((out i64) (a i64) (b i64)) -> i64
  (if (or (!= (call-leaf cu_check 3 a) 0) (!= (call-leaf cu_check 3 b) 0)) (return 400))
  (return (call-leaf put32 out 0x3e800000)))

;; Counts the modules of each architecture for the mixed creation orders.
(def cumoduleloaddata ((out i64) (img i64)) -> i64
  (if (= img 0) (return 1))
  (cond
    ((!= (call-leaf c_strstr img sm90) 0) (static-set! mod_sm90 (+ (static-get mod_sm90) 1)))
    ((!= (call-leaf c_strstr img sm80) 0) (static-set! mod_sm80 (+ (static-get mod_sm80) 1)))
    (else (return 209)))
  (return (call-leaf cu_open out 4 (load-u64 contexts 0) 0 0)))
(def cumoduleunload ((m i64)) -> i64
  (static-set! mod_unloads (+ (static-get mod_unloads) 1))
  (call-leaf cu_close_owned 5 m)
  (return (call-leaf cu_close 4 m)))
(def cumodulegetfunction ((out i64) (m i64) (name i64)) -> i64
  (if (!= (call-leaf cu_check 4 m) 0) (return 400))
  (return (call-leaf cu_open out 5 m 0 0)))
(def culaunchkernel ((fn i64) (gx i32) (gy i32) (gz i32) (bx i32) (by i32) (bz i32) (shmem i32) (s i64) (params i64)
                     (extra i64)) -> i64
  (static-set! launches (+ (static-get launches) 1))
  (if (or (!= (call-leaf cu_check 5 fn) 0) (!= (call-leaf on_stream s) 0)) (return 400))
  (call-leaf cu_note (+ gx (shl gy 32)) (+ gz (shl bx 32)) (+ by (+ (shl bz 16) (shl shmem 32))))
  (return (if (or (= params 0) (= (call-leaf get64 params) 0)) 1 (static-get fail_launch))))
(def cuoccupancymaxactiveblockspermultiprocessor ((out i64) (fn i64) (bs i64) (shmem i64)) -> i64
  (if (!= (call-leaf cu_check 5 fn) 0) (return 400))
  (return (call-leaf put32 out 2)))
