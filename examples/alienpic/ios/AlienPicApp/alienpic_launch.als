;;; AlienPic's UIKit delegate and launch, shared by bytecode and AOT entries.

(const-cstr pic-launch-sel "application:didFinishLaunchingWithOptions:")
(const-cstr pic-launch-encoding "B@:@@")
(const-cstr screen-class "UIScreen")
(const-cstr main-screen "mainScreen")
(const-cstr screen-bounds "bounds")
(const-cstr init-frame "initWithFrame:")
(const-cstr pic-view-init "initWithProfile:policyMask:slabConfig:")
(const-cstr pic-resource "alienpic")
(const-cstr pic-bridge "AlienPicNativeBridge")
(const-cstr pic-register "registerOn:")
(const-cstr pic-no-bridge "AlienTouch launch failed: class AlienPicNativeBridge is not linked into the app")
(const-cstr pic-no-controller "AlienTouch launch failed: class AMUIKitViewController is not linked into the app")
(const-cstr pic-no-window "AlienTouch launch failed: class UIWindow is not linked into the app")
(const-cstr pic-no-delegate "Objective-C class not created: AlienPicAppDelegate")

;; Allocate the window only after reading a valid screen rectangle. The argument is four doubles on arm64.
(def- pic-window ((class i64)) -> i64
  (let ((screen i64 (call-leaf send (c_class screen-class) (c_sel main-screen))))
    (if (= screen 0) (return 0))
    (let ((mem i64 (c_calloc 1 (sizeof Host))))
      (if (= mem 0) (return 0))
      (let ((w i64 (call-leaf pic-window-in class screen (call-leaf to-host mem))))
        (c_free mem)
        (return w)))))

;; Copy the bounds through the host's invocation scratch, then pass them to UIKit.
(def- pic-window-in ((class i64) (screen i64) (h (ptr Host mut))) -> i64
  (call-leaf init-geometry h)
  (let ((inv i64 (call-leaf app-getter h screen (c_sel screen-bounds))))
    (if (= inv 0) (return 0))
    (let* ((r (ptr f64 mut) (call-leaf fetch h inv screen)) (w i64 (call-leaf send class (c_sel alloc-sel))))
      (if (= w 0) (return 0))
      (return (call-leaf send-f4 w (c_sel init-frame) (ptr-load-f64 r 0) (ptr-load-f64 r 1) (ptr-load-f64 r 2) (ptr-load-f64 r 3))))))

;; Check linked classes, create the host controller before the window, then install properties,
;; register the Swift bridge, load the module, attach the root and show the window, in that order.
(def- launch-inner ((self i64) (use-aot i64) (aot i64)) -> i64
  (if (= self 0) (return 0))
  (let* ((bridge i64 (c_class pic-bridge)) (class i64 (c_class controller-class)))
    (if (= bridge 0) (return (call-leaf log-line (c_string 0 pic-no-bridge 134217984))))
    (if (= class 0) (return (call-leaf log-line (c_string 0 pic-no-controller 134217984))))
    (let* ((controller i64 (call-leaf pic-controller class)) (window i64 (call-leaf pic-create-window)))
      (if (or (= controller 0) (= window 0))
        (progn (c_release controller) (c_release window) (return 0)))
      (return (call-leaf pic-install self window controller bridge use-aot aot)))))

;; Preserve the app profile, policy mask and feed slab passed to UIKit.
(def- pic-controller ((class i64)) -> i64
  (let ((raw i64 (call-leaf send class (c_sel alloc-sel))))
    (if (= raw 0) (return 0))
    (return (call-leaf send-3 raw (c_sel pic-view-init) 2 37 (sdk-slab 0)))))

;; A missing window class is distinct from an allocation or getter failure.
(def- pic-create-window () -> i64
  (let ((wc i64 (c_class window-class)))
    (if (= wc 0) (return (call-leaf log-line (c_string 0 pic-no-window 134217984))))
    (return (call-leaf pic-window wc))))

;; Register the native bridge before module registration or bytecode loading.
(def- pic-register-bridge ((bridge i64) (controller i64)) -> i64
  (return (call-leaf send-1 bridge (c_sel pic-register) controller)))

;; The fully created controller and window can now be installed and shown.
(def- pic-install ((self i64) (window i64) (controller i64) (bridge i64) (use-aot i64) (aot i64)) -> i64
  (call-leaf install-properties self window controller)
  (call-leaf pic-register-bridge bridge controller)
  (call-leaf pic-load controller use-aot aot)
  (call-leaf show-window window controller)
  (return 1))

;; Read the bundled app, without looking for a resource when in AOT mode.
(def- pic-load-bundled ((controller i64)) -> i64
  (return (call-leaf load-bytecode controller (call-leaf bundled (c_string 0 pic-resource 134217984)))))

;; An AOT launch must register the module even when its vtable is null.
(def- pic-load ((controller i64) (use-aot i64) (aot i64)) -> i64
  (let ((rc i64 (if (= use-aot 1) (call-leaf register-aot controller aot) (call-leaf pic-load-bundled controller))))
    (if (!= rc 0) (call-leaf log-status 1 rc))
    (return rc)))

(struct-layout PicMethods (launch (c-fn ((self i64) (cmd i64) (app i64) (options i64)) -> i64))
  (window (c-fn ((self i64) (cmd i64)) -> i64)) (set-window (c-fn ((self i64) (cmd i64) (w i64)) -> i64))
  (host (c-fn ((self i64) (cmd i64)) -> i64)) (set-host (c-fn ((self i64) (cmd i64) (c i64)) -> i64)))

;; Register methods before exposing the class to UIKit. Dispose an incomplete class.
(def- pic-start ((argc i64) (argv c-ptr)) -> i64
  (sdk-host-link)
  (let ((pool i64 (c_pool_push))
        (rc i64 1))
    (if (= pool 0) (return 1))
    (let ((app i64 (call-leaf delegate-class 2)))
      (cond
        ((= app 0)
         (call-leaf log-line (c_string 0 pic-no-delegate 134217984)))
        ((= (call-leaf pic-add-methods app) 0)
         (progn (c_register_pair app) (set! rc (call-leaf enter-uikit argc argv 2))))
        (t (dispose-class app))))
    (c_pool_pop pool)
    (return rc)))

;; Give the short-lived method table its callback signatures.
(def- pic-method-table ((p c-ptr)) -> (ptr PicMethods mut)
  (return (ptr-cast p (ptr PicMethods mut))))

;; Build a short-lived method table for the shared registrar.
(def- pic-add-methods ((app i64)) -> i64
  (let ((p i64 (c_calloc 1 (sizeof PicMethods))))
    (if (= p 0) (return -1))
    (let ((m (ptr PicMethods mut) (call-leaf pic-method-table p)))
      (field-put! PicMethods launch m (leaf-addr pic-launch))
      (field-put! PicMethods window m (leaf-addr window-get))
      (field-put! PicMethods set-window m (leaf-addr window-set))
      (field-put! PicMethods host m (leaf-addr controller-get))
      (field-put! PicMethods set-host m (leaf-addr controller-set)))
    (let ((rc i64 (call-leaf pic-install-methods app p)))
      (c_free p)
      (return rc))))

;; A refused method leaves the class unpublished.
(def- pic-install-methods ((app i64) (p i64)) -> i64
  (return (if (and (!= (call-leaf yes (c_add_method app (c_sel pic-launch-sel) (call-leaf load-word p) pic-launch-encoding)) 0)
                   (!= (call-leaf install-window-methods app (+ p 8)) 0)
                   (!= (call-leaf yes (c_add_method app (c_sel host-key) (call-leaf load-word (+ p 24)) get-encoding)) 0)
                   (!= (call-leaf yes (c_add_method app (c_sel controller-set-sel) (call-leaf load-word (+ p 32)) set-encoding)) 0)) 0 -1)))
