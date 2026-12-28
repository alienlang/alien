;;; ext/touch/ios/host/host_visual.als -- Property changes that may animate.
;;; Source: AMUIKitHost.m 390-438. Direct writes use no animation context or block.

;; 1 if the app may animate now: not in a bulk update, full reset or held-back change.
(def- host_visual_motion ((s (ptr Host mut))) -> i64
  (if (ptr-null? s) (return 0))
  (let ((e i64 (field-get Host engine s)))
    (return (if (or (!= (field-get Host still s) 0) (!= (bit-and (e_bulk_update e) 255) 0) (!= (bit-and (e_full_reset e) 255) 0)) 0 1))))

;; 1 while UIKit runs an animation on a layer.
(def- visual-layer-animated ((s (ptr Host)) (layer0 i64)) -> i64
  (return (if (= (call-leaf send (call-leaf send layer0 (field-get Host animation_keys s)) (field-get Host count s)) 0) 0 1)))
;; The same for a view whose properties can animate at all: only then does writing an equal value again change what is seen, and only then
;; is UIKit asked.
(def- visual-running ((n (ptr Node)) (s (ptr Host))) -> i64
  (if (or (= (field-get Node framed n) 0) (<= (call-leaf prop n 27) 0)) (return 0))
  (return (call-leaf visual-layer-animated s (call-leaf send (field-get Node view n) (field-get Host layer s)))))
(def- visual-animatable ((n (ptr Node)) (s (ptr Host))) -> i64
  (if (or (<= (call-leaf prop n 27) 0) (= (field-get Node framed n) 0) (!= (field-get Host theme_switching s) 0)) (return 0))
  (return (call-leaf host_visual_motion (call-leaf to-host (ptr-addr s)))))

;; A retiring animation must not write a different view recycled under the same node ID.
(def- visual-node ((s (ptr Host)) (c i64)) -> (ptr Node mut)
  (return (call-leaf find-serial s (call-leaf context-word c 0) (call-leaf context-word c 1))))

;; UIKit runs this change as the animator starts. Transforms read the node's target, not a borrowed stack buffer.
(def- visual-change ((b i64)) -> i64
  (let* ((c i64 (call-leaf block-context b)) (owner i64 (call-leaf context-hold c)) (s (ptr Host mut) (call-leaf state-of owner)))
    (if (not (ptr-null? s))
      (let ((n (ptr Node mut) (call-leaf visual-node s c)) (op i64 (call-leaf context-word c 2)))
        (if (not (ptr-null? n))
          (let ((v i64 (field-get Node view n)))
            (call-leaf node-retain n)
            (cond
              ((= op 1) (call-leaf send-1 v (field-get Host set_background_color s) (call-leaf context-object c 0)))
              ((= op 8) (call-leaf send-f v (field-get Host set_alpha s) (bits->f64 (call-leaf context-word c 3))))
              ((= (field-get Node move_gen n) (call-leaf context-word c 3))
                (alloca-fixed target (array f64 6) (call-leaf node-xform n target) (call-leaf set-transform s v target))))
            (call-leaf node-release n)))))
    (return (call-leaf let-go owner))))

;; Only completion of the latest transform clears the feedback hold.
(def- visual-complete ((b i64) (position i64)) -> i64
  (let* ((c i64 (call-leaf block-context b)) (owner i64 (call-leaf context-hold c)) (s (ptr Host mut) (call-leaf state-of owner)))
    (if (not (ptr-null? s))
      (let ((n (ptr Node mut) (call-leaf visual-node s c)))
        (if (and (not (ptr-null? n)) (= (field-get Node move_gen n) (call-leaf context-word c 3)))
          (field-put! Node moving n 0))))
    (return (call-leaf let-go owner))))

;; CGVector consumes two FP registers after mass, stiffness and damping on arm64.
(struct-layout VisualSpringMsg (f (c-fn ((o i64) (sel i64) (mass f64) (k f64) (d f64) (x f64) (y f64)) -> i64)))

;; A +1 timing provider, or 0 when UIKit can't allocate it.
(def- visual-timing ((s (ptr Host)) (mode i64) (k f64) (d f64)) -> i64
  (if (= mode 1)
    (return (call-fn-ptr (field-get VisualSpringMsg f (ptr-cast (ptr-cast s (ptr void)) (ptr VisualSpringMsg)))
              (call-leaf send (field-get Host class_uispring_timing_parameters s) (field-get Host alloc s))
              (field-get Host init_with_mass_stiffness_damping_initial_velocity s) 1.0 k d 0.0 0.0)))
  (return (call-leaf send-1 (call-leaf send (field-get Host class_uicubic_timing_parameters s) (field-get Host alloc s))
            (field-get Host init_with_animation_curve s) (if (= mode 2) 3 0))))

;; Every step takes 0 for a failure of the one before: messages, contexts and releases all do nothing with it.
;; Try to schedule the requested property animation. Failure falls back to the same direct property write.
(def- visual-animate ((n (ptr Node)) (s (ptr Host)) (op i64) (value i64)) -> i64
  (if (= (call-leaf visual-animatable n s) 0) (return 0))
  (alloca-fixed ap (array f64 3)
    (let ((mode i64 (l_anim_plan (call-leaf prop n 27) (call-leaf prop n 28)
                     (+ (if (= op 23) 0 2) (if (= (bit-and (c_reduce_motion) 255) 0) 0 4)) ap)))
      (if (<= mode 0) (return 0))
      (let* ((timing i64 (call-leaf visual-timing s mode (ptr-load-f64 ap 1) (ptr-load-f64 ap 2)))
             (anim i64 (if (= timing 0) 0 (msg (call-leaf send (field-get Host class_uiview_property_animator s) (field-get Host alloc s))
                         (field-get Host init_with_duration_timing_parameters s) timing 0 0 0 (ptr-load-f64 ap 0) 0.0 0.0 0.0)))
             (c i64 (if (= anim 0) 0 (call-leaf context-new s)))
             (calls i64 (field-get Host visual_calls s)))
        (c_release timing)
        (call-leaf context-put c 0 (field-get Node id n))
        (call-leaf context-put c 1 (field-get Node serial n))
        (call-leaf context-put c 2 op)
        (if (= op 1) (call-leaf context-keep c 0 value) (call-leaf context-put c 3 value))
        (let* ((changes i64 (call-leaf block-new s (call-leaf call-word calls (offsetof VisualCalls change)) c))
               (done i64 (if (!= op 23) 0 (call-leaf block-new s (call-leaf call-word calls (offsetof VisualCalls done)) c)))
               (ok i64 (if (or (= changes 0) (and (= op 23) (= done 0))) 0 1)))
          (c_release c)
          (if (= ok 1)
            (progn
              (call-leaf send-1 anim (field-get Host add_animations s) changes)
              (if (!= done 0) (call-leaf send-1 anim (field-get Host add_completion s) done))
              (call-leaf send anim (field-get Host start_animation s))))
          (c_block_release changes) (c_block_release done)
          (c_release anim)
          (return ok))))))

;; Writes a new alpha, and an equal one too while an animation runs.
(def- host_visual_alpha ((n (ptr Node mut)) (alpha f64)) -> i64
  (if (ptr-null? n) (return -1))
  (let ((s (ptr Host mut) (call-leaf host-of n)) (v i64 (field-get Node view n)))
    (if (ptr-null? s) (return -1))
    (if (and (= (f64-eq (call-leaf get-f (ptr-addr s) v (field-get Host alpha s)) alpha) 1) (= (call-leaf visual-running n s) 0)) (return 0))
    (if (= (call-leaf visual-animate n s 8 (f64->bits alpha)) 0) (call-leaf send-f v (field-get Host set_alpha s) alpha))
    (return 0)))

;; Background can write directly without reading current UIKit state.
(def- host_visual_background ((n (ptr Node mut)) (color0 i64)) -> i64
  (if (ptr-null? n) (return -1))
  (let ((s (ptr Host mut) (call-leaf host-of n)) (v i64 (field-get Node view n)))
    (if (ptr-null? s) (return -1))
    (if (= (call-leaf visual-animate n s 1 color0) 0) (call-leaf send-1 v (field-get Host set_background_color s) color0))
    (return 0)))

;; Apply a changed transform; if disabling animations, discard an in-flight layer transform first.
(def- host_visual_transform ((n (ptr Node mut))) -> i64
  (if (ptr-null? n) (return -1))
  (let* ((s (ptr Host mut) (call-leaf host-of n)) (v i64 (field-get Node view n)) (gen i64 (+ (field-get Node move_gen n) 1)))
    (if (ptr-null? s) (return -1))
    (alloca-fixed target (array f64 6)
      (call-leaf node-xform n target)
      (let* ((layer0 i64 (if (= (field-get Node framed n) 0) 0 (call-leaf send v (field-get Host layer s))))
             (running i64 (call-leaf visual-layer-animated s layer0)))
        (if (and (= running 1) (<= (call-leaf prop n 27) 0))
          (let ((key i64 (call-leaf call-word (field-get Host visual_calls s) (offsetof VisualCalls transform_key))))
            (call-leaf send-1 layer0 (field-get Host remove_animation_for_key s) key)
            (set! running (call-leaf visual-layer-animated s layer0))))
        (field-put! Node move_gen n gen)
        (field-put! Node moving n 0)
        (if (and (= running 0) (= (call-leaf transform-is s v target) 1)) (return 0))
        (field-put! Node moving n 1)
        (if (= (call-leaf visual-animate n s 23 gen) 0)
          (progn (field-put! Node moving n 0) (call-leaf set-transform s v target)))
        (return 0)))))

;; The callback table also owns the immutable transform animation key; direct writes need no NSString allocation.
(struct-layout VisualCalls
  (change (c-fn ((b i64)) -> i64)) (done (c-fn ((b i64) (position i64)) -> i64)) (transform_key i64))
(def- to-visual-calls ((p c-ptr)) -> (ptr VisualCalls mut) (return (ptr-cast p (ptr VisualCalls mut))))
(const-cstr visual-transform-key "transform")
(def- visual-setup ((h (ptr Host mut))) -> i64
  (let ((w i64 (c_calloc 1 (sizeof VisualCalls))))
    (if (= w 0) (return -1))
    (let ((key i64 (c_string 0 visual-transform-key 134217984)) (p (ptr VisualCalls mut) (call-leaf to-visual-calls w)))
      (if (= key 0) (progn (c_free w) (return -1)))
      (field-put! VisualCalls change p (leaf-addr visual-change))
      (field-put! VisualCalls done p (leaf-addr visual-complete))
      (field-put! VisualCalls transform_key p key)
      (field-put! Host visual_calls h w)
      (return 0))))
