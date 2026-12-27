;;; examples/alien_os/unified_x64/fpu_state_fxsave.als
;;; The FXSAVE fallback for a CPU without XSAVE, kept apart from fpu_state_xsave.als on
;;; purpose. A module that contains the cached probe makes every transfer in it read the
;;; profile and trap until the probe has run, and the probe itself traps when XSAVE or
;;; OSXSAVE is missing, so a shared module would break exactly the CPUs this file serves.
;;; Nothing here needs the probe: the save is one guarded instruction, and the restore learns
;;; the valid MXCSR bits from a scratch FXSAVE on its own stack, which does not exit to the
;;; hypervisor. Compiled with --target x86-64-none --alien-s -O2 --verify-ir
;;; --trap-mode inline --allow-priv-isa, then checked again by
;;; alien-ir-verify --strict-unpriv --allow-priv-isa.

;; Save x87 and XMM state into a domain's 4 KiB area. AVX is not enabled in this mode, so
;; there is no YMM state to lose.
(def fpu_fxsave_area ((area (slice u8 mut))) -> i64
  (attrs fpu-state-transfer)
  (x64-fxsave64! area)
  (return 0))

;; Restore a domain's area, including the scrubbed one a spawned domain starts from. The
;; scratch save on the stack does not touch the live registers, so the only state that
;; changes is the state the area carries.
(def fpu_fxrstor_area ((area (slice u8))) -> i64
  (attrs fpu-state-transfer)
  (x64-fxrstor64! area)
  (return 0))
