// [Alien pure view (cpp) | 14 fns, 0 structs | 3 effectful]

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

/// Shared trait prelude: a two-parameter trait with two concrete impls in both directions.
// local
[[nodiscard]] std::string xan_st_t15_conv() {
  return al_cat("(trait (Convert a b) (convert ((x a)) -> b))", " (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0)))", " (impl (Convert bool i64) (def convert ((x bool)) -> i64 (if x 1 0)))");
}

/// Shared associated-type prelude: a parameterized impl over lists and a concrete impl, each binding Elem.
// local
[[nodiscard]] std::string xan_st_t15_seq() {
  return al_cat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-nil ((xs c)) -> (? Elem)))", " (impl (a) (Seq (list a)) (:type Elem a) (def seq-len ((xs (list a))) -> i64 (len xs))", " (def seq-nil ((xs (list a))) -> (? a) nil))", " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1) (def seq-nil ((xs i64)) -> (? i64) nil))");
}

/// Shared record prelude: a refined port, a closed record with required, nullable and optional keys.
// local
[[nodiscard]] std::string xan_st_t15_cfg() {
  return al_cat("(type Port (i64 p (and (>= p 1) (<= p 65535))))", " (type Config (record (:host i64) (:port Port) (:tls (? bool)) (:timeout :opt i64)))");
}

/// Wave-T15 positives: every program must verify.
// local
[[nodiscard]] AlVal xan_st_t15_good() {
  const auto c = xan_st_t15_conv();
  const auto s = xan_st_t15_seq();
  const auto r = xan_st_t15_cfg();
  return al_list(
    al_cat(c, " (def demo () -> bool (let (((s bool) (convert 42))) s))"),
    al_cat(c, " (trait (Show a) (shw ((x a)) -> i64)) (impl (Show i64) (def shw ((x i64)) -> i64 x))", " (def demo ((x i64)) -> bool (if (> (shw x) 0) (convert x) nil))"),
    al_cat(c, " (def demo ((b bool)) -> i64 (ensures (>= result 0)) (convert b))"),
    al_cat(c, " (def (to2 a b :where (Convert a b)) ((x a)) -> b (convert x)) (def demo () -> bool (to2 5))"),
    al_cat(c, " (def demo () -> bool (convert 7))"),
    al_cat(c, " (trait (Bij a b) :super ((Convert a b) (Convert b a)) (def back ((x a) (y b)) -> b (let (((z b) (convert x))) z)))", " (impl (Bij i64 bool)) (def u () -> bool (back 3 t))"),
    al_cat(s, " (def u ((xs (list i64))) -> i64 (ensures (>= result 0)) (seq-len xs))"),
    al_cat(s, " (def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 (seq-len xs))", " (def u ((xs (list i64))) -> i64 (sum-seq xs))"),
    al_cat(s, " (def (first-or c :where (Seq c)) ((xs c) (d (Elem c))) -> (Elem c) (let ((h (seq-nil xs))) (if (null h) d h)))", " (def u ((xs (list i64))) -> i64 (first-or xs 0))"),
    al_cat("(trait (Sz a) (sz ((x a)) -> i64)) (impl (Sz i64) (def sz ((x i64)) -> i64 1))", " (def (g a :where (Sz a)) ((x a)) -> i64 (sz x)) (def u () -> i64 (g 3))"),
    al_cat(r, " (def h ((c Config)) -> i64 (get c ':host))"),
    al_cat(r, " (def p ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port))"),
    al_cat(r, " (def tm ((c Config)) -> i64 (get-or c ':timeout 5000))"),
    al_cat(r, " (def tm ((c Config)) -> bool (has c ':timeout))"),
    al_cat(r, " (def s ((c Config)) -> Config (put c ':port 443))"),
    al_cat(r, " (def s ((c Config)) -> Config (put c ':timeout 9))"),
    al_cat(r, " (def s ((c Config)) -> Config (del c ':timeout))"),
    al_cat(r, " (def n ((c Config)) -> i64 (ensures (>= result 3)) (len c))"),
    al_cat(r, " (def mk () -> Config (map ':host 1 ':port 8080 ':tls nil))", " (def u () -> i64 (ensures (= result 8080)) (get (mk) ':port))"),
    al_cat("(type A (record (:x i64) (:y i64))) (type B (record (:y i64)))", " (def m ((a A) (b B)) -> A (map-merge a b))"),
    al_cat("(type In (record (:z i64))) (type Out (record (:i In)))", " (def z ((o Out)) -> In (get o ':i))")
  );
}

/// Wave-T15 negatives: each must be rejected, and for the expected reason (`(source . message-substring)`).
// local
[[nodiscard]] AlVal xan_st_t15_bad() {
  const auto c = xan_st_t15_conv();
  const auto s = xan_st_t15_seq();
  const auto r = xan_st_t15_cfg();
  return al_list(
    al_cons(al_cat(c, " (def demo () -> any (convert 42))"), "cannot determine type parameter b"),
    al_cons(al_cat(c, " (def demo () -> i64 (convert \"s\"))"), "do not implement trait convert"),
    al_cons(al_cat(c, " (trait (Bij a b) :super ((Convert a b) (Convert b a)) (def ok ((x a) (y b)) -> bool t)) (impl (Bij i64 str))"), "required by the impl of bij"),
    al_cons("(trait (D a b) (def dd ((x a) (y b)) -> i64 1))", "default method dd of trait d has zero checked instances"),
    al_cons(al_cat("(type Flags (record (:flag :opt bool))) (def ub ((f Flags)) -> i64 (requires (has f ':flag))", " (requires (null (get f ':flag))) (ensures (= result 1)) (if (null (get-or f ':flag t)) 0 1))"), "could not prove ensures in ub"),
    al_cons("(type Cfg (record (:timeout :opt i64))) (def bad-put ((c Cfg)) -> Cfg (put c ':timeout nil))", "Type mismatch in let binding __xan_ov"),
    al_cons("(type Cfg (record (:timeout :opt i64))) (def bad-lit () -> Cfg (map ':timeout nil))", "Type mismatch in let binding __xan_ov"),
    al_cons(al_cat("(type R (record (:x i64))) (def bad-bind () -> i64 (ensures (= result 10)) (let (((r R) (map ':x 10)))", " (bind (get y) (values (lambda (m k) 999) 1) (get r ':x))))"), "record value passed to get"),
    al_cons(al_cat("(trait (T a b) (def m ((x a) (y b)) -> i64 (ensures (= result 999)) 0))", " (impl (T i64 bool) (def m ((x i64) (y bool)) -> i64 (ensures (= result 999)) 999)) (def demo () -> i64 (m 1 t))"), "default method m of trait t has zero checked instances"),
    al_cons("(type Port (i64 p (>= p 1))) (type Inner (record (:port Port))) (type Outer (record (:in Inner))) (def mk () -> Outer (map ':in (map ':port 0)))", "record with refined fields nested in record field :in"),
    al_cons(al_cat("(type I i64) (trait (C a b) (cv ((x a) (y b)) -> i64)) (impl (C i64 bool) (def cv ((x i64) (y bool)) -> i64 1))", " (impl (C I bool) (def cv ((x I) (y bool)) -> i64 2)) (def demo ((x I)) -> i64 (ensures (= result 2)) (cv x t))"), "names a type alias"),
    al_cons(al_cat("(trait (T1 a b) (:type Elem) (foo ((x a) (y b)) -> i64)) (trait (T2 a b) (:type Elem) (foo ((x a) (y b)) -> i64))", " (impl (T1 i64 bool) (:type Elem i64) (def foo ((x i64) (y bool)) -> i64 1))", " (impl (T2 i64 bool) (:type Elem bool) (def foo ((x i64) (y bool)) -> i64 2)) (def demo () -> i64 (foo 1 t))"), "method foo is declared by traits t1 and t2"),
    al_cons(al_cat("(trait (Show a) (shw ((x a)) -> i64)) (impl ((a Show)) (Show (list a)) (def shw ((x (list a))) -> i64 1))", " (struct Unshow (v i64)) (trait (Wrap a b) (wrp ((x a)) -> b)) (impl ((a Show)) (Wrap a i64) (def wrp ((x a)) -> i64 42))", " (def demo ((xs (list Unshow))) -> i64 (wrp xs))"), "do not implement trait wrap"),
    al_cons("(type Cfg (record (:host i64))) (def del-missing ((c Cfg)) -> Cfg (del c ':nonexistent))", "record has no key :nonexistent to delete"),
    al_cons("(trait (C a b) (f ((x a)) -> i64))", "does not mention type parameter b"),
    al_cons("(trait (C a a) (f ((x a)) -> a))", "declares type parameter a twice"),
    al_cons("(trait (C a :b) (f ((x a)) -> a))", "keyword :b is not a type parameter"),
    al_cons("(trait (C a b) (f ((x a) (y b)) -> i64)) (impl (C i64 bool) (def f ((x i64) (y bool)) -> i64 1)) (impl (a) (C i64 a) (def f ((x i64) (y a)) -> i64 2))", "overlapping impls of trait c"),
    al_cons("(trait (C a b) (f ((x a) (y b)) -> i64)) (impl (a b) (C a b) (def f ((x a) (y b)) -> i64 1))", "must anchor at least one position"),
    al_cons("(trait (C a b) (f ((x a) (y b)) -> i64)) (impl (a) (C (pair a a) i64) (def f ((x (pair a a)) (y i64)) -> i64 1))", "occurs twice in the target"),
    al_cons("(trait (C a b) (f ((x a) (y b)) -> i64)) (impl (C i64) (def f ((x i64) (y i64)) -> i64 1))", "expects 2 type arguments, got 1"),
    al_cons(al_cat(c, " (trait (D a b) (dd ((x a)) -> b)) (def (ok1 a b :where (Convert a b)) ((x a)) -> b (convert x))", " (def (zero a b :where (D a b)) ((x a)) -> b (dd x))"), "zero has zero checked instances"),
    al_cons("(trait (Seq c) (:type Elem) (n ((xs c)) -> i64)) (impl (a) (Seq (vec a)) (:type Elem a) (def n ((xs (vec a))) -> i64 0))", "has zero checked instances"),
    al_cons("(trait (Seq c) (:type Elem) (n ((xs c)) -> i64)) (impl (Seq i64) (def n ((xs i64)) -> i64 0))", "does not bind associated type elem"),
    al_cons("(trait (Seq c) (:type Elem) (n ((xs c)) -> i64)) (impl (Seq i64) (:type Elem bool) (:type Foo i64) (def n ((xs i64)) -> i64 0))", "foo is not an associated type"),
    al_cons("(trait (Seq c) (:type Elem) (n ((xs c)) -> i64)) (impl (Seq i64) (:type Elem (fn (i64) i64)) (def n ((xs i64)) -> i64 0))", "Unmodelled associated type binding"),
    al_cons(al_cat(s, " (def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 (seq-len xs))", " (def u ((xs (list bool))) -> i64 (sum-seq xs))"), "is bool, but sum-seq requires i64"),
    al_cons(al_cat(s, " (def (g c :where (Seq c)) ((e (Elem c))) -> i64 1)"), "type parameter c of g is not determined"),
    al_cons(al_cat(s, " (trait (Sz a) (sz ((x a)) -> i64)) (def (g c :where (Sz c)) ((xs c) (e (Elem c))) -> i64 1)"), "requires a (seq c) constraint"),
    al_cons(al_cat(c, " (def (g a :where) ((x a)) -> i64 1)"), ":where needs at least one constraint"),
    al_cons("(trait (| c| a) (f ((x a)) -> a))", "names may not start with a space"),
    al_cons("(trait (C a) (:type | e|) (f ((x a)) -> a))", "names may not start with a space"),
    al_cons(al_cat(r, " (def g ((c Config)) -> any (get c ':prot))"), "record has no key :prot"),
    al_cons(al_cat(r, " (def g ((c Config)) -> Config (del c ':host))"), "cannot delete required record key :host"),
    al_cons(al_cat(r, " (def g ((c Config) (k sym)) -> any (get c k))"), "dynamic key"),
    al_cons(al_cat(r, " (def g () -> Config (map ':host 1 ':tls nil))"), "missing required key :port"),
    al_cons(al_cat(r, " (def g () -> Config (map ':host 1 ':port 80 ':tls nil ':x 1))"), "closed record does not accept key :x"),
    al_cons("(def g ((c (record (:a i64) (:a i64)))) -> i64 1)", "duplicate record key :a"),
    al_cons("(def g ((c (record (a i64)))) -> i64 1)", "record key must be a keyword symbol"),
    al_cons("(def g ((c (record (:a)))) -> i64 1)", "malformed record field"),
    al_cons("(def g ((c (record (:a (list (record (:b i64))))))) -> i64 1)", "nested inside a container"),
    al_cons("(type Port (i64 p (> p 0))) (def g ((c (record (:a (list Port))))) -> i64 1)", "Wave-T12 type nested inside record field"),
    al_cons(al_cat(r, " (def g ((f (fn () any))) -> any (get (funcall f) ':host))"), "closure result"),
    al_cons("(def g ((x any)) -> i64 (let (((c (record (:a i64))) x)) (get c ':a)))", "cannot cast an untyped value"),
    al_cons(al_cat(r, " (def g ((c Config)) -> any (print c))"), "record value passed to print"),
    al_cons("(def g ((c (record (:a i64) &open))) -> any (get c ':b))", "undeclared key :b of an open record"),
    al_cons("(def g ((c (record (:a i64) &open r))) -> i64 1)", "row variable"),
    al_cons(al_cat(r, " (def g ((c Config)) -> i64 (ensures (>= result 1)) (get (put c ':port 0) ':port))"), "could not prove"),
    al_cons(al_cat(r, " (def g ((c Config)) -> Config (put c ':port 0))"), "could not prove"),
    al_cons(al_cat("(type A (record (:x i64) (:y :opt i64))) (type B (record (:y :opt bool)))", " (def m ((a A) (b B)) -> A (map-merge a b))"), "map-merge joins key :y at two types"),
    al_cons("(type D (record (:z i64) &open)) (def g ((d D)) -> i64 (len d))", "len of an open record"),
    al_cons("(def __xan_rec_x () -> i64 (let ((c 1)) c)) (def g ((c (record (:a i64)))) -> i64 1)", "Reserved verifier name"),
    al_cons("(trait (Show a) (shw ((v a)) -> str)) (impl (Show (record (:a i64))) (def shw ((v (record (:a i64)))) -> str \"x\"))", "a structural record type cannot be an impl target")
  );
}

/// Shared module prelude (OM6): the two-parameter trait declared and exported inside a module.
// local
[[nodiscard]] std::string xan_st_t15_mcv() {
  return al_cat("(module cv (export Convert convert) (trait (Convert a b) (convert ((x a)) -> b))", " (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0)))", " (impl (Convert bool i64) (def convert ((x bool)) -> i64 (if x 1 0))))");
}

/// Shared module prelude (OM6): an associated type declared, bound and exported inside a module.
// local
[[nodiscard]] std::string xan_st_t15_msq() {
  return al_cat("(module sq (export Seq seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))", " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1)))");
}

/// Module-scoped Wave-T15 positives (OM6): flattened exactly as the compiler does, each verifies as its flat twin.
// local
[[nodiscard]] AlVal xan_st_t15_mod_good() {
  const auto c = xan_st_t15_mcv();
  const auto s = xan_st_t15_msq();
  return al_list(
    al_cat("(module cv (export Convert convert) (trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0))) (impl (Convert bool i64) (def convert ((x bool)) -> i64 (if x 1 0)))) ", "(module sq (export Seq seq-len first-or) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-nil ((xs c)) -> (? Elem))) (impl (a) (Seq (list a)) (:type Elem a) (def seq-len ((xs (list a))) -> i64 (len xs)) (def seq-nil ((xs (list a))) -> (? a) nil)) (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1) (def seq-nil ((xs i64)) -> (? i64) nil)) (def (first-or c :where (Seq c)) ((xs c) (d (Elem c))) -> (Elem c) (let ((h (seq-nil xs))) (if (null h) d h)))) ", "(module bj (import cv) (export Bij back) (trait (Bij a b) :super ((Convert a b) (Convert b a)) (def back ((x a) (y b)) -> b (let (((z b) (convert x))) z))) (impl (Bij i64 bool))) ", "(module m2 (import sq :as q) (export z) (impl (q/Seq str) (:type q/Elem str) (def seq-len ((xs str)) -> i64 (len xs)) (def seq-nil ((xs str)) -> (? str) nil)) (def z ((s str)) -> i64 (ensures (>= result 0)) (q/seq-len s))) ", "(import cv) ", "(import sq) ", "(import bj) ", "(import m2) ", "(def demo1 ((b bool)) -> i64 (ensures (>= result 0)) (convert b)) ", "(def (sum-seq c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/seq-len xs)) ", "(def demo2 ((xs (list i64))) -> i64 (ensures (>= result 0)) (sum-seq xs)) ", "(def demo3 ((xs (list i64))) -> i64 (first-or xs 0)) ", "(def demo4 () -> bool (back 3 t)) ", "(def demo5 ((s str)) -> i64 (ensures (>= result 0)) (z s))"),
    al_cat(c, " (import cv :as k) (def (to2 a b :where (k/Convert a b)) ((x a)) -> b (k/convert x)) (def demo () -> bool (to2 5))"),
    al_cat(s, " (import sq) (def (g c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/seq-len xs))", " (def f () -> i64 (ensures (= result 1)) (g 3))"),
    al_cat("(module e (export E eqv R rv) (trait (E a b) (eqv ((x a) (y b)) -> i64)) (trait (R a b) :super ((E b a)) (rv ((x a) (y b)) -> i64))", " (impl (E bool i64) (def eqv ((x bool) (y i64)) -> i64 5)) (impl (E i64 bool) (def eqv ((x i64) (y bool)) -> i64 9))", " (impl (R i64 bool) (def rv ((x i64) (y bool)) -> i64 6))) (import e)", " (def (g a b :where (R a b)) ((x a) (y b)) -> i64 (eqv y x)) (def f ((n i64)) -> i64 (ensures (= result 5)) (g n t))"),
    al_cat("(module w (export Show shw Wrap wrp) (trait (Show a) (shw ((x a)) -> i64)) (impl (Show i64) (def shw ((x i64)) -> i64 x))", " (trait (Wrap a b) (wrp ((x a)) -> b)) (impl ((a Show)) (Wrap a i64) (def wrp ((x a)) -> i64 42)))", " (import w) (def demo ((n i64)) -> i64 (ensures (= result 42)) (wrp n))"),
    al_cat("(module cv (export Conv conv) (trait (Conv a b) (conv ((x a)) -> b)) (impl (a) (Conv (list a) i64) (def conv ((x (list a))) -> i64 (len x)))", " (impl (Conv i64 bool) (def conv ((x i64)) -> bool (> x 0)))) (import cv) (def f ((xs (list bool))) -> i64 (ensures (>= result 0)) (conv xs))"),
    al_cat("(module u (export one) (def one () -> i64 1)) (import u) (trait (Seq c) (:type Elem) (hd ((xs c)) -> Elem))", " (impl (Seq i64) (:type Elem i64) (def hd ((xs i64)) -> i64 (one))) (def (g c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 (hd xs))", " (def f () -> i64 (ensures (= result 1)) (g 5))")
  );
}

/// Module-scoped Wave-T15 negatives (OM6): flattening accepts nothing the flat passes would refuse, and module
/// visibility still applies to traits and associated types (`(source . message-substring)`).
// local
[[nodiscard]] AlVal xan_st_t15_mod_bad() {
  const auto c = xan_st_t15_mcv();
  const auto s = xan_st_t15_msq();
  return al_list(
    al_cons(al_cat(c, " (import cv) (def demo ((b bool)) -> i64 (ensures (>= result 2)) (convert b))"), "could not prove ensures in demo"),
    al_cons(al_cat(c, " (import cv) (def demo () -> any (convert 42))"), "cannot determine type parameter b of trait cv__convert"),
    al_cons(al_cat(s, " (import sq) (def (g c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/seq-len xs))", " (def f () -> i64 (ensures (= result 4)) (g 3))"), "could not prove ensures in f"),
    al_cons(al_cat(s, " (import sq) (def (g c :where (sq/Seq c) (= (sq/Elem c) bool)) ((xs c)) -> i64 (sq/seq-len xs)) (def u () -> i64 (g 1))"), "g has zero checked instances"),
    al_cons(al_cat(s, " (module m2 (import sq) (export z) (impl (Seq str) (def seq-len ((xs str)) -> i64 2)) (def z () -> i64 1)) (import m2)"), "does not bind associated type sq__elem"),
    al_cons(al_cat(s, " (module m2 (import sq) (export z) (impl (Seq str) (:type Elem str) (def seq-len ((xs str)) -> i64 (len xs)))", " (def z ((s str)) -> i64 (ensures (>= result 1)) (seq-len s))) (import m2)"), "could not prove ensures in m2__z"),
    al_cons(al_cat("(module sq (export seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))", " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))) (import sq) (def (g c :where (sq/Seq c)) ((xs c)) -> i64 1)"), "'seq' is not exported by module sq"),
    al_cons(al_cat("(module sq (export seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))", " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))) (import sq) (def (g c :where (= (sq/Elem c) i64)) ((xs c)) -> i64 1)"), "'elem' is not exported by module sq"),
    al_cons("(module m (export C f) (trait (C a b) (f ((x a)) -> i64)))", "method m__f of trait m__c does not mention type parameter b"),
    al_cons("(module m (export C f) (trait (C a b) (f ((x a) (y b)) -> i64)) (impl (C i64) (def f ((x i64) (y i64)) -> i64 1)))", "trait m__c expects 2 type arguments, got 1"),
    al_cons("(module m (export C) (trait (C a b) (:type m/E) (f ((x a) (y b)) -> i64)))", "malformed associated type in module m")
  );
}

/// Every negative is rejected with a message containing its expected substring; returns `(cons ok count-or-detail)`.
// local
// effects: (!try)
[[nodiscard]] AlVal xan_st_t15_all_bad(auto cases, int64_t n) {
  if (al_is_null(cases)) {
    return al_cons(true, n);
  } else {
    const auto r = xan_verify_source(al_head(al_head(cases)));
    if (al_truthy(al_head(r))) {
      return al_cons(nullptr, al_cat("accepted: ", al_head(al_head(cases))));
    } else if (!(al_truthy(xan_str_contains_p(al_tail(r), al_tail(al_head(cases)))))) {
      return al_cons(nullptr, al_cat("wrong reason (", al_tail(r), ") for: ", al_head(al_head(cases))));
    } else {
      return xan_st_t15_all_bad(al_tail(cases), al_fx_add(n, int64_t{1}));
    }
  }
}

/// Every positive verifies; returns `(cons ok count-or-detail)`.
// local
// effects: (!try)
[[nodiscard]] AlVal xan_st_t15_all_good(auto srcs, int64_t n) {
  if (al_is_null(srcs)) {
    return al_cons(true, n);
  } else {
    const auto r = xan_verify_source(al_head(srcs));
    if (al_truthy(al_head(r))) {
      return xan_st_t15_all_good(al_tail(srcs), al_fx_add(n, int64_t{1}));
    } else {
      return al_cons(nullptr, al_cat(al_tail(r), " in: ", al_head(srcs)));
    }
  }
}

/// T9C abstract-body soundness positives for Wave-T15 generics and binderless refined caller-TV returns.
// local
[[nodiscard]] AlVal xan_st_t15_t9c_good() {
  const auto cv = "(trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 i64) (def convert ((x i64)) -> i64 x))";
  const auto sq = "(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c))) (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 7))";
  const auto ord = "(trait (Ord a) (cmp ((x a) (y a)) -> i64)) (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (if (< x y) -1 (if (> x y) 1 0))))";
  return al_list(
    al_cat(cv, " (def (ok a :where (Convert a i64)) ((x a)) -> i64 (convert x)) (def f () -> i64 (ok 7))"),
    al_cat(sq, " (def (ok1 c :where (Seq c)) ((xs c)) -> (Elem c) (seq-at xs 0)) (def f ((b Box)) -> i64 (ok1 b))"),
    al_cat(sq, " (def (ok2 c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 (fx+ (seq-at xs 0) 1)) (def f ((b Box)) -> i64 (ok2 b))"),
    al_cat(ord, " (def (k (a Ord)) ((x a) (y a)) -> (a (>= 0 0)) y) (def f () -> i64 (k 1 2))"),
    al_cat(ord, " (def (k (a Ord)) ((x a) (y a)) -> (a (>= (cmp result x) 0)) x) (def f () -> i64 (k 1 2))"),
    al_cat(sq, " (def (ok3 c :where (Seq c)) ((xs c) (m (map sym str))) -> (Elem c) (match m ((record (:path (: p str)) &open) (seq-at xs (len p))) (_ (seq-at xs 0)))) (def main () -> i64 0)"),
    al_cat(sq, " (def (ok4 c :where (Seq c)) ((xs c) (v any)) -> (Elem c) (match v ((: s str) (seq-at xs (len s))) (_ (seq-at xs 0)))) (def main () -> i64 0)"),
    al_cat(sq, " (def (ok5 c :where (Seq c)) ((xs c) (m (map sym i64))) -> (Elem c) (if-match (record (:a x) &open) m (seq-at xs x) (seq-at xs 0))) (def main () -> i64 0)"),
    al_cat(sq, " (type R (record (:a i64) (:b i64))) (def (ok6 c :where (Seq c)) ((xs c) (r R)) -> (Elem c) (match r ((record (:a x) (:b y)) (seq-at xs x)))) (def main () -> i64 0)")
  );
}

/// T9C abstract-body soundness negatives for multi-parameter and associated-type Wave-T15 generics, plus native byte
/// scans whose fixed i64 result is returned as the type variable (rejected by the audit, not by a later instance).
// local
[[nodiscard]] AlVal xan_st_t15_t9c_bad() {
  const auto cv = "(trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 i64) (def convert ((x i64)) -> i64 x))";
  const auto sh = "(trait (Sh a) (shw ((x a)) -> str)) (impl (Sh i64) (def shw ((x i64)) -> str \"i\"))";
  const auto sq = "(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c))) (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 (Box-v b)))";
  const auto sq7 = "(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c))) (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 7))";
  return al_list(
    al_cons(al_cat(cv, " (def (bad a :where (Convert a i64)) ((x a)) -> i64 x) (def f () -> i64 (bad 7))"), "Trait error: return in constrained generic bad expected i64, got a"),
    al_cons(al_cat(cv, " (def (bad a b :where (Convert a b)) ((x a) (y b)) -> i64 (convert x)) (def f () -> i64 (bad 7 8))"), "Trait error: return in constrained generic bad expected i64, got b"),
    al_cons(al_cat(cv, " (def (bad a b :where (Convert a b)) ((x a) (y b)) -> b x) (def f () -> i64 (bad 1 2))"), "Trait error: return in constrained generic bad expected b, got a"),
    al_cons(al_cat(cv, " (def (bad a :where (Convert a i64)) ((x a)) -> (i64 (>= result 0)) x) (def f () -> i64 (bad 7))"), "Trait error: return in constrained generic bad expected i64, got a"),
    al_cons(al_cat(sq, " (def (bad c :where (Seq c)) ((xs c)) -> i64 (seq-at xs 0)) (def f () -> i64 (bad (make-Box 7)))"), "Trait error: return in constrained generic bad expected i64, got __xat_at_elem_c"),
    al_cons(al_cat(sq, " (def (bad c :where (Seq c)) ((xs c)) -> i64 (fx+ (seq-at xs 0) 1)) (def f () -> i64 (bad (make-Box 7)))"), "Trait error: call argument in constrained generic bad expected i64, got __xat_at_elem_c"),
    al_cons(al_cat(sq, " (def (bad c :where (Seq c)) ((xs c)) -> (Elem c) (seq-len xs)) (def f () -> i64 (bad (make-Box 7)))"), "Trait error: return in constrained generic bad expected __xat_at_elem_c, got i64"),
    al_cons(al_cat(sq, " (def (h c :where (Seq c)) ((xs c)) -> (Elem c) (seq-at xs 0)) (def (bad c :where (Seq c)) ((xs c)) -> i64 (h xs)) (def f () -> i64 (bad (make-Box 7)))"), "Trait error: return in constrained generic bad expected i64, got __xat_at_elem_c"),
    al_cons(al_cat(sq, " (def (bad c d :where (Seq c) (Seq d)) ((xs c) (ys d)) -> (Elem d) (seq-at xs 0)) (def f () -> i64 (bad (make-Box 7) (make-Box 8)))"), "Trait error: return in constrained generic bad expected __xat_at_elem_d, got __xat_at_elem_c"),
    al_cons(al_cat("(trait (Eq2 a b) (eqv ((x a) (y b)) -> i64)) (trait (R a b) :super (Eq2 b a) (rf ((x a) (y b)) -> i64))", " (impl (Eq2 i64 i64) (def eqv ((x i64) (y i64)) -> i64 1)) (impl (R i64 i64) (def rf ((x i64) (y i64)) -> i64 1))", " (def (bad a b :where (R a b)) ((x a) (y b)) -> i64 (eqv x y)) (def f () -> i64 (bad 1 2))"), "Trait error: call argument in constrained generic bad expected b, got a"),
    al_cons(al_cat(sq7, " (def (bad c :where (Seq c)) ((xs c) (m (map sym i64))) -> (Elem c) (match m ((record (:a x) &open) x) (_ (seq-at xs 0)))) (def main () -> i64 0)"), "Trait error: return in constrained generic bad expected __xat_at_elem_c, got i64"),
    al_cons(al_cat(sq7, " (def (bad c :where (Seq c)) ((xs c) (v any)) -> (Elem c) (match v ((: n i64) n) (_ (seq-at xs 0)))) (def main () -> i64 0)"), "Trait error: return in constrained generic bad expected __xat_at_elem_c, got i64"),
    al_cons(al_cat(sq7, " (def (bad c :where (Seq c)) ((xs c) (m (map sym i64))) -> (Elem c) (if-match (record (:a x) &open) m x (seq-at xs 0))) (def main () -> i64 0)"), "Trait error: return in constrained generic bad expected __xat_at_elem_c, got i64"),
    al_cons(al_cat(sh, " (def (bad (a Sh)) ((x a) (s str)) -> a (bytes-find-byte s 0 60)) (def f () -> i64 (bad 1 \"<\"))"), "Trait error: return in constrained generic bad expected a, got i64"),
    al_cons(al_cat(sh, " (def (bad (a Sh)) ((x a) (s str)) -> a (bytes-find-html-special s 0)) (def f () -> i64 (bad 1 \"<\"))"), "Trait error: return in constrained generic bad expected a, got i64")
  );
}

/// Wave-T15 suite: positives verify, negatives fail for their own reason, counted proofs ran, and the equivalence
/// checker never certifies an unsound literal-get fold.
// effects: (!io !try)
[[nodiscard]] AlVal xan_st_t15_traits_records() {
  const auto gr = xan_st_t15_all_good(
    xan_append_fast(
      xan_st_t15_good(),
      xan_append_fast(xan_st_t15_mod_good(), xan_st_t15_t9c_good())
    ),
    int64_t{0}
  );
  const auto br = xan_st_t15_all_bad(
    xan_append_fast(
      xan_st_t15_bad(),
      xan_append_fast(xan_st_t15_mod_bad(), xan_st_t15_t9c_bad())
    ),
    int64_t{0}
  );
  const auto cnt = xan_verify_source(al_cat(xan_st_t15_cfg(), " (def p ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port))"));
  const auto cnt2 = xan_verify_source(al_cat(xan_st_t15_conv(), " (def demo ((b bool)) -> i64 (ensures (>= result 0)) (convert b))"));
  const auto eqb = xan_verify_opt_equiv(
    "(def f ((x any)) -> any (get (map ':a 1 ':b (car x)) ':a))",
    "(def f ((x any)) -> any 1)"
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
              return al_and(al_head(cnt2), [&]() -> AlVal { return al_is_null(al_head(eqb)); });
            }
          );
        }
      );
    }
  );
  const auto ok15 = xan_st_report(
    "t15-traits-records",
    ok,
    [&]() -> AlVal {
      if (!al_truthy(al_head(gr))) {
        return al_cat("positive suite failed: ", al_str(al_tail(gr)));
      } else if (!al_truthy(al_head(br))) {
        return al_cat("negative suite failed: ", al_str(al_tail(br)));
      } else if (!al_truthy(al_head(cnt))) {
        return al_cat("counted record positive failed: ", al_str(al_tail(cnt)));
      } else if (!al_truthy(al_head(cnt2))) {
        return al_cat("counted trait positive failed: ", al_str(al_tail(cnt2)));
      } else if (al_truthy(al_head(eqb))) {
        return "an unsound literal-get fold was certified as equivalent";
      } else {
        return al_cat("positive=", al_str(al_tail(gr)), " rejected=", al_str(al_tail(br)), "/", al_str(al_tail(br)), " record_vcs=", al_str(al_at_c<3>(al_tail(cnt))), " record_kernel_certs=", al_str(al_at_c<4>(al_tail(cnt))), " trait_vcs=", al_str(al_at_c<3>(al_tail(cnt2))), " trait_kernel_certs=", al_str(al_at_c<4>(al_tail(cnt2))), " equiv_unsound_rejected=1/1");
      }
    }()
  );
  return al_and(ok15, [&]() -> AlVal { return xan_st_t18b_eff_traits_dyn(); });
}

