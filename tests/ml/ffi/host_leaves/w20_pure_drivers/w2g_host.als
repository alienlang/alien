;;; tests/ml/ffi/host_leaves/w20_pure_drivers/w2g_host.als -- First part of the driver of the C code that calls the W2G
;;; leaves: access to the runtime's records, mock states, tensors, and commands with checked results. The test generates the first
;;; part of this module from the debug information of the C object: the layouts At (fields of RtState, whose size is state_size),
;;; Nccl, P2p, Group, Pretrain and Moe, and the offsets dlpack_active in RtState and st_pinned in the safetensors state.

;; Static functions of the runtime, which its object also exports under these names. The last argument of a dispatcher is the size
;; of the message buffer, and cap is that of the payload.
(extern-leaf moe_dispatch "w2s_moe"
  ((rs i64) (verb i64) (toks i64) (n i64) (pay i64) (cap i64) (ec i64) (eb i64) (ebn i64)) -> i64)
(extern-leaf awq_dispatch "w2s_awq"
  ((rs i64) (verb i64) (toks i64) (n i64) (pay i64) (cap i64) (ec i64) (eb i64) (ebn i64)) -> i64)
(extern-leaf moe_drop "w2s_drop" ((rs i64) (h i64)) -> i64)
(extern-leaf st_state_of "w2s_st_state" ((rs i64)) -> i64)
(extern-leaf st_side_take "w2s_st_take" ((rs i64)) -> i64)
(extern-leaf mock "w2m_address" ((k i64)) -> i64)
;; Leaves of the runtime that number tensors and files.
(extern-leaf make_handle "cmn_as_make_handle" ((slot i64) (gen i64)) -> i64)
(extern-leaf handle_slot "cmn_as_handle_slot" ((h i64)) -> i64)
(extern-leaf st_table_op "w8e_st_table_op" ((table i64) (tn i64) (tok i64) (kn i64) (io i64) (ion i64)) -> i64)

;; ---- Records ----

;; Numbers of the mocks. The offset of a one-byte field is its position.
(struct-layout Mock
  (ok u8) (launch u8) (alloc u8) (htod_a u8) (r_launch u8) (r_alloc u8) (r_free u8) (r_copy u8) (r_dtod u8)
  (r_memset u8)
  (r_memset32 u8) (r_sync u8) (r_event u8) (r_sgemm u8) (r_gemm_ex u8) (r_all_gather u8) (r_group_start u8) (r_send u8)
  (r_recv u8) (r_async_error u8) (on_signal u8))
;; Pinned by static assertions in the runtime's headers.
(struct-layout Slot
  (in_use u8) (next_free i32) (gen u64) (epoch i32) (dtype i32) (numel i64) (nbytes u64) (alloc_bytes u64) (is_cuda u8)
  (kv (array u8 47))
  (host u64) (dev u64) (rest (array u8 112)))

;; ---- The runtime state of the running test ----

(def- rs () -> i64 (return (call-leaf gget (offsetof G rs))))
(def- fat ((i i64)) -> i64 (return (+ (call-leaf rs) i)))
(def- put8 ((i i64) (v i64)) -> i64 (return (call-leaf st8 (call-leaf fat i) v)))
(def- put32 ((i i64) (v i64)) -> i64 (return (call-leaf st32 (call-leaf fat i) v)))
(def- put64 ((i i64) (v i64)) -> i64 (return (call-leaf st64 (call-leaf fat i) v)))
(def- hook_at ((p i64) (k i64)) -> i64 (return (call-leaf st64 p (call-leaf mock k))))
(def- hook ((i i64) (k i64)) -> i64 (return (call-leaf hook_at (call-leaf fat i) k)))
(def- slot_at ((i i64)) -> i64 (return (+ (call-leaf fat (offsetof At slots)) (* i (sizeof Slot)))))
(def- dev_of ((i i64)) -> i64 (return (call-leaf ld64 (+ (call-leaf slot_at i) (offsetof Slot dev)))))
(def- dev_of_handle ((h i64)) -> i64 (return (call-leaf dev_of (call-leaf handle_slot h))))
(def- moe_fn ((k i64)) -> i64
  (return (call-leaf ld64 (+ (call-leaf gget (offsetof G moe))
                             (+ (offsetof Moe fn) (* k 8))))))
(def- awq_fn ((k i64)) -> i64 (return (call-leaf ld64 (+ (call-leaf fat (offsetof At awq_fn)) (* k 8)))))
(def- drop ((h i64)) -> i64 (return (call-leaf moe_drop (call-leaf rs) h)))
(def- live_slots () -> i64
  (let ((p i64 (call-leaf slot_at 0)) (i i64 0) (n i64 0))
    (while (< i 32768)
      (if (!= (call-leaf ld8 (+ p (* i (sizeof Slot)))) 0) (set! n (+ n 1)))
      (set! i (+ i 1)))
    (return n)))

;; Bytes of one element: f32 0, f64 1, i32 2, u32 3, bf16 8, u8 9.
(def- width ((dt i64)) -> i64 (return (cond ((= dt 1) 8) ((= dt 8) 2) ((= dt 9) 1) (else 4))))
;; Make slot i a device tensor of n elements at p and return its handle.
(def- tensor_at ((i i64) (dt i64) (n i64) (p i64)) -> i64
  (let ((s i64 (call-leaf slot_at i)))
    (call-leaf c_memset s 0 (sizeof Slot))
    (call-leaf st8 (+ s (offsetof Slot in_use)) 1)
    (call-leaf st64 (+ s (offsetof Slot gen)) 1)
    (call-leaf st8 (+ s (offsetof Slot is_cuda)) 1)
    (call-leaf st32 (+ s (offsetof Slot dtype)) dt)
    (call-leaf st64 (+ s (offsetof Slot numel)) n)
    (call-leaf st64 (+ s (offsetof Slot nbytes)) (* n (call-leaf width dt)))
    (call-leaf st64 (+ s (offsetof Slot alloc_bytes)) (* n (call-leaf width dt)))
    (call-leaf st64 (+ s (offsetof Slot dev)) p)
    (return (call-leaf make_handle i 1))))

;; A zeroed runtime state on a CUDA device with sm_90 and kernels first + i, and the dispatch buffers.
(def- new_state ((moe_first i64) (awq_first i64)) -> i64
  (let ((moe i64 (call-leaf zalloc (sizeof Moe))) (i i64 0) (p i64 0))
    (call-leaf gset (offsetof G rs) (call-leaf zalloc (call-leaf state_size)))
    (call-leaf gset (offsetof G moe) moe)
    (call-leaf gset (offsetof G pay) (call-leaf zalloc 256))
    (call-leaf gset (offsetof G ec) (call-leaf zalloc 64))
    (call-leaf gset (offsetof G eb) (call-leaf zalloc 256))
    (set! p (+ moe (offsetof Moe fn)))
    (while (< i 24) (call-leaf st64 (+ p (* i 8)) (+ moe_first i)) (set! i (+ i 1)))
    (set! i 0)
    (set! p (call-leaf fat (offsetof At awq_fn)))
    (while (< i 13) (call-leaf st64 (+ p (* i 8)) (+ awq_first i)) (set! i (+ i 1)))
    (call-leaf put8 (offsetof At is_cuda) 1) (call-leaf put8 (offsetof At loaded) 1)
    (call-leaf put64 (offsetof At sm_arch) 0x30395f6d73) ; "sm_90"
    (call-leaf put64 (offsetof At moe) moe)
    (call-leaf put64 (offsetof At awq_mod) 1)
    (return 0)))
(def- free_state () -> i64
  (call-leaf c_free (call-leaf gget (offsetof G moe))) (call-leaf c_free (call-leaf gget (offsetof G rs)))
  (call-leaf c_free (call-leaf gget (offsetof G pay))) (call-leaf c_free (call-leaf gget (offsetof G ec)))
  (return (call-leaf c_free (call-leaf gget (offsetof G eb)))))

;; ---- Commands. The built text is the request line, and each of its words becomes a string in a block of its own. ----

;; Split the text at spaces into an array of strings, whose length goes to G.txt_n.
(def- words () -> i64
  (let ((txt i64 (call-leaf gat (offsetof G txt))) (len i64 (call-leaf gget (offsetof G txt_n))) (i i64 0) (n i64 1)
        (start i64 0)
        (at i64 0) (p i64 0) (w i64 0))
    (while (< i len) (if (= (call-leaf ld8 (+ txt i)) 32) (set! n (+ n 1))) (set! i (+ i 1)))
    (set! p (call-leaf alloc (* n 8)))
    (set! i 0)
    (while (<= i len)
      (if (or (= i len) (= (call-leaf ld8 (+ txt i)) 32))
        (progn
          (set! w (call-leaf alloc (+ (- i start) 1)))
          (call-leaf c_memcpy w (+ txt start) (- i start))
          (call-leaf st8 (+ w (- i start)) 0)
          (call-leaf st64 (+ p (* at 8)) w)
          (set! at (+ at 1))
          (set! start (+ i 1))))
      (set! i (+ i 1)))
    (call-leaf gset (offsetof G txt_n) n)
    (return p)))
(def- free_words ((p i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n) (call-leaf c_free (call-leaf ld64 (+ p (* i 8)))) (set! i (+ i 1)))
    (return (call-leaf c_free p))))
;; Run the request "1 0 VERB arguments" through the MoE (0) or AWQ (1) dispatcher and return its result.
(def- run ((awq i64)) -> i64
  (let ((p i64 (call-leaf words)) (n i64 (call-leaf gget (offsetof G txt_n))) (rc i64 0))
    (if (= awq 1)
      (set! rc (call-leaf awq_dispatch (call-leaf rs) (call-leaf ld64 (+ p 16)) p n (call-leaf gget (offsetof G pay)) 256
                          (call-leaf gget (offsetof G ec)) (call-leaf gget (offsetof G eb)) 256))
      (set! rc (call-leaf moe_dispatch (call-leaf rs) (call-leaf ld64 (+ p 16)) p n (call-leaf gget (offsetof G pay)) 256
                          (call-leaf gget (offsetof G ec)) (call-leaf gget (offsetof G eb)) 256)))
    (set! rc (call-leaf c_int rc))
    (call-leaf free_words p n)
    (call-leaf t_reset)
    (return rc)))

;; Start a request with a verb and its arguments, then append numbers. A minus sign is part of a literal.
(def- cmd ((s (slice u8))) -> i64 (call-leaf t_reset) (call-leaf t_s (bytes "1 0 ")) (return (call-leaf t_s s)))
(def- num ((v i64)) -> i64 (call-leaf t_byte 32) (return (call-leaf t_u v)))
(def- num2 ((a i64) (b i64)) -> i64 (call-leaf num a) (return (call-leaf num b)))
(def- num4 ((a i64) (b i64) (c i64) (d i64)) -> i64 (call-leaf num2 a b) (return (call-leaf num2 c d)))
;; A handle with an element offset.
(def- num_at ((h i64) (off i64)) -> i64 (call-leaf num h) (call-leaf t_byte 43) (return (call-leaf t_u off)))

(def- code_is ((s (slice u8))) -> i64 (return (call-leaf is_text (call-leaf gget (offsetof G ec)) s)))
(def- msg_is ((s (slice u8))) -> i64 (return (call-leaf is_text (call-leaf gget (offsetof G eb)) s)))
(def- msg_has ((s (slice u8))) -> i64 (return (call-leaf has_text (call-leaf gget (offsetof G eb)) s)))
(def- clear_errors () -> i64
  (call-leaf c_memset (call-leaf gget (offsetof G ec)) 0 64)
  (return (call-leaf c_memset (call-leaf gget (offsetof G eb)) 0 256)))
;; Like die, with the error that the command left.
(def- fail_cmd ((rc i64)) -> i64
  (call-leaf t_reset)
  (call-leaf t_s (bytes "W2G_FAIL rc=")) (call-leaf t_i rc)
  (call-leaf t_s (bytes " ec=")) (call-leaf t_z (call-leaf gget (offsetof G ec)))
  (call-leaf t_s (bytes " eb=")) (call-leaf t_z (call-leaf gget (offsetof G eb))) (call-leaf t_byte 10)
  (call-leaf t_out 2)
  (return (call-leaf c_exit 1)))
;; Run a request that must succeed.
(def- must_run ((awq i64)) -> i64
  (let ((rc i64 (call-leaf run awq))) (if (!= rc 1) (call-leaf fail_cmd rc)) (return rc)))

;; The numbers of the payload go to G.h from entry at on. Returns how many there are.
(def- payload ((at i64)) -> i64
  (let ((p i64 (call-leaf gget (offsetof G pay))) (n i64 0) (c i64 0))
    (set! c (call-leaf ld8 p))
    (while (and (>= c 48) (<= c 57))
      (call-leaf vec_put (offsetof G h) (+ at n) (call-leaf parse_u p))
      (set! n (+ n 1))
      (while (and (>= c 48) (<= c 57)) (set! p (+ p 1)) (set! c (call-leaf ld8 p)))
      (if (= c 32) (progn (set! p (+ p 1)) (set! c (call-leaf ld8 p)))))
    (return n)))
(def- hnd ((i i64)) -> i64 (return (call-leaf vec_get (offsetof G h) i)))
;; Drop the tensors whose handles are entries from to to - 1 of G.h.
(def- drop_all ((from i64) (to i64)) -> i64
  (while (< from to) (call-leaf drop (call-leaf hnd from)) (set! from (+ from 1)))
  (return 0))
;; Handles of tensors that a test made, by slot number.
(def- slot_handle ((i i64)) -> i64 (return (call-leaf make_handle i 1)))

;; ---- Safetensors files of mocks. Tensors follow one another in one file, whose data starts at byte 64. ----

(struct-layout Tensor
  (name u64) (name_len u32) (shard u32) (dtype u8) (rank u8) (shape (array u64 8)) (numel u64) (begin u64) (end u64))
(struct-layout Shard (fd i32) (map u64) (map_len u64) (header_len u64) (data_off u64) (data_len u64))
(struct-layout File
  (in_use u8) (gen u32) (shards u64) (nshards u32) (header_len u64) (data_len u64) (tensors u64) (n u32) (by_name u64)
  (names u64)
  (names_len u64))
(def- ten ((i i64)) -> i64 (return (+ (call-leaf gget (offsetof G st_tensors)) (* i (sizeof Tensor)))))
(def- ten_get ((i i64) (off i64)) -> i64 (return (call-leaf ld64 (+ (call-leaf ten i) off))))
(def- ten_put ((i i64) (off i64) (v i64)) -> i64 (return (call-leaf st64 (+ (call-leaf ten i) off) v)))
;; Address of the first byte of tensor i in the file's memory.
(def- ten_data ((i i64)) -> i64
  (return (+ (call-leaf gget (offsetof G st_mem)) (+ 64 (call-leaf ten_get i (offsetof Tensor begin))))))
;; Start a file with room for n tensors in 64 KiB.
(def- st_begin ((n i64)) -> i64
  (let ((i i64 0) (by i64 (call-leaf alloc (* n 4))))
    (call-leaf gset (offsetof G st_off) 0) (call-leaf gset (offsetof G st_npos) 0)
    (call-leaf gset (offsetof G st_tensors) (call-leaf zalloc (* n (sizeof Tensor))))
    (call-leaf gset (offsetof G st_names) (call-leaf zalloc 1024))
    (call-leaf gset (offsetof G st_mem) (call-leaf zalloc 65536))
    (while (< i n) (call-leaf st32 (+ by (* i 4)) i) (set! i (+ i 1)))
    (return (call-leaf gset (offsetof G st_by) by))))
;; Describe tensor i, whose name is the built text: rank 1 for d1 = 0, else 2. Data types here are 9 for 32-bit integers and 11
;; for floats.
(def- st_tensor ((i i64) (dt i64) (d0 i64) (d1 i64)) -> i64
  (let ((len i64 (call-leaf gget (offsetof G txt_n))) (name i64 0) (p i64 0) (numel i64 (if (= d1 0) d0 (* d0 d1)))
        (at i64 0))
    (set! name (call-leaf t_dup))
    (set! p (+ (call-leaf gget (offsetof G st_names)) (call-leaf gget (offsetof G st_npos))))
    (call-leaf c_memcpy p name (+ len 1))
    (call-leaf c_free name)
    (call-leaf gadd (offsetof G st_npos) (+ len 1))
    (call-leaf ten_put i (offsetof Tensor name) p)
    (call-leaf st32 (+ (call-leaf ten i) (offsetof Tensor name_len)) len)
    (call-leaf st8 (+ (call-leaf ten i) (offsetof Tensor dtype)) dt)
    (call-leaf st8 (+ (call-leaf ten i) (offsetof Tensor rank)) (if (= d1 0) 1 2))
    (call-leaf ten_put i (offsetof Tensor shape) d0)
    (call-leaf ten_put i (+ (offsetof Tensor shape) 8) d1)
    (call-leaf ten_put i (offsetof Tensor numel) numel)
    (set! at (call-leaf gget (offsetof G st_off)))
    (call-leaf ten_put i (offsetof Tensor begin) at)
    (call-leaf ten_put i (offsetof Tensor end) (+ at (* numel 4)))
    (return (call-leaf gset (offsetof G st_off) (+ at (* numel 4))))))
;; Fill the first n 32-bit words of tensor i.
(def- st_fill ((i i64) (n i64) (v i64)) -> i64
  (let ((p i64 (call-leaf ten_data i)) (j i64 0))
    (while (< j n) (call-leaf st32 (+ p (* j 4)) v) (set! j (+ j 1)))
    (return 0)))
(def- shard_at ((k i64)) -> i64 (return (+ (call-leaf gget (offsetof G st_shards)) (* k (sizeof Shard)))))
(def- set_shard ((k i64) (fd i64)) -> i64
  (let ((p i64 (call-leaf shard_at k)))
    (call-leaf st32 (+ p (offsetof Shard fd)) fd)
    (call-leaf st64 (+ p (offsetof Shard map)) (call-leaf gget (offsetof G st_mem)))
    (call-leaf st64 (+ p (offsetof Shard map_len)) 65536)
    (call-leaf st64 (+ p (offsetof Shard data_off)) 64)
    (return (call-leaf st64 (+ p (offsetof Shard data_len)) 65472))))
;; Open the file as number 1 with n tensors in nsh shards, whose records the caller has set, and return its handle.
(def- st_open ((n i64) (nsh i64)) -> i64
  (let ((st i64 (call-leaf st_state_of (call-leaf rs))) (f i64 0) (io i64 (call-leaf zalloc 56))
        (tok i64 (call-leaf cstr (bytes ""))) (h i64 0))
    (if (= st 0) (call-leaf die (bytes "no safetensors state")))
    (call-leaf gset (offsetof G st_state) st)
    (call-leaf st8 (+ st (call-leaf st_pinned)) 1)
    (set! f (+ st (sizeof File)))
    (call-leaf st8 (+ f (offsetof File in_use)) 1) (call-leaf st32 (+ f (offsetof File gen)) 1)
    (call-leaf st64 (+ f (offsetof File shards)) (call-leaf gget (offsetof G st_shards)))
    (call-leaf st32 (+ f (offsetof File nshards)) nsh)
    (call-leaf st64 (+ f (offsetof File tensors)) (call-leaf gget (offsetof G st_tensors)))
    (call-leaf st32 (+ f (offsetof File n)) n)
    (call-leaf st64 (+ f (offsetof File by_name)) (call-leaf gget (offsetof G st_by)))
    (call-leaf st64 (+ f (offsetof File names)) (call-leaf gget (offsetof G st_names)))
    (call-leaf st64 (+ f (offsetof File names_len)) (call-leaf gget (offsetof G st_npos)))
    ;; Operation 3 makes the handle of file 1, generation 1, in a table of 16 files.
    (call-leaf st64 io 3) (call-leaf st64 (+ io 8) 16) (call-leaf st64 (+ io 16) (sizeof File))
    (call-leaf st64 (+ io 32) 4)
    (call-leaf st64 (+ io 40) 1) (call-leaf st64 (+ io 48) 1)
    (set! h (call-leaf st_table_op st 1280 tok 0 io 56))
    (call-leaf c_free io) (call-leaf c_free tok)
    (return h)))
;; Close the file and free everything that describes it.
(def- st_close () -> i64
  (call-leaf c_memset (+ (call-leaf gget (offsetof G st_state)) (sizeof File)) 0 (sizeof File))
  (call-leaf c_free (call-leaf st_side_take (call-leaf rs)))
  (call-leaf c_free (call-leaf gget (offsetof G st_tensors))) (call-leaf c_free (call-leaf gget (offsetof G st_names)))
  (call-leaf c_free (call-leaf gget (offsetof G st_mem))) (call-leaf c_free (call-leaf gget (offsetof G st_by)))
  (return (call-leaf c_free (call-leaf gget (offsetof G st_shards)))))
