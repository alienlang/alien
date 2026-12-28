;;; tests/ml/runtime_leaves/w11_pure_drivers/io_mock.als -- Part 2 of the I/O step driver: the mock CUDA driver and the
;;; session it runs in.
;;;
;;; A driver whose copies land only when a join proves them. Every call can be made to fail. Each io_d_ function traces its
;;; call number and arguments. The runtime calls them through the function pointers that `reset` stores.

;; Trace call `kind`. Returns 1 when this is the call that must fail.
(def- enter ((kind i64)) -> i64
  (call-leaf mix kind)
  (if (!= (+ (call-leaf bump (offsetof Io calls)) 1) (call-leaf get (offsetof Io fail_at))) (return 0))
  (call-leaf mix 99)
  (return 1))

;; The injected result.
(def- failed () -> i64 (return (call-leaf get (offsetof Io fail_rc))))

;; Trace the addresses and size of a copy.
(def- trace_copy ((d i64) (s i64) (n i64)) -> i64
  (call-leaf addr d)
  (call-leaf addr s)
  (return (call-leaf mix n)))

;; cuMemcpyHtoDAsync_v2: call 1, queued.
(def io_d_h2da ((d i64) (s i64) (n i64) (c i64)) -> i64
  (if (= (call-leaf enter 1) 1) (return (call-leaf failed)))
  (call-leaf trace_copy d s n)
  (call-leaf mix c)
  (return (call-leaf enqueue d s n)))

;; cuMemcpyDtoHAsync_v2: call 2, queued. The destination holds 0xAA until the copy lands.
(def io_d_d2ha ((d i64) (s i64) (n i64) (c i64)) -> i64
  (if (= (call-leaf enter 2) 1) (return (call-leaf failed)))
  (call-leaf trace_copy d s n)
  (call-leaf mix c)
  (call-leaf c_memset d 0xAA n)
  (return (call-leaf enqueue d s n)))

;; cuMemcpyHtoD_v2: call 3, done at once.
(def io_d_h2d ((d i64) (s i64) (n i64)) -> i64
  (if (= (call-leaf enter 3) 1) (return (call-leaf failed)))
  (call-leaf trace_copy d s n)
  (call-leaf c_memcpy d s n)
  (return 0))

;; cuMemcpyDtoH_v2: call 4, done at once.
(def io_d_d2h ((d i64) (s i64) (n i64)) -> i64
  (if (= (call-leaf enter 4) 1) (return (call-leaf failed)))
  (call-leaf trace_copy d s n)
  (call-leaf c_memcpy d s n)
  (return 0))

;; cuEventCreate: call 5. Events are the numbers 1 to 63.
(def io_d_new ((out i64) (flags i64)) -> i64
  (if (= (call-leaf enter 5) 1) (return (call-leaf failed)))
  (call-leaf mix (call-leaf u32 flags))
  (return (call-leaf sto out (+ (urem (+ (call-leaf bump (offsetof Io evs)) 1) 63) 1))))

;; cuEventDestroy_v2: traced, never fails.
(def io_d_del ((e i64)) -> i64
  (call-leaf mix e)
  (return 0))

;; Append the pair {stream, event} to one of the logs of 64 rows. n is the offset in Io of its row count.
(def- log_pair ((table i64) (n i64) (c i64) (e i64)) -> i64
  (let ((i i64 (call-leaf get n)))
    (if (>= i 64) (return 0))
    (call-leaf setw table (* i 2) c)
    (call-leaf setw table (+ (* i 2) 1) e)
    (return (call-leaf put n (+ i 1)))))

;; Address of the queue position that event e marks.
(def- mark_at ((e i64)) -> i64
  (if (u>= e 64) (call-leaf fail (bytes "event handle is out of range")))
  (return (+ (call-leaf get (offsetof Io marks)) (shl e 3))))

;; cuEventRecord: call 6. The event covers every copy queued so far.
(def io_d_rec ((e i64) (c i64)) -> i64
  (if (= (call-leaf enter 6) 1) (return (call-leaf failed)))
  (call-leaf mix e)
  (call-leaf mix c)
  (call-leaf log_pair (call-leaf get (offsetof Io recs)) (offsetof Io rec_n) c e)
  (return (call-leaf sto (call-leaf mark_at e) (+ (call-leaf get (offsetof Io qbase)) (call-leaf get (offsetof Io qn))))))

;; cuEventSynchronize: call 7. Lands the copies that the event covers.
(def io_d_join ((e i64)) -> i64
  (if (= (call-leaf enter 7) 1) (return (call-leaf failed)))
  (call-leaf mix e)
  (return (call-leaf land (call-leaf ld (call-leaf mark_at e)))))

;; cuStreamWaitEvent: call 8.
(def io_d_wait ((c i64) (e i64) (flags i64)) -> i64
  (if (= (call-leaf enter 8) 1) (return (call-leaf failed)))
  (call-leaf mix c)
  (call-leaf mix e)
  (call-leaf mix (call-leaf u32 flags))
  (call-leaf log_pair (call-leaf get (offsetof Io waits)) (offsetof Io wait_n) c e)
  (return 0))

;; cuStreamSynchronize: call 9. Lands everything.
(def io_d_sync ((c i64)) -> i64
  (if (= (call-leaf enter 9) 1) (return (call-leaf failed)))
  (call-leaf mix c)
  (return (call-leaf land_all)))

;; cuEventQuery: call 10, with a result that the test chooses.
(def io_d_query ((e i64)) -> i64
  (if (= (call-leaf enter 10) 1) (return (call-leaf failed)))
  (call-leaf mix e)
  (return (call-leaf get (offsetof Io query_rc))))

;; cuMemcpyBatchAsync_v2: call 11. batch_mode 2 answers "not supported" after the call has been traced.
(def io_d_batch ((d i64) (s i64) (n i64) (count i64) (attrs i64) (idx i64) (na i64) (c i64)) -> i64
  (if (= (call-leaf enter 11) 1) (return (call-leaf failed)))
  (call-leaf mix count)
  (call-leaf mix na)
  (call-leaf mix (call-leaf ld idx))
  (call-leaf mix (call-leaf int (call-leaf fget attrs (offsetof C RtBulkCopyAttrs.order))))
  (call-leaf mix c)
  (if (= (call-leaf get (offsetof Io batch_mode)) 2) (return 801))
  (let ((k i64 0))
    (while (u< k count)
      (let ((to i64 (call-leaf w d k)) (from i64 (call-leaf w s k)) (size i64 (call-leaf w n k)))
        (call-leaf trace_copy to from size)
        (call-leaf enqueue to from size))
      (set! k (+ k 1)))
    (return 0)))

;; Copy the 64-bit values behind the first n kernel parameters to `out`.
(def- save_params ((out i64) (p i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (call-leaf setw out i (call-leaf ld (call-leaf w p i)))
      (set! i (+ i 1)))
    (return 0)))

;; cuLaunchKernel: call 12. Functions 71 and 72 are the scatter kernels, which move their rows later or at once. 73 is the
;; quantizer, whose parameters are kept and which can raise the non-finite flag, and 74 is the W4 packer.
(def io_d_launch ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (sm i64) (c i64) (p i64) (extra i64)) -> i64
  (if (= (call-leaf enter 12) 1) (return (call-leaf failed)))
  (call-leaf mix f)
  (call-leaf mix (call-leaf u32 gx))
  (call-leaf mix (call-leaf u32 (+ gy gz)))
  (call-leaf mix (call-leaf u32 bx))
  (call-leaf mix (call-leaf u32 (+ (+ by bz) sm)))
  (call-leaf mix c)
  (if (!= extra 0) (call-leaf fail (bytes "kernel launch passes extra options")))
  (if (= f 71)
    (let* ((dev i64 (call-leaf ld (call-leaf w p 0))) (tab i64 (call-leaf ld (call-leaf w p 1))))
      (call-leaf enqueue 0 dev (bit-or (shl (- tab dev) 32) (call-leaf u32 gx)))))
  (if (= f 72) (call-leaf scatter (call-leaf w p 0) (+ (call-leaf w p 0) 8) (call-leaf u32 gx)))
  (if (and (= f 73) (< (call-leaf get (offsetof Io quant_n)) 4))
    (let* ((k i64 (call-leaf bump (offsetof Io quant_n))) (q i64 (+ (call-leaf get (offsetof Io quants)) (* k 72))))
      (call-leaf save_params q p 9)
      (if (!= (call-leaf get (offsetof Io quant_flag)) 0)
        (call-leaf stow (call-leaf w q 8) (call-leaf get (offsetof Io quant_flag))))))
  (if (= f 74)
    (progn
      (call-leaf bump (offsetof Io pack_n))
      (call-leaf save_params (call-leaf get (offsetof Io packs)) p 5)))
  (return 0))

;; cuMemAlloc_v2: a zeroed heap block. This call and the next two aren't traced.
(def io_d_alloc ((out i64) (n i64)) -> i64
  (return (call-leaf sto out (call-leaf zalloc (if (= n 0) 1 n)))))
;; cuMemFree_v2.
(def io_d_free ((p i64)) -> i64
  (call-leaf c_free p)
  (return 0))
;; cuMemsetD32Async: done at once.
(def io_d_fill ((d i64) (v i64) (n i64) (c i64)) -> i64
  (let ((i i64 0))
    (while (u< i n)
      (call-leaf stow (+ d (shl i 2)) v)
      (set! i (+ i 1)))
    (return 0)))

;; cuMemHostAlloc: call 13. The new staging buffer becomes a region of the trace.
(def io_d_pin ((out i64) (n i64) (flags i64)) -> i64
  (if (= (call-leaf enter 13) 1) (return (call-leaf failed)))
  (call-leaf mix n)
  (call-leaf mix (call-leaf u32 flags))
  (return (call-leaf sto out (call-leaf track (call-leaf alloc n) n))))

;; cuMemFreeHost: call 14.
(def io_d_unpin ((p i64)) -> i64
  (if (= (call-leaf enter 14) 1) (return (call-leaf failed)))
  (call-leaf c_free p)
  (return 0))

;; Stands in for rt_cuda_sync in every caller. A pending override answers once and changes nothing else.
(def io_cuda_sync ((st i64)) -> i64
  (let ((r i64 (call-leaf get (offsetof Io sync_override))))
    (if (= r 0) (return (call-leaf p_sync st)))
    (call-leaf put (offsetof Io sync_override) 0)
    (return r)))

;; ---- Sessions ----

;; Store a driver function in RtState.cu. k names the member in C and fn the function in Io.
(def- hook ((k i64) (fn i64)) -> i64
  (return (call-leaf fset (call-leaf session) k (call-leaf get fn))))

;; The driver functions of a session.
(def- hook_all () -> i64
  (call-leaf hook (offsetof C RtState.cu.cuMemcpyHtoDAsync_v2) (offsetof Io h2da))
  (call-leaf hook (offsetof C RtState.cu.cuMemcpyDtoHAsync_v2) (offsetof Io d2ha))
  (call-leaf hook (offsetof C RtState.cu.cuMemcpyHtoD_v2) (offsetof Io h2d))
  (call-leaf hook (offsetof C RtState.cu.cuMemcpyDtoH_v2) (offsetof Io d2h))
  (call-leaf hook (offsetof C RtState.cu.cuEventCreate) (offsetof Io new))
  (call-leaf hook (offsetof C RtState.cu.cuEventDestroy_v2) (offsetof Io del))
  (call-leaf hook (offsetof C RtState.cu.cuEventRecord) (offsetof Io rec))
  (call-leaf hook (offsetof C RtState.cu.cuEventSynchronize) (offsetof Io join))
  (call-leaf hook (offsetof C RtState.cu.cuStreamSynchronize) (offsetof Io sync))
  (call-leaf hook (offsetof C RtState.cu.cuLaunchKernel) (offsetof Io launch))
  (call-leaf hook (offsetof C RtState.cu.cuMemAlloc_v2) (offsetof Io alloc))
  (call-leaf hook (offsetof C RtState.cu.cuMemFree_v2) (offsetof Io free))
  (return (call-leaf hook (offsetof C RtState.cu.cuMemsetD32Async) (offsetof Io fill))))

;; Address of staging slot i.
(def- ring_at ((i i64)) -> i64
  (return (+ (call-leaf fat (call-leaf stage) (offsetof C RtBulkStage.ring))
             (* i (call-leaf csize (offsetof C RtBulkSlotBuf))))))

;; Fill rt_bulk_stage as if the runtime had probed the driver and prepared its eight staging slots.
(def- reset_stage () -> i64
  (let ((p i64 (call-leaf stage)) (i i64 0))
    (call-leaf fset p (offsetof C RtBulkStage.probed) 1)
    (call-leaf fset p (offsetof C RtBulkStage.ring_probed) 1)
    (call-leaf fset p (offsetof C RtBulkStage.ring_ok) 1)
    (call-leaf fset p (offsetof C RtBulkStage.alloc) (call-leaf get (offsetof Io pin)))
    (call-leaf fset p (offsetof C RtBulkStage.release) (call-leaf get (offsetof Io unpin)))
    (call-leaf fset p (offsetof C RtBulkStage.query)
      (if (< (call-leaf get (offsetof Io query_rc)) 0) 0 (call-leaf get (offsetof Io query))))
    (call-leaf fset p (offsetof C RtBulkStage.copy_batch)
      (if (= (call-leaf get (offsetof Io batch_mode)) 0) 0 (call-leaf get (offsetof Io batch))))
    (call-leaf fset p (offsetof C RtBulkStage.arena_pin) 1)
    (while (< i 8)
      (let ((r i64 (call-leaf ring_at i)) (host i64 (call-leaf alloc 266759)) (dev i64 (call-leaf alloc 266759)))
        (call-leaf fset r (offsetof C RtBulkSlotBuf.host) (call-leaf track host 266759))
        (call-leaf fset r (offsetof C RtBulkSlotBuf.dev) (call-leaf track dev 266759))
        (call-leaf fset r (offsetof C RtBulkSlotBuf.ev) (+ i 40)))
      (set! i (+ i 1)))
    (call-leaf fset p (offsetof C RtBulkStage.scatter_fn) 71)
    (return (call-leaf fset p (offsetof C RtBulkStage.param_fn) 72))))

;; Start a CUDA session whose f-th driver call fails with rc. 266759 above is RT_BULK_SCATTER_CAP.
;; Host slots are CPU tensors in a CUDA session; device slots live in heap memory.
(def- reset ((f i64) (rc i64)) -> i64
  (let ((s i64 (call-leaf zalloc (call-leaf csize (offsetof C RtState)))) (m i64 (call-leaf get (offsetof Io streams))))
    (call-leaf put (offsetof Io rt) s)
    (call-leaf c_memset (call-leaf stage) 0 (call-leaf csize (offsetof C RtBulkStage)))
    (call-leaf c_memset m 0 (call-leaf csize (offsetof C RtCudaStreamsState)))
    (call-leaf put (offsetof Io calls) 0)
    (call-leaf put (offsetof Io qn) 0)
    (call-leaf put (offsetof Io nreg) 0)
    (call-leaf put (offsetof Io evs) 0)
    (call-leaf put (offsetof Io rec_n) 0)
    (call-leaf put (offsetof Io wait_n) 0)
    (call-leaf put (offsetof Io sync_override) 0)
    (call-leaf clear_launches)
    (call-leaf put (offsetof Io qbase) 0)
    (call-leaf put (offsetof Io fail_at) f)
    (call-leaf put (offsetof Io fail_rc) rc)
    (call-leaf fset s (offsetof C RtState.comp_epoch) 5)
    (call-leaf fset s (offsetof C RtState.is_cuda) 1)
    (call-leaf fset s (offsetof C RtState.cu.loaded) 1)
    (call-leaf fset s (offsetof C RtState.cu.stream) 0x55)
    (call-leaf hook_all)
    (call-leaf fset m (offsetof C RtCudaStreamsState.cuStreamWaitEvent) (call-leaf get (offsetof Io wait)))
    (call-leaf fset s (offsetof C RtState.streams_state) m)
    (call-leaf reset_stage)
    (let ((frame i64 (call-leaf alloc 4194304)))
      (call-leaf put (offsetof Io frame) (call-leaf track frame 4194304)))
    (return 0)))

;; Forget the kept kernel parameters and the flag that the quantizer raises.
(def- clear_launches () -> i64
  (call-leaf put (offsetof Io quant_n) 0)
  (call-leaf put (offsetof Io pack_n) 0)
  (call-leaf put (offsetof Io quant_flag) 0)
  (call-leaf c_memset (call-leaf get (offsetof Io quants)) 0 288)
  (call-leaf c_memset (call-leaf get (offsetof Io packs)) 0 40)
  (return 0))

;; Address of tensor memory i of the running case.
(def- mem ((i i64)) -> i64 (return (call-leaf w (call-leaf get (offsetof Io mem)) i)))
;; Set it.
(def- set_mem ((i i64) (p i64)) -> i64 (return (call-leaf setw (call-leaf get (offsetof Io mem)) i p)))

;; End the session and free the first n tensors.
(def- done ((n i64)) -> i64
  (let ((i i64 0))
    (while (< i 8)
      (call-leaf c_free (call-leaf fget (call-leaf ring_at i) (offsetof C RtBulkSlotBuf.host)))
      (call-leaf c_free (call-leaf fget (call-leaf ring_at i) (offsetof C RtBulkSlotBuf.dev)))
      (set! i (+ i 1)))
    (call-leaf c_free (call-leaf fget (call-leaf stage) (offsetof C RtBulkStage.ptr)))
    (call-leaf c_free (call-leaf frame))
    (set! i 0)
    (while (< i n)
      (call-leaf c_free (call-leaf mem i))
      (set! i (+ i 1)))
    (call-leaf c_free (call-leaf session))
    (return 0)))

;; ---- Test patterns and tensors ----

;; Byte k of the pattern of tensor i under a seed.
(def- want ((k i64) (seed i64) (i i64)) -> i64
  (return (bit-and (+ (+ (* k 31) (* (shr k 8) 7)) (+ seed (* i 13))) 255)))

;; Write n bytes of the pattern.
(def- fill_want ((p i64) (n i64) (seed i64) (i i64)) -> i64
  (let ((k i64 0))
    (let-mv ((b (ptr u8 mut)) (z i64)) (call-leaf as_u8p p)
      (while (< k n)
        (ptr-put-u8! b k (call-leaf want k seed i))
        (set! k (+ k 1))))
    (return 0)))

;; Whether n bytes at p hold the pattern.
(def- holds ((p i64) (n i64) (seed i64) (i i64)) -> i64
  (let ((k i64 0))
    (let-mv ((b (ptr u8 mut)) (z i64)) (call-leaf as_u8p p)
      (while (< k n)
        (if (!= (ptr-load-u8 b k) (call-leaf want k seed i)) (return 0))
        (set! k (+ k 1))))
    (return 1)))

;; Whether n bytes at p are all v.
(def- all_bytes ((p i64) (n i64) (v i64)) -> i64
  (let ((k i64 0))
    (let-mv ((b (ptr u8 mut)) (z i64)) (call-leaf as_u8p p)
      (while (< k n)
        (if (!= (ptr-load-u8 b k) v) (return 0))
        (set! k (+ k 1))))
    (return 1)))

;; Address of slot i.
(def- slot_at ((i i64)) -> i64
  (return (+ (call-leaf fat (call-leaf session) (offsetof C RtState.slots)) (* i (call-leaf csize (offsetof C RtSlot))))))
;; Make slot i a live tensor with all other members zero. Returns its address.
(def- set_slot ((i i64) (dtype i64) (numel i64) (nbytes i64) (cuda i64) (host i64) (dev i64)) -> i64
  (let ((s i64 (call-leaf slot_at i)))
    (call-leaf c_memset s 0 (call-leaf csize (offsetof C RtSlot)))
    (call-leaf fset s (offsetof C RtSlot.in_use) 1)
    (call-leaf fset s (offsetof C RtSlot.gen) 1)
    (call-leaf fset s (offsetof C RtSlot.dtype) dtype)
    (call-leaf fset s (offsetof C RtSlot.numel) numel)
    (call-leaf fset s (offsetof C RtSlot.nbytes) nbytes)
    (call-leaf fset s (offsetof C RtSlot.is_cuda) cuda)
    (call-leaf fset s (offsetof C RtSlot.host_ptr) host)
    (call-leaf fset s (offsetof C RtSlot.dev_ptr) dev)
    (return s)))

;; Address of entry i of batch b.
(def- entry_at ((b i64) (i i64)) -> i64
  (return (+ (call-leaf fat b (offsetof C RtBulkBatch.entries)) (* i (call-leaf csize (offsetof C RtBulkEntry))))))
;; Fill entry i of batch b for slot s.
(def- set_entry ((b i64) (i i64) (s i64) (handle i64) (off i64) (dt i64) (flags i64)) -> i64
  (let ((e i64 (call-leaf entry_at b i)))
    (call-leaf fset e (offsetof C RtBulkEntry.slot) s)
    (call-leaf fset e (offsetof C RtBulkEntry.dev_ptr) (call-leaf fget s (offsetof C RtSlot.dev_ptr)))
    (call-leaf fset e (offsetof C RtBulkEntry.handle) handle)
    (call-leaf fset e (offsetof C RtBulkEntry.numel) (call-leaf fget s (offsetof C RtSlot.numel)))
    (call-leaf fset e (offsetof C RtBulkEntry.off) off)
    (call-leaf fset e (offsetof C RtBulkEntry.bytes) (call-leaf fget s (offsetof C RtSlot.nbytes)))
    (call-leaf fset e (offsetof C RtBulkEntry.dt) dt)
    (return (call-leaf fset e (offsetof C RtBulkEntry.flags) flags))))

;; An empty batch.
(def- new_batch () -> i64 (return (call-leaf zalloc (call-leaf csize (offsetof C RtBulkBatch)))))
;; Number of entries of a batch.
(def- count_of ((b i64)) -> i64 (return (call-leaf fget b (offsetof C RtBulkBatch.count))))

;; Tensors per shape.
(const-table shape-count (array u8 7) (1 8 40 3 2 4 5))
;; Bytes per element of each dtype.
(const-table dtype-width (array u8 10) (4 8 4 4 8 8 1 2 2 1))
;; Tensors of shape k.
(def- shape_count ((k i64)) -> i64 (return (table-ref shape-count k)))
;; Bytes per element of dtype dt.
(def- dtype_width ((dt i64)) -> i64 (return (table-ref dtype-width dt)))

;; Elements of tensor i of shape k.
(def- shape_numel ((k i64) (i i64)) -> i64
  (if (= k 0) (return 7))
  (if (= k 1) (return (+ 33 i)))
  (if (= k 2) (return (+ 300 (* 7 i))))
  (if (= k 3) (return (+ 9000 i)))
  (if (= k 4) (return 90000))
  (if (= k 5) (return (+ 60000 (* 7 i))))
  (return (if (= (bit-and i 1) 1) 0 50)))

;; Shapes: 0 one tiny tensor, 1 eight parameters, 2 forty for the scatter kernel, 3 mid-size, 4 above the inline
;; limit, 5 chunked, 6 empty and host tensors. Fills b and the frame, whose bytes differ from the tensors'.
(def- shape ((k i64) (b i64) (seed i64)) -> i64
  (let* ((n i64 (call-leaf shape_count k)) (e i64 (+ 8 (* 32 n))) (i i64 0))
    (call-leaf c_memset b 0 (call-leaf csize (offsetof C RtBulkBatch)))
    (call-leaf fset b (offsetof C RtBulkBatch.count) n)
    (while (< i n)
      (let* ((dt i64 (urem i 10)) (num i64 (call-leaf shape_numel k i)) (nb i64 (* num (call-leaf dtype_width dt)))
             (host i64 (if (and (= k 6) (= i 4)) 1 0)) (p i64 (call-leaf alloc (+ nb 1))))
        (set! e (bit-and (+ e 7) -8))
        (call-leaf set_mem i (call-leaf track p (+ nb 1)))
        (call-leaf fill_want p nb seed i)
        (call-leaf fill_want (+ (call-leaf frame) e) nb (+ seed 90) i)
        (let ((s i64 (call-leaf set_slot (+ i 1) dt num nb (- 1 host) (if (= host 1) p 0) (if (= host 1) 0 p))))
          (call-leaf set_entry b i s (+ 32769 i) e dt (- 1 host)))
        (set! e (+ e nb)))
      (set! i (+ i 1)))
    (return (call-leaf fset b (offsetof C RtBulkBatch.size) e))))

;; Trace the characters of a C string.
(def- mix_text ((s i64)) -> i64
  (let ((c i64 (call-leaf ldb s)))
    (while (!= c 0)
      (call-leaf mix c)
      (set! s (+ s 1))
      (set! c (call-leaf ldb s)))
    (return 0)))

;; Trace an error text, or "ok" for null, and the counters that the call may have changed.
(def- result ((err i64)) -> i64
  (let ((s i64 (call-leaf session)) (i i64 1))
    (if (!= err 0)
      (call-leaf mix_text err)
      (progn (call-leaf mix 111) (call-leaf mix 107)))
    (call-leaf mix (call-leaf fget s (offsetof C RtState.poisoned)))
    (call-leaf mix (call-leaf fget s (offsetof C RtState.cuda_syncs)))
    (call-leaf mix (call-leaf fget s (offsetof C RtState.cuda_launches)))
    (call-leaf mix (call-leaf fget s (offsetof C RtState.comp_epoch)))
    (while (< i 6)
      (call-leaf mix (call-leaf fget (call-leaf slot_at i) (offsetof C RtSlot.last_use_epoch)))
      (set! i (+ i 1)))
    (return 0)))

;; Whether the session is poisoned.
(def- poisoned () -> i64 (return (call-leaf fget (call-leaf session) (offsetof C RtState.poisoned))))
;; Copies that no join has proven yet.
(def- in_flight () -> i64 (return (call-leaf get (offsetof Io qn))))

;; Success means the bytes arrived. An error on a live session means nothing is in flight and no target is torn.
(def- verify ((b i64) (err i64) (up i64) (into i64) (joined i64) (seed i64)) -> i64
  (let ((frame i64 (call-leaf frame))
        (i i64 0))
    (if (and (= joined 1)
          (= (call-leaf poisoned) 0)
          (!= (call-leaf in_flight) 0))
      (call-leaf fail (bytes "a joined copy left DMA in flight")))
    (if (and (= up 1) (= joined 0)) (call-leaf c_memset frame 0xEE 4194304))
    (if (!= (call-leaf poisoned) 0)
      (progn
        (if (= err 0) (call-leaf fail (bytes "a poisoned session reported success")))
        (return 0)))
    (call-leaf land_all)
    (while (< i (call-leaf count_of b))
      (let* ((e i64 (call-leaf entry_at b i)) (n i64 (call-leaf fget e (offsetof C RtBulkEntry.bytes)))
             (at_frame i64 (+ frame (call-leaf fget e (offsetof C RtBulkEntry.off)))))
        (if (and (= up 1) (or (= err 0) (= into 1)))
          (if (= (call-leaf holds (call-leaf mem i) n (if (= err 0) (+ seed 90) seed) i) 0)
            (call-leaf fail (bytes "upload: a tensor has wrong or torn bytes"))))
        (if (and (= up 0) (= err 0))
          (if (= (call-leaf holds at_frame n seed i) 0)
            (call-leaf fail (bytes "download: the frame has wrong bytes")))))
      (set! i (+ i 1)))
    (return 0)))
