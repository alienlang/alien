// [Alien pure view (cpp) | 10 fns, 0 structs | 2 effectful]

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
template <typename F1, typename F2> inline auto al_if(bool c, F1&& a, F2&& b) {
  using R1 = std::decay_t<std::invoke_result_t<F1>>;
  using R2 = std::decay_t<std::invoke_result_t<F2>>;
  if constexpr (std::is_same_v<R1, R2>) {
    return c ? a() : b();
  } else if constexpr ((std::is_same_v<R1, std::string> && !std::is_same_v<R2, std::nullptr_t> && std::is_convertible_v<R2, std::string_view>) ||
                       (std::is_same_v<R2, std::string> && !std::is_same_v<R1, std::nullptr_t> && std::is_convertible_v<R1, std::string_view>)) {
    return c ? std::string(a()) : std::string(b());
  } else if constexpr (std::is_integral_v<R1> && !std::is_same_v<R1, bool> &&
                       std::is_integral_v<R2> && !std::is_same_v<R2, bool>) {
    return c ? static_cast<int64_t>(a()) : static_cast<int64_t>(b());
  } else {
    return c ? AlVal(a()) : AlVal(b());
  }
}
inline int64_t al_fx_wrap(uint64_t u) { return static_cast<int64_t>(u << 3) >> 3; }
template <typename A, typename B> inline auto al_fx_add(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) + static_cast<uint64_t>(static_cast<int64_t>(b)));
  } else { return AlVal(a) + AlVal(b); }
}
template <typename A, typename B> inline bool al_eq(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_same_v<DA, std::nullptr_t> && std::is_same_v<DB, std::nullptr_t>) { (void)a; (void)b; return true; }
  else if constexpr (std::is_same_v<DA, std::nullptr_t> || std::is_same_v<DB, std::nullptr_t>) {
    if constexpr (std::is_same_v<DA, bool>) { (void)b; return !a; }
    else if constexpr (std::is_same_v<DB, bool>) { (void)a; return !b; }
    else if constexpr (requires { a.is_null(); }) { (void)b; return a.is_null(); }
    else if constexpr (requires { b.is_null(); }) { (void)a; return b.is_null(); }
    else if constexpr (requires { a.has_value(); }) { (void)b; return !a.has_value(); }
    else if constexpr (requires { b.has_value(); }) { (void)a; return !b.has_value(); }
    else { (void)a; (void)b; return false; }
  } else if constexpr (std::is_same_v<DA, bool> && std::is_same_v<DB, bool>) return a == b;
  else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) return static_cast<int64_t>(a) == static_cast<int64_t>(b);
  else if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) return static_cast<double>(a) == static_cast<double>(b);
  else if constexpr (std::is_convertible_v<DA, std::string_view> && std::is_convertible_v<DB, std::string_view>) return std::string_view(a) == std::string_view(b);
  else if constexpr (std::is_same_v<DA, DB> && requires { a == b; }) return a == b;
  else if constexpr (std::is_same_v<DA, AlVal> || std::is_same_v<DB, AlVal>) return AlVal(a) == AlVal(b);
  else { (void)a; (void)b; return false; }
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
template <typename C, typename I> inline auto al_nth(const C& c, const I& i) { return al_at(c, i); }
template <typename... Args> inline std::string al_cat(const Args&... args) {
  std::string out;
  (out.append(al_str(args)), ...);
  return out;
}
inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }

/// Shared Store prelude: effect-parameterized trait with pure Mem and impure Disk (!fs) impls.
// local
[[nodiscard]] std::string xal_st_t18b_store() {
  return al_cat("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))\n", "(struct Mem (v i64))\n", "(struct Disk (v i64))\n", "(impl (Store Mem) (def store-get ((x Mem) (k str)) -> i64 (if (> (Mem-v x) 0) 1 0)))\n", "(impl (Store Disk !fs) (def store-get ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))\n");
}

/// Shared Source prelude for dyn fail-closed tests.
// local
[[nodiscard]] std::string xal_st_t18b_source() {
  return al_cat("(trait (Source s !e) (read-key ((x s) (k str)) -> i64 !e))\n", "(struct Mem (v i64))\n", "(struct Disk (v i64))\n", "(impl (Source Mem) (def read-key ((x Mem) (k str)) -> i64 (if (> (Mem-v x) 0) 1 0)))\n", "(impl (Source Disk !fs) (def read-key ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))\n");
}

/// Wave-T18B whole-file positive program: pure effect-trait instances, :where generic, parameterized impl,
/// associated types, supertrait default method, and unreached effectful shell using Disk + dyn.
// local
[[nodiscard]] std::string xal_st_t18b_pos_src() {
  return al_cat(xal_st_t18b_store(), "(struct (Cached s) (inner s))\n", "(impl (s !e :where (Store s !e)) (Store (Cached s) !e)\n", "  (def store-get ((x (Cached s)) (k str)) -> i64 !e (+ 1 (store-get (Cached-inner x) k))))\n", "(def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k))\n", "(trait (Store2 s !e) :super (Store s !e)\n", "  (def store-twice ((x s) (k str)) -> i64 !e (+ (store-get x k) (store-get x k))))\n", "(impl (Store2 Mem))\n", "(trait (Seq s !e) (:type Elem) (seq-head ((xs s)) -> Elem !e))\n", "(struct MemSeq (xs (list i64)))\n", "(struct DiskSeq (v i64))\n", "(impl (Seq MemSeq) (:type Elem i64) (def seq-head ((xs MemSeq)) -> i64 (len (MemSeq-xs xs))))\n", "(impl (Seq DiskSeq !fs) (:type Elem i64) (def seq-head ((xs DiskSeq)) -> i64 !fs (progn (read-file \"x\") 0)))\n", "(def (first-i64 c !e :where (Seq c !e) (= (Elem c) i64)) ((xs c)) -> i64 !e (seq-head xs))\n", "(def demo1 ((m Mem)) -> i64 (ensures (>= result 0)) (store-get m \"k\"))\n", "(def demo2 ((m Mem)) -> i64 (ensures (>= result 0)) (lookup m \"k\"))\n", "(def demo3 ((c (Cached Mem))) -> i64 (ensures (>= result 1)) (store-get c \"k\"))\n", "(def demo4 ((m Mem)) -> i64 (ensures (>= result 0)) (store-twice m \"k\"))\n", "(def demo5 ((m MemSeq)) -> i64 (ensures (>= result 0)) (first-i64 m))\n", "(def io-shell ((d Disk) (xs (list (dyn (Store !fs))))) -> i64 !fs (progn (store-get d \"k\") (pack-dyn (Store !fs) d) 0))\n");
}

/// Module-scoped positive program with effect-parameterized trait, pure+impure impls, and :where generic.
// local
[[nodiscard]] std::string xal_st_t18b_mod_pos_src() {
  return al_cat("(module st (export Store store-get Mem make-Mem Mem-v Disk make-Disk lookup)\n", "  (trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))\n", "  (struct Mem (v i64))\n", "  (struct Disk (v i64))\n", "  (impl (Store Mem) (def store-get ((x Mem) (k str)) -> i64 (if (> (Mem-v x) 0) 1 0)))\n", "  (impl (Store Disk !fs) (def store-get ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))\n", "  (def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k)))\n", "(import st)\n", "(def demo ((m Mem)) -> i64 (ensures (>= result 0)) (lookup m \"k\"))\n");
}

/// Shared program for `--roots` positive (pure-ok) and negative (io-bad, dyn-bad) reachability tests.
// local
[[nodiscard]] std::string xal_st_t18b_roots_src() {
  return al_cat(xal_st_t18b_store(), "(def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k))\n", "(def pure-ok ((m Mem)) -> i64 (ensures (>= result 0)) (lookup m \"k\"))\n", "(def io-bad ((d Disk)) -> i64 !fs (lookup d \"k\"))\n", "(def dyn-bad ((d (dyn (Store !fs)))) -> i64 !fs 0)\n");
}

/// Extraction-time negatives `(vec roots source expected-substr)`: every one must fail with the exact diagnostic.
// local
[[nodiscard]] AlVal xal_st_t18b_extract_negs() {
  const auto st = xal_st_t18b_store();
  const auto src = xal_st_t18b_source();
  const auto rsrc = xal_st_t18b_roots_src();
  return al_list(
    std::vector<AlVal>{
      nullptr,
      al_cat(st, "(def bad ((d Disk)) -> i64 (store-get d \"k\"))"),
      "Trait error: instance store for disk is effectful (!fs) and cannot be extracted",
    },
    std::vector<AlVal>{
      nullptr,
      al_cat(st, "(def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k))", " (def bad ((d Disk)) -> i64 (lookup d \"k\"))"),
      "Trait error: instance store for disk is effectful (!fs) and cannot be extracted",
    },
    std::vector<AlVal>{
      nullptr,
      al_cat(st, "(struct (Cached s) (inner s))", " (impl (s !e :where (Store s !e)) (Store (Cached s) !e)", "   (def store-get ((x (Cached s)) (k str)) -> i64 !e (store-get (Cached-inner x) k)))", " (def bad ((c (Cached Disk))) -> i64 (store-get c \"k\"))"),
      "Trait error: instance store for (cached disk) is effectful (!fs) and cannot be extracted",
    },
    std::vector<AlVal>{
      al_list("io-bad"),
      rsrc,
      "Trait error: instance store for disk is effectful (!fs) and cannot be extracted",
    },
    std::vector<AlVal>{
      nullptr,
      al_cat("(trait (Log s !e) (emit ((x s)) -> i64 (!io !e)))", " (struct Mem (v i64))", " (impl (Log Mem) (def emit ((x Mem)) -> i64 !io (progn (print (Mem-v x)) 1)))", " (def bad ((m Mem)) -> i64 (emit m))"),
      "Trait error: instance log for mem is effectful (!io) and cannot be extracted",
    },
    std::vector<AlVal>{
      nullptr,
      al_cat(src, "(def bad ((d (dyn Source))) -> i64 0)"),
      "Unmodelled dyn value: (dyn source) has no pack site in the verified program (needed by defun bad)",
    },
    std::vector<AlVal>{
      nullptr,
      al_cat(src, "(def bad ((xs (list (dyn (Source !fs))))) -> i64 0)"),
      "Unmodelled dyn value: (dyn source) has no pack site in the verified program (needed by defun bad)",
    },
    std::vector<AlVal>{
      nullptr,
      al_cat(src, "(def bad ((d Disk)) -> any (pack-dyn (Source !fs) d))"),
      "Unmodelled dyn value: (dyn source) packs disk, whose method read-key is impure",
    },
    std::vector<AlVal>{
      nullptr,
      al_cat(src, "(def bad (m) (pack-dyn (Source !fs) m))"),
      "Unmodelled dyn pack site: cannot determine the concrete type packed at (pack-dyn (source !fs) ...) in defun bad",
    },
    std::vector<AlVal>{
      nullptr,
      al_cat(src, "(type DynSrc (dyn Source)) (def bad ((d DynSrc)) -> i64 0)"),
      "Unmodelled dyn value: (dyn source) has no pack site in the verified program",
    },
    std::vector<AlVal>{
      nullptr,
      "(trait (Show s) (shw ((x s)) -> i64)) (struct Pt (x i64)) (impl (Show Pt) (def shw ((x Pt)) -> i64 (Pt-x x))) (def bad ((d (dyn Show))) -> i64 0)",
      "Unmodelled dyn value: (dyn show) has no pack site in the verified program (needed by defun bad)",
    },
    std::vector<AlVal>{
      al_list("dyn-bad"),
      rsrc,
      "Unmodelled dyn value: (dyn store) has no pack site in the verified program (needed by defun dyn-bad)",
    },
    std::vector<AlVal>{
      nullptr,
      al_cat("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))", " (struct Bad (v i64))", " (def io-helper ((n i64)) -> i64 !io (print n) n)", " (impl (Store Bad) (def store-get ((x Bad) (k str)) -> i64 (io-helper (Bad-v x))))", " (def demo ((b Bad)) -> i64 (store-get b \"k\"))"),
      "io-helper",
    },
    std::vector<AlVal>{
      nullptr,
      al_cat("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))", " (struct Bad (v i64))", " (impl (Store Bad) (def store-get ((x Bad) (k str)) -> i64 (progn (print (Bad-v x)) 1)))", " (def demo ((b Bad)) -> i64 (store-get b \"k\"))"),
      "purity violation",
    },
    std::vector<AlVal>{
      nullptr,
      al_cat("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))", " (struct Disk (v i64))", " (impl (Store Disk !fs) (def store-get ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))", " (def (pure-only a :where (Store a !pure)) ((s a) (k str)) -> i64 (store-get s k))"),
      "Verification target pure-only has zero checked instances",
    },
    std::vector<AlVal>{
      nullptr,
      "(trait (Bad s !io) (m ((x s)) -> i64 !io))",
      "Trait error: invalid effect parameter !io in the header of trait bad",
    },
    std::vector<AlVal>{
      nullptr,
      "(trait (Bad s (!e Show)) (m ((x s)) -> i64 !e))",
      "Trait error: effect parameter !e of trait bad cannot carry trait constraints",
    },
    std::vector<AlVal>{
      nullptr,
      "(trait (Bad s !e) (m ((x s)) -> i64 !z))",
      "Trait error: undeclared effect variable !z in method m of trait bad",
    },
    std::vector<AlVal>{
      nullptr,
      "(trait (Unused s !e) (m ((x s)) -> i64))",
      "Trait error: effect parameter !e of trait unused is not used by any method",
    },
    std::vector<AlVal>{
      nullptr,
      "(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct Mem (v i64)) (impl (Store Mem !e) (def m ((x Mem)) -> i64 !e 1))",
      "Impl error: concrete impl of trait store for mem cannot use effect variable !e",
    },
    std::vector<AlVal>{
      nullptr,
      "(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct Mem (v i64)) (impl (Store Mem) (def m ((x Mem)) -> i64 !io 1))",
      "Impl error: method m of trait store for mem declares effects that differ from the trait",
    },
    std::vector<AlVal>{
      nullptr,
      "(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct (Wrap s) (x s)) (impl (s !e) (Store (Wrap s) !e) (def m ((x (Wrap s))) -> i64 !e 1))",
      "Impl error: effect parameter !e of impl of trait store is not determined by a :where constraint",
    },
    std::vector<AlVal>{
      nullptr,
      al_cat(st, "(def (bad (a Store)) ((s a)) -> i64 (store-get s \"k\"))"),
      "Type error: constraint (a store) in bad must give the effect arguments of trait store",
    },
    std::vector<AlVal>{
      nullptr,
      al_cat("(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct Mem (v i64))", " (impl (Store Mem) (def m ((x Mem)) -> i64 1))", " (impl (Store Mem !io) (def m ((x Mem)) -> i64 !io 2))"),
      "Impl error: overlapping impls of trait store",
    },
    std::vector<AlVal>{
      nullptr,
      al_cat(st, "(def (pure-only a :where (Store a !pure)) ((s a) (k str)) -> i64 (store-get s k))", " (def bad ((d Disk)) -> i64 (pure-only d \"k\"))"),
      "Type error: impl store for disk has effects !fs incompatible with !pure required by pure-only (covariant effect parameter !e)",
    }
  );
}

/// Verify every extraction negative fails with its expected substring; returns `(cons ok detail-or-count)`.
// local
[[nodiscard]] AlVal xal_st_t18b_chk_negs(auto cases, int64_t n) {
  if (al_is_null(cases)) {
    return al_cons(true, n);
  } else {
    const auto c = al_head(cases);
    const auto roots = al_at_c<0>(c);
    const auto src = al_at_c<1>(c);
    const auto want = al_at_c<2>(c);
    const auto pr = xal_parse_lisp(src);
    if (al_is_null(al_head(pr))) {
      return al_cons(nullptr, al_cat("parse failed on negative: ", al_tail(pr)));
    } else {
      const auto [ok, msg, _dc, _lc] = xal_translate_program_roots(al_tail(pr), "T18bNeg", nullptr, roots);
      if (al_truthy(ok)) {
        return al_cons(nullptr, al_cat("accepted negative case: ", src));
      } else if (!(al_truthy(xal_str_contains_p(msg, want)))) {
        return al_cons(nullptr, al_cat("wrong diagnostic (", msg, ") expected (", want, ")"));
      } else {
        return xal_st_t18b_chk_negs(al_tail(cases), al_fx_add(n, int64_t{1}));
      }
    }
  }
}

/// Kernel-refuted negative source: false ensures contract over a pure effect-trait call must be refuted by Lean 4.
// local
[[nodiscard]] std::string xal_st_t18b_kneg_src() {
  return al_cat(xal_st_t18b_store(), "(def bad ((m Mem)) -> i64 (ensures (>= result 5)) (store-get m \"k\"))\n");
}

/// Prepare Wave-T18B live Lean 4 jobs: whole-file positive, --roots positive, module positive, and kernel negative.
// effects: !fs
[[nodiscard]] AlVal xal_st_prep_t18b(auto lean_bin, auto tmp_dir, auto use_pre) {
  const auto nr = xal_st_t18b_chk_negs(xal_st_t18b_extract_negs(), int64_t{0});
  if (al_is_null(al_head(nr))) {
    return std::vector<AlVal>{
      al_sym("done"),
      nullptr,
      al_cat("T18B negative extraction failed: ", al_tail(nr)),
    };
  } else if (al_is_null(lean_bin)) {
    return std::vector<AlVal>{al_sym("skip")};
  } else {
    const auto p1 = xal_parse_lisp(xal_st_t18b_pos_src());
    const auto p2 = xal_parse_lisp(xal_st_t18b_roots_src());
    const auto p3 = xal_parse_lisp(xal_st_t18b_mod_pos_src());
    const auto p4 = xal_parse_lisp(xal_st_t18b_kneg_src());
    if (al_is_null(al_head(p1)) ||
      al_is_null(al_head(p2)) ||
      al_is_null(al_head(p3)) ||
      al_is_null(al_head(p4))) {
      return std::vector<AlVal>{al_sym("done"), nullptr, "T18B positive/kneg source failed to parse"};
    } else {
      const auto [ok1, c1, dc1, _lc1] = xal_translate_program_opts(al_tail(p1), "T18bTest", use_pre);
      const auto [ok2, c2, _dc2, _lc2] = xal_translate_program_roots(al_tail(p2), "T18bRootsTest", use_pre, al_list("pure-ok"));
      const auto [ok3, c3, _dc3, _lc3] = xal_translate_program_opts(al_tail(p3), "T18bModTest", use_pre);
      const auto [ok4, c4, _dc4, _lc4] = xal_translate_program_opts(al_tail(p4), "T18bKNeg", use_pre);
      if (al_is_null(ok1)) {
        return std::vector<AlVal>{
          al_sym("done"),
          nullptr,
          al_cat("T18B whole-file positive failed to extract: ", c1),
        };
      } else if (al_is_null(ok2)) {
        return std::vector<AlVal>{
          al_sym("done"),
          nullptr,
          al_cat("T18B --roots positive failed to extract: ", c2),
        };
      } else if (al_is_null(ok3)) {
        return std::vector<AlVal>{
          al_sym("done"),
          nullptr,
          al_cat("T18B module positive failed to extract: ", c3),
        };
      } else if (al_is_null(ok4)) {
        return std::vector<AlVal>{
          al_sym("done"),
          nullptr,
          al_cat("T18B kernel negative failed to extract: ", c4),
        };
      } else {
        const auto f1 = al_cat(tmp_dir, "/t18b_pos.lean");
        const auto f2 = al_cat(tmp_dir, "/t18b_roots.lean");
        const auto f3 = al_cat(tmp_dir, "/t18b_mod.lean");
        const auto f4 = al_cat(tmp_dir, "/t18b_kneg.lean");
        const auto has_model = al_and(
          (!(al_truthy(xal_str_contains_p(c1, "sorry")))),
          [&]() -> AlVal {
            return al_and(
              (!(al_truthy(xal_str_contains_p(c2, "sorry")))),
              [&]() -> AlVal {
                return al_and(
                  (!(al_truthy(xal_str_contains_p(c3, "sorry")))),
                  [&]() -> AlVal {
                    return al_and(
                      xal_str_contains_p(c1, "theorem demo1_spec"),
                      [&]() -> AlVal {
                        return al_and(
                          xal_str_contains_p(c1, "theorem demo2_spec"),
                          [&]() -> AlVal {
                            return al_and(
                              xal_str_contains_p(c1, "theorem demo3_spec"),
                              [&]() -> AlVal {
                                return al_and(
                                  xal_str_contains_p(c1, "theorem demo4_spec"),
                                  [&]() -> AlVal {
                                    return al_and(
                                      xal_str_contains_p(c1, "theorem demo5_spec"),
                                      [&]() -> AlVal {
                                        return al_and(
                                          xal_str_contains_p(c2, "theorem pure_ok_spec"),
                                          [&]() -> AlVal {
                                            return xal_str_contains_p(c3, "theorem demo_spec");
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
              }
            );
          }
        );
        (void)(al_write_file(f1, c1));
        (void)(al_write_file(f2, c2));
        (void)(al_write_file(f3, c3));
        (void)(al_write_file(f4, c4));
        return std::vector<AlVal>{
          al_sym("run"),
          al_list(
            al_list("t18b_pos", f1),
            al_list("t18b_roots", f2),
            al_list("t18b_mod", f3),
            al_list("t18b_kneg", f4)
          ),
          std::vector<AlVal>{f1, f2, f3, f4, dc1, al_tail(nr), has_model},
        };
      }
    }
  }
}

/// Check live Lean 4.36.0 results for the Wave-T18B suite (0 sorry, 0 sorryAx, 0 warnings, kernel negative refuted).
// effects: (!io !exec)
[[nodiscard]] AlVal xal_st_finish_t18b(auto lean_bin, auto tmp_dir, auto prep, auto res_map, auto use_pre) {
  const auto tag = al_at_c<0>(prep);
  if (al_eq(tag, al_sym("skip"))) {
    return xal_st_skip("t18b-eff-traits-dyn-lean4");
  } else if (al_eq(tag, al_sym("done"))) {
    return xal_st_report("t18b-eff-traits-dyn-lean4", al_at_c<1>(prep), al_at_c<2>(prep));
  } else {
    const auto st = al_at_c<2>(prep);
    const auto e1 = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t18b_pos", al_at_c<0>(st), use_pre);
    const auto e2 = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t18b_roots", al_at_c<1>(st), use_pre);
    const auto e3 = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t18b_mod", al_at_c<2>(st), use_pre);
    const auto e4 = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t18b_kneg", al_at_c<3>(st), use_pre);
    const auto ok1 = al_and(
      (al_nth(int64_t{0}, e1) == int64_t{0}),
      [&]() -> AlVal {
        return al_and(
          xal_st_no_sorry_ax_p(al_nth(int64_t{1}, e1), al_nth(int64_t{2}, e1)),
          [&]() -> AlVal {
            return xal_st_no_warn_p(al_nth(int64_t{1}, e1), al_nth(int64_t{2}, e1));
          }
        );
      }
    );
    const auto ok2 = al_and(
      (al_nth(int64_t{0}, e2) == int64_t{0}),
      [&]() -> AlVal {
        return al_and(
          xal_st_no_sorry_ax_p(al_nth(int64_t{1}, e2), al_nth(int64_t{2}, e2)),
          [&]() -> AlVal {
            return xal_st_no_warn_p(al_nth(int64_t{1}, e2), al_nth(int64_t{2}, e2));
          }
        );
      }
    );
    const auto ok3 = al_and(
      (al_nth(int64_t{0}, e3) == int64_t{0}),
      [&]() -> AlVal {
        return al_and(
          xal_st_no_sorry_ax_p(al_nth(int64_t{1}, e3), al_nth(int64_t{2}, e3)),
          [&]() -> AlVal {
            return xal_st_no_warn_p(al_nth(int64_t{1}, e3), al_nth(int64_t{2}, e3));
          }
        );
      }
    );
    const auto k4_out = al_cat(al_nth(int64_t{1}, e4), "\n", al_nth(int64_t{2}, e4));
    const auto ok4 = al_and(
      (!(al_nth(int64_t{0}, e4) == int64_t{0})),
      [&]() -> AlVal {
        return xal_str_contains_p(k4_out, "unsolved goals");
      }
    );
    const auto pass = al_and(
      al_at_c<6>(st),
      [&]() -> AlVal {
        return al_and(
          ok1,
          [&]() -> AlVal {
            return al_and(ok2, [&]() -> AlVal { return al_and(ok3, [&]() -> AlVal { return ok4; }); });
          }
        );
      }
    );
    return xal_st_report(
      "t18b-eff-traits-dyn-lean4",
      pass,
      al_if(al_truthy(pass), [&]() { return al_cat("exit=0 sorry=0 warnings=0 defuns=", al_str(al_at_c<4>(st)), " rejected=", al_str(al_at_c<5>(st)), " roots_ok=t mod_ok=t kernel_refuted=1/1"); }, [&]() { return al_cat("has_model=", (al_truthy(al_at_c<6>(st)) ? "t" : "nil"), " ok1=", (al_truthy(ok1) ? "t" : "nil"), " rc1=", al_str(al_nth(int64_t{0}, e1)), " err1=", al_nth(int64_t{2}, e1), " ok2=", (al_truthy(ok2) ? "t" : "nil"), " rc2=", al_str(al_nth(int64_t{0}, e2)), " err2=", al_nth(int64_t{2}, e2), " ok3=", (al_truthy(ok3) ? "t" : "nil"), " rc3=", al_str(al_nth(int64_t{0}, e3)), " err3=", al_nth(int64_t{2}, e3), " ok4=", (al_truthy(ok4) ? "t" : "nil"), " rc4=", al_str(al_nth(int64_t{0}, e4))); })
    );
  }
}

