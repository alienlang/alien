;;; ext/touch/ios/host/host_effects.als -- Effects: delivery, receipts and the standard services.
;;;
;;; - A committed batch is copied and acknowledged before any of it runs, so the next turn can commit. The first batch runs at once. One
;;;   that arrives while another runs or waits goes to the main queue: batches start in order and never inside each other.
;;; - Each effect but a haptic one gets one context, which is its receipt: who waits, the code epoch and the answer. It is made before
;;;   the app's handler runs, so an answer needs no memory. The first answer from any thread claims it, and the main thread sends it.
;;; - The app's handler runs through c_try_effect only. One that throws answers AM_ERR_DISPATCH_FAILED.
;;; - Words of the context: 0 event kind, 1 effect, 2 code epoch, 3 status, 4 byte length, 5 event flags, 6 retries left.
;;;   Object 0 is detail until first delivery; object 1 is the bounded UTF-8 snapshot used for retries.

(const-cstr effect-empty "")
(const-cstr effect-unknown-text "unregistered service")
(const-cstr effect-threw-text "effect handler threw")
(const-cstr effect-clipboard "native.clipboard")
(const-cstr effect-open-url "native.open_url")
(const-cstr effect-share "native.share")
(const-cstr effect-bad-clipboard "invalid clipboard payload")
(const-cstr effect-bad-open "invalid url payload")
(const-cstr effect-bad-share "invalid share payload")
(const-cstr effect-bad-url "bad url")
;; Constant i as a new string.
(def- effect-text ((i i64)) -> i64
  (return (cond ((= i 0) (c_string 0 effect-empty 134217984))
                ((= i 1) (c_string 0 effect-unknown-text 134217984))
                ((= i 2) (c_string 0 effect-threw-text 134217984))
                ((= i 3) (c_string 0 effect-clipboard 134217984))
                ((= i 4) (c_string 0 effect-open-url 134217984))
                ((= i 5) (c_string 0 effect-share 134217984))
                ((= i 6) (c_string 0 effect-bad-clipboard 134217984))
                ((= i 7) (c_string 0 effect-bad-open 134217984))
                ((= i 8) (c_string 0 effect-bad-share 134217984))
                (t (c_string 0 effect-bad-url 134217984)))))

;; ---- Receipts ----

;; Tells the controller, and so a subclass, that a turn may have committed effects. The caller holds the controller.
(def- effect-flush ((s (ptr Host))) -> i64
  (return (call-leaf send (field-get Host controller s) (field-get Host dispatch_committed_effects s))))
(def- effect-calls ((h (ptr Host))) -> (ptr EffectsCalls mut) (return (call-leaf to-effects-calls (field-get Host effects_calls h))))

;; The context of an effect at +1, 0 without memory.
(def- effect-receipt ((s (ptr Host)) (kind i64) (id i64) (epoch i64)) -> i64
  (let ((c i64 (call-leaf context-new s)))
    (call-leaf context-put c 0 kind) (call-leaf context-put c 1 id) (call-leaf context-put c 2 epoch) (call-leaf context-put c 6 3)
    (return c)))
;; 1 for the first caller on any thread, else 0.
(def- effect-claim ((c i64)) -> i64
  (let ((d (ptr Context mut) (call-leaf context-data c)))
    (if (ptr-null? d) (return 0))
    (return (call-leaf effect-claim-flag (ptr-field Context cancelled d)))))
(def- effect-claim-flag ((flag (ptr u64 mut))) -> i64 (return (if (= (atomic-cas-u64! flag 0 0 1) 0) 1 0)))
;; Answers an effect once, from any thread. detail is an NSString or 0. It is copied before the answer goes to the main thread, as the app may
;; change it meanwhile. Without memory for that the answer has no detail.
(def- effect-answer ((c i64) (status i64) (detail i64)) -> i64
  (let ((h (ptr Host mut) (call-leaf table)))
    (if (ptr-null? h) (return 0))
    (if (= (call-leaf effect-claim c) 0) (return 0))
    ;; To copy an app's own string runs its code, which may let go of the block that has c.
    (c_retain c)
    (call-leaf context-put c 3 status)
    (let ((text i64 (call-leaf send detail (field-get Host copy h)))) (call-leaf context-keep c 0 text) (c_release text))
    (return (call-leaf main-or-later h c (field-get EffectsCalls deliver (call-leaf effect-calls h))))))
;; The same with a new string, which it releases.
(def- effect-answer-text ((c i64) (status i64) (text i64)) -> i64
  (call-leaf effect-answer c status text) (c_release text) (return 0))

;; One event for the engine, whose status it returns. The plain result of an effect carries text, at most 65,535 bytes of it and never
;; half a character. A timer, and a turn that has to be quarantined, are raw events.
(def- effect-send ((s (ptr Host mut)) (kind i64) (id i64) (epoch i64) (status i64) (data i64) (n i64) (flags i64)) -> i64
  (let ((e i64 (field-get Host engine s)))
    (if (and (= kind 9) (= flags 0))
      (return (e_send_result e id status epoch (call-leaf send data (field-get Host bytes s)) n 0)))
    (local-buf event 64)
    (alloca-fixed hdr (array i64 4)
      (alloca-fixed rec (array i64 10)
        (ptr-put-i64! hdr 0 flags) (ptr-put-i64! hdr 1 (e_view_epoch e)) (ptr-put-i64! hdr 2 (e_frame_seq e)) (ptr-put-i64! hdr 3 1)
        (ptr-put-i64! rec 0 kind) (ptr-put-i64! rec 5 id) (ptr-put-i64! rec 7 epoch)
        (if (!= (l_amev_write event 0 0 hdr rec) 64) (return -1))
        (return (e_step_raw e event 64))))))
(def- on-effect-clamp ((x i64) (y i64) (text (slice u8))) -> i64 (return (l_utf8_clamp text 65535)))
;; Only the first main-queue delivery reads the app's NSString. A busy retry gets exactly the original bytes, even if it was mutable.
(def- effect-snapshot ((s (ptr Host)) (c i64)) -> i64
  (let ((detail i64 (call-leaf context-object c 0)))
    (if (= detail 0) (return 0))
    (let* ((pool i64 (c_pool_push)) (d i64 (call-leaf send-1 detail (field-get Host data_using_encoding s) 4))
           (n i64 (call-leaf with-data s (+ (field-get Host effects_calls s) (offsetof EffectsCalls clamp)) 0 0 d)))
      (if (> n 0) (call-leaf context-keep c 1 d))
      (call-leaf context-put c 4 n)
      (call-leaf context-keep c 0 0)
      (c_pool_pop pool)
      (return 0))))

(def- effect-epoch ((s (ptr Host))) -> i64
  (if (= (field-get Host engine s) 0) (return -1))
  (return (e_code_epoch (e_app (field-get Host engine s)))))
;; Sends the receipt in c. 1 if the engine is in the middle of a turn and a later try is left. A turn that failed is sent again as
;; quarantined, which only retires the waiting effect. Code that has been replaced since gets nothing.
(def- effect-settle ((s (ptr Host mut)) (c i64)) -> i64
  (let ((rc i64 0) (left i64 (call-leaf context-word c 6)) (flags i64 (call-leaf context-word c 5)))
    (while (= (call-leaf effect-epoch s) (call-leaf context-word c 2))
      (set! rc (call-leaf effect-send s (call-leaf context-word c 0) (call-leaf context-word c 1) (call-leaf context-word c 2) (call-leaf context-word c 3)
                 (call-leaf context-object c 1) (call-leaf context-word c 4) flags))
      (if (= rc -21)
        (progn
          (call-leaf context-put c 6 (- left 1)) (call-leaf context-put c 5 flags)
          (return (if (> left 0) 1 0))))
      (if (or (= rc 0) (!= flags 0)) (progn (call-leaf effect-flush s) (return 0)))
      (set! flags 2))
    (return 0)))
;; Main thread: sends the receipt that c is, unless the controller has gone, and releases it. This is work for `later`.
(def- on-effect-deliver ((c i64)) -> i64
  (let* ((controller i64 (call-leaf context-hold c)) (s (ptr Host mut) (call-leaf state-of controller)) (again i64 0))
    (if (not (ptr-null? s))
      (progn
        (call-leaf effect-snapshot s c)
        (set! again (call-leaf effect-settle s c))
        ;; The state outlives the turn because the controller is held.
        (if (= again 1) (call-leaf later s c 0 (field-get EffectsCalls deliver (call-leaf effect-calls s))))))
    (if (= again 0)
      (progn (call-leaf context-keep c 0 0) (call-leaf context-keep c 1 0)))
    (call-leaf let-go controller)
    (if (= again 0) (c_release c))
    (return 0)))

;; ---- A batch ----

;; A timer, or the refusal of an HTTP or storage request, whose id the app waits for all the same. Without memory a timer ends early.
(def- effect-later ((s (ptr Host mut)) (kind i64) (id i64) (epoch i64) (status i64) (ms i64)) -> i64
  (let ((c i64 (call-leaf effect-receipt s kind id epoch)))
    (if (= c 0)
      (progn (call-leaf effect-send s kind id epoch -7 0 0 0) (return (call-leaf effect-flush s))))
    (call-leaf context-put c 3 status)
    (return (call-leaf later s c ms (field-get EffectsCalls deliver (call-leaf effect-calls s))))))
;; Haptic style 0 light, 1 medium, 2 heavy, 3 selection.
(def- effect-haptic ((s (ptr Host)) (style i64)) -> i64
  (let ((g i64 0))
    (if (= style 3)
      (progn
        (set! g (call-leaf send (field-get Host class_uiselection_feedback_generator s) (field-get Host new s)))
        (call-leaf send g (field-get Host selection_changed s)))
      (progn
        (set! g (call-leaf send-1 (call-leaf send (field-get Host class_uiimpact_feedback_generator s) (field-get Host alloc s)) (field-get Host init_with_style s) style))
        (call-leaf send g (field-get Host impact_occurred s))))
    (c_release g)
    (return 0)))

;; Runs the app's handler for a service. The handler is held, since it can register another in its own place.
(def- effect-native ((s (ptr Host mut)) (id i64) (epoch i64) (service (slice u8)) (body (slice u8))) -> i64
  (let ((c i64 (call-leaf effect-receipt s 9 id epoch)))
    (if (= c 0)
      (progn (call-leaf effect-send s 9 id epoch -7 0 0 0) (return (call-leaf effect-flush s))))
    (let* ((name i64 (call-leaf string-of s service)) (text i64 (call-leaf string-of s body))
           (handler0 i64 (if (= name 0) 0 (c_retain (call-leaf send-1 (field-get Host effect_handlers s) (field-get Host object_for_key s) name))))
           (done i64 (if (= handler0 0) 0 (call-leaf block-new s (call-leaf call-word (field-get Host effects_calls s) (offsetof EffectsCalls complete)) c))))
      (cond
        ((or (= name 0) (= text 0)) (call-leaf effect-answer c -7 0))
        ((= handler0 0) (call-leaf effect-answer-text c -25 (call-leaf effect-text 1)))
        ((= done 0) (call-leaf effect-answer c -7 0))
        ((= (c_try_effect handler0 id name text done) 0) (call-leaf effect-answer-text c -26 (call-leaf effect-text 2))))
      (c_block_release done) (c_release handler0) (c_release text) (c_release name) (c_release c)
      (return 0))))
;; The block that a handler calls with its status and detail.
(def- on-effect-complete ((b i64) (status i64) (detail i64)) -> i64
  (return (call-leaf effect-answer (call-leaf block-context b) (sar (shl status 32) 32) detail)))

;; Runs the effects of a batch in order. New code ends the rest: its effects belong to the old app. Kinds that this host does not know
;; are passed over, and a torn record ends the batch.
(def- on-effect-batch ((s0 i64) (y i64) (b (slice u8))) -> i64
  (let ((s (ptr Host mut) (call-leaf to-host s0)) (kind i64 0))
    (alloca-fixed cur (array i64 7)
      (while (>= kind 0)
        (set! kind (l_amef_next b cur))
        (if (> kind 0)
          (let ((id i64 (ptr-load-i64 cur 1)) (at0 i64 (ptr-load-i64 cur 2)) (a i64 (ptr-load-i64 cur 3)) (n i64 (ptr-load-i64 cur 4))
                (epoch i64 (ptr-load-i64 cur 6)))
            (if (!= epoch (call-leaf effect-epoch s)) (return 0))
            (cond
              ((= kind 1)
                (progn
                  (slice-sub service b at0 a)
                  (slice-sub body b (+ (+ at0 a) 1) (- (- n a) 1))
                  (call-leaf effect-native s id epoch service body)))
              ((= kind 2) (call-leaf effect-later s 8 id epoch 0 a))
              ((= kind 3) (call-leaf effect-haptic s a))
              (t (call-leaf effect-later s 9 id epoch -25 0))))))
      (return 0))))
;; Runs a batch that has been counted, and holds the controller meanwhile.
(def- effect-run ((s (ptr Host mut)) (data i64)) -> i64
  (let ((c i64 (call-leaf host-hold s)))
    (call-leaf with-data s (+ (field-get Host effects_calls s) (offsetof EffectsCalls batch)) (ptr-addr s) 0 data)
    (field-put! Host effect_batches s (- (field-get Host effect_batches s) 1))
    (return (call-leaf let-go c))))
(def- on-effect-turn ((c i64)) -> i64
  (let* ((controller i64 (call-leaf context-hold c)) (s (ptr Host mut) (call-leaf state-of controller)))
    (if (not (ptr-null? s)) (call-leaf effect-run s (call-leaf context-object c 0)))
    (call-leaf let-go controller)
    (c_release c)
    (return 0)))

;; Takes the batch of the last commit, if there is one. Without memory it stays with the engine for the next call.
(def- on-dispatch ((self i64) (cmd i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (or (ptr-null? s) (= (field-get Host controller s) 0)) (return 0))
    (alloca-fixed at0 (array i64 1)
      (alloca-fixed size (array u32 1)
        (if (!= (e_read_effects (field-get Host engine s) at0 size) 0) (return 0))
        (let ((p i64 (ptr-load-i64 at0 0)) (n i64 (ptr-load-u32 size 0)))
          (if (or (= p 0) (= n 0)) (return 0))
          (let* ((c i64 (call-leaf host-hold s)) (pool i64 (c_pool_push)) (rc i64 (call-leaf effect-copy-batch s p n)))
            (c_pool_pop pool)
            (call-leaf let-go c)
            (return rc)))))))
;; The synchronous copy dies with the pool; a queued batch owns its only copy until it runs or loses its controller.
(def- effect-copy-batch ((s (ptr Host mut)) (p i64) (n i64)) -> i64
  (let* ((waits i64 (field-get Host effect_batches s)) (c i64 (if (= waits 0) 0 (call-leaf context-new s)))
         (data i64 (call-leaf send-2 (field-get Host class_nsdata s) (field-get Host data_with_bytes_length s) p n)))
    (if (or (= data 0) (and (!= waits 0) (= c 0))) (progn (c_release c) (return 0)))
    (if (or (!= (e_ack_effects (field-get Host engine s)) 0) (<= n 16)) (progn (c_release c) (return 0)))
    (field-put! Host effect_batches s (+ waits 1))
    (if (= waits 0) (return (call-leaf effect-run s data)))
    (call-leaf context-keep c 0 data)
    (return (call-leaf later s c 0 (field-get EffectsCalls turn (call-leaf effect-calls s))))))

;; ---- Services of the app and the standard ones ----

(def- on-register-service ((self i64) (cmd i64) (service i64) (handler0 i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (or (ptr-null? s) (= handler0 0)) (return 0))
    (let ((c i64 (call-leaf host-hold s)))
      (if (!= (call-leaf send service (field-get Host length s)) 0)
        (let ((kept i64 (c_block_retain handler0)))
          (if (!= kept 0) (call-leaf send-2 (field-get Host effect_handlers s) (field-get Host set_object_for_key s) kept service))
          (c_block_release kept)))
      (return (call-leaf let-go c)))))

;; One block serves the clipboard, links and sharing. It is registered through the message, which a subclass may override.
(def- on-standard ((self i64) (cmd i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of self)))
    (if (ptr-null? s) (return 0))
    (let* ((c i64 (call-leaf context-new s)) (hold i64 (call-leaf host-hold s))
           (b i64 (call-leaf block-new s (call-leaf call-word (field-get Host effects_calls s) (offsetof EffectsCalls service)) c)))
      (c_release c)
      (call-leaf effect-register self (call-leaf effect-text 3) b)
      (call-leaf effect-register self (call-leaf effect-text 4) b)
      (call-leaf effect-register self (call-leaf effect-text 5) b)
      (c_block_release b)
      (return (call-leaf let-go hold)))))
(def- effect-register ((self i64) (name i64) (b i64)) -> i64
  (let ((h (ptr Host mut) (call-leaf table)))
    (if (not (or (ptr-null? h) (= name 0) (= b 0)))
      (call-leaf send-2 self (field-get Host register_native_effect_service_handler h) name b))
    (c_release name)
    (return 0)))

;; The completion block that a handler got, as its caller sees it.
(struct-layout DoneBlock (isa i64) (flags i64) (invoke (c-fn ((b i64) (status i64) (detail i64)) -> i64)))
(def- to-done ((p c-ptr)) -> (ptr DoneBlock) (return (ptr-cast p (ptr DoneBlock))))
;; Calls it with a new string, which this releases.
(def- effect-done ((done i64) (status i64) (text i64)) -> i64
  (if (!= done 0) (call-fn-ptr (field-get DoneBlock invoke (call-leaf to-done done)) done status text))
  (c_release text)
  (return 0))

;; 1 the clipboard, 2 a link, 0 sharing.
(def- effect-service-of ((h (ptr Host)) (service i64)) -> i64
  (let* ((a i64 (call-leaf effect-text 3)) (b i64 (call-leaf effect-text 4))
         (is-a i64 (bit-and (call-leaf send-1 service (field-get Host is_equal_to_string h) a) 255))
         (is-b i64 (bit-and (call-leaf send-1 service (field-get Host is_equal_to_string h) b) 255)))
    (c_release a) (c_release b)
    (return (cond ((!= is-a 0) 1) ((!= is-b 0) 2) (t 0)))))

;; What am_nsv_parse writes: title, text and URL of at most 120, 7,800 and 2,048 bytes, a scratch key, then the three lengths and a mask
;; (2 text, 4 URL). It is too large for a stack frame that app code runs on.
(struct-layout ServiceArgs (title (array u8 124)) (text (array u8 7808)) (url (array u8 2056)) (scratch (array u8 36)) (title_n i64) (text_n i64)
  (url_n i64) (mask i64))
(def- to-service-args ((p c-ptr)) -> (ptr ServiceArgs) (return (ptr-cast p (ptr ServiceArgs))))
;; Clear decoded text, URL and parser scratch before returning the buffer to the allocator. Atomic stores cannot be elided.
(def- effect-wipe ((raw c-ptr)) -> i64
  (let ((i i64 0) (p (ptr u64 mut) (ptr-cast raw (ptr u64 mut))))
    (while (< i (/ (sizeof ServiceArgs) 8))
      (atomic-store-rel-u64! p i 0)
      (set! i (+ i 1))))
  (return 0))
;; An NSString at +1 of n bytes at p that the parser has checked.
(def- effect-string ((h (ptr Host)) (p i64) (n i64)) -> i64
  (return (call-leaf send-3 (call-leaf send (field-get Host class_nsstring h) (field-get Host alloc h)) (field-get Host init_with_bytes_length_encoding h) p n 4)))

;; The block of all three services: the effect's id, the service, its JSON and the completion block.
(def- on-effect-service ((b i64) (id i64) (service i64) (body i64) (done i64)) -> i64
  (let ((h (ptr Host mut) (call-leaf table))
        (m i64 (c_calloc 1 (sizeof ServiceArgs))))
    (if (or (ptr-null? h) (= m 0)) (progn (c_free m) (return (call-leaf effect-done done -7 (call-leaf effect-text 0)))))
    (let* ((pool i64 (c_pool_push)) (which i64 (call-leaf effect-service-of h service))
           (utf8 i64 (field-get Host data_using_encoding h))
           (name i64 (call-leaf send-1 service utf8 4))
           (json i64 (call-leaf send-1 body utf8 4))
           (rc i64 (l_nsv_parse (call-leaf send name (field-get Host bytes h)) (call-leaf send name (field-get Host length h))
                     (call-leaf send json (field-get Host bytes h)) (call-leaf send json (field-get Host length h)) m 124
                     (+ m (offsetof ServiceArgs text)) 7808 (+ m (offsetof ServiceArgs url)) 2056 (+ m (offsetof ServiceArgs scratch)) 32
                     (+ m (offsetof ServiceArgs title_n)))))
      (cond
        ((!= rc 0)
         (call-leaf effect-done
           done
           -26
           (call-leaf effect-text
             (cond
               ((= which 1) 6)
               ((= which 2) 7)
               (t 8)))))
        (t (call-leaf effect-serve h which m (call-leaf block-context b) done)))
      (call-leaf effect-wipe m)
      (c_free m)
      (c_pool_pop pool)
      (return 0))))
;; Serves checked arguments at address m.
(def- effect-serve ((h (ptr Host)) (which i64) (m i64) (c i64) (done i64)) -> i64
  (let* ((args (ptr ServiceArgs) (call-leaf to-service-args m)) (mask i64 (field-get ServiceArgs mask args))
         (text i64 (if (= (bit-and mask 2) 0) 0 (call-leaf effect-string h (+ m (offsetof ServiceArgs text)) (field-get ServiceArgs text_n args))))
         (link i64 (if (= (bit-and mask 4) 0) 0 (call-leaf effect-string h (+ m (offsetof ServiceArgs url)) (field-get ServiceArgs url_n args))))
         (url i64 (if (= link 0) 0 (call-leaf send-1 (field-get Host class_nsurl h) (field-get Host urlwith_string h) link))))
    (cond
      ((and (!= (bit-and mask 2) 0) (= text 0)) (call-leaf effect-done done -7 0))
      ((and (!= (bit-and mask 4) 0) (= link 0)) (call-leaf effect-done done -7 0))
      ((= which 1)
        (progn
          (call-leaf send-1 (call-leaf send (field-get Host class_uipasteboard h) (field-get Host general_pasteboard h)) (field-get Host set_string h) text)
          (call-leaf effect-done done 0 (call-leaf effect-text 0))))
      ((and (= which 2) (= url 0)) (call-leaf effect-done done -26 (call-leaf effect-text 9)))
      ((= which 2) (call-leaf effect-open h url done))
      (t (call-leaf effect-share-items h text url c done)))
    (c_release text) (c_release link)
    (return 0)))
;; A block at +1 with function invoke that answers done later. 0 without memory. It keeps a copy of done.
(def- effect-reply ((h (ptr Host)) (invoke i64) (done i64)) -> i64
  (let ((c i64 (c_instance (field-get Host context_class h) (sizeof Context))) (kept i64 (c_block_retain done)) (b i64 0))
    (if (= kept 0) (progn (c_release c) (return 0)))
    (call-leaf context-keep c 0 kept)
    (set! b (call-leaf block-new h invoke c))
    (c_block_release kept) (c_release c)
    (return b)))
(def- effect-open ((h (ptr Host)) (url i64) (done i64)) -> i64
  (let ((b i64 (call-leaf effect-reply h (call-leaf call-word (field-get Host effects_calls h) (offsetof EffectsCalls opened)) done)))
    (if (= b 0) (return (call-leaf effect-done done -7 (call-leaf effect-text 0))))
    (call-leaf send-3 (call-leaf send (field-get Host class_uiapplication h) (field-get Host shared_application h))
      (field-get Host open_url_options_completion_handler h) url (call-leaf send (field-get Host class_nsdictionary h) (field-get Host dictionary h)) b)
    (c_block_release b)
    (return 0)))
(def- on-effect-opened ((b i64) (ok i64)) -> i64
  (return (call-leaf effect-done (call-leaf context-object (call-leaf block-context b) 0) (if (= (bit-and ok 255) 0) -31 0) (call-leaf effect-text 0))))
;; ---- Shares, of the opt-in Kit too ----

;; UIKit shows a share sheet in a later turn. Until then nothing of UIKit tells that one waits, and it refuses a second one without a word,
;; and without letting go of it. It never calls the completion of a sheet that it does not show, or that its presenter takes down. So the
;; window has a mark while a share is open, and a share whose completion UIKit drops gets its answer then. Measured on iOS 26.2.

(const-cstr share-mark-name "alienTouchShare")
;; 1 while a share in this window has no answer yet.
(def- share-waits ((window i64)) -> i64
  (let* ((c i64 (call-leaf context-hold (c_marked window (c_sel share-mark-name)))) (d (ptr Context mut) (call-leaf context-data c))
         (waits i64 (if (ptr-null? d) 0 (if (= (call-leaf flag-get (ptr-field Context cancelled d)) 2) 1 0))))
    (c_release c)
    (return waits)))
;; Opens the share of context c, whose object 0 is the block to answer. late is the address of on-share-late. The mark refers to c weakly:
;; only the completion block keeps it. 0 without memory or a window.
(def- share-note ((h (ptr Host)) (window i64) (c i64) (late i64)) -> i64
  (let* ((mark i64 (if (= window 0) 0 (c_instance (field-get Host context_class h) (sizeof Context)))) (d (ptr Context mut) (call-leaf context-data mark)))
    (if (or (ptr-null? d) (= c 0)) (progn (c_release mark) (return 0)))
    (c_init_weak (ptr-field Context weak_controller d) c)
    (c_mark window (c_sel share-mark-name) mark 1)
    (c_release mark)
    (call-leaf context-put c 0 late) (call-leaf context-put c 1 (field-get Host main_queue h))
    (let ((s (ptr Context mut) (call-leaf context-data c))) (call-leaf share-open (ptr-field Context cancelled s)))
    (return 1)))
(def- share-open ((flag (ptr u64 mut))) -> i64 (atomic-store-rel-u64! flag 0 2) (return 0))
;; Closes it: 1 for the caller that has to answer.
(def- share-close ((c i64)) -> i64
  (let ((d (ptr Context mut) (call-leaf context-data c))) (if (ptr-null? d) (return 0)) (return (call-leaf owed-end (ptr-field Context cancelled d)))))
;; Work for the main queue: the sheet has gone, and nobody shared.
(def- on-share-late ((done i64)) -> i64 (call-leaf effect-done done -30 (c_string 0 effect-empty 134217984)) (c_block_release done) (return 0))
;; The completion of the sheet, which has gone by then: the app's code for the answer may share again.
(def- on-effect-shared ((b i64) (activity i64) (completed i64) (items i64) (failure i64)) -> i64
  (let ((c i64 (call-leaf block-context b)))
    (if (= (call-leaf share-close c) 0) (return 0))
    (return (call-leaf effect-done (call-leaf context-object c 0) (if (= (bit-and completed 255) 0) -30 0) (c_string 0 effect-empty 134217984)))))
;; Shares through the controller that c refers to. A sheet that does not come up gets its answer here: UIKit would never call its completion.
(def- effect-share-items ((h (ptr Host)) (text i64) (url i64) (c i64) (done i64)) -> i64
  (let* ((controller i64 (call-leaf context-hold c)) (rc i64 (call-leaf effect-share-held h text url controller done)))
    (if (!= rc 0) (call-leaf effect-done done rc (call-leaf effect-text 0)))
    (return (call-leaf let-go controller))))
;; Presents the share sheet on top of what the controller shows: 0 if done comes later, -7 without memory, and -31 if the controller has
;; gone or UIKit does not take the sheet. On an iPad it points at the middle of the presenter's view, without an arrow.
(def- effect-share-held ((h (ptr Host)) (text i64) (url i64) (controller i64) (done i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf state-of controller)))
    (if (ptr-null? s) (return -31))
    (let* ((b i64 (call-leaf effect-reply h (call-leaf call-word (field-get Host effects_calls h) (offsetof EffectsCalls shared)) done)) (items i64 (call-leaf send (field-get Host class_nsmutable_array h) (field-get Host new h)))
           (sheet i64 (if (= items 0) 0 (call-leaf send (field-get Host class_uiactivity_view_controller h) (field-get Host alloc h)))) (rc i64 -7))
      (if (!= sheet 0)
        (progn
          (if (!= text 0) (call-leaf send-1 items (field-get Host add_object h) text))
          (if (!= url 0) (call-leaf send-1 items (field-get Host add_object h) url))
          (set! sheet (call-leaf send-2 sheet (field-get Host init_with_activity_items_application_activities h) items 0))))
      (if (!= sheet 0)
        (progn
          (call-leaf send-1 sheet (field-get Host set_completion_with_items_handler h) b)
          (set! rc (call-leaf effect-present s sheet (call-leaf block-context b)))))
      (c_release sheet) (c_release items) (c_block_release b)
      (return rc))))
(const-cstr effect-leaving "isBeingDismissed")
(const-cstr effect-coming "isBeingPresented")
;; UIKit takes a share sheet in a later turn and only logs that it can't, so the presenter has to tell before: what leaves can't present, but
;; the controller below it can. One that still comes would delay the share, so it counts as one that can't. 0 for none, else at +1.
(def- effect-presenter ((s (ptr Host))) -> i64
  (let ((up i64 (call-leaf pres-presenter s)))
    (while (!= (bit-and (call-leaf send up (c_sel effect-leaving)) 255) 0)
      (let ((below i64 (c_retain (call-leaf send up (field-get Host presenting_view_controller s))))) (c_release up) (set! up below)))
    (if (or (!= (bit-and (call-leaf send up (c_sel effect-coming)) 255) 0) (= (call-leaf effect-window s up) 0) (= (call-leaf share-waits (call-leaf effect-window s up)) 1))
      (progn (c_release up) (return 0)))
    (return up)))
(def- effect-window ((s (ptr Host)) (vc i64)) -> i64
  (return (call-leaf send (call-leaf send vc (field-get Host view_if_loaded s)) (field-get Host window s))))
;; Presents the sheet of the share with context c: 0 if its completion or its end answers, else -31, or -7 without memory.
(def- effect-present ((s (ptr Host mut)) (sheet i64) (c i64)) -> i64
  (let ((presenter i64 (call-leaf effect-presenter s)) (popover i64 (call-leaf send sheet (field-get Host popover_presentation_controller s))) (rc i64 -7))
    (if (= presenter 0) (return -31))
    (if (!= popover 0) (call-leaf effect-anchor s popover (call-leaf send presenter (field-get Host view s))))
    (if (= (call-leaf share-note s (call-leaf effect-window s presenter) c (call-leaf call-word (field-get Host effects_calls s) (offsetof EffectsCalls late))) 1)
      (set! rc (if (and (= (bit-and (c_try_present presenter sheet 1 0) 255) 0) (= (call-leaf share-close c) 1)) -31 0)))
    (c_release presenter)
    (return rc)))
(def- effect-anchor ((s (ptr Host mut)) (popover i64) (root i64)) -> i64
  (if (= root 0) (return 0))
  (call-leaf send-1 popover (field-get Host set_source_view s) root)
  (alloca-fixed r (array f64 4)
    (call-leaf bounds s root r)
    (call-leaf send-f4 popover (field-get Host set_source_rect s) (f64+ (ptr-load-f64 r 0) (f64/ (ptr-load-f64 r 2) 2.0))
      (f64+ (ptr-load-f64 r 1) (f64/ (ptr-load-f64 r 3) 2.0)) 1.0 1.0))
  (call-leaf send-1 popover (field-get Host set_permitted_arrow_directions s) 0)
  (return 0))

;; ---- Methods ----

(const-cstr effects-methods "dispatchCommittedEffects v@: registerNativeEffectService:handler: v@:@@? registerStandardNativeEffects v@: ")
(struct-layout EffectsCalls
  (dispatch (c-fn ((self i64) (cmd i64)) -> i64))
  (register_service (c-fn ((self i64) (cmd i64) (service i64) (handler0 i64)) -> i64))
  (standard (c-fn ((self i64) (cmd i64)) -> i64))
  ;; Work for the main queue, leaves for with-data, and the functions of our blocks.
  (deliver (c-fn ((c i64)) -> i64)) (turn (c-fn ((c i64)) -> i64))
  (batch (c-fn ((x i64) (y i64) (b (slice u8))) -> i64)) (clamp (c-fn ((x i64) (y i64) (b (slice u8))) -> i64))
  (complete (c-fn ((b i64) (status i64) (detail i64)) -> i64)) (service (c-fn ((b i64) (id i64) (service i64) (body i64) (done i64)) -> i64))
  (late (c-fn ((done i64)) -> i64)) (opened (c-fn ((b i64) (ok i64)) -> i64)) (shared (c-fn ((b i64) (activity i64) (completed i64) (items i64) (failure i64)) -> i64)))
(def- to-effects-calls ((p c-ptr)) -> (ptr EffectsCalls mut) (return (ptr-cast p (ptr EffectsCalls mut))))
;; Adds the methods to the controller's class. 0, or -1.
(def- host_effects_methods ((m (ptr Host mut))) -> i64
  (let ((p i64 (c_calloc 1 (sizeof EffectsCalls))))
    (if (= p 0) (return -1))
    (field-put! Host effects_calls m p)
    (let ((t0 (ptr EffectsCalls mut) (call-leaf to-effects-calls p)))
      (field-put! EffectsCalls dispatch t0 (leaf-addr on-dispatch)) (field-put! EffectsCalls register_service t0 (leaf-addr on-register-service))
      (field-put! EffectsCalls standard t0 (leaf-addr on-standard)) (field-put! EffectsCalls deliver t0 (leaf-addr on-effect-deliver))
      (field-put! EffectsCalls turn t0 (leaf-addr on-effect-turn)) (field-put! EffectsCalls batch t0 (leaf-addr on-effect-batch))
      (field-put! EffectsCalls clamp t0 (leaf-addr on-effect-clamp)) (field-put! EffectsCalls complete t0 (leaf-addr on-effect-complete))
      (field-put! EffectsCalls service t0 (leaf-addr on-effect-service)) (field-put! EffectsCalls opened t0 (leaf-addr on-effect-opened))
      (field-put! EffectsCalls shared t0 (leaf-addr on-effect-shared)) (field-put! EffectsCalls late t0 (leaf-addr on-share-late)))
    (return (call-leaf add-methods (field-get Host controller_class m) (call-leaf to-words p) effects-methods 3))))
