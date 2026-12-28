;;; Freestanding wasm32 AOT-only core bridge (alien_touch_core.wasm). The engine build
;;; dead-strips the bytecode verifier and interpreter, and this module supplies the app
;;; module's rodata, its argument stack and registration beside the shared turn ABI.
;;;
;;; The vtable is 48 wasm32 bytes. The app's own functions arrive as app.init,
;;; app.update, app.view and app.render_row imports that the engine declares, so only
;;; app.meta is named here. lib/touch/aot_wasm32.aln emits the matching app module and
;;; pins the AmExecCtx and AmArena offsets both sides read.

(static-buf rodata 65536 :align 8)
;; Headroom for one root call plus 64 nested calls of 48 arguments and guard slots.
(static-buf argstack 32768 :align 8)
(static-buf vt 48 :align 8)

(extern-c b-app () -> i64 "am_wasm_b_app")
(extern-c b-admit ((op i64) (x i64) (y i64)) -> i64 "am_wasm_b_admit")
(extern-c b-finish ((rc i64)) -> i64 "am_wasm_b_finish")
(extern-c s-aot ((v u32) (base i64) (off i64) (n i64) (cap i64) (row i64)) -> i64 "am_wasm_s_aot")
(extern-c c-register ((app u32) (v u32)) -> i32 "am_app_register_aot")
(extern-c c-mk-effect ((c u32) (k i64) (p i64) (e u32)) -> i64 "am_rt_mk_effect_core")

;; Full-width metadata from the app module: rodata offset and length, capability mask,
;; and whether it can render a row.
(extern-leaf app-meta "meta" ((which u32)) -> i64 :module "app")

;; Mode hooks for the shared bridge. This core has no VM features and records nothing.
(def am_wasm_b_mode () -> i64 (return 2))
(def am_wasm_b_aux_init ((pages i64)) -> i64 (return 0))
(def am_wasm_b_aux_destroy () -> i64 (return 0))
(def am_wasm_b_tape_stage ((rc i64) (ev i64) (n i64)) -> i64 (return 0))
(def am_wasm_b_tape_commit ((token i64)) -> i64 (return 0))

;; Where the host stages the app's constants, and where its calls keep their arguments.
(def am_wasm_rodata_base () -> u32 (return (static-addr rodata)))
(def am_wasm_rodata_cap () -> u32 (return 65536))
(def am_wasm_argstack_base () -> u32 (return (static-addr argstack)))

;; Register the app module after the policy validates its metadata at full width, so a
;; value past 32 bits is refused rather than truncated into the vtable.
(def am_wasm_register_aot () -> i32
  (let ((rc i64 (b-admit 6 0 0)))
    (if (!= rc 0) (return rc))
    (let ((off i64 (call-leaf app-meta 0)) (n i64 (call-leaf app-meta 1))
          (cap i64 (call-leaf app-meta 3)) (row i64 (call-leaf app-meta 4)))
      (set! rc (s-aot (static-addr vt) (static-addr rodata) off n cap row))
      (if (!= rc 0) (return (b-finish rc)))
      (return (b-finish (c-register (b-app) (static-addr vt)))))))

;; App modules pass the effect kind as i32; the core takes i64. The AOT build renames
;; the C definition, because this wrapper owns the exported name.
(def am_rt_mk_effect ((c u32) (k u32) (p i64) (e u32)) -> i64
  (return (c-mk-effect c k p e)))
