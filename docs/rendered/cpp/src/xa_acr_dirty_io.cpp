// [Alien pure view (cpp) | 33 fns, 0 structs | 0 effectful]

#include <any>
#include <cstddef>
#include <cstdint>
#include <functional>
#include <memory>
#include <optional>
#include <stdexcept>
#include <string>
#include <string_view>
#include <tuple>
#include <type_traits>
#include <unordered_map>
#include <utility>
#include <variant>
#include <vector>

// Alien C++20 lightweight runtime declarations
struct AlSym {
  std::string name;
  bool operator==(const AlSym&) const = default;
};
template <> struct std::hash<AlSym> {
  std::size_t operator()(const AlSym& s) const noexcept { return std::hash<std::string>{}(s.name); }
};

struct AlVal {
  enum class Kind : uint8_t { Nil, Bool, Int, F64, Str, Sym, Other } kind = Kind::Nil;
  int64_t iv = 0;
  double fv = 0.0;
  std::string sv{};
  std::any ov{};
  AlVal() = default;
  AlVal(std::nullptr_t) : kind(Kind::Nil) {}
  AlVal(bool b) : kind(b ? Kind::Bool : Kind::Nil), iv(b ? 1 : 0) {}
  template <typename T, std::enable_if_t<std::is_integral_v<std::decay_t<T>> && !std::is_same_v<std::decay_t<T>, bool>, int> = 0>
  AlVal(T x) : kind(Kind::Int), iv(static_cast<int64_t>(x)) {}
  template <typename T, std::enable_if_t<std::is_floating_point_v<std::decay_t<T>>, int> = 0>
  AlVal(T x) : kind(Kind::F64), fv(static_cast<double>(x)) {}
  AlVal(std::string s) : kind(Kind::Str), sv(std::move(s)) {}
  AlVal(const char* s) : kind(s ? Kind::Str : Kind::Nil), sv(s ? s : "") {}
  AlVal(const AlVal&) = default;
  AlVal(AlVal&&) = default;
  AlVal& operator=(const AlVal&) = default;
  AlVal& operator=(AlVal&&) = default;
  template <typename T, std::enable_if_t<
    !std::is_same_v<std::decay_t<T>, AlVal> &&
    !std::is_same_v<std::decay_t<T>, std::nullptr_t> &&
    !std::is_same_v<std::decay_t<T>, bool> &&
    !std::is_integral_v<std::decay_t<T>> &&
    !std::is_floating_point_v<std::decay_t<T>> &&
    !std::is_same_v<std::decay_t<T>, std::string> &&
    !std::is_same_v<std::decay_t<T>, const char*> &&
    !std::is_same_v<std::decay_t<T>, char*>, int> = 0>
  AlVal(T&& x) : kind(Kind::Other) {
    if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) {
      kind = Kind::Sym; sv = x.name;
    } else if constexpr (requires { x.has_value(); *x; }) {
      if (x.has_value()) *this = AlVal(*x);
      else kind = Kind::Nil;
    } else if constexpr (std::is_copy_constructible_v<std::decay_t<T>>) { ov = std::forward<T>(x); }
    else { (void)x; }
  }
  bool is_null() const { return kind == Kind::Nil; }
  bool is_int() const { return kind == Kind::Int; }
  bool is_f64() const { return kind == Kind::F64; }
  bool is_str() const { return kind == Kind::Str; }
  bool is_sym() const { return kind == Kind::Sym; }
  explicit operator bool() const { return !is_null(); }
  operator int64_t() const { return kind == Kind::Int ? iv : (kind == Kind::F64 ? static_cast<int64_t>(fv) : 0); }
  explicit operator double() const { return kind == Kind::F64 ? fv : (kind == Kind::Int ? static_cast<double>(iv) : 0.0); }
  operator std::string() const { return sv; }
  operator AlSym() const { return AlSym{sv}; }
  template <typename T> operator std::vector<T>() const { if (const auto* p = std::any_cast<std::vector<T>>(&ov)) return *p; return {}; }
  template <typename K, typename V> operator std::unordered_map<K, V>() const { if (const auto* p = std::any_cast<std::unordered_map<K, V>>(&ov)) return *p; return {}; }
  template <typename A, typename B> operator std::pair<A, B>() const { if (const auto* p = std::any_cast<std::pair<A, B>>(&ov)) return *p; return {}; }
  template <typename... Ts> operator std::tuple<Ts...>() const { if (const auto* p = std::any_cast<std::tuple<Ts...>>(&ov)) return *p; return {}; }
  template <typename T> const T* try_as() const { return std::any_cast<T>(&ov); }
  template <typename... Args> AlVal operator()(Args&&...) const { return {}; }
  AlVal operator-() const {
    if (kind == Kind::Int) return AlVal(static_cast<int64_t>(0ULL - static_cast<uint64_t>(iv)));
    if (kind == Kind::F64) return AlVal(-fv);
    return {};
  }
  AlVal operator~() const { return kind == Kind::Int ? AlVal(~iv) : AlVal{}; }
  bool operator!() const { return is_null(); }
  template <typename T> static constexpr bool is_mix_v = std::is_arithmetic_v<std::decay_t<T>> || std::is_same_v<std::decay_t<T>, std::nullptr_t> || std::is_same_v<std::decay_t<T>, std::string> || std::is_same_v<std::decay_t<T>, const char*>;
  template <typename A, typename B> static constexpr bool is_mixed_pair_v = (std::is_same_v<std::decay_t<A>, AlVal> && is_mix_v<B>) || (is_mix_v<A> && std::is_same_v<std::decay_t<B>, AlVal>);
  friend AlVal operator+(const AlVal& a, const AlVal& b) {
    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) + static_cast<uint64_t>(b.iv)));
    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv + b.fv);
    if ((a.kind == Kind::Int && b.kind == Kind::F64) || (a.kind == Kind::F64 && b.kind == Kind::Int)) throw std::domain_error("Alien arithmetic: cannot mix int and f64 (Alien raises a type error)");
    return {};
  }
  friend AlVal operator-(const AlVal& a, const AlVal& b) {
    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) - static_cast<uint64_t>(b.iv)));
    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv - b.fv);
    if ((a.kind == Kind::Int && b.kind == Kind::F64) || (a.kind == Kind::F64 && b.kind == Kind::Int)) throw std::domain_error("Alien arithmetic: cannot mix int and f64 (Alien raises a type error)");
    return {};
  }
  friend AlVal operator*(const AlVal& a, const AlVal& b) {
    if (a.kind == Kind::Int && b.kind == Kind::Int) return AlVal(static_cast<int64_t>(static_cast<uint64_t>(a.iv) * static_cast<uint64_t>(b.iv)));
    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv * b.fv);
    if ((a.kind == Kind::Int && b.kind == Kind::F64) || (a.kind == Kind::F64 && b.kind == Kind::Int)) throw std::domain_error("Alien arithmetic: cannot mix int and f64 (Alien raises a type error)");
    return {};
  }
  friend AlVal operator/(const AlVal& a, const AlVal& b) {
    if (a.kind == Kind::F64 && b.kind == Kind::F64) return AlVal(a.fv / b.fv);
    return {};
  }
  friend AlVal operator%(const AlVal&, const AlVal&) { return {}; }
  friend AlVal operator<<(const AlVal&, const AlVal&) { return {}; }
  friend AlVal operator>>(const AlVal&, const AlVal&) { return {}; }
  friend AlVal operator&(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv & b.iv) : AlVal{}; }
  friend AlVal operator|(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv | b.iv) : AlVal{}; }
  friend AlVal operator^(const AlVal& a, const AlVal& b) { return (a.kind == Kind::Int && b.kind == Kind::Int) ? AlVal(a.iv ^ b.iv) : AlVal{}; }
  friend bool operator==(const AlVal& a, const AlVal& b) {
    if (a.kind != b.kind) return false;
    switch (a.kind) {
      case Kind::Nil: return true;
      case Kind::Bool:
      case Kind::Int: return a.iv == b.iv;
      case Kind::F64: return a.fv == b.fv;
      case Kind::Str:
      case Kind::Sym: return a.sv == b.sv;
      default: return false;
    }
  }
  friend bool operator<(const AlVal& a, const AlVal& b) {
    if (a.kind == Kind::Int && b.kind == Kind::Int) return a.iv < b.iv;
    if (a.kind == Kind::F64 && b.kind == Kind::F64) return a.fv < b.fv;
    return false;
  }
  friend bool operator<=(const AlVal& a, const AlVal& b) {
    if (a.kind == Kind::Int && b.kind == Kind::Int) return a.iv <= b.iv;
    if (a.kind == Kind::F64 && b.kind == Kind::F64) return a.fv <= b.fv;
    return false;
  }
  friend bool operator>(const AlVal& a, const AlVal& b) { return b < a; }
  friend bool operator>=(const AlVal& a, const AlVal& b) { return b <= a; }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator+(const A& a, const B& b) { return AlVal(a) + AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator-(const A& a, const B& b) { return AlVal(a) - AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator*(const A& a, const B& b) { return AlVal(a) * AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator/(const A& a, const B& b) { return AlVal(a) / AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator%(const A& a, const B& b) { return AlVal(a) % AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator&(const A& a, const B& b) { return AlVal(a) & AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator|(const A& a, const B& b) { return AlVal(a) | AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend AlVal operator^(const A& a, const B& b) { return AlVal(a) ^ AlVal(b); }
  template <typename A, typename B, std::enable_if_t<std::is_same_v<std::decay_t<A>, AlVal> && is_mix_v<B>, int> = 0> friend bool operator==(const A& a, const B& b) { return a == AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator<(const A& a, const B& b) { return AlVal(a) < AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator<=(const A& a, const B& b) { return AlVal(a) <= AlVal(b); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator>(const A& a, const B& b) { return AlVal(b) < AlVal(a); }
  template <typename A, typename B, std::enable_if_t<is_mixed_pair_v<A, B>, int> = 0> friend bool operator>=(const A& a, const B& b) { return AlVal(b) <= AlVal(a); }
};
template <> struct std::hash<AlVal> {
  std::size_t operator()(const AlVal& v) const noexcept {
    return std::hash<int64_t>{}(v.iv) ^ std::hash<std::string>{}(v.sv);
  }
};

struct AlPair {
  AlVal head;
  AlVal tail;
  template <typename A, typename B>
  operator std::pair<A, B>() const { return {static_cast<A>(head), static_cast<B>(tail)}; }
};

inline AlSym al_sym(std::string s) { return AlSym{std::move(s)}; }
template <typename... Args> inline AlVal sexp(Args&&...) { return {}; }
template <typename T> using al_list_decay_t = std::conditional_t<std::is_same_v<std::decay_t<T>, const char*>, std::string, std::decay_t<T>>;
template <typename... Args> struct al_list_elem { using type = void; };
template <typename T, typename... Rest> struct al_list_elem<T, Rest...> { using type = std::conditional_t<(std::is_same_v<al_list_decay_t<T>, al_list_decay_t<Rest>> && ...), al_list_decay_t<T>, void>; };
template <typename... Args> inline auto al_list(Args&&... xs) {  // same-typed elements build a real vector
  using E = typename al_list_elem<Args...>::type;
  if constexpr (std::is_void_v<E>) { ((void)xs, ...); return AlVal{}; }
  else return std::vector<E>{E(std::forward<Args>(xs))...};
}
template <typename T> inline bool al_is_null(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_same_v<D, std::nullptr_t>) { (void)x; return true; }
  else if constexpr (std::is_same_v<D, bool>) return !x;
  else if constexpr (requires { x.is_null(); }) return x.is_null();
  else if constexpr (requires { x.has_value(); *x; }) return !x.has_value() || al_is_null(*x);
  else if constexpr (requires { x.has_value(); }) return !x.has_value();
  else if constexpr (std::is_pointer_v<std::remove_cv_t<std::remove_reference_t<T>>>) return x == nullptr;
  else { (void)x; return false; }
}
inline int64_t al_fx_wrap(uint64_t u) { return static_cast<int64_t>(u << 3) >> 3; }
template <typename A, typename B> inline auto al_fx_sub(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) - static_cast<uint64_t>(static_cast<int64_t>(b)));
  } else { return AlVal(a) - AlVal(b); }
}
template <typename H, typename T> inline auto al_cons(H&& h, const T& t) {
  using DT = std::decay_t<T>;
  if constexpr (requires { t.begin(); t.end(); t.size(); typename DT::value_type; requires !std::is_same_v<DT, std::string>; }) {
    using E = typename DT::value_type;
    if constexpr (std::is_constructible_v<E, H>) {
      DT r; r.reserve(t.size() + 1); r.push_back(E(std::forward<H>(h))); r.insert(r.end(), t.begin(), t.end()); return r;
    } else if constexpr (requires { h.has_value(); *h; requires std::is_constructible_v<E, decltype(*h)>; }) {
      DT r; r.reserve(t.size() + 1); r.push_back(h.has_value() ? E(*h) : E{}); r.insert(r.end(), t.begin(), t.end()); return r;
    } else { return AlPair{AlVal(std::forward<H>(h)), AlVal(t)}; }
  } else { return AlPair{AlVal(std::forward<H>(h)), AlVal(t)}; }
}
template <typename C> inline auto al_head(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.first; xs.second; }) return xs.first;
  else if constexpr (requires { xs.head; }) return xs.head;
  else if constexpr (requires { xs.front(); xs.empty(); } && !std::is_same_v<D, std::string>) return xs.empty() ? typename D::value_type{} : static_cast<typename D::value_type>(xs.front());
  else { (void)xs; return AlVal{}; }
}
template <typename C> inline auto al_tail(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.first; xs.second; }) return xs.second;
  else if constexpr (requires { xs.tail; }) return xs.tail;
  else if constexpr (requires { xs.begin(); xs.end(); xs.empty(); } && !std::is_same_v<D, std::string>) {
    if (xs.empty()) return D{};
    auto it = xs.begin(); ++it;
    return D(it, xs.end());
  } else { (void)xs; return AlVal{}; }
}
template <typename T> inline std::string al_str(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_same_v<D, std::string>) return x;
  else if constexpr (std::is_array_v<std::remove_reference_t<T>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<T>>>, char>) return std::string(x);
  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>) return x ? std::string(x) : std::string{};
  else if constexpr (std::is_same_v<D, std::string_view>) return std::string(x);
  else if constexpr (std::is_same_v<D, bool>) return x ? "t" : "nil";
  else if constexpr (std::is_integral_v<D>) return std::to_string(static_cast<int64_t>(x));
  else if constexpr (std::is_floating_point_v<D>) return std::to_string(static_cast<double>(x));
  else if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) return x.name;
  else if constexpr (std::is_same_v<D, AlVal>) return x.is_int() ? std::to_string(x.iv) : (x.is_f64() ? std::to_string(x.fv) : (x.kind == AlVal::Kind::Bool ? std::string("t") : (x.is_null() ? std::string("nil") : x.sv)));
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_str(*x) : std::string("nil");
  else { (void)x; return {}; }
}
template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {
  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());
  else { (void)b; }
  return a;
}
template <typename... Args> inline std::string al_cat(const Args&... args) {
  std::string out;
  (out.append(al_str(args)), ...);
  return out;
}
inline AlVal al_quasiquote(AlVal x) { return x; }
inline AlVal al_unquote(AlVal x) { return x; }
inline AlVal al_unquote_splice(AlVal x) { return x; }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}

/// Flatten a list of Alien-S v2 form groups preserving declaration order.
// local
[[nodiscard]] AlVal xa_acr_dio_concat(auto groups) {
  return al_reverse(xa_air_rt_w2p_concat_rev(groups, nullptr));
}

/// Single source of truth for the 22 dirty-I/O first-class builtin closures `(stem . arity)`.
// local
[[nodiscard]] AlVal xa_acr_dio_bclo_specs() {
  return sexp(
    al_cons("read_file", int64_t{1}),
    al_cons("write_file", int64_t{2}),
    al_cons("append_file", int64_t{2}),
    al_cons("bytes_write_file", int64_t{3}),
    al_cons("sys_stat", int64_t{1}),
    al_cons("sys_mkdir", int64_t{1}),
    al_cons("sys_rename", int64_t{2}),
    al_cons("sys_unlink", int64_t{1}),
    al_cons("read_line", int64_t{0}),
    al_cons("sys_exec", int64_t{2}),
    al_cons("proc_spawn", int64_t{1}),
    al_cons("proc_write", int64_t{2}),
    al_cons("proc_read_line", int64_t{1}),
    al_cons("proc_wait", int64_t{1}),
    al_cons("sys_lstat", int64_t{1}),
    al_cons("sys_readlink", int64_t{1}),
    al_cons("sys_getcwd", int64_t{0}),
    al_cons("sys_readdir", int64_t{1}),
    al_cons("shm_ring_call", int64_t{3}),
    al_cons("fd_flock", int64_t{2}),
    al_cons("fd_fdatasync", int64_t{1}),
    al_cons("fd_fsync_dir", int64_t{1})
  );
}

/// Slow-lane scalar `.data` globals emitted before the 64-quad `acr_dio_proc_refs` array:
/// - `acr_dio_d_*` / `acr_dio_deferred` / `acr_dio_retry_owner`: deferred flock FIFOs (5 ms and 25 ms) under
///   `acr_dio_q_lock` (`retry_owner`: 0 = unowned, wid+1 drains due retries, -(wid+1) owns the timer).
/// - `acr_dio_base/queued/running/slow`: elastic pool accounting and workers blocked in `rt_acr_dio_wait_fd`.
/// - `acr_dio_readers`: running external-readiness jobs capped at 56 so 8 of 64 workers always stay free for
///   unblocking ops (`proc-write` and OP 22 stream writes).
/// - `acr_dio_stdin_mode`: cached stdin read strategy (0 = unprobed, see `rt_acr_dio_stdin_mode`).
// local
[[nodiscard]] AlVal xa_acr_dio_scalar_globals_a() {
  return sexp(
    "acr_dio_inited",
    "acr_dio_init_lock",
    "acr_dio_nworkers",
    "acr_dio_q_lock",
    "acr_dio_q_head",
    "acr_dio_q_tail",
    "acr_dio_q_futex",
    "acr_dio_d_head",
    "acr_dio_d_tail",
    "acr_dio_d_backoff_head",
    "acr_dio_d_backoff_tail",
    "acr_dio_deferred",
    "acr_dio_retry_owner",
    "acr_dio_base",
    "acr_dio_queued",
    "acr_dio_running",
    "acr_dio_slow",
    "acr_dio_readers",
    "acr_dio_stdin_mode"
  );
}

/// Fast-lane scalar `.data` globals emitted after `acr_dio_proc_refs` (isolated FS + SHM OP 20 queue/pool).
// local
[[nodiscard]] AlVal xa_acr_dio_scalar_globals_b() {
  return sexp(
    "acr_dio_fast_inited",
    "acr_dio_fast_init_lock",
    "acr_dio_fast_nworkers",
    "acr_dio_fast_q_lock",
    "acr_dio_fast_q_head",
    "acr_dio_fast_q_tail",
    "acr_dio_fast_q_futex",
    "acr_dio_fast_base",
    "acr_dio_fast_queued",
    "acr_dio_fast_running",
    "acr_dio_fast_slow",
    "acr_dio_fast_readers"
  );
}

/// Emit `(label L) (quad-data 0)` for each label in `lbls` onto `acc`.
// local
[[nodiscard]] AlVal xa_acr_dio_quad_zero_labels(auto lbls, auto acc) {
  if (al_is_null(lbls)) {
    return acc;
  } else {
    return xa_acr_dio_quad_zero_labels(
      al_tail(lbls),
      xa_asm(acc, label(al_head(lbls)), quad_data(int64_t{0}))
    );
  }
}

/// Emit `n` consecutive `(quad-data 0)` words onto `acc`.
// local
[[nodiscard]] AlVal xa_acr_dio_quad_zeros(auto n, auto acc) {
  if (n <= int64_t{0}) {
    return acc;
  } else {
    return xa_acr_dio_quad_zeros(al_fx_sub(n, int64_t{1}), xa_asm(acc, quad_data(int64_t{0})));
  }
}

/// Emit `xa-rt-data-bclo` for each `(stem . arity)` in `specs` onto `acc`.
// local
[[nodiscard]] AlVal xa_acr_dio_emit_bclos(auto specs, auto acc) {
  if (al_is_null(specs)) {
    return acc;
  } else {
    const auto sp = al_head(specs);
    return xa_acr_dio_emit_bclos(
      al_tail(specs),
      xa_rt_data_bclo(
        al_cat("rt_acr_clo_io_", al_head(sp)),
        al_cat("rt_acr_io_", al_head(sp)),
        al_tail(sp),
        acc
      )
    );
  }
}

/// Map `(stem . arity)` specs to strings with prefix `pfx`.
// local
[[nodiscard]] AlVal xa_acr_dio_map_pfx(auto specs, auto pfx, auto acc) {
  if (al_is_null(specs)) {
    return al_reverse(acc);
  } else {
    return xa_acr_dio_map_pfx(
      al_tail(specs),
      pfx,
      al_cons(al_cat(pfx, al_head(al_head(specs))), acc)
    );
  }
}

/// Emit forward normalized .data IR for dirty I/O pool state and first-class builtin closures.
/// `acr_dio_proc_refs` holds 64 per-slot active dirty-I/O reference counts mirroring `rt_proc_tab[0..63]`:
/// reaping (`wait4`) waits until slot refcount == 0 after `waitid(WNOWAIT)` so no concurrent
/// proc-read-line/proc-write job can still advertise a reaped or reusable PID in `job+120`.
[[nodiscard]] AlVal xa_acr_dio_data_ir() {
  return al_reverse(xa_asm(
    nullptr,
    align8(),
    xa_acr_dio_quad_zero_labels(xa_acr_dio_scalar_globals_a()),
    label("acr_dio_proc_refs"),
    xa_acr_dio_quad_zeros(int64_t{64}),
    xa_acr_dio_quad_zero_labels(xa_acr_dio_scalar_globals_b()),
    xa_acr_dio_emit_bclos(xa_acr_dio_bclo_specs())
  ));
}

/// Return the exact list of static .data labels defined by xa-acr-dio-data-ir.
[[nodiscard]] AlVal xa_acr_dio_data_labels() {
  return al_append(xa_acr_dio_scalar_globals_a(), al_cons("acr_dio_proc_refs", al_append(xa_acr_dio_scalar_globals_b(), xa_acr_dio_map_pfx(xa_acr_dio_bclo_specs(), "rt_acr_clo_io_", nullptr))));
}

/// Return the exact quad-label relocation targets referenced by xa-acr-dio-data-ir.
[[nodiscard]] AlVal xa_acr_dio_reloc_targets() {
  return xa_acr_dio_map_pfx(xa_acr_dio_bclo_specs(), "rt_acr_io_", nullptr);
}

/// Return static AIR (data ...) forms for dirty I/O env key, empty string, and errors.
// local
[[nodiscard]] AlVal xa_acr_dio_data_forms() {
  return sexp(
    sexp(al_sym("data"), "acr_d_env_dirty_workers", "raw", "ALIEN_ACR_DIRTY_WORKERS="),
    sexp(al_sym("data"), "acr_d_dio_empty", "string", ""),
    sexp(al_sym("data"), "acr_d_dio_stdin_path", "raw", "/proc/self/fd/0"),
    sexp(
      al_sym("data"),
      "acr_d_msg_dio_init_err",
      "string",
      "ACR dirty I/O pool initialization error\n"
    ),
    sexp(al_sym("data"), "acr_d_dio_usrbin", "string", "/usr/bin/"),
    sexp(al_sym("data"), "acr_d_dio_bin", "string", "/bin/"),
    sexp(al_sym("data"), "acr_d_dio_usrlocbin", "string", "/usr/local/bin/"),
    sexp(al_sym("data"), "acr_d_dio_sexec_pre", "string", "sys-exec: cannot execute '"),
    sexp(al_sym("data"), "acr_d_dio_pspawn_pre", "string", "proc-spawn: cannot execute '"),
    sexp(
      al_sym("data"),
      "acr_d_dio_sexec_post",
      "string",
      "' (bare names resolve only in /usr/bin:/bin:/usr/local/bin; use ./x or an absolute path)"
    ),
    sexp(al_sym("data"), "acr_d_dio_sexec_post2", "string", "'"),
    sexp(al_sym("data"), "acr_d_dio_nl", "string", "\n"),
    sexp(
      al_sym("data"),
      "acr_d_dio_rl_toolarge",
      "string",
      "read-line exceeded 16 MiB limit\n"
    ),
    sexp(
      al_sym("data"),
      "acr_d_dio_proc_handle",
      "string",
      "proc: invalid or closed handle\n"
    ),
    sexp(
      al_sym("data"),
      "acr_d_dio_proc_full",
      "string",
      "proc-spawn: process table full\n"
    ),
    sexp(
      al_sym("data"),
      "acr_d_dio_argv_big",
      "string",
      "sys-exec/proc-spawn: argv exceeds 1048576 entries\n"
    ),
    sexp(
      al_sym("data"),
      "acr_d_dio_argv_bytes",
      "string",
      "sys-exec/proc-spawn: argv exceeds 16777216 bytes\n"
    )
  );
}

/// Emit the actor-side read-file wrapper that parks the caller during blocking reads.
// local
[[nodiscard]] AlVal xa_acr_dio_abi_read() {
  return sexp(sexp(al_sym("routine"), "rt_acr_io_read_file", sexp(sexp(al_sym("path"), al_sym("val"))), al_sym("->"), sexp(al_sym("val")), sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{2}), sexp(al_sym("call-void"), "rt_w1s_str_check_no_nul", al_sym("path")), sexp(
    al_sym("let*"),
    sexp(
      sexp(al_sym("act"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_current_actor")),
      sexp(
        al_sym("po"),
        al_sym("i64"),
        sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("path")), int64_t{2})
      ),
      sexp(
        al_sym("plen"),
        al_sym("i64"),
        sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("po")), int64_t{8})
      ),
      sexp(al_sym("sb"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("sandbox"))),
      sexp(
        al_sym("pstack"),
        al_sym("i64"),
        sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096}))
      ),
      sexp(
        al_sym("rstack"),
        al_sym("i64"),
        sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096}))
      ),
      sexp(
        al_sym("job"),
        al_sym("i64"),
        sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{128}))
      )
    ),
    sexp(
      al_sym("let-mv"),
      sexp(sexp(al_sym("pbuf"), al_sym("i64")), sexp(al_sym("pcap"), al_sym("i64"))),
      sexp(
        al_sym("call"),
        "rt_acr_dio_detach_cstr",
        sexp(al_sym("+"), al_sym("po"), int64_t{16}),
        al_sym("plen"),
        al_sym("pstack")
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("pbuf"), int64_t{0}),
        sexp(
          al_sym("progn"),
          sexp(al_sym("call-void"), "rt_w1s_io_err"),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("job")),
        int64_t{16},
        int64_t{1}
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("job")),
        int64_t{24},
        al_sym("pbuf")
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("job")),
        int64_t{32},
        al_sym("rstack")
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("job")),
        int64_t{40},
        int64_t{0}
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("job")),
        int64_t{48},
        al_sym("sb")
      ),
      sexp(al_sym("call-void"), "rt_acr_dio_submit_and_wait", al_sym("act"), al_sym("job")),
      sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("pbuf"), al_sym("pcap")),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("=="),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("job")),
            int64_t{88}
          ),
          int64_t{7}
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("sfd"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{56}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("!="),
              sexp(al_sym("call"), "rt_acr_dio_cancelled", al_sym("job")),
              int64_t{0}
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("sys-void"), al_sym("close"), al_sym("sfd")),
              sexp(al_sym("call-void"), "rt_w1s_io_err"),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("job")),
            int64_t{16},
            int64_t{21}
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("job")),
            int64_t{24},
            al_sym("sfd")
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("job")),
            int64_t{32},
            al_sym("rstack")
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("job")),
            int64_t{40},
            int64_t{0}
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("job")),
            int64_t{48},
            al_sym("sb")
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("job")),
            int64_t{56},
            int64_t{0}
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("job")),
            int64_t{64},
            int64_t{0}
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("job")),
            int64_t{72},
            int64_t{0}
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("job")),
            int64_t{88},
            int64_t{0}
          ),
          sexp(al_sym("call-void"), "rt_acr_dio_submit_and_wait", al_sym("act"), al_sym("job"))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("!="),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("job")),
            int64_t{88}
          ),
          int64_t{0}
        ),
        sexp(
          al_sym("progn"),
          sexp(al_sym("call-void"), "rt_w1s_io_err"),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("rbuf"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{56}
            )
          ),
          sexp(
            al_sym("rlen"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{64}
            )
          ),
          sexp(
            al_sym("rcap"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{72}
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("rlen"), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("rbuf"), al_sym("rcap")),
            sexp(al_sym("ret"), sexp(al_sym("data"), "acr_d_dio_empty"))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("sb"), int64_t{2}),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("tc"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("base"))),
              sexp(
                al_sym("totb"),
                al_sym("i64"),
                sexp(al_sym("and"), sexp(al_sym("+"), al_sym("rlen"), int64_t{24}), int64_t{-8})
              ),
              sexp(
                al_sym("used_sb"),
                al_sym("i64"),
                sexp(
                  al_sym("-"),
                  sexp(al_sym("hp-get")),
                  sexp(
                    al_sym("load"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("tc"), int64_t{408})),
                    int64_t{0}
                  )
                )
              ),
              sexp(
                al_sym("mlft"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("tc"), int64_t{336})),
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("u>"), al_sym("used_sb"), al_sym("mlft")),
                sexp(al_sym("u>"), al_sym("totb"), sexp(al_sym("-"), al_sym("mlft"), al_sym("used_sb")))
              ),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("rbuf"), al_sym("rcap")),
                sexp(al_sym("call-void"), "rt_w1s_fatal_sb_mem"),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            )
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("out"),
              al_sym("val"),
              sexp(al_sym("call"), "rt_w1s_str_alloc_large", al_sym("rlen"), int64_t{0})
            ),
            sexp(
              al_sym("oo"),
              al_sym("i64"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{2})
            )
          ),
          sexp(
            al_sym("call-void"),
            "rt_acr_dio_memcpy",
            sexp(al_sym("+"), al_sym("oo"), int64_t{16}),
            al_sym("rbuf"),
            al_sym("rlen")
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("oo")),
            int64_t{8},
            al_sym("rlen")
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("oo"), int64_t{16})),
            al_sym("rlen"),
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{0})
          ),
          sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("rbuf"), al_sym("rcap")),
          sexp(al_sym("ret"), al_sym("out"))
        )
      )
    )
  )));
}

/// Emit `(store i64 (i64->ptr job) off val)` statements for a list of `(off val)` pairs.
// local
[[nodiscard]] AlVal xa_acr_dio_job_init(auto pairs, auto acc) {
  if (al_is_null(pairs)) {
    return al_reverse(acc);
  } else {
    const auto p = al_head(pairs);
    return xa_acr_dio_job_init(
      al_tail(pairs),
      al_cons(al_quasiquote(sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("job")),
        al_unquote(al_head(p)),
        al_unquote(al_head(al_tail(p)))
      )), acc)
    );
  }
}

/// Build `rt_acr_io_write_file` (op=2) or `rt_acr_io_append_file` (op=3).
// local
[[nodiscard]] AlVal xa_acr_dio_mk_write_routine(auto rname, auto op) {
  return al_quasiquote(sexp(
    al_sym("routine"),
    al_unquote(rname),
    sexp(sexp(al_sym("path"), al_sym("val")), sexp(al_sym("content"), al_sym("val"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{4}),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("!="),
        sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("path")), int64_t{7}),
        int64_t{2}
      ),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_err_not_str"),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("!="),
        sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("content")), int64_t{7}),
        int64_t{2}
      ),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_err_not_str"),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(al_sym("call-void"), "rt_w1s_str_check_no_nul", al_sym("path")),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(al_sym("act"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_current_actor")),
        sexp(
          al_sym("po"),
          al_sym("i64"),
          sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("path")), int64_t{2})
        ),
        sexp(
          al_sym("plen"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("po")), int64_t{8})
        ),
        sexp(
          al_sym("co"),
          al_sym("i64"),
          sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("content")), int64_t{2})
        ),
        sexp(
          al_sym("clen"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("co")), int64_t{8})
        ),
        sexp(al_sym("sb"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("sandbox"))),
        sexp(
          al_sym("pstack"),
          al_sym("i64"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096}))
        ),
        sexp(
          al_sym("dstack"),
          al_sym("i64"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096}))
        ),
        sexp(
          al_sym("job"),
          al_sym("i64"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{128}))
        )
      ),
      sexp(
        al_sym("let-mv"),
        sexp(sexp(al_sym("pbuf"), al_sym("i64")), sexp(al_sym("pcap"), al_sym("i64"))),
        sexp(
          al_sym("call"),
          "rt_acr_dio_detach_cstr",
          sexp(al_sym("+"), al_sym("po"), int64_t{16}),
          al_sym("plen"),
          al_sym("pstack")
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("pbuf"), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_w1s_io_err"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("let-mv"),
          sexp(sexp(al_sym("dbuf"), al_sym("i64")), sexp(al_sym("dcap"), al_sym("i64"))),
          sexp(
            al_sym("call"),
            "rt_acr_dio_detach_bytes",
            sexp(al_sym("+"), al_sym("co"), int64_t{16}),
            al_sym("clen"),
            al_sym("dstack")
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("dbuf"), int64_t{0}),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("pbuf"), al_sym("pcap")),
              sexp(al_sym("call-void"), "rt_w1s_io_err"),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          al_unquote_splice(xa_acr_dio_job_init(
            al_quasiquote(sexp(
              sexp(int64_t{16}, al_unquote(op)),
              sexp(int64_t{24}, al_sym("pbuf")),
              sexp(int64_t{32}, al_sym("dbuf")),
              sexp(int64_t{40}, al_sym("clen")),
              sexp(int64_t{48}, al_sym("sb")),
              sexp(int64_t{56}, int64_t{0}),
              sexp(int64_t{64}, int64_t{0}),
              sexp(int64_t{88}, int64_t{0})
            )),
            nullptr
          )),
          sexp(al_sym("call-void"), "rt_acr_dio_submit_and_wait", al_sym("act"), al_sym("job")),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{88}
              ),
              int64_t{7}
            ),
            sexp(
              al_sym("call-void"),
              "rt_acr_dio_finish_write_handoff",
              al_sym("act"),
              al_sym("job"),
              al_sym("pbuf"),
              al_sym("dbuf"),
              al_sym("clen"),
              int64_t{420}
            )
          ),
          sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("dbuf"), al_sym("dcap")),
          sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("pbuf"), al_sym("pcap")),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{88}
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_w1s_io_err"),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(al_sym("ret"), sexp(al_sym("true")))
        )
      )
    )
  ));
}

/// Emit the shared slow-lane handoff and the write/append wrappers.
// local
[[nodiscard]] AlVal xa_acr_dio_abi_write() {
  return al_list(
    al_quasiquote(sexp(
      al_sym("routine"),
      "rt_acr_dio_finish_write_handoff",
      sexp(
        sexp(al_sym("act"), al_sym("i64")),
        sexp(al_sym("job"), al_sym("i64")),
        sexp(al_sym("pbuf"), al_sym("i64")),
        sexp(al_sym("dbuf"), al_sym("i64")),
        sexp(al_sym("dlen"), al_sym("i64")),
        sexp(al_sym("mflags"), al_sym("i64"))
      ),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("sfd"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{56}
            )
          ),
          sexp(
            al_sym("soff"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{64}
            )
          ),
          sexp(
            al_sym("oflags"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{104}
            )
          )
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("=="), int64_t{1}, int64_t{1}),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("!="),
              sexp(al_sym("call"), "rt_acr_dio_cancelled", al_sym("job")),
              int64_t{0}
            ),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("if"),
                sexp(al_sym(">="), al_sym("sfd"), int64_t{0}),
                sexp(al_sym("sys-void"), al_sym("close"), al_sym("sfd"))
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{88},
                int64_t{1}
              ),
              sexp(al_sym("ret"))
            )
          ),
          al_unquote_splice(xa_acr_dio_job_init(
            sexp(
              sexp(int64_t{16}, int64_t{22}),
              sexp(int64_t{24}, al_sym("sfd")),
              sexp(int64_t{32}, sexp(al_sym("+"), al_sym("dbuf"), al_sym("soff"))),
              sexp(int64_t{40}, sexp(al_sym("-"), al_sym("dlen"), al_sym("soff"))),
              sexp(int64_t{48}, al_sym("mflags")),
              sexp(int64_t{56}, int64_t{-1}),
              sexp(int64_t{64}, int64_t{0}),
              sexp(int64_t{88}, int64_t{0}),
              sexp(int64_t{96}, al_sym("pbuf")),
              sexp(int64_t{104}, al_sym("oflags"))
            ),
            nullptr
          )),
          sexp(al_sym("call-void"), "rt_acr_dio_submit_and_wait", al_sym("act"), al_sym("job")),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("err"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{88}
                )
              )
            ),
            sexp(al_sym("if"), sexp(al_sym("!="), al_sym("err"), int64_t{8}), sexp(al_sym("ret"))),
            sexp(
              al_sym("set!"),
              al_sym("sfd"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{56}
              )
            ),
            sexp(
              al_sym("set!"),
              al_sym("soff"),
              sexp(
                al_sym("+"),
                al_sym("soff"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{64}
                )
              )
            )
          )
        )
      )
    )),
    xa_acr_dio_mk_write_routine("rt_acr_io_write_file", int64_t{2}),
    xa_acr_dio_mk_write_routine("rt_acr_io_append_file", int64_t{3})
  );
}

/// Emit the bytes-write-file wrapper, which preserves the requested file mode.
// local
[[nodiscard]] AlVal xa_acr_dio_abi_bytes_write() {
  return sexp(sexp(
    al_sym("routine"),
    "rt_acr_io_bytes_write_file",
    sexp(
      sexp(al_sym("data_v"), al_sym("val")),
      sexp(al_sym("path"), al_sym("val")),
      sexp(al_sym("mode"), al_sym("val"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("call-void"), "rt_sb_chk_cap", int64_t{4}),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("sb"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("sandbox"))),
        sexp(al_sym("wp"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("path"))),
        sexp(al_sym("wd"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("data_v"))),
        sexp(al_sym("wm"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("mode")))
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wp"), int64_t{7}), int64_t{2}),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wd"), int64_t{7}), int64_t{2})
        ),
        sexp(
          al_sym("progn"),
          sexp(al_sym("call-void"), "rt_err_not_str"),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wm"), int64_t{7}), int64_t{0}),
        sexp(
          al_sym("progn"),
          sexp(al_sym("call-void"), "rt_prim_oob"),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("po"), al_sym("i64"), sexp(al_sym("-"), al_sym("wp"), int64_t{2})),
          sexp(
            al_sym("plen"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("po")), int64_t{8})
          ),
          sexp(al_sym("i"), al_sym("i64"), int64_t{0})
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("i"), al_sym("plen")),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i8"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("po"), int64_t{16})),
                  al_sym("i")
                )
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_err_nul"),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("act"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_current_actor")),
            sexp(al_sym("do_"), al_sym("i64"), sexp(al_sym("-"), al_sym("wd"), int64_t{2})),
            sexp(
              al_sym("dlen"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("do_")), int64_t{8})
            ),
            sexp(
              al_sym("m"),
              al_sym("i64"),
              sexp(al_sym("and"), sexp(al_sym("sar"), al_sym("wm"), int64_t{3}), int64_t{4095})
            ),
            sexp(
              al_sym("pstack"),
              al_sym("i64"),
              sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096}))
            ),
            sexp(
              al_sym("dstack"),
              al_sym("i64"),
              sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096}))
            ),
            sexp(
              al_sym("job"),
              al_sym("i64"),
              sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{128}))
            )
          ),
          sexp(
            al_sym("let-mv"),
            sexp(sexp(al_sym("pbuf"), al_sym("i64")), sexp(al_sym("pcap"), al_sym("i64"))),
            sexp(
              al_sym("call"),
              "rt_acr_dio_detach_cstr",
              sexp(al_sym("+"), al_sym("po"), int64_t{16}),
              al_sym("plen"),
              al_sym("pstack")
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("pbuf"), int64_t{0}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_err_io"),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            ),
            sexp(
              al_sym("let-mv"),
              sexp(sexp(al_sym("dbuf"), al_sym("i64")), sexp(al_sym("dcap"), al_sym("i64"))),
              sexp(
                al_sym("call"),
                "rt_acr_dio_detach_bytes",
                sexp(al_sym("+"), al_sym("do_"), int64_t{16}),
                al_sym("dlen"),
                al_sym("dstack")
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("dbuf"), int64_t{0}),
                sexp(
                  al_sym("progn"),
                  sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("pbuf"), al_sym("pcap")),
                  sexp(al_sym("call-void"), "rt_err_io"),
                  sexp(al_sym("ret"), sexp(nullptr))
                )
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{16},
                int64_t{4}
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{24},
                al_sym("pbuf")
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{32},
                al_sym("dbuf")
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{40},
                al_sym("dlen")
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{48},
                sexp(al_sym("or"), al_sym("m"), sexp(al_sym("shl"), al_sym("sb"), int64_t{16}))
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{56},
                int64_t{0}
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{64},
                int64_t{0}
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{88},
                int64_t{0}
              ),
              sexp(al_sym("call-void"), "rt_acr_dio_submit_and_wait", al_sym("act"), al_sym("job")),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("=="),
                  sexp(
                    al_sym("load"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("job")),
                    int64_t{88}
                  ),
                  int64_t{7}
                ),
                sexp(
                  al_sym("call-void"),
                  "rt_acr_dio_finish_write_handoff",
                  al_sym("act"),
                  al_sym("job"),
                  al_sym("pbuf"),
                  al_sym("dbuf"),
                  al_sym("dlen"),
                  sexp(al_sym("or"), al_sym("m"), int64_t{65536})
                )
              ),
              sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("dbuf"), al_sym("dcap")),
              sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("pbuf"), al_sym("pcap")),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("!="),
                  sexp(
                    al_sym("load"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("job")),
                    int64_t{88}
                  ),
                  int64_t{0}
                ),
                sexp(
                  al_sym("progn"),
                  sexp(al_sym("call-void"), "rt_err_io"),
                  sexp(al_sym("ret"), sexp(nullptr))
                )
              ),
              sexp(al_sym("ret"), sexp(al_sym("true")))
            )
          )
        )
      )
    )
  ));
}

/// Build `rt_acr_io_sys_stat` (op=5) or `rt_acr_io_sys_lstat` (op=10).
// local
[[nodiscard]] AlVal xa_acr_dio_mk_stat_routine(auto rname, auto op) {
  return al_quasiquote(sexp(
    al_sym("routine"),
    al_unquote(rname),
    sexp(sexp(al_sym("path"), al_sym("val"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{2}),
    sexp(al_sym("call-void"), "rt_w1s_str_check_no_nul", al_sym("path")),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(al_sym("act"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_current_actor")),
        sexp(
          al_sym("po"),
          al_sym("i64"),
          sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("path")), int64_t{2})
        ),
        sexp(
          al_sym("plen"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("po")), int64_t{8})
        ),
        sexp(
          al_sym("pstack"),
          al_sym("i64"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096}))
        ),
        sexp(
          al_sym("job"),
          al_sym("i64"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{128}))
        )
      ),
      sexp(
        al_sym("let-mv"),
        sexp(sexp(al_sym("pbuf"), al_sym("i64")), sexp(al_sym("pcap"), al_sym("i64"))),
        sexp(
          al_sym("call"),
          "rt_acr_dio_detach_cstr",
          sexp(al_sym("+"), al_sym("po"), int64_t{16}),
          al_sym("plen"),
          al_sym("pstack")
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("pbuf"), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_w1s_io_err"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        al_unquote_splice(xa_acr_dio_job_init(
          al_quasiquote(sexp(
            sexp(int64_t{16}, al_unquote(op)),
            sexp(int64_t{24}, al_sym("pbuf")),
            sexp(int64_t{32}, int64_t{0}),
            sexp(int64_t{40}, int64_t{0}),
            sexp(int64_t{48}, int64_t{0})
          )),
          nullptr
        )),
        sexp(al_sym("call-void"), "rt_acr_dio_submit_and_wait", al_sym("act"), al_sym("job")),
        sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("pbuf"), al_sym("pcap")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("rc"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{56}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("rc"), int64_t{0}),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("=="), al_sym("rc"), int64_t{-2}),
                sexp(al_sym("=="), al_sym("rc"), int64_t{-20}),
                sexp(al_sym("=="), al_sym("rc"), int64_t{-36})
              ),
              sexp(al_sym("ret"), sexp(nullptr)),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_w1s_io_err"),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            )
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("mode"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{64}
                )
              ),
              sexp(
                al_sym("fsize"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{72}
                )
              ),
              sexp(
                al_sym("mtime"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{80}
                )
              ),
              sexp(
                al_sym("dir_v"),
                al_sym("val"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), sexp(al_sym("and"), al_sym("mode"), int64_t{61440}), int64_t{16384}),
                  sexp(al_sym("true")),
                  sexp(nullptr)
                )
              ),
              sexp(
                al_sym("l1"),
                al_sym("val"),
                sexp(al_sym("call"), "rt_b_cons", al_sym("dir_v"), sexp(nullptr))
              ),
              sexp(
                al_sym("l2"),
                al_sym("val"),
                sexp(
                  al_sym("call"),
                  "rt_b_cons",
                  sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("mode"), int64_t{3})),
                  al_sym("l1")
                )
              ),
              sexp(
                al_sym("mt_v"),
                al_sym("val"),
                sexp(al_sym("call"), "rt_i64_to_val", al_sym("mtime"))
              ),
              sexp(
                al_sym("l3"),
                al_sym("val"),
                sexp(al_sym("call"), "rt_b_cons", al_sym("mt_v"), al_sym("l2"))
              ),
              sexp(
                al_sym("sz_v"),
                al_sym("val"),
                sexp(al_sym("call"), "rt_i64_to_val", al_sym("fsize"))
              )
            ),
            sexp(al_sym("tailcall"), "rt_b_cons", al_sym("sz_v"), al_sym("l3"))
          )
        )
      )
    )
  ));
}

/// Build a 1-path bool-returning dirty-pool wrapper (`rt_acr_io_sys_mkdir`, `rt_acr_io_sys_unlink`).
// local
[[nodiscard]] AlVal xa_acr_dio_mk_path_bool_routine(auto rname, auto op, auto res_form) {
  return al_quasiquote(sexp(
    al_sym("routine"),
    al_unquote(rname),
    sexp(sexp(al_sym("path"), al_sym("val"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{4}),
    sexp(al_sym("call-void"), "rt_w1s_str_check_no_nul", al_sym("path")),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(al_sym("act"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_current_actor")),
        sexp(
          al_sym("po"),
          al_sym("i64"),
          sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("path")), int64_t{2})
        ),
        sexp(
          al_sym("plen"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("po")), int64_t{8})
        ),
        sexp(
          al_sym("pstack"),
          al_sym("i64"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096}))
        ),
        sexp(
          al_sym("job"),
          al_sym("i64"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{128}))
        )
      ),
      sexp(
        al_sym("let-mv"),
        sexp(sexp(al_sym("pbuf"), al_sym("i64")), sexp(al_sym("pcap"), al_sym("i64"))),
        sexp(
          al_sym("call"),
          "rt_acr_dio_detach_cstr",
          sexp(al_sym("+"), al_sym("po"), int64_t{16}),
          al_sym("plen"),
          al_sym("pstack")
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("pbuf"), int64_t{0}),
          sexp(al_sym("ret"), sexp(nullptr))
        ),
        al_unquote_splice(xa_acr_dio_job_init(
          al_quasiquote(sexp(
            sexp(int64_t{16}, al_unquote(op)),
            sexp(int64_t{24}, al_sym("pbuf")),
            sexp(int64_t{32}, int64_t{0}),
            sexp(int64_t{40}, int64_t{0}),
            sexp(int64_t{48}, int64_t{0})
          )),
          nullptr
        )),
        sexp(al_sym("call-void"), "rt_acr_dio_submit_and_wait", al_sym("act"), al_sym("job")),
        sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("pbuf"), al_sym("pcap")),
        al_unquote(res_form)
      )
    )
  ));
}

/// Emit the stat, mkdir, rename, and unlink wrappers.
// local
[[nodiscard]] AlVal xa_acr_dio_abi_metadata() {
  return al_list(
    xa_acr_dio_mk_stat_routine("rt_acr_io_sys_stat", int64_t{5}),
    xa_acr_dio_mk_path_bool_routine(
      "rt_acr_io_sys_mkdir",
      int64_t{6},
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("rc"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{56}
            )
          )
        ),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("=="), al_sym("rc"), int64_t{0}),
              sexp(al_sym("=="), al_sym("rc"), int64_t{-17})
            ),
            sexp(al_sym("true")),
            sexp(nullptr)
          )
        )
      )
    ),
    al_quasiquote(sexp(
      al_sym("routine"),
      "rt_acr_io_sys_rename",
      sexp(sexp(al_sym("src"), al_sym("val")), sexp(al_sym("dst"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{4}),
      sexp(al_sym("call-void"), "rt_w1s_str_check_no_nul", al_sym("src")),
      sexp(al_sym("call-void"), "rt_w1s_str_check_no_nul", al_sym("dst")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("act"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_current_actor")),
          sexp(
            al_sym("so"),
            al_sym("i64"),
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("src")), int64_t{2})
          ),
          sexp(
            al_sym("slen"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("so")), int64_t{8})
          ),
          sexp(
            al_sym("do_"),
            al_sym("i64"),
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("dst")), int64_t{2})
          ),
          sexp(
            al_sym("dlen"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("do_")), int64_t{8})
          ),
          sexp(
            al_sym("sstack"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096}))
          ),
          sexp(
            al_sym("dstack"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096}))
          ),
          sexp(
            al_sym("job"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{128}))
          )
        ),
        sexp(
          al_sym("let-mv"),
          sexp(sexp(al_sym("sbuf"), al_sym("i64")), sexp(al_sym("scap"), al_sym("i64"))),
          sexp(
            al_sym("call"),
            "rt_acr_dio_detach_cstr",
            sexp(al_sym("+"), al_sym("so"), int64_t{16}),
            al_sym("slen"),
            al_sym("sstack")
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("sbuf"), int64_t{0}),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          sexp(
            al_sym("let-mv"),
            sexp(sexp(al_sym("dbuf"), al_sym("i64")), sexp(al_sym("dcap"), al_sym("i64"))),
            sexp(
              al_sym("call"),
              "rt_acr_dio_detach_cstr",
              sexp(al_sym("+"), al_sym("do_"), int64_t{16}),
              al_sym("dlen"),
              al_sym("dstack")
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("dbuf"), int64_t{0}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("sbuf"), al_sym("scap")),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            ),
            al_unquote_splice(xa_acr_dio_job_init(
              sexp(
                sexp(int64_t{16}, int64_t{7}),
                sexp(int64_t{24}, al_sym("sbuf")),
                sexp(int64_t{32}, al_sym("dbuf")),
                sexp(int64_t{40}, int64_t{0}),
                sexp(int64_t{48}, int64_t{0})
              ),
              nullptr
            )),
            sexp(al_sym("call-void"), "rt_acr_dio_submit_and_wait", al_sym("act"), al_sym("job")),
            sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("dbuf"), al_sym("dcap")),
            sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("sbuf"), al_sym("scap")),
            sexp(
              al_sym("ret"),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("=="),
                  sexp(
                    al_sym("load"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("job")),
                    int64_t{56}
                  ),
                  int64_t{0}
                ),
                sexp(al_sym("true")),
                sexp(nullptr)
              )
            )
          )
        )
      )
    )),
    xa_acr_dio_mk_path_bool_routine(
      "rt_acr_io_sys_unlink",
      int64_t{8},
      sexp(
        al_sym("ret"),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("=="),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{56}
            ),
            int64_t{0}
          ),
          sexp(al_sym("true")),
          sexp(nullptr)
        )
      )
    )
  );
}

/// Emit the lstat, readlink, and getcwd wrappers.
// local
[[nodiscard]] AlVal xa_acr_dio_abi_paths() {
  return al_list(
    xa_acr_dio_mk_stat_routine("rt_acr_io_sys_lstat", int64_t{10}),
    al_quasiquote(sexp(
      al_sym("routine"),
      "rt_acr_io_sys_readlink",
      sexp(sexp(al_sym("path"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{2}),
      sexp(al_sym("call-void"), "rt_w1s_str_check_no_nul", al_sym("path")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("act"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_current_actor")),
          sexp(
            al_sym("po"),
            al_sym("i64"),
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("path")), int64_t{2})
          ),
          sexp(
            al_sym("plen"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("po")), int64_t{8})
          ),
          sexp(
            al_sym("pstack"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096}))
          ),
          sexp(
            al_sym("ostack"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096}))
          ),
          sexp(
            al_sym("job"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{128}))
          )
        ),
        sexp(
          al_sym("let-mv"),
          sexp(sexp(al_sym("pbuf"), al_sym("i64")), sexp(al_sym("pcap"), al_sym("i64"))),
          sexp(
            al_sym("call"),
            "rt_acr_dio_detach_cstr",
            sexp(al_sym("+"), al_sym("po"), int64_t{16}),
            al_sym("plen"),
            al_sym("pstack")
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("pbuf"), int64_t{0}),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          al_unquote_splice(xa_acr_dio_job_init(
            sexp(
              sexp(int64_t{16}, int64_t{11}),
              sexp(int64_t{24}, al_sym("pbuf")),
              sexp(int64_t{32}, al_sym("ostack")),
              sexp(int64_t{40}, int64_t{0}),
              sexp(int64_t{48}, int64_t{0})
            ),
            nullptr
          )),
          sexp(al_sym("call-void"), "rt_acr_dio_submit_and_wait", al_sym("act"), al_sym("job")),
          sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("pbuf"), al_sym("pcap")),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("rc"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{56}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("<"), al_sym("rc"), int64_t{0}),
                sexp(al_sym(">="), al_sym("rc"), int64_t{4096})
              ),
              sexp(al_sym("ret"), sexp(nullptr))
            ),
            sexp(
              al_sym("ret"),
              sexp(al_sym("call"), "rt_w1s_str_from_buf", al_sym("ostack"), al_sym("rc"))
            )
          )
        )
      )
    )),
    al_quasiquote(sexp(
      al_sym("routine"),
      "rt_acr_io_sys_getcwd",
      nullptr,
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{2}),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("act"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_current_actor")),
          sexp(
            al_sym("ostack"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096}))
          ),
          sexp(
            al_sym("job"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{128}))
          )
        ),
        al_unquote_splice(xa_acr_dio_job_init(
          sexp(
            sexp(int64_t{16}, int64_t{12}),
            sexp(int64_t{24}, al_sym("ostack")),
            sexp(int64_t{32}, int64_t{0}),
            sexp(int64_t{40}, int64_t{0}),
            sexp(int64_t{48}, int64_t{0})
          ),
          nullptr
        )),
        sexp(al_sym("call-void"), "rt_acr_dio_submit_and_wait", al_sym("act"), al_sym("job")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("rc"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{56}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("rc"), int64_t{2}),
              sexp(
                al_sym("!="),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load"),
                    al_sym("i8"),
                    sexp(al_sym("i64->ptr"), al_sym("ostack")),
                    int64_t{0}
                  )
                ),
                int64_t{47}
              )
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_w1s_io_err"),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("ret"),
            sexp(
              al_sym("call"),
              "rt_w1s_str_from_buf",
              al_sym("ostack"),
              sexp(al_sym("-"), al_sym("rc"), int64_t{1})
            )
          )
        )
      )
    ))
  );
}

/// Emit the readdir wrapper that unpacks names on the actor heap.
// local
[[nodiscard]] AlVal xa_acr_dio_abi_directory() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_io_sys_readdir",
      sexp(sexp(al_sym("path"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{2}),
      sexp(al_sym("call-void"), "rt_w1s_str_check_no_nul", al_sym("path")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("act"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_current_actor")),
          sexp(
            al_sym("po"),
            al_sym("i64"),
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("path")), int64_t{2})
          ),
          sexp(
            al_sym("plen"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("po")), int64_t{8})
          ),
          sexp(
            al_sym("pstack"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096}))
          ),
          sexp(
            al_sym("ostack"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096}))
          ),
          sexp(
            al_sym("job"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{128}))
          )
        ),
        sexp(
          al_sym("let-mv"),
          sexp(sexp(al_sym("pbuf"), al_sym("i64")), sexp(al_sym("pcap"), al_sym("i64"))),
          sexp(
            al_sym("call"),
            "rt_acr_dio_detach_cstr",
            sexp(al_sym("+"), al_sym("po"), int64_t{16}),
            al_sym("plen"),
            al_sym("pstack")
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("pbuf"), int64_t{0}),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("job")),
            int64_t{16},
            int64_t{13}
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("job")),
            int64_t{24},
            al_sym("pbuf")
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("job")),
            int64_t{32},
            al_sym("ostack")
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("job")),
            int64_t{40},
            int64_t{0}
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("job")),
            int64_t{48},
            int64_t{0}
          ),
          sexp(al_sym("call-void"), "rt_acr_dio_submit_and_wait", al_sym("act"), al_sym("job")),
          sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("pbuf"), al_sym("pcap")),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("err"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{88}
                )
              ),
              sexp(
                al_sym("rbuf"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{56}
                )
              ),
              sexp(
                al_sym("rused"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{64}
                )
              ),
              sexp(
                al_sym("rcap"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{72}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("err"), int64_t{0}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("rbuf"), al_sym("rcap")),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(al_sym("acc"), al_sym("val"), sexp(nullptr)),
                sexp(al_sym("off"), al_sym("i64"), int64_t{0})
              ),
              sexp(
                al_sym("while"),
                sexp(al_sym("<"), al_sym("off"), al_sym("rused")),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(al_sym("nlen"), al_sym("i64"), int64_t{0}),
                    sexp(al_sym("np"), al_sym("i64"), sexp(al_sym("+"), al_sym("rbuf"), al_sym("off")))
                  ),
                  sexp(
                    al_sym("while"),
                    sexp(
                      al_sym("!="),
                      sexp(
                        al_sym("zext"),
                        al_sym("i64"),
                        sexp(
                          al_sym("load"),
                          al_sym("i8"),
                          sexp(al_sym("i64->ptr"), al_sym("np")),
                          al_sym("nlen")
                        )
                      ),
                      int64_t{0}
                    ),
                    sexp(al_sym("set!"), al_sym("nlen"), sexp(al_sym("+"), al_sym("nlen"), int64_t{1}))
                  ),
                  sexp(
                    al_sym("let"),
                    sexp(
                      sexp(
                        al_sym("s"),
                        al_sym("val"),
                        sexp(al_sym("call"), "rt_w1s_str_from_buf", al_sym("np"), al_sym("nlen"))
                      )
                    ),
                    sexp(
                      al_sym("set!"),
                      al_sym("acc"),
                      sexp(al_sym("call"), "rt_b_cons", al_sym("s"), al_sym("acc"))
                    )
                  ),
                  sexp(
                    al_sym("set!"),
                    al_sym("off"),
                    sexp(al_sym("+"), sexp(al_sym("+"), al_sym("off"), al_sym("nlen")), int64_t{1})
                  )
                )
              ),
              sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("rbuf"), al_sym("rcap")),
              sexp(al_sym("ret"), al_sym("acc"))
            )
          )
        )
      )
    )
  );
}

/// Emit stdin read-line and the shared result conversion for subprocess pipes.
// local
[[nodiscard]] AlVal xa_acr_dio_abi_read_line() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_dio_finish_read_line",
      sexp(sexp(al_sym("job"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("err"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{88}
            )
          ),
          sexp(
            al_sym("buf"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{56}
            )
          ),
          sexp(
            al_sym("n"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{64}
            )
          ),
          sexp(
            al_sym("cap"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{72}
            )
          ),
          sexp(
            al_sym("got"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{80}
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("err"), int64_t{5}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "acr_d_dio_proc_handle")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("err"), int64_t{3}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "acr_d_dio_rl_toolarge")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("err"), int64_t{2}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_sandbox_mem_err"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), al_sym("err"), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_w1s_io_err"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("got"), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("buf"), al_sym("cap")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym(">"), al_sym("n"), int64_t{0}),
            sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2})
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("tc"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("base"))),
              sexp(
                al_sym("used_sb"),
                al_sym("i64"),
                sexp(
                  al_sym("-"),
                  sexp(al_sym("hp-get")),
                  sexp(
                    al_sym("load"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("tc"), int64_t{408})),
                    int64_t{0}
                  )
                )
              ),
              sexp(
                al_sym("mlft"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("tc"), int64_t{336})),
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("u>"), al_sym("used_sb"), al_sym("mlft")),
                sexp(
                  al_sym("u>"),
                  sexp(
                    al_sym("+"),
                    al_sym("cap"),
                    sexp(al_sym("and"), sexp(al_sym("+"), al_sym("n"), int64_t{24}), int64_t{-8})
                  ),
                  sexp(al_sym("-"), al_sym("mlft"), al_sym("used_sb"))
                )
              ),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("buf"), al_sym("cap")),
                sexp(al_sym("call-void"), "rt_sandbox_mem_err"),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            )
          )
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("s"),
              al_sym("val"),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("n"), int64_t{0}),
                sexp(al_sym("data"), "acr_d_dio_empty"),
                sexp(al_sym("call"), "rt_w1s_str_from_buf", al_sym("buf"), al_sym("n"))
              )
            )
          ),
          sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("buf"), al_sym("cap")),
          sexp(al_sym("ret"), al_sym("s"))
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_io_read_line",
      nullptr,
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{1}),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("!="),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_rl_stdin_poison")),
            int64_t{0}
          ),
          int64_t{0}
        ),
        sexp(
          al_sym("progn"),
          sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "acr_d_dio_rl_toolarge")),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("act"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_current_actor")),
          sexp(al_sym("sb_rem"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_dio_sb_rem")),
          sexp(
            al_sym("job"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{128}))
          )
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("job")),
          int64_t{16},
          int64_t{14}
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("job")),
          int64_t{24},
          al_sym("sb_rem")
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("job")),
          int64_t{32},
          int64_t{0}
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("job")),
          int64_t{40},
          int64_t{0}
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("job")),
          int64_t{48},
          int64_t{0}
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("job")),
          int64_t{56},
          int64_t{0}
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("job")),
          int64_t{64},
          int64_t{0}
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("job")),
          int64_t{72},
          int64_t{0}
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("job")),
          int64_t{80},
          int64_t{0}
        ),
        sexp(al_sym("call-void"), "rt_acr_dio_submit_and_wait", al_sym("act"), al_sym("job")),
        sexp(al_sym("ret"), sexp(al_sym("call"), "rt_acr_dio_finish_read_line", al_sym("job")))
      )
    )
  );
}

/// Emit the sys-exec wrapper that marshals input and reconstructs the result.
// local
[[nodiscard]] AlVal xa_acr_dio_abi_exec() {
  return sexp(sexp(al_sym("routine"), "rt_acr_io_sys_exec", sexp(sexp(al_sym("argv"), al_sym("val")), sexp(al_sym("stdin_str"), al_sym("val"))), al_sym("->"), sexp(al_sym("val")), sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{16}), sexp(
    al_sym("if"),
    sexp(
      al_sym("!="),
      sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("stdin_str")), int64_t{7}),
      int64_t{2}
    ),
    sexp(
      al_sym("progn"),
      sexp(al_sym("call-void"), "rt_err_not_str"),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(al_sym("let*"), sexp(
    sexp(al_sym("act"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_current_actor")),
    sexp(
      al_sym("so"),
      al_sym("i64"),
      sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("stdin_str")), int64_t{2})
    ),
    sexp(
      al_sym("sin_len"),
      al_sym("i64"),
      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("so")), int64_t{8})
    ),
    sexp(al_sym("sb_rem"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_dio_sb_rem")),
    sexp(
      al_sym("avstack"),
      al_sym("i64"),
      sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096}))
    ),
    sexp(
      al_sym("instack"),
      al_sym("i64"),
      sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096}))
    ),
    sexp(
      al_sym("job"),
      al_sym("i64"),
      sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{128}))
    )
  ), sexp(al_sym("let-mv"), sexp(sexp(al_sym("av_buf"), al_sym("i64")), sexp(al_sym("av_cap"), al_sym("i64"))), sexp(al_sym("call"), "rt_acr_dio_detach_argv", al_sym("argv"), al_sym("avstack")), sexp(
    al_sym("if"),
    sexp(al_sym("=="), al_sym("av_buf"), int64_t{0}),
    sexp(
      al_sym("progn"),
      sexp(al_sym("call-void"), "rt_w1s_io_err"),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(
    al_sym("let-mv"),
    sexp(sexp(al_sym("in_buf"), al_sym("i64")), sexp(al_sym("in_cap"), al_sym("i64"))),
    sexp(
      al_sym("call"),
      "rt_acr_dio_detach_bytes",
      sexp(al_sym("+"), al_sym("so"), int64_t{16}),
      al_sym("sin_len"),
      al_sym("instack")
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), al_sym("in_buf"), int64_t{0}),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("av_buf"), al_sym("av_cap")),
        sexp(al_sym("call-void"), "rt_w1s_io_err"),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), al_sym("job")),
      int64_t{16},
      int64_t{15}
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), al_sym("job")),
      int64_t{24},
      al_sym("av_buf")
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), al_sym("job")),
      int64_t{32},
      al_sym("in_buf")
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), al_sym("job")),
      int64_t{40},
      al_sym("sin_len")
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), al_sym("job")),
      int64_t{48},
      al_sym("sb_rem")
    ),
    sexp(al_sym("call-void"), "rt_acr_dio_submit_and_wait", al_sym("act"), al_sym("job")),
    sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("in_buf"), al_sym("in_cap")),
    sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("av_buf"), al_sym("av_cap")),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("err"),
          al_sym("i64"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("job")),
            int64_t{88}
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("err"), int64_t{2}),
        sexp(
          al_sym("progn"),
          sexp(al_sym("call-void"), "rt_w1s_fatal_sb_mem"),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), al_sym("err"), int64_t{0}),
        sexp(
          al_sym("progn"),
          sexp(al_sym("call-void"), "rt_w1s_io_err"),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("code"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{56}
            )
          ),
          sexp(
            al_sym("out_buf"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{64}
            )
          ),
          sexp(
            al_sym("out_used"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{72}
            )
          ),
          sexp(
            al_sym("out_cap"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{80}
            )
          ),
          sexp(
            al_sym("err_buf"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{96}
            )
          ),
          sexp(
            al_sym("err_used"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{104}
            )
          ),
          sexp(
            al_sym("err_cap"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{112}
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("u>"), al_sym("out_used"), int64_t{536870880}),
            sexp(al_sym("u>"), al_sym("err_used"), int64_t{536870880})
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("out_buf"), al_sym("out_cap")),
            sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("err_buf"), al_sym("err_cap")),
            sexp(al_sym("call-void"), "rt_prim_oob"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("tc"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("base"))),
              sexp(
                al_sym("need"),
                al_sym("i64"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("+"), al_sym("out_used"), al_sym("err_used")),
                  int64_t{256}
                )
              ),
              sexp(
                al_sym("used_sb"),
                al_sym("i64"),
                sexp(
                  al_sym("-"),
                  sexp(al_sym("hp-get")),
                  sexp(
                    al_sym("load"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("tc"), int64_t{408})),
                    int64_t{0}
                  )
                )
              ),
              sexp(
                al_sym("mlft"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("tc"), int64_t{336})),
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("u>"), al_sym("used_sb"), al_sym("mlft")),
                sexp(al_sym("u>"), al_sym("need"), sexp(al_sym("-"), al_sym("mlft"), al_sym("used_sb")))
              ),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("out_buf"), al_sym("out_cap")),
                sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("err_buf"), al_sym("err_cap")),
                sexp(al_sym("call-void"), "rt_w1s_fatal_sb_mem"),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            )
          )
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("out_s"),
              al_sym("val"),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("out_used"), int64_t{0}),
                sexp(al_sym("data"), "acr_d_dio_empty"),
                sexp(al_sym("call"), "rt_w1s_str_from_buf", al_sym("out_buf"), al_sym("out_used"))
              )
            )
          ),
          sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("out_buf"), al_sym("out_cap")),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("err_s"),
                al_sym("val"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("err_used"), int64_t{0}),
                  sexp(al_sym("data"), "acr_d_dio_empty"),
                  sexp(al_sym("call"), "rt_w1s_str_from_buf", al_sym("err_buf"), al_sym("err_used"))
                )
              )
            ),
            sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("err_buf"), al_sym("err_cap")),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("l1"),
                  al_sym("val"),
                  sexp(al_sym("call"), "rt_b_cons", al_sym("err_s"), sexp(nullptr))
                ),
                sexp(
                  al_sym("l2"),
                  al_sym("val"),
                  sexp(al_sym("call"), "rt_b_cons", al_sym("out_s"), al_sym("l1"))
                )
              ),
              sexp(
                al_sym("tailcall"),
                "rt_b_cons",
                sexp(al_sym("fix-word"), sexp(al_sym("shl"), al_sym("code"), int64_t{3})),
                al_sym("l2")
              )
            )
          )
        )
      )
    )
  )))));
}

/// Emit the proc-spawn and proc-write wrappers.
// local
[[nodiscard]] AlVal xa_acr_dio_abi_proc_input() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_io_proc_spawn",
      sexp(sexp(al_sym("argv"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{16}),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("act"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_current_actor")),
          sexp(
            al_sym("avstack"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096}))
          ),
          sexp(
            al_sym("job"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{128}))
          )
        ),
        sexp(
          al_sym("let-mv"),
          sexp(sexp(al_sym("av_buf"), al_sym("i64")), sexp(al_sym("av_cap"), al_sym("i64"))),
          sexp(al_sym("call"), "rt_acr_dio_detach_argv", al_sym("argv"), al_sym("avstack")),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("av_buf"), int64_t{0}),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_w1s_io_err"),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("job")),
            int64_t{16},
            int64_t{16}
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("job")),
            int64_t{24},
            al_sym("av_buf")
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("job")),
            int64_t{32},
            int64_t{0}
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("job")),
            int64_t{40},
            int64_t{0}
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("job")),
            int64_t{48},
            int64_t{0}
          ),
          sexp(al_sym("call-void"), "rt_acr_dio_submit_and_wait", al_sym("act"), al_sym("job")),
          sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("av_buf"), al_sym("av_cap")),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("err"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{88}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("err"), int64_t{4}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "acr_d_dio_proc_full")),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("err"), int64_t{0}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_w1s_io_err"),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            ),
            sexp(
              al_sym("ret"),
              sexp(
                al_sym("fix-word"),
                sexp(
                  al_sym("shl"),
                  sexp(
                    al_sym("load"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("job")),
                    int64_t{56}
                  ),
                  int64_t{3}
                )
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_io_proc_write",
      sexp(sexp(al_sym("h"), al_sym("val")), sexp(al_sym("data"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{16}),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("hw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("h"))),
          sexp(al_sym("dw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("data")))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("hw"), int64_t{7}), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "acr_d_dio_proc_handle")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("hi"), al_sym("i64"), sexp(al_sym("sar"), al_sym("hw"), int64_t{3}))),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("hi"), int64_t{64}),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "acr_d_dio_proc_handle")),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("act"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_current_actor")),
              sexp(
                al_sym("job"),
                al_sym("i64"),
                sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{128}))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("dw"), int64_t{7}),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{16},
                  int64_t{17}
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{24},
                  al_sym("hi")
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{32},
                  int64_t{0}
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{40},
                  int64_t{-1}
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{48},
                  int64_t{0}
                ),
                sexp(al_sym("call-void"), "rt_acr_dio_submit_and_wait", al_sym("act"), al_sym("job")),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("err"),
                      al_sym("i64"),
                      sexp(
                        al_sym("load"),
                        al_sym("i64"),
                        sexp(al_sym("i64->ptr"), al_sym("job")),
                        int64_t{88}
                      )
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("err"), int64_t{5}),
                    sexp(
                      al_sym("progn"),
                      sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "acr_d_dio_proc_handle")),
                      sexp(al_sym("ret"), sexp(nullptr))
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("!="), al_sym("err"), int64_t{0}),
                    sexp(
                      al_sym("progn"),
                      sexp(al_sym("call-void"), "rt_w1s_io_err"),
                      sexp(al_sym("ret"), sexp(nullptr))
                    )
                  ),
                  sexp(al_sym("ret"), sexp(al_sym("true")))
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("dw"), int64_t{7}), int64_t{2}),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_err_not_str"),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            ),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(al_sym("so"), al_sym("i64"), sexp(al_sym("-"), al_sym("dw"), int64_t{2})),
                sexp(
                  al_sym("slen"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("so")), int64_t{8})
                ),
                sexp(
                  al_sym("dstack"),
                  al_sym("i64"),
                  sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096}))
                )
              ),
              sexp(
                al_sym("let-mv"),
                sexp(sexp(al_sym("dbuf"), al_sym("i64")), sexp(al_sym("dcap"), al_sym("i64"))),
                sexp(
                  al_sym("call"),
                  "rt_acr_dio_detach_bytes",
                  sexp(al_sym("+"), al_sym("so"), int64_t{16}),
                  al_sym("slen"),
                  al_sym("dstack")
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("dbuf"), int64_t{0}),
                  sexp(
                    al_sym("progn"),
                    sexp(al_sym("call-void"), "rt_w1s_io_err"),
                    sexp(al_sym("ret"), sexp(nullptr))
                  )
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{16},
                  int64_t{17}
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{24},
                  al_sym("hi")
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{32},
                  al_sym("dbuf")
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{40},
                  al_sym("slen")
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{48},
                  int64_t{0}
                ),
                sexp(al_sym("call-void"), "rt_acr_dio_submit_and_wait", al_sym("act"), al_sym("job")),
                sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("dbuf"), al_sym("dcap")),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("err"),
                      al_sym("i64"),
                      sexp(
                        al_sym("load"),
                        al_sym("i64"),
                        sexp(al_sym("i64->ptr"), al_sym("job")),
                        int64_t{88}
                      )
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("err"), int64_t{5}),
                    sexp(
                      al_sym("progn"),
                      sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "acr_d_dio_proc_handle")),
                      sexp(al_sym("ret"), sexp(nullptr))
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("!="), al_sym("err"), int64_t{0}),
                    sexp(
                      al_sym("progn"),
                      sexp(al_sym("call-void"), "rt_w1s_io_err"),
                      sexp(al_sym("ret"), sexp(nullptr))
                    )
                  ),
                  sexp(al_sym("ret"), sexp(al_sym("true")))
                )
              )
            )
          )
        )
      )
    )
  );
}

/// Emit the proc-read-line and proc-wait wrappers.
// local
[[nodiscard]] AlVal xa_acr_dio_abi_proc_output() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_io_proc_read_line",
      sexp(sexp(al_sym("h"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{16}),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("hw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("h")))),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("hw"), int64_t{7}), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "acr_d_dio_proc_handle")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("hi"), al_sym("i64"), sexp(al_sym("sar"), al_sym("hw"), int64_t{3}))),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("hi"), int64_t{64}),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "acr_d_dio_proc_handle")),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("act"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_current_actor")),
              sexp(al_sym("sb_rem"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_dio_sb_rem")),
              sexp(
                al_sym("job"),
                al_sym("i64"),
                sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{128}))
              )
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{16},
              int64_t{18}
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{24},
              al_sym("hi")
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{32},
              al_sym("sb_rem")
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{40},
              int64_t{0}
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{48},
              int64_t{0}
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{56},
              int64_t{0}
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{64},
              int64_t{0}
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{72},
              int64_t{0}
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{80},
              int64_t{0}
            ),
            sexp(al_sym("call-void"), "rt_acr_dio_submit_and_wait", al_sym("act"), al_sym("job")),
            sexp(al_sym("ret"), sexp(al_sym("call"), "rt_acr_dio_finish_read_line", al_sym("job")))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_io_proc_wait",
      sexp(sexp(al_sym("h"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{16}),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("hw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("h")))),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("hw"), int64_t{7}), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "acr_d_dio_proc_handle")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("hi"), al_sym("i64"), sexp(al_sym("sar"), al_sym("hw"), int64_t{3}))),
          sexp(
            al_sym("if"),
            sexp(al_sym("<"), al_sym("hi"), int64_t{64}),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "acr_d_dio_proc_handle")),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          ),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("act"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_current_actor")),
              sexp(
                al_sym("job"),
                al_sym("i64"),
                sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{128}))
              )
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{16},
              int64_t{19}
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{24},
              al_sym("hi")
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{32},
              int64_t{0}
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{40},
              int64_t{0}
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{48},
              int64_t{0}
            ),
            sexp(al_sym("call-void"), "rt_acr_dio_submit_and_wait", al_sym("act"), al_sym("job")),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("err"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("job")),
                    int64_t{88}
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("err"), int64_t{5}),
                sexp(
                  al_sym("progn"),
                  sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "acr_d_dio_proc_handle")),
                  sexp(al_sym("ret"), sexp(nullptr))
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), al_sym("err"), int64_t{0}),
                sexp(
                  al_sym("progn"),
                  sexp(al_sym("call-void"), "rt_w1s_io_err"),
                  sexp(al_sym("ret"), sexp(nullptr))
                )
              ),
              sexp(
                al_sym("ret"),
                sexp(
                  al_sym("fix-word"),
                  sexp(
                    al_sym("shl"),
                    sexp(
                      al_sym("load"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("job")),
                      int64_t{56}
                    ),
                    int64_t{3}
                  )
                )
              )
            )
          )
        )
      )
    )
  );
}

/// Emit the SHM call wrapper that parks the actor only for a pending response.
// local
[[nodiscard]] AlVal xa_acr_dio_abi_shm() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_io_shm_ring_call",
      sexp(
        sexp(al_sym("h"), al_sym("val")),
        sexp(al_sym("req"), al_sym("val")),
        sexp(al_sym("timeout_ms"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("act"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_current_actor")),
          sexp(
            al_sym("idx"),
            al_sym("i64"),
            sexp(
              al_sym("call"),
              "rt_w1s_shm_call_begin",
              al_sym("h"),
              al_sym("req"),
              al_sym("timeout_ms")
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("<"), al_sym("idx"), int64_t{0}),
          sexp(al_sym("ret"), sexp(nullptr))
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("dl"),
              al_sym("i64"),
              sexp(
                al_sym("call"),
                "rt_w1s_shm_deadline",
                sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("timeout_ms")), int64_t{3})
              )
            ),
            sexp(
              al_sym("wst"),
              al_sym("i64"),
              sexp(al_sym("call"), "rt_w1s_shm_call_wait", al_sym("idx"), int64_t{256}, int64_t{-1})
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym("=="), al_sym("wst"), int64_t{0}),
              sexp(al_sym(">="), al_sym("dl"), int64_t{0})
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("job"),
                  al_sym("i64"),
                  sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{128}))
                )
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{16},
                int64_t{20}
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{24},
                al_sym("idx")
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{32},
                al_sym("dl")
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{40},
                int64_t{0}
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{48},
                int64_t{0}
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{56},
                int64_t{0}
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{88},
                int64_t{0}
              ),
              sexp(al_sym("call-void"), "rt_acr_dio_submit_and_wait", al_sym("act"), al_sym("job")),
              sexp(
                al_sym("set!"),
                al_sym("wst"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{56}
                )
              )
            )
          ),
          sexp(
            al_sym("tailcall"),
            "rt_w1s_shm_call_finish",
            sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("h")), int64_t{3}),
            al_sym("idx"),
            al_sym("wst")
          )
        )
      )
    )
  );
}

/// Emit the fd job submission helper and actor-side fast paths.
// local
[[nodiscard]] AlVal xa_acr_dio_abi_fd() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_dio_fd_job",
      sexp(
        sexp(al_sym("act"), al_sym("i64")),
        sexp(al_sym("op"), al_sym("i64")),
        sexp(al_sym("arg0"), al_sym("i64")),
        sexp(al_sym("arg1"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("job"),
            al_sym("i64"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{128}))
          )
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("job")),
          int64_t{16},
          al_sym("op")
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("job")),
          int64_t{24},
          al_sym("arg0")
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("job")),
          int64_t{32},
          al_sym("arg1")
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("op"), int64_t{23}),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("!="),
                sexp(
                  al_sym("call"),
                  "rt_acr_dio_flock_identity",
                  al_sym("job"),
                  al_sym("arg0"),
                  int64_t{1}
                ),
                int64_t{0}
              ),
              sexp(
                al_sym("ret"),
                sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-9}, int64_t{3}))
              )
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{104},
              int64_t{0}
            )
          ),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{40},
              int64_t{0}
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{48},
              int64_t{0}
            )
          )
        ),
        sexp(al_sym("call-void"), "rt_acr_dio_submit_and_wait", al_sym("act"), al_sym("job")),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym("=="), al_sym("op"), int64_t{23}),
            sexp(
              al_sym("=="),
              sexp(
                al_sym("load-acq"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("act")),
                int64_t{192}
              ),
              int64_t{2}
            )
          ),
          sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "acr_d_msg_killed"))
        ),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("fix-word"),
            sexp(
              al_sym("shl"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{56}
              ),
              int64_t{3}
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_io_fd_flock",
      sexp(sexp(al_sym("fd_v"), al_sym("val")), sexp(al_sym("op_v"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("act"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("+"), sexp(al_sym("tc-load"), al_sym("base")), int64_t{122888})
              ),
              int64_t{0}
            )
          ),
          sexp(al_sym("opw"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("op_v")))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("=="), al_sym("act"), int64_t{0}),
            sexp(
              al_sym("and"),
              sexp(al_sym("!="), al_sym("opw"), int64_t{8}),
              sexp(al_sym("!="), al_sym("opw"), int64_t{16})
            )
          ),
          sexp(al_sym("tailcall"), "rt_b_fd_flock", al_sym("fd_v"), al_sym("op_v"))
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("nb"), al_sym("i64"), sexp(al_sym("or"), al_sym("opw"), int64_t{32})),
            sexp(
              al_sym("probe"),
              al_sym("val"),
              sexp(
                al_sym("call"),
                "rt_b_fd_flock",
                al_sym("fd_v"),
                sexp(al_sym("fix-word"), al_sym("nb"))
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("!="),
              sexp(al_sym("val->i64"), al_sym("probe")),
              sexp(al_sym("shl"), int64_t{-11}, int64_t{3})
            ),
            sexp(al_sym("ret"), al_sym("probe"))
          ),
          sexp(
            al_sym("tailcall"),
            "rt_acr_dio_fd_job",
            al_sym("act"),
            int64_t{23},
            sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{3}),
            sexp(al_sym("sar"), al_sym("nb"), int64_t{3})
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_io_fd_fdatasync",
      sexp(sexp(al_sym("fd_v"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("impl"),
        sexp(al_sym("apple"), sexp(al_sym("tailcall"), "rt_b_fd_fdatasync", al_sym("fd_v"))),
        sexp(
          al_sym("portable"),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("act"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), sexp(al_sym("tc-load"), al_sym("base")), int64_t{122888})
                  ),
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("act"), int64_t{0}),
              sexp(al_sym("tailcall"), "rt_b_fd_fdatasync", al_sym("fd_v"))
            ),
            sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{4}),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("!="),
                sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{7}),
                int64_t{0}
              ),
              sexp(
                al_sym("progn"),
                sexp(al_sym("call-void"), "rt_err_not_num"),
                sexp(al_sym("ret"), sexp(nullptr))
              )
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("fd"),
                  al_sym("i64"),
                  sexp(al_sym("sar"), sexp(al_sym("val->i64"), al_sym("fd_v")), int64_t{3})
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("u>"), al_sym("fd"), int64_t{2147483647}),
                sexp(
                  al_sym("ret"),
                  sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-9}, int64_t{3}))
                )
              ),
              sexp(
                al_sym("tailcall"),
                "rt_acr_dio_fd_job",
                al_sym("act"),
                int64_t{24},
                al_sym("fd"),
                int64_t{0}
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_io_fd_fsync_dir",
      sexp(sexp(al_sym("path"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("impl"),
        sexp(al_sym("apple"), sexp(al_sym("tailcall"), "rt_b_fd_fsync_dir", al_sym("path"))),
        sexp(
          al_sym("portable"),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("act"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), sexp(al_sym("tc-load"), al_sym("base")), int64_t{122888})
                  ),
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("act"), int64_t{0}),
              sexp(al_sym("tailcall"), "rt_b_fd_fsync_dir", al_sym("path"))
            ),
            sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{4}),
            sexp(al_sym("call-void"), "rt_w1s_str_check_no_nul", al_sym("path")),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("obj"),
                  al_sym("i64"),
                  sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("path")), int64_t{2})
                ),
                sexp(
                  al_sym("scratch"),
                  al_sym("i64"),
                  sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{4096}))
                )
              ),
              sexp(
                al_sym("let-mv"),
                sexp(sexp(al_sym("buf"), al_sym("i64")), sexp(al_sym("cap"), al_sym("i64"))),
                sexp(
                  al_sym("call"),
                  "rt_acr_dio_detach_cstr",
                  sexp(al_sym("+"), al_sym("obj"), int64_t{16}),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("obj")), int64_t{8}),
                  al_sym("scratch")
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("buf"), int64_t{0}),
                  sexp(
                    al_sym("ret"),
                    sexp(al_sym("fix-word"), sexp(al_sym("shl"), int64_t{-12}, int64_t{3}))
                  )
                ),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("res"),
                      al_sym("val"),
                      sexp(
                        al_sym("call"),
                        "rt_acr_dio_fd_job",
                        al_sym("act"),
                        int64_t{25},
                        al_sym("buf"),
                        int64_t{0}
                      )
                    )
                  ),
                  sexp(al_sym("call-void"), "rt_acr_dio_free_buf", al_sym("buf"), al_sym("cap")),
                  sexp(al_sym("ret"), al_sym("res"))
                )
              )
            )
          )
        )
      )
    )
  );
}

/// Collect actor-side wrappers in declaration order for both runtime manifests.
// local
[[nodiscard]] AlVal xa_acr_dio_abi_routines() {
  return xa_acr_dio_concat(
    al_list(
      xa_acr_dio_abi_read(),
      xa_acr_dio_abi_write(),
      xa_acr_dio_abi_bytes_write(),
      xa_acr_dio_abi_metadata(),
      xa_acr_dio_abi_paths(),
      xa_acr_dio_abi_directory(),
      xa_acr_dio_abi_read_line(),
      xa_acr_dio_abi_exec(),
      xa_acr_dio_abi_proc_input(),
      xa_acr_dio_abi_proc_output(),
      xa_acr_dio_abi_shm(),
      xa_acr_dio_abi_fd()
    )
  );
}

/// Return the complete list of trusted Alien-S v2 forms for the ACR dirty I/O module.
[[nodiscard]] AlVal xa_acr_dio_forms() {
  return xa_acr_dio_concat(al_list(xa_acr_dio_data_forms(), xa_acr_dio_pool_routines(), xa_acr_dio_abi_routines()));
}

/// Return the exact signature allowlist matching every (routine ...) in xa-acr-dio-forms.
[[nodiscard]] AlVal xa_acr_dio_expected_sigs() {
  return sexp(
    sexp("rt_acr_dio_memcpy", sexp("i64", "i64", "i64"), nullptr),
    sexp("rt_acr_dio_detach_cstr", sexp("i64", "i64", "i64"), sexp("i64", "i64")),
    sexp("rt_acr_dio_detach_bytes", sexp("i64", "i64", "i64"), sexp("i64", "i64")),
    sexp("rt_acr_dio_free_buf", sexp("i64", "i64"), nullptr),
    sexp("rt_acr_dio_read_stream", sexp("i64", "i64"), sexp("i64", "i64", "i64", "i64")),
    sexp(
      "rt_acr_dio_read_stream_slow",
      sexp("i64", "i64", "i64"),
      sexp("i64", "i64", "i64", "i64")
    ),
    sexp("rt_acr_dio_stat_at", sexp("i64", "i64", "i64", "i64", "i64"), sexp("i64")),
    sexp("rt_acr_dio_stat_fd", sexp("i64", "i64"), sexp("i64")),
    sexp("rt_acr_dio_stat_path", sexp("i64", "i64"), sexp("i64")),
    sexp("rt_acr_dio_sb_rem", nullptr, sexp("i64")),
    sexp("rt_acr_dio_detach_argv", sexp("val", "i64"), sexp("i64", "i64")),
    sexp("rt_acr_dio_grow_buf", sexp("i64", "i64", "i64", "i64", "i64"), sexp("i64")),
    sexp("rt_acr_dio_wait_fd", sexp("i64", "i64", "i64"), sexp("i64")),
    sexp("rt_acr_dio_rl_lookahead", sexp("i64", "i64"), sexp("i64")),
    sexp("rt_acr_dio_stdin_mode", nullptr, sexp("i64")),
    sexp("rt_acr_dio_stdin_read1", sexp("i64", "i64"), sexp("i64")),
    sexp("rt_acr_dio_rl_poison", sexp("i64"), nullptr),
    sexp("rt_acr_dio_fd_read_line", sexp("i64", "i64", "i64", "i64"), nullptr),
    sexp("rt_acr_dio_exec_readdir", sexp("i64", "i64", "i64"), nullptr),
    sexp(
      "rt_acr_dio_exec_fail_job",
      sexp("i64", "i64", "i64", "i64", "i64", "i64", "i64", "i64"),
      nullptr
    ),
    sexp("rt_acr_dio_exec_sys_exec", sexp("i64"), nullptr),
    sexp("rt_acr_dio_publish_child", sexp("i64", "i64"), sexp("i64")),
    sexp("rt_acr_dio_cancelled", sexp("i64"), sexp("i64")),
    sexp("rt_acr_dio_unpublish_child", sexp("i64"), nullptr),
    sexp("rt_acr_dio_reap_child", sexp("i64", "i64", "i64", "i64"), sexp("i64")),
    sexp("rt_acr_dio_write_nonblock", sexp("i64", "i64", "i64"), sexp("i64", "i64")),
    sexp("rt_acr_dio_write_all", sexp("i64", "i64", "i64", "i64"), sexp("i64")),
    sexp("rt_acr_dio_cancel_proc", sexp("i64", "i64"), nullptr),
    sexp("rt_acr_dio_exec_proc_spawn", sexp("i64"), nullptr),
    sexp("rt_acr_dio_exec_proc_write", sexp("i64"), nullptr),
    sexp("rt_acr_dio_exec_proc_read_line", sexp("i64"), nullptr),
    sexp("rt_acr_dio_exec_proc_wait", sexp("i64"), nullptr),
    sexp("rt_acr_dio_exec_write_slow", sexp("i64"), nullptr),
    sexp("rt_acr_dio_flock_identity", sexp("i64", "i64", "i64"), sexp("i64")),
    sexp("rt_acr_dio_flock_wait", sexp("i64", "i64", "i64"), sexp("i64")),
    sexp("rt_acr_dio_sync_dir", sexp("i64"), sexp("i64")),
    sexp("rt_acr_dio_exec_fd", sexp("i64", "i64", "i64", "i64"), nullptr),
    sexp("rt_acr_dio_exec_job", sexp("i64"), nullptr),
    sexp("rt_acr_dio_op_is_fast", sexp("i64"), sexp("i64")),
    sexp("rt_acr_dio_spawn_worker", sexp("i64", "i64"), sexp("i64")),
    sexp("rt_acr_dio_maybe_grow", nullptr, nullptr),
    sexp("rt_acr_dio_blocked_maybe_grow", nullptr, nullptr),
    sexp("rt_acr_dio_fast_maybe_grow", nullptr, nullptr),
    sexp("rt_acr_dio_job_blocking", sexp("i64"), sexp("i64")),
    sexp("rt_acr_dio_cancel_job", sexp("i64"), nullptr),
    sexp("rt_acr_dio_append_locked", sexp("i64", "i64", "i64"), nullptr),
    sexp("rt_acr_dio_unlink_locked", sexp("i64", "i64", "i64", "i64"), nullptr),
    sexp("rt_acr_dio_retry_head_locked", nullptr, sexp("i64", "i64", "i64")),
    sexp("rt_acr_dio_defer_flock", sexp("i64"), sexp("i64")),
    sexp("rt_acr_dio_worker_loop", sexp("i64", "i64"), nullptr),
    sexp("rt_acr_dio_worker_entry", sexp("i64"), nullptr),
    sexp("rt_acr_dio_fast_worker_entry", sexp("i64"), nullptr),
    sexp("rt_acr_dio_ensure", nullptr, nullptr),
    sexp("rt_acr_dio_fast_ensure", nullptr, nullptr),
    sexp("rt_acr_dio_enqueue", sexp("i64", "i64"), nullptr),
    sexp("rt_acr_dio_submit_and_wait", sexp("i64", "i64"), nullptr),
    sexp("rt_acr_io_read_file", sexp("val"), sexp("val")),
    sexp(
      "rt_acr_dio_finish_write_handoff",
      sexp("i64", "i64", "i64", "i64", "i64", "i64"),
      nullptr
    ),
    sexp("rt_acr_io_write_file", sexp("val", "val"), sexp("val")),
    sexp("rt_acr_io_append_file", sexp("val", "val"), sexp("val")),
    sexp("rt_acr_io_bytes_write_file", sexp("val", "val", "val"), sexp("val")),
    sexp("rt_acr_io_sys_stat", sexp("val"), sexp("val")),
    sexp("rt_acr_io_sys_mkdir", sexp("val"), sexp("val")),
    sexp("rt_acr_io_sys_rename", sexp("val", "val"), sexp("val")),
    sexp("rt_acr_io_sys_unlink", sexp("val"), sexp("val")),
    sexp("rt_acr_io_sys_lstat", sexp("val"), sexp("val")),
    sexp("rt_acr_io_sys_readlink", sexp("val"), sexp("val")),
    sexp("rt_acr_io_sys_getcwd", nullptr, sexp("val")),
    sexp("rt_acr_io_sys_readdir", sexp("val"), sexp("val")),
    sexp("rt_acr_dio_finish_read_line", sexp("i64"), sexp("val")),
    sexp("rt_acr_io_read_line", nullptr, sexp("val")),
    sexp("rt_acr_io_sys_exec", sexp("val", "val"), sexp("val")),
    sexp("rt_acr_io_proc_spawn", sexp("val"), sexp("val")),
    sexp("rt_acr_io_proc_write", sexp("val", "val"), sexp("val")),
    sexp("rt_acr_io_proc_read_line", sexp("val"), sexp("val")),
    sexp("rt_acr_io_proc_wait", sexp("val"), sexp("val")),
    sexp("rt_acr_io_shm_ring_call", sexp("val", "val", "val"), sexp("val")),
    sexp("rt_acr_dio_fd_job", sexp("i64", "i64", "i64", "i64"), sexp("val")),
    sexp("rt_acr_io_fd_flock", sexp("val", "val"), sexp("val")),
    sexp("rt_acr_io_fd_fdatasync", sexp("val"), sexp("val")),
    sexp("rt_acr_io_fd_fsync_dir", sexp("val"), sexp("val"))
  );
}

/// Insert each `(stem . arity)` dirty I/O builtin closure mapping into `m`.
// local
[[nodiscard]] AlVal xa_acr_dio_put_bclos(auto specs, auto m) {
  if (al_is_null(specs)) {
    return m;
  } else {
    const auto sp = al_head(specs);
    const auto s = al_head(sp);
    return xa_acr_dio_put_bclos(
      al_tail(specs),
      xa_sb_put(
        al_cat("__acr_b_", s),
        al_list(al_cat("rt_acr_io_", s), al_cat("rt_acr_clo_io_", s), al_tail(sp)),
        m
      )
    );
  }
}

/// Extend fn-lbl-map with first-class ACR dirty I/O builtin closure mappings.
[[nodiscard]] AlVal xa_acr_dio_bclo_fn_lbls(auto fn_lbl_map) {
  return xa_acr_dio_put_bclos(xa_acr_dio_bclo_specs(), fn_lbl_map);
}

