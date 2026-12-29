;;; Semantic chrome roles: style, blur, root theme and layout.

;; The low byte of chrome_bits is the role id; the high bits encode ownership and tint.
(def- chrome-id ((n (ptr Node))) -> i64 (return (bit-and (field-get Node chrome_bits n) 255)))

;; The UIColor of a color code of the style leaf. A system color stays dynamic: it follows light and dark.
(def- chrome-rgba ((s (ptr Host)) (code i64) (alpha f64)) -> i64
  (let* ((class i64 (field-get Host class_uicolor s))
         (sel i64 (cond ((= code 1) (field-get Host clear_color s)) ((= code 2) (field-get Host system_blue_color s))
                       ((= code 3) (field-get Host secondary_system_fill_color s)) ((= code 4) (field-get Host white_color s))
                       ((= code 5) (field-get Host separator_color s)) (t (field-get Host black_color s))))
         (color0 i64 (call-leaf send class sel)))
    (return (if (= (f64-lt alpha 1.0) 1) (call-leaf send-f color0 (field-get Host color_with_alpha_component s) alpha) color0))))

;; The CGColor lives as long as the UIColor, which the pool keeps until UIKit has it.
(def- chrome-cgcolor ((s (ptr Host)) (code i64) (alpha f64)) -> i64
  (return (call-leaf send (call-leaf chrome-rgba s code alpha) (field-get Host cgcolor s))))

;; Size only the blur view. A nav extends above its bounds, a short tabbar below its bounds, and a tall tabbar floats.
(def- chrome-blur-frame ((s (ptr Host mut)) (v i64) (id i64) (blur i64)) -> i64
  (alloca-fixed r (array f64 7)
    ;; Copy the geometry scratch before the next read; the verifier cannot follow a stack buffer through bounds' nested call.
    (let* ((ly i64 (call-leaf send v (field-get Host layer s)))
           (root i64 (call-leaf send (field-get Host controller s) (field-get Host view_if_loaded s))))
      (let ((b (ptr f64 mut) (call-leaf fetch-kept s (offsetof Host get_bounds) v)))
        (ptr-put-f64! r 0 (ptr-load-f64 b 0)) (ptr-put-f64! r 1 (ptr-load-f64 b 1))
        (ptr-put-f64! r 2 (ptr-load-f64 b 2)) (ptr-put-f64! r 3 (ptr-load-f64 b 3)))
      (let ((insets (ptr f64 mut) (call-leaf fetch-kept s (offsetof Host get_safe_insets) root)))
        (ptr-put-f64! r 4 (ptr-load-f64 insets 0)) (ptr-put-f64! r 5 (ptr-load-f64 insets 2)))
      (ptr-put-f64! r 6 (call-leaf get-f (ptr-addr s) ly (field-get Host corner_radius s)))
        (let ((mode i64 (l_chrome_frame_v2 id r)) (layer0 i64 (call-leaf send blur (field-get Host layer s))))
          (if (= mode 3)
            (progn
              (call-leaf send-1 layer0 (field-get Host set_corner_curve s) (field-get Host curve_continuous s))
              (call-leaf send-f layer0 (field-get Host set_border_width s) 0.5)
              (call-leaf send-1 layer0 (field-get Host set_border_color s) (call-leaf chrome-cgcolor s 5 0.35))))
          (if (>= mode 3)
            (progn (call-leaf send-f layer0 (field-get Host set_corner_radius s) (ptr-load-f64 r 4))
                   (call-leaf send-1 blur (field-get Host set_clips_to_bounds s) 1)))
          (return (call-leaf send-f4 blur (field-get Host set_frame s)
                    (ptr-load-f64 r 0) (ptr-load-f64 r 1) (ptr-load-f64 r 2) (ptr-load-f64 r 3)))))))

;; Called by the frame path. Plain views return without a message.
(def- host_chrome_sync_layout ((n (ptr Node mut))) -> i64
  (if (ptr-null? n) (return 0))
  (let ((tint i64 (if (and (= (field-get Node tinted n) 0) (!= (bit-and (field-get Node chrome_bits n) 1024) 0)) 1 0)))
    (if (and (= tint 0) (= (field-get Node blur n) 0)) (return 0))
    (let ((s (ptr Host mut) (call-leaf host-of n)))
      (if (ptr-null? s) (return 0))
      (let ((controller i64 (call-leaf host-hold s)))
        (call-leaf node-retain n)
        (if (!= tint 0)
          (let ((ink i64 (call-leaf host_tint_for n))) (call-leaf host_tint_apply n ink) (field-put! Node tinted n 1)))
        (let ((blur i64 (c_retain (field-get Node blur n))))
          (if (!= blur 0)
            (let ((v i64 (field-get Node view n)) (id i64 (call-leaf chrome-id n)))
              (call-leaf chrome-blur-frame s v id blur)))
          (c_release blur))
        (call-leaf node-release n)
        (return (call-leaf let-go controller))))))

;; UIKit blur style numbers: SystemMaterial, SystemChromeMaterial, SystemUltraThinMaterialDark.
(def- chrome-make-blur ((s (ptr Host)) (kind i64)) -> i64
  (let* ((style i64 (cond ((= kind 1) 8) ((= kind 2) 10) (t 16)))
         (effect i64 (call-leaf send-1 (field-get Host class_uiblur_effect s) (field-get Host effect_with_style s) style)))
    (if (= effect 0) (return 0))
    (return (call-leaf send-1 (call-leaf send (field-get Host class_uivisual_effect_view s) (field-get Host alloc s))
              (field-get Host init_with_effect s) effect))))

;; Projects the layer style of the node at at-n. s is its host or null. blur is its new blur view, or 0 if it needs none or has its own.
(def- chrome-style ((s (ptr Host)) (at-n i64) (dark i64) (blur i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf to-node at-n)))
    (if (ptr-null? s) (return 0))
    (alloca-fixed row (array f64 7)
      (let ((f i64 (l_chrome_style (call-leaf chrome-id n) dark row)))
        (if (< f 0) (return 0))
        (let* ((v i64 (field-get Node view n)) (ly i64 (call-leaf send v (field-get Host layer s)))
               (border i64 (bit-and (shr f 3) 7)) (shadow i64 (bit-and (shr f 6) 7)))
          (if (!= (bit-and f 32768) 0) (call-leaf send-1 v (field-get Host set_clips_to_bounds s) 0))
          (if (!= (bit-and f 7) 0)
            (call-leaf send-1 v (field-get Host set_background_color s) (call-leaf chrome-rgba s (bit-and f 7) (ptr-load-f64 row 0))))
          (if (!= (bit-and f 2048) 0) (call-leaf send-f ly (field-get Host set_border_width s) (ptr-load-f64 row 1)))
          (if (!= border 0) (call-leaf send-1 ly (field-get Host set_border_color s) (call-leaf chrome-cgcolor s border (ptr-load-f64 row 2))))
          (if (!= shadow 0)
            (progn
              (call-leaf send-1 ly (field-get Host set_shadow_color s) (call-leaf chrome-cgcolor s shadow 1.0))
              (call-leaf send-f ly (field-get Host set_shadow_radius s) (ptr-load-f64 row 4))
              (call-leaf send-f2 ly (field-get Host set_shadow_offset s) 0.0 (ptr-load-f64 row 5))))
          (if (!= (bit-and f 4096) 0) (call-leaf send-f32 (ptr-addr s) ly (field-get Host set_shadow_opacity s) (f64->f32 (ptr-load-f64 row 3))))
          (if (!= (bit-and f 8192) 0) (call-leaf send-f ly (field-get Host set_corner_radius s) (ptr-load-f64 row 6)))
          (if (!= (bit-and f 16384) 0) (call-leaf send-1 ly (field-get Host set_corner_curve s) (field-get Host curve_continuous s)))
          (if (!= blur 0)
            (progn
              (call-leaf send-1 blur (field-get Host set_user_interaction_enabled s) 0)
              (call-leaf send-2 v (field-get Host insert_subview_at_index s) blur 0)
              (c_store (ptr-field Node blur n) blur)))
          (if (!= (bit-and (field-get Node chrome_bits n) 1024) 0)
            (let ((ink i64 (call-leaf host_tint_for n))) (call-leaf host_tint_apply n ink) (field-put! Node tinted n 0)))
          (if (!= (bit-and f 65536) 0) (call-leaf host_chrome_sync_layout n))
          (return 0))))))

;; The next main-queue turn re-enables animation and refreshes status bar style, unless the controller went away.
(def- chrome-theme-done ((c i64)) -> i64
  (let* ((controller i64 (call-leaf context-hold c)) (s (ptr Host mut) (call-leaf state-of controller)))
    (if (not (ptr-null? s))
      (progn
        (field-put! Host theme_switching s 0)
        (call-leaf send controller (field-get Host set_needs_status_bar_appearance_update s))))
    (call-leaf let-go controller)
    (c_release c)
    (return 0)))

;; Restyle cards in the current registry. Fetch each next node afresh, as a setter can change the registry.
(def- chrome-theme-cards ((s (ptr Host mut)) (dark i64)) -> i64
  (let ((i i64 (call-leaf registry-next s 0)))
    (while (>= i 0)
      (let ((n (ptr Node mut) (call-leaf to-node (call-leaf entry-node s i))))
        (if (and (not (ptr-null? n)) (= (call-leaf chrome-id n) 10))
          (progn (call-leaf node-retain n) (call-leaf chrome-style s (ptr-addr n) dark 0) (call-leaf node-release n))))
      (set! i (call-leaf registry-next s (+ i 1))))
    (return 0)))

;; Presented controllers are not children of the host. Give existing native sheets the same explicit page override.
(def- chrome-theme-sheets ((s (ptr Host)) (style i64)) -> i64
  (let ((i i64 0))
    (while (< i (field-get Host sheet_count s))
      (let ((sheet i64 (c_retain (field-at Host sheets s i))))
        (call-leaf send-1 sheet (field-get Host set_override_user_interface_style s) style)
        (c_release sheet))
      (set! i (+ i 1)))
    (return 0)))

;; Page color chooses the override and the canvas. Change both outside implicit layer animations.
(def- host_chrome_root_theme ((n (ptr Node mut)) (dark i64)) -> i64
  (if (ptr-null? n) (return -1))
  (let ((s (ptr Host mut) (call-leaf host-of n)))
    (if (ptr-null? s) (return -1))
    (let* ((controller i64 (call-leaf host-hold s)) (style i64 (if (= dark 0) 1 2))
           (changed i64 (if (= (call-leaf send controller (field-get Host override_user_interface_style s)) style) 0 1))
           (work i64 (if (= changed 0) 0 (call-leaf context-new s)))
           (tx i64 (field-get Host class_catransaction s)))
      (if (and (!= changed 0) (= work 0)) (progn (call-leaf let-go controller) (return -7)))
      (call-leaf node-retain n)
      (let ((canvas i64 (call-leaf send (field-get Host class_uicolor s)
                          (if (= dark 0) (field-get Host system_grouped_background_color s) (field-get Host black_color s)))))
        (call-leaf send tx (field-get Host begin s))
        (call-leaf send-1 tx (field-get Host set_disable_actions s) 1)
        (if (!= changed 0)
          (progn
            (field-put! Host theme_switching s 1)
            (call-leaf send-1 controller (field-get Host set_override_user_interface_style s) style)
            (call-leaf chrome-theme-sheets s style)
            (call-leaf later s work 0 (call-leaf chrome-theme-callback s))))
        (call-leaf send-1 (call-leaf send controller (field-get Host view s)) (field-get Host set_background_color s) canvas)
        (call-leaf send-1 (field-get Node view n) (field-get Host set_background_color s) canvas)
        (if (!= changed 0) (call-leaf chrome-theme-cards s (if (= dark 0) 0 1)))
        (call-leaf send tx (field-get Host commit s)))
      (call-leaf node-release n)
      (return (call-leaf let-go controller)))))

;; What chrome-uncover does with the bytes of a source, called by with-data.
(def- chrome-source-work ((n0 i64) (p i64) (text (slice u8))) -> i64
  (let ((n (ptr Node mut) (call-leaf to-node n0))) (return (call-leaf host_image_source n p text))))

(struct-layout ChromeCalls
  (source (c-fn ((n i64) (p i64) (text (slice u8))) -> i64))
  (theme (c-fn ((c i64)) -> i64)))
(def- chrome-calls-at ((p c-ptr)) -> (ptr ChromeCalls mut) (return (ptr-cast p (ptr ChromeCalls mut))))
(def- chrome-theme-callback ((s (ptr Host))) -> (c-fn ((c i64)) -> i64)
  (return (field-get ChromeCalls theme (call-leaf chrome-calls-at (field-get Host chrome_calls s)))))

;; Installed with the other Part C callbacks. The table does not keep a node or a string.
(def- chrome-work-prepare ((s (ptr Host mut))) -> i64
  (let ((p i64 (c_calloc 1 (sizeof ChromeCalls))))
    (if (= p 0) (return -7))
    (let ((t0 (ptr ChromeCalls mut) (call-leaf chrome-calls-at p)))
      (field-put! ChromeCalls source t0 (leaf-addr chrome-source-work))
      (field-put! ChromeCalls theme t0 (leaf-addr chrome-theme-done)))
    (field-put! Host chrome_calls s p)
    (return 0)))

;; A burst symbol covered the image of n: shows that again, from its source, or else the placeholder. The NSData keeps the bytes alive.
(def- chrome-uncover ((s (ptr Host)) (n (ptr Node)) (view i64)) -> i64
  (let* ((n0 i64 (ptr-addr n))
         (data i64 (c_retain (call-leaf send-1 (field-get Node source n) (field-get Host data_using_encoding s) 4)))
         (rc i64 0))
    (call-leaf send-1 view (field-get Host set_image s) 0)
    (if (!= data 0) (set! rc (call-leaf with-data s (field-get Host chrome_calls s) n0 (field-get Node source_prop n) data)))
    (c_release data)
    (if (and (= (ptr-addr (call-leaf find-serial s (field-get Node id n) (field-get Node serial n))) n0)
             (= (call-leaf send view (field-get Host image s)) 0))
      (call-leaf host_image_placeholder (call-leaf to-node n0)))
    (return rc)))

;; Gives the layer the node's own radius and border again, and the class's defaults for everything else.
(def- chrome-reset-layer ((s (ptr Host mut)) (n0 i64) (v i64) (dl i64)) -> i64
  (let* ((n (ptr Node mut) (call-leaf to-node n0)) (ly i64 (call-leaf send v (field-get Host layer s))))
    (call-leaf send-1 v (field-get Host set_clips_to_bounds s) (if (= (field-get Node clips n) 0) 0 1))
    (call-leaf send-f ly (field-get Host set_corner_radius s) (f64/ (i64->f64 (call-leaf prop n 5)) 16.0))
    (call-leaf send-1 ly (field-get Host set_corner_curve s)
      (if (= (call-leaf prop-set n 5) 0) (call-leaf send dl (field-get Host corner_curve s)) (field-get Host curve_continuous s)))
    (call-leaf send-f ly (field-get Host set_border_width s) (f64/ (i64->f64 (call-leaf prop n 6)) 16.0))
    (call-leaf send-1 ly (field-get Host set_border_color s)
      (if (= (call-leaf prop-set n 7) 0) (call-leaf send dl (field-get Host border_color s))
        (call-leaf send (call-leaf color s (call-leaf prop n 7)) (field-get Host cgcolor s))))
    (call-leaf send-f32 (ptr-addr s) ly (field-get Host set_shadow_opacity s) 0.0)
    (call-leaf send-1 ly (field-get Host set_shadow_color s) (call-leaf send dl (field-get Host shadow_color s)))
    (call-leaf send-f ly (field-get Host set_shadow_radius s) (call-leaf get-f (ptr-addr s) dl (field-get Host shadow_radius s)))
    (let ((off (ptr f64 mut) (call-leaf fetch-kept s (offsetof Host get_shadow_offset) dl)))
      (call-leaf send-f2 ly (field-get Host set_shadow_offset s) (ptr-load-f64 off 0) (ptr-load-f64 off 1)))
    (return 0)))

;; Clears the role. -1 if the replay of a covered image destroyed the node, and -7 without a view to read the class's defaults from.
;; The replay sets the clipping of a photo, which is not what the app last asked for: its value comes back after it.
(def- chrome-clear-held ((n (ptr Node mut)) (n0 i64)) -> i64
  (let* ((s (ptr Host mut) (call-leaf host-of n)) (old i64 (field-get Node chrome_bits n)) (clips i64 (field-get Node clips n))
         (v i64 (field-get Node view n)) (d i64 (call-leaf unused-like s v)) (rc i64 0))
    (if (= d 0) (return -7))
    (call-leaf send (field-get Node blur n) (field-get Host remove_from_superview s))
    (c_store (ptr-field Node blur n) 0)
    (c_store (ptr-field Node chrome_role n) 0)
    (field-put! Node chrome_bits n 0) (field-put! Node tinted n 0)
    (call-leaf send-1 v (field-get Host set_background_color s)
      (if (= (call-leaf prop-set n 1) 0) (call-leaf send d (field-get Host background_color s)) (call-leaf color s (call-leaf prop n 1))))
    (if (and (= (bit-and old 255) 11) (= (field-get Node kind n) 7)) (set! rc (call-leaf chrome-uncover s n v)))
    (if (!= (ptr-addr (call-leaf find-serial s (field-get Node id n) (field-get Node serial n))) n0) (return -1))
    (field-put! Node clips n clips)
    (call-leaf chrome-reset-layer s n0 v (call-leaf send d (field-get Host layer s)))
    (if (!= (bit-and old 1024) 0)
      (let ((tint i64 (call-leaf host_tint_active (call-leaf to-node (field-get Node parent n)))))
        (if (= tint 0) (call-leaf host_tint_restore n) (call-leaf host_tint_apply n tint))))
    (return rc)))

;; Remove semantic chrome and reveal the view's own properties again.
(def- host_chrome_clear_role ((n (ptr Node mut))) -> i64
  (if (ptr-null? n) (return -1))
  (if (= (field-get Node chrome_role n) 0) (return 0))
  (let ((s (ptr Host mut) (call-leaf host-of n)))
    (if (ptr-null? s) (return -1))
    (let ((controller i64 (call-leaf host-hold s)))
      (call-leaf node-retain n)
      (let ((rc i64 (call-leaf chrome-clear-held n (ptr-addr n))))
        (call-leaf node-release n)
        (call-leaf let-go controller)
        (return rc)))))

;; The role planner says whether to allocate a new blur before clearing the old role.
(def- chrome-blur-kind ((bits0 i64) (dark i64)) -> i64
  (alloca-fixed row (array f64 7)
    (let ((flags i64 (l_chrome_style (bit-and bits0 255) dark row)))
      (return (if (< flags 0) 0 (bit-and (shr flags 9) 3))))))

;; Change a role and apply it under the current page appearance. Only a burst image replaces the node's own image.
(def- chrome-role-held ((n (ptr Node mut)) (role i64) (utf8 (slice u8))) -> i64
  (let* ((s (ptr Host mut) (call-leaf host-of n)) (controller i64 (field-get Host controller s))
         (same i64 (bit-and (call-leaf send-1 (field-get Node chrome_role n) (field-get Host is_equal_to_string s) role) 255))
         (cb i64 (l_chrome_bits utf8))
         (dark i64 (if (= (call-leaf send controller (field-get Host override_user_interface_style s)) 2) 1 0))
         (kind i64 (if (= same 0) (call-leaf chrome-blur-kind cb dark) 0))
         (blur i64 (if (= kind 0) 0 (call-leaf chrome-make-blur s kind)))
         (rc i64 0))
    (if (and (!= kind 0) (= blur 0)) (return -7))
    (if (= same 0)
      (progn
        (set! rc (call-leaf host_chrome_clear_role n))
        (if (= rc 0) (progn (c_store (ptr-field Node chrome_role n) role) (field-put! Node chrome_bits n cb)))))
    (if (= rc 0)
      (progn
        (call-leaf chrome-style (call-leaf host-of n) (ptr-addr n) dark blur)
        (if (and (= (bit-and cb 255) 1) (!= (call-leaf prop-set n 1) 0))
          (let ((want i64 (l_rgba_dark (call-leaf prop n 1)))) (set! rc (call-leaf host_chrome_root_theme n want))))
        (if (and (= (bit-and cb 255) 11) (= (field-get Node kind n) 7))
          (call-leaf send-1 (field-get Node view n) (field-get Host set_image s) (call-leaf host_image_symbol s utf8 2)))))
    (c_release blur)
    (return rc)))

;; Keep the incoming role as well as n; clearing an old role can invoke image code.
(def- host_chrome_apply_role ((n (ptr Node mut)) (role i64) (utf8 (slice u8))) -> i64
  (if (ptr-null? n) (return -1))
  (let ((s (ptr Host mut) (call-leaf host-of n)))
    (if (ptr-null? s) (return -1))
    (let ((controller i64 (call-leaf host-hold s)) (kept i64 (c_retain role)))
      (call-leaf node-retain n)
      (let ((rc i64 (call-leaf chrome-role-held n kept utf8)))
        (call-leaf node-release n)
        (c_release kept)
        (call-leaf let-go controller)
        (return rc)))))
