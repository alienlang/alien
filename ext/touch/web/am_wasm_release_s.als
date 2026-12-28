;;; Release hooks for the shared browser bridge. The VM's own features come along, while
;;; reload and the gesture tape stay in the dev module this build never links.

(extern-c b-vm-init ((pages i64)) -> i64 "am_wasm_b_vm_init")
(extern-c b-vm-destroy () -> i64 "am_wasm_b_vm_destroy")

;; Mode hooks for the shared bridge. Nothing records a turn here.
(def am_wasm_b_mode () -> i64 (return 1))
(def am_wasm_b_aux_init ((pages i64)) -> i64 (return (b-vm-init pages)))
(def am_wasm_b_aux_destroy () -> i64 (return (b-vm-destroy)))
(def am_wasm_b_tape_stage ((rc i64) (ev i64) (n i64)) -> i64 (return 0))
(def am_wasm_b_tape_commit ((token i64)) -> i64 (return 0))
