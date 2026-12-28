;;; C-ABI access to the immutable Metal kernel payload.

(extern-blob metal-data)

;; CPU quantization and dot-product leaves used by qualification.
(extern-leaf ampk_scalar_quant ((x (slice f32)) (out (slice u8 mut)) (ne i64)) -> i64)
(extern-leaf ampk_math_e10_expdiff_f32 ((a f32) (b f32)) -> f32)

;; Decode the trusted build-time shader stream into caller-owned storage. Back-references may overlap.
(def ampk_metal_msl_copy ((dst (slice u8 mut))) -> i64
  (if (or (slice-null? dst) (< (len dst) 19986)) (return 0))
  (let ((i i64 (load-u32 (extern-blob metal-data) 0)) (j i64 0))
    (while (< i (len (extern-blob metal-data)))
      (let ((code i64 (at (extern-blob metal-data) i)))
        (set! i (+ i 1))
        (if (< code 128)
          (progn (put! dst j code) (set! j (+ j 1)))
          (let ((end i64 (+ j (+ 4 (bit-and (shr code 4) 7))))
                (d i64 (+ 1 (+ (shl (bit-and code 15) 8) (at (extern-blob metal-data) i)))))
            (set! i (+ i 1))
            (while (< j end)
              (put! dst j (at dst (- j d)))
              (set! j (+ j 1)))))))
    (return j)))

;; Mutable byte copies use the blank at each name's end as a terminator slot.
(const-bytes pipe-names "embed norm head_rmsnorm quant_a8 matmul_decode matmul_prefill elem rope kv_write attn argmax probe_math ")
(const-table pipe-offsets (array u8 13) (0 6 11 24 33 47 62 67 72 81 86 93 104))

;; Write the NUL-terminated function name of one pipeline.
(def ampk_mtl_pipe_name ((dst (slice u8 mut)) (pipe i64)) -> i64
  (if (or (< pipe 0) (> pipe 11) (< (len dst) 32)) (return 0))
  (let ((start i64 (table-ref pipe-offsets pipe)) (end i64 (table-ref pipe-offsets (+ pipe 1))))
    (call-leaf fill-bytes dst 0 0 32)
    (call-leaf copy-probe-bytes dst 0 (bytes "ampk_k_") 0 7)
    (call-leaf copy-probe-bytes dst 7 pipe-names start (- (- end start) 1)))
  (return 1))

;; Match the prefix of ampk_layout through kv_layer_stride.
(struct-layout MetalLayout
  (r0_off u64) (r0_size u64) (gpu_off u64) (r1_off u64) (r1_size u64)
  (r2_off u64) (r2_size u64) (r3_off u64) (r3_size u64) (r4_off u64) (r4_size u64)
  (r5_off u64) (r5_size u64) (slab_size u64) (per_thread_scratch u64)
  (kv_row_bytes u64) (kv_head_stride u64) (kv_side_stride u64) (kv_layer_stride u64))

;; These match the C dispatch packet and command state in ampk_metal.h.
(struct-layout MetalPacket
  (args M3OpArgs) (pipe u32) (gx u32) (gy u32) (tx u32) (weights u32) (aux u32))
(struct-layout MetalLogits (quant M3OpArgs) (matmul M3OpArgs) (hdr M6LogitsHdr))
(struct-layout MetalCommand
  (desc M3OpDesc) (views_off u64) (views_len u64) (ops_off u64)
  (log_off u64) (r4_off u64) (nspans u32) (run_terminal u32) (op_count u64)
  (first MetalPacket) (second MetalPacket) (logits MetalLogits) (post M5PostIo)
  (cursor u64) (ctrl_off u64) (ready u32) (taken u32) (argmax u32) (post_flags u32)
  (cached u32) (token u32) (vocab u32) (max_threads u32) (status u64))

;; Resolve the PLAN table and the layout offsets that every STEP operation shares.
(def- schedule-init
  ((plan (slice u8)) (layout (slice u8)) (command (slice u8 mut))
   (first i64) (count i64) (pos i64) (rows i64) (terminal i64) (log-off i64)) -> i64
  (slice-sub bounded-command command 0 (sizeof MetalCommand))
  (slice-sub bounded-layout layout 0 (sizeof MetalLayout))
  (slice-sub ranges bounded-command (offsetof MetalCommand views_off) 24)
  (if (= (call-leaf ampk_mtl_e6_plan_slice plan first count ranges) 0) (return 0))
  (call-leaf fill-bytes bounded-command 0 0 (sizeof M3OpDesc))
  (field-put! M3OpDesc r2_off bounded-command 0 (field-get MetalLayout r2_off bounded-layout 0))
  (field-put! M3OpDesc r3_off bounded-command 0 (field-get MetalLayout r3_off bounded-layout 0))
  (field-put! M3OpDesc r0_gpu_off bounded-command 0 (field-get MetalLayout gpu_off bounded-layout 0))
  (field-put! M3OpDesc kv_layer_stride bounded-command 0 (field-get MetalLayout kv_layer_stride bounded-layout 0))
  (field-put! M3OpDesc kv_side_stride bounded-command 0 (field-get MetalLayout kv_side_stride bounded-layout 0))
  (field-put! M3OpDesc kv_head_stride bounded-command 0 (field-get MetalLayout kv_head_stride bounded-layout 0))
  (field-put! M3OpDesc kv_row_bytes bounded-command 0 (bit-and (field-get MetalLayout kv_row_bytes bounded-layout 0) 0xffffffff))
  (field-put! M3OpDesc pos bounded-command 0 (bit-and pos 0xffffffff))
  (field-put! M3OpDesc n_rows bounded-command 0 (bit-and rows 0xffffffff))
  (field-put! MetalCommand r4_off bounded-command 0 (field-get MetalLayout r4_off bounded-layout 0))
  (field-put! MetalCommand log_off bounded-command 0 log-off)
  (field-put! MetalCommand run_terminal bounded-command 0 terminal)
  (field-put! MetalCommand op_count bounded-command 0 count)
  (return 1))

;; Fill command geometry and normalized span bindings for one packet.
(def- packet-metadata ((out (slice u8 mut)) (pipe i64) (gx i64) (gy i64) (tx i64) (w i64) (aux i64)) -> i64
  (slice-sub bounded-out out 0 (sizeof MetalPacket))
  (field-put! MetalPacket pipe bounded-out 0 (bit-and pipe 0xffffffff))
  (field-put! MetalPacket gx bounded-out 0 (bit-and gx 0xffffffff))
  (field-put! MetalPacket gy bounded-out 0 (bit-and gy 0xffffffff))
  (field-put! MetalPacket tx bounded-out 0 (bit-and tx 0xffffffff))
  (field-put! MetalPacket weights bounded-out 0 (bit-and w 0xffffffff))
  (field-put! MetalPacket aux bounded-out 0 (bit-and aux 0xffffffff))
  (return 1))

;; Expand the terminal operation into quantize and decode dispatches.
(def- terminal-packets
  ((views (slice u8)) (memplan (slice u8)) (tensors (slice u8)) (op (slice u8)) (command (slice u8 mut))) -> i64
  (slice-sub bounded-command command 0 (sizeof MetalCommand))
  (if (= (field-get MetalCommand run_terminal bounded-command 0) 0) (return 0))
  (let ((log-off i64 (field-get MetalCommand log_off bounded-command 0)))
    (if (< log-off 0) (return -1))
    (local-buf view-io 24)
    (put-u64! view-io 0 (field-get M3OpDesc r2_off bounded-command 0))
    (put-u64! view-io 8 (load-u32 op 8))
    (if (= (call-leaf ampk_mtl_e3_resolve_buf_view views memplan view-io) 0) (return -1))
    (slice-sub logits bounded-command (offsetof MetalCommand logits) (sizeof MetalLogits))
    (field-put! M6LogitsHdr row_off logits 288 (load-u64 view-io 0))
    (field-put! M6LogitsHdr row_str logits 288 (load-u32 view-io 8))
    (field-put! M6LogitsHdr gpu_off logits 288 (field-get M3OpDesc r0_gpu_off bounded-command 0))
    (field-put! M6LogitsHdr r4_off logits 288 (field-get MetalCommand r4_off bounded-command 0))
    (field-put! M6LogitsHdr log_off logits 288 log-off)
    (field-put! M6LogitsHdr n logits 288 (field-get M3OpDesc n_rows bounded-command 0))
    (field-put! M6LogitsHdr v1_vid logits 288 (load-u32 op 12))
    (field-put! M6LogitsHdr nspans logits 288 (field-get MetalCommand nspans bounded-command 0))
    (if (= (call-leaf ampk_mtl_e6_prep_logits views tensors logits) 0) (return -1))
    (slice-sub a bounded-command (offsetof MetalCommand first) (sizeof MetalPacket))
    (slice-sub b bounded-command (offsetof MetalCommand second) (sizeof MetalPacket))
    (call-leaf copy-command-args bounded-command (offsetof MetalCommand first) (offsetof MetalCommand logits))
    (call-leaf copy-command-args bounded-command (offsetof MetalCommand second) (+ (offsetof MetalCommand logits) (sizeof M3OpArgs)))
    (call-leaf packet-metadata a 3 1 1 64 0xffffffff 0xffffffff)
    (call-leaf packet-metadata b 4 (field-get M6LogitsHdr gx_out logits 288) 1 128
               (field-get M6LogitsHdr w_sp_out logits 288) 0xffffffff)
    (return 2)))

;; Resolve one STEP operation into zero, one or two dispatches. Return -1 on invalid input.
(def- schedule-op
  ((plan (slice u8)) (memplan (slice u8)) (tensors (slice u8)) (meta (slice u8))
   (command (slice u8 mut)) (idx i64)) -> i64
  (slice-sub bounded-command command 0 (sizeof MetalCommand))
  (let* ((base i64 (field-get MetalCommand ops_off bounded-command 0))
         (off i64 (+ base (shl idx 6)))
         (vo i64 (field-get MetalCommand views_off bounded-command 0))
         (vn i64 (field-get MetalCommand views_len bounded-command 0)))
    (if (or (< base 0) (< off base) (> off (- (len plan) 64))
            (< vo 0) (< vn 0) (> vo (len plan)) (> vn (- (len plan) vo))) (return -1))
    (slice-sub views plan vo vn)
    (slice-sub op plan off 64)
    (if (= (call-leaf ampk_mtl_e5_prep_op_meta meta op bounded-command) 0) (return -1))
    (let ((pass i64 (call-leaf ampk_mtl_e3_op_pass1 views memplan bounded-command)))
      (if (= pass 2) (return (call-leaf terminal-packets views memplan tensors op bounded-command)))
      (if (or (!= pass 1) (= (call-leaf ampk_mtl_e3_op_pass2 views tensors bounded-command) 0)) (return -1))
      (let ((nspans i64 (field-get MetalCommand nspans bounded-command 0))
            (w i64 (field-get M3OpDesc w_sp bounded-command 0))
            (aux i64 (field-get M3OpDesc aux_sp bounded-command 0)))
        (if (or (and (!= (field-get M3OpDesc w_vid bounded-command 0) 0xffffffff) (>= w nspans))
                (and (!= (field-get M3OpDesc aux_vid bounded-command 0) 0xffffffff) (>= aux nspans))) (return -1))
        (slice-sub packet bounded-command (offsetof MetalCommand first) (sizeof MetalPacket))
        (call-leaf copy-command-args bounded-command (offsetof MetalCommand first) 0)
        (return (call-leaf packet-metadata packet (field-get M3OpDesc pipe bounded-command 0)
                  (field-get M3OpDesc gx bounded-command 0) (field-get M3OpDesc gy bounded-command 0)
                  (field-get M3OpDesc tx bounded-command 0)
                  (if (< w nspans) w 0xffffffff) (if (< aux nspans) aux 0xffffffff)))))))

;; Set up a STEP or argmax command. Return 1 when it needs the GPU, 2 when a fused STEP already left the sampled
;; token behind, or 0 on invalid input. Any STEP drops that token and clears the GPU control block.
;; flags: 1 = run the terminal operation, 2 = a logit mask is set, 4 = standalone argmax, 8 = injected fault.
(def ampk_mtl_command_begin ((plan (slice u8)) (layout (slice u8)) (slab (slice u8 mut)) (command (slice u8 mut))
                             (first i64) (count i64) (pos i64) (rows i64) (log-off i64) (vocab i64) (flags i64)) -> i64
  (if (or (< (len command) (sizeof MetalCommand)) (< (len layout) (sizeof MetalLayout))) (return 0))
  (slice-sub bounded-command command 0 (sizeof MetalCommand))
  (slice-sub bounded-layout layout 0 (sizeof MetalLayout))
  (field-put! MetalCommand status bounded-command 0 0)
  (let ((sample i64 (bit-and flags 4))
        (ctrl i64 (field-get MetalLayout gpu_off bounded-layout 0))
        (publish i64 0))
    (cond
      ((= sample 0) (field-put! MetalCommand cached bounded-command 0 0))
      ((!= (bit-and flags 8) 0) (return 0))
      ((and (!= (field-get MetalCommand cached bounded-command 0) 0) (< (field-get MetalCommand token bounded-command 0) vocab))
       (field-put! MetalCommand status bounded-command 0 2)
       (return 2)))
    (if (or (< ctrl 0) (> ctrl (- (len slab) 64))) (return 0))
    (call-leaf fill-bytes slab ctrl 0 64)
    (if (!= (bit-and flags 8) 0) (return 0))
    (field-put! MetalCommand ctrl_off bounded-command 0 ctrl)
    (field-put! MetalCommand log_off bounded-command 0 log-off)
    (field-put! MetalCommand op_count bounded-command 0 0)
    (field-put! MetalCommand cursor bounded-command 0 0)
    (field-put! MetalCommand ready bounded-command 0 0)
    (field-put! MetalCommand taken bounded-command 0 0)
    (field-put! MetalCommand vocab bounded-command 0 (bit-and vocab 0xffffffff))
    ;; Post-step mode 4 returns the sampled token. Mode 8 caches the argmax fused into a terminal STEP.
    (if (!= sample 0) (set! publish 4)
      (if (and (= (bit-and flags 3) 1) (>= log-off 0)) (set! publish 8)))
    (field-put! MetalCommand post_flags bounded-command 0 publish)
    (field-put! MetalCommand argmax bounded-command 0 publish)
    (if (= sample 0)
      (if (= (call-leaf schedule-init plan bounded-layout bounded-command first count pos rows (bit-and flags 1) log-off) 0) (return 0)))
    (field-put! MetalCommand status bounded-command 0 1)
    (return 1)))

;; Pack the fused or standalone argmax dispatch in the same format as STEP.
(def- schedule-argmax ((command (slice u8 mut))) -> i64
  (slice-sub bounded-command command 0 (sizeof MetalCommand))
  (let ((log-off i64 (field-get MetalCommand log_off bounded-command 0)))
    (if (< log-off 0) (return -1))
    (slice-sub packet bounded-command (offsetof MetalCommand first) (sizeof MetalPacket))
    (let ((tx i64 (call-leaf ampk_mtl_e5_encode_argmax_args packet (field-get MetalCommand ctrl_off bounded-command 0) log-off
                    (field-get MetalCommand vocab bounded-command 0) (field-get MetalCommand max_threads bounded-command 0))))
      (return (call-leaf packet-metadata packet 10 1 1 tx 0xffffffff 0xffffffff)))))

;; Return the 1-based index of the next packet in the command, 0 when all are encoded, or -1 on invalid input.
(def ampk_mtl_command_next
  ((plan (slice u8)) (memplan (slice u8)) (tensors (slice u8)) (meta (slice u8)) (command (slice u8 mut))) -> i64
  (if (< (len command) (sizeof MetalCommand)) (return -1))
  (slice-sub bounded-command command 0 (sizeof MetalCommand))
  (let ((taken i64 (field-get MetalCommand taken bounded-command 0)) (ready i64 (field-get MetalCommand ready bounded-command 0))
        (idx i64 (field-get MetalCommand cursor bounded-command 0)) (count i64 (field-get MetalCommand op_count bounded-command 0)))
    (if (< taken ready)
      (progn (field-put! MetalCommand taken bounded-command 0 (bit-and (+ taken 1) 3)) (return (+ taken 1))))
    (set! ready 0)
    (while (and (= ready 0) (< idx count))
      (set! ready (call-leaf schedule-op plan memplan tensors meta bounded-command idx))
      (set! idx (+ idx 1)))
    (field-put! MetalCommand cursor bounded-command 0 idx)
    (if (and (= ready 0) (!= (field-get MetalCommand argmax bounded-command 0) 0))
      (progn
        (field-put! MetalCommand argmax bounded-command 0 0)
        (set! ready (call-leaf schedule-argmax bounded-command))))
    (if (<= ready 0) (return ready))
    (field-put! MetalCommand ready bounded-command 0 (bit-and ready 3))
    (field-put! MetalCommand taken bounded-command 0 1)
    (return 1)))

;; Account for the footprint, check GPU status, then publish the sampled token or cache the fused one.
;; A command that never started fails here. flags: 1 = the command completed, 2 = both footprints are valid.
(def ampk_mtl_command_end
  ((slab (slice u8)) (command (slice u8 mut)) (step-bytes (ptr u64 mut)) (token (ptr u32 mut))
   (fp0 i64) (fp1 i64) (flags i64)) -> i64
  (if (or (< (len command) (sizeof MetalCommand)) (= (field-get MetalCommand status command 0) 0)
          (ptr-null? step-bytes)) (return 8))
  (slice-sub bounded-command command 0 (sizeof MetalCommand))
  (let* ((publish i64 (field-get MetalCommand post_flags bounded-command 0)) (sample i64 (bit-and publish 4)))
    (if (= (field-get MetalCommand status bounded-command 0) 2) (set! sample 4))
    (if (and (!= sample 0) (ptr-null? token)) (return 8))
    (if (= (field-get MetalCommand status bounded-command 0) 2)
      (progn (ptr-put-u32! token 0 (field-get MetalCommand token bounded-command 0)) (return 0)))
    (let ((ctrl-off i64 (field-get MetalCommand ctrl_off bounded-command 0)))
      (if (or (< ctrl-off 0) (> ctrl-off (- (len slab) 64))) (return 8)))
    (slice-sub ctrl slab (field-get MetalCommand ctrl_off bounded-command 0) 64)
    (slice-sub io bounded-command (offsetof MetalCommand post) (sizeof M5PostIo))
    (field-put! M5PostIo fp0 io 0 fp0)
    (field-put! M5PostIo fp1 io 0 fp1)
    (field-put! M5PostIo step_bytes io 0 (ptr-load-u64 step-bytes 0))
    (field-put! M5PostIo vocab io 0 (field-get MetalCommand vocab bounded-command 0))
    (let ((rc i64 (call-leaf ampk_mtl_e5_post_step ctrl io (bit-or (bit-and flags 3) publish))))
      (ptr-put-u64! step-bytes 0 (field-get M5PostIo step_bytes io 0))
      (if (!= sample 0)
        (if (= rc 0) (ptr-put-u32! token 0 (field-get M5PostIo cached_idx io 0)))
        (progn
          (field-put! MetalCommand cached bounded-command 0 (field-get M5PostIo cached_valid io 0))
          (field-put! MetalCommand token bounded-command 0 (field-get M5PostIo cached_idx io 0))))
      (return rc))))

;; Step the strict qualification generator modulo 2^32.
(def- next-probe-seed ((seed i64)) -> i64
  (return (bit-and (+ (* seed 1664525) 1013904223) 0xffffffff)))

;; Scale the signed high half with binary32 rounding, matching the strict reference vectors.
(def- scaled-probe-seed ((seed i64) (scale f32)) -> f32
  (return (f32* (i64->f32 (- (shr seed 16) 32768)) scale)))

;; GPU qualification. The host runs one dispatch per step and passes the finished step back:
;;   1-7 math probes, 8-25 row kernels, 26-29 KV writes and attention in binary16 then Q8_0,
;;   30-41 subnormal and signed-zero witnesses, 42-46 MATMUL, 47 qualified.
;; The slab, weights and out slices are GPU-visible. x (256 floats) and row (32 floats) are CPU copies. row holds the
;; reference output. x holds the seeded kernel inputs, the final KV key at 64 and value at 96, and the
;; argmax witness result at 0.

;; Return the positive dyadic m / 2^scale with the given sign bit.
(def- dyadic ((m i64) (scale i64) (sign i64)) -> f32
  (let ((z i64 (clz m)))
    (return (bits->f32 (bit-or (shl (bit-and sign 1) 31) (+ (shl (- (- 189 scale) z) 23) (shl m (- z 40))))))))

;; Set n bytes. One shared leaf keeps the expanded loop out of every caller.
(def- fill-bytes ((dst (slice u8 mut)) (off i64) (value i64) (n i64)) -> i64
  (slice-memset! dst off value n)
  (return 1))

;; Share the checked bulk copy loop across packet and qualification callers.
(def- copy-probe-bytes ((dst (slice u8 mut)) (doff i64) (src (slice u8)) (soff i64) (n i64)) -> i64
  (slice-memcpy! dst doff src soff n)
  (return 1))

;; Copy a packet's args between disjoint regions of command storage.
(def- copy-command-args ((command (slice u8 mut)) (dst i64) (src i64)) -> i64
  (slice-memcpy! command dst command src (sizeof M3OpArgs))
  (return 1))

;; Share the checked byte comparison loop across qualification witnesses.
(def- compare-probe-bytes ((a (slice u8)) (ao i64) (b (slice u8)) (bo i64) (n i64)) -> i64
  (return (slice-memcmp a ao b bo n)))

;; Copy n floats from byte memory to CPU floats.
(def- floats-load ((dst (slice f32 mut)) (at-elem i64) (src (slice u8)) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (put-f32! dst (+ at-elem i) (load-f32 src (shl i 2)))
      (set! i (+ i 1))))
  (return 1))

;; Copy n CPU floats to byte memory.
(def- floats-store ((dst (slice u8 mut)) (off i64) (src (slice f32)) (at-elem i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (put-f32! dst (+ off (shl i 2)) (load-f32 src (+ at-elem i)))
      (set! i (+ i 1))))
  (return 1))

;; Copy 32 floats of x into the quantizer's row.
(def- row-load ((row (slice f32 mut)) (x (slice f32)) (at-elem i64)) -> i64
  (let ((i i64 0))
    (while (< i 32)
      (put-f32! row i (load-f32 x (+ at-elem i)))
      (set! i (+ i 1))))
  (return 1))

;; Compare the first n reference floats with the GPU output at slab + 4096, bit for bit.
(def- row-equal ((slab (slice u8)) (row (slice f32)) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (if (!= (f32->bits (load-f32 row i)) (load-u32 slab (+ 4096 (shl i 2)))) (return 0))
      (set! i (+ i 1))))
  (return 1))

;; Quantize 32 or 256 floats and compare the A8 block with the GPU output at slab + 6144.
(def- quant-equal ((slab (slice u8)) (src (slice f32)) (scratch (slice u8 mut))) -> i64
  (let ((size i64 (if (= (len src) 256) 276 36)))
    (if (= (call-leaf quant-store scratch 0 src) 0) (return 0))
    (return (if (= (call-leaf compare-probe-bytes slab 6144 scratch 0 size) 0) 1 0))))

;; Quantize 32 or 256 floats into an A8 block at off.
(def- quant-store ((dst (slice u8 mut)) (off i64) (src (slice f32))) -> i64
  (slice-sub block dst off (if (= (len src) 256) 276 36))
  (return (if (= (call-leaf ampk_scalar_quant src block (len src)) 0) 1 0)))

;; Decode binary16. Every probe value is finite.
(def- half_float ((h i64)) -> f32
  (let ((v i64 (bit-and h 0x7fff)) (sign i64 (shl (bit-and h 0x8000) 16)))
    ;; Scale by 2^112 after moving the fields into place, which also normalizes subnormals exactly.
    (return (bits->f32 (bit-or sign (f32->bits (f32* (bits->f32 (shl v 13)) (bits->f32 0x77800000))))))))

;; Return the signed byte at off.
(def- byte-i8 ((s (slice u8)) (off i64)) -> i64
  (return (sar (shl (at s off) 56) 56)))

;; Compute the Q8_0 dot product for a cached key and the A8 activation.
(def- block-dot ((w (slice u8)) (off i64) (act (slice u8)) (ao i64)) -> f32
  (let ((sum i64 0) (j i64 0))
    (while (< j 32)
      (set! sum (+ sum (* (call-leaf byte-i8 w (+ off (+ 2 j))) (call-leaf byte-i8 act (+ ao (+ 4 j))))))
      (set! j (+ j 1)))
    (return (f32+ (f32* (i64->f32 sum)
                      (f32* (call-leaf half_float (load-u16 w off)) (call-leaf half_float (load-u16 act ao)))) 0.0))))

;; Reduce x[start..start+n) in the runtime's order: eight interleaved lanes added pairwise.
(def- reduce8 ((x (slice f32)) (start i64) (n i64)) -> f32
  (let ((lane i64 0) (pair f32 0.0) (quad f32 0.0) (half f32 0.0))
    (while (< lane 8)
      (let ((sum f32 0.0) (i i64 lane))
        (while (< i n)
          (set! sum (f32+ sum (f32- (load-f32 x (+ start i)) 0.0)))
          (set! i (+ i 8)))
        ;; Each odd lane closes a pair, each fourth lane a quad and the last lane the total.
        (if (= (bit-and lane 1) 0) (set! pair sum)
          (progn
            (set! pair (f32+ pair sum))
            (if (= (bit-and lane 2) 0) (set! quad pair)
              (progn
                (set! quad (f32+ quad pair))
                (if (= lane 3) (set! half quad)))))))
      (set! lane (+ lane 1)))
    (return (f32+ half quad))))

;; Describe math probe `step`: input table (bits 0-3), shader mode (4-7), element count (8-19) and poisoned output
;; bytes (20-31).
(def- math-spec ((step i64)) -> i64
  (return (cond
    ((= step 1) 0x00000300)
    ((= step 2) 0x01000843)
    ((= step 3) 0x01800674)
    ((= step 4) 0x00000811)
    ((= step 5) 0x00000c22)
    ((= step 6) 0x03001860)
    (t 0x02810080))))

;; Return the offset and packed byte/result counts of a known math fixture.
(def- math-fixture ((mode i64)) -> (values i64 i64)
  (let* ((table i64 (load-u32 (extern-blob metal-data) 4))
         (entry i64 (load-u32 (extern-blob metal-data) (+ table (shl mode 2)))))
    (return (values (+ table (bit-and entry 65535)) (shr entry 16)))))

;; Fill the requested math probe input, leaving the rest of the caller's buffer intact.
(def- fill-math-fixture ((out (slice u8 mut)) (mode i64)) -> i64
  (let-mv ((off i64) (counts i64)) (call-leaf math-fixture mode)
    (let ((n i64 (bit-and counts 255)))
      (if (< (len out) n) (return 0))
      (call-leaf copy-probe-bytes out 0 (extern-blob metal-data) off n)
      (return (shr counts 8)))))

;; Check the mode range before indexing the standard math inputs.
(def ampk_mtl_e4_fill_math_probe ((out (slice u8 mut)) (mode i64)) -> i64
  (if (u> mode 4) (return 0))
  (return (call-leaf fill-math-fixture out mode)))

;; Fill the FTZ profile's five-tuple probe input.
(def ampk_mtl_e11_ftz_p5 ((out (slice u8 mut))) -> i64
  (return (call-leaf fill-math-fixture out 5)))

;; Compare one exact math output against its reference row.
(def- verify-math-fixture ((out (slice u8)) (row i64)) -> i64
  (let-mv ((off i64) (counts i64)) (call-leaf math-fixture row)
    (let ((n i64 (bit-and counts 255)))
      (if (< (len out) n) (return 0))
      (return (if (= (call-leaf compare-probe-bytes out 0 (extern-blob metal-data) off n) 0) 1 0)))))

;; Compare the exact contract, subnormal-mode or roundtrip output.
(def ampk_mtl_e4_verify_math_probe ((out (slice u8)) (mode i64)) -> i64
  (let ((row i64 (cond ((= mode 0) 6) ((= mode 3) 7) ((= mode 4) 8) (t -1))))
    (if (< row 0) (return 0))
    (return (call-leaf verify-math-fixture out row))))

;; Prepare math probe `step`: inputs in weights, results in out.
(def- prep-math ((weights (slice u8 mut)) (out (slice u8 mut)) (packet (slice u8 mut))
                 (step i64)) -> i64
  (slice-sub bounded-packet packet 0 (sizeof MetalPacket))
  (let ((spec i64 (call-leaf math-spec step)))
    (cond
      ((= step 6) (call-leaf ampk_mtl_e11_ftz_p5 weights))
      ((= step 7) (call-leaf ampk_mtl_e3_fill_probe_buf weights 0))
      (t (call-leaf ampk_mtl_e4_fill_math_probe weights (bit-and spec 15))))
    (call-leaf fill-bytes out 0 90 (shr spec 20))
    (call-leaf fill-bytes bounded-packet 0 0 (sizeof M3OpArgs))
    (put-u32! bounded-packet 0 (bit-and (shr spec 4) 15))
    (put-u32! bounded-packet 4 (bit-and (shr spec 8) 4095))
    (return (call-leaf packet-metadata bounded-packet 11 1 1 (if (= step 1) 1 32) 0 1))))

;; Check math probe `step`.
(def- check-math ((qe (slice u8)) (weights (slice u8)) (out (slice u8)) (step i64)) -> i64
  (return (cond
    ((= step 1) (call-leaf ampk_mtl_e4_verify_math_probe out 0))
    ((= step 2) (call-leaf ampk_mtl_e4_verify_math_probe out 3))
    ((= step 3) (call-leaf ampk_mtl_e4_verify_math_probe out 4))
    ((<= step 5) (call-leaf verify-math-fixture out (+ step 5)))
    ((= step 6) (call-leaf ampk_mtl_e3_verify_ftz_probe qe out))
    (t (call-leaf ampk_mtl_e3_verify_prims_probe weights out)))))

;; Fill the synthetic weight and activation fixtures. KV mode leaves the gap between its rows intact.
(def ampk_mtl_e3_fill_probe_buf ((out (slice u8 mut)) (mode i64)) -> i64
  (if (not (u< mode 7)) (return 0))
  (let* ((start i64 (load-u32 (extern-blob metal-data) 0))
         (table i64 (load-u32 (extern-blob metal-data) (- start 8)))
         (header i64 (+ table (shl mode 2)))
         (off i64 (+ table (load-u16 (extern-blob metal-data) header)))
         (n i64 (load-u16 (extern-blob metal-data) (+ header 2)))
         (size i64 (if (= mode 6) 384 (if (or (= mode 2) (= mode 3)) 1024 (if (= mode 5) 128 256)))))
    (if (< (len out) size) (return 0))
    (if (= mode 6)
      (call-leaf copy-probe-bytes out 256 (extern-blob metal-data) (+ off 128) 128)
      (if (< n size) (call-leaf fill-bytes out n 0 (- size n))))
    (call-leaf copy-probe-bytes out 0 (extern-blob metal-data) off (if (= mode 6) 128 n)))
  (return 1))

;; Build the inputs shared by the row kernels: 256 floats of x, 32 of y, then affine weights and bias. The strict
;; profile uses pseudorandom values. The FTZ profile uses dyadic values whose intermediate results stay normal.
(def- seed-kernels ((slab (slice u8 mut)) (weights (slice u8 mut)) (x (slice f32 mut)) (ftz i64)) -> i64
  (slice-sub bounded-slab slab 0 32768)
  (slice-sub bounded-weights weights 0 2048)
  (call-leaf fill-bytes bounded-slab 0 0 32768)
  (call-leaf fill-bytes bounded-weights 0 0 2048)
  (call-leaf ampk_mtl_e6_fill_probe_common bounded-weights bounded-slab)
  (let ((seed i64 0x9e3779b9) (i i64 0) (scale f32 (bits->f32 0x3a03126f)))
    (while (< i 288)
      (let ((v f32 0.0))
        (set! seed (call-leaf next-probe-seed seed))
        (cond
          ((= ftz 0) (set! v (call-leaf scaled-probe-seed seed scale)))
          ((< i 256) (set! v (call-leaf dyadic (+ 4 (bit-and i 15)) 4 i)))
          (t (set! v (call-leaf dyadic (+ 5 (bit-and (+ i 3) 15)) 4 (shr i 1)))))
        (if (< i 256) (put-f32! x i v) (put-f32! bounded-slab (+ 512 (shl i 2)) v)))
      (set! i (+ i 1)))
    (set! i 0)
    (while (< i 32)
      (let* ((k i64 (- (bit-and i 7) 4)) (f f32 (i64->f32 i)) (w f32 (bits->f32 (+ 0x3f800000 (shl i 17)))) (b f32 0.0))
        (if (= ftz 0)
          (progn
            (set! w (f32+ (bits->f32 0x3f800000) (f32* f (bits->f32 0x3c23d70a))))
            (set! b (f32+ (bits->f32 0xbdcccccd) (f32* f (bits->f32 0x3ba3d70a)))))
          (if (!= k 0) (set! b (call-leaf dyadic (if (< k 0) (- 0 k) k) 5 (if (< k 0) 1 0)))))
        (put-f32! bounded-weights (shl i 2) w)
        (put-f32! bounded-weights (+ 512 (shl i 2)) b))
      (set! i (+ i 1))))
  (return (call-leaf floats-store bounded-slab 256 x 0 256)))

;; Reconstruct a static dispatch from the first row of its kind and successive field patches.
(def- probe-op ((out (slice u8 mut)) (kind i64) (sub i64)) -> i64
  (if (or (< (len out) 160) (u> kind 8)) (return 0))
  (let* ((first i64 (at (extern-blob metal-data) (+ 48 kind)))
         (limit i64 (at (extern-blob metal-data) (+ 49 kind))))
    (if (not (u< sub (- limit first))) (return 0))
    ;; The ten kind boundaries follow the dictionary length. Each row has a two-byte patch offset.
    (let* ((dict i64 (+ 58 (shl (+ 1 (at (extern-blob metal-data) 57)) 1)))
           (patches i64 (+ dict (shl (at (extern-blob metal-data) 47) 2)))
           (off i64 (+ patches (load-u16 (extern-blob metal-data) (+ 58 (shl first 1)))))
           (end i64 (+ patches (load-u16 (extern-blob metal-data) (+ 60 (shl (+ first sub) 1))))))
      (call-leaf fill-bytes out 0 0 160)
      (while (< off end)
        (put-u32! out (at (extern-blob metal-data) off)
          (load-u32 (extern-blob metal-data) (+ dict (shl (at (extern-blob metal-data) (+ off 1)) 2))))
        (set! off (+ off 2)))))
  (return 1))

(def ampk_mtl_e4_probe_op_a ((out (slice u8 mut)) (kind i64) (sub i64)) -> i64
  (return (call-leaf probe-op out (if (u< kind 5) kind 9) sub)))
(def ampk_mtl_e4_probe_op_b ((out (slice u8 mut)) (kind i64) (sub i64)) -> i64
  (return (call-leaf probe-op out (if (u< kind 5) 9 kind) sub)))

;; Build the packet for one op probe. Kernels bind the weights buffer twice.
(def- op-packet ((packet (slice u8 mut)) (kind i64) (variant i64)) -> i64
  (slice-sub bounded-packet packet 0 (sizeof MetalPacket))
  (if (= (call-leaf probe-op bounded-packet kind variant) 0) (return 0))
  (return (call-leaf packet-metadata bounded-packet (load-u32 bounded-packet 144) (load-u32 bounded-packet 148) 1 (load-u32 bounded-packet 152) 0 0)))

;; Compare a fixed kernel result bit for bit. The packed table is indexed by the profile and probe.
(def- check-reference-row ((slab (slice u8)) (index i64) (ftz i64) (quantized i64)) -> i64
  (let* ((start i64 (load-u32 (extern-blob metal-data) 0))
         (table i64 (load-u32 (extern-blob metal-data) (- start 4)))
         (i i64 (+ (* ftz 15) index))
         (off i64 (+ table (load-u32 (extern-blob metal-data) (+ table (shl i 2)))))
         (slab-off i64 (if (= quantized 0) 4096 6144))
         (n i64 (if (= quantized 0) 128 36)))
    (return (if (= (call-leaf compare-probe-bytes slab slab-off (extern-blob metal-data) off n) 0) 1 0))))

;; Compare the two quantizers to CPU results and the fixed row kernels to their exact witnesses.
(def- check-kernel ((slab (slice u8)) (x (slice f32)) (row (slice f32 mut))
                    (scratch (slice u8 mut)) (step i64) (ftz i64)) -> i64
  (cond
    ((= step 8) (call-leaf row-load row x 0) (return (call-leaf quant-equal slab row scratch)))
    ((= step 9) (return (call-leaf quant-equal slab x scratch)))
    ((= step 25) (return (if (= (load-u32 slab 4) 5) 1 0))))
  (return (call-leaf check-reference-row slab (- step 10) ftz (if (or (= step 13) (= step 22)) 1 0))))

;; Round to binary16, ties to even. KV probe magnitudes are zero or between 2^-14 and 4, so no other case arises.
(def- to-half ((v f32)) -> i64
  (let* ((bits i64 (f32->bits v)) (h i64 (- (bit-and bits 0x7fffffff) 0x38000000)))
    (if (< h 0x800000) (set! h 0))
    (return (bit-or (bit-and (shr bits 16) 0x8000) (shr (+ h (+ 4095 (bit-and (shr h 13) 1))) 13)))))

;; Pack 32 floats of x into a KV row at scratch + 2: 64 bytes of binary16, or a 34-byte Q8_0 block. An A8 block has
;; its sum between the scale and the lanes, so moving the scale over the sum makes the Q8_0 block.
(def- pack-kv ((scratch (slice u8 mut)) (row (slice f32 mut)) (x (slice f32)) (at-elem i64) (q8 i64)) -> i64
  (call-leaf row-load row x at-elem)
  (if (= q8 0)
    (let ((j i64 0))
      (while (< j 32)
        (put-u16! scratch (+ 2 (shl j 1)) (bit-and (call-leaf to-half (load-f32 row j)) 0xffff))
        (set! j (+ j 1)))
      (return 1)))
  (if (= (call-leaf quant-store scratch 0 row) 0) (return 0))
  (put-u16! scratch 2 (load-u16 scratch 0))
  (return 1))

;; Generate the key and value of one position into x and return the next generator seed. The FTZ profile draws
;; its dyadic magnitudes from the position and lane.
(def- fill-kv ((x (slice f32 mut)) (pos i64) (q8 i64) (ftz i64) (seed i64)) -> i64
  (let ((next i64 seed) (i i64 0) (scale f32 (bits->f32 0x38d1b717)) (key f32 0.0) (value f32 0.0))
    (while (< i 32)
      (if (!= ftz 0)
        (progn
          (set! key (call-leaf dyadic (+ 2 (bit-and (+ (+ (* pos 7) (* i 3)) q8) 15)) 5 (+ pos i)))
          (set! value (call-leaf dyadic (+ 2 (bit-and (+ (+ (* pos 5) (* i 11)) 1) 15)) 5 (+ (+ pos i) 1))))
        (progn
          (set! next (call-leaf next-probe-seed next))
          (set! key (call-leaf scaled-probe-seed next scale))
          (set! next (call-leaf next-probe-seed next))
          (set! value (call-leaf scaled-probe-seed next scale))))
      (put-f32! x (+ 64 i) key)
      (put-f32! x (+ 96 i) value)
      (set! i (+ i 1)))
    (return next)))

;; Fill 65 cached positions, then leave the last key and value for the GPU to write.
(def- prep-kv ((slab (slice u8 mut)) (x (slice f32 mut)) (row (slice f32 mut)) (scratch (slice u8 mut)) (q8 i64)
               (ftz i64)) -> i64
  (let ((bytes i64 (if (= q8 0) 64 34)) (seed i64 (if (= q8 0) 0x2468ace0 0x13579bdf)) (p i64 0))
    (while (< p 65)
      (set! seed (call-leaf fill-kv x p q8 ftz seed))
      (let ((side i64 0))
        (while (< side 2)
          (if (= (call-leaf pack-kv scratch row x (+ 64 (shl side 5)) q8) 0) (return 0))
          (call-leaf copy-probe-bytes slab (+ 16384 (* (+ p (* side 66)) bytes)) scratch 2 bytes)
          (set! side (+ side 1))))
      (set! p (+ p 1)))
    (call-leaf fill-kv x 65 q8 ftz seed)
    (call-leaf floats-store slab 8192 x 64 32)
    (return (call-leaf floats-store slab 8448 x 96 32))))

;; Check the key and value rows the GPU wrote at position 65.
(def- check-kv ((slab (slice u8)) (x (slice f32)) (row (slice f32 mut)) (scratch (slice u8 mut)) (q8 i64)) -> i64
  (let ((bytes i64 (if (= q8 0) 64 34)) (side i64 0))
    (while (< side 2)
      (if (= (call-leaf pack-kv scratch row x (+ 64 (shl side 5)) q8) 0) (return 0))
      (if (!= (call-leaf compare-probe-bytes slab (+ 16384 (* (+ 65 (* side 66)) bytes)) scratch 2 bytes) 0) (return 0))
      (set! side (+ side 1)))
    (return 1)))

;; Return the larger operand. A zero maximum is always +0.
(def- max-f32 ((a f32) (b f32)) -> f32
  (if (= (f32-gt a b) 1) (return a))
  (if (= (f32-gt b a) 1) (return b))
  (return (if (= (f32-eq a 0.0) 1) 0.0 a)))

;; Return the scaled dot product of x and one cached key row. Quantized keys use the A8 form of x. Binary16 keys
;; leave their products in row.
(def- key-score ((slab (slice u8)) (off i64) (x (slice f32)) (query (slice u8)) (row (slice f32 mut)) (q8 i64)) -> f32
  (let ((scale f32 (bits->f32 0x3e3504f3)) (j i64 0))
    (if (!= q8 0) (return (f32* (call-leaf block-dot slab off query 0) scale)))
    (while (< j 32)
      (put-f32! row j (f32* (call-leaf half_float (load-u16 slab (+ off (shl j 1)))) (load-f32 x j)))
      (set! j (+ j 1)))
    (return (f32* (call-leaf reduce8 row 0 32) scale))))

;; Decode lane d of one cached value row.
(def- value-lane ((slab (slice u8)) (off i64) (d i64) (q8 i64)) -> f32
  (if (= q8 0) (return (call-leaf half_float (load-u16 slab (+ off (shl d 1))))))
  (return (f32* (call-leaf half_float (load-u16 slab off)) (i64->f32 (call-leaf byte-i8 slab (+ off (+ 2 d)))))))

;; Score one tile of up to 64 positions. From x[sums], write the 32 weighted value sums, the maximum score and
;; the sum of exponentials.
(def- attention-tile ((x (slice f32 mut)) (query (slice u8)) (slab (slice u8)) (row (slice f32 mut))
                      (sums i64) (start i64) (n i64) (q8 i64)) -> i64
  (let* ((bytes i64 (if (= q8 0) 64 34)) (key i64 (+ 16384 (* start bytes))) (value i64 (+ key (* 66 bytes)))
         (peak f32 0.0) (j i64 0) (d i64 0))
    (while (< j n)
      (let ((s f32 (call-leaf key-score slab (+ key (* j bytes)) x query row q8)))
        (put-f32! x (+ 32 j) s)
        (set! peak (if (= j 0) s (call-leaf max-f32 peak s))))
      (set! j (+ j 1)))
    (set! j 0)
    (while (< j n)
      (put-f32! x (+ 32 j) (call-leaf ampk_math_e10_expdiff_f32 (load-f32 x (+ 32 j)) peak))
      (set! j (+ j 1)))
    (while (< d 32)
      (let ((sum f32 0.0))
        (set! j 0)
        (while (< j n)
          (set! sum (f32+ sum (f32* (load-f32 x (+ 32 j)) (call-leaf value-lane slab (+ value (* j bytes)) d q8))))
          (set! j (+ j 1)))
        (put-f32! x (+ sums d) sum))
      (set! d (+ d 1)))
    (put-f32! x (+ sums 32) peak)
    (put-f32! x (+ sums 33) (call-leaf reduce8 x 32 n)))
  (return 1))

;; Run causal attention over 66 positions in two tiles, merge them as the runtime does, and check the output row.
(def- check-attention ((slab (slice u8)) (x (slice f32 mut)) (row (slice f32 mut)) (scratch (slice u8 mut))
                       (q8 i64)) -> i64
  (slice-sub query scratch 0 36)
  (call-leaf row-load row x 0)
  (if (and (!= q8 0) (= (call-leaf quant-store scratch 0 row) 0)) (return 0))
  (call-leaf attention-tile x query slab row 96 0 64 q8)
  (call-leaf attention-tile x query slab row 130 64 2 q8)
  (let* ((peak f32 (call-leaf max-f32 (load-f32 x 128) (load-f32 x 162)))
         (a f32 (call-leaf ampk_math_e10_expdiff_f32 (load-f32 x 128) peak))
         (b f32 (call-leaf ampk_math_e10_expdiff_f32 (load-f32 x 162) peak))
         (total f32 (f32+ (f32* (load-f32 x 129) a) (f32* (load-f32 x 163) b))) (d i64 0))
    (while (< d 32)
      (put-f32! row d (f32/ (f32+ (f32* (load-f32 x (+ 96 d)) a) (f32* (load-f32 x (+ 130 d)) b)) total))
      (set! d (+ d 1))))
  (return (call-leaf row-equal slab row 32)))

;; Prepare subnormal argmax case 0-5 and its packet. Keep the bits of the expected index and value in x[0] and x[1].
(def- prep-argmax ((slab (slice u8 mut)) (packet (slice u8 mut)) (x (slice f32 mut)) (case i64)) -> i64
  (local-buf want 16)
  (slice-sub logits slab 4096 256)
  (if (= (call-leaf ampk_mtl_e3_prep_argmax_probe logits want (shr case 1) (bit-and case 1)) 0) (return 0))
  (call-leaf ampk_mtl_e5_encode_argmax_args packet 0 4096 (load-u32 want 4) 32)
  (put-f32! x 0 (load-f32 want 8))
  (put-f32! x 1 (load-f32 want 12))
  (return (call-leaf packet-metadata packet 10 1 1 (load-u32 want 0) 0 0)))

;; Check witness `step`.
(def- check-witness ((qe (slice u8)) (slab (slice u8)) (weights (slice u8)) (x (slice f32)) (step i64)) -> i64
  (slice-sub bounded-slab slab 0 32768)
  (cond
    ((= step 30) (return (if (= (call-leaf compare-probe-bytes bounded-slab 4096 weights 0 128) 0) 1 0)))
    ((= step 31)
     (let ((off i64 6144))
       (while (< off 6180)
         (if (!= (load-u32 bounded-slab off) 0) (return 0))
         (set! off (+ off 4))))
     (return 1))
    ((= step 32) (return (call-leaf ampk_mtl_e7_verify_class1_kv bounded-slab)))
    ((< step 39) (return (if (and (= (load-u32 bounded-slab 4) (f32->bits (load-f32 x 0)))
                                  (= (load-u32 bounded-slab 8) (f32->bits (load-f32 x 1)))) 1 0)))
    ((= step 39) (return (call-leaf ampk_mtl_e3_verify_class2_mul qe (load-u32 bounded-slab 4096))))
    ((= step 40) (return (if (= (load-u32 bounded-slab 4096) 0x0a000000) 1 0))))
  (return (call-leaf ampk_mtl_e7_verify_class2_kv bounded-slab)))

;; Fill the MATMUL activations at slab 256 and 292 (A8_32 rows) and 512 (A8_256).
(def- seed-matmul ((slab (slice u8 mut)) (x (slice f32 mut)) (row (slice f32 mut))) -> i64
  (slice-sub input slab 8192 1024)
  (call-leaf ampk_mtl_e7_fill_matmul_xf input 0)
  (call-leaf floats-load x 0 input 256)
  (call-leaf floats-load row 0 input 32)
  (if (or (= (call-leaf quant-store slab 256 row) 0) (= (call-leaf quant-store slab 512 x) 0)) (return 0))
  (call-leaf ampk_mtl_e7_fill_matmul_xf input 1)
  (call-leaf floats-load row 0 input 32)
  (return (call-leaf quant-store slab 292 row)))

;; The fixed MATMUL inputs have identical CPU witnesses in both profiles.
(def- check-matmul ((slab (slice u8)) (step i64)) -> i64
  (let ((table i64 (- (load-u32 (extern-blob metal-data) 0) 120)))
    (if (>= step 44)
      (return (if (= (call-leaf compare-probe-bytes slab 4096 (extern-blob metal-data)
                                (+ table (+ 64 (shl (- step 44) 4))) 16) 0) 1 0)))
    (let ((i i64 0) (n i64 (if (= step 42) 4 8)))
      (while (< i n)
        (let ((off i64 (+ table (shl i 3))) (got i64 (load-u32 slab (+ 4096 (shl i 2)))))
          (if (or (u< got (load-u32 (extern-blob metal-data) off))
                  (u< (load-u32 (extern-blob metal-data) (+ off 4)) got)) (return 0)))
        (set! i (+ i 1)))))
  (return 1))

;; Check finished dispatch `step`. The kernels report bounds and finiteness faults in the control block.
(def- check-step ((qe (slice u8)) (slab (slice u8)) (weights (slice u8)) (out (slice u8)) (x (slice f32 mut))
                  (row (slice f32 mut)) (scratch (slice u8 mut)) (step i64) (ftz i64)) -> i64
  (slice-sub bounded-slab slab 0 32768)
  (if (!= (load-u32 bounded-slab 0) 0) (return 0))
  (cond
    ((< step 8) (return (call-leaf check-math qe weights out step)))
    ((< step 26) (return (call-leaf check-kernel bounded-slab x row scratch step ftz)))
    ((>= step 42) (return (call-leaf check-matmul bounded-slab step)))
    ((>= step 30) (return (call-leaf check-witness qe bounded-slab weights x step))))
  (let ((q8 i64 (shr (- step 26) 1)))
    (return (if (= (bit-and step 1) 0) (call-leaf check-kv bounded-slab x row scratch q8)
              (call-leaf check-attention bounded-slab x row scratch q8)))))

;; Prepare the inputs for a static dispatch. Adjacent probes reuse the same fixture buffers.
(def- prep-probe-inputs
  ((slab (slice u8 mut)) (weights (slice u8 mut)) (x (slice f32 mut)) (row (slice f32 mut))
   (scratch (slice u8 mut)) (step i64) (ftz i64)) -> i64
  (slice-sub bounded-slab slab 0 32768)
  (cond
    ((or (= step 12) (and (>= step 23) (<= step 25)))
     (call-leaf floats-store bounded-slab 4096 x 0 32)
     (if (= step 25)
       (progn (put-u32! bounded-slab 4116 0x42c80000) (put-u32! bounded-slab 4172 0x42c80000))))
    ((or (= step 26) (= step 28)) (return (call-leaf prep-kv bounded-slab x row scratch (shr (- step 26) 1) ftz)))
    ((= step 30)
     (call-leaf ampk_mtl_e3_fill_probe_buf weights 5)
     (put-u32! bounded-slab 128 0))
    ((= step 31)
     (slice-sub input bounded-slab 256 128)
     (call-leaf ampk_mtl_e3_fill_probe_buf input 5)
     (call-leaf fill-bytes bounded-slab 6144 0xaa 36))
    ((= step 32)
     (slice-sub input bounded-slab 8192 384)
     (call-leaf ampk_mtl_e3_fill_probe_buf input 6))
    ((and (>= step 39) (<= step 41)) (return (call-leaf ampk_mtl_e7_prep_class2 bounded-slab weights (- step 39))))
    ((>= step 42)
     (if (and (= step 42) (= (call-leaf seed-matmul bounded-slab x row) 0)) (return 0))
     (if (!= step 43) (call-leaf ampk_mtl_e3_fill_probe_buf weights (if (= step 42) 4 (- step 43))))))
  (return 1))

;; Check the dispatch that finished (0 to start) and prepare the next one. Return its step, 47 once every
;; result matched, or 0 to reject the device. state holds the packet, then 276 bytes for a quantized CPU row.
;; Only the strict profile must keep subnormals (step 2).
(def ampk_mtl_qual_next
  ((qe (slice u8)) (slab (slice u8 mut)) (weights (slice u8 mut)) (out (slice u8 mut))
   (x (slice f32 mut)) (row (slice f32 mut)) (state (slice u8 mut)) (done i64)) -> i64
  (if (or (< (len qe) (sizeof M3QualEnt)) (< (len slab) 32768) (< (len weights) 2048) (< (len out) 256)
          (!= (len x) 256) (!= (len row) 32) (< (len state) 444) (< done 0) (> done 46)) (return 0))
  (slice-sub bounded-qe qe 0 (sizeof M3QualEnt))
  (slice-sub bounded-state state 0 444)
  (slice-sub scratch bounded-state (sizeof MetalPacket) 276)
  (let ((ftz i64 (if (= (field-get M3QualEnt profile bounded-qe 0) 2) 1 0)) (next i64 (+ done 1)))
    (if (and (> done 0) (= (call-leaf check-step bounded-qe slab weights out x row scratch done ftz) 0)) (return 0))
    (if (and (= next 2) (!= (field-get M3QualEnt profile bounded-qe 0) 1)) (set! next 3))
    (if (= next 47) (return next))
    (slice-sub packet bounded-state 0 (sizeof MetalPacket))
    (if (= next 8) (call-leaf seed-kernels slab weights x ftz))
    (call-leaf fill-bytes slab 0 0 64)
    (let ((ok i64 0))
      (cond
        ((< next 8) (set! ok (call-leaf prep-math weights out packet next)))
        ((and (>= next 33) (<= next 38))
         (set! ok (call-leaf prep-argmax slab packet x (- next 33))))
        (t
         (if (= (call-leaf prep-probe-inputs slab weights x row scratch next ftz) 0) (return 0))
         (let ((op i64 (at (extern-blob metal-data) next)))
           (set! ok (call-leaf op-packet packet (shr op 4) (bit-and op 15))))))
      (return (if (= ok 0) 0 next)))))

;; Map an open rejection to its error code (low byte) and message index (next byte). `created` tells whether the
;; rejection came after Metal objects existed.
(def ampk_mtl_init_status ((reason i64) (created i64)) -> i64
  (cond
    ((= reason 0) (return 0))
    ((!= created 0)
     (return
       (cond
         ((= reason 27) 0x203)
         ((= reason 7) 0x303)
         (t 4)))))
  (return
    (cond
      ((= reason 27) 0x103)
      ((= reason 29) 0x404)
      ((= reason 22) 0x504)
      ((= reason 5) 0x604)
      (t 0x704))))
