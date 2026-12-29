;;; Streams, events and NCCL communicators on a virtual clock, for the shared-tail probes of the teardown suite. The C
;;; runtime calls the ev_* leaves through its driver tables, and the gap and slice probes call some of them directly.
;;;
;;; A stream runs its operations in order. An operation takes a time, or is stuck until its communicator is aborted,
;;; or never ends. An event remembers the last operation of its stream. All operations are in one log in the order of
;;; their launch, so one pass over it gives every start and end.

(extern-leaf c_rpc_abort "rpc_abort" ((comm i64)) -> i64)
(extern-leaf c_count_destroy "count_destroy" ((comm i64)) -> i64)
(extern-leaf c_abort "abort" () -> i64)

;; An operation: its stream (-1 once the probe cleared the stream), its place there, and 1 plus the log index of the
;; operation it waits for, or 0. start and end are set by settle.
(struct-layout Op (stream i64) (place i64) (ms i64) (mode i64) (comm i64) (kernel i64) (at i64) (after i64)
               (start i64) (end i64))
(static-buf ops 81920 :align 8)
(static-i64 n_ops 0)
(static-buf events 2048 :align 8)       ; for each of 128 events: 1 once recorded, and the operation like after

;; Operations of each stream, when each communicator was aborted, and the variables that the drivers read and write too,
;; whose names are in ev_kit.aln.
(static-buf ev_qn 384 :align 8)
(static-buf ev_comm_ab 32 :align 8)
(static-buf ev_vars 256 :align 8)
(struct-layout Vars
  (op_ms i64) (gn i64) (early_free i64) (early_stream i64) (hang i64) (dangling i64) (op_mode i64) (op_comm i64)
  (dead_s i64)
  (n i64) (freed i64) (next_s i64) (rec_fail i64) (rec_cnt i64) (cap_p2p i64) (tagged i64) (allocs i64) (pad i64)
  (gkind (array i64 8)))

(static-buf ctrl_aborted 32 :align 8)   ; when the runtime cleared the control word of each communicator
(static-buf ctrl 64 :align 8)           ; the control words of groups 0 and 1, 32 bytes each
(static-data ctrl_at (array u64 1) ((static-addr ctrl)) :ro)

(static-buf ends 384 :align 8)          ; end of each stream while settle runs

;; Addresses of the clock and of two counters of teardown_script.aln, and of the runtime's pointers to the control words.
(static-i64 clock 0)
(static-i64 releases 0)
(static-i64 stream_destroys 0)
(static-i64 ctrl_host 0)

(def- as_u64 ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as_u32 ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- ld64 ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64 a) (return (ptr-load-u64 p z))))
(def- st64 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64 a) (ptr-put-u64! p z v) (return 0)))
(def- add32 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32 a)
    (ptr-put-u32! p z (bit-and (+ (ptr-load-u32 p z) v) 0xffffffff))
    (return 0)))
;; A C int argument. The caller may leave the upper half of the register undefined.
(def- c_int ((v i64)) -> i64 (return (sar (shl v 32) 32)))
;; Ends the program unless ok is 1.
(def- must ((ok i64)) -> i64 (if (!= ok 1) (call-leaf c_abort)) (return 0))

(def- never () -> i64 (return 2305843009213693951))
(def- now () -> i64 (return (call-leaf ld64 (static-get clock))))
(def- var ((off i64)) -> i64 (return (load-u64 ev_vars off)))
(def- set_var ((off i64) (v i64)) -> i64 (put-u64! ev_vars off v) (return v))
(def- bump ((off i64)) -> i64 (return (call-leaf set_var off (+ (call-leaf var off) 1))))
(def- depth ((s i64)) -> i64 (return (load-u64 ev_qn (shl s 3))))
(def- op ((i i64) (off i64)) -> i64 (return (load-u64 ops (+ (* i (sizeof Op)) off))))
(def- set_op ((i i64) (off i64) (v i64)) -> i64 (put-u64! ops (+ (* i (sizeof Op)) off) v) (return 0))

;; ---- For the drivers ----

;; Variable i of Vars.
(def ev_get ((i i64)) -> i64 (return (call-leaf var (shl i 3))))
(def ev_set ((i i64) (v i64)) -> i64 (return (call-leaf set_var (shl i 3) v)))
(def ev_depth ((s i64)) -> i64 (return (call-leaf depth s)))
;; Empties all streams.
(def ev_forget () -> i64
  (slice-memset! ev_qn 0 0 384)
  (return 0))
;; When communicator c was aborted, by ncclCommAbort or with kernel 1 through its control word. 0 if it wasn't.
(def ev_aborted_at ((c i64) (kernel i64)) -> i64
  (return (if (= kernel 1) (load-u64 ctrl_aborted (shl c 3)) (load-u64 ev_comm_ab (shl c 3)))))
(def ev_ctrl_word ((group i64)) -> i64 (return (load-u32 ctrl (shl group 5))))
(def ev_ctrl_addr ((group i64)) -> i64 (return (+ (table-ref ctrl_at 0) (shl group 5))))

;; Tells the model where the clock, the counters of releases and destroyed streams, and the runtime's control pointers
;; are.
(def ev_bind ((clock_at i64) (releases_at i64) (destroys_at i64) (host_at i64)) -> i64
  (static-set! clock clock_at)
  (static-set! releases releases_at)
  (static-set! stream_destroys destroys_at)
  (static-set! ctrl_host host_at)
  (return 0))

;; Empty streams, and the settings that every session starts with.
(def ev_reset () -> i64
  (static-set! n_ops 0)
  (slice-memset! events 0 0 2048)
  (slice-memset! ev_qn 0 0 384)
  (slice-memset! ev_comm_ab 0 0 32)
  (slice-memset! ctrl_aborted 0 0 32)
  (slice-memset! ctrl 0 0 64)
  (put-u32! ctrl 0 1)
  (put-u32! ctrl 32 1)
  (let ((gn i64 (call-leaf var (offsetof Vars gn))) (p2p i64 (call-leaf var (offsetof Vars cap_p2p))))
    (slice-memset! ev_vars 0 0 (offsetof Vars gkind))
    (call-leaf set_var (offsetof Vars gn) gn)
    (call-leaf set_var (offsetof Vars cap_p2p) p2p))
  (call-leaf set_var (offsetof Vars op_ms) 5)
  (call-leaf set_var (offsetof Vars op_comm) 1)
  (call-leaf set_var (offsetof Vars next_s) 13)
  (return (call-leaf set_var (offsetof Vars dead_s) -1)))

;; ---- Time ----

;; Notes when the runtime cleared a control word.
(def- tick () -> i64
  (let ((i i64 0))
    (while (< i 2)
      (if (and (!= (call-leaf ld64 (+ (static-get ctrl_host) (shl i 3))) 0) (= (atomic-load-acq-u32 ctrl (shl i 5)) 0)
               (= (load-u64 ctrl_aborted (shl (+ i 1) 3)) 0))
        (put-u64! ctrl_aborted (shl (+ i 1) 3) (call-leaf now)))
      (set! i (+ i 1)))
    (return 0)))

(def- live ((i i64)) -> i64
  (let ((s i64 (call-leaf op i (offsetof Op stream))))
    (if (< s 0) (return 0))
    (return (if (< (call-leaf op i (offsetof Op place)) (call-leaf depth s)) 1 0))))

;; End of the operation that after stands for. A probe that cleared its stream may not wait for it.
(def- end_of ((after i64)) -> i64
  (if (= after 0) (return 0))
  (call-leaf must (call-leaf live (- after 1)))
  (return (call-leaf op (- after 1) (offsetof Op end))))

;; Computes the start and end of every operation as things stand now.
(def- settle () -> i64
  (slice-memset! ends 0 0 384)
  (call-leaf tick)
  (let ((i i64 0) (s i64 0) (b i64 0) (e i64 0) (a i64 0) (mode i64 0))
    (while (< i (static-get n_ops))
      (if (= (call-leaf live i) 1)
        (progn
          (set! s (call-leaf op i (offsetof Op stream)))
          (set! b (load-u64 ends (shl s 3)))
          (set! e (call-leaf op i (offsetof Op at)))
          (if (> e b) (set! b e))
          (set! e (call-leaf end_of (call-leaf op i (offsetof Op after))))
          (if (> e b) (set! b e))
          (set! mode (call-leaf op i (offsetof Op mode)))
          (set! a (call-leaf ev_aborted_at (call-leaf op i (offsetof Op comm)) (call-leaf op i (offsetof Op kernel))))
          (set! e (cond ((or (>= b (call-leaf never)) (= mode 2)) (call-leaf never))
                        ((= mode 0) (+ b (call-leaf op i (offsetof Op ms))))
                        ((= a 0) (call-leaf never))
                        (else (+ (if (> a b) a b) 2))))
          (call-leaf set_op i (offsetof Op start) b)
          (call-leaf set_op i (offsetof Op end) e)
          (put-u64! ends (shl s 3) e)))
      (set! i (+ i 1)))
    (return 0)))

;; 1 plus the log index of the n-th operation of stream s, or 0 when n is 0.
(def- nth_op ((s i64) (n i64)) -> i64
  (call-leaf must (if (and (>= s 0) (< s 48) (>= n 0) (<= n (call-leaf depth s))) 1 0))
  (if (= n 0) (return 0))
  (let ((i i64 (- (static-get n_ops) 1)))
    (while (>= i 0)
      (if (and (= (call-leaf op i (offsetof Op stream)) s) (= (call-leaf op i (offsetof Op place)) (- n 1)))
        (return (+ i 1)))
      (set! i (- i 1)))
    (call-leaf must 0)
    (return 0)))
;; End of the first n operations of stream s, and start of its n-th one.
(def ev_end_of ((s i64) (n i64)) -> i64
  (let ((after i64 (call-leaf nth_op (call-leaf c_int s) (call-leaf c_int n))))
    (call-leaf settle)
    (return (call-leaf end_of after))))
(def ev_start_of ((s i64) (n i64)) -> i64
  (let ((after i64 (call-leaf nth_op s n)))
    (call-leaf settle)
    (return (call-leaf op (- after 1) (offsetof Op start)))))

;; ---- Launches ----

;; Adds an operation to stream s.
(def ev_enq ((s i64) (ms i64) (mode i64) (comm i64) (kernel i64)) -> i64
  (let ((i i64 0) (n i64 (static-get n_ops)) (place i64 0))
    (call-leaf must (if (and (u< s 48) (< n 1024)) 1 0))
    (set! place (call-leaf depth s))
    (call-leaf must (if (< place 32) 1 0))
    (while (< i n)                      ; a cleared stream starts again at place 0
      (if (and (= (call-leaf op i (offsetof Op stream)) s) (>= (call-leaf op i (offsetof Op place)) place))
        (call-leaf set_op i (offsetof Op stream) -1))
      (set! i (+ i 1)))
    (call-leaf set_op n (offsetof Op stream) s)
    (call-leaf set_op n (offsetof Op place) place)
    (call-leaf set_op n (offsetof Op ms) (call-leaf c_int ms))
    (call-leaf set_op n (offsetof Op mode) (call-leaf c_int mode))
    (call-leaf set_op n (offsetof Op comm) (call-leaf c_int comm))
    (call-leaf set_op n (offsetof Op kernel) (call-leaf c_int kernel))
    (call-leaf set_op n (offsetof Op at) (call-leaf now))
    (call-leaf set_op n (offsetof Op after) 0)
    (static-set! n_ops (+ n 1))
    (put-u64! ev_qn (shl s 3) (+ place 1))
    (return 0)))

;; The caller destroyed stream s and its handle now names a new stream. The old operations go on as stream 47.
(def ev_reuse_handle ((s i64)) -> i64
  (let ((i i64 0) (n i64 (call-leaf depth s)))
    (call-leaf must (if (and (< s 47) (= (call-leaf depth 47) 0)) 1 0))
    (while (< i (static-get n_ops))
      (if (= (call-leaf op i (offsetof Op stream)) s) (call-leaf set_op i (offsetof Op stream) 47))
      (set! i (+ i 1)))
    (put-u64! ev_qn 376 n)
    (put-u64! ev_qn (shl s 3) 0)
    (return 0)))

;; 1 while an operation of communicator 1 runs.
(def ev_group0_busy () -> i64
  (let ((i i64 0))
    (call-leaf settle)
    (while (< i (static-get n_ops))
      (if (and (= (call-leaf live i) 1) (= (call-leaf op i (offsetof Op comm)) 1)
               (> (call-leaf op i (offsetof Op end)) (call-leaf now)))
        (return 1))
      (set! i (+ i 1)))
    (return 0)))

;; ---- Kernels of peer-to-peer collectives ----

(def- p2p ((i i64) (comm i64)) -> i64
  (return (if (and (= (call-leaf live i) 1) (= (call-leaf op i (offsetof Op kernel)) 1)
                   (= (call-leaf op i (offsetof Op comm)) comm)) 1 0)))
;; Pairs of such kernels of a communicator on different streams that run at the same time.
(def ev_p2p_overlaps ((comm i64)) -> i64
  (let ((i i64 0) (j i64 0) (bad i64 0))
    (call-leaf settle)
    (while (< i (static-get n_ops))
      (set! j 0)
      (while (and (< j i) (= (call-leaf p2p i comm) 1))
        (if (and (= (call-leaf p2p j comm) 1) (!= (call-leaf op i (offsetof Op stream))
                                                  (call-leaf op j (offsetof Op stream)))
                 (< (call-leaf op i (offsetof Op start)) (call-leaf op j (offsetof Op end)))
                 (< (call-leaf op j (offsetof Op start)) (call-leaf op i (offsetof Op end))))
          (set! bad (+ bad 1)))
        (set! j (+ j 1)))
      (set! i (+ i 1)))
    (return bad)))
;; How many stream s has, and which place comes after the last one (0 for none).
(def ev_p2p_kernels ((s i64) (comm i64)) -> i64
  (let ((i i64 0) (n i64 0))
    (while (< i (static-get n_ops))
      (if (and (= (call-leaf op i (offsetof Op stream)) s) (= (call-leaf p2p i comm) 1)) (set! n (+ n 1)))
      (set! i (+ i 1)))
    (return n)))
(def ev_last_kernel ((s i64) (comm i64)) -> i64
  (let ((i i64 (- (static-get n_ops) 1)))
    (while (>= i 0)
      (if (and (= (call-leaf op i (offsetof Op stream)) s) (= (call-leaf p2p i comm) 1))
        (return (+ (call-leaf op i (offsetof Op place)) 1)))
      (set! i (- i 1)))
    (return 0)))
;; Whether operation n of stream s is a kernel, and its communicator.
(def ev_op_kernel ((s i64) (n i64)) -> i64 (return (call-leaf op (- (call-leaf nth_op s n) 1) (offsetof Op kernel))))
(def ev_op_comm ((s i64) (n i64)) -> i64 (return (call-leaf op (- (call-leaf nth_op s n) 1) (offsetof Op comm))))

;; ---- CUDA streams and events ----

;; 1 for a stream that the caller has destroyed, which nothing may touch.
(def- dead ((s i64)) -> i64
  (call-leaf must (if (u< s 48) 1 0))
  (if (!= s (call-leaf var (offsetof Vars dead_s))) (return 0))
  (call-leaf bump (offsetof Vars dangling))
  (return 1))
(def- ready ((end i64)) -> i64 (return (if (<= end (call-leaf now)) 0 600)))
;; Moves the clock to end. Waiting for work that never ends would hang.
(def- join ((end i64)) -> i64
  (if (>= end (call-leaf never)) (call-leaf bump (offsetof Vars hang))
    (if (> end (call-leaf now)) (call-leaf st64 (static-get clock) end)))
  (return 0))
(def- tail ((s i64)) -> i64 (return (call-leaf ev_end_of s (call-leaf depth s))))

(def ev_query ((s i64)) -> i64
  (if (= (call-leaf dead s) 1) (return 400))
  (return (call-leaf ready (call-leaf tail s))))
(def ev_sync ((s i64)) -> i64
  (if (= (call-leaf dead s) 1) (return 400))
  (return (call-leaf join (call-leaf tail s))))
(def ev_st_create ((out i64) (flags i64)) -> i64
  (let ((s i64 (call-leaf var (offsetof Vars next_s))))
    (call-leaf must (if (< s 47) 1 0))
    (call-leaf set_var (offsetof Vars next_s) (+ s 1))
    (return (call-leaf st64 out s))))
(def ev_st_free ((s i64)) -> i64
  (if (!= (call-leaf ev_query s) 0) (call-leaf bump (offsetof Vars early_stream)))
  (return (call-leaf add32 (static-get stream_destroys) 1)))

;; An event handle has the tag of a mock device pointer in its top byte. Its number is the rest.
(def- event ((e i64)) -> i64
  (let ((i i64 (- e 0xb400000000e00000)))
    (call-leaf must (if (and (u< i 128) (< i (call-leaf var (offsetof Vars n)))) 1 0))
    (return i)))
(def ev_ev_end ((e i64)) -> i64
  (let ((i i64 (call-leaf event e)))
    (if (= (load-u64 events (shl i 4)) 0) (return 0))
    (call-leaf settle)
    (return (call-leaf end_of (load-u64 events (+ (shl i 4) 8))))))
(def ev_ev_create ((out i64) (flags i64)) -> i64
  (let ((n i64 (call-leaf var (offsetof Vars n))))
    (call-leaf must (if (< n 128) 1 0))
    (call-leaf set_var (offsetof Vars n) (+ n 1))
    (return (call-leaf st64 out (+ 0xb400000000e00000 n)))))
(def ev_ev_record ((e i64) (s i64)) -> i64
  (if (= (call-leaf dead s) 1) (return 400))
  (if (= (call-leaf bump (offsetof Vars rec_cnt)) (call-leaf var (offsetof Vars rec_fail))) (return 999))
  (let ((i i64 (call-leaf event e)))
    (put-u64! events (shl i 4) 1)
    (put-u64! events (+ (shl i 4) 8) (call-leaf nth_op s (call-leaf depth s)))
    (return 0)))
(def ev_ev_query ((e i64)) -> i64 (return (call-leaf ready (call-leaf ev_ev_end e))))
(def ev_ev_sync ((e i64)) -> i64 (return (call-leaf join (call-leaf ev_ev_end e))))
(def ev_ev_free ((e i64)) -> i64
  (call-leaf event e)
  (call-leaf bump (offsetof Vars freed))
  (return 0))
(def ev_wait ((s i64) (e i64) (flags i64)) -> i64
  (if (= (call-leaf dead s) 1) (return 400))
  (call-leaf ev_enq s 0 0 0 0)
  (let ((i i64 (call-leaf event e)))
    (if (!= (load-u64 events (shl i 4)) 0)
      (call-leaf set_op (- (static-get n_ops) 1) (offsetof Op after) (load-u64 events (+ (shl i 4) 8))))
    (return 0)))

;; ---- Memory, kernels and collectives ----

;; In a session of the drivers every device address has the tag 0xb4 in its top byte. Any other one ends the program.
(def- device ((p i64)) -> i64
  (return (call-leaf must (if (or (= (call-leaf var (offsetof Vars tagged)) 0) (= (shr p 56) 0xb4)) 1 0))))
(def ev_alloc ((out i64) (n i64)) -> i64
  (return (call-leaf st64 out (+ 0xb400000040000000 (shl (call-leaf bump (offsetof Vars allocs)) 20)))))
(def ev_mem_free ((p i64)) -> i64
  (call-leaf device p)
  (call-leaf add32 (static-get releases) 1)
  (if (= (call-leaf ev_group0_busy) 1) (call-leaf bump (offsetof Vars early_free)))
  (return 0))

;; Launches what the probe described last.
(def- launch ((s i64) (comm i64) (kernel i64)) -> i64
  (return (call-leaf ev_enq s (call-leaf var (offsetof Vars op_ms)) (call-leaf var (offsetof Vars op_mode)) comm
                     kernel)))
(def ev_kernel
  ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (shared i64) (s i64) (args i64) (extra i64)) -> i64
  (return (call-leaf launch s (call-leaf var (offsetof Vars op_comm)) 1)))
(def ev_nccl_ar ((from i64) (to i64) (n i64) (dtype i64) (op i64) (comm i64) (s i64)) -> i64
  (if (!= n 0) (progn (call-leaf device from) (call-leaf device to)))
  (return (call-leaf launch s comm 0)))
(def ev_nccl_ag ((from i64) (to i64) (n i64) (dtype i64) (comm i64) (s i64)) -> i64
  (if (!= n 0) (progn (call-leaf device from) (call-leaf device to)))
  (return (call-leaf launch s comm 0)))
;; A send or a receive.
(def ev_p2p_xfer ((buf i64) (n i64) (dtype i64) (peer i64) (comm i64) (s i64)) -> i64
  (if (!= n 0) (call-leaf device buf))
  (return (call-leaf launch s comm 0)))
;; The same collectives, and a preparation, that launch and then fail.
(def ev_nccl_ar_fail ((from i64) (to i64) (n i64) (dtype i64) (op i64) (comm i64) (s i64)) -> i64
  (call-leaf ev_nccl_ar from to n dtype op comm s)
  (return 3))
(def ev_nccl_ag_fail ((from i64) (to i64) (n i64) (dtype i64) (comm i64) (s i64)) -> i64
  (call-leaf ev_nccl_ag from to n dtype comm s)
  (return 3))
(def ev_group_ok () -> i64 (return 0))
(def ev_group_fail () -> i64 (return 3))
(def ev_wait_fail ((s i64) (e i64) (flags i64)) -> i64 (return 999))
(def ev_out_of_memory ((out i64) (n i64)) -> i64 (return 2))
(def ev_copy_ok ((to i64) (from i64) (n i64) (s i64)) -> i64
  (if (!= n 0) (call-leaf ev_enq s (call-leaf var (offsetof Vars op_ms)) 0 (call-leaf var (offsetof Vars op_comm)) 0))
  (return 0))
(def ev_download_ok ((to i64) (from i64) (n i64) (s i64)) -> i64 (return 0))

(def ev_abort ((comm i64)) -> i64
  (call-leaf must (if (and (>= comm 1) (< comm 4)) 1 0))
  (if (= (load-u64 ev_comm_ab (shl comm 3)) 0) (put-u64! ev_comm_ab (shl comm 3) (call-leaf now)))
  (return (call-leaf c_rpc_abort comm)))
;; Destroying a communicator waits for all work of the device.
(def ev_destroy ((comm i64)) -> i64
  (let ((i i64 0) (last i64 0))
    (call-leaf settle)
    (while (< i (static-get n_ops))
      (if (and (= (call-leaf live i) 1) (> (call-leaf op i (offsetof Op end)) last))
        (set! last (call-leaf op i (offsetof Op end))))
      (set! i (+ i 1)))
    (call-leaf join last)
    (return (call-leaf c_count_destroy comm))))

;; ---- Captured graphs ----

;; A graph is of kind 1 when a kernel was captured, and its handle is tagged like an event.
(def ev_cap_begin ((s i64) (mode i64)) -> i64 (return (call-leaf set_var (offsetof Vars cap_p2p) 0)))
(def ev_cap_inst ((out i64) (graph i64) (flags i64)) -> i64
  (let ((id i64 (call-leaf bump (offsetof Vars gn))))
    (call-leaf must (if (< id 8) 1 0))
    (put-u64! ev_vars (+ (offsetof Vars gkind) (shl id 3)) (call-leaf var (offsetof Vars cap_p2p)))
    (return (call-leaf st64 out (+ 0xb400000000f00000 id)))))
(def ev_cap_glaunch ((exec i64) (s i64)) -> i64
  (let ((id i64 (- exec 0xb400000000f00000)) (kind i64 0))
    (call-leaf must (if (and (> id 0) (< id 8)) 1 0))
    (set! kind (load-u64 ev_vars (+ (offsetof Vars gkind) (shl id 3))))
    (return (call-leaf ev_enq s (if (= kind 1) (call-leaf var (offsetof Vars op_ms)) 1)
                       (call-leaf var (offsetof Vars op_mode))
                       (if (= kind 1) (call-leaf var (offsetof Vars op_comm)) 0) kind))))
;; Launch of a graph without kernels.
(def ev_graph_launch ((exec i64) (s i64)) -> i64
  (call-leaf must (if (!= exec 0) 1 0))
  (return (call-leaf ev_enq s (call-leaf var (offsetof Vars op_ms)) 0 0 0)))
