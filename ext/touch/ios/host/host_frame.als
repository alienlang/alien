;;; ext/touch/ios/host/host_frame.als -- Frames and sibling order.
;;;
;;; - A frame becomes bounds and center, never `frame`, which is undefined under a transform.
;;; - A view that already has the right bounds or center gets no message, so a repeated frame costs reads only.

;; The bounds, center and body extent of n, from its layout frame and the safe top. No stack buffer is live in a deeper call than a
;; message, because --verify-ir follows each of those on its own.
(def- frame-geometry ((n (ptr Node mut)) (top f64) (g (ptr f64 mut) :borrowed)) -> i64
  (let ((at0 (ptr f64 mut) (ptr-field Node frame_x n)))
    (ptr-put-f64! g 0 (ptr-load-f64 at0 0)) (ptr-put-f64! g 1 (ptr-load-f64 at0 1))
    (ptr-put-f64! g 2 (ptr-load-f64 at0 2)) (ptr-put-f64! g 3 (ptr-load-f64 at0 3)) (ptr-put-f64! g 4 top)
    (return (l_frame_geom g))))
;; The top inset of the controller's view.
(def- frame-top ((s (ptr Host mut))) -> f64
  (let ((view i64 (call-leaf send (field-get Host controller s) (field-get Host view s))))
    (alloca-fixed in0 (array f64 4) (call-leaf safe-insets s view in0) (return (ptr-load-f64 in0 0)))))
;; A recursive frame or a destroyed node supersedes the older layout pass.
(def- frame-current ((n (ptr Node)) (serial i64)) -> i64
  (return (if (= (field-get Node frame_serial n) serial) (call-leaf tree-has n) 0)))
;; Writes bounds and center where they differ.
(def- frame-write ((n (ptr Node mut)) (top f64) (serial i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)) (view i64 (field-get Node view n)))
    (if (ptr-null? s) (return 0))
    (alloca-fixed g (array f64 6)
      (call-leaf frame-geometry n top g)
      (alloca-fixed now (array f64 4)
        (call-leaf bounds s view now)
        (if (= (call-leaf frame-current n serial) 0) (return 0))
        (if (= (bit-and (bit-and (f64-eq (ptr-load-f64 now 0) 0.0) (f64-eq (ptr-load-f64 now 1) 0.0))
                        (bit-and (f64-eq (ptr-load-f64 now 2) (ptr-load-f64 g 0)) (f64-eq (ptr-load-f64 now 3) (ptr-load-f64 g 1)))) 0)
          (call-leaf send-f4 view (field-get Host set_bounds s) 0.0 0.0 (ptr-load-f64 g 0) (ptr-load-f64 g 1)))
        (if (= (call-leaf frame-current n serial) 0) (return 0))
        (call-leaf center s view now)
        (if (= (call-leaf frame-current n serial) 0) (return 0))
        (if (= (bit-and (f64-eq (ptr-load-f64 now 0) (ptr-load-f64 g 2)) (f64-eq (ptr-load-f64 now 1) (ptr-load-f64 g 3))) 0)
          (call-leaf send-f2 view (field-get Host set_center s) (ptr-load-f64 g 2) (ptr-load-f64 g 3)))
        (return 0)))))
;; Lets the body scroll as far as the presented root n reaches.
(def- frame-extent ((n (ptr Node mut)) (top f64) (body i64) (serial i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)))
    (if (ptr-null? s) (return 0))
    (alloca-fixed g (array f64 6)
      (call-leaf frame-geometry n top g)
      (alloca-fixed now (array f64 2)
        (call-leaf content-size s body now)
        (if (= (call-leaf frame-current n serial) 0) (return 0))
        (if (= (bit-and (f64-eq (ptr-load-f64 now 0) (ptr-load-f64 g 4)) (f64-eq (ptr-load-f64 now 1) (ptr-load-f64 g 5))) 0)
          (call-leaf send-f2 body (field-get Host set_content_size s) (ptr-load-f64 g 4) (ptr-load-f64 g 5)))
        (return 0)))))

;; Applies the layout frame of n, then its chrome, its hosted view and, for a presented root, the extent of the body. Chrome.h 335-355.
(def- host_frame_apply ((n (ptr Node mut))) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)))
    (if (or (ptr-null? s) (= (call-leaf tree-has n) 0)) (return 0))
    (call-leaf tree-hold n)
    (field-put! Node frame_serial n (+ (field-get Node frame_serial n) 1))
    (let* ((serial i64 (field-get Node frame_serial n)) (body i64 (call-leaf node-body n)) (presented i64 (if (= body 0) 0 (if (= (call-leaf send (field-get Node view n) (field-get Host superview s)) body) 1 0)))
           (top f64 (if (= presented 0) 0.0 (call-leaf frame-top s))))
      (if (= (call-leaf frame-current n serial) 1) (call-leaf frame-write n top serial))
      (if (= (call-leaf frame-current n serial) 1) (call-leaf host_chrome_sync_layout n))
      (if (and (= (call-leaf frame-current n serial) 1) (!= (field-get Node hosted n) 0)) (call-leaf frame-hosted n))
      (if (= (call-leaf frame-current n serial) 1)
        (progn
          (field-put! Node framed n 1)
          (if (!= presented 0) (call-leaf frame-extent n top body serial))))
      (c_release body)
      (return (call-leaf op-leave n 0)))))

;; Makes the hosted view as large as the node's own view. The caller holds n.
(def- frame-hosted ((n (ptr Node mut))) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)) (view i64 (field-get Node hosted n)) (serial i64 (field-get Node frame_serial n)) (gen i64 (field-get Node mount_gen n)))
    (if (or (ptr-null? s) (= view 0)) (return 0))
    (c_retain view)
    (alloca-fixed b (array f64 4)
      (call-leaf bounds s (field-get Node view n) b)
      (if (and (= (call-leaf frame-current n serial) 1) (= (field-get Node mount_gen n) gen) (= (field-get Node hosted n) view))
        (call-leaf send-f4 view (field-get Host set_frame s) (ptr-load-f64 b 0) (ptr-load-f64 b 1) (ptr-load-f64 b 2) (ptr-load-f64 b 3)))
      (c_release view)
      (return 0))))

;; The view of child i, 0 outside the list.
(def- frame-kid-view ((n (ptr Node)) (i i64)) -> i64
  (let ((k (ptr Node mut) (call-leaf kid n i)))
    (if (= (call-leaf tree-has k) 0) (return 0))
    (let ((shown i64 (field-get Node shown_parent k)) (view i64 (field-get Node view k)))
      (if (= shown (ptr-addr n)) (return view))
      (if (!= shown (+ (ptr-addr n) 1)) (return 0))
      ;; UIKit can call the app both before and after changing the superview. Only in that interval ask UIKit, not the logical list.
      (return (call-leaf frame-attaching n (ptr-addr k) view)))))
(def- frame-attaching ((n (ptr Node)) (child i64) (view i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)) (k (ptr Node mut) (call-leaf to-node child)))
    (if (ptr-null? s) (return 0))
    (call-leaf node-retain k)
    (let* ((up i64 (call-leaf send view (field-get Host superview s)))
           (seen i64 (if (and (= up (field-get Node view n)) (= (call-leaf tree-has k) 1) (= (field-get Node parent k) (ptr-addr n))) view 0)))
      (call-leaf node-release k)
      (return seen))))

;; The siblings that the view of child i belongs between: (place before + 1) | (place after + 1) << 32, 0 for none.
(def- frame-neighbors ((n (ptr Node)) (i i64) (z i64)) -> i64
  (let ((count i64 (field-get Node kid_count n)) (by_z i64 (field-get Node z_count n)) (j i64 0))
    ;; Before and its z, after and its z, z of the child.
    (alloca-fixed zp (array i64 5)
      (ptr-put-i64! zp 0 -1) (ptr-put-i64! zp 1 0) (ptr-put-i64! zp 2 -1) (ptr-put-i64! zp 3 0) (ptr-put-i64! zp 4 z)
      (l_z_place zp i -1 0 (if (= by_z 0) count 0))
      (if (or (!= by_z 0)
              (and (> i 0) (= (call-leaf frame-kid-view n (- i 1)) 0))
              (and (< (+ i 1) count) (= (call-leaf frame-kid-view n (+ i 1)) 0)))
        (progn
          (ptr-put-i64! zp 0 -1) (ptr-put-i64! zp 2 -1)
          (while (< j count)
            (if (!= (call-leaf frame-kid-view n j) 0) (l_z_place zp i j (call-leaf kid-z n j) count))
            (set! j (+ j 1)))))
      (return (bit-or (+ (ptr-load-i64 zp 0) 1) (shl (+ (ptr-load-i64 zp 2) 1) 32))))))
(def- kid-z ((n (ptr Node)) (i i64)) -> i64
  (let ((k (ptr Node mut) (call-leaf kid n i))) (if (ptr-null? k) (return 0)) (return (call-leaf prop k 9))))

;; Puts the view of child i, the node at address k, at its place among its siblings: by z index, then by order. The order of the children
;; stays the logical one. Only this view moves, next to a sibling and never to a decoration such as the blur. The view of a node that is
;; gone may wait in a pool, so it goes nowhere. Host.m 636-650.
(def- host_frame_place ((n (ptr Node mut)) (k i64) (i i64)) -> i64
  (let* ((s (ptr Host mut) (call-leaf host-of n)) (view i64 (if (= k 0) 0 (field-get Node view (call-leaf to-node k)))) (parent i64 (field-get Node view n))
         (places i64 (call-leaf frame-neighbors n i (call-leaf kid-z n i))) (before i64 (call-leaf frame-kid-view n (- (bit-and places 4294967295) 1)))
         (after i64 (call-leaf frame-kid-view n (- (shr places 32) 1))))
    (if (or (ptr-null? s) (= view 0) (< i 0)) (return 0))
    (let* ((child (ptr Node mut) (call-leaf to-node k))
           (already i64 (if (and (= after 0) (= before 0)) (call-leaf send view (field-get Host superview s)) 0)))
      (if (or (= (call-leaf tree-has n) 0) (= (call-leaf tree-has child) 0) (!= (field-get Node parent child) (ptr-addr n))) (return 0))
      (if (or (!= after 0) (!= before 0) (!= already parent))
        (field-put! Node shown_parent child (+ (ptr-addr n) 1)))
      (cond
        ((!= after 0) (call-leaf send-2 parent (field-get Host insert_subview_below_subview s) view after))
        ((!= before 0) (call-leaf send-2 parent (field-get Host insert_subview_above_subview s) view before))
        ((!= already parent) (call-leaf send-1 parent (field-get Host add_subview s) view)))
      (if (and (= (call-leaf tree-has child) 1) (= (field-get Node parent child) (ptr-addr n)))
        (field-put! Node shown_parent child (ptr-addr n))))
    (return 0)))
