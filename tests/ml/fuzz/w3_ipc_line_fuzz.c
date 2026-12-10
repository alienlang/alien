/* tests/ml/fuzz/w3_ipc_line_fuzz.c -- libFuzzer harness that feeds whole V1 wire lines through the real
 * alien-ml-rt dispatcher (handle_line), in process, on the mock CUDA driver (w3_mock_cuda_ext.c), so the Wave 3
 * host-side parsers run: BATCH_INLINE / BATCH_RUN bridge ops (rt_cuda_compile.h prescan + rt_w2_bridge_exec),
 * SAFETENSORS_* wire verbs, the path guard, jagged/moe/kv_quant/lora/dcn/pretrain/llama3/interact argument
 * parsers, PROF_*.
 *
 * Each input is a fresh session (fresh RtState, mock CUDA context, session dir), so statics and handle numbers
 * are deterministic (fixed handle seed). Input = '\n'-separated lines. A line not starting with "V1 " gets
 * "V1 <n> " prepended. Placeholders: @0..@15 -> the handle of pool tensor N (see k_pool), $0..$7 -> the first
 * decimal token (handle, writer/file/graph/list id) of the reply to the line N dispatched lines back (0 if none), %S -> the session dir, %T -> the sandbox dir.
 * Engine gates on st->cu.is_mock are lifted after init (kernels never run on the mock; only host code does).
 * Not dispatched (they block, spawn processes or touch shared state): DIST_*, SHM_*, KERNEL_LOAD c11, and any
 * line whose absolute path tokens leave the sandbox (writers would otherwise create files anywhere in /tmp).
 * Every dlopen other than the mock driver/cuBLAS is refused, so no real CUDA/cuBLASLt/NCCL library is touched.
 *
 * Checks: ASan/UBSan on everything; every reply is one "OK <id>" / "ERR <id>" line; every OK PROF_REPORT payload
 * and PROF_EXPORT_CHROME file, and the final report/trace of every profiled input, are strict RFC 8259 JSON
 * (w3_json_strict.h, no lenient mode: every name here is reachable from the wire). A poisoned session is logged
 * to $W3IPC_POISON_LOG (or aborts with W3IPC_ABORT_ON_POISON=1) for live triage.
 *
 * Build: see tests/ml/fuzz/README.md.
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <pthread.h>
#include <poll.h>
#include <sys/socket.h>

static void *w3_dlopen(const char *file, int flags);
#define dlopen w3_dlopen
#define main alien_runtime_main
#include "../../../ext/ml/alien_ml_rt.c"
#undef main
#undef dlopen
#include "../../../ext/ml/rt_safetensors.h"

#include "w3_json_strict.h"

#ifndef ALIEN_ML_RT_FAST_IPC_H
typedef struct { int fd; int shm_fd; } RtFastConnection;
static inline void w3_wire_flush(void) {}
#else
static inline void w3_wire_flush(void) { rt_wire_flush(); }
#endif

static char g_mock_cuda[PATH_MAX], g_mock_cublas[PATH_MAX], g_sb[PATH_MAX], g_sess[PATH_MAX];

static void *w3_dlopen(const char *file, int flags) {
    if (file && ((g_mock_cuda[0] && strcmp(file, g_mock_cuda) == 0) ||
                 (g_mock_cublas[0] && strcmp(file, g_mock_cublas) == 0)))
        return dlopen(file, flags);
    return dlopen("/nonexistent/w3-ipc-fuzz-refuses-real-driver-libraries.so", flags); /* NULL + dlerror */
}

/* ---- reply sink: a socketpair drained by a thread (large replies would otherwise block send) ---- */
static int g_sv[2] = {-1, -1};
static pthread_mutex_t g_rx_mu = PTHREAD_MUTEX_INITIALIZER;
static char *g_rx;
static size_t g_rx_len, g_rx_cap;

static void rx_drain_locked(void) {
    for (;;) {
        char buf[65536];
        ssize_t n = recv(g_sv[1], buf, sizeof(buf), MSG_DONTWAIT);
        if (n <= 0) return;
        if (g_rx_len + (size_t)n + 1 > g_rx_cap) {
            size_t nc = g_rx_cap ? g_rx_cap : 1 << 16;
            while (nc < g_rx_len + (size_t)n + 1) nc *= 2;
            g_rx = (char *)realloc(g_rx, nc);
            if (!g_rx) abort();
            g_rx_cap = nc;
        }
        memcpy(g_rx + g_rx_len, buf, (size_t)n);
        g_rx_len += (size_t)n;
        g_rx[g_rx_len] = '\0';
    }
}

static void *rx_thread(void *arg) {
    (void)arg;
    for (;;) {
        struct pollfd p = {.fd = g_sv[1], .events = POLLIN};
        if (poll(&p, 1, 1000) > 0) {
            pthread_mutex_lock(&g_rx_mu);
            rx_drain_locked();
            pthread_mutex_unlock(&g_rx_mu);
        }
    }
    return NULL;
}

/* Takes every reply byte flushed so far; the caller frees the returned buffer (NUL-terminated). */
static char *rx_take(size_t *len) {
    pthread_mutex_lock(&g_rx_mu);
    rx_drain_locked();
    char *out = g_rx ? g_rx : (char *)calloc(1, 1);
    *len = g_rx_len;
    g_rx = NULL;
    g_rx_len = g_rx_cap = 0;
    pthread_mutex_unlock(&g_rx_mu);
    return out;
}

/* ---- session lifecycle ---- */
static void (*g_mock_reset)(void);
static void *g_mock_keep;
static FILE *g_poison_log;
static bool g_debug;

typedef struct {
    const char *cmd;
} PoolSpec;
static const PoolSpec k_pool[] = {
    {"FILL f32 1 1.0"},     {"FILL f32 64 0.5"},   {"FILL f32 4096 0.25"}, {"FILL bf16 256 1.0"},
    {"FILL f16 256 1.0"},   {"FILL i32 64 1"},     {"FILL i64 64 1"},      {"FILL u8 512 1"},
    {"FILL u32 256 1"},     {"FILL f32 65536 0.0"}, {"FILL f64 64 0.0"},
    {"UPLOAD_INLINE i32 4 00000000030000000700000010000000"}, /* cu_seqlens 0,3,7,16 */
    {"FILL f32 16384 1.0"}, {"FILL bf16 4096 0.0"},
};
#define W3_NPOOL ((int)(sizeof(k_pool) / sizeof(*k_pool)))
static uint64_t g_pool[16];
static uint64_t g_recent[8];
static uint64_t g_stale;

static void die(const char *what, const char *a, size_t alen) {
    fprintf(stderr, "\nW3_IPC_LINE_FUZZ FAILURE: %s\n", what);
    if (a) {
        fprintf(stderr, "context (%zu bytes): ", alen);
        fwrite(a, 1, alen > 4000 ? 4000 : alen, stderr);
        fputc('\n', stderr);
    }
    abort();
}

int LLVMFuzzerInitialize(int *argc, char ***argv) {
    (void)argc;
    char exe_dir[PATH_MAX];
    snprintf(exe_dir, sizeof(exe_dir), "%s", (*argv)[0]);
    char *sl = strrchr(exe_dir, '/');
    if (sl) *sl = '\0';
    else snprintf(exe_dir, sizeof(exe_dir), ".");
    const char *mc = getenv("W3IPC_MOCK_CUDA"), *mb = getenv("W3IPC_MOCK_CUBLAS");
    char tmp[PATH_MAX + 64];
    snprintf(tmp, sizeof(tmp), "%s/libw3cuda.so", exe_dir);
    if (!realpath(mc ? mc : tmp, g_mock_cuda)) { fprintf(stderr, "w3_ipc: mock CUDA .so not found (%s)\n", mc ? mc : tmp); abort(); }
    snprintf(tmp, sizeof(tmp), "%s/libw3cublas.so", exe_dir);
    if (!realpath(mb ? mb : tmp, g_mock_cublas)) g_mock_cublas[0] = '\0';
    const char *sb = getenv("W3IPC_SANDBOX");
    snprintf(tmp, sizeof(tmp), "%s", sb && sb[0] == '/' ? sb : "/tmp/w3ipc-sandbox");
    if (mkdir(tmp, 0700) != 0 && errno != EEXIST) { perror(tmp); abort(); }
    snprintf(tmp + strlen(tmp), sizeof(tmp) - strlen(tmp), "/%ld", (long)getpid());
    if (mkdir(tmp, 0700) != 0 && errno != EEXIST) { perror(tmp); abort(); }
    if (!realpath(tmp, g_sb)) abort();
    if (snprintf(g_sess, sizeof(g_sess), "%s/alien-ml-%u-%ld-fuzz", g_sb, (unsigned)getuid(), (long)getpid()) >= (int)sizeof(g_sess)) abort();
    snprintf(tmp, sizeof(tmp), "%s/xdg", g_sb);
    setenv("XDG_CACHE_HOME", tmp, 1);
    setenv("TMPDIR", g_sb, 1);
    setenv("ALIEN_ML_ALLOW_MOCK", "1", 1);
    setenv("ALIEN_ML_CUDA_LIB", g_mock_cuda, 1);
    if (g_mock_cublas[0]) setenv("ALIEN_ML_CUBLAS_LIB", g_mock_cublas, 1);
    else setenv("ALIEN_ML_NO_CUBLAS", "1", 1);
    setenv("ALIEN_ML_MOCK_NUM_GPUS", "2", 1);
    unsetenv("ALIEN_ML_PATH_ROOTS");
    unsetenv("ALIEN_ML_ALLOW_UNSAFE_PATHS");
    unsetenv("ALIEN_ML_NCCL_LIB");
    g_mock_keep = dlopen(g_mock_cuda, RTLD_NOW);
    if (!g_mock_keep) { fprintf(stderr, "w3_ipc: %s\n", dlerror()); abort(); }
    g_mock_reset = (void (*)(void))dlsym(g_mock_keep, "w3_mock_reset");
    if (socketpair(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0, g_sv) != 0) abort();
    pthread_t th;
    if (pthread_create(&th, NULL, rx_thread, NULL) != 0) abort();
    const char *pl = getenv("W3IPC_POISON_LOG");
    if (pl) g_poison_log = fopen(pl, "a");
    g_debug = getenv("W3IPC_DEBUG") != NULL;
    wj_selftest();
    return 0;
}

static RtState *session_open(RtFastConnection *conn) {
    /* One 12 MB RtState reused (zeroed) per input: a fresh calloc per input spends most time in page faults. */
    static RtState *buf;
    if (!buf && !(buf = (RtState *)malloc(sizeof(RtState)))) abort();
    memset(buf, 0, sizeof(RtState));
    RtState *st = buf;
    st->dir_fd = -1;
    st->lock_fd = -1;
#ifdef ALIEN_ML_RT_CUDA_HARDENING_H
    rt_cuda_hardening_init(st);
#endif
    st->handle_seed = UINT64_C(0x5a17) & RT_HANDLE_GEN_MASK;
    char errbuf[256] = {0};
    if (!rt_cuda_init(st, true, 0, errbuf, sizeof(errbuf))) die("rt_cuda_init on the mock failed", errbuf, strlen(errbuf));
    st->cu.is_mock = false; /* let the engines' host parsers run; kernels are no-ops on the mock */
    if (!rt_setup_cache_dir(st, errbuf, sizeof(errbuf))) die("rt_setup_cache_dir", errbuf, strlen(errbuf));
    if (mkdir(g_sess, 0700) != 0 && errno != EEXIST) die("mkdir session", g_sess, strlen(g_sess));
    st->dir_fd = open(g_sess, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (st->dir_fd < 0) die("open session", g_sess, strlen(g_sess));
    snprintf(st->session_dir, sizeof(st->session_dir), "%s", g_sess);
    if (snprintf(st->sock_path, sizeof(st->sock_path), "%s/rt.sock", g_sess) >= (int)sizeof(st->sock_path))
        die("sock_path too long", g_sess, strlen(g_sess));
    memset(conn, 0, sizeof(*conn));
    conn->fd = g_sv[0];
    conn->shm_fd = -1;
#ifdef ALIEN_ML_RT_FAST_IPC_H
    g_wire_conn = conn;
#endif
    g_wire_st = st;
    return st;
}

static void session_close(RtState *st) {
    (void)rt_cgraph_abort_capture(st);
    w3_wire_flush();
    rt_safetensors_teardown(st);
    rt_cleanup_all(st, -1, -1);
#ifdef ALIEN_ML_RT_FAST_IPC_H
    g_wire_conn = NULL;
#endif
    g_wire_st = NULL;
    if (g_mock_reset) g_mock_reset();
    size_t n;
    free(rx_take(&n));
}

/* First decimal token of an OK payload (handles, writer/file/graph/list ids, ...), or 0. */
static uint64_t first_number(const char *payload) {
    while (*payload == ' ') payload++;
    uint64_t v = 0;
    if (*payload < '0' || *payload > '9') return 0;
    for (const char *p = payload; *p >= '0' && *p <= '9'; ++p) {
        if (v > UINT64_MAX / 10) return 0;
        v = v * 10 + (uint64_t)(*p - '0');
    }
    return v;
}

/* First token of an OK payload that looks like an opaque handle. */
static uint64_t first_handle(const char *payload) {
    while (*payload == ' ') payload++;
    uint64_t v = 0;
    const char *p = payload;
    if (*p < '0' || *p > '9') return 0;
    while (*p >= '0' && *p <= '9') {
        if (v > UINT64_MAX / 10) return 0;
        v = v * 10 + (uint64_t)(*p - '0');
        p++;
    }
    return v > (UINT64_C(1) << 20) ? v : 0;
}

static void check_json_doc(const char *doc, size_t n, const char *what) {
    const char *err = NULL;
    size_t at = 0;
    WjNode *v = wj_parse(doc, n, false, &err, &at);
    if (!v) {
        char m[200];
        snprintf(m, sizeof(m), "%s is not strict RFC 8259 JSON: %s at byte %zu", what, err, at);
        die(m, doc, n);
    }
    wj_free(v);
}

/* Runs one line; returns false when the session ended (SHUTDOWN) or the input should stop. */
static bool run_line(RtState *st, char *line, char *verb_out, size_t verb_sz) {
    size_t llen = strlen(line);
    if (memchr(line, '\r', llen)) {
        send_err(g_sv[0], 0, 0, "ERR_PARSE", "CR not allowed");
    } else {
        /* verb (3rd token) for post-checks */
        char tmp[96];
        snprintf(tmp, sizeof(tmp), "%.95s", line);
        char *save = NULL, *t0 = strtok_r(tmp, " \t", &save), *t1 = t0 ? strtok_r(NULL, " \t", &save) : NULL,
             *t2 = t1 ? strtok_r(NULL, " \t", &save) : NULL;
        snprintf(verb_out, verb_sz, "%s", t2 ? t2 : "");
#ifndef RT_STATE_HAS_SAFETENSORS
        if (t0 && strcmp(t0, "V1") == 0 && t1 && t2 && strncmp(t2, "SAFETENSORS_", 12) == 0) {
            uint64_t req_id = 0;
            if (!rt_parse_u64(t1, &req_id)) {
                send_err(g_sv[0], 0, 0, "ERR_PARSE", "bad req_id");
                return true;
            }
            char *toks[72];
            int ntoks = 0;
            char *sp = NULL;
            for (char *tk = strtok_r(line, " \t", &sp); tk && ntoks < 72; tk = strtok_r(NULL, " \t", &sp)) {
                toks[ntoks++] = tk;
            }
            static char st_payload[RT_ST_PAYLOAD];
            char errcode[64] = {0}, errbuf[256] = {0};
            int rc = rt_safetensors_try_dispatch(st, toks[2], toks, ntoks, st_payload, sizeof(st_payload),
                                                 errcode, errbuf, sizeof(errbuf));
            if (rc > 0) send_ok(g_sv[0], req_id, st_payload);
            else if (rc < 0) send_err(g_sv[0], req_id, 1, errcode[0] ? errcode : "ERR_INVALID_ARG", errbuf);
            return true;
        }
#endif
        if (!handle_line(st, g_sv[0], line)) return false;
    }
    return true;
}

static void expand(const char *in, size_t n, char *out, size_t cap) {
    size_t o = 0;
    for (size_t i = 0; i < n && o + 64 < cap; ++i) {
        char c = in[i];
        if ((c == '@' || c == '$') && i + 1 < n && in[i + 1] >= '0' && in[i + 1] <= '9') {
            unsigned k = (unsigned)(in[i + 1] - '0');
            size_t used = 2;
            if (c == '@' && i + 2 < n && in[i + 2] >= '0' && in[i + 2] <= '9' && k * 10 + (unsigned)(in[i + 2] - '0') < 16) {
                k = k * 10 + (unsigned)(in[i + 2] - '0');
                used = 3;
            }
            uint64_t h = c == '@' ? (k < 16 ? (k == 15 ? g_stale : g_pool[k]) : 0) : g_recent[k & 7];
            o += (size_t)snprintf(out + o, cap - o, "%" PRIu64, h);
            i += used - 1;
            continue;
        }
        if (c == '%' && i + 1 < n && (in[i + 1] == 'S' || in[i + 1] == 'T')) {
            o += (size_t)snprintf(out + o, cap - o, "%s", in[i + 1] == 'S' ? g_sess : g_sb);
            i++;
            continue;
        }
        out[o++] = c;
    }
    out[o] = '\0';
}

/* Lines that must not be dispatched in process (see the header comment). */
static bool blocked(const char *line) {
    char tmp[256];
    snprintf(tmp, sizeof(tmp), "%.255s", line);
    char *save = NULL, *t[4] = {0};
    t[0] = strtok_r(tmp, " \t", &save);
    for (int i = 1; i < 4 && t[i - 1]; ++i) t[i] = strtok_r(NULL, " \t", &save);
    const char *v = t[2] ? t[2] : "";
    if (strncmp(v, "DIST_", 5) == 0 || strncmp(v, "SHM_", 4) == 0) return true;
    if (strcmp(v, "KERNEL_LOAD") == 0 && !(t[3] && strcmp(t[3], "ptx") == 0)) return true;
    /* Absolute paths anywhere in the line must stay inside the sandbox (BATCH payloads included), also after
     * SAFETENSORS_*'s percent-decoding of path tokens ("%2ftmp%2fx"). */
    size_t sbl = strlen(g_sb);
    for (const char *p = line; *p; ++p) {
        if (*p == '/' && (p == line || p[-1] == ' ' || p[-1] == '\t' || p[-1] == ';' || p[-1] == '=' || p[-1] == ':')) {
            if (strncmp(p, g_sb, sbl) != 0 || (p[sbl] != '/' && p[sbl] != '\0' && p[sbl] != ' ')) return true;
        }
    }
    for (const char *p = line; *p;) {
        while (*p == ' ' || *p == '\t' || *p == ';') p++;
        const char *e = p;
        while (*e && *e != ' ' && *e != '\t' && *e != ';') e++;
        if (memchr(p, '%', (size_t)(e - p))) {
            char dec[PATH_MAX + 64];
            size_t o = 0;
            for (const char *q = p; q < e && o + 1 < sizeof(dec); ++q) {
                if (*q == '%' && e - q >= 3) {
                    int h = rt_st_hexval(q[1]), l = rt_st_hexval(q[2]);
                    if (h >= 0 && l >= 0) {
                        dec[o++] = (char)(h * 16 + l);
                        q += 2;
                        continue;
                    }
                }
                dec[o++] = *q;
            }
            dec[o] = '\0';
            if (dec[0] == '/' && (strncmp(dec, g_sb, sbl) != 0 || (dec[sbl] != '/' && dec[sbl] != '\0'))) return true;
            if (strstr(dec, "..")) return true; /* refused by the guard anyway; keep the sandbox check simple */
        }
        p = e;
    }
    return false;
}

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    if (size > 65536) return 0;
    RtFastConnection conn;
    RtState *st = session_open(&conn);
    memset(g_recent, 0, sizeof(g_recent));
    /* Pool tensors (deterministic handles), plus one stale handle. */
    for (int i = 0; i < W3_NPOOL; ++i) {
        char line[160];
        snprintf(line, sizeof(line), "V1 1 %s", k_pool[i].cmd);
        handle_line(st, g_sv[0], line);
        w3_wire_flush();
        size_t n;
        char *r = rx_take(&n);
        g_pool[i] = (strncmp(r, "OK 1 ", 5) == 0) ? first_handle(r + 5) : 0;
        if (!g_pool[i]) die("pool allocation failed", r, n);
        free(r);
    }
    for (int i = W3_NPOOL; i < 15; ++i) g_pool[i] = g_pool[i % W3_NPOOL];
    {
        char line[96];
        snprintf(line, sizeof(line), "V1 1 FILL f32 4 2.0");
        handle_line(st, g_sv[0], line);
        w3_wire_flush();
        size_t n;
        char *r = rx_take(&n);
        g_stale = first_handle(r + 5);
        free(r);
        snprintf(line, sizeof(line), "V1 1 FREE %" PRIu64, g_stale);
        handle_line(st, g_sv[0], line);
        w3_wire_flush();
        free(rx_take(&n));
    }
    bool profiled = (size & 1) == 0;
#ifdef ALIEN_ML_RT_CUDA_PROFILE_H
    if (profiled) {
        char line[] = "V1 1 PROF_ENABLE 1";
        handle_line(st, g_sv[0], line);
        w3_wire_flush();
        size_t n;
        free(rx_take(&n));
    }
#else
    (void)profiled;
#endif
    static char raw[RT_MAX_LINE_BYTES < 262144 ? RT_MAX_LINE_BYTES : 262144], line[262144 + 64];
    size_t pos = 0;
    int nlines = 0;
    bool alive = true;
    while (pos < size && nlines < 48 && alive && !st->poisoned) {
        const uint8_t *nl = memchr(data + pos, '\n', size - pos);
        size_t len = nl ? (size_t)(nl - (data + pos)) : size - pos;
        if (len > 60000) len = 60000;
        expand((const char *)data + pos, len, raw, sizeof(raw));
        pos += len + 1;
        size_t rl = strlen(raw);
        if (memchr(data + pos - len - 1, '\0', len)) continue; /* the wire refuses NUL bytes before dispatch */
        nlines++;
        if (strncmp(raw, "V1 ", 3) == 0) snprintf(line, sizeof(line), "%s", raw);
        else snprintf(line, sizeof(line), "V1 %d %s", 100 + nlines, raw);
        (void)rl;
        if (blocked(line)) continue;
        char verb[96];
        char path_arg[PATH_MAX + 64] = {0};
        {
            /* PROF_EXPORT_CHROME's path is the rest of the line after the verb, as rt_parse_header3 splits it
             * (blanks are spaces and tabs; leading blanks of the rest are stripped). Capture it before
             * handle_line splits the line. */
            const char *p = line;
            for (int t = 0; t < 3 && *p; ++t) {
                while (*p == ' ' || *p == '\t') p++;
                const char *tok = p;
                while (*p && *p != ' ' && *p != '\t') p++;
                if (t == 2 && !((size_t)(p - tok) == 18 && strncmp(tok, "PROF_EXPORT_CHROME", 18) == 0)) p = "";
            }
            if (*p) {
                p++;
                while (*p == ' ' || *p == '\t') p++;
                snprintf(path_arg, sizeof(path_arg), "%s", p);
            }
        }
        alive = run_line(st, line, verb, sizeof(verb));
        w3_wire_flush();
        size_t n;
        char *r = rx_take(&n);
        uint64_t line_val = 0; /* positional: $N = first number of the reply N dispatched lines back */
        /* Reply framing: complete lines, each OK/ERR. */
        for (char *p = r; p < r + n;) {
            char *e = memchr(p, '\n', (size_t)(r + n - p));
            if (!e) die("reply is not newline-terminated", r, n);
            if (strncmp(p, "OK ", 3) != 0 && strncmp(p, "ERR ", 4) != 0) die("non-protocol reply line", p, (size_t)(e - p));
            for (char *q = p; q < e; ++q)
                if ((unsigned char)*q < 0x20 || (unsigned char)*q == 0x7f) die("raw control byte in a reply", p, (size_t)(e - p));
            if (strncmp(p, "OK ", 3) == 0) {
                char *sp = memchr(p + 3, ' ', (size_t)(e - p - 3));
                if (sp && sp < e) {
                    *e = '\0';
                    line_val = first_number(sp + 1);
                    if (strcmp(verb, "PROF_REPORT") == 0) check_json_doc(sp + 1, strlen(sp + 1), "PROF_REPORT reply");
                    *e = '\n';
                }
                if (strcmp(verb, "PROF_EXPORT_CHROME") == 0 && path_arg[0]) {
                    char full[PATH_MAX * 2 + 128];
                    if (path_arg[0] == '/') snprintf(full, sizeof(full), "%s", path_arg);
                    else snprintf(full, sizeof(full), "%s/%s", g_sess, path_arg);
                    FILE *f = fopen(full, "rb");
                    if (!f) die("PROF_EXPORT_CHROME said OK but the file is missing", full, strlen(full));
                    char *doc = NULL;
                    size_t dl = 0, dc = 0;
                    for (;;) {
                        if (dl + 65536 > dc) { dc = dc ? dc * 2 : 131072; doc = (char *)realloc(doc, dc); if (!doc) abort(); }
                        size_t k = fread(doc + dl, 1, 65536, f);
                        dl += k;
                        if (k == 0) break;
                    }
                    fclose(f);
                    check_json_doc(doc, dl, "PROF_EXPORT_CHROME file");
                    free(doc);
                }
            }
            p = e + 1;
        }
        memmove(g_recent + 1, g_recent, sizeof(g_recent) - sizeof(*g_recent));
        g_recent[0] = line_val;
        if (g_debug) fprintf(stderr, ">> %.400s\n<< %.*s", line, (int)(n > 2000 ? 2000 : n), r);
        free(r);
        if (st->poisoned) {
            if (getenv("W3IPC_ABORT_ON_POISON")) die("session poisoned by", line, strlen(line));
            if (g_poison_log) {
                fprintf(g_poison_log, "POISON verb=%s line=%.300s\n", verb, line);
                fflush(g_poison_log);
            }
        }
    }
#ifdef ALIEN_ML_RT_CUDA_PROFILE_H
    /* The final profile of every profiled input must be strict JSON (every name here came from the wire). */
    if (profiled && st->profile && !st->cu.is_capturing) {
        char *pl = NULL;
        if (rt_prof_report(st, &pl) && pl) check_json_doc(pl, strlen(pl), "final PROF_REPORT");
        free(pl);
        char *buf = NULL;
        size_t bl = 0;
        FILE *f = open_memstream(&buf, &bl);
        if (f) {
            rt_prof_trace(st, f);
            fclose(f);
            check_json_doc(buf, bl, "final Chrome trace");
        }
        free(buf);
    }
#endif
    session_close(st);
    return 0;
}
