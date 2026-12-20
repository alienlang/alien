/* CAPSTONE-VTPM-V1 thin OS persistence/eventfd/getrandom shim for kvm_unified.
 * PTP CRB MMIO register/data-buffer/take/finish state transitions live in Typed Alien-S leaves
 * (kvm_unified_vmm_leaves.aln); all 26 TPM 2.0 command handlers live in kvm_unified_tpm*.aln. */
#ifndef ALIENOS_VMM_TPM_H
#define ALIENOS_VMM_TPM_H

#include <sys/random.h>

extern i64 vmm_vtpm_mmio_ctrl(u8 *st, i64 st_len, u8 *dbuf, i64 dbuf_len, u8 *args, i64 args_len);
extern i64 vmm_vtpm_take_state(u8 *st, i64 st_len, u8 *req_buf, i64 req_len, u8 *dst, i64 dst_len);
extern i64 vmm_vtpm_finish_state(u8 *st, i64 st_len, u8 *dbuf, i64 dbuf_len, i64 worker_gen);

typedef struct {
    uint32_t loc_assigned, cmd_ready, tpm_sts, tpm_idle;
    uint32_t go_idle_req, worker_busy, inject_timeout, req_len;
    uint64_t reset_gen, req_gen;
} vtpm_crb_state_t;

_Static_assert(sizeof(vtpm_crb_state_t) == 48 && offsetof(vtpm_crb_state_t, loc_assigned) == 0 &&
               offsetof(vtpm_crb_state_t, cmd_ready) == 4 && offsetof(vtpm_crb_state_t, tpm_sts) == 8 &&
               offsetof(vtpm_crb_state_t, tpm_idle) == 12 && offsetof(vtpm_crb_state_t, go_idle_req) == 16 &&
               offsetof(vtpm_crb_state_t, worker_busy) == 20 && offsetof(vtpm_crb_state_t, inject_timeout) == 24 &&
               offsetof(vtpm_crb_state_t, req_len) == 28 && offsetof(vtpm_crb_state_t, reset_gen) == 32 &&
               offsetof(vtpm_crb_state_t, req_gen) == 40,
               "vtpm_crb_state_t layout must match kvm_unified_vmm_leaves.aln");

typedef struct {
    int present, fds[3]; /* 0=lock_fd, 1=dir_fd, 2=evt_fd */
    int inject_dirsync_fail, inject_stall_ms, dirsync_indeterminate;
    char *path, *tmp_path;
    pthread_mutex_t lock;
    vtpm_crb_state_t crb;
    uint32_t ctrl_start;
    int req_pending;
    u8 data_buf[TPM_CRB_DATA_BUFFER_SIZE], req_buf[TPM_CRB_DATA_BUFFER_SIZE];
} vtpm_dev_t;

static vtpm_dev_t g_vtpm;

int ku_getrandom(void *buf, uint64_t n) {
    u8 *out = (u8 *)buf;
    size_t off = 0;
    while (off < (size_t)n) {
        ssize_t r = getrandom(out + off, (size_t)n - off, 0);
        if (r > 0) off += (size_t)r;
        else if (r < 0 && errno == EINTR) continue;
        else return -1;
    }
    return 0;
}

void ku_vtpm_shutdown(void) {
    vtpm_dev_t *t = &g_vtpm;
    if (!t->present) return;
    pthread_mutex_destroy(&t->lock);
    for (int k = 0; k < 3; ++k) {
        if (t->fds[k] >= 0) close(t->fds[k]);
        t->fds[k] = -1;
    }
    free(t->path);
    free(t->tmp_path);
    t->path = t->tmp_path = NULL;
    t->present = 0;
}

int ku_vtpm_open(const char *path, const char *lock_path, const char *tmp_path, const char *dir_path,
                 int inj_timeout, int inj_dirsync, int inj_stall_ms) {
    vtpm_dev_t *t = &g_vtpm;
    memset(t, 0, sizeof *t);
    t->fds[0] = t->fds[1] = t->fds[2] = -1;
    t->crb.inject_timeout = (uint32_t)inj_timeout;
    t->inject_dirsync_fail = inj_dirsync;
    t->inject_stall_ms = inj_stall_ms;
    if (ku_open_dir_lock(lock_path, dir_path, &t->fds[0], &t->fds[1]) != 0) return -1;
    t->fds[2] = eventfd(0, EFD_NONBLOCK | EFD_CLOEXEC);
    t->path = strdup(path);
    t->tmp_path = strdup(tmp_path);
    pthread_mutex_init(&t->lock, NULL);
    t->crb.tpm_idle = 1u;
    t->present = 1;
    if (t->fds[2] < 0 || !t->path || !t->tmp_path) {
        ku_vtpm_shutdown();
        return -1;
    }
    return 0;
}

int ku_vtpm_load_raw(void **out_ptr, i64 *out_len) {
    if (!g_vtpm.present) return -1;
    int rc = ku_read_file_ex(g_vtpm.path, 1, 1048576, O_NOFOLLOW, out_ptr, out_len);
    return rc == 0 ? 0 : (rc == -1 && errno == ENOENT) ? 1 : -1;
}

int ku_vtpm_persist(const void *buf, uint64_t len) {
    vtpm_dev_t *t = &g_vtpm;
    if (!t->present || t->dirsync_indeterminate) return -2;
    int rc = ku_atomic_write_file(t->tmp_path, t->path, t->fds[1], buf, (size_t)len, t->inject_dirsync_fail);
    if (rc == -2) t->dirsync_indeterminate = 1;
    return rc;
}

int ku_vtpm_take_req(void *buf) {
    vtpm_dev_t *t = &g_vtpm;
    if (!t->present || !__atomic_load_n(&t->req_pending, __ATOMIC_ACQUIRE)) return 0;
    pthread_mutex_lock(&t->lock);
    if (!__atomic_load_n(&t->req_pending, __ATOMIC_ACQUIRE)) {
        pthread_mutex_unlock(&t->lock);
        return 0;
    }
    int32_t sms = (int32_t)t->inject_stall_ms;
    memcpy((u8 *)buf + 8, &sms, 4);
    int rlen = (int)vmm_vtpm_take_state((u8 *)&t->crb, sizeof t->crb, t->req_buf, sizeof t->req_buf, (u8 *)buf, 4096);
    __atomic_store_n(&t->req_pending, 0, __ATOMIC_RELEASE);
    pthread_mutex_unlock(&t->lock);
    return rlen;
}

void ku_vtpm_finish_req(uint64_t worker_gen, const void *buf, uint32_t rsp_len) {
    vtpm_dev_t *t = &g_vtpm;
    if (!t->present) return;
    if (rsp_len > sizeof t->data_buf) rsp_len = 0;
    pthread_mutex_lock(&t->lock);
    i64 act = vmm_vtpm_finish_state((u8 *)&t->crb, sizeof t->crb, t->data_buf, sizeof t->data_buf, (i64)worker_gen);
    if (act == 1 && rsp_len > 0) memcpy(t->data_buf, buf, rsp_len);
    if (act == 1 || act == 2) __atomic_store_n(&t->ctrl_start, 0u, __ATOMIC_RELEASE);
    pthread_mutex_unlock(&t->lock);
}

/* PTP CRB MMIO handler (0xd0005000..0xd0005FFF): lock-free CTRL_START read, leaf-driven CRB state. */
static int vtpm_mmio(vtpm_dev_t *t, uint64_t off, int is_write, u8 *data, uint32_t len) {
    if (!t->present || off >= G_TPM_CRB_SIZE) return -1;
    if (!is_write && off == TPM_CRB_CTRL_START_0 && len == 4u) {
        uint32_t val = __atomic_load_n(&t->ctrl_start, __ATOMIC_ACQUIRE);
        memcpy(data, &val, 4);
        return 0;
    }
    pthread_mutex_lock(&t->lock);
    uint32_t a[10] = {(uint32_t)off, len, (uint32_t)is_write,
                      __atomic_load_n(&t->ctrl_start, __ATOMIC_ACQUIRE),
                      (uint32_t)__atomic_load_n(&t->req_pending, __ATOMIC_ACQUIRE), 0, 0, 0, 0, 0};
    if (is_write && len <= 8u) memcpy(&a[8], data, len);
    i64 act = vmm_vtpm_mmio_ctrl((u8 *)&t->crb, sizeof t->crb, t->data_buf, sizeof t->data_buf, (u8 *)a, sizeof a);
    if (act & 1) __atomic_store_n(&t->ctrl_start, a[5], __ATOMIC_RELEASE);
    if (act & 4) memset(t->req_buf, 0, sizeof t->req_buf);
    if (act & 8) memcpy(t->req_buf, t->data_buf, t->crb.req_len);
    if (act & 2) __atomic_store_n(&t->req_pending, (int)a[6], __ATOMIC_RELEASE);
    if (!is_write && len <= 8u) {
        if (act & 32) memset(data, 0, len);
        else memcpy(data, &a[8], len);
    }
    pthread_mutex_unlock(&t->lock);
    if ((act & 16) && t->fds[2] >= 0) {
        uint64_t one = 1;
        ssize_t wr = write(t->fds[2], &one, sizeof one);
        (void)wr;
    }
    return 0;
}

#endif
