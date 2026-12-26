;;; examples/alien_os/unified_a64/a64_os_mmu_leaves.als -- Freestanding MIR-verified Typed Alien-S
;;; MMU page-table validation, index translation, acquire-load, and BBM action planning leaves.
;;; Compiles cleanly on both AArch64 and x86-64 under --strict-unpriv with zero FP/SIMD instructions.
;;; Layout of stack io[64]:
;;;   0:op (0=map, 1=tombstone, 2=classify) 8:fsm 16:va 24:asid 32:arg0(phys/res) 40:arg1(flags/cls)
;;;   48:idx_or_ret 56:new_pte.

;; Drives map/tombstone/classify validation and PTE transition planning over l3[4096] & io[64].
;; Returns 0=done(io[48]=ret), 1=encode(io[32]=phys,io[40]=flags->io[32]=pte,io[40]=cls),
;;         2=classify(io[32]=pte->io[40]=cls), 3=tombstone(->io[32]=tomb,io[40]=cls),
;;         4=bbm_update(io[48]=idx, io[56]=new_pte).
(def aos_a64_mmu_pte_step ((l3 (slice u8)) (io (slice u8 mut))) -> i64
  (if (or (< (len io) 64) (< (len l3) 4096))
    (progn
      (if (>= (len io) 64) (put-u64! io 48 (if (= (load-u64 io 0) 2) -1 -22)))
      (return 0)))
  (let ((op i64 (load-u64 io 0))
        (fsm i64 (load-u64 io 8))
        (va i64 (load-u64 io 16))
        (asid i64 (load-u64 io 24)))
    (if (u> op 2) (progn (put-u64! io 48 -22) (return 0)))
    (if (= fsm 0)
      (let ((idx i64 (call-leaf aos_a64_mmu_va_to_l3_idx va)))
        (if (= op 2)
          (if (< idx 0)
            (progn (put-u64! io 48 -1) (return 0))
            (progn
              (put-u64! io 32 (call-leaf aos_a64_mmu_l3_load_acq l3 idx))
              (put-u64! io 8 1)
              (return 2))))
        (if (or (<= asid 0) (> asid 16) (< idx 0))
          (progn (put-u64! io 48 -22) (return 0)))
        (put-u64! io 48 idx)
        (put-u64! io 8 1)
        (if (= op 0) (return 1))
        (put-u64! io 32 (call-leaf aos_a64_mmu_l3_load_acq l3 idx))
        (return 2)))
    (if (= fsm 1)
      (let ((val i64 (load-u64 io 32))
            (cls i64 (load-u64 io 40)))
        (if (= op 2)
          (progn (put-u64! io 48 cls) (return 0)))
        (if (= op 0)
          (if (or (< val 0) (!= cls 1))
            (progn (put-u64! io 48 -22) (return 0))
            (progn
              (put-u64! io 56 val)
              (put-u64! io 8 3)
              (return 4))))
        ;; op == 1 (tombstone): check current PTE classification first.
        (if (= cls -2) (progn (put-u64! io 48 -116) (return 0)))
        (if (!= cls 1) (progn (put-u64! io 48 -14) (return 0)))
        (put-u64! io 8 2)
        (return 3)))
    (if (= fsm 2)
      (let ((tomb i64 (load-u64 io 32))
            (cls i64 (load-u64 io 40)))
        (if (!= cls -2) (progn (put-u64! io 48 -22) (return 0)))
        (put-u64! io 56 tomb)
        (put-u64! io 8 3)
        (return 4)))
    (put-u64! io 48 (if (= fsm 3) 0 -22))
    (return 0)))
