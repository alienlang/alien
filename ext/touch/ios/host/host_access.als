;;; ext/touch/ios/host/host_access.als -- Accessibility of a node and its ancestors, and the label of a hosted view.
;;;
;;; - The leaves of am_uikit_leaf_s.aln decide which view is a VoiceOver stop and what a node weighs in its parent. This file reads the
;;;   views, writes the five accessibility properties and adds the weights up. VoiceOver takes the reading order from the subviews.
;;; - A hosted view belongs to the app and may override its accessors, so each of them can run any app code.

;; ---- Nodes ----

;; The name that VoiceOver speaks, at +1 or 0: the node's label, or for a tappable node without one the text of its only child.
(def- access-name ((n (ptr Node mut))) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)) (label i64 (field-get Node label n)))
    (if (!= label 0) (return (c_retain label)))
    (if (or (ptr-null? s) (= (l_a11y_caption (field-get Node kid_count n) (field-get Node nested n) (field-get Node bindings n)) 0)) (return 0))
    (let ((k (ptr Node mut) (call-leaf kid n 0)))
      (if (or (ptr-null? k) (!= (field-get Node kind k) 4)) (return 0))
      (let ((view i64 (c_retain (field-get Node view k))) (text i64 0))
        (if (= (bit-and (call-leaf send view (field-get Host accessibility_elements_hidden s)) 255) 0)
          (set! text (c_retain (call-leaf send view (field-get Host text s)))))
        (c_release view)
        (return text)))))

;; 1 if the app or UIKit turned the control of n off. Buttons, fields and switches are the only controls that the host makes.
(def- access-disabled ((n (ptr Node)) (enabled i64)) -> i64
  (let ((kind i64 (field-get Node kind n)))
    (if (and (= (call-leaf prop-set n 11) 1) (= (call-leaf prop n 11) 0)) (return 1))
    (if (and (!= kind 5) (!= kind 6) (!= kind 10)) (return 0))
    (return (if (= (bit-and (call-leaf send (field-get Node view n) enabled) 255) 0) 1 0))))

;; A new projection, reset or destroy supersedes an in-flight projection. Initial create also projects before registration.
(def- access-current ((n (ptr Node)) (serial i64) (live0 i64)) -> i64
  (if (or (ptr-null? (call-leaf host-of n)) (!= (field-get Node access_serial n) serial)) (return 0))
  (return (if (= live0 0) 1 (call-leaf tree-has n))))

;; Writes the properties of one node, and its new weight to its parent. 1 if the weight changed. The caller holds n and the controller.
(def- access-node ((n (ptr Node mut))) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)) (view i64 (field-get Node view n)) (mask i64 (call-leaf prop n 22)) (role i64 (field-get Node role n))
        (serial i64 (+ (field-get Node access_serial n) 1)) (live0 i64 (call-leaf tree-has n)))
    (if (ptr-null? s) (return 0))
    (field-put! Node access_serial n serial)
    (let ((disabled i64 (call-leaf access-disabled n (field-get Host is_enabled s))))
      (if (= (call-leaf access-current n serial live0) 0) (return 0))
      (call-leaf send-1 view (field-get Host set_accessibility_traits s)
        (l_a11y_project (field-get Node intrinsic n) role (field-get Node bindings n) mask (ptr-field Host trait_none s) disabled)))
    (if (= (call-leaf access-current n serial live0) 0) (return 0))
    (call-leaf send-1 view (field-get Host set_accessibility_elements_hidden s) (if (= (bit-and mask 4) 0) 0 1))
    (if (= (call-leaf access-current n serial live0) 0) (return 0))
    (let* ((name i64 (call-leaf access-name n)) (named i64 (if (= (call-leaf send name (field-get Host length s)) 0) 0 1))
           (meaning i64 (if (= named 0) (if (= role 0) 0 3) (if (and (!= (field-get Node icon n) 0) (= role 0)) 1 2)))
           (plan i64 (l_element (field-get Node kind n) mask (field-get Node kid_count n) (field-get Node nested n) meaning (field-get Node bindings n)))
           (weight i64 (sar plan 1)) (change i64 (- weight (field-get Node weight n))))
      (if (= (call-leaf access-current n serial live0) 1)
        (call-leaf send-1 view (field-get Host set_is_accessibility_element s) (bit-and plan 1)))
      (if (= (call-leaf access-current n serial live0) 1)
        (call-leaf send-1 view (field-get Host set_accessibility_label s) (if (and (= (bit-and plan 1) 1) (= named 1)) name (field-get Node label n))))
      (c_release name)
      (if (= change 0) (return 0))
      (if (= (call-leaf access-current n serial live0) 0) (return 0))
      (let ((up (ptr Node mut) (call-leaf to-node (field-get Node parent n))))
        (if (not (ptr-null? up)) (field-put! Node nested up (+ (field-get Node nested up) change))))
      (field-put! Node weight n weight)
      (return 1))))

;; Projects traits, label and element state of n, then of each ancestor whose subtree weight changed. It never looks at siblings.
;; Host.m 519-545.
(def- host_access_sync ((n (ptr Node mut))) -> i64
  (if (ptr-null? (call-leaf host-of n)) (return 0))
  (let ((controller i64 (c_retain (field-get Node keeper n))) (at0 i64 (ptr-addr n)))
    (call-leaf node-retain n)
    (while (!= at0 0)
      (let* ((x (ptr Node mut) (call-leaf to-node at0)) (more i64 (call-leaf access-node x)) (up i64 (if (= more 0) 0 (field-get Node parent x))))
        (call-leaf node-retain (call-leaf to-node up))
        (call-leaf node-release x)
        (set! at0 up)))
    (return (call-leaf let-go controller))))

;; ---- Hosted views ----

;; The label that was set, borrowed: UIView's own getter answers only that, while the getter of a control falls back to its text.
(def- stored-label ((h (ptr Host)) (view i64)) -> i64
  (if (= view 0) (return 0))
  (alloca-fixed info Super
    (field-put! Super receiver info view)
    (field-put! Super class info (field-get Host class_uiview h))
    (return (c_super info (field-get Host accessibility_label h) 0))))
;; The label as applied_label was read. stored 1 means that the view keeps an applied label where UIView does.
(def- held-label ((h (ptr Host)) (view i64) (stored i64)) -> i64
  (if (!= stored 0) (return (call-leaf stored-label h view)))
  (return (call-leaf send view (field-get Host accessibility_label h))))
;; isEqual:, 0 for no object.
(def- same-object ((h (ptr Host)) (a i64) (b i64)) -> i64
  (return (if (= (bit-and (call-leaf send-1 a (field-get Host is_equal h) b) 255) 0) 0 1)))
;; The current mount's identity. native_calls is a process-unique association key.
(def- hosted-token ((h (ptr Host)) (view i64)) -> i64
  (return (if (= view 0) 0 (c_marked view (field-get Host native_calls h)))))
;; The shell catches exceptions from this app-owned setter. 1 on success (including nil receiver), 0 on exception.
(def- hosted-set-label ((view i64) (label i64)) -> i64
  (return (call-fn-ptr (c_label_setter) view label)))
;; An accessor can transfer, unmount or rename a view. Do not finish the old projection in that case.
(def- name-current ((n (ptr Node)) (serial i64) (token i64) (view i64)) -> i64
  (return (if (and (= (field-get Node name_serial n) serial) (= (field-get Node native_token n) token) (= (field-get Node hosted n) view)) 1 0)))

;; Gives a hosted view the node's label, or its own label back for 0, unless the view has set another one since. Host.m 326-345.
(def- host_access_name_hosted ((n (ptr Node mut)) (label i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)) (view i64 (field-get Node hosted n)))
    (if (or (ptr-null? s) (= view 0)) (return 0))
    (call-leaf tree-hold n)
    (c_retain label) (c_retain view)
    (field-put! Node name_serial n (+ (field-get Node name_serial n) 1))
    (let* ((serial i64 (field-get Node name_serial n)) (token i64 (c_retain (field-get Node native_token n)))
           (applied i64 (c_retain (field-get Node applied_label n))) (own i64 (c_retain (field-get Node host_label n)))
           (stored i64 (c_retain (call-leaf stored-label s view)))
           (now i64 (c_retain (if (!= stored 0) stored (call-leaf send view (field-get Host accessibility_label s)))))
           (renamed i64 (if (= applied 0) 0 (call-leaf same-object s applied (call-leaf held-label s view (field-get Node host_base n)))))
           (op i64 (l_host_label 1 (if (= label 0) 0 1) renamed)) (ok i64 1))
      (if (and (= op 3) (= (call-leaf name-current n serial token view) 1))
        (progn
          ;; What the view answers without a stored label is computed, and needs no saving.
          (set! ok (call-leaf hosted-set-label view 0))
          (c_release own)
          (set! own (if (and (= stored 0) (= (call-leaf same-object s now (call-leaf send view (field-get Host accessibility_label s))) 1)) 0
                      (call-leaf send now (field-get Host copy s))))))
      (if (= (call-leaf name-current n serial token view) 1)
        (if (< op 2)
          (progn
            ;; Hand it back at most once, even when the restoring setter calls unmount itself.
            (call-leaf name-note n token 0 0 0)
            (if (= op 1) (set! ok (call-leaf hosted-set-label view own))))
          (if (!= ok 0)
            (set! ok (call-leaf name-apply n label view own token serial))))
        (if (and (= op 3) (= (call-leaf hosted-token s view) 0)) (call-leaf hosted-set-label view own)))
      (c_release now) (c_release stored) (c_release own) (c_release applied) (c_release token) (c_release view) (c_release label)
      (return (call-leaf op-leave n (if (= ok 0) -1 0))))))

;; Cache the labels in the mount context as well, for a transfer after its controller has gone off main.
(def- name-note ((n (ptr Node mut)) (token i64) (base i64) (held i64) (own i64)) -> i64
  (field-put! Node host_base n base)
  (c_store (ptr-field Node applied_label n) held)
  (c_store (ptr-field Node host_label n) own)
  (call-leaf context-put token 2 base) (call-leaf context-keep token 0 held) (call-leaf context-keep token 1 own)
  (return 0))
;; Apply a label, then record what the view actually kept. Repair a setter that threw after writing, or unmounted during its write.
(def- name-apply ((n (ptr Node mut)) (label i64) (view i64) (own i64) (token i64) (serial i64)) -> i64
  (let* ((h (ptr Host mut) (call-leaf table)) (ok i64 (call-leaf hosted-set-label view label))
         (current i64 (call-leaf name-current n serial token view)))
    (if (and (!= ok 0) (= current 1))
      (let* ((base i64 (if (= (call-leaf stored-label h view) 0) 0 1))
             (held i64 (call-leaf send (call-leaf held-label h view base) (field-get Host copy h))))
        (if (= (call-leaf name-current n serial token view) 1) (call-leaf name-note n token base held own))
        (c_release held))
      (if (or (= current 1) (= (call-leaf hosted-token h view) 0)) (call-leaf hosted-set-label view own)))
    (return ok)))

;; A context without a controller, at +1, 0 without memory. A weak reference to a controller that is being deallocated ends the app, so
;; its dealloc must not call context-new.
(def- blank-context () -> i64
  (let ((h (ptr Host mut) (call-leaf table))) (if (ptr-null? h) (return 0)) (return (c_instance (field-get Host context_class h) (sizeof Context)))))
(def- hand-back ((h (ptr Host)) (view i64) (token i64)) -> i64
  (if (or (= token 0) (!= (call-leaf hosted-token h view) token)) (return 0))
  (let ((applied i64 (c_retain (call-leaf context-object token 0))) (own i64 (c_retain (call-leaf context-object token 1))))
    (if (and (!= applied 0) (= (call-leaf same-object h applied (call-leaf held-label h view (call-leaf context-word token 2))) 1)
             (= (call-leaf hosted-token h view) token))
      (call-leaf hosted-set-label view own))
    (c_release own) (c_release applied)
    (return 0)))
;; Objects: the view and the mount context whose label may be restored.
(def- on-hand-back ((c i64)) -> i64
  (call-leaf hand-back (call-leaf table) (call-leaf context-object c 0) (call-leaf context-object c 1))
  (c_release c)
  (return 0))
;; Hands a hosted view its own label back when the controller goes, because the app may keep the view. The controller's dealloc calls this
;; for each node, on any thread; the view is touched on the main thread. -7 without memory. Host.m 1583-1593.
(def- host_access_release_name ((n (ptr Node mut))) -> i64
  (let ((h (ptr Host mut) (call-leaf table)) (token i64 (field-get Node native_token n)) (view i64 (field-get Node hosted n)) (c i64 0))
    (if (or (ptr-null? h) (= token 0) (= (field-get Node applied_label n) 0)) (return 0))
    (set! c (call-leaf blank-context))
    (if (= c 0) (return -7))
    (call-leaf context-keep c 0 view) (call-leaf context-keep c 1 token)
    (return (call-leaf main-or-later h c (field-get NativeCalls hand_back (call-leaf to-native-calls (field-get Host native_calls h)))))))
