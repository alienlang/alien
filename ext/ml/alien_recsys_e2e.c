#define _POSIX_C_SOURCE 200809L

#include <pthread.h>
#include <time.h>
#include "rt_cuda_recsys_e2e.h"
#include "rt_recsys_e2e_shard.h"

/* The producer owns a slot until it publishes it. The consumer holds the
 * slot through device synchronization and metric collection. No CUDA calls
 * are made on the producer thread. */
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

typedef struct { float *x; uint64_t *ids; float *y, *w; } RsBatch;

static RsBatch rs_batch(const RsPlan *p, unsigned char *base) {
    return (RsBatch){(float *)base, (uint64_t *)(base + p->id_offset),
                      (float *)(base + p->labels), (float *)(base + p->weights)};
}

static void rs_synthetic(RsBatch data, const RsConfig *c, const RsPlan *p, uint32_t step, uint32_t rank) {
    uint32_t seed = rs_random(c->seed + step * c->gpu_count + rank);
    for (uint32_t i = 0; i < c->batch; ++i) {
        for (uint32_t d = 0; d < c->dense; ++d)
            data.x[(size_t)i * c->dense + d] = 4 * rs_uniform(seed++);
        float score = data.x[(size_t)i * c->dense];
        data.y[(size_t)i * RS_TASKS] = score > 2;
        data.y[(size_t)i * RS_TASKS + 1] = 0.1f + 0.2f * score;
        data.y[(size_t)i * RS_TASKS + 2] = (float)(rs_random(seed++) % RS_CLASSES);
        for (uint32_t t = 0; t < RS_TASKS; ++t) data.w[(size_t)i * RS_TASKS + t] = 1;
    }
    for (uint32_t i = 0; i < p->ids; ++i) data.ids[i] = rs_random(seed++);
}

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
            RsBatch b = rs_batch(p, in->engine->rank[rank].ring[slot]);
            if (in->shard) result = rs_shard_next(in->shard, c->batch, c->dense, c->tables, c->pool, b.x, b.ids, b.y, b.w);
            else rs_synthetic(b, c, p, (uint32_t)step, rank);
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

/* Aggregate counts before taking ratios. CTR is the observed weighted rate;
 * for the categorical task it is the rate of class zero. */
typedef struct {
    double losses, weight, predicted, observed, classes[RS_CLASSES];
} RsMetric;
typedef struct { double loss, ne, cal, ctr; } RsValues;

static double rs_softplus(double x) { return fmax(x, 0) + log1p(exp(-fabs(x))); }

static void rs_binary(RsMetric *m, double x, double y, double w, bool click) {
    double neg = click ? 0.8432 : 1;
    if (click) x = fmax(-8.1, fmin(8.1, x));
    m->losses += w * (y * rs_softplus(-x) + neg * (1-y) * rs_softplus(x));
    m->weight += w;
    m->observed += w * y;
    m->predicted += w / (1 + exp(-x));
    m->classes[0] += w * y;
    m->classes[1] += w * neg * (1-y);
}

static bool rs_metrics(RsMetric *m, const float *logits, RsBatch b, uint32_t batch, uint32_t stride) {
    for (uint32_t i = 0; i < batch; ++i) {
        const float *z = logits + (size_t)i * stride;
        for (unsigned j = 0; j < RS_OUTPUTS; ++j) if (!isfinite(z[j])) return false;
        if (!m) continue;
        for (unsigned j = 0; j < 2; ++j) rs_binary(&m[j], z[j], b.y[(size_t)i * RS_TASKS + j],
                                                   b.w[(size_t)i * RS_TASKS + j], j == 0);
        uint32_t label = (uint32_t)b.y[(size_t)i * RS_TASKS + 2];
        double w = b.w[(size_t)i * RS_TASKS + 2];
        double largest = z[2], denom = 0;
        for (unsigned j = 3; j < RS_OUTPUTS; ++j) largest = fmax(largest, z[j]);
        for (unsigned j = 2; j < RS_OUTPUTS; ++j) denom += exp((double)z[j] - largest);
        m[2].losses += w * (log(denom) + (largest - z[2 + label]));
        m[2].weight += w;
        m[2].observed += label == 0 ? w : 0;
        m[2].predicted += w * exp((double)z[2] - largest) / denom;
        m[2].classes[label] += w;
    }
    return true;
}

static RsValues rs_metric_values(const RsMetric *m) {
    double total = 0, baseline = 0;
    for (unsigned j = 0; j < RS_CLASSES; ++j) total += m->classes[j];
    if (total > 0) for (unsigned j = 0; j < RS_CLASSES; ++j) if (m->classes[j] > 0)
        baseline -= m->classes[j] * log(m->classes[j] / total);
    return (RsValues){m->weight > 0 ? m->losses / m->weight : NAN,
                      baseline > 0 ? m->losses / baseline : NAN,
                      m->observed > 0 ? m->predicted / m->observed : NAN,
                      m->weight > 0 ? m->observed / m->weight : NAN};
}

static double rs_time(clockid_t clock) {
    struct timespec ts;
    return clock_gettime(clock, &ts) == 0 ? (double)ts.tv_sec * 1000 + (double)ts.tv_nsec / 1e6 : NAN;
}

static int rs_cmp_double(const void *a, const void *b) {
    double x = *(const double *)a, y = *(const double *)b;
    return (x > y) - (x < y);
}

static void rs_json_number(FILE *f, double x) {
    if (isfinite(x)) fprintf(f, "%.9g", x);
    else fputs("null", f);
}

static bool rs_report(const RsEngine *e, const RsConfig *c, double start, double wall, double cpu,
                      const RsMetric m[RS_TASKS], double *samples) {
    FILE *f = c->out_json ? fopen(c->out_json, "wx") : stdout;
    if (!f) { perror("telemetry output"); return false; }
    double total = 0;
    for (uint32_t i = 0; i < c->steps; ++i) total += samples[i];
    qsort(samples, c->steps, sizeof(*samples), rs_cmp_double);
    const char *keys[] = {"compile_startup_ms", "steady_step_ms", "p50_ms", "p95_ms", "qps_global",
                          "peak_hbm_gb", "cpu_util_cores"};
    const double vals[] = {start, total / c->steps, samples[(c->steps - 1) / 2],
                           samples[(size_t)(((uint64_t)c->steps * 95u + 99u) / 100u - 1u)],
                           1000.0 * c->steps * c->batch * c->gpu_count / total,
                           (double)e->plan.bytes * c->gpu_count / 1e9, cpu / wall};
    fputs("{\n", f);
    for (unsigned i = 0; i < sizeof(vals) / sizeof(*vals); ++i) {
        fprintf(f, "  \"%s\": ", keys[i]); rs_json_number(f, vals[i]); fputs(",\n", f);
    }
    const char *metric_keys[] = {"per_task_loss", "per_task_ne", "per_task_cal", "per_task_ctr"};
    RsValues v[RS_TASKS];
    for (unsigned j = 0; j < RS_TASKS; ++j) v[j] = rs_metric_values(&m[j]);
    for (unsigned i = 0; i < sizeof(metric_keys) / sizeof(*metric_keys); ++i) {
        fprintf(f, "  \"%s\": [", metric_keys[i]);
        for (unsigned j = 0; j < RS_TASKS; ++j) {
            if (j) fputs(", ", f);
            const double fields[] = {v[j].loss, v[j].ne, v[j].cal, v[j].ctr};
            rs_json_number(f, fields[i]);
        }
        fputs("],\n", f);
    }
    fprintf(f, "  \"fp8_active\": %s,\n  \"world_size\": %u\n}\n", e->fp8 ? "true" : "false", c->gpu_count);
    bool ok = !ferror(f);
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
            if (!rs_metrics(measured ? m : NULL, rank->output, rs_batch(&e->plan, rank->ring[slot]), c->batch, last->n)) {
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
    struct stat x, y;
    return !strcmp(a, b) || (!stat(a, &x) && !stat(b, &y) && x.st_dev == y.st_dev && x.st_ino == y.st_ino);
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
    if (!rs_paths_safe(c)) { fprintf(stderr, "output paths conflict or telemetry path already exists\n"); return false; }
    if (!rs_plan(&e.plan, c)) { fprintf(stderr, "invalid or oversized model/batch\n"); return false; }
    if (c->graph && c->gpu_count > 1) { fprintf(stderr, "CUDA Graph mode requires one GPU\n"); return false; }
    FILE *file = c->shard ? rs_shard_open(c->shard) : NULL;
    if (c->shard && !file) { fprintf(stderr, "cannot open ALDW shard\n"); return false; }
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

static bool rs_near(double a, double b) { return fabs(a - b) < 1e-8; }

static bool rs_metrics_test(void) {
    RsMetric m[RS_TASKS] = {{0}};
    float logits[RS_CLASSES * RS_OUTPUTS] = {0}, y[RS_CLASSES * RS_TASKS], w[RS_CLASSES * RS_TASKS];
    for (unsigned i = 0; i < RS_CLASSES; ++i) {
        y[i * RS_TASKS] = 1; y[i * RS_TASKS + 1] = 0.5f; y[i * RS_TASKS + 2] = (float)i;
        for (unsigned j = 0; j < RS_TASKS; ++j) w[i * RS_TASKS + j] = 1;
    }
    if (!rs_metrics(m, logits, (RsBatch){NULL, NULL, y, w}, RS_CLASSES, RS_OUTPUTS)) return false;
    RsValues click = rs_metric_values(&m[0]), soft = rs_metric_values(&m[1]), cls = rs_metric_values(&m[2]);
    if (!(rs_near(click.loss, log(2)) && rs_near(click.cal, 0.5) && rs_near(click.ctr, 1) && isnan(click.ne) &&
          rs_near(soft.ne, 1) && rs_near(soft.loss, log(2)) && rs_near(soft.cal, 1) && rs_near(soft.ctr, 0.5) &&
          rs_near(cls.loss, log(7)) && rs_near(cls.ne, 1) && rs_near(cls.cal, 1) && rs_near(cls.ctr, 1.0 / RS_CLASSES)))
        return false;

    /* Match the loss-weighted constant prior for NE, not the observed CTR. */
    memset(m, 0, sizeof(m));
    y[RS_TASKS] = 0;
    logits[0] = logits[RS_OUTPUTS] = (float)log(1.0 / 0.8432);
    if (!rs_metrics(m, logits, (RsBatch){NULL, NULL, y, w}, 2, RS_OUTPUTS)) return false;
    click = rs_metric_values(&m[0]);
    return rs_near(click.ne, 1) && rs_near(click.ctr, 0.5);
}

static bool rs_plan_test(void) {
    RsConfig c;
    RsPlan p = {0}, too_large = {0};
    if (!rs_config(0, NULL, &c) || !rs_plan(&p, &c) || p.input_width != 127 ||
        p.layers[0].k != 128 || p.layers[2].n != 16 || p.grads % RS_ALIGN || p.raw % RS_ALIGN ||
        p.id_offset % 8 || p.emb_grad < p.grads || p.bytes % RS_ALIGN) return false;
    for (unsigned i = 0; i < RS_LAYERS; ++i) {
        const RsLayer *l = &p.layers[i], *first = &p.layers[0];
        size_t relative = l->g - p.grads;
        if (relative % RS_ALIGN || l->g + (size_t)l->nw * 4 > p.emb_grad) return false;
        for (unsigned j = 0; j < RS_WEIGHT_FIELDS; ++j) if (l->w[j] - first->w[j] != relative) return false;
    }
    if (p.emb_grad - p.grads != (size_t)p.dense_words * 4) return false;
    c.batch = UINT32_MAX;
    return !rs_plan(&too_large, &c);
}

static bool rs_state_test(void) {
    RsConfig c;
    RsPlan p = {0};
    RsTensor tensors[RS_CHECKPOINT_TENSORS];
    size_t offsets[RS_CHECKPOINT_TENSORS];
    char a[120], b[120];
    if (!rs_config(0, NULL, &c) || !rs_plan(&p, &c)) return false;
    rs_embedding_name(a, sizeof(a), &c);
    rs_tensors(tensors, offsets, &c, &p, a);
    bool ok = true;
    for (unsigned i = 0; i < RS_CHECKPOINT_TENSORS; ++i) {
        tensors[i].data = calloc(1, tensors[i].bytes);
        if (!tensors[i].data) ok = false;
    }
    if (ok) {
        rs_initialize(tensors, &c, &p);
        ok = rs_state_valid(tensors) && ((const float *)tensors[RS_CK_POWER].data)[0] == 1;
        float *weight = tensors[RS_CK_DENSE + RS_WEIGHT].data;
        float saved = *weight;
        *weight = 0x1.fefffep127f; /* Largest FP32 weight that rounds to finite BF16. */
        ok = ok && rs_state_valid(tensors);
        *weight = 0x1.ffp127f;
        ok = ok && !rs_state_valid(tensors);
        *weight = saved;
        /* Negative NaN bit patterns must never wrap rs_bf16() to finite 0x0000. */
        uint32_t neg_nans[2] = {0xffff8000u, 0xffffffffu};
        for (unsigned j = 0; j < 2; ++j) {
            float nn;
            memcpy(&nn, &neg_nans[j], sizeof(nn));
            ok = ok && (rs_bf16(nn) & 0x7f80u) == 0x7f80u && rs_bf16(nn) == 0x7fffu;
        }
        ((float *)tensors[RS_CK_EMBED_FP32].data)[0] = NAN;
        ok = ok && !rs_state_valid(tensors);
        c.dense_mean = 0.5f;
        rs_embedding_name(b, sizeof(b), &c);
        ok = ok && strcmp(a, b) != 0;
    }
    for (unsigned i = 0; i < RS_CHECKPOINT_TENSORS; ++i) free(tensors[i].data);
    return ok;
}

static bool rs_paths_test(const char *dir) {
    char path[128], alias[128];
    snprintf(path, sizeof(path), "%s/source", dir);
    snprintf(alias, sizeof(alias), "%s/linked", dir);
    FILE *f = fopen(path, "wx");
    if (!f) return false;
    bool ok = fputs("keep", f) >= 0;
    ok = fclose(f) == 0 && ok;
    if (ok && link(path, alias) == 0) {
        RsConfig c = {.shard = path, .ckpt_save = alias};
        ok = !rs_paths_safe(&c) && ok;
        c.ckpt_save = NULL; c.out_json = alias;
        ok = !rs_paths_safe(&c) && ok;
        ok = unlink(alias) == 0 && ok;
        c.ckpt_save = alias;
        ok = !rs_paths_safe(&c) && ok;
    } else ok = false;
    /* Non-regular files (FIFOs) must be rejected without blocking in spec/checkpoint load. */
    char fifo[128];
    snprintf(fifo, sizeof(fifo), "%s/nonreg.fifo", dir);
    if (mkfifo(fifo, 0600) == 0) {
        RsConfig fc = {0};
        unsigned char dummy = 0;
        RsTensor ft = {"x", "u8", 1, {1}, &dummy, 1};
        ok = !rs_cfg_spec(fifo, &fc) && !rs_checkpoint(fifo, false, &ft, 1) && ok;
        ok = unlink(fifo) == 0 && ok;
    } else ok = false;
    f = fopen(path, "r");
    if (!f) ok = false;
    else {
        char keep[8];
        ok = fgets(keep, sizeof(keep), f) && !strcmp(keep, "keep") && ok;
        ok = fclose(f) == 0 && ok;
    }
    return unlink(path) == 0 && ok;
}

static bool rs_ring_test(void) {
    RsConfig c;
    RsEngine e = {0};
    RsInput in;
    if (!rs_config(0, NULL, &c)) return false;
    c.steps = 2 * RS_RING + 1;
    if (!rs_plan(&e.plan, &c)) return false;
    unsigned char *expect = calloc(1, e.plan.batch_bytes);
    bool ok = expect != NULL;
    for (unsigned i = 0; i < RS_RING; ++i) {
        e.rank[0].ring[i] = calloc(1, e.plan.batch_bytes);
        if (!e.rank[0].ring[i]) ok = false;
    }
    if (ok && rs_input_open(&in, &e, &c, NULL)) {
        for (uint32_t i = 0; i < c.steps && ok; ++i) {
            unsigned slot = i % RS_RING;
            rs_synthetic(rs_batch(&e.plan, expect), &c, &e.plan, i, 0);
            ok = rs_input_acquire(&in, slot) && !memcmp(expect, e.rank[0].ring[slot], e.plan.batch_bytes);
            rs_input_release(&in, slot);
        }
        rs_input_close(&in);
    } else ok = false;
    for (unsigned i = 0; i < RS_RING; ++i) free(e.rank[0].ring[i]);
    free(expect);
    return ok;
}

/* CPU-only structural check. Use --dump-ptx with an assembler for syntax
 * validation; this check does not substitute for JIT or GPU execution. */
static bool rs_ptx_entries(const char *ptx, const char *const *names, unsigned count, const char *target) {
    if (strncmp(ptx, ".version ", 9) || !strstr(ptx, target) || !strstr(ptx, ".address_size 64\n")) return false;
    unsigned seen = 0;
    for (const char *p = ptx; (p = strstr(p, ".visible .entry ")); ++p) ++seen;
    if (seen != count) return false;
    for (unsigned i = 0; i < count; ++i) {
        char entry[64];
        snprintf(entry, sizeof(entry), ".visible .entry %s(", names[i]);
        if (!strstr(ptx, entry)) return false;
    }
    return true;
}

static bool rs_self_test(void) {
    char dir[] = "/tmp/alien-recsys-e2e.XXXXXX";
    if (!mkdtemp(dir)) return false;
    const char *const names[] = {"CLI and JSON", "arena plan", "pinned-ring protocol (CPU buffers)",
                                 "ALNCKPT integrity", "checkpoint model state", "ALDW parser", "task metrics",
                                 "output path safety", "embedded PTX entry ABI"};
    const bool passed[] = {rs_config_test(), rs_plan_test(), rs_ring_test(), rs_checkpoint_test(dir), rs_state_test(),
                           rs_shard_test(dir), rs_metrics_test(), rs_paths_test(dir), rs_ptx_entries(rs_ptx, rs_kernel_names, RS_KERNELS, ".target sm_80\n") &&
                                              rs_ptx_entries(rs_fp8_ptx, rs_fp8_names, RS_FP8_KERNELS, ".target sm_89\n") &&
                                              strstr(rs_ptx, "max.NaN.f32") != NULL && strstr(rs_ptx, "min.NaN.f32") != NULL &&
                                              strstr(rs_ptx, "setp.lt.f32 end,q,0f7f7f8000;") != NULL};
    bool ok = rmdir(dir) == 0;
    for (unsigned i = 0; i < sizeof(passed) / sizeof(*passed); ++i) {
        printf("[%s] %s\n", passed[i] ? "PASS" : "FAIL", names[i]);
        ok = ok && passed[i];
    }
    return ok;
}

int main(int argc, char **argv) {
    RsConfig c;
    if (argc == 2 && !strcmp(argv[1], "--dump-ptx=bf16")) return fputs(rs_ptx, stdout) == EOF || fflush(stdout) != 0;
    if (argc == 2 && !strcmp(argv[1], "--dump-ptx=fp8")) return fputs(rs_fp8_ptx, stdout) == EOF || fflush(stdout) != 0;
    if (!rs_config(argc, argv, &c)) { rs_usage(stderr); return 2; }
    if (c.help) { rs_usage(stdout); return 0; }
    if (c.self_test) return rs_self_test() ? 0 : 1;
    const uint32_t endian = 1;
    if (*(const unsigned char *)&endian != 1) { fprintf(stderr, "little-endian host required\n"); return 1; }
    return rs_run(&c) ? 0 : 1;
}
