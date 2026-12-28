/* Internal C ABI of the Metal runtime, including the GPU records mirrored in the shader. */
#ifndef AMPK_METAL_H
#define AMPK_METAL_H
#include <stddef.h>
#include <stdint.h>
#include "ampk.h"
#include "ampk_math.h"
#ifdef __cplusplus
#define AMPK_EXTERN_C extern "C"
#else
#define AMPK_EXTERN_C
#endif

enum { AMPK_MTL_BUF_WSPAN = 1, AMPK_MTL_BUF_AUXSPAN = 2, AMPK_MTL_BUF_ARGS = 3 };
/* 64-byte control block in Region 0 of slab (buffer 0); status set via atomic CAS from 0. */
typedef struct { uint32_t status, argmax_idx; float argmax_val; uint32_t reserved[13]; } ampk_mtl_gpu_ctrl;
/* 144-byte POD op argument block passed at buffer(3) for every STEP kernel and argmax. */
typedef struct {
    uint64_t status_off, in0_off, in1_off, out_off, wq_off, ws_off, aux_off, kv_base_off, kv_side_stride, kv_head_stride;
    uint32_t in0_stride, in1_stride, out_stride, op, flags, n_rows, pos, dim0, dim1, dim2, dt, layout, kv_row_bytes;
    float f0; uint32_t pad0, pad1;
} ampk_mtl_op_args;
/* 32-byte POD probe argument block passed to ampk_k_probe_math at buffer(3). */
typedef struct { uint32_t mode, count, base, fault_tg, fault_lane, fault_code, pad0, pad1; } ampk_mtl_probe_args;
#if defined(__cplusplus)
static_assert(sizeof(ampk_mtl_gpu_ctrl) == 64u && sizeof(ampk_mtl_op_args) == 144u && sizeof(ampk_mtl_probe_args) == 32u, "ampk_mtl POD ABI sizes");
#else
_Static_assert(sizeof(ampk_mtl_gpu_ctrl) == 64u && sizeof(ampk_mtl_op_args) == 144u && sizeof(ampk_mtl_probe_args) == 32u, "ampk_mtl POD ABI sizes");
#endif

/* Runtime shader qualification pins. The emulator checks the actual embedded bytes. */
#define AMPK_METAL_MSL_XXH64 0xfe531c1c59f8b074ULL
#define AMPK_METAL_MSL_LEN 19986u
AMPK_EXTERN_C AMPK_INTERNAL int64_t ampk_metal_msl_copy(uint8_t *dst, int64_t capacity);
/* The rejection reasons that C names. ampk_metal_s.als lists all of them. */
enum { AMPK_MTL_OK = 0, AMPK_MTL_REJ_FOOTPRINT = 27, AMPK_MTL_REJ_DEVICE_BIND = 30 };
#define AMPK_MTL_COMPILE_TAG "safe-precise-nocontract"
enum { AMPK_MTL_FAMILY_APPLE1 = 1001, AMPK_MTL_FAMILY_APPLE8 = 1008 };
enum { AMPK_MTL_CMD_ERR_STEP = 1, AMPK_MTL_CMD_ERR_SAMPLE = 2 };
typedef struct { uint8_t input_daz, tininess_rule, compare_daz, daz_sign, ftz_sign, pad[3]; } ampk_metal_ftz_params;
typedef struct { uint32_t max_P, max_dispatches, max_bindings_per_cmd, max_grid_x; uint64_t max_scratch_bytes; uint32_t max_spans; uint64_t max_wrapped_bytes; uint32_t max_pipelines, max_vocab; } ampk_metal_envelope;
typedef struct { uint32_t P, dispatches, bindings_per_cmd, max_grid_x; uint64_t scratch_bytes; uint32_t spans; uint64_t wrapped_bytes; uint32_t pipelines, vocab; } ampk_metal_plan_demand;
typedef struct { const char *device_model_prefix, *gpu_family, *os_build; uint64_t msl_hash; const char *compile_opts_tag; uint64_t allowance_bytes; uint32_t profile, highest_apple_gpu_family; const char *mtl_device_name; ampk_metal_ftz_params ftz; ampk_metal_envelope env; } ampk_metal_qual_entry;
typedef struct { uint32_t active, profile, fallback_reason, object_created; uint64_t residual_bytes, step_metal_bytes; char gpu_family[32], os_build[32]; uint64_t allowance_bytes; } ampk_metal_open_stats;
typedef struct { int active; const char *device_model, *os_build; int is_ios_on_mac, has_override_entry, skip_msl_hash_check, has_live_device_mock; uint32_t live_gpu_family; const char *live_device_name; ampk_metal_qual_entry override_entry; const ampk_metal_qual_entry *custom_table; size_t custom_table_count; } ampk_metal_test_env;
typedef void (*ampk_metal_create_cb_fn)(void *ctx); typedef int (*ampk_metal_footprint_hook_fn)(void *ctx, uint64_t *out_bytes);
#define M_I AMPK_EXTERN_C AMPK_INTERNAL
M_I const ampk_metal_qual_entry *ampk_metal_qual_table(size_t *out_count);
M_I int ampk_metal_qual_entry_valid(const ampk_metal_qual_entry *e);
M_I int ampk_metal_test_get_live_device_mock(uint32_t *out_fam, const char **out_name);
M_I int ampk_metal_plan_eligible(const ampk_model *m, const ampk_metal_envelope *env, ampk_metal_plan_demand *out_demand, uint32_t *out_reason);
M_I int ampk_metal_open_stats_get(const ampk_model *m, ampk_metal_open_stats *out);
M_I void ampk_metal_open_lock(void); M_I void ampk_metal_open_unlock(void); M_I void ampk_metal_test_notify_create(void);
M_I void ampk_metal_fill_stats(ampk_metal_open_stats *st, uint32_t active, uint32_t reason, uint32_t obj_created, uint64_t residual, const ampk_metal_qual_entry *qe);
M_I uint64_t ampk_metal_test_get_max_buf_hook(void); M_I int ampk_metal_test_has_footprint_hook(void); M_I int ampk_metal_test_skip_msl_hash(void);
M_I int ampk_metal_test_consume_cmd_err(uint32_t target); M_I int ampk_metal_test_measure_footprint(uint64_t *out_bytes);
M_I void ampk_metal_test_set_env_hook(const ampk_metal_test_env *env); M_I void ampk_metal_test_set_max_buf_hook(uint64_t max_buf_bytes);
M_I void ampk_metal_test_set_cmd_err_hook(uint32_t target_mask, int one_shot); M_I void ampk_metal_test_set_create_cb(ampk_metal_create_cb_fn cb, void *ctx);
M_I void ampk_metal_test_set_footprint_hook(ampk_metal_footprint_hook_fn fn, void *ctx);
M_I int ampk_metal_init(ampk_model *m, const ampk_metal_qual_entry *qe, int *out_obj, ampk_err *e); M_I int ampk_metal_exec_step(ampk_model *m, uint32_t pos, uint32_t n, int run_terminal);
M_I int ampk_metal_sample_argmax(ampk_model *m, int32_t *out_token); M_I void ampk_metal_close(ampk_model *m);
#undef M_I
/* One dispatch, then the record of one open, STEP, sample or close: MetalPacket and MetalRun in ampk_metal_s.als, which also
 * lists the operations. A context takes AMPK_MTL_HOST_BYTES and one word for each weight span. */
typedef struct { ampk_mtl_op_args args; uint32_t pipe, gx, gy, tx, weights, aux; } ampk_mtl_packet;
typedef struct {
    uint64_t pc, a, b, c, d, got, got2, model, host, qe, shader, shader_len, packet, made, valid, plan, contract, hash_ok;
    uint64_t pos, rows, flags, token, reason, created, maps[3], state[11];
} ampk_mtl_run;
enum { AMPK_MTL_HOST_BYTES = 1288, AMPK_MTL_RUN_CLOSE = 27, AMPK_MTL_RUN_COMMAND = 40, AMPK_MTL_CMD_TERMINAL = 1, AMPK_MTL_CMD_SAMPLE = 4, AMPK_MTL_CMD_FAULT = 8 };
AMPK_EXTERN_C AMPK_INTERNAL int64_t
    ampk_mtl_bridge_next(AMPK_RW, AMPK_RW, AMPK_RW, int64_t), ampk_mtl_pipe_name(AMPK_RW, int64_t), ampk_mtl_match(const char *, const char *, int64_t, int64_t),
    ampk_mtl_qual_next(AMPK_RO, AMPK_RW, AMPK_RW, AMPK_RW, AMPK_RW, AMPK_RW, AMPK_RW, int64_t),
    ampk_mtl_init_check_bufs(AMPK_RO, AMPK_RW, int64_t, int64_t), ampk_mtl_e3_fp_over_limit(int64_t, int64_t, int64_t, int64_t);
AMPK_EXTERN_C AMPK_INTERNAL void ampk_mtl_close(ampk_model *);
#endif /* AMPK_METAL_H */
