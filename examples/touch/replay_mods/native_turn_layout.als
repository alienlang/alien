;;; Layout facts and preset addresses for the native Alien reference drivers.
;;; Compile with the shared engine layouts. The linker resolves the shipped presets.

(extern-data feed "AM_SLAB_FEED")

;; Return the address of the selected slab configuration.
(def am_native_feed_preset () -> c-ptr
  (return (extern-addr feed)))

;; Sizes and offsets of the two envelopes passed to the turn API.
(def am_native_turn_layout ((k i64)) -> i64
  (return (cond ((= k 0) (sizeof AmPatchEnvelope)) ((= k 1) (sizeof AmMeasureEnvelope))
                ((= k 2) (offsetof AmPatchEnvelope pending_token)) ((= k 3) (offsetof AmPatchEnvelope patch_bytes))
                ((= k 4) (offsetof AmPatchEnvelope patch_len)) ((= k 5) (offsetof AmMeasureEnvelope pending_token))
                ((= k 6) (offsetof AmMeasureEnvelope ammq_bytes)) ((= k 7) (offsetof AmMeasureEnvelope ammq_len))
                ((= k 8) (offsetof AmMeasureEnvelope round)) (t (offsetof AmMeasureEnvelope measure_env_gen)))))

;; Give the driver the fields it fills before invoking the engine event encoder.
(def am_native_event_layout ((k i64)) -> i64
  (return (cond ((= k 0) (sizeof AmEvRec)) ((= k 1) (offsetof AmEvRec kind)) ((= k 2) (offsetof AmEvRec str_len))
                ((= k 3) (offsetof AmEvRec target_node_id)) ((= k 4) (offsetof AmEvRec handler_id))
                ((= k 5) (offsetof AmEvRec arg0)) ((= k 6) (offsetof AmEvRec arg1)) ((= k 7) (offsetof AmEvRec arg2))
                ((= k 8) (offsetof AmEvRec arg3)) ((= k 9) (offsetof AmEvRec aux_seq)) (t (offsetof AmEvRec str)))))
