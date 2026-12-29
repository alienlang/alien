;;; tests/ml/cuda_ctx_mock/ctx_shim_recorder.als -- The mock driver that ctx_shim_selftest.aln puts behind cuda_ctx_shim.als.
;;;
;;; Each mock_impl_* function records its number and arguments and returns a chosen status. cuda_ctx_mock_fixture.aln gives the
;;; functions their exact C names.

(extern-leaf set_current "cuCtxSetCurrent" ((ctx i64)) -> i64)
(extern-leaf get_current "cuCtxGetCurrent" ((out i64)) -> i64)
(extern-leaf stream_sync "cuStreamSynchronize" ((stream i64)) -> i64)

;; Number and three arguments of the last call. The dev and flags arguments below are C int and unsigned int: 32 bits in a register
;; whose upper half the C ABI leaves unspecified, so only their lower half is recorded.
(static-buf last 32 :align 8)
(static-i64 calls 0)
(static-i64 status 0)
(static-i64 primary 0)

(def- p64 ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- put64 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf p64 a) (ptr-put-u64! p z v) (return 0)))
(def- note ((id i64) (a i64) (b i64) (c i64)) -> i64
  (put-u64! last 0 id)
  (put-u64! last 8 a)
  (put-u64! last 16 b)
  (put-u64! last 24 c)
  (static-set! calls (+ (static-get calls) 1))
  ;; A C int status, with bits in the upper half of the register that a caller must ignore.
  (return (bit-or (bit-and (static-get status) 0xffffffff) 0x0badc0de00000000)))

;; Chooses the status of later calls and the primary context.
(def rec_set ((rc i64) (ctx i64)) -> i64 (static-set! status rc) (static-set! primary ctx) (return 0))
;; Number of calls so far, and word i of the last one.
(def rec_calls () -> i64 (return (static-get calls)))
(def rec_word ((i i64)) -> i64 (return (load-u64 last (shl i 3))))

;; Stores the primary context even when it returns an error, which the shim must ignore.
(def mock_impl_cudeviceprimaryctxretain ((out i64) (dev i64)) -> i64
  (if (!= out 0) (call-leaf put64 out (static-get primary)))
  (return (call-leaf note 1 out (bit-and dev 0xffffffff) 0)))
(def mock_impl_cudeviceprimaryctxrelease ((dev i64)) -> i64 (return (call-leaf note 2 (bit-and dev 0xffffffff) 0 0)))
(def mock_impl_cuctxsetcurrent ((ctx i64)) -> i64 (return (call-leaf note 3 ctx 0 0)))
(def mock_impl_cumemalloc_v2 ((out i64) (n i64)) -> i64 (return (call-leaf note 4 out n 0)))
(def mock_impl_cumemfree_v2 ((p i64)) -> i64 (return (call-leaf note 5 p 0 0)))
(def mock_impl_cumemcpyhtod_v2 ((dst i64) (src i64) (n i64)) -> i64 (return (call-leaf note 6 dst src n)))
(def mock_impl_cumemcpydtoh_v2 ((dst i64) (src i64) (n i64)) -> i64 (return (call-leaf note 7 dst src n)))
(def mock_impl_custreamsynchronize ((stream i64)) -> i64 (return (call-leaf note 8 stream 0 0)))
(def mock_impl_cumemhostalloc ((out i64) (n i64) (flags i64)) -> i64
  (return (call-leaf note 9 out n (bit-and flags 0xffffffff))))
(def mock_impl_cumemfreehost ((p i64)) -> i64 (return (call-leaf note 10 p 0 0)))

;; Thread body. Its argument is the address of four words: the context this thread starts with, one to bind, the status of a
;; call made with that one bound, and the context bound at the end.
(def- thread ((w i64)) -> i64
  (call-leaf get_current w)
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf p64 (+ w 8)) (call-leaf set_current (ptr-load-u64 p z)))
  (call-leaf put64 (+ w 16) (bit-and (call-leaf stream_sync 1) 0xffffffff))
  (call-leaf get_current (+ w 24))
  (return 0))
(static-data bodies (array u64 1) ((leaf-addr thread)) :ro)
(def rec_thread () -> i64 (return (table-ref bodies 0)))
