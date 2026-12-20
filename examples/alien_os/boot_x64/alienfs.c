/* Thin freestanding C ABI wrapper linking canonical kernel-leaves.o VirtIO-Blk I/O
 * with unified Typed Alien-S AlienFS volume state leaves (boot-extra-leaves.o). */
#include "alienfs.h"
#include "user_abi.h"

extern void *memcpy(void *, const void *, size_t);
extern void *os_blk_mmio(uint8_t **dma_out);
extern void os_blk_disable(void);
extern int64_t boot_blk_read8k(void *, size_t, void *, size_t, uintptr_t, uint64_t);
extern int64_t boot_blk_request(void *, size_t, void *, size_t, uintptr_t, uint64_t);
extern int64_t boot_blk_ack_isr(void *, size_t);
extern int64_t afs_vol_op(uint8_t *vol, uint64_t vlen, const uint8_t *batch, uint64_t blen, int64_t op);

struct entry {
    uint8_t key[ALIENFS_KEY_MAX], value[ALIENFS_VALUE_MAX];
    uint16_t vlen;
    uint8_t klen, khash;
};

struct afs_state {
    uint64_t high_slot, tail, flags, next_sector, op_meta, op_kind;
    uint8_t crc_tab[1024], scratch[512], rbuf[512];
};

struct afs_vol {
    struct afs_state st;
    struct kv_request req;
    struct entry entries[ALIENFS_RECORDS];
};

_Static_assert(sizeof(struct entry) == 292 && offsetof(struct entry, value) == 32 &&
               offsetof(struct entry, vlen) == 288 && offsetof(struct entry, klen) == 290 &&
               offsetof(struct entry, khash) == 291 && sizeof(struct afs_state) == 2096 &&
               offsetof(struct afs_state, high_slot) == 0 && offsetof(struct afs_state, tail) == 8 &&
               offsetof(struct afs_state, flags) == 16 && offsetof(struct afs_state, next_sector) == 24 &&
               offsetof(struct afs_state, op_meta) == 32 && offsetof(struct afs_state, op_kind) == 40 &&
               offsetof(struct afs_state, crc_tab) == 48 && offsetof(struct afs_state, scratch) == 1072 &&
               offsetof(struct afs_state, rbuf) == 1584 && sizeof(struct afs_vol) == 39504 &&
               offsetof(struct afs_vol, req) == 2096 && offsetof(struct afs_vol, entries) == 2416,
               "afs_vol ABI layout must match afs_vol_* Typed Alien-S leaves");

static struct afs_vol vol __attribute__((section(".bss.cold")));
static const uint8_t empty_batch[1];

static int64_t vol_op(const uint8_t *batch, size_t blen, int64_t op) {
    return afs_vol_op((uint8_t *)&vol, sizeof vol, batch, blen, op);
}

static int blk_write512(uint64_t sector, const uint8_t *src) {
    uint8_t *dma;
    void *mmio = os_blk_mmio(&dma);
    if (!mmio) return -5;
    memcpy(dma + 512, src, 512);
    int64_t rc = boot_blk_request(mmio, 512, dma, 8704, (uintptr_t)dma, (sector << 2) | 1u);
    if (rc == -2 || rc == -3) os_blk_disable();
    return rc == 0 ? 0 : -5;
}

int alienfs_crc_selftest(void) { return vol_op(empty_batch, 1, 2) == 1; }

int alienfs_mount(uint64_t sectors) {
    (void)vol_op(empty_batch, 1, 0);
    uint8_t *dma;
    void *mmio = os_blk_mmio(&dma);
    if (sectors < 256u || !mmio) return -19;
    for (uint64_t base = 128; base < 256; base += 16) {
        int64_t rc = boot_blk_read8k(mmio, 512, dma, 8704, (uintptr_t)dma, base);
        if (rc != 0) {
            (void)boot_blk_ack_isr(mmio, 512);
            if (rc == -2 || rc == -3) os_blk_disable();
            (void)vol_op(empty_batch, 1, 0);
            return -5;
        }
        vol.st.op_meta = base;
        if (vol_op(dma + 512, 8192, 1) != 0) {
            (void)boot_blk_ack_isr(mmio, 512);
            (void)vol_op(empty_batch, 1, 0);
            return -5;
        }
    }
    (void)boot_blk_ack_isr(mmio, 512);
    return 0;
}

int alienfs_exec_req(unsigned op, struct kv_request *r) {
    vol.req = *r;
    if (op == SYS_FS_GET || op == SYS_FS_LIST) {
        int rc = (int)vol_op(empty_batch, 1, (int64_t)op);
        *r = vol.req;
        return rc;
    }
    if (op != SYS_FS_PUT && op != SYS_FS_DEL) return -22;
    int64_t prep = vol_op(empty_batch, 1, (int64_t)op);
    if (prep < 0) return (int)prep;
    if (prep == 1) {
        if (blk_write512(128, vol.st.scratch) != 0) {
            (void)vol_op(empty_batch, 1, 13);
            return -5;
        }
        (void)vol_op(empty_batch, 1, 14);
    }
    if (blk_write512(vol.st.next_sector, vol.st.rbuf) != 0) {
        (void)vol_op(empty_batch, 1, 13);
        return -5;
    }
    return (int)vol_op(empty_batch, 1, 15);
}

uint64_t alienfs_status_word(void) {
    return (uint64_t)(((vol.st.flags >> 8) & 0xFFu) == 3u) | (((vol.st.flags >> 16) & 0xFFu) << 8);
}
