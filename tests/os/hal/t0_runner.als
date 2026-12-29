;;; tests/os/hal/t0_runner.als -- Freestanding runner for run_os_hal_freestanding_t0_test.aln, on Linux without libc.
;;; It calls the exact machine code of the unprivileged T0 leaves: each driver leaf on plain memory in place of its device,
;;; then all 15 policy leaves on the vectors that the suite computed with os.dev_access. Success prints T0_PARITY_PASS. The
;;; first failed check prints FAIL_ and its number, which is also the exit status.
;;;
;;; One source serves x86-64 and AArch64: the start code of the suite passes the write and exit system call numbers. The two
;;; blobs come from the suite. t0_vectors holds rows of 27 words: policy, number of arguments, 24 arguments, expected result.
;;; t0_time_page holds a 120-byte AOSTP1 v2 page and the lower UTC bound in it.

(extern-leaf hal_t0_uart_16550_init ((regs (slice u8 mut) :borrowed) (divisor i64) (ier i64)) -> i64)
(extern-leaf hal_t0_uart_16550_tx ((regs (slice u8 mut) :borrowed) (b i64)) -> i64)
(extern-leaf hal_t0_uart_16550_rx ((regs (slice u8) :borrowed)) -> i64)
(extern-leaf hal_t0_uart_pl011_init ((regs (slice u8 mut) :borrowed) (ibrd i64) (fbrd i64)) -> i64)
(extern-leaf hal_t0_uart_pl011_tx ((regs (slice u8 mut) :borrowed) (b i64)) -> i64)
(extern-leaf hal_t0_uart_pl011_rx ((regs (slice u8) :borrowed)) -> i64)
(extern-leaf hal_t0_gpio_pl061_set_dir ((regs (slice u8 mut) :borrowed) (mask i64) (dir i64)) -> i64)
(extern-leaf hal_t0_gpio_pl061_read ((regs (slice u8) :borrowed) (mask i64)) -> i64)
(extern-leaf hal_t0_gpio_pl061_write ((regs (slice u8 mut) :borrowed) (mask i64) (val i64)) -> i64)
(extern-leaf hal_t0_gpio_pl061_irq_ack ((regs (slice u8 mut) :borrowed) (mask i64)) -> i64)
(extern-leaf hal_t0_time_mono_us ((cnt i64) (base-cnt i64) (mult i64) (shift i64) (base-us i64)) -> i64)
(extern-leaf hal_t0_time_pl031_read_s ((regs (slice u8) :borrowed)) -> i64)
(extern-leaf hal_t0_rtc_cmos_bcd_to_bin ((bcd i64)) -> i64)
(extern-leaf hal_t0_time_page_read ((page (slice u8) :borrowed) (now-us i64)) -> i64)
(extern-leaf hal_t0_wdt_sbsa_refresh ((ctrl (slice u8 mut) :borrowed) (refr (slice u8 mut) :borrowed) (wor i64)) -> i64)
(extern-leaf hal_t0_power_reset_fid_ok ((arch i64) (code i64)) -> i64)
(extern-leaf hal_t0_quarantine_enter ((latch (slice u8 mut) :borrowed)) -> i64)
(extern-leaf hal_t0_quarantine_is_set ((latch (slice u8) :borrowed)) -> i64)
(extern-leaf hal_t0_spi_ro_opcode_ok ((op i64)) -> i64)
(extern-leaf hal_t0_spi_pl022_xfer_ro ((regs (slice u8 mut) :borrowed) (op i64) (buf (slice u8 mut) :borrowed) (n i64)) -> i64)
(extern-leaf hal_t0_boot_slot_read_check ((base i64) (size i64) (off i64) (n i64) (cap i64)) -> i64)
(extern-leaf hal_t0_acc_chain_alive ((depth i64) (hops (slice u8) :borrowed)) -> i64)
(extern-leaf hal_t0_acc_lifecycle_ok ((req (slice u8) :borrowed)) -> i64)
(extern-leaf hal_t0_acc_mmio_map_ok ((req (slice u8) :borrowed)) -> i64)
(extern-leaf hal_t0_acc_blk_range_ok ((a i64) (b i64) (c i64) (d i64) (e i64)) -> i64)
(extern-leaf hal_t0_acc_time_sample_ok ((req (slice u8) :borrowed)) -> i64)
(extern-leaf hal_t0_acc_time_merge_lo ((a i64) (b i64) (c i64) (d i64) (e i64)) -> i64)
(extern-leaf hal_t0_acc_time_merge_hi ((a i64) (b i64) (c i64) (d i64)) -> i64)
(extern-leaf hal_t0_acc_time_lo_at ((a i64) (b i64) (c i64) (d i64)) -> i64)
(extern-leaf hal_t0_acc_time_hi_at ((a i64) (b i64) (c i64)) -> i64)
(extern-leaf hal_t0_acc_wdt_client_alive ((a i64) (b i64) (c i64) (d i64)) -> i64)
(extern-leaf hal_t0_acc_wdt_pet_ok ((req (slice u8) :borrowed)) -> i64)
(extern-leaf hal_t0_acc_power_admit_ok ((req (slice u8) :borrowed)) -> i64)
(extern-leaf hal_t0_acc_power_commit_ok ((req (slice u8) :borrowed)) -> i64)
(extern-leaf hal_t0_acc_flash_ro_op_ok ((req (slice u8) :borrowed)) -> i64)
(extern-leaf hal_t0_acc_flash_outcome ((req (slice u8) :borrowed)) -> i64)

;; Memory that stands in for the device registers, and the 24 arguments of a policy leaf.
(static-buf uart 16 :align 8)
(static-buf pl011 80 :align 8)
(static-buf gpio 1064 :align 8)
(static-buf rtc 8 :align 8)
(static-buf page 128 :align 16)
(static-buf wdt-ctrl 32 :align 8)
(static-buf wdt-refr 8 :align 8)
(static-buf latch 16 :align 8)
(static-buf spi 16 :align 8)
(static-buf spi-buf 4)
(static-buf request 256 :align 8)

;; System call numbers from the start code, and the two messages with their addresses.
(static-i64 write-nr 0)
(static-i64 exit-nr 0)
(static-data fail-text (array u8 9) (70 65 73 76 95 48 48 48 10))
(const-cstr pass-text "T0_PARITY_PASS\n")
(const-ptr-table texts ((static-addr fail-text) (const-addr pass-text)))

;; Ends the run with status code after the text at address p.
(def- stop ((p i64) (n i64) (code i64)) -> void
  (let* ((sent i64 (linux-syscall (static-get write-nr) 1 p n))
         (gone i64 (linux-syscall (static-get exit-nr) code)))
    (return)))

;; Ends the run at check number code unless got is want.
(def- expect ((got i64) (want i64) (code i64)) -> void
  (if (!= got want)
    (progn
      (put! fail-text 5 (+ 48 (mod (bit-and (sdiv code 100) 7) 10)))
      (put! fail-text 6 (+ 48 (bit-and (srem (sdiv code 10) 10) 15)))
      (put! fail-text 7 (+ 48 (bit-and (srem code 10) 15)))
      (call-leaf stop (table-ref texts 0) 9 code))))

;; 16550 UART: short window, zero divisor, line setup, busy and idle transmitter, empty and full receiver.
(def- test-uart-16550 () -> void
  (slice-sub half uart 0 4)
  (slice-sub regs uart 0 8)
  (call-leaf expect (call-leaf hal_t0_uart_16550_init half 12 0) -1 10)
  (call-leaf expect (call-leaf hal_t0_uart_16550_init regs 0 0) -2 17)
  (call-leaf expect (call-leaf hal_t0_uart_16550_init regs 12 0) 0 11)
  (call-leaf expect (at uart 3) 3 12)
  (call-leaf expect (at uart 2) 7 12)
  (call-leaf expect (at uart 4) 3 12)
  (call-leaf expect (call-leaf hal_t0_uart_16550_tx regs 65) -2 13)
  (put! uart 5 0x20)
  (call-leaf expect (call-leaf hal_t0_uart_16550_tx regs 65) 0 14)
  (call-leaf expect (at uart 0) 65 14)
  (call-leaf expect (call-leaf hal_t0_uart_16550_rx regs) -2 15)
  (put! uart 5 1)
  (put! uart 0 90)
  (call-leaf expect (call-leaf hal_t0_uart_16550_rx regs) 90 16))

;; PL011 UART: the four setup registers, then both directions with the flag register full or empty.
(def- test-uart-pl011 () -> void
  (slice-sub regs pl011 0 72)
  (call-leaf expect (call-leaf hal_t0_uart_pl011_init regs 26 3) 0 20)
  (call-leaf expect (load-u32 pl011 36) 26 21)
  (call-leaf expect (load-u32 pl011 40) 3 21)
  (call-leaf expect (load-u32 pl011 44) 0x70 21)
  (call-leaf expect (load-u32 pl011 48) 0x301 21)
  (put-u32! pl011 24 0x20)
  (call-leaf expect (call-leaf hal_t0_uart_pl011_tx regs 81) -2 22)
  (put-u32! pl011 24 0)
  (call-leaf expect (call-leaf hal_t0_uart_pl011_tx regs 81) 0 23)
  (call-leaf expect (load-u32 pl011 0) 81 23)
  (put-u32! pl011 24 0x10)
  (call-leaf expect (call-leaf hal_t0_uart_pl011_rx regs) -2 24)
  (put-u32! pl011 24 0)
  (put-u32! pl011 0 75)
  (call-leaf expect (call-leaf hal_t0_uart_pl011_rx regs) 75 25))

;; PL061 GPIO: directions that merge under a mask, masked data and the interrupt clear register.
(def- test-gpio () -> void
  (slice-sub regs gpio 0 1056)
  (call-leaf expect (call-leaf hal_t0_gpio_pl061_set_dir regs 0x0f 0x05) 0x05 30)
  (call-leaf expect (call-leaf hal_t0_gpio_pl061_set_dir regs 0xf0 0xa0) 0xa5 31)
  (call-leaf expect (call-leaf hal_t0_gpio_pl061_write regs 0x55 0xcc) 0 32)
  (call-leaf expect (call-leaf hal_t0_gpio_pl061_read regs 0x55) 0xcc 33)
  (call-leaf expect (call-leaf hal_t0_gpio_pl061_irq_ack regs 0x3c) 0 34)
  (call-leaf expect (load-u32 gpio 1052) 0x3c 34))

;; Counter scaling and its refusals, the PL031 clock and CMOS digits.
(def- test-clocks () -> void
  (call-leaf expect (call-leaf hal_t0_time_mono_us 2000 1000 1000000 20 500) (+ 500 (sar (* 1000 1000000) 20)) 40)
  (call-leaf expect (call-leaf hal_t0_time_mono_us 500 1000 1 0 0) -1 41)
  (call-leaf expect (call-leaf hal_t0_time_mono_us -1 0 1 0 0) -1 49)
  (call-leaf expect (call-leaf hal_t0_time_mono_us 100 -50 1 0 0) -1 49)
  (put-u32! rtc 0 1735689600)
  (slice-sub regs rtc 0 4)
  (call-leaf expect (call-leaf hal_t0_time_pl031_read_s regs) 1735689600 42)
  (call-leaf expect (call-leaf hal_t0_rtc_cmos_bcd_to_bin 0x59) 59 55)
  (call-leaf expect (call-leaf hal_t0_rtc_cmos_bcd_to_bin 0) 0 55)
  (call-leaf expect (call-leaf hal_t0_rtc_cmos_bcd_to_bin 0x0a) -1 56)
  (call-leaf expect (call-leaf hal_t0_rtc_cmos_bcd_to_bin 0xa0) -1 56))

;; Reads the canonical page at now-us with the word at byte off replaced by word, unless off is negative.
(def- read-page ((off i64) (word i64) (now-us i64)) -> i64
  (slice-memcpy! page 0 (extern-blob t0_time_page) 0 120)
  (if (and (>= off 0) (<= off 112)) (put-u64! page off word))
  (slice-sub whole page 0 120)
  (return (call-leaf hal_t0_time_page_read whole now-us)))

;; Time page: the canonical one, then an odd sequence, an expired page, version 1, crossed bounds and no floor.
(def- test-time-page () -> void
  (call-leaf expect (call-leaf read-page -1 0 500000) (load-u64 (extern-blob t0_time_page) 120) 43)
  (call-leaf expect (call-leaf read-page 8 3 500000) -1 44)
  (call-leaf expect (call-leaf read-page -1 0 1000000001) -1 45)
  (call-leaf expect (call-leaf read-page 0 5709713217 500000) -1 46)
  (call-leaf expect (call-leaf read-page 56 9999999999999 500000) -1 47)
  (call-leaf expect (call-leaf read-page 72 0 500000) -1 48))

;; Watchdog refresh, reset codes of both conduits and the one-way quarantine latch.
(def- test-safety () -> void
  (slice-sub ctrl wdt-ctrl 0 16)
  (slice-sub half wdt-ctrl 0 8)
  (slice-sub refr wdt-refr 0 4)
  (slice-sub word latch 0 8)
  (call-leaf expect (call-leaf hal_t0_wdt_sbsa_refresh ctrl refr 0x12345678) 0 50)
  (call-leaf expect (load-u32 wdt-ctrl 8) 0x12345678 51)
  (call-leaf expect (call-leaf hal_t0_wdt_sbsa_refresh half refr 1) -1 51)
  (call-leaf expect (call-leaf hal_t0_power_reset_fid_ok 1 6) 1 57)
  (call-leaf expect (call-leaf hal_t0_power_reset_fid_ok 1 14) 1 57)
  (call-leaf expect (call-leaf hal_t0_power_reset_fid_ok 1 4) 0 57)
  (call-leaf expect (call-leaf hal_t0_power_reset_fid_ok 2 0x84000008) 1 58)
  (call-leaf expect (call-leaf hal_t0_power_reset_fid_ok 2 0x84000009) 1 58)
  (call-leaf expect (call-leaf hal_t0_power_reset_fid_ok 2 0) 0 58)
  (call-leaf expect (call-leaf hal_t0_quarantine_is_set word) 0 52)
  (call-leaf expect (call-leaf hal_t0_quarantine_enter word) 1 53)
  (call-leaf expect (call-leaf hal_t0_quarantine_is_set word) 1 53)
  (call-leaf expect (call-leaf hal_t0_quarantine_enter word) 0 54))

;; SPI opcodes that only read, and those that program or erase.
(def- test-spi-opcodes () -> void
  (call-leaf expect (call-leaf hal_t0_spi_ro_opcode_ok 3) 1 60)
  (call-leaf expect (call-leaf hal_t0_spi_ro_opcode_ok 11) 1 60)
  (call-leaf expect (call-leaf hal_t0_spi_ro_opcode_ok 159) 1 60)
  (call-leaf expect (call-leaf hal_t0_spi_ro_opcode_ok 19) 1 61)
  (call-leaf expect (call-leaf hal_t0_spi_ro_opcode_ok 15) 1 61)
  (call-leaf expect (call-leaf hal_t0_spi_ro_opcode_ok 2) 0 62)
  (call-leaf expect (call-leaf hal_t0_spi_ro_opcode_ok 32) 0 62)
  (call-leaf expect (call-leaf hal_t0_spi_ro_opcode_ok 82) 0 62)
  (call-leaf expect (call-leaf hal_t0_spi_ro_opcode_ok 216) 0 62)
  (call-leaf expect (call-leaf hal_t0_spi_ro_opcode_ok 199) 0 62))

;; SPI transfers: a program or erase opcode, also one hidden behind a read opcode, must not reach the data register (byte 8).
;; Then the boot slot bounds.
(def- test-spi-transfers () -> void
  (put-u32! spi 12 6)
  (put-u32! spi-buf 0 0x9f)
  (call-leaf expect (call-leaf hal_t0_spi_pl022_xfer_ro spi 2 spi-buf 4) -2 63)
  (call-leaf expect (call-leaf hal_t0_spi_pl022_xfer_ro spi 32 spi-buf 4) -2 64)
  (put-u32! spi-buf 0 0xd8)
  (call-leaf expect (call-leaf hal_t0_spi_pl022_xfer_ro spi 3 spi-buf 4) -2 68)
  (call-leaf expect (load-u32 spi 8) 0 68)
  (put-u32! spi-buf 0 0x9f)
  (call-leaf expect (call-leaf hal_t0_spi_pl022_xfer_ro spi 3 spi-buf 0) -1 69)
  (call-leaf expect (call-leaf hal_t0_spi_pl022_xfer_ro spi 159 spi-buf 4) 4 65)
  (call-leaf expect (at spi-buf 0) 0x9f 65)
  (call-leaf expect (call-leaf hal_t0_boot_slot_read_check 4096 8192 0 4096 65536) 1 66)
  (call-leaf expect (call-leaf hal_t0_boot_slot_read_check 4096 8192 4097 4096 65536) 0 67))

;; Result of a policy leaf that takes the arguments in request as registers.
(def- call-scalar ((policy i64)) -> i64
  (let ((a i64 (load-u64 request 0)) (b i64 (load-u64 request 8)) (c i64 (load-u64 request 16))
        (d i64 (load-u64 request 24)) (e i64 (load-u64 request 32)))
    (if (= policy 4) (return (call-leaf hal_t0_acc_blk_range_ok a b c d e)))
    (if (= policy 6) (return (call-leaf hal_t0_acc_time_merge_lo a b c d e)))
    (if (= policy 7) (return (call-leaf hal_t0_acc_time_merge_hi a b c d)))
    (if (= policy 8) (return (call-leaf hal_t0_acc_time_lo_at a b c d)))
    (if (= policy 9) (return (call-leaf hal_t0_acc_time_hi_at a b c)))
    (if (= policy 10) (return (call-leaf hal_t0_acc_wdt_client_alive a b c d)))
    (call-leaf expect 1 0 99)
    (return -9999)))

;; Result of any policy leaf on the arguments in request, which most of them read from memory.
(def- call-policy ((policy i64)) -> i64
  (slice-sub hops request 8 64)
  (slice-sub life request 0 120)
  (slice-sub mmio request 0 192)
  (slice-sub eight request 0 64)
  (slice-sub admit request 0 104)
  (slice-sub seven request 0 56)
  (slice-sub flash request 0 136)
  (if (= policy 1) (return (call-leaf hal_t0_acc_chain_alive (load-u64 request 0) hops)))
  (if (= policy 2) (return (call-leaf hal_t0_acc_lifecycle_ok life)))
  (if (= policy 3) (return (call-leaf hal_t0_acc_mmio_map_ok mmio)))
  (if (= policy 5) (return (call-leaf hal_t0_acc_time_sample_ok eight)))
  (if (= policy 11) (return (call-leaf hal_t0_acc_wdt_pet_ok eight)))
  (if (= policy 12) (return (call-leaf hal_t0_acc_power_admit_ok admit)))
  (if (= policy 13) (return (call-leaf hal_t0_acc_power_commit_ok seven)))
  (if (= policy 14) (return (call-leaf hal_t0_acc_flash_ro_op_ok flash)))
  (if (= policy 15) (return (call-leaf hal_t0_acc_flash_outcome seven)))
  (return (call-leaf call-scalar policy)))

;; Each vector, then four requests that are one word too short. Vector i fails as check 100 + i.
(def- test-policies () -> void
  (let ((i i64 0) (n i64 (len (extern-blob t0_vectors))))
    (call-leaf expect (srem n 216) 0 98)
    (while (<= (+ (* i 216) 216) n)
      (slice-sub row (extern-blob t0_vectors) (* i 216) 216)
      (slice-memcpy! request 0 row 16 192)
      (call-leaf expect (call-leaf call-policy (load-u64 row 0)) (load-u64 row 208) (+ 100 i))
      (set! i (+ i 1))))
  (slice-sub life request 0 112)
  (slice-sub mmio request 0 184)
  (slice-sub flash request 0 128)
  (slice-sub outcome request 0 48)
  (call-leaf expect (call-leaf hal_t0_acc_lifecycle_ok life) 0 90)
  (call-leaf expect (call-leaf hal_t0_acc_mmio_map_ok mmio) 0 91)
  (call-leaf expect (call-leaf hal_t0_acc_flash_ro_op_ok flash) 0 92)
  (call-leaf expect (call-leaf hal_t0_acc_flash_outcome outcome) -1 93))

;; Runs every check and ends the process.
(def t0_run ((write i64) (exit i64)) -> void
  (static-set! write-nr write)
  (static-set! exit-nr exit)
  (call-leaf test-uart-16550)
  (call-leaf test-uart-pl011)
  (call-leaf test-gpio)
  (call-leaf test-clocks)
  (call-leaf test-time-page)
  (call-leaf test-safety)
  (call-leaf test-spi-opcodes)
  (call-leaf test-spi-transfers)
  (call-leaf test-policies)
  (call-leaf stop (table-ref texts 1) 15 0))
