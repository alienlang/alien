;;; Touch browser bridge policy and record marshalling. The build supplies the shared ABI layouts.
;;; All entries are allocation-free and use only caller-owned memory.

;; AmWasmTurnState: 0 none, 1 no code, 2 ready, 3 measure, 4 patch.
(def am_wasm_s_state ((a (ptr u64))) -> i64
  (if (ptr-null? a) (return 0))
  (let ((turn i64 (bit-and (ptr-load-u64 a (shr (offsetof AmApp turn_state) 3)) 3)))
    (if (!= turn @AM_TURN_IDLE@) (return (+ turn (- 3 @AM_TURN_MEASURE@))))
    (let ((code i64 (ptr-load-u64 a (shr (+ (offsetof AmApp code) (offsetof AmCodeSlot loaded)) 3))))
      (if (!= (bit-and (ptr-load-u64 a (shr (offsetof AmApp code_active) 3)) 1) 0)
        (set! code (ptr-load-u64 a (shr (+ (offsetof AmApp code) (+ (sizeof AmCodeSlot) (offsetof AmCodeSlot loaded))) 3))))
      (return (+ 1 (bit-and 1 code))))))

;; Reject in state/effects/argument order, preserving every byte of the old output on rejection.
;; Operations are in the order of AmWasmOp. Five bits each, from operation 0 up, hold the allowed
;; states in bits 1..4 (no code, ready, measure, patch) and in bit 0 whether in-flight effects
;; block the call, so 0x05 means ready only and blocked by effects.
;; The mask stops the invalid turn state 3, which reads as state 5, from using the next operation's bits.
;; x and y are zero-extended u32 values except for the full-width token in operations 1..3.
;; b holds the bytecode, event and measure buffer capacities at 3, 4 and 5.
;; Every rejection with -1 falls through to the last line.
(def am_wasm_s_admit ((a (ptr u64)) (o (ptr i64 mut)) (b (ptr u32)) (op i64) (x i64) (y i64)) -> i64
  (if (not (ptr-null? a))
    (let ((st i64 (call-leaf am_wasm_s_state a)) (need i64 (bit-and (shr 0xf78a428885c4105 (* op 5)) 31)))
      (if (= (bit-and need (shl 1 st)) 0)
        (if (and (!= st 1) (u> (- op 1) 2) (< op 10)) (return (if (= op 6) @AM_ERR_BUSY@ @AM_ERR_PENDING@)))
        (progn
          (if (!= (bit-and (bit-and need (shr (ptr-load-u64 a (shr (offsetof AmApp unacked_effects) 3)) (* 8 (bit-and (offsetof AmApp unacked_effects) 7)))) 1) 0)
            (return @AM_ERR_EFFECTS_PENDING@))
          (let ((events i64 (ptr-load-u32 b (+ (shr (offsetof AmWasmBuffers caps) 2) 1))))
            (if (cond
                  ;; Measures, commit and abort name the pending token. An abort reason is 1 or 2.
                  ((u<= (- op 1) 2)
                    (not (or (!= x (ptr-load-u64 a (shr (+ (offsetof AmApp turn) (offsetof AmTurn token)) 3)))
                             (and (= op 1) (u> y (ptr-load-u32 b (+ (shr (offsetof AmWasmBuffers caps) 2) 2))))
                             (and (= op 3) (u> (- y @AM_ABORT_VALIDATION@) (- @AM_ABORT_HOST_RESET@ @AM_ABORT_VALIDATION@))))))
                  ;; Recovery needs a tree, and readiness has no arguments.
                  ((= op 4) (!= (bit-and (ptr-load-u64 a (shr (offsetof AmApp has_tree) 3)) 255) 0))
                  ((= op 5) (= 0 0))
                  ;; A step and both stream feeds, of which only the second refuses an empty span.
                  ((or (= op 0) (>= op 10)) (not (or (u> x events) (and (= op 11) (= x 0)))))
                  ;; A delta, then load, reload with a viewport event, and replay.
                  ((= op 8) (not (or (= x 0) (= y 0) (u> (+ x y) events))))
                  (else (not (or (u> x (ptr-load-u32 b (shr (offsetof AmWasmBuffers caps) 2))) (and (= op 7) (u> y events)) (and (= op 9) (= y 0))))))
              (progn
                (ptr-put-i64! o (shr (offsetof AmWasmOut status) 3) 0)
                (ptr-put-i64! o (shr (offsetof AmWasmOut pending_token) 3) 0)
                (ptr-put-i64! o (shr (offsetof AmWasmOut ptr) 3) 0)
                (ptr-put-i64! o (shr (offsetof AmWasmOut meta0) 3) 0)
                (return 0))))))))
  (return @AM_ERR_INVALID@))

;; Return a tier's page count after busy/profile/tier validation. Packed page counts for the
;; widget, compact, and feed tiers are [23, 59, 121] (dev), [22, 57, 110] (release), [22, 46, 94] (AOT).
;; The dev feed tier carries five extra pages so the event buffer can hold a base bytecode
;; plus its patch of at least 512 KiB.
(def am_wasm_s_tier ((a (ptr u32)) (profile i64) (tier i64) (mode i64)) -> i64
  (if (not (ptr-null? a)) (return @AM_ERR_BUSY@))
  (if (or (u> profile @AM_PROFILE_MAX@) (u> tier 2)) (return @AM_ERR_INVALID@))
  (let ((pages i64 6172182))
    (if (= mode 1) (set! pages 7223574))
    (if (= mode 0) (set! pages 7944983))
    (return (bit-and (shr pages (shl tier 3)) 255))))

;; Set the first pending-token epoch above the 32-bit boundary, and fold the host's random number into the seed of the text
;; hash. It shares a word with the measuring environment, which is still zero.
(def am_wasm_s_seed ((a (ptr u64 mut)) (random i64)) -> i64
  (ptr-put-u64! a (shr (offsetof AmApp mcache_env_gen) 3) (shl (bit-xor random (shr random 32)) 32))
  (ptr-put-u64! a (shr (offsetof AmApp next_token) 3) (bit-or (ptr-load-u64 a (shr (offsetof AmApp next_token) 3)) 4294967296))
  (return 0))

;; Read a live buffer's address or capacity. Uninitialized instances expose neither. The
;; three capacities follow the three addresses.
(def am_wasm_s_buffer ((a (ptr u32)) (b (ptr u32)) (k i64) (cap i64)) -> i64
  (if (or (ptr-null? a) (u>= k (countof AmWasmBuffers ptrs))) (return 0))
  (return (ptr-load-u32 b (+ k (+ cap (shl cap 1))))))

;; Type the address of an envelope. The second word is unused.
(def- as-words ((addr i64)) -> (values (ptr i64) i64) (return (values addr 0)))

;; Write the 32-bit status. For a pending turn, also pack its envelope's pointer/length and reorder the metadata for
;; the browser. Choosing the envelope by address first leaves one copy of the publishing code. The metadata is read
;; before the first store, so a null envelope traps with the output untouched.
(def am_wasm_s_pending ((o (ptr i64 mut)) (rc i64) (patch (ptr i64)) (measure (ptr i64))) -> i64
  (if (> rc @AM_OK@)
    (let-mv ((e (ptr i64)) (_z i64)) (call-leaf as-words (if (= rc @AM_STATUS_PATCH_PENDING@) (ptr-addr patch) (ptr-addr measure)))
      (let ((m i64 (ptr-load-i64 e (shr (offsetof AmPatchEnvelope code_epoch) 3))))
        (ptr-put-i64! o (shr (offsetof AmWasmOut status) 3) (bit-or rc (shl (- 3 rc) 32)))
        (ptr-put-i64! o (shr (offsetof AmWasmOut pending_token) 3) (ptr-load-i64 e (shr (offsetof AmPatchEnvelope pending_token) 3)))
        (ptr-put-i64! o (shr (offsetof AmWasmOut ptr) 3) (ptr-load-i64 e (shr (offsetof AmPatchEnvelope patch_bytes) 3)))
        (ptr-put-i64! o (shr (offsetof AmWasmOut meta0) 3)
          (if (= rc @AM_STATUS_PATCH_PENDING@) (bit-or (shl m 32) (shr m 32)) (bit-and m 281474976710655)))))
    (ptr-put-i64! o (shr (offsetof AmWasmOut status) 3) (bit-and rc 4294967295)))
  (return rc))

;; Publish successful spans and metadata. An empty effects read publishes no span or epoch.
(def am_wasm_s_output ((o (ptr i64 mut)) (rc i64) (flags i64) (addr i64) (n i64) (meta0 i64) (meta1 i64)) -> i64
  (ptr-put-i64! o (shr (offsetof AmWasmOut status) 3) (bit-and rc 4294967295))
  (if (and (= rc @AM_OK@) (or (= flags 0) (!= n 0)))
    (progn
      (ptr-put-i64! o (shr (offsetof AmWasmOut status) 3) (shl flags 32))
      (ptr-put-i64! o (shr (offsetof AmWasmOut ptr) 3) (bit-or addr (shl n 32)))
      (ptr-put-i64! o (shr (offsetof AmWasmOut meta0) 3) (bit-or meta0 (shl meta1 32)))))
  (return rc))

;; On a failed replay report the count and one-based failure index (0 means no failed turn).
(def am_wasm_s_replay ((o (ptr i64 mut)) (rc i64) (rep (ptr u32))) -> i64
  (if (< rc 0)
    (ptr-put-i64! o (shr (offsetof AmWasmOut meta0) 3) (bit-or (ptr-load-u32 rep (shr (offsetof AmTapeReplayReport turns_replayed) 2)) (shl (+ (ptr-load-u32 rep (shr (offsetof AmTapeReplayReport failed_turn_idx) 2)) 1) 32))))
  (return rc))

;; Validate app-supplied AOT metadata before editing the Wasm32 vtable.
;; render-row is a 0/1 presence flag, stored in the slot reserved for the C function pointer.
(def am_wasm_s_aot ((vt (ptr u32 mut)) (base i64) (off i64) (n i64) (cap i64) (row i64)) -> i64
  (if (or (u> row 1) (u> cap 4294967295) (u> off 65536) (u> n (- 65536 off))) (return @AM_ERR_INVALID@))
  (ptr-put-u32! vt (shr (offsetof AmAotVTable abi_version) 2) 1)
  (ptr-put-u32! vt (shr (offsetof AmAotVTable cap_mask) 2) cap)
  (ptr-put-u32! vt (shr (offsetof AmAotVTable schema_desc) 2) (+ base off))
  (ptr-put-u32! vt (shr (offsetof AmAotVTable schema_desc_len) 2) n)
  (ptr-put-u32! vt (shr (offsetof AmAotVTable fn_render_row) 2) row)
  (return 0))

;; Reject out-of-range spring properties and formats before narrowing them to u8. The formats are AM_ANIM_FMT_Q4 (0)
;; and AM_ANIM_FMT_Q8 (1).
(def am_wasm_s_spring_valid ((pk i64) (fmt i64)) -> i64
  (return (if (= (bit-or (shr pk 8) (shr fmt 1)) 0) 1 0)))

;; The handle's low half is the slot and the high half is its generation. Invalid handles encode as zero.
(def am_wasm_s_handle ((slot i64) (gen i64)) -> i64
  (if (or (u>= slot @AM_ANIM_MAX_SLOTS@) (= gen 0)) (return 0))
  (return (bit-or slot (shl gen 16))))

;; Check the list count before reserving memory.
(def am_wasm_s_varlist_valid ((a (ptr u32)) (count i64)) -> i64
  (if (or (ptr-null? a) (= count 0)) (return 0))
  (return (if (u<= count (countof AmWasmVarListStorage heights)) 1 0)))

;; Widen the packed row range to the first two words of the JS result.
(def am_wasm_s_window ((q (ptr i64 mut)) (rc i64)) -> i64
  (let ((pair i64 (ptr-load-i64 q (shr (+ (offsetof AmWasmWindow window) (offsetof AmVarListWindow first_idx)) 3))))
    (ptr-put-i64! q (shr (offsetof AmWasmWindow first) 3) (bit-and pair 4294967295))
    (ptr-put-i64! q (shr (offsetof AmWasmWindow window) 3) (shr pair 32)))
  (return rc))

;; Return the clearable byte count for a list allocation that has not been overtaken by a larger tier.
(def am_wasm_s_varlist_clear ((at i64) (end i64)) -> i64
  (if (= at 0) (return 0))
  (return (if (u>= at end) (sizeof AmWasmVarListStorage) 0)))

;; Select a stage action for a recording tape and replace the pending event.
;; Return -1 to stop recording, 0 to skip the copy, or n to copy into pending.
(def am_wasm_s_tape_stage ((tape (ptr u64 mut)) (words (ptr u32 mut)) (recording i64) (rc i64)
                           (patch (ptr u64)) (measure (ptr u64)) (n i64)) -> i64
  (if (= recording 0) (return 0))
  (ptr-put-u32! words (shr (offsetof AmWasmDevTape pending_len) 2) 0)
  (if (and (!= rc @AM_STATUS_MEASURE_PENDING@) (!= rc @AM_STATUS_PATCH_PENDING@)) (return 0))
  (if (or (= n 0) (u> n @AM_DEV_TAPE_BUF_BYTES@)) (return @AM_ERR_INVALID@))
  (let-mv ((e (ptr i64)) (_z i64)) (call-leaf as-words (if (= rc @AM_STATUS_PATCH_PENDING@) (ptr-addr patch) (ptr-addr measure)))
    (ptr-put-u64! tape (shr (offsetof AmWasmDevTape pending_token) 3) (ptr-load-i64 e (shr (offsetof AmPatchEnvelope pending_token) 3)))
    (ptr-put-u32! words (shr (offsetof AmWasmDevTape pending_len) 2) n))
  (return n))

;; Consume the staged event once. Only a matching commit can record it.
(def am_wasm_s_tape_commit ((tape (ptr u64)) (words (ptr u32 mut)) (recording i64) (token i64)) -> i64
  (if (= recording 0) (return 0))
  (let ((n i64 (ptr-load-u32 words (shr (offsetof AmWasmDevTape pending_len) 2))))
    (ptr-put-u32! words (shr (offsetof AmWasmDevTape pending_len) 2) 0)
    (if (or (= n 0) (!= token (ptr-load-u64 tape (shr (offsetof AmWasmDevTape pending_token) 3)))) (return 0))
    (return n)))

;; Access dev tape checkpoint presence (for replay) or recorded turn count.
(def am_wasm_s_tape_info ((tape (ptr u32)) (count i64)) -> i64
  (if (ptr-null? tape) (return 0))
  (if (= count 0) (return (bit-and (ptr-load-u32 tape (shr (+ (offsetof AmWasmDevTape tape) (offsetof AmDevTape has_ckpt)) 2)) 1)))
  (return (ptr-load-u32 tape (shr (+ (offsetof AmWasmDevTape tape) (offsetof AmDevTape turn_count)) 2))))

;; Pinned header over the first n packed (id, top, height) i64 records of b, which holds 256. 1 stores the id and the
;; push-up offset in q, 0 pins nothing, -1 rejects the batch. Coordinates lie in [-lim, lim]. Tops ascend, so one pass
;; both validates the batch and finds the header.
(def am_wasm_s_sticky ((b (slice u8)) (n i64) (y i64) (lim i64) (q (ptr i64 mut))) -> i64
  (if (or (< y (neg lim)) (> y lim)) (return @AM_ERR_INVALID@))
  (if (= n 0) (return 0))
  (let ((p i64 0) (last i64 (- (* n (sizeof AmPrimSection)) (sizeof AmPrimSection))) (prev i64 (neg lim)) (next i64 (+ lim lim)) (id i64 0) (h i64 -1))
    (if (or (< (len b) (* @AM_MAX_LAZY_ROWS@ (sizeof AmPrimSection))) (> last (* (- @AM_MAX_LAZY_ROWS@ 1) (sizeof AmPrimSection)))) (return @AM_ERR_INVALID@))
    (while (<= p last)
      (slice-sub r b p (sizeof AmPrimSection))
      (let ((top i64 (load-u64 r (offsetof AmPrimSection top))) (hh i64 (load-u64 r (offsetof AmPrimSection height))))
        (if (or (u> hh @AM_PRIM_MAX_EXTENT_Q4@) (< top prev) (> top lim)) (return @AM_ERR_INVALID@))
        (set! prev top)
        (if (<= top y)
          (progn (set! id (load-u64 r (offsetof AmPrimSection id))) (set! h hh))
          (if (< top next) (set! next top))))
      (set! p (+ p (sizeof AmPrimSection))))
    (if (< h 0) (return 0))
    (let ((push i64 (- (- next y) h)))
      (ptr-put-i64! q (shr (offsetof AmPrimPinned id) 3) id)
      (ptr-put-i64! q (shr (offsetof AmPrimPinned y) 3) (bit-and push (sar push 63))))
    (return 1)))
