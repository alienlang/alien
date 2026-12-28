;;; tests/ml/runtime_leaves/w11_pure_drivers/io_fences.als -- Part 7 of the I/O step driver: joins on user streams, a mapped
;;; file that shrinks, short reads, fences of overlapped copies, the staging ring, SHM replies, epochs and poisoning.

;; Copy batch b with a pinned frame.
(def- copy_pinned ((b i64) (up i64) (into i64)) -> i64
  (return (call-leaf p_copy (call-leaf session) b (call-leaf frame) up 1 into)))
;; Read a member of the runtime state.
(def- st_get ((k i64)) -> i64 (return (call-leaf fget (call-leaf session) k)))
;; Write a member of the runtime state.
(def- st_set ((k i64) (v i64)) -> i64 (return (call-leaf fset (call-leaf session) k v)))
;; Read a member of rt_bulk_stage.
(def- stage_get ((k i64)) -> i64 (return (call-leaf fget (call-leaf stage) k)))
;; Write a member of rt_bulk_stage.
(def- stage_set ((k i64) (v i64)) -> i64 (return (call-leaf fset (call-leaf stage) k v)))

;; A small upload joins at once when the session has user streams: through the parameter kernel, the scatter kernel and
;; one copy per tensor. A failed join poisons the session.
(def- user_stream_joins () -> i64
  (let ((b i64 (call-leaf new_batch))
        (pass i64 0)
        (total i64 0)
        (err i64 0))
    (while (< pass 3)
      (let ((i i64 0))
        (call-leaf reset 0 0)
        (call-leaf st_set (offsetof C RtState.has_user_streams) 1)
        (call-leaf shape (if (= pass 0) 0 (+ pass 1)) b 11)
        (set! err (call-leaf copy_pinned b 1 0))
        (if (not
              (and (= err 0)
                (= (call-leaf in_flight) 0)
                (>= (call-leaf st_get (offsetof C RtState.cuda_syncs)) 1)))
          (call-leaf fail (bytes "user streams: a small upload wasn't joined")))
        (while (< i (call-leaf count_of b))
          (if (= (call-leaf holds (call-leaf mem i) (call-leaf fget (call-leaf entry_at b i) (offsetof C RtBulkEntry.bytes)) 101 i) 0)
            (call-leaf fail (bytes "user streams: wrong bytes")))
          (set! i (+ i 1)))
        (call-leaf done (call-leaf count_of b)))
      (set! pass (+ pass 1)))
    (call-leaf reset 0 0)
    (call-leaf st_set (offsetof C RtState.has_user_streams) 1)
    (call-leaf shape 0 b 11)
    (if (!= (call-leaf copy_pinned b 1 0) 0) (call-leaf fail (bytes "user streams: upload failed")))
    (set! total (call-leaf get (offsetof Io calls)))
    (call-leaf done (call-leaf count_of b))
    (call-leaf reset total 999)
    (call-leaf st_set (offsetof C RtState.has_user_streams) 1)
    (call-leaf shape 0 b 11)
    (set! err (call-leaf copy_pinned b 1 0))
    (if (not (and (= (call-leaf has err (bytes "bulk small upload join failed")) 1) (= (call-leaf poisoned) 1)))
      (call-leaf fail (bytes "user streams: a failed join went unreported")))
    (call-leaf done (call-leaf count_of b))
    (return (call-leaf c_free b))))

;; Buffers of one step of stio_copy: DMA lists, parameter block and step block.
(struct-layout Sx (dl u64) (pblk u64) (m u64))
;; Allocate those buffers, zeroed.
(def- new_step () -> i64
  (let ((x i64 (call-leaf zalloc (sizeof Sx))))
    (call-leaf sto (+ x (offsetof Sx dl)) (call-leaf zalloc (call-leaf csize (offsetof C RtBulkDmaLists))))
    (call-leaf sto (+ x (offsetof Sx pblk)) (call-leaf words 514))
    (call-leaf sto (+ x (offsetof Sx m)) (call-leaf words 40))
    (return x)))
;; Free them.
(def- free_step ((x i64)) -> i64
  (call-leaf c_free (call-leaf cget x (offsetof Sx dl)))
  (call-leaf c_free (call-leaf cget x (offsetof Sx pblk)))
  (call-leaf c_free (call-leaf cget x (offsetof Sx m)))
  (return (call-leaf c_free x)))

;; First step that stio_copy plans for the first entry of b with these flags, a frame of fn bytes and hn bytes of staging
;; at host. Returns the operation, or -1 if it plans none.
(def- first_op ((x i64) (b i64) (flags i64) (fn i64) (host i64) (hn i64)) -> i64
  (let ((m i64 (call-leaf cget x (offsetof Sx m))))
    (call-leaf clear40 m)
    (if (!= flags 0) (call-leaf setw m 18 0x55))
    (call-leaf setw m 21 flags)
    (call-leaf setw m 22 (call-leaf frame))
    (call-leaf setw m 23 (call-leaf slot_at 0))
    (if (!= (call-leaf stio_copy (call-leaf entry_at b 0) (call-leaf csize (offsetof C RtBulkEntry)) (call-leaf stage)
                       (call-leaf csize (offsetof C RtBulkStage)) (call-leaf slot_at 0) (call-leaf slots_size) (call-leaf frame) fn host hn
                       (call-leaf cget x (offsetof Sx dl)) (call-leaf csize (offsetof C RtBulkDmaLists))
                       (call-leaf cget x (offsetof Sx pblk)) 4112 m 320) 1)
      (return -1))
    (return (call-leaf w m 0))))

;; Use 64 KiB of stack once. The runtime handles SIGBUS with SA_ONSTACK, and Valgrind doesn't grow the main stack for such a
;; handler, so the pages below the faulting frame must exist before the fault.
(def- touch_stack () -> i64
  (local-buf b 65536)
  (slice-memset! b 0 1 65536)
  (return (at b 0)))

;; A CPU tensor in a mapped file downloads through the guarded copy (operation 13, not 10), so a file that shrinks after
;; it was mapped gives an I/O error instead of SIGBUS.
(def- shrunken_mapping () -> i64
  (let* ((tp i64 (call-leaf temp_file)) (fd i64 (call-leaf fd_of tp)) (zeros i64 (call-leaf zalloc 8192)) (map i64 0)
         (b i64 (call-leaf new_batch)) (x i64 (call-leaf new_step))
         (s i64 0) (err i64 0))
    (call-leaf fill_file fd zeros 8192)
    (call-leaf c_free zeros)
    (set! map (call-leaf map_file fd 8192 1))
    (if (!= (call-leaf int (call-leaf c_ftruncate fd 0)) 0) (call-leaf fail (bytes "ftruncate failed")))
    (call-leaf reset 0 0)
    (call-leaf st_set (offsetof C RtState.is_cuda) 0)
    (set! s (call-leaf set_slot 1 9 4096 4096 0 map 0))
    (call-leaf fset s (offsetof C RtSlot.is_mmap) 1)
    (call-leaf fset b (offsetof C RtBulkBatch.count) 1)
    (call-leaf fset b (offsetof C RtBulkBatch.size) 4096)
    (call-leaf set_entry b 0 s 32769 0 9 0)
    (if (!= (call-leaf first_op x b 0 4096 (call-leaf frame) 0) 13) (call-leaf fail (bytes "mapped tensor: download isn't guarded")))
    (call-leaf fset s (offsetof C RtSlot.is_mmap) 0)
    (if (!= (call-leaf first_op x b 0 4096 (call-leaf frame) 0) 10) (call-leaf fail (bytes "heap tensor: download isn't a plain copy")))
    (call-leaf fset s (offsetof C RtSlot.is_mmap) 1)
    (call-leaf touch_stack)
    (set! err (call-leaf p_copy (call-leaf session) b (call-leaf frame) 0 0 0))
    (if (not (and (= (call-leaf is err (bytes "ERR_IO bulk mmap read failed")) 1) (= (call-leaf poisoned) 0)))
      (call-leaf fail (bytes "mapped tensor: a truncated file went unreported")))
    (call-leaf free_step x)
    (call-leaf c_free b)
    (call-leaf c_munmap map 8192)
    (call-leaf c_fclose tp)
    (return (call-leaf done 0))))

;; Upload n device bytes from a file that holds only `have` zero bytes, with driver call f failing. Returns the result
;; bit and the driver-error bit << 1.
(def- short_upload ((n i64) (have i64) (f i64) (rc i64)) -> i64
  (let* ((tp i64 (call-leaf temp_file)) (fd i64 (call-leaf fd_of tp)) (z i64 (call-leaf zalloc have)) (ce i64 (call-leaf zalloc 1))
         (r i64 0))
    (call-leaf fill_file fd z have)
    (call-leaf c_free z)
    (call-leaf reset f rc)
    (call-leaf set_mem 0 (call-leaf track (call-leaf alloc n) n))
    (set! r (call-leaf bool8 (call-leaf p_fd_upload (call-leaf session) (call-leaf mem 0) n fd ce)))
    (set! r (+ r (shl (call-leaf bool8 (call-leaf ldb ce)) 1)))
    (if (and (= f 0) (not (and (= (call-leaf poisoned) 0) (= (call-leaf in_flight) 0))))
      (call-leaf fail (bytes "short read: poisoned the session or left DMA in flight")))
    (call-leaf c_free ce)
    (call-leaf c_fclose tp)
    (call-leaf done 1)
    (return r)))

;; Step the fd program from state s with a read result, mode and program flags 65 MiB into a paired window.
(def- fd_step ((m i64) (s i64) (r i64) (flags i64)) -> i64
  (call-leaf clear40 m)
  (call-leaf setw m 6 s)
  (call-leaf setw m 5 r)
  (call-leaf setw m 21 flags)
  (call-leaf setw m 23 68157440)
  (call-leaf setw m 30 16777216)
  (call-leaf setw m 31 8388608)
  (return (call-leaf stio_fd m 320)))

;; A file that ends early fails the upload, but it is no driver error: with one staging buffer, with the second half of a
;; pair, and in the program itself, whose result word stays 0 and which still joins. A failed driver call is one.
(def- short_reads ((quick i64)) -> i64
  (let ((m i64 (call-leaf words 40)))
    (if (!= (call-leaf short_upload 70000 100 0 0) 0) (call-leaf fail (bytes "short read: succeeded or blamed the driver")))
    (if (not
          (and (= (call-leaf fd_step m 3 1 7) 1)
            (= (call-leaf w m 0) 8)
            (= (call-leaf w m 34) 1)
            (= (call-leaf w m 33) 0)))
      (call-leaf fail (bytes "short read: the second half doesn't join as a file error")))
    (call-leaf setw m 5 0)
    (if (not
          (and (= (call-leaf stio_fd m 320) 0)
            (= (call-leaf w m 8) 0)
            (= (call-leaf w m 34) 1)
            (= (call-leaf w m 33) 0)))
      (call-leaf fail (bytes "short read: the program doesn't end as a file error")))
    (if (not
          (and (= (call-leaf fd_step m 16 1 6) 1)
            (= (call-leaf w m 0) 8)
            (= (call-leaf w m 34) 1)
            (= (call-leaf w m 33) 0)))
      (call-leaf fail (bytes "short write: a paired download doesn't join as a file error")))
    (if (!= (call-leaf short_upload 70000 70000 2 999) 2) (call-leaf fail (bytes "fd upload: a driver error wasn't reported as one")))
    (call-leaf checkpoint (bytes "short reads") 4)
    (if (= quick 0)
      (progn
        (if (!= (call-leaf short_upload 68157440 8388708 0 0) 0)
          (call-leaf fail (bytes "short read: a pair succeeded or blamed the driver")))
        (call-leaf checkpoint (bytes "short read of a pair") 8)))
    (return (call-leaf c_free m))))

;; ---- Overlapped copies: streams 0x55 (compute), 0x61 (uploads), 0x62 (downloads); events 31 (upload done), 32 (compute
;; ready), 33 (download done) and 34 (compute done) ----

;; Whether a log of n rows holds the pair {stream, event}.
(def- logged ((table i64) (n i64) (c i64) (e i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (if (and (= (call-leaf w table (* i 2)) c) (= (call-leaf w table (+ (* i 2) 1)) e)) (return 1))
      (set! i (+ i 1)))
    (return 0)))
;; Whether event e was recorded on stream c.
(def- recorded ((c i64) (e i64)) -> i64
  (return (call-leaf logged (call-leaf get (offsetof Io recs)) (call-leaf get (offsetof Io rec_n)) c e)))
;; Whether stream c was told to wait for event e.
(def- waited ((c i64) (e i64)) -> i64
  (return (call-leaf logged (call-leaf get (offsetof Io waits)) (call-leaf get (offsetof Io wait_n)) c e)))

;; Two connected sockets, as a heap block of two ints.
(def- sockets () -> i64
  (let ((sv i64 (call-leaf zalloc 8)))
    (if (!= (call-leaf int (call-leaf c_socketpair 1 1 0 sv)) 0) (call-leaf fail (bytes "socketpair failed")))
    (return sv)))
;; Close the writing end, read the reply as a heap C string of up to 127 bytes, and close the other end.
(def- reply ((sv i64)) -> i64
  (let ((p i64 (call-leaf zalloc 128)))
    (call-leaf c_close (call-leaf ldw (+ sv 4)))
    (if (<= (call-leaf c_read (call-leaf ldw sv) p 127) 0) (call-leaf fail (bytes "no reply")))
    (call-leaf c_close (call-leaf ldw sv))
    (call-leaf c_free sv)
    (return p)))

;; An asynchronous download of b must be accepted with an OK reply.
(def- download_async ((b i64) (id i64)) -> i64
  (let* ((sv i64 (call-leaf sockets))
         (err i64 (call-leaf p_dl_async (call-leaf session) (call-leaf ldw (+ sv 4)) id b (call-leaf frame)))
         (p i64 (call-leaf reply sv)))
    (if (not (and (= err 0) (= (call-leaf starts p (bytes "OK ")) 1))) (call-leaf fail (bytes "async download wasn't accepted")))
    (return (call-leaf c_free p))))

;; Overlapped upload of b that the call itself joins.
(def- overlap ((b i64)) -> i64
  (return (call-leaf p_h2d_overlap (call-leaf session) b (call-leaf frame) 1 0 0)))

;; Name the copy streams and their events in the streams state.
(def- set_copy_streams () -> i64
  (let ((m i64 (call-leaf get (offsetof Io streams))))
    (call-leaf fset m (offsetof C RtCudaStreamsState.has_copy_streams) 1)
    (call-leaf fset m (offsetof C RtCudaStreamsState.h2d_stream) 0x61)
    (call-leaf fset m (offsetof C RtCudaStreamsState.d2h_stream) 0x62)
    (call-leaf fset m (offsetof C RtCudaStreamsState.h2d_done_ev) 31)
    (call-leaf fset m (offsetof C RtCudaStreamsState.d2h_ready_ev) 32)
    (call-leaf fset m (offsetof C RtCudaStreamsState.d2h_done_ev) 33)
    (return (call-leaf fset m (offsetof C RtCudaStreamsState.comp_done_ev) 34))))

;; Set the compute epoch, the completed epoch and the epoch of the last use of slot 1.
(def- set_epochs ((now i64) (done_ i64) (used i64)) -> i64
  (call-leaf st_set (offsetof C RtState.comp_epoch) now)
  (call-leaf st_set (offsetof C RtState.comp_completed_epoch) done_)
  (return (call-leaf fset (call-leaf slot_at 1) (offsetof C RtSlot.last_use_epoch) used)))

;; Whether an overlapped upload whose join the caller defers succeeds, returns its event and the epoch that the join
;; completes, and leaves `next` as the current epoch.
(def- overlap_deferred ((b i64) (epoch i64) (next i64)) -> i64
  (let ((ev i64 (call-leaf words 1))
        (ep i64 (call-leaf words 1))
        (ok i64 0))
    (call-leaf sto ep 99)
    (if (and
          (= (call-leaf p_h2d_overlap (call-leaf session) b (call-leaf frame) 1 ev ep) 0)
          (= (call-leaf ld ev) 31)
          (= (call-leaf ld ep) epoch)
          (= (call-leaf st_get (offsetof C RtState.comp_epoch)) next))
      (set! ok 1))
    (call-leaf c_free ev)
    (call-leaf c_free ep)
    (return ok)))

;; A download on its own stream waits for the compute stream and is waited for by it. An upload waits for that download
;; only if it writes a tensor that the download reads.
(def- download_fences ((b i64) (b2 i64)) -> i64
  (let ((other i64 (call-leaf track (call-leaf zalloc 64) 64))
        (s i64 0))
    (call-leaf download_async b 1)
    (if (not
          (and (= (call-leaf st_get (offsetof C RtState.comp_epoch)) 6)
            (= (call-leaf stage_get (offsetof C RtBulkStage.d2h_ready_epoch)) 5)
            (= (call-leaf stage_get (offsetof C RtBulkStage.d2h_pending)) 1)
            (= (call-leaf stage_get (offsetof C RtBulkStage.d2h_pending_count)) 1)
            (= (call-leaf ld (call-leaf fat (call-leaf stage) (offsetof C RtBulkStage.d2h_pending_handles)))
               (call-leaf fget (call-leaf entry_at b 0) (offsetof C RtBulkEntry.handle)))))
      (call-leaf fail (bytes "async download: wrong epoch or pending state")))
    (if (not
          (and (= (call-leaf recorded 0x55 32) 1)
            (= (call-leaf recorded 0x62 33) 1)
            (= (call-leaf waited 0x62 32) 1)
            (= (call-leaf waited 0x55 33) 1)))
      (call-leaf fail (bytes "async download: a fence is missing")))
    (call-leaf st_set (offsetof C RtState.comp_any_slot_epoch) 0)
    (call-leaf st_set (offsetof C RtState.comp_completed_epoch) 10)
    (call-leaf put (offsetof Io wait_n) 0)
    (if (not (and (= (call-leaf overlap b) 0) (= (call-leaf waited 0x61 33) 1)))
      (call-leaf fail (bytes "overlapped upload: doesn't wait for the download that reads its target")))
    (set! s (call-leaf set_slot 2 9 28 28 1 0 other))
    (call-leaf c_memcpy b2 b (call-leaf csize (offsetof C RtBulkBatch)))
    (call-leaf fset (call-leaf entry_at b2 0) (offsetof C RtBulkEntry.slot) s)
    (call-leaf fset (call-leaf entry_at b2 0) (offsetof C RtBulkEntry.dev_ptr) other)
    (call-leaf fset (call-leaf entry_at b2 0) (offsetof C RtBulkEntry.handle) 32770)
    (call-leaf put (offsetof Io wait_n) 0)
    (if (not
          (and (= (call-leaf overlap b2) 0)
            (= (call-leaf waited 0x61 33) 0)
            (= (call-leaf bool8 (call-leaf p_d2h_drain (call-leaf session))) 1)
            (= (call-leaf stage_get (offsetof C RtBulkStage.d2h_pending)) 0)))
      (call-leaf fail (bytes "overlapped upload: waits for an unrelated download, or the drain failed")))
    (return other)))

;; Epochs after overlapped copies. An upload over compute work ends that epoch, whether the caller defers the join, the
;; epoch was still 0, or the call joins. An upload that waits for nothing and an empty download end none.
(def- overlap_epochs () -> i64
  (let ((b i64 (call-leaf new_batch))
        (b2 i64 (call-leaf new_batch))
        (other i64 0))
    (call-leaf reset 0 0)
    (call-leaf shape 0 b 19)
    (call-leaf set_copy_streams)
    (set! other (call-leaf download_fences b b2))
    (call-leaf set_epochs 5 4 5)
    (if (= (call-leaf overlap_deferred b 5 6) 0) (call-leaf fail (bytes "overlapped upload: wrong epoch for a deferred join")))
    (call-leaf set_epochs 0 0 1)
    (if (= (call-leaf overlap_deferred b 1 2) 0) (call-leaf fail (bytes "overlapped upload: wrong epoch after epoch 0")))
    (call-leaf set_epochs 7 4 7)
    (if (not
          (and (= (call-leaf overlap b) 0)
            (= (call-leaf st_get (offsetof C RtState.comp_completed_epoch)) 7)
            (= (call-leaf st_get (offsetof C RtState.comp_epoch)) 8)))
      (call-leaf fail (bytes "overlapped upload: a join doesn't complete the epoch")))
    (call-leaf st_set (offsetof C RtState.comp_any_slot_epoch) 0)
    (call-leaf set_epochs 12 10 0)
    (if (= (call-leaf overlap_deferred b 0 12) 0) (call-leaf fail (bytes "overlapped upload: ends an epoch it doesn't wait for")))
    (call-leaf st_set (offsetof C RtState.comp_epoch) 0)
    (call-leaf download_async b 2)
    (if (not
          (and (= (call-leaf st_get (offsetof C RtState.comp_epoch)) 2)
            (= (call-leaf stage_get (offsetof C RtBulkStage.d2h_ready_epoch)) 1)
            (= (call-leaf bool8 (call-leaf p_d2h_drain (call-leaf session))) 1)))
      (call-leaf fail (bytes "async download: wrong epoch after epoch 0")))
    (call-leaf c_memcpy b2 b (call-leaf csize (offsetof C RtBulkBatch)))
    (call-leaf fset (call-leaf entry_at b2 0) (offsetof C RtBulkEntry.bytes) 0)
    (call-leaf st_set (offsetof C RtState.comp_epoch) 11)
    (call-leaf download_async b2 3)
    (if (not (and (= (call-leaf st_get (offsetof C RtState.comp_epoch)) 11)
                  (= (call-leaf stage_get (offsetof C RtBulkStage.d2h_pending)) 0)))
      (call-leaf fail (bytes "async download: an empty batch ends an epoch or stays pending")))
    (call-leaf c_free other)
    (call-leaf c_free b2)
    (call-leaf c_free b)
    (return (call-leaf done 1))))

;; ---- Staging ring and replies ----

;; Rows {sequence of the slot, completed sequence, stream of the slot, operation}. The program reuses a slot at once
;; (10, a plain copy) if its sequence, compared unsigned, has completed on the same stream, and else joins its event (6).
(const-table ring-cases (array u64 20)
  (10 10 0x55 10  11 10 0x55 6  10 10 0x66 6
   0x8000000000000000 0x8000000000000001 0x55 10  0x8000000000000001 1 0x55 6))

;; Run every ring case against slot 0.
(def- ring_reuse () -> i64
  (let ((b i64 (call-leaf new_batch)) (x i64 (call-leaf new_step)) (r i64 0) (i i64 0))
    (call-leaf reset 0 0)
    (call-leaf stage_set (offsetof C RtBulkStage.query) 0)
    (call-leaf stage_set (offsetof C RtBulkStage.param_fn) 0)
    (call-leaf shape 0 b 21)
    (set! r (call-leaf ring_at 0))
    (while (< i 5)
      (call-leaf stage_set (offsetof C RtBulkStage.next_slot) 0)
      (call-leaf stage_set (offsetof C RtBulkStage.done_stream) 0x55)
      (call-leaf stage_set (offsetof C RtBulkStage.done_seq) (table-ref ring-cases (+ (* i 4) 1)))
      (call-leaf fset r (offsetof C RtBulkSlotBuf.busy) 1)
      (call-leaf fset r (offsetof C RtBulkSlotBuf.stream) (table-ref ring-cases (+ (* i 4) 2)))
      (call-leaf fset r (offsetof C RtBulkSlotBuf.seq) (table-ref ring-cases (* i 4)))
      (if (!= (call-leaf first_op x b 113 (call-leaf fget b (offsetof C RtBulkBatch.size))
                                  (call-leaf fget r (offsetof C RtBulkSlotBuf.host)) 266759)
              (table-ref ring-cases (+ (* i 4) 3)))
        (call-leaf fail (bytes "staging ring: wrong decision to reuse a slot")))
      (set! i (+ i 1)))
    (call-leaf free_step x)
    (call-leaf c_free b)
    (return (call-leaf done 1))))

;; A reply in the SHM ring carries an output of 1 to 12 bytes behind its text, from CPU and from device memory.
(def- shm_outputs () -> i64
  (let ((cuda i64 0) (n i64 0))
    (while (< cuda 2)
      (set! n 1)
      (while (<= n 12)
        (call-leaf reset 0 0)
        (call-leaf st_set (offsetof C RtState.is_cuda) cuda)
        (let ((p i64 (call-leaf track (call-leaf alloc n) n)) (resp i64 (call-leaf zalloc 128)))
          (call-leaf set_mem 0 p)
          (call-leaf fill_want p n n cuda)
          (call-leaf set_slot 1 9 n n cuda (if (= cuda 1) 0 p) (if (= cuda 1) p 0))
          (call-leaf put_text resp (bytes "OK 1 32769\n"))
          (if (not (and (= (call-leaf u32 (call-leaf p_shm_append (call-leaf session) resp 11 128)) (+ 11 n))
                        (= (call-leaf same (+ resp 11) p n) 1)))
            (call-leaf fail (bytes "SHM reply: wrong length or output bytes")))
          (call-leaf c_free resp))
        (call-leaf done 1)
        (set! n (+ n 1)))
      (set! cuda (+ cuda 1)))
    (return 0)))

;; A part that ends before what is already done moves nothing back, and an error without a space becomes ERR_INTERNAL.
(def- small_replies () -> i64
  (call-leaf reset 0 0)
  (let ((p i64 (call-leaf new_pending 4 7)))
    (if (not (and (= (call-leaf int (call-leaf p_stage_enqueue (call-leaf session) p (call-leaf frame) 40)) 0)
                  (= (call-leaf fget p (offsetof C RtBulkPending.done)) 72)))
      (call-leaf fail (bytes "staged part: progress moved backwards")))
    (call-leaf c_free p)
    (call-leaf done 2))
  (let ((sv i64 (call-leaf sockets)) (reason i64 (call-leaf cstr (bytes "NOSPACE"))) (r i64 0))
    (call-leaf p_error (call-leaf ldw (+ sv 4)) 7 0 reason)
    (set! r (call-leaf reply sv))
    (if (not (and (= (call-leaf has r (bytes "ERR_INTERNAL")) 1) (= (call-leaf has r (bytes "invalid bulk error")) 1)))
      (call-leaf fail (bytes "error reply: a reason without a code isn't an internal error")))
    (call-leaf c_free reason)
    (return (call-leaf c_free r))))

;; ---- Epoch stamps and poisoning ----

;; A copy stamps its slots with the compute epoch, or with 1 before the first epoch.
(def- epoch_stamps () -> i64
  (let ((b i64 (call-leaf new_batch)))
    (call-leaf reset 0 0)
    (call-leaf st_set (offsetof C RtState.comp_epoch) 0)
    (call-leaf shape 0 b 31)
    (if (not (and (= (call-leaf copy_pinned b 1 0) 0) (= (call-leaf fget (call-leaf slot_at 1) (offsetof C RtSlot.last_use_epoch)) 1)))
      (call-leaf fail (bytes "epoch stamp: epoch 0 isn't stamped as 1")))
    (call-leaf st_set (offsetof C RtState.comp_epoch) 9)
    (if (not (and (= (call-leaf copy_pinned b 1 0) 0) (= (call-leaf fget (call-leaf slot_at 1) (offsetof C RtSlot.last_use_epoch)) 9)))
      (call-leaf fail (bytes "epoch stamp: wrong epoch")))
    (call-leaf done (call-leaf count_of b))
    (return (call-leaf c_free b))))

;; An override of rt_cuda_sync must have been used by the operation under test.
(def- override_used () -> i64
  (if (!= (call-leaf get (offsetof Io sync_override)) 0) (call-leaf fail (bytes "the operation never called rt_cuda_sync")))
  (return 0))

;; An in-order in-place upload of shape 4 with driver call f failing with rc, and the next join failing if `sync` isn't 0.
;; Returns 1 if the session ended poisoned with an error that says so, 0 if the bytes arrived.
(def- fused_upload ((b i64) (f i64) (rc i64) (sync i64)) -> i64
  (call-leaf reset f rc)
  (call-leaf put (offsetof Io sync_override) sync)
  (call-leaf shape 4 b 33)
  (let ((err i64 (call-leaf p_fused_upload (call-leaf session) b (call-leaf frame) 1 0 0 0)) (p i64 (call-leaf poisoned)))
    (call-leaf override_used)
    (if (= p 1)
      (if (= (call-leaf has err (bytes "ERR_SESSION_POISONED")) 0)
        (call-leaf fail (bytes "fused upload: poisoned the session without saying so")))
      (progn
        (if (!= err 0) (call-leaf fail (bytes "fused upload: failed on a live session")))
        (call-leaf verify b err 1 1 1 33)))
    (call-leaf done (call-leaf count_of b))
    (return p)))

;; A rejected first copy falls back to the ordinary one. A torn upload, a fatal error and a failed join poison the session.
(def- fused_poisoning () -> i64
  (let ((b i64 (call-leaf new_batch)))
    (if (!= (call-leaf fused_upload b 1 1 0) 0) (call-leaf fail (bytes "fused upload: a clean rejection poisoned the session")))
    (if (!= (call-leaf fused_upload b 2 1 0) 1) (call-leaf fail (bytes "fused upload: a torn upload left the session live")))
    (if (!= (call-leaf fused_upload b 1 999 0) 1) (call-leaf fail (bytes "fused upload: a fatal error left the session live")))
    (if (!= (call-leaf fused_upload b 1 1 999) 1) (call-leaf fail (bytes "fused upload: a failed join left the session live")))
    (return (call-leaf c_free b))))

;; Read back the quantizer's flag. The join answers `sync`, the session starts poisoned if `bad` is 1, and the driver has
;; no asynchronous download if `missing` is 1. The error is a timeout if `timeout` is 1, and else a poisoned session.
(def- flag_readback ((sync i64) (bad i64) (missing i64) (timeout i64)) -> i64
  (let ((flag i64 (call-leaf zalloc 4)) (ec i64 (call-leaf zalloc 64)) (eb i64 (call-leaf zalloc 256)))
    (call-leaf reset 0 0)
    (call-leaf st_set (offsetof C RtState.poisoned) bad)
    (if (= missing 1) (call-leaf st_set (offsetof C RtState.cu.cuMemcpyDtoHAsync_v2) 0))
    (call-leaf put (offsetof Io sync_override) sync)
    (if (!= (call-leaf bool8 (call-leaf p_quant_join (call-leaf session) flag ec eb 256)) 0)
      (call-leaf fail (bytes "flag readback: succeeded although the join failed")))
    (if (!= (if (= timeout 1) (call-leaf is ec (bytes "ERR_DIST_TIMEOUT")) (call-leaf is ec (bytes "ERR_SESSION_POISONED"))) 1)
      (call-leaf fail (bytes "flag readback: wrong error code")))
    (if (!= (call-leaf poisoned) (- 1 timeout)) (call-leaf fail (bytes "flag readback: wrong poison state")))
    (call-leaf override_used)
    (call-leaf done 0)
    (call-leaf c_free flag)
    (call-leaf c_free ec)
    (return (call-leaf c_free eb))))

;; Every fence, reply and poisoning check. 0x7fff0d17 is RT_CUDA_ERROR_DIST_TIMEOUT: a join that timed out behind another
;; process leaves a live session live.
(def- fence_checks ((quick i64)) -> i64
  (call-leaf user_stream_joins)
  (call-leaf checkpoint (bytes "user streams") 2)
  (call-leaf shrunken_mapping)
  (call-leaf checkpoint (bytes "shrunken mapping") 3)
  (call-leaf short_reads quick)
  (call-leaf overlap_epochs)
  (call-leaf checkpoint (bytes "overlapped copies") 5)
  (call-leaf ring_reuse)
  (call-leaf shm_outputs)
  (call-leaf small_replies)
  (call-leaf checkpoint (bytes "staging ring and replies") 6)
  (call-leaf epoch_stamps)
  (call-leaf fused_poisoning)
  (call-leaf flag_readback 0x7fff0d17 0 0 1)
  (call-leaf flag_readback 0x7fff0d17 1 0 0)
  (call-leaf flag_readback 999 0 0 0)
  (call-leaf flag_readback 0 0 1 0)
  (return (call-leaf checkpoint (bytes "epochs and poisoning") 7)))
