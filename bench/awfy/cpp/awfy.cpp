// Self-contained faithful C++17 implementation of the 11 Are We Fast Yet benchmarks
// (adapted from smarr/are-we-fast-yet/benchmarks/C++, MIT license).
// Compile: clang++ -O3 -ffp-contract=off -std=c++17 bench/awfy/cpp/awfy.cpp -o awfy_cpp

#include <algorithm>
#include <array>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstdlib>
#include <iostream>
#include <memory>
#include <string>
#include <vector>

struct SomRandom {
  int32_t seed = 74755;
  int32_t next() {
    seed = ((seed * 1309) + 13849) & 65535;
    return seed;
  }
};

// 1. Mandelbrot
static bool run_mandelbrot(int32_t size) {
  int32_t sum = 0, byte_acc = 0, bit_num = 0;
  for (int32_t y = 0; y < size; ++y) {
    const double ci = (2.0 * y / size) - 1.0;
    for (int32_t x = 0; x < size; ++x) {
      double zrzr = 0.0, zi = 0.0, zizi = 0.0;
      const double cr = (2.0 * x / size) - 1.5;
      int32_t escape = 0;
      for (int32_t z = 0; z < 50; ++z) {
        const double zr = zrzr - zizi + cr;
        zi = 2.0 * zr * zi + ci;
        zrzr = zr * zr;
        zizi = zi * zi;
        if (zrzr + zizi > 4.0) { escape = 1; break; }
      }
      byte_acc = (byte_acc << 1) + escape;
      bit_num += 1;
      if (bit_num == 8) {
        sum += byte_acc; byte_acc = 0; bit_num = 0;
      } else if (x == size - 1) {
        byte_acc <<= (8 - bit_num);
        sum += byte_acc; byte_acc = 0; bit_num = 0;
      }
    }
  }
  return size == 500 ? (sum == 3233055) : (size == 750 ? (sum == 7201862) : (sum != 0));
}

// 2. NBody
struct Body {
  double x, y, z, vx, vy, vz, mass;
};
static bool run_nbody(int32_t inner) {
  constexpr double PI = 3.141592653589793;
  constexpr double SM = 4.0 * PI * PI;
  constexpr double DY = 365.24;
  Body b[5] = {
    {0.0, 0.0, 0.0, 0.0, 0.0, 0.0, SM},
    {4.84143144246472090e+00, -1.16032004402742839e+00, -1.03622044471123109e-01,
     1.66007664274403694e-03 * DY, 7.69901118419740425e-03 * DY, -6.90460016972063023e-05 * DY, 9.54791938424326609e-04 * SM},
    {8.34336671824457987e+00, 4.12479856412430479e+00, -4.03523417114321381e-01,
     -2.76742510726862411e-03 * DY, 4.99852801234917238e-03 * DY, 2.30417297573763929e-05 * DY, 2.85885980666130812e-04 * SM},
    {1.28943695621391310e+01, -1.51111514016986312e+01, -2.23307578892655734e-01,
     2.96460137564761618e-03 * DY, 2.37847173959480950e-03 * DY, -2.96589568540237556e-05 * DY, 4.36624404335156298e-05 * SM},
    {1.53796971148509165e+01, -2.59193146099879641e+01, 1.79258772950371181e-01,
     2.68067772490389322e-03 * DY, 1.62824170038242295e-03 * DY, -9.51592254519715870e-05 * DY, 5.15138902046611451e-05 * SM},
  };
  double px = 0.0, py = 0.0, pz = 0.0;
  for (int i = 0; i < 5; ++i) { px += b[i].vx * b[i].mass; py += b[i].vy * b[i].mass; pz += b[i].vz * b[i].mass; }
  b[0].vx = -px / SM; b[0].vy = -py / SM; b[0].vz = -pz / SM;
  for (int32_t step = 0; step < inner; ++step) {
    for (int i = 0; i < 5; ++i) {
      for (int j = i + 1; j < 5; ++j) {
        double dx = b[i].x - b[j].x, dy = b[i].y - b[j].y, dz = b[i].z - b[j].z;
        double d2 = dx * dx + dy * dy + dz * dz;
        double mag = 0.01 / (d2 * std::sqrt(d2));
        b[i].vx -= dx * b[j].mass * mag; b[i].vy -= dy * b[j].mass * mag; b[i].vz -= dz * b[j].mass * mag;
        b[j].vx += dx * b[i].mass * mag; b[j].vy += dy * b[i].mass * mag; b[j].vz += dz * b[i].mass * mag;
      }
    }
    for (int i = 0; i < 5; ++i) { b[i].x += 0.01 * b[i].vx; b[i].y += 0.01 * b[i].vy; b[i].z += 0.01 * b[i].vz; }
  }
  double e = 0.0;
  for (int i = 0; i < 5; ++i) {
    e += 0.5 * b[i].mass * (b[i].vx * b[i].vx + b[i].vy * b[i].vy + b[i].vz * b[i].vz);
    for (int j = i + 1; j < 5; ++j) {
      double dx = b[i].x - b[j].x, dy = b[i].y - b[j].y, dz = b[i].z - b[j].z;
      e -= (b[i].mass * b[j].mass) / std::sqrt(dx * dx + dy * dy + dz * dz);
    }
  }
  return inner == 250000 ? (std::fabs(e - (-0.1690859889909308)) < 1e-12) : true;
}

// 3. Sieve
static bool run_sieve(int32_t inner) {
  bool ok = true;
  for (int32_t it = 0; it < inner; ++it) {
    std::vector<uint8_t> flags(5000, 1);
    int32_t count = 0;
    for (int32_t i = 2; i <= 5000; ++i) {
      if (flags[i - 1]) {
        ++count;
        for (int32_t k = i + i; k <= 5000; k += i) flags[k - 1] = 0;
      }
    }
    ok = ok && (count == 669);
  }
  return ok;
}

// 4. Queens
struct QueensSolver {
  std::array<bool, 8> free_rows;
  std::array<bool, 16> free_maxs;
  std::array<bool, 16> free_mins;
  std::array<int32_t, 8> rows;
  bool place(int32_t c) {
    for (int32_t r = 0; r < 8; ++r) {
      if (free_rows[r] && free_maxs[c + r] && free_mins[c - r + 7]) {
        rows[c] = r;
        free_rows[r] = free_maxs[c + r] = free_mins[c - r + 7] = false;
        if (c == 7) return true;
        if (place(c + 1)) return true;
        free_rows[r] = free_maxs[c + r] = free_mins[c - r + 7] = true;
      }
    }
    return false;
  }
  bool solve() {
    free_rows.fill(true); free_maxs.fill(true); free_mins.fill(true); rows.fill(-1);
    return place(0);
  }
};
static bool run_queens(int32_t inner) {
  bool ok = true;
  for (int32_t it = 0; it < inner; ++it) {
    for (int32_t k = 0; k < 10; ++k) {
      QueensSolver q;
      ok = ok && q.solve();
    }
  }
  return ok;
}

// 5. Permute
struct PermuteSolver {
  int32_t count = 0;
  std::array<int32_t, 6> v{};
  void permute(int32_t n) {
    ++count;
    if (n != 0) {
      int32_t n1 = n - 1;
      permute(n1);
      for (int32_t i = n1; i >= 0; --i) {
        std::swap(v[n1], v[i]);
        permute(n1);
        std::swap(v[n1], v[i]);
      }
    }
  }
};
static bool run_permute(int32_t inner) {
  bool ok = true;
  for (int32_t it = 0; it < inner; ++it) {
    PermuteSolver p;
    p.permute(6);
    ok = ok && (p.count == 8660);
  }
  return ok;
}

// 6. Towers
struct TowersDisk {
  int32_t size;
  TowersDisk* next;
};
struct TowersSolver {
  TowersDisk* piles[3] = {nullptr, nullptr, nullptr};
  int32_t moves = 0;
  void push(TowersDisk* d, int32_t p) { d->next = piles[p]; piles[p] = d; }
  TowersDisk* pop(int32_t p) { auto* top = piles[p]; piles[p] = top->next; top->next = nullptr; return top; }
  void move_top(int32_t from, int32_t to) { push(pop(from), to); ++moves; }
  void move_disks(int32_t n, int32_t from, int32_t to) {
    if (n == 1) { move_top(from, to); return; }
    int32_t other = 3 - from - to;
    move_disks(n - 1, from, other);
    move_top(from, to);
    move_disks(n - 1, other, to);
  }
};
static bool run_towers(int32_t inner) {
  bool ok = true;
  for (int32_t it = 0; it < inner; ++it) {
    TowersSolver s;
    std::vector<TowersDisk> pool(13);
    for (int32_t i = 13; i >= 1; --i) { pool[i - 1] = {i, nullptr}; s.push(&pool[i - 1], 0); }
    s.move_disks(13, 0, 1);
    ok = ok && (s.moves == 8191);
  }
  return ok;
}

// 7. Bounce
struct Ball {
  int32_t x, y, xv, yv;
  bool bounce() {
    bool b = false;
    x += xv; y += yv;
    if (x > 500) { x = 500; xv = -std::abs(xv); b = true; }
    if (x < 0)   { x = 0;   xv =  std::abs(xv); b = true; }
    if (y > 500) { y = 500; yv = -std::abs(yv); b = true; }
    if (y < 0)   { y = 0;   yv =  std::abs(yv); b = true; }
    return b;
  }
};
static bool run_bounce(int32_t inner) {
  bool ok = true;
  for (int32_t it = 0; it < inner; ++it) {
    SomRandom rng;
    std::array<Ball, 100> balls;
    for (int i = 0; i < 100; ++i) {
      balls[i] = {rng.next() % 500, rng.next() % 500, (rng.next() % 300) - 150, (rng.next() % 300) - 150};
    }
    int32_t bounces = 0;
    for (int s = 0; s < 50; ++s) {
      for (int i = 0; i < 100; ++i) if (balls[i].bounce()) ++bounces;
    }
    ok = ok && (bounces == 1331);
  }
  return ok;
}

// 8. List
struct ListElem {
  int32_t val;
  ListElem* next;
  int32_t length() const { return next ? (1 + next->length()) : 1; }
};
static ListElem* make_list(int32_t n, std::vector<ListElem>& pool) {
  ListElem* cur = nullptr;
  for (int32_t i = 1; i <= n; ++i) { pool.push_back({i, cur}); cur = &pool.back(); }
  return cur;
}
static bool is_shorter(ListElem* x, ListElem* y) {
  while (y != nullptr) {
    if (x == nullptr) return true;
    x = x->next; y = y->next;
  }
  return false;
}
static ListElem* tail_tak(ListElem* x, ListElem* y, ListElem* z) {
  if (is_shorter(y, x)) {
    return tail_tak(tail_tak(x->next, y, z), tail_tak(y->next, z, x), tail_tak(z->next, x, y));
  }
  return z;
}
static bool run_list(int32_t inner) {
  bool ok = true;
  for (int32_t it = 0; it < inner; ++it) {
    std::vector<ListElem> pool;
    pool.reserve(32);
    auto* x = make_list(15, pool);
    auto* y = make_list(10, pool);
    auto* z = make_list(6, pool);
    ok = ok && (tail_tak(x, y, z)->length() == 10);
  }
  return ok;
}

// 9. Storage (official AWFY ArrayTree new[]/delete[] allocation stress)
struct ArrayTree {
  ArrayTree* children{nullptr};
  ~ArrayTree() { delete[] children; }
};
static ArrayTree* build_tree(int32_t depth, SomRandom& rng, int32_t& count) {
  ++count;
  if (depth == 1) return new ArrayTree[rng.next() % 10 + 1];
  auto* arr = new ArrayTree[4];
  for (int i = 0; i < 4; ++i) arr[i].children = build_tree(depth - 1, rng, count);
  return arr;
}
static bool run_storage(int32_t inner) {
  bool ok = true;
  for (int32_t it = 0; it < inner; ++it) {
    SomRandom rng;
    int32_t count = 0;
    auto* t = build_tree(7, rng, count);
    delete[] t;
    ok = ok && (count == 5461);
  }
  return ok;
}

// 10. Richards (official AWFY task-scheduler simulation)
struct RPacket {
  RPacket* link;
  int32_t identity, kind, datum;
  int32_t data[4];
};
static RPacket* pkt_append(RPacket* pkt, RPacket* head) {
  pkt->link = nullptr;
  if (!head) return pkt;
  auto* m = head;
  while (m->link) m = m->link;
  m->link = pkt;
  return head;
}
struct RTCB {
  RTCB* link;
  int32_t id, prio, kind;
  RPacket* input;
  bool pkt_pending, waiting, holding;
  int32_t d0, d1;
  RPacket *p0, *p1;
  bool is_hold_or_wait() const { return holding || (!pkt_pending && waiting); }
  bool is_wwp() const { return pkt_pending && waiting && !holding; }
};
struct RSched {
  int32_t qpc = 0, hc = 0, cur_id = 0;
  RTCB* table[6] = {};
  RTCB* task_list = nullptr;
  RTCB* cur = nullptr;
  RTCB* hold_self() { ++hc; cur->holding = true; return cur->link; }
  RTCB* mark_wait() { cur->waiting = true; return cur; }
  RTCB* release(int32_t id) {
    auto* t = table[id];
    t->holding = false;
    return (t->prio > cur->prio) ? t : cur;
  }
  RTCB* queue_pkt(RPacket* p) {
    auto* t = table[p->identity];
    if (!t) return nullptr;
    ++qpc;
    p->link = nullptr;
    p->identity = cur_id;
    if (!t->input) {
      t->input = p;
      t->pkt_pending = true;
      if (t->prio > cur->prio) return t;
    } else {
      t->input = pkt_append(p, t->input);
    }
    return cur;
  }
  bool run() {
    RPacket pkts[8]{};
    auto mkp = [&](int idx, RPacket* lnk, int32_t id, int32_t k) {
      pkts[idx] = {lnk, id, k, 0, {0,0,0,0}};
      return &pkts[idx];
    };
    RTCB tcbs[6]{};
    auto mkt = [&](int id, int32_t prio, RPacket* wq, bool pp, bool wt, bool hl, int32_t k, int32_t d0, int32_t d1) {
      tcbs[id] = {task_list, id, prio, k, wq, pp, wt, hl, d0, d1, nullptr, nullptr};
      task_list = &tcbs[id];
      table[id] = &tcbs[id];
    };
    mkt(0, 0, nullptr, false, false, false, 0, 1, 10000);
    RPacket* wq = mkp(1, mkp(0, nullptr, 1, 1), 1, 1);
    mkt(1, 1000, wq, true, true, false, 1, 2, 0);
    wq = mkp(4, mkp(3, mkp(2, nullptr, 4, 0), 4, 0), 4, 0);
    mkt(2, 2000, wq, true, true, false, 2, 0, 0);
    wq = mkp(7, mkp(6, mkp(5, nullptr, 5, 0), 5, 0), 5, 0);
    mkt(3, 3000, wq, true, true, false, 2, 0, 0);
    mkt(4, 4000, nullptr, false, true, false, 3, 0, 0);
    mkt(5, 5000, nullptr, false, true, false, 3, 0, 0);
    cur = task_list;
    while (cur) {
      if (cur->is_hold_or_wait()) { cur = cur->link; continue; }
      cur_id = cur->id;
      RPacket* msg = nullptr;
      if (cur->is_wwp()) {
        msg = cur->input;
        cur->input = msg->link;
        cur->waiting = false; cur->holding = false;
        cur->pkt_pending = (cur->input != nullptr);
      }
      if (cur->kind == 0) {
        if (--cur->d1 == 0) cur = hold_self();
        else if ((cur->d0 & 1) == 0) { cur->d0 >>= 1; cur = release(4); }
        else { cur->d0 = (cur->d0 >> 1) ^ 53256; cur = release(5); }
      } else if (cur->kind == 1) {
        if (!msg) cur = mark_wait();
        else {
          cur->d0 = (cur->d0 == 2) ? 3 : 2;
          msg->identity = cur->d0; msg->datum = 0;
          for (int i = 0; i < 4; ++i) {
            if (++cur->d1 > 26) cur->d1 = 1;
            msg->data[i] = 64 + cur->d1;
          }
          cur = queue_pkt(msg);
        }
      } else if (cur->kind == 2) {
        if (msg) {
          if (msg->kind == 1) cur->p0 = pkt_append(msg, cur->p0);
          else cur->p1 = pkt_append(msg, cur->p1);
        }
        RPacket* wp = cur->p0;
        if (!wp) cur = mark_wait();
        else if (wp->datum >= 4) { cur->p0 = wp->link; cur = queue_pkt(wp); }
        else if (!cur->p1) cur = mark_wait();
        else {
          RPacket* dp = cur->p1;
          cur->p1 = dp->link;
          dp->datum = wp->data[wp->datum++];
          cur = queue_pkt(dp);
        }
      } else {
        if (!msg) {
          if (!cur->p0) cur = mark_wait();
          else { auto* p = cur->p0; cur->p0 = nullptr; cur = queue_pkt(p); }
        } else { cur->p0 = msg; cur = hold_self(); }
      }
    }
    return qpc == 23246 && hc == 9297;
  }
};
static bool run_richards(int32_t inner) {
  bool ok = true;
  for (int32_t i = 0; i < inner; ++i) { RSched s; ok = ok && s.run(); }
  return ok;
}

// 11. DeltaBlue (official AWFY incremental constraint solver)
struct DBVar;
struct DBCon {
  int32_t kind; // 0=Stay, 1=Edit, 2=Eq, 3=Scale
  int32_t strength;
  int32_t dir = 0; // 0=none, 1=fwd/sat, 2=bwd
  DBVar *v1 = nullptr, *v2 = nullptr, *scale = nullptr, *offset = nullptr;
  bool is_input() const { return kind == 1; }
  bool is_sat() const { return dir != 0; }
  DBVar* out() const { return (kind <= 1 || dir == 2) ? v1 : v2; }
  void exec();
  void recalc();
  void choose(int32_t mark);
  void mark_in(int32_t mark);
  bool inputs_known(int32_t mark) const;
  void add_to_graph();
  void rm_from_graph();
};
struct DBVar {
  int32_t value = 0;
  DBCon* det = nullptr;
  int32_t walk_str = 10000;
  bool stay = true;
  int32_t mark = 0;
  std::vector<DBCon*> cons;
  void add_c(DBCon* c) { cons.push_back(c); }
  void rm_c(DBCon* c) {
    cons.erase(std::remove(cons.begin(), cons.end(), c), cons.end());
    if (det == c) det = nullptr;
  }
};
void DBCon::exec() {
  if (kind == 2) {
    if (dir == 1) v2->value = v1->value; else v1->value = v2->value;
  } else if (kind == 3) {
    if (dir == 1) v2->value = v1->value * scale->value + offset->value;
    else v1->value = (v2->value - offset->value) / scale->value;
  }
}
void DBCon::recalc() {
  if (kind <= 1) {
    v1->walk_str = strength;
    v1->stay = (kind != 1);
    if (v1->stay) exec();
  } else {
    DBVar *in = (dir == 1) ? v1 : v2, *o = (dir == 1) ? v2 : v1;
    o->walk_str = std::max(strength, in->walk_str);
    o->stay = (kind == 3) ? (in->stay && scale->stay && offset->stay) : in->stay;
    if (o->stay) exec();
  }
}
void DBCon::choose(int32_t m) {
  if (kind <= 1) {
    dir = (v1->mark != m && strength < v1->walk_str) ? 1 : 0;
  } else if (v1->mark == m) {
    dir = (v2->mark != m && strength < v2->walk_str) ? 1 : 0;
  } else if (v2->mark == m) {
    dir = (v1->mark != m && strength < v1->walk_str) ? 2 : 0;
  } else if (v1->walk_str > v2->walk_str) {
    dir = (strength < v1->walk_str) ? 2 : 0;
  } else {
    dir = (strength < v2->walk_str) ? 1 : 0;
  }
}
void DBCon::mark_in(int32_t m) {
  if (kind <= 1) return;
  ((dir == 1) ? v1 : v2)->mark = m;
  if (kind == 3) { scale->mark = m; offset->mark = m; }
}
bool DBCon::inputs_known(int32_t m) const {
  auto ok = [&](DBVar* v) { return v->mark == m || v->stay || v->det == nullptr; };
  if (kind <= 1) return true;
  DBVar* in = (dir == 1) ? v1 : v2;
  if (!ok(in)) return false;
  return (kind == 3) ? (ok(scale) && ok(offset)) : true;
}
void DBCon::add_to_graph() {
  v1->add_c(this);
  if (kind >= 2) v2->add_c(this);
  if (kind == 3) { scale->add_c(this); offset->add_c(this); }
  dir = 0;
}
void DBCon::rm_from_graph() {
  if (v1) v1->rm_c(this);
  if (kind >= 2 && v2) v2->rm_c(this);
  if (kind == 3) { if (scale) scale->rm_c(this); if (offset) offset->rm_c(this); }
  dir = 0;
}
struct DBPlanner {
  int32_t cur_mark = 1;
  int32_t new_mark() { return ++cur_mark; }
  void add_consuming(DBVar* v, std::vector<DBCon*>& q) {
    for (auto* c : v->cons) if (c != v->det && c->is_sat()) q.push_back(c);
  }
  bool add_prop(DBCon* c, int32_t m) {
    std::vector<DBCon*> q = {c};
    for (size_t h = 0; h < q.size(); ++h) {
      DBCon* d = q[h];
      if (d->out()->mark == m) { inc_rm(c); return false; }
      d->recalc();
      add_consuming(d->out(), q);
    }
    return true;
  }
  void inc_add(DBCon* c) {
    int32_t m = new_mark();
    for (DBCon* cur = c; cur != nullptr; ) {
      cur->choose(m);
      if (cur->is_sat()) {
        cur->mark_in(m);
        DBVar* o = cur->out();
        DBCon* ovr = o->det;
        if (ovr) ovr->dir = 0;
        o->det = cur;
        add_prop(cur, m);
        o->mark = m;
        cur = ovr;
      } else break;
    }
  }
  void inc_rm(DBCon* c) {
    DBVar* o = c->out();
    c->dir = 0;
    c->rm_from_graph();
    o->det = nullptr; o->walk_str = 10000; o->stay = true;
    std::vector<DBVar*> q = {o};
    std::vector<DBCon*> unsat;
    for (size_t h = 0; h < q.size(); ++h) {
      DBVar* v = q[h];
      for (auto* x : v->cons) {
        if (!x->is_sat()) unsat.push_back(x);
        else if (x != v->det) { x->recalc(); q.push_back(x->out()); }
      }
    }
    std::sort(unsat.begin(), unsat.end(), [](DBCon* a, DBCon* b) { return a->strength < b->strength; });
    for (auto* u : unsat) inc_add(u);
  }
  std::vector<DBCon*> make_plan(std::vector<DBCon*> q) {
    int32_t m = new_mark();
    std::vector<DBCon*> plan;
    for (size_t h = 0; h < q.size(); ++h) {
      DBCon* c = q[h];
      if (c->out()->mark != m && c->inputs_known(m)) {
        plan.push_back(c);
        c->out()->mark = m;
        add_consuming(c->out(), q);
      }
    }
    return plan;
  }
  void change(DBVar* v, int32_t nv, std::vector<std::unique_ptr<DBCon>>& pool) {
    pool.push_back(std::make_unique<DBCon>(DBCon{1, -400, 0, v, nullptr, nullptr, nullptr}));
    DBCon* ec = pool.back().get();
    ec->add_to_graph(); inc_add(ec);
    std::vector<DBCon*> src;
    if (ec->is_sat()) src.push_back(ec);
    auto plan = make_plan(std::move(src));
    for (int i = 0; i < 10; ++i) { v->value = nv; for (auto* c : plan) c->exec(); }
    if (ec->is_sat()) inc_rm(ec); else ec->rm_from_graph();
  }
};
static bool run_deltablue(int32_t n) {
  // chainTest
  {
    DBPlanner p;
    std::vector<DBVar> vars(n + 1);
    std::vector<DBCon> cons; cons.reserve(n + 2);
    for (int32_t i = 0; i < n; ++i) {
      cons.push_back({2, -800, 0, &vars[i], &vars[i + 1], nullptr, nullptr});
      cons.back().add_to_graph(); p.inc_add(&cons.back());
    }
    cons.push_back({0, -200, 0, &vars[n], nullptr, nullptr, nullptr});
    cons.back().add_to_graph(); p.inc_add(&cons.back());
    cons.push_back({1, -400, 0, &vars[0], nullptr, nullptr, nullptr});
    DBCon* ec = &cons.back(); ec->add_to_graph(); p.inc_add(ec);
    auto plan = p.make_plan(ec->is_sat() ? std::vector<DBCon*>{ec} : std::vector<DBCon*>{});
    for (int32_t i = 0; i < 100; ++i) {
      vars[0].value = i;
      for (auto* c : plan) c->exec();
      if (vars[n].value != i) return false;
    }
    if (ec->is_sat()) p.inc_rm(ec); else ec->rm_from_graph();
  }
  // projectionTest
  {
    DBPlanner p;
    std::vector<DBVar> vars(2 * n + 2);
    vars[0].value = 10; vars[1].value = 1000;
    std::vector<DBCon> cons; cons.reserve(2 * n);
    std::vector<std::unique_ptr<DBCon>> edits;
    for (int32_t i = 1; i <= n; ++i) {
      DBVar *src = &vars[2 * i], *dst = &vars[2 * i + 1];
      src->value = i; dst->value = i;
      cons.push_back({0, 0, 0, src, nullptr, nullptr, nullptr});
      cons.back().add_to_graph(); p.inc_add(&cons.back());
      cons.push_back({3, -800, 0, src, dst, &vars[0], &vars[1]});
      cons.back().add_to_graph(); p.inc_add(&cons.back());
    }
    DBVar *lsrc = &vars[2 * n], *ldst = &vars[2 * n + 1];
    p.change(lsrc, 17, edits); if (ldst->value != 1170) return false;
    p.change(ldst, 1050, edits); if (lsrc->value != 5) return false;
    p.change(&vars[0], 5, edits);
    for (int32_t i = 0; i < n - 1; ++i) if (vars[2 * (i + 1) + 1].value != (i + 1) * 5 + 1000) return false;
    p.change(&vars[1], 2000, edits);
    for (int32_t i = 0; i < n - 1; ++i) if (vars[2 * (i + 1) + 1].value != (i + 1) * 5 + 2000) return false;
  }
  return true;
}

int main(int argc, char** argv) {
  if (argc < 4) return 2;
  std::string name = argv[1];
  int32_t outer = std::atoi(argv[2]);
  int32_t inner = std::atoi(argv[3]);
  auto run1 = [&]() -> bool {
    if (name == "Richards") return run_richards(inner);
    if (name == "DeltaBlue") return run_deltablue(inner);
    if (name == "NBody") return run_nbody(inner);
    if (name == "Mandelbrot") return run_mandelbrot(inner);
    if (name == "Sieve") return run_sieve(inner);
    if (name == "Queens") return run_queens(inner);
    if (name == "Permute") return run_permute(inner);
    if (name == "Towers") return run_towers(inner);
    if (name == "Bounce") return run_bounce(inner);
    if (name == "List") return run_list(inner);
    if (name == "Storage") return run_storage(inner);
    return false;
  };
  for (int w = 0; w < 3; ++w) if (!run1()) return 3;
  std::vector<int64_t> ts;
  bool ok = true;
  for (int i = 0; i < outer; ++i) {
    auto t0 = std::chrono::steady_clock::now();
    bool r = run1();
    auto t1 = std::chrono::steady_clock::now();
    ok = ok && r;
    ts.push_back(std::chrono::duration_cast<std::chrono::microseconds>(t1 - t0).count());
  }
  std::sort(ts.begin(), ts.end());
  std::cout << "RESULT " << name << " median_us=" << ts[outer / 2] << " min_us=" << ts[0]
            << " verify=" << (ok ? "OK" : "FAIL") << "\n";
  return ok ? 0 : 1;
}
