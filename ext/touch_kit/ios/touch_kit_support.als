;;; TouchKit's private state and ABI helpers.
;;;
;;; - Every public method is safe on a controller that is being deallocated and never had state. A weak reference is formed only
;;;   to an object that says it allows one, because objc_initWeak ends the app otherwise.
;;; - The first copy of the Kit in a process serves every copy of the class (touch_kit_attach.als), so a call to super starts from
;;;   the class that carries the Kit's record, not from a class name. On the way from an object's class up to the host's only one class
;;;   has the record. With two, a method of the Kit would reach itself again.

(extern-c tk_method_imp ((c i64) (sel i64)) -> i64 "class_getMethodImplementation")
(extern-c tk_dispose_pair ((c i64)) -> void "objc_disposeClassPair")
(extern-c tk_wipe ((p (ptr u8 mut)) (n i64) (byte0 i32) (count i64)) -> i32 "memset_s")
(extern-c tk_pending_links ((h i64)) -> u32 "am_ios_host_pending_deep_links")

(struct-layout TkState
  (instance i64) (mask i64) (installed i64) (last_epoch i64) (caps_node i64) (caps_handler i64)
  (notify i64) (provider i64) (flush i64) (allowed i64) (fail i64) (custom i64)
  (caps_emit i64) (caps_view i64) (timer_queue i64) (timer_len i64) (timer_cap i64)
  (timer_seq i64) (timer_ticket i64) (head_due f64))

;; The words from sec_class to cf_null_alloc are those of touch_kit_symbols.als, in its order. They are values, not addresses.
(struct-layout TkRuntime (host Host) (descriptor_words (array i64 4)) (empty i64) (storage_class i64)
  (origin_class i64) (box_class i64) (methods i64) (source_timer i64) (geom i64)
  (sec_class i64) (sec_generic i64) (sec_service i64) (sec_account i64)
  (sec_data i64) (sec_accessible i64) (sec_device i64) (cf_null_alloc i64) (super_imp i64))
;; Work callbacks are resolved from this process table instead of forming a static call cycle.
(struct-layout TkWork
  (timer_fire (c-fn ((c i64)) -> i64)) (drop (c-fn ((c i64)) -> i64))
  (reply (c-fn ((c i64)) -> i64)) (service (c-fn ((c i64)) -> i64))
  (done (c-fn ((b i64) (rc i64) (detail i64)) -> i64))
  (url (c-fn ((b i64) (ok i64)) -> i64))
  (share (c-fn ((b i64) (activity i64) (ok i64) (items i64) (err i64)) -> i64)) (share_late (c-fn ((done i64)) -> i64))
  (fallback (c-fn ((c i64)) -> i64)) (caps_later (c-fn ((c i64)) -> i64))
  (control_create (c-fn ((b i64) (kind i64) (cfg i64) (parent i64) (emit i64)) -> i64))
  (control_update (c-fn ((b i64) (o i64) (cfg i64)) -> i64))
  (control_destroy (c-fn ((b i64) (o i64)) -> i64))
  (caps_create (c-fn ((b i64) (kind i64) (cfg i64) (parent i64) (emit i64)) -> i64))
  (caps_update (c-fn ((b i64) (o i64) (cfg i64)) -> i64))
  (caps_destroy (c-fn ((b i64) (o i64)) -> i64)))
(const-cstr tk-process-key "alienTouchKitProcessAssociation")
(const-cstr tk-state-key "alienTouchKitStateAssociation")
(const-cstr tk-origin-key "alienTouchKitOriginAssociation")
(const-cstr tk-stamp-key "alienTouchKitStampAssociation")
;; The mark of host_dev.als on a controller whose code is being replaced.
(const-cstr tk-hold-key "alienTouchHold")
;; On a class of the app that is above one with the Kit.
(const-cstr tk-below-key "alienTouchKitBelowAssociation")

(const-cstr tk-controller-name "AMTouchKitViewController")
(const-cstr tk-context-name "AMTouchKitSContext")
(const-cstr tk-storage-name "AMTouchKitSStorage")
(const-cstr tk-origin-name "AMTouchKitOriginTag")
(const-cstr tk-box-name "AMTouchKitCtrlBox")
(const-cstr tk-NSObject "NSObject")
(const-cstr tk-UIView "UIView")
(const-cstr tk-NSNumber "NSNumber")
(const-cstr tk-NSString "NSString")
(const-cstr tk-NSArray "NSArray")
(const-cstr tk-NSMutableArray "NSMutableArray")
(const-cstr tk-NSDictionary "NSDictionary")
(const-cstr tk-NSMutableDictionary "NSMutableDictionary")
(const-cstr tk-NSThread "NSThread")
(const-cstr tk-NSJSONSerialization "NSJSONSerialization")
(const-cstr tk-alloc "alloc")
(const-cstr tk-init "init")
(const-cstr tk-copy "copy")
(const-cstr tk-weak-ok "allowsWeakReference")
(const-cstr tk-responds "respondsToSelector:")
(const-cstr tk-is-kind "isKindOfClass:")
(const-cstr tk-is-main "isMainThread")
(const-cstr tk-data-encoding "dataUsingEncoding:")
(const-cstr tk-string-init "initWithBytes:length:encoding:")
(const-cstr tk-length "length")
(const-cstr tk-bytes-sel "bytes")
(const-cstr tk-count "count")
(const-cstr tk-array "array")
(const-cstr tk-array-item "objectAtIndex:")
(const-cstr tk-add-object "addObject:")
(const-cstr tk-dictionary "dictionary")
(const-cstr tk-dict-get "objectForKey:")
(const-cstr tk-dict-put "setObject:forKey:")
(const-cstr tk-json-sel "JSONObjectWithData:options:error:")
(const-cstr tk-u32-sel "unsignedIntValue")
(const-cstr tk-i64-sel "longLongValue")
(const-cstr tk-alien-host "alienHost")
(const-cstr tk-active-instance "activeInstanceId")
(const-cstr tk-dispatch "dispatchCommittedEffects")
(const-cstr tk-empty-lit "")

;; View the Kit's shared process record without depending on the UIKit host's storage.
(def- tk-runtime ((p c-ptr)) -> (ptr TkRuntime mut) (return (ptr-cast p (ptr TkRuntime mut))))
;; The winning runtime class owns one process record, including across a second bundle's constructor.
(def- tk-process-object ((cls i64)) -> i64
  (return (if (= cls 0) 0 (c_marked cls (c_sel tk-process-key)))))
(def- tk-process-data () -> i64
  (let ((box i64 (call-leaf tk-process-object (c_class tk-controller-name))))
    (return (if (= box 0) 0 (c_indexed box)))))
(def- tk-runtime-table () -> (ptr TkRuntime) (return (call-leaf tk-runtime (call-leaf tk-process-data))))
(def- tk-host-table () -> (ptr Host mut) (return (call-leaf to-host (call-leaf tk-process-data))))
(def- tk-work-data ((p c-ptr)) -> (ptr TkWork mut) (return (ptr-cast p (ptr TkWork mut))))
(def- tk-work () -> (ptr TkWork) (return (call-leaf tk-work-data (field-get TkRuntime methods (call-leaf tk-runtime-table)))))
(def- tk-work-word ((offset i64)) -> i64
  (return (call-leaf call-word (field-get TkRuntime methods (call-leaf tk-runtime-table)) offset)))
(def- tk-state-data ((p c-ptr)) -> (ptr TkState mut) (return (ptr-cast p (ptr TkState mut))))
(def- tk-span-string ((p i64) (n i64)) -> i64
  (return (call-leaf send-3 (call-leaf send (c_class tk-NSString) (c_sel tk-alloc)) (c_sel tk-string-init) p n 4)))
(def- tk-empty () -> i64 (return (field-get TkRuntime empty (call-leaf tk-runtime-table))))

;; The class of the Kit that o is an instance of: the nearest one with the process record.
(def- tk-owner-class ((o i64)) -> i64
  (let ((c i64 (c_class_of o)))
    (while (and (!= c 0) (= (c_marked c (c_sel tk-process-key)) 0)) (set! c (c_superclass c)))
    (return c)))
;; Calls the superclass method of a Kit method on the main thread. The record's word gives the address its type. A method that
;; the superclass lacks raises, as super does.
(struct-layout TkSuper (fn (c-fn ((o i64) (sel i64) (a i64) (b i64) (c i64) (d i64)) -> i64)))
(def- tk-super-entry ((p c-ptr)) -> (ptr TkSuper) (return (ptr-cast p (ptr TkSuper))))
;; sel names the method. Never pass _cmd: after a swizzle that is the selector of another one.
(def- tk-super ((o i64) (sel i64) (a i64) (b i64) (c i64) (d i64)) -> i64
  (let* ((p i64 (call-leaf tk-process-data)) (rt (ptr TkRuntime mut) (call-leaf tk-runtime p)))
    (field-put! TkRuntime super_imp rt (tk_method_imp (c_superclass (call-leaf tk-owner-class o)) sel))
    (return (call-fn-ptr (field-get TkSuper fn (call-leaf tk-super-entry (+ p (offsetof TkRuntime super_imp)))) o sel a b c d))))
(def- tk-kind ((o i64) (cls i64)) -> i64
  (return (call-leaf tk-bool (call-leaf send-1 o (c_sel tk-is-kind) cls))))
(def- tk-responds-p ((o i64) (sel i64)) -> i64
  (return (call-leaf tk-bool (call-leaf send-1 o (c_sel tk-responds) sel))))
(def- tk-new ((cls i64)) -> i64 (return (call-leaf send (call-leaf send cls (c_sel tk-alloc)) (c_sel tk-init))))
(def- tk-host ((o i64)) -> i64 (return (call-leaf send o (c_sel tk-alien-host))))
(def- tk-instance ((o i64)) -> i64 (return (call-leaf send o (c_sel tk-active-instance))))
(def- tk-epoch ((h i64)) -> i64
  (if (= h 0) (return 0))
  (let ((a i64 (e_app h))) (return (if (= a 0) 0 (call-leaf tk-u32 (e_code_epoch a))))))

;; State lives in an associated object. Its indexed data is already zeroed by the runtime.
(def- tk-storage ((self i64)) -> i64
  (return (if (= self 0) 0 (c_marked self (c_sel tk-state-key)))))
(def- tk-state ((self i64)) -> (ptr TkState mut)
  (let ((s i64 (call-leaf tk-storage self)))
    (if (= s 0) (return (null-ptr (ptr TkState mut))))
    (return (call-leaf tk-state-data (c_indexed s)))))
(def- tk-state-ensure ((self i64)) -> (ptr TkState mut)
  (let ((old (ptr TkState mut) (call-leaf tk-state self)))
    (if (or (not (ptr-null? old)) (= self 0)) (return old))
    (let ((s i64 (c_instance (field-get TkRuntime storage_class (call-leaf tk-runtime-table)) (sizeof TkState))))
      (if (= s 0) (return old))
      (let ((d (ptr TkState mut) (call-leaf tk-state-data (c_indexed s))))
        (if (ptr-null? d) (progn (c_release s) (return old)))
        (field-put! TkState instance d 1)
        (c_init_weak (ptr-field TkState caps_view d) 0)
        (c_mark self (c_sel tk-state-key) s 1)
        (c_release s)
        (return d)))))
;; Without memory the property is empty, so a permission never outlives the call that takes it away.
(def- tk-copy-property ((slot (ptr i64 mut)) (o i64)) -> i64
  (let ((copy i64 (call-leaf send o (c_sel tk-copy))))
    (c_store slot copy)
    (c_release copy)
    (return 0)))

;; Block ownership is not Objective-C ownership for an input stack block. Copy
;; before publishing, or before any callback which can drop the last owner.
(def- tk-copy-block ((b i64)) -> i64 (return (if (= b 0) 0 (c_block_retain b))))
(def- tk-drop-block ((b i64)) -> i64 (if (!= b 0) (c_block_release b)) (return 0))
(def- tk-store-block ((slot (ptr i64 mut)) (b i64)) -> i64
  (let ((copy i64 (call-leaf tk-copy-block b)) (old i64 (ptr-load-i64 slot 0)))
    (ptr-put-i64! slot 0 copy)
    (return (call-leaf tk-drop-block old))))

;; The host's context layout is shared, but the class and all global names are Kit-local.
(def- tk-context-new ((o i64)) -> i64
  (let* ((c i64 (c_instance (field-get Host context_class (call-leaf tk-host-table)) (sizeof Context)))
         (d (ptr Context mut) (call-leaf context-data c)))
    (if (ptr-null? d) (progn (c_release c) (return 0)))
    (c_init_weak (ptr-field Context weak_controller d) (if (= (call-leaf tk-bool (call-leaf send o (c_sel tk-weak-ok))) 1) o 0))
    (return c)))
(def- tk-block ((imp i64) (context i64)) -> i64
  (return (call-leaf block-new (call-leaf tk-host-table) imp context)))

;; A block's first word is its class, and its third word is the actual C entry point.
(struct-layout TkInvoke0 (skip i64) (flags i64) (fn (c-fn ((b i64)) -> i64)))
(struct-layout TkInvoke3 (skip i64) (flags i64) (fn (c-fn ((b i64) (a i64) (d i64) (e i64)) -> i64)))
(struct-layout TkInvoke4 (skip i64) (flags i64) (fn (c-fn ((b i64) (a i64) (d i64) (e i64) (f i64)) -> i64)))
(def- tk-invoke0 ((b c-ptr)) -> i64
  (if (= b 0) (return 0))
  (return (call-fn-ptr (field-get TkInvoke0 fn (ptr-cast b (ptr TkInvoke0))) b)))
(def- tk-invoke3 ((b c-ptr) (a i64) (d i64) (e i64)) -> i64
  (if (= b 0) (return 0))
  (return (call-fn-ptr (field-get TkInvoke3 fn (ptr-cast b (ptr TkInvoke3))) b a d e)))
(def- tk-invoke4 ((b c-ptr) (a i64) (d i64) (e i64) (f i64)) -> i64
  (if (= b 0) (return 0))
  (return (call-fn-ptr (field-get TkInvoke4 fn (ptr-cast b (ptr TkInvoke4))) b a d e f)))

;; Common collection and config input. All inputs to Foundation are non-null or explicitly optional.
(def- tk-dict-get-owned-key ((d i64) (k i64)) -> i64
  (let ((o i64 (if (= k 0) 0 (call-leaf send-1 d (c_sel tk-dict-get) k))))
    (c_release k)
    (return o)))
(def- tk-json-dict ((s i64)) -> i64
  (let ((data i64 (call-leaf send-1 s (c_sel tk-data-encoding) 4)))
    (if (= data 0) (return 0))
    (let ((d i64 (call-leaf send-3 (c_class tk-NSJSONSerialization) (c_sel tk-json-sel) data 0 0)))
      (return (if (= (call-leaf tk-kind d (c_class tk-NSDictionary)) 1) d 0)))))

;; Temporary method table words come from typed leaf addresses; the runtime copies metadata.
(def- tk-install-methods ((c i64) (p i64) (names (slice u8)) (n i64)) -> i64
  (return (call-leaf add-methods c (call-leaf to-words p) names n)))
