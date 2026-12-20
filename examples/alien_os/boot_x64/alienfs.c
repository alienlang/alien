#include "alienfs.h"

#include <errno.h>

/* Reads batch 16 sectors (8 KiB) into the polled device's DMA window; append commits remain single-sector writes. */
extern const uint8_t *os_block_read8k(uint32_t sector);
extern void os_block_ack_isr(void);
extern int os_block_sector(uint32_t sector, int write, void *buf);
extern void *memcpy(void *, const void *, size_t);

/* Freestanding Typed Alien-S AlienFS v1 codec & entry-table leaves (boot-extra-leaves.o). */
extern int64_t afs_aln_crc32_init_tab(uint8_t *tab, uint64_t tlen);
extern int64_t afs_aln_crc32(const uint8_t *buf, uint64_t len, const uint8_t *tab, uint64_t tlen, int64_t n);
extern int64_t afs_aln_zero_bytes(const uint8_t *buf, uint64_t len, int64_t off, int64_t n);
extern int64_t afs_aln_valid_super(const uint8_t *buf, uint64_t len);
extern int64_t afs_aln_fill_super(uint8_t *buf, uint64_t len, const uint8_t *tab, uint64_t tlen);
extern int64_t afs_aln_first_format_ok(const uint8_t *buf, uint64_t len, uint8_t *exp, uint64_t exp_len,
                                       const uint8_t *tab, uint64_t tlen);
extern int64_t afs_aln_valid_key(const uint8_t *buf, uint64_t len, int64_t off, int64_t klen);
extern int64_t afs_aln_valid_record(const uint8_t *buf, uint64_t len, int64_t sector);
extern int64_t afs_aln_encode_record(uint8_t *buf, uint64_t blen, const uint8_t *key, uint64_t klen,
                                     const uint8_t *val, uint64_t vlen);
extern int64_t afs_aln_find_entry(const uint8_t *entries, uint64_t elen, const uint8_t *key, uint64_t klen,
                                  int64_t hi_ins);
extern int64_t afs_aln_apply_record(uint8_t *entries, uint64_t elen, const uint8_t *buf, uint64_t blen, int64_t idx);
extern int64_t afs_aln_list_from(const uint8_t *entries, uint64_t elen, uint8_t *out, uint64_t cap,
                                 int64_t cur_hi, int64_t mode);

/* v1 on disk, all integers little-endian. Each sector ends with CRC-32/ISO-HDLC
 * over bytes [0, 508). Padding before the CRC is zero.
 * Sector 128: "ALIENFS\0", u32 version, u32 start sector, u32 region length.
 * Sectors 129..255: "AFR1", u32 sequence (sector - 128), u8 op, u8 key length,
 * u16 value length, then the key and value bytes. A delete has no value.
 * A log is a contiguous prefix of durable records. Only its first unused slot
 * can contain a torn write; any later nonzero sector makes replay fail closed. */
enum {
    SUPER_SECTOR = 128, LOG_START = 129, LOG_END = 256,
    SECTOR_SIZE = 512, CRC_OFF = 508, SECTORS_PER_READ = 16,
    REC_SEQ = 4, REC_OP = 8, REC_KLEN = 9, REC_DATA = 12,
    REC_PUT = 1, REC_DEL = 2
};

_Static_assert(REC_DATA + ALIENFS_KEY_MAX + ALIENFS_VALUE_MAX <= CRC_OFF, "record fits sector");
_Static_assert(LOG_END - LOG_START == ALIENFS_RECORDS, "cursor limit matches log capacity");
_Static_assert(SUPER_SECTOR % SECTORS_PER_READ == 0 && LOG_END % SECTORS_PER_READ == 0,
               "replay windows must fit entirely within the AlienFS volume");

struct entry {
    uint8_t key[ALIENFS_KEY_MAX], value[ALIENFS_VALUE_MAX];
    uint16_t vlen;
    uint8_t klen; /* Zero denotes a free slot. */
    uint8_t khash;
};

_Static_assert(sizeof(struct entry) == 292 && offsetof(struct entry, value) == 32 &&
               offsetof(struct entry, vlen) == 288 && offsetof(struct entry, klen) == 290 &&
               offsetof(struct entry, khash) == 291, "struct entry ABI must match afs_aln_* leaves");

static struct entry entries[LOG_END - LOG_START] __attribute__((section(".bss.cold")));
static uint8_t crc_tab[1024];
static int crc_tab_ready;
static size_t high_slot;
static enum { FS_OFFLINE, FS_BLANK, FS_READY, FS_WRITE_FAILED } state;
static uint32_t next_sector;
static int recovered;

static const uint8_t *ensure_crc_tab(void) {
    if (!crc_tab_ready) {
        if (afs_aln_crc32_init_tab(crc_tab, sizeof crc_tab) != 0) return NULL;
        crc_tab_ready = 1;
    }
    return crc_tab;
}

static uint32_t read32(const uint8_t *p) {
    uint32_t v;
    __builtin_memcpy(&v, p, sizeof v);
    return v;
}

static void write32(uint8_t *p, uint32_t v) {
    __builtin_memcpy(p, &v, sizeof v);
}

static int valid_key_arg(const char *key, size_t klen) {
    return key != NULL && afs_aln_valid_key((const uint8_t *)key, klen, 0, (int64_t)klen) == 1;
}

/* IEEE 802.3 / ISO-HDLC known-answer test over ASCII "123456789". */
int alienfs_crc_selftest(void) {
    static const uint8_t kat[9] = {'1', '2', '3', '4', '5', '6', '7', '8', '9'};
    const uint8_t *tab = ensure_crc_tab();
    if (!tab) return 0;
    return (uint32_t)afs_aln_crc32(kat, sizeof kat, tab, sizeof crc_tab, sizeof kat) == UINT32_C(0xcbf43926);
}

/* Clear the unpublished view as well as the metadata on a failed replay. */
static void reset_volume(void) {
    for (size_t i = 0; i < high_slot; ++i) entries[i] = (struct entry){0};
    high_slot = 0;
    state = FS_OFFLINE;
    recovered = ALIENFS_NOT_RECOVERED;
    next_sector = 0;
}

static int replay_volume(void) {
    const uint8_t *tab = ensure_crc_tab();
    if (!tab) return -EIO;
    const uint8_t *batch = os_block_read8k(SUPER_SECTOR);
    if (!batch) { os_block_ack_isr(); return -EIO; }
    const uint8_t *buf = batch;
    int blank = (afs_aln_zero_bytes(buf, SECTOR_SIZE, 0, SECTOR_SIZE) == 1);
    int torn = !blank && read32(buf + CRC_OFF) != (uint32_t)afs_aln_crc32(buf, SECTOR_SIZE, tab, sizeof crc_tab, CRC_OFF);
    uint8_t exp[SECTOR_SIZE];
    if (!blank && (torn ? !afs_aln_first_format_ok(buf, SECTOR_SIZE, exp, SECTOR_SIZE, tab, sizeof crc_tab)
                        : !afs_aln_valid_super(buf, SECTOR_SIZE))) {
        os_block_ack_isr();
        return -EIO;
    }
    /* Even a recognizable torn format is recoverable only if the log is empty. */
    blank |= torn;
    uint32_t tail = LOG_END;
    for (uint32_t sector = LOG_START; sector < LOG_END; ++sector) {
        unsigned slot = sector % SECTORS_PER_READ;
        if (!slot) {
            batch = os_block_read8k(sector);
            if (!batch) { os_block_ack_isr(); return -EIO; }
        }
        buf = batch + slot * SECTOR_SIZE;
        int empty = (afs_aln_zero_bytes(buf, SECTOR_SIZE, 0, SECTOR_SIZE) == 1);
        if (blank || tail != LOG_END) {
            /* Do not format foreign data or append across a hole in the log. */
            if (!empty) { os_block_ack_isr(); return -EIO; }
        } else if (empty || read32(buf + CRC_OFF) != (uint32_t)afs_aln_crc32(buf, SECTOR_SIZE, tab, sizeof crc_tab, CRC_OFF)) {
            tail = sector;
            torn = !empty;
        } else {
            /* A CRC-valid record with invalid fields is not a torn sector. */
            if (!afs_aln_valid_record(buf, SECTOR_SIZE, (int64_t)sector)) { os_block_ack_isr(); return -EIO; }
            int64_t hi_ins = (int64_t)high_slot | ((buf[REC_OP] == REC_PUT ? 1ll : 0ll) << 16);
            int64_t idx = afs_aln_find_entry((const uint8_t *)entries, sizeof entries,
                                             buf + REC_DATA, buf[REC_KLEN], hi_ins);
            if (idx < 0) { os_block_ack_isr(); return -EIO; }
            int64_t arc = afs_aln_apply_record((uint8_t *)entries, sizeof entries, buf, SECTOR_SIZE, idx);
            if (arc < 0) { os_block_ack_isr(); return -EIO; }
            if (arc == 1 && (size_t)idx >= high_slot) high_slot = (size_t)idx + 1;
        }
    }
    os_block_ack_isr();
    next_sector = blank ? LOG_START : tail;
    if (torn) recovered = blank ? ALIENFS_RECOVERED_FORMAT : ALIENFS_RECOVERED_TAIL;
    state = blank ? FS_BLANK : FS_READY;
    return 0;
}

int alienfs_mount(uint64_t sectors) {
    reset_volume();
    if (sectors < LOG_END) return -ENODEV;
    int status = replay_volume();
    if (status) reset_volume();
    return status;
}

/* A failed write may have persisted anyway. Remount to reconcile before reusing its slot. */
static int write_sector_checked(uint32_t sector, uint8_t *buf) {
    if (!os_block_sector(sector, 1, buf)) return 0;
    state = FS_WRITE_FAILED;
    return -EIO;
}

static int append_rec(int64_t idx, uint8_t op, const char *key, size_t klen, const char *value, size_t vlen) {
    static const uint8_t empty[1] = {0};
    const uint8_t *tab = ensure_crc_tab();
    if (!tab) return -EIO;
    /* replay_volume initializes next_sector to LOG_START for FS_BLANK and to tail for FS_READY. */
    if (next_sector == LOG_END) return -ENOSPC;
    if (next_sector < LOG_START || next_sector > LOG_END) return -EIO;
    if (state == FS_BLANK) {
        uint8_t sbuf[SECTOR_SIZE];
        if (next_sector != LOG_START || afs_aln_fill_super(sbuf, sizeof sbuf, tab, sizeof crc_tab) != 0 ||
            write_sector_checked(SUPER_SECTOR, sbuf)) return -EIO;
        state = FS_READY;
    }
    uint8_t buf[SECTOR_SIZE];
    uint32_t seq = next_sector - SUPER_SECTOR;
    __builtin_memcpy(buf + REC_SEQ, &seq, sizeof seq);
    buf[REC_OP] = op;
    if (afs_aln_encode_record(buf, sizeof buf, (const uint8_t *)key, klen,
                              value ? (const uint8_t *)value : empty, vlen) != 0) return -EIO;
    write32(buf + CRC_OFF, (uint32_t)afs_aln_crc32(buf, SECTOR_SIZE, tab, sizeof crc_tab, CRC_OFF));
    int err = write_sector_checked(next_sector, buf);
    if (err) return err;
    ++next_sector;
    int64_t arc = afs_aln_apply_record((uint8_t *)entries, sizeof entries, buf, sizeof buf, idx);
    if (arc < 0) return -EIO;
    if (arc == 1 && (size_t)idx >= high_slot) high_slot = (size_t)idx + 1;
    return 0;
}

int alienfs_put(const char *key, size_t klen, const char *value, size_t vlen) {
    if (!valid_key_arg(key, klen) || (!value && vlen) || vlen > ALIENFS_VALUE_MAX) return -EINVAL;
    if (state == FS_OFFLINE) return -ENODEV;
    if (state == FS_WRITE_FAILED) return -EIO;
    int64_t idx = afs_aln_find_entry((const uint8_t *)entries, sizeof entries,
                                     (const uint8_t *)key, klen, (int64_t)high_slot | (1ll << 16));
    if (idx < 0) return -ENOSPC;
    return append_rec(idx, REC_PUT, key, klen, value, vlen);
}

int alienfs_del(const char *key, size_t klen) {
    if (!valid_key_arg(key, klen)) return -EINVAL;
    if (state == FS_OFFLINE) return -ENODEV;
    if (state == FS_WRITE_FAILED) return -EIO;
    int64_t idx = afs_aln_find_entry((const uint8_t *)entries, sizeof entries,
                                     (const uint8_t *)key, klen, (int64_t)high_slot);
    if (idx < 0) return -ENOENT;
    return append_rec(idx, REC_DEL, key, klen, NULL, 0);
}

int alienfs_get(const char *key, size_t klen, char *out, size_t cap) {
    if (!valid_key_arg(key, klen) || (!out && cap)) return -EINVAL;
    if (state == FS_OFFLINE) return -ENODEV;
    int64_t idx = afs_aln_find_entry((const uint8_t *)entries, sizeof entries,
                                     (const uint8_t *)key, klen, (int64_t)high_slot);
    if (idx < 0) return -ENOENT;
    const struct entry *e = &entries[idx];
    if (cap < e->vlen) return -ENOSPC;
    if (e->vlen) memcpy(out, e->value, e->vlen);
    return e->vlen;
}

int alienfs_list(char *out, size_t cap) {
    static uint8_t dummy[1];
    if (!out && cap) return -EINVAL;
    if (state == FS_OFFLINE) return -ENODEV;
    size_t ccap = (cap > (size_t)INT64_MAX) ? (size_t)INT64_MAX : cap;
    int64_t r = afs_aln_list_from((const uint8_t *)entries, sizeof entries,
                                  out ? (uint8_t *)out : dummy, ccap, (int64_t)high_slot << 16, 0);
    return (r < 0) ? (int)r : (int)(r & 0xFFFFFFFFll);
}

int alienfs_list_from(uint64_t cursor, char *out, size_t cap, uint64_t *next) {
    static uint8_t dummy[1];
    if ((!out && cap) || !next || cursor >= ALIENFS_RECORDS) return -EINVAL;
    if (state == FS_OFFLINE) return -ENODEV;
    size_t ccap = (cap > (size_t)INT64_MAX) ? (size_t)INT64_MAX : cap;
    int64_t r = afs_aln_list_from((const uint8_t *)entries, sizeof entries,
                                  out ? (uint8_t *)out : dummy, ccap,
                                  (int64_t)cursor | ((int64_t)high_slot << 16), 1);
    if (r < 0) { *next = 0; return (int)r; }
    *next = (uint64_t)(r >> 32);
    return (int)(r & 0xFFFFFFFFll);
}

int alienfs_recovered(void) {
    return recovered;
}

int alienfs_write_failed(void) {
    return state == FS_WRITE_FAILED;
}
