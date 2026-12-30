;;; Immutable presentation origins and serialized dismissal. An origin's push epoch
;;; is distinct from the committed view epoch used to send the event.
;;;
;;; - Hooks, sheets, overridden methods and view getters are app code, which may let go of the controller. So each method holds the
;;;   controller, and the views and sheets that it uses again, and asks for the engine's host again after such a call.

(const-cstr tk-tag-init "initWithScreenId:resultingDepth:viewEpoch:owningView:")
(const-cstr tk-tag-screen "screenId")
(const-cstr tk-tag-depth "resultingDepth")
(const-cstr tk-tag-epoch "viewEpoch")
(const-cstr tk-value-for-key "valueForKey:")
(const-cstr tk-view "view")
(const-cstr tk-view-window "window")
(const-cstr tk-view-parent "superview")
(const-cstr tk-view-tag "tag")
(const-cstr tk-descendant "isDescendantOfView:")
(const-cstr tk-top-tag "topPresentationTag")
(const-cstr tk-top-overlay "topPresentationOverlay")
(const-cstr tk-top-sheet "topPresentationSheet")
(const-cstr tk-pres-epoch "presentationEpoch")
(const-cstr tk-presented-vc "presentedViewController")
(const-cstr tk-pres-controller "presentationController")
(const-cstr tk-set-delegate "setDelegate:")
(const-cstr tk-present-sel "presentViewController:animated:completion:")
(const-cstr tk-stamp-sel "stampOriginTagOnView:screenId:resultingDepth:viewEpoch:")
(const-cstr tk-sync-sel "tkSyncPlainOverlayTags")
(const-cstr tk-attach-sheet-sel "attachSheetDelegate:")
(const-cstr tk-layout-sel "viewDidLayoutSubviews")
(const-cstr tk-flush-input-sel "tkFlushPendingInput")
(const-cstr tk-flush-property "tkFlushPendingQueue")
(const-cstr tk-provider-property "tkCommittedTopScreenProvider")
(const-cstr tk-pop-sel "tkPopOrigin:from:")
(const-cstr tk-find-origin-sel "tkFindOriginTagForView:")
(const-cstr tk-pop3-sel "requestSerializedOriginPop:resultingDepth:originViewEpoch:")

;; The tag owns one indexed context, and its view is weak. Plain init/new have no context.
(def- tk-tag-context ((tag i64)) -> i64
  (return (if (= tag 0) 0 (c_marked tag (c_sel tk-origin-key)))))
(def- tk-tag-init-method ((self i64) (cmd i64) (s i64) (d i64) (e i64) (v i64)) -> i64
  (let ((tag i64 (call-leaf send-super self (c_class tk-origin-name) (c_sel tk-init) 0)))
    (if (= tag 0) (return 0))
    (let ((ctx i64 (call-leaf tk-context-new v)))
      (if (= ctx 0) (progn (c_release tag) (return 0)))
      (call-leaf context-put ctx 0 (call-leaf tk-u32 s))
      (call-leaf context-put ctx 1 (call-leaf tk-u32 d))
      (call-leaf context-put ctx 2 (call-leaf tk-u32 e))
      (c_mark tag (c_sel tk-origin-key) ctx 1)
      (c_release ctx)
      (return tag))))
(def- tk-tag-screen-method ((o i64) (cmd i64)) -> i64 (return (call-leaf context-word (call-leaf tk-tag-context o) 0)))
(def- tk-tag-depth-method ((o i64) (cmd i64)) -> i64 (return (call-leaf context-word (call-leaf tk-tag-context o) 1)))
(def- tk-tag-epoch-method ((o i64) (cmd i64)) -> i64 (return (call-leaf context-word (call-leaf tk-tag-context o) 2)))
(def- tk-tag-instance ((o i64) (cmd i64)) -> i64 (return (call-leaf context-word (call-leaf tk-tag-context o) 3)))
(def- tk-tag-view ((o i64) (cmd i64)) -> i64 (return (c_autorelease (call-leaf context-hold (call-leaf tk-tag-context o)))))
(def- tk-tag-instance-set ((o i64) (cmd i64) (v i64)) -> i64
  (if (= o 0) (return 0))
  (let ((ctx i64 (call-leaf tk-tag-context o)))
    (if (= ctx 0)
      (progn
        (set! ctx (call-leaf tk-context-new 0))
        (if (= ctx 0) (return -7))
        (c_mark o (c_sel tk-origin-key) ctx 1)
        (c_release ctx)))
    (call-leaf context-put ctx 3 v)
    (return 0)))

;; Internal tags are at +1, including the ephemeral tokens used by programmatic pops.
(def- tk-tag-new ((s i64) (d i64) (e i64) (v i64) (inst i64)) -> i64
  (let* ((tag i64 (call-leaf send (c_class tk-origin-name) (c_sel tk-alloc)))
         (t0 i64 (msg tag (c_sel tk-tag-init) s d e v 0.0 0.0 0.0 0.0)))
    (call-leaf tk-tag-instance-set t0 0 inst)
    (return t0)))
(def- tk-marked-tag ((v i64)) -> i64
  (return (if (= v 0) 0 (c_marked v (c_sel tk-stamp-key)))))
(def- tk-stamp ((self i64) (cmd i64) (v i64) (sid i64) (d i64) (e i64)) -> i64
  (if (= v 0) (return 0))
  (let ((tag i64 (call-leaf tk-marked-tag v)) (ep i64 (call-leaf tk-u32 e)))
    (if (or (!= tag 0) (= ep 0)) (return tag))
    (c_retain v)
    (set! tag (call-leaf tk-tag-new sid d ep v (call-leaf tk-instance self)))
    ;; The app's activeInstanceId may have stamped the view. The first tag stays.
    (let ((first i64 (c_retain (call-leaf tk-marked-tag v))))
      (if (!= first 0) (progn (c_release tag) (set! tag first))
        (if (!= tag 0) (c_mark v (c_sel tk-stamp-key) tag 1))))
    (c_release v)
    (return (c_autorelease tag))))

;; A property of an app's own sheet: a scalar, which KVC boxes, or an NSNumber. nil reads as 0, as in Objective-C. Any other
;; type gives -1, as does a key without memory, and the sheet gets no origin. The Objective-C code sent unsignedIntValue to it, which raised.
(def- tk-kvc-u32 ((o i64) (k i64)) -> i64
  (if (= k 0) (return -1))
  (let ((v i64 (call-leaf send-1 o (c_sel tk-value-for-key) k)))
    (c_release k)
    (return (if (and (!= v 0) (= (call-leaf tk-kind v (c_class tk-NSNumber)) 0)) -1 (call-leaf tk-u32 (call-leaf send v (c_sel tk-u32-sel)))))))
(def- tk-view-epoch ((h i64)) -> i64
  (return (if (= h 0) 0 (call-leaf tk-u32 (e_view_epoch h)))))
(def- tk-pe ((self i64)) -> i64 (return (call-leaf tk-u32 (call-leaf send self (c_sel tk-pres-epoch)))))
(def- tk-top ((self i64)) -> i64 (return (call-leaf send self (c_sel tk-top-tag))))
(def- tk-stamp-controller ((self i64) (vc i64)) -> i64
  (if (or (= (call-leaf tk-responds-p vc (c_sel tk-tag-screen)) 0) (!= (call-leaf tk-marked-tag vc) 0)) (return 0))
  (let ((s i64 (call-leaf tk-kvc-u32 vc (c_string 0 tk-tag-screen 134217984)))
        (d i64 (if (= (call-leaf tk-responds-p vc (c_sel tk-tag-depth)) 1) (call-leaf tk-kvc-u32 vc (c_string 0 tk-tag-depth 134217984)) 0))
        (e i64 (if (= (call-leaf tk-responds-p vc (c_sel tk-tag-epoch)) 1) (call-leaf tk-kvc-u32 vc (c_string 0 tk-tag-epoch 134217984))
                   (call-leaf tk-view-epoch (call-leaf tk-host self)))))
    (if (or (< s 0) (< d 0) (< e 0)) (return -1))
    (let* ((view i64 (c_retain (call-leaf send vc (c_sel tk-view)))) (tag i64 (msg self (c_sel tk-stamp-sel) view s d e 0.0 0.0 0.0 0.0)))
      (if (!= tag 0) (c_mark vc (c_sel tk-stamp-key) tag 1))
      (c_release view)
      (return 0))))
(def- tk-sync ((self i64) (cmd i64)) -> i64
  (let* ((keep i64 (c_retain self)) (top i64 (call-leaf tk-top self)) (v i64 (c_retain (call-leaf send self (c_sel tk-top-overlay))))
         (tag i64 (msg self (c_sel tk-stamp-sel) v (shr top 4) (- (bit-and top 15) 1) (call-leaf tk-pe self) 0.0 0.0 0.0 0.0)))
    (c_release v) (c_release keep)
    (return tag)))
;; Reading a sheet's view or its properties runs app code, which may dismiss the sheet. ARC kept these objects; so do we.
(def- tk-attach-sheet ((self i64) (cmd i64) (pc i64)) -> i64
  (let* ((me i64 (c_retain self)) (keep i64 (c_retain pc)) (vc i64 (c_retain (call-leaf send pc (c_sel tk-presented-vc)))))
    (call-leaf tk-stamp-controller self vc)
    (call-leaf send-1 pc (c_sel tk-set-delegate) self)
    (c_release vc) (c_release keep) (c_release me)
    (return 0)))
;; The caller holds self.
(def- tk-attach-active ((self i64)) -> i64
  (let ((vc i64 (c_retain (call-leaf send self (c_sel tk-presented-vc)))))
    (while (!= vc 0)
      (if (= (call-leaf tk-responds-p vc (c_sel tk-tag-screen)) 1)
        (call-leaf send-1 self (c_sel tk-attach-sheet-sel) (call-leaf send vc (c_sel tk-pres-controller))))
      (let ((next i64 (c_retain (call-leaf send vc (c_sel tk-presented-vc)))))
        (c_release vc)
        (set! vc next))))
  (return 0))
(def- tk-did-layout ((self i64) (cmd i64)) -> i64
  (let ((keep i64 (c_retain self)))
    (call-leaf send-super self (call-leaf tk-owner-class self) (c_sel tk-layout-sel) 0)
    (call-leaf send self (c_sel tk-sync-sel))
    (call-leaf tk-attach-active self)
    (c_release keep)
    (return 0)))
;; What the Kit does before UIKit has a sheet, and behind it, when UIKit may have made another presentation controller. The class of the older Kit,
;; which a compiler made, sends this around its call to super.
(def- tk-present ((self i64) (cmd i64) (vc i64) (presented i64)) -> i64
  (if (!= (call-leaf tk-bool presented) 0) (return (call-leaf tk-attach-active self)))
  (call-leaf tk-stamp-controller self vc)
  (if (= (call-leaf tk-responds-p vc (c_sel tk-tag-screen)) 1)
    (call-leaf send-1 self (c_sel tk-attach-sheet-sel) (call-leaf send vc (c_sel tk-pres-controller))))
  (return 0))

;; ---- Presenting ----

;; UIKit throws for some of what it can't present, and a sheet's code may throw while UIKit presents it. No exception can pass an Alien frame: the
;; app would end, whoever has a @catch. A leaf can't end with a jump into UIKit's method either, since the compiler makes a frame for every call
;; of C. So Foundation makes the call, below the handler of -[NSInvocationOperation main], and no frame of ours lies in between.
(const-cstr tk-invocation "NSInvocation")
(const-cstr tk-operation "NSInvocationOperation")
(const-cstr tk-signature-of "methodSignatureForSelector:")
(const-cstr tk-with-signature "invocationWithMethodSignature:")
(const-cstr tk-set-target "setTarget:")
(const-cstr tk-set-selector "setSelector:")
(const-cstr tk-set-argument "setArgument:atIndex:")
(const-cstr tk-invoke "invoke")
(const-cstr tk-each "makeObjectsPerformSelector:")
(const-cstr tk-with-objects "arrayWithObjects:count:")
(const-cstr tk-remove-all "removeAllObjects")
(const-cstr tk-init-invocation "initWithInvocation:")
(const-cstr tk-main "main")
;; An invocation of o's method sel, borrowed. It keeps nothing alive.
(def- tk-invocation-of ((o i64) (sel i64)) -> i64
  (let* ((sig i64 (call-leaf send-1 o (c_sel tk-signature-of) sel)) (inv i64 (if (= sig 0) 0 (call-leaf send-1 (c_class tk-invocation) (c_sel tk-with-signature) sig))))
    (call-leaf send-1 inv (c_sel tk-set-target) o)
    (call-leaf send-1 inv (c_sel tk-set-selector) sel)
    (return inv)))
;; Copies v into argument i of an invocation. word is memory for the time of the message.
(def- tk-argument ((inv i64) (word i64) (i i64) (v i64)) -> i64
  (ptr-put-i64! (call-leaf to-words word) 0 v)
  (return (call-leaf send-2 inv (c_sel tk-set-argument) word i)))
;; Runs an invocation: 1 if it came back, 0 if it threw, or -7 without memory, when it doesn't run. Behind it the operation runs one that
;; empties an array, but not after an exception, so the array says which. No pool of ours is around it: what UIKit autoreleases lives as long
;; as after any other call.
(def- tk-guarded ((call i64) (words i64)) -> i64
  (let* ((mark i64 (call-leaf tk-new (c_class tk-NSMutableArray))) (told i64 (if (= mark 0) 0 (call-leaf tk-invocation-of mark (c_sel tk-remove-all)))) (ok i64 -7))
    (if (and (!= call 0) (!= told 0))
      (progn
        (call-leaf send-1 mark (c_sel tk-add-object) (c_class tk-NSObject))
        (ptr-put-i64! (call-leaf to-words words) 0 call) (ptr-put-i64! (call-leaf to-words words) 1 told)
        (let* ((both i64 (call-leaf send-2 (c_class tk-NSArray) (c_sel tk-with-objects) words 2)) (each i64 (if (= both 0) 0 (call-leaf tk-invocation-of both (c_sel tk-each))))
               (op i64 0))
          (if (!= each 0)
            (progn
              (call-leaf tk-argument each words 2 (c_sel tk-invoke))
              (set! op (call-leaf send-1 (call-leaf send (c_class tk-operation) (c_sel tk-alloc)) (c_sel tk-init-invocation) each))
              (call-leaf send op (c_sel tk-main))
              (c_release op)))
          (if (!= op 0) (set! ok (if (= (call-leaf send mark (c_sel tk-count)) 0) 1 0))))))
    (c_release mark)
    (return ok)))
;; Sends sel, a selector for presentViewController:animated:completion:, to o: 1, or 0 if it threw or there is no memory.
(def- tk-try ((o i64) (sel i64) (vc i64) (animated i64) (done i64)) -> i64
  (let ((words i64 (c_calloc 2 8)) (ok i64 0))
    (if (!= words 0)
      (let ((call i64 (call-leaf tk-invocation-of o sel)))
        (call-leaf tk-argument call words 2 vc) (call-leaf tk-argument call words 3 (call-leaf tk-bool animated)) (call-leaf tk-argument call words 4 done)
        (set! ok (if (= (call-leaf tk-guarded call words) 1) 1 0))))
    (c_free words)
    (return ok)))
;; Loads the view of a sheet, whose viewDidLoad may throw. While a view loads, UIKit has new controllers take their traits from its controller, and after an
;; exception it keeps a pointer to the sheet that keeps nothing alive. The next controller that is made after the sheet has gone then ends the app.
;; So a controller of ours loads the sheet's view while its own view loads: UIKit puts everything back when that ends. Its viewDidLoad calls no
;; super, whose method does nothing, since an app may have put a method of its own there.
(const-cstr tk-load-view-sel "loadViewIfNeeded")
(const-cstr tk-to-load-key "alienTouchKitToLoadAssociation")
(const-cstr tk-loaded-key "alienTouchKitLoadedAssociation")
(def- tk-loader-did-load ((self i64) (cmd i64)) -> i64
  (let* ((vc i64 (c_marked self (c_sel tk-to-load-key))) (words i64 (c_calloc 2 8)))
    (if (and (!= words 0) (= (call-leaf tk-guarded (call-leaf tk-invocation-of vc (c_sel tk-load-view-sel)) words) 1))
      (c_mark self (c_sel tk-loaded-key) vc 1))
    (c_free words)
    (return 0)))
;; 1 if the sheet's view is there, 0 if its code threw or there is no memory.
(def- tk-load-view ((vc i64)) -> i64
  (let* ((c i64 (call-leaf tk-loader-class)) (loader i64 (if (= c 0) 0 (call-leaf tk-new c))) (ok i64 0))
    (if (!= loader 0)
      (progn
        (c_mark loader (c_sel tk-to-load-key) vc 1)
        (call-leaf send loader (c_sel tk-load-view-sel))
        (set! ok (if (= (c_marked loader (c_sel tk-loaded-key)) 0) 0 1))
        (c_release loader)))
    (return ok)))

;; UIKit's method under a name of ours, since an invocation can't start above the object's class. It belongs to the class whose method runs, and
;; is again what a call to super finds now, also if somebody has replaced that one since. No other name of the class changes, ever.
(extern-c tk_replace_method ((c i64) (sel i64) (imp i64) (types (ptr u8))) -> i64 "class_replaceMethod")
(const-cstr tk-above-sel "tkPresentAbove:animated:completion:")
(const-cstr tk-present-types "v@:@B@?")
(def- tk-present-above ((self i64) (vc i64) (animated i64) (done i64)) -> i64
  (let* ((c i64 (call-leaf tk-owner-class self)) (sel i64 (c_sel tk-above-sel)) (imp i64 (tk_method_imp (c_superclass c) (c_sel tk-present-sel))))
    (if (!= (tk_method_imp c sel) imp) (tk_replace_method c sel imp tk-present-types))
    (return (call-leaf tk-try self sel vc animated done))))

(const-cstr tk-get-delegate "delegate")
;; Takes a sheet's new origin back, since it isn't on the screen: the tags that it didn't have, and the delegate if that is still self. The view
;; is the one that the tag has.
(def- tk-withdraw ((self i64) (vc i64) (pc i64) (had i64) (view-had i64) (delegate i64)) -> i64
  (let* ((tag i64 (c_retain (call-leaf tk-marked-tag vc))) (view i64 (call-leaf context-hold (call-leaf tk-tag-context tag))))
    (if (and (= had 0) (!= tag 0))
      (progn
        (if (and (= view-had 0) (!= view 0) (= (call-leaf tk-marked-tag view) tag)) (c_mark view (c_sel tk-stamp-key) 0 1))
        (c_mark vc (c_sel tk-stamp-key) 0 1)))
    (if (= (call-leaf send pc (c_sel tk-get-delegate)) self) (call-leaf send-1 pc (c_sel tk-set-delegate) delegate))
    (c_release view) (c_release tag)
    (return 0)))
;; Presents a sheet of the app that has an origin. One that is up already keeps what it has, whoever presents it, also one that the sheet's own
;; viewDidLoad has presented.
(def- tk-present-own ((self i64) (vc i64) (animated i64) (done i64)) -> i64
  (if (!= (call-leaf tk-load-view vc) 1) (return 0))
  (if (!= (call-leaf send vc (c_sel tk-presenting-vc)) 0) (return (call-leaf tk-present-above self vc animated done)))
  (let ((pc i64 (c_retain (call-leaf send vc (c_sel tk-pres-controller)))) (had i64 (call-leaf tk-marked-tag vc)) (view-had i64 (call-leaf tk-marked-tag (call-leaf send vc (c_sel tk-view)))))
    (let ((delegate i64 (c_retain (call-leaf send pc (c_sel tk-get-delegate)))) (ok i64 0))
      (call-leaf tk-present self 0 vc 0)
      (set! ok (call-leaf tk-present-above self vc animated done))
      (if (or (= ok 0) (= (call-leaf send vc (c_sel tk-presenting-vc)) 0)) (call-leaf tk-withdraw self vc pc had view-had delegate))
      (c_release delegate) (c_release pc)
      (return ok))))

;; The caller can't have the exception. The UIKit host, which takes its own state back then, puts a mark on a sheet for the time of its call.
;; host_present.als has the other half. Without the mark a line in the log is all. The method reads the mark when it starts and writes its own result
;; when it ends, over what a presentation inside this one, of the same sheet, has written there. A success stays written: an app's override may present
;; the sheet again after it, and a failure of that second try does not take the sheet back.
(const-cstr tk-threw "AlienTouch Kit: an exception was raised while a view controller was presented. It is not on the screen.")
(def- tk-present-method ((self i64) (cmd i64) (vc i64) (animated i64) (done i64)) -> i64
  (c_retain self) (c_retain vc)
  (let ((mark i64 (if (= vc 0) 0 (c_marked vc (c_sel present-mark-name)))) (came i64 (c_class present-came-name)))
    (let ((ok i64 (if (= (call-leaf tk-responds-p vc (c_sel tk-tag-screen)) 1)
                    (call-leaf tk-present-own self vc animated done) (call-leaf tk-present-above self vc animated done))))
      (if (= ok 1) (call-leaf tk-attach-active self)
        (call-leaf log-line (c_string 0 tk-threw 134217984)))
      (if (!= mark 0) (c_mark vc (c_sel present-mark-name) (if (or (= ok 1) (= mark came)) came (c_class_of self)) 1))))
  (c_release vc) (c_release self)
  (return 0))
;; Presents a share sheet from any controller, as present-next of the host does: 1, or 0 if this call failed. Nobody else has the new sheet, so any
;; exception counts unless it is up.
(def- tk-try-present ((up i64) (vc i64)) -> i64
  (let ((was i64 (c_marked vc (c_sel present-mark-name))) (untouched i64 (c_class tk-NSObject)))
    (c_mark vc (c_sel present-mark-name) untouched 1)
    (let* ((ok i64 (call-leaf tk-try up (c_sel tk-present-sel) vc 1 0)) (said i64 (c_marked vc (c_sel present-mark-name))))
      (c_mark vc (c_sel present-mark-name) was 1)
      (if (or (= said untouched) (= said (c_class present-came-name)) (!= (call-leaf send vc (c_sel tk-presenting-vc)) 0)) (return ok))
      (return 0))))

;; Flush through the hook, else consume the host's queue of deep links.
(def- tk-flush-input ((self i64) (cmd i64)) -> i64
  (let ((keep i64 (c_retain self))) (call-leaf tk-flush-held self) (c_release keep) (return 0)))
(def- tk-flush-held ((self i64)) -> i64
  (let ((block i64 (call-leaf send self (c_sel tk-flush-property))))
    (if (!= block 0)
      (let ((keep i64 (call-leaf tk-copy-block block)))
        (if (= keep 0) (return 0))
        (call-leaf tk-invoke0 keep)
        (return (call-leaf tk-drop-block keep)))))
  (let ((h i64 (call-leaf tk-host self)))
    (while (and (!= h 0) (u> (call-leaf tk-u32 (tk_pending_links h)) 0))
      (if (!= (call-leaf tk-i32 (e_drain_link h 0)) 0) (break))
      (call-leaf send self (c_sel tk-dispatch))
      (set! h (call-leaf tk-host self))))
  (return 0))

;; Compare the whole committed frame, not just its epoch. A new turn can keep the epoch.
(def- tk-frame-stamp ((h i64)) -> i64
  (if (= h 0) (return 0))
  (return (bit-or (shl (call-leaf tk-view-epoch h) 32) (call-leaf tk-u32 (e_frame_seq h)))))
(def- tk-match-top ((top i64) (sid i64) (depth i64)) -> i64
  (return (if (or (= top 0) (and (= (shr top 4) sid) (= (bit-and top 15) (+ depth 1)))) 1 0)))

;; True while origin ctx may still pop: the same frame, overlay and instance as at the start, and an epoch that fits. hosted is the
;; host's top tag at the start. A request that began on a host stack never falls back to the app's own, whose epoch is the committed
;; one, because the presentation epoch of an empty stack is 0. Tag 2 is screen 0 at depth 1, so only tag 0 is an empty stack.
(def- tk-live ((self i64) (ctx i64) (sender i64) (over i64) (hosted i64) (at0 i64)) -> i64
  (if (or (= ctx 0) (= (call-leaf tk-host self) 0)) (return 0))
  (let* ((top i64 (call-leaf tk-top self)) (ep i64 (call-leaf context-word ctx 2))
         (expected i64 (if (or (!= hosted 0) (!= top 0)) (call-leaf tk-pe self) (shr at0 32))))
    (if (or (= ep 0) (!= ep expected)
            (!= over (call-leaf send self (c_sel tk-top-overlay))) (!= at0 (call-leaf tk-frame-stamp (call-leaf tk-host self)))
            (!= (call-leaf context-word ctx 3) (call-leaf tk-instance self))
            (= (call-leaf tk-match-top top (call-leaf context-word ctx 0) (call-leaf context-word ctx 1)) 0)) (return 0))
    (if (= (call-leaf tk-kind sender (c_class tk-UIView)) 0)
      (return (if (or (= sender 0) (= sender (call-leaf send self (c_sel tk-top-sheet)))) 1 0)))
    (let* ((own i64 (call-leaf context-hold ctx))
           (sv i64 (if (= over 0) (call-leaf send (call-leaf send self (c_sel tk-top-sheet)) (c_sel tk-view)) over))
           (ok i64 (if (and (!= own 0) (or (= sv 0) (= sv own)) (!= (call-leaf send sender (c_sel tk-view-window)) 0)
                            (= (call-leaf tk-bool (call-leaf send-1 sender (c_sel tk-descendant) own)) 1)) 1 0)))
      (c_release own)
      (return ok))))
(def- tk-provider-result ((self i64) (sid i64)) -> i64
  (let ((b i64 (call-leaf send self (c_sel tk-provider-property))))
    (if (= b 0) (return 0))
    (let ((keep i64 (call-leaf tk-copy-block b)))
      (if (= keep 0) (return -1))
      (let ((answer i64 (call-leaf tk-u32 (call-leaf tk-invoke0 keep))))
        (call-leaf tk-drop-block keep)
        (return (if (= answer sid) 1 -1))))))
;; The caller holds all four. The host is asked for again behind each hook.
(def- tk-pop-checked ((self i64) (ctx i64) (sender i64) (over i64)) -> i64
  (let ((stamp i64 (call-leaf tk-frame-stamp (call-leaf tk-host self))) (hosted i64 (call-leaf tk-top self)))
    (if (= (call-leaf tk-live self ctx sender over hosted stamp) 0) (return 0))
    (call-leaf send self (c_sel tk-flush-input-sel))
    (if (= (call-leaf tk-live self ctx sender over hosted stamp) 0) (return 0))
    (let* ((sid i64 (call-leaf context-word ctx 0)) (provider i64 (call-leaf tk-provider-result self sid)))
      (if (or (< provider 0) (= (call-leaf tk-live self ctx sender over hosted stamp) 0)
              (and (= (call-leaf tk-top self) 0) (or (= provider 0) (= sid 0)))) (return 0))
      (if (!= (call-leaf tk-i32 (e_send_dismiss (call-leaf tk-host self) (shr stamp 32) (call-leaf context-word ctx 1) 0)) 0) (return 0))
      (call-leaf send self (c_sel tk-dispatch))
      (return 1))))
(def- tk-pop-origin ((self i64) (cmd i64) (tag i64) (sender i64)) -> i64
  (let ((ctx i64 (c_retain (call-leaf tk-tag-context tag))))
    (if (= ctx 0) (return 0))
    (let* ((keep i64 (c_retain self)) (origin i64 (c_retain sender)) (over i64 (c_retain (call-leaf send self (c_sel tk-top-overlay))))
           (ok i64 (call-leaf tk-pop-checked self ctx origin over)))
      (c_release over) (c_release origin) (c_release ctx) (c_release keep)
      (return ok))))

;; App-owned views inherit the nearest tag, including a tag on the sender itself.
(def- tk-find-origin ((self i64) (cmd i64) (v i64)) -> i64
  (while (!= v 0)
    (let ((tag i64 (call-leaf tk-marked-tag v))) (if (!= tag 0) (return tag)))
    (set! v (call-leaf send v (c_sel tk-view-parent))))
  (return 0))
(def- tk-attempt-dismiss ((self i64) (cmd i64) (pc i64)) -> i64
  (let* ((keep i64 (c_retain self)) (view i64 (c_retain (call-leaf send (call-leaf send pc (c_sel tk-presented-vc)) (c_sel tk-view))))
         (tag i64 (call-leaf send-1 self (c_sel tk-find-origin-sel) view)) (popped i64 (call-leaf send-2 self (c_sel tk-pop-sel) tag view)))
    (c_release view) (c_release keep)
    (return popped)))
(def- tk-dismiss-view ((self i64) (cmd i64) (sender i64)) -> i64
  (let* ((keep i64 (c_retain self)) (from i64 (c_retain sender)) (popped i64 (call-leaf tk-dismiss-held self sender)))
    (c_release from) (c_release keep)
    (return popped)))
(def- tk-dismiss-held ((self i64) (sender i64)) -> i64
  (let ((top i64 (call-leaf tk-top self)))
    (if (or (= (call-leaf tk-kind sender (c_class tk-UIView)) 0) (and (!= top 0) (!= (call-leaf send sender (c_sel tk-view-tag)) top))) (return 0))
    (let ((tag i64 (if (= top 0) (call-leaf send-1 self (c_sel tk-find-origin-sel) sender) (call-leaf send self (c_sel tk-sync-sel)))))
      (return (call-leaf send-2 self (c_sel tk-pop-sel) tag sender)))))
(def- tk-request-with-token ((self i64) (sid i64) (d i64) (ep i64) (inst i64) (sheet i64)) -> i64
  (let* ((tag i64 (call-leaf tk-tag-new sid d ep 0 inst)) (popped i64 (call-leaf send-2 self (c_sel tk-pop-sel) tag sheet)))
    (c_release tag)
    (return popped)))
(def- tk-request3 ((self i64) (cmd i64) (sid i64) (d i64) (ep i64)) -> i64
  (let* ((keep i64 (c_retain self)) (popped i64 (call-leaf tk-request-with-token self sid d ep (call-leaf tk-instance self) 0)))
    (c_release keep)
    (return popped)))
(def- tk-request2 ((self i64) (cmd i64) (sid i64) (d i64)) -> i64
  (let* ((keep i64 (c_retain self))
         (popped i64 (call-leaf send-3 self (c_sel tk-pop3-sel) (call-leaf tk-u32 sid) (call-leaf tk-u32 d)
                       (if (= (call-leaf tk-top self) 0) (call-leaf tk-view-epoch (call-leaf tk-host self)) (call-leaf tk-pe self)))))
    (c_release keep)
    (return popped)))
(def- tk-dismiss-sheet ((self i64) (cmd i64) (sheet i64) (inst i64) (ep i64) (d i64)) -> i64
  (let* ((keep i64 (c_retain self)) (popped i64 (call-leaf tk-sheet-held self sheet inst ep d)))
    (c_release keep)
    (return popped)))
(def- tk-sheet-held ((self i64) (sheet i64) (inst i64) (ep i64) (d i64)) -> i64
  (let ((top i64 (call-leaf tk-top self)) (e i64 (call-leaf tk-u32 ep)) (depth i64 (call-leaf tk-u32 d)))
    (if (or (= sheet 0) (!= sheet (call-leaf send self (c_sel tk-top-sheet))) (!= (call-leaf send self (c_sel tk-top-overlay)) 0)
            (= top 0) (!= (bit-and top 15) (+ depth 1)) (!= inst (call-leaf tk-instance self)) (!= e (call-leaf tk-pe self)))
      (return 0))
    (return (call-leaf tk-request-with-token self (shr top 4) depth e inst sheet))))
