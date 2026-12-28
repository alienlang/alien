;;; am_touch_kit_attach, the only exported leaf. AMTouchKitAdapter.h calls it from +load of its empty class, or from +initialize if
;;; someone uses the class earlier, and it gives the class its methods. A second call does nothing.
;;;
;;; - It needs nothing from the UIKit host. A super call finds the host's method when it is made. A method that a category of the app
;;;   gave the class stays, as add-methods of the host has it.
;;; - Each image that includes the header has a class AMTouchKitViewController of its own: an app and its hosted unit tests, for
;;;   example. The runtime warns, objc_getClass finds the class that was loaded first, and the code of an image uses its own.
;;;   So every copy must have the methods. The first +load to run makes one process record and serves the class that the
;;;   name finds. Every other class gets the same methods and the same record, never its own image's code.
;;; - Encodings leave out the optional frame offsets but keep every argument type.

(struct-layout TkImp2 (fn (c-fn ((a i64) (b i64)) -> i64)))
(def- tk-imp2 ((p c-ptr)) -> (ptr TkImp2 mut) (return (ptr-cast p (ptr TkImp2 mut))))
(struct-layout TkImp3 (fn (c-fn ((a i64) (b i64) (c i64)) -> i64)))
(def- tk-imp3 ((p c-ptr)) -> (ptr TkImp3 mut) (return (ptr-cast p (ptr TkImp3 mut))))
(struct-layout TkImp4 (fn (c-fn ((a i64) (b i64) (c i64) (d i64)) -> i64)))
(def- tk-imp4 ((p c-ptr)) -> (ptr TkImp4 mut) (return (ptr-cast p (ptr TkImp4 mut))))
(struct-layout TkImp5 (fn (c-fn ((a i64) (b i64) (c i64) (d i64) (e i64)) -> i64)))
(def- tk-imp5 ((p c-ptr)) -> (ptr TkImp5 mut) (return (ptr-cast p (ptr TkImp5 mut))))
(struct-layout TkImp6 (fn (c-fn ((a i64) (b i64) (c i64) (d i64) (e i64) (f i64)) -> i64)))
(def- tk-imp6 ((p c-ptr)) -> (ptr TkImp6 mut) (return (ptr-cast p (ptr TkImp6 mut))))

;; Install the context method group or return an error without leaking the temporary table.
(const-cstr tk-methods-context "dealloc v@: ")
(def- tk-attach-context-methods ((c i64)) -> i64
  (let ((p i64 (c_calloc 1 8)))
    (if (= p 0) (return -7))
    (field-put! TkImp2 fn (call-leaf tk-imp2 p) (leaf-addr on-context-dealloc))
    (return (call-leaf tk-install-methods c p tk-methods-context 1))))

;; Install the storage method group or return an error without leaking the temporary table.
(const-cstr tk-methods-storage "dealloc v@: ")
(def- tk-attach-storage-methods ((c i64)) -> i64
  (let ((p i64 (c_calloc 1 8)))
    (if (= p 0) (return -7))
    (field-put! TkImp2 fn (call-leaf tk-imp2 p) (leaf-addr tk-storage-dealloc))
    (return (call-leaf tk-install-methods c p tk-methods-storage 1))))

;; The properties of the class that is made at run time, for code that looks for them there. The shell's own class has them from the compiler.
;; A name, its type and its flags for each, with a space after each word: R read-only, W weak, N not atomic. -7 without memory.
(extern-c tk_add_property ((c i64) (name i64) (attributes i64) (n u32)) -> i32 "class_addProperty")
(const-cstr tk-properties-origin "screenId I RN resultingDepth I RN viewEpoch I RN owningView @\"UIView\" RWN instanceId Q N ")
;; Memory of one call: up to 4 attributes of a name and a value, the flags as strings, then a copy of the text with a zero for each space.
(struct-layout TkProperties (pairs (array i64 8)) (flags (array u8 8)) (kind (array u8 2)) (none (array u8 6)) (text (array u8 256)))
(def- tk-origin-properties ((c i64)) -> i64
  (let ((m i64 (c_calloc 1 (sizeof TkProperties))))
    (if (= m 0) (return -7))
    (let ((pairs (ptr i64 mut) (call-leaf to-words m)) (bytes0 (ptr u8 mut) (call-leaf tk-write-bytes m)) (text i64 (offsetof TkProperties text)) (i i64 0) (word i64 0) (start i64 0)
          (name i64 0) (n i64 0))
      (ptr-put-u8! bytes0 (offsetof TkProperties kind) 84)
      (while (< i (len tk-properties-origin))
        (let ((ch i64 (at tk-properties-origin i)))
          (cond
            ((!= ch 32)
              (if (= word 2)
                (progn
                  (set! n (+ n 1))
                  (ptr-put-u8! bytes0 (+ (offsetof TkProperties flags) (* 2 (- n 1))) ch)
                  (ptr-put-i64! pairs (* 2 n) (+ m (+ (offsetof TkProperties flags) (* 2 (- n 1)))))
                  (ptr-put-i64! pairs (+ (* 2 n) 1) (+ m (offsetof TkProperties none))))
                (ptr-put-u8! bytes0 (+ text i) ch)))
            ((= word 0) (set! name (+ m (+ text start))) (set! word 1))
            ((= word 1)
              (ptr-put-i64! pairs 0 (+ m (offsetof TkProperties kind))) (ptr-put-i64! pairs 1 (+ m (+ text start)))
              (set! word 2) (set! n 0))
            (t (tk_add_property c name m (+ n 1)) (set! word 0)))
          (set! i (+ i 1))
          (if (= ch 32) (set! start i)))))
    (c_free m)
    (return 0)))

;; Install the origin method group or return an error without leaking the temporary table.
(const-cstr tk-methods-origin "initWithScreenId:resultingDepth:viewEpoch:owningView: @@:III@ screenId I@: resultingDepth I@: viewEpoch I@: instanceId Q@: setInstanceId: v@:Q owningView @@: ")
(def- tk-attach-origin-methods ((c i64)) -> i64
  (let ((p i64 (c_calloc 7 8)))
    (if (= p 0) (return -7))
    (field-put! TkImp6 fn (call-leaf tk-imp6 p) (leaf-addr tk-tag-init-method))
    (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 8)) (leaf-addr tk-tag-screen-method))
    (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 16)) (leaf-addr tk-tag-depth-method))
    (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 24)) (leaf-addr tk-tag-epoch-method))
    (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 32)) (leaf-addr tk-tag-instance))
    (field-put! TkImp3 fn (call-leaf tk-imp3 (+ p 40)) (leaf-addr tk-tag-instance-set))
    (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 48)) (leaf-addr tk-tag-view))
    (let ((rc i64 (call-leaf tk-install-methods c p tk-methods-origin 7))) (return (if (= rc 0) (call-leaf tk-origin-properties c) rc)))))

;; Install the box method group or return an error without leaking the temporary table.
(const-cstr tk-methods-box "tkSliderChanged: v@:@ layoutSubviews v@: numberOfComponentsInPickerView: q@:@ pickerView:numberOfRowsInComponent: q@:@q pickerView:titleForRow:forComponent: @@:@qq pickerView:didSelectRow:inComponent: v@:@qq ")
(def- tk-attach-box-methods ((c i64)) -> i64
  (let ((p i64 (c_calloc 6 8)))
    (if (= p 0) (return -7))
    (field-put! TkImp3 fn (call-leaf tk-imp3 p) (leaf-addr tk-slider-changed))
    (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 8)) (leaf-addr tk-control-layout))
    (field-put! TkImp3 fn (call-leaf tk-imp3 (+ p 16)) (leaf-addr tk-picker-components))
    (field-put! TkImp4 fn (call-leaf tk-imp4 (+ p 24)) (leaf-addr tk-picker-rows))
    (field-put! TkImp5 fn (call-leaf tk-imp5 (+ p 32)) (leaf-addr tk-picker-title))
    (field-put! TkImp5 fn (call-leaf tk-imp5 (+ p 40)) (leaf-addr tk-picker-selected))
    (return (call-leaf tk-install-methods c p tk-methods-box 6))))

;; Install the properties method group or return an error without leaking the temporary table.
(const-cstr tk-methods-properties "activeInstanceId Q@: tkNativeViewsMask I@: setAllowedNativeServices: v@:@ setForceFailViewKinds: v@:@ tkNotifyHandler @?@: setTkNotifyHandler: v@:@? tkFlushPendingQueue @?@: setTkFlushPendingQueue: v@:@? tkCommittedTopScreenProvider @?@: setTkCommittedTopScreenProvider: v@:@? ")
(def- tk-attach-properties-methods ((c i64)) -> i64
  (let ((p i64 (c_calloc 10 8)))
    (if (= p 0) (return -7))
    (field-put! TkImp2 fn (call-leaf tk-imp2 p) (leaf-addr tk-default-instance))
    (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 8)) (leaf-addr tk-mask))
    (field-put! TkImp3 fn (call-leaf tk-imp3 (+ p 16)) (leaf-addr tk-set-allowed))
    (field-put! TkImp3 fn (call-leaf tk-imp3 (+ p 24)) (leaf-addr tk-set-fail))
    (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 32)) (leaf-addr tk-get-notify))
    (field-put! TkImp3 fn (call-leaf tk-imp3 (+ p 40)) (leaf-addr tk-set-notify))
    (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 48)) (leaf-addr tk-get-flush))
    (field-put! TkImp3 fn (call-leaf tk-imp3 (+ p 56)) (leaf-addr tk-set-flush))
    (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 64)) (leaf-addr tk-get-provider))
    (field-put! TkImp3 fn (call-leaf tk-imp3 (+ p 72)) (leaf-addr tk-set-provider))
    (return (call-leaf tk-install-methods c p tk-methods-properties 10))))

;; Install the controller method group or return an error without leaking the temporary table.
(const-cstr tk-methods-controller "installTouchKitDefaults v@: invalidateRuntimeInstance v@: dispatchCommittedEffects v@: registerNativeEffectService:handler: v@:@@? registerCapsProbeNodeId:handlerId: v@:II stepCapsProbeForCommittedEpoch:handlerId: v@:II notifyCodeEpochCommitted v@: ")
(def- tk-attach-controller-methods ((c i64)) -> i64
  (let ((p i64 (c_calloc 7 8)))
    (if (= p 0) (return -7))
    (field-put! TkImp2 fn (call-leaf tk-imp2 p) (leaf-addr tk-defaults))
    (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 8)) (leaf-addr tk-invalidate))
    (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 16)) (leaf-addr tk-dispatch-method))
    (field-put! TkImp4 fn (call-leaf tk-imp4 (+ p 24)) (leaf-addr tk-register-service))
    (field-put! TkImp4 fn (call-leaf tk-imp4 (+ p 32)) (leaf-addr tk-caps-register))
    (field-put! TkImp4 fn (call-leaf tk-imp4 (+ p 40)) (leaf-addr tk-caps-probe))
    (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 48)) (leaf-addr tk-code-committed))
    (return (call-leaf tk-install-methods c p tk-methods-controller 7))))

;; Install the presentation method group or return an error without leaking the temporary table.
(const-cstr tk-methods-presentation "stampOriginTagOnView:screenId:resultingDepth:viewEpoch: @@:@III tkSyncPlainOverlayTags @@: attachSheetDelegate: v@:@ viewDidLayoutSubviews v@: tkPresent:done: v@:@B tkFlushPendingInput v@: tkPopOrigin:from: B@:@@ tkFindOriginTagForView: @@:@ requestSerializedOriginPop:resultingDepth: B@:II requestSerializedOriginPop:resultingDepth:originViewEpoch: B@:III dismissSheet:instance:epoch:depth: v@:@QII dismissPresentation: v@:@ presentationControllerDidAttemptToDismiss: v@:@ ")
(def- tk-attach-presentation-methods ((c i64)) -> i64
  (let ((p i64 (c_calloc 13 8)))
    (if (= p 0) (return -7))
    (field-put! TkImp6 fn (call-leaf tk-imp6 p) (leaf-addr tk-stamp))
    (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 8)) (leaf-addr tk-sync))
    (field-put! TkImp3 fn (call-leaf tk-imp3 (+ p 16)) (leaf-addr tk-attach-sheet))
    (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 24)) (leaf-addr tk-did-layout))
    (field-put! TkImp4 fn (call-leaf tk-imp4 (+ p 32)) (leaf-addr tk-present))
    (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 40)) (leaf-addr tk-flush-input))
    (field-put! TkImp4 fn (call-leaf tk-imp4 (+ p 48)) (leaf-addr tk-pop-origin))
    (field-put! TkImp3 fn (call-leaf tk-imp3 (+ p 56)) (leaf-addr tk-find-origin))
    (field-put! TkImp4 fn (call-leaf tk-imp4 (+ p 64)) (leaf-addr tk-request2))
    (field-put! TkImp5 fn (call-leaf tk-imp5 (+ p 72)) (leaf-addr tk-request3))
    (field-put! TkImp6 fn (call-leaf tk-imp6 (+ p 80)) (leaf-addr tk-dismiss-sheet))
    (field-put! TkImp3 fn (call-leaf tk-imp3 (+ p 88)) (leaf-addr tk-dismiss-view))
    (field-put! TkImp3 fn (call-leaf tk-imp3 (+ p 96)) (leaf-addr tk-attempt-dismiss))
    (return (call-leaf tk-install-methods c p tk-methods-presentation 13))))

;; Populate once for both dispatch_f functions and generated blocks.
(def- tk-fill-work ((p (ptr TkWork mut))) -> i64
  (field-put! TkWork timer_fire p (leaf-addr tk-timer-fire))
  (field-put! TkWork drop p (leaf-addr tk-drop-context))
  (field-put! TkWork reply p (leaf-addr tk-reply-main))
  (field-put! TkWork service p (leaf-addr tk-service-job))
  (field-put! TkWork done p (leaf-addr tk-done))
  (field-put! TkWork url p (leaf-addr tk-url-finished))
  (field-put! TkWork share p (leaf-addr on-effect-shared))
  (field-put! TkWork share_late p (leaf-addr on-share-late))
  (field-put! TkWork fallback p (leaf-addr tk-fallback-fire))
  (field-put! TkWork caps_later p (leaf-addr tk-caps-fire))
  (field-put! TkWork control_create p (leaf-addr tk-control-create))
  (field-put! TkWork control_update p (leaf-addr tk-control-update))
  (field-put! TkWork control_destroy p (leaf-addr tk-control-destroy))
  (field-put! TkWork caps_create p (leaf-addr tk-caps-create))
  (field-put! TkWork caps_update p (leaf-addr tk-caps-update))
  (field-put! TkWork caps_destroy p (leaf-addr tk-caps-destroy))
  (return 0))

(const-cstr tk-data-source-proto "UIPickerViewDataSource")
(const-cstr tk-picker-delegate-proto "UIPickerViewDelegate")

;; Finish helper classes before exposing the winning installation marker.
(def- tk-methods ((c i64) (rt (ptr TkRuntime)) (h (ptr Host))) -> i64
  (if (or (!= (call-leaf tk-attach-context-methods (field-get Host context_class h)) 0)
          (!= (call-leaf tk-attach-storage-methods (field-get TkRuntime storage_class rt)) 0)
          (!= (call-leaf tk-attach-origin-methods (field-get TkRuntime origin_class rt)) 0)
          (!= (call-leaf tk-attach-box-methods (field-get TkRuntime box_class rt)) 0)
          (!= (call-leaf tk-attach-properties-methods c) 0)
          (!= (call-leaf tk-attach-controller-methods c) 0)
          (!= (call-leaf tk-attach-presentation-methods c) 0)) (return -3))
  (return 0))
(def- tk-dispose-class ((c i64)) -> i64 (if (!= c 0) (tk_dispose_pair c)) (return 0))
(def- tk-adopt ((cls i64) (proto i64)) -> i64 (if (!= proto 0) (c_adopt cls proto)) (return 0))
(def- tk-attach-classes ((c i64) (p i64)) -> i64
  ;; Host is a prefix of TkRuntime, so derive both views here instead of passing aliasing pointers.
  (let* ((rt (ptr TkRuntime mut) (call-leaf tk-runtime p)) (h (ptr Host mut) (call-leaf to-host p))
         (o i64 (c_class tk-NSObject)) (v i64 (c_class tk-UIView))
         (ctx i64 (if (= o 0) 0 (c_alloc_pair o tk-context-name 0)))
         (storage i64 (if (= o 0) 0 (c_alloc_pair o tk-storage-name 0)))
         (origin i64 (if (= o 0) 0 (c_alloc_pair o tk-origin-name 0)))
         (box i64 (if (= v 0) 0 (c_alloc_pair v tk-box-name 0))) (rc i64 -7))
    (if (and (!= ctx 0) (!= storage 0) (!= origin 0) (!= box 0))
      (progn
        (field-put! Host context_class h ctx)
        (field-put! TkRuntime storage_class rt storage) (field-put! TkRuntime origin_class rt origin)
        (field-put! TkRuntime box_class rt box)
        (set! rc (call-leaf tk-methods c rt h))))
    (if (!= rc 0)
      (progn (call-leaf tk-dispose-class box) (call-leaf tk-dispose-class origin)
             (call-leaf tk-dispose-class storage) (call-leaf tk-dispose-class ctx) (return rc)))
    (call-leaf tk-adopt box (c_protocol tk-data-source-proto)) (call-leaf tk-adopt box (c_protocol tk-picker-delegate-proto))
    (c_register_pair ctx) (c_register_pair storage) (c_register_pair origin) (c_register_pair box)
    (return 0)))

;; Pack the ABI constants from the shell; no data-symbol companion object is needed.
(def- tk-fill-runtime ((p i64) (args i64) (work i64)) -> i64
  (let* ((a (ptr i64) (call-leaf to-words args)) (rt (ptr TkRuntime mut) (call-leaf tk-runtime p))
         (h (ptr Host mut) (call-leaf to-host p)) (d i64 (+ p (offsetof TkRuntime descriptor_words))))
    (if (or (= (ptr-load-i64 a 0) 0) (= (ptr-load-i64 a 1) 0) (= (ptr-load-i64 a 2) 0)
            (= (ptr-load-i64 a 3) 0) (= (ptr-load-i64 a 4) 0) (= (ptr-load-i64 a 5) 0) (= (ptr-load-i64 a 6) 0)
            (= (ptr-load-i64 a 7) 0) (= (ptr-load-i64 a 8) 0) (= (ptr-load-i64 a 9) 0)
            (= (ptr-load-i64 a 10) 0) (= (ptr-load-i64 a 12) 0)) (return -1))
    (field-put! Host send h (ptr-load-i64 a 0)) (field-put! Host send_f h (ptr-load-i64 a 0))
    (field-put! Host main_queue h (ptr-load-i64 a 1)) (field-put! Host stack_block h (ptr-load-i64 a 2))
    (field-put! Host descriptor h d) (call-leaf block-descriptor-fill d)
    (field-put! Host class_nsthread h (c_class tk-NSThread)) (field-put! Host is_main_thread h (c_sel tk-is-main))
    (field-put! TkRuntime geom rt (+ p (offsetof Host six)))
    (field-put! TkRuntime methods rt work) (call-leaf tk-fill-work (call-leaf tk-work-data work))
    (field-put! TkRuntime source_timer rt (ptr-load-i64 a 3))
    (field-put! TkRuntime sec_class rt (ptr-load-i64 a 4)) (field-put! TkRuntime sec_generic rt (ptr-load-i64 a 5))
    (field-put! TkRuntime sec_service rt (ptr-load-i64 a 6)) (field-put! TkRuntime sec_account rt (ptr-load-i64 a 7))
    (field-put! TkRuntime sec_data rt (ptr-load-i64 a 8)) (field-put! TkRuntime sec_accessible rt (ptr-load-i64 a 9))
    (field-put! TkRuntime sec_device rt (ptr-load-i64 a 10)) (field-put! TkRuntime sec_random rt (ptr-load-i64 a 11))
    (field-put! TkRuntime cf_null_alloc rt (ptr-load-i64 a 12))
    (return 0)))

;; Makes the process record and attaches class c. The record is published last, so a failure leaves none.
(def- tk-attach-first ((c i64) (args i64)) -> i64
  (let ((obj i64 (c_instance (c_class tk-NSObject) (sizeof TkRuntime))) (work i64 (c_calloc 1 (sizeof TkWork))) (rc i64 -7) (empty i64 0))
    (if (and (!= obj 0) (!= work 0))
      (let ((p i64 (c_indexed obj)))
        (set! rc (call-leaf tk-fill-runtime p args work))
        (if (= rc 0)
          (progn
            (set! empty (c_string 0 tk-empty-lit 134217984))
            (field-put! TkRuntime empty (call-leaf tk-runtime p) empty)
            (set! rc (if (= empty 0) -7 (call-leaf tk-attach-classes c p)))))))
    (if (= rc 0) (c_mark c (c_sel tk-process-key) obj 1) (progn (c_release empty) (c_free work)))
    (c_release obj)
    (return rc)))

;; Copies the methods of class from to class c of another image, and shares the record. c keeps a method that it has itself.
(extern-c tk_method_list ((c i64) (n (ptr u32 mut))) -> i64 "class_copyMethodList")
(extern-c tk_method_name ((m i64)) -> i64 "method_getName")
(extern-c tk_method_code ((m i64)) -> i64 "method_getImplementation")
(extern-c tk_method_types ((m i64)) -> i64 "method_getTypeEncoding")
(def- tk-serve-copy ((c i64) (from i64)) -> i64
  (alloca-fixed count (array u32 1)
    (let* ((list0 i64 (tk_method_list from count)) (n i64 (ptr-load-u32 count 0)) (i i64 0))
      (if (= list0 0) (return -7))
      (while (< i n)
        (let ((m i64 (ptr-load-i64 (call-leaf to-words list0) i)))
          (c_add_method c (tk_method_name m) (tk_method_code m) (call-leaf tk-bytes (tk_method_types m))))
        (set! i (+ i 1)))
      (c_free list0)))
  (c_mark c (c_sel tk-process-key) (call-leaf tk-process-object from) 1)
  (return 0))

;; args are the words of the shell: 12 addresses of the SDK and the image's own class. 0, or an
;; error, for which the shell ends the app: -1 for a bad argument or class, -3 for a refused method, -7 without memory.
;; Two threads can come at once, one from +load and one from +initialize, as host_attach.als has it, and so can two images. The second one
;; waits. All images share the lock of a constant of the SDK. No message goes to the class in between.
(def am_touch_kit_attach ((args i64)) -> i64
  (if (= args 0) (return -1))
  (let ((lock i64 (ptr-load-i64 (call-leaf to-words args) 4)) (rc i64 0))
    (c_sync_enter lock)
    (set! rc (call-leaf tk-attach args))
    (c_sync_exit lock)
    (return rc)))
(def- tk-attach ((args i64)) -> i64
  (let ((own i64 (ptr-load-i64 (call-leaf to-words args) 13)) (first i64 (c_class tk-controller-name)))
    (if (or (= own 0) (= first 0) (= (c_superclass own) 0)) (return -1))
    (if (= (call-leaf tk-process-object first) 0)
      (let ((rc i64 (call-leaf tk-attach-first first args))) (if (!= rc 0) (return rc))))
    (return (if (= (call-leaf tk-process-object own) 0) (call-leaf tk-serve-copy own first) 0))))
