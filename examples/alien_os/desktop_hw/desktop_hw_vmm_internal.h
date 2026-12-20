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

/* Snapshot writer completion status codes. */
#define DHW_SNAP_ST_NONE    0
#define DHW_SNAP_ST_OK      1
#define DHW_SNAP_ST_EXISTS  2
#define DHW_SNAP_ST_ABORTED 3
#define DHW_SNAP_ST_IOERR   4

typedef struct {
    int snap_dir_fd;
    _Atomic uint32_t active_sak_gen;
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
} SnapState;

/* Non-variadic POSIX openat/stat shims (desktop_hw_vmm_tpm.c). */
int dhw_openat_nv(int dirfd, const char *path, int kind, int *err_out);
int dhw_fstat_info(int fd, uint64_t *size_out, int *err_out);
int dhw_lstat_exists(const char *path);

/* Interactive socket & off-loop SNAP pthread shims (desktop_hw_vmm_interactive_shim.c). */
int dhw_snap_init(SnapState *ss, const char *snap_dir);
void dhw_snap_cleanup(SnapState *ss);
int dhw_bind_unix_in_dir(int dfd, const char *base);
int dhw_accept_peercred(int lfd);
uint32_t dhw_sak_inc(SnapState *ss);
uint64_t dhw_snap_stat(const SnapState *ss, int field);
int dhw_snap_submit(SnapState *ss, uint32_t scanout_sak_gen,
                    const uint8_t *scanout_rgb, const char *name);
int dhw_snap_poll_done(SnapState *ss, uint32_t *out_gen, char *out_name, uint64_t name_cap);
int dhw_snap_set_stall(SnapState *ss, int kind, int ms);
int dhw_snap_is_active(SnapState *ss);

#endif /* DESKTOP_HW_VMM_INTERNAL_H */
