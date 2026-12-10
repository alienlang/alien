/* examples/alien_os/desktop_hw/desktop_hw_vmm_internal.h -- Internal VMM declarations */
#ifndef DESKTOP_HW_VMM_INTERNAL_H
#define DESKTOP_HW_VMM_INTERNAL_H

#define _GNU_SOURCE
#include <stddef.h>
#include <stdint.h>

#include "desktop_hw_abi.h"

#define EXIT_NO_KVM 77
#define MAX_EVENTS 256
#define MAX_LOAD_SEGS 32

#define DHW_TPM_NV_MAGIC     "AOSTPMN1"
#define DHW_TPM_ANCHOR_MAGIC "AOSTPMA1"
#define DHW_TPM_MAX_NV       8
#define DHW_TPM_MAX_NV_DATA  128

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
    const char *blk_image_file;
    const char *scanout_ppm;
    const char *lock_ppm;
    const char *unlock_ppm;
    uint32_t scenario;
    uint32_t quiet_ms;
    uint32_t sealed_wctr;
    uint32_t blk_op;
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
    uint64_t last_strip_fnv;
    uint64_t last_full_fnv;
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
    const char *image_path;
    int dirfd;
    char base_name[256];
    uint8_t *disk_buf;
    uint32_t capacity;
    uint32_t cur_sector;
    uint32_t buf_gpa;
    uint32_t last_status;
    uint32_t read_cnt;
    uint32_t write_cnt;
    uint32_t flush_cnt;
    int dirty;
} BlkState;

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
    uint32_t digest_written;
    uint64_t anchor_nv_gen;
    uint64_t anchor_wctr;
    uint8_t anchor_digest[32];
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

/* ---- File I/O, Crypto & TPM 2.0 CRB (desktop_hw_vmm_tpm.c) ---- */
uint64_t now_ns(void);
int read_all_fd(int fd, uint8_t *buf, size_t n);
int write_all_fd(int fd, const uint8_t *buf, size_t n);
int atomic_write_file(const char *path, const uint8_t *buf, size_t n);
int load_floor_file(const char *path, uint32_t *wctr_out);
int save_floor_file(const char *path, uint32_t wctr);
void init_empty_tpm_nv(TpmNvImage *img);
int load_tpm_nv_file(const char *path, TpmNvImage *out);
uint64_t tpm_nv_get_wctr(const TpmNvImage *img);
int tpm_nv_get_digest(const TpmNvImage *img, uint8_t out[32]);
int load_tpm_anchor_file(const char *path, TpmAnchorImage *out);
int handle_tpm_crb_mmio(TpmCrbState *t, uint64_t off, int is_write, uint32_t *val);

/* ---- VirtIO-GPU, VirtIO-Input & FloorPort (desktop_hw_vmm_virtio.c) ---- */
int write_ppm_p6(const char *path, const uint8_t *rgb);
int handle_gpu_mmio(GpuState *gpu, uint8_t *ram, uint64_t off, int is_write,
                    uint32_t *val, uint32_t *vmm_clock_ms, uint64_t t0_ns);
int handle_inp_mmio(const VmmOpts *o, int *ev_idx, uint64_t off, int is_write,
                    uint32_t *val, uint32_t *vmm_clock_ms);
int handle_ks_mmio(KsState *ks, uint64_t off, int is_write, uint32_t *val);

/* ---- VirtIO-Blk MMIO Device (desktop_hw_vmm_blk.c) ---- */
int blk_init(BlkState *blk, const char *image_path);
void blk_cleanup(BlkState *blk);
int handle_blk_mmio(BlkState *blk, uint8_t *ram, uint64_t off, int is_write, uint32_t *val);

#endif /* DESKTOP_HW_VMM_INTERNAL_H */
