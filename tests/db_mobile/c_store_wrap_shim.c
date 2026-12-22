/* Thin link-time --wrap={fstatat,readdir,pread} interposer shim for c_store_wrap_suite.aln. */
#define _POSIX_C_SOURCE 200809L
#include <dirent.h>
#include <errno.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

extern int __real_fstatat(int dirfd, const char *pathname, struct stat *statbuf, int flags);
extern struct dirent *__real_readdir(DIR *dirp);
extern ssize_t __real_pread(int fd, void *buf, size_t count, off_t offset);

int __wrap_fstatat(int dirfd, const char *pathname, struct stat *statbuf, int flags);
struct dirent *__wrap_readdir(DIR *dirp);
ssize_t __wrap_pread(int fd, void *buf, size_t count, off_t offset);

static char g_fstatat_target[128];
static int g_fstatat_active = 0, g_fstatat_errno = 0, g_fstatat_once = 0, g_fstatat_hits = 0, g_fstatat_max_hits = 0;

void adm_wrap_set_fstatat(const char *tgt, int err_kind, int once, int max_hits) {
    if (tgt != NULL && tgt[0] != '\0') {
        size_t n = strlen(tgt); if (n >= sizeof(g_fstatat_target)) n = sizeof(g_fstatat_target) - 1u;
        memcpy(g_fstatat_target, tgt, n); g_fstatat_target[n] = '\0'; g_fstatat_active = 1;
    } else { g_fstatat_target[0] = '\0'; g_fstatat_active = 0; }
    g_fstatat_errno = (err_kind == 1) ? ENOENT : EIO;
    g_fstatat_once = once; g_fstatat_hits = 0; g_fstatat_max_hits = max_hits;
}
int adm_wrap_fstatat_hits(void) { return g_fstatat_hits; }
void adm_wrap_fstatat_reset_hits(void) { g_fstatat_hits = 0; }

int __wrap_fstatat(int dirfd, const char *pathname, struct stat *statbuf, int flags) {
    if (g_fstatat_active && pathname != NULL && strcmp(pathname, g_fstatat_target) == 0) {
        g_fstatat_hits++;
        if (g_fstatat_max_hits > 0 && g_fstatat_hits > g_fstatat_max_hits) { errno = EIO; return -1; }
        int err = g_fstatat_errno;
        if (g_fstatat_once) { g_fstatat_active = 0; g_fstatat_once = 0; }
        errno = err; return -1;
    }
    return __real_fstatat(dirfd, pathname, statbuf, flags);
}

typedef union { struct dirent de; char raw[sizeof(struct dirent) + 2048u]; } FakeDirentBuf;
static FakeDirentBuf g_fake_dirent;
static char g_readdir_trigger[128];
static size_t g_readdir_long_len = 0u;
static int g_readdir_hits = 0;

void adm_wrap_set_readdir(const char *trig, size_t long_len) {
    if (trig != NULL && trig[0] != '\0') {
        size_t n = strlen(trig); if (n >= sizeof(g_readdir_trigger)) n = sizeof(g_readdir_trigger) - 1u;
        memcpy(g_readdir_trigger, trig, n); g_readdir_trigger[n] = '\0';
    } else { g_readdir_trigger[0] = '\0'; }
    g_readdir_long_len = long_len; g_readdir_hits = 0;
}
int adm_wrap_readdir_hits(void) { return g_readdir_hits; }

struct dirent *__wrap_readdir(DIR *dirp) {
    struct dirent *de = __real_readdir(dirp);
    if (de != NULL && g_readdir_trigger[0] != '\0' && g_readdir_long_len > 0u &&
        g_readdir_long_len <= 1024u && strcmp(de->d_name, g_readdir_trigger) == 0) {
        g_readdir_hits++;
        memset(g_fake_dirent.raw, 0, sizeof(g_fake_dirent.raw));
        size_t hdr_sz = offsetof(struct dirent, d_name);
        memcpy(g_fake_dirent.raw, de, hdr_sz);
        memset(g_fake_dirent.raw + hdr_sz, 'L', g_readdir_long_len);
        g_fake_dirent.raw[hdr_sz + g_readdir_long_len] = '\0';
        return &g_fake_dirent.de;
    }
    return de;
}

static size_t g_pread_max_chunk = 0u;
static int g_pread_short_hits = 0;
void adm_wrap_set_pread(size_t max_chunk) { g_pread_max_chunk = max_chunk; g_pread_short_hits = 0; }
int adm_wrap_pread_hits(void) { return g_pread_short_hits; }

ssize_t __wrap_pread(int fd, void *buf, size_t count, off_t offset) {
    if (g_pread_max_chunk > 0u && count > g_pread_max_chunk) {
        ssize_t n = __real_pread(fd, buf, g_pread_max_chunk, offset);
        if (n > 0) g_pread_short_hits++;
        return n;
    }
    return __real_pread(fd, buf, count, offset);
}
