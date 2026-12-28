;;; Freestanding callbacks for the Linux periodic harness.

;; Recover read-only `in[0]` and writable `out[0]` channel pointers from loaded address words.
(def- unpack_ch0 ((in0_addr i64) (out0_addr i64)) -> (values (ptr f32) (ptr f32 mut))
  (return (values in0_addr out0_addr)))

;; Use the same signal in the single-channel callback and the active block of the two-channel callback.
(def- probe_sample ((sample f32)) -> f32
  (return (f32+ (f32* 0.5 sample) 0.01)))

;; Process channel zero and inject a quiet NaN at the signed frame index in `slab[0]` when in range.
(def adsp_probe_k_proc ((slab (ptr u32)) (in_arr (ptr u64)) (out_arr (ptr u64)) (n_raw i64)) -> i64
  (if (or (ptr-null? slab) (ptr-null? in_arr) (ptr-null? out_arr)) (return -1))
  (let ((nan_at i64 (sar (shl (ptr-load-u32 slab 0) 32) 32))
        (n i64 (bit-and n_raw 4294967295))
        (in0_addr i64 (ptr-load-u64 in_arr 0))
        (out0_addr i64 (ptr-load-u64 out_arr 0)))
    (let-mv ((in0 (ptr f32)) (out0 (ptr f32 mut))) (call-leaf unpack_ch0 in0_addr out0_addr)
      (if (or (ptr-null? in0) (ptr-null? out0)) (return -1))
      (let ((i i64 0))
        (while (< i n)
          (ptr-put-f32! out0 i (call-leaf probe_sample (ptr-load-f32 in0 i)))
          (set! i (+ i 1))))
      (if (and (>= nan_at 0) (< nan_at n)) (ptr-put-f32! out0 nan_at (bits->f32 2143289344)))
      (return 0))))

;; Two-output probe that is silent except in one block. `slab` holds `nan_at` (i32), the period counter, the active
;; period, and the active channel. The active block gets the `adsp_probe_k_proc` signal; every other sample is +0.0f.
(def adsp_probe_k_seq ((slab (ptr u32 mut)) (in_arr (ptr u64)) (out_arr (ptr u64)) (n_raw i64)) -> i64
  (let* ((nan_at i64 (sar (shl (ptr-load-u32 slab 0) 32) 32))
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
            (ptr-put-f32! hot i (if (= on 1) (call-leaf probe_sample (ptr-load-f32 in0 i)) 0.0))
            (ptr-put-f32! cold i 0.0)
            (set! i (+ i 1))))
        (if (and (= on 1) (>= nan_at 0) (< nan_at n)) (ptr-put-f32! hot nan_at (bits->f32 2143289344)))
        (return 0)))))

;; One-output probe that ignores its input and repeats the four f32 bit patterns in `slab` words 4 to 7.
(def adsp_probe_k_play ((slab (ptr u32)) (_in_arr (ptr u64)) (out_arr (ptr u64)) (n_raw i64)) -> i64
  (let ((n i64 (bit-and n_raw 4294967295))
        (out0_addr i64 (ptr-load-u64 out_arr 0)))
    (let-mv ((_in0 (ptr f32)) (out0 (ptr f32 mut))) (call-leaf unpack_ch0 out0_addr out0_addr)
      (let ((i i64 0))
        (while (< i n)
          (ptr-put-f32! out0 i (bits->f32 (ptr-load-u32 slab (+ 4 (bit-and i 3)))))
          (set! i (+ i 1))))
      (return 0))))
