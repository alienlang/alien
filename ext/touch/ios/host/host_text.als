;;; ext/touch/ios/host/host_text.als -- Text fields: pending text and focus.
;;;
;;; Source: AMUIKitHost.m 308-320, 711-726 and 1276-1280.

;; Marked text defers the UIKit write, not the commit. Suppression needs no block.
(def- host_text_apply_pending ((n (ptr Node mut))) -> i64
  (if (ptr-null? n) (return 0))
  (let* ((s (ptr Host mut) (call-leaf host-of n)) (text0 i64 (field-get Node pending_text n)))
    (if (or (ptr-null? s) (!= (field-get Node kind n) 6) (= text0 0)) (return 0))
    ;; The setter can call the app, which can set another pending text.
    (call-leaf node-retain n) (c_retain text0)
    (let* ((c i64 (call-leaf host-hold s)) (v i64 (field-get Node view n))
           (marked i64 (call-leaf send v (field-get Host marked_text_range s)))
           (act i64 (l_text_state (ptr-field Node text_local n) 1 (if (= marked 0) 0 1))))
      (if (= act 3)
        (let ((was i64 (field-get Host suppressed s)))
          (field-put! Host suppressed s 1)
          (call-leaf send-1 v (field-get Host set_text s) text0)
          (field-put! Host suppressed s was)))
      (if (> act 0) (c_store (ptr-field Node committed_text n) (field-get Node pending_text n)))
      (if (>= act 2)
        (progn (l_text_state (ptr-field Node text_local n) 2 act) (c_store (ptr-field Node pending_text n) 0)))
      (call-leaf node-release n) (c_release text0)
      (return (call-leaf let-go c)))))

;; A deferred focus request never owns the old field or overrides a newer focus transfer.
(def- text-retry-focus ((c i64)) -> i64
  (let* ((owner i64 (call-leaf context-hold c)) (s (ptr Host mut) (call-leaf state-of owner)))
    (if (not (ptr-null? s))
      (call-leaf host_text_focus (call-leaf find-serial s (call-leaf context-word c 0) (call-leaf context-word c 1)) 0))
    (call-leaf let-go owner)
    (c_release c)
    (return 0)))

;; A direct request can resign or defer. An indirect one only retries the latest pending field.
(def- host_text_focus ((n (ptr Node mut)) (direct i64)) -> i64
  (if (ptr-null? n) (return 0))
  (let ((s (ptr Host mut) (call-leaf host-of n)) (at0 i64 (ptr-addr n)))
    (if (or (ptr-null? s) (!= (field-get Node kind n) 6) (and (= direct 0) (!= (field-get Host pending_focus s) at0))) (return 0))
    (call-leaf node-retain n)
    (let* ((owner i64 (call-leaf host-hold s)) (v i64 (field-get Node view n)) (want i64 (call-leaf prop n 32))
           (visible i64 (if (= (call-leaf send v (field-get Host window s)) 0) 0 (bit-and (call-leaf send v (field-get Host is_enabled s)) 255)))
           (first i64 (bit-and (call-leaf send v (field-get Host is_first_responder s)) 255))
           (act i64 (l_focus want direct visible first)) (rc i64 0))
      ;; Only a node of the registry may wait: the registry forgets the address when the node goes.
      (if (!= want 0)
        (field-put! Host pending_focus s
          (if (and (= first 0) (= (ptr-addr (call-leaf find-serial s (field-get Node id n) (field-get Node serial n))) at0)) at0 0))
        (if (= (field-get Host pending_focus s) at0) (field-put! Host pending_focus s 0)))
      (if (= act 1) (call-leaf send v (field-get Host resign_first_responder s)))
      (if (and (= act 2) (!= (bit-and (call-leaf send v (field-get Host become_first_responder s)) 255) 0)
               (= (field-get Host pending_focus s) at0))
        (field-put! Host pending_focus s 0))
      (if (and (!= direct 0) (= (field-get Host pending_focus s) at0))
        (let ((c i64 (call-leaf context-new s)))
          ;; Keep the pending request for attachment/viewDidAppear if the retry cannot be allocated.
          (if (= c 0) (set! rc -7)
            (progn
              (call-leaf context-put c 0 (field-get Node id n))
              (call-leaf context-put c 1 (field-get Node serial n))
              (set! rc (call-leaf later s c 0 (field-get TextCalls retry (call-leaf to-text-calls (field-get Host text_calls s)))))))))
      (call-leaf node-release n)
      (call-leaf let-go owner)
      (return rc))))

;; ---- Methods ----

;; A user-initiated focus transfer supersedes any pending request.
(def- on-begin-editing ((self i64) (cmd i64) (field i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (not (ptr-null? s)) (field-put! Host pending_focus s 0))
    (return 0)))

;; Ask again after superclass appearance, which can change the registry.
(def- on-appear ((self i64) (cmd i64) (animated i64)) -> i64
  (let ((owner i64 (c_retain self)) (h (ptr Host mut) (call-leaf table)))
    (if (not (ptr-null? h)) (call-leaf send-super self (field-get Host controller_class h) (field-get Host view_did_appear h) (bit-and animated 255)))
    (let ((s (ptr Host mut) (call-leaf state-of self)))
      (if (not (ptr-null? s)) (call-leaf host_text_focus (call-leaf to-node (field-get Host pending_focus s)) 0)))
    (return (call-leaf let-go owner))))

(const-cstr text-methods "textFieldDidBeginEditing: v@:@ viewDidAppear: v@:B ")
(struct-layout TextCalls
  (begin_editing (c-fn ((self i64) (cmd i64) (field i64)) -> i64))
  (appear (c-fn ((self i64) (cmd i64) (animated i64)) -> i64))
  (retry (c-fn ((c i64)) -> i64)))
(def- to-text-calls ((p c-ptr)) -> (ptr TextCalls mut) (return (ptr-cast p (ptr TextCalls mut))))
;; Adds the methods to the controller's class. 0, or -1.
(def- host_text_methods ((m (ptr Host mut))) -> i64
  (let ((p i64 (c_calloc 1 (sizeof TextCalls))))
    (if (= p 0) (return -1))
    (field-put! Host text_calls m p)
    (let ((t0 (ptr TextCalls mut) (call-leaf to-text-calls p)))
      (field-put! TextCalls begin_editing t0 (leaf-addr on-begin-editing)) (field-put! TextCalls appear t0 (leaf-addr on-appear))
      (field-put! TextCalls retry t0 (leaf-addr text-retry-focus)))
    (if (!= (call-leaf visual-setup m) 0) (return -1))
    (return (call-leaf add-methods (field-get Host controller_class m) (call-leaf to-words p) text-methods 2))))
