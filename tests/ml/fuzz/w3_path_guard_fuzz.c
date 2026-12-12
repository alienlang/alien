/* tests/ml/fuzz/w3_path_guard_fuzz.c -- libFuzzer harness for ext/ml/rt_path_guard.h (rt_pg_resolve and the
 * session-file bookkeeping used by SAFETENSORS_OPEN/SAVE_* and PROF_EXPORT_CHROME).
 *
 * A private sandbox (under $W3PG_SANDBOX, default /tmp/w3pg-<pid>) holds a fake session dir, a fake kernel cache
 * (alien-ml-cache-*), a foreign session dir (alien-ml-<uid>-*), nested dirs, symlinks to outside directories and
 * to files, a FIFO and a regular file. Each input picks the environment (TMPDIR, ALIEN_ML_PATH_ROOTS with odd
 * separators, relative/".." entries and "/" roots, ALIEN_ML_ALLOW_UNSAFE_PATHS) and a hostile path: '//', '/./',
 * trailing '/', '..' tricks, components > NAME_MAX, totals > PATH_MAX, control bytes, dot-files, reserved names.
 * Oracles on every successful confined resolve (independent re-implementations, not copies of the guard):
 *   - the path has no ".." component, no trailing '/', a 1..NAME_MAX leaf that is not "." or "..";
 *   - the parent fd's real path equals the lexical parent under the longest allowed root (so no symlink below
 *     the root was followed), and lies inside that root;
 *   - no component below the root is a symlink, and none names a foreign session dir;
 *   - writes never land in a kernel cache dir, on a dot-file, or on rt.sock / b_<n>.bin in the session dir;
 *   - no file descriptor leaks on success or failure.
 * Writes (rt_pg_create_tmp + rt_pg_commit_tmp) are only performed when the parent is inside the sandbox.
 *
 * Build (repo root):
 *   clang -std=c11 -O1 -g -fsanitize=fuzzer,address,undefined \
 *     -fno-sanitize-recover=all -Wall -Wextra -Werror -pthread tests/ml/fuzz/w3_path_guard_fuzz.c \
 *     -o /tmp/w3_path_guard_fuzz -lm -ldl
 */
#define main alien_runtime_main
#include "../../../ext/ml/alien_ml_rt.c"
#undef main
#include "../../../ext/ml/rt_path_guard.h"

#include <sys/types.h>

static RtState *g_st;
static char g_sb[PATH_MAX];        /* sandbox (realpath) */
static char g_sess[PATH_MAX];      /* fake session dir */
static char g_cache[PATH_MAX];     /* fake kernel cache */
static char g_foreign[PATH_MAX];   /* another daemon's session dir name (leaf) */
static char g_outside[PATH_MAX];   /* a directory outside every root used by the inputs */

static void die(const char *what, const char *path) {
    fprintf(stderr, "\nW3_PATH_GUARD_FUZZ FAILURE: %s\npath: ", what);
    for (const unsigned char *p = (const unsigned char *)path; p && *p; ++p) {
        if (*p < 0x20 || *p >= 0x7f) fprintf(stderr, "\\x%02x", *p);
        else fputc(*p, stderr);
    }
    fprintf(stderr, "\nTMPDIR=%s\nALIEN_ML_PATH_ROOTS=%s\nUNSAFE=%s\n", getenv("TMPDIR") ? getenv("TMPDIR") : "(unset)",
            getenv("ALIEN_ML_PATH_ROOTS") ? getenv("ALIEN_ML_PATH_ROOTS") : "(unset)",
            getenv("ALIEN_ML_ALLOW_UNSAFE_PATHS") ? getenv("ALIEN_ML_ALLOW_UNSAFE_PATHS") : "(unset)");
    abort();
}

static void sh_mkdir(const char *base, const char *rel) {
    char p[PATH_MAX];
    snprintf(p, sizeof(p), "%s/%s", base, rel);
    if (mkdir(p, 0700) != 0 && errno != EEXIST) { perror(p); abort(); }
}

static void sh_symlink(const char *target, const char *base, const char *rel) {
    char p[PATH_MAX];
    snprintf(p, sizeof(p), "%s/%s", base, rel);
    unlink(p);
    if (symlink(target, p) != 0) { perror(p); abort(); }
}

static void sh_file(const char *base, const char *rel) {
    char p[PATH_MAX];
    snprintf(p, sizeof(p), "%s/%s", base, rel);
    int fd = open(p, O_WRONLY | O_CREAT | O_TRUNC, 0600);
    if (fd < 0) { perror(p); abort(); }
    (void)!write(fd, "x", 1);
    close(fd);
}

int LLVMFuzzerInitialize(int *argc, char ***argv) {
    (void)argc;
    (void)argv;
    const char *env_sb = getenv("W3PG_SANDBOX");
    char raw[PATH_MAX];
    if (env_sb && env_sb[0] == '/') snprintf(raw, sizeof(raw), "%s", env_sb);
    else snprintf(raw, sizeof(raw), "/tmp/w3pg-%ld", (long)getpid());
    if (mkdir(raw, 0700) != 0 && errno != EEXIST) { perror(raw); abort(); }
    if (!realpath(raw, g_sb)) { perror(raw); abort(); }
    snprintf(g_foreign, sizeof(g_foreign), "alien-ml-%u-99999-zz", (unsigned)getuid());
    sh_mkdir(g_sb, "sess");
    sh_mkdir(g_sb, "sess/sub");
    sh_mkdir(g_sb, "sess/sub/deep");
    sh_mkdir(g_sb, "alien-ml-cache-4242");
    sh_mkdir(g_sb, "alien-ml-cache-4242/inner");
    sh_mkdir(g_sb, "mycache");
    sh_mkdir(g_sb, g_foreign);
    sh_mkdir(g_sb, ".alien-ml-init-zz");
    sh_mkdir(g_sb, "roots");
    sh_mkdir(g_sb, "roots/r1");
    sh_mkdir(g_sb, "roots/r1/a");
    sh_mkdir(g_sb, "roots/r2");
    sh_mkdir(g_sb, "dir");
    sh_mkdir(g_sb, "dir/a");
    sh_mkdir(g_sb, "dir/a/b");
    /* Symlinks: to an outside directory, to a sibling dir, to a file, dangling, and a symlinked root. */
    snprintf(g_outside, sizeof(g_outside), "/proc/self/cwd/../..");
    sh_symlink("/etc", g_sb, "sess/link");
    sh_symlink("../dir", g_sb, "sess/dirlink");
    sh_symlink("/etc/passwd", g_sb, "sess/flink");
    sh_symlink("/nonexistent-w3pg", g_sb, "sess/dangle");
    sh_symlink("roots/r1", g_sb, "rootlink");
    sh_symlink("/usr", g_sb, "dir/a/up");
    sh_file(g_sb, "sess/file");
    sh_file(g_sb, "sess/rt.sock");
    sh_file(g_sb, "sess/b_1.bin");
    sh_file(g_sb, "dir/a/plain");
    char fifo[PATH_MAX + 32];
    snprintf(fifo, sizeof(fifo), "%s/sess/fifo", g_sb);
    unlink(fifo);
    (void)mkfifo(fifo, 0600);
    if (snprintf(g_sess, sizeof(g_sess), "%s/sess", g_sb) >= (int)sizeof(g_sess)) abort();
    if (snprintf(g_cache, sizeof(g_cache), "%s/mycache", g_sb) >= (int)sizeof(g_cache)) abort();
    g_st = (RtState *)calloc(1, sizeof(RtState));
    if (!g_st) abort();
    g_st->dir_fd = open(g_sess, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    if (g_st->dir_fd < 0) abort();
    snprintf(g_st->session_dir, sizeof(g_st->session_dir), "%s", g_sess);
    snprintf(g_st->cache_dir, sizeof(g_st->cache_dir), "%s", g_cache);
    return 0;
}

typedef struct {
    const uint8_t *d;
    size_t n, i;
} Rd;
static unsigned rd_u8(Rd *r) { return r->i < r->n ? r->d[r->i++] : 0; }
static bool rd_more(const Rd *r) { return r->i < r->n; }

static void app(char *buf, size_t cap, size_t *len, const char *s, size_t k) {
    if (*len + k + 1 > cap) k = cap - 1 - *len;
    memcpy(buf + *len, s, k);
    *len += k;
    buf[*len] = '\0';
}

/* Builds a hostile path into buf from the input. */
static void build_path(Rd *r, char *buf, size_t cap) {
    size_t len = 0;
    buf[0] = '\0';
    char tmp[PATH_MAX + 32];
    switch (rd_u8(r) % 8) {
        case 0: break; /* relative to the session dir */
        case 1: app(buf, cap, &len, g_sess, strlen(g_sess)); break;
        case 2: app(buf, cap, &len, g_sb, strlen(g_sb)); break;
        case 3: app(buf, cap, &len, "/tmp", 4); break;
        case 4: snprintf(tmp, sizeof(tmp), "%s/roots/r1", g_sb); app(buf, cap, &len, tmp, strlen(tmp)); break;
        case 5: snprintf(tmp, sizeof(tmp), "%s/rootlink", g_sb); app(buf, cap, &len, tmp, strlen(tmp)); break;
        case 6: app(buf, cap, &len, "/", 1); break;
        case 7: snprintf(tmp, sizeof(tmp), "%s//./sess", g_sb); app(buf, cap, &len, tmp, strlen(tmp)); break;
    }
    static const char *const comps[] = {
        "sub", "deep", "file", "fifo", "link", "dirlink", "flink", "dangle", "rt.sock", "rpc.shm",
        "bulk-in.bin", "bulk-out.bin", "bulk-arena-in.bin", "bulk-arena-out.bin", "bulk-ulbuf-1.bin",
        "b_1.bin", "b_.bin", "b_77.bin", ".lock", ".hidden", "..", ".", "", "a", "b", "plain", "up", "dir",
        "sess", "mycache", "alien-ml-cache-4242", "alien-ml-cache-", "inner", ".alien-ml-init-zz",
        "roots", "r1", "r2", "rootlink", "x.json", "x.safetensors", "...", ". ", "a\001b", "\x7f",
        "\xff\xfe", "%2e%2e", "a b", "\\..", "tmp", "etc", "passwd",
    };
    int ncomp = 1 + (int)(rd_u8(r) % 10);
    for (int c = 0; c < ncomp && rd_more(r); ++c) {
        unsigned sep = rd_u8(r);
        if (len || (sep & 0x80)) {
            int nsl = 1 + ((sep >> 4) & 3) * ((sep & 1) ? 1 : 0);
            for (int q = 0; q < nsl; ++q) app(buf, cap, &len, "/", 1);
        }
        unsigned k = rd_u8(r);
        if (k < 200) {
            const char *s = comps[k % (sizeof(comps) / sizeof(*comps))];
            if (strcmp(s, "alien-ml-cache-4242") == 0 && (k & 1)) s = g_foreign;
            app(buf, cap, &len, s, strlen(s));
        } else if (k < 230) { /* long component around NAME_MAX */
            size_t n = (size_t)NAME_MAX - 3 + (rd_u8(r) % 8);
            for (size_t q = 0; q < n; ++q) app(buf, cap, &len, "n", 1);
        } else if (k < 240) { /* total around PATH_MAX */
            size_t target = (size_t)PATH_MAX - 8 + (rd_u8(r) % 16);
            while (len + 1 < target && len + 2 < cap) app(buf, cap, &len, "p/", 2);
        } else { /* raw bytes, no NUL and no '/' */
            unsigned n = rd_u8(r) % 24;
            for (unsigned q = 0; q < n && rd_more(r); ++q) {
                char ch = (char)rd_u8(r);
                if (ch == 0 || ch == '/') ch = 'q';
                app(buf, cap, &len, &ch, 1);
            }
        }
    }
    if (rd_u8(r) % 11 == 0) app(buf, cap, &len, "/", 1);
}

/* Odd environment: TMPDIR and ALIEN_ML_PATH_ROOTS. */
static void build_env(Rd *r) {
    unsigned e = rd_u8(r);
    char v[8192];
    size_t len = 0;
    v[0] = '\0';
    if (e & 1) {
        static const char *const tds[] = {"/tmp", "/tmp/", "//tmp//", "relative", "/", "", "/tmp/../etc"};
        const char *td = tds[(e >> 1) % 7];
        char t2[PATH_MAX + 32];
        if (((e >> 1) % 7) == 6 && (e & 0x40)) snprintf(t2, sizeof(t2), "%s/roots/r2/", g_sb), td = t2;
        setenv("TMPDIR", td, 1);
    } else {
        unsetenv("TMPDIR");
    }
    unsigned rr = rd_u8(r);
    if (rr & 1) {
        int n = 1 + (int)((rr >> 1) % 6);
        for (int i = 0; i < n; ++i) {
            unsigned k = rd_u8(r) % 12;
            char ent[PATH_MAX * 2 + 32];
            switch (k) {
                case 0: snprintf(ent, sizeof(ent), "%s/roots/r1", g_sb); break;
                case 1: snprintf(ent, sizeof(ent), "%s//roots/./r2/", g_sb); break;
                case 2: snprintf(ent, sizeof(ent), "/"); break;
                case 3: snprintf(ent, sizeof(ent), "relative/root"); break;
                case 4: snprintf(ent, sizeof(ent), "%s/roots/../sess", g_sb); break;
                case 5: snprintf(ent, sizeof(ent), "%s/rootlink", g_sb); break;
                case 6: snprintf(ent, sizeof(ent), "%s", g_sb); break;
                case 7: ent[0] = '\0'; break;
                case 8: snprintf(ent, sizeof(ent), "%s/mycache", g_sb); break;
                case 9: snprintf(ent, sizeof(ent), "%s/%s", g_sb, g_foreign); break;
                case 10: snprintf(ent, sizeof(ent), "%s/dir/a", g_sb); break;
                default: { /* very long root (> PATH_MAX after the list) */
                    size_t q = 0;
                    ent[q++] = '/';
                    while (q < (size_t)PATH_MAX - 1) ent[q++] = 'L';
                    ent[q] = '\0';
                }
            }
            if (i) app(v, sizeof(v), &len, (rd_u8(r) & 1) ? "::" : ":", (rd_u8(r) & 1) ? 2 : 1);
            app(v, sizeof(v), &len, ent, strlen(ent));
        }
        setenv("ALIEN_ML_PATH_ROOTS", v, 1);
    } else {
        unsetenv("ALIEN_ML_PATH_ROOTS");
    }
    if (rd_u8(r) % 16 == 0) setenv("ALIEN_ML_ALLOW_UNSAFE_PATHS", "1", 1);
    else unsetenv("ALIEN_ML_ALLOW_UNSAFE_PATHS");
}

/* ---- independent reference model ---- */

static bool has_dotdot(const char *p) {
    for (const char *c = p;;) {
        const char *e = strchr(c, '/');
        size_t n = e ? (size_t)(e - c) : strlen(c);
        if (n == 2 && c[0] == '.' && c[1] == '.') return true;
        if (!e) return false;
        c = e + 1;
    }
}

/* Splits p into components (no "", no "."); returns the count, or -1 on overflow. */
static int split_comps(const char *p, char comps[][NAME_MAX + 2], int max) {
    int n = 0;
    for (const char *c = p;;) {
        const char *e = strchr(c, '/');
        size_t k = e ? (size_t)(e - c) : strlen(c);
        if (k && !(k == 1 && c[0] == '.')) {
            if (n == max || k > NAME_MAX) return -1;
            memcpy(comps[n], c, k);
            comps[n][k] = '\0';
            n++;
        }
        if (!e) return n;
        c = e + 1;
    }
}

/* Reference root choice: the longest allowed root (component-wise) prefixing the absolute path's components. */
static int ref_root(const char *path, char root_out[PATH_MAX], int *skip_out) {
    static char pc[512][NAME_MAX + 2], rc[512][NAME_MAX + 2];
    int np = split_comps(path, pc, 512);
    if (np < 0) return -1;
    const char *cands[24];
    int nc = 0;
    cands[nc++] = g_sess;
    cands[nc++] = "/tmp";
    const char *td = getenv("TMPDIR");
    if (td && td[0] == '/') cands[nc++] = td;
    int implicit = nc;
    static char extra[8192];
    const char *roots = getenv("ALIEN_ML_PATH_ROOTS");
    if (roots && strlen(roots) < 4096) {
        snprintf(extra, sizeof(extra), "%s", roots);
        char *save = NULL;
        for (char *t = strtok_r(extra, ":", &save); t && nc < RT_PG_MAX_ROOTS; t = strtok_r(NULL, ":", &save))
            if (t[0] == '/') cands[nc++] = t;
    }
    int best = -1;
    for (int i = 0; i < nc; ++i) {
        if (has_dotdot(cands[i]) || strlen(cands[i]) >= PATH_MAX) continue;
        int nr = split_comps(cands[i], rc, 512);
        if (nr == 0 && i < implicit) continue;
        if (nr < 0 || nr >= np) continue; /* the leaf must lie strictly below the root */
        bool match = true;
        for (int k = 0; k < nr && match; ++k) match = strcmp(rc[k], pc[k]) == 0;
        if (match && nr > best) {
            best = nr;
            size_t o = 0;
            root_out[0] = '\0';
            if (nr == 0) snprintf(root_out, PATH_MAX, "/");
            for (int k = 0; k < nr; ++k) o += (size_t)snprintf(root_out + o, PATH_MAX - o, "/%s", rc[k]);
        }
    }
    *skip_out = best;
    return best;
}

static size_t count_fds(void) {
    int fd = open("/dev/null", O_RDONLY | O_CLOEXEC);
    if (fd >= 0) close(fd);
    return (size_t)fd;
}

static void check_success(const char *path, bool for_write, const RtPathRef *ref) {
    size_t plen = strlen(path);
    if (plen == 0 || plen >= PATH_MAX) die("accepted an empty or >= PATH_MAX path", path);
    if (path[plen - 1] == '/') die("accepted a trailing '/'", path);
    size_t ll = strlen(ref->leaf);
    if (ll == 0 || ll > NAME_MAX || strchr(ref->leaf, '/') || strcmp(ref->leaf, ".") == 0 || strcmp(ref->leaf, "..") == 0)
        die("bad leaf", path);
    const char *slash = strrchr(path, '/');
    if (strcmp(ref->leaf, slash ? slash + 1 : path) != 0) die("leaf differs from the last path component", path);
    if (ref->unsafe) return; /* ALIEN_ML_ALLOW_UNSAFE_PATHS=1: legacy semantics ('..' and symlinks allowed) */
    if (has_dotdot(path)) die("accepted a '..' component", path);

    /* Lexical parent below the reference root. */
    static char comps[512][NAME_MAX + 2];
    char root[PATH_MAX], rroot[PATH_MAX], expect[PATH_MAX * 2], actual[PATH_MAX];
    int skip = 0, nc;
    if (path[0] != '/') {
        snprintf(root, sizeof(root), "%s", g_sess);
        skip = 0;
        nc = split_comps(path, comps, 512);
    } else {
        if (ref_root(path, root, &skip) < 0) die("accepted an absolute path outside every allowed root", path);
        nc = split_comps(path, comps, 512);
    }
    if (nc < 1) die("no components", path);
    if (!realpath(root, rroot)) die("root vanished", root);
    size_t o = (size_t)snprintf(expect, sizeof(expect), "%s", strcmp(rroot, "/") == 0 ? "" : rroot);
    for (int k = skip; k < nc - 1; ++k) {
        o += (size_t)snprintf(expect + o, sizeof(expect) - o, "/%s", comps[k]);
        struct stat lsb;
        if (lstat(expect, &lsb) == 0 && S_ISLNK(lsb.st_mode)) die("walked through a symlink below the root", path);
        char fprefix[64];
        snprintf(fprefix, sizeof(fprefix), "alien-ml-%u-", (unsigned)getuid());
        if ((strncmp(comps[k], fprefix, strlen(fprefix)) == 0 || strncmp(comps[k], ".alien-ml-init-", 15) == 0) &&
            strcmp(expect, g_sess) != 0)
            die("walked into a foreign session dir", path);
        if (for_write && strncmp(comps[k], "alien-ml-cache-", 15) == 0) die("write resolved inside an alien-ml-cache-* dir", path);
    }
    if (o == 0) snprintf(expect, sizeof(expect), "/");
    char fdp[64];
    snprintf(fdp, sizeof(fdp), "/proc/self/fd/%d", ref->dirfd);
    ssize_t k = readlink(fdp, actual, sizeof(actual) - 1);
    if (k < 0) die("readlink of the parent fd failed", path);
    actual[k] = '\0';
    if (strcmp(actual, expect) != 0) {
        fprintf(stderr, "expected parent %s, got %s\n", expect, actual);
        die("parent fd is not the lexical parent under the root", path);
    }
    size_t rl = strlen(rroot);
    if (!(strcmp(rroot, "/") == 0 || strncmp(actual, rroot, rl) == 0)) die("parent outside its root", path);
    if (for_write) {
        char rc[PATH_MAX];
        if (realpath(g_cache, rc) && strcmp(actual, rc) == 0) die("write resolved into the kernel cache dir", path);
        if (ref->leaf[0] == '.') die("write resolved onto a dot-file", path);
        if (strcmp(actual, g_sess) == 0 &&
            (strcmp(ref->leaf, "rt.sock") == 0 || strcmp(ref->leaf, "rpc.shm") == 0 ||
             strcmp(ref->leaf, "bulk-in.bin") == 0 || strcmp(ref->leaf, "bulk-out.bin") == 0 ||
             strcmp(ref->leaf, "bulk-arena-in.bin") == 0 || strcmp(ref->leaf, "bulk-arena-out.bin") == 0 ||
             (strncmp(ref->leaf, "b_", 2) == 0 && ll > 6 && strcmp(ref->leaf + ll - 4, ".bin") == 0) ||
             (strncmp(ref->leaf, "bulk-ulbuf-", 11) == 0 && ll > 15 && strcmp(ref->leaf + ll - 4, ".bin") == 0)))
            die("write resolved onto a reserved session name", path);
    }
    if (ref->in_session != (strcmp(actual, g_sess) == 0)) die("in_session flag disagrees with the parent", path);
}

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    Rd r = {data, size, 0};
    build_env(&r);
    size_t fds0 = count_fds();
    int steps = 0;
    while (rd_more(&r) && steps++ < 8) {
        char path[PATH_MAX + 64];
        build_path(&r, path, sizeof(path));
        bool for_write = (rd_u8(&r) & 1) != 0;
        RtPathRef ref;
        const char *code = NULL, *msg = NULL;
        bool ok = rt_pg_resolve(g_st, path, for_write, &ref, &code, &msg);
        if (ok) {
            if (code || msg || ref.dirfd < 0) die("success with an error code or no fd", path);
            check_success(path, for_write, &ref);
            /* Writes: only inside the sandbox (rt_pg_commit_tmp also exercises the 64-file session table). */
            char fdp[64], actual[PATH_MAX];
            snprintf(fdp, sizeof(fdp), "/proc/self/fd/%d", ref.dirfd);
            ssize_t k = readlink(fdp, actual, sizeof(actual) - 1);
            if (for_write && k > 0 && (actual[k] = '\0', strncmp(actual, g_sb, strlen(g_sb)) == 0) &&
                (rd_u8(&r) & 3) == 0) {
                char temp[NAME_MAX + 1];
                static unsigned long long seq;
                int fd = rt_pg_create_tmp(&ref, ++seq, temp, sizeof(temp));
                if (fd >= 0) {
                    close(fd);
                    const char *cmsg = NULL;
                    if (rt_pg_commit_tmp(&ref, temp, &cmsg)) {
                        struct stat sb;
                        if (fstatat(ref.dirfd, ref.leaf, &sb, AT_SYMLINK_NOFOLLOW) != 0 || !S_ISREG(sb.st_mode))
                            die("commit left no regular file", path);
                        if (!ref.in_session) (void)unlinkat(ref.dirfd, ref.leaf, 0);
                    } else if (faccessat(ref.dirfd, temp, F_OK, AT_SYMLINK_NOFOLLOW) == 0) {
                        die("failed commit left its temp file behind", path);
                    }
                }
            }
            rt_pg_release(&ref);
            if (ref.dirfd != -1) die("release left dirfd set", path);
        } else {
            if (!code || !msg) die("failure without code/msg", path);
            if (strcmp(code, "ERR_INVALID_ARG") != 0 && strcmp(code, "ERR_IO") != 0) die("unexpected error code", path);
            if (ref.dirfd != -1) die("failure returned an fd", path);
            const char *uns = getenv("ALIEN_ML_ALLOW_UNSAFE_PATHS");
            if (!(uns && strcmp(uns, "1") == 0) && strcmp(msg, RT_PG_MSG_POLICY) != 0 && strcmp(msg, RT_PG_MSG_WALK) != 0 &&
                strcmp(msg, RT_PG_MSG_DENY) != 0)
                die("unexpected error message", path);
        }
    }
    /* Session-scoped outputs: clean up like teardown, so the 64-entry table does not saturate across inputs. */
    if (g_rt_pg_nsess > 48) rt_pg_cleanup_session(g_st);
    if (count_fds() != fds0) die("file descriptor leak", "(input)");
    return 0;
}
