;;; Poller thread and copy watch of the lock-free AsTpInfo check (tests/ml/llm/w33_pure_drivers/tp_race.aln).
;;;
;;; The poller reads the engine's AsTpInfo in a loop while another thread steps the engine. Every plain memcpy of the
;;; process resolves to the one below. A memcpy that reads the published record is a snapshot without atomics, which
;;; Helgrind cannot see once every writer is a lock-prefixed release store, so the watch counts those copies.

(extern-leaf t_create "pthread_create" ((thread i64) (attr i64) (body i64) (arg i64)) -> i64)
(extern-leaf t_join "pthread_join" ((thread i64) (result i64)) -> i64)
(extern-leaf c_malloc "malloc" ((n i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_memset "memset" ((p i64) (v i64) (n i64)) -> i64)
(extern-leaf c_memmove "memmove" ((dst i64) (src i64) (n i64)) -> i64)
(extern-leaf get_info "as_engine_get_tp_info" ((eng i64) (out i64)) -> i64)
(extern-leaf get_field "as_ffi_get_tp_info" ((eng i64) (field i64)) -> i64)

;; ext/ml/serve/alien_serve_cuda.h. The suite compares these offsets with the header's debug info.
(struct-layout AsTpInfo
  (struct_size u32) (abi_version u32) (tp_size i32) (requested_transport i32) (active_small_transport i32)
  (tp_graph_mode i32) (mb_overlap_enabled i32) (ar_cutoff_bytes i32) (p2p_all_pairs i32) (poisoned i32)
  (last_step_transport i32) (last_step_schedule i32) (total_gpu_mem_bytes i64))

(static-i64 stop 0 :atomic)
(static-i64 seen 0 :atomic)
(static-i64 polls 0 :atomic)
(static-i64 bad 0 :atomic)
(static-i64 watched 0 :atomic)
(static-i64 copies 0 :atomic)
(static-buf thread 8 :align 8)
(const-ptr-table thread-cell ((static-addr thread)))

;; Typed view of a 32-bit field address, then a store and a sign-extended load.
(def- word ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- put32 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf word a) (ptr-put-u32! p z v) (return 0)))
(def- get32 ((a i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf word a) (return (sar (shl (ptr-load-u32 p z) 32) 32))))

;; Queries the engine into a zeroed record. Returns the C status.
(def- query ((eng i64) (ti i64)) -> i64
  (call-leaf c_memset ti 0 (sizeof AsTpInfo))
  (call-leaf put32 (+ ti (offsetof AsTpInfo struct_size)) (sizeof AsTpInfo))
  (return (bit-and (call-leaf get_info eng ti) 0xffffffff)))

;; Polls until the owner says stop. The record has its own allocation, so Memcheck sees a write past its end.
(def- poll_body ((eng i64)) -> i64
  (let ((ti i64 (call-leaf c_malloc (sizeof AsTpInfo))) (n i64 0) (wrong i64 0))
    (while (= (static-atomic-load stop) 0)
      (if (!= (call-leaf query eng ti) 0) (set! wrong (+ wrong 1)))
      (if (!= (call-leaf get32 (+ ti (offsetof AsTpInfo tp_size))) 1) (set! wrong (+ wrong 1)))
      (if (!= (call-leaf get32 (+ ti (offsetof AsTpInfo struct_size))) (sizeof AsTpInfo)) (set! wrong (+ wrong 1)))
      (if (!= (call-leaf get32 (+ ti (offsetof AsTpInfo poisoned))) 0) (static-atomic-store! seen 1))
      (if (< (call-leaf get_field eng 7) 0) (set! wrong (+ wrong 1)))
      (if (< (call-leaf get_field eng 8) 0) (set! wrong (+ wrong 1)))
      (if (< (call-leaf get_field eng 10) 0) (set! wrong (+ wrong 1)))
      (set! n (+ n 1)))
    (call-leaf c_free ti)
    (static-atomic-store! polls n)
    (static-atomic-store! bad wrong)
    (return 0)))
(const-ptr-table bodies ((leaf-addr poll_body)))

;; Starts the poller on a live engine. Returns the pthread_create status.
(def tp_poll_start ((eng i64)) -> i64
  (return (bit-and (call-leaf t_create (table-ref thread-cell 0) 0 (table-ref bodies 0) eng) 0xffffffff)))

;; Stops the poller and waits for it. Returns the pthread_join status.
(def tp_poll_stop () -> i64
  (static-atomic-store! stop 1)
  (return (bit-and (call-leaf t_join (load-u64 thread 0) 0) 0xffffffff)))

;; Results of the poller: whether it saw poisoned != 0, its number of rounds and its failed assertions.
(def tp_poll_seen () -> i64 (return (static-atomic-load seen)))
(def tp_poll_rounds () -> i64 (return (static-atomic-load polls)))
(def tp_poll_bad () -> i64 (return (static-atomic-load bad)))

;; Reads poisoned through the struct query, or -1 if the query fails.
(def tp_poisoned ((eng i64)) -> i64
  (let ((ti i64 (call-leaf c_malloc (sizeof AsTpInfo))) (v i64 -1))
    (if (= (call-leaf query eng ti) 0) (set! v (call-leaf get32 (+ ti (offsetof AsTpInfo poisoned)))))
    (call-leaf c_free ti)
    (return v)))

;; Watches the published record at an address, or nothing for 0.
(def tp_watch ((a i64)) -> i64 (static-atomic-store! watched a) (return 0))
;; Copies that read the watched record.
(def tp_copies () -> i64 (return (static-atomic-load copies)))

;; The process-wide memcpy.
(def memcpy ((dst i64) (src i64) (n i64)) -> i64
  (let ((lo i64 (static-atomic-load watched)))
    (if (and (!= lo 0) (u< src (+ lo (sizeof AsTpInfo))) (u> (+ src n) lo))
      (static-atomic-xadd! copies 1))
    (return (call-leaf c_memmove dst src n))))
