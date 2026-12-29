;;; Native audio state, atomic publication and FIFO planning in zero-GC Typed Alien-S.
;;; Host boundaries retain OS/allocation/vtable calls and the objectless Windows fallback.
;;; native_core_leaf_s_test checks layouts, signatures, reference parity and mutation rejection.

;; The public FIFO aligns each index to 128 bytes. Describe the padding explicitly
;; so the plain-data layout can address those fields through the flattened slice ABI.
(struct-layout FifoPadding
  (p0 u64) (p1 u64) (p2 u64) (p3 u64) (p4 u64) (p5 u64) (p6 u64)
  (p7 u64) (p8 u64) (p9 u64) (p10 u64) (p11 u64) (p12 u64))
(struct-layout NativeFifo
  (buf u64) (cap_frames u32) (chans u32) (mask u32) (pad u32) (head_padding FifoPadding)
  (wr_idx u32) (pad_wr u32) (wr_padding FifoPadding) (wr_tail0 u64) (wr_tail1 u64)
  (rd_idx u32) (pad_rd u32) (rd_padding FifoPadding) (rd_tail0 u64) (rd_tail1 u64))

;; Telemetry counters precede the relaxed callback-frame extrema.
(struct-layout ShimStats
  (callbacks_admitted u64) (callbacks_rejected_unready u64) (callbacks_rejected_closed u64)
  (callbacks_rejected_held u64) (callbacks_oversized u64) (callbacks_bad_buffers u64)
  (chunk_errors u64) (ts_discontinuities u64) (gap_frames_marked u64) (frames_rendered u64)
  (restarts u64) (min_callback_frames u32) (max_callback_frames u32))
(struct-layout ProducerGate (word u32))

;; Reset all telemetry words, with UINT32_MAX as the unobserved minimum. Null is a no-op.
(def adsp_shim_stats_init ((st (ptr u32 mut))) -> void
  (attrs (visibility default))
  (if (ptr-null? st) (return))
  (let ((i i64 0))
    (while (< i (shr (sizeof ShimStats) 2))
      (ptr-put-u32! st i 0)
      (set! i (+ i 1))))
  (ptr-put-u32! st (shr (offsetof ShimStats min_callback_frames) 2) 4294967295))

;; Initialize the producer word relaxed while the control thread still owns it exclusively.
(def adsp_producer_gate_init ((pg (ptr u32 mut))) -> void
  (attrs (visibility default))
  (if (ptr-null? pg) (return))
  (atomic-store-u32! pg 0 0 :relaxed))

;; Release producer writes before clearing ACTIVE, preserving PAUSE_REQ and unrelated bits.
(def adsp_producer_leave ((pg (ptr u32 mut))) -> void
  (attrs (visibility default))
  (if (ptr-null? pg) (return))
  (atomic-fetch-and-u32! pg 0 -2 :release))

;; Publish completed setup before clearing PAUSE_REQ, preserving ACTIVE and unrelated bits.
(def adsp_producer_resume ((pg (ptr u32 mut))) -> void
  (attrs (visibility default))
  (if (ptr-null? pg) (return))
  (atomic-fetch-and-u32! pg 0 -3 :release))

;; The vtable takes up the first 18 pointer words of each slot.
(struct-layout KernelVtable
  (abi_version u64) (layout_hash u64) (slab_bytes u64) (slab_align u64) (max_frames u64)
  (channels_in u64) (channels_out u64) (latency_frames u64) (ring_capacity u64)
  (init u64) (param_set u64) (table_set u64) (bank_set u64) (prefault u64)
  (position u64) (ring_push_n u64) (process u64) (process_interleaved u64))
(struct-layout SwapSlot
  (vt KernelVtable) (slab u64) (slab_bytes u32) (slab_cap_bytes u32) (slab_align u32)
  (mlocked i32) (sample_rate u32) (max_frames u32) (ch_in u32) (ch_out u32) (initialized u32))
(struct-layout SwapRack
  (slot0 SwapSlot) (slot1 SwapSlot) (max_frames u32) (ch_in u32) (ch_out u32)
  (xfade_buf u64) (xfade_ptrs u64)
  (active_idx u32) (swap_state u32) (gen u32) (req_xfade_frames u32) (ctrl_active_idx u32)
  (standby_ready i32) (failed u32) (xfade_total u32) (xfade_pos u32) (prod_gate ProducerGate)
  (swaps_completed u64) (swap_errors u64) (xfade_samples_rendered u64)
  (process_calls u64) (process_errors u64))

;; Frames a FIFO (384 B) can read (is_write=0) or write. The acquire load is always the other
;; thread's index -- wr_idx for a reader, rd_idx for a writer -- and the caller loads
;; its own index relaxed, in that original order. Subtraction wraps modulo 2^32, matching the
;; uint32_t arithmetic it replaces, and a write count clamps at zero past capacity.
(def adsp_s_core_fifo_avail ((f (slice u8)) (is_write i64)) -> i64
  (if (or (slice-null? f) (< (len f) (sizeof NativeFifo))) (return 0))
  (let* ((wr i64 (if (= is_write 0) (atomic-load-u32 f (offsetof NativeFifo wr_idx) :acquire) (atomic-load-u32 f (offsetof NativeFifo wr_idx) :relaxed)))
         (rd i64 (if (= is_write 0) (atomic-load-u32 f (offsetof NativeFifo rd_idx) :relaxed) (atomic-load-u32 f (offsetof NativeFifo rd_idx) :acquire)))
         (used i64 (bit-and (- wr rd) 4294967295)) (cap i64 (field-get NativeFifo cap_frames f 0)))
    (if (= is_write 0) (return used))
    (return (if (>= used cap) 0 (- cap used)))))

;; Clear both FIFO indices: relaxed while init still owns the ring, release on reset so a
;; later producer or consumer can't observe the empty ring before the caller's quiescence.
(def adsp_s_core_fifo_clear ((f (slice u8 mut)) (is_release i64)) -> i64
  (if (or (slice-null? f) (< (len f) (sizeof NativeFifo))) (return 0))
  (if (= is_release 0)
    (progn (atomic-store-u32! f (offsetof NativeFifo wr_idx) 0 :relaxed) (atomic-store-u32! f (offsetof NativeFifo rd_idx) 0 :relaxed))
    (progn (atomic-store-u32! f (offsetof NativeFifo wr_idx) 0 :release) (atomic-store-u32! f (offsetof NativeFifo rd_idx) 0 :release)))
  (return 0))

;; Monotonic nanoseconds from a raw OS sample C just took. A QueryPerformanceCounter sample
;; (is_qpc=1) splits whole seconds from the remainder first, so the remainder product can't
;; overflow before its division; a timespec sample (is_qpc=0) takes seconds and nanoseconds.
;; Arithmetic wraps modulo 2^64 exactly as the uint64_t C did, and a non-positive QPC
;; frequency yields zero instead of trapping on division.
(def adsp_s_core_monotonic_ns ((a i64) (b i64) (is_qpc i64)) -> i64
  (if (= is_qpc 0) (return (+ (* a 1000000000) b)))
  (if (<= b 0) (return 0))
  (return (+ (* (udiv a b) 1000000000) (udiv (* (urem a b) 1000000000) b))))

;; Record both extrema with relaxed CAS, retrying from the value the CAS observed.
(def adsp_shim_stats_record_frames ((st (ptr u32 mut)) (frames u32)) -> void
  (attrs (visibility default))
  (if (ptr-null? st) (return))
  (let ((cur i64 (atomic-load-u32 st (shr (offsetof ShimStats min_callback_frames) 2) :relaxed)))
    (while (< frames cur)
      (let ((prev i64 (atomic-cas-u32! st (shr (offsetof ShimStats min_callback_frames) 2) cur frames :relaxed)))
        (if (= prev cur) (break))
        (set! cur prev)))
    (set! cur (atomic-load-u32 st (shr (offsetof ShimStats max_callback_frames) 2) :relaxed))
    (while (> frames cur)
      (let ((prev i64 (atomic-cas-u32! st (shr (offsetof ShimStats max_callback_frames) 2) cur frames :relaxed)))
        (if (= prev cur) (break))
        (set! cur prev)))))

;; Acquire admission unless paused or active, preserving unrelated bits.
(def adsp_producer_try_enter ((pg (ptr u32 mut))) -> i32
  (attrs (visibility default))
  (if (ptr-null? pg) (return 0))
  (let ((cur i64 (atomic-load-u32 pg 0 :relaxed)))
    (while (= (bit-and cur 3) 0)
      (let ((prev i64 (atomic-cas-u32! pg 0 cur (bit-or cur 1) :acquire)))
        (if (= prev cur) (return 1))
        (set! cur prev)))
    (return 0)))

;; Zero count float words at dst[dst_off..) when src is null, else copy them bit-exactly from
;; src[src_off..). The rack's real-time path uses this for silenced outputs and for promoted
;; crossfade buffers, which keeps memcpy and memset PLT entries out of the callback.
(def adsp_s_core_swap_u32_move ((dst (ptr u32 mut)) (dst_off i64) (src (ptr u32)) (src_off i64) (count i64)) -> i64
  (if (or (ptr-null? dst) (< dst_off 0) (< src_off 0) (<= count 0)) (return 0))
  (let ((i i64 0))
    (while (< i count)
      (ptr-put-u32! dst (+ dst_off i) (if (ptr-null? src) 0 (ptr-load-u32 src (+ src_off i))))
      (set! i (+ i 1))))
  (return count))

;; Start staging a swap slot (192 B): clear initialized before anything can fail, then
;; report whether the current slab already covers need_b bytes and really is aligned to
;; need_a, so a slab that merely claims a large alignment still gets reallocated.
(def adsp_s_core_swap_slot_begin ((s (slice u8 mut)) (need_b i64) (need_a i64)) -> i64
  (if (or (slice-null? s) (< (len s) (sizeof SwapSlot))) (return 0))
  (field-put! SwapSlot initialized s 0 0)
  (let ((slab i64 (field-get SwapSlot slab s 0)))
    (return (if (or (= slab 0) (<= need_a 0) (< (field-get SwapSlot slab_cap_bytes s 0) need_b) (< (field-get SwapSlot slab_align s 0) need_a)
                    (!= (bit-and slab (- need_a 1)) 0)) 0 1))))

;; Abort a swap the real-time thread hasn't started: one acquire-release compare-and-swap
;; takes PENDING back to IDLE, and only the winner restores standby_ready from the
;; standby slot's initialized word. Returns ADSP_OK, ADSP_ERR_ARG for an uninitialized rack,
;; ADSP_SWAP_ERR_TIMEOUT for a failed one, or ADSP_ERR_FULL when no swap was pending.
(def adsp_s_core_swap_abort ((r (slice u8 mut))) -> i64
  (if (or (slice-null? r) (< (len r) (sizeof SwapRack)) (= (field-get SwapRack max_frames r 0) 0)) (return -2))
  (if (!= (field-get SwapRack failed r 0) 0) (return -7))
  (if (!= (atomic-cas-u32! r (offsetof SwapRack swap_state) 1 0 :acq-rel) 1) (return -3))
  (let ((sb i64 (- 1 (bit-and (field-get SwapRack ctrl_active_idx r 0) 1))))
    (field-put! SwapRack standby_ready r 0 (if (!= (load-u32 r (+ (* sb (sizeof SwapSlot)) (offsetof SwapSlot initialized))) 0) 1 0))
    (return 0)))

;; Standby slot that push_events must also feed while a swap is pending or crossfading, or -1
;; when events belong to the active slot alone. State and active index are the words C loaded
;; atomically inside the producer gate, and the index masks to a slot before it indexes.
(def adsp_s_core_swap_push_fanout ((r (slice u8)) (st i64) (act i64)) -> i64
  (if (or (slice-null? r) (< (len r) (sizeof SwapRack)) (and (!= st 1) (!= st 2))) (return -1))
  (let ((sb i64 (- 1 (bit-and act 1))))
    (return (if (!= (load-u32 r (+ (* sb (sizeof SwapSlot)) (offsetof SwapSlot initialized))) 0) sb -1))))

;; Turn one channel's two addresses from the caller's pointer arrays back into typed pointers,
;; both in one call, since this is the language's only integer-to-pointer form.
(def- chan-ptrs ((out_addr i64) (xf_addr i64)) -> (values (ptr f32 mut) (ptr f32))
  (return (values out_addr xf_addr)))

;; A fade under four frames, with its at most three weights computed once. It lives in its own
;; leaf so a one-frame callback doesn't set up vector constants or spill them around each
;; channel's pointer call, and the post-fade copy rides along in the same channel visit.
(def- blend-small ((outs (ptr u64)) (xfs (ptr u64)) (old_pos i64) (inv f32) (fade i64) (frames i64) (chans i64)) -> i64
  (let* ((q0 f32 (if (> fade 0) (f32* (i64->f32 (+ old_pos 1)) inv) (f32 0.0)))
         (s0 f32 (f32* (f32* q0 q0) (f32- (f32 3.0) (f32* (f32 2.0) q0))))
         (q1 f32 (if (> fade 1) (f32* (i64->f32 (+ old_pos 2)) inv) (f32 0.0)))
         (s1 f32 (f32* (f32* q1 q1) (f32- (f32 3.0) (f32* (f32 2.0) q1))))
         (q2 f32 (if (> fade 2) (f32* (i64->f32 (+ old_pos 3)) inv) (f32 0.0)))
         (s2 f32 (f32* (f32* q2 q2) (f32- (f32 3.0) (f32* (f32 2.0) q2)))) (c i64 0))
    (if (or (> fade 0) (< fade frames))
      (while (< c chans)
        (let-mv ((out (ptr f32 mut)) (xf (ptr f32))) (call-leaf chan-ptrs (ptr-load-u64 outs c) (ptr-load-u64 xfs c))
          (if (> fade 0)
            (ptr-put-f32! out 0 (f32+ (f32* (f32- (f32 1.0) s0) (ptr-load-f32 out 0)) (f32* s0 (ptr-load-f32 xf 0)))))
          (if (> fade 1)
            (ptr-put-f32! out 1 (f32+ (f32* (f32- (f32 1.0) s1) (ptr-load-f32 out 1)) (f32* s1 (ptr-load-f32 xf 1)))))
          (if (> fade 2)
            (ptr-put-f32! out 2 (f32+ (f32* (f32- (f32 1.0) s2) (ptr-load-f32 out 2)) (f32* s2 (ptr-load-f32 xf 2)))))
          (let ((f i64 fade))
            (while (<= (+ f 16) frames)
              (ptr-put-v128-u8! out f (ptr-load-v128-u8 xf f))
              (ptr-put-v128-u8! out (+ f 4) (ptr-load-v128-u8 xf (+ f 4)))
              (ptr-put-v128-u8! out (+ f 8) (ptr-load-v128-u8 xf (+ f 8)))
              (ptr-put-v128-u8! out (+ f 12) (ptr-load-v128-u8 xf (+ f 12)))
              (set! f (+ f 16)))
            (while (<= (+ f 4) frames)
              (ptr-put-v128-u8! out f (ptr-load-v128-u8 xf f))
              (set! f (+ f 4)))
            (while (< f frames)
              (ptr-put-f32! out f (ptr-load-f32 xf f))
              (set! f (+ f 1)))))
        (set! c (+ c 1))))
    (return fade)))

;; Blend constants in .rodata: ones, the lane offsets 1, 2, 3, 4, then twos and threes.
(const-table BlendConsts (array u8 64)
  (0 0 128 63 0 0 128 63 0 0 128 63 0 0 128 63 0 0 128 63 0 0 0 64 0 0 64 64 0 0 128 64 0 0 0 64 0 0 0 64 0 0 0 64 0 0 0 64 0 0 64 64 0 0 64 64 0 0 64 64 0 0 64 64))

;; Blend every output channel toward its crossfade channel with the C1 smoothstep the rack has
;; always used, then copy the post-fade tail unchanged. The step word packs fade frames in its
;; high half and the old crossfade position plus 16 in its low half, as adsp_s_swap_proc_xfade_step
;; returns it. A weight depends only on its frame, so sixteen frames of weights are computed once
;; in v128 registers and every channel then reuses them; the rack caps a crossfade at 2^24 frames,
;; which is why the frame counters stay exact in f32 and the vector weights match the scalar
;; formula bit for bit. Each float operation rounds once with no contraction, so the result is
;; identical on x86-64 and AArch64 instead of depending on the C compiler's FMA choice. An
;; impossible plan (a fade the rack could never plan, or a null channel) writes nothing and
;; returns -1, and bounding the total also keeps total + 1 from overflowing. When both inputs
;; hold a NaN, the payload bits of the result can differ from the old C, since which operand's
;; NaN an addition keeps is the instruction's choice rather than something either version pins.
(def adsp_s_core_swap_blend ((outs (ptr u64)) (xfs (ptr u64)) (step i64) (total i64) (frames i64) (chans i64)) -> i64
  (if (or (ptr-null? outs) (ptr-null? xfs) (< frames 0) (< total 0) (> total 16777216)
          (<= chans 0) (> chans 256))
    (return -1))
  (let* ((fade i64 (bit-and (shr step 32) 4294967295))
         (old_pos i64 (bit-and (- (bit-and step 4294967295) 16) 4294967295))
         (c i64 0) (base i64 0))
    (if (or (> fade frames) (> old_pos total) (> fade (- total old_pos))) (return -1))
    (while (< c chans)
      (if (or (= (ptr-load-u64 outs c) 0) (= (ptr-load-u64 xfs c) 0)) (return -1))
      (set! c (+ c 1)))
    (if (< fade 4)
      (return (call-leaf blend-small outs xfs old_pos
                (if (> fade 0) (f32/ (f32 1.0) (i64->f32 (+ total 1))) (f32 0.0)) fade frames chans)))
    (let* ((inv f32 (f32/ (f32 1.0) (i64->f32 (+ total 1))))
           (one v128 (load-v128-f32 BlendConsts 0))
           (lanes v128 (load-v128-f32 BlendConsts 16))
           (two v128 (load-v128-f32 BlendConsts 32)) (three v128 (load-v128-f32 BlendConsts 48))
           (invv v128 (v128-splat-f32 inv)))
      (while (<= (+ base 16) fade)
        (let* ((t0 v128 (v128-f32x4-mul (v128-f32x4-add (v128-splat-f32 (i64->f32 (+ (+ old_pos base) 0))) lanes) invv))
             (w0 v128 (v128-f32x4-mul (v128-f32x4-mul t0 t0)
                                        (v128-f32x4-sub three (v128-f32x4-mul two t0))))
             (t1 v128 (v128-f32x4-mul (v128-f32x4-add (v128-splat-f32 (i64->f32 (+ (+ old_pos base) 4))) lanes) invv))
             (w1 v128 (v128-f32x4-mul (v128-f32x4-mul t1 t1)
                                        (v128-f32x4-sub three (v128-f32x4-mul two t1))))
             (t2 v128 (v128-f32x4-mul (v128-f32x4-add (v128-splat-f32 (i64->f32 (+ (+ old_pos base) 8))) lanes) invv))
             (w2 v128 (v128-f32x4-mul (v128-f32x4-mul t2 t2)
                                        (v128-f32x4-sub three (v128-f32x4-mul two t2))))
             (t3 v128 (v128-f32x4-mul (v128-f32x4-add (v128-splat-f32 (i64->f32 (+ (+ old_pos base) 12))) lanes) invv))
             (w3 v128 (v128-f32x4-mul (v128-f32x4-mul t3 t3)
                                        (v128-f32x4-sub three (v128-f32x4-mul two t3)))))
          (set! c 0)
          (while (< c chans)
            (let-mv ((out (ptr f32 mut)) (xf (ptr f32))) (call-leaf chan-ptrs (ptr-load-u64 outs c) (ptr-load-u64 xfs c))
                (progn
              (ptr-put-v128-f32! out base
                (v128-f32x4-add (v128-f32x4-mul (v128-f32x4-sub one w0) (ptr-load-v128-f32 out base))
                                (v128-f32x4-mul w0 (ptr-load-v128-f32 xf base))))
              (ptr-put-v128-f32! out (+ base 4)
                (v128-f32x4-add (v128-f32x4-mul (v128-f32x4-sub one w1) (ptr-load-v128-f32 out (+ base 4)))
                                (v128-f32x4-mul w1 (ptr-load-v128-f32 xf (+ base 4)))))
              (ptr-put-v128-f32! out (+ base 8)
                (v128-f32x4-add (v128-f32x4-mul (v128-f32x4-sub one w2) (ptr-load-v128-f32 out (+ base 8)))
                                (v128-f32x4-mul w2 (ptr-load-v128-f32 xf (+ base 8)))))
              (ptr-put-v128-f32! out (+ base 12)
                (v128-f32x4-add (v128-f32x4-mul (v128-f32x4-sub one w3) (ptr-load-v128-f32 out (+ base 12)))
                                (v128-f32x4-mul w3 (ptr-load-v128-f32 xf (+ base 12)))))))
            (set! c (+ c 1))))
        (set! base (+ base 16)))
      ;; Fewer than sixteen fade frames are left, and they get the same treatment rather than a
      ;; frame-outer loop: up to fifteen weights are computed once, then each channel is visited
      ;; once, reading its pointers once, for four frames at a time in v128, at most three scalar
      ;; frames, and the post-fade copy. A short callback is the common case in a real-time rack,
      ;; so this path can't afford a pointer call per sample.
      (let* ((rem i64 (- fade base)) (nsc i64 (bit-and rem 3)) (sbase i64 (- fade nsc))
             (t0 v128 (if (>= rem 4) (v128-f32x4-mul (v128-f32x4-add (v128-splat-f32 (i64->f32 (+ (+ old_pos base) 0))) lanes) invv) one))
             (w0 v128 (v128-f32x4-mul (v128-f32x4-mul t0 t0) (v128-f32x4-sub three (v128-f32x4-mul two t0))))
             (t1 v128 (if (>= rem 8) (v128-f32x4-mul (v128-f32x4-add (v128-splat-f32 (i64->f32 (+ (+ old_pos base) 4))) lanes) invv) one))
             (w1 v128 (v128-f32x4-mul (v128-f32x4-mul t1 t1) (v128-f32x4-sub three (v128-f32x4-mul two t1))))
             (t2 v128 (if (>= rem 12) (v128-f32x4-mul (v128-f32x4-add (v128-splat-f32 (i64->f32 (+ (+ old_pos base) 8))) lanes) invv) one))
             (w2 v128 (v128-f32x4-mul (v128-f32x4-mul t2 t2) (v128-f32x4-sub three (v128-f32x4-mul two t2))))
             (q0 f32 (if (> nsc 0) (f32* (i64->f32 (+ (+ old_pos sbase) 1)) inv) (f32 0.0)))
             (s0 f32 (f32* (f32* q0 q0) (f32- (f32 3.0) (f32* (f32 2.0) q0))))
             (q1 f32 (if (> nsc 1) (f32* (i64->f32 (+ (+ old_pos sbase) 2)) inv) (f32 0.0)))
             (s1 f32 (f32* (f32* q1 q1) (f32- (f32 3.0) (f32* (f32 2.0) q1))))
             (q2 f32 (if (> nsc 2) (f32* (i64->f32 (+ (+ old_pos sbase) 3)) inv) (f32 0.0)))
             (s2 f32 (f32* (f32* q2 q2) (f32- (f32 3.0) (f32* (f32 2.0) q2)))))
        (if (or (> rem 0) (< fade frames))
          (progn
            (set! c 0)
            (while (< c chans)
              (let-mv ((out (ptr f32 mut)) (xf (ptr f32))) (call-leaf chan-ptrs (ptr-load-u64 outs c) (ptr-load-u64 xfs c))
                (if (>= rem 4)
                  (ptr-put-v128-f32! out base
                    (v128-f32x4-add (v128-f32x4-mul (v128-f32x4-sub one w0) (ptr-load-v128-f32 out base))
                                    (v128-f32x4-mul w0 (ptr-load-v128-f32 xf base)))))
                (if (>= rem 8)
                  (ptr-put-v128-f32! out (+ base 4)
                    (v128-f32x4-add (v128-f32x4-mul (v128-f32x4-sub one w1) (ptr-load-v128-f32 out (+ base 4)))
                                    (v128-f32x4-mul w1 (ptr-load-v128-f32 xf (+ base 4))))))
                (if (>= rem 12)
                  (ptr-put-v128-f32! out (+ base 8)
                    (v128-f32x4-add (v128-f32x4-mul (v128-f32x4-sub one w2) (ptr-load-v128-f32 out (+ base 8)))
                                    (v128-f32x4-mul w2 (ptr-load-v128-f32 xf (+ base 8))))))
                (if (> nsc 0)
                  (ptr-put-f32! out sbase
                    (f32+ (f32* (f32- (f32 1.0) s0) (ptr-load-f32 out sbase)) (f32* s0 (ptr-load-f32 xf sbase)))))
                (if (> nsc 1)
                  (ptr-put-f32! out (+ sbase 1)
                    (f32+ (f32* (f32- (f32 1.0) s1) (ptr-load-f32 out (+ sbase 1))) (f32* s1 (ptr-load-f32 xf (+ sbase 1))))))
                (if (> nsc 2)
                  (ptr-put-f32! out (+ sbase 2)
                    (f32+ (f32* (f32- (f32 1.0) s2) (ptr-load-f32 out (+ sbase 2))) (f32* s2 (ptr-load-f32 xf (+ sbase 2))))))
                (let ((f i64 fade))
                  (while (<= (+ f 16) frames)
                    (ptr-put-v128-u8! out f (ptr-load-v128-u8 xf f))
                    (ptr-put-v128-u8! out (+ f 4) (ptr-load-v128-u8 xf (+ f 4)))
                    (ptr-put-v128-u8! out (+ f 8) (ptr-load-v128-u8 xf (+ f 8)))
                    (ptr-put-v128-u8! out (+ f 12) (ptr-load-v128-u8 xf (+ f 12)))
                    (set! f (+ f 16)))
                  (while (<= (+ f 4) frames)
                    (ptr-put-v128-u8! out f (ptr-load-v128-u8 xf f))
                    (set! f (+ f 4)))
                  (while (< f frames)
                    (ptr-put-f32! out f (ptr-load-f32 xf f))
                    (set! f (+ f 1)))))
              (set! c (+ c 1)))))))
    (return fade)))

;; Real-time entry state machine: acquire the swap state and the active slot, then claim a
;; pending swap with one acquire-release compare-and-swap. A zero-frame swap promotes the
;; standby and releases DONE at once, a crossfade seeds its total and position, and losing
;; the claim to abort reports the state that actually won. Returns state | active<<32, so C
;; only has to run whichever kernel vtables that state selects.
(def adsp_s_core_swap_proc_begin ((r (slice u8 mut))) -> i64
  (if (or (slice-null? r) (< (len r) (sizeof SwapRack))) (return 0))
  (let* ((st i64 (atomic-load-u32 r (offsetof SwapRack swap_state) :acquire)) (act i64 (atomic-load-u32 r (offsetof SwapRack active_idx) :relaxed)))
    (if (= st 1)
      (let ((prev i64 (atomic-cas-u32! r (offsetof SwapRack swap_state) 1 2 :acq-rel)))
        (if (= prev 1)
          (if (= (field-get SwapRack req_xfade_frames r 0) 0)
            (progn
              (set! act (bit-and (- 1 act) 4294967295))
              (atomic-store-u32! r (offsetof SwapRack active_idx) act :release)
              (atomic-store-u32! r (offsetof SwapRack swap_state) 3 :release)
              (let ((_sc i64 (atomic-xadd-u64! r (offsetof SwapRack swaps_completed) 1))) (set! st 3)))
            (progn (field-put! SwapRack xfade_total r 0 (field-get SwapRack req_xfade_frames r 0)) (field-put! SwapRack xfade_pos r 0 0) (set! st 2)))
          (set! st prev))))
    (return (bit-or st (shl act 32)))))

;; Acquire the peer index and plan a transfer without touching sample memory.
;; The ring wraps to offset zero in the second span; the external block advances by len0.
(def adsp_s_core_fifo_plan ((f (slice u8)) (ext (ptr f32)) (nf u32) (pop u32) (spans (ptr i64 mut))) -> i64
  (if (or (slice-null? f) (< (len f) (sizeof NativeFifo)) (= nf 0)
          (and (= pop 0) (ptr-null? ext)) (ptr-null? spans)) (return 0))
  (let* ((buf i64 (field-get NativeFifo buf f 0))
         (wr i64 (if (= pop 0) (atomic-load-u32 f (offsetof NativeFifo wr_idx) :relaxed)
                              (atomic-load-u32 f (offsetof NativeFifo wr_idx) :acquire)))
         (rd i64 (if (= pop 0) (atomic-load-u32 f (offsetof NativeFifo rd_idx) :acquire)
                              (atomic-load-u32 f (offsetof NativeFifo rd_idx) :relaxed)))
         (cap i64 (field-get NativeFifo cap_frames f 0)) (ch i64 (field-get NativeFifo chans f 0))
         (used i64 (bit-and (- wr rd) 4294967295))
         (avail i64 (if (= pop 0) (- cap used) used))
         (take i64 (if (< nf avail) nf avail)) (idx i64 (if (= pop 0) wr rd))
         (start i64 (bit-and idx (field-get NativeFifo mask f 0))))
    (if (or (= buf 0) (< cap 2) (< ch 1) (> ch 32) (> used cap) (= take 0) (>= start cap)) (return 0))
    (let ((first i64 (if (< (- cap start) take) (- cap start) take)))
      (ptr-put-i64! spans 0 (* start ch))
      (ptr-put-i64! spans 1 (* first ch))
      (ptr-put-i64! spans 2 (* (- take first) ch))
      (return (bit-or take (shl (+ idx take) 32))))))

;; Publish only after C has copied or discarded both spans.
(def adsp_s_core_fifo_commit ((owner (ptr u32 mut)) (next u32)) -> void
  (atomic-store-u32! owner 0 next :release))

;; Set the close/pause request once, then acquire-poll the active bit on later steps.
(def adsp_s_core_wait_step ((word (ptr u32 mut)) (set_bit u32) (wait_bit u32) (first u32)) -> i32
  (if (ptr-null? word) (return 0))
  (return (if (= (bit-and (if (= first 0) (atomic-load-u32 word 0 :acquire)
                                         (atomic-fetch-or-u32! word 0 set_bit :acq-rel)) wait_bit) 0) 1 0)))
