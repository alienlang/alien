#ifndef ALIEN_ML_RT_PATH_GUARD_H
#define ALIEN_ML_RT_PATH_GUARD_H

/* Confinement for file-path verbs (SAFETENSORS_*, PROF_EXPORT_CHROME, CKPT_*).
 * Security policy (unless ALIEN_ML_ALLOW_UNSAFE_PATHS=1): relative paths resolve under
 * st->dir_fd; absolute paths must stay lexically inside allowed roots (session dir, /tmp,
 * $TMPDIR != "/", or $ALIEN_ML_PATH_ROOTS) without ".." or trailing slashes; every directory
 * and leaf walk uses openat(..., O_NOFOLLOW); writers stage 0600 O_CREAT|O_EXCL|O_NOFOLLOW
 * hidden temps and renameat over absent or euid-owned regular leaves; other sessions' dirs
 * ("alien-ml-<uid>-*", ".alien-ml-init-*"), kernel caches ("alien-ml-cache-*"), reserved
 * session files (rt.sock, b_<n>.bin), and dot-files are refused; open/walk errors collapse
 * to one message to prevent existence/permission oracles.
 * Lexical normalization, policy classification, temp naming, and session-file tracking live
 * in freestanding Typed Alien-S (ext/ml/kernels/rt_path_wire_leaves.aln &
 * ext/ml/kernels/rt_w10b_path_cluster_leaves_a.aln). */

#include "rt_common.h"

#include <dirent.h>
#include <fcntl.h>
#include <limits.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#define RT_PG_MAX_ROOTS 16
#define RT_PG_MAX_SESSION_FILES 64
#define RT_PG_MSG_POLICY "path must be relative to the session dir or under an allowed root (session dir, /tmp, " \
                         "$TMPDIR, $ALIEN_ML_PATH_ROOTS), without '..'"
#define RT_PG_MSG_WALK "path is not reachable under its root (missing, inaccessible, or crosses a symlink)"
#define RT_PG_MSG_OPEN RT_PG_MSG_WALK
#define RT_PG_MSG_DENY "refusing a daemon-owned location (another session, the kernel cache) or a reserved/dot-file name"
#define RT_PG_MSG_REPLACE "refusing to replace an existing non-regular, symlinked or foreign-owned file"

typedef struct {
    int dirfd;
    char leaf[NAME_MAX + 1];
    bool unsafe;
    bool in_session;
    const RtState *owner;
} RtPathRef;

#if defined(__GNUC__) || defined(__clang__)
#define RT_PG_UNUSED __attribute__((unused))
#else
#define RT_PG_UNUSED
#endif

/* Pinned flat layouts matching struct-layout definitions in rt_path_wire_leaves.aln. */
typedef struct { int64_t slash_pos, leaf_off, leaf_len, flags; } RtPgPrecheck;
typedef struct { int64_t best_score, aux, span_s, span_e, span_imp; } RtPgRootHdr;
typedef struct { RtPgRootHdr hdr; char best_root[4096]; char scratch[4096]; } RtPgRootWork;
typedef struct {
    int64_t own_cap, leaf_cap, own_ht_cap, leaf_ht_cap, n_owners, nsess, free_leaf, hi_leaf;
    int64_t off_own_ht, off_owners, off_leaf_ht, off_leaves, slab_bytes;
} RtPgSessHdr;
typedef struct { uint64_t owner_id; int64_t leaf_head, count; } RtPgOwnerRec;
typedef struct {
    uint64_t owner_id;
    uint32_t pending, committed, own_prev, own_next, ht_prev, ht_next;
    char leaf[256];
} RtPgLeafNode;

_Static_assert(NAME_MAX == 255, "NAME_MAX must match 256-byte leaf slot");
_Static_assert(sizeof(RtPgPrecheck) == 32 && offsetof(RtPgPrecheck, flags) == 24, "RtPgPrecheck layout");
_Static_assert(sizeof(RtPgRootHdr) == 40 && offsetof(RtPgRootWork, best_root) == 40 &&
               offsetof(RtPgRootWork, scratch) == 4136 && sizeof(RtPgRootWork) == 8232, "RtPgRootWork layout");
_Static_assert(sizeof(RtPgSessHdr) == 104 && offsetof(RtPgSessHdr, own_cap) == 0 &&
                   offsetof(RtPgSessHdr, leaf_cap) == 8 && offsetof(RtPgSessHdr, n_owners) == 32 &&
                   offsetof(RtPgSessHdr, nsess) == 40 && offsetof(RtPgSessHdr, free_leaf) == 48 &&
                   offsetof(RtPgSessHdr, hi_leaf) == 56 && offsetof(RtPgSessHdr, off_owners) == 72 &&
                   offsetof(RtPgSessHdr, off_leaves) == 88 && sizeof(RtPgOwnerRec) == 24 &&
                   offsetof(RtPgOwnerRec, leaf_head) == 8 && offsetof(RtPgOwnerRec, count) == 16 &&
                   sizeof(RtPgLeafNode) == 288 && offsetof(RtPgLeafNode, committed) == 12 &&
                   offsetof(RtPgLeafNode, own_next) == 20 && offsetof(RtPgLeafNode, leaf) == 32,
               "RtPgSess slab layout");

#ifdef ALIEN_ML_HAVE_W2C_LEAVES
extern int64_t pg_as_normalize(const uint8_t *in, int64_t in_len, uint8_t *out, int64_t out_len);
extern int64_t pg_as_precheck(const uint8_t *p, int64_t plen, uint8_t *out, int64_t olen, int64_t pmax, int64_t nmax);
extern int64_t pg_as_next_comp(const uint8_t *r, int64_t rlen, uint8_t *c, int64_t clen, int64_t pos, int64_t nmax);
extern int64_t pg_as_try_root(const uint8_t *np, int64_t nlen, const uint8_t *cd, int64_t clen, uint8_t *w, int64_t wl);
extern int64_t pg_as_match_extra_roots(const uint8_t *np, int64_t nlen, const uint8_t *er, int64_t elen, uint8_t *w, int64_t wl);
extern int64_t pg_as_check_comp(const uint8_t *c, int64_t clen, int64_t uid, int64_t flags);
extern int64_t pg_as_reserved_leaf(const uint8_t *l, int64_t llen, int64_t in_sess);
extern int64_t pg_as_fmt_tmp_name(const uint8_t *l, int64_t llen, uint8_t *o, int64_t olen, int64_t pid, int64_t tag);
extern int64_t pg_as_sess_slab_bytes(int64_t own_cap, int64_t leaf_cap);
extern int64_t pg_as_sess_init(uint8_t *slab, int64_t slen, int64_t own_cap, int64_t leaf_cap);
extern int64_t pg_as_sess_rehash(const uint8_t *old_s, int64_t olen, uint8_t *new_s, int64_t nlen, int64_t nocap, int64_t nlcap);
extern int64_t pg_as_sess_find_owner(const uint8_t *slab, int64_t slen, int64_t owner_id);
extern int64_t pg_as_sess_op(uint8_t *slab, int64_t slen, const uint8_t *l, int64_t llen, int64_t owner_id, int64_t op);
extern int64_t pg_as_sess_remove_owner(uint8_t *slab, int64_t slen, int64_t owner_id);
#else
#error "ext/ml/rt_path_guard.h requires -DALIEN_ML_HAVE_W2C_LEAVES + rt_path_wire_leaves.o"
#endif

#ifndef ALIEN_ML_HAVE_W10B_PATH_CLUSTER_LEAVES
#error "ext/ml/rt_path_guard.h requires -DALIEN_ML_HAVE_W10B_PATH_CLUSTER_LEAVES + rt_w10b_path_cluster_leaves_a.o"
#endif
extern int64_t w10b_pg_slab_plan(int64_t has_slab, int64_t op_mode, int64_t code, const uint8_t *hdr, int64_t hlen,
                                 uint8_t *out, int64_t olen);
extern int64_t w10b_pg_collect_committed(const uint8_t *slab, int64_t slen, int64_t owner_slot, uint8_t *out_offs,
                                         int64_t olen);
extern int64_t w10b_pg_unsafe_dir(const uint8_t *path, int64_t plen, int64_t slash_pos, uint8_t *out_dir, int64_t olen);
extern int64_t w10b_pg_stat_step(const uint8_t *st_in, int64_t len);
extern int64_t w10b_pg_commit_verdict(int64_t flags);

static pthread_mutex_t g_rt_pg_sess_mu = PTHREAD_MUTEX_INITIALIZER;
static uint8_t *g_rt_pg_slab = NULL;
static int64_t g_rt_pg_slab_bytes = 0;
static size_t g_rt_pg_nsess = 0;

static bool rt_pg_sess_resize_locked(int64_t new_ocap, int64_t new_lcap) {
    int64_t nb = pg_as_sess_slab_bytes(new_ocap, new_lcap);
    if (nb <= 0) return false;
    uint8_t *ns = (uint8_t *)malloc((size_t)nb);
    if (!ns) return false;
    int64_t r = g_rt_pg_slab ? pg_as_sess_rehash(g_rt_pg_slab, g_rt_pg_slab_bytes, ns, nb, new_ocap, new_lcap)
                             : pg_as_sess_init(ns, nb, new_ocap, new_lcap);
    if (r != 0) { free(ns); return false; }
    free(g_rt_pg_slab);
    g_rt_pg_slab = ns;
    g_rt_pg_slab_bytes = nb;
    return true;
}

static bool rt_pg_slab_step_locked(int64_t mode, int64_t code) {
    int64_t pl[3] = {0, 0, 0};
    uint8_t z = 0;
    int64_t rc = w10b_pg_slab_plan(g_rt_pg_slab ? 1 : 0, mode, code, g_rt_pg_slab ? g_rt_pg_slab : &z,
                                   g_rt_pg_slab ? g_rt_pg_slab_bytes : 0, (uint8_t *)pl, (int64_t)sizeof(pl));
    if (mode == 0) {
        g_rt_pg_nsess = rc > 0 ? (size_t)rc : 0u;
        if (pl[0] == 1) { free(g_rt_pg_slab); g_rt_pg_slab = NULL; g_rt_pg_slab_bytes = 0; g_rt_pg_nsess = 0u; }
        else if (pl[0] == 2) (void)rt_pg_sess_resize_locked(pl[1], pl[2]);
        return true;
    }
    return rc >= 0 && (pl[0] != 2 || rt_pg_sess_resize_locked(pl[1], pl[2]));
}

static int64_t rt_pg_sess_call_locked(const RtState *owner, const char *leaf, int64_t op) {
    uint8_t z = 0;
    if (!g_rt_pg_slab) return w10b_pg_slab_plan(0, 2, op, &z, 0, &z, 0);
    size_t ll = leaf ? strlen(leaf) : 0u;
    return pg_as_sess_op(g_rt_pg_slab, g_rt_pg_slab_bytes, ll ? (const uint8_t *)leaf : &z,
                         (int64_t)ll, (int64_t)(uintptr_t)owner, op);
}

static bool rt_pg_sess_mut_locked(const RtState *owner, const char *leaf, int64_t op) {
    if (!g_rt_pg_slab && !rt_pg_slab_step_locked(1, -2)) return false;
    int64_t r = rt_pg_sess_call_locked(owner, leaf, op);
    for (int tries = 0; (r == -2 || r == -3) && tries < 2; ++tries) {
        if (!rt_pg_slab_step_locked(1, r)) return false;
        r = rt_pg_sess_call_locked(owner, leaf, op);
    }
    (void)rt_pg_slab_step_locked(0, 0);
    return r == 0;
}

RT_PG_UNUSED static size_t rt_pg_owner_count_locked(const RtState *owner) {
    return (size_t)rt_pg_sess_call_locked(owner, NULL, 6);
}
RT_PG_UNUSED static bool rt_pg_owner_quota_full_locked(const RtState *owner, const char *leaf) {
    return rt_pg_sess_call_locked(owner, leaf, 0) != 0;
}
RT_PG_UNUSED static bool rt_pg_reserve_session_locked(const RtState *owner, const char *leaf) {
    return rt_pg_sess_mut_locked(owner, leaf, 2);
}
RT_PG_UNUSED static bool rt_pg_register_session_locked(const RtState *owner, const char *leaf) {
    return rt_pg_sess_mut_locked(owner, leaf, 4);
}
RT_PG_UNUSED static void rt_pg_release_session_reservation(const RtState *owner, const char *leaf) {
    pthread_mutex_lock(&g_rt_pg_sess_mu);
    if (g_rt_pg_slab) { (void)rt_pg_sess_call_locked(owner, leaf, 3); (void)rt_pg_slab_step_locked(0, 0); }
    pthread_mutex_unlock(&g_rt_pg_sess_mu);
}
RT_PG_UNUSED static bool rt_pg_commit_session_reservation(const RtState *owner, const char *leaf, bool had_reservation) {
    pthread_mutex_lock(&g_rt_pg_sess_mu);
    bool ok = rt_pg_sess_mut_locked(owner, leaf, had_reservation ? 5 : 4);
    pthread_mutex_unlock(&g_rt_pg_sess_mu);
    return ok;
}
RT_PG_UNUSED static bool rt_pg_buckets_empty_locked(void) { return g_rt_pg_slab == NULL; }
RT_PG_UNUSED static size_t rt_pg_session_count(void) {
    pthread_mutex_lock(&g_rt_pg_sess_mu);
    size_t n = g_rt_pg_nsess;
    pthread_mutex_unlock(&g_rt_pg_sess_mu);
    return n;
}

RT_PG_UNUSED static void rt_pg_cleanup_session(RtState *st) {
    pthread_mutex_lock(&g_rt_pg_sess_mu);
    if (g_rt_pg_slab) {
        int64_t oid = (int64_t)(uintptr_t)st;
        int64_t sl = pg_as_sess_find_owner(g_rt_pg_slab, g_rt_pg_slab_bytes, oid);
        if (sl >= 0) {
            int64_t offs[128];
            int64_t n = w10b_pg_collect_committed(g_rt_pg_slab, g_rt_pg_slab_bytes, sl, (uint8_t *)offs,
                                                  (int64_t)sizeof(offs));
            for (int64_t i = 0; i < n; ++i) {
                const char *leaf = (const char *)(g_rt_pg_slab + offs[i]);
                struct stat sb;
                if (st->dir_fd >= 0 && fstatat(st->dir_fd, leaf, &sb, AT_SYMLINK_NOFOLLOW) == 0 && S_ISREG(sb.st_mode))
                    (void)unlinkat(st->dir_fd, leaf, 0);
            }
            (void)pg_as_sess_remove_owner(g_rt_pg_slab, g_rt_pg_slab_bytes, oid);
            (void)rt_pg_slab_step_locked(0, 0);
        }
    }
    pthread_mutex_unlock(&g_rt_pg_sess_mu);
}

RT_PG_UNUSED static void rt_pg_fork_drop_all(void) {
    pthread_mutex_lock(&g_rt_pg_sess_mu);
    free(g_rt_pg_slab); g_rt_pg_slab = NULL; g_rt_pg_slab_bytes = 0; g_rt_pg_nsess = 0u;
    pthread_mutex_unlock(&g_rt_pg_sess_mu);
}

static bool rt_pg_unsafe(void) { const char *v = getenv("ALIEN_ML_ALLOW_UNSAFE_PATHS"); return v && strcmp(v, "1") == 0; }
RT_PG_UNUSED static void rt_pg_release(RtPathRef *ref) { if (ref->dirfd >= 0) close(ref->dirfd); ref->dirfd = -1; }

static int64_t rt_pg_eval_stat(int fd, bool hs, const struct stat *ssb, bool hc, const struct stat *csb, bool wr) {
    struct stat cur;
    bool ok = fstat(fd, &cur) == 0;
    int64_t si[7] = {ok ? (int64_t)cur.st_dev : 0, ok ? (int64_t)cur.st_ino : 0, hs ? (int64_t)ssb->st_dev : 0,
                     hs ? (int64_t)ssb->st_ino : 0, hc ? (int64_t)csb->st_dev : 0, hc ? (int64_t)csb->st_ino : 0,
                     (hs ? 1 : 0) | (hc ? 2 : 0) | (wr ? 4 : 0) | (ok ? 8 : 0)};
    return w10b_pg_stat_step((const uint8_t *)si, (int64_t)sizeof(si));
}

RT_PG_UNUSED static bool rt_pg_resolve_n(const RtState *st, const char *path, size_t plen, bool for_write,
                                         RtPathRef *ref, const char **code, const char **msg) {
    ref->dirfd = -1; ref->leaf[0] = '\0'; ref->unsafe = rt_pg_unsafe(); ref->in_session = false; ref->owner = st;
    *code = "ERR_INVALID_ARG"; *msg = RT_PG_MSG_POLICY;
    RtPgPrecheck pre;
    if (!path || plen == 0 || plen >= PATH_MAX ||
        pg_as_precheck((const uint8_t *)path, (int64_t)plen, (uint8_t *)&pre, (int64_t)sizeof(pre),
                       PATH_MAX, NAME_MAX) != 0) return false;
    const char *leaf = path + pre.leaf_off;
    size_t leaf_len = (size_t)pre.leaf_len;
    if (ref->unsafe) {
        char dir[PATH_MAX];
        if (w10b_pg_unsafe_dir((const uint8_t *)path, (int64_t)plen, pre.slash_pos, (uint8_t *)dir,
                               (int64_t)sizeof(dir)) <= 0) return false;
        int fd = open(dir, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
        if (fd < 0) { *code = "ERR_IO"; *msg = RT_PG_MSG_WALK; return false; }
        ref->dirfd = fd; memcpy(ref->leaf, leaf, leaf_len); ref->leaf[leaf_len] = '\0';
        *code = *msg = NULL; return true;
    }
    char norm[PATH_MAX];
    const char *rest; size_t rest_len; int fd;
    if ((pre.flags & 1) == 0) {
        if (st->dir_fd < 0 || (pre.flags & 2) != 0) return false;
        fd = fcntl(st->dir_fd, F_DUPFD_CLOEXEC, 0);
        if (fd < 0) { *code = "ERR_IO"; *msg = RT_PG_MSG_WALK; return false; }
        rest = path; rest_len = plen;
    } else {
        int64_t nlen = pg_as_normalize((const uint8_t *)path, (int64_t)plen, (uint8_t *)norm, sizeof(norm));
        if (nlen <= 1) return false;
        RtPgRootWork rw; memset(&rw.hdr, 0, sizeof(rw.hdr));
        const char *td = getenv("TMPDIR");
        const char *cands[3] = {st->session_dir[0] ? st->session_dir : NULL, "/tmp", (td && td[0] == '/') ? td : NULL};
        int64_t ncand = 0;
        for (int i = 0; i < 3; ++i) {
            if (!cands[i]) continue;
            rw.hdr.aux = 1;
            (void)pg_as_try_root((const uint8_t *)norm, nlen, (const uint8_t *)cands[i], (int64_t)strlen(cands[i]),
                                 (uint8_t *)&rw, (int64_t)sizeof(rw));
            ncand++;
        }
        const char *er = getenv("ALIEN_ML_PATH_ROOTS");
        if (er) {
            rw.hdr.aux = ncand;
            (void)pg_as_match_extra_roots((const uint8_t *)norm, nlen, (const uint8_t *)er, (int64_t)strlen(er),
                                          (uint8_t *)&rw, (int64_t)sizeof(rw));
        }
        if (rw.hdr.best_score <= 0) return false;
        fd = open(rw.best_root, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
        if (fd < 0) { *code = "ERR_IO"; *msg = RT_PG_MSG_WALK; return false; }
        rest = norm + rw.hdr.best_score; rest_len = (size_t)(nlen - rw.hdr.best_score);
    }
    struct stat sess_sb, cache_sb;
    bool hs = st->dir_fd >= 0 && fstat(st->dir_fd, &sess_sb) == 0;
    bool hc = st->cache_dir[0] && stat(st->cache_dir, &cache_sb) == 0 && S_ISDIR(cache_sb.st_mode);
    bool denied = (rt_pg_eval_stat(fd, hs, &sess_sb, hc, &cache_sb, for_write) & 8) != 0;
    int64_t pos = 0, nx;
    char comp[NAME_MAX + 1];
    uint8_t z = 0;
    while ((nx = pg_as_next_comp(rest_len ? (const uint8_t *)rest : &z, (int64_t)rest_len, (uint8_t *)comp,
                                 (int64_t)sizeof(comp), pos, NAME_MAX)) > 0) {
        int nfd = openat(fd, comp, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
        close(fd);
        if (nfd < 0) { *code = "ERR_IO"; *msg = RT_PG_MSG_WALK; return false; }
        fd = nfd;
        int64_t fl = rt_pg_eval_stat(fd, hs, &sess_sb, hc, &cache_sb, for_write);
        int64_t ver = pg_as_check_comp((const uint8_t *)comp, (int64_t)strlen(comp), (int64_t)(unsigned)getuid(), fl & 7);
        if (ver == 1) { close(fd); *code = "ERR_INVALID_ARG"; *msg = RT_PG_MSG_DENY; return false; }
        if (ver == 2) denied = true;
        pos = nx;
    }
    if (nx < 0) { close(fd); return false; }
    bool in_sess = (rt_pg_eval_stat(fd, hs, &sess_sb, hc, &cache_sb, for_write) & 1) != 0;
    ref->in_session = in_sess;
    if (for_write && (denied || pg_as_reserved_leaf((const uint8_t *)leaf, (int64_t)leaf_len, in_sess ? 1 : 0) != 0)) {
        close(fd); *code = "ERR_INVALID_ARG"; *msg = RT_PG_MSG_DENY; return false;
    }
    ref->dirfd = fd; memcpy(ref->leaf, leaf, leaf_len); ref->leaf[leaf_len] = '\0';
    *code = *msg = NULL; return true;
}

RT_PG_UNUSED static bool rt_pg_resolve(const RtState *st, const char *path, bool for_write, RtPathRef *ref,
                                       const char **code, const char **msg) {
    return rt_pg_resolve_n(st, path, path ? strlen(path) : 0u, for_write, ref, code, msg);
}

RT_PG_UNUSED static int rt_pg_open_read(const RtPathRef *ref) {
    return openat(ref->dirfd, ref->leaf, O_RDONLY | O_CLOEXEC | O_NONBLOCK | (ref->unsafe ? 0 : O_NOFOLLOW));
}

RT_PG_UNUSED static int rt_pg_create_tmp(const RtPathRef *ref, unsigned long long tag, char *tmp, size_t tmpsz) {
    if (pg_as_fmt_tmp_name((const uint8_t *)ref->leaf, (int64_t)strlen(ref->leaf), (uint8_t *)tmp, (int64_t)tmpsz,
                           (int64_t)(long)getpid(), (int64_t)tag) <= 0)
        return -1;
    return openat(ref->dirfd, tmp, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600);
}

RT_PG_UNUSED static bool rt_pg_commit_tmp(const RtPathRef *ref, const char *tmp, const char **msg) {
    static const char *const errs[5] = {
        NULL,
        RT_PG_MSG_REPLACE,
        RT_PG_MSG_WALK,
        "too many files in the session directory (64); use a path under an allowed root",
        "out of memory tracking session directory files",
    };
    pthread_mutex_lock(&g_rt_pg_sess_mu);
    int64_t fl = (ref->unsafe ? 1 : 0);
    if (ref->in_session) {
        if (rt_pg_owner_quota_full_locked(ref->owner, ref->leaf)) {
            fl |= 64;
        } else if ((!g_rt_pg_slab || rt_pg_sess_call_locked(ref->owner, ref->leaf, 1) != 0) &&
                   !rt_pg_slab_step_locked(1, 0)) {
            fl |= 128;
        }
    }
    struct stat sb;
    if ((fl & 192) == 0) {
        if (!ref->unsafe) {
            int fsrc = fstatat(ref->dirfd, ref->leaf, &sb, AT_SYMLINK_NOFOLLOW);
            if (fsrc == 0) fl |= 2 | (S_ISREG(sb.st_mode) ? 4 : 0) | (sb.st_uid == geteuid() ? 8 : 0);
            else if (errno == ENOENT) fl |= 16;
        }
        if (w10b_pg_commit_verdict(fl | 32) == 0 && renameat(ref->dirfd, tmp, ref->dirfd, ref->leaf) == 0) fl |= 32;
    }
    int64_t v = w10b_pg_commit_verdict(fl);
    if (v == 0 && ref->in_session) (void)rt_pg_sess_call_locked(ref->owner, ref->leaf, 4);
    if ((fl & 192) == 0) (void)rt_pg_slab_step_locked(0, 0);
    pthread_mutex_unlock(&g_rt_pg_sess_mu);
    if (v != 0) {
        unlinkat(ref->dirfd, tmp, 0);
        *msg = errs[v];
        return false;
    }
    return true;
}

#endif /* ALIEN_ML_RT_PATH_GUARD_H */
