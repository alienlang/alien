;;; Portable Metal metadata and qualification leaves.

;; ext/ml_mobile/ampk.h ampk_budget_info (88 B).
(struct-layout MtlBudgetInfo
  (total_bytes u64) (owned_bytes u64) (measured_bytes u64) (cgroup_bytes u64)
  (margin_bytes u64) (slab_bytes u64) (worker_stack_bytes u64) (mapped_weights_bytes u64)
  (eff_ctx u32) (eff_threads u32) (wasm_initial_extent u64) (wasm_retained_bytes u64))
;; ext/ml_mobile/ampk_metal_meta.c mtl_budget_params (24 B).
(struct-layout MtlBudgetParams (allowance u64) (map_w u64) (opt_margin u64))
;; ext/ml_mobile/include/ampk_metal.h ampk_metal_qual_entry (120 B, LP64).
(struct-layout MtlQualEntry
  (device_model_prefix u64) (gpu_family u64) (os_build u64) (msl_hash u64) (compile_opts_tag u64)
  (allowance_bytes u64) (profile u32) (highest_apple_gpu_family u32) (mtl_device_name u64)
  (ftz_input_daz u8) (ftz_tininess_rule u8) (ftz_compare_daz u8) (ftz_daz_sign u8) (ftz_ftz_sign u8)
  (fp0 u8) (fp1 u8) (fp2 u8) (e0 u64) (e1 u64) (e2 u64) (e3 u64) (e4 u64) (e5 u64))
;; ext/ml_mobile/ampk_metal_meta.c mtl_lookup_st (32 B).
(struct-layout MtlLookupSt
  (first_idx i64) (best_idx i64) (best_prof u32) (match_cnt u32) (seen_bits u32) (pad u32))
;; ext/ml_mobile/ampk_metal_meta.c mtl_lim_io (16 B).
(struct-layout MtlLimIo (allowance u64) (map_w u64))

;; C-string matcher (0 call-leaf frames, 0 OOB traps; stops at first NUL):
;; mode 0 = exact ASCII equality, mode 1 = exact match or nonempty extension of a comma-terminated prefix.
(def ampk_mtl_str_op ((a (slice u8)) (b (slice u8)) (mode i64)) -> i64
  (let ((na i64 (len a)) (nb i64 (len b)) (i i64 0) (last i64 0))
    (while (and (< i na) (< i nb))
      (let ((ca i64 (at a i)) (cb i64 (at b i)))
        (if (= ca 0)
          (progn
            (if (= mode 0) (return (if (= cb 0) 1 0)))
            (if (= last 44) (return (if (and (> i 1) (!= cb 0)) 1 0)))
            (return (if (and (> i 0) (= cb 0)) 1 0))))
        (if (!= ca cb) (return 0))
        (set! last ca))
      (set! i (+ i 1)))
    (return 0)))

;; Bounded NUL-terminated C-string copy into dst[0..cap) (dst may be empty; stops at first NUL in src).
(def ampk_mtl_str_copy ((dst (slice u8 mut)) (src (slice u8))) -> i64
  (let ((cap i64 (len dst)) (sn i64 (len src)) (i i64 0))
    (if (<= cap 0) (return 0))
    (while (and (< (+ i 1) cap) (< i sn))
      (let ((c i64 (at src i))) (if (= c 0) (break)) (put! dst i c) (set! i (+ i 1))))
    (put! dst i 0) (return i)))

;; Validate one ampk_metal_qual_entry (120 B, LP64) + non-empty string flags (mask == 7). O(1) prefix check rejects empty dmp or lone comma "," in at most 2 byte reads (stops at NUL).
(def ampk_mtl_entry_valid ((dmp (slice u8)) (e (slice u8)) (mask i64)) -> i64
  (if (or (< (len e) 120) (<= (len dmp) 0) (!= mask 7)) (return 0))
  (let ((c0 i64 (at dmp 0)))
    (if (or (= c0 0) (< (field-get MtlQualEntry highest_apple_gpu_family e 0) 1001)) (return 0))
    (if (= c0 44) (if (or (<= (len dmp) 1) (= (at dmp 1) 0)) (return 0))))
  (let ((prof i64 (field-get MtlQualEntry profile e 0)))
    (if (= prof 1) (return 1))
    (if (!= prof 2) (return 0))
    (let ((idaz i64 (field-get MtlQualEntry ftz_input_daz e 0))
          (tiny i64 (field-get MtlQualEntry ftz_tininess_rule e 0))
          (cdaz i64 (field-get MtlQualEntry ftz_compare_daz e 0))
          (dsgn i64 (field-get MtlQualEntry ftz_daz_sign e 0))
          (fsgn i64 (field-get MtlQualEntry ftz_ftz_sign e 0)))
      (if (or (> idaz 1) (> tiny 2) (> cdaz 1)) (return 0))
      (if (= idaz 0) (if (!= dsgn 0) (return 0)) (if (and (!= dsgn 1) (!= dsgn 2)) (return 0)))
      (if (and (!= fsgn 1) (!= fsgn 2)) (return 0)) (return 1))))

;; Step 4 qualification lookup state update (flags bit 7 == 0) and priority finalization (bit 7 != 0).
;; flags: 1=dev, 2=os, 4=msl, 8=valid, 16=pair_compat, 32=allow_nz, 64=strict_only, 128=finalize. seen_bits: 1=dev, 2=hash_err, 4=no_allow, 8=bad_prof, 16=policy.
(def ampk_mtl_lookup_op ((st (slice u8 mut)) (idx i64) (prof i64) (flags i64)) -> i64
  (if (< (len st) 32) (return 3))
  (let ((seen i64 (field-get MtlLookupSt seen_bits st 0)))
    (if (!= (bit-and flags 128) 0)
      (progn
        (if (!= (bit-and seen 16) 0) (return 28)) (if (!= (bit-and seen 8) 0) (return 29))
        (if (!= (bit-and seen 4) 0) (return 6)) (if (!= (bit-and seen 2) 0) (return 5))
        (if (!= (bit-and seen 1) 0) (return 4)) (return 3)))
    (if (= (bit-and flags 1) 0) (return 0))
    (set! seen (bit-or seen 1))
    (if (= (bit-and flags 2) 0)
      (progn (field-put! MtlLookupSt seen_bits st 0 (bit-and seen 4294967295)) (return 0)))
    (if (= (bit-and flags 4) 0)
      (progn (field-put! MtlLookupSt seen_bits st 0 (bit-and (bit-or seen 2) 4294967295)) (return 0)))
    (if (= (bit-and flags 8) 0)
      (progn (field-put! MtlLookupSt seen_bits st 0 (bit-and (bit-or seen 8) 4294967295)) (return 0)))
    (let ((mc i64 (field-get MtlLookupSt match_cnt st 0)))
      (if (or (>= mc 2) (and (= mc 1) (= (bit-and flags 16) 0))) (return 29))
      (if (= mc 0) (field-put! MtlLookupSt first_idx st 0 idx))
      (field-put! MtlLookupSt match_cnt st 0 (bit-and (+ mc 1) 4294967295)))
    (if (= (bit-and flags 32) 0)
      (progn (field-put! MtlLookupSt seen_bits st 0 (bit-and (bit-or seen 4) 4294967295)) (return 0)))
    (if (and (!= (bit-and flags 64) 0) (!= prof 1))
      (progn (field-put! MtlLookupSt seen_bits st 0 (bit-and (bit-or seen 16) 4294967295)) (return 0)))
    (field-put! MtlLookupSt seen_bits st 0 (bit-and seen 4294967295))
    (let ((bidx i64 (field-get MtlLookupSt best_idx st 0)) (bprof i64 (field-get MtlLookupSt best_prof st 0)))
      (if (or (< bidx 0) (and (= prof 1) (!= bprof 1)))
        (progn (field-put! MtlLookupSt best_idx st 0 idx)
          (field-put! MtlLookupSt best_prof st 0 (bit-and prof 4294967295)))))
    (return 0)))

;; Step 4 Metal budget (B_metal) 48-bit overflow-checked computation (returns 1 ok, 0 overflow).
(def ampk_mtl_prefix_budget ((cpu-bi (slice u8)) (out-bi (slice u8 mut)) (pr (slice u8))) -> i64
  (if (or (< (len cpu-bi) 88) (< (len pr) 24)) (return 0))
  (let* ((tot i64 (field-get MtlBudgetInfo total_bytes cpu-bi 0))
         (meas i64 (field-get MtlBudgetInfo measured_bytes cpu-bi 0))
         (allow i64 (field-get MtlBudgetParams allowance pr 0))
         (map-w i64 (field-get MtlBudgetParams map_w pr 0))
         (opt-m i64 (field-get MtlBudgetParams opt_margin pr 0)) (cap48 i64 281474976710656))
    (if (or (u>= allow cap48) (u>= map-w cap48)) (return 0))
    (let ((extra i64 (+ allow map-w)))
      (if (or (u>= extra cap48) (u>= meas cap48) (u>= tot cap48)) (return 0))
      (let ((m-meas i64 (+ meas extra)) (m-tot i64 (+ tot extra)))
        (if (or (u>= m-meas cap48) (u>= m-tot cap48)) (return 0))
        (if (>= (len out-bi) 88)
          (let* (;; Exact floor(m-tot / 20) over all uint64_t via umulh(m-tot, ceil(2^68 / 20)) >> 4.
                 (q20 i64 (shr (umulh m-tot -3689348814741910323) 4))
                 (m0 i64 (if (u< q20 33554432) 33554432 q20))
                 (mrg i64 (if (u> opt-m m0) opt-m m0)))
            (field-put! MtlBudgetInfo total_bytes out-bi 0 m-tot)
            (field-put! MtlBudgetInfo owned_bytes out-bi 0 (field-get MtlBudgetInfo owned_bytes cpu-bi 0))
            (field-put! MtlBudgetInfo measured_bytes out-bi 0 m-meas)
            (field-put! MtlBudgetInfo cgroup_bytes out-bi 0 m-tot)
            (field-put! MtlBudgetInfo margin_bytes out-bi 0 mrg)
            (field-put! MtlBudgetInfo slab_bytes out-bi 0 (field-get MtlBudgetInfo slab_bytes cpu-bi 0))
            (field-put! MtlBudgetInfo worker_stack_bytes out-bi 0
                        (field-get MtlBudgetInfo worker_stack_bytes cpu-bi 0))
            (field-put! MtlBudgetInfo mapped_weights_bytes out-bi 0
                        (field-get MtlBudgetInfo mapped_weights_bytes cpu-bi 0))
            (put-u64! out-bi 64 (load-u64 cpu-bi 64))
            (field-put! MtlBudgetInfo wasm_initial_extent out-bi 0
                        (field-get MtlBudgetInfo wasm_initial_extent cpu-bi 0))
            (field-put! MtlBudgetInfo wasm_retained_bytes out-bi 0
                        (field-get MtlBudgetInfo wasm_retained_bytes cpu-bi 0))))
        (return 1)))))

;; Decide whether op range [s0, s0+sc) of plan runs on Metal inside env (0 call-leaf frames, 0 OOB traps).
;; Rejects in a fixed order: META (1, 10), op scan (1, 8, 9, 10, 17), then u32 demand and envelope (11..19). Writes the 48-byte demand when dem is present and the scan passed, even if the envelope then rejects.
(def ampk_mtl_plan_gate ((meta (slice u8)) (plan (slice u8)) (tens (slice u8)) (env (slice u8))
                         (dem (slice u8 mut)) (eff i64) (s0 i64) (sc i64) (r4 i64) (r5 i64) (wsz i64)) -> i64
  (if (or (< (len meta) 512) (< (len plan) 16) (< (len tens) 16) (< (len env) 48)) (return 1))
  (if (or (!= (load-u32 meta 0) 1) (u> s0 4294967295) (u> (- sc 1) 65535)) (return 1))
  (let ((hd i64 (load-u32 meta 60)))
    (if (or (> (load-u32 meta 44) 1048576) (= hd 0) (> hd 256) (!= (bit-and hd 15) 0)
            (and (= (load-u32 meta 76) 8) (!= (bit-and hd 31) 0)) (u> eff 1048576))
      (return 10)))
  (let* ((nops i64 (load-u32 plan 4)) (nv i64 (load-u32 plan 8)) (nt i64 (load-u32 tens 0))
         (pcap i64 (load-u32 meta 72)) (voc i64 (load-u32 meta 64)) (u32m i64 4294967295)
         (vbase i64 (+ 16 (shl (load-u32 plan 0) 4))) (obase i64 (+ vbase (shl nv 5)))
         (disp i64 0) (bind i64 0) (mgx i64 1) (idx i64 s0))
    (if (or (> (+ s0 sc) nops) (< (len plan) (+ obase (shl nops 6))) (< (len tens) (+ 16 (shl nt 6))))
      (return 1))
    (while (< idx (+ s0 sc))
      (let ((o i64 (+ obase (shl idx 6))))
        (if (or (< o 0) (> (+ o 40) (len plan))) (return 1))
        (let* ((op i64 (load-u16 plan o)) (fl i64 (load-u16 plan (+ o 2)))
               (i0 i64 (load-u32 plan (+ o 32))) (gx i64 pcap) (nb i64 2))
          (set! disp (+ disp 1))
          (cond
            ((or (= op 1) (= op 17)) (set! nb 3))
            ((or (= op 2) (= op 3))
             (if (> i0 1048576) (return 10))
             (set! nb (if (and (= op 3) (!= (bit-and fl 4) 0)) 4 3)))
            ((= op 4) (set! nb 3) (set! gx (* pcap i0)))
            ((= op 5) (if (> i0 1048576) (return 10)))
            ((or (= op 6) (= op 21))
             (let* ((vid i64 (if (= op 6) (load-u32 plan (+ o 8)) (load-u32 plan (+ o 12))))
                    (vo i64 (+ vbase (shl vid 5))))
               (if (or (>= vid nv) (< vo 0) (> (+ vo 28) (len plan))) (return 1))
               (let* ((tid i64 (bit-and (load-u32 plan vo) 2147483647)) (to i64 (+ 16 (shl tid 6))))
                 (if (or (>= tid nt) (< to 0) (> (+ to 20) (len tens))) (return 1))
                 (let ((dt i64 (load-u16 tens (+ to 4))))
                   (if (or (> dt 31) (= (bit-and 20740 (shl 1 dt)) 0)) (return 9))
                   (if (> (load-u32 tens (+ to 16)) 1048576) (return 10))))
               (if (= op 6)
                 (progn (set! nb (if (!= (bit-and fl 4) 0) 4 3))
                   (set! gx (shr (+ (load-u32 plan (+ vo 24)) 15) 4)))
                 (progn (set! disp (+ disp 1)) (set! nb 5) (set! gx (shr (+ voc 15) 4))))))
            ((= op 18) (set! nb 4))
            ((= op 19) (if (!= (bit-and fl 8) 0) (set! nb 4)) (set! gx (* pcap (load-u32 meta 56))))
            ((= op 20)
             (if (!= (load-u32 plan (+ o 36)) 0) (return 8))
             (set! gx (* pcap (load-u32 meta 52))))
            (else (if (or (< op 7) (> op 11)) (return 8))))
          (set! bind (+ bind nb))
          (if (u> gx mgx) (set! mgx gx))))
      (set! idx (+ idx 1)))
    (let ((cap48 i64 281474976710656) (wrapped i64 (+ r5 wsz)) (sp1 i64 (+ (load-u32 tens 4) 1)))
      (if (or (u>= r5 cap48) (u>= wsz cap48) (u>= wrapped cap48)) (return 17))
      (if (>= (len dem) 48)
        (progn
          (put-u32! dem 0 (bit-and pcap u32m))
          (put-u32! dem 4 (bit-and disp u32m)) (put-u32! dem 8 (bit-and bind u32m))
          (put-u32! dem 12 (bit-and (if (u> mgx u32m) u32m mgx) u32m))
          (put-u64! dem 16 r4) (put-u64! dem 24 (bit-and sp1 u32m)) (put-u64! dem 32 wrapped)
          (put-u32! dem 40 12) (put-u32! dem 44 (bit-and voc u32m))))
      (if (u> mgx u32m) (return 14))
      (if (> pcap (load-u32 env 0)) (return 11)) (if (> disp (load-u32 env 4)) (return 12))
      (if (> bind (load-u32 env 8)) (return 13)) (if (> mgx (load-u32 env 12)) (return 14))
      (if (u> r4 (load-u64 env 16)) (return 15)) (if (> sp1 (load-u32 env 24)) (return 16))
      (if (u> wrapped (load-u64 env 32)) (return 17)) (if (> 12 (load-u32 env 40)) (return 18))
      (return (if (> voc (load-u32 env 44)) 19 0)))))

;; Step 9 buffer-length & optional allowance-overflow check (shared by Apple + non-Apple init).
;; lio len >= 16 checks 48-bit allowance + map_w overflow and writes sum to lio.allowance;
;; lio len == 0 skips allowance (Apple mtl_check_buffer_limits).
;; Returns 0=ok, 21=slab maxBufferLength, -21=span maxBufferLength, 27=allowance overflow.
(def ampk_mtl_init_check_bufs ((tens (slice u8)) (lio (slice u8 mut)) (r5 i64) (max-buf i64)) -> i64
  (if (< (len tens) 16) (return 21))
  (if (or (= r5 0) (and (!= max-buf 0) (u> r5 max-buf))) (return 21))
  (let* ((nt i64 (load-u32 tens 0)) (ns i64 (load-u32 tens 4)) (sp i64 (+ 16 (shl nt 6))) (i i64 0))
    (if (< (len tens) (+ sp (shl ns 4))) (return -21))
    (while (< i ns)
      (let ((so i64 (+ (+ sp (shl i 4)) 8)))
        (if (or (< so 0) (> (+ so 8) (len tens))) (return -21))
        (let ((ssz i64 (load-u64 tens so)))
          (if (or (= ssz 0) (and (!= max-buf 0) (u> ssz max-buf))) (return -21))))
      (set! i (+ i 1))))
  (if (>= (len lio) 16)
    (let ((allow i64 (field-get MtlLimIo allowance lio 0))
          (map-w i64 (field-get MtlLimIo map_w lio 0)) (cap48 i64 281474976710656))
      (if (or (u>= allow cap48) (u>= map-w cap48) (u>= (+ allow map-w) cap48)) (return 27))
      (field-put! MtlLimIo allowance lio 0 (+ allow map-w))))
  (return 0))
