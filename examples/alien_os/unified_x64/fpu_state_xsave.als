;;; examples/alien_os/unified_x64/fpu_state_xsave.als
;;; Per-domain XSAVE state transfer for the unified Ring-0 kernel. The boot CPU runs fpu_probe
;;; once, after cpu_init has set CR4.OSXSAVE and XCR0 and checked that the save area fits in
;;; 4 KiB. Every CPU then gets the same CR4 and XCR0, so the cached mask, size and valid MXCSR
;;; bits describe all of them, and a context switch never runs CPUID or XGETBV. The FXSAVE
;;; fallback lives in fpu_state_fxsave.als because the probe traps on a CPU without XSAVE.
;;; Compiled with --target x86-64-none --alien-s -O2 --verify-ir --trap-mode inline
;;; --allow-priv-isa, then checked again by alien-ir-verify --strict-unpriv --allow-priv-isa.

;; Cache the enabled component mask, the save-area size and the valid MXCSR bits. cpu_init
;; calls this only on the boot CPU and only when it selected XSAVE, so the transfer leaves
;; below are the only ones that ever read the profile.
(def fpu_probe () -> i64
  (x64-fpu-probe!)
  (return 0))

;; Save the components named by mask (the kernel's XCR0, 3 or 7) into a domain's 4 KiB area.
;; The old hand-emitted stub passed an all-ones mask, which the CPU intersects with XCR0, so
;; naming XCR0 itself moves exactly the same state.
(def fpu_xsave_area ((area (slice u8 mut)) (mask u64)) -> i64
  (attrs fpu-state-transfer)
  (x64-xsave64! area mask)
  (return 0))

;; Restore a domain's area, including the scrubbed one a spawned domain starts from: its zero
;; XSTATE_BV puts every component in the initial state, and its MXCSR is the reset value. An
;; area the kernel did not write, with reserved header bits or a bad MXCSR, traps instead.
(def fpu_xrstor_area ((area (slice u8)) (mask u64)) -> i64
  (attrs fpu-state-transfer)
  (x64-xrstor64! area mask)
  (return 0))
