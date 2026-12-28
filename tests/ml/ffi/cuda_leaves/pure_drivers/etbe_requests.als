;;; tests/ml/ffi/cuda_leaves/pure_drivers/etbe_requests.als -- Requests of the ETBE driver: a fresh session for each case, the
;;; request builder, seeded changes of tokens, tensors and verbs, and the trace of one case.
;;; Offsets of C record members come from leaves that the build generates: st_ RtState, sl_ RtSlot, pg_ RtDistGroup, ss_
;;; RtCudaStreamsState, cg_ RtCudaGraph, es_ RtEtbeState, ds_ RtEtbeDeltaSlot, nc_ and np_ the NCCL tables, op_ RtEtbeOp.

(extern-leaf etb_dispatch "etbe_dispatch"
  ((st i64) (verb i64) (toks i64) (ntoks i64) (pay i64) (paysz i64) (ec i64) (eb i64) (ebsz i64)) -> i64)
(extern-leaf etb_ensure_mod "etbe_ensure_mod" ((st i64) (ec i64) (eb i64) (ebsz i64)) -> i64)
(extern-leaf etb_shutdown "etbe_shutdown" ((st i64)) -> i64)
(extern-leaf etb_handle "cmn_as_make_handle" ((slot i64) (gen i64)) -> i64)
(extern-leaf etb_dtype_size "cmn_as_dtype_size" ((dt i64)) -> i64)
(extern-leaf etbe_mock "etbe_mock" ((k i64)) -> i64)
(extern-leaf c_dlopen "dlopen" ((name i64) (flags i64)) -> i64)
(extern-leaf c_dlsym "dlsym" ((lib i64) (name i64)) -> i64)
(extern-leaf c_setspecific "pthread_setspecific" ((k i64) (v i64)) -> i64)
(extern-leaf c_getrlimit "getrlimit" ((what i64) (p i64)) -> i64)
(extern-leaf c_setrlimit "setrlimit" ((what i64) (p i64)) -> i64)
(extern-leaf c_feclear "feclearexcept" ((mask i64)) -> i64)
(extern-leaf c_fetest "fetestexcept" ((mask i64)) -> i64)
(extern-leaf c_errno_at "etbe_errno_at" () -> i64)
(extern-leaf c_read "read" ((fd i64) (p i64) (n i64)) -> i64)
(extern-leaf c_open "open" ((path i64) (flags i64)) -> i64)
(extern-leaf c_close "close" ((fd i64)) -> i64)
(extern-leaf c_unlink "unlink" ((path i64)) -> i64)

(struct-layout Mock
  (load u64) (unload u64) (getfn u64) (launch u64) (set32 u64) (context u64) (alloc u64) (free u64) (h2d u64) (d2h u64) (d2d u64)
  (sync u64) (event u64) (record u64) (event_sync u64) (event_free u64) (wait u64) (stream u64) (stream_free u64)
  (group_start u64) (group_end u64) (send u64) (recv u64) (abort u64) (async_error u64) (query u64))

;; Address of an exported symbol of this program.
(def- symbol ((name (slice u8))) -> i64
  (let ((s i64 (call-leaf cstr name)) (p i64 0))
    (set! p (call-leaf c_dlsym (call-leaf c_dlopen 0 1) s))
    (if (= p 0) (call-leaf die name))
    (call-leaf c_free s)
    (return p)))

;; ---- A session ----

(def- st_at ((off i64)) -> i64 (return (+ (call-leaf gget (offsetof G st)) off)))
(def- slot ((i i64)) -> i64 (return (+ (call-leaf st_at (call-leaf st_slots)) (* i (call-leaf slot_size)))))
;; Graph 1, which every capture uses.
(def- graph () -> i64 (return (+ (call-leaf st_at (call-leaf st_cgraphs)) (call-leaf graph_size))))
(def- hook ((at i64) (k i64)) -> i64 (return (call-leaf st64 at (call-leaf etbe_mock k))))
(def- st_hook ((off i64) (k i64)) -> i64 (return (call-leaf hook (call-leaf st_at off) k)))

(def- hook_cuda () -> i64
  (call-leaf st_hook (call-leaf st_cuModuleLoadDataEx) (offsetof Mock load))
  (call-leaf st_hook (call-leaf st_cuModuleUnload) (offsetof Mock unload))
  (call-leaf st_hook (call-leaf st_cuModuleGetFunction) (offsetof Mock getfn))
  (call-leaf st_hook (call-leaf st_cuLaunchKernel) (offsetof Mock launch))
  (call-leaf st_hook (call-leaf st_cuMemsetD32Async) (offsetof Mock set32))
  (call-leaf st_hook (call-leaf st_cuCtxSetCurrent) (offsetof Mock context))
  (call-leaf st_hook (call-leaf st_cuMemAlloc_v2) (offsetof Mock alloc))
  (call-leaf st_hook (call-leaf st_cuMemFree_v2) (offsetof Mock free))
  (call-leaf st_hook (call-leaf st_cuMemcpyHtoD_v2) (offsetof Mock h2d))
  (call-leaf st_hook (call-leaf st_cuMemcpyDtoHAsync_v2) (offsetof Mock d2h))
  (call-leaf st_hook (call-leaf st_cuMemcpyDtoDAsync_v2) (offsetof Mock d2d))
  (call-leaf st_hook (call-leaf st_cuStreamSynchronize) (offsetof Mock sync))
  (call-leaf st_hook (call-leaf st_cuEventCreate) (offsetof Mock event))
  (call-leaf st_hook (call-leaf st_cuEventRecord) (offsetof Mock record))
  (call-leaf st_hook (call-leaf st_cuEventSynchronize) (offsetof Mock event_sync))
  (call-leaf st_hook (call-leaf st_cuEventDestroy_v2) (offsetof Mock event_free))
  (call-leaf st_hook (call-leaf st_cuStreamWaitEvent) (offsetof Mock wait))
  (call-leaf st_hook (call-leaf st_cuStreamCreate) (offsetof Mock stream))
  (return (call-leaf st_hook (call-leaf st_cuStreamDestroy_v2) (offsetof Mock stream_free))))

(def- hook_nccl () -> i64
  (let ((a i64 (call-leaf symbol (bytes "etbe_nccl"))) (p i64 (call-leaf symbol (bytes "etbe_nccl_p2p"))))
    (call-leaf st8 (+ a (call-leaf nc_loaded)) 1)
    (call-leaf st64 (+ a (call-leaf nc_dl_handle)) 0)
    (call-leaf st8 (+ p (call-leaf np_tried)) 1)
    (call-leaf st8 (+ p (call-leaf np_cu_tried)) 1)
    (call-leaf hook (+ p (call-leaf np_ncclGroupStart)) (offsetof Mock group_start))
    (call-leaf hook (+ p (call-leaf np_ncclGroupEnd)) (offsetof Mock group_end))
    (call-leaf hook (+ p (call-leaf np_ncclSend)) (offsetof Mock send))
    (call-leaf hook (+ p (call-leaf np_ncclRecv)) (offsetof Mock recv))
    (call-leaf hook (+ p (call-leaf np_ncclCommAbort)) (offsetof Mock abort))
    (call-leaf hook (+ p (call-leaf np_ncclCommGetAsyncError)) (offsetof Mock async_error))
    (return (call-leaf hook (+ p (call-leaf np_cuStreamQuery)) (offsetof Mock query)))))

;; Process group 0: rank 1 of 4. The owner stays zero, like that of a session outside the FFI library.
(def- open_group () -> i64
  (let ((g i64 (call-leaf gget (offsetof G groups))))
    (call-leaf c_memset g 0 (call-leaf group_size))
    (call-leaf st8 (+ g (call-leaf pg_active)) 1)
    (call-leaf st8 (+ g (call-leaf pg_is_nccl)) 1)
    (call-leaf st32 (+ g (call-leaf pg_world_size)) 4)
    (call-leaf st32 (+ g (call-leaf pg_rank)) 1)
    (call-leaf st32 (+ g (call-leaf pg_send_fd)) -1)
    (call-leaf st32 (+ g (call-leaf pg_recv_fd)) -1)
    (return (call-leaf st64 (+ g (call-leaf pg_nccl_comm)) 0x61))))

;; Fresh session per case.
(def- fresh () -> i64
  (let ((streams i64 (call-leaf st_at (call-leaf st_streams_state))))
    (call-leaf c_free (call-leaf ld64 streams))
    (call-leaf st64 streams 0)
    (call-leaf c_memset (call-leaf st_at (call-leaf st_cu)) 0 (call-leaf cuda_size))
    (call-leaf c_memset (call-leaf graph) 0 (call-leaf graph_size))
    (call-leaf st8 (call-leaf st_at (call-leaf st_has_user_streams)) 0)
    (call-leaf st32 (call-leaf st_at (call-leaf st_dir_fd)) -1)
    (call-leaf st8 (call-leaf st_at (call-leaf st_is_cuda)) 1)
    (call-leaf st8 (call-leaf st_at (call-leaf st_loaded)) 1)
    (call-leaf st8 (call-leaf st_at (call-leaf st_poisoned)) 0)
    (call-leaf st64 (call-leaf st_at (call-leaf st_cuda_launches)) 0)
    (call-leaf st64 (call-leaf st_at (call-leaf st_cuda_syncs)) 0)
    (call-leaf gset (offsetof G nalloc) 0) (call-leaf gset (offsetof G nev) 0) (call-leaf gset (offsetof G nst) 0)
    (call-leaf put_cstr (call-leaf st_at (call-leaf st_sm_arch)) (bytes "sm_80"))
    (call-leaf st64 (call-leaf st_at (call-leaf st_stream)) 0x30)
    (call-leaf st64 (call-leaf st_at (call-leaf st_ctx)) 0x20)
    (call-leaf st64 (call-leaf st_at (call-leaf st_dl_handle)) (call-leaf c_dlopen 0 2))
    (call-leaf hook_cuda)
    (call-leaf hook_nccl)
    (return (call-leaf open_group))))

;; ---- Requests ----

;; Word i of the request.
(def- tok ((i i64)) -> i64 (return (call-leaf gat (+ (offsetof G tok) (* i 160)))))
(def- nt () -> i64 (return (call-leaf gget (offsetof G nt))))
;; Copy the C string s to word i, cut to 159 bytes.
(def- tok_z ((i i64) (s i64)) -> i64
  (let ((d i64 (call-leaf tok i)) (k i64 0) (c i64 (call-leaf ld8 s)))
    (while (and (!= c 0) (< k 159))
      (call-leaf st8 (+ d k) c)
      (set! k (+ k 1))
      (set! c (call-leaf ld8 (+ s k))))
    (return (call-leaf st8 (+ d k) 0))))
;; Write a number to word i, unsigned or signed.
(def- tok_u ((i i64) (v i64)) -> i64
  (let ((d i64 (call-leaf tok i)) (p i64 1))
    (while (u<= p (udiv v 10)) (set! p (* p 10)))
    (while (!= p 0)
      (call-leaf st8 d (+ 48 (urem (udiv v p) 10)))
      (set! d (+ d 1))
      (set! p (udiv p 10)))
    (return (call-leaf st8 d 0))))
(def- tok_i ((i i64) (v i64)) -> i64
  (if (>= v 0) (return (call-leaf tok_u i v)))
  (call-leaf tok_u i (- 0 v))
  (let ((d i64 (call-leaf tok i)) (n i64 0))
    (set! n (call-leaf c_strlen d))
    (while (>= n 0) (call-leaf st8 (+ d (+ n 1)) (call-leaf ld8 (+ d n))) (set! n (- n 1)))
    (return (call-leaf st8 d 45))))
(def- tok_handle ((i i64) (k i64) (gen i64)) -> i64 (return (call-leaf tok_u i (call-leaf etb_handle k gen))))

;; Fill the next slot for the word "$TN:OFFSET": a tensor of N elements of type T, OFFSET bytes into its window of device
;; addresses.
(def- new_tensor ((s i64)) -> i64
  (let ((k i64 (+ (call-leaf gget (offsetof G ns)) 1)) (p i64 0) (c i64 (call-leaf ld8 (+ s 1))) (dt i64 0) (n i64 0) (colon i64 0)
        (dev i64 0))
    (call-leaf gset (offsetof G ns) k)
    (set! p (call-leaf slot k))
    (call-leaf c_memset p 0 (call-leaf slot_size))
    (set! dt (cond ((= c 102) (call-leaf dt_f32)) ((= c 98) (call-leaf dt_bf16)) ((= c 105) (call-leaf dt_i32))
                   ((= c 108) (call-leaf dt_i64)) (else (call-leaf dt_u8))))
    (set! n (call-leaf c_atoll (+ s 2)))
    (call-leaf st8 (+ p (call-leaf sl_in_use)) 1)
    (call-leaf st8 (+ p (call-leaf sl_is_cuda)) 1)
    (call-leaf st64 (+ p (call-leaf sl_gen)) 1)
    (call-leaf st64 (+ p (call-leaf sl_numel)) n)
    (call-leaf st32 (+ p (call-leaf sl_dtype)) dt)
    (call-leaf st64 (+ p (call-leaf sl_nbytes)) (* n (call-leaf etb_dtype_size dt)))
    (call-leaf st64 (+ p (call-leaf sl_alloc_bytes)) (* n (call-leaf etb_dtype_size dt)))
    (set! dev (* (shl 1 54) k))
    (set! colon (call-leaf c_strchr s 58))
    (if (!= colon 0) (set! dev (+ dev (call-leaf c_uint (call-leaf c_atoi (+ colon 1))))))
    (call-leaf st64 (+ p (call-leaf sl_dev_ptr)) dev)
    (return k)))

;; Append the word s: a tensor, the name of an earlier one, the snapshot file, or plain text.
(def- add_word ((s i64)) -> i64
  (let ((c i64 (call-leaf ld8 s)) (i i64 (call-leaf nt)))
    (if (>= i 390) (call-leaf die (bytes "request with too many words")))
    (cond
      ((= c 36) (call-leaf tok_handle i (call-leaf new_tensor s) 1))
      ((= c 35) (call-leaf tok_handle i (call-leaf c_int (call-leaf c_atoi (+ s 1))) 1))
      ((= c 64) (call-leaf tok_z i (call-leaf gat (offsetof G path))))
      (else (call-leaf tok_z i s)))
    (return (call-leaf gset (offsetof G nt) (+ i 1)))))

;; Copy the next request, which ends at a semicolon, to G.line. Returns 0 at the end of the case.
(def- next_line () -> i64
  (let ((p i64 (call-leaf gget (offsetof G next))) (c i64 0) (n i64 0))
    (set! c (call-leaf ld8 p))
    (while (or (= c 32) (= c 59)) (set! p (+ p 1)) (set! c (call-leaf ld8 p)))
    (if (= c 0) (progn (call-leaf gset (offsetof G next) p) (return 0)))
    (while (and (!= c 0) (!= c 59))
      (if (>= n 8191) (call-leaf die (bytes "request too long")))
      (call-leaf st8 (call-leaf gat (+ (offsetof G line) n)) c)
      (set! n (+ n 1))
      (set! c (call-leaf ld8 (+ p n))))
    (call-leaf st8 (call-leaf gat (+ (offsetof G line) n)) 0)
    (call-leaf gset (offsetof G next) (+ p n))
    (return 1)))

;; Append the words from position from again until they stand there rep times.
(def- repeat_words ((from i64) (rep i64)) -> i64
  (let ((k i64 1) (n i64 (- (call-leaf nt) from)) (j i64 0) (i i64 0))
    (while (< k rep)
      (set! j 0)
      (while (< j n)
        (set! i (call-leaf nt))
        (if (>= i 390) (call-leaf die (bytes "request with too many words")))
        (call-leaf tok_z i (call-leaf tok (+ from j)))
        (call-leaf gset (offsetof G nt) (+ i 1))
        (set! j (+ j 1)))
      (set! k (+ k 1)))
    (return 0)))

;; Build the next request. Returns 0 when there is none.
(def- next_req () -> i64
  (let ((p i64 (call-leaf gat (offsetof G line))) (c i64 0) (s i64 0) (rep i64 0) (from i64 0) (i i64 0))
    (if (= (call-leaf next_line) 0) (return 0))
    (call-leaf gset (offsetof G nt) 2)
    (call-leaf put_cstr (call-leaf tok 0) (bytes "V1"))
    (call-leaf put_cstr (call-leaf tok 1) (bytes "1"))
    (while (= 0 0)
      (while (= (call-leaf ld8 p) 32) (set! p (+ p 1)))
      (set! s p)
      (set! c (call-leaf ld8 p))
      (if (= c 0) (break))
      (while (and (!= c 0) (!= c 32)) (set! p (+ p 1)) (set! c (call-leaf ld8 p)))
      (if (= c 32) (progn (call-leaf st8 p 0) (set! p (+ p 1))))
      (if (= (call-leaf ld8 s) 42)
        (progn (set! rep (call-leaf c_int (call-leaf c_atoi (+ s 1)))) (set! from (call-leaf nt)))
        (call-leaf add_word s)))
    (if (> rep 1) (call-leaf repeat_words from rep))
    (while (< i 400)
      (call-leaf gset (+ (offsetof G toks) (* i 8)) (call-leaf tok i))
      (set! i (+ i 1)))
    (return 1)))

;; ---- Seeded changes ----

(def- rnd ((n i64)) -> i64
  (let ((x i64 (call-leaf gget (offsetof G rng))))
    (set! x (bit-xor x (bit-and (shl x 13) 0xffffffff)))
    (set! x (bit-xor x (shr x 17)))
    (set! x (bit-xor x (bit-and (shl x 5) 0xffffffff)))
    (call-leaf gset (offsetof G rng) x)
    (return (urem x n))))

;; Entry k of a list separated by bars, as a string at d.
(def- put_entry ((d i64) (k i64) (s (slice u8))) -> i64
  (let ((j i64 0))
    (while (> k 0) (if (= (at s j) 124) (set! k (- k 1))) (set! j (+ j 1)))
    (while (!= (at s j) 124) (call-leaf st8 d (at s j)) (set! d (+ d 1)) (set! j (+ j 1)))
    (return (call-leaf st8 d 0))))
;; One of 46 texts at the edges of what a number may be.
(def- tok_edge ((i i64) (k i64)) -> i64
  (let ((d i64 (call-leaf tok i)))
    (cond
      ((< k 12)
       (call-leaf put_entry d k
         (bytes "0|1|-1|2147483647|2147483648|-2147483649|9223372036854775807|9223372036854775808|18446744073709551615|18446744073709551616|abc||")))
      ((< k 21) (call-leaf put_entry d (- k 12) (bytes "1e39|1e300|nan|inf|-inf|-0.0|1e-46|2.36e38|-1e-9|")))
      ((< k 37) (call-leaf put_entry d (- k 21) (bytes "0.5|2|3|7|8|16|17|64|65535|65536|1.5x| 1|+1|9|0x10|1024|")))
      (else
       (call-leaf put_entry d (- k 37)
         (bytes "1,1|2,2,0,0|1,2,3,4|0,0,0,0|1,,2,3|4294967296,0,0,0|4,0,0,0,|1e-400|00000000000000000000000000000000000000001|"))))
    (return 0)))

;; Both sides of every integer range the verbs accept.
(const-table bounds (array i64 31)
  (-1 0 1 2 3 4 7 8 15 16 17 31 32 33 63 64 65 127 128 129 255 256 257 1024 65535 65536 1000000 2147483647 2147483648 4294967296
   9223372036854775807))

;; 1 for the snapshot file and for an absolute path.
(def- is_path ((i i64)) -> i64
  (if (= (call-leaf ld8 (call-leaf tok i)) 47) (return 1))
  (return (if (= (call-leaf c_int (call-leaf c_strcmp (call-leaf tok i) (call-leaf gat (offsetof G path)))) 0) 1 0)))

;; Change one word to an edge text, or to the handle of a tensor of the case, which is stale one time in eight.
(def- change_word ((k i64)) -> i64
  (let ((at_i i64 (+ 3 (call-leaf rnd (- (call-leaf nt) 3)))) (e i64 0) (i i64 0) (stale i64 0))
    (set! e (call-leaf rnd 46))
    (set! i (call-leaf rnd (+ (call-leaf gget (offsetof G ns)) 1)))
    (set! stale (call-leaf rnd 8))
    (if (= (call-leaf is_path at_i) 1) (return 0))
    (if (or (< k 5) (= i 0)) (return (call-leaf tok_edge at_i e)))
    (return (call-leaf tok_handle at_i i (if (!= stale 0) 1 2)))))

(def- slot64 ((p i64) (off i64)) -> i64 (return (call-leaf ld64 (+ p off))))
(def- scale_slot ((p i64) (by i64)) -> i64
  (call-leaf st64 (+ p (call-leaf sl_numel)) (* (call-leaf slot64 p (call-leaf sl_numel)) by))
  (return (call-leaf st64 (+ p (call-leaf sl_nbytes)) (* (call-leaf slot64 p (call-leaf sl_nbytes)) by))))
;; Change one property of a tensor.
(def- change_slot () -> i64
  (let ((ns i64 (call-leaf gget (offsetof G ns))) (p i64 0) (how i64 0) (v i64 0) (numel i64 0) (nbytes i64 0))
    (set! p (call-leaf slot (+ 1 (call-leaf rnd ns))))
    (set! how (call-leaf rnd 9))
    (set! numel (call-leaf slot64 p (call-leaf sl_numel)))
    (set! nbytes (call-leaf slot64 p (call-leaf sl_nbytes)))
    (cond
      ((= how 0)
       (set! v (call-leaf rnd 5))
       (call-leaf st32 (+ p (call-leaf sl_dtype))
         (cond ((= v 0) (call-leaf dt_f32)) ((= v 1) (call-leaf dt_bf16)) ((= v 2) (call-leaf dt_i32)) ((= v 3) (call-leaf dt_i64))
               (else (call-leaf dt_u8)))))
      ((= how 1) (call-leaf st64 (+ p (call-leaf sl_numel)) (if (!= (call-leaf rnd 2) 0) (+ numel 1) (- numel 1))))
      ((= how 2) (call-leaf st64 (+ p (call-leaf sl_numel)) (/ numel 2)))
      ((= how 3) (call-leaf scale_slot p 2))
      ((= how 4) (call-leaf st64 (+ p (call-leaf sl_nbytes)) (if (= nbytes 0) 0 (- nbytes 1))))
      ((= how 5)
       (call-leaf st64 (+ p (call-leaf sl_dev_ptr)) (+ (call-leaf slot64 p (call-leaf sl_dev_ptr)) (shl 1 (call-leaf rnd 5)))))
      ((= how 6)
       (if (!= (call-leaf rnd 3) 0) (set! v (call-leaf slot64 (call-leaf slot (+ 1 (call-leaf rnd ns))) (call-leaf sl_dev_ptr))))
       (call-leaf st64 (+ p (call-leaf sl_dev_ptr)) v))
      ((= how 7) (call-leaf st8 (+ p (call-leaf sl_is_cuda)) 0))
      (else (call-leaf scale_slot p 1024)))
    (return 0)))

;; Byte k of a literal.
(def- pick ((k i64) (s (slice u8))) -> i64 (return (at s k)))
;; Cut, extend or change the verb after its fourth byte.
(def- change_verb () -> i64
  (let ((v i64 (call-leaf tok 2)) (n i64 0) (i i64 0))
    (set! n (call-leaf c_strlen v))
    (set! i (+ 4 (call-leaf rnd (call-leaf c_uint (- n 3)))))
    (if (>= i n)
      (progn
        (call-leaf st8 (+ v n) (call-leaf pick (call-leaf rnd 3) (bytes "XD_")))
        (return (call-leaf st8 (+ v (+ n 1)) 0))))
    (if (!= (call-leaf rnd 2) 0) (return (call-leaf st8 (+ v i) 0)))
    (return (call-leaf st8 (+ v i) (call-leaf pick (call-leaf rnd 7) (bytes "_XFBD32"))))))

(def- mutate () -> i64
  (let ((k i64 (call-leaf rnd 12)) (n i64 (call-leaf nt)))
    (if (and (< k 7) (> n 3)) (return (call-leaf change_word k)))
    (if (and (< k 11) (> (call-leaf gget (offsetof G ns)) 0)) (return (call-leaf change_slot)))
    (if (= (call-leaf rnd 3) 0) (return (call-leaf change_verb)))
    (if (!= (call-leaf rnd 2) 0) (return (call-leaf gset (offsetof G nt) (+ n 1))))
    (return (call-leaf gset (offsetof G nt) (if (> n 3) (- n 1) n)))))

;; ---- Trace of a request ----

;; FP exception flags as the same bits on every host: 1 invalid, 2 division by zero, 4 overflow, 8 underflow, 16 inexact.
(def- fp_flags () -> i64
  (let ((f i64 (call-leaf c_int (call-leaf c_fetest (call-leaf fe_all)))))
    (return
      (+ (if (!= (bit-and f (call-leaf fe_invalid)) 0) 1 0)
         (+ (+ (if (!= (bit-and f (call-leaf fe_divbyzero)) 0) 2 0) (if (!= (bit-and f (call-leaf fe_overflow)) 0) 4 0))
            (+ (if (!= (bit-and f (call-leaf fe_underflow)) 0) 8 0) (if (!= (bit-and f (call-leaf fe_inexact)) 0) 16 0)))))))

(def- st_u8 ((off i64)) -> i64 (return (call-leaf ld8 (call-leaf st_at off))))
(def- st_64 ((off i64)) -> i64 (return (call-leaf ld64 (call-leaf st_at off))))
(def- etbe_log ((e i64)) -> i64
  (let ((i i64 0) (d i64 0))
    (if (= e 0) (return 0))
    (call-leaf lg_s (bytes " E"))
    (call-leaf lg_u (call-leaf ld8 (+ e (call-leaf es_loaded)))) (call-leaf lg_u (call-leaf ld8 (+ e (call-leaf es_dckpt_init))))
    (call-leaf lg_u (call-leaf ld8 (+ e (call-leaf es_mu_init)))) (call-leaf lg_u (call-leaf ld8 (+ e (call-leaf es_thread_started))))
    (call-leaf lg_s (bytes " s="))
    (call-leaf lg_x (call-leaf ld64 (+ e (call-leaf es_scratch_ptr)))) (call-leaf lg_cu (call-leaf ld64 (+ e (call-leaf es_scratch_cap))))
    (call-leaf lg_s (bytes " g="))
    (call-leaf lg_x (call-leaf ld64 (+ e (call-leaf es_gather_ptr)))) (call-leaf lg_cu (call-leaf ld64 (+ e (call-leaf es_gather_cap))))
    (call-leaf lg_s (bytes " ns"))
    (call-leaf lg_d (call-leaf ld32 (+ e (call-leaf es_next_slot))))
    (while (< i 2)
      (set! d (+ (+ e (call-leaf es_dslots)) (* i (call-leaf dslot_size))))
      (call-leaf lg_c 32)
      (call-leaf lg_u (call-leaf ld64 (+ d (call-leaf ds_pinned_cap))))
      (call-leaf lg_cu (call-leaf ld8 (+ d (call-leaf ds_pinned_is_cu))))
      (call-leaf lg_cu (call-leaf ld8 (+ d (call-leaf ds_ev_pending))))
      (set! i (+ i 1)))
    (return 0)))
(def- state_log () -> i64
  (let ((k i64 1) (g i64 (call-leaf gget (offsetof G groups))) (ss i64 0))
    (call-leaf lg_s (bytes " n=")) (call-leaf lg_u (call-leaf st_64 (call-leaf st_cuda_launches)))
    (call-leaf lg_s (bytes " y=")) (call-leaf lg_u (call-leaf st_64 (call-leaf st_cuda_syncs)))
    (call-leaf lg_s (bytes " p")) (call-leaf lg_u (call-leaf st_u8 (call-leaf st_poisoned)))
    (call-leaf lg_s (bytes " F")) (call-leaf lg_u (call-leaf ld8 (+ (call-leaf graph) (call-leaf cg_failed_capture))))
    (call-leaf etbe_log (call-leaf st_64 (call-leaf st_etbe_state)))
    (while (<= k (call-leaf gget (offsetof G ns)))
      (call-leaf lg_c 32)
      (call-leaf lg_d (call-leaf ld64 (+ (call-leaf slot k) (call-leaf sl_last_use_epoch))))
      (set! k (+ k 1)))
    (call-leaf lg_s (bytes " pg")) (call-leaf lg_u (call-leaf ld8 (+ g (call-leaf pg_aborted))))
    (call-leaf lg_c (if (!= (call-leaf ld64 (+ g (call-leaf pg_nccl_comm))) 0) 49 48))
    (set! ss (call-leaf st_64 (call-leaf st_streams_state)))
    (if (!= ss 0)
      (progn
        (call-leaf lg_s (bytes " q")) (call-leaf lg_u (call-leaf ld64 (+ ss (call-leaf ss_comm_seq))))
        (call-leaf lg_cu (call-leaf ld64 (+ (+ ss (call-leaf ss_lanes)) (call-leaf lane_seq))))))
    (return 0)))

;; Log the words of the request, with @ for the snapshot file.
(def- lg_request () -> i64
  (let ((i i64 3) (n i64 (call-leaf nt)))
    (call-leaf lg_z (call-leaf tok 2))
    (while (< i n)
      (call-leaf lg_c 32)
      (if (= (call-leaf c_int (call-leaf c_strcmp (call-leaf tok i) (call-leaf gat (offsetof G path)))) 0)
        (call-leaf lg_c 64)
        (call-leaf lg_z (call-leaf tok i)))
      (set! i (+ i 1)))
    (return (call-leaf lg_s (bytes " ->")))))
(def- show_flag ((c i64) (v i64)) -> i64
  (call-leaf show 32)
  (call-leaf show c)
  (if (>= v 100) (call-leaf show (+ 48 (udiv v 100))))
  (if (>= v 10) (call-leaf show (+ 48 (urem (udiv v 10) 10))))
  (return (call-leaf show (+ 48 (urem v 10)))))

;; Runs one request and records its reply. Payload, error code and error text start with a mark, and have zeros behind it.
(def- request () -> i64
  (let ((pay i64 (call-leaf zalloc 512)) (ec i64 (call-leaf zalloc 64)) (eb i64 (call-leaf zalloc 256)) (r i64 0) (en i64 0) (fx i64 0))
    (call-leaf put_cstr pay (bytes "P"))
    (call-leaf put_cstr eb (bytes "KEEP"))
    (call-leaf lg_request)
    (call-leaf c_setspecific (call-leaf gget (offsetof G clock_key)) 0)
    (call-leaf st32 (call-leaf c_errno_at) 0)
    (call-leaf c_feclear (call-leaf fe_all))
    (set! r (call-leaf etb_dispatch (call-leaf gget (offsetof G st)) (call-leaf tok 2) (call-leaf gat (offsetof G toks)) (call-leaf nt) pay 512
                       ec eb 256))
    (set! en (call-leaf lds32 (call-leaf c_errno_at)))
    (set! fx (call-leaf fp_flags))
    (call-leaf gset (offsetof G fh)
      (* (bit-xor (call-leaf gget (offsetof G fh)) (call-leaf c_uint (+ (* en 32) fx))) 1099511628211))
    (call-leaf show_flag 101 en)
    (call-leaf show_flag 120 fx)
    (call-leaf lg_s (bytes " => ")) (call-leaf lg_d r) (call-leaf lg_c 32) (call-leaf lg_z ec)
    (call-leaf lg_c 124) (call-leaf lg_z eb) (call-leaf lg_c 124) (call-leaf lg_z pay)
    (call-leaf state_log)
    (call-leaf lg_c 10)
    (call-leaf c_free pay) (call-leaf c_free ec) (call-leaf c_free eb)
    (return (call-leaf c_int r))))

;; ---- Cases ----

;; Requests of the case c, whatever is between its semicolons.
(def- count_requests ((c i64)) -> i64
  (let ((n i64 1))
    (while (!= (call-leaf ld8 c) 0) (if (= (call-leaf ld8 c) 59) (set! n (+ n 1))) (set! c (+ c 1)))
    (return n)))

;; Set the limit of a written file, which is at rl.
(def- limit_file ((rl i64) (n i64)) -> i64
  (call-leaf st64 rl n)
  (return (call-leaf c_setrlimit 1 rl)))

;; Load the module outside the trace.
(def- warm_up () -> i64
  (let ((ec i64 (call-leaf alloc 64)) (eb i64 (call-leaf alloc 256)))
    (call-leaf gset (offsetof G quiet) 1)
    (call-leaf etb_ensure_mod (call-leaf gget (offsetof G st)) ec eb 256)
    (call-leaf gset (offsetof G quiet) 0)
    (call-leaf c_free ec) (call-leaf c_free eb)
    (call-leaf st8 (call-leaf st_at (call-leaf st_poisoned)) 0)
    (return (call-leaf st64 (call-leaf st_at (call-leaf st_cuda_launches)) 0))))

(def- lg_head ((swept i64) (warm i64) (cap i64)) -> i64
  (call-leaf lg_c 91) (call-leaf lg_u swept) (call-leaf lg_s (bytes " w")) (call-leaf lg_u warm)
  (call-leaf lg_s (bytes " c")) (call-leaf lg_u cap) (call-leaf lg_s (bytes " f")) (call-leaf lg_d (call-leaf gget (offsetof G fail)))
  (call-leaf lg_s (bytes " o")) (call-leaf lg_d (call-leaf gget (offsetof G oom)))
  (call-leaf lg_s (bytes " n")) (call-leaf lg_d (call-leaf gget (offsetof G null_at)))
  (return (call-leaf lg_s (bytes "]\n"))))

;; Run the requests of the case and change request number pick: word 3 + k / 31 to bound k mod 31 for a sweep k >= 0, or in one
;; or two seeded ways when seeded is 1. That request runs in a graph capture when cap is 1.
(def- run_requests ((pick_k i64) (sweep_k i64) (seeded i64) (cap i64)) -> i64
  (let ((k i64 0) (m i64 0) (w_at i64 0) (h i64 0) (g i64 (call-leaf graph)) (hs i64 0))
    (while (= (call-leaf next_req) 1)
      (if (and (>= sweep_k 0) (= k pick_k))
        (progn
          (set! w_at (+ 3 (udiv sweep_k 31)))
          (if (>= w_at (call-leaf nt)) (break))
          (if (= (call-leaf is_path w_at) 0) (call-leaf tok_i w_at (table-ref bounds (urem sweep_k 31))))))
      (if (and (= seeded 1) (= k pick_k))
        (progn (set! m (+ 1 (call-leaf rnd 2))) (while (> m 0) (call-leaf mutate) (set! m (- m 1)))))
      (if (and (= cap 1) (= k pick_k))
        (progn
          (call-leaf st8 (call-leaf st_at (call-leaf st_is_capturing)) 1)
          (call-leaf st32 (call-leaf st_at (call-leaf st_capturing_gid)) 1)
          (call-leaf st8 (+ g (call-leaf cg_in_use)) 1)))
      (call-leaf request)
      (call-leaf st8 (call-leaf st_at (call-leaf st_is_capturing)) 0)
      (set! h 0)
      (set! hs (call-leaf ld64 (+ g (call-leaf cg_flash_handles))))
      (while (u< h (call-leaf ld64 (+ g (call-leaf cg_n_flash_handles))))
        (call-leaf lg_s (bytes " h"))
        (call-leaf lg_u (call-leaf ld64 (+ hs (* h 8))))
        (set! h (+ h 1)))
      (call-leaf c_free hs)
      (call-leaf st64 (+ g (call-leaf cg_flash_handles)) 0)
      (call-leaf st64 (+ g (call-leaf cg_n_flash_handles)) 0)
      (set! k (+ k 1)))
    (return 0)))

;; Log the size and digest of the snapshot file, and delete it.
(def- lg_file () -> i64
  (let ((path i64 (call-leaf gat (offsetof G path))) (fd i64 0) (n i64 0) (b i64 (call-leaf gat (offsetof G file))))
    (set! fd (call-leaf c_int (call-leaf c_open path 0)))
    (if (< fd 0) (return 0))
    (set! n (call-leaf c_read fd b (countof G file)))
    (call-leaf lg_s (bytes "file "))
    (if (< n 0) (progn (call-leaf lg_c 45) (call-leaf lg_u (- 0 n))) (call-leaf lg_u n))
    (call-leaf lg_c 32) (call-leaf lg_x (call-leaf digest b n)) (call-leaf lg_c 10)
    (call-leaf c_close fd)
    (return (call-leaf c_unlink path))))

;; The pinned buffer of snapshot slot s when nobody will free it: then the runtime leaves CUDA buffers to the driver.
(def- left_buffer ((s i64)) -> i64
  (let ((e i64 (call-leaf st_64 (call-leaf st_etbe_state))) (d i64 0))
    (if (= e 0) (return 0))
    (if (and (= (call-leaf st_u8 (call-leaf st_poisoned)) 0) (= (call-leaf st_u8 (call-leaf st_is_capturing)) 0)) (return 0))
    (set! d (+ (+ e (call-leaf es_dslots)) (* s (call-leaf dslot_size))))
    (return (if (= (call-leaf ld8 (+ d (call-leaf ds_pinned_is_cu))) 1) (call-leaf ld64 (+ d (call-leaf ds_pinned_buf))) 0))))

;; Tear the session down, in a capture or poisoned for some i.
(def- end_session ((i i64)) -> i64
  (let ((a i64 0) (b i64 0))
    (if (= (urem i 7) 3) (call-leaf st8 (call-leaf st_at (call-leaf st_is_capturing)) 1))
    (if (= (urem i 7) 5) (call-leaf st8 (call-leaf st_at (call-leaf st_poisoned)) 1))
    (set! a (call-leaf left_buffer 0))
    (set! b (call-leaf left_buffer 1))
    (call-leaf etb_shutdown (call-leaf gget (offsetof G st)))
    (call-leaf lg_c 10)
    (call-leaf c_free a) (call-leaf c_free b)
    (call-leaf st8 (call-leaf st_at (call-leaf st_is_capturing)) 0)
    (if (!= (call-leaf st_64 (call-leaf st_etbe_state)) 0) (call-leaf die (bytes "the shutdown left the ETBE state")))
    (return 0)))

;; One case: a warm or cold module, then its requests in order. One of them is changed. i < 1 keeps the case as it is, with driver
;; call fail or allocation oom failing, and in a warm capture if capt is set.
(def- run_case ((c i64) (i i64) (fail i64) (oom i64) (capt i64)) -> i64
  (let ((sweep i64 (call-leaf gget (offsetof G sweep))) (random i64 0) (rl i64 (call-leaf alloc 16)) (cur i64 0) (nreq i64 0) (chosen i64 0)
        (warm i64 capt) (cap i64 capt) (calls i64 0) (allocs i64 0))
    (set! random (if (and (> i 0) (< i sweep)) 1 0))
    (call-leaf fresh)
    (call-leaf gset (offsetof G next) c) (call-leaf gset (offsetof G ns) 0) (call-leaf gset (offsetof G calls) 0)
    (call-leaf gset (offsetof G fail) 0) (call-leaf gset (offsetof G wfail) 0)
    (if (= random 1) (if (= (call-leaf rnd 3) 0) (call-leaf gset (offsetof G wfail) (+ 1 (call-leaf rnd 4)))))
    (call-leaf c_getrlimit 1 rl)
    (set! cur (call-leaf ld64 rl))
    (set! nreq (call-leaf count_requests c))
    (set! chosen (if (>= i sweep) (- nreq 1) (call-leaf rnd nreq)))
    (if (and (= capt 0) (> i 0)) (if (!= (call-leaf rnd 8) 0) (set! warm 1)))
    (if (and (= capt 0) (= random 1) (= warm 1)) (if (= (call-leaf rnd 4) 0) (set! cap 1)))
    (if (= warm 1) (call-leaf warm_up))
    (if (= (call-leaf gget (offsetof G wfail)) 2) (call-leaf limit_file rl 100))
    (if (= random 1) (if (= (call-leaf rnd 12) 0) (call-leaf st8 (call-leaf st_at (call-leaf st_is_cuda)) 0)))
    (call-leaf st64 (call-leaf st_at (call-leaf st_comp_epoch)) 7)
    (call-leaf gset (offsetof G calls) 0)
    (call-leaf gset (offsetof G fail) fail)
    (if (= random 1) (if (= (call-leaf rnd 4) 0) (call-leaf gset (offsetof G fail) (+ 1 (call-leaf rnd 20)))))
    (call-leaf gset (offsetof G allocs) 0)
    (call-leaf gset (offsetof G oom) oom)
    (if (and (= oom 0) (= random 1)) (if (= (call-leaf rnd 6) 0) (call-leaf gset (offsetof G oom) (+ 1 (call-leaf rnd 4)))))
    (call-leaf lg_head (if (< i sweep) 0 1) warm cap)
    (if (and (= i 0) (= fail 0) (= oom 0) (= capt 0) (= (call-leaf gget (offsetof G null_at)) 0)) (call-leaf gset (offsetof G plain) 1))
    (call-leaf run_requests chosen (- i sweep) random cap)
    (call-leaf gset (offsetof G plain) 0)
    (set! calls (call-leaf gget (offsetof G calls)))
    (set! allocs (call-leaf gget (offsetof G allocs)))
    (call-leaf gset (offsetof G fail) 0) (call-leaf gset (offsetof G oom) 0) (call-leaf gset (offsetof G nt) 3)
    (call-leaf put_cstr (call-leaf tok 2) (bytes "ETBE_DELTA_CKPT_WAIT"))
    (call-leaf gset (+ (offsetof G toks) 16) (call-leaf tok 2))
    (call-leaf request)
    (call-leaf limit_file rl cur)
    (call-leaf c_free rl)
    (call-leaf lg_file)
    (call-leaf end_session i)
    (call-leaf gset (offsetof G calls) calls)
    (return (call-leaf gset (offsetof G allocs) allocs))))
