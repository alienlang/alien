/* examples/alien_os/desktop_hw/desktop_hw_vmm_tpm.c -- Atomic file I/O & thin TPM 2.0 CRB MMIO shim */
#include "desktop_hw_vmm_internal.h"

#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}

int read_all_fd(int fd, uint8_t *buf, size_t n) {
    for (size_t got = 0; got < n;) {
        ssize_t r = read(fd, buf + got, n - got);
        if (r < 0) { if (errno == EINTR) continue; return -1; }
        if (r == 0) return -1;
        got += (size_t)r;
    }
    return 0;
}

int write_all_fd(int fd, const uint8_t *buf, size_t n) {
    for (size_t put = 0; put < n;) {
        ssize_t w = write(fd, buf + put, n - put);
        if (w < 0) { if (errno == EINTR) continue; return -1; }
        put += (size_t)w;
    }
    return 0;
}

static int fsync_parent_dir(const char *path) {
    char dir[PATH_MAX];
    const char *slash = strrchr(path, '/');
    if (!slash) { dir[0] = '.'; dir[1] = '\0'; }
    else if (slash == path) { dir[0] = '/'; dir[1] = '\0'; }
    else {
        size_t dlen = (size_t)(slash - path);
        if (dlen >= sizeof dir) return -1;
        memcpy(dir, path, dlen);
        dir[dlen] = '\0';
    }
    int dfd = open(dir, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    if (dfd < 0) return -1;
    int frc = fsync(dfd), crc = close(dfd);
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
    if (wrc != 0 || frc != 0 || crc != 0 || rename(tmp, path) != 0) { (void)unlink(tmp); return -1; }
    return fsync_parent_dir(path);
}

int64_t dhw_read_exact_file_nofollow(const char *path, uint8_t *buf, uint64_t exact_len) {
    if (!path || !buf) return -1;
    int fd = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) return -1;
    struct stat st;
    int ok = (fstat(fd, &st) == 0 && S_ISREG(st.st_mode) && st.st_size >= 0 &&
              (uint64_t)st.st_size == exact_len && read_all_fd(fd, buf, (size_t)exact_len) == 0);
    close(fd);
    return ok ? 0 : -1;
}

int dhw_path_exists_lstat(const char *path) {
    struct stat st;
    return (path && lstat(path, &st) == 0) ? 1 : 0;
}

int handle_tpm_crb_mmio(TpmCrbState *t, uint64_t off, int is_write, uint32_t *val) {
    if (off >= DHW_TPM_CRB_SIZE || (off & 3u) != 0u) return -1;
    if (off < DHW_TPM_CRB_DATA_BUF) {
        switch (off) {
        case DHW_TPM_LOC_STATE_0:
            if (!is_write) *val = 0x81u | (t->loc_assigned ? 0x02u : 0u);
            return 0;
        case DHW_TPM_LOC_CTRL_0:
            if (is_write) { if (*val & 1u) t->loc_assigned = 1u; if (*val & 2u) t->loc_assigned = 0u; }
            else *val = 0u;
            return 0;
        case DHW_TPM_CRB_CTRL_REQ_0:
            if (is_write) {
                if (*val & 1u) { t->cmd_ready = 1u; t->tpm_idle = 0u; t->tpm_sts = 0u; }
                if (*val & 2u) { t->cmd_ready = 0u; t->tpm_idle = 1u; t->ctrl_start = 0u; t->cmd_pending = 0u; memset(t->data_buf, 0, sizeof t->data_buf); }
            } else *val = t->cmd_ready ? 1u : 0u;
            return 0;
        case DHW_TPM_CRB_CTRL_STS_0:
            if (!is_write) *val = (t->tpm_sts ? 1u : 0u) | (t->tpm_idle ? 2u : 0u);
            return 0;
        case DHW_TPM_CRB_CTRL_START_0:
            if (is_write) { if (*val & 1u) { t->cmd_pending = 1u; t->ctrl_start = 1u; } }
            else *val = t->ctrl_start;
            return 0;
        case DHW_TPM_CRB_CTRL_CMD_SIZE:
        case DHW_TPM_CRB_CTRL_RSP_SIZE: if (!is_write) *val = DHW_TPM_CRB_DATA_BUF_SIZE; return 0;
        case DHW_TPM_CRB_CTRL_CMD_LO:
        case DHW_TPM_CRB_CTRL_RSP_ADDR: if (!is_write) *val = (uint32_t)(DHW_TPM_CRB_BASE + DHW_TPM_CRB_DATA_BUF); return 0;
        default: if (!is_write) *val = 0u; return 0;
        }
    }
    uint64_t boff = off - DHW_TPM_CRB_DATA_BUF;
    if (boff + 4u > DHW_TPM_CRB_DATA_BUF_SIZE) return -1;
    if (is_write) memcpy(t->data_buf + boff, val, 4u);
    else memcpy(val, t->data_buf + boff, 4u);
    return 0;
}
