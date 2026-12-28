;;; tests/ml/llm/serve_abi_driver/harness.als -- Helpers shared by the scenarios: context checks, engine makers, decode and
;;; speculative steps, token walks, timing and heap use.
;;;
;;; Failure kinds of as_mock_inject and as_mock_inject_skip are listed in ../mock_libcuda/state.als.

(extern-leaf c_mprotect "mprotect" ((p c-ptr) (n usize) (prot i64)) -> i64)
(extern-leaf c_mmap "mmap" ((p c-ptr) (n usize) (prot i64) (flags i64) (fd i64) (off i64)) -> u64)
(extern-leaf c_munmap "munmap" ((p c-ptr) (n usize)) -> i64)
(extern-leaf c_page_size "getpagesize" () -> i64)
(extern-leaf c_pow "pow" ((x f64) (y f64)) -> f64)
(extern-leaf c_thread "pthread_create" ((th c-ptr) (attr c-ptr) (body c-ptr) (arg c-ptr)) -> i64)
(extern-leaf c_join "pthread_join" ((th i64) (result c-ptr)) -> i64)
(extern-leaf c_dlopen "dlopen" ((name c-ptr) (flags i64)) -> u64)
;; mallinfo2 with the address of its result as an argument. The link step supplies it.
(extern-leaf c_heap_info "w_mallinfo2" ((out c-ptr)) -> i64)
;; ../pure_drivers/heap_ledger.als
(extern-leaf drv_heap_start () -> i64)
(extern-leaf drv_heap_size ((i i64)) -> i64)
(extern-leaf drv_heap_live ((i i64)) -> i64)

;; Private zeroed mapping of n bytes, or -1.
(def- map_private ((n i64)) -> c-ptr (return (call-leaf c_mmap 0 n 3 (call-leaf map_private_anon) -1 0)))
;; 64-bit word at p + off, for engine records that have no public layout.
(def- field ((p c-ptr) (off i64)) -> i64 (return (call-leaf i64_at (+ p off) 0)))
;; Bytes that malloc has handed out and not got back.
(def- heap_used () -> i64
  (let* ((p c-ptr (call-leaf c_malloc 80)) (n i64 0))
    (call-leaf c_heap_info p)
    (set! n (call-leaf i64_at p 7))
    (call-leaf c_free p)
    (return n)))

;; Limit in seconds for a compile that takes less than a millisecond: 10 ms, or 1 s under Memcheck.
(def- short_limit () -> f64 (return (if (= (call-leaf drv_cell 4) 1) 1.0 0.01)))

;; ---- The caller's CUDA context ----

;; Current context of this thread. The cell starts as -1, which is no context, so a query that never writes it can't pass
;; for one that found none.
(def- current () -> i64
  (let* ((p c-ptr (call-leaf c_malloc 8)) (v i64 0))
    (call-leaf put64 p 0 -1)
    (call-leaf cuctxgetcurrent p)
    (set! v (call-leaf i64_at p 0))
    (call-leaf c_free p)
    (return v)))
;; Make a context that no engine owns current.
(def- foreign () -> i64 (return (call-leaf cuctxsetcurrent (call-leaf foreign_ctx))))
;; Check that a call left the context of `foreign` current, clear it and return the call's result. `enter` only orders the
;; two calls: a ctx.* leaf writes (restored "call" (foreign) (call ...)).
(def- restored ((what (slice u8)) (enter i64) (result i64)) -> i64
  (let ((ok i64 (if (= (call-leaf current) (call-leaf foreign_ctx)) 1 0)))
    (if (= ok 0)
      (progn
        (call-leaf say0 2 what)
        (call-leaf say0 2 (bytes ": "))))
    (call-leaf chk (bytes "the caller's CUDA context must be preserved") ok)
    (call-leaf cuctxsetcurrent 0)
    (return result)))
;; The same for a float result.
(def- restored_f32 ((what (slice u8)) (enter i64) (result f32)) -> f32
  (call-leaf restored what enter 0)
  (return result))

;; ---- Engines ----

;; Whether every device and host buffer, stream, event, graph and context reference is gone.
(def- leakfree () -> i64
  (return (if (and (= (call-leaf as_mock_live_dev) 0) (= (call-leaf as_mock_live_host) 0) (= (call-leaf as_mock_ctx_ref 0) 0)
                   (= (call-leaf as_mock_ctx_ref 1) 0) (= (call-leaf as_mock_mem_used) 0) (= (call-leaf as_mock_live_streams) 0)
                   (= (call-leaf as_mock_live_events) 0) (= (call-leaf as_mock_live_graphs) 0)
                   (= (call-leaf as_mock_live_gexecs) 0))
              1 0)))
;; The same without a recorded violation.
(def- clean () -> i64 (return (if (and (= (call-leaf leakfree) 1) (= (call-leaf as_mock_violations) 0)) 1 0)))
;; Bytes that the process quarantine holds.
(def- quarantined () -> i64 (return (call-leaf as_engine_gpu_mem_used 0)))
;; Whether the live device bytes are those of engine h and the quarantine, which holds q bytes.
(def- owned ((h i64) (q i64)) -> i64
  (return (if (and (= (call-leaf as_mock_mem_used) (+ (call-leaf as_ffi_gpu_mem_used h) (call-leaf quarantined)))
                   (= (call-leaf quarantined) q))
              1 0)))
;; Whether the live device bytes are those of engine a and the quarantine.
(def- owned1 ((a i64)) -> i64
  (return (if (= (call-leaf as_mock_mem_used) (+ (call-leaf as_ffi_gpu_mem_used a) (call-leaf quarantined))) 1 0)))
;; The same for two engines.
(def- owned2 ((a i64) (b i64)) -> i64
  (return (if (= (call-leaf as_mock_mem_used)
                 (+ (+ (call-leaf as_ffi_gpu_mem_used a) (call-leaf as_ffi_gpu_mem_used b)) (call-leaf quarantined)))
            1 0)))
;; Start a persisting L2 case: window attribute `window`, 32 MiB of L2, and the caller's limit.
(def- l2_set ((window i64) (limit i64)) -> i64
  (call-leaf as_mock_reset_counts)
  (call-leaf as_mock_set_l2_attr 33554432 window)
  (return (call-leaf as_mock_set_l2_limit limit)))

;; Create engines with a foreign context current: from the structured, the flat and the tensor-parallel entry point.
(def- mk_e ((dir c-ptr) (blocks i64) (graphs i64) (info c-ptr)) -> c-ptr
  (return (call-leaf restored (bytes "as_engine_create") (call-leaf foreign) (call-leaf as_engine_create dir 0.9 blocks graphs info))))
(def- mk_h ((dir c-ptr) (blocks i64)) -> i64
  (return (call-leaf restored (bytes "as_ffi_create") (call-leaf foreign) (call-leaf as_ffi_create dir 900 blocks 0))))
(def- create_tp ((devices (slice u8)) (dir c-ptr) (util i64) (blocks i64) (graphs i64) (ranks i64) (transport i64)
                 (overlap i64)) -> i64
  (let* ((csv c-ptr (call-leaf z devices)) (h i64 (call-leaf as_ffi_create_tp dir util blocks graphs ranks transport overlap csv)))
    (call-leaf release_last)
    (return h)))
(def- mk_tp ((devices (slice u8)) (dir c-ptr) (blocks i64) (graphs i64) (ranks i64) (transport i64) (overlap i64)) -> i64
  (return (call-leaf restored (bytes "as_ffi_create_tp") (call-leaf foreign) (call-leaf create_tp devices dir 900 blocks graphs ranks transport overlap))))
;; Destroy an engine with a foreign context current.
(def- destroy_e ((e c-ptr)) -> i64
  (return (call-leaf restored (bytes "as_engine_destroy") (call-leaf foreign) (call-leaf as_engine_destroy e))))
;; Create an engine from the structured entry point. *ok tells whether the foreign context came back.
(def- try_create ((dir c-ptr) (info c-ptr) (ok c-ptr)) -> c-ptr
  (call-leaf foreign)
  (let ((e c-ptr (call-leaf as_engine_create dir 0.9 8 0 info)))
    (call-leaf put32 ok 0 (if (= (call-leaf current) (call-leaf foreign_ctx)) 1 0))
    (call-leaf cuctxsetcurrent 0)
    (return e)))

;; ---- Schemas and tokens ----

;; Compile the schema s.
(def- compile_lit ((s (slice u8)) (h i64)) -> i64
  (let* ((q c-ptr (call-leaf z s)) (sid i64 (call-leaf as_ffi_compile_fsm h q)))
    (call-leaf release_last)
    (return sid)))
;; Compile and release the schema s. Returns its id, or the error.
(def- compile_rel ((s (slice u8)) (h i64)) -> i64
  (let ((sid i64 (call-leaf compile_lit s h)))
    (if (>= sid 0) (call-leaf as_ffi_fsm_release h sid))
    (return sid)))
;; State after the tokens in the text s, or the first error.
(def- walk ((s (slice u8)) (h i64) (sid i64)) -> i64
  (let* ((q c-ptr (call-leaf z s)) (state i64 (call-leaf as_ffi_fsm_start_state h sid)))
    (while (and (!= (call-leaf u8_at q 0) 0) (>= state 0))
      (set! state (call-leaf as_ffi_fsm_advance_host h sid state (call-leaf entry_int q)))
      (set! q (call-leaf next_entry q)))
    (call-leaf release_last)
    (return state)))
;; Whether schema sid takes these tokens and then the end token 254.
(def- takes ((s (slice u8)) (h i64) (sid i64)) -> i64
  (let ((state i64 (call-leaf walk s h sid)))
    (if (< state 0) (return 0))
    (return (if (= (call-leaf as_ffi_fsm_advance_host h sid state 254) -2) 1 0))))
;; Whether these tokens lead to the dead state.
(def- dies_on ((s (slice u8)) (h i64) (sid i64)) -> i64 (return (if (= (call-leaf walk s h sid) -1) 1 0)))
;; Whether schema sid takes the bytes of s as single-byte tokens and then the end token.
(def- acc_lit ((s (slice u8)) (h i64) (sid i64)) -> i64
  (let* ((q c-ptr (call-leaf z s)) (state i64 (call-leaf as_ffi_fsm_start_state h sid)))
    (while (and (!= (call-leaf u8_at q 0) 0) (>= state 0))
      (set! state (call-leaf as_ffi_fsm_advance_host h sid state (call-leaf u8_at q 0)))
      (set! q (+ q 1)))
    (if (>= state 0) (set! state (call-leaf as_ffi_fsm_advance_host h sid state 254)))
    (call-leaf release_last)
    (return (if (= state -2) 1 0))))

;; First logit of a row, or -1 if it can't be read. The mock stamps each row with its submission and row number.
(def- stamp_of ((e c-ptr) (row i64)) -> f32
  (let* ((m i64 (call-leaf mark)) (p c-ptr (call-leaf raw 32)) (v f32 -1.0))
    (if (= (call-leaf int (call-leaf as_engine_copy_logits_fp32 e row p 8)) 0) (set! v (call-leaf f32_at p 0)))
    (call-leaf release m)
    (return v)))
(def- stamp_want ((gen i64) (row i64)) -> f32 (return (i64->f32 (+ (+ (* (bit-and gen 63) 4) row) 1))))

;; ---- A thread that never had a CUDA context ----

;; One decode step and a refused compile on a new engine for the model directory. Returns 1 if every call succeeded and
;; left the thread without a context.
(def- fresh_calls ((dir c-ptr)) -> i64
  (let ((info c-ptr (call-leaf c_malloc (call-leaf size.AsModelInfo))) (schema c-ptr (call-leaf c_malloc 15)) (e c-ptr 0))
    (call-leaf c_memset info 0 (call-leaf size.AsModelInfo))
    (call-leaf put8 schema (call-leaf put_lit schema (bytes "{\"const\":true}")) 0)
    (if (!= (call-leaf current) 0) (return 0))
    (set! e (call-leaf as_engine_create dir 0.9 8 0 info))
    (if (or (= e 0) (!= (call-leaf current) 0)) (return 0))
    (if (!= (call-leaf dec_step e 0 0 0 5 -1 0 1) 0) (return 0))
    (if (or (!= (call-leaf as_ffi_launch e 0) 0) (!= (call-leaf current) 0)) (return 0))
    (if (or (!= (call-leaf int (call-leaf as_engine_poll_step e 0)) 1) (!= (call-leaf current) 0)) (return 0))
    (if (or (!= (call-leaf as_ffi_wait e 0) 0) (!= (call-leaf current) 0)) (return 0))
    (if (or (>= (call-leaf as_ffi_compile_fsm e schema) 0) (!= (call-leaf current) 0)) (return 0))
    (call-leaf as_engine_destroy e)
    (call-leaf c_free info)
    (call-leaf c_free schema)
    (return (if (= (call-leaf current) 0) 1 0))))
;; Thread body. The argument holds the directory and the address of the result, 0 for success. Without one it does nothing.
(def drv_thread ((arg i64)) -> i64
  (if (= arg 0) (return 0))
  (call-leaf put32 (call-leaf i64_at arg 1) 0 (if (= (call-leaf fresh_calls (call-leaf i64_at arg 0)) 1) 0 1))
  (return 0))
(extern-leaf drv_thread_body () -> u64)
;; Start it. Returns 0 on success.
(def- start_thread ((th c-ptr) (arg c-ptr)) -> i64
  (return (call-leaf int (call-leaf c_thread th 0 (call-leaf drv_thread_body) arg))))

;; ---- Heap ----

;; glibc never frees the dependency list of a library that was opened by name, or the stack of the last finished thread.
;; Make both before the ledger starts, so that it holds no block of glibc's own.
(def- warm_libc () -> i64
  (let ((p c-ptr (call-leaf c_malloc 16)))
    (call-leaf put8 p (call-leaf put_lit p (bytes "libcuda.so.1")) 0)
    (if (= (call-leaf c_dlopen p 2) 0) (call-leaf fail (bytes "open the mock driver")))
    (if (!= (call-leaf start_thread p 0) 0) (call-leaf fail (bytes "start a thread")))
    (call-leaf c_join (call-leaf i64_at p 0) 0)
    (return (call-leaf c_free p))))
;; Print the size and number of the blocks that are still allocated, one line per size. The driver's own buffers and the
;; PTX text of the mock's libraries go first, so what remains belongs to engines and to the state of the mock.
(def- report_heap () -> i64
  (let ((i i64 0))
    (call-leaf c_free (call-leaf pool))
    (call-leaf as_mock_unload_libs)
    (while (< i 16384)
      (if (!= (call-leaf drv_heap_live i) 0)
        (call-leaf say2 1 (bytes "HEAP_LIVE size=%d blocks=%d\n") (call-leaf drv_heap_size i) (call-leaf drv_heap_live i)))
      (set! i (+ i 1)))
    (return 0)))
