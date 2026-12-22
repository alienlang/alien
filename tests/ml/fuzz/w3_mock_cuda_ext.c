/* tests/ml/fuzz/w3_mock_cuda_ext.c -- Thin C11 base-mock shim for w3_mock_cuda_ext.aln.
 * Includes ext/ml/mock_libcuda.c with overridden symbols renamed to w3_base_* so Pure-Alien exports take over. */
#define cuLaunchKernel w3_base_cuLaunchKernel
#define cuStreamCreate w3_base_cuStreamCreate
#define cuStreamSynchronize w3_base_cuStreamSynchronize
#define cuStreamDestroy_v2 w3_base_cuStreamDestroy_v2
#define cuStreamQuery w3_base_cuStreamQuery
#define cuEventQuery w3_base_cuEventQuery
#define cuStreamWaitEvent w3_base_cuStreamWaitEvent
#define cuMemAlloc_v2 w3_base_cuMemAlloc_v2
#define cuMemFree_v2 w3_base_cuMemFree_v2
#define cuMemGetInfo_v2 w3_base_cuMemGetInfo_v2
#define cuDeviceGetAttribute w3_base_cuDeviceGetAttribute
#define cuFuncSetAttribute w3_base_cuFuncSetAttribute
#define cuMemcpyDtoDAsync_v2 w3_base_cuMemcpyDtoDAsync_v2
#define cuMemsetD16Async w3_base_cuMemsetD16Async
#define cuThreadExchangeStreamCaptureMode w3_base_cuThreadExchangeStreamCaptureMode
#define cuStreamBeginCapture_v2 w3_base_cuStreamBeginCapture_v2
#define cuStreamEndCapture w3_base_cuStreamEndCapture
#define cuGraphInstantiateWithFlags w3_base_cuGraphInstantiateWithFlags
#define cuGraphLaunch w3_base_cuGraphLaunch
#define cuGraphExecDestroy w3_base_cuGraphExecDestroy
#define cuGraphDestroy w3_base_cuGraphDestroy
#include "../../../ext/ml/mock_libcuda.c"
#undef cuLaunchKernel
#undef cuStreamCreate
#undef cuStreamSynchronize
#undef cuStreamDestroy_v2
#undef cuStreamQuery
#undef cuEventQuery
#undef cuStreamWaitEvent
#undef cuMemAlloc_v2
#undef cuMemFree_v2
#undef cuMemGetInfo_v2
#undef cuDeviceGetAttribute
#undef cuFuncSetAttribute
#undef cuMemcpyDtoDAsync_v2
#undef cuMemsetD16Async
#undef cuThreadExchangeStreamCaptureMode
#undef cuStreamBeginCapture_v2
#undef cuStreamEndCapture
#undef cuGraphInstantiateWithFlags
#undef cuGraphLaunch
#undef cuGraphExecDestroy
#undef cuGraphDestroy
#include <malloc.h>

static uint64_t g_w3_state[3 + 4096];
void *w3_help_state(void) { return g_w3_state; }
int w3_help_limit_alloc(void) { return mock_fault("ALIEN_ML_MOCK_CUDA_LIMIT_ALLOC") ? 1 : 0; }
size_t w3_help_usable(void *p) { return malloc_usable_size(p); }
int w3_help_base_dev_attr(int *pi, int a, int dev) { return (int)w3_base_cuDeviceGetAttribute(pi, a, (CUdevice)dev); }
int w3_help_base_stream_create(void **ph, unsigned int fl) { return (int)w3_base_cuStreamCreate((CUstream *)ph, fl); }
void w3_help_clear_gstream(void *s) { if (s == NULL || g_stream == (CUstream)s) g_stream = NULL; }
int w3_help_memset_d16(uint64_t dst, unsigned int v, size_t n) { return (int)cuMemsetD16_v2((CUdeviceptr)dst, (unsigned short)v, n); }
extern int aln_w3_memset_d16_async(uint64_t dst, uint32_t v, uint64_t n, void *s);
CUresult cuMemsetD16Async(CUdeviceptr dst, unsigned short v, size_t n, CUstream s) {
    return (CUresult)aln_w3_memset_d16_async((uint64_t)dst, (uint32_t)v, (uint64_t)n, (void *)s);
}
size_t w3_help_graph_sz(void) { return sizeof(struct CUgraph_st); }
size_t w3_help_graphexec_sz(void) { return sizeof(struct CUgraphExec_st); }
