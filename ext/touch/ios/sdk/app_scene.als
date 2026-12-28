;;; UIKit SDK startup, scene ownership and readiness retries.

(const-cstr scene-connect-sel "scene:willConnectToSession:options:")
(const-cstr scene-connect-encoding "v@:@@@")
(const-cstr scene-window "UIWindowScene")
(const-cstr is-kind "isKindOfClass:")
(const-cstr scene-window-init "initWithWindowScene:")
(const-cstr sdk-view-init "initWithPolicyMask:slabConfig:")
(const-cstr sdk-feed "pulse_feed")
(const-cstr sdk-counter "counter")
(const-cstr sdk-no-controller "AlienTouch scene failed: class AMUIKitViewController is not linked into the app")
(const-cstr sdk-no-window "AlienTouch scene failed: class UIWindow is not linked into the app")
(const-cstr sdk-app-error "Objective-C class not created: AMAppDelegate")
(const-cstr sdk-scene-error "Objective-C class not created: AMSceneDelegate")
(const-cstr process-info "NSProcessInfo")
(const-cstr process-get "processInfo")
(const-cstr arguments "arguments")
(const-cstr contains "containsObject:")
(const-cstr bench-arg "--bench-scroll")
(const-cstr smoke-arg "--sim-smoke")
(const-cstr primary-scroll "primaryScrollView")
(const-cstr window-scene "windowScene")
(const-cstr active-state "activationState")
(const-cstr key-window "isKeyWindow")
(const-cstr not-ready "AlienTouch smoke: no committed, scrollable first window")

;; Accept an owned argument string and release it after testing membership.
(def- has-arg ((name i64)) -> i64
  (if (= name 0) (return 0))
  (let* ((info i64 (call-leaf send (c_class process-info) (c_sel process-get)))
         (args i64 (call-leaf send info (c_sel arguments)))
         (r i64 (call-leaf yes (call-leaf send-1 args (c_sel contains) name))))
    (c_release name)
    (return r)))

;; The timer callback address is published once before starting UIKit. Reading it here breaks
;; the static call cycle between a timer and the code that schedules another timer.
(static-i64 sdk-timer-address 0)
(struct-layout SdkMethods (connect (c-fn ((self i64) (cmd i64) (scene i64) (session i64) (options i64)) -> i64))
  (window (c-fn ((self i64) (cmd i64)) -> i64)) (set-window (c-fn ((self i64) (cmd i64) (w i64)) -> i64))
  (tick (c-fn ((ctx i64)) -> i64)))
(struct-layout ReadinessTick (f (c-fn ((ctx i64)) -> i64)))

;; Return the published timer as a typed function pointer for dispatch_after_f.
(def- timer-slot ((p c-ptr)) -> (ptr ReadinessTick mut)
  (return (ptr-cast p (ptr ReadinessTick mut))))

;; Own the scene delegate until the callback runs, and only allocate if the queue and timer exist. 1 if a timer was posted.
(def- retry ((self i64) (left i64)) -> i64
  (let ((q i64 (sdk-queue)) (work i64 (static-get sdk-timer-address)))
    (if (or (= q 0) (= work 0)) (return 0))
    (let ((ctx i64 (c_calloc 1 24)))
      (if (= ctx 0) (return 0))
      (let ((p (ptr i64 mut) (call-leaf to-words ctx)))
        (ptr-put-i64! p 0 (c_retain self))
        (ptr-put-i64! p 1 left)
        (ptr-put-i64! p 2 work)
        (c_after_f (c_time 0 100000000) q ctx (field-get ReadinessTick f (call-leaf timer-slot (+ ctx 16)))))
      (return 1))))

;; Always release the timer's ownership, including a failed or skipped measurement.
(def- tick ((ctx i64)) -> i64
  (if (= ctx 0) (return 0))
  (let* ((p (ptr i64 mut) (call-leaf to-words ctx)) (self i64 (ptr-load-i64 p 0)) (left i64 (ptr-load-i64 p 1)))
    (c_free ctx)
    (call-leaf attempt self left)
    (c_release self)
    (return 0)))

;; Only the key window of an active scene with committed, visible scrollable content can start.
(def- ready ((h (ptr Host mut)) (window i64) (view i64) (host i64)) -> i64
  (if (or (= window 0) (= view 0) (= host 0)) (return 0))
  (let ((scene i64 (call-leaf send window (c_sel window-scene))))
    (if (or (= scene 0) (!= (call-leaf send scene (c_sel active-state)) 0)
            (= (call-leaf yes (call-leaf send window (c_sel key-window))) 0)
            (!= (call-leaf send view (c_sel window-key)) window)
            (= (call-leaf visible-in h view window) 0)
            (= (f64-gt (call-leaf overflow h view) 0.0) 0)
            (= (bit-and (e_frame_seq host) 4294967295) 0)) (return 0)))
  (return 1))

;; Prepare invocation scratch for this attempt, then either measure or post the next timer. Without a timer the wait ends in the log.
(def- attempt ((self i64) (left i64)) -> i64
  (if (= self 0) (return 0))
  (let* ((controller i64 (call-leaf controller-get self 0)) (window i64 (call-leaf window-get self 0))
         (view i64 (call-leaf send controller (c_sel primary-scroll))) (host i64 (call-leaf send controller (c_sel alien-host)))
         (mem i64 (c_calloc 1 (sizeof Host))) (done i64 0))
    (if (!= mem 0)
      (let ((h (ptr Host mut) (call-leaf to-host mem)))
        (call-leaf init-geometry h)
        (if (and (!= (call-leaf scroller h view) 0) (!= (call-leaf ready h window view host) 0))
          (progn (call-leaf measure h controller window host view) (set! done 1)))
        (c_free mem)))
    (if (and (= done 0) (or (<= left 0) (= (call-leaf retry self (- left 1)) 0)))
      (call-leaf log-line (c_string 0 not-ready 134217984))))
  (return 0))

;; SDK launch order: choose a slab, create the controller and window, load, then make visible.
(def- connect-window ((self i64) (scene i64) (aot i64)) -> i64
  (let* ((feed i64 (if (= aot 0) (call-leaf bundled (c_string 0 sdk-feed 134217984)) 0))
         (path i64 (if (or (!= aot 0) (!= feed 0)) feed (call-leaf bundled (c_string 0 sdk-counter 134217984))))
         (slab i64 (cond ((or (!= aot 0) (!= feed 0)) 0) ((!= path 0) 1) (t 2)))
         (class i64 (c_class controller-class)))
    (if (= class 0) (return (call-leaf log-line (c_string 0 sdk-no-controller 134217984))))
    (let* ((raw i64 (call-leaf send class (c_sel alloc-sel)))
           (controller i64 (if (= raw 0) 0 (call-leaf send-2 raw (c_sel sdk-view-init) 0 (sdk-slab slab))))
           (wc i64 (c_class window-class)) (alloc i64 (call-leaf send wc (c_sel alloc-sel)))
           (window i64 (if (= alloc 0) 0 (call-leaf send-1 alloc (c_sel scene-window-init) scene))))
      (if (or (= controller 0) (= window 0))
        (progn (c_release controller) (c_release window) (if (= wc 0) (call-leaf log-line (c_string 0 sdk-no-window 134217984))) (return 0)))
      (return (call-leaf load-and-show self window controller path aot)))))

;; Keep the loaded window usable even when the module refuses to load.
(def- load-and-show ((self i64) (window i64) (controller i64) (path i64) (aot i64)) -> i64
  (call-leaf install-properties self window controller)
  (let ((rc i64 (if (= aot 0) (call-leaf load-bytecode controller path) (call-leaf register-aot controller aot))))
    (if (!= rc 0) (call-leaf log-status 0 rc))
    (call-leaf show-window window controller)
    (if (= rc 0) (call-leaf start-bench self)))
  (return 0))

(def- start-bench ((self i64)) -> i64
  (if (or (!= (call-leaf has-arg (c_string 0 bench-arg 134217984)) 0)
          (!= (call-leaf has-arg (c_string 0 smoke-arg 134217984)) 0))
    (call-leaf attempt self 50))
  (return 0))

;; Ignore non-window scenes.
(def- connect ((self i64) (cmd i64) (scene i64) (session i64) (options i64)) -> i64
  (let ((wc i64 (c_class scene-window)))
    (if (or (= self 0) (= wc 0) (= (call-leaf yes (call-leaf send-1 scene (c_sel is-kind) wc)) 0)) (return 0))
    (return (call-leaf connect-window self scene (call-leaf sdk-vtable)))))

;; Turn heap storage into the short-lived table used by the shared registrar.
(def- scene-table ((p c-ptr)) -> (ptr SdkMethods mut)
  (return (ptr-cast p (ptr SdkMethods mut))))

;; Save the timer and install the scene methods before exposing either delegate.
(def- scene-add-methods ((scene i64)) -> i64
  (let ((p i64 (c_calloc 1 (sizeof SdkMethods))))
    (if (= p 0) (return -1))
    (let ((m (ptr SdkMethods mut) (call-leaf scene-table p)))
      (field-put! SdkMethods connect m (leaf-addr connect))
      (field-put! SdkMethods window m (leaf-addr window-get))
      (field-put! SdkMethods set-window m (leaf-addr window-set))
      (field-put! SdkMethods tick m (leaf-addr tick)))
    (call-leaf publish-timer (call-leaf load-word (+ p (offsetof SdkMethods tick))))
    (let ((rc i64 (call-leaf scene-install-methods scene p)))
      (c_free p)
      (return rc))))

;; Publish once before any timer can be scheduled.
(def- publish-timer ((work i64)) -> i64
  (static-set! sdk-timer-address work)
  (return 0))

;; Register the scene callback and the two window accessors.
(def- scene-install-methods ((scene i64) (p i64)) -> i64
  (return (if (and (!= (call-leaf yes (c_add_method scene (c_sel scene-connect-sel) (call-leaf load-word p) scene-connect-encoding)) 0)
                   (!= (call-leaf install-window-methods scene (+ p 8)) 0)) 0 -1)))

;; Both classes must be registered before UIApplicationMain sees the plist's scene name.
(def- sdk-start ((argc i64) (argv c-ptr)) -> i64
  (sdk-host-link)
  (let ((pool i64 (c_pool_push)) (rc i64 1))
    (if (= pool 0) (return 1))
    (let ((app i64 (call-leaf delegate-class 0)))
      (if (= app 0) (call-leaf log-line (c_string 0 sdk-app-error 134217984))
        (let ((scene i64 (call-leaf delegate-class 1)))
          (cond
            ((= scene 0) (call-leaf log-line (c_string 0 sdk-scene-error 134217984)) (dispose-class app))
            ((!= (call-leaf scene-add-methods scene) 0) (dispose-class scene) (dispose-class app))
            (t (c_register_pair app) (c_register_pair scene) (set! rc (call-leaf enter-uikit argc argv 0)))))))
    (c_pool_pop pool)
    (return rc)))
