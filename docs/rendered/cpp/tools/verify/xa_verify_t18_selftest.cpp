// [Alien pure view (cpp) | 7 fns, 0 structs | 1 effectful]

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

/// Shared Port and PrivPort refinement prelude.
// local
[[nodiscard]] std::string xan_st_t18_port() {
  return "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (type PrivPort (Port p (<= p 1023)))";
}

/// Wave-T18D container-element refinement positives (part 1: lists and vectors).
// local
[[nodiscard]] AlVal xan_st_t18_good_lv() {
  const auto p = xan_st_t18_port();
  return al_list(
    al_cat(p, " (def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))"),
    al_cat(p, " (def second-port ((xs (list Port))) -> i64 (requires (>= (len xs) 2)) (ensures (>= result 1)) (car (cdr xs)))"),
    al_cat(p, " (def nth-port ((xs (list Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (len xs))))", " (ensures (and (>= result 1) (<= result 65535))) (nth i xs))"),
    al_cat(p, " (def hd-or0 ((xs (list Port))) -> i64 (ensures (>= result 0)) (list-head-or xs 0))"),
    al_cat(p, " (def hd-orp ((xs (list Port))) -> Port (list-head-or xs 80))"),
    al_cat(p, " (def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))", " (def ok () -> i64 (ensures (>= result 0)) (first-port (list 80 443)))"),
    al_cat(p, " (def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))", " (def ok () -> i64 (let ((xs (list 80 443))) (first-port xs)))"),
    al_cat(p, " (def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))", " (def ok () -> i64 (first-port (list)))"),
    al_cat(p, " (def mk-list () -> (list Port) (list 80 443))"),
    al_cat(p, " (def add-port ((xs (list Port)) (q Port)) -> (list Port) (cons q xs))"),
    al_cat(p, " (def add-lit ((xs (list Port))) -> (list Port) (let ((ys (cons 443 xs))) ys))"),
    al_cat(p, " (def v0 ((v (vec Port))) -> i64 (requires (> (vec-len v) 0)) (ensures (>= result 1)) (vec-ref v 0))"),
    al_cat(p, " (def a0 ((v (vec Port))) -> i64 (requires (> (vec-len v) 0)) (ensures (<= result 65535)) (at v 0))"),
    al_cat(p, " (def vg0 ((v (vec Port))) -> i64 (ensures (>= result 0)) (vec-get-or v 0 0))"),
    al_cat(p, " (def vgp ((v (vec Port))) -> Port (vec-get-or v 0 80))"),
    al_cat(p, " (def vs ((v (vec Port))) -> (vec Port) (requires (> (vec-len v) 0)) (vec-set v 0 443))"),
    al_cat(p, " (def vp ((v (vec Port))) -> i64 (requires (> (vec-len v) 0)) (ensures (= result 443))", " (vec-ref (put v 0 443) 0))"),
    al_cat(p, " (def mk-vec () -> (vec Port) (vec 80 443))"),
    al_cat(p, " (def mk-vlit () -> (vec Port) #(80 443))"),
    al_cat(p, " (def mk-vmake () -> (vec Port) (vec-make 3 80))"),
    al_cat(p, " (def use-v ((v (vec Port))) -> i64 (vec-len v))", " (def ok () -> i64 (let ((v (vec 80 443))) (use-v v)))"),
    al_cat(p, " (def v2 ((v (vec Port 2))) -> i64 (ensures (>= result 1)) (vec-ref v 1))"),
    al_cat(p, " (def ok-vgo-wrap ((v (vec Port))) -> i64 (requires (= (vec-len v) 2))", " (ensures (and (>= result 1) (<= result 65535))) (vec-get-or v -1 0))"),
    al_cat(p, " (def ok-pgo-wrap ((v (pvec Port))) -> i64 (requires (= (pvec-len v) 2))", " (ensures (and (>= result 1) (<= result 65535))) (pvec-get-or v -1 0))"),
    al_cat(p, " (def ok-vgo-wrap-rb ((v (vec Port))) -> i64 (requires (= (vec-len v) 2))", " (ensures (= result 443)) (vec-get-or (vec-set v 1 443) -1 999))"),
    al_cat(p, " (def ok-vgo-oob-neg ((v (vec Port))) -> i64 (requires (= (vec-len v) 2))", " (ensures (= result 999)) (vec-get-or v -3 999))")
  );
}

/// Wave-T18D container-element refinement positives (part 2: pvecs, maps, subtyping, aliases and modules).
// local
[[nodiscard]] AlVal xan_st_t18_good_pm() {
  const auto p = xan_st_t18_port();
  return al_list(
    al_cat(p, " (def pv0 ((v (pvec Port))) -> i64 (requires (> (pvec-len v) 0)) (ensures (>= result 1)) (pvec-ref v 0))"),
    al_cat(p, " (def pvg ((v (pvec Port))) -> i64 (ensures (>= result 0)) (pvec-get-or v 0 0))"),
    al_cat(p, " (def pvs ((v (pvec Port))) -> (pvec Port) (requires (> (pvec-len v) 0)) (pvec-set v 0 443))"),
    al_cat(p, " (def mk-pv () -> (pvec Port) (pvec-push (pvec-push (pvec-empty) 80) 443))"),
    al_cat(p, " (def use-pv ((v (pvec Port))) -> i64 (pvec-len v))", " (def ok () -> i64 (let ((v (pvec-push (pvec-empty) 80))) (use-pv v)))"),
    al_cat(p, " (def mg1 ((m (map str Port)) (k str)) -> i64 (requires (has m k)) (ensures (>= result 1)) (get m k))"),
    al_cat(p, " (def mg2 ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (if (map-has m k) (map-get m k) 80))"),
    al_cat(p, " (def mg3 ((m (map str Port)) (k str)) -> i64 (ensures (>= result 0))", " (let ((v (get m k))) (if (null v) 0 v)))"),
    al_cat(p, " (def mgo ((m (map str Port)) (k str)) -> i64 (ensures (>= result 0)) (get-or m k 0))"),
    al_cat(p, " (def mgop ((m (map str Port)) (k str)) -> Port (map-get-or m k 80))"),
    al_cat(p, " (def mput ((m (map str Port)) (k str)) -> i64 (ensures (= result 443)) (get (put m k 443) k))"),
    al_cat(p, " (def mdel ((m (map str Port)) (k str)) -> (map str Port) (del m k))"),
    al_cat(p, " (def mk-map () -> (map str Port) (map \"http\" 80 \"https\" 443))"),
    al_cat(p, " (def use-m ((m (map sym Port))) -> i64 (ensures (>= result 0)) (get-or m ':http 0))", " (def ok () -> i64 (let ((m (map ':http 80 ':https 443))) (use-m m)))"),
    al_cat(p, " (def mk-empty () -> (map str Port) (make-map))"),
    al_cat(p, " (def f ((xs (list Port))) -> i64 (len xs)) (def g ((xs (list PrivPort))) -> i64 (f xs))"),
    al_cat(p, " (def g ((xs (vec PrivPort))) -> (vec Port) xs)"),
    al_cat(p, " (def g ((m (map str PrivPort))) -> (map str Port) m)"),
    al_cat(p, " (def count-raw ((xs (list i64))) -> i64 (len xs)) (def g ((xs (list Port))) -> i64 (count-raw xs))"),
    al_cat(p, " (type P2 Port) (def g ((xs (list P2))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))"),
    "(type NES (str s (> (len s) 0))) (def f ((xs (vec NES))) -> i64 (requires (> (vec-len xs) 0)) (ensures (> result 0)) (len (vec-ref xs 0)))",
    "(module mp (export P hd) (type P (i64 p (>= p 1))) (def hd ((xs (list P))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))))"
  );
}

/// Wave-T18D open-record (&open) and refined-record positives.
// local
[[nodiscard]] AlVal xan_st_t18_good_open_rec() {
  const auto p = xan_st_t18_port();
  const auto ocfg = "(type OpenCfg (record (:host str) (:port i64) (:timeout :opt i64) &open))";
  return al_list(
    al_cat(ocfg, " (def g ((r OpenCfg)) -> i64 (get r ':port))"),
    al_cat(ocfg, " (def go ((r OpenCfg)) -> i64 (get-or r ':timeout 5000))"),
    al_cat(ocfg, " (def h ((r OpenCfg)) -> bool (has r ':host))"),
    al_cat(ocfg, " (def ho ((r OpenCfg)) -> bool (has r ':timeout))"),
    al_cat(ocfg, " (def p ((r OpenCfg)) -> OpenCfg (put r ':port 443))"),
    al_cat(ocfg, " (def po ((r OpenCfg)) -> OpenCfg (put r ':timeout 1000))"),
    al_cat(ocfg, " (def d ((r OpenCfg)) -> OpenCfg (del r ':timeout))"),
    al_cat(p, " (type ORef (record (:host str) (:port Port) &open))", " (def gp ((r ORef)) -> i64 (ensures (>= result 1)) (get r ':port))", " (def sp ((r ORef)) -> ORef (put r ':port 443))", " (def ok1 () -> i64 (ensures (>= result 1)) (gp (map ':host \"h\" ':port 80)))", " (def ok2 () -> i64 (ensures (>= result 1)) (gp (map ':host \"h\" ':port 80 ':extra 99)))"),
    al_cat(p, " (type OOpt (record (:host str) (:port :opt Port) &open))", " (def gp ((r OOpt)) -> i64 (ensures (>= result 1)) (get-or r ':port 80))", " (def ok1 () -> i64 (ensures (>= result 1)) (gp (map ':host \"h\")))", " (def ok2 () -> i64 (ensures (>= result 1)) (gp (map ':host \"h\" ':port 443)))"),
    al_cat(p, " (type P2 Port) (type OP2 (record (:port P2) &open))", " (def gp ((r OP2)) -> i64 (ensures (>= result 1)) (get r ':port))"),
    al_cat(p, " (type Full (record (:host str) (:port Port) (:extra i64)))", " (type Narrow (record (:host str) (:port Port) &open))", " (def gp ((r Narrow)) -> i64 (ensures (>= result 1)) (get r ':port))", " (def call-it ((c Full)) -> i64 (ensures (>= result 1)) (gp c))"),
    al_cat("(type Wide (record (:a i64) (:b str) &open)) (type Slim (record (:a i64) &open))", " (def proj ((w Wide)) -> Slim w)"),
    "(type In (record (:z i64))) (type Out (record (:i In) &open)) (def f ((o Out)) -> i64 (get (get o ':i) ':z))",
    "(type EmptyOpen (record &open)) (def id-open ((r EmptyOpen)) -> EmptyOpen r) (def mk () -> EmptyOpen (map ':x 1))",
    "(def mk-nested-vec () -> (vec (vec i64)) (vec-make 2 (vec 1 2)))",
    "(def mk-nested-empty () -> (vec (vec i64)) (vec-make 2 (vec)))",
    "(def mk-exint-let ((x int)) -> (vec int) (let ((w (vec-make 2 x))) w))",
    "(def mk-exint-big () -> (vec int) (vec-make 2 (* 1000000000000 1000000000000)))"
  );
}

/// Wave-T18D container-element refinement negatives: `(source . expected-error-substring)`.
// local
[[nodiscard]] AlVal xan_st_t18_bad_containers() {
  const auto p = xan_st_t18_port();
  const auto fp = "(def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))";
  return al_list(
    al_cons(al_cat(p, " ", fp, " (def bad () -> i64 (first-port (list 1 0 3)))"), "could not prove"),
    al_cons(al_cat(p, " ", fp, " (def bad () -> i64 (let ((xs (list 1 0 3))) (first-port xs)))"), "could not prove"),
    al_cons(al_cat(p, " ", fp, " (def bad ((xs (list i64))) -> i64 (first-port xs))"), "Cannot discharge element refinement"),
    al_cons(al_cat(p, " (def uv ((v (vec Port))) -> i64 (vec-len v)) (def bad ((v (vec i64))) -> i64 (uv v))"), "Cannot discharge element refinement"),
    al_cons(al_cat(p, " (def up ((v (pvec Port))) -> i64 (pvec-len v)) (def bad ((v (pvec i64))) -> i64 (up v))"), "Cannot discharge element refinement"),
    al_cons(al_cat(p, " (def um ((m (map str Port))) -> i64 (get-or m \"a\" 0)) (def bad ((m (map str i64))) -> i64 (um m))"), "Cannot discharge element refinement"),
    al_cons(al_cat(p, " (def bad ((x i64)) -> (list Port) (list x))"), "could not prove"),
    al_cons(al_cat(p, " (def bad ((xs (list Port))) -> (list Port) (cons 0 xs))"), "could not prove"),
    al_cons(al_cat(p, " (def bad ((xs (list Port))) -> (list Port) (let ((ys (cons 0 xs))) ys))"), "could not prove"),
    al_cons(al_cat(p, " (def bad ((xs (list i64))) -> (list Port) (cons 80 xs))"), "Cannot discharge element refinement"),
    al_cons(al_cat(p, " (def bad ((x i64)) -> (vec Port) (vec-make 2 x))"), "could not prove"),
    al_cons("(def bad () -> (vec i64) (vec-make 2 \"bad\"))", "vec-make element type mismatch"),
    al_cons("(def bad ((x int)) -> (vec i64) (vec-make 2 x))", "vec-make element type mismatch"),
    al_cons("(def bad ((x int)) -> (vec i64) (let ((w (vec-make 2 x))) w))", "Return type mismatch"),
    al_cons("(def bad () -> (vec i64) (vec-make 2 (* 1000000000000 1000000000000)))", "vec-make i64 fix61"),
    al_cons("(def bad () -> (vec i64) (let ((w (vec-make 2 (* 1000000000000 1000000000000)))) w))", "vec-make i64 fix61"),
    al_cons("(def bad () -> (vec i64) (let* ((w (vec-make 2 (* 1000000000000 1000000000000)))) w))", "vec-make i64 fix61"),
    al_cons(al_cat(p, " (def bad () -> (vec Port) #(80 0))"), "could not prove"),
    al_cons(al_cat(p, " (def bad ((v (vec Port))) -> (vec Port) (requires (> (vec-len v) 0)) (vec-set v 0 0))"), "could not prove"),
    al_cons(al_cat(p, " (def bad ((v (vec Port))) -> i64 (requires (> (vec-len v) 0)) (vec-ref (put v 0 0) 0))"), "could not prove"),
    al_cons(al_cat(p, " (def bad ((v (pvec Port))) -> (pvec Port) (requires (> (pvec-len v) 0)) (pvec-set v 0 0))"), "could not prove"),
    al_cons(al_cat(p, " (def bad ((v (pvec Port))) -> (pvec Port) (pvec-push v 0))"), "could not prove"),
    al_cons(al_cat(p, " (def bad ((m (map str Port))) -> (map str Port) (put m \"k\" 0))"), "could not prove"),
    al_cons(al_cat(p, " (def bad () -> (map str Port) (map \"ok\" 80 \"bad\" 0))"), "could not prove"),
    al_cons(al_cat(p, " (def bad ((xs (list Port))) -> i64 (ensures (>= result 1)) (car xs))"), "non-empty list"),
    al_cons(al_cat(p, " (def bad ((xs (list Port))) -> i64 (nth 0 xs))"), "index < len"),
    al_cons(al_cat(p, " (def bad ((v (vec Port))) -> i64 (at v 0))"), "index < len"),
    al_cons(al_cat(p, " (def bad ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (get m k))"), "Return type mismatch"),
    al_cons(al_cat(p, " (def bad ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (get-or m k 0))"), "could not prove ensures"),
    al_cons(al_cat(p, " (def bad ((v (vec Port))) -> i64 (ensures (>= result 1)) (vec-get-or v 0 0))"), "could not prove ensures"),
    al_cons(al_cat(p, " (def bad ((xs (list Port))) -> i64 (ensures (>= result 1)) (list-head-or xs 0))"), "could not prove ensures"),
    al_cons(al_cat(p, " (def bad-vgo ((v (vec Port))) -> i64 (requires (= (vec-len v) 2)) (ensures (= result 999)) (vec-get-or v -1 999))"), "could not prove ensures"),
    al_cons(al_cat(p, " (def bad-pgo ((v (pvec Port))) -> i64 (requires (= (pvec-len v) 2)) (ensures (= result 999)) (pvec-get-or v -1 999))"), "could not prove ensures"),
    al_cons(al_cat(p, " (def bad-vgo2 ((v (vec Port))) -> i64 (requires (= (vec-len v) 2)) (ensures (= result 999)) (vec-get-or v -2 999))"), "could not prove ensures"),
    al_cons(al_cat(p, " (def bad-vr ((v (vec Port))) -> i64 (requires (= (vec-len v) 2)) (vec-ref v -1))"), "index >= 0"),
    al_cons(al_cat(p, " (def bad-at ((v (vec Port))) -> i64 (requires (= (vec-len v) 2)) (at v -1))"), "index >= 0"),
    al_cons(al_cat(p, " (def bad-pr ((v (pvec Port))) -> i64 (requires (= (pvec-len v) 2)) (pvec-ref v -1))"), "index >= 0"),
    al_cons(al_cat(p, " (def bad-nth ((xs (list Port))) -> i64 (requires (= (len xs) 2)) (nth -1 xs))"), "index >= 0"),
    al_cons(al_cat(p, " (def bad ((xs (list Port))) -> (list PrivPort) xs)"), "could not prove"),
    al_cons("(type Taut (i64 x (= x x))) (def u ((xs (list Taut))) -> i64 1) (def bad ((v (vec i64))) -> i64 (requires (> (vec-len v) 0)) (let ((xs (list (vec-ref v 0)))) (u xs)))", "Unvalidated value"),
    al_cons(al_cat(p, " ", fp, " (def bad ((xs (list i64))) -> i64 !io (first-port xs))"), "cannot be discharged in a non-pure body"),
    al_cons(al_cat(p, " (def bad ((m (map Port i64))) -> i64 1)"), "where nothing discharges its predicate"),
    al_cons(al_cat(p, " (def bad ((xs (vec (list Port)))) -> i64 1)"), "where nothing discharges its predicate"),
    al_cons(al_cat(p, " (def bad ((xs (? (list Port)))) -> i64 1)"), "where nothing discharges its predicate"),
    al_cons(al_cat(p, " (def bad ((tp (tuple Port i64))) -> i64 1)"), "where nothing discharges its predicate")
  );
}

/// Wave-T18D open-record (&open) and refined-record negatives: `(source . expected-error-substring)`.
// local
[[nodiscard]] AlVal xan_st_t18_bad_open_rec() {
  const auto p = xan_st_t18_port();
  return al_list(
    al_cons("(type O (record (:host str) &open)) (def bad ((r O)) -> bool (ensures (not result)) (has r ':extra))", "undeclared key :extra of an open record"),
    al_cons("(type O (record (:host str) &open)) (def bad ((r O)) -> any (get r ':extra))", "undeclared key :extra of an open record"),
    al_cons("(type O (record (:host str) &open)) (def bad ((r O)) -> i64 (get-or r ':extra 0))", "undeclared key :extra of an open record"),
    al_cons("(type O (record (:host str) &open)) (def bad ((r O)) -> O (put r ':extra 1))", "record has no key :extra"),
    al_cons("(type O (record (:host str) &open)) (def bad ((r O)) -> i64 (ensures (= result 1)) (len r))", "len of an open record"),
    al_cons("(type O (record (:host str) &open)) (def bad ((r O)) -> any (map-keys r))", "map-keys of a record"),
    al_cons("(type O (record (:host str) &open)) (def bad ((r O)) -> any (map-vals r))", "map-vals of a record"),
    al_cons("(type O (record (:host str) &open)) (def bad ((r O) (k sym)) -> any (get r k))", "dynamic key"),
    al_cons(al_cat(p, " (type Cfg (record (:host str) (:port Port)))", " (def use-cfg ((c Cfg)) -> i64 (get c ':port)) (def bad () -> i64 (use-cfg (map ':host \"h\" ':port 0)))"), "could not prove requires of use-cfg"),
    al_cons(al_cat(p, " (type OCfg (record (:host str) (:port Port) &open))", " (def use-cfg ((c OCfg)) -> i64 (get c ':port)) (def bad () -> i64 (use-cfg (map ':host \"h\" ':port 0)))"), "could not prove requires of use-cfg"),
    al_cons(al_cat(p, " (type OCfg (record (:host str) (:port Port) &open))", " (def use-cfg ((c OCfg)) -> i64 (get c ':port)) (def bad () -> i64 (use-cfg (map ':host \"h\" ':port 0 ':extra 1)))"), "could not prove requires of use-cfg"),
    al_cons(al_cat(p, " (type OOpt (record (:host str) (:port :opt Port) &open))", " (def use-opt ((c OOpt)) -> i64 (get-or c ':port 80)) (def bad () -> i64 (use-opt (map ':host \"h\" ':port 0)))"), "could not prove requires of use-opt"),
    al_cons(al_cat(p, " (type P2 Port) (type OP2 (record (:port P2) &open))", " (def use-p2 ((c OP2)) -> i64 (get c ':port)) (def bad () -> i64 (use-p2 (map ':port 0)))"), "could not prove requires of use-p2"),
    al_cons(al_cat(p, " (type OCfg (record (:host str) (:port Port) &open)) (def bad ((r OCfg)) -> OCfg (put r ':port 0))"), "could not prove ensures"),
    al_cons("(type O (record (:host str) &open)) (type C (record (:host str))) (def bad ((r O)) -> C r)", "record value returned"),
    al_cons("(type O1 (record (:host str) &open)) (type O2 (record (:host str) (:timeout :opt i64) &open)) (def bad ((r O1)) -> O2 r)", "open record may hold key :timeout at another type"),
    al_cons(al_cat(p, " (type In (record (:port Port) &open)) (type Out (record (:in In) &open)) (def bad ((o Out)) -> i64 1)"), "record with refined fields nested in record field :in"),
    al_cons("(type O (record (:host str) &open)) (def f ((r O)) -> str (get r ':host)) (def bad () -> str (f (map ':host \"h\" ':x (/ 1 0))))", "divisor != 0")
  );
}

/// Wave-T18D suite: container-element refinements and open records (&open), positives + negatives + counted certs.
// effects: (!io !try)
[[nodiscard]] AlVal xan_st_t18_container_ref_open_rec() {
  const auto good = xan_append_fast(
    xan_st_t18_good_lv(),
    xan_append_fast(xan_st_t18_good_pm(), xan_st_t18_good_open_rec())
  );
  const auto bad = xan_append_fast(xan_st_t18_bad_containers(), xan_st_t18_bad_open_rec());
  const auto gr = xan_st_t15_all_good(good, int64_t{0});
  const auto br = xan_st_t15_all_bad(bad, int64_t{0});
  const auto cnt1 = xan_verify_source(al_cat(xan_st_t18_port(), " (def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))", " (def ok () -> i64 (first-port (list 80 443)))"));
  const auto cnt2 = xan_verify_source(al_cat(xan_st_t18_port(), " (type OCfg (record (:host str) (:port Port) &open))", " (def gp ((r OCfg)) -> i64 (ensures (>= result 1)) (get r ':port))", " (def ok () -> i64 (gp (map ':host \"h\" ':port 80 ':extra 1)))"));
  const auto ok = al_and(
    al_head(gr),
    [&]() -> AlVal {
      return al_and(
        al_head(br),
        [&]() -> AlVal {
          return al_and(al_head(cnt1), [&]() -> AlVal { return al_head(cnt2); });
        }
      );
    }
  );
  return xan_st_report(
    "t18-container-ref-open-rec",
    ok,
    [&]() -> AlVal {
      if (!al_truthy(al_head(gr))) {
        return al_cat("positive suite failed: ", al_str(al_tail(gr)));
      } else if (!al_truthy(al_head(br))) {
        return al_cat("negative suite failed: ", al_str(al_tail(br)));
      } else if (!al_truthy(al_head(cnt1))) {
        return al_cat("counted container-ref positive failed: ", al_str(al_tail(cnt1)));
      } else if (!al_truthy(al_head(cnt2))) {
        return al_cat("counted open-record positive failed: ", al_str(al_tail(cnt2)));
      } else {
        return al_cat("positive=", al_str(al_tail(gr)), " rejected=", al_str(al_tail(br)), "/", al_str(al_tail(br)), " container_vcs=", al_str(al_at_c<3>(al_tail(cnt1))), " container_kernel_certs=", al_str(al_at_c<4>(al_tail(cnt1))), " open_rec_vcs=", al_str(al_at_c<3>(al_tail(cnt2))), " open_rec_kernel_certs=", al_str(al_at_c<4>(al_tail(cnt2))));
      }
    }()
  );
}

