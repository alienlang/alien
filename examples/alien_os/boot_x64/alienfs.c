/* Thin freestanding C ABI wrapper linking canonical kernel-leaves.o VirtIO-Blk I/O
 * with the dual-arch Typed Alien-S AlienFS state machine (afs4_step in boot-extra-leaves.o). */
#include "alienfs.h"
#include "user_abi.h"

extern void *memcpy(void *, const void *, size_t), *os_blk_mmio(uint8_t **);
extern void os_blk_disable(void);
extern int64_t boot_blk_read8k(void *, size_t, void *, size_t, uintptr_t, uint64_t);
extern int64_t boot_blk_request(void *, size_t, void *, size_t, uintptr_t, uint64_t);
extern int64_t boot_blk_ack_isr(void *, size_t);
extern int64_t afs4_step(uint8_t *, uint64_t, const uint8_t *, uint64_t, uint8_t *, uint64_t);

#define AFS_VOL_BYTES 39504u
#define AFS_REQ_OFF 2096u

_Static_assert(sizeof(struct kv_request) == 320 && ALIENFS_RECORDS == 127 &&
               ALIENFS_KEY_MAX == 32 && ALIENFS_VALUE_MAX == 256 &&
               AFS_REQ_OFF + sizeof(struct kv_request) <= AFS_VOL_BYTES &&
               offsetof(struct kv_request, key_len) == 0 && offsetof(struct kv_request, value_len) == 8 &&
               offsetof(struct kv_request, cursor) == 16 && offsetof(struct kv_request, result) == 24 &&
               offsetof(struct kv_request, key) == 32 && offsetof(struct kv_request, value) == 64,
               "kv_request and AlienFS volume ABI must match afs4_step Typed Alien-S leaves");

static _Alignas(8) uint8_t vol[AFS_VOL_BYTES] __attribute__((section(".bss.cold")));

static int64_t afs_run(uint64_t phase, uint64_t a0, struct kv_request *r) {
    uint8_t *dma = NULL;
    void *mmio = os_blk_mmio(&dma);
    uint64_t a[4] = {phase, 0, a0, mmio != NULL};
    if (r) memcpy(vol + AFS_REQ_OFF, r, sizeof *r);
    for (;;) {
        int64_t act = afs4_step(vol, sizeof vol, mmio ? dma + 512 : vol, mmio ? 8192u : 1u,
                                (uint8_t *)a, sizeof a);
        if (act == 0) {
            if (r && a[3]) memcpy(r, vol + AFS_REQ_OFF, sizeof *r);
            return (int64_t)a[1];
        }
        if (act == 1) {
            a[1] = (uint64_t)boot_blk_read8k(mmio, 512, dma, 8704, (uintptr_t)dma, a[2]);
        } else if (act == 2) {
            mmio = os_blk_mmio(&dma);
            if (mmio) memcpy(dma + 512, vol + a[3], 512);
            int64_t rc = mmio ? boot_blk_request(mmio, 512, dma, 8704, (uintptr_t)dma, (a[2] << 2) | 1u) : -1;
            if (rc == -2 || rc == -3) os_blk_disable();
            a[1] = rc == 0 ? 0u : (uint64_t)(int64_t)-5;
        } else if (act == 3) {
            (void)boot_blk_ack_isr(mmio, 512);
            if (a[3]) os_blk_disable();
        }
    }
}

int alienfs_crc_selftest(void) { return afs_run(20, 0, NULL) == 1; }
int alienfs_mount(uint64_t sectors) { return (int)afs_run(0, sectors, NULL); }
int alienfs_exec_req(unsigned op, struct kv_request *r) { return (int)afs_run(10, op, r); }
uint64_t alienfs_status_word(void) { return (uint64_t)afs_run(21, 0, NULL); }
