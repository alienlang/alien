#include "alienfs.h"

#include <errno.h>

/* Reads batch into the polled device's DMA window; append commits remain single-sector writes. */
extern const uint8_t *os_block_read4k(uint32_t sector);
extern int os_block_sector(uint32_t sector, int write, void *buf);

/* v1 on disk, all integers little-endian. Each sector ends with CRC-32/ISO-HDLC
 * over bytes [0, 508). Padding before the CRC is zero.
 * Sector 128: "ALIENFS\0", u32 version, u32 start sector, u32 region length.
 * Sectors 129..255: "AFR1", u32 sequence (sector - 128), u8 op, u8 key length,
 * u16 value length, then the key and value bytes. A delete has no value.
 * A log is a contiguous prefix of durable records. Only its first unused slot
 * can contain a torn write; any later nonzero sector makes replay fail closed. */
enum {
    SUPER_SECTOR = 128, LOG_START = 129, LOG_END = 256,
    SECTOR_SIZE = 512, CRC_OFF = 508, SECTORS_PER_READ = 8,
    SUPER_VERSION = 8, SUPER_START = 12, SUPER_COUNT = 16, SUPER_HEADER = 20,
    REC_SEQ = 4, REC_OP = 8, REC_KLEN = 9, REC_VLEN = 10, REC_DATA = 12,
    REC_PUT = 1, REC_DEL = 2
};

_Static_assert(REC_DATA + ALIENFS_KEY_MAX + ALIENFS_VALUE_MAX <= CRC_OFF, "record fits sector");
_Static_assert(LOG_END - LOG_START == ALIENFS_RECORDS, "cursor limit matches log capacity");
_Static_assert(SUPER_SECTOR % SECTORS_PER_READ == 0 && LOG_END % SECTORS_PER_READ == 0,
               "replay windows must fit entirely within the AlienFS volume");

static const uint8_t super_magic[] = "ALIENFS";
static const uint8_t record_magic[] = {'A', 'F', 'R', '1'};

struct entry {
    uint8_t key[ALIENFS_KEY_MAX], value[ALIENFS_VALUE_MAX];
    uint16_t vlen;
    uint8_t klen; /* Zero denotes a free slot. */
};

static struct entry entries[LOG_END - LOG_START];
static enum { FS_OFFLINE, FS_BLANK, FS_READY, FS_WRITE_FAILED } state;
static uint32_t next_sector;
static int recovered;

static void copy_bytes(uint8_t *dst, const uint8_t *src, size_t len) {
    for (size_t i = 0; i < len; ++i) dst[i] = src[i];
}

static int same_bytes(const uint8_t *a, const uint8_t *b, size_t len) {
    for (size_t i = 0; i < len; ++i) if (a[i] != b[i]) return 0;
    return 1;
}

static int zero_bytes(const uint8_t *p, size_t len) {
    for (size_t i = 0; i < len; ++i) if (p[i]) return 0;
    return 1;
}

static uint32_t read32(const uint8_t *p) {
    return (uint32_t)p[0] | (uint32_t)p[1] << 8 | (uint32_t)p[2] << 16 | (uint32_t)p[3] << 24;
}

static void write32(uint8_t *p, uint32_t n) {
    for (unsigned i = 0; i < 4; ++i) p[i] = (uint8_t)(n >> (8 * i));
}

/* Reflected IEEE polynomial 0xedb88320, four bits per lookup. Preserve the v1 disk CRC. */
static uint32_t sector_crc(const uint8_t *buf) {
    static const uint32_t nibble[] = {
        0x00000000u, 0x1db71064u, 0x3b6e20c8u, 0x26d930acu,
        0x76dc4190u, 0x6b6b51f4u, 0x4db26158u, 0x5005713cu,
        0xedb88320u, 0xf00f9344u, 0xd6d6a3e8u, 0xcb61b38cu,
        0x9b64c2b0u, 0x86d3d2d4u, 0xa00ae278u, 0xbdbdf21cu,
    };
    uint32_t crc = UINT32_MAX;
    for (size_t i = 0; i < CRC_OFF; ++i) {
        crc ^= buf[i];
        crc = (crc >> 4) ^ nibble[crc & 15u];
        crc = (crc >> 4) ^ nibble[crc & 15u];
    }
    return ~crc;
}

static int valid_super_fields(const uint8_t *buf) {
    return same_bytes(buf, super_magic, sizeof(super_magic)) &&
           read32(buf + SUPER_VERSION) == 1 && read32(buf + SUPER_START) == SUPER_SECTOR &&
           read32(buf + SUPER_COUNT) == LOG_END - SUPER_SECTOR &&
           zero_bytes(buf + SUPER_HEADER, CRC_OFF - SUPER_HEADER);
}

/* Fill the nonzero fields of the v1 format in a zeroed sector. */
static void fill_super(uint8_t *buf) {
    copy_bytes(buf, super_magic, sizeof(super_magic));
    write32(buf + SUPER_VERSION, 1);
    write32(buf + SUPER_START, SUPER_SECTOR);
    write32(buf + SUPER_COUNT, LOG_END - SUPER_SECTOR);
}

/* Interrupted first format can mix old zero bytes and the intended sector.
 * A bad checksum alone must not authorize overwriting unfamiliar media. */
static int possible_first_format(const uint8_t *buf) {
    uint8_t expected[SECTOR_SIZE] = {0};
    fill_super(expected);
    write32(expected + CRC_OFF, sector_crc(expected));
    for (size_t i = 0; i < SECTOR_SIZE; ++i)
        if (buf[i] != 0 && buf[i] != expected[i]) return 0;
    return 1;
}

static size_t value_len(const uint8_t *buf) {
    return (size_t)buf[REC_VLEN] | (size_t)buf[REC_VLEN + 1] << 8;
}

/* Keep keys portable and make LF-delimited listings unambiguous. */
static int valid_key(const char *key, size_t klen) {
    if (!key || klen == 0 || klen > ALIENFS_KEY_MAX) return 0;
    for (size_t i = 0; i < klen; ++i) {
        unsigned char ch = (unsigned char)key[i];
        if (!((ch >= 'A' && ch <= 'Z') || (ch >= 'a' && ch <= 'z') ||
              (ch >= '0' && ch <= '9') || ch == '.' || ch == '_' || ch == '-')) return 0;
    }
    return 1;
}

static int valid_record(const uint8_t *buf, uint32_t sector) {
    size_t klen = buf[REC_KLEN], vlen = value_len(buf);
    size_t used = REC_DATA + klen + vlen;
    return same_bytes(buf, record_magic, sizeof(record_magic)) && read32(buf + REC_SEQ) == sector - SUPER_SECTOR &&
           valid_key((const char *)buf + REC_DATA, klen) && vlen <= ALIENFS_VALUE_MAX &&
           (buf[REC_OP] == REC_PUT || (buf[REC_OP] == REC_DEL && vlen == 0)) &&
           zero_bytes(buf + used, CRC_OFF - used);
}

/* Look up the live key before considering a free slot, so updates never duplicate it. */
static struct entry *find_entry(const uint8_t *key, size_t klen, int insert) {
    struct entry *free_slot = NULL;
    for (size_t i = 0; i < sizeof(entries) / sizeof(entries[0]); ++i) {
        struct entry *e = &entries[i];
        if (e->klen == klen && same_bytes(e->key, key, klen)) return e;
        if (!e->klen && !free_slot) free_slot = e;
    }
    return insert ? free_slot : NULL;
}

/* Only publish a checked replay record or a newly durable append. */
static void apply_record(struct entry *e, const uint8_t *buf) {
    if (buf[REC_OP] == REC_DEL) {
        *e = (struct entry){0};
    } else {
        e->klen = buf[REC_KLEN];
        e->vlen = (uint16_t)value_len(buf);
        copy_bytes(e->key, buf + REC_DATA, e->klen);
        copy_bytes(e->value, buf + REC_DATA + e->klen, e->vlen);
    }
}

/* Clear the unpublished view as well as the metadata on a failed replay. */
static void reset_volume(void) {
    for (size_t i = 0; i < ALIENFS_RECORDS; ++i) entries[i] = (struct entry){0};
    state = FS_OFFLINE;
    recovered = ALIENFS_NOT_RECOVERED;
    next_sector = 0;
}

static int replay_volume(void) {
    const uint8_t *page = os_block_read4k(SUPER_SECTOR);
    if (!page) return -EIO;
    const uint8_t *buf = page;
    int blank = zero_bytes(buf, SECTOR_SIZE);
    int torn = !blank && read32(buf + CRC_OFF) != sector_crc(buf);
    if (!blank && (torn ? !possible_first_format(buf) : !valid_super_fields(buf))) return -EIO;
    /* Even a recognizable torn format is recoverable only if the log is empty. */
    blank |= torn;
    uint32_t tail = LOG_END;
    for (uint32_t sector = LOG_START; sector < LOG_END; ++sector) {
        unsigned slot = sector % SECTORS_PER_READ;
        if (!slot) {
            page = os_block_read4k(sector);
            if (!page) return -EIO;
        }
        buf = page + slot * SECTOR_SIZE;
        int empty = zero_bytes(buf, SECTOR_SIZE);
        if (blank || tail != LOG_END) {
            /* Do not format foreign data or append across a hole in the log. */
            if (!empty) return -EIO;
        } else if (empty || read32(buf + CRC_OFF) != sector_crc(buf)) {
            tail = sector;
            torn = !empty;
        } else {
            /* A CRC-valid record with invalid fields is not a torn sector. */
            if (!valid_record(buf, sector)) return -EIO;
            struct entry *e = find_entry(buf + REC_DATA, buf[REC_KLEN], buf[REC_OP] == REC_PUT);
            if (!e) return -EIO;
            apply_record(e, buf);
        }
    }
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
static int write_checked(uint32_t sector, uint8_t *buf) {
    write32(buf + CRC_OFF, sector_crc(buf));
    if (!os_block_sector(sector, 1, buf)) return 0;
    state = FS_WRITE_FAILED;
    return -EIO;
}

static int format_blank(void) {
    uint8_t buf[SECTOR_SIZE] = {0};
    fill_super(buf);
    int err = write_checked(SUPER_SECTOR, buf);
    if (!err) state = FS_READY;
    return err;
}

static int append(struct entry *e, uint8_t op, const char *key, size_t klen,
                  const char *value, size_t vlen) {
    if (next_sector == LOG_END) return -ENOSPC;
    if (state == FS_BLANK && format_blank()) return -EIO;

    uint8_t buf[SECTOR_SIZE] = {0};
    copy_bytes(buf, record_magic, sizeof(record_magic));
    write32(buf + REC_SEQ, next_sector - SUPER_SECTOR);
    buf[REC_OP] = op;
    buf[REC_KLEN] = (uint8_t)klen;
    buf[REC_VLEN] = (uint8_t)vlen;
    buf[REC_VLEN + 1] = (uint8_t)(vlen >> 8);
    copy_bytes(buf + REC_DATA, (const uint8_t *)key, klen);
    copy_bytes(buf + REC_DATA + klen, (const uint8_t *)value, vlen);
    int err = write_checked(next_sector, buf);
    if (err) return err;
    ++next_sector;
    apply_record(e, buf);
    return 0;
}

int alienfs_put(const char *key, size_t klen, const char *value, size_t vlen) {
    if (!valid_key(key, klen) || (!value && vlen) || vlen > ALIENFS_VALUE_MAX) return -EINVAL;
    if (state == FS_OFFLINE) return -ENODEV;
    if (state == FS_WRITE_FAILED) return -EIO;
    struct entry *e = find_entry((const uint8_t *)key, klen, 1);
    if (!e) return -ENOSPC;
    return append(e, REC_PUT, key, klen, value, vlen);
}

int alienfs_del(const char *key, size_t klen) {
    if (!valid_key(key, klen)) return -EINVAL;
    if (state == FS_OFFLINE) return -ENODEV;
    if (state == FS_WRITE_FAILED) return -EIO;
    struct entry *e = find_entry((const uint8_t *)key, klen, 0);
    if (!e) return -ENOENT;
    return append(e, REC_DEL, key, klen, NULL, 0);
}

int alienfs_get(const char *key, size_t klen, char *out, size_t cap) {
    if (!valid_key(key, klen) || (!out && cap)) return -EINVAL;
    if (state == FS_OFFLINE) return -ENODEV;
    const struct entry *e = find_entry((const uint8_t *)key, klen, 0);
    if (!e) return -ENOENT;
    if (cap < e->vlen) return -ENOSPC;
    copy_bytes((uint8_t *)out, e->value, e->vlen);
    return e->vlen;
}

int alienfs_list(char *out, size_t cap) {
    if (!out && cap) return -EINVAL;
    if (state == FS_OFFLINE) return -ENODEV;
    size_t len = 0;
    for (size_t i = 0; i < sizeof(entries) / sizeof(entries[0]); ++i)
        if (entries[i].klen) len += (size_t)entries[i].klen + 1;
    if (cap < len) return -ENOSPC;
    size_t pos = 0;
    for (size_t i = 0; i < sizeof(entries) / sizeof(entries[0]); ++i) {
        const struct entry *e = &entries[i];
        if (!e->klen) continue;
        copy_bytes((uint8_t *)out + pos, e->key, e->klen);
        pos += e->klen;
        out[pos++] = '\n';
    }
    return (int)len;
}

int alienfs_list_from(uint64_t cursor, char *out, size_t cap, uint64_t *next) {
    if ((!out && cap) || !next || cursor >= ALIENFS_RECORDS) return -EINVAL;
    if (state == FS_OFFLINE) return -ENODEV;
    size_t pos = 0;
    *next = 0;
    for (size_t i = (size_t)cursor; i < ALIENFS_RECORDS; ++i) {
        const struct entry *e = &entries[i];
        if (!e->klen) continue;
        if ((size_t)e->klen + 1 > cap - pos) {
            if (!pos) return -ENOSPC;
            *next = i;
            break;
        }
        copy_bytes((uint8_t *)out + pos, e->key, e->klen);
        pos += e->klen;
        out[pos++] = '\n';
    }
    return (int)pos;
}

int alienfs_recovered(void) {
    return recovered;
}
int alienfs_write_failed(void) {
    return state == FS_WRITE_FAILED;
}
