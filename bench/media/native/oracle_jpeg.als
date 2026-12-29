;;; bench/media/native/oracle_jpeg.als -- one libjpeg-turbo decode of the media oracle, from setjmp to destroy.
;;;
;;; libjpeg reports a fatal error through a callback that must not return, so on-error jumps to the setjmp of guarded.
;;; oracle_png.als explains why that is safe here. oracle_core.aln picks the output color space and applies the limits.
;;; golden_build.aln checks the declarations, constants and layouts against jpeglib.h and jerror.h.

(extern-leaf c_calloc "calloc" ((n u64) (size u64)) -> i64)
(extern-leaf c_free "free" ((block i64)) -> void)
(extern-leaf c_memset "memset" ((block i64) (byte i32) (n u64)) -> i64)
(extern-leaf c_bsearch "bsearch" ((bytes i64) (bytes-b i64) (n u64) (size u64) (compare-fn i64)) -> i64)
(extern-leaf c_setjmp "setjmp" ((jump-buf i64)) -> i32)
(extern-leaf c_longjmp "longjmp" ((jump-buf i64) (val i32)) -> void)

(extern-leaf media_rec_malloc ((n u64)) -> i64)
(extern-leaf media_signals_reset () -> void)
(extern-leaf media_oracle_jpeg_colorspace ((cs i64)) -> i64)
(extern-leaf media_oracle_jpeg_limit ((w i64) (h i64) (ch i64)) -> i64)

(extern-leaf j_std_error "jpeg_std_error" ((jpeg-err i64)) -> i64)
(extern-leaf j_create "jpeg_CreateDecompress" ((jpeg i64) (abi i32) (size u64)) -> void)
(extern-leaf j_mem_src "jpeg_mem_src" ((jpeg i64) (data i64) (size-long u64)) -> void)
(extern-leaf j_read_header "jpeg_read_header" ((jpeg i64) (need-image i32)) -> i32)
(extern-leaf j_dimensions "jpeg_calc_output_dimensions" ((jpeg i64)) -> void)
(extern-leaf j_start "jpeg_start_decompress" ((jpeg i64)) -> i32)
(extern-leaf j_read_lines "jpeg_read_scanlines" ((jpeg i64) (jpeg-rows i64) (lines u32)) -> u32)
(extern-leaf j_finish "jpeg_finish_decompress" ((jpeg i64)) -> i32)
(extern-leaf j_destroy "jpeg_destroy_decompress" ((jpeg i64)) -> void)

;; Constants of jpeglib.h. The last one is the size of Decode's text.
(def- JPEG_LIB_VERSION () -> i64 (return 62))
(def- JPEG_HEADER_OK () -> i64 (return 1))
(def- JDCT_ISLOW () -> i64 (return 0))
(def- JCS_CMYK () -> i64 (return 4))
(def- JMSG_LENGTH_MAX () -> i64 (return 200))

;; What the decode reports, as in oracle_png.als.
(struct-layout OracleResult
  (raster u64) (raster_len i64) (decoded i64) (over_limit i64) (row_mismatch i64) (cap_signal i64) (terminal_oom i64)
  (state_failed i64) (w i64) (h i64) (channels i64) (bit_depth i64) (pal_max i64) (pal_n i64) (warnings i64) (user_limit i64)
  (chunk_cap i64) (other i64) (kept i64) (first_warn i64) (error (array u8 96)) (kept_text (array u8 768)))

;; The fields of libjpeg's structs that this file uses, with the space between them.
(struct-layout jpeg_decompress_struct
  (err u64) (gap_a (array u8 52)) (jpeg_color_space u32) (out_color_space u32) (scale_num u32) (scale_denom u32)
  (gap_b (array u8 20)) (dct_method u32) (do_fancy_upsampling i32) (do_block_smoothing i32) (gap_c (array u8 28))
  (output_width u32) (output_height u32) (gap_d (array u8 4)) (output_components i32) (gap_e (array u8 16))
  (output_scanline u32) (gap_f (array u8 212)) (saw_Adobe_marker i32) (gap_g (array u8 244)))
(struct-layout jpeg_error_mgr
  (error_exit u64) (emit_message u64) (output_message u64) (format_message u64) (reset_error_mgr u64) (msg_code i32)
  (gap_a (array u8 124)))

;; One decode, which starts with libjpeg's own struct so that a callback's cinfo is the address of the whole. jump has room
;; for the jmp_buf of every supported target.
(struct-layout Decode
  (jpeg jpeg_decompress_struct) (errors jpeg_error_mgr) (jump (array u64 64) :align 16) (result u64) (pixels u64) (row u64)
  (finished i64) (w i64) (h i64) (channels i64) (text (array u8 200)))

;; ---- memory by address ----
;; word and set-word read and write the 8 bytes at p + off, and half and set-half 4 bytes. Address 0 traps.
(def- as-words ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as-halves ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- as-bytes ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- word ((p i64) (off i64)) -> i64
  (let-mv ((q (ptr u64 mut)) (z i64)) (call-leaf as-words (+ p off)) (return (ptr-load-u64 q z))))
(def- set-word ((p i64) (off i64) (v i64)) -> void
  (let-mv ((q (ptr u64 mut)) (z i64)) (call-leaf as-words (+ p off)) (ptr-put-u64! q z v)))
(def- half ((p i64) (off i64)) -> i64
  (let-mv ((q (ptr u32 mut)) (z i64)) (call-leaf as-halves (+ p off)) (return (ptr-load-u32 q z))))
(def- set-half ((p i64) (off i64) (v i64)) -> void
  (let-mv ((q (ptr u32 mut)) (z i64)) (call-leaf as-halves (+ p off)) (ptr-put-u32! q z v)))

;; Copies C string m to the cap bytes at out, cut short if necessary.
(def- copy-text ((m i64) (out i64) (cap i64)) -> void
  (let-mv ((from (ptr u8 mut)) (z i64)) (call-leaf as-bytes m)
    (let-mv ((to (ptr u8 mut)) (i i64)) (call-leaf as-bytes out)
      (while (and (< (+ i 1) cap) (!= (ptr-load-u8 from i) 0))
        (ptr-put-u8! to i (ptr-load-u8 from i))
        (set! i (+ i 1)))
      (ptr-put-u8! to i z))))

;; ---- libjpeg's callbacks ----
;; Formats the message and leaves the decode. format_message is a static function of libjpeg behind a pointer, and a leaf
;; can't call through one. bsearch over one element can: it calls format_message(d, text) once and ignores what it finds.
(def- on-error ((d i64)) -> void
  (let ((text i64 (+ d (offsetof Decode text)))
        (format i64 (call-leaf word d (+ (offsetof Decode errors) (offsetof jpeg_error_mgr format_message)))))
    (call-leaf c_bsearch d text 1 1 format)
    (call-leaf copy-text text (+ (call-leaf word d (offsetof Decode result)) (offsetof OracleResult error))
      (- (offsetof OracleResult kept_text) (offsetof OracleResult error)))
    (call-leaf c_longjmp (+ d (offsetof Decode jump)) 1)))

;; Counts the warnings and keeps the code of the first one. Trace messages have levels from 0.
(def- on-message ((d i64) (level i32)) -> void
  (if (>= level 0) (return))
  (let* ((r i64 (call-leaf word d (offsetof Decode result)))
         (warnings i64 (call-leaf word r (offsetof OracleResult warnings))))
    (if (= warnings 0)
      (call-leaf set-word r (offsetof OracleResult first_warn)
        (call-leaf half d (+ (offsetof Decode errors) (offsetof jpeg_error_mgr msg_code)))))
    (call-leaf set-word r (offsetof OracleResult warnings) (+ warnings 1))))

(const-ptr-table callbacks ((leaf-addr on-error) (leaf-addr on-message)))

;; ---- the decode, which a fatal error leaves at any call ----
;; Reads the header, sets the decoder's parameters and notes the size of the image. 0 when the header isn't an image's.
(def- read-header ((d i64) (bytes i64) (n u64)) -> i64
  (call-leaf j_create d (call-leaf JPEG_LIB_VERSION) (sizeof jpeg_decompress_struct))
  (call-leaf j_mem_src d bytes n)
  (if (!= (call-leaf j_read_header d 1) (call-leaf JPEG_HEADER_OK)) (return 0))
  (call-leaf set-half d (offsetof jpeg_decompress_struct dct_method) (call-leaf JDCT_ISLOW))
  (call-leaf set-half d (offsetof jpeg_decompress_struct do_fancy_upsampling) 1)
  (call-leaf set-half d (offsetof jpeg_decompress_struct do_block_smoothing) 0)
  (call-leaf set-half d (offsetof jpeg_decompress_struct scale_num) 1)
  (call-leaf set-half d (offsetof jpeg_decompress_struct scale_denom) 1)
  (call-leaf set-half d (offsetof jpeg_decompress_struct out_color_space)
    (call-leaf media_oracle_jpeg_colorspace (call-leaf half d (offsetof jpeg_decompress_struct jpeg_color_space))))
  (call-leaf j_dimensions d)
  (call-leaf set-word d (offsetof Decode w) (call-leaf half d (offsetof jpeg_decompress_struct output_width)))
  (call-leaf set-word d (offsetof Decode h) (call-leaf half d (offsetof jpeg_decompress_struct output_height)))
  (call-leaf set-word d (offsetof Decode channels) (call-leaf half d (offsetof jpeg_decompress_struct output_components)))
  (return 1))

;; Reads every line into the raster, whose lines have row-bytes bytes.
(def- read-lines ((d i64) (row-bytes i64)) -> void
  (let ((y i64 0) (lines i64 0))
    (while (u< y (call-leaf word d (offsetof Decode h)))
      (call-leaf set-word d (offsetof Decode row) (+ (call-leaf word d (offsetof Decode pixels)) (* y row-bytes)))
      (set! lines (call-leaf j_read_lines d (+ d (offsetof Decode row)) 1))
      (set! y (call-leaf half d (offsetof jpeg_decompress_struct output_scanline))))))

;; Inverts the n bytes at p, because Adobe files store CMYK that way.
(def- invert ((p i64) (n i64)) -> void
  (let-mv ((q (ptr u8 mut)) (i i64)) (call-leaf as-bytes p)
    (while (u< i n)
      (ptr-put-u8! q i (- 255 (ptr-load-u8 q i)))
      (set! i (+ i 1)))))

;; The whole decode. It leaves without a raster when the header, the limits or the allocation rule one out.
(def- decode ((d i64) (bytes i64) (n u64)) -> void
  (if (= (call-leaf read-header d bytes n) 0) (return))
  (let ((r i64 (call-leaf word d (offsetof Decode result)))
        (row-bytes i64 (* (call-leaf word d (offsetof Decode w)) (call-leaf word d (offsetof Decode channels)))))
    (if (!= (call-leaf media_oracle_jpeg_limit (call-leaf word d (offsetof Decode w)) (call-leaf word d (offsetof Decode h))
              (call-leaf word d (offsetof Decode channels))) 0)
      (progn (call-leaf set-word r (offsetof OracleResult over_limit) 1) (return)))
    (let* ((started i64 (call-leaf j_start d))
           (total i64 (* row-bytes (call-leaf word d (offsetof Decode h))))
           (pixels i64 (call-leaf media_rec_malloc (if (= total 0) 1 total))))
      (if (= pixels 0)
        (progn (call-leaf set-word r (offsetof OracleResult terminal_oom) 1) (return)))
      (call-leaf set-word d (offsetof Decode pixels) pixels)
      (call-leaf read-lines d row-bytes)
      (if (and (= (call-leaf half d (offsetof jpeg_decompress_struct out_color_space)) (call-leaf JCS_CMYK))
               (!= (call-leaf half d (offsetof jpeg_decompress_struct saw_Adobe_marker)) 0))
        (call-leaf invert pixels total))
      (let ((ended i64 (call-leaf j_finish d))) (call-leaf set-word d (offsetof Decode finished) 1)))))

;; Runs the decode, which leaves finished at 0 when libjpeg jumps out of it. The call can't be a tail call, because this
;; frame has to outlive it.
(def- guarded ((d i64) (bytes i64) (n u64)) -> i64
  (if (!= (call-leaf c_setjmp (+ d (offsetof Decode jump))) 0) (return 1))
  (call-leaf decode d bytes n)
  (return 0))

;; Decodes the JPEG of n bytes at bytes into result r. The raster only reaches the result when the whole decode finished,
;; because a file that fails while finishing has no digest to report.
(def media_oracle_jpeg ((bytes i64) (n u64) (r i64)) -> void
  (call-leaf c_memset r 0 (sizeof OracleResult))
  (call-leaf set-word r (offsetof OracleResult pal_max) -1)
  (call-leaf set-word r (offsetof OracleResult pal_n) -1)
  (let ((d i64 (call-leaf c_calloc 1 (sizeof Decode))))
    (if (= d 0) (progn (call-leaf set-word r (offsetof OracleResult state_failed) 1) (return)))
    (let ((errors i64 (+ d (offsetof Decode errors))))
      (call-leaf set-word d (offsetof Decode result) r)
      (call-leaf set-word d (offsetof jpeg_decompress_struct err) (call-leaf j_std_error errors))
      (call-leaf set-word errors (offsetof jpeg_error_mgr error_exit) (table-ref callbacks 0))
      (call-leaf set-word errors (offsetof jpeg_error_mgr emit_message) (table-ref callbacks 1)))
    (call-leaf media_signals_reset)
    (call-leaf guarded d bytes n)
    (let ((pixels i64 (call-leaf word d (offsetof Decode pixels))))
      (call-leaf j_destroy d)
      (if (= (call-leaf word d (offsetof Decode finished)) 0)
        (call-leaf c_free pixels)
        (let ((w i64 (call-leaf word d (offsetof Decode w))) (h i64 (call-leaf word d (offsetof Decode h)))
              (channels i64 (call-leaf word d (offsetof Decode channels))))
          (call-leaf set-word r (offsetof OracleResult raster) pixels)
          (call-leaf set-word r (offsetof OracleResult raster_len) (* (* w channels) h))
          (call-leaf set-word r (offsetof OracleResult decoded) 1)
          (call-leaf set-word r (offsetof OracleResult w) w)
          (call-leaf set-word r (offsetof OracleResult h) h)
          (call-leaf set-word r (offsetof OracleResult channels) channels))))
    (call-leaf c_free d)))
