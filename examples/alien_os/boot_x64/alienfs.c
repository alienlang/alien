#include "alienfs.h"

#include <errno.h>

/* Reads batch 16 sectors (8 KiB) into the polled device's DMA window; append commits remain single-sector writes. */
extern const uint8_t *os_block_read8k(uint32_t sector);
extern void os_block_ack_isr(void);
extern int os_block_sector(uint32_t sector, int write, void *buf);
extern void *memcpy(void *, const void *, size_t);

/* Freestanding Typed Alien-S AlienFS v1 replay, codec, and entry-table leaves (boot-extra-leaves.o). */
extern int64_t afs_aln_kat_ok(uint8_t *st, uint64_t slen);
extern int64_t afs_aln_reset(uint8_t *entries, uint64_t elen, uint8_t *st, uint64_t slen);
extern int64_t afs_aln_replay_chunk(uint8_t *entries, uint64_t elen, uint8_t *st, uint64_t slen,
                                    const uint8_t *batch, uint64_t blen);
extern int64_t afs_aln_prep_op(const uint8_t *entries, uint64_t elen, uint8_t *st, uint64_t slen,
                               const uint8_t *key, uint64_t klen);
extern int64_t afs_aln_encode_crc(uint8_t *st, uint64_t slen, const uint8_t *key, uint64_t klen,
                                  const uint8_t *val, uint64_t vlen);
extern int64_t afs_aln_commit_rec(uint8_t *entries, uint64_t elen, uint8_t *st, uint64_t slen);
extern int64_t afs_aln_get_lookup(const uint8_t *entries, uint64_t elen, const uint8_t *key, uint64_t klen,
                                  int64_t hi);
extern int64_t afs_aln_list_from(const uint8_t *entries, uint64_t elen, uint8_t *out, uint64_t cap,
                                 int64_t cur_hi, int64_t mode);

enum {
    SUPER_SECTOR = 128, LOG_START = 129, LOG_END = 256,
    SECTOR_SIZE = 512, SECTORS_PER_READ = 16,
    REC_PUT = 1, REC_DEL = 2,
    FS_OFFLINE = 0, FS_BLANK = 1, FS_READY = 2, FS_WRITE_FAILED = 3
};

_Static_assert(LOG_END - LOG_START == ALIENFS_RECORDS, "cursor limit matches log capacity");
_Static_assert(SUPER_SECTOR % SECTORS_PER_READ == 0 && LOG_END % SECTORS_PER_READ == 0,
               "replay windows must fit entirely within the AlienFS volume");

struct entry {
    uint8_t key[ALIENFS_KEY_MAX], value[ALIENFS_VALUE_MAX];
    uint16_t vlen;
    uint8_t klen; /* Zero denotes a free slot. */
    uint8_t khash;
};

struct afs_state {
    uint64_t high_slot, tail, flags, next_sector, op_meta, op_kind;
    uint8_t crc_tab[1024], scratch[SECTOR_SIZE], rbuf[SECTOR_SIZE];
};

_Static_assert(sizeof(struct entry) == 292 && offsetof(struct entry, value) == 32 &&
               offsetof(struct entry, vlen) == 288 && offsetof(struct entry, klen) == 290 &&
               offsetof(struct entry, khash) == 291, "struct entry ABI must match afs_aln_* leaves");
_Static_assert(sizeof(struct afs_state) == 2096 && offsetof(struct afs_state, high_slot) == 0 &&
               offsetof(struct afs_state, tail) == 8 && offsetof(struct afs_state, flags) == 16 &&
               offsetof(struct afs_state, next_sector) == 24 && offsetof(struct afs_state, op_meta) == 32 &&
               offsetof(struct afs_state, op_kind) == 40 && offsetof(struct afs_state, crc_tab) == 48 &&
               offsetof(struct afs_state, scratch) == 1072 && offsetof(struct afs_state, rbuf) == 1584,
               "struct afs_state ABI must match afs_aln_* leaves");

static struct entry entries[LOG_END - LOG_START] __attribute__((section(".bss.cold")));
static struct afs_state st;

static unsigned fs_state(void) { return (unsigned)((st.flags >> 8) & 0xFFu); }
static void set_fs_state(unsigned s) { st.flags = (st.flags & ~UINT64_C(0xFF00)) | ((uint64_t)s << 8); }

/* IEEE 802.3 / ISO-HDLC known-answer test over ASCII "123456789". */
int alienfs_crc_selftest(void) {
    return afs_aln_kat_ok((uint8_t *)&st, sizeof st) == 1;
}

int alienfs_mount(uint64_t sectors) {
    afs_aln_reset((uint8_t *)entries, sizeof entries, (uint8_t *)&st, sizeof st);
    if (sectors < LOG_END) return -ENODEV;
    for (uint32_t base = SUPER_SECTOR; base < LOG_END; base += SECTORS_PER_READ) {
        const uint8_t *batch = os_block_read8k(base);
        st.op_meta = base;
        if (!batch || afs_aln_replay_chunk((uint8_t *)entries, sizeof entries, (uint8_t *)&st, sizeof st,
                                           batch, SECTORS_PER_READ * SECTOR_SIZE) != 0) {
            os_block_ack_isr();
            afs_aln_reset((uint8_t *)entries, sizeof entries, (uint8_t *)&st, sizeof st);
            return -EIO;
        }
    }
    os_block_ack_isr();
    return 0;
}

/* A failed write may have persisted anyway. Remount to reconcile before reusing its slot. */
static int write_sector_checked(uint32_t sector, uint8_t *buf) {
    if (!os_block_sector(sector, 1, buf)) return 0;
    set_fs_state(FS_WRITE_FAILED);
    return -EIO;
}

static int mutate_op(uint8_t op, const char *key, size_t klen, const char *val, size_t vlen) {
    static const uint8_t empty[1] = {0};
    if (!key || (!val && vlen) || vlen > ALIENFS_VALUE_MAX) return -EINVAL;
    st.op_kind = op;
    int64_t sb = afs_aln_prep_op((const uint8_t *)entries, sizeof entries, (uint8_t *)&st, sizeof st,
                                 (const uint8_t *)key, klen);
    if (sb < 0) return (int)sb;
    if (sb == 1) {
        if (write_sector_checked(SUPER_SECTOR, st.scratch)) return -EIO;
        set_fs_state(FS_READY);
    }
    if (afs_aln_encode_crc((uint8_t *)&st, sizeof st, (const uint8_t *)key, klen,
                           val ? (const uint8_t *)val : empty, vlen) != 0) return -EIO;
    int err = write_sector_checked((uint32_t)st.next_sector, st.rbuf);
    if (err) return err;
    return (int)afs_aln_commit_rec((uint8_t *)entries, sizeof entries, (uint8_t *)&st, sizeof st);
}

int alienfs_put(const char *key, size_t klen, const char *value, size_t vlen) {
    return mutate_op(REC_PUT, key, klen, value, vlen);
}

int alienfs_del(const char *key, size_t klen) {
    return mutate_op(REC_DEL, key, klen, NULL, 0);
}

int alienfs_get(const char *key, size_t klen, char *out, size_t cap) {
    if (!key || (!out && cap)) return -EINVAL;
    int64_t idx = afs_aln_get_lookup((const uint8_t *)entries, sizeof entries,
                                     (const uint8_t *)key, klen, (int64_t)st.high_slot);
    if (idx == -EINVAL) return -EINVAL;
    if (fs_state() == FS_OFFLINE) return -ENODEV;
    if (idx < 0) return (int)idx;
    const struct entry *e = &entries[idx];
    if (cap < e->vlen) return -ENOSPC;
    if (e->vlen) memcpy(out, e->value, e->vlen);
    return e->vlen;
}

int alienfs_list(char *out, size_t cap) {
    static uint8_t dummy[1];
    if (!out && cap) return -EINVAL;
    if (fs_state() == FS_OFFLINE) return -ENODEV;
    size_t ccap = (cap > (size_t)INT64_MAX) ? (size_t)INT64_MAX : cap;
    int64_t r = afs_aln_list_from((const uint8_t *)entries, sizeof entries,
                                  out ? (uint8_t *)out : dummy, ccap, (int64_t)st.high_slot << 16, 0);
    return (r < 0) ? (int)r : (int)(r & 0xFFFFFFFFll);
}

int alienfs_list_from(uint64_t cursor, char *out, size_t cap, uint64_t *next) {
    static uint8_t dummy[1];
    if ((!out && cap) || !next || cursor >= ALIENFS_RECORDS) return -EINVAL;
    if (fs_state() == FS_OFFLINE) return -ENODEV;
    size_t ccap = (cap > (size_t)INT64_MAX) ? (size_t)INT64_MAX : cap;
    int64_t r = afs_aln_list_from((const uint8_t *)entries, sizeof entries,
                                  out ? (uint8_t *)out : dummy, ccap,
                                  (int64_t)cursor | ((int64_t)st.high_slot << 16), 1);
    if (r < 0) { *next = 0; return (int)r; }
    *next = (uint64_t)(r >> 32);
    return (int)(r & 0xFFFFFFFFll);
}

int alienfs_recovered(void) { return (int)((st.flags >> 16) & 0xFFu); }
int alienfs_write_failed(void) { return fs_state() == FS_WRITE_FAILED; }
