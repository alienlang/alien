;;; Default-deny native services. Request snapshots and decoded vault bytes have one
;;; owner, and every exit wipes the buffer before freeing it.

(extern-c tk_sec_update ((q i64) (u i64)) -> i32 "SecItemUpdate")
(extern-c tk_sec_add ((q i64) (out i64)) -> i32 "SecItemAdd")
(extern-c tk_sec_exists ((q i64) (out i64)) -> i32 "SecItemCopyMatching")
(extern-c tk_sec_delete ((q i64)) -> i32 "SecItemDelete")
(extern-c tk_sec_random ((source i64) (n i64) (p (ptr u8 mut))) -> i32 "SecRandomCopyBytes")
(extern-c tk_random_uniform ((cap u32)) -> u32 "arc4random_uniform")
(extern-c tk_data_borrow ((a i64) (p (ptr u8)) (n i64) (dealloc i64)) -> i64 "CFDataCreateWithBytesNoCopy")

(const-cstr tk-vault-service "com.alien.touch_kit.vault")
(const-cstr tk-one-lit "1")
(const-cstr tk-zero-lit "0")
(const-cstr tk-contains "containsObject:")
(const-cstr tk-notify-property "tkNotifyHandler")
(const-cstr tk-merge-dict "addEntriesFromDictionary:")
(const-cstr tk-UIPasteboard "UIPasteboard")
(const-cstr tk-UIApplication "UIApplication")
(const-cstr tk-UIActivity "UIActivityViewController")
(const-cstr tk-NSURL "NSURL")
(const-cstr tk-make-url "URLWithString:")
(const-cstr tk-general-pasteboard "generalPasteboard")
(const-cstr tk-set-string "setString:")
(const-cstr tk-shared-app "sharedApplication")
(const-cstr tk-open-url "openURL:options:completionHandler:")
(const-cstr tk-init-activity "initWithActivityItems:applicationActivities:")
(const-cstr tk-set-activity-completion "setCompletionWithItemsHandler:")
(const-cstr tk-popover "popoverPresentationController")
(const-cstr tk-source-view "setSourceView:")
(const-cstr tk-source-rect "setSourceRect:")
(const-cstr tk-arrows "setPermittedArrowDirections:")
(const-cstr tk-try-present-sel "tkTryPresent:on:")
(const-cstr tk-view-loaded "viewIfLoaded")
(const-cstr tk-register-sel "registerNativeEffectService:handler:")
(const-cstr tk-leaving "isBeingDismissed")
(const-cstr tk-coming "isBeingPresented")
(const-cstr tk-window-sel "window")
(const-cstr tk-presenting-vc "presentingViewController")

;; This is Annex K memset_s on Darwin, not an optimizer-removable zeroing store.
(def- tk-wipe-free ((p i64) (n i64)) -> i64
  (if (= p 0) (return 0))
  (if (> n 0) (tk_wipe (call-leaf tk-write-bytes p) n 0 n))
  (c_free p)
  (return 0))

;; Preserve the superclass registry for stock host behavior, including subclass super chains.
(def- tk-register-service ((self i64) (cmd i64) (sid i64) (handler i64)) -> i64
  (let ((s (ptr TkState mut) (call-leaf tk-state-ensure self)) (keep i64 (c_retain self)))
    (if (and (not (ptr-null? s)) (!= handler 0) (!= (call-leaf send sid (c_sel tk-length)) 0))
      (let ((d i64 (field-get TkState custom s)) (b i64 (call-leaf tk-copy-block handler)))
        (if (= d 0)
          (progn
            (set! d (call-leaf tk-new (c_class tk-NSMutableDictionary)))
            (field-put! TkState custom s d)))
        (if (and (!= d 0) (!= b 0)) (call-leaf send-2 d (c_sel tk-dict-put) b sid))
        (call-leaf tk-drop-block b)))
    (call-leaf tk-super self (c_sel tk-register-sel) sid handler 0 0)
    (c_release keep)
    (return 0)))
(def- tk-allowed-p ((self i64) (svc i64)) -> i64
  (let ((s (ptr TkState mut) (call-leaf tk-state self)))
    (if (or (ptr-null? s) (= svc 0)) (return 0))
    (return (call-leaf tk-bool (call-leaf send-1 (field-get TkState allowed s) (c_sel tk-contains) svc)))))
(def- tk-builtin ((p i64) (n i64)) -> i64
  (return (cond ((= (call-leaf tk-eq p n (bytes "native.clipboard")) 1) 1)
                ((= (call-leaf tk-eq p n (bytes "native.open_url")) 1) 2)
                ((= (call-leaf tk-eq p n (bytes "native.share")) 1) 3)
                ((= (call-leaf tk-eq p n (bytes "touch_kit.secure_store")) 1) 4)
                ((= (call-leaf tk-eq p n (bytes "touch_kit.notify")) 1) 5) (t 0))))

;; A reply claims the context once before (possibly) moving to main. The job
;; has a copy of its detail, which the app may change meanwhile, and does not touch the controller off-main.
(def- tk-send-result ((self i64) (h i64) (id i64) (epoch i64) (rc i64) (detail i64)) -> i64
  (let* ((data i64 (call-leaf send-1 detail (c_sel tk-data-encoding) 4))
         (b i64 (call-leaf send data (c_sel tk-bytes-sel))) (n i64 (call-leaf send data (c_sel tk-length))))
    (e_send_result h id rc epoch b (call-leaf tk-detail-length b n) 0))
  (call-leaf send self (c_sel tk-dispatch))
  (return 0))
(def- tk-reply-main ((ctx i64)) -> i64
  (let ((pool i64 (c_pool_push)) (self i64 (call-leaf context-hold ctx)))
    (if (and (!= self 0) (= (call-leaf tk-instance self) (call-leaf context-word ctx 0)))
      (let ((h i64 (call-leaf tk-host self)))
        (if (!= h 0)
          (call-leaf tk-send-result self h (call-leaf context-word ctx 1) (call-leaf context-word ctx 2)
            (call-leaf context-word ctx 3) (call-leaf context-object ctx 0)))))
    (c_release self) (c_release ctx) (c_pool_pop pool)
    (return 0)))
(def- tk-claim-slot ((p c-ptr)) -> (ptr u32 mut) (return (ptr-cast p (ptr u32 mut))))
(def- tk-claim-reply ((ctx i64)) -> i64
  (if (= ctx 0) (return 0))
  (let ((p c-ptr (c_indexed ctx)))
    (if (= p 0) (return 0))
    (let ((flag (ptr u32 mut) (call-leaf tk-claim-slot (+ p (offsetof Context cancelled)))))
      (return (if (= (atomic-cas-u32! flag 0 0 1) 0) 1 0)))))
(def- tk-complete ((ctx i64) (rc i64) (detail i64)) -> i64
  (if (= (call-leaf tk-claim-reply ctx) 0) (return 0))
  ;; To copy an app's own string runs its code, which may let go of the block that has ctx.
  (c_retain ctx)
  (call-leaf context-put ctx 3 (call-leaf tk-i32 rc))
  (let ((text i64 (call-leaf send detail (c_sel tk-copy)))) (call-leaf context-keep ctx 0 text) (c_release text))
  (return (call-leaf main-or-later (call-leaf tk-host-table) ctx (field-get TkWork reply (call-leaf tk-work)))))
(def- tk-done ((b i64) (rc i64) (detail i64)) -> i64
  (return (call-leaf tk-complete (call-leaf block-context b) rc detail)))
(def- tk-url-finished ((b i64) (ok i64)) -> i64
  (return (call-leaf tk-done b (if (= (call-leaf tk-bool ok) 1) 0 -31) (call-leaf tk-empty))))

;; The random handle is not a key, value, or keychain reference.
(def- tk-vault-handle ((rt (ptr TkRuntime))) -> i64
  (let ((mem i64 (c_calloc 1 37)))
    (if (= mem 0) (return 0))
    (local-buf random 16)
    (let ((fallback i64 (call-leaf tk-i32 (tk_sec_random (field-get TkRuntime sec_random rt) 16 random))) (i i64 0)
          (handle (ptr u8 mut) (call-leaf tk-write-bytes mem)))
      (ptr-put-u8! handle 0 116) (ptr-put-u8! handle 1 107) (ptr-put-u8! handle 2 118) (ptr-put-u8! handle 3 95)
      (while (< i 16)
        (let ((b i64 (if (= fallback 0) (at random i) (bit-and (tk_random_uniform 256) 255))))
          (ptr-put-u8! handle (+ 4 (* i 2)) (at (bytes "0123456789abcdef") (shr b 4)))
          (ptr-put-u8! handle (+ 5 (* i 2)) (at (bytes "0123456789abcdef") (bit-and b 15))))
        (set! i (+ i 1)))
      (secure-wipe! random)
      (let ((s i64 (c_string 0 handle 134217984))) (c_free mem) (return s)))))
(def- tk-vault-update ((rt (ptr TkRuntime)) (q i64) (p i64) (n i64)) -> i64
  (let ((upd i64 (call-leaf tk-new (c_class tk-NSMutableDictionary)))
        (data i64 (tk_data_borrow 0 (call-leaf tk-bytes p) n (field-get TkRuntime cf_null_alloc rt))) (rc i64 -7))
    (if (and (!= upd 0) (!= data 0))
      (progn
        (call-leaf send-2 upd (c_sel tk-dict-put) data (field-get TkRuntime sec_data rt))
        (call-leaf send-2 upd (c_sel tk-dict-put) (field-get TkRuntime sec_device rt) (field-get TkRuntime sec_accessible rt))
        (set! rc (call-leaf tk-i32 (tk_sec_update q upd)))
        (if (= rc -25300)
          (progn (call-leaf send-1 q (c_sel tk-merge-dict) upd) (set! rc (call-leaf tk-i32 (tk_sec_add q 0)))))
        (set! rc (if (= rc 0) 0 -26))))
    (c_release upd) (c_release data)
    (return rc)))
(def- tk-vault-query-base ((rt (ptr TkRuntime)) (q i64) (service i64) (account i64)) -> i64
  (let ((put i64 (c_sel tk-dict-put)))
    (call-leaf send-2 q put (field-get TkRuntime sec_generic rt) (field-get TkRuntime sec_class rt))
    (call-leaf send-2 q put service (field-get TkRuntime sec_service rt))
    (return (call-leaf send-2 q put account (field-get TkRuntime sec_account rt)))))
(def- tk-vault-exists-detail ((present i64)) -> i64
  (return (if (= present 0) (c_string 0 tk-one-lit 134217984) (c_string 0 tk-zero-lit 134217984))))
(def- tk-vault-query ((rt (ptr TkRuntime)) (r (ptr TkFlat)) (op i64)) -> (values i64 i64)
  (let* ((q i64 (call-leaf tk-new (c_class tk-NSMutableDictionary))) (service i64 (c_string 0 tk-vault-service 134217984))
         (account i64 (call-leaf tk-span-string (call-leaf tk-flat-value r 1) (field-get TkFlat n1 r))) (status i64 -7) (detail i64 0))
    (if (and (!= q 0) (!= service 0) (!= account 0))
      (progn
        (call-leaf tk-vault-query-base rt q service account)
        (cond ((= op 1)
               (set! detail (call-leaf tk-vault-handle rt))
               (if (!= detail 0) (set! status (call-leaf tk-vault-update rt q (call-leaf tk-flat-value r 2) (field-get TkFlat n2 r)))))
              ((= op 2)
               (let ((r0 i64 (call-leaf tk-i32 (tk_sec_exists q 0))))
                 (set! status (if (or (= r0 0) (= r0 -25300)) 0 -26))
                 (set! detail (call-leaf tk-vault-exists-detail r0))))
              (t (let ((r0 i64 (call-leaf tk-i32 (tk_sec_delete q)))) (set! status (if (or (= r0 0) (= r0 -25300)) 0 -26)))))))
    ;; q may own the borrowed CFData after adding; release it before the caller wipes r.
    (c_release q) (c_release service) (c_release account)
    (if (!= status 0) (progn (c_release detail) (set! detail 0)))
    (return (values status detail))))
(def- tk-vault ((p i64) (n i64)) -> (values i64 i64)
  (let ((mem i64 (c_calloc 1 (sizeof TkFlat))))
    (if (= mem 0) (return (values -7 0)))
    (let* ((r (ptr TkFlat mut) (call-leaf tk-flat-data mem)) (op i64 (call-leaf tk-vault-args p n r)))
      (if (= op 0)
        (progn (call-leaf tk-wipe-free mem (sizeof TkFlat)) (return (values -26 0))))
      (let-mv ((rc i64) (detail i64)) (call-leaf tk-vault-query (call-leaf tk-runtime-table) r op)
        (call-leaf tk-wipe-free mem (sizeof TkFlat))
        (return (values rc detail))))))

;; A missing notify hook still succeeds; it is an app-owned presentation decision.
(def- tk-notify ((self i64) (p i64) (n i64)) -> i64
  (let ((mem i64 (c_calloc 1 (sizeof TkFlat))))
    (if (= mem 0) (return -7))
    (let* ((r (ptr TkFlat mut) (call-leaf tk-flat-data mem)) (sec i64 (call-leaf tk-notify-args p n r)) (status i64 -26))
      (if (>= sec 0)
        (let ((a i64 (call-leaf tk-span-string (call-leaf tk-flat-value r 0) (field-get TkFlat n0 r)))
              (b i64 (call-leaf tk-span-string (call-leaf tk-flat-value r 1) (field-get TkFlat n1 r)))
              (hook i64 (call-leaf send self (c_sel tk-notify-property))))
          (if (and (!= a 0) (!= b 0))
            (let ((keep i64 (call-leaf tk-copy-block hook)))
              (if (= keep 0) (set! status (if (= hook 0) 0 -7))
                (progn (call-leaf tk-invoke3 keep a b sec) (call-leaf tk-drop-block keep) (set! status 0)))))
          (c_release a) (c_release b)))
      (call-leaf tk-wipe-free mem (sizeof TkFlat))
      (return status))))

;; URL and share keep the reply context, not a strong controller.
(def- tk-open ((url i64) (ctx i64)) -> i64
  (let ((u i64 (call-leaf send-1 (c_class tk-NSURL) (c_sel tk-make-url) url))
        (app i64 (call-leaf send (c_class tk-UIApplication) (c_sel tk-shared-app)))
        (opts i64 (call-leaf send (c_class tk-NSDictionary) (c_sel tk-dictionary))))
    (if (= u 0) (return -26))
    (if (or (= app 0) (= opts 0)) (return -31))
    (let ((b i64 (call-leaf tk-block (call-leaf tk-work-word (offsetof TkWork url)) ctx)))
      (if (= b 0) (return -7))
      (call-leaf send-3 app (c_sel tk-open-url) u opts b)
      (call-leaf tk-drop-block b)
      (return 1))))
;; The controller on top of everything that self presents, at +1.
(def- tk-presenter ((self i64)) -> i64
  (let ((up i64 (c_retain self)) (next i64 (c_retain (call-leaf send self (c_sel tk-presented-vc)))))
    (while (!= next 0)
      (c_release up)
      (set! up next)
      (set! next (c_retain (call-leaf send up (c_sel tk-presented-vc)))))
    (while (= (call-leaf tk-bool (call-leaf send up (c_sel tk-leaving))) 1)
      (let ((below i64 (c_retain (call-leaf send up (c_sel tk-presenting-vc))))) (c_release up) (set! up below)))
    (return up)))
(def- tk-window-of ((vc i64)) -> i64
  (return (call-leaf send (call-leaf send vc (c_sel tk-view-loaded)) (c_sel tk-window-sel))))
;; Presents the share sheet there: 1 if its completion or its end answers, else -31, or -7 without memory. host_effects.als says why the presenter
;; has to be asked first. c is the context of the completion block.
(def- tk-share-present ((self i64) (avc i64) (c i64)) -> i64
  (let ((up i64 (call-leaf tk-presenter self))
        (pop i64 (call-leaf send avc (c_sel tk-popover)))
        (rc i64 -31))
    (if (and (= (call-leaf tk-bool (call-leaf send up (c_sel tk-coming))) 0) (!= (call-leaf tk-window-of up) 0) (= (call-leaf share-waits (call-leaf tk-window-of up)) 0))
      (progn
        (if (!= pop 0) (call-leaf tk-share-anchor pop up))
        (set! rc
          (cond
            ((= (call-leaf share-note (call-leaf tk-host-table) (call-leaf tk-window-of up) c (call-leaf tk-work-word (offsetof TkWork share_late))) 0)
             -7)
            ((and (= (call-leaf tk-bool (call-leaf send-2 self (c_sel tk-try-present-sel) avc up)) 0) (= (call-leaf share-close c) 1))
             -31)
            (t 1)))))
    (c_release up)
    (return rc)))
;; On an iPad the sheet points at the middle of the presenter's view, without an arrow, as the host's does. UIKit ends the app without an anchor.
;; The popover keeps the view.
(def- tk-share-anchor ((pop i64) (up i64)) -> i64
  (let ((view i64 (call-leaf send up (c_sel tk-view-loaded))) (p i64 (field-get TkRuntime geom (call-leaf tk-runtime-table))))
    (call-leaf send-1 pop (c_sel tk-source-view) view)
    (if (= (call-leaf tk-view-bounds view p) 0)
      (let ((r (ptr f64) (call-leaf tk-f64-buffer p)))
        (call-leaf send-f4 pop (c_sel tk-source-rect) (f64+ (ptr-load-f64 r 0) (f64* (ptr-load-f64 r 2) 0.5))
          (f64+ (ptr-load-f64 r 1) (f64* (ptr-load-f64 r 3) 0.5)) 1.0 1.0)))
    (return (call-leaf send-1 pop (c_sel tk-arrows) 0))))
(def- tk-share ((self i64) (text i64) (url i64) (ctx i64)) -> i64
  (let* ((items i64 (call-leaf send (c_class tk-NSMutableArray) (c_sel tk-array)))
         (u i64 (if (= url 0) 0 (call-leaf send-1 (c_class tk-NSURL) (c_sel tk-make-url) url))))
    (if (= items 0) (return -7))
    (if (!= text 0) (call-leaf send-1 items (c_sel tk-add-object) text))
    (if (!= u 0) (call-leaf send-1 items (c_sel tk-add-object) u))
    (let* ((avc i64 (call-leaf send-2 (call-leaf send (c_class tk-UIActivity) (c_sel tk-alloc)) (c_sel tk-init-activity) items 0))
           (done i64 (call-leaf tk-block (call-leaf tk-work-word (offsetof TkWork done)) ctx))
           (b i64 (if (= done 0) 0 (call-leaf effect-reply (call-leaf tk-host-table) (call-leaf tk-work-word (offsetof TkWork share)) done))))
      (call-leaf tk-drop-block done)
      (if (or (= avc 0) (= b 0)) (progn (c_release avc) (call-leaf tk-drop-block b) (return -7)))
      (call-leaf send-1 avc (c_sel tk-set-activity-completion) b)
      (let ((rc i64 (call-leaf tk-share-present self avc (call-leaf block-context b))))
        (call-leaf tk-drop-block b) (c_release avc)
        (return rc)))))

;; The decoder ABI takes nonliteral addresses. Write the selected id in its own scratch span.
(def- tk-standard-id ((buffer (ptr u8 mut)) (kind i64)) -> i64
  (let ((n i64 (if (= kind 1) 16 (if (= kind 2) 15 12))) (i i64 0))
    (while (< i n)
      (ptr-put-u8! buffer i (cond ((= kind 1) (at (bytes "native.clipboard") i))
                                 ((= kind 2) (at (bytes "native.open_url") i))
                                 (t (at (bytes "native.share") i))))
      (set! i (+ i 1)))
    (return n)))
;; Do not clear the pasteboard for text that could not be made.
(def- tk-clipboard ((text i64)) -> i64
  (if (= text 0) (return -7))
  (call-leaf send-1 (call-leaf send (c_class tk-UIPasteboard) (c_sel tk-general-pasteboard)) (c_sel tk-set-string) text)
  (return 0))

;; The existing native-service leaf remains the only policy for the three standard JSON envelopes.
(def- tk-standard ((self i64) (kind i64) (p i64) (n i64) (ctx i64)) -> i64
  (let ((mem i64 (c_calloc 1 10048)))
    (if (= mem 0) (return -7))
    (let* ((raw i64 (+ mem 10032)) (sl i64 (call-leaf tk-standard-id (call-leaf tk-write-bytes raw) kind))
           (r i64 (+ mem 10000)) (rc i64 -26))
      (if (and (!= p 0) (= (l_nsv_parse raw sl p n mem 120 (+ mem 120) 7800 (+ mem 7920) 2048 (+ mem 9968) 32 r) 0))
        (let* ((lens (ptr i64 mut) (call-leaf to-words r)) (mask i64 (ptr-load-i64 lens 3))
               (text i64 (if (= (bit-and mask 2) 0) 0 (call-leaf tk-span-string (+ mem 120) (ptr-load-i64 lens 1))))
               (url i64 (if (= (bit-and mask 4) 0) 0 (call-leaf tk-span-string (+ mem 7920) (ptr-load-i64 lens 2)))))
          (cond ((= kind 1) (set! rc (call-leaf tk-clipboard text)))
                ((= kind 2) (set! rc (call-leaf tk-open url ctx)))
                (t (set! rc (call-leaf tk-share self text url ctx))))
          (c_release text) (c_release url)))
      (call-leaf tk-wipe-free mem 10048)
      (return rc))))

;; Run admitted work in a later main turn, rechecking its exact permission and runtime instance.
(def- tk-service-run ((self i64) (job i64) (reply i64) (p i64) (n i64)) -> i64
  (let ((svc i64 (call-leaf context-object job 1)) (kind i64 (call-leaf context-word job 0)))
    (if (= (call-leaf tk-allowed-p self svc) 0) (return -25))
    (if (= kind 4)
      (let-mv ((rc i64) (detail i64)) (call-leaf tk-vault p n)
        ;; Wipe the queued JSON before delivering the reply and reentering app code.
        (call-leaf tk-wipe-free p (if (= n 0) 1 n))
        (call-leaf context-put job 1 0)
        (call-leaf tk-complete reply rc (if (= detail 0) (call-leaf tk-empty) detail))
        (c_release detail)
        (return 1)))
    (let ((body i64 (call-leaf tk-span-string p n)) (rc i64 -7))
      (if (!= body 0)
        (cond ((= kind 5) (set! rc (call-leaf tk-notify self p n)))
              ((!= kind 0) (set! rc (call-leaf tk-standard self kind p n reply)))
              (t (let ((b i64 (call-leaf tk-block (call-leaf tk-work-word (offsetof TkWork done)) reply)))
                   (set! rc -7)
                   (if (!= b 0)
                     (progn (call-leaf tk-invoke4 (call-leaf context-object job 2) (call-leaf context-word reply 1) svc body b)
                            (call-leaf tk-drop-block b) (set! rc 1)))))))
      (c_release body)
      (return rc))))
(def- tk-service-job ((job i64)) -> i64
  (let* ((pool i64 (c_pool_push)) (reply i64 (call-leaf context-object job 0)) (self i64 (call-leaf context-hold reply))
         (n i64 (call-leaf context-word job 2)) (rc i64 1))
    (if (and (!= self 0) (= (call-leaf tk-instance self) (call-leaf context-word reply 0)))
      (set! rc (call-leaf tk-service-run self job reply (call-leaf context-word job 1) n)))
    ;; Also wipe requests rejected after the main-queue hop before a reply can reenter the app.
    (call-leaf tk-wipe-free (call-leaf context-word job 1) (if (= n 0) 1 n))
    (call-leaf context-put job 1 0)
    (if (<= rc 0) (call-leaf tk-complete reply rc (call-leaf tk-empty)))
    (c_release self) (c_release job) (c_pool_pop pool)
    (return 0)))
(def- tk-service-schedule ((reply i64) (svc i64) (custom i64) (kind i64) (p i64) (n i64)) -> i64
  (let ((job i64 (call-leaf tk-context-new 0)) (copy i64 (c_calloc 1 (if (= n 0) 1 n))))
    (if (or (= job 0) (= copy 0)) (progn (c_release job) (c_free copy) (return -7)))
    (if (> n 0) (c_memcpy copy p n))
    (call-leaf context-put job 0 kind) (call-leaf context-put job 1 copy) (call-leaf context-put job 2 n)
    (call-leaf context-keep job 0 reply) (call-leaf context-keep job 1 svc) (call-leaf context-keep job 2 custom)
    (return (call-leaf later (call-leaf tk-host-table) job 0 (field-get TkWork service (call-leaf tk-work))))))
(def- tk-native-admit ((self i64) (reply i64) (p i64) (n i64)) -> i64
  (let ((lf i64 (call-leaf tk-native-split p n)))
    ;; Checked on the bytes, before the permission: a vault request never becomes a string.
    (if (or (= lf 0) (= (call-leaf tk-utf8-ok (+ (+ p lf) 1) (- (- n lf) 1)) 0)) (return -1))
    (let* ((svc i64 (call-leaf tk-span-string p lf)) (s (ptr TkState mut) (call-leaf tk-state self))
           (kind i64 (call-leaf tk-builtin p lf)) (rc i64 -25))
      (if (and (!= svc 0) (not (ptr-null? s)) (= (call-leaf tk-allowed-p self svc) 1))
        (progn
          ;; Without installTouchKitDefaults, an app's own handler serves any name, that of the vault too.
          (if (= (field-get TkState installed s) 0) (set! kind 0))
          (let ((custom i64 (if (= kind 0) (call-leaf send-1 (field-get TkState custom s) (c_sel tk-dict-get) svc) 0)))
            (if (or (!= custom 0) (!= kind 0))
              (set! rc (call-leaf tk-service-schedule reply svc custom kind (+ (+ p lf) 1) (- (- n lf) 1)))))))
      (c_release svc)
      (return (if (= svc 0) -7 rc)))))
(def- tk-native-effect ((self i64) (inst i64) (id i64) (epoch i64) (p i64) (n i64)) -> i64
  (let ((reply i64 (call-leaf tk-context-new self)))
    (if (= reply 0) (return (call-leaf tk-send-result self (call-leaf tk-host self) id epoch -7 0)))
    (call-leaf context-put reply 0 inst) (call-leaf context-put reply 1 id) (call-leaf context-put reply 2 epoch)
    (let ((rc i64 (call-leaf tk-native-admit self reply p n)))
      (if (!= rc 0) (call-leaf tk-complete reply rc (call-leaf tk-empty))))
    (c_release reply)
    (return 0)))
