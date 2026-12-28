;;; Addresses of the C and Objective-C symbols that the SDK app reads. Pure Alien has no expression for them.
;;; Compile with --allow-extern-c, which rejects --verify-ir.

(extern-data msg-send "objc_msgSend")
(extern-data main-queue "_dispatch_main_q")
(extern-data slab-feed "AM_SLAB_FEED")
(extern-data slab-compact "AM_SLAB_COMPACT")
(extern-data slab-max "AM_SLAB_MAX")
(extern-data uikit-host "am_uikit_host_start")

;; objc_msgSend itself, so that one symbol can be called with several signatures.
(def am_sdk_s_msg_send () -> i64 (return (extern-addr msg-send)))

;; The object that the dispatch_get_main_queue macro names.
(def am_sdk_s_main_queue () -> i64 (return (extern-addr main-queue)))

;; Slab configurations: 0 feed, 1 compact, else the largest.
(def am_sdk_s_slab ((i i64)) -> i64
  (return (cond ((= i 0) (extern-addr slab-feed)) ((= i 1) (extern-addr slab-compact)) (t (extern-addr slab-max)))))

;; Names a function of AMUIKitHost.m. The app finds that file's classes only by name, so without this reference a link against
;; a static library would leave the file out.
(def am_sdk_s_uikit_host () -> i64 (return (extern-addr uikit-host)))
