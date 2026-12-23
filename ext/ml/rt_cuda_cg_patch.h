#ifndef ALIEN_ML_RT_CUDA_CG_PATCH_H
#define ALIEN_ML_RT_CUDA_CG_PATCH_H

#if defined(ALIEN_ML_HAVE_GENERATED_PTX) && !defined(ALIEN_ML_HAVE_W4A_LEAVES)
#error "rt_cuda_cg_patch.h requires -DALIEN_ML_HAVE_W4A_LEAVES + rt_cuda_cg_patch_leaves.o on PTX builds"
#endif

/* -------------------------------------------------------------------------
 * CR11-W5: zero-copy CUDA Graph pointer patching (thin C11 driver shell).
 *
 * Interval sorting, static/dynamic segment trees, zero-stack O(log P) matching
 * and range poisoning, 3-D memcpy / 2-D memset extent checks, candidate validation,
 * and site counting-sort / node compaction live in freestanding Typed Alien-S
 * (ext/ml/kernels/rt_cuda_cg_patch_leaves.aln).
 * ------------------------------------------------------------------------- */

#include "rt_common.h"
#include <stddef.h>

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

typedef struct {
    int node;
    uint32_t where;
    int buf;
    uint64_t delta;
} RtCgpSite;

typedef struct {
    CUdeviceptr base;
    size_t span;
    size_t limit;
    bool cand;
} RtCgpBufDesc;

typedef struct {
    uint64_t lo;
    uint64_t last;
    int idx;
} RtCgpInterval;

typedef struct {
    uint32_t u, l, r;
} RtCgpItNode;

typedef struct {
    int64_t nbuf, n_sites, n_nodes, out_at, out_wnodes;
} RtCgpIdxMeta;

typedef struct {
    RtCgpInterval *iv;
    uint64_t *seg_max;
    uint64_t *seg_alive_max;
    uint8_t *seg_has_alive;
    int n;
    uint32_t P;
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
    bool all_poisoned;
    const RtCgpBufDesc *desc;
    RtCgpSegTree tree;
    int *buf_leaf;
    CUdeviceptr *cur;
    bool *ok;
    int *first, *count;
    int n_opaque;
    uint64_t node_sets;
    RtCublasStuckChunk *qchunk; /* pre-allocated quarantine node for p->graph (0-alloc teardown) */
} RtCgPatch;

/* ABI layout pins matching struct-layout definitions in rt_cuda_cg_patch_leaves.aln. */
_Static_assert(sizeof(bool) == 1, "bool must be 1 byte");
_Static_assert(sizeof(RtCgKernelParams) == 72, "CUDA_KERNEL_NODE_PARAMS_v2 layout");
_Static_assert(sizeof(RtCgMemcpy3D) == 200 && offsetof(RtCgMemcpy3D, src_type) == 32 &&
               offsetof(RtCgMemcpy3D, src_dev) == 48 && offsetof(RtCgMemcpy3D, src_pitch) == 72 &&
               offsetof(RtCgMemcpy3D, dst_x) == 88 && offsetof(RtCgMemcpy3D, dst_type) == 120 &&
               offsetof(RtCgMemcpy3D, dst_dev) == 136 && offsetof(RtCgMemcpy3D, dst_pitch) == 160 &&
               offsetof(RtCgMemcpy3D, width_bytes) == 176 && offsetof(RtCgMemcpy3D, depth) == 192,
               "RtCgMemcpy3D layout must match CgpMemcpy3D");
_Static_assert(sizeof(RtCgMemsetParams) == 40 && offsetof(RtCgMemsetParams, dst) == 0 &&
               offsetof(RtCgMemsetParams, pitch) == 8 && offsetof(RtCgMemsetParams, element_size) == 20 &&
               offsetof(RtCgMemsetParams, width) == 24 && offsetof(RtCgMemsetParams, height) == 32,
               "RtCgMemsetParams layout must match CgpMemset");
_Static_assert(sizeof(RtCgpInterval) == 24 && offsetof(RtCgpInterval, lo) == 0 &&
               offsetof(RtCgpInterval, last) == 8 && offsetof(RtCgpInterval, idx) == 16,
               "RtCgpInterval layout must match CgpInterval");
_Static_assert(sizeof(RtCgpSite) == 24 && offsetof(RtCgpSite, node) == 0 &&
               offsetof(RtCgpSite, where) == 4 && offsetof(RtCgpSite, buf) == 8 &&
               offsetof(RtCgpSite, delta) == 16,
               "RtCgpSite layout must match CgpSite");
_Static_assert(sizeof(RtCgpBufDesc) == 32 && offsetof(RtCgpBufDesc, base) == 0 &&
               offsetof(RtCgpBufDesc, span) == 8 && offsetof(RtCgpBufDesc, limit) == 16 &&
               offsetof(RtCgpBufDesc, cand) == 24,
               "RtCgpBufDesc layout must match CgpBufDesc");
_Static_assert(sizeof(RtCgpIdxMeta) == 40 && offsetof(RtCgpIdxMeta, n_nodes) == 16 &&
               offsetof(RtCgpIdxMeta, out_wnodes) == 32,
               "RtCgpIdxMeta layout must match CgpIdxMeta");

#ifdef ALIEN_ML_HAVE_W4A_LEAVES
extern int64_t w4a_cgp_closed_range(int64_t base, int64_t bytes, uint8_t *out_last, int64_t out_len);
extern int64_t w4a_cgp_next_pow2(int64_t n);
extern int64_t w4a_cgp_grow_cap(int64_t cur_cap, int64_t elem_sz, int64_t init_cap);
extern int64_t w4a_cgp_copy_extent(const uint8_t *mc, int64_t mc_len, int64_t side, uint8_t *out_ext, int64_t out_len);
extern int64_t w4a_cgp_memset_extent(const uint8_t *ms, int64_t ms_len, uint8_t *out_ext, int64_t out_len);
extern int64_t w4a_cgp_ptr_in_alloc(int64_t v, int64_t nbytes, int64_t base, int64_t size);
extern int64_t w4a_cgp_sort_intervals(uint8_t *iv, int64_t iv_len, int64_t n);
extern int64_t w4a_cgp_build_seg_max(const uint8_t *iv, int64_t iv_len, uint8_t *seg_max, int64_t sm_len, int64_t n, int64_t P);
extern int64_t w4a_cgp_build_seg_alive(const uint8_t *iv, int64_t iv_len, uint8_t *alive_max, int64_t am_len, uint8_t *has_alive, int64_t ha_len);
extern int64_t w4a_cgp_segtree_kill(uint8_t *alive_max, int64_t am_len, uint8_t *has_alive, int64_t ha_len, int64_t leaf_idx);
extern int64_t w4a_cgp_segtree_revive(uint8_t *alive_max, int64_t am_len, uint8_t *has_alive, int64_t ha_len, int64_t leaf_idx, int64_t leaf_last);
extern int64_t w4a_cgp_match(const uint8_t *iv, int64_t iv_len, const uint8_t *seg_max, int64_t sm_len, int64_t P, int64_t q);
extern int64_t w4a_cgp_find_overlap_pos(const uint8_t *iv, int64_t iv_len, const uint8_t *alive_max, int64_t am_len, int64_t q_lo, int64_t q_last);
extern int64_t w4a_cgp_find_overlap_zero(const uint8_t *iv, int64_t iv_len, const uint8_t *has_alive, int64_t ha_len, int64_t q_last);
extern int64_t w4a_cgp_validate_cands(const uint8_t *desc, int64_t dlen, uint8_t *iv_out, int64_t ilen, uint8_t *ok_out, int64_t olen);
extern int64_t w4a_cgp_index_sites(const uint8_t *sin, int64_t slen, uint8_t *sout, int64_t olen, uint8_t *arr, int64_t alen);

static inline bool rt_closed_range_u64(uint64_t base, uint64_t bytes, uint64_t *out_last) {
    return out_last && w4a_cgp_closed_range((int64_t)base, (int64_t)bytes, (uint8_t *)out_last, 8) != 0;
}

static inline uint32_t rt_cgp_next_pow2(int n) { return (uint32_t)w4a_cgp_next_pow2((int64_t)n); }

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
        bool slab = t->seg_alive_max && t->seg_has_alive == (uint8_t *)(t->seg_alive_max + (size_t)t->P * 2u);
        free(t->iv);
        free(t->seg_max);
        free(t->seg_alive_max);
        if (!slab) free(t->seg_has_alive);
    }
    memset(t, 0, sizeof(*t));
}

static void rt_cgp_free(RtState *st, RtCgPatch *p) {
    if (!p) return;
    if (p->graph && st) {
        if (st->cu.loaded && !st->cu.is_capturing && !st->cu.capture_stuck && st->cu.cuGraphDestroy)
            (void)st->cu.cuGraphDestroy(p->graph);
        else if (st->cu.is_capturing || st->cu.capture_stuck) {
            if (p->qchunk && p->qchunk->cap >= 1u) {
                p->qchunk->items[0] = (void *)p->graph;
                p->qchunk->len = 1u;
                rt_cublas_stuck_chunk_commit(&p->qchunk);
            } else {
                (void)rt_cublas_defer_stuck_handle((void *)p->graph);
            }
        }
    }
    free(p->qchunk);
    for (int i = 0; i < p->n_nodes; ++i) { free(p->nodes[i].blob); free(p->nodes[i].argv); }
    free(p->nodes); free(p->sites); rt_cgp_segtree_free(&p->tree);
    free(p->buf_leaf); free(p->cur); free(p->ok); free(p->first); free(p->count); free(p);
}

static void rt_cgp_segtree_build_inplace(RtCgpSegTree *t, RtCgpInterval *iv, int n,
                                         uint64_t *seg_max, uint64_t *seg_alive_max,
                                         uint8_t *seg_has_alive, bool owns_mem) {
    memset(t, 0, sizeof(*t));
    if (n <= 0) return;
    (void)w4a_cgp_sort_intervals((uint8_t *)iv, (int64_t)((size_t)n * sizeof(*iv)), (int64_t)n);
    uint32_t P = rt_cgp_next_pow2(n);
    if (P == 0u) return;
    t->iv = iv; t->seg_max = seg_max; t->seg_alive_max = seg_alive_max;
    t->seg_has_alive = seg_has_alive; t->n = n; t->P = P; t->owns_mem = owns_mem;
    int64_t iv_b = (int64_t)((size_t)n * sizeof(*iv));
    if (seg_max)
        (void)w4a_cgp_build_seg_max((const uint8_t *)iv, iv_b, (uint8_t *)seg_max, (int64_t)((size_t)P * 16u), n, P);
    if (seg_alive_max && seg_has_alive)
        (void)w4a_cgp_build_seg_alive((const uint8_t *)iv, iv_b, (uint8_t *)seg_alive_max,
                                      (int64_t)((size_t)P * 16u), seg_has_alive, (int64_t)((size_t)P * 2u));
}

static inline void rt_cgp_segtree_kill(RtCgpSegTree *t, uint32_t leaf_idx) {
    (void)w4a_cgp_segtree_kill((uint8_t *)t->seg_alive_max, (int64_t)((size_t)t->P * 16u),
                               t->seg_has_alive, (int64_t)((size_t)t->P * 2u), (int64_t)leaf_idx);
}

static int rt_cgp_match(const RtCgPatch *p, CUdeviceptr v) {
    if (!p || p->tree.n <= 0 || !p->tree.seg_max) return -1;
    return (int)w4a_cgp_match((const uint8_t *)p->tree.iv, (int64_t)((size_t)p->tree.n * sizeof(RtCgpInterval)),
                              (const uint8_t *)p->tree.seg_max, (int64_t)((size_t)p->tree.P * 16u),
                              (int64_t)p->tree.P, (int64_t)(uint64_t)v);
}

static void rt_cgp_poison_all(RtCgPatch *p) {
    if (!p || p->all_poisoned) return;
    p->all_poisoned = true;
    if (p->ok) memset(p->ok, 0, (size_t)p->nbuf * sizeof(bool));
    if (p->tree.seg_has_alive && p->tree.seg_alive_max && p->tree.P > 0u) {
        size_t nodes = (size_t)p->tree.P * 2u;
        memset(p->tree.seg_has_alive, 0, nodes);
        memset(p->tree.seg_alive_max, 0, nodes * sizeof(uint64_t));
    }
}

static void rt_cgp_poison_range(RtCgPatch *p, CUdeviceptr lo, uint64_t bytes, int keep) {
    if (!p || p->all_poisoned || p->nbuf <= 0 || p->tree.n <= 0 || bytes == 0u) return;
    uint64_t q_last = 0u;
    if (!rt_closed_range_u64((uint64_t)lo, bytes, &q_last) || !p->tree.seg_has_alive || !p->tree.seg_alive_max) {
        rt_cgp_poison_all(p);
        return;
    }
    int64_t am_b = (int64_t)((size_t)p->tree.P * 16u), ha_b = (int64_t)((size_t)p->tree.P * 2u);
    int64_t iv_b = (int64_t)((size_t)p->tree.n * sizeof(RtCgpInterval));
    int64_t leaf = -1, kept_leaf = -1;
    while ((leaf = ((uint64_t)lo != 0u)
                       ? w4a_cgp_find_overlap_pos((const uint8_t *)p->tree.iv, iv_b,
                                                  (const uint8_t *)p->tree.seg_alive_max, am_b,
                                                  (int64_t)(uint64_t)lo, (int64_t)q_last)
                       : w4a_cgp_find_overlap_zero((const uint8_t *)p->tree.iv, iv_b,
                                                   p->tree.seg_has_alive, ha_b, (int64_t)q_last)) >= 0) {
        if (w4a_cgp_segtree_kill((uint8_t *)p->tree.seg_alive_max, am_b,
                                 p->tree.seg_has_alive, ha_b, leaf) == 0) {
            rt_cgp_poison_all(p);
            return;
        }
        int bidx = p->tree.iv[leaf].idx;
        if (bidx == keep) { kept_leaf = leaf; continue; }
        if (bidx >= 0 && bidx < p->nbuf) p->ok[bidx] = false;
    }
    if (kept_leaf >= 0)
        (void)w4a_cgp_segtree_revive((uint8_t *)p->tree.seg_alive_max, am_b,
                                     p->tree.seg_has_alive, ha_b, kept_leaf, (int64_t)p->tree.iv[kept_leaf].last);
}

static inline void rt_cgp_kill_buf(RtCgPatch *p, int b) {
    if (!p || b < 0 || b >= p->nbuf) return;
    if (p->ok) p->ok[b] = false;
    if (p->buf_leaf && p->buf_leaf[b] >= 0 && p->tree.seg_has_alive && p->tree.seg_alive_max &&
        (uint32_t)p->buf_leaf[b] < (uint32_t)p->tree.n)
        rt_cgp_segtree_kill(&p->tree, (uint32_t)p->buf_leaf[b]);
}

static inline bool rt_cgp_scan_done(const RtCgPatch *p) {
    return !p || p->all_poisoned || p->n_opaque > 0 ||
           (p->tree.P > 0u && p->tree.seg_has_alive && !p->tree.seg_has_alive[1u]);
}

static bool rt_cgp_add_site(RtCgPatch *p, int node, uint32_t where, int b, uint64_t delta) {
    if (p->desc && b >= 0 && b < p->nbuf && delta >= (uint64_t)p->desc[b].limit) {
        rt_cgp_kill_buf(p, b);
        return true;
    }
    if (p->ok && b >= 0 && b < p->nbuf && !p->ok[b]) return true;
    if (p->n_sites == p->cap_sites) {
        int64_t cap = w4a_cgp_grow_cap(p->cap_sites, (int64_t)sizeof(RtCgpSite), 64);
        if (cap < 0) return false;
        RtCgpSite *ns = (RtCgpSite *)realloc(p->sites, (size_t)cap * sizeof(RtCgpSite));
        if (!ns) return false;
        p->sites = ns;
        p->cap_sites = (int)cap;
    }
    p->sites[p->n_sites++] = (RtCgpSite){ node, where, b, delta };
    return true;
}

static RtCgpNode *rt_cgp_new_node(RtCgPatch *p, RtCgNode node, int type) {
    if (p->n_nodes == p->cap_nodes) {
        int64_t cap = w4a_cgp_grow_cap(p->cap_nodes, (int64_t)sizeof(RtCgpNode), 32);
        if (cap < 0) return NULL;
        RtCgpNode *nn = (RtCgpNode *)realloc(p->nodes, (size_t)cap * sizeof(RtCgpNode));
        if (!nn) return NULL;
        p->nodes = nn;
        p->cap_nodes = (int)cap;
    }
    RtCgpNode *n = &p->nodes[p->n_nodes];
    memset(n, 0, sizeof(*n));
    n->node = node;
    n->type = type;
    return n;
}

static bool rt_cgp_param_layout(const RtCgPatch *p, const RtCgKernelParams *kp, size_t *off, size_t *sz,
                                int *n_out, size_t *blob_out) {
    size_t blob = 0;
    int n = 0;
    for (; n < RT_CGP_MAX_PARAMS; ++n) {
        CUresult r = kp->func ? p->api.fn_pinfo(kp->func, (size_t)n, &off[n], &sz[n])
                   : (kp->kern && p->api.kern_pinfo) ? p->api.kern_pinfo(kp->kern, (size_t)n, &off[n], &sz[n]) : 801;
        if (r == 1) break;
        if (r != CUDA_SUCCESS || sz[n] == 0 || off[n] > RT_CGP_MAX_PARAM_BYTES ||
            sz[n] > RT_CGP_MAX_PARAM_BYTES - off[n]) return false;
        if (off[n] + sz[n] > blob) blob = off[n] + sz[n];
    }
    if (n == RT_CGP_MAX_PARAMS) return false;
    *n_out = n; *blob_out = blob;
    return true;
}

static bool rt_cgp_keep_kernel(RtCgPatch *p, RtCgNode node, const RtCgKernelParams *kp, const size_t *off,
                               const size_t *sz, int n, size_t blob) {
    RtCgpNode *rec = rt_cgp_new_node(p, node, RT_CGN_KERNEL);
    if (!rec) return false;
    rec->blob = (uint8_t *)calloc(blob ? blob : 1, 1);
    rec->argv = (void **)calloc((size_t)(n ? n : 1), sizeof(void *));
    if (!rec->blob || !rec->argv) { free(rec->blob); free(rec->argv); return false; }
    for (int i = 0; i < n; ++i) {
        memcpy(rec->blob + off[i], kp->kernel_params[i], sz[i]);
        rec->argv[i] = rec->blob + off[i];
    }
    rec->kp = *kp; rec->kp.kernel_params = rec->argv; rec->kp.extra = NULL;
    p->n_nodes++;
    return true;
}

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
    for (int i = 0; i < n && !rt_cgp_scan_done(p); ++i) {
        for (size_t k = 0; k + 8u <= sz[i]; k += 8u) {
            uint64_t v = 0;
            memcpy(&v, (const uint8_t *)kp.kernel_params[i] + k, 8u);
            int b = rt_cgp_match(p, (CUdeviceptr)v);
            if (b >= 0 && p->ok[b]) {
                uint64_t delta = v - (uint64_t)p->desc[b].base;
                if (delta >= (uint64_t)p->desc[b].limit) {
                    rt_cgp_kill_buf(p, b);
                    if (rt_cgp_scan_done(p)) break;
                } else if (!rt_cgp_add_site(p, node_idx, (uint32_t)(off[i] + k), b, delta)) return false;
            }
        }
    }
    int w = first;
    for (int s = first; s < p->n_sites; ++s) if (p->ok[p->sites[s].buf]) p->sites[w++] = p->sites[s];
    p->n_sites = w;
    if (p->n_sites == first || rt_cgp_scan_done(p)) { p->n_sites = first; return true; }
    return rt_cgp_keep_kernel(p, node, &kp, off, sz, n, blob);
}

static bool rt_cgp_scan_addr(RtCgPatch *p, int node_idx, uint32_t where, CUdeviceptr base,
                             uint64_t extent, bool ext_ok, bool *any) {
    if (rt_cgp_scan_done(p)) return true;
    if (!ext_ok) { rt_cgp_poison_all(p); return true; }
    int b = rt_cgp_match(p, base);
    rt_cgp_poison_range(p, base, extent ? extent : 1u, b);
    if (rt_cgp_scan_done(p) || b < 0 || !p->ok[b]) return true;
    uint64_t delta = (uint64_t)base - (uint64_t)p->desc[b].base, end_off = 0u;
    if (__builtin_add_overflow(delta, extent, &end_off) || end_off > (uint64_t)p->desc[b].limit ||
        delta >= (uint64_t)p->desc[b].limit) {
        rt_cgp_kill_buf(p, b);
        return true;
    }
    *any = true;
    return rt_cgp_add_site(p, node_idx, where, b, delta);
}

static bool rt_cgp_scan_memcpy(RtCgPatch *p, RtCgNode node, bool *refuse) {
    if (rt_cgp_scan_done(p)) return true;
    RtCgMemcpy3D m;
    memset(&m, 0, sizeof(m));
    if (!p->api.mc_get || p->api.mc_get(node, &m) != CUDA_SUCCESS) { *refuse = true; return true; }
    bool any = false;
    int first = p->n_sites, idx = p->n_nodes;
    if (m.src_type == RT_CG_MEM_DEVICE || m.src_type == RT_CG_MEM_UNIFIED) {
        uint64_t ext = 0u;
        bool ok = w4a_cgp_copy_extent((const uint8_t *)&m, (int64_t)sizeof(m), 0, (uint8_t *)&ext, 8) != 0;
        if (!rt_cgp_scan_addr(p, idx, 0u, m.src_dev, ext, ok, &any)) return false;
    }
    if (!rt_cgp_scan_done(p) && (m.dst_type == RT_CG_MEM_DEVICE || m.dst_type == RT_CG_MEM_UNIFIED)) {
        uint64_t ext = 0u;
        bool ok = w4a_cgp_copy_extent((const uint8_t *)&m, (int64_t)sizeof(m), 1, (uint8_t *)&ext, 8) != 0;
        if (!rt_cgp_scan_addr(p, idx, 1u, m.dst_dev, ext, ok, &any)) return false;
    }
    int w = first;
    for (int s = first; s < p->n_sites; ++s) if (p->ok[p->sites[s].buf]) p->sites[w++] = p->sites[s];
    p->n_sites = w;
    if (!any || p->n_sites == first || rt_cgp_scan_done(p)) { p->n_sites = first; return true; }
    if (!p->api.mc_set) { *refuse = true; return true; }
    RtCgpNode *rec = rt_cgp_new_node(p, node, RT_CGN_MEMCPY);
    if (!rec) return false;
    rec->mc = m; p->n_nodes++;
    return true;
}

static bool rt_cgp_scan_memset(RtCgPatch *p, RtCgNode node, bool *refuse) {
    if (rt_cgp_scan_done(p)) return true;
    RtCgMemsetParams m;
    memset(&m, 0, sizeof(m));
    if (!p->api.ms_get || p->api.ms_get(node, &m) != CUDA_SUCCESS) { *refuse = true; return true; }
    uint64_t ext = 0u;
    bool ext_ok = w4a_cgp_memset_extent((const uint8_t *)&m, (int64_t)sizeof(m), (uint8_t *)&ext, 8) != 0;
    int first = p->n_sites;
    bool any = false;
    if (!rt_cgp_scan_addr(p, p->n_nodes, 0u, m.dst, ext, ext_ok, &any)) return false;
    if (!any || p->n_sites == first || rt_cgp_scan_done(p)) { p->n_sites = first; return true; }
    if (!p->api.ms_set) { *refuse = true; return true; }
    RtCgpNode *rec = rt_cgp_new_node(p, node, RT_CGN_MEMSET);
    if (!rec) return false;
    rec->ms = m; p->n_nodes++;
    return true;
}

static bool rt_cgp_scan_graph(RtCgPatch *p, CUgraph graph) {
    if (rt_cgp_scan_done(p)) return true;
    size_t n = 0;
    if (p->api.get_nodes(graph, NULL, &n) != CUDA_SUCCESS || n == 0 || n > (size_t)INT_MAX / 2) return false;
    RtCgNode *nodes = RT_SCRATCH_OOM_HIT(7) ? NULL : (RtCgNode *)malloc(n * sizeof(*nodes));
    size_t *pscr = RT_SCRATCH_OOM_HIT(8) ? NULL : (size_t *)malloc(2u * RT_CGP_MAX_PARAMS * sizeof(size_t));
    if (!nodes || !pscr) { free(nodes); free(pscr); return false; }
    bool ok = p->api.get_nodes(graph, nodes, &n) == CUDA_SUCCESS, refuse = false;
    for (size_t i = 0; ok && !refuse && !rt_cgp_scan_done(p) && i < n; ++i) {
        int t = -1;
        if (p->api.node_type(nodes[i], &t) != CUDA_SUCCESS) { refuse = true; break; }
        switch (t) {
            case RT_CGN_KERNEL: ok = rt_cgp_scan_kernel(p, nodes[i], pscr, pscr + RT_CGP_MAX_PARAMS); break;
            case RT_CGN_MEMCPY: ok = rt_cgp_scan_memcpy(p, nodes[i], &refuse); break;
            case RT_CGN_MEMSET: ok = rt_cgp_scan_memset(p, nodes[i], &refuse); break;
            case RT_CGN_HOST: case RT_CGN_EMPTY: case RT_CGN_WAIT_EVENT: case RT_CGN_EVENT_RECORD: break;
            default: refuse = true; break;
        }
    }
    free(pscr); free(nodes);
    return ok && !refuse;
}

static bool rt_cgp_index_sites(RtCgPatch *p) {
    size_t nb = (size_t)(p->nbuf > 0 ? p->nbuf : 1);
    size_t nb_a4 = (nb + 3u) & ~(size_t)3u;
    size_t nn = (size_t)(p->n_nodes > 0 ? p->n_nodes : 0);
    size_t off_first = 40u + nb_a4, off_count = off_first + nb * 4u, off_remap = off_count + nb * 8u;
    size_t slab_sz = off_remap + nn * 4u;
    RtCgpSite *sorted = (RtCgpSite *)malloc((size_t)(p->n_sites ? p->n_sites : 1) * sizeof(*sorted));
    uint8_t *arr = (sorted && !(nn > 0 && RT_SCRATCH_OOM_HIT(10))) ? (uint8_t *)malloc(slab_sz) : NULL;
    if (!sorted || !arr) { free(sorted); free(arr); return false; }
    RtCgpIdxMeta meta = { p->nbuf, p->n_sites, p->n_nodes, 0, 0 };
    memcpy(arr, &meta, sizeof(meta));
    memcpy(arr + 40u, p->ok, (size_t)p->nbuf);
    int64_t at = w4a_cgp_index_sites((const uint8_t *)p->sites, (int64_t)((size_t)p->n_sites * sizeof(RtCgpSite)),
                                     (uint8_t *)sorted, (int64_t)((size_t)(p->n_sites ? p->n_sites : 1) * sizeof(RtCgpSite)),
                                     arr, (int64_t)slab_sz);
    if (at < 0) { free(sorted); free(arr); return false; }
    memcpy(p->first, arr + off_first, (size_t)p->nbuf * sizeof(int));
    memcpy(p->count, arr + off_count, (size_t)p->nbuf * sizeof(int));
    if (p->n_nodes > 0) {
        const int *remap = (const int *)(arr + off_remap);
        int w_nodes = 0;
        for (int i = 0; i < p->n_nodes; ++i) {
            if (remap[i] < 0) { free(p->nodes[i].blob); free(p->nodes[i].argv); }
            else { if (w_nodes != i) p->nodes[w_nodes] = p->nodes[i]; w_nodes++; }
        }
        p->n_nodes = w_nodes;
        if (w_nodes == 0) { free(p->nodes); p->nodes = NULL; p->cap_nodes = 0; }
        else if (w_nodes < p->cap_nodes) {
            RtCgpNode *sh = (RtCgpNode *)realloc(p->nodes, (size_t)w_nodes * sizeof(*sh));
            if (sh) { p->nodes = sh; p->cap_nodes = w_nodes; }
        }
    }
    free(arr);
    free(p->sites);
    p->sites = sorted; p->n_sites = (int)at; p->cap_sites = at ? (int)at : 1;
    return true;
}

static RtCgPatch *rt_cgp_create_with_api(RtState *st, const RtCgPatchApi *api, CUgraph graph,
                                         const RtCgpBufDesc *bufs, int nbuf) {
    RtCgPatch *p = (RtCgPatch *)calloc(1, sizeof(RtCgPatch));
    size_t nb = (size_t)(nbuf > 0 ? nbuf : 1);
    bool ok = p && nbuf > 0 && bufs && api && api->get_nodes && api->node_type &&
              api->kn_get && api->kn_set && api->fn_pinfo;
    RtCgpInterval *iv = NULL;
    int64_t n_cand = 0;
    if (ok) {
        p->api = *api; p->graph = graph; graph = NULL; p->nbuf = nbuf; p->desc = bufs;
        p->cur = (CUdeviceptr *)calloc(nb, sizeof(CUdeviceptr));
        p->ok = (bool *)calloc(nb, sizeof(bool));
        p->first = (int *)calloc(nb, sizeof(int));
        p->count = (int *)calloc(nb, sizeof(int));
        p->buf_leaf = (int *)malloc(nb * sizeof(int));
        p->qchunk = rt_cublas_stuck_chunk_alloc(1u);
        iv = (RtCgpInterval *)malloc(nb * sizeof(*iv));
        ok = p->cur && p->ok && p->first && p->count && p->buf_leaf && p->qchunk && iv;
        for (int b = 0; ok && b < nbuf; ++b) { p->cur[b] = bufs[b].base; p->buf_leaf[b] = -1; }
    }
    if (ok) {
        n_cand = w4a_cgp_validate_cands((const uint8_t *)bufs, (int64_t)((size_t)nbuf * sizeof(*bufs)),
                                        (uint8_t *)iv, (int64_t)(nb * sizeof(*iv)), (uint8_t *)p->ok, (int64_t)nb);
        if (n_cand < 0) ok = false;
    }
    if (ok && n_cand > 0) {
        uint32_t P = rt_cgp_next_pow2((int)n_cand);
        uint64_t *seg_max = P ? (uint64_t *)malloc((size_t)P * 16u) : NULL;
        uint8_t *alive_slab = seg_max ? (uint8_t *)malloc((size_t)P * 18u) : NULL;
        if (!alive_slab) { free(seg_max); ok = false; }
        else {
            rt_cgp_segtree_build_inplace(&p->tree, iv, (int)n_cand, seg_max,
                                         (uint64_t *)alive_slab, alive_slab + (size_t)P * 16u, true);
            for (int i = 0; i < p->tree.n; ++i) p->buf_leaf[p->tree.iv[i].idx] = i;
            iv = NULL;
        }
    }
    free(iv);
    ok = ok && p->tree.n > 0 && rt_cgp_scan_graph(p, p->graph) && p->n_opaque == 0 && !p->all_poisoned &&
         p->tree.P > 0u && p->tree.seg_has_alive && p->tree.seg_has_alive[1u] != 0u;
    if (ok) {
        for (int s = 0; s < p->n_sites; ++s) p->count[p->sites[s].buf]++;
        for (int b = 0; b < nbuf; ++b) if (p->count[b] == 0) rt_cgp_kill_buf(p, b);
    }
    ok = ok && rt_cgp_index_sites(p);
    bool any = false;
    for (int b = 0; ok && b < nbuf; ++b) any = any || p->ok[b];
    if (p) { p->desc = NULL; rt_cgp_segtree_free(&p->tree); free(p->buf_leaf); p->buf_leaf = NULL; }
    if (!ok || !any) {
        if (graph && st && st->cu.cuGraphDestroy) (void)st->cu.cuGraphDestroy(graph);
        rt_cgp_free(st, p);
        return NULL;
    }
    return p;
}

static RtCgPatch *rt_cgp_create(RtState *st, CUgraph graph, const RtCgpBufDesc *bufs, int nbuf) {
    RtCgPatchApi api;
    if (!st || !rt_cgp_load_api(st, &api)) {
        if (graph && st && st->cu.cuGraphDestroy) (void)st->cu.cuGraphDestroy(graph);
        return NULL;
    }
    return rt_cgp_create_with_api(st, &api, graph, bufs, nbuf);
}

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
        p->node_sets++; st->cg_patch_node_sets++;
    }
    return ok;
}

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
    return w4a_cgp_ptr_in_alloc((int64_t)(uint64_t)v, (int64_t)nbytes, (int64_t)(uint64_t)base, (int64_t)size) != 0;
}
#else
static inline bool rt_closed_range_u64(uint64_t base, uint64_t bytes, uint64_t *out_last) {
    if (bytes == 0u || bytes - 1u > UINT64_MAX - base) return false;
    if (out_last) *out_last = base + (bytes - 1u);
    return true;
}
static inline uint32_t rt_cgp_next_pow2(int n) {
    uint32_t p = 1u;
    if (n <= 0 || n > (1 << 29)) return 0u;
    while (p < (uint32_t)n) p <<= 1;
    return p;
}
static inline void rt_cgp_segtree_free(RtCgpSegTree *t) { if (t) memset(t, 0, sizeof(*t)); }
static inline void rt_cgp_free(RtState *st, RtCgPatch *p) { (void)st; (void)p; }
static inline void rt_cgp_segtree_build_inplace(RtCgpSegTree *t, RtCgpInterval *iv, int n, uint64_t *sm,
                                                uint64_t *am, uint8_t *ha, bool owns) {
    (void)iv; (void)n; (void)sm; (void)am; (void)ha; (void)owns; if (t) memset(t, 0, sizeof(*t));
}
static inline void rt_cgp_segtree_kill(RtCgpSegTree *t, uint32_t leaf_idx) { (void)t; (void)leaf_idx; }
static inline int rt_cgp_match(const RtCgPatch *p, CUdeviceptr v) { (void)p; (void)v; return -1; }
static inline void rt_cgp_poison_range(RtCgPatch *p, CUdeviceptr lo, uint64_t bytes, int keep) {
    (void)p; (void)lo; (void)bytes; (void)keep;
}
static inline bool rt_cgp_scan_addr(RtCgPatch *p, int ni, uint32_t w, CUdeviceptr b, uint64_t n,
                                    bool written, bool *ref) {
    (void)p; (void)ni; (void)w; (void)b; (void)n; (void)written; if (ref) *ref = true; return false;
}
static inline bool rt_cgp_scan_graph(RtCgPatch *p, CUgraph g) { (void)p; (void)g; return false; }
static inline RtCgPatch *rt_cgp_create_with_api(RtState *st, const RtCgPatchApi *a, CUgraph g, const RtCgpBufDesc *b, int n) {
    (void)st; (void)a; (void)g; (void)b; (void)n; return NULL;
}
static inline RtCgPatch *rt_cgp_create(RtState *st, CUgraph g, const RtCgpBufDesc *b, int n) {
    (void)st; (void)g; (void)b; (void)n; return NULL;
}
static inline void rt_cgp_retarget(RtCgPatch *p, int b, CUdeviceptr t) { (void)p; (void)b; (void)t; }
static inline bool rt_cgp_commit(RtState *st, RtCgPatch *p, CUgraphExec e) { (void)st; (void)p; (void)e; return false; }
static inline bool rt_cgp_ptr_device(const RtState *st, const RtCgPatch *p, CUdeviceptr v, size_t n) {
    (void)st; (void)p; (void)v; (void)n; return false;
}
#endif

#endif /* ALIEN_ML_RT_CUDA_CG_PATCH_H */
