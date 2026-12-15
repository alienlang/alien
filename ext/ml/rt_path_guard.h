#ifndef ALIEN_ML_RT_PATH_GUARD_H
#define ALIEN_ML_RT_PATH_GUARD_H

/*
 * Confinement for the Wave 3 verbs that read or write files at client-chosen paths
 * (SAFETENSORS_OPEN, SAFETENSORS_SAVE_BEGIN/COMMIT, PROF_EXPORT_CHROME).
 *
 * Unless the daemon runs with ALIEN_ML_ALLOW_UNSAFE_PATHS=1:
 *   - A relative path resolves beneath the session directory (st->dir_fd).
 *   - An absolute path must lie lexically beneath an allowed root: the session directory, /tmp, $TMPDIR (ignored
 *     when it names "/"), or an absolute entry of the colon-separated $ALIEN_ML_PATH_ROOTS (only these may name
 *     "/"). This is decided before any filesystem access,
 *     and every rejection uses the same message, so the reply says nothing about what exists outside the roots.
 *   - Empty names, ".." components and trailing slashes are refused.
 *   - The root is opened as configured. Every directory below it is opened with openat(..., O_NOFOLLOW), and the
 *     leaf is opened with O_NOFOLLOW relative to the final directory fd, so a symlink anywhere below the root is
 *     refused and nothing can change between the check and the use.
 *   - Writers create a hidden temp file in the destination directory with O_CREAT|O_EXCL|O_NOFOLLOW at mode 0600.
 *     They renameat() it over the leaf only when the leaf is absent, or is a regular file owned by the daemon's
 *     euid.
 *   - Reads and writes are refused inside other daemons' session directories ("alien-ml-<uid>-*",
 *     ".alien-ml-init-*"), whose upload blobs are private to that session.
 *   - Writes are also refused into any alien-ml kernel cache directory (ours by inode, any "alien-ml-cache-*" by name:
 *     cached kernels are dlopen'ed by later daemons), into our own session directory's reserved names (rt.sock, b_<n>.bin), and to leaves that begin
 *     with '.' (this covers every session's ".lock").
 *   - Files written into the session directory itself are session scoped and removed at daemon teardown.
 *   - Inside the roots, failures to reach or open a file (missing directory or leaf, permission denied, symlink, not a
 *     directory) all collapse into one message, so the reply is not an existence or permission oracle for files the
 *     daemon cannot open. A file the daemon can open is then judged by its content (type, size, format), as before.
 * With ALIEN_ML_ALLOW_UNSAFE_PATHS=1 the pre-confinement behaviour returns: any path, symlinks followed, and
 * existing files replaced regardless of type or owner. Writes still go through an exclusive 0600 temp file plus
 * rename.
 */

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

#define RT_PG_MSG_POLICY "path must be relative to the session dir or under an allowed root (session dir, /tmp, " \
                         "$TMPDIR, $ALIEN_ML_PATH_ROOTS), without '..'"
#define RT_PG_MSG_WALK "path is not reachable under its root (missing, inaccessible, or crosses a symlink)"
/* Use RT_PG_MSG_OPEN for a failed leaf open too, so a missing directory and a missing leaf look the same. */
#define RT_PG_MSG_OPEN RT_PG_MSG_WALK
#define RT_PG_MSG_DENY "refusing a daemon-owned location (another session, the kernel cache) or a reserved/dot-file name"
#define RT_PG_MSG_REPLACE "refusing to replace an existing non-regular, symlinked or foreign-owned file"

typedef struct {
    int dirfd;               /* parent directory of the leaf (owned; -1 when unset) */
    char leaf[NAME_MAX + 1]; /* final path component */
    bool unsafe;             /* ALIEN_ML_ALLOW_UNSAFE_PATHS: legacy semantics */
    bool in_session;         /* the parent directory is the session's own directory */
    const RtState *owner;    /* owning runtime state for session-scoped file tracking */
} RtPathRef;

#if defined(__GNUC__) || defined(__clang__)
#define RT_PG_UNUSED __attribute__((unused))
#else
#define RT_PG_UNUSED
#endif

/* Files written into the session directory itself are session-scoped: they are removed at teardown
 * (rt_pg_cleanup_session, called from rt_safetensors_teardown before the session dir is rmdir'ed), so a client
 * cannot leak them or keep the session directory from being removed. Entries are indexed by owner hash bucket
 * (each owner holds <= RT_PG_MAX_SESSION_FILES = 64 nodes) so lookup, quota counting, and cleanup are strictly
 * O(owner_entries <= 64) = O(1) bounded regardless of concurrent session count. */
#define RT_PG_MAX_SESSION_FILES 64
#define RT_PG_OWNER_BUCKETS 128
typedef struct RtPgSessNode {
    char leaf[NAME_MAX + 1];
    uint32_t pending; /* active in-flight reservations (e.g. staging/writing async checkpoints) */
    bool committed;   /* true once committed on disk and owed cleanup at teardown */
    struct RtPgSessNode *next;
} RtPgSessNode;

typedef struct RtPgOwnerBucket {
    const RtState *owner;
    size_t count;
    RtPgSessNode *head;
    struct RtPgOwnerBucket *next;
} RtPgOwnerBucket;

static pthread_mutex_t g_rt_pg_sess_mu = PTHREAD_MUTEX_INITIALIZER;
static RtPgOwnerBucket *g_rt_pg_buckets[RT_PG_OWNER_BUCKETS] = {0};
static size_t g_rt_pg_nsess = 0;

static size_t rt_pg_owner_hash(const RtState *owner) {
    uintptr_t x = (uintptr_t)owner;
    x ^= x >> 16;
    x *= (uintptr_t)0x9e3779b97f4a7c15ULL;
    x ^= x >> 32;
    return (size_t)(x & (RT_PG_OWNER_BUCKETS - 1u));
}

static RtPgOwnerBucket *rt_pg_owner_find_locked(const RtState *owner) {
    for (RtPgOwnerBucket *ob = g_rt_pg_buckets[rt_pg_owner_hash(owner)]; ob != NULL; ob = ob->next) {
        if (ob->owner == owner) return ob;
    }
    return NULL;
}

static RtPgOwnerBucket *rt_pg_owner_get_or_create_locked(const RtState *owner) {
    RtPgOwnerBucket *ob = rt_pg_owner_find_locked(owner);
    if (ob != NULL) return ob;
    ob = (RtPgOwnerBucket *)calloc(1, sizeof(*ob));
    if (ob == NULL) return NULL;
    size_t b = rt_pg_owner_hash(owner);
    ob->owner = owner;
    ob->next = g_rt_pg_buckets[b];
    g_rt_pg_buckets[b] = ob;
    return ob;
}

static void rt_pg_owner_remove_if_empty_locked(const RtState *owner) {
    size_t b = rt_pg_owner_hash(owner);
    RtPgOwnerBucket **pp = &g_rt_pg_buckets[b];
    while (*pp != NULL) {
        if ((*pp)->owner == owner) {
            if ((*pp)->count == 0u && (*pp)->head == NULL) {
                RtPgOwnerBucket *dead = *pp;
                *pp = dead->next;
                free(dead);
            }
            return;
        }
        pp = &(*pp)->next;
    }
}

static RtPgSessNode *rt_pg_session_find_locked(RtPgOwnerBucket *ob, const char *leaf) {
    if (!ob) return NULL;
    for (RtPgSessNode *nd = ob->head; nd != NULL; nd = nd->next) {
        if (strcmp(nd->leaf, leaf) == 0) return nd;
    }
    return NULL;
}

RT_PG_UNUSED static size_t rt_pg_owner_count_locked(const RtState *owner) {
    RtPgOwnerBucket *ob = rt_pg_owner_find_locked(owner);
    return ob ? ob->count : 0u;
}

/* Returns true iff registering leaf for owner would exceed owner's 64-file session-dir quota
 * (counting both committed files and active pending reservations). */
RT_PG_UNUSED static bool rt_pg_owner_quota_full_locked(const RtState *owner, const char *leaf) {
    RtPgOwnerBucket *ob = rt_pg_owner_find_locked(owner);
    if (!ob) return false;
    if (rt_pg_session_find_locked(ob, leaf) != NULL) return false;
    return ob->count >= RT_PG_MAX_SESSION_FILES;
}

/* Reserves a session-dir quota slot for (owner, leaf) before staging/async writes begin. */
RT_PG_UNUSED static bool rt_pg_reserve_session_locked(const RtState *owner, const char *leaf) {
    RtPgOwnerBucket *ob = rt_pg_owner_get_or_create_locked(owner);
    if (!ob) return false;
    RtPgSessNode *nd = rt_pg_session_find_locked(ob, leaf);
    if (nd != NULL) {
        if (nd->pending == UINT32_MAX) return false;
        nd->pending++;
        return true;
    }
    if (ob->count >= RT_PG_MAX_SESSION_FILES) {
        rt_pg_owner_remove_if_empty_locked(owner);
        return false;
    }
    nd = (RtPgSessNode *)calloc(1, sizeof(*nd));
    if (!nd) {
        rt_pg_owner_remove_if_empty_locked(owner);
        return false;
    }
    memcpy(nd->leaf, leaf, strlen(leaf) + 1);
    nd->pending = 1u;
    nd->committed = false;
    nd->next = ob->head;
    ob->head = nd;
    ob->count++;
    g_rt_pg_nsess++;
    return true;
}

/* Releases a previously acquired reservation (e.g. on abort or failed write). Frees owner bucket if empty. */
RT_PG_UNUSED static void rt_pg_release_session_reservation(const RtState *owner, const char *leaf) {
    pthread_mutex_lock(&g_rt_pg_sess_mu);
    RtPgOwnerBucket *ob = rt_pg_owner_find_locked(owner);
    if (ob != NULL) {
        RtPgSessNode **pp = &ob->head;
        while (*pp != NULL) {
            if (strcmp((*pp)->leaf, leaf) == 0) {
                RtPgSessNode *nd = *pp;
                if (nd->pending > 0u) nd->pending--;
                if (!nd->committed && nd->pending == 0u) {
                    *pp = nd->next;
                    free(nd);
                    ob->count--;
                    g_rt_pg_nsess--;
                    rt_pg_owner_remove_if_empty_locked(owner);
                }
                break;
            }
            pp = &(*pp)->next;
        }
    }
    pthread_mutex_unlock(&g_rt_pg_sess_mu);
}

/* Registers leaf under owner's session-dir tracking list (O(owner_entries <= 64)). */
RT_PG_UNUSED static bool rt_pg_register_session_locked(const RtState *owner, const char *leaf) {
    RtPgOwnerBucket *ob = rt_pg_owner_get_or_create_locked(owner);
    if (!ob) return false;
    RtPgSessNode *nd = rt_pg_session_find_locked(ob, leaf);
    if (nd != NULL) {
        nd->committed = true;
        return true;
    }
    if (ob->count >= RT_PG_MAX_SESSION_FILES) {
        rt_pg_owner_remove_if_empty_locked(owner);
        return false;
    }
    nd = (RtPgSessNode *)calloc(1, sizeof(*nd));
    if (!nd) {
        rt_pg_owner_remove_if_empty_locked(owner);
        return false;
    }
    memcpy(nd->leaf, leaf, strlen(leaf) + 1);
    nd->pending = 0u;
    nd->committed = true;
    nd->next = ob->head;
    ob->head = nd;
    ob->count++;
    g_rt_pg_nsess++;
    return true;
}

/* Atomically converts a reserved slot into a committed session-dir entry (or registers directly if unreserved). */
RT_PG_UNUSED static bool rt_pg_commit_session_reservation(const RtState *owner, const char *leaf, bool had_reservation) {
    pthread_mutex_lock(&g_rt_pg_sess_mu);
    RtPgOwnerBucket *ob = rt_pg_owner_find_locked(owner);
    RtPgSessNode *nd = rt_pg_session_find_locked(ob, leaf);
    bool ok = false;
    if (nd != NULL) {
        nd->committed = true;
        if (had_reservation && nd->pending > 0u) nd->pending--;
        ok = true;
    } else {
        ok = rt_pg_register_session_locked(owner, leaf);
    }
    pthread_mutex_unlock(&g_rt_pg_sess_mu);
    return ok;
}

RT_PG_UNUSED static bool rt_pg_buckets_empty_locked(void) {
    for (size_t b = 0; b < RT_PG_OWNER_BUCKETS; ++b) {
        if (g_rt_pg_buckets[b] != NULL) return false;
    }
    return true;
}

RT_PG_UNUSED static size_t rt_pg_session_count(void) {
    pthread_mutex_lock(&g_rt_pg_sess_mu);
    size_t n = g_rt_pg_nsess;
    pthread_mutex_unlock(&g_rt_pg_sess_mu);
    return n;
}

RT_PG_UNUSED static void rt_pg_cleanup_session(RtState *st) {
    pthread_mutex_lock(&g_rt_pg_sess_mu);
    size_t b = rt_pg_owner_hash(st);
    RtPgOwnerBucket **pp = &g_rt_pg_buckets[b];
    RtPgOwnerBucket *ob = NULL;
    while (*pp != NULL) {
        if ((*pp)->owner == st) {
            ob = *pp;
            *pp = ob->next;
            break;
        }
        pp = &(*pp)->next;
    }
    if (ob != NULL) {
        RtPgSessNode *nd = ob->head;
        while (nd != NULL) {
            RtPgSessNode *next = nd->next;
            struct stat sb;
            if (nd->committed && st->dir_fd >= 0 &&
                fstatat(st->dir_fd, nd->leaf, &sb, AT_SYMLINK_NOFOLLOW) == 0 &&
                S_ISREG(sb.st_mode)) {
                (void)unlinkat(st->dir_fd, nd->leaf, 0);
            }
            free(nd);
            nd = next;
        }
        if (g_rt_pg_nsess >= ob->count) g_rt_pg_nsess -= ob->count;
        else g_rt_pg_nsess = 0u;
        free(ob);
    }
    pthread_mutex_unlock(&g_rt_pg_sess_mu);
}

/* Drops and frees all inherited session-file entries in a fork() child without unlinking parent files.
 * Called lazily from ffi_fork_drop_inherited() on normal post-fork entry (not inside a signal/atfork handler). */
RT_PG_UNUSED static void rt_pg_fork_drop_all(void) {
    pthread_mutex_lock(&g_rt_pg_sess_mu);
    for (size_t b = 0; b < RT_PG_OWNER_BUCKETS; ++b) {
        RtPgOwnerBucket *ob = g_rt_pg_buckets[b];
        g_rt_pg_buckets[b] = NULL;
        while (ob != NULL) {
            RtPgOwnerBucket *onext = ob->next;
            RtPgSessNode *nd = ob->head;
            while (nd != NULL) {
                RtPgSessNode *nnext = nd->next;
                free(nd);
                nd = nnext;
            }
            free(ob);
            ob = onext;
        }
    }
    g_rt_pg_nsess = 0u;
    pthread_mutex_unlock(&g_rt_pg_sess_mu);
}

static bool rt_pg_unsafe(void) {
    const char *v = getenv("ALIEN_ML_ALLOW_UNSAFE_PATHS");
    return v && strcmp(v, "1") == 0;
}

RT_PG_UNUSED static void rt_pg_release(RtPathRef *ref) {
    if (ref->dirfd >= 0) close(ref->dirfd);
    ref->dirfd = -1;
}

/* Lexically normalizes an absolute path into out: collapses repeated '/', drops "." components, and strips a
 * trailing '/'. Fails on a relative path, on any ".." component, or on overflow. "/" stays "/". */
static bool rt_pg_normalize(const char *in, size_t in_len, char *out, size_t outsz) {
    if (in_len == 0 || in[0] != '/' || outsz < 2) return false;
    size_t o = 0, i = 0;
    while (i < in_len) {
        while (i < in_len && in[i] == '/') ++i;
        size_t start = i;
        while (i < in_len && in[i] != '/') ++i;
        size_t n = i - start;
        if (n == 0 || (n == 1 && in[start] == '.')) continue;
        if (n == 2 && in[start] == '.' && in[start + 1] == '.') return false;
        if (o + 1 + n + 1 > outsz) return false;
        out[o++] = '/';
        memcpy(out + o, in + start, n);
        o += n;
    }
    if (o == 0) out[o++] = '/';
    out[o] = '\0';
    return true;
}

static bool rt_pg_same_file(const struct stat *a, const struct stat *b) {
    return a->st_dev == b->st_dev && a->st_ino == b->st_ino;
}

/* Returns the length of the longest allowed root that is a component-wise prefix of the normalized absolute path
 * p (0 when none matches), and copies that root into root. Root "/" matches every absolute path. */
static size_t rt_pg_match_root(const RtState *st, const char *p, char *root, size_t rootsz) {
    const char *cands[RT_PG_MAX_ROOTS];
    size_t ncand = 0, implicit = 0;
    if (st->session_dir[0]) cands[ncand++] = st->session_dir;
    cands[ncand++] = "/tmp";
    const char *tmpdir = getenv("TMPDIR");
    if (tmpdir && tmpdir[0] == '/') cands[ncand++] = tmpdir;
    /* Candidates before this index are implicit roots. Only an explicit $ALIEN_ML_PATH_ROOTS entry may grant the
     * whole filesystem: a TMPDIR of "/", "//" or "/." used to normalize to root "/" and silently void the
     * confinement (persist-asan C4 L-R2). */
    implicit = ncand;
    char extra[4096];
    const char *roots = getenv("ALIEN_ML_PATH_ROOTS");
    if (roots && strlen(roots) < sizeof(extra)) {
        memcpy(extra, roots, strlen(roots) + 1);
        char *save = NULL;
        for (char *tok = strtok_r(extra, ":", &save); tok && ncand < RT_PG_MAX_ROOTS; tok = strtok_r(NULL, ":", &save)) {
            if (tok[0] == '/') cands[ncand++] = tok;
        }
    }
    size_t best = 0;
    char norm[PATH_MAX];
    for (size_t i = 0; i < ncand; ++i) {
        if (!rt_pg_normalize(cands[i], strlen(cands[i]), norm, sizeof(norm))) continue;
        size_t rl = strlen(norm);
        if (rl == 1 && i < implicit) continue;
        bool match = rl == 1 ? true : (strncmp(p, norm, rl) == 0 && p[rl] == '/');
        size_t score = rl == 1 ? 1 : rl + 1;
        if (match && score > best && rl < rootsz) {
            best = score;
            memcpy(root, norm, rl + 1);
        }
    }
    return best;
}

/* Leaf names a writer may not create or replace. In our own session directory these are the daemon's socket,
 * shared-memory RPC ring, bulk-IO transfer/arena files, and upload blobs. Everywhere, any dot-file is refused,
 * which covers every session's ".lock" and our temp files. */
static bool rt_pg_reserved_leaf(const char *leaf, bool in_session_dir) {
    if (leaf[0] == '.') return true;
    if (!in_session_dir) return false;
    if (strcmp(leaf, "rt.sock") == 0 || strcmp(leaf, "rpc.shm") == 0 ||
        strcmp(leaf, "bulk-in.bin") == 0 || strcmp(leaf, "bulk-out.bin") == 0 ||
        strcmp(leaf, "bulk-arena-in.bin") == 0 || strcmp(leaf, "bulk-arena-out.bin") == 0) {
        return true;
    }
    size_t n = strlen(leaf);
    if (n > 6 && strncmp(leaf, "b_", 2) == 0 && strcmp(leaf + n - 4, ".bin") == 0) return true;
    return n > 15 && strncmp(leaf, "bulk-ulbuf-", 11) == 0 && strcmp(leaf + n - 4, ".bin") == 0;
}

/* Resolves path for reading (for_write=false) or for atomic replacement (for_write=true). On success ref->dirfd is
 * the leaf's parent directory and ref->leaf its name. On failure fills code/msg with a fixed message that does not
 * depend on what exists on disk, and returns false. */
RT_PG_UNUSED static bool rt_pg_resolve(const RtState *st, const char *path, bool for_write, RtPathRef *ref,
                                       const char **code, const char **msg) {
    ref->dirfd = -1;
    ref->leaf[0] = '\0';
    ref->unsafe = rt_pg_unsafe();
    ref->in_session = false;
    ref->owner = st;
    *code = "ERR_INVALID_ARG";
    *msg = RT_PG_MSG_POLICY;
    size_t plen = strlen(path);
    if (plen == 0 || plen >= PATH_MAX || path[plen - 1] == '/') return false;

    /* The leaf is the last component. Its parent text is everything before the last '/'. */
    const char *slash = strrchr(path, '/');
    const char *leaf = slash ? slash + 1 : path;
    size_t leaf_len = strlen(leaf);
    if (leaf_len == 0 || leaf_len > NAME_MAX || strcmp(leaf, ".") == 0 || strcmp(leaf, "..") == 0) return false;

    if (ref->unsafe) {
        char dir[PATH_MAX];
        if (!slash) {
            snprintf(dir, sizeof(dir), ".");
        } else if (slash == path) {
            snprintf(dir, sizeof(dir), "/");
        } else {
            memcpy(dir, path, (size_t)(slash - path));
            dir[slash - path] = '\0';
        }
        int fd = open(dir, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
        if (fd < 0) {
            *code = "ERR_IO";
            *msg = RT_PG_MSG_WALK;
            return false;
        }
        ref->dirfd = fd;
        memcpy(ref->leaf, leaf, leaf_len + 1);
        *code = *msg = NULL;
        return true;
    }

    /* Choose the root and the relative remainder. */
    char norm[PATH_MAX];
    const char *rest;
    int fd;
    if (path[0] != '/') {
        if (st->dir_fd < 0) return false;
        for (const char *c = path; *c;) { /* reject ".." anywhere in a relative path */
            const char *e = strchr(c, '/');
            size_t n = e ? (size_t)(e - c) : strlen(c);
            if (n == 2 && c[0] == '.' && c[1] == '.') return false;
            c += n + (e ? 1 : 0);
        }
        fd = fcntl(st->dir_fd, F_DUPFD_CLOEXEC, 0);
        if (fd < 0) {
            *code = "ERR_IO";
            *msg = RT_PG_MSG_WALK;
            return false;
        }
        rest = path;
    } else {
        if (!rt_pg_normalize(path, plen, norm, sizeof(norm)) || strcmp(norm, "/") == 0) return false;
        char root[PATH_MAX];
        size_t skip = rt_pg_match_root(st, norm, root, sizeof(root));
        if (skip == 0) return false;
        /* The root itself is trusted configuration: it is opened by name, so a symlinked /tmp still works. */
        fd = open(root, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
        if (fd < 0) {
            *code = "ERR_IO";
            *msg = RT_PG_MSG_WALK;
            return false;
        }
        rest = norm + skip;
    }

    struct stat sess_sb, cache_sb, cur_sb;
    bool have_sess = st->dir_fd >= 0 && fstat(st->dir_fd, &sess_sb) == 0;
    bool have_cache = st->cache_dir[0] && stat(st->cache_dir, &cache_sb) == 0 && S_ISDIR(cache_sb.st_mode);
    bool denied = false;
    char sess_prefix[48];
    snprintf(sess_prefix, sizeof(sess_prefix), "alien-ml-%u-", (unsigned)getuid());
    if (for_write && have_cache && fstat(fd, &cur_sb) == 0 && rt_pg_same_file(&cur_sb, &cache_sb)) denied = true;

    /* Walk every directory component below the root without following symlinks. */
    const char *c = rest;
    for (;;) {
        while (*c == '/') ++c;
        const char *e = strchr(c, '/');
        if (!e) break; /* c is the leaf */
        size_t n = (size_t)(e - c);
        if (n == 0 || (n == 1 && c[0] == '.')) {
            c = e + 1;
            continue;
        }
        char comp[NAME_MAX + 1];
        if (n > NAME_MAX || (n == 2 && c[0] == '.' && c[1] == '.')) {
            close(fd);
            return false;
        }
        memcpy(comp, c, n);
        comp[n] = '\0';
        int nfd = openat(fd, comp, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
        close(fd);
        if (nfd < 0) {
            *code = "ERR_IO";
            *msg = RT_PG_MSG_WALK;
            return false;
        }
        fd = nfd;
        if (fstat(fd, &cur_sb) == 0) {
            bool is_sess = have_sess && rt_pg_same_file(&cur_sb, &sess_sb);
            bool is_cache = have_cache && rt_pg_same_file(&cur_sb, &cache_sb);
            /* Another daemon's session dir (alien-ml-<uid>-<pid>-<nonce>, or its .alien-ml-init- template). */
            bool foreign = !is_sess && (strncmp(comp, sess_prefix, strlen(sess_prefix)) == 0 ||
                                        strncmp(comp, ".alien-ml-init-", 15) == 0);
            if (foreign) {
                close(fd);
                *code = "ERR_INVALID_ARG";
                *msg = RT_PG_MSG_DENY;
                return false;
            }
            if (for_write && (is_cache || strncmp(comp, "alien-ml-cache-", 15) == 0)) denied = true;
        }
        c = e + 1;
    }
    bool in_sess = have_sess && fstat(fd, &cur_sb) == 0 && rt_pg_same_file(&cur_sb, &sess_sb);
    ref->in_session = in_sess;
    if (for_write) {
        if (denied || rt_pg_reserved_leaf(leaf, in_sess)) {
            close(fd);
            *code = "ERR_INVALID_ARG";
            *msg = RT_PG_MSG_DENY;
            return false;
        }
    }
    ref->dirfd = fd;
    memcpy(ref->leaf, leaf, leaf_len + 1);
    *code = *msg = NULL;
    return true;
}

/* Length-bounded variant of rt_pg_resolve that explicitly rejects embedded NUL bytes. */
RT_PG_UNUSED static bool rt_pg_resolve_n(const RtState *st, const char *path, size_t plen, bool for_write,
                                         RtPathRef *ref, const char **code, const char **msg) {
    if (!path || plen == 0 || plen >= PATH_MAX || memchr(path, '\0', plen) != NULL) {
        ref->dirfd = -1;
        ref->leaf[0] = '\0';
        ref->unsafe = rt_pg_unsafe();
        ref->in_session = false;
        ref->owner = st;
        *code = "ERR_INVALID_ARG";
        *msg = RT_PG_MSG_POLICY;
        return false;
    }
    char copy[PATH_MAX];
    memcpy(copy, path, plen);
    copy[plen] = '\0';
    return rt_pg_resolve(st, copy, for_write, ref, code, msg);
}

/* Opens a resolved leaf read-only (O_NONBLOCK so a FIFO cannot wedge the daemon). Returns the fd or -1. */
RT_PG_UNUSED static int rt_pg_open_read(const RtPathRef *ref) {
    int flags = O_RDONLY | O_CLOEXEC | O_NONBLOCK | (ref->unsafe ? 0 : O_NOFOLLOW);
    return openat(ref->dirfd, ref->leaf, flags);
}

/* Creates the hidden temp file ".<leaf-prefix>.alien-tmp.<pid>.<tag>" next to the leaf (exclusive, 0600). Writes
 * its name to tmp and returns the fd, or -1. */
RT_PG_UNUSED static int rt_pg_create_tmp(const RtPathRef *ref, unsigned long long tag, char *tmp, size_t tmpsz) {
    int n = snprintf(tmp, tmpsz, ".%.32s.alien-tmp.%ld.%llu", ref->leaf, (long)getpid(), tag);
    if (n < 0 || (size_t)n >= tmpsz || (size_t)n > NAME_MAX) return -1;
    return openat(ref->dirfd, tmp, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600);
}

/* Atomically replaces the leaf with tmp. In confined mode the leaf must be absent or a regular file owned by our
 * euid. On failure the temp file is removed and msg says why (without errno detail). */
RT_PG_UNUSED static bool rt_pg_commit_tmp(const RtPathRef *ref, const char *tmp, const char **msg) {
    pthread_mutex_lock(&g_rt_pg_sess_mu);
    RtPgOwnerBucket *ob = ref->in_session ? rt_pg_owner_find_locked(ref->owner) : NULL;
    bool need_track = ref->in_session && rt_pg_session_find_locked(ob, ref->leaf) == NULL;
    if (need_track && ob && ob->count >= RT_PG_MAX_SESSION_FILES) {
        pthread_mutex_unlock(&g_rt_pg_sess_mu);
        unlinkat(ref->dirfd, tmp, 0);
        *msg = "too many files in the session directory (64); use a path under an allowed root";
        return false;
    }
    RtPgOwnerBucket *new_ob = NULL;
    RtPgSessNode *new_nd = NULL;
    if (need_track) {
        if (!ob) {
            new_ob = (RtPgOwnerBucket *)calloc(1, sizeof(*new_ob));
            if (!new_ob) {
                pthread_mutex_unlock(&g_rt_pg_sess_mu);
                unlinkat(ref->dirfd, tmp, 0);
                *msg = "out of memory tracking session directory files";
                return false;
            }
        }
        new_nd = (RtPgSessNode *)calloc(1, sizeof(*new_nd));
        if (!new_nd) {
            free(new_ob);
            pthread_mutex_unlock(&g_rt_pg_sess_mu);
            unlinkat(ref->dirfd, tmp, 0);
            *msg = "out of memory tracking session directory files";
            return false;
        }
    }
    if (!ref->unsafe) {
        struct stat sb;
        if (fstatat(ref->dirfd, ref->leaf, &sb, AT_SYMLINK_NOFOLLOW) == 0) {
            if (!S_ISREG(sb.st_mode) || sb.st_uid != geteuid()) {
                free(new_nd);
                free(new_ob);
                pthread_mutex_unlock(&g_rt_pg_sess_mu);
                unlinkat(ref->dirfd, tmp, 0);
                *msg = RT_PG_MSG_REPLACE;
                return false;
            }
        } else if (errno != ENOENT) {
            free(new_nd);
            free(new_ob);
            pthread_mutex_unlock(&g_rt_pg_sess_mu);
            unlinkat(ref->dirfd, tmp, 0);
            *msg = RT_PG_MSG_WALK;
            return false;
        }
    }
    if (renameat(ref->dirfd, tmp, ref->dirfd, ref->leaf) != 0) {
        free(new_nd);
        free(new_ob);
        pthread_mutex_unlock(&g_rt_pg_sess_mu);
        unlinkat(ref->dirfd, tmp, 0);
        *msg = RT_PG_MSG_REPLACE;
        return false;
    }
    if (ref->in_session) {
        if (need_track) {
            if (!ob) {
                size_t b = rt_pg_owner_hash(ref->owner);
                new_ob->owner = ref->owner;
                new_ob->next = g_rt_pg_buckets[b];
                g_rt_pg_buckets[b] = new_ob;
                ob = new_ob;
            }
            memcpy(new_nd->leaf, ref->leaf, strlen(ref->leaf) + 1);
            new_nd->pending = 0u;
            new_nd->committed = true;
            new_nd->next = ob->head;
            ob->head = new_nd;
            ob->count++;
            g_rt_pg_nsess++;
        } else {
            RtPgSessNode *existing = rt_pg_session_find_locked(ob, ref->leaf);
            if (existing) existing->committed = true;
        }
    }
    pthread_mutex_unlock(&g_rt_pg_sess_mu);
    return true;
}

#endif /* ALIEN_ML_RT_PATH_GUARD_H */
