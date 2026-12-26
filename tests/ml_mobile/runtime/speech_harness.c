/* Entry for the CROSS_ATTN differential test in rt_speech_diff.aln. */
#include "ampk_math.h"
#include "ampk_rt_internal.h"

/* Keep the raw binary32 payload (including signaling NaNs) out of the FFI's f64 conversion path. */
int32_t ampk_wb_sp_cross_attn(const ampk_model *m, const uint32_t *views, uint32_t bits, uint32_t nq);
int32_t ampk_wb_sp_cross_attn(const ampk_model *m, const uint32_t *views, uint32_t bits, uint32_t nq) {
    return ampk_exec_cross_attn(m, views, 0u, ampk_bits_f32(bits), nq);
}
