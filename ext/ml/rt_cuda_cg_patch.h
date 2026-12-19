#ifndef ALIEN_ML_RT_CUDA_CG_PATCH_H
#define ALIEN_ML_RT_CUDA_CG_PATCH_H

/* -------------------------------------------------------------------------
 * CR11-W5: zero-copy CUDA Graph pointer patching.
 *
 * A captured PLAN_RUN graph reads each input from a plan-owned staging buffer and writes each
 * output into a plan-owned buffer, so every replay pays one device-to-device copy per input and
 * per output. This module scans the instantiated graph's template once (cuGraphGetNodes plus
 * cuGraphKernelNodeGetParams / cuGraphMemcpyNodeGetParams / cuGraphMemsetNodeGetParams), records
 * every kernel parameter word and memcpy / memset address that points into a candidate buffer
 * (with its byte offset), and later retargets those sites at caller-owned device pointers with
 * cuGraphExecKernelNodeSetParams / cuGraphExecMemcpyNodeSetParams / cuGraphExecMemsetNodeSetParams.
 *
 * Soundness rests on the caller (rt_plan.h): it only proposes buffers whose every reader and writer
 * is a raw-pointer kernel (no cuBLAS / cuBLASLt handle state, no device-side pointer tables), whose
 * address had exactly one owner during the capture, and whose range holds no literal 64-bit plan
 * scalar. The scan itself refuses a whole graph holding node kinds it cannot inspect (child graphs,
 * conditional bodies, memory alloc / free nodes) or a kernel node whose parameters the driver
 * cannot describe, and drops a buffer whose address is seen past its logical size, or inside a copy
 * or fill extent that does not start in it. Anything refused keeps the exact staged copies. A kernel
 * must reach its tensors through its current launch parameters, as every eager run already requires
 * (a kernel caching a pointer argument in device memory across launches is not plan-correct).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"

/* Driver ABI mirrors of the CUDA 12 graph node parameter structs (no SDK headers needed). */
typedef struct CUgraphNode_st *RtCgNode;

typedef struct {
    CUfunction func;
    unsigned int grid_x, grid_y, grid_z;
    unsigned int block_x, block_y, block_z;
    unsigned int shared_mem_bytes;
    void **kernel_params;
    void **extra;
    void *kern;
    CUcontext ctx;
} RtCgKernelParams; /* CUDA_KERNEL_NODE_PARAMS_v2 */

typedef struct {
    size_t src_x, src_y, src_z, src_lod;
    int src_type;
    const void *src_host;
    CUdeviceptr src_dev;
    void *src_array;
    void *reserved0;
    size_t src_pitch, src_height;
    size_t dst_x, dst_y, dst_z, dst_lod;
    int dst_type;
    void *dst_host;
    CUdeviceptr dst_dev;
    void *dst_array;
    void *reserved1;
    size_t dst_pitch, dst_height;
    size_t width_bytes, height, depth;
} RtCgMemcpy3D; /* CUDA_MEMCPY3D */

typedef struct {
    CUdeviceptr dst;
    size_t pitch;
    unsigned int value;
    unsigned int element_size;
    size_t width;
    size_t height;
} RtCgMemsetParams; /* CUDA_MEMSET_NODE_PARAMS */

_Static_assert(sizeof(RtCgKernelParams) == 72, "CUDA_KERNEL_NODE_PARAMS_v2 layout");
_Static_assert(sizeof(RtCgMemcpy3D) == 200, "CUDA_MEMCPY3D layout");
_Static_assert(sizeof(RtCgMemsetParams) == 40, "CUDA_MEMSET_NODE_PARAMS layout");

enum {
    RT_CGN_KERNEL = 0, RT_CGN_MEMCPY = 1, RT_CGN_MEMSET = 2, RT_CGN_HOST = 3, RT_CGN_GRAPH = 4,
    RT_CGN_EMPTY = 5, RT_CGN_WAIT_EVENT = 6, RT_CGN_EVENT_RECORD = 7
};
#define RT_CG_MEM_DEVICE 2
#define RT_CG_MEM_UNIFIED 4
#define RT_CG_PTR_ATTR_MEMORY_TYPE 2
#define RT_CG_PTR_ATTR_DEVICE_ORDINAL 9
#define RT_CG_PTR_ATTR_RANGE_START 11
#define RT_CG_PTR_ATTR_RANGE_SIZE 12
#define RT_CGP_MAX_PARAMS 1024
#define RT_CGP_MAX_PARAM_BYTES 32768u
/* Caller pointers must keep the alignment cuMemAlloc gives the staging buffers they replace. */
#define RT_CGP_ALIGN 256u

typedef struct {
    CUresult (*get_nodes)(CUgraph, RtCgNode *, size_t *);
    CUresult (*node_type)(RtCgNode, int *);
    CUresult (*kn_get)(RtCgNode, RtCgKernelParams *);
    CUresult (*kn_set)(CUgraphExec, RtCgNode, const RtCgKernelParams *);
    CUresult (*fn_pinfo)(CUfunction, size_t, size_t *, size_t *);
    CUresult (*kern_pinfo)(void *, size_t, size_t *, size_t *);
    CUresult (*mc_get)(RtCgNode, RtCgMemcpy3D *);
    CUresult (*mc_set)(CUgraphExec, RtCgNode, const RtCgMemcpy3D *, CUcontext);
    CUresult (*ms_get)(RtCgNode, RtCgMemsetParams *);
    CUresult (*ms_set)(CUgraphExec, RtCgNode, const RtCgMemsetParams *, CUcontext);
    CUresult (*ptr_attr)(void *, int, CUdeviceptr);
} RtCgPatchApi;

/* One graph node that holds at least one patch site, with a private copy of its parameters. */
typedef struct {
    RtCgNode node;
    int type;
    bool dirty;
    RtCgKernelParams kp;
    uint8_t *blob;
    void **argv;
    RtCgMemcpy3D mc;
    RtCgMemsetParams ms;
} RtCgpNode;

/* An address word: kernel blob byte offset, or memcpy side (0 src / 1 dst), or the memset dst. */
typedef struct {
    int node;
    uint32_t where;
    int buf;
    uint64_t delta;
} RtCgpSite;

/* A buffer the caller proposes: its canonical (captured) address, the range attributed to it, and
 * the logical size every attributed offset must stay below. */
typedef struct {
    CUdeviceptr base;
    size_t span;
    size_t limit;
    bool cand;
} RtCgpBufDesc;

/* Exact inclusive closed range [base, base + bytes - 1] over [0, UINT64_MAX].
 * Returns false on empty (bytes == 0) or u64 overflow (base + bytes - 1 > UINT64_MAX). */
static inline bool rt_closed_range_u64(uint64_t base, uint64_t bytes, uint64_t *out_last) {
    if (bytes == 0u) return false;
    if ((bytes - 1u) > UINT64_MAX - base) return false;
    *out_last = base + (bytes - 1u);
    return true;
}

/* Inclusive closed interval [lo, last] with original caller payload index. */
typedef struct {
    uint64_t lo;
    uint64_t last;
    int idx;
} RtCgpInterval;

/* Iterative DFS stack entry for segment-tree traversal (depth <= log2(P) + 1 <= 32). */
typedef struct {
    uint32_t u, l, r;
} RtCgpItNode;

/* Static bottom-up max-last segment tree over lo-sorted closed intervals, with optional dynamic
 * alive-only pruning (seg_alive_max + seg_has_alive) for amortized O((M + N) log N) elimination. */
typedef struct {
    RtCgpInterval *iv;
    uint64_t *seg_max;       /* static max(last) over all valid leaves in subtree */
    uint64_t *seg_alive_max; /* dynamic max(last) over alive leaves in subtree (NULL when unused) */
    uint8_t *seg_has_alive;  /* 1 iff subtree has >= 1 alive leaf (NULL when unused) */
    int n;
    uint32_t P;              /* smallest power of 2 >= n (0 when n == 0) */
    bool owns_mem;
} RtCgpSegTree;

typedef struct RtCgPatch {
    RtCgPatchApi api;
    CUgraph graph;
    RtCgpNode *nodes;
    int n_nodes, cap_nodes;
    RtCgpSite *sites;
    int n_sites, cap_sites;
    int nbuf;
    bool all_poisoned;        /* true once global fail-closed poison fired */
    const RtCgpBufDesc *desc; /* valid only while scanning */
    RtCgpSegTree tree;        /* closed-interval segment tree (scan only) */
    int *buf_leaf;            /* buf index -> leaf index in tree, -1 if absent (scan only) */
    CUdeviceptr *cur;         /* address each buffer's sites hold in the exec */
    bool *ok;                 /* buffer is patchable */
    int *first, *count;       /* per-buffer site ranges (sites sorted by buffer) */
    int n_opaque;
    uint64_t node_sets;
} RtCgPatch;

/* Resolves the optional driver entry points; false when graph node introspection is unavailable
 * (older drivers, the test mock), in which case every plan keeps its staged copies. */
static bool rt_cgp_load_api(const RtState *st, RtCgPatchApi *a) {
    memset(a, 0, sizeof(*a));
    void *h = st->cu.dl_handle;
    if (!h || st->cu.is_mock) return false;
    rt_cuda_load_opt_sym(h, "cuGraphGetNodes", &a->get_nodes);
    rt_cuda_load_opt_sym(h, "cuGraphNodeGetType", &a->node_type);
    rt_cuda_load_opt_sym(h, "cuGraphKernelNodeGetParams_v2", &a->kn_get);
    rt_cuda_load_opt_sym(h, "cuGraphExecKernelNodeSetParams_v2", &a->kn_set);
    rt_cuda_load_opt_sym(h, "cuFuncGetParamInfo", &a->fn_pinfo);
    rt_cuda_load_opt_sym(h, "cuKernelGetParamInfo", &a->kern_pinfo);
    rt_cuda_load_opt_sym(h, "cuGraphMemcpyNodeGetParams", &a->mc_get);
    rt_cuda_load_opt_sym(h, "cuGraphExecMemcpyNodeSetParams", &a->mc_set);
    rt_cuda_load_opt_sym(h, "cuGraphMemsetNodeGetParams", &a->ms_get);
    rt_cuda_load_opt_sym(h, "cuGraphExecMemsetNodeSetParams", &a->ms_set);
    rt_cuda_load_opt_sym(h, "cuPointerGetAttribute", &a->ptr_attr);
    return a->get_nodes && a->node_type && a->kn_get && a->kn_set && a->fn_pinfo;
}

static inline void rt_cgp_segtree_free(RtCgpSegTree *t) {
    if (!t) return;
    if (t->owns_mem) {
        free(t->iv);
        free(t->seg_max);
        free(t->seg_alive_max);
        free(t->seg_has_alive);
    }
    memset(t, 0, sizeof(*t));
}

/* Releases every host allocation of p and destroys its template graph (never the exec). */
static void rt_cgp_free(RtState *st, RtCgPatch *p) {
    if (!p) return;
    if (p->graph && st) {
        if (st->cu.loaded && !st->cu.is_capturing && !st->cu.capture_stuck && st->cu.cuGraphDestroy) {
            (void)st->cu.cuGraphDestroy(p->graph);
        } else if (st->cu.is_capturing || st->cu.capture_stuck) {
            (void)rt_cublas_defer_stuck_handle((void *)p->graph);
        }
    }
    for (int i = 0; i < p->n_nodes; ++i) {
        free(p->nodes[i].blob);
        free(p->nodes[i].argv);
    }
    free(p->nodes);
    free(p->sites);
    rt_cgp_segtree_free(&p->tree);
    free(p->buf_leaf);
    free(p->cur);
    free(p->ok);
    free(p->first);
    free(p->count);
    free(p);
}

/* Checked u64 addition; false on overflow. */
static inline bool rt_cgp_u64_add(uint64_t a, uint64_t b, uint64_t *out) {
    return !__builtin_add_overflow(a, b, out);
}

/* Checked u64 multiplication; false on overflow. */
static inline bool rt_cgp_u64_mul(uint64_t a, uint64_t b, uint64_t *out) {
    return !__builtin_mul_overflow(a, b, out);
}

static inline bool rt_cgp_iv_less(const RtCgpInterval *a, const RtCgpInterval *b) {
    if (a->lo != b->lo) return a->lo < b->lo;
    if (a->last != b->last) return a->last < b->last;
    return a->idx < b->idx;
}

static inline void rt_cgp_iv_sift_down(RtCgpInterval *a, int start, int end) {
    int root = start;
    while (root * 2 + 1 < end) {
        int child = root * 2 + 1;
        if (child + 1 < end && rt_cgp_iv_less(&a[child], &a[child + 1])) child++;
        if (!rt_cgp_iv_less(&a[root], &a[child])) break;
        RtCgpInterval tmp = a[root];
        a[root] = a[child];
        a[child] = tmp;
        root = child;
    }
}

/* Deterministic in-place O(n log n) heapsort of closed intervals by (lo, last, idx). */
static void rt_cgp_sort_intervals(RtCgpInterval *iv, int n) {
    if (n < 2) return;
    for (int i = n / 2; i > 0; --i) rt_cgp_iv_sift_down(iv, i - 1, n);
    for (int end = n; end > 1; --end) {
        RtCgpInterval tmp = iv[0];
        iv[0] = iv[end - 1];
        iv[end - 1] = tmp;
        rt_cgp_iv_sift_down(iv, 0, end - 1);
    }
}

static inline uint32_t rt_cgp_next_pow2(int n) {
    uint32_t p = 1u;
    while (p < (uint32_t)n) p <<= 1;
    return p;
}

/* Builds a bottom-up max-last segment tree over iv[0..n-1] (sorts iv in place).
 * Padding leaves i >= n hold 0 and are never descended (push guard checks l < n).
 * Valid leaf [0, 0] has last == 0 and is distinguished by l < n (and seg_has_alive == 1). */
static void rt_cgp_segtree_build_inplace(RtCgpSegTree *t, RtCgpInterval *iv, int n,
                                         uint64_t *seg_max, uint64_t *seg_alive_max,
                                         uint8_t *seg_has_alive, bool owns_mem) {
    memset(t, 0, sizeof(*t));
    if (n <= 0) return;
    rt_cgp_sort_intervals(iv, n);
    uint32_t P = rt_cgp_next_pow2(n);
    t->iv = iv;
    t->seg_max = seg_max;
    t->seg_alive_max = seg_alive_max;
    t->seg_has_alive = seg_has_alive;
    t->n = n;
    t->P = P;
    t->owns_mem = owns_mem;
    if (seg_max) {
        seg_max[0] = 0u;
        for (uint32_t i = 0u; i < (uint32_t)n; ++i) seg_max[P + i] = iv[i].last;
        for (uint32_t i = (uint32_t)n; i < P; ++i) seg_max[P + i] = 0u;
        for (uint32_t u = P - 1u; u >= 1u; --u) {
            uint64_t lm = seg_max[u << 1];
            uint64_t rm = seg_max[(u << 1) | 1u];
            seg_max[u] = lm >= rm ? lm : rm;
        }
    }
    if (seg_alive_max && seg_has_alive) {
        seg_alive_max[0] = 0u;
        seg_has_alive[0] = 0u;
        for (uint32_t i = 0u; i < (uint32_t)n; ++i) {
            seg_alive_max[P + i] = iv[i].last;
            seg_has_alive[P + i] = 1u;
        }
        for (uint32_t i = (uint32_t)n; i < P; ++i) {
            seg_alive_max[P + i] = 0u;
            seg_has_alive[P + i] = 0u;
        }
        for (uint32_t u = P - 1u; u >= 1u; --u) {
            uint8_t la = seg_has_alive[u << 1];
            uint8_t ra = seg_has_alive[(u << 1) | 1u];
            seg_has_alive[u] = la | ra;
            if (la && ra) {
                uint64_t lm = seg_alive_max[u << 1];
                uint64_t rm = seg_alive_max[(u << 1) | 1u];
                seg_alive_max[u] = lm >= rm ? lm : rm;
            } else if (la) {
                seg_alive_max[u] = seg_alive_max[u << 1];
            } else if (ra) {
                seg_alive_max[u] = seg_alive_max[(u << 1) | 1u];
            } else {
                seg_alive_max[u] = 0u;
            }
        }
    }
}

/* Marks leaf leaf_idx dead in the dynamic alive-max tree and updates ancestors in O(log P). */
static inline void rt_cgp_segtree_kill(RtCgpSegTree *t, uint32_t leaf_idx) {
    uint32_t pos = t->P + leaf_idx;
    if (!t->seg_has_alive[pos]) return;
    t->seg_has_alive[pos] = 0u;
    t->seg_alive_max[pos] = 0u;
    for (uint32_t x = pos >> 1; x >= 1u; x >>= 1) {
        uint8_t la = t->seg_has_alive[x << 1];
        uint8_t ra = t->seg_has_alive[(x << 1) | 1u];
        t->seg_has_alive[x] = la | ra;
        if (la && ra) {
            uint64_t lm = t->seg_alive_max[x << 1];
            uint64_t rm = t->seg_alive_max[(x << 1) | 1u];
            t->seg_alive_max[x] = lm >= rm ? lm : rm;
        } else if (la) {
            t->seg_alive_max[x] = t->seg_alive_max[x << 1];
        } else if (ra) {
            t->seg_alive_max[x] = t->seg_alive_max[(x << 1) | 1u];
        } else {
            t->seg_alive_max[x] = 0u;
        }
    }
}

/* Index of a candidate buffer whose closed range [base, last] holds v, or -1.
 * Iterative segment-tree query stopping on the first hit: strict worst-case O(log n) even on
 * deeply nested or enclosing [0, UINT64_MAX] intervals. */
static int rt_cgp_match(const RtCgPatch *p, CUdeviceptr v) {
    if (!p || p->tree.n <= 0 || !p->tree.seg_max) return -1;
    const RtCgpInterval *iv = p->tree.iv;
    const uint64_t *seg_max = p->tree.seg_max;
    uint32_t n = (uint32_t)p->tree.n;
    uint32_t P = p->tree.P;
    uint64_t q = (uint64_t)v;
    RtCgpItNode stk[64];
    int sp = 0;
    if (iv[0].lo <= q && seg_max[1u] >= q) stk[sp++] = (RtCgpItNode){ 1u, 0u, P - 1u };
    while (sp > 0) {
        RtCgpItNode cur = stk[--sp];
        if (cur.l == cur.r) {
            if (iv[cur.l].lo <= q && iv[cur.l].last >= q) return iv[cur.l].idx;
            continue;
        }
        uint32_t mid = cur.l + ((cur.r - cur.l) >> 1);
        uint32_t rc = (cur.u << 1) | 1u;
        uint32_t lc = cur.u << 1;
        if (mid + 1u < n && iv[mid + 1u].lo <= q && seg_max[rc] >= q)
            stk[sp++] = (RtCgpItNode){ rc, mid + 1u, cur.r };
        if (iv[cur.l].lo <= q && seg_max[lc] >= q)
            stk[sp++] = (RtCgpItNode){ lc, cur.l, mid };
    }
    return -1;
}

/* Fails closed by poisoning every candidate in p and clearing the dynamic alive tree.
 * Idempotent O(1) after the first global poison. */
static void rt_cgp_poison_all(RtCgPatch *p) {
    if (!p || p->all_poisoned) return;
    p->all_poisoned = true;
    if (p->ok) {
        for (int b = 0; b < p->nbuf; ++b) p->ok[b] = false;
    }
    if (p->tree.seg_has_alive && p->tree.seg_alive_max && p->tree.P > 0u) {
        size_t nodes = (size_t)p->tree.P * 2u;
        memset(p->tree.seg_has_alive, 0, nodes * sizeof(uint8_t));
        memset(p->tree.seg_alive_max, 0, nodes * sizeof(uint64_t));
    }
}

/* Drops every candidate whose closed range intersects [lo, lo + bytes - 1] without being `keep`.
 * Empty ranges (bytes == 0) are a no-op; overflowing ranges fail closed (poison all candidates).
 * Dynamic alive-max pruning guarantees amortized O((M + N) log N) across M calls and N candidates. */
static void rt_cgp_poison_range(RtCgPatch *p, CUdeviceptr lo, uint64_t bytes, int keep) {
    if (!p || p->all_poisoned || p->nbuf <= 0 || p->tree.n <= 0 || bytes == 0u) return;
    uint64_t q_last = 0u;
    if (!rt_closed_range_u64((uint64_t)lo, bytes, &q_last)) {
        rt_cgp_poison_all(p);
        return;
    }
    if (!p->tree.seg_has_alive || !p->tree.seg_alive_max) {
        rt_cgp_poison_all(p);
        return;
    }
    const RtCgpInterval *iv = p->tree.iv;
    uint32_t n = (uint32_t)p->tree.n;
    uint32_t P = p->tree.P;
    uint64_t q_lo = (uint64_t)lo;
    RtCgpItNode stk[64];
    int sp = 0;
    if (p->tree.seg_has_alive[1u] && iv[0].lo <= q_last && p->tree.seg_alive_max[1u] >= q_lo)
        stk[sp++] = (RtCgpItNode){ 1u, 0u, P - 1u };
    while (sp > 0) {
        RtCgpItNode cur = stk[--sp];
        if (cur.l == cur.r) {
            if (iv[cur.l].lo <= q_last && iv[cur.l].last >= q_lo) {
                int b = iv[cur.l].idx;
                if (b != keep) {
                    p->ok[b] = false;
                    rt_cgp_segtree_kill(&p->tree, cur.l);
                }
            }
            continue;
        }
        uint32_t mid = cur.l + ((cur.r - cur.l) >> 1);
        uint32_t rc = (cur.u << 1) | 1u;
        uint32_t lc = cur.u << 1;
        if (mid + 1u < n && p->tree.seg_has_alive[rc] &&
            iv[mid + 1u].lo <= q_last && p->tree.seg_alive_max[rc] >= q_lo)
            stk[sp++] = (RtCgpItNode){ rc, mid + 1u, cur.r };
        if (p->tree.seg_has_alive[lc] &&
            iv[cur.l].lo <= q_last && p->tree.seg_alive_max[lc] >= q_lo)
            stk[sp++] = (RtCgpItNode){ lc, cur.l, mid };
    }
}

/* Marks candidate b unpatchable and synchronizes its dynamic alive-tree leaf. */
static inline void rt_cgp_kill_buf(RtCgPatch *p, int b) {
    if (!p || b < 0 || b >= p->nbuf) return;
    if (p->ok) p->ok[b] = false;
    if (p->buf_leaf && p->buf_leaf[b] >= 0 &&
        p->tree.seg_has_alive && p->tree.seg_alive_max &&
        (uint32_t)p->buf_leaf[b] < (uint32_t)p->tree.n) {
        rt_cgp_segtree_kill(&p->tree, (uint32_t)p->buf_leaf[b]);
    }
}

/* True once scanning can stop early (global poison, any opaque kernel, or zero alive candidates). */
static inline bool rt_cgp_scan_done(const RtCgPatch *p) {
    if (!p) return true;
    if (p->all_poisoned || p->n_opaque > 0) return true;
    if (p->tree.P > 0u && p->tree.seg_has_alive && !p->tree.seg_has_alive[1u]) return true;
    return false;
}

/* Appends a site for live buffer b; kills b (and appends nothing) if delta >= limit.
 * Returns false only on host allocation failure. */
static bool rt_cgp_add_site(RtCgPatch *p, int node, uint32_t where, int b, uint64_t delta) {
    if (p->desc && b >= 0 && b < p->nbuf && delta >= (uint64_t)p->desc[b].limit) {
        rt_cgp_kill_buf(p, b);
        return true;
    }
    if (p->ok && b >= 0 && b < p->nbuf && !p->ok[b]) return true;
    if (p->n_sites == p->cap_sites) {
        if (p->cap_sites < 0 || p->cap_sites > INT_MAX / 2) return false;
        int cap = p->cap_sites ? p->cap_sites * 2 : 64;
        size_t sbytes = 0;
        if (__builtin_mul_overflow((size_t)cap, sizeof(RtCgpSite), &sbytes)) return false;
        RtCgpSite *ns = (RtCgpSite *)realloc(p->sites, sbytes);
        if (!ns) return false;
        p->sites = ns;
        p->cap_sites = cap;
    }
    p->sites[p->n_sites++] = (RtCgpSite){ node, where, b, delta };
    return true;
}

/* Reserves the next node record; NULL only on host allocation failure. */
static RtCgpNode *rt_cgp_new_node(RtCgPatch *p, RtCgNode node, int type) {
    if (p->n_nodes == p->cap_nodes) {
        if (p->cap_nodes < 0 || p->cap_nodes > INT_MAX / 2) return NULL;
        int cap = p->cap_nodes ? p->cap_nodes * 2 : 32;
        size_t nbytes = 0;
        if (__builtin_mul_overflow((size_t)cap, sizeof(RtCgpNode), &nbytes)) return NULL;
        RtCgpNode *nn = (RtCgpNode *)realloc(p->nodes, nbytes);
        if (!nn) return NULL;
        p->nodes = nn;
        p->cap_nodes = cap;
    }
    RtCgpNode *n = &p->nodes[p->n_nodes];
    memset(n, 0, sizeof(*n));
    n->node = node;
    n->type = type;
    return n;
}

/* Parameter layout of a kernel node: count, offsets, sizes and blob length. False when the driver
 * cannot describe it (the node is then opaque: only buffers no raw-pointer kernel touches remain). */
static bool rt_cgp_param_layout(const RtCgPatch *p, const RtCgKernelParams *kp, size_t *off, size_t *sz,
                                int *n_out, size_t *blob_out) {
    size_t blob = 0;
    int n = 0;
    for (; n < RT_CGP_MAX_PARAMS; ++n) {
        CUresult r = kp->func ? p->api.fn_pinfo(kp->func, (size_t)n, &off[n], &sz[n])
                   : (kp->kern && p->api.kern_pinfo) ? p->api.kern_pinfo(kp->kern, (size_t)n, &off[n], &sz[n])
                   : 801;
        if (r == 1) break; /* CUDA_ERROR_INVALID_VALUE: past the last parameter */
        if (r != CUDA_SUCCESS || sz[n] == 0 || off[n] > RT_CGP_MAX_PARAM_BYTES ||
            sz[n] > RT_CGP_MAX_PARAM_BYTES - off[n]) return false;
        if (off[n] + sz[n] > blob) blob = off[n] + sz[n];
    }
    if (n == RT_CGP_MAX_PARAMS) return false;
    *n_out = n;
    *blob_out = blob;
    return true;
}

/* Copies a kernel node's parameters into a private blob the node record owns. */
static bool rt_cgp_keep_kernel(RtCgPatch *p, RtCgNode node, const RtCgKernelParams *kp, const size_t *off,
                               const size_t *sz, int n, size_t blob) {
    RtCgpNode *rec = rt_cgp_new_node(p, node, RT_CGN_KERNEL);
    if (!rec) return false;
    rec->blob = (uint8_t *)calloc(blob ? blob : 1, 1);
    rec->argv = (void **)calloc((size_t)(n ? n : 1), sizeof(void *));
    if (!rec->blob || !rec->argv) {
        free(rec->blob);
        free(rec->argv);
        return false;
    }
    for (int i = 0; i < n; ++i) {
        memcpy(rec->blob + off[i], kp->kernel_params[i], sz[i]);
        rec->argv[i] = rec->blob + off[i];
    }
    rec->kp = *kp;
    rec->kp.kernel_params = rec->argv;
    rec->kp.extra = NULL;
    p->n_nodes++;
    return true;
}

/* Scans one kernel node: every 8-byte aligned parameter word inside a live candidate buffer is a site.
 * Nodes the driver cannot describe count as opaque. False only on host allocation failure. */
static bool rt_cgp_scan_kernel(RtCgPatch *p, RtCgNode node, size_t *off, size_t *sz) {
    if (rt_cgp_scan_done(p)) return true;
    RtCgKernelParams kp;
    memset(&kp, 0, sizeof(kp));
    int n = 0;
    size_t blob = 0;
    if (p->api.kn_get(node, &kp) != CUDA_SUCCESS || !kp.kernel_params || kp.extra ||
        !rt_cgp_param_layout(p, &kp, off, sz, &n, &blob)) {
        p->n_opaque++;
        return true;
    }
    int first = p->n_sites, node_idx = p->n_nodes;
    bool done = false;
    for (int i = 0; i < n && !done; ++i) {
        for (size_t k = 0; k + 8u <= sz[i]; k += 8u) {
            uint64_t v = 0;
            memcpy(&v, (const uint8_t *)kp.kernel_params[i] + k, 8u);
            int b = rt_cgp_match(p, (CUdeviceptr)v);
            if (b >= 0 && p->ok[b]) {
                uint64_t delta = v - (uint64_t)p->desc[b].base;
                if (delta >= (uint64_t)p->desc[b].limit) {
                    rt_cgp_kill_buf(p, b);
                    if (rt_cgp_scan_done(p)) { done = true; break; }
                } else if (!rt_cgp_add_site(p, node_idx, (uint32_t)(off[i] + k), b, delta)) {
                    return false;
                }
            }
        }
    }
    int w = first;
    for (int s = first; s < p->n_sites; ++s) {
        if (p->ok[p->sites[s].buf]) p->sites[w++] = p->sites[s];
    }
    p->n_sites = w;
    if (p->n_sites == first || rt_cgp_scan_done(p)) {
        p->n_sites = first;
        return true;
    }
    if (!rt_cgp_keep_kernel(p, node, &kp, off, sz, n, blob)) return false;
    return true;
}

/* Attributes one device-side copy / fill address: a site when it starts inside a live candidate whose
 * logical size holds the whole extent, otherwise every candidate the extent reaches is dropped.
 * Overflow in extent or [base, base + extent - 1] fails closed by poisoning all candidates. */
static bool rt_cgp_scan_addr(RtCgPatch *p, int node_idx, uint32_t where, CUdeviceptr base,
                             uint64_t extent, bool ext_ok, bool *any) {
    if (rt_cgp_scan_done(p)) return true;
    if (!ext_ok) {
        rt_cgp_poison_all(p);
        return true;
    }
    int b = rt_cgp_match(p, base);
    rt_cgp_poison_range(p, base, extent ? extent : 1u, b);
    if (rt_cgp_scan_done(p) || b < 0 || !p->ok[b]) return true;
    uint64_t delta = (uint64_t)base - (uint64_t)p->desc[b].base;
    uint64_t end_off = 0u;
    if (!rt_cgp_u64_add(delta, extent, &end_off) || end_off > (uint64_t)p->desc[b].limit ||
        delta >= (uint64_t)p->desc[b].limit) {
        rt_cgp_kill_buf(p, b);
        return true;
    }
    *any = true;
    return rt_cgp_add_site(p, node_idx, where, b, delta);
}

/* Conservative byte extent of one side of a 3-D copy measured from its base address.
 * Returns false on u64 overflow so callers fail closed. */
static bool rt_cgp_copy_extent(size_t x, size_t y, size_t z, size_t pitch, size_t height,
                               const RtCgMemcpy3D *m, uint64_t *out_ext) {
    uint64_t pt = pitch > m->width_bytes ? pitch : m->width_bytes;
    uint64_t ht = height > m->height ? height : m->height;
    uint64_t y_hi = 0u, z_hi = 0u, z_rows = 0u, rows = 0u, row_bytes = 0u, x_off = 0u;
    if (!rt_cgp_u64_add((uint64_t)y, m->height ? (uint64_t)m->height - 1u : 0u, &y_hi) ||
        !rt_cgp_u64_add((uint64_t)z, m->depth ? (uint64_t)m->depth - 1u : 0u, &z_hi) ||
        !rt_cgp_u64_mul(z_hi, ht, &z_rows) ||
        !rt_cgp_u64_add(y_hi, z_rows, &rows) ||
        !rt_cgp_u64_mul(rows, pt, &row_bytes) ||
        !rt_cgp_u64_add((uint64_t)x, row_bytes, &x_off) ||
        !rt_cgp_u64_add(x_off, (uint64_t)m->width_bytes, out_ext))
        return false;
    return true;
}

/* Scans a memcpy node (device-side source / destination addresses). False on allocation failure
 * or when the node cannot be read while it might touch a candidate (the graph is then refused). */
static bool rt_cgp_scan_memcpy(RtCgPatch *p, RtCgNode node, bool *refuse) {
    if (rt_cgp_scan_done(p)) return true;
    RtCgMemcpy3D m;
    memset(&m, 0, sizeof(m));
    if (!p->api.mc_get || p->api.mc_get(node, &m) != CUDA_SUCCESS) { *refuse = true; return true; }
    bool any = false;
    int first = p->n_sites, idx = p->n_nodes;
    if (m.src_type == RT_CG_MEM_DEVICE || m.src_type == RT_CG_MEM_UNIFIED) {
        uint64_t ext = 0u;
        bool ext_ok = rt_cgp_copy_extent(m.src_x, m.src_y, m.src_z, m.src_pitch, m.src_height, &m, &ext);
        if (!rt_cgp_scan_addr(p, idx, 0u, m.src_dev, ext, ext_ok, &any)) return false;
    }
    if (!rt_cgp_scan_done(p) && (m.dst_type == RT_CG_MEM_DEVICE || m.dst_type == RT_CG_MEM_UNIFIED)) {
        uint64_t ext = 0u;
        bool ext_ok = rt_cgp_copy_extent(m.dst_x, m.dst_y, m.dst_z, m.dst_pitch, m.dst_height, &m, &ext);
        if (!rt_cgp_scan_addr(p, idx, 1u, m.dst_dev, ext, ext_ok, &any)) return false;
    }
    int w = first;
    for (int s = first; s < p->n_sites; ++s) {
        if (p->ok[p->sites[s].buf]) p->sites[w++] = p->sites[s];
    }
    p->n_sites = w;
    if (!any || p->n_sites == first || rt_cgp_scan_done(p)) {
        p->n_sites = first;
        return true;
    }
    if (!p->api.mc_set) { *refuse = true; return true; }
    RtCgpNode *rec = rt_cgp_new_node(p, node, RT_CGN_MEMCPY);
    if (!rec) return false;
    rec->mc = m;
    p->n_nodes++;
    return true;
}

/* Scans a memset node (its destination rows). Same contract as rt_cgp_scan_memcpy. */
static bool rt_cgp_scan_memset(RtCgPatch *p, RtCgNode node, bool *refuse) {
    if (rt_cgp_scan_done(p)) return true;
    RtCgMemsetParams m;
    memset(&m, 0, sizeof(m));
    if (!p->api.ms_get || p->api.ms_get(node, &m) != CUDA_SUCCESS) { *refuse = true; return true; }
    uint64_t row = 0u, prev_rows = 0u, ext = 0u;
    bool ext_ok = rt_cgp_u64_mul((uint64_t)m.width, (uint64_t)m.element_size, &row) &&
                  rt_cgp_u64_mul(m.height ? (uint64_t)m.height - 1u : 0u, (uint64_t)m.pitch, &prev_rows) &&
                  rt_cgp_u64_add(prev_rows, row, &ext);
    int first = p->n_sites;
    bool any = false;
    if (!rt_cgp_scan_addr(p, p->n_nodes, 0u, m.dst, ext, ext_ok, &any)) return false;
    if (!any || p->n_sites == first || rt_cgp_scan_done(p)) {
        p->n_sites = first;
        return true;
    }
    if (!p->api.ms_set) { *refuse = true; return true; }
    RtCgpNode *rec = rt_cgp_new_node(p, node, RT_CGN_MEMSET);
    if (!rec) return false;
    rec->ms = m;
    p->n_nodes++;
    return true;
}

/* Scans every node of the template. False when the graph must be refused as a whole. */
static bool rt_cgp_scan_graph(RtCgPatch *p, CUgraph graph) {
    if (rt_cgp_scan_done(p)) return true;
    size_t n = 0;
    if (p->api.get_nodes(graph, NULL, &n) != CUDA_SUCCESS || n == 0 || n > (size_t)INT_MAX / 2) return false;
    RtCgNode *nodes = RT_SCRATCH_OOM_HIT(7) ? NULL : (RtCgNode *)malloc(n * sizeof(*nodes));
    size_t *param_scratch = RT_SCRATCH_OOM_HIT(8) ? NULL : (size_t *)malloc(2u * RT_CGP_MAX_PARAMS * sizeof(size_t));
    if (!nodes || !param_scratch) {
        free(nodes);
        free(param_scratch);
        return false;
    }
    size_t *off = param_scratch;
    size_t *sz = param_scratch + RT_CGP_MAX_PARAMS;
    bool ok = p->api.get_nodes(graph, nodes, &n) == CUDA_SUCCESS, refuse = false;
    for (size_t i = 0; ok && !refuse && !rt_cgp_scan_done(p) && i < n; ++i) {
        int t = -1;
        if (p->api.node_type(nodes[i], &t) != CUDA_SUCCESS) { refuse = true; break; }
        switch (t) {
            case RT_CGN_KERNEL: ok = rt_cgp_scan_kernel(p, nodes[i], off, sz); break;
            case RT_CGN_MEMCPY: ok = rt_cgp_scan_memcpy(p, nodes[i], &refuse); break;
            case RT_CGN_MEMSET: ok = rt_cgp_scan_memset(p, nodes[i], &refuse); break;
            case RT_CGN_HOST: case RT_CGN_EMPTY: case RT_CGN_WAIT_EVENT: case RT_CGN_EVENT_RECORD: break;
            default: refuse = true; break; /* child graphs, conditionals, alloc / free, batch mem ops */
        }
    }
    free(param_scratch);
    free(nodes);
    return ok && !refuse;
}

/* Sorts sites by buffer (stable counting sort), compacts away nodes left with no surviving sites,
 * remaps surviving site node indices, and fills the per-buffer ranges. False on allocation failure. */
static bool rt_cgp_index_sites(RtCgPatch *p) {
    int nb = p->nbuf > 0 ? p->nbuf : 1;
    memset(p->count, 0, (size_t)p->nbuf * sizeof(int));
    for (int s = 0; s < p->n_sites; ++s)
        if (p->ok[p->sites[s].buf]) p->count[p->sites[s].buf]++;
    int at = 0;
    for (int b = 0; b < p->nbuf; ++b) { p->first[b] = at; at += p->count[b]; }
    RtCgpSite *sorted = (RtCgpSite *)malloc((size_t)(at ? at : 1) * sizeof(*sorted));
    int *fill = sorted ? (int *)malloc((size_t)nb * sizeof(int)) : NULL;
    int *node_remap = (fill && p->n_nodes > 0)
        ? (RT_SCRATCH_OOM_HIT(10) ? NULL : (int *)malloc((size_t)p->n_nodes * sizeof(int)))
        : NULL;
    if (!sorted || !fill || (p->n_nodes > 0 && !node_remap)) {
        free(sorted);
        free(fill);
        free(node_remap);
        return false;
    }
    for (int b = 0; b < p->nbuf; ++b) fill[b] = p->first[b];
    if (node_remap) {
        for (int i = 0; i < p->n_nodes; ++i) node_remap[i] = -1;
    }
    for (int s = 0; s < p->n_sites; ++s) {
        int b = p->sites[s].buf;
        if (p->ok[b]) {
            sorted[fill[b]++] = p->sites[s];
            if (node_remap && p->sites[s].node >= 0 && p->sites[s].node < p->n_nodes)
                node_remap[p->sites[s].node] = 0;
        }
    }
    free(fill);
    if (node_remap) {
        int w_nodes = 0;
        for (int i = 0; i < p->n_nodes; ++i) {
            if (node_remap[i] < 0) {
                free(p->nodes[i].blob);
                free(p->nodes[i].argv);
            } else {
                node_remap[i] = w_nodes;
                if (w_nodes != i) p->nodes[w_nodes] = p->nodes[i];
                w_nodes++;
            }
        }
        p->n_nodes = w_nodes;
        if (w_nodes == 0) {
            free(p->nodes);
            p->nodes = NULL;
            p->cap_nodes = 0;
        } else if (w_nodes < p->cap_nodes) {
            RtCgpNode *shrunk = (RtCgpNode *)realloc(p->nodes, (size_t)w_nodes * sizeof(*shrunk));
            if (shrunk) {
                p->nodes = shrunk;
                p->cap_nodes = w_nodes;
            }
        }
        for (int s = 0; s < at; ++s) sorted[s].node = node_remap[sorted[s].node];
        free(node_remap);
    }
    free(p->sites);
    p->sites = sorted;
    p->n_sites = at;
    p->cap_sites = at ? at : 1;
    return true;
}

/* Builds the patch table of an instantiated graph using caller-supplied driver API pointers.
 * Takes ownership of graph (kept for the node handles the exec setters need, destroyed on failure).
 * Fails closed (returns NULL) if any proposed candidate has an empty (span == 0) or overflowing
 * [base, base + span - 1] range, or if nothing is patchable or the graph is refused. */
static RtCgPatch *rt_cgp_create_with_api(RtState *st, const RtCgPatchApi *api, CUgraph graph,
                                         const RtCgpBufDesc *bufs, int nbuf) {
    RtCgPatch *p = (RtCgPatch *)calloc(1, sizeof(RtCgPatch));
    int nb = nbuf > 0 ? nbuf : 1;
    bool api_ok = api && api->get_nodes && api->node_type && api->kn_get && api->kn_set && api->fn_pinfo;
    bool ok = p && nbuf > 0 && bufs && api_ok;
    RtCgpInterval *iv = NULL;
    int n_cand = 0;
    if (ok) {
        p->api = *api;
        p->graph = graph;
        graph = NULL;
        p->nbuf = nbuf;
        p->desc = bufs;
        p->cur = (CUdeviceptr *)calloc((size_t)nb, sizeof(CUdeviceptr));
        p->ok = (bool *)calloc((size_t)nb, sizeof(bool));
        p->first = (int *)calloc((size_t)nb, sizeof(int));
        p->count = (int *)calloc((size_t)nb, sizeof(int));
        p->buf_leaf = (int *)malloc((size_t)nb * sizeof(int));
        iv = (RtCgpInterval *)malloc((size_t)nb * sizeof(*iv));
        if (p->buf_leaf) {
            for (int b = 0; b < nb; ++b) p->buf_leaf[b] = -1;
        }
        ok = p->cur && p->ok && p->first && p->count && p->buf_leaf && iv;
    }
    for (int b = 0; ok && b < nbuf; ++b) {
        p->cur[b] = bufs[b].base;
        if (!bufs[b].cand) continue;
        uint64_t last = 0u;
        if (bufs[b].span == 0u || !rt_closed_range_u64((uint64_t)bufs[b].base, (uint64_t)bufs[b].span, &last)) {
            ok = false;
            break;
        }
        if (bufs[b].base && bufs[b].limit && bufs[b].limit <= bufs[b].span) {
            p->ok[b] = true;
            iv[n_cand++] = (RtCgpInterval){ (uint64_t)bufs[b].base, last, b };
        }
    }
    if (ok && n_cand > 0) {
        if (n_cand > (1 << 29)) {
            ok = false;
        } else {
            uint32_t P = rt_cgp_next_pow2(n_cand);
            size_t nodes = (size_t)P * 2u;
            uint64_t *seg_max = (uint64_t *)malloc(nodes * sizeof(*seg_max));
            uint64_t *seg_alive_max = seg_max ? (uint64_t *)malloc(nodes * sizeof(*seg_alive_max)) : NULL;
            uint8_t *seg_has_alive = seg_alive_max ? (uint8_t *)malloc(nodes * sizeof(*seg_has_alive)) : NULL;
            if (!seg_max || !seg_alive_max || !seg_has_alive) {
                free(seg_max);
                free(seg_alive_max);
                free(seg_has_alive);
                ok = false;
            } else {
                rt_cgp_segtree_build_inplace(&p->tree, iv, n_cand, seg_max, seg_alive_max, seg_has_alive, true);
                for (int i = 0; i < p->tree.n; ++i) p->buf_leaf[p->tree.iv[i].idx] = i;
                iv = NULL;
            }
        }
    }
    free(iv);
    ok = ok && p->tree.n > 0 && rt_cgp_scan_graph(p, p->graph);
    /* A kernel node the driver cannot describe may read or write any proposed buffer through a
     * parameter this scan never saw: refuse the graph (every buffer stays staged). Also stop
     * immediately when global overflow poison fired or every candidate died during the scan. */
    ok = ok && p->n_opaque == 0 && !p->all_poisoned &&
         p->tree.P > 0u && p->tree.seg_has_alive && p->tree.seg_has_alive[1u] != 0u;
    /* A proposed buffer the graph never names is left staged: the caller proved a raw-pointer op
     * touches it, so an absent site means an access this scan cannot see. */
    if (ok) {
        for (int s = 0; s < p->n_sites; ++s) p->count[p->sites[s].buf]++;
        for (int b = 0; b < nbuf; ++b)
            if (p->count[b] == 0) rt_cgp_kill_buf(p, b);
    }
    ok = ok && rt_cgp_index_sites(p);
    bool any = false;
    for (int b = 0; ok && b < nbuf; ++b) any = any || p->ok[b];
    if (p) {
        p->desc = NULL;
        rt_cgp_segtree_free(&p->tree);
        free(p->buf_leaf);
        p->buf_leaf = NULL;
    }
    if (!ok || !any) {
        if (graph && st && st->cu.cuGraphDestroy) (void)st->cu.cuGraphDestroy(graph);
        rt_cgp_free(st, p);
        return NULL;
    }
    return p;
}

/* Builds the patch table of an instantiated graph. Takes ownership of graph (kept for the node
 * handles the exec setters need, destroyed on failure). bufs[b].cand proposes buffer b; on return
 * p->ok[b] says whether it can be retargeted. NULL when nothing is patchable or the graph is refused. */
static RtCgPatch *rt_cgp_create(RtState *st, CUgraph graph, const RtCgpBufDesc *bufs, int nbuf) {
    RtCgPatchApi api;
    if (!st || !rt_cgp_load_api(st, &api)) {
        if (graph && st && st->cu.cuGraphDestroy) (void)st->cu.cuGraphDestroy(graph);
        return NULL;
    }
    return rt_cgp_create_with_api(st, &api, graph, bufs, nbuf);
}

/* Points every site of buffer b at target (+ its offset). The exec changes only at rt_cgp_commit. */
static void rt_cgp_retarget(RtCgPatch *p, int b, CUdeviceptr target) {
    if (!p || b < 0 || b >= p->nbuf || !p->ok[b] || p->cur[b] == target) return;
    for (int s = p->first[b]; s < p->first[b] + p->count[b]; ++s) {
        const RtCgpSite *site = &p->sites[s];
        RtCgpNode *n = &p->nodes[site->node];
        uint64_t v = (uint64_t)target + site->delta;
        if (n->type == RT_CGN_KERNEL) memcpy(n->blob + site->where, &v, 8u);
        else if (n->type == RT_CGN_MEMCPY && site->where == 0u) n->mc.src_dev = (CUdeviceptr)v;
        else if (n->type == RT_CGN_MEMCPY) n->mc.dst_dev = (CUdeviceptr)v;
        else n->ms.dst = (CUdeviceptr)v;
        n->dirty = true;
    }
    p->cur[b] = target;
}

/* Pushes every retargeted node into the exec. False when a setter failed: the exec then holds a
 * mix of old and new addresses and the caller must destroy it before any launch. The exec setters
 * only affect later launches: an already enqueued or running launch (an unjoined PLAN_RUN ASYNC
 * replay) keeps the addresses it was launched with (CUDA driver API contract of
 * cuGraphExecKernelNodeSetParams / cuGraphExecMemcpyNodeSetParams / cuGraphExecMemsetNodeSetParams). */
static bool rt_cgp_commit(RtState *st, RtCgPatch *p, CUgraphExec exec) {
    bool ok = true;
    for (int i = 0; p && i < p->n_nodes; ++i) {
        RtCgpNode *n = &p->nodes[i];
        if (!n->dirty) continue;
        CUresult r = n->type == RT_CGN_KERNEL ? p->api.kn_set(exec, n->node, &n->kp)
                   : n->type == RT_CGN_MEMCPY ? p->api.mc_set(exec, n->node, &n->mc, st->cu.ctx)
                                              : p->api.ms_set(exec, n->node, &n->ms, st->cu.ctx);
        n->dirty = false;
        if (r != CUDA_SUCCESS) ok = false;
        p->node_sets++;
        st->cg_patch_node_sets++;
    }
    return ok;
}

/* True when an externally owned address is device memory of this session's device and
 * [v, v + nbytes) lies inside one allocation (queried on every bind: a foreign-device pointer, host
 * memory or a range running past its allocation is never written into a graph node). */
static bool rt_cgp_ptr_device(const RtState *st, const RtCgPatch *p, CUdeviceptr v, size_t nbytes) {
    unsigned int mtype = 0;
    int ord = -1;
    CUdeviceptr base = 0;
    size_t size = 0;
    if (!p || !p->api.ptr_attr || nbytes == 0) return false;
    if (p->api.ptr_attr(&mtype, RT_CG_PTR_ATTR_MEMORY_TYPE, v) != CUDA_SUCCESS || mtype != RT_CG_MEM_DEVICE ||
        p->api.ptr_attr(&ord, RT_CG_PTR_ATTR_DEVICE_ORDINAL, v) != CUDA_SUCCESS || ord != (int)st->cu.dev ||
        p->api.ptr_attr(&base, RT_CG_PTR_ATTR_RANGE_START, v) != CUDA_SUCCESS ||
        p->api.ptr_attr(&size, RT_CG_PTR_ATTR_RANGE_SIZE, v) != CUDA_SUCCESS)
        return false;
    return v >= base && v - base <= size && nbytes <= size - (v - base);
}

#endif /* ALIEN_ML_RT_CUDA_CG_PATCH_H */
