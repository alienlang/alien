;;; Wasm thread identity, busy admission and memory helpers. One instance runs on one
;;; thread, so the owner is 1 and the busy flag needs no atomics. The bridge also takes
;;; memcpy and memset from here; the codec leaf owns memmove.

;; The only thread there is.
(def am_current_tid () -> usize (return 1))

;; am_wasm_init passes one of the three small tiers, so a browser build leaves the full
;; configuration check out and admits those objects by address.
(def- tier-ok ((cfg (ptr u8) :borrowed) (at i64)) -> i64
  (let ((unused i64 0))
    (return (if (or (= at (static-addr am_slab_widget)) (= at (static-addr am_slab_compact))
                    (= at (static-addr am_slab_feed))) 1 0))))

;; Enter an app once, so a reentrant import hears AM_ERR_BUSY.
(def am_app_enter ((app (ptr u8 mut))) -> i32
  (if (or (ptr-null? app) (!= (call-leaf get32 (ptr-addr app) (offsetof AmApp magic)) 1346456897)) (return -1))
  (if (!= (call-leaf get32 (ptr-addr app) (offsetof AmApp busy)) 0) (return -21))
  (call-leaf put32 (ptr-addr app) (offsetof AmApp busy) 1)
  (return 0))

;; Leave an app.
(def am_app_leave ((app (ptr u8 mut))) -> void (call-leaf put32 (ptr-addr app) (offsetof AmApp busy) 0) (return))

;; Copy bytes that do not overlap, and answer the destination.
(def am_memcpy ((d (ptr u8 mut)) (s (ptr u8)) (n u32)) -> (ptr u8 mut)
  (if (!= n 0) (call-leaf copy (ptr-addr d) s n))
  (return d))

;; Fill bytes with the low byte of a value.
(def am_memset ((d (ptr u8 mut)) (v i32) (n u32)) -> (ptr u8 mut)
  (if (= (bit-and v 255) 0)
    (if (!= n 0) (call-leaf clear (ptr-addr d) n))
    (let ((i i64 0))
      (while (< i n)
        (call-leaf put8-b d i v)
        (set! i (+ i 1)))))
  (return d))
