;;; Wasm32 has no caller-visible floating-point control registers. Keep the native saved-record ABI.

;; Enter records the fixed Wasm environment as two zero words.
(def ampk_fenv_enter ((saved (ptr u64 mut))) -> void
  (ptr-put-u64! saved 0 0)
  (ptr-put-u64! saved 1 0)
  (return))

;; There is no control or status register to restore on Wasm32.
(def ampk_fenv_leave ((saved (ptr u64))) -> void (return))

;; Read returns the same fixed environment through the two public output pointers.
(def ampk_fenv_read ((control (ptr u64 mut)) (status (ptr u64 mut))) -> void
  (ptr-put-u64! control 0 0)
  (ptr-put-u64! status 0 0)
  (return))
