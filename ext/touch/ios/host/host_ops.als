;;; ext/touch/ios/host/host_ops.als -- The 17 operations of AMUIKitOps, from C arguments to the functions of each part.
;;;
;;; - The engine calls them on the main thread with the state record as context. A part gets a checked node, never an id.
;;; - An operation holds its node and the controller until it returns, as ARC did: the part may send any message in between.
;;; - A result below 0 makes the engine reset the host. Only a trap ends the app.

;; Finds a node and holds it with its controller. Null, with nothing held, for an unknown id.
(def- op-enter ((s (ptr Host)) (id i64)) -> (ptr Node mut)
  (if (ptr-null? s) (return (null-ptr (ptr Node mut))))
  (let ((n (ptr Node mut) (call-leaf find-node s (bit-and id 4294967295))))
    (if (ptr-null? n) (return (null-ptr (ptr Node mut))))
    (c_retain (field-get Node keeper n))
    (call-leaf node-retain n)
    (return n)))
;; Lets go of both and passes the result on. The host may be gone afterwards.
(def- op-leave ((n (ptr Node mut)) (rc i64)) -> i64
  (let ((controller i64 (field-get Node keeper n)))
    (call-leaf node-release n)
    (c_release controller)
    (return rc)))
;; Address of a second node, 0 for an unknown id. op-enter's node keeps the controller for both.
(def- op-other ((s (ptr Host)) (id i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf find-node s (bit-and id 4294967295)))) (call-leaf node-retain n) (return (ptr-addr n))))
(def- op-leave-both ((n (ptr Node mut)) (k i64) (rc i64)) -> i64
  (call-leaf node-release (call-leaf to-node k))
  (return (call-leaf op-leave n rc)))

;; ---- Tree ----

(def- op-reset ((s (ptr Host mut))) -> i64
  (if (ptr-null? s) (return -1))
  (let* ((c i64 (call-leaf host-hold s)) (rc i64 (call-leaf host_tree_reset s))) (call-leaf let-go c) (return rc)))
(def- op-create ((s (ptr Host mut)) (id i64) (kind i64)) -> i64
  (if (ptr-null? s) (return -1))
  (let* ((c i64 (call-leaf host-hold s)) (rc i64 (call-leaf host_tree_create s (bit-and id 4294967295) (bit-and kind 4294967295))))
    (call-leaf let-go c)
    (return rc)))
(def- op-destroy ((s (ptr Host mut)) (id i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf op-enter s id)))
    (if (ptr-null? n) (return -1))
    (return (call-leaf op-leave n (call-leaf host_tree_destroy n)))))
(def- op-root ((s (ptr Host mut)) (id i64)) -> i64
  (if (ptr-null? s) (return -1))
  (let* ((c i64 (call-leaf host-hold s)) (rc i64 (call-leaf host_tree_root s (bit-and id 4294967295)))) (call-leaf let-go c) (return rc)))
(def- op-insert ((s (ptr Host mut)) (p i64) (id i64) (i i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf op-enter s p)))
    (if (ptr-null? n) (return -1))
    (let ((k i64 (call-leaf op-other s id)) (at0 i64 (bit-and i 4294967295)))
      (return (call-leaf op-leave-both n k
                (if (or (= k 0) (> at0 (field-get Node kid_count n))) -1 (call-leaf host_tree_insert n k at0)))))))
(def- op-remove ((s (ptr Host mut)) (p i64) (id i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf op-enter s p)))
    (if (ptr-null? n) (return -1))
    (let ((k i64 (call-leaf op-other s id)))
      (return (call-leaf op-leave-both n k (if (= k 0) -1 (call-leaf host_tree_remove n k)))))))
(def- op-move ((s (ptr Host mut)) (p i64) (id i64) (i i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf op-enter s p)))
    (if (ptr-null? n) (return -1))
    (let ((k i64 (call-leaf op-other s id)) (at0 i64 (bit-and i 4294967295)))
      (return (call-leaf op-leave-both n k
                (if (or (= k 0) (>= at0 (field-get Node kid_count n))) -1 (call-leaf host_tree_move n k at0)))))))
(def- op-frame ((s (ptr Host mut)) (id i64) (x i64) (y i64) (w i64) (h i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf op-enter s id)))
    (if (ptr-null? n) (return -1))
    (return (call-leaf op-leave n
              (call-leaf host_tree_frame n (sar (shl x 32) 32) (sar (shl y 32) 32) (sar (shl w 32) 32) (sar (shl h 32) 32))))))

;; ---- Properties and events ----

(def- op-i32 ((s (ptr Host mut)) (id i64) (p i64) (x i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf op-enter s id)))
    (if (ptr-null? n) (return -1))
    (return (call-leaf op-leave n (call-leaf host_props_i32 n (bit-and p 65535) (sar (shl x 32) 32))))))
;; utf8 is a slice here, whose length word the C caller leaves with undefined upper bits. So the engine gets op-str, which masks it
;; and calls this leaf through the Ops table with the two words.
(def- op-str-slice ((s (ptr Host mut)) (id i64) (p i64) (utf8 (slice u8))) -> i64
  (let ((n (ptr Node mut) (call-leaf op-enter s id)))
    (if (ptr-null? n) (return -1))
    (return (call-leaf op-leave n (call-leaf host_props_string n (bit-and p 65535) utf8)))))
(def- op-str ((s (ptr Host mut)) (id i64) (p i64) (utf8 i64) (n i64)) -> i64
  (if (ptr-null? s) (return -1))
  (return (call-fn-ptr (field-get OpsWords str_words (call-leaf to-ops-words (field-get Host ops_calls s))) s id p utf8
            (if (= utf8 0) 0 (bit-and n 65535)))))
(def- op-unset ((s (ptr Host mut)) (id i64) (p i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf op-enter s id)))
    (if (ptr-null? n) (return -1))
    (return (call-leaf op-leave n (call-leaf host_props_unset n (bit-and p 65535))))))
(def- op-bind ((s (ptr Host mut)) (id i64) (event i64) (handler0 i64) (epoch i64) (incarnation i64) (gen i64) (jump i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf op-enter s id)))
    (if (ptr-null? n) (return -1))
    (return (call-leaf op-leave n
              (call-leaf host_bind_event n (bit-and event 255) (bit-and handler0 4294967295) incarnation (bit-and gen 4294967295) (bit-and jump 4294967295))))))
(def- op-tap ((s (ptr Host mut)) (id i64) (handler0 i64) (epoch i64)) -> i64 (return (call-leaf op-bind s id 2 handler0 epoch 0 0 0)))

;; ---- Presentation, lists and text ----

(def- op-present ((s (ptr Host mut)) (entries (ptr Presentation)) (depth i64) (epoch i64)) -> i64
  (if (or (ptr-null? s) (and (ptr-null? entries) (!= (bit-and depth 255) 0))) (return -1))
  (let* ((c i64 (call-leaf host-hold s)) (rc i64 (call-leaf host_present_show s entries (bit-and depth 255) (bit-and epoch 4294967295))))
    (call-leaf let-go c)
    (return rc)))
(def- op-window ((s (ptr Host mut)) (id i64) (window i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf op-enter s id)))
    (if (ptr-null? n) (return -1))
    (return (call-leaf op-leave n (if (or (= window 0) (!= (field-get Node kind n) 9)) -1 (call-leaf host_scroll_window n window))))))
(def- op-scroll ((s (ptr Host mut)) (id i64) (y i64) (jump i64) (incarnation i64) (restore i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf op-enter s id)))
    (if (ptr-null? n) (return -1))
    (return (call-leaf op-leave n
              (if (or (= (field-get Node kind n) 8) (= (field-get Node kind n) 9)) (call-leaf host_scroll_to n y (bit-and jump 4294967295) incarnation) -1)))))
(def- op-measure-slice ((s (ptr Host mut)) (font_id i64) (weight i64) (size_q4 i64) (max_w i64) (max_lines i64) (utf8 (slice u8))
                        (out_w (ptr i32 mut)) (out_h (ptr i32 mut))) -> i64
  (let* ((c i64 (call-leaf host-hold s)) (rc i64 (call-leaf host_scroll_measure s font_id weight size_q4 max_w max_lines utf8 out_w out_h)))
    (call-leaf let-go c)
    (return rc)))
(def- op-measure ((s (ptr Host mut)) (font_id i64) (weight i64) (size_q4 i64) (max_w i64) (max_lines i64) (utf8 i64) (n i64)
                  (out_w (ptr i32 mut)) (out_h (ptr i32 mut))) -> i64
  (if (or (ptr-null? s) (ptr-null? out_w) (ptr-null? out_h))
    (return -1))
  (return (call-fn-ptr (field-get OpsWords measure_words (call-leaf to-ops-words (field-get Host ops_calls s))) s (bit-and font_id 65535)
            (bit-and weight 65535) (sar (shl size_q4 32) 32) (sar (shl max_w 32) 32) (bit-and max_lines 65535) utf8
            (if (= utf8 0) 0 (bit-and n 65535)) out_w out_h)))

;; ---- The table ----

;; AMUIKitOps in its order, which am_ios_host_create copies, and then the two leaves that take a slice.
(struct-layout Ops
  (reset (c-fn ((s (ptr Host mut))) -> i64)) (create (c-fn ((s (ptr Host mut)) (id i64) (kind i64)) -> i64))
  (destroy (c-fn ((s (ptr Host mut)) (id i64)) -> i64)) (root (c-fn ((s (ptr Host mut)) (id i64)) -> i64))
  (insert (c-fn ((s (ptr Host mut)) (p i64) (id i64) (i i64)) -> i64)) (remove (c-fn ((s (ptr Host mut)) (p i64) (id i64)) -> i64))
  (move (c-fn ((s (ptr Host mut)) (p i64) (id i64) (i i64)) -> i64))
  (frame (c-fn ((s (ptr Host mut)) (id i64) (x i64) (y i64) (w i64) (h i64)) -> i64))
  (i32_prop (c-fn ((s (ptr Host mut)) (id i64) (p i64) (x i64)) -> i64))
  (str_prop (c-fn ((s (ptr Host mut)) (id i64) (p i64) (utf8 i64) (n i64)) -> i64))
  (unset (c-fn ((s (ptr Host mut)) (id i64) (p i64)) -> i64)) (tap (c-fn ((s (ptr Host mut)) (id i64) (handler i64) (epoch i64)) -> i64))
  (measure (c-fn ((s (ptr Host mut)) (font_id i64) (weight i64) (size i64) (max_w i64) (lines i64) (utf8 i64) (n i64) (w (ptr i32 mut)) (h (ptr i32 mut))) -> i64))
  (bind (c-fn ((s (ptr Host mut)) (id i64) (event i64) (handler i64) (epoch i64) (incarnation i64) (gen i64) (jump i64)) -> i64))
  (present (c-fn ((s (ptr Host mut)) (entries (ptr Presentation)) (depth i64) (epoch i64)) -> i64))
  (window (c-fn ((s (ptr Host mut)) (id i64) (window i64)) -> i64))
  (scroll (c-fn ((s (ptr Host mut)) (id i64) (y i64) (jump i64) (incarnation i64) (restore i64)) -> i64))
  (str_slice (c-fn ((s (ptr Host mut)) (id i64) (p i64) (utf8 (slice u8))) -> i64))
  (measure_slice (c-fn ((s (ptr Host mut)) (font_id i64) (weight i64) (size i64) (max_w i64) (lines i64) (utf8 (slice u8)) (w (ptr i32 mut)) (h (ptr i32 mut))) -> i64)))
;; The last two words of Ops as their callers see them: a slice is an address and a length.
(struct-layout OpsWords
  (ops (array i64 17)) (str_words (c-fn ((s (ptr Host mut)) (id i64) (p i64) (utf8 i64) (n i64)) -> i64))
  (measure_words (c-fn ((s (ptr Host mut)) (font_id i64) (weight i64) (size i64) (max_w i64) (lines i64) (utf8 i64) (n i64) (w (ptr i32 mut)) (h (ptr i32 mut))) -> i64)))
(def- to-ops ((p c-ptr)) -> (ptr Ops mut) (return (ptr-cast p (ptr Ops mut))))
(def- to-ops-words ((p c-ptr)) -> (ptr OpsWords) (return (ptr-cast p (ptr OpsWords))))
;; Keeps the table in ops_calls, whose address on-init passes to e_create. 0, or -1.
(def- host_ops_fill ((m (ptr Host mut))) -> i64
  (let ((p i64 (c_calloc 1 (sizeof Ops))))
    (if (= p 0) (return -1))
    (field-put! Host ops_calls m p)
    (let ((t0 (ptr Ops mut) (call-leaf to-ops p)))
      (field-put! Ops reset t0 (leaf-addr op-reset)) (field-put! Ops create t0 (leaf-addr op-create))
      (field-put! Ops destroy t0 (leaf-addr op-destroy)) (field-put! Ops root t0 (leaf-addr op-root))
      (field-put! Ops insert t0 (leaf-addr op-insert)) (field-put! Ops remove t0 (leaf-addr op-remove))
      (field-put! Ops move t0 (leaf-addr op-move)) (field-put! Ops frame t0 (leaf-addr op-frame))
      (field-put! Ops i32_prop t0 (leaf-addr op-i32)) (field-put! Ops str_prop t0 (leaf-addr op-str))
      (field-put! Ops unset t0 (leaf-addr op-unset)) (field-put! Ops tap t0 (leaf-addr op-tap))
      (field-put! Ops measure t0 (leaf-addr op-measure)) (field-put! Ops bind t0 (leaf-addr op-bind))
      (field-put! Ops present t0 (leaf-addr op-present)) (field-put! Ops window t0 (leaf-addr op-window))
      (field-put! Ops scroll t0 (leaf-addr op-scroll)) (field-put! Ops str_slice t0 (leaf-addr op-str-slice))
      (field-put! Ops measure_slice t0 (leaf-addr op-measure-slice)))
    (return 0)))
