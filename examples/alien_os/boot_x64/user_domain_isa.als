;;; Ring-0 only. All control-register changes, translation invalidations and syscall
;;; MSR writes in the domain dispatcher require explicit --allow-priv-isa verification.

;; Program IA32_FMASK immediately after the HAL selects the syscall entry.
(def ud_fmask () -> i64
  (x64-wrmsr! 0xc0000084 0x3f7fd5)
  (return 0))

;; Publish all four protected kernel page tables before CR3. Only then enable the
;; CPUID-selected CR4 bits (including PCIDE) and preserve the bootstrap CR0 policy.
(def ud_activate ((pd (slice u8 mut)) (kpt i64) (root i64) (cr4_mask i64)) -> i64
  (let ((i i64 0))
    (while (< i 4)
      (put-u64! pd (* i 8) (bit-or (+ kpt (* i 4096)) 3))
      (set! i (+ i 1))))
  (x64-wrcr3! root)
  (if (!= cr4_mask 0) (x64-wrcr4! (bit-or (x64-rdcr4) cr4_mask)))
  (x64-wrcr0! (bit-or (x64-rdcr0) 10))
  (return 0))

;; Complete the segment snapshot for the elf-arch self-test.
(def ud_read_ctrl ((args (slice u8 mut))) -> i64
  (put-u64! args 104 (x64-rdcr0))
  (put-u64! args 112 (x64-rdcr4))
  (return 0))

;; AC and DF must already be clear on the supervisor stack.
(def ud_entry_leak () -> i64
  (return (bit-and (x64-rdflags) 0x40400)))

;; Install the trusted GS entry area and select the matching address space.
(def ud_switch_in ((entry i64) (tables i64) (pid i64) (pcid i64)) -> i64
  (let ((root i64 (+ tables (* pid 16384))))
    (x64-wrmsr! 0xc0000102 entry)
    (x64-wrcr3! (if (= pcid 0) root (bit-or root (+ pid 1)))))
  (return 0))

;; Restore the supervisor root and discard the process's kernel GS pointer.
(def ud_switch_out ((root i64)) -> i64
  (x64-wrcr3! root)
  (x64-wrmsr! 0xc0000102 0)
  (return 0))

;; A successful move revokes the sender's cached translation before SYSRET.
(def ud_move_result ((status i64) (src i64)) -> i64
  (if (= status 0) (x64-invlpg! src))
  (return status))

;; Invalidate every supervisor alias whose write permission was removed by the ELF loader.
(def ud_invalidate ((buf (slice u8)) (count i64)) -> i64
  (let ((i i64 0))
    (while (< i count)
      (x64-invlpg! (load-u64 buf (* i 8)))
      (set! i (+ i 1))))
  (return 0))

;; Zap user PTEs before releasing ownership. A CR3 load with bit 63 clear flushes the
;; departing PCID; switch back to the untagged root before touching supervisor aliases.
(def ud_unmap ((tables (slice u8 mut)) (base i64) (pid i64) (pcid i64) (root i64)) -> i64
  (let ((off i64 (* pid 16384)))
    (slice-memset! tables (+ off 12288) 0 4096)
    (if (!= pcid 0)
      (progn
        (x64-wrcr3! (bit-or (+ base off) (+ pid 1)))
        (x64-wrcr3! root))))
  (return 0))

;; ud_aln_release_scan has restored alias permissions. Flush changed aliases before
;; wiping each released frame, including frames that were already writable.
(def ud_scrub ((pages (slice u8 mut)) (base i64) (scan (slice u8)) (count i64)) -> i64
  (let ((i i64 0))
    (while (< i count)
      (let* ((item i64 (load-u64 scan (* i 8)))
             (off i64 (shl (bit-and item 255) 12)))
        (slice-sub frame pages off 4096)
        (if (!= (shr item 8) 0) (x64-invlpg! (+ base off)))
        (secure-wipe! frame))
      (set! i (+ i 1))))
  (return 0))
