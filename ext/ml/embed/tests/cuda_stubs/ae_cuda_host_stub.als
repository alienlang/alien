;;; ext/ml/embed/tests/cuda_stubs/ae_cuda_host_stub.als -- Libc boundary of libalien_embed_cuda_stub.so in Typed Alien-S.
;;; The leaves use no garbage collector or runtime state, so clone() workers may call them. Only the engine and its 27 buffers
;;; come from the heap: names and modes are read-only constants. A submit keeps its batch index and delay in registers, so
;;; threads that submit one lease at the same time share no scratch memory.
;;; All parsing and slot logic stay in ae_cuda_host_stub_fs.aln, which owns the 416 B StubEngine layout (slots at +128).

;; Libc boundary (getenv / calloc / free / fopen / fputc / fclose / poll only).
(extern-leaf c_getenv "getenv" ((name i64)) -> i64)
(extern-leaf c_calloc "calloc" ((n i64) (sz i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> void)
(extern-leaf c_fopen "fopen" ((path i64) (mode i64)) -> i64)
(extern-leaf c_fputc "fputc" ((c i32) (f i64)) -> i32)
(extern-leaf c_fclose "fclose" ((f i64)) -> i32)
(extern-leaf c_poll "poll" ((fds i64) (nfds i64) (ms i32)) -> i32)

;; Freestanding core of ae_cuda_host_stub_fs.aln (zero-UND logic the shim delegates to).
(extern-leaf fs_check "ae_stub_fs_check_preset"
  ((chk i64) (prof u32) (prec u32) (mtok u32) (mseq u32) (mimg u32) (flags u32)) -> i32)
(extern-leaf fs_atoi "ae_stub_fs_atoi" ((p i64)) -> i32)
(extern-leaf fs_has_text "ae_stub_fs_has_text" ((p i64)) -> i32)
(extern-leaf fs_init "ae_stub_fs_init"
  ((eng i64) (prof u32) (mt u32) (ms u32) (q i64) (item i64) (pat i64) (delay i64) (expect i64) (hbm i64)) -> i32)
(extern-leaf fs_buf_bytes "ae_stub_fs_buf_bytes" ((eng i64) (k u32) (mi u32)) -> i64)
(extern-leaf fs_submit_begin "ae_stub_fs_submit_begin" ((eng i64) (sid u32) (gen i64) (nseqs u32)) -> i64)
(extern-leaf fs_batch_delay "ae_stub_fs_batch_delay" ((eng i64) (bidx u32)) -> i32)
(extern-leaf fs_submit_finish "ae_stub_fs_submit_finish"
  ((eng i64) (sid u32) (bidx u32)) -> i32)

;; NUL-terminated constants in read-only data, and their addresses.
(const-cstr env-check-preset "AE_STUB_CHECK_PRESET")
(const-cstr env-create-err "AE_STUB_CREATE_ERR")
(const-cstr env-query-err "AE_STUB_QUERY_ERR")
(const-cstr env-item-status "AE_STUB_ITEM_STATUS")
(const-cstr env-item-status-pat "AE_STUB_ITEM_STATUS_PAT")
(const-cstr env-submit-delay "AE_STUB_SUBMIT_DELAY_MS")
(const-cstr env-expect-batch1 "AE_STUB_EXPECT_BATCH1_MIN_SEQS")
(const-cstr env-hbm-tag "AE_STUB_HBM_TAG")
(const-cstr env-warmup-err "AE_STUB_WARMUP_ERR")
(const-cstr env-batch0-marker "AE_STUB_BATCH0_MARKER")
(const-cstr mode-wb "wb")
(const-ptr-table strings
  ((const-addr env-check-preset) (const-addr env-create-err) (const-addr env-query-err) (const-addr env-item-status)
   (const-addr env-item-status-pat) (const-addr env-submit-delay) (const-addr env-expect-batch1) (const-addr env-hbm-tag)
   (const-addr env-warmup-err) (const-addr env-batch0-marker) (const-addr mode-wb)))

;; Typed view of a raw host address for checked loads and stores.
(def- as_u64 ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))

;; The 64-bit word at address a.
(def- rd64 ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64 a) (return (ptr-load-u64 p 0))))

;; Store the 64-bit word v at address a.
(def- wr64 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64 a) (ptr-put-u64! p 0 v) (return 0)))

;; The value of the environment variable named by strings[i], or 0 when it is unset.
(def- env ((i i64)) -> i64 (return (call-leaf c_getenv (table-ref strings i))))

;; Drop a result, because an i32 call cannot stand alone as a statement.
(def- ignore ((result i64)) -> void (return))

;; Address of buffer pointer k of slot s in the 416-byte engine (slot base +128, 96 B slots, buffers at +16).
(def- buf-addr ((eng i64) (s i64) (k i64)) -> i64
  (return (+ (+ (+ eng 128) (* 96 s)) (+ 16 (* 8 k)))))

;; Free the engine and its 27 slot buffers (no-op on NULL).
(def ae_ffi_destroy ((eng i64)) -> void
  (if (!= eng 0)
    (progn
      (let ((s i64 0) (k i64 0))
        (while (< s 3)
          (set! k 0)
          (while (< k 9) (call-leaf c_free (call-leaf rd64 (call-leaf buf-addr eng s k))) (set! k (+ k 1)))
          (set! s (+ s 1)))
        (call-leaf c_free eng)))))

;; Create the stub engine (preset check, error injection, then 27 zeroed buffers).
(def ae_ffi_create_preset
  ((profile u32) (precision u32) (max_tokens u32) (max_seqs u32) (max_images u32) (flags u32) (out_eng i64)) -> i32
  (if (= out_eng 0) (return -1))
  (if (= (call-leaf fs_check (call-leaf env 0) profile precision max_tokens max_seqs max_images flags) 0)
    (return -1))
  (let ((err i64 (call-leaf fs_atoi (call-leaf env 1))))
    (if (!= err 0) (return err)))
  (let ((prof i64 profile))
    (if (or (< prof 1) (> prof 4)) (return -1)))
  (let ((eng i64 (call-leaf c_calloc 1 416)))
    (if (= eng 0) (return -3))
    ;; The only error of fs_init is a NULL engine, which cannot happen here.
    (call-leaf ignore
      (call-leaf fs_init eng profile max_tokens max_seqs
        (call-leaf env 2)     ; query error
        (call-leaf env 3)     ; item status
        (call-leaf env 4)     ; item status pattern
        (call-leaf env 5)     ; submit delay
        (call-leaf env 6)     ; batch 1 minimum
        (call-leaf env 7)))   ; HBM tag
    (let ((s i64 0) (k i64 0))
      (while (< s 3)
        (set! k 0)
        (while (< k 9)
          (let ((buf i64 (call-leaf c_calloc 1 (call-leaf fs_buf_bytes eng k max_images))))
            (if (= buf 0) (progn (call-leaf ae_ffi_destroy eng) (return -3)))
            (call-leaf wr64 (call-leaf buf-addr eng s k) buf))
          (set! k (+ k 1)))
        (set! s (+ s 1))))
    (call-leaf wr64 out_eng eng)
    (return 0)))

;; Warmup error injection (invalid argument on NULL).
(def ae_ffi_warmup ((eng i64)) -> i32
  (if (= eng 0) (return -1))
  (return (call-leaf fs_atoi (call-leaf env 8))))

;; Write the batch-zero marker file. A failed open, write or close is ignored, and an empty name never opens.
(def- write-marker () -> void
  (let ((path i64 (call-leaf env 9)))
    (if (= (call-leaf fs_has_text path) 0) (return))
    (let ((f i64 (call-leaf c_fopen path (table-ref strings 10))))
      (if (!= f 0)
        (progn (call-leaf ignore (call-leaf c_fputc 49 f)) (call-leaf ignore (call-leaf c_fclose f)))))))

;; Submit a batch. A delayed one writes the marker and sleeps first; neither changes the result or keeps the slot from finishing.
;; poll without descriptors is the sleep, because unlike nanosleep it needs no struct in memory. A signal ends either one early.
(def ae_ffi_submit_slot
  ((eng i64) (slot_id u32) (gen i64) (num_seqs u32) (num_tokens u32) (num_images u32) (flags u32) (rgb_used_bytes i64)) -> i32
  (let ((bidx i64 (call-leaf fs_submit_begin eng slot_id gen num_seqs)))
    (if (< bidx 0) (return bidx)) ; an error, not a batch
    (let ((delay i64 (call-leaf fs_batch_delay eng bidx)))
      (if (> delay 0)
        (progn (call-leaf write-marker) (call-leaf ignore (call-leaf c_poll 0 0 delay)))))
    (return (call-leaf fs_submit_finish eng slot_id bidx))))

;; No-op for xa_leafsig link bridging (-Wl,--defsym at link; C providers define no signatures).
(def leafsig_noop ((a i64)) -> i64 (attrs (visibility hidden)) (return a))
