;;; SMP EL1 bootstrap (early page tables, PSCI secondary start, PL011 UART status logger).
;;; Before translation, PC-relative static references and linker symbols denote physical addresses.

;; One contiguous allocation: kernel L0, L1, MMIO/RAM L2, eight RAM L3, boot-info L3,
;; then the temporary identity L0/L1/L2. Assembly supplies its PA (no static-to-int cast).
(static-buf g_boot_pt 65536 :align 4096 :section ".bss.boot_pt" :export)

;; Serializes PL011 UART status lines across CPUs 0..3 so SMP boot logs never interleave.
(static-buf g_uart_lock 8 :align 8)

;; Map only the aligned kernel sections in the 16 MiB window. Both linkers place
;; text at 0x40000000, then contiguous rodata and RW (including the EL1 stacks).
(def- boot_kernel_pages ((text_end i64) (ro_end i64) (rw_end i64)) -> i64
  (let ((pa i64 0x40000000) (off i64 0x4000))
    (while (< pa rw_end)
      ;; Normal WB, inner shareable, AF, EL1 only, UXN. Only read-only text clears PXN.
      (let ((flags i64 (cond ((< pa text_end) 0x0040000000000783)
                             ((< pa ro_end) 0x0060000000000783)
                             (else 0x0060000000000703))))
        (put-u64! g_boot_pt off (bit-or pa flags)))
      (set! off (+ off 8))
      (set! pa (+ pa 4096))))
  (return 0))

;; Clear the complete linker BSS before publishing any descriptors. The live EL1 stack
;; is outside this slice. Reject invalid section boundaries before touching memory.
(def- boot_build_tables ((pt i64) (text_end i64) (ro_end i64) (rw_end i64) (bss (slice u8 mut))) -> i64
  (if (or (!= (bit-and (bit-or (bit-or pt text_end) (bit-or ro_end rw_end)) 4095) 0)
          (<= text_end 0x40000000) (> text_end ro_end) (> ro_end pt)
          (> pt 0x41000000) (< rw_end (+ pt 0x20000)) (> rw_end 0x41000000)
          (< (len bss) (len g_boot_pt)) (> (len bss) (- (- rw_end ro_end) 65536)))
    (return -1))
  (slice-memset! bss 0 0 (len bss))
  ;; Kernel L0[0] -> L1[0..1] -> MMIO and RAM. Unspecified entries stay invalid.
  (put-u64! g_boot_pt 0 (+ pt 0x1003))
  (put-u64! g_boot_pt 0x1000 (+ pt 0x2003))
  (put-u64! g_boot_pt 0x1008 (+ pt 0x3003))
  ;; MMIO L2[64..95]: Device-nGnRnE, EL1 RW, PXN and UXN, 2 MiB blocks.
  (let ((i i64 64))
    (while (< i 96)
      (put-u64! g_boot_pt (+ 0x2000 (* i 8)) (bit-or (shl i 21) 0x0060000000000405))
      (set! i (+ i 1))))
  ;; RAM L2[0..7] -> eight consecutive 4 KiB tables.
  (let ((i i64 0))
    (while (< i 8)
      (put-u64! g_boot_pt (+ 0x3000 (* i 8)) (+ (+ pt 0x4003) (shl i 12)))
      (set! i (+ i 1))))
  (call-leaf boot_kernel_pages text_end ro_end rw_end)
  ;; RAM L2[31] -> boot-info L3[511] only (EL1 RO/NX); [32..33] blk/net/floor DMA;
  ;; [34] dedicated 2 MiB Normal NC media DMA (0x44400000..0x44600000), OS, RW/NX.
  (put-u64! g_boot_pt 0x30f8 (+ pt 0xc003))
  (put-u64! g_boot_pt 0xcff8 0x0060000043fff783)
  (put-u64! g_boot_pt 0x3100 0x0060000044000609)
  (put-u64! g_boot_pt 0x3108 0x0060000044200609)
  (put-u64! g_boot_pt 0x3110 0x0060000044400609)
  ;; TTBR0: L0[0] -> L1[1] -> L2[0]. Exactly one EL1 RX block, never a writable stack.
  (put-u64! g_boot_pt 0xd000 (+ pt 0xe003))
  (put-u64! g_boot_pt 0xe008 (+ pt 0xf003))
  (put-u64! g_boot_pt 0xf000 0x0040000040000781)
  (return 0))

;; Load translation registers from the finished tables and return SCTLR with M, C, I, WXN set and SPAN
;; clear. Shared by CPU 0 and secondary CPUs, which reuse the tables CPU 0 built. The actual enable must
;; follow the last physical stack access in entry_a64.S.
(def a64_boot_enable_regs ((pt i64)) -> i64
  (a64-dsb-sy)
  (a64-msr! MAIR_EL1 0x4400ff)
  (a64-msr! TCR_EL1 0xb5103510)
  (a64-msr! TTBR1_EL1 pt)
  (a64-msr! TTBR0_EL1 (+ pt 0xd000))
  (a64-isb)
  (a64-tlbi-vmalle1is)
  (a64-dsb-ish)
  (a64-isb)
  (return (bit-or (bit-and (a64-mrs SCTLR_EL1) (bit-not 0x800000)) 0x81005)))

;; Build the tables and return their address for a64_boot_enable_regs, or zero on layout failure.
(def a64_boot_prepare ((pt i64) (text_end i64) (ro_end i64) (rw_end i64) (bss (slice u8 mut))) -> i64
  (if (!= (call-leaf boot_build_tables pt text_end ro_end rw_end bss) 0) (return 0))
  (return pt))

;; First high-half call: replace the trampoline with the idle zero page and disable walks.
(def a64_boot_drop_identity ((idle_va i64)) -> i64
  (a64-msr! TTBR0_EL1 (bit-and idle_va 0x0000ffffffffffff))
  (a64-msr! TCR_EL1 (bit-or (a64-mrs TCR_EL1) 0x80))
  (a64-isb)
  (a64-tlbi-vmalle1is)
  (a64-dsb-ish)
  (a64-isb)
  (return 0))

;; Terminal wait for callers with a valid EL1 stack. A wakeup never resumes the caller.
(def a64_el1_wfe_halt () -> i64
  (while (= 1 1) (a64-wfe))
  (return 0))

;; PSCI 0.2 SYSTEM_OFF over HVC. Firmware unexpectedly returning is also terminal.
(def a64_el1_psci_system_off () -> i64
  (let-mv ((r0 i64) (r1 i64) (r2 i64) (r3 i64)) (a64-hvc0 0x84000008 0 0 0)
    (return (call-leaf a64_el1_wfe_halt))))

;; Start CPUs 1..3 with PSCI CPU_ON (SMC64/HVC64 id 0xc4000003). Each service needs its own CPU, because a
;; domain is never switched out while it waits. Returns the number of CPUs the firmware accepted.
(def a64_boot_start_secondaries ((entry_pa i64)) -> i64
  (let ((cpu i64 1) (started i64 0))
    (while (< cpu 4)
      (let-mv ((r0 i64) (r1 i64) (r2 i64) (r3 i64)) (a64-hvc0 0xc4000003 cpu entry_pa 0)
        (if (= r0 0) (set! started (+ started 1))))
      (set! cpu (+ cpu 1)))
    (return started)))

;; Write one byte to a PL011 UART slice with a bounded TXFF wait so an absent or unclocked UART never hangs.
(def- uart_putc ((uart (slice u8 mut)) (ch i64)) -> i64
  (let ((spins i64 0))
    (while (and (< spins 65536) (!= (bit-and (mmio-load-u32 uart 0x18) 32) 0))
      (set! spins (+ spins 1)))
    (if (>= spins 65536) (return -1))
    (mmio-put-u32! uart 0 (bit-and ch 255))
    (return 0)))

;; Emit up to eight little-endian ASCII bytes packed into an i64, stopping at the first zero byte.
(def- uart_put_packed ((uart (slice u8 mut)) (word i64)) -> i64
  (let ((w i64 word) (i i64 0))
    (while (and (< i 8) (!= (bit-and w 255) 0))
      (if (!= (call-leaf uart_putc uart (bit-and w 255)) 0) (return -1))
      (set! w (shr w 8))
      (set! i (+ i 1)))
    (return 0)))

;; Emit a non-negative decimal integer without allocation.
(def- uart_put_u64 ((uart (slice u8 mut)) (val i64)) -> i64
  (let ((v i64 val) (div i64 1) (lim i64 (/ val 10)))
    (while (<= div lim)
      (set! div (* div 10)))
    (while (> div 0)
      (let ((d i64 (/ v div)))
        (if (!= (call-leaf uart_putc uart (+ 48 d)) 0) (return -1))
        (set! v (- v (* d div)))
        (set! div (/ div 10)))))
  (return 0))

;; Emit a signed decimal integer without allocation or INT64_MIN negation overflow.
(def- uart_put_dec ((uart (slice u8 mut)) (val i64)) -> i64
  (if (>= val 0) (return (call-leaf uart_put_u64 uart val)))
  (if (!= (call-leaf uart_putc uart 45) 0) (return -1))
  (let ((q i64 (/ val -10)) (r i64 (- (* (/ val -10) -10) val)))
    (if (> q 0)
      (if (!= (call-leaf uart_put_u64 uart q) 0) (return -1)))
    (return (call-leaf uart_putc uart (+ 48 r)))))

;; Emit one atomic PL011 status line: tag 0=BOOT rc, 1=SMP up, 2=CPU on, 3=READY dom, 4=FAULT cpu,
;; 5=GPU ok, 6=INP ok, 7=SND ok, 8=SCAN ok.
;; Returns -1 without touching UART MMIO if g_uart_lock is not acquired within the bounded spin limit.
(def a64_uart_log_event ((uart (slice u8 mut)) (tag i64) (val i64)) -> i64
  (if (< (len uart) 4096) (return -1))
  (let ((body i64 (cond ((= tag 0) 0x3d637220544f4f42)
                        ((= tag 1) 0x003d707520504d53)
                        ((= tag 2) 0x003d6e6f20555043)
                        ((= tag 3) 0x3d64205944414552)
                        ((= tag 4) 0x3d6320544c554146)
                        ((= tag 5) 0x003d6b6f20555047)
                        ((= tag 6) 0x003d6b6f20504e49)
                        ((= tag 7) 0x003d6b6f20444e53)
                        ((= tag 8) 0x3d6b6f204e414353)
                        (else 0))))
    (if (= body 0) (return -2))
    (let ((spins i64 0) (locked i64 0))
      (while (and (< spins 1000000) (= locked 0))
        (if (= (atomic-cas-u64! g_uart_lock 0 0 1) 0)
          (set! locked 1)
          (set! spins (+ spins 1))))
      (if (= locked 0) (return -1))
      (let ((cr i64 (mmio-load-u32 uart 0x30)))
        (if (!= (bit-and cr 0x101) 0x101)
          (mmio-put-u32! uart 0x30 (bit-or cr 0x301))))
      (let ((rc i64 (call-leaf uart_put_packed uart 0x3a3436415f534f41)))
        (if (= rc 0) (set! rc (call-leaf uart_put_packed uart body)))
        (if (= rc 0) (set! rc (call-leaf uart_put_dec uart val)))
        (if (= rc 0) (set! rc (call-leaf uart_putc uart 13)))
        (if (= rc 0) (set! rc (call-leaf uart_putc uart 10)))
        (a64-dsb-sy)
        (atomic-store-rel-u64! g_uart_lock 0 0)
        (return rc)))))
