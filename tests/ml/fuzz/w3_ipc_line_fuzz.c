/* tests/ml/fuzz/w3_ipc_line_fuzz.c -- C ABI of the daemon's static functions and private structs for w3_ipc_line_fuzz.aln and the
 * other Alien fuzz harnesses (w3_num_parse_fuzz, w3_path_guard_fuzz, w5h_stream_tag_fuzz). It is compiled once and linked into
 * each of them. Inputs, oracles and libFuzzer entry points are in the .aln files; the assertions pin the layouts that those read
 * and write. */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <poll.h>
#include <sys/stat.h>
static void *w3_dlopen(const char *file, int flags);
#define dlopen w3_dlopen
#define main alien_runtime_main
#include "../../../ext/ml/alien_ml_rt.c"
#undef main
#undef dlopen

_Static_assert(DT_I32 == 2 && DT_U32 == 3 && DT_I64 == 4 && DT_U64 == 5 && DT_BOOL == 6 && DT_U8 == 9, "RtDtype");
_Static_assert(sizeof(AlienArg) == 32 && offsetof(AlienArg, val) == 24, "AlienArg");
_Static_assert(sizeof(RtStWriterRec) == 88 && offsetof(RtStWriterRec, rank) == 12 && offsetof(RtStWriterRec, shape) == 16 && RT_ST_MAX_NAME == 4096, "spec");
_Static_assert(offsetof(RtPathRef, dirfd) == 0 && offsetof(RtPathRef, leaf) == 4 && offsetof(RtPathRef, unsafe) == 260 &&
               offsetof(RtPathRef, in_session) == 261 && sizeof(RtPathRef) == 272, "RtPathRef");
_Static_assert(PATH_MAX == 4096 && NAME_MAX == 255 && RT_PG_MAX_ROOTS == 16, "path limits");
_Static_assert(sizeof(pthread_mutex_t) <= 64 && sizeof(pthread_t) == 8 && sizeof(struct pollfd) == 8 && offsetof(struct pollfd, events) == 4 &&
               sizeof(struct statx) <= 256 && offsetof(struct statx, stx_mode) == 28, "OS structs");
_Static_assert(AF_UNIX == 1 && (SOCK_STREAM | SOCK_CLOEXEC) == 524289 && MSG_DONTWAIT == 64 && POLLIN == 1 && MFD_CLOEXEC == 1 && RTLD_NOW == 2 &&
               SEEK_SET == 0 && SEEK_CUR == 1 && EINTR == 4 && EAGAIN == 11, "socket and memfd constants");
_Static_assert((O_RDONLY | O_CLOEXEC) == 524288 && (O_WRONLY | O_CREAT | O_TRUNC) == 577 && (O_WRONLY | O_CREAT | O_APPEND) == 1089 && AT_FDCWD == -100 &&
               AT_SYMLINK_NOFOLLOW == 256 && STATX_TYPE == 1 && S_IFMT == 61440 && S_IFLNK == 40960 && S_IFREG == 32768, "file constants");

/* The runtime may load only the mock libraries that the harness put in the environment, never a real driver. */
static void *w3_dlopen(const char *file, int flags) {
    const char *cuda = getenv("ALIEN_ML_CUDA_LIB"), *blas = getenv("ALIEN_ML_CUBLAS_LIB");
    bool mock = file && ((cuda && strcmp(file, cuda) == 0) || (blas && strcmp(file, blas) == 0));
    return dlopen(mock ? file : "/nonexistent/w3-fuzz-refuses-real-driver-libraries.so", flags);
}

static RtState g_state, *const g_st = &g_state;
void *w3_words(void) { static uint64_t words[4]; return words; }
void w3_reset(void) { memset(g_st, 0, sizeof(*g_st)); g_st->dir_fd = g_st->lock_fd = -1; }
int w3_bind(const char *sess, const char *cache) {
    g_st->dir_fd = open(sess, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (g_st->dir_fd < 0) return 0;
    snprintf(g_st->session_dir, sizeof(g_st->session_dir), "%s", sess);
    if (cache) snprintf(g_st->cache_dir, sizeof(g_st->cache_dir), "%s", cache);
    return snprintf(g_st->sock_path, sizeof(g_st->sock_path), "%s/rt.sock", sess) < (int)sizeof(g_st->sock_path);
}

int w3np_u64(const char *s, uint64_t *o) { return rt_parse_u64(s, o); }
int w3np_i64(const char *s, int64_t *o) { return rt_parse_i64(s, o); }
int w3np_int(const char *s, int *o) { return rt_parse_int(s, o); }
int w3np_hex(const char *s, uint64_t *o) { return rt_parse_hex_u64(s, o); }
int w3np_scalar(int dt, const char *s, AlienArg *o) { return rt_parse_scalar_val((RtDtype)dt, s, o); }
int w3np_jag_f(const char *s, double *o) { return rt_jag_parse_f(s, o); }
int w3np_optim_f64(const char *s, double *o) { return rt_optim_parse_f64(s, o); }
int w3np_jag_opts(char **toks, int n, int *has2, int *p2, double *f2, char *code, char *msg, size_t msg_cap) {
    RtJagOpts o;
    bool ok = rt_jag_opts(g_st, toks, 0, n, 0xffffffffu, &o, code, msg, msg_cap);
    has2[0] = o.has_P; has2[1] = o.has_NB; p2[0] = o.P; p2[1] = o.NB; f2[0] = o.eps; f2[1] = o.ts_div;
    return ok;
}

size_t w3pg_nsess(void) { return g_rt_pg_nsess; }
const char *w3pg_msg(int i) { return i == 0 ? RT_PG_MSG_POLICY : i == 1 ? RT_PG_MSG_WALK : RT_PG_MSG_DENY; }
int w3pg_resolve(const char *path, int wr, RtPathRef *r, const char **code, const char **msg) { return rt_pg_resolve(g_st, path, wr != 0, r, code, msg); }
void w3pg_release(RtPathRef *r) { rt_pg_release(r); }
void w3pg_cleanup_session(void) { rt_pg_cleanup_session(g_st); }
int w3pg_create_tmp(RtPathRef *r, uint64_t seq, char *temp, size_t cap) { return rt_pg_create_tmp(r, seq, temp, cap); }
int w3pg_commit_tmp(RtPathRef *r, const char *temp, const char **msg) { return rt_pg_commit_tmp(r, temp, msg); }

int w3i_start(char *msg, size_t cap) {
    g_st->handle_seed = UINT64_C(0x5a17) & RT_HANDLE_GEN_MASK;
    if (!rt_cuda_init(g_st, true, 0, msg, cap)) return 0;
    g_st->cu.is_mock = false; /* lifts the engines' mock gates */
    g_wire_st = g_st;
    return rt_setup_cache_dir(g_st, msg, cap);
}
int w3i_handle_line(int fd, char *line) { return handle_line(g_st, fd, line); }
void w3i_send_err(int fd, const char *code, const char *msg) { send_err(fd, 0, 0, code, msg); }
int w3i_poisoned(void) { return g_st->poisoned; }
void w3i_stop(void) {
    (void)rt_cgraph_abort_capture(g_st); rt_safetensors_teardown(g_st); rt_cleanup_all(g_st, -1, -1);
    g_wire_st = NULL;
}

static CUdeviceptr g_freed[4096];
static size_t g_nfreed;
static CUresult w5h_mem_free(CUdeviceptr p) { if (g_nfreed < 4096) g_freed[g_nfreed] = p; g_nfreed++; return CUDA_SUCCESS; }
void w5h_reset(void) {
    static RtCudaStreamsState streams;
    g_st->streams_state = &streams; g_st->cu.cuMemFree_v2 = w5h_mem_free; g_nfreed = 0;
}
int w5h_park(uint64_t p) { return rt_streams_park(g_st->streams_state, p); }
int w5h_has_parked(void) { return rt_streams_has_parked(g_st); }
void w5h_free_parked(void) { rt_streams_free_parked(g_st); }
size_t w5h_nfreed(void) { return g_nfreed; }
const CUdeviceptr *w5h_freed(void) { return g_freed; }
