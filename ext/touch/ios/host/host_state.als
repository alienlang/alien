;;; ext/touch/ios/host/host_state.als -- The state record of one AMUIKitViewController.
;;;
;;; - It replaces the controller's instance variables. The controller's only variable, _alien, points to it from init to dealloc.
;;; - A method implementation finds it with state-of and returns early on null. The 17 operations get it as their context.
;;; - Main thread only. Everything that must be right during app code holds the controller: see host-hold.

(static-i64 process-table 0)
(static-i64 alien-variable 0)

;; The process table, null before attach. For code that runs without a controller or off the main thread.
(def- table () -> (ptr Host mut) (return (call-leaf to-host (static-get process-table))))
;; Attach calls this last: from now on state-of answers.
(def- publish ((m i64) (variable i64)) -> i64 (static-set! alien-variable variable) (static-set! process-table m) (return 0))
(def- cells-of ((h (ptr Host))) -> (ptr Cells mut) (return (call-leaf to-cells (field-get Host cells h))))

;; The state of a controller, null for 0 and outside init to dealloc.
(def- state-of ((self i64)) -> (ptr Host mut)
  (if (or (= self 0) (= (static-get alien-variable) 0)) (return (null-ptr (ptr Host mut))))
  (return (call-leaf to-host (call-leaf load-word (+ self (static-get alien-variable))))))
(def- state-attach ((self i64) (s i64)) -> i64
  (if (or (= self 0) (= (static-get alien-variable) 0)) (return -1))
  (ptr-put-i64! (call-leaf to-words (+ self (static-get alien-variable))) 0 s)
  (return 0))

;; Keeps the controller, and so the state, while a function runs app code or UIKit code that can end it. let-go takes the result of
;; host-hold, not s: s may be gone once the controller is released.
(def- host-hold ((s (ptr Host))) -> i64 (return (c_retain (field-get Host controller s))))
(def- let-go ((controller i64)) -> i64 (c_release controller) (return 0))

;; A zeroed state for a controller, as an address, 0 without memory. state-attach publishes it once it is complete.
(def- state-new ((controller i64)) -> i64
  (let ((h i64 (static-get process-table)) (s i64 (c_calloc 1 (sizeof Host))))
    (if (or (= h 0) (= s 0)) (progn (c_free s) (return 0)))
    (if (!= (call-leaf getters-prepare (call-leaf to-host h)) 0) (progn (c_free s) (return 0)))
    (c_memcpy s h (offsetof Host controller))
    (let ((t0 (ptr Host mut) (call-leaf to-host s)))
      (field-put! Host controller t0 controller)
      (field-put! Host scale_q4 t0 16))
    (return s)))

;; Releases the n objects from address p on, and leaves zeros. Each word is cleared before its object goes, since that can run app code.
(def- release-words ((p i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (c_store (call-leaf to-words (+ p (* 8 i))) 0)
      (set! i (+ i 1)))
    (return 0)))
;; Frees a state that no controller points to any more, with its registry and every object that it holds.
(def- state-free ((s0 i64)) -> i64
  (if (= s0 0) (return 0))
  (call-leaf registry-clear (call-leaf to-host s0))
  (call-leaf release-words (+ s0 (offsetof Host modals)) 16)
  (call-leaf release-words (+ s0 (offsetof Host root_view)) 10)
  (call-leaf release-words (+ s0 (offsetof Host pool_views)) 192)
  (let ((s (ptr Host mut) (call-leaf to-host s0))) (c_free (field-get Host entries s)))
  (c_free s0)
  (return 0))

;; ---- Shared by all controllers ----

;; The UIColor of an RGBA8888 word, borrowed, from a cache of 64. 0 only if UIKit gives none.
(def- color ((h (ptr Host)) (rgba i64)) -> i64
  (alloca-fixed ch (array f64 4)
    (let* ((key i64 (bit-and rgba 4294967295)) (slot i64 (bit-and (l_rgba_unit (sar (shl rgba 32) 32) ch) 63))
           (hit i64 (call-leaf cached-color (call-leaf cells-of h) slot key)))
      (if (!= hit 0) (return hit))
      (return (call-leaf keep-color (call-leaf cells-of h) slot key
                (call-leaf send-f4 (field-get Host class_uicolor h) (field-get Host color_with_red_green_blue_alpha h)
                  (ptr-load-f64 ch 0) (ptr-load-f64 ch 1) (ptr-load-f64 ch 2) (ptr-load-f64 ch 3)))))))
(def- cached-color ((c (ptr Cells)) (slot i64) (key i64)) -> i64
  (return (if (= (field-at Cells color_keys c slot) key) (field-at Cells colors c slot) 0)))
(def- keep-color ((c (ptr Cells mut)) (slot i64) (key i64) (fresh i64)) -> i64
  (if (= fresh 0) (return 0))
  (let ((old i64 (field-at Cells colors c slot)))
    (field-at-put! Cells color_keys c slot key) (field-at-put! Cells colors c slot (c_retain fresh))
    (c_release old)
    (return fresh)))

;; A view of v's class that is never shown, borrowed. UIKit's defaults differ by class and iOS release: read them here to reset v.
(def- unused-like ((h (ptr Host)) (v i64)) -> i64
  (let ((c (ptr Cells mut) (call-leaf cells-of h)) (class i64 (c_class_of v)))
    (if (= class 0) (return 0))
    (if (= (field-get Cells unused_views c) 0)
      (field-put! Cells unused_views c (call-leaf send (field-get Host class_nsmutable_dictionary h) (field-get Host new h))))
    (let* ((views i64 (field-get Cells unused_views c)) (old i64 (call-leaf send-1 views (field-get Host object_for_key h) class)))
      (if (!= old 0) (return old))
      (let ((fresh i64 (call-leaf send class (field-get Host new h))))
        (if (!= fresh 0) (call-leaf send-2 views (field-get Host set_object_for_key h) fresh class))
        (return (c_autorelease fresh))))))
