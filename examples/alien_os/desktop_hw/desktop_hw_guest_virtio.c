/* examples/alien_os/desktop_hw/desktop_hw_guest_virtio.c -- Ring-0 TPM 2.0 CRB & VirtIO-Blk MMIO transport
 * (wire marshaling, manifest SHA-256, anti-rollback & scenario orchestration live in freestanding Alien-S). */
#include "desktop_hw_guest_internal.h"

static uint8_t g_tpm_cmd[512] __attribute__((aligned(4)));
static uint8_t g_tpm_rsp[512] __attribute__((aligned(4)));
static int g_tpm_ready = 0;
static uint8_t g_blk_dma[DHW_BLK_SECTOR_SIZE] __attribute__((aligned(512)));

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
        uint32_t off = i * 4u, rem = cmd_len - off, w = 0u;
        memcpy(&w, cmd + off, (rem < 4u) ? rem : 4u);
        mmio_w32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_DATA_BUF + off, w);
    }
    mmio_w32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_CTRL_START_0, 1u);
    for (uint32_t spin = 0; spin < 1000000u; ++spin) {
        if ((mmio_r32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_CTRL_START_0) & 1u) == 0u) break;
    }
    if ((mmio_r32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_CTRL_START_0) & 1u) != 0u) return DHW_TPM_RC_FAILURE;

    for (uint32_t i = 0; i < 3u; ++i) {
        uint32_t w = mmio_r32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_DATA_BUF + i * 4u);
        memcpy(rsp + i * 4u, &w, 4u);
    }
    uint64_t info[2] = {0, 0};
    if (dhw_aln_tpm_rsp_hdr(rsp, 12u, (uint8_t *)info, sizeof info) != 0) return DHW_TPM_RC_FAILURE;
    uint32_t rlen = (uint32_t)info[0], rwords = (rlen + 3u) / 4u;
    for (uint32_t i = 3u; i < rwords; ++i) {
        uint32_t off = i * 4u, rem = rlen - off;
        uint32_t w = mmio_r32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_DATA_BUF + off);
        memcpy(rsp + off, &w, (rem < 4u) ? rem : 4u);
    }
    uint32_t sw = ((cmd_len > rlen ? cmd_len : rlen) + 3u) / 4u;
    for (uint32_t i = 0; i < sw; ++i) mmio_w32(DHW_TPM_CRB_BASE + DHW_TPM_CRB_DATA_BUF + i * 4u, 0u);
    *rlen_out = rlen;
    return (uint32_t)info[1];
}

uint32_t dhw_tpm_exec(int64_t kind_meta, uint32_t handle, const uint8_t *data, size_t dlen,
                      int parse_mode, uint8_t *out_buf) {
    static const uint8_t empty[1] = {0};
    int64_t clen = dhw_aln_tpm_build_cmd(g_tpm_cmd, sizeof(g_tpm_cmd), dlen ? data : empty,
                                         (uint64_t)dlen, kind_meta, (int64_t)handle);
    if (clen < 10) return DHW_TPM_RC_COMMAND_SIZE;
    uint32_t rlen = 0;
    uint32_t rc = tpm_crb_transact(g_tpm_cmd, (uint32_t)clen, g_tpm_rsp, &rlen);
    if (rc != DHW_TPM_RC_SUCCESS || parse_mode == 0) return rc;
    if (parse_mode == 1) {
        return (uint32_t)dhw_aln_tpm_parse_read_u64(g_tpm_rsp, sizeof(g_tpm_rsp), out_buf, 8u, (int64_t)rlen);
    }
    return (uint32_t)dhw_aln_tpm_parse_read(g_tpm_rsp, sizeof(g_tpm_rsp), out_buf, (uint64_t)dlen,
                                            (int64_t)rlen, (int64_t)dlen);
}

int dhw_blk_io(int op, uint32_t sector, uint8_t *buf512) {
    if (op == 2) {
        mmio_w32(DHW_BLK_MMIO_BASE + DHW_BLK_REG_CMD, DHW_BLK_CMD_FLUSH);
        return (mmio_r32(DHW_BLK_MMIO_BASE + DHW_BLK_REG_STATUS) == DHW_BLK_ST_OK) ? 0 : -1;
    }
    if (mmio_r32(DHW_BLK_MMIO_BASE + DHW_BLK_REG_CAPACITY) <= sector) return -1;
    if (op == 1) memcpy(g_blk_dma, buf512, DHW_BLK_SECTOR_SIZE);
    mmio_w32(DHW_BLK_MMIO_BASE + DHW_BLK_REG_SECTOR, sector);
    mmio_w32(DHW_BLK_MMIO_BASE + DHW_BLK_REG_BUF_GPA, (uint32_t)(uintptr_t)g_blk_dma);
    mmio_w32(DHW_BLK_MMIO_BASE + DHW_BLK_REG_CMD, (op == 0) ? DHW_BLK_CMD_READ : DHW_BLK_CMD_WRITE);
    if (mmio_r32(DHW_BLK_MMIO_BASE + DHW_BLK_REG_STATUS) != DHW_BLK_ST_OK) return -1;
    if (op == 0) memcpy(buf512, g_blk_dma, DHW_BLK_SECTOR_SIZE);
    return 0;
}
