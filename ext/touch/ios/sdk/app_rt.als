;;; Common app delegate setup, strong properties, and NSInvocation setup.

(const-cstr ui-responder "UIResponder")
(const-cstr alloc-sel "alloc")
(const-cstr root-sel "setRootViewController:")
(const-cstr show-sel "makeKeyAndVisible")
(const-cstr controller-class "AMUIKitViewController")
(const-cstr window-class "UIWindow")
(const-cstr window-key "window")
(const-cstr host-key "hostController")
(const-cstr bundle-class "NSBundle")
(const-cstr bundle-main "mainBundle")
(const-cstr bundle-path "pathForResource:ofType:")
(const-cstr bytecode-ext "ambc")
(const-cstr data-class "NSData")
(const-cstr data-file "dataWithContentsOfFile:")
(const-cstr load-data "loadBytecodeData:")
(const-cstr alien-host "alienHost")

;; Objective-C BOOL and int may have garbage in their upper register bits.
(def- yes ((r i64)) -> i64 (return (if (!= (bit-and r 255) 0) 1 0)))
(def- signed-status ((r i64)) -> i64 (return (sar (shl r 32) 32)))

(const-cstr sdk-delegate "AMAppDelegate")
(const-cstr sdk-scene "AMSceneDelegate")
(const-cstr pic-delegate "AlienPicAppDelegate")
(const-cstr app-protocol "UIApplicationDelegate")
(const-cstr scene-protocol "UIWindowSceneDelegate")
(const-cstr app-protocol-error "AlienTouch: AMAppDelegate does not adopt UIApplicationDelegate")
(const-cstr scene-protocol-error "AlienTouch: AMSceneDelegate does not adopt UIWindowSceneDelegate")
(const-cstr pic-protocol-error "AlienTouch: AlienPicAppDelegate does not adopt UIApplicationDelegate")

;; Delegate kinds: 0 SDK app, 1 SDK scene, 2 AlienPic app.
(def- allocate-delegate ((kind i64)) -> i64
  (let ((super i64 (c_class ui-responder)))
    (if (= super 0) (return 0))
    (return (cond ((= kind 0) (c_alloc_pair super sdk-delegate 0))
                  ((= kind 1) (c_alloc_pair super sdk-scene 0))
                  (t (c_alloc_pair super pic-delegate 0))))))

;; An absent protocol can be registered by name for UIKit's delegate conformance check.
(def- delegate-protocol ((kind i64)) -> i64
  (let ((known i64 (if (= kind 1) (c_protocol scene-protocol) (c_protocol app-protocol))))
    (if (!= known 0) (return known))
    (let ((p i64 (if (= kind 1) (c_alloc_protocol scene-protocol) (c_alloc_protocol app-protocol))))
      (if (!= p 0) (c_register_protocol p))
      (return p))))

;; Missing protocol metadata is not fatal as long as the class has its methods.
(def- delegate-class ((kind i64)) -> i64
  (let ((c i64 (call-leaf allocate-delegate kind)))
    (if (= c 0) (return 0))
    (let ((p i64 (call-leaf delegate-protocol kind)))
      (if (or (= p 0) (= (call-leaf yes (c_adopt c p)) 0))
        (call-leaf delegate-protocol-error kind)))
    (return c)))

;; Log the class and protocol names without a dynamic format.
(def- delegate-protocol-error ((kind i64)) -> i64
  (return (call-leaf log-line (cond ((= kind 0) (c_string 0 app-protocol-error 134217984))
                                  ((= kind 1) (c_string 0 scene-protocol-error 134217984))
                                  (t (c_string 0 pic-protocol-error 134217984))))))

(const-cstr sdk-load-error "AlienTouch module load failed: %lld")
(const-cstr pic-failure "AlienPic: module load failed with status %lld")

;; The full error is data to NSLog. Use the same bounded formatting as the smoke report.
(def- log-status ((pic i64) (rc i64)) -> i64
  (local-buf b 128)
  (let ((n i64 (if (= pic 0) (app-format b sdk-load-error rc 0 0 0 0 0 0 0 0 0)
                           (app-format b pic-failure rc 0 0 0 0 0 0 0 0 0))))
    (if (or (<= n 0) (>= n (len b))) (return 0)))
  (return (call-leaf log-line (c_string 0 b 134217984))))

;; Both delegates use the same window accessors.

(const-cstr window-set-sel "setWindow:")
(const-cstr controller-set-sel "setHostController:")
(const-cstr get-encoding "@@:")
(const-cstr set-encoding "v@:@")

;; Both delegates use the same window accessors. The two callback words are adjacent.
(def- install-window-methods ((c i64) (p i64)) -> i64
  (return (if (and (!= (call-leaf yes (c_add_method c (c_sel window-key) (call-leaf load-word p) get-encoding)) 0)
                   (!= (call-leaf yes (c_add_method c (c_sel window-set-sel) (call-leaf load-word (+ p 8)) set-encoding)) 0)) 1 0)))

;; Call UIKit only after obtaining a delegate name. The caller owns the startup pool.
(def- enter-uikit ((argc i64) (argv c-ptr) (kind i64)) -> i64
  (let ((d i64 (if (= kind 0) (c_string 0 sdk-delegate 134217984) (c_string 0 pic-delegate 134217984))))
    (if (= d 0) (return 1))
    (let ((rc i64 (app-main (call-leaf signed-status argc) argv 0 d)))
      (c_release d)
      (return rc))))

;; Property methods use selector identities as association keys, not a borrowed object address.
(def- window-get ((self i64) (cmd i64)) -> i64 (return (c_marked self (c_sel window-key))))
(def- window-set ((self i64) (cmd i64) (value i64)) -> i64
  (c_mark self (c_sel window-key) value 1)
  (return 0))
(def- controller-get ((self i64) (cmd i64)) -> i64 (return (c_marked self (c_sel host-key))))
(def- controller-set ((self i64) (cmd i64) (value i64)) -> i64
  (c_mark self (c_sel host-key) value 1)
  (return 0))

;; Store both references before dropping the owners. UIKit sees the root after the module load.
(def- install-properties ((self i64) (window i64) (controller i64)) -> i64
  (call-leaf window-set self 0 window)
  (call-leaf controller-set self 0 controller)
  (c_release window)
  (c_release controller)
  (return 0))

;; Install and show the loaded controller's window.
(def- show-window ((window i64) (controller i64)) -> i64
  (call-leaf send-1 window (c_sel root-sel) controller)
  (return (call-leaf send window (c_sel show-sel))))

;; Find an optional bytecode resource and release the owned name. Allocation failure is a missing path.
(def- bundled ((n i64)) -> i64
  (let ((e i64 (c_string 0 bytecode-ext 134217984)) (p i64 0))
    (if (and (!= n 0) (!= e 0))
      (set! p (call-leaf send-2 (call-leaf send (c_class bundle-class) (c_sel bundle-main)) (c_sel bundle-path) n e)))
    (c_release e) (c_release n)
    (return p)))

;; Load a readable path, preserving the signed C status returned by the host.
(def- load-bytecode ((controller i64) (path i64)) -> i64
  (if (or (= controller 0) (= path 0)) (return -1))
  (let ((data i64 (call-leaf send-1 (c_class data-class) (c_sel data-file) path)))
    (if (= data 0) (return -1))
    (return (call-leaf signed-status (call-leaf send-1 controller (c_sel load-data) data)))))

;; An embedded module uses the host handle. The C entry itself answers -1 for a null host or vtable.
(def- register-aot ((controller i64) (aot i64)) -> i64
  (return (e_register_aot (call-leaf send controller (c_sel alien-host)) aot)))

;; Populate only the selectors that host_geom's invocation/fetch/set-arg need.
(const-cstr inv-class "NSInvocation")
(const-cstr inv-signature "instanceMethodSignatureForSelector:")
(const-cstr inv-new "invocationWithMethodSignature:")
(const-cstr inv-sel "setSelector:")
(const-cstr inv-target "invokeWithTarget:")
(const-cstr inv-result "getReturnValue:")
(const-cstr inv-arg "setArgument:atIndex:")
(def- init-geometry ((h (ptr Host mut) :borrowed)) -> i64
  (field-put! Host class_nsinvocation h (c_class inv-class)) (field-put! Host instance_method_signature_for_selector h (c_sel inv-signature))
  (field-put! Host invocation_with_method_signature h (c_sel inv-new)) (field-put! Host set_selector h (c_sel inv-sel))
  (field-put! Host invoke_with_target h (c_sel inv-target)) (field-put! Host get_return_value h (c_sel inv-result))
  (field-put! Host set_argument_at_index h (c_sel inv-arg))
  (return 0))

;; An invocation is borrowed from the current autorelease pool and lives only as long as this geometry pass.
(def- app-getter ((h (ptr Host) :borrowed) (o i64) (sel i64)) -> i64
  (if (= o 0) (return 0))
  (return (call-leaf invocation h (c_class_of o) sel)))
