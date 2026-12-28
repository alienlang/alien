;;; ext/touch/ios/host/host_font.als -- Fonts and text attributes.
;;; Source: AMUIKitHostChrome.h 16-43 and AMUIKitHost.m 99-103.

;; A new NSCache at +1 with a count limit. Name is optional.
(def- host_font_cache ((h (ptr Host)) (limit i64) (name i64)) -> i64
  (if (ptr-null? h) (return 0))
  (let ((cache i64 (call-leaf send (field-get Host class_nscache h) (field-get Host new h))))
    (call-leaf send-1 cache (field-get Host set_count_limit h) limit)
    (if (!= name 0) (call-leaf send-1 cache (field-get Host set_name h) name))
    (return cache)))

;; Look up the exact UIKit weight constant rather than approximating its value.
(def- font-weight ((h (ptr Host)) (i i64)) -> f64
  (return (bits->f64 (field-at Host weights h i))))

;; One font, measured and drawn with the same Dynamic Type metrics.
(def- scaled-font ((s (ptr Host)) (weight i64) (size_q4 i64)) -> i64
  (let ((metrics i64 (call-leaf send (field-get Host class_uifont_metrics s) (field-get Host default_metrics s))))
    (return (msg (field-get Host class_uifont s) (field-get Host system_font_of_size_weight s) 0 0 0 0
      (call-leaf scaled-font-size (ptr-addr s) metrics (field-get Host scaled_value_for_value s) (f64/ (i64->f64 size_q4) 16.0))
      (call-leaf font-weight s (l_weight_idx weight)) 0.0 0.0))))

;; CGFloat result and argument of -[UIFontMetrics scaledValueForValue:].
(struct-layout FontMetricsMsg (unused i64) (f (c-fn ((o i64) (sel i64) (value f64)) -> f64)))
(def- scaled-font-size ((h c-ptr) (metrics i64) (sel i64) (size0 f64)) -> f64
  (if (= metrics 0) (return size0))
  (return (call-fn-ptr (field-get FontMetricsMsg f (ptr-cast h (ptr FontMetricsMsg))) metrics sel size0)))

;; The dictionary initializer reads both arrays synchronously and retains their objects, not the arrays.
(struct-layout FontDictMsg (f (c-fn ((o i64) (sel i64) (values0 (ptr i64) :borrowed) (keys (ptr i64) :borrowed) (count i64)) -> i64)))

;; Cached attribute dictionary, borrowed. Key packs fid, (u16)weight and (u32)size.
(def- host_font_attributes ((s (ptr Host mut)) (font_id i64) (weight i64) (size_q4 i64)) -> i64
  (let* ((key i64 (bit-or (shl (bit-and font_id 65535) 48) (bit-or (shl (bit-and weight 65535) 32) (bit-and size_q4 4294967295))))
         (cache i64 (field-get Host attr_cache s))
         (box i64 (call-leaf send-1 (field-get Host class_nsnumber s) (field-get Host number_with_unsigned_long_long s) key))
         (hit i64 (call-leaf send-1 cache (field-get Host object_for_key s) box)))
    (if (!= hit 0) (return hit))
    (let ((font i64 (call-leaf scaled-font s weight size_q4)) (name i64 (field-get Host font_name s)))
      (if (or (= font 0) (= name 0)) (return 0))
      (alloca-fixed values0 (array i64 1)
        (alloca-fixed keys (array i64 1)
          (ptr-put-i64! values0 0 font) (ptr-put-i64! keys 0 name)
          (let ((attrs i64 (call-fn-ptr (field-get FontDictMsg f (ptr-cast (ptr-cast s (ptr void)) (ptr FontDictMsg)))
                            (field-get Host class_nsdictionary s) (field-get Host dictionary_with_objects_for_keys_count s)
                            values0 keys 1)))
            (if (and (!= attrs 0) (!= box 0)) (call-leaf send-2 cache (field-get Host set_object_for_key s) attrs box))
            (return attrs)))))))

;; Update the button's title label, the text label, or the field, only if its font differs.
(def- host_font_apply ((n (ptr Node mut))) -> i64
  (if (ptr-null? n) (return -1))
  (let* ((s (ptr Host mut) (call-leaf host-of n)) (slot i64 (l_view_slot (field-get Node kind n) 0 3)))
    (if (ptr-null? s) (return -1))
    (if (= slot 0) (return 0))
    (let* ((v i64 (field-get Node view n)) (tv i64 (if (= slot 1) (call-leaf send v (field-get Host title_label s)) v)))
      (let* ((attrs i64 (call-leaf host_font_attributes s 0 (call-leaf prop n 4) (call-leaf prop n 3)))
             (font i64 (call-leaf send-1 attrs (field-get Host object_for_key s) (field-get Host font_name s))))
        (if (= font 0) (return -7))
        (if (!= (call-leaf send tv (field-get Host font s)) font)
          (call-leaf send-1 tv (field-get Host set_font s) font))
        (return 0)))))

;; Build an unambiguous value key: four little-endian words followed by Foundation's normalized UTF-8.
;; A transient key allocation failure bypasses the optional size cache, not measurement.
(def- font-size-key ((s (ptr Host)) (fid i64) (weight i64) (size0 i64) (width i64) (lines i64) (text0 i64)) -> i64
  (let* ((data i64 (call-leaf send-1 text0 (field-get Host data_using_encoding s) 4))
         (n i64 (call-leaf send data (field-get Host length s)))
         (key i64 (if (= data 0) 0 (call-leaf send-1 (field-get Host class_nsmutable_data s) (field-get Host data_with_length s) (+ 16 n))))
         (p i64 (call-leaf send key (field-get Host mutable_bytes s))))
    (if (= p 0) (return 0))
    (let ((words0 (ptr i64 mut) (call-leaf to-words p)))
      (ptr-put-i64! words0 0 (bit-or (bit-and size0 4294967295) (shl (bit-and width 4294967295) 32)))
      (ptr-put-i64! words0 1 (bit-or (bit-and fid 65535) (bit-or (shl (bit-and weight 65535) 16) (shl (bit-and lines 65535) 32)))))
    (if (> n 0)
      (let ((b i64 (call-leaf send data (field-get Host bytes s))))
        (if (= b 0) (return 0))
        (c_memcpy (+ p 16) b n)))
    (return key)))

;; NSInvocation copies the CGSize and arguments synchronously. Use the state's scratch, not an escaping stack pointer.
(def- font-typography ((s (ptr Host mut)) (text0 i64) (attrs i64) (font i64) (width i64) (lines i64)) -> i64
  (let ((inv i64 (call-leaf invocation s (field-get Host class_nsstring s) (field-get Host bounding_rect_with_size_options_attributes_context s))))
    (if (= inv 0) (return -1))
    (field-at-put! Host call_args s 0 (f64->bits (if (< width 16) 1.0 (f64/ (i64->f64 width) 16.0))))
    (field-at-put! Host call_args s 1 (f64->bits 1.7976931348623157e308))
    (field-at-put! Host call_args s 2 3)
    (field-at-put! Host call_args s 3 attrs)
    (field-at-put! Host call_args s 4 0)
    (call-leaf set-arg s inv 0 (call-leaf args-at s 0))
    (call-leaf set-arg s inv 1 (call-leaf args-at s 2))
    (call-leaf set-arg s inv 2 (call-leaf args-at s 3))
    (call-leaf set-arg s inv 3 (call-leaf args-at s 4))
    (let ((r (ptr f64 mut) (call-leaf fetch s inv text0)))
      (return (l_measure_pack (ptr-load-f64 r 2) (ptr-load-f64 r 3)
                (call-leaf get-f (ptr-addr s) font (field-get Host line_height s)) lines width)))))

;; Measure with the same UIKit bounding rect and line height as the ObjC host. The scroll ops unpack the result.
;; -1 denotes allocation failure; the packed height is always a nonnegative i32, so cannot equal that sentinel.
(def- host_font_measure_packed ((s (ptr Host mut)) (fid i64) (weight i64) (size0 i64) (width i64) (lines i64) (utf8 (slice u8))) -> i64
  (if (ptr-null? s) (return -1))
  (let ((text0 i64 (call-leaf string-of s utf8)) (cache i64 (field-get Host size_cache s)))
    (if (= text0 0) (return -1))
    (let* ((key i64 (if (and (!= cache 0) (<= (len utf8) 160)) (call-leaf font-size-key s fid weight size0 width lines text0) 0))
           (cached i64 (if (= key 0) 0 (call-leaf send-1 cache (field-get Host object_for_key s) key))))
      (if (!= cached 0)
        (progn (c_release text0) (return (call-leaf send cached (field-get Host unsigned_long_long_value s)))))
      (let* ((attrs i64 (call-leaf host_font_attributes s fid weight size0))
             (font i64 (call-leaf send-1 attrs (field-get Host object_for_key s) (field-get Host font_name s))))
        (if (= font 0) (progn (c_release text0) (return -1)))
        (let ((packed i64 (call-leaf font-typography s text0 attrs font width lines)))
          (c_release text0)
          (if (and (!= packed -1) (!= key 0))
            (let ((box i64 (call-leaf send-1 (field-get Host class_nsnumber s) (field-get Host number_with_unsigned_long_long s) packed)))
              (if (!= box 0) (call-leaf send-2 cache (field-get Host set_object_for_key s) box key))))
          (return packed))))))
