;;; The Wasm app module's entrypoints, imported directly so the AOT-only core needs no
;;; function table. lib/touch/aot_wasm32.aln emits the matching module, and the build
;;; authorizes these imports by name and type. There is no bytecode and no migrate.

(extern-leaf app-init "init" ((ctx u32) (out u32)) -> i32 :module "app")
(extern-leaf app-update "update" ((ctx u32) (state u64) (ev u64) (out u32)) -> i32 :module "app")
(extern-leaf app-view "view" ((ctx u32) (state u64) (out u32)) -> i32 :module "app")
(extern-leaf app-row "render_row" ((ctx u32) (state u64) (list-id i64) (idx i64) (out u32)) -> i32 :module "app")

;; Run one operation in the app module, which has no migrate to run. A stack out slot
;; cannot reach an import, so the app writes the first word of the VM state this core
;; does not have, and the caller sees it afterwards.
(def- engine-run ((app i64) (outv i64) (slot-addr i64) (op i64) (a i64) (b i64) (c i64)) -> (values i64 i64)
  (if (= op 3) (return (values -10 outv)))
  (call-leaf put64 app (offsetof AmApp vm_state) 1)
  (let* ((ctx i64 (bit-and (call-leaf ctx-of app) 4294967295)) (o i64 (bit-and (+ app (offsetof AmApp vm_state)) 4294967295))
         (rc i64 (cond ((= op 0) (call-leaf app-init ctx o))
                       ((= op 1) (call-leaf app-update ctx a b o))
                       ((= op 2) (call-leaf app-view ctx a o))
                       (t (call-leaf app-row ctx a b c o)))))
    (return (values rc (call-leaf get64 app (offsetof AmApp vm_state))))))

;; Bytecode is denied: this core never links a loader.
(def- rt-vm-load ((app i64) (slot i64) (buf (ptr u8)) (n i64)) -> i64 (return -23))
