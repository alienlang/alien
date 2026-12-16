// [Alien pure view (cpp) | 6 fns, 0 structs | 3 effectful]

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

struct AlPair {
  AlVal head;
  AlVal tail;
  template <typename A, typename B>
  operator std::pair<A, B>() const { return {static_cast<A>(head), static_cast<B>(tail)}; }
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
template <typename... Args> inline std::string al_cat(const Args&... args) {
  std::string out;
  (out.append(al_str(args)), ...);
  return out;
}

/// Positive Pillar C programs that alien-verify must prove cleanly with certifying kernel checks.
// local
[[nodiscard]] AlVal xan_st_t21c_good() {
  const auto port = "(type Port (i64 p (and (>= p 1) (<= p 65535))))";
  return al_list(
    "(def (join-i64 M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554432)) (vec-append a b))",
    "(def join-lit () -> (i64-vec 9) (vec-append (i64-vec-make 4 1) (i64-vec-make 5 2)))",
    "(def (join-i32 M N) ((a (i32-vec M)) (b (i32-vec N))) -> (i32-vec (+ M N)) (requires (<= (+ (i32-vec-len a) (i32-vec-len b)) 134217724)) (vec-append a b))",
    "(def (join-u8 M N) ((a (u8-vec M)) (b (u8-vec N))) -> (u8-vec (+ M N)) (requires (<= (+ (u8-vec-len a) (u8-vec-len b)) 268435456)) (vec-append a b))",
    "(def (join-vec M N) ((a (vec i64 M)) (b (vec i64 N))) -> (vec i64 (+ M N)) (requires (<= (+ (vec-len a) (vec-len b)) 33554432)) (vec-append a b))",
    "(def (push-i64 N) ((v (i64-vec N)) (x i64)) -> (i64-vec (+ N 1)) (requires (< (i64-vec-len v) 33554432)) (vec-push v x))",
    "(def (push-i64-max N) ((v (i64-vec N))) -> (i64-vec (+ N 1)) (requires (< (i64-vec-len v) 33554432)) (vec-push v 9223372036854775807))",
    "(def (push-i64-min N) ((v (i64-vec N))) -> (i64-vec (+ N 1)) (requires (< (i64-vec-len v) 33554432)) (vec-push v -9223372036854775808))",
    "(def (push-i64-int N) ((v (i64-vec N)) (x int)) -> (i64-vec (+ N 1)) (requires (and (< (i64-vec-len v) 33554432) (>= x -9223372036854775808) (<= x 9223372036854775807))) (vec-push v x))",
    "(def (push-i32 N) ((v (i32-vec N)) (x i64)) -> (i32-vec (+ N 1)) (requires (and (< (i32-vec-len v) 134217724) (>= x -2147483648) (<= x 2147483647))) (vec-push v x))",
    "(def (push-u8 N) ((v (u8-vec N)) (x i64)) -> (u8-vec (+ N 1)) (requires (and (< (u8-vec-len v) 268435456) (>= x 0) (<= x 255))) (vec-push v x))",
    "(def push-f32 ((v f32-vec) (x i64)) -> f32-vec (requires (< (f32-vec-len v) 134217724)) (ensures (= (f32-vec-len result) (+ (f32-vec-len v) 1))) (vec-push v x))",
    al_cat(port, " (def (push-port N) ((v (vec Port N)) (p Port)) -> (vec Port (+ N 1)) (requires (< (vec-len v) 33554432)) (vec-push v p))"),
    "(def (slice-v N) ((v (i64-vec N)) (lo i64) (hi i64)) -> i64 (requires (and (>= lo 0) (<= lo hi) (<= hi (i64-vec-len v)))) (ensures (= result (- hi lo))) (i64-vec-len (vec-sub v lo hi)))",
    "(def (take-v N) ((v (i64-vec N)) (k i64)) -> i64 (requires (and (>= k 0) (<= k (i64-vec-len v)))) (ensures (= result k)) (i64-vec-len (vec-take v k)))",
    "(def (drop-v N) ((v (i64-vec N)) (k i64)) -> i64 (requires (and (>= k 0) (<= k (i64-vec-len v)))) (ensures (= result (- (i64-vec-len v) k))) (i64-vec-len (vec-drop v k)))",
    "(def (my-tail N) ((v (i64-vec N))) -> (i64-vec (- N 1)) (vec-tail v))",
    "(def (push-tail N) ((v (i64-vec N)) (x i64)) -> (i64-vec N) (requires (< (i64-vec-len v) 33554432)) (vec-tail (vec-push v x)))",
    "(def (split-join N) ((v (i64-vec N)) (k i64)) -> (i64-vec N) (requires (and (<= (i64-vec-len v) 33554432) (>= k 0) (<= k (i64-vec-len v)))) (vec-append (vec-take v k) (vec-drop v k)))",
    "(def (drop1 N) ((a (i64-vec (+ N 1)))) -> (i64-vec N) (vec-tail a))",
    "(def (grow1 N) ((a (i64-vec (- N 1)))) -> (i64-vec N) (requires (< (i64-vec-len a) 33554432)) (vec-push a 0))",
    "(def (dbl N) ((a (i64-vec N)) (b (i64-vec (* 2 N)))) -> i64 (ensures (= result (* 2 (i64-vec-len a)))) (i64-vec-len b))",
    "(def c5 ((a (i64-vec (+ 2 3)))) -> i64 (ensures (= result 5)) (i64-vec-len a))",
    "(def (lin2 M N) ((a (i64-vec M)) (b (i64-vec N)) (c (i64-vec (+ (* 2 M) N)))) -> i64 (ensures (= result (+ (* 2 (i64-vec-len a)) (i64-vec-len b)))) (i64-vec-len c))",
    "(def (my-tail N) ((v (i64-vec N))) -> (i64-vec (- N 1)) (vec-tail v)) (def use-tail ((v (i64-vec 4))) -> i64 (ensures (= result 3)) (i64-vec-len (my-tail v)))",
    al_cat(port, " (def take0 ((v vec)) -> (vec Port) (vec-take v 0))"),
    al_cat(port, " (def sub0 ((v vec)) -> (vec Port) (vec-sub v 0 0))"),
    al_cat(port, " (def drop-all ((v vec)) -> (vec Port) (vec-drop v (vec-len v)))"),
    al_cat(port, " (def tail1 ((v vec)) -> (vec Port) (requires (= (vec-len v) 1)) (vec-tail v))"),
    al_cat(port, " (def push0 ((v vec)) -> (vec Port) (requires (= (vec-len v) 0)) (vec-push v 80))")
  );
}

/// Negative Pillar C cases asserting rejection on the EXACT intended definedness obligation.
// local
[[nodiscard]] AlVal xan_st_t21c_bad_definedness() {
  const auto port = "(type Port (i64 p (and (>= p 1) (<= p 65535))))";
  return al_list(
    al_cons("(def (bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (vec-append a b))", "vec-append result length <= max-len"),
    al_cons("(def (bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554433)) (vec-append a b))", "vec-append result length <= max-len"),
    al_cons("(def (bad M N) ((a (i64-vec M)) (b (i32-vec N))) -> i64 (i64-vec-len (vec-append a b)))", "vec-append family mismatch"),
    al_cons("(struct Uid (val i64)) (struct Oid (val i64)) (def (bad M N) ((a (vec Uid M)) (b (vec Oid N))) -> i64 (requires (<= (+ (vec-len a) (vec-len b)) 33554432)) (vec-len (vec-append a b)))", "vec-append element type mismatch"),
    al_cons("(def (bad N) ((v (i64-vec N)) (x i64)) -> (i64-vec (+ N 1)) (vec-push v x))", "vec-push result length <= max-len"),
    al_cons("(def (bad N) ((v (i64-vec N)) (x int)) -> (i64-vec (+ N 1)) (requires (< (i64-vec-len v) 33554432)) (vec-push v x))", "vec-push i64-vec element i64"),
    al_cons("(def bad ((v (i64-vec 4))) -> (i64-vec 5) (vec-push v 9223372036854775808))", "vec-push i64-vec element i64"),
    al_cons("(def bad ((v (i64-vec 4))) -> (i64-vec 5) (vec-push v -9223372036854775809))", "vec-push i64-vec element i64"),
    al_cons("(def bad ((v (i64-vec 4)) (x i64)) -> (i64-vec 5) (vec-push v (* 16 x)))", "vec-push i64-vec element i64"),
    al_cons("(def (bad N) ((v (i32-vec N)) (x i64)) -> (i32-vec (+ N 1)) (requires (< (i32-vec-len v) 134217724)) (vec-push v x))", "vec-push i32-vec element i32"),
    al_cons("(def bad ((v (i32-vec 4))) -> (i32-vec 5) (vec-push v 2147483648))", "vec-push i32-vec element i32"),
    al_cons("(def (bad N) ((v (u8-vec N)) (x i64)) -> (u8-vec (+ N 1)) (requires (< (u8-vec-len v) 268435456)) (vec-push v x))", "vec-push u8-vec element u8"),
    al_cons("(def bad ((v (u8-vec 4))) -> (u8-vec 5) (vec-push v 256))", "vec-push u8-vec element u8"),
    al_cons("(def bad ((v f32-vec)) -> f32-vec (requires (< (f32-vec-len v) 134217724)) (vec-push v \"bad\"))", "vec-push f32-vec element"),
    al_cons(al_cat(port, " (def (bad N) ((v (vec Port N))) -> (vec Port (+ N 1)) (requires (< (vec-len v) 33554432)) (vec-push v 0))"), "vec-push element"),
    al_cons("(def bad ((v (i64-vec 4)) (lo i64) (hi i64)) -> i64 (requires (and (<= lo hi) (<= hi 4))) (i64-vec-len (vec-sub v lo hi)))", "vec-sub lo >= 0"),
    al_cons("(def bad ((v (i64-vec 4)) (lo i64) (hi i64)) -> i64 (requires (and (>= lo 0) (<= hi 4))) (i64-vec-len (vec-sub v lo hi)))", "vec-sub lo <= hi"),
    al_cons("(def bad ((v (i64-vec 4)) (lo i64) (hi i64)) -> i64 (requires (and (>= lo 0) (<= lo hi))) (i64-vec-len (vec-sub v lo hi)))", "vec-sub hi <= len"),
    al_cons("(def bad ((v (i64-vec 4)) (k i64)) -> i64 (requires (>= k 0)) (i64-vec-len (vec-take v k)))", "vec-take k <= len"),
    al_cons("(def bad ((v (i64-vec 4)) (k i64)) -> i64 (requires (<= k 4)) (i64-vec-len (vec-drop v k)))", "vec-drop k >= 0"),
    al_cons("(def bad ((v (i64-vec 0))) -> i64 (i64-vec-len (vec-tail v)))", "vec-tail len >= 1"),
    al_cons("(def (my-tail N) ((v (i64-vec N))) -> (i64-vec (- N 1)) (vec-tail v)) (def bad ((v (i64-vec 0))) -> i64 (i64-vec-len (my-tail v)))", "requires"),
    al_cons("(def (bad N) ((v (i64-vec N))) -> (i64-vec (+ N 2)) (requires (< (i64-vec-len v) 33554432)) (vec-push v 1))", "ensures"),
    al_cons(al_cat(port, " (def bad ((v vec)) -> (vec Port) (requires (>= (vec-len v) 2)) (vec-tail v))"), "cannot promote non-empty unparameterized vec"),
    al_cons(al_cat(port, " (def bad ((v vec)) -> (vec Port) (requires (>= (vec-len v) 1)) (vec-take v 1))"), "cannot promote non-empty unparameterized vec"),
    al_cons(al_cat(port, " (def bad ((v vec)) -> (vec Port) (requires (>= (vec-len v) 2)) (vec-drop v 1))"), "cannot promote non-empty unparameterized vec"),
    al_cons(al_cat(port, " (def bad ((v vec)) -> (vec Port) (requires (>= (vec-len v) 2)) (vec-sub v 0 1))"), "cannot promote non-empty unparameterized vec"),
    al_cons(al_cat(port, " (def bad ((v vec)) -> (vec Port) (requires (>= (vec-len v) 2)) (let ((w (vec-tail v))) w))"), "requires a modelled vector family"),
    al_cons(al_cat(port, " (def bad ((c bool) (v vec)) -> (vec Port) (requires (>= (vec-len v) 2)) (if c (vec-tail v) (vec 80)))"), "cannot promote non-empty unparameterized vec"),
    al_cons(al_cat(port, " (def bad ((v vec) (p (vec Port))) -> (vec Port) (requires (<= (+ (vec-len v) (vec-len p)) 100)) (vec-append v p))"), "cannot promote non-empty unparameterized vec"),
    al_cons("(def bad ((v vec)) -> (vec i64) (requires (< (vec-len v) 10)) (vec-push v 1))", "cannot promote non-empty unparameterized vec")
  );
}

/// Negative Pillar C cases asserting fail-closed C10 and grammar/budget C1/C2/C7/C8 diagnostics.
// local
[[nodiscard]] AlVal xan_st_t21c_bad_c10_and_grammar() {
  return al_list(
    al_cons("(def (bad N) ((a (i64-vec (* 2 N)))) -> (i64-vec N) (vec-take a 0))", "Unmodelled length obligation"),
    al_cons("(def (bad N) ((a (i64-vec (+ 1 (* 3 N))))) -> i64 (i64-vec-len a))", "divisibility"),
    al_cons("(def (bad N) ((a (f64-vec N)) (b (i64-vec (+ N 1)))) -> i64 (i64-vec-len b))", "Unmodelled length obligation"),
    al_cons("(def (bad N) ((a (f32-vec N)) (b (i64-vec (+ N 1)))) -> i64 (i64-vec-len b))", "float-lane anchor"),
    al_cons("(def (bad N) ((a (i64-vec N))) -> (f32-vec (+ N 1)) (f32-vec-make 1 0))", "Unmodelled length obligation"),
    al_cons("(def bad ((a f64-vec) (b f64-vec)) -> f64-vec (vec-append a b))", "Unmodelled length obligation"),
    al_cons("(def bad ((a f64-vec)) -> f64-vec (vec-push a 1))", "Unmodelled length obligation"),
    al_cons("(def bad ((a f64-vec)) -> f64-vec (vec-tail a))", "Unmodelled length obligation"),
    al_cons("(def (bad M N) ((a (i64-vec (+ M N)))) -> i64 (i64-vec-len a))", "Unmodelled length obligation"),
    al_cons("(def (bad N) ((a (i64-vec (- 5 N)))) -> i64 (i64-vec-len a))", "Unmodelled length obligation"),
    al_cons("(def (bad N) ((a (? (i64-vec (+ N 1))))) -> i64 0)", "Unchecked vector length index"),
    al_cons("(def (bad N) ((a (or (i64-vec (+ N 1)) i64))) -> i64 0)", "Unchecked vector length index"),
    al_cons("(def (bad N) ((a (list (i64-vec (+ N 1))))) -> i64 0)", "Unchecked vector length index"),
    al_cons("(def bad ((a (i64-vec (- 1 2)))) -> i64 0)", "is negative"),
    al_cons("(def (bad M N) ((a (i64-vec (* M N)))) -> i64 0)", "nonlinear length"),
    al_cons("(def (bad N) ((a (i64-vec (* 1048576 (* 2 N))))) -> i64 0)", "exceeds the length budget"),
    al_cons("(def (bad N) ((a (i64-vec (/ N 2)))) -> i64 0)", "is not a length operator")
  );
}

/// Check every positive Pillar C source verifies cleanly.
// local
// effects: (!try)
[[nodiscard]] AlVal xan_st_t21c_all_good(auto srcs, int64_t n) {
  if (al_is_null(srcs)) {
    return al_cons(true, n);
  } else {
    const auto r = xan_verify_source(al_head(srcs));
    if (al_truthy(al_head(r))) {
      return xan_st_t21c_all_good(al_tail(srcs), al_fx_add(n, int64_t{1}));
    } else {
      return al_cons(nullptr, al_cat(al_str(al_tail(r)), " in: ", al_head(srcs)));
    }
  }
}

/// Check every negative Pillar C pair fails AND its diagnostic contains the expected obligation substring.
// local
// effects: (!try)
[[nodiscard]] AlVal xan_st_t21c_all_bad(auto cases, int64_t n) {
  if (al_is_null(cases)) {
    return al_cons(true, n);
  } else {
    const auto c = al_head(cases);
    const auto r = xan_verify_source(al_head(c));
    if (al_truthy(al_head(r))) {
      return al_cons(nullptr, al_cat("unexpectedly verified: ", al_head(c)));
    } else if (!(al_truthy(xan_str_contains_p(al_str(al_tail(r)), al_tail(c))))) {
      return al_cons(nullptr, al_cat("wrong diagnostic '", al_str(al_tail(r)), "' (expected '", al_tail(c), "') in: ", al_head(c)));
    } else {
      return xan_st_t21c_all_bad(al_tail(cases), al_fx_add(n, int64_t{1}));
    }
  }
}

/// Run the Wave-T21 Pillar C native verifier self-test suite.
// effects: (!io !try)
[[nodiscard]] AlVal xan_st_t21c_vecn() {
  const auto good = xan_st_t21c_good();
  const auto bad = xan_append_fast(xan_st_t21c_bad_definedness(), xan_st_t21c_bad_c10_and_grammar());
  const auto gr = xan_st_t21c_all_good(good, int64_t{0});
  const auto br = xan_st_t21c_all_bad(bad, int64_t{0});
  const auto cnt = xan_verify_source("(def (join M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554432)) (vec-append a b))");
  const auto ok = al_and(
    al_head(gr),
    [&]() -> AlVal {
      return al_and(al_head(br), [&]() -> AlVal { return al_head(cnt); });
    }
  );
  return xan_st_report(
    "t21c-linear-vecn",
    ok,
    [&]() -> AlVal {
      if (!al_truthy(al_head(gr))) {
        return al_cat("positive failed: ", al_str(al_tail(gr)));
      } else if (!al_truthy(al_head(br))) {
        return al_cat("negative failed: ", al_str(al_tail(br)));
      } else if (!al_truthy(al_head(cnt))) {
        return al_cat("counted proof failed: ", al_str(al_tail(cnt)));
      } else {
        return al_cat("positive=", al_str(al_tail(gr)), " intended_neg=", al_str(al_tail(br)), "/", al_str(al_tail(br)), " vcs=", al_str(al_at_c<3>(al_tail(cnt))), " kernel_certs=", al_str(al_at_c<4>(al_tail(cnt))));
      }
    }()
  );
}

