;;; tests/ml/runtime_leaves/w11_pure_drivers/io_sweeps.als -- Part 3 of the I/O step driver: sweeps that run one operation
;;; once without a fault, count its driver calls and then repeat it with each call failing in turn.
;;;
;;; A sweep returns the number of calls of the clean run. Every run adds its calls, result and counters to the trace hash.

;; Injected results of a sweep: a rejection that leaves the device usable, then a fatal one.
(def- fault_rc ((round i64) (soft i64)) -> i64 (return (if (= round 0) soft 999)))

;; Copy shape k. mode: 0 download, 1 new upload, 2 in-place upload. A small upload repeats until it wraps the staging ring.
(def- sweep_copy ((k i64) (mode i64) (pinned i64)) -> i64
  (let ((n i64 0) (round i64 0) (f i64 0) (b i64 (call-leaf new_batch)) (small i64 (if (and (!= mode 0) (< k 4)) 1 0)))
    (while (< round 2)
      (set! f 0)
      (while (<= f (+ n 1))
        (call-leaf reset f (call-leaf fault_rc round 1))
        (call-leaf shape k b k)
        (call-leaf copy_rounds k b mode pinned small)
        (if (and (= f 0) (= round 0)) (set! n (call-leaf get (offsetof Io calls))))
        (call-leaf done (call-leaf count_of b))
        (set! f (+ f 1)))
      (set! round (+ round 1)))
    (call-leaf c_free b)
    (return n)))

;; One session of sweep_copy: ten small uploads or one other copy, verified at the end or at the first error.
(def- copy_rounds ((k i64) (b i64) (mode i64) (pinned i64) (small i64)) -> i64
  (let ((rep i64 0)
        (up i64 (if (= mode 0) 0 1))
        (into i64 (if (= mode 2) 1 0)))
    (while (< rep (if (= small 1) 10 1))
      (let ((err i64 (call-leaf p_copy (call-leaf session) b (call-leaf frame) up pinned into)))
        (call-leaf result err)
        (if (or (= rep 9) (= small 0) (!= err 0))
          (progn
            (call-leaf verify b err up into (- 1 small) k)
            (if (!= err 0) (return 0)))))
      (set! rep (+ rep 1)))
    (return 0)))

;; The chunked copy through two halves of a staging buffer. It may decline before it has queued anything.
(def- sweep_pipe ((up i64)) -> i64
  (let ((n i64 0) (round i64 0) (f i64 0) (b i64 (call-leaf new_batch)))
    (while (< round 2)
      (set! f 0)
      (while (<= f (+ n 1))
        (call-leaf reset f (call-leaf fault_rc round 801))
        (call-leaf shape 5 b 3)
        (let ((err i64 (call-leaf p_pipe (call-leaf session) b (call-leaf frame) up up)))
          (if (= err (call-leaf get (offsetof Io pipe_na)))
            (call-leaf mix 5)
            (progn
              (call-leaf result err)
              (call-leaf verify b err up up 1 3))))
        (if (and (= f 0) (= round 0)) (set! n (call-leaf get (offsetof Io calls))))
        (call-leaf done (call-leaf count_of b))
        (set! f (+ f 1)))
      (set! round (+ round 1)))
    (call-leaf c_free b)
    (return n)))

;; A pending staged upload of shape k, whose batch it holds, with everything before the payload already done.
(def- new_pending ((k i64) (seed i64)) -> i64
  (let ((p i64 (call-leaf zalloc (call-leaf csize (offsetof C RtBulkPending)))))
    (call-leaf shape k (call-leaf fat p (offsetof C RtBulkPending.b)) seed)
    (call-leaf fset p (offsetof C RtBulkPending.done) 72)
    (return p)))

;; An upload that arrives in three parts, each enqueued behind the staging event.
(def- sweep_part () -> i64
  (let ((n i64 0) (f i64 0))
    (while (<= f (+ n 1))
      (call-leaf reset f 1)
      (let* ((p i64 (call-leaf new_pending 4 7)) (b i64 (call-leaf fat p (offsetof C RtBulkPending.b)))
             (size i64 (call-leaf fget b (offsetof C RtBulkBatch.size))) (rc i64 0) (i i64 1))
        (call-leaf fset (call-leaf stage) (offsetof C RtBulkStage.stage_event) 9)
        (while (and (<= i 3) (= rc 0))
          (set! rc (call-leaf int (call-leaf p_stage_enqueue (call-leaf session) p (call-leaf frame)
                                             (+ 72 (udiv (* (- size 72) i) 3)))))
          (call-leaf mix rc)
          (call-leaf mix (call-leaf fget p (offsetof C RtBulkPending.done)))
          (call-leaf mix (call-leaf fget p (offsetof C RtBulkPending.queued)))
          (call-leaf mix (call-leaf fget p (offsetof C RtBulkPending.event_recorded)))
          (set! i (+ i 1)))
        (call-leaf put (offsetof Io fail_at) 0)
        (call-leaf land_all)
        (if (= rc 0) (call-leaf verify b 0 1 1 1 7))
        (if (= f 0) (set! n (call-leaf get (offsetof Io calls))))
        (call-leaf c_free p))
      (call-leaf done 2)
      (set! f (+ f 1)))
    (return n)))

;; Write n bytes to the start of an open file and rewind it.
(def- fill_file ((fd i64) (p i64) (n i64)) -> i64
  (if (or (= (call-leaf bool8 (call-leaf p_write_all fd p n)) 0) (!= (call-leaf c_lseek fd 0 0) 0))
    (call-leaf fail (bytes "cannot fill a temporary file")))
  (return 0))

;; Anonymous temporary file as a FILE pointer.
(def- temp_file () -> i64
  (let ((tp i64 (call-leaf c_tmpfile)))
    (if (= tp 0) (call-leaf fail (bytes "tmpfile failed")))
    (return tp)))
;; Its file descriptor.
(def- fd_of ((tp i64)) -> i64 (return (call-leaf int (call-leaf c_fileno tp))))

;; Read-only shared or private mapping of the first n bytes of a file. 1 is PROT_READ, how is MAP_SHARED 1 or MAP_PRIVATE 2.
(def- map_file ((fd i64) (n i64) (how i64)) -> i64
  (let ((m i64 (call-leaf c_mmap 0 n 1 how fd 0)))
    (if (= m -1) (call-leaf fail (bytes "mmap failed")))
    (return m)))

;; Whether a file has exactly the n bytes at p.
(def- file_is ((fd i64) (p i64) (n i64)) -> i64
  (if (!= (call-leaf c_lseek fd 0 2) n) (return 0))
  (if (= n 0) (return 1))
  (let* ((m i64 (call-leaf map_file fd n 1)) (ok i64 (call-leaf same m p n)))
    (call-leaf c_munmap m n)
    (return ok)))

;; One upload of z bytes from a file. Returns the result bit and the error-kind bit << 1.
(def- fd_up ((fd i64) (ref i64) (z i64) (pin i64)) -> i64
  (let ((to i64 (call-leaf mem 0)) (ce i64 (call-leaf zalloc 1)) (ok i64 0) (kind i64 0))
    (call-leaf c_memset to 0 z)
    (call-leaf fill_file fd ref z)
    (set! ok (call-leaf bool8 (call-leaf p_fd_upload (call-leaf session) to z fd ce)))
    (set! kind (call-leaf bool8 (call-leaf ldb ce)))
    (call-leaf c_free ce)
    (if (= ok 1)
      (progn
        (if (not (and (= (call-leaf in_flight) 0) (= kind 0)))
          (call-leaf fail (bytes "fd upload: success with DMA in flight or a driver error")))
        (if (= (call-leaf same to ref z) 0) (call-leaf fail (bytes "fd upload: wrong device bytes"))))
      (if (not (or (= kind 1) (= pin 1))) (call-leaf fail (bytes "fd upload: heap staging failed without a driver error"))))
    (return (+ ok (shl kind 1)))))

;; One download of z bytes to a file, checked against the size and bytes of that file.
(def- fd_down ((fd i64) (ref i64) (z i64)) -> i64
  (call-leaf c_memcpy (call-leaf mem 0) ref z)
  (let ((ok i64 (call-leaf bool8 (call-leaf p_fd_download (call-leaf session) (call-leaf mem 0) z fd))))
    (if (and (= ok 1) (= (call-leaf file_is fd ref z) 0))
      (call-leaf fail (bytes "fd download: wrong file size or bytes")))
    (return ok)))

;; Whole-file transfers of z bytes with pinned (pin 1) or heap staging.
(def- sweep_fd ((z i64) (up i64) (pin i64)) -> i64
  (let ((n i64 0) (round i64 0) (f i64 0) (ref i64 (call-leaf alloc (+ z 1))))
    (call-leaf set_mem 0 (call-leaf alloc (+ z 1)))
    (call-leaf fill_want ref z 5 1)
    (while (< round 2)
      (set! f 0)
      (while (<= f (+ n 1))
        (call-leaf reset f (call-leaf fault_rc round 1))
        (if (= pin 0) (call-leaf fset (call-leaf stage) (offsetof C RtBulkStage.alloc) 0))
        (call-leaf track (call-leaf mem 0) (+ z 1))
        (let* ((tp i64 (call-leaf temp_file)) (fd i64 (call-leaf fd_of tp))
               (r i64 (if (= up 1) (call-leaf fd_up fd ref z pin) (call-leaf fd_down fd ref z))))
          (call-leaf mix (bit-and r 1))
          (call-leaf mix (shr r 1))
          (call-leaf mix (call-leaf poisoned))
          (if (and (= f 0) (= round 0))
            (progn
              (if (= (bit-and r 1) 0) (call-leaf fail (bytes "fd transfer failed without a fault")))
              (set! n (call-leaf get (offsetof Io calls)))))
          (call-leaf c_fclose tp))
        (call-leaf done 0)
        (set! f (+ f 1)))
      (set! round (+ round 1)))
    (call-leaf c_free ref)
    (call-leaf c_free (call-leaf mem 0))
    (return n)))

;; A full disk must fail the download even though every driver call succeeds.
(def- full_disk () -> i64
  (let* ((path i64 (call-leaf cstr (bytes "/dev/full")))
         (fd i64 (call-leaf int (call-leaf c_open path 1))))
    (call-leaf c_free path)
    (if (< fd 0) (return 0))
    (call-leaf reset 0 0)
    (call-leaf set_mem 0 (call-leaf track (call-leaf zalloc 70000) 70000))
    (if (not
          (and
            (= (call-leaf bool8 (call-leaf p_fd_download (call-leaf session) (call-leaf mem 0) 70000 fd)) 0)
            (= (call-leaf poisoned) 0)
            (= (call-leaf in_flight) 0)))
      (call-leaf fail (bytes "fd download: a full disk went unnoticed")))
    (call-leaf c_close fd)
    (return (call-leaf done 1))))

;; Lists of copies between fences on a stream of their own: one call per copy, the batch call, and a batch call that the
;; driver doesn't support.
(def- sweep_dma () -> i64
  (let ((n i64 0) (b8 i64 0) (f i64 0) (b i64 (call-leaf new_batch)))
    (while (< b8 3)
      (set! f 0)
      (while (<= f (+ n 1))
        (call-leaf put (offsetof Io batch_mode) b8)
        (call-leaf reset f 1)
        (let ((dl i64 (call-leaf alloc (call-leaf csize (offsetof C RtBulkDmaLists)))) (queued i64 (call-leaf zalloc 1)) (rc i64 0)
              (dn i64 (call-leaf csize (offsetof C RtBulkDmaLists))))
          (call-leaf shape 6 b 1)
          (call-leaf fset b (offsetof C RtBulkBatch.count) 4)
          (if (!= (call-leaf bio_as_build_dma_lists b (* 4 (call-leaf csize (offsetof C RtBulkEntry))) dl dn
                             (call-leaf frame) 1) 2)
            (call-leaf fail (bytes "DMA lists: two of the four entries hold bytes")))
          (set! rc (call-leaf int (call-leaf p_stream_dma (call-leaf session) 3 1 2 3 dl 1 4 1 queued)))
          (call-leaf mix rc)
          (call-leaf mix (call-leaf bool8 (call-leaf ldb queued)))
          (call-leaf mix (if (= (call-leaf fget (call-leaf stage) (offsetof C RtBulkStage.copy_batch)) 0) 0 1))
          (if (= f 0)
            (progn
              (if (not (and (= rc 0) (= (call-leaf ldb queued) 1))) (call-leaf fail (bytes "fenced DMA failed without a fault")))
              (set! n (call-leaf get (offsetof Io calls)))))
          (call-leaf c_free dl)
          (call-leaf c_free queued))
        (call-leaf done 5)
        (set! f (+ f 1)))
      (set! b8 (+ b8 1)))
    (call-leaf put (offsetof Io batch_mode) 0)
    (call-leaf c_free b)
    (return n)))
