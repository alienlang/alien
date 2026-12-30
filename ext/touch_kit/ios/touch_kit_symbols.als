;;; Addresses of the C and Objective-C variables that the Kit reads.
;;;
;;; An object of its own, because --verify-ir rejects a module with extern-data. Compile with --allow-extern-c. No behavior here.

(extern-data msg-send "objc_msgSend")
(extern-data main-queue "_dispatch_main_q")
(extern-data stack-block "_NSConcreteStackBlock")
(extern-data timer-type "_dispatch_source_type_timer")
(extern-data host-class "OBJC_CLASS_$_AMUIKitViewController")
(extern-data sec-class "kSecClass")
(extern-data sec-generic "kSecClassGenericPassword")
(extern-data sec-service "kSecAttrService")
(extern-data sec-account "kSecAttrAccount")
(extern-data sec-data "kSecValueData")
(extern-data sec-accessible "kSecAttrAccessible")
(extern-data sec-device "kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly")
(extern-data null-allocator "kCFAllocatorNull")

;; Word i: 0 objc_msgSend, 1 the main queue, 2 the class of stack blocks, 3 the type of a timer source, 4 this image's own class of the UIKit
;; host, which also links the host. From 5 on it is a variable that holds an object: 5 to 11 the keychain's names in the order of TkRuntime,
;; 12 the allocator that frees nothing.
(def am_touch_kit_s_sym ((i i64)) -> i64
  (return (cond ((= i 0) (extern-addr msg-send))
                ((= i 1) (extern-addr main-queue))
                ((= i 2) (extern-addr stack-block))
                ((= i 3) (extern-addr timer-type))
                ((= i 4) (extern-addr host-class))
                ((= i 5) (extern-addr sec-class))
                ((= i 6) (extern-addr sec-generic))
                ((= i 7) (extern-addr sec-service))
                ((= i 8) (extern-addr sec-account))
                ((= i 9) (extern-addr sec-data))
                ((= i 10) (extern-addr sec-accessible))
                ((= i 11) (extern-addr sec-device))
                (t (extern-addr null-allocator)))))
