;;; bench/media/native/golden_png.als -- libpng's write and read sequences for the golden generator, golden_gen.aln.
;;;
;;; libpng reports an error by longjmp to the setjmp of guarded-write or guarded-read. oracle_png.als explains why that is
;;; safe here. The callbacks live here too, because the reader raises an error at the end of its input.
;;;
;;; Both functions return 0 on success, 1 when libpng refused, 2 when an allocation failed, and 3 when libpng warned. The
;;; first warning is then in the caller's 256 zeroed bytes. It can mean that libpng dropped something which the manifest
;;; would still claim. golden_build.aln checks the declarations and constants against png.h and webp/encode.h.

(extern-leaf c_malloc "malloc" ((n u64)) -> i64)
(extern-leaf c_calloc "calloc" ((n u64) (size u64)) -> i64)
(extern-leaf c_realloc "realloc" ((block i64) (n u64)) -> i64)
(extern-leaf c_free "free" ((block i64)) -> void)
(extern-leaf c_memcpy "memcpy" ((block i64) (bytes i64) (n u64)) -> i64)
(extern-leaf c_setjmp "setjmp" ((jump-buf i64)) -> i32)
(extern-leaf c_longjmp "longjmp" ((jump-buf i64) (val i32)) -> void)
(extern-leaf w_memory_write "WebPMemoryWrite" ((data i64) (size u64) (webp-picture i64)) -> i32)

(extern-leaf p_create_write "png_create_write_struct"
  ((text i64) (block i64) (png-error-fn i64) (png-warning-fn i64)) -> i64)
(extern-leaf p_create_read "png_create_read_struct"
  ((text i64) (block i64) (png-error-fn i64) (png-warning-fn i64)) -> i64)
(extern-leaf p_create_info "png_create_info_struct" ((png-const i64)) -> i64)
(extern-leaf p_destroy_write "png_destroy_write_struct" ((png-ref i64) (info-ref i64)) -> void)
(extern-leaf p_destroy_read "png_destroy_read_struct" ((png-ref i64) (info-ref i64) (info-ref-b i64)) -> void)
(extern-leaf p_set_longjmp "png_set_longjmp_fn" ((png i64) (longjmp-fn i64) (size u64)) -> i64)
(extern-leaf p_longjmp "png_longjmp" ((png-const i64) (val i32)) -> void)
(extern-leaf p_error "png_error" ((png-const i64) (text i64)) -> void)
(extern-leaf p_error_ptr "png_get_error_ptr" ((png-const i64)) -> i64)
(extern-leaf p_io_ptr "png_get_io_ptr" ((png-const i64)) -> i64)

(extern-leaf p_set_write "png_set_write_fn" ((png i64) (block i64) (png-rw-fn i64) (png-flush-fn i64)) -> void)
(extern-leaf p_set_ihdr "png_set_IHDR"
  ((png-const i64) (info i64) (w u32) (h u32) (bd i32) (ct i32) (interlace i32) (compression i32) (filter i32)) -> void)
(extern-leaf p_set_plte "png_set_PLTE" ((png i64) (info i64) (palette-const i64) (n i32)) -> void)
(extern-leaf p_set_trns "png_set_tRNS" ((png i64) (info i64) (png-bytes-const i64) (n i32) (color16-const i64)) -> void)
(extern-leaf p_set_filter "png_set_filter" ((png i64) (method i32) (filters i32)) -> void)
(extern-leaf p_set_buffer "png_set_compression_buffer_size" ((png i64) (size u64)) -> void)
(extern-leaf p_write_info "png_write_info" ((png i64) (info-const i64)) -> void)
(extern-leaf p_write_image "png_write_image" ((png i64) (png-rows i64)) -> void)
(extern-leaf p_write_end "png_write_end" ((png i64) (info i64)) -> void)

(extern-leaf p_set_read "png_set_read_fn" ((png i64) (block i64) (png-rw-fn i64)) -> void)
(extern-leaf p_read_info "png_read_info" ((png i64) (info i64)) -> void)
(extern-leaf p_color_type "png_get_color_type" ((png-const i64) (info-const i64)) -> i64)
(extern-leaf p_bit_depth "png_get_bit_depth" ((png-const i64) (info-const i64)) -> i64)
(extern-leaf p_channels "png_get_channels" ((png-const i64) (info-const i64)) -> i64)
(extern-leaf p_valid "png_get_valid" ((png-const i64) (info-const i64) (flag u32)) -> u32)
(extern-leaf p_width "png_get_image_width" ((png-const i64) (info-const i64)) -> u32)
(extern-leaf p_height "png_get_image_height" ((png-const i64) (info-const i64)) -> u32)
(extern-leaf p_rowbytes "png_get_rowbytes" ((png-const i64) (info-const i64)) -> u64)
(extern-leaf p_palette_to_rgb "png_set_palette_to_rgb" ((png i64)) -> void)
(extern-leaf p_expand_gray "png_set_expand_gray_1_2_4_to_8" ((png i64)) -> void)
(extern-leaf p_trns_to_alpha "png_set_tRNS_to_alpha" ((png i64)) -> void)
(extern-leaf p_interlace "png_set_interlace_handling" ((png i64)) -> i32)
(extern-leaf p_update_info "png_read_update_info" ((png i64) (info i64)) -> void)
(extern-leaf p_read_image "png_read_image" ((png i64) (png-rows i64)) -> void)
(extern-leaf p_read_end "png_read_end" ((png i64) (info i64)) -> void)

;; Constants of png.h.
(def- PNG_INFO_tRNS () -> i64 (return 16))
(def- PNG_COLOR_TYPE_GRAY () -> i64 (return 0))
(def- PNG_COLOR_TYPE_PALETTE () -> i64 (return 3))
(def- PNG_COMPRESSION_TYPE_DEFAULT () -> i64 (return 0))
(def- PNG_FILTER_TYPE_DEFAULT () -> i64 (return 0))
;; Any size up to that of a jmp_buf selects the buffer inside png_struct, which has the full size.
(def- jump-size () -> i64 (return 64))

(const-cstr version "1.6.59")
(const-cstr short-input "eof")
(const-ptr-table texts ((const-addr version) (const-addr short-input)))
;; In a leaf of its own for the reason that oracle_png.als gives.
(def- text-at ((i i64)) -> i64 (return (table-ref texts i)))

;; One sequence: libpng's objects, the bytes of the file with how many are used or read and how many there are, the row
;; pointers, the decoded pixels, and whether an allocation failed.
(struct-layout Job
  (png u64) (info u64) (bytes u64) (pos u64) (size u64) (rows u64) (pixels u64) (oom i64))

;; ---- memory by address ----
;; word and set-word read and write the 8 bytes at p + off, and byte-at reads one byte. Address 0 traps.
(def- as-words ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as-bytes ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- word ((p i64) (off i64)) -> i64
  (let-mv ((q (ptr u64 mut)) (z i64)) (call-leaf as-words (+ p off)) (return (ptr-load-u64 q z))))
(def- set-word ((p i64) (off i64) (v i64)) -> void
  (let-mv ((q (ptr u64 mut)) (z i64)) (call-leaf as-words (+ p off)) (ptr-put-u64! q z v)))
(def- byte-at ((p i64)) -> i64
  (let-mv ((q (ptr u8 mut)) (z i64)) (call-leaf as-bytes p) (return (ptr-load-u8 q z))))

;; A block of n bytes, or of one when n is 0.
(def- block ((n u64)) -> i64 (return (call-leaf c_malloc (if (= n 0) 1 n))))

;; Leaves the sequence because an allocation failed. libpng has no text for that, so the generator reports it.
(def- out-of-memory ((job i64)) -> void
  (call-leaf set-word job (offsetof Job oom) 1)
  (call-leaf p_longjmp (call-leaf word job (offsetof Job png)) 1))

;; ---- libpng's callbacks ----
(def- jump ((buf i64) (val i32)) -> void (call-leaf c_longjmp buf val))

;; Keeps the first warning in the caller's buffer, cut to 255 bytes. The sequence goes on, so cleanup stays simple.
(def- on-warning ((png i64) (m i64)) -> void
  (let ((warning i64 (call-leaf p_error_ptr png)))
    (if (= warning 0) (return))
    (if (!= (call-leaf byte-at warning) 0) (return))
    (let-mv ((from (ptr u8 mut)) (z i64)) (call-leaf as-bytes m)
      (let-mv ((to (ptr u8 mut)) (i i64)) (call-leaf as-bytes warning)
        (while (and (< i 255) (!= (ptr-load-u8 from i) 0))
          (ptr-put-u8! to i (ptr-load-u8 from i))
          (set! i (+ i 1)))
        (ptr-put-u8! to i z)))))

;; Appends n bytes to the file, which grows to twice what it needs.
(def- on-write ((png i64) (bytes i64) (n u64)) -> void
  (let* ((job i64 (call-leaf p_io_ptr png))
         (pos i64 (call-leaf word job (offsetof Job pos)))
         (needed i64 (+ pos n)))
    (if (u> needed (call-leaf word job (offsetof Job size)))
      (let* ((size i64 (+ (* needed 2) 64))
             (grown i64 (call-leaf c_realloc (call-leaf word job (offsetof Job bytes)) size)))
        (if (= grown 0) (progn (call-leaf out-of-memory job) (return)))
        (call-leaf set-word job (offsetof Job bytes) grown)
        (call-leaf set-word job (offsetof Job size) size)))
    (if (!= n 0) (call-leaf c_memcpy (+ (call-leaf word job (offsetof Job bytes)) pos) bytes n))
    (call-leaf set-word job (offsetof Job pos) needed)))

;; There is nothing to flush.
(def- on-flush ((png i64)) -> void (return))

;; Hands out the next n bytes of the file, or raises an error when it has fewer.
(def- on-read ((png i64) (out i64) (n u64)) -> void
  (let* ((job i64 (call-leaf p_io_ptr png))
         (pos i64 (call-leaf word job (offsetof Job pos))))
    (if (u> (+ pos n) (call-leaf word job (offsetof Job size)))
      (progn (call-leaf p_error png (call-leaf text-at 1)) (return)))
    (if (!= n 0) (call-leaf c_memcpy out (+ (call-leaf word job (offsetof Job bytes)) pos) n))
    (call-leaf set-word job (offsetof Job pos) (+ pos n))))

;; libwebp's memory writer, whose address the generator stores in a WebPPicture.
(def- on-webp ((data i64) (size u64) (picture i64)) -> i32 (return (call-leaf w_memory_write data size picture)))

(const-ptr-table callbacks
  ((leaf-addr jump) (leaf-addr on-warning) (leaf-addr on-write) (leaf-addr on-flush) (leaf-addr on-read) (leaf-addr on-webp)))
;; The address of a callback, in a leaf of its own like text-at.
(def- callback ((i i64)) -> i64 (return (table-ref callbacks i)))
;; The address of on-webp.
(def media_webp_memory_write () -> i64 (return (call-leaf callback 5)))

;; Makes the h row pointers of rows with row-bytes bytes, or leaves the sequence.
(def- point-rows ((job i64) (pixels i64) (h i64) (row-bytes i64)) -> void
  (let ((rows i64 (call-leaf block (* 8 h))) (y i64 0))
    (if (= rows 0) (progn (call-leaf out-of-memory job) (return)))
    (call-leaf set-word job (offsetof Job rows) rows)
    (while (< y h)
      (call-leaf set-word rows (* 8 y) (+ pixels (* y row-bytes)))
      (set! y (+ y 1)))))

;; ---- writing ----
;; What to write: the size and format, the rows that the generator packed, and either address 0 or a palette of colors, its
;; alpha bytes, and a transparent color.
(struct-layout Image
  (w i64) (h i64) (depth i64) (color_type i64) (interlace i64) (filters i64) (idat_size i64) (palette u64) (colors i64)
  (alpha u64) (alphas i64) (key u64) (rows u64) (row_bytes i64))

;; Describes the image to libpng and writes everything before the image data.
(def- write-header ((job i64) (image i64)) -> void
  (let* ((png i64 (call-leaf word job (offsetof Job png))) (info i64 (call-leaf word job (offsetof Job info)))
         (palette i64 (call-leaf word image (offsetof Image palette))) (alpha i64 (call-leaf word image (offsetof Image alpha)))
         (key i64 (call-leaf word image (offsetof Image key))) (idat i64 (call-leaf word image (offsetof Image idat_size))))
    (call-leaf p_set_write png job (call-leaf callback 2) (call-leaf callback 3))
    (call-leaf p_set_ihdr png info (call-leaf word image (offsetof Image w)) (call-leaf word image (offsetof Image h))
      (call-leaf word image (offsetof Image depth)) (call-leaf word image (offsetof Image color_type))
      (call-leaf word image (offsetof Image interlace)) (call-leaf PNG_COMPRESSION_TYPE_DEFAULT)
      (call-leaf PNG_FILTER_TYPE_DEFAULT))
    (if (!= palette 0) (call-leaf p_set_plte png info palette (call-leaf word image (offsetof Image colors))))
    (cond ((!= alpha 0) (call-leaf p_set_trns png info alpha (call-leaf word image (offsetof Image alphas)) 0))
          ((!= key 0) (call-leaf p_set_trns png info 0 0 key)))
    (call-leaf p_set_filter png (call-leaf PNG_FILTER_TYPE_DEFAULT) (call-leaf word image (offsetof Image filters)))
    (if (!= idat 0) (call-leaf p_set_buffer png idat))
    (call-leaf p_write_info png info)))

;; 0 when the whole file was written, and 1 when libpng jumped out. The calls can't be tail calls, because this frame has to
;; outlive them.
(def- guarded-write ((job i64) (image i64)) -> i64
  (let ((png i64 (call-leaf word job (offsetof Job png))))
    (if (!= (call-leaf c_setjmp (call-leaf p_set_longjmp png (call-leaf callback 0) (call-leaf jump-size))) 0) (return 1))
    (call-leaf write-header job image)
    (call-leaf point-rows job (call-leaf word image (offsetof Image rows)) (call-leaf word image (offsetof Image h))
      (call-leaf word image (offsetof Image row_bytes)))
    (call-leaf p_write_image png (call-leaf word job (offsetof Job rows)))
    (call-leaf p_write_end png 0)
    (return 0)))

;; The status of a sequence that ended, from whether it jumped and the caller's warning buffer.
(def- status-of ((job i64) (jumped i64) (warning i64)) -> i64
  (cond ((!= (call-leaf word job (offsetof Job oom)) 0) (return 2))
        ((!= jumped 0) (return 1))
        ((!= (call-leaf byte-at warning) 0) (return 3))
        (t (return 0))))

;; Writes image as a PNG in a new block, whose address and size go to the two words at out.
(def media_png_write ((image i64) (out i64) (warning i64)) -> i32
  (let ((job i64 (call-leaf c_calloc 1 (sizeof Job))) (status i64 1))
    (if (= job 0) (return 2))
    (call-leaf set-word job (offsetof Job png)
      (call-leaf p_create_write (call-leaf text-at 0) warning 0 (call-leaf callback 1)))
    (if (!= (call-leaf word job (offsetof Job png)) 0)
      (progn
        (call-leaf set-word job (offsetof Job info) (call-leaf p_create_info (call-leaf word job (offsetof Job png))))
        (if (!= (call-leaf word job (offsetof Job info)) 0)
          (set! status (call-leaf status-of job (call-leaf guarded-write job image) warning)))
        (call-leaf p_destroy_write (+ job (offsetof Job png)) (+ job (offsetof Job info)))))
    (call-leaf c_free (call-leaf word job (offsetof Job rows)))
    (if (= status 0)
      (progn (call-leaf set-word out 0 (call-leaf word job (offsetof Job bytes)))
             (call-leaf set-word out 8 (call-leaf word job (offsetof Job pos))))
      (call-leaf c_free (call-leaf word job (offsetof Job bytes))))
    (call-leaf c_free job)
    (return status)))

;; ---- reading ----
;; A decoded image, in the layout of Alien's decoder: palette to RGB or RGBA, gray below 8 bits scaled to 8, tRNS to alpha,
;; and 16-bit samples big-endian.
(struct-layout Decoded (w i64) (h i64) (channels i64) (depth i64) (pixels u64) (size i64))

;; Reads the header and asks for the transforms that the layout needs.
(def- read-header ((job i64) (png i64) (info i64)) -> void
  (call-leaf p_set_read png job (call-leaf callback 4))
  (call-leaf p_read_info png info)
  (let ((color i64 (bit-and (call-leaf p_color_type png info) 255)))
    (if (= color (call-leaf PNG_COLOR_TYPE_PALETTE)) (call-leaf p_palette_to_rgb png))
    (if (and (= color (call-leaf PNG_COLOR_TYPE_GRAY)) (< (bit-and (call-leaf p_bit_depth png info) 255) 8))
      (call-leaf p_expand_gray png))
    (if (!= (call-leaf p_valid png info (call-leaf PNG_INFO_tRNS)) 0) (call-leaf p_trns_to_alpha png))
    (let ((passes i64 (call-leaf p_interlace png))) (call-leaf p_update_info png info))))

;; Like guarded-write.
(def- guarded-read ((job i64) (out i64)) -> i64
  (let ((png i64 (call-leaf word job (offsetof Job png))) (info i64 (call-leaf word job (offsetof Job info))))
    (if (!= (call-leaf c_setjmp (call-leaf p_set_longjmp png (call-leaf callback 0) (call-leaf jump-size))) 0) (return 1))
    (call-leaf read-header job png info)
    (let* ((h i64 (call-leaf p_height png info)) (row-bytes i64 (call-leaf p_rowbytes png info))
           (pixels i64 (call-leaf block (* row-bytes h))))
      (call-leaf set-word job (offsetof Job pixels) pixels)
      (call-leaf set-word out (offsetof Decoded w) (call-leaf p_width png info))
      (call-leaf set-word out (offsetof Decoded h) h)
      (call-leaf set-word out (offsetof Decoded channels) (bit-and (call-leaf p_channels png info) 255))
      (call-leaf set-word out (offsetof Decoded depth) (bit-and (call-leaf p_bit_depth png info) 255))
      (call-leaf set-word out (offsetof Decoded size) (* row-bytes h))
      (if (= pixels 0) (progn (call-leaf out-of-memory job) (return 1)))
      (call-leaf point-rows job pixels h row-bytes)
      (call-leaf p_read_image png (call-leaf word job (offsetof Job rows)))
      (call-leaf p_read_end png 0)
      (return 0))))

;; Decodes the PNG of n bytes at bytes into the Decoded at out, whose pixels are a new block.
(def media_png_read ((bytes i64) (n i64) (out i64) (warning i64)) -> i32
  (let ((job i64 (call-leaf c_calloc 1 (sizeof Job))) (status i64 1))
    (if (= job 0) (return 2))
    (call-leaf set-word job (offsetof Job bytes) bytes)
    (call-leaf set-word job (offsetof Job size) n)
    (call-leaf set-word job (offsetof Job png)
      (call-leaf p_create_read (call-leaf text-at 0) warning 0 (call-leaf callback 1)))
    (if (!= (call-leaf word job (offsetof Job png)) 0)
      (progn
        (call-leaf set-word job (offsetof Job info) (call-leaf p_create_info (call-leaf word job (offsetof Job png))))
        (if (!= (call-leaf word job (offsetof Job info)) 0)
          (set! status (call-leaf status-of job (call-leaf guarded-read job out) warning)))
        (call-leaf p_destroy_read (+ job (offsetof Job png)) (+ job (offsetof Job info)) 0)))
    (call-leaf c_free (call-leaf word job (offsetof Job rows)))
    (if (= status 0)
      (call-leaf set-word out (offsetof Decoded pixels) (call-leaf word job (offsetof Job pixels)))
      (call-leaf c_free (call-leaf word job (offsetof Job pixels))))
    (call-leaf c_free job)
    (return status)))
