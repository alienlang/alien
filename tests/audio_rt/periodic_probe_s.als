;;; Freestanding zero-GC Typed Alien-S periodic probe callback and ABI layout checks
;;; (`tests/audio_rt/periodic_probe_s.als`; zero GC, zero libc, zero UND, zero mutable statics).
;;; Replaces the former C bridge `tests/audio_rt/periodic_probe.c` so `adsp_probe_k_proc` runs
;;; directly on the Linux periodic harness audio thread, unpacking `in[0]` and `out[0]` from the
;;; channel pointer arrays and reading `nan_at` (i32) from `slab[0]`. `adsp_probe_k_seq` varies its
;;; output by period and channel, so the harness peak and hash folds can be checked across both. `adsp_probe_k_play`
;;; repeats four chosen bit patterns, for peaks and hashes the harness input can't reach.

;; ABI layout mirror of `adsp_kernel_ops_t` in `ext/audio_rt/linux/adsp_linux_periodic.h`.
(struct-layout AdspKernelOps
  (name c-ptr) (abi_version c-ptr) (layout_hash c-ptr) (slab_bytes c-ptr)
  (slab_align c-ptr) (channels_in c-ptr) (channels_out c-ptr) (max_frames c-ptr)
  (init c-ptr) (prefault c-ptr) (ring_push_n c-ptr) (process c-ptr)
  (position c-ptr) (replay_setup c-ptr) (user_ctx c-ptr))

;; ABI layout mirror of `adsp_periodic_cfg_t` in `ext/audio_rt/linux/adsp_linux_periodic.h`.
(struct-layout AdspPeriodicCfg
  (sample_rate u32) (frames u32) (periods u32) (period_ns_override u32)
  (fifo_priority i32) (producer_events c-ptr) (producer_event_count u32))

;; ABI layout mirror of `adsp_periodic_result_t` in `ext/audio_rt/linux/adsp_linux_periodic.h`.
(struct-layout AdspPeriodicResult
  (status i32) (used_sched_fifo i32) (sched_policy i32) (interposer_active i32)
  (periods_completed u32) (callback_errors u32) (missed_deadlines u32) (producer_pushed u32)
  (producer_full u32) (producer_errors u32) (final_position u32) (pad0 u32)
  (min_exec_ns u64) (p50_exec_ns u64) (p99_exec_ns u64) (max_exec_ns u64)
  (max_wake_jitter_ns u64) (total_cpu_ns u64) (rt_minflt i64) (rt_majflt i64)
  (max_abs_output f32) (pad1 u32) (output_fnv1a u64))

;; Recover read-only `in[0]` and writable `out[0]` channel pointers from loaded address words.
(def- unpack_ch0 ((in0_addr i64) (out0_addr i64)) -> (values (ptr f32) (ptr f32 mut))
  (return (values in0_addr out0_addr)))

;; Internal leaf self-check of the mirrored Typed Alien-S struct sizes and field offsets
;; (`tests/audio_rt/linux_rt_driver.c` holds the C header `_Static_assert`s against `adsp_linux_periodic.h`).
(def adsp_probe_layout_ok () -> i64
  (if (and (= (sizeof AdspKernelOps) 120) (= (sizeof AdspPeriodicCfg) 40) (= (sizeof AdspPeriodicResult) 128)
           (= (offsetof AdspKernelOps name) 0) (= (offsetof AdspKernelOps slab_bytes) 24)
           (= (offsetof AdspKernelOps slab_align) 32) (= (offsetof AdspKernelOps channels_in) 40)
           (= (offsetof AdspKernelOps channels_out) 48) (= (offsetof AdspKernelOps max_frames) 56)
           (= (offsetof AdspKernelOps init) 64) (= (offsetof AdspKernelOps prefault) 72)
           (= (offsetof AdspKernelOps process) 88) (= (offsetof AdspKernelOps replay_setup) 104)
           (= (offsetof AdspKernelOps user_ctx) 112)
           (= (offsetof AdspPeriodicCfg sample_rate) 0) (= (offsetof AdspPeriodicCfg frames) 4)
           (= (offsetof AdspPeriodicCfg periods) 8) (= (offsetof AdspPeriodicCfg period_ns_override) 12)
           (= (offsetof AdspPeriodicResult periods_completed) 16)
           (= (offsetof AdspPeriodicResult max_abs_output) 112)
           (= (offsetof AdspPeriodicResult output_fnv1a) 120))
    (return 1))
  (return 0))

;; Periodic probe `process` callback executed on the RT audio thread: unpacks `in[0]` and `out[0]`,
;; computes `0.5f * in[0][i] + 0.01f`, and injects quiet NaN (`0x7fc00000`) at `slab[0]` when in range.
(def adsp_probe_k_proc ((slab (ptr u32)) (in_arr (ptr u64)) (out_arr (ptr u64)) (n_raw i64)) -> i64
  (if (or (ptr-null? slab) (ptr-null? in_arr) (ptr-null? out_arr)) (return -1))
  (let* ((nw i64 (ptr-load-u32 slab 0))
         (nan_at i64 (if (>= nw 2147483648) (- nw 4294967296) nw))
         (n i64 (bit-and n_raw 4294967295))
         (in0_addr i64 (ptr-load-u64 in_arr 0))
         (out0_addr i64 (ptr-load-u64 out_arr 0)))
    (let-mv ((in0 (ptr f32)) (out0 (ptr f32 mut))) (call-leaf unpack_ch0 in0_addr out0_addr)
      (if (or (ptr-null? in0) (ptr-null? out0)) (return -1))
      (let ((i i64 0))
        (while (< i n)
          (ptr-put-f32! out0 i (f32+ (f32* 0.5 (ptr-load-f32 in0 i)) 0.01))
          (set! i (+ i 1))))
      (if (and (>= nan_at 0) (< nan_at n)) (ptr-put-f32! out0 nan_at (bits->f32 2143289344)))
      (return 0))))

;; Two-output probe that is silent except in one block. `slab` holds `nan_at` (i32), the period counter, the active
;; period, and the active channel. The active block gets the `adsp_probe_k_proc` signal; every other sample is +0.0f.
(def adsp_probe_k_seq ((slab (ptr u32 mut)) (in_arr (ptr u64)) (out_arr (ptr u64)) (n_raw i64)) -> i64
  (let* ((nw i64 (ptr-load-u32 slab 0))
         (nan_at i64 (if (>= nw 2147483648) (- nw 4294967296) nw))
         (period i64 (ptr-load-u32 slab 1))
         (on i64 (if (= period (ptr-load-u32 slab 2)) 1 0))
         (ch i64 (bit-and (ptr-load-u32 slab 3) 1))
         (n i64 (bit-and n_raw 4294967295))
         (in0_addr i64 (ptr-load-u64 in_arr 0))
         (hot_addr i64 (ptr-load-u64 out_arr ch))
         (cold_addr i64 (ptr-load-u64 out_arr (- 1 ch))))
    (ptr-put-u32! slab 1 (bit-and (+ period 1) 4294967295))
    (let-mv ((in0 (ptr f32)) (hot (ptr f32 mut))) (call-leaf unpack_ch0 in0_addr hot_addr)
      (let-mv ((_in0 (ptr f32)) (cold (ptr f32 mut))) (call-leaf unpack_ch0 in0_addr cold_addr)
        (let ((i i64 0))
          (while (< i n)
            (ptr-put-f32! hot i (if (= on 1) (f32+ (f32* 0.5 (ptr-load-f32 in0 i)) 0.01) 0.0))
            (ptr-put-f32! cold i 0.0)
            (set! i (+ i 1))))
        (if (and (= on 1) (>= nan_at 0) (< nan_at n)) (ptr-put-f32! hot nan_at (bits->f32 2143289344)))
        (return 0)))))

;; One-output probe that ignores its input and repeats the four f32 bit patterns in `slab` words 4 to 7.
(def adsp_probe_k_play ((slab (ptr u32)) (_in_arr (ptr u64)) (out_arr (ptr u64)) (n_raw i64)) -> i64
  (let* ((n i64 (bit-and n_raw 4294967295))
         (out0_addr i64 (ptr-load-u64 out_arr 0)))
    (let-mv ((_in0 (ptr f32)) (out0 (ptr f32 mut))) (call-leaf unpack_ch0 out0_addr out0_addr)
      (let ((i i64 0))
        (while (< i n)
          (ptr-put-f32! out0 i (bits->f32 (ptr-load-u32 slab (+ 4 (bit-and i 3)))))
          (set! i (+ i 1))))
      (return 0))))
