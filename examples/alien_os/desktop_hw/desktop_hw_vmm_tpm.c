/* examples/alien_os/desktop_hw/desktop_hw_vmm_tpm.c -- Atomic file I/O, CRC32C, SHA-256 & TPM 2.0 CRB MMIO */
#include "desktop_hw_vmm_internal.h"

#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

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

uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}

int read_all_fd(int fd, uint8_t *buf, size_t n) {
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

int write_all_fd(int fd, const uint8_t *buf, size_t n) {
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

int atomic_write_file(const char *path, const uint8_t *buf, size_t n) {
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

int load_floor_file(const char *path, uint32_t *wctr_out) {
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

int save_floor_file(const char *path, uint32_t wctr) {
    if (!path || !path[0]) return 0;
    uint8_t buf[12];
    memcpy(buf, "AOSF", 4);
    put_u32_le(buf + 4, wctr);
    put_u32_le(buf + 8, crc32c_bytes(buf, 8));
    return atomic_write_file(path, buf, sizeof buf);
}

static uint32_t tpm_nv_compute_crc(const TpmNvImage *img) {
    return crc32c_bytes((const uint8_t *)img, offsetof(TpmNvImage, crc32c));
}

int load_tpm_nv_file(const char *path, TpmNvImage *out) {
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
    if (memcmp(tmp.magic, DHW_TPM_NV_MAGIC, 8) != 0 || tmp.version != 1u ||
        tmp.reserved != 0u || tmp.crc_pad != 0u) return -1;
    if (tpm_nv_compute_crc(&tmp) != tmp.crc32c) return -1;
    for (int i = 0; i < DHW_TPM_MAX_NV; ++i) {
        if (tmp.slots[i].used > 1u) return -1;
        if (!tmp.slots[i].used) continue;
        if (tmp.slots[i].data_size == 0u || tmp.slots[i].data_size > DHW_TPM_MAX_NV_DATA) return -1;
        if ((tmp.slots[i].attrs & DHW_TPMA_NV_NT_MASK) == DHW_TPMA_NV_NT_COUNTER) {
            if (tmp.slots[i].data_size != 8u) return -1;
            if ((tmp.slots[i].attrs & DHW_TPMA_NV_WRITTEN) != 0u) {
                uint8_t exp[8];
                wr_be64(exp, tmp.slots[i].counter_val);
                if (memcmp(tmp.slots[i].data, exp, 8u) != 0) return -1;
            }
        }
        for (int j = 0; j < i; ++j) {
            if (tmp.slots[j].used && tmp.slots[j].handle == tmp.slots[i].handle) return -1;
        }
    }
    *out = tmp;
    return 0;
}

static int save_tpm_nv_file(const char *path, TpmNvImage *img) {
    if (!path || !path[0]) return 0;
    img->crc32c = tpm_nv_compute_crc(img);
    return atomic_write_file(path, (const uint8_t *)img, sizeof *img);
}

void init_empty_tpm_nv(TpmNvImage *img) {
    memset(img, 0, sizeof *img);
    memcpy(img->magic, DHW_TPM_NV_MAGIC, 8);
    img->version = 1u;
    img->nv_gen = 0u;
    img->nv_counter_base = 0u;
    img->crc32c = tpm_nv_compute_crc(img);
}

uint64_t tpm_nv_get_wctr(const TpmNvImage *img) {
    for (int i = 0; i < DHW_TPM_MAX_NV; ++i) {
        if (img->slots[i].used && img->slots[i].handle == DHW_TPM_NV_WCTR_HANDLE &&
            (img->slots[i].attrs & DHW_TPMA_NV_WRITTEN) != 0u) {
            return img->slots[i].counter_val;
        }
    }
    return 0ull;
}

int tpm_nv_get_digest(const TpmNvImage *img, uint8_t out[32]) {
    for (int i = 0; i < DHW_TPM_MAX_NV; ++i) {
        if (img->slots[i].used && img->slots[i].handle == DHW_TPM_NV_DIGEST_INDEX &&
            (img->slots[i].attrs & DHW_TPMA_NV_WRITTEN) != 0u &&
            img->slots[i].data_size == 32u) {
            memcpy(out, img->slots[i].data, 32u);
            return 1;
        }
    }
    memset(out, 0, 32u);
    return 0;
}

static uint32_t tpm_anchor_compute_crc(const TpmAnchorImage *anc) {
    return crc32c_bytes((const uint8_t *)anc, offsetof(TpmAnchorImage, crc32c));
}

int load_tpm_anchor_file(const char *path, TpmAnchorImage *out) {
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
    if (memcmp(tmp.magic, DHW_TPM_ANCHOR_MAGIC, 8) != 0 || tmp.version != 1u ||
        tmp.digest_written > 1u || tmp.crc_pad != 0u) return -1;
    if (tpm_anchor_compute_crc(&tmp) != tmp.crc32c) return -1;
    *out = tmp;
    return 0;
}

static int save_tpm_anchor_file(const char *path, const TpmNvImage *nv) {
    if (!path || !path[0]) return 0;
    TpmAnchorImage anc;
    memset(&anc, 0, sizeof anc);
    memcpy(anc.magic, DHW_TPM_ANCHOR_MAGIC, 8);
    anc.version = 1u;
    anc.anchor_nv_gen = nv->nv_gen;
    anc.anchor_wctr = tpm_nv_get_wctr(nv);
    anc.digest_written = (uint32_t)tpm_nv_get_digest(nv, anc.anchor_digest);
    anc.crc32c = tpm_anchor_compute_crc(&anc);
    return atomic_write_file(path, (const uint8_t *)&anc, sizeof anc);
}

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
    size_t hdr_extra = has_sess ? 9u : 0u;
    if (plen > DHW_TPM_CRB_DATA_BUF_SIZE - 10u - hdr_extra) {
        return tpm_build_err(rsp, DHW_TPM_RC_FAILURE);
    }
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
    wr_be16(out + p, 0u); p += 2;
    wr_be16(out + p, s->data_size); p += 2;
    return p;
}

static uint32_t tpm_exec_cmd(TpmCrbState *t, const uint8_t *cmd, uint32_t cmd_len, uint8_t *rsp) {
    if (cmd_len < 10u || cmd_len > DHW_TPM_CRB_DATA_BUF_SIZE) return tpm_build_err(rsp, DHW_TPM_RC_COMMAND_SIZE);
    uint16_t tag = be16(cmd);
    uint32_t wire_sz = be32(cmd + 2);
    uint32_t cc = be32(cmd + 6);
    if (wire_sz != cmd_len) return tpm_build_err(rsp, DHW_TPM_RC_COMMAND_SIZE);
    if (tag != DHW_TPM_ST_NO_SESSIONS && tag != DHW_TPM_ST_SESSIONS) return tpm_build_err(rsp, DHW_TPM_RC_VALUE);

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
    for (int i = 0; i < nhandles; ++i) { h[i] = be32(cmd + pos); pos += 4u; }

    int has_sess = (tag == DHW_TPM_ST_SESSIONS);
    uint8_t sess_attrs = 0u;
    if (has_sess) {
        if (pos + 4u > cmd_len) return tpm_build_err(rsp, DHW_TPM_RC_COMMAND_SIZE);
        uint32_t auth_sz = be32(cmd + pos); pos += 4u;
        if (auth_sz < 9u || auth_sz > cmd_len - pos) return tpm_build_err(rsp, DHW_TPM_RC_COMMAND_SIZE);
        size_t ap = pos;
        uint32_t auth_h = be32(cmd + ap); ap += 4u;
        uint16_t nlen = be16(cmd + ap); ap += 2u;
        if (nlen > 32u || (size_t)nlen + 3u > (pos + auth_sz) - ap) return tpm_build_err(rsp, DHW_TPM_RC_SIZE);
        ap += nlen;
        sess_attrs = cmd[ap++];
        uint16_t hlen = be16(cmd + ap); ap += 2u;
        if (auth_h != DHW_TPM_RS_PW || hlen != 0u || ap != pos + auth_sz) return tpm_build_err(rsp, DHW_TPM_RC_AUTH_FAIL);
        pos += auth_sz;
    }

    const uint8_t *params = cmd + pos;
    size_t plen = cmd_len - pos;
    if (cc != DHW_TPM_CC_STARTUP && !t->started) return tpm_build_err(rsp, DHW_TPM_RC_INITIALIZE);

    TpmNvImage work = t->nv;
    int mutated = 0;
    uint32_t rlen = 0u;

    switch (cc) {
    case DHW_TPM_CC_STARTUP: {
        if (has_sess) return tpm_build_err(rsp, DHW_TPM_RC_VALUE);
        if (plen != 2u) return tpm_build_err(rsp, DHW_TPM_RC_COMMAND_SIZE);
        uint16_t su = be16(params);
        if (su != DHW_TPM_SU_CLEAR && su != DHW_TPM_SU_STATE) return tpm_build_err(rsp, DHW_TPM_RC_VALUE);
        t->started = 1;
        return tpm_build_ok(rsp, has_sess, sess_attrs, NULL, 0u);
    }
    case DHW_TPM_CC_NV_READPUBLIC: {
        if (plen != 0u) return tpm_build_err(rsp, DHW_TPM_RC_COMMAND_SIZE);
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
        if (auth_len != 0u || p + 2u > plen) return tpm_build_err(rsp, DHW_TPM_RC_SIZE);
        uint16_t pub_len = be16(params + p); p += 2u;
        if (pub_len < 14u || pub_len > plen - p || p + pub_len != plen) return tpm_build_err(rsp, DHW_TPM_RC_SIZE);
        const uint8_t *pp = params + p;
        uint32_t nv_h = be32(pp);
        uint16_t nalg = be16(pp + 4);
        uint32_t attrs = be32(pp + 6);
        uint16_t pol_len = be16(pp + 10);
        if ((nv_h >> 24) != 0x01u || nalg != DHW_TPM_ALG_SHA256) return tpm_build_err(rsp, DHW_TPM_RC_VALUE);
        if (pol_len != 0u || 14u != pub_len) return tpm_build_err(rsp, DHW_TPM_RC_SIZE);
        uint16_t dsz = be16(pp + 12u);
        if (dsz == 0u || dsz > DHW_TPM_MAX_NV_DATA) return tpm_build_err(rsp, DHW_TPM_RC_SIZE);
        if ((attrs & DHW_TPMA_NV_NT_MASK) == DHW_TPMA_NV_NT_COUNTER && dsz != 8u) return tpm_build_err(rsp, DHW_TPM_RC_SIZE);
        if (tpm_find_nv(&work, nv_h)) return tpm_build_err(rsp, DHW_TPM_RC_NV_DEFINED);
        int slot = -1;
        for (int i = 0; i < DHW_TPM_MAX_NV; ++i) { if (!work.slots[i].used) { slot = i; break; } }
        if (slot < 0) return tpm_build_err(rsp, DHW_TPM_RC_MEMORY);
        TpmNvSlot *n = &work.slots[slot];
        memset(n, 0, sizeof *n);
        n->used = 1u; n->handle = nv_h; n->name_alg = nalg;
        n->attrs = attrs & ~(DHW_TPMA_NV_WRITTEN | DHW_TPMA_NV_WRITELOCKED);
        n->data_size = dsz;
        mutated = 1;
        rlen = tpm_build_ok(rsp, has_sess, sess_attrs, NULL, 0u);
        break;
    }
    case DHW_TPM_CC_NV_INCREMENT: {
        if (plen != 0u) return tpm_build_err(rsp, DHW_TPM_RC_COMMAND_SIZE);
        TpmNvSlot *n = tpm_find_nv(&work, h[1]);
        if (!n) return tpm_build_err(rsp, DHW_TPM_RC_HANDLE);
        if ((n->attrs & DHW_TPMA_NV_NT_MASK) != DHW_TPMA_NV_NT_COUNTER) return tpm_build_err(rsp, DHW_TPM_RC_VALUE);
        if (n->attrs & DHW_TPMA_NV_WRITELOCKED) return tpm_build_err(rsp, DHW_TPM_RC_NV_LOCKED);
        if (!has_sess || !(n->attrs & DHW_TPMA_NV_OWNERWRITE) || h[0] != DHW_TPM_RH_OWNER)
            return tpm_build_err(rsp, DHW_TPM_RC_NV_AUTHORIZATION);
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
        if (plen != 4u) return tpm_build_err(rsp, DHW_TPM_RC_COMMAND_SIZE);
        TpmNvSlot *n = tpm_find_nv(&work, h[1]);
        if (!n) return tpm_build_err(rsp, DHW_TPM_RC_HANDLE);
        if (!has_sess || !(n->attrs & DHW_TPMA_NV_OWNERREAD) || h[0] != DHW_TPM_RH_OWNER)
            return tpm_build_err(rsp, DHW_TPM_RC_NV_AUTHORIZATION);
        if (!(n->attrs & DHW_TPMA_NV_WRITTEN)) return tpm_build_err(rsp, DHW_TPM_RC_NV_UNINITIALIZED);
        uint16_t sz_r = be16(params), off = be16(params + 2);
        if ((uint32_t)off + (uint32_t)sz_r > n->data_size) return tpm_build_err(rsp, DHW_TPM_RC_NV_RANGE);
        uint8_t out[DHW_TPM_MAX_NV_DATA + 2];
        wr_be16(out, sz_r);
        if ((n->attrs & DHW_TPMA_NV_NT_MASK) == DHW_TPMA_NV_NT_COUNTER && sz_r == 8u && off == 0u)
            wr_be64(out + 2, n->counter_val);
        else
            memcpy(out + 2, n->data + off, sz_r);
        return tpm_build_ok(rsp, has_sess, sess_attrs, out, (size_t)sz_r + 2u);
    }
    case DHW_TPM_CC_NV_WRITE: {
        TpmNvSlot *n = tpm_find_nv(&work, h[1]);
        if (!n) return tpm_build_err(rsp, DHW_TPM_RC_HANDLE);
        if (n->attrs & DHW_TPMA_NV_WRITELOCKED) return tpm_build_err(rsp, DHW_TPM_RC_NV_LOCKED);
        if ((n->attrs & DHW_TPMA_NV_NT_MASK) == DHW_TPMA_NV_NT_COUNTER)
            return tpm_build_err(rsp, DHW_TPM_RC_NV_AUTHORIZATION);
        if (!has_sess || !(n->attrs & DHW_TPMA_NV_OWNERWRITE) || h[0] != DHW_TPM_RH_OWNER)
            return tpm_build_err(rsp, DHW_TPM_RC_NV_AUTHORIZATION);
        if (plen < 4u) return tpm_build_err(rsp, DHW_TPM_RC_COMMAND_SIZE);
        uint16_t dlen = be16(params);
        if ((size_t)dlen > plen - 4u || 4u + (size_t)dlen != plen) return tpm_build_err(rsp, DHW_TPM_RC_SIZE);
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
        if (work.nv_gen == UINT64_MAX) return tpm_build_err(rsp, DHW_TPM_RC_FAILURE);
        work.nv_gen++;
        if (save_tpm_nv_file(t->nv_path, &work) != 0) return tpm_build_err(rsp, DHW_TPM_RC_FAILURE);
        t->nv = work;
        if (t->anchor_path && save_tpm_anchor_file(t->anchor_path, &t->nv) != 0)
            return tpm_build_err(rsp, DHW_TPM_RC_FAILURE);
    }
    return rlen;
}

int handle_tpm_crb_mmio(TpmCrbState *t, uint64_t off, int is_write, uint32_t *val) {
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
            } else *val = 0u;
            return 0;
        case DHW_TPM_CRB_CTRL_REQ_0:
            if (is_write) {
                if (*val & 1u) { t->cmd_ready = 1u; t->tpm_idle = 0u; t->tpm_sts = 0u; }
                if (*val & 2u) { t->cmd_ready = 0u; t->tpm_idle = 1u; t->ctrl_start = 0u; memset(t->data_buf, 0, sizeof t->data_buf); }
            } else *val = t->cmd_ready ? 1u : 0u;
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
                            t->tpm_sts = 0u;
                            rlen = tpm_exec_cmd(t, t->data_buf, wire_len, rsp);
                        }
                    }
                    memset(t->data_buf, 0, sizeof t->data_buf);
                    if (rlen > sizeof t->data_buf) rlen = tpm_build_err(rsp, DHW_TPM_RC_FAILURE);
                    memcpy(t->data_buf, rsp, rlen);
                    t->ctrl_start = 0u;
                }
            } else *val = t->ctrl_start;
            return 0;
        case DHW_TPM_CRB_CTRL_CMD_SIZE: if (!is_write) *val = DHW_TPM_CRB_DATA_BUF_SIZE; return 0;
        case DHW_TPM_CRB_CTRL_CMD_LO:   if (!is_write) *val = (uint32_t)(DHW_TPM_CRB_BASE + DHW_TPM_CRB_DATA_BUF); return 0;
        case DHW_TPM_CRB_CTRL_CMD_HI:   if (!is_write) *val = 0u; return 0;
        case DHW_TPM_CRB_CTRL_RSP_SIZE: if (!is_write) *val = DHW_TPM_CRB_DATA_BUF_SIZE; return 0;
        case DHW_TPM_CRB_CTRL_RSP_ADDR: if (!is_write) *val = (uint32_t)(DHW_TPM_CRB_BASE + DHW_TPM_CRB_DATA_BUF); return 0;
        default: if (!is_write) *val = 0u; return 0;
        }
    }
    uint64_t boff = off - DHW_TPM_CRB_DATA_BUF;
    if (boff + 4u > DHW_TPM_CRB_DATA_BUF_SIZE) return -1;
    if (is_write) put_u32_le(t->data_buf + boff, *val);
    else *val = get_u32_le(t->data_buf + boff);
    return 0;
}
