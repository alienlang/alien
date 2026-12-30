;;; Callback frame of the FP-environment bracket (Section 5.1).
;;; ampk_fenv_{x64,a64,wasm}_s.als own the target register save and restore entries.

(struct-layout ampk_fenv_saved
  (control u64)
  (status u64))

(extern-c c_fenv_enter ((saved (ptr ampk_fenv_saved mut))) -> void "ampk_fenv_enter")
(extern-c c_fenv_leave ((saved (ptr ampk_fenv_saved))) -> void "ampk_fenv_leave")

;; Run fn(ctx) with the contract FP environment active and restore the caller's saved state on return.
(def ampk_fenv_call ((fn (c-fn ((ctx c-ptr)) -> i32)) (ctx c-ptr)) -> i32
  (alloca-fixed e ampk_fenv_saved
    (c_fenv_enter e)
    (let ((rc i32 (call-fn-ptr fn ctx)))
      (c_fenv_leave e)
      (return rc))))
