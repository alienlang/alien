;;; tests/touch/ios_host/cost_ops.als -- The three hot paths of the UIKit host in the shape that their parts should ship.
;;;
;;; cost_probe.aln counts their messages. They cover a plain view only, without chrome, theme change or a running animation: the paths
;;; that a list window, a layout pass or a scroll takes for almost every node. Joined after the host's files.

;; 1 if a layer animation runs. Asked only when the answer matters: a repeated write, or an opacity.
(def- cost-animating ((s (ptr Host)) (view i64)) -> i64
  (return (if (= (call-leaf send (call-leaf send (call-leaf send view (field-get Host layer s)) (field-get Host animation_keys s)) (field-get Host count s)) 0) 0 1)))
(def- cost-flag ((x i64) (bit i64)) -> i64 (return (if (= x 0) 0 bit)))

;; AM_PROP_* p = x: background 1, radius 5, border width 6, opacity 8.
(def- cost-write ((n (ptr Node mut)) (op i64) (x i64) (curved i64)) -> i64
  (let* ((s (ptr Host mut) (call-leaf host-of n)) (view i64 (field-get Node view n)))
    (cond
      ((= op 1) (call-leaf send-1 view (field-get Host set_background_color s) (call-leaf color s x)))
      ;; The first radius of a node also sets the curve, so it takes a third message.
      ((= op 5)
        (let ((layer0 i64 (call-leaf send view (field-get Host layer s))))
          (call-leaf send-f layer0 (field-get Host set_corner_radius s) (f64/ (i64->f64 x) 16.0))
          (if (= curved 0) (call-leaf send-1 layer0 (field-get Host set_corner_curve s) (field-get Host curve_continuous s)))))
      ((= op 6) (call-leaf send-f (call-leaf send view (field-get Host layer s)) (field-get Host set_border_width s) (f64/ (i64->f64 x) 16.0)))
      ((= op 8)
        (let ((alpha f64 (f64/ (i64->f64 x) 255.0)))
          (if (or (= (f64-eq (call-leaf get-f (ptr-addr s) view (field-get Host alpha s)) alpha) 0) (= (call-leaf cost-animating s view) 1))
            (call-leaf send-f view (field-get Host set_alpha s) alpha)))))
    (return 0)))
(def cost_i32 ((s (ptr Host mut)) (id i64) (p i64) (x i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf op-enter s id)))
    (if (ptr-null? n) (return -1))
    (let* ((curved i64 (call-leaf prop-set n 5)) (ps i64 (l_prop_state (ptr-field Node props_mask n) 0 p x)))
      (if (!= ps 0)
        (let ((r i64 (l_prop_write p x (field-get Node kind n) (field-get Node chrome_bits n)
                       (+ (+ (+ ps (if (= ps 2) (* 16 (call-leaf cost-animating s (field-get Node view n))) 0))
                             (+ (call-leaf cost-flag (field-get Node icon n) 32) (call-leaf cost-flag (call-leaf handler n 4) 64)))
                          (+ (call-leaf cost-flag (field-get Node tinted n) 128) (call-leaf cost-flag (field-get Node blur n) 256))))))
          (if (> r 0) (call-leaf cost-write n (bit-and r 255) x curved)))))
    (return (call-leaf op-leave n 0))))

;; Frame in Q4 points. A repeated one ends before any message.
(def- cost-apply ((n (ptr Node mut)) (f (ptr f64) :borrowed)) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)) (view i64 (field-get Node view n)))
    (alloca-fixed io (array f64 7)
      (ptr-put-f64! io 0 (ptr-load-f64 f 0)) (ptr-put-f64! io 1 (ptr-load-f64 f 1)) (ptr-put-f64! io 2 (ptr-load-f64 f 2)) (ptr-put-f64! io 3 (ptr-load-f64 f 3))
      (l_frame_geom io)
      (alloca-fixed now (array f64 4)
        (call-leaf bounds s view now)
        (if (or (!= (bit-and (f64-eq (ptr-load-f64 now 0) 0.0) (f64-eq (ptr-load-f64 now 1) 0.0)) 1)
                (!= (bit-and (f64-eq (ptr-load-f64 now 2) (ptr-load-f64 io 0)) (f64-eq (ptr-load-f64 now 3) (ptr-load-f64 io 1))) 1))
          (call-leaf send-f4 view (field-get Host set_bounds s) 0.0 0.0 (ptr-load-f64 io 0) (ptr-load-f64 io 1)))
        (call-leaf center s view now)
        (if (!= (bit-and (f64-eq (ptr-load-f64 now 0) (ptr-load-f64 io 2)) (f64-eq (ptr-load-f64 now 1) (ptr-load-f64 io 3))) 1)
          (call-leaf send-f2 view (field-get Host set_center s) (ptr-load-f64 io 2) (ptr-load-f64 io 3))))
      (field-put! Node framed n 1)
      (return 0))))
(def cost_frame ((s (ptr Host mut)) (id i64) (x i64) (y i64) (w i64) (h i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf op-enter s id)))
    (if (ptr-null? n) (return -1))
    (alloca-fixed f
      (array f64 4)
      (ptr-put-f64! f 0 (f64/ (i64->f64 x) 16.0))
      (ptr-put-f64! f 1 (f64/ (i64->f64 y) 16.0))
      (ptr-put-f64! f 2 (f64/ (i64->f64 w) 16.0))
      (ptr-put-f64! f 3 (f64/ (i64->f64 h) 16.0))
      (let ((old (ptr f64 mut) (ptr-field Node frame_x n))
            (same i64 (field-get Node framed n))
            (i i64 0))
        (while (< i 4)
          (set! same (bit-and same (f64-eq (ptr-load-f64 old i) (ptr-load-f64 f i))))
          (ptr-put-f64! old i (ptr-load-f64 f i))
          (set! i (+ i 1)))
        (if (or (= same 0)
              (!= (field-get Node body_slot n) 0)
              (!= (field-get Node blur n) 0))
          (call-leaf cost-apply n f)))
      (return (call-leaf op-leave n 0)))))

;; scrollViewDidScroll:, from the scroll view to the engine and back. Two struct reads before the turn and two after it.
(def cost_scroll ((s (ptr Host mut)) (view i64)) -> i64
  (if (!= (field-get Host suppressed s) 0) (return 0))
  (let ((n (ptr Node mut) (call-leaf node-of-view s view)))
    (if (ptr-null? n) (return 0))
    (alloca-fixed b (array f64 4)
      (call-leaf bounds s view b)
      (alloca-fixed o (array f64 2)
        (call-leaf content-offset s view o)
        (let* ((h i64 (l_q4 (ptr-load-f64 b 3))) (y i64 (l_list_state (ptr-field Node list_parked n) 6 0 (l_q4 (ptr-load-f64 o 1)) 0 0))
               (epoch i64 (e_view_epoch (field-get Host engine s)))
               (seq i64 (l_scroll_sample (ptr-field Host scroll_epoch s) epoch y (field-get Node list_content_h n) h)))
          (if (or (< seq 0) (and (= (field-get Node kind n) 9) (or (!= (field-get Node list_parked n) 0) (<= h 0)))) (return 0))
          (return (call-leaf cost-turn n h epoch seq)))))))
;; Sends the sample. The dispatch can run any app code, so the caller's node is held, and looked up again.
(def- cost-turn ((n (ptr Node mut)) (h i64) (epoch i64) (seq i64)) -> i64
  (let* ((s (ptr Host mut) (call-leaf host-of n)) (c i64 (call-leaf host-hold s)) (id i64 (field-get Node id n)) (view i64 (field-get Node view n)) (e i64 (field-get Host engine s)))
    (call-leaf node-retain n)
    (let ((rc i64 (e_send_scroll e id (call-leaf handler n 6) epoch (field-get Node list_incarnation n) (bit-and (field-get Node list_gen n) 4294967295)
                    (bit-and (field-get Node list_jump n) 4294967295) (bit-and seq 4294967295) (field-get Host scroll_y s) h 0 0)))
      (if (= rc 0) (call-leaf send c (field-get Host dispatch_committed_effects s)))
      (if (and (= rc 0) (= (ptr-addr (call-leaf find-serial s id (field-get Node serial n))) (ptr-addr n)))
        (if (= (call-leaf scroll-pending s id) 0)
          (alloca-fixed b (array f64 4)
            (call-leaf bounds s view b)
            (alloca-fixed o (array f64 2)
              (call-leaf content-offset s view o)
              (l_list_state (ptr-field Node list_parked n) 5 0 (l_q4 (ptr-load-f64 o 1)) (l_q4 (ptr-load-f64 b 3)) 0))))))
    (call-leaf node-release n)
    (return (call-leaf let-go c))))
