;;; ext/touch/ios/host/host_input.als -- Touches and control edits.
;;;
;;; - One turn of the engine runs app code. A function that goes on after a turn holds the controller and the node, and asks
;;;   input-same whether the node is still the registered one: only then may it write to the view.
;;; - The recognizer slots are 0 tap, 1 double tap, 2 pinch, 3 pan, 4 long press and 5 to 8 swipes. 9 is a button, 10 a pull to refresh.

;; 1 if a held node is still the one with its id.
(def- input-same ((s (ptr Host)) (n i64)) -> i64
  (return (if (= (ptr-addr (call-leaf find-node s (field-get Node id (call-leaf to-node n)))) n) 1 0)))

(const-cstr input-no-text "")
(const-cstr input-rollover-line "Alien text revision reset")
;; Constant i as a new string.
(def- input-string ((i i64)) -> i64
  (return (cond ((= i 0) (c_string 0 input-no-text 134217984))
                (t (c_string 0 input-rollover-line 134217984)))))

;; ---- Press feedback ----

(def- input-scale ((s (ptr Host mut)) (view i64) (k f64)) -> i64
  (alloca-fixed m (array f64 6)
    (ptr-put-f64! m 0 k) (ptr-put-f64! m 3 k)
    (return (call-leaf set-transform s view m))))
;; Work of an animation block: the scale in word 0 for the view in object 0.
(def- on-input-scale ((b i64)) -> i64
  (let* ((c i64 (call-leaf block-context b)) (controller i64 (call-leaf context-hold c)) (s (ptr Host mut) (call-leaf state-of controller)))
    (if (not (ptr-null? s)) (call-leaf input-scale s (call-leaf context-object c 0) (bits->f64 (call-leaf context-word c 0))))
    (return (call-leaf let-go controller))))
;; Scales a view with a spring, or with an ease-out curve for damping 0. The user can touch it meanwhile. At once without memory.
(def- input-animate ((s (ptr Host mut)) (view i64) (k f64) (seconds f64) (damping f64) (velocity f64)) -> i64
  (let* ((c i64 (call-leaf context-new s)) (view-class i64 (field-get Host class_uiview s)) (b i64 0))
    (call-leaf context-put c 0 (f64->bits k)) (call-leaf context-keep c 0 view)
    (set! b (call-leaf block-new s (call-leaf call-word (field-get Host input_calls s) (offsetof InputCalls scale)) c))
    (c_release c)
    (cond
      ((= b 0) (call-leaf input-scale s view k))
      ((= (f64-gt damping 0.0) 1)
        (msg view-class (field-get Host animate_with_duration_delay_using_spring_with_damping_initial_spring_velocity_options_animations_completion s)
          2 b 0 0 seconds 0.0 damping velocity))
      (t (msg view-class (field-get Host animate_with_duration_delay_options_animations_completion s) 131074 b 0 0 seconds 0.0 0.0 0.0)))
    (c_block_release b)
    (return 0)))
;; Phase 0 is a touch down, 1 the touch up and 2 the pop of a tap. n may be null.
(def- input-press ((n (ptr Node mut)) (phase i64)) -> i64
  (if (ptr-null? n) (return 0))
  (let ((s (ptr Host mut) (call-leaf host-of n)) (view i64 (field-get Node view n)))
    (if (ptr-null? s) (return 0))
    (let ((c i64 (call-leaf host-hold s)))
      (call-leaf node-retain n)
      (alloca-fixed o (array f64 6)
        (let* ((flags i64 (+ (if (= (bit-and (c_reduce_motion) 255) 0) 0 1)
                            (+ (if (= (field-get Node moving n) 0) 0 2) (if (= (f64-eq (call-leaf get-f (ptr-addr s) view (field-get Host alpha s)) 1.0) 1) 0 8))))
               (plan i64 (l_feedback phase (ptr-field Node props_mask n) (field-get Node kind n) (field-get Node chrome_bits n) flags o))
               (act i64 (if (< plan 0) 0 plan)))
          (if (!= (bit-and act 1) 0) (call-leaf send-f view (field-get Host set_alpha s) (ptr-load-f64 o 0)))
          (if (!= (bit-and act 2) 0) (call-leaf input-scale s view (ptr-load-f64 o 1)))
          (if (!= (bit-and act 4) 0) (call-leaf input-animate s view (ptr-load-f64 o 2) (ptr-load-f64 o 3) (ptr-load-f64 o 4) (ptr-load-f64 o 5)))))
      (call-leaf node-release n)
      (return (call-leaf let-go c)))))
(def- input-button ((self i64) (button i64) (phase i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (ptr-null? s) (return 0))
    (return (call-leaf input-press (call-leaf node-of-view s button) phase))))
(def- on-down ((self i64) (cmd i64) (button i64)) -> i64 (return (call-leaf input-button self button 0)))
(def- on-up ((self i64) (cmd i64) (button i64)) -> i64 (return (call-leaf input-button self button 1)))

;; ---- Touches ----

(def- input-is ((h (ptr Host)) (o i64) (class i64)) -> i64
  (return (bit-and (call-leaf send-1 o (field-get Host is_kind_of_class h) class) 255)))
;; Slot of a recognizer in n, -1 for a stale one.
(def- input-slot ((n (ptr Node)) (g i64)) -> i64
  (let ((i i64 0))
    (while (< i 9) (if (= (call-leaf input-recognizer n i) g) (return i)) (set! i (+ i 1)))
    (return -1)))
(def- input-recognizer ((n (ptr Node)) (i i64)) -> i64 (return (field-at Node recognizers n i)))

;; sender is a recognizer, a refresh control or a button. A pull that no node waits for ends, or it would spin for ever.
(def- on-touch ((self i64) (cmd i64) (sender i64)) -> i64
  (if (= (call-leaf control-main) 0) (return 0))
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (or (ptr-null? s) (= sender 0)) (return 0))
    (let ((c i64 (call-leaf host-hold s)))
      (call-leaf input-touch s self sender)
      (return (call-leaf let-go c)))))
(def- input-touch ((s (ptr Host mut)) (self i64) (sender i64)) -> i64
  (let* ((g i64 (if (= (call-leaf input-is s sender (field-get Host class_uigesture_recognizer s)) 0) 0 sender))
         (pull i64 (if (= (call-leaf input-is s sender (field-get Host class_uirefresh_control s)) 0) 0 sender))
         (view i64 (if (!= g 0) (call-leaf send g (field-get Host view s)) (if (!= pull 0) (call-leaf send pull (field-get Host superview s)) sender)))
         (n (ptr Node mut) (call-leaf node-of-view s view)) (slot i64 -1) (fired i64 0))
    (if (not (ptr-null? n))
      (cond ((!= g 0) (set! slot (call-leaf input-slot n g)))
            ((!= pull 0) (if (= (field-get Node refresh n) pull) (set! slot 10)))
            (t (if (= (field-get Node kind n) 5) (set! slot 9)))))
    (call-leaf node-retain n)
    (if (>= slot 0)
      (let ((tapped i64 (c_retain (field-get Node view n))))
        (set! fired (call-leaf input-fire n slot g self tapped))
        (c_release tapped)))
    (if (= fired 0) (call-leaf send pull (field-get Host end_refreshing s)))
    (call-leaf node-release n)
    (return 0)))
;; Sends the event of a slot. 0 if no handler takes it. Read the original getters in order; a recognizer or view can override them.
(def- input-fire ((n (ptr Node mut)) (slot i64) (g i64) (self i64) (view i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)))
    (if (ptr-null? s) (return 0))
    (let* ((own i64 (call-leaf send view (field-get Host superview s)))
           (parent i64 (c_retain (if (= own 0) (call-leaf send self (field-get Host view s)) own)))
           (fired i64 (call-leaf input-fire-in s (ptr-addr n) slot g view parent)))
      (c_release parent)
      (return fired))))
(def- input-fire-in ((s (ptr Host mut)) (n0 i64) (slot i64) (g i64) (view i64) (parent i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf to-node n0)))
    (alloca-fixed v (array f64 8)
      (alloca-fixed p (array f64 2)
        (if (!= g 0)
          (progn
            (call-leaf point-in s g (field-get Host location_in_view s) view p)
            (ptr-put-f64! v 0 (ptr-load-f64 p 0)) (ptr-put-f64! v 1 (ptr-load-f64 p 1))))
        (if (= slot 3)
          (progn
            (call-leaf point-in s g (field-get Host translation_in_view s) parent p)
            (ptr-put-f64! v 2 (ptr-load-f64 p 0)) (ptr-put-f64! v 3 (ptr-load-f64 p 1))
            (call-leaf point-in s g (field-get Host velocity_in_view s) parent p)
            (ptr-put-f64! v 4 (ptr-load-f64 p 0)) (ptr-put-f64! v 5 (ptr-load-f64 p 1)))))
      (ptr-put-f64! v 6 (if (= slot 2) (call-leaf get-f (ptr-addr s) g (field-get Host scale s)) 1.0))
      (ptr-put-f64! v 7 (ptr-load-f64 (ptr-field Node pinch_start n) 0))
      (alloca-fixed q (array u32 4)
        (let ((event i64 (l_bound_fire slot (call-leaf send g (field-get Host state s)) v q (ptr-field Node handler_0 n))))
          ;; The start of a pinch keeps the scale it started with, bound or not.
          (ptr-put-f64! (ptr-field Node pinch_start n) 0 (ptr-load-f64 v 7))
          (if (= event 0) (return 0))
          (e_send_gesture (field-get Host engine s) (bit-and event 255) (field-get Node id n) (bit-and (shr event 24) 4294967295)
            (e_view_epoch (field-get Host engine s)) q 0)
          (call-leaf effect-flush s)
          (if (and (!= (bit-and event 65536) 0) (= (call-leaf input-same s (ptr-addr n)) 1))
            (if (= (field-get Node view n) view) (call-leaf input-press n 2)))
          (return 1))))))

;; ---- Control edits ----

(def- on-change ((self i64) (cmd i64) (control i64)) -> i64
  (if (= (call-leaf control-main) 0) (return 0))
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (ptr-null? s) (return 0))
    (if (!= (field-get Host suppressed s) 0) (return 0))
    (let ((n (ptr Node mut) (call-leaf node-of-view s control)))
      (if (ptr-null? n) (return 0))
      (let ((c i64 (call-leaf host-hold s)))
        (call-leaf node-retain n)
        (cond ((= (field-get Node kind n) 10) (call-leaf input-toggle n)) ((= (field-get Node kind n) 6) (call-leaf input-text n)))
        (call-leaf node-release n)
        (return (call-leaf let-go c))))))

;; The app may refuse a toggle without changing the property, so the switch goes back to it.
(def- input-toggle ((n (ptr Node mut))) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)) (view i64 (field-get Node view n)) (handler0 i64 (call-leaf handler n 5)))
    (if (ptr-null? s) (return 0))
    (if (!= handler0 0)
      (progn
        (e_send_toggle (field-get Host engine s) (field-get Node id n) handler0 (e_view_epoch (field-get Host engine s)) (call-leaf input-on s view) 0)
        (call-leaf effect-flush s)))
    (if (= (call-leaf input-same s (ptr-addr n)) 0) (return 0))
    (let ((want i64 (if (= (call-leaf prop n 10) 0) 0 1)) (was i64 (field-get Host suppressed s)))
      (if (= (call-leaf input-on s view) want) (return 0))
      (field-put! Host suppressed s 1)
      (call-leaf send-2 view (field-get Host set_on_animated s) want 0)
      (field-put! Host suppressed s was)
      (return 0))))
(def- input-on ((h (ptr Host)) (view i64)) -> i64 (return (if (= (bit-and (call-leaf send view (field-get Host is_on h)) 255) 0) 0 1)))

;; The text of a field at +1, never 0 but without memory.
(def- input-copy ((h (ptr Host)) (field i64)) -> i64
  (let ((text i64 (call-leaf send field (field-get Host text h))))
    (if (= text 0) (return (call-leaf input-string 0)))
    (return (call-leaf send text (field-get Host copy h)))))
;; An edit gets the next even revision of the field. Text that an input method still composes is not sent: its commit is another edit. A
;; text that is too long or not UTF-8, and one that the engine refuses, is taken back. When revisions run out the app gets a new
;; viewport, which numbers everything again.
(def- input-text ((n (ptr Node mut))) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)) (field i64 (field-get Node view n)) (handler0 i64 (call-leaf handler n 4)) (rc i64 -1))
    (if (or (ptr-null? s) (= handler0 0)) (return 0))
    (if (!= (call-leaf send field (field-get Host marked_text_range s)) 0) (return 0))
    (let* ((text i64 (call-leaf input-copy s field)) (d i64 (call-leaf send-1 text (field-get Host data_using_encoding s) 4))
           (size i64 (if (= d 0) -1 (call-leaf send d (field-get Host length s)))) (old i64 (field-get Node text_local n))
           (rev i64 (l_text_rev (call-leaf prop n 13) old size)))
      (c_release text)
      (if (> rev 0)
        (progn
          (field-put! Node text_local n rev)
          (set! rc (e_send_text (field-get Host engine s) (field-get Node id n) handler0 (e_view_epoch (field-get Host engine s)) rev
                     (call-leaf send d (field-get Host bytes s)) size 0))))
      (if (= rc 0)
        (progn
          (if (= (call-leaf input-same s (ptr-addr n)) 1) (call-leaf input-commit n))
          (return (call-leaf effect-flush s))))
      (if (= (call-leaf input-same s (ptr-addr n)) 0) (return 0))
      (field-put! Node text_local n old)
      (call-leaf input-revert n)
      (if (< rev 0)
        (progn
          (set! rc (call-leaf control-viewport (field-get Host controller s) 1))
          (if (!= rc 0) (call-leaf log-number (call-leaf input-string 1) rc))))
      (return 0))))
;; What the field shows is what the engine has. The turn may have changed it again.
(def- input-commit ((n (ptr Node mut))) -> i64
  (let ((text i64 (call-leaf input-copy (call-leaf host-of n) (field-get Node view n))))
    (c_store (ptr-field Node committed_text n) text)
    (c_release text)
    (return 0)))
(def- input-revert ((n (ptr Node mut))) -> i64
  (let* ((s (ptr Host mut) (call-leaf host-of n)) (was i64 (field-get Host suppressed s)) (old i64 (field-get Node committed_text n))
         (text i64 (if (= old 0) (call-leaf input-string 0) (c_retain old))))
    (field-put! Host suppressed s 1)
    (call-leaf send-1 (field-get Node view n) (field-get Host set_text s) text)
    (field-put! Host suppressed s was)
    (c_release text)
    (return 0)))

;; ---- Methods ----

(const-cstr input-methods "buttonTouchDown: v@:@ buttonTouchUp: v@:@ touchFired: v@:@ controlChanged: v@:@ ")
(struct-layout InputCalls
  (down (c-fn ((self i64) (cmd i64) (button i64)) -> i64))
  (up (c-fn ((self i64) (cmd i64) (button i64)) -> i64))
  (touch (c-fn ((self i64) (cmd i64) (sender i64)) -> i64))
  (change (c-fn ((self i64) (cmd i64) (control i64)) -> i64))
  (scale (c-fn ((b i64)) -> i64)))
(def- to-input-calls ((p c-ptr)) -> (ptr InputCalls mut) (return (ptr-cast p (ptr InputCalls mut))))
;; Adds the methods to the controller's class. 0, or -1.
(def- host_input_methods ((m (ptr Host mut))) -> i64
  (let ((p i64 (c_calloc 1 (sizeof InputCalls))))
    (if (= p 0) (return -1))
    (field-put! Host input_calls m p)
    (let ((t0 (ptr InputCalls mut) (call-leaf to-input-calls p)))
      (field-put! InputCalls down t0 (leaf-addr on-down)) (field-put! InputCalls up t0 (leaf-addr on-up))
      (field-put! InputCalls touch t0 (leaf-addr on-touch)) (field-put! InputCalls change t0 (leaf-addr on-change))
      (field-put! InputCalls scale t0 (leaf-addr on-input-scale)))
    (return (call-leaf add-methods (field-get Host controller_class m) (call-leaf to-words p) input-methods 4))))
