;;; ext/touch/ios/host/host_native.als -- Views that the app supplies.
;;;
;;; - A factory is a context with the app's three blocks: create, update, destroy. Its weak controller is unused.
;;; - The blocks run through c_try_create and the like only, and may do anything: throw, end the node or the controller, or answer a view
;;;   that another node shows. So each step after one asks again what the node still has.
;;; - A view belongs to the last node that mounted it. The node before loses it, and only the last one tells the app that it is gone.
;;; - An emit block keeps a context with the node's id and mount generation. An event from another thread runs later on the main one, and
;;;   one of an earlier mount or a node with a reused id finds another generation.

;; The factory of a kind, borrowed, or 0.
(def- native-factory ((s (ptr Host)) (kind i64)) -> i64
  (if (= kind 0) (return 0))
  (return (call-leaf send-1 (field-get Host factories s) (field-get Host object_for_key s) kind)))
(const-cstr native-no-config "")
;; The config string at +1, "" for none. 0 without memory.
(def- native-config ((n (ptr Node))) -> i64
  (if (!= (field-get Node native_config n) 0) (return (c_retain (field-get Node native_config n))))
  (return (c_string 0 native-no-config 134217984)))

;; ---- Events ----

;; Sends an event of the mount that context c names. Main thread. Host.m 368-379.
(def- native-deliver ((c i64) (code i64) (a i64) (b i64) (payload i64)) -> i64
  (let* ((controller i64 (call-leaf context-hold c)) (s (ptr Host mut) (call-leaf state-of controller)))
    (if (ptr-null? s) (return (call-leaf let-go controller)))
    (let ((id i64 (call-leaf context-word c 0)))
      (if (= (call-leaf native-handler s id c) 0) (return (call-leaf let-go controller)))
      (let* ((data i64 (c_retain (call-leaf send-1 payload (field-get Host data_using_encoding s) 4)))
             (size i64 (call-leaf send data (field-get Host length s))) (bytes i64 (call-leaf send data (field-get Host bytes s)))
             (h0 i64 (call-leaf native-handler s id c)))
        ;; No payload is an empty one. One that UTF-8 can't express, or longer than AM_NATIVE_EVENT_STR_MAX, is dropped.
        (if (and (!= h0 0) (or (= payload 0) (and (!= data 0) (or (= size 0) (!= bytes 0)))) (u<= size 4096))
          (progn
            (e_send_native (field-get Host engine s) id h0 (e_view_epoch (field-get Host engine s)) code a b bytes size 0)
            (call-leaf send controller (field-get Host dispatch_committed_effects s))))
        (c_release data))
      (return (call-leaf let-go controller)))))
;; The context's identity cannot repeat while a stale emit block still keeps it, even after a generation wraps.
(def- native-handler ((s (ptr Host)) (id i64) (c i64)) -> i64
  (let ((n (ptr Node mut) (call-leaf find-node s id)))
    (if (or (ptr-null? n) (!= (field-get Node native_token n) c) (!= (field-get Node mount_gen n) (call-leaf context-word c 1))) (return 0))
    (return (call-leaf handler n 18))))
;; Objects: the emit block's context and the payload. Words: code and the two numbers.
(def- on-native-later ((m i64)) -> i64
  (call-leaf native-deliver (call-leaf context-object m 0) (call-leaf context-word m 0) (call-leaf context-word m 1) (call-leaf context-word m 2) (call-leaf context-object m 1))
  (c_release m)
  (return 0))
;; The emit block: at once on the main thread, else later, with a copy of the payload. The app may let go of the block or change the payload
;; meanwhile. Without memory for the copy the event is lost, as without memory for the context.
(def- on-native-emit ((block i64) (code0 i64) (a0 i64) (b0 i64) (payload i64)) -> i64
  (let ((c i64 (call-leaf block-context block)) (h (ptr Host mut) (call-leaf table)) (code i64 (sar (shl code0 32) 32)) (a i64 (bit-and a0 4294967295)) (b i64 (sar (shl b0 32) 32)))
    (if (or (= c 0) (ptr-null? h)) (return 0))
    (c_retain c)
    (if (!= (call-leaf on-main h) 0)
      (progn
        (call-leaf native-deliver c code a b payload)
        (c_release c)
        (return 0)))
    (let ((text i64 (call-leaf send payload (field-get Host copy h))) (m i64 0))
      (if (and (= text 0) (!= payload 0)) (progn (c_release c) (return 0)))
      (set! m (call-leaf blank-context))
      (call-leaf context-keep m 0 c) (call-leaf context-keep m 1 text)
      (c_release text)
      (c_release c)
      (call-leaf context-put m 0 code) (call-leaf context-put m 1 a) (call-leaf context-put m 2 b)
      (return (call-leaf later h m 0 (field-get NativeCalls deliver (call-leaf to-native-calls (field-get Host native_calls h))))))))

;; ---- Mounting ----

;; Takes a view from the node that held it before, even across controllers. The association holds a mount context, not a node address.
(def- native-take ((h (ptr Host)) (view i64) (old i64)) -> i64
  (if (= old 0) (return 0))
  (c_retain old)
  (let* ((controller i64 (call-leaf context-hold old)) (s (ptr Host mut) (call-leaf state-of controller)))
    (if (not (ptr-null? s))
      (let ((o (ptr Node mut) (call-leaf find-node s (call-leaf context-word old 0))))
        (if (and (not (ptr-null? o)) (= (field-get Node native_token o) old) (= (field-get Node hosted o) view))
          (progn
            (call-leaf node-retain o)
            (call-leaf host_access_name_hosted o 0)
            (if (= (field-get Node native_token o) old)
              (progn (c_store (ptr-field Node native_token o) 0) (c_store (ptr-field Node hosted o) 0)))
            (call-leaf node-release o)))))
    (if (ptr-null? s) (call-leaf hand-back h view old))
    (if (= (call-leaf hosted-token h view) old) (c_mark view (field-get Host native_calls h) 0 0))
    (c_release old)
    (return (call-leaf let-go controller))))
;; 1 while n is registered and in the mount of generation gen.
(def- native-current ((n (ptr Node)) (gen i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)))
    (if (or (ptr-null? s) (!= (field-get Node mount_gen n) gen)) (return 0))
    (return (if (= (ptr-addr (call-leaf find-serial s (field-get Node id n) (field-get Node serial n))) (ptr-addr n)) 1 0))))
;; 1 if a view sits in the view of another node, of any controller.
(def- native-elsewhere ((n (ptr Node)) (view i64)) -> i64
  (let* ((h (ptr Host mut) (call-leaf table)) (up i64 (call-leaf send view (field-get Host superview h))))
    (if (or (= up 0) (= up (field-get Node view n))) (return 0))
    (return (if (= (c_marked up (field-get Host cells h)) 0) 0 1))))
;; Tells the app that a view is no longer shown, and takes it out of the tree unless another node shows it.
(def- native-drop ((n (ptr Node)) (factory i64) (view i64)) -> i64
  (let ((h (ptr Host mut) (call-leaf table)) (destroy i64 (call-leaf context-object factory 2)))
    (if (!= (call-leaf hosted-token h view) 0) (return 0))
    (if (!= destroy 0) (c_try_destroy destroy view))
    (if (and (= (call-leaf hosted-token h view) 0) (= (call-leaf native-elsewhere n view) 0) (= (call-leaf hosted-token h view) 0))
      (call-leaf send view (field-get Host remove_from_superview h)))
    (return 0)))

;; Shows a new view, borrowed, in n. Every message to it can run app code that ends the mount. Host.m 383-387.
(def- native-show ((n (ptr Node mut)) (factory i64) (gen i64) (view i64) (token i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)))
    ;; The block ended the node: the app gets its view back.
    (if (or (ptr-null? s) (= (call-leaf native-current n gen) 0)) (return (call-leaf native-drop n factory view)))
    ;; UIKit throws for a view that contains the node.
    (if (!= (bit-and (call-leaf send-1 (field-get Node view n) (field-get Host is_descendant_of_view s) view) 255) 0) (return 0))
    (if (= (call-leaf native-current n gen) 0) (return (call-leaf native-drop n factory view)))
    (call-leaf native-take s view (call-leaf hosted-token s view))
    (if (= (call-leaf native-current n gen) 0) (return (call-leaf native-drop n factory view)))
    ;; Another mount may have won during the old view's label callback.
    (if (!= (call-leaf hosted-token s view) 0) (return 0))
    (c_store (ptr-field Node hosted n) view)
    (c_mark view (field-get Host native_calls s) token 1)
    (call-leaf frame-hosted n)
    (if (= (field-get Node native_token n) token)
      (call-leaf send-1 view (field-get Host set_autoresizing_mask s) 18))
    (if (= (field-get Node native_token n) token)
      (call-leaf send-1 (field-get Node view n) (field-get Host add_subview s) view))
    (if (= (field-get Node native_token n) token) (return (call-leaf host_access_name_hosted n (field-get Node label n))))
    ;; Unmounted while it moved in. Never remove a view another mount now owns.
    (if (and (= (call-leaf hosted-token s view) 0) (= (call-leaf send view (field-get Host superview s)) (field-get Node view n))
             (= (call-leaf hosted-token s view) 0)) (call-leaf send view (field-get Host remove_from_superview s)))
    (return 0)))
(def- native-create ((n (ptr Node mut))) -> i64
  (if (ptr-null? (call-leaf host-of n)) (return 0))
  (let* ((s (ptr Host mut) (call-leaf host-of n)) (kind i64 (c_retain (field-get Node native_kind n))) (factory i64 (c_retain (call-leaf native-factory s kind)))
         (create i64 (call-leaf context-object factory 0)) (rc i64 0))
    ;; A kind that nobody registered leaves the node's own view empty.
    (if (!= create 0)
      (let* ((c i64 (call-leaf context-new s)) (config i64 (call-leaf native-config n)) (gen i64 (field-get Node mount_gen n))
             (emit i64 (call-leaf block-new s (call-leaf call-word (field-get Host native_calls s) (offsetof NativeCalls emit)) c)))
        (call-leaf context-put c 0 (field-get Node id n)) (call-leaf context-put c 1 gen)
        (if (or (= emit 0) (= config 0))
          (progn (field-put! Node mounted n 0) (set! rc -7))
          (if (= (call-leaf native-current n gen) 1)
            (progn
              (c_store (ptr-field Node native_token n) c)
              (let ((view i64 (c_retain (c_try_create create kind config (field-get Host controller s) emit))))
                (if (!= view 0) (call-leaf native-show n factory gen view c))
                (c_release view)))))
        (c_block_release emit) (c_release config) (c_release c)))
    (c_release factory) (c_release kind)
    (return rc)))
;; Creates the hosted view of n if its kind is known and it has none. A block that throws or answers nil is not asked again. -7 without
;; memory, and then the next write of the kind tries again. Host.m 359-388.
(def- host_native_mount ((n (ptr Node mut))) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)))
    (if (or (ptr-null? s) (!= (field-get Node mounted n) 0) (= (call-leaf tree-has n) 0)) (return 0))
    (call-leaf tree-hold n)
    (if (or (= (call-leaf send (field-get Node native_kind n) (field-get Host length s)) 0)
            (= (call-leaf tree-has n) 0) (!= (field-get Node mounted n) 0)) (return (call-leaf op-leave n 0)))
    (field-put! Node mounted n 1)
    (return (call-leaf op-leave n (call-leaf native-create n)))))

;; Takes the hosted view of n out and tells the app. Events of its emit block stop, with or without a view. Host.m 347-357.
(def- host_native_unmount ((n (ptr Node mut))) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)) (view i64 (field-get Node hosted n)))
    (if (ptr-null? s) (return 0))
    (field-put! Host last_mount s (+ (field-get Host last_mount s) 1))
    (field-put! Node mount_gen n (field-get Host last_mount s))
    (if (= view 0) (progn (c_store (ptr-field Node native_token n) 0) (return 0)))
    (call-leaf tree-hold n)
    (c_retain view)
    (let ((token i64 (c_retain (field-get Node native_token n))))
      (call-leaf host_access_name_hosted n 0)
      (let ((factory i64 (c_retain (call-leaf native-factory s (field-get Node native_kind n)))))
        (if (and (= (field-get Node hosted n) view) (= (field-get Node native_token n) token))
          (progn
            (c_store (ptr-field Node hosted n) 0) (field-put! Node mounted n 0) (c_store (ptr-field Node native_token n) 0)
            (if (= (call-leaf hosted-token s view) token) (c_mark view (field-get Host native_calls s) 0 0))
            (call-leaf native-drop n factory view)))
        (c_release factory))
      (c_release token))
    (c_release view)
    (return (call-leaf op-leave n 0))))

;; Hands the config string that the caller has stored in native_config to the hosted view, and drops the view if the app's block throws. The
;; view has its own label meanwhile, since the block may set one. Host.m 1003-1012.
(def- host_native_update ((n (ptr Node mut))) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)) (view i64 (field-get Node hosted n)))
    (if (or (ptr-null? s) (= view 0)) (return 0))
    (call-leaf tree-hold n)
    (c_retain view)
    (let* ((token i64 (c_retain (field-get Node native_token n))) (factory i64 (c_retain (call-leaf native-factory s (field-get Node native_kind n))))
           (update i64 (call-leaf context-object factory 1)) (config i64 (if (= update 0) 0 (call-leaf native-config n)))
           (rc i64 (if (and (!= update 0) (= config 0)) -7 0)))
      (if (and (!= config 0) (= (call-leaf native-owned n token view) 1))
        (let ((restored i64 (call-leaf host_access_name_hosted n 0)))
          (if (= (call-leaf native-owned n token view) 1)
            (let ((ran i64 (if (= restored 0) (bit-and (c_try_update update view config) 255) 0)))
              (if (= (call-leaf native-owned n token view) 1)
                (if (or (= ran 0) (!= (call-leaf host_access_name_hosted n (field-get Node label n)) 0))
                  (if (= (call-leaf native-owned n token view) 1) (call-leaf host_native_unmount n))))))))
      (c_release token) (c_release config) (c_release factory) (c_release view)
      (return (call-leaf op-leave n rc)))))

;; The same mount may continue after the app runs; a remount of the same UIView is not the same mount.
(def- native-owned ((n (ptr Node)) (token i64) (view i64)) -> i64
  (return (if (and (= (field-get Node native_token n) token) (= (field-get Node hosted n) view)) (call-leaf tree-has n) 0)))

;; ---- Methods ----

;; Registers the blocks of a kind, in place of earlier ones. update and destroy may be 0. Without memory nothing changes. Host.m 105-110
;; and 1137-1143.
(def- on-register-view ((self i64) (cmd i64) (kind i64) (create i64) (update i64) (destroy i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (ptr-null? s) (return 0))
    (if (or (= kind 0) (= create 0)) (return 0))
    (let ((controller i64 (call-leaf host-hold s)))
      (if (= (call-leaf send kind (field-get Host length s)) 0) (return (call-leaf let-go controller)))
      (let ((f i64 (call-leaf blank-context)) (a i64 (c_block_retain create)) (b i64 (c_block_retain update)) (c i64 (c_block_retain destroy)))
        (call-leaf context-keep f 0 a) (call-leaf context-keep f 1 b) (call-leaf context-keep f 2 c)
        (if (and (!= f 0) (!= a 0) (or (= update 0) (!= b 0)) (or (= destroy 0) (!= c 0)))
          (call-leaf send-2 (field-get Host factories s) (field-get Host set_object_for_key s) f kind))
        (c_block_release a) (c_block_release b) (c_block_release c) (c_release f)
        (return (call-leaf let-go controller))))))

(const-cstr native-methods "registerNativeViewKind:create:update:destroy: v@:@@?@?@? ")
;; The method, the function of the emit blocks, and work for main-or-later: an event, and the label of host_access_release_name.
(struct-layout NativeCalls
  (register_view (c-fn ((self i64) (cmd i64) (kind i64) (create i64) (update i64) (destroy i64)) -> i64))
  (emit (c-fn ((block i64) (code i64) (a i64) (b i64) (payload i64)) -> i64))
  (deliver (c-fn ((m i64)) -> i64)) (hand_back (c-fn ((c i64)) -> i64)))
(def- to-native-calls ((p c-ptr)) -> (ptr NativeCalls mut) (return (ptr-cast p (ptr NativeCalls mut))))
;; Adds the methods to the controller's class. 0, or -1.
(def- host_native_methods ((m (ptr Host mut))) -> i64
  (let ((p i64 (c_calloc 1 (sizeof NativeCalls))))
    (if (= p 0) (return -1))
    (field-put! Host native_calls m p)
    (let ((t0 (ptr NativeCalls mut) (call-leaf to-native-calls p)))
      (field-put! NativeCalls register_view t0 (leaf-addr on-register-view)) (field-put! NativeCalls emit t0 (leaf-addr on-native-emit))
      (field-put! NativeCalls deliver t0 (leaf-addr on-native-later)) (field-put! NativeCalls hand_back t0 (leaf-addr on-hand-back)))
    (return (call-leaf add-methods (field-get Host controller_class m) (call-leaf to-words p) native-methods 1))))
