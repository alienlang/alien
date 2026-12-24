/* LP64 layout witnesses for rt_mini_diff.aln, shared by the hosted speech and vision differential tests.
 * Alien allocates raw storage, not a C byte array, so kernel scratch retains no declared element type. */
#ifndef MLM_MINI_ENV_H
#define MLM_MINI_ENV_H

#include <stddef.h>
#include <stdint.h>
#include "ampk.h"
#include "ampk_kernels.h"
#include "ampk_numerics.h"
#include "ampk_rt_internal.h"

_Static_assert(AMPK_VIEW_TENSOR == 0x80000000u && AMPK_DT_F32 == 0 && AMPK_DT_F16 == 1 && AMPK_DT_Q8_0 == 8 &&
               AMPK_A8_32_BYTES == 36u && AMPK_Q8_0_BYTES == 34u && AMPK_KIND_VISION == 4 && AMPK_ROLE_MAX == 13u &&
               AMPK_OP_MAX == 34u && AMPK_ROWS_CONST == 0 && AMPK_ROWS_ONE == 2 && AMPK_ERR_ARG == 1 &&
               AMPK_META_PREFIX_BYTES == 512u, "mini_env shared enum and capacity ABI pin");
_Static_assert(AMPK_TENSORS_HEADER == 16u && AMPK_TENSOR_ENTRY == 64u && AMPK_PLAN_HEADER == 16u &&
               AMPK_PROGRAM_ENTRY == 16u && AMPK_VIEW_ENTRY == 32u && AMPK_OP_ENTRY == 64u &&
               AMPK_MEMPLAN_HEADER == 16u && AMPK_BUFFER_ENTRY == 32u && AMPK_OP_SLOTS == 6u &&
               AMPK_P_PROGRAMS == 0u && AMPK_P_OPS == 4u && AMPK_P_VIEWS == 8u &&
               AMPK_B_OFFSET == 8u && AMPK_B_SIZE == 16u && AMPK_V_TARGET == 0u && AMPK_V_MODE == 4u &&
               AMPK_V_OFFSET == 8u && AMPK_V_STRIDE == 16u && AMPK_V_ROW_BYTES == 20u && AMPK_V_ROWS == 24u &&
               AMPK_O_OPCODE == 0u && AMPK_O_FLAGS == 2u && AMPK_O_OPERANDS == 4u && AMPK_O_VIEWS == 8u &&
               AMPK_O_INTS == 32u && AMPK_O_F32 == 56u, "mini_env section strides and offsets");
_Static_assert(sizeof(ampk_err) == 16 && offsetof(ampk_err, code) == 0 && offsetof(ampk_err, message) == 8 &&
               sizeof(ampk_open_opts) == 64 && offsetof(ampk_open_opts, weights) == 0 &&
               offsetof(ampk_open_opts, threads) == 8 && offsetof(ampk_open_opts, memory_ceiling) == 16 &&
               offsetof(ampk_open_opts, disable_avail_check) == 32, "ampk_err and ampk_open_opts ABI pin");

/* Only a compile-time witness: the six header pointers precede five counters and an embedded model. */
typedef struct {
    uint64_t hdr[11];
    ampk_model m;
    uint8_t meta[AMPK_META_PREFIX_BYTES], tensors[16 + 8 * 64], plan[32 + 16 * 32 + 64], memplan[16 + 8 * 32];
    uint8_t r2[1u << 20], r4[1u << 17], weights[1u << 20];
} mini_env;
#define MLM_FIELD(T, f, off, n) (offsetof(T, f) == (off) && sizeof(((T *)0)->f) == (n))
#define SLAB(f, off, n) MLM_FIELD(mini_env, f, off, n)
_Static_assert(SLAB(hdr, 0, 88) && SLAB(m, 88, 3792) && SLAB(meta, 3880, 512) && SLAB(tensors, 4392, 528) &&
               SLAB(plan, 4920, 608) && SLAB(memplan, 5528, 272) && SLAB(r2, 5800, 1048576) &&
               SLAB(r4, 1054376, 131072) && SLAB(weights, 1185448, 1048576) && sizeof(mini_env) == 2234024 &&
               sizeof(uintptr_t) == 8 && __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__, "mini_env LP64 layout");
#undef SLAB
#define MODEL(f, off, n) MLM_FIELD(ampk_model, f, off, n)
_Static_assert(MODEL(eff_threads, 12, 4) && MODEL(weights_base, 48, 8) && MODEL(weights_size, 56, 8) &&
               MODEL(pi.meta, 672, 8) && MODEL(lay.per_thread_scratch, 792, 8) && MODEL(meta_sec, 2112, 8) &&
               MODEL(tensors_sec, 2120, 8) && MODEL(plan_sec, 2128, 8) && MODEL(memplan_sec, 2136, 8) &&
               MODEL(r2_static, 2144, 8) && MODEL(r4_scratch, 2160, 8) && MODEL(tier, 2400, 8) &&
               MODEL(role_ptr, 2176, 112) && MODEL(role_size, 2288, 112) &&
               MODEL(role_ptr[0], 2176, 8) && MODEL(role_size[0], 2288, 8), "mini model fields and 14 roles");
_Static_assert(MODEL(state, 0, 4) && MODEL(committed_pos, 4, 4) && MODEL(enc_state, 2472, 4) &&
               MODEL(wm, 2476, 1096) && MODEL(audio_first_op, 2448, 4) && MODEL(audio_op_count, 2452, 4) &&
               MODEL(vad_first_op, 2456, 4) && MODEL(vad_op_count, 2460, 4) &&
               MODEL(image_first_op, 2464, 4) && MODEL(image_op_count, 2468, 4), "single-op and speech fields");
#undef MODEL

/* Optional link-time allocation interposer. */
int32_t ampk_wb_has_interpose(void);
#ifdef AMPK_HAVE_INTERPOSE
int32_t ampk_wb_has_interpose(void) { return 1; }
#else
int32_t ampk_wb_has_interpose(void) { return 0; }
void ampk_interpose_arm(int on);
uint64_t ampk_interpose_total(uint64_t *oa, uint64_t *om, uint64_t *ot);
void ampk_interpose_arm(int on) { (void)on; }
uint64_t ampk_interpose_total(uint64_t *oa, uint64_t *om, uint64_t *ot) {
    if (oa) *oa = 0;
    if (om) *om = 0;
    if (ot) *ot = 0;
    return 0;
}
#endif
#endif
