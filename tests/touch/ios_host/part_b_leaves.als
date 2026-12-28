;;; tests/touch/ios_host/part_b_leaves.als -- Leaves for the probes of properties, text, fonts and images. Joined after the host's files.
;;;
;;; - For these probes test_ios_host.aln sends the calls into other parts of the host to the rec_ leaves here. They note who was called,
;;;   in which order and with what, and answer what the probe chose, so these probes stay the same when the other parts change.
;;; - part_b_api.aln gives each leaf its name in Alien.

(def p_b_i32 ((s (ptr Host mut)) (id i64) (p i64) (x i64)) -> i64 (return (call-leaf op-i32 s id p x)))
(def p_b_str ((s (ptr Host mut)) (id i64) (p i64) (data i64) (n i64)) -> i64 (return (call-leaf op-str s id p data n)))
(def p_b_unset ((s (ptr Host mut)) (id i64) (p i64)) -> i64 (return (call-leaf op-unset s id p)))
(def p_b_init ((n (ptr Node mut))) -> i64 (return (l_prop_state (ptr-field Node props_mask n) 1 0 0)))
(def p_b_cancel ((n (ptr Node mut))) -> i64 (return (call-leaf host_image_cancel n)))
(def p_b_placeholder ((n (ptr Node mut))) -> i64 (return (call-leaf host_image_placeholder n)))
(def p_b_source ((n (ptr Node mut)) (p i64) (utf8 (slice u8))) -> i64 (return (call-leaf host_image_source n p utf8)))
(def p_b_symbol ((h (ptr Host)) (name (slice u8)) (burst i64)) -> i64 (return (call-leaf host_image_symbol h name burst)))
(def p_b_alpha ((n (ptr Node mut)) (alpha f64)) -> i64 (return (call-leaf host_visual_alpha n alpha)))
(def p_b_background ((n (ptr Node mut)) (c i64)) -> i64 (return (call-leaf host_visual_background n c)))
(def p_b_font ((n (ptr Node mut))) -> i64 (return (call-leaf host_font_apply n)))
(def p_b_pending ((n (ptr Node mut))) -> i64 (return (call-leaf host_text_apply_pending n)))
(def p_b_focus ((n (ptr Node mut)) (direct i64)) -> i64 (return (call-leaf host_text_focus n direct)))
(def p_b_measure ((s (ptr Host mut)) (fid i64) (weight i64) (size0 i64) (w i64) (lines i64) (utf8 (slice u8))) -> i64
  (return (call-leaf host_font_measure_packed s fid weight size0 w lines utf8)))
(def p_b_new_cache ((h (ptr Host)) (limit i64) (name i64)) -> i64 (return (call-leaf host_font_cache h limit name)))

;; Offsets of fields that only these probes read. part_b_api.aln names each number.
(def p_b_at ((i i64)) -> i64
  (return (cond ((= i 0) (offsetof Node moving)) ((= i 1) (offsetof Node move_gen)) ((= i 2) (offsetof Node image_ticket)) ((= i 3) (offsetof Node list_content_h))
    ((= i 4) (offsetof Host image_hosts)) ((= i 5) (offsetof Host still)) ((= i 6) (offsetof Cells photo_cache)) ((= i 7) (offsetof Cells symbol_cache))
    ((= i 8) (offsetof Cells last_prefetch)) ((= i 9) (offsetof Cells missing_photos)) ((= i 10) (offsetof Cells decode_queue)) ((= i 11) (offsetof Host call_args)) (t (sizeof Context)))))

;; ---- Calls into other parts ----

;; Each call adds its number as a hexadecimal digit to the log, which keeps the last twelve. Then the node, two arguments, and the answers that the probe chose.
(static-i64 rec-log 0)
(static-i64 rec-node 0)
(static-i64 rec-a 0)
(static-i64 rec-b 0)
(static-i64 rec-tint 0)
(static-i64 rec-code 0)
(def- rec-note ((which i64) (n i64) (a i64) (b i64)) -> i64
  (static-set! rec-log (bit-and (+ (* 16 (static-get rec-log)) which) 281474976710655))
  (static-set! rec-node n) (static-set! rec-a a) (static-set! rec-b b)
  (if (= (static-get rec-hook) 0) (return 0))
  ;; A placed child goes as its id, since a listener can't read a record.
  (if (= which 5) (return (call-leaf rec-tell which (call-leaf rec-id n) 0 (+ (* 1000 (call-leaf rec-id a)) b))))
  (return (call-leaf rec-tell which (call-leaf rec-id n) (if (= which 6) 0 a) (if (= which 6) a b))))
;; part_b_trace_probe.aln listens to these calls: rec-hook is the address of a word with its function.
(static-i64 rec-hook 0)
(struct-layout RecHook (f (c-fn ((which i64) (id i64) (a i64) (b i64)) -> i64)))
(def- to-rec-hook ((p c-ptr)) -> (ptr RecHook) (return (ptr-cast p (ptr RecHook))))
(def- rec-tell ((which i64) (id i64) (a i64) (b i64)) -> i64
  (return (call-fn-ptr (field-get RecHook f (call-leaf to-rec-hook (static-get rec-hook))) which id a b)))
(def- rec-id ((n i64)) -> i64 (if (= n 0) (return 0)) (return (field-get Node id (call-leaf to-node n))))
(def p_rec_log () -> i64 (let ((x i64 (static-get rec-log))) (static-set! rec-log 0) (return x)))
(def p_rec_arg ((i i64)) -> i64 (return (cond ((= i 0) (static-get rec-node)) ((= i 1) (static-get rec-a)) (t (static-get rec-b)))))
(def p_rec_answer ((tint i64) (code i64)) -> i64 (static-set! rec-tint tint) (static-set! rec-code code) (return 0))
(def- rec_access_sync ((n (ptr Node mut))) -> i64 (return (call-leaf rec-note 1 (ptr-addr n) 0 0)))
(def- rec_access_name_hosted ((n (ptr Node mut)) (label i64)) -> i64 (return (call-leaf rec-note 2 (ptr-addr n) label 0)))
(def- rec_native_mount ((n (ptr Node mut))) -> i64 (call-leaf rec-note 3 (ptr-addr n) 0 0) (return (static-get rec-code)))
(def- rec_native_update ((n (ptr Node mut))) -> i64 (call-leaf rec-note 4 (ptr-addr n) 0 0) (return (static-get rec-code)))
(def- rec_frame_place ((n (ptr Node mut)) (k i64) (i i64)) -> i64 (call-leaf rec-note 5 (ptr-addr n) k i) (return (static-get rec-code)))
(def- rec_chrome_root_theme ((n (ptr Node mut)) (dark i64)) -> i64 (return (call-leaf rec-note 6 (ptr-addr n) dark 0)))
(def- rec_chrome_sync_layout ((n (ptr Node mut))) -> i64 (return (call-leaf rec-note 7 (ptr-addr n) 0 0)))
(def- rec_chrome_apply_role ((n (ptr Node mut)) (role i64) (utf8 (slice u8))) -> i64 (return (call-leaf rec-note 8 (ptr-addr n) role (len utf8))))
(def- rec_chrome_clear_role ((n (ptr Node mut))) -> i64 (return (call-leaf rec-note 9 (ptr-addr n) 0 0)))
(def- rec_tint_set_fg ((n (ptr Node mut)) (c i64) (mode i64)) -> i64 (return (call-leaf rec-note 10 (ptr-addr n) c mode)))
(def- rec_tint_active ((n (ptr Node))) -> i64 (call-leaf rec-note 11 (ptr-addr n) 0 0) (return (static-get rec-tint)))

;; ---- What part_b_trace_probe.aln needs from the records ----

;; The y_ functions take a controller and ids, never a record. So the same probe also ran over AMUIKitHost.m, with other bodies for them, which
;; is where part_b_trace.aln comes from.
(def- y-node-of ((c i64) (id i64)) -> (ptr Node mut)
  (let ((s (ptr Host mut) (call-leaf state-of c))) (if (ptr-null? s) (return (null-ptr (ptr Node mut)))) (return (call-leaf find-node s id))))
(def y_hook ((p i64)) -> i64 (static-set! rec-hook p) (return 0))
(def y_tint ((c i64)) -> i64 (static-set! rec-tint c) (return 0))
;; Gives a new controller its state and both text caches.
(def y_setup ((c i64)) -> i64
  (let ((s0 i64 (call-leaf state-new c)))
    (if (= s0 0) (return -1))
    (call-leaf state-attach c s0)
    (let ((s (ptr Host mut) (call-leaf to-host s0)))
      (field-put! Host attr_cache s (call-leaf host_font_cache s 64 0)) (field-put! Host size_cache s (call-leaf host_font_cache s 512 0))
      (return 0))))
(def y_node ((c i64) (id i64) (kind i64) (view i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of c)))
    (if (or (ptr-null? s) (!= (call-leaf registry-reserve s) 0)) (return -1))
    (let ((n (ptr Node mut) (call-leaf node-new s id kind view)))
      (if (ptr-null? n) (return -1))
      (call-leaf registry-add s (ptr-addr n))
      (return (l_prop_state (ptr-field Node props_mask n) 1 0 0)))))
(def y_child ((c i64) (p i64) (id i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf y-node-of c p)) (k (ptr Node mut) (call-leaf y-node-of c id)))
    (if (or (ptr-null? n) (ptr-null? k)) (return -1))
    (field-put! Node parent k (ptr-addr n))
    (return (call-leaf kid-insert n (field-get Node kid_count n) (ptr-addr k)))))
;; Ends a node as a destroy does, as far as this part has to do with it.
(def y_drop ((c i64) (id i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf y-node-of c id)))
    (if (ptr-null? n) (return -1))
    (let ((p (ptr Node mut) (call-leaf to-node (field-get Node parent n))))
      (if (not (ptr-null? p)) (call-leaf kid-remove p (ptr-addr n)))
      (call-leaf host_image_cancel n)
      (return (call-leaf registry-erase (call-leaf state-of c) id)))))
;; Number i of a node: 0 framed, 1 tinted, 2 chrome bits, 3 handler of text changes, 4 local text revision, 5 a blur view, 6 place in a presentation.
(def y_put ((c i64) (id i64) (i i64) (x i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf y-node-of c id)))
    (if (ptr-null? n) (return -1))
    (cond ((= i 0) (field-put! Node framed n x)) ((= i 1) (field-put! Node tinted n x)) ((= i 2) (field-put! Node chrome_bits n x))
          ((= i 3) (call-leaf put-handler n 4 x)) ((= i 4) (field-put! Node text_local n x)) (t (c_store (ptr-field Node blur n) x)))
    (return 0)))
;; 0 to 32 the mask and the properties, then what this part keeps beside them. -99 for no node.
(def y_get ((c i64) (id i64) (i i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf y-node-of c id)))
    (if (ptr-null? n) (return -99))
    (return (cond ((= i 0) (field-get Node props_mask n)) ((<= i 32) (call-leaf prop n i)) ((= i 33) (field-get Node kind n)) ((= i 34) (field-get Node z_count n))
      ((= i 35) (field-get Node role n)) ((= i 36) (field-get Node icon n)) ((= i 37) (field-get Node moving n)) ((= i 38) (field-get Node clips n))
      ((= i 39) (field-get Node source_prop n)) ((= i 40) (field-get Node text_local n)) ((= i 41) (field-get Node text_applied n))
      ((= i 42) (field-get Node text_pending n)) (t (field-get Node list_content_h n))))))
(def y_object ((c i64) (id i64) (i i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf y-node-of c id)))
    (if (ptr-null? n) (return 0))
    (return (cond ((= i 0) (field-get Node view n)) ((= i 1) (field-get Node pending_text n)) ((= i 2) (field-get Node committed_text n)) ((= i 3) (field-get Node label n))
      ((= i 4) (field-get Node placeholder n)) ((= i 5) (field-get Node source n)) ((= i 6) (field-get Node native_kind n)) ((= i 7) (field-get Node native_config n))
      (t (field-get Node fg_color n))))))
(def y_refresh ((c i64) (id i64) (o i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf y-node-of c id))) (if (ptr-null? n) (return -1)) (c_store (ptr-field Node refresh n) o) (return 0)))
;; Of a controller: 0 callbacks held back, 1 animations held back, 2 a change of theme.
(def y_flag ((c i64) (i i64) (x i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of c)))
    (if (ptr-null? s) (return -1))
    (cond ((= i 0) (field-put! Host suppressed s x)) ((= i 1) (field-put! Host still s x)) (t (field-put! Host theme_switching s x)))
    (return 0)))
;; 0 callbacks held back, 1 the id of the node that waits for focus, 0 for none.
(def y_state ((c i64) (i i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of c)))
    (if (ptr-null? s) (return -99))
    (return (if (= i 0) (field-get Host suppressed s) (call-leaf rec-id (field-get Host pending_focus s))))))
(def y_hosts ((c i64) (set0 i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of c))) (if (ptr-null? s) (return -1)) (c_store (ptr-field Host image_hosts s) set0) (return 0)))
;; The engine, of which only two flags are read.
(def y_engine ((c i64) (e i64)) -> i64 (let ((s (ptr Host mut) (call-leaf state-of c))) (if (ptr-null? s) (return -1)) (field-put! Host engine s e) (return 0)))
(def y_modal ((c i64) (view i64)) -> i64 (return (call-leaf y-modal-put (call-leaf state-of c) view)))
(def- y-modal-put ((s (ptr Host mut)) (view i64)) -> i64
  (if (ptr-null? s) (return -1))
  (field-at-put! Host modals s 0 (c_retain view)) (field-put! Host modal_count s 1) (return 0))
(def y_session ((c i64)) -> i64 (let ((s (ptr Host mut) (call-leaf state-of c))) (if (ptr-null? s) (return 0)) (return (field-get Host image_session s))))
(def y_i32 ((c i64) (id i64) (p i64) (x i64)) -> i64 (return (call-leaf op-i32 (call-leaf state-of c) id p x)))
(def y_str ((c i64) (id i64) (p i64) (data i64) (n i64)) -> i64 (return (call-leaf op-str (call-leaf state-of c) id p data n)))
(def y_unset ((c i64) (id i64) (p i64)) -> i64 (return (call-leaf op-unset (call-leaf state-of c) id p)))
;; Width and height in one word, as the text measurement leaves them.
(def y_measure ((c i64) (fid i64) (weight i64) (size0 i64) (w i64) (lines i64) (utf8 (slice u8))) -> i64
  (return (call-leaf host_font_measure_packed (call-leaf state-of c) fid weight size0 w lines utf8)))
(def y_font ((c i64) (id i64)) -> i64 (return (call-leaf host_font_apply (call-leaf y-node-of c id))))
;; The end of a chrome role that covered an image: its source once more, then the placeholder if nothing shows.
(def y_uncover ((c i64) (id i64) (utf8 (slice u8))) -> i64
  (let ((n (ptr Node mut) (call-leaf y-node-of c id)) (h (ptr Host mut) (call-leaf table)))
    (if (or (ptr-null? n) (ptr-null? h)) (return -1))
    (call-leaf host_image_source n (field-get Node source_prop n) utf8)
    (if (= (call-leaf send (field-get Node view n) (field-get Host image h)) 0) (call-leaf host_image_placeholder n))
    (return 0)))
;; 0 photos, 1 symbols, 2 fonts, 3 sizes.
(def y_cache ((c i64) (i i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of c)))
    (if (ptr-null? s) (return 0))
    (let ((x (ptr Cells mut) (call-leaf cells-of s)))
      (return (cond ((= i 0) (field-get Cells photo_cache x)) ((= i 1) (field-get Cells symbol_cache x)) ((= i 2) (field-get Host attr_cache s)) (t (field-get Host size_cache s)))))))
