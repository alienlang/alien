;;; Wasm linear-memory boundaries. The linker supplies the heap start.

;; Place the bytecode, event and measure buffers after the slab, inside the first `pages` pages, and grow memory to
;; hold them. The event buffer takes the room left, at least one sticky batch; the core rejects batches over 1 MiB.
;; `p` receives the three addresses, then the three capacities. Returns the slab base, or 0 when out of memory.
(def am_wasm_s_plan ((p (ptr i64 mut)) (slab i64) (bc_max i64) (pages i64)) -> i64
  (let* ((base i64 (bit-and (+ (wasm-heap-base) 15) -16)) (bc i64 (+ base slab)) (ev i64 (+ bc bc_max))
         (room i64 (- (shl pages 16) (+ ev (+ @AM_AMMR_HDR_SIZE@ (* 12 @AM_MAX_MEASURE_BATCH@))))) (have i64 (wasm-memory-size)))
    (if (< room (* @AM_MAX_LAZY_ROWS@ (sizeof AmPrimSection))) (return 0))
    (if (and (> pages have) (< (wasm-memory-grow (bit-and (- pages have) 65535)) 0)) (return 0))
    (ptr-put-i64! p 0 (bit-or bc (shl ev 32)))
    (ptr-put-i64! p 1 (bit-or (+ ev room) (shl bc_max 32)))
    (ptr-put-i64! p 2 (bit-or room (shl (+ @AM_AMMR_HDR_SIZE@ (* 12 @AM_MAX_MEASURE_BATCH@)) 32)))
    (return base)))

;; Load or reserve a lazily grown region past the live tier's `end`, or 0 when memory cannot grow. A region `at` kept from
;; an earlier instance is reused only if it lies past `end`. Memory reaches `end` since init, and grow returns its old size.
(def am_wasm_s_region ((slot (ptr u32 mut)) (end i64) (pages i64)) -> i64
  (let ((at i64 (ptr-load-u32 slot 0)))
    (if (u>= at end) (return at)))
  (let ((old i64 (wasm-memory-grow (bit-and pages 65535))))
    (if (< old 0) (return 0))
    (let ((at i64 (shl old 16)))
      (if (!= at 0) (ptr-put-u32! slot 0 (bit-and at 4294967295)))
      (return at))))
