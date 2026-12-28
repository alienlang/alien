;;; Navigation overlays, sheet controllers, and alert cards.

;; AmIosPresentation: UIKit borrows this only for the duration of the operation.
(struct-layout Presentation (screen_id u32) (root_node_id u32) (kind u8) (title i64) (title_len u16))

;; A draft owns its new UIKit objects before it changes the live stack. Its weak-node key is checked again at mount.
;; Motion owns its target and underlay independently. A copied block keeps only its context.
(struct-layout PresMotion
  (target i64) (under i64) (animator i64) (go i64) (plan i64)
  (alpha0 f64) (x0 f64) (u0 f64) (shadow f64) (radius f64) (shadow_x f64) (duration f64) (card_y f64))
(struct-layout PresDraft
  (motion PresMotion) (overlay i64) (sheet i64) (body i64) (delegate i64)
  (root_id i64) (serial i64) (screen_id u32) (tx u8))

(def- pres-draft-at ((p c-ptr)) -> (ptr PresDraft mut) (return (ptr-cast p (ptr PresDraft mut))))
(def- pres-motion-at ((p c-ptr)) -> (ptr PresMotion mut) (return (ptr-cast p (ptr PresMotion mut))))
(def- pres-words ((p c-ptr)) -> (ptr u32) (return (ptr-cast p (ptr u32))))
(def- pres-records ((p c-ptr)) -> (ptr Presentation) (return (ptr-cast p (ptr Presentation))))

;; Entry i of the stack, 0 outside it: a native sheet has no overlay.
(def- pres-overlay ((s (ptr Host)) (i i64)) -> i64
  (return (if (u< i 8) (field-at Host modals s i) 0)))
(def- pres-sheet ((s (ptr Host)) (i i64)) -> i64
  (return (if (u< i 8) (field-at Host sheets s i) 0)))
(def- pres-epoch ((s (ptr Host)) (i i64)) -> i64
  (return (if (u< i 8) (field-at Host screen_epochs s i) 0)))
(def- pres-put-id ((s (ptr Host mut)) (i i64) (id i64)) -> i64
  (if (= i 0) (field-put! Host screen_id_0 s id) (field-at-put! Host screen_ids_rest s (- i 1) id))
  (return 0))

;; UIKit consumes the six doubles through host_geom, not through a by-value Alien return.
(def- pres-transform ((s (ptr Host mut)) (v i64) (scale f64) (x f64) (y f64)) -> i64
  (alloca-fixed six (array f64 6)
    (ptr-put-f64! six 0 scale) (ptr-put-f64! six 1 0.0) (ptr-put-f64! six 2 0.0)
    (ptr-put-f64! six 3 scale) (ptr-put-f64! six 4 x) (ptr-put-f64! six 5 y)
    (return (call-leaf set-transform s v six))))

;; An animation may outlive the controller. Only its held views are needed in the completion.
(def- pres-motion-done ((b i64) (position i64)) -> i64
  (let* ((h (ptr Host mut) (call-leaf table)) (c i64 (call-leaf block-context b)) (v i64 (call-leaf context-object c 0)))
    (if (ptr-null? h) (return 0))
    (if (!= (bit-and (call-leaf context-word c 0) 1024) 0)
      (call-leaf send v (field-get Host remove_from_superview h))
      (call-leaf send-f32 (ptr-addr h) (call-leaf send v (field-get Host layer h)) (field-get Host set_shadow_opacity h) 0.0))
    (return 0)))

;; The end values of a motion. UIKit runs this while the motion starts, so the controller is there; without it there is nothing to show.
(def- pres-motion-go ((b i64)) -> i64
  (let* ((c i64 (call-leaf block-context b)) (controller i64 (call-leaf context-hold c))
         (s (ptr Host mut) (call-leaf state-of controller)))
    (if (not (ptr-null? s))
      (let ((f i64 (call-leaf context-word c 0)) (v i64 (call-leaf context-object c 0)) (u i64 (call-leaf context-object c 1)))
        (if (!= (bit-and f 512) 0)
          (progn (call-leaf send-f v (field-get Host set_alpha s) 1.0) (call-leaf pres-transform s u 1.0 0.0 0.0))
          (progn
            (if (!= (bit-and f 32) 0) (call-leaf send-f v (field-get Host set_alpha s) (bits->f64 (call-leaf context-word c 1))))
            (if (!= (bit-and f 64) 0) (call-leaf pres-transform s v 1.0 (bits->f64 (call-leaf context-word c 2)) 0.0))
            (if (!= (bit-and f 128) 0) (call-leaf pres-transform s u 1.0 (bits->f64 (call-leaf context-word c 3)) 0.0))))))
    (return (call-leaf let-go controller))))

;; Fill the copied blocks and animator without changing anything on the screen. m0 is raw because s and m may both be mutable.
(def- pres-motion-build ((s (ptr Host)) (m0 i64) (alpha1 f64) (x1 f64) (u1 f64) (damping f64)) -> i64
  (let* ((m (ptr PresMotion mut) (call-leaf pres-motion-at m0)) (plan i64 (field-get PresMotion plan m))
         (c i64 (call-leaf context-new s)) (calls i64 (field-get Host present_calls s)))
    (call-leaf context-keep c 0 (field-get PresMotion target m)) (call-leaf context-keep c 1 (field-get PresMotion under m))
    (call-leaf context-put c 0 plan) (call-leaf context-put c 1 (f64->bits alpha1))
    (call-leaf context-put c 2 (f64->bits x1)) (call-leaf context-put c 3 (f64->bits u1))
    (let* ((go i64 (call-leaf block-new s (call-leaf call-word calls (offsetof PresentCalls go)) c))
           (done i64 (if (and (!= go 0) (= (bit-and plan 768) 0))
                       (call-leaf block-new s (call-leaf call-word calls (offsetof PresentCalls done)) c) 0)))
      (c_release c)
      (field-put! PresMotion go m go)
      (if (or (= go 0) (and (= (bit-and plan 768) 0) (= done 0))) (return -7))
      (if (= (bit-and plan 256) 0)
        (let* ((a i64 (call-leaf send (field-get Host class_uiview_property_animator s) (field-get Host alloc s)))
               (anim i64 (msg a (field-get Host init_with_duration_damping_ratio_animations s) go 0 0 0
                           (ptr-load-f64 (ptr-field PresMotion duration m) 0) damping 0.0 0.0)))
          (if (!= done 0) (call-leaf send-1 anim (field-get Host add_completion s) done))
          (field-put! PresMotion animator m anim)
          (c_block_release done)
          (if (= anim 0) (return -7))))
      (return 0))))

;; Take a snapshot for a pop; otherwise the overlay itself is the moving view. Missing snapshot or reduce motion skips animation.
(def- pres-nav-motion ((s (ptr Host)) (m0 i64) (v i64) (under i64) (tx i64) (width f64) (flags i64)) -> i64
  (alloca-fixed row (array f64 11)
    (let* ((m (ptr PresMotion mut) (call-leaf pres-motion-at m0)) (pop i64 (bit-and flags 1))
           (a i64 (l_nav_anim (bit-or flags (if (= (bit-and (c_reduce_motion) 255) 0) 0 4)) tx width row))
           (target i64 (if (<= a 0) 0 (if (= pop 0) v (call-leaf send v (field-get Host snapshot_view_after_screen_updates s))))))
      (field-put! PresMotion under m (c_retain under))
      (if (= target 0) (return 0))
      (field-put! PresMotion target m (c_retain target))
      (field-put! PresMotion plan m (bit-or a (if (= pop 0) 0 1024)))
      (ptr-put-f64! (ptr-field PresMotion alpha0 m) 0 (ptr-load-f64 row 0))
      (ptr-put-f64! (ptr-field PresMotion x0 m) 0 (ptr-load-f64 row 2))
      (ptr-put-f64! (ptr-field PresMotion u0 m) 0 (ptr-load-f64 row 4))
      (ptr-put-f64! (ptr-field PresMotion duration m) 0 (ptr-load-f64 row 6))
      (ptr-put-f64! (ptr-field PresMotion shadow m) 0 (ptr-load-f64 row 8))
      (ptr-put-f64! (ptr-field PresMotion radius m) 0 (ptr-load-f64 row 9))
      (ptr-put-f64! (ptr-field PresMotion shadow_x m) 0 (ptr-load-f64 row 10))
      (return (call-leaf pres-motion-build s m0 (ptr-load-f64 row 1) (ptr-load-f64 row 3) (ptr-load-f64 row 5) (ptr-load-f64 row 7))))))

;; Starts a motion. A pop without one only puts the underlay back. A pop's snapshot is mounted first, out of touch and accessibility.
(def- pres-motion-start ((s (ptr Host mut)) (m0 i64) (host i64) (outgoing i64)) -> i64
  (let* ((m (ptr PresMotion mut) (call-leaf pres-motion-at m0)) (f i64 (field-get PresMotion plan m))
         (v i64 (field-get PresMotion target m)) (under i64 (field-get PresMotion under m)))
    (if (= v 0) (return (call-leaf pres-transform s under 1.0 0.0 0.0)))
    (if (!= (bit-and f 1024) 0)
      (let ((r (ptr f64 mut) (call-leaf fetch-kept s (offsetof Host get_frame) outgoing)))
        (call-leaf send-f4 v (field-get Host set_frame s) (ptr-load-f64 r 0) (ptr-load-f64 r 1) (ptr-load-f64 r 2) (ptr-load-f64 r 3))
        (call-leaf send-1 v (field-get Host set_user_interaction_enabled s) 0)
        (call-leaf send-1 v (field-get Host set_accessibility_elements_hidden s) 1)
        (call-leaf send-1 host (field-get Host add_subview s) v)))
    (if (!= (bit-and f 512) 0)
      (progn
        (call-leaf send-f v (field-get Host set_alpha s) 0.0)
        (call-leaf pres-transform s under (ptr-load-f64 (ptr-field PresMotion x0 m) 0) 0.0 (ptr-load-f64 (ptr-field PresMotion card_y m) 0)))
      (progn
        (if (!= (bit-and f 2) 0) (call-leaf send-f v (field-get Host set_alpha s) (ptr-load-f64 (ptr-field PresMotion alpha0 m) 0)))
        (if (!= (bit-and f 4) 0) (call-leaf pres-transform s v 1.0 (ptr-load-f64 (ptr-field PresMotion x0 m) 0) 0.0))
        (if (!= (bit-and f 8) 0)
          (let ((ly i64 (call-leaf send v (field-get Host layer s)))
                (black i64 (call-leaf send (field-get Host class_uicolor s) (field-get Host black_color s))))
            (call-leaf send-1 ly (field-get Host set_shadow_color s) (call-leaf send black (field-get Host cgcolor s)))
            (call-leaf send-f32 (ptr-addr s) ly (field-get Host set_shadow_opacity s) (f64->f32 (ptr-load-f64 (ptr-field PresMotion shadow m) 0)))
            (call-leaf send-f ly (field-get Host set_shadow_radius s) (ptr-load-f64 (ptr-field PresMotion radius m) 0))
            (call-leaf send-f2 ly (field-get Host set_shadow_offset s) (ptr-load-f64 (ptr-field PresMotion shadow_x m) 0) 0.0)))
        (if (!= (bit-and f 16) 0) (call-leaf pres-transform s under 1.0 (ptr-load-f64 (ptr-field PresMotion u0 m) 0) 0.0))))
    (if (!= (bit-and f 256) 0)
      (msg (field-get Host class_uiview s) (field-get Host animate_with_duration_delay_options_animations_completion s)
        131072 (field-get PresMotion go m) 0 0 (ptr-load-f64 (ptr-field PresMotion duration m) 0) 0.0 0.0 0.0)
      (call-leaf send (field-get PresMotion animator m) (field-get Host start_animation s)))
    (return 0)))

;; Release all prepared references. The animator (or UIKit) owns any copies already scheduled.
(def- pres-draft-free ((p i64)) -> i64
  (let ((d (ptr PresDraft mut) (call-leaf pres-draft-at p)) (m (ptr PresMotion mut) (call-leaf pres-motion-at p)))
    (c_release (field-get PresMotion animator m)) (c_block_release (field-get PresMotion go m))
    (c_release (field-get PresMotion target m)) (c_release (field-get PresMotion under m))
    (c_release (field-get PresDraft delegate d)) (c_release (field-get PresDraft body d))
    (c_release (field-get PresDraft sheet d)) (c_release (field-get PresDraft overlay d))
    (return 0)))

;; Assemble ordinary UIKit views at +1. CGRect's four doubles are passed in FP registers on arm64.
(def- pres-view ((s (ptr Host)) (cls i64) (x f64) (y f64) (w f64) (h f64)) -> i64
  (return (call-leaf send-f4 (call-leaf send cls (field-get Host alloc s)) (field-get Host init_with_frame s) x y w h)))

(const-cstr pres-dismiss-title "Dismiss")
(const-cstr pres-back-title "Back")
(const-cstr pres-empty-title "")
(const-cstr pres-detent-name "alien.sheet.large")

;; A title borrowed from the engine becomes an owned NSString. Empty or malformed text follows S's empty fallback.
(def- pres-title ((s (ptr Host)) (p i64) (len0 i64)) -> i64
  (if (or (= len0 0) (= p 0)) (return (c_string 0 pres-empty-title 134217984)))
  (let ((a i64 (call-leaf send (field-get Host class_nsstring s) (field-get Host alloc s))))
    (if (= a 0) (return 0))
    (let ((title i64 (call-leaf send-3 a (field-get Host init_with_bytes_length_encoding s) p len0 4)))
      (return (if (= title 0) (c_string 0 pres-empty-title 134217984) title)))))

;; Back, Dismiss and backdrop share an action and a tag. Nil means no button can be mounted.
(def- pres-control ((s (ptr Host)) (root i64) (tag0 i64) (which0 i64)) -> i64
  (let* ((title i64 (cond ((= which0 1) (c_string 0 pres-back-title 134217984))
                         ((= which0 2) (c_string 0 pres-dismiss-title 134217984))
                         (t (c_string 0 pres-empty-title 134217984))))
         (button i64 (if (= title 0) 0 (call-leaf send (field-get Host class_uibutton s) (field-get Host new s)))))
    (if (!= button 0)
      (progn
        (call-leaf send-2 button (field-get Host set_title_color_for_state s) (call-leaf send root (field-get Host tint_color s)) 0)
        (call-leaf send-1 button (field-get Host set_tag s) tag0)
        (call-leaf send-2 button (field-get Host set_title_for_state s) title 0)
        (call-leaf send-3 button (field-get Host add_target_action_for_control_events s)
          (field-get Host controller s) (field-get Host dismiss_presentation s) 64)))
    (c_release title)
    (return button)))

;; Keep chrome outside the clipped body. Its safe-area and root extent are handled by host_frame_apply, as in the ObjC host.
(def- pres-body ((s (ptr Host)) (card i64) (x f64) (y f64) (w f64) (h f64) (native i64)) -> i64
  (let ((b i64 (call-leaf pres-view s (field-get Host class_uiscroll_view s) x y w h)))
    (if (= b 0) (return 0))
    (call-leaf send-1 b (field-get Host set_content_inset_adjustment_behavior s) 2)
    (call-leaf send-1 b (field-get Host set_scrolls_to_top s) 0)
    (call-leaf send-1 b (field-get Host set_autoresizing_mask s) 18)
    (call-leaf send-1 b (field-get Host set_clips_to_bounds s) 1)
    (call-leaf send-1 card (field-get Host add_subview s) b)
    (if (!= native 0) (call-leaf send-1 b (field-get Host set_scrolls_to_top s) 1))
    (return b)))

;; A nav root or its direct child can supply the bar; a grandchild cannot.
(def- pres-has-nav ((n (ptr Node))) -> i64
  (if (= (call-leaf chrome-id n) 2) (return 1))
  (let ((i i64 0))
    (while (< i (field-get Node kid_count n))
      (let ((k (ptr Node mut) (call-leaf kid n i)))
        (if (and (not (ptr-null? k)) (= (call-leaf chrome-id k) 2)) (return 1)))
      (set! i (+ i 1)))
    (return 0)))

;; Lays out a stock bar below the top safe area, and the body of its screen below the bar. The page is as tall as the host's view, so the body
;; scrolls to its end. The arguments are UIEdgeInsets of the host's view.
(def- pres-bar-layout ((s (ptr Host mut)) (overlay i64) (bar i64) (body i64) (top f64) (left f64) (bottom f64) (right f64)) -> i64
  (alloca-fixed l (array f64 12)
    (let* ((b (ptr f64 mut) (call-leaf fetch-kept s (offsetof Host get_bounds) overlay))
           (x f64 (ptr-load-f64 b 0)) (y f64 (ptr-load-f64 b 1)) (w f64 (ptr-load-f64 b 2)) (h f64 (ptr-load-f64 b 3)))
      (ptr-put-f64! l 0 w) (ptr-put-f64! l 1 h) (ptr-put-f64! l 2 top) (ptr-put-f64! l 3 left) (ptr-put-f64! l 4 right)
      (l_pres_layout 1 l)
      (call-leaf send-f4 bar (field-get Host set_frame s) (ptr-load-f64 l 0) (ptr-load-f64 l 1) (ptr-load-f64 l 2) (ptr-load-f64 l 3))
      (let* ((from f64 (ptr-load-f64 l 11)) (rest f64 (f64- (f64- h from) bottom)))
        (call-leaf send-f4 body (field-get Host set_frame s) x (f64+ y from) w (if (= (f64-lt 0.0 rest) 1) rest 0.0))
        (call-leaf send-1 body (field-get Host set_scroll_enabled s) 1)
        (return 0)))))

;; An overlay with a stock bar keeps the bar and its body as associated objects, under two addresses of this part's table.
(def- pres-keep-bar ((s (ptr Host)) (overlay i64) (bar i64) (body i64)) -> i64
  (let ((key i64 (field-get Host present_calls s))) (c_mark overlay key bar 1) (c_mark overlay (+ key 8) body 1))
  (return 0))

;; The safe area or the size of the host's view changed. The viewport method calls this before it tells the engine. It sends nothing
;; unless a stock bar is in the stack.
(def- host_present_layout ((s (ptr Host mut)) (top f64) (left f64) (bottom f64) (right f64)) -> i64
  (if (ptr-null? s) (return -1))
  (let ((i i64 0) (key i64 (field-get Host present_calls s)))
    (while (< i (field-get Host modal_count s))
      (let* ((overlay i64 (c_retain (call-leaf pres-overlay s i))) (bar i64 (c_marked overlay key)))
        (if (!= bar 0) (call-leaf pres-bar-layout s overlay bar (c_marked overlay (+ key 8)) top left bottom right))
        (c_release overlay))
      (set! i (+ i 1)))
    (return 0)))

;; AM_PROP_NAV_TRANSITION of n changed: a later pop reads it from the tag of n's overlay, if n is a screen of the stack. Under a stock
;; bar the overlay holds n's body, else n's own view.
(def- host_present_transition ((n (ptr Node mut)) (tx i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)) (i i64 0))
    (if (ptr-null? s) (return -1))
    (let* ((body i64 (call-leaf node-body n)) (above i64 (call-leaf send body (field-get Host superview s)))
           (overlay i64 (if (= above 0) (call-leaf send (field-get Node view n) (field-get Host superview s)) above)))
      (while (< i (field-get Host modal_count s))
        (if (= (call-leaf pres-overlay s i) overlay) (call-leaf send-1 overlay (field-get Host set_tag s) (bit-and tx 255)))
        (set! i (+ i 1)))
      (c_release body)
      (return 0))))

;; The title, the button and the body, framed by the card's own size. A bar's screen has its body in the overlay, where pres-bar-layout
;; frames it. 0, or -7 with nothing added.
(def- pres-card-kids ((s (ptr Host mut)) (d0 i64) (root i64) (card i64) (overlay i64) (tag0 i64) (kind i64)
                       (masks i64) (text i64) (len0 i64) (alert-width f64)) -> i64
  (alloca-fixed k (array f64 12)
    (let ((r (ptr f64 mut) (call-leaf fetch-kept s (offsetof Host get_bounds) card)))
      (ptr-put-f64! k 0 (ptr-load-f64 r 2)) (ptr-put-f64! k 1 (ptr-load-f64 r 3)))
    (ptr-put-f64! k 2 alert-width)
    (l_pres_layout (bit-or kind 16) k)
    (let* ((label i64 (call-leaf pres-view s (field-get Host class_uilabel s)
                        (ptr-load-f64 k 0) (ptr-load-f64 k 1) (ptr-load-f64 k 2) (ptr-load-f64 k 3)))
           (title i64 (if (= label 0) 0 (call-leaf pres-title s text len0)))
           (button i64 (if (= title 0) 0 (call-leaf pres-control s root tag0 (if (= kind 1) 1 2))))
           (body i64 (if (= button 0) 0 (call-leaf pres-body s (if (= kind 1) overlay card)
                       (ptr-load-f64 k 8) (ptr-load-f64 k 9) (ptr-load-f64 k 10) (ptr-load-f64 k 11) 0))))
      (if (!= body 0)
        (progn
          (call-leaf send-1 label (field-get Host set_autoresizing_mask s) (bit-and (shr masks 8) 255))
          (if (!= (shr masks 24) 0) (call-leaf send-1 label (field-get Host set_text_alignment s) 1))
          (call-leaf send-1 label (field-get Host set_text s) title)
          (call-leaf send-f4 button (field-get Host set_frame s)
            (ptr-load-f64 k 4) (ptr-load-f64 k 5) (ptr-load-f64 k 6) (ptr-load-f64 k 7))
          (call-leaf send-1 button (field-get Host set_autoresizing_mask s) (bit-and (shr masks 16) 255))
          (call-leaf send-1 card (field-get Host add_subview s) label)
          (call-leaf send-1 card (field-get Host add_subview s) button)
          (field-put! PresDraft body (call-leaf pres-draft-at d0) body)))
      (c_release button) (c_release title) (c_release label)
      (return (if (= body 0) -7 0)))))

;; Adds the bar of a nav screen, or the card of a sheet or alert over its backdrop, to an overlay that is not on the screen yet.
(def- pres-card ((s (ptr Host mut)) (d0 i64) (root i64) (tag0 i64) (kind i64) (text i64) (len0 i64) (animate i64)) -> i64
  (alloca-fixed l (array f64 12)
    (let* ((d (ptr PresDraft mut) (call-leaf pres-draft-at d0)) (overlay i64 (field-get PresDraft overlay d)) (bottom f64 0.0) (right f64 0.0))
      (let ((b (ptr f64 mut) (call-leaf fetch-kept s (offsetof Host get_bounds) overlay)))
        (ptr-put-f64! l 0 (ptr-load-f64 b 2)) (ptr-put-f64! l 1 (ptr-load-f64 b 3)))
      (let ((safe (ptr f64 mut) (call-leaf fetch-kept s (offsetof Host get_safe_insets) root)))
        (ptr-put-f64! l 2 (ptr-load-f64 safe 0)) (ptr-put-f64! l 3 (ptr-load-f64 safe 1)) (ptr-put-f64! l 4 (ptr-load-f64 safe 3))
        (set! bottom (ptr-load-f64 safe 2)) (set! right (ptr-load-f64 safe 3)))
      (let* ((top f64 (ptr-load-f64 l 2)) (left f64 (ptr-load-f64 l 3)) (masks i64 (l_pres_layout kind l)))
        (if (!= kind 1) (if (!= (call-leaf pres-backdrop s overlay root tag0 (ptr-load-f64 l 4)) 0) (return -7)))
        (let ((card i64 (call-leaf pres-view s (field-get Host class_uiview s)
                          (ptr-load-f64 l 0) (ptr-load-f64 l 1) (ptr-load-f64 l 2) (ptr-load-f64 l 3))))
          (if (= card 0) (return -7))
          (call-leaf send-1 card (field-get Host set_autoresizing_mask s) (bit-and masks 255))
          (call-leaf send-1 card (field-get Host set_background_color s)
            (call-leaf send (field-get Host class_uicolor s)
              (if (= kind 1) (field-get Host secondary_system_background_color s) (field-get Host system_background_color s))))
          (call-leaf send-f (call-leaf send card (field-get Host layer s)) (field-get Host set_corner_radius s) (ptr-load-f64 l 5))
          (let ((rc i64 (call-leaf pres-card-kids s d0 root card overlay tag0 kind masks text len0 (ptr-load-f64 l 10))))
            (if (= rc 0)
              (progn
                (call-leaf send-1 overlay (field-get Host add_subview s) card)
                (if (= kind 1)
                  (progn
                    (call-leaf pres-keep-bar s overlay card (field-get PresDraft body d))
                    (call-leaf pres-bar-layout s overlay card (field-get PresDraft body d) top left bottom right))
                  (if (!= animate 0) (set! rc (call-leaf pres-card-motion s d0 overlay card
                                                 (ptr-load-f64 l 8) (ptr-load-f64 l 9) (ptr-load-f64 l 7) (ptr-load-f64 l 6)))))))
            (c_release card)
            (return rc)))))))
;; The dimmed button behind a card. 0, or -7.
(def- pres-backdrop ((s (ptr Host mut)) (overlay i64) (root i64) (tag0 i64) (alpha f64)) -> i64
  (let ((backdrop i64 (call-leaf pres-control s root tag0 0)))
    (if (= backdrop 0) (return -7))
    (call-leaf send-1 overlay (field-get Host set_background_color s)
      (call-leaf send-f2 (field-get Host class_uicolor s) (field-get Host color_with_white_alpha s) 0.0 alpha))
    (let ((r (ptr f64 mut) (call-leaf fetch-kept s (offsetof Host get_bounds) overlay)))
      (call-leaf send-f4 backdrop (field-get Host set_frame s) (ptr-load-f64 r 0) (ptr-load-f64 r 1) (ptr-load-f64 r 2) (ptr-load-f64 r 3)))
    (call-leaf send-1 backdrop (field-get Host set_autoresizing_mask s) 18)
    (call-leaf send-1 overlay (field-get Host add_subview s) backdrop)
    (c_release backdrop)
    (return 0)))
;; The entry of a card: the overlay fades in, and the card comes from a scale and an offset.
(def- pres-card-motion ((s (ptr Host)) (d0 i64) (overlay i64) (card i64) (scale f64) (y f64) (duration f64) (damping f64)) -> i64
  (let ((m (ptr PresMotion mut) (call-leaf pres-motion-at d0)))
    (field-put! PresMotion target m (c_retain overlay)) (field-put! PresMotion under m (c_retain card))
    (field-put! PresMotion plan m 512)
    (ptr-put-f64! (ptr-field PresMotion x0 m) 0 scale)
    (ptr-put-f64! (ptr-field PresMotion card_y m) 0 y)
    (ptr-put-f64! (ptr-field PresMotion duration m) 0 duration)
    (return (call-leaf pres-motion-build s d0 1.0 0.0 0.0 damping))))

;; A detent resolution context may be asked for its height after the host is gone. It holds only the requested height.
(def- pres-detent ((b i64) (resolver i64)) -> f64
  (let ((h (ptr Host mut) (call-leaf table)))
    (if (ptr-null? h) (return 0.0))
    (let ((requested f64 (bits->f64 (call-leaf context-word (call-leaf block-context b) 0)))
          (max0 f64 (call-leaf get-f (ptr-addr h) resolver (field-get Host maximum_detent_value h))))
      (return (if (= (f64-lt requested max0) 1) requested max0)))))

;; Present just the requested detents. Never put nil in NSArray; a failing block, string or allocation leaves the draft unmounted.
(def- pres-detents ((s (ptr Host)) (sp i64) (height f64) (mode i64)) -> i64
  (let* ((cls i64 (field-get Host class_uisheet_presentation_controller_detent s))
         (ct i64 (call-leaf context-new s)))
    (call-leaf context-put ct 0 (f64->bits (if (= (f64-lt 120.0 height) 1) height 120.0)))
    (let* ((resolver i64 (call-leaf block-new s (call-leaf call-word (field-get Host present_calls s) (offsetof PresentCalls detent)) ct))
           (name i64 (if (= resolver 0) 0 (c_string 0 pres-detent-name 134217984)))
           (large i64 (if (= name 0) 0 (call-leaf send-2 cls (field-get Host custom_detent_with_identifier_resolver s) name resolver)))
           (medium i64 (call-leaf send cls (field-get Host medium_detent s))))
      (c_block_release resolver) (c_release name) (c_release ct)
      (if (or (= large 0) (= medium 0)) (return -7))
      (let ((arr i64 (call-leaf send-1 (field-get Host class_nsmutable_array s) (field-get Host array_with_capacity s) 2)))
        (if (= arr 0) (return -7))
        (if (!= mode 2) (call-leaf send-1 arr (field-get Host add_object s) medium))
        (if (!= mode 1) (call-leaf send-1 arr (field-get Host add_object s) large))
        (call-leaf send-1 sp (field-get Host set_detents s) arr))
      (if (!= (bit-and mode 4) 0)
        (call-leaf send-1 sp (field-get Host set_selected_detent_identifier s) (field-get Host detent_medium s)))
      (call-leaf send-1 sp (field-get Host set_prefers_grabber_visible s) 1)
      (return 0))))

;; A dedicated delegate is retained by the presentation controller, whose delegate property is weak.
;; Return 1 for a prepared native sheet, 0 without a native route, or an error with no mounted view.
(def- pres-sheet-draft ((s (ptr Host mut)) (d0 i64) (height f64) (mode i64) (epoch i64) (slot i64)) -> i64
  (let* ((cls i64 (field-get Host class_uisheet_presentation_controller_detent s))
         (detent i64 (field-get Host custom_detent_with_identifier_resolver s)))
    ;; This selector first appeared in iOS 16, matching the availability check in UIKit's original host.
    (if (= (bit-and (call-leaf send-1 cls (field-get Host responds_to_selector s) detent) 255) 0) (return 0))
    (let ((sheet i64 (call-leaf send (field-get Host class_uiview_controller s) (field-get Host new s))))
      (if (= sheet 0) (return -7))
      (call-leaf send-1 sheet (field-get Host set_modal_presentation_style s) 1)
      (call-leaf send-1 sheet (field-get Host set_modal_in_presentation s) 1)
      (let ((style i64 (call-leaf send (field-get Host controller s) (field-get Host override_user_interface_style s))))
        (if (!= style 0) (call-leaf send-1 sheet (field-get Host set_override_user_interface_style s) style)))
      (let ((sp i64 (call-leaf send sheet (field-get Host sheet_presentation_controller s))))
        (if (= sp 0) (progn (c_release sheet) (return 0)))
        (let* ((d (ptr PresDraft mut) (call-leaf pres-draft-at d0)) (delegate i64 (call-leaf context-new s))
               (v i64 (call-leaf send sheet (field-get Host view s))))
          (field-put! PresDraft sheet d sheet) (field-put! PresDraft delegate d delegate)
          (if (or (= delegate 0) (= v 0)) (return -7))
          (call-leaf context-put delegate 0 epoch) (call-leaf context-put delegate 1 slot)
          (call-leaf context-put delegate 2 (call-leaf send (field-get Host controller s) (field-get Host active_instance_id s)))
          (c_mark sp (field-get Host present_calls s) delegate 1)
          (call-leaf send-1 sp (field-get Host set_delegate s) delegate)
          (call-leaf send-1 v (field-get Host set_background_color s)
            (call-leaf send (field-get Host class_uicolor s) (field-get Host system_background_color s)))
          (let* ((b (ptr f64 mut) (call-leaf fetch-kept s (offsetof Host get_bounds) v))
                 (body i64 (call-leaf pres-body s v (ptr-load-f64 b 0) (ptr-load-f64 b 1) (ptr-load-f64 b 2) (ptr-load-f64 b 3) 1)))
            (if (= body 0) (return -7))
            (field-put! PresDraft body d body))
          (let ((rc i64 (call-leaf pres-detents s sp height mode)))
            (return (if (= rc 0) 1 rc))))))))

;; Prepare an overlay (or native sheet) and its entry motion. d0 is raw because s also has mutable access.
(def- pres-build ((s (ptr Host mut)) (d0 i64) (root i64) (under i64) (text i64) (len0 i64) (route i64) (slot i64)
                   (epoch i64) (kind i64) (has-bar i64) (height f64) (detents i64)) -> i64
  (let ((d (ptr PresDraft mut) (call-leaf pres-draft-at d0)) (nav i64 (bit-and route 3)))
    (if (= nav 2)
      (let ((rc i64 (call-leaf pres-sheet-draft s d0 height detents epoch slot)))
        (if (!= rc 0) (return (if (= rc 1) 0 rc)))))
    (let* ((r (ptr f64 mut) (call-leaf fetch-kept s (offsetof Host get_bounds) root)) (width f64 (ptr-load-f64 r 2))
           (overlay i64 (call-leaf pres-view s (field-get Host class_uiview s)
                          (ptr-load-f64 r 0) (ptr-load-f64 r 1) width (ptr-load-f64 r 3)))
           (tx i64 (field-get PresDraft tx d))
           (tag0 i64 (bit-or (shl (field-get PresDraft screen_id d) 4) (+ slot 1)))
           (animate i64 (if (and (!= (bit-and route 4) 0) (= (bit-and (c_reduce_motion) 255) 0)) 1 0)))
      (if (= overlay 0) (return -7))
      (field-put! PresDraft overlay d overlay)
      (call-leaf send-1 overlay (field-get Host set_autoresizing_mask s) 18)
      (if (= nav 1)
        (progn
          (call-leaf send-1 overlay (field-get Host set_background_color s)
            (call-leaf send (field-get Host class_uicolor s) (field-get Host system_background_color s)))
          (call-leaf send-1 overlay (field-get Host set_tag s) tx)))
      (if (= has-bar 0)
        (let ((rc i64 (call-leaf pres-card s d0 root tag0 kind text len0 animate)))
          (if (!= rc 0) (return rc))))
      (if (and (= nav 1) (!= animate 0)) (return (call-leaf pres-nav-motion s d0 overlay under tx width 0)))
      (return 0))))

;; Puts the node's view into its body, or into the overlay under an authored bar, and shows the draft. 0, -1 if app code destroyed the
;; node meanwhile, or -26 if UIKit threw. After a failure nothing of the draft is left on the screen, and the engine resets the host.
(def- pres-mount ((s (ptr Host mut)) (n0 i64) (d0 i64) (root i64)) -> i64
  (let* ((n (ptr Node mut) (call-leaf to-node n0)) (view i64 (field-get Node view n)) (d (ptr PresDraft mut) (call-leaf pres-draft-at d0))
         (overlay i64 (field-get PresDraft overlay d)) (sheet i64 (field-get PresDraft sheet d)) (body i64 (field-get PresDraft body d)) (rc i64 0))
    (if (= body 0) (call-leaf send-2 overlay (field-get Host insert_subview_at_index s) view 0)
      (progn (c_store_weak (ptr-field Node body_slot n) body) (call-leaf send-1 body (field-get Host add_subview s) view)))
    (call-leaf host_frame_apply n)
    (if (= sheet 0) (call-leaf send-1 root (field-get Host add_subview s) overlay)
      (if (= (field-get Host sheets_leaving s) 0) (set! rc (call-leaf pres-present s sheet))))
    (if (!= (ptr-addr (call-leaf find-serial s (field-get PresDraft root_id d) (field-get PresDraft serial d))) n0) (set! rc -1))
    (if (!= rc 0)
      (progn
        (call-leaf pres-dismiss s sheet)
        (call-leaf send overlay (field-get Host remove_from_superview s))
        (call-leaf send view (field-get Host remove_from_superview s))))
    (return rc)))

;; The controller on top of everything that is presented, at +1.
(def- pres-presenter ((s (ptr Host))) -> i64
  (let* ((presenter i64 (call-leaf host-hold s)) (next i64 (c_retain (call-leaf send presenter (field-get Host presented_view_controller s)))))
    (while (!= next 0)
      (c_release presenter)
      (set! presenter next)
      (set! next (c_retain (call-leaf send presenter (field-get Host presented_view_controller s)))))
    (return presenter)))

;; Presents a native sheet on top of everything: 0, or -26 if UIKit threw.
(def- pres-present ((s (ptr Host)) (sheet i64)) -> i64
  (let* ((presenter i64 (call-leaf pres-presenter s)) (ok i64 (bit-and (c_try_present presenter sheet 1 0) 255)))
    (c_release presenter)
    (return (if (= ok 0) -26 0))))

;; Mounts a draft for the node that is still registered under its id and serial, then enters it in the stack and starts its motion.
(def- pres-publish ((s (ptr Host mut)) (d0 i64) (root i64) (slot i64) (epoch i64)) -> i64
  (let* ((d (ptr PresDraft mut) (call-leaf pres-draft-at d0)) (sheet i64 (field-get PresDraft sheet d)) (overlay i64 (field-get PresDraft overlay d))
         (n (ptr Node mut) (call-leaf find-serial s (field-get PresDraft root_id d) (field-get PresDraft serial d))))
    (if (ptr-null? n) (return -1))
    (call-leaf node-retain n)
    (let ((rc i64 (call-leaf pres-mount s (ptr-addr n) d0 root)))
      (call-leaf node-release n)
      (if (!= rc 0) (return rc)))
    (if (!= sheet 0)
      (let ((i i64 (field-get Host sheet_count s)))
        (field-at-put! Host sheets s i (c_retain sheet)) (field-put! Host sheet_count s (+ i 1))))
    (field-at-put! Host modals s slot (c_retain overlay))
    (field-at-put! Host screen_epochs s slot epoch)
    (call-leaf pres-put-id s slot (field-get PresDraft screen_id d))
    (field-put! Host modal_count s (+ slot 1))
    (if (!= (field-get PresMotion target (call-leaf pres-motion-at d0)) 0)
      (progn
        (call-leaf send overlay (field-get Host layout_if_needed s))
        (call-leaf pres-motion-start s d0 root 0)))
    (return 0)))

;; Takes down a native sheet and all above it: 0, or -26 if UIKit threw. This is the presenter's job. A sheet that is asked itself, and
;; that presents another one, takes down only the other one and stays on the screen. UIKit is not done when this returns, also without an
;; animation, and shows no new sheet before that. So the first dismissal has a completion. Without memory for it nothing waits.
(def- pres-dismiss ((s (ptr Host mut)) (sheet i64)) -> i64
  (let ((presenter i64 (c_retain (call-leaf send sheet (field-get Host presenting_view_controller s)))) (rc i64 0))
    (if (!= presenter 0)
      (let ((left i64 (if (= (field-get Host sheets_leaving s) 0) (call-leaf pres-left-block s) 0)))
        (if (!= left 0) (field-put! Host sheets_leaving s 1))
        (if (= (bit-and (c_try_present presenter 0 0 left) 255) 0)
          (progn (set! rc -26) (if (!= left 0) (field-put! Host sheets_leaving s 0))))
        (c_block_release left)))
    (c_release presenter)
    (return rc)))
(def- pres-left-block ((s (ptr Host))) -> i64
  (let* ((c i64 (call-leaf context-new s))
         (b i64 (if (= c 0) 0 (call-leaf block-new s (call-leaf call-word (field-get Host present_calls s) (offsetof PresentCalls left)) c))))
    (c_release c)
    (return b)))
;; The old sheets are gone: shows those of the stack as it is now that are not up yet. The turn that asked for them has long succeeded, so one
;; that UIKit does not take counts as swiped away: the app hears of it, and its next stack is right again.
(def- pres-left ((b i64)) -> i64
  (let* ((controller i64 (call-leaf context-hold (call-leaf block-context b))) (s (ptr Host mut) (call-leaf state-of controller)) (i i64 0))
    (if (not (ptr-null? s))
      (progn
        (field-put! Host sheets_leaving s 0)
        (while (and (< i (field-get Host sheet_count s)) (= (field-get Host sheets_leaving s) 0))
          (let ((sheet i64 (c_retain (call-leaf pres-sheet s i))))
            (if (= (call-leaf send sheet (field-get Host presenting_view_controller s)) 0)
              (if (!= (call-leaf pres-present s sheet) 0)
                (let ((sp i64 (call-leaf send sheet (field-get Host sheet_presentation_controller s))))
                  (call-leaf pres-swiped (c_marked sp (field-get Host present_calls s)) sheet))))
            (c_release sheet))
          (set! i (+ i 1)))))
    (return (call-leaf let-go controller))))

;; Dismisses every native sheet, and removes each entry above `keep`: the planner keeps none under a sheet. An entry leaves the state
;; before UIKit lets go of it, since that can run app code.
(def- host_present_drop_modals ((s (ptr Host mut)) (keep i64)) -> i64
  (if (ptr-null? s) (return -1))
  (let ((controller i64 (call-leaf host-hold s)) (sheets i64 (field-get Host sheet_count s)) (i i64 0) (rc i64 0))
    (field-put! Host sheet_count s 0)
    (while (< i sheets)
      (let ((sheet i64 (call-leaf pres-sheet s i)))
        (field-at-put! Host sheets s i 0)
        (if (!= (call-leaf pres-dismiss s sheet) 0) (set! rc -26))
        (c_release sheet))
      (set! i (+ i 1)))
    (while (> (field-get Host modal_count s) keep)
      (let* ((top i64 (- (field-get Host modal_count s) 1)) (overlay i64 (call-leaf pres-overlay s top)))
        (field-put! Host modal_count s top)
        (field-at-put! Host modals s top 0) (field-at-put! Host screen_epochs s top 0)
        (call-leaf send overlay (field-get Host remove_from_superview s))
        (c_release overlay)))
    (call-leaf let-go controller)
    (return rc)))

;; One draft's root data, captured before app code. s0 is raw to avoid two mutable typed pointers with unknown origin.
(def- pres-entry ((e (ptr Presentation)) (s0 i64) (d0 i64) (root i64) (under i64) (slot i64) (route i64) (epoch i64)) -> i64
  (let* ((s (ptr Host mut) (call-leaf to-host s0)) (id i64 (field-get Presentation root_node_id e slot))
         (n (ptr Node mut) (call-leaf find-node s id)) (d (ptr PresDraft mut) (call-leaf pres-draft-at d0)))
    (if (or (ptr-null? n) (= (bit-and route 3) 0)) (return -1))
    (if (= (field-get Node view n) 0) (return -1))
    (field-put! PresDraft root_id d id) (field-put! PresDraft serial d (field-get Node serial n))
    (field-put! PresDraft screen_id d (field-get Presentation screen_id e slot))
    (field-put! PresDraft tx d (bit-and (call-leaf prop n 21) 255))
    (return (call-leaf pres-build s d0 root under (field-get Presentation title e slot) (field-get Presentation title_len e slot)
      route slot epoch (field-get Presentation kind e slot) (if (= (bit-and route 3) 1) (call-leaf pres-has-nav n) 0)
      (ptr-load-f64 (ptr-field Node frame_h n) 0) (l_ui_enum 6 (call-leaf prop n 29))))))

;; The plan, negative for a bad stack, with the 3-bit route of each new entry above its flags.
(def- pres-plan ((s (ptr Host)) (entries (ptr Presentation)) (depth i64) (flags i64)) -> i64
  (alloca-fixed route (array u8 8)
    (let ((k i64 0)) (while (< k 8) (ptr-put-u8! route k 0) (set! k (+ k 1))))
    (let ((p i64 (l_pres_plan (call-leaf pres-words (ptr-addr entries)) depth
                   (ptr-field Host screen_id_0 s) (field-get Host modal_count s) flags route)))
      (if (< p 0) (return p))
      ;; Always eight: --verify-ir needs constant bounds.
      (let ((i i64 0))
        (while (< i 8)
          (set! p (bit-or p (shl (bit-and (ptr-load-u8 route i) 7) (+ 12 (* 3 i)))))
          (set! i (+ i 1))))
      (return p))))

;; All UIKit-visible stack changes happen after preflight. Entries is raw because the Host parameter is mutable.
(def- pres-commit ((s (ptr Host mut)) (entries0 i64) (root i64) (base i64) (drafts i64) (depth i64) (epoch i64) (plan i64)) -> i64
  (let ((entries (ptr Presentation) (call-leaf pres-records entries0)) (keep i64 (bit-and plan 255)) (i i64 0))
    (let ((rc i64 (call-leaf host_present_drop_modals s keep)))
      (if (!= (bit-and plan 1024) 0) (call-leaf pres-transform s base 1.0 0.0 0.0))
      (while (and (!= (bit-and plan 256) 0) (< i keep))
        (let ((n (ptr Node mut) (call-leaf find-node s (field-get Presentation root_node_id entries i))))
          (if (not (ptr-null? n))
            (call-leaf send-1 (call-leaf pres-overlay s i) (field-get Host set_tag s) (bit-and (call-leaf prop n 21) 255))))
        (set! i (+ i 1)))
      (set! i keep)
      (while (and (= rc 0) (< i depth))
        (set! rc (call-leaf pres-publish s (+ drafts (* (+ (- i keep) 1) (sizeof PresDraft))) root i epoch))
        (set! i (+ i 1)))
      (if (!= rc 0) (call-leaf host_present_drop_modals s keep))
      (set! i 0)
      (while (< i (field-get Host modal_count s))
        (call-leaf send-1 (call-leaf pres-overlay s i) (field-get Host set_accessibility_view_is_modal s)
          (if (= (+ i 1) (field-get Host modal_count s)) 1 0))
        (set! i (+ i 1)))
      (return rc))))

;; Rebuild, append, or pop using the pure planner. Allocation failures precede removal of any live entry. op-present has checked the
;; arguments and holds the controller. No second call can arrive meanwhile: the engine is busy and refuses every turn that UIKit's
;; callbacks start.
(def- host_present_show ((s (ptr Host mut)) (entries (ptr Presentation)) (depth i64) (epoch i64)) -> i64
  (let* ((controller i64 (field-get Host controller s)) (engine i64 (field-get Host engine s))
         (anim i64 (if (and (= (field-get Host still s) 0) (= (bit-and (e_bulk_update engine) 255) 0)
                           (= (bit-and (e_full_reset engine) 255) 0)) 1 0))
         (loaded i64 (call-leaf send controller (field-get Host view_if_loaded s)))
         (f i64 (bit-or anim (bit-or (if (and (= (field-get Host profile s) 2) (!= (call-leaf send loaded (field-get Host window s)) 0)) 2 0)
                               (if (= (field-get Host sheet_count s) 0) 0 4))))
         (pl i64 (call-leaf pres-plan s entries depth f))
         (keep i64 (bit-and pl 255)))
    (if (< pl 0) (return -1))
    (let* ((drafts i64 (c_calloc (+ (- depth keep) 1) (sizeof PresDraft))) (i i64 keep) (rc i64 0)
           (top i64 (c_retain (call-leaf send controller (field-get Host top_presentation_overlay s))))
           (root i64 (c_retain (call-leaf send controller (field-get Host view s))))
           (base i64 (c_retain (field-get Host root_view s)))
           (under i64 (if (= top 0) base top)))
      (if (= drafts 0) (set! rc -7))
      (if (and (= root 0) (!= depth 0)) (set! rc -1))
      (while (and (= rc 0) (< i depth))
        (let* ((d0 i64 (+ drafts (* (+ (- i keep) 1) (sizeof PresDraft))))
               (d (ptr PresDraft mut) (call-leaf pres-draft-at d0)))
          (set! rc (call-leaf pres-entry entries (ptr-addr s) d0 root under i
                      (bit-and (shr pl (+ 12 (* 3 i))) 7) epoch))
          (set! under (field-get PresDraft overlay d))
          (if (= under 0) (set! under base)))
        (set! i (+ i 1)))
      (if (and (= rc 0) (!= (bit-and pl 512) 0))
        (let ((r (ptr f64 mut) (call-leaf fetch-kept s (offsetof Host get_bounds) root)) (below i64 (call-leaf pres-overlay s (- keep 1))))
          (set! rc (call-leaf pres-nav-motion s drafts top (if (= below 0) base below)
                      (bit-and (call-leaf send top (field-get Host tag s)) 255) (ptr-load-f64 r 2) (if (= anim 0) 3 1)))
          (if (= rc 0) (call-leaf pres-motion-start s drafts root top))))
      (if (= rc 0)
        (set! rc (call-leaf pres-commit s (ptr-addr entries) root base drafts depth epoch pl)))
      (if (!= drafts 0)
        (progn
          (set! i 0)
          (while (<= i (- depth keep)) (call-leaf pres-draft-free (+ drafts (* i (sizeof PresDraft)))) (set! i (+ i 1)))
          (c_free drafts)))
      (c_release top) (c_release root) (c_release base)
      (return rc))))

;; Keep public accessors distinct from the internal state, so subclasses can override them.
(def- on-top-tag ((self i64) (cmd i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (ptr-null? s) (return 0))
    (return (l_modal_tag (ptr-field Host screen_id_0 s) (field-get Host modal_count s)))))
(def- on-top-overlay ((self i64) (cmd i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (ptr-null? s) (return 0))
    (return (call-leaf pres-overlay s (- (field-get Host modal_count s) 1)))))
(def- on-top-sheet ((self i64) (cmd i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (ptr-null? s) (return 0))
    (return (call-leaf pres-sheet s (- (field-get Host sheet_count s) 1)))))
(def- on-epoch ((self i64) (cmd i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (ptr-null? s) (return 0))
    (return (call-leaf pres-epoch s (- (field-get Host modal_count s) 1)))))
(def- on-instance ((self i64) (cmd i64)) -> i64 (return 0))

;; Asks the engine to go back to `depth` entries. The engine refuses a stale epoch, and the app may keep the screen: then the next tap or
;; swipe must ask again, so nothing here remembers that one was sent.
(def- pres-pop ((s (ptr Host)) (epoch i64) (depth i64)) -> i64
  (let ((controller i64 (call-leaf host-hold s)))
    (e_send_dismiss (field-get Host engine s) epoch depth 0)
    (call-leaf send controller (field-get Host dispatch_committed_effects s))
    (return (call-leaf let-go controller))))

;; A swipe on a native sheet, with the instance and epoch of its push. The opt-in Kit overrides this method.
(def- on-dismiss-sheet ((self i64) (cmd i64) (sheet i64) (instance i64) (epoch i64) (depth i64)) -> i64
  (if (= (call-leaf control-main) 0) (return 0))
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (or (ptr-null? s) (= sheet 0)) (return 0))
    (let ((c i64 (call-leaf host-hold s)))
      (if (= sheet (call-leaf send self (field-get Host top_presentation_sheet s)))
        (if (= instance (call-leaf send self (field-get Host active_instance_id s)))
          (call-leaf pres-pop s (bit-and epoch 4294967295) (bit-and depth 4294967295))))
      (return (call-leaf let-go c)))))

;; The sheet's delegate is a context, which UIKit asks even if a subclass of the host is a delegate itself.
(def- pres-sheet-attempt ((self i64) (cmd i64) (pc i64)) -> i64
  (let ((h (ptr Host mut) (call-leaf table)))
    (return (call-leaf pres-swiped self (call-leaf send pc (field-get Host presented_view_controller h))))))
;; Tells the controller that this sheet goes. c is the context that pres-sheet-draft gave it.
(def- pres-swiped ((c i64) (sheet i64)) -> i64
  (let* ((owner i64 (call-leaf context-hold c)) (s (ptr Host mut) (call-leaf state-of owner)))
    (if (not (ptr-null? s))
      (msg owner (field-get Host dismiss_sheet_instance_epoch_depth s) sheet (call-leaf context-word c 2) (call-leaf context-word c 0) (call-leaf context-word c 1)
        0.0 0.0 0.0 0.0))
    (return (call-leaf let-go owner))))

;; Back, Dismiss and the backdrop. A tag can repeat after a rebuild, so the sender must also lie in the overlay that its tag names.
(def- on-dismiss ((self i64) (cmd i64) (sender i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (ptr-null? s) (return 0))
    (if (= (call-leaf control-main) 0) (return 0))
    (let ((c i64 (call-leaf host-hold s)))
      (call-leaf dismiss-held s sender)
      (return (call-leaf let-go c)))))
(def- dismiss-held ((s (ptr Host mut)) (sender i64)) -> i64
  (let* ((slot i64 (l_dismiss (ptr-field Host screen_id_0 s) (field-get Host modal_count s) (call-leaf send sender (field-get Host tag s))))
         (overlay i64 (call-leaf pres-overlay s slot)))
    (if (= overlay 0) (return 0))
    (if (= (bit-and (call-leaf send-1 sender (field-get Host is_descendant_of_view s) overlay) 255) 0) (return 0))
    (return (call-leaf pres-pop s (bit-and (e_view_epoch (field-get Host engine s)) 4294967295) slot))))

(const-cstr present-methods "topPresentationTag q@: topPresentationOverlay @@: topPresentationSheet @@: presentationEpoch I@: activeInstanceId Q@: dismissSheet:instance:epoch:depth: v@:@QII dismissPresentation: v@:@ ")
(const-cstr sheet-methods "presentationControllerDidAttemptToDismiss: v@:@ ")
(const-cstr sheet-protocol "UISheetPresentationControllerDelegate")
(struct-layout PresentCalls
  (top_tag (c-fn ((self i64) (cmd i64)) -> i64))
  (top_overlay (c-fn ((self i64) (cmd i64)) -> i64))
  (top_sheet (c-fn ((self i64) (cmd i64)) -> i64))
  (epoch (c-fn ((self i64) (cmd i64)) -> i64))
  (instance (c-fn ((self i64) (cmd i64)) -> i64))
  (dismiss_sheet (c-fn ((self i64) (cmd i64) (sheet i64) (instance i64) (epoch i64) (depth i64)) -> i64))
  (dismiss (c-fn ((self i64) (cmd i64) (sender i64)) -> i64))
  (sheet_attempt (c-fn ((self i64) (cmd i64) (pc i64)) -> i64))
  (go (c-fn ((b i64)) -> i64))
  (done (c-fn ((b i64) (position i64)) -> i64))
  (detent (c-fn ((b i64) (ctx i64)) -> f64))
  (left (c-fn ((b i64)) -> i64)))
(def- to-present-calls ((p c-ptr)) -> (ptr PresentCalls mut) (return (ptr-cast p (ptr PresentCalls mut))))
;; Register the distinct sheet delegate, block functions and public methods once, before UIKit starts.
(def- host_present_methods ((m (ptr Host mut))) -> i64
  (let ((p i64 (c_calloc 1 (sizeof PresentCalls))))
    (if (= p 0) (return -1))
    (field-put! Host present_calls m p)
    (let ((t0 (ptr PresentCalls mut) (call-leaf to-present-calls p)))
      (field-put! PresentCalls top_tag t0 (leaf-addr on-top-tag)) (field-put! PresentCalls top_overlay t0 (leaf-addr on-top-overlay))
      (field-put! PresentCalls top_sheet t0 (leaf-addr on-top-sheet)) (field-put! PresentCalls epoch t0 (leaf-addr on-epoch))
      (field-put! PresentCalls instance t0 (leaf-addr on-instance)) (field-put! PresentCalls dismiss_sheet t0 (leaf-addr on-dismiss-sheet))
      (field-put! PresentCalls dismiss t0 (leaf-addr on-dismiss)) (field-put! PresentCalls sheet_attempt t0 (leaf-addr pres-sheet-attempt))
      (field-put! PresentCalls go t0 (leaf-addr pres-motion-go)) (field-put! PresentCalls done t0 (leaf-addr pres-motion-done))
      (field-put! PresentCalls detent t0 (leaf-addr pres-detent)) (field-put! PresentCalls left t0 (leaf-addr pres-left)))
    (let ((ctx i64 (field-get Host context_class m)))
      (call-leaf adopt ctx (c_protocol sheet-protocol))
      (if (!= (call-leaf add-methods ctx (call-leaf to-words (+ p (offsetof PresentCalls sheet_attempt))) sheet-methods 1) 0) (return -1)))
    (if (!= (call-leaf chrome-work-prepare m) 0) (return -1))
    (return (call-leaf add-methods (field-get Host controller_class m) (call-leaf to-words p) present-methods 7))))
