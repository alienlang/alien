/* CAPSTONE-VTPM-V1 thin C-ABI CRB MMIO transport and 3-barrier host persistence shim for kvm_unified.
 * All 26 TPM 2.0 command handlers, SHA-256/HMAC-SHA256 session verification, policy digest evaluation,
 * and AOSVTPM1 state serialization live in Pure Alien (kvm_unified_tpm{,_ops,_state}.aln). */
#ifndef ALIENOS_VMM_TPM_H
#define ALIENOS_VMM_TPM_H

#include <errno.h>
#include <fcntl.h>
#include <libgen.h>
#include <limits.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/eventfd.h>
#include <sys/file.h>
#include <sys/random.h>
#include <sys/stat.h>
#include <unistd.h>

#include "unified.h"

#define VTPM_ST_NO_SESSIONS 0x8001u
#define VTPM_RC_COMMAND_SIZE 0x00000142u
#define VTPM_RC_LOCALITY 0x00000907u

static inline uint32_t vtpm_be32(const uint8_t *p) {
    return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) | ((uint32_t)p[2] << 8) | p[3];
}
static inline void vtpm_wr16(uint8_t *p, uint16_t v) {
    p[0] = (uint8_t)(v >> 8);
    p[1] = (uint8_t)(v & 0xFFu);
}
static inline void vtpm_wr32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v >> 24);
    p[1] = (uint8_t)((v >> 16) & 0xFFu);
    p[2] = (uint8_t)((v >> 8) & 0xFFu);
    p[3] = (uint8_t)(v & 0xFFu);
}
static inline void vtpm_write_err_buf(uint8_t *rsp, uint32_t rc) {
    vtpm_wr16(rsp, VTPM_ST_NO_SESSIONS);
    vtpm_wr32(rsp + 2, 10u);
    vtpm_wr32(rsp + 6, rc);
}

typedef struct {
    int present;
    char path[PATH_MAX];
    char lock_path[PATH_MAX + 16];
    char tmp_path[PATH_MAX + 16];
    int lock_fd, dir_fd, evt_fd;
    int inject_timeout, inject_dirsync_fail, inject_stall_ms;
    int dirsync_indeterminate;
    pthread_mutex_t lock;
    int worker_busy;
    uint32_t loc_assigned, cmd_ready, tpm_sts, tpm_idle, ctrl_start, go_idle_req;
    uint64_t reset_gen;
    uint8_t data_buf[TPM_CRB_DATA_BUFFER_SIZE];
    int req_pending;
    uint64_t req_gen;
    uint32_t req_len;
    uint8_t req_buf[TPM_CRB_DATA_BUFFER_SIZE];
} vtpm_dev_t;

static vtpm_dev_t g_vtpm;

int ku_getrandom(void *buf, uint64_t n) {
    uint8_t *out = (uint8_t *)buf;
    size_t off = 0;
    while (off < (size_t)n) {
        ssize_t r = getrandom(out + off, (size_t)n - off, 0);
        if (r > 0) off += (size_t)r;
        else if (r < 0 && errno == EINTR) continue;
        else return -1;
    }
    return 0;
}

int ku_vtpm_open(const char *path, int inj_timeout, int inj_dirsync, int inj_stall_ms) {
    vtpm_dev_t *t = &g_vtpm;
    memset(t, 0, sizeof *t);
    t->lock_fd = t->dir_fd = t->evt_fd = -1;
    t->inject_timeout = inj_timeout;
    t->inject_dirsync_fail = inj_dirsync;
    t->inject_stall_ms = inj_stall_ms;
    if (!path || !path[0] || strlen(path) >= sizeof(t->path) - 16) return -1;
    snprintf(t->path, sizeof t->path, "%s", path);
    snprintf(t->lock_path, sizeof t->lock_path, "%s.lock", path);
    snprintf(t->tmp_path, sizeof t->tmp_path, "%s.tmp", path);

    char dir_copy[PATH_MAX];
    snprintf(dir_copy, sizeof dir_copy, "%s", path);
    char *d = dirname(dir_copy);
    t->lock_fd = open(t->lock_path, O_RDWR | O_CREAT | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (t->lock_fd < 0) return -1;
    if (flock(t->lock_fd, LOCK_EX | LOCK_NB) != 0) {
        close(t->lock_fd);
        t->lock_fd = -1;
        return -1;
    }
    t->dir_fd = open(d ? d : ".", O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    if (t->dir_fd < 0) {
        close(t->lock_fd);
        t->lock_fd = -1;
        return -1;
    }
    t->evt_fd = eventfd(0, EFD_NONBLOCK | EFD_CLOEXEC);
    if (t->evt_fd < 0) {
        close(t->dir_fd);
        close(t->lock_fd);
        t->dir_fd = t->lock_fd = -1;
        return -1;
    }
    pthread_mutex_init(&t->lock, NULL);
    t->tpm_idle = 1u;
    t->present = 1;
    return 0;
}

int ku_vtpm_load_raw(void **out_ptr, int64_t *out_len) {
    vtpm_dev_t *t = &g_vtpm;
    *out_ptr = NULL;
    *out_len = 0;
    if (!t->present) return -1;
    int fd = open(t->path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK | O_NOCTTY);
    if (fd < 0) return errno == ENOENT ? 1 : -1;
    struct stat st;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size <= 0 || st.st_size > 1048576) {
        close(fd);
        return -1;
    }
    size_t want = (size_t)st.st_size, done = 0;
    uint8_t *buf = malloc(want);
    while (buf && done < want) {
        ssize_t n = read(fd, buf + done, want - done);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) break;
        done += (size_t)n;
    }
    close(fd);
    if (!buf || done != want) {
        free(buf);
        return -1;
    }
    *out_ptr = buf;
    *out_len = (int64_t)want;
    return 0;
}

int ku_vtpm_persist(const void *buf, uint64_t len) {
    vtpm_dev_t *t = &g_vtpm;
    if (!t->present || t->dirsync_indeterminate) return -2;
    (void)unlink(t->tmp_path);
    int fd = open(t->tmp_path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (fd < 0) return -1;
    const uint8_t *p = (const uint8_t *)buf;
    size_t rem = (size_t)len;
    while (rem > 0) {
        ssize_t w = write(fd, p, rem);
        if (w < 0) {
            if (errno == EINTR) continue;
            close(fd);
            return -1;
        }
        p += (size_t)w;
        rem -= (size_t)w;
    }
    if (fsync(fd) != 0) {
        close(fd);
        return -1;
    }
    if (close(fd) != 0) return -1;
    if (rename(t->tmp_path, t->path) != 0) return -1;
    if (t->inject_dirsync_fail || fsync(t->dir_fd) != 0) {
        t->dirsync_indeterminate = 1;
        return -2;
    }
    return 0;
}

int ku_vtpm_take_req(void *buf, void *meta) {
    vtpm_dev_t *t = &g_vtpm;
    if (!t->present || !__atomic_load_n(&t->req_pending, __ATOMIC_ACQUIRE)) return 0;
    pthread_mutex_lock(&t->lock);
    if (!__atomic_load_n(&t->req_pending, __ATOMIC_ACQUIRE)) {
        pthread_mutex_unlock(&t->lock);
        return 0;
    }
    uint32_t rlen = t->req_len;
    uint64_t rgen = t->req_gen;
    int32_t sms = (int32_t)t->inject_stall_ms;
    memcpy(buf, t->req_buf, rlen);
    memset(t->req_buf, 0, sizeof t->req_buf);
    __atomic_store_n(&t->req_pending, 0, __ATOMIC_RELEASE);
    t->worker_busy = 1;
    pthread_mutex_unlock(&t->lock);
    memcpy(meta, &rgen, 8);
    memcpy((uint8_t *)meta + 8, &sms, 4);
    return (int)rlen;
}

void ku_vtpm_finish_req(uint64_t worker_gen, const void *buf, uint32_t rsp_len) {
    vtpm_dev_t *t = &g_vtpm;
    if (!t->present) return;
    if (rsp_len > sizeof t->data_buf) rsp_len = 0;
    pthread_mutex_lock(&t->lock);
    if (worker_gen == t->reset_gen && !t->go_idle_req) {
        memset(t->data_buf, 0, sizeof t->data_buf);
        if (rsp_len > 0) memcpy(t->data_buf, buf, rsp_len);
        __atomic_store_n(&t->ctrl_start, 0u, __ATOMIC_RELEASE);
    } else {
        if (worker_gen == t->reset_gen) {
            memset(t->data_buf, 0, sizeof t->data_buf);
            __atomic_store_n(&t->ctrl_start, 0u, __ATOMIC_RELEASE);
        }
        if (t->go_idle_req) {
            t->tpm_idle = 1u;
            t->cmd_ready = 0u;
            t->go_idle_req = 0u;
        }
    }
    t->worker_busy = 0;
    pthread_mutex_unlock(&t->lock);
}

void ku_vtpm_shutdown(void) {
    vtpm_dev_t *t = &g_vtpm;
    if (!t->present) return;
    pthread_mutex_destroy(&t->lock);
    if (t->evt_fd >= 0) close(t->evt_fd);
    if (t->dir_fd >= 0) close(t->dir_fd);
    if (t->lock_fd >= 0) close(t->lock_fd);
    t->evt_fd = t->dir_fd = t->lock_fd = -1;
    t->present = 0;
}

/* PTP CRB MMIO handler (0xd0005000..0xd0005FFF): lock-free CTRL_START read, non-blocking goIdle. */
static int vtpm_mmio(vtpm_dev_t *t, uint64_t off, int is_write, uint8_t *data, uint32_t len) {
    if (!t->present || off >= G_TPM_CRB_SIZE) return -1;
    if (!is_write && off == TPM_CRB_CTRL_START_0 && len == 4u) {
        uint32_t val = __atomic_load_n(&t->ctrl_start, __ATOMIC_ACQUIRE);
        memcpy(data, &val, 4);
        return 0;
    }
    pthread_mutex_lock(&t->lock);
    if (off < TPM_CRB_DATA_BUFFER_0) {
        if (len != 4u || (off & 3u) != 0) {
            t->tpm_sts = 1u;
            if (!is_write) memset(data, 0, len);
            pthread_mutex_unlock(&t->lock);
            return 0;
        }
        uint32_t val = 0;
        if (is_write) memcpy(&val, data, 4);
        int wake = 0;
        switch (off) {
        case TPM_LOC_STATE_0:
            if (!is_write) val = 0x81u | (t->loc_assigned ? 0x02u : 0u);
            break;
        case TPM_LOC_CTRL_0:
            if (is_write) {
                if (val & 1u) t->loc_assigned = 1u;
                if (val & 2u) t->loc_assigned = 0u;
            }
            break;
        case TPM_CRB_CTRL_REQ_0:
            if (is_write) {
                if ((val & 1u) && !t->worker_busy && !__atomic_load_n(&t->req_pending, __ATOMIC_ACQUIRE)) {
                    t->cmd_ready = 1u;
                    t->tpm_idle = 0u;
                    t->tpm_sts = 0u;
                    t->go_idle_req = 0u;
                }
                if (val & 2u) {
                    t->reset_gen++;
                    t->go_idle_req = 1u;
                    t->cmd_ready = 0u;
                    memset(t->data_buf, 0, sizeof t->data_buf);
                    __atomic_store_n(&t->ctrl_start, 0u, __ATOMIC_RELEASE);
                    if (!t->worker_busy) {
                        __atomic_store_n(&t->req_pending, 0, __ATOMIC_RELEASE);
                        memset(t->req_buf, 0, sizeof t->req_buf);
                        t->tpm_idle = 1u;
                        t->go_idle_req = 0u;
                    } else {
                        wake = 1;
                    }
                }
            } else {
                val = (t->cmd_ready ? 1u : 0u) | (t->go_idle_req ? 2u : 0u);
            }
            break;
        case TPM_CRB_CTRL_STS_0:
            if (!is_write) val = (t->tpm_sts ? 1u : 0u) | (t->tpm_idle ? 2u : 0u);
            break;
        case TPM_CRB_CTRL_START_0:
            if (is_write) {
                if (val & 1u) {
                    if (t->worker_busy || __atomic_load_n(&t->req_pending, __ATOMIC_ACQUIRE)) {
                        t->tpm_sts = 1u;
                    } else if (!t->loc_assigned || !t->cmd_ready) {
                        t->tpm_sts = 1u;
                        memset(t->data_buf, 0, sizeof t->data_buf);
                        vtpm_write_err_buf(t->data_buf, VTPM_RC_LOCALITY);
                        __atomic_store_n(&t->ctrl_start, 0u, __ATOMIC_RELEASE);
                    } else {
                        uint32_t wire_len = vtpm_be32(t->data_buf + 2);
                        if (wire_len < 10u || wire_len > TPM_CRB_DATA_BUFFER_SIZE) {
                            t->tpm_sts = 1u;
                            memset(t->data_buf, 0, sizeof t->data_buf);
                            vtpm_write_err_buf(t->data_buf, VTPM_RC_COMMAND_SIZE);
                            __atomic_store_n(&t->ctrl_start, 0u, __ATOMIC_RELEASE);
                        } else if (t->inject_timeout) {
                            __atomic_store_n(&t->ctrl_start, 1u, __ATOMIC_RELEASE);
                        } else {
                            __atomic_store_n(&t->ctrl_start, 1u, __ATOMIC_RELEASE);
                            t->req_len = wire_len;
                            t->req_gen = t->reset_gen;
                            memcpy(t->req_buf, t->data_buf, wire_len);
                            __atomic_store_n(&t->req_pending, 1, __ATOMIC_RELEASE);
                            wake = 1;
                        }
                    }
                }
            } else {
                val = __atomic_load_n(&t->ctrl_start, __ATOMIC_ACQUIRE);
            }
            break;
        case TPM_CRB_CTRL_CMD_SIZE_0:
        case TPM_CRB_CTRL_RSP_SIZE_0:
            if (!is_write) val = TPM_CRB_DATA_BUFFER_SIZE;
            break;
        case TPM_CRB_CTRL_CMD_LADDR_0:
        case TPM_CRB_CTRL_RSP_ADDR_0:
            if (!is_write) val = (uint32_t)(G_TPM_CRB_MMIO + TPM_CRB_DATA_BUFFER_0);
            break;
        default:
            if (!is_write) val = 0u;
            break;
        }
        if (!is_write) memcpy(data, &val, 4);
        pthread_mutex_unlock(&t->lock);
        if (wake && t->evt_fd >= 0) {
            uint64_t one = 1;
            ssize_t wr = write(t->evt_fd, &one, sizeof one);
            (void)wr;
        }
        return 0;
    }

    uint64_t boff = off - TPM_CRB_DATA_BUFFER_0;
    int ok4 = (len == 4u && (boff & 3u) == 0 && boff + 4u <= TPM_CRB_DATA_BUFFER_SIZE);
    int ok8 = (len == 8u && (boff & 7u) == 0 && boff + 8u <= TPM_CRB_DATA_BUFFER_SIZE);
    if (!ok4 && !ok8) {
        t->tpm_sts = 1u;
        if (!is_write) memset(data, 0, len);
        pthread_mutex_unlock(&t->lock);
        return 0;
    }
    if (is_write) memcpy(t->data_buf + boff, data, len);
    else memcpy(data, t->data_buf + boff, len);
    pthread_mutex_unlock(&t->lock);
    return 0;
}

#endif
