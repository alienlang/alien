#ifndef RT_RECSYS_E2E_CONFIG_H
#define RT_RECSYS_E2E_CONFIG_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <fcntl.h>
#include <math.h>
#include <sys/stat.h>
#include <unistd.h>

typedef struct RsConfig {
    uint32_t dense, hidden, features, tables, rows, dim, pool, seed;
    uint32_t batch, steps, warmup, gpu_count, gpus[32];
    float lr, sparse_lr, dense_mean, dense_std;
    const char *spec, *shard, *ckpt_load, *ckpt_save, *out_json;
    bool train, fp8, graph, self_test, help;
} RsConfig;

static inline bool rs_cfg_digit(int c)
{
    return c >= '0' && c <= '9';
}

static inline bool rs_cfg_uint(const char **p, uint32_t *out)
{
    uint32_t n = 0;
    if (!rs_cfg_digit(**p)) return false;
    do {
        unsigned d = (unsigned)(**p - '0');
        if (n > (UINT32_MAX - d) / 10) return false;
        n = n * 10 + d;
        ++*p;
    } while (rs_cfg_digit(**p));
    *out = n;
    return true;
}

static inline const char *rs_cfg_ws(const char *p)
{
    while (*p && strchr(" \t\r\n", *p)) ++p;
    return p;
}

/* JSON number grammar, independent of what strtof happens to accept. */
static inline const char *rs_cfg_number(const char *p)
{
    if (*p == '-') ++p;
    if (!rs_cfg_digit(*p)) return NULL;
    if (*p == '0') ++p;
    else while (rs_cfg_digit(*p)) ++p;
    if (*p == '.') {
        if (!rs_cfg_digit(*++p)) return NULL;
        while (rs_cfg_digit(*p)) ++p;
    }
    if (*p == 'e' || *p == 'E') {
        ++p;
        if (*p == '+' || *p == '-') ++p;
        if (!rs_cfg_digit(*p)) return NULL;
        while (rs_cfg_digit(*p)) ++p;
    }
    return p;
}

static inline bool rs_cfg_key(const char **cursor, char key[16])
{
    const char *p = *cursor;
    size_t len = 0;
    if (*p++ != '"') return false;
    while (*p != '"') {
        unsigned c = (unsigned char)*p++;
        if (c == '\\') {
            if (*p++ != 'u') return false;
            c = 0;
            for (int i = 0; i < 4; ++i) {
                unsigned h = (unsigned char)*p++;
                if (h >= '0' && h <= '9') h -= '0';
                else if (h >= 'a' && h <= 'f') h -= 'a' - 10;
                else if (h >= 'A' && h <= 'F') h -= 'A' - 10;
                else return false;
                c = 16 * c + h;
            }
        }
        /* Every permitted key consists of lowercase ASCII and underscores. */
        if (len == 15 || !((c >= 'a' && c <= 'z') || c == '_')) return false;
        key[len++] = (char)c;
    }
    key[len] = '\0';
    *cursor = p + 1;
    return true;
}

static inline bool rs_cfg_json(const char *p, RsConfig *cfg)
{
    const char *const names[] = {
        "dense", "hidden", "features", "tables", "rows", "dim", "pool", "seed",
        "lr", "sparse_lr", "dense_mean", "dense_std"
    };
    uint32_t *const ints[] = {
        &cfg->dense, &cfg->hidden, &cfg->features, &cfg->tables,
        &cfg->rows, &cfg->dim, &cfg->pool, &cfg->seed
    };
    float *const floats[] = {&cfg->lr, &cfg->sparse_lr, &cfg->dense_mean, &cfg->dense_std};
    unsigned seen = 0;
    p = rs_cfg_ws(p);
    if (*p++ != '{') return false;
    p = rs_cfg_ws(p);
    if (*p == '}') return *rs_cfg_ws(p + 1) == '\0';
    for (;;) {
        char key[16];
        size_t i;
        if (!rs_cfg_key(&p, key)) return false;
        for (i = 0; i < sizeof names / sizeof *names; ++i)
            if (!strcmp(key, names[i])) break;
        if (i == sizeof names / sizeof *names || (seen & (1u << i))) return false;
        seen |= 1u << i;
        p = rs_cfg_ws(p);
        if (*p++ != ':') return false;
        p = rs_cfg_ws(p);
        const char *end = rs_cfg_number(p);
        if (!end) return false;
        if (i < 8) {
            if (!rs_cfg_uint(&p, ints[i]) || p != end || (i != 7 && !*ints[i]))
                return false;
        } else {
            char *tail;
            errno = 0;
            float value = strtof(p, &tail);
            if (tail != end || errno == ERANGE || !isfinite(value) ||
                (i != 10 && value <= 0.0f)) return false;
            *floats[i - 8] = value;
        }
        p = rs_cfg_ws(end);
        if (*p == '}') return *rs_cfg_ws(p + 1) == '\0';
        if (*p++ != ',') return false;
        p = rs_cfg_ws(p);
    }
}

static inline bool rs_cfg_spec(const char *path, RsConfig *cfg)
{
    int fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) return false;
    struct stat st;
    FILE *f = NULL;
    if (fstat(fd, &st) == 0 && S_ISREG(st.st_mode)) f = fdopen(fd, "rb");
    if (!f) { close(fd); return false; }
    char buf[8193];
    size_t len = fread(buf, 1, sizeof(buf), f);
    bool ok = false;
    if (len < sizeof(buf) && !ferror(f) && !memchr(buf, 0, len)) {
        buf[len] = '\0';
        ok = rs_cfg_json(buf, cfg);
    }
    return fclose(f) == 0 && ok;
}

static inline bool rs_cfg_gpus(const char *p, RsConfig *cfg)
{
    cfg->gpu_count = 0;
    for (;;) {
        uint32_t id;
        if (cfg->gpu_count == 32 || !rs_cfg_uint(&p, &id)) return false;
        for (uint32_t i = 0; i < cfg->gpu_count; ++i)
            if (cfg->gpus[i] == id) return false;
        cfg->gpus[cfg->gpu_count++] = id;
        if (!*p) return true;
        if (*p++ != ',') return false;
    }
}

static inline bool rs_config(int argc, char **argv, RsConfig *cfg)
{
    RsConfig c = {
        .dense = 63, .hidden = 64, .features = 32, .tables = 4,
        .rows = 128, .dim = 16, .pool = 4, .seed = 1,
        .batch = 8, .steps = 1, .gpu_count = 1,
        .lr = 0.01f, .sparse_lr = 0.01f, .dense_std = 1.0f,
        .train = true
    };
    const char *const options[] = {
        "mode", "spec", "shard", "gpus", "batch", "steps", "warmup", "dtype",
        "ckpt-load", "ckpt-save", "out-json", "cuda-graph", "self-test-cpu", "help"
    };
    unsigned seen = 0;
    if (!cfg || argc < 0 || (argc > 0 && !argv)) return false;
    for (int i = 1; i < argc; ++i) {
        const char *arg = argv[i];
        if (!arg || strncmp(arg, "--", 2)) return false;
        arg += 2;
        const char *eq = strchr(arg, '=');
        size_t len = eq ? (size_t)(eq - arg) : strlen(arg);
        size_t opt;
        for (opt = 0; opt < sizeof options / sizeof *options; ++opt)
            if (strlen(options[opt]) == len && !strncmp(arg, options[opt], len)) break;
        if (opt == sizeof options / sizeof *options || (seen & (1u << opt))) return false;
        seen |= 1u << opt;
        const char *value = eq ? eq + 1 : NULL;
        if (!value && i + 1 < argc && argv[i + 1] && strncmp(argv[i + 1], "--", 2))
            value = argv[++i];
        if (opt >= 11) {
            bool *flag = opt == 11 ? &c.graph : opt == 12 ? &c.self_test : &c.help;
            if (!value || !strcmp(value, "true") || (opt == 11 && !strcmp(value, "1"))) *flag = true;
            else if (!strcmp(value, "false") || (opt == 11 && !strcmp(value, "0"))) *flag = false;
            else return false;
            continue;
        }
        if (!value || !*value) return false;
        switch (opt) {
        case 0:
            if (!strcmp(value, "train")) c.train = true;
            else if (!strcmp(value, "serve")) c.train = false;
            else return false;
            break;
        case 1: if (!rs_cfg_spec(value, &c)) return false; c.spec = value; break;
        case 2: c.shard = value; break;
        case 3: if (!rs_cfg_gpus(value, &c)) return false; break;
        case 4: case 5: case 6: {
            uint32_t *n = opt == 4 ? &c.batch : opt == 5 ? &c.steps : &c.warmup;
            if (!rs_cfg_uint(&value, n) || *value || (opt != 6 && !*n)) return false;
            break;
        }
        case 7:
            if (!strcmp(value, "fp8")) c.fp8 = true;
            else if (!strcmp(value, "bf16")) c.fp8 = false;
            else return false;
            break;
        case 8: c.ckpt_load = value; break;
        case 9: c.ckpt_save = value; break;
        case 10: c.out_json = value; break;
        }
    }
    if (c.warmup > UINT32_MAX - c.steps) return false;
    *cfg = c;
    return true;
}

static inline bool rs_config_test(void)
{
    RsConfig c;
    char *args[] = {"recsys", "--mode=serve", "--gpus", "2,0", "--batch=16", "--cuda-graph=1", "--dtype=bf16"};
    char *bad[] = {"recsys", "--gpus=0,0"};
    char *ovf[] = {"recsys", "--warmup=4294967295", "--steps=1"};
    return rs_config(0, NULL, &c) && c.dense == 63 && c.batch == 8 &&
           rs_config(7, args, &c) && !c.train && c.graph && !c.fp8 && c.batch == 16 &&
           c.gpu_count == 2 && c.gpus[0] == 2 && c.gpus[1] == 0 &&
           !rs_config(2, bad, &c) &&
           !rs_config(3, ovf, &c) &&
           rs_cfg_json("{\"dense\":64,\"dense_mean\":-1.25e-1}", &c) &&
           c.dense == 64 && c.dense_mean == -0.125f &&
           !rs_cfg_json("{\"dense\":64,\"dense\":65}", &c) &&
           !rs_cfg_json("{\"dim\":01}", &c) &&
           !rs_cfg_json("{\"unknown\":1}", &c) &&
           !rs_cfg_json("{\"lr\":1,}", &c);
}

static inline void rs_usage(FILE *f)
{
    fputs("Usage: alien-recsys-e2e [options]\n"
          "RecSysUniArch compact baseline: dense=63, hidden=64, features=32,\n"
          "tables=4, dim=16, pool=4, rows=128, per-device batch=8.\n"
          "  --mode train|serve     --spec FILE (flat JSON architecture overrides)\n"
          "  --shard PATH           --gpus ID[,ID...]\n"
          "  --batch N              --steps N          --warmup N\n"
          "  --dtype bf16|fp8       --cuda-graph=0|1 (one GPU)\n"
          "  --ckpt-load PATH       --ckpt-save PATH   --out-json PATH\n"
          "  --self-test-cpu        --dump-ptx=bf16|fp8  --help\n"
          "Options with values accept --name=value or --name value.\n"
          "Flags may also take true or false.\n", f);
}

#endif /* RT_RECSYS_E2E_CONFIG_H */
