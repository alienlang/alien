;;; bench/media/native/oracle_png.als -- one libpng decode of the media oracle, from setjmp to destroy.
;;;
;;; libpng reports a fatal error by longjmp, and a jump must not cross a frame of hosted Alien. guarded below calls setjmp
;;; and stays on the stack for the whole decode. After a jump it only returns 1, so no value that the compiler kept in a
;;; register or a spill slot is read again. Everything that outlives the jump is in a Track on the heap. oracle_core.aln
;;; makes the decisions: its plan runs between library calls, and its warning classifier in a callback that returns.
;;;
;;; golden_build.aln reads the types of the declarations from their parameter names, and checks them, the constants and
;;; the layouts against png.h and against oracle_core.aln.

(extern-leaf c_calloc "calloc" ((n u64) (size u64)) -> i64)
(extern-leaf c_free "free" ((block i64)) -> void)
(extern-leaf c_memcpy "memcpy" ((block i64) (bytes i64) (n u64)) -> i64)
(extern-leaf c_memset "memset" ((block i64) (byte i32) (n u64)) -> i64)
(extern-leaf c_setjmp "setjmp" ((jump-buf i64)) -> i32)
(extern-leaf c_longjmp "longjmp" ((jump-buf i64) (val i32)) -> void)

(extern-leaf media_rec_malloc ((n u64)) -> i64)
(extern-leaf media_signals_reset () -> void)
(extern-leaf media_null_count () -> i64)
(extern-leaf media_oracle_warn_tag ((text i64) (nulls i64)) -> i64)
(extern-leaf media_oracle_png_plan
  ((w i64) (h i64) (ct i64) (bd i64) (trns i64) (flags i64) (max-bytes i64) (out i64)) -> i64)

(extern-leaf p_create "png_create_read_struct_2"
  ((text i64) (block i64) (png-error-fn i64) (png-warning-fn i64) (block-b i64) (png-malloc-fn i64) (png-free-fn i64)) -> i64)
(extern-leaf p_create_info "png_create_info_struct" ((png-const i64)) -> i64)
(extern-leaf p_destroy "png_destroy_read_struct" ((png-ref i64) (info-ref i64) (info-ref-b i64)) -> void)
(extern-leaf p_set_longjmp "png_set_longjmp_fn" ((png i64) (longjmp-fn i64) (size u64)) -> i64)
(extern-leaf p_longjmp "png_longjmp" ((png-const i64) (val i32)) -> void)
(extern-leaf p_error "png_error" ((png-const i64) (text i64)) -> void)
(extern-leaf p_error_ptr "png_get_error_ptr" ((png-const i64)) -> i64)
(extern-leaf p_io_ptr "png_get_io_ptr" ((png-const i64)) -> i64)
(extern-leaf p_set_read "png_set_read_fn" ((png i64) (block i64) (png-rw-fn i64)) -> void)
(extern-leaf p_set_limits "png_set_user_limits" ((png i64) (w u32) (h u32)) -> void)
(extern-leaf p_set_chunk_max "png_set_chunk_malloc_max" ((png i64) (n u64)) -> void)
(extern-leaf p_set_chunk_cache "png_set_chunk_cache_max" ((png i64) (n u32)) -> void)
(extern-leaf p_set_crc "png_set_crc_action" ((png i64) (critical i32) (ancillary i32)) -> void)
(extern-leaf p_read_info "png_read_info" ((png i64) (info i64)) -> void)
(extern-leaf p_color_type "png_get_color_type" ((png-const i64) (info-const i64)) -> i64)
(extern-leaf p_bit_depth "png_get_bit_depth" ((png-const i64) (info-const i64)) -> i64)
(extern-leaf p_valid "png_get_valid" ((png-const i64) (info-const i64) (flag u32)) -> u32)
(extern-leaf p_width "png_get_image_width" ((png-const i64) (info-const i64)) -> u32)
(extern-leaf p_height "png_get_image_height" ((png-const i64) (info-const i64)) -> u32)
(extern-leaf p_rowbytes "png_get_rowbytes" ((png-const i64) (info-const i64)) -> u64)
(extern-leaf p_packing "png_set_packing" ((png i64)) -> void)
(extern-leaf p_palette_to_rgb "png_set_palette_to_rgb" ((png i64)) -> void)
(extern-leaf p_expand_gray "png_set_expand_gray_1_2_4_to_8" ((png i64)) -> void)
(extern-leaf p_trns_to_alpha "png_set_tRNS_to_alpha" ((png i64)) -> void)
(extern-leaf p_interlace "png_set_interlace_handling" ((png i64)) -> i32)
(extern-leaf p_update_info "png_read_update_info" ((png i64) (info i64)) -> void)
(extern-leaf p_read_image "png_read_image" ((png i64) (png-rows i64)) -> void)
(extern-leaf p_read_end "png_read_end" ((png i64) (info i64)) -> void)
(extern-leaf p_get_plte "png_get_PLTE" ((png-const i64) (info i64) (palette-ref i64) (int-ref i64)) -> u32)

;; Constants of png.h and c/alloc_hooks.h.
(def- PNG_CRC_ERROR_QUIT () -> i64 (return 1))
(def- PNG_INFO_tRNS () -> i64 (return 16))
(def- PNG_COLOR_TYPE_PALETTE () -> i64 (return 3))
(def- MEDIA_PNG_CHUNK_CACHE () -> i64 (return 64))
;; Any size up to that of a jmp_buf selects the buffer inside png_struct, which has the full size.
(def- jump-size () -> i64 (return 64))

(const-cstr version "1.6.59")
(const-cstr short-input "unexpected end of data")
(const-cstr over-limits "over the effective raster limits")
(const-cstr wrong-rows "row size differs from the preflight prediction")
(const-cstr no-memory "harness allocation failed")
(const-ptr-table texts
  ((const-addr version) (const-addr short-input) (const-addr over-limits) (const-addr wrong-rows) (const-addr no-memory)))

;; What the decode reports. Fields that a library doesn't produce stay zero, and pal_max and pal_n are -1 for a track that
;; expands its palette.
(struct-layout OracleResult
  (raster u64) (raster_len i64) (decoded i64) (over_limit i64) (row_mismatch i64) (cap_signal i64) (terminal_oom i64)
  (state_failed i64) (w i64) (h i64) (channels i64) (bit_depth i64) (pal_max i64) (pal_n i64) (warnings i64) (user_limit i64)
  (chunk_cap i64) (other i64) (kept i64) (first_warn i64) (error (array u8 96)) (kept_text (array u8 768)))

;; One decode: the input, libpng's objects and what has to be freed. A track's flags are 1 strict CRCs, 2 palette indices
;; left as they are, and 4 png_read_end with the info object.
(struct-layout Track
  (data u64) (size u64) (pos u64) (result u64) (png u64) (info u64) (pixels u64) (rows u64) (flags i64) (chunk_max u64)
  (max_bytes i64) (max_dim i64) (w i64) (h i64) (color_type i64) (bit_depth i64)
  (channels i64) (row_bytes i64) (over i64) (transforms i64)  ; the plan
  (mismatch i64) (palette u64) (colors i64))

;; ---- memory by address ----
;; word and set-word read and write the 8 bytes at p + off, and bump adds 1 to them. Address 0 traps.
(def- as-words ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as-bytes ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- word ((p i64) (off i64)) -> i64
  (let-mv ((q (ptr u64 mut)) (z i64)) (call-leaf as-words (+ p off)) (return (ptr-load-u64 q z))))
(def- set-word ((p i64) (off i64) (v i64)) -> void
  (let-mv ((q (ptr u64 mut)) (z i64)) (call-leaf as-words (+ p off)) (ptr-put-u64! q z v)))
(def- bump ((p i64) (off i64)) -> void (call-leaf set-word p off (+ (call-leaf word p off) 1)))

;; The address of a text. In a leaf of its own, because the compiler loads a table's address early, and the verifier takes
;; the result of a C call for that address when it was in the same register before.
(def- text-at ((i i64)) -> i64 (return (table-ref texts i)))

;; Copies C string m to the cap bytes at out, cut short if necessary.
(def- copy-text ((m i64) (out i64) (cap i64)) -> void
  (let-mv ((from (ptr u8 mut)) (z i64)) (call-leaf as-bytes m)
    (let-mv ((to (ptr u8 mut)) (i i64)) (call-leaf as-bytes out)
      (while (and (< (+ i 1) cap) (!= (ptr-load-u8 from i) 0))
        (ptr-put-u8! to i (ptr-load-u8 from i))
        (set! i (+ i 1)))
      (ptr-put-u8! to i z))))

;; Bytes of the error text and of one of the 16 kept warnings.
(def- error-width () -> i64 (return (- (offsetof OracleResult kept_text) (offsetof OracleResult error))))
(def- kept-width () -> i64 (return (/ (- (sizeof OracleResult) (offsetof OracleResult kept_text)) 16)))

;; ---- libpng's callbacks ----
(def- jump ((buf i64) (val i32)) -> void (call-leaf c_longjmp buf val))
;; libpng allocates through the recording hook.
(def- take ((png i64) (n u64)) -> i64 (return (call-leaf media_rec_malloc n)))
(def- give-back ((png i64) (p i64)) -> void (call-leaf c_free p))

;; Keeps the text of a fatal error and leaves the decode.
(def- on-error ((png i64) (m i64)) -> void
  (let ((r i64 (call-leaf word (call-leaf p_error_ptr png) (offsetof Track result))))
    (call-leaf copy-text m (+ r (offsetof OracleResult error)) (call-leaf error-width))
    (call-leaf p_longjmp png 1)))

;; Counts every warning by its tag and keeps the text of the first 16.
(def- on-warning ((png i64) (m i64)) -> void
  (let* ((r i64 (call-leaf word (call-leaf p_error_ptr png) (offsetof Track result)))
         (tag i64 (call-leaf media_oracle_warn_tag m (call-leaf media_null_count)))
         (kept i64 (call-leaf word r (offsetof OracleResult kept))))
    (call-leaf bump r (offsetof OracleResult warnings))
    (cond ((= tag 1) (call-leaf bump r (offsetof OracleResult user_limit)))
          ((= tag 2) (call-leaf bump r (offsetof OracleResult chunk_cap)))
          (t (call-leaf bump r (offsetof OracleResult other))))
    (if (< kept 16)
      (progn (call-leaf copy-text m (+ r (+ (offsetof OracleResult kept_text) (* kept (call-leaf kept-width)))) (call-leaf kept-width))
             (call-leaf bump r (offsetof OracleResult kept))))))

;; Hands out the next n bytes of the input, or raises an error when it has fewer.
(def- on-read ((png i64) (out i64) (n u64)) -> void
  (let* ((job i64 (call-leaf p_io_ptr png))
         (pos i64 (call-leaf word job (offsetof Track pos))))
    (if (u> n (- (call-leaf word job (offsetof Track size)) pos))
      (call-leaf p_error png (call-leaf text-at 1))
      (progn (call-leaf c_memcpy out (+ (call-leaf word job (offsetof Track data)) pos) n)
             (call-leaf set-word job (offsetof Track pos) (+ pos n))))))

(const-ptr-table callbacks
  ((leaf-addr on-error) (leaf-addr on-warning) (leaf-addr take) (leaf-addr give-back) (leaf-addr on-read) (leaf-addr jump)))
;; The address of a callback, in a leaf of its own like text-at.
(def- callback ((i i64)) -> i64 (return (table-ref callbacks i)))

;; ---- the decode, which a fatal error leaves at any call ----
;; Reads the header under the limits of t and asks for the plan: channels, bytes of a row, over the limits, transforms.
(def- read-header ((job i64) (png i64) (info i64)) -> void
  (let ((flags i64 (call-leaf word job (offsetof Track flags))) (dim i64 (call-leaf word job (offsetof Track max_dim))))
    (call-leaf p_set_read png job (call-leaf callback 4))
    (call-leaf p_set_limits png dim dim)
    (call-leaf p_set_chunk_max png (call-leaf word job (offsetof Track chunk_max)))
    (call-leaf p_set_chunk_cache png (call-leaf MEDIA_PNG_CHUNK_CACHE))
    (if (!= (bit-and flags 1) 0)
      (call-leaf p_set_crc png (call-leaf PNG_CRC_ERROR_QUIT) (call-leaf PNG_CRC_ERROR_QUIT)))
    (call-leaf p_read_info png info)
    (call-leaf set-word job (offsetof Track w) (call-leaf p_width png info))
    (call-leaf set-word job (offsetof Track h) (call-leaf p_height png info))
    (call-leaf set-word job (offsetof Track color_type) (bit-and (call-leaf p_color_type png info) 255))
    (call-leaf set-word job (offsetof Track bit_depth) (bit-and (call-leaf p_bit_depth png info) 255))
    (call-leaf media_oracle_png_plan (call-leaf word job (offsetof Track w)) (call-leaf word job (offsetof Track h))
      (call-leaf word job (offsetof Track color_type)) (call-leaf word job (offsetof Track bit_depth))
      (if (= (call-leaf p_valid png info (call-leaf PNG_INFO_tRNS)) 0) 0 1)
      flags (call-leaf word job (offsetof Track max_bytes)) (+ job (offsetof Track channels)))))

;; Applies the transforms of the plan. When libpng's row size isn't the planned one, the harness is wrong and not the file.
(def- expand ((job i64) (png i64) (info i64)) -> void
  (let ((transforms i64 (call-leaf word job (offsetof Track transforms))))
    (if (!= (bit-and transforms 1) 0) (call-leaf p_packing png))
    (if (!= (bit-and transforms 2) 0) (call-leaf p_palette_to_rgb png))
    (if (!= (bit-and transforms 4) 0) (call-leaf p_expand_gray png))
    (if (!= (bit-and transforms 8) 0) (call-leaf p_trns_to_alpha png))
    (let ((passes i64 (call-leaf p_interlace png))) (call-leaf p_update_info png info))
    (if (!= (call-leaf p_rowbytes png info) (call-leaf word job (offsetof Track row_bytes)))
      (progn (call-leaf set-word job (offsetof Track mismatch) 1)
             (call-leaf p_error png (call-leaf text-at 3))))))

;; Allocates the raster of n bytes and its row pointers, and reads the image.
(def- read-image ((job i64) (png i64) (n i64)) -> void
  (let* ((h i64 (call-leaf word job (offsetof Track h)))
         (row-bytes i64 (call-leaf word job (offsetof Track row_bytes)))
         (pixels i64 (call-leaf media_rec_malloc n))
         (rows i64 (call-leaf media_rec_malloc (* 8 h)))
         (y i64 0))
    (call-leaf set-word job (offsetof Track pixels) pixels)
    (call-leaf set-word job (offsetof Track rows) rows)
    (if (or (= pixels 0) (= rows 0)) (call-leaf p_error png (call-leaf text-at 4)))
    (while (< y h)
      (call-leaf set-word rows (* 8 y) (+ pixels (* y row-bytes)))
      (set! y (+ y 1)))
    (call-leaf p_read_image png rows)))

;; Reports the largest palette index of the raster and the palette's size.
(def- note-palette ((job i64) (png i64) (info i64) (n i64)) -> void
  (let ((r i64 (call-leaf word job (offsetof Track result))) (i i64 0) (most i64 0)
        (found i64 (call-leaf p_get_plte png info (+ job (offsetof Track palette)) (+ job (offsetof Track colors)))))
    (let ((pixels (slice u8) (slice-from-addr (call-leaf word job (offsetof Track pixels)) n)))
      (while (< i n)
        (if (> (at pixels i) most) (set! most (at pixels i)))
        (set! i (+ i 1))))
    (call-leaf set-word r (offsetof OracleResult pal_max) most)
    (call-leaf set-word r (offsetof OracleResult pal_n) (call-leaf word job (offsetof Track colors)))))

;; The whole decode, from the header to the end of the file.
(def- decode ((job i64)) -> void
  (let ((png i64 (call-leaf word job (offsetof Track png))) (info i64 (call-leaf word job (offsetof Track info)))
        (flags i64 (call-leaf word job (offsetof Track flags))))
    (call-leaf read-header job png info)
    (if (!= (call-leaf word job (offsetof Track over)) 0) (call-leaf p_error png (call-leaf text-at 2)))
    (call-leaf expand job png info)
    (let ((n i64 (* (call-leaf word job (offsetof Track row_bytes)) (call-leaf word job (offsetof Track h)))))
      (call-leaf read-image job png n)
      (call-leaf p_read_end png (if (= (bit-and flags 4) 0) 0 info))
      (if (and (!= (bit-and flags 2) 0)
               (= (call-leaf word job (offsetof Track color_type)) (call-leaf PNG_COLOR_TYPE_PALETTE)))
        (call-leaf note-palette job png info n)))))

;; 0 when the whole decode ran, and 1 when libpng jumped out of it. The call can't be a tail call, because this frame has
;; to outlive it.
(def- guarded ((job i64)) -> i64
  (if (!= (call-leaf c_setjmp
            (call-leaf p_set_longjmp (call-leaf word job (offsetof Track png)) (call-leaf callback 5) (call-leaf jump-size))) 0)
    (return 1))
  (call-leaf decode job)
  (return 0))

;; Hands the raster of a finished decode to result r.
(def- deliver ((job i64) (r i64)) -> void
  (let ((h i64 (call-leaf word job (offsetof Track h))))
    (call-leaf set-word r (offsetof OracleResult raster) (call-leaf word job (offsetof Track pixels)))
    (call-leaf set-word r (offsetof OracleResult raster_len) (* (call-leaf word job (offsetof Track row_bytes)) h))
    (call-leaf set-word r (offsetof OracleResult decoded) 1)
    (call-leaf set-word r (offsetof OracleResult w) (call-leaf word job (offsetof Track w)))
    (call-leaf set-word r (offsetof OracleResult h) h)
    (call-leaf set-word r (offsetof OracleResult channels) (call-leaf word job (offsetof Track channels)))
    (call-leaf set-word r (offsetof OracleResult bit_depth) (call-leaf word job (offsetof Track bit_depth)))))

;; Runs the decode of t with a new png_struct and frees all but the raster of a decode that finished.
(def- run ((job i64) (r i64)) -> void
  (let ((png i64 (call-leaf p_create (call-leaf text-at 0) job (call-leaf callback 0) (call-leaf callback 1) 0
                   (call-leaf callback 2) (call-leaf callback 3))))
    (if (= png 0)
      (progn (call-leaf set-word r (offsetof OracleResult terminal_oom) 1) (return)))
    (let* ((info i64 (call-leaf p_create_info png)) (failed i64 1))
      (call-leaf set-word job (offsetof Track png) png)
      (call-leaf set-word job (offsetof Track info) info)
      (if (!= info 0) (set! failed (call-leaf guarded job)))
      (call-leaf p_destroy (+ job (offsetof Track png)) (if (= info 0) 0 (+ job (offsetof Track info))) 0)
      (call-leaf c_free (call-leaf word job (offsetof Track rows)))
      (if (= failed 0) (progn (call-leaf deliver job r) (return)))
      (call-leaf c_free (call-leaf word job (offsetof Track pixels)))
      (call-leaf set-word r (offsetof OracleResult over_limit) (call-leaf word job (offsetof Track over)))
      (call-leaf set-word r (offsetof OracleResult row_mismatch) (call-leaf word job (offsetof Track mismatch))))))

;; Decodes one libpng track of the n bytes at d into result r.
(def media_oracle_png ((d i64) (n u64) (flags i64) (chunk-max u64) (max-bytes i64) (max-dim u32) (r i64)) -> void
  (call-leaf c_memset r 0 (sizeof OracleResult))
  (call-leaf set-word r (offsetof OracleResult pal_max) -1)
  (call-leaf set-word r (offsetof OracleResult pal_n) -1)
  (let ((job i64 (call-leaf c_calloc 1 (sizeof Track))))
    (if (= job 0) (progn (call-leaf set-word r (offsetof OracleResult terminal_oom) 1) (return)))
    (call-leaf set-word job (offsetof Track data) d)
    (call-leaf set-word job (offsetof Track size) n)
    (call-leaf set-word job (offsetof Track result) r)
    (call-leaf set-word job (offsetof Track flags) flags)
    (call-leaf set-word job (offsetof Track chunk_max) chunk-max)
    (call-leaf set-word job (offsetof Track max_bytes) max-bytes)
    (call-leaf set-word job (offsetof Track max_dim) max-dim)
    (call-leaf media_signals_reset)
    (call-leaf run job r)
    (call-leaf c_free job)))
