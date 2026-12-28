;;; Dev-only browser exports: hot reload, bytecode deltas and the gesture tape. A
;;; release build links am_wasm_release_s.als instead, so none of this code or the
;;; engine's reload path reaches a shipped module.
;;;
;;; AmWasmDevTape keeps the engine checkpoint and the bridge's staged event in one lazy region.

(static-buf patch AmPatchEnvelope :align 8)
(static-buf meas AmMeasureEnvelope :align 8)
(static-buf rep AmTapeReplayReport :align 8)
(static-buf scratch 8 :align 8)
(static-u32 tape 0)
(static-u32 tape-region 0)
(static-i64 recording 0)

(extern-c b-app () -> i64 "am_wasm_b_app")
(extern-c b-out () -> i64 "am_wasm_b_out")
(extern-c b-input ((k i64)) -> i64 "am_wasm_b_input")
(extern-c b-cap ((k i64)) -> i64 "am_wasm_b_cap")
(extern-c b-admit ((op i64) (x i64) (y i64)) -> i64 "am_wasm_b_admit")
(extern-c b-finish ((rc i64)) -> i64 "am_wasm_b_finish")
(extern-c s-pending ((o u32) (rc i64) (p u32) (m u32)) -> i64 "am_wasm_s_pending")
(extern-c b-output ((rc i64) (flags i64) (addr i64) (n i64) (m0 i64) (m1 i64)) -> i64
  "am_wasm_b_output")
(extern-c b-clear ((addr i64) (n i64)) -> i64 "am_wasm_b_clear")
(extern-c b-vm-init ((pages i64)) -> i64 "am_wasm_b_vm_init")
(extern-c b-vm-destroy () -> i64 "am_wasm_b_vm_destroy")
(extern-c b-tier-end () -> i64 "am_wasm_b_tier_end")

(extern-c s-region ((slot u32) (end i64) (pages i64)) -> i64 "am_wasm_s_region")
(extern-c s-replay ((o u32) (rc i64) (r u32)) -> i64 "am_wasm_s_replay")
(extern-c s-tape-stage ((tape u32) (w u32) (rec i64) (rc i64) (p (ptr i64)) (m (ptr i64)) (n i64)) -> i64
  "am_wasm_s_tape_stage")
(extern-c s-tape-commit ((tape u32) (w u32) (rec i64) (token i64)) -> i64 "am_wasm_s_tape_commit")
(extern-c s-tape-info ((tape u32) (count i64)) -> i64 "am_wasm_s_tape_info")

;; Engine calls. The delta's check flag is a C bool, and only 0 or 1 ever reaches it.
(extern-c c-reload ((app u32) (bc u32) (n u32) (vp u32) (vn u32) (p u32) (m u32)) -> i32
  "am_app_hot_reload")
(extern-c c-reload-live ((app u32) (bc u32) (n u32) (vp u32) (vn u32) (flags u32)
                         (p u32) (m u32) (r u32)) -> i32 "am_app_hot_reload_live")
(extern-c c-delta ((base u32) (bn u32) (patch u32) (pn u32) (dst u32) (cap u32)
                   (n u32) (verify i32)) -> i32 "am_bc_rebuild_delta")
(extern-c c-checkpoint ((tape u32) (app u32)) -> i32 "am_dev_tape_checkpoint")
(extern-c c-record ((tape u32) (ev u32) (n u32)) -> i32 "am_dev_tape_record")
(extern-c c-replay ((app u32) (tape u32) (bc u32) (n u32) (flags u32) (p u32) (m u32) (r u32)) -> i32
  "am_dev_tape_replay_reload")
(extern-c c-memcpy ((d u32) (s u32) (n u32)) -> u32 "am_memcpy")

;; Mode hooks for the shared bridge. Destroying the instance drops the tape with it.
(def am_wasm_b_mode () -> i64 (return 0))
(def am_wasm_b_aux_init ((pages i64)) -> i64 (return (b-vm-init pages)))
(def am_wasm_b_aux_destroy () -> i64
  (b-vm-destroy)
  (static-set! tape 0)
  (static-set! recording 0)
  (return 0))

;; Stage a pending turn's event while recording. An event the tape cannot hold stops
;; the recording, which the policy answers with a negative count.
(def am_wasm_b_tape_stage ((rc i64) (ev i64) (n i64) (p (ptr i64) :borrowed) (m (ptr i64) :borrowed)) -> i64
  (let ((k i64 (s-tape-stage (static-get tape) (static-get tape) (static-get recording) rc p m n)))
    (if (< k 0) (static-set! recording 0))
    (if (> k 0) (c-memcpy (+ (static-get tape) (offsetof AmWasmDevTape pending)) ev k))
    (return 0)))

;; Record the staged event when its own token commits. A tape that refuses the turn
;; stops recording rather than replaying a gap later.
(def am_wasm_b_tape_commit ((token i64)) -> i64
  (let ((n i64 (s-tape-commit (static-get tape) (static-get tape) (static-get recording) token)))
    (if (and (!= n 0) (!= (c-record (static-get tape) (+ (static-get tape) (offsetof AmWasmDevTape pending)) n) 0))
      (static-set! recording 0))
    (return 0)))

;; Reload bytecode, optionally against a fresh viewport event. The live form takes the
;; dev server's flags and migrates state where it can.
(def- reload ((n i64) (vn i64) (live i64) (flags i64)) -> i64
  (let ((rc i64 (b-admit 7 n vn)))
    (if (!= rc 0) (return rc))
    (let ((vp i64 (if (!= vn 0) (b-input 1) 0)))
      (set! rc (if (!= live 0)
                 (c-reload-live (b-app) (b-input 0) n vp vn flags (static-addr patch) (static-addr meas) 0)
                 (c-reload (b-app) (b-input 0) n vp vn (static-addr patch) (static-addr meas)))))
      (return (s-pending (b-out) rc (static-addr patch) (static-addr meas)))))
(def am_wasm_hot_reload ((n u32) (vn u32)) -> i32 (return (call-leaf reload n vn 0 0)))
(def am_wasm_hot_reload_live ((n u32) (vn u32) (flags u32)) -> i32
  (return (call-leaf reload n vn 1 flags)))

;; Rebuild bytecode from a base and a delta, both staged in the event buffer, into the
;; bytecode buffer the host loads from.
(def- delta ((bn i64) (pn i64) (check i64)) -> i64
  (let ((rc i64 (b-admit 8 bn pn)))
    (if (!= rc 0) (return rc))
    (slice-memset! scratch 0 0 8)
    (set! rc (c-delta (b-input 1) bn (+ (b-input 1) bn) pn (b-input 0) (b-cap 0)
                      (static-addr scratch) check))
    (return (b-output rc 0 (b-input 0) (load-u32 scratch 0) 0 0))))
(def am_wasm_apply_delta ((b u32) (d u32)) -> i32 (return (call-leaf delta b d 1)))
;; Load these bytes before using or saving them.
(def am_wasm_apply_delta_unverified ((b u32) (d u32)) -> i32 (return (call-leaf delta b d 0)))

;; Start recording from a checkpoint of the committed state. A failed checkpoint leaves
;; no checkpoint behind, so nothing can replay from it.
(def am_wasm_tape_start () -> i32
  (let ((rc i64 (b-admit 5 0 0)))
    (if (!= rc 0) (return rc))
    (static-set! recording 0)
    (let ((tp i64 (s-region (static-addr tape-region) (b-tier-end) 5)))
      (if (= tp 0) (return (b-finish @AM_ERR_OOM@)))
      (b-clear tp (sizeof AmWasmDevTape))
      (static-set! tape tp)
      (set! rc (c-checkpoint tp (b-app)))
      (static-set! recording (if (= rc 0) 1 0))
      (return (b-finish rc)))))

;; Stop recording. A staged turn only records while recording, so this drops it too.
(def am_wasm_tape_stop () -> i32
  (if (= (b-app) 0) (return @AM_ERR_INVALID@))
  (static-set! recording 0)
  (return 0))
(def am_wasm_tape_count () -> u32 (return (s-tape-info (static-get tape) 1)))

;; Replay the recorded gestures against new bytecode. The report starts with no failed
;; turn, and a staged event never survives into the replay.
(def am_wasm_tape_replay_reload ((n u32) (flags u32)) -> i32
  (let ((rc i64 (b-admit 9 n (s-tape-info (static-get tape) 0))))
    (if (!= rc 0) (return rc))
    (slice-memset! rep 0 0 (sizeof AmTapeReplayReport))
    (put-i32! rep (offsetof AmTapeReplayReport failed_turn_idx) -1)
    (b-clear (+ (static-get tape) (offsetof AmWasmDevTape pending_len)) 4)
    (set! rc (c-replay (b-app) (static-get tape) (b-input 0) n flags
                       (static-addr patch) (static-addr meas) (static-addr rep)))
    (s-replay (b-out) rc (static-addr rep))
    (return (s-pending (b-out) rc (static-addr patch) (static-addr meas)))))
