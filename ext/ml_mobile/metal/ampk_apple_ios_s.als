;;; Only a physical iOS target asks NSProcessInfo whether it is running on a Mac.
(extern-data process-info-class "OBJC_CLASS_$_NSProcessInfo")
(extern-c pool-push () -> c-ptr "objc_autoreleasePoolPush")
(extern-c pool-pop ((pool c-ptr)) -> void "objc_autoreleasePoolPop")
(extern-c selector ((name (ptr u8))) -> c-ptr "sel_registerName")
(extern-c send ((receiver i64) (sel c-ptr)) -> i64 "objc_msgSend")
(const-cstr process-info "processInfo")
(const-cstr is-ios-on-mac "isiOSAppOnMac")

;; isiOSAppOnMac is available since iOS 14, below the deployment floor of this object.
;; Both messages use x0/x1 for the receiver and selector. Only bit 0 of the BOOL result is meaningful.
(def ampk_apple_is_ios_on_mac () -> i32
  (let* ((pool c-ptr (pool-push))
         (obj i64 (send (extern-addr process-info-class) (selector process-info)))
         (answer i64 (bit-and (send obj (selector is-ios-on-mac)) 1)))
    (pool-pop pool)
    (return answer)))
