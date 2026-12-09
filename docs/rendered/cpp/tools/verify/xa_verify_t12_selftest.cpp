// [Alien pure view (cpp) | 18 fns, 0 structs | 1 effectful]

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
template <typename T> inline bool al_truthy(const T& x) { return !al_is_null(x); }
template <typename A, typename F> inline AlVal al_and(const A& a, F&& b) { return al_truthy(a) ? AlVal(b()) : AlVal(nullptr); }
inline int64_t al_fx_wrap(uint64_t u) { return static_cast<int64_t>(u << 3) >> 3; }
template <typename A, typename B> inline auto al_fx_add(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) + static_cast<uint64_t>(static_cast<int64_t>(b)));
  } else { return AlVal(a) + AlVal(b); }
}
template <typename A, typename B> inline auto al_fx_sub(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) - static_cast<uint64_t>(static_cast<int64_t>(b)));
  } else { return AlVal(a) - AlVal(b); }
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
template <typename T> inline int64_t al_int(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) return static_cast<int64_t>(x);
  else if constexpr (std::is_floating_point_v<D>) return static_cast<int64_t>(x);
  else if constexpr (std::is_same_v<D, std::string>) return x.empty() ? int64_t{0} : static_cast<int64_t>(std::stoll(x));
  else if constexpr (std::is_same_v<D, AlVal>) return x.is_str() ? (x.sv.empty() ? int64_t{0} : static_cast<int64_t>(std::stoll(x.sv))) : static_cast<int64_t>(x);
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_int(*x) : 0;
  else { (void)x; return 0; }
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
template <typename C, typename I> inline auto al_at(const C& c, const I& idx) {
  using D = std::decay_t<C>;
  const int64_t raw = al_int(idx);
  if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, std::string_view>) {
    const int64_t n = static_cast<int64_t>(c.size());
    const int64_t k = raw < 0 ? raw + n : raw;
    if (k < 0 || k >= n) throw std::out_of_range("al_at");
    return static_cast<int64_t>(static_cast<unsigned char>(c[static_cast<std::size_t>(k)]));
  } else if constexpr (requires { c.size(); c[std::size_t{0}]; typename D::value_type; }) {
    const int64_t n = static_cast<int64_t>(c.size());
    const int64_t k = raw < 0 ? raw + n : raw;
    if (k < 0 || k >= n) throw std::out_of_range("al_at");
    return c[static_cast<std::size_t>(k)];
  } else { (void)c; (void)raw; return AlVal{}; }
}
template <std::size_t I, typename C> inline auto al_at_c(const C& c) {
  using D = std::decay_t<C>;
  if constexpr (requires { std::tuple_size<D>::value; }) {
    if constexpr (I < std::tuple_size_v<D>) return std::get<I>(c);
    else return AlVal{};
  } else { return al_at(c, static_cast<int64_t>(I)); }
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

/// Wave-T12 positives, part 1 (feature #4): singleton symbol literal types, closed and mixed symbol unions, and
/// exhaustive `case` over a closed union driven by the BARE symbol keys the compiler actually matches.
// local
[[nodiscard]] AlVal xan_st_t12_good_sym(auto meth) {
  return al_list(
    al_cat(meth, " (def code ((m Method)) -> i64 (ensures (>= result 200))", " (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))"),
    al_cat(meth, " (def code ((m Method)) -> i64 (ensures (>= result 200))", " (case m ((get post) 200) ((put delete) 204)))"),
    al_cat(meth, " (def code ((m Method)) -> i64 (ensures (>= result 1)) (case m ((get) 200) (t 1)))"),
    "(def c ((m 'ok)) -> i64 (case m ((ok) 1)))",
    "(def c ((b bool)) -> 'ok 'ok)",
    "(type Ok 'ok) (def c ((m Ok)) -> i64 (case m ((ok) 1)))",
    "(def c ((m (or 'ok str))) -> i64 1)",
    al_cat(meth, " (def g ((s sym)) -> i64 1) (def c ((m Method)) -> i64 (g m))"),
    al_cat(meth, " (def wide ((m Method)) -> i64 1) (def c ((m (or 'get 'post))) -> i64 (wide m))"),
    al_cat(meth, " (struct S (m Method)) (def c () -> S (make-S 'get))"),
    al_cat(meth, " (def code ((m Method)) -> i64 (ensures (>= result 200))", " (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))", " (def c () -> i64 (code 'get))"),
    al_cat(meth, " (def idem ((m Method)) -> bool (case m ((get) t) ((put) t) ((post) nil) ((delete) t)))", " (def c () -> bool (idem 'post))")
  );
}

/// Wave-T12 positives, part 2 (feature #5): symbolic length indexes, the entry length-equality precondition, a
/// length-preserving return, and acceptance of the unmodelled float lanes.
// local
[[nodiscard]] AlVal xan_st_t12_good_vlen() {
  return al_list(
    al_cat("(def (at2 N) ((a (i64-vec N)) (b (i64-vec N)) (i i64)) -> int", " (requires (and (>= i 0) (< i (i64-vec-len a)))) (i64-vec-ref b i))"),
    al_cat("(def (at3 N) ((a (vec i64 N)) (b (vec i64 N)) (i i64)) -> i64", " (requires (and (>= i 0) (< i (vec-len a)))) (vec-ref b i))"),
    al_cat("(def (q N) ((a (i64-vec N)) (b (i64-vec N)) (c (i64-vec N))) -> bool (ensures result)", " (= (i64-vec-len b) (i64-vec-len c)))"),
    "(def (q N) ((a (i64-vec N)) (b (vec i64 N))) -> bool (ensures result) (= (i64-vec-len a) (vec-len b)))",
    "(def (copy N) ((a (i64-vec N))) -> (i64-vec N) a)",
    "(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 7)",
    "(def (dot N) ((a (f32-vec N)) (b (f32-vec N))) -> i64 7)",
    al_cat("(def (q N) ((a (f64-vec N)) (b (i64-vec N)) (c (i64-vec N))) -> bool (ensures result)", " (= (i64-vec-len b) (i64-vec-len c)))"),
    "(def f ((a (i64-vec 4))) -> i64 (i64-vec-len a))",
    al_cat("(def (q N) ((a (i64-vec N)) (b (i64-vec N))) -> int (requires t) 0)", " (def c ((x (i64-vec 4)) (y (i64-vec 4))) -> int (q x y))"),
    al_cat("(def (q N) ((a (i64-vec N)) (b (i64-vec N))) -> int (requires t) 0)", " (def (c M) ((x (i64-vec M)) (y (i64-vec M))) -> int (q x y))"),
    al_cat("(def (q N) ((a (i64-vec N)) (b (i64-vec N))) -> int (requires t) 0)", " (def c ((x (i64-vec 4))) -> int (q x x))")
  );
}

/// Wave-T12 positives, part 3 (feature #6): refinement aliases on parameters and returns, chained refinements,
/// struct and ADT field invariants, accessor invariants usable downstream and the -with-<field> precondition.
// local
[[nodiscard]] AlVal xan_st_t12_good_refine(auto port, auto ep) {
  return al_list(
    al_cat(port, " (def f ((x Port)) -> i64 (ensures (>= result 1)) x)"),
    al_cat("(type Port (i64 p (and (>= p 1) (<= p 65535))))", " (def f ((x Port)) -> i64 (ensures (<= result 65535)) x)"),
    al_cat(port, " (def f ((x i64)) -> Port (requires (and (>= x 1) (<= x 65535))) x)"),
    al_cat(port, " (type PrivPort (Port p (<= p 1023)))", " (def f ((x PrivPort)) -> i64 (ensures (and (>= result 1) (<= result 1023))) x)"),
    "(type NES (str s (> (len s) 0))) (def f ((x NES)) -> i64 (ensures (> result 0)) (len x))",
    al_cat(ep, " (def f ((h str) (p i64)) -> Endpoint", " (requires (and (> (len h) 0) (and (>= p 1) (<= p 65535)))) (make-Endpoint h p))"),
    al_cat(ep, " (def f ((e Endpoint)) -> i64 (ensures (>= result 1)) (Endpoint-port e))"),
    al_cat(ep, " (def f ((e Endpoint)) -> Endpoint (Endpoint-with-port e 80))"),
    "(struct Interval (lo i64) (hi (i64 h (>= h 0)))) (def f () -> Interval (make-Interval 0 1))",
    al_cat("(struct Interval (lo i64) (hi (i64 h (>= h 0))))", " (def f ((i Interval)) -> int (ensures (>= result 0)) (Interval-hi i))"),
    "(type NonNeg (i64 n (>= n 0))) (data Bounds (Range (lo NonNeg) (hi NonNeg))) (def f () -> Bounds (Range 0 1))"
  );
}

/// Wave-T12 negatives, part 1 (feature #4): every singleton-symbol annotation and every `case` arm the model
/// cannot discharge must fail closed, including the quoted case key that can never match a symbol scrutinee.
// local
[[nodiscard]] AlVal xan_st_t12_bad_sym(auto meth) {
  return al_list(
    al_cat(meth, " (def code ((m Method)) -> i64 (ensures (>= result 205))", " (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))"),
    al_cat(meth, " (def c ((m Method)) -> i64 (case m ((get) 200) ((post) 201) ((put) 200)))"),
    al_cat(meth, " (def c ((m Method)) -> i64 (case m ((get) 1) ((post) 1) ((put) 1) ((delete) 1) ((geet) 2)))"),
    al_cat(meth, " (def c ((m Method)) -> i64 (case m ((geet) 1) (t 2)))"),
    al_cat(meth, " (def c ((m Method)) -> i64 (case m ((get) 1) ((get) 2) (t 3)))"),
    al_cat(meth, " (def c ((m Method)) -> i64 (case m (('get) 200) (t 1)))"),
    "(def c ((m sym)) -> i64 (case m (('get) 200) (t 1)))",
    "(type M1 (or 'get)) (def c ((m M1)) -> i64 1)",
    "(def c ((m (or 'get 'get))) -> i64 1)",
    "(def c ((m 'nil)) -> i64 1)",
    "(def c ((m 't)) -> i64 1)",
    "(def c ((m '(a b))) -> i64 1)",
    "(def c ((m '3)) -> i64 1)",
    "(def c ((m (vec 'ok))) -> i64 1)",
    "(def c ((m (? 'ok))) -> i64 1)",
    "(def c ((m (map str 'ok))) -> i64 1)",
    "(def c ((m (list 'ok))) -> i64 1)",
    al_cat(meth, " (def c ((m Method)) -> i64 1) (def g ((s sym)) -> i64 (c s))"),
    al_cat(meth, " (def narrow ((m (or 'get 'post))) -> i64 1) (def c ((m Method)) -> i64 (narrow m))"),
    "(def c ((b bool)) -> 'ok 'nope)",
    al_cat(meth, " (struct S (m Method)) (def c () -> S (make-S 'nope))")
  );
}

/// Wave-T12 negatives, part 2 (feature #5): every length annotation nothing discharges, and every call site that
/// would instantiate one length variable two different ways.
// local
[[nodiscard]] AlVal xan_st_t12_bad_vlen(auto qsig) {
  return al_list(
    "(def f ((a (i64-vec N))) -> i64 1)",
    "(def (f N) ((a (vec N N))) -> i64 1)",
    "(def (mk N) ((x i64)) -> (i64-vec N) (i64-vec-make 3 x))",
    "(def (f N) ((a (f64-vec N))) -> (f64-vec N) a)",
    "(def (f N) ((a (list (i64-vec N)))) -> i64 1)",
    "(def (f N) ((a (vec (i64-vec N)))) -> i64 1)",
    "(def f ((a (f64-vec 4))) -> i64 1)",
    "(def f ((a (f32-vec 4))) -> i64 1)",
    "(def (q N) ((a (i64-vec N))) -> bool (ensures result) (> (i64-vec-len a) 0))",
    al_cat("(def (q N M) ((a (i64-vec N)) (b (i64-vec M))) -> bool (ensures result)", " (= (i64-vec-len a) (i64-vec-len b)))"),
    al_cat("(def (at2 N) ((a (i64-vec N)) (b (i64-vec N)) (i i64)) -> int", " (requires (>= i 0)) (i64-vec-ref b i))"),
    "(def (copy N) ((a (i64-vec N))) -> (i64-vec N) (i64-vec-make 3 0))",
    al_cat(qsig, " (def c ((x (i64-vec 4)) (y (i64-vec 8))) -> int (q x y))"),
    al_cat(qsig, " (def (c M N) ((x (i64-vec M)) (y (i64-vec N))) -> int (q x y))"),
    al_cat(qsig, " (def (c M) ((x (i64-vec 4)) (y (i64-vec M))) -> int (q x y))")
  );
}

/// Wave-T12 negatives, part 3 (feature #6): refinement predicates nothing discharges, capture, cycles, and the
/// raw positional write that could forge a value violating a field invariant.
// local
[[nodiscard]] AlVal xan_st_t12_bad_refine(auto port, auto ep) {
  return al_list(
    al_cat(port, " (def f ((x i64)) -> Port x)"),
    al_cat(port, " (type PrivPort (Port p (<= p 1023))) (def f ((x PrivPort)) -> i64 (ensures (<= result 1022)) x)"),
    "(type Bad (i64 p)) (def f ((x Bad)) -> i64 x)",
    "(type (Bad a) (i64 p (> p 0))) (def f ((x i64)) -> i64 x)",
    al_cat(port, " (def f ((x (vec (vec Port)))) -> i64 1)"),
    al_cat(port, " (def f ((x (pair Port i64))) -> i64 1)"),
    al_cat(port, " (def f ((x (map Port i64))) -> i64 1)"),
    al_cat(port, " (def f ((x i64)) -> (vec Port) (vec-make 1 x))"),
    al_cat(port, " (def f ((p (? Port))) -> i64 (ensures (>= result 2)) (if (null p) 2 p))"),
    al_cat(port, " (def f ((x i64)) -> (? Port) x)"),
    "(type M3 (or 'get 'post 'put)) (def f ((x M3)) -> i64 (if (eq x 'get) 0 (case x ((post) 2))))",
    "(type Q (i64 p (> p lo))) (def f ((lo Q)) -> i64 lo)",
    "(type A (B p (> p 0))) (type B (A q (< q 9))) (def f ((x A)) -> i64 x)",
    al_cat(ep, " (def f () -> Endpoint (make-Endpoint \"ok\" 0))"),
    "(struct Interval (lo i64) (hi (i64 h (>= h 0)))) (def f () -> Interval (make-Interval 0 -1))",
    al_cat(ep, " (def f ((e Endpoint)) -> Endpoint (Endpoint-with-port e 0))"),
    "(type NonNeg (i64 n (>= n 0))) (data Bounds (Range (lo NonNeg) (hi NonNeg))) (def f () -> Bounds (Range 0 -1))",
    al_cat("(type NonNeg (i64 n (>= n 0))) (struct S (v NonNeg))", " (def f ((xs (vec S))) -> int (requires (> (vec-len xs) 0)) (ensures (>= result 0))", " (S-v (vec-ref xs 0)))"),
    "(struct P2 (a i64)) (def f ((s P2)) -> i64 (P2-a (vec-set s 0 1)))",
    "(data B2 (R2 (lo i64))) (def f ((s B2)) -> i64 (match (vec-set s 0 1) ((R2 x) x)))"
  );
}

/// Wave-T12 adversarial-review regressions, positives: a plain alias INHERITS the refinement it points at, a
/// closed-union struct field carries its membership through the accessor, and an effectful body may still build
/// a type that declares no invariant.
// local
[[nodiscard]] AlVal xan_st_t12_good_review(auto port, auto meth2) {
  return al_list(
    al_cat(port, " (type A Port) (def f ((x A)) -> i64 (ensures (>= result 1)) x)"),
    al_cat(port, " (type A Port) (type A2 A) (def f ((x A2)) -> i64 (ensures (>= result 1)) x)"),
    al_cat(meth2, " (struct S (m Method)) (def f ((s S)) -> Method (S-m s))"),
    al_cat(meth2, " (struct S (m Method)) (def f ((s S)) -> i64 (ensures (>= result 200))", " (case (S-m s) ((get) 200) ((post) 201)))"),
    "(struct P (a i64)) (def ok () (!io) -> P (make-P 1))",
    "(type NES (str s (> (len s) 0))) (def f ((x NES)) -> i64 (ensures (> result 0)) (len x))",
    "(def f ((c bool)) -> i64 (ensures (>= result 0)) (let ((m (if c 'get 'post))) (case m ((get) 1) ((post) 2) ((put) 3) (t 0))))",
    "(type M3 (or 'get 'post 'put)) (def f ((x M3)) -> i64 (ensures (>= result 0)) (if (eq x 'get) 0 (case x ((post) 2) ((put) 3))))",
    "(type M3 (or 'get 'post 'put)) (def f ((x M3)) -> i64 (ensures (>= result 0)) (if (not (eq 'get x)) (case x ((post) 2) ((put) 3)) 0))",
    "(type M3 (or 'get 'post 'put)) (def f ((x M3)) -> i64 (ensures (>= result 1)) (cond ((eq x 'get) 1) ((eq x 'post) 2) (t (case x ((put) 3)))))",
    al_cat(port, " (def f ((p (? Port))) -> i64 (ensures (>= result 0)) (if (null p) 0 p))"),
    al_cat(port, " (def f ((x i64)) -> (? Port) (if (and (>= x 1) (<= x 65535)) x nil))"),
    "(type P (i64 p (>= p 1))) (type Q (i64 p (<= p 10))) (def f ((x P) (y Q)) -> int (ensures (and (>= x 1) (<= y 10))) (+ x y))",
    "(type P (i64 p (>= p 1))) (type Q (P p (<= p 10))) (def f ((x Q)) -> i64 (ensures (and (>= result 1) (<= result 10))) x)"
  );
}

/// Wave-T12 adversarial-review regressions, negatives: an effectful body can never establish a field invariant,
/// a plain alias never silently drops the predicate it points at, a refinement never captures a free name, and
/// the raw-write guard fires exactly on the types that declare an invariant.
// local
[[nodiscard]] AlVal xan_st_t12_bad_review(auto port, auto meth2) {
  return al_list(
    al_cat(port, " (struct E (port Port)) (def forge () (!io) -> E (make-E \"x\" 0))"),
    al_cat(port, " (struct E (port Port)) (def forge ((e E)) (!io) -> E (E-with-port e 0))"),
    "(type NN (i64 n (>= n 0))) (data B (R (lo NN))) (def forge () (!io) -> B (R -1))",
    al_cat(port, " (type A Port) (type B (A q (<= q 1023))) (def g ((x i64)) -> B (requires (<= x 1023)) x)"),
    al_cat(port, " (type A Port) (def h ((x i64)) -> A x)"),
    "(type Q (i64 p (> p lo))) (def f ((lo i64) (y Q)) -> i64 y)",
    "(type NN (i64 n (>= n 0))) (struct P (a NN)) (def f ((s P)) -> int (P-a (put s 0 1)))",
    al_cat(meth2, " (struct S (m Method)) (def c () -> S (make-S 'nope))")
  );
}

/// Wave-T12 coordinator-review regressions, positives: the updater and the accessor still work on a VALIDATED
/// receiver, a chained alias over a plain alias keeps the inherited predicate, and a let-bound alias of one
/// rigid length variable still agrees with itself at a call site.
// local
[[nodiscard]] AlVal xan_st_t12_good_review2(auto port) {
  return al_list(
    "(struct Interval (lo i64) (hi (i64 h (>= h 0)))) (def f ((v Interval)) -> int (ensures (>= result 0)) (Interval-hi (Interval-with-lo v 0)))",
    al_cat(port, " (struct E (port Port) (n i64)) (def f ((e E)) -> E (E-with-n e 5))"),
    al_cat(port, " (type A Port) (type B (A q (<= q 1023)))", " (def f ((x B)) -> i64 (ensures (and (>= result 1) (<= result 1023))) x)"),
    al_cat("(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 0)", " (def (ok M) ((p (f64-vec M)) (q (f64-vec M))) -> i64 (let ((x p) (y q)) (dot x y)))"),
    "(module m (export P f) (type P (i64 p (>= p 1))) (def f ((x P)) -> i64 (ensures (>= result 1)) x))"
  );
}

/// Wave-T12 coordinator-review regressions, negatives: the functional updater must never launder an
/// unvalidated struct into a validated one, a length variable may not reach the return type on an unmodelled
/// lane, a let-bound alias may not hide a call-site length disagreement, and an alias may not erase a
/// refinement by mentioning it in a nested position.
// local
[[nodiscard]] AlVal xan_st_t12_bad_review2(auto port) {
  return al_list(
    al_cat(port, " (type NES (str s (> (len s) 0))) (struct Endpoint (host NES) (port Port))", " (def launder ((xs (vec Endpoint))) -> i64 (requires (> (vec-len xs) 0)) (ensures (>= result 1))", " (Endpoint-port (Endpoint-with-host (vec-ref xs 0) \"ok\")))"),
    al_cat("(struct Interval (lo i64) (hi (i64 h (>= h 0))))", " (def launder-raw ((xs (vec Interval))) -> int (requires (> (vec-len xs) 0)) (ensures (>= result 0))", " (Interval-hi (Interval-with-lo (vec-ref xs 0) 0)))"),
    "(def (bad3 N) ((a (i64-vec N)) (b (f64-vec N)) (c f64-vec)) -> (f64-vec N) c)",
    al_cat("(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 0)", " (def (bad M K) ((p (f64-vec M)) (q (f64-vec K))) -> i64 (let ((x p) (y q)) (dot x y)))"),
    al_cat("(def (q2 N) ((a (i64-vec N)) (b (i64-vec N))) -> int (requires t) 0)", " (def (bad M K) ((p (i64-vec M)) (r (i64-vec K))) -> int (let ((x p) (y r)) (q2 x y)))"),
    al_cat(port, " (type Ports (vec Port)) (def bad-nested ((xs Ports)) -> i64 1)"),
    al_cat(port, " (type OP (? Port)) (def bad-opt ((x OP)) -> i64 1)")
  );
}

/// Build a source fragment repeating a template with a counter, used to exercise the Wave-T12 resource caps
/// without checking a hand-written thousand-arm literal into the suite.
// local
[[nodiscard]] AlVal xan_st_t12_repeat(auto n, auto pfx, auto sfx, auto acc) {
  if (n <= int64_t{0}) {
    return acc;
  } else {
    return xan_st_t12_repeat(
      al_fx_sub(n, int64_t{1}),
      pfx,
      sfx,
      al_cat(acc, " ", pfx, al_str(n), sfx)
    );
  }
}

/// Build a chain of CHAINED refinement aliases, each conjoining one more predicate. Emitted deepest-first so
/// the closure cannot memoize its way down one link at a time, which is what the depth cap guards against.
/// A chain of plain aliases is deliberately not capped: it accumulates nothing.
// local
[[nodiscard]] AlVal xan_st_t12_chain(auto i, auto n, auto acc) {
  if (i < int64_t{1}) {
    return acc;
  } else {
    return xan_st_t12_chain(
      al_fx_sub(i, int64_t{1}),
      n,
      al_cat(acc, " (type C", al_str(i), " (C", al_str(al_fx_sub(i, int64_t{1})), " q", al_str(i), " (>= q", al_str(i), " 0)))")
    );
  }
}

/// Build a chain of PLAIN aliases over one refinement alias, which stays linear and must keep verifying.
// local
[[nodiscard]] AlVal xan_st_t12_plain_chain(auto i, auto n, auto acc) {
  if (i > n) {
    return acc;
  } else {
    return xan_st_t12_plain_chain(
      al_fx_add(i, int64_t{1}),
      n,
      al_cat(acc, " (type D", al_str(i), " D", al_str(al_fx_sub(i, int64_t{1})), ")")
    );
  }
}

/// Wave-T12 resource-bound and binder-hygiene regressions: every pathological annotation fails closed with a
/// clear message instead of running the verifier out of time, and a binder may not shadow a declaration.
// local
[[nodiscard]] AlVal xan_st_t12_bad_limits() {
  return al_list(
    al_cat("(def c ((m (or", xan_st_t12_repeat(int64_t{600}, "'s", "", ""), "))) -> i64 1)"),
    al_cat("(type Many (i64 p", xan_st_t12_repeat(int64_t{70}, "(>= p ", ")", ""), ")) (def f ((x Many)) -> i64 x)"),
    al_cat(xan_st_t12_chain(int64_t{40}, int64_t{40}, ""), " (type C0 (i64 p (>= p 0))) (def f ((x C40)) -> i64 x)"),
    "(type C0 (i64 p (>= p 0))) (type C1 (C0 cat (>= cat 1))) (def f ((x C1)) -> i64 x)",
    "(struct Foo (a i64)) (type Bad (i64 Foo (> Foo 0))) (def f ((x Bad)) -> i64 x)",
    "(module m (export f) (struct Foo (a i64)) (type Bad (i64 Foo (> Foo 0))) (def f ((x Bad)) -> i64 x))",
    "(type Bad (i64 len (> len 0))) (def f ((x Bad)) -> i64 x)",
    "(struct Foo (a i64)) (struct S (v (i64 Foo (> Foo 0)))) (def f ((s S)) -> int (S-v s))"
  );
}

/// Wave-T12 resource-bound positives: an annotation comfortably inside every cap still verifies.
// local
[[nodiscard]] AlVal xan_st_t12_good_limits() {
  return al_list(
    al_cat("(def c ((m (or", xan_st_t12_repeat(int64_t{10}, "'s", "", ""), "))) -> i64 1)"),
    al_cat("(type Many (i64 p", xan_st_t12_repeat(int64_t{8}, "(>= p -", ")", ""), "))", " (def f ((x Many)) -> i64 (ensures (>= result -8)) x)"),
    al_cat(xan_st_t12_chain(int64_t{8}, int64_t{8}, ""), " (type C0 (i64 p (>= p 0)))", " (def f ((x C8)) -> i64 (ensures (>= result 0)) x)"),
    al_cat("(type D0 (i64 p (>= p 0)))", xan_st_t12_plain_chain(int64_t{1}, int64_t{40}, ""), " (def f ((x D40)) -> i64 (ensures (>= result 0)) x)")
  );
}

/// Wave-T14 match-binder positives: monomorphic refined alias, inline field refinement, closed symbol union,
/// generic ADTs instantiated with refined/union type args, nested patterns, wildcards, and module-qualified variants.
// local
[[nodiscard]] AlVal xan_st_t14_good_match(auto port, auto meth2) {
  const auto res = "(data (Result a e) (Ok (val a)) (Err (err e)))";
  const auto ep = "(data Ep (Ok (port Port)) (No))";
  const auto vr = "(data Res (Err (v Method)))";
  const auto vc = "(def vc ((v Method)) -> i64 (case v ((get) 1) ((post) 2)))";
  return al_list(
    al_cat(meth2, " ", vr, " ", vc, " (def rc ((r Res)) -> i64 (match r ((Err v) (vc v))))"),
    al_cat(meth2, " ", vr, " (def rc ((r Res)) -> i64 (ensures (>= result 1)) (match r ((Err v) (case v ((get) 1) ((post) 2)))))"),
    al_cat(meth2, " ", vr, " (def rc ((r Res)) -> i64 (ensures (>= result 1)) (match r ((Err v) (if (eq v 'get) 1 (if (eq v 'post) 2 -99)))))"),
    al_cat(meth2, " ", vr, " (def rc ((r Res)) -> Method (match r ((Err v) v)))"),
    al_cat(meth2, " ", vr, " (def rc ((r Res)) -> Res (match r ((Err v) (Err v))))"),
    al_cat(port, " ", ep, " (def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Ok p) p) ((No) 1)))"),
    al_cat(port, " ", ep, " (def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Ok p) p) (_ 1)))"),
    al_cat(port, " ", ep, " (def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Ok p) :when (< p 1) (- 0 5)) ((Ok p) p) ((No) 1)))"),
    al_cat(port, " (data Span (Range (lo Port) (hi Port))) (def plo ((s Span)) -> i64 (ensures (>= result 1)) (match s ((Range lo hi) lo)))"),
    "(data Iv (R (lo i64) (hi (i64 h (>= h 0))))) (def phi ((x Iv)) -> i64 (ensures (>= result 0)) (match x ((R a b) b)))",
    al_cat(port, " (data PairPort (Mk (a Port) (b i64))) (def pf ((x PairPort)) -> i64 (ensures (>= result 1)) (match x ((Mk p _) p)))"),
    al_cat(port, " ", res, " (def mk ((p Port)) -> (Result Port i64) (Ok p)) (def gp ((r (Result Port i64))) -> i64 (ensures (>= result 1)) (match r ((Ok p) p) ((Err e) 1)))"),
    al_cat(meth2, " ", res, " ", vc, " (def gv ((r (Result i64 Method))) -> i64 (match r ((Ok n) n) ((Err v) (vc v))))"),
    al_cat(port, " (type PrivPort (Port p (<= p 1023))) ", res, " (def f ((r (Result Port PrivPort))) -> i64 (ensures (>= result 1)) (match r ((Ok p) p) ((Err q) q)))"),
    al_cat(port, " (type P2 Port) ", res, " (def f ((r (Result P2 i64))) -> (Result Port i64) r) (def g ((r (Result P2 i64))) -> i64 (ensures (>= result 1)) (match r ((Ok p) p) ((Err e) 1)))"),
    al_cat(port, " ", ep, " (data Outer (Wrap (ep Ep)) (Empty)) (def pl ((o Outer)) -> i64 (ensures (>= result 1)) (match o ((Wrap (Ok p)) p) ((Wrap (No)) 1) ((Empty) 1)))"),
    al_cat(port, " (data (Plist a) (Pnil) (Pcons (hd a) (tl (Plist a)))) (def snd-or ((xs (Plist Port))) -> i64 (ensures (>= result 1)) (match xs ((Pcons _ (Pcons p _)) p) ((Pcons p Pnil) p) (Pnil 1)))"),
    al_cat("(module m (export Port Ep Ok No pl) ", port, " ", ep, " (def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Ok p) p) ((No) 1))))"),
    al_cat("(module m (export Port Method Result Ok Err) ", port, " ", meth2, " ", res, ") (import m)", " (def vc ((v m/Method)) -> i64 (case v ((get) 1) ((post) 2)))", " (def gp ((r (m/Result m/Port i64))) -> i64 (ensures (>= result 1)) (match r ((m/Ok p) p) ((m/Err e) 1)))", " (def gv ((r (m/Result i64 m/Method))) -> i64 (match r ((m/Ok n) n) ((m/Err v) (vc v))))")
  );
}

/// Wave-T14 match-binder soundness negatives: over-strong ensures, plain/cross-variant fields, shadowing, any/utd
/// scrutinees, wrapper laundering, generic retype/polymorphic laundering, container fields, and effectful forgery.
// local
[[nodiscard]] AlVal xan_st_t14_bad_match(auto port, auto meth2) {
  const auto res = "(data (Result a e) (Ok (val a)) (Err (err e)))";
  const auto ep = "(data Ep (Ok (port Port)) (No))";
  const auto vr = "(data Res (Err (v Method)))";
  const auto vc = "(def vc ((v Method)) -> i64 (case v ((get) 1) ((post) 2)))";
  return al_list(
    al_cat(port, " ", ep, " (def pl ((e Ep)) -> i64 (ensures (>= result 99999)) (match e ((Ok p) p) ((No) 1)))"),
    "(data Iv (R (lo i64) (hi (i64 h (>= h 0))))) (def f ((x Iv)) -> i64 (ensures (>= result 0)) (match x ((R a b) a)))",
    al_cat(port, " (data D (A (x Port)) (B (x i64))) (def f ((d D)) -> i64 (ensures (>= result 1)) (match d ((A x) x) ((B x) x)))"),
    al_cat(port, " (data D (A (x Port)) (B (x i64))) (def f ((d D)) -> i64 (ensures (>= result 1)) (match d ((or (A x) (B x)) x)))"),
    al_cat(port, " ", ep, " (def f ((x any)) -> i64 (ensures (>= result 1)) (match x ((Ok p) p) (_ 1)))"),
    al_cat(port, " ", ep, " (def f ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Ok p) (let ((p (- 0 5))) p)) ((No) 1)))"),
    al_cat(port, " ", ep, " (data Pl (P (v i64))) (def f ((e Ep) (q Pl)) -> i64 (ensures (>= result 1)) (match e ((Ok p) (match q ((P p) p))) ((No) 1)))"),
    "(type Empty (i64 n (and (< n 0) (> n 0)))) (data Weird (W (e Empty) (x i64))) (def f ((w Weird)) -> i64 (ensures (>= result 999)) (match w ((W _ x) x)))",
    al_cat(port, " ", ep, " (def bad () -> Ep (Ok 0))"),
    "(data Iv (R (lo i64) (hi (i64 h (>= h 0))))) (def bad () -> Iv (R 1 -1))",
    al_cat(port, " ", res, " (def bad () -> (Result Port i64) (Ok 0))"),
    al_cat(meth2, " ", res, " (def bad () -> (Result i64 Method) (Err 'delete))"),
    al_cat(port, " (data (Plist a) (Pnil) (Pcons (hd a) (tl (Plist a)))) (def bad () -> (Plist Port) (Pcons 80 (Pcons 0 (Pnil))))"),
    al_cat(port, " ", ep, " (def bad ((xs (vec Ep))) -> i64 (requires (> (vec-len xs) 0)) (ensures (>= result 1)) (match (vec-ref xs 0) ((Ok p) p) ((No) 1)))"),
    al_cat(meth2, " ", vr, " ", vc, " (def bad ((xs (vec Res))) -> i64 (requires (> (vec-len xs) 0)) (match (vec-ref xs 0) ((Err v) (vc v))))"),
    al_cat(meth2, " ", vr, " (def bad ((xs (vec Res))) -> i64 (requires (> (vec-len xs) 0)) (ensures (>= result 1)) (match (vec-ref xs 0) ((Err v) (case v ((get) 1) ((post) 2)))))"),
    al_cat(port, " ", ep, " (data Outer (Wrap (ep Ep)) (Empty)) (def bad ((xs (vec Outer))) -> i64 (requires (> (vec-len xs) 0)) (ensures (>= result 1)) (match (vec-ref xs 0) ((Wrap (Ok p)) p) ((Wrap (No)) 1) ((Empty) 1)))"),
    al_cat(port, " ", ep, " (data Outer (Wrap (ep Ep))) (def bad ((xs (vec Ep))) -> i64 (requires (> (vec-len xs) 0)) (ensures (>= result 1)) (match (Wrap (vec-ref xs 0)) ((Wrap (Ok p)) p) ((Wrap (No)) 1)))"),
    al_cat(port, " ", ep, " (data (Box a) (Wrap (val a))) (def bad ((xs (vec Ep))) -> i64 (requires (> (vec-len xs) 0)) (ensures (>= result 1)) (match (Wrap (vec-ref xs 0)) ((Wrap (Ok p)) p) ((Wrap (No)) 1)))"),
    al_cat(port, " ", ep, " (struct Wrap (ep Ep)) (def bad ((xs (vec Wrap))) -> i64 (requires (> (vec-len xs) 0)) (ensures (>= result 1)) (match (Wrap-ep (vec-ref xs 0)) ((Ok p) p) ((No) 1)))"),
    al_cat(port, " ", res, " (def bad ((r (Result Port i64))) -> i64 (ensures (>= result 1)) (match r ((Ok p) p) ((Err e) e)))"),
    al_cat(port, " ", res, " (def bad ((r (Result i64 i64))) -> (Result Port i64) (match r ((Ok n) r) ((Err e) (Err e))))"),
    al_cat(port, " (type PrivPort (Port p (<= p 1023))) ", res, " (def bad ((r (Result i64 Port))) -> (Result i64 PrivPort) (match r ((Ok n) (Ok n)) ((Err e) r)))"),
    al_cat(port, " ", res, " (def (wrap a) ((x a)) -> (Result a i64) (Ok x)) (def bad () -> (Result Port i64) (wrap 0))"),
    al_cat(port, " ", res, " (def (id-res a) ((r (Result a i64)) (x a)) -> (Result a i64) (Ok x)) (def bad ((r (Result Port i64))) -> (Result Port i64) (id-res r 0))"),
    al_cat(meth2, " ", res, " ", vr, " (def (rmk a) ((n i64) (r (Result a i64)) (x a)) -> (Result a i64) (requires (>= n 0)) (decreases n) (if (= n 0) (Ok x) (rmk (- n 1) r x))) (def bad ((r (Result Method i64)) (xs (vec Res))) -> (Result Method i64) (requires (> (vec-len xs) 0)) (match (vec-ref xs 0) ((Err v) (rmk 1 r v))))"),
    al_cat(port, " (data (Bag a) (One (x a)) (Many (xs (vec a)))) (def bad ((b (Bag Port))) -> i64 (match b ((One x) x) ((Many xs) 1)))"),
    al_cat(port, " ", res, " (def forge () -> (Result Port i64) (!io) (Ok -5))"),
    al_cat(meth2, " ", res, " (struct Wrap (r (Result i64 Method))) (def forge () -> Wrap (!io) (make-Wrap (Err 'nope)))"),
    al_cat(port, " ", ep, " (def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Ok p) p) ((No) 1)))", " (def (go !e) ((f (fn () i64 !e))) -> i64 !e (pl (funcall Ok 0)))"),
    al_cat(port, " ", ep, " (def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Ok p) p) ((No) 1)))", " (def (go !e) ((f (fn () i64 !e))) -> i64 !e (pl (apply Ok (list 0))))"),
    al_cat(port, " (struct S (port Port)) (def pl ((s S)) -> i64 (ensures (>= result 1)) (s-port s))", " (def (go !e) ((f (fn () i64 !e))) -> i64 !e (pl (funcall make-S 0)))"),
    al_cat(port, " ", res, " (def gp ((r (Result Port i64))) -> i64 (ensures (>= result 1)) (match r ((Ok p) p) ((Err e) 1)))", " (def mk0 () -> (Result i64 i64) (Ok 0)) (def (go !e) ((f (fn () i64 !e))) -> i64 !e (gp (mk0)))"),
    al_cat(port, " (def gq ((p Port)) -> i64 (ensures (>= result 1)) p)", " (def (go !e) ((f (fn () i64 !e))) -> i64 !e (gq 0))"),
    "(type a (i64 p (>= p 100))) (data (G a) (Mk (v a))) (def use ((g (G i64))) -> i64 (ensures (>= result 100)) (match g ((Mk v) v)))",
    al_cat(meth2, " (type a Method) (data (G a) (Mk (v a)))", " (def use ((g (G sym))) -> i64 (ensures (<= result 2)) (match g ((Mk v) (case v ((get) 1) ((post) 2) (else 99)))))")
  );
}

/// Test 27 (Wave-T12): singleton symbol literal types with exhaustive `case` (#4), polymorphic length-indexed
/// vectors (#5) and refinement type aliases with struct/ADT field invariants (#6), plus Wave-T14 ADT match-binder
/// field invariants and generic ADT instantiations. Every positive carries real kernel certificates and every
/// negative fails closed for its own stated reason.
// effects: (!io !try)
[[nodiscard]] AlVal xan_st_t12_sym_polyvec_refine() {
  const auto meth = "(type Method (or 'get 'post 'put 'delete))";
  const auto meth2 = "(type Method (or 'get 'post))";
  const auto port = "(type Port (i64 p (>= p 1) (<= p 65535)))";
  const auto ep = al_cat(port, " (type NES (str s (> (len s) 0)))", " (struct Endpoint (host NES) (port Port))");
  const auto qsig = "(def (q N) ((a (i64-vec N)) (b (i64-vec N))) -> int (requires t) 0)";
  const auto good = al_append(xan_st_t12_good_sym(meth), al_append(xan_st_t12_good_vlen(), al_append(xan_st_t12_good_refine(port, ep), al_append(xan_st_t12_good_review(port, meth2), al_append(xan_st_t12_good_review2(port), al_append(xan_st_t12_good_limits(), xan_st_t14_good_match(port, meth2)))))));
  const auto bad = al_append(xan_st_t12_bad_sym(meth), al_append(xan_st_t12_bad_vlen(qsig), al_append(xan_st_t12_bad_refine(port, ep), al_append(xan_st_t12_bad_review(port, meth2), al_append(xan_st_t12_bad_review2(port), al_append(xan_st_t12_bad_limits(), xan_st_t14_bad_match(port, meth2)))))));
  const auto gr = xan_st_all_rejected_not(good, int64_t{0});
  const auto br = xan_st_all_rejected(bad, int64_t{0});
  const auto cnt = xan_verify_source(al_cat(meth, " (def code ((m Method)) -> i64 (ensures (>= result 200))", " (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))"));
  const auto cnt6 = xan_verify_source(al_cat(ep, " (def f ((h str) (p i64)) -> Endpoint", " (requires (and (> (len h) 0) (and (>= p 1) (<= p 65535))))", " (make-Endpoint h p))"));
  const auto eq1 = xan_verify_opt_equiv(
    al_cat(meth, " (def c ((m Method)) -> i64 (case m ((get) 200) (t (+ 1 0))))"),
    al_cat(meth, " (def c ((m Method)) -> i64 (case m ((get) 200) (t 1)))")
  );
  const auto eq2 = xan_verify_opt_equiv(
    "(def (copy N) ((a (i64-vec N))) -> int (+ (i64-vec-len a) 0))",
    "(def (copy N) ((a (i64-vec N))) -> int (i64-vec-len a))"
  );
  const auto eq3 = xan_verify_opt_equiv(
    al_cat(port, " (data Ep (Ok (port Port)) (No)) (def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Ok p) (+ p 0)) ((No) 1)))"),
    al_cat(port, " (data Ep (Ok (port Port)) (No)) (def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Ok p) p) ((No) 1)))")
  );
  const auto eqb1 = xan_verify_opt_equiv(
    al_cat(meth, " (def c ((m Method)) -> i64 (case m ((get) 200) (t 1)))"),
    al_cat(meth, " (def c ((m Method)) -> i64 (case m ((get) 201) (t 1)))")
  );
  const auto eqb2 = xan_verify_opt_equiv(
    al_cat(port, " (data Ep (Ok (port Port)) (No)) (def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Ok p) (+ p 1)) ((No) 1)))"),
    al_cat(port, " (data Ep (Ok (port Port)) (No)) (def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Ok p) p) ((No) 1)))")
  );
  const auto ok = al_and(
    al_head(gr),
    [&]() -> AlVal {
      return al_and(
        al_head(br),
        [&]() -> AlVal {
          return al_and(
            al_head(cnt),
            [&]() -> AlVal {
              return al_and(
                al_head(cnt6),
                [&]() -> AlVal {
                  return al_and(
                    al_head(eq1),
                    [&]() -> AlVal {
                      return al_and(
                        al_head(eq2),
                        [&]() -> AlVal {
                          return al_and(
                            al_head(eq3),
                            [&]() -> AlVal {
                              return (al_is_null(al_head(eqb1)) && al_is_null(al_head(eqb2)));
                            }
                          );
                        }
                      );
                    }
                  );
                }
              );
            }
          );
        }
      );
    }
  );
  return al_and(
    xan_st_report(
      "t12-sym-polyvec-refine",
      ok,
      [&]() -> AlVal {
        if (!al_truthy(al_head(gr))) {
          return al_cat("positive suite failed: ", al_str(al_tail(gr)));
        } else if (!al_truthy(al_head(br))) {
          return al_cat("negative suite failed: ", al_str(al_tail(br)));
        } else if (!al_truthy(al_head(cnt))) {
          return al_cat("counted symbol-union positive failed: ", al_str(al_tail(cnt)));
        } else if (!al_truthy(al_head(cnt6))) {
          return al_cat("counted field-invariant positive failed: ", al_str(al_tail(cnt6)));
        } else if (!al_truthy(al_head(eq1))) {
          return al_cat("closed-union case equivalence failed: ", al_str(al_tail(eq1)));
        } else if (!al_truthy(al_head(eq2))) {
          return al_cat("length-indexed equivalence failed: ", al_str(al_tail(eq2)));
        } else if (!al_truthy(al_head(eq3))) {
          return al_cat("match-binder equivalence failed: ", al_str(al_tail(eq3)));
        } else if (al_truthy(al_head(eqb1))) {
          return "a drifted closed-union case body was accepted as equivalent";
        } else if (al_truthy(al_head(eqb2))) {
          return "a drifted match-binder body was accepted as equivalent";
        } else {
          return al_cat("positive=", al_str(al_tail(gr)), " rejected=", al_str(al_tail(br)), "/", al_str(al_tail(br)), " case_vcs=", al_str(al_at_c<3>(al_tail(cnt))), " case_kernel_certs=", al_str(al_at_c<4>(al_tail(cnt))), " field_vcs=", al_str(al_at_c<3>(al_tail(cnt6))), " field_kernel_certs=", al_str(al_at_c<4>(al_tail(cnt6))), " equiv_valid=3/3 equiv_bad_rejected=2/2");
        }
      }()
    ),
    [&]() -> AlVal {
      return xan_st_t21c_vecn();
    }
  );
}

