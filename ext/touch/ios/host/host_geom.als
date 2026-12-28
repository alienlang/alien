;;; ext/touch/ios/host/host_geom.als -- Every struct that UIKit returns, and the transform that it takes.
;;;
;;; - A leaf receives one register, so an NSInvocation copies the struct out. Only this file knows that: with struct results in the
;;;   compiler, the bodies change and no caller does.
;;; - `out` is the caller's own stack buffer: (alloca-fixed r (array f64 4) ...). Object 0 and a failed call give zeros.
;;; - A getter of a view can run app code that reads a struct again, in this controller or another. So each read has an invocation of its
;;;   own: it takes the kept one out of the process table, and one that finds none there makes another.
;;; - Main thread only, as the buffer in the state is shared. Off the main thread, use CGImageGetWidth.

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
;; The kept invocations are eight words of the process table, from get_bounds on. A read names one by its offset. Taking and keeping are
;; atomic, since two threads may each make their first controller.
(def- to-slot ((p c-ptr)) -> (ptr u64 mut) (return (ptr-cast p (ptr u64 mut))))
(def- getter-slot ((at0 i64)) -> (ptr u64 mut) (return (call-leaf to-slot (+ (ptr-addr (call-leaf table)) at0))))
;; The invocation of a slot, which the caller now owns, or 0 while another read has it.
(def- getter-take ((slot (ptr u64 mut))) -> i64
  (let ((inv i64 (atomic-load-acq-u64 slot 0)))
    (if (= inv 0) (return 0))
    (return (if (= (atomic-cas-u64! slot 0 inv 0) inv) inv 0))))
;; Gives one to a slot, or lets it go if the slot has one.
(def- getter-keep ((slot (ptr u64 mut)) (inv i64)) -> i64
  (if (!= (atomic-cas-u64! slot 0 0 inv) 0) (c_release inv))
  (return 0))
;; A new one at +1.
(def- getter-new ((h (ptr Host)) (at0 i64)) -> i64
  (let ((view i64 (field-get Host class_uiview h)) (scroll i64 (field-get Host class_uiscroll_view h)))
    (return (c_retain
      (cond ((= at0 (offsetof Host get_bounds)) (call-leaf invocation h view (c_sel geom-bounds)))
            ((= at0 (offsetof Host get_center)) (call-leaf invocation h view (c_sel geom-center)))
            ((= at0 (offsetof Host get_frame)) (call-leaf invocation h view (c_sel geom-frame)))
            ((= at0 (offsetof Host get_content_size)) (call-leaf invocation h scroll (c_sel geom-content-size)))
            ((= at0 (offsetof Host get_content_offset)) (call-leaf invocation h scroll (c_sel geom-content-offset)))
            ((= at0 (offsetof Host get_safe_insets)) (call-leaf invocation h view (c_sel geom-safe-insets)))
            ((= at0 (offsetof Host get_transform)) (call-leaf invocation h view (c_sel geom-transform)))
            (t (call-leaf invocation h (c_class geom-layer-class) (c_sel geom-shadow-offset))))))))
;; Fills the slots when the first controller is made, not before main(). -1 if UIKit gives none.
(def- getters-prepare ((h (ptr Host))) -> i64
  (let ((at0 i64 (offsetof Host get_bounds)))
    (while (<= at0 (offsetof Host get_shadow_offset))
      (if (= (call-leaf load-word (+ (ptr-addr h) at0)) 0)
        (let ((inv i64 (call-leaf getter-new h at0)))
          (if (= inv 0) (return -1))
          (call-leaf getter-keep (call-leaf getter-slot at0) inv)))
      (set! at0 (+ at0 8)))
    (return 0)))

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
;; The same with the kept invocation of slot at0. The caller holds the controller of s, as app code can run.
(def- fetch-kept ((s (ptr Host mut)) (at0 i64) (o i64)) -> (ptr f64 mut)
  (let* ((slot (ptr u64 mut) (call-leaf getter-slot at0)) (kept i64 (call-leaf getter-take slot)) (inv i64 (if (= kept 0) (call-leaf getter-new s at0) kept))
         (r (ptr f64 mut) (call-leaf fetch s inv o)))
    (call-leaf getter-keep slot inv)
    (return r)))
;; Copies what `fetch` read to the caller. They read the field and not the pointer that `fetch` returns: --verify-ir cannot tell that one from
;; the caller's stack buffer.
(def- six-2 ((s (ptr Host mut)) (out (ptr f64 mut) :borrowed)) -> i64
  (let ((r (ptr f64 mut) (ptr-field Host six s))) (ptr-put-f64! out 0 (ptr-load-f64 r 0)) (ptr-put-f64! out 1 (ptr-load-f64 r 1)))
  (return 0))
(def- six-4 ((s (ptr Host mut)) (out (ptr f64 mut) :borrowed)) -> i64
  (let ((r (ptr f64 mut) (ptr-field Host six s)))
    (ptr-put-f64! out 0 (ptr-load-f64 r 0)) (ptr-put-f64! out 1 (ptr-load-f64 r 1))
    (ptr-put-f64! out 2 (ptr-load-f64 r 2)) (ptr-put-f64! out 3 (ptr-load-f64 r 3)))
  (return 0))
(def- fetch-2 ((s (ptr Host mut)) (inv i64) (o i64) (out (ptr f64 mut) :borrowed)) -> i64
  (call-leaf fetch s inv o) (return (call-leaf six-2 s out)))
(def- fetch-4 ((s (ptr Host mut)) (inv i64) (o i64) (out (ptr f64 mut) :borrowed)) -> i64
  (call-leaf fetch s inv o) (return (call-leaf six-4 s out)))

;; ---- Readers ----

;; CGRect as x, y, w, h. CGPoint, CGSize and shadow offset as two doubles. UIEdgeInsets as top, left, bottom, right.
(def- bounds ((s (ptr Host mut)) (view i64) (out (ptr f64 mut) :borrowed)) -> i64
  (call-leaf fetch-kept s (offsetof Host get_bounds) view) (return (call-leaf six-4 s out)))
(def- center ((s (ptr Host mut)) (view i64) (out (ptr f64 mut) :borrowed)) -> i64
  (call-leaf fetch-kept s (offsetof Host get_center) view) (return (call-leaf six-2 s out)))
(def- frame ((s (ptr Host mut)) (view i64) (out (ptr f64 mut) :borrowed)) -> i64
  (call-leaf fetch-kept s (offsetof Host get_frame) view) (return (call-leaf six-4 s out)))
(def- content-size ((s (ptr Host mut)) (scroll i64) (out (ptr f64 mut) :borrowed)) -> i64
  (call-leaf fetch-kept s (offsetof Host get_content_size) scroll) (return (call-leaf six-2 s out)))
(def- content-offset ((s (ptr Host mut)) (scroll i64) (out (ptr f64 mut) :borrowed)) -> i64
  (call-leaf fetch-kept s (offsetof Host get_content_offset) scroll) (return (call-leaf six-2 s out)))
(def- safe-insets ((s (ptr Host mut)) (view i64) (out (ptr f64 mut) :borrowed)) -> i64
  (call-leaf fetch-kept s (offsetof Host get_safe_insets) view) (return (call-leaf six-4 s out)))
(def- shadow-offset ((s (ptr Host mut)) (layer i64) (out (ptr f64 mut) :borrowed)) -> i64
  (call-leaf fetch-kept s (offsetof Host get_shadow_offset) layer) (return (call-leaf six-2 s out)))
;; 1 if a view's CGAffineTransform equals the six doubles, by value as CGAffineTransformEqualToTransform does.
(def- transform-is ((s (ptr Host mut)) (view i64) (six (ptr f64) :borrowed)) -> i64
  (let ((r (ptr f64 mut) (call-leaf fetch-kept s (offsetof Host get_transform) view)) (i i64 0) (same i64 1))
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
;; -[UIView setTransform:] with six doubles. arm64 passes the struct by address: that of a copy which nothing else can overwrite while
;; UIKit still reads it.
(struct-layout SendSix (f (c-fn ((o i64) (sel i64) (six (ptr f64) :borrowed)) -> i64)))
(def- set-transform ((s (ptr Host)) (view i64) (six (ptr f64) :borrowed)) -> i64
  (alloca-fixed own (array f64 6)
    (ptr-put-f64! own 0 (ptr-load-f64 six 0)) (ptr-put-f64! own 1 (ptr-load-f64 six 1)) (ptr-put-f64! own 2 (ptr-load-f64 six 2))
    (ptr-put-f64! own 3 (ptr-load-f64 six 3)) (ptr-put-f64! own 4 (ptr-load-f64 six 4)) (ptr-put-f64! own 5 (ptr-load-f64 six 5))
    (return (call-fn-ptr (field-get SendSix f (ptr-cast (ptr-cast s (ptr void)) (ptr SendSix))) view (field-get Host set_transform s) own))))
