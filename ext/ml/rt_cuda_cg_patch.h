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

typedef struct RtCgPatch {
    RtCgPatchApi api;
    CUgraph graph;
    RtCgpNode *nodes;
    int n_nodes, cap_nodes;
    RtCgpSite *sites;
    int n_sites, cap_sites;
    int nbuf;
    const RtCgpBufDesc *desc; /* valid only while scanning */
    int *order;               /* candidate indices sorted by base (scan only) */
    int n_order;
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
    free(p->order);
    free(p->cur);
    free(p->ok);
    free(p->first);
    free(p->count);
    free(p);
}

/* Index of the candidate buffer whose [base, base + span) holds v, or -1 (binary search). */
static int rt_cgp_match(const RtCgPatch *p, CUdeviceptr v) {
    int lo = 0, hi = p->n_order - 1, hit = -1;
    while (lo <= hi) {
        int mid = lo + (hi - lo) / 2;
        if (p->desc[p->order[mid]].base <= v) { hit = mid; lo = mid + 1; }
        else hi = mid - 1;
    }
    if (hit < 0) return -1;
    const RtCgpBufDesc *d = &p->desc[p->order[hit]];
    return v - d->base < d->span ? p->order[hit] : -1;
}

/* Drops every candidate whose range intersects [lo, hi) without being the attributed buffer. */
static void rt_cgp_poison_range(RtCgPatch *p, CUdeviceptr lo, CUdeviceptr hi, int keep) {
    for (int k = 0; k < p->n_order; ++k) {
        int b = p->order[k];
        const RtCgpBufDesc *d = &p->desc[b];
        if (b != keep && lo < d->base + d->span && d->base < hi) p->ok[b] = false;
    }
}

/* Appends a site for buffer b; false only on host allocation failure. */
static bool rt_cgp_add_site(RtCgPatch *p, int node, uint32_t where, int b, uint64_t delta) {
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
    if (delta >= p->desc[b].limit) p->ok[b] = false;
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

/* Scans one kernel node: every 8-byte aligned parameter word inside a candidate buffer is a site.
 * Nodes the driver cannot describe count as opaque. False only on host allocation failure. */
static bool rt_cgp_scan_kernel(RtCgPatch *p, RtCgNode node) {
    static size_t off[RT_CGP_MAX_PARAMS], sz[RT_CGP_MAX_PARAMS];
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
    for (int i = 0; i < n; ++i) {
        for (size_t k = 0; k + 8u <= sz[i]; k += 8u) {
            uint64_t v = 0;
            memcpy(&v, (const uint8_t *)kp.kernel_params[i] + k, 8u);
            int b = rt_cgp_match(p, (CUdeviceptr)v);
            if (b >= 0 && !rt_cgp_add_site(p, node_idx, (uint32_t)(off[i] + k), b, v - p->desc[b].base))
                return false;
        }
    }
    if (p->n_sites == first) return true;
    if (!rt_cgp_keep_kernel(p, node, &kp, off, sz, n, blob)) return false;
    return true;
}

/* Saturating a + b. */
static inline uint64_t rt_cgp_sat_add(uint64_t a, uint64_t b) {
    uint64_t r;
    return __builtin_add_overflow(a, b, &r) ? UINT64_MAX : r;
}

/* Saturating a * b. */
static inline uint64_t rt_cgp_sat_mul(uint64_t a, uint64_t b) {
    uint64_t r;
    return __builtin_mul_overflow(a, b, &r) ? UINT64_MAX : r;
}

/* Attributes one device-side copy / fill address: a site when it starts inside a candidate whose
 * logical size holds the whole extent, otherwise every candidate the extent reaches is dropped. */
static bool rt_cgp_scan_addr(RtCgPatch *p, int node_idx, uint32_t where, CUdeviceptr base, uint64_t extent,
                             bool *any) {
    int b = rt_cgp_match(p, base);
    uint64_t hi = rt_cgp_sat_add(base, extent ? extent : 1u);
    rt_cgp_poison_range(p, base, (CUdeviceptr)hi, b);
    if (b < 0) return true;
    uint64_t delta = base - p->desc[b].base;
    if (rt_cgp_sat_add(delta, extent) > p->desc[b].limit) p->ok[b] = false;
    *any = true;
    return rt_cgp_add_site(p, node_idx, where, b, delta);
}

/* Conservative byte extent of one side of a 3-D copy measured from its base address. */
static uint64_t rt_cgp_copy_extent(size_t x, size_t y, size_t z, size_t pitch, size_t height,
                                   const RtCgMemcpy3D *m) {
    uint64_t pt = pitch > m->width_bytes ? pitch : m->width_bytes;
    uint64_t ht = height > m->height ? height : m->height;
    uint64_t rows = rt_cgp_sat_add(rt_cgp_sat_add(y, m->height ? m->height - 1u : 0u),
                                   rt_cgp_sat_mul(rt_cgp_sat_add(z, m->depth ? m->depth - 1u : 0u), ht));
    return rt_cgp_sat_add(rt_cgp_sat_add(x, rt_cgp_sat_mul(rows, pt)), m->width_bytes);
}

/* Scans a memcpy node (device-side source / destination addresses). False on allocation failure
 * or when the node cannot be read while it might touch a candidate (the graph is then refused). */
static bool rt_cgp_scan_memcpy(RtCgPatch *p, RtCgNode node, bool *refuse) {
    RtCgMemcpy3D m;
    memset(&m, 0, sizeof(m));
    if (!p->api.mc_get || p->api.mc_get(node, &m) != CUDA_SUCCESS) { *refuse = true; return true; }
    bool any = false;
    int idx = p->n_nodes;
    if ((m.src_type == RT_CG_MEM_DEVICE || m.src_type == RT_CG_MEM_UNIFIED) &&
        !rt_cgp_scan_addr(p, idx, 0u, m.src_dev,
                          rt_cgp_copy_extent(m.src_x, m.src_y, m.src_z, m.src_pitch, m.src_height, &m), &any))
        return false;
    if ((m.dst_type == RT_CG_MEM_DEVICE || m.dst_type == RT_CG_MEM_UNIFIED) &&
        !rt_cgp_scan_addr(p, idx, 1u, m.dst_dev,
                          rt_cgp_copy_extent(m.dst_x, m.dst_y, m.dst_z, m.dst_pitch, m.dst_height, &m), &any))
        return false;
    if (!any) return true;
    if (!p->api.mc_set) { *refuse = true; return true; }
    RtCgpNode *rec = rt_cgp_new_node(p, node, RT_CGN_MEMCPY);
    if (!rec) return false;
    rec->mc = m;
    p->n_nodes++;
    return true;
}

/* Scans a memset node (its destination rows). Same contract as rt_cgp_scan_memcpy. */
static bool rt_cgp_scan_memset(RtCgPatch *p, RtCgNode node, bool *refuse) {
    RtCgMemsetParams m;
    memset(&m, 0, sizeof(m));
    if (!p->api.ms_get || p->api.ms_get(node, &m) != CUDA_SUCCESS) { *refuse = true; return true; }
    uint64_t row = rt_cgp_sat_mul(m.width, m.element_size);
    uint64_t ext = rt_cgp_sat_add(rt_cgp_sat_mul(m.height ? m.height - 1u : 0u, m.pitch), row);
    bool any = false;
    if (!rt_cgp_scan_addr(p, p->n_nodes, 0u, m.dst, ext, &any)) return false;
    if (!any) return true;
    if (!p->api.ms_set) { *refuse = true; return true; }
    RtCgpNode *rec = rt_cgp_new_node(p, node, RT_CGN_MEMSET);
    if (!rec) return false;
    rec->ms = m;
    p->n_nodes++;
    return true;
}

/* Scans every node of the template. False when the graph must be refused as a whole. */
static bool rt_cgp_scan_graph(RtCgPatch *p, CUgraph graph) {
    size_t n = 0;
    if (p->api.get_nodes(graph, NULL, &n) != CUDA_SUCCESS || n == 0 || n > (size_t)INT_MAX / 2) return false;
    RtCgNode *nodes = (RtCgNode *)malloc(n * sizeof(*nodes));
    if (!nodes) return false;
    bool ok = p->api.get_nodes(graph, nodes, &n) == CUDA_SUCCESS, refuse = false;
    for (size_t i = 0; ok && !refuse && i < n; ++i) {
        int t = -1;
        if (p->api.node_type(nodes[i], &t) != CUDA_SUCCESS) { refuse = true; break; }
        switch (t) {
            case RT_CGN_KERNEL: ok = rt_cgp_scan_kernel(p, nodes[i]); break;
            case RT_CGN_MEMCPY: ok = rt_cgp_scan_memcpy(p, nodes[i], &refuse); break;
            case RT_CGN_MEMSET: ok = rt_cgp_scan_memset(p, nodes[i], &refuse); break;
            case RT_CGN_HOST: case RT_CGN_EMPTY: case RT_CGN_WAIT_EVENT: case RT_CGN_EVENT_RECORD: break;
            default: refuse = true; break; /* child graphs, conditionals, alloc / free, batch mem ops */
        }
    }
    free(nodes);
    return ok && !refuse;
}

/* Sorts sites by buffer (stable counting sort) and fills the per-buffer ranges, dropping the sites
 * of buffers that ended up unpatchable and any node left without sites. False on allocation failure. */
static bool rt_cgp_index_sites(RtCgPatch *p) {
    RtCgpSite *sorted = (RtCgpSite *)malloc((size_t)(p->n_sites ? p->n_sites : 1) * sizeof(*sorted));
    if (!sorted) return false;
    memset(p->count, 0, (size_t)p->nbuf * sizeof(int));
    for (int s = 0; s < p->n_sites; ++s)
        if (p->ok[p->sites[s].buf]) p->count[p->sites[s].buf]++;
    int at = 0;
    for (int b = 0; b < p->nbuf; ++b) { p->first[b] = at; at += p->count[b]; }
    int *fill = p->order; /* reuse as a cursor array (nbuf ints) */
    for (int b = 0; b < p->nbuf; ++b) fill[b] = p->first[b];
    for (int s = 0; s < p->n_sites; ++s) {
        int b = p->sites[s].buf;
        if (p->ok[b]) sorted[fill[b]++] = p->sites[s];
    }
    free(p->sites);
    p->sites = sorted;
    p->n_sites = at;
    p->cap_sites = at ? at : 1;
    return true;
}

/* Builds the patch table of an instantiated graph. Takes ownership of graph (kept for the node
 * handles the exec setters need, destroyed on failure). bufs[b].cand proposes buffer b; on return
 * p->ok[b] says whether it can be retargeted. NULL when nothing is patchable or the graph is refused. */
static RtCgPatch *rt_cgp_create(RtState *st, CUgraph graph, const RtCgpBufDesc *bufs, int nbuf) {
    RtCgPatch *p = (RtCgPatch *)calloc(1, sizeof(RtCgPatch));
    int nb = nbuf > 0 ? nbuf : 1;
    bool ok = p && nbuf > 0 && rt_cgp_load_api(st, &p->api);
    if (ok) {
        p->graph = graph;
        graph = NULL;
        p->nbuf = nbuf;
        p->desc = bufs;
        p->order = (int *)malloc((size_t)nb * sizeof(int));
        p->cur = (CUdeviceptr *)calloc((size_t)nb, sizeof(CUdeviceptr));
        p->ok = (bool *)calloc((size_t)nb, sizeof(bool));
        p->first = (int *)calloc((size_t)nb, sizeof(int));
        p->count = (int *)calloc((size_t)nb, sizeof(int));
        ok = p->order && p->cur && p->ok && p->first && p->count;
    }
    for (int b = 0; ok && b < nbuf; ++b) {
        p->cur[b] = bufs[b].base;
        p->ok[b] = bufs[b].cand && bufs[b].base && bufs[b].span && bufs[b].limit && bufs[b].limit <= bufs[b].span;
        if (!p->ok[b]) continue;
        int k = p->n_order++; /* insertion sort by base: candidates are few hundred at most */
        while (k > 0 && bufs[p->order[k - 1]].base > bufs[b].base) { p->order[k] = p->order[k - 1]; --k; }
        p->order[k] = b;
    }
    ok = ok && p->n_order > 0 && rt_cgp_scan_graph(p, p->graph);
    /* A kernel node the driver cannot describe may read or write any proposed buffer through a
     * parameter this scan never saw: refuse the graph (every buffer stays staged). */
    ok = ok && p->n_opaque == 0;
    /* A proposed buffer the graph never names is left staged: the caller proved a raw-pointer op
     * touches it, so an absent site means an access this scan cannot see. */
    if (ok) {
        for (int s = 0; s < p->n_sites; ++s) p->count[p->sites[s].buf]++;
        for (int b = 0; b < nbuf; ++b)
            if (p->count[b] == 0) p->ok[b] = false;
    }
    ok = ok && rt_cgp_index_sites(p);
    bool any = false;
    for (int b = 0; ok && b < nbuf; ++b) any = any || p->ok[b];
    if (p) p->desc = NULL;
    if (!ok || !any) {
        if (graph && st->cu.cuGraphDestroy) (void)st->cu.cuGraphDestroy(graph);
        rt_cgp_free(st, p);
        return NULL;
    }
    return p;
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
