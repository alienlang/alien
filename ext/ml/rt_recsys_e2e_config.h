#ifndef RT_RECSYS_E2E_CONFIG_H
#define RT_RECSYS_E2E_CONFIG_H

/* RecSys E2E config & CLI shell (thin C file/strtof wrapper).
 * Full JSON object parsing, CLI flag splitting, enum/uint/GPU-list parsing live in
 * freestanding Typed Alien-S (rt_recsys_e2e_leaves.aln & rt_ckpt_e2e_leaves.aln). */
#include <errno.h>
#include <fcntl.h>
#include <math.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

typedef struct RsConfig {
    uint32_t dense, hidden, features, tables, rows, dim, pool, seed;
    uint32_t batch, steps, warmup, gpu_count, gpus[32];
    float lr, sparse_lr, dense_mean, dense_std;
    const char *spec, *shard, *ckpt_load, *ckpt_save, *out_json;
    bool train, fp8, graph, self_test, help;
} RsConfig;

typedef struct { uint64_t seen, ints[8], fspan[4][2]; uint8_t key16[16]; } RsCfgJsonOut;
_Static_assert(sizeof(RsCfgJsonOut) == 152u && offsetof(RsCfgJsonOut, ints) == 8u &&
               offsetof(RsCfgJsonOut, fspan) == 72u && offsetof(RsCfgJsonOut, key16) == 136u, "RsCfgJsonOut ABI");

#ifdef ALIEN_ML_HAVE_W2C_LEAVES
extern int64_t rs_as_cfg_uint(const uint8_t *buf, int64_t len, int64_t pos, uint8_t *out_u64, int64_t out_len);
extern int64_t rs_as_cfg_gpus(const uint8_t *buf, int64_t len, uint8_t *out_ids, int64_t out_len);
extern int64_t rse_as_cfg_parse_json(const uint8_t *buf, int64_t len, uint8_t *out, int64_t olen);
extern int64_t rse_as_cfg_parse_flag(const uint8_t *arg, int64_t len, uint8_t *out_off, int64_t olen);
extern int64_t rse_as_cfg_parse_enum(int64_t opt_id, const uint8_t *val, int64_t len);
#else
#error "ext/ml/rt_recsys_e2e_config.h requires -DALIEN_ML_HAVE_W2C_LEAVES + rt_ckpt_e2e_leaves.o + rt_recsys_e2e_leaves.o"
#endif

static inline bool rs_cfg_uint(const char **p, uint32_t *out) {
    uint64_t v = 0;
    int64_t nx = rs_as_cfg_uint((const uint8_t *)*p, (int64_t)strlen(*p), 0, (uint8_t *)&v, 8);
    if (nx <= 0) return false;
    *p += nx; *out = (uint32_t)v; return true;
}

static inline bool rs_cfg_json(const char *p, RsConfig *cfg) {
    RsCfgJsonOut jo;
    if (!rse_as_cfg_parse_json((const uint8_t *)p, (int64_t)strlen(p), (uint8_t *)&jo, (int64_t)sizeof(jo))) return false;
    uint32_t *const ints[] = { &cfg->dense, &cfg->hidden, &cfg->features, &cfg->tables,
                               &cfg->rows, &cfg->dim, &cfg->pool, &cfg->seed };
    float *const floats[] = { &cfg->lr, &cfg->sparse_lr, &cfg->dense_mean, &cfg->dense_std };
    for (unsigned i = 0; i < 8; ++i) if (jo.seen & (UINT64_C(1) << i)) *ints[i] = (uint32_t)jo.ints[i];
    for (unsigned i = 0; i < 4; ++i) if (jo.seen & (UINT64_C(1) << (i + 8))) {
        char *tail; errno = 0;
        float v = strtof(p + jo.fspan[i][0], &tail);
        if (tail != p + jo.fspan[i][1] || errno == ERANGE || !isfinite(v) || (i != 2 && v <= 0.0f)) return false;
        *floats[i] = v;
    }
    return true;
}

static inline bool rs_cfg_spec(const char *path, RsConfig *cfg) {
    int fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) return false;
    struct stat st;
    FILE *f = (fstat(fd, &st) == 0 && S_ISREG(st.st_mode)) ? fdopen(fd, "rb") : NULL;
    if (!f) { close(fd); return false; }
    char buf[8193]; size_t len = fread(buf, 1, sizeof(buf), f); bool ok = false;
    if (len < sizeof(buf) && !ferror(f) && !memchr(buf, 0, len)) { buf[len] = '\0'; ok = rs_cfg_json(buf, cfg); }
    return fclose(f) == 0 && ok;
}

static inline bool rs_cfg_gpus(const char *p, RsConfig *cfg) {
    int64_t cnt = rs_as_cfg_gpus((const uint8_t *)p, (int64_t)strlen(p), (uint8_t *)cfg->gpus, (int64_t)sizeof(cfg->gpus));
    if (cnt <= 0) return false;
    cfg->gpu_count = (uint32_t)cnt; return true;
}

static inline bool rs_config(int argc, char **argv, RsConfig *cfg) {
    RsConfig c = { .dense = 63, .hidden = 64, .features = 32, .tables = 4, .rows = 128, .dim = 16,
                   .pool = 4, .seed = 1, .batch = 8, .steps = 1, .gpu_count = 1,
                   .lr = 0.01f, .sparse_lr = 0.01f, .dense_std = 1.0f, .train = true };
    unsigned seen = 0;
    if (!cfg || argc < 0 || (argc > 0 && !argv)) return false;
    for (int i = 1; i < argc; ++i) {
        const char *arg = argv[i]; uint64_t voff = 0;
        int64_t opt = arg ? rse_as_cfg_parse_flag((const uint8_t *)arg, (int64_t)strlen(arg), (uint8_t *)&voff, 8) : -1;
        if (opt < 0 || (seen & (1u << (unsigned)opt))) return false;
        seen |= 1u << (unsigned)opt;
        const char *value = voff ? arg + voff : NULL;
        if (!value && i + 1 < argc && argv[i + 1] && strncmp(argv[i + 1], "--", 2)) value = argv[++i];
        if (opt >= 11) {
            bool *flag = opt == 11 ? &c.graph : opt == 12 ? &c.self_test : &c.help;
            if (!value) { *flag = true; continue; }
            int64_t bv = rse_as_cfg_parse_enum(opt, (const uint8_t *)value, (int64_t)strlen(value));
            if (bv < 0) return false;
            *flag = bv != 0; continue;
        }
        if (!value || !*value) return false;
        if (opt == 0 || opt == 7) {
            int64_t ev = rse_as_cfg_parse_enum(opt, (const uint8_t *)value, (int64_t)strlen(value));
            if (ev < 0) return false;
            if (opt == 0) c.train = ev != 0; else c.fp8 = ev != 0;
        } else if (opt == 1) { if (!rs_cfg_spec(value, &c)) return false; c.spec = value; }
        else if (opt == 2) c.shard = value;
        else if (opt == 3) { if (!rs_cfg_gpus(value, &c)) return false; }
        else if (opt <= 6) { uint32_t *n = opt == 4 ? &c.batch : opt == 5 ? &c.steps : &c.warmup; if (!rs_cfg_uint(&value, n) || *value || (opt != 6 && !*n)) return false; }
        else if (opt == 8) c.ckpt_load = value;
        else if (opt == 9) c.ckpt_save = value;
        else c.out_json = value;
    }
    if (c.steps >= (1u << 30) || c.warmup > UINT32_MAX - c.steps) return false;
    *cfg = c; return true;
}

static inline bool rs_config_test(void) {
    RsConfig c;
    char *args[] = {"recsys", "--mode=serve", "--gpus", "2,0", "--batch=16", "--cuda-graph=1", "--dtype=bf16"};
    char *bad[] = {"recsys", "--gpus=0,0"}, *ovf[] = {"recsys", "--warmup=4294967295", "--steps=1"};
    return rs_config(0, NULL, &c) && c.dense == 63 && c.batch == 8 &&
           rs_config(7, args, &c) && !c.train && c.graph && !c.fp8 && c.batch == 16 &&
           c.gpu_count == 2 && c.gpus[0] == 2 && c.gpus[1] == 0 && !rs_config(2, bad, &c) && !rs_config(3, ovf, &c) &&
           rs_cfg_json("{\"dense\":64,\"dense_mean\":-1.25e-1}", &c) && c.dense == 64 && c.dense_mean == -0.125f &&
           !rs_cfg_json("{\"dense\":64,\"dense\":65}", &c) && !rs_cfg_json("{\"dim\":01}", &c) &&
           !rs_cfg_json("{\"unknown\":1}", &c) && !rs_cfg_json("{\"lr\":1,}", &c);
}

static inline void rs_usage(FILE *f) {
    fputs("Usage: alien-recsys-e2e [options]\n"
          "RecSysUniArch compact baseline: dense=63, hidden=64, features=32, tables=4, dim=16, pool=4, rows=128, per-device batch=8.\n"
          "  --mode train|serve --spec FILE --shard PATH --gpus ID[,ID...] --batch N --steps N --warmup N\n"
          "  --dtype bf16|fp8 --cuda-graph=0|1 (one GPU) --ckpt-load PATH --ckpt-save PATH --out-json PATH\n"
          "  --self-test-cpu --dump-ptx=bf16|fp8 --help\n"
          "Options with values accept --name=value or --name value. Flags may also take true or false.\n", f);
}

#endif /* RT_RECSYS_E2E_CONFIG_H */
