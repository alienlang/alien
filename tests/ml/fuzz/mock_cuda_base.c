/* tests/ml/fuzz/mock_cuda_base.c -- The base mock CUDA driver under the two Alien mock drivers (w3_mock_cuda_ext.aln and
 * ../fixtures/m13_cr8_r89_defer_cuda.aln). build_mock_cuda.aln compiles it with every entry point that the Alien driver
 * exports renamed to mock_base_<name>, so this file only opens up static functions and variables of mock_libcuda.c and
 * pins the struct layouts that the drivers use. */
#include "mock_libcuda.c"

_Static_assert(sizeof(struct CUstream_st) == 24 && offsetof(struct CUstream_st, flags) == 0 && offsetof(struct CUstream_st, magic) == 8 &&
               offsetof(struct CUstream_st, enqueue_host) == 16 && MOCK_STREAM_MAGIC == UINT64_C(0x4d4f434b53545231), "stream");
_Static_assert(sizeof(struct CUevent_st) == 32 && offsetof(struct CUevent_st, flags) == 4 && offsetof(struct CUevent_st, recorded) == 8 &&
               offsetof(struct CUevent_st, ts) == 16 && offsetof(struct CUfunc_st, max_dynamic_smem) == 128 && CLOCK_MONOTONIC == 1, "event, function");
_Static_assert(sizeof(MockGraphNode) == 520 && offsetof(MockGraphNode, func) == 8 && offsetof(MockGraphNode, gx) == 16 &&
               offsetof(MockGraphNode, bz) == 36 && MOCK_NODE_LAUNCH == 1 && MOCK_HOST_CTX_MAX == 160, "graph node");
_Static_assert(sizeof(struct CUgraph_st) == 24 && sizeof(struct CUgraphExec_st) == 16, "graphs");

void *mbx_state(void) { static uint64_t words[3 + 4096]; return words; }
CUstream *mbx_default_stream(void) { return &g_stream; }
void mbx_log(const char *name) { mock_log_call(name); }
int mbx_ctx_fault(void) { return g_mock_ctx_fault; }
int mbx_capture_active(void) { return g_capture != NULL; }
int mbx_capturing(CUstream s) { return mock_capturing(s); }
int mbx_legacy_conflict(void) { return mock_legacy_conflict(); }
CUresult mbx_violation(int code) { return mock_capture_violation((CUresult)code); }
void mbx_capture_drop(void) {
    if (g_capture) { free(g_capture->nodes); free(g_capture); }
    g_capture = NULL; g_capture_invalid = 0;
}
CUresult mbx_enqueue_host(CUstream s, MockHostFn fn, const void *ctx, size_t n) { return mock_enqueue_host(s, fn, ctx, n); }
CUresult mbx_memset_async(CUdeviceptr d, unsigned v, unsigned elem, size_t n, CUstream s) { return mock_memset_async(d, v, elem, n, s); }
void mbx_memset_exec(CUdeviceptr d, unsigned v, unsigned elem, size_t n) { mock_memset_exec(d, v, elem, n); }
void mbx_dispatch(const MockGraphNode *n) { mock_dispatch_kernel(n->func, n); }
