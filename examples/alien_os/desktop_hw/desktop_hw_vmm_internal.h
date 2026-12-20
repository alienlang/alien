/* examples/alien_os/desktop_hw/desktop_hw_vmm_internal.h -- Internal VMM declarations */
#ifndef DESKTOP_HW_VMM_INTERNAL_H
#define DESKTOP_HW_VMM_INTERNAL_H

#define _GNU_SOURCE
#include <pthread.h>
#include <stdatomic.h>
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
    uint32_t ev_seq;
    uint32_t ev_sak_gen;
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
    const char *interactive_sock;
    const char *snap_dir;
    const char *input_script;
    uint32_t scenario;
    uint32_t quiet_ms;
    uint32_t sealed_wctr;
    uint32_t blk_op;
    uint32_t interactive_flags;
    int timeout_sec;
    int require_floor;
    int require_tpm_nv;
    int tpm_nv_init;
    int ptr_auth;
    int test_eintr_before_entry;
    InpEvent events[MAX_EVENTS];
    int ev_count;
} VmmOpts;

typedef struct {
    uint64_t fb_gpa;
    uint32_t flushes;
    uint32_t dropped_flushes;
    uint32_t last_tag;
    uint32_t last_ev_seq;
    uint32_t staged_ev_seq;
    uint32_t flush_sak_gen;
    uint32_t lock_gen;
    uint32_t scanout_sak_gen;
    uint64_t last_strip_fnv;
    uint64_t last_full_fnv;
    int have_scanout;
    int have_lock;
    int have_unlock;
    int quiet_stdout;
    uint8_t *scanout_rgb;
    uint8_t *lock_rgb;
    uint8_t *unlock_rgb;
} GpuState;

/* Deterministic 1-shot SAK injection hooks for Wave V2-2 race tests. */
#define DHW_SAK_HOOK_NONE                0
#define DHW_SAK_HOOK_AFTER_CLAIM         1
#define DHW_SAK_HOOK_AFTER_FIELDS        2
#define DHW_SAK_HOOK_BEFORE_FLUSH        3
#define DHW_SAK_HOOK_BEFORE_ROUTE_COMMIT 4

/* Snapshot writer completion status codes. */
#define DHW_SNAP_ST_NONE    0
#define DHW_SNAP_ST_OK      1
#define DHW_SNAP_ST_EXISTS  2
#define DHW_SNAP_ST_ABORTED 3
#define DHW_SNAP_ST_IOERR   4

typedef struct {
    int enabled;
    int script_mode;
    int sock_dir_fd;
    int snap_dir_fd;
    int listen_fd;
    int client_fd;
    char sock_base[128];

    /* Polled 64-event interactive FIFO + atomic claimed_ev latch. */
    InpEvent fifo[DHW_INP_FIFO_CAP];
    uint32_t fifo_head;
    uint32_t fifo_len;
    InpEvent claimed_ev;
    int claimed_valid;
    uint32_t next_ev_seq;
    uint32_t route_commit_ok;
    uint32_t route_commit_drop;
    int ptr_auth;

    /* Lock-free monotonic SAK generation & 500 ms lock watchdog. */
    _Atomic uint32_t active_sak_gen;
    uint32_t lock_completed_gen;
    int lock_pending;
    uint64_t lock_deadline_ns;
    int watchdog_tripped;
    int quit_requested;
    int sak_hook;
    int timer_redraw_pending;
    uint32_t eintr_count;

    /* Off-loop snapshot writer thread (bounded single RAM slot). */
    pthread_t snap_thread;
    int snap_thread_started;
    pthread_mutex_t snap_mu;
    pthread_cond_t snap_cv;
    _Atomic int snap_stop;
    int snap_busy;
    int snap_done;
    int snap_result;
    uint32_t snap_job_sak_gen;
    uint64_t snap_seq;
    char snap_name[72];
    uint8_t *snap_rgb;
    int snap_stall_pre_linkat_ms;
    int snap_stall_post_load_ms;
    _Atomic uint32_t snap_post_load_hits;
} InteractiveState;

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
int handle_gpu_mmio(GpuState *gpu, InteractiveState *is, uint8_t *ram, uint64_t off, int is_write,
                    uint32_t *val, uint32_t *vmm_clock_ms, uint64_t t0_ns);
int handle_inp_mmio(const VmmOpts *o, InteractiveState *is, int *ev_idx, uint64_t off, int is_write,
                    uint32_t *val, uint32_t *vmm_clock_ms);
int handle_ks_mmio(KsState *ks, uint64_t off, int is_write, uint32_t *val);

/* ---- Interactive Socket, Safe Directory Custody & Off-Loop SNAP (desktop_hw_vmm_interactive_shim.c) ---- */
int validate_safe_dir(const char *path);
int interactive_init(InteractiveState *is, const VmmOpts *o);
void interactive_cleanup(InteractiveState *is);
void interactive_trigger_sak(InteractiveState *is);
int interactive_check_watchdog(InteractiveState *is);
int64_t dhw_read_reg_file_nofollow(const char *path, uint8_t *buf, uint64_t max_sz);
const char *dhw_last_io_err(void);
int dhw_send_reply(InteractiveState *is, const char *msg);
void dhw_sock_close_client(InteractiveState *is);
int dhw_sock_accept(InteractiveState *is);
int64_t dhw_sock_read(InteractiveState *is, uint8_t *buf, uint64_t cap);
int dhw_fifo_enqueue(InteractiveState *is, uint32_t type, uint32_t code, uint32_t val,
                     uint32_t time_ms, uint32_t *seq_out);
uint64_t dhw_is_get(const InteractiveState *is, int field);
void dhw_is_set(InteractiveState *is, int field, uint64_t val);
uint64_t dhw_gpu_get(const GpuState *gpu, int field);
int dhw_snap_submit(InteractiveState *is, const GpuState *gpu, const char *name);
int dhw_snap_poll_done(InteractiveState *is, uint32_t *out_gen, char *out_name, uint64_t name_cap);
int dhw_snap_set_stall(InteractiveState *is, int kind, int ms);
int dhw_snap_is_active(InteractiveState *is);
void dhw_snap_unlink(InteractiveState *is, const char *name);

/* ---- VirtIO-Blk MMIO Device (desktop_hw_vmm_blk.c) ---- */
int blk_init(BlkState *blk, const char *image_path);
void blk_cleanup(BlkState *blk);
int handle_blk_mmio(BlkState *blk, uint8_t *ram, uint64_t off, int is_write, uint32_t *val);

#endif /* DESKTOP_HW_VMM_INTERNAL_H */
