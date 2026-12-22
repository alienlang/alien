/* tests/ml/fuzz/w3_path_guard_fuzz.c -- Thin C11 ABI + libFuzzer entry for w3_path_guard_fuzz.aln. */
#define main alien_runtime_main
#include "../../../ext/ml/alien_ml_rt.c"
#undef main
#include "../../../ext/ml/rt_path_guard.h"
#include <sys/types.h>

extern int aln_w3pg_init(void);
extern int aln_w3pg_fuzz_one(const uint8_t *data, int64_t size);

static RtState *g_st;
static RtPathRef g_ref;

int w3pg_uid(void) { return (int)getuid(); }
int w3pg_pid(void) { return (int)getpid(); }
int w3pg_path_max(void) { return PATH_MAX; }
int w3pg_name_max(void) { return NAME_MAX; }
int w3pg_max_roots(void) { return RT_PG_MAX_ROOTS; }
int w3pg_nsess(void) { return g_rt_pg_nsess; }
const char *w3pg_msg_policy(void) { return RT_PG_MSG_POLICY; }
const char *w3pg_msg_walk(void) { return RT_PG_MSG_WALK; }
const char *w3pg_msg_deny(void) { return RT_PG_MSG_DENY; }

int w3pg_mkdir(const char *p) { return (mkdir(p, 0700) == 0 || errno == EEXIST) ? 1 : 0; }
int w3pg_symlink(const char *tgt, const char *p) { unlink(p); return symlink(tgt, p) == 0 ? 1 : 0; }
int w3pg_mkfile(const char *p) {
    int fd = open(p, O_WRONLY | O_CREAT | O_TRUNC, 0600); if (fd < 0) return 0;
    (void)!write(fd, "x", 1); close(fd); return 1;
}
void w3pg_mkfifo(const char *p) { unlink(p); (void)mkfifo(p, 0600); }
int w3pg_realpath(const char *p, char *out) { return realpath(p, out) != NULL ? 1 : 0; }
int w3pg_is_symlink(const char *p) { struct stat sb; return (lstat(p, &sb) == 0 && S_ISLNK(sb.st_mode)) ? 1 : 0; }
int w3pg_count_fds(void) { int fd = open("/dev/null", O_RDONLY | O_CLOEXEC); if (fd >= 0) close(fd); return fd; }
int w3pg_readlink_fd(int fd, char *out, size_t cap) {
    char fdp[64]; snprintf(fdp, sizeof(fdp), "/proc/self/fd/%d", fd);
    ssize_t k = readlink(fdp, out, cap - 1); if (k < 0) return 0;
    out[k] = '\0'; return 1;
}

int w3pg_init_state(const char *sess, const char *cache) {
    g_st = (RtState *)calloc(1, sizeof(RtState)); if (!g_st) return 0;
    g_st->dir_fd = open(sess, O_RDONLY | O_DIRECTORY | O_CLOEXEC); if (g_st->dir_fd < 0) return 0;
    snprintf(g_st->session_dir, sizeof(g_st->session_dir), "%s", sess);
    snprintf(g_st->cache_dir, sizeof(g_st->cache_dir), "%s", cache);
    return 1;
}

int w3pg_resolve(const char *path, int for_write, int *out3, char *leaf_out, const char **code_out, const char **msg_out) {
    *code_out = NULL; *msg_out = NULL;
    bool ok = rt_pg_resolve(g_st, path, for_write != 0, &g_ref, code_out, msg_out);
    out3[0] = g_ref.dirfd; out3[1] = g_ref.unsafe ? 1 : 0; out3[2] = g_ref.in_session ? 1 : 0;
    if (ok) snprintf(leaf_out, NAME_MAX + 1, "%s", g_ref.leaf); else leaf_out[0] = '\0';
    return ok ? 1 : 0;
}
int w3pg_release(void) { rt_pg_release(&g_ref); return g_ref.dirfd; }
void w3pg_cleanup_session(void) { rt_pg_cleanup_session(g_st); }

int w3pg_try_commit(uint64_t seq) {
    char temp[NAME_MAX + 1];
    int fd = rt_pg_create_tmp(&g_ref, (unsigned long long)seq, temp, sizeof(temp));
    if (fd < 0) return 0;
    close(fd);
    const char *cmsg = NULL;
    if (rt_pg_commit_tmp(&g_ref, temp, &cmsg)) {
        struct stat sb;
        if (fstatat(g_ref.dirfd, g_ref.leaf, &sb, AT_SYMLINK_NOFOLLOW) != 0 || !S_ISREG(sb.st_mode)) return -1;
        if (!g_ref.in_session) (void)unlinkat(g_ref.dirfd, g_ref.leaf, 0);
        return 1;
    }
    if (faccessat(g_ref.dirfd, temp, F_OK, AT_SYMLINK_NOFOLLOW) == 0) return -2;
    return 0;
}

int LLVMFuzzerInitialize(int *argc, char ***argv) { (void)argc; (void)argv; if (aln_w3pg_init() != 0) abort(); return 0; }
int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) { if (size <= 65536 && aln_w3pg_fuzz_one(data, (int64_t)size) != 0) abort(); return 0; }
