/* Apple Metal SDK calls of AMPK. ampk_mtl_bridge_next in ampk_metal_s.als picks each call, judges its result and owns the handles. */
#include "ampk_rt_internal.h"
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <stdlib.h>
#define PTR(w) ((void *)(uintptr_t)(w))
#define WORD(p) ((int64_t)(intptr_t)(p))
#define SDK_HAS_MATH_MODE (__MAC_OS_X_VERSION_MAX_ALLOWED >= 150000 || __IPHONE_OS_VERSION_MAX_ALLOWED >= 180000)
extern int ampk_apple_phys_footprint(uint64_t *out_cur, uint64_t *out_peak, int *out_peak_valid);
/* Qualification state: ampk_mtl_qual_next writes the packet first and needs 276 bytes of scratch after it. */
typedef struct { ampk_mtl_packet packet; uint8_t scratch[280]; float x[256], row[32]; ampk_fenv_saved env; } mtl_work;
_Static_assert(offsetof(mtl_work, scratch) == 168u && offsetof(mtl_work, x) == 448u, "ampk_mtl_qual_next state ABI");
static void mtl_encode(const uint64_t *pipes, id<MTLComputeCommandEncoder> enc, const uint64_t *bufs, const ampk_mtl_packet *p) {
    [enc setComputePipelineState:PTR(pipes[p->pipe])];
    if (p->weights != UINT32_MAX) [enc setBuffer:PTR(bufs[p->weights]) offset:0 atIndex:AMPK_MTL_BUF_WSPAN];
    if (p->aux != UINT32_MAX) [enc setBuffer:PTR(bufs[p->aux]) offset:0 atIndex:AMPK_MTL_BUF_AUXSPAN];
    [enc setBytes:&p->args length:sizeof(p->args) atIndex:AMPK_MTL_BUF_ARGS];
    [enc dispatchThreadgroups:MTLSizeMake(p->gx, p->gy, 1) threadsPerThreadgroup:MTLSizeMake(p->tx, 1, 1)];
}
/* The highest Apple GPU family and the name of dev, or those of the test device. */
static uint32_t mtl_family(id<MTLDevice> dev, const char **name) {
    uint32_t fam = AMPK_MTL_FAMILY_APPLE8;
    if (ampk_metal_test_get_live_device_mock(&fam, name)) return fam;
#if __MAC_OS_X_VERSION_MAX_ALLOWED >= 140000 || __IPHONE_OS_VERSION_MAX_ALLOWED >= 170000
    if (@available(macOS 14.0, iOS 17.0, *)) fam = MTLGPUFamilyApple9;
#endif
#if __MAC_OS_X_VERSION_MAX_ALLOWED >= 260000 || __IPHONE_OS_VERSION_MAX_ALLOWED >= 260000
    if (@available(macOS 26.0, iOS 26.0, *)) fam = MTLGPUFamilyApple10;
#endif
    while (fam >= AMPK_MTL_FAMILY_APPLE1 && ![dev supportsFamily:(MTLGPUFamily)fam]) fam--;
    *name = [[dev name] UTF8String]; return fam;
}
/* Report whether this OS can turn off MSL contraction. The answer must not allocate, because init asks before the footprint baseline. */
static int mtl_has_contract_ctrl(void) {
#if SDK_HAS_MATH_MODE
    if (@available(macOS 15.0, iOS 18.0, *)) return 1;
#endif
    return 0;
}
static id<MTLLibrary> mtl_library(id<MTLDevice> dev, const void *msl, uint64_t len) {
    id<MTLLibrary> lib = nil; (void)dev; (void)msl; (void)len;
#if SDK_HAS_MATH_MODE
    if (@available(macOS 15.0, iOS 18.0, *)) {
        NSString *src = [[NSString alloc] initWithBytes:msl length:(NSUInteger)len encoding:NSUTF8StringEncoding];
        MTLCompileOptions *opts = [[MTLCompileOptions alloc] init]; opts.mathMode = MTLMathModeSafe; opts.mathFloatingPointFunctions = MTLMathFloatingPointFunctionsPrecise;
        if (src && opts) { lib = [dev newLibraryWithSource:src options:opts error:NULL]; } [opts release]; [src release];
    }
#endif
    return lib;
}
/* Run operations until the bridge wants a fresh autorelease pool (1) or has finished (0). */
static int mtl_pass(ampk_mtl_run *s) {
    const ampk_model *m = PTR(s->model); mtl_work *w = PTR(s->packet); int64_t rc = 0;
    for (;;) {
        int64_t op = ampk_mtl_bridge_next(s, sizeof(*s), PTR(s->host), s->host ? AMPK_MTL_HOST_BYTES : 0, m->slab_base, (int64_t)m->slab_size, rc);
        uint64_t a = s->a, b = s->b, c = s->c, d = s->d; id<MTLDevice> dev = PTR(a); id<MTLComputeCommandEncoder> enc = PTR(a); id<MTLCommandBuffer> cmd = PTR(b);
        id<MTLBuffer> buf; id<MTLFunction> fn; id<MTLComputePipelineState> pipe; char kernel[32]; const char *name = NULL;
        switch (op) {
        case 0: case 1: return (int)op;
        case 2: rc = ampk_metal_test_has_footprint_hook() ? ampk_metal_test_measure_footprint(PTR(a)) : ampk_apple_phys_footprint(PTR(a), NULL, NULL); break;
        case 3: ampk_metal_test_notify_create(); break;
        case 4: rc = WORD(MTLCreateSystemDefaultDevice()); break;
        case 5: rc = mtl_family(dev, &name); s->got = (uintptr_t)name; break;
        case 6: rc = ampk_mtl_match(PTR(a), PTR(b), 0, 0); break;
        case 7: rc = (int64_t)[dev maxBufferLength]; s->got = ampk_metal_test_get_max_buf_hook(); break;
        case 8: rc = ampk_mtl_init_check_bufs(PTR(a), (int64_t)b, NULL, 0, (int64_t)c, (int64_t)d); break;
        case 9: rc = WORD(mtl_library(dev, PTR(b), c)); break;
        case 10: rc = WORD(calloc(1u, (size_t)a)); break;
        case 11: rc = WORD([dev newCommandQueue]); break;
        case 12: ampk_mtl_pipe_name(kernel, sizeof(kernel), (int64_t)c); fn = [(id<MTLLibrary>)PTR(b) newFunctionWithName:[NSString stringWithUTF8String:kernel]];
            pipe = fn ? [dev newComputePipelineStateWithFunction:fn error:NULL] : nil; [fn release];
            rc = WORD(pipe); s->got = [pipe threadExecutionWidth]; s->got2 = [pipe maxTotalThreadsPerThreadgroup]; break;
        case 13: rc = WORD([dev newBufferWithBytesNoCopy:PTR(b) length:(NSUInteger)c options:MTLResourceStorageModeShared deallocator:nil]); break;
        case 14: buf = [dev newBufferWithLength:(NSUInteger)b options:MTLResourceStorageModeShared]; rc = WORD(buf); s->got = (uintptr_t)[buf contents]; break;
        case 15: if (a) ampk_fenv_enter(&w->env); else ampk_fenv_leave(&w->env); break;
        case 16: rc = ampk_mtl_qual_next(PTR(s->qe), sizeof(ampk_metal_qual_entry), PTR(s->maps[0]), 32768, PTR(s->maps[1]), 2048, PTR(s->maps[2]), 256, w->x, 256, w->row, 32,
                                         w, offsetof(mtl_work, x), (int64_t)a); break;
        case 17: cmd = [(id<MTLCommandQueue>)PTR(a) commandBuffer]; enc = [cmd computeCommandEncoder]; s->got = (uintptr_t)cmd; rc = WORD(enc);
            for (NSUInteger i = 0; i < 3; i++) { [enc setBuffer:PTR(b) offset:0 atIndex:i]; } break;
        case 18: mtl_encode(PTR(a), PTR(b), PTR(c), PTR(d)); break;
        case 19: [enc endEncoding]; [cmd commit]; [cmd waitUntilCompleted]; rc = [cmd status] == MTLCommandBufferStatusCompleted && [cmd error] == nil; break;
        case 20: rc = ampk_mtl_e3_fp_over_limit((int64_t)a, (int64_t)b, (int64_t)c, (int64_t)d); break;
        default: for (const uint64_t *h = PTR(a); b-- > 0u;) { [(id)PTR(h[b]) release]; } free(PTR(c));
        }
    }
}
static int64_t mtl_run(ampk_mtl_run *s) { for (int more = 1; more;) @autoreleasepool { more = mtl_pass(s); } return (int64_t)s->a; }
int ampk_metal_init(ampk_model *m, const ampk_metal_qual_entry *qe, int *out_obj_created, ampk_err *e) {
    static const char k_msgs[] = "Metal initialization failed\0Metal init footprint query failed\0Metal init footprint exceeded allowance\0"
        "Metal context allocation failed\0invalid Metal qualification profile or binding\0OS lacks MSL FP contraction control\0"
        "Metal MSL runtime hash or compile options tag mismatch\0plan outside Metal eligibility or envelope";
    if (out_obj_created) { *out_obj_created = 0; } if (!m || !qe) return ampk_set_err(e, AMPK_ERR_ARG, "invalid Metal init arguments");
    uint8_t shader[AMPK_METAL_MSL_LEN]; int64_t len = ampk_metal_msl_copy(shader, sizeof(shader)); mtl_work w = {0}; uint32_t plan = 0u;
    ampk_xxh64_state xs; ampk_xxh64_init(&xs); ampk_xxh64_update(&xs, shader, (size_t)len);
    ampk_metal_open_lock(); (void)ampk_metal_plan_eligible(m, &qe->env, NULL, &plan);
    ampk_mtl_run s = {.model = (uintptr_t)m, .qe = (uintptr_t)qe, .shader = (uintptr_t)shader, .shader_len = (uint64_t)len, .packet = (uintptr_t)&w, .made = (uintptr_t)out_obj_created,
        .valid = ampk_metal_qual_entry_valid(qe) != 0, .plan = plan, .contract = mtl_has_contract_ctrl() != 0,
        .hash_ok = ampk_metal_test_skip_msl_hash() || (ampk_xxh64_final(&xs) == qe->msl_hash && ampk_mtl_match(qe->compile_opts_tag, AMPK_MTL_COMPILE_TAG, 0, 0))};
    int64_t st = mtl_run(&s);
    ampk_metal_fill_stats(&m->metal_stats, !st, (uint32_t)s.reason, (uint32_t)s.created, 0u, qe); ampk_metal_open_unlock();
    return st ? ampk_set_listed_err(e, (int)(st & 255), k_msgs, st >> 8) : AMPK_OK;
}
static int mtl_command(ampk_model *m, uint32_t pos, uint32_t n, uint64_t flags, uint32_t fault, int32_t *token) {
    if (!m || !m->metal_ctx) return AMPK_ERR_BACKEND;
    if (ampk_metal_test_consume_cmd_err(fault)) flags |= AMPK_MTL_CMD_FAULT;
    ampk_mtl_run s = {.pc = AMPK_MTL_RUN_COMMAND, .model = (uintptr_t)m, .host = (uintptr_t)m->metal_ctx, .pos = pos, .rows = n, .flags = flags, .token = (uintptr_t)token};
    return (int)mtl_run(&s);
}
int ampk_metal_exec_step(ampk_model *m, uint32_t pos, uint32_t n, int run_terminal) { return mtl_command(m, pos, n, run_terminal ? AMPK_MTL_CMD_TERMINAL : 0u, AMPK_MTL_CMD_ERR_STEP, NULL); }
int ampk_metal_sample_argmax(ampk_model *m, int32_t *out_token) { return out_token ? mtl_command(m, 0u, 0u, AMPK_MTL_CMD_SAMPLE, AMPK_MTL_CMD_ERR_SAMPLE, out_token) : AMPK_ERR_BACKEND; }
void ampk_metal_close(ampk_model *m) {
    ampk_mtl_run s = {.pc = AMPK_MTL_RUN_CLOSE, .model = (uintptr_t)m, .host = (uintptr_t)(m ? m->metal_ctx : NULL)};
    if (m) { mtl_run(&s); ampk_mtl_close(m); }
}
