;;; Shared by both guest images. The PVH and SIPI stubs consume these hidden ELF symbols
;;; before there is an x86-64 ABI. kernel.ld checks the stride required by the BSP's REP STOSL.

;; CR3 root, PDPT and two 512-entry directories for RAM and uncached MMIO, in that order.
(static-buf kernel_pml4 4096 :align 4096 :export)
(static-buf kernel_pdpt 4096 :align 4096 :export)
(static-buf kernel_pd 4096 :align 4096 :export)
(static-buf kernel_pd_mmio 4096 :align 4096 :export)

;; Only one AP uses the bootstrap stack at a time. The PVH pointer fits in the alignment gap.
(static-buf bsp_boot_stack 1024 :align 16 :export)
(static-buf ap_boot_stack 1024 :align 16 :export)
(static-u32 boot_info 0 :export)
(static-buf kstacks 65536 :align 4096 :export)

;; Writable BSP descriptors: the processor may set Accessed. The SIPI page needs its own
;; real-mode-addressable, pre-accessed descriptors because it becomes read/execute only.
(static-data boot_gdt (array u64 4) (0 0x00cf9a000000ffff 0x00cf92000000ffff 0x00af9a000000ffff) :align 8 :export)

;; IST3 enters with flags reset and no usable GS assumption, even halfway through SWAPGS.
;; A fatal NMI never uses a lock, references per-CPU data, or returns to the interrupted frame.
(def guest_fatal_nmi () -> i64
  (x64-out16! 0x604 0x2002)
  (x64-cli)
  (while (= 1 1)
    (x64-hlt))
  (return 0))

;; Read the local APIC ID exactly once while still on the serial SIPI stack. Never derive
;; the BSP's stack (slot zero) or one outside kstacks. The shim switches stacks before ap_main.
(def guest_ap_stack ((lapic (slice u8))) -> (values i64 i64)
  (let ((id i64 (shr (mmio-load-u32 lapic 32) 24)))
    (if (or (= id 0) (>= id 4))
      (progn
        (x64-cli)
        (while (= 1 1)
          (x64-hlt))))
    (return (values id (shl (+ id 1) 14)))))
