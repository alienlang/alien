;;; Portable Metal footprint, statistics and argmax leaves.

(struct-layout M3U16 (v u16))
(struct-layout M3U32 (v u32))
(struct-layout M3U64 (v u64))
;; ext/ml_mobile/include/ampk_metal.h ampk_metal_qual_entry (120 B, LP64) - fields consumed by probe/stats.
(struct-layout M3QualEnt
  (p0 u64) (p1 u64) (p2 u64) (msl_hash u64) (p4 u64) (allowance u64)
  (profile u32) (fam u32) (p7 u64)
  (idaz u8) (tiny u8) (cdaz u8) (dsgn u8) (fsgn u8) (fp0 u8) (fp1 u8) (fp2 u8)
  (e0 u64) (e1 u64) (e2 u64) (e3 u64) (e4 u64) (e5 u64))
;; ext/ml_mobile/include/ampk_metal.h ampk_metal_open_stats (104 B).
(struct-layout M3OpenStats
  (active u32) (profile u32) (reason u32) (obj_c u32) (residual u64) (pad0 u64)
  (g0 u64) (g1 u64) (g2 u64) (g3 u64) (o0 u64) (o1 u64) (o2 u64) (o3 u64) (allowance u64))
;; ext/ml_mobile/include/ampk_metal_abi.h ampk_mtl_op_args (144 B).
(struct-layout M3OpArgs
  (status_off u64) (in0_off u64) (in1_off u64) (out_off u64)
  (wq_off u64) (ws_off u64) (aux_off u64) (kv_base_off u64)
  (kv_side_stride u64) (kv_head_stride u64)
  (in0_stride u32) (in1_stride u32) (out_stride u32) (op u32)
  (flags u32) (n_rows u32) (pos u32) (dim0 u32)
  (dim1 u32) (dim2 u32) (dt u32) (layout u32)
  (kv_row_bytes u32) (f0_bits u32) (pad0 u32) (pad1 u32))
;; Dispatch bridge block for ampk_mtl_e3_op_pass1 / pass2 (328 B: M3OpArgs@0..144, meta@144..232,
;; dispatch outputs@232..264, raw 64-byte PLAN op record@264..328).
(struct-layout M3OpDesc
  (a0 u64) (a1 u64) (a2 u64) (a3 u64) (a4 u64) (a5 u64) (a6 u64) (a7 u64) (a8 u64) (a9 u64)
  (a10 u64) (a11 u64) (a12 u64) (a13 u64) (a14 u64) (a15 u64) (a16 u64) (a17 u64)
  ;; Model layout & runtime params at offsets 144..232:
  (r2_off u64) (r3_off u64) (r0_gpu_off u64) (kv_layer_stride u64)
  (kv_side_stride u64) (kv_head_stride u64) (kv_row_bytes u32) (emb u32)
  (heads u32) (kvh u32) (hd u32) (rope_mode u32) (kv_fmt u32) (pos u32) (n_rows u32) (pad_m u32)
  ;; Outputs at offsets 232..264:
  (pipe u32) (gx u32) (gy u32) (tx u32) (w_sp u32) (aux_sp u32) (w_vid u32) (aux_vid u32)
  ;; Raw 64-byte PLAN op record at offsets 264..328:
  (op_code u16) (op_flags u16) (op_pad u32)
  (v0 u32) (v1 u32) (v2 u32) (v3 u32) (v4 u32) (v5 u32)
  (i0 u32) (i1 u32) (ip2 u64) (ip3 u64) (f0_bits u32) (op_end u32))
;; View entry (32 B) and memplan buffer entry (32 B).
(struct-layout M3View (target u32) (pad0 u32) (off u64) (stride u32) (pad1 u32) (rows u32) (pad2 u32))
(struct-layout M3BufEnt (pad0 u64) (off u64) (p1 u64) (p2 u64))
;; Post-step validation & footprint HWM block for ampk_mtl_e5_post_step (40 B).
(struct-layout M5PostIo
  (fp0 u64) (fp1 u64) (step_bytes u64)
  (vocab u32) (cached_valid u32) (cached_idx u32) (pad u32))
;; Wave E6 combined logits resolver & packet builder header (64 B, at offset 288 of io352).
(struct-layout M6LogitsHdr
  (row_off u64) (gpu_off u64) (r4_off u64) (log_off u64)
  (row_str u32) (n u32) (v1_vid u32) (nspans u32)
  (w_sp_out u32) (gx_out u32) (pad0 u64))

;; Footprint over-allowance check (48-bit sum overflow OR fp_after - fp_before > allow + map_w).
;; Returns 1 if over limit or overflowed, 0 if within allowance.
(def ampk_mtl_e3_fp_over_limit ((allow i64) (map-w i64) (fp-before i64) (fp-after i64)) -> i64
  (let ((lim i64 (+ allow map-w)))
    (if (u> (bit-or (bit-or allow map-w) lim) 281474976710655) (return 1))
    (return (if (and (u> fp-after fp-before) (u> (- fp-after fp-before) lim)) 1 0))))

;; Zero ampk_metal_open_stats (104 B) and populate its scalar fields from register arguments.
(def ampk_mtl_e3_fill_stats_hdr ((st (slice u8 mut)) (qe (slice u8)) (active0 i64) (reason0 i64)
                                 (objc0 i64) (res i64)) -> i64
  (if (< (len st) 104) (return 0))
  (let ((i i64 0))
    (while (u<= i 96)
      (put-u64! st i 0)
      (set! i (+ i 8))))
  (let ((active i64 (bit-and active0 4294967295)) (reason i64 (bit-and reason0 4294967295))
        (objc i64 (bit-and objc0 4294967295)))
    (field-put! M3OpenStats active st 0 active)
    (if (and (!= active 0) (>= (len qe) 120))
      (field-put! M3OpenStats profile st 0 (field-get M3QualEnt profile qe 0)))
    (field-put! M3OpenStats reason st 0 reason)
    (field-put! M3OpenStats obj_c st 0 objc)
    (field-put! M3OpenStats residual st 0 res)
    (if (>= (len qe) 120) (field-put! M3OpenStats allowance st 0 (field-get M3QualEnt allowance qe 0)))
    (return 1)))

;; Return integer-only argmax as index | (bits << 32), with -0 equal to +0 and -1/-2 for bad/nonfinite input.
(def ampk_mtl_e3_argmax_f32_bits ((logits (slice u8)) (vocab i64)) -> i64
  (if (or (<= vocab 0) (> vocab 134217728) (< (len logits) (shl vocab 2))) (return -1))
  (let ((bk i64 0) (bv i64 0) (bi i64 0) (i i64 0) (off i64 0))
    (while (and (< i vocab) (>= off 0) (< off 536870912) (<= (+ off 4) (len logits)))
      (let ((u i64 (load-u32 logits off)))
        (if (= (bit-and u 2139095040) 2139095040) (return -2))
        (let ((c i64 (if (= u 2147483648) 0 u)))
          (let ((k i64 (bit-xor c (if (!= (bit-and c 2147483648) 0) 4294967295 2147483648))))
            (if (> k bk) (progn (set! bk k) (set! bv u) (set! bi i))))))
      (set! i (+ i 1))
      (set! off (+ off 4)))
    (return (bit-or bi (shl bv 32)))))
