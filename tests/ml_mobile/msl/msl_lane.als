;; Native pthread runtime for the exact shader instantiation. No Alien GC runs on a shader lane.
;; The caller owns the group and lane records until every worker has joined.

(extern-leaf mutex_init "pthread_mutex_init" ((mu i64) (attr i64)) -> i64)
(extern-leaf mutex_destroy "pthread_mutex_destroy" ((mu i64)) -> i64)
(extern-leaf mutex_lock "pthread_mutex_lock" ((mu i64)) -> i64)
(extern-leaf mutex_unlock "pthread_mutex_unlock" ((mu i64)) -> i64)
(extern-leaf cond_init "pthread_cond_init" ((cv i64) (attr i64)) -> i64)
(extern-leaf cond_destroy "pthread_cond_destroy" ((cv i64)) -> i64)
(extern-leaf cond_wait "pthread_cond_wait" ((cv i64) (mu i64)) -> i64)
(extern-leaf cond_broadcast "pthread_cond_broadcast" ((cv i64)) -> i64)
(extern-leaf run_shader "msl_run_shader" ((call (ptr u64)) (lane (ptr u64 mut))) -> i64)
(extern-leaf host_fma "fmaf" ((a f32) (b f32) (c f32)) -> f32)
(extern-leaf shader_sqrt "emu_f32_sqrt" ((bits i64)) -> i64)
(extern-leaf ref_sqrt "ampk_math_e10_sqrt_f32" ((x f32)) -> f32)
(extern-leaf fail_lane "abort" () -> i64)
(extern-leaf msl_barrier_arrive ((state (ptr u32 mut)) (scope i64) (total i64)) -> i64)
(extern-leaf msl_barrier_status ((state (ptr u32)) (scope i64) (gen i64)) -> i64)
(extern-leaf msl_barrier_exit ((state (ptr u32 mut)) (scope i64)) -> i64)
(extern-leaf msl_ftz_transport ((cfg i64) (u i64)) -> i64)
(extern-leaf msl_ftz_fma_input ((cfg i64) (u i64)) -> f32)
(extern-leaf msl_ftz_fma_result ((cfg i64) (a i64) (b i64) (c i64) (bits i64) (events (ptr u64 mut))) -> i64)
(extern-leaf msl_tg_copy ((dst (ptr f32 mut)) (ds i64) (src (ptr f32)) (ss i64) (cfg i64)) -> i64)
(extern-leaf msl_tg_sum ((src (ptr f32)) (work (ptr f32 mut)) (cfg i64) (events (ptr u64 mut))) -> f32)

;; The first eight words are the C++ shader call ABI. POSIX storage is checked by the host compiler.
(struct-layout Group
  (kind u64) (out u64) (in u64) (aux u64) (args u64) (x u64) (y u64) (width u64)
  (driver u64) (launch i64) (diverged u64)
  (mutex (array u64 8)) (condvar (array u64 8)) (barriers (array u32 27))
  (values (array u32 256)) (sums (array u32 8)) (sum_work (array f32 256)))

;; Match the Alien launcher record. A policy is two words, events followed by config.
(struct-layout Lane (group u64) (id u64) (events u64) (cfg u64) (thread u64))

;; Address views for subobjects of the raw group and lane records.
(def- word_ptr ((address i64)) -> (values (ptr u64 mut) i64) (return (values address 0)))
(def- bits_ptr ((address i64)) -> (values (ptr u32 mut) i64) (return (values address 0)))
(def- float_ptr ((address i64)) -> (values (ptr f32 mut) i64) (return (values address 0)))

;; Get and set an aligned 64-bit group or lane field by its layout offset.
(def- read_word ((p (ptr u64)) (offset i64)) -> i64 (return (ptr-load-u64 p (shr offset 3))))
(def- set_word ((p (ptr u64 mut)) (offset i64) (word i64)) -> i64
  (ptr-put-u64! p (shr offset 3) word)
  (return 0))

;; pthread returns its error number in the low 32 bits.
;; Treat a failed pthread operation as fatal once lanes can observe the group.
(def- checked ((rc i64)) -> i64
  (if (!= (bit-and rc 0xffffffff) 0) (call-leaf fail_lane))
  (return 0))

;; Share one mutex and condition variable across launch and all barrier scopes.
(def- lock_group ((group (ptr u64))) -> i64
  (return (call-leaf checked (call-leaf mutex_lock (+ (ptr-addr group) (offsetof Group mutex))))))
(def- unlock_group ((group (ptr u64))) -> i64
  (return (call-leaf checked (call-leaf mutex_unlock (+ (ptr-addr group) (offsetof Group mutex))))))
(def- wake_group ((group (ptr u64))) -> i64
  (return (call-leaf checked (call-leaf cond_broadcast (+ (ptr-addr group) (offsetof Group condvar))))))
(def- sleep_group ((group (ptr u64))) -> i64
  (return (call-leaf checked
            (call-leaf cond_wait (+ (ptr-addr group) (offsetof Group condvar)) (+ (ptr-addr group) (offsetof Group mutex))))))

;; Size of the caller's zero-initialized group allocation.
(def emu_group_size () -> i64 (return (sizeof Group)))

;; Initialize POSIX storage before any worker sees the record.
(def emu_group_init ((group (ptr u64 mut)) (driver (ptr u64 mut)) (kind i64)
                      (out i64) (in i64) (aux i64) (args i64) (x i64) (y i64) (width i64)) -> i64
  (if (or (< width 1) (> width 256)) (return 1))
  (call-leaf set_word group (offsetof Group kind) kind)
  (call-leaf set_word group (offsetof Group out) out)
  (call-leaf set_word group (offsetof Group in) in)
  (call-leaf set_word group (offsetof Group aux) aux)
  (call-leaf set_word group (offsetof Group args) args)
  (call-leaf set_word group (offsetof Group x) x)
  (call-leaf set_word group (offsetof Group y) y)
  (call-leaf set_word group (offsetof Group width) width)
  (call-leaf set_word group (offsetof Group driver) (ptr-addr driver))
  (let ((mu i64 (+ (ptr-addr group) (offsetof Group mutex))))
    (if (!= (bit-and (call-leaf mutex_init mu 0) 0xffffffff) 0) (return 1))
    (if (!= (bit-and (call-leaf cond_init (+ (ptr-addr group) (offsetof Group condvar)) 0) 0xffffffff) 0)
      (progn (call-leaf checked (call-leaf mutex_destroy mu)) (return 1))))
  (return 0))

;; Destroy initialized synchronization objects after the last join.
(def emu_group_destroy ((group (ptr u64))) -> i64
  (call-leaf checked (call-leaf cond_destroy (+ (ptr-addr group) (offsetof Group condvar))))
  (return (call-leaf checked (call-leaf mutex_destroy (+ (ptr-addr group) (offsetof Group mutex))))))

;; Publish either the complete launch or cancellation of a partial launch.
(def emu_group_release ((group (ptr u64 mut)) (launch i64)) -> i64
  (call-leaf lock_group group)
  (call-leaf set_word group (offsetof Group launch) launch)
  (call-leaf wake_group group)
  (return (call-leaf unlock_group group)))

;; The caller observes the divergence count after joining all lanes in its ordered grid.
(def- mark_diverged ((group (ptr u64 mut))) -> i64
  (if (= (call-leaf read_word group (offsetof Group diverged)) 0)
    (progn
      (call-leaf set_word group (offsetof Group diverged) 1)
      (let-mv ((driver (ptr u64 mut)) (zero i64)) (call-leaf word_ptr (call-leaf read_word group (offsetof Group driver)))
        (ptr-put-u64! driver (+ zero 2) (+ (ptr-load-u64 driver (+ zero 2)) 1)))))
  (return 0))

;; Wait for this barrier generation to finish or a lane exit to strand arrivals.
(def- wait_locked ((group (ptr u64 mut)) (scope i64) (count i64)) -> i64
  (if (!= (call-leaf read_word group (offsetof Group diverged)) 0) (return 0))
  (let-mv ((state (ptr u32 mut)) (zero i64)) (call-leaf bits_ptr (+ (ptr-addr group) (offsetof Group barriers)))
    (let* ((gen i64 (ptr-load-u32 state (+ zero (+ (* scope 3) 1))))
           (action i64 (call-leaf msl_barrier_arrive state scope count)))
      (if (< action 0) (call-leaf mark_diverged group))
      (if (!= action 0) (return (call-leaf wake_group group)))
      (while (= (call-leaf read_word group (offsetof Group diverged)) 0)
        (let ((status i64 (call-leaf msl_barrier_status state scope gen)))
          (if (< status 0)
            (progn (call-leaf mark_diverged group) (return (call-leaf wake_group group))))
          (if (!= status gen) (return 0))
          (call-leaf sleep_group group)))))
  (return 0))

;; Synchronize the whole group or exactly one complete 32-lane SIMD group.
(def emu_barrier ((lane (ptr u64 mut)) (simd i64)) -> i64
  (let-mv ((group (ptr u64 mut)) (zero i64)) (call-leaf word_ptr (call-leaf read_word lane (offsetof Lane group)))
    (let* ((width i64 (ptr-load-u64 group (+ zero (shr (offsetof Group width) 3))))
           (scope i64 (if (= simd 0) 0 (+ (shr (call-leaf read_word lane (offsetof Lane id)) 5) 1))))
      (if (> (* scope 32) width) (call-leaf fail_lane))
      (call-leaf lock_group group)
      (call-leaf wait_locked group scope (if (= simd 0) width 32))
      (return (call-leaf unlock_group group)))))

;; Check launch under the mutex, run the shader, then announce exit in both barrier scopes.
(def emu_lane_main ((lane (ptr u64 mut))) -> i64
  (let-mv ((group (ptr u64 mut)) (zero i64)) (call-leaf word_ptr (call-leaf read_word lane (offsetof Lane group)))
    (call-leaf lock_group group)
    (while (= (call-leaf read_word group (offsetof Group launch)) zero) (call-leaf sleep_group group))
    (let ((launch i64 (call-leaf read_word group (offsetof Group launch))))
      (call-leaf unlock_group group)
      (if (< launch 0) (return 0)))
    (if (= (call-leaf read_word group (offsetof Group kind)) 11)
      (if (!= (call-leaf read_word lane (offsetof Lane id)) 7) (call-leaf emu_barrier lane 0))
      (call-leaf run_shader group lane))
    (call-leaf lock_group group)
    (let-mv ((state (ptr u32 mut)) (offset i64)) (call-leaf bits_ptr (+ (ptr-addr group) (offsetof Group barriers)))
      (let ((scope i64 (+ (shr (call-leaf read_word lane (offsetof Lane id)) 5) (+ offset 1))))
        (if (!= (call-leaf msl_barrier_exit state scope) 0) (call-leaf mark_diverged group))))
    (call-leaf wake_group group)
    (return (call-leaf unlock_group group))))


;; Share one bit-preserving exchange buffer. The second barrier protects readers from later writes.
(def emu_shuffle ((lane (ptr u64 mut)) (value i64) (mask i64) (floating i64)) -> i64
  (let* ((group i64 (call-leaf read_word lane (offsetof Lane group)))
         (id i64 (call-leaf read_word lane (offsetof Lane id)))
         (cfg i64 (if (= floating 0) 513 (call-leaf read_word lane (offsetof Lane cfg)))))
    (let-mv ((values (ptr u32 mut)) (zero i64)) (call-leaf bits_ptr (+ group (offsetof Group values)))
      (ptr-put-u32! values (+ zero id) (call-leaf msl_ftz_transport cfg value))
      (call-leaf emu_barrier lane 1)
      (let ((bits i64 (ptr-load-u32 values (+ zero (bit-xor id (bit-and mask 31))))))
        (call-leaf emu_barrier lane 1)
        (return (call-leaf msl_ftz_transport cfg bits))))))

;; Have lane zero reduce each SIMD group and publish its result to its peers.
(def emu_sum ((lane (ptr u64 mut)) (value f32)) -> f32
  (let* ((group i64 (call-leaf read_word lane (offsetof Lane group)))
         (id i64 (call-leaf read_word lane (offsetof Lane id)))
         (cfg i64 (call-leaf read_word lane (offsetof Lane cfg)))
         (sg i64 (shr id 5))
         (values_addr i64 (+ group (offsetof Group values))))
    (let-mv ((values (ptr u32 mut)) (zero i64)) (call-leaf bits_ptr values_addr)
      (ptr-put-u32! values (+ zero id) (call-leaf msl_ftz_transport cfg (f32->bits value))))
    (call-leaf emu_barrier lane 1)
    (let-mv ((sums (ptr u32 mut)) (zero i64)) (call-leaf bits_ptr (+ group (offsetof Group sums)))
      (if (= (bit-and id 31) 0)
        (let-mv ((src (ptr f32 mut)) (unused i64)) (call-leaf float_ptr (+ values_addr (* id 4)))
          (let-mv ((events (ptr u64 mut)) (unused2 i64)) (call-leaf word_ptr (+ (ptr-addr lane) (offsetof Lane events)))
            (let-mv ((work (ptr f32 mut)) (unused3 i64)) (call-leaf float_ptr (+ (+ group (offsetof Group sum_work)) (* id 4)))
              (ptr-put-u32! sums (+ zero sg) (f32->bits (call-leaf msl_tg_sum src work cfg events)))))))
      (call-leaf emu_barrier lane 1)
      (return (bits->f32 (call-leaf msl_ftz_transport cfg (ptr-load-u32 sums (+ zero sg))))))))

;; Store a tile once, through lane zero of the calling SIMD group.
(def emu_matrix_store ((lane (ptr u64)) (src (ptr f32)) (dst (ptr f32 mut)) (stride i64)) -> i64
  (if (= (bit-and (call-leaf read_word lane (offsetof Lane id)) 31) 0)
    (return (call-leaf msl_tg_copy dst stride src 8 (call-leaf read_word lane (offsetof Lane cfg)))))
  (return 0))

;; Classify the fused result through the same software policy as other instrumented operations.
(def emu_ftz_fma ((policy (ptr u64 mut)) (a f32) (b f32) (c f32)) -> f32
  (let* ((cfg i64 (ptr-load-u64 policy 1))
         (x i64 (f32->bits a))
         (y i64 (f32->bits b))
         (z i64 (f32->bits c))
         (da f32 (call-leaf msl_ftz_fma_input cfg x))
         (db f32 (call-leaf msl_ftz_fma_input cfg y))
         (dc f32 (call-leaf msl_ftz_fma_input cfg z))
         (result f32 (call-leaf host_fma da db dc)))
    (return (bits->f32 (call-leaf msl_ftz_fma_result cfg x y z (f32->bits result) policy)))))

;; Sweep the assigned binary32 range and report its first mismatch in the pthread record.
(def emu_sqrt_scan ((scan (ptr u64 mut))) -> i64
  (let ((bits i64 (ptr-load-u64 scan 0)) (end i64 (ptr-load-u64 scan 1)))
    (while (< bits end)
      (let* ((actual i64 (bit-and (call-leaf shader_sqrt bits) 0xffffffff))
             (expected i64 (f32->bits (call-leaf ref_sqrt (bits->f32 bits)))))
        (if (!= actual expected)
          (progn
            (ptr-put-u64! scan 2 1)
            (ptr-put-u64! scan 3 bits)
            (ptr-put-u64! scan 4 actual)
            (ptr-put-u64! scan 5 expected)
            (return 0))))
      (set! bits (+ bits 1))))
  (return 0))
