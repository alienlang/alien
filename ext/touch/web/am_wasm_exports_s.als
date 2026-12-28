;;; Touch browser bridge policy and record marshalling. C pins the Wasm32 record layouts.
;;; All entries are allocation-free and use only caller-owned memory.

;; AmWasmTurnState: 0 none, 1 no code, 2 ready, 3 measure, 4 patch.
(def am_wasm_s_state ((a (ptr u64))) -> i64
  (if (ptr-null? a) (return 0))
  (let ((turn i64 (bit-and (ptr-load-u64 a 24404) 3)))
    (if (!= turn 0) (return (+ turn 2)))
    (let ((code i64 (bit-and (ptr-load-u64 a 24133) 1)))
      (return (+ 1 (bit-and 1 (ptr-load-u64 a (+ 24103 (* code 15)))))))))

;; Evaluate the operation's arguments after the turn and effects checks have passed.
;; x and y are zero-extended u32 values except for the full-width token in operations 1..3.
;; b holds the bytecode, event and measure buffer capacities at 3, 4 and 5.
(def- bad-args ((a (ptr u64)) (b (ptr u32)) (op i64) (x i64) (y i64)) -> i64
  (let ((events i64 (ptr-load-u32 b 4)))
    ;; Measures, commit and abort name the pending token. An abort reason is 1 or 2.
    (if (u<= (- op 1) 2)
      (return (if (or (!= x (ptr-load-u64 a 24406))
                      (and (= op 1) (u> y (ptr-load-u32 b 5)))
                      (and (= op 3) (u> (- y 1) 1))) 1 0)))
    ;; Recovery needs a tree, and readiness has no arguments.
    (if (= op 4) (return (if (= (bit-and (ptr-load-u64 a 24135) 255) 0) 1 0)))
    (if (= op 5) (return 0))
    ;; A step and both stream feeds, of which only the second refuses an empty span.
    (if (or (= op 0) (>= op 10)) (return (if (or (u> x events) (and (= op 11) (= x 0))) 1 0)))
    ;; A delta, then load, reload with a viewport event, and replay.
    (if (= op 8) (return (if (or (= x 0) (= y 0) (u> (+ x y) events)) 1 0)))
    (return (if (or (u> x (ptr-load-u32 b 3)) (and (= op 7) (u> y events)) (and (= op 9) (= y 0))) 1 0))))

;; Reject in state/effects/argument order, preserving every byte of the old output on rejection.
;; Operations are in the order of AmWasmOp. Five bits each, from operation 0 up, hold the allowed
;; states in bits 1..4 (no code, ready, measure, patch) and in bit 0 whether in-flight effects
;; block the call, so 0x05 means ready only and blocked by effects.
(def am_wasm_s_admit ((a (ptr u64)) (o (ptr i64 mut)) (b (ptr u32)) (op i64) (x i64) (y i64)) -> i64
  (if (ptr-null? a) (return -1))
  (let ((need i64 (bit-and (shr 0xf78a428885c4105 (* op 5)) 31)) (st i64 (call-leaf am_wasm_s_state a)))
    (if (= (bit-and need (shl 1 st)) 0)
      (return (cond ((or (= st 1) (u<= (- op 1) 2) (>= op 10)) -1)
                    ((= op 6) -21)
                    (else -16))))
    (if (!= (bit-and (bit-and need 1) (shr (ptr-load-u64 a 24135) 16)) 0) (return -17))
    (if (!= (call-leaf bad-args a b op x y) 0) (return -1))
    (ptr-put-i64! o 0 0) (ptr-put-i64! o 1 0) (ptr-put-i64! o 2 0) (ptr-put-i64! o 3 0)
    (return 0)))

;; Return a tier's page count after busy/profile/tier validation. Packed page counts for the
;; widget, compact, and feed tiers are [23, 59, 116] (dev), [22, 57, 110] (release), [22, 46, 94] (AOT).
(def am_wasm_s_tier ((a (ptr u32)) (profile i64) (tier i64) (mode i64)) -> i64
  (if (not (ptr-null? a)) (return -21))
  (if (or (u> profile 2) (u> tier 2)) (return -1))
  (let ((pages i64 (cond ((= mode 0) 7617303) ((= mode 1) 7223574) (else 6172182))))
    (return (bit-and (shr pages (shl tier 3)) 255))))

;; Set the first pending-token epoch above the 32-bit boundary, and fold the host's random number into the seed of the text
;; hash. It shares a word with the measuring environment, which is still zero.
(def am_wasm_s_seed ((a (ptr u64 mut)) (random i64)) -> i64
  (ptr-put-u64! a 34 (shl (bit-xor random (shr random 32)) 32))
  (ptr-put-u64! a 24403 (bit-or (ptr-load-u64 a 24403) 4294967296))
  (return 0))

;; Read a live buffer's address or capacity. Uninitialized instances expose neither.
(def am_wasm_s_buffer ((a (ptr u32)) (b (ptr u32)) (k i64) (cap i64)) -> i64
  (if (or (ptr-null? a) (u>= k 3)) (return 0))
  (return (ptr-load-u32 b (+ k (* cap 3)))))

;; Pack an envelope's pointer/length and reorder its metadata for the browser.
(def- publish-pending ((o (ptr i64 mut)) (rc i64) (e (ptr i64))) -> i64
  (let ((m i64 (ptr-load-i64 e 1)))
    (ptr-put-i64! o 0 (bit-or rc (shl (- 3 rc) 32)))
    (ptr-put-i64! o 1 (ptr-load-i64 e 0))
    (ptr-put-i64! o 2 (ptr-load-i64 e 2))
    (ptr-put-i64! o 3 (if (= rc 2) (bit-or (shl m 32) (shr m 32)) (bit-and m 281474976710655))))
  (return rc))

;; Publish the pending envelope, if any, then write the 32-bit status.
(def am_wasm_s_pending ((o (ptr i64 mut)) (rc i64) (patch (ptr i64)) (measure (ptr i64))) -> i64
  (if (= rc 2) (return (call-leaf publish-pending o rc patch)))
  (if (> rc 0) (return (call-leaf publish-pending o rc measure)))
  (ptr-put-i64! o 0 (bit-and rc 4294967295))
  (return rc))

;; Publish successful spans and metadata. An empty effects read publishes no span or epoch.
(def am_wasm_s_output ((o (ptr i64 mut)) (rc i64) (flags i64) (addr i64) (n i64) (meta0 i64) (meta1 i64)) -> i64
  (ptr-put-i64! o 0 (bit-and rc 4294967295))
  (if (and (= rc 0) (or (= flags 0) (!= n 0)))
    (progn
      (ptr-put-i64! o 0 (shl flags 32))
      (ptr-put-i64! o 2 (bit-or addr (shl n 32)))
      (ptr-put-i64! o 3 (bit-or meta0 (shl meta1 32)))))
  (return rc))

;; On a failed replay report the count and one-based failure index (0 means no failed turn).
(def am_wasm_s_replay ((o (ptr i64 mut)) (rc i64) (rep (ptr u32))) -> i64
  (if (< rc 0)
    (ptr-put-i64! o 3 (bit-or (ptr-load-u32 rep 0) (shl (+ (ptr-load-u32 rep 1) 1) 32))))
  (return rc))

;; Validate app-supplied AOT metadata before editing the Wasm32 vtable.
;; render-row is a 0/1 presence flag, stored in the slot reserved for the C function pointer.
(def am_wasm_s_aot ((vt (ptr u32 mut)) (base i64) (off i64) (n i64) (cap i64) (row i64)) -> i64
  (if (or (u> row 1) (u> cap 4294967295) (u> off 65536) (u> n (- 65536 off))) (return -1))
  (ptr-put-u32! vt 0 1)
  (ptr-put-u32! vt 1 cap)
  (ptr-put-u32! vt 4 (+ base off))
  (ptr-put-u32! vt 5 n)
  (ptr-put-u32! vt 10 row)
  (return 0))

;; Reject out-of-range spring properties and formats before narrowing them to u8.
(def am_wasm_s_spring_valid ((pk i64) (fmt i64)) -> i64
  (return (if (and (u<= pk 255) (u<= fmt 1)) 1 0)))

;; The handle's low half is the slot and the high half is its generation. Invalid handles encode as zero.
(def am_wasm_s_handle ((slot i64) (gen i64)) -> i64
  (return (if (and (u< slot 64) (!= gen 0)) (bit-or slot (shl gen 16)) 0)))

;; Check the list count before reserving memory.
(def am_wasm_s_varlist_valid ((a (ptr u32)) (count i64)) -> i64
  (return (if (and (not (ptr-null? a)) (!= count 0) (u<= count 4096)) 1 0)))

;; Widen the packed row range to the first two words of the JS result.
(def am_wasm_s_window ((q (ptr i64 mut)) (rc i64)) -> i64
  (let ((pair i64 (ptr-load-i64 q 1)))
    (ptr-put-i64! q 0 (bit-and pair 4294967295))
    (ptr-put-i64! q 1 (shr pair 32)))
  (return rc))

;; Return the clearable byte count for a list allocation that has not been overtaken by a larger tier.
(def am_wasm_s_varlist_clear ((at i64) (end i64)) -> i64
  (return (if (and (!= at 0) (u>= at end)) 49160 0)))

;; Select a stage action for a recording tape and replace the pending event.
;; Return -1 to stop recording, 0 to skip the copy, or n to copy into pending.
(def am_wasm_s_tape_stage ((tape (ptr u64 mut)) (words (ptr u32 mut)) (recording i64) (rc i64)
                           (n i64) (patch (ptr u64)) (measure (ptr u64))) -> i64
  (if (= recording 0) (return 0))
  (ptr-put-u32! words 49290 0)
  (if (and (!= rc 1) (!= rc 2)) (return 0))
  (if (or (= n 0) (u> n 65536)) (return -1))
  (ptr-put-u64! tape 24644 (if (= rc 2) (ptr-load-u64 patch 0) (ptr-load-u64 measure 0)))
  (ptr-put-u32! words 49290 n)
  (return n))

;; Consume the staged event once. Only a matching commit can record it.
(def am_wasm_s_tape_commit ((tape (ptr u64)) (words (ptr u32 mut)) (recording i64) (token i64)) -> i64
  (if (= recording 0) (return 0))
  (let ((n i64 (ptr-load-u32 words 49290)))
    (ptr-put-u32! words 49290 0)
    (return (if (or (= n 0) (!= token (ptr-load-u64 tape 24644))) 0 n))))

;; Access dev tape checkpoint presence (for replay) or recorded turn count.
(def am_wasm_s_tape_info ((tape (ptr u32)) (count i64)) -> i64
  (if (ptr-null? tape) (return 0))
  (return (if (= count 0) (bit-and (ptr-load-u32 tape 32773) 1) (ptr-load-u32 tape 49286))))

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
