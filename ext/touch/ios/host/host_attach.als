;;; ext/touch/ios/host/host_attach.als -- Gives the empty AMUIKitViewController class its methods before main().
;;;
;;; - AMUIKitHost.m passes its own class, not a name lookup, from +load of the class or from +initialize if someone uses the class earlier. So
;;;   the methods are there before a category's or a subclass's +load. Attaching twice to the same class does nothing.
;;; - Nothing here sends a message to UIKit: only the Objective-C runtime is certain to be ready.

(const-cstr variable-name "_alien")
(const-cstr nsobject-name "NSObject")
(const-cstr field-protocol "UITextFieldDelegate")
(const-cstr scroll-protocol "UIScrollViewDelegate")
(const-cstr dealloc-method "dealloc v@: ")

(struct-layout BlockCalls (dealloc (c-fn ((self i64) (cmd i64)) -> i64)))
(def- to-block-calls ((p c-ptr)) -> (ptr BlockCalls mut) (return (ptr-cast p (ptr BlockCalls mut))))
;; The controller's identity makes the private runtime class unique even when two images define the same controller name.
(def- context-pair ((owner u64)) -> i64
  (local-buf name 32)
  (slice-memcpy! name 0 (bytes "AMUIKitContext_") 0 15)
  (let ((i i64 0))
    (while (< i 16)
      (let ((digit i64 (bit-and (shr owner (* i 4)) 15)))
        (put! name (+ i 15) (+ digit (if (< digit 10) 48 87))))
      (set! i (+ i 1))))
  (put! name 31 0)
  (return (c_alloc_pair (c_class nsobject-name) name 0)))
;; Creates the context class, 0 if the name is taken or there is no memory. The parts add callbacks before it is registered.
(def- context-class-new ((m (ptr Host mut))) -> i64
  (let ((c i64 (call-leaf context-pair (field-get Host controller_class m))) (p i64 (c_calloc 1 (sizeof BlockCalls))))
    (if (or (= c 0) (= p 0)) (return 0))
    (field-put! Host block_calls m p)
    (let ((t0 (ptr BlockCalls mut) (call-leaf to-block-calls p))) (field-put! BlockCalls dealloc t0 (leaf-addr on-context-dealloc)))
    (if (!= (call-leaf add-methods c (call-leaf to-words p) dealloc-method 1) 0) (return 0))
    (return c)))
;; Adopts a protocol that the runtime knows, which it does only if a loaded image refers to it. UIKit asks a delegate for its methods, not
;; for its protocol, so a missing one (0) is skipped.
(def- adopt ((c i64) (p i64)) -> i64 (if (!= p 0) (c_adopt c p)) (return 0))

;; Each part's methods, in the order of the parts. 0, or -1.
(def- all-methods ((m (ptr Host mut))) -> i64
  (if (!= (call-leaf host_ops_fill m) 0) (return -1))
  (if (!= (call-leaf host_native_methods m) 0) (return -1))
  (if (!= (call-leaf host_text_methods m) 0) (return -1))
  (if (!= (call-leaf host_image_methods m) 0) (return -1))
  (if (!= (call-leaf host_present_methods m) 0) (return -1))
  (if (!= (call-leaf host_control_methods m) 0) (return -1))
  (if (!= (call-leaf host_effects_methods m) 0) (return -1))
  (if (!= (call-leaf host_input_methods m) 0) (return -1))
  (if (!= (call-leaf host_scroll_methods m) 0) (return -1))
  (return (call-leaf host_anim_methods m)))

;; The methods of a debug build, which are in an object of their own. The shell gives its address only in such a build. 0, or -1.
(def- dev-part ((m (ptr Host)) (variable i64)) -> i64
  (if (= (call-leaf optional-word m 8) 0) (return 0))
  (return (call-fn-ptr (field-get Optional dev (call-leaf to-optional (field-get Host optional m))) (ptr-addr m) variable)))

;; Attaches one image's methods to its class. A repeat for that class succeeds. A different class in this image is an error.
;; Optional is the list host_dev.als describes; the shell keeps it alive.
;; +load runs on the main thread, but another thread that sends the class its first message at that time runs +initialize. The second one
;; to come waits, and finds the methods. No message goes to the class in between: that would wait for the +initialize that waits here.
(def am_uikit_host_attach_class ((c i64) (optional i64) (scroll_api i64)) -> i64
  (c_sync_enter c)
  (let ((rc i64 (call-leaf attach-class c optional scroll_api)))
    (c_sync_exit c)
    (return rc)))
(def- attach-class ((c i64) (optional i64) (scroll_api i64)) -> i64
  (let ((m (ptr Host mut) (call-leaf table)))
    (if (not (ptr-null? m)) (return (if (= c (field-get Host controller_class m)) 0 -2))))
  (let ((v i64 (if (= c 0) 0 (c_ivar c variable-name))))
    (if (= v 0) (return -1))
    (let ((m0 i64 (call-leaf table-new optional)))
      (if (= m0 0) (return -7))
      (let ((m (ptr Host mut) (call-leaf to-host m0)))
        (field-put! Host controller_class m c)
        (field-put! Host scroll_api m scroll_api)
        (field-put! Host context_class m (call-leaf context-class-new m))
        (if (= (field-get Host context_class m) 0) (return -7))
        (call-leaf adopt c (c_protocol field-protocol)) (call-leaf adopt c (c_protocol scroll-protocol))
        (if (!= (call-leaf all-methods m) 0) (return -3))
        (if (!= (call-leaf dev-part m (c_ivar_offset v)) 0) (return -3))
        (c_register_pair (field-get Host context_class m))
        (return (call-leaf publish m0 (c_ivar_offset v)))))))
