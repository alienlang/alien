;;; Turn admission, output records, buffer planning and sticky headers of the browser bridge.
;;; am_wasm_exports.c keeps the exported names and every call into the C core, and pins the offsets used here.
;;; `a` is the live AmApp as u64 words, or NULL without an instance. Pairs of adjacent u32 fields are moved as one
;;; little-endian i64 word. 0 imports, 0 statics.

;; AmWasmTurnState of a live or absent instance: 0 none, 1 no code, 2 ready, 3 measure, 4 patch.
(def am_wasm_s_state ((a (ptr u64))) -> i64
  (if (ptr-null? a) (return 0))
  (let ((turn i64 (bit-and (ptr-load-u64 a 24404) 3)))
    (if (!= turn 0) (return (+ turn 2)))
    (return (+ 1 (bit-and 1 (if (= (bit-and (ptr-load-u64 a 24133) 1) 0) (ptr-load-u64 a 24103) (ptr-load-u64 a 24118)))))))

;; Admit one call and clear the output record. `need` is a mask of accepted states (1 << state), and mask bit 0 also
;; refuses unacknowledged effects. A state outside the mask returns `busy`, or -1 before code is loaded. `bad` rejects
;; the call's own arguments last. A rejected call keeps the record. The effects flag is a bool byte and `need` < 256.
(def am_wasm_s_admit ((a (ptr u64)) (o (ptr i64 mut)) (need i64) (busy i64) (bad i64)) -> i64
  (if (ptr-null? a) (return -1))
  (let ((st i64 (call-leaf am_wasm_s_state a)))
    (if (= (bit-and need (shl 1 st)) 0) (return (if (= st 1) -1 busy)))
    (if (!= (bit-and need (shr (ptr-load-u64 a 24135) 16)) 0) (return -17))
    (if (!= bad 0) (return -1))
    (ptr-put-i64! o 0 0) (ptr-put-i64! o 1 0) (ptr-put-i64! o 2 0) (ptr-put-i64! o 3 0)
    (return 0)))

;; Publish the envelope `e` of a pending patch (2) or measure round (1) in the cleared record: flags 1 or 2, token,
;; span and (measure_env_gen, code_epoch) or (measure_env_gen, u16 round). The core zeroes the reserved bits after
;; round; the mask keeps them out of meta1 if they ever carry data.
(def am_wasm_s_pending ((o (ptr i64 mut)) (rc i64) (e (ptr i64))) -> i64
  (let ((m i64 (ptr-load-i64 e 1)))
    (ptr-put-i64! o 0 (shl (- 3 rc) 32))
    (ptr-put-i64! o 1 (ptr-load-i64 e 0))
    (ptr-put-i64! o 2 (ptr-load-i64 e 2))
    (ptr-put-i64! o 3 (if (= rc 2) (bit-or (shl m 32) (shr m 32)) (bit-and m 281474976710655)))
    (return 0)))

;; Pinned header over the first n packed (id, top, height) i64 records of b, which holds 256. 1 stores the id and the
;; push-up offset in q, 0 pins nothing, -1 rejects the batch. Coordinates lie in [-lim, lim]. Tops ascend, so one pass
;; both validates the batch and finds the header.
(def am_wasm_s_sticky ((b (slice u8)) (n i64) (y i64) (lim i64) (q (ptr i64 mut))) -> i64
  (if (or (< y (neg lim)) (> y lim)) (return -1))
  (if (= n 0) (return 0))
  (let ((p i64 0) (last i64 (- (* n 24) 24)) (prev i64 (neg lim)) (next i64 (+ lim lim)) (id i64 0) (h i64 -1))
    (if (or (< (len b) 6144) (> last 6120)) (return -1))
    (while (<= p last)
      (slice-sub r b p 24)
      (let ((top i64 (load-u64 r 8)) (hh i64 (load-u64 r 16)))
        (if (or (< top prev) (> top lim) (u> hh 1000000000)) (return -1))
        (set! prev top)
        (if (<= top y)
          (progn (set! id (load-u64 r 0)) (set! h hh))
          (if (< top next) (set! next top))))
      (set! p (+ p 24)))
    (if (< h 0) (return 0))
    (let ((push i64 (- (- next y) h)))
      (ptr-put-i64! q 0 id)
      (ptr-put-i64! q 1 (bit-and push (sar push 63))))
    (return 1)))

;; Place the bytecode, event and measure buffers after the slab, inside the first `pages` pages, and grow memory to
;; hold them. The event buffer takes the room left, at least one sticky batch; the core rejects batches over 1 MiB.
;; `p` receives the three addresses, then the three capacities. Returns the slab base, or 0 when out of memory.
(def am_wasm_s_plan ((p (ptr i64 mut)) (slab i64) (bc_max i64) (pages i64)) -> i64
  (let* ((base i64 (bit-and (+ (wasm-heap-base) 15) -16)) (bc i64 (+ base slab)) (ev i64 (+ bc bc_max))
         (room i64 (- (shl pages 16) (+ ev 6168))) (have i64 (wasm-memory-size)))
    (if (< room 6144) (return 0))
    (if (and (> pages have) (< (wasm-memory-grow (- pages have)) 0)) (return 0))
    (ptr-put-i64! p 0 (bit-or bc (shl ev 32)))
    (ptr-put-i64! p 1 (bit-or (+ ev room) (shl bc_max 32)))
    (ptr-put-i64! p 2 (bit-or room (shl 6168 32)))
    (return base)))

;; Address of a lazily grown region past the live tier's `end`, or 0 when memory cannot grow. A region `at` kept from
;; an earlier instance is reused only if it lies past `end`. Memory reaches `end` since init, and grow returns its old size.
(def am_wasm_s_region ((at i64) (end i64) (pages i64)) -> i64
  (if (>= at end) (return at))
  (let ((old i64 (wasm-memory-grow pages)))
    (return (if (< old 0) 0 (shl old 16)))))
