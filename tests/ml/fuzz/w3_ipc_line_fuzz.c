/* tests/ml/fuzz/w3_ipc_line_fuzz.c -- Thin C11 ABI + libFuzzer entry for w3_ipc_line_fuzz.aln. */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <poll.h>
#include <pthread.h>
#include <sys/socket.h>

static void *w3_dlopen(const char *file, int flags);
#define dlopen w3_dlopen
#define main alien_runtime_main
#include "../../../ext/ml/alien_ml_rt.c"
#undef main
#undef dlopen
#include "../../../ext/ml/rt_safetensors.h"

extern int aln_w3ipc_init(const char *argv0);
extern int aln_w3ipc_fuzz_one(const uint8_t *data, int64_t size);

#ifndef ALIEN_ML_RT_FAST_IPC_H
typedef struct { int fd; int shm_fd; } RtFastConnection;
static inline void w3_wire_flush(void) {}
#else
static inline void w3_wire_flush(void) { rt_wire_flush(); }
#endif

static char g_mock_cuda[PATH_MAX], g_mock_cublas[PATH_MAX], g_sb[PATH_MAX], g_sess[PATH_MAX];
static int g_sv[2] = {-1, -1};
static pthread_mutex_t g_rx_mu = PTHREAD_MUTEX_INITIALIZER;
static char *g_rx;
static size_t g_rx_len, g_rx_cap;
static void (*g_mock_reset)(void);
static void *g_mock_keep;
static RtState *g_st_buf;
static RtFastConnection g_conn;

static void *w3_dlopen(const char *file, int flags) {
    if (file && ((g_mock_cuda[0] && strcmp(file, g_mock_cuda) == 0) ||
                 (g_mock_cublas[0] && strcmp(file, g_mock_cublas) == 0)))
        return dlopen(file, flags);
    return dlopen("/nonexistent/w3-ipc-fuzz-refuses-real-driver-libraries.so", flags);
}
static void rx_drain_locked(void) {
    for (;;) {
        char buf[65536]; ssize_t n = recv(g_sv[1], buf, sizeof(buf), MSG_DONTWAIT); if (n <= 0) return;
        if (g_rx_len + (size_t)n + 1 > g_rx_cap) {
            size_t nc = g_rx_cap ? g_rx_cap : 65536; while (nc < g_rx_len + (size_t)n + 1) nc *= 2;
            g_rx = (char *)realloc(g_rx, nc); if (!g_rx) abort(); g_rx_cap = nc;
        }
        memcpy(g_rx + g_rx_len, buf, (size_t)n); g_rx_len += (size_t)n; g_rx[g_rx_len] = '\0';
    }
}
static void *rx_thread(void *arg) {
    (void)arg;
    for (;;) {
        struct pollfd p = {.fd = g_sv[1], .events = POLLIN};
        if (poll(&p, 1, 1000) > 0) { pthread_mutex_lock(&g_rx_mu); rx_drain_locked(); pthread_mutex_unlock(&g_rx_mu); }
    }
    return NULL;
}
char *w3i_rx_take(size_t *len) {
    pthread_mutex_lock(&g_rx_mu); rx_drain_locked();
    char *out = g_rx ? g_rx : (char *)calloc(1, 1); *len = g_rx_len; g_rx = NULL; g_rx_len = g_rx_cap = 0;
    pthread_mutex_unlock(&g_rx_mu); return out;
}
int w3i_setup(const char *mc, const char *mb, const char *sb, const char *sess) {
    if (!realpath(mc, g_mock_cuda)) return 0;
    if (!mb || !mb[0] || !realpath(mb, g_mock_cublas)) g_mock_cublas[0] = '\0';
    snprintf(g_sb, sizeof(g_sb), "%s", sb); snprintf(g_sess, sizeof(g_sess), "%s", sess);
    setenv("ALIEN_ML_CUDA_LIB", g_mock_cuda, 1);
    if (g_mock_cublas[0]) setenv("ALIEN_ML_CUBLAS_LIB", g_mock_cublas, 1); else setenv("ALIEN_ML_NO_CUBLAS", "1", 1);
    g_mock_keep = dlopen(g_mock_cuda, RTLD_NOW); if (!g_mock_keep) return 0;
    g_mock_reset = (void (*)(void))dlsym(g_mock_keep, "w3_mock_reset");
    if (socketpair(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0, g_sv) != 0) return 0;
    pthread_t th; if (pthread_create(&th, NULL, rx_thread, NULL) != 0) return 0;
    return 1;
}
int w3i_session_open(void) {
    if (!g_st_buf && !(g_st_buf = (RtState *)malloc(sizeof(RtState)))) abort();
    memset(g_st_buf, 0, sizeof(RtState)); RtState *st = g_st_buf; st->dir_fd = -1; st->lock_fd = -1;
#ifdef ALIEN_ML_RT_CUDA_HARDENING_H
    rt_cuda_hardening_init(st);
#endif
    st->handle_seed = UINT64_C(0x5a17) & RT_HANDLE_GEN_MASK; char eb[256] = {0};
    if (!rt_cuda_init(st, true, 0, eb, sizeof(eb))) return 0;
    st->cu.is_mock = false;
    if (!rt_setup_cache_dir(st, eb, sizeof(eb))) return 0;
    if (mkdir(g_sess, 0700) != 0 && errno != EEXIST) return 0;
    st->dir_fd = open(g_sess, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC); if (st->dir_fd < 0) return 0;
    snprintf(st->session_dir, sizeof(st->session_dir), "%s", g_sess);
    if (snprintf(st->sock_path, sizeof(st->sock_path), "%s/rt.sock", g_sess) >= (int)sizeof(st->sock_path)) return 0;
    memset(&g_conn, 0, sizeof(g_conn)); g_conn.fd = g_sv[0]; g_conn.shm_fd = -1;
#ifdef ALIEN_ML_RT_FAST_IPC_H
    g_wire_conn = &g_conn;
#endif
    g_wire_st = st; return 1;
}
void w3i_session_close(void) {
    RtState *st = g_st_buf; (void)rt_cgraph_abort_capture(st); w3_wire_flush();
    rt_safetensors_teardown(st); rt_cleanup_all(st, -1, -1);
#ifdef ALIEN_ML_RT_FAST_IPC_H
    g_wire_conn = NULL;
#endif
    g_wire_st = NULL; if (g_mock_reset) g_mock_reset();
    size_t n; free(w3i_rx_take(&n));
}
int w3i_dispatch_line(char *line) {
    RtState *st = g_st_buf;
    if (memchr(line, '\r', strlen(line))) { send_err(g_sv[0], 0, 0, "ERR_PARSE", "CR not allowed"); w3_wire_flush(); return 1; }
#ifndef RT_STATE_HAS_SAFETENSORS
    char tmp[96]; snprintf(tmp, sizeof(tmp), "%.95s", line); char *sv = NULL;
    char *t0 = strtok_r(tmp, " \t", &sv), *t1 = t0 ? strtok_r(NULL, " \t", &sv) : NULL, *t2 = t1 ? strtok_r(NULL, " \t", &sv) : NULL;
    if (t0 && strcmp(t0, "V1") == 0 && t1 && t2 && strncmp(t2, "SAFETENSORS_", 12) == 0) {
        uint64_t rid = 0; if (!rt_parse_u64(t1, &rid)) { send_err(g_sv[0], 0, 0, "ERR_PARSE", "bad req_id"); w3_wire_flush(); return 1; }
        char *toks[72]; int nt = 0; char *sp = NULL;
        for (char *tk = strtok_r(line, " \t", &sp); tk && nt < 72; tk = strtok_r(NULL, " \t", &sp)) toks[nt++] = tk;
        static char pl[RT_ST_PAYLOAD]; char ec[64] = {0}, eb[256] = {0};
        int rc = rt_safetensors_try_dispatch(st, toks[2], toks, nt, pl, sizeof(pl), ec, eb, sizeof(eb));
        if (rc > 0) send_ok(g_sv[0], rid, pl);
        else if (rc < 0) send_err(g_sv[0], rid, 1, ec[0] ? ec : "ERR_INVALID_ARG", eb);
        w3_wire_flush(); return 1;
    }
#endif
    int alive = handle_line(st, g_sv[0], line) ? 1 : 0; w3_wire_flush(); return alive;
}
int w3i_poisoned(void) { return g_st_buf && g_st_buf->poisoned ? 1 : 0; }
int w3i_uid(void) { return (int)getuid(); }
int w3i_pid(void) { return (int)getpid(); }
int w3i_mkdir(const char *p) { return (mkdir(p, 0700) == 0 || errno == EEXIST) ? 1 : 0; }
int w3i_realpath(const char *p, char *o) { return realpath(p, o) != NULL ? 1 : 0; }
int w3i_has_prof(void) {
#ifdef ALIEN_ML_RT_CUDA_PROFILE_H
    return 1;
#else
    return 0;
#endif
}
char *w3i_final_prof(int kind, size_t *len_out) {
    *len_out = 0;
#ifdef ALIEN_ML_RT_CUDA_PROFILE_H
    RtState *st = g_st_buf; if (!st || !st->profile || st->cu.is_capturing) return NULL;
    if (kind == 0) { char *pl = NULL; if (!rt_prof_report(st, &pl) || !pl) return NULL; *len_out = strlen(pl); return pl; }
    char *buf = NULL; size_t bl = 0; FILE *f = open_memstream(&buf, &bl); if (!f) return NULL;
    rt_prof_trace(st, f); fclose(f); *len_out = bl; return buf;
#else
    (void)kind; return NULL;
#endif
}
void w3i_append_log(const char *path, const char *msg) {
    FILE *f = fopen(path, "a"); if (f) { fputs(msg, f); fclose(f); }
}
char *w3i_read_file(const char *path, size_t *len_out) {
    FILE *f = fopen(path, "rb"); if (!f) return NULL;
    char *doc = NULL; size_t dl = 0, dc = 0;
    for (;;) {
        if (dl + 65536 > dc) { dc = dc ? dc * 2 : 131072; doc = (char *)realloc(doc, dc); if (!doc) abort(); }
        size_t k = fread(doc + dl, 1, 65536, f); dl += k; if (k == 0) break;
    }
    fclose(f); *len_out = dl; return doc;
}
int LLVMFuzzerInitialize(int *argc, char ***argv) { (void)argc; if (aln_w3ipc_init((*argv)[0]) != 0) abort(); return 0; }
int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) { if (size <= 65536 && aln_w3ipc_fuzz_one(data, (int64_t)size) != 0) abort(); return 0; }
