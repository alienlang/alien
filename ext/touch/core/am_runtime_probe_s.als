;;; Internal runtime entrypoints for the native trace.
;;; The internal entrypoints the runtime trace calls, with the signatures it has always
;;; used. Only RUNTIME_PROBE=1 joins this file, so no shipping object carries them.

;; Whether a committed turn issued an effect.
(def async_committed ((app (ptr u8 mut)) (kind u32) (id u32)) -> u32
  (return (call-leaf async-ok (ptr-addr app) (bit-and kind 255) id)))
;; Retire an effect from a turn's staged queue.
(def async_remove ((turn (ptr u8 mut)) (kind u32) (id u32)) -> u32
  (return (call-leaf async-rm (ptr-addr turn) (bit-and kind 255) id)))
;; Index the committed nodes.
(def nidx_build ((app (ptr u8 mut)) (ix (ptr u8 mut))) -> i32
  (return (call-leaf nbuild (ptr-addr app) ix)))
;; Find a committed node.
(def nidx_find ((ix (ptr u8 mut)) (id u32)) -> (ptr u8 mut) (return (call-leaf ptr-of (call-leaf nfind ix id))))
;; The handler a node binds.
(def tnode_binding ((tb (ptr u8 mut)) (n (ptr u8 mut)) (kind u32)) -> u32
  (return (call-leaf binding (ptr-addr tb) (ptr-addr n) (bit-and kind 255))))
;; Check measure replies.
(def measures_validate ((app (ptr u8 mut)) (token u64) (b (ptr u8)) (n usize)) -> i32
  (return (call-leaf meas-ok (ptr-addr app) token b n)))
;; Try the in-place scroll path.
(def try_fast_intra_window_scroll ((app (ptr u8 mut)) (patch (ptr u8 mut)) (rc (ptr u64 mut))) -> u32
  (let-mv ((hit i64) (out i64)) (call-leaf fast (ptr-addr app) (ptr-addr patch))
    (if (= hit 1) (ptr-put-u32! (ptr-cast (ptr-cast rc c-ptr) (ptr u32 mut)) 0 out))
    (return hit)))
;; Process one user-interface event.
(def process_ui_event ((app (ptr u8 mut)) (ix (ptr u8 mut)) (n (ptr u8 mut)) (r (ptr u8 mut)) (fire u32)
                       (state (ptr u64 mut))) -> i32
  (let-mv ((rc i64) (v i64)) (call-leaf ui-event (ptr-addr app) ix (ptr-addr n) (ptr-addr r) (bit-and fire 255) (call-leaf out-get state))
    (call-leaf out state v) (return rc)))
