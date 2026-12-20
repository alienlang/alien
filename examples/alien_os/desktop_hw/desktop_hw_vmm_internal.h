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
    const char *interactive_sock;
    const char *snap_dir;
    const char *input_script;
    int timeout_sec;
    int ptr_auth;
    int test_eintr_before_entry;
} VmmOpts;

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

/* ---- File & Dirfd POSIX Boundary Helpers (desktop_hw_vmm_tpm.c) ---- */
uint64_t now_ns(void);
int read_all_fd(int fd, uint8_t *buf, size_t n);
int write_all_fd(int fd, const uint8_t *buf, size_t n);
int atomic_write_file(const char *path, const uint8_t *buf, size_t n);
int64_t dhw_read_exact_file_nofollow(const char *path, uint8_t *buf, uint64_t exact_len);
int dhw_path_exists_lstat(const char *path);
int dhw_blk_open_dir(const char *dir);
int dhw_blk_load_at(int dirfd, const char *base, uint8_t *buf, uint64_t max_bytes);
int dhw_blk_flush_at(int dirfd, const char *base, const uint8_t *buf, uint64_t nbytes);
void dhw_close_fd(int fd);
int dhw_write_ppm_p6(const char *path, const char *hdr, uint64_t hlen,
                     const uint8_t *rgb, uint64_t rlen);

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
int64_t dhw_is_claim_ev(InteractiveState *is);
uint64_t dhw_is_get(const InteractiveState *is, int field);
void dhw_is_set(InteractiveState *is, int field, uint64_t val);
int dhw_snap_submit(InteractiveState *is, int have_scanout, uint32_t scanout_sak_gen,
                    const uint8_t *scanout_rgb, const char *name);
int dhw_snap_poll_done(InteractiveState *is, uint32_t *out_gen, char *out_name, uint64_t name_cap);
int dhw_snap_set_stall(InteractiveState *is, int kind, int ms);
int dhw_snap_is_active(InteractiveState *is);
void dhw_snap_unlink(InteractiveState *is, const char *name);

#endif /* DESKTOP_HW_VMM_INTERNAL_H */
