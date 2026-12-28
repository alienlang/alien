;;; tests/ml/ffi/host_leaves/w20_pure_drivers/w2g_real_moe.als -- MoE layers from end to end over a mock device made of host
;;; memory: an expert-parallel forward pass as rank 1 of 4, for f32 and bf16, with uneven counts, an empty batch, metadata
;;; that disagrees and injected faults. Then a single-device forward pass and its kernels, and grouped backward passes.

(extern-leaf c_setenv "setenv" ((name i64) (value i64) (over i64)) -> i64)

;; ---- The mock device of these tests ----

(def- reset_logs () -> i64
  (call-leaf gset (offsetof G n_clear) 0) (call-leaf gset (offsetof G n_gemm) 0) (call-leaf gset (offsetof G n_log) 0)
  (call-leaf gset (offsetof G n_spans) 0) (call-leaf gset (offsetof G gemm_fail) 0)
  (call-leaf gset (offsetof G n_preflight) 0)
  (call-leaf gset (offsetof G n_meta) 0) (call-leaf gset (offsetof G n_send) 0) (call-leaf gset (offsetof G n_recv) 0)
  (call-leaf gset (offsetof G n_dtod) 0) (call-leaf gset (offsetof G n_sync) 0) (call-leaf gset (offsetof G n_group) 0)
  (call-leaf gset (offsetof G n_perm) 0) (call-leaf gset (offsetof G sync_log) 0)
  (call-leaf gset (offsetof G sync_stream) 0)
  (return (call-leaf c_memset (call-leaf gat (offsetof G perm)) 0 2048)))
;; Slot i as a tensor of n elements in zeroed memory of its own.
(def- tensor ((i i64) (dt i64) (n i64)) -> i64
  (let ((cell i64 (call-leaf alloc 8)) (p i64 0) (last i64 (call-leaf fat (offsetof At last_new))))
    (call-leaf real_alloc cell (* n (call-leaf width dt)))
    (set! p (call-leaf ld64 cell))
    (call-leaf c_free cell)
    (if (> i (call-leaf lds32 last)) (call-leaf st32 last i))
    (return (call-leaf tensor_at i dt n p))))
(extern-leaf real_alloc "w2m_r_alloc" ((out i64) (n i64)) -> i64)
(def- free_device () -> i64
  (let ((n i64 (call-leaf gget (offsetof G n_alloc))))
    (while (> n 0) (set! n (- n 1)) (call-leaf c_free (call-leaf vec_get (offsetof G allocs) n)))
    (call-leaf gset (offsetof G real_moe) 0) (call-leaf gset (offsetof G real_awq) 0)
    (return (call-leaf gset (offsetof G n_alloc) 0))))
;; A state whose device is host memory, with MoE kernels 300 to 323 and AWQ kernels 400 to 412.
(def- real_state () -> i64
  (call-leaf new_state 300 400)
  (call-leaf put32 (offsetof At last_new) 48)
  (call-leaf hook (offsetof At launch) (offsetof Mock r_launch))
  (call-leaf hook (offsetof At memset8) (offsetof Mock r_memset))
  (call-leaf hook (offsetof At memset32) (offsetof Mock r_memset32))
  (call-leaf hook (offsetof At alloc) (offsetof Mock r_alloc))
  (call-leaf hook (offsetof At free) (offsetof Mock r_free)) (call-leaf hook (offsetof At sync) (offsetof Mock r_sync))
  (call-leaf hook (offsetof At htod) (offsetof Mock r_copy))
  (call-leaf hook (offsetof At htod_a) (offsetof Mock r_copy))
  (call-leaf hook (offsetof At dtoh) (offsetof Mock r_copy))
  (call-leaf hook (offsetof At dtoh_a) (offsetof Mock r_copy))
  (call-leaf hook (offsetof At dtod) (offsetof Mock r_dtod))
  (call-leaf hook (offsetof At dtod_a) (offsetof Mock r_dtod))
  (call-leaf hook (offsetof At ev_create) (offsetof Mock r_event))
  (call-leaf hook (offsetof At ev_destroy) (offsetof Mock ok))
  (call-leaf hook (offsetof At ev_record) (offsetof Mock ok)) (call-leaf hook (offsetof At ev_sync) (offsetof Mock ok))
  (call-leaf hook (offsetof At wait_event) (offsetof Mock ok))
  (call-leaf put8 (offsetof At bl_loaded) 1) (call-leaf put64 (offsetof At bl_handle) 0x55)
  (call-leaf hook (offsetof At bl_sgemm) (offsetof Mock r_sgemm))
  (call-leaf hook (offsetof At bl_gemm_ex) (offsetof Mock r_gemm_ex))
  (call-leaf hook (offsetof At bl_stream) (offsetof Mock ok)) (call-leaf hook (offsetof At bl_math) (offsetof Mock ok))
  (call-leaf gset (offsetof G real_moe) (+ (call-leaf gget (offsetof G moe)) (offsetof Moe fn)))
  (return (call-leaf gset (offsetof G real_awq) (call-leaf fat (offsetof At awq_fn)))))
;; Process group 0 as rank 1 of 4 over the mock NCCL.
(def- process_group () -> i64
  (let ((name i64 (call-leaf cstr (bytes "ALIEN_ML_DIST_FAST_EXCHANGE"))) (zero i64 (call-leaf cstr (bytes "0")))
        (g i64 (call-leaf gget (offsetof G group))))
    (call-leaf c_setenv name zero 1)
    (call-leaf c_free name) (call-leaf c_free zero)
    (call-leaf mock_nccl (call-leaf gget (offsetof G nccl)))
    (call-leaf mock_p2p (call-leaf gget (offsetof G p2p)))
    ;; The group belongs to the daemon, whose owner tag is null.
    (call-leaf c_memset g 0 (sizeof Group))
    (call-leaf st8 (+ g (offsetof Group active)) 1) (call-leaf st8 (+ g (offsetof Group is_nccl)) 1)
    (call-leaf st32 (+ g (offsetof Group world_size)) 4) (call-leaf st32 (+ g (offsetof Group rank)) 1)
    (call-leaf st64 (+ g (offsetof Group nccl_comm)) 0xfeed)
    (return (call-leaf st32 (+ g (offsetof Group timeout_ms)) 5000))))
(def- mock_nccl ((p i64)) -> i64
  (call-leaf c_memset p 0 (sizeof Nccl))
  (call-leaf st8 (+ p (offsetof Nccl loaded)) 1)
  (call-leaf hook_at (+ p (offsetof Nccl ncclAllGather)) (offsetof Mock r_all_gather))
  (return (call-leaf hook_at (+ p (offsetof Nccl ncclCommDestroy)) (offsetof Mock ok))))
(def- mock_p2p ((p i64)) -> i64
  (call-leaf c_memset p 0 (sizeof P2p))
  (call-leaf st8 (+ p (offsetof P2p tried)) 1) (call-leaf st8 (+ p (offsetof P2p p2p_ok)) 1)
  (call-leaf st8 (+ p (offsetof P2p cu_tried)) 1)
  (call-leaf hook_at (+ p (offsetof P2p ncclGroupStart)) (offsetof Mock r_group_start))
  (call-leaf hook_at (+ p (offsetof P2p ncclGroupEnd)) (offsetof Mock ok))
  (call-leaf hook_at (+ p (offsetof P2p ncclSend)) (offsetof Mock r_send))
  (call-leaf hook_at (+ p (offsetof P2p ncclRecv)) (offsetof Mock r_recv))
  (call-leaf hook_at (+ p (offsetof P2p ncclCommGetAsyncError)) (offsetof Mock r_async_error))
  (call-leaf hook_at (+ p (offsetof P2p ncclCommAbort)) (offsetof Mock ok))
  (return (call-leaf hook_at (+ p (offsetof P2p cuStreamQuery)) (offsetof Mock ok))))

;; ---- Logs ----

(def- log_at ((i i64)) -> i64 (return (+ (call-leaf gat (offsetof G logs)) (* i (sizeof Launch)))))
(def- log_fn ((i i64)) -> i64 (return (call-leaf ld64 (call-leaf log_at i))))
(def- log_word ((i i64) (k i64)) -> i64 (return (call-leaf ld64
                                                    (+ (call-leaf log_at i) (+ (offsetof Launch word) (* k 8))))))
(def- log_int ((i i64) (k i64)) -> i64 (return (call-leaf ld64
                                                   (+ (call-leaf log_at i) (+ (offsetof Launch int) (* k 8))))))
(def- n_log () -> i64 (return (call-leaf gget (offsetof G n_log))))
;; Launches of MoE kernel k.
(def- count_fn ((k i64)) -> i64
  (let ((i i64 0) (n i64 0) (fn i64 (call-leaf moe_fn k)))
    (while (< i (call-leaf n_log)) (if (= (call-leaf log_fn i) fn) (set! n (+ n 1))) (set! i (+ i 1)))
    (return n)))
(def- span_count ((i i64)) -> i64 (return (call-leaf ld64 (+ (call-leaf gat (offsetof G spans)) (* i (sizeof Spans))))))
;; Word w of span k in list i: 0 source, 1 destination, 2 bytes.
(def- span_word ((i i64) (k i64) (w i64)) -> i64
  (return (call-leaf ld64 (+ (call-leaf gat (offsetof G spans))
                             (+ (* i (sizeof Spans)) (+ (offsetof Spans span) (* (+ (* k 3) w) 8)))))))
(def- span_size ((i i64) (k i64)) -> i64 (return (call-leaf span_word i k 2)))
;; 1 if clear i covers n bytes at d.
(def- cleared ((i i64) (d i64) (n i64)) -> i64
  (let ((r i64 (+ (call-leaf gat (offsetof G clears)) (* i (sizeof Clear)))))
    (return (if (and (= (call-leaf ld64 r) d) (= (call-leaf ld64 (+ r (offsetof Clear n))) n)) 1 0))))
(def- n_clear () -> i64 (return (call-leaf gget (offsetof G n_clear))))
(def- n_gemm () -> i64 (return (call-leaf gget (offsetof G n_gemm))))
(def- gemm_get ((i i64) (off i64)) -> i64 (return (call-leaf ld64
                                                      (+ (+ (call-leaf gat (offsetof G gemms)) (* i (sizeof Gemm)))
                                                         off))))
;; Matrix product i is m by n with inner dimension k.
(def- gemm_is ((i i64) (m i64) (n i64) (k i64)) -> i64
  (if (or (!= (call-leaf gemm_get i (offsetof Gemm m)) m) (!= (call-leaf gemm_get i (offsetof Gemm n)) n)
          (!= (call-leaf gemm_get i (offsetof Gemm k)) k))
    (call-leaf die (bytes "matrix product has another shape")))
  (return 0))
;; Its operands are b, a and c, with b as it is and a transposed if ta is 1.
(def- gemm_on ((i i64) (b i64) (a i64) (c i64) (ta i64)) -> i64
  (if (or (!= (call-leaf gemm_get i (offsetof Gemm b)) b) (!= (call-leaf gemm_get i (offsetof Gemm a)) a)
          (!= (call-leaf gemm_get i (offsetof Gemm c)) c))
    (call-leaf die (bytes "matrix product has other operands")))
  (if (or (!= (call-leaf gemm_get i (offsetof Gemm opb)) 0) (!= (call-leaf gemm_get i (offsetof Gemm opa)) ta))
    (call-leaf die (bytes "matrix product has other transposes")))
  (return 0))
;; The first n products transpose the weights and nothing else, as every forward product does.
(def- forward_ops ((n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (if (or (!= (call-leaf gemm_get i (offsetof Gemm opb)) 1) (!= (call-leaf gemm_get i (offsetof Gemm opa)) 0))
        (call-leaf die (bytes "forward product has other transposes")))
      (set! i (+ i 1)))
    (return 0)))

;; ---- Expert-parallel forward pass ----

;; Rows for each of the 8 experts from ranks 0 to 3. Rank 1 owns experts 2 and 3.
(const-table rank_rows (array u8 32) (1 1 2 0 1 1 1 1  1 2 0 1 1 0 2 1  0 2 1 1 0 2 1 1  2 0 1 2 1 1 0 1))
(def- set_rows () -> i64
  (let ((i i64 0))
    (while (< i 32)
      (call-leaf st32 (+ (call-leaf gat (offsetof G rank_counts)) (* i 4)) (table-ref rank_rows i)) (set! i (+ i 1)))
    (set! i 0)
    (while (< i 8)
      (call-leaf st32 (+ (call-leaf gat (offsetof G counts)) (* i 4)) (table-ref rank_rows (+ 8 i))) (set! i (+ i 1)))
    (return 0)))
;; Request a pass with sequence number seq on slots x to x + 3 (input, logits, gate and down weights) or other inputs.
(def- ep_forward ((seq i64) (x i64) (logits i64) (gate i64) (rows i64)) -> i64
  (call-leaf cmd (bytes "MOE_EP_FORWARD 0")) (call-leaf num seq)
  (call-leaf num4 (call-leaf slot_handle x) (call-leaf slot_handle logits) (call-leaf slot_handle gate)
      (call-leaf slot_handle (+ gate 1)))
  (call-leaf num rows)
  (return (call-leaf t_s (bytes " 8 2 16 32"))))
(def- preflight_is ((i i64) (seq i64) (op i64)) -> i64
  (if (or (!= (call-leaf vec_get (offsetof G pf_seqs) i) seq) (!= (call-leaf vec_get (offsetof G pf_ops) i) op))
    (call-leaf die (bytes "preflight record")))
  (return 0))
(def- drop_result ((live i64)) -> i64
  (call-leaf payload 0)
  (if (= (call-leaf hnd 0) 0) (call-leaf die (bytes "no result tensor")))
  (call-leaf drop (call-leaf hnd 0))
  (if (!= (call-leaf live_slots) live) (call-leaf die (bytes "a pass leaks tensors")))
  (return 0))
(def- ep_f32 () -> i64
  (let ((live i64 (call-leaf live_slots)))
    (call-leaf reset_logs) (call-leaf gset (offsetof G ep_mode) 0)
    (call-leaf ep_forward 10 1 2 3 4) (call-leaf must_run 0)
    ;; Three preflights (sequence 10 operation 2, then 11 and 12 operation 7), one metadata exchange, six sends and receives.
    (if (or (!= (call-leaf gget (offsetof G n_preflight)) 3) (!= (call-leaf gget (offsetof G n_meta)) 1))
      (call-leaf die (bytes "collectives")))
    (call-leaf preflight_is 0 10 2) (call-leaf preflight_is 1 11 7) (call-leaf preflight_is 2 12 7)
    (if (or (!= (call-leaf gget (offsetof G n_send)) 6) (!= (call-leaf gget (offsetof G n_recv)) 6)
            (!= (call-leaf gget (offsetof G n_group)) 2) (< (call-leaf gget (offsetof G n_dtod)) 2))
      (call-leaf die (bytes "point-to-point transfers")))
    ;; Four stages: pack, reorder, combine, unpack.
    (if (or (!= (call-leaf gget (offsetof G n_spans)) 4) (!= (call-leaf span_count 0) 6) (!= (call-leaf span_count 1) 6)
            (!= (call-leaf span_count 2) 9) (!= (call-leaf span_count 3) 4))
      (call-leaf die (bytes "span lists")))
    ;; Pack: 192 bytes for peer 0, 64 and 128 of padding for peers 1 and 2, 192 for peer 3.
    (if (or (!= (call-leaf span_size 0 0) 192) (!= (call-leaf span_size 0 1) 64) (!= (call-leaf span_word 0 2 0) -1)
            (!= (call-leaf span_size 0 2) 128) (!= (call-leaf span_size 0 3) 64) (!= (call-leaf span_size 0 5) 192))
      (call-leaf die (bytes "pack spans")))
    ;; Unpack has the four data spans and no padding.
    (if (or (!= (call-leaf span_size 3 0) 192) (!= (call-leaf span_size 3 1) 64) (!= (call-leaf span_size 3 2) 64)
            (!= (call-leaf span_size 3 3) 192))
      (call-leaf die (bytes "unpack spans")))
    ;; Both local experts get four rows: two products each.
    (if (or (!= (call-leaf n_gemm) 4) (!= (call-leaf gemm_get 0 (offsetof Gemm bf16)) 0))
      (call-leaf die (bytes "f32 products")))
    (call-leaf forward_ops 4)
    (call-leaf gemm_is 0 4 64 16) (call-leaf gemm_is 1 4 64 16) (call-leaf gemm_is 2 4 16 32)
    (call-leaf gemm_is 3 4 16 32)
    (if (or (!= (call-leaf count_fn 19) 1) (!= (call-leaf count_fn 20) 0))
      (call-leaf die (bytes "f32 SwiGLU launches")))
    (return (call-leaf drop_result live))))
(def- ep_bf16 () -> i64
  (let ((live i64 (call-leaf live_slots)))
    (call-leaf reset_logs) (call-leaf gset (offsetof G ep_mode) 0)
    (call-leaf ep_forward 20 5 6 7 4) (call-leaf must_run 0)
    (if (or (!= (call-leaf n_gemm) 4) (!= (call-leaf gemm_get 0 (offsetof Gemm bf16)) 1)
            (!= (call-leaf gget (offsetof G n_spans)) 4))
      (call-leaf die (bytes "bf16 products")))
    (call-leaf forward_ops 4)
    (if (or (!= (call-leaf count_fn 19) 0) (!= (call-leaf count_fn 20) 1))
      (call-leaf die (bytes "bf16 SwiGLU launches")))
    (return (call-leaf drop_result live))))
;; No rows anywhere: a preflight with operation 5 instead of transfers and products.
(def- ep_empty () -> i64
  (let ((live i64 0))
    (call-leaf tensor 9 0 0) (call-leaf tensor 10 0 0)
    (set! live (call-leaf live_slots))
    (call-leaf reset_logs) (call-leaf gset (offsetof G ep_mode) 1)
    (call-leaf ep_forward 30 9 10 3 0) (call-leaf must_run 0)
    (if (!= (call-leaf gget (offsetof G n_preflight)) 2) (call-leaf die (bytes "collectives of an empty batch")))
    (call-leaf preflight_is 1 31 5)
    (if (or (!= (call-leaf gget (offsetof G n_spans)) 0) (!= (call-leaf n_gemm) 0))
      (call-leaf die (bytes "work for an empty batch")))
    (return (call-leaf drop_result live))))
(def- ep_mismatch () -> i64
  (let ((live i64 (call-leaf live_slots)))
    (call-leaf reset_logs) (call-leaf gset (offsetof G ep_mode) 2)
    (call-leaf ep_forward 10 1 2 3 4) (call-leaf must_fail 0)
    (if (or (= (call-leaf code_is (bytes "ERR_DIST_SCHEDULE_MISMATCH")) 0)
            (= (call-leaf ld8 (+ (call-leaf gget (offsetof G group)) (offsetof Group aborted))) 0)
            (!= (call-leaf live_slots) live))
      (call-leaf die (bytes "metadata mismatch")))
    (return 0)))
;; Faults 0 to 3 are named pre, dispatch, combine and post.
(def- fault_name ((k i64)) -> i64
  (return (cond ((= k 0) (call-leaf t_s (bytes "pre"))) ((= k 1) (call-leaf t_s (bytes "dispatch")))
            ((= k 2) (call-leaf t_s (bytes "combine")))
                (else (call-leaf t_s (bytes "post"))))))
(def- names_fault ((k i64)) -> i64
  (return (cond ((= k 0) (call-leaf msg_has (bytes "pre"))) ((= k 1) (call-leaf msg_has (bytes "dispatch")))
                ((= k 2) (call-leaf msg_has (bytes "combine"))) (else (call-leaf msg_has (bytes "post"))))))
(def- ep_faults () -> i64
  (let ((live i64 (call-leaf live_slots)) (k i64 0))
    (while (< k 4)
      (call-leaf process_group) (call-leaf reset_logs) (call-leaf gset (offsetof G ep_mode) 0)
      (call-leaf cmd (bytes "MOE_EP_FAULT ")) (call-leaf fault_name k) (call-leaf must_run 0)
      (call-leaf ep_forward 10 1 2 3 4) (call-leaf must_fail 0)
      (if (or (= (call-leaf code_is (bytes "ERR_MOE_FAULT_INJECTED")) 0) (= (call-leaf names_fault k) 0)
              (!= (call-leaf fault) 0)
              (!= (call-leaf live_slots) live))
        (call-leaf die (bytes "injected fault")))
      (set! k (+ k 1)))
    (return 0)))

;; ---- Single-device forward pass and its kernels ----

(def- local_forward () -> i64
  (let ((live i64 0))
    (call-leaf tensor 11 0 8192) (call-leaf tensor 12 0 4096)
    (set! live (call-leaf live_slots))
    (call-leaf reset_logs)
    (call-leaf cmd (bytes "MOE_FORWARD f32"))
    (call-leaf num4 (call-leaf slot_handle 1) (call-leaf slot_handle 2) (call-leaf slot_handle 11)
        (call-leaf slot_handle 12))
    (call-leaf t_s (bytes " 4 8 2 16 32"))
    (call-leaf must_run 0)
    ;; Six experts have rows: 1, 2, 1, 1, 2 and 1.
    (if (or (!= (call-leaf n_gemm) 12) (!= (call-leaf gemm_get 0 (offsetof Gemm m)) 1)
            (!= (call-leaf gemm_get 1 (offsetof Gemm m)) 2))
      (call-leaf die (bytes "products of one device")))
    (call-leaf forward_ops 12)
    (return (call-leaf drop_result live))))
;; Combine, permute backward, unpermute backward and router backward on a fresh route, whose outputs are handles 0 to 6:
;; ids, weights, probabilities, counts, offsets, map and one more.
(def- kernel_steps () -> i64
  (let ((sorted i64 (call-leaf tensor 13 0 128)))
    (call-leaf router (call-leaf slot_handle 2)) (call-leaf must_run 0)
    (if (!= (call-leaf payload 0) 7) (call-leaf die (bytes "router outputs of the real mock")))
    (call-leaf cmd (bytes "MOE_UNPERMUTE_COMBINE")) (call-leaf num sorted)
    (call-leaf num2 (call-leaf hnd 5) (call-leaf hnd 1))
    (call-leaf t_s (bytes " 4 2 16")) (call-leaf must_run 0)
    (call-leaf payload 7) (call-leaf drop (call-leaf hnd 7))
    (call-leaf cmd (bytes "MOE_PERMUTE_BWD")) (call-leaf num2 sorted (call-leaf hnd 5))
    (call-leaf t_s (bytes " 4 2 16"))
    (call-leaf must_run 0)
    (call-leaf payload 7) (call-leaf drop (call-leaf hnd 7))
    (call-leaf cmd (bytes "MOE_UNPERMUTE_BWD"))
    (call-leaf num4 (call-leaf slot_handle 1) sorted (call-leaf hnd 5) (call-leaf hnd 1))
    (call-leaf t_s (bytes " 4 2 16")) (call-leaf must_run 0)
    (if (!= (call-leaf payload 7) 2) (call-leaf die (bytes "outputs of MOE_UNPERMUTE_BWD")))
    (call-leaf reset_logs)
    (call-leaf cmd (bytes "MOE_ROUTER_BWD"))
    (call-leaf num4 (call-leaf hnd 2) (call-leaf hnd 0) (call-leaf hnd 1) (call-leaf hnd 3))
    (call-leaf num (call-leaf hnd 8)) (call-leaf t_s (bytes " 4 8 2 0.25")) (call-leaf must_run 0)
    ;; The auxiliary loss weight reaches the kernel as 0.25 / 4.
    (if (or (!= (call-leaf n_log) 1) (!= (call-leaf log_fn 0) (call-leaf moe_fn 18))
            (!= (call-leaf log_int 0 0) 0x3d800000))
      (call-leaf die (bytes "launch of MOE_ROUTER_BWD")))
    (call-leaf payload 9)
    (return (call-leaf drop_all 0 10))))
(def- moe_forward () -> i64
  (call-leaf real_state) (call-leaf process_group) (call-leaf set_rows)
  (call-leaf tensor 1 0 64) (call-leaf tensor 2 0 32) (call-leaf tensor 3 0 2048) (call-leaf tensor 4 0 1024)
  (call-leaf tensor 5 8 64) (call-leaf tensor 6 8 32) (call-leaf tensor 7 8 2048) (call-leaf tensor 8 8 1024)
  (call-leaf ep_f32) (call-leaf ep_bf16) (call-leaf ep_empty) (call-leaf ep_mismatch) (call-leaf ep_faults)
  (call-leaf local_forward) (call-leaf kernel_steps)
  (call-leaf st8 (+ (call-leaf gget (offsetof G group)) (offsetof Group active)) 0)
  (call-leaf free_state)
  (return (call-leaf free_device)))

;; ---- Grouped backward pass. Four experts share 6 rows of width 16 with 32 hidden units: 0, 4, 0 and 2 rows. ----

(def- backward ((bf16 i64) (x i64) (dy i64) (gate i64) (rows i64)) -> i64
  (if (= bf16 1) (call-leaf cmd (bytes "MOE_GROUPED_GEMM_BWD_BF16")) (call-leaf cmd (bytes "MOE_GROUPED_GEMM_BWD_F32")))
  (call-leaf num2 (call-leaf slot_handle x) (call-leaf slot_handle dy))
  (call-leaf num (call-leaf slot_handle 1))
  (call-leaf num2 (call-leaf slot_handle gate) (call-leaf slot_handle (+ gate 1)))
  (call-leaf num rows)
  (return (call-leaf t_s (bytes " 4 16 32"))))
(def- three_outputs () -> i64
  (if (!= (call-leaf payload 0) 3) (call-leaf die (bytes "outputs of a backward pass")))
  (return 0))
(def- drop_three ((live i64)) -> i64
  (call-leaf drop_all 0 3)
  (if (!= (call-leaf live_slots) live) (call-leaf die (bytes "a backward pass leaks tensors")))
  (return 0))
;; Two products recompute the activations. For each expert with rows, two more give the activation and down gradients, and
;; two the input and gate gradients.
(def- backward_f32 ((live i64)) -> i64
  (let ((dx i64 0) (dg i64 0) (dd i64 0) (x i64 (call-leaf dev_of 2)) (dy i64 (call-leaf dev_of 3))
        (g i64 (call-leaf dev_of 4))
        (d i64 (call-leaf dev_of 5)) (gu i64 0) (act i64 0) (dact i64 0))
    (call-leaf reset_logs)
    (call-leaf backward 0 2 3 4 6) (call-leaf must_run 0) (call-leaf three_outputs)
    (set! dx (call-leaf dev_of_handle (call-leaf hnd 0))) (set! dg (call-leaf dev_of_handle (call-leaf hnd 1)))
    (set! dd (call-leaf dev_of_handle (call-leaf hnd 2)))
    ;; The gradients of experts 0 and 2 are cleared.
    (if (or (!= (call-leaf n_clear) 4) (= (call-leaf cleared 0 dg 4096) 0) (= (call-leaf cleared 1 dd 2048) 0)
            (= (call-leaf cleared 2 (+ dg 8192) 4096) 0) (= (call-leaf cleared 3 (+ dd 4096) 2048) 0))
      (call-leaf die (bytes "cleared gradients")))
    (if (or (!= (call-leaf n_gemm) 10) (!= (call-leaf n_log) 2) (!= (call-leaf log_fn 0) (call-leaf moe_fn 19))
            (!= (call-leaf log_fn 1) (call-leaf moe_fn 21)))
      (call-leaf die (bytes "kernels of a backward pass")))
    (set! gu (call-leaf log_word 0 0)) (set! act (call-leaf log_word 0 1)) (set! dact (call-leaf log_word 1 1))
    (if (or (!= (call-leaf log_word 1 0) gu) (= gu act) (= act dact) (= gu dact))
      (call-leaf die (bytes "work tensors of a backward pass")))
    (call-leaf gemm_is 0 4 64 16) (call-leaf gemm_is 1 2 64 16)
    (if (or (!= (call-leaf gemm_get 0 (offsetof Gemm a)) x) (!= (call-leaf gemm_get 1 (offsetof Gemm a)) (+ x 256)))
      (call-leaf die (bytes "recomputed inputs")))
    (call-leaf gemm_is 2 4 32 16) (call-leaf gemm_on 2 (+ d 2048) dy dact 0)
    (call-leaf gemm_is 3 16 32 4) (call-leaf gemm_on 3 act dy (+ dd 2048) 1)
    (call-leaf gemm_is 4 2 32 16) (call-leaf gemm_on 4 (+ d 6144) (+ dy 256) (+ dact 512) 0)
    (call-leaf gemm_is 5 16 32 2) (call-leaf gemm_on 5 (+ act 512) (+ dy 256) (+ dd 6144) 1)
    (call-leaf gemm_is 6 4 16 64) (call-leaf gemm_on 6 (+ g 4096) gu dx 0)
    (call-leaf gemm_is 7 64 16 4) (call-leaf gemm_on 7 x gu (+ dg 4096) 1)
    (call-leaf gemm_is 8 2 16 64) (call-leaf gemm_on 8 (+ g 12288) (+ gu 1024) (+ dx 256) 0)
    (call-leaf gemm_is 9 64 16 2) (call-leaf gemm_on 9 (+ x 256) (+ gu 1024) (+ dg 12288) 1)
    (call-leaf drop_three live)
    ;; A product that fails in the middle releases every output and work tensor.
    (call-leaf reset_logs) (call-leaf gset (offsetof G gemm_fail) 5)
    (call-leaf backward 0 2 3 4 6) (call-leaf must_fail 0)
    (if (or (= (call-leaf code_is (bytes "ERR_CUBLAS")) 0) (!= (call-leaf live_slots) live))
      (call-leaf die (bytes "failed backward product")))
    (return 0)))
(def- clear_size ((i i64)) -> i64
  (return (call-leaf ld64 (+ (+ (call-leaf gat (offsetof G clears)) (* i (sizeof Clear))) (offsetof Clear n)))))
(def- backward_bf16 () -> i64
  (let ((live i64 0))
    (call-leaf tensor 6 8 96) (call-leaf tensor 7 8 96) (call-leaf tensor 8 8 4096) (call-leaf tensor 9 8 2048)
    (set! live (call-leaf live_slots))
    (call-leaf reset_logs)
    (call-leaf backward 1 6 7 8 6) (call-leaf must_run 0) (call-leaf three_outputs)
    (if (or (!= (call-leaf n_clear) 4) (!= (call-leaf clear_size 0) 2048) (!= (call-leaf clear_size 1) 1024))
      (call-leaf die (bytes "cleared bf16 gradients")))
    (if (or (!= (call-leaf n_gemm) 10) (!= (call-leaf gemm_get 0 (offsetof Gemm bf16)) 1) (!= (call-leaf n_log) 2)
            (!= (call-leaf log_fn 0) (call-leaf moe_fn 20)) (!= (call-leaf log_fn 1) (call-leaf moe_fn 22)))
      (call-leaf die (bytes "kernels of a bf16 backward pass")))
    (return (call-leaf drop_three live))))
;; Without rows, the gradients of all four experts are cleared at once.
(def- backward_empty () -> i64
  (let ((live i64 0))
    (call-leaf c_memset (call-leaf dev_of 1) 0 20)
    (call-leaf tensor 10 0 0) (call-leaf tensor 11 0 0)
    (set! live (call-leaf live_slots))
    (call-leaf reset_logs)
    (call-leaf backward 0 10 11 4 0) (call-leaf must_run 0) (call-leaf three_outputs)
    (if (or (!= (call-leaf n_clear) 2) (!= (call-leaf clear_size 0) 16384) (!= (call-leaf clear_size 1) 8192)
            (!= (call-leaf n_gemm) 0)
            (!= (call-leaf n_log) 0))
      (call-leaf die (bytes "backward pass without rows")))
    (return (call-leaf drop_three live))))
(def- moe_backward () -> i64
  (let ((p i64 0))
    (call-leaf real_state)
    (call-leaf tensor 1 2 5)
    (set! p (call-leaf dev_of 1))
    (call-leaf st32 (+ p 8) 4) (call-leaf st32 (+ p 12) 4) (call-leaf st32 (+ p 16) 6)
    (call-leaf tensor 2 0 96) (call-leaf tensor 3 0 96) (call-leaf tensor 4 0 4096) (call-leaf tensor 5 0 2048)
    (call-leaf backward_f32 (call-leaf live_slots))
    (call-leaf backward_bf16)
    (call-leaf backward_empty)
    (call-leaf free_state)
    (return (call-leaf free_device))))
