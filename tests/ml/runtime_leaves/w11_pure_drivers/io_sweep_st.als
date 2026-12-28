;;; tests/ml/runtime_leaves/w11_pure_drivers/io_sweep_st.als -- Part 4 of the I/O step driver: fault sweeps of the
;;; SafeTensors uploads and of a commit of two tensors to a file.

;; One run of the sweep: its inputs, and the records it hands to the runtime.
(struct-layout Run
  (kind u64) (pin u64) (ref u64) (dev u64) (size u64) (st u64) (sh u64) (code u64) (text u64) (map u64))

;; Read a word of a run.
(def- rget ((r i64) (o i64)) -> i64 (return (call-leaf ld (+ r o))))
;; Write a word of a run.
(def- rput ((r i64) (o i64) (v i64)) -> i64 (return (call-leaf sto (+ r o) v)))

;; A SafeTensors session state whose staging is set up: two pinned buffers with events 11 and 12, or none.
(def- new_st_state ((pin i64)) -> i64
  (let ((s i64 (call-leaf zalloc (call-leaf csize (offsetof C RtStState)))) (i i64 0))
    (call-leaf fset s (offsetof C RtStState.pinned_tried) 1)
    (while (and (= pin 1) (< i 2))
      (let ((p i64 (call-leaf alloc 33554432)))
        (call-leaf c_memset p 0xA5 33554432)
        (call-leaf setw (call-leaf fat s (offsetof C RtStState.pinned)) i (call-leaf track p 33554432))
        (call-leaf setw (call-leaf fat s (offsetof C RtStState.ev)) i (+ i 11)))
      (set! i (+ i 1)))
    (return s)))

;; Free that state. 33554432 above is RT_ST_CHUNK.
(def- free_st_state ((s i64)) -> i64
  (call-leaf c_free (call-leaf w (call-leaf fat s (offsetof C RtStState.pinned)) 0))
  (call-leaf c_free (call-leaf w (call-leaf fat s (offsetof C RtStState.pinned)) 1))
  (return (call-leaf c_free s)))

;; A shard record for a mapped file of n bytes with its data at off.
(def- new_shard ((fd i64) (map i64) (n i64) (off i64)) -> i64
  (let ((s i64 (call-leaf zalloc (call-leaf csize (offsetof C RtStShard)))))
    (call-leaf fset s (offsetof C RtStShard.fd) fd)
    (call-leaf fset s (offsetof C RtStShard.map) map)
    (call-leaf fset s (offsetof C RtStShard.map_len) n)
    (call-leaf fset s (offsetof C RtStShard.header_len) 0)
    (call-leaf fset s (offsetof C RtStShard.data_off) off)
    (call-leaf fset s (offsetof C RtStShard.data_len) (- n off))
    (return s)))

;; Two byte ranges. The second upload starts while the first still occupies both pinned buffers.
(def- st_bytes ((r i64)) -> i64
  (let ((st i64 (call-leaf session)) (s i64 (call-leaf rget r (offsetof Run st))) (sh i64 (call-leaf rget r (offsetof Run sh)))
        (dev i64 (call-leaf rget r (offsetof Run dev))) (z i64 (call-leaf rget r (offsetof Run size)))
        (ec i64 (call-leaf rget r (offsetof Run code))) (eb i64 (call-leaf rget r (offsetof Run text))))
    (if (= (call-leaf bool8 (call-leaf p_st_upload st s sh 5 (- z 5) dev 0 ec eb 256)) 0) (return 0))
    (return (call-leaf bool8 (call-leaf p_st_upload st s sh 1000 70000 (+ dev (- z 70000)) 0 ec eb 256)))))

;; 7,000 rows of 1,000 bytes at a source stride of 4,096, packed (kind 1) or padded to 1,024 (kind 2).
(def- st_rows ((r i64)) -> i64
  (return (call-leaf bool8
            (call-leaf p_st_rows (call-leaf session) (call-leaf rget r (offsetof Run st)) (call-leaf rget r (offsetof Run sh))
                       9 7000 4096 100 1000 (if (= (call-leaf rget r (offsetof Run kind)) 2) 1024 1000)
                       (call-leaf rget r (offsetof Run dev)) (call-leaf rget r (offsetof Run code))
                       (call-leaf rget r (offsetof Run text)) 256))))

;; Entry i of a writer: name bytes [name, name + 1), one dimension of n elements.
(def- set_writer_rec ((recs i64) (i i64) (name i64) (n i64) (handle i64)) -> i64
  (let ((e i64 (+ recs (* i (call-leaf csize (offsetof C RtStWriterRec))))))
    (call-leaf fset e (offsetof C RtStWriterRec.name_off) name)
    (call-leaf fset e (offsetof C RtStWriterRec.name_len) 1)
    (call-leaf fset e (offsetof C RtStWriterRec.rank) 1)
    (call-leaf setw (call-leaf fat e (offsetof C RtStWriterRec.shape)) 0 n)
    (return (call-leaf fset e (offsetof C RtStWriterRec.handle) handle))))

;; A writer for path "o" with the tensors named a (slot 1, z bytes on the device) and b (slot 2, 3 bytes on the host).
(def- new_writer ((recs i64) (names i64)) -> i64
  (let ((p i64 (call-leaf zalloc (call-leaf csize (offsetof C RtStWriter)))))
    (call-leaf fset p (offsetof C RtStWriter.n) 2)
    (call-leaf fset p (offsetof C RtStWriter.cap) 2)
    (call-leaf fset p (offsetof C RtStWriter.entries) recs)
    (call-leaf fset p (offsetof C RtStWriter.name_pool) names)
    (call-leaf fset p (offsetof C RtStWriter.name_len) 4)
    (call-leaf fset p (offsetof C RtStWriter.in_use) 1)
    (call-leaf stob (call-leaf fat p (offsetof C RtStWriter.path)) 111)
    (return p)))

;; Heap text of `a` followed by the heap text b, which it frees.
(def- join_text ((a i64) (b i64)) -> i64
  (let* ((n i64 (call-leaf c_strlen a)) (m i64 (call-leaf c_strlen b)) (p i64 (call-leaf zalloc (+ (+ n m) 1))))
    (call-leaf c_memcpy p a n)
    (call-leaf c_memcpy (+ p n) b m)
    (call-leaf c_free b)
    (return p)))

;; A new directory under TMPDIR, or /tmp if that isn't set. Returns its heap path.
(def- new_dir () -> i64
  (let* ((name i64 (call-leaf cstr (bytes "TMPDIR"))) (base i64 (call-leaf c_getenv name)) (tmp i64 (call-leaf cstr (bytes "/tmp")))
         (p i64 0))
    (if (= base 0) (set! base tmp))
    (if (= (call-leaf ldb base) 0) (set! base tmp))
    (set! p (call-leaf join_text base (call-leaf cstr (bytes "/m18_io_steps_XXXXXX"))))
    (if (= (call-leaf c_mkdtemp p) 0) (call-leaf fail (bytes "mkdtemp failed")))
    (call-leaf c_free name)
    (call-leaf c_free tmp)
    (return p)))

;; Check the committed file: a header, z bytes of tensor a, then 3 bytes of tensor b, with its size reported in `pay`.
(def- check_saved ((fd i64) (pay i64) (ref i64) (z i64)) -> i64
  (let* ((n i64 (call-leaf c_lseek fd 0 2))
         (m i64 (call-leaf map_file fd n 2))
         (at_a i64 (- (- n z) 3)))
    (if (not
          (and (= (call-leaf c_strtoull pay 0 10) n)
            (= (call-leaf same (+ m at_a) ref z) 1)
            (= (call-leaf same (+ (+ m at_a) z) ref 3) 1)))
      (call-leaf fail (bytes "save: wrong size or bytes in the committed file")))
    (return (call-leaf c_munmap m n))))

;; Commit both tensors to a new directory. The file exists exactly when the commit succeeded, and nothing else stays there.
(def- st_save ((r i64)) -> i64
  (let* ((st i64 (call-leaf session)) (z i64 (call-leaf rget r (offsetof Run size))) (ref i64 (call-leaf rget r (offsetof Run ref)))
         (dev i64 (call-leaf rget r (offsetof Run dev))) (dir i64 (call-leaf new_dir))
         (out i64 (call-leaf join_text dir (call-leaf cstr (bytes "/o"))))
         (names i64 (call-leaf zalloc 4)) (recs i64 (call-leaf zalloc (* 2 (call-leaf csize (offsetof C RtStWriterRec)))))
         (writer i64 (call-leaf new_writer recs names)) (pay i64 (call-leaf zalloc 64))
         (dir_fd i64 (call-leaf int (call-leaf c_open dir 0))) (ok i64 0))
    (call-leaf stob names 97)
    (call-leaf stob (+ names 2) 98)
    (call-leaf set_writer_rec recs 0 0 z 32769)
    (call-leaf set_writer_rec recs 1 2 3 32770)
    (call-leaf set_slot 1 9 z z 1 0 dev)
    (call-leaf set_slot 2 9 3 3 0 ref 0)
    (call-leaf c_memcpy dev ref z)
    (call-leaf c_memcpy (call-leaf fat st (offsetof C RtState.session_dir)) dir (+ (call-leaf c_strlen dir) 1))
    (call-leaf fset st (offsetof C RtState.dir_fd) dir_fd)
    (set! ok (call-leaf bool8 (call-leaf p_st_commit st (call-leaf rget r (offsetof Run st)) writer pay 64
                                         (call-leaf rget r (offsetof Run code)) (call-leaf rget r (offsetof Run text)) 256)))
    (let ((fd i64 (call-leaf int (call-leaf c_open out 0))))
      (if (!= (if (< fd 0) 0 1) ok) (call-leaf fail (bytes "save: the output file doesn't match the result")))
      (if (= ok 1)
        (progn
          (call-leaf check_saved fd pay ref z)
          (call-leaf c_close fd)
          (call-leaf c_unlink out))))
    (call-leaf c_close dir_fd)
    (if (!= (call-leaf int (call-leaf c_rmdir dir)) 0) (call-leaf fail (bytes "save: a temporary file was left behind")))
    (call-leaf c_free dir)
    (call-leaf c_free out)
    (call-leaf c_free names)
    (call-leaf c_free recs)
    (call-leaf c_free writer)
    (call-leaf c_free pay)
    (return ok)))

;; Device bytes after a successful upload. Padding between padded rows is zero.
(def- check_loaded ((r i64)) -> i64
  (let ((kind i64 (call-leaf rget r (offsetof Run kind))) (ref i64 (call-leaf rget r (offsetof Run ref)))
        (dev i64 (call-leaf rget r (offsetof Run dev)))
        (z i64 (call-leaf rget r (offsetof Run size))) (row i64 0))
    (if (and (= (call-leaf rget r (offsetof Run pin)) 0) (!= (call-leaf in_flight) 0))
      (call-leaf fail (bytes "load: heap staging left DMA in flight")))
    (call-leaf land_all)
    (if (= kind 0)
      (progn
        (if (not (and (= (call-leaf same dev (+ ref 5) (- z 70005)) 1) (= (call-leaf same (+ dev (- z 70000)) (+ ref 1000) 70000) 1)))
          (call-leaf fail (bytes "load: wrong bytes in a byte range")))
        (return 0)))
    (let ((stride i64 (if (= kind 2) 1024 1000)))
      (while (< row 7000)
        (let ((d i64 (+ dev (* row stride))))
          (if (= (call-leaf same d (+ (+ ref 109) (* row 4096)) 1000) 0) (call-leaf fail (bytes "load: wrong bytes in a row")))
          (if (= (call-leaf all_bytes (+ d 1000) (- stride 1000) 0) 0) (call-leaf fail (bytes "load: padding isn't zero"))))
        (set! row (+ row 1))))
    (return 0)))

;; One session of sweep_st on the file t. Returns whether the operation succeeded.
(def- st_run ((r i64) (tp i64)) -> i64
  (let* ((z i64 (call-leaf rget r (offsetof Run size)))
         (dev i64 (call-leaf track (call-leaf rget r (offsetof Run dev)) z))
         (kind i64 (call-leaf rget r (offsetof Run kind)))
         (s i64 0)
         (map i64 0)
         (sh i64 0)
         (ok i64 0)
         (pend i64 0))
    (call-leaf c_memset dev 0x5A z)
    (set! s (call-leaf new_st_state (call-leaf rget r (offsetof Run pin))))
    (set! pend (call-leaf fat s (offsetof C RtStState.ev_pending)))
    (set! map (call-leaf track (call-leaf map_file (call-leaf fd_of tp) z 1) z))
    (set! sh (call-leaf new_shard (call-leaf fd_of tp) map z 8))
    (call-leaf rput r (offsetof Run st) s)
    (call-leaf rput r (offsetof Run sh) sh)
    (call-leaf rput r (offsetof Run code) (call-leaf zalloc 64))
    (call-leaf rput r (offsetof Run text) (call-leaf zalloc 256))
    (set! ok
      (cond
        ((= kind 0) (call-leaf st_bytes r))
        ((< kind 3) (call-leaf st_rows r))
        (t (call-leaf st_save r))))
    (call-leaf mix_text (call-leaf rget r (offsetof Run text)))
    (call-leaf mix ok)
    (call-leaf mix (call-leaf poisoned))
    (call-leaf mix (call-leaf ldb pend))
    (call-leaf mix (call-leaf ldb (+ pend 1)))
    (call-leaf mix (call-leaf fget s (offsetof C RtStState.bytes_loaded)))
    (if (and (= ok 1) (< kind 3)) (call-leaf check_loaded r))
    (call-leaf c_munmap map z)
    (call-leaf c_free (call-leaf rget r (offsetof Run code)))
    (call-leaf c_free (call-leaf rget r (offsetof Run text)))
    (call-leaf c_free sh)
    (call-leaf free_st_state s)
    (return ok)))

;; kind: 0 bytes, 1 rows, 2 padded rows, 3 save. The file has 33 MiB + 5 bytes, one staging chunk and a bit.
(def- sweep_st ((kind i64) (pin i64)) -> i64
  (let ((n i64 0) (round i64 0) (f i64 0) (z i64 34603013) (r i64 (call-leaf zalloc (sizeof Run))) (tp i64 (call-leaf temp_file)))
    (call-leaf rput r (offsetof Run kind) kind)
    (call-leaf rput r (offsetof Run pin) pin)
    (call-leaf rput r (offsetof Run size) z)
    (call-leaf rput r (offsetof Run ref) (call-leaf alloc z))
    (call-leaf rput r (offsetof Run dev) (call-leaf alloc z))
    (call-leaf fill_want (call-leaf rget r (offsetof Run ref)) z 6 2)
    (call-leaf fill_file (call-leaf fd_of tp) (call-leaf rget r (offsetof Run ref)) z)
    (while (< round 2)
      (set! f 0)
      (while (<= f (+ n 1))
        (call-leaf reset f (call-leaf fault_rc round 1))
        (let ((ok i64 (call-leaf st_run r tp)))
          (if (and (= f 0) (= round 0))
            (progn
              (if (= ok 0) (call-leaf fail (bytes "SafeTensors transfer failed without a fault")))
              (set! n (call-leaf get (offsetof Io calls))))))
        (call-leaf done 0)
        (set! f (+ f 1)))
      (set! round (+ round 1)))
    (call-leaf c_fclose tp)
    (call-leaf c_free (call-leaf rget r (offsetof Run ref)))
    (call-leaf c_free (call-leaf rget r (offsetof Run dev)))
    (call-leaf c_free r)
    (return n)))
