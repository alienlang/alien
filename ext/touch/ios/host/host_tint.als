;;; Text and icon colors, and the inherited tint of chrome tabs and chips.

;; The active tab uses system blue; the active chip uses white. The color is borrowed.
(def- host_tint_for ((n (ptr Node))) -> i64
  (if (ptr-null? n) (return 0))
  (let ((s (ptr Host mut) (call-leaf host-of n)) (role i64 (bit-and (field-get Node chrome_bits n) 255)))
    (if (ptr-null? s) (return 0))
    (return (cond
      ((= role 5) (call-leaf send (field-get Host class_uicolor s) (field-get Host system_blue_color s)))
      ((= role 7) (call-leaf send (field-get Host class_uicolor s) (field-get Host white_color s)))
      (t 0)))))

;; Look only as far as the nearest tinted role, even if it does not supply a color.
(def- host_tint_active ((n (ptr Node))) -> i64
  (let ((at0 i64 (ptr-addr n)))
    (while (!= at0 0)
      (let ((cur (ptr Node mut) (call-leaf to-node at0)))
        (if (!= (bit-and (field-get Node chrome_bits cur) 1024) 0) (return (call-leaf host_tint_for cur)))
        (set! at0 (field-get Node parent cur))))
    (return 0)))

;; Writes the foreground slot selected by the kind, icon flag and mode; the text field always uses its own color.
(def- host_tint_set_fg ((n (ptr Node mut)) (c i64) (mode i64)) -> i64
  (if (ptr-null? n) (return 0))
  (let ((s (ptr Host mut) (call-leaf host-of n)))
    (if (ptr-null? s) (return 0))
    (let ((slot i64 (l_view_slot (field-get Node kind n) (field-get Node icon n) mode))
          (v i64 (field-get Node view n)) (own i64 (field-get Node fg_color n)))
      (if (and (= mode 0) (or (= slot 1) (= slot 2) (= slot 4)))
        (progn (set! c (call-leaf host_tint_active n)) (if (= c 0) (set! c own))))
      (cond
        ((= slot 1) (call-leaf send-2 v (field-get Host set_title_color_for_state s) c 0))
        ((or (= slot 2) (= slot 3)) (call-leaf send-1 v (field-get Host set_text_color s) (if (= slot 2) c own)))
        ((or (= slot 4) (= slot 5)) (call-leaf send-1 v (field-get Host set_tint_color s) (if (= slot 4) c 0))))
      (return slot))))

;; Restore a node's own committed color, or the dynamic system label color.
(def- tint-restore-one ((s (ptr Host)) (n0 i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf to-node n0)))
    (return (call-leaf host_tint_set_fg n
      (if (!= (call-leaf prop-set n 2) 0) (field-get Node fg_color n)
        (call-leaf send (field-get Host class_uicolor s) (field-get Host label_color s))) 2))))

;; Puts the subviews of a view on the list of views still to visit, the first one last. A setter can change the live subviews; UIKit's array
;; is a copy, and the list keeps its views.
(def- tint-push ((s (ptr Host)) (todo i64) (parent i64)) -> i64
  (let* ((list0 i64 (call-leaf send parent (field-get Host subviews s))) (i i64 (call-leaf send list0 (field-get Host count s))))
    (while (> i 0)
      (set! i (- i 1))
      (let ((v i64 (call-leaf send-1 list0 (field-get Host object_at_index s) i)))
        (if (!= v 0) (call-leaf send-1 todo (field-get Host add_object s) v))))
    (return 0)))
(def- tint-pop ((s (ptr Host)) (todo i64)) -> i64
  (let ((v i64 (c_retain (call-leaf send todo (field-get Host last_object s)))))
    (if (!= v 0) (call-leaf send todo (field-get Host remove_last_object s)))
    (return v)))

;; The tint planner skips subtrees rooted at nested tinted chrome. Read the UIKit class only for an eligible tint.
(def- tint-step-view ((s (ptr Host)) (sub i64) (c i64) (restore i64)) -> i64
  (let* ((n (ptr Node mut) (call-leaf node-of-view s sub))
         (nf i64 (if (ptr-null? n) 0
                   (bit-or 1 (bit-or (bit-and (shr (field-get Node chrome_bits n) 9) 2)
                             (bit-or (if (!= (field-get Node icon n) 0) 4 0)
                                     (if (= (field-get Node kind n) 5) 8 0))))))
         (cls i64 0))
    (if (and (= restore 0) (= (bit-and nf 2) 0))
      (let ((sel i64 (field-get Host is_kind_of_class s)))
        (set! cls (cond
          ((!= (bit-and (call-leaf send-1 sub sel (field-get Host class_uibutton s)) 255) 0) 1)
          ((!= (bit-and (call-leaf send-1 sub sel (field-get Host class_uiimage_view s)) 255) 0) 2)
          ((!= (bit-and (call-leaf send-1 sub sel (field-get Host class_uilabel s)) 255) 0) 3)
          (t 0)))))
    (let ((step i64 (l_tint_step cls nf restore)))
      (cond
        ((= (bit-and step 7) 1) (call-leaf send-2 sub (field-get Host set_title_color_for_state s) c 0))
        ((= (bit-and step 7) 2) (call-leaf send-1 sub (field-get Host set_tint_color s) c))
        ((= (bit-and step 7) 3) (call-leaf send-1 sub (field-get Host set_text_color s) c))
        ((= (bit-and step 7) 4) (call-leaf tint-restore-one s (ptr-addr n))))
      (return step))))

;; Visits every view under root, parents before children and siblings in order, except below a step that skips its subtree. The list stands
;; for the recursion of the ObjC host.
(def- tint-descendants ((s (ptr Host)) (root i64) (c i64) (restore i64)) -> i64
  (let ((todo i64 (call-leaf send (field-get Host class_nsmutable_array s) (field-get Host new s))) (v i64 0))
    (call-leaf tint-push s todo root)
    (set! v (call-leaf tint-pop s todo))
    (while (!= v 0)
      (if (= (bit-and (call-leaf tint-step-view s v c restore) 8) 0) (call-leaf tint-push s todo v))
      (c_release v)
      (set! v (call-leaf tint-pop s todo)))
    (c_release todo)
    (return 0)))

;; Restore or tint the root itself first. Only a container without a foreground slot needs a subtree walk.
(def- tint-tree ((n (ptr Node mut)) (c i64) (restore i64)) -> i64
  (if (ptr-null? n) (return 0))
  (let ((s (ptr Host mut) (call-leaf host-of n)))
    (if (ptr-null? s) (return 0))
    (let ((controller i64 (call-leaf host-hold s)) (tint i64 (c_retain c)))
      (call-leaf node-retain n)
      (if (= (if (= restore 0) (call-leaf host_tint_set_fg n tint 1) (call-leaf tint-restore-one s (ptr-addr n))) 0)
        (call-leaf tint-descendants s (field-get Node view n) tint restore))
      (call-leaf node-release n)
      (c_release tint)
      (return (call-leaf let-go controller)))))

;; Apply a semantic tint through all unshielded descendants.
(def- host_tint_apply ((n (ptr Node mut)) (c i64)) -> i64 (return (call-leaf tint-tree n c 0)))

;; Restore each unshielded descendant's committed foreground.
(def- host_tint_restore ((n (ptr Node mut))) -> i64 (return (call-leaf tint-tree n 0 1)))
