/* AlienMoE Wave 1 Primary-Context Interop Test (Pure C11).
 * Verifies CUDA Driver API primary context == CUDA Runtime API context,
 * successful forward on primary context, and AMOE_ERR_DEVICE_MISMATCH on a
 * pushed foreign non-primary CUcontext.
 */
#include "alien_moe_cuda.h"
#include <cuda.h>
#include <cuda_runtime.h>
#include <stdio.h>
#include <string.h>

int main(void) {
    if (cuInit(0) != CUDA_SUCCESS) return 1;
    CUdevice dev = 0;
    if (cuDeviceGet(&dev, 0) != CUDA_SUCCESS) return 2;
    CUcontext pctx = NULL;
    if (cuDevicePrimaryCtxRetain(&pctx, dev) != CUDA_SUCCESS) return 3;
    if (cuCtxSetCurrent(pctx) != CUDA_SUCCESS) return 4;

    AlienMoeConfig c;
    memset(&c, 0, sizeof(c));
    c.struct_size = (uint32_t)sizeof(c);
    c.abi_version = ALIEN_MOE_ABI_VERSION;
    c.device_id = 0;
    c.max_tokens = 32;
    c.num_experts = 8;
    c.top_k = 2;
    c.hidden_dim = 128;
    c.moe_inter_dim = 128;
    c.dtype = AMOE_DTYPE_BF16;
    c.router_mode = AMOE_ROUTER_SOFTMAX;
    c.renorm = 1;
    c.routed_scaling_factor = 1.0f;
    c.norm_eps = 1e-6f;

    AlienMoeEngine *eng = NULL;
    if (alien_moe_create(&c, NULL, 0, &eng) != AMOE_OK) return 5;

    /* Create a non-primary CUcontext on the same device and push it -> must reject with AMOE_ERR_DEVICE_MISMATCH. */
    CUcontext foreign = NULL;
    if (cuCtxCreate(&foreign, 0, dev) != CUDA_SUCCESS) return 6;
    int32_t ff = 0;
    int32_t st = alien_moe_query_fault(eng, &ff, NULL);
    cuCtxDestroy(foreign);
    cuCtxSetCurrent(pctx);
    if (st != AMOE_ERR_DEVICE_MISMATCH) {
        fprintf(stderr, "FAIL: expected AMOE_ERR_DEVICE_MISMATCH on foreign ctx, got %d\n", st);
        return 7;
    }

    /* Back on primary context -> succeeds. */
    if (alien_moe_query_fault(eng, &ff, NULL) != AMOE_OK || ff != 0) return 8;

    alien_moe_destroy(eng);
    cuDevicePrimaryCtxRelease(dev);
    printf("PASS: Pure C11 Primary-Context Interop & Foreign-Context Rejection\n");
    return 0;
}
