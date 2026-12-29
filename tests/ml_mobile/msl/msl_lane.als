;; Native pthread runtime for the lowered shader. No Alien GC runs on a shader lane.
;; The caller owns the group and lane records until every worker has joined.
;; msl_instrument.aln lowers each Metal intrinsic to one of the leaves below and passes the lane record first.

(extern-leaf mutex_init "pthread_mutex_init" ((mu i64) (attr i64)) -> i64)
(extern-leaf mutex_destroy "pthread_mutex_destroy" ((mu i64)) -> i64)
(extern-leaf mutex_lock "pthread_mutex_lock" ((mu i64)) -> i64)
(extern-leaf mutex_unlock "pthread_mutex_unlock" ((mu i64)) -> i64)
(extern-leaf cond_init "pthread_cond_init" ((cv i64) (attr i64)) -> i64)
(extern-leaf cond_destroy "pthread_cond_destroy" ((cv i64)) -> i64)
(extern-leaf cond_wait "pthread_cond_wait" ((cv i64) (mu i64)) -> i64)
(extern-leaf cond_broadcast "pthread_cond_broadcast" ((cv i64)) -> i64)
(extern-leaf zeroed "calloc" ((count i64) (size i64)) -> i64)
(extern-leaf release "free" ((address i64)) -> i64)
(extern-leaf host_fma "fmaf" ((a f32) (b f32) (c f32)) -> f32)
(extern-leaf shader_div "msl_ampk_f32_div" ((lane (ptr u64 mut)) (a f32) (b f32)) -> f32)
(extern-leaf shader_sqrt "msl_ampk_f32_sqrt" ((lane (ptr u64 mut)) (x f32)) -> f32)
(extern-leaf shader_fmax "msl_fmx" ((lane (ptr u64 mut)) (a f32) (b f32)) -> f32)
(extern-leaf k_embed "msl_ampk_k_embed" ((lane (ptr u64 mut))) -> i64)
(extern-leaf k_quant_a8 "msl_ampk_k_quant_a8" ((lane (ptr u64 mut))) -> i64)
(extern-leaf k_norm "msl_ampk_k_norm" ((lane (ptr u64 mut))) -> i64)
(extern-leaf k_head_rmsnorm "msl_ampk_k_head_rmsnorm" ((lane (ptr u64 mut))) -> i64)
(extern-leaf k_elem "msl_ampk_k_elem" ((lane (ptr u64 mut))) -> i64)
(extern-leaf k_rope "msl_ampk_k_rope" ((lane (ptr u64 mut))) -> i64)
(extern-leaf k_kv_write "msl_ampk_k_kv_write" ((lane (ptr u64 mut))) -> i64)
(extern-leaf k_attn "msl_ampk_k_attn" ((lane (ptr u64 mut))) -> i64)
(extern-leaf k_argmax "msl_ampk_k_argmax" ((lane (ptr u64 mut))) -> i64)
(extern-leaf k_matmul_decode "msl_ampk_k_matmul_decode" ((lane (ptr u64 mut))) -> i64)
(extern-leaf k_matmul_prefill "msl_ampk_k_matmul_prefill" ((lane (ptr u64 mut))) -> i64)
(extern-leaf k_probe_math "msl_ampk_k_probe_math" ((lane (ptr u64 mut))) -> i64)
(extern-leaf ref_sqrt "ampk_math_e10_sqrt_f32" ((x f32)) -> f32)
(extern-leaf fail_lane "abort" () -> i64)
(extern-leaf msl_barrier_arrive ((state (ptr u32 mut)) (scope i64) (total i64)) -> i64)
(extern-leaf msl_barrier_status ((state (ptr u32)) (scope i64) (gen i64)) -> i64)
(extern-leaf msl_barrier_exit ((state (ptr u32 mut)) (scope i64)) -> i64)
(extern-leaf msl_ftz_transport ((cfg i64) (u i64)) -> i64)
(extern-leaf msl_ftz_fma_input ((cfg i64) (u i64)) -> f32)
(extern-leaf msl_ftz_fma_result ((cfg i64) (a i64) (b i64) (c i64) (bits i64) (events (ptr u64 mut))) -> i64)
(extern-leaf msl_tg_fill ((dst (ptr f32 mut)) (value f32) (cfg i64)) -> i64)
(extern-leaf msl_tg_mma ((dst (ptr f32 mut)) (a (ptr f32)) (b (ptr f32)) (c (ptr f32))
                         (work (ptr f32 mut)) (cfg i64) (events (ptr u64 mut))) -> i64)
(extern-leaf msl_tg_copy ((dst (ptr f32 mut)) (ds i64) (src (ptr f32)) (ss i64) (cfg i64)) -> i64)
(extern-leaf msl_tg_sum ((src (ptr f32)) (work (ptr f32 mut)) (cfg i64) (events (ptr u64 mut))) -> f32)

;; A dispatched group. mlm_abi_pins.aln checks that the 64-byte slots hold the host's mutex and condition variable.
;; condvar serves scope 0 and the launch gate, simd_condvars the scopes 1 to 8, so a finished barrier wakes only its lanes.
(struct-layout Group
  (kind u64) (out u64) (in u64) (aux u64) (args u64) (x u64) (y u64) (width u64)
  (driver u64) (launch i64) (diverged u64)
  (mutex (array u64 8)) (condvar (array u64 8)) (barriers (array u32 27))
  (values (array u32 256)) (sums (array u32 8)) (sum_work (array f32 256))
  (simd_condvars (array u64 64)))

;; A lane record starts with its policy, events followed by config, so the caller's policy record can stand in for a
;; lane in the scalar functions. scratch stages one matrix product.
(struct-layout Lane (events u64) (cfg u64) (group u64) (id u64) (thread u64) (scratch (array f32 64)))

;; The caller's policy record: events, config and divergent groups.
(static-i64 policy-address 0)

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

;; Share one mutex across launch and all barrier scopes. The launch gate uses the condition variable of scope 0.
(def- lock_group ((group (ptr u64))) -> i64
  (return (call-leaf checked (call-leaf mutex_lock (+ (ptr-addr group) (offsetof Group mutex))))))
(def- unlock_group ((group (ptr u64))) -> i64
  (return (call-leaf checked (call-leaf mutex_unlock (+ (ptr-addr group) (offsetof Group mutex))))))
(def- scope_condvar ((group (ptr u64)) (scope i64)) -> i64
  (return (+ (ptr-addr group)
             (if (= scope 0) (offsetof Group condvar) (+ (offsetof Group simd_condvars) (* (- scope 1) 64))))))
(def- wake_scope ((group (ptr u64)) (scope i64)) -> i64
  (return (call-leaf checked (call-leaf cond_broadcast (call-leaf scope_condvar group scope)))))
(def- sleep_scope ((group (ptr u64)) (scope i64)) -> i64
  (return (call-leaf checked (call-leaf cond_wait (call-leaf scope_condvar group scope) (+ (ptr-addr group) (offsetof Group mutex))))))

;; Wake the lanes of every scope, because the group diverged.
(def- wake_group ((group (ptr u64))) -> i64
  (let ((scope i64 0))
    (while (< scope 9)
      (call-leaf wake_scope group scope)
      (set! scope (+ scope 1))))
  (return 0))

;; Return the policy record, starting in the strict mode. The first call must precede any worker.
(def emu_software_policy () -> i64
  (if (= (static-get policy-address) 0)
    (let ((address i64 (call-leaf zeroed 3 8)))
      (if (= address 0) (call-leaf fail_lane))
      (let-mv ((policy (ptr u64 mut)) (zero i64)) (call-leaf word_ptr address)
        (ptr-put-u64! policy (+ zero 1) 513))
      (static-set! policy-address address)))
  (return (static-get policy-address)))

;; Free the policy record once no worker is left.
(def emu_policy_free () -> i64
  (call-leaf release (static-get policy-address))
  (static-set! policy-address 0)
  (return 0))

;; Size of one caller-owned lane record.
(def emu_lane_size () -> i64 (return (sizeof Lane)))

;; Address of a lane record's pthread handle.
(def emu_lane_thread ((lane (ptr u64))) -> i64 (return (+ (ptr-addr lane) (offsetof Lane thread))))

;; Bind a lane record to its group and return the address of its pthread handle.
(def emu_lane_init ((lane (ptr u64 mut)) (group i64) (id i64) (cfg i64)) -> i64
  (call-leaf set_word lane (offsetof Lane events) 0)
  (call-leaf set_word lane (offsetof Lane cfg) cfg)
  (call-leaf set_word lane (offsetof Lane group) group)
  (call-leaf set_word lane (offsetof Lane id) id)
  (return (call-leaf emu_lane_thread lane)))

;; Size of the caller's zero-initialized group allocation.
(def emu_group_size () -> i64 (return (sizeof Group)))

;; Destroy the condition variables of the scopes below count.
(def- destroy_condvars ((group (ptr u64)) (count i64)) -> i64
  (let ((scope i64 0))
    (while (< scope count)
      (call-leaf checked (call-leaf cond_destroy (call-leaf scope_condvar group scope)))
      (set! scope (+ scope 1))))
  (return 0))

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
    (let ((scope i64 0))
      (while (< scope 9)
        (if (!= (bit-and (call-leaf cond_init (call-leaf scope_condvar group scope) 0) 0xffffffff) 0)
          (progn
            (call-leaf destroy_condvars group scope)
            (call-leaf checked (call-leaf mutex_destroy mu))
            (return 1)))
        (set! scope (+ scope 1)))))
  (return 0))

;; Destroy initialized synchronization objects after the last join.
(def emu_group_destroy ((group (ptr u64))) -> i64
  (call-leaf destroy_condvars group 9)
  (return (call-leaf checked (call-leaf mutex_destroy (+ (ptr-addr group) (offsetof Group mutex))))))

;; Publish either the complete launch or cancellation of a partial launch.
(def emu_group_release ((group (ptr u64 mut)) (launch i64)) -> i64
  (call-leaf lock_group group)
  (call-leaf set_word group (offsetof Group launch) launch)
  (call-leaf wake_scope group 0)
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
      (if (< action 0) (progn (call-leaf mark_diverged group) (return (call-leaf wake_group group))))
      (if (> action 0) (return (call-leaf wake_scope group scope)))
      (while (= (call-leaf read_word group (offsetof Group diverged)) 0)
        (let ((status i64 (call-leaf msl_barrier_status state scope gen)))
          (if (< status 0)
            (progn (call-leaf mark_diverged group) (return (call-leaf wake_group group))))
          (if (!= status gen) (return 0))
          (call-leaf sleep_scope group scope)))))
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

;; Address of the buffer bound to a kernel's [[buffer(n)]] parameter: slab, input, auxiliary and arguments.
(def emu_buffer ((lane (ptr u64)) (index i64)) -> i64
  (let-mv ((group (ptr u64 mut)) (zero i64)) (call-leaf word_ptr (call-leaf read_word lane (offsetof Lane group)))
    (return (ptr-load-u64 group (+ zero (+ (shr (offsetof Group out) 3) index))))))

;; Pack a uint2 with x in the low word.
(def emu_pair ((x i64) (y i64)) -> i64
  (return (bit-or (bit-and x 0xffffffff) (shl y 32))))

;; Value of a kernel's position attribute, in the order of msl_instrument.aln: group position, lane index, group
;; width, SIMD group index and SIMD lane index. A scalar parameter keeps the low word of a pair.
(def emu_position ((lane (ptr u64)) (index i64)) -> i64
  (let-mv ((group (ptr u64 mut)) (zero i64)) (call-leaf word_ptr (call-leaf read_word lane (offsetof Lane group)))
    (let ((id i64 (call-leaf read_word lane (+ zero (offsetof Lane id)))))
      (return
        (cond
          ((= index 0) (call-leaf emu_pair (call-leaf read_word group (offsetof Group x))
                                  (call-leaf read_word group (offsetof Group y))))
          ((= index 1) id)
          ((= index 2) (call-leaf emu_pair (call-leaf read_word group (offsetof Group width)) 1))
          ((= index 3) (shr id 5))
          (t (bit-and id 31)))))))

;; Run the kernel of a launcher kind (k-disp-* in rt_msl_common.aln). Kinds 11 and 13 never enter the shader.
(def- run_shader ((kind i64) (lane (ptr u64 mut))) -> i64
  (return
    (cond
      ((= kind 0) (call-leaf k_embed lane))
      ((= kind 1) (call-leaf k_quant_a8 lane))
      ((= kind 2) (call-leaf k_norm lane))
      ((= kind 3) (call-leaf k_head_rmsnorm lane))
      ((= kind 4) (call-leaf k_elem lane))
      ((= kind 5) (call-leaf k_rope lane))
      ((= kind 6) (call-leaf k_kv_write lane))
      ((= kind 7) (call-leaf k_attn lane))
      ((= kind 8) (call-leaf k_argmax lane))
      ((= kind 9) (call-leaf k_matmul_decode lane))
      ((= kind 10) (call-leaf k_matmul_prefill lane))
      ((= kind 12) (call-leaf k_probe_math lane))
      (t (call-leaf fail_lane)))))

;; Lane 39 of a group of 64 leaves only when the other 31 lanes of its SIMD group wait at their barrier. So its exit alone has
;; to report the divergence and wake them.
(def- simd_canary ((lane (ptr u64 mut))) -> i64
  (if (!= (call-leaf read_word lane (offsetof Lane id)) 39) (return (call-leaf emu_barrier lane 1)))
  (let-mv ((group (ptr u64 mut)) (zero i64)) (call-leaf word_ptr (call-leaf read_word lane (offsetof Lane group)))
    (let-mv ((state (ptr u32 mut)) (offset i64)) (call-leaf bits_ptr (+ (ptr-addr group) (offsetof Group barriers)))
      (let ((waiting i64 zero))
        (while (< waiting 31)
          (call-leaf lock_group group)
          (set! waiting (ptr-load-u32 state (+ offset 6)))
          (call-leaf unlock_group group)))))
  (return 0))

;; Check launch under the mutex, run the shader, then announce exit in both barrier scopes.
(def emu_lane_main ((lane (ptr u64 mut))) -> i64
  (let-mv ((group (ptr u64 mut)) (zero i64))
    (call-leaf word_ptr (call-leaf read_word lane (offsetof Lane group)))
    (call-leaf lock_group group)
    (while (= (call-leaf read_word group (offsetof Group launch)) zero) (call-leaf sleep_scope group 0))
    (let ((launch i64 (call-leaf read_word group (offsetof Group launch))))
      (call-leaf unlock_group group)
      (if (< launch 0) (return 0)))
    (cond
      ((= (call-leaf read_word group (offsetof Group kind)) 11)
       (if (!= (call-leaf read_word lane (offsetof Lane id)) 7) (call-leaf emu_barrier lane 0)))
      ((= (call-leaf read_word group (offsetof Group kind)) 13)
       (call-leaf simd_canary lane))
      (t
       (call-leaf run_shader (call-leaf read_word group (offsetof Group kind)) lane)))
    (call-leaf lock_group group)
    (let-mv ((state (ptr u32 mut)) (offset i64)) (call-leaf bits_ptr (+ (ptr-addr group) (offsetof Group barriers)))
      (let ((scope i64 (+ (shr (call-leaf read_word lane (offsetof Lane id)) 5) (+ offset 1))))
        ;; An exit that strands no lane needs no wake: nobody waits, and a later arrival sees the exit itself.
        (if (!= (call-leaf msl_barrier_exit state scope) 0)
          (progn (call-leaf mark_diverged group) (call-leaf wake_group group)))))
    (return (call-leaf unlock_group group))))

;; Share one bit-preserving exchange buffer. The second barrier protects readers from later writes.
(def- shuffle ((lane (ptr u64 mut)) (value i64) (mask i64) (floating i64)) -> i64
  (let* ((group i64 (call-leaf read_word lane (offsetof Lane group)))
         (id i64 (call-leaf read_word lane (offsetof Lane id)))
         (cfg i64 (if (= floating 0) 513 (call-leaf read_word lane (offsetof Lane cfg)))))
    (let-mv ((values (ptr u32 mut)) (zero i64)) (call-leaf bits_ptr (+ group (offsetof Group values)))
      (ptr-put-u32! values (+ zero id) (call-leaf msl_ftz_transport cfg value))
      (call-leaf emu_barrier lane 1)
      (let ((bits i64 (ptr-load-u32 values (+ zero (bit-xor id (bit-and mask 31))))))
        (call-leaf emu_barrier lane 1)
        (return (call-leaf msl_ftz_transport cfg bits))))))

;; Exchange integers without the software policy, or binary32 values under it.
(def emu_shuffle_int ((lane (ptr u64 mut)) (value i64) (mask i64)) -> i64
  (return (call-leaf shuffle lane (bit-and value 0xffffffff) mask 0)))
(def emu_shuffle_float ((lane (ptr u64 mut)) (value f32) (mask i64)) -> f32
  (return (bits->f32 (call-leaf shuffle lane (f32->bits value) mask 1))))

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
          (let-mv ((work (ptr f32 mut)) (unused2 i64)) (call-leaf float_ptr (+ (+ group (offsetof Group sum_work)) (* id 4)))
            (ptr-put-u32! sums (+ zero sg) (f32->bits (call-leaf msl_tg_sum src work cfg lane))))))
      (call-leaf emu_barrier lane 1)
      (return (bits->f32 (call-leaf msl_ftz_transport cfg (ptr-load-u32 sums (+ zero sg))))))))

;; Fill or load one 8x8 tile, held as 64 dense values.
(def emu_matrix_fill ((lane (ptr u64)) (dst (ptr f32 mut)) (value f32)) -> i64
  (return (call-leaf msl_tg_fill dst value (call-leaf read_word lane (offsetof Lane cfg)))))
(def emu_matrix_load ((lane (ptr u64)) (dst (ptr f32 mut)) (src (ptr f32)) (stride i64)) -> i64
  (return (call-leaf msl_tg_copy dst 8 src stride (call-leaf read_word lane (offsetof Lane cfg)))))

;; Accumulate c + a*b into dst, which may be c.
(def emu_matrix_mma ((lane (ptr u64 mut)) (dst (ptr f32 mut)) (a (ptr f32)) (b (ptr f32)) (c (ptr f32))) -> i64
  (let-mv ((work (ptr f32 mut)) (zero i64)) (call-leaf float_ptr (+ (ptr-addr lane) (offsetof Lane scratch)))
    (return (call-leaf msl_tg_mma dst a b c work (+ zero (call-leaf read_word lane (offsetof Lane cfg))) lane))))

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

;; Scalar shader functions on binary32 bit patterns, outside any threadgroup.
(def emu_f32_div ((a i64) (b i64)) -> i64
  (let-mv ((policy (ptr u64 mut)) (zero i64)) (call-leaf word_ptr (call-leaf emu_software_policy))
    (return (f32->bits (call-leaf shader_div policy (bits->f32 (+ zero a)) (bits->f32 b))))))
(def emu_f32_sqrt ((x i64)) -> i64
  (let-mv ((policy (ptr u64 mut)) (zero i64)) (call-leaf word_ptr (call-leaf emu_software_policy))
    (return (f32->bits (call-leaf shader_sqrt policy (bits->f32 (+ zero x)))))))
(def emu_f32_fmax ((a i64) (b i64)) -> i64
  (let-mv ((policy (ptr u64 mut)) (zero i64)) (call-leaf word_ptr (call-leaf emu_software_policy))
    (return (f32->bits (call-leaf shader_fmax policy (bits->f32 (+ zero a)) (bits->f32 b))))))

;; The host's own binary32 division, as the reference for emu_f32_div.
(def emu_host_div ((a i64) (b i64)) -> i64 (return (f32->bits (f32/ (bits->f32 a) (bits->f32 b)))))

;; Sweep the assigned binary32 range and report its first mismatch in the pthread record.
(def emu_sqrt_scan ((scan (ptr u64 mut))) -> i64
  (let-mv ((policy (ptr u64 mut)) (zero i64)) (call-leaf word_ptr (call-leaf emu_software_policy))
    (let ((bits i64 (ptr-load-u64 scan zero)) (end i64 (ptr-load-u64 scan 1)))
      (while (< bits end)
        (let* ((actual i64 (f32->bits (call-leaf shader_sqrt policy (bits->f32 bits))))
               (expected i64 (f32->bits (call-leaf ref_sqrt (bits->f32 bits)))))
          (if (!= actual expected)
            (progn
              (ptr-put-u64! scan 2 1)
              (ptr-put-u64! scan 3 bits)
              (ptr-put-u64! scan 4 actual)
              (ptr-put-u64! scan 5 expected)
              (return 0))))
        (set! bits (+ bits 1)))))
  (return 0))
