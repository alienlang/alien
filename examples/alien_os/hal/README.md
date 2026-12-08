# AlienOS HW-HAL Embedded Bus & Read-Only Raw-Flash Modules (`ahal-3`)

This directory hosts the HW-HAL build driver (`build_hal.aln`) and documentation for the pure control-plane bus transducers delivered by track `ahal-3` of [`docs/ALIEN-OS-HW-HAL-DESIGN.md`](../../../docs/ALIEN-OS-HW-HAL-DESIGN.md).

## Architecture (Model-First Gate)

Every bus driver in `ahal-3` is a pure (`--caps none`) control-plane transducer of type `(DrvState, DevEvent) -> DrvStep` that emits only the frozen `BusOp` vocabulary from [`lib/os_hal_types.aln`](../../../lib/os_hal_types.aln) (`MmioRd`, `MmioWr`, `Fence`, `WaitEvent`, `DelayUs`, `DmaSync`, `FwCall`). The same transducer code runs deterministically against the simulation models in [`lib/os_hal_sim_bus.aln`](../../../lib/os_hal_sim_bus.aln) today and against hardware Typed Alien-S leaves once freestanding targets and the ISR calling convention land.

## Delivered Modules

- [`lib/os_hal_uart.aln`](../../../lib/os_hal_uart.aln): Polled ARM PL011 and MMIO NS16550 (1-byte and 4-byte register stride) UART init, TX and RX with readback verification and bounded polling.
- [`lib/os_hal_gpio.aln`](../../../lib/os_hal_gpio.aln): ARM PL061 (8 pins) and BCM2835 GPIO (54 pins) with per-pin individual grant bitmasks (`ERR_RIGHTS` with zero `BusOp`s on ungranted pins) and readback verification.
- [`lib/os_hal_spi.aln`](../../../lib/os_hal_spi.aln): Polled PL022, DesignWare APB SSI and BCM2835 SPI0 controllers with explicit chip-select control (`spi-cs-begin`, `cs-hold`) so flash command layers know exact command-frame boundaries.
- [`lib/os_hal_i2c.aln`](../../../lib/os_hal_i2c.aln): Polled DesignWare I2C and BCM2835 BSC controllers with 7-bit address validation (`0x08..0x77`), NACK detection, combined write-read (repeated START), and bounded clock stretching.
- [`lib/os_hal_dma.aln`](../../../lib/os_hal_dma.aln): Kernel-only non-IOMMU DMA (Section 6.1) with cache-line-aligned exclusive bounce-buffer and FIFO descriptor validation (`dma-desc-ok-p`), clean-before-device-read (`DMA-TO-DEVICE`), and invalidate-before-and-after-device-write (`DMA-FROM-DEVICE` / `DMA-BIDIR`) cache maintenance.
- [`lib/os_hal_spinor.aln`](../../../lib/os_hal_spinor.aln): Read-only v1 SPI-NOR discovery (JEDEC ID `0x9F`, SFDP BFPT and 4BAIT `0x5A`, unique ID `0x4B`), supported-part table, status polling (`0x05`), 3-byte (`0x03`) and dedicated 4-byte (`0x13`) reads, enforcing the Section 6.3 rule that parts above 16 MiB without declared 4-byte opcodes are refused (never stateful `EN4B`).
- [`lib/os_hal_spinand.aln`](../../../lib/os_hal_spinand.aln): Read-only v1 SPI-NAND discovery (`0x9F`), supported-part table, get-feature (`0x0F`), volatile on-die ECC enable on config register `0xB0` only (`0x1F 0xB0`), page read (`0x13` + OIP poll + `0x03`), 4-class ECC classification (uncorrectable returns `DevErrClean ERR_DEV_FAULT` with `diag = 3`), multi-page range reads, and factory bad-block marker reads.
- [`lib/os_hal_sim_bus.aln`](../../../lib/os_hal_sim_bus.aln): Test-only deterministic models of all controllers and flash parts with Section 7.1 MMIO contract checking (exact width, RW permissions, readback before delay/poll), DMA cache-sync logging, and forbidden raw-flash opcode detection. Excluded from all deployable profiles.

## Raw Flash Read-Only Policy (v1)

Per Section 6.2 of the design, raw flash is read-only in v1. Neither `os_hal_spinor` nor `os_hal_spinand` exports program, erase, or non-volatile register-write entry points, satisfying the `T0` linked-symbol bans in [`tests/run_os_hal_modularity_test.aln`](../../../tests/run_os_hal_modularity_test.aln).

## Running the Suites

```sh
# Run the embedded bus and read-only raw-flash suite directly:
build/alien-run --lib-dir lib tests/run_alienhal_bus_test.aln

# Run the full HW-HAL core, modularity, platform and bus suites:
make test-os-hal
```
