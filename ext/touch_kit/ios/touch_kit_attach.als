;;; am_touch_kit_controller_class, the only exported leaf. It makes the class AMTouchKitViewController below the AMUIKitViewController of
;;; its own image, gives it the Kit's methods, and returns it. The first call does the work.
;;;
;;; - It takes 0, or a class of the app that is a subclass of AMUIKitViewController. That class gets the methods of the Kit that it does not
;;;   define itself, and is returned. An app does this for a class with methods of its own, since no compiled class can have one that is made here above it.
;;; - It needs nothing from the UIKit host but its class. A super call finds the host's method when it is made.
;;; - Of the classes on the way from an object's class up to the host's only one can have the Kit. So a class is refused if one below it has the Kit.
;;; - A class of that name may be there already: an app and its hosted unit tests can both have the Kit, and one of them may still have the older
;;;   Kit, whose class a compiler made. Below the same host that class is used as it is. An image with a host of its own gets a second class
;;;   with that host's address in its name, because its code expects a class below its own host. The first class has the one record of the process,
;;;   and its methods serve every other class.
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

;; Install the context method group through the table memory p, or return an error.
(const-cstr tk-methods-context "dealloc v@: ")
(def- tk-attach-context-methods ((c i64) (p i64)) -> i64
  (field-put! TkImp2 fn (call-leaf tk-imp2 p) (leaf-addr on-context-dealloc))
  (return (call-leaf tk-install-methods c p tk-methods-context 1)))

;; Install the storage method group through the table memory p, or return an error.
(const-cstr tk-methods-storage "dealloc v@: ")
(def- tk-attach-storage-methods ((c i64) (p i64)) -> i64
  (field-put! TkImp2 fn (call-leaf tk-imp2 p) (leaf-addr tk-storage-dealloc))
  (return (call-leaf tk-install-methods c p tk-methods-storage 1)))

;; The properties of the classes that are made at run time, for code that looks for them there. A class that has one keeps it.
;; A name, its type and its flags for each, with a space after each word: R read-only, C copy, W weak, D made at run time, N not atomic.
(extern-c tk_add_property ((c i64) (name i64) (attributes i64) (n u32)) -> i32 "class_addProperty")
(const-cstr tk-properties-controller "tkNativeViewsMask I RDN tkNotifyHandler @? CDN tkCommittedTopScreenProvider @? CDN tkFlushPendingQueue @? CDN ")
(const-cstr tk-properties-origin "screenId I RN resultingDepth I RN viewEpoch I RN owningView @\"UIView\" RWN instanceId Q N ")
;; The memory of one attach, allocated before the first method is published: nothing can fail behind that, since a class can't lose a method again.
;; It has the addresses of one method group, and for one list of properties up to 4 attributes of a name and a value, the flags as strings,
;; and a copy of the text with a zero for each space.
(struct-layout TkScratch (imps (array i64 12)) (pairs (array i64 8)) (flags (array u8 8)) (kind (array u8 2)) (none (array u8 6)) (text (array u8 256)))
(def- tk-scratch () -> i64 (return (c_calloc 1 (sizeof TkScratch))))
;; Adds the properties of a list to class c, with the memory m. 0.
(def- tk-add-properties ((c i64) (m i64) (list0 (slice u8))) -> i64
  (let ((pairs (ptr i64 mut) (call-leaf to-words (+ m (offsetof TkScratch pairs)))) (bytes0 (ptr u8 mut) (call-leaf tk-write-bytes m)) (text i64 (offsetof TkScratch text))
        (i i64 0) (word i64 0) (start i64 0) (name i64 0) (n i64 0) (ch i64 0))
    (while (< i (len list0)) (ptr-put-u8! bytes0 (+ text i) (at list0 i)) (set! i (+ i 1)))
    (ptr-put-u8! bytes0 (+ text i) 0)
    (set! i 0)
    (ptr-put-u8! bytes0 (offsetof TkScratch kind) 84)
    (set! ch (ptr-load-u8 bytes0 text))
    (while (!= ch 0)
      (cond
        ((!= ch 32)
          (if (= word 2)
            (progn
              (set! n (+ n 1))
              (ptr-put-u8! bytes0 (+ (offsetof TkScratch flags) (* 2 (- n 1))) ch)
              (ptr-put-i64! pairs (* 2 n) (+ m (+ (offsetof TkScratch flags) (* 2 (- n 1)))))
              (ptr-put-i64! pairs (+ (* 2 n) 1) (+ m (offsetof TkScratch none))))))
        (t
          (ptr-put-u8! bytes0 (+ text i) 0)
          (cond
            ((= word 0) (set! name (+ m (+ text start))) (set! word 1))
            ((= word 1)
              (ptr-put-i64! pairs 0 (+ m (offsetof TkScratch kind))) (ptr-put-i64! pairs 1 (+ m (+ text start)))
              (set! word 2) (set! n 0))
            (t (tk_add_property c name (+ m (offsetof TkScratch pairs)) (+ n 1)) (set! word 0)))
          (set! start (+ i 1))))
      (set! i (+ i 1))
      (set! ch (ptr-load-u8 bytes0 (+ text i)))))
  (return 0))

;; Install the origin method group through the table memory p, or return an error.
(const-cstr tk-methods-origin "initWithScreenId:resultingDepth:viewEpoch:owningView: @@:III@ screenId I@: resultingDepth I@: viewEpoch I@: instanceId Q@: setInstanceId: v@:Q owningView @@: ")
(def- tk-attach-origin-methods ((c i64) (p i64)) -> i64
  (field-put! TkImp6 fn (call-leaf tk-imp6 p) (leaf-addr tk-tag-init-method))
  (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 8)) (leaf-addr tk-tag-screen-method))
  (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 16)) (leaf-addr tk-tag-depth-method))
  (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 24)) (leaf-addr tk-tag-epoch-method))
  (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 32)) (leaf-addr tk-tag-instance))
  (field-put! TkImp3 fn (call-leaf tk-imp3 (+ p 40)) (leaf-addr tk-tag-instance-set))
  (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 48)) (leaf-addr tk-tag-view))
  (let ((rc i64 (call-leaf tk-install-methods c p tk-methods-origin 7))) (return (if (= rc 0) (call-leaf tk-add-properties c p tk-properties-origin) rc))))

;; Install the box method group through the table memory p, or return an error.
(const-cstr tk-methods-box "tkSliderChanged: v@:@ layoutSubviews v@: numberOfComponentsInPickerView: q@:@ pickerView:numberOfRowsInComponent: q@:@q pickerView:titleForRow:forComponent: @@:@qq pickerView:didSelectRow:inComponent: v@:@qq ")
(def- tk-attach-box-methods ((c i64) (p i64)) -> i64
  (field-put! TkImp3 fn (call-leaf tk-imp3 p) (leaf-addr tk-slider-changed))
  (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 8)) (leaf-addr tk-control-layout))
  (field-put! TkImp3 fn (call-leaf tk-imp3 (+ p 16)) (leaf-addr tk-picker-components))
  (field-put! TkImp4 fn (call-leaf tk-imp4 (+ p 24)) (leaf-addr tk-picker-rows))
  (field-put! TkImp5 fn (call-leaf tk-imp5 (+ p 32)) (leaf-addr tk-picker-title))
  (field-put! TkImp5 fn (call-leaf tk-imp5 (+ p 40)) (leaf-addr tk-picker-selected))
  (return (call-leaf tk-install-methods c p tk-methods-box 6)))

;; Install the properties method group through the table memory p, or return an error.
(const-cstr tk-methods-properties "activeInstanceId Q@: tkNativeViewsMask I@: setAllowedNativeServices: v@:@ setForceFailViewKinds: v@:@ tkNotifyHandler @?@: setTkNotifyHandler: v@:@? tkFlushPendingQueue @?@: setTkFlushPendingQueue: v@:@? tkCommittedTopScreenProvider @?@: setTkCommittedTopScreenProvider: v@:@? ")
(def- tk-attach-properties-methods ((c i64) (p i64)) -> i64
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
  (return (call-leaf tk-install-methods c p tk-methods-properties 10)))

;; Install the controller method group through the table memory p, or return an error.
(const-cstr tk-methods-controller "installTouchKitDefaults v@: invalidateRuntimeInstance v@: dispatchCommittedEffects v@: registerNativeEffectService:handler: v@:@@? registerCapsProbeNodeId:handlerId: v@:II stepCapsProbeForCommittedEpoch:handlerId: v@:II notifyCodeEpochCommitted v@: ")
(def- tk-attach-controller-methods ((c i64) (p i64)) -> i64
  (field-put! TkImp2 fn (call-leaf tk-imp2 p) (leaf-addr tk-defaults))
  (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 8)) (leaf-addr tk-invalidate))
  (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 16)) (leaf-addr tk-dispatch-method))
  (field-put! TkImp4 fn (call-leaf tk-imp4 (+ p 24)) (leaf-addr tk-register-service))
  (field-put! TkImp4 fn (call-leaf tk-imp4 (+ p 32)) (leaf-addr tk-caps-register))
  (field-put! TkImp4 fn (call-leaf tk-imp4 (+ p 40)) (leaf-addr tk-caps-probe))
  (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 48)) (leaf-addr tk-code-committed))
  (return (call-leaf tk-install-methods c p tk-methods-controller 7)))

;; Install the presentation method group through the table memory p, or return an error.
(const-cstr tk-methods-presentation "stampOriginTagOnView:screenId:resultingDepth:viewEpoch: @@:@III tkSyncPlainOverlayTags @@: attachSheetDelegate: v@:@ tkPresent:done: v@:@B tkFlushPendingInput v@: tkPopOrigin:from: B@:@@ tkFindOriginTagForView: @@:@ requestSerializedOriginPop:resultingDepth: B@:II requestSerializedOriginPop:resultingDepth:originViewEpoch: B@:III dismissSheet:instance:epoch:depth: v@:@QII dismissPresentation: v@:@ presentationControllerDidAttemptToDismiss: v@:@ ")
(def- tk-attach-presentation-methods ((c i64) (p i64)) -> i64
  (field-put! TkImp6 fn (call-leaf tk-imp6 p) (leaf-addr tk-stamp))
  (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 8)) (leaf-addr tk-sync))
  (field-put! TkImp3 fn (call-leaf tk-imp3 (+ p 16)) (leaf-addr tk-attach-sheet))
  (field-put! TkImp4 fn (call-leaf tk-imp4 (+ p 24)) (leaf-addr tk-present))
  (field-put! TkImp2 fn (call-leaf tk-imp2 (+ p 32)) (leaf-addr tk-flush-input))
  (field-put! TkImp4 fn (call-leaf tk-imp4 (+ p 40)) (leaf-addr tk-pop-origin))
  (field-put! TkImp3 fn (call-leaf tk-imp3 (+ p 48)) (leaf-addr tk-find-origin))
  (field-put! TkImp4 fn (call-leaf tk-imp4 (+ p 56)) (leaf-addr tk-request2))
  (field-put! TkImp5 fn (call-leaf tk-imp5 (+ p 64)) (leaf-addr tk-request3))
  (field-put! TkImp6 fn (call-leaf tk-imp6 (+ p 72)) (leaf-addr tk-dismiss-sheet))
  (field-put! TkImp3 fn (call-leaf tk-imp3 (+ p 80)) (leaf-addr tk-dismiss-view))
  (field-put! TkImp3 fn (call-leaf tk-imp3 (+ p 88)) (leaf-addr tk-attempt-dismiss))
  (return (call-leaf tk-install-methods c p tk-methods-presentation 12)))

;; The two methods that UIKit calls and that call super. Every class gets them from its own image, never from another class: in the older Kit a
;; compiler made one of them, or a category of the app, and such a method always calls the super of the class that it was written for. So these
;; two may not use the process record, which can be one of an older Kit.
(const-cstr tk-methods-super "viewDidLayoutSubviews v@: presentViewController:animated:completion: v@:@B@? ")
(def- tk-attach-super-methods ((c i64) (p i64)) -> i64
  (field-put! TkImp2 fn (call-leaf tk-imp2 p) (leaf-addr tk-did-layout))
  (field-put! TkImp5 fn (call-leaf tk-imp5 (+ p 8)) (leaf-addr tk-present-method))
  (return (call-leaf tk-install-methods c p tk-methods-super 2)))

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
(def- tk-methods ((c i64) (rt (ptr TkRuntime)) (h (ptr Host)) (p i64)) -> i64
  (if (or (!= (call-leaf tk-attach-context-methods (field-get Host context_class h) p) 0)
          (!= (call-leaf tk-attach-storage-methods (field-get TkRuntime storage_class rt) p) 0)
          (!= (call-leaf tk-attach-origin-methods (field-get TkRuntime origin_class rt) p) 0)
          (!= (call-leaf tk-attach-box-methods (field-get TkRuntime box_class rt) p) 0)
          (!= (call-leaf tk-attach-properties-methods c p) 0)
          (!= (call-leaf tk-attach-controller-methods c p) 0)
          (!= (call-leaf tk-attach-presentation-methods c p) 0)
          (!= (call-leaf tk-attach-super-methods c p) 0)
          (!= (call-leaf tk-add-properties c p tk-properties-controller) 0)) (return -3))
  (call-leaf tk-adopt c (c_protocol tk-sheet-protocol))
  (return 0))
(def- tk-dispose-class ((c i64)) -> i64 (if (!= c 0) (tk_dispose_pair c)) (return 0))
(def- tk-adopt ((cls i64) (proto i64)) -> i64 (if (!= proto 0) (c_adopt cls proto)) (return 0))
(def- tk-attach-classes ((c i64) (p i64) (scratch i64)) -> i64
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
        (set! rc (call-leaf tk-methods c rt h scratch))))
    (if (!= rc 0)
      (progn (call-leaf tk-dispose-class box) (call-leaf tk-dispose-class origin)
             (call-leaf tk-dispose-class storage) (call-leaf tk-dispose-class ctx) (return rc)))
    (call-leaf tk-adopt box (c_protocol tk-data-source-proto)) (call-leaf tk-adopt box (c_protocol tk-picker-delegate-proto))
    (c_register_pair ctx) (c_register_pair storage) (c_register_pair origin) (c_register_pair box)
    (return 0)))

;; Word i of touch_kit_symbols.als.
(extern-c tk_symbol ((i i64)) -> i64 "am_touch_kit_s_sym")
(def- tk-fill-runtime ((p i64) (work i64)) -> i64
  (let* ((rt (ptr TkRuntime mut) (call-leaf tk-runtime p)) (h (ptr Host mut) (call-leaf to-host p)) (d i64 (+ p (offsetof TkRuntime descriptor_words)))
         (sec (ptr i64 mut) (call-leaf to-words (+ p (offsetof TkRuntime sec_class)))) (i i64 0))
    (field-put! Host send h (tk_symbol 0)) (field-put! Host send_f h (tk_symbol 0))
    (field-put! Host main_queue h (tk_symbol 1)) (field-put! Host stack_block h (tk_symbol 2))
    (field-put! Host descriptor h d) (call-leaf block-descriptor-fill d)
    (field-put! Host class_nsthread h (c_class tk-NSThread)) (field-put! Host is_main_thread h (c_sel tk-is-main))
    (field-put! TkRuntime geom rt (+ p (offsetof Host six)))
    (field-put! TkRuntime methods rt work) (call-leaf tk-fill-work (call-leaf tk-work-data work))
    (field-put! TkRuntime source_timer rt (tk_symbol 3))
    ;; The seven names of the keychain, then cf_null_alloc.
    (while (< i 8) (ptr-put-i64! sec i (call-leaf load-word (tk_symbol (+ i 5)))) (set! i (+ i 1)))
    (return 0)))

;; Makes the process record and attaches class c. The record is published last, so a failure leaves none.
(def- tk-attach-first ((c i64)) -> i64
  (let ((obj i64 (c_instance (c_class tk-NSObject) (sizeof TkRuntime))) (work i64 (c_calloc 1 (sizeof TkWork))) (scratch i64 (call-leaf tk-scratch)) (rc i64 -7) (empty i64 0))
    (if (and (!= obj 0) (!= work 0) (!= scratch 0))
      (let ((p i64 (c_indexed obj)))
        (call-leaf tk-fill-runtime p work)
        (set! empty (c_string 0 tk-empty-lit 134217984))
        (field-put! TkRuntime empty (call-leaf tk-runtime p) empty)
        (set! rc (if (= empty 0) -7 (call-leaf tk-attach-classes c p scratch)))))
    (if (= rc 0) (c_mark c (c_sel tk-process-key) obj 1) (progn (c_release empty) (c_free work)))
    (c_free scratch)
    (c_release obj)
    (return rc)))

;; Gives class c the methods in names that class from has. c keeps a method that it has.
(extern-c tk_method ((c i64) (sel i64)) -> i64 "class_getInstanceMethod")
(extern-c tk_method_code ((m i64)) -> i64 "method_getImplementation")
(def- tk-copy-methods ((c i64) (from i64) (names (slice u8))) -> i64
  (local-buf word 128)
  (let ((i i64 0) (k i64 0) (second i64 0) (sel i64 0))
    (while (and (< i (len names)) (< k 128))
      (let ((ch i64 (at names i)))
        (put! word k (if (= ch 32) 0 ch))
        (set! k (+ k 1))
        (if (= ch 32)
          (progn
            (if (= second 0) (set! sel (c_sel word))
              (let ((m i64 (tk_method from sel))) (if (!= m 0) (c_add_method c sel (tk_method_code m) word))))
            (set! second (- 1 second)) (set! k 0))))
      (set! i (+ i 1))))
  (return 0))
;; The class of the controller that loads a sheet's view (touch_kit_origin.als). It is made when the first sheet with an origin is presented, on the
;; main thread, and needs no record, which may be one of an older Kit. 0 without memory.
(const-cstr tk-loader-name "AMTouchKitSLoader")
(const-cstr tk-UIViewController "UIViewController")
(const-cstr tk-methods-loader "viewDidLoad v@: ")
(def- tk-loader-class () -> i64
  (let ((c i64 (c_class tk-loader-name)))
    (if (!= c 0) (return c))
    (set! c (c_alloc_pair (c_class tk-UIViewController) tk-loader-name 0))
    (if (= c 0) (return 0))
    (let ((p i64 (call-leaf tk-scratch)) (rc i64 -7))
      (if (!= p 0)
        (progn
          (field-put! TkImp2 fn (call-leaf tk-imp2 p) (leaf-addr tk-loader-did-load))
          (set! rc (call-leaf tk-install-methods c p tk-methods-loader 1))))
      (c_free p)
      (if (!= rc 0) (progn (tk_dispose_pair c) (return 0))))
    (c_register_pair c)
    (return c)))

;; The older Kit's code presents a share sheet by a method that a compiler made in its class. A class that such code serves gets one from this image,
;; which answers as that one did also where the presentation is the Kit's own, which lets no exception out.
(const-cstr tk-try-method-name "tkTryPresent:on:")
(const-cstr tk-methods-try "tkTryPresent:on: B@:@@ ")
(def- tk-try-method ((self i64) (cmd i64) (vc i64) (up i64)) -> i64 (return (call-leaf tk-try-present up vc)))
(def- tk-attach-try-method ((c i64) (p i64)) -> i64
  (field-put! TkImp4 fn (call-leaf tk-imp4 p) (leaf-addr tk-try-method))
  (return (call-leaf tk-install-methods c p tk-methods-try 1)))
;; The class that a compiler made for the older Kit has that method itself, with a @try that sees nothing of an exception that a controller of this Kit
;; ends above it: its share would get no answer. So it gets this image's method in its place. A class of this Kit that is the first one has none.
(extern-c tk_set_method_code ((m i64) (imp (c-fn ((a i64) (b i64) (c i64) (d i64)) -> i64))) -> i64 "method_setImplementation")
(def- tk-bridge-older ((first i64)) -> i64
  (let ((m i64 (tk_method first (c_sel tk-try-method-name))))
    (if (!= m 0) (tk_set_method_code m (leaf-addr tk-try-method)))
    (return 0)))
;; Gives class c the Kit with the code and the record of class from. 0, or -7 without memory, and c has nothing of it then.
(def- tk-serve ((c i64) (from i64)) -> i64
  (let ((p i64 (call-leaf tk-scratch)) (rc i64 -7))
    (if (and (!= p 0) (= (call-leaf tk-attach-super-methods c p) 0))
      (progn
        (call-leaf tk-copy-methods c from tk-methods-properties)
        (call-leaf tk-copy-methods c from tk-methods-controller)
        (call-leaf tk-copy-methods c from tk-methods-presentation)
        (if (!= (tk_method from (c_sel tk-try-method-name)) 0) (call-leaf tk-attach-try-method c p))
        (call-leaf tk-adopt c (c_protocol tk-sheet-protocol))
        (call-leaf tk-add-properties c p tk-properties-controller)
        (c_mark c (c_sel tk-process-key) (call-leaf tk-process-object from) 1)
        (set! rc 0)))
    (c_free p)
    (return rc)))

;; Completes a new class pair c: the first one of the process, or one that class from serves. The runtime knows its name only then. 0 on an error.
(def- tk-class-end ((c i64) (from i64)) -> i64
  (if (= c 0) (return 0))
  (if (!= (if (= from 0) (call-leaf tk-attach-first c) (call-leaf tk-serve c from)) 0) (progn (tk_dispose_pair c) (return 0)))
  (c_register_pair c)
  (return c))
;; The class for an image whose host is not that of the first class, or a new pair for it, which has no record yet.
(def- tk-second-class ((host i64)) -> i64
  (local-buf name 48)
  (slice-memcpy! name 0 (bytes "AMTouchKitViewController_") 0 25)
  (let ((i i64 0))
    (while (< i 16)
      (let ((digit i64 (bit-and (shr host (* i 4)) 15))) (put! name (+ i 25) (+ digit (if (< digit 10) 48 87))))
      (set! i (+ i 1))))
  (put! name 41 0)
  (let ((c i64 (c_class name))) (return (if (!= c 0) c (c_alloc_pair host name 0)))))
;; A class of the app: 1 if it can have the methods, 2 if it or a class above it has them, 0 if it is not below the host's class, 3 if a class below
;; it has them.
(def- tk-own-state ((own i64) (host i64)) -> i64
  (let ((c i64 own))
    (while (and (!= c 0) (!= c host))
      (if (!= (call-leaf tk-process-object c) 0) (return 2))
      (set! c (c_superclass c)))
    (if (or (= c 0) (= own host)) (return 0))
    (return (if (= (c_marked own (c_sel tk-below-key)) 0) 1 3))))
;; Every class between own and the host's can't have the Kit any more: with the Kit in two of them, an object of the lower one would find the Kit's
;; method again when that calls super. The value is own, a class, which nothing has to keep alive.
(def- tk-mark-above ((own i64) (host i64)) -> i64
  (let ((c i64 (c_superclass own)))
    (while (and (!= c 0) (!= c host))
      (c_mark c (c_sel tk-below-key) own 1)
      (set! c (c_superclass c))))
  (return 0))

(def- tk-serve-own ((own i64) (host i64) (first i64)) -> i64
  (let ((state i64 (call-leaf tk-own-state own host)))
    (if (= state 2) (return own))
    (if (or (!= state 1) (!= (call-leaf tk-serve own first) 0)) (return 0))
    (call-leaf tk-mark-above own host)
    (return own)))
(def- tk-first-class ((host i64) (first i64)) -> i64
  (if (= first 0) (return (call-leaf tk-class-end (c_alloc_pair host tk-controller-name 0) 0)))
  (return
    (cond
      ((!= (call-leaf tk-process-object first) 0) first)
      ((= (call-leaf tk-attach-first first) 0) first)
      (t 0))))
(def- tk-image-class ((host i64) (first i64)) -> i64
  (if (= (c_superclass first) host) (return first))
  (let ((c i64 (call-leaf tk-second-class host)))
    (return (if (or (= c 0) (!= (call-leaf tk-process-object c) 0)) c (call-leaf tk-class-end c first)))))
(def- tk-find-class ((own i64)) -> i64
  (let* ((named i64 (c_class tk-controller-name)) (host i64 (tk_symbol 4)) (first i64 (call-leaf tk-first-class host named)))
    (if (= first 0) (return 0))
    (return (if (= own 0) (call-leaf tk-image-class host first) (call-leaf tk-serve-own own host first)))))
(const-cstr tk-no-class "AlienTouch Kit: no controller class. The class is not below AMUIKitViewController, or there is no memory.")
(const-cstr tk-too-late "AlienTouch Kit: a class below this one has the Kit already. Ask for the class at the top first, or only for that one.")
(def- tk-log-no-class ((own i64)) -> i64
  (if (= own 0) (return (call-leaf log-line (c_string 0 tk-no-class 134217984))))
  (return (call-leaf log-line (if (= (c_marked own (c_sel tk-below-key)) 0) (c_string 0 tk-no-class 134217984) (c_string 0 tk-too-late 134217984)))))

(const-cstr tk-sheet-protocol "UISheetPresentationControllerDelegate")
(const-cstr tk-protocol-name "AMTouchKit")
(const-cstr tk-dismiss-origin "AMTouchKitDismissOrigin")
;; The Kit's controller class for own 0, else own with the Kit's methods. 0 and a line in the log if that can't be.
;; - Two threads can come at once, and so can two images. The second one waits. All images, also those with the older Kit, share the lock of a
;;   constant of the SDK. No message goes to a class in between, as its +initialize may be what waits.
;; - The protocols AMTouchKit, AMTouchKitOriginTag and AMTouchKitDismissOrigin are ones that the app declares, as docs/touch-kit.md shows. They may come
;;   with a later image, and an app has none of them that it doesn't use as an object.
(def am_touch_kit_controller_class ((own i64)) -> i64
  (let ((protocol i64 (c_protocol tk-protocol-name)) (tag-protocol i64 (c_protocol tk-origin-name)) (dismiss-protocol i64 (c_protocol tk-dismiss-origin)) (lock i64 (call-leaf load-word (tk_symbol 5))) (c i64 0))
    (c_sync_enter lock)
    (set! c (call-leaf tk-find-class own))
    (if (!= c 0) (let ((tag i64 (c_class tk-origin-name))) (call-leaf tk-bridge-older (c_class tk-controller-name)) (call-leaf tk-adopt c protocol) (call-leaf tk-adopt tag dismiss-protocol) (call-leaf tk-adopt tag tag-protocol)))
    (c_sync_exit lock)
    (if (= c 0) (call-leaf tk-log-no-class own))
    (return c)))
