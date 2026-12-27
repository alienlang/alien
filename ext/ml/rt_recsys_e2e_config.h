#ifndef RT_RECSYS_E2E_CONFIG_H
#define RT_RECSYS_E2E_CONFIG_H

/* POSIX spec reader and argv adapter. The shared checkpoint decoder recognizes
 * wire tokens; regular Alien applies options and validates the resulting run. */
#include <errno.h>
#include <fcntl.h>
#include <math.h>
#include <stdbool.h>
#include <stddef.h>
#include <inttypes.h>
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
extern int64_t rs_option(RsConfig *, int64_t, int64_t, const char *, int64_t, int64_t);
extern int64_t rs_valid_steps(int64_t, int64_t);
extern int64_t rse_as_cfg_parse_json(const uint8_t *buf, int64_t len, uint8_t *out, int64_t olen);
extern int64_t rse_as_cfg_parse_flag(const uint8_t *arg, int64_t len, uint8_t *out_off, int64_t olen);
extern int64_t rse_as_cfg_parse_enum(int64_t opt_id, const uint8_t *val, int64_t len);
#else
#error "ext/ml/rt_recsys_e2e_config.h requires -DALIEN_ML_HAVE_W2C_LEAVES + rt_ckpt_e2e_leaves.o + rt_recsys_math_leaves.o"
#endif

_Static_assert(offsetof(RsConfig, batch) == 32 && offsetof(RsConfig, steps) == 36 && offsetof(RsConfig, warmup) == 40 &&
               offsetof(RsConfig, gpu_count) == 44 && offsetof(RsConfig, gpus) == 48 && sizeof(((RsConfig *)0)->gpus) == 128 &&
               offsetof(RsConfig, spec) == 192 && offsetof(RsConfig, shard) == 200 && offsetof(RsConfig, ckpt_load) == 208 &&
               offsetof(RsConfig, ckpt_save) == 216 && offsetof(RsConfig, out_json) == 224 && sizeof(bool) == 1 &&
               offsetof(RsConfig, train) == 232 && offsetof(RsConfig, fp8) == 233 && offsetof(RsConfig, graph) == 234 &&
               offsetof(RsConfig, self_test) == 235 && offsetof(RsConfig, help) == 236, "rs_option ABI");

/* Opens a regular file for reading; a FIFO or device neither blocks nor matches. */
static inline FILE *rs_open_regular(const char *path) {
    struct stat st;
    int fd = path ? open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC) : -1;
    FILE *f = fd >= 0 && fstat(fd, &st) == 0 && S_ISREG(st.st_mode) ? fdopen(fd, "rb") : NULL;
    if (!f && fd >= 0) close(fd);
    return f;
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
    FILE *f = rs_open_regular(path);
    if (!f) return false;
    char buf[8193]; size_t len = fread(buf, 1, sizeof(buf), f); bool ok = false;
    if (len < sizeof(buf) && !ferror(f) && !memchr(buf, 0, len)) { buf[len] = '\0'; ok = rs_cfg_json(buf, cfg); }
    return fclose(f) == 0 && ok;
}

static inline bool rs_config(int argc, char **argv, RsConfig *cfg) {
    RsConfig c = { .dense = 63, .hidden = 64, .features = 32, .tables = 4, .rows = 128, .dim = 16,
                   .pool = 4, .seed = 1, .batch = 8, .steps = 1, .gpu_count = 1,
                   .lr = 0.01f, .sparse_lr = 0.01f, .dense_std = 1.0f, .train = true };
    int64_t seen = 0;
    if (!cfg || argc < 0 || (argc > 0 && !argv)) return false;
    for (int i = 1; i < argc; ++i) {
        const char *arg = argv[i]; uint64_t voff = 0;
        int64_t opt = arg ? rse_as_cfg_parse_flag((const uint8_t *)arg, (int64_t)strlen(arg), (uint8_t *)&voff, 8) : -1;
        if (opt < 0) return false;
        const char *value = voff ? arg + voff : NULL;
        if (!value && i + 1 < argc && argv[i + 1] && strncmp(argv[i + 1], "--", 2)) value = argv[++i];
        int64_t n = value ? (int64_t)strlen(value) : 0;
        int64_t code = value && (opt == 0 || opt == 7 || opt >= 11)
            ? rse_as_cfg_parse_enum(opt, (const uint8_t *)value, n) : 1;
        seen = rs_option(&c, seen, opt, value, n, code);
        if (seen < 0 || (opt == 1 && !rs_cfg_spec(value, &c))) return false;
    }
    if (!rs_valid_steps(c.steps, c.warmup)) return false;
    *cfg = c; return true;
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
