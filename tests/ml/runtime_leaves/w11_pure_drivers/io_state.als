;;; tests/ml/runtime_leaves/w11_pure_drivers/io_state.als -- Part 1 of the I/O step driver: C imports, memory access, the
;;; state block, checks, access to C records, the call trace and the queue of copies in flight.
;;;
;;; io_build.aln joins io_fields, io_state, io_mock, io_sweeps, io_sweep_st, io_contracts, io_quant, io_fences and io_main into
;;; one Typed Alien-S module. The runtime calls the driver back without a context argument, so the state is a heap block whose
;;; address io_cell.als keeps.

(extern-leaf io_root () -> i64)
(extern-leaf io_root_set ((p i64)) -> i64)

;; C library.
(extern-leaf c_malloc "malloc" ((n i64)) -> i64)
(extern-leaf c_calloc "calloc" ((n i64) (k i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_memset "memset" ((p i64) (v i64) (n i64)) -> i64)
(extern-leaf c_memcpy "memcpy" ((d i64) (s i64) (n i64)) -> i64)
(extern-leaf c_memmove "memmove" ((d i64) (s i64) (n i64)) -> i64)
(extern-leaf c_memcmp "memcmp" ((a i64) (b i64) (n i64)) -> i64)
(extern-leaf c_strlen "strlen" ((s i64)) -> i64)
(extern-leaf c_strtoull "strtoull" ((s i64) (end i64) (base i64)) -> i64)
(extern-leaf c_getenv "getenv" ((name i64)) -> i64)
(extern-leaf c_exit "exit" ((rc i64)) -> i64)
(extern-leaf c_dlsym "dlsym" ((h i64) (name i64)) -> i64)
(extern-leaf c_open "open" ((path i64) (flags i64)) -> i64)
(extern-leaf c_close "close" ((fd i64)) -> i64)
(extern-leaf c_read "read" ((fd i64) (p i64) (n i64)) -> i64)
(extern-leaf c_write "write" ((fd i64) (p i64) (n i64)) -> i64)
(extern-leaf c_lseek "lseek" ((fd i64) (off i64) (whence i64)) -> i64)
(extern-leaf c_ftruncate "ftruncate" ((fd i64) (n i64)) -> i64)
(extern-leaf c_mmap "mmap" ((a i64) (n i64) (prot i64) (flags i64) (fd i64) (off i64)) -> i64)
(extern-leaf c_munmap "munmap" ((a i64) (n i64)) -> i64)
(extern-leaf c_tmpfile "tmpfile" () -> i64)
(extern-leaf c_fileno "fileno" ((f i64)) -> i64)
(extern-leaf c_fclose "fclose" ((f i64)) -> i64)
(extern-leaf c_mkdtemp "mkdtemp" ((path i64)) -> i64)
(extern-leaf c_rmdir "rmdir" ((path i64)) -> i64)
(extern-leaf c_unlink "unlink" ((path i64)) -> i64)
(extern-leaf c_socketpair "socketpair" ((dom i64) (ty i64) (proto i64) (sv i64)) -> i64)

;; Static functions of ext/ml/alien_ml_rt.c. io_build.aln gives each a global alias with the prefix io_ when it assembles
;; that file, because their own names are local to it and Typed Alien-S reserves the prefix rt_.
(extern-leaf p_sync "io_rt_cuda_sync" ((st i64)) -> i64)
(extern-leaf p_copy "io_rt_bulk_copy" ((st i64) (b i64) (buf i64) (up i64) (pin i64) (into i64)) -> i64)
(extern-leaf p_pipe "io_rt_bulk_pipe_xfer" ((st i64) (b i64) (buf i64) (up i64) (into i64)) -> i64)
(extern-leaf p_stage_enqueue "io_rt_bulk_stage_enqueue" ((st i64) (p i64) (buf i64) (upto i64)) -> i64)
(extern-leaf p_stream_dma "io_rt_bulk_stream_dma"
  ((st i64) (cs i64) (rec i64) (wait i64) (wait2 i64) (dl i64) (up i64) (post i64) (comp i64) (queued i64)) -> i64)
(extern-leaf p_fd_upload "io_rt_cuda_upload_from_fd" ((st i64) (dst i64) (n i64) (fd i64) (ce i64)) -> i64)
(extern-leaf p_fd_download "io_rt_cuda_download_to_fd" ((st i64) (src i64) (n i64) (fd i64)) -> i64)
(extern-leaf p_write_all "io_rt_write_file_all" ((fd i64) (p i64) (n i64)) -> i64)
(extern-leaf p_st_upload "io_rt_st_upload"
  ((st i64) (s i64) (sh i64) (off i64) (n i64) (dst i64) (host i64) (ec i64) (eb i64) (en i64)) -> i64)
(extern-leaf p_st_rows "io_rt_st_upload_strided_rows"
  ((st i64) (s i64) (sh i64) (off i64) (rows i64) (src_row i64) (col i64) (n i64) (dst_row i64) (dst i64)
   (ec i64) (eb i64) (en i64)) -> i64)
(extern-leaf p_st_commit "io_rt_st_commit"
  ((st i64) (s i64) (w i64) (pay i64) (pn i64) (ec i64) (eb i64) (en i64)) -> i64)
(extern-leaf p_quant_w4 "io_rt_st_quant_w4"
  ((st i64) (s i64) (f i64) (names i64) (nn i64) (hs i64) (group i64) (win i64) (ec i64) (eb i64) (en i64)) -> i64)
(extern-leaf p_quant_join "io_rt_st_quant_join" ((st i64) (flag i64) (ec i64) (eb i64) (en i64)) -> i64)
(extern-leaf p_load_slice "io_rt_st_load_slice_into"
  ((st i64) (s i64) (f i64) (name i64) (a i64) (ec i64) (eb i64) (en i64)) -> i64)
(extern-leaf p_pool_drain "io_rt_cu_pool_drain" ((st i64) (trim i64) (count i64) (release i64)) -> i64)
(extern-leaf p_dl_async "io_rt_bulk_download_async" ((st i64) (fd i64) (id i64) (b i64) (buf i64)) -> i64)
(extern-leaf p_h2d_overlap "io_rt_bulk_copy_h2d_overlap"
  ((st i64) (b i64) (buf i64) (into i64) (ev i64) (epoch i64)) -> i64)
(extern-leaf p_d2h_drain "io_rt_bulk_d2h_drain" ((st i64)) -> i64)
(extern-leaf p_shm_append "io_rt_bulk_shm_append_output" ((st i64) (resp i64) (n i64) (cap i64)) -> i64)
(extern-leaf p_error "io_rt_bulk_error" ((fd i64) (id i64) (at i64) (reason i64)) -> i64)
(extern-leaf p_fused_upload "io_rt_bulk_fused_upload"
  ((st i64) (b i64) (buf i64) (pin i64) (pipe i64) (ev i64) (epoch i64)) -> i64)

;; State of the driver. Tables are heap blocks of their own, so Memcheck sees an index past the end of one.
(struct-layout Io
  (hash u64) (qbase u64) (qn u64) (nreg u64) (calls u64) (fail_at u64) (fail_rc u64) (batch_mode u64) (query_rc u64)
  (evs u64) (rec_n u64) (wait_n u64) (sync_override u64) (quant_n u64) (pack_n u64) (quant_flag u64)
  (rt u64) (frame u64) (stage u64) (streams u64) (pipe_na u64) (row u64) (record u64) (chr u64)
  (lay u64) (queue u64) (regions u64) (marks u64) (recs u64) (waits u64) (quants u64) (packs u64) (mem u64)
  (h2da u64) (d2ha u64) (h2d u64) (d2h u64) (new u64) (del u64) (rec u64) (join u64) (wait u64) (sync u64) (query u64)
  (batch u64) (launch u64) (alloc u64) (free u64) (fill u64) (pin u64) (unpin u64))

;; ---- Memory access by address ----

;; View of an address as a pointer to 64-bit words. Address 0 traps on use, as in the next two.
(def- as_u64p ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
;; View of an address as a pointer to 32-bit words.
(def- as_u32p ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
;; View of an address as a pointer to bytes.
(def- as_u8p ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))

;; 64-bit load.
(def- ld ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (return (ptr-load-u64 p z))))
;; 64-bit store.
(def- sto ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (ptr-put-u64! p z v) (return 0)))
;; 32-bit load, zero-extended.
(def- ldw ((a i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (return (ptr-load-u32 p z))))
;; 32-bit store of the low half of v.
(def- stow ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (ptr-put-u32! p z (bit-and v 0xffffffff)) (return 0)))
;; Byte load.
(def- ldb ((a i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8p a) (return (ptr-load-u8 p z))))
;; Byte store of the low 8 bits of v.
(def- stob ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8p a) (ptr-put-u8! p z (bit-and v 255)) (return 0)))
;; Word i of the u64 array at p.
(def- w ((p i64) (i i64)) -> i64 (return (call-leaf ld (+ p (shl i 3)))))
;; Set word i of the u64 array at p.
(def- setw ((p i64) (i i64) (v i64)) -> i64 (return (call-leaf sto (+ p (shl i 3)) v)))

;; An int from C, sign-extended. C leaves the upper bits of a narrow argument or result undefined.
(def- int ((v i64)) -> i64 (return (sar (shl v 32) 32)))
;; An unsigned int from C.
(def- u32 ((v i64)) -> i64 (return (bit-and v 0xffffffff)))
;; A bool from C.
(def- bool8 ((v i64)) -> i64 (return (if (= (bit-and v 255) 0) 0 1)))

;; ---- State words and checks ----

;; Read the state word at offset o.
(def- get ((o i64)) -> i64 (return (call-leaf ld (+ (call-leaf io_root) o))))
;; Write the state word at offset o.
(def- put ((o i64) (v i64)) -> i64 (return (call-leaf sto (+ (call-leaf io_root) o) v)))
;; The RtState of the current session.
(def- session () -> i64 (return (call-leaf get (offsetof Io rt))))
;; Its bulk frame of 4 MiB.
(def- frame () -> i64 (return (call-leaf get (offsetof Io frame))))
;; rt_bulk_stage of the runtime.
(def- stage () -> i64 (return (call-leaf get (offsetof Io stage))))
;; Add 1 to a state word and return its old value.
(def- bump ((o i64)) -> i64
  (let ((v i64 (call-leaf get o)))
    (call-leaf put o (+ v 1))
    (return v)))

;; Write one character.
(def- say_char ((fd i64) (c i64)) -> i64
  (call-leaf put (offsetof Io chr) c)
  (return (call-leaf c_write fd (+ (call-leaf io_root) (offsetof Io chr)) 1)))
;; Write a text.
(def- say ((fd i64) (s (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len s))
      (call-leaf say_char fd (at s i))
      (set! i (+ i 1)))
    (return 0)))

;; Write v in base 10 or 16, with at least `digits` digits.
(def- say_num ((fd i64) (v i64) (base i64) (digits i64)) -> i64
  (let ((p i64 1))
    (while (or (> digits 1) (u>= (udiv v p) base))
      (set! p (* p base))
      (set! digits (- digits 1)))
    (while (!= p 0)
      (let ((d i64 (urem (udiv v p) base)))
        (call-leaf say_char fd (if (< d 10) (+ d 48) (+ d 87))))
      (set! p (udiv p base)))
    (return 0)))

;; Report a failed check with the golden row and the injected failure it happened under, then exit.
(def- fail ((what (slice u8))) -> i64
  (call-leaf say 2 (bytes "IO_STEPS_FAIL "))
  (call-leaf say 2 what)
  (call-leaf say 2 (bytes " (golden row "))
  (call-leaf say_num 2 (call-leaf get (offsetof Io row)) 10 1)
  (call-leaf say 2 (bytes ", call "))
  (call-leaf say_num 2 (call-leaf get (offsetof Io calls)) 10 1)
  (call-leaf say 2 (bytes ", failing call "))
  (call-leaf say_num 2 (call-leaf get (offsetof Io fail_at)) 10 1)
  (call-leaf say 2 (bytes " with "))
  (call-leaf say_num 2 (call-leaf get (offsetof Io fail_rc)) 10 1)
  (call-leaf say 2 (bytes ")\n"))
  (return (call-leaf c_exit 1)))

;; ---- Heap blocks and text ----

;; Zeroed heap block of its own.
(def- zalloc ((n i64)) -> i64
  (let ((p i64 (call-leaf c_calloc 1 n)))
    (if (= p 0) (call-leaf fail (bytes "out of memory")))
    (return p)))
;; Heap block with undefined contents, so Memcheck sees a read of a byte that nobody wrote.
(def- alloc ((n i64)) -> i64
  (let ((p i64 (call-leaf c_malloc n)))
    (if (= p 0) (call-leaf fail (bytes "out of memory")))
    (return p)))
;; Copy a text to d without a NUL.
(def- put_text ((d i64) (s (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len s))
      (call-leaf stob (+ d i) (at s i))
      (set! i (+ i 1)))
    (return 0)))
;; NUL-terminated heap copy of a text.
(def- cstr ((s (slice u8))) -> i64
  (let ((p i64 (call-leaf zalloc (+ (len s) 1))))
    (call-leaf put_text p s)
    (return p)))
;; Whether the C string at s starts with a text.
(def- starts ((s i64) (pat (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len pat))
      (if (!= (call-leaf ldb (+ s i)) (at pat i)) (return 0))
      (set! i (+ i 1)))
    (return 1)))
;; Whether the C string at s contains a text. A null s contains nothing.
(def- has ((s i64) (pat (slice u8))) -> i64
  (if (= s 0) (return 0))
  (while (!= (call-leaf ldb s) 0)
    (if (= (call-leaf starts s pat) 1) (return 1))
    (set! s (+ s 1)))
  (return 0))
;; Whether the C string at s is exactly a text. A null s isn't.
(def- is ((s i64) (want (slice u8))) -> i64
  (if (= s 0) (return 0))
  (if (= (call-leaf starts s want) 0) (return 0))
  (return (if (= (call-leaf ldb (+ s (len want))) 0) 1 0)))
;; Whether n bytes at a and b are equal.
(def- same ((a i64) (b i64) (n i64)) -> i64
  (return (if (= (call-leaf int (call-leaf c_memcmp a b n)) 0) 1 0)))
;; Address of a global symbol of this executable.
(def- symbol ((name (slice u8))) -> i64
  (let* ((s i64 (call-leaf cstr name)) (a i64 (call-leaf c_dlsym 0 s)))
    (call-leaf c_free s)
    (if (= a 0) (call-leaf fail name))
    (return a)))

;; ---- C records. k is the offset in C (io_fields.als) of a layout number: 16 * offset + width, or 16 * size for a type. ----

;; Size of a C type.
(def- csize ((k i64)) -> i64 (return (shr (call-leaf ld (+ (call-leaf get (offsetof Io lay)) k)) 4)))
;; Address of a member of the record at p.
(def- fat ((p i64) (k i64)) -> i64 (return (+ p (call-leaf csize k))))
;; Load a member of the record at p, zero-extended.
(def- fget ((p i64) (k i64)) -> i64
  (let* ((c i64 (call-leaf ld (+ (call-leaf get (offsetof Io lay)) k))) (a i64 (+ p (shr c 4))) (n i64 (bit-and c 15)))
    (if (= n 8) (return (call-leaf ld a)))
    (if (= n 4) (return (call-leaf ldw a)))
    (if (!= n 1) (call-leaf fail (bytes "layout: load of an unexpected width")))
    (return (call-leaf ldb a))))
;; Store v into a member of the record at p.
(def- fset ((p i64) (k i64) (v i64)) -> i64
  (let* ((c i64 (call-leaf ld (+ (call-leaf get (offsetof Io lay)) k))) (a i64 (+ p (shr c 4))) (n i64 (bit-and c 15)))
    (if (= n 8) (return (call-leaf sto a v)))
    (if (= n 4) (return (call-leaf stow a v)))
    (if (!= n 1) (call-leaf fail (bytes "layout: store of an unexpected width")))
    (return (call-leaf stob a v))))

;; ---- Call trace ----

;; Fold a value into the hash of the trace.
(def- mix ((v i64)) -> i64
  (let ((h i64 (* (bit-xor (call-leaf get (offsetof Io hash)) v) 1099511628211)))
    (return (call-leaf put (offsetof Io hash) (bit-xor h (shr h 29))))))

;; Add a buffer to the regions that `addr` knows. Returns p.
(def- track ((p i64) (n i64)) -> i64
  (let ((i i64 (call-leaf bump (offsetof Io nreg))))
    (if (>= i 600) (call-leaf fail (bytes "region table is full")))
    (let ((r i64 (+ (call-leaf get (offsetof Io regions)) (shl i 4))))
      (call-leaf sto r p)
      (call-leaf sto (+ r 8) n))
    (return p)))

;; Trace addresses as region and offset so the recorded values do not depend on the allocator.
(def- addr ((p i64)) -> i64
  (let ((i i64 (call-leaf get (offsetof Io nreg))) (r i64 (call-leaf get (offsetof Io regions))))
    (while (> i 0)
      (set! i (- i 1))
      (let* ((e i64 (+ r (shl i 4))) (lo i64 (call-leaf ld e)))
        (if (and (u>= p lo) (u< (- p lo) (call-leaf ld (+ e 8))))
          (progn
            (call-leaf mix i)
            (call-leaf mix (- p lo))
            (return 0)))))
    (return (call-leaf mix 977))))

;; Copy the rows {u64 destination, u32 offset, u32 bytes} of tab out of dev, as the scatter kernels do.
(def- scatter ((dev i64) (tab i64) (rows i64)) -> i64
  (let ((i i64 0))
    (while (< i rows)
      (let* ((e i64 (+ tab (shl i 4))) (d i64 (call-leaf ld e)) (o i64 (call-leaf ldw (+ e 8)))
             (n i64 (call-leaf ldw (+ e 12))))
        (call-leaf addr d)
        (call-leaf mix o)
        (call-leaf mix n)
        (call-leaf c_memcpy d (+ dev o) n))
      (set! i (+ i 1)))
    (return 0)))

;; ---- Copies in flight: rows {destination, source, bytes}, or {0, staging, table offset << 32 | rows} for a scatter ----

;; Queue a copy that lands when a join proves it.
(def- enqueue ((d i64) (s i64) (n i64)) -> i64
  (let ((i i64 (call-leaf bump (offsetof Io qn))))
    (if (>= i 8192) (call-leaf fail (bytes "copy queue is full")))
    (let ((e i64 (+ (call-leaf get (offsetof Io queue)) (* i 24))))
      (call-leaf sto e d)
      (call-leaf sto (+ e 8) s)
      (return (call-leaf sto (+ e 16) n)))))

;; Perform the queued copies whose sequence number is below upto.
(def- land ((upto i64)) -> i64
  (let ((k i64 0) (n i64 (call-leaf get (offsetof Io qn))) (q i64 (call-leaf get (offsetof Io queue)))
        (base i64 (call-leaf get (offsetof Io qbase))))
    (while (and (< k n) (u< base upto))
      (let* ((e i64 (+ q (* k 24))) (d i64 (call-leaf ld e)) (s i64 (call-leaf ld (+ e 8))) (c i64 (call-leaf ld (+ e 16))))
        (if (!= d 0)
          (call-leaf c_memmove d s c)
          (call-leaf scatter s (+ s (shr c 32)) (call-leaf u32 c))))
      (set! k (+ k 1))
      (set! base (+ base 1)))
    (call-leaf c_memmove q (+ q (* k 24)) (* (- n k) 24))
    (call-leaf put (offsetof Io qn) (- n k))
    (return (call-leaf put (offsetof Io qbase) base))))

;; Perform every queued copy.
(def- land_all () -> i64 (return (call-leaf land -1)))
