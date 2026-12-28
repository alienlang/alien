;;; Smallest CUDA library that start-up accepts. The driver opens it too and plans it with fk_plan: which call fails, by its
;;; number in startup-calls of flash_checks.aln, and how many devices there are. Handles have the top byte 0xb4 and name no
;;; memory. Without fake_release.als the library cannot release a context.

(static-i64 failing 0)
(static-i64 devices 2)

;; Plans the calls from now on. Call number 0 is none.
(def fk_plan ((call i64) (count i64)) -> i64
  (static-set! failing call)
  (static-set! devices count)
  (return 0))

;; Result of call number n: CUDA_SUCCESS, or CUDA_ERROR_NOT_INITIALIZED (100) or so when it is the failing one.
(def- result ((n i64)) -> i64 (return (if (= (static-get failing) n) 100 0)))

;; Results that store a handle or an int, only when the call works.
(def- give ((n i64) (out (ptr u64 mut)) (v i64)) -> i64
  (if (= (call-leaf result n) 0) (ptr-put-u64! out 0 v))
  (return (call-leaf result n)))
(def- give-int ((n i64) (out (ptr u32 mut)) (v i64)) -> i64
  (if (= (call-leaf result n) 0) (ptr-put-u32! out 0 (bit-and v 0xffffffff)))
  (return (call-leaf result n)))

;; "Fake GPU", a line feed and "1", with zeros up to the end of the buffer.
(const-table device-name (array u8 10) (70 97 107 101 32 71 80 85 10 49))
(def cu_device_get_name ((out (ptr u8 mut)) (n i64) (dev i64)) -> i64 (attrs (link-name "cuDeviceGetName"))
  (let ((i i64 0) (size i64 (bit-and n 0x7fffffff)))
    (if (!= (call-leaf result 4) 0) (return 100))
    (while (< i size)
      (ptr-put-u8! out i (if (< i 10) (table-ref device-name i) 0))
      (set! i (+ i 1)))
    (return 0)))

;; Device discovery. Attributes 75 and 76 are the compute capability, 97 the largest shared memory a kernel may opt into.
(def cu_init ((flags i64)) -> i64 (attrs (link-name "cuInit")) (return (call-leaf result 1)))
(def cu_device_get_count ((out (ptr u32 mut))) -> i64 (attrs (link-name "cuDeviceGetCount"))
  (return (call-leaf give-int 2 out (static-get devices))))
(def cu_device_get ((out (ptr u32 mut)) (i i64)) -> i64 (attrs (link-name "cuDeviceGet")) (return (call-leaf give-int 3 out i)))
(def cu_device_get_attribute ((out (ptr u32 mut)) (a i64) (dev i64)) -> i64 (attrs (link-name "cuDeviceGetAttribute"))
  (let ((which i64 (bit-and a 0xffffffff)))
    (return (call-leaf give-int 5 out (cond ((= which 75) 9) ((= which 76) 0) ((= which 97) 200000) (else 49152))))))

;; Contexts, streams, events and modules.
(def cu_device_primary_ctx_retain ((out (ptr u64 mut)) (dev i64)) -> i64 (attrs (link-name "cuDevicePrimaryCtxRetain")) (return (call-leaf give 6 out 0xb400000000000020)))
(def cu_ctx_get_current ((out (ptr u64 mut))) -> i64 (attrs (link-name "cuCtxGetCurrent")) (return (call-leaf give 7 out 0)))
(def cu_stream_create ((out (ptr u64 mut)) (flags i64)) -> i64 (attrs (link-name "cuStreamCreate")) (return (call-leaf give 9 out 0xb400000000000040)))
(def cu_event_create ((out (ptr u64 mut)) (flags i64)) -> i64 (attrs (link-name "cuEventCreate")) (return (call-leaf give 10 out 0xb400000000000050)))
(def cu_module_load_data_ex ((out (ptr u64 mut)) (ptx i64) (n i64) (options i64) (values i64)) -> i64 (attrs (link-name "cuModuleLoadDataEx")) (return (call-leaf give 11 out 0xb400000000000060)))
(def cu_module_get_function ((out (ptr u64 mut)) (module i64) (name i64)) -> i64 (attrs (link-name "cuModuleGetFunction")) (return (call-leaf give 12 out 0xb400000000000070)))
(def cu_ctx_set_current ((ctx i64)) -> i64 (attrs (link-name "cuCtxSetCurrent")) (return (call-leaf result 8)))

;; Functions that start-up only looks up.
(def cu_mem_alloc_v2 () -> i64 (attrs (link-name "cuMemAlloc_v2")) (return 0))
(def cu_mem_free_v2 () -> i64 (attrs (link-name "cuMemFree_v2")) (return 0))
(def cu_memcpy_hto_d_v2 () -> i64 (attrs (link-name "cuMemcpyHtoD_v2")) (return 0))
(def cu_memcpy_dto_h_v2 () -> i64 (attrs (link-name "cuMemcpyDtoH_v2")) (return 0))
(def cu_memset_d8_async () -> i64 (attrs (link-name "cuMemsetD8Async")) (return 0))
(def cu_memset_d32_async () -> i64 (attrs (link-name "cuMemsetD32Async")) (return 0))
(def cu_module_unload () -> i64 (attrs (link-name "cuModuleUnload")) (return 0))
(def cu_launch_kernel () -> i64 (attrs (link-name "cuLaunchKernel")) (return 0))
(def cu_stream_synchronize () -> i64 (attrs (link-name "cuStreamSynchronize")) (return 0))
(def cu_event_record () -> i64 (attrs (link-name "cuEventRecord")) (return 0))
(def cu_event_synchronize () -> i64 (attrs (link-name "cuEventSynchronize")) (return 0))
(def cu_event_destroy_v2 () -> i64 (attrs (link-name "cuEventDestroy_v2")) (return 0))
(def cu_stream_destroy_v2 () -> i64 (attrs (link-name "cuStreamDestroy_v2")) (return 0))
