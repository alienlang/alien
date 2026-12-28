;;; ext/touch/ios/host/host_geom.als -- Every struct that UIKit returns, and the transform that it takes.
;;;
;;; - A leaf receives one register, so an NSInvocation copies the struct out. Only this file knows that: with struct results in the
;;;   compiler, the bodies change and no caller does.
;;; - `out` is the caller's own stack buffer: (alloca-fixed r (array f64 4) ...). Object 0 and a failed call give zeros.
;;; - Main thread only: the kept invocations and the buffer in the state are shared. Off the main thread, use CGImageGetWidth.

(const-cstr geom-bounds "bounds")
(const-cstr geom-center "center")
(const-cstr geom-frame "frame")
(const-cstr geom-content-size "contentSize")
(const-cstr geom-content-offset "contentOffset")
(const-cstr geom-safe-insets "safeAreaInsets")
(const-cstr geom-transform "transform")
(const-cstr geom-shadow-offset "shadowOffset")
(const-cstr geom-layer-class "CALayer")

;; An NSInvocation, borrowed, for a method that instances of a class have. 0 if one of the steps fails.
(def- invocation ((h (ptr Host)) (class i64) (sel i64)) -> i64
  (let* ((sig i64 (call-leaf send-1 class (field-get Host instance_method_signature_for_selector h) sel))
         (inv i64 (if (= sig 0) 0 (call-leaf send-1 (field-get Host class_nsinvocation h) (field-get Host invocation_with_method_signature h) sig))))
    (call-leaf send-1 inv (field-get Host set_selector h) sel)
    (return inv)))
;; Keeps the invocations in the process table when the first controller is made, not before main(). -1 if one is missing.
(def- getters-prepare ((h (ptr Host mut))) -> i64
  (if (!= (field-get Host get_shadow_offset h) 0) (return 0))
  (let ((view i64 (field-get Host class_uiview h)) (scroll i64 (field-get Host class_uiscroll_view h)))
    (c_store (ptr-field Host get_bounds h) (call-leaf invocation h view (c_sel geom-bounds)))
    (c_store (ptr-field Host get_center h) (call-leaf invocation h view (c_sel geom-center)))
    (c_store (ptr-field Host get_frame h) (call-leaf invocation h view (c_sel geom-frame)))
    (c_store (ptr-field Host get_content_size h) (call-leaf invocation h scroll (c_sel geom-content-size)))
    (c_store (ptr-field Host get_content_offset h) (call-leaf invocation h scroll (c_sel geom-content-offset)))
    (c_store (ptr-field Host get_safe_insets h) (call-leaf invocation h view (c_sel geom-safe-insets)))
    (c_store (ptr-field Host get_transform h) (call-leaf invocation h view (c_sel geom-transform)))
    (c_store (ptr-field Host get_shadow_offset h) (call-leaf invocation h (c_class geom-layer-class) (c_sel geom-shadow-offset)))
    (let ((w (ptr i64 mut) (ptr-field Host get_bounds h)) (i i64 0))
      (while (< i 8) (if (= (ptr-load-i64 w i) 0) (progn (c_store (ptr-field Host get_shadow_offset h) 0) (return -1))) (set! i (+ i 1)))))
  (return 0))

;; Runs an invocation on o and leaves its result in `six`. A leaf that fills a caller's stack buffer reads `six` through the state, not
;; through this result: --verify-ir then no longer knows that the buffer stays inside the leaf.
(def- fetch ((s (ptr Host mut)) (inv i64) (o i64)) -> (ptr f64 mut)
  (let ((r (ptr f64 mut) (ptr-field Host six s)))
    (ptr-put-f64! r 0 0.0) (ptr-put-f64! r 1 0.0) (ptr-put-f64! r 2 0.0) (ptr-put-f64! r 3 0.0) (ptr-put-f64! r 4 0.0) (ptr-put-f64! r 5 0.0)
    (if (and (!= o 0) (!= inv 0))
      (progn
        (call-leaf send-1 inv (field-get Host invoke_with_target s) o)
        (call-leaf send-1 inv (field-get Host get_return_value s) (+ (ptr-addr s) (offsetof Host six)))))
    (return r)))
;; They read the field and not the pointer that `fetch` returns: --verify-ir cannot tell that one from the caller's stack buffer.
(def- fetch-2 ((s (ptr Host mut)) (inv i64) (o i64) (out (ptr f64 mut) :borrowed)) -> i64
  (call-leaf fetch s inv o)
  (let ((r (ptr f64 mut) (ptr-field Host six s))) (ptr-put-f64! out 0 (ptr-load-f64 r 0)) (ptr-put-f64! out 1 (ptr-load-f64 r 1)))
  (return 0))
(def- fetch-4 ((s (ptr Host mut)) (inv i64) (o i64) (out (ptr f64 mut) :borrowed)) -> i64
  (call-leaf fetch s inv o)
  (let ((r (ptr f64 mut) (ptr-field Host six s)))
    (ptr-put-f64! out 0 (ptr-load-f64 r 0)) (ptr-put-f64! out 1 (ptr-load-f64 r 1))
    (ptr-put-f64! out 2 (ptr-load-f64 r 2)) (ptr-put-f64! out 3 (ptr-load-f64 r 3)))
  (return 0))

;; ---- Readers ----

;; CGRect as x, y, w, h. CGPoint, CGSize and shadow offset as two doubles. UIEdgeInsets as top, left, bottom, right.
(def- bounds ((s (ptr Host mut)) (view i64) (out (ptr f64 mut) :borrowed)) -> i64
  (return (call-leaf fetch-4 s (field-get Host get_bounds s) view out)))
(def- center ((s (ptr Host mut)) (view i64) (out (ptr f64 mut) :borrowed)) -> i64
  (return (call-leaf fetch-2 s (field-get Host get_center s) view out)))
(def- frame ((s (ptr Host mut)) (view i64) (out (ptr f64 mut) :borrowed)) -> i64
  (return (call-leaf fetch-4 s (field-get Host get_frame s) view out)))
(def- content-size ((s (ptr Host mut)) (scroll i64) (out (ptr f64 mut) :borrowed)) -> i64
  (return (call-leaf fetch-2 s (field-get Host get_content_size s) scroll out)))
(def- content-offset ((s (ptr Host mut)) (scroll i64) (out (ptr f64 mut) :borrowed)) -> i64
  (return (call-leaf fetch-2 s (field-get Host get_content_offset s) scroll out)))
(def- safe-insets ((s (ptr Host mut)) (view i64) (out (ptr f64 mut) :borrowed)) -> i64
  (return (call-leaf fetch-4 s (field-get Host get_safe_insets s) view out)))
(def- shadow-offset ((s (ptr Host mut)) (layer i64) (out (ptr f64 mut) :borrowed)) -> i64
  (return (call-leaf fetch-2 s (field-get Host get_shadow_offset s) layer out)))
;; 1 if a view's CGAffineTransform equals the six doubles, by value as CGAffineTransformEqualToTransform does.
(def- transform-is ((s (ptr Host mut)) (view i64) (six (ptr f64) :borrowed)) -> i64
  (let ((r (ptr f64 mut) (call-leaf fetch s (field-get Host get_transform s) view)) (i i64 0) (same i64 1))
    (while (< i 6) (set! same (bit-and same (f64-eq (ptr-load-f64 r i) (ptr-load-f64 six i)))) (set! i (+ i 1)))
    (return same)))

;; ---- Methods with arguments: a new invocation for each call, so not for every frame ----

;; Copies the argument at address p into place i, counted from 0.
(def- set-arg ((h (ptr Host)) (inv i64) (i i64) (p i64)) -> i64 (return (call-leaf send-2 inv (field-get Host set_argument_at_index h) p (+ i 2))))
(def- args-at ((s (ptr Host)) (i i64)) -> i64 (return (+ (+ (ptr-addr s) (offsetof Host call_args)) (* 8 i))))

;; The CGRect in an NSValue.
(def- rect-value ((s (ptr Host mut)) (value i64) (out (ptr f64 mut) :borrowed)) -> i64
  (return (call-leaf fetch-4 s (if (= value 0) 0 (call-leaf invocation s (c_class_of value) (field-get Host cgrect_value s))) value out)))
;; A recognizer's point in a view. sel is location_in_view, translation_in_view or velocity_in_view.
(def- point-in ((s (ptr Host mut)) (g i64) (sel i64) (view i64) (out (ptr f64 mut) :borrowed)) -> i64
  (let ((inv i64 (if (= g 0) 0 (call-leaf invocation s (c_class_of g) sel))))
    (field-at-put! Host call_args s 0 view)
    (call-leaf set-arg s inv 0 (call-leaf args-at s 0))
    (return (call-leaf fetch-2 s inv g out))))
;; The rect r from window coordinates into those of a view, in place.
(def- rect-from-window ((s (ptr Host mut)) (view i64) (r (ptr f64 mut) :borrowed)) -> i64
  (let ((inv i64 (call-leaf invocation s (field-get Host class_uiview s) (field-get Host convert_rect_from_view s))))
    (field-at-put! Host call_args s 0 (f64->bits (ptr-load-f64 r 0))) (field-at-put! Host call_args s 1 (f64->bits (ptr-load-f64 r 1)))
    (field-at-put! Host call_args s 2 (f64->bits (ptr-load-f64 r 2))) (field-at-put! Host call_args s 3 (f64->bits (ptr-load-f64 r 3)))
    (field-at-put! Host call_args s 4 0)
    (call-leaf set-arg s inv 0 (call-leaf args-at s 0)) (call-leaf set-arg s inv 1 (call-leaf args-at s 4))
    (return (call-leaf fetch-4 s inv view r))))
;; Bounding rect of text of at most w points, with NSStringDrawingUsesLineFragmentOrigin and UsesFontLeading. attributes is a dictionary.
(def- text-rect ((s (ptr Host mut)) (string i64) (w f64) (attributes i64) (out (ptr f64 mut) :borrowed)) -> i64
  (let ((inv i64 (call-leaf invocation s (field-get Host class_nsstring s) (field-get Host bounding_rect_with_size_options_attributes_context s))) (i i64 0))
    (field-at-put! Host call_args s 0 (f64->bits w)) (field-at-put! Host call_args s 1 (f64->bits 1.7976931348623157e308))
    (field-at-put! Host call_args s 2 3) (field-at-put! Host call_args s 3 attributes) (field-at-put! Host call_args s 4 0)
    (call-leaf set-arg s inv 0 (call-leaf args-at s 0))
    (while (< i 3) (call-leaf set-arg s inv (+ i 1) (call-leaf args-at s (+ i 2))) (set! i (+ i 1)))
    (return (call-leaf fetch-4 s inv string out))))

;; ---- The node transform ----

;; Translate, then rotate, then scale, as a, b, c, d, tx, ty. Inputs are Q4, Q4, Q4 degrees and Q8.
(def- xform ((tx i64) (ty i64) (rot i64) (scale i64) (out (ptr f64 mut) :borrowed)) -> i64
  (alloca-fixed p (array f64 4)
    (l_xform tx ty rot scale p)
    (let ((r f64 (ptr-load-f64 p 2)) (k f64 (ptr-load-f64 p 3)) (c f64 1.0) (s f64 0.0))
      (if (= (f64-eq r 0.0) 0) (progn (set! c (c_cos r)) (set! s (c_sin r))))
      (ptr-put-f64! out 0 (f64* k c)) (ptr-put-f64! out 1 (f64* k s))
      (ptr-put-f64! out 2 (f64* k (f64- 0.0 s))) (ptr-put-f64! out 3 (f64* k c))
      (ptr-put-f64! out 4 (ptr-load-f64 p 0)) (ptr-put-f64! out 5 (ptr-load-f64 p 1))
      (return 0))))
(def- node-xform ((n (ptr Node)) (out (ptr f64 mut) :borrowed)) -> i64
  (return (call-leaf xform (call-leaf prop n 24) (call-leaf prop n 25) (call-leaf prop n 26) (call-leaf prop n 23) out)))
;; -[UIView setTransform:] with six doubles. arm64 passes the struct by address.
(def- set-transform ((s (ptr Host mut)) (view i64) (six (ptr f64) :borrowed)) -> i64
  (let ((r (ptr f64 mut) (ptr-field Host six s)) (i i64 0))
    (while (< i 6) (ptr-put-f64! r i (ptr-load-f64 six i)) (set! i (+ i 1))))
  (return (call-leaf send-1 view (field-get Host set_transform s) (+ (ptr-addr s) (offsetof Host six)))))
