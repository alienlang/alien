;;; ext/touch/ios/host/host_scroll.als -- Lists, scrolling and text measurement.
;;;
;;; Part D, not ported yet. Source: AMUIKitHostPresent.h 255-335 and AMUIKitHost.m 1515-1549.

;; Applies the AmIosListWindow at address window to a lazy list. Only the list_window leaf reads it. Present.h 282-302.
(const-cstr stub-host-scroll-window "UIKit host stub: host_scroll_window")
(def- host_scroll_window ((n (ptr Node mut)) (window i64)) -> i64 (return (call-leaf stub-code (c_string 0 stub-host-scroll-window 134217984))))

;; Scrolls n to logical offset y. Present.h 303-314.
(const-cstr stub-host-scroll-to "UIKit host stub: host_scroll_to")
(def- host_scroll_to ((n (ptr Node mut)) (y i64) (jump i64) (incarnation i64)) -> i64 (return (call-leaf stub-code (c_string 0 stub-host-scroll-to 134217984))))

;; Measures text in Q4 points. Present.h 315-335.
(const-cstr stub-host-scroll-measure "UIKit host stub: host_scroll_measure")
(def- host_scroll_measure ((s (ptr Host mut)) (font_id i64) (weight i64) (size_q4 i64) (max_w i64) (max_lines i64) (utf8 (slice u8)) (out_w (ptr i32 mut)) (out_h (ptr i32 mut))) -> i64 (return (call-leaf stub-code (c_string 0 stub-host-scroll-measure 134217984))))

;; 1 if the engine still waits for a scroll of node id, whose logical y it leaves in call_args 0. Host.m 1515-1518. A stack buffer can't go
;; in the seventh argument, so the state lends two words.
(def- scroll-pending ((s (ptr Host mut)) (id i64)) -> i64
  (field-at-put! Host call_args s 1 0)
  (let ((rc i64 (e_scroll_state (field-get Host engine s) id 0 0 0 (call-leaf args-at s 0) (call-leaf args-at s 1))))
    (return (if (or (!= rc 0) (= (bit-and (field-at Host call_args s 1) 255) 0)) 0 1))))

;; ---- Methods ----

(const-cstr stub-scroll-on-scroll "UIKit host stub: host_scroll on-scroll")
(def- on-scroll ((self i64) (cmd i64) (scroll i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-scroll-on-scroll 134217984))))
(const-cstr stub-scroll-on-primary "UIKit host stub: host_scroll on-primary")
(def- on-primary ((self i64) (cmd i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-scroll-on-primary 134217984))))

(const-cstr scroll-methods "scrollViewDidScroll: v@:@ primaryScrollView @@: ")
(struct-layout ScrollCalls
  (scroll (c-fn ((self i64) (cmd i64) (scroll i64)) -> i64))
  (primary (c-fn ((self i64) (cmd i64)) -> i64)))
(def- to-scroll-calls ((p c-ptr)) -> (ptr ScrollCalls mut) (return (ptr-cast p (ptr ScrollCalls mut))))
;; Adds the methods to the controller's class. 0, or -1.
(def- host_scroll_methods ((m (ptr Host mut))) -> i64
  (let ((p i64 (c_calloc 1 (sizeof ScrollCalls))))
    (if (= p 0) (return -1))
    (field-put! Host scroll_calls m p)
    (let ((t0 (ptr ScrollCalls mut) (call-leaf to-scroll-calls p)))
      (field-put! ScrollCalls scroll t0 (leaf-addr on-scroll)) (field-put! ScrollCalls primary t0 (leaf-addr on-primary)))
    (return (call-leaf add-methods (field-get Host controller_class m) (call-leaf to-words p) scroll-methods 2))))
