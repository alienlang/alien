/* bench/datalog/datalog_c.c -- C11 -O3 -march=native indexed semi-naive Datalog baseline.
 * Implements the exact same open-addressing hash set + incremental linked-bucket hash indexes
 * and semi-naive delta-rule fixpoint for tc, andersen (5-rule mutual recursion), and sg+unreachable.
 * Clean under -Wall -Wextra -Werror -fsanitize=address,undefined (LSan 0 leaks).
 */
#define _POSIX_C_SOURCE 200809L
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

typedef struct {
    int32_t a, b;
} Pair;

typedef struct {
    Pair *data;
    size_t len, cap;
    uint32_t *ht;   /* row + 1, 0 = empty */
    size_t ht_mask; /* ht_cap - 1 */
} Rel2;

typedef struct {
    int32_t *data;
    size_t len, cap;
    uint32_t *ht;
    size_t ht_mask;
} Rel1;

typedef struct {
    int32_t *heads; /* bucket head row, -1 = empty */
    size_t mask;
    int32_t *next;
    size_t next_cap;
    size_t indexed;
    int col; /* 0 or 1 */
} Idx2;

static inline uint32_t hash1(int32_t a) {
    uint64_t h = (uint64_t)(uint32_t)(a + 1) * 2654435761ULL;
    return (uint32_t)((h ^ (h >> 16)) & 0x3FFFFFFFULL);
}

static inline uint32_t hash2(int32_t a, int32_t b) {
    uint64_t h0 = (uint64_t)(uint32_t)(a + 1) * 2654435761ULL;
    uint64_t h1 = (uint64_t)(uint32_t)(b + 1) * 2246822519ULL;
    uint64_t h = h0 ^ h1 ^ (h0 >> 15);
    return (uint32_t)((h ^ (h >> 16)) & 0x3FFFFFFFULL);
}

static size_t next_pow2(size_t n) {
    size_t p = 64;
    while (p < n) p <<= 1;
    return p;
}

static void rel2_init(Rel2 *r, size_t init_cap) {
    r->len = 0;
    r->cap = init_cap < 64 ? 64 : init_cap;
    r->data = (Pair *)malloc(r->cap * sizeof(Pair));
    size_t hcap = next_pow2(r->cap * 2);
    r->ht = (uint32_t *)calloc(hcap, sizeof(uint32_t));
    r->ht_mask = hcap - 1;
}

static void rel2_free(Rel2 *r) {
    free(r->data);
    free(r->ht);
    r->data = NULL;
    r->ht = NULL;
    r->len = r->cap = r->ht_mask = 0;
}

static void rel2_rehash(Rel2 *r, size_t new_hcap) {
    uint32_t *nht = (uint32_t *)calloc(new_hcap, sizeof(uint32_t));
    size_t mask = new_hcap - 1;
    for (size_t i = 0; i < r->len; i++) {
        uint32_t slot = hash2(r->data[i].a, r->data[i].b) & (uint32_t)mask;
        while (nht[slot] != 0) slot = (slot + 1) & (uint32_t)mask;
        nht[slot] = (uint32_t)(i + 1);
    }
    free(r->ht);
    r->ht = nht;
    r->ht_mask = mask;
}

static inline int rel2_contains(const Rel2 *r, int32_t a, int32_t b) {
    if (r->len == 0) return 0;
    uint32_t mask = (uint32_t)r->ht_mask;
    uint32_t slot = hash2(a, b) & mask;
    for (;;) {
        uint32_t ent = r->ht[slot];
        if (ent == 0) return 0;
        Pair p = r->data[ent - 1];
        if (p.a == a && p.b == b) return 1;
        slot = (slot + 1) & mask;
    }
}

static inline int rel2_insert(Rel2 *r, int32_t a, int32_t b) {
    uint32_t mask = (uint32_t)r->ht_mask;
    uint32_t slot = hash2(a, b) & mask;
    for (;;) {
        uint32_t ent = r->ht[slot];
        if (ent == 0) break;
        Pair p = r->data[ent - 1];
        if (p.a == a && p.b == b) return 0;
        slot = (slot + 1) & mask;
    }
    if (r->len == r->cap) {
        r->cap *= 2;
        r->data = (Pair *)realloc(r->data, r->cap * sizeof(Pair));
    }
    r->data[r->len].a = a;
    r->data[r->len].b = b;
    r->len++;
    if (r->len * 10 >= (r->ht_mask + 1) * 6) {
        rel2_rehash(r, (r->ht_mask + 1) * 2);
    } else {
        r->ht[slot] = (uint32_t)r->len;
    }
    return 1;
}

static void rel1_init(Rel1 *r, size_t init_cap) {
    r->len = 0;
    r->cap = init_cap < 64 ? 64 : init_cap;
    r->data = (int32_t *)malloc(r->cap * sizeof(int32_t));
    size_t hcap = next_pow2(r->cap * 2);
    r->ht = (uint32_t *)calloc(hcap, sizeof(uint32_t));
    r->ht_mask = hcap - 1;
}

static void rel1_free(Rel1 *r) {
    free(r->data);
    free(r->ht);
    r->data = NULL;
    r->ht = NULL;
    r->len = r->cap = r->ht_mask = 0;
}

static void rel1_rehash(Rel1 *r, size_t new_hcap) {
    uint32_t *nht = (uint32_t *)calloc(new_hcap, sizeof(uint32_t));
    size_t mask = new_hcap - 1;
    for (size_t i = 0; i < r->len; i++) {
        uint32_t slot = hash1(r->data[i]) & (uint32_t)mask;
        while (nht[slot] != 0) slot = (slot + 1) & (uint32_t)mask;
        nht[slot] = (uint32_t)(i + 1);
    }
    free(r->ht);
    r->ht = nht;
    r->ht_mask = mask;
}

static inline int rel1_contains(const Rel1 *r, int32_t a) {
    if (r->len == 0) return 0;
    uint32_t mask = (uint32_t)r->ht_mask;
    uint32_t slot = hash1(a) & mask;
    for (;;) {
        uint32_t ent = r->ht[slot];
        if (ent == 0) return 0;
        if (r->data[ent - 1] == a) return 1;
        slot = (slot + 1) & mask;
    }
}

static inline int rel1_insert(Rel1 *r, int32_t a) {
    uint32_t mask = (uint32_t)r->ht_mask;
    uint32_t slot = hash1(a) & mask;
    for (;;) {
        uint32_t ent = r->ht[slot];
        if (ent == 0) break;
        if (r->data[ent - 1] == a) return 0;
        slot = (slot + 1) & mask;
    }
    if (r->len == r->cap) {
        r->cap *= 2;
        r->data = (int32_t *)realloc(r->data, r->cap * sizeof(int32_t));
    }
    r->data[r->len++] = a;
    if (r->len * 10 >= (r->ht_mask + 1) * 6) {
        rel1_rehash(r, (r->ht_mask + 1) * 2);
    } else {
        r->ht[slot] = (uint32_t)r->len;
    }
    return 1;
}

static void idx2_init(Idx2 *ix, int col) {
    ix->heads = NULL;
    ix->mask = 0;
    ix->next = NULL;
    ix->next_cap = 0;
    ix->indexed = 0;
    ix->col = col;
}

static void idx2_free(Idx2 *ix) {
    free(ix->heads);
    free(ix->next);
    ix->heads = NULL;
    ix->next = NULL;
    ix->mask = ix->next_cap = ix->indexed = 0;
}

static void idx2_sync(Idx2 *ix, const Rel2 *r) {
    if (r->len == 0 || ix->indexed >= r->len) return;
    int rehash = (ix->heads == NULL || r->len > ix->mask + 1);
    if (r->len > ix->next_cap) {
        size_t nc = next_pow2(r->len);
        ix->next = (int32_t *)realloc(ix->next, nc * sizeof(int32_t));
        ix->next_cap = nc;
    }
    if (rehash) {
        size_t hcap = next_pow2(r->len * 2);
        free(ix->heads);
        ix->heads = (int32_t *)malloc(hcap * sizeof(int32_t));
        memset(ix->heads, 0xFF, hcap * sizeof(int32_t));
        ix->mask = hcap - 1;
        ix->indexed = 0;
    }
    uint32_t mask = (uint32_t)ix->mask;
    for (size_t row = ix->indexed; row < r->len; row++) {
        int32_t k = ix->col == 0 ? r->data[row].a : r->data[row].b;
        uint32_t b = hash1(k) & mask;
        ix->next[row] = ix->heads[b];
        ix->heads[b] = (int32_t)row;
    }
    ix->indexed = r->len;
}

static int cmp_pair(const void *pa, const void *pb) {
    const Pair *x = (const Pair *)pa;
    const Pair *y = (const Pair *)pb;
    if (x->a != y->a) return x->a < y->a ? -1 : 1;
    if (x->b != y->b) return x->b < y->b ? -1 : 1;
    return 0;
}

static int cmp_i32(const void *pa, const void *pb) {
    int32_t x = *(const int32_t *)pa;
    int32_t y = *(const int32_t *)pb;
    return (x > y) - (x < y);
}

static uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

typedef struct {
    char pred[24];
    int arity;
    int32_t a, b;
} Row;

typedef struct {
    Row *rows;
    size_t len, cap;
} Fixture;

static void fixture_load(Fixture *fx, const char *path) {
    fx->len = 0;
    fx->cap = 4096;
    fx->rows = (Row *)malloc(fx->cap * sizeof(Row));
    FILE *f = fopen(path, "r");
    if (!f) { fprintf(stderr, "cannot open %s\n", path); exit(1); }
    char line[128];
    while (fgets(line, sizeof(line), f)) {
        if (fx->len == fx->cap) {
            fx->cap *= 2;
            fx->rows = (Row *)realloc(fx->rows, fx->cap * sizeof(Row));
        }
        Row r;
        int n = sscanf(line, "%23s %d %d", r.pred, &r.a, &r.b);
        if (n >= 2) {
            r.arity = n - 1;
            if (r.arity == 1) r.b = 0;
            fx->rows[fx->len++] = r;
        }
    }
    fclose(f);
}

static void write_rel2(FILE *f, const char *name, Rel2 *r) {
    qsort(r->data, r->len, sizeof(Pair), cmp_pair);
    for (size_t i = 0; i < r->len; i++) {
        fprintf(f, "%s %d %d\n", name, r->data[i].a, r->data[i].b);
    }
}

static void write_rel1(FILE *f, const char *name, Rel1 *r) {
    qsort(r->data, r->len, sizeof(int32_t), cmp_i32);
    for (size_t i = 0; i < r->len; i++) {
        fprintf(f, "%s %d\n", name, r->data[i]);
    }
}

static size_t run_tc(const Fixture *fx, const char *vout) {
    Rel2 edge, tc, nd;
    Idx2 edge_c0;
    rel2_init(&edge, 2048);
    rel2_init(&tc, 16384);
    idx2_init(&edge_c0, 0);
    for (size_t i = 0; i < fx->len; i++) {
        if (strcmp(fx->rows[i].pred, "edge") == 0) {
            rel2_insert(&edge, fx->rows[i].a, fx->rows[i].b);
            rel2_insert(&tc, fx->rows[i].a, fx->rows[i].b);
        }
    }
    idx2_sync(&edge_c0, &edge);
    size_t dstart = 0;
    while (dstart < tc.len) {
        rel2_init(&nd, 1024);
        size_t dend = tc.len;
        uint32_t mask = (uint32_t)edge_c0.mask;
        for (size_t r0 = dstart; r0 < dend; r0++) {
            int32_t x = tc.data[r0].a;
            int32_t z = tc.data[r0].b;
            for (int32_t er = edge_c0.heads[hash1(z) & mask]; er >= 0; er = edge_c0.next[er]) {
                if (edge.data[er].a == z) {
                    int32_t y = edge.data[er].b;
                    if (!rel2_contains(&tc, x, y)) {
                        rel2_insert(&nd, x, y);
                    }
                }
            }
        }
        dstart = dend;
        for (size_t i = 0; i < nd.len; i++) {
            rel2_insert(&tc, nd.data[i].a, nd.data[i].b);
        }
        rel2_free(&nd);
    }
    size_t res = tc.len;
    if (vout) {
        FILE *f = fopen(vout, "w");
        if (!f) { fprintf(stderr, "cannot write %s\n", vout); exit(1); }
        write_rel2(f, "tc", &tc);
        fclose(f);
    }
    idx2_free(&edge_c0);
    rel2_free(&edge);
    rel2_free(&tc);
    return res;
}

static size_t run_andersen(const Fixture *fx, const char *vout) {
    Rel2 alloc_r, base_a, load_r, store_r, pts, assign;
    Idx2 load_c1, store_c0, pts_c0, assign_c1;
    rel2_init(&alloc_r, 512); rel2_init(&base_a, 512);
    rel2_init(&load_r, 256); rel2_init(&store_r, 256);
    rel2_init(&pts, 16384); rel2_init(&assign, 8192);
    idx2_init(&load_c1, 1); idx2_init(&store_c0, 0);
    idx2_init(&pts_c0, 0); idx2_init(&assign_c1, 1);

    for (size_t i = 0; i < fx->len; i++) {
        const Row *rw = &fx->rows[i];
        if (strcmp(rw->pred, "alloc") == 0) {
            rel2_insert(&alloc_r, rw->a, rw->b);
            rel2_insert(&pts, rw->a, rw->b);
        } else if (strcmp(rw->pred, "base_assign") == 0) {
            rel2_insert(&base_a, rw->a, rw->b);
            rel2_insert(&assign, rw->a, rw->b);
        } else if (strcmp(rw->pred, "load") == 0) {
            rel2_insert(&load_r, rw->a, rw->b);
        } else if (strcmp(rw->pred, "store") == 0) {
            rel2_insert(&store_r, rw->a, rw->b);
        }
    }
    idx2_sync(&load_c1, &load_r);
    idx2_sync(&store_c0, &store_r);
    size_t d_pts = 0, d_asg = 0;
    while (d_pts < pts.len || d_asg < assign.len) {
        idx2_sync(&pts_c0, &pts);
        idx2_sync(&assign_c1, &assign);
        Rel2 nd_pts, nd_asg;
        rel2_init(&nd_pts, 1024);
        rel2_init(&nd_asg, 1024);
        size_t e_pts = pts.len, e_asg = assign.len;

        /* R3a: Delta[assign](X, Y) x Full[pts](Y, H) -> pts(X, H) */
        if (d_asg < e_asg && pts.len > 0) {
            uint32_t m = (uint32_t)pts_c0.mask;
            for (size_t r0 = d_asg; r0 < e_asg; r0++) {
                int32_t x = assign.data[r0].a, y = assign.data[r0].b;
                for (int32_t r1 = pts_c0.heads[hash1(y) & m]; r1 >= 0; r1 = pts_c0.next[r1]) {
                    if (pts.data[r1].a == y) {
                        int32_t h = pts.data[r1].b;
                        if (!rel2_contains(&pts, x, h)) rel2_insert(&nd_pts, x, h);
                    }
                }
            }
        }
        /* R3b: Old[assign](X, Y) x Delta[pts](Y, H) -> pts(X, H) */
        if (d_pts < e_pts && d_asg > 0) {
            uint32_t m = (uint32_t)assign_c1.mask;
            for (size_t r0 = d_pts; r0 < e_pts; r0++) {
                int32_t y = pts.data[r0].a, h = pts.data[r0].b;
                for (int32_t r1 = assign_c1.heads[hash1(y) & m]; r1 >= 0; r1 = assign_c1.next[r1]) {
                    if ((size_t)r1 < d_asg && assign.data[r1].b == y) {
                        int32_t x = assign.data[r1].a;
                        if (!rel2_contains(&pts, x, h)) rel2_insert(&nd_pts, x, h);
                    }
                }
            }
        }
        /* R4: load(X, Y) x Delta[pts](Y, Z) -> assign(X, Z) */
        if (d_pts < e_pts && load_r.len > 0) {
            uint32_t m = (uint32_t)load_c1.mask;
            for (size_t r0 = d_pts; r0 < e_pts; r0++) {
                int32_t y = pts.data[r0].a, z = pts.data[r0].b;
                for (int32_t r1 = load_c1.heads[hash1(y) & m]; r1 >= 0; r1 = load_c1.next[r1]) {
                    if (load_r.data[r1].b == y) {
                        int32_t x = load_r.data[r1].a;
                        if (!rel2_contains(&assign, x, z)) rel2_insert(&nd_asg, x, z);
                    }
                }
            }
        }
        /* R5: store(X, Y) x Delta[pts](X, Z) -> assign(Z, Y) */
        if (d_pts < e_pts && store_r.len > 0) {
            uint32_t m = (uint32_t)store_c0.mask;
            for (size_t r0 = d_pts; r0 < e_pts; r0++) {
                int32_t x = pts.data[r0].a, z = pts.data[r0].b;
                for (int32_t r1 = store_c0.heads[hash1(x) & m]; r1 >= 0; r1 = store_c0.next[r1]) {
                    if (store_r.data[r1].a == x) {
                        int32_t y = store_r.data[r1].b;
                        if (!rel2_contains(&assign, z, y)) rel2_insert(&nd_asg, z, y);
                    }
                }
            }
        }
        d_pts = e_pts;
        d_asg = e_asg;
        for (size_t i = 0; i < nd_pts.len; i++) rel2_insert(&pts, nd_pts.data[i].a, nd_pts.data[i].b);
        for (size_t i = 0; i < nd_asg.len; i++) rel2_insert(&assign, nd_asg.data[i].a, nd_asg.data[i].b);
        rel2_free(&nd_pts);
        rel2_free(&nd_asg);
    }
    size_t res = pts.len + assign.len;
    if (vout) {
        FILE *f = fopen(vout, "w");
        if (!f) { fprintf(stderr, "cannot write %s\n", vout); exit(1); }
        write_rel2(f, "assign", &assign);
        write_rel2(f, "pts", &pts);
        fclose(f);
    }
    idx2_free(&load_c1); idx2_free(&store_c0); idx2_free(&pts_c0); idx2_free(&assign_c1);
    rel2_free(&alloc_r); rel2_free(&base_a); rel2_free(&load_r); rel2_free(&store_r);
    rel2_free(&pts); rel2_free(&assign);
    return res;
}

static size_t run_sg(const Fixture *fx, const char *vout) {
    Rel2 up, down, flat, sg, sg_unreach;
    Rel1 node, root, reach, unreach;
    Idx2 up_c1, up_c0, down_c0;
    rel2_init(&up, 2048); rel2_init(&down, 2048); rel2_init(&flat, 256);
    rel2_init(&sg, 16384); rel2_init(&sg_unreach, 8192);
    rel1_init(&node, 1024); rel1_init(&root, 16); rel1_init(&reach, 512); rel1_init(&unreach, 512);
    idx2_init(&up_c1, 1); idx2_init(&up_c0, 0); idx2_init(&down_c0, 0);

    for (size_t i = 0; i < fx->len; i++) {
        const Row *rw = &fx->rows[i];
        if (strcmp(rw->pred, "up") == 0) rel2_insert(&up, rw->a, rw->b);
        else if (strcmp(rw->pred, "down") == 0) rel2_insert(&down, rw->a, rw->b);
        else if (strcmp(rw->pred, "flat") == 0) { rel2_insert(&flat, rw->a, rw->b); rel2_insert(&sg, rw->a, rw->b); }
        else if (strcmp(rw->pred, "node") == 0) rel1_insert(&node, rw->a);
        else if (strcmp(rw->pred, "root") == 0) { rel1_insert(&root, rw->a); rel1_insert(&reach, rw->a); }
    }
    idx2_sync(&up_c1, &up);
    idx2_sync(&up_c0, &up);
    idx2_sync(&down_c0, &down);

    /* Stratum 0: sg(X, Y) :- up(X, A), sg(A, B), down(B, Y) */
    size_t d_sg = 0;
    while (d_sg < sg.len) {
        Rel2 nd;
        rel2_init(&nd, 1024);
        size_t e_sg = sg.len;
        uint32_t m_up = (uint32_t)up_c1.mask, m_dn = (uint32_t)down_c0.mask;
        for (size_t r0 = d_sg; r0 < e_sg; r0++) {
            int32_t a = sg.data[r0].a, b = sg.data[r0].b;
            for (int32_t ru = up_c1.heads[hash1(a) & m_up]; ru >= 0; ru = up_c1.next[ru]) {
                if (up.data[ru].b == a) {
                    int32_t x = up.data[ru].a;
                    for (int32_t rd = down_c0.heads[hash1(b) & m_dn]; rd >= 0; rd = down_c0.next[rd]) {
                        if (down.data[rd].a == b) {
                            int32_t y = down.data[rd].b;
                            if (!rel2_contains(&sg, x, y)) rel2_insert(&nd, x, y);
                        }
                    }
                }
            }
        }
        d_sg = e_sg;
        for (size_t i = 0; i < nd.len; i++) rel2_insert(&sg, nd.data[i].a, nd.data[i].b);
        rel2_free(&nd);
    }

    /* Stratum 1: reach(Y) :- reach(X), up(X, Y) */
    size_t d_r = 0;
    while (d_r < reach.len) {
        Rel1 nd;
        rel1_init(&nd, 128);
        size_t e_r = reach.len;
        uint32_t m_up = (uint32_t)up_c0.mask;
        for (size_t i = d_r; i < e_r; i++) {
            int32_t x = reach.data[i];
            for (int32_t ru = up_c0.heads[hash1(x) & m_up]; ru >= 0; ru = up_c0.next[ru]) {
                if (up.data[ru].a == x) {
                    int32_t y = up.data[ru].b;
                    if (!rel1_contains(&reach, y)) rel1_insert(&nd, y);
                }
            }
        }
        d_r = e_r;
        for (size_t i = 0; i < nd.len; i++) rel1_insert(&reach, nd.data[i]);
        rel1_free(&nd);
    }

    /* Stratum 2: unreachable(X) & sg_unreach(X, Y) */
    for (size_t i = 0; i < node.len; i++) {
        int32_t x = node.data[i];
        if (!rel1_contains(&reach, x)) rel1_insert(&unreach, x);
    }
    for (size_t i = 0; i < sg.len; i++) {
        int32_t x = sg.data[i].a, y = sg.data[i].b;
        if (x != y && !rel1_contains(&reach, x) && !rel1_contains(&reach, y)) {
            rel2_insert(&sg_unreach, x, y);
        }
    }

    size_t res = sg.len + sg_unreach.len + unreach.len;
    if (vout) {
        FILE *f = fopen(vout, "w");
        if (!f) { fprintf(stderr, "cannot write %s\n", vout); exit(1); }
        write_rel2(f, "sg", &sg);
        write_rel2(f, "sg_unreach", &sg_unreach);
        write_rel1(f, "unreachable", &unreach);
        fclose(f);
    }
    idx2_free(&up_c1); idx2_free(&up_c0); idx2_free(&down_c0);
    rel2_free(&up); rel2_free(&down); rel2_free(&flat); rel2_free(&sg); rel2_free(&sg_unreach);
    rel1_free(&node); rel1_free(&root); rel1_free(&reach); rel1_free(&unreach);
    return res;
}

int main(int argc, char **argv) {
    if (argc < 4) {
        fprintf(stderr, "usage: datalog_c <tc|andersen|sg> <dir> <reps> [vout]\n");
        return 1;
    }
    const char *wl = argv[1];
    const char *dir = argv[2];
    int reps = atoi(argv[3]);
    if (reps < 1) reps = 1;
    const char *vout = argc >= 5 ? argv[4] : NULL;

    char path[512];
    snprintf(path, sizeof(path), "%s/%s.dat", dir, wl);
    Fixture fx;
    fixture_load(&fx, path);

    uint64_t t0 = now_ns();
    size_t tups = 0;
    for (int r = 0; r < reps; r++) {
        const char *vo = (r == reps - 1) ? vout : NULL;
        if (strcmp(wl, "tc") == 0) tups = run_tc(&fx, vo);
        else if (strcmp(wl, "andersen") == 0) tups = run_andersen(&fx, vo);
        else tups = run_sg(&fx, vo);
    }
    uint64_t dt_ns = (now_ns() - t0) / (uint64_t)reps;
    printf("RESULT workload=%s tuples=%zu kernel_ns=%llu\n", wl, tups, (unsigned long long)dt_ns);
    free(fx.rows);
    return 0;
}
