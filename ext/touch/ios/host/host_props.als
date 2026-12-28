;;; ext/touch/ios/host/host_props.als -- Property operations.
;;; Source: AMUIKitHost.m 727-812 and 917-1021. The route leaf owns protocol and UIKit enum values.

;; Pack presence bits without querying UIKit.
(def- prop-flag ((value i64) (flag i64)) -> i64 (return (if (= value 0) 0 flag)))
(def- prop-pt ((q4 i64)) -> f64 (return (f64/ (i64->f64 q4) 16.0)))

;; A one-child accessible parent can use the label as its own caption.
(def- props-parent-sync ((n (ptr Node))) -> i64
  (let ((p (ptr Node mut) (call-leaf to-node (field-get Node parent n))))
    (if (and (not (ptr-null? p)) (= (field-get Node kid_count p) 1)) (return (call-leaf host_access_sync p)))
    (return 0)))

;; New nonzero z values and removals of the last nonzero value affect sibling placement.
(def- props-z ((n (ptr Node mut)) (delta i64)) -> i64
  (let ((parent (ptr Node mut) (call-leaf to-node (field-get Node parent n))))
    (if (ptr-null? parent) (return 0))
    (let ((i i64 (call-leaf kid-index parent (ptr-addr n))))
      (if (< i 0) (return 0))
      (field-put! Node z_count parent (+ (field-get Node z_count parent) delta))
      (return (call-leaf host_frame_place parent (ptr-addr n) i)))))

;; Project a routed integer to a view. Caller owns the node and controller, and restores suppression.
(def- props-project ((n (ptr Node mut)) (x i64) (r i64) (old_mask i64)) -> i64
  (let* ((s (ptr Host mut) (call-leaf host-of n)) (v i64 (field-get Node view n))
         (op i64 (bit-and r 255)) (arg i64 (sar r 16)) (b i64 (bit-and (shr r 8) 1)) (alt i64 (bit-and (shr r 9) 1)))
    (if (ptr-null? s) (return -1))
    (cond
      ((and (= op 1) (= alt 1)) (call-leaf host_chrome_root_theme n b))
      ((or (= op 1) (= op 2) (= op 7))
        (let ((c i64 (call-leaf color s x)))
          (if (= c 0) (return -7))
          (cond ((= op 1) (call-leaf host_visual_background n c))
                ((= op 2) (c_store (ptr-field Node fg_color n) c) (call-leaf host_tint_set_fg n 0 0))
                (t (call-leaf send-1 (call-leaf send v (field-get Host layer s)) (field-get Host set_border_color s)
                     (call-leaf send c (field-get Host cgcolor s)))))))
      ((= op 3) (return (call-leaf host_font_apply n)))
      ((= op 5)
        (if (= b 1)
          (let ((layer0 i64 (call-leaf send v (field-get Host layer s))))
            (call-leaf send-f layer0 (field-get Host set_corner_radius s) (call-leaf prop-pt x))
            ;; A fresh or pooled layer has its class default. Subsequent writes keep the established curve.
            (if (= (bit-and old_mask 16) 0) (call-leaf send-1 layer0 (field-get Host set_corner_curve s) (field-get Host curve_continuous s)))))
        (if (and (= alt 1) (!= (field-get Node chrome_bits n) 0)) (call-leaf host_chrome_sync_layout n)))
      ((= op 6) (call-leaf send-f (call-leaf send v (field-get Host layer s)) (field-get Host set_border_width s) (call-leaf prop-pt x)))
      ((= op 8) (call-leaf host_visual_alpha n (f64/ (i64->f64 x) 255.0)))
      ((= op 9) (return (call-leaf props-z n (- arg 1))))
      ((= op 10) (call-leaf send-2 v (field-get Host set_on_animated s) b 0))
      ((= op 11)
        (call-leaf send-1 v (if (= alt 1) (field-get Host set_enabled s) (field-get Host set_user_interaction_enabled s)) b)
        (call-leaf host_access_sync n)
        (if (= b 1) (call-leaf host_text_focus n 0)))
      ((= op 12)
        (field-put! Node clips n (call-leaf prop-flag x 1))
        (call-leaf send-1 v (field-get Host set_clips_to_bounds s) b))
      ((= op 13) (l_text_state (ptr-field Node text_local n) 0 x) (call-leaf host_text_apply_pending n))
      ((= op 14) (call-leaf send-1 v (field-get Host set_number_of_lines s) x))
      ((= op 15) (call-leaf send-1 v (field-get Host set_text_alignment s) arg))
      ((= op 17)
        (field-put! Node list_content_h n x)
        ;; Borrow the saved NSInvocation result directly; this avoids passing a stack pointer into the helper.
        (let ((r0 (ptr f64 mut) (call-leaf fetch-kept s (offsetof Host get_bounds) v)))
          (call-leaf send-f2 v (field-get Host set_content_size s) (ptr-load-f64 r0 2) (call-leaf prop-pt x))))
      ((= op 18) (call-leaf send-1 v (field-get Host set_content_mode s) arg))
      ((= op 20) (call-leaf send (field-get Node refresh n) (if (= b 1) (field-get Host begin_refreshing s) (field-get Host end_refreshing s))))
      ((= op 21) (return (call-leaf host_present_transition n arg)))
      ((= op 22)
        (call-leaf host_access_sync n)
        (if (= (field-get Node kind n) 4) (call-leaf props-parent-sync n)))
      ((= op 23) (call-leaf host_visual_transform n))
      ((= op 30)
        (call-leaf send-1 v (field-get Host set_secure_text_entry s) b)
        (call-leaf send-1 v (field-get Host set_keyboard_type s) arg)
        (call-leaf send-1 v (field-get Host set_autocapitalization_type s) (if (= alt 1) 0 2))
        (call-leaf send-1 v (field-get Host set_autocorrection_type s) (if (= alt 1) 1 0)))
      ((= op 31) (call-leaf send-1 v (field-get Host set_return_key_type s) arg))
      ((= op 32) (return (call-leaf host_text_focus n 1))))
    (return 0)))

;; Puts property p, 1 to 7, back as it was before UIKit gave no color or font for it, so that the same value is written again next time.
(def- props-restore ((n (ptr Node mut)) (p i64) (old i64) (mask i64)) -> i64
  (field-at-put! Node props n (- p 1) old) (field-put! Node props_mask n mask)
  (return 0))

;; Record a protocol value and route it. Ordinary repeated opacity/background writes send zero messages.
(def- host_props_i32 ((n (ptr Node mut)) (p i64) (x i64)) -> i64
  (if (ptr-null? n) (return -1))
  (let* ((s (ptr Host mut) (call-leaf host-of n)) (old i64 (call-leaf prop n p)) (mask i64 (field-get Node props_mask n)))
    (if (ptr-null? s) (return -1))
    (if (and (= p 32) (!= old 0) (!= x 0)) (return 0))
    (let* ((ps i64 (l_prop_state (ptr-field Node props_mask n) 0 p x))
           (maybe i64 (if (= ps 2) (call-leaf visual-running n s) 0))
           (flags i64 (bit-or ps (bit-or (* maybe 16)
                        (bit-or (call-leaf prop-flag (field-get Node icon n) 32)
                        (bit-or (call-leaf prop-flag (call-leaf handler n 4) 64)
                        (bit-or (call-leaf prop-flag (field-get Node tinted n) 128) (call-leaf prop-flag (field-get Node blur n) 256)))))))
           (r i64 (l_prop_write p x (field-get Node kind n) (field-get Node chrome_bits n) flags)))
      (if (<= r 0) (return 0))
      (let ((was i64 (field-get Host suppressed s)))
        (if (!= (bit-and r 1024) 0) (field-put! Host suppressed s 1))
        (let ((rc i64 (call-leaf props-project n x r mask)))
          (field-put! Host suppressed s was)
          (if (and (= rc -7) (<= p 7)) (call-leaf props-restore n p old mask))
          (return rc))))))

;; Objective-C names the chrome prefix by decoded NSString; its UTF-8 spelling is ASCII.
(def- props-is-chrome ((s (slice u8))) -> i64
  (if (< (len s) 7) (return 0))
  (return (if (and (= (at s 0) 99) (= (at s 1) 104) (= (at s 2) 114) (= (at s 3) 111)
                   (= (at s 4) 109) (= (at s 5) 101) (= (at s 6) 58)) 1 0)))
(def- props-bom ((s (slice u8))) -> i64
  (return (if (and (>= (len s) 3) (= (at s 0) 239) (= (at s 1) 187) (= (at s 2) 191)) 3 0)))

;; Write changed text; a field has a separate commit/revision protocol. Button title updates do not animate.
(def- props-text ((n (ptr Node mut)) (text0 i64)) -> i64
  (let* ((s (ptr Host mut) (call-leaf host-of n)) (v i64 (field-get Node view n)) (slot i64 (l_view_slot (field-get Node kind n) 0 3)))
    (if (ptr-null? s) (return -1))
    (cond
      ((= slot 1)
        (let ((old i64 (call-leaf send-1 v (field-get Host title_for_state s) 0)))
          (if (= (bit-and (call-leaf send-1 old (field-get Host is_equal_to_string s) text0) 255) 0)
            (let* ((class i64 (field-get Host class_uiview s)) (was i64 (bit-and (call-leaf send class (field-get Host are_animations_enabled s)) 255)))
              (if (!= was 0) (call-leaf send-1 class (field-get Host set_animations_enabled s) 0))
              (call-leaf send-2 v (field-get Host set_title_for_state s) text0 0)
              (if (!= was 0) (call-leaf send-1 class (field-get Host set_animations_enabled s) 1))))))
      ((= slot 2)
        (if (= (bit-and (call-leaf send-1 (call-leaf send v (field-get Host text s)) (field-get Host is_equal_to_string s) text0) 255) 0)
          (progn (call-leaf send-1 v (field-get Host set_text s) text0) (call-leaf props-parent-sync n))))
      ((= slot 3) (c_store (ptr-field Node pending_text n) text0) (call-leaf host_text_apply_pending n)))
    (return 0)))

;; Assign a decoded string; routes consume bytes only once UTF-8 has been validated by Foundation.
(def- props-string-project ((n (ptr Node mut)) (p i64) (text0 i64) (utf8 (slice u8))) -> i64
  (let* ((s (ptr Host mut) (call-leaf host-of n)) (kind i64 (field-get Node kind n)) (v i64 (field-get Node view n))
         (nonempty i64 (if (= (len utf8) 0) 0 text0)))
    (if (ptr-null? s) (return -1))
    (cond
      ((= p 100) (call-leaf props-text n text0))
      ((and (= p 101) (= kind 6)) (call-leaf send-1 v (field-get Host set_placeholder s) text0))
      ((and (= p 107) (= kind 7))
        (c_store (ptr-field Node placeholder n) text0)
        (if (= (call-leaf send v (field-get Host image s)) 0) (call-leaf host_image_placeholder n)))
      ((= p 103)
        (c_store (ptr-field Node label n) nonempty)
        (call-leaf host_access_sync n)
        (call-leaf host_access_name_hosted n nonempty))
      ((= p 104)
        (field-put! Node role n 0)
        (if (= (call-leaf props-is-chrome utf8) 1) (call-leaf host_chrome_apply_role n text0 utf8)
          (progn (call-leaf host_chrome_clear_role n) (field-put! Node role n (l_a11y_role utf8))))
        (call-leaf host_access_sync n))
      ((= p 105) (call-leaf send-1 v (field-get Host set_accessibility_identifier s) nonempty))
      ((and (= p 108) (= kind 12)) (c_store (ptr-field Node native_kind n) text0) (return (call-leaf host_native_mount n)))
      ((and (= p 109) (= kind 12)) (c_store (ptr-field Node native_config n) text0) (return (call-leaf host_native_update n))))
    (return 0)))

;; Only actual text properties decode. Image sources do their own decoding for the chrome reapply caller too.
(def- host_props_string ((n (ptr Node mut)) (p i64) (utf8 (slice u8))) -> i64
  (if (ptr-null? n) (return -1))
  (let ((s (ptr Host mut) (call-leaf host-of n)))
    (if (ptr-null? s) (return -1))
    (if (or (= p 102) (= p 106))
      (return (if (= (field-get Node kind n) 7) (call-leaf host_image_source n p utf8) 0)))
    (let ((text0 i64 (call-leaf string-of s utf8)))
      (if (= text0 0) (return -7))
      (let ((off i64 (call-leaf props-bom utf8)) (has i64 (call-leaf send text0 (field-get Host length s))))
        (slice-sub normalized utf8 off (if (= has 0) 0 (- (len utf8) off)))
        (let ((rc i64 (call-leaf props-string-project n p text0 normalized)))
          (c_release text0)
          (return rc))))))

;; UI_V1 admits IDs 1..32. The host default transition is push slide, not protocol zero.
;; Use the string operation's two-word slice ABI for a null base with zero length.
(def- host_props_unset ((n (ptr Node mut)) (p i64)) -> i64
  (if (ptr-null? n) (return -1))
  (let ((s (ptr Host mut) (call-leaf host-of n)) (id i64 (field-get Node id n)))
    (if (ptr-null? s) (return -1))
    (let ((ops i64 (field-get Host ops_calls s)))
      (if (and (>= p 1) (<= p 32))
        (return (call-fn-ptr (field-get Ops i32_prop (call-leaf to-ops ops)) s id p
          (cond ((or (= p 2) (= p 8)) 255) ((= p 3) 224) ((= p 4) 400) ((= p 11) 1) ((= p 21) 2) ((= p 23) 256) (t 0)))))
      (return (call-fn-ptr (field-get OpsWords str_words (call-leaf to-ops-words ops)) s id p 0 0)))))
