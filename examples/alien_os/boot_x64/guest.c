/* Compile-time ABI layout lock for Ring-0 guest_core.o (emitted in Pure Alien by
 * boot_ring0_emit.aln) and freestanding Typed Alien-S leaves (kernel_emit.aln,
 * boot_hal_isa.aln, boot_extra_leaves*.aln). */
#include "boot_bench_protocol.h"
#include "user_domain.h"
#include <stddef.h>
#include <stdint.h>

#define SLOTS 8u
#define PAGE 4096u
#define DMA_PAYLOAD 512u
#define BLK_RING_BYTES 289u

struct __attribute__((packed)) tss64 {
  uint32_t reserved0;
  uint64_t rsp[3], reserved1, ist[7], reserved2;
  uint16_t reserved3, iomap;
};
struct __attribute__((packed)) gate64 {
  uint16_t lo, selector;
  uint8_t ist, type;
  uint16_t mid;
  uint32_t hi, reserved;
};
struct domain {
  uint32_t active, frame;
  char name[24];
};
struct guest_state {
  uint64_t blk_sectors, boot_ram, flags, boot_memmap_entries, active_count;
  uint64_t probe_slot, probe_vector, probe_running;
  int64_t fs_status;
  struct domain domains[SLOTS];
  uint8_t bitmap[8];
};
struct guest_cmd_buf {
  uint64_t act[8];
  struct kv_request req;
  uint8_t out[4352];
  uint64_t st[8];
};
struct kernel_ctrl {
  _Alignas(16) struct gate64 idt[256];
  _Alignas(16) struct tss64 tss;
  _Alignas(16) uint8_t caps[16 * 32], objs[8 * 16], ring[16 + 4 * 24];
};

_Static_assert(
    sizeof(struct tss64) == 104 && offsetof(struct tss64, rsp) == 4 &&
        offsetof(struct tss64, ist) == 36 && offsetof(struct tss64, iomap) == 102 &&
        sizeof(struct gate64) == 16 && offsetof(struct gate64, selector) == 2 &&
        offsetof(struct gate64, ist) == 4 && offsetof(struct gate64, type) == 5 &&
        offsetof(struct gate64, mid) == 6 && offsetof(struct gate64, hi) == 8 &&
        offsetof(struct gate64, reserved) == 12 && sizeof(struct kernel_ctrl) == 4960 &&
        offsetof(struct kernel_ctrl, tss) == 4096 && offsetof(struct kernel_ctrl, caps) == 4208 &&
        offsetof(struct kernel_ctrl, objs) == 4720 && offsetof(struct kernel_ctrl, ring) == 4848,
    "x86 TSS/IDT/kernel_ctrl layout must match boot_ring0_emit.aln and guest_aln_* leaves");
_Static_assert(
    sizeof(struct domain) == 32 && offsetof(struct domain, frame) == 4 &&
        offsetof(struct domain, name) == 8 && sizeof(struct guest_state) == 336 &&
        offsetof(struct guest_state, boot_ram) == 8 && offsetof(struct guest_state, flags) == 16 &&
        offsetof(struct guest_state, boot_memmap_entries) == 24 &&
        offsetof(struct guest_state, active_count) == 32 &&
        offsetof(struct guest_state, probe_slot) == 40 &&
        offsetof(struct guest_state, probe_running) == 56 &&
        offsetof(struct guest_state, fs_status) == 64 &&
        offsetof(struct guest_state, domains) == 72 &&
        offsetof(struct guest_state, bitmap) == 328 && sizeof(struct guest_cmd_buf) == 4800 &&
        offsetof(struct guest_cmd_buf, req) == 64 && offsetof(struct guest_cmd_buf, out) == 384 &&
        offsetof(struct guest_cmd_buf, st) == 4736,
    "guest_state/guest_cmd_buf ABI layout must match boot_ring0_emit.aln and guest4_* leaves");
_Static_assert(
    sizeof(ALIENFS_DEFER_CMDLINE) == 14 && sizeof(ALIENOS_KVM_BENCH_CMDLINE) == 34 &&
        WARM_GUEST_LOW_GPA == 0x7000u && WARM_GUEST_HIGH_GPA == 0x7fe000u &&
        WARM_GUEST_CANARY == UINT64_C(0x13579bdf2468ace0) && BLK_RING_BYTES <= DMA_PAYLOAD &&
        DMA_PAYLOAD + 2u * PAGE == 8704u && sizeof(struct kv_request) == 320 &&
        offsetof(struct kv_request, key_len) == 0 && offsetof(struct kv_request, value_len) == 8 &&
        offsetof(struct kv_request, cursor) == 16 && offsetof(struct kv_request, result) == 24 &&
        offsetof(struct kv_request, key) == 32 && offsetof(struct kv_request, value) == 64 &&
        USER_KEY_BYTES == 32 && USER_VALUE_BYTES == 256 && ALIENFS_KEY_MAX == 32 &&
        ALIENFS_VALUE_MAX == 256 && ALIENFS_RECORDS == 127 &&
        2096u + sizeof(struct kv_request) <= 39504u,
    "PVH cmdline, warm canary GPAs, virtio DMA, and kv_request/AlienFS ABI must match leaves");
