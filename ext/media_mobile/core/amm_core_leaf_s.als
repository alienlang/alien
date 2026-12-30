;;; Alien Mobile Media Typed Alien-S zero-GC native leaf module (`ext/media_mobile/core/amm_core_leaf_s.als`).
;;; Compiled via `build/alien --alien-s --hidden --caps none --allow-extern-c --verify-ir --out-obj` (-O2 or -Os) for x86-64/AArch64
;;; Linux, Android, and Apple Mach-O64 (iOS, iOS Simulator, macOS) with zero GC.
;;; Owns overlap, limits/wire packing, span/encode/NV21 validation, struct init, output contracts, allocator records, requests, the
;;; worker lifecycle and most public functions of amm_core.h. Those are the leaves with default visibility. All others stay hidden.
;;; The object needs three functions: malloc, free and amm_run. amm_core_host_s.als next to it keeps amm_run, whose errors are
;;; thread-local, the pthread worker, and the public functions whose C types can't be declared here.

;; Public C records of amm_core.h. The generated header carries their sizes and offsets, and the suites compare both with the public header.
(struct-layout AmmLimits (struct_size u32) (max_width u32) (max_height u32) (max_pixels u64) (max_bytes u64)
  (max_frames u32) (max_input_bytes u32) (max_output_bytes u32) (auto_orient u8))
(struct-layout AmmImage (struct_size u32) (data u64) (len u64) (width u32) (height u32) (channels u8)
  (pixel_format u32) (orientation u8) (orientation_applied u8) (thumbnail_source u8))
(struct-layout AmmProbe (struct_size u32) (format u32) (width u32) (height u32) (channels u8) (bit_depth u8)
  (interlaced u8) (progressive u8) (orientation u8))
(struct-layout AmmMeta (struct_size u32) (icc_data u64) (icc_len u64) (exif_data u64) (exif_len u64) (xmp_data u64) (xmp_len u64))
;; Contexts of amm_host_alloc and amm_host_alloc_meta. They own the output buffers until publication: one for pixels, or ICC, EXIF and XMP. C knows only their sizes and that the buffers come first.
(struct-layout AmmAllocCtx (buf u64) (len u64))
(struct-layout AmmMetaAllocCtx (buf0 u64) (buf1 u64) (buf2 u64) (len0 u64) (len1 u64) (len2 u64))

;; Return the frozen ABI version (AMM_ABI_VERSION_CURRENT).
(def amm_abi_version () -> u32 (attrs (visibility default)) (return 1))

;; True when a host context root holds an address. Only 0 (none) and 1 (building) are states. Android gives
;; heap addresses a 0xb4 top byte, so a signed comparison would treat a real context as an error.
(def amm_s_context_ready ((root i64)) -> i64 (return (if (or (= root 0) (= root 1)) 0 1)))

;; Return 1 iff unsigned byte spans [a0..a0+alen) and [b0..b0+blen) overlap; 0 on NULL or zero len.
(def amm_s_spans_overlap ((a0 i64) (alen i64) (b0 i64) (blen i64)) -> i64
  (if (or (= a0 0) (= b0 0) (= alen 0) (= blen 0)) (return 0))
  (if (= a0 b0) (return 1))
  (if (u< a0 b0) (return (if (u< (- b0 a0) alen) 1 0)))
  (return (if (u< (- a0 b0) blen) 1 0)))

;; Zero-initialize ABI struct buffer dst[0..len) and write (u32)len to struct_size at offset 0.
(def amm_s_zero_struct ((dst (slice u8 mut))) -> i64
  (let ((n i64 (len dst)))
    (if (or (slice-null? dst) (< n 4) (> n 4096)) (return 0))
    (let ((i i64 0))
      (while (<= (+ i 8) n) (put-u64! dst i 0) (set! i (+ i 8)))
      (while (< i n) (put! dst i 0) (set! i (+ i 1))))
    (put-u32! dst 0 n)
    (return 1)))

;; Copy NUL-terminated C string src into dst[0..len) with guaranteed trailing NUL; returns bytes copied.
(def amm_s_copy_cstr ((dst (slice u8 mut)) (src (ptr u8))) -> i64
  (let ((n i64 (len dst)))
    (if (<= n 0) (return 0))
    (if (ptr-null? src) (progn (put! dst 0 0) (return 0)))
    (let ((lim i64 (- n 1)) (i i64 0))
      (while (< i lim)
        (let ((c i64 (ptr-load-u8 src i)))
          (if (= c 0) (break))
          (put! dst i c)
          (set! i (+ i 1))))
      (put! dst i 0)
      (return i))))

;; Return readable byte span of caller AmmLimits record (0 if NULL, 48 if struct_size==48, else 4). Reads only the size word.
(def amm_s_lim_span ((lim (slice u8))) -> i64
  (if (slice-null? lim) (return 0))
  (return (if (= (field-get AmmLimits struct_size lim 0) (sizeof AmmLimits)) (sizeof AmmLimits) 4)))

;; Populate default AmmLimits into out[0..48); returns 1 on success, 0 if out is too small.
(def amm_s_limits_default ((out (slice u8 mut))) -> i64
  (if (< (len out) (sizeof AmmLimits)) (return 0))
  (let ((i i64 0)) (while (< i 48) (put-u64! out i 0) (set! i (+ i 8))))
  (field-put! AmmLimits struct_size out 0 (sizeof AmmLimits))
  (field-put! AmmLimits max_width out 0 16384)
  (field-put! AmmLimits max_height out 0 16384)
  (field-put! AmmLimits max_pixels out 0 16777216)
  (field-put! AmmLimits max_bytes out 0 67108864)
  (field-put! AmmLimits max_frames out 0 64)
  (field-put! AmmLimits max_input_bytes out 0 67108864)
  (field-put! AmmLimits max_output_bytes out 0 67108864)
  (field-put! AmmLimits auto_orient out 0 1)
  (return 1))

;; Clamp the input budget to the native SDK's hard ceiling.
(def- amm_s_effective_input_cap ((cap i64)) -> i64
  (return (if (u< cap 67108864) cap 67108864)))

;; Validate AmmLimits (or apply defaults when len(lim)==0) and pack 56-byte LE wire buffer. Returns effective input cap min(max_input_bytes, 64 MiB) (>= 1) on success, or 0 on invalid limits.
(def amm_s_load_pack_limits ((lim (slice u8)) (wire (slice u8 mut))) -> i64
  (if (< (len wire) 56) (return 0))
  (let ((llen i64 (len lim)))
    (if (= llen 0)
      (progn
        (put-u64! wire 0 16384)
        (put-u64! wire 8 16384)
        (put-u64! wire 16 16777216)
        (put-u64! wire 24 67108864)
        (put-u64! wire 32 64)
        (put-u64! wire 40 67108864)
        (put-u32! wire 48 1)
        (put-u32! wire 52 67108864)
        (return 67108864)))
    (if (or (!= llen (sizeof AmmLimits)) (!= (field-get AmmLimits struct_size lim 0) (sizeof AmmLimits))) (return 0))
    (let* ((mw i64 (field-get AmmLimits max_width lim 0))
           (mh i64 (field-get AmmLimits max_height lim 0))
           (mp i64 (field-get AmmLimits max_pixels lim 0))
           (mb i64 (field-get AmmLimits max_bytes lim 0))
           (mf i64 (field-get AmmLimits max_frames lim 0))
           (mi i64 (field-get AmmLimits max_input_bytes lim 0))
           (mo i64 (field-get AmmLimits max_output_bytes lim 0))
           (ao i64 (field-get AmmLimits auto_orient lim 0)))
      (if (or (= mw 0) (= mh 0) (= mp 0) (u> mp 1152921504606846975)) (return 0))
      (if (or (= mb 0) (u> mb 1152921504606846975) (= mf 0) (= mi 0) (= mo 0) (> ao 1)) (return 0))
      (put-u64! wire 0 mw)
      (put-u64! wire 8 mh)
      (put-u64! wire 16 mp)
      (put-u64! wire 24 mb)
      (put-u64! wire 32 mf)
      (put-u64! wire 40 mi)
      (put-u32! wire 48 ao)
      (put-u32! wire 52 mo)
      (return (call-leaf amm_s_effective_input_cap mi)))))

;; Validate input span (non-NULL, 1..256 MiB, <= eff_cap). Returns 0=OK, 1=INVALID_ARG, 3=LIMIT_EXCEEDED.
(def amm_s_check_in_span ((in_addr i64) (in_len i64) (eff_cap i64)) -> i64
  (if (or (= in_addr 0) (= in_len 0) (u> in_len 268435456)) (return 1))
  (if (u> in_len eff_cap) (return 3))
  (return 0))

;; Return 1 iff AmmImage output struct is valid (struct_size==48 and data==NULL).
(def amm_s_image_out_valid ((out (slice u8))) -> i64
  (if (< (len out) (sizeof AmmImage)) (return 0))
  (if (or (!= (field-get AmmImage struct_size out 0) (sizeof AmmImage)) (!= (field-get AmmImage data out 0) 0)) (return 0))
  (return 1))

;; Return 1 iff AmmProbe output struct is valid (struct_size==24).
(def amm_s_probe_out_valid ((out (slice u8))) -> i64
  (if (< (len out) (sizeof AmmProbe)) (return 0))
  (if (!= (field-get AmmProbe struct_size out 0) (sizeof AmmProbe)) (return 0))
  (return 1))

;; Return 1 iff AmmMeta output struct is valid (struct_size==56 and all 3 owned pointers NULL).
(def amm_s_meta_out_valid ((out (slice u8))) -> i64
  (if (< (len out) (sizeof AmmMeta)) (return 0))
  (if (or (!= (field-get AmmMeta struct_size out 0) (sizeof AmmMeta)) (!= (field-get AmmMeta icc_data out 0) 0)
          (!= (field-get AmmMeta exif_data out 0) 0) (!= (field-get AmmMeta xmp_data out 0) 0))
    (return 0))
  (return 1))

;; Return 1 iff thumbnail max dimensions lie in 1..65535.
(def amm_s_check_thumb_dims ((max_w i64) (max_h i64)) -> i64
  (if (or (= max_w 0) (= max_h 0) (u> max_w 65535) (u> max_h 65535)) (return 0))
  (return 1))

;; Return 1 iff slot of an allocator context is empty and can take nbytes, at most 256 MiB. AmmAllocCtx has slot 0 and may be empty. AmmMetaAllocCtx has slots 0..2, which are never empty.
(def amm_s_host_alloc_ok ((own (slice u8)) (slot i64) (nbytes i64)) -> i64
  (let ((meta i64 (if (= (len own) (sizeof AmmMetaAllocCtx)) 1 0)))
    (if (or (slice-null? own) (and (= meta 0) (!= (len own) (sizeof AmmAllocCtx)))) (return 0))
    (if (or (< slot 0) (> slot (shl meta 1)) (< nbytes meta) (u> nbytes 268435456)) (return 0))
    (return (if (= (load-u64 own (shl slot 3)) 0) 1 0))))

;; Bytes the host should request for a validated allocator slot, or 0 to refuse it. An empty single output still needs a unique address to free, so it asks for one byte while its recorded length stays 0.
(def amm_s_host_alloc_size ((own (slice u8)) (slot i64) (nbytes i64)) -> i64
  (if (= (call-leaf amm_s_host_alloc_ok own slot nbytes) 0) (return 0))
  (return (if (= nbytes 0) 1 nbytes)))

;; Record a host allocation in its context slot. The slot is checked again, so a failed request or a slot that filled in the meantime stores nothing and the caller frees the block.
(def amm_s_host_alloc_record ((own (slice u8 mut)) (slot i64) (addr i64) (nbytes i64)) -> i64
  (if (or (= addr 0) (= (call-leaf amm_s_host_alloc_ok own slot nbytes) 0)) (return 0))
  (put-u64! own (shl slot 3) addr)
  (put-u64! own (+ (shr (len own) 1) (shl slot 3)) nbytes)
  (return 1))

;; Buffers a command owns at the start of its allocator context: ICC, EXIF and XMP for metadata, one output for everything else.
(def amm_s_owned_slots ((kind i64)) -> i64
  (return (if (= kind 8) 3 1)))

;; Return 1 iff the AmmAllocCtx buffer is non-NULL and matches the meta_wire[20..24) output byte length.
(def amm_s_out_contract_ok ((own (slice u8)) (meta_wire (slice u8))) -> i64
  (if (or (< (len own) (sizeof AmmAllocCtx)) (< (len meta_wire) 24)) (return 0))
  (if (or (= (field-get AmmAllocCtx buf own 0) 0) (!= (load-u32 meta_wire 20) (field-get AmmAllocCtx len own 0))) (return 0))
  (return 1))

;; Return 1 iff all 3 slots of AmmMetaAllocCtx match meta_lens_wire[0..12) expected lengths.
(def amm_s_check_meta_contract ((mctx (slice u8)) (lens_wire (slice u8))) -> i64
  (if (or (< (len mctx) (sizeof AmmMetaAllocCtx)) (< (len lens_wire) 16)) (return 0))
  (let ((i i64 0))
    (while (< i 3)
      (let ((exp i64 (load-u32 lens_wire (shl i 2)))
            (bp i64 (load-u64 mctx (shl i 3)))
            (bl i64 (load-u64 mctx (+ (offsetof AmmMetaAllocCtx len0) (shl i 3)))))
        (if (> exp 0)
          (if (or (= bp 0) (!= bl exp)) (return 0))
          (if (!= bp 0) (return 0))))
      (set! i (+ i 1)))
    (return 1)))

;; Unpack meta_wire[24] into AmmImage fields (width..thumbnail_source); preserves struct_size/data/len.
(def amm_s_unpack_image_meta ((meta_wire (slice u8)) (out (slice u8 mut)) (has_orient i64)) -> i64
  (if (or (< (len meta_wire) 24) (< (len out) (sizeof AmmImage))) (return 0))
  (let ((ori_word i64 (load-u32 meta_wire 16)))
    (field-put! AmmImage width out 0 (load-u32 meta_wire 0))
    (field-put! AmmImage height out 0 (load-u32 meta_wire 4))
    (field-put! AmmImage channels out 0 (bit-and (load-u32 meta_wire 8) 255))
    (field-put! AmmImage pixel_format out 0 (load-u32 meta_wire 12))
    (field-put! AmmImage orientation out 0 (if (!= has_orient 0) (bit-and ori_word 255) 1))
    (field-put! AmmImage orientation_applied out 0 (if (!= has_orient 0) (bit-and (shr ori_word 8) 255) 0))
    (field-put! AmmImage thumbnail_source out 0 (if (!= has_orient 0) (bit-and (shr ori_word 16) 1) 0))
    (return 1)))

;; Unpack probe_wire[32] into AmmProbe fields (format..orientation); preserves struct_size.
(def amm_s_unpack_probe ((probe_wire (slice u8)) (out (slice u8 mut))) -> i64
  (if (or (< (len probe_wire) 32) (< (len out) (sizeof AmmProbe))) (return 0))
  (field-put! AmmProbe format out 0 (load-u32 probe_wire 0))
  (field-put! AmmProbe width out 0 (load-u32 probe_wire 4))
  (field-put! AmmProbe height out 0 (load-u32 probe_wire 8))
  (field-put! AmmProbe channels out 0 (bit-and (load-u32 probe_wire 12) 255))
  (field-put! AmmProbe bit_depth out 0 (bit-and (load-u32 probe_wire 16) 255))
  (field-put! AmmProbe interlaced out 0 (bit-and (load-u32 probe_wire 20) 255))
  (field-put! AmmProbe progressive out 0 (bit-and (load-u32 probe_wire 24) 255))
  (field-put! AmmProbe orientation out 0 (bit-and (load-u32 probe_wire 28) 255))
  (return 1))

;; Verify 3-slot meta contract and unpack AmmMetaAllocCtx + meta_lens_wire[16] into AmmMeta.
(def amm_s_unpack_meta ((mctx (slice u8)) (lens_wire (slice u8)) (out (slice u8 mut))) -> i64
  (if (or (< (len out) (sizeof AmmMeta)) (= (call-leaf amm_s_check_meta_contract mctx lens_wire) 0)) (return 0))
  (let ((i i64 0))
    (while (< i 3)
      (put-u64! out (+ (offsetof AmmMeta icc_data) (shl i 4)) (load-u64 mctx (shl i 3)))
      (put-u64! out (+ (offsetof AmmMeta icc_len) (shl i 4)) (load-u32 lens_wire (shl i 2)))
      (set! i (+ i 1)))
    (return 1)))

;; Validate image decode/region/thumbnail args and pack limits_wire[56]. args[7] = {in_addr, in_len, lim_addr, out_addr, w, h, flags}. Returns 0=OK, 1=overlap, 2=bad limits, 3=bad region dims, 4=bad input span, 5=exceeds max_input_bytes.
(def amm_s_validate_image_op ((args (ptr i64)) (lim (slice u8)) (wire (slice u8 mut))) -> i64
  (if (ptr-null? args) (return 4))
  (let* ((in_addr i64 (ptr-load-i64 args 0))
         (in_len i64 (ptr-load-i64 args 1))
         (lim_addr i64 (ptr-load-i64 args 2))
         (out_addr i64 (ptr-load-i64 args 3))
         (w i64 (ptr-load-i64 args 4))
         (h i64 (ptr-load-i64 args 5))
         (flags i64 (ptr-load-i64 args 6))
         (llen i64 (len lim)))
    (if (!= (call-leaf amm_s_spans_overlap in_addr in_len out_addr 48) 0) (return 1))
    (if (!= (call-leaf amm_s_spans_overlap lim_addr llen out_addr 48) 0) (return 1))
    (let ((cap i64 (call-leaf amm_s_load_pack_limits lim wire)))
      (if (= cap 0) (return 2))
      (if (and (!= (bit-and flags 4) 0) (or (= w 0) (= h 0))) (return 3))
      (let ((sr i64 (call-leaf amm_s_check_in_span in_addr in_len cap)))
        (if (= sr 1) (return 4))
        (if (= sr 3) (return 5))
        (return 0)))))

;; Validate amm_encode arguments in exact C precedence order and pack limits_wire[56].
;; args[11] = {pix_addr, pix_len, w, h, pix_fmt, dst_fmt, quality, lim_addr, out_buf_addr, out_len_addr, profile}.
;; Returns 0=OK, 1=overlap, 2=null out, 3=profile disabled, 4=bad limits, 5=bad dst_fmt,
;; 6=bad pix_fmt, 7=RGBA8 unsupported, 8=bad arg, 9=len/overflow, 10=exceeds limits.
(def amm_s_validate_encode_args ((args (ptr i64)) (lim (slice u8)) (wire (slice u8 mut))) -> i64
  (if (ptr-null? args) (return 8))
  (let* ((pix_addr i64 (ptr-load-i64 args 0))
         (pix_len i64 (ptr-load-i64 args 1))
         (w i64 (ptr-load-i64 args 2))
         (h i64 (ptr-load-i64 args 3))
         (pix_fmt i64 (ptr-load-i64 args 4))
         (dst_fmt i64 (ptr-load-i64 args 5))
         (quality i64 (ptr-load-i64 args 6))
         (lim_addr i64 (ptr-load-i64 args 7))
         (ob_addr i64 (ptr-load-i64 args 8))
         (ol_addr i64 (ptr-load-i64 args 9))
         (profile i64 (ptr-load-i64 args 10))
         (llen i64 (len lim)))
    (if (!= (call-leaf amm_s_spans_overlap ob_addr 8 ol_addr 8) 0) (return 1))
    (if (!= (call-leaf amm_s_spans_overlap pix_addr pix_len ob_addr 8) 0) (return 1))
    (if (!= (call-leaf amm_s_spans_overlap lim_addr llen ob_addr 8) 0) (return 1))
    (if (!= (call-leaf amm_s_spans_overlap pix_addr pix_len ol_addr 8) 0) (return 1))
    (if (!= (call-leaf amm_s_spans_overlap lim_addr llen ol_addr 8) 0) (return 1))
    (if (or (= ob_addr 0) (= ol_addr 0)) (return 2))
    (if (< profile 1) (return 3))
    (if (= (call-leaf amm_s_load_pack_limits lim wire) 0) (return 4))
    (if (or (= dst_fmt 0) (u> dst_fmt 4)) (return 5))
    (let ((bpp i64 0) (max_px i64 0))
      (if (= pix_fmt 1) (progn (set! bpp 1) (set! max_px 268435456)))
      (if (= pix_fmt 2) (progn (set! bpp 3) (set! max_px 89478485)))
      (if (= pix_fmt 3) (progn (set! bpp 4) (set! max_px 67108864)))
      (if (= bpp 0) (return 6))
      (if (and (= pix_fmt 3) (or (= dst_fmt 4) (= dst_fmt 3))) (return 7))
      (if (or (= pix_addr 0) (= w 0) (= h 0) (u> quality 100)) (return 8))
      (if (!= (umulh w h) 0) (return 9))
      (let ((px_prod i64 (* w h)))
        (if (or (u> px_prod max_px) (!= pix_len (* px_prod bpp))) (return 9))
        (let ((bytes i64 (* px_prod bpp)))
          (if (or (u> w (load-u64 wire 0)) (u> h (load-u64 wire 8))
                  (u> px_prod (load-u64 wire 16)) (u> bytes (load-u64 wire 24)))
            (return 10))
          (return 0))))))

;; Validate amm_camera_nv21_grade arguments, strides, NV21 length, out_cap, and overlap.
;; args[12] = {nv21, nv21_len, src_w, src_h, y_stride, uv_stride, dst_w, dst_h, preset, seed, out_rgba, out_cap}.
;; Returns dst_bytes (>= 4) on success, or -1(arg)/-2(stride)/-3(nv21_len)/-4(out_cap)/-5(overlap).
(def amm_s_validate_camera_nv21 ((args (ptr i64))) -> i64
  (if (ptr-null? args) (return -1))
  (let* ((nv21 i64 (ptr-load-i64 args 0))
         (nv21_len i64 (ptr-load-i64 args 1))
         (src_w i64 (ptr-load-i64 args 2))
         (src_h i64 (ptr-load-i64 args 3))
         (y_stride i64 (ptr-load-i64 args 4))
         (uv_stride i64 (ptr-load-i64 args 5))
         (dst_w i64 (ptr-load-i64 args 6))
         (dst_h i64 (ptr-load-i64 args 7))
         (preset i64 (ptr-load-i64 args 8))
         (seed i64 (ptr-load-i64 args 9))
         (out_rgba i64 (ptr-load-i64 args 10))
         (out_cap i64 (ptr-load-i64 args 11)))
    (if (or (= nv21 0) (= out_rgba 0) (= src_w 0) (u> src_w 4096) (= src_h 0) (u> src_h 4096))
      (return -1))
    (if (or (= dst_w 0) (u> dst_w 4096) (= dst_h 0) (u> dst_h 4096) (u> preset 5) (u> seed 2147483647))
      (return -1))
    (let* ((uv_h i64 (shr (+ src_h 1) 1))
           (uv_row i64 (shl (shr (+ src_w 1) 1) 1)))
      (if (or (u< y_stride src_w) (u< uv_stride uv_row) (u> y_stride 67108864) (u> uv_stride 67108864))
        (return -2))
      (let ((need_nv21 i64 (+ (+ (* src_h y_stride) (* (- uv_h 1) uv_stride)) uv_row)))
        (if (or (u> need_nv21 268435456) (!= nv21_len need_nv21)) (return -3))
        (let ((dst_bytes i64 (shl (* dst_w dst_h) 2)))
          (if (or (u> dst_bytes 67108864) (u< out_cap dst_bytes)) (return -4))
          (if (!= (call-leaf amm_s_spans_overlap nv21 nv21_len out_rgba dst_bytes) 0) (return -5))
          (return dst_bytes))))))

;; Classify native FFI return code: returns 0=OK, 1..9=AmmError, or -1=runtime trap.
(def amm_s_classify_raw_rc ((raw_rc i64) (ok i64)) -> i64
  (if (!= ok 0) (return 0))
  (if (and (< raw_rc 0) (>= raw_rc -9)) (return (- 0 raw_rc)))
  (return -1))

;; Pure worker lifecycle. The host calls amm_s_step_fx with its mutex held, stores the new state, performs the named effects and feeds back the next event.
;; State bits: 0-2 phase (0 new, 1 starting, 2 running, 3 draining, 4 stopped), 8 trapped, 16 startup finished, 32 startup succeeded, 64 slot taken, 128 command or stop signal pending, 256 command done.
;; Effect bits: 16-19 wake the condition variables idle, stopped, command and done; 20-23 operation (0 return, 1-4 wait on that variable, 5 spawn, 6 join, 7 run the command, 8 tear the runtime down); 24-27 the event that continues after it; 32 up the result code, which amm_s_outcome describes.
;; Caller events: 1 submit, 2 await the command, 3 shut down, 10 spawn failed, 11 spawned, 12 drain, 13 worker joined, 14 failed worker joined. Worker events: 4 take a command, 5 done, 6 trapped, 7 startup failed, 8 started, 9 latch a trap.
;; The worker raises only 7 or 8 itself. Every later step continues from the one before it until operation 0 ends the thread. The caller adds 1 to the event after operation 7 when the command trapped, and stops after a clean operation 8.

;; Stop for good and wake every waiter with a result: 0 clean, 1 trapped, 3 and 4 failed startups.
(def- amm_s_stopped ((state i64) (code i64)) -> i64
  (return (bit-or (bit-or (bit-and state 504) (+ 4 (shl 3 16))) (shl code 32))))

;; Take the free slot for the calling submitter and wake the worker.
(def- amm_s_dispatch ((state i64)) -> i64
  (return (bit-or state (+ 192 (shl 4 16)))))

;; Once draining, wait for the running command, then signal the worker to stop and join it.
(def- amm_s_drain ((state i64)) -> i64
  (if (!= (bit-and state 64) 0) (return (bit-or state (+ (shl 1 20) (shl 12 24)))))
  (return (bit-or state (+ (+ 128 (shl 4 16)) (+ (shl 6 20) (shl 13 24))))))

;; Run a signaled command, or tear down when none is there: only a drained shutdown signals without a taken slot. Sleep until the signal.
(def- amm_s_take ((state i64)) -> i64
  (if (= (bit-and state 128) 0) (return (bit-or state (+ (shl 3 20) (shl 4 24)))))
  (return (bit-or (- state 128) (if (= (bit-and state 64) 0) (+ (shl 8 20) (shl 9 24)) (+ (shl 7 20) (shl 5 24))))))

;; A finished startup or command goes straight on to the next command. A failed startup and a latched trap end the worker, with no teardown after the former.
(def- amm_s_worker_step ((state i64) (event i64)) -> i64
  (if (= event 4) (return (call-leaf amm_s_take state)))
  (if (= event 5) (return (call-leaf amm_s_take (bit-or state (+ 256 (shl 8 16))))))
  (if (= event 6) (return (call-leaf amm_s_take (bit-or state (+ 264 (shl 8 16))))))
  (if (= event 7) (return (bit-or state (+ 16 (shl 1 16)))))
  (if (= event 8) (return (call-leaf amm_s_take (bit-or state (+ 48 (shl 1 16))))))
  (return (bit-or state (+ 8 (shl 1 16)))))

;; Decide one lifecycle event. Every branch either finishes the event or names the one operation it blocks on.
(def amm_s_step ((state i64) (event i64)) -> i64
  (let ((phase i64 (bit-and state 7)) (trapped i64 (bit-and (shr state 3) 1)))
    (if (= event 1)
      (progn
        (if (!= trapped 0) (return (bit-or state (shl 1 32))))
        (if (>= phase 3) (return (bit-or state (shl 2 32))))
        (if (= phase 0) (return (+ 1 (+ (shl 5 20) (shl 11 24)))))
        (if (or (= phase 1) (!= (bit-and state 64) 0)) (return (bit-or state (+ (shl 1 20) (shl 1 24)))))
        (return (call-leaf amm_s_dispatch state))))
    (if (= event 2)
      (progn
        (if (= (bit-and state 256) 0) (return (bit-or state (+ (shl 4 20) (shl 2 24)))))
        (return (bit-or (bit-and state 191) (shl 1 16)))))
    (if (and (>= event 4) (<= event 9)) (return (call-leaf amm_s_worker_step state event)))
    (if (= event 3)
      (progn
        (if (= phase 0) (return (call-leaf amm_s_stopped state trapped)))
        (if (= phase 1) (return (bit-or state (+ (shl 1 20) (shl 3 24)))))
        (if (= phase 2) (return (call-leaf amm_s_drain (bit-or state (+ 1 (shl 1 16))))))
        (if (= phase 3) (return (bit-or state (+ (shl 2 20) (shl 3 24)))))
        (return (bit-or state (shl trapped 32)))))
    (if (= event 11)
      (progn
        (if (= (bit-and state 16) 0) (return (bit-or state (+ (shl 1 20) (shl 11 24)))))
        (if (= (bit-and state 32) 0) (return (bit-or state (+ (shl 6 20) (shl 14 24)))))
        (return (call-leaf amm_s_dispatch (+ state (+ 1 (shl 1 16)))))))
    (if (= event 10) (return (call-leaf amm_s_stopped (bit-or state 8) 3)))
    (if (= event 14) (return (call-leaf amm_s_stopped (bit-or state 8) 4)))
    (if (= event 12) (return (call-leaf amm_s_drain state)))
    (return (call-leaf amm_s_stopped state trapped))))

;; Decide one lifecycle event and unpack its effects as five little-endian i64 values: the new state, the event that continues, the wake mask, the operation, and the result. The packed encoding stays private to this leaf, so the pthread driver only performs effects.
(def amm_s_step_fx ((state i64) (event i64) (out (slice u8 mut))) -> i64
  (if (or (slice-null? out) (< (len out) 40)) (return 0))
  (let ((fx i64 (call-leaf amm_s_step state event)))
    (put-u64! out 0 (bit-and fx 511))
    (put-u64! out 8 (bit-and (shr fx 24) 15))
    (put-u64! out 16 (bit-and (shr fx 16) 15))
    (put-u64! out 24 (bit-and (shr fx 20) 15))
    (put-u64! out 32 (sar fx 32))
    (return 1)))

;; Validate simple 1-input/1-output op (exif/probe/extract_meta): 0=OK, 1=overlap, 2=invalid span, 3=exceeds cap.
(def amm_s_validate_simple_op ((in_addr i64) (in_len i64) (out_addr i64) (out_sz i64) (eff_cap i64)) -> i64
  (if (!= (call-leaf amm_s_spans_overlap in_addr in_len out_addr out_sz) 0) (return 1))
  (let ((sr i64 (call-leaf amm_s_check_in_span in_addr in_len eff_cap)))
    (if (= sr 1) (return 2))
    (if (= sr 3) (return 3))
    (return 0)))

;; LF-separated diagnostics in validator order. Each row starts with its frozen AmmError digit.
(const-bytes AMM_GATE_ERRORS
  "1amm: out must be non-NULL, initialized, with out->data == NULL
7amm: decode_region disabled in AMM_PROFILE=0 (decode-only)
7amm: decode_thumbnail disabled in AMM_PROFILE=0 (decode-only)
1amm: invalid decode_thumbnail max dimensions
1amm: overlapping image decode arguments
1amm: out_orientation is NULL
7amm: camera grading disabled in AMM_PROFILE=0 (decode-only)
1amm: out must be non-NULL and initialized via amm_probe_init
7amm: probe disabled in AMM_PROFILE=0 (decode-only)
1amm: out must be non-NULL, initialized, with all owned pointers NULL
7amm: extract_meta disabled in AMM_PROFILE=0 (decode-only)
1amm: invalid decode_thumbnail preview option")
(const-bytes AMM_ENCODE_ERRORS
  "1amm: overlapping encode arguments
1amm: out_buf and out_len must be non-NULL
7amm: encode disabled in AMM_PROFILE=0 (decode-only)
1amm: invalid AmmLimits
2amm: unsupported destination container format
1amm: invalid pixel format
1amm: RGBA8 is not supported by JPEG or WebP-VP8
1amm: invalid encode argument
1amm: pixel buffer byte count mismatch or overflow
3amm: image exceeds encode limits")
(const-bytes AMM_IMAGE_ERRORS
  "1amm: overlapping image decode arguments
1amm: invalid AmmLimits
1amm: invalid decode_region dimensions
1amm: invalid input span
3amm: input exceeds effective max_input_bytes")
(const-bytes AMM_CAMERA_ERRORS
  "1amm: invalid camera grade argument
1amm: invalid NV21 stride
1amm: NV21 buffer length invalid
3amm: out_cap for out_rgba is too small
1amm: nv21 and out_rgba must not overlap")
(const-bytes AMM_SIMPLE_ERRORS
  "1amm: overlapping arguments
1amm: invalid input span
3amm: input exceeds 64 MiB limit
1amm: overlapping exif arguments
1amm: invalid input span
3amm: input exceeds 64 MiB exif_orientation limit")
(const-bytes AMM_RUNTIME_ERRORS
  "8amm: runtime is trapped
9amm: runtime is shut down
8amm: worker spawn failed
8amm: alien_lib_init failed
8amm: runtime trap")
(const-bytes AMM_OUTPUT_ERRORS
  "8amm: internal image output length mismatch
8amm: internal encode output length mismatch
8amm: internal extract_meta output length mismatch")

;; Resolve a one-based diagnostic index on the cold path and terminate even a truncated TLS message. Negative AmmError distinguishes failure from a valid span. No string pointers escape the leaf.
;; The digit is masked, not subtracted from 48: with --allow-extern-c the AArch64 verifier must see that no table address is in the result.
(def- amm_s_reject ((err (slice u8 mut)) (rows (slice u8)) (index i64)) -> i64
  (let ((i i64 0) (row i64 1) (n i64 0))
    (while (and (< row index) (< i (len rows)))
      (if (= (at rows i) 10) (set! row (+ row 1)))
      (set! i (+ i 1)))
    (if (or (!= row index) (>= i (len rows))) (return -8))
    (let ((code i64 (- 0 (bit-and (at rows i) 15))))
      (set! i (+ i 1))
      (if (and (not (slice-null? err)) (> (len err) 0))
        (progn
          (while (and (< i (len rows)) (< n (- (len err) 1)) (!= (at rows i) 10))
            (put! err n (at rows i))
            (set! n (+ n 1))
            (set! i (+ i 1)))
          (put! err n 0)))
      (return code))))

;; Only decode, region and thumbnail share the AmmImage output contract.
(def- amm_s_is_image ((kind i64)) -> i64
  (return (if (or (= kind 2) (= kind 7) (= kind 9)) 1 0)))

;; Check output ownership and disabled profiles before reading even the limits size word. In particular, an overlapping image must reject without touching inaccessible limits. Return 0 or an AMM_GATE_ERRORS row.
(def- amm_s_gate ((kind i64) (profile i64) (args (ptr i64)) (out (slice u8))) -> i64
  (if (!= (call-leaf amm_s_is_image kind) 0)
    (progn
      (if (or (slice-null? out) (= (call-leaf amm_s_image_out_valid out) 0)) (return 1))
      (if (and (= kind 7) (< profile 1)) (return 2))
      (if (= kind 9)
        (progn
          (if (< profile 1) (return 3))
          (if (= (call-leaf amm_s_check_thumb_dims (ptr-load-i64 args 4) (ptr-load-i64 args 5)) 0) (return 4))
          (if (u> (ptr-load-i64 args 6) 1) (return 12))))
      (return (if (!= (call-leaf amm_s_spans_overlap (ptr-load-i64 args 0) (ptr-load-i64 args 1) (ptr-load-i64 args 3) 48) 0) 5 0))))
  (if (and (= kind 1) (slice-null? out)) (return 6))
  (if (and (= kind 4) (< profile 1)) (return 7))
  (if (= kind 6)
    (progn
      (if (or (slice-null? out) (= (call-leaf amm_s_probe_out_valid out) 0)) (return 8))
      (if (< profile 1) (return 9))))
  (if (= kind 8)
    (progn
      (if (or (slice-null? out) (= (call-leaf amm_s_meta_out_valid out) 0)) (return 10))
      (if (< profile 1) (return 11))))
  (return 0))

;; Map encode validation indices to the frozen public codes, clearing only disjoint output slots.
(def- amm_s_encode_status ((v i64) (out (slice u8 mut)) (olen (slice u8 mut)) (err (slice u8 mut))) -> i64
  (if (!= v 1)
    (progn
      (if (not (slice-null? out)) (put-u64! out 0 0))
      (if (not (slice-null? olen)) (put-u64! olen 0 0))))
  (if (= v 0) (return 0))
  (return (call-leaf amm_s_reject err AMM_ENCODE_ERRORS v)))

(const-bytes AMM_NEED_PREFIX " (need ")
(const-bytes AMM_HAVE_PREFIX " bytes, have ")

;; Append a literal to a diagnostic once its complete suffix has been bounded.
(def- amm_s_put_error_text ((err (slice u8 mut)) (p i64) (s (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len s))
      (put! err (+ p i) (at s i))
      (set! i (+ i 1)))
    (return (+ p i))))

;; Add the required bytes and active cap to the native diagnostic when the whole suffix fits.
(def- amm_s_reject_need ((err (slice u8 mut)) (rows (slice u8)) (v i64) (need i64) (cap i64)) -> i64
  (let* ((rc i64 (call-leaf amm_s_reject err rows v))
         (last i64 (- (len err) (+ (+ (len AMM_NEED_PREFIX) (len AMM_HAVE_PREFIX)) 26)))
         (p i64 0))
    ;; Reserve 12 bytes per number, the closing parenthesis, and NUL.
    (if (or (slice-null? err) (< last 0)) (return rc))
    (while (and (<= p last) (!= (at err p) 0))
      (set! p (+ p 1)))
    (if (> p last) (return rc))
    (set! p (call-leaf amm_s_put_error_text err p AMM_NEED_PREFIX))
    (set! p (call-leaf amm_s_put_i32 err p need))
    (set! p (call-leaf amm_s_put_error_text err p AMM_HAVE_PREFIX))
    (set! p (call-leaf amm_s_put_i32 err p cap))
    (put! err p 41)
    (put! err (+ p 1) 0)
    (return rc)))

;; Preserve all outputs on overlap. Only plain decode initializes its image before other admission errors.
(def- amm_s_image_status ((kind i64) (v i64) (out (slice u8 mut)) (err (slice u8 mut))
                          (args (ptr i64)) (wire (slice u8))) -> i64
  (if (and (= kind 2) (!= v 1)) (call-leaf amm_s_zero_struct out))
  (if (= v 0) (return 0))
  (if (= v 5)
    (return (call-leaf amm_s_reject_need err AMM_IMAGE_ERRORS v (ptr-load-i64 args 1)
                      (call-leaf amm_s_effective_input_cap (load-u64 wire 40)))))
  (return (call-leaf amm_s_reject err AMM_IMAGE_ERRORS v)))

;; The camera worker receives the exact required extent, independent of caller capacity.
(def- amm_s_camera_status ((v i64) (err (slice u8 mut)) (args (ptr i64))) -> i64
  (if (>= v 0) (return v))
  (if (= v -4)
    (return (call-leaf amm_s_reject_need err AMM_CAMERA_ERRORS 4 (shl (* (ptr-load-i64 args 6) (ptr-load-i64 args 7)) 2)
                      (ptr-load-i64 args 11))))
  (return (call-leaf amm_s_reject err AMM_CAMERA_ERRORS (- 0 v))))

;; The second set of three rows carries EXIF-specific diagnostics for the same validation indices.
(def- amm_s_simple_error ((err (slice u8 mut)) (kind i64) (v i64)) -> i64
  (return (call-leaf amm_s_reject err AMM_SIMPLE_ERRORS (if (= kind 1) (+ 3 v) v))))

;; After gate succeeds, validate the command-specific argument vector and prepare disjoint outputs. Return negative AmmError or the required camera extent (zero for other commands).
(def- amm_s_admit ((kind i64) (args (ptr i64)) (lim (slice u8)) (wire (slice u8 mut))
                   (out (slice u8 mut)) (olen (slice u8 mut)) (err (slice u8 mut))) -> i64
  (if (!= (call-leaf amm_s_is_image kind) 0)
    (return (call-leaf amm_s_image_status kind (call-leaf amm_s_validate_image_op args lim wire) out err args wire)))
  (if (= kind 3)
    (return (call-leaf amm_s_encode_status (call-leaf amm_s_validate_encode_args args lim wire) out olen err)))
  (if (= kind 4) (return (call-leaf amm_s_camera_status (call-leaf amm_s_validate_camera_nv21 args) err args)))
  (let ((v i64 (call-leaf amm_s_validate_simple_op (ptr-load-i64 args 0) (ptr-load-i64 args 1)
                        (ptr-load-i64 args 2) (len out) 67108864)))
    (if (and (= kind 1) (!= v 1)) (put! out 0 1))
    (if (= v 0) (return 0))
    (return (call-leaf amm_s_simple_error err kind v))))

;; Check one public call and pack its limits before it can reach the worker. Return the camera output extent (zero for other commands) or a negative AmmError with its text in err.
(def amm_s_prepare ((kind i64) (profile i64) (args (ptr i64)) (lim (slice u8)) (wire (slice u8 mut))
                    (out (slice u8 mut)) (olen (slice u8 mut)) (err (slice u8 mut))) -> i64
  (let ((row i64 (call-leaf amm_s_gate kind profile args out)))
    (if (!= row 0) (return (call-leaf amm_s_reject err AMM_GATE_ERRORS row)))
    (slice-sub readable lim 0 (call-leaf amm_s_lim_span lim))
    (return (call-leaf amm_s_admit kind args readable wire out olen err))))

;; Validate a native result on the worker before waking its caller. Return an AmmError, or -1 for a trap whose text amm_s_trap_text supplies. A native -8 is not a trap.
(def amm_s_result ((kind i64) (raw i64) (own (slice u8)) (wire (slice u8))) -> i64
  (if (= kind 1) (return (call-leaf amm_s_classify_raw_rc raw (if (and (>= raw 1) (<= raw 8)) 1 0))))
  (if (!= raw 1) (return (call-leaf amm_s_classify_raw_rc raw 0)))
  (if (or (= kind 4) (= kind 6)) (return 0))
  (if (= kind 8) (return (call-leaf amm_s_classify_raw_rc raw (call-leaf amm_s_check_meta_contract own wire))))
  (return (call-leaf amm_s_classify_raw_rc raw (call-leaf amm_s_out_contract_ok own wire))))

;; Turn an amm_s_step result code into an AmmError with its text in err.
(def amm_s_outcome ((code i64) (err (slice u8 mut))) -> i64
  (if (= code 0) (progn (put! err 0 0) (return 0)))
  (return (- 0 (call-leaf amm_s_reject err AMM_RUNTIME_ERRORS code))))

;; Describe a runtime trap with the runtime's own message, or a fixed one when it has none. Return AMM_ERR_TRAPPED.
(def amm_s_trap_text ((err (slice u8 mut)) (msg (ptr u8))) -> i64
  (if (= (call-leaf amm_s_copy_cstr err msg) 0) (call-leaf amm_s_outcome 5 err))
  (return 8))

;; Finish a submission that may never have reached the worker. A lifecycle refusal replaces the result and diagnostic, while a command that ran keeps the worker's result and its diagnostic moves to the caller's thread.
(def amm_s_handback ((why i64) (rc i64) (req_err (ptr u8)) (err (slice u8 mut))) -> i64
  (if (!= why 0) (return (call-leaf amm_s_outcome why err)))
  (call-leaf amm_s_copy_cstr err req_err)
  (return rc))

;; Publish ownership on the submitting thread, rechecking lengths before transferring any pointers. Failed submissions reset image, probe and metadata records; negative status requires host cleanup.
(def amm_s_publish ((kind i64) (rc i64) (raw i64) (own (slice u8)) (wire (slice u8))
                    (out (slice u8 mut)) (olen (slice u8 mut)) (err (slice u8 mut))) -> i64
  (if (= kind 4) (return rc))
  (if (= kind 1) (progn (if (= rc 0) (put! out 0 raw)) (return rc)))
  (if (!= rc 0) (progn (if (!= kind 3) (call-leaf amm_s_zero_struct out)) (return rc)))
  (if (= kind 6) (progn (call-leaf amm_s_unpack_probe wire out) (return 0)))
  (if (= (if (= kind 8) (call-leaf amm_s_unpack_meta own wire out) (call-leaf amm_s_out_contract_ok own wire)) 0)
    (progn
      (if (!= kind 3) (call-leaf amm_s_zero_struct out))
      (return
        (call-leaf amm_s_reject
          err
          AMM_OUTPUT_ERRORS
          (cond
            ((= kind 8) 3)
            ((= kind 3) 2)
            (t 1))))))
  (if (= kind 8) (return 0))
  (if (= kind 3)
    (progn (put-u64! out 0 (field-get AmmAllocCtx buf own 0)) (put-u64! olen 0 (field-get AmmAllocCtx len own 0)) (return 0)))
  (field-put! AmmImage data out 0 (field-get AmmAllocCtx buf own 0))
  (field-put! AmmImage len out 0 (field-get AmmAllocCtx len own 0))
  (call-leaf amm_s_unpack_image_meta wire out (if (= kind 7) 0 1))
  (return 0))

;; Append signed 32-bit decimal integer v into dst at pos (caller guarantees pos+12 <= len(dst)); returns new pos.
(def- amm_s_put_i32 ((dst (slice u8 mut)) (pos i64) (v i64)) -> i64
  (let* ((s i64 (sar (shl v 32) 32))
         (p i64 pos)
         (u i64 s))
    (if (< s 0) (progn (put! dst p 45) (set! p (+ p 1)) (set! u (- 0 s))))
    (if (= u 0) (progn (put! dst p 48) (return (+ p 1))))
    (let ((st i64 p))
      (while (> u 0)
        (let* ((q i64 (shr (* u 3435973837) 35))
               (d i64 (- u (* q 10))))
          (put! dst p (+ 48 d))
          (set! p (+ p 1))
          (set! u q)))
      (let ((l i64 st) (r i64 (- p 1)))
        (while (< l r)
          (let ((tmp i64 (at dst l)))
            (put! dst l (at dst r))
            (put! dst r tmp)
            (set! l (+ l 1))
            (set! r (- r 1)))))
      (return p))))

;; Format "amm: runtime teardown failed (detach=<d>, shutdown=<s>)" into dst[0..len) (requires len >= 80).
(def amm_s_format_teardown_err ((dst (slice u8 mut)) (detach_rc i64) (shut_rc i64)) -> i64
  (if (< (len dst) 80) (return 0))
  (put-u64! dst 0 7959393399191989601)
  (put-u64! dst 8 7018143276816230772)
  (put-u64! dst 16 7018332728125777010)
  (put-u64! dst 24 7306008615090220137)
  (put! dst 32 116)
  (put! dst 33 97)
  (put! dst 34 99)
  (put! dst 35 104)
  (put! dst 36 61)
  (let ((p i64 (call-leaf amm_s_put_i32 dst 37 detach_rc)))
    (put-u64! dst p 8026668483493437484)
    (put! dst (+ p 8) 119)
    (put! dst (+ p 9) 110)
    (put! dst (+ p 10) 61)
    (let ((p2 i64 (call-leaf amm_s_put_i32 dst (+ p 11) shut_rc)))
      (put! dst p2 41)
      (put! dst (+ p2 1) 0)
      (return (+ p2 1)))))

;; Decide what shutdown reports. Failed runtime teardown wins over the lifecycle result, because the worker is gone either way and the teardown codes say why its state isn't clean.
(def amm_s_shutdown_outcome ((why i64) (detach_rc i64) (shut_rc i64) (err (slice u8 mut))) -> i64
  (if (and (= detach_rc 0) (= shut_rc 0)) (return (call-leaf amm_s_outcome why err)))
  (call-leaf amm_s_format_teardown_err err detach_rc shut_rc)
  (return 8))

;; Read endian-aware u16 from TIFF buffer tiff at off (caller verified off+2 <= len(tiff)).
(def- amm_s_tiff_u16 ((tiff (slice u8)) (off i64) (le i64)) -> i64
  (let ((a i64 (at tiff off)) (b i64 (at tiff (+ off 1))))
    (if (!= le 0) (return (bit-or a (shl b 8))))
    (return (bit-or (shl a 8) b))))

;; Read endian-aware u32 from TIFF buffer tiff at off (caller verified off+4 <= len(tiff)).
(def- amm_s_tiff_u32 ((tiff (slice u8)) (off i64) (le i64)) -> i64
  (let ((a i64 (at tiff off)) (b i64 (at tiff (+ off 1)))
        (c i64 (at tiff (+ off 2))) (d i64 (at tiff (+ off 3))))
    (if (!= le 0) (return (bit-or (bit-or a (shl b 8)) (bit-or (shl c 16) (shl d 24)))))
    (return (bit-or (bit-or (shl a 24) (shl b 16)) (bit-or (shl c 8) d)))))

;; Parse EXIF IFD0 orientation (1..8) from normalized TIFF payload matching P15 bounds; defaults to 1.
(def amm_s_tiff_exif_orient ((tiff (slice u8))) -> i64
  (let ((n i64 (len tiff)))
    (if (or (slice-null? tiff) (< n 8)) (return 1))
    (let* ((eff i64 (if (> n 65536) 65536 n))
           (b0 i64 (at tiff 0))
           (b1 i64 (at tiff 1))
           (le i64 (if (and (= b0 73) (= b1 73)) 1 (if (and (= b0 77) (= b1 77)) 0 -1))))
      (if (< le 0) (return 1))
      (if (!= (call-leaf amm_s_tiff_u16 tiff 2 le) 42) (return 1))
      (let ((ifd i64 (call-leaf amm_s_tiff_u32 tiff 4 le)))
        (if (or (< ifd 8) (> ifd (- eff 2))) (return 1))
        (let ((cnt i64 (call-leaf amm_s_tiff_u16 tiff ifd le)))
          (if (or (> cnt 256) (> (+ (+ ifd 6) (* cnt 12)) eff)) (return 1))
          (let ((idx i64 0))
            (while (< idx cnt)
              (let* ((eoff i64 (+ (+ ifd 2) (* idx 12)))
                     (tag i64 (call-leaf amm_s_tiff_u16 tiff eoff le)))
                (if (= tag 274)
                  (let ((typ i64 (call-leaf amm_s_tiff_u16 tiff (+ eoff 2) le))
                        (ecnt i64 (call-leaf amm_s_tiff_u32 tiff (+ eoff 4) le)))
                    (if (and (= typ 3) (= ecnt 1))
                      (let ((val i64 (call-leaf amm_s_tiff_u16 tiff (+ eoff 8) le)))
                        (if (and (>= val 1) (<= val 8)) (return val))))
                    (return 1))))
              (set! idx (+ idx 1)))
            (return 1)))))))

;; Format JNI exception string "amm_error=<0..9>[: <sanitized printable ASCII <= 500B>]" into dst[0..len).
(def amm_s_jni_format_error ((dst (slice u8 mut)) (code i64) (msg (ptr u8))) -> i64
  (let ((n i64 (len dst)))
    (if (< n 16) (return 0))
    (put-u64! dst 0 8030606865273285985)
    (put! dst 8 114)
    (put! dst 9 61)
    (put! dst 10 (+ 48 (if (and (>= code 0) (<= code 9)) code 8)))
    (if (or (ptr-null? msg) (= (ptr-load-u8 msg 0) 0))
      (progn (put! dst 11 0) (return 11)))
    (put! dst 11 58)
    (put! dst 12 32)
    (let* ((avail i64 (- n 14))
           (lim i64 (if (< avail 500) avail 500))
           (i i64 0))
      (while (< i lim)
        (let ((c i64 (ptr-load-u8 msg i)))
          (if (= c 0) (break))
          (put! dst (+ 13 i) (if (and (>= c 32) (<= c 126)) c 63))
          (set! i (+ i 1))))
      (put! dst (+ 13 i) 0)
      (return (+ 13 i)))))

;; Codes and texts for the failures that the Android bridge finds itself. media_jni.aln names rows 11 to 18.
(const-bytes AMM_JNI_ERRORS
  "1amm_jni: invalid region coordinates or dimensions
1amm_jni: invalid thumbnail max dimensions
2amm_jni: unsupported destination container format
1amm_jni: invalid encode dimensions, pixel format, or quality
1amm_jni: invalid input byte array
3amm_jni: input exceeds 64 MiB limit
3amm_jni: output exceeds JVM array limit
8amm_jni: null output buffer with nonzero length
3amm_jni: decoded metadata exceeds signed jint range
3amm_jni: probe dimensions exceed signed jint range
5amm_jni: input allocation failed
5amm_jni: NewByteArray returned NULL
5amm_jni: FindClass([B) returned NULL
5amm_jni: NewObjectArray returned NULL
5amm_jni: copy_out returned NULL
1amm_jni: outMeta6 must have length >= 6
1amm_jni: outMeta7 must have length >= 7
1amm_jni: outProbe8 must have length >= 8")

;; Write one bridge diagnostic, by its row above, to err and return its negative AmmError.
(def amm_s_jni_error ((err (slice u8 mut)) (index i64)) -> i64
  (return (call-leaf amm_s_reject err AMM_JNI_ERRORS index)))

;; Read signed jint i from a jint array.
(def- amm_s_jint ((a (slice u8)) (i i64)) -> i64
  (return (sar (shl (load-u32 a (shl i 2)) 32) 32)))

;; Check the five jint arguments of a region (7), thumbnail (9) or encode (3) call before copying its input. Other kinds take none. Returns 0 or a negative AmmError with its text in err.
(def amm_s_jni_admit ((kind i64) (args (slice u8)) (err (slice u8 mut))) -> i64
  (if (< (len args) 20) (return -1))
  (let ((a i64 (call-leaf amm_s_jint args 0)) (b i64 (call-leaf amm_s_jint args 1)) (c i64 (call-leaf amm_s_jint args 2))
        (d i64 (call-leaf amm_s_jint args 3)) (e i64 (call-leaf amm_s_jint args 4)))
    (if (and (= kind 7) (or (< a 0) (< b 0) (<= c 0) (<= d 0))) (return (call-leaf amm_s_jni_error err 1)))
    (if (and (or (= kind 9) (= kind 10)) (or (<= a 0) (<= b 0) (> a 65535) (> b 65535))) (return (call-leaf amm_s_jni_error err 2)))
    (if (= kind 3)
      (progn
        (if (or (< d 1) (> d 4)) (return (call-leaf amm_s_jni_error err 3)))
        (if (or (< c 1) (> c 3) (<= a 0) (<= b 0) (< e 0) (> e 100)) (return (call-leaf amm_s_jni_error err 4)))))
    (return 0)))

;; JNI result kind in bits 0..1 and the required jint count above it.
(def amm_s_jni_shape ((tag i64)) -> i64
  (return (cond ((= tag 6) 33) ((= tag 3) 2) ((= tag 8) 3) ((= tag 10) 28) (else 24))))

;; Forms the same command vectors as C callers after JNI validation.
(def amm_s_jni_command ((tag i64) (args (slice u8)) (in i64) (n i64) (lim i64)
                        (out i64) (olen i64) (profile i64) (cmd (slice u8 mut))) -> i64
  (if (or (< (len args) 20) (< (len cmd) 88)) (return -1))
  (let ((a i64 (call-leaf amm_s_jint args 0)) (b i64 (call-leaf amm_s_jint args 1))
        (c i64 (call-leaf amm_s_jint args 2)) (d i64 (call-leaf amm_s_jint args 3))
        (e i64 (call-leaf amm_s_jint args 4)))
    (put-u64! cmd 0 in)
    (put-u64! cmd 8 n)
    (if (= tag 3)
      (progn
        (put-u64! cmd 16 a) (put-u64! cmd 24 b) (put-u64! cmd 32 c)
        (put-u64! cmd 40 d) (put-u64! cmd 48 (bit-and e 255))
        (put-u64! cmd 56 lim) (put-u64! cmd 64 out) (put-u64! cmd 72 olen) (put-u64! cmd 80 profile))
      (progn
        (put-u64! cmd 16 (if (or (= tag 6) (= tag 8)) out lim))
        (put-u64! cmd 24 out)
        (put-u64! cmd 32 (if (= tag 7) c a))
        (put-u64! cmd 40 (if (= tag 7) d b))
        (put-u64! cmd 48 (cond ((= tag 7) 4) ((= tag 10) c) (else 0)))
        (put-u64! cmd 56 a) (put-u64! cmd 64 b))))
  (return (if (= tag 10) 9 tag)))

;; Check a Java input array length, with 0 for a null array: 1..64 MiB, else a negative AmmError with its text in err.
(def amm_s_jni_check_in_len ((n i64) (err (slice u8 mut))) -> i64
  (if (<= n 0) (return (call-leaf amm_s_jni_error err 5)))
  (if (> n 67108864) (return (call-leaf amm_s_jni_error err 6)))
  (return 0))

;; Check an output span before NewByteArray: at most INT32_MAX bytes and not NULL with a length. Returns 0 or a negative AmmError with its text in err.
(def amm_s_jni_check_out_span ((src_addr i64) (n i64) (err (slice u8 mut))) -> i64
  (if (u> n 2147483647) (return (call-leaf amm_s_jni_error err 7)))
  (if (and (u> n 0) (= src_addr 0)) (return (call-leaf amm_s_jni_error err 8)))
  (return 0))

;; Pack 6 LE i32 values into out_meta[24]; returns 0 when an AmmImage field does not fit a jint.
(def- amm_s_jni_pack_image ((img (slice u8)) (out_meta (slice u8 mut))) -> i64
  (let ((w i64 (field-get AmmImage width img 0)) (h i64 (field-get AmmImage height img 0)) (pf i64 (field-get AmmImage pixel_format img 0)))
    (if (or (u> w 2147483647) (u> h 2147483647) (u> pf 2147483647)) (return 0))
    (put-u32! out_meta 0 w)
    (put-u32! out_meta 4 h)
    (put-u32! out_meta 8 (field-get AmmImage channels img 0))
    (put-u32! out_meta 12 pf)
    (put-u32! out_meta 16 (field-get AmmImage orientation img 0))
    (put-u32! out_meta 20 (field-get AmmImage orientation_applied img 0))
    (return 1)))

;; Pack 8 LE i32 values into out_probe[32]; returns 0 when an AmmProbe field does not fit a jint.
(def- amm_s_jni_pack_probe ((pr (slice u8)) (out_probe (slice u8 mut))) -> i64
  (let ((fmt i64 (field-get AmmProbe format pr 0)) (w i64 (field-get AmmProbe width pr 0)) (h i64 (field-get AmmProbe height pr 0)))
    (if (or (u> fmt 2147483647) (u> w 2147483647) (u> h 2147483647)) (return 0))
    (put-u32! out_probe 0 fmt)
    (put-u32! out_probe 4 w)
    (put-u32! out_probe 8 h)
    (put-u32! out_probe 12 (field-get AmmProbe channels pr 0))
    (put-u32! out_probe 16 (field-get AmmProbe bit_depth pr 0))
    (put-u32! out_probe 20 (field-get AmmProbe interlaced pr 0))
    (put-u32! out_probe 24 (field-get AmmProbe progressive pr 0))
    (put-u32! out_probe 28 (field-get AmmProbe orientation pr 0))
    (return 1)))

;; Convert an AmmProbe (kind 6) or AmmImage record to the jint fields Java reads. The record must have exactly its ABI size. Returns 0 or a negative AmmError with its text in err.
(def amm_s_jni_pack ((kind i64) (rec (slice u8)) (fields (slice u8 mut)) (err (slice u8 mut))) -> i64
  (if (= kind 6)
    (progn
      (if (or (!= (len rec) (sizeof AmmProbe)) (< (len fields) 32)) (return -1))
      (return (if (!= (call-leaf amm_s_jni_pack_probe rec fields) 0) 0 (call-leaf amm_s_jni_error err 10)))))
  (if (or (!= (len rec) (sizeof AmmImage)) (< (len fields) (if (= kind 10) 28 24))) (return -1))
  (if (= (call-leaf amm_s_jni_pack_image rec fields) 0) (return (call-leaf amm_s_jni_error err 9)))
  (if (= kind 10) (put-u32! fields 24 (field-get AmmImage thumbnail_source rec 0)))
  (return 0))

;;; Host boundary. From here on, leaves take struct pointers from C or call C, which Win64 objects can't do yet. The Win64 parity
;;; suite cuts the file at this line.

;; A submitted command. amm_run owns the heap storage until the worker hands it back, and knows only its size. own is the AmmAllocCtx or
;; AmmMetaAllocCtx of the command. err is not the caller's thread-local text, which may be the input of this command.
(struct-layout AmmRequest (kind i64) (args (ptr i64)) (extent i64) (raw i64) (rc i64) (limits (array u8 56)) (wire (array u8 32))
  (own (array u8 48)) (err (array u8 512)))
;; Bytes of a request, so the host that allocates one can't drift from this layout.
(def amm_s_request_bytes () -> i64 (return (sizeof AmmRequest)))

;; An AmmAllocCtx as bytes, which makes a caller's address a checked slice.
(struct-layout AmmAllocBytes (b (array u8 16)))

(extern-c host-malloc ((n u64)) -> c-ptr "malloc")
(extern-c host-free ((p c-ptr)) -> void "free")
;; Has the worker run one command and publishes its result. Keeps no pointer past its return.
(extern-c host-run ((kind i64) (args (ptr i64)) (lim (ptr AmmLimits)) (out c-ptr) (size i64) (olen (ptr usize mut))) -> i32 "amm_run")

;; View the record of a C caller as words. The narrowest record alignment, that of AmmProbe, allows only 32-bit ones.
(def- amm_s_words ((addr i64)) -> (values (ptr u32 mut) i64) (return (values addr 0)))

;; Zero a public record of size bytes, padding included, and store its size in struct_size. A NULL record is left alone.
(def- amm_s_init_record ((addr i64) (size i64)) -> void
  (if (!= addr 0)
    (let-mv ((w (ptr u32 mut)) (zero i64)) (call-leaf amm_s_words addr)
      (ptr-put-u32! w 0 size)
      (let ((i i64 1))
        (while (< i (sar size 2)) (ptr-put-u32! w i zero) (set! i (+ i 1)))))))

;; Public initializers of the three output records.
(def amm_image_init ((img (ptr AmmImage mut))) -> void (attrs (visibility default))
  (call-leaf amm_s_init_record (ptr-addr img) (sizeof AmmImage)))
(def amm_probe_init ((out (ptr AmmProbe mut))) -> void (attrs (visibility default))
  (call-leaf amm_s_init_record (ptr-addr out) (sizeof AmmProbe)))
(def amm_meta_init ((out (ptr AmmMeta mut))) -> void (attrs (visibility default))
  (call-leaf amm_s_init_record (ptr-addr out) (sizeof AmmMeta)))

;; Allocate nbytes into one slot of an allocator context. NULL when the slot refuses the request or malloc has no memory.
(def amm_s_host_alloc ((own (slice u8 mut)) (slot i64) (nbytes i64)) -> c-ptr
  (let ((want i64 (call-leaf amm_s_host_alloc_size own slot nbytes)))
    (if (= want 0) (return 0))
    (let ((p c-ptr (host-malloc want)))
      (if (and (!= p 0) (= (call-leaf amm_s_host_alloc_record own slot p nbytes) 0))
        (progn (host-free p) (return 0)))
      (return p))))

;; View a single-output context as a slice.
(def- amm_s_host_alloc_one ((ctx (ptr AmmAllocBytes mut)) (nbytes i64)) -> c-ptr
  (field-slice own AmmAllocBytes b ctx)
  (return (call-leaf amm_s_host_alloc own 0 nbytes)))

;; Allocator callback of the engine for every command with one output.
(def amm_host_alloc ((vctx c-ptr) (nbytes i64)) -> c-ptr (attrs (visibility default))
  (if (= vctx 0) (return 0))
  (return (call-leaf amm_s_host_alloc_one (ptr-cast vctx (ptr AmmAllocBytes mut)) nbytes)))

;; Free a block by the address that a record holds. NULL is fine.
(def- amm_s_free ((p c-ptr)) -> void (host-free p))

;; Free whatever a command allocated and will not publish.
(def- amm_s_discard ((kind i64) (own (slice u8))) -> void
  (let ((i i64 0) (n i64 (call-leaf amm_s_owned_slots kind)))
    (while (< i n)
      (call-leaf amm_s_free (load-u64 own (shl i 3)))
      (set! i (+ i 1)))))

;; Check a public call in stack storage that the host owns, before the host allocates anything. The two stack
;; buffers come first, because a stack object may not travel in a stack argument. Admission itself keeps the
;; frozen overlap rules: disjoint encode slots clear, an orientation becomes 1, and an overlapping output is
;; not touched at all.
(def amm_s_admit_host ((args (ptr i64)) (limits (slice u8 mut)) (err (slice u8 mut)) (kind i64) (profile i64)
                       (lim (slice u8)) (out (slice u8 mut)) (olen (slice u8 mut))) -> i64
  (return (call-leaf amm_s_prepare kind profile args lim limits out olen err)))

;; Reset a record whose admitted call never reached the worker, so an allocation failure leaves the same record
;; a worker failure would. Admission already cleared encode slots and set an orientation, while the camera
;; output has no failure contents to promise.
(def amm_s_fail_prepared ((kind i64) (out (slice u8 mut))) -> i64
  (if (or (= kind 1) (= kind 3) (= kind 4)) (return 0))
  (return (call-leaf amm_s_zero_struct out)))

;; Check a public call and fill the request that the worker will read. Returns 0, or a negative AmmError with its text in err.
(def amm_s_open ((kind i64) (profile i64) (args (ptr i64)) (lim (slice u8)) (out (slice u8 mut)) (olen (slice u8 mut))
                 (err (slice u8 mut)) (r (ptr AmmRequest mut))) -> i64
  (field-slice limits AmmRequest limits r)
  (let ((extent i64 (call-leaf amm_s_prepare kind profile args lim limits out olen err)))
    (if (< extent 0) (return extent))
    (field-put! AmmRequest kind r kind)
    (field-put! AmmRequest args r args)
    (field-put! AmmRequest extent r extent)
    (return 0)))

;; View the C string at an address. It never overlaps the text buffer that it is copied to.
(def- amm_s_text ((addr i64)) -> (values (ptr u8) i64) (return (values addr 0)))

;; Call the engine with the vector, the extent and the four buffers of a request.
(def- amm_s_engine ((engine (c-fn ((kind i64) (args u64) (extent i64) (limits c-ptr) (own c-ptr) (wire c-ptr) (err c-ptr) (cap i64)) -> i64))
                    (r (ptr AmmRequest)) (limits c-ptr) (own c-ptr) (wire c-ptr) (err c-ptr)) -> i64
  (return (call-fn-ptr engine (field-get AmmRequest kind r) (ptr-addr (field-get AmmRequest args r)) (field-get AmmRequest extent r)
                       limits own wire err (countof AmmRequest err))))

;; Run a request on the worker: call the engine, check its reply, and free the outputs of a failed command. A NULL engine is the
;; trap that a test injects. Returns 1 when the runtime trapped, with the message of trap_text in the request.
(def amm_s_execute ((r (ptr AmmRequest mut))
                    (engine (c-fn ((kind i64) (args u64) (extent i64) (limits c-ptr) (own c-ptr) (wire c-ptr) (err c-ptr) (cap i64)) -> i64))
                    (trap_text (c-fn () -> (ptr u8)))) -> i64
  (field-slice own AmmRequest own r)
  (field-slice wire AmmRequest wire r)
  (field-slice err AmmRequest err r)
  (let ((kind i64 (field-get AmmRequest kind r)) (at i64 (ptr-addr r)) (raw i64 0))
    (if (not (ptr-null? engine))
      (set! raw (call-leaf amm_s_engine engine r (+ at (offsetof AmmRequest limits)) (+ at (offsetof AmmRequest own))
                           (+ at (offsetof AmmRequest wire)) (+ at (offsetof AmmRequest err)))))
    (field-put! AmmRequest raw r raw)
    (let ((rc i64 (call-leaf amm_s_result kind raw own wire)))
      (if (!= rc 0) (call-leaf amm_s_discard kind own))
      (field-put! AmmRequest rc r (if (< rc 0) 8 rc))
      (if (>= rc 0) (return 0))
      (let-mv ((text (ptr u8)) (_n i64)) (call-leaf amm_s_text (ptr-addr (call-fn-ptr trap_text)))
        (call-leaf amm_s_trap_text err text))
      (return 1))))

;; Finish a request on the submitting thread, where why is the lifecycle's refusal or 0. Returns an AmmError with its text in err,
;; or a negative one after freeing outputs that break their contract, which must trap the runtime.
(def amm_s_close ((why i64) (out (slice u8 mut)) (olen (slice u8 mut)) (err (slice u8 mut)) (r (ptr AmmRequest mut))) -> i64
  (field-slice own AmmRequest own r)
  (field-slice wire AmmRequest wire r)
  (let* ((kind i64 (field-get AmmRequest kind r))
         (rc i64 (field-get AmmRequest rc r)))
    (let-mv ((text (ptr u8)) (_n i64)) (call-leaf amm_s_text (+ (ptr-addr r) (offsetof AmmRequest err)))
      (set! rc (call-leaf amm_s_handback why rc text err)))
    (set! rc (call-leaf amm_s_publish kind rc (field-get AmmRequest raw r) own wire out olen err))
    (if (< rc 0) (call-leaf amm_s_discard kind own))
    (return rc)))

;; Release the blocks that amm_encode, a decode or amm_extract_meta gave to the caller, and reset their record.
(def amm_buffer_free ((buf (ptr u8 mut))) -> void (attrs (visibility default))
  (host-free (ptr-cast buf c-ptr)))
(def amm_image_free ((img (ptr AmmImage mut))) -> void (attrs (visibility default))
  (if (ptr-null? img) (return))
  (call-leaf amm_s_free (field-get AmmImage data img))
  (call-leaf amm_s_init_record (ptr-addr img) (sizeof AmmImage)))
(def amm_meta_free ((m (ptr AmmMeta mut))) -> void (attrs (visibility default))
  (if (ptr-null? m) (return))
  (call-leaf amm_s_free (field-get AmmMeta icc_data m))
  (call-leaf amm_s_free (field-get AmmMeta exif_data m))
  (call-leaf amm_s_free (field-get AmmMeta xmp_data m))
  (call-leaf amm_s_init_record (ptr-addr m) (sizeof AmmMeta)))

;; Submit one of the three commands that read a file into one record of size bytes. Their vector is {in, n, out}.
(def- amm_s_read ((kind i64) (in (ptr u8)) (n i64) (out c-ptr) (size i64)) -> i32
  (alloca-fixed a (array i64 3)
    (ptr-put-i64! a 0 (ptr-addr in))
    (ptr-put-i64! a 1 n)
    (ptr-put-i64! a 2 out)
    (return (host-run kind a 0 out size 0))))
(def amm_exif_orientation ((in (ptr u8)) (n usize) (out (ptr u8 mut))) -> i32 (attrs (visibility default))
  (return (call-leaf amm_s_read 1 in n (ptr-addr out) 1)))
(def amm_probe ((in (ptr u8)) (n usize) (out (ptr AmmProbe mut))) -> i32 (attrs (visibility default))
  (return (call-leaf amm_s_read 6 in n (ptr-addr out) (sizeof AmmProbe))))
(def amm_extract_meta ((in (ptr u8)) (n usize) (out (ptr AmmMeta mut))) -> i32 (attrs (visibility default))
  (return (call-leaf amm_s_read 8 in n (ptr-addr out) (sizeof AmmMeta))))

;; Submit a command with an AmmImage result: {in, n, lim, out, w, h, option, x, y}. The option is 4 for a region (7), which alone
;; reads x and y, and the preview choice for a thumbnail (9). A plain decode (2) leaves everything after out zero.
(def- amm_s_image ((kind i64) (in (ptr u8)) (n i64) (lim (ptr AmmLimits)) (out (ptr AmmImage mut)) (w i64) (h i64) (option i64)
                   (x i64) (y i64)) -> i32
  (alloca-fixed a (array i64 9)
    (ptr-put-i64! a 0 (ptr-addr in))
    (ptr-put-i64! a 1 n)
    (ptr-put-i64! a 2 (ptr-addr lim))
    (ptr-put-i64! a 3 (ptr-addr out))
    (ptr-put-i64! a 4 w)
    (ptr-put-i64! a 5 h)
    (ptr-put-i64! a 6 option)
    (ptr-put-i64! a 7 x)
    (ptr-put-i64! a 8 y)
    (return (host-run kind a lim (ptr-cast out c-ptr) (sizeof AmmImage) 0))))
(def amm_decode ((in (ptr u8)) (n usize) (lim (ptr AmmLimits)) (out (ptr AmmImage mut))) -> i32 (attrs (visibility default))
  (return (call-leaf amm_s_image 2 in n lim out 0 0 0 0 0)))
(def amm_decode_region ((in (ptr u8)) (n usize) (x u32) (y u32) (w u32) (h u32) (lim (ptr AmmLimits)) (out (ptr AmmImage mut))) -> i32
  (attrs (visibility default))
  (return (call-leaf amm_s_image 7 in n lim out w h 4 x y)))
(def amm_decode_thumbnail_ex ((in (ptr u8)) (n usize) (w u32) (h u32) (prefer_preview u32) (lim (ptr AmmLimits))
                              (out (ptr AmmImage mut))) -> i32 (attrs (visibility default))
  (return (call-leaf amm_s_image 9 in n lim out w h prefer_preview 0 0)))
(def amm_decode_thumbnail ((in (ptr u8)) (n usize) (w u32) (h u32) (lim (ptr AmmLimits)) (out (ptr AmmImage mut))) -> i32
  (attrs (visibility default))
  (return (call-leaf amm_s_image 9 in n lim out w h 0 0 0)))

;; Submit a camera frame. Its vector is the argument list, and the worker writes straight into rgba.
(def amm_camera_nv21_grade ((in (ptr u8)) (n usize) (sw u32) (sh u32) (ys u32) (us u32) (dw u32) (dh u32) (preset u32) (seed u32)
                            (rgba (ptr u8 mut)) (cap usize)) -> i32 (attrs (visibility default))
  (alloca-fixed a (array i64 12)
    (ptr-put-i64! a 0 (ptr-addr in))
    (ptr-put-i64! a 1 n)
    (ptr-put-i64! a 2 sw)
    (ptr-put-i64! a 3 sh)
    (ptr-put-i64! a 4 ys)
    (ptr-put-i64! a 5 us)
    (ptr-put-i64! a 6 dw)
    (ptr-put-i64! a 7 dh)
    (ptr-put-i64! a 8 preset)
    (ptr-put-i64! a 9 seed)
    (ptr-put-i64! a 10 (ptr-addr rgba))
    (ptr-put-i64! a 11 cap)
    (return (host-run 4 a 0 0 0 0))))
