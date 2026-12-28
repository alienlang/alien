;;; ext/touch/ios/host/host_image.als -- SF Symbols, bundled photos and remote images.
;;;
;;; Source: AMUIKitHostChrome.h 45-128 and AMUIKitHost.m 259-270, 440-445, 816-916 and 940-984.
;;; - A cached or named image shows in the same turn, as in Objective-C: a list that scrolls to a prefetched photo never shows a gap.
;;;   Only a miss decodes off the main thread.
;;; - A request is a block with one context: words id, serial, generation, 1 for a placeholder; objects key, then file path until the
;;;   worker puts the image there, then the primary request that a placeholder belongs to.
;;; - Only main looks at nodes. A worker reads its context, the table and the photo cache.
;;; - node.image_ticket is the context of the first request of a source, and stays when that one is done: a new source stops all workers of
;;;   the old one by it. Main checks the generation in any case.

(const-cstr image-jpg "jpg")
(const-cstr image-png "png")
(const-cstr image-decode-name "com.alien.touch.photo_decode")
(const-cstr image-prefetch-queue "com.alien.touch.photo_prefetch")

;; Template SF Symbols are UIKit-only, with a cache separate from photo and URL keys.
;; burst 1 is the large size of a heart burst, and 2 the filled heart itself, whatever name is: --verify-ir takes the constant only here.
(def- host_image_symbol ((h (ptr Host)) (name (slice u8)) (burst i64)) -> i64
  (if (or (ptr-null? h) (slice-null? name)) (return 0))
  (local-buf kb 160)
  (let ((r i64 (if (= burst 2) (l_sf_symbol (bytes "heart.fill") 1 kb) (l_sf_symbol name (bit-and burst 1) kb))))
    (if (<= r 0) (return 0))
    (let* ((cells (ptr Cells mut) (call-leaf cells-of h)) (cache i64 (field-get Cells symbol_cache cells)))
      (if (= cache 0)
        (progn (set! cache (call-leaf host_font_cache h 64 0)) (field-put! Cells symbol_cache cells cache)))
      (slice-sub key_bytes kb 0 (bit-and r 255))
      (let ((key i64 (c_string_bytes 0 key_bytes 134217984 0)))
        (if (= key 0) (return 0))
        (let ((hit i64 (call-leaf send-1 cache (field-get Host object_for_key h) key)))
          (if (= hit 0)
            (progn
              (slice-sub symbol_bytes kb 3 (bit-and (shr r 8) 255))
              (let ((sf i64 (c_string_bytes 0 symbol_bytes 134217984 0))
                    (cfg i64 (msg (field-get Host class_uiimage_symbol_configuration h) (field-get Host configuration_with_point_size_weight h)
                               (bit-and (shr r 16) 255) 0 0 0 (i64->f64 (shr r 24)) 0.0 0.0 0.0)))
                (if (and (!= sf 0) (!= cfg 0))
                  (set! hit (call-leaf send-1 (call-leaf send-2 (field-get Host class_uiimage h) (field-get Host system_image_named_with_configuration h) sf cfg)
                               (field-get Host image_with_rendering_mode h) 2)))
                (c_release sf))
              (if (!= hit 0) (call-leaf send-2 cache (field-get Host set_object_for_key h) hit key))))
          (c_release key)
          (return hit))))))

;; Advance the generation before canceling the task, which can deliver an old completion.
(def- host_image_cancel ((n (ptr Node mut))) -> i64
  (if (ptr-null? n) (return 0))
  (let* ((s (ptr Host mut) (call-leaf host-of n)) (gen i64 (+ (field-get Node image_gen n) 1)))
    (if (not (ptr-null? s))
      (progn (set! gen (+ (field-get Host last_image s) 1)) (field-put! Host last_image s gen)))
    (field-put! Node image_gen n gen)
    (call-leaf context-cancel (field-get Node image_ticket n))
    (c_store (ptr-field Node image_ticket n) 0)
    (let ((task i64 (c_retain (field-get Node image_task n))))
      (c_store (ptr-field Node image_task n) 0)
      (call-leaf send task (field-get Host cancel (call-leaf table)))
      (c_release task))
    (return gen)))

;; ---- The photo cache ----

;; The decoded bitmaps by asset or URL, main thread only. Workers read the cell, which never changes once it is set.
(def- image-photo-cache ((h (ptr Host))) -> i64
  (let* ((cells (ptr Cells mut) (call-leaf cells-of h)) (cache i64 (field-get Cells photo_cache cells)))
    (if (= cache 0)
      (progn
        (set! cache (call-leaf host_font_cache h 256 0))
        (call-leaf send-1 cache (field-get Host set_total_cost_limit h) 67108864)
        (field-put! Cells photo_cache cells cache)))
    (return cache)))

;; Bytes of a bitmap: of any size for the app's own files (gate 0), else 0 above 4,096 pixels a side or 16 million in all. An image without a
;; bitmap costs 1 byte, or is refused. CGImage is used because the kept invocations, which could read `size`, belong to the main thread.
(def- image-cost ((h (ptr Host)) (image i64) (gate i64)) -> i64
  (let* ((cg i64 (call-leaf send image (field-get Host cgimage h))) (w i64 (if (= cg 0) 0 (c_image_width cg))) (ht i64 (if (= cg 0) 0 (c_image_height cg))))
    (if (= gate 0) (return (l_img_cost (i64->f64 w) (i64->f64 ht) 1.0)))
    (slice-sub empty image-jpg 0 0)
    (return (l_img_gate empty 1 w ht))))

;; Decodes the bitmap now and not when it is first drawn. An iOS before 15 cannot, and some images give nothing: then the image itself.
(def- image-prepare ((h (ptr Host)) (raw i64)) -> i64
  (let ((sel i64 (field-get Host image_by_preparing_for_display h)))
    (if (= (bit-and (call-leaf send-1 raw (field-get Host responds_to_selector h) sel) 255) 0) (return raw))
    (let ((ready i64 (call-leaf send raw sel))) (return (if (= ready 0) raw ready)))))
(def- image-keep ((h (ptr Host)) (key i64) (image i64) (cost i64)) -> i64
  (call-leaf send-3 (field-get Cells photo_cache (call-leaf cells-of h)) (field-get Host set_object_for_key_cost h) image key cost)
  (return image))

;; A named asset of the app, kept in the cache. UIKit decodes it when it is drawn.
(def- image-named ((h (ptr Host)) (key i64)) -> i64
  (let ((image i64 (call-leaf send-1 (field-get Host class_uiimage h) (field-get Host image_named h) key)))
    (return (if (= image 0) 0 (call-leaf image-keep h key image (call-leaf image-cost h image 0))))))
(def- image-cached ((h (ptr Host)) (key i64)) -> i64
  (return (call-leaf send-1 (call-leaf image-photo-cache h) (field-get Host object_for_key h) key)))

;; Path of KEY.jpg, else KEY.png, in the app's bundle, 0 for none. Any thread.
(def- image-path ((h (ptr Host)) (key i64)) -> i64
  (let* ((f (ptr ImageCalls mut) (call-leaf to-image-calls (field-get Host image_calls h)))
         (bundle i64 (call-leaf send (field-get Host class_nsbundle h) (field-get Host main_bundle h)))
         (path i64 (call-leaf send-2 bundle (field-get Host path_for_resource_of_type h) key (field-get ImageCalls jpg f))))
    (return (if (!= path 0) path (call-leaf send-2 bundle (field-get Host path_for_resource_of_type h) key (field-get ImageCalls png f))))))
;; Reads and decodes a file into the cache, off the main thread. 0 if it is no image.
(def- image-load ((h (ptr Host)) (key i64) (path i64)) -> i64
  (let ((raw i64 (call-leaf send-1 (field-get Host class_uiimage h) (field-get Host image_with_contents_of_file h) path)))
    (if (= raw 0) (return 0))
    (let ((ready i64 (call-leaf image-prepare h raw))) (return (call-leaf image-keep h key ready (call-leaf image-cost h ready 0))))))

;; ---- Requests ----

;; A block at +1 that keeps a new context, 0 without memory. invoke is the offset of its function in ImageCalls.
(def- image-job ((n (ptr Node)) (key i64) (path i64) (placeholder i64) (invoke i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)))
    (if (ptr-null? s) (return 0))
    (let ((c i64 (call-leaf context-new s)))
      (call-leaf context-put c 0 (field-get Node id n)) (call-leaf context-put c 1 (field-get Node serial n))
      (call-leaf context-put c 2 (field-get Node image_gen n)) (call-leaf context-put c 3 placeholder)
      (call-leaf context-keep c 0 key) (call-leaf context-keep c 1 path)
      (let ((b i64 (call-leaf block-new s (call-leaf call-word (field-get Host image_calls s) invoke) c)))
        (c_release c)
        (return b)))))
;; Lets four workers decode at a time. Takes over the caller's reference to the block.
(def- image-submit ((h (ptr Host)) (b i64)) -> i64
  (let* ((cells (ptr Cells mut) (call-leaf cells-of h)) (q i64 (field-get Cells decode_queue cells)))
    (if (= q 0)
      (let ((name i64 (c_string 0 image-decode-name 134217984)))
        (set! q (call-leaf send (field-get Host class_nsoperation_queue h) (field-get Host new h)))
        (call-leaf send-1 q (field-get Host set_name h) name)
        (call-leaf send-1 q (field-get Host set_quality_of_service h) 25)
        (call-leaf send-1 q (field-get Host set_max_concurrent_operation_count h) 4)
        (field-put! Cells decode_queue cells q)
        (c_release name)))
    (call-leaf send-1 q (field-get Host add_operation_with_block h) b)
    (c_block_release b)
    (return 0)))
(def- image-cancelled ((c i64)) -> i64
  (let ((primary i64 (call-leaf context-object c 2)))
    (return (if (or (!= (call-leaf context-cancelled c) 0) (and (!= primary 0) (!= (call-leaf context-cancelled primary) 0))) 1 0))))
;; Sends the image of a request to main, off the main thread. The caller keeps its own reference to c, and must not touch its objects any more.
(def- image-send ((h (ptr Host)) (c i64) (image i64)) -> i64
  (call-leaf context-keep c 1 image)
  (return (call-leaf later h (c_retain c) 0 (field-get ImageCalls deliver (call-leaf to-image-calls (field-get Host image_calls h))))))

;; Worker of a bundled photo. Another request may have decoded the same one since.
(def- on-decode ((b i64)) -> i64
  (let ((c i64 (call-leaf block-context b)) (h (ptr Host mut) (call-leaf table)))
    (if (or (ptr-null? h) (= (call-leaf image-cancelled c) 1)) (return 0))
    (let* ((pool i64 (c_pool_push)) (key i64 (call-leaf context-object c 0))
           (ready i64 (call-leaf send-1 (field-get Cells photo_cache (call-leaf cells-of h)) (field-get Host object_for_key h) key)))
      (if (= ready 0) (set! ready (call-leaf image-load h key (call-leaf context-object c 1))))
      (if (and (!= ready 0) (= (call-leaf image-cancelled c) 0)) (call-leaf image-send h c ready))
      (c_pool_pop pool)
      (return 0))))

;; The node of a request, null once the node, its kind or its source has changed.
(def- image-owner ((s (ptr Host)) (c i64)) -> (ptr Node mut)
  (let ((n (ptr Node mut) (call-leaf find-serial s (call-leaf context-word c 0) (call-leaf context-word c 1))))
    (if (or (ptr-null? n) (!= (field-get Node kind n) 7) (!= (field-get Node image_gen n) (call-leaf context-word c 2)))
      (return (null-ptr (ptr Node mut))))
    (return n)))
;; Shows the image of a request, on main. A placeholder needs a view that is still empty, and must still be the node's placeholder. The
;; ticket lets go of the image, which the cache may drop.
(def- on-deliver ((c i64)) -> i64
  (let* ((owner i64 (call-leaf context-hold c)) (s (ptr Host mut) (call-leaf state-of owner)))
    (if (not (ptr-null? s))
      (let ((n (ptr Node mut) (call-leaf image-owner s c)))
        (if (not (ptr-null? n))
          (let ((v i64 (field-get Node view n)) (placeholder i64 (call-leaf context-word c 3)))
            (call-leaf node-retain n)
            (if (= placeholder 0) (c_store (ptr-field Node image_task n) 0))
            (if (or (= placeholder 0)
                  (and (= (field-get Node icon n) 0) (= (call-leaf send v (field-get Host image s)) 0)
                    (!= (bit-and (call-leaf send-1 (field-get Node placeholder n) (field-get Host is_equal_to_string s) (call-leaf context-object c 0)) 255) 0)))
              (call-leaf send-1 v (field-get Host set_image s) (call-leaf context-object c 1)))
            (call-leaf context-keep c 1 0)
            (call-leaf node-release n)))))
    (call-leaf let-go owner)
    (c_release c)
    (return 0)))

;; ---- What the view shows ----

;; Writes an image that the view does not show, or whose layer has lost its contents. 1 if it wrote.
(def- image-set ((h (ptr Host)) (view i64) (image i64)) -> i64
  (if (and (= (call-leaf send view (field-get Host image h)) image)
        (or (= image 0) (!= (call-leaf send (call-leaf send view (field-get Host layer h)) (field-get Host contents h)) 0)))
    (return 0))
  (call-leaf send-1 view (field-get Host set_image h) image)
  (return 1))

;; Shows the placeholder of n, or nothing. An icon has none. Without memory the view stays empty.
(def- host_image_placeholder ((n (ptr Node mut))) -> i64
  (if (ptr-null? n) (return -1))
  (let* ((s (ptr Host mut) (call-leaf host-of n)) (v i64 (field-get Node view n)) (key i64 (if (= (field-get Node icon n) 0) (c_retain (field-get Node placeholder n)) 0)))
    (if (ptr-null? s) (progn (c_release key) (return -1)))
    (if (= (call-leaf send key (field-get Host length s)) 0) (progn (c_release key) (call-leaf image-set s v 0) (return 0)))
    (let ((hit i64 (call-leaf image-cached s key)))
      (if (= hit 0) (set! hit (call-leaf image-named s key)))
      (call-leaf image-set s v hit)
      (let* ((path i64 (if (= hit 0) (call-leaf image-path s key) 0)) (b i64 (if (= path 0) 0 (call-leaf image-job n key path 1 (offsetof ImageCalls decode)))))
        (if (!= b 0)
          (progn
            (if (= (field-get Node image_ticket n) 0) (c_store (ptr-field Node image_ticket n) (call-leaf block-context b))
              (call-leaf context-keep (call-leaf block-context b) 2 (field-get Node image_ticket n)))
            (call-leaf image-submit s b)))))
    (c_release key)
    (return 0)))

;; ---- Remote images ----

;; Status, length and first bytes, before UIKit sees the data. `bytes` flattens it, so length and status are checked first.
(def- on-http-bytes ((h0 i64) (status i64) (body (slice u8))) -> i64 (return (l_img_gate body 0 status 0)))
;; Completion of a download, on the session's queue. A failure leaves the view as it is. An image that is no longer wanted is kept all the same.
(def- on-remote-done ((b i64) (data i64) (response i64) (error0 i64)) -> i64
  (let ((c i64 (call-leaf block-context b)) (h (ptr Host mut) (call-leaf table)))
    (if (or (ptr-null? h) (!= error0 0)) (return 0))
    (let* ((pool i64 (c_pool_push)) (http i64 (bit-and (call-leaf send-1 response (field-get Host is_kind_of_class h) (field-get Host class_nshttpurlresponse h)) 255))
           (status i64 (if (= http 0) 0 (call-leaf send response (field-get Host status_code h)))) (n i64 (call-leaf send data (field-get Host length h))))
      (if (and (= status 200) (> n 0) (<= n 4194304)
               (= (call-leaf with-data h (+ (field-get Host image_calls h) (offsetof ImageCalls http_bytes)) 0 status data) 1))
        (let* ((raw i64 (call-leaf send-1 (field-get Host class_uiimage h) (field-get Host image_with_data h) data)) (cost i64 (call-leaf image-cost h raw 1)))
          (if (> cost 0)
            (call-leaf image-send h c (call-leaf image-keep h (call-leaf context-object c 0) (call-leaf image-prepare h raw) cost)))))
      (c_pool_pop pool)
      (return 0))))

;; Ephemeral session: do not accept cookies or consult a disk cache; delegate checks HTTPS on every redirect.
(def- image-session ((s (ptr Host mut))) -> i64
  (let ((current i64 (field-get Host image_session s)))
    (if (!= current 0) (return current))
    (let ((config i64 (call-leaf send (field-get Host class_nsurlsession_configuration s) (field-get Host ephemeral_session_configuration s)))
          (delegate i64 (call-leaf context-new s)))
      (if (or (= delegate 0) (= config 0)) (progn (c_release delegate) (return 0)))
      (call-leaf send-1 config (field-get Host set_httpcookie_accept_policy s) 1)
      (call-leaf send-1 config (field-get Host set_urlcache s) 0)
      (set! current (call-leaf send-3 (field-get Host class_nsurlsession s) (field-get Host session_with_configuration_delegate_delegate_queue s) config delegate 0))
      (c_release delegate)
      (c_store (ptr-field Host image_session s) current)
      (return current))))

;; Authorize the URL before a cache lookup or request. Nil hosts always fail closed.
(def- image-url ((s (ptr Host)) (source i64)) -> i64
  (let* ((url i64 (call-leaf send-1 (field-get Host class_nsurl s) (field-get Host urlwith_string s) source))
         (name i64 (call-leaf send url (field-get Host host s))))
    (return (if (and (!= name 0) (!= (bit-and (call-leaf send-1 (field-get Host image_hosts s) (field-get Host contains_object s) name) 255) 0)) url 0))))

;; Starts the download of a request. Takes over the caller's reference to the block.
(def- image-fetch ((n (ptr Node mut)) (url i64) (b i64)) -> i64
  (let ((s (ptr Host mut) (call-leaf host-of n)))
    (if (not (ptr-null? s))
      (let ((task i64 (call-leaf send-2 (call-leaf image-session s) (field-get Host data_task_with_url_completion_handler s) url b)))
        (c_store (ptr-field Node image_task n) task)
        (call-leaf send task (field-get Host resume s))))
    (c_block_release b)
    (return 0)))

;; A redirect waits for main, where the list of hosts is, with a context that has no controller of its own: the delegate knows it.
(def- image-context ((h (ptr Host))) -> i64
  (let* ((c i64 (c_instance (field-get Host context_class h) (sizeof Context))) (d (ptr Context mut) (call-leaf context-data c)))
    (if (ptr-null? d) (return 0))
    (c_init_weak (ptr-field Context weak_controller d) 0)
    (return c)))
;; Validate the UTF-8 of a redirect and independently require HTTPS, not merely any image URI.
(def- image-redirect-bytes ((a i64) (b i64) (utf8 (slice u8))) -> i64
  (return (if (and (!= (bit-and (e_valid_image_uri utf8) 255) 0) (= (bit-and (l_img_src utf8 5 0) 7) 5)) 1 0)))
(struct-layout ImageRedirectBlock (isa i64) (flags i64) (invoke (c-fn ((b i64) (request i64)) -> i64)))
(def- on-redirect ((self i64) (cmd i64) (session i64) (task i64) (response i64) (request i64) (done i64)) -> i64
  (if (= done 0) (return 0))
  (let ((h (ptr Host mut) (call-leaf table)) (ok i64 0))
    ;; Delegate queues do not retain or release the controller. Keep the weak delegate and consult the live list on main.
    (if (not (ptr-null? h))
      (let ((c i64 (call-leaf image-context h)) (b i64 (c_block_retain done)))
        (if (and (!= c 0) (!= b 0))
          (progn
            (call-leaf context-keep c 0 request)
            (call-leaf context-keep c 1 b)
            (call-leaf context-keep c 2 self)
            (c_block_release b)
            (set! ok 1)
            (call-leaf later h c 0 (field-get ImageCalls redirect_main (call-leaf to-image-calls (field-get Host image_calls h)))))
          (progn (c_block_release b) (c_release c)))))
    (if (= ok 0) (call-leaf image-redirect-reply done 0))
    (return 0)))
(def- image-redirect-reply ((b c-ptr) (request i64)) -> i64
  (return (call-fn-ptr (field-get ImageRedirectBlock invoke (ptr-cast b (ptr ImageRedirectBlock))) b request)))

;; The completion must run exactly once, even when the controller is gone.
(def- image-redirect-main ((c i64)) -> i64
  (let* ((owner i64 (call-leaf context-hold (call-leaf context-object c 2))) (s (ptr Host mut) (call-leaf state-of owner))
         (request i64 (call-leaf context-object c 0)) (done i64 (call-leaf context-object c 1)) (allowed i64 0))
    (if (not (ptr-null? s))
      (let* ((url i64 (call-leaf send request (field-get Host url s))) (name i64 (call-leaf send url (field-get Host host s)))
             (text0 i64 (call-leaf send url (field-get Host absolute_string s)))
             (data i64 (call-leaf send-1 text0 (field-get Host data_using_encoding s) 4)))
        (if (and (!= name 0) (!= (bit-and (call-leaf send-1 (field-get Host image_hosts s) (field-get Host contains_object s) name) 255) 0)
                 (= (call-leaf with-data s (+ (field-get Host image_calls s) (offsetof ImageCalls redirect_bytes)) 0 0 data) 1))
          (set! allowed request))))
    (call-leaf image-redirect-reply done allowed)
    (call-leaf let-go owner)
    (c_release c)
    (return 0)))

;; update image fit, own clipping and icon tint before showing the source.
(def- image-style ((n (ptr Node mut)) (route i64)) -> i64
  (let* ((s (ptr Host mut) (call-leaf host-of n)) (v i64 (field-get Node view n))
         (icon i64 (if (= (bit-and route 7) 1) 1 0)) (mode i64 (bit-and (shr route 4) 3)))
    (if (ptr-null? s) (return -1))
    (field-put! Node icon n icon)
    (if (!= (field-get Node label n) 0) (call-leaf host_access_sync n))
    (if (!= (bit-and route 8) 0)
      (progn
        (if (!= (call-leaf send v (field-get Host content_mode s)) mode) (call-leaf send-1 v (field-get Host set_content_mode s) mode))
        (field-put! Node clips n (- 1 icon))
        (call-leaf send-1 v (field-get Host set_clips_to_bounds s) (- 1 icon))))
    (let ((tint i64 (if (= icon 0) 0 (call-leaf host_tint_active n))))
      (if (and (= icon 1) (= tint 0))
        (set! tint (if (= (call-leaf prop-set n 2) 1) (field-get Node fg_color n)
                     (call-leaf send (field-get Host class_uicolor s) (field-get Host label_color s)))))
      (call-leaf send-1 v (field-get Host set_tint_color s) tint))
    (return 0)))

;; Stops the old request and shows the new source: symbol, cached image, or placeholder and a request. All that can lack memory comes first,
;; so that -7 leaves the node as it was. Host.m 940-984.
(def- image-route ((n (ptr Node mut)) (p i64) (text0 i64) (utf8 (slice u8))) -> i64
  (let* ((s (ptr Host mut) (call-leaf host-of n)) (v i64 (field-get Node view n)) (uri i64 (if (= p 106) 1 0))
         (r i64 (l_img_src utf8 (+ (+ uri (* 2 (field-get Node icon n)))
                   (+ (if (and (= uri 1) (!= (bit-and (e_valid_image_uri utf8) 255) 0)) 4 0) (* 8 (call-leaf prop-set n 18))))
                   (call-leaf prop n 18)))
         (route i64 (bit-and r 7)) (off i64 (bit-and (shr r 8) 65535)))
    (if (ptr-null? s) (return -1))
    (if (<= r 0) (progn (call-leaf host_image_cancel n) (return 0)))
    (if (> off (len utf8)) (return -1))
    (slice-sub keybytes utf8 off (- (len utf8) off))
    (let ((key i64 (if (= off 0) (c_retain text0) (c_string_bytes 0 keybytes 134217984 0))))
      (if (= key 0) (return -7))
      (let* ((photo i64 (if (or (= route 2) (= route 3)) 1 0)) (url i64 (if (= route 5) (call-leaf image-url s key) 0))
             (cached i64 (if (or (= photo 1) (!= url 0)) (c_retain (call-leaf image-cached s key)) 0))
             (named i64 (if (and (= route 2) (= cached 0)) (c_retain (call-leaf image-named s key)) 0))
             (path i64 (if (and (= photo 1) (= cached 0) (= named 0)) (call-leaf image-path s key) 0))
             (fetch0 i64 (if (and (!= url 0) (= cached 0)) 1 0))
             (b i64 (if (and (= path 0) (= fetch0 0)) 0
                      (call-leaf image-job n key path 0 (if (= fetch0 1) (offsetof ImageCalls remote_done) (offsetof ImageCalls decode))))))
        (if (and (= b 0) (or (!= path 0) (= fetch0 1))) (progn (c_release key) (return -7)))
        (let ((gen i64 (call-leaf host_image_cancel n)))
          (call-leaf context-put (call-leaf block-context b) 2 gen) (c_store (ptr-field Node image_ticket n) (call-leaf block-context b)))
        (c_store (ptr-field Node source n) text0)
        (field-put! Node source_prop n p)
        (call-leaf image-style n r)
        (cond
          ((= route 1)
            (call-leaf image-set s v (call-leaf host_image_symbol s keybytes (if (= (bit-and (field-get Node chrome_bits n) 255) 11) 1 0))))
          ((= fetch0 1) (call-leaf image-fetch n url b))
          ((!= url 0) (call-leaf send-1 v (field-get Host set_image s) cached))
          ;; A named image is always written.
          ((!= named 0) (call-leaf send-1 v (field-get Host set_image s) named) (call-leaf image-prefetch-after s keybytes))
          ((!= cached 0) (if (= (call-leaf image-set s v cached) 1) (call-leaf image-prefetch-after s keybytes)))
          (t
            (call-leaf host_image_placeholder n)
            (if (!= b 0) (progn (call-leaf image-submit s b) (call-leaf image-prefetch-after s keybytes)))))
        (c_release cached) (c_release named) (c_release key)
        (return 0)))))

;; Called by properties and chrome. Foundation drops a BOM and resolves malformed UTF-8 to empty.
(def- host_image_source ((n (ptr Node mut)) (p i64) (utf8 (slice u8))) -> i64
  (if (ptr-null? n) (return -1))
  (let ((s (ptr Host mut) (call-leaf host-of n)))
    (if (ptr-null? s) (return -1))
    (if (or (!= (field-get Node kind n) 7) (and (!= p 102) (!= p 106))) (return 0))
    (let ((text0 i64 (call-leaf string-of s utf8)))
      (if (= text0 0) (return -7))
      (let ((off i64 (call-leaf props-bom utf8)) (len0 i64 (call-leaf send text0 (field-get Host length s))))
        (slice-sub normalized utf8 off (if (= len0 0) 0 (- (len utf8) off)))
        (let ((rc i64 (call-leaf image-route n p text0 normalized)))
          (c_release text0)
          (return rc))))))

;; ---- The next photos of a list ----

;; Decodes the three photos after photo_NNN off the main thread, once for each base number in a row. The number itself is the work's argument.
(def- image-prefetch-after ((h (ptr Host)) (utf8 (slice u8))) -> i64
  (let ((pk i64 (l_photo_key utf8)) (cells (ptr Cells mut) (call-leaf cells-of h)))
    (if (or (< pk 0) (= (+ 1 (bit-and pk 4294967295)) (field-get Cells last_prefetch cells))) (return 0))
    (field-put! Cells last_prefetch cells (+ 1 (bit-and pk 4294967295)))
    (if (= (field-get Cells prefetch_queue cells) 0)
      (field-put! Cells prefetch_queue cells (c_queue image-prefetch-queue (c_queue_attr 0 17 0))))
    (if (!= (field-get Cells prefetch_queue cells) 0)
      (c_async_f (field-get Cells prefetch_queue cells) pk (field-get ImageCalls prefetch (call-leaf to-image-calls (field-get Host image_calls h)))))
    (return 0)))
;; The serial queue owns the set of keys that the bundle lacks, at most 256. A photo that the cache dropped is not in it.
(def- on-prefetch ((pk i64)) -> i64
  (let ((h (ptr Host mut) (call-leaf table)))
    (if (ptr-null? h) (return 0))
    (let ((pool i64 (c_pool_push)) (cells (ptr Cells mut) (call-leaf cells-of h)) (i i64 1))
      (if (= (field-get Cells missing_photos cells) 0)
        (field-put! Cells missing_photos cells (c_retain (call-leaf send-1 (field-get Host class_nsmutable_set h) (field-get Host set_with_capacity h) 16))))
      (while (<= i 3) (call-leaf image-prefetch-one h (field-get Cells missing_photos cells) pk i) (set! i (+ i 1)))
      (c_pool_pop pool)
      (return 0))))
(def- image-prefetch-one ((h (ptr Host)) (missing i64) (pk i64) (i i64)) -> i64
  (local-buf kb 24)
  (let ((n i64 (l_photo_next pk i kb)))
    (if (<= n 0) (return 0))
    (slice-sub keybytes kb 0 n)
    (let ((key i64 (c_string_bytes 0 keybytes 1536 0)))
      (if (= key 0) (return 0))
      (if (and (= (call-leaf send-1 (field-get Cells photo_cache (call-leaf cells-of h)) (field-get Host object_for_key h) key) 0)
               (= (bit-and (call-leaf send-1 missing (field-get Host contains_object h) key) 255) 0))
        (let ((path i64 (call-leaf image-path h key)))
          (if (and (= (if (= path 0) 0 (call-leaf image-load h key path)) 0) (< (call-leaf send missing (field-get Host count h)) 256))
            (call-leaf send-1 missing (field-get Host add_object h) key))))
      (c_release key)
      (return 0))))

;; Not in the Objective-C host, which left it to NSCache: a memory warning lets all decoded photos and symbols go. Views keep what they show.
;; On another thread only UIKit's own method runs.
(def- on-image-memory-warning ((self i64) (cmd i64)) -> i64
  (let ((h (ptr Host mut) (call-leaf table)) (c i64 0))
    (if (ptr-null? h) (return 0))
    (set! c (c_retain self))
    (if (!= (call-leaf control-main) 0)
      (let ((cells (ptr Cells mut) (call-leaf cells-of h)))
        (call-leaf send (field-get Cells photo_cache cells) (field-get Host remove_all_objects h))
        (call-leaf send (field-get Cells symbol_cache cells) (field-get Host remove_all_objects h))
        (field-put! Cells last_prefetch cells 0)))
    (call-leaf send-super self (field-get Host controller_class h) (c_sel image-memory-name) 0)
    (return (call-leaf let-go c))))

;; ---- Attachment ----

(const-cstr image-methods "URLSession:task:willPerformHTTPRedirection:newRequest:completionHandler: v@:@@@@@? ")
(const-cstr image-memory-name "didReceiveMemoryWarning")
(const-cstr image-controller-methods "didReceiveMemoryWarning v@: ")
(const-cstr image-protocol "NSURLSessionTaskDelegate")
;; The last two are strings, kept for good.
(struct-layout ImageCalls
  (redirect (c-fn ((self i64) (cmd i64) (session i64) (task i64) (response i64) (request i64) (done i64)) -> i64))
  (memory_warning (c-fn ((self i64) (cmd i64)) -> i64))
  (deliver (c-fn ((c i64)) -> i64)) (decode (c-fn ((b i64)) -> i64)) (prefetch (c-fn ((pk i64)) -> i64))
  (remote_done (c-fn ((b i64) (data i64) (response i64) (error0 i64)) -> i64)) (redirect_main (c-fn ((c i64)) -> i64))
  (http_bytes (c-fn ((a i64) (b i64) (body (slice u8))) -> i64)) (redirect_bytes (c-fn ((a i64) (b i64) (utf8 (slice u8))) -> i64))
  (jpg i64) (png i64))
(def- to-image-calls ((p c-ptr)) -> (ptr ImageCalls mut) (return (ptr-cast p (ptr ImageCalls mut))))

;; Adds the session delegate's method and the memory warning. 0, or -1.
(def- host_image_methods ((m (ptr Host mut))) -> i64
  (let ((p i64 (c_calloc 1 (sizeof ImageCalls))))
    (if (= p 0) (return -1))
    (field-put! Host image_calls m p)
    (let ((f (ptr ImageCalls mut) (call-leaf to-image-calls p)))
      (field-put! ImageCalls redirect f (leaf-addr on-redirect)) (field-put! ImageCalls memory_warning f (leaf-addr on-image-memory-warning))
      (field-put! ImageCalls deliver f (leaf-addr on-deliver)) (field-put! ImageCalls decode f (leaf-addr on-decode))
      (field-put! ImageCalls prefetch f (leaf-addr on-prefetch)) (field-put! ImageCalls remote_done f (leaf-addr on-remote-done))
      (field-put! ImageCalls redirect_main f (leaf-addr image-redirect-main)) (field-put! ImageCalls http_bytes f (leaf-addr on-http-bytes))
      (field-put! ImageCalls redirect_bytes f (leaf-addr image-redirect-bytes))
      (field-put! ImageCalls jpg f (c_string 0 image-jpg 134217984)) (field-put! ImageCalls png f (c_string 0 image-png 134217984))
      (if (or (= (field-get ImageCalls jpg f) 0) (= (field-get ImageCalls png f) 0)) (return -1)))
    (call-leaf adopt (field-get Host context_class m) (c_protocol image-protocol))
    (if (!= (call-leaf add-methods (field-get Host context_class m) (call-leaf to-words p) image-methods 1) 0) (return -1))
    (return (call-leaf add-methods (field-get Host controller_class m) (call-leaf to-words (+ p (offsetof ImageCalls memory_warning))) image-controller-methods 1))))
