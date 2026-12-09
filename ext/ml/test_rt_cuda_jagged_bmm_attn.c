/* Include the common types at file scope without the runtime-only declarations. */
#include "rt_common.h"
#include "rt_cuda_jagged_bmm_attn.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define CHECK(expr) do { \
    if (!(expr)) { \
        fprintf(stderr, "%s:%d: %s\n", __FILE__, __LINE__, #expr); \
        exit(EXIT_FAILURE); \
    } \
} while (0)

static void check_launch_guards(RtState *st, const RtJagBmmAttnState *js) {
    const RtJagDtype bf16 = RT_JAG_DT_BF16;
    const RtJagAttnMode mode = RT_JAG_ATTN_SOFTMAX_FULL;
    /* Otherwise valid empty launches return success, so these inputs isolate the state guards. */
    CHECK(rt_cuda_jag_attn_fwd(st, js, bf16, bf16, 32,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1.0f, 1.0f, mode)
        == RT_JAG_CUDA_EINVAL);
    CHECK(rt_cuda_jag_attn_bwd(st, js, false, 32,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1,
        1.0f, 1.0f, 1.0f, 1.0f, 1.0f, 1.0f, mode) == RT_JAG_CUDA_EINVAL);
    CHECK(rt_cuda_jag_dense_bmm(st, js, bf16, bf16, false, false,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 1.0f, 1.0f) == RT_JAG_CUDA_EINVAL);
    CHECK(rt_cuda_jag_jagged_bmm(st, js, bf16, bf16, bf16,
        0, 0, 0, 0, 0, 0, 0, 0, 1.0f, 1.0f) == RT_JAG_CUDA_EINVAL);
}

static unsigned g_launches, g_last_gx, g_last_gy;

static CUresult mock_launch(CUfunction f, unsigned gx, unsigned gy, unsigned gz,
                            unsigned bx, unsigned by, unsigned bz, unsigned smem,
                            CUstream s, void **args, void **extra) {
    (void)f; (void)gz; (void)bx; (void)by; (void)bz; (void)smem; (void)s; (void)args; (void)extra;
    ++g_launches;
    g_last_gx = gx;
    g_last_gy = gy;
    return CUDA_SUCCESS;
}

/* K == 0 is an empty reduction: the launch must still run so out_jag receives its zero rows
 * (an early return left it stale); a negative K is rejected, and an empty output skips the launch. */
static void check_dense_bmm_empty_k(void) {
    static RtState st;
    RtJagBmmAttnState js = {.initialized = true};
    js.fn_jdbmm_bf16_ty0 = (CUfunction)(void *)&js;
    st.cu.cuLaunchKernel = mock_launch;
    const RtJagDtype bf16 = RT_JAG_DT_BF16;
    g_launches = 0;
    CHECK(rt_cuda_jag_dense_bmm(&st, &js, bf16, bf16, false, false, 1, 2, 3, 4,
        2, 70, 65, 0, 96, 1.0f, 1.0f) == CUDA_SUCCESS);
    CHECK(g_launches == 1 && g_last_gx == 4 && g_last_gy == 2);
    CHECK(rt_cuda_jag_dense_bmm(&st, &js, bf16, bf16, false, false, 1, 2, 3, 4,
        2, 70, 65, -1, 96, 1.0f, 1.0f) == RT_JAG_CUDA_EINVAL);
    CHECK(rt_cuda_jag_dense_bmm(&st, &js, bf16, bf16, false, false, 1, 2, 3, 4,
        2, 70, 65, 8, 0, 1.0f, 1.0f) == CUDA_SUCCESS);
    CHECK(g_launches == 1);
}

int main(void) {
    CHECK(rt_cuda_jag_dim_idx(32) == 0);
    CHECK(rt_cuda_jag_dim_idx(64) == 1);
    CHECK(rt_cuda_jag_dim_idx(128) == 2);
    CHECK(rt_cuda_jag_dim_idx(96) == -1);
    CHECK(rt_cuda_jag_dim_idx(0) == -1);

    CHECK(strstr(RT_CUDA_JAG_BMM_ATTN_SM80_PTX,
        ".entry alien_jag_attn_fwd_bf16_bf16_d128_sm_80(") != NULL);
    CHECK(strstr(RT_CUDA_JAG_BMM_ATTN_SM80_PTX,
        ".entry alien_jag_attn_bwd_dq_bf16_bf16_bf16_d128_sm_80(") != NULL);
    CHECK(strstr(RT_CUDA_JAG_BMM_ATTN_SM80_PTX,
        ".entry alien_jag_attn_bwd_dkv_bf16_bf16_bf16_d128_sm_80(") != NULL);
    CHECK(strstr(RT_CUDA_JAG_BMM_ATTN_SM80_PTX,
        ".entry alien_jag_dense_bmm_bf16_bf16_ty0_b0_none_sm_80(") != NULL);
    CHECK(strstr(RT_CUDA_JAG_BMM_ATTN_SM89_PTX,
        ".entry alien_fp8_quant_e4m3_bf16_sm_89(") != NULL);

    static RtState st;
    RtJagBmmAttnState uninitialized = {0};
    const RtJagBmmAttnState initialized = {.initialized = true};
    CHECK(!rt_cuda_jag_bmm_attn_init(NULL, &uninitialized, NULL, 0));
    CHECK(!rt_cuda_jag_bmm_attn_init(&st, &uninitialized, NULL, 0));
    st.is_cuda = true;
    st.cu.loaded = true;
    CHECK(!rt_cuda_jag_bmm_attn_init(&st, NULL, NULL, 0));
    check_launch_guards(NULL, &initialized);
    check_launch_guards(&st, NULL);
    check_launch_guards(&st, &uninitialized);
    check_dense_bmm_empty_k();

    puts("PASS: jagged BMM and attention host checks");
    return EXIT_SUCCESS;
}
