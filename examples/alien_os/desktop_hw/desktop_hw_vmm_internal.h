/* examples/alien_os/desktop_hw/desktop_hw_vmm_internal.h -- Internal VMM ABI boundary declarations */
#ifndef DESKTOP_HW_VMM_INTERNAL_H
#define DESKTOP_HW_VMM_INTERNAL_H

#define _GNU_SOURCE
#include <pthread.h>
#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>

#include "desktop_hw_abi.h"

/* Snapshot writer completion status codes. */
#define DHW_SNAP_ST_NONE    0
#define DHW_SNAP_ST_OK      1
#define DHW_SNAP_ST_EXISTS  2
#define DHW_SNAP_ST_ABORTED 3
#define DHW_SNAP_ST_IOERR   4

/* Shared main-thread <-> SNAP-pthread layout (atomic u64 slots accessed via Typed Alien-S atomics). */
typedef struct {
    _Atomic uint64_t active_sak_gen;      /* offset 0 */
    _Atomic uint64_t snap_post_load_hits; /* offset 8 */
    _Atomic uint64_t snap_stop;           /* offset 16 */
    uint64_t snap_seq;                    /* offset 24 */
    uint8_t *snap_rgb;                    /* offset 32 */
    int32_t snap_dir_fd;                  /* offset 40 */
    int32_t snap_thread_started;          /* offset 44 */
    int32_t snap_busy;                    /* offset 48 */
    int32_t snap_done;                    /* offset 52 */
    int32_t snap_result;                  /* offset 56 */
    uint32_t snap_job_sak_gen;            /* offset 60 */
    int32_t snap_stall_pre_linkat_ms;     /* offset 64 */
    int32_t snap_stall_post_load_ms;      /* offset 68 */
    char snap_name[72];                   /* offset 72 */
    pthread_t snap_thread;                /* offset 144 */
    pthread_mutex_t snap_mu;              /* offset 152 */
    pthread_cond_t snap_cv;               /* offset 192 */
} SnapState;

/* Non-variadic POSIX/KVM/pthread boundary shims called from Pure Alien VMM modules. */
int dhw_openat_nv(int dirfd, const char *path, int kind, int *err_out);
int dhw_fstat_info(int fd, uint64_t *size_out, int *err_out);
int dhw_lstat_exists(const char *path);
int dhw_ioctl_u64(int fd, uint64_t req, uint64_t arg);
int dhw_install_sigalrm_noop(const void *alrm_set);
int dhw_snap_spawn_thread(SnapState *ss);

#endif /* DESKTOP_HW_VMM_INTERNAL_H */
