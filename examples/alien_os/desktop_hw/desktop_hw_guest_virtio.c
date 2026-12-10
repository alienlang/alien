/* examples/alien_os/desktop_hw/desktop_hw_guest_virtio.c -- Ring-0 TPM 2.0 CRB, VirtIO-GPU/Input/Blk & P8 Barrier */
#include "desktop_hw_guest_internal.h"

/* ---- Ring-0 TPM 2.0 CRB Driver (0xFED40000) ---- */
static uint8_t g_tpm_cmd[512];
static uint8_t g_tpm_rsp[512];
static int g_tpm_ready = 0;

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

static uint16_t rd_be16(const uint8_t *p) {
    return (uint16_t)(((uint16_t)p[0] << 8) | p[1]);
}

static uint32_t rd_be32(const uint8_t *p) {
    return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) | ((uint32_t)p[2] << 8) | p[3];
}

static uint64_t rd_be64(const uint8_t *p) {
    return ((uint64_t)rd_be32(p) << 32) | (uint64_t)rd_be32(p + 4);
}

static int tpm_crb_prepare(void) {
    mmio_w32(DHW_TPM_CRB_BASE + DHW_TPM_LOC_CTRL_0, 1u);
    if ((mmio_r32(DHW_TPM_CRB_BASE + DHW_TPM_LOC_STATE_0) & 2u) == 0u) return -1;
    mmio_w32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_CTRL_REQ_0, 1u);
    if ((mmio_r32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_CTRL_STS_0) & 2u) != 0u) return -1;
    g_tpm_ready = 1;
    return 0;
}

static uint32_t tpm_crb_transact(const uint8_t *cmd, uint32_t cmd_len, uint8_t *rsp, uint32_t *rlen_out) {
    if (!g_tpm_ready && tpm_crb_prepare() != 0) return DHW_TPM_RC_LOCALITY;
    if (cmd_len < 10u || cmd_len > sizeof(g_tpm_cmd)) return DHW_TPM_RC_COMMAND_SIZE;

    uint32_t words = (cmd_len + 3u) / 4u;
    for (uint32_t i = 0; i < words; ++i) {
        uint32_t w = 0u;
        uint32_t off = i * 4u;
        for (uint32_t b = 0; b < 4u && off + b < cmd_len; ++b) {
            w |= ((uint32_t)cmd[off + b] << (b * 8u));
        }
        mmio_w32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_DATA_BUF + off, w);
    }

    mmio_w32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_CTRL_START_0, 1u);
    for (uint32_t spin = 0; spin < 1000000u; ++spin) {
        if ((mmio_r32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_CTRL_START_0) & 1u) == 0u) break;
    }
    if ((mmio_r32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_CTRL_START_0) & 1u) != 0u) return DHW_TPM_RC_FAILURE;

    uint8_t hdr[12];
    for (uint32_t i = 0; i < 3u; ++i) {
        uint32_t w = mmio_r32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_DATA_BUF + i * 4u);
        hdr[i * 4u + 0] = (uint8_t)(w & 0xFFu);
        hdr[i * 4u + 1] = (uint8_t)((w >> 8) & 0xFFu);
        hdr[i * 4u + 2] = (uint8_t)((w >> 16) & 0xFFu);
        hdr[i * 4u + 3] = (uint8_t)((w >> 24) & 0xFFu);
    }
    uint32_t rlen = rd_be32(hdr + 2);
    if (rlen < 10u || rlen > sizeof(g_tpm_rsp)) return DHW_TPM_RC_FAILURE;
    uint32_t first = (rlen < 12u) ? rlen : 12u;
    memcpy(rsp, hdr, first);
    uint32_t rwords = (rlen + 3u) / 4u;
    for (uint32_t i = 3u; i < rwords; ++i) {
        uint32_t w = mmio_r32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_DATA_BUF + i * 4u);
        uint32_t off = i * 4u;
        for (uint32_t b = 0; b < 4u && off + b < rlen; ++b) {
            rsp[off + b] = (uint8_t)((w >> (b * 8u)) & 0xFFu);
        }
    }
    uint32_t sw = ((cmd_len > rlen ? cmd_len : rlen) + 3u) / 4u;
    for (uint32_t i = 0; i < sw; ++i) mmio_w32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_DATA_BUF + i * 4u, 0u);
    *rlen_out = rlen;
    return rd_be32(rsp + 6);
}

static uint32_t tpm_append_pwap_auth(uint8_t *buf, uint32_t pos) {
    wr_be32(buf + pos, 9u); pos += 4u;
    wr_be32(buf + pos, DHW_TPM_RS_PW); pos += 4u;
    wr_be16(buf + pos, 0u); pos += 2u;
    buf[pos++] = 0u;
    wr_be16(buf + pos, 0u); pos += 2u;
    return pos;
}

uint32_t tpm_startup_clear(void) {
    uint32_t p = 10u;
    wr_be16(g_tpm_cmd + p, DHW_TPM_SU_CLEAR); p += 2u;
    wr_be16(g_tpm_cmd, DHW_TPM_ST_NO_SESSIONS);
    wr_be32(g_tpm_cmd + 2, p);
    wr_be32(g_tpm_cmd + 6, DHW_TPM_CC_STARTUP);
    uint32_t rlen = 0;
    return tpm_crb_transact(g_tpm_cmd, p, g_tpm_rsp, &rlen);
}

static uint32_t tpm_nv_read_public(uint32_t handle) {
    uint32_t p = 10u;
    wr_be32(g_tpm_cmd + p, handle); p += 4u;
    wr_be16(g_tpm_cmd, DHW_TPM_ST_NO_SESSIONS);
    wr_be32(g_tpm_cmd + 2, p);
    wr_be32(g_tpm_cmd + 6, DHW_TPM_CC_NV_READPUBLIC);
    uint32_t rlen = 0;
    return tpm_crb_transact(g_tpm_cmd, p, g_tpm_rsp, &rlen);
}

static uint32_t tpm_nv_define_space(uint32_t handle, uint32_t nt_attr, uint16_t data_size) {
    uint32_t p = 10u;
    wr_be32(g_tpm_cmd + p, DHW_TPM_RH_OWNER); p += 4u;
    p = tpm_append_pwap_auth(g_tpm_cmd, p);
    wr_be16(g_tpm_cmd + p, 0u); p += 2u;
    wr_be16(g_tpm_cmd + p, 14u); p += 2u;
    wr_be32(g_tpm_cmd + p, handle); p += 4u;
    wr_be16(g_tpm_cmd + p, DHW_TPM_ALG_SHA256); p += 2u;
    wr_be32(g_tpm_cmd + p, DHW_TPMA_NV_OWNERWRITE | DHW_TPMA_NV_OWNERREAD | nt_attr); p += 4u;
    wr_be16(g_tpm_cmd + p, 0u); p += 2u;
    wr_be16(g_tpm_cmd + p, data_size); p += 2u;
    wr_be16(g_tpm_cmd, DHW_TPM_ST_SESSIONS);
    wr_be32(g_tpm_cmd + 2, p);
    wr_be32(g_tpm_cmd + 6, DHW_TPM_CC_NV_DEFINE_SPACE);
    uint32_t rlen = 0;
    return tpm_crb_transact(g_tpm_cmd, p, g_tpm_rsp, &rlen);
}

uint32_t tpm_nv_increment(uint32_t handle) {
    uint32_t p = 10u;
    wr_be32(g_tpm_cmd + p, DHW_TPM_RH_OWNER); p += 4u;
    wr_be32(g_tpm_cmd + p, handle); p += 4u;
    p = tpm_append_pwap_auth(g_tpm_cmd, p);
    wr_be16(g_tpm_cmd, DHW_TPM_ST_SESSIONS);
    wr_be32(g_tpm_cmd + 2, p);
    wr_be32(g_tpm_cmd + 6, DHW_TPM_CC_NV_INCREMENT);
    uint32_t rlen = 0;
    return tpm_crb_transact(g_tpm_cmd, p, g_tpm_rsp, &rlen);
}

static uint32_t tpm_nv_read_bytes(uint32_t handle, uint8_t *out, uint16_t len) {
    uint32_t p = 10u;
    wr_be32(g_tpm_cmd + p, DHW_TPM_RH_OWNER); p += 4u;
    wr_be32(g_tpm_cmd + p, handle); p += 4u;
    p = tpm_append_pwap_auth(g_tpm_cmd, p);
    wr_be16(g_tpm_cmd + p, len); p += 2u;
    wr_be16(g_tpm_cmd + p, 0u); p += 2u;
    wr_be16(g_tpm_cmd, DHW_TPM_ST_SESSIONS);
    wr_be32(g_tpm_cmd + 2, p);
    wr_be32(g_tpm_cmd + 6, DHW_TPM_CC_NV_READ);
    uint32_t rlen = 0;
    uint32_t rc = tpm_crb_transact(g_tpm_cmd, p, g_tpm_rsp, &rlen);
    if (rc != DHW_TPM_RC_SUCCESS || rlen < (uint32_t)16u + (uint32_t)len) return rc ? rc : DHW_TPM_RC_FAILURE;
    if (rd_be16(g_tpm_rsp + 14) != len) return DHW_TPM_RC_SIZE;
    memcpy(out, g_tpm_rsp + 16, len);
    return DHW_TPM_RC_SUCCESS;
}

uint32_t tpm_nv_read_u64(uint32_t handle, uint64_t *val_out) {
    uint8_t buf[8];
    uint32_t rc = tpm_nv_read_bytes(handle, buf, 8u);
    if (rc != DHW_TPM_RC_SUCCESS) return rc;
    *val_out = rd_be64(buf);
    return DHW_TPM_RC_SUCCESS;
}

static uint32_t tpm_nv_write_bytes(uint32_t handle, const uint8_t *data, uint16_t len) {
    uint32_t p = 10u;
    wr_be32(g_tpm_cmd + p, DHW_TPM_RH_OWNER); p += 4u;
    wr_be32(g_tpm_cmd + p, handle); p += 4u;
    p = tpm_append_pwap_auth(g_tpm_cmd, p);
    wr_be16(g_tpm_cmd + p, len); p += 2u;
    memcpy(g_tpm_cmd + p, data, len); p += len;
    wr_be16(g_tpm_cmd + p, 0u); p += 2u;
    wr_be16(g_tpm_cmd, DHW_TPM_ST_SESSIONS);
    wr_be32(g_tpm_cmd + 2, p);
    wr_be32(g_tpm_cmd + 6, DHW_TPM_CC_NV_WRITE);
    uint32_t rlen = 0;
    return tpm_crb_transact(g_tpm_cmd, p, g_tpm_rsp, &rlen);
}

uint32_t tpm_nv_try_write_u64(uint32_t handle, uint64_t forged_val) {
    uint8_t buf[8];
    wr_be32(buf, (uint32_t)(forged_val >> 32));
    wr_be32(buf + 4, (uint32_t)(forged_val & 0xFFFFFFFFu));
    return tpm_nv_write_bytes(handle, buf, 8u);
}

int tpm_nv_ensure_wctr(uint64_t *val_out) {
    if (tpm_startup_clear() != DHW_TPM_RC_SUCCESS) return -1;
    uint32_t rp = tpm_nv_read_public(DHW_TPM_NV_WCTR_HANDLE);
    if (rp == DHW_TPM_RC_HANDLE_1) {
        if (tpm_nv_define_space(DHW_TPM_NV_WCTR_HANDLE, DHW_TPMA_NV_NT_COUNTER, 8u) != DHW_TPM_RC_SUCCESS) return -1;
        if (tpm_nv_increment(DHW_TPM_NV_WCTR_HANDLE) != DHW_TPM_RC_SUCCESS) return -1;
    } else if (rp != DHW_TPM_RC_SUCCESS) {
        return -1;
    }
    if (tpm_nv_read_u64(DHW_TPM_NV_WCTR_HANDLE, val_out) != DHW_TPM_RC_SUCCESS) return -1;
    return 0;
}

static int tpm_nv_ensure_digest_space(void) {
    uint32_t rp = tpm_nv_read_public(DHW_TPM_NV_DIGEST_INDEX);
    if (rp == DHW_TPM_RC_HANDLE_1) {
        if (tpm_nv_define_space(DHW_TPM_NV_DIGEST_INDEX, DHW_TPMA_NV_NT_ORDINARY, 32u) != DHW_TPM_RC_SUCCESS)
            return -1;
    } else if (rp != DHW_TPM_RC_SUCCESS) {
        return -1;
    }
    return 0;
}

/* ---- VirtIO-Input & VirtIO-GPU Helpers ---- */
int poll_input_event(uint32_t *type, uint32_t *code, uint32_t *val, uint32_t *time_ms) {
    uint32_t st = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_STATUS);
    if ((st & DHW_INP_ST_READY) == 0u) return 0;
    *type = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_TYPE);
    *code = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_CODE);
    *val = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_VAL);
    *time_ms = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_TIME_MS);
    mmio_w32(DHW_INP_MMIO_BASE + DHW_INP_REG_POP, 1u);
    return 1;
}

void gpu_commit(uint32_t tag) {
    if (!dhw_ring0_verify_live_strip()) {
        serial_puts("DESKTOP_HW_ERR strip_verify_failed_pre_flush\n");
        outw(DHW_SHUTDOWN_PORT, DHW_SHUTDOWN_VAL);
        for (;;) __asm__ volatile("hlt");
    }
    mmio_w32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_FLUSH_TAG, tag);
}

/* Execute live P8 lock fence gated by REAL compiled Alien Lock-DAG & P8 receipt-burn kernels. */
int execute_guest_lock_barrier(uint32_t *wctr_before_out, uint32_t *wctr_after_out,
                               uint32_t *rb_rejects_out, uint64_t *blanked_out,
                               uint64_t *tpm_before_out, uint64_t *tpm_after_out,
                               int *tpm_wr_rej_out) {
    /* 0. Validate strict ascending lock acquisition & P8 receipt burn via compiled Alien leaves! */
    int dag_ok = (dhw_aln_dag_acquire_ok(0, 0, 1) == 1 &&
                  dhw_aln_dag_acquire_ok(1, 0, 3) == 1 &&
                  dhw_aln_dag_acquire_ok(3, 0, 7) == 1 &&
                  dhw_aln_dag_acquire_ok(7, 0, 1) == 0);
    int64_t bargs[13] = {1, 1, 1, 1, 1, 1, 100, 5000, 1, 0, 0, 2, 2};
    int burn_ok = (dhw_aln_burn_allowed((const uint8_t *)bargs, sizeof(bargs)) == 1);

    /* 1. Real TPM 2.0 CRB monotonic NV counter advance & direct NV_Write rollback rejection. */
    uint64_t tw0 = 0, tw1 = 0;
    int tpm_ok = (dag_ok && burn_ok && tpm_nv_ensure_wctr(&tw0) == 0);
    int wr_rej = 0;
    if (tpm_ok) {
        uint32_t wrc = tpm_nv_try_write_u64(DHW_TPM_NV_WCTR_HANDLE, 0ull);
        wr_rej = (wrc == DHW_TPM_RC_NV_AUTHORIZATION);
        if (tpm_nv_increment(DHW_TPM_NV_WCTR_HANDLE) != DHW_TPM_RC_SUCCESS ||
            tpm_nv_read_u64(DHW_TPM_NV_WCTR_HANDLE, &tw1) != DHW_TPM_RC_SUCCESS ||
            tw1 != tw0 + 1ull) {
            tpm_ok = 0;
        }
    }
    *tpm_before_out = tw0;
    *tpm_after_out = tw1;
    *tpm_wr_rej_out = wr_rej;

    /* 2. Legacy FloorPort anti-rollback verification. */
    uint32_t w0 = mmio_r32(DHW_KS_MMIO_BASE + DHW_KS_REG_WCTR_CUR);
    *wctr_before_out = w0;
    mmio_w32(DHW_KS_MMIO_BASE + DHW_KS_REG_SEAL_WCTR, w0);
    uint32_t st_eq = mmio_r32(DHW_KS_MMIO_BASE + DHW_KS_REG_STATUS);
    mmio_w32(DHW_KS_MMIO_BASE + DHW_KS_REG_SEAL_WCTR, (w0 > 0u) ? (w0 - 1u) : 0u);
    uint32_t st_lt = mmio_r32(DHW_KS_MMIO_BASE + DHW_KS_REG_STATUS);
    mmio_w32(DHW_KS_MMIO_BASE + DHW_KS_REG_SEAL_WCTR, w0 + 1u);
    uint32_t st_ok = mmio_r32(DHW_KS_MMIO_BASE + DHW_KS_REG_STATUS);
    uint32_t w1 = mmio_r32(DHW_KS_MMIO_BASE + DHW_KS_REG_WCTR_CUR);
    uint32_t rb = mmio_r32(DHW_KS_MMIO_BASE + DHW_KS_REG_ROLLBACK_CNT);

    /* 3. Blank 100% of [0, 1280) x [40, 800) and latch LOCKED TCB strip. */
    uint64_t blanked = blank_app_region_100pct();
    draw_tcb_strip(1, "Secure: Unlock", "AlienOS Display for AlienOS Display", idle_slots, "12:01");
    mmio_w32(DHW_KS_MMIO_BASE + DHW_KS_REG_LOCK_ACK, w1);
    gpu_commit(DHW_TAG_LOCKED_C);

    *wctr_after_out = w1;
    *rb_rejects_out = rb;
    *blanked_out = blanked;

    return (tpm_ok && wr_rej &&
            st_eq == DHW_KS_ERR_ROLLBACK && st_lt == DHW_KS_ERR_ROLLBACK &&
            st_ok == DHW_KS_OK && w1 == w0 + 1u && rb >= 2u &&
            blanked == (uint64_t)DHW_APP_PIXELS && count_app_nonblack() == 0ull);
}

/* ---- Ring-0 VirtIO-Blk MMIO Driver & SHA-256 + TPM NV Epoch Persistence ---- */
static uint8_t g_blk_dma[DHW_BLK_SECTOR_SIZE] __attribute__((aligned(512)));
static uint8_t g_still_buf[DHW_BLK_STILL_BYTES];

static int blk_read_sector(uint32_t sector, uint8_t *out512) {
    if (mmio_r32(DHW_BLK_MMIO_BASE + DHW_BLK_REG_CAPACITY) <= sector) return -1;
    mmio_w32(DHW_BLK_MMIO_BASE + DHW_BLK_REG_SECTOR, sector);
    mmio_w32(DHW_BLK_MMIO_BASE + DHW_BLK_REG_BUF_GPA, (uint32_t)(uintptr_t)g_blk_dma);
    mmio_w32(DHW_BLK_MMIO_BASE + DHW_BLK_REG_CMD, DHW_BLK_CMD_READ);
    if (mmio_r32(DHW_BLK_MMIO_BASE + DHW_BLK_REG_STATUS) != DHW_BLK_ST_OK) return -1;
    memcpy(out512, g_blk_dma, DHW_BLK_SECTOR_SIZE);
    return 0;
}

static int blk_write_sector(uint32_t sector, const uint8_t *in512) {
    if (mmio_r32(DHW_BLK_MMIO_BASE + DHW_BLK_REG_CAPACITY) <= sector) return -1;
    memcpy(g_blk_dma, in512, DHW_BLK_SECTOR_SIZE);
    mmio_w32(DHW_BLK_MMIO_BASE + DHW_BLK_REG_SECTOR, sector);
    mmio_w32(DHW_BLK_MMIO_BASE + DHW_BLK_REG_BUF_GPA, (uint32_t)(uintptr_t)g_blk_dma);
    mmio_w32(DHW_BLK_MMIO_BASE + DHW_BLK_REG_CMD, DHW_BLK_CMD_WRITE);
    return (mmio_r32(DHW_BLK_MMIO_BASE + DHW_BLK_REG_STATUS) == DHW_BLK_ST_OK) ? 0 : -1;
}

static int blk_flush(void) {
    mmio_w32(DHW_BLK_MMIO_BASE + DHW_BLK_REG_CMD, DHW_BLK_CMD_FLUSH);
    return (mmio_r32(DHW_BLK_MMIO_BASE + DHW_BLK_REG_STATUS) == DHW_BLK_ST_OK) ? 0 : -1;
}

static void fill_deterministic_still(uint8_t *buf, size_t n) {
    for (size_t i = 0; i < n; ++i) {
        buf[i] = (uint8_t)(((i * 37u) + 0x5Au) ^ (i >> 3));
    }
}

static int ct_memeq(const uint8_t *a, const uint8_t *b, size_t n) {
    uint8_t diff = 0u;
    for (size_t i = 0; i < n; ++i) diff |= (uint8_t)(a[i] ^ b[i]);
    return diff == 0u;
}

int blk_write_persisted_still(uint64_t *nv_epoch_out, uint32_t *writes_out, uint32_t *flushes_out) {
    uint64_t tw0 = 0, tw1 = 0;
    if (tpm_nv_ensure_wctr(&tw0) != 0) return -1;
    if (tpm_nv_ensure_digest_space() != 0) return -1;

    uint64_t next_epoch = tw0 + 1ull;
    uint32_t slot = (uint32_t)(next_epoch & 1ull);
    uint32_t slot_base = slot * DHW_BLK_SLOT_SECTORS;

    fill_deterministic_still(g_still_buf, DHW_BLK_STILL_BYTES);

    DhwBlkManifest man;
    memset(&man, 0, sizeof man);
    man.magic = DHW_BLK_MANIFEST_MAGIC;
    man.version = DHW_BLK_MANIFEST_VER;
    man.nv_epoch = next_epoch;
    man.payload_len = DHW_BLK_STILL_BYTES;
    man.payload_sector = slot_base + 1u;
    static const char obj_label[] = "alienpic_still_01.raw";
    memcpy(man.obj_name, obj_label, sizeof(obj_label));
    sha256_bytes(g_still_buf, DHW_BLK_STILL_BYTES, man.payload_sha256);
    sha256_bytes((const uint8_t *)&man, offsetof(DhwBlkManifest, manifest_sha256), man.manifest_sha256);

    uint8_t sec_man[DHW_BLK_SECTOR_SIZE];
    memset(sec_man, 0, sizeof sec_man);
    memcpy(sec_man, &man, sizeof man);

    /* 1. Write new payload + manifest to the INACTIVE A/B slot and durably flush BEFORE touching TPM NV. */
    if (blk_write_sector(slot_base + 1u, g_still_buf) != 0 ||
        blk_write_sector(slot_base + 2u, g_still_buf + DHW_BLK_SECTOR_SIZE) != 0 ||
        blk_write_sector(slot_base, sec_man) != 0 ||
        blk_flush() != 0) {
        return -1;
    }

    /* 2. Commit manifest_sha256 to TPM NV 0x01400002 and advance monotonic counter (cur_epoch -> next_epoch). */
    uint8_t verify_dig[32];
    if (tpm_nv_write_bytes(DHW_TPM_NV_DIGEST_INDEX, man.manifest_sha256, 32u) != DHW_TPM_RC_SUCCESS ||
        tpm_nv_increment(DHW_TPM_NV_WCTR_HANDLE) != DHW_TPM_RC_SUCCESS ||
        tpm_nv_read_u64(DHW_TPM_NV_WCTR_HANDLE, &tw1) != DHW_TPM_RC_SUCCESS ||
        tw1 != next_epoch ||
        tpm_nv_read_bytes(DHW_TPM_NV_DIGEST_INDEX, verify_dig, 32u) != DHW_TPM_RC_SUCCESS ||
        !ct_memeq(verify_dig, man.manifest_sha256, 32u)) {
        return -1;
    }

    *nv_epoch_out = tw1;
    *writes_out = mmio_r32(DHW_BLK_MMIO_BASE + DHW_BLK_REG_WRITE_CNT);
    *flushes_out = mmio_r32(DHW_BLK_MMIO_BASE + DHW_BLK_REG_FLUSH_CNT);
    return 0;
}

static int blk_verify_slot(uint32_t slot, uint64_t tpm_wctr, const uint8_t tpm_digest[32],
                           DhwBlkManifest *man_out) {
    uint32_t slot_base = slot * DHW_BLK_SLOT_SECTORS;
    uint8_t sec_man[DHW_BLK_SECTOR_SIZE];
    if (blk_read_sector(slot_base, sec_man) != 0) return DHW_BLK_VFY_IO_ERR;

    DhwBlkManifest man;
    memcpy(&man, sec_man, sizeof man);
    *man_out = man;

    if (man.magic != DHW_BLK_MANIFEST_MAGIC || man.version != DHW_BLK_MANIFEST_VER ||
        man.payload_len != DHW_BLK_STILL_BYTES || man.payload_sector != slot_base + 1u) {
        return DHW_BLK_VFY_TAMPER;
    }

    uint8_t want_man_sha[32];
    sha256_bytes((const uint8_t *)&man, offsetof(DhwBlkManifest, manifest_sha256), want_man_sha);
    if (!ct_memeq(want_man_sha, man.manifest_sha256, 32u)) {
        return DHW_BLK_VFY_TAMPER;
    }

    /* Anti-rollback check against hardware TPM 2.0 CRB monotonic NV counter. */
    if (man.nv_epoch < tpm_wctr) return DHW_BLK_VFY_ROLLBACK;
    if (man.nv_epoch > tpm_wctr) return DHW_BLK_VFY_TAMPER;

    /* Cryptographic manifest digest binding against trusted TPM 2.0 CRB NV 0x01400002. */
    if (!ct_memeq(want_man_sha, tpm_digest, 32u)) {
        return DHW_BLK_VFY_DIGEST_MISMATCH;
    }

    uint8_t read_buf[DHW_BLK_STILL_BYTES];
    if (blk_read_sector(man.payload_sector, read_buf) != 0 ||
        blk_read_sector(man.payload_sector + 1u, read_buf + DHW_BLK_SECTOR_SIZE) != 0) {
        return DHW_BLK_VFY_IO_ERR;
    }

    uint8_t got_pay_sha[32];
    sha256_bytes(read_buf, DHW_BLK_STILL_BYTES, got_pay_sha);
    if (!ct_memeq(got_pay_sha, man.payload_sha256, 32u)) {
        return DHW_BLK_VFY_TAMPER;
    }

    uint8_t expect_buf[DHW_BLK_STILL_BYTES];
    fill_deterministic_still(expect_buf, DHW_BLK_STILL_BYTES);
    if (!ct_memeq(read_buf, expect_buf, DHW_BLK_STILL_BYTES)) {
        return DHW_BLK_VFY_TAMPER;
    }
    return DHW_BLK_VFY_OK;
}

int blk_verify_persisted_still(uint64_t *nv_epoch_out, uint64_t *tpm_epoch_out, uint32_t *payload_len_out) {
    uint64_t tpm_wctr = 0;
    uint8_t tpm_digest[32];
    if (tpm_startup_clear() != DHW_TPM_RC_SUCCESS ||
        tpm_nv_read_u64(DHW_TPM_NV_WCTR_HANDLE, &tpm_wctr) != DHW_TPM_RC_SUCCESS ||
        tpm_nv_read_bytes(DHW_TPM_NV_DIGEST_INDEX, tpm_digest, 32u) != DHW_TPM_RC_SUCCESS) {
        return DHW_BLK_VFY_IO_ERR;
    }
    *tpm_epoch_out = tpm_wctr;

    uint32_t primary = (uint32_t)(tpm_wctr & 1ull);
    DhwBlkManifest man;
    memset(&man, 0, sizeof man);
    int vrc = blk_verify_slot(primary, tpm_wctr, tpm_digest, &man);
    *nv_epoch_out = man.nv_epoch;
    *payload_len_out = man.payload_len;
    if (vrc == DHW_BLK_VFY_OK) return DHW_BLK_VFY_OK;

    /* If active slot is uninitialized (e.g. stale disk image replayed behind TPM counter),
     * inspect the alternate slot so a rolled-back image reports BLK_ROLLBACK with its epoch. */
    if (man.magic != DHW_BLK_MANIFEST_MAGIC) {
        DhwBlkManifest alt;
        memset(&alt, 0, sizeof alt);
        int arc = blk_verify_slot(primary ^ 1u, tpm_wctr, tpm_digest, &alt);
        if (arc == DHW_BLK_VFY_ROLLBACK) {
            *nv_epoch_out = alt.nv_epoch;
            *payload_len_out = alt.payload_len;
            return DHW_BLK_VFY_ROLLBACK;
        }
    }
    return vrc;
}
