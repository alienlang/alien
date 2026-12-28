;;; ext/touch/ios/host/host_bind.als -- Event bindings: targets, recognizers and pull to refresh.
;;;
;;; - The controller is the target of everything here, and finds the node by the view's mark. A destroyed node's view has none, and a view
;;;   that another node takes over has lost its recognizers in pool-reset, so no event reaches the wrong node.
;;; - New objects are made before anything changes: without memory the binding stays as it was.

;; am_profile_event_bindable of AM_PROFILE_UI_V1: events 2 to 6, 11, 12 and 15 to 17 for every kind, and 18 for a native view.
(def- bindable ((kind i64) (event i64)) -> i64
  (if (or (> kind 12) (> event 18)) (return 0))
  (if (= event 18) (return (if (= kind 12) 1 0)))
  (return (bit-and (shr 235644 event) 1)))
;; Recognizer i of n: tap, double tap, pinch, pan, long press, four swipes.
(def- recognizer ((n (ptr Node)) (i i64)) -> i64 (return (field-at Node recognizers n i)))
(def- put-recognizer ((n (ptr Node mut)) (i i64) (g i64)) -> i64
  (let ((old i64 (field-at Node recognizers n i))) (field-at-put! Node recognizers n i (c_retain g)) (c_release old) (return 0)))

;; ---- Plans ----

;; What the bind leaf wants for an event: a plan, or number i of what it sets: taps, press duration in seconds, movement in points and
;; four swipe directions. Each in a leaf of its own, so that no stack buffer is live in a deeper call: --verify-ir follows each of those
;; on its own, and has a limit for the whole host.
(def- bind-plan ((n (ptr Node)) (event i64) (handler0 i64)) -> i64
  (alloca-fixed set (array f64 7)
    (return (l_bind event (field-get Node kind n) handler0 (ptr-field Node props_mask n) (if (and (= event 12) (!= (field-get Node refresh n) 0)) 1 0) set))))
(def- bind-setting ((n (ptr Node)) (event i64) (i i64)) -> f64
  (alloca-fixed set (array f64 7)
    (l_bind event (field-get Node kind n) 1 (ptr-field Node props_mask n) 0 set)
    (return (cond ((= i 0) (ptr-load-f64 set 0)) ((= i 1) (ptr-load-f64 set 1)) ((= i 2) (ptr-load-f64 set 2)) ((= i 3) (ptr-load-f64 set 3))
                  ((= i 4) (ptr-load-f64 set 4)) ((= i 5) (ptr-load-f64 set 5)) (t (ptr-load-f64 set 6))))))
;; Recognizers have class 1 tap, 2 pinch, 3 pan, 4 long press or 5 swipe, and a number of places from (bit-and plan 15) on.
(def- plan-class ((plan i64)) -> i64 (return (if (> plan 255) (bit-and (shr plan 8) 15) 0)))
(def- plan-count ((plan i64)) -> i64 (return (if (> plan 255) (bit-and (shr plan 4) 15) 0)))
;; New objects that a plan needs.
(def- plan-wants ((plan i64) (handler0 i64)) -> i64
  (if (or (= plan 7) (= plan 8)) (return 1))
  (return (if (= handler0 0) 0 (call-leaf plan-count plan))))

;; New object i of a plan at +1: a refresh control or a recognizer. 0 without memory, or past the last one.
(def- bind-new ((n (ptr Node)) (event i64) (handler0 i64) (plan i64) (i i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)) (class i64 (call-leaf plan-class plan)))
    (if (or (ptr-null? s) (>= i (call-leaf plan-wants plan handler0))) (return 0))
    (if (= class 0) (return (call-leaf send (field-get Host class_uirefresh_control s) (field-get Host new s))))
    (let ((g i64 (call-leaf send-2
                   (call-leaf send (cond ((= class 1) (field-get Host class_uitap_gesture_recognizer s)) ((= class 2) (field-get Host class_uipinch_gesture_recognizer s))
                                         ((= class 3) (field-get Host class_uipan_gesture_recognizer s)) ((= class 4) (field-get Host class_uilong_press_gesture_recognizer s))
                                         (t (field-get Host class_uiswipe_gesture_recognizer s)))
                     (field-get Host alloc s))
                   (field-get Host init_with_target_action s) (field-get Host controller s) (field-get Host touch_fired s))))
      (cond
        ((= class 1) (call-leaf send-1 g (field-get Host set_number_of_taps_required s) (f64->i64 (call-leaf bind-setting n event 0))))
        ((= class 4)
          (call-leaf send-f g (field-get Host set_minimum_press_duration s) (call-leaf bind-setting n event 1))
          (call-leaf send-f g (field-get Host set_allowable_movement s) (call-leaf bind-setting n event 2)))
        ((= class 5) (call-leaf send-1 g (field-get Host set_direction s) (f64->i64 (call-leaf bind-setting n event (+ i 3))))))
      (return g))))

;; ---- Changes ----

;; After a UIKit callback, only the current binding for this event may touch the view.
(def- bind-current ((n (ptr Node)) (event i64) (serial i64)) -> i64
  (return (if (= (field-at Node bind_serial n event) serial) (call-leaf tree-has n) 0)))

;; Puts recognizer g, 0 for none, in place k of a plan. The plan can name a place whose recognizer waits for the new one to fail, which a tap
;; does for a double tap, or that the new one waits for.
(def- swap-recognizer ((n (ptr Node mut)) (event i64) (plan i64) (k i64) (g i64) (serial i64)) -> i64
  (let* ((s (ptr Host mut) (call-leaf host-of n)) (view i64 (field-get Node view n)) (i i64 (+ (bit-and plan 15) k)) (old i64 (call-leaf recognizer n i))
         (peer i64 (bit-and (shr plan 12) 15)) (other i64 (if (or (= g 0) (= peer 0)) 0 (call-leaf recognizer n (- peer 1)))))
    ;; The view of a node that is gone may wait in a pool.
    (if (or (ptr-null? s) (= (call-leaf bind-current n event serial) 0)) (return 0))
    (c_retain old) (c_retain other)
    (if (!= other 0)
      (if (!= (bit-and plan 65536) 0) (call-leaf send-1 other (field-get Host require_gesture_recognizer_to_fail s) g)
        (call-leaf send-1 g (field-get Host require_gesture_recognizer_to_fail s) other)))
    (if (= (call-leaf bind-current n event serial) 1)
      (progn
        (if (!= old 0) (call-leaf send-1 view (field-get Host remove_gesture_recognizer s) old))
        (if (and (!= g 0) (= (call-leaf bind-current n event serial) 1))
          (progn
            (call-leaf send-1 view (field-get Host set_user_interaction_enabled s) (if (= (call-leaf prop n 11) 0) 0 1))
            (if (= (call-leaf bind-current n event serial) 1) (call-leaf send-1 view (field-get Host add_gesture_recognizer s) g))))
        (if (= (call-leaf bind-current n event serial) 1) (call-leaf put-recognizer n i g))))
    (c_release other) (c_release old)
    (return 0)))

;; Applies a plan of the bind leaf that is not about recognizers. fresh is a new refresh control for plans 7 and 8. Host.m 1033-1050.
(def- bind-control ((n (ptr Node mut)) (event i64) (plan i64) (fresh i64) (serial i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)) (view i64 (field-get Node view n)))
    (if (ptr-null? s) (return 0))
    (cond
      ;; A tap on a button is touch up inside.
      ((or (= plan 2) (= plan 3))
        (call-leaf send-3 view (field-get Host remove_target_action_for_control_events s) (field-get Host controller s) (field-get Host touch_fired s) 64)
        (if (and (= plan 3) (= (call-leaf bind-current n event serial) 1)) (call-leaf send-3 view (field-get Host add_target_action_for_control_events s) (field-get Host controller s) (field-get Host touch_fired s) 64)))
      ((or (= plan 4) (= plan 5)) (call-leaf send-1 view (field-get Host set_enabled s) (- plan 4)))
      ((= plan 6)
        (let ((old i64 (c_retain (field-get Node refresh n))))
          (call-leaf send old (field-get Host end_refreshing s))
          (if (= (call-leaf bind-current n event serial) 1)
            (progn
              (c_store (ptr-field Node refresh n) 0)
              (call-leaf send-1 view (field-get Host set_refresh_control s) 0)))
          (c_release old)))
      ((or (= plan 7) (= plan 8))
        (call-leaf send-3 fresh (field-get Host add_target_action_for_control_events s) (field-get Host controller s) (field-get Host touch_fired s) 4096)
        (if (= (call-leaf bind-current n event serial) 1)
          (progn
            (c_store (ptr-field Node refresh n) fresh)
            (call-leaf send-1 view (field-get Host set_refresh_control s) fresh)
            (if (and (= plan 8) (= (call-leaf bind-current n event serial) 1)) (call-leaf send fresh (field-get Host begin_refreshing s)))))))
    (return 0)))

;; Keeps the handler, and the event in the bindings that accessibility reads. A tap counts there only if UIKit delivers it: plan > 0.
(def- bind-note ((n (ptr Node mut)) (event i64) (handler0 i64) (plan i64)) -> i64
  (let ((bit i64 (shl 1 event)) (old i64 (field-get Node bindings n)))
    (call-leaf put-handler n event handler0)
    (field-put! Node bindings n
      (if (and (!= handler0 0) (or (!= event 2) (> plan 0))) (bit-or old bit) (bit-and old (bit-xor bit -1))))
    (return 0)))

;; Binds AM_EV_* event to a handler, or unbinds it for handler 0. -7 without memory. Host.m 1022-1077.
(def- host_bind_event ((n (ptr Node mut)) (event i64) (handler0 i64) (incarnation i64) (gen i64) (jump i64)) -> i64
  (if (or (ptr-null? (call-leaf host-of n)) (= (call-leaf bindable (field-get Node kind n) event) 0)) (return -1))
  (let* ((serial i64 (field-at Node bind_serial n event)) (plan i64 (call-leaf bind-plan n event handler0)) (count i64 (call-leaf plan-count plan)) (a i64 (call-leaf bind-new n event handler0 plan 0))
         (b i64 (call-leaf bind-new n event handler0 plan 1)) (c i64 (call-leaf bind-new n event handler0 plan 2)) (d i64 (call-leaf bind-new n event handler0 plan 3))
         (made i64 (+ (+ (if (= a 0) 0 1) (if (= b 0) 0 1)) (+ (if (= c 0) 0 1) (if (= d 0) 0 1)))) (rc i64 (if (= made (call-leaf plan-wants plan handler0)) 0 -7)))
    (if (and (= rc 0) (= (call-leaf bind-current n event serial) 1))
      (progn
        (set! serial (+ serial 1))
        (field-at-put! Node bind_serial n event serial)
        (call-leaf bind-note n event handler0 plan)
        (if (= plan 1) (l_list_state (ptr-field Node list_parked n) 1 0 incarnation gen jump))
        (call-leaf bind-control n event plan a serial)
        (if (> count 0) (call-leaf swap-recognizer n event plan 0 a serial))
        (if (> count 1) (call-leaf swap-recognizer n event plan 1 b serial))
        (if (> count 2) (call-leaf swap-recognizer n event plan 2 c serial))
        (if (> count 3) (call-leaf swap-recognizer n event plan 3 d serial))
        (if (= (call-leaf bind-current n event serial) 1) (call-leaf host_access_sync n))
        (if (and (= plan 5) (= (call-leaf bind-current n event serial) 1)) (call-leaf host_text_focus n 0))))
    (c_release a) (c_release b) (c_release c) (c_release d)
    (return rc)))
