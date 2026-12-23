#define _POSIX_C_SOURCE 200809L

#ifndef ALIEN_ML_HAVE_C7B_LEAVES
#error "ext/ml/alien_recsys_e2e.c requires -DALIEN_ML_HAVE_C7B_LEAVES + rt_c7b_recsys_e2e_leaves.o"
#endif

#include <pthread.h>
#include <time.h>
#include "rt_cuda_recsys_e2e.h"
#include "rt_recsys_e2e_shard.h"

/* Producer owns each ring slot until published; consumer holds it through sync
 * and metric collection. Pure synthetic generation, hardware IEEE-754 metrics,
 * O(N) Introselect telemetry stats, and report/path/run leaves run in freestanding
 * Typed Alien-S (rt_recsys_e2e_leaves.aln + kernels/rt_recsys_math_leaves.aln +
 * kernels/rt_c7b_recsys_e2e_leaves.aln). */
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
_Static_assert(offsetof(RsConfig, dense) == 0u && offsetof(RsConfig, seed) == 28u &&
               offsetof(RsConfig, batch) == 32u && offsetof(RsConfig, gpu_count) == 44u, "RsConfig ABI pin");
_Static_assert(offsetof(RsPlan, ids) == 320u && offsetof(RsPlan, batch_bytes) == 352u &&
               offsetof(RsPlan, labels) == 368u && offsetof(RsPlan, weights) == 376u &&
               offsetof(RsPlan, id_offset) == 384u, "RsPlan batch-slice ABI pin");
_Static_assert(sizeof(RsMetric) == 88u && offsetof(RsMetric, losses) == 0u && offsetof(RsMetric, weight) == 8u &&
               offsetof(RsMetric, predicted) == 16u && offsetof(RsMetric, observed) == 24u &&
               offsetof(RsMetric, classes) == 32u, "RsMetric ABI pin");
_Static_assert(sizeof(double[19]) == sizeof(double[7]) + sizeof(RsValues[RS_TASKS]), "RsReport all[] ABI pin");

extern int64_t rs_as_synthetic(uint8_t *buf, int64_t blen, const uint8_t *params, int64_t plen);
extern int64_t rs_as_metrics(uint8_t *m, int64_t mlen, const uint8_t *logits, int64_t llen,
                             const uint8_t *yw, int64_t ywlen);
extern int64_t rs_as_metric_values(const uint8_t *m, int64_t mlen, uint8_t *out, int64_t olen);
extern int64_t rs_as_report_stats(uint8_t *samples, int64_t slen, const uint8_t *meta, int64_t mlen,
                                  uint8_t *out, int64_t olen);
extern int64_t c7b_rs_run_validate(int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t c7b_rs_same_path(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);
extern int64_t c7b_rs_report_format_json(const uint8_t *, int64_t, int64_t, int64_t, uint8_t *, int64_t);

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
                if (!rs_as_synthetic(base, (int64_t)p->batch_bytes, (const uint8_t *)sp, (int64_t)sizeof(sp)))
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
    uint64_t meta[7] = { 0, 0, 0, c->steps, c->batch, c->gpu_count, e->plan.bytes };
    double dmeta[3] = { start, wall, cpu };
    memcpy(meta, dmeta, sizeof(dmeta));
    double all[19];
    if (!rs_as_report_stats((uint8_t *)samples, (int64_t)((size_t)c->steps * sizeof(*samples)),
                            (const uint8_t *)meta, (int64_t)sizeof(meta),
                            (uint8_t *)all, (int64_t)sizeof(double[7])) ||
        !rs_as_metric_values((const uint8_t *)m, (int64_t)(sizeof(*m) * RS_TASKS),
                             (uint8_t *)(all + 7), (int64_t)sizeof(RsValues[RS_TASKS])))
        return false;
    char nums[19][32] = {{0}};
    char jbuf[1536];
    for (unsigned i = 0; i < 19; ++i) {
        if (isfinite(all[i]))
            snprintf(nums[i], sizeof(nums[i]), "%.9g", all[i]);
    }
    int64_t jlen = c7b_rs_report_format_json((const uint8_t *)nums, (int64_t)sizeof(nums), e->fp8,
                                             c->gpu_count, (uint8_t *)jbuf, (int64_t)sizeof(jbuf));
    if (jlen < 0)
        return false;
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
            if (!rs_as_metrics(measured ? (uint8_t *)m : NULL, measured ? (int64_t)sizeof(m) : 0,
                               (const uint8_t *)rank->output, (int64_t)((size_t)c->batch * last->n * sizeof(float)),
                               rank->ring[slot] + e->plan.labels, (int64_t)((size_t)c->batch * RS_TASKS * 2u * sizeof(float)))) {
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

static bool rs_run(const RsConfig *c) {
    double start = rs_time(CLOCK_MONOTONIC);
    RsEngine e = {0};
    const uint32_t endian = 1;
    int64_t rv = c7b_rs_run_validate(c->graph, c->gpu_count, c->steps, c->warmup, *(const unsigned char *)&endian);
    if (rv == 1) {
        fprintf(stderr, "little-endian host required\n");
        return false;
    }
    if (!rs_paths_safe(c)) {
        fprintf(stderr, "output paths conflict or telemetry path already exists\n");
        return false;
    }
    if (!rs_plan(&e.plan, c) || rv == 3) {
        fprintf(stderr, "invalid or oversized model/batch\n");
        return false;
    }
    if (rv == 2) {
        fprintf(stderr, "CUDA Graph mode requires one GPU\n");
        return false;
    }
    FILE *file = c->shard ? rs_shard_open(c->shard) : NULL;
    if (c->shard && !file) {
        fprintf(stderr, "cannot open ALDW shard\n");
        return false;
    }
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

int main(int argc, char **argv) {
    RsConfig c;
    if (argc == 2 && !strcmp(argv[1], "--dump-ptx=bf16")) return fputs(rs_ptx, stdout) == EOF || fflush(stdout) != 0;
    if (argc == 2 && !strcmp(argv[1], "--dump-ptx=fp8")) return fputs(rs_fp8_ptx, stdout) == EOF || fflush(stdout) != 0;
    if (!rs_config(argc, argv, &c)) { rs_usage(stderr); return 2; }
    if (c.help) { rs_usage(stdout); return 0; }
    if (c.self_test) {
        char d[] = "/tmp/alien-recsys-e2e.XXXXXX";
        if (!mkdtemp(d)) return 1;
        bool ok = rs_config_test() && rs_checkpoint_test(d) && rs_shard_test(d);
        ok = rmdir(d) == 0 && ok;
        printf("[%s] CPU config/checkpoint/ALDW smoke (full suite: tests/ml/m18_recsys_e2e_ffi_test.aln)\n", ok ? "PASS" : "FAIL");
        return ok ? 0 : 1;
    }
    return rs_run(&c) ? 0 : 1;
}
