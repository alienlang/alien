/* examples/alien_os/desktop_hw/desktop_hw_vmm.c -- Bare-metal 1280x800 /dev/kvm VMM with TPM 2.0 CRB & Pointer Input */
#define _GNU_SOURCE
#include <elf.h>
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <limits.h>
#include <linux/kvm.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#include "desktop_hw_abi.h"

#define EXIT_NO_KVM 77
#define MAX_EVENTS 256
#define MAX_LOAD_SEGS 32

#define DHW_TPM_NV_MAGIC "AOSTPMN1"
#define DHW_TPM_ANCHOR_MAGIC "AOSTPMA1"
#define DHW_TPM_MAX_NV 8
#define DHW_TPM_MAX_NV_DATA 128

typedef struct {
    uint32_t type;
    uint32_t code;
    uint32_t val;
    uint32_t time_ms;
} InpEvent;

typedef struct {
    const char *kernel_path;
    const char *kvm_dev;
    const char *floor_file;
    const char *tpm_nv_file;
    const char *tpm_anchor_file;
    const char *scanout_ppm;
    const char *lock_ppm;
    const char *unlock_ppm;
    uint32_t scenario;
    uint32_t quiet_ms;
    uint32_t sealed_wctr;
    int timeout_sec;
    int require_floor;
    int require_tpm_nv;
    int tpm_nv_init;
    InpEvent events[MAX_EVENTS];
    int ev_count;
} VmmOpts;

typedef struct {
    uint64_t fb_gpa;
    uint32_t flushes;
    uint32_t last_tag;
    int have_scanout;
    int have_lock;
    int have_unlock;
    uint8_t *scanout_rgb;
    uint8_t *lock_rgb;
    uint8_t *unlock_rgb;
} GpuState;

typedef struct {
    uint32_t cur_wctr;
    uint32_t last_status;
    uint32_t lock_ack_gen;
    uint32_t rollback_cnt;
    const char *floor_path;
} KsState;

typedef struct {
    uint32_t used;
    uint32_t handle;
    uint16_t name_alg;
    uint16_t data_size;
    uint32_t attrs;
    uint64_t counter_val;
    uint8_t data[DHW_TPM_MAX_NV_DATA];
} TpmNvSlot;

typedef struct {
    char magic[8];
    uint32_t version;
    uint32_t reserved;
    uint64_t nv_gen;
    uint64_t nv_counter_base;
    TpmNvSlot slots[DHW_TPM_MAX_NV];
    uint32_t crc32c;
    uint32_t crc_pad;
} TpmNvImage;

typedef struct {
    char magic[8];
    uint32_t version;
    uint32_t reserved;
    uint64_t anchor_nv_gen;
    uint64_t anchor_wctr;
    uint32_t crc32c;
    uint32_t crc_pad;
} TpmAnchorImage;

typedef struct {
    const char *nv_path;
    const char *anchor_path;
    TpmNvImage nv;
    int started;
    uint32_t loc_assigned;
    uint32_t cmd_ready;
    uint32_t tpm_sts;
    uint32_t tpm_idle;
    uint32_t ctrl_start;
    uint8_t data_buf[DHW_TPM_CRB_DATA_BUF_SIZE];
} TpmCrbState;

/* ---- CRC32C (Castagnoli, poly 0x82f63b78) matching Alien bytes-crc32c ---- */
static uint32_t crc32c_bytes(const uint8_t *buf, size_t len) {
    uint32_t crc = 0xFFFFFFFFu;
    for (size_t i = 0; i < len; ++i) {
        crc ^= (uint32_t)buf[i];
        for (int b = 0; b < 8; ++b) {
            crc = (crc & 1u) ? ((crc >> 1) ^ 0x82F63B78u) : (crc >> 1);
        }
    }
    return ~crc;
}

static uint32_t get_u32_le(const uint8_t *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}

static void put_u32_le(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v & 0xFFu);
    p[1] = (uint8_t)((v >> 8) & 0xFFu);
    p[2] = (uint8_t)((v >> 16) & 0xFFu);
    p[3] = (uint8_t)((v >> 24) & 0xFFu);
}

static uint16_t be16(const uint8_t *p) {
    return (uint16_t)(((uint16_t)p[0] << 8) | p[1]);
}

static uint32_t be32(const uint8_t *p) {
    return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) | ((uint32_t)p[2] << 8) | p[3];
}

static void wr_be16(uint8_t *p, uint16_t v) {
    p[0] = (uint8_t)(v >> 8);
    p[1] = (uint8_t)(v & 0xFFu);
}

static void wr_be32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v >> 24);
    p[1] = (uint8_t)((v >> 16) & 0xFFu);
    p[2] = (uint8_t)((v >> 8) & 0xFFu);
    p[3] = (uint8_t)(v & 0xFFu);
}

static void wr_be64(uint8_t *p, uint64_t v) {
    wr_be32(p, (uint32_t)(v >> 32));
    wr_be32(p + 4, (uint32_t)(v & 0xFFFFFFFFu));
}

/* ---- Minimal SHA-256 for TPM 2.0 NV Name computation ---- */
static const uint32_t vmm_sha256_k[64] = {
    0x428a2f98u, 0x71374491u, 0xb5c0fbcfu, 0xe9b5dba5u, 0x3956c25bu, 0x59f111f1u, 0x923f82a4u, 0xab1c5ed5u,
    0xd807aa98u, 0x12835b01u, 0x243185beu, 0x550c7dc3u, 0x72be5d74u, 0x80deb1feu, 0x9bdc06a7u, 0xc19bf174u,
    0xe49b69c1u, 0xefbe4786u, 0x0fc19dc6u, 0x240ca1ccu, 0x2de92c6fu, 0x4a7484aau, 0x5cb0a9dcu, 0x76f988dau,
    0x983e5152u, 0xa831c66du, 0xb00327c8u, 0xbf597fc7u, 0xc6e00bf3u, 0xd5a79147u, 0x06ca6351u, 0x14292967u,
    0x27b70a85u, 0x2e1b2138u, 0x4d2c6dfcu, 0x53380d13u, 0x650a7354u, 0x766a0abbu, 0x81c2c92eu, 0x92722c85u,
    0xa2bfe8a1u, 0xa81a664bu, 0xc24b8b70u, 0xc76c51a3u, 0xd192e819u, 0xd6990624u, 0xf40e3585u, 0x106aa070u,
    0x19a4c116u, 0x1e376c08u, 0x2748774cu, 0x34b0bcb5u, 0x391c0cb3u, 0x4ed8aa4au, 0x5b9cca4fu, 0x682e6ff3u,
    0x748f82eeu, 0x78a5636fu, 0x84c87814u, 0x8cc70208u, 0x90befffau, 0xa4506cebu, 0xbef9a3f7u, 0xc67178f2u
};

static inline uint32_t vmm_rotr32(uint32_t x, unsigned n) {
    return (x >> n) | (x << (32u - n));
}

static void vmm_sha256_block(uint32_t st[8], const uint8_t b[64]) {
    uint32_t w[64];
    for (int i = 0; i < 16; ++i) w[i] = be32(b + i * 4);
    for (int i = 16; i < 64; ++i) {
        uint32_t s0 = vmm_rotr32(w[i - 15], 7) ^ vmm_rotr32(w[i - 15], 18) ^ (w[i - 15] >> 3);
        uint32_t s1 = vmm_rotr32(w[i - 2], 17) ^ vmm_rotr32(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = w[i - 16] + s0 + w[i - 7] + s1;
    }
    uint32_t a = st[0], b0 = st[1], c0 = st[2], d = st[3];
    uint32_t e = st[4], f = st[5], g = st[6], h = st[7];
    for (int i = 0; i < 64; ++i) {
        uint32_t s1 = vmm_rotr32(e, 6) ^ vmm_rotr32(e, 11) ^ vmm_rotr32(e, 25);
        uint32_t ch = (e & f) ^ ((~e) & g);
        uint32_t t1 = h + s1 + ch + vmm_sha256_k[i] + w[i];
        uint32_t s0 = vmm_rotr32(a, 2) ^ vmm_rotr32(a, 13) ^ vmm_rotr32(a, 22);
        uint32_t maj = (a & b0) ^ (a & c0) ^ (b0 & c0);
        uint32_t t2 = s0 + maj;
        h = g; g = f; f = e; e = d + t1;
        d = c0; c0 = b0; b0 = a; a = t1 + t2;
    }
    st[0] += a; st[1] += b0; st[2] += c0; st[3] += d;
    st[4] += e; st[5] += f; st[6] += g; st[7] += h;
}

static void vmm_sha256(const uint8_t *msg, size_t len, uint8_t out[32]) {
    uint32_t st[8] = {
        0x6a09e667u, 0xbb67ae85u, 0x3c6ef372u, 0xa54ff53au,
        0x510e527fu, 0x9b05688cu, 0x1f83d9abu, 0x5be0cd19u
    };
    uint8_t blk[64];
    size_t pos = 0;
    while (pos + 64u <= len) {
        vmm_sha256_block(st, msg + pos);
        pos += 64u;
    }
    size_t rem = len - pos;
    memset(blk, 0, sizeof blk);
    if (rem > 0) memcpy(blk, msg + pos, rem);
    blk[rem] = 0x80u;
    if (rem >= 56u) {
        vmm_sha256_block(st, blk);
        memset(blk, 0, sizeof blk);
    }
    wr_be64(blk + 56, (uint64_t)len * 8ull);
    vmm_sha256_block(st, blk);
    for (int i = 0; i < 8; ++i) wr_be32(out + i * 4, st[i]);
}

static uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}

static int read_all_fd(int fd, uint8_t *buf, size_t n) {
    size_t got = 0;
    while (got < n) {
        ssize_t r = read(fd, buf + got, n - got);
        if (r < 0) {
            if (errno == EINTR) continue;
            return -1;
        }
        if (r == 0) return -1;
        got += (size_t)r;
    }
    return 0;
}

static int write_all_fd(int fd, const uint8_t *buf, size_t n) {
    size_t put = 0;
    while (put < n) {
        ssize_t w = write(fd, buf + put, n - put);
        if (w < 0) {
            if (errno == EINTR) continue;
            return -1;
        }
        put += (size_t)w;
    }
    return 0;
}

static int fsync_parent_dir(const char *path) {
    char dir[PATH_MAX];
    const char *slash = strrchr(path, '/');
    if (!slash) {
        dir[0] = '.';
        dir[1] = '\0';
    } else if (slash == path) {
        dir[0] = '/';
        dir[1] = '\0';
    } else {
        size_t dlen = (size_t)(slash - path);
        if (dlen >= sizeof dir) return -1;
        memcpy(dir, path, dlen);
        dir[dlen] = '\0';
    }
    int dfd = open(dir, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    if (dfd < 0) return -1;
    int frc = fsync(dfd);
    int crc = close(dfd);
    return (frc == 0 && crc == 0) ? 0 : -1;
}

static int atomic_write_file(const char *path, const uint8_t *buf, size_t n) {
    static unsigned tmp_seq = 0;
    if (!path || !path[0]) return 0;
    char tmp[PATH_MAX];
    int pn = snprintf(tmp, sizeof tmp, "%s.tmp.%ld.%u", path, (long)getpid(), tmp_seq++);
    if (pn <= 0 || (size_t)pn >= sizeof tmp) return -1;
    int fd = open(tmp, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (fd < 0) return -1;
    int wrc = write_all_fd(fd, buf, n);
    int frc = (wrc == 0) ? fsync(fd) : -1;
    int crc = close(fd);
    if (wrc != 0 || frc != 0 || crc != 0) {
        (void)unlink(tmp);
        return -1;
    }
    if (rename(tmp, path) != 0) {
        (void)unlink(tmp);
        return -1;
    }
    return fsync_parent_dir(path);
}

/* ---- Legacy FloorPort Persistence ---- */
static int load_floor_file(const char *path, uint32_t *wctr_out) {
    int fd = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) return -1;
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size != 12) {
        close(fd);
        return -1;
    }
    uint8_t buf[12];
    if (read_all_fd(fd, buf, 12) != 0) {
        close(fd);
        return -1;
    }
    close(fd);
    if (memcmp(buf, "AOSF", 4) != 0) return -1;
    if (crc32c_bytes(buf, 8) != get_u32_le(buf + 8)) return -1;
    *wctr_out = get_u32_le(buf + 4);
    return 0;
}

static int save_floor_file(const char *path, uint32_t wctr) {
    if (!path || !path[0]) return 0;
    uint8_t buf[12];
    memcpy(buf, "AOSF", 4);
    put_u32_le(buf + 4, wctr);
    put_u32_le(buf + 8, crc32c_bytes(buf, 8));
    return atomic_write_file(path, buf, sizeof buf);
}

/* ---- TPM 2.0 CRB NV Image Persistence (CRC32C + Monotonic nv_gen Tag) ---- */
static uint32_t tpm_nv_compute_crc(const TpmNvImage *img) {
    return crc32c_bytes((const uint8_t *)img, offsetof(TpmNvImage, crc32c));
}

static int load_tpm_nv_file(const char *path, TpmNvImage *out) {
    int fd = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) return -1;
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size != (off_t)sizeof(TpmNvImage)) {
        close(fd);
        return -1;
    }
    TpmNvImage tmp;
    if (read_all_fd(fd, (uint8_t *)&tmp, sizeof tmp) != 0) {
        close(fd);
        return -1;
    }
    close(fd);
    if (memcmp(tmp.magic, DHW_TPM_NV_MAGIC, 8) != 0 || tmp.version != 1u) return -1;
    if (tpm_nv_compute_crc(&tmp) != tmp.crc32c) return -1;
    for (int i = 0; i < DHW_TPM_MAX_NV; ++i) {
        if (tmp.slots[i].used && tmp.slots[i].data_size > DHW_TPM_MAX_NV_DATA) return -1;
    }
    *out = tmp;
    return 0;
}

static int save_tpm_nv_file(const char *path, TpmNvImage *img) {
    if (!path || !path[0]) return 0;
    img->crc32c = tpm_nv_compute_crc(img);
    return atomic_write_file(path, (const uint8_t *)img, sizeof *img);
}

static void init_empty_tpm_nv(TpmNvImage *img) {
    memset(img, 0, sizeof *img);
    memcpy(img->magic, DHW_TPM_NV_MAGIC, 8);
    img->version = 1u;
    img->nv_gen = 0u;
    img->nv_counter_base = 0u;
    img->crc32c = tpm_nv_compute_crc(img);
}

static uint64_t tpm_nv_get_wctr(const TpmNvImage *img) {
    for (int i = 0; i < DHW_TPM_MAX_NV; ++i) {
        if (img->slots[i].used && img->slots[i].handle == DHW_TPM_NV_WCTR_HANDLE &&
            (img->slots[i].attrs & DHW_TPMA_NV_WRITTEN) != 0u) {
            return img->slots[i].counter_val;
        }
    }
    return 0ull;
}

static uint32_t tpm_anchor_compute_crc(const TpmAnchorImage *anc) {
    return crc32c_bytes((const uint8_t *)anc, offsetof(TpmAnchorImage, crc32c));
}

static int load_tpm_anchor_file(const char *path, TpmAnchorImage *out) {
    int fd = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) return -1;
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size != (off_t)sizeof(TpmAnchorImage)) {
        close(fd);
        return -1;
    }
    TpmAnchorImage tmp;
    if (read_all_fd(fd, (uint8_t *)&tmp, sizeof tmp) != 0) {
        close(fd);
        return -1;
    }
    close(fd);
    if (memcmp(tmp.magic, DHW_TPM_ANCHOR_MAGIC, 8) != 0 || tmp.version != 1u) return -1;
    if (tpm_anchor_compute_crc(&tmp) != tmp.crc32c) return -1;
    *out = tmp;
    return 0;
}

static int save_tpm_anchor_file(const char *path, uint64_t nv_gen, uint64_t wctr) {
    if (!path || !path[0]) return 0;
    TpmAnchorImage anc;
    memset(&anc, 0, sizeof anc);
    memcpy(anc.magic, DHW_TPM_ANCHOR_MAGIC, 8);
    anc.version = 1u;
    anc.anchor_nv_gen = nv_gen;
    anc.anchor_wctr = wctr;
    anc.crc32c = tpm_anchor_compute_crc(&anc);
    return atomic_write_file(path, (const uint8_t *)&anc, sizeof anc);
}

/* ---- TPM 2.0 CRB Command Processor (unified_x64/vmm_tpm.h Protocol) ---- */
static TpmNvSlot *tpm_find_nv(TpmNvImage *img, uint32_t handle) {
    for (int i = 0; i < DHW_TPM_MAX_NV; ++i) {
        if (img->slots[i].used && img->slots[i].handle == handle) return &img->slots[i];
    }
    return NULL;
}

static uint32_t tpm_build_err(uint8_t *rsp, uint32_t rc) {
    wr_be16(rsp, DHW_TPM_ST_NO_SESSIONS);
    wr_be32(rsp + 2, 10u);
    wr_be32(rsp + 6, rc);
    return 10u;
}

static uint32_t tpm_build_ok(uint8_t *rsp, int has_sess, uint8_t sess_attrs,
                             const uint8_t *params, size_t plen) {
    size_t pos = 10u;
    if (has_sess) {
        wr_be32(rsp + pos, (uint32_t)plen);
        pos += 4u;
    }
    if (plen > 0) {
        memcpy(rsp + pos, params, plen);
        pos += plen;
    }
    if (has_sess) {
        /* PWAP response session area: nonceTpm(0) || sessAttrs || hmac(0). */
        wr_be16(rsp + pos, 0u); pos += 2u;
        rsp[pos++] = sess_attrs;
        wr_be16(rsp + pos, 0u); pos += 2u;
    }
    wr_be16(rsp, has_sess ? DHW_TPM_ST_SESSIONS : DHW_TPM_ST_NO_SESSIONS);
    wr_be32(rsp + 2, (uint32_t)pos);
    wr_be32(rsp + 6, DHW_TPM_RC_SUCCESS);
    return (uint32_t)pos;
}

static size_t tpm_encode_nv_public(const TpmNvSlot *s, uint8_t *out) {
    size_t p = 0;
    wr_be32(out + p, s->handle); p += 4;
    wr_be16(out + p, s->name_alg); p += 2;
    wr_be32(out + p, s->attrs); p += 4;
    wr_be16(out + p, 0u); p += 2; /* authPolicy len = 0 */
    wr_be16(out + p, s->data_size); p += 2;
    return p;
}

static uint32_t tpm_exec_cmd(TpmCrbState *t, const uint8_t *cmd, uint32_t cmd_len, uint8_t *rsp) {
    if (cmd_len < 10u || cmd_len > DHW_TPM_CRB_DATA_BUF_SIZE) {
        return tpm_build_err(rsp, DHW_TPM_RC_COMMAND_SIZE);
    }
    uint16_t tag = be16(cmd);
    uint32_t wire_sz = be32(cmd + 2);
    uint32_t cc = be32(cmd + 6);
    if (wire_sz != cmd_len) return tpm_build_err(rsp, DHW_TPM_RC_COMMAND_SIZE);
    if (tag != DHW_TPM_ST_NO_SESSIONS && tag != DHW_TPM_ST_SESSIONS) {
        return tpm_build_err(rsp, DHW_TPM_RC_VALUE);
    }

    int nhandles = 0;
    switch (cc) {
    case DHW_TPM_CC_STARTUP:         nhandles = 0; break;
    case DHW_TPM_CC_NV_DEFINE_SPACE: nhandles = 1; break;
    case DHW_TPM_CC_NV_READPUBLIC:   nhandles = 1; break;
    case DHW_TPM_CC_NV_INCREMENT:    nhandles = 2; break;
    case DHW_TPM_CC_NV_READ:         nhandles = 2; break;
    case DHW_TPM_CC_NV_WRITE:        nhandles = 2; break;
    default: return tpm_build_err(rsp, DHW_TPM_RC_COMMAND_CODE);
    }

    size_t pos = 10u;
    if (pos + (size_t)nhandles * 4u > cmd_len) return tpm_build_err(rsp, DHW_TPM_RC_COMMAND_SIZE);
    uint32_t h[2] = {0u, 0u};
    for (int i = 0; i < nhandles; ++i) {
        h[i] = be32(cmd + pos);
        pos += 4u;
    }

    int has_sess = (tag == DHW_TPM_ST_SESSIONS);
    uint8_t sess_attrs = 0u;
    if (has_sess) {
        if (pos + 4u > cmd_len) return tpm_build_err(rsp, DHW_TPM_RC_COMMAND_SIZE);
        uint32_t auth_sz = be32(cmd + pos);
        pos += 4u;
        if (auth_sz < 9u || pos + auth_sz > cmd_len) return tpm_build_err(rsp, DHW_TPM_RC_COMMAND_SIZE);
        size_t ap = pos;
        uint32_t auth_h = be32(cmd + ap); ap += 4u;
        uint16_t nlen = be16(cmd + ap); ap += 2u;
        if (nlen > 32u || ap + nlen + 3u > pos + auth_sz) return tpm_build_err(rsp, DHW_TPM_RC_SIZE);
        ap += nlen;
        sess_attrs = cmd[ap++];
        uint16_t hlen = be16(cmd + ap); ap += 2u;
        if (auth_h != DHW_TPM_RS_PW || hlen != 0u || ap > pos + auth_sz) {
            return tpm_build_err(rsp, DHW_TPM_RC_AUTH_FAIL);
        }
        pos += auth_sz;
    }

    const uint8_t *params = cmd + pos;
    size_t plen = cmd_len - pos;

    if (cc != DHW_TPM_CC_STARTUP && !t->started) {
        return tpm_build_err(rsp, DHW_TPM_RC_INITIALIZE);
    }

    TpmNvImage work = t->nv;
    int mutated = 0;
    uint32_t rlen = 0u;

    switch (cc) {
    case DHW_TPM_CC_STARTUP: {
        if (plen < 2u) return tpm_build_err(rsp, DHW_TPM_RC_COMMAND_SIZE);
        uint16_t su = be16(params);
        if (su != DHW_TPM_SU_CLEAR && su != DHW_TPM_SU_STATE) return tpm_build_err(rsp, DHW_TPM_RC_VALUE);
        t->started = 1;
        return tpm_build_ok(rsp, has_sess, sess_attrs, NULL, 0u);
    }

    case DHW_TPM_CC_NV_READPUBLIC: {
        TpmNvSlot *n = tpm_find_nv(&work, h[0]);
        if (!n) return tpm_build_err(rsp, DHW_TPM_RC_HANDLE_1);
        uint8_t pub[32], name[34], out[80];
        size_t pub_len = tpm_encode_nv_public(n, pub);
        wr_be16(name, DHW_TPM_ALG_SHA256);
        vmm_sha256(pub, pub_len, name + 2);
        size_t op = 0;
        wr_be16(out + op, (uint16_t)pub_len); op += 2;
        memcpy(out + op, pub, pub_len); op += pub_len;
        wr_be16(out + op, 34u); op += 2;
        memcpy(out + op, name, 34); op += 34;
        return tpm_build_ok(rsp, has_sess, sess_attrs, out, op);
    }

    case DHW_TPM_CC_NV_DEFINE_SPACE: {
        if (h[0] != DHW_TPM_RH_OWNER) return tpm_build_err(rsp, DHW_TPM_RC_HANDLE);
        if (!has_sess) return tpm_build_err(rsp, DHW_TPM_RC_NV_AUTHORIZATION);
        size_t p = 0;
        if (p + 2u > plen) return tpm_build_err(rsp, DHW_TPM_RC_SIZE);
        uint16_t auth_len = be16(params + p); p += 2u;
        if (p + auth_len + 2u > plen) return tpm_build_err(rsp, DHW_TPM_RC_SIZE);
        p += auth_len;
        uint16_t pub_len = be16(params + p); p += 2u;
        if (pub_len < 14u || p + pub_len > plen) return tpm_build_err(rsp, DHW_TPM_RC_SIZE);
        const uint8_t *pp = params + p;
        uint32_t nv_h = be32(pp);
        uint16_t nalg = be16(pp + 4);
        uint32_t attrs = be32(pp + 6);
        uint16_t pol_len = be16(pp + 10);
        if (pol_len > 32u || 12u + pol_len + 2u > pub_len) return tpm_build_err(rsp, DHW_TPM_RC_SIZE);
        uint16_t dsz = be16(pp + 12u + pol_len);
        if (dsz > DHW_TPM_MAX_NV_DATA) return tpm_build_err(rsp, DHW_TPM_RC_SIZE);
        if ((attrs & DHW_TPMA_NV_NT_MASK) == DHW_TPMA_NV_NT_COUNTER && dsz != 8u) {
            return tpm_build_err(rsp, DHW_TPM_RC_SIZE);
        }
        if (tpm_find_nv(&work, nv_h)) return tpm_build_err(rsp, DHW_TPM_RC_NV_DEFINED);
        int slot = -1;
        for (int i = 0; i < DHW_TPM_MAX_NV; ++i) {
            if (!work.slots[i].used) { slot = i; break; }
        }
        if (slot < 0) return tpm_build_err(rsp, DHW_TPM_RC_MEMORY);
        TpmNvSlot *n = &work.slots[slot];
        memset(n, 0, sizeof *n);
        n->used = 1u;
        n->handle = nv_h;
        n->name_alg = nalg;
        n->attrs = attrs & ~(DHW_TPMA_NV_WRITTEN | DHW_TPMA_NV_WRITELOCKED);
        n->data_size = dsz;
        mutated = 1;
        rlen = tpm_build_ok(rsp, has_sess, sess_attrs, NULL, 0u);
        break;
    }

    case DHW_TPM_CC_NV_INCREMENT: {
        TpmNvSlot *n = tpm_find_nv(&work, h[1]);
        if (!n) return tpm_build_err(rsp, DHW_TPM_RC_HANDLE);
        if ((n->attrs & DHW_TPMA_NV_NT_MASK) != DHW_TPMA_NV_NT_COUNTER) {
            return tpm_build_err(rsp, DHW_TPM_RC_VALUE);
        }
        if (n->attrs & DHW_TPMA_NV_WRITELOCKED) return tpm_build_err(rsp, DHW_TPM_RC_NV_LOCKED);
        if (!has_sess || !(n->attrs & DHW_TPMA_NV_OWNERWRITE) || h[0] != DHW_TPM_RH_OWNER) {
            return tpm_build_err(rsp, DHW_TPM_RC_NV_AUTHORIZATION);
        }
        if (!(n->attrs & DHW_TPMA_NV_WRITTEN)) {
            if (work.nv_counter_base == UINT64_MAX) return tpm_build_err(rsp, DHW_TPM_RC_FAILURE);
            work.nv_counter_base++;
            n->counter_val = work.nv_counter_base;
            n->attrs |= DHW_TPMA_NV_WRITTEN;
        } else {
            if (n->counter_val == UINT64_MAX) return tpm_build_err(rsp, DHW_TPM_RC_FAILURE);
            n->counter_val++;
        }
        wr_be64(n->data, n->counter_val);
        mutated = 1;
        rlen = tpm_build_ok(rsp, has_sess, sess_attrs, NULL, 0u);
        break;
    }

    case DHW_TPM_CC_NV_READ: {
        TpmNvSlot *n = tpm_find_nv(&work, h[1]);
        if (!n) return tpm_build_err(rsp, DHW_TPM_RC_HANDLE);
        if (!has_sess || !(n->attrs & DHW_TPMA_NV_OWNERREAD) || h[0] != DHW_TPM_RH_OWNER) {
            return tpm_build_err(rsp, DHW_TPM_RC_NV_AUTHORIZATION);
        }
        if (!(n->attrs & DHW_TPMA_NV_WRITTEN)) return tpm_build_err(rsp, DHW_TPM_RC_NV_UNINITIALIZED);
        if (plen < 4u) return tpm_build_err(rsp, DHW_TPM_RC_COMMAND_SIZE);
        uint16_t sz_r = be16(params);
        uint16_t off = be16(params + 2);
        if ((uint32_t)off + (uint32_t)sz_r > n->data_size) return tpm_build_err(rsp, DHW_TPM_RC_NV_RANGE);
        uint8_t out[DHW_TPM_MAX_NV_DATA + 2];
        wr_be16(out, sz_r);
        if ((n->attrs & DHW_TPMA_NV_NT_MASK) == DHW_TPMA_NV_NT_COUNTER && sz_r == 8u && off == 0u) {
            wr_be64(out + 2, n->counter_val);
        } else {
            memcpy(out + 2, n->data + off, sz_r);
        }
        return tpm_build_ok(rsp, has_sess, sess_attrs, out, (size_t)sz_r + 2u);
    }

    case DHW_TPM_CC_NV_WRITE: {
        TpmNvSlot *n = tpm_find_nv(&work, h[1]);
        if (!n) return tpm_build_err(rsp, DHW_TPM_RC_HANDLE);
        if (n->attrs & DHW_TPMA_NV_WRITELOCKED) return tpm_build_err(rsp, DHW_TPM_RC_NV_LOCKED);
        /* Monotonic counter indices MUST reject direct NV_Write (anti-rollback). */
        if ((n->attrs & DHW_TPMA_NV_NT_MASK) == DHW_TPMA_NV_NT_COUNTER) {
            return tpm_build_err(rsp, DHW_TPM_RC_NV_AUTHORIZATION);
        }
        if (!has_sess || !(n->attrs & DHW_TPMA_NV_OWNERWRITE) || h[0] != DHW_TPM_RH_OWNER) {
            return tpm_build_err(rsp, DHW_TPM_RC_NV_AUTHORIZATION);
        }
        if (plen < 4u) return tpm_build_err(rsp, DHW_TPM_RC_COMMAND_SIZE);
        uint16_t dlen = be16(params);
        if (2u + dlen + 2u > plen) return tpm_build_err(rsp, DHW_TPM_RC_SIZE);
        uint16_t off = be16(params + 2u + dlen);
        if ((uint32_t)off + (uint32_t)dlen > n->data_size) return tpm_build_err(rsp, DHW_TPM_RC_NV_RANGE);
        memcpy(n->data + off, params + 2u, dlen);
        n->attrs |= DHW_TPMA_NV_WRITTEN;
        mutated = 1;
        rlen = tpm_build_ok(rsp, has_sess, sess_attrs, NULL, 0u);
        break;
    }

    default:
        return tpm_build_err(rsp, DHW_TPM_RC_COMMAND_CODE);
    }

    if (mutated) {
        work.nv_gen++;
        if (save_tpm_nv_file(t->nv_path, &work) != 0) {
            return tpm_build_err(rsp, DHW_TPM_RC_FAILURE);
        }
        if (t->anchor_path &&
            save_tpm_anchor_file(t->anchor_path, work.nv_gen, tpm_nv_get_wctr(&work)) != 0) {
            return tpm_build_err(rsp, DHW_TPM_RC_FAILURE);
        }
        t->nv = work;
    }
    return rlen;
}

static int handle_tpm_crb_mmio(TpmCrbState *t, uint64_t off, int is_write, uint32_t *val) {
    if (off >= DHW_TPM_CRB_SIZE || (off & 3u) != 0u) return -1;

    if (off < DHW_TPM_CRB_DATA_BUF) {
        switch (off) {
        case DHW_TPM_LOC_STATE_0:
            if (!is_write) *val = 0x81u | (t->loc_assigned ? 0x02u : 0u);
            return 0;
        case DHW_TPM_LOC_CTRL_0:
            if (is_write) {
                if (*val & 1u) t->loc_assigned = 1u;
                if (*val & 2u) t->loc_assigned = 0u;
            } else {
                *val = 0u;
            }
            return 0;
        case DHW_TPM_CRB_CTRL_REQ_0:
            if (is_write) {
                if (*val & 1u) {
                    t->cmd_ready = 1u;
                    t->tpm_idle = 0u;
                    t->tpm_sts = 0u;
                }
                if (*val & 2u) {
                    t->cmd_ready = 0u;
                    t->tpm_idle = 1u;
                    t->ctrl_start = 0u;
                    memset(t->data_buf, 0, sizeof t->data_buf);
                }
            } else {
                *val = t->cmd_ready ? 1u : 0u;
            }
            return 0;
        case DHW_TPM_CRB_CTRL_STS_0:
            if (!is_write) *val = (t->tpm_sts ? 1u : 0u) | (t->tpm_idle ? 2u : 0u);
            return 0;
        case DHW_TPM_CRB_CTRL_START_0:
            if (is_write) {
                if (*val & 1u) {
                    uint8_t rsp[DHW_TPM_CRB_DATA_BUF_SIZE];
                    memset(rsp, 0, sizeof rsp);
                    uint32_t rlen = 0u;
                    if (!t->loc_assigned || !t->cmd_ready) {
                        t->tpm_sts = 1u;
                        rlen = tpm_build_err(rsp, DHW_TPM_RC_LOCALITY);
                    } else {
                        uint32_t wire_len = be32(t->data_buf + 2);
                        if (wire_len < 10u || wire_len > DHW_TPM_CRB_DATA_BUF_SIZE) {
                            t->tpm_sts = 1u;
                            rlen = tpm_build_err(rsp, DHW_TPM_RC_COMMAND_SIZE);
                        } else {
                            rlen = tpm_exec_cmd(t, t->data_buf, wire_len, rsp);
                        }
                    }
                    memset(t->data_buf, 0, sizeof t->data_buf);
                    if (rlen > sizeof t->data_buf) rlen = tpm_build_err(rsp, DHW_TPM_RC_FAILURE);
                    memcpy(t->data_buf, rsp, rlen);
                    t->ctrl_start = 0u;
                }
            } else {
                *val = t->ctrl_start;
            }
            return 0;
        case DHW_TPM_CRB_CTRL_CMD_SIZE:
            if (!is_write) *val = DHW_TPM_CRB_DATA_BUF_SIZE;
            return 0;
        case DHW_TPM_CRB_CTRL_CMD_LO:
            if (!is_write) *val = (uint32_t)(DHW_TPM_CRB_BASE + DHW_TPM_CRB_DATA_BUF);
            return 0;
        case DHW_TPM_CRB_CTRL_CMD_HI:
            if (!is_write) *val = 0u;
            return 0;
        case DHW_TPM_CRB_CTRL_RSP_SIZE:
            if (!is_write) *val = DHW_TPM_CRB_DATA_BUF_SIZE;
            return 0;
        case DHW_TPM_CRB_CTRL_RSP_ADDR:
            if (!is_write) *val = (uint32_t)(DHW_TPM_CRB_BASE + DHW_TPM_CRB_DATA_BUF);
            return 0;
        default:
            if (!is_write) *val = 0u;
            return 0;
        }
    }

    uint64_t boff = off - DHW_TPM_CRB_DATA_BUF;
    if (boff + 4u > DHW_TPM_CRB_DATA_BUF_SIZE) return -1;
    if (is_write) {
        put_u32_le(t->data_buf + boff, *val);
    } else {
        *val = get_u32_le(t->data_buf + boff);
    }
    return 0;
}

static int write_ppm_p6(const char *path, const uint8_t *rgb) {
    char hdr[64];
    int hlen = snprintf(hdr, sizeof hdr, "P6\n%u %u\n255\n", DHW_SCREEN_W, DHW_SCREEN_H);
    if (hlen <= 0 || (size_t)hlen >= sizeof hdr) return -1;
    int fd = open(path, O_WRONLY | O_CREAT | O_TRUNC | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (fd < 0) return -1;
    size_t pay = (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H * 3u;
    int rc = write_all_fd(fd, (const uint8_t *)hdr, (size_t)hlen);
    if (rc == 0) rc = write_all_fd(fd, rgb, pay);
    close(fd);
    return rc;
}

static void capture_rgba_to_rgb(const uint8_t *rgba, uint8_t *rgb) {
    const size_t npix = (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H;
    for (size_t i = 0; i < npix; ++i) {
        rgb[i * 3u] = rgba[i * 4u];
        rgb[i * 3u + 1u] = rgba[i * 4u + 1u];
        rgb[i * 3u + 2u] = rgba[i * 4u + 2u];
    }
}

static int load_elf64(const char *path, uint8_t *ram, uint64_t *entry_out) {
    int fd = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) {
        fprintf(stderr, "desktop_hw_vmm: cannot open kernel %s: %s\n", path, strerror(errno));
        return -1;
    }
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size < (off_t)sizeof(Elf64_Ehdr) ||
        st.st_size > 8 * 1024 * 1024) {
        fprintf(stderr, "desktop_hw_vmm: invalid kernel file %s\n", path);
        close(fd);
        return -1;
    }
    size_t fsz = (size_t)st.st_size;
    uint8_t *img = (uint8_t *)malloc(fsz);
    if (!img) {
        close(fd);
        return -1;
    }
    if (read_all_fd(fd, img, fsz) != 0) {
        free(img);
        close(fd);
        return -1;
    }
    close(fd);

    Elf64_Ehdr eh;
    memcpy(&eh, img, sizeof eh);
    if (memcmp(eh.e_ident, ELFMAG, SELFMAG) != 0 || eh.e_ident[EI_CLASS] != ELFCLASS64 ||
        eh.e_ident[EI_DATA] != ELFDATA2LSB || eh.e_ident[EI_VERSION] != EV_CURRENT ||
        eh.e_version != EV_CURRENT || eh.e_machine != EM_X86_64 || eh.e_phnum == 0 ||
        eh.e_phentsize != sizeof(Elf64_Phdr)) {
        fprintf(stderr, "desktop_hw_vmm: unsupported ELF64 header\n");
        free(img);
        return -1;
    }
    if (eh.e_phoff > fsz || (uint64_t)eh.e_phnum * sizeof(Elf64_Phdr) > fsz - eh.e_phoff) {
        fprintf(stderr, "desktop_hw_vmm: program headers out of bounds\n");
        free(img);
        return -1;
    }
    uint64_t seg_lo[MAX_LOAD_SEGS];
    uint64_t seg_hi[MAX_LOAD_SEGS];
    int seg_cnt = 0;
    int entry_in_exec = 0;
    for (uint16_t i = 0; i < eh.e_phnum; ++i) {
        Elf64_Phdr ph;
        memcpy(&ph, img + eh.e_phoff + (size_t)i * sizeof ph, sizeof ph);
        if (ph.p_type != PT_LOAD || ph.p_memsz == 0) continue;
        if (seg_cnt >= MAX_LOAD_SEGS) {
            fprintf(stderr, "desktop_hw_vmm: too many PT_LOAD segments\n");
            free(img);
            return -1;
        }
        if (ph.p_filesz > ph.p_memsz || ph.p_offset > fsz || ph.p_filesz > fsz - ph.p_offset) {
            fprintf(stderr, "desktop_hw_vmm: corrupt PT_LOAD segment %u\n", (unsigned)i);
            free(img);
            return -1;
        }
        uint64_t gpa = ph.p_paddr ? ph.p_paddr : ph.p_vaddr;
        if (gpa < DHW_KERNEL_GPA || gpa >= DHW_KERNEL_MAX_GPA || ph.p_memsz > DHW_KERNEL_MAX_GPA - gpa) {
            fprintf(stderr, "desktop_hw_vmm: PT_LOAD outside kernel aperture gpa=0x%" PRIx64 "\n", gpa);
            free(img);
            return -1;
        }
        uint64_t end_gpa = gpa + ph.p_memsz;
        for (int j = 0; j < seg_cnt; ++j) {
            if (gpa < seg_hi[j] && end_gpa > seg_lo[j]) {
                fprintf(stderr, "desktop_hw_vmm: overlapping PT_LOAD segments\n");
                free(img);
                return -1;
            }
        }
        seg_lo[seg_cnt] = gpa;
        seg_hi[seg_cnt] = end_gpa;
        ++seg_cnt;
        if ((ph.p_flags & PF_X) != 0u && eh.e_entry >= gpa && eh.e_entry < end_gpa) {
            entry_in_exec = 1;
        }
        memset(ram + gpa, 0, ph.p_memsz);
        memcpy(ram + gpa, img + ph.p_offset, ph.p_filesz);
    }
    if (!entry_in_exec || eh.e_entry < DHW_KERNEL_GPA || eh.e_entry >= DHW_KERNEL_MAX_GPA) {
        fprintf(stderr, "desktop_hw_vmm: entry point outside loaded PF_X segment\n");
        free(img);
        return -1;
    }
    *entry_out = eh.e_entry;
    free(img);
    return 0;
}

static int setup_long_mode(int kvm_fd, int vcpu_fd, uint8_t *ram, uint64_t entry_rip) {
    /* Query supported CPUID features, install on vCPU, and gate CR4 SMEP/SMAP/UMIP bits. */
    uint64_t cr4_hardening = 0ull;
    struct {
        struct kvm_cpuid2 hdr;
        struct kvm_cpuid_entry2 entries[256];
    } cpuid;
    memset(&cpuid, 0, sizeof cpuid);
    cpuid.hdr.nent = 256u;
    if (ioctl(kvm_fd, KVM_GET_SUPPORTED_CPUID, &cpuid.hdr) == 0) {
        if (ioctl(vcpu_fd, KVM_SET_CPUID2, &cpuid.hdr) != 0) return -1;
        for (uint32_t i = 0; i < cpuid.hdr.nent; ++i) {
            if (cpuid.entries[i].function == 7u && cpuid.entries[i].index == 0u) {
                if (cpuid.entries[i].ebx & (1u << 7))  cr4_hardening |= (1ull << 20); /* CR4.SMEP */
                if (cpuid.entries[i].ebx & (1u << 20)) cr4_hardening |= (1ull << 21); /* CR4.SMAP */
                if (cpuid.entries[i].ecx & (1u << 2))  cr4_hardening |= (1ull << 11); /* CR4.UMIP */
            }
        }
    }

    /* Bootstrap identity map (guest replaces with fine-grained 4 KiB Ring-0/Ring-3 CR3 tables). */
    uint64_t *pml4 = (uint64_t *)(ram + DHW_PML4_GPA);
    uint64_t *pdpt = (uint64_t *)(ram + DHW_PDPT_GPA);
    uint64_t *pd = (uint64_t *)(ram + DHW_PD_GPA);
    memset(pml4, 0, 4096);
    memset(pdpt, 0, 4096);
    memset(pd, 0, 4096);
    pml4[0] = DHW_PDPT_GPA | 0x03ull; /* P | RW */
    pdpt[0] = DHW_PD_GPA | 0x03ull;   /* P | RW */
    for (uint64_t i = 0; i < 16ull; ++i) {
        pd[i] = (i << 21) | 0x83ull;  /* P | RW | PS (2 MiB) */
    }
    /* Map MMIO apertures 0xD0000000..0xD0200000 and 0xFEC00000..0xFEE00000 (contains 0xFED40000 TPM CRB). */
    uint64_t *pd_mmio = (uint64_t *)(ram + DHW_PD_GPA + 4096ull);
    memset(pd_mmio, 0, 4096);
    pdpt[3] = (DHW_PD_GPA + 4096ull) | 0x03ull;
    pd_mmio[(0xD0000000ull - 0xC0000000ull) >> 21] = 0xD0000000ull | 0x9Bull;
    pd_mmio[(0xFEC00000ull - 0xC0000000ull) >> 21] = 0xFEC00000ull | 0x9Bull;

    struct kvm_sregs sregs;
    if (ioctl(vcpu_fd, KVM_GET_SREGS, &sregs) != 0) return -1;
    sregs.cr3 = DHW_PML4_GPA;
    sregs.cr4 = (1ull << 5) | cr4_hardening; /* PAE | supported(SMEP, SMAP, UMIP) */
    sregs.cr0 = (1ull << 0) | (1ull << 1) | (1ull << 5) | (1ull << 31); /* PE | MP | NE | PG */
    sregs.efer = (1ull << 8) | (1ull << 10) | (1ull << 11); /* LME | LMA | NXE */

    struct kvm_segment cs = {
        .base = 0, .limit = 0xFFFFFFFFu, .selector = 0x08, .type = 11,
        .present = 1, .dpl = 0, .db = 0, .s = 1, .l = 1, .g = 1
    };
    struct kvm_segment ds = {
        .base = 0, .limit = 0xFFFFFFFFu, .selector = 0x10, .type = 3,
        .present = 1, .dpl = 0, .db = 1, .s = 1, .l = 0, .g = 1
    };
    sregs.cs = cs;
    sregs.ds = ds;
    sregs.es = ds;
    sregs.fs = ds;
    sregs.gs = ds;
    sregs.ss = ds;
    if (ioctl(vcpu_fd, KVM_SET_SREGS, &sregs) != 0) return -1;

    struct kvm_regs regs;
    memset(&regs, 0, sizeof regs);
    regs.rip = entry_rip;
    regs.rsp = DHW_STACK_TOP_GPA;
    regs.rflags = 0x2ull;
    if (ioctl(vcpu_fd, KVM_SET_REGS, &regs) != 0) return -1;
    return 0;
}

static int parse_u32(const char *s, uint32_t *out) {
    if (!s || s[0] < '0' || s[0] > '9') return -1;
    char *end = NULL;
    errno = 0;
    unsigned long v = strtoul(s, &end, 10);
    if (errno != 0 || !end || *end != '\0' || v > 0xFFFFFFFFul) return -1;
    *out = (uint32_t)v;
    return 0;
}

static int parse_u32_field(const char **pp, char sep, uint32_t *out) {
    const char *s = *pp;
    if (!s || s[0] < '0' || s[0] > '9') return -1;
    char *end = NULL;
    errno = 0;
    unsigned long v = strtoul(s, &end, 10);
    if (errno != 0 || !end || end == s || *end != sep || v > 0xFFFFFFFFul) return -1;
    *out = (uint32_t)v;
    *pp = (sep == '\0') ? end : (end + 1);
    return 0;
}

static int parse_i32_field(const char **pp, char sep, int32_t *out) {
    const char *s = *pp;
    if (!s || (!(s[0] >= '0' && s[0] <= '9') && s[0] != '-')) return -1;
    char *end = NULL;
    errno = 0;
    long v = strtol(s, &end, 10);
    if (errno != 0 || !end || end == s || *end != sep || v < INT32_MIN || v > INT32_MAX) return -1;
    *out = (int32_t)v;
    *pp = (sep == '\0') ? end : (end + 1);
    return 0;
}

static int add_event(VmmOpts *o, uint32_t type, uint32_t code, uint32_t val, uint32_t time_ms) {
    if (o->ev_count >= MAX_EVENTS) return -1;
    if (o->ev_count > 0 && time_ms < o->events[o->ev_count - 1].time_ms) return -1;
    o->events[o->ev_count++] = (InpEvent){type, code, val, time_ms};
    return 0;
}

static int parse_input_event_arg(VmmOpts *o, const char *arg) {
    uint32_t t = 0, c = 0, v = 0, ms = 0;
    const char *p = arg;
    if (parse_u32_field(&p, ':', &t) != 0 ||
        parse_u32_field(&p, ':', &c) != 0 ||
        parse_u32_field(&p, ':', &v) != 0 ||
        parse_u32_field(&p, '\0', &ms) != 0) {
        return -1;
    }
    return add_event(o, t, c, v, ms);
}

static int parse_ptr_move_arg(VmmOpts *o, const char *arg) {
    int32_t x = 0, y = 0;
    uint32_t ms = 0;
    const char *p = arg;
    if (parse_i32_field(&p, ':', &x) != 0 ||
        parse_i32_field(&p, ':', &y) != 0 ||
        parse_u32_field(&p, '\0', &ms) != 0) {
        return -1;
    }
    return add_event(o, DHW_INP_PTR_MOVE, (uint32_t)x, (uint32_t)y, ms);
}

static int parse_ptr_btn_arg(VmmOpts *o, const char *arg) {
    uint32_t btn = 0, down = 0, auth = 0, ms = 0;
    const char *p = arg;
    if (parse_u32_field(&p, ':', &btn) != 0 ||
        parse_u32_field(&p, ':', &down) != 0 ||
        parse_u32_field(&p, ':', &auth) != 0 ||
        parse_u32_field(&p, '\0', &ms) != 0) {
        return -1;
    }
    if (btn > 255u || down > 1u || auth > 1u) return -1;
    uint32_t code = btn | (auth ? DHW_PTR_AUTH_BIT : 0u);
    return add_event(o, DHW_INP_PTR_BTN, code, down, ms);
}

static int parse_passphrase_arg(VmmOpts *o, const char *arg) {
    const char *sep = strrchr(arg, ':');
    if (!sep || sep == arg) return -1;
    uint32_t ms = 0;
    if (parse_u32(sep + 1, &ms) != 0 || ms > UINT32_MAX - 10u) return -1;
    for (const char *p = arg; p < sep; ++p) {
        if (add_event(o, DHW_EV_CHAR, (uint32_t)(unsigned char)(*p), 1u, ms) != 0) return -1;
    }
    return add_event(o, DHW_EV_KEY, DHW_KEY_ENTER, 1u, ms + 10u);
}

static int parse_args(int argc, char **argv, VmmOpts *o) {
    memset(o, 0, sizeof *o);
    o->kvm_dev = "/dev/kvm";
    o->scenario = DHW_SCEN_A;
    o->quiet_ms = 400u;
    o->timeout_sec = 15;
    for (int i = 1; i < argc; ++i) {
        if (strcmp(argv[i], "--kernel") == 0 && i + 1 < argc) {
            o->kernel_path = argv[++i];
        } else if (strcmp(argv[i], "--kvm-dev") == 0 && i + 1 < argc) {
            o->kvm_dev = argv[++i];
        } else if (strcmp(argv[i], "--floor-file") == 0 && i + 1 < argc) {
            o->floor_file = argv[++i];
        } else if (strcmp(argv[i], "--require-floor") == 0) {
            o->require_floor = 1;
        } else if (strcmp(argv[i], "--tpm-nv") == 0 && i + 1 < argc) {
            o->tpm_nv_file = argv[++i];
        } else if (strcmp(argv[i], "--tpm-anchor") == 0 && i + 1 < argc) {
            o->tpm_anchor_file = argv[++i];
        } else if (strcmp(argv[i], "--require-tpm-nv") == 0) {
            o->require_tpm_nv = 1;
        } else if (strcmp(argv[i], "--tpm-nv-init") == 0) {
            o->tpm_nv_init = 1;
        } else if (strcmp(argv[i], "--sealed-wctr") == 0 && i + 1 < argc) {
            if (parse_u32(argv[++i], &o->sealed_wctr) != 0) return -1;
        } else if (strcmp(argv[i], "--scanout-ppm") == 0 && i + 1 < argc) {
            o->scanout_ppm = argv[++i];
        } else if (strcmp(argv[i], "--lock-ppm") == 0 && i + 1 < argc) {
            o->lock_ppm = argv[++i];
        } else if (strcmp(argv[i], "--unlock-ppm") == 0 && i + 1 < argc) {
            o->unlock_ppm = argv[++i];
        } else if (strcmp(argv[i], "--scenario") == 0 && i + 1 < argc) {
            const char *sc = argv[++i];
            if (strcmp(sc, "a") == 0) o->scenario = DHW_SCEN_A;
            else if (strcmp(sc, "b") == 0) o->scenario = DHW_SCEN_B;
            else if (strcmp(sc, "c") == 0) o->scenario = DHW_SCEN_C;
            else if (strcmp(sc, "d") == 0) o->scenario = DHW_SCEN_D;
            else if (strcmp(sc, "e") == 0) o->scenario = DHW_SCEN_E;
            else if (strcmp(sc, "f") == 0) o->scenario = DHW_SCEN_F;
            else return -1;
        } else if (strcmp(argv[i], "--quiet-ms") == 0 && i + 1 < argc) {
            if (parse_u32(argv[++i], &o->quiet_ms) != 0) return -1;
        } else if (strcmp(argv[i], "--timeout") == 0 && i + 1 < argc) {
            uint32_t ts = 0;
            if (parse_u32(argv[++i], &ts) != 0 || ts == 0 || ts > 120) return -1;
            o->timeout_sec = (int)ts;
        } else if (strcmp(argv[i], "--input-event") == 0 && i + 1 < argc) {
            if (parse_input_event_arg(o, argv[++i]) != 0) return -1;
        } else if (strcmp(argv[i], "--ptr-move") == 0 && i + 1 < argc) {
            if (parse_ptr_move_arg(o, argv[++i]) != 0) return -1;
        } else if (strcmp(argv[i], "--ptr-btn") == 0 && i + 1 < argc) {
            if (parse_ptr_btn_arg(o, argv[++i]) != 0) return -1;
        } else if (strcmp(argv[i], "--passphrase-attempt") == 0 && i + 1 < argc) {
            if (parse_passphrase_arg(o, argv[++i]) != 0) return -1;
        } else {
            return -1;
        }
    }
    if (o->require_floor && !o->floor_file) return -1;
    if (o->require_tpm_nv && !o->tpm_nv_file) return -1;
    if (o->tpm_nv_init && !o->tpm_nv_file) return -1;
    if (o->tpm_anchor_file && !o->tpm_nv_file) return -1;
    return o->kernel_path ? 0 : -1;
}

static int handle_gpu_mmio(GpuState *gpu, uint8_t *ram, uint64_t off, int is_write,
                           uint32_t *val, uint32_t *vmm_clock_ms, uint64_t t0_ns) {
    if (is_write) {
        if (off == DHW_GPU_REG_FB_GPA) {
            uint64_t gpa = (uint64_t)(*val);
            if (gpa + DHW_FB_BYTES > DHW_RAM_SIZE) return -1;
            gpu->fb_gpa = gpa;
            return 0;
        }
        if (off == DHW_GPU_REG_FLUSH_TAG) {
            if (gpu->fb_gpa == 0 || gpu->fb_gpa + DHW_FB_BYTES > DHW_RAM_SIZE) return -1;
            capture_rgba_to_rgb(ram + gpu->fb_gpa, gpu->scanout_rgb);
            gpu->have_scanout = 1;
            gpu->last_tag = *val;
            ++gpu->flushes;
            if (*vmm_clock_ms < 10u) *vmm_clock_ms = 10u;
            if (*val == DHW_TAG_LOCKED_C && gpu->lock_rgb) {
                memcpy(gpu->lock_rgb, gpu->scanout_rgb, (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H * 3u);
                gpu->have_lock = 1;
            } else if (*val == DHW_TAG_UNLOCKED_D && gpu->unlock_rgb) {
                memcpy(gpu->unlock_rgb, gpu->scanout_rgb, (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H * 3u);
                gpu->have_unlock = 1;
            }
            return 0;
        }
        return -1;
    }
    switch (off) {
    case DHW_GPU_REG_MAGIC:       *val = DHW_VIRTIO_MAGIC; return 0;
    case DHW_GPU_REG_VERSION:     *val = 2u; return 0;
    case DHW_GPU_REG_DEVICE_ID:   *val = DHW_VIRTIO_DEV_GPU; return 0;
    case DHW_GPU_REG_SCREEN_W:    *val = DHW_SCREEN_W; return 0;
    case DHW_GPU_REG_SCREEN_H:    *val = DHW_SCREEN_H; return 0;
    case DHW_GPU_REG_FB_GPA:      *val = (uint32_t)gpu->fb_gpa; return 0;
    case DHW_GPU_REG_FLUSH_COUNT: *val = gpu->flushes; return 0;
    case DHW_GPU_REG_CLOCK_MS:    *val = *vmm_clock_ms; return 0;
    case DHW_GPU_REG_WALL_MS:     *val = (uint32_t)((now_ns() - t0_ns) / 1000000ull); return 0;
    default:                      *val = 0u; return 0;
    }
}

static int handle_inp_mmio(const VmmOpts *o, int *ev_idx, uint64_t off, int is_write,
                           uint32_t *val, uint32_t *vmm_clock_ms) {
    if (is_write) {
        if (off == DHW_INP_REG_POP) {
            if (*ev_idx < o->ev_count) {
                if (o->events[*ev_idx].time_ms > *vmm_clock_ms) {
                    *vmm_clock_ms = o->events[*ev_idx].time_ms;
                }
                ++(*ev_idx);
            }
            return 0;
        }
        return -1;
    }
    int ready = (*ev_idx < o->ev_count);
    switch (off) {
    case DHW_INP_REG_MAGIC:      *val = DHW_VIRTIO_MAGIC; return 0;
    case DHW_INP_REG_VERSION:    *val = 2u; return 0;
    case DHW_INP_REG_DEVICE_ID:  *val = DHW_VIRTIO_DEV_INPUT; return 0;
    case DHW_INP_REG_STATUS:     *val = ready ? DHW_INP_ST_READY : DHW_INP_ST_EOF; return 0;
    case DHW_INP_REG_EV_TYPE:    *val = ready ? o->events[*ev_idx].type : 0u; return 0;
    case DHW_INP_REG_EV_CODE:    *val = ready ? o->events[*ev_idx].code : 0u; return 0;
    case DHW_INP_REG_EV_VAL:     *val = ready ? o->events[*ev_idx].val : 0u; return 0;
    case DHW_INP_REG_EV_TIME_MS: *val = ready ? o->events[*ev_idx].time_ms : 0u; return 0;
    default:                     *val = 0u; return 0;
    }
}

static int handle_ks_mmio(KsState *ks, uint64_t off, int is_write, uint32_t *val) {
    if (is_write) {
        if (off == DHW_KS_REG_SEAL_WCTR) {
            if (*val <= ks->cur_wctr) {
                ks->last_status = DHW_KS_ERR_ROLLBACK;
                ++ks->rollback_cnt;
                return 0;
            }
            if (save_floor_file(ks->floor_path, *val) != 0) return -1;
            ks->cur_wctr = *val;
            ks->last_status = DHW_KS_OK;
            return 0;
        }
        if (off == DHW_KS_REG_LOCK_ACK) {
            ks->lock_ack_gen = *val;
            return 0;
        }
        return -1;
    }
    switch (off) {
    case DHW_KS_REG_MAGIC:        *val = DHW_KS_MAGIC; return 0;
    case DHW_KS_REG_WCTR_CUR:     *val = ks->cur_wctr; return 0;
    case DHW_KS_REG_STATUS:       *val = ks->last_status; return 0;
    case DHW_KS_REG_LOCK_ACK:     *val = ks->lock_ack_gen; return 0;
    case DHW_KS_REG_ROLLBACK_CNT: *val = ks->rollback_cnt; return 0;
    default:                      *val = 0u; return 0;
    }
}

int main(int argc, char **argv) {
    VmmOpts o;
    if (parse_args(argc, argv, &o) != 0) {
        fprintf(stderr, "Usage: desktop_hw_vmm --kernel ELF [--scenario a|b|c|d|e|f] [--floor-file FILE] "
                        "[--tpm-nv FILE] [--tpm-anchor FILE] [--require-tpm-nv] [--tpm-nv-init] "
                        "[--sealed-wctr N] [--scanout-ppm FILE] [--lock-ppm FILE] [--unlock-ppm FILE] "
                        "[--input-event T:C:V:MS] [--ptr-move X:Y:MS] [--ptr-btn B:D:A:MS] "
                        "[--passphrase-attempt STR:MS] [--quiet-ms MS]\n");
        return 2;
    }

    int kvm_fd = open(o.kvm_dev, O_RDWR | O_CLOEXEC);
    if (kvm_fd < 0) {
        fprintf(stderr, "desktop_hw_vmm: cannot open %s: %s\n", o.kvm_dev, strerror(errno));
        return EXIT_NO_KVM;
    }
    if (ioctl(kvm_fd, KVM_GET_API_VERSION, 0) != KVM_API_VERSION) {
        fprintf(stderr, "desktop_hw_vmm: unsupported KVM API version\n");
        close(kvm_fd);
        return EXIT_NO_KVM;
    }

    int vm_fd = ioctl(kvm_fd, KVM_CREATE_VM, 0);
    if (vm_fd < 0) {
        fprintf(stderr, "desktop_hw_vmm: KVM_CREATE_VM failed: %s\n", strerror(errno));
        close(kvm_fd);
        return 1;
    }

    /* Create in-kernel irqchip (LAPIC) before creating vCPUs for bounded Ring-3 timer preemption. */
    if (ioctl(vm_fd, KVM_CREATE_IRQCHIP, 0) != 0) {
        fprintf(stderr, "desktop_hw_vmm: KVM_CREATE_IRQCHIP failed: %s\n", strerror(errno));
        close(vm_fd);
        close(kvm_fd);
        return 1;
    }

    uint8_t *ram = (uint8_t *)mmap(NULL, DHW_RAM_SIZE, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (ram == MAP_FAILED) {
        close(vm_fd);
        close(kvm_fd);
        return 1;
    }

    uint64_t entry_rip = 0;
    if (load_elf64(o.kernel_path, ram, &entry_rip) != 0) {
        munmap(ram, DHW_RAM_SIZE);
        close(vm_fd);
        close(kvm_fd);
        return 1;
    }

    DhwBootInfo bi = {DHW_BOOTINFO_MAGIC, o.scenario, o.quiet_ms, o.sealed_wctr};
    memcpy(ram + DHW_BOOTINFO_GPA, &bi, sizeof bi);

    struct kvm_userspace_memory_region mem = {
        .slot = 0, .flags = 0, .guest_phys_addr = 0,
        .memory_size = DHW_RAM_SIZE, .userspace_addr = (uint64_t)(uintptr_t)ram
    };
    if (ioctl(vm_fd, KVM_SET_USER_MEMORY_REGION, &mem) != 0) {
        fprintf(stderr, "desktop_hw_vmm: KVM_SET_USER_MEMORY_REGION failed\n");
        munmap(ram, DHW_RAM_SIZE);
        close(vm_fd);
        close(kvm_fd);
        return 1;
    }

    int vcpu_fd = ioctl(vm_fd, KVM_CREATE_VCPU, 0);
    int run_sz = ioctl(kvm_fd, KVM_GET_VCPU_MMAP_SIZE, 0);
    if (vcpu_fd < 0 || run_sz < (int)sizeof(struct kvm_run)) {
        fprintf(stderr, "desktop_hw_vmm: KVM_CREATE_VCPU failed\n");
        if (vcpu_fd >= 0) close(vcpu_fd);
        munmap(ram, DHW_RAM_SIZE);
        close(vm_fd);
        close(kvm_fd);
        return 1;
    }

    struct kvm_run *run = (struct kvm_run *)mmap(NULL, (size_t)run_sz, PROT_READ | PROT_WRITE, MAP_SHARED, vcpu_fd, 0);
    if (run == MAP_FAILED || setup_long_mode(kvm_fd, vcpu_fd, ram, entry_rip) != 0) {
        fprintf(stderr, "desktop_hw_vmm: vCPU long-mode setup failed\n");
        if (run != MAP_FAILED) munmap(run, (size_t)run_sz);
        close(vcpu_fd);
        munmap(ram, DHW_RAM_SIZE);
        close(vm_fd);
        close(kvm_fd);
        return 1;
    }

    size_t rgb_bytes = (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H * 3u;
    GpuState gpu;
    memset(&gpu, 0, sizeof gpu);
    gpu.scanout_rgb = (uint8_t *)malloc(rgb_bytes);
    gpu.lock_rgb = o.lock_ppm ? (uint8_t *)malloc(rgb_bytes) : NULL;
    gpu.unlock_rgb = o.unlock_ppm ? (uint8_t *)malloc(rgb_bytes) : NULL;
    if (!gpu.scanout_rgb || (o.lock_ppm && !gpu.lock_rgb) || (o.unlock_ppm && !gpu.unlock_rgb)) {
        fprintf(stderr, "desktop_hw_vmm: out of memory allocating scanout buffers\n");
        free(gpu.scanout_rgb); free(gpu.lock_rgb); free(gpu.unlock_rgb);
        munmap(run, (size_t)run_sz); close(vcpu_fd); munmap(ram, DHW_RAM_SIZE); close(vm_fd); close(kvm_fd);
        return 1;
    }

    KsState ks;
    memset(&ks, 0, sizeof ks);
    ks.cur_wctr = 1u;
    ks.floor_path = o.floor_file;
    if (o.floor_file && load_floor_file(o.floor_file, &ks.cur_wctr) != 0) {
        struct stat fst;
        if (o.require_floor || lstat(o.floor_file, &fst) == 0) {
            fprintf(stderr, "desktop_hw_vmm: missing, corrupt, or invalid floor file %s\n", o.floor_file);
            free(gpu.scanout_rgb); free(gpu.lock_rgb); free(gpu.unlock_rgb);
            munmap(run, (size_t)run_sz); close(vcpu_fd); munmap(ram, DHW_RAM_SIZE); close(vm_fd); close(kvm_fd);
            return 1;
        }
    }

    TpmCrbState tpm;
    memset(&tpm, 0, sizeof tpm);
    tpm.nv_path = o.tpm_nv_file;
    tpm.anchor_path = o.tpm_anchor_file;
    tpm.tpm_idle = 1u;
    init_empty_tpm_nv(&tpm.nv);
    if (o.tpm_nv_file && load_tpm_nv_file(o.tpm_nv_file, &tpm.nv) != 0) {
        struct stat tst;
        if (lstat(o.tpm_nv_file, &tst) == 0) {
            fprintf(stderr, "desktop_hw_vmm: TPM_NV_CORRUPT: %s\n", o.tpm_nv_file);
            free(gpu.scanout_rgb); free(gpu.lock_rgb); free(gpu.unlock_rgb);
            munmap(run, (size_t)run_sz); close(vcpu_fd); munmap(ram, DHW_RAM_SIZE); close(vm_fd); close(kvm_fd);
            return 1;
        }
        if (o.require_tpm_nv && !o.tpm_nv_init) {
            fprintf(stderr, "desktop_hw_vmm: TPM_NV_MISSING: %s (pass --tpm-nv-init to initialize)\n", o.tpm_nv_file);
            free(gpu.scanout_rgb); free(gpu.lock_rgb); free(gpu.unlock_rgb);
            munmap(run, (size_t)run_sz); close(vcpu_fd); munmap(ram, DHW_RAM_SIZE); close(vm_fd); close(kvm_fd);
            return 1;
        }
    }
    if (o.tpm_anchor_file) {
        struct stat ast;
        if (lstat(o.tpm_anchor_file, &ast) == 0) {
            TpmAnchorImage anc;
            if (load_tpm_anchor_file(o.tpm_anchor_file, &anc) != 0) {
                fprintf(stderr, "desktop_hw_vmm: TPM_ANCHOR_CORRUPT: %s\n", o.tpm_anchor_file);
                free(gpu.scanout_rgb); free(gpu.lock_rgb); free(gpu.unlock_rgb);
                munmap(run, (size_t)run_sz); close(vcpu_fd); munmap(ram, DHW_RAM_SIZE); close(vm_fd); close(kvm_fd);
                return 1;
            }
            uint64_t cur_wctr = tpm_nv_get_wctr(&tpm.nv);
            if (tpm.nv.nv_gen < anc.anchor_nv_gen || cur_wctr < anc.anchor_wctr) {
                fprintf(stderr,
                        "desktop_hw_vmm: TPM_NV_REPLAY: nv_gen=%" PRIu64 " anchor_nv_gen=%" PRIu64
                        " wctr=%" PRIu64 " anchor_wctr=%" PRIu64 "\n",
                        tpm.nv.nv_gen, anc.anchor_nv_gen, cur_wctr, anc.anchor_wctr);
                free(gpu.scanout_rgb); free(gpu.lock_rgb); free(gpu.unlock_rgb);
                munmap(run, (size_t)run_sz); close(vcpu_fd); munmap(ram, DHW_RAM_SIZE); close(vm_fd); close(kvm_fd);
                return 1;
            }
        } else if (o.require_tpm_nv && !o.tpm_nv_init) {
            fprintf(stderr, "desktop_hw_vmm: TPM_ANCHOR_MISSING: %s (pass --tpm-nv-init to initialize)\n",
                    o.tpm_anchor_file);
            free(gpu.scanout_rgb); free(gpu.lock_rgb); free(gpu.unlock_rgb);
            munmap(run, (size_t)run_sz); close(vcpu_fd); munmap(ram, DHW_RAM_SIZE); close(vm_fd); close(kvm_fd);
            return 1;
        }
    }

    int ev_idx = 0;
    int rc = 0;
    int shutdown_ok = 0;
    uint32_t vmm_clock_ms = 0u;
    uint64_t t0_ns = now_ns();
    uint64_t deadline_ns = t0_ns + (uint64_t)o.timeout_sec * 1000000000ull;

    while (!shutdown_ok) {
        if (now_ns() > deadline_ns) {
            fprintf(stderr, "desktop_hw_vmm: guest timeout after %d s\n", o.timeout_sec);
            rc = 1;
            break;
        }
        if (ioctl(vcpu_fd, KVM_RUN, 0) != 0) {
            if (errno == EINTR) continue;
            fprintf(stderr, "desktop_hw_vmm: KVM_RUN failed: %s\n", strerror(errno));
            rc = 1;
            break;
        }
        if (run->exit_reason == KVM_EXIT_IO) {
            uint8_t *p = (uint8_t *)run + run->io.data_offset;
            if (run->io.direction == KVM_EXIT_IO_OUT && run->io.port == DHW_COM1_PORT && run->io.size == 1) {
                for (uint32_t i = 0; i < run->io.count; ++i) putchar((int)p[i]);
                fflush(stdout);
            } else if (run->io.direction == KVM_EXIT_IO_OUT && run->io.port == DHW_SHUTDOWN_PORT &&
                       run->io.size == 2) {
                uint16_t v = 0;
                memcpy(&v, p, 2);
                if (v == DHW_SHUTDOWN_VAL) shutdown_ok = 1;
            } else if (run->io.direction == KVM_EXIT_IO_IN) {
                size_t io_bytes = (size_t)run->io.size * (size_t)run->io.count;
                if (run->io.data_offset < (uint64_t)run_sz &&
                    io_bytes <= (size_t)run_sz - (size_t)run->io.data_offset) {
                    memset(p, 0, io_bytes);
                }
            }
        } else if (run->exit_reason == KVM_EXIT_MMIO) {
            if (run->mmio.len != 4u) {
                fprintf(stderr, "desktop_hw_vmm: unsupported MMIO width %u at 0x%" PRIx64 "\n",
                        run->mmio.len, (uint64_t)run->mmio.phys_addr);
                rc = 1;
                break;
            }
            uint64_t addr = (uint64_t)run->mmio.phys_addr;
            uint32_t val = 0;
            if (run->mmio.is_write) memcpy(&val, run->mmio.data, 4);
            int mrc = -1;
            if (addr >= DHW_GPU_MMIO_BASE && addr < DHW_GPU_MMIO_BASE + DHW_GPU_MMIO_SIZE) {
                mrc = handle_gpu_mmio(&gpu, ram, addr - DHW_GPU_MMIO_BASE, run->mmio.is_write,
                                      &val, &vmm_clock_ms, t0_ns);
            } else if (addr >= DHW_INP_MMIO_BASE && addr < DHW_INP_MMIO_BASE + DHW_INP_MMIO_SIZE) {
                mrc = handle_inp_mmio(&o, &ev_idx, addr - DHW_INP_MMIO_BASE, run->mmio.is_write,
                                      &val, &vmm_clock_ms);
            } else if (addr >= DHW_KS_MMIO_BASE && addr < DHW_KS_MMIO_BASE + DHW_KS_MMIO_SIZE) {
                mrc = handle_ks_mmio(&ks, addr - DHW_KS_MMIO_BASE, run->mmio.is_write, &val);
            } else if (addr >= DHW_TPM_CRB_BASE && addr < DHW_TPM_CRB_BASE + DHW_TPM_CRB_SIZE) {
                mrc = handle_tpm_crb_mmio(&tpm, addr - DHW_TPM_CRB_BASE, run->mmio.is_write, &val);
            }
            if (mrc != 0) {
                fprintf(stderr, "desktop_hw_vmm: MMIO fault addr=0x%" PRIx64 " write=%u\n", addr, run->mmio.is_write);
                rc = 1;
                break;
            }
            if (!run->mmio.is_write) memcpy(run->mmio.data, &val, 4);
        } else if (run->exit_reason == KVM_EXIT_HLT) {
            fprintf(stderr, "desktop_hw_vmm: unexpected KVM_EXIT_HLT (guest halted without 0x604 shutdown)\n");
            rc = 1;
            break;
        } else {
            fprintf(stderr, "desktop_hw_vmm: unexpected KVM exit_reason=%u\n", run->exit_reason);
            rc = 1;
            break;
        }
    }

    if (rc == 0 && o.scanout_ppm) {
        if (!gpu.have_scanout || write_ppm_p6(o.scanout_ppm, gpu.scanout_rgb) != 0) {
            fprintf(stderr, "desktop_hw_vmm: failed to write scanout PPM %s\n", o.scanout_ppm);
            rc = 1;
        }
    }
    if (rc == 0 && o.lock_ppm) {
        if (!gpu.have_lock || write_ppm_p6(o.lock_ppm, gpu.lock_rgb) != 0) {
            fprintf(stderr, "desktop_hw_vmm: failed to write lock PPM %s\n", o.lock_ppm);
            rc = 1;
        }
    }
    if (rc == 0 && o.unlock_ppm) {
        if (!gpu.have_unlock || write_ppm_p6(o.unlock_ppm, gpu.unlock_rgb) != 0) {
            fprintf(stderr, "desktop_hw_vmm: failed to write unlock PPM %s\n", o.unlock_ppm);
            rc = 1;
        }
    }

    free(gpu.scanout_rgb);
    free(gpu.lock_rgb);
    free(gpu.unlock_rgb);
    munmap(run, (size_t)run_sz);
    close(vcpu_fd);
    munmap(ram, DHW_RAM_SIZE);
    close(vm_fd);
    close(kvm_fd);
    return rc;
}
