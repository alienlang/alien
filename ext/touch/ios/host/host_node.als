;;; ext/touch/ios/host/host_node.als -- The record of one node, and the registry that finds it by id.
;;;
;;; - The registry holds one reference and the parent's child list another, as the strong references of ARC did, so a node that is
;;;   destroyed before it is removed stays valid for its parent.
;;; - An operation holds its node until it returns (host_ops.als). Any other function that uses a node after a message must hold it
;;;   too, with node-retain and node-release, if that message can run app code.
;;; - No later work keeps a node address. Keep id and serial, and ask find-serial again on the main thread.
;;; - A function takes at most one typed node, and finds the host with host-of: the compiler rejects a call with two typed pointers of
;;;   unknown origin if one is writable. A second node goes as an i64 address and becomes typed again with to-node.

;; The state of a node, null once its host has let go of all nodes.
(def- host-of ((n (ptr Node))) -> (ptr Host mut)
  (if (ptr-null? n) (return (null-ptr (ptr Host mut))))
  (return (call-leaf to-host (field-get Node owner n))))

;; ---- Fields with a rule ----

;; Value of AM_PROP_* p as a signed number, 0 outside 1 to 32, and whether the app set it.
(def- prop ((n (ptr Node)) (p i64)) -> i64
  (if (or (< p 1) (> p 32)) (return 0))
  (return (field-at Node props n (- p 1))))
(def- prop-set ((n (ptr Node)) (p i64)) -> i64
  (if (or (< p 1) (> p 32)) (return 0))
  (return (bit-and (shr (field-get Node props_mask n) (- p 1)) 1)))
;; Handler id bound to AM_EV_* e, 0 for none.
(def- handler ((n (ptr Node)) (e i64)) -> i64
  (if (or (< e 0) (> e 18)) (return 0))
  (return (if (= e 0) (field-get Node handler_0 n) (field-at Node handlers_rest n (- e 1)))))
(def- put-handler ((n (ptr Node mut)) (e i64) (id i64)) -> i64
  (if (or (< e 0) (> e 18)) (return -1))
  (if (= e 0) (field-put! Node handler_0 n id) (field-at-put! Node handlers_rest n (- e 1) id))
  (return 0))
;; The body scroll view of a presented root at +1, or 0. The caller releases it.
(def- node-body ((n (ptr Node mut))) -> i64
  (if (= (field-get Node body_slot n) 0) (return 0))
  (return (c_load_weak (ptr-field Node body_slot n))))

;; ---- Lifetime ----

;; A node with one reference, which registry-add gives to the registry. It retains the view. Null without memory.
(def- node-new ((s (ptr Host mut)) (id i64) (kind i64) (view i64)) -> (ptr Node mut)
  (let ((n (ptr Node mut) (call-leaf to-node (c_calloc 1 (sizeof Node)))))
    (if (ptr-null? n) (return (null-ptr (ptr Node mut))))
    (field-put! Node id n id) (field-put! Node kind n kind) (field-put! Node refs n 1)
    (field-put! Host last_serial s (+ (field-get Host last_serial s) 1))
    (field-put! Node serial n (field-get Host last_serial s))
    (field-put! Node owner n (ptr-addr s)) (field-put! Node keeper n (field-get Host controller s))
    (field-put! Node view n (c_retain view))
    (return n)))
(def- node-retain ((n (ptr Node mut))) -> i64
  (if (not (ptr-null? n)) (field-put! Node refs n (+ (field-get Node refs n) 1)))
  (return 0))

;; Drops one reference. The last one lets go of the children, then of every object. A chain of nodes that go together is walked with a
;; list through their parent fields, since a leaf can't call itself.
(def- node-release ((n (ptr Node mut))) -> i64
  (if (ptr-null? n) (return 0))
  (field-put! Node refs n (- (field-get Node refs n) 1))
  (if (> (field-get Node refs n) 0) (return 0))
  (field-put! Node parent n 0)
  (let ((list0 i64 (ptr-addr n)))
    (while (!= list0 0)
      (let* ((x (ptr Node mut) (call-leaf to-node list0)) (kids i64 (field-get Node kids x)) (i i64 (field-get Node kid_count x)) (at0 i64 list0))
        (set! list0 (field-get Node parent x))
        (while (> i 0)
          (set! i (- i 1))
          (let ((k (ptr Node mut) (call-leaf to-node (call-leaf load-word (+ kids (* 8 i))))))
            (if (= (field-get Node parent k) at0) (field-put! Node parent k 0))
            (field-put! Node refs k (- (field-get Node refs k) 1))
            (if (<= (field-get Node refs k) 0) (progn (field-put! Node parent k list0) (set! list0 (ptr-addr k))))))
        (c_free kids)
        (c_destroy_weak (ptr-field Node body_slot x))
        (call-leaf release-words (+ at0 (offsetof Node hosted)) 25)
        (c_store (ptr-field Node native_token x) 0)
        (c_store (ptr-field Node view x) 0)
        (c_free at0)))
    (return 0)))

;; ---- Children ----

;; Child i, null outside the list.
(def- kid ((n (ptr Node)) (i i64)) -> (ptr Node mut)
  (if (or (< i 0) (>= i (field-get Node kid_count n))) (return (null-ptr (ptr Node mut))))
  (return (call-leaf to-node (call-leaf load-word (+ (field-get Node kids n) (* 8 i))))))
;; Place of the child at address k, -1 without it.
(def- kid-index ((n (ptr Node)) (k i64)) -> i64
  (let ((i i64 0) (count i64 (field-get Node kid_count n)) (p i64 (field-get Node kids n)))
    (while (< i count) (if (= (call-leaf load-word (+ p (* 8 i))) k) (return i)) (set! i (+ i 1)))
    (return -1)))
;; Inserts the node at address k at place i, 0 to count, and takes a reference. The caller sets its parent. -7 without memory and -1 for
;; a bad place, with the list unchanged.
(def- kid-insert ((n (ptr Node mut)) (i i64) (k i64)) -> i64
  (let ((c i64 (field-get Node kid_count n))
        (room i64 (field-get Node kid_cap n)))
    (if (or (= k 0) (< i 0) (> i c))
      (return -1))
    (if (>= c room)
      (let* ((cap i64 (if (= room 0) 4 (* 2 room))) (p i64 (c_realloc (field-get Node kids n) (* 8 cap))))
        (if (= p 0) (return -7))
        (field-put! Node kids n p) (field-put! Node kid_cap n cap)))
    (let ((p i64 (+ (field-get Node kids n) (* 8 i))))
      (c_memmove (+ p 8) p (* 8 (- c i)))
      (ptr-put-i64! (call-leaf to-words p) 0 k)
      (field-put! Node kid_count n (+ c 1)))
    (call-leaf node-retain (call-leaf to-node k))
    (return 0)))
;; Takes the child at address k out and drops its reference. -1 if it is not there.
(def- kid-remove ((n (ptr Node mut)) (k i64)) -> i64
  (let ((i i64 (call-leaf kid-index n k)) (c i64 (field-get Node kid_count n)))
    (if (< i 0) (return -1))
    (let ((p i64 (+ (field-get Node kids n) (* 8 i)))) (c_memmove p (+ p 8) (* 8 (- (- c i) 1))))
    (field-put! Node kid_count n (- c 1))
    (call-leaf node-release (call-leaf to-node k))
    (return 0)))

;; ---- Registry: an open-addressed table of Entry ----

(def- to-entries ((p c-ptr)) -> (ptr Entry mut) (return (ptr-cast p (ptr Entry mut))))
(def- probe-entry ((s (ptr Host)) (a i64) (op i64)) -> i64
  (let ((cap i64 (field-get Host entry_cap s)))
    (if (= (field-get Host entries s) 0) (return -1))
    (return (l_node_index (field-get Host entries s) (* (sizeof Entry) cap) cap (sizeof Entry) a op))))
(def- entry-node ((s (ptr Host)) (i i64)) -> i64
  (if (or (< i 0) (>= i (field-get Host entry_cap s))) (return 0))
  (return (field-get Entry node (call-leaf to-entries (field-get Host entries s)) i)))

;; The node of an id, null for none.
(def- find-node ((s (ptr Host)) (id i64)) -> (ptr Node mut)
  (if (= (field-get Host node_count s) 0) (return (null-ptr (ptr Node mut))))
  (return (call-leaf to-node (call-leaf entry-node s (call-leaf probe-entry s id 0)))))
;; The same node as when work was scheduled, null if it has gone since.
(def- find-serial ((s (ptr Host)) (id i64) (serial i64)) -> (ptr Node mut)
  (let ((n (ptr Node mut) (call-leaf find-node s id)))
    (if (or (ptr-null? n) (!= (field-get Node serial n) serial)) (return (null-ptr (ptr Node mut))))
    (return n)))

(def- registry-put ((s (ptr Host mut)) (id i64) (n i64)) -> i64
  (let ((i i64 (call-leaf probe-entry s id 0)))
    (if (< i 0) (return -1))
    (let ((e (ptr Entry mut) (call-leaf to-entries (field-get Host entries s))))
      (field-put! Entry key e i id) (field-put! Entry node e i n)
      (field-put! Host node_count s (+ (field-get Host node_count s) 1))
      (return 0))))
;; Makes room for one more node. -7 without memory, with the registry unchanged. Call it before the view is made.
(def- registry-reserve ((s (ptr Host mut))) -> i64
  (let* ((old-cap i64 (field-get Host entry_cap s)) (cap i64 (l_map_cap (field-get Host node_count s) old-cap)) (old i64 (field-get Host entries s)) (i i64 0))
    (if (= cap 0) (return 0))
    (if (< cap 0) (return -7))
    (let ((grown i64 (c_calloc cap (sizeof Entry))))
      (if (= grown 0) (return -7))
      (field-put! Host entries s grown) (field-put! Host entry_cap s cap) (field-put! Host node_count s 0)
      (while (< i old-cap)
        (let* ((e (ptr Entry mut) (call-leaf to-entries old)) (key i64 (field-get Entry key e i)) (n i64 (field-get Entry node e i)))
          (if (!= key 0) (call-leaf registry-put s key n)))
        (set! i (+ i 1)))
      (c_free old)
      (return 0))))
;; Registers a new node by address, whose reference the registry takes.
(def- registry-add ((s (ptr Host mut)) (n0 i64)) -> i64
  (if (= n0 0) (return -7))
  (let ((n (ptr Node mut) (call-leaf to-node n0))) (return (call-leaf registry-put s (field-get Node id n) n0))))
;; Forgets an id and drops the registry's reference. The leaf moves the keys, and the node of each moved key follows.
(def- registry-erase ((s (ptr Host mut)) (id i64)) -> i64
  (if (= (field-get Host node_count s) 0) (return -1))
  (let* ((hole i64 (call-leaf probe-entry s id 0)) (n i64 (call-leaf entry-node s hole)) (e (ptr Entry mut) (call-leaf to-entries (field-get Host entries s)))
         (from i64 0))
    (if (= n 0) (return -1))
    (while (>= from 0)
      (set! from (call-leaf probe-entry s hole 1))
      (field-put! Entry node e hole (if (< from 0) 0 (field-get Entry node e from)))
      (if (>= from 0) (set! hole from)))
    (field-put! Host node_count s (- (field-get Host node_count s) 1))
    (if (= (field-get Host pending_focus s) n) (field-put! Host pending_focus s 0))
    (call-leaf node-release (call-leaf to-node n))
    (return 0)))
;; First bucket at or after i with a node, -1 at the end. entry-node gives its address. A change of the registry ends the walk.
(def- registry-next ((s (ptr Host)) (i i64)) -> i64
  (if (or (= (field-get Host node_count s) 0) (>= i (field-get Host entry_cap s))) (return -1))
  (return (call-leaf probe-entry s i 2)))
;; Forgets every node. A node that someone still holds has no host from now on. The table is taken out first, since a view that goes
;; can call back, and is put back empty unless that call made a new one.
(def- registry-clear ((s (ptr Host mut))) -> i64
  (let ((old i64 (field-get Host entries s)) (cap i64 (field-get Host entry_cap s)) (i i64 0))
    (if (= (field-get Host node_count s) 0) (return 0))
    (field-put! Host node_count s 0) (field-put! Host entries s 0) (field-put! Host entry_cap s 0) (field-put! Host pending_focus s 0)
    (while (< i cap)
      (let* ((e (ptr Entry mut) (call-leaf to-entries old)) (n (ptr Node mut) (call-leaf to-node (field-get Entry node e i))))
        (if (not (ptr-null? n)) (field-put! Node owner n 0)))
      (set! i (+ i 1)))
    (set! i 0)
    (while (< i cap)
      (let* ((e (ptr Entry mut) (call-leaf to-entries old)) (n i64 (field-get Entry node e i)))
        (field-put! Entry key e i 0) (field-put! Entry node e i 0)
        (call-leaf node-release (call-leaf to-node n)))
      (set! i (+ i 1)))
    (if (= (field-get Host entries s) 0) (progn (field-put! Host entries s old) (field-put! Host entry_cap s cap)) (c_free old))
    (return 0)))

;; ---- Views to nodes ----

;; Marks a view with its node id, 0 for none. The id is the associated word itself: policy 0 keeps it as it is.
(def- mark-view ((h (ptr Host)) (view i64) (id i64)) -> i64
  (if (!= view 0) (c_mark view (field-get Host cells h) id 0))
  (return 0))
;; The node that shows a view, null for none. A stale mark finds another view.
(def- node-of-view ((s (ptr Host)) (view i64)) -> (ptr Node mut)
  (let ((id i64 (if (= view 0) 0 (c_marked view (field-get Host cells s)))))
    (if (= id 0) (return (null-ptr (ptr Node mut))))
    (let ((n (ptr Node mut) (call-leaf find-node s (bit-and id 4294967295))))
      (if (or (ptr-null? n) (!= (field-get Node view n) view)) (return (null-ptr (ptr Node mut))))
      (return n))))
