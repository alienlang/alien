;;; Browser-only records. The engine ABI records are in core/am_layouts.als.

;; meta0 is measure generation or effects code epoch; meta1 is patch code epoch or measure round.
(struct-layout AmWasmOut (status i32) (flags u32) (pending_token u64) (ptr u32) (len u32) (meta0 u32) (meta1 u32))

(struct-layout AmWasmBuffers (ptrs (array u32 3)) (caps (array u32 3)))

(struct-layout AmWasmDevTape (tape AmDevTape) (pending_token u64) (pending_len u32)
  (pending (array u8 @AM_DEV_TAPE_BUF_BYTES@)))

;; A window starts one word into the browser's six-word result; the first two
;; words are then replaced with the widened row indices.
(struct-layout AmWasmWindow (first i64) (window AmVarListWindow))

(struct-layout AmWasmAnimResults (items (array AmAnimOut @AM_ANIM_MAX_SLOTS@)))

(struct-layout AmWasmStreamResult (ptr u32) (len u32) (epoch u32) (seq u32))

;; Fixed storage for 4096 heights and their one-based Fenwick tree.
(struct-layout AmWasmVarListStorage (heights (array i32 4096)) (bit (array i64 4097)))
