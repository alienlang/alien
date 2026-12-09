// [Alien pure view (cpp) | 145 fns, 0 structs | 0 effectful]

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

using AlMap = std::unordered_map<AlVal, AlVal>;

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
template <typename T> inline bool al_truthy(const T& x) { return !al_is_null(x); }
template <typename A, typename F> inline AlVal al_and(const A& a, F&& b) { return al_truthy(a) ? AlVal(b()) : AlVal(nullptr); }
template <typename A, typename F> inline AlVal al_or(const A& a, F&& b) { return al_truthy(a) ? AlVal(a) : AlVal(b()); }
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
template <typename A, typename B> inline auto al_div(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) {
    return static_cast<double>(a) / static_cast<double>(b);
  } else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    const int64_t x = static_cast<int64_t>(a), y = static_cast<int64_t>(b);
    if (y == 0) throw std::runtime_error("division by zero");
    if (x == (-9223372036854775807LL - 1) && y == -1) return static_cast<int64_t>(-9223372036854775807LL - 1);
    const int64_t q = x / y, r = x % y;
    return (r != 0 && ((x < 0) != (y < 0))) ? (q - 1) : q;
  } else { (void)a; (void)b; return AlVal{}; }
}
template <typename A, typename B> inline auto al_mod(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    const int64_t x = static_cast<int64_t>(a), y = static_cast<int64_t>(b);
    if (y == 0) throw std::runtime_error("modulo by zero");
    if (x == (-9223372036854775807LL - 1) && y == -1) return int64_t{0};
    const int64_t m = x % y;
    return (m != 0 && ((m < 0) != (y < 0))) ? (m + y) : m;
  } else { (void)a; (void)b; return AlVal{}; }
}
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
template <typename A, typename B> inline bool al_equal(const A& a, const B& b) {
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
  else if constexpr (std::is_floating_point_v<DA> && std::is_floating_point_v<DB>) {
    const double x = static_cast<double>(a), y = static_cast<double>(b);
    return ((x != x) && (y != y)) || x == y;
  } else if constexpr (std::is_convertible_v<DA, std::string_view> && std::is_convertible_v<DB, std::string_view>) {
    return std::string_view(a) == std::string_view(b);
  } else if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) return static_cast<int64_t>(a) == static_cast<int64_t>(b);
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
template <typename T> inline bool al_is_pair(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (requires { x.head; x.tail; } || requires { x.first; x.second; }) { (void)x; return true; }
  else if constexpr (requires { x.empty(); } && !std::is_same_v<D, std::string>) return !x.empty();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_pair(*x);
  else { (void)x; return false; }
}
template <typename T> inline bool al_is_str(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_same_v<D, std::string> || std::is_same_v<D, const char*> || std::is_same_v<D, std::string_view>) { (void)x; return true; }
  else if constexpr (requires { x.is_str(); }) return x.is_str();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_str(*x);
  else { (void)x; return false; }
}
template <typename T> inline bool al_is_int(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) { (void)x; return true; }
  else if constexpr (requires { x.is_int(); }) return x.is_int();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_int(*x);
  else { (void)x; return false; }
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
template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {
  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());
  else { (void)b; }
  return a;
}
template <typename C> inline int64_t al_len(const C& c) {
  using D = std::decay_t<C>;
  if constexpr (requires { c.size(); }) return static_cast<int64_t>(c.size());
  else if constexpr (requires { c.is_str(); requires std::is_same_v<std::decay_t<decltype(c.sv)>, std::string>; }) return c.is_str() ? static_cast<int64_t>(c.sv.size()) : 0;
  else if constexpr (requires { c.has_value(); *c; }) return c.has_value() ? al_len(*c) : int64_t{0};
  else if constexpr (requires { std::tuple_size<D>::value; }) { (void)c; return static_cast<int64_t>(std::tuple_size_v<D>); }
  else if constexpr (std::is_array_v<std::remove_reference_t<C>> && std::is_same_v<std::remove_cv_t<std::remove_extent_t<std::remove_reference_t<C>>>, char>) return static_cast<int64_t>(std::string_view(c).size());
  else if constexpr (std::is_same_v<D, const char*> || std::is_same_v<D, char*>) return c ? static_cast<int64_t>(std::string_view(c).size()) : 0;
  else { (void)c; return 0; }
}
template <typename C, typename I1, typename I2> inline auto al_sub(const C& c, const I1& a, const I2& b) {
  using D = std::decay_t<C>;
  const int64_t lo0 = al_int(a), hi0 = al_int(b);
  if constexpr (std::is_same_v<D, std::string>) {
    const int64_t n = static_cast<int64_t>(c.size());
    const int64_t lo = lo0 < 0 ? 0 : (lo0 > n ? n : lo0);
    const int64_t hi = hi0 < lo ? lo : (hi0 > n ? n : hi0);
    return c.substr(static_cast<std::size_t>(lo), static_cast<std::size_t>(hi - lo));
  } else if constexpr (requires { c.begin(); c.size(); }) {
    const int64_t n = static_cast<int64_t>(c.size());
    const int64_t lo = lo0 < 0 ? 0 : (lo0 > n ? n : lo0);
    const int64_t hi = hi0 < lo ? lo : (hi0 > n ? n : hi0);
    return D(c.begin() + lo, c.begin() + hi);
  } else { (void)c; (void)lo0; (void)hi0; return AlVal{}; }
}
template <typename... Args> inline std::string al_cat(const Args&... args) {
  std::string out;
  (out.append(al_str(args)), ...);
  return out;
}
template <typename M, typename K> inline auto al_get(const M& m, const K& k) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {
    auto it = m.find(static_cast<typename DM::key_type>(k));
    return it != m.end() ? it->second : typename DM::mapped_type{};
  } else if constexpr (std::is_same_v<DM, AlVal>) {
    if (const auto* mp = m.template try_as<std::unordered_map<AlVal, AlVal>>()) return al_get(*mp, k);
    return AlVal{};
  } else { (void)m; (void)k; return AlVal{}; }
}
template <typename M, typename K, typename V> inline auto al_put(const M& m, const K& k, const V& v) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {
    DM r = m; r[static_cast<typename DM::key_type>(k)] = static_cast<typename DM::mapped_type>(v); return r;
  } else if constexpr (std::is_same_v<DM, AlVal>) {
    if (const auto* mp = m.template try_as<std::unordered_map<AlVal, AlVal>>()) return al_put(*mp, k, v);
    return AlMap{{AlVal(k), AlVal(v)}};
  } else if constexpr (requires { m.size(); m[std::size_t{0}]; typename DM::value_type; } && !std::is_same_v<DM, std::string>) {
    DM r = m; const int64_t idx = al_int(k);
    if (idx >= 0 && idx < static_cast<int64_t>(r.size())) r[static_cast<std::size_t>(idx)] = static_cast<typename DM::value_type>(v);
    return r;
  } else { (void)m; (void)k; (void)v; return AlMap{}; }
}
template <typename M, typename K> inline bool al_has(const M& m, const K& k) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; m.find(static_cast<typename DM::key_type>(k)); }) {
    return m.find(static_cast<typename DM::key_type>(k)) != m.end();
  } else if constexpr (std::is_same_v<DM, AlVal>) {
    if (const auto* mp = m.template try_as<std::unordered_map<AlVal, AlVal>>()) return al_has(*mp, k);
    return false;
  } else { (void)m; (void)k; return false; }
}
template <typename M> inline auto al_map_keys(const M& m) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; }) {
    std::vector<typename DM::key_type> out; out.reserve(m.size());
    for (const auto& kv : m) out.push_back(kv.first);
    return out;
  } else { (void)m; return std::vector<AlVal>{}; }
}
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline int64_t al_string_find(const std::string& s, const std::string& pat, int64_t start) {
  if (start < 0 || static_cast<std::size_t>(start) > s.size()) return -1;
  const auto pos = s.find(pat, static_cast<std::size_t>(start));
  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);
}
inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {
  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;
  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;
}
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }
inline std::string al_bytes_u32(int64_t) { return std::string(4, '\0'); }

[[nodiscard]] AlVal xa_air_v_check_late_handler_insts(auto insts, auto i, auto n, auto ce_blk, auto ce_idx, auto valtbl, auto fn_name, auto blk_name, auto errs);
[[nodiscard]] AlVal xa_air_w13b_verify_st(auto acc);
[[nodiscard]] AlVal xa_air_st_zeros(auto n, auto acc);

/// Counts the number of active arena frames currently nested on a LIFO region stack.
[[nodiscard]] AlVal xa_air_v_stack_arena_depth(auto rstk, auto acc) {
  if (al_is_null(rstk)) {
    return acc;
  } else if (al_eq(al_head(rstk), al_sym("arena"))) {
    return xa_air_v_stack_arena_depth(al_tail(rstk), al_fx_add(acc, int64_t{1}));
  } else {
    return xa_air_v_stack_arena_depth(al_tail(rstk), acc);
  }
}

/// Returns the innermost active (catch hid blk idx) frame on a LIFO region stack, or nil.
[[nodiscard]] AlVal xa_air_v_stack_catch_frame(auto rstk) {
  if (al_is_null(rstk)) {
    return nullptr;
  } else if (al_is_pair(al_head(rstk)) && al_eq(al_head(al_head(rstk)), al_sym("catch"))) {
    return al_head(rstk);
  } else {
    return xa_air_v_stack_catch_frame(al_tail(rstk));
  }
}

/// Returns the arena nesting depth strictly below the innermost active catch frame on `rstk`.
[[nodiscard]] AlVal xa_air_v_stack_catch_arena_depth(auto rstk) {
  if (al_is_null(rstk)) {
    return int64_t{0};
  } else if (al_is_pair(al_head(rstk)) && al_eq(al_head(al_head(rstk)), al_sym("catch"))) {
    return xa_air_v_stack_arena_depth(al_tail(rstk), int64_t{0});
  } else {
    return xa_air_v_stack_catch_arena_depth(al_tail(rstk));
  }
}

/// Rejects handler uses of SSA values defined in the same block at or after the h.catch.enter site.
[[nodiscard]] AlVal xa_air_v_check_late_catch_vars(auto vars, auto ce_blk, auto ce_idx, auto valtbl, auto fn_name, auto blk_name, auto src, auto errs) {
  if (al_is_null(vars)) {
    return errs;
  } else {
    const auto vn = al_head(vars);
    const auto ve = xa_air_v_val_entry(vn, valtbl);
    if (al_is_null(ve)) {
      return xa_air_v_check_late_catch_vars(
        al_tail(vars),
        ce_blk,
        ce_idx,
        valtbl,
        fn_name,
        blk_name,
        src,
        errs
      );
    } else {
      const auto def_blk = al_nth(int64_t{3}, ve);
      const auto def_idx = al_nth(int64_t{4}, ve);
      if ((def_blk == ce_blk) && (def_idx >= ce_idx)) {
        return xa_air_v_check_late_catch_vars(
          al_tail(vars),
          ce_blk,
          ce_idx,
          valtbl,
          fn_name,
          blk_name,
          src,
          xa_air_v_push_err(
            errs,
            fn_name,
            blk_name,
            src,
            al_cat("Catch handler uses value ", al_cat(al_str(vn), " defined after h.catch.enter"))
          )
        );
      } else {
        return xa_air_v_check_late_catch_vars(
          al_tail(vars),
          ce_blk,
          ce_idx,
          valtbl,
          fn_name,
          blk_name,
          src,
          errs
        );
      }
    }
  }
}

/// Audits all instruction and terminator uses in a handler block for post-h.catch.enter definitions.
[[nodiscard]] AlVal xa_air_v_check_late_handler_blk(auto hblk, auto ce_blk, auto ce_idx, auto valtbl, auto fn_name, auto errs) {
  const auto bname = xa_air_blk_name(hblk);
  const auto insts = xa_air_blk_insts(hblk);
  const auto n = xa_air_v_ninsts(insts);
  const auto e1 = xa_air_v_check_late_handler_insts(
    insts,
    int64_t{0},
    n,
    ce_blk,
    ce_idx,
    valtbl,
    fn_name,
    bname,
    errs
  );
  const auto term = xa_air_blk_term(hblk);
  if (al_is_null(term)) {
    return e1;
  } else {
    return xa_air_v_check_late_catch_vars(
      xa_air_v_term_vars(term),
      ce_blk,
      ce_idx,
      valtbl,
      fn_name,
      bname,
      xa_air_term_src(term),
      e1
    );
  }
}

/// Checks all instructions in a handler-reachable block for illegal late-catch variable uses.
[[nodiscard]] AlVal xa_air_v_check_late_handler_insts(auto insts, auto i, auto n, auto ce_blk, auto ce_idx, auto valtbl, auto fn_name, auto blk_name, auto errs) {
  if (i >= n) {
    return errs;
  } else {
    const auto inst = xa_air_v_inst_at(insts, i);
    return xa_air_v_check_late_handler_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      ce_blk,
      ce_idx,
      valtbl,
      fn_name,
      blk_name,
      xa_air_v_check_late_catch_vars(
        xa_air_v_inst_vars(inst),
        ce_blk,
        ce_idx,
        valtbl,
        fn_name,
        blk_name,
        xa_air_inst_src(inst),
        errs
      )
    );
  }
}

/// Enqueues unvisited successor blocks onto a traversal worklist while updating the visited set.
[[nodiscard]] AlVal xa_air_v_push_unvisited(auto succs, auto wl, auto visited) {
  if (al_is_null(succs)) {
    return al_cons(wl, visited);
  } else {
    const auto s = al_head(succs);
    if (al_truthy(xa_sb_has_p(s, visited))) {
      return xa_air_v_push_unvisited(al_tail(succs), wl, visited);
    } else {
      return xa_air_v_push_unvisited(al_tail(succs), al_cons(s, wl), xa_sb_put(s, true, visited));
    }
  }
}

/// Worklist traversal checking all blocks reachable from a catch handler for post-h.catch.enter uses.
[[nodiscard]] AlVal xa_air_v_check_late_handler_wl(auto wl, auto visited, auto ce_blk, auto ce_idx, auto blocks, auto succs_m, auto valtbl, auto fn_name, auto errs) {
  if (al_is_null(wl)) {
    return errs;
  } else {
    const auto bid = al_head(wl);
    const auto rem = al_tail(wl);
    const auto blk = xa_air_v_blk_at(blocks, bid);
    const auto e1 = xa_air_v_check_late_handler_blk(blk, ce_blk, ce_idx, valtbl, fn_name, errs);
    const auto succs = xa_sb_get_val(bid, succs_m);
    const auto pr = xa_air_v_push_unvisited(succs, rem, visited);
    return xa_air_v_check_late_handler_wl(
      al_head(pr),
      al_tail(pr),
      ce_blk,
      ce_idx,
      blocks,
      succs_m,
      valtbl,
      fn_name,
      e1
    );
  }
}

/// Initiates handler reachability checking (excluding re-entry to the catch block) for late variable uses.
[[nodiscard]] AlVal xa_air_v_check_late_handler_reach(auto hid, auto ce_blk, auto ce_idx, auto blocks, auto succs_m, auto valtbl, auto fn_name, auto errs) {
  if (hid == ce_blk) {
    return errs;
  } else {
    const auto vis = xa_sb_put(hid, true, xa_sb_put(ce_blk, true, AlMap{}));
    return xa_air_v_check_late_handler_wl(
      al_list(hid),
      vis,
      ce_blk,
      ce_idx,
      blocks,
      succs_m,
      valtbl,
      fn_name,
      errs
    );
  }
}

/// Abstractly executes catch/arena enter and exit ops on the LIFO region stack, flagging non-LIFO mismatches.
[[nodiscard]] AlVal xa_air_v_step_region_insts(auto insts, auto i, auto n, auto b, auto rstk, auto blocks, auto blkidx, auto succs_m, auto valtbl, auto fn_name, auto blk_name, auto errs, auto handler_targets) {
  if (i >= n) {
    return al_list(rstk, errs, al_reverse(handler_targets));
  } else {
    const auto inst = xa_air_v_inst_at(insts, i);
    const auto op = xa_air_inst_op(inst);
    const auto opstr = al_str(op);
    const auto flags = xa_air_v_op_flags(xa_air_op_info(op));
    const auto src = xa_air_inst_src(inst);
    if ((!((flags & int64_t{128}) == int64_t{0})) || al_equal(opstr, "h.catch.enter")) {
      const auto hes = xa_air_v_inst_handler_edges_args(xa_air_inst_args(inst), blkidx, nullptr);
      const auto hid = al_if(al_is_pair(hes), [&]() { return al_head(al_head(hes)); }, [&]() { return nullptr; });
      const auto e1 = [&]() -> AlVal {
        if (al_is_null(hid)) {
          return errs;
        } else if (al_is_null(succs_m)) {
          return xa_air_v_check_late_handler_blk(
            xa_air_v_blk_at(blocks, hid),
            b,
            i,
            valtbl,
            fn_name,
            errs
          );
        } else {
          return xa_air_v_check_late_handler_reach(hid, b, i, blocks, succs_m, valtbl, fn_name, errs);
        }
      }();
      const auto nht = al_if(al_is_null(hid), [&]() { return handler_targets; }, [&]() { return al_cons(al_list(hid, rstk), handler_targets); });
      const auto nr = al_cons(al_list(al_sym("catch"), hid, b, i), rstk);
      return xa_air_v_step_region_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        b,
        nr,
        blocks,
        blkidx,
        succs_m,
        valtbl,
        fn_name,
        blk_name,
        e1,
        nht
      );
    } else if ((!((flags & int64_t{256}) == int64_t{0})) || al_equal(opstr, "h.catch.exit")) {
      if (al_is_null(rstk) ||
        (!(al_is_pair(al_head(rstk)) && al_eq(al_head(al_head(rstk)), al_sym("catch"))))) {
        return xa_air_v_step_region_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          b,
          rstk,
          blocks,
          blkidx,
          succs_m,
          valtbl,
          fn_name,
          blk_name,
          xa_air_v_push_err(
            errs,
            fn_name,
            blk_name,
            src,
            "h.catch.exit without matching active catch frame (non-LIFO)"
          ),
          handler_targets
        );
      } else {
        return xa_air_v_step_region_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          b,
          al_tail(rstk),
          blocks,
          blkidx,
          succs_m,
          valtbl,
          fn_name,
          blk_name,
          errs,
          handler_targets
        );
      }
    } else if ((!((flags & int64_t{32}) == int64_t{0})) || al_equal(opstr, "h.arena.enter")) {
      return xa_air_v_step_region_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        b,
        al_cons(al_sym("arena"), rstk),
        blocks,
        blkidx,
        succs_m,
        valtbl,
        fn_name,
        blk_name,
        errs,
        handler_targets
      );
    } else if ((!((flags & int64_t{64}) == int64_t{0})) || al_equal(opstr, "h.arena.exit")) {
      if (al_is_null(rstk) || (!(al_eq(al_head(rstk), al_sym("arena"))))) {
        return xa_air_v_step_region_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          b,
          rstk,
          blocks,
          blkidx,
          succs_m,
          valtbl,
          fn_name,
          blk_name,
          xa_air_v_push_err(
            errs,
            fn_name,
            blk_name,
            src,
            "h.arena.exit without matching active arena frame (non-LIFO)"
          ),
          handler_targets
        );
      } else {
        return xa_air_v_step_region_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          b,
          al_tail(rstk),
          blocks,
          blkidx,
          succs_m,
          valtbl,
          fn_name,
          blk_name,
          errs,
          handler_targets
        );
      }
    } else {
      return xa_air_v_step_region_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        b,
        rstk,
        blocks,
        blkidx,
        succs_m,
        valtbl,
        fn_name,
        blk_name,
        errs,
        handler_targets
      );
    }
  }
}

/// Propagates an exit region stack to successor blocks and flags stack mismatches at CFG merge points.
[[nodiscard]] AlVal xa_air_v_prop_rstack_targets(auto targets, auto rstk, auto blocks, auto rstack_m, auto wl, auto in_wl, auto fn_name, auto src, auto errs) {
  if (al_is_null(targets)) {
    return al_list(rstack_m, wl, in_wl, errs);
  } else {
    const auto tb = al_head(targets);
    const auto rh = xa_sb_get(tb, rstack_m);
    if (al_is_null(rh)) {
      const auto wp = xa_air_v_wl_push(tb, wl, in_wl);
      return xa_air_v_prop_rstack_targets(
        al_tail(targets),
        rstk,
        blocks,
        xa_sb_put(tb, rstk, rstack_m),
        al_head(wp),
        al_tail(wp),
        fn_name,
        src,
        errs
      );
    } else if (al_equal(al_tail(rh), rstk)) {
      return xa_air_v_prop_rstack_targets(
        al_tail(targets),
        rstk,
        blocks,
        rstack_m,
        wl,
        in_wl,
        fn_name,
        src,
        errs
      );
    } else {
      const auto tbname = xa_air_blk_name(xa_air_v_blk_at(blocks, tb));
      return xa_air_v_prop_rstack_targets(
        al_tail(targets),
        rstk,
        blocks,
        rstack_m,
        wl,
        in_wl,
        fn_name,
        src,
        xa_air_v_push_err(
          errs,
          fn_name,
          tbname,
          src,
          al_cat("Region stack mismatch at merge block ", al_str(tbname))
        )
      );
    }
  }
}

/// Propagates the pre-catch region stack to each h.catch.enter handler target.
[[nodiscard]] AlVal xa_air_v_prop_rstack_handlers(auto hlist, auto blocks, auto rstack_m, auto wl, auto in_wl, auto fn_name, auto errs) {
  if (al_is_null(hlist)) {
    return al_list(rstack_m, wl, in_wl, errs);
  } else {
    const auto h = al_head(hlist);
    const auto res = xa_air_v_prop_rstack_targets(
      al_list(al_head(h)),
      al_nth(int64_t{1}, h),
      blocks,
      rstack_m,
      wl,
      in_wl,
      fn_name,
      nullptr,
      errs
    );
    return xa_air_v_prop_rstack_handlers(
      al_tail(hlist),
      blocks,
      al_head(res),
      al_nth(int64_t{1}, res),
      al_nth(int64_t{2}, res),
      fn_name,
      al_nth(int64_t{3}, res)
    );
  }
}

/// Worklist pass verifying consistent LIFO catch/arena stacks across reachable blocks and empty stacks on exit.
[[nodiscard]] AlVal xa_air_v_region_depth_loop(auto wl, auto in_wl, auto blocks, auto blkidx, auto succs_m, auto valtbl, auto rstack_m, auto fn_name, auto errs) {
  if (al_is_null(wl)) {
    return al_cons(rstack_m, errs);
  } else {
    const auto b = al_head(wl);
    const auto rem_wl = al_tail(wl);
    const auto rem_iwl = xa_air_v_set_del(b, in_wl);
    const auto rh = xa_sb_get(b, rstack_m);
    const auto rstk = al_tail(rh);
    const auto blk = xa_air_v_blk_at(blocks, b);
    const auto bname = xa_air_blk_name(blk);
    const auto insts = xa_air_blk_insts(blk);
    const auto sres = xa_air_v_step_region_insts(
      insts,
      int64_t{0},
      xa_air_v_ninsts(insts),
      b,
      rstk,
      blocks,
      blkidx,
      succs_m,
      valtbl,
      fn_name,
      bname,
      errs,
      nullptr
    );
    const auto orstk = al_head(sres);
    const auto e1 = al_nth(int64_t{1}, sres);
    const auto htargets = al_nth(int64_t{2}, sres);
    const auto term = xa_air_blk_term(blk);
    const auto e2 = [&]() -> AlVal {
      if (al_is_null(term)) {
        return e1;
      } else {
        const auto top = al_str(xa_air_term_op(term));
        const auto tsrc = xa_air_term_src(term);
        if (al_equal(top, "ret")) {
          if (al_is_null(orstk)) {
            return e1;
          } else {
            return xa_air_v_push_err(
              e1,
              fn_name,
              bname,
              tsrc,
              "ret with non-empty catch/arena region stack"
            );
          }
        } else if (al_truthy(xa_air_v_tailcall_op_p(top))) {
          if (al_is_null(orstk)) {
            return e1;
          } else {
            return xa_air_v_push_err(
              e1,
              fn_name,
              bname,
              tsrc,
              al_cat(top, " illegal inside catch/arena region")
            );
          }
        } else {
          return e1;
        }
      }
    }();
    const auto tedges = al_if(al_is_null(term), [&]() { return nullptr; }, [&]() { return xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, nullptr); });
    const auto tsuccs = xa_air_v_edges_to_succs(tedges, nullptr);
    const auto pres1 = xa_air_v_prop_rstack_targets(
      tsuccs,
      orstk,
      blocks,
      rstack_m,
      rem_wl,
      rem_iwl,
      fn_name,
      al_if(al_is_null(term), [&]() { return nullptr; }, [&]() { return xa_air_term_src(term); }),
      e2
    );
    const auto pres2 = xa_air_v_prop_rstack_handlers(
      htargets,
      blocks,
      al_head(pres1),
      al_nth(int64_t{1}, pres1),
      al_nth(int64_t{2}, pres1),
      fn_name,
      al_nth(int64_t{3}, pres1)
    );
    return xa_air_v_region_depth_loop(
      al_nth(int64_t{1}, pres2),
      al_nth(int64_t{2}, pres2),
      blocks,
      blkidx,
      succs_m,
      valtbl,
      al_head(pres2),
      fn_name,
      al_nth(int64_t{3}, pres2)
    );
  }
}

/// Moves arena-allocated SSA values deeper than the new arena depth from live avals into the killed set.
[[nodiscard]] AlVal xa_air_v_kill_arena_above(auto vnames, auto avals, auto killed, auto new_ad) {
  if (al_is_null(vnames)) {
    return al_cons(avals, killed);
  } else {
    const auto vn = al_head(vnames);
    const auto ad = xa_sb_get_val(vn, avals);
    if ((!al_is_null(ad)) && (ad > new_ad)) {
      return xa_air_v_kill_arena_above(
        al_tail(vnames),
        xa_air_v_set_del(vn, avals),
        xa_sb_put(vn, true, killed),
        new_ad
      );
    } else {
      return xa_air_v_kill_arena_above(al_tail(vnames), avals, killed, new_ad);
    }
  }
}

/// Records newly defined val destinations at the current arena depth and clears them from the killed set.
[[nodiscard]] AlVal xa_air_v_add_arena_dsts(auto dsts, auto ad, auto avals, auto killed) {
  if (al_is_null(dsts)) {
    return al_cons(avals, killed);
  } else {
    const auto d = al_head(dsts);
    const auto nm = xa_air_v_dst_name(d);
    const auto ty = xa_air_v_dst_type(d);
    const auto k2 = xa_air_v_set_del(nm, killed);
    const auto a2 = al_if(((ad > int64_t{0}) && al_truthy(xa_air_v_type_is_p(ty, "val"))), [&]() { return xa_sb_put(nm, ad, avals); }, [&]() { return avals; });
    return xa_air_v_add_arena_dsts(al_tail(dsts), ad, a2, k2);
  }
}

/// Reports verifier errors whenever an instruction or terminator references an arena val killed by h.arena.exit.
[[nodiscard]] AlVal xa_air_v_check_killed_vars(auto vars, auto killed, auto emit_p, auto fn_name, auto blk_name, auto src, auto errs) {
  if (al_is_null(emit_p) || al_is_null(vars)) {
    return errs;
  } else {
    const auto vn = al_head(vars);
    if (!(al_truthy(xa_sb_has_p(vn, killed)))) {
      return xa_air_v_check_killed_vars(al_tail(vars), killed, emit_p, fn_name, blk_name, src, errs);
    } else {
      return xa_air_v_check_killed_vars(
        al_tail(vars),
        killed,
        emit_p,
        fn_name,
        blk_name,
        src,
        xa_air_v_push_err(
          errs,
          fn_name,
          blk_name,
          src,
          al_cat("Use of killed arena val ", al_cat(al_str(vn), " after h.arena.exit"))
        )
      );
    }
  }
}

/// Steps arena-lifetime tracking across a block, killing values on h.arena.exit and collecting handler snapshots.
[[nodiscard]] AlVal xa_air_v_step_arena_insts(auto insts, auto i, auto n, auto rstk, auto avals, auto killed, auto ordered_vars, auto blkidx, auto emit_p, auto fn_name, auto blk_name, auto errs, auto handler_outs) {
  if (i >= n) {
    return al_list(rstk, avals, killed, errs, handler_outs);
  } else {
    const auto inst = xa_air_v_inst_at(insts, i);
    const auto op = xa_air_inst_op(inst);
    const auto opstr = al_str(op);
    const auto flags = xa_air_v_op_flags(xa_air_op_info(op));
    const auto dsts = xa_air_inst_dsts(inst);
    const auto src = xa_air_inst_src(inst);
    const auto ad = xa_air_v_stack_arena_depth(rstk, int64_t{0});
    const auto e1 = xa_air_v_check_killed_vars(
      xa_air_v_inst_vars(inst),
      killed,
      emit_p,
      fn_name,
      blk_name,
      src,
      errs
    );
    const auto cf = xa_air_v_stack_catch_frame(rstk);
    const auto nh1 = [&]() -> AlVal {
      if ((!al_is_null(cf)) &&
        (!(al_is_null(al_nth(int64_t{1}, cf)))) &&
        al_truthy(xa_air_v_any_call_op_p(opstr))) {
        const auto hid = al_nth(int64_t{1}, cf);
        const auto h_ad = xa_air_v_stack_catch_arena_depth(rstk);
        const auto akeys = al_if((al_is_null(avals) || (al_len(avals) == int64_t{0})), [&]() { return nullptr; }, [&]() { return al_map_keys(avals); });
        const auto kres = xa_air_v_kill_arena_above(akeys, avals, killed, h_ad);
        return al_cons(al_list(al_list(al_list(hid, nullptr, true)), al_head(kres), al_tail(kres)), handler_outs);
      } else {
        return handler_outs;
      }
    }();
    if ((!((flags & int64_t{128}) == int64_t{0})) || al_equal(opstr, "h.catch.enter")) {
      const auto hedges = xa_air_v_inst_handler_edges_args(xa_air_inst_args(inst), blkidx, nullptr);
      const auto akeys = al_if((al_is_null(avals) || (al_len(avals) == int64_t{0})), [&]() { return nullptr; }, [&]() { return al_map_keys(avals); });
      const auto res = xa_air_v_kill_arena_above(akeys, avals, killed, ad);
      const auto hout = al_list(hedges, al_head(res), al_tail(res));
      const auto dk = xa_air_v_add_arena_dsts(dsts, ad, avals, killed);
      const auto hid = al_if(al_is_pair(hedges), [&]() { return al_head(al_head(hedges)); }, [&]() { return nullptr; });
      const auto nr = al_cons(al_list(al_sym("catch"), hid, int64_t{0}, int64_t{0}), rstk);
      return xa_air_v_step_arena_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        nr,
        al_head(dk),
        al_tail(dk),
        ordered_vars,
        blkidx,
        emit_p,
        fn_name,
        blk_name,
        e1,
        al_cons(hout, nh1)
      );
    } else if ((!((flags & int64_t{256}) == int64_t{0})) || al_equal(opstr, "h.catch.exit")) {
      const auto nr = [&]() -> AlVal {
        if (al_is_pair(rstk) &&
          al_is_pair(al_head(rstk)) &&
          al_eq(al_head(al_head(rstk)), al_sym("catch"))) {
          return al_tail(rstk);
        } else {
          return rstk;
        }
      }();
      const auto nad = xa_air_v_stack_arena_depth(nr, int64_t{0});
      const auto dk = xa_air_v_add_arena_dsts(dsts, nad, avals, killed);
      return xa_air_v_step_arena_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        nr,
        al_head(dk),
        al_tail(dk),
        ordered_vars,
        blkidx,
        emit_p,
        fn_name,
        blk_name,
        e1,
        nh1
      );
    } else if ((!((flags & int64_t{32}) == int64_t{0})) || al_equal(opstr, "h.arena.enter")) {
      const auto nr = al_cons(al_sym("arena"), rstk);
      const auto nad = al_fx_add(ad, int64_t{1});
      const auto dk = xa_air_v_add_arena_dsts(dsts, nad, avals, killed);
      return xa_air_v_step_arena_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        nr,
        al_head(dk),
        al_tail(dk),
        ordered_vars,
        blkidx,
        emit_p,
        fn_name,
        blk_name,
        e1,
        nh1
      );
    } else if ((!((flags & int64_t{64}) == int64_t{0})) || al_equal(opstr, "h.arena.exit")) {
      const auto nr = al_if((al_is_pair(rstk) && al_eq(al_head(rstk), al_sym("arena"))), [&]() { return al_tail(rstk); }, [&]() { return rstk; });
      const auto nad = xa_air_v_stack_arena_depth(nr, int64_t{0});
      const auto akeys = al_if((al_is_null(avals) || (al_len(avals) == int64_t{0})), [&]() { return nullptr; }, [&]() { return al_map_keys(avals); });
      const auto kres = xa_air_v_kill_arena_above(akeys, avals, killed, nad);
      const auto dk = xa_air_v_add_arena_dsts(dsts, nad, al_head(kres), al_tail(kres));
      return xa_air_v_step_arena_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        nr,
        al_head(dk),
        al_tail(dk),
        ordered_vars,
        blkidx,
        emit_p,
        fn_name,
        blk_name,
        e1,
        nh1
      );
    } else {
      const auto dk = xa_air_v_add_arena_dsts(dsts, ad, avals, killed);
      return xa_air_v_step_arena_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        rstk,
        al_head(dk),
        al_tail(dk),
        ordered_vars,
        blkidx,
        emit_p,
        fn_name,
        blk_name,
        e1,
        nh1
      );
    }
  }
}

/// Joins two arena-depth maps at a merge point by taking the maximum (deepest) arena depth per value.
[[nodiscard]] AlVal xa_air_v_merge_arena_vals_loop(auto keys, auto m1, auto m2, auto acc) {
  if (al_is_null(keys)) {
    return acc;
  } else {
    const auto k = al_head(keys);
    const auto v1 = xa_sb_get_val(k, m1);
    const auto v2 = xa_sb_get_val(k, m2);
    if (al_is_null(v1) && al_is_null(v2)) {
      return xa_air_v_merge_arena_vals_loop(al_tail(keys), m1, m2, acc);
    } else if (al_is_null(v1)) {
      return xa_air_v_merge_arena_vals_loop(al_tail(keys), m1, m2, xa_sb_put(k, v2, acc));
    } else if (al_is_null(v2)) {
      return xa_air_v_merge_arena_vals_loop(al_tail(keys), m1, m2, xa_sb_put(k, v1, acc));
    } else {
      const auto v = al_if((v1 >= v2), [&]() { return v1; }, [&]() { return v2; });
      return xa_air_v_merge_arena_vals_loop(al_tail(keys), m1, m2, xa_sb_put(k, v, acc));
    }
  }
}

/// Checks key-by-key depth equality between two arena-value depth maps of equal size.
[[nodiscard]] AlVal xa_air_v_arena_vals_eq_loop(auto keys, auto m1, auto m2) {
  if (al_is_null(keys)) {
    return true;
  } else {
    const auto k = al_head(keys);
    const auto v1 = xa_sb_get_val(k, m1);
    const auto v2 = xa_sb_get_val(k, m2);
    if (al_is_null(v1) && al_is_null(v2)) {
      return xa_air_v_arena_vals_eq_loop(al_tail(keys), m1, m2);
    } else if (al_is_null(v1) || al_is_null(v2)) {
      return nullptr;
    } else if (v1 == v2) {
      return xa_air_v_arena_vals_eq_loop(al_tail(keys), m1, m2);
    } else {
      return nullptr;
    }
  }
}

/// Tests whether two arena-value depth maps are identical for dataflow fixpoint convergence.
[[nodiscard]] AlVal xa_air_v_arena_vals_eq_p(auto m1, auto m2, [[maybe_unused]] auto ordered_vars) {
  const auto n1 = al_if(al_is_null(m1), [&]() { return int64_t{0}; }, [&]() { return al_len(m1); });
  const auto n2 = al_if(al_is_null(m2), [&]() { return int64_t{0}; }, [&]() { return al_len(m2); });
  if (!(n1 == n2)) {
    return nullptr;
  } else if (n1 == int64_t{0}) {
    return true;
  } else {
    return xa_air_v_arena_vals_eq_loop(al_map_keys(m1), m1, m2);
  }
}

/// Transfers arena-depth and killed status from edge arguments to a successor block's parameters.
[[nodiscard]] AlVal xa_air_v_arena_edge_params(auto arg_ops, auto params, auto tb_ad, auto aout, auto kout, auto aacc, auto kacc) {
  if (al_is_null(arg_ops) || al_is_null(params)) {
    return al_cons(aacc, kacc);
  } else {
    const auto aop = al_head(arg_ops);
    const auto bp = al_head(params);
    const auto bnm = xa_air_v_param_name(bp);
    const auto bty = xa_air_v_param_type(bp);
    if (al_eq(xa_air_v_op_tag(aop), al_sym("var"))) {
      const auto anm = xa_air_v_op_arg1(aop);
      const auto k2 = al_if((!(al_truthy(xa_sb_has_p(anm, kout)))), [&]() { return kacc; }, [&]() { return xa_sb_put(bnm, true, kacc); });
      const auto ad = xa_sb_get_val(anm, aout);
      const auto a2 = al_if((al_truthy(xa_air_v_type_is_p(bty, "val")) && (!al_is_null(ad))), [&]() { return xa_sb_put(bnm, ad, aacc); }, [&]() { return aacc; });
      return xa_air_v_arena_edge_params(al_tail(arg_ops), al_tail(params), tb_ad, aout, kout, a2, k2);
    } else {
      return xa_air_v_arena_edge_params(
        al_tail(arg_ops),
        al_tail(params),
        tb_ad,
        aout,
        kout,
        aacc,
        kacc
      );
    }
  }
}

/// Propagates arena-value and killed sets across outgoing CFG edges, enqueuing successors on changes.
[[nodiscard]] AlVal xa_air_v_prop_arena_edges(auto edges, auto aout, auto kout, auto blocks, auto rstack_m, auto ain_m, auto kin_m, auto wl, auto in_wl, auto ordered_vars) {
  if (al_is_null(edges)) {
    return al_list(ain_m, kin_m, wl, in_wl);
  } else {
    const auto ed = al_head(edges);
    const auto tb = al_head(ed);
    const auto arg_ops = al_nth(int64_t{1}, ed);
    const auto tblk = xa_air_v_blk_at(blocks, tb);
    const auto tparams = xa_air_blk_params(tblk);
    const auto rh = xa_sb_get(tb, rstack_m);
    const auto tb_ad = al_if(al_is_null(rh), [&]() { return int64_t{0}; }, [&]() { return xa_air_v_stack_arena_depth(al_tail(rh), int64_t{0}); });
    const auto aclean = xa_air_v_set_del_params(tparams, aout);
    const auto kclean = xa_air_v_set_del_params(tparams, kout);
    const auto ep = xa_air_v_arena_edge_params(arg_ops, tparams, tb_ad, aout, kout, aclean, kclean);
    const auto edge_a = al_head(ep);
    const auto edge_k = al_tail(ep);
    const auto old_ah = xa_sb_get(tb, ain_m);
    const auto old_kh = xa_sb_get(tb, kin_m);
    const auto seen_p = (!al_is_null(old_ah));
    const auto new_a = [&]() -> AlVal {
      if (al_is_null(seen_p)) {
        return edge_a;
      } else if (al_is_null(al_tail(old_ah)) || (al_len(al_tail(old_ah)) == int64_t{0})) {
        return edge_a;
      } else if (al_is_null(edge_a) || (al_len(edge_a) == int64_t{0})) {
        return al_tail(old_ah);
      } else {
        return xa_air_v_merge_arena_vals_loop(
          al_map_keys(edge_a),
          al_tail(old_ah),
          edge_a,
          al_tail(old_ah)
        );
      }
    }();
    const auto new_k = al_if(al_is_null(seen_p), [&]() { return edge_k; }, [&]() { return xa_air_v_set_union(al_tail(old_kh), edge_k, ordered_vars); });
    const auto changed = al_or(
      al_is_null(seen_p),
      [&]() -> AlVal {
        return al_or(
          (!(al_truthy(xa_air_v_arena_vals_eq_p(al_tail(old_ah), new_a, ordered_vars)))),
          [&]() -> AlVal {
            return xa_air_v_set_grew_p(al_tail(old_kh), new_k);
          }
        );
      }
    );
    const auto wp = al_if(al_truthy(changed), [&]() { return xa_air_v_wl_push(tb, wl, in_wl); }, [&]() { return al_cons(wl, in_wl); });
    return xa_air_v_prop_arena_edges(
      al_tail(edges),
      aout,
      kout,
      blocks,
      rstack_m,
      xa_sb_put(tb, new_a, ain_m),
      xa_sb_put(tb, new_k, kin_m),
      al_head(wp),
      al_tail(wp),
      ordered_vars
    );
  }
}

/// Propagates mid-block catch/call arena snapshots to handler targets during arena dataflow.
[[nodiscard]] AlVal xa_air_v_prop_arena_handlers(auto houts, auto blocks, auto rstack_m, auto ain_m, auto kin_m, auto wl, auto in_wl, auto ordered_vars) {
  if (al_is_null(houts)) {
    return al_list(ain_m, kin_m, wl, in_wl);
  } else {
    const auto ho = al_head(houts);
    const auto res = xa_air_v_prop_arena_edges(
      al_head(ho),
      al_nth(int64_t{1}, ho),
      al_nth(int64_t{2}, ho),
      blocks,
      rstack_m,
      ain_m,
      kin_m,
      wl,
      in_wl,
      ordered_vars
    );
    return xa_air_v_prop_arena_handlers(
      al_tail(houts),
      blocks,
      rstack_m,
      al_head(res),
      al_nth(int64_t{1}, res),
      al_nth(int64_t{2}, res),
      al_nth(int64_t{3}, res),
      ordered_vars
    );
  }
}

/// Forward fixpoint dataflow computing may-be-arena-allocated and may-be-killed value sets across blocks.
[[nodiscard]] AlVal xa_air_v_arena_df_loop(auto wl, auto in_wl, auto blocks, auto blkidx, auto rstack_m, auto ain_m, auto kin_m, auto ordered_vars) {
  if (al_is_null(wl)) {
    return al_cons(ain_m, kin_m);
  } else {
    const auto b = al_head(wl);
    const auto rem_wl = al_tail(wl);
    const auto rem_iwl = xa_air_v_set_del(b, in_wl);
    const auto rh = xa_sb_get(b, rstack_m);
    if (al_is_null(rh)) {
      return xa_air_v_arena_df_loop(
        rem_wl,
        rem_iwl,
        blocks,
        blkidx,
        rstack_m,
        ain_m,
        kin_m,
        ordered_vars
      );
    } else {
      const auto rstk = al_tail(rh);
      const auto blk = xa_air_v_blk_at(blocks, b);
      const auto insts = xa_air_blk_insts(blk);
      const auto ai = [&]() -> AlVal {
        const auto h = xa_sb_get(b, ain_m);
        if (al_is_null(h)) {
          return AlMap{};
        } else {
          return al_tail(h);
        }
      }();
      const auto ki = [&]() -> AlVal {
        const auto h = xa_sb_get(b, kin_m);
        if (al_is_null(h)) {
          return AlMap{};
        } else {
          return al_tail(h);
        }
      }();
      const auto sres = xa_air_v_step_arena_insts(
        insts,
        int64_t{0},
        xa_air_v_ninsts(insts),
        rstk,
        ai,
        ki,
        ordered_vars,
        blkidx,
        nullptr,
        nullptr,
        nullptr,
        nullptr,
        nullptr
      );
      const auto orstk = al_head(sres);
      const auto aout = al_nth(int64_t{1}, sres);
      const auto kout = al_nth(int64_t{2}, sres);
      const auto houts0 = al_nth(int64_t{4}, sres);
      const auto term = xa_air_blk_term(blk);
      const auto cf = xa_air_v_stack_catch_frame(orstk);
      const auto houts = [&]() -> AlVal {
        if ((!al_is_null(term)) &&
          (!al_is_null(cf)) &&
          (!(al_is_null(al_nth(int64_t{1}, cf)))) &&
          al_equal(al_str(xa_air_term_op(term)), "h.catch-ret")) {
          const auto hid = al_nth(int64_t{1}, cf);
          const auto h_ad = xa_air_v_stack_catch_arena_depth(orstk);
          const auto akeys = al_if((al_is_null(aout) || (al_len(aout) == int64_t{0})), [&]() { return nullptr; }, [&]() { return al_map_keys(aout); });
          const auto kres = xa_air_v_kill_arena_above(akeys, aout, kout, h_ad);
          return al_cons(al_list(al_list(al_list(hid, nullptr, true)), al_head(kres), al_tail(kres)), houts0);
        } else {
          return houts0;
        }
      }();
      const auto tedges = al_if(al_is_null(term), [&]() { return nullptr; }, [&]() { return xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, nullptr); });
      const auto p1 = xa_air_v_prop_arena_edges(
        tedges,
        aout,
        kout,
        blocks,
        rstack_m,
        ain_m,
        kin_m,
        rem_wl,
        rem_iwl,
        ordered_vars
      );
      const auto p2 = xa_air_v_prop_arena_handlers(
        houts,
        blocks,
        rstack_m,
        al_head(p1),
        al_nth(int64_t{1}, p1),
        al_nth(int64_t{2}, p1),
        al_nth(int64_t{3}, p1),
        ordered_vars
      );
      return xa_air_v_arena_df_loop(
        al_nth(int64_t{2}, p2),
        al_nth(int64_t{3}, p2),
        blocks,
        blkidx,
        rstack_m,
        al_head(p2),
        al_nth(int64_t{1}, p2),
        ordered_vars
      );
    }
  }
}

/// Emits final use-after-h.arena.exit diagnostics across all blocks using the converged arena dataflow result.
[[nodiscard]] AlVal xa_air_v_arena_emit_blks(auto blocks, auto b, auto nb, auto rstack_m, auto ain_m, auto kin_m, auto ordered_vars, auto blkidx, auto fn_name, auto errs) {
  if (b >= nb) {
    return errs;
  } else {
    const auto rh = xa_sb_get(b, rstack_m);
    const auto rstk = al_if(al_is_null(rh), [&]() { return nullptr; }, [&]() { return al_tail(rh); });
    const auto blk = xa_air_v_blk_at(blocks, b);
    const auto bname = xa_air_blk_name(blk);
    const auto insts = xa_air_blk_insts(blk);
    const auto ai = [&]() -> AlVal {
      const auto h = xa_sb_get(b, ain_m);
      if (al_is_null(h)) {
        return AlMap{};
      } else {
        return al_tail(h);
      }
    }();
    const auto ki = [&]() -> AlVal {
      const auto h = xa_sb_get(b, kin_m);
      if (al_is_null(h)) {
        return AlMap{};
      } else {
        return al_tail(h);
      }
    }();
    const auto sres = xa_air_v_step_arena_insts(
      insts,
      int64_t{0},
      xa_air_v_ninsts(insts),
      rstk,
      ai,
      ki,
      ordered_vars,
      blkidx,
      true,
      fn_name,
      bname,
      errs,
      nullptr
    );
    const auto kout = al_nth(int64_t{2}, sres);
    const auto e1 = al_nth(int64_t{3}, sres);
    const auto term = xa_air_blk_term(blk);
    const auto e2 = [&]() -> AlVal {
      if (al_is_null(term)) {
        return e1;
      } else {
        return xa_air_v_check_killed_vars(
          xa_air_v_term_vars(term),
          kout,
          true,
          fn_name,
          bname,
          xa_air_term_src(term),
          e1
        );
      }
    }();
    return xa_air_v_arena_emit_blks(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      rstack_m,
      ain_m,
      kin_m,
      ordered_vars,
      blkidx,
      fn_name,
      e2
    );
  }
}

/// Checks unreachable blocks in isolation for non-LIFO region ops and ret/tailcall with open regions.
[[nodiscard]] AlVal xa_air_v_check_unreach_regions(auto blocks, auto b, auto nb, auto rstack_m, auto blkidx, auto succs_m, auto valtbl, auto fn_name, auto errs) {
  if (b >= nb) {
    return errs;
  } else if (al_truthy(xa_sb_has_p(b, rstack_m))) {
    return xa_air_v_check_unreach_regions(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      rstack_m,
      blkidx,
      succs_m,
      valtbl,
      fn_name,
      errs
    );
  } else {
    const auto blk = xa_air_v_blk_at(blocks, b);
    const auto bname = xa_air_blk_name(blk);
    const auto insts = xa_air_blk_insts(blk);
    const auto sres = xa_air_v_step_region_insts(
      insts,
      int64_t{0},
      xa_air_v_ninsts(insts),
      b,
      nullptr,
      blocks,
      blkidx,
      succs_m,
      valtbl,
      fn_name,
      bname,
      errs,
      nullptr
    );
    const auto orstk = al_head(sres);
    const auto e1 = al_nth(int64_t{1}, sres);
    const auto term = xa_air_blk_term(blk);
    const auto e2 = [&]() -> AlVal {
      if (al_is_null(term)) {
        return e1;
      } else {
        const auto top = al_str(xa_air_term_op(term));
        const auto tsrc = xa_air_term_src(term);
        if (al_equal(top, "ret") && (!al_is_null(orstk))) {
          return xa_air_v_push_err(
            e1,
            fn_name,
            bname,
            tsrc,
            "ret with non-empty catch/arena region stack"
          );
        } else if (al_truthy(xa_air_v_tailcall_op_p(top)) && (!al_is_null(orstk))) {
          return xa_air_v_push_err(
            e1,
            fn_name,
            bname,
            tsrc,
            al_cat(top, " illegal inside catch/arena region")
          );
        } else {
          return e1;
        }
      }
    }();
    return xa_air_v_check_unreach_regions(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      rstack_m,
      blkidx,
      succs_m,
      valtbl,
      fn_name,
      e2
    );
  }
}

/// Orchestrates LIFO catch/arena stack verification and (when arena ops exist) arena lifetime kill checking.
[[nodiscard]] AlVal xa_air_v_check_regions_cfg(auto fn, auto ordered_vars, auto check_arena_p, auto succs_m, auto errs) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = xa_air_v_nblks(blocks);
  const auto blkidx = xa_air_fn_blkidx(fn);
  const auto valtbl = xa_air_fn_valtbl(fn);
  const auto fn_name = xa_air_fn_name(fn);
  const auto dres = xa_air_v_region_depth_loop(
    al_list(int64_t{0}),
    xa_sb_put(int64_t{0}, true, AlMap{}),
    blocks,
    blkidx,
    succs_m,
    valtbl,
    xa_sb_put(int64_t{0}, nullptr, AlMap{}),
    fn_name,
    errs
  );
  const auto rstack_m = al_head(dres);
  const auto e1 = al_tail(dres);
  const auto e2 = xa_air_v_check_unreach_regions(
    blocks,
    int64_t{0},
    nb,
    rstack_m,
    blkidx,
    succs_m,
    valtbl,
    fn_name,
    e1
  );
  if (al_is_null(check_arena_p)) {
    return al_cons(rstack_m, e2);
  } else {
    const auto ares = xa_air_v_arena_df_loop(
      al_list(int64_t{0}),
      xa_sb_put(int64_t{0}, true, AlMap{}),
      blocks,
      blkidx,
      rstack_m,
      xa_sb_put(int64_t{0}, AlMap{}, AlMap{}),
      xa_sb_put(int64_t{0}, AlMap{}, AlMap{}),
      ordered_vars
    );
    return al_cons(rstack_m, xa_air_v_arena_emit_blks(
      blocks,
      int64_t{0},
      nb,
      rstack_m,
      al_head(ares),
      al_tail(ares),
      ordered_vars,
      blkidx,
      fn_name,
      e2
    ));
  }
}

/// Builds the CFG and runs region verification with optional arena-kill checking.
[[nodiscard]] AlVal xa_air_v_check_regions_ext(auto fn, auto ordered_vars, auto check_arena_p, auto errs) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = xa_air_v_nblks(blocks);
  const auto blkidx = xa_air_fn_blkidx(fn);
  const auto cfg = xa_air_v_build_cfg_loop(
    blocks,
    int64_t{0},
    nb,
    blkidx,
    AlMap{},
    AlMap{},
    AlMap{},
    AlMap{},
    AlMap{}
  );
  return xa_air_v_check_regions_cfg(
    fn,
    ordered_vars,
    check_arena_p,
    al_nth(int64_t{1}, cfg),
    errs
  );
}

/// Runs full catch/arena region and arena-kill verification on a function.
[[nodiscard]] AlVal xa_air_v_check_regions(auto fn, auto ordered_vars, auto errs) {
  return xa_air_v_check_regions_ext(fn, ordered_vars, true, errs);
}

/// Tests whether any var operand in an argument list is present in a taint or tracking map.
[[nodiscard]] AlVal xa_air_v_args_any_in_map_p(auto args, auto m) {
  if (al_is_null(args)) {
    return nullptr;
  } else {
    const auto a = al_head(args);
    if (al_eq(xa_air_v_op_tag(a), al_sym("var")) && al_truthy(xa_sb_has_p(xa_air_v_op_arg1(a), m))) {
      return true;
    } else {
      return xa_air_v_args_any_in_map_p(al_tail(args), m);
    }
  }
}

/// Tests whether an instruction introduces or propagates a raw heap ptr (l.addr/l.alloc or tainted ptr input).
[[nodiscard]] AlVal xa_air_v_inst_defines_heap_ptr_p(auto inst, auto hptrs) {
  const auto dsts = xa_air_inst_dsts(inst);
  const auto opstr = al_str(xa_air_inst_op(inst));
  if (al_is_null(dsts)) {
    return nullptr;
  } else if (al_equal(opstr, "l.addr") || al_equal(opstr, "l.alloc") || al_equal(opstr, "l.alloc.fill")) {
    return true;
  } else if (al_truthy(xa_air_v_type_is_p(xa_air_v_dst_type(al_head(dsts)), "ptr"))) {
    return xa_air_v_args_any_in_map_p(xa_air_inst_args(inst), hptrs);
  } else {
    return nullptr;
  }
}

/// Scans a block's instructions to taint newly defined heap-derived ptr SSA values.
[[nodiscard]] AlVal xa_air_v_heap_ptr_insts(auto insts, auto i, auto n, auto m, auto changed) {
  if (i >= n) {
    return al_cons(m, changed);
  } else {
    const auto inst = xa_air_v_inst_at(insts, i);
    const auto dsts = xa_air_inst_dsts(inst);
    if (al_is_pair(dsts) && al_truthy(xa_air_v_inst_defines_heap_ptr_p(inst, m))) {
      const auto dnm = xa_air_v_dst_name(al_head(dsts));
      if (!(al_truthy(xa_sb_has_p(dnm, m)))) {
        return xa_air_v_heap_ptr_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          xa_sb_put(dnm, true, m),
          true
        );
      } else {
        return xa_air_v_heap_ptr_insts(insts, al_fx_add(i, int64_t{1}), n, m, changed);
      }
    } else {
      return xa_air_v_heap_ptr_insts(insts, al_fx_add(i, int64_t{1}), n, m, changed);
    }
  }
}

/// Propagates heap-pointer taint from CFG edge arguments into successor block parameters.
[[nodiscard]] AlVal xa_air_v_heap_ptr_edge_params(auto arg_ops, auto params, auto hptrs, auto changed) {
  if (al_is_null(arg_ops) || al_is_null(params)) {
    return al_cons(hptrs, changed);
  } else {
    const auto aop = al_head(arg_ops);
    const auto pname = xa_air_v_param_name(al_head(params));
    if (al_eq(xa_air_v_op_tag(aop), al_sym("var")) &&
      al_truthy(xa_sb_has_p(xa_air_v_op_arg1(aop), hptrs)) &&
      (!(al_truthy(xa_sb_has_p(pname, hptrs))))) {
      return xa_air_v_heap_ptr_edge_params(
        al_tail(arg_ops),
        al_tail(params),
        xa_sb_put(pname, true, hptrs),
        true
      );
    } else {
      return xa_air_v_heap_ptr_edge_params(al_tail(arg_ops), al_tail(params), hptrs, changed);
    }
  }
}

/// Propagates heap-pointer taint along all outgoing CFG edges of a block.
[[nodiscard]] AlVal xa_air_v_heap_ptr_prop_edges(auto edges, auto blocks, auto hptrs, auto changed) {
  if (al_is_null(edges)) {
    return al_cons(hptrs, changed);
  } else {
    const auto ed = al_head(edges);
    const auto tb = al_head(ed);
    const auto tparams = xa_air_blk_params(xa_air_v_blk_at(blocks, tb));
    const auto res = xa_air_v_heap_ptr_edge_params(al_nth(int64_t{1}, ed), tparams, hptrs, changed);
    return xa_air_v_heap_ptr_prop_edges(al_tail(edges), blocks, al_head(res), al_tail(res));
  }
}

/// Iterates heap-pointer taint propagation over all blocks and edges until fixpoint.
[[nodiscard]] AlVal xa_air_v_heap_ptr_fixpoint(auto blocks, auto b, auto nb, auto edges_m, auto hptrs, auto changed) {
  if (b >= nb) {
    if (al_is_null(changed)) {
      return hptrs;
    } else {
      return xa_air_v_heap_ptr_fixpoint(blocks, int64_t{0}, nb, edges_m, hptrs, nullptr);
    }
  } else {
    const auto blk = xa_air_v_blk_at(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto r1 = xa_air_v_heap_ptr_insts(insts, int64_t{0}, xa_air_v_ninsts(insts), hptrs, changed);
    const auto edges = xa_sb_get_val(b, edges_m);
    const auto r2 = xa_air_v_heap_ptr_prop_edges(edges, blocks, al_head(r1), al_tail(r1));
    return xa_air_v_heap_ptr_fixpoint(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      edges_m,
      al_head(r2),
      al_tail(r2)
    );
  }
}

/// Computes the set of all SSA ptr values that may point into the GC-managed heap.
[[nodiscard]] AlVal xa_air_v_compute_heap_ptrs(auto blocks, auto edges_m) {
  return xa_air_v_heap_ptr_fixpoint(
    blocks,
    int64_t{0},
    xa_air_v_nblks(blocks),
    edges_m,
    AlMap{},
    nullptr
  );
}

/// Lists low-level store/atomic opcodes that bypass the GC write barrier and require a young base for val stores.
[[nodiscard]] AlVal xa_air_v_wb_op_p(auto opstr) {
  return (al_equal(opstr, "l.store") ||
    al_equal(opstr, "l.store.vol") ||
    al_equal(opstr, "l.storex") ||
    al_equal(opstr, "l.store.rel") ||
    al_equal(opstr, "l.store.sc") ||
    al_equal(opstr, "l.cas") ||
    al_equal(opstr, "l.xchg") ||
    al_equal(opstr, "v.store"));
}

/// Extracts the stored value operand(s) from a barrier-less store, l.xchg, or l.cas instruction.
[[nodiscard]] AlVal xa_air_v_wb_val_ops(auto opstr, auto args) {
  const auto has_ty = (al_is_pair(args) && al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-type")));
  const auto rem = al_if(al_truthy(has_ty), [&]() { return al_tail(args); }, [&]() { return args; });
  if (al_equal(opstr, "l.store") ||
    al_equal(opstr, "l.store.vol") ||
    al_equal(opstr, "l.store.rel") ||
    al_equal(opstr, "l.store.sc") ||
    al_equal(opstr, "l.xchg")) {
    if (al_is_pair(rem) && al_is_pair(al_tail(al_tail(rem)))) {
      return al_list(al_nth(int64_t{2}, rem));
    } else {
      return nullptr;
    }
  } else if (al_equal(opstr, "l.cas")) {
    if (al_is_pair(rem) && al_is_pair(al_tail(al_tail(al_tail(rem))))) {
      return al_list(al_nth(int64_t{2}, rem), al_nth(int64_t{3}, rem));
    } else {
      return nullptr;
    }
  } else if (al_equal(opstr, "l.storex") || al_equal(opstr, "v.store")) {
    if (al_is_pair(rem)) {
      return al_list(al_head(al_reverse(rem)));
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Tests whether any operand in a list has GC-managed val type.
[[nodiscard]] AlVal xa_air_v_any_op_is_val_p(auto ops, auto valtbl) {
  if (al_is_null(ops)) {
    return nullptr;
  } else if (al_truthy(xa_air_v_type_is_p(xa_air_v_op_type(al_head(ops), valtbl), "val"))) {
    return true;
  } else {
    return xa_air_v_any_op_is_val_p(al_tail(ops), valtbl);
  }
}

/// Rejects barrier-less val stores into a val or heap-ptr base not provably young (requiring l.store.wb).
[[nodiscard]] AlVal xa_air_v_check_wb_inst(auto inst, auto valtbl, auto hptrs, auto yset, auto emit_p, auto fn_name, auto blk_name, auto errs) {
  if (al_is_null(emit_p)) {
    return errs;
  } else {
    const auto opstr = al_str(xa_air_inst_op(inst));
    if (al_is_null(xa_air_v_wb_op_p(opstr))) {
      return errs;
    } else {
      const auto args = xa_air_inst_args(inst);
      const auto has_ty = (al_is_pair(args) && al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-type")));
      const auto mty = al_if(al_truthy(has_ty), [&]() { return xa_air_v_op_arg1(al_head(args)); }, [&]() { return nullptr; });
      const auto rem = al_if(al_truthy(has_ty), [&]() { return al_tail(args); }, [&]() { return args; });
      const auto base_op = al_if(al_is_pair(rem), [&]() { return al_head(rem); }, [&]() { return nullptr; });
      const auto val_ops = xa_air_v_wb_val_ops(opstr, args);
      const auto is_val_store = al_or(
        xa_air_v_type_is_p(mty, "val"),
        [&]() -> AlVal {
          return xa_air_v_any_op_is_val_p(val_ops, valtbl);
        }
      );
      if (al_is_null(is_val_store) || (!(al_eq(xa_air_v_op_tag(base_op), al_sym("var"))))) {
        return errs;
      } else {
        const auto bname = xa_air_v_op_arg1(base_op);
        const auto bty = xa_air_v_val_type(bname, valtbl);
        const auto needs_young = al_or(xa_air_v_type_is_p(bty, "val"), [&]() -> AlVal { return xa_sb_has_p(bname, hptrs); });
        if (al_truthy(needs_young) && (!(al_truthy(xa_sb_has_p(bname, yset))))) {
          return xa_air_v_push_err(
            errs,
            fn_name,
            blk_name,
            xa_air_inst_src(inst),
            xa_cat4(
              "Plain ",
              opstr,
              " of val into non-young base ",
              al_cat(al_str(bname), " (requires l.store.wb)")
            )
          );
        } else {
          return errs;
        }
      }
    }
  }
}

/// Tests whether an h.refine operand list attempts to assert the young fact.
[[nodiscard]] AlVal xa_air_v_args_have_young_fact_p(auto args) {
  if (al_is_null(args)) {
    return nullptr;
  } else {
    const auto a = al_head(args);
    if (al_eq(xa_air_v_op_tag(a), al_sym("imm-fact")) &&
      al_equal(al_str(xa_air_v_op_arg1(a)), "young")) {
      return true;
    } else {
      return xa_air_v_args_have_young_fact_p(al_tail(args));
    }
  }
}

/// Rejects destinations carrying a young fact not backed by the verifier's recomputed young set.
[[nodiscard]] AlVal xa_air_v_check_young_dsts(auto dsts, auto opstr, auto args, auto valtbl, auto inst_facts, auto yset, auto emit_p, auto fn_name, auto blk_name, auto src, auto errs) {
  if (al_is_null(emit_p) || al_is_null(dsts)) {
    return errs;
  } else {
    const auto dname = xa_air_v_dst_name(al_head(dsts));
    const auto vfacts = xa_air_v_val_facts(dname, valtbl);
    const auto has_y = al_or(
      xa_air_v_has_fact_p(vfacts, "young"),
      [&]() -> AlVal {
        return al_or(
          xa_air_v_has_fact_p(inst_facts, "young"),
          [&]() -> AlVal {
            return al_and(
              al_equal(opstr, "h.refine"),
              [&]() -> AlVal {
                return xa_air_v_args_have_young_fact_p(args);
              }
            );
          }
        );
      }
    );
    if (al_truthy(has_y) && (!(al_truthy(xa_sb_has_p(dname, yset))))) {
      return xa_air_v_check_young_dsts(
        al_tail(dsts),
        opstr,
        args,
        valtbl,
        inst_facts,
        yset,
        emit_p,
        fn_name,
        blk_name,
        src,
        xa_air_v_push_err(
          errs,
          fn_name,
          blk_name,
          src,
          al_cat("Value ", al_cat(al_str(dname), " carries young fact but is not provably young"))
        )
      );
    } else {
      return xa_air_v_check_young_dsts(
        al_tail(dsts),
        opstr,
        args,
        valtbl,
        inst_facts,
        yset,
        emit_p,
        fn_name,
        blk_name,
        src,
        errs
      );
    }
  }
}

/// Recomputes provably young values through a block, killing at safepoints/arenas and birthing on small l.alloc.
[[nodiscard]] AlVal xa_air_v_step_young_insts(auto insts, auto i, auto n, auto yset, auto valtbl, auto hptrs, auto fn_map, auto priv_p, auto emit_p, auto fn_name, auto blk_name, auto errs) {
  if (i >= n) {
    return al_cons(yset, errs);
  } else {
    const auto inst = xa_air_v_inst_at(insts, i);
    const auto op = xa_air_inst_op(inst);
    const auto opstr = al_str(op);
    const auto args = xa_air_inst_args(inst);
    const auto dsts = xa_air_inst_dsts(inst);
    const auto ifacts = xa_air_inst_facts(inst);
    const auto src = xa_air_inst_src(inst);
    const auto flags = xa_air_v_op_flags(xa_air_op_info(op));
    const auto e1 = al_if(al_truthy(priv_p), [&]() { return errs; }, [&]() { return xa_air_v_check_wb_inst(inst, valtbl, hptrs, yset, emit_p, fn_name, blk_name, errs); });
    const auto kills_y = al_or(
      xa_air_v_safepoint_op_p(inst, opstr, flags, fn_map, priv_p),
      [&]() -> AlVal {
        return ((!((flags & int64_t{96}) == int64_t{0})) ||
          al_equal(opstr, "h.arena.enter") ||
          al_equal(opstr, "h.arena.exit"));
      }
    );
    const auto y1 = al_if(al_truthy(kills_y), [&]() { return AlMap{}; }, [&]() { return yset; });
    const auto y2 = [&]() -> AlVal {
      if (al_equal(opstr, "l.alloc") || al_equal(opstr, "l.alloc.fill")) {
        if (al_is_pair(dsts) &&
          al_is_pair(args) &&
          al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-i"))) {
          const auto sz = xa_air_v_op_arg1(al_head(args));
          if ((sz > int64_t{0}) && (sz <= xa_air_young_max()) && (al_mod(sz, int64_t{8}) == int64_t{0})) {
            return xa_sb_put(xa_air_v_dst_name(al_head(dsts)), true, y1);
          } else {
            return y1;
          }
        } else {
          return y1;
        }
      } else if (al_equal(opstr, "l.tag")) {
        if (al_is_pair(dsts) &&
          al_is_pair(args) &&
          al_eq(xa_air_v_op_tag(al_head(args)), al_sym("var")) &&
          al_truthy(xa_sb_has_p(xa_air_v_op_arg1(al_head(args)), y1))) {
          return xa_sb_put(xa_air_v_dst_name(al_head(dsts)), true, y1);
        } else {
          return y1;
        }
      } else {
        return xa_air_v_set_del_dsts(dsts, y1);
      }
    }();
    const auto e2 = xa_air_v_check_young_dsts(
      dsts,
      opstr,
      args,
      valtbl,
      ifacts,
      y2,
      emit_p,
      fn_name,
      blk_name,
      src,
      e1
    );
    return xa_air_v_step_young_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      y2,
      valtbl,
      hptrs,
      fn_map,
      priv_p,
      emit_p,
      fn_name,
      blk_name,
      e2
    );
  }
}

/// Propagates provably young membership from CFG edge arguments to successor block parameters.
[[nodiscard]] AlVal xa_air_v_young_edge_params(auto arg_ops, auto params, auto yout, auto m) {
  if (al_is_null(arg_ops) || al_is_null(params)) {
    return m;
  } else {
    const auto aop = al_head(arg_ops);
    const auto pname = xa_air_v_param_name(al_head(params));
    if (al_eq(xa_air_v_op_tag(aop), al_sym("var")) &&
      al_truthy(xa_sb_has_p(xa_air_v_op_arg1(aop), yout))) {
      return xa_air_v_young_edge_params(
        al_tail(arg_ops),
        al_tail(params),
        yout,
        xa_sb_put(pname, true, m)
      );
    } else {
      return xa_air_v_young_edge_params(al_tail(arg_ops), al_tail(params), yout, m);
    }
  }
}

/// Computes the must-be-young set at block entry by intersecting incoming edges (emptying on handler edges).
[[nodiscard]] AlVal xa_air_v_young_meet_in(auto in_edges, auto bparams, auto yout_m, auto ordered_vars, auto acc, auto has_any) {
  if (al_is_null(in_edges)) {
    if (al_truthy(has_any)) {
      return acc;
    } else {
      return AlMap{};
    }
  } else {
    const auto ed = al_head(in_edges);
    const auto pred = al_head(ed);
    const auto arg_ops = al_nth(int64_t{1}, ed);
    const auto handler_p = al_nth(int64_t{2}, ed);
    const auto ph = xa_sb_get(pred, yout_m);
    if (al_is_null(ph)) {
      return xa_air_v_young_meet_in(al_tail(in_edges), bparams, yout_m, ordered_vars, acc, has_any);
    } else if (al_truthy(handler_p)) {
      return AlMap{};
    } else {
      const auto py = al_tail(ph);
      const auto clean_py = xa_air_v_set_del_params(bparams, py);
      const auto edge_y = xa_air_v_young_edge_params(arg_ops, bparams, py, clean_py);
      if (al_is_null(has_any)) {
        return xa_air_v_young_meet_in(al_tail(in_edges), bparams, yout_m, ordered_vars, edge_y, true);
      } else {
        return xa_air_v_young_meet_in(
          al_tail(in_edges),
          bparams,
          yout_m,
          ordered_vars,
          xa_air_v_set_inter(acc, edge_y, ordered_vars),
          true
        );
      }
    }
  }
}

/// Tests whether a block's instruction sequence contains any non-tail call instruction.
[[nodiscard]] AlVal xa_air_v_blk_has_catch_call_p(auto insts, auto i, auto n) {
  if (i >= n) {
    return nullptr;
  } else {
    const auto opstr = al_str(xa_air_inst_op(xa_air_v_inst_at(insts, i)));
    if (al_truthy(xa_air_v_any_call_op_p(opstr))) {
      return true;
    } else {
      return xa_air_v_blk_has_catch_call_p(insts, al_fx_add(i, int64_t{1}), n);
    }
  }
}

/// Forward must-analysis worklist computing provably young entry and exit sets across reachable blocks.
[[nodiscard]] AlVal xa_air_v_young_df_loop(auto wl, auto in_wl, auto blocks, auto succs_m, auto in_edges_m, auto yin_m, auto yout_m, auto valtbl, auto hptrs, auto fn_map, auto priv_p, auto ordered_vars) {
  if (al_is_null(wl)) {
    return al_cons(yin_m, yout_m);
  } else {
    const auto b = al_head(wl);
    const auto rem_wl = al_tail(wl);
    const auto rem_iwl = xa_air_v_set_del(b, in_wl);
    const auto blk = xa_air_v_blk_at(blocks, b);
    const auto bparams = xa_air_blk_params(blk);
    const auto new_yin = [&]() -> AlVal {
      if (b == int64_t{0}) {
        return AlMap{};
      } else {
        const auto ies = xa_sb_get_val(b, in_edges_m);
        return xa_air_v_young_meet_in(ies, bparams, yout_m, ordered_vars, nullptr, nullptr);
      }
    }();
    const auto old_yin_h = xa_sb_get(b, yin_m);
    const auto old_yout_h = xa_sb_get(b, yout_m);
    const auto need_run = (al_is_null(old_yout_h) ||
      al_is_null(old_yin_h) ||
      (!(al_truthy(xa_air_v_set_eq_p(al_tail(old_yin_h), new_yin, ordered_vars)))));
    if (al_is_null(need_run)) {
      return xa_air_v_young_df_loop(
        rem_wl,
        rem_iwl,
        blocks,
        succs_m,
        in_edges_m,
        yin_m,
        yout_m,
        valtbl,
        hptrs,
        fn_map,
        priv_p,
        ordered_vars
      );
    } else {
      const auto insts = xa_air_blk_insts(blk);
      const auto sres = xa_air_v_step_young_insts(
        insts,
        int64_t{0},
        xa_air_v_ninsts(insts),
        new_yin,
        valtbl,
        hptrs,
        fn_map,
        priv_p,
        nullptr,
        nullptr,
        nullptr,
        nullptr
      );
      const auto new_yout = al_head(sres);
      const auto succs = xa_sb_get_val(b, succs_m);
      const auto wp = [&]() -> AlVal {
        if (al_is_null(old_yout_h) ||
          (!(al_truthy(xa_air_v_set_eq_p(al_tail(old_yout_h), new_yout, ordered_vars))))) {
          return xa_air_v_wl_push_list(succs, rem_wl, rem_iwl);
        } else {
          return al_cons(rem_wl, rem_iwl);
        }
      }();
      return xa_air_v_young_df_loop(
        al_head(wp),
        al_tail(wp),
        blocks,
        succs_m,
        in_edges_m,
        xa_sb_put(b, new_yin, yin_m),
        xa_sb_put(b, new_yout, yout_m),
        valtbl,
        hptrs,
        fn_map,
        priv_p,
        ordered_vars
      );
    }
  }
}

/// Rejects block parameters carrying a young fact that does not hold on all incoming paths.
[[nodiscard]] AlVal xa_air_v_check_young_blk_params(auto params, auto yin, auto valtbl, auto fn_name, auto blk_name, auto errs) {
  if (al_is_null(params)) {
    return errs;
  } else {
    const auto p = al_head(params);
    const auto nm = xa_air_v_param_name(p);
    const auto pfacts = xa_air_v_param_facts(p);
    const auto vfacts = xa_air_v_val_facts(nm, valtbl);
    const auto has_y = al_or(
      xa_air_v_has_fact_p(pfacts, "young"),
      [&]() -> AlVal {
        return xa_air_v_has_fact_p(vfacts, "young");
      }
    );
    if (al_truthy(has_y) && (!(al_truthy(xa_sb_has_p(nm, yin))))) {
      return xa_air_v_check_young_blk_params(
        al_tail(params),
        yin,
        valtbl,
        fn_name,
        blk_name,
        xa_air_v_push_err(
          errs,
          fn_name,
          blk_name,
          nullptr,
          al_cat("Parameter ", al_cat(al_str(nm), " carries young fact but is not provably young on all paths"))
        )
      );
    } else {
      return xa_air_v_check_young_blk_params(al_tail(params), yin, valtbl, fn_name, blk_name, errs);
    }
  }
}

/// Emits young-fact and write-barrier violations across all blocks using converged young entry sets.
[[nodiscard]] AlVal xa_air_v_young_emit_blks(auto blocks, auto b, auto nb, auto rpo_num, auto yin_m, auto valtbl, auto hptrs, auto fn_map, auto priv_p, auto fn_name, auto errs) {
  if (b >= nb) {
    return errs;
  } else {
    const auto blk = xa_air_v_blk_at(blocks, b);
    const auto bname = xa_air_blk_name(blk);
    const auto yin = [&]() -> AlVal {
      if (!(al_truthy(xa_sb_has_p(b, rpo_num)))) {
        return AlMap{};
      } else {
        const auto h = xa_sb_get(b, yin_m);
        if (al_is_null(h)) {
          return AlMap{};
        } else {
          return al_tail(h);
        }
      }
    }();
    const auto e1 = xa_air_v_check_young_blk_params(
      xa_air_blk_params(blk),
      yin,
      valtbl,
      fn_name,
      bname,
      errs
    );
    const auto insts = xa_air_blk_insts(blk);
    const auto sres = xa_air_v_step_young_insts(
      insts,
      int64_t{0},
      xa_air_v_ninsts(insts),
      yin,
      valtbl,
      hptrs,
      fn_map,
      priv_p,
      true,
      fn_name,
      bname,
      e1
    );
    return xa_air_v_young_emit_blks(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      rpo_num,
      yin_m,
      valtbl,
      hptrs,
      fn_map,
      priv_p,
      fn_name,
      al_tail(sres)
    );
  }
}

/// Runs the young recomputation dataflow pass and checks young facts and write-barrier invariants.
[[nodiscard]] AlVal xa_air_v_check_young_and_wb(auto fn, auto rpo, auto rpo_num, auto succs_m, auto in_edges_m, auto hptrs, auto fn_map, auto priv_p, auto ordered_vars, auto errs) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = xa_air_v_nblks(blocks);
  const auto valtbl = xa_air_fn_valtbl(fn);
  const auto fn_name = xa_air_fn_name(fn);
  const auto winit = xa_air_v_wl_init_loop(rpo, nullptr, AlMap{});
  const auto dfres = xa_air_v_young_df_loop(
    al_head(winit),
    al_tail(winit),
    blocks,
    succs_m,
    in_edges_m,
    AlMap{},
    AlMap{},
    valtbl,
    hptrs,
    fn_map,
    priv_p,
    ordered_vars
  );
  return xa_air_v_young_emit_blks(
    blocks,
    int64_t{0},
    nb,
    rpo_num,
    al_head(dfres),
    valtbl,
    hptrs,
    fn_map,
    priv_p,
    fn_name,
    errs
  );
}

/// Reports Rule P1 violations when an instruction or terminator reads a raw ptr poisoned by a safepoint.
[[nodiscard]] AlVal xa_air_v_check_p1_vars(auto vars, auto poisoned, auto emit_p, auto fn_name, auto blk_name, auto src, auto errs) {
  if (al_is_null(emit_p) || al_is_null(vars)) {
    return errs;
  } else {
    const auto vn = al_head(vars);
    if (!(al_truthy(xa_sb_has_p(vn, poisoned)))) {
      return xa_air_v_check_p1_vars(al_tail(vars), poisoned, emit_p, fn_name, blk_name, src, errs);
    } else {
      return xa_air_v_check_p1_vars(
        al_tail(vars),
        poisoned,
        emit_p,
        fn_name,
        blk_name,
        src,
        xa_air_v_push_err(
          errs,
          fn_name,
          blk_name,
          src,
          al_cat("Rule P1 violation: ptr ", al_cat(al_str(vn), " used after a safepoint"))
        )
      );
    }
  }
}

/// Reports Rule P1 violations when a live heap ptr is passed to a safepointing external or closure call.
[[nodiscard]] AlVal xa_air_v_check_p1_call_ptrs(auto vars, auto defd, auto emit_p, auto opstr, auto fn_name, auto blk_name, auto src, auto errs) {
  if (al_is_null(emit_p) || al_is_null(vars)) {
    return errs;
  } else {
    const auto vn = al_head(vars);
    if (!(al_truthy(xa_sb_has_p(vn, defd)))) {
      return xa_air_v_check_p1_call_ptrs(
        al_tail(vars),
        defd,
        emit_p,
        opstr,
        fn_name,
        blk_name,
        src,
        errs
      );
    } else {
      return xa_air_v_check_p1_call_ptrs(
        al_tail(vars),
        defd,
        emit_p,
        opstr,
        fn_name,
        blk_name,
        src,
        xa_air_v_push_err(
          errs,
          fn_name,
          blk_name,
          src,
          xa_cat4(
            "Rule P1 violation: live heap ptr ",
            al_str(vn),
            " passed to safepointing ",
            opstr
          )
        )
      );
    }
  }
}

/// Marks all currently live ptr variables in defd as poisoned upon crossing a GC safepoint.
[[nodiscard]] AlVal xa_air_v_poison_all(auto keys, auto defd, auto poisoned) {
  if (al_is_null(keys)) {
    return poisoned;
  } else {
    const auto k = al_head(keys);
    if (!(al_truthy(xa_sb_has_p(k, defd)))) {
      return xa_air_v_poison_all(al_tail(keys), defd, poisoned);
    } else {
      return xa_air_v_poison_all(al_tail(keys), defd, xa_sb_put(k, true, poisoned));
    }
  }
}

/// Records newly defined ptr-typed instruction destinations into the live defd set.
[[nodiscard]] AlVal xa_air_v_add_ptr_dsts(auto dsts, auto defd) {
  if (al_is_null(dsts)) {
    return defd;
  } else {
    const auto d = al_head(dsts);
    const auto nd = al_if(al_truthy(xa_air_v_type_is_p(xa_air_v_dst_type(d), "ptr")), [&]() { return xa_sb_put(xa_air_v_dst_name(d), true, defd); }, [&]() { return defd; });
    return xa_air_v_add_ptr_dsts(al_tail(dsts), nd);
  }
}

/// Propagates safepoint poisoning to ptr destinations derived from already-poisoned operands.
[[nodiscard]] AlVal xa_air_v_poison_ptr_dsts(auto dsts, auto poisoned) {
  if (al_is_null(dsts)) {
    return poisoned;
  } else {
    const auto d = al_head(dsts);
    const auto np = al_if(al_truthy(xa_air_v_type_is_p(xa_air_v_dst_type(d), "ptr")), [&]() { return xa_sb_put(xa_air_v_dst_name(d), true, poisoned); }, [&]() { return poisoned; });
    return xa_air_v_poison_ptr_dsts(al_tail(dsts), np);
  }
}

/// Rule P1 pseudo-root standing for every memory word that may hold a stored raw ptr: a safepoint poisons it like a
/// live SSA ptr, and a ptr reloaded from memory afterwards inherits that poison ("(mem)" is never an AIR SSA name).
[[nodiscard]] AlVal xa_air_v_p1_mem_key() {
  return "(mem)";
}

/// True when a store or atomic writes a live SSA ptr (a member of `defd`) into memory.
[[nodiscard]] AlVal xa_air_v_p1_stores_ptr_p(auto opstr, auto args, auto defd) {
  return al_and(
    xa_air_v_ptr_mem_store_op_p(opstr),
    [&]() -> AlVal {
      return [&]() -> AlVal {
        const auto v = xa_air_v_last_arg(args);
        return al_and(
          al_eq(xa_air_v_op_tag(v), al_sym("var")),
          [&]() -> AlVal {
            return xa_sb_has_p(xa_air_v_op_arg1(v), defd);
          }
        );
      }();
    }
  );
}

/// Abstractly executes Rule P1 across a block, poisoning raw ptrs at safepoints and snapshotting catch edges.
[[nodiscard]] AlVal xa_air_v_step_p1_insts(auto insts, auto i, auto n, auto rstk, auto defd, auto poisoned, auto fn_map, auto priv_p, auto ordered_vars, auto blkidx, auto emit_p, auto fn_name, auto blk_name, auto errs, auto handler_states) {
  if (i >= n) {
    return al_list(rstk, defd, poisoned, errs, handler_states);
  } else {
    const auto inst = xa_air_v_inst_at(insts, i);
    const auto op = xa_air_inst_op(inst);
    const auto opstr = al_str(op);
    const auto args = xa_air_inst_args(inst);
    const auto dsts = xa_air_inst_dsts(inst);
    const auto src = xa_air_inst_src(inst);
    const auto flags = xa_air_v_op_flags(xa_air_op_info(op));
    const auto ivars = xa_air_v_inst_vars(inst);
    const auto e1 = xa_air_v_check_p1_vars(ivars, poisoned, emit_p, fn_name, blk_name, src, errs);
    const auto sp_p = xa_air_v_is_safepoint_p(inst, fn_map, priv_p);
    const auto is_call = xa_air_v_any_call_op_p(opstr);
    const auto callee_known = al_and(
      (al_equal(opstr, "call") || al_equal(opstr, "call.u")),
      [&]() -> AlVal {
        return [&]() -> AlVal {
          const auto cn = xa_air_v_callee_name(args);
          return al_and((!al_is_null(cn)), [&]() -> AlVal { return xa_sb_has_p(cn, fn_map); });
        }();
      }
    );
    const auto e2 = al_if((al_truthy(sp_p) && al_truthy(is_call) && al_is_null(callee_known)), [&]() { return xa_air_v_check_p1_call_ptrs(ivars, defd, emit_p, opstr, fn_name, blk_name, src, e1); }, [&]() { return e1; });
    const auto p1 = [&]() -> AlVal {
      if (al_truthy(sp_p)) {
        if (al_is_null(defd) || (al_len(defd) == int64_t{0})) {
          return poisoned;
        } else {
          return xa_air_v_poison_all(al_map_keys(defd), defd, poisoned);
        }
      } else {
        return poisoned;
      }
    }();
    const auto p2 = xa_air_v_set_del_dsts(dsts, p1);
    const auto defd_base = al_if(al_truthy(sp_p), [&]() { return AlMap{}; }, [&]() { return defd; });
    const auto d0 = xa_air_v_add_ptr_dsts(dsts, defd_base);
    const auto d1 = al_if(al_truthy(xa_air_v_p1_stores_ptr_p(opstr, args, defd)), [&]() { return xa_sb_put(xa_air_v_p1_mem_key(), true, d0); }, [&]() { return d0; });
    const auto p3 = [&]() -> AlVal {
      if (al_truthy(xa_air_v_args_any_in_map_p(args, poisoned)) ||
        (al_truthy(xa_air_v_ptr_mem_load_op_p(opstr)) &&
          al_truthy(xa_sb_has_p(xa_air_v_p1_mem_key(), poisoned)))) {
        return xa_air_v_poison_ptr_dsts(dsts, p2);
      } else {
        return p2;
      }
    }();
    const auto cf = xa_air_v_stack_catch_frame(rstk);
    const auto is_ce = ((!((flags & int64_t{128}) == int64_t{0})) || al_equal(opstr, "h.catch.enter"));
    const auto need_hs = al_or(
      is_ce,
      [&]() -> AlVal {
        return al_and(
          (!al_is_null(cf)),
          [&]() -> AlVal {
            return al_and((!(al_is_null(al_nth(int64_t{1}, cf)))), [&]() -> AlVal { return is_call; });
          }
        );
      }
    );
    const auto p3_catch = [&]() -> AlVal {
      if (al_truthy(need_hs)) {
        if (al_is_null(d1) || (al_len(d1) == int64_t{0})) {
          return p3;
        } else {
          return xa_air_v_poison_all(al_map_keys(d1), d1, p3);
        }
      } else {
        return p3;
      }
    }();
    const auto hs1 = [&]() -> AlVal {
      if ((!al_is_null(cf)) && (!(al_is_null(al_nth(int64_t{1}, cf)))) && al_truthy(is_call)) {
        const auto hid = al_nth(int64_t{1}, cf);
        return al_cons(al_list(al_list(al_list(hid, nullptr, true)), d1, p3_catch), handler_states);
      } else {
        return handler_states;
      }
    }();
    if (al_truthy(is_ce)) {
      const auto hes = xa_air_v_inst_handler_edges_args(args, blkidx, nullptr);
      const auto hid = al_if(al_is_pair(hes), [&]() { return al_head(al_head(hes)); }, [&]() { return nullptr; });
      const auto hs2 = al_cons(al_list(hes, d1, p3_catch), hs1);
      const auto nr = al_cons(al_list(al_sym("catch"), hid, int64_t{0}, int64_t{0}), rstk);
      return xa_air_v_step_p1_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        nr,
        d1,
        p3,
        fn_map,
        priv_p,
        ordered_vars,
        blkidx,
        emit_p,
        fn_name,
        blk_name,
        e2,
        hs2
      );
    } else if ((!((flags & int64_t{256}) == int64_t{0})) || al_equal(opstr, "h.catch.exit")) {
      const auto nr = [&]() -> AlVal {
        if (al_is_pair(rstk) &&
          al_is_pair(al_head(rstk)) &&
          al_eq(al_head(al_head(rstk)), al_sym("catch"))) {
          return al_tail(rstk);
        } else {
          return rstk;
        }
      }();
      return xa_air_v_step_p1_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        nr,
        d1,
        p3,
        fn_map,
        priv_p,
        ordered_vars,
        blkidx,
        emit_p,
        fn_name,
        blk_name,
        e2,
        hs1
      );
    } else if ((!((flags & int64_t{32}) == int64_t{0})) || al_equal(opstr, "h.arena.enter")) {
      return xa_air_v_step_p1_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        al_cons(al_sym("arena"), rstk),
        d1,
        p3,
        fn_map,
        priv_p,
        ordered_vars,
        blkidx,
        emit_p,
        fn_name,
        blk_name,
        e2,
        hs1
      );
    } else if ((!((flags & int64_t{64}) == int64_t{0})) || al_equal(opstr, "h.arena.exit")) {
      const auto nr = al_if((al_is_pair(rstk) && al_eq(al_head(rstk), al_sym("arena"))), [&]() { return al_tail(rstk); }, [&]() { return rstk; });
      return xa_air_v_step_p1_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        nr,
        d1,
        p3,
        fn_map,
        priv_p,
        ordered_vars,
        blkidx,
        emit_p,
        fn_name,
        blk_name,
        e2,
        hs1
      );
    } else {
      return xa_air_v_step_p1_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        rstk,
        d1,
        p3,
        fn_map,
        priv_p,
        ordered_vars,
        blkidx,
        emit_p,
        fn_name,
        blk_name,
        e2,
        hs1
      );
    }
  }
}

/// Transfers live and poisoned ptr status from CFG edge arguments to successor block parameters.
[[nodiscard]] AlVal xa_air_v_p1_edge_params(auto arg_ops, auto params, auto dout, auto pout, auto dacc, auto pacc) {
  if (al_is_null(arg_ops) || al_is_null(params)) {
    return al_cons(dacc, pacc);
  } else {
    const auto aop = al_head(arg_ops);
    const auto pname = xa_air_v_param_name(al_head(params));
    if (al_eq(xa_air_v_op_tag(aop), al_sym("var"))) {
      const auto anm = xa_air_v_op_arg1(aop);
      const auto d2 = al_if((!(al_truthy(xa_sb_has_p(anm, dout)))), [&]() { return dacc; }, [&]() { return xa_sb_put(pname, true, dacc); });
      const auto p2 = al_if((!(al_truthy(xa_sb_has_p(anm, pout)))), [&]() { return pacc; }, [&]() { return xa_sb_put(pname, true, pacc); });
      return xa_air_v_p1_edge_params(al_tail(arg_ops), al_tail(params), dout, pout, d2, p2);
    } else {
      return xa_air_v_p1_edge_params(al_tail(arg_ops), al_tail(params), dout, pout, dacc, pacc);
    }
  }
}

/// Propagates Rule P1 defd and poisoned sets along outgoing CFG edges, enqueuing successors on growth.
[[nodiscard]] AlVal xa_air_v_p1_prop_edges(auto edges, auto dout, auto pout, auto blocks, auto din_m, auto pin_m, auto wl, auto in_wl, auto ordered_vars) {
  if (al_is_null(edges)) {
    return al_list(din_m, pin_m, wl, in_wl);
  } else {
    const auto ed = al_head(edges);
    const auto tb = al_head(ed);
    const auto arg_ops = al_nth(int64_t{1}, ed);
    const auto tblk = xa_air_v_blk_at(blocks, tb);
    const auto tparams = xa_air_blk_params(tblk);
    const auto dclean = xa_air_v_set_del_params(tparams, dout);
    const auto pclean = xa_air_v_set_del_params(tparams, pout);
    const auto ep = xa_air_v_p1_edge_params(arg_ops, tparams, dout, pout, dclean, pclean);
    const auto edge_d = al_head(ep);
    const auto edge_p = al_tail(ep);
    const auto old_dh = xa_sb_get(tb, din_m);
    const auto old_ph = xa_sb_get(tb, pin_m);
    const auto seen_p = (!al_is_null(old_dh));
    const auto new_d = al_if(al_is_null(seen_p), [&]() { return edge_d; }, [&]() { return xa_air_v_set_union(al_tail(old_dh), edge_d, ordered_vars); });
    const auto new_p = al_if(al_is_null(seen_p), [&]() { return edge_p; }, [&]() { return xa_air_v_set_union(al_tail(old_ph), edge_p, ordered_vars); });
    const auto changed = al_or(
      al_is_null(seen_p),
      [&]() -> AlVal {
        return al_or(
          xa_air_v_set_grew_p(al_tail(old_dh), new_d),
          [&]() -> AlVal {
            return xa_air_v_set_grew_p(al_tail(old_ph), new_p);
          }
        );
      }
    );
    const auto wp = al_if(al_truthy(changed), [&]() { return xa_air_v_wl_push(tb, wl, in_wl); }, [&]() { return al_cons(wl, in_wl); });
    return xa_air_v_p1_prop_edges(
      al_tail(edges),
      dout,
      pout,
      blocks,
      xa_sb_put(tb, new_d, din_m),
      xa_sb_put(tb, new_p, pin_m),
      al_head(wp),
      al_tail(wp),
      ordered_vars
    );
  }
}

/// Propagates mid-block catch/call Rule P1 states (with live ptrs poisoned) to handler targets.
[[nodiscard]] AlVal xa_air_v_p1_prop_handlers(auto hstates, auto blkidx, auto blocks, auto din_m, auto pin_m, auto wl, auto in_wl, auto ordered_vars) {
  if (al_is_null(hstates)) {
    return al_list(din_m, pin_m, wl, in_wl);
  } else {
    const auto hs = al_head(hstates);
    const auto raw = al_head(hs);
    const auto hedges = al_if((al_is_pair(raw) && al_is_pair(al_head(raw)) && al_is_int(al_head(al_head(raw)))), [&]() { return raw; }, [&]() { return xa_air_v_inst_handler_edges_args(raw, blkidx, nullptr); });
    const auto res = xa_air_v_p1_prop_edges(
      hedges,
      al_nth(int64_t{1}, hs),
      al_nth(int64_t{2}, hs),
      blocks,
      din_m,
      pin_m,
      wl,
      in_wl,
      ordered_vars
    );
    return xa_air_v_p1_prop_handlers(
      al_tail(hstates),
      blkidx,
      blocks,
      al_head(res),
      al_nth(int64_t{1}, res),
      al_nth(int64_t{2}, res),
      al_nth(int64_t{3}, res),
      ordered_vars
    );
  }
}

/// Forward fixpoint dataflow computing live and safepoint-poisoned ptr sets across reachable blocks.
[[nodiscard]] AlVal xa_air_v_p1_df_loop(auto wl, auto in_wl, auto blocks, auto blkidx, auto rstack_m, auto din_m, auto pin_m, auto fn_map, auto priv_p, auto ordered_vars) {
  if (al_is_null(wl)) {
    return al_cons(din_m, pin_m);
  } else {
    const auto b = al_head(wl);
    const auto rem_wl = al_tail(wl);
    const auto rem_iwl = xa_air_v_set_del(b, in_wl);
    const auto rh = xa_sb_get(b, rstack_m);
    const auto rstk = al_if(al_is_null(rh), [&]() { return nullptr; }, [&]() { return al_tail(rh); });
    const auto blk = xa_air_v_blk_at(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto di = [&]() -> AlVal {
      const auto h = xa_sb_get(b, din_m);
      if (al_is_null(h)) {
        return AlMap{};
      } else {
        return al_tail(h);
      }
    }();
    const auto pi = [&]() -> AlVal {
      const auto h = xa_sb_get(b, pin_m);
      if (al_is_null(h)) {
        return AlMap{};
      } else {
        return al_tail(h);
      }
    }();
    const auto sres = xa_air_v_step_p1_insts(
      insts,
      int64_t{0},
      xa_air_v_ninsts(insts),
      rstk,
      di,
      pi,
      fn_map,
      priv_p,
      ordered_vars,
      blkidx,
      nullptr,
      nullptr,
      nullptr,
      nullptr,
      nullptr
    );
    const auto orstk = al_head(sres);
    const auto dout = al_nth(int64_t{1}, sres);
    const auto pout = al_nth(int64_t{2}, sres);
    const auto hstates0 = al_nth(int64_t{4}, sres);
    const auto term = xa_air_blk_term(blk);
    const auto cf = xa_air_v_stack_catch_frame(orstk);
    const auto hstates = [&]() -> AlVal {
      if ((!al_is_null(term)) &&
        (!al_is_null(cf)) &&
        (!(al_is_null(al_nth(int64_t{1}, cf)))) &&
        al_equal(al_str(xa_air_term_op(term)), "h.catch-ret")) {
        const auto dkeys = al_if((al_is_null(dout) || (al_len(dout) == int64_t{0})), [&]() { return nullptr; }, [&]() { return al_map_keys(dout); });
        return al_cons(al_list(
          al_list(al_list(al_nth(int64_t{1}, cf), nullptr, true)),
          dout,
          xa_air_v_poison_all(dkeys, dout, pout)
        ), hstates0);
      } else {
        return hstates0;
      }
    }();
    const auto tedges = al_if(al_is_null(term), [&]() { return nullptr; }, [&]() { return xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, nullptr); });
    const auto r1 = xa_air_v_p1_prop_edges(
      tedges,
      dout,
      pout,
      blocks,
      din_m,
      pin_m,
      rem_wl,
      rem_iwl,
      ordered_vars
    );
    const auto r2 = xa_air_v_p1_prop_handlers(
      hstates,
      blkidx,
      blocks,
      al_head(r1),
      al_nth(int64_t{1}, r1),
      al_nth(int64_t{2}, r1),
      al_nth(int64_t{3}, r1),
      ordered_vars
    );
    return xa_air_v_p1_df_loop(
      al_nth(int64_t{2}, r2),
      al_nth(int64_t{3}, r2),
      blocks,
      blkidx,
      rstack_m,
      al_head(r2),
      al_nth(int64_t{1}, r2),
      fn_map,
      priv_p,
      ordered_vars
    );
  }
}

/// Determines whether a tailcall terminator may trigger GC, honoring callee effects and privileged nogc.
[[nodiscard]] AlVal xa_air_v_tailcall_safepoint_p(auto term, auto fn_map, auto priv_p) {
  const auto opstr = al_str(xa_air_term_op(term));
  const auto args = xa_air_term_args(term);
  const auto attrs = xa_air_term_attrs(term);
  if (al_equal(opstr, "tailcall") || al_equal(opstr, "tailcall.u")) {
    const auto cname = xa_air_v_callee_name(args);
    if (al_is_null(cname)) {
      return true;
    } else {
      const auto callee = xa_sb_get_val(cname, fn_map);
      if (al_is_null(callee)) {
        return true;
      } else {
        const auto ceff = xa_air_fn_effects(callee);
        if (al_is_null(ceff)) {
          return nullptr;
        } else {
          return (!((ceff & int64_t{28}) == int64_t{0}));
        }
      }
    }
  } else if (al_equal(opstr, "tailcall.clo")) {
    return true;
  } else if (al_equal(opstr, "tailcall.rt")) {
    const auto ng = xa_air_v_get_attr(attrs, "nogc");
    const auto aeres = xa_air_v_attr_eff_mask(attrs, int64_t{0}, nullptr);
    if (al_truthy(priv_p) &&
      (!al_is_null(ng)) &&
      (!al_is_null(al_tail(ng))) &&
      ((al_tail(aeres) & int64_t{28}) == int64_t{0})) {
      return nullptr;
    } else {
      return true;
    }
  } else {
    return nullptr;
  }
}

/// Emits final Rule P1 diagnostics for instructions and terminators across all blocks.
[[nodiscard]] AlVal xa_air_v_p1_emit_blks(auto blocks, auto b, auto nb, auto rpo_num, auto rstack_m, auto din_m, auto pin_m, auto blkidx, auto fn_map, auto priv_p, auto ordered_vars, auto fn_name, auto errs) {
  if (b >= nb) {
    return errs;
  } else {
    const auto blk = xa_air_v_blk_at(blocks, b);
    const auto bname = xa_air_blk_name(blk);
    const auto insts = xa_air_blk_insts(blk);
    const auto rh = xa_sb_get(b, rstack_m);
    const auto rstk = al_if(al_is_null(rh), [&]() { return nullptr; }, [&]() { return al_tail(rh); });
    const auto reach = xa_sb_has_p(b, rpo_num);
    const auto di = [&]() -> AlVal {
      if (al_truthy(reach)) {
        const auto h = xa_sb_get(b, din_m);
        if (al_is_null(h)) {
          return AlMap{};
        } else {
          return al_tail(h);
        }
      } else {
        return AlMap{};
      }
    }();
    const auto pi = [&]() -> AlVal {
      if (al_truthy(reach)) {
        const auto h = xa_sb_get(b, pin_m);
        if (al_is_null(h)) {
          return AlMap{};
        } else {
          return al_tail(h);
        }
      } else {
        return AlMap{};
      }
    }();
    const auto sres = xa_air_v_step_p1_insts(
      insts,
      int64_t{0},
      xa_air_v_ninsts(insts),
      rstk,
      di,
      pi,
      fn_map,
      priv_p,
      ordered_vars,
      blkidx,
      true,
      fn_name,
      bname,
      errs,
      nullptr
    );
    const auto dout = al_nth(int64_t{1}, sres);
    const auto pout = al_nth(int64_t{2}, sres);
    const auto e1 = al_nth(int64_t{3}, sres);
    const auto term = xa_air_blk_term(blk);
    if (al_is_null(term)) {
      return xa_air_v_p1_emit_blks(
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        rpo_num,
        rstack_m,
        din_m,
        pin_m,
        blkidx,
        fn_map,
        priv_p,
        ordered_vars,
        fn_name,
        e1
      );
    } else {
      const auto tvars = xa_air_v_term_vars(term);
      const auto e2 = xa_air_v_check_p1_vars(tvars, pout, true, fn_name, bname, xa_air_term_src(term), e1);
      const auto tc_op = al_str(xa_air_term_op(term));
      const auto tc_known = al_and(
        (al_equal(tc_op, "tailcall") || al_equal(tc_op, "tailcall.u")),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto cn = xa_air_v_callee_name(xa_air_term_args(term));
            return al_and((!al_is_null(cn)), [&]() -> AlVal { return xa_sb_has_p(cn, fn_map); });
          }();
        }
      );
      const auto e3 = [&]() -> AlVal {
        if (al_is_null(tc_known) && al_truthy(xa_air_v_tailcall_safepoint_p(term, fn_map, priv_p))) {
          return xa_air_v_check_p1_call_ptrs(
            tvars,
            dout,
            true,
            tc_op,
            fn_name,
            bname,
            xa_air_term_src(term),
            e2
          );
        } else {
          return e2;
        }
      }();
      return xa_air_v_p1_emit_blks(
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        rpo_num,
        rstack_m,
        din_m,
        pin_m,
        blkidx,
        fn_map,
        priv_p,
        ordered_vars,
        fn_name,
        e3
      );
    }
  }
}

/// Maps a numeric heap header kind byte (8, 16, 24, 32, 48, or default) to its 3-bit runtime pointer tag.
[[nodiscard]] AlVal xa_air_v_hdr_kind_tag(auto kind) {
  if (kind == int64_t{8}) {
    return int64_t{1};
  } else if (kind == int64_t{16}) {
    return int64_t{2};
  } else if (kind == int64_t{24}) {
    return int64_t{3};
  } else if (kind == int64_t{32}) {
    return int64_t{4};
  } else if (kind == int64_t{48}) {
    return int64_t{6};
  } else {
    return int64_t{5};
  }
}

/// Validates that an allocation header's low kind byte matches a defined heap object kind.
[[nodiscard]] AlVal xa_air_v_hdr_kind_valid_p(auto kind) {
  return ((kind == int64_t{8}) ||
    (kind == int64_t{16}) ||
    (kind == int64_t{24}) ||
    (kind == int64_t{32}) ||
    (kind == int64_t{40}) ||
    (kind == int64_t{48}) ||
    (kind == int64_t{56}) ||
    (kind == int64_t{72}) ||
    (kind == int64_t{88}) ||
    (kind == int64_t{104}) ||
    (kind == int64_t{120}) ||
    (kind == int64_t{136}) ||
    (kind == int64_t{152}) ||
    (kind == int64_t{168}) ||
    (kind == int64_t{176}) ||
    (kind == int64_t{184}) ||
    (kind == int64_t{200}) ||
    (kind == int64_t{216}) ||
    (kind == int64_t{208}) ||
    (kind == int64_t{232}) ||
    (kind == int64_t{248}));
}

/// Identifies heap object header kinds that contain at least one GC-traced `val` field.
[[nodiscard]] AlVal xa_air_v_hdr_kind_has_val_p(auto kind) {
  return ((kind == int64_t{8}) ||
    (kind == int64_t{24}) ||
    (kind == int64_t{32}) ||
    (kind == int64_t{40}) ||
    (kind == int64_t{104}) ||
    (kind == int64_t{120}) ||
    (kind == int64_t{152}) ||
    (kind == int64_t{168}) ||
    (kind == int64_t{176}) ||
    (kind == int64_t{200}) ||
    (kind == int64_t{232}));
}

/// Validates that an allocation byte size satisfies the exact or minimum size rule for a heap header kind.
[[nodiscard]] AlVal xa_air_v_hdr_kind_size_ok_p(auto kind, auto sz) {
  if (kind == int64_t{8}) {
    return (sz == int64_t{24});
  } else if ((kind == int64_t{40}) || (kind == int64_t{72}) || (kind == int64_t{216})) {
    return (sz == int64_t{16});
  } else if ((kind == int64_t{168}) || (kind == int64_t{176})) {
    return (sz == int64_t{24});
  } else if ((kind == int64_t{24}) || (kind == int64_t{200})) {
    return (sz == int64_t{32});
  } else if (kind == int64_t{48}) {
    return (sz >= int64_t{24});
  } else if (kind == int64_t{32}) {
    return (sz >= int64_t{40});
  } else if (kind == int64_t{208}) {
    return (sz >= int64_t{56});
  } else if ((kind == int64_t{16}) ||
    (kind == int64_t{56}) ||
    (kind == int64_t{88}) ||
    (kind == int64_t{104}) ||
    (kind == int64_t{120}) ||
    (kind == int64_t{136}) ||
    (kind == int64_t{152}) ||
    (kind == int64_t{184}) ||
    (kind == int64_t{232}) ||
    (kind == int64_t{248})) {
    return (sz >= int64_t{16});
  } else {
    return nullptr;
  }
}

/// Identifies internal runtime header kinds whose allocation is restricted to privileged modules.
[[nodiscard]] AlVal xa_air_v_hdr_kind_priv_alloc_p(auto kind) {
  return ((kind == int64_t{24}) ||
    (kind == int64_t{32}) ||
    (kind == int64_t{168}) ||
    (kind == int64_t{176}) ||
    (kind == int64_t{200}) ||
    (kind == int64_t{208}) ||
    (kind == int64_t{232}));
}

/// Identifies header kinds with non-`val` payload fields that cannot be initialized solely via `l.alloc.fill`.
[[nodiscard]] AlVal xa_air_v_hdr_kind_no_fill_p(auto kind) {
  return al_or(
    xa_air_v_hdr_kind_priv_alloc_p(kind),
    [&]() -> AlVal {
      return ((kind == int64_t{120}) || (kind == int64_t{152}));
    }
  );
}

/// Checks whether a byte range `[off, off + width)` overlaps any GC-traced `val` field for a header kind and size.
[[nodiscard]] AlVal xa_air_v_hdr_range_hits_val_p(auto kind, auto hsz, auto off, auto width) {
  const auto end = (off + width);
  if (kind == int64_t{8}) {
    return ((off < int64_t{24}) && (end > int64_t{8}));
  } else if ((kind == int64_t{24}) ||
    (kind == int64_t{40}) ||
    (kind == int64_t{120}) ||
    (kind == int64_t{152}) ||
    (kind == int64_t{176}) ||
    (kind == int64_t{200})) {
    return ((off < int64_t{16}) && (end > int64_t{8}));
  } else if (kind == int64_t{168}) {
    return ((off < int64_t{24}) && (end > int64_t{16}));
  } else if (kind == int64_t{32}) {
    return ((off < hsz) && (end > int64_t{32}));
  } else if ((kind == int64_t{104}) || (kind == int64_t{232})) {
    return ((off < hsz) && (end > int64_t{16}));
  } else {
    return nullptr;
  }
}

/// Extracts the destination base-pointer operand from bulk, indexed, vector, or atomic write ops, or nil.
[[nodiscard]] AlVal xa_air_v_write_base_op(auto opstr, auto args) {
  if (al_equal(opstr, "l.memset") || al_equal(opstr, "l.memcpy")) {
    if (al_is_pair(args)) {
      return al_head(args);
    } else {
      return nullptr;
    }
  } else if (al_equal(opstr, "l.storex") ||
    al_equal(opstr, "v.store") ||
    al_equal(opstr, "l.cas") ||
    al_equal(opstr, "l.xadd") ||
    al_equal(opstr, "l.xchg")) {
    const auto rem = al_if((al_is_pair(args) && al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-type"))), [&]() { return al_tail(args); }, [&]() { return args; });
    if (al_is_pair(rem)) {
      return al_head(rem);
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Generates an 8-byte-stepped list of field byte offsets up to a size limit for init checking.
[[nodiscard]] AlVal xa_air_v_seq_offs(auto off, auto lim, auto acc) {
  if (off >= lim) {
    return al_reverse(acc);
  } else {
    return xa_air_v_seq_offs(al_fx_add(off, int64_t{8}), lim, al_cons(off, acc));
  }
}

/// Computes required val field offsets to initialize before l.tag (or fill-only for large variable objects).
[[nodiscard]] AlVal xa_air_v_req_init_offsets(auto hdr) {
  if (al_is_null(hdr) ||
    (!al_is_int(hdr)) ||
    (hdr < int64_t{0}) ||
    (!(al_mod(hdr, int64_t{8}) == int64_t{0}))) {
    return nullptr;
  } else {
    const auto kind = al_mod(hdr, int64_t{256});
    const auto sz = al_div((hdr - al_mod(hdr, int64_t{256})), int64_t{256});
    if (kind == int64_t{8}) {
      return al_list(int64_t{8}, int64_t{16});
    } else if (kind == int64_t{24}) {
      return al_list(int64_t{8});
    } else if (kind == int64_t{40}) {
      return al_list(int64_t{8});
    } else if (kind == int64_t{120}) {
      return al_list(int64_t{8});
    } else if (kind == int64_t{152}) {
      return al_list(int64_t{8});
    } else if (kind == int64_t{168}) {
      return al_list(int64_t{16});
    } else if (kind == int64_t{176}) {
      return al_list(int64_t{8});
    } else if (kind == int64_t{200}) {
      return al_list(int64_t{8});
    } else if (kind == int64_t{32}) {
      if (sz > int64_t{4096}) {
        return al_list(al_sym("fill-only"));
      } else if (sz >= int64_t{40}) {
        return xa_air_v_seq_offs(int64_t{32}, sz, nullptr);
      } else {
        return nullptr;
      }
    } else if ((kind == int64_t{104}) || (kind == int64_t{232})) {
      if (sz > int64_t{4096}) {
        return al_list(al_sym("fill-only"));
      } else if (sz >= int64_t{24}) {
        return xa_air_v_seq_offs(int64_t{16}, sz, nullptr);
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Verifies that every required val field offset of an l.alloc pointer was initialized before l.tag.
[[nodiscard]] AlVal xa_air_v_check_req_offs(auto req, auto wmap, auto any_p, auto pname, auto fn_name, auto blk_name, auto src, auto errs) {
  if (al_truthy(any_p) || al_is_null(req)) {
    return errs;
  } else if (al_eq(al_head(req), al_sym("fill-only"))) {
    return xa_air_v_push_err(
      errs,
      fn_name,
      blk_name,
      src,
      al_cat("Large variable-size val allocation ", al_cat(al_str(pname), " requires l.alloc.fill before l.tag"))
    );
  } else {
    const auto off = al_head(req);
    if (!(al_truthy(xa_sb_has_p(off, wmap)))) {
      return xa_air_v_check_req_offs(
        al_tail(req),
        wmap,
        any_p,
        pname,
        fn_name,
        blk_name,
        src,
        xa_air_v_push_err(
          errs,
          fn_name,
          blk_name,
          src,
          xa_cat4(
            "l.alloc ptr ",
            al_str(pname),
            " missing val l.store init at offset ",
            xa_cat3(al_str(off), " before l.tag", "")
          )
        )
      );
    } else {
      return xa_air_v_check_req_offs(al_tail(req), wmap, any_p, pname, fn_name, blk_name, src, errs);
    }
  }
}

/// Emits diagnostics for any l.alloc pointers left untagged at a safepoint, catch edge, or exit.
[[nodiscard]] AlVal xa_air_v_emit_untagged_errs(auto keys, auto untagged, auto msg_sfx, auto fn_name, auto blk_name, auto src, auto errs) {
  if (al_is_null(keys)) {
    return errs;
  } else {
    const auto k = al_head(keys);
    if (!(al_truthy(xa_sb_has_p(k, untagged)))) {
      return xa_air_v_emit_untagged_errs(
        al_tail(keys),
        untagged,
        msg_sfx,
        fn_name,
        blk_name,
        src,
        errs
      );
    } else {
      return xa_air_v_emit_untagged_errs(
        al_tail(keys),
        untagged,
        msg_sfx,
        fn_name,
        blk_name,
        src,
        xa_air_v_push_err(
          errs,
          fn_name,
          blk_name,
          src,
          xa_cat3("l.alloc result ", al_str(k), msg_sfx)
        )
      );
    }
  }
}

/// Validates constant l.alloc/l.alloc.fill size alignment, header kind validity, and header/size agreement.
[[nodiscard]] AlVal xa_air_v_check_alloc_imm_args(auto opstr, auto args, auto valtbl, auto data_map, auto priv_p, auto fn_name, auto blk_name, auto src, auto errs) {
  const auto a0 = al_if(al_is_pair(args), [&]() { return al_nth(int64_t{0}, args); }, [&]() { return nullptr; });
  const auto a1 = al_if((al_is_pair(args) && al_is_pair(al_tail(args))), [&]() { return al_nth(int64_t{1}, args); }, [&]() { return nullptr; });
  const auto a2 = al_if((al_is_pair(args) && al_is_pair(al_tail(args)) && al_is_pair(al_tail(al_tail(args)))), [&]() { return al_nth(int64_t{2}, args); }, [&]() { return nullptr; });
  const auto is_fill = al_equal(opstr, "l.alloc.fill");
  const auto fill_val_p = al_and(is_fill, [&]() -> AlVal { return xa_air_v_op_is_val_p(a2, valtbl, data_map); });
  const auto has_sz = al_eq(xa_air_v_op_tag(a0), al_sym("imm-i"));
  const auto sz = al_if(al_truthy(has_sz), [&]() { return xa_air_v_op_arg1(a0); }, [&]() { return nullptr; });
  const auto e1 = [&]() -> AlVal {
    if (al_truthy(has_sz) && ((sz < int64_t{8}) || (!(al_mod(sz, int64_t{8}) == int64_t{0})))) {
      return xa_air_v_push_err(
        errs,
        fn_name,
        blk_name,
        src,
        al_cat(opstr, " constant size must be >= 8 and 8-byte aligned")
      );
    } else {
      return errs;
    }
  }();
  const auto has_hdr = al_eq(xa_air_v_op_tag(a1), al_sym("imm-i"));
  const auto hdr = al_if(al_truthy(has_hdr), [&]() { return xa_air_v_op_arg1(a1); }, [&]() { return nullptr; });
  if (al_is_null(has_hdr)) {
    if (al_is_null(priv_p)) {
      return xa_air_v_push_err(
        e1,
        fn_name,
        blk_name,
        src,
        al_cat(opstr, " requires constant header in unprivileged mode")
      );
    } else {
      return e1;
    }
  } else if ((hdr < int64_t{0}) || (!(al_mod(hdr, int64_t{8}) == int64_t{0}))) {
    return xa_air_v_push_err(
      e1,
      fn_name,
      blk_name,
      src,
      al_cat(opstr, " constant header must be >= 0 and multiple of 8")
    );
  } else {
    const auto kind = al_mod(hdr, int64_t{256});
    const auto hsz = al_div((hdr - kind), int64_t{256});
    const auto ea = [&]() -> AlVal {
      if (al_truthy(xa_air_v_hdr_kind_valid_p(kind))) {
        return e1;
      } else {
        return xa_air_v_push_err(
          e1,
          fn_name,
          blk_name,
          src,
          al_cat(opstr, al_cat(" unknown header kind ", al_str(kind)))
        );
      }
    }();
    const auto ea2 = [&]() -> AlVal {
      if (al_truthy(xa_air_v_hdr_kind_valid_p(kind)) &&
        (!(al_truthy(xa_air_v_hdr_kind_size_ok_p(kind, hsz))))) {
        return xa_air_v_push_err(
          ea,
          fn_name,
          blk_name,
          src,
          xa_cat4(opstr, " header kind ", al_str(kind), al_cat(" invalid size ", al_str(hsz)))
        );
      } else {
        return ea;
      }
    }();
    const auto eb = [&]() -> AlVal {
      if (al_truthy(has_sz) && (!(hsz == sz))) {
        return xa_air_v_push_err(
          ea2,
          fn_name,
          blk_name,
          src,
          xa_cat4(
            opstr,
            " header size ",
            al_str(hsz),
            al_cat(" does not match alloc size ", al_str(sz))
          )
        );
      } else if (al_is_null(has_sz) && al_is_null(priv_p)) {
        return xa_air_v_push_err(
          ea2,
          fn_name,
          blk_name,
          src,
          al_cat(opstr, " with constant header requires matching constant size")
        );
      } else {
        return ea2;
      }
    }();
    const auto ec = [&]() -> AlVal {
      if (al_is_null(priv_p) && al_truthy(xa_air_v_hdr_kind_priv_alloc_p(kind))) {
        return xa_air_v_push_err(
          eb,
          fn_name,
          blk_name,
          src,
          xa_cat4(opstr, " on header kind ", al_str(kind), " requires privileged module")
        );
      } else if (al_is_null(priv_p) && al_truthy(is_fill) && al_truthy(xa_air_v_hdr_kind_no_fill_p(kind))) {
        return xa_air_v_push_err(
          eb,
          fn_name,
          blk_name,
          src,
          al_cat("l.alloc.fill not allowed on mixed-layout header kind ", al_str(kind))
        );
      } else {
        return eb;
      }
    }();
    if (al_truthy(is_fill) &&
      (!al_truthy(fill_val_p)) &&
      (al_truthy(xa_air_v_hdr_kind_has_val_p(kind)) ||
        (!al_is_null(xa_air_v_req_init_offsets(hdr))))) {
      return xa_air_v_push_err(
        ec,
        fn_name,
        blk_name,
        src,
        al_cat("l.alloc.fill on GC-scanned header kind ", al_cat(al_str(kind), " requires tagged val fill operand"))
      );
    } else if (al_is_null(priv_p) &&
      al_truthy(is_fill) &&
      al_truthy(fill_val_p) &&
      (!al_truthy(xa_air_v_hdr_kind_has_val_p(kind)))) {
      return xa_air_v_push_err(
        ec,
        fn_name,
        blk_name,
        src,
        al_cat("l.alloc.fill with tagged val fill not allowed on raw header kind ", al_str(kind))
      );
    } else {
      return ec;
    }
  }
}

/// Validates writes to an untagged unprivileged allocation before `l.tag`, blocking header/OOB/raw-into-val stores.
[[nodiscard]] AlVal xa_air_v_check_untagged_store(auto opstr, auto args, auto st, auto valtbl, auto data_map, auto priv_p, auto fn_name, auto blk_name, auto src, auto emit_p, auto errs) {
  const auto mops = xa_air_v_mem_operands(args);
  const auto mty = al_nth(int64_t{0}, mops);
  const auto off_op = al_nth(int64_t{2}, mops);
  const auto val_op = al_nth(int64_t{3}, mops);
  const auto vty = xa_air_v_op_type(val_op, valtbl);
  const auto val_store_ok = al_and(
    al_or(
      al_equal(opstr, "l.store.wb"),
      [&]() -> AlVal {
        return al_or(al_is_null(mty), [&]() -> AlVal { return xa_air_v_type_is_p(mty, "val"); });
      }
    ),
    [&]() -> AlVal {
      return xa_air_v_op_is_val_p(val_op, valtbl, data_map);
    }
  );
  const auto hdr = al_head(st);
  const auto wmap = al_nth(int64_t{1}, st);
  const auto pref = al_nth(int64_t{2}, st);
  const auto has_hdr = (al_is_int(hdr) && (hdr >= int64_t{0}) && (al_mod(hdr, int64_t{8}) == int64_t{0}));
  const auto kind = al_if(al_truthy(has_hdr), [&]() { return al_mod(hdr, int64_t{256}); }, [&]() { return int64_t{-1}; });
  const auto hsz = al_if(al_truthy(has_hdr), [&]() { return al_div((hdr - kind), int64_t{256}); }, [&]() { return int64_t{0}; });
  const auto tb = [&]() -> AlVal {
    if (!al_is_null(mty)) {
      return xa_air_type_bytes(mty);
    } else if (!al_is_null(vty)) {
      return xa_air_type_bytes(vty);
    } else {
      return int64_t{8};
    }
  }();
  const auto sw = al_if((tb > int64_t{0}), [&]() { return tb; }, [&]() { return int64_t{8}; });
  if (!(al_eq(xa_air_v_op_tag(off_op), al_sym("imm-i")))) {
    const auto e1 = [&]() -> AlVal {
      if (al_truthy(emit_p) && al_is_null(priv_p)) {
        return xa_air_v_push_err(
          errs,
          fn_name,
          blk_name,
          src,
          al_cat(opstr, " to untagged l.alloc ptr requires constant offset")
        );
      } else {
        return errs;
      }
    }();
    return al_cons(st, e1);
  } else {
    const auto off = xa_air_v_op_arg1(off_op);
    if (al_is_null(priv_p) && al_truthy(has_hdr) && ((off < int64_t{8}) || ((off + sw) > hsz))) {
      const auto e1 = [&]() -> AlVal {
        if (al_truthy(emit_p)) {
          return xa_air_v_push_err(
            errs,
            fn_name,
            blk_name,
            src,
            xa_cat4(
              opstr,
              " to untagged l.alloc ptr offset ",
              al_str(off),
              " out of payload bounds"
            )
          );
        } else {
          return errs;
        }
      }();
      return al_cons(st, e1);
    } else if (al_truthy(has_hdr) && al_truthy(xa_air_v_hdr_range_hits_val_p(kind, hsz, off, sw))) {
      if (al_truthy(val_store_ok) && (sw == int64_t{8}) && (al_mod(off, int64_t{8}) == int64_t{0})) {
        return al_cons(al_list(hdr, xa_sb_put(off, true, wmap), pref), errs);
      } else {
        const auto e1 = [&]() -> AlVal {
          if (al_truthy(emit_p) && al_is_null(priv_p)) {
            return xa_air_v_push_err(
              errs,
              fn_name,
              blk_name,
              src,
              xa_cat4(
                opstr,
                " non-val or unaligned write to GC-scanned offset ",
                al_str(off),
                " of untagged l.alloc ptr"
              )
            );
          } else {
            return errs;
          }
        }();
        return al_cons(al_list(hdr, xa_air_v_set_del(off, wmap), pref), e1);
      }
    } else if (al_is_null(priv_p) && al_truthy(has_hdr) && (kind == int64_t{104}) && (off < int64_t{16})) {
      if ((off == int64_t{8}) &&
        (sw == int64_t{8}) &&
        al_truthy(xa_air_v_type_is_p(vty, "i64")) &&
        al_eq(xa_air_v_op_tag(val_op), al_sym("imm-i")) &&
        (xa_air_v_op_arg1(val_op) >= int64_t{0}) &&
        (xa_air_v_op_arg1(val_op) <= al_div((hsz - int64_t{16}), int64_t{8}))) {
        return al_cons(al_list(hdr, xa_sb_put(al_sym("vec-len-ok"), true, wmap), pref), errs);
      } else {
        const auto e1 = [&]() -> AlVal {
          if (al_truthy(emit_p)) {
            return xa_air_v_push_err(
              errs,
              fn_name,
              blk_name,
              src,
              al_cat(opstr, " to untagged vec length at offset 8 must be constant i64 in 0..(sz-16)/8")
            );
          } else {
            return errs;
          }
        }();
        return al_cons(al_list(hdr, xa_air_v_set_del(al_sym("vec-len-ok"), wmap), pref), e1);
      }
    } else if (al_truthy(val_store_ok)) {
      return al_cons(al_list(hdr, xa_sb_put(off, true, wmap), pref), errs);
    } else {
      return al_cons(st, errs);
    }
  }
}

/// Steps through one block tracking untagged `l.alloc` pointers and checking pre-`l.tag` init and safepoint safety.
[[nodiscard]] AlVal xa_air_v_step_alloc_insts(auto insts, auto i, auto n, auto rstk, auto untagged, auto valtbl, auto data_map, auto fn_map, auto priv_p, auto ordered_vars, auto emit_p, auto fn_name, auto blk_name, auto errs) {
  if (i >= n) {
    return al_list(rstk, untagged, errs);
  } else {
    const auto inst = xa_air_v_inst_at(insts, i);
    const auto op = xa_air_inst_op(inst);
    const auto opstr = al_str(op);
    const auto args = xa_air_inst_args(inst);
    const auto dsts = xa_air_inst_dsts(inst);
    const auto src = xa_air_inst_src(inst);
    const auto flags = xa_air_v_op_flags(xa_air_op_info(op));
    const auto sp_p = xa_air_v_is_safepoint_p(inst, fn_map, priv_p);
    if (al_equal(opstr, "l.alloc") || al_equal(opstr, "l.alloc.fill")) {
      const auto e0 = [&]() -> AlVal {
        if (al_truthy(emit_p)) {
          return xa_air_v_check_alloc_imm_args(
            opstr,
            args,
            valtbl,
            data_map,
            priv_p,
            fn_name,
            blk_name,
            src,
            errs
          );
        } else {
          return errs;
        }
      }();
      const auto e1 = [&]() -> AlVal {
        if (al_truthy(emit_p) && (al_len(untagged) > int64_t{0})) {
          return xa_air_v_emit_untagged_errs(
            ordered_vars,
            untagged,
            " not tagged with l.tag before safepoint",
            fn_name,
            blk_name,
            src,
            e0
          );
        } else {
          return e0;
        }
      }();
      const auto u1 = al_if(al_truthy(sp_p), [&]() { return AlMap{}; }, [&]() { return untagged; });
      const auto hdr = [&]() -> AlVal {
        if (al_is_pair(args) &&
          al_is_pair(al_tail(args)) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, args)), al_sym("imm-i"))) {
          return xa_air_v_op_arg1(al_nth(int64_t{1}, args));
        } else {
          return nullptr;
        }
      }();
      const auto prefilled = al_and(
        al_equal(opstr, "l.alloc.fill"),
        [&]() -> AlVal {
          return al_and(
            al_is_pair(args),
            [&]() -> AlVal {
              return al_and(
                al_is_pair(al_tail(args)),
                [&]() -> AlVal {
                  return al_and(
                    al_is_pair(al_tail(al_tail(args))),
                    [&]() -> AlVal {
                      return xa_air_v_op_is_val_p(al_nth(int64_t{2}, args), valtbl, data_map);
                    }
                  );
                }
              );
            }
          );
        }
      );
      const auto u2 = al_if(al_is_pair(dsts), [&]() { return xa_sb_put(xa_air_v_dst_name(al_head(dsts)), al_list(hdr, AlMap{}, prefilled), u1); }, [&]() { return u1; });
      return xa_air_v_step_alloc_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        rstk,
        u2,
        valtbl,
        data_map,
        fn_map,
        priv_p,
        ordered_vars,
        emit_p,
        fn_name,
        blk_name,
        e1
      );
    } else if (al_equal(opstr, "l.store") ||
      al_equal(opstr, "l.store.vol") ||
      al_equal(opstr, "l.store.rel") ||
      al_equal(opstr, "l.store.sc") ||
      al_equal(opstr, "l.store.wb")) {
      const auto mops = xa_air_v_mem_operands(args);
      const auto base_op = al_nth(int64_t{1}, mops);
      const auto bnm = al_if(al_eq(xa_air_v_op_tag(base_op), al_sym("var")), [&]() { return xa_air_v_op_arg1(base_op); }, [&]() { return nullptr; });
      const auto st = al_if(al_is_null(bnm), [&]() { return nullptr; }, [&]() { return xa_sb_get_val(bnm, untagged); });
      if (al_is_null(st)) {
        return xa_air_v_step_alloc_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          rstk,
          untagged,
          valtbl,
          data_map,
          fn_map,
          priv_p,
          ordered_vars,
          emit_p,
          fn_name,
          blk_name,
          errs
        );
      } else {
        const auto sr = xa_air_v_check_untagged_store(
          opstr,
          args,
          st,
          valtbl,
          data_map,
          priv_p,
          fn_name,
          blk_name,
          src,
          emit_p,
          errs
        );
        const auto u1 = xa_sb_put(bnm, al_head(sr), untagged);
        return xa_air_v_step_alloc_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          rstk,
          u1,
          valtbl,
          data_map,
          fn_map,
          priv_p,
          ordered_vars,
          emit_p,
          fn_name,
          blk_name,
          al_tail(sr)
        );
      }
    } else if (al_equal(opstr, "l.tag")) {
      const auto p_op = al_if(al_is_pair(args), [&]() { return al_head(args); }, [&]() { return nullptr; });
      const auto t_op = al_if((al_is_pair(args) && al_is_pair(al_tail(args))), [&]() { return al_nth(int64_t{1}, args); }, [&]() { return nullptr; });
      const auto pname = al_if(al_eq(xa_air_v_op_tag(p_op), al_sym("var")), [&]() { return xa_air_v_op_arg1(p_op); }, [&]() { return nullptr; });
      const auto st = al_if(al_is_null(pname), [&]() { return nullptr; }, [&]() { return xa_sb_get_val(pname, untagged); });
      const auto e1 = [&]() -> AlVal {
        if (al_is_null(emit_p) || al_is_null(st)) {
          return errs;
        } else {
          const auto hdr = al_head(st);
          const auto e_tag = [&]() -> AlVal {
            if (al_is_int(hdr) &&
              (hdr >= int64_t{0}) &&
              (al_mod(hdr, int64_t{8}) == int64_t{0}) &&
              al_eq(xa_air_v_op_tag(t_op), al_sym("imm-i"))) {
              const auto kind = al_mod(hdr, int64_t{256});
              const auto exp_tg = xa_air_v_hdr_kind_tag(kind);
              const auto got_tg = xa_air_v_op_arg1(t_op);
              if (got_tg == exp_tg) {
                return errs;
              } else {
                return xa_air_v_push_err(
                  errs,
                  fn_name,
                  blk_name,
                  src,
                  xa_cat5(
                    "l.tag tag ",
                    al_str(got_tg),
                    " does not match header kind ",
                    al_str(kind),
                    al_cat(" (expected ", al_cat(al_str(exp_tg), ")"))
                  )
                );
              }
            } else {
              return errs;
            }
          }();
          const auto e_vlen = [&]() -> AlVal {
            if (al_is_null(priv_p) &&
              al_is_int(hdr) &&
              (hdr >= int64_t{0}) &&
              (al_mod(hdr, int64_t{8}) == int64_t{0}) &&
              (al_mod(hdr, int64_t{256}) == int64_t{104}) &&
              (!(al_truthy(xa_sb_has_p(al_sym("vec-len-ok"), al_nth(int64_t{1}, st)))))) {
              return xa_air_v_push_err(
                e_tag,
                fn_name,
                blk_name,
                src,
                al_cat("vec allocation ", al_cat(al_str(pname), " missing valid i64 length store at offset 8 before l.tag"))
              );
            } else {
              return e_tag;
            }
          }();
          const auto req = al_if(al_truthy(al_nth(int64_t{2}, st)), [&]() { return nullptr; }, [&]() { return xa_air_v_req_init_offsets(hdr); });
          return xa_air_v_check_req_offs(
            req,
            al_nth(int64_t{1}, st),
            al_nth(int64_t{2}, st),
            pname,
            fn_name,
            blk_name,
            src,
            e_vlen
          );
        }
      }();
      const auto u1 = al_if(al_is_null(pname), [&]() { return untagged; }, [&]() { return xa_air_v_set_del(pname, untagged); });
      return xa_air_v_step_alloc_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        rstk,
        u1,
        valtbl,
        data_map,
        fn_map,
        priv_p,
        ordered_vars,
        emit_p,
        fn_name,
        blk_name,
        e1
      );
    } else {
      const auto wbase = al_if((al_truthy(emit_p) && al_is_null(priv_p)), [&]() { return xa_air_v_write_base_op(opstr, args); }, [&]() { return nullptr; });
      const auto e0 = [&]() -> AlVal {
        if ((!al_is_null(wbase)) &&
          al_eq(xa_air_v_op_tag(wbase), al_sym("var")) &&
          al_truthy(xa_sb_has_p(xa_air_v_op_arg1(wbase), untagged))) {
          return xa_air_v_push_err(
            errs,
            fn_name,
            blk_name,
            src,
            xa_cat3("Illegal ", opstr, " on untagged l.alloc ptr before l.tag")
          );
        } else {
          return errs;
        }
      }();
      const auto is_ce = ((!((flags & int64_t{128}) == int64_t{0})) || al_equal(opstr, "h.catch.enter"));
      const auto in_catch = (!al_is_null(xa_air_v_stack_catch_frame(rstk)));
      const auto is_catch_call = al_and(in_catch, [&]() -> AlVal { return xa_air_v_any_call_op_p(opstr); });
      const auto e1 = [&]() -> AlVal {
        if (al_truthy(emit_p) &&
          (al_truthy(sp_p) || al_truthy(is_ce) || al_truthy(is_catch_call)) &&
          (al_len(untagged) > int64_t{0})) {
          return xa_air_v_emit_untagged_errs(
            ordered_vars,
            untagged,
            ((al_truthy(is_ce) || al_truthy(is_catch_call)) ? " not tagged with l.tag before catch handler edge" : " not tagged with l.tag before safepoint"),
            fn_name,
            blk_name,
            src,
            e0
          );
        } else {
          return e0;
        }
      }();
      const auto nr = [&]() -> AlVal {
        if (al_truthy(is_ce)) {
          return al_cons(al_list(al_sym("catch"), nullptr, int64_t{0}, int64_t{0}), rstk);
        } else if ((!((flags & int64_t{256}) == int64_t{0})) || al_equal(opstr, "h.catch.exit")) {
          if (al_is_pair(rstk) &&
            al_is_pair(al_head(rstk)) &&
            al_eq(al_head(al_head(rstk)), al_sym("catch"))) {
            return al_tail(rstk);
          } else {
            return rstk;
          }
        } else if ((!((flags & int64_t{32}) == int64_t{0})) || al_equal(opstr, "h.arena.enter")) {
          return al_cons(al_sym("arena"), rstk);
        } else if ((!((flags & int64_t{64}) == int64_t{0})) || al_equal(opstr, "h.arena.exit")) {
          if (al_is_pair(rstk) && al_eq(al_head(rstk), al_sym("arena"))) {
            return al_tail(rstk);
          } else {
            return rstk;
          }
        } else {
          return rstk;
        }
      }();
      const auto u1 = al_if(al_truthy(sp_p), [&]() { return AlMap{}; }, [&]() { return xa_air_v_set_del_dsts(dsts, untagged); });
      return xa_air_v_step_alloc_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        nr,
        u1,
        valtbl,
        data_map,
        fn_map,
        priv_p,
        ordered_vars,
        emit_p,
        fn_name,
        blk_name,
        e1
      );
    }
  }
}

/// Intersects two initialized-offset maps so only offsets written on all incoming paths stay proven.
[[nodiscard]] AlVal xa_air_v_alloc_merge_wmap_loop(auto offs, auto w1, auto w2, auto acc) {
  if (al_is_null(offs)) {
    return acc;
  } else {
    const auto off = al_head(offs);
    if (al_truthy(xa_sb_has_p(off, w1)) && al_truthy(xa_sb_has_p(off, w2))) {
      return xa_air_v_alloc_merge_wmap_loop(al_tail(offs), w1, w2, xa_sb_put(off, true, acc));
    } else {
      return xa_air_v_alloc_merge_wmap_loop(al_tail(offs), w1, w2, acc);
    }
  }
}

/// Tests equality between two initialized-offset sets for allocation dataflow convergence.
[[nodiscard]] AlVal xa_air_v_alloc_wmap_eq_p(auto w1, auto w2) {
  const auto n1 = al_len(w1);
  const auto n2 = al_len(w2);
  if (!(n1 == n2)) {
    return nullptr;
  } else if (n1 == int64_t{0}) {
    return true;
  } else {
    return (al_len(xa_air_v_alloc_merge_wmap_loop(al_map_keys(w1), w1, w2, AlMap{})) == n1);
  }
}

/// Merges two (hdr wmap prefilled) tracking records for the same untagged allocation at a CFG join.
[[nodiscard]] AlVal xa_air_v_alloc_merge_one(auto st1, auto st2) {
  const auto hdr = al_if(al_equal(al_head(st1), al_head(st2)), [&]() { return al_head(st1); }, [&]() { return nullptr; });
  const auto w1 = al_nth(int64_t{1}, st1);
  const auto w2 = al_nth(int64_t{1}, st2);
  const auto w = xa_air_v_alloc_merge_wmap_loop(al_map_keys(w1), w1, w2, AlMap{});
  const auto anyp = al_and(al_nth(int64_t{2}, st1), [&]() -> AlVal { return al_nth(int64_t{2}, st2); });
  return al_list(hdr, w, anyp);
}

/// Joins two untagged-allocation maps at a merge point, combining records for shared pointers.
[[nodiscard]] AlVal xa_air_v_alloc_merge_loop(auto keys, auto u1, auto u2, auto acc) {
  if (al_is_null(keys)) {
    return acc;
  } else {
    const auto k = al_head(keys);
    const auto s1 = xa_sb_get_val(k, u1);
    const auto s2 = xa_sb_get_val(k, u2);
    if (al_is_null(s1) && al_is_null(s2)) {
      return xa_air_v_alloc_merge_loop(al_tail(keys), u1, u2, acc);
    } else if (al_is_null(s1)) {
      return xa_air_v_alloc_merge_loop(al_tail(keys), u1, u2, xa_sb_put(k, s2, acc));
    } else if (al_is_null(s2)) {
      return xa_air_v_alloc_merge_loop(al_tail(keys), u1, u2, xa_sb_put(k, s1, acc));
    } else {
      return xa_air_v_alloc_merge_loop(
        al_tail(keys),
        u1,
        u2,
        xa_sb_put(k, xa_air_v_alloc_merge_one(s1, s2), acc)
      );
    }
  }
}

/// Checks key-by-key equality between two untagged-allocation tracking maps of equal size.
[[nodiscard]] AlVal xa_air_v_alloc_eq_loop(auto keys, auto u1, auto u2) {
  if (al_is_null(keys)) {
    return true;
  } else {
    const auto k = al_head(keys);
    const auto s1 = xa_sb_get_val(k, u1);
    const auto s2 = xa_sb_get_val(k, u2);
    if (al_is_null(s1) && al_is_null(s2)) {
      return xa_air_v_alloc_eq_loop(al_tail(keys), u1, u2);
    } else if (al_is_null(s1) || al_is_null(s2)) {
      return nullptr;
    } else {
      if (al_equal(al_head(s1), al_head(s2)) &&
        al_equal(al_nth(int64_t{2}, s1), al_nth(int64_t{2}, s2)) &&
        al_truthy(xa_air_v_alloc_wmap_eq_p(al_nth(int64_t{1}, s1), al_nth(int64_t{1}, s2)))) {
        return xa_air_v_alloc_eq_loop(al_tail(keys), u1, u2);
      } else {
        return nullptr;
      }
    }
  }
}

/// Tests whether two untagged-allocation maps are identical for fixpoint termination.
[[nodiscard]] AlVal xa_air_v_alloc_eq_p(auto u1, auto u2, [[maybe_unused]] auto ordered_vars) {
  const auto n1 = al_if(al_is_null(u1), [&]() { return int64_t{0}; }, [&]() { return al_len(u1); });
  const auto n2 = al_if(al_is_null(u2), [&]() { return int64_t{0}; }, [&]() { return al_len(u2); });
  if (!(n1 == n2)) {
    return nullptr;
  } else if (n1 == int64_t{0}) {
    return true;
  } else {
    return xa_air_v_alloc_eq_loop(al_map_keys(u1), u1, u2);
  }
}

/// Transfers untagged-allocation tracking state from CFG edge arguments into successor block parameters.
[[nodiscard]] AlVal xa_air_v_alloc_edge_params(auto arg_ops, auto params, auto uout, auto acc) {
  if (al_is_null(arg_ops) || al_is_null(params)) {
    return acc;
  } else {
    const auto aop = al_head(arg_ops);
    const auto pname = xa_air_v_param_name(al_head(params));
    if (al_eq(xa_air_v_op_tag(aop), al_sym("var"))) {
      const auto st = xa_sb_get_val(xa_air_v_op_arg1(aop), uout);
      if (al_is_null(st)) {
        return xa_air_v_alloc_edge_params(al_tail(arg_ops), al_tail(params), uout, acc);
      } else {
        return xa_air_v_alloc_edge_params(
          al_tail(arg_ops),
          al_tail(params),
          uout,
          xa_sb_put(pname, st, acc)
        );
      }
    } else {
      return xa_air_v_alloc_edge_params(al_tail(arg_ops), al_tail(params), uout, acc);
    }
  }
}

/// Propagates untagged-allocation tracking across outgoing CFG edges, enqueuing successors on changes.
[[nodiscard]] AlVal xa_air_v_alloc_prop_edges(auto edges, auto uout, auto blocks, auto uin_m, auto wl, auto in_wl, auto ordered_vars) {
  if (al_is_null(edges)) {
    return al_list(uin_m, wl, in_wl);
  } else {
    const auto ed = al_head(edges);
    const auto tb = al_head(ed);
    const auto arg_ops = al_nth(int64_t{1}, ed);
    const auto tparams = xa_air_blk_params(xa_air_v_blk_at(blocks, tb));
    const auto uclean = xa_air_v_set_del_params(tparams, uout);
    const auto edge_u = xa_air_v_alloc_edge_params(arg_ops, tparams, uout, uclean);
    const auto old_h = xa_sb_get(tb, uin_m);
    const auto new_u = [&]() -> AlVal {
      if (al_is_null(old_h)) {
        return edge_u;
      } else if (al_is_null(al_tail(old_h)) || (al_len(al_tail(old_h)) == int64_t{0})) {
        return edge_u;
      } else if (al_is_null(edge_u) || (al_len(edge_u) == int64_t{0})) {
        return al_tail(old_h);
      } else {
        return xa_air_v_alloc_merge_loop(al_map_keys(edge_u), al_tail(old_h), edge_u, al_tail(old_h));
      }
    }();
    const auto changed = (al_is_null(old_h) ||
      (!(al_truthy(xa_air_v_alloc_eq_p(al_tail(old_h), new_u, ordered_vars)))));
    const auto wp = al_if(al_truthy(changed), [&]() { return xa_air_v_wl_push(tb, wl, in_wl); }, [&]() { return al_cons(wl, in_wl); });
    return xa_air_v_alloc_prop_edges(
      al_tail(edges),
      uout,
      blocks,
      xa_sb_put(tb, new_u, uin_m),
      al_head(wp),
      al_tail(wp),
      ordered_vars
    );
  }
}

/// Forward fixpoint dataflow tracking untagged l.alloc pointers and initialized offsets across blocks.
[[nodiscard]] AlVal xa_air_v_alloc_df_loop(auto wl, auto in_wl, auto blocks, auto blkidx, auto rstack_m, auto uin_m, auto valtbl, auto data_map, auto fn_map, auto priv_p, auto ordered_vars) {
  if (al_is_null(wl)) {
    return uin_m;
  } else {
    const auto b = al_head(wl);
    const auto rem_wl = al_tail(wl);
    const auto rem_iwl = xa_air_v_set_del(b, in_wl);
    const auto rh = xa_sb_get(b, rstack_m);
    const auto rstk = al_if(al_is_null(rh), [&]() { return nullptr; }, [&]() { return al_tail(rh); });
    const auto blk = xa_air_v_blk_at(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto ui = [&]() -> AlVal {
      const auto h = xa_sb_get(b, uin_m);
      if (al_is_null(h)) {
        return AlMap{};
      } else {
        return al_tail(h);
      }
    }();
    const auto sres = xa_air_v_step_alloc_insts(
      insts,
      int64_t{0},
      xa_air_v_ninsts(insts),
      rstk,
      ui,
      valtbl,
      data_map,
      fn_map,
      priv_p,
      ordered_vars,
      nullptr,
      nullptr,
      nullptr,
      nullptr
    );
    const auto uout = al_nth(int64_t{1}, sres);
    const auto term = xa_air_blk_term(blk);
    const auto tedges = al_if(al_is_null(term), [&]() { return nullptr; }, [&]() { return xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, nullptr); });
    const auto r1 = xa_air_v_alloc_prop_edges(tedges, uout, blocks, uin_m, rem_wl, rem_iwl, ordered_vars);
    return xa_air_v_alloc_df_loop(
      al_nth(int64_t{1}, r1),
      al_nth(int64_t{2}, r1),
      blocks,
      blkidx,
      rstack_m,
      al_head(r1),
      valtbl,
      data_map,
      fn_map,
      priv_p,
      ordered_vars
    );
  }
}

/// Identifies function-exiting terminators (ret, trap, h.catch-ret, tailcalls) where untagged allocs are forbidden.
[[nodiscard]] AlVal xa_air_v_alloc_exit_term_p(auto top) {
  return al_or(
    al_equal(top, "ret"),
    [&]() -> AlVal {
      return al_or(
        al_equal(top, "trap"),
        [&]() -> AlVal {
          return al_or(al_equal(top, "h.catch-ret"), [&]() -> AlVal { return xa_air_v_tailcall_op_p(top); });
        }
      );
    }
  );
}

/// Emits final allocation-initialization and untagged-pointer diagnostics across all blocks.
[[nodiscard]] AlVal xa_air_v_alloc_emit_blks(auto blocks, auto b, auto nb, auto rpo_num, auto rstack_m, auto uin_m, auto valtbl, auto data_map, auto fn_map, auto priv_p, auto ordered_vars, auto fn_name, auto errs) {
  if (b >= nb) {
    return errs;
  } else {
    const auto blk = xa_air_v_blk_at(blocks, b);
    const auto bname = xa_air_blk_name(blk);
    const auto insts = xa_air_blk_insts(blk);
    const auto rh = xa_sb_get(b, rstack_m);
    const auto rstk = al_if(al_is_null(rh), [&]() { return nullptr; }, [&]() { return al_tail(rh); });
    const auto ui = [&]() -> AlVal {
      if (!(al_truthy(xa_sb_has_p(b, rpo_num)))) {
        return AlMap{};
      } else {
        const auto h = xa_sb_get(b, uin_m);
        if (al_is_null(h)) {
          return AlMap{};
        } else {
          return al_tail(h);
        }
      }
    }();
    const auto sres = xa_air_v_step_alloc_insts(
      insts,
      int64_t{0},
      xa_air_v_ninsts(insts),
      rstk,
      ui,
      valtbl,
      data_map,
      fn_map,
      priv_p,
      ordered_vars,
      true,
      fn_name,
      bname,
      errs
    );
    const auto uout = al_nth(int64_t{1}, sres);
    const auto e1 = al_nth(int64_t{2}, sres);
    const auto term = xa_air_blk_term(blk);
    if ((!al_is_null(term)) &&
      al_truthy(xa_air_v_alloc_exit_term_p(al_str(xa_air_term_op(term)))) &&
      (al_len(uout) > int64_t{0})) {
      return xa_air_v_alloc_emit_blks(
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        rpo_num,
        rstack_m,
        uin_m,
        valtbl,
        data_map,
        fn_map,
        priv_p,
        ordered_vars,
        fn_name,
        xa_air_v_emit_untagged_errs(
          ordered_vars,
          uout,
          al_cat(" not tagged with l.tag before ", al_str(xa_air_term_op(term))),
          fn_name,
          bname,
          xa_air_term_src(term),
          e1
        )
      );
    } else {
      return xa_air_v_alloc_emit_blks(
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        rpo_num,
        rstack_m,
        uin_m,
        valtbl,
        data_map,
        fn_map,
        priv_p,
        ordered_vars,
        fn_name,
        e1
      );
    }
  }
}

/// Seeds the entry block's Rule P1 live-pointer set with any ptr-typed function or entry-block parameters.
[[nodiscard]] AlVal xa_air_v_seed_ptr_params(auto params, auto valtbl, auto acc) {
  if (al_is_null(params)) {
    return acc;
  } else {
    const auto p = al_head(params);
    const auto nm = xa_air_v_param_name(p);
    const auto ty = xa_air_v_param_type(p);
    const auto vty = xa_air_v_val_type(nm, valtbl);
    const auto nacc = al_if((al_truthy(xa_air_v_type_is_p(ty, "ptr")) || al_truthy(xa_air_v_type_is_p(vty, "ptr"))), [&]() { return xa_sb_put(nm, true, acc); }, [&]() { return acc; });
    return xa_air_v_seed_ptr_params(al_tail(params), valtbl, nacc);
  }
}

/// Runs Rule P1 safepoint checking and/or l.alloc -> init -> l.tag verification as gated by flags.
[[nodiscard]] AlVal xa_air_v_check_p1_and_alloc_ext(auto fn, auto rpo_num, auto rstack_m, auto data_map, auto fn_map, auto priv_p, auto ordered_vars, auto do_p1, auto do_alloc, auto errs) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = xa_air_v_nblks(blocks);
  const auto blkidx = xa_air_fn_blkidx(fn);
  const auto valtbl = xa_air_fn_valtbl(fn);
  const auto fn_name = xa_air_fn_name(fn);
  const auto e1 = [&]() -> AlVal {
    if (al_is_null(do_p1)) {
      return errs;
    } else {
      const auto p1_b0_in0 = xa_air_v_seed_ptr_params(xa_air_fn_params(fn), valtbl, AlMap{});
      const auto p1_b0_in = [&]() -> AlVal {
        if (nb > int64_t{0}) {
          return xa_air_v_seed_ptr_params(
            xa_air_blk_params(xa_air_v_blk_at(blocks, int64_t{0})),
            valtbl,
            p1_b0_in0
          );
        } else {
          return p1_b0_in0;
        }
      }();
      const auto p1res = xa_air_v_p1_df_loop(
        al_list(int64_t{0}),
        xa_sb_put(int64_t{0}, true, AlMap{}),
        blocks,
        blkidx,
        rstack_m,
        xa_sb_put(int64_t{0}, p1_b0_in, AlMap{}),
        xa_sb_put(int64_t{0}, AlMap{}, AlMap{}),
        fn_map,
        priv_p,
        ordered_vars
      );
      return xa_air_v_p1_emit_blks(
        blocks,
        int64_t{0},
        nb,
        rpo_num,
        rstack_m,
        al_head(p1res),
        al_tail(p1res),
        blkidx,
        fn_map,
        priv_p,
        ordered_vars,
        fn_name,
        errs
      );
    }
  }();
  if (al_is_null(do_alloc)) {
    return e1;
  } else {
    const auto uin_m = xa_air_v_alloc_df_loop(
      al_list(int64_t{0}),
      xa_sb_put(int64_t{0}, true, AlMap{}),
      blocks,
      blkidx,
      rstack_m,
      xa_sb_put(int64_t{0}, AlMap{}, AlMap{}),
      valtbl,
      data_map,
      fn_map,
      priv_p,
      ordered_vars
    );
    return xa_air_v_alloc_emit_blks(
      blocks,
      int64_t{0},
      nb,
      rpo_num,
      rstack_m,
      uin_m,
      valtbl,
      data_map,
      fn_map,
      priv_p,
      ordered_vars,
      fn_name,
      e1
    );
  }
}

/// Runs both Rule P1 and allocation-lifecycle verification unconditionally on a function.
[[nodiscard]] AlVal xa_air_v_check_p1_and_alloc(auto fn, auto rpo_num, auto rstack_m, auto fn_map, auto priv_p, auto ordered_vars, auto errs) {
  return xa_air_v_check_p1_and_alloc_ext(
    fn,
    rpo_num,
    rstack_m,
    AlMap{},
    fn_map,
    priv_p,
    ordered_vars,
    true,
    true,
    errs
  );
}

/// Tests whether an SSA variable or its h.refine root has been consumed by an in-place reuse op.
[[nodiscard]] AlVal xa_air_v_var_consumed_p(auto vn, auto consumed, auto valtbl, auto blocks) {
  const auto root = xa_air_v_refine_root(vn, valtbl, blocks, AlMap{}, int64_t{0});
  return al_or(xa_sb_has_p(vn, consumed), [&]() -> AlVal { return xa_sb_has_p(root, consumed); });
}

/// Emits diagnostics when an instruction or terminator reads a value already consumed by a reuse op.
[[nodiscard]] AlVal xa_air_v_check_consumed_vars(auto vars, auto consumed, auto valtbl, auto blocks, auto emit_p, auto fn_name, auto blk_name, auto src, auto errs) {
  if (al_is_null(emit_p) || al_is_null(vars)) {
    return errs;
  } else {
    const auto vn = al_head(vars);
    if (al_is_null(xa_air_v_var_consumed_p(vn, consumed, valtbl, blocks))) {
      return xa_air_v_check_consumed_vars(
        al_tail(vars),
        consumed,
        valtbl,
        blocks,
        emit_p,
        fn_name,
        blk_name,
        src,
        errs
      );
    } else {
      return xa_air_v_check_consumed_vars(
        al_tail(vars),
        consumed,
        valtbl,
        blocks,
        emit_p,
        fn_name,
        blk_name,
        src,
        xa_air_v_push_err(
          errs,
          fn_name,
          blk_name,
          src,
          al_cat("Use of consumed value ", al_cat(al_str(vn), " after reuse op"))
        )
      );
    }
  }
}

/// Increments root SSA use counts for each variable operand after resolving through h.refine chains.
[[nodiscard]] AlVal xa_air_v_inc_use_vars(auto vars, auto valtbl, auto blocks, auto uses_m) {
  if (al_is_null(vars)) {
    return uses_m;
  } else {
    const auto root = xa_air_v_refine_root(al_head(vars), valtbl, blocks, AlMap{}, int64_t{0});
    const auto cur = xa_sb_get_val(root, uses_m);
    const auto nuses = xa_sb_put(
      root,
      al_if(al_is_null(cur), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(cur, int64_t{1}); }),
      uses_m
    );
    return xa_air_v_inc_use_vars(al_tail(vars), valtbl, blocks, nuses);
  }
}

/// Tallies non-h.refine root SSA uses across all instructions in a block for single-use uniqueness checks.
[[nodiscard]] AlVal xa_air_v_count_uses_insts(auto insts, auto i, auto n, auto valtbl, auto blocks, auto uses_m) {
  if (i >= n) {
    return uses_m;
  } else {
    const auto inst = xa_air_v_inst_at(insts, i);
    const auto opstr = al_str(xa_air_inst_op(inst));
    const auto nuses = al_if(al_equal(opstr, "h.refine"), [&]() { return uses_m; }, [&]() { return xa_air_v_inc_use_vars(xa_air_v_inst_vars(inst), valtbl, blocks, uses_m); });
    return xa_air_v_count_uses_insts(insts, al_fx_add(i, int64_t{1}), n, valtbl, blocks, nuses);
  }
}

/// Computes total root SSA use counts across all blocks' instructions and terminators in a function.
[[nodiscard]] AlVal xa_air_v_count_fn_uses(auto blocks, auto b, auto nb, auto valtbl, auto uses_m) {
  if (b >= nb) {
    return uses_m;
  } else {
    const auto blk = xa_air_v_blk_at(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto u1 = xa_air_v_count_uses_insts(
      insts,
      int64_t{0},
      xa_air_v_ninsts(insts),
      valtbl,
      blocks,
      uses_m
    );
    const auto term = xa_air_blk_term(blk);
    const auto u2 = al_if(al_is_null(term), [&]() { return u1; }, [&]() { return xa_air_v_inc_use_vars(xa_air_v_term_vars(term), valtbl, blocks, u1); });
    return xa_air_v_count_fn_uses(blocks, al_fx_add(b, int64_t{1}), nb, valtbl, u2);
  }
}

/// Verifies consuming reuse ops (unique non-constant single-use operand, no same-inst reuse) and tracks consumed roots.
[[nodiscard]] AlVal xa_air_v_step_consume_insts(auto insts, auto i, auto n, auto rstk, auto consumed, auto valtbl, auto blocks, auto blkidx, auto uses_m, auto emit_p, auto fn_name, auto blk_name, auto errs, auto houts) {
  if (i >= n) {
    return al_list(rstk, consumed, errs, houts);
  } else {
    const auto inst = xa_air_v_inst_at(insts, i);
    const auto op = xa_air_inst_op(inst);
    const auto opstr = al_str(op);
    const auto flags = xa_air_v_op_flags(xa_air_op_info(op));
    const auto args = xa_air_inst_args(inst);
    const auto dsts = xa_air_inst_dsts(inst);
    const auto src = xa_air_inst_src(inst);
    const auto e1 = xa_air_v_check_consumed_vars(
      xa_air_v_inst_vars(inst),
      consumed,
      valtbl,
      blocks,
      emit_p,
      fn_name,
      blk_name,
      src,
      errs
    );
    const auto is_cons = xa_air_v_is_consuming_p(inst);
    const auto cargs = [&]() -> AlVal {
      if ((al_equal(opstr, "call.rt") ||
          al_equal(opstr, "tailcall.rt") ||
          al_equal(opstr, "call") ||
          al_equal(opstr, "call.u") ||
          al_equal(opstr, "tailcall")) &&
        al_is_pair(args) &&
        al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-sym"))) {
        return al_tail(args);
      } else {
        return args;
      }
    }();
    const auto e2 = [&]() -> AlVal {
      if (al_truthy(emit_p) && al_truthy(is_cons)) {
        if (al_is_pair(cargs) && al_eq(xa_air_v_op_tag(al_head(cargs)), al_sym("var"))) {
          const auto xnm = xa_air_v_op_arg1(al_head(cargs));
          const auto ea = [&]() -> AlVal {
            if (al_truthy(xa_air_v_chain_has_fact_loop(xnm, "unique", valtbl, blocks, AlMap{}, int64_t{0})) &&
              al_is_null(xa_air_v_val_const_origin_loop(xnm, valtbl, blocks, AlMap{}, int64_t{0}))) {
              return e1;
            } else {
              return xa_air_v_push_err(
                e1,
                fn_name,
                blk_name,
                src,
                al_cat("Consuming reuse op requires unique non-constant operand on ", al_str(xnm))
              );
            }
          }();
          const auto rest_vars = xa_air_v_collect_vars_wl(al_tail(cargs), nullptr);
          const auto eb = [&]() -> AlVal {
            if (al_truthy(xa_air_v_in_list_p(xnm, rest_vars))) {
              return xa_air_v_push_err(
                ea,
                fn_name,
                blk_name,
                src,
                al_cat("Consumed value ", al_cat(al_str(xnm), " reused in same instruction args"))
              );
            } else {
              return ea;
            }
          }();
          const auto root = xa_air_v_refine_root(xnm, valtbl, blocks, AlMap{}, int64_t{0});
          const auto uc = [&]() -> AlVal {
            const auto u = xa_sb_get_val(root, uses_m);
            if (al_is_null(u)) {
              return int64_t{0};
            } else {
              return u;
            }
          }();
          if (uc > int64_t{1}) {
            return xa_air_v_push_err(
              eb,
              fn_name,
              blk_name,
              src,
              al_cat("Consuming reuse op requires single-use unique operand on ", al_cat(al_str(xnm), al_cat(" (uses=", al_cat(al_str(uc), ")"))))
            );
          } else {
            return eb;
          }
        } else {
          return xa_air_v_push_err(
            e1,
            fn_name,
            blk_name,
            src,
            "Consuming reuse op requires var as first operand"
          );
        }
      } else {
        return e1;
      }
    }();
    const auto c1 = xa_air_v_set_del_dsts(dsts, consumed);
    const auto c2 = [&]() -> AlVal {
      if (al_truthy(is_cons) &&
        al_is_pair(cargs) &&
        al_eq(xa_air_v_op_tag(al_head(cargs)), al_sym("var"))) {
        const auto xnm = xa_air_v_op_arg1(al_head(cargs));
        const auto root = xa_air_v_refine_root(xnm, valtbl, blocks, AlMap{}, int64_t{0});
        return xa_sb_put(root, true, xa_sb_put(xnm, true, c1));
      } else {
        return c1;
      }
    }();
    const auto cf = xa_air_v_stack_catch_frame(rstk);
    const auto nh1 = [&]() -> AlVal {
      if ((!al_is_null(cf)) &&
        (!(al_is_null(al_nth(int64_t{1}, cf)))) &&
        al_truthy(xa_air_v_any_call_op_p(opstr))) {
        return al_cons(al_list(al_list(al_list(al_nth(int64_t{1}, cf), nullptr, true)), c2), houts);
      } else {
        return houts;
      }
    }();
    if ((!((flags & int64_t{128}) == int64_t{0})) || al_equal(opstr, "h.catch.enter")) {
      const auto hes = xa_air_v_inst_handler_edges_args(args, blkidx, nullptr);
      const auto hid = al_if(al_is_pair(hes), [&]() { return al_head(al_head(hes)); }, [&]() { return nullptr; });
      return xa_air_v_step_consume_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        al_cons(al_list(al_sym("catch"), hid, int64_t{0}, int64_t{0}), rstk),
        c2,
        valtbl,
        blocks,
        blkidx,
        uses_m,
        emit_p,
        fn_name,
        blk_name,
        e2,
        al_cons(al_list(hes, c2), nh1)
      );
    } else if ((!((flags & int64_t{256}) == int64_t{0})) || al_equal(opstr, "h.catch.exit")) {
      const auto nr = [&]() -> AlVal {
        if (al_is_pair(rstk) &&
          al_is_pair(al_head(rstk)) &&
          al_eq(al_head(al_head(rstk)), al_sym("catch"))) {
          return al_tail(rstk);
        } else {
          return rstk;
        }
      }();
      return xa_air_v_step_consume_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        nr,
        c2,
        valtbl,
        blocks,
        blkidx,
        uses_m,
        emit_p,
        fn_name,
        blk_name,
        e2,
        nh1
      );
    } else if ((!((flags & int64_t{32}) == int64_t{0})) || al_equal(opstr, "h.arena.enter")) {
      return xa_air_v_step_consume_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        al_cons(al_sym("arena"), rstk),
        c2,
        valtbl,
        blocks,
        blkidx,
        uses_m,
        emit_p,
        fn_name,
        blk_name,
        e2,
        nh1
      );
    } else if ((!((flags & int64_t{64}) == int64_t{0})) || al_equal(opstr, "h.arena.exit")) {
      const auto nr = al_if((al_is_pair(rstk) && al_eq(al_head(rstk), al_sym("arena"))), [&]() { return al_tail(rstk); }, [&]() { return rstk; });
      return xa_air_v_step_consume_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        nr,
        c2,
        valtbl,
        blocks,
        blkidx,
        uses_m,
        emit_p,
        fn_name,
        blk_name,
        e2,
        nh1
      );
    } else {
      return xa_air_v_step_consume_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        rstk,
        c2,
        valtbl,
        blocks,
        blkidx,
        uses_m,
        emit_p,
        fn_name,
        blk_name,
        e2,
        nh1
      );
    }
  }
}

/// Propagates consumed-value status from CFG edge arguments to successor block parameters.
[[nodiscard]] AlVal xa_air_v_consume_edge_params(auto arg_ops, auto params, auto cout, auto valtbl, auto blocks, auto acc) {
  if (al_is_null(arg_ops) || al_is_null(params)) {
    return acc;
  } else {
    const auto aop = al_head(arg_ops);
    const auto pname = xa_air_v_param_name(al_head(params));
    if (al_eq(xa_air_v_op_tag(aop), al_sym("var")) &&
      al_truthy(xa_air_v_var_consumed_p(xa_air_v_op_arg1(aop), cout, valtbl, blocks))) {
      return xa_air_v_consume_edge_params(
        al_tail(arg_ops),
        al_tail(params),
        cout,
        valtbl,
        blocks,
        xa_sb_put(pname, true, acc)
      );
    } else {
      return xa_air_v_consume_edge_params(
        al_tail(arg_ops),
        al_tail(params),
        cout,
        valtbl,
        blocks,
        acc
      );
    }
  }
}

/// Propagates the may-be-consumed value set along outgoing CFG edges, enqueuing successors on growth.
[[nodiscard]] AlVal xa_air_v_consume_prop(auto edges, auto cout, auto blocks, auto cin_m, auto wl, auto in_wl, auto valtbl, auto ordered_vars) {
  if (al_is_null(edges)) {
    return al_list(cin_m, wl, in_wl);
  } else {
    const auto ed = al_head(edges);
    const auto tb = al_head(ed);
    const auto arg_ops = al_nth(int64_t{1}, ed);
    const auto tparams = xa_air_blk_params(xa_air_v_blk_at(blocks, tb));
    const auto cclean = xa_air_v_set_del_params(tparams, cout);
    const auto edge_c = xa_air_v_consume_edge_params(arg_ops, tparams, cout, valtbl, blocks, cclean);
    const auto old_h = xa_sb_get(tb, cin_m);
    const auto new_c = al_if(al_is_null(old_h), [&]() { return edge_c; }, [&]() { return xa_air_v_set_union(al_tail(old_h), edge_c, ordered_vars); });
    const auto changed = al_or(
      al_is_null(old_h),
      [&]() -> AlVal {
        return xa_air_v_set_grew_p(al_tail(old_h), new_c);
      }
    );
    const auto wp = al_if(al_truthy(changed), [&]() { return xa_air_v_wl_push(tb, wl, in_wl); }, [&]() { return al_cons(wl, in_wl); });
    return xa_air_v_consume_prop(
      al_tail(edges),
      cout,
      blocks,
      xa_sb_put(tb, new_c, cin_m),
      al_head(wp),
      al_tail(wp),
      valtbl,
      ordered_vars
    );
  }
}

/// Propagates mid-block consumed sets to catch handler targets along exception edges.
[[nodiscard]] AlVal xa_air_v_consume_prop_handlers(auto houts, auto blocks, auto cin_m, auto wl, auto in_wl, auto valtbl, auto ordered_vars) {
  if (al_is_null(houts)) {
    return al_list(cin_m, wl, in_wl);
  } else {
    const auto ho = al_head(houts);
    const auto res = xa_air_v_consume_prop(
      al_head(ho),
      al_nth(int64_t{1}, ho),
      blocks,
      cin_m,
      wl,
      in_wl,
      valtbl,
      ordered_vars
    );
    return xa_air_v_consume_prop_handlers(
      al_tail(houts),
      blocks,
      al_head(res),
      al_nth(int64_t{1}, res),
      al_nth(int64_t{2}, res),
      valtbl,
      ordered_vars
    );
  }
}

/// Forward fixpoint dataflow computing may-be-consumed SSA values across all reachable blocks.
[[nodiscard]] AlVal xa_air_v_consume_df_loop(auto wl, auto in_wl, auto blocks, auto blkidx, auto rstack_m, auto cin_m, auto valtbl, auto ordered_vars) {
  if (al_is_null(wl)) {
    return cin_m;
  } else {
    const auto b = al_head(wl);
    const auto rem_wl = al_tail(wl);
    const auto rem_iwl = xa_air_v_set_del(b, in_wl);
    const auto rh = xa_sb_get(b, rstack_m);
    const auto rstk = al_if(al_is_null(rh), [&]() { return nullptr; }, [&]() { return al_tail(rh); });
    const auto blk = xa_air_v_blk_at(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto ci = [&]() -> AlVal {
      const auto h = xa_sb_get(b, cin_m);
      if (al_is_null(h)) {
        return AlMap{};
      } else {
        return al_tail(h);
      }
    }();
    const auto sres = xa_air_v_step_consume_insts(
      insts,
      int64_t{0},
      xa_air_v_ninsts(insts),
      rstk,
      ci,
      valtbl,
      blocks,
      blkidx,
      nullptr,
      nullptr,
      nullptr,
      nullptr,
      nullptr,
      nullptr
    );
    const auto orstk = al_head(sres);
    const auto cout = al_nth(int64_t{1}, sres);
    const auto houts0 = al_nth(int64_t{3}, sres);
    const auto term = xa_air_blk_term(blk);
    const auto cf = xa_air_v_stack_catch_frame(orstk);
    const auto houts = [&]() -> AlVal {
      if ((!al_is_null(term)) &&
        (!al_is_null(cf)) &&
        (!(al_is_null(al_nth(int64_t{1}, cf)))) &&
        al_equal(al_str(xa_air_term_op(term)), "h.catch-ret")) {
        return al_cons(al_list(al_list(al_list(al_nth(int64_t{1}, cf), nullptr, true)), cout), houts0);
      } else {
        return houts0;
      }
    }();
    const auto tedges = al_if(al_is_null(term), [&]() { return nullptr; }, [&]() { return xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, nullptr); });
    const auto p1 = xa_air_v_consume_prop(
      tedges,
      cout,
      blocks,
      cin_m,
      rem_wl,
      rem_iwl,
      valtbl,
      ordered_vars
    );
    const auto p2 = xa_air_v_consume_prop_handlers(
      houts,
      blocks,
      al_head(p1),
      al_nth(int64_t{1}, p1),
      al_nth(int64_t{2}, p1),
      valtbl,
      ordered_vars
    );
    return xa_air_v_consume_df_loop(
      al_nth(int64_t{1}, p2),
      al_nth(int64_t{2}, p2),
      blocks,
      blkidx,
      rstack_m,
      al_head(p2),
      valtbl,
      ordered_vars
    );
  }
}

/// Emits final use-after-consume and reuse-precondition diagnostics across all blocks.
[[nodiscard]] AlVal xa_air_v_consume_emit_blks(auto blocks, auto b, auto nb, auto rpo_num, auto rstack_m, auto cin_m, auto valtbl, auto blkidx, auto uses_m, auto fn_name, auto errs) {
  if (b >= nb) {
    return errs;
  } else {
    const auto blk = xa_air_v_blk_at(blocks, b);
    const auto bname = xa_air_blk_name(blk);
    const auto insts = xa_air_blk_insts(blk);
    const auto rh = xa_sb_get(b, rstack_m);
    const auto rstk = al_if(al_is_null(rh), [&]() { return nullptr; }, [&]() { return al_tail(rh); });
    const auto ci = [&]() -> AlVal {
      if (!(al_truthy(xa_sb_has_p(b, rpo_num)))) {
        return AlMap{};
      } else {
        const auto h = xa_sb_get(b, cin_m);
        if (al_is_null(h)) {
          return AlMap{};
        } else {
          return al_tail(h);
        }
      }
    }();
    const auto sres = xa_air_v_step_consume_insts(
      insts,
      int64_t{0},
      xa_air_v_ninsts(insts),
      rstk,
      ci,
      valtbl,
      blocks,
      blkidx,
      uses_m,
      true,
      fn_name,
      bname,
      errs,
      nullptr
    );
    const auto cout = al_nth(int64_t{1}, sres);
    const auto e1 = al_nth(int64_t{2}, sres);
    const auto term = xa_air_blk_term(blk);
    const auto e2 = [&]() -> AlVal {
      if (al_is_null(term)) {
        return e1;
      } else {
        return xa_air_v_check_consumed_vars(
          xa_air_v_term_vars(term),
          cout,
          valtbl,
          blocks,
          true,
          fn_name,
          bname,
          xa_air_term_src(term),
          e1
        );
      }
    }();
    return xa_air_v_consume_emit_blks(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      rpo_num,
      rstack_m,
      cin_m,
      valtbl,
      blkidx,
      uses_m,
      fn_name,
      e2
    );
  }
}

/// Runs consume-on-reuse dataflow and error emission using a precomputed root use-count map.
[[nodiscard]] AlVal xa_air_v_check_consume_uses(auto fn, auto rpo_num, auto rstack_m, auto ordered_vars, auto uses_m, auto errs) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = xa_air_v_nblks(blocks);
  const auto blkidx = xa_air_fn_blkidx(fn);
  const auto valtbl = xa_air_fn_valtbl(fn);
  const auto fn_name = xa_air_fn_name(fn);
  const auto cin_m = xa_air_v_consume_df_loop(
    al_list(int64_t{0}),
    xa_sb_put(int64_t{0}, true, AlMap{}),
    blocks,
    blkidx,
    rstack_m,
    xa_sb_put(int64_t{0}, AlMap{}, AlMap{}),
    valtbl,
    ordered_vars
  );
  return xa_air_v_consume_emit_blks(
    blocks,
    int64_t{0},
    nb,
    rpo_num,
    rstack_m,
    cin_m,
    valtbl,
    blkidx,
    uses_m,
    fn_name,
    errs
  );
}

/// Counts root SSA uses and runs full consume-on-reuse verification on a function.
[[nodiscard]] AlVal xa_air_v_check_consume(auto fn, auto rpo_num, auto rstack_m, auto ordered_vars, auto errs) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = xa_air_v_nblks(blocks);
  const auto valtbl = xa_air_fn_valtbl(fn);
  const auto uses_m = xa_air_v_count_fn_uses(blocks, int64_t{0}, nb, valtbl, AlMap{});
  return xa_air_v_check_consume_uses(fn, rpo_num, rstack_m, ordered_vars, uses_m, errs);
}

/// Self-test helper verifying expected byte offsets and non-scanned flags for M4a privileged TC slots.
[[nodiscard]] AlVal xa_air_m4a_check_tc_slots(auto slots, auto errs) {
  if (al_is_null(slots)) {
    return errs;
  } else {
    const auto s = al_head(slots);
    const auto nm = al_head(s);
    const auto off = al_nth(int64_t{1}, s);
    const auto info = xa_air_tc_slot_info(nm);
    const auto e1 = al_if((al_is_pair(info) && al_equal(al_head(info), off) && al_is_null(al_nth(int64_t{1}, info))), [&]() { return errs; }, [&]() { return al_cons(al_cat("tc-slot mismatch: ", nm), errs); });
    return xa_air_m4a_check_tc_slots(al_tail(slots), e1);
  }
}

/// Self-test helper asserting that every negative AIR test case parses cleanly but fails verification.
[[nodiscard]] AlVal xa_air_m4a_check_reject_all(auto cases, auto priv_opt, auto errs) {
  if (al_is_null(cases)) {
    return errs;
  } else {
    const auto c = al_head(cases);
    const auto tag = al_head(c);
    const auto src = al_nth(int64_t{1}, c);
    const auto pr = xa_air_parse_str(src);
    const auto e1 = [&]() -> AlVal {
      if (al_is_null(al_head(pr))) {
        return al_cons(al_cat(tag, ": parse failed"), errs);
      } else {
        const auto vr = xa_air_verify_mod_opts(al_tail(pr), priv_opt);
        if (al_is_null(al_head(vr))) {
          return errs;
        } else {
          return al_cons(al_cat(tag, ": expected reject, got pass"), errs);
        }
      }
    }();
    return xa_air_m4a_check_reject_all(al_tail(cases), priv_opt, e1);
  }
}

/// Self-test helper asserting that every positive AIR test case parses and passes verification cleanly.
[[nodiscard]] AlVal xa_air_m4a_check_pass_all(auto cases, auto priv_opt, auto errs) {
  if (al_is_null(cases)) {
    return errs;
  } else {
    const auto c = al_head(cases);
    const auto tag = al_head(c);
    const auto src = al_nth(int64_t{1}, c);
    const auto pr = xa_air_parse_str(src);
    const auto e1 = [&]() -> AlVal {
      if (al_is_null(al_head(pr))) {
        return al_cons(xa_cat3(tag, ": parse failed: ", al_str(al_tail(pr))), errs);
      } else {
        const auto vr = xa_air_verify_mod_opts(al_tail(pr), priv_opt);
        if (al_truthy(al_head(vr))) {
          return errs;
        } else {
          return al_cons(xa_cat3(tag, ": expected pass, got ", al_str(al_nth(int64_t{1}, vr))), errs);
        }
      }
    }();
    return xa_air_m4a_check_pass_all(al_tail(cases), priv_opt, e1);
  }
}

/// Self-test helper asserting that every malformed AIR test case is rejected by the parser.
[[nodiscard]] AlVal xa_air_m4a_check_parse_reject(auto cases, auto errs) {
  if (al_is_null(cases)) {
    return errs;
  } else {
    const auto c = al_head(cases);
    const auto tag = al_head(c);
    const auto src = al_nth(int64_t{1}, c);
    const auto pr = xa_air_parse_str(src);
    const auto e1 = al_if(al_is_null(al_head(pr)), [&]() { return errs; }, [&]() { return al_cons(al_cat(tag, ": expected parse reject, got pass"), errs); });
    return xa_air_m4a_check_parse_reject(al_tail(cases), e1);
  }
}

/// True when some verifier error string in `vr-errs` contains `needle`.
[[nodiscard]] AlVal xa_air_m4a_errs_have_p(auto vr_errs, auto needle) {
  if (!al_is_pair(vr_errs)) {
    return nullptr;
  } else if (al_is_str(al_head(vr_errs)) &&
    (al_string_find(al_head(vr_errs), needle, int64_t{0}) >= int64_t{0})) {
    return true;
  } else {
    return xa_air_m4a_errs_have_p(al_tail(vr_errs), needle);
  }
}

/// Self-test helper asserting each `(tag src needle)` case is rejected with an error containing `needle`, so an
/// unrelated rejection cannot mask a missing check.
[[nodiscard]] AlVal xa_air_m4a_check_reject_msg(auto cases, auto priv_opt, auto errs) {
  if (al_is_null(cases)) {
    return errs;
  } else {
    const auto c = al_head(cases);
    const auto tag = al_head(c);
    const auto pr = xa_air_parse_str(al_nth(int64_t{1}, c));
    const auto e1 = [&]() -> AlVal {
      if (al_is_null(al_head(pr))) {
        return al_cons(al_cat(tag, ": parse failed"), errs);
      } else {
        const auto vr = xa_air_verify_mod_opts(al_tail(pr), priv_opt);
        if (al_truthy(al_head(vr))) {
          return al_cons(al_cat(tag, ": expected reject, got pass"), errs);
        } else if (al_truthy(xa_air_m4a_errs_have_p(al_nth(int64_t{1}, vr), al_nth(int64_t{2}, c)))) {
          return errs;
        } else {
          return al_cons(xa_cat3(tag, ": rejected without the expected error: ", al_str(al_nth(int64_t{1}, vr))), errs);
        }
      }
    }();
    return xa_air_m4a_check_reject_msg(al_tail(cases), priv_opt, e1);
  }
}

/// Raw ptr moved through memory: unprivileged rejects at the access, privileged Rule P1 poisons the reload after a
/// safepoint, and a reload before any safepoint (or as a laundered i64) stays legal privileged runtime code.
[[nodiscard]] AlVal xa_air_m4a_ptr_mem_errs(auto errs) {
  const auto helper = "(func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))";
  const auto sig = "(func f ((x val)) -> (i64) (attrs (effects read write alloc move hp trap) (caps)) (block entry ((x val)) ";
  const auto via_mem = al_cat(sig, "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (_c val) (call helper x)) ", "(= (p2 ptr) (l.load (type ptr) x (i 8))) (= (w i64) (l.load (type i64) p2 (i 0))) (ret w)))");
  const auto neg_unpriv = al_list(
    al_list(
      "unpriv-ptr-through-memory",
      al_cat("(air-module m ", helper, " ", via_mem, ")"),
      "moves a raw ptr through memory"
    ),
    al_list(
      "unpriv-ptr-loadx",
      al_cat("(air-module m ", sig, "(= (q ptr) (l.loadx (type ptr) x (i 0) (i 8) (i 7))) ", "(= (w i64) (l.load (type i64) q (i 0))) (ret w))))"),
      "l.loadx moves a raw ptr"
    ),
    al_list(
      "unpriv-ptr-storex",
      al_cat("(air-module m ", sig, "(= (p ptr) (l.addr x)) (l.storex (type ptr) x (i 0) (i 8) (i 7) p) (ret (i 0)))))"),
      "l.storex moves a raw ptr"
    )
  );
  const auto neg_priv = al_list(
    al_list(
      "p1-ptr-through-memory",
      al_cat("(air-module m (attrs privileged) ", helper, " ", via_mem, ")"),
      "Rule P1 violation: ptr p2 used after a safepoint"
    ),
    al_list(
      "p1-ptr-through-memory-join",
      al_cat("(air-module m (attrs privileged) ", helper, " ", "(func f ((x val) (k i64)) -> (i64) (attrs (effects read write alloc move hp trap) (caps)) ", "(block entry ((x val) (k i64)) (= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) ", "(= (c b1) (l.eq k (i 0))) (br c sp nosp)) ", "(block sp () (= (_c val) (call helper x)) (jump j)) (block nosp () (jump j)) ", "(block j () (= (p2 ptr) (l.load (type ptr) x (i 8))) (= (w i64) (l.load (type i64) p2 (i 0))) (ret w))))"),
      "Rule P1 violation: ptr p2 used after a safepoint"
    )
  );
  const auto pos_priv = al_list(
    al_list(
      "p1-ptr-memory-before-safepoint",
      al_cat("(air-module m (attrs privileged) ", helper, " ", sig, "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (p2 ptr) (l.load (type ptr) x (i 8))) ", "(= (w i64) (l.load (type i64) p2 (i 0))) (= (_c val) (call helper x)) (ret w))))")
    ),
    al_list(
      "p1-ptr-memory-laundered-i64",
      al_cat("(air-module m (attrs privileged) ", helper, " ", sig, "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (_c val) (call helper x)) ", "(= (w i64) (l.load (type i64) x (i 8))) (ret w))))")
    )
  );
  return xa_air_m4a_check_pass_all(
    pos_priv,
    true,
    xa_air_m4a_check_reject_msg(
      neg_priv,
      true,
      xa_air_m4a_check_reject_msg(neg_unpriv, nullptr, errs)
    )
  );
}

/// Negative unprivileged-operation AIR cases.
[[nodiscard]] AlVal xa_air_m4a_neg_unpriv_cases() {
  return al_list(
    al_list(
      "unpriv-ptr-to-i64",
      "(air-module m (func f ((p ptr)) -> (i64) (attrs (effects) (caps)) (block entry ((p ptr)) (= (r i64) (l.ptr.to.i64 p)) (ret r))))"
    ),
    al_list(
      "unpriv-i64-to-ptr",
      "(air-module m (func f ((n i64)) -> (ptr) (attrs (effects) (caps)) (block entry ((n i64)) (= (p ptr) (l.i64.to.ptr n)) (ret p))))"
    ),
    al_list(
      "unpriv-ptr-add",
      "(air-module m (func f ((p ptr) (n i64)) -> (ptr) (attrs (effects) (caps)) (block entry ((p ptr) (n i64)) (= (r ptr) (l.ptr.add p n)) (ret r))))"
    ),
    al_list(
      "unpriv-val-from-i64",
      "(air-module m (func f ((n i64)) -> (val) (attrs (effects) (caps)) (block entry ((n i64)) (= (r val) (l.val.from.i64 n)) (ret r))))"
    ),
    al_list(
      "unpriv-hp-get",
      "(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.hp.get)) (ret r))))"
    ),
    al_list(
      "unpriv-hp-set",
      "(air-module m (func f ((n i64)) -> (i64) (attrs (effects hp) (caps)) (block entry ((n i64)) (l.hp.set n) (ret n))))"
    ),
    al_list(
      "unpriv-hl-get",
      "(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.hl.get)) (ret r))))"
    ),
    al_list(
      "unpriv-hl-set",
      "(air-module m (func f ((n i64)) -> (i64) (attrs (effects hp) (caps)) (block entry ((n i64)) (l.hl.set n) (ret n))))"
    ),
    al_list(
      "unpriv-fp-get",
      "(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.fp.get)) (ret r))))"
    ),
    al_list(
      "unpriv-sym-addr",
      "(air-module m (func f () -> (i64) (attrs (effects) (caps)) (block entry () (= (r i64) (l.sym.addr (sym rt_symtab))) (ret r))))"
    ),
    al_list(
      "unpriv-noguard",
      "(air-module m (func f ((n i64)) -> (i64) (attrs (effects) noguard (caps)) (block entry ((n i64)) (ret n))))"
    ),
    al_list(
      "unpriv-entry",
      "(air-module m (func f ((n i64)) -> (i64) (attrs (effects) (entry \"bad\") (caps)) (block entry ((n i64)) (ret n))))"
    ),
    al_list(
      "unpriv-entry-upper",
      "(air-module m (func f ((n i64)) -> (i64) (attrs (effects) (\"ENTRY\" \"foo\") (caps)) (block entry ((n i64)) (ret n))))"
    ),
    al_list(
      "unpriv-tc-caps-mask",
      "(air-module m (func f ((n i64)) -> (i64) (attrs (effects write) (caps)) (block entry ((n i64)) (l.tc.store caps-mask n) (ret n))))"
    ),
    al_list(
      "unpriv-tc-sandbox-store",
      "(air-module m (func f ((n i64)) -> (i64) (attrs (effects write) (caps)) (block entry ((n i64)) (l.tc.store sandbox n) (ret n))))"
    ),
    al_list(
      "unpriv-tc-sandbox-index",
      "(air-module m (func f ((n i64)) -> (i64) (attrs (effects read) (caps)) (block entry ((n i64)) (= (r i64) (l.tc.load sandbox n)) (ret r))))"
    ),
    al_list(
      "unpriv-tc-neg-idx",
      "(air-module m (func f ((v val)) -> (val) (attrs (effects write) (caps)) (block entry ((v val)) (l.tc.store extra-args (i -2) v) (ret v))))"
    ),
    al_list(
      "unpriv-tc-oob-idx",
      "(air-module m (func f () -> (val) (attrs (effects read) (caps)) (block entry () (= (v val) (l.tc.load extra-args (i 1024))) (ret v))))"
    ),
    al_list(
      "unpriv-tc-dyn-idx",
      "(air-module m (func f ((dyn_i i64)) -> (val) (attrs (effects read) (caps)) (block entry ((dyn_i i64)) (= (v val) (l.tc.load extra-args dyn_i)) (ret v))))"
    ),
    al_list(
      "unpriv-alloca",
      "(air-module m (func f () -> (ptr) (attrs (effects) (caps)) (block entry () (= (p ptr) (l.alloca (i 16))) (ret p))))"
    ),
    al_list(
      "unpriv-icache-flush",
      "(air-module m (func f ((a i64) (n i64)) -> (i64) (attrs (effects sync) (caps)) (block entry ((a i64) (n i64)) (l.icache.flush a n) (ret a))))"
    )
  );
}

/// Negative privileged-operation AIR cases. (part a).
[[nodiscard]] AlVal xa_air_m4a_neg_priv_cases_a() {
  return al_list(
    al_list(
      "p1-i64-to-ptr",
      "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (a i64)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (a i64))\n                      (= (p ptr) (l.i64.to.ptr a))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))"
    ),
    al_list(
      "p1-ptr-param",
      "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))"
    ),
    al_list(
      "p1-ptr-add-param",
      "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (p1 ptr) (l.ptr.add p (i 8)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p1 (i 0)))\n                      (ret w))))"
    ),
    al_list(
      "p1-load-ptr",
      "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (p1 ptr) (l.load ptr p (i 0)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p1 (i 0)))\n                      (ret w))))"
    ),
    al_list(
      "priv-tc-scalar-idx",
      "(air-module m (attrs privileged)\n                  (func f ((n i64)) -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ((n i64))\n                      (l.tc.store gc-minor-cnt (i 0) n)\n                      (ret n))))"
    ),
    al_list(
      "priv-tc-mv-oob",
      "(air-module m (attrs privileged)\n                  (func f () -> (val)\n                    (attrs (effects read) (caps))\n                    (block entry ()\n                      (= (v val) (l.tc.load val mv-roots (i 4)))\n                      (ret v))))"
    ),
    al_list(
      "bad-sym-addr-imm",
      "(air-module m (attrs privileged)\n                  (func f () -> (i64)\n                    (attrs (effects) (caps))\n                    (block entry ()\n                      (= (r i64) (l.sym.addr (i 42)))\n                      (ret r))))"
    ),
    al_list(
      "bad-ptr-to-i64",
      "(air-module m (attrs privileged)\n                  (func f ((a i64)) -> (i64)\n                    (attrs (effects) (caps))\n                    (block entry ((a i64))\n                      (= (r i64) (l.ptr.to.i64 a))\n                      (ret r))))"
    ),
    al_list(
      "bad-sys-arg-val",
      "(air-module m (attrs privileged)\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ((x val))\n                      (= (r i64) (l.sys write x))\n                      (ret r))))"
    ),
    al_list(
      "bad-sys-too-many",
      "(air-module m (attrs privileged)\n                  (func f ((a i64) (b i64) (c i64) (d i64) (e i64) (g i64) (extra i64)) -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ((a i64) (b i64) (c i64) (d i64) (e i64) (g i64) (extra i64))\n                      (= (r i64) (l.sys write a b c d e g extra))\n                      (ret r))))"
    ),
    al_list(
      "bad-sys-bogus",
      "(air-module m (attrs privileged)\n                  (func f () -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ()\n                      (= (r i64) (l.sys bogus_sys))\n                      (ret r))))"
    ),
    al_list(
      "bad-memcpy-arg",
      "(air-module m (attrs privileged)\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read write) (caps))\n                    (block entry ((p ptr))\n                      (l.memcpy p p p)\n                      (ret (i 0)))))"
    ),
    al_list(
      "bad-memcpy-val",
      "(air-module m (attrs privileged)\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read write) (caps))\n                    (block entry ((x val))\n                      (l.memcpy x x (i 4))\n                      (ret (i 0)))))"
    )
  );
}

/// Negative privileged-operation AIR cases. (part b).
[[nodiscard]] AlVal xa_air_m4a_neg_priv_cases_b() {
  return al_list(
    al_list(
      "bad-memset-arg",
      "(air-module m (attrs privileged)\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ((p ptr))\n                      (l.memset p p (i 8))\n                      (ret (i 0)))))"
    ),
    al_list(
      "bad-memset-data",
      "(air-module m (attrs privileged)\n                  (data d string \"abc\")\n                  (func f () -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ()\n                      (l.memset (data d) (i 65) (i 4))\n                      (ret (i 0)))))"
    ),
    al_list(
      "dup-entry-alias",
      "(air-module m (attrs privileged)\n                  (func f1 () -> (i64) (attrs (effects) (entry \"dup\")) (block entry () (ret (i 1))))\n                  (func f2 () -> (i64) (attrs (effects) (entry \"dup\")) (block entry () (ret (i 2)))))"
    ),
    al_list(
      "entry-fn-collision",
      "(air-module m (attrs privileged)\n                  (func foo () -> (i64) (attrs (effects)) (block entry () (ret (i 1))))\n                  (func bar () -> (i64) (attrs (effects) (entry \"foo\")) (block entry () (ret (i 2)))))"
    ),
    al_list(
      "entry-reserved-collision",
      "(air-module m (attrs privileged)\n                  (func f1 () -> (i64) (attrs (effects) (entry \"_start\")) (block entry () (ret (i 1)))))"
    ),
    al_list(
      "bad-alloca-zero",
      "(air-module m (attrs privileged)\n                  (func f () -> (ptr) (attrs (effects)) (block entry () (= (p ptr) (l.alloca (i 0))) (ret p))))"
    ),
    al_list(
      "bad-alloca-too-big",
      "(air-module m (attrs privileged)\n                  (func f () -> (ptr) (attrs (effects)) (block entry () (= (p ptr) (l.alloca (i 99999))) (ret p))))"
    ),
    al_list(
      "bad-alloca-dyn",
      "(air-module m (attrs privileged)\n                  (func f ((n i64)) -> (ptr) (attrs (effects)) (block entry ((n i64)) (= (p ptr) (l.alloca n)) (ret p))))"
    ),
    al_list(
      "bad-alloca-dst-i64",
      "(air-module m (attrs privileged)\n                  (func f () -> (i64) (attrs (effects)) (block entry () (= (p i64) (l.alloca (i 16))) (ret p))))"
    ),
    al_list(
      "bad-icache-arg0-ptr",
      "(air-module m (attrs privileged)\n                  (func f ((p ptr) (n i64)) -> (i64) (attrs (effects sync)) (block entry ((p ptr) (n i64)) (l.icache.flush p n) (ret n))))"
    ),
    al_list(
      "bad-icache-no-sync",
      "(air-module m (attrs privileged)\n                  (func f ((a i64) (n i64)) -> (i64) (attrs (effects)) (block entry ((a i64) (n i64)) (l.icache.flush a n) (ret a))))"
    ),
    al_list(
      "p1-alloca-across-call",
      "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val))\n                      (= (p ptr) (l.alloca (i 16)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))"
    )
  );
}

/// Negative privileged-operation AIR cases.
[[nodiscard]] AlVal xa_air_m4a_neg_priv_cases() {
  return al_append(xa_air_m4a_neg_priv_cases_a(), xa_air_m4a_neg_priv_cases_b());
}

/// Malformed data-declaration AIR cases.
[[nodiscard]] AlVal xa_air_m4a_bad_data_parse_cases() {
  return al_list(
    al_list(
      "bad-bytes-int",
      "(air-module m (data b bytes 123) (func f () -> () (attrs (effects)) (block entry () (ret))))"
    ),
    al_list(
      "bad-bytes-300",
      "(air-module m (data b bytes (300)) (func f () -> () (attrs (effects)) (block entry () (ret))))"
    ),
    al_list(
      "bad-raw-sym",
      "(air-module m (data r raw bad_sym) (func f () -> () (attrs (effects)) (block entry () (ret))))"
    )
  );
}

/// Negative R1 allocation and vector AIR cases. (part a).
[[nodiscard]] AlVal xa_air_m4a_r1_neg_cases_a() {
  return al_list(
    al_list(
      "r1-3a-fill-raw-pair",
      "(air-module t_af\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (i 1)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
    ),
    al_list(
      "r1-3a-fill-raw-vec",
      "(air-module t_af_vec\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 65536) (i 16777320) (i 1)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
    ),
    al_list(
      "r1-3b-dyn-sz-const-hdr",
      "(air-module t_af2\n                  (func f ((n i64)) -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ((n i64))\n                      (= (p ptr) (l.alloc n (i 6152)))\n                      (l.store.wb (type val) p (i 8) nil)\n                      (l.store.wb (type val) p (i 16) nil)\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
    ),
    al_list(
      "r1-3b-fill-dyn-sz-const-hdr",
      "(air-module t_af2b\n                  (func f ((n i64)) -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ((n i64))\n                      (= (p ptr) (l.alloc.fill n (i 6152) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
    ),
    al_list(
      "r1-3c-dyn-hdr-unpriv",
      "(air-module t_af3\n                  (func f ((h i64)) -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ((h i64))\n                      (= (p ptr) (l.alloc (i 24) h))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
    ),
    al_list(
      "r1-7-vmovemask-bad-imm-type",
      "(air-module t_mm_bad\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m i64) (v.movemask (type (vec i32 4)) v))\n                      (ret m))))"
    ),
    al_list(
      "r1-7-vreduce-bad-imm-type",
      "(air-module t_red_bad\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym min) (type (vec i32 4)) v))\n                      (ret r))))"
    ),
    al_list(
      "rev-c1-fill-raw-data",
      "(air-module e1\n                  (data bad raw 956347510529)\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (data bad)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
    ),
    al_list(
      "rev-c1-fill-f64-data",
      "(air-module e1f\n                  (data badf f64 1.5000000000000002)\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (data badf)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
    ),
    al_list(
      "rev-c1-store-f64-data",
      "(air-module e1s\n                  (data badf f64 1.5000000000000002)\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 6152)))\n                      (l.store (type val) p (i 8) (data badf))\n                      (l.store (type val) p (i 16) nil)\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
    ),
    al_list(
      "rev-c2-small-pair",
      "(air-module e3\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 8) (i 2056) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
    ),
    al_list(
      "rev-c2-small-cell",
      "(air-module e3c\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 8) (i 2088) nil))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
    ),
    al_list(
      "rev-c3-vec-fill-no-len",
      "(air-module e4\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (big val) (h.const (i 10000)))\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) big))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
    )
  );
}

/// Negative R1 allocation and vector AIR cases. (part b).
[[nodiscard]] AlVal xa_air_m4a_r1_neg_cases_b() {
  return al_list(
    al_list(
      "rev-c3-vec-fill-oob-len",
      "(air-module e4b\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) nil))\n                      (l.store (type i64) p (i 8) (i 3))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
    ),
    al_list(
      "rev-c3-empty-vec-no-len",
      "(air-module e4c\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 16) (i 4200)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
    ),
    al_list(
      "rev-c3-clo-fill",
      "(air-module e5b\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (z val) (h.const (i 0)))\n                      (= (p ptr) (l.alloc.fill (i 40) (i 10272) z))\n                      (= (clo val) (l.tag p (i 4)))\n                      (ret clo))))"
    ),
    al_list(
      "rev-c3-rawstruct-fill",
      "(air-module e5r\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6264) nil))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
    ),
    al_list(
      "rev-c4-raw-store-untagged-pair",
      "(air-module e8\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (l.store (type i64) p (i 8) (i 956347510529))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
    ),
    al_list(
      "rev-c4-hdr-store-untagged",
      "(air-module e8h\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (l.store (type i64) p (i 0) (i 0))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
    ),
    al_list(
      "rev-h1-fill-ptr",
      "(air-module e6\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (= (vp val) (l.tag p (i 1)))\n                      (= (xp ptr) (l.addr vp))\n                      (= (q ptr) (l.alloc.fill (i 32) (i 8328) xp))\n                      (= (vq val) (l.tag q (i 5)))\n                      (ret vq))))"
    ),
    al_list(
      "rev-h2-vreduce-bogus-op",
      "(air-module h2a\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym bogus) v))\n                      (ret r))))"
    ),
    al_list(
      "rev-h2-vreduce-two-vecs",
      "(air-module h2b\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v1 (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (v2 (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce v1 v2))\n                      (ret r))))"
    ),
    al_list(
      "rev-h2-vreduce-float-and",
      "(air-module h2c\n                  (func f ((p ptr)) -> (f64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (vf (vec f64 2)) (v.load (type (vec f64 2)) p (i 0)))\n                      (= (r f64) (v.reduce (sym and) vf))\n                      (ret r))))"
    ),
    al_list(
      "rev-h3-vmovemask-extra-arg",
      "(air-module h3a\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m i64) (v.movemask v (i 999)))\n                      (ret m))))"
    ),
    al_list(
      "rev-h3-vreduce-extra-arg",
      "(air-module h3b\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym min) v (i 999)))\n                      (ret r))))"
    ),
    al_list(
      "rev-h3-vreduce-type-extra-arg",
      "(air-module h3c\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (type (vec i64 2)) v (i 999)))\n                      (ret r))))"
    )
  );
}

/// Negative R1 allocation and vector AIR cases.
[[nodiscard]] AlVal xa_air_m4a_r1_neg_cases() {
  return al_append(xa_air_m4a_r1_neg_cases_a(), xa_air_m4a_r1_neg_cases_b());
}

/// Positive R1 allocation and vector AIR cases.
[[nodiscard]] AlVal xa_air_m4a_r1_pos_cases() {
  return al_list(
    al_list(
      "r1-3-pos-fill-val-pair",
      "(air-module t_af_ok1\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
    ),
    al_list(
      "r1-3-pos-fill-raw-i64vec",
      "(air-module t_af_ok2\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8328) (i 0)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
    ),
    al_list(
      "rev-c3-pos-vec-fill-with-len",
      "(air-module t_af_vec_ok\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) nil))\n                      (l.store (type i64) p (i 8) (i 2))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
    ),
    al_list(
      "rev-h2-pos-vreduce-upper-min",
      "(air-module t_red_upper\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce \"MIN\" v))\n                      (ret r))))"
    ),
    al_list(
      "r1-7-pos-vreduce-sym",
      "(air-module t_red\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r1 i64) (v.reduce (sym min) v))\n                      (= (r2 i64) (v.reduce (sym add) (type (vec i64 2)) v))\n                      (= (r3 i64) (v.reduce (type (vec i64 2)) v))\n                      (= (r4 i64) (v.reduce v))\n                      (= (s1 i64) (l.add r1 r2))\n                      (= (s2 i64) (l.add r3 r4))\n                      (= (s3 i64) (l.add s1 s2))\n                      (ret s3))))"
    ),
    al_list(
      "r1-7-pos-vmovemask-type",
      "(air-module t_mm\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m1 i64) (v.movemask (type (vec i64 2)) v))\n                      (= (m2 i64) (v.movemask v))\n                      (= (s i64) (l.add m1 m2))\n                      (ret s))))"
    )
  );
}

/// A `tag` refinement contradicting the value's `kind` admits only the header word of a tag-N object (the union
/// member guard's subtag probe); offsets past it and any access through a non-pointer tag fail closed.
/// Negative tag-refinement offset AIR cases.
[[nodiscard]] AlVal xa_air_m4a_ow_neg_cases() {
  return al_list(
    al_list(
      "rev-ow-pair-tag5-far",
      "(air-module ow1 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i 4096))) (ret w))))"
    ),
    al_list(
      "rev-ow-pair-tag5-car",
      "(air-module ow2 (func f ((x val)) -> (val) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 5)))\n                    (= (w val) (l.load val q (i 7))) (ret w))))"
    ),
    al_list(
      "rev-ow-string-tag5-past-hdr",
      "(air-module ow3 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind string))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i 3))) (ret w))))"
    ),
    al_list(
      "rev-ow-pair-tag0-word",
      "(air-module ow4 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 0)))\n                    (= (w i64) (l.load i64 q (i 8))) (ret w))))"
    )
  );
}

/// Positive tag-refinement offset AIR cases.
[[nodiscard]] AlVal xa_air_m4a_ow_pos_cases() {
  return al_list(
    al_list(
      "rev-ow-pos-string-tag5-hdr",
      "(air-module ow5 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind string))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i -5))) (ret w))))"
    ),
    al_list(
      "rev-ow-pos-pair-tag1-cdr",
      "(air-module ow6 (func f ((x val)) -> (val) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 1)))\n                    (= (w val) (l.load val q (i 15))) (ret w))))"
    )
  );
}

/// Privileged AIR module source exercised by the M4a self-test.
[[nodiscard]] AlVal xa_air_m4a_priv_src() {
  return "(air-module m4a_priv\n              (attrs privileged)\n              (data d_bytes bytes \"abc\")\n              (data d_bytes_list bytes (65 66 67))\n              (data d_raw raw (1 2 3 4))\n              (data d_str string \"ok\")\n              (func helper ((x val)) -> (val)\n                (attrs (effects alloc move hp) (caps))\n                (block entry ((x val))\n                  (= (c val) (h.cons x x))\n                  (ret c)))\n              (func rt_priv_fn ((x val) (n i64)) -> (val)\n                (attrs (effects read write alloc move hp trap div sync) noguard (entry \"rt_b_not\" \"rt_b_not2\"))\n                (block entry ((x val) (n i64))\n                  (= (hp0 i64) (l.hp.get))\n                  (= (hl0 i64) (l.hl.get))\n                  (= (fp0 i64) (l.fp.get))\n                  (= (sa i64) (l.sym.addr (sym rt_symtab)))\n                  (= (p0 ptr) (l.i64.to.ptr hp0))\n                  (= (p1 ptr) (l.ptr.add p0 (i 8)))\n                  (= (i1 i64) (l.ptr.to.i64 p1))\n                  (l.hp.set hp0)\n                  (l.hl.set hl0)\n                  (l.memcpy p1 p0 (i 8))\n                  (l.memset p1 (i 0) (i 8))\n                  (= (_wr i64) (l.sys write (i 1) p0 (i 8)))\n                  (= (ap ptr) (l.addr x))\n                  (= (ai i64) (l.ptr.to.i64 ap))\n                  (= (_c val) (call helper x))\n                  (= (ap2 ptr) (l.i64.to.ptr ai))\n                  (= (ap3 ptr) (l.ptr.add ap2 (i 8)))\n                  (l.store val ap3 (i 0) x)\n                  (= (abuf ptr) (l.alloca (i 24)))\n                  (l.store i64 abuf (i 0) (i 99))\n                  (= (abuf_i i64) (l.ptr.to.i64 abuf))\n                  (l.icache.flush abuf_i (i 32))\n                  (= (_stx i64) (l.sys statx (i -100) abuf (i 0) (i 0) abuf))\n                  (= (_prc i64) (l.sys prctl (i 15) abuf_i (i 0) (i 0) (i 0)))\n                  (= (_sec i64) (l.sys seccomp (i 0) (i 0) abuf))\n                  (= (_cr i64) (l.sys close_range (i 3) (i 10) (i 0)))\n                  (= (_fc i64) (l.sys fchmod (i 3) (i 420)))\n                  (= (_fca i64) (l.sys fchmodat (i -100) abuf (i 420) (i 0)))\n                  (= (_ac4 i64) (l.sys accept4 (i 3) abuf abuf (i 0)))\n                  (= (_prl i64) (l.sys prlimit64 (i 0) (i 7) abuf abuf))\n                  (= (v0 val) (l.val.from.i64 n))\n                  (= (tc0 i64) (l.tc.load i64 (sym gc-minor-cnt)))\n                  (l.tc.store i64 (sym gc-minor-cnt) tc0)\n                  (l.tc.store i64 (sym old-alt-start) n)\n                  (ret v0))))";
}

/// Checks privileged-module parsing, round-trip printing, and verification.
[[nodiscard]] AlVal xa_air_m4a_priv_stage(auto e0) {
  const auto p1 = xa_air_parse_str(xa_air_m4a_priv_src());
  const auto e1 = [&]() -> AlVal {
    if (al_is_null(al_head(p1))) {
      return al_cons(al_cat("priv-parse: ", al_str(al_tail(p1))), e0);
    } else {
      const auto s1 = xa_air_print_mod(al_tail(p1));
      const auto p2 = xa_air_parse_str(s1);
      const auto vpriv = xa_air_verify_str_priv(s1);
      const auto vunpriv = xa_air_verify_str(s1);
      const auto e_rt = al_if((al_truthy(al_head(p2)) && al_equal(s1, xa_air_print_mod(al_tail(p2)))), [&]() { return e0; }, [&]() { return al_cons("priv-roundtrip mismatch", e0); });
      const auto e_vp = al_if(al_truthy(al_head(vpriv)), [&]() { return e_rt; }, [&]() { return al_cons(al_cat("priv-verify failed: ", al_str(al_nth(int64_t{1}, vpriv))), e_rt); });
      if (al_is_null(al_head(vunpriv))) {
        return e_vp;
      } else {
        return al_cons("priv-mod unexpectedly passed unpriv verify", e_vp);
      }
    }
  }();
  return e1;
}

/// Checks the positive TC case and rejects unprivileged operations.
[[nodiscard]] AlVal xa_air_m4a_unpriv_stage(auto e1) {
  const auto pos_unpriv_tc = xa_air_verify_str("(air-module m_unpriv_tc\n                (func f () -> (val)\n                  (attrs (effects read) (caps))\n                  (block entry ()\n                    (= (v val) (l.tc.load extra-args (i 0)))\n                    (ret v))))");
  const auto e1b = al_if(al_truthy(al_head(pos_unpriv_tc)), [&]() { return e1; }, [&]() { return al_cons(al_cat("pos-unpriv-tc failed: ", al_str(al_nth(int64_t{1}, pos_unpriv_tc))), e1); });
  const auto neg_unpriv = xa_air_m4a_neg_unpriv_cases();
  const auto e2 = xa_air_m4a_check_reject_all(neg_unpriv, true, e1b);
  return e2;
}

/// Rejects privileged P1, TC, entry, and allocation cases, then checks raw-pointer memory cases.
[[nodiscard]] AlVal xa_air_m4a_priv_neg_stage(auto e2) {
  const auto neg_priv = xa_air_m4a_neg_priv_cases();
  const auto e3 = xa_air_m4a_ptr_mem_errs(xa_air_m4a_check_reject_all(neg_priv, true, e2));
  return e3;
}

/// Checks malformed data and empty-entry rejections.
[[nodiscard]] AlVal xa_air_m4a_data_stage(auto e3) {
  const auto bad_data_parse = xa_air_m4a_bad_data_parse_cases();
  const auto e3b = xa_air_m4a_check_parse_reject(bad_data_parse, e3);
  const auto ast_bad_data = xa_air_verify_mod(
    xa_air_mk_mod(
      "m_bad_data",
      al_list(al_list("b", "bytes", int64_t{123})),
      nullptr,
      nullptr
    )
  );
  const auto e3c = al_if(al_is_null(al_head(ast_bad_data)), [&]() { return e3b; }, [&]() { return al_cons("ast-bad-data unexpectedly verified", e3b); });
  const auto bad_entry = xa_air_parse_str("(air-module m (func f () -> () (attrs (entry)) (block entry () (ret))))");
  const auto e4 = al_if(al_is_null(al_head(bad_entry)), [&]() { return e3c; }, [&]() { return al_cons("empty (entry) unexpectedly parsed", e3c); });
  return e4;
}

/// Checks R1 allocation and vector negative and positive cases.
[[nodiscard]] AlVal xa_air_m4a_r1_stage(auto e4) {
  const auto r1_neg_unpriv = xa_air_m4a_r1_neg_cases();
  const auto e5 = xa_air_m4a_check_reject_all(r1_neg_unpriv, nullptr, e4);
  const auto r1_pos_unpriv = xa_air_m4a_r1_pos_cases();
  const auto e6 = xa_air_m4a_check_pass_all(r1_pos_unpriv, nullptr, e5);
  return e6;
}

/// Checks tag-refinement offset negative and positive cases.
[[nodiscard]] AlVal xa_air_m4a_ow_stage(auto e6) {
  const auto ow_neg = xa_air_m4a_ow_neg_cases();
  const auto e7 = xa_air_m4a_check_reject_all(ow_neg, nullptr, e6);
  const auto ow_pos = xa_air_m4a_ow_pos_cases();
  const auto e8 = xa_air_m4a_check_pass_all(ow_pos, nullptr, e7);
  return e8;
}

/// Covers device fence syntax, op-specific ordering and the volatile-store write barrier invariant.
[[nodiscard]] AlVal xa_air_m4a_mmio_stage(auto errs) {
  const auto prefix = "(air-module mmio (func f ((dst val) (v val) (p ptr) (n i64)) -> ()\n                   (attrs (effects write sync)) (block entry ((dst val) (v val) (p ptr) (n i64)) ";
  const auto suffix = " (ret))))";
  const auto good = al_list(
    al_list(
      "volatile-store-and-fence",
      al_cat(prefix, "(l.store.vol i64 p (i 0) n) (l.fence (ord io-rel)) (l.fence io-seq)", suffix)
    )
  );
  const auto bad = al_list(
    al_list(
      "volatile-val-store-needs-wb",
      al_cat(prefix, "(l.store.vol val dst (i 8) v)", suffix)
    ),
    al_list(
      "io-order-is-not-atomic-order",
      al_cat(prefix, "(l.store.rel i64 p (i 0) n (ord io-rel))", suffix)
    ),
    al_list(
      "fence-has-no-result",
      al_cat(prefix, "(= (u i64) (l.fence) (ord io-acq))", suffix)
    ),
    al_list("mixed-fence-orders", al_cat(prefix, "(l.fence io-acq (ord io-seq))", suffix)),
    al_list(
      "fence-does-not-ignore-operand",
      al_cat(prefix, "(l.fence (i 42) (ord io-seq))", suffix)
    ),
    al_list("fence-must-name-order", al_cat(prefix, "(l.fence n)", suffix)),
    al_list(
      "volatile-store-has-no-order",
      al_cat(prefix, "(l.store.vol i64 p (i 0) n (ord sc))", suffix)
    ),
    al_list(
      "io-order-cannot-hide",
      al_cat(prefix, "(l.store.vol i64 p (i 0) n (ord sc) (attr ordering io-rel))", suffix)
    ),
    al_list("term-has-no-order", al_cat(prefix, "(ret (ord io-seq)))))"))
  );
  return xa_air_m4a_check_reject_all(
    bad,
    nullptr,
    xa_air_m4a_check_pass_all(good, nullptr, errs)
  );
}

/// Tail calls hand the callee's results to the caller's caller unchanged, so a closure or `rt_b_*` target (tagged
/// `val`s) and a direct or module-defined `tailcall.rt` callee must match the caller's return types: a raw `f64` return
/// (the unboxed convention) or no results take neither a `ret-guard` nor a `val` result, while `val` callers, matching
/// raw tail calls and the never-returning `rt_b_error` stay legal.
[[nodiscard]] AlVal xa_air_m4a_tailcall_stage(auto errs) {
  const auto eff = "(attrs (effects read write alloc move hp trap div noreturn))";
  const auto g_val = al_cat("(func g ((y val)) -> (val) ", eff, " (block entry ((y val)) (ret y)))");
  const auto g_f64 = al_cat("(func g ((y f64)) -> (f64) ", eff, " (block entry ((y f64)) (ret y)))");
  const auto r_f64 = al_cat("(func rt_raw_f64 ((y f64)) -> (f64) ", eff, " (block entry ((y f64)) (ret y)))");
  const auto r_i64 = al_cat("(func rt_raw_i64 ((y i64)) -> (i64) ", eff, " (block entry ((y i64)) (ret y)))");
  const auto r_val2 = al_cat("(func rt_val2 ((y val)) -> (val val) ", eff, " (block entry ((y val)) (ret y y)))");
  const auto fv = al_cat("(func f ((c val) (x val)) -> (f64) ", eff, " (block entry ((c val) (x val)) ");
  const auto vv = al_cat("(func f ((c val) (x val)) -> (val) ", eff, " (block entry ((c val) (x val)) ");
  const auto v0 = al_cat("(func f ((c val) (x val)) -> () ", eff, " (block entry ((c val) (x val)) ");
  const auto bad = al_list(
    al_list(
      "tcclo-guard-raw-f64-ret",
      al_cat("(air-module m ", fv, "(tailcall.clo c x (attr ret-guard \"f64\") (attr pure t)))))"),
      "tailcall.clo ret-guard requires single val return signature"
    ),
    al_list(
      "tcclo-raw-f64-ret",
      al_cat("(air-module m ", fv, "(tailcall.clo c x (attr pure t)))))"),
      "tailcall.clo requires an all-val caller return signature"
    ),
    al_list(
      "tcclo-void-ret",
      al_cat("(air-module m ", v0, "(tailcall.clo c x (attr pure t)))))"),
      "tailcall.clo requires an all-val caller return signature (the caller returns no values)"
    ),
    al_list(
      "tcrt-funcall-raw-f64-ret",
      al_cat("(air-module m ", fv, "(tailcall.rt (sym rt_b_funcall) c x))))"),
      "tailcall.rt to rt_b_funcall requires an all-val caller return signature"
    ),
    al_list(
      "tcrt-funcall-void-ret",
      al_cat("(air-module m ", v0, "(tailcall.rt (sym rt_b_funcall) c x))))"),
      "tailcall.rt to rt_b_funcall requires an all-val caller return signature (the caller returns no values)"
    ),
    al_list(
      "tcrt-apply-guard-raw-f64-ret",
      al_cat("(air-module m ", fv, "(tailcall.rt (sym rt_b_apply) c x (attr ret-guard \"f64\")))))"),
      "tailcall.rt ret-guard requires single val return signature"
    ),
    al_list(
      "tcrt-module-raw-f64-callee-val-ret",
      al_cat("(air-module m ", r_f64, " (func f ((x f64)) -> (val) ", eff, " (block entry ((x f64)) (tailcall.rt (sym rt_raw_f64) x))))"),
      "tailcall.rt to rt_raw_f64 ret #0 does not match caller return type"
    ),
    al_list(
      "tcrt-module-raw-i64-callee-f64-ret",
      al_cat("(air-module m ", r_i64, " (func f ((x i64)) -> (f64) ", eff, " (block entry ((x i64)) (tailcall.rt (sym rt_raw_i64) x))))"),
      "tailcall.rt to rt_raw_i64 ret #0 does not match caller return type"
    ),
    al_list(
      "tcrt-module-val2-callee-val-ret",
      al_cat("(air-module m ", r_val2, " (func f ((x val)) -> (val) ", eff, " (block entry ((x val)) (tailcall.rt (sym rt_val2) x))))"),
      "tailcall.rt to rt_val2 return arity does not match caller"
    ),
    al_list(
      "tc-val-callee-raw-f64-ret",
      al_cat("(air-module m ", g_val, " ", fv, "(tailcall (sym g) x))))"),
      "tailcall to g ret #0 does not match caller return type"
    ),
    al_list(
      "tc-raw-f64-callee-val-ret",
      al_cat("(air-module m ", g_f64, " (func f ((x f64)) -> (val) ", eff, " (block entry ((x f64)) (tailcall (sym g) x))))"),
      "tailcall to g ret #0 does not match caller return type"
    )
  );
  const auto good = al_list(
    al_list(
      "tcclo-guard-val-ret",
      al_cat("(air-module m ", vv, "(tailcall.clo c x (attr ret-guard \"f64\") (attr pure t)))))")
    ),
    al_list(
      "tcrt-funcall-val-ret",
      al_cat("(air-module m ", vv, "(tailcall.rt (sym rt_b_funcall) c x))))")
    ),
    al_list(
      "tcrt-error-void-ret",
      al_cat("(air-module m ", v0, "(tailcall.rt (sym rt_b_error) c x))))")
    ),
    al_list(
      "tcrt-module-raw-f64-callee-raw-f64-ret",
      al_cat("(air-module m ", r_f64, " (func f ((x f64)) -> (f64) ", eff, " (block entry ((x f64)) (tailcall.rt (sym rt_raw_f64) x))))")
    ),
    al_list(
      "tcrt-module-val-callee-val2-ret",
      al_cat("(air-module m ", g_val, " (func f ((x val)) -> (val val) ", eff, " (block entry ((x val)) (tailcall.rt (sym g) x))))")
    ),
    al_list(
      "tc-raw-f64-callee-raw-f64-ret",
      al_cat("(air-module m ", g_f64, " (func f ((x f64)) -> (f64) ", eff, " (block entry ((x f64)) (tailcall (sym g) x))))")
    )
  );
  return xa_air_m4a_check_pass_all(
    good,
    nullptr,
    xa_air_m4a_check_reject_msg(bad, nullptr, errs)
  );
}

/// Effective capability masks: a call or closure of a module function charges what its body transitively uses (the
/// frontend's rule), so an over-declared pure helper verifies, while a transitive or mutually recursive print, a closure
/// of a printing function, a declared !dyn and a call out of the module still charge their callers.
[[nodiscard]] AlVal xa_air_m4a_eff_caps_stage(auto errs) {
  const auto e = "(attrs (effects read write alloc move hp trap div) (caps io))";
  const auto pr = "(= (r0 val) (call.rt (sym rt_b_print) x) (cap io))";
  const auto gp = al_cat("(func g ((x val)) -> (val) ", e, " (block entry ((x val)) ", pr, " (ret x)))");
  const auto gq = al_cat("(func g ((x val)) -> (val) ", e, " (block entry ((x val)) (ret x)))");
  const auto gm = al_cat("(func g ((x val)) -> (val) ", e, " (block entry ((x val)) (= (r val) (call (sym f) x)) (ret r)))");
  const auto gmp = al_cat("(func g ((x val)) -> (val) ", e, " (block entry ((x val)) ", pr, " (= (r val) (call (sym f) x)) (ret r)))");
  const auto f = al_cat("(func f ((x val)) -> (val) ", e, " (block entry ((x val)) (tailcall (sym g) x)))");
  const auto m0 = "(func main () -> (val) (attrs (effects read write alloc move hp trap div) (caps)) (block entry () ";
  const auto cf = al_cat(m0, "(= (v val) (h.const (i 3))) (tailcall (sym f) v)))");
  const auto cg = al_cat(m0, "(= (c val) (h.clo.new (sym g)) (cap io)) (ret c)))");
  const auto fd = "(func f ((x val)) -> (val) (attrs (effects read write alloc move hp trap div) (caps io dyn)) (block entry ((x val)) (ret x)))";
  const auto fx = al_cat("(func f ((x val)) -> (val) ", e, " (block entry ((x val)) (= (r val) (call (sym ext_fn) x)) (ret r)))");
  return xa_air_m4a_check_pass_all(
    al_list(
      al_list("effcap-overdeclared-call", al_cat("(air-module m ", gq, " ", f, " ", cf, ")")),
      al_list("effcap-overdeclared-closure", al_cat("(air-module m ", gq, " ", cg, ")")),
      al_list(
        "effcap-overdeclared-mutual",
        al_cat("(air-module m ", gm, " ", f, " ", cf, ")")
      )
    ),
    nullptr,
    xa_air_m4a_check_reject_msg(
      al_list(
        al_list(
          "effcap-transitive-print",
          al_cat("(air-module m ", gp, " ", f, " ", cf, ")"),
          "tailcall f: requires 1"
        ),
        al_list(
          "effcap-closure-print",
          al_cat("(air-module m ", gp, " ", cg, ")"),
          "h.clo.new g: requires 1"
        ),
        al_list(
          "effcap-mutual-print",
          al_cat("(air-module m ", gmp, " ", f, " ", cf, ")"),
          "tailcall f: requires 1"
        ),
        al_list(
          "effcap-declared-dyn",
          al_cat("(air-module m ", fd, " ", cf, ")"),
          "tailcall f: requires 256"
        ),
        al_list(
          "effcap-outside-call",
          al_cat("(air-module m ", fx, " ", cf, ")"),
          "tailcall f: requires 1"
        )
      ),
      nullptr,
      errs
    )
  );
}

/// Verify AIR text as an unprivileged module given the compiler's sibling closure signatures `ext` (name -> sig).
[[nodiscard]] AlVal xa_air_m4a_verify_ext(auto src, auto ext) {
  const auto pr = xa_air_parse_str(src);
  if (al_truthy(al_head(pr))) {
    return xa_air_verify_mod_ext_opts(al_tail(pr), nullptr, ext);
  } else {
    return al_list(nullptr, al_list("parse failed"));
  }
}

/// Effective-mask closures stay sealed: a `__xa_b_*` or `__acr_b_*` closure is the builtin's even beside a same-named
/// decoy (pure, or declaring the cap it never uses), the caps attrs of a module function's closure may only name valid
/// caps the creator holds or the target declares (bits beyond the target's are charged to the creator's own mask), and a
/// sibling (dyn Trait) thunk charges nothing.
[[nodiscard]] AlVal xa_air_m4a_eff_caps_clo_stage(auto errs) {
  const auto e = "(attrs (effects read write alloc move hp trap div) (caps";
  const auto xp = al_cat(" ((a val) (b val)) -> (val) ", e, " exec)) (block entry ((a val) (b val)) (ret a)))");
  const auto dp = al_cat("(func __xa_b_print ((x val)) -> (val) ", e, ")) (block entry ((x val)) (ret x)))");
  const auto m2 = al_cat("(func main ((a val) (b val)) -> (val) ", e, ")) (block entry ((a val) (b val)) ", "(= (c val) (h.clo.new (sym ");
  const auto m2e = ")) (cap exec)) (= (r val) (call.clo c a b) (attr pure t)) (ret r)))";
  const auto g0 = al_cat("(func g ((x val)) -> (val) ", e, ")) (block entry ((x val)) (ret x)))");
  const auto gq = al_cat("(func g ((x val)) -> (val) ", e, " io)) (block entry ((x val)) (ret x)))");
  const auto m0 = al_cat("(func main () -> (val) ", e, ")) (block entry () (= (c val) (h.clo.new (sym ");
  const auto cn = "(= (c val) (h.clo.new (sym g)) (cap net)) (ret c)))";
  const auto mn = al_cat("(func main () -> (val) ", e, " net)) (block entry () ", cn);
  const auto mk = al_cat("(func mk () -> (val) ", e, " io)) (block entry () (= (c val) (h.clo.new (sym g)) (cap io)) (ret c)))");
  const auto mkn = al_cat("(func mk () -> (val) ", e, " net)) (block entry () ", cn);
  const auto mm = al_cat("(func main () -> (val) ", e, ")) (block entry () (= (r val) (call (sym mk))) (ret r)))");
  const auto sigs = xa_sb_put(
    "__xat_dyn_t_u",
    al_list(int64_t{0}, int64_t{1}, int64_t{1}),
    xa_sb_put("sib_io", al_list(int64_t{0}, int64_t{1}, int64_t{1}), AlMap{})
  );
  const auto vt = xa_air_m4a_verify_ext(
    al_cat("(air-module m (func mk () -> (val) ", e, ")) (block entry () (= (c val) ", "(h.clo.new (sym __xat_dyn_t_u))) (ret c))) ", mm, ")"),
    sigs
  );
  const auto vs = xa_air_m4a_verify_ext(
    al_cat("(air-module m (func mk () -> (val) ", e, " io)) (block entry () (= (c val) ", "(h.clo.new (sym sib_io))) (ret c))) ", mm, ")"),
    sigs
  );
  const auto e1 = [&]() -> AlVal {
    if (!al_truthy(al_head(vt))) {
      return al_cons(al_cat("effcap-ext-dyn-thunk: expected pass, got ", al_str(al_nth(int64_t{1}, vt))), errs);
    } else if (al_truthy(al_head(vs)) ||
      (!(al_truthy(xa_air_m4a_errs_have_p(al_nth(int64_t{1}, vs), "call mk: requires 1"))))) {
      return al_cons(al_cat("effcap-ext-sibling: expected call mk: requires 1, got ", al_str(al_nth(int64_t{1}, vs))), errs);
    } else {
      return errs;
    }
  }();
  return xa_air_m4a_check_pass_all(
    al_list(
      al_list("effcap-clo-attr-held", al_cat("(air-module m ", g0, " ", mn, ")")),
      al_list("effcap-clo-attr-forgiven", al_cat("(air-module m ", gq, " ", mk, " ", mm, ")"))
    ),
    nullptr,
    xa_air_m4a_check_reject_msg(
      al_list(
        al_list(
          "effcap-alias-decoy-exec",
          al_cat("(air-module m (func __xa_b_sys-exec", xp, " ", m2, "__xa_b_sys-exec", m2e, ")"),
          "h.clo.new: requires exec"
        ),
        al_list(
          "effcap-acr-decoy-exec",
          al_cat("(air-module m (func __acr_b_sys_exec", xp, " ", m2, "__acr_b_sys_exec", m2e, ")"),
          "h.clo.new: requires exec"
        ),
        al_list(
          "effcap-alias-decoy-print",
          al_cat("(air-module m ", dp, " ", m0, "__xa_b_print)) (cap io)) (ret c)))", ")"),
          "h.clo.new: requires io"
        ),
        al_list(
          "effcap-clo-attr-excess",
          al_cat("(air-module m ", g0, " ", m0, "g)) (cap net)) (ret c))))"),
          "h.clo.new: requires net"
        ),
        al_list(
          "effcap-clo-attr-unknown",
          al_cat("(air-module m ", g0, " ", m0, "g)) (attr caps bogus)) (ret c))))"),
          "Unknown capability bogus"
        ),
        al_list(
          "effcap-clo-attr-unknown-forgiven",
          al_cat("(air-module m ", gq, " ", m0, "g)) (cap io) (attr caps bogus)) (ret c))))"),
          "Unknown capability bogus"
        ),
        al_list(
          "effcap-clo-attr-beyond-target",
          al_cat("(air-module m ", gq, " ", m0, "g)) (attr caps 9)) (ret c))))"),
          "h.clo.new: requires (9)"
        ),
        al_list(
          "effcap-clo-attr-charged",
          al_cat("(air-module m ", g0, " ", mkn, " ", mm, ")"),
          "call mk: requires 8"
        )
      ),
      nullptr,
      e1
    )
  );
}

/// AIR text of trivial pure filler functions f_<i>..f_<n-1>, padding a module to the parallel verifier's size.
[[nodiscard]] AlVal xa_air_m4a_air_fill(auto i, auto n, auto acc) {
  if (i >= n) {
    return acc;
  } else {
    return xa_air_m4a_air_fill(
      al_fx_add(i, int64_t{1}),
      n,
      al_cat(acc, " (func f_", al_str(i), " ((x val)) -> (val) (attrs (effects read write alloc move hp trap div) ", "(caps)) (block entry ((x val)) (ret x)))")
    );
  }
}

/// The ACR pass's parallel module verifier (xa-acr-verify-mod-par) returns exactly the sequential result, effective
/// masks included: at its parallel size a pure caller of an over-declared helper passes, and a printing one fails alike.
[[nodiscard]] AlVal xa_air_m4a_eff_caps_par_stage(auto errs) {
  const auto e = "(attrs (effects read write alloc move hp trap div) (caps";
  const auto fill = xa_air_m4a_air_fill(int64_t{0}, xa_acr_pg_min_fns(), "");
  const auto main_ = al_cat("(func main () -> (val) ", e, ")) (block entry () (= (v val) (h.const (i 3))) (tailcall (sym g) v)))");
  const auto pq = xa_air_parse_str(al_cat("(air-module m", fill, " (func g ((x val)) -> (val) ", e, " io)) (block entry ((x val)) ", "(ret x))) ", main_, ")"));
  const auto pp = xa_air_parse_str(al_cat("(air-module m", fill, " (func g ((x val)) -> (val) ", e, " io)) (block entry ((x val)) ", "(= (r val) (call.rt (sym rt_b_print) x) (cap io)) (ret x))) ", main_, ")"));
  const auto ok = al_and(
    al_head(pq),
    [&]() -> AlVal {
      return al_and(al_head(pp), [&]() -> AlVal { return xa_acr_pg_p(xa_air_mod_funcs(al_tail(pq))); });
    }
  );
  const auto vq = al_if(al_truthy(ok), [&]() { return xa_acr_verify_mod_par(al_tail(pq), nullptr); }, [&]() { return nullptr; });
  const auto vp = al_if(al_truthy(ok), [&]() { return xa_acr_verify_mod_par(al_tail(pp), nullptr); }, [&]() { return nullptr; });
  if (!al_truthy(ok)) {
    return al_cons("effcap-par: parity modules did not parse at the parallel size", errs);
  } else if (!(al_equal(vq, al_list(true, nullptr)) &&
    al_equal(vq, xa_air_verify_mod_opts(al_tail(pq), nullptr)))) {
    return al_cons(al_cat("effcap-par-overdeclared: expected (t nil), got ", al_str(vq)), errs);
  } else if (!(al_is_null(al_head(vp)) && al_equal(vp, xa_air_verify_mod_opts(al_tail(pp), nullptr)))) {
    return al_cons(al_cat("effcap-par-print: parallel and sequential results differ: ", al_str(vp)), errs);
  } else {
    return errs;
  }
}

/// End-to-end M4a self-test covering privileged ops, round-trip printing, negative privilege/P1/TC/data/entry cases
/// and tail-call return signatures.
[[nodiscard]] AlVal xa_air_m4a_selftest() {
  const auto e0 = xa_air_m4a_check_tc_slots(
    al_list(
      al_list("thread-kind", int64_t{8}),
      al_list("old-alt-start", int64_t{64}),
      al_list("old-alt-end", int64_t{72}),
      al_list("semi-size", int64_t{80}),
      al_list("is-major", int64_t{96}),
      al_list("weak-sym-head", int64_t{104}),
      al_list("weak-sym-dirty", int64_t{112}),
      al_list("gc-minor-cnt", int64_t{144}),
      al_list("gc-major-cnt", int64_t{152}),
      al_list("gc-bytes-alloc", int64_t{160}),
      al_list("gc-bytes-live", int64_t{168}),
      al_list("non-main", int64_t{272}),
      al_list("equal-depth", int64_t{440}),
      al_list("fmt-depth", int64_t{448}),
      al_list("errbuf", int64_t{65536}),
      al_list("efw", int64_t{66560})
    ),
    nullptr
  );
  const auto e8 = xa_air_m4a_ow_stage(xa_air_m4a_r1_stage(xa_air_m4a_data_stage(xa_air_m4a_priv_neg_stage(xa_air_m4a_unpriv_stage(xa_air_m4a_priv_stage(e0))))));
  const auto e9 = xa_air_m4a_eff_caps_par_stage(xa_air_m4a_eff_caps_clo_stage(xa_air_m4a_eff_caps_stage(xa_air_m4a_tailcall_stage(xa_air_m4a_mmio_stage(e8)))));
  if (al_is_null(e9)) {
    return al_list(true, "xa-air-m4a-selftest");
  } else {
    return al_list(nullptr, "xa-air-m4a-selftest", al_reverse(e9));
  }
}

/// Audit every audited B3 cold-sink routine in `xa-air-dual-b3-sinks` from its actual AIR-L body in `xa-air-rt-core-mod`,
/// and confirm non-sinks (`rt_add2`, `rt_b_cons`) fail the body audit.
[[nodiscard]] AlVal xa_air_w13b_audit_sinks(auto sinks, auto errs) {
  const auto rm = xa_air_rt_core_mod("x86-64");
  if (al_truthy(xa_air_err_p(rm))) {
    return al_cons("b3-rt-core-mod-err", errs);
  } else {
    const auto rt_m = al_if((al_is_pair(rm) && al_eq(al_head(rm), al_sym("air-mod"))), [&]() { return rm; }, [&]() { return al_tail(rm); });
    const auto rt_fm = xa_air_sroa_fn_map(xa_air_mod_funcs(rt_m), AlMap{});
    const auto e1 = xa_air_w13b_audit_sink_list(sinks, rt_fm, errs);
    const auto e2 = al_if((al_has(rt_fm, "rt_add2") && al_truthy(xa_air_w13b_audit_sink_fn(al_get(rt_fm, "rt_add2")))), [&]() { return al_cons("b3-non-sink-rt_add2-passed", e1); }, [&]() { return e1; });
    if (al_has(rt_fm, "rt_b_cons") &&
      al_truthy(xa_air_w13b_audit_sink_fn(al_get(rt_fm, "rt_b_cons")))) {
      return al_cons("b3-non-sink-rt_b_cons-passed", e2);
    } else {
      return e2;
    }
  }
}

/// Build a list of `n` copies of `v`.
[[nodiscard]] AlVal xa_air_w13b_rep_n(auto n, auto v, auto acc) {
  if (n <= int64_t{0}) {
    return acc;
  } else {
    return xa_air_w13b_rep_n(al_fx_sub(n, int64_t{1}), v, al_cons(v, acc));
  }
}

/// W13-B unit selftest: layout engine (x64 SysV, AArch64, Win64; Tier-1, Tier-2, raw-mv, standalone raw-mv, legacy
/// SIMD overflow), real AIR-body B3 sink audit & placement, `xa-air-dual-abi-desc` (XAO1 & XAO7), and ABI verifier.
[[nodiscard]] AlVal xa_air_w13b_selftest() {
  const auto x64 = xa_air_ra_target_x64();
  const auto a64 = xa_air_ra_target_a64();
  const auto w64 = xa_air_ra_target_win64();
  const auto f17 = xa_air_w13b_rep_n(int64_t{17}, "f64", nullptr);
  const auto f33 = xa_air_w13b_rep_n(int64_t{33}, "f64", nullptr);
  const auto lx17 = xa_air_int_arg_layout(x64, al_sym("raw-f64-v2"), f17, al_list("f64"));
  const auto la17 = xa_air_int_arg_layout(a64, al_sym("raw-f64-v2"), f17, al_list("f64"));
  const auto lw17 = xa_air_int_arg_layout(w64, al_sym("raw-f64-v2"), f17, al_list("f64"));
  const auto lx33 = xa_air_int_arg_layout(x64, al_sym("raw-f64-v2"), f33, al_list("f64"));
  const auto lmv = xa_air_int_arg_layout(
    x64,
    al_sym("raw-mv"),
    al_list("val", "val"),
    al_list("i64", "f64", "val", "f64")
  );
  const auto lmvw = xa_air_int_arg_layout(
    w64,
    al_sym("raw-mv"),
    al_list("val"),
    al_list("f64", "f64", "f64", "f64", "f64", "f64", "f64")
  );
  const auto e0 = xa_air_w13b_audit_sinks(xa_air_dual_b3_sinks(), nullptr);
  const auto e1 = [&]() -> AlVal {
    if (al_equal(xa_air_int_arg_slot(lx17, int64_t{8}), al_list(al_sym("fp"), "xmm8")) &&
      al_equal(xa_air_int_arg_slot(lx17, int64_t{14}), al_list(al_sym("fp"), "xmm14")) &&
      al_equal(xa_air_int_arg_slot(lx17, int64_t{15}), al_list(al_sym("tier2"), int64_t{0})) &&
      al_equal(xa_air_int_arg_slot(lx17, int64_t{16}), al_list(al_sym("tier2"), int64_t{1})) &&
      (xa_air_int_tier2_count(lx17) == int64_t{2})) {
      return e0;
    } else {
      return al_cons("x64-v2-17", e0);
    }
  }();
  const auto e2 = [&]() -> AlVal {
    if (al_equal(xa_air_int_arg_slot(la17, int64_t{8}), al_list(al_sym("fp"), "d16")) &&
      al_equal(xa_air_int_arg_slot(la17, int64_t{15}), al_list(al_sym("fp"), "d23")) &&
      al_equal(xa_air_int_arg_slot(la17, int64_t{16}), al_list(al_sym("tier2"), int64_t{0})) &&
      (xa_air_int_tier2_count(la17) == int64_t{1})) {
      return e1;
    } else {
      return al_cons("a64-v2-17", e1);
    }
  }();
  const auto e3 = [&]() -> AlVal {
    if (al_equal(xa_air_int_arg_slot(lw17, int64_t{5}), al_list(al_sym("fp"), "xmm5")) &&
      al_equal(xa_air_int_arg_slot(lw17, int64_t{6}), al_list(al_sym("extra"), int64_t{0}, al_sym("fp"))) &&
      (xa_air_int_tier2_count(lw17) == int64_t{0})) {
      return e2;
    } else {
      return al_cons("win64-v2-unchanged", e2);
    }
  }();
  const auto e4 = [&]() -> AlVal {
    if (al_equal(xa_air_int_arg_slot(lx33, int64_t{31}), al_list(al_sym("tier2"), int64_t{16})) &&
      al_equal(xa_air_int_arg_slot(lx33, int64_t{32}), al_list(al_sym("boxed"))) &&
      (xa_air_int_tier2_count(lx33) == int64_t{17})) {
      return e3;
    } else {
      return al_cons("x64-v2-33-boxed", e3);
    }
  }();
  const auto e5 = [&]() -> AlVal {
    if (al_equal(xa_air_int_arg_slot(lmv, int64_t{0}), al_list(al_sym("gpr"), int64_t{0})) &&
      al_equal(xa_air_int_ret_slot(lmv, int64_t{0}), al_list(al_sym("gpr"), "rax")) &&
      al_equal(xa_air_int_ret_slot(lmv, int64_t{1}), al_list(al_sym("fp"), "xmm0")) &&
      al_equal(xa_air_int_ret_slot(lmv, int64_t{2}), al_list(al_sym("gpr"), "rdx")) &&
      al_equal(xa_air_int_ret_slot(lmv, int64_t{3}), al_list(al_sym("fp"), "xmm1")) &&
      al_equal(xa_air_int_ret_slot(lmvw, int64_t{5}), al_list(al_sym("fp"), "xmm5")) &&
      al_equal(xa_air_int_ret_slot(lmvw, int64_t{6}), al_list(al_sym("fp-overflow"), int64_t{6}))) {
      return e4;
    } else {
      return al_cons("raw-mv-layout", e4);
    }
  }();
  const auto b3_blk = xa_air_mk_blk(
    int64_t{0},
    "cold_err",
    nullptr,
    std::vector<AlVal>{
      xa_air_mk_inst(
        al_list(al_list("p0", "ptr")),
        "l.alloc",
        al_list(al_list(al_sym("imm-i"), int64_t{16}), al_list(al_sym("imm-i"), int64_t{0})),
        nullptr,
        nullptr,
        nullptr
      ),
      xa_air_mk_inst(
        nullptr,
        "call.rt",
        al_list(al_list(al_sym("imm-sym"), "rt_err_type")),
        nullptr,
        nullptr,
        nullptr
      ),
      xa_air_mk_inst(
        nullptr,
        "call.rt",
        al_list(al_list(al_sym("imm-sym"), "rt_err_len_type"), al_list(al_sym("var"), "x")),
        nullptr,
        nullptr,
        nullptr
      ),
    },
    xa_air_mk_term("unreachable", nullptr, nullptr, nullptr),
    al_list("cold")
  );
  const auto b3_rw = xa_air_h2l_b3_box_at_sink(b3_blk, al_put(AlMap{}, "x", true));
  const auto b3_is = xa_air_blk_insts(b3_rw);
  const auto e6 = [&]() -> AlVal {
    if ((al_len(b3_is) == int64_t{4}) &&
      al_equal(al_str(xa_air_inst_op(al_at_c<0>(b3_is))), "l.alloc") &&
      al_equal(al_str(xa_air_inst_op(al_at_c<1>(b3_is))), "call.rt") &&
      al_equal(al_str(xa_air_inst_op(al_at_c<2>(b3_is))), "h.f64.box") &&
      al_equal(al_str(xa_air_inst_op(al_at_c<3>(b3_is))), "call.rt")) {
      return e5;
    } else {
      return al_cons("b3-box-placement", e5);
    }
  }();
  const auto wmod0 = xa_air_parse_mod(al_head(xa_std_parse_lisp("(air-module m (func __air_lam_pt-x_f64 ((x f64)) -> (f64) (block entry ((x f64)) (ret x))))")));
  const auto wfn0 = al_if(al_truthy(xa_air_err_p(wmod0)), [&]() { return nullptr; }, [&]() { return al_head(xa_air_mod_funcs(al_tail(wmod0))); });
  const auto wmod = [&]() -> AlVal {
    if (al_is_null(wfn0)) {
      return wmod0;
    } else {
      return xa_air_ok(
        xa_air_mk_mod(
          "m",
          nullptr,
          al_list(
            xa_air_mk_fn(
              xa_air_fn_name(wfn0),
              xa_air_fn_params(wfn0),
              xa_air_fn_rets(wfn0),
              xa_air_fn_effects(wfn0),
              xa_air_fn_caps(wfn0),
              xa_air_fn_blocks(wfn0),
              xa_air_fn_valtbl(wfn0),
              xa_air_fn_valord(wfn0),
              xa_air_fn_blkidx(wfn0),
              al_list("closed-world")
            )
          ),
          nullptr
        )
      );
    }
  }();
  const auto umod = xa_air_parse_mod(al_head(xa_std_parse_lisp("(air-module m (func __air_lam_q_f64 ((x f64)) -> (f64) (block entry ((x f64)) (ret x))))")));
  const auto xao7_min = al_bytes_concat(al_list("XAO7", al_bytes_u32(int64_t{0}), xa_air_st_zeros(int64_t{88}, nullptr)));
  const auto d1 = al_if(al_truthy(xa_air_err_p(wmod)), [&]() { return ""; }, [&]() { return xa_air_dual_abi_desc(nullptr, al_tail(wmod), nullptr, "OBJ"); });
  const auto d7 = al_if(al_truthy(xa_air_err_p(wmod)), [&]() { return ""; }, [&]() { return xa_air_dual_abi_desc(nullptr, al_tail(wmod), true, xao7_min); });
  const auto du = al_if(al_truthy(xa_air_err_p(umod)), [&]() { return ""; }, [&]() { return xa_air_dual_abi_desc(nullptr, al_tail(umod), nullptr, "OBJ"); });
  const auto p1 = xa_air_dual_abi_desc_extract(nullptr, d1);
  const auto recs = al_if(al_is_str(p1), [&]() { return al_head(xa_std_parse_lisp(p1)); }, [&]() { return nullptr; });
  const auto rec0 = al_if(al_is_pair(recs), [&]() { return al_head(recs); }, [&]() { return nullptr; });
  const auto wsym = al_if((al_is_pair(rec0) && (xa_list_len(rec0) == int64_t{5})), [&]() { return al_nth(int64_t{1}, rec0); }, [&]() { return ""; });
  const auto e7 = [&]() -> AlVal {
    if (!al_is_str(p1)) {
      return al_cons(al_list("b4-p1-nil", d1), e6);
    } else if (!(al_equal(d7, xao7_min))) {
      return al_cons("b4-xao7-modified", e6);
    } else if (!(al_equal(du, "OBJ"))) {
      return al_cons(al_list("b4-user-name-spoof", du), e6);
    } else if (!(al_is_pair(rec0) &&
      (xa_list_len(rec0) == int64_t{5}) &&
      al_eq(al_nth(int64_t{0}, rec0), al_sym("abi-desc")) &&
      al_is_str(wsym) &&
      (al_len(wsym) > int64_t{24}) &&
      al_string_eq_at(wsym, int64_t{0}, "__air_w_") &&
      al_equal(al_sub(wsym, al_fx_sub(al_len(wsym), int64_t{5}), al_len(wsym)), "_pt-x") &&
      al_equal(al_nth(int64_t{2}, rec0), al_list(al_sym("params"), al_list(int64_t{0}, "f64", al_sym("fp"), "xmm0"))) &&
      al_equal(al_nth(int64_t{3}, rec0), al_list(al_sym("rets"), al_list(int64_t{0}, "f64", al_sym("fp"), "xmm0"))) &&
      al_equal(al_nth(int64_t{4}, rec0), al_list(al_sym("dropped-guards"))))) {
      return al_cons(al_list("b4-shape", rec0), e6);
    } else {
      return e6;
    }
  }();
  const auto w64_fn = xa_air_mk_fn(
    "__air_lam_w64_f7",
    al_list(
      al_list("a0", "f64", nullptr),
      al_list("a1", "f64", nullptr),
      al_list("a2", "f64", nullptr),
      al_list("a3", "f64", nullptr),
      al_list("a4", "f64", nullptr),
      al_list("a5", "f64", nullptr),
      al_list("a6", "f64", nullptr)
    ),
    al_list("f64"),
    int64_t{0},
    int64_t{0},
    std::vector<AlVal>{},
    AlMap{},
    nullptr,
    AlMap{},
    al_list("raw-f64-v2")
  );
  const auto w64_ev = xa_be_x64_tier2_dump_ev_tgt(w64_fn, nullptr, w64);
  const auto e8 = [&]() -> AlVal {
    if ((al_string_find(w64_ev, "(5 f64 fp xmm5)", int64_t{0}) >= int64_t{0}) &&
      (al_string_find(w64_ev, "(6 f64 extra (0 fp))", int64_t{0}) >= int64_t{0}) &&
      (al_string_find(w64_ev, "xmm6", int64_t{0}) < int64_t{0})) {
      return e7;
    } else {
      return al_cons("win64-mir-dump-ev", e7);
    }
  }();
  const auto e9 = xa_air_w13b_verify_st(e8);
  if (al_is_null(e9)) {
    return al_list(true, "xa-air-w13b-selftest");
  } else {
    return al_list(nullptr, "xa-air-w13b-selftest", al_reverse(e9));
  }
}

/// Build a copy of caller function `fc` with `(attr abi abiv)` attached to its first instruction `ci0`.
[[nodiscard]] AlVal xa_air_w13b_mk_abi_c(auto fc, auto cb0, auto ci0, auto abiv) {
  const auto nb = xa_air_mk_blk(
    int64_t{0},
    "e",
    xa_air_blk_params(cb0),
    std::vector<AlVal>{
      xa_air_mk_inst(
        xa_air_inst_dsts(ci0),
        xa_air_inst_op(ci0),
        xa_air_inst_args(ci0),
        xa_air_inst_facts(ci0),
        xa_air_inst_src(ci0),
        al_list(al_cons("abi", abiv))
      ),
    },
    xa_air_blk_term(cb0),
    nullptr
  );
  return xa_air_mk_fn(
    xa_air_fn_name(fc),
    xa_air_fn_params(fc),
    xa_air_fn_rets(fc),
    xa_air_fn_effects(fc),
    xa_air_fn_caps(fc),
    std::vector<AlVal>{nb},
    xa_air_fn_valtbl(fc),
    xa_air_fn_valord(fc),
    xa_air_fn_blkidx(fc),
    nullptr
  );
}

/// M1-Opus unit check: parsed W13-B internal attrs fail `xa-air-verify-str` and inconsistent `(attr abi ...)` fails `xa-air-verify-mod`.
[[nodiscard]] AlVal xa_air_w13b_verify_st(auto acc) {
  const auto p_rmv = xa_air_verify_str("(air-module m (func f ((a val)) -> (val) (attrs raw-mv) (block e ((a val)) (ret a))))");
  const auto p_v2 = xa_air_verify_str("(air-module m (func f ((a val)) -> (val) (attrs raw-f64-v2) (block e ((a val)) (ret a))))");
  const auto p_cw = xa_air_verify_str("(air-module m (func f ((a val)) -> (val) (attrs closed-world) (block e ((a val)) (ret a))))");
  const auto pr = xa_air_parse_str("(air-module m (func g ((a val)) -> (val val) (block e ((a val)) (ret a a))) (func c ((a val)) -> (val) (block e ((a val)) (= ((x val) (y val)) (call.u (sym g) a)) (ret x))))");
  const auto fns = al_if(al_truthy(al_head(pr)), [&]() { return xa_air_mod_funcs(al_tail(pr)); }, [&]() { return nullptr; });
  const auto fg = al_nth(int64_t{0}, fns);
  const auto fc = al_nth(int64_t{1}, fns);
  const auto fg_rmv = xa_air_mk_fn(
    xa_air_fn_name(fg),
    xa_air_fn_params(fg),
    xa_air_fn_rets(fg),
    xa_air_fn_effects(fg),
    xa_air_fn_caps(fg),
    xa_air_fn_blocks(fg),
    xa_air_fn_valtbl(fg),
    xa_air_fn_valord(fg),
    xa_air_fn_blkidx(fg),
    al_list("closed-world", "raw-mv")
  );
  const auto cb0 = al_at_c<0>(xa_air_fn_blocks(fc));
  const auto ci0 = al_at_c<0>(xa_air_blk_insts(cb0));
  const auto v_miss = xa_air_verify_mod(xa_air_mk_mod("m", nullptr, al_list(fg_rmv, fc), nullptr));
  const auto v_bad = xa_air_verify_mod(
    xa_air_mk_mod(
      "m",
      nullptr,
      al_list(
        fg_rmv,
        xa_air_w13b_mk_abi_c(
          fc,
          cb0,
          ci0,
          sexp(
            sexp(al_sym("raw-f64-v2")),
            sexp(al_sym("params"), "val"),
            sexp(al_sym("rets"), "val", "val")
          )
        )
      ),
      nullptr
    )
  );
  const auto v_swap = xa_air_verify_mod(
    xa_air_mk_mod(
      "m",
      nullptr,
      al_list(
        fg_rmv,
        xa_air_w13b_mk_abi_c(
          fc,
          cb0,
          ci0,
          sexp(
            sexp(al_sym("raw-mv")),
            sexp(al_sym("rets"), "val"),
            sexp(al_sym("params"), "val", "val")
          )
        )
      ),
      nullptr
    )
  );
  const auto v_stale = xa_air_verify_mod(
    xa_air_mk_mod(
      "m",
      nullptr,
      al_list(
        fg,
        xa_air_w13b_mk_abi_c(
          fc,
          cb0,
          ci0,
          sexp(
            sexp(al_sym("raw-mv")),
            sexp(al_sym("params"), "val"),
            sexp(al_sym("rets"), "val", "val")
          )
        )
      ),
      nullptr
    )
  );
  const auto e1 = al_if((al_is_null(al_head(p_rmv)) && al_is_null(al_head(p_v2)) && al_is_null(al_head(p_cw))), [&]() { return acc; }, [&]() { return al_cons("w13b-reserved-attr-parse", acc); });
  const auto e2 = [&]() -> AlVal {
    if (al_is_null(al_head(v_miss)) &&
      al_is_null(al_head(v_bad)) &&
      al_is_null(al_head(v_swap)) &&
      al_is_null(al_head(v_stale))) {
      return e1;
    } else {
      return al_cons("w13b-verify-abi-mod", e1);
    }
  }();
  return e2;
}

/// Build a string of `n` NUL bytes for minimal XAO7 framing selftest fixtures.
[[nodiscard]] AlVal xa_air_st_zeros(auto n, auto acc) {
  if (n <= int64_t{0}) {
    return al_bytes_concat(acc);
  } else {
    return xa_air_st_zeros(al_fx_sub(n, int64_t{1}), al_cons(al_bytes_byte(int64_t{0}), acc));
  }
}

