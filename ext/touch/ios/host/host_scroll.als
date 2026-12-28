;;; ext/touch/ios/host/host_scroll.als -- Lists, scrolling and text measurement.
;;;
;;; - A list shows a window of its rows on a scroll view whose content is at most one physical surface high. The engine counts in
;;;   logical offsets; the leaves turn them into offsets of the view and back, from the state of each list in its node.
;;; - scrollViewDidScroll: runs in every frame of a drag or its momentum. Once on main, the sample sends 9 messages: two struct
;;;   reads before the turn, the dispatch, and two reads after it.
;;; - The host moves a view only with callbacks suppressed, and only for a jump: a new window that still covers the view leaves the
;;;   momentum alone.

;; ---- Moving the native view ----

;; Ends a drag or its momentum. Before iOS 17.4 scrolling is switched off and on for that.
(def- scroll-stop ((s (ptr Host)) (view i64)) -> i64
  (let ((stop i64 (field-get Host stop_scrolling_and_zooming s)) (api i64 (field-get Host scroll_api s)))
    ;; A UIKit subclass may override respondsToSelector:. The real shell passes the SDK and runtime availability decision.
    (if (or (= api 1) (and (= api -1) (!= (bit-and (call-leaf send-1 view (field-get Host responds_to_selector s) stop) 255) 0)))
      (return (call-leaf send view stop)))
    (if (= (bit-and (call-leaf send view (field-get Host is_scroll_enabled s)) 255) 0) (return 0))
    (call-leaf send-1 view (field-get Host set_scroll_enabled s) 0)
    (call-leaf send-1 view (field-get Host set_scroll_enabled s) 1)
    (return 0)))
;; Stops n and shows logical offset y, after a new content size w by h if resize is 1.
(def- scroll-snap ((n (ptr Node mut)) (y i64) (resize i64) (w f64) (h f64)) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)) (view i64 (field-get Node view n)))
    (if (ptr-null? s) (return 0))
    (let ((was i64 (field-get Host suppressed s)))
      (field-put! Host suppressed s 1)
      (call-leaf scroll-stop s view)
      (alloca-fixed c (array f64 2)
        (call-leaf content-size s view c)
        (if (and (= resize 1) (= (bit-and (f64-eq (ptr-load-f64 c 0) w) (f64-eq (ptr-load-f64 c 1) h)) 0))
          (progn (call-leaf send-f2 view (field-get Host set_content_size s) w h) (call-leaf content-size s view c)))
        (alloca-fixed b (array f64 4)
          (call-leaf bounds s view b)
          (msg view (field-get Host set_content_offset_animated s) 0 0 0 0 0.0
            (l_scroll_offset y (field-get Node list_base n) (field-get Node list_parked n) (ptr-load-f64 c 1) (ptr-load-f64 b 3)) 0.0 0.0)))
      (field-put! Host suppressed s was)
      (return 0))))

;; ---- Operations ----

;; Applies the AmIosListWindow at address window to a lazy list. Only the list_window leaf reads it. A window that no longer covers the
;; view, moves its base or changes the size anchors the view again at the offset that the engine has. A list without a height is
;; parked: it keeps its offset for later. A scroll that waited for this window is sampled again in the next turn.
(def- host_scroll_window ((n (ptr Node mut)) (window i64)) -> i64
  (let* ((s (ptr Host mut) (call-leaf host-of n)) (c i64 (if (ptr-null? s) 0 (call-leaf context-new s))))
    (if (= c 0) (return -7))
    (call-leaf context-put c 0 (field-get Node id n)) (call-leaf context-put c 1 (field-get Node serial n))
    (if (!= (call-leaf scroll-apply n window) 0) (progn (c_release c) (return 0)))
    (return (call-leaf later s c 0 (field-get ScrollCalls resample (call-leaf to-scroll-calls (field-get Host scroll_calls s)))))))
;; 1 if the list is parked.
(def- scroll-apply ((n (ptr Node mut)) (window i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)) (view i64 (field-get Node view n)))
    (alloca-fixed io (array f64 6)
      (alloca-fixed r (array f64 4)
        (call-leaf bounds s view r) (ptr-put-f64! io 0 (ptr-load-f64 r 2)) (ptr-put-f64! io 1 (ptr-load-f64 r 3))
        (call-leaf content-size s view r) (ptr-put-f64! io 2 (ptr-load-f64 r 0)) (ptr-put-f64! io 3 (ptr-load-f64 r 1))
        (call-leaf content-offset s view r) (ptr-put-f64! io 4 (ptr-load-f64 r 0)) (ptr-put-f64! io 5 (ptr-load-f64 r 1)))
      (let ((plan i64 (l_list_window (ptr-field Node list_parked n) window (field-get Host scale_q4 s) io)))
        (if (and (> plan 0) (!= (bit-and plan 1) 0)) (call-leaf scroll-snap n (field-get Node list_committed n) 1 (ptr-load-f64 io 2) (ptr-load-f64 io 3)))
        (return (if (= (bit-and plan 2) 0) 0 1))))))

;; Scrolls n to logical offset y. A list without a height keeps it until it has one.
(def- host_scroll_to ((n (ptr Node mut)) (y i64) (jump i64) (incarnation i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)))
    (if (ptr-null? s) (return -1))
    (alloca-fixed b (array f64 4)
      (call-leaf bounds s (field-get Node view n) b)
      (l_list_state (ptr-field Node list_parked n) 4 0 y
        (+ (bit-and jump 4294967295) (if (and (= (field-get Node kind n) 9) (<= (l_q4 (ptr-load-f64 b 3)) 0)) 4294967296 0)) incarnation))
    (call-leaf scroll-snap n y 0 0.0 0.0)
    (return 0)))

;; ---- Samples ----

;; 1 if the engine still waits for a scroll of node id, whose logical y it leaves in call_args 0. A stack buffer can't go in the seventh
;; argument, so the state lends two words.
(def- scroll-pending ((s (ptr Host mut)) (id i64)) -> i64
  (field-at-put! Host call_args s 1 0)
  (let ((rc i64 (e_scroll_state (field-get Host engine s) id 0 0 0 (call-leaf args-at s 0) (call-leaf args-at s 1))))
    (return (if (or (!= rc 0) (= (bit-and (field-at Host call_args s 1) 255) 0)) 0 1))))
(def- scroll-pending-y ((s (ptr Host))) -> i64 (return (field-at Host call_args s 0)))

;; Tells the engine where n is. retry 1 repeats the offset that it still waits for, else the view is asked. Holds the node and the
;; controller, since every message and the turn can run app code.
(def- scroll-sample ((n (ptr Node mut)) (retry i64)) -> i64
  (let* ((s (ptr Host mut) (call-leaf host-of n)) (c i64 (if (ptr-null? s) 0 (call-leaf host-hold s))))
    (if (= c 0) (return 0))
    (call-leaf node-retain n)
    (call-leaf scroll-ask n retry)
    (call-leaf node-release n)
    (return (call-leaf let-go c))))
;; Lists want samples without a handler too, for their next window.
(def- scroll-ask ((n (ptr Node mut)) (retry i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)) (view i64 (field-get Node view n)) (lazy i64 (if (= (field-get Node kind n) 9) 1 0)) (y i64 0))
    (if (or (ptr-null? s) (and (= lazy 1) (!= (field-get Node list_parked n) 0))) (return 0))
    (if (= retry 1)
      (progn
        (if (= (call-leaf scroll-pending s (field-get Node id n)) 0) (return 0))
        (set! y (call-leaf scroll-pending-y s))))
    (alloca-fixed b (array f64 4)
      (call-leaf bounds s view b)
      (let ((h i64 (l_q4 (ptr-load-f64 b 3))))
        (if (and (= lazy 1) (<= h 0)) (return 0))
        (if (= retry 0)
          (alloca-fixed o (array f64 2)
            (call-leaf content-offset s view o)
            (set! y (l_list_state (ptr-field Node list_parked n) 6 0 (l_q4 (ptr-load-f64 o 1)) 0 0))))
        (let* ((epoch i64 (e_view_epoch (field-get Host engine s))) (seq i64 (l_scroll_sample (ptr-field Host scroll_epoch s) epoch y (field-get Node list_content_h n) h)))
          (return (call-leaf scroll-turn n h epoch seq)))))))
;; One turn for a sample. The app can do anything in it, so the node is looked up again. The engine then still waits for the window that
;; this offset needs, or the offset is the committed one, or it is refused and the view goes back. seq below 0: the numbers of this
;; epoch have run out, and a full viewport starts a new one.
(def- scroll-turn ((n (ptr Node mut)) (h i64) (epoch i64) (seq i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)) (id i64 (field-get Node id n)) (rc i64 0))
    (if (ptr-null? s) (return 0))
    (if (< seq 0) (return (call-leaf control-viewport (field-get Host controller s) 1)))
    (set! rc (e_send_scroll (field-get Host engine s) id (call-leaf handler n 6) epoch (field-get Node list_incarnation n)
               (bit-and (field-get Node list_gen n) 4294967295) (bit-and (field-get Node list_jump n) 4294967295) (bit-and seq 4294967295)
               (field-get Host scroll_y s) h 0 0))
    (if (= rc 0) (call-leaf effect-flush s))
    (if (or (= rc -21) (!= (ptr-addr (call-leaf find-node s id)) (ptr-addr n))) (return 0))
    (cond
      ((!= rc 0) (call-leaf scroll-snap n (field-get Node list_committed n) 0 0.0 0.0))
      ((= (call-leaf scroll-pending s id) 0) (call-leaf scroll-commit n)))
    (return 0)))
;; Keeps the native offset as the committed one. It is read again, since the turn may have jumped.
(def- scroll-commit ((n (ptr Node mut))) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)) (view i64 (field-get Node view n)))
    (if (ptr-null? s) (return 0))
    (alloca-fixed b (array f64 4)
      (call-leaf bounds s view b)
      (alloca-fixed o (array f64 2)
        (call-leaf content-offset s view o)
        (l_list_state (ptr-field Node list_parked n) 5 0 (l_q4 (ptr-load-f64 o 1)) (l_q4 (ptr-load-f64 b 3)) 0)))
    (return 0)))
(def- on-scroll-resample ((c i64)) -> i64
  (let* ((controller i64 (call-leaf context-hold c)) (s (ptr Host mut) (call-leaf state-of controller)))
    (if (not (ptr-null? s))
      (let ((n (ptr Node mut) (call-leaf find-serial s (call-leaf context-word c 0) (call-leaf context-word c 1))))
        (if (not (ptr-null? n)) (call-leaf scroll-sample n 1))))
    (call-leaf let-go controller)
    (c_release c)
    (return 0)))
(def- on-scroll ((self i64) (cmd i64) (scroll i64)) -> i64
  (if (= (call-leaf control-main) 0) (return 0))
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (ptr-null? s) (return 0))
    (if (!= (field-get Host suppressed s) 0) (return 0))
    (let ((n (ptr Node mut) (call-leaf node-of-view s scroll)))
      (if (ptr-null? n) (return 0))
      (return (call-leaf scroll-sample n 0)))))
;; The view of the first scroll view or list, in the order of the registry.
(def- on-primary ((self i64) (cmd i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of self)) (i i64 0))
    (if (ptr-null? s) (return 0))
    (while (>= i 0)
      (set! i (call-leaf registry-next s i))
      (if (>= i 0)
        (let ((n (ptr Node mut) (call-leaf to-node (call-leaf entry-node s i))))
          (if (not (ptr-null? n))
            (if (or (= (field-get Node kind n) 8) (= (field-get Node kind n) 9)) (return (c_autorelease (c_retain (field-get Node view n))))))
          (set! i (+ i 1)))))
    (return 0)))

;; ---- Text measurement ----

;; Measures text in Q4 points. The part with the fonts measures and keeps results: both halves of a word, or -1 without memory.
(def- host_scroll_measure ((s (ptr Host mut)) (font_id i64) (weight i64) (size_q4 i64) (max_w i64) (max_lines i64) (utf8 (slice u8)) (out_w (ptr i32 mut)) (out_h (ptr i32 mut))) -> i64
  (let ((packed i64 (call-leaf host_font_measure_packed s font_id weight size_q4 max_w max_lines utf8)))
    (if (= packed -1) (return -7))
    (ptr-put-i32! out_w 0 (sar packed 32))
    (ptr-put-i32! out_h 0 (sar (shl packed 32) 32))
    (return 0)))

;; ---- Methods ----

(const-cstr scroll-methods "scrollViewDidScroll: v@:@ primaryScrollView @@: ")
(struct-layout ScrollCalls
  (scroll (c-fn ((self i64) (cmd i64) (scroll i64)) -> i64))
  (primary (c-fn ((self i64) (cmd i64)) -> i64))
  (resample (c-fn ((c i64)) -> i64)))
(def- to-scroll-calls ((p c-ptr)) -> (ptr ScrollCalls mut) (return (ptr-cast p (ptr ScrollCalls mut))))
;; Adds the methods to the controller's class. 0, or -1.
(def- host_scroll_methods ((m (ptr Host mut))) -> i64
  (let ((p i64 (c_calloc 1 (sizeof ScrollCalls))))
    (if (= p 0) (return -1))
    (field-put! Host scroll_calls m p)
    (let ((t0 (ptr ScrollCalls mut) (call-leaf to-scroll-calls p)))
      (field-put! ScrollCalls scroll t0 (leaf-addr on-scroll)) (field-put! ScrollCalls primary t0 (leaf-addr on-primary))
      (field-put! ScrollCalls resample t0 (leaf-addr on-scroll-resample)))
    (return (call-leaf add-methods (field-get Host controller_class m) (call-leaf to-words p) scroll-methods 2))))
