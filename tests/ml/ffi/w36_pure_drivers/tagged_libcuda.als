;;; A stand-in for the CUDA driver library. Its context, stream, memory, module and kernel all have the top byte 0xb4, as
;;; tagged addresses on ARM64 do. A function that takes one back returns 400, CUDA's status for a bad handle, unless
;;; every bit of it survived.

;; Address addr as a pointer to 64-bit words.
(def- as-words ((addr i64)) -> (values (ptr u64 mut) i64) (return (values addr 0)))

;; Address addr as a pointer to 32-bit words.
(def- as-halves ((addr i64)) -> (values (ptr u32 mut) i64) (return (values addr 0)))

;; Stores v at address p and returns 0, for success.
(def- give ((p i64) (v i64)) -> i64
  (let-mv ((q (ptr u64 mut)) (z i64)) (call-leaf as-words p)
    (ptr-put-u64! q z v)
    (return 0)))

;; The word at address p.
(def- word-at ((p i64)) -> i64
  (let-mv ((q (ptr u64 mut)) (z i64)) (call-leaf as-words p)
    (return (ptr-load-u64 q z))))

;; Status of a call that got v where it needs want.
(def- status ((v i64) (want i64)) -> i64 (return (if (= v want) 0 400)))

;; Always ready.
(def tagged_init ((flags i64)) -> i64 (attrs (link-name "cuInit")) (return 0))

;; Stores that there is one device.
(def tagged_count ((n i64)) -> i64
  (attrs (link-name "cuDeviceGetCount"))
  (let-mv ((q (ptr u32 mut)) (z i64)) (call-leaf as-halves n)
    (ptr-put-u32! q z 1)
    (return 0)))

;; Stores the device, which is 0.
(def tagged_device ((dev i64) (i i64)) -> i64
  (attrs (link-name "cuDeviceGet"))
  (let-mv ((q (ptr u32 mut)) (z i64)) (call-leaf as-halves dev)
    (ptr-put-u32! q z 0)
    (return 0)))

;; Stores the context.
(def tagged_retain ((ctx i64) (dev i64)) -> i64
  (attrs (link-name "cuDevicePrimaryCtxRetain"))
  (return (call-leaf give ctx 0xb400000000020000)))

;; Takes the context.
(def tagged_current ((ctx i64)) -> i64
  (attrs (link-name "cuCtxSetCurrent"))
  (return (call-leaf status ctx 0xb400000000020000)))

;; Releases the context of the device.
(def tagged_release ((dev i64)) -> i64 (attrs (link-name "cuDevicePrimaryCtxRelease_v2")) (return 0))

;; Stores the stream.
(def tagged_stream ((s i64) (flags i64)) -> i64
  (attrs (link-name "cuStreamCreate"))
  (return (call-leaf give s 0xb400000000030000)))

;; Takes the stream.
(def tagged_sync ((s i64)) -> i64 (attrs (link-name "cuStreamSynchronize")) (return (call-leaf status s 0xb400000000030000)))

;; Takes the stream.
(def tagged_end ((s i64)) -> i64 (attrs (link-name "cuStreamDestroy_v2")) (return (call-leaf status s 0xb400000000030000)))

;; Stores the address of the only device memory.
(def tagged_alloc ((p i64) (n i64)) -> i64 (attrs (link-name "cuMemAlloc_v2")) (return (call-leaf give p 0xb400000000010000)))

;; Takes the memory.
(def tagged_free ((p i64)) -> i64 (attrs (link-name "cuMemFree_v2")) (return (call-leaf status p 0xb400000000010000)))

;; Stores the module.
(def tagged_load ((m i64) (ptx i64) (n i64) (keys i64) (vals i64)) -> i64
  (attrs (link-name "cuModuleLoadDataEx"))
  (return (call-leaf give m 0xb400000000040000)))

;; Takes the module.
(def tagged_unload ((m i64)) -> i64 (attrs (link-name "cuModuleUnload")) (return (call-leaf status m 0xb400000000040000)))

;; Takes the module and stores its kernel.
(def tagged_kernel ((f i64) (m i64) (name i64)) -> i64
  (attrs (link-name "cuModuleGetFunction"))
  (call-leaf give f 0xb400000000050000)
  (return (call-leaf status m 0xb400000000040000)))

;; Takes the kernel, the stream and the memory, which is the first parameter in args.
(def tagged_launch ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (shared i64) (s i64) (args i64) (extra i64)) -> i64
  (attrs (link-name "cuLaunchKernel"))
  (if (!= f 0xb400000000050000) (return 400))
  (if (!= s 0xb400000000030000) (return 400))
  (return (call-leaf status (call-leaf word-at (call-leaf word-at args)) 0xb400000000010000)))
