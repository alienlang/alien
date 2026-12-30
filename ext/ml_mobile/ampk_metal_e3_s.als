;;; Portable footprint leaf of the Metal backend.

(struct-layout M3U16 (v u16))
(struct-layout M3U32 (v u32))
(struct-layout M3U64 (v u64))
;; ampk_metal_qual_entry of runtime/ampk_run_metal_s.als (120 B, LP64) - fields consumed by the probes.
(struct-layout M3QualEnt
  (p0 u64) (p1 u64) (p2 u64) (msl_hash u64) (p4 u64) (allowance u64)
  (profile u32) (fam u32) (p7 u64)
  (idaz u8) (tiny u8) (cdaz u8) (dsgn u8) (fsgn u8) (fp0 u8) (fp1 u8) (fp2 u8)
  (e0 u64) (e1 u64) (e2 u64) (e3 u64) (e4 u64) (e5 u64))
;; ampk_mtl_op_args (144 B) of lib/ml_mobile_mods/metal_gpu_preamble.aln.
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
