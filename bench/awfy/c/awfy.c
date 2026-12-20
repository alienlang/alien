// Self-contained faithful C11 implementation of all 14 Are We Fast Yet benchmarks
// plus fairness diagnostic variants (StorageArena, StorageArenaUnzero, PermuteNoFold,
// MicroIntLoop, MicroArrXform; adapted from smarr/are-we-fast-yet, MIT license).
// Compile: clang -O3 -ffp-contract=off -std=c11 bench/awfy/c/awfy.c -lm -o awfy_c
// Or GCC:  gcc   -O3 -ffp-contract=off -std=c11 bench/awfy/c/awfy.c -lm -o awfy_c

#define _POSIX_C_SOURCE 200809L

#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "rap_payload.h"

typedef struct {
  int32_t seed;
} SomRandom;

static inline int32_t rng_next(SomRandom *r) {
  r->seed = ((r->seed * 1309) + 13849) & 65535;
  return r->seed;
}

// 1. Mandelbrot
static bool run_mandelbrot(int32_t size) {
  int32_t sum = 0, byte_acc = 0, bit_num = 0;
  for (int32_t y = 0; y < size; ++y) {
    const double ci = (2.0 * (double)y / (double)size) - 1.0;
    for (int32_t x = 0; x < size; ++x) {
      double zrzr = 0.0, zi = 0.0, zizi = 0.0;
      const double cr = (2.0 * (double)x / (double)size) - 1.5;
      int32_t escape = 0;
      for (int32_t z = 0; z < 50; ++z) {
        const double zr = zrzr - zizi + cr;
        zi = 2.0 * zr * zi + ci;
        zrzr = zr * zr;
        zizi = zi * zi;
        if (zrzr + zizi > 4.0) {
          escape = 1;
          break;
        }
      }
      byte_acc = (byte_acc << 1) + escape;
      bit_num += 1;
      if (bit_num == 8) {
        sum += byte_acc;
        byte_acc = 0;
        bit_num = 0;
      } else if (x == size - 1) {
        byte_acc <<= (8 - bit_num);
        sum += byte_acc;
        byte_acc = 0;
        bit_num = 0;
      }
    }
  }
  return size == 500 ? (sum == 3233055) : (size == 750 ? (sum == 7201862) : (sum != 0));
}

// 2. NBody
typedef struct {
  double x, y, z, vx, vy, vz, mass;
} Body;

static bool run_nbody(int32_t inner) {
  const double PI = 3.141592653589793;
  const double SM = 4.0 * PI * PI;
  const double DY = 365.24;
  Body b[5] = {
    {0.0, 0.0, 0.0, 0.0, 0.0, 0.0, SM},
    {4.84143144246472090e+00, -1.16032004402742839e+00, -1.03622044471123109e-01,
     1.66007664274403694e-03 * DY, 7.69901118419740425e-03 * DY, -6.90460016972063023e-05 * DY,
     9.54791938424326609e-04 * SM},
    {8.34336671824457987e+00, 4.12479856412430479e+00, -4.03523417114321381e-01,
     -2.76742510726862411e-03 * DY, 4.99852801234917238e-03 * DY, 2.30417297573763929e-05 * DY,
     2.85885980666130812e-04 * SM},
    {1.28943695621391310e+01, -1.51111514016986312e+01, -2.23307578892655734e-01,
     2.96460137564761618e-03 * DY, 2.37847173959480950e-03 * DY, -2.96589568540237556e-05 * DY,
     4.36624404335156298e-05 * SM},
    {1.53796971148509165e+01, -2.59193146099879641e+01, 1.79258772950371181e-01,
     2.68067772490389322e-03 * DY, 1.62824170038242295e-03 * DY, -9.51592254519715870e-05 * DY,
     5.15138902046611451e-05 * SM},
  };
  double px = 0.0, py = 0.0, pz = 0.0;
  for (int i = 0; i < 5; ++i) {
    px += b[i].vx * b[i].mass;
    py += b[i].vy * b[i].mass;
    pz += b[i].vz * b[i].mass;
  }
  b[0].vx = -px / SM;
  b[0].vy = -py / SM;
  b[0].vz = -pz / SM;
  for (int32_t step = 0; step < inner; ++step) {
    for (int i = 0; i < 5; ++i) {
      for (int j = i + 1; j < 5; ++j) {
        double dx = b[i].x - b[j].x, dy = b[i].y - b[j].y, dz = b[i].z - b[j].z;
        double d2 = dx * dx + dy * dy + dz * dz;
        double mag = 0.01 / (d2 * sqrt(d2));
        b[i].vx -= dx * b[j].mass * mag;
        b[i].vy -= dy * b[j].mass * mag;
        b[i].vz -= dz * b[j].mass * mag;
        b[j].vx += dx * b[i].mass * mag;
        b[j].vy += dy * b[i].mass * mag;
        b[j].vz += dz * b[i].mass * mag;
      }
    }
    for (int i = 0; i < 5; ++i) {
      b[i].x += 0.01 * b[i].vx;
      b[i].y += 0.01 * b[i].vy;
      b[i].z += 0.01 * b[i].vz;
    }
  }
  double e = 0.0;
  for (int i = 0; i < 5; ++i) {
    e += 0.5 * b[i].mass * (b[i].vx * b[i].vx + b[i].vy * b[i].vy + b[i].vz * b[i].vz);
    for (int j = i + 1; j < 5; ++j) {
      double dx = b[i].x - b[j].x, dy = b[i].y - b[j].y, dz = b[i].z - b[j].z;
      e -= (b[i].mass * b[j].mass) / sqrt(dx * dx + dy * dy + dz * dz);
    }
  }
  return inner == 250000 ? (fabs(e - (-0.1690859889909308)) < 1e-12) : true;
}

// 3. Sieve
static bool run_sieve(int32_t inner) {
  bool ok = true;
  for (int32_t it = 0; it < inner; ++it) {
    uint8_t *flags = (uint8_t *)malloc(5000);
    memset(flags, 1, 5000);
    int32_t count = 0;
    for (int32_t i = 2; i <= 5000; ++i) {
      if (flags[i - 1]) {
        ++count;
        for (int32_t k = i + i; k <= 5000; k += i) flags[k - 1] = 0;
      }
    }
    free(flags);
    ok = ok && (count == 669);
  }
  return ok;
}

// 4. Queens
typedef struct {
  bool free_rows[8];
  bool free_maxs[16];
  bool free_mins[16];
  int32_t rows[8];
} QueensSolver;

static bool queens_place(QueensSolver *q, int32_t c) {
  for (int32_t r = 0; r < 8; ++r) {
    if (q->free_rows[r] && q->free_maxs[c + r] && q->free_mins[c - r + 7]) {
      q->rows[c] = r;
      q->free_rows[r] = q->free_maxs[c + r] = q->free_mins[c - r + 7] = false;
      if (c == 7) return true;
      if (queens_place(q, c + 1)) return true;
      q->free_rows[r] = q->free_maxs[c + r] = q->free_mins[c - r + 7] = true;
    }
  }
  return false;
}

static bool run_queens(int32_t inner) {
  bool ok = true;
  for (int32_t it = 0; it < inner; ++it) {
    for (int32_t k = 0; k < 10; ++k) {
      QueensSolver q;
      memset(q.free_rows, 1, sizeof(q.free_rows));
      memset(q.free_maxs, 1, sizeof(q.free_maxs));
      memset(q.free_mins, 1, sizeof(q.free_mins));
      for (int i = 0; i < 8; ++i) q.rows[i] = -1;
      ok = ok && queens_place(&q, 0);
    }
  }
  return ok;
}

// 5. Permute
typedef struct {
  int32_t count;
  int32_t v[6];
} PermuteSolver;

static void permute_rec(PermuteSolver *p, int32_t n) {
  p->count += 1;
  if (n != 0) {
    int32_t n1 = n - 1;
    permute_rec(p, n1);
    for (int32_t i = n1; i >= 0; --i) {
      int32_t tmp = p->v[n1];
      p->v[n1] = p->v[i];
      p->v[i] = tmp;
      permute_rec(p, n1);
      tmp = p->v[n1];
      p->v[n1] = p->v[i];
      p->v[i] = tmp;
    }
  }
}

static bool run_permute(int32_t inner) {
  bool ok = true;
  for (int32_t it = 0; it < inner; ++it) {
    PermuteSolver p = {0, {0, 0, 0, 0, 0, 0}};
    permute_rec(&p, 6);
    ok = ok && (p.count == 8660);
  }
  return ok;
}

// 6. Towers
typedef struct TowersDisk {
  int32_t size;
  struct TowersDisk *next;
} TowersDisk;

typedef struct {
  TowersDisk *piles[3];
  int32_t moves;
} TowersSolver;

static inline void towers_push(TowersSolver *s, TowersDisk *d, int32_t p) {
  d->next = s->piles[p];
  s->piles[p] = d;
}

static inline TowersDisk *towers_pop(TowersSolver *s, int32_t p) {
  TowersDisk *top = s->piles[p];
  s->piles[p] = top->next;
  top->next = NULL;
  return top;
}

static inline void towers_move_top(TowersSolver *s, int32_t from, int32_t to) {
  towers_push(s, towers_pop(s, from), to);
  s->moves += 1;
}

static void towers_move_disks(TowersSolver *s, int32_t n, int32_t from, int32_t to) {
  if (n == 1) {
    towers_move_top(s, from, to);
    return;
  }
  int32_t other = 3 - from - to;
  towers_move_disks(s, n - 1, from, other);
  towers_move_top(s, from, to);
  towers_move_disks(s, n - 1, other, to);
}

static bool run_towers(int32_t inner) {
  bool ok = true;
  for (int32_t it = 0; it < inner; ++it) {
    TowersSolver s = {{NULL, NULL, NULL}, 0};
    TowersDisk pool[13];
    for (int32_t i = 13; i >= 1; --i) {
      pool[i - 1].size = i;
      pool[i - 1].next = NULL;
      towers_push(&s, &pool[i - 1], 0);
    }
    towers_move_disks(&s, 13, 0, 1);
    ok = ok && (s.moves == 8191);
  }
  return ok;
}

// 7. Bounce
typedef struct {
  int32_t x, y, xv, yv;
} Ball;

static inline bool ball_bounce(Ball *b) {
  bool bounced = false;
  b->x += b->xv;
  b->y += b->yv;
  if (b->x > 500) { b->x = 500; b->xv = -abs(b->xv); bounced = true; }
  if (b->x < 0)   { b->x = 0;   b->xv =  abs(b->xv); bounced = true; }
  if (b->y > 500) { b->y = 500; b->yv = -abs(b->yv); bounced = true; }
  if (b->y < 0)   { b->y = 0;   b->yv =  abs(b->yv); bounced = true; }
  return bounced;
}

static bool run_bounce(int32_t inner) {
  bool ok = true;
  for (int32_t it = 0; it < inner; ++it) {
    SomRandom rng = {74755};
    Ball balls[100];
    for (int i = 0; i < 100; ++i) {
      int32_t x = rng_next(&rng) % 500;
      int32_t y = rng_next(&rng) % 500;
      int32_t xv = (rng_next(&rng) % 300) - 150;
      int32_t yv = (rng_next(&rng) % 300) - 150;
      balls[i] = (Ball){x, y, xv, yv};
    }
    int32_t bounces = 0;
    for (int s = 0; s < 50; ++s) {
      for (int i = 0; i < 100; ++i) {
        if (ball_bounce(&balls[i])) ++bounces;
      }
    }
    ok = ok && (bounces == 1331);
  }
  return ok;
}

// 8. List
typedef struct ListElem {
  int32_t val;
  struct ListElem *next;
} ListElem;

static int32_t list_length(const ListElem *e) {
  int32_t n = 0;
  while (e != NULL) {
    ++n;
    e = e->next;
  }
  return n;
}

static ListElem *make_list(int32_t n, ListElem *pool, int32_t *idx) {
  ListElem *cur = NULL;
  for (int32_t i = 1; i <= n; ++i) {
    ListElem *node = &pool[(*idx)++];
    node->val = i;
    node->next = cur;
    cur = node;
  }
  return cur;
}

static inline bool is_shorter(const ListElem *x, const ListElem *y) {
  while (y != NULL) {
    if (x == NULL) return true;
    x = x->next;
    y = y->next;
  }
  return false;
}

static ListElem *tail_tak(ListElem *x, ListElem *y, ListElem *z) {
  if (is_shorter(y, x)) {
    return tail_tak(tail_tak(x->next, y, z), tail_tak(y->next, z, x), tail_tak(z->next, x, y));
  }
  return z;
}

static bool run_list(int32_t inner) {
  bool ok = true;
  for (int32_t it = 0; it < inner; ++it) {
    ListElem pool[32];
    int32_t idx = 0;
    ListElem *x = make_list(15, pool, &idx);
    ListElem *y = make_list(10, pool, &idx);
    ListElem *z = make_list(6, pool, &idx);
    ok = ok && (list_length(tail_tak(x, y, z)) == 10);
  }
  return ok;
}

// 9. Storage (official AWFY ArrayTree heap allocation stress)
typedef struct ArrayTree {
  struct ArrayTree *children;
} ArrayTree;

static ArrayTree *build_tree(int32_t depth, SomRandom *rng, int32_t *count) {
  *count += 1;
  if (depth == 1) {
    int32_t n = (rng_next(rng) % 10) + 1;
    return (ArrayTree *)calloc((size_t)n, sizeof(ArrayTree));
  }
  ArrayTree *arr = (ArrayTree *)malloc(4 * sizeof(ArrayTree));
  for (int i = 0; i < 4; ++i) {
    arr[i].children = build_tree(depth - 1, rng, count);
  }
  return arr;
}

static void free_tree(ArrayTree *t, int32_t depth) {
  if (depth > 1) {
    for (int i = 0; i < 4; ++i) {
      free_tree(t[i].children, depth - 1);
    }
  }
  free(t);
}

static bool run_storage(int32_t inner) {
  bool ok = true;
  for (int32_t it = 0; it < inner; ++it) {
    SomRandom rng = {74755};
    int32_t count = 0;
    ArrayTree *t = build_tree(7, &rng, &count);
    free_tree(t, 7);
    ok = ok && (count == 5461);
  }
  return ok;
}

// 10. Richards (official AWFY task-scheduler simulation)
typedef struct RPacket {
  struct RPacket *link;
  int32_t identity, kind, datum;
  int32_t data[4];
} RPacket;

static inline RPacket *pkt_append(RPacket *pkt, RPacket *head) {
  pkt->link = NULL;
  if (!head) return pkt;
  RPacket *m = head;
  while (m->link) m = m->link;
  m->link = pkt;
  return head;
}

typedef struct RTCB {
  struct RTCB *link;
  int32_t id, prio, kind;
  RPacket *input;
  bool pkt_pending, waiting, holding;
  int32_t d0, d1;
  RPacket *p0, *p1;
} RTCB;

typedef struct {
  int32_t qpc, hc, cur_id;
  RTCB *table[6];
  RTCB *task_list;
  RTCB *cur;
} RSched;

static inline RTCB *rsched_hold_self(RSched *s) {
  s->hc += 1;
  s->cur->holding = true;
  return s->cur->link;
}

static inline RTCB *rsched_mark_wait(RSched *s) {
  s->cur->waiting = true;
  return s->cur;
}

static inline RTCB *rsched_release(RSched *s, int32_t id) {
  RTCB *t = s->table[id];
  t->holding = false;
  return (t->prio > s->cur->prio) ? t : s->cur;
}

static inline RTCB *rsched_queue_pkt(RSched *s, RPacket *p) {
  RTCB *t = s->table[p->identity];
  if (!t) return NULL;
  s->qpc += 1;
  p->link = NULL;
  p->identity = s->cur_id;
  if (!t->input) {
    t->input = p;
    t->pkt_pending = true;
    if (t->prio > s->cur->prio) return t;
  } else {
    t->input = pkt_append(p, t->input);
  }
  return s->cur;
}

static bool run_richards_once(void) {
  RSched s;
  memset(&s, 0, sizeof(s));
  RPacket pkts[8];
  memset(pkts, 0, sizeof(pkts));
  RTCB tcbs[6];
  memset(tcbs, 0, sizeof(tcbs));

  #define MKP(idx, lnk, id_, k_) \
    (pkts[idx] = (RPacket){(lnk), (id_), (k_), 0, {0, 0, 0, 0}}, &pkts[idx])
  #define MKT(id_, pr_, wq_, pp_, wt_, hl_, k_, d0_, d1_) do { \
    tcbs[id_] = (RTCB){s.task_list, (id_), (pr_), (k_), (wq_), (pp_), (wt_), (hl_), (d0_), (d1_), NULL, NULL}; \
    s.task_list = &tcbs[id_]; \
    s.table[id_] = &tcbs[id_]; \
  } while (0)

  MKT(0, 0, NULL, false, false, false, 0, 1, 10000);
  RPacket *wq = MKP(1, MKP(0, NULL, 1, 1), 1, 1);
  MKT(1, 1000, wq, true, true, false, 1, 2, 0);
  wq = MKP(4, MKP(3, MKP(2, NULL, 4, 0), 4, 0), 4, 0);
  MKT(2, 2000, wq, true, true, false, 2, 0, 0);
  wq = MKP(7, MKP(6, MKP(5, NULL, 5, 0), 5, 0), 5, 0);
  MKT(3, 3000, wq, true, true, false, 2, 0, 0);
  MKT(4, 4000, NULL, false, true, false, 3, 0, 0);
  MKT(5, 5000, NULL, false, true, false, 3, 0, 0);
  #undef MKP
  #undef MKT

  s.cur = s.task_list;
  while (s.cur) {
    RTCB *cur = s.cur;
    if (cur->holding || (!cur->pkt_pending && cur->waiting)) {
      s.cur = cur->link;
      continue;
    }
    s.cur_id = cur->id;
    RPacket *msg = NULL;
    if (cur->pkt_pending && cur->waiting && !cur->holding) {
      msg = cur->input;
      cur->input = msg->link;
      cur->waiting = false;
      cur->holding = false;
      cur->pkt_pending = (cur->input != NULL);
    }
    if (cur->kind == 0) {
      if (--cur->d1 == 0) s.cur = rsched_hold_self(&s);
      else if ((cur->d0 & 1) == 0) { cur->d0 >>= 1; s.cur = rsched_release(&s, 4); }
      else { cur->d0 = (cur->d0 >> 1) ^ 53256; s.cur = rsched_release(&s, 5); }
    } else if (cur->kind == 1) {
      if (!msg) s.cur = rsched_mark_wait(&s);
      else {
        cur->d0 = (cur->d0 == 2) ? 3 : 2;
        msg->identity = cur->d0;
        msg->datum = 0;
        for (int i = 0; i < 4; ++i) {
          if (++cur->d1 > 26) cur->d1 = 1;
          msg->data[i] = 64 + cur->d1;
        }
        s.cur = rsched_queue_pkt(&s, msg);
      }
    } else if (cur->kind == 2) {
      if (msg) {
        if (msg->kind == 1) cur->p0 = pkt_append(msg, cur->p0);
        else cur->p1 = pkt_append(msg, cur->p1);
      }
      RPacket *wp = cur->p0;
      if (!wp) s.cur = rsched_mark_wait(&s);
      else if (wp->datum >= 4) { cur->p0 = wp->link; s.cur = rsched_queue_pkt(&s, wp); }
      else if (!cur->p1) s.cur = rsched_mark_wait(&s);
      else {
        RPacket *dp = cur->p1;
        cur->p1 = dp->link;
        dp->datum = wp->data[wp->datum++];
        s.cur = rsched_queue_pkt(&s, dp);
      }
    } else {
      if (!msg) {
        if (!cur->p0) s.cur = rsched_mark_wait(&s);
        else { RPacket *p = cur->p0; cur->p0 = NULL; s.cur = rsched_queue_pkt(&s, p); }
      } else {
        cur->p0 = msg;
        s.cur = rsched_hold_self(&s);
      }
    }
  }
  return s.qpc == 23246 && s.hc == 9297;
}

static bool run_richards(int32_t inner) {
  bool ok = true;
  for (int32_t i = 0; i < inner; ++i) ok = ok && run_richards_once();
  return ok;
}

// 11. DeltaBlue (official AWFY incremental constraint solver)
typedef struct DBVar DBVar;
typedef struct DBCon DBCon;

typedef struct {
  DBCon **data;
  size_t len, cap;
} ConVec;

typedef struct {
  DBVar **data;
  size_t len, cap;
} VarVec;

static inline void convec_push(ConVec *v, DBCon *c) {
  if (v->len == v->cap) {
    v->cap = v->cap ? v->cap * 2 : 4;
    v->data = (DBCon **)realloc(v->data, v->cap * sizeof(DBCon *));
  }
  v->data[v->len++] = c;
}

static inline void varvec_push(VarVec *v, DBVar *x) {
  if (v->len == v->cap) {
    v->cap = v->cap ? v->cap * 2 : 4;
    v->data = (DBVar **)realloc(v->data, v->cap * sizeof(DBVar *));
  }
  v->data[v->len++] = x;
}

struct DBCon {
  int32_t kind;     // 0=Stay, 1=Edit, 2=Eq, 3=Scale
  int32_t strength;
  int32_t dir;      // 0=none, 1=fwd/sat, 2=bwd
  DBVar *v1, *v2, *scale, *offset;
};

struct DBVar {
  int32_t value;
  DBCon *det;
  int32_t walk_str;
  bool stay;
  int32_t mark;
  ConVec cons;
};

static inline DBVar *db_out(const DBCon *c) {
  return (c->kind <= 1 || c->dir == 2) ? c->v1 : c->v2;
}

static inline void db_var_add_c(DBVar *v, DBCon *c) {
  convec_push(&v->cons, c);
}

static inline void db_var_rm_c(DBVar *v, DBCon *c) {
  size_t w = 0;
  for (size_t i = 0; i < v->cons.len; ++i) {
    if (v->cons.data[i] != c) v->cons.data[w++] = v->cons.data[i];
  }
  v->cons.len = w;
  if (v->det == c) v->det = NULL;
}

static inline void db_exec(DBCon *c) {
  if (c->kind == 2) {
    if (c->dir == 1) c->v2->value = c->v1->value;
    else c->v1->value = c->v2->value;
  } else if (c->kind == 3) {
    if (c->dir == 1) c->v2->value = c->v1->value * c->scale->value + c->offset->value;
    else c->v1->value = (c->v2->value - c->offset->value) / c->scale->value;
  }
}

static inline void db_recalc(DBCon *c) {
  if (c->kind <= 1) {
    c->v1->walk_str = c->strength;
    c->v1->stay = (c->kind != 1);
    if (c->v1->stay) db_exec(c);
  } else {
    DBVar *in = (c->dir == 1) ? c->v1 : c->v2;
    DBVar *o  = (c->dir == 1) ? c->v2 : c->v1;
    o->walk_str = (c->strength > in->walk_str) ? c->strength : in->walk_str;
    o->stay = (c->kind == 3) ? (in->stay && c->scale->stay && c->offset->stay) : in->stay;
    if (o->stay) db_exec(c);
  }
}

static inline void db_choose(DBCon *c, int32_t m) {
  if (c->kind <= 1) {
    c->dir = (c->v1->mark != m && c->strength < c->v1->walk_str) ? 1 : 0;
  } else if (c->v1->mark == m) {
    c->dir = (c->v2->mark != m && c->strength < c->v2->walk_str) ? 1 : 0;
  } else if (c->v2->mark == m) {
    c->dir = (c->v1->mark != m && c->strength < c->v1->walk_str) ? 2 : 0;
  } else if (c->v1->walk_str > c->v2->walk_str) {
    c->dir = (c->strength < c->v1->walk_str) ? 2 : 0;
  } else {
    c->dir = (c->strength < c->v2->walk_str) ? 1 : 0;
  }
}

static inline void db_mark_in(DBCon *c, int32_t m) {
  if (c->kind <= 1) return;
  ((c->dir == 1) ? c->v1 : c->v2)->mark = m;
  if (c->kind == 3) { c->scale->mark = m; c->offset->mark = m; }
}

static inline bool db_var_known(const DBVar *v, int32_t m) {
  return v->mark == m || v->stay || v->det == NULL;
}

static inline bool db_inputs_known(const DBCon *c, int32_t m) {
  if (c->kind <= 1) return true;
  DBVar *in = (c->dir == 1) ? c->v1 : c->v2;
  if (!db_var_known(in, m)) return false;
  return (c->kind == 3) ? (db_var_known(c->scale, m) && db_var_known(c->offset, m)) : true;
}

static inline void db_add_to_graph(DBCon *c) {
  db_var_add_c(c->v1, c);
  if (c->kind >= 2) db_var_add_c(c->v2, c);
  if (c->kind == 3) { db_var_add_c(c->scale, c); db_var_add_c(c->offset, c); }
  c->dir = 0;
}

static inline void db_rm_from_graph(DBCon *c) {
  if (c->v1) db_var_rm_c(c->v1, c);
  if (c->kind >= 2 && c->v2) db_var_rm_c(c->v2, c);
  if (c->kind == 3) {
    if (c->scale) db_var_rm_c(c->scale, c);
    if (c->offset) db_var_rm_c(c->offset, c);
  }
  c->dir = 0;
}

typedef struct {
  int32_t cur_mark;
} DBPlanner;

static void db_inc_rm(DBPlanner *p, DBCon *c);

static inline void db_add_consuming(DBVar *v, ConVec *q) {
  for (size_t i = 0; i < v->cons.len; ++i) {
    DBCon *c = v->cons.data[i];
    if (c != v->det && c->dir != 0) convec_push(q, c);
  }
}

static bool db_add_prop(DBPlanner *p, DBCon *c, int32_t m) {
  ConVec q = {NULL, 0, 0};
  convec_push(&q, c);
  bool ok = true;
  for (size_t h = 0; h < q.len; ++h) {
    DBCon *d = q.data[h];
    if (db_out(d)->mark == m) {
      db_inc_rm(p, c);
      ok = false;
      break;
    }
    db_recalc(d);
    db_add_consuming(db_out(d), &q);
  }
  free(q.data);
  return ok;
}

static void db_inc_add(DBPlanner *p, DBCon *c) {
  int32_t m = ++p->cur_mark;
  for (DBCon *cur = c; cur != NULL; ) {
    db_choose(cur, m);
    if (cur->dir != 0) {
      db_mark_in(cur, m);
      DBVar *o = db_out(cur);
      DBCon *ovr = o->det;
      if (ovr) ovr->dir = 0;
      o->det = cur;
      db_add_prop(p, cur, m);
      o->mark = m;
      cur = ovr;
    } else {
      break;
    }
  }
}

static int cmp_con_strength(const void *a, const void *b) {
  const DBCon *ca = *(const DBCon *const *)a;
  const DBCon *cb = *(const DBCon *const *)b;
  return (ca->strength > cb->strength) - (ca->strength < cb->strength);
}

static void db_inc_rm(DBPlanner *p, DBCon *c) {
  DBVar *o = db_out(c);
  c->dir = 0;
  db_rm_from_graph(c);
  o->det = NULL;
  o->walk_str = 10000;
  o->stay = true;
  VarVec q = {NULL, 0, 0};
  ConVec unsat = {NULL, 0, 0};
  varvec_push(&q, o);
  for (size_t h = 0; h < q.len; ++h) {
    DBVar *v = q.data[h];
    for (size_t i = 0; i < v->cons.len; ++i) {
      DBCon *x = v->cons.data[i];
      if (x->dir == 0) convec_push(&unsat, x);
      else if (x != v->det) {
        db_recalc(x);
        varvec_push(&q, db_out(x));
      }
    }
  }
  if (unsat.len > 1) {
    qsort(unsat.data, unsat.len, sizeof(DBCon *), cmp_con_strength);
  }
  for (size_t i = 0; i < unsat.len; ++i) db_inc_add(p, unsat.data[i]);
  free(q.data);
  free(unsat.data);
}

static ConVec db_make_plan(DBPlanner *p, ConVec *q) {
  int32_t m = ++p->cur_mark;
  ConVec plan = {NULL, 0, 0};
  for (size_t h = 0; h < q->len; ++h) {
    DBCon *c = q->data[h];
    if (db_out(c)->mark != m && db_inputs_known(c, m)) {
      convec_push(&plan, c);
      db_out(c)->mark = m;
      db_add_consuming(db_out(c), q);
    }
  }
  return plan;
}

static void db_change(DBPlanner *p, DBVar *v, int32_t nv) {
  DBCon ec = {1, -400, 0, v, NULL, NULL, NULL};
  db_add_to_graph(&ec);
  db_inc_add(p, &ec);
  ConVec src = {NULL, 0, 0};
  if (ec.dir != 0) convec_push(&src, &ec);
  ConVec plan = db_make_plan(p, &src);
  for (int i = 0; i < 10; ++i) {
    v->value = nv;
    for (size_t j = 0; j < plan.len; ++j) db_exec(plan.data[j]);
  }
  if (ec.dir != 0) db_inc_rm(p, &ec);
  else db_rm_from_graph(&ec);
  free(src.data);
  free(plan.data);
}

static void init_vars(DBVar *vars, size_t n) {
  for (size_t i = 0; i < n; ++i) {
    vars[i] = (DBVar){0, NULL, 10000, true, 0, {NULL, 0, 0}};
  }
}

static void free_vars(DBVar *vars, size_t n) {
  for (size_t i = 0; i < n; ++i) free(vars[i].cons.data);
  free(vars);
}

static bool run_deltablue(int32_t n) {
  bool ok = true;
  // chainTest
  {
    DBPlanner p = {1};
    size_t nv = (size_t)n + 1;
    DBVar *vars = (DBVar *)malloc(nv * sizeof(DBVar));
    init_vars(vars, nv);
    DBCon *cons = (DBCon *)malloc(((size_t)n + 2) * sizeof(DBCon));
    for (int32_t i = 0; i < n; ++i) {
      cons[i] = (DBCon){2, -800, 0, &vars[i], &vars[i + 1], NULL, NULL};
      db_add_to_graph(&cons[i]);
      db_inc_add(&p, &cons[i]);
    }
    cons[n] = (DBCon){0, -200, 0, &vars[n], NULL, NULL, NULL};
    db_add_to_graph(&cons[n]);
    db_inc_add(&p, &cons[n]);
    cons[n + 1] = (DBCon){1, -400, 0, &vars[0], NULL, NULL, NULL};
    DBCon *ec = &cons[n + 1];
    db_add_to_graph(ec);
    db_inc_add(&p, ec);
    ConVec src = {NULL, 0, 0};
    if (ec->dir != 0) convec_push(&src, ec);
    ConVec plan = db_make_plan(&p, &src);
    for (int32_t i = 0; i < 100; ++i) {
      vars[0].value = i;
      for (size_t j = 0; j < plan.len; ++j) db_exec(plan.data[j]);
      if (vars[n].value != i) { ok = false; break; }
    }
    if (ec->dir != 0) db_inc_rm(&p, ec);
    else db_rm_from_graph(ec);
    free(src.data);
    free(plan.data);
    free(cons);
    free_vars(vars, nv);
  }
  if (!ok) return false;
  // projectionTest
  {
    DBPlanner p = {1};
    size_t nv = (size_t)(2 * n + 2);
    DBVar *vars = (DBVar *)malloc(nv * sizeof(DBVar));
    init_vars(vars, nv);
    vars[0].value = 10;
    vars[1].value = 1000;
    DBCon *cons = (DBCon *)malloc((size_t)(2 * n) * sizeof(DBCon));
    size_t ci = 0;
    for (int32_t i = 1; i <= n; ++i) {
      DBVar *src = &vars[2 * i], *dst = &vars[2 * i + 1];
      src->value = i;
      dst->value = i;
      cons[ci] = (DBCon){0, 0, 0, src, NULL, NULL, NULL};
      db_add_to_graph(&cons[ci]);
      db_inc_add(&p, &cons[ci]);
      ++ci;
      cons[ci] = (DBCon){3, -800, 0, src, dst, &vars[0], &vars[1]};
      db_add_to_graph(&cons[ci]);
      db_inc_add(&p, &cons[ci]);
      ++ci;
    }
    DBVar *lsrc = &vars[2 * n], *ldst = &vars[2 * n + 1];
    db_change(&p, lsrc, 17);
    if (ldst->value != 1170) ok = false;
    if (ok) {
      db_change(&p, ldst, 1050);
      if (lsrc->value != 5) ok = false;
    }
    if (ok) {
      db_change(&p, &vars[0], 5);
      for (int32_t i = 0; i < n - 1; ++i) {
        if (vars[2 * (i + 1) + 1].value != (i + 1) * 5 + 1000) { ok = false; break; }
      }
    }
    if (ok) {
      db_change(&p, &vars[1], 2000);
      for (int32_t i = 0; i < n - 1; ++i) {
        if (vars[2 * (i + 1) + 1].value != (i + 1) * 5 + 2000) { ok = false; break; }
      }
    }
    free(cons);
    free_vars(vars, nv);
  }
  return ok;
}

// Diagnostic: Permute with non-constant depth preventing GCC IPA-CP recursive constant folding
static bool run_permute_nofold(int32_t inner) {
  bool ok = true;
  for (int32_t it = 0; it < inner; ++it) {
    PermuteSolver p = {0, {0, 0, 0, 0, 0, 0}};
    volatile int32_t pn = 6;
    permute_rec(&p, pn);
    ok = ok && (p.count == 8660);
  }
  return ok;
}

// Diagnostic: Storage with a simple bump-pointer arena (bulk reset per tree)
typedef struct {
  ArrayTree *base;
  size_t pos;
  size_t cap;
} StorageArenaBuf;

static volatile uintptr_t g_storage_arena_sink = 0;

static inline ArrayTree *storage_arena_alloc(StorageArenaBuf *a, size_t n, bool zero) {
  if (__builtin_expect(a->pos + n > a->cap, 0)) abort();
  ArrayTree *p = a->base + a->pos;
  a->pos += n;
  if (zero) memset(p, 0, n * sizeof(ArrayTree));
  return p;
}

static ArrayTree *build_tree_arena(int32_t depth, SomRandom *rng, int32_t *count,
                                   StorageArenaBuf *a, bool zero_leaf) {
  *count += 1;
  if (depth == 1) {
    int32_t n = (rng_next(rng) % 10) + 1;
    return storage_arena_alloc(a, (size_t)n, zero_leaf);
  }
  ArrayTree *arr = storage_arena_alloc(a, 4, false);
  for (int i = 0; i < 4; ++i) {
    arr[i].children = build_tree_arena(depth - 1, rng, count, a, zero_leaf);
  }
  return arr;
}

static bool run_storage_arena(int32_t inner, bool zero_leaf) {
  const size_t cap = 65536;
  StorageArenaBuf a = {(ArrayTree *)malloc(cap * sizeof(ArrayTree)), 0, cap};
  bool ok = true;
  for (int32_t it = 0; it < inner; ++it) {
    a.pos = 0;
    SomRandom rng = {74755};
    int32_t count = 0;
    ArrayTree *t = build_tree_arena(7, &rng, &count, &a, zero_leaf);
    g_storage_arena_sink ^= (uintptr_t)t + (uintptr_t)t[0].children;
    ok = ok && (count == 5461);
  }
  free(a.base);
  return ok;
}

// 12. CD (Collision Detector) -- Matched flat-arena Red-Black Tree C11 port
typedef struct {
  int32_t left, right, parent, color; // 0=B, 1=R
  int32_t key;
  double x, y, z;
} CdIRbtNode;

typedef struct {
  CdIRbtNode *nodes;
  int32_t root, n_nodes, cap;
} CdIRbt;

static void cd_irbt_init(CdIRbt *t, int32_t cap) {
  t->cap = cap + 4;
  t->nodes = (CdIRbtNode *)calloc((size_t)(t->cap + 1), sizeof(CdIRbtNode));
  t->root = 0;
  t->n_nodes = 0;
}

static void cd_irbt_free(CdIRbt *t) { free(t->nodes); }

static void cd_irbt_grow(CdIRbt *t) {
  int32_t nc = t->cap * 2;
  t->nodes = (CdIRbtNode *)realloc(t->nodes, (size_t)(nc + 1) * sizeof(CdIRbtNode));
  t->cap = nc;
}

static void cd_irbt_rot_left(CdIRbt *t, int32_t x) {
  CdIRbtNode *ns = t->nodes;
  int32_t y = ns[x].right;
  ns[x].right = ns[y].left;
  if (ns[y].left) ns[ns[y].left].parent = x;
  ns[y].parent = ns[x].parent;
  if (!ns[x].parent) t->root = y;
  else if (x == ns[ns[x].parent].left) ns[ns[x].parent].left = y;
  else ns[ns[x].parent].right = y;
  ns[y].left = x;
  ns[x].parent = y;
}

static void cd_irbt_rot_right(CdIRbt *t, int32_t y) {
  CdIRbtNode *ns = t->nodes;
  int32_t x = ns[y].left;
  ns[y].left = ns[x].right;
  if (ns[x].right) ns[ns[x].right].parent = y;
  ns[x].parent = ns[y].parent;
  if (!ns[y].parent) t->root = x;
  else if (y == ns[ns[y].parent].left) ns[ns[y].parent].left = x;
  else ns[ns[y].parent].right = x;
  ns[x].right = y;
  ns[y].parent = x;
}

static int32_t cd_irbt_put(CdIRbt *t, int32_t key, double x, double y, double z,
                           bool *was_new, double *ox, double *oy, double *oz) {
  if (t->n_nodes + 1 >= t->cap) cd_irbt_grow(t);
  CdIRbtNode *ns = t->nodes;
  int32_t p = 0, cur = t->root;
  while (cur) {
    p = cur;
    if (key < ns[cur].key) cur = ns[cur].left;
    else if (key > ns[cur].key) cur = ns[cur].right;
    else {
      *was_new = false;
      *ox = ns[cur].x; *oy = ns[cur].y; *oz = ns[cur].z;
      ns[cur].x = x; ns[cur].y = y; ns[cur].z = z;
      return cur;
    }
  }
  int32_t zid = ++t->n_nodes;
  ns[zid] = (CdIRbtNode){0, 0, p, 1, key, x, y, z};
  if (!p) t->root = zid;
  else if (key < ns[p].key) ns[p].left = zid;
  else ns[p].right = zid;
  *was_new = true;
  *ox = x; *oy = y; *oz = z;
  int32_t n = zid;
  while (n != t->root && ns[ns[n].parent].color == 1) {
    int32_t par = ns[n].parent;
    int32_t gp = ns[par].parent;
    if (par == ns[gp].left) {
      int32_t u = ns[gp].right;
      if (u && ns[u].color == 1) {
        ns[par].color = 0; ns[u].color = 0; ns[gp].color = 1; n = gp;
      } else {
        if (n == ns[par].right) {
          n = par; cd_irbt_rot_left(t, n); par = ns[n].parent; gp = ns[par].parent;
        }
        ns[par].color = 0; ns[gp].color = 1; cd_irbt_rot_right(t, gp);
      }
    } else {
      int32_t u = ns[gp].left;
      if (u && ns[u].color == 1) {
        ns[par].color = 0; ns[u].color = 0; ns[gp].color = 1; n = gp;
      } else {
        if (n == ns[par].left) {
          n = par; cd_irbt_rot_right(t, n); par = ns[n].parent; gp = ns[par].parent;
        }
        ns[par].color = 0; ns[gp].color = 1; cd_irbt_rot_left(t, gp);
      }
    }
  }
  ns[t->root].color = 0;
  return zid;
}

static int32_t cd_irbt_find(const CdIRbt *t, int32_t key) {
  const CdIRbtNode *ns = t->nodes;
  int32_t cur = t->root;
  while (cur) {
    if (key < ns[cur].key) cur = ns[cur].left;
    else if (key > ns[cur].key) cur = ns[cur].right;
    else return cur;
  }
  return 0;
}

static int32_t cd_irbt_min(const CdIRbt *t, int32_t x) {
  if (!x) return 0;
  while (t->nodes[x].left) x = t->nodes[x].left;
  return x;
}

static int32_t cd_irbt_succ(const CdIRbt *t, int32_t x) {
  const CdIRbtNode *ns = t->nodes;
  if (ns[x].right) return cd_irbt_min(t, ns[x].right);
  int32_t p = ns[x].parent;
  while (p && x == ns[p].right) { x = p; p = ns[p].parent; }
  return p;
}

typedef struct {
  int32_t left, right, parent, color;
  double kx, ky;
  int32_t head, tail, count;
} CdVRbtNode;

typedef struct {
  int32_t mid, next;
} CdVListNode;

typedef struct {
  CdVRbtNode *nodes;
  int32_t root, n_nodes, cap;
  CdVListNode *list;
  int32_t n_list, lcap;
} CdVRbt;

static void cd_vrbt_init(CdVRbt *t, int32_t cap, int32_t lcap) {
  t->cap = cap + 4;
  t->lcap = lcap + 4;
  t->nodes = (CdVRbtNode *)malloc((size_t)(t->cap + 1) * sizeof(CdVRbtNode));
  t->list = (CdVListNode *)malloc((size_t)(t->lcap + 1) * sizeof(CdVListNode));
  t->root = 0;
  t->n_nodes = 0;
  t->n_list = 0;
}

static void cd_vrbt_free(CdVRbt *t) { free(t->nodes); free(t->list); }

static inline int cd_v2_cmp(double ax, double ay, double bx, double by) {
  if (ax < bx) return -1;
  if (ax > bx) return 1;
  if (ay < by) return -1;
  if (ay > by) return 1;
  return 0;
}

static void cd_vrbt_rot_left(CdVRbt *t, int32_t x) {
  CdVRbtNode *ns = t->nodes;
  int32_t y = ns[x].right;
  ns[x].right = ns[y].left;
  if (ns[y].left) ns[ns[y].left].parent = x;
  ns[y].parent = ns[x].parent;
  if (!ns[x].parent) t->root = y;
  else if (x == ns[ns[x].parent].left) ns[ns[x].parent].left = y;
  else ns[ns[x].parent].right = y;
  ns[y].left = x;
  ns[x].parent = y;
}

static void cd_vrbt_rot_right(CdVRbt *t, int32_t y) {
  CdVRbtNode *ns = t->nodes;
  int32_t x = ns[y].left;
  ns[y].left = ns[x].right;
  if (ns[x].right) ns[ns[x].right].parent = y;
  ns[x].parent = ns[y].parent;
  if (!ns[y].parent) t->root = x;
  else if (y == ns[ns[y].parent].left) ns[ns[y].parent].left = x;
  else ns[ns[y].parent].right = x;
  ns[x].right = y;
  ns[y].parent = x;
}

static int32_t cd_vrbt_put(CdVRbt *t, double kx, double ky, bool *was_new) {
  if (t->n_nodes + 1 >= t->cap) {
    t->cap *= 2;
    t->nodes = (CdVRbtNode *)realloc(t->nodes, (size_t)(t->cap + 1) * sizeof(CdVRbtNode));
  }
  CdVRbtNode *ns = t->nodes;
  int32_t p = 0, cur = t->root;
  int c = 0;
  while (cur) {
    p = cur;
    c = cd_v2_cmp(kx, ky, ns[cur].kx, ns[cur].ky);
    if (c < 0) cur = ns[cur].left;
    else if (c > 0) cur = ns[cur].right;
    else { *was_new = false; return cur; }
  }
  int32_t z = ++t->n_nodes;
  ns[z] = (CdVRbtNode){0, 0, p, 1, kx, ky, 0, 0, 0};
  if (!p) t->root = z;
  else if (c < 0) ns[p].left = z;
  else ns[p].right = z;
  *was_new = true;
  int32_t n = z;
  while (n != t->root && ns[ns[n].parent].color == 1) {
    int32_t par = ns[n].parent, gp = ns[par].parent;
    if (par == ns[gp].left) {
      int32_t u = ns[gp].right;
      if (u && ns[u].color == 1) {
        ns[par].color = 0; ns[u].color = 0; ns[gp].color = 1; n = gp;
      } else {
        if (n == ns[par].right) {
          n = par; cd_vrbt_rot_left(t, n); par = ns[n].parent; gp = ns[par].parent;
        }
        ns[par].color = 0; ns[gp].color = 1; cd_vrbt_rot_right(t, gp);
      }
    } else {
      int32_t u = ns[gp].left;
      if (u && ns[u].color == 1) {
        ns[par].color = 0; ns[u].color = 0; ns[gp].color = 1; n = gp;
      } else {
        if (n == ns[par].left) {
          n = par; cd_vrbt_rot_right(t, n); par = ns[n].parent; gp = ns[par].parent;
        }
        ns[par].color = 0; ns[gp].color = 1; cd_vrbt_rot_left(t, gp);
      }
    }
  }
  ns[t->root].color = 0;
  return z;
}

static inline void cd_vrbt_append(CdVRbt *t, int32_t vid, int32_t mid) {
  if (t->n_list + 1 >= t->lcap) {
    t->lcap *= 2;
    t->list = (CdVListNode *)realloc(t->list, (size_t)(t->lcap + 1) * sizeof(CdVListNode));
  }
  int32_t e = ++t->n_list;
  t->list[e] = (CdVListNode){mid, 0};
  CdVRbtNode *nd = &t->nodes[vid];
  if (!nd->head) nd->head = nd->tail = e;
  else { t->list[nd->tail].next = e; nd->tail = e; }
  nd->count++;
}

static inline double cd_voxel_coord(double v) {
  double r = (double)((int64_t)(v / 2.0)) * 2.0;
  if (r > v) r -= 2.0;
  return r;
}

static inline bool cd_is_in_voxel(double vx, double vy, double x0, double y0, double x1, double y1) {
  if (vx > 1000.0 || vx < 0.0 || vy > 1000.0 || vy < 0.0) return false;
  double xv = x1 - x0, yv = y1 - y0;
  if (xv == 0.0) {
    if (!(vx <= x0 + 0.5 && x0 - 0.5 <= vx + 2.0)) return false;
    if (yv == 0.0) return vy <= y0 + 0.5 && y0 - 0.5 <= vy + 2.0;
    double ay = (vy - 0.5 - y0) / yv, by = (vy + 2.5 - y0) / yv;
    double loy = yv < 0.0 ? by : ay, hiy = yv < 0.0 ? ay : by;
    return loy <= 1.0 && 0.0 <= hiy;
  }
  double ax = (vx - 0.5 - x0) / xv, bx = (vx + 2.5 - x0) / xv;
  double lox = xv < 0.0 ? bx : ax, hix = xv < 0.0 ? ax : bx;
  if (!(lox <= 1.0 && 0.0 <= hix)) return false;
  if (yv == 0.0) return vy <= y0 + 0.5 && y0 - 0.5 <= vy + 2.0;
  double ay = (vy - 0.5 - y0) / yv, by = (vy + 2.5 - y0) / yv;
  double loy = yv < 0.0 ? by : ay, hiy = yv < 0.0 ? ay : by;
  return loy <= 1.0 && 0.0 <= hiy && loy <= hix && lox <= hiy;
}

typedef struct { double ox, oy, oz, nx, ny, nz; } CdMotion;

static inline bool cd_find_intersection(const CdMotion *m1, const CdMotion *m2,
                                        double *rx, double *ry, double *rz) {
  double v1x = m1->nx - m1->ox, v1y = m1->ny - m1->oy, v1z = m1->nz - m1->oz;
  double v2x = m2->nx - m2->ox, v2y = m2->ny - m2->oy, v2z = m2->nz - m2->oz;
  double dvx = v2x - v1x, dvy = v2y - v1y, dvz = v2z - v1z;
  double a = dvx * dvx + dvy * dvy + dvz * dvz;
  if (a != 0.0) {
    double ix = m2->ox - m1->ox, iy = m2->oy - m1->oy, iz = m2->oz - m1->oz;
    double b = 2.0 * (dvx * ix + dvy * iy + dvz * iz);
    double c = (ix * ix + iy * iy + iz * iz) - 1.0;
    double disc = b * b - 4.0 * a * c;
    if (disc < 0.0) return false;
    double sd = sqrt(disc);
    double t1 = (-b - sd) / (2.0 * a), t2 = (-b + sd) / (2.0 * a);
    if (t1 <= t2 && t1 <= 1.0 && 0.0 <= t2) {
      double tv = t1 <= 0.0 ? 0.0 : t1;
      double x = 0.5 * ((m1->ox + v1x * tv) + (m2->ox + v2x * tv));
      double y = 0.5 * ((m1->oy + v1y * tv) + (m2->oy + v2y * tv));
      double z = 0.5 * ((m1->oz + v1z * tv) + (m2->oz + v2z * tv));
      if (x >= 0.0 && x <= 1000.0 && y >= 0.0 && y <= 1000.0 && z >= 0.0 && z <= 10.0) {
        *rx = x; *ry = y; *rz = z;
        return true;
      }
    }
    return false;
  }
  double dx = m2->ox - m1->ox, dy = m2->oy - m1->oy, dz = m2->oz - m1->oz;
  if (sqrt(dx * dx + dy * dy + dz * dz) <= 1.0) {
    *rx = 0.5 * (m1->ox + m2->ox);
    *ry = 0.5 * (m1->oy + m2->oy);
    *rz = 0.5 * (m1->oz + m2->oz);
    return true;
  }
  return false;
}

static bool run_cd(int32_t n) {
  CdIRbt state, seen;
  cd_irbt_init(&state, n);
  cd_irbt_init(&seen, n);
  double *fpos = (double *)malloc((size_t)(n * 3) * sizeof(double));
  CdMotion *motions = (CdMotion *)malloc((size_t)n * sizeof(CdMotion));
  double *stk = (double *)malloc(256 * sizeof(double));
  int32_t stk_cap = 128;
  int32_t *red = (int32_t *)malloc((size_t)(n + 16) * sizeof(int32_t));
  int32_t red_cap = n + 16;
  int32_t total = 0;

  for (int32_t frame = 0; frame < 200; ++frame) {
    double tm = (double)frame / 10.0;
    for (int32_t i = 0; i < n; i += 2) {
      double s2 = sin(tm) * 2.0, c2 = cos(tm) * 2.0;
      double base = (double)(i * 3);
      fpos[i * 3] = tm; fpos[i * 3 + 1] = c2 + base; fpos[i * 3 + 2] = 10.0;
      if (i + 1 < n) {
        fpos[(i + 1) * 3] = tm; fpos[(i + 1) * 3 + 1] = s2 + base; fpos[(i + 1) * 3 + 2] = 10.0;
      }
    }
    seen.root = 0;
    seen.n_nodes = 0;
    for (int32_t i = 0; i < n; ++i) {
      bool wn = false;
      double ox = 0.0, oy = 0.0, oz = 0.0;
      double nx = fpos[i * 3], ny = fpos[i * 3 + 1], nz = fpos[i * 3 + 2];
      cd_irbt_put(&state, i, nx, ny, nz, &wn, &ox, &oy, &oz);
      bool wn2 = false;
      double dx = 0.0, dy = 0.0, dz = 0.0;
      cd_irbt_put(&seen, i, 1.0, 0.0, 0.0, &wn2, &dx, &dy, &dz);
      motions[i] = (CdMotion){ox, oy, oz, nx, ny, nz};
    }
    for (int32_t cur = cd_irbt_min(&state, state.root); cur; cur = cd_irbt_succ(&state, cur)) {
      if (!cd_irbt_find(&seen, state.nodes[cur].key)) {
        return false;
      }
    }
    CdVRbt vm, vsn;
    cd_vrbt_init(&vm, n * 3 + 16, n * 4 + 16);
    cd_vrbt_init(&vsn, 32, 1);
    for (int32_t mid = 0; mid < n; ++mid) {
      double x0 = motions[mid].ox, y0 = motions[mid].oy;
      double x1 = motions[mid].nx, y1 = motions[mid].ny;
      vsn.root = 0;
      vsn.n_nodes = 0;
      stk[0] = cd_voxel_coord(x0);
      stk[1] = cd_voxel_coord(y0);
      int32_t sp = 1;
      while (sp > 0) {
        --sp;
        double vx = stk[sp * 2], vy = stk[sp * 2 + 1];
        if (!cd_is_in_voxel(vx, vy, x0, y0, x1, y1)) continue;
        bool wn = false;
        cd_vrbt_put(&vsn, vx, vy, &wn);
        if (!wn) continue;
        bool wn_vm = false;
        int32_t vid = cd_vrbt_put(&vm, vx, vy, &wn_vm);
        cd_vrbt_append(&vm, vid, mid);
        if (sp + 8 > stk_cap) {
          stk_cap *= 2;
          stk = (double *)realloc(stk, (size_t)(stk_cap * 2) * sizeof(double));
        }
        double xm = vx - 2.0, xp = vx + 2.0, ym = vy - 2.0, yp = vy + 2.0;
        double *p = stk + sp * 2;
        p[0] = xp; p[1] = yp; p[2] = xp; p[3] = ym;
        p[4] = xm; p[5] = yp; p[6] = xm; p[7] = ym;
        p[8] = vx; p[9] = yp; p[10] = vx; p[11] = ym;
        p[12] = xp; p[13] = vy; p[14] = xm; p[15] = vy;
        sp += 8;
      }
    }
    int32_t nred = 0;
    int32_t cur = vm.root;
    if (cur) while (vm.nodes[cur].left) cur = vm.nodes[cur].left;
    while (cur) {
      if (vm.nodes[cur].count > 1) {
        if (nred >= red_cap) {
          red_cap *= 2;
          red = (int32_t *)realloc(red, (size_t)red_cap * sizeof(int32_t));
        }
        red[nred++] = cur;
      }
      if (vm.nodes[cur].right) {
        cur = vm.nodes[cur].right;
        while (vm.nodes[cur].left) cur = vm.nodes[cur].left;
      } else {
        int32_t p = vm.nodes[cur].parent;
        while (p && cur == vm.nodes[p].right) { cur = p; p = vm.nodes[p].parent; }
        cur = p;
      }
    }
    int32_t ccnt = 0;
    for (int32_t ri = 0; ri < nred; ++ri) {
      int32_t hd = vm.nodes[red[ri]].head;
      for (int32_t e1 = hd; e1; e1 = vm.list[e1].next) {
        int32_t m1 = vm.list[e1].mid;
        for (int32_t e2 = vm.list[e1].next; e2; e2 = vm.list[e2].next) {
          double rx = 0.0, ry = 0.0, rz = 0.0;
          if (cd_find_intersection(&motions[m1], &motions[vm.list[e2].mid], &rx, &ry, &rz)) {
            ccnt++;
          }
        }
      }
    }
    total += ccnt;
    cd_vrbt_free(&vm);
    cd_vrbt_free(&vsn);
  }
  free(red); free(stk); free(motions); free(fpos);
  cd_irbt_free(&seen); cd_irbt_free(&state);
  if (n == 1000 || n == 500) return total == 14484;
  if (n == 250) return total == 10830;
  if (n == 200) return total == 8655;
  if (n == 100) return total == 4305;
  if (n == 10) return total == 390;
  if (n == 2) return total == 42;
  return total > 0;
}

// 13. Havlak -- Matched CSR + Union-Find flat-arena C11 port
typedef struct {
  int32_t n_nodes, start_node, n_edges, ecap;
  int32_t *eu, *ev;
  int32_t *out_off, *out_dst, *in_off, *in_src;
} HavlakCfg;

static void havlak_cfg_init(HavlakCfg *c, int32_t ecap) {
  memset(c, 0, sizeof(*c));
  c->start_node = -1;
  c->ecap = ecap;
  c->eu = (int32_t *)malloc((size_t)ecap * sizeof(int32_t));
  c->ev = (int32_t *)malloc((size_t)ecap * sizeof(int32_t));
}

static void havlak_cfg_free(HavlakCfg *c) {
  free(c->eu); free(c->ev);
  free(c->out_off); free(c->out_dst); free(c->in_off); free(c->in_src);
}

static inline void havlak_cfg_create_node(HavlakCfg *c, int32_t id) {
  if (id + 1 > c->n_nodes) c->n_nodes = id + 1;
  if (c->start_node < 0) c->start_node = id;
}

static inline void havlak_cfg_add_edge(HavlakCfg *c, int32_t u, int32_t v) {
  havlak_cfg_create_node(c, u);
  havlak_cfg_create_node(c, v);
  if (c->n_edges >= c->ecap) {
    c->ecap *= 2;
    c->eu = (int32_t *)realloc(c->eu, (size_t)c->ecap * sizeof(int32_t));
    c->ev = (int32_t *)realloc(c->ev, (size_t)c->ecap * sizeof(int32_t));
  }
  c->eu[c->n_edges] = u;
  c->ev[c->n_edges] = v;
  c->n_edges++;
}

static void havlak_cfg_build_csr(HavlakCfg *c) {
  int32_t n = c->n_nodes, m = c->n_edges;
  free(c->out_off); free(c->out_dst); free(c->in_off); free(c->in_src);
  c->out_off = (int32_t *)calloc((size_t)(n + 1), sizeof(int32_t));
  c->in_off = (int32_t *)calloc((size_t)(n + 1), sizeof(int32_t));
  c->out_dst = (int32_t *)malloc((size_t)(m + 1) * sizeof(int32_t));
  c->in_src = (int32_t *)malloc((size_t)(m + 1) * sizeof(int32_t));
  for (int32_t i = 0; i < m; ++i) {
    c->out_off[c->eu[i] + 1]++;
    c->in_off[c->ev[i] + 1]++;
  }
  for (int32_t i = 0; i < n; ++i) {
    c->out_off[i + 1] += c->out_off[i];
    c->in_off[i + 1] += c->in_off[i];
  }
  int32_t *oc = (int32_t *)malloc((size_t)n * sizeof(int32_t));
  int32_t *ic = (int32_t *)malloc((size_t)n * sizeof(int32_t));
  memcpy(oc, c->out_off, (size_t)n * sizeof(int32_t));
  memcpy(ic, c->in_off, (size_t)n * sizeof(int32_t));
  for (int32_t i = 0; i < m; ++i) {
    c->out_dst[oc[c->eu[i]]++] = c->ev[i];
    c->in_src[ic[c->ev[i]]++] = c->eu[i];
  }
  free(oc); free(ic);
}

static int32_t havlak_build_diamond(HavlakCfg *c, int32_t s) {
  havlak_cfg_add_edge(c, s, s + 1);
  havlak_cfg_add_edge(c, s, s + 2);
  havlak_cfg_add_edge(c, s + 1, s + 3);
  havlak_cfg_add_edge(c, s + 2, s + 3);
  return s + 3;
}

static int32_t havlak_build_straight(HavlakCfg *c, int32_t s, int32_t n) {
  for (int32_t i = 0; i < n; ++i) havlak_cfg_add_edge(c, s + i, s + i + 1);
  return s + n;
}

static int32_t havlak_build_base_loop(HavlakCfg *c, int32_t from) {
  int32_t h = havlak_build_straight(c, from, 1);
  int32_t d1 = havlak_build_diamond(c, h);
  int32_t d11 = havlak_build_straight(c, d1, 1);
  int32_t d2 = havlak_build_diamond(c, d11);
  int32_t f = havlak_build_straight(c, d2, 1);
  havlak_cfg_add_edge(c, d2, d11);
  havlak_cfg_add_edge(c, d1, h);
  havlak_cfg_add_edge(c, f, from);
  return havlak_build_straight(c, f, 1);
}

typedef struct {
  int32_t n_loops, lcap, n_bbs, bcap;
  int32_t *parent, *header, *nesting, *bbs;
} HavlakLsg;

static void havlak_lsg_init(HavlakLsg *g, int32_t lcap, int32_t bcap) {
  g->n_loops = 1; g->lcap = lcap + 4; g->n_bbs = 0; g->bcap = bcap + 4;
  g->parent = (int32_t *)malloc((size_t)g->lcap * sizeof(int32_t));
  g->header = (int32_t *)malloc((size_t)g->lcap * sizeof(int32_t));
  g->nesting = (int32_t *)calloc((size_t)g->lcap, sizeof(int32_t));
  g->bbs = (int32_t *)malloc((size_t)g->bcap * sizeof(int32_t));
  g->parent[0] = -1;
  g->header[0] = -1;
}

static void havlak_lsg_free(HavlakLsg *g) {
  free(g->parent); free(g->header); free(g->nesting); free(g->bbs);
}

static inline int32_t havlak_lsg_new_loop(HavlakLsg *g, int32_t hdr, int32_t need_bb) {
  if (g->n_loops >= g->lcap) {
    g->lcap *= 2;
    g->parent = (int32_t *)realloc(g->parent, (size_t)g->lcap * sizeof(int32_t));
    g->header = (int32_t *)realloc(g->header, (size_t)g->lcap * sizeof(int32_t));
    g->nesting = (int32_t *)realloc(g->nesting, (size_t)g->lcap * sizeof(int32_t));
  }
  if (g->n_bbs + need_bb + 2 >= g->bcap) {
    while (g->n_bbs + need_bb + 2 >= g->bcap) g->bcap *= 2;
    g->bbs = (int32_t *)realloc(g->bbs, (size_t)g->bcap * sizeof(int32_t));
  }
  int32_t id = g->n_loops++;
  g->parent[id] = 0; g->header[id] = hdr; g->nesting[id] = 0;
  if (hdr >= 0) g->bbs[g->n_bbs++] = hdr;
  return id;
}

static inline int32_t havlak_uf_find(int32_t *par, int32_t x) {
  int32_t r = x;
  while (par[r] != r) r = par[r];
  while (par[x] != r) { int32_t nx = par[x]; par[x] = r; x = nx; }
  return r;
}

static void havlak_find_loops(const HavlakCfg *cfg, HavlakLsg *lsg) {
  int32_t size = cfg->n_nodes;
  if (cfg->start_node < 0 || size == 0) return;
  int32_t ecap = cfg->n_edges * 2 + 32;
  size_t total_ints = (size_t)size * 11 + (size_t)ecap * 2 + 16;
  int32_t *buf = (int32_t *)malloc(total_ints * sizeof(int32_t));
  int32_t *num = buf;
  int32_t *hdr = num + size;
  int32_t *type = hdr + size;
  int32_t *last = type + size;
  int32_t *par = last + size;
  int32_t *bb = par + size;
  int32_t *lp = bb + size;
  int32_t *bph = lp + size;
  int32_t *nbh = bph + size;
  int32_t *pool = nbh + size;
  int32_t *pstamp = pool + size;
  int32_t *ev = pstamp + size;
  int32_t *en = ev + ecap;
  int32_t en_cnt = 1;

  for (int32_t i = 0; i < size; ++i) {
    num[i] = -1; hdr[i] = 0; type[i] = 1; last[i] = 0;
    par[i] = i; bb[i] = -1; lp[i] = 0; bph[i] = 0; nbh[i] = 0; pstamp[i] = 0;
  }
  int32_t cur_dfs = 0, sp = 0;
  int32_t *dfs_u = pool, *dfs_ei = pstamp;
  num[cfg->start_node] = cur_dfs;
  bb[cur_dfs] = cfg->start_node;
  dfs_u[0] = cfg->start_node;
  dfs_ei[0] = cfg->out_off[cfg->start_node];
  sp = 1;
  while (sp > 0) {
    int32_t u = dfs_u[sp - 1];
    int32_t ei = dfs_ei[sp - 1];
    int32_t end = cfg->out_off[u + 1];
    if (ei < end) {
      dfs_ei[sp - 1] = ei + 1;
      int32_t v = cfg->out_dst[ei];
      if (num[v] == -1) {
        ++cur_dfs;
        num[v] = cur_dfs;
        bb[cur_dfs] = v;
        dfs_u[sp] = v;
        dfs_ei[sp] = cfg->out_off[v];
        ++sp;
      }
    } else {
      last[num[u]] = cur_dfs;
      --sp;
    }
  }
  memset(pstamp, 0, (size_t)size * sizeof(int32_t));

  for (int32_t w = 0; w < size; ++w) {
    int32_t node_w = bb[w];
    if (node_w < 0) { type[w] = 5; continue; }
    for (int32_t ei = cfg->in_off[node_w]; ei < cfg->in_off[node_w + 1]; ++ei) {
      int32_t v = num[cfg->in_src[ei]];
      if (v < 0) continue;
      if (v >= w && v <= last[w]) {
        ev[en_cnt] = v; en[en_cnt] = bph[w]; bph[w] = en_cnt++;
      } else {
        ev[en_cnt] = v; en[en_cnt] = nbh[w]; nbh[w] = en_cnt++;
      }
    }
  }

  int32_t epoch = 0;
  for (int32_t w = size - 1; w >= 0; --w) {
    int32_t bpe = bph[w];
    if (!bpe || bb[w] < 0) continue;
    int32_t pe = ++epoch;
    int32_t plen = 0;
    for (int32_t e = bpe; e; e = en[e]) {
      int32_t v = ev[e];
      if (v != w) {
        int32_t r = havlak_uf_find(par, v);
        if (pstamp[r] != pe) { pstamp[r] = pe; pool[plen++] = r; }
      } else {
        type[w] = 3;
      }
    }
    if (plen > 0) type[w] = 2;
    int32_t last_w = last[w];
    for (int32_t wi = 0; wi < plen; ++wi) {
      int32_t x = pool[wi];
      for (int32_t e = nbh[x]; e; e = en[e]) {
        int32_t ydash = havlak_uf_find(par, ev[e]);
        if (!(ydash >= w && ydash <= last_w)) {
          type[w] = 4;
          ev[en_cnt] = ydash; en[en_cnt] = nbh[w]; nbh[w] = en_cnt++;
        } else if (ydash != w && pstamp[ydash] != pe) {
          pstamp[ydash] = pe;
          pool[plen++] = ydash;
        }
      }
    }
    if (plen > 0 || type[w] == 3) {
      int32_t lid = havlak_lsg_new_loop(lsg, bb[w], plen);
      lp[w] = lid + 1;
      for (int32_t i = 0; i < plen; ++i) {
        int32_t nd = pool[i];
        hdr[nd] = w; par[nd] = w;
        if (lp[nd]) lsg->parent[lp[nd] - 1] = lid;
        else lsg->bbs[lsg->n_bbs++] = bb[nd];
      }
    }
  }
  free(buf);
}

static inline int32_t havlak_bc_chk(int32_t i, int32_t n) {
  if (__builtin_expect((uint32_t)i >= (uint32_t)n, 0)) __builtin_trap();
  return i;
}
#define HAVLAK_BC_GET(a, i, n) ((a)[havlak_bc_chk((i), (n))])
#define HAVLAK_BC_SET(a, i, n, v) ((a)[havlak_bc_chk((i), (n))] = (v))

static inline int32_t havlak_uf_find_bc(int32_t *par, int32_t sz, int32_t x) {
  int32_t r = x;
  while (HAVLAK_BC_GET(par, r, sz) != r) r = HAVLAK_BC_GET(par, r, sz);
  while (HAVLAK_BC_GET(par, x, sz) != r) {
    int32_t nx = HAVLAK_BC_GET(par, x, sz);
    HAVLAK_BC_SET(par, x, sz, r);
    x = nx;
  }
  return r;
}

static void havlak_find_loops_bc(const HavlakCfg *cfg, HavlakLsg *lsg) {
  int32_t size = cfg->n_nodes;
  if (cfg->start_node < 0 || size == 0) return;
  int32_t ecap = cfg->n_edges * 2 + 32;
  int32_t ocap = cfg->n_edges;
  size_t total_ints = (size_t)size * 11 + (size_t)ecap * 2 + 16;
  int32_t *buf = (int32_t *)malloc(total_ints * sizeof(int32_t));
  int32_t *num = buf;
  int32_t *hdr = num + size;
  int32_t *type = hdr + size;
  int32_t *last = type + size;
  int32_t *par = last + size;
  int32_t *bb = par + size;
  int32_t *lp = bb + size;
  int32_t *bph = lp + size;
  int32_t *nbh = bph + size;
  int32_t *pool = nbh + size;
  int32_t *pstamp = pool + size;
  int32_t *ev = pstamp + size;
  int32_t *en = ev + ecap;
  int32_t en_cnt = 1;

  for (int32_t i = 0; i < size; ++i) {
    num[i] = -1; hdr[i] = 0; type[i] = 1; last[i] = 0;
    par[i] = i; bb[i] = -1; lp[i] = 0; bph[i] = 0; nbh[i] = 0; pstamp[i] = 0;
  }
  int32_t cur_dfs = 0, sp = 0;
  int32_t *dfs_u = pool, *dfs_ei = pstamp;
  HAVLAK_BC_SET(num, cfg->start_node, size, cur_dfs);
  HAVLAK_BC_SET(bb, cur_dfs, size, cfg->start_node);
  HAVLAK_BC_SET(dfs_u, 0, size, cfg->start_node);
  HAVLAK_BC_SET(dfs_ei, 0, size, HAVLAK_BC_GET(cfg->out_off, cfg->start_node, size + 1));
  sp = 1;
  while (sp > 0) {
    int32_t u = HAVLAK_BC_GET(dfs_u, sp - 1, size);
    int32_t ei = HAVLAK_BC_GET(dfs_ei, sp - 1, size);
    int32_t end = HAVLAK_BC_GET(cfg->out_off, u + 1, size + 1);
    if (ei < end) {
      HAVLAK_BC_SET(dfs_ei, sp - 1, size, ei + 1);
      int32_t v = HAVLAK_BC_GET(cfg->out_dst, ei, ocap);
      if (HAVLAK_BC_GET(num, v, size) == -1) {
        ++cur_dfs;
        HAVLAK_BC_SET(num, v, size, cur_dfs);
        HAVLAK_BC_SET(bb, cur_dfs, size, v);
        HAVLAK_BC_SET(dfs_u, sp, size, v);
        HAVLAK_BC_SET(dfs_ei, sp, size, HAVLAK_BC_GET(cfg->out_off, v, size + 1));
        ++sp;
      }
    } else {
      HAVLAK_BC_SET(last, HAVLAK_BC_GET(num, u, size), size, cur_dfs);
      --sp;
    }
  }
  memset(pstamp, 0, (size_t)size * sizeof(int32_t));

  for (int32_t w = 0; w < size; ++w) {
    int32_t node_w = bb[w];
    if (node_w < 0) { type[w] = 5; continue; }
    int32_t ie = HAVLAK_BC_GET(cfg->in_off, node_w + 1, size + 1);
    for (int32_t ei = HAVLAK_BC_GET(cfg->in_off, node_w, size + 1); ei < ie; ++ei) {
      int32_t v = HAVLAK_BC_GET(num, HAVLAK_BC_GET(cfg->in_src, ei, ocap), size);
      if (v < 0) continue;
      if (v >= w && v <= last[w]) {
        HAVLAK_BC_SET(ev, en_cnt, ecap, v);
        HAVLAK_BC_SET(en, en_cnt, ecap, bph[w]);
        bph[w] = en_cnt++;
      } else {
        HAVLAK_BC_SET(ev, en_cnt, ecap, v);
        HAVLAK_BC_SET(en, en_cnt, ecap, nbh[w]);
        nbh[w] = en_cnt++;
      }
    }
  }

  int32_t epoch = 0;
  for (int32_t w = size - 1; w >= 0; --w) {
    int32_t bpe = bph[w];
    if (!bpe || bb[w] < 0) continue;
    int32_t pe = ++epoch;
    int32_t plen = 0;
    for (int32_t e = bpe; e; e = HAVLAK_BC_GET(en, e, ecap)) {
      int32_t v = HAVLAK_BC_GET(ev, e, ecap);
      if (v != w) {
        int32_t r = havlak_uf_find_bc(par, size, v);
        if (HAVLAK_BC_GET(pstamp, r, size) != pe) {
          HAVLAK_BC_SET(pstamp, r, size, pe);
          HAVLAK_BC_SET(pool, plen++, size, r);
        }
      } else {
        type[w] = 3;
      }
    }
    if (plen > 0) type[w] = 2;
    int32_t last_w = last[w];
    for (int32_t wi = 0; wi < plen; ++wi) {
      int32_t x = HAVLAK_BC_GET(pool, wi, size);
      for (int32_t e = HAVLAK_BC_GET(nbh, x, size); e; e = HAVLAK_BC_GET(en, e, ecap)) {
        int32_t ydash = havlak_uf_find_bc(par, size, HAVLAK_BC_GET(ev, e, ecap));
        if (!(ydash >= w && ydash <= last_w)) {
          type[w] = 4;
          HAVLAK_BC_SET(ev, en_cnt, ecap, ydash);
          HAVLAK_BC_SET(en, en_cnt, ecap, nbh[w]);
          nbh[w] = en_cnt++;
        } else if (ydash != w && HAVLAK_BC_GET(pstamp, ydash, size) != pe) {
          HAVLAK_BC_SET(pstamp, ydash, size, pe);
          HAVLAK_BC_SET(pool, plen++, size, ydash);
        }
      }
    }
    if (plen > 0 || type[w] == 3) {
      int32_t lid = havlak_lsg_new_loop(lsg, bb[w], plen);
      lp[w] = lid + 1;
      for (int32_t i = 0; i < plen; ++i) {
        int32_t nd = HAVLAK_BC_GET(pool, i, size);
        HAVLAK_BC_SET(hdr, nd, size, w);
        HAVLAK_BC_SET(par, nd, size, w);
        int32_t lnd = HAVLAK_BC_GET(lp, nd, size);
        if (lnd) HAVLAK_BC_SET(lsg->parent, lnd - 1, lsg->lcap, lid);
        else HAVLAK_BC_SET(lsg->bbs, lsg->n_bbs++, lsg->bcap, HAVLAK_BC_GET(bb, nd, size));
      }
    }
  }
  free(buf);
}

static bool run_havlak_impl(int32_t inner, bool bounds_checked) {
  HavlakCfg c1, c2;
  havlak_cfg_init(&c1, 32);
  havlak_cfg_create_node(&c1, 0);
  havlak_build_base_loop(&c1, 0);
  havlak_cfg_create_node(&c1, 1);
  havlak_cfg_add_edge(&c1, 0, 2);
  havlak_cfg_build_csr(&c1);

  havlak_cfg_init(&c2, 7840);
  havlak_cfg_create_node(&c2, 0);
  havlak_build_base_loop(&c2, 0);
  havlak_cfg_create_node(&c2, 1);
  havlak_cfg_add_edge(&c2, 0, 2);
  int32_t n = 2;
  for (int32_t p = 0; p < 10; ++p) {
    int32_t n1 = n + 1;
    havlak_cfg_create_node(&c2, n1);
    havlak_cfg_add_edge(&c2, 2, n1);
    int32_t cur = n1;
    for (int32_t i = 0; i < 10; ++i) {
      int32_t top = cur;
      cur = havlak_build_straight(&c2, cur, 1);
      for (int32_t j = 0; j < 5; ++j) cur = havlak_build_base_loop(&c2, cur);
      int32_t btm = havlak_build_straight(&c2, cur, 1);
      havlak_cfg_add_edge(&c2, cur, top);
      cur = btm;
    }
    havlak_cfg_add_edge(&c2, cur, 1);
    n = cur;
  }
  havlak_cfg_build_csr(&c2);

  HavlakLsg lsg;
  havlak_lsg_init(&lsg, 1608 + inner * 3, 12000 + inner * 10);
  if (bounds_checked) {
    for (int32_t i = 0; i < inner; ++i) havlak_find_loops_bc(&c1, &lsg);
    havlak_find_loops_bc(&c2, &lsg);
  } else {
    for (int32_t i = 0; i < inner; ++i) havlak_find_loops(&c1, &lsg);
    havlak_find_loops(&c2, &lsg);
  }
  int32_t chk = 0;
  for (int32_t i = 0; i < 50; ++i) {
    HavlakLsg tmp;
    havlak_lsg_init(&tmp, 1608, 12000);
    if (bounds_checked) havlak_find_loops_bc(&c2, &tmp);
    else havlak_find_loops(&c2, &tmp);
    chk += tmp.n_loops;
    havlak_lsg_free(&tmp);
  }
  for (int32_t i = 1; i < lsg.n_loops; ++i) {
    int32_t d = 0, p = lsg.parent[i];
    while (p > 0) { ++d; p = lsg.parent[p]; }
    lsg.nesting[i] = d + 1;
  }
  bool expected = (inner == 15000) ? (lsg.n_loops == 46602)
                : (inner == 1500)  ? (lsg.n_loops == 6102)
                : (inner == 150)   ? (lsg.n_loops == 2052)
                : (inner == 15)    ? (lsg.n_loops == 1647)
                : (inner == 1)     ? (lsg.n_loops == 1605)
                : (lsg.n_loops > 0);
  bool ok = (chk == 80100) && (c2.n_nodes == 5213) && expected;
  havlak_lsg_free(&lsg);
  havlak_cfg_free(&c2);
  havlak_cfg_free(&c1);
  return ok;
}

static bool run_havlak(int32_t inner) { return run_havlak_impl(inner, false); }
static bool run_havlak_bc(int32_t inner) { return run_havlak_impl(inner, true); }

// 14. Json -- Matched flat-arena JsonPureStringParser + 32-slot HashIndexTable
typedef struct {
  uint8_t *tags;
  int32_t *node_a, *node_b;
  int32_t n_nodes, ncap;
  char *strbuf;
  int32_t *str_off, *str_len;
  int32_t n_strs, scap, sbuf_pos, sbuf_cap;
  int32_t *elems;
  int32_t n_elems, ecap;
  int32_t *okv;
  int32_t n_okv, kcap;
  int32_t *ometa_a, *ometa_b;
  uint8_t *oht;
  int32_t n_objs, ocap;
  int32_t root;
} AwfyJsonDom;

static void awfy_jdom_init(AwfyJsonDom *d, size_t n) {
  int32_t nc = (int32_t)(n >> 2); if (nc < 64) nc = 64;
  int32_t sc = (int32_t)(n >> 3); if (sc < 64) sc = 64;
  d->ncap = nc; d->n_nodes = 0;
  d->tags = (uint8_t *)malloc((size_t)nc);
  d->node_a = (int32_t *)malloc((size_t)nc * sizeof(int32_t));
  d->node_b = (int32_t *)malloc((size_t)nc * sizeof(int32_t));
  d->scap = sc; d->n_strs = 0;
  d->sbuf_cap = (int32_t)(n + 64); d->sbuf_pos = 0;
  d->strbuf = (char *)malloc((size_t)d->sbuf_cap);
  d->str_off = (int32_t *)malloc((size_t)sc * sizeof(int32_t));
  d->str_len = (int32_t *)malloc((size_t)sc * sizeof(int32_t));
  d->ecap = sc; d->n_elems = 0;
  d->elems = (int32_t *)malloc((size_t)sc * sizeof(int32_t));
  d->kcap = sc; d->n_okv = 0;
  d->okv = (int32_t *)malloc((size_t)(sc * 2) * sizeof(int32_t));
  d->ocap = sc >> 1; if (d->ocap < 32) d->ocap = 32; d->n_objs = 0;
  d->ometa_a = (int32_t *)malloc((size_t)d->ocap * sizeof(int32_t));
  d->ometa_b = (int32_t *)malloc((size_t)d->ocap * sizeof(int32_t));
  d->oht = (uint8_t *)calloc((size_t)(d->ocap * 32), 1);
  d->root = -1;
}

static void awfy_jdom_free(AwfyJsonDom *d) {
  free(d->tags); free(d->node_a); free(d->node_b);
  free(d->strbuf); free(d->str_off); free(d->str_len);
  free(d->elems); free(d->okv); free(d->ometa_a); free(d->ometa_b); free(d->oht);
}

static inline int32_t awfy_jdom_add_node(AwfyJsonDom *d, uint8_t tag, int32_t a, int32_t b) {
  if (d->n_nodes >= d->ncap) {
    d->ncap *= 2;
    d->tags = (uint8_t *)realloc(d->tags, (size_t)d->ncap);
    d->node_a = (int32_t *)realloc(d->node_a, (size_t)d->ncap * sizeof(int32_t));
    d->node_b = (int32_t *)realloc(d->node_b, (size_t)d->ncap * sizeof(int32_t));
  }
  int32_t id = d->n_nodes++;
  d->tags[id] = tag; d->node_a[id] = a; d->node_b[id] = b;
  return id;
}

static inline int32_t awfy_jdom_add_str(AwfyJsonDom *d, const char *p, int32_t len) {
  if (d->n_strs >= d->scap) {
    d->scap *= 2;
    d->str_off = (int32_t *)realloc(d->str_off, (size_t)d->scap * sizeof(int32_t));
    d->str_len = (int32_t *)realloc(d->str_len, (size_t)d->scap * sizeof(int32_t));
  }
  if (d->sbuf_pos + len > d->sbuf_cap) {
    while (d->sbuf_pos + len > d->sbuf_cap) d->sbuf_cap *= 2;
    d->strbuf = (char *)realloc(d->strbuf, (size_t)d->sbuf_cap);
  }
  int32_t id = d->n_strs++;
  d->str_off[id] = d->sbuf_pos; d->str_len[id] = len;
  memcpy(d->strbuf + d->sbuf_pos, p, (size_t)len);
  d->sbuf_pos += len;
  return id;
}

typedef struct { int32_t kind, base, ksid; } AwfyJFrame;
typedef struct { int32_t ksid, vnd; } AwfyJItem;

static void awfy_parse_json(const char *s, size_t n, AwfyJsonDom *d) {
  awfy_jdom_init(d, n);
  AwfyJFrame *frames = (AwfyJFrame *)malloc(128 * sizeof(AwfyJFrame));
  int32_t fcap = 128, fsp = 0;
  AwfyJItem *items = (AwfyJItem *)malloc(512 * sizeof(AwfyJItem));
  int32_t icap = 512, isp = 0;
  size_t pos = 0;
  int32_t line = 1, line_off = -1;
  int32_t st = 0, last_nd = -1;

  for (;;) {
    if (st == 0) {
      while (pos < n && (uint8_t)s[pos] <= 32) {
        char c = s[pos];
        if (c == ' ' || c == '\t' || c == '\r') pos++;
        else if (c == '\n') { line++; line_off = (int32_t)pos; pos++; }
        else break;
      }
      if (pos >= n) break;
      uint8_t ch = (uint8_t)s[pos];
      if (ch == '"') {
        size_t start = ++pos;
        while (pos < n) {
          uint8_t b = (uint8_t)s[pos];
          if (b == '"' || b == '\\' || b < 0x20) break;
          pos++;
        }
        if (pos >= n || s[pos] != '"') break;
        int32_t sid = awfy_jdom_add_str(d, s + start, (int32_t)(pos - start));
        pos++;
        last_nd = awfy_jdom_add_node(d, 3, sid, 0);
        st = 2;
      } else if (ch == '-' || (ch >= '0' && ch <= '9')) {
        size_t start = pos;
        if (s[pos] == '-') pos++;
        while (pos < n && s[pos] >= '0' && s[pos] <= '9') pos++;
        if (pos < n && s[pos] == '.') { pos++; while (pos < n && s[pos] >= '0' && s[pos] <= '9') pos++; }
        if (pos < n && (s[pos] == 'e' || s[pos] == 'E')) {
          pos++;
          if (pos < n && (s[pos] == '+' || s[pos] == '-')) pos++;
          while (pos < n && s[pos] >= '0' && s[pos] <= '9') pos++;
        }
        int32_t sid = awfy_jdom_add_str(d, s + start, (int32_t)(pos - start));
        last_nd = awfy_jdom_add_node(d, 4, sid, 0);
        st = 2;
      } else if (ch == '{') {
        if (fsp >= fcap) { fcap *= 2; frames = (AwfyJFrame *)realloc(frames, (size_t)fcap * sizeof(AwfyJFrame)); }
        frames[fsp++] = (AwfyJFrame){2, isp, 0};
        pos++; st = 1;
      } else if (ch == '[') {
        if (fsp >= fcap) { fcap *= 2; frames = (AwfyJFrame *)realloc(frames, (size_t)fcap * sizeof(AwfyJFrame)); }
        frames[fsp++] = (AwfyJFrame){1, isp, 0};
        pos++; st = 0;
      } else if (ch == 't' && pos + 4 <= n && memcmp(s + pos, "true", 4) == 0) {
        pos += 4; last_nd = awfy_jdom_add_node(d, 1, 0, 0); st = 2;
      } else if (ch == 'f' && pos + 5 <= n && memcmp(s + pos, "false", 5) == 0) {
        pos += 5; last_nd = awfy_jdom_add_node(d, 2, 0, 0); st = 2;
      } else if (ch == 'n' && pos + 4 <= n && memcmp(s + pos, "null", 4) == 0) {
        pos += 4; last_nd = awfy_jdom_add_node(d, 0, 0, 0); st = 2;
      } else if (ch == ']' && fsp > 0 && frames[fsp - 1].kind == 1 && isp == frames[fsp - 1].base) {
        fsp--; pos++;
        last_nd = awfy_jdom_add_node(d, 5, d->n_elems, 0);
        st = 2;
      } else break;
    } else if (st == 1) {
      while (pos < n && (uint8_t)s[pos] <= 32) {
        char c = s[pos];
        if (c == ' ' || c == '\t' || c == '\r') pos++;
        else if (c == '\n') { line++; line_off = (int32_t)pos; pos++; }
        else break;
      }
      if (pos >= n) break;
      uint8_t ch = (uint8_t)s[pos];
      if (ch == '"') {
        size_t start = ++pos;
        while (pos < n && s[pos] != '"' && s[pos] != '\\' && (uint8_t)s[pos] >= 0x20) pos++;
        if (pos >= n || s[pos] != '"') break;
        int32_t sid = awfy_jdom_add_str(d, s + start, (int32_t)(pos - start));
        pos++;
        frames[fsp - 1].ksid = sid;
        while (pos < n && (uint8_t)s[pos] <= 32) pos++;
        if (pos >= n || s[pos] != ':') break;
        pos++; st = 0;
      } else if (ch == '}' && fsp > 0 && isp == frames[fsp - 1].base) {
        fsp--; pos++;
        int32_t oid = d->n_objs++;
        if (oid >= d->ocap) {
          int32_t old = d->ocap; d->ocap *= 2;
          d->ometa_a = (int32_t *)realloc(d->ometa_a, (size_t)d->ocap * sizeof(int32_t));
          d->ometa_b = (int32_t *)realloc(d->ometa_b, (size_t)d->ocap * sizeof(int32_t));
          d->oht = (uint8_t *)realloc(d->oht, (size_t)(d->ocap * 32));
          memset(d->oht + old * 32, 0, (size_t)(old * 32));
        }
        d->ometa_a[oid] = d->n_okv; d->ometa_b[oid] = 0;
        last_nd = awfy_jdom_add_node(d, 6, oid, 0);
        st = 2;
      } else break;
    } else {
      while (pos < n && (uint8_t)s[pos] <= 32) {
        char c = s[pos];
        if (c == ' ' || c == '\t' || c == '\r') pos++;
        else if (c == '\n') { line++; line_off = (int32_t)pos; pos++; }
        else break;
      }
      if (pos >= n) { if (fsp == 0) d->root = last_nd; break; }
      if (fsp == 0) break;
      if (isp >= icap) { icap *= 2; items = (AwfyJItem *)realloc(items, (size_t)icap * sizeof(AwfyJItem)); }
      AwfyJFrame *fr = &frames[fsp - 1];
      items[isp++] = (AwfyJItem){fr->ksid, last_nd};
      uint8_t ch = (uint8_t)s[pos];
      if (fr->kind == 1) {
        if (ch == ',') { pos++; st = 0; }
        else if (ch == ']') {
          int32_t cnt = isp - fr->base;
          int32_t els = d->n_elems;
          if (els + cnt > d->ecap) {
            while (els + cnt > d->ecap) d->ecap *= 2;
            d->elems = (int32_t *)realloc(d->elems, (size_t)d->ecap * sizeof(int32_t));
          }
          for (int32_t i = 0; i < cnt; ++i) d->elems[els + i] = items[fr->base + i].vnd;
          d->n_elems = els + cnt;
          isp = fr->base; fsp--; pos++;
          last_nd = awfy_jdom_add_node(d, 5, els, cnt);
          st = 2;
        } else break;
      } else {
        if (ch == ',') { pos++; st = 1; }
        else if (ch == '}') {
          int32_t cnt = isp - fr->base;
          int32_t oid = d->n_objs++;
          if (oid >= d->ocap) {
            int32_t old = d->ocap; d->ocap *= 2;
            d->ometa_a = (int32_t *)realloc(d->ometa_a, (size_t)d->ocap * sizeof(int32_t));
            d->ometa_b = (int32_t *)realloc(d->ometa_b, (size_t)d->ocap * sizeof(int32_t));
            d->oht = (uint8_t *)realloc(d->oht, (size_t)(d->ocap * 32));
            memset(d->oht + old * 32, 0, (size_t)(old * 32));
          }
          int32_t kvs = d->n_okv;
          if (kvs + cnt > d->kcap) {
            while (kvs + cnt > d->kcap) d->kcap *= 2;
            d->okv = (int32_t *)realloc(d->okv, (size_t)(d->kcap * 2) * sizeof(int32_t));
          }
          uint8_t *ht = d->oht + oid * 32;
          for (int32_t i = 0; i < cnt; ++i) {
            int32_t ksid = items[fr->base + i].ksid;
            d->okv[(kvs + i) * 2] = ksid;
            d->okv[(kvs + i) * 2 + 1] = items[fr->base + i].vnd;
            int32_t slot = (d->str_len[ksid] * 1402589) & 31;
            if (i < 255) ht[slot] = (uint8_t)(i + 1);
          }
          d->n_okv = kvs + cnt;
          d->ometa_a[oid] = kvs; d->ometa_b[oid] = cnt;
          isp = fr->base; fsp--; pos++;
          last_nd = awfy_jdom_add_node(d, 6, oid, cnt);
          st = 2;
        } else break;
      }
    }
  }
  (void)line; (void)line_off;
  free(items); free(frames);
}

static int32_t awfy_jdom_obj_get(const AwfyJsonDom *d, int32_t id, const char *name) {
  int32_t nlen = (int32_t)strlen(name);
  int32_t oid = d->node_a[id];
  int32_t kvs = d->ometa_a[oid], cnt = d->ometa_b[oid];
  int32_t slot = (nlen * 1402589) & 31;
  int32_t h = (int32_t)d->oht[oid * 32 + slot] - 1;
  if (h >= 0 && h < cnt) {
    int32_t ksid = d->okv[(kvs + h) * 2];
    if (d->str_len[ksid] == nlen &&
        memcmp(d->strbuf + d->str_off[ksid], name, (size_t)nlen) == 0) {
      return d->okv[(kvs + h) * 2 + 1];
    }
  }
  for (int32_t i = cnt - 1; i >= 0; --i) {
    int32_t ksid = d->okv[(kvs + i) * 2];
    if (d->str_len[ksid] == nlen &&
        memcmp(d->strbuf + d->str_off[ksid], name, (size_t)nlen) == 0) {
      return d->okv[(kvs + i) * 2 + 1];
    }
  }
  return -1;
}

static bool run_json(int32_t inner) {
  bool ok = true;
  for (int32_t it = 0; it < inner; ++it) {
    AwfyJsonDom dom;
    awfy_parse_json(AWFY_RAP_JSON, AWFY_RAP_JSON_LEN, &dom);
    bool v = false;
    if (dom.root >= 0 && dom.tags[dom.root] == 6) {
      int32_t head = awfy_jdom_obj_get(&dom, dom.root, "head");
      int32_t ops = awfy_jdom_obj_get(&dom, dom.root, "operations");
      v = (head >= 0 && dom.tags[head] == 6 &&
           ops >= 0 && dom.tags[ops] == 5 && dom.node_b[ops] == 156);
    }
    awfy_jdom_free(&dom);
    ok = ok && v;
  }
  return ok;
}

// Diagnostic microbenchmarks (overflow-check & auto-vectorization fairness bounds)
__attribute__((noinline))
static int64_t micro_int_loop_core(int64_t n, int64_t x0) {
  int64_t x = x0;
  int64_t acc = 0;
  for (int64_t i = 0; i < n; ++i) {
    x = (x * 48271LL + 12345LL) & 0x3fffffffLL;
    acc += (x ^ (i * 3LL));
  }
  return acc;
}

static bool run_micro_int_loop(int32_t inner) {
  volatile int64_t vn = (int64_t)inner;
  volatile int64_t vx0 = 1234567LL;
  int64_t chk = micro_int_loop_core(vn, vx0);
  return inner == 50000000 ? (chk == 26842625133000448LL) : (chk != 0);
}

__attribute__((noinline))
static int64_t micro_arr_xform_core(int32_t *a, int64_t n, int64_t reps) {
  for (int64_t r = 0; r < reps; ++r) {
    for (int64_t i = 0; i < n; ++i) {
      int32_t v = a[i];
      a[i] = (int32_t)(((v * 3 + 7) ^ (int32_t)(i * 13)) & 0x3fffffff);
    }
  }
  int64_t sum = 0;
  for (int64_t i = 0; i < n; ++i) sum += a[i];
  return sum;
}

static bool run_micro_arr_xform(int32_t reps) {
  const int64_t n = 1000000LL;
  int32_t *a = (int32_t *)malloc((size_t)n * sizeof(int32_t));
  for (int64_t i = 0; i < n; ++i) a[i] = (int32_t)(i & 1023);
  int64_t chk = micro_arr_xform_core(a, n, (int64_t)reps);
  free(a);
  return reps == 100 ? (chk == 536238367997536LL) : (chk != 0);
}

static bool dispatch(const char *name, int32_t inner) {
  if (strcmp(name, "Richards") == 0) return run_richards(inner);
  if (strcmp(name, "DeltaBlue") == 0) return run_deltablue(inner);
  if (strcmp(name, "NBody") == 0) return run_nbody(inner);
  if (strcmp(name, "Mandelbrot") == 0) return run_mandelbrot(inner);
  if (strcmp(name, "Sieve") == 0) return run_sieve(inner);
  if (strcmp(name, "Queens") == 0) return run_queens(inner);
  if (strcmp(name, "Permute") == 0) return run_permute(inner);
  if (strcmp(name, "PermuteNoFold") == 0) return run_permute_nofold(inner);
  if (strcmp(name, "Towers") == 0) return run_towers(inner);
  if (strcmp(name, "Bounce") == 0) return run_bounce(inner);
  if (strcmp(name, "List") == 0) return run_list(inner);
  if (strcmp(name, "Storage") == 0) return run_storage(inner);
  if (strcmp(name, "StorageArena") == 0) return run_storage_arena(inner, true);
  if (strcmp(name, "StorageArenaUnzero") == 0) return run_storage_arena(inner, false);
  if (strcmp(name, "CD") == 0) return run_cd(inner);
  if (strcmp(name, "Havlak") == 0) return run_havlak(inner);
  if (strcmp(name, "HavlakBC") == 0) return run_havlak_bc(inner);
  if (strcmp(name, "Json") == 0) return run_json(inner);
  if (strcmp(name, "MicroIntLoop") == 0) return run_micro_int_loop(inner);
  if (strcmp(name, "MicroArrXform") == 0) return run_micro_arr_xform(inner);
  return false;
}

static int64_t now_us(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (int64_t)ts.tv_sec * 1000000LL + (int64_t)(ts.tv_nsec / 1000LL);
}

static int cmp_i64(const void *a, const void *b) {
  int64_t x = *(const int64_t *)a;
  int64_t y = *(const int64_t *)b;
  return (x > y) - (x < y);
}

int main(int argc, char **argv) {
  if (argc < 4) return 2;
  const char *name = argv[1];
  int32_t outer = atoi(argv[2]);
  int32_t inner = atoi(argv[3]);
  for (int w = 0; w < 3; ++w) {
    if (!dispatch(name, inner)) return 3;
  }
  int64_t *ts = (int64_t *)malloc((size_t)outer * sizeof(int64_t));
  bool ok = true;
  for (int32_t i = 0; i < outer; ++i) {
    int64_t t0 = now_us();
    bool r = dispatch(name, inner);
    int64_t t1 = now_us();
    ok = ok && r;
    ts[i] = t1 - t0;
  }
  qsort(ts, (size_t)outer, sizeof(int64_t), cmp_i64);
  printf("RESULT %s median_us=%lld min_us=%lld verify=%s\n",
         name, (long long)ts[outer / 2], (long long)ts[0], ok ? "OK" : "FAIL");
  free(ts);
  return ok ? 0 : 1;
}
