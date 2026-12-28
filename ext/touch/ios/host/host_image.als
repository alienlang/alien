;;; ext/touch/ios/host/host_image.als -- Image sources: SF Symbols, bundled photos, remote images, placeholders.
;;;
;;; Part B, not ported yet. Source: AMUIKitHostChrome.h 45-128 and AMUIKitHost.m 259-270, 440-445, 813-916, 946-984.

;; Template image of an icon name, cached. Borrowed, or 0. Chrome.h 55-77.
(const-cstr stub-host-image-symbol "UIKit host stub: host_image_symbol")
(def- host_image_symbol ((h (ptr Host)) (name (slice u8)) (burst i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-image-symbol 134217984))))

;; Stops the image request of n and starts a new generation, which it returns. Host.m 440-445.
(const-cstr stub-host-image-cancel "UIKit host stub: host_image_cancel")
(def- host_image_cancel ((n (ptr Node mut))) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-image-cancel 134217984))))

;; Applies AM_PROP_ASSET_ID or AM_PROP_IMAGE_URI p. Host.m 946-984.
(const-cstr stub-host-image-source "UIKit host stub: host_image_source")
(def- host_image_source ((n (ptr Node mut)) (p i64) (utf8 (slice u8))) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-image-source 134217984))))

;; Shows the placeholder of n, or clears the image. Host.m 864-868.
(const-cstr stub-host-image-placeholder "UIKit host stub: host_image_placeholder")
(def- host_image_placeholder ((n (ptr Node mut))) -> i64 (return (call-leaf stub-zero (c_string 0 stub-host-image-placeholder 134217984))))

;; ---- Attachment ----

;; NSURLSession asks its delegate, a context, about each redirect. Host.m 259-270.
(const-cstr stub-image-on-redirect "UIKit host stub: host_image on-redirect")
(def- on-redirect ((self i64) (cmd i64) (session i64) (task i64) (response i64) (request i64) (done i64)) -> i64 (return (call-leaf stub-zero (c_string 0 stub-image-on-redirect 134217984))))

(const-cstr image-methods "URLSession:task:willPerformHTTPRedirection:newRequest:completionHandler: v@:@@@@@? ")
(const-cstr image-protocol "NSURLSessionTaskDelegate")
(struct-layout ImageCalls
  (redirect (c-fn ((self i64) (cmd i64) (session i64) (task i64) (response i64) (request i64) (done i64)) -> i64)))
(def- to-image-calls ((p c-ptr)) -> (ptr ImageCalls mut) (return (ptr-cast p (ptr ImageCalls mut))))
;; Adds the redirect callback to the context class. 0, or -1.
(def- host_image_methods ((m (ptr Host mut))) -> i64
  (let ((p i64 (c_calloc 1 (sizeof ImageCalls))))
    (if (= p 0) (return -1))
    (field-put! Host image_calls m p)
    (let ((t0 (ptr ImageCalls mut) (call-leaf to-image-calls p)))
      (field-put! ImageCalls redirect t0 (leaf-addr on-redirect)))
    (c_adopt (field-get Host context_class m) (c_protocol image-protocol))
    (return (call-leaf add-methods (field-get Host context_class m) (call-leaf to-words p) image-methods 1))))
