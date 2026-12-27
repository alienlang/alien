#define _POSIX_C_SOURCE 200809L

#ifndef ALIEN_ML_HAVE_C7B_LEAVES
#error "ext/ml/alien_recsys_e2e.c requires -DALIEN_ML_HAVE_C7B_LEAVES + rt_c7b_recsys_e2e_leaves.o"
#endif

#include <pthread.h>
#include <time.h>
#include "rt_cuda_recsys_e2e.h"
#include "rt_recsys_e2e_shard.h"

/* Producer owns each ring slot until published; consumer holds it through sync
 * and metric collection. Regular Alien handles options, synthetic data, metrics,
 * Introselect, report formatting and run policy in rt_recsys_math_leaves.aln. */
typedef struct {
    const RsConfig *cfg;
    RsEngine *engine;
    FILE *shard;
    pthread_t thread;
    pthread_mutex_t lock;
    pthread_cond_t changed;
    RsShardResult result;
    bool stop, ready[RS_RING];
} RsInput;

typedef struct { double losses, weight, predicted, observed, classes[RS_CLASSES]; } RsMetric;
typedef double RsValues[4];

_Static_assert(RS_TASKS == 3 && RS_CLASSES == 7 && RS_OUTPUTS == 9 && RS_RING == 3 &&
               sizeof(float) == 4 && sizeof(double) == 8 && sizeof(size_t) == 8 && sizeof(int) == 4,
               "RecSys E2E scalar/dim ABI pin");
_Static_assert(offsetof(RsConfig, dense) == 0u && offsetof(RsConfig, seed) == 28u, "RsConfig model fields");
_Static_assert(offsetof(RsPlan, ids) == 320u && offsetof(RsPlan, batch_bytes) == 352u &&
               offsetof(RsPlan, labels) == 368u && offsetof(RsPlan, weights) == 376u &&
               offsetof(RsPlan, id_offset) == 384u, "RsPlan batch-slice ABI pin");
_Static_assert(sizeof(RsMetric) == 88u && offsetof(RsMetric, losses) == 0u && offsetof(RsMetric, weight) == 8u &&
               offsetof(RsMetric, predicted) == 16u && offsetof(RsMetric, observed) == 24u &&
               offsetof(RsMetric, classes) == 32u, "RsMetric ABI pin");
_Static_assert(sizeof(double[19]) == sizeof(double[7]) + sizeof(RsValues[RS_TASKS]), "RsReport all[] ABI pin");

extern int64_t rs_as_synthetic(uint8_t *buf, int64_t blen, const uint64_t *params, int64_t plen);
extern int64_t rs_as_metrics(RsMetric *m, int64_t mlen, const void *logits, int64_t llen,
                             const void *yw, int64_t ywlen);
extern int64_t rs_as_metric_values(const RsMetric *m, int64_t mlen, RsValues *out, int64_t olen);
extern int64_t rs_as_report_stats(double *samples, int64_t slen, const uint64_t *meta, int64_t mlen,
                                  double *out, int64_t olen);
extern int64_t c7b_rs_run_validate(int64_t, int64_t, uint64_t, uint64_t, int64_t);
extern int64_t rs_preflight(int64_t, int64_t, int64_t);
extern int64_t c7b_rs_same_path(int64_t, int64_t, uint64_t, uint64_t, uint64_t, uint64_t);
extern int64_t c7b_rs_report_pack_meta(const double *, int64_t, int64_t, int64_t, int64_t, int64_t, uint64_t *, int64_t);
extern int64_t c7b_rs_report_pack_slots(const double *, int64_t, RsValues *, int64_t, double *, int64_t);
extern int64_t c7b_rs_report_format_json(char (*)[32], int64_t, int64_t, int64_t, char *, int64_t);

static void *rs_produce(void *arg) {
    RsInput *in = arg;
    const RsConfig *c = in->cfg;
    const RsPlan *p = &in->engine->plan;
    uint64_t total_steps = (uint64_t)c->warmup + (uint64_t)c->steps;
    for (uint64_t step = 0; step < total_steps; ++step) {
        unsigned slot = (unsigned)(step % RS_RING);
        pthread_mutex_lock(&in->lock);
        while (in->ready[slot] && !in->stop) pthread_cond_wait(&in->changed, &in->lock);
        bool stop = in->stop;
        pthread_mutex_unlock(&in->lock);
        if (stop) break;
        RsShardResult result = RS_SHARD_OK;
        for (uint32_t rank = 0; rank < c->gpu_count && result == RS_SHARD_OK; ++rank) {
            unsigned char *base = in->engine->rank[rank].ring[slot];
            if (in->shard) {
                result = rs_shard_next(in->shard, c->batch, c->dense, c->tables, c->pool,
                                       (float *)base, (uint64_t *)(base + p->id_offset),
                                       (float *)(base + p->labels), (float *)(base + p->weights));
            } else {
                uint64_t sp[10] = { c->seed, c->gpu_count, (uint32_t)step, rank, c->batch, c->dense,
                                    p->ids, p->id_offset, p->labels, p->weights };
                if (!rs_as_synthetic(base, p->batch_bytes, sp, sizeof(sp)))
                    result = RS_SHARD_BAD;
            }
        }
        pthread_mutex_lock(&in->lock);
        in->ready[slot] = result == RS_SHARD_OK;
        in->result = result;
        pthread_cond_broadcast(&in->changed);
        pthread_mutex_unlock(&in->lock);
        if (result != RS_SHARD_OK) break;
    }
    return NULL;
}

static bool rs_input_open(RsInput *in, RsEngine *e, const RsConfig *c, FILE *file) {
    *in = (RsInput){.cfg = c, .engine = e, .shard = file, .result = RS_SHARD_OK};
    if (pthread_mutex_init(&in->lock, NULL)) return false;
    if (pthread_cond_init(&in->changed, NULL)) { pthread_mutex_destroy(&in->lock); return false; }
    if (!pthread_create(&in->thread, NULL, rs_produce, in)) return true;
    pthread_cond_destroy(&in->changed);
    pthread_mutex_destroy(&in->lock);
    return false;
}

static bool rs_input_acquire(RsInput *in, unsigned slot) {
    pthread_mutex_lock(&in->lock);
    while (!in->ready[slot] && in->result == RS_SHARD_OK) pthread_cond_wait(&in->changed, &in->lock);
    bool ok = in->ready[slot];
    pthread_mutex_unlock(&in->lock);
    return ok;
}

static void rs_input_release(RsInput *in, unsigned slot) {
    pthread_mutex_lock(&in->lock);
    in->ready[slot] = false;
    pthread_cond_broadcast(&in->changed);
    pthread_mutex_unlock(&in->lock);
}

static void rs_input_close(RsInput *in) {
    pthread_mutex_lock(&in->lock);
    in->stop = true;
    pthread_cond_broadcast(&in->changed);
    pthread_mutex_unlock(&in->lock);
    pthread_join(in->thread, NULL);
    pthread_cond_destroy(&in->changed);
    pthread_mutex_destroy(&in->lock);
}

static double rs_time(clockid_t clock) {
    struct timespec ts;
    return clock_gettime(clock, &ts) == 0 ? (double)ts.tv_sec * 1000 + (double)ts.tv_nsec / 1e6 : NAN;
}

static bool rs_report(const RsEngine *e, const RsConfig *c, double start, double wall, double cpu,
                      const RsMetric m[RS_TASKS], double *samples) {
    const double ms[3] = { start, wall, cpu };
    uint64_t meta[7];
    double stats[7], all[19];
    RsValues vals[RS_TASKS];
    int64_t finite;
    if (!c7b_rs_report_pack_meta(ms, sizeof(ms), c->steps, c->batch, c->gpu_count, e->plan.bytes, meta, sizeof(meta)) ||
        !rs_as_report_stats(samples, c->steps * sizeof(*samples), meta, sizeof(meta), stats, sizeof(stats)) ||
        !rs_as_metric_values(m, sizeof(*m) * RS_TASKS, vals, sizeof(vals)) ||
        (finite = c7b_rs_report_pack_slots(stats, sizeof(stats), vals, sizeof(vals), all, sizeof(all))) < 0)
        return false;
    char nums[19][32] = {{0}}, jbuf[1536];
    for (unsigned i = 0; i < 19; ++i) if ((finite >> i) & 1) {
        int n = snprintf(nums[i], sizeof(nums[i]), "%.9g", all[i]);
        if (n <= 0 || (size_t)n >= sizeof(nums[i])) return false;
    }
    int64_t jlen = c7b_rs_report_format_json(nums, sizeof(nums), e->fp8, c->gpu_count, jbuf, sizeof(jbuf));
    if (jlen < 0) return false;
    FILE *f = c->out_json ? fopen(c->out_json, "wx") : stdout;
    if (!f) { perror("telemetry output"); return false; }
    bool ok = fwrite(jbuf, 1, (size_t)jlen, f) == (size_t)jlen && !ferror(f);
    return (f == stdout ? fflush(f) : fclose(f)) == 0 && ok;
}

static bool rs_loop(RsInput *in, double startup, double *samples) {
    const RsConfig *c = in->cfg;
    RsEngine *e = in->engine;
    RsMetric m[RS_TASKS] = {{0}};
    const RsLayer *last = &e->plan.layers[RS_LAYERS - 1];
    double wall = 0, cpu = 0;
    uint64_t total_steps = (uint64_t)c->warmup + (uint64_t)c->steps;
    for (uint64_t i = 0; i < total_steps; ++i) {
        unsigned slot = (unsigned)(i % RS_RING);
        if (i == c->warmup) { wall = rs_time(CLOCK_MONOTONIC); cpu = rs_time(CLOCK_PROCESS_CPUTIME_ID); }
        double start = rs_time(CLOCK_MONOTONIC);
        if (!rs_input_acquire(in, slot)) {
            fprintf(stderr, "ALDW %s at step %" PRIu64 "\n", in->result == RS_SHARD_EOF ? "shard exhausted" : "frame rejected", i);
            return false;
        }
        if (!rs_engine_step(e, c, slot)) return false;
        bool measured = i >= c->warmup;
        if (measured) samples[i - c->warmup] = rs_time(CLOCK_MONOTONIC) - start;
        for (uint32_t j = 0; j < c->gpu_count; ++j) {
            const RsRank *rank = &e->rank[j];
            if (!rs_as_metrics(measured ? m : NULL, measured ? sizeof(m) : 0,
                               rank->output, (size_t)c->batch * last->n * sizeof(float),
                               rank->ring[slot] + e->plan.labels, (size_t)c->batch * RS_TASKS * 2u * sizeof(float))) {
                fprintf(stderr, "nonfinite logits at step %" PRIu64 " device %u\n", i, c->gpus[j]);
                return false;
            }
        }
        rs_input_release(in, slot);
    }
    cpu = rs_time(CLOCK_PROCESS_CPUTIME_ID) - cpu;
    wall = rs_time(CLOCK_MONOTONIC) - wall;
    if (c->ckpt_save && !rs_engine_state(e, c, true)) return false;
    return rs_report(e, c, startup, wall, cpu, m, samples);
}

static bool rs_same_path(const char *a, const char *b) {
    if (!a || !b) return false;
    bool equal = strcmp(a, b) == 0;
    struct stat x = {0}, y = {0};
    bool found = !equal && !stat(a, &x) && !stat(b, &y);
    return c7b_rs_same_path(equal, found, x.st_dev, x.st_ino, y.st_dev, y.st_ino) != 0;
}

static bool rs_paths_safe(const RsConfig *c) {
    struct stat st;
    if (c->out_json && (rs_same_path(c->out_json, c->ckpt_save) || lstat(c->out_json, &st) == 0 || errno != ENOENT))
        return false;
    return !rs_same_path(c->ckpt_save, c->shard) && !rs_same_path(c->ckpt_save, c->spec);
}

/* rs_run and rs_smoke keep their own frames: main needs little stack for a refused option. */
__attribute__((noinline)) static bool rs_run(const RsConfig *c) {
    double start = rs_time(CLOCK_MONOTONIC);
    static RsEngine e;
    const uint32_t endian = 1;
    int64_t rv = c7b_rs_run_validate(c->graph, c->gpu_count, c->steps, c->warmup, *(const unsigned char *)&endian);
    bool paths = rv != 1 && rs_paths_safe(c);
    switch (rs_preflight(rv, paths, paths && rs_plan(&e.plan, c))) {
        case 0: break;
        case 1: fputs("little-endian host required\n", stderr); return false;
        case 2: fputs("CUDA Graph mode requires one GPU\n", stderr); return false;
        case 3: fputs("invalid or oversized model/batch\n", stderr); return false;
        default: fputs("output paths conflict or telemetry path already exists\n", stderr); return false;
    }
    memset((unsigned char *)&e + offsetof(RsEngine, api), 0,
           offsetof(RsEngine, rank) - offsetof(RsEngine, api) + c->gpu_count * sizeof(*e.rank));
    FILE *file = c->shard ? rs_open_regular(c->shard) : NULL;
    if (c->shard && !file) { fputs("cannot open ALDW shard\n", stderr); return false; }
    double *samples = calloc(c->steps, sizeof(*samples));
    RsInput in;
    bool ok = false;
    if (!samples) fprintf(stderr, "cannot allocate telemetry buffer\n");
    else if (rs_engine_open(&e, c)) {
        if (rs_input_open(&in, &e, c, file)) {
            ok = rs_loop(&in, rs_time(CLOCK_MONOTONIC) - start, samples);
            rs_input_close(&in);
        } else fprintf(stderr, "cannot start input producer\n");
    }
    e.failed = !ok;
    rs_engine_close(&e, c);
    if (file) fclose(file);
    free(samples);
    return ok;
}

/* Quick pass over the options, JSON, SHA-256, checkpoint and ALDW code, with files in dir. */
__attribute__((noinline)) static bool rs_smoke(const char *dir) {
    char *args[] = {"recsys", "--mode=serve", "--gpus", "2,0", "--batch=16"}, path[64];
    RsConfig c;
    bool ok = rs_config(5, args, &c) && !c.train && c.gpu_count == 2 && c.batch == 16 &&
              rs_cfg_json("{\"dense\":64,\"dense_mean\":-1.25e-1}", &c) && c.dense == 64 && c.dense_mean == -0.125f;
    RsCkSha sha;
    uint32_t work[128]; /* also the loaded tensor */
    unsigned char digest[32], src[264];
    int64_t n = rs_as_shard_build_test_frame(0, src, sizeof(src));
    if (n <= 0 || n > (int64_t)sizeof(src)) return false;
    ok = ok && rs_as_ck_selftest_sha((uint8_t *)&sha, sizeof(sha), (uint8_t *)work, sizeof(work), digest, 32);
    const RsCkMetaRec t = {.name_len = 1, .dtype_off = 1, .dtype_len = 2, .rank = 1, .shape = {264}, .bytes = 264, .has_data = 1};
    snprintf(path, sizeof(path), "%s/smoke", dir);
    ok = ok && rs_checkpoint(path, true, &t, 1, "xu8", 3, src) && rs_checkpoint(path, false, &t, 1, "xu8", 3, work) &&
         memcmp(src, work, sizeof(src)) == 0;
    FILE *f = fopen(path, "wb");
    ok = f && fwrite(src, 1, (size_t)n, f) == (size_t)n && ok;
    ok = f && fclose(f) == 0 && ok && (f = rs_open_regular(path));
    float x[4], lw[12];
    uint64_t ids[8];
    if (ok) {
        ok = rs_shard_next(f, 2, 2, 2, 2, x, ids, lw, lw + 6) == RS_SHARD_OK &&
             rse_as_shard_check_test_out((const uint8_t *)x, sizeof(x), (const uint8_t *)ids, sizeof(ids), (const uint8_t *)lw, sizeof(lw)) &&
             rs_shard_next(f, 2, 2, 2, 2, x, ids, lw, lw + 6) == RS_SHARD_EOF;
        ok = fclose(f) == 0 && ok;
    }
    return unlink(path) == 0 && ok;
}

int main(int argc, char **argv) {
    RsConfig c;
    if (argc == 2 && !strcmp(argv[1], "--dump-ptx=bf16")) return fputs(rs_ptx, stdout) == EOF || fflush(stdout) != 0;
    if (argc == 2 && !strcmp(argv[1], "--dump-ptx=fp8")) return fputs(rs_fp8_ptx, stdout) == EOF || fflush(stdout) != 0;
    if (!rs_config(argc, argv, &c)) { rs_usage(stderr); return 2; }
    if (c.help) { rs_usage(stdout); return 0; }
    if (c.self_test) {
        char d[] = "/tmp/alien-recsys-e2e.XXXXXX";
        if (!mkdtemp(d)) return 1;
        bool ok = rs_smoke(d);
        ok = rmdir(d) == 0 && ok;
        printf("[%s] CPU config/checkpoint/ALDW smoke (full suite: tests/ml/m18_recsys_e2e_ffi_test.aln)\n", ok ? "PASS" : "FAIL");
        return ok ? 0 : 1;
    }
    return rs_run(&c) ? 0 : 1;
}
