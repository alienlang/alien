;;; Link the same dispatch with real AArch64 ICC leaves and host-only mock ICC leaves.
;;; Only the HAL may access device registers. Never dereference an address for a scalar action.

;; Select a validated GICv3 operation; the slice spans GICD, GICR, or the owner array.
(def a64_gic_hal_act ((act i64) (regs (slice u8 mut)) (a0 i64) (a1 i64)) -> i64
  (if (= act 0) (return (call-leaf hal_a64_gic_dist_enable regs)))
  (if (= act 1) (return (call-leaf hal_a64_gic_redist_wake regs a0)))
  (if (= act 2) (return (call-leaf hal_a64_gic_mpidr_aff)))
  (if (= act 3) (return (call-leaf hal_a64_gic_cpu_init)))
  (if (= act 4) (return (call-leaf hal_a64_gic_spi_enable regs a0)))
  (if (= act 5) (return (call-leaf hal_a64_gic_send_sgi0 a0)))
  (if (= act 6) (return (call-leaf hal_a64_gic_ack)))
  (if (= act 7) (return (call-leaf hal_a64_gic_eoi a0)))
  (if (= act 8) (return (call-leaf hal_a64_gic_intid_allowed regs a0 a1)))
  (return -22))

;; One 512-byte VirtIO slot and the five saved action arguments at io[80..120).
(def a64_vio_hal_act ((act i64) (slot (slice u8 mut)) (args (slice u8))) -> i64
  (if (or (!= (len slot) 512) (!= (len args) 40)) (return -22))
  (if (= act 1) (return (call-leaf hal_a64_virtio_probe_slot slot)))
  (if (= act 2) (return (call-leaf hal_a64_virtio_role_classify (load-u64 args 0))))
  (if (= act 3) (return (call-leaf hal_a64_virtio_reset_slot slot)))
  (if (= act 4)
    (return (call-leaf hal_a64_virtio_io_admit (load-u64 args 0) (load-u64 args 8)
                       (load-u64 args 16) (load-u64 args 24) (load-u64 args 32))))
  (return -22))
