// [Alien pure view (cpp) | 181 fns, 0 structs | 3 effectful]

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
template <typename A, typename B> inline auto al_shl(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) << (static_cast<uint64_t>(static_cast<int64_t>(b)) & 63ULL));
  } else { (void)a; (void)b; return AlVal{}; }
}
template <typename A, typename B> inline auto al_shr(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a))) >> (static_cast<uint64_t>(static_cast<int64_t>(b)) & 63ULL);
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
template <typename A, typename B> inline auto al_fx_mul(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) * static_cast<uint64_t>(static_cast<int64_t>(b)));
  } else { return AlVal(a) * AlVal(b); }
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
template <typename T> inline bool al_is_vec(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (requires { x.size(); x.data(); } && !std::is_same_v<D, std::string>) { (void)x; return true; }
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_vec(*x);
  else { (void)x; return false; }
}
template <typename T> inline bool al_is_sym(const T& x) {
  if constexpr (requires { x.is_sym(); }) return x.is_sym();
  else if constexpr (requires { x.name; requires std::is_same_v<std::decay_t<decltype(x.name)>, std::string>; }) { (void)x; return true; }
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_sym(*x);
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
template <typename T> inline bool al_is_f64(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_floating_point_v<D>) { (void)x; return true; }
  else if constexpr (requires { x.is_f64(); }) return x.is_f64();
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_f64(*x);
  else { (void)x; return false; }
}
template <typename T> inline bool al_is_map(const T& x) {
  if constexpr (requires { typename std::decay_t<T>::mapped_type; }) { (void)x; return true; }
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_map(*x);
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
template <typename C, typename I> inline auto al_nth(const C& c, const I& i) { return al_at(c, i); }
template <typename C, typename I> inline auto al_vec_ref(const C& c, const I& i) { return al_at(c, i); }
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
template <typename M> inline auto al_map_keys(const M& m) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; }) {
    std::vector<typename DM::key_type> out; out.reserve(m.size());
    for (const auto& kv : m) out.push_back(kv.first);
    return out;
  } else { (void)m; return std::vector<AlVal>{}; }
}
[[noreturn]] inline AlVal al_error(const AlVal& msg) { throw std::runtime_error(al_str(msg)); }
[[noreturn]] inline AlVal al_big_int(const char* s) { throw std::overflow_error(std::string("Alien integer literal ") + s + " exceeds the C++20 view's 64-bit range"); }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline std::string al_format_sexp(const AlVal&) { return {}; }
inline std::string al_string_downcase(std::string s) {
  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }
  return s;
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
inline AlVal al_print(const AlVal&) { return nullptr; }
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }
inline std::string al_read_file(const std::string&) { return {}; }
inline std::vector<std::string> al_sys_argv() { return {}; }

[[nodiscard]] AlVal xa_be_wasm_init_heap_pages(auto mc);
[[nodiscard]] AlVal xa_be_wasm_env_import_p(auto imps, auto field);
[[nodiscard]] AlVal xa_be_wasm_quote_refs_list(auto xs, auto mod, auto ref);
[[nodiscard]] AlVal xa_be_wasm_peep_setget(auto body, auto np);
[[nodiscard]] AlVal xa_be_wasm_gd_match_chk_sub(auto b_sub, auto v, auto err, auto uc);

/// Keep the scaffolding readiness query until all SIMD128 lowering has moved to this shard.
[[nodiscard]] AlVal xa_be_wasm_vec_ready_p() {
  return nullptr;
}

/// Select the exact fused helper at the AIR precision; subtraction is a distinct operation, not a negation.
// local
[[nodiscard]] AlVal xa_be_wasm_fma_helper(auto f32p, auto sub_p) {
  if (al_truthy(sub_p)) {
    if (al_truthy(f32p)) {
      return "rt_fmsub_soft_f32";
    } else {
      return "rt_fmsub_soft_f64";
    }
  } else if (al_truthy(f32p)) {
    return "rt_fma_soft_f32";
  } else {
    return "rt_fma_soft_f64";
  }
}

/// Lower scalar fused add or c - a*b without an intermediate floating-point operation or width change.
[[nodiscard]] AlVal xa_be_wasm_emit_fma(auto ins, auto sub_p, auto fx, auto mc, auto acc) {
  const auto d = al_head(xa_air_inst_dsts(ins));
  const auto f32p = al_equal(xa_be_wasm_tyname(xa_air_v_dst_type(d)), "f32");
  const auto vt = (al_truthy(f32p) ? int64_t{125} : int64_t{124});
  const auto r = xa_be_wasm_ops(xa_air_inst_args(ins), al_list(vt, vt, vt), fx, mc, acc);
  const auto a = xa_obj_wasm_call(
    xa_be_wasm_fidx(xa_be_wasm_fma_helper(f32p, sub_p), al_tail(r)),
    al_head(r)
  );
  return al_cons(xa_be_wasm_set(xa_air_v_dst_name(d), vt, fx, a), al_tail(r));
}

/// Map both FP16 shapes to the same exact bit-conversion ABI.
// local
[[nodiscard]] AlVal xa_be_wasm_f16_helper(auto widen_p) {
  if (al_truthy(widen_p)) {
    return "rt_f16_to_f32";
  } else {
    return "rt_f32_to_f16";
  }
}

/// Convert a raw half word or a binary32 value without routing through binary64.
[[nodiscard]] AlVal xa_be_wasm_emit_f16(auto ins, auto widen_p, auto fx, auto mc, auto acc) {
  const auto d = xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins)));
  const auto r = xa_be_wasm_op(
    al_head(xa_air_inst_args(ins)),
    (al_truthy(widen_p) ? int64_t{126} : int64_t{125}),
    nullptr,
    fx,
    mc,
    acc
  );
  const auto a = xa_obj_wasm_call(
    xa_be_wasm_fidx(xa_be_wasm_f16_helper(widen_p), al_tail(r)),
    al_head(r)
  );
  return al_cons(xa_be_wasm_set(d, (al_truthy(widen_p) ? int64_t{125} : int64_t{126}), fx, a), al_tail(r));
}

/// Push one native-width lane without promoting f32 or altering its bit pattern.
// local
[[nodiscard]] AlVal xa_be_wasm_lane(auto op, auto code, auto k, auto fx, auto mc, auto acc) {
  const auto r = xa_be_wasm_op(op, int64_t{123}, nullptr, fx, mc, acc);
  return al_cons(xa_obj_wasm_simd_lane(code, k, al_head(r)), al_tail(r));
}

/// Rebuild a fused float vector by applying the exact scalar helper independently to each lane.
// local
[[nodiscard]] AlVal xa_be_wasm_vfma_lanes(auto args, auto f32p, auto k, auto n, auto call_idx, auto fx, auto mc, auto acc) {
  if (k >= n) {
    return al_cons(acc, mc);
  } else {
    const auto code = (al_truthy(f32p) ? int64_t{31} : int64_t{33});
    const auto ra = xa_be_wasm_lane(al_nth(int64_t{0}, args), code, k, fx, mc, acc);
    const auto rb = xa_be_wasm_lane(al_nth(int64_t{1}, args), code, k, fx, al_tail(ra), al_head(ra));
    const auto rc = xa_be_wasm_lane(al_nth(int64_t{2}, args), code, k, fx, al_tail(rb), al_head(rb));
    const auto a = xa_obj_wasm_simd_lane(
      (al_truthy(f32p) ? int64_t{32} : int64_t{34}),
      k,
      xa_obj_wasm_call(call_idx, al_head(rc))
    );
    return xa_be_wasm_vfma_lanes(
      args,
      f32p,
      al_fx_add(k, int64_t{1}),
      n,
      call_idx,
      fx,
      al_tail(rc),
      a
    );
  }
}

/// Lower integer v.fma lanes as a wrapping product and wrapping sum.
// local
[[nodiscard]] AlVal xa_be_wasm_vfma_int(auto args, auto ety, auto fx, auto mc, auto acc) {
  const auto a = al_nth(int64_t{0}, args);
  const auto b = al_nth(int64_t{1}, args);
  const auto r0 = al_if(al_equal(ety, "i8"), [&]() { return xa_be_wasm_emit_v_i8mul(a, b, fx, mc, acc); }, [&]() { return xa_be_wasm_vpush2(a, b, xa_be_wasm_vbin_code("v.mul", ety), fx, mc, acc); });
  const auto r1 = xa_be_wasm_op(
    al_nth(int64_t{2}, args),
    int64_t{123},
    nullptr,
    fx,
    al_tail(r0),
    al_head(r0)
  );
  return al_cons(xa_obj_wasm_simd(xa_be_wasm_vbin_code("v.add", ety), al_head(r1)), al_tail(r1));
}

/// Select lane-wise exact float fusion or the existing wrapping integer behavior for v.fma.
[[nodiscard]] AlVal xa_be_wasm_emit_vfma(auto ins, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto d = xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins)));
  const auto vi = xa_be_wasm_vinfo(xa_be_wasm_vop_ty(al_head(args), fx));
  const auto ety = al_head(vi);
  const auto r = [&]() -> AlVal {
    if (al_truthy(xa_be_wasm_vfl_p(ety))) {
      const auto f32p = al_equal(ety, "f32");
      const auto idx = xa_be_wasm_fidx(xa_be_wasm_fma_helper(f32p, nullptr), mc);
      const auto r0 = xa_be_wasm_op(al_head(args), int64_t{123}, nullptr, fx, mc, acc);
      return xa_be_wasm_vfma_lanes(
        args,
        f32p,
        int64_t{0},
        al_nth(int64_t{1}, vi),
        idx,
        fx,
        al_tail(r0),
        al_head(r0)
      );
    } else {
      return xa_be_wasm_vfma_int(args, ety, fx, mc, acc);
    }
  }();
  return al_cons(xa_be_wasm_set(d, int64_t{123}, fx, al_head(r)), al_tail(r));
}

/// Widen four unsigned half-word patterns from the selected half of the source vector.
// local
[[nodiscard]] AlVal xa_be_wasm_vf16_widen(auto src, auto base, auto k, auto idx, auto fx, auto mc, auto acc) {
  if (k >= int64_t{4}) {
    return al_cons(acc, mc);
  } else {
    const auto r = xa_be_wasm_lane(src, int64_t{25}, al_fx_add(base, k), fx, mc, acc);
    const auto a = xa_obj_wasm_simd_lane(
      int64_t{32},
      k,
      xa_obj_wasm_call(idx, al_cons(int64_t{173}, al_head(r)))
    );
    return xa_be_wasm_vf16_widen(src, base, al_fx_add(k, int64_t{1}), idx, fx, al_tail(r), a);
  }
}

/// Round four binary32 lanes and insert the returned half words at the given result offset.
// local
[[nodiscard]] AlVal xa_be_wasm_vf16_narrow(auto src, auto base, auto k, auto idx, auto fx, auto mc, auto acc) {
  if (k >= int64_t{4}) {
    return al_cons(acc, mc);
  } else {
    const auto r = xa_be_wasm_lane(src, int64_t{31}, k, fx, mc, acc);
    const auto a = xa_obj_wasm_simd_lane(
      int64_t{26},
      al_fx_add(base, k),
      al_cons(int64_t{167}, xa_obj_wasm_call(idx, al_head(r)))
    );
    return xa_be_wasm_vf16_narrow(src, base, al_fx_add(k, int64_t{1}), idx, fx, al_tail(r), a);
  }
}

/// Build the FP16 SIMD result entirely on the operand stack, without raw shadow-stack scratch.
[[nodiscard]] AlVal xa_be_wasm_emit_vf16(auto ins, auto widen_p, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto d = xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins)));
  const auto idx = xa_be_wasm_fidx(xa_be_wasm_f16_helper(widen_p), mc);
  const auto a0 = xa_obj_wasm_simd_bytes(
    int64_t{12},
    xa_be_wasm_vconst_rep(int64_t{0}, int64_t{8}, int64_t{2}, nullptr),
    acc
  );
  const auto r = [&]() -> AlVal {
    if (al_truthy(widen_p)) {
      return xa_be_wasm_vf16_widen(
        al_head(args),
        al_fx_mul(int64_t{4}, xa_air_v_op_arg1(al_nth(int64_t{1}, args))),
        int64_t{0},
        idx,
        fx,
        mc,
        a0
      );
    } else {
      const auto lo = xa_be_wasm_vf16_narrow(al_head(args), int64_t{0}, int64_t{0}, idx, fx, mc, a0);
      return xa_be_wasm_vf16_narrow(
        al_nth(int64_t{1}, args),
        int64_t{4},
        int64_t{0},
        idx,
        fx,
        al_tail(lo),
        al_head(lo)
      );
    }
  }();
  return al_cons(xa_be_wasm_set(d, int64_t{123}, fx, al_head(r)), al_tail(r));
}

/// Push a signed byte dot's four pair sums from the selected half of both inputs.
// local
[[nodiscard]] AlVal xa_be_wasm_sdot_byte_half(auto a, auto b, auto extend, auto fx, auto mc, auto acc) {
  const auto ra = xa_be_wasm_op(a, int64_t{123}, nullptr, fx, mc, acc);
  const auto rb = xa_be_wasm_op(
    b,
    int64_t{123},
    nullptr,
    fx,
    al_tail(ra),
    xa_obj_wasm_simd(extend, al_head(ra))
  );
  return al_cons(xa_obj_wasm_simd(int64_t{186}, xa_obj_wasm_simd(extend, al_head(rb))), al_tail(rb));
}

/// Combine the selected pair sums across both halves; recompute the dots to avoid scratch locals.
// local
[[nodiscard]] AlVal xa_be_wasm_sdot_byte_shuffle(auto a, auto b, auto mask, auto fx, auto mc, auto acc) {
  const auto lo = xa_be_wasm_sdot_byte_half(a, b, int64_t{135}, fx, mc, acc);
  const auto hi = xa_be_wasm_sdot_byte_half(a, b, int64_t{136}, fx, al_tail(lo), al_head(lo));
  return al_cons(xa_obj_wasm_simd_bytes(int64_t{13}, mask, al_head(hi)), al_tail(hi));
}

/// Lower signed dot and add the i32x4 accumulator with wrapping SIMD128 addition.
[[nodiscard]] AlVal xa_be_wasm_emit_vsdot(auto ins, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto a = al_nth(int64_t{1}, args);
  const auto b = al_nth(int64_t{2}, args);
  const auto d0 = xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins)));
  const auto ety = al_head(xa_be_wasm_vinfo(xa_be_wasm_vop_ty(a, fx)));
  const auto r0 = xa_be_wasm_op(al_head(args), int64_t{123}, nullptr, fx, mc, acc);
  const auto r = [&]() -> AlVal {
    if (al_equal(ety, "i16")) {
      return xa_be_wasm_vpush2(a, b, int64_t{186}, fx, al_tail(r0), al_head(r0));
    } else {
      const auto ev = xa_be_wasm_sdot_byte_shuffle(
        a,
        b,
        sexp(
          int64_t{0},
          int64_t{1},
          int64_t{2},
          int64_t{3},
          int64_t{8},
          int64_t{9},
          int64_t{10},
          int64_t{11},
          int64_t{16},
          int64_t{17},
          int64_t{18},
          int64_t{19},
          int64_t{24},
          int64_t{25},
          int64_t{26},
          int64_t{27}
        ),
        fx,
        al_tail(r0),
        al_head(r0)
      );
      const auto od = xa_be_wasm_sdot_byte_shuffle(
        a,
        b,
        sexp(
          int64_t{4},
          int64_t{5},
          int64_t{6},
          int64_t{7},
          int64_t{12},
          int64_t{13},
          int64_t{14},
          int64_t{15},
          int64_t{20},
          int64_t{21},
          int64_t{22},
          int64_t{23},
          int64_t{28},
          int64_t{29},
          int64_t{30},
          int64_t{31}
        ),
        fx,
        al_tail(ev),
        al_head(ev)
      );
      return al_cons(xa_obj_wasm_simd(int64_t{174}, al_head(od)), al_tail(od));
    }
  }();
  return al_cons(xa_be_wasm_set(d0, int64_t{123}, fx, xa_obj_wasm_simd(int64_t{174}, al_head(r))), al_tail(r));
}

/// Lower one zero-argument AIR-L SIMD test body with the ordinary function encoder and memory-check stub.
[[nodiscard]] AlVal xa_be_wasm_sdot_fixture_bytes(auto src) {
  const auto parsed = xa_air_parse_str(src);
  const auto m = [&]() -> AlVal {
    if (al_truthy(xa_air_err_p(parsed))) {
      throw std::runtime_error(al_str(al_tail(parsed)));
    } else {
      return al_tail(parsed);
    }
  }();
  const auto ok = xa_air_verify_mod_opts(m, true);
  const auto fns = [&]() -> AlVal {
    if (al_truthy(al_head(ok))) {
      return xa_air_mod_funcs(m);
    } else {
      throw std::runtime_error(al_str(xa_air_drv_join_errs(al_nth(int64_t{1}, ok), "")));
    }
  }();
  const auto infos = al_put(al_put(al_put(AlMap{}, "rt_wasm_oob_trap", sexp(int64_t{0})), "rt_wasm_stack_trap", sexp(int64_t{0})), "__wasm_chk16_off", sexp(int64_t{2}));
  const auto mc = al_put(al_put(AlMap{}, "nogc", AlMap{}), "fns", infos);
  const auto chk = al_nth(int64_t{1}, xa_be_wasm_stub_body("__wasm_chk16_off", mc));
  return xa_obj_wasm_emit(
    al_list(
      al_cons(al_sym("types"), sexp(
        sexp(nullptr, sexp(int64_t{126})),
        sexp(nullptr, nullptr),
        sexp(sexp(int64_t{126}, int64_t{126}), sexp(int64_t{127}))
      )),
      al_cons(al_sym("imports"), sexp(sexp("host", "trap", int64_t{1}), sexp("host", "unused", int64_t{1}))),
      al_cons(al_sym("funcs"), al_list(
        al_list(int64_t{2}, nullptr, al_reverse(chk)),
        xa_be_wasm_simd_fn(al_head(fns), int64_t{0}, int64_t{0}, mc)
      )),
      al_cons(al_sym("memory"), sexp(int64_t{19}, int64_t{19})),
      al_cons(al_sym("globals"), xa_be_wasm_globals(int64_t{1245184}, int64_t{0}, int64_t{0}, mc)),
      al_cons(al_sym("exports"), sexp(sexp("check", int64_t{0}, int64_t{3}), sexp("memory", int64_t{2}, int64_t{0})))
    )
  );
}

/// Use the production shaker and emitter for raw SIMD tests that require exact runtime fallbacks.
// local
// effects: (!io !fs-ro !try !jit)
[[nodiscard]] AlVal xa_be_wasm_fpx_fixture_bytes(auto src) {
  const auto parsed = xa_air_parse_str(src);
  const auto raw = [&]() -> AlVal {
    if (al_truthy(xa_air_err_p(parsed))) {
      throw std::runtime_error(al_str(al_tail(parsed)));
    } else {
      return al_tail(parsed);
    }
  }();
  const auto verified = xa_air_m4b_require_verified(xa_air_verify_mod_opts(raw, true));
  const auto td = xa_tgt_lookup("wasm32-unknown-unknown");
  const auto p = xa_obj_prep_lmod(
    sexp(
      sexp(al_sym("extern-c"), al_sym("dummy"), "dummy", nullptr, al_sym("->"), al_sym("i64")),
      sexp(al_sym("def"), al_sym("noop"), nullptr, al_sym("!ffi"), sexp(al_sym("dummy")))
    ),
    td,
    nullptr,
    "",
    nullptr,
    nullptr,
    "all",
    true,
    nullptr,
    nullptr,
    nullptr,
    nullptr
  );
  const auto prepared = al_nth(int64_t{1}, p);
  const auto m = xa_air_mk_mod(
    "fixture",
    xa_air_mod_data(prepared),
    xa_append_fast(xa_air_mod_funcs(raw), xa_air_mod_funcs(prepared)),
    al_cons("privileged", xa_air_mod_attrs(prepared))
  );
  return xa_be_wasm_compile_mod(
    al_nth(int64_t{0}, p),
    m,
    al_nth(int64_t{2}, p),
    al_nth(int64_t{3}, p),
    al_nth(int64_t{4}, p),
    nullptr,
    "",
    nullptr,
    al_nth(int64_t{6}, p),
    td,
    int64_t{65536}
  );
}

/// Write the signed-dot encoding fixture or a full-runtime FP regression fixture.
// effects: (!io !fs !try !jit)
[[nodiscard]] AlVal xa_be_wasm_sdot_fixture_cli() {
  const auto args = xa_obj_cli_after_dd(al_sys_argv());
  const auto src = al_read_file(al_head(args));
  (void)(xa_obj_write_file(
    al_nth(int64_t{1}, args),
    al_if(al_truthy(al_nth(int64_t{2}, args)), [&]() { return xa_be_wasm_fpx_fixture_bytes(src); }, [&]() { return xa_be_wasm_sdot_fixture_bytes(src); })
  ));
  return int64_t{0};
}

/// Resolve and validate wasm32 linear-memory limits and import mode, returning `(list init-pages max-pages import-p)`.
/// The maximum must hold the static image plus the startup heap (xa-be-wasm-init-heap-pages), and an imported memory
/// owns the `env.memory` import name, which no function import of `imports` may reuse (the module could never link).
/// Placed in this shard to keep xa_be_wasm.aln below the 3,000-line file cap.
[[nodiscard]] AlVal xa_be_wasm_mem_plan(auto image_pages, auto wasi, auto imports, auto mc) {
  const auto raw_max = xa_be_wasm_o(mc, "max-pages");
  const auto max_pages = al_if(al_is_int(raw_max), [&]() { return raw_max; }, [&]() { return xa_be_wasm_max_pages(); });
  [[maybe_unused]] const auto _mchk = [&]() -> AlVal {
    if ((max_pages < int64_t{1}) || (max_pages > int64_t{65536})) {
      throw std::runtime_error(al_str(al_cat("xa-be-wasm: invalid max-pages ", al_str(max_pages), " (expected 1..65536)")));
    } else {
      return true;
    }
  }();
  const auto imp_mem = (!(al_is_null(xa_be_wasm_o(mc, "import-memory"))));
  [[maybe_unused]] const auto _ichk = [&]() -> AlVal {
    if (al_truthy(imp_mem) && al_truthy(wasi)) {
      throw std::runtime_error(al_str("xa-be-wasm: --wasm-import-memory is only supported on wasm32-web (wasm32-unknown-unknown)"));
    } else {
      return true;
    }
  }();
  [[maybe_unused]] const auto _cchk = [&]() -> AlVal {
    if (al_truthy(imp_mem) && al_truthy(xa_be_wasm_env_import_p(imports, "memory"))) {
      throw std::runtime_error(al_str(al_cat("xa-be-wasm: --wasm-import-memory reserves the env.memory import, but extern-c symbol ", "\"memory\" also imports env.memory (rename the extern-c symbol)")));
    } else {
      return true;
    }
  }();
  const auto raw_min = xa_be_wasm_o(mc, "min-pages");
  const auto min_pages = [&]() -> AlVal {
    if (al_is_int(raw_min)) {
      return raw_min;
    } else if (max_pages < int64_t{128}) {
      return max_pages;
    } else {
      return int64_t{128};
    }
  }();
  [[maybe_unused]] const auto _nchk = [&]() -> AlVal {
    if ((min_pages < int64_t{1}) || (min_pages > max_pages)) {
      throw std::runtime_error(al_str(al_cat("xa-be-wasm: min-pages (", al_str(min_pages), ") exceeds max-pages (", al_str(max_pages), ")")));
    } else {
      return true;
    }
  }();
  const auto init_pages = al_if((image_pages > min_pages), [&]() { return image_pages; }, [&]() { return min_pages; });
  const auto need_pages = al_fx_add(image_pages, xa_be_wasm_init_heap_pages(mc));
  if (image_pages >= max_pages) {
    throw std::runtime_error(al_str(al_cat("xa-be-wasm: static image (", al_str(image_pages), " pages) meets or exceeds wasm32 memory maximum (", al_str(max_pages), " pages)")));
  } else if (need_pages > max_pages) {
    throw std::runtime_error(al_str(al_cat("xa-be-wasm: wasm32 memory maximum (", al_str(max_pages), " pages) cannot hold the static image (", al_str(image_pages), " pages) plus the runtime startup heap; it needs at least ", al_str(need_pages), " pages")));
  } else {
    return al_list(init_pages, max_pages, imp_mem);
  }
}

/// Whole 64 KiB pages the runtime maps above the static image while it starts (rt_init_main_tc): the --gc-size
/// nursery and the 135168-byte symbol table. A smaller maximum builds a module whose initialization always fails.
[[nodiscard]] AlVal xa_be_wasm_init_heap_pages(auto mc) {
  const auto nb = xa_be_wasm_mg(mc, "nursery");
  return al_div(al_fx_add(al_fx_add(al_if(al_is_int(nb), [&]() { return nb; }, [&]() { return int64_t{4194304}; }), int64_t{135168}), int64_t{65535}), int64_t{65536});
}

/// True when an import entry of `imps` (`(module field ...)`) is `env.<field>`.
[[nodiscard]] AlVal xa_be_wasm_env_import_p(auto imps, auto field) {
  if (al_is_null(imps)) {
    return nullptr;
  } else if (al_equal(al_nth(int64_t{0}, al_head(imps)), "env") &&
    al_equal(al_nth(int64_t{1}, al_head(imps)), field)) {
    return true;
  } else {
    return xa_be_wasm_env_import_p(al_tail(imps), field);
  }
}

/// Scan one forward unresolved Wasm body for direct call/ref targets (`call`/`return_call`/`ref.func`/`tbr`),
/// data-label placeholders (`a32`/`a64`), and lazy thunk-slot placeholders (`tslot`).
[[nodiscard]] AlVal xa_be_wasm_scan_rec_body(auto xs, auto oob_fidx, auto tgs, auto refs, auto tns) {
  if (al_is_null(xs)) {
    return al_list(tgs, refs, tns);
  } else if (al_is_pair(al_head(xs))) {
    const auto h = al_head(al_head(xs));
    if (al_eq(h, al_sym("a32")) || al_eq(h, al_sym("a64"))) {
      return xa_be_wasm_scan_rec_body(
        al_tail(xs),
        oob_fidx,
        tgs,
        al_cons(al_nth(int64_t{1}, al_head(xs)), refs),
        tns
      );
    } else if (al_eq(h, al_sym("tslot"))) {
      return xa_be_wasm_scan_rec_body(
        al_tail(xs),
        oob_fidx,
        tgs,
        refs,
        al_cons(al_nth(int64_t{1}, al_head(xs)), tns)
      );
    } else if (al_eq(h, al_sym("tbr"))) {
      return xa_be_wasm_scan_rec_body(al_tail(xs), oob_fidx, al_cons(oob_fidx, tgs), refs, tns);
    } else {
      return xa_be_wasm_scan_rec_body(al_tail(xs), oob_fidx, tgs, refs, tns);
    }
  } else if ((al_head(xs) == int64_t{16}) ||
    (al_head(xs) == int64_t{18}) ||
    (al_head(xs) == int64_t{210})) {
    const auto r = xa_obj_wasm_pp_uleb(al_tail(xs), int64_t{0}, int64_t{1});
    return xa_be_wasm_scan_rec_body(al_tail(r), oob_fidx, al_cons(al_head(r), tgs), refs, tns);
  } else {
    return xa_be_wasm_scan_rec_body(
      al_head(xa_obj_wasm_pp_copy_imm(al_head(xs), al_tail(xs), nullptr)),
      oob_fidx,
      tgs,
      refs,
      tns
    );
  }
}

/// Scan all pre-finished records starting at index `idx`, building `(list callmap refmap tslotmap)`.
[[nodiscard]] AlVal xa_be_wasm_scan_recs(auto recs, auto idx, auto oob_fidx, auto cmap, auto rmap, auto tmap) {
  if (al_is_null(recs)) {
    return al_list(cmap, rmap, tmap);
  } else {
    const auto sr = xa_be_wasm_scan_rec_body(
      al_reverse(al_nth(int64_t{4}, al_head(recs))),
      oob_fidx,
      nullptr,
      nullptr,
      nullptr
    );
    return xa_be_wasm_scan_recs(
      al_tail(recs),
      al_fx_add(idx, int64_t{1}),
      oob_fidx,
      al_put(cmap, idx, al_nth(int64_t{0}, sr)),
      al_put(rmap, idx, al_nth(int64_t{1}, sr)),
      al_put(tmap, idx, al_nth(int64_t{2}, sr))
    );
  }
}

/// First non-label opcode in a forward data block, or -1 if none.
// local
[[nodiscard]] AlVal xa_be_wasm_blk_first_op(auto ins) {
  if (al_is_null(ins)) {
    return int64_t{-1};
  } else if (al_head(al_head(ins)) == int64_t{0}) {
    return xa_be_wasm_blk_first_op(al_tail(ins));
  } else {
    return al_head(al_head(ins));
  }
}

/// Finalize one reversed data block with its leading align directives, enforcing align8 before quad/zero payloads.
// local
[[nodiscard]] AlVal xa_be_wasm_finalize_blk(auto al_rev, auto body_rev) {
  const auto body = al_reverse(body_rev);
  const auto fop = xa_be_wasm_blk_first_op(body);
  if (al_is_pair(al_rev)) {
    return xa_append_fast(al_reverse(al_rev), body);
  } else if ((fop == int64_t{46}) || (fop == int64_t{47}) || (fop == int64_t{49})) {
    return al_cons(al_list(int64_t{50}), body);
  } else {
    return body;
  }
}

/// True when reversed block body `body` contains any data payload op (anything other than label/align8/align16).
// local
[[nodiscard]] AlVal xa_be_wasm_body_has_payload_p(auto body) {
  if (al_is_null(body)) {
    return nullptr;
  } else {
    const auto op = al_head(al_head(body));
    if ((op == int64_t{0}) || (op == int64_t{50}) || (op == int64_t{51})) {
      return xa_be_wasm_body_has_payload_p(al_tail(body));
    } else {
      return true;
    }
  }
}

/// Split normalized data IR into atomic `(list labels insts)` blocks, keeping `rt_static_roots_start..end` contiguous.
/// Fails closed if any data payload appears without a preceding label.
[[nodiscard]] AlVal xa_be_wasm_split_data_blocks(auto ins, auto al, auto lbls, auto body, auto in_roots, auto acc) {
  if (al_is_null(ins)) {
    if (al_is_pair(body) && al_is_null(lbls)) {
      throw std::runtime_error(al_str("xa-be-wasm-split-data-blocks: unlabeled data item"));
    } else {
      return al_reverse(al_if(al_is_pair(lbls), [&]() { return al_cons(al_list(lbls, xa_be_wasm_finalize_blk(al, body)), acc); }, [&]() { return acc; }));
    }
  } else {
    const auto x = al_head(ins);
    const auto op = al_head(x);
    if (al_truthy(in_roots)) {
      const auto lbls1 = al_if((op == int64_t{0}), [&]() { return al_cons(al_nth(int64_t{1}, x), lbls); }, [&]() { return lbls; });
      const auto body1 = al_cons(x, body);
      if ((op == int64_t{0}) && al_equal(al_nth(int64_t{1}, x), "rt_static_roots_end")) {
        return xa_be_wasm_split_data_blocks(
          al_tail(ins),
          nullptr,
          nullptr,
          nullptr,
          nullptr,
          al_cons(al_list(lbls1, xa_be_wasm_finalize_blk(al, body1)), acc)
        );
      } else {
        return xa_be_wasm_split_data_blocks(al_tail(ins), al, lbls1, body1, true, acc);
      }
    } else if ((op == int64_t{50}) || (op == int64_t{51})) {
      if (al_truthy(xa_be_wasm_body_has_payload_p(body))) {
        if (al_is_null(lbls)) {
          throw std::runtime_error(al_str("xa-be-wasm-split-data-blocks: unlabeled data item"));
        } else {
          return xa_be_wasm_split_data_blocks(
            al_tail(ins),
            al_list(x),
            nullptr,
            nullptr,
            nullptr,
            al_cons(al_list(lbls, xa_be_wasm_finalize_blk(al, body)), acc)
          );
        }
      } else if (al_is_pair(body)) {
        return xa_be_wasm_split_data_blocks(al_tail(ins), al, lbls, al_cons(x, body), nullptr, acc);
      } else {
        return xa_be_wasm_split_data_blocks(al_tail(ins), al_cons(x, al), lbls, body, nullptr, acc);
      }
    } else if (op == int64_t{0}) {
      const auto nm = al_nth(int64_t{1}, x);
      if (al_equal(nm, "rt_static_roots_start")) {
        if (al_is_pair(body) && al_is_null(lbls)) {
          throw std::runtime_error(al_str("xa-be-wasm-split-data-blocks: unlabeled data item"));
        } else {
          const auto acc1 = al_if(al_is_pair(lbls), [&]() { return al_cons(al_list(lbls, xa_be_wasm_finalize_blk(al, body)), acc); }, [&]() { return acc; });
          return xa_be_wasm_split_data_blocks(
            al_tail(ins),
            al_if(al_is_pair(body), [&]() { return nullptr; }, [&]() { return al; }),
            al_list(nm),
            al_list(x),
            true,
            acc1
          );
        }
      } else if (al_truthy(xa_be_wasm_body_has_payload_p(body))) {
        if (al_is_null(lbls)) {
          throw std::runtime_error(al_str("xa-be-wasm-split-data-blocks: unlabeled data item"));
        } else {
          return xa_be_wasm_split_data_blocks(
            al_tail(ins),
            nullptr,
            al_list(nm),
            al_list(x),
            nullptr,
            al_cons(al_list(lbls, xa_be_wasm_finalize_blk(al, body)), acc)
          );
        }
      } else {
        return xa_be_wasm_split_data_blocks(
          al_tail(ins),
          al,
          al_cons(nm, lbls),
          al_cons(x, body),
          nullptr,
          acc
        );
      }
    } else if (al_is_null(lbls)) {
      throw std::runtime_error(al_str(al_cat("xa-be-wasm-split-data-blocks: unlabeled data item op ", al_str(op))));
    } else {
      return xa_be_wasm_split_data_blocks(al_tail(ins), al, lbls, al_cons(x, body), nullptr, acc);
    }
  }
}

/// True when any label in `lbls` is present in `ref`.
// local
[[nodiscard]] AlVal xa_be_wasm_blk_live_p(auto lbls, auto ref) {
  if (al_is_null(lbls)) {
    return nullptr;
  } else if (!(al_is_null(al_get(ref, al_head(lbls))))) {
    return true;
  } else {
    return xa_be_wasm_blk_live_p(al_tail(lbls), ref);
  }
}

/// Collect quad-label references from every block in `blks` that is currently live in `ref`.
// local
[[nodiscard]] AlVal xa_be_wasm_filter_blks_refs(auto blks, auto ref) {
  if (al_is_null(blks)) {
    return ref;
  } else {
    const auto b = al_head(blks);
    return xa_be_wasm_filter_blks_refs(
      al_tail(blks),
      al_if(al_truthy(xa_be_wasm_blk_live_p(al_head(b), ref)), [&]() { return xa_be_wasm_collect_data_refs(al_nth(int64_t{1}, b), ref); }, [&]() { return ref; })
    );
  }
}

/// Flatten instructions of all live blocks in `blks` in original emission order.
[[nodiscard]] AlVal xa_be_wasm_flatten_live_blks(auto blks, auto ref, auto acc) {
  if (al_is_null(blks)) {
    return al_reverse(acc);
  } else {
    const auto b = al_head(blks);
    return xa_be_wasm_flatten_live_blks(
      al_tail(blks),
      ref,
      al_if(al_truthy(xa_be_wasm_blk_live_p(al_head(b), ref)), [&]() { return xa_rev_prepend(al_nth(int64_t{1}, b), acc); }, [&]() { return acc; })
    );
  }
}

/// Insert every string in `xs` into label-set map `m`.
// local
[[nodiscard]] AlVal xa_be_wasm_put_lbls(auto xs, auto m) {
  if (al_is_null(xs)) {
    return m;
  } else {
    return xa_be_wasm_put_lbls(al_tail(xs), al_put(m, al_head(xs), true));
  }
}

/// Add all data-label references of reachable function indices `ks` from `rmap` into `ref`.
// local
[[nodiscard]] AlVal xa_be_wasm_add_fidx_refs(auto ks, auto rmap, auto ref) {
  if (al_is_null(ks)) {
    return ref;
  } else {
    return xa_be_wasm_add_fidx_refs(
      al_tail(ks),
      rmap,
      xa_be_wasm_put_lbls(al_get(rmap, al_head(ks)), ref)
    );
  }
}

/// Compute least-fixpoint data reachability across `rt-blks`, `raw-blks`, `fnclos`, and `strs`.
// local
[[nodiscard]] AlVal xa_be_wasm_data_fix(auto mod, auto funord, auto strord, auto rt_blks, auto raw_blks, auto ref) {
  const auto ref1 = xa_be_wasm_filter_blks_refs(rt_blks, ref);
  const auto ref2 = xa_be_wasm_filter_blks_refs(raw_blks, ref1);
  const auto used_clos = xa_be_wasm_used_fnclos(funord, mod, ref2, nullptr);
  const auto used_strs = xa_be_wasm_used_strs(strord, mod, ref2, nullptr);
  const auto ref3 = xa_be_wasm_collect_data_refs(
    xa_norm_insts(al_reverse(xa_emit_data_fnclos(used_clos, mod, nullptr))),
    ref2
  );
  const auto ref4 = xa_be_wasm_collect_data_refs(
    xa_norm_insts(al_reverse(xa_emit_data_strs(used_strs, mod, nullptr))),
    ref3
  );
  if (al_len(ref4) > al_len(ref)) {
    return xa_be_wasm_data_fix(mod, funord, strord, rt_blks, raw_blks, ref4);
  } else {
    return al_list(ref4, used_strs, used_clos);
  }
}

/// Collect all lazy thunk-slot function names referenced by reachable function indices `ks` via `tmap`.
// local
[[nodiscard]] AlVal xa_be_wasm_add_fidx_thunks(auto ks, auto tmap, auto acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    return xa_be_wasm_add_fidx_thunks(
      al_tail(ks),
      tmap,
      xa_rev_prepend(al_get(tmap, al_head(ks)), acc)
    );
  }
}

/// Scan closure-thunk bodies for newly reached function names `fnms`, threading `(list seen-th ord-rev tgs refs)`.
// local
[[nodiscard]] AlVal xa_be_wasm_scan_thunks_list(auto fnms, auto mc3, auto oob_fidx, auto seen_th, auto ord_rev, auto tgs, auto refs) {
  if (al_is_null(fnms)) {
    return al_list(seen_th, ord_rev, tgs, refs);
  } else {
    const auto fnm = al_head(fnms);
    if (al_is_null(fnm) || (!(al_is_null(al_get(seen_th, fnm))))) {
      return xa_be_wasm_scan_thunks_list(al_tail(fnms), mc3, oob_fidx, seen_th, ord_rev, tgs, refs);
    } else {
      const auto sr = xa_be_wasm_scan_rec_body(
        al_reverse(xa_be_wasm_thunk_body(fnm, mc3)),
        oob_fidx,
        tgs,
        refs,
        nullptr
      );
      return xa_be_wasm_scan_thunks_list(
        xa_append_fast(al_nth(int64_t{2}, sr), al_tail(fnms)),
        mc3,
        oob_fidx,
        al_put(seen_th, fnm, true),
        al_cons(fnm, ord_rev),
        al_nth(int64_t{0}, sr),
        al_nth(int64_t{1}, sr)
      );
    }
  }
}

/// Map reachable data labels `ks` that name code labels to their AIR function names onto `acc`.
// local
[[nodiscard]] AlVal xa_be_wasm_code_lbls_to_fnms(auto ks, auto mc3, auto acc) {
  if (al_is_null(ks)) {
    return acc;
  } else {
    const auto fnm = xa_be_wasm_code_lbl_name(al_head(ks), mc3);
    return xa_be_wasm_code_lbls_to_fnms(
      al_tail(ks),
      mc3,
      al_if(al_is_null(fnm), [&]() { return acc; }, [&]() { return al_cons(fnm, acc); })
    );
  }
}

/// Filter `tgs` to function indices not yet present in `seen`.
// local
[[nodiscard]] AlVal xa_be_wasm_unseen_tgs(auto tgs, auto seen, auto acc) {
  if (al_is_null(tgs)) {
    return acc;
  } else if (!(al_is_null(al_get(seen, al_head(tgs))))) {
    return xa_be_wasm_unseen_tgs(al_tail(tgs), seen, acc);
  } else {
    return xa_be_wasm_unseen_tgs(al_tail(tgs), seen, al_cons(al_head(tgs), acc));
  }
}

/// Iterate joint function + data + lazy closure-thunk reachability to a fixed point.
// local
[[nodiscard]] AlVal xa_be_wasm_joint_loop(auto roots, auto seen, auto seen_th, auto ord_rev, auto ref, auto cmap, auto rmap, auto tmap, auto mod, auto funord, auto strord, auto rt_blks, auto raw_blks, auto mc3, auto oob_fidx) {
  const auto seen1 = xa_obj_wasm_pp_reach(roots, cmap, seen);
  const auto ks = al_map_keys(seen1);
  const auto ref1 = xa_be_wasm_add_fidx_refs(ks, rmap, ref);
  const auto df = xa_be_wasm_data_fix(mod, funord, strord, rt_blks, raw_blks, ref1);
  const auto ref2 = al_nth(int64_t{0}, df);
  const auto th_cands = xa_be_wasm_code_lbls_to_fnms(
    al_map_keys(ref2),
    mc3,
    xa_be_wasm_add_fidx_thunks(ks, tmap, nullptr)
  );
  const auto tr = xa_be_wasm_scan_thunks_list(th_cands, mc3, oob_fidx, seen_th, ord_rev, nullptr, nullptr);
  const auto seen_th2 = al_nth(int64_t{0}, tr);
  const auto ord_rev2 = al_nth(int64_t{1}, tr);
  const auto new_tgs = xa_be_wasm_unseen_tgs(al_nth(int64_t{2}, tr), seen1, nullptr);
  const auto ref3 = xa_be_wasm_put_lbls(al_nth(int64_t{3}, tr), ref2);
  if (al_is_pair(new_tgs) ||
    (al_len(ref3) > al_len(ref2)) ||
    (al_len(seen_th2) > al_len(seen_th))) {
    return xa_be_wasm_joint_loop(
      new_tgs,
      seen1,
      seen_th2,
      ord_rev2,
      ref3,
      cmap,
      rmap,
      tmap,
      mod,
      funord,
      strord,
      rt_blks,
      raw_blks,
      mc3,
      oob_fidx
    );
  } else {
    return al_list(
      seen1,
      ref3,
      al_nth(int64_t{1}, df),
      al_nth(int64_t{2}, df),
      al_reverse(ord_rev2)
    );
  }
}

/// Allocate final closure table slots 1..N in deterministic order for all surviving reached thunks.
// local
[[nodiscard]] AlVal xa_be_wasm_alloc_thunks(auto fnms, auto mc) {
  if (al_is_null(fnms)) {
    return mc;
  } else {
    return xa_be_wasm_alloc_thunks(
      al_tail(fnms),
      al_tail(xa_be_wasm_thunk_slot(al_head(fnms), mc))
    );
  }
}

/// Filter public export names to functions whose static closure label is already live in `ref-final`.
// local
[[nodiscard]] AlVal xa_be_wasm_filter_live_exports(auto names, auto mod, auto ref_final, auto acc) {
  if (al_is_null(names)) {
    return al_reverse(acc);
  } else {
    const auto fname = al_head(names);
    const auto frec = al_tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod)));
    const auto clbl = xa_clo_lbl_of(al_head(frec), fname, mod);
    return xa_be_wasm_filter_live_exports(
      al_tail(names),
      mod,
      ref_final,
      al_if((!(al_is_null(al_get(ref_final, clbl)))), [&]() { return al_cons(fname, acc); }, [&]() { return acc; })
    );
  }
}

/// Emit zero-initialized 8-byte slots for `xsym_*` / `xq_*` so the active data segment skips the zero run.
// local
[[nodiscard]] AlVal xa_be_wasm_emit_zero_slots(auto ents, auto pfx, auto mod, auto acc) {
  if (al_is_null(ents)) {
    return acc;
  } else {
    return xa_be_wasm_emit_zero_slots(
      al_tail(ents),
      pfx,
      mod,
      xa_asm(acc, label(xa_obj_sym(pfx, al_head(al_head(ents)), mod)), quad_data(int64_t{0}))
    );
  }
}

/// Emit a packed byte blob of `(u32-le len, raw bytes)` entries for startup symbol or BigInt loops.
// local
[[nodiscard]] AlVal xa_be_wasm_emit_packed_blob(auto ents, auto acc) {
  if (al_is_null(ents)) {
    return acc;
  } else {
    const auto s = al_tail(al_head(ents));
    const auto n = al_len(s);
    const auto b0 = (n & int64_t{255});
    const auto b1 = (al_shr(n, int64_t{8}) & int64_t{255});
    const auto b2 = (al_shr(n, int64_t{16}) & int64_t{255});
    const auto b3 = (al_shr(n, int64_t{24}) & int64_t{255});
    const auto hdr = al_bytes_concat(al_list(al_bytes_byte(b0), al_bytes_byte(b1), al_bytes_byte(b2), al_bytes_byte(b3)));
    return xa_be_wasm_emit_packed_blob(
      al_tail(ents),
      al_cons(al_list(int64_t{48}, s), al_cons(al_list(int64_t{48}, hdr), acc))
    );
  }
}

/// Build the globals/slots/blobs prefix `d7` for live BigInts, quotes, symbols, static-quote DAGs, and mutable globals.
// local
[[nodiscard]] AlVal xa_be_wasm_build_d7(auto mod, auto lbigs, auto lquos, auto lsyms, auto qbss, auto qdata) {
  const auto d0a = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = xa_asm(nullptr, label("xa_user_globals_start"), label("xa_const_globals_start"));
    [[maybe_unused]] const auto _x_th_2 = xa_asm_lbl("xa_wasm_big_slots_start", _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_be_wasm_emit_zero_slots(lbigs, "xbig_", mod, _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_be_wasm_emit_zero_slots(lquos, "xq_", mod, _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = xa_asm_lbl("xa_wasm_sym_slots_start", _x_th_4);
    return xa_be_wasm_emit_zero_slots(lsyms, "xsym_", mod, _x_th_5);
  }();
  const auto d0b = al_if(al_is_null(qbss), [&]() { return d0a; }, [&]() { return xa_append_fast(qbss, d0a); });
  const auto d0 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = d0b;
    [[maybe_unused]] const auto _x_th_2 = xa_asm_lbl("xa_const_globals_end", _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_asm_lbl("xa_mut_globals_start", _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_emit_data_globs(al_reverse(xa_cmod_xcmglobord(mod)), mod, _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = xa_asm_lbl("xa_mut_globals_end", _x_th_4);
    return xa_asm_lbl("xa_user_globals_end", _x_th_5);
  }();
  const auto d1 = al_if(al_is_null(lsyms), [&]() { return d0; }, [&]() { return al_cons(al_list(int64_t{50}), xa_be_wasm_emit_packed_blob(lsyms, xa_asm(d0, label("xa_wasm_sym_blob")))); });
  const auto d2 = al_if(al_is_null(lbigs), [&]() { return d1; }, [&]() { return al_cons(al_list(int64_t{50}), xa_be_wasm_emit_packed_blob(lbigs, xa_asm(d1, label("xa_wasm_big_blob")))); });
  if (al_is_null(qdata)) {
    return d2;
  } else {
    return xa_append_fast(qdata, d2);
  }
}

/// Build `xa_exports_table` (only for live static closures) and `xa_prof_table` strictly when referenced in `ref-final`.
// local
[[nodiscard]] AlVal xa_be_wasm_build_tail_rev(auto mod, auto ref_final) {
  const auto t0 = [&]() -> AlVal {
    if (al_is_null(al_get(ref_final, "xa_exports_table"))) {
      return nullptr;
    } else {
      [[maybe_unused]] const auto _x_th_1 = xa_asm(nullptr, label("xa_exports_table"));
      [[maybe_unused]] const auto _x_th_2 = xa_emit_data_exports_body(
        xa_be_wasm_filter_live_exports(xa_export_names_for(mod), mod, ref_final, nullptr),
        mod,
        _x_th_1
      );
      return xa_emit_exports_term_onto(_x_th_2);
    }
  }();
  if (al_is_null(al_get(ref_final, "xa_prof_table"))) {
    return t0;
  } else {
    return xa_emit_data_prof_table(mod, t0);
  }
}

/// Jointly shake wasm32 functions, runtime `.data`, pooled raw data, static closures, and interned strings.
/// Returns `(list segs amap ffi-base ffi-limit mmap-base mc4 live-seen)`.
[[nodiscard]] AlVal xa_be_wasm_layout_data_shaken(auto pre_recs, auto nimp, auto export_fidxs, auto bclo_refs, auto mc3) {
  const auto mod = al_get(mc3, "cmod");
  const auto oob_fidx = xa_be_wasm_fidx("rt_wasm_oob_trap", mc3);
  const auto sr = xa_be_wasm_scan_recs(pre_recs, nimp, oob_fidx, AlMap{}, AlMap{}, AlMap{});
  const auto rt_blks = xa_be_wasm_split_data_blocks(
    xa_norm_insts(xa_be_wasm_rt_data(bclo_refs)),
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr
  );
  const auto owndata = xa_be_wasm_own_data();
  const auto d7 = xa_be_wasm_build_d7(
    mod,
    al_get(mc3, "live-bigs"),
    al_get(mc3, "live-quos"),
    al_get(mc3, "live-syms"),
    al_get(mc3, "qs-bss"),
    al_get(mc3, "qs-data")
  );
  const auto raw_blks = xa_be_wasm_split_data_blocks(
    xa_norm_insts(xa_air_pool_raw_data(xa_cmod_xcmdata(mod))),
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr
  );
  const auto base_ref = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_put(al_put(al_put(AlMap{}, "rt_static_roots_start", true), "rt_str_empty", true), "rt_semi_size", true);
    [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_collect_data_refs(owndata, _x_th_1);
    return xa_be_wasm_collect_data_refs(xa_norm_insts(al_reverse(d7)), _x_th_2);
  }();
  const auto jf = xa_be_wasm_joint_loop(
    export_fidxs,
    AlMap{},
    AlMap{},
    nullptr,
    base_ref,
    al_nth(int64_t{0}, sr),
    al_nth(int64_t{1}, sr),
    al_nth(int64_t{2}, sr),
    mod,
    xa_cmod_xcmfunord(mod),
    al_reverse(xa_cmod_xcmstrord(mod)),
    rt_blks,
    raw_blks,
    mc3,
    oob_fidx
  );
  const auto live_seen = al_nth(int64_t{0}, jf);
  const auto ref_final = al_nth(int64_t{1}, jf);
  const auto mc3b = xa_be_wasm_alloc_thunks(al_nth(int64_t{4}, jf), mc3);
  const auto tail_rev = xa_be_wasm_build_tail_rev(mod, ref_final);
  const auto rtdata = xa_be_wasm_flatten_live_blks(rt_blks, ref_final, nullptr);
  const auto raw_kept = xa_be_wasm_flatten_live_blks(raw_blks, ref_final, nullptr);
  const auto udata = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = d7;
    [[maybe_unused]] const auto _x_th_2 = xa_emit_data_strs(al_nth(int64_t{2}, jf), mod, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_rev_prepend(raw_kept, _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_emit_data_fnclos(al_nth(int64_t{3}, jf), mod, _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = xa_rev_prepend(al_reverse(tail_rev), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_reverse(_x_th_5);
    return xa_norm_insts(_x_th_6);
  }();
  const auto data_all = xa_append_fast(rtdata, xa_append_fast(udata, owndata));
  const auto base = xa_be_wasm_data_base(mc3b);
  const auto p1 = xa_be_wasm_data_pass1(data_all, base, AlMap{});
  const auto ffi_base = xa_be_wasm_align(al_head(p1), int64_t{65536});
  const auto ffi_limit = (ffi_base + xa_be_wasm_ffi_size(mc3b));
  const auto mmap_base = ffi_limit;
  const auto amap = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_tail(p1);
    [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_mput("rt_wasm_scratch_cells", xa_be_wasm_scratch(mc3b), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_be_wasm_mput("rt_wasm_mmap_base", mmap_base, _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_be_wasm_mput("rt_wasm_ffi_base", ffi_base, _x_th_3);
    return xa_be_wasm_mput("rt_wasm_ffi_limit", ffi_limit, _x_th_4);
  }();
  const auto p2 = xa_be_wasm_data_pass2(data_all, base, amap, mc3b, nullptr);
  const auto segs = xa_be_wasm_segments(al_reverse(al_head(p2)), base);
  return al_list(segs, amap, ffi_base, ffi_limit, mmap_base, al_tail(p2), live_seen);
}

/// Finish live records and thunks into post-processed funcs; provably unreachable pre-recs become empty stubs.
[[nodiscard]] AlVal xa_be_wasm_finish_funcs_live(auto recs, auto idx, auto thunk_base, auto live_seen, auto amap, auto mc, auto acc, auto names) {
  if (al_is_null(recs)) {
    return al_list(al_reverse(acc), mc, al_reverse(names));
  } else {
    const auto r = al_head(recs);
    if ((idx < thunk_base) && al_is_null(al_get(live_seen, idx))) {
      return xa_be_wasm_finish_funcs_live(
        al_tail(recs),
        al_fx_add(idx, int64_t{1}),
        thunk_base,
        live_seen,
        amap,
        mc,
        al_cons(al_list(int64_t{0}, nullptr, nullptr, nullptr, nullptr), acc),
        al_cons(al_nth(int64_t{0}, r), names)
      );
    } else {
      const auto tr = xa_be_wasm_type_idx(al_nth(int64_t{1}, r), al_nth(int64_t{2}, r), mc);
      const auto np = xa_obj_wasm_len(al_nth(int64_t{1}, r));
      const auto res0 = xa_be_wasm_resolve_body(al_nth(int64_t{4}, r), amap, al_get(mc, "thunks"), nullptr);
      const auto res1 = xa_be_wasm_peep_setget(res0, np);
      const auto pp = xa_obj_wasm_pp_body(
        res1,
        np,
        al_nth(int64_t{3}, r),
        al_nth(int64_t{2}, r),
        xa_be_wasm_fidx("rt_wasm_oob_trap", mc)
      );
      return xa_be_wasm_finish_funcs_live(
        al_tail(recs),
        al_fx_add(idx, int64_t{1}),
        thunk_base,
        live_seen,
        amap,
        al_tail(tr),
        al_cons(al_list(
          al_head(tr),
          al_nth(int64_t{2}, pp),
          al_nth(int64_t{0}, pp),
          al_nth(int64_t{1}, pp),
          al_nth(int64_t{3}, pp)
        ), acc),
        al_cons(al_nth(int64_t{0}, r), names)
      );
    }
  }
}

/// Map every user function label (flbl and clbl) in `fn-lbl-map` back to its AIR function name.
// local
[[nodiscard]] AlVal xa_be_wasm_ufn_lbl_rev(auto flm, auto ks, auto m) {
  if (al_is_null(ks)) {
    return m;
  } else {
    const auto nm = al_head(ks);
    const auto h = al_get(flm, nm);
    if (al_is_null(h)) {
      return xa_be_wasm_ufn_lbl_rev(flm, al_tail(ks), m);
    } else {
      const auto m1 = al_if(al_is_str(al_nth(int64_t{0}, h)), [&]() { return al_put(m, al_nth(int64_t{0}, h), nm); }, [&]() { return m; });
      const auto m2 = al_if(al_is_str(al_nth(int64_t{1}, h)), [&]() { return al_put(m1, al_nth(int64_t{1}, h), nm); }, [&]() { return m1; });
      return xa_be_wasm_ufn_lbl_rev(flm, al_tail(ks), m2);
    }
  }
}

/// Resolve an AIR callee or label string `s` to a user function name in `ufn-set`, or nil.
// local
[[nodiscard]] AlVal xa_be_wasm_ufn_resolve(auto s, auto ufn_set, auto lbl_rev) {
  if (!al_is_str(s)) {
    return nullptr;
  } else if (!(al_is_null(al_get(ufn_set, s)))) {
    return s;
  } else {
    const auto hit = al_get(lbl_rev, s);
    if (al_is_str(hit) && (!(al_is_null(al_get(ufn_set, hit))))) {
      return hit;
    } else {
      return nullptr;
    }
  }
}

/// Collect user function names referenced by instructions `i..n-1` of a block.
// local
[[nodiscard]] AlVal xa_be_wasm_ufn_scan_insts(auto insts, auto i, auto n, auto ufn_set, auto lbl_rev, auto acc) {
  if (i >= n) {
    return acc;
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto args = xa_air_inst_args(ins);
    const auto cand = [&]() -> AlVal {
      if (al_equal(op, "call") || al_equal(op, "call.u") || al_equal(op, "h.clo.new")) {
        return xa_air_v_callee_name(args);
      } else if (al_equal(op, "l.sym.addr")) {
        return al_str(xa_air_v_op_arg1(al_head(args)));
      } else {
        return nullptr;
      }
    }();
    const auto hit = al_if(al_is_null(cand), [&]() { return nullptr; }, [&]() { return xa_be_wasm_ufn_resolve(cand, ufn_set, lbl_rev); });
    return xa_be_wasm_ufn_scan_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      ufn_set,
      lbl_rev,
      al_if(al_is_null(hit), [&]() { return acc; }, [&]() { return al_cons(hit, acc); })
    );
  }
}

/// Collect user function names referenced by blocks `bi..nb-1` (instructions and terminators).
// local
[[nodiscard]] AlVal xa_be_wasm_ufn_scan_blks(auto blks, auto bi, auto nb, auto ufn_set, auto lbl_rev, auto acc) {
  if (bi >= nb) {
    return acc;
  } else {
    const auto b = xa_air_v_blk_at(blks, bi);
    const auto insts = xa_air_blk_insts(b);
    const auto a1 = xa_be_wasm_ufn_scan_insts(
      insts,
      int64_t{0},
      xa_air_v_ninsts(insts),
      ufn_set,
      lbl_rev,
      acc
    );
    const auto tm = xa_air_blk_term(b);
    const auto op = al_if(al_is_null(tm), [&]() { return ""; }, [&]() { return al_str(xa_air_term_op(tm)); });
    const auto hit = al_if((al_equal(op, "tailcall") || al_equal(op, "tailcall.u")), [&]() { return xa_be_wasm_ufn_resolve(xa_air_v_callee_name(xa_air_term_args(tm)), ufn_set, lbl_rev); }, [&]() { return nullptr; });
    return xa_be_wasm_ufn_scan_blks(
      blks,
      al_fx_add(bi, int64_t{1}),
      nb,
      ufn_set,
      lbl_rev,
      al_if(al_is_null(hit), [&]() { return a1; }, [&]() { return al_cons(hit, a1); })
    );
  }
}

/// Worklist DFS marking every user function transitively reachable from `wl`.
// local
[[nodiscard]] AlVal xa_be_wasm_ufn_reach(auto wl, auto seen, auto fn_map, auto ufn_set, auto lbl_rev) {
  if (al_is_null(wl)) {
    return seen;
  } else if (!(al_is_null(al_get(seen, al_head(wl))))) {
    return xa_be_wasm_ufn_reach(al_tail(wl), seen, fn_map, ufn_set, lbl_rev);
  } else {
    const auto nm = al_head(wl);
    const auto f = al_get(fn_map, nm);
    const auto blks = al_if(al_is_null(f), [&]() { return nullptr; }, [&]() { return xa_air_fn_blocks(f); });
    const auto refs = [&]() -> AlVal {
      if (al_is_null(blks)) {
        return nullptr;
      } else {
        return xa_be_wasm_ufn_scan_blks(
          blks,
          int64_t{0},
          xa_air_v_nblks(blks),
          ufn_set,
          lbl_rev,
          nullptr
        );
      }
    }();
    return xa_be_wasm_ufn_reach(
      xa_rev_prepend(refs, al_tail(wl)),
      al_put(seen, nm, true),
      fn_map,
      ufn_set,
      lbl_rev
    );
  }
}

/// Index AIR functions by name into `(cons name->fn name->t)`.
// local
[[nodiscard]] AlVal xa_be_wasm_index_fns(auto fns, auto fn_m, auto set_m) {
  if (al_is_null(fns)) {
    return al_cons(fn_m, set_m);
  } else {
    const auto f = al_head(fns);
    const auto nm = xa_air_fn_name(f);
    return xa_be_wasm_index_fns(al_tail(fns), al_put(fn_m, nm, f), al_put(set_m, nm, true));
  }
}

/// Collect export-c Alien target names into root list `acc`.
// local
[[nodiscard]] AlVal xa_be_wasm_exp_targets(auto exps, auto acc) {
  if (al_is_null(exps)) {
    return acc;
  } else {
    return xa_be_wasm_exp_targets(al_tail(exps), al_cons(xa_ffi_exp_alien_fn(al_head(exps)), acc));
  }
}

/// Filter AIR functions to those marked in `seen`, preserving module order.
// local
[[nodiscard]] AlVal xa_be_wasm_filter_air_fns(auto fns, auto seen, auto acc) {
  if (al_is_null(fns)) {
    return al_reverse(acc);
  } else {
    const auto f = al_head(fns);
    return xa_be_wasm_filter_air_fns(
      al_tail(fns),
      seen,
      al_if(al_is_null(al_get(seen, xa_air_fn_name(f))), [&]() { return acc; }, [&]() { return al_cons(f, acc); })
    );
  }
}

/// Shake dead user AIR functions from Wasm32 entry roots (`main`/`xa-cli-main`, `top-fn`, `export-c` targets) before
/// runtime lowering so dead user modules never pull in runtime routines, symbols, or quotes.
[[nodiscard]] AlVal xa_be_wasm_shake_user_lmod(auto lmod, auto cmod, auto top_fn, auto fn_lbl_map, auto lib_p, auto exps) {
  const auto ufns = xa_air_mod_funcs(lmod);
  const auto idx = xa_be_wasm_index_fns(ufns, AlMap{}, AlMap{});
  const auto fn_m = al_head(idx);
  const auto ufn_set = al_tail(idx);
  const auto lbl_rev = xa_be_wasm_ufn_lbl_rev(fn_lbl_map, al_map_keys(fn_lbl_map), AlMap{});
  const auto r0 = xa_be_wasm_exp_targets(exps, nullptr);
  const auto r1 = [&]() -> AlVal {
    if ((!al_is_null(xa_cmod_xcmtops(cmod))) &&
      al_is_str(top_fn) &&
      (!(al_is_null(al_get(ufn_set, top_fn))))) {
      return al_cons(top_fn, r0);
    } else {
      return r0;
    }
  }();
  const auto r2 = [&]() -> AlVal {
    if (al_truthy(lib_p)) {
      return r1;
    } else if (!(al_is_null(al_get(ufn_set, "xa-cli-main")))) {
      return al_cons("xa-cli-main", r1);
    } else if (!(al_is_null(al_get(ufn_set, "main")))) {
      return al_cons("main", r1);
    } else {
      return r1;
    }
  }();
  const auto seen = xa_be_wasm_ufn_reach(r2, AlMap{}, fn_m, ufn_set, lbl_rev);
  const auto kept = xa_be_wasm_filter_air_fns(ufns, seen, nullptr);
  return xa_air_mk_mod(
    xa_air_mod_name(lmod),
    xa_air_mod_data(lmod),
    kept,
    xa_air_mod_attrs(lmod)
  );
}

/// True when string `s` contains substring `needle`.
// local
[[nodiscard]] AlVal xa_be_wasm_str_has_p(auto s, auto needle) {
  return (al_is_str(s) && (al_string_find(s, needle, int64_t{0}) >= int64_t{0}));
}

/// Mark all optional subtypes conservatively present (used when a dynamic allocation header is seen).
// local
[[nodiscard]] AlVal xa_be_wasm_caps_all_subtypes(auto m) {
  [[maybe_unused]] const auto _x_th_1 = m;
  [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_mput("uses-heap", true, _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = xa_be_wasm_mput("has-f64", true, _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_be_wasm_mput("has-f32v", true, _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = xa_be_wasm_mput("has-f64v", true, _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_be_wasm_mput("has-i32v", true, _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = xa_be_wasm_mput("has-i64v", true, _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = xa_be_wasm_mput("has-u8v", true, _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = xa_be_wasm_mput("has-f64s", true, _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = xa_be_wasm_mput("has-i64s", true, _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = xa_be_wasm_mput("has-slice", true, _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = xa_be_wasm_mput("has-map", true, _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = xa_be_wasm_mput("has-vec", true, _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = xa_be_wasm_mput("has-big", true, _x_th_13);
  return xa_be_wasm_mput("has-pid", true, _x_th_14);
}

/// Update capability flags from an immediate `l.alloc` / `l.alloc.fill` header word.
// local
[[nodiscard]] AlVal xa_be_wasm_caps_alloc_hdr(auto op_h, auto m) {
  if (!(al_eq(xa_air_v_op_tag(op_h), al_sym("imm-i")))) {
    return xa_be_wasm_caps_all_subtypes(m);
  } else {
    const auto sub = (xa_air_v_op_arg1(op_h) & int64_t{248});
    if (sub == int64_t{24}) {
      return al_put(al_put(m, "uses-heap", true), "uses-syms", true);
    } else if (sub == int64_t{56}) {
      return al_put(al_put(m, "uses-heap", true), "has-f64v", true);
    } else if (sub == int64_t{72}) {
      return al_put(al_put(m, "uses-heap", true), "has-pid", true);
    } else if (sub == int64_t{88}) {
      return al_put(al_put(m, "uses-heap", true), "has-f32v", true);
    } else if (sub == int64_t{104}) {
      return al_put(al_put(m, "uses-heap", true), "has-vec", true);
    } else if (sub == int64_t{120}) {
      return al_put(al_put(al_put(m, "uses-heap", true), "has-f64s", true), "has-f64", true);
    } else if (sub == int64_t{136}) {
      return al_put(al_put(m, "uses-heap", true), "has-i64v", true);
    } else if (sub == int64_t{64}) {
      return al_put(al_put(m, "uses-heap", true), "has-ext-bytes", true);
    } else if (sub == int64_t{152}) {
      return al_put(al_put(m, "uses-heap", true), "has-i64s", true);
    } else if (sub == int64_t{168}) {
      return al_put(al_put(m, "uses-heap", true), "has-map", true);
    } else if (sub == int64_t{184}) {
      return al_put(al_put(m, "uses-heap", true), "has-i32v", true);
    } else if (sub == int64_t{200}) {
      return al_put(al_put(m, "uses-heap", true), "has-slice", true);
    } else if (sub == int64_t{216}) {
      return al_put(al_put(m, "uses-heap", true), "has-f64", true);
    } else if (sub == int64_t{248}) {
      return al_put(al_put(m, "uses-heap", true), "has-u8v", true);
    } else {
      return al_put(m, "uses-heap", true);
    }
  }
}

/// Update capability flags from a runtime callee or builtin-closure target name `nm`.
// local
[[nodiscard]] AlVal xa_be_wasm_caps_rt_name(auto nm, auto m) {
  if ((!al_is_str(nm)) || (!(al_string_eq_at(nm, int64_t{0}, "rt_")))) {
    return m;
  } else {
    const auto m0 = [&]() -> AlVal {
      if (al_truthy(xa_be_wasm_rt_nogc_p(nm)) ||
        al_string_eq_at(nm, int64_t{0}, "rt_err_") ||
        al_equal(nm, "rt_fatal_str") ||
        al_equal(nm, "rt_div_zero") ||
        al_equal(nm, "rt_prim_oob") ||
        al_equal(nm, "rt_sb_stack_err")) {
        return m;
      } else {
        return al_put(m, "uses-heap", true);
      }
    }();
    const auto m1 = [&]() -> AlVal {
      if (al_equal(nm, "rt_intern_buf") ||
        al_equal(nm, "rt_intern_buf_ptr") ||
        al_equal(nm, "rt_b_string_to_symbol") ||
        al_equal(nm, "rt_b_sym") ||
        al_equal(nm, "rt_str_range_to_sym") ||
        al_equal(nm, "rt_b_slice_to_symbol") ||
        al_truthy(xa_be_wasm_str_has_p(nm, "parse_lisp")) ||
        al_equal(nm, "rt_b_format_program") ||
        al_truthy(xa_be_wasm_str_has_p(nm, "wire_dec"))) {
        return al_put(m0, "uses-syms", true);
      } else {
        return m0;
      }
    }();
    const auto m2 = [&]() -> AlVal {
      if (al_string_eq_at(nm, int64_t{0}, "rt_arena_") ||
        al_equal(nm, "rt_b_pmap_vec") ||
        al_equal(nm, "rt_b_pfold") ||
        al_equal(nm, "rt_b_par_run") ||
        al_equal(nm, "rt_b_future") ||
        al_equal(nm, "rt_b_force")) {
        return al_put(m1, "uses-arena", true);
      } else {
        return m1;
      }
    }();
    const auto m3 = [&]() -> AlVal {
      if (al_truthy(xa_be_wasm_str_has_p(nm, "ffi_cleanup")) ||
        al_truthy(xa_be_wasm_str_has_p(nm, "val_to_cstr"))) {
        return al_put(m2, "uses-ffi-cleanup", true);
      } else {
        return m2;
      }
    }();
    const auto m4 = [&]() -> AlVal {
      if (al_truthy(xa_be_wasm_str_has_p(nm, "f64")) ||
        al_truthy(xa_be_wasm_str_has_p(nm, "f32")) ||
        al_truthy(xa_be_wasm_str_has_p(nm, "f16")) ||
        al_equal(nm, "rt_b_sys_wall_seconds") ||
        al_truthy(xa_be_wasm_str_has_p(nm, "parse_lisp")) ||
        al_truthy(xa_be_wasm_str_has_p(nm, "wire_dec"))) {
        return al_put(m3, "has-f64", true);
      } else {
        return m3;
      }
    }();
    const auto m5 = al_if(al_truthy(xa_be_wasm_str_has_p(nm, "f32_vec")), [&]() { return al_put(m4, "has-f32v", true); }, [&]() { return m4; });
    const auto m6 = al_if(al_truthy(xa_be_wasm_str_has_p(nm, "f64_vec")), [&]() { return al_put(m5, "has-f64v", true); }, [&]() { return m5; });
    const auto m7 = al_if(al_truthy(xa_be_wasm_str_has_p(nm, "i32_vec")), [&]() { return al_put(m6, "has-i32v", true); }, [&]() { return m6; });
    const auto m8 = al_if(al_truthy(xa_be_wasm_str_has_p(nm, "i64_vec")), [&]() { return al_put(m7, "has-i64v", true); }, [&]() { return m7; });
    const auto m9 = al_if((al_truthy(xa_be_wasm_str_has_p(nm, "u8_vec")) || al_equal(nm, "rt_b_bytes_from_tvec")), [&]() { return al_put(m8, "has-u8v", true); }, [&]() { return m8; });
    const auto m10 = al_if(al_truthy(xa_be_wasm_str_has_p(nm, "slice")), [&]() { return al_put(m9, "has-slice", true); }, [&]() { return m9; });
    const auto m10b = al_if(al_truthy(xa_be_wasm_str_has_p(nm, "ext_bytes")), [&]() { return al_put(m10, "has-ext-bytes", true); }, [&]() { return m10; });
    const auto m11 = [&]() -> AlVal {
      if (al_truthy(xa_be_wasm_str_has_p(nm, "_map")) ||
        al_equal(nm, "rt_b_make_map") ||
        al_truthy(xa_be_wasm_str_has_p(nm, "parse_lisp")) ||
        al_truthy(xa_be_wasm_str_has_p(nm, "wire_dec"))) {
        return al_put(m10b, "has-map", true);
      } else {
        return m10b;
      }
    }();
    const auto m12 = [&]() -> AlVal {
      if (al_truthy(xa_be_wasm_str_has_p(nm, "_vec")) ||
        al_truthy(xa_be_wasm_str_has_p(nm, "vecx")) ||
        al_truthy(xa_be_wasm_str_has_p(nm, "parse_lisp")) ||
        al_truthy(xa_be_wasm_str_has_p(nm, "wire_dec"))) {
        return al_put(m11, "has-vec", true);
      } else {
        return m11;
      }
    }();
    const auto m12b = al_if((al_equal(nm, "rt_b_spawn") || al_equal(nm, "rt_b_self") || al_equal(nm, "rt_b_make_pid")), [&]() { return al_put(m12, "has-pid", true); }, [&]() { return m12; });
    const auto m13 = al_if(al_truthy(xa_be_wasm_str_has_p(nm, "wire_dec")), [&]() { return xa_be_wasm_caps_all_subtypes(m12b); }, [&]() { return m12b; });
    if (al_truthy(xa_be_wasm_str_has_p(nm, "big")) ||
      al_equal(nm, "rt_cstr_to_num") ||
      al_equal(nm, "rt_i64_to_val") ||
      al_equal(nm, "rt_u64_to_val") ||
      al_equal(nm, "rt_w1d_i64_to_val") ||
      al_equal(nm, "rt_w1d_raws_at") ||
      al_equal(nm, "rt_add2") ||
      al_equal(nm, "rt_sub2") ||
      al_equal(nm, "rt_mul2") ||
      al_equal(nm, "rt_div2") ||
      al_equal(nm, "rt_mod2") ||
      al_equal(nm, "rt_b_add") ||
      al_equal(nm, "rt_b_sub") ||
      al_equal(nm, "rt_b_mul") ||
      al_equal(nm, "rt_b_int") ||
      al_equal(nm, "rt_b_string_to_number") ||
      al_equal(nm, "rt_b_f64_to_int") ||
      al_equal(nm, "rt_b_f64_to_bits") ||
      al_equal(nm, "rt_b_sys_time_ns") ||
      al_equal(nm, "rt_b_bytes_u64_at") ||
      al_equal(nm, "rt_b_bytes_i64_at") ||
      al_equal(nm, "rt_ext_bytes_u64_at") ||
      al_equal(nm, "rt_ext_bytes_i64_at") ||
      al_truthy(xa_be_wasm_str_has_p(nm, "parse_lisp")) ||
      al_truthy(xa_be_wasm_str_has_p(nm, "wire_dec")) ||
      al_equal(nm, "rt_ffi_i64_to_val") ||
      al_equal(nm, "rt_ffi_u64_to_val") ||
      al_equal(nm, "rt_ffi_read_i64") ||
      al_truthy(xa_be_wasm_str_has_p(nm, "i64_vec"))) {
      return al_put(m13, "has-big", true);
    } else {
      return m13;
    }
  }
}

/// Push vector elements `0..i` of `v` onto worklist `wl`.
// local
[[nodiscard]] AlVal xa_be_wasm_caps_push_vec(auto v, auto i, auto wl) {
  if (i < int64_t{0}) {
    return wl;
  } else {
    return xa_be_wasm_caps_push_vec(v, al_fx_sub(i, int64_t{1}), al_cons(al_vec_ref(v, i), wl));
  }
}

/// Push map keys and values of `mp` onto worklist `wl`.
// local
[[nodiscard]] AlVal xa_be_wasm_caps_push_map(auto ks, auto mp, auto wl) {
  if (al_is_null(ks)) {
    return wl;
  } else {
    const auto k = al_head(ks);
    return xa_be_wasm_caps_push_map(al_tail(ks), mp, al_cons(k, al_cons(al_get(mp, k), wl)));
  }
}

/// Recursively scan quoted/data constant payloads on worklist `wl` for floats, BigInts, symbols, vecs, and maps.
// local
[[nodiscard]] AlVal xa_be_wasm_caps_scan_qval(auto wl, auto m) {
  if (al_is_null(wl)) {
    return m;
  } else {
    const auto x = al_head(wl);
    const auto rem = al_tail(wl);
    if (al_is_null(x)) {
      return xa_be_wasm_caps_scan_qval(rem, m);
    } else if (al_is_f64(x)) {
      return xa_be_wasm_caps_scan_qval(rem, al_put(m, "has-f64", true));
    } else if (al_is_int(x)) {
      return xa_be_wasm_caps_scan_qval(
        rem,
        al_if(al_truthy(xa_be_a64_fixnum_fits(x)), [&]() { return m; }, [&]() { return al_put(al_put(m, "has-big", true), "uses-heap", true); })
      );
    } else if (al_is_sym(x)) {
      return xa_be_wasm_caps_scan_qval(
        rem,
        al_if(al_equal(al_string_downcase(al_str(x)), "t"), [&]() { return m; }, [&]() { return al_put(al_put(m, "uses-syms", true), "uses-heap", true); })
      );
    } else if (al_is_pair(x)) {
      return xa_be_wasm_caps_scan_qval(
        al_cons(al_head(x), al_cons(al_tail(x), rem)),
        al_put(m, "uses-heap", true)
      );
    } else if (al_is_vec(x)) {
      return xa_be_wasm_caps_scan_qval(
        xa_be_wasm_caps_push_vec(x, al_fx_sub(al_len(x), int64_t{1}), rem),
        al_put(al_put(al_put(m, "has-vec", true), "uses-syms", true), "uses-heap", true)
      );
    } else if (al_is_map(x)) {
      return xa_be_wasm_caps_scan_qval(
        xa_be_wasm_caps_push_map(al_map_keys(x), x, rem),
        al_put(al_put(al_put(m, "has-map", true), "uses-syms", true), "uses-heap", true)
      );
    } else {
      return xa_be_wasm_caps_scan_qval(rem, m);
    }
  }
}

/// Update capability flags from an `imm-data` label looked up in `dm` (scanning vector/map/pair payloads recursively).
// local
[[nodiscard]] AlVal xa_be_wasm_caps_data_lbl(auto lbl, auto dm, auto m) {
  const auto e = al_if(al_is_null(dm), [&]() { return nullptr; }, [&]() { return al_get(dm, lbl); });
  if (al_is_null(e)) {
    return m;
  } else {
    const auto kd = al_nth(int64_t{0}, e);
    const auto pl = al_nth(int64_t{1}, e);
    if (al_equal(kd, "symbol")) {
      return al_put(al_put(m, "uses-syms", true), "uses-heap", true);
    } else if (al_equal(kd, "bigint")) {
      return al_put(al_put(m, "has-big", true), "uses-heap", true);
    } else if (al_equal(kd, "f64")) {
      return al_put(m, "has-f64", true);
    } else if (al_equal(kd, "u8-vec")) {
      return al_put(m, "has-u8v", true);
    } else if (al_equal(kd, "i32-vec")) {
      return al_put(m, "has-i32v", true);
    } else if (al_equal(kd, "i64-vec")) {
      return al_put(m, "has-i64v", true);
    } else if (al_equal(kd, "map")) {
      return xa_be_wasm_caps_scan_qval(
        al_list(pl),
        al_put(al_put(al_put(m, "has-map", true), "uses-syms", true), "uses-heap", true)
      );
    } else if (al_equal(kd, "vec")) {
      return xa_be_wasm_caps_scan_qval(
        al_list(pl),
        al_put(al_put(al_put(m, "has-vec", true), "uses-syms", true), "uses-heap", true)
      );
    } else if (al_equal(kd, "pair")) {
      return xa_be_wasm_caps_scan_qval(al_list(pl), al_put(m, "uses-heap", true));
    } else {
      return m;
    }
  }
}

/// Update capability flags from one operand list `ops` (`const-p` true only for `h.const` where `imm-sym`/`imm-i` are values).
// local
[[nodiscard]] AlVal xa_be_wasm_caps_ops(auto ops, auto dm, auto const_p, auto m) {
  if (al_is_null(ops)) {
    return m;
  } else {
    const auto op = al_head(ops);
    const auto tg = xa_air_v_op_tag(op);
    const auto a1 = xa_air_v_op_arg1(op);
    const auto m1 = [&]() -> AlVal {
      if (al_truthy(const_p) && al_eq(tg, al_sym("imm-sym"))) {
        if (al_equal(al_string_downcase(al_str(a1)), "t")) {
          return m;
        } else {
          return al_put(al_put(m, "uses-syms", true), "uses-heap", true);
        }
      } else if (al_eq(tg, al_sym("imm-f"))) {
        return al_put(m, "has-f64", true);
      } else if (al_truthy(const_p) &&
        al_eq(tg, al_sym("imm-i")) &&
        al_is_int(a1) &&
        (!al_is_f64(a1)) &&
        (!al_truthy(xa_be_a64_fixnum_fits(a1)))) {
        return al_put(al_put(m, "has-big", true), "uses-heap", true);
      } else if (al_eq(tg, al_sym("imm-data"))) {
        return xa_be_wasm_caps_data_lbl(a1, dm, m);
      } else {
        return m;
      }
    }();
    return xa_be_wasm_caps_ops(al_tail(ops), dm, const_p, m1);
  }
}

/// Scan instructions `i..n-1` of a user AIR block updating capability flags `m`.
// local
[[nodiscard]] AlVal xa_be_wasm_caps_insts(auto insts, auto i, auto n, auto dm, auto m) {
  if (i >= n) {
    return m;
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto args = xa_air_inst_args(ins);
    const auto m1 = xa_be_wasm_caps_ops(args, dm, al_equal(op, "h.const"), m);
    const auto m2 = [&]() -> AlVal {
      if (al_equal(op, "call") || al_equal(op, "call.u") || al_equal(op, "call.rt")) {
        return xa_be_wasm_caps_rt_name(xa_air_v_callee_name(args), m1);
      } else if (al_equal(op, "l.alloc") || al_equal(op, "l.alloc.fill")) {
        return xa_be_wasm_caps_alloc_hdr(al_nth(int64_t{1}, args), m1);
      } else if (al_equal(op, "h.clo.new")) {
        const auto m1b = al_if((xa_list_len(args) > int64_t{1}), [&]() { return al_put(m1, "uses-heap", true); }, [&]() { return m1; });
        const auto bi = xa_builtin_info(xa_air_v_callee_name(args));
        if (al_is_null(bi)) {
          return m1b;
        } else {
          return xa_be_wasm_caps_rt_name(al_nth(int64_t{1}, bi), m1b);
        }
      } else if (al_equal(op, "h.arena.enter") || al_equal(op, "h.arena.exit")) {
        return al_put(al_put(m1, "uses-arena", true), "uses-heap", true);
      } else if (al_equal(op, "call.clo") || al_equal(op, "h.mv.call")) {
        return al_put(m1, "uses-heap", true);
      } else {
        return m1;
      }
    }();
    return xa_be_wasm_caps_insts(insts, al_fx_add(i, int64_t{1}), n, dm, m2);
  }
}

/// Scan all blocks and terminators of one user AIR function updating capability flags `m`.
// local
[[nodiscard]] AlVal xa_be_wasm_caps_blks(auto blks, auto bi, auto nb, auto dm, auto m) {
  if (bi >= nb) {
    return m;
  } else {
    const auto b = xa_air_v_blk_at(blks, bi);
    const auto insts = xa_air_blk_insts(b);
    const auto m1 = xa_be_wasm_caps_insts(insts, int64_t{0}, xa_air_v_ninsts(insts), dm, m);
    const auto tm = xa_air_blk_term(b);
    const auto op = al_if(al_is_null(tm), [&]() { return ""; }, [&]() { return al_str(xa_air_term_op(tm)); });
    const auto args = al_if(al_is_null(tm), [&]() { return nullptr; }, [&]() { return xa_air_term_args(tm); });
    const auto m2 = xa_be_wasm_caps_ops(args, dm, nullptr, m1);
    const auto m3 = al_if((al_equal(op, "tailcall") || al_equal(op, "tailcall.u") || al_equal(op, "tailcall.rt")), [&]() { return xa_be_wasm_caps_rt_name(xa_air_v_callee_name(args), m2); }, [&]() { return m2; });
    return xa_be_wasm_caps_blks(blks, al_fx_add(bi, int64_t{1}), nb, dm, m3);
  }
}

/// Scan all user functions `fns` for capability flags.
// local
[[nodiscard]] AlVal xa_be_wasm_caps_fns(auto fns, auto dm, auto m) {
  if (al_is_null(fns)) {
    return m;
  } else {
    const auto blks = xa_air_fn_blocks(al_head(fns));
    return xa_be_wasm_caps_fns(
      al_tail(fns),
      dm,
      xa_be_wasm_caps_blks(blks, int64_t{0}, xa_air_v_nblks(blks), dm, m)
    );
  }
}

/// Update capability flags from export-c parameter types (which allocate strings/f64/BigInts on entry).
// local
[[nodiscard]] AlVal xa_be_wasm_caps_exp_params(auto ps, auto m) {
  if (al_is_null(ps)) {
    return m;
  } else {
    const auto ty = al_str(al_tail(al_head(ps)));
    const auto m1 = [&]() -> AlVal {
      if (al_equal(ty, "f64") || al_equal(ty, "f32")) {
        return al_put(al_put(m, "has-f64", true), "uses-heap", true);
      } else if (al_equal(ty, "i64") || al_equal(ty, "u64") || al_equal(ty, "int")) {
        return al_put(al_put(m, "has-big", true), "uses-heap", true);
      } else if (al_equal(ty, "c-str")) {
        return al_put(m, "uses-heap", true);
      } else {
        return m;
      }
    }();
    return xa_be_wasm_caps_exp_params(al_tail(ps), m1);
  }
}

/// Update capability flags across all export-c descriptors `exps`.
// local
[[nodiscard]] AlVal xa_be_wasm_caps_exps(auto exps, auto m) {
  if (al_is_null(exps)) {
    return m;
  } else {
    return xa_be_wasm_caps_exps(
      al_tail(exps),
      xa_be_wasm_caps_exp_params(xa_ffi_exp_params(al_head(exps)), m)
    );
  }
}

/// Update capability flags from all referenced builtin-closure target names `flbls`.
// local
[[nodiscard]] AlVal xa_be_wasm_caps_flbls(auto flbls, auto m) {
  if (al_is_null(flbls)) {
    return m;
  } else {
    return xa_be_wasm_caps_flbls(al_tail(flbls), xa_be_wasm_caps_rt_name(al_head(flbls), m));
  }
}

/// Update capability flags from extern-c return types (host imports returning f64/f32/i64/u64 can introduce floats/BigInts).
// local
[[nodiscard]] AlVal xa_be_wasm_caps_exts(auto exts, auto m) {
  if (al_is_null(exts)) {
    return m;
  } else {
    const auto rt = al_str(xa_ffi_ext_ret(al_head(exts)));
    const auto m1 = [&]() -> AlVal {
      if (al_equal(rt, "f64") || al_equal(rt, "f32")) {
        return al_put(al_put(m, "has-f64", true), "uses-heap", true);
      } else if (al_equal(rt, "i64") || al_equal(rt, "u64") || al_equal(rt, "int")) {
        return al_put(al_put(m, "has-big", true), "uses-heap", true);
      } else {
        return m;
      }
    }();
    return xa_be_wasm_caps_exts(al_tail(exts), m1);
  }
}

/// Compute closed-world capability and constructible-subtype flags for a shaken wasm32 user module.
[[nodiscard]] AlVal xa_be_wasm_analyze_caps(auto lmod, auto dm, auto exps, auto exts, auto bclo_flbls) {
  const auto m0 = al_if(al_is_pair(exts), [&]() { return xa_be_wasm_caps_exts(exts, al_put(AlMap{}, "uses-ffi-cleanup", true)); }, [&]() { return AlMap{}; });
  const auto m1 = xa_be_wasm_caps_exps(exps, m0);
  const auto m2 = xa_be_wasm_caps_flbls(bclo_flbls, m1);
  const auto m3 = xa_be_wasm_caps_fns(xa_air_mod_funcs(lmod), dm, m2);
  if (al_truthy(al_get(m3, "uses-syms"))) {
    return al_put(m3, "uses-heap", true);
  } else {
    return m3;
  }
}

/// Scan compiled record bodies for referenced `xsym_*`, `xbig_*`, and `xq_*` data labels into set `m`.
// local
[[nodiscard]] AlVal xa_be_wasm_rec_data_lbls(auto rev, auto m) {
  if (al_is_null(rev)) {
    return m;
  } else {
    const auto x = al_head(rev);
    return xa_be_wasm_rec_data_lbls(
      al_tail(rev),
      al_if((al_is_pair(x) && (al_eq(al_head(x), al_sym("a32")) || al_eq(al_head(x), al_sym("a64")))), [&]() { return al_put(m, al_nth(int64_t{1}, x), true); }, [&]() { return m; })
    );
  }
}

/// Collect referenced data labels across a list of compiled function records.
// local
[[nodiscard]] AlVal xa_be_wasm_recs_data_lbls(auto recs, auto m) {
  if (al_is_null(recs)) {
    return m;
  } else {
    return xa_be_wasm_recs_data_lbls(
      al_tail(recs),
      xa_be_wasm_rec_data_lbls(al_nth(int64_t{4}, al_head(recs)), m)
    );
  }
}

/// Filter `(id . val)` entries to those whose `<pfx><id>` label appears in `ref`.
// local
[[nodiscard]] AlVal xa_be_wasm_filter_id_ents(auto ents, auto pfx, auto mod, auto ref, auto acc) {
  if (al_is_null(ents)) {
    return al_reverse(acc);
  } else {
    const auto ent = al_head(ents);
    const auto lbl = xa_obj_sym(pfx, al_head(ent), mod);
    return xa_be_wasm_filter_id_ents(
      al_tail(ents),
      pfx,
      mod,
      ref,
      al_if(al_is_null(al_get(ref, lbl)), [&]() { return acc; }, [&]() { return al_cons(ent, acc); })
    );
  }
}

/// Collect symbol and BigInt labels needed by quoted literal `qv` onto set `ref`.
// local
[[nodiscard]] AlVal xa_be_wasm_quote_refs(auto qv, auto mod, auto ref) {
  if (al_is_null(qv)) {
    return ref;
  } else if (al_is_sym(qv)) {
    const auto low = al_string_downcase(al_str(qv));
    if (al_equal(low, "t")) {
      return ref;
    } else {
      const auto hit = xa_sb_get(low, xa_cmod_xcmsyms(mod));
      if (al_is_null(hit)) {
        return ref;
      } else {
        return al_put(ref, xa_obj_sym("xsym_", al_tail(hit), mod), true);
      }
    }
  } else if (al_is_int(qv) && (!al_is_f64(qv)) && (!al_truthy(xa_be_a64_fixnum_fits(qv)))) {
    const auto hit = xa_sb_get(al_str(qv), xa_cmod_xcmbigs(mod));
    if (al_is_null(hit)) {
      return ref;
    } else {
      return al_put(ref, xa_obj_sym("xbig_", al_tail(hit), mod), true);
    }
  } else if (al_is_pair(qv)) {
    return xa_be_wasm_quote_refs_list(qv, mod, ref);
  } else {
    return ref;
  }
}

/// Collect symbol and BigInt labels across a quoted list spine (including dotted tails).
// local
[[nodiscard]] AlVal xa_be_wasm_quote_refs_list(auto xs, auto mod, auto ref) {
  if (al_is_null(xs)) {
    return ref;
  } else if (al_is_pair(xs)) {
    return xa_be_wasm_quote_refs_list(
      al_tail(xs),
      mod,
      xa_be_wasm_quote_refs(al_head(xs), mod, ref)
    );
  } else {
    return xa_be_wasm_quote_refs(xs, mod, ref);
  }
}

/// Collect symbol and BigInt labels across all live quotes `quos`.
// local
[[nodiscard]] AlVal xa_be_wasm_quotes_refs(auto quos, auto mod, auto ref) {
  if (al_is_null(quos)) {
    return ref;
  } else {
    return xa_be_wasm_quotes_refs(
      al_tail(quos),
      mod,
      xa_be_wasm_quote_refs(al_tail(al_head(quos)), mod, ref)
    );
  }
}

/// Generate compact `xa_init_program`: loops over packed symbol/BigInt blobs and initializes only live quotes/tops.
/// Records `(live-syms live-bigs live-quos has-init)` in `mc3`; returns `(cons record mc3)`.
[[nodiscard]] AlVal xa_be_wasm_gen_init_program_diet(auto top_fn, auto recs, auto mc0) {
  const auto ref0 = xa_be_wasm_recs_data_lbls(recs, AlMap{});
  const auto cm0 = al_get(mc0, "cmod");
  const auto lquos = xa_be_wasm_filter_id_ents(al_reverse(xa_cmod_xcmquos(cm0)), "xq_", cm0, ref0, nullptr);
  const auto mc = xa_be_wasm_q_intern_all(lquos, mc0);
  const auto cm = al_get(mc, "cmod");
  const auto ref1 = xa_be_wasm_quotes_refs(lquos, cm, ref0);
  const auto lsyms = xa_be_wasm_filter_id_ents(al_reverse(xa_cmod_xcmsymord(cm)), "xsym_", cm, ref1, nullptr);
  const auto lbigs = xa_be_wasm_filter_id_ents(al_reverse(xa_cmod_xcmbigord(cm)), "xbig_", cm, ref1, nullptr);
  const auto has_top = ((!al_is_null(xa_cmod_xcmtops(cm))) && (!(al_is_null(xa_be_wasm_fn_info(top_fn, mc)))));
  const auto nsyms = xa_list_len(lsyms);
  const auto nbigs = xa_list_len(lbigs);
  const auto empty_p = ((nsyms == int64_t{0}) &&
    (nbigs == int64_t{0}) &&
    al_is_null(lquos) &&
    (!al_truthy(has_top)));
  if (al_truthy(empty_p)) {
    return al_cons(al_list("xa_init_program", nullptr, nullptr, nullptr, nullptr), [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = mc;
      [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_mput("live-syms", nullptr, _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_wasm_mput("live-bigs", nullptr, _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = xa_be_wasm_mput("live-quos", nullptr, _x_th_3);
      return xa_be_wasm_mput("has-init", nullptr, _x_th_4);
    }());
  } else {
    const auto qsr = xa_be_wasm_qs_build(lquos, mc);
    const auto equos = al_nth(int64_t{0}, qsr);
    const auto qbss = al_nth(int64_t{1}, qsr);
    const auto qdata = al_nth(int64_t{2}, qsr);
    const auto qnc = al_nth(int64_t{3}, qsr);
    const auto qnr = al_nth(int64_t{4}, qsr);
    const auto mc1 = al_nth(int64_t{5}, qsr);
    const auto need_q = al_is_pair(equos);
    const auto nslots = al_if(al_truthy(need_q), [&]() { return xa_be_wasm_q_need_slots(equos); }, [&]() { return int64_t{0}; });
    [[maybe_unused]] const auto _chk = al_if(al_truthy(need_q), [&]() { return xa_be_wasm_q_check_cap(nslots, mc1); }, [&]() { return true; });
    const auto fx = al_if(al_truthy(need_q), [&]() { return xa_be_wasm_gen_fx(int64_t{0}, nslots); }, [&]() { return nullptr; });
    const auto a0 = al_if(al_truthy(need_q), [&]() { return xa_be_wasm_pro(fx, mc1, nullptr); }, [&]() { return nullptr; });
    const auto a1 = [&]() -> AlVal {
      if (nsyms == int64_t{0}) {
        return a0;
      } else {
        [[maybe_unused]] const auto _x_th_1 = a0;
        [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_addr64("xa_wasm_sym_slots_start", int64_t{0}, _x_th_1);
        [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_i64_const(nsyms, _x_th_2);
        [[maybe_unused]] const auto _x_th_4 = xa_be_wasm_addr64("xa_wasm_sym_blob", int64_t{0}, _x_th_3);
        return xa_obj_wasm_call(xa_be_wasm_fidx("rt_init_syms_wasm", mc1), _x_th_4);
      }
    }();
    const auto a2 = [&]() -> AlVal {
      if (nbigs == int64_t{0}) {
        return a1;
      } else {
        [[maybe_unused]] const auto _x_th_1 = a1;
        [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_addr64("xa_wasm_big_slots_start", int64_t{0}, _x_th_1);
        [[maybe_unused]] const auto _x_th_3 = xa_obj_wasm_i64_const(nbigs, _x_th_2);
        [[maybe_unused]] const auto _x_th_4 = xa_be_wasm_addr64("xa_wasm_big_blob", int64_t{0}, _x_th_3);
        return xa_obj_wasm_call(xa_be_wasm_fidx("rt_init_bigs_wasm", mc1), _x_th_4);
      }
    }();
    const auto a2q = [&]() -> AlVal {
      if (qnc == int64_t{0}) {
        return a2;
      } else {
        [[maybe_unused]] const auto _x_th_1 = a2;
        [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_addr32("xa_qs_cells", int64_t{0}, _x_th_1);
        [[maybe_unused]] const auto _x_th_3 = xa_be_wasm_addr32("xqp_all", int64_t{0}, _x_th_2);
        [[maybe_unused]] const auto _x_th_4 = xa_obj_wasm_i32_const(qnc, _x_th_3);
        [[maybe_unused]] const auto _x_th_5 = xa_be_wasm_addr32("xa_qs_src", int64_t{0}, _x_th_4);
        [[maybe_unused]] const auto _x_th_6 = xa_be_wasm_addr32("xa_qs_roots", int64_t{0}, _x_th_5);
        [[maybe_unused]] const auto _x_th_7 = xa_obj_wasm_i32_const(qnr, _x_th_6);
        return xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_qs_unpack", mc1), _x_th_7);
      }
    }();
    const auto r3 = al_if(al_truthy(need_q), [&]() { return xa_be_wasm_init_quotes(equos, fx, mc1, a2q); }, [&]() { return al_cons(a2q, mc1); });
    const auto mc3 = al_tail(r3);
    const auto a4 = [&]() -> AlVal {
      if (al_truthy(has_top)) {
        const auto a = xa_obj_wasm_call(xa_be_wasm_fidx(top_fn, mc3), al_head(r3));
        const auto info = xa_be_wasm_fn_info(top_fn, mc3);
        if (al_is_null(xa_be_wasm_info_rvt(info))) {
          return a;
        } else {
          return xa_obj_wasm_drop(xa_be_wasm_call_legacy(info, a));
        }
      } else {
        return al_head(r3);
      }
    }();
    const auto a5 = al_if(al_truthy(need_q), [&]() { return xa_be_wasm_epi(fx, mc3, a4); }, [&]() { return a4; });
    return al_cons(al_list(
      "xa_init_program",
      nullptr,
      nullptr,
      al_if(al_truthy(need_q), [&]() { return xa_be_wasm_gen_locals(); }, [&]() { return nullptr; }),
      a5
    ), [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = mc3;
      [[maybe_unused]] const auto _x_th_2 = xa_be_wasm_mput("live-syms", lsyms, _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_wasm_mput("live-bigs", lbigs, _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = xa_be_wasm_mput("live-quos", lquos, _x_th_3);
      [[maybe_unused]] const auto _x_th_5 = xa_be_wasm_mput("qs-bss", qbss, _x_th_4);
      [[maybe_unused]] const auto _x_th_6 = xa_be_wasm_mput("qs-data", qdata, _x_th_5);
      return xa_be_wasm_mput("has-init", true, _x_th_6);
    }());
  }
}

/// Wrap integer `v` to signed two's-complement width of AIR type `ty` (`0`/`1` for `b1`), or nil for other types.
// local
[[nodiscard]] AlVal xa_be_wasm_pconst_wrap(auto v, auto ty) {
  if (al_equal(ty, "b1")) {
    if (al_mod(v, int64_t{2}) == int64_t{0}) {
      return int64_t{0};
    } else {
      return int64_t{1};
    }
  } else if (al_equal(ty, "i8")) {
    const auto u = al_mod(v, int64_t{256});
    if (u >= int64_t{128}) {
      return (u - int64_t{256});
    } else {
      return u;
    }
  } else if (al_equal(ty, "i16")) {
    const auto u = al_mod(v, int64_t{65536});
    if (u >= int64_t{32768}) {
      return (u - int64_t{65536});
    } else {
      return u;
    }
  } else if (al_equal(ty, "i32")) {
    const auto u = al_mod(v, int64_t{4294967296LL});
    if (u >= int64_t{2147483648LL}) {
      return (u - int64_t{4294967296LL});
    } else {
      return u;
    }
  } else if (al_equal(ty, "i64") || al_equal(ty, "ptr") || al_equal(ty, "val")) {
    return xa_obj_wasm_norm_i64(v);
  } else {
    return nullptr;
  }
}

/// AIR type name of operand `op` using function value table `valtbl`.
// local
[[nodiscard]] AlVal xa_be_wasm_pconst_opty(auto op, auto valtbl) {
  if (al_eq(xa_air_v_op_tag(op), al_sym("var"))) {
    return xa_be_wasm_vty(xa_air_v_op_arg1(op), valtbl);
  } else {
    return xa_be_wasm_tyname(xa_air_v_op_type(op, nullptr));
  }
}

/// Look up signed 64-bit integer constant value of operand `op` under known-constant map `cm`, or nil.
// local
[[nodiscard]] AlVal xa_be_wasm_pconst_of(auto op, auto cm) {
  const auto tg = xa_air_v_op_tag(op);
  if (al_eq(tg, al_sym("imm-i"))) {
    const auto v = xa_air_v_op_arg1(op);
    if (al_is_int(v)) {
      return xa_obj_wasm_norm_i64(v);
    } else {
      return nullptr;
    }
  } else if (al_eq(tg, al_sym("var"))) {
    return al_get(cm, xa_air_v_op_arg1(op));
  } else {
    return nullptr;
  }
}

/// Constant-fold binary integer ALU (width-wrapped) and full signed i64 compare ops under Wasm32/AIR semantics.
// local
[[nodiscard]] AlVal xa_be_wasm_pconst_bin(auto op, auto ins, auto args, auto cm) {
  const auto a = xa_be_wasm_pconst_of(al_nth(int64_t{0}, args), cm);
  const auto b = xa_be_wasm_pconst_of(al_nth(int64_t{1}, args), cm);
  const auto dt = xa_be_wasm_tyname(xa_air_v_dst_type(al_head(xa_air_inst_dsts(ins))));
  const auto cmp_p = (al_equal(op, "l.eq") ||
    al_equal(op, "l.ne") ||
    al_equal(op, "l.lt") ||
    al_equal(op, "l.le") ||
    al_equal(op, "l.gt") ||
    al_equal(op, "l.ge"));
  if (al_equal(op, "l.and") &&
    ((al_is_int(a) && (a == int64_t{0})) || (al_is_int(b) && (b == int64_t{0})))) {
    return int64_t{0};
  } else if (al_equal(op, "l.or") &&
    al_equal(dt, "b1") &&
    ((al_is_int(a) && (!(xa_obj_wasm_norm_i32(a) == int64_t{0}))) ||
      (al_is_int(b) && (!(xa_obj_wasm_norm_i32(b) == int64_t{0}))))) {
    return int64_t{1};
  } else if ((!al_is_int(a)) || (!al_is_int(b))) {
    return nullptr;
  } else if (al_truthy(cmp_p)) {
    const auto wa = xa_obj_wasm_norm_i64(a);
    const auto wb = xa_obj_wasm_norm_i64(b);
    if (al_equal(op, "l.eq")) {
      if (wa == wb) {
        return int64_t{1};
      } else {
        return int64_t{0};
      }
    } else if (al_equal(op, "l.ne")) {
      if (!(wa == wb)) {
        return int64_t{1};
      } else {
        return int64_t{0};
      }
    } else if (al_equal(op, "l.lt")) {
      if (wa < wb) {
        return int64_t{1};
      } else {
        return int64_t{0};
      }
    } else if (al_equal(op, "l.le")) {
      if (wa <= wb) {
        return int64_t{1};
      } else {
        return int64_t{0};
      }
    } else if (al_equal(op, "l.gt")) {
      if (wa > wb) {
        return int64_t{1};
      } else {
        return int64_t{0};
      }
    } else {
      if (wa >= wb) {
        return int64_t{1};
      } else {
        return int64_t{0};
      }
    }
  } else if (al_equal(dt, "b1")) {
    const auto ba = xa_obj_wasm_norm_i32(a);
    const auto bb = xa_obj_wasm_norm_i32(b);
    if (al_equal(op, "l.and")) {
      return xa_obj_wasm_norm_i32((ba & bb));
    } else if (al_equal(op, "l.or")) {
      return xa_obj_wasm_norm_i32((ba | bb));
    } else if (al_equal(op, "l.xor")) {
      return xa_obj_wasm_norm_i32((ba ^ bb));
    } else {
      return nullptr;
    }
  } else {
    const auto wa = xa_be_wasm_pconst_wrap(a, dt);
    const auto wb = xa_be_wasm_pconst_wrap(b, dt);
    if (al_is_null(wa) || al_is_null(wb)) {
      return nullptr;
    } else if (al_equal(op, "l.add")) {
      return xa_be_wasm_pconst_wrap((wa + wb), dt);
    } else if (al_equal(op, "l.sub")) {
      return xa_be_wasm_pconst_wrap((wa - wb), dt);
    } else if (al_equal(op, "l.and") &&
      al_truthy(xa_be_a64_fixnum_fits(wa)) &&
      al_truthy(xa_be_a64_fixnum_fits(wb))) {
      return xa_be_wasm_pconst_wrap((wa & wb), dt);
    } else if (al_equal(op, "l.or") &&
      al_truthy(xa_be_a64_fixnum_fits(wa)) &&
      al_truthy(xa_be_a64_fixnum_fits(wb))) {
      return xa_be_wasm_pconst_wrap((wa | wb), dt);
    } else if (al_equal(op, "l.xor") &&
      al_truthy(xa_be_a64_fixnum_fits(wa)) &&
      al_truthy(xa_be_a64_fixnum_fits(wb))) {
      return xa_be_wasm_pconst_wrap((wa ^ wb), dt);
    } else {
      return nullptr;
    }
  }
}

/// Evaluate a constant-foldable Wasm32 instruction under `cm` (TC[base]=4096, TC[sandbox]=0, cpu.has=0); returns int or nil.
// local
[[nodiscard]] AlVal xa_be_wasm_pconst_inst(auto ins, auto cm, auto valtbl) {
  const auto op = al_str(xa_air_inst_op(ins));
  const auto args = xa_air_inst_args(ins);
  if (al_equal(op, "l.tc.load")) {
    const auto ty = xa_be_wasm_imm_type(args);
    const auto rem = al_if(al_is_null(ty), [&]() { return args; }, [&]() { return al_tail(args); });
    const auto sn = xa_air_v_tc_slot_name(al_head(rem));
    if (al_is_pair(al_tail(rem))) {
      return nullptr;
    } else if (al_equal(sn, "base")) {
      return int64_t{4096};
    } else if (al_equal(sn, "sandbox")) {
      return int64_t{0};
    } else {
      return nullptr;
    }
  } else if (al_equal(op, "l.cpu.has")) {
    return int64_t{0};
  } else if (al_equal(op, "l.load") ||
    al_equal(op, "l.load.imm") ||
    al_equal(op, "l.load.acq") ||
    al_equal(op, "l.load.sc")) {
    const auto ty = xa_be_wasm_imm_type(args);
    const auto rem = al_if(al_is_null(ty), [&]() { return args; }, [&]() { return al_tail(args); });
    const auto ba = xa_be_wasm_pconst_of(al_nth(int64_t{0}, rem), cm);
    const auto oa = al_if(al_is_pair(al_tail(rem)), [&]() { return xa_be_wasm_pconst_of(al_nth(int64_t{1}, rem), cm); }, [&]() { return int64_t{0}; });
    if (al_is_int(ba) && al_is_int(oa) && (xa_obj_wasm_norm_i64((ba + oa)) == int64_t{4416})) {
      return int64_t{0};
    } else {
      return nullptr;
    }
  } else if (al_equal(op, "l.i64.to.ptr") || al_equal(op, "l.ptr.to.i64") || al_equal(op, "h.refine")) {
    return xa_be_wasm_pconst_of(al_head(args), cm);
  } else if (al_equal(op, "l.zext") || al_equal(op, "l.sext") || al_equal(op, "l.trunc")) {
    const auto ty = xa_be_wasm_imm_type(args);
    const auto src = al_if(al_is_null(ty), [&]() { return al_head(args); }, [&]() { return al_nth(int64_t{1}, args); });
    const auto v = xa_be_wasm_pconst_of(src, cm);
    const auto dt = xa_be_wasm_tyname(xa_air_v_dst_type(al_head(xa_air_inst_dsts(ins))));
    const auto sty = xa_be_wasm_pconst_opty(src, valtbl);
    if (!al_is_int(v)) {
      return nullptr;
    } else if (v == int64_t{0}) {
      return int64_t{0};
    } else if (al_equal(op, "l.sext") && al_equal(sty, "b1")) {
      if (v == int64_t{1}) {
        return int64_t{-1};
      } else {
        return nullptr;
      }
    } else if (v == int64_t{1}) {
      return xa_be_wasm_pconst_wrap(int64_t{1}, dt);
    } else {
      return nullptr;
    }
  } else if (al_equal(op, "l.not")) {
    const auto d = al_head(xa_air_inst_dsts(ins));
    const auto dt = xa_be_wasm_tyname(xa_air_v_dst_type(d));
    const auto v = xa_be_wasm_pconst_of(al_head(args), cm);
    if (al_equal(dt, "b1") && al_is_int(v)) {
      if (v == int64_t{0}) {
        return int64_t{1};
      } else {
        return int64_t{0};
      }
    } else {
      return nullptr;
    }
  } else if (al_equal(op, "l.select")) {
    const auto c = xa_be_wasm_pconst_of(al_nth(int64_t{0}, args), cm);
    if (al_is_int(c)) {
      const auto v = xa_be_wasm_pconst_of(
        al_if((c == int64_t{0}), [&]() { return al_nth(int64_t{2}, args); }, [&]() { return al_nth(int64_t{1}, args); }),
        cm
      );
      if (al_is_int(v)) {
        return xa_be_wasm_pconst_wrap(
          v,
          xa_be_wasm_tyname(xa_air_v_dst_type(al_head(xa_air_inst_dsts(ins))))
        );
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  } else if (al_equal(op, "l.add") ||
    al_equal(op, "l.sub") ||
    al_equal(op, "l.and") ||
    al_equal(op, "l.or") ||
    al_equal(op, "l.xor") ||
    al_equal(op, "l.eq") ||
    al_equal(op, "l.ne") ||
    al_equal(op, "l.lt") ||
    al_equal(op, "l.le") ||
    al_equal(op, "l.gt") ||
    al_equal(op, "l.ge")) {
    return xa_be_wasm_pconst_bin(op, ins, args, cm);
  } else {
    return nullptr;
  }
}

/// Scan instructions `i..n-1` of a block, recording constant results into `cm`.
// local
[[nodiscard]] AlVal xa_be_wasm_pconst_insts(auto insts, auto i, auto n, auto cm, auto valtbl) {
  if (i >= n) {
    return cm;
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto ds = xa_air_inst_dsts(ins);
    const auto v = al_if((al_is_pair(ds) && al_is_null(al_tail(ds))), [&]() { return xa_be_wasm_pconst_inst(ins, cm, valtbl); }, [&]() { return nullptr; });
    return xa_be_wasm_pconst_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      al_if(al_is_null(v), [&]() { return cm; }, [&]() { return al_put(cm, xa_air_v_dst_name(al_head(ds)), v); }),
      valtbl
    );
  }
}

/// Collect known Wasm32 constants across all blocks of a function (instruction defs only, never block params).
// local
[[nodiscard]] AlVal xa_be_wasm_pconst_blks(auto blks, auto bi, auto nb, auto cm, auto valtbl) {
  if (bi >= nb) {
    return cm;
  } else {
    const auto insts = xa_air_blk_insts(xa_air_v_blk_at(blks, bi));
    return xa_be_wasm_pconst_blks(
      blks,
      al_fx_add(bi, int64_t{1}),
      nb,
      xa_be_wasm_pconst_insts(insts, int64_t{0}, xa_air_v_ninsts(insts), cm, valtbl),
      valtbl
    );
  }
}

/// Fold constant `br` terminators to `jump` across blocks `bi..nb-1`; returns `(cons blocks-rev folded-p)`.
// local
[[nodiscard]] AlVal xa_be_wasm_prune_fold_blks(auto blks, auto bi, auto nb, auto cm, auto acc, auto folded) {
  if (bi >= nb) {
    return al_cons(acc, folded);
  } else {
    const auto b = xa_air_v_blk_at(blks, bi);
    const auto tm = xa_air_blk_term(b);
    if ((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "br")) {
      const auto args = xa_air_term_args(tm);
      const auto cv = xa_be_wasm_pconst_of(al_nth(int64_t{0}, args), cm);
      if (al_is_int(cv)) {
        const auto tgt = al_if((cv == int64_t{0}), [&]() { return al_nth(int64_t{2}, args); }, [&]() { return al_nth(int64_t{1}, args); });
        const auto ntm = xa_air_mk_term("jump", al_list(tgt), nullptr, xa_air_term_attrs(tm));
        const auto nb1 = xa_air_mk_blk(
          xa_air_blk_id(b),
          xa_air_blk_name(b),
          xa_air_blk_params(b),
          xa_air_blk_insts(b),
          ntm,
          xa_air_blk_attrs(b)
        );
        return xa_be_wasm_prune_fold_blks(
          blks,
          al_fx_add(bi, int64_t{1}),
          nb,
          cm,
          al_cons(nb1, acc),
          true
        );
      } else {
        return xa_be_wasm_prune_fold_blks(
          blks,
          al_fx_add(bi, int64_t{1}),
          nb,
          cm,
          al_cons(b, acc),
          folded
        );
      }
    } else {
      return xa_be_wasm_prune_fold_blks(
        blks,
        al_fx_add(bi, int64_t{1}),
        nb,
        cm,
        al_cons(b, acc),
        folded
      );
    }
  }
}

/// Index block list by block name.
// local
[[nodiscard]] AlVal xa_be_wasm_prune_blk_map(auto blks, auto m) {
  if (al_is_null(blks)) {
    return m;
  } else {
    return xa_be_wasm_prune_blk_map(
      al_tail(blks),
      al_put(m, xa_air_blk_name(al_head(blks)), al_head(blks))
    );
  }
}

/// BFS marking every block name reachable from `wl`.
// local
[[nodiscard]] AlVal xa_be_wasm_prune_reach(auto wl, auto seen, auto bmap) {
  if (al_is_null(wl)) {
    return seen;
  } else if (!(al_is_null(al_get(seen, al_head(wl))))) {
    return xa_be_wasm_prune_reach(al_tail(wl), seen, bmap);
  } else {
    const auto b = al_get(bmap, al_head(wl));
    const auto succs = al_if(al_is_null(b), [&]() { return nullptr; }, [&]() { return xa_be_wasm_term_succs(xa_air_blk_term(b)); });
    return xa_be_wasm_prune_reach(
      xa_rev_prepend(succs, al_tail(wl)),
      al_put(seen, al_head(wl), true),
      bmap
    );
  }
}

/// Filter block list to those present in `seen`, preserving original order.
// local
[[nodiscard]] AlVal xa_be_wasm_prune_keep_blks(auto blks, auto seen, auto acc) {
  if (al_is_null(blks)) {
    return al_reverse(acc);
  } else {
    const auto b = al_head(blks);
    return xa_be_wasm_prune_keep_blks(
      al_tail(blks),
      seen,
      al_if(al_is_null(al_get(seen, xa_air_blk_name(b))), [&]() { return acc; }, [&]() { return al_cons(b, acc); })
    );
  }
}

/// True when an instruction is pure and safe to delete if its single result has zero uses.
// local
[[nodiscard]] AlVal xa_be_wasm_prune_dce_op_p(auto ins, auto cm, auto valtbl) {
  const auto op = al_str(xa_air_inst_op(ins));
  if (al_equal(op, "l.tc.load") ||
    al_equal(op, "l.cpu.has") ||
    al_equal(op, "l.add") ||
    al_equal(op, "l.sub") ||
    al_equal(op, "l.mul") ||
    al_equal(op, "l.and") ||
    al_equal(op, "l.or") ||
    al_equal(op, "l.xor") ||
    al_equal(op, "l.eq") ||
    al_equal(op, "l.ne") ||
    al_equal(op, "l.lt") ||
    al_equal(op, "l.le") ||
    al_equal(op, "l.gt") ||
    al_equal(op, "l.ge") ||
    al_equal(op, "l.ult") ||
    al_equal(op, "l.ule") ||
    al_equal(op, "l.ugt") ||
    al_equal(op, "l.uge") ||
    al_equal(op, "l.not") ||
    al_equal(op, "l.neg") ||
    al_equal(op, "l.select") ||
    al_equal(op, "l.zext") ||
    al_equal(op, "l.sext") ||
    al_equal(op, "l.trunc") ||
    al_equal(op, "l.i64.to.ptr") ||
    al_equal(op, "l.ptr.to.i64") ||
    al_equal(op, "l.val.bits") ||
    al_equal(op, "l.val.from.i64") ||
    al_equal(op, "h.refine") ||
    al_equal(op, "h.const")) {
    return true;
  } else if (al_equal(op, "l.load") ||
    al_equal(op, "l.load.imm") ||
    al_equal(op, "l.load.acq") ||
    al_equal(op, "l.load.sc")) {
    return (!(al_is_null(xa_be_wasm_pconst_inst(ins, cm, valtbl))));
  } else {
    return nullptr;
  }
}

/// Drop dead pure instructions in one block whose single destination has zero uses in `uses`.
// local
[[nodiscard]] AlVal xa_be_wasm_prune_dce_insts(auto insts, auto i, auto n, auto uses, auto cm, auto valtbl, auto acc) {
  if (i >= n) {
    return al_reverse(acc);
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto ds = xa_air_inst_dsts(ins);
    const auto drop_p = al_and(
      al_is_pair(ds),
      [&]() -> AlVal {
        return al_and(
          al_is_null(al_tail(ds)),
          [&]() -> AlVal {
            return al_and(
              al_is_null(al_get(uses, xa_air_v_dst_name(al_head(ds)))),
              [&]() -> AlVal {
                return xa_be_wasm_prune_dce_op_p(ins, cm, valtbl);
              }
            );
          }
        );
      }
    );
    return xa_be_wasm_prune_dce_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      uses,
      cm,
      valtbl,
      al_if(al_truthy(drop_p), [&]() { return acc; }, [&]() { return al_cons(ins, acc); })
    );
  }
}

/// Run one DCE sweep across block list `blks`.
// local
[[nodiscard]] AlVal xa_be_wasm_prune_dce_pass(auto blks, auto uses, auto cm, auto valtbl, auto acc) {
  if (al_is_null(blks)) {
    return al_reverse(acc);
  } else {
    const auto b = al_head(blks);
    const auto insts = xa_air_blk_insts(b);
    const auto ni = xa_be_wasm_prune_dce_insts(
      insts,
      int64_t{0},
      xa_air_v_ninsts(insts),
      uses,
      cm,
      valtbl,
      nullptr
    );
    const auto nb1 = xa_air_mk_blk(
      xa_air_blk_id(b),
      xa_air_blk_name(b),
      xa_air_blk_params(b),
      xa_air_list_to_vec(ni),
      xa_air_blk_term(b),
      xa_air_blk_attrs(b)
    );
    return xa_be_wasm_prune_dce_pass(al_tail(blks), uses, cm, valtbl, al_cons(nb1, acc));
  }
}

/// Prune Wasm32 dead sandbox (`TC[320] == 0`) and CPU-feature (`l.cpu.has == 0`) branches and unreachable blocks.
[[nodiscard]] AlVal xa_be_wasm_prune_fn(auto fn) {
  const auto blks = xa_air_fn_blocks(fn);
  const auto nb = xa_air_v_nblks(blks);
  const auto valtbl = xa_air_fn_valtbl(fn);
  if (nb <= int64_t{0}) {
    return fn;
  } else {
    const auto cm = xa_be_wasm_pconst_blks(blks, int64_t{0}, nb, AlMap{}, valtbl);
    const auto fr = al_if((al_len(cm) == int64_t{0}), [&]() { return al_cons(nullptr, nullptr); }, [&]() { return xa_be_wasm_prune_fold_blks(blks, int64_t{0}, nb, cm, nullptr, nullptr); });
    if (!al_truthy(al_tail(fr))) {
      return fn;
    } else {
      const auto blks1 = al_reverse(al_head(fr));
      const auto bmap = xa_be_wasm_prune_blk_map(blks1, AlMap{});
      const auto seen = xa_be_wasm_prune_reach(al_list(xa_air_blk_name(al_head(blks1))), AlMap{}, bmap);
      const auto kept = xa_be_wasm_prune_keep_blks(blks1, seen, nullptr);
      const auto v1 = xa_air_list_to_vec(kept);
      const auto u1 = xa_be_wasm_kconst_uses(v1, int64_t{0}, xa_air_v_nblks(v1), AlMap{});
      const auto k2 = xa_be_wasm_prune_dce_pass(kept, u1, cm, valtbl, nullptr);
      const auto v2 = xa_air_list_to_vec(k2);
      const auto u2 = xa_be_wasm_kconst_uses(v2, int64_t{0}, xa_air_v_nblks(v2), AlMap{});
      const auto k3 = xa_be_wasm_prune_dce_pass(k2, u2, cm, valtbl, nullptr);
      return xa_air_mk_fn(
        xa_air_fn_name(fn),
        xa_air_fn_params(fn),
        xa_air_fn_rets(fn),
        xa_air_fn_effects(fn),
        xa_air_fn_caps(fn),
        xa_air_list_to_vec(k3),
        valtbl,
        xa_air_fn_valord(fn),
        xa_air_fn_blkidx(fn),
        xa_air_fn_attrs(fn)
      );
    }
  }
}

/// True when `ins` is a zero-temp, pure, non-trapping single-result op safe to tree inline at its sole same-block use.
// local
[[nodiscard]] AlVal xa_be_wasm_treeable_op_p(auto op) {
  return xa_be_wasm_str_case(
    op,
    ("l.add"("l.sub", "l.mul", "l.and", "l.or", "l.xor", "l.eq", "l.ne", "l.lt", "l.le", "l.gt", "l.ge", "l.ult", "l.ule", "l.ugt", "l.uge", "l.shl", "l.shr", "l.sar", "l.not", "l.neg", "l.clz", "l.ctz", "l.popcnt", "l.zext", "l.sext", "l.trunc", "l.bitcast", "l.fadd", "l.fsub", "l.fmul", "l.fdiv", "l.fsqrt", "l.cvt.f64.i64", "l.cvt.f32.f64", "l.cvt.f64.f32", "l.tag", "l.addr", "l.fix.word", "l.val.bits", "l.ptr.to.i64", "l.i64.to.ptr", "l.val.from.i64", "h.refine", "l.select", "l.rotr32", "l.alloca", "l.sym.addr", "v.add", "v.sub", "v.mul", "v.div", "v.sqrt", "v.min", "v.max", "v.and", "v.or", "v.xor", "v.cmpeq", "v.cmpgt"))(true),
    else_(nullptr)
  );
}

/// Exclude multi-eval SIMD expansions (`v.mul` on `i8`, `v.min`/`v.max` on `i64`) from expression treeing.
// local
[[nodiscard]] AlVal xa_be_wasm_treeable_inst_p(auto op, auto dty) {
  return al_and(
    xa_be_wasm_treeable_op_p(op),
    [&]() -> AlVal {
      return ((!(al_equal(op, "v.mul") &&
          al_is_pair(dty) &&
          al_equal(al_str(al_nth(int64_t{1}, dty)), "i8"))) &&
        (!((al_equal(op, "v.min") || al_equal(op, "v.max")) &&
          al_is_pair(dty) &&
          al_equal(al_str(al_nth(int64_t{1}, dty)), "i64"))));
    }
  );
}

/// True when an instruction is a safepoint barrier for expression treeing.
// local
[[nodiscard]] AlVal xa_be_wasm_tree_barrier_p(auto op) {
  return (al_equal(op, "call") ||
    al_equal(op, "call.u") ||
    al_equal(op, "call.rt") ||
    al_equal(op, "call.clo") ||
    al_equal(op, "h.mv.call") ||
    al_equal(op, "call.ext") ||
    al_equal(op, "call.ext.raw") ||
    al_equal(op, "h.clo.new") ||
    al_equal(op, "l.alloc") ||
    al_equal(op, "l.alloc.fill") ||
    al_equal(op, "h.arena.enter") ||
    al_equal(op, "h.arena.exit"));
}

/// True when an instruction evaluates operands AFTER an embedded safepoint (bump epoch before recording its uses).
// local
[[nodiscard]] AlVal xa_be_wasm_tree_pre_barrier_p(auto op) {
  return (al_equal(op, "l.alloc") ||
    al_equal(op, "l.alloc.fill") ||
    al_equal(op, "h.clo.new") ||
    al_equal(op, "h.arena.exit"));
}

/// Record variable uses `vs` occurring in block `bi` at safepoint epoch `ep` onto `(list ucnt ublk uep)`.
// local
[[nodiscard]] AlVal xa_be_wasm_tree_rec_uses(auto vs, auto bi, auto ep, auto st) {
  if (al_is_null(vs)) {
    return st;
  } else {
    const auto v = al_head(vs);
    const auto uc = al_nth(int64_t{0}, st);
    const auto c = al_get(uc, v);
    return xa_be_wasm_tree_rec_uses(
      al_tail(vs),
      bi,
      ep,
      al_list(
        al_put(uc, v, al_if(al_is_null(c), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(c, int64_t{1}); })),
        al_put(al_nth(int64_t{1}, st), v, bi),
        al_put(al_nth(int64_t{2}, st), v, ep)
      )
    );
  }
}

/// Scan instructions `i..n-1` of block `bi`, recording treeable defs and safepoint-epoch uses.
// local
[[nodiscard]] AlVal xa_be_wasm_tree_scan_insts(auto insts, auto i, auto n, auto bi, auto ep, auto ust, auto dst) {
  if (i >= n) {
    return al_list(ep, ust, dst);
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto ep0 = al_if(al_truthy(xa_be_wasm_tree_pre_barrier_p(op)), [&]() { return al_fx_add(ep, int64_t{1}); }, [&]() { return ep; });
    const auto ust1 = xa_be_wasm_tree_rec_uses(
      xa_be_wasm_ops_vars(xa_air_inst_args(ins), nullptr),
      bi,
      ep0,
      ust
    );
    const auto ep1 = al_if(al_truthy(xa_be_wasm_tree_barrier_p(op)), [&]() { return al_fx_add(ep0, int64_t{1}); }, [&]() { return ep0; });
    const auto ds = xa_air_inst_dsts(ins);
    const auto dst1 = [&]() -> AlVal {
      if (al_is_pair(ds) &&
        al_is_null(al_tail(ds)) &&
        al_truthy(xa_be_wasm_treeable_inst_p(op, xa_air_v_dst_type(al_head(ds))))) {
        const auto nm = xa_air_v_dst_name(al_head(ds));
        return al_list(
          al_put(al_nth(int64_t{0}, dst), nm, bi),
          al_put(al_nth(int64_t{1}, dst), nm, ep1),
          al_put(al_nth(int64_t{2}, dst), nm, ins)
        );
      } else {
        return dst;
      }
    }();
    return xa_be_wasm_tree_scan_insts(insts, al_fx_add(i, int64_t{1}), n, bi, ep1, ust1, dst1);
  }
}

/// Scan all blocks for single-use same-block same-epoch treeable expressions.
// local
[[nodiscard]] AlVal xa_be_wasm_tree_scan_blks(auto blks, auto bi, auto nb, auto ust, auto dst) {
  if (bi >= nb) {
    return al_cons(ust, dst);
  } else {
    const auto b = xa_air_v_blk_at(blks, bi);
    const auto insts = xa_air_blk_insts(b);
    const auto r = xa_be_wasm_tree_scan_insts(
      insts,
      int64_t{0},
      xa_air_v_ninsts(insts),
      bi,
      int64_t{0},
      ust,
      dst
    );
    const auto tm = xa_air_blk_term(b);
    const auto ep = al_nth(int64_t{0}, r);
    const auto ust1 = [&]() -> AlVal {
      if (al_is_null(tm)) {
        return al_nth(int64_t{1}, r);
      } else {
        const auto op = al_str(xa_air_term_op(tm));
        const auto args = xa_air_term_args(tm);
        const auto u0 = xa_be_wasm_tree_rec_uses(
          xa_be_wasm_ops_vars(args, nullptr),
          bi,
          ep,
          al_nth(int64_t{1}, r)
        );
        if (al_equal(op, "switch") &&
          al_is_pair(args) &&
          al_eq(xa_air_v_op_tag(al_head(args)), al_sym("var"))) {
          return xa_be_wasm_tree_rec_uses(al_list(xa_air_v_op_arg1(al_head(args))), bi, ep, u0);
        } else {
          return u0;
        }
      }
    }();
    return xa_be_wasm_tree_scan_blks(
      blks,
      al_fx_add(bi, int64_t{1}),
      nb,
      ust1,
      al_nth(int64_t{2}, r)
    );
  }
}

/// Filter candidate defs `ks` to valid treed instructions `(name -> ins)`.
// local
[[nodiscard]] AlVal xa_be_wasm_tree_select(auto ks, auto ucnt, auto ublk, auto uep, auto dblk, auto dep, auto dins, auto kc, auto srm, auto slots, auto out) {
  if (al_is_null(ks)) {
    return out;
  } else {
    const auto k = al_head(ks);
    const auto ok = (al_equal(al_get(ucnt, k), int64_t{1}) &&
      al_equal(al_get(dblk, k), al_get(ublk, k)) &&
      al_equal(al_get(dep, k), al_get(uep, k)) &&
      al_is_null(al_get(kc, k)) &&
      al_is_null(al_get(srm, k)) &&
      al_is_null(al_get(slots, k)));
    return xa_be_wasm_tree_select(
      al_tail(ks),
      ucnt,
      ublk,
      uep,
      dblk,
      dep,
      dins,
      kc,
      srm,
      slots,
      al_if(al_truthy(ok), [&]() { return al_put(out, k, al_get(dins, k)); }, [&]() { return out; })
    );
  }
}

/// Build intra-block single-use pure expression tree map `(ssa-name -> inst)` for `xa-be-wasm-mk-fx`.
[[nodiscard]] AlVal xa_be_wasm_build_trees(auto blks, auto nb, auto kc, auto srm, auto slots) {
  const auto sc = xa_be_wasm_tree_scan_blks(
    blks,
    int64_t{0},
    nb,
    al_list(AlMap{}, AlMap{}, AlMap{}),
    al_list(AlMap{}, AlMap{}, AlMap{})
  );
  const auto ust = al_head(sc);
  const auto dst = al_tail(sc);
  return xa_be_wasm_tree_select(
    al_map_keys(al_nth(int64_t{2}, dst)),
    al_nth(int64_t{0}, ust),
    al_nth(int64_t{1}, ust),
    al_nth(int64_t{2}, ust),
    al_nth(int64_t{0}, dst),
    al_nth(int64_t{1}, dst),
    al_nth(int64_t{2}, dst),
    kc,
    srm,
    slots,
    AlMap{}
  );
}

/// Return the treed defining instruction of SSA name `nm`, or nil.
[[nodiscard]] AlVal xa_be_wasm_tree_of(auto nm, auto fx) {
  const auto tm = al_get(fx, "tree");
  if (al_is_null(tm)) {
    return nullptr;
  } else {
    return al_get(tm, nm);
  }
}

/// Push a binary integer ALU expression onto the Wasm stack (peepholes `& 0xffffffff`, `+ 0`, `- 0`).
[[nodiscard]] AlVal xa_be_wasm_push_alu(auto ins, auto op64, auto op32, auto fx, auto mc, auto acc) {
  const auto d = al_head(xa_air_inst_dsts(ins));
  const auto dt = xa_be_wasm_tyname(xa_air_v_dst_type(d));
  const auto b1p = al_equal(dt, "b1");
  const auto args = xa_air_inst_args(ins);
  const auto a0 = al_nth(int64_t{0}, args);
  const auto a1 = al_nth(int64_t{1}, args);
  if (al_truthy(b1p)) {
    const auto r = xa_be_wasm_op2(args, int64_t{127}, fx, mc, acc);
    return al_list(al_cons(op32, al_head(r)), al_tail(r), int64_t{127});
  } else if ((op64 == int64_t{131}) &&
    al_eq(xa_air_v_op_tag(a1), al_sym("imm-i")) &&
    (xa_air_v_op_arg1(a1) == int64_t{4294967295LL})) {
    const auto r = xa_be_wasm_op(a0, int64_t{126}, nullptr, fx, mc, acc);
    return al_list(
      xa_be_wasm_wrap(dt, al_cons(int64_t{173}, al_cons(int64_t{167}, al_head(r)))),
      al_tail(r),
      int64_t{126}
    );
  } else if ((op64 == int64_t{131}) &&
    al_eq(xa_air_v_op_tag(a0), al_sym("imm-i")) &&
    (xa_air_v_op_arg1(a0) == int64_t{4294967295LL})) {
    const auto r = xa_be_wasm_op(a1, int64_t{126}, nullptr, fx, mc, acc);
    return al_list(
      xa_be_wasm_wrap(dt, al_cons(int64_t{173}, al_cons(int64_t{167}, al_head(r)))),
      al_tail(r),
      int64_t{126}
    );
  } else if (al_equal(dt, "i64") &&
    ((op64 == int64_t{124}) || (op64 == int64_t{125})) &&
    al_eq(xa_air_v_op_tag(a1), al_sym("imm-i")) &&
    (xa_air_v_op_arg1(a1) == int64_t{0})) {
    const auto r = xa_be_wasm_op(a0, int64_t{126}, nullptr, fx, mc, acc);
    return al_list(al_head(r), al_tail(r), int64_t{126});
  } else if (al_equal(dt, "i64") &&
    (op64 == int64_t{124}) &&
    al_eq(xa_air_v_op_tag(a0), al_sym("imm-i")) &&
    (xa_air_v_op_arg1(a0) == int64_t{0})) {
    const auto r = xa_be_wasm_op(a1, int64_t{126}, nullptr, fx, mc, acc);
    return al_list(al_head(r), al_tail(r), int64_t{126});
  } else {
    const auto r = xa_be_wasm_op2(args, int64_t{126}, fx, mc, acc);
    return al_list(xa_be_wasm_wrap(dt, al_cons(op64, al_head(r))), al_tail(r), int64_t{126});
  }
}

/// Push a pure unary op expression onto the Wasm stack; returns `(list acc mc valtype)`.
// local
[[nodiscard]] AlVal xa_be_wasm_push_unary(auto ins, auto op, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto ty = xa_be_wasm_imm_type(args);
  const auto src = al_if(al_is_null(ty), [&]() { return al_head(args); }, [&]() { return al_nth(int64_t{1}, args); });
  const auto d = al_head(xa_air_inst_dsts(ins));
  const auto dt = xa_be_wasm_tyname(xa_air_v_dst_type(d));
  const auto sty = xa_be_wasm_opty(src, fx);
  return xa_be_wasm_str_case(
    op,
    "l.zext"([&]() -> AlVal {
      if (al_equal(sty, "b1")) {
        const auto r = xa_be_wasm_op(src, int64_t{127}, nullptr, fx, mc, acc);
        return al_list(al_cons(int64_t{173}, al_head(r)), al_tail(r), int64_t{126});
      } else {
        const auto r = xa_be_wasm_op(src, int64_t{126}, nullptr, fx, mc, acc);
        const auto zm = xa_be_wasm_zmask(sty);
        return al_list(
          [&]() -> AlVal {
            if (al_is_null(zm)) {
              return al_head(r);
            } else if (zm == int64_t{4294967295LL}) {
              return al_cons(int64_t{173}, al_cons(int64_t{167}, al_head(r)));
            } else {
              return al_cons(int64_t{131}, xa_obj_wasm_i64_const(zm, al_head(r)));
            }
          }(),
          al_tail(r),
          int64_t{126}
        );
      }
    }()),
    "l.sext"([&]() -> AlVal {
      if (al_equal(sty, "b1")) {
        const auto r = xa_be_wasm_op(
          src,
          int64_t{127},
          nullptr,
          fx,
          mc,
          xa_obj_wasm_i64_const(int64_t{0}, acc)
        );
        return al_list(
          al_cons(int64_t{125}, al_cons(int64_t{173}, al_head(r))),
          al_tail(r),
          int64_t{126}
        );
      } else {
        const auto r = xa_be_wasm_op(src, int64_t{126}, nullptr, fx, mc, acc);
        return al_list(xa_be_wasm_wrap(dt, xa_be_wasm_wrap(sty, al_head(r))), al_tail(r), int64_t{126});
      }
    }()),
    "l.trunc"([&]() -> AlVal {
      if (al_equal(dt, "b1")) {
        const auto r = xa_be_wasm_op(src, int64_t{126}, nullptr, fx, mc, acc);
        return al_list(
          al_cons(int64_t{113}, xa_obj_wasm_i32_const(int64_t{1}, al_cons(int64_t{167}, al_head(r)))),
          al_tail(r),
          int64_t{127}
        );
      } else {
        const auto r = xa_be_wasm_op(src, int64_t{126}, nullptr, fx, mc, acc);
        return al_list(xa_be_wasm_wrap(dt, al_head(r)), al_tail(r), int64_t{126});
      }
    }()),
    "l.bitcast"([&]() -> AlVal {
      const auto svt = xa_be_wasm_vt(sty);
      const auto dvt = xa_be_wasm_vt(dt);
      if (al_eq(xa_air_v_op_tag(src), al_sym("imm-i")) && (dvt == int64_t{124})) {
        return al_list(xa_obj_wasm_f64_const_bits(xa_air_v_op_arg1(src), acc), mc, int64_t{124});
      } else if (al_eq(xa_air_v_op_tag(src), al_sym("imm-i")) && (dvt == int64_t{125})) {
        return al_list(xa_obj_wasm_f32_const_bits(xa_air_v_op_arg1(src), acc), mc, int64_t{125});
      } else {
        const auto r = xa_be_wasm_op(src, svt, nullptr, fx, mc, acc);
        const auto a1 = [&]() -> AlVal {
          if ((svt == int64_t{125}) && (dvt == int64_t{126})) {
            return al_cons(int64_t{172}, al_cons(int64_t{188}, al_head(r)));
          } else if ((svt == int64_t{126}) && (dvt == int64_t{125})) {
            return al_cons(int64_t{190}, al_cons(int64_t{167}, al_head(r)));
          } else {
            return xa_be_wasm_conv(svt, dvt, al_head(r));
          }
        }();
        const auto a2 = al_if(((dvt == int64_t{126}) && al_equal(dt, "i32") && (!(svt == int64_t{125}))), [&]() { return al_cons(int64_t{196}, a1); }, [&]() { return a1; });
        return al_list(a2, al_tail(r), dvt);
      }
    }()),
    "l.not"([&]() -> AlVal {
      if (al_equal(dt, "b1")) {
        const auto r = xa_be_wasm_op(src, int64_t{127}, nullptr, fx, mc, acc);
        return al_list(al_cons(int64_t{69}, al_head(r)), al_tail(r), int64_t{127});
      } else {
        const auto r = xa_be_wasm_op(src, int64_t{126}, nullptr, fx, mc, acc);
        return al_list(
          xa_be_wasm_wrap(
            dt,
            al_cons(int64_t{133}, xa_obj_wasm_i64_const(int64_t{-1}, al_head(r)))
          ),
          al_tail(r),
          int64_t{126}
        );
      }
    }()),
    "l.neg"([&]() -> AlVal {
      const auto r = xa_be_wasm_op(
        src,
        int64_t{126},
        nullptr,
        fx,
        mc,
        xa_obj_wasm_i64_const(int64_t{0}, acc)
      );
      return al_list(
        xa_be_wasm_wrap(dt, al_cons(int64_t{125}, al_head(r))),
        al_tail(r),
        int64_t{126}
      );
    }()),
    "l.clz"([&]() -> AlVal {
      const auto r = xa_be_wasm_op(src, int64_t{126}, nullptr, fx, mc, acc);
      return al_list(al_cons(int64_t{121}, al_head(r)), al_tail(r), int64_t{126});
    }()),
    "l.ctz"([&]() -> AlVal {
      const auto r = xa_be_wasm_op(src, int64_t{126}, nullptr, fx, mc, acc);
      return al_list(al_cons(int64_t{122}, al_head(r)), al_tail(r), int64_t{126});
    }()),
    "l.popcnt"([&]() -> AlVal {
      const auto r = xa_be_wasm_op(src, int64_t{126}, nullptr, fx, mc, acc);
      const auto zm = xa_be_wasm_zmask(dt);
      const auto a1 = al_if(al_is_null(zm), [&]() { return al_head(r); }, [&]() { return al_cons(int64_t{131}, xa_obj_wasm_i64_const(zm, al_head(r))); });
      return al_list(al_cons(int64_t{123}, a1), al_tail(r), int64_t{126});
    }()),
    "l.fsqrt"([&]() -> AlVal {
      const auto f32p = al_equal(dt, "f32");
      const auto r = xa_be_wasm_op(
        src,
        (al_truthy(f32p) ? int64_t{125} : int64_t{124}),
        nullptr,
        fx,
        mc,
        acc
      );
      return al_list(
        al_cons((al_truthy(f32p) ? int64_t{145} : int64_t{159}), al_head(r)),
        al_tail(r),
        (al_truthy(f32p) ? int64_t{125} : int64_t{124})
      );
    }()),
    "l.cvt.f64.i64"([&]() -> AlVal {
      const auto f32p = al_equal(dt, "f32");
      const auto r = xa_be_wasm_op(src, int64_t{126}, nullptr, fx, mc, acc);
      return al_list(
        al_cons((al_truthy(f32p) ? int64_t{180} : int64_t{185}), al_head(r)),
        al_tail(r),
        (al_truthy(f32p) ? int64_t{125} : int64_t{124})
      );
    }()),
    "l.cvt.f32.f64"([&]() -> AlVal {
      const auto r = xa_be_wasm_op(src, int64_t{124}, nullptr, fx, mc, acc);
      return al_list(al_cons(int64_t{182}, al_head(r)), al_tail(r), int64_t{125});
    }()),
    "l.cvt.f64.f32"([&]() -> AlVal {
      const auto r = xa_be_wasm_op(src, int64_t{125}, nullptr, fx, mc, acc);
      return al_list(al_cons(int64_t{187}, al_head(r)), al_tail(r), int64_t{124});
    }()),
    else_(al_error(al_cat("xa-be-wasm-push-unary: unexpected op ", op)))
  );
}

/// Push an integer comparison (`l.eq`..`l.uge`, optionally inverted for `br`), emitting 1-byte `i64.eqz`/`i32.eqz` for `== 0`.
[[nodiscard]] AlVal xa_be_wasm_push_cmp(auto op, auto args, auto invert_p, auto fx, auto mc, auto acc) {
  const auto eff = [&]() -> AlVal {
    if (!al_truthy(invert_p)) {
      return op;
    } else {
      return xa_be_wasm_str_case(
        op,
        "l.eq"("l.ne"),
        "l.ne"("l.eq"),
        "l.lt"("l.ge"),
        "l.ge"("l.lt"),
        "l.le"("l.gt"),
        "l.gt"("l.le"),
        "l.ult"("l.uge"),
        "l.uge"("l.ult"),
        "l.ule"("l.ugt"),
        "l.ugt"("l.ule"),
        else_(op)
      );
    }
  }();
  const auto vt = xa_be_wasm_cmp_vt(args, fx);
  const auto a0 = al_nth(int64_t{0}, args);
  const auto a1 = al_nth(int64_t{1}, args);
  if (al_equal(eff, "l.eq") &&
    al_eq(xa_air_v_op_tag(a1), al_sym("imm-i")) &&
    (xa_air_v_op_arg1(a1) == int64_t{0})) {
    const auto r = xa_be_wasm_op(a0, vt, nullptr, fx, mc, acc);
    return al_cons(al_cons(((vt == int64_t{127}) ? int64_t{69} : int64_t{80}), al_head(r)), al_tail(r));
  } else if (al_equal(eff, "l.eq") &&
    al_eq(xa_air_v_op_tag(a0), al_sym("imm-i")) &&
    (xa_air_v_op_arg1(a0) == int64_t{0})) {
    const auto r = xa_be_wasm_op(a1, vt, nullptr, fx, mc, acc);
    return al_cons(al_cons(((vt == int64_t{127}) ? int64_t{69} : int64_t{80}), al_head(r)), al_tail(r));
  } else {
    const auto r = xa_be_wasm_op2(args, vt, fx, mc, acc);
    const auto o64 = xa_be_wasm_str_case(
      eff,
      "l.eq"(int64_t{81}),
      "l.ne"(int64_t{82}),
      "l.lt"(int64_t{83}),
      "l.le"(int64_t{87}),
      "l.gt"(int64_t{85}),
      "l.ge"(int64_t{89}),
      "l.ult"(int64_t{84}),
      "l.ule"(int64_t{88}),
      "l.ugt"(int64_t{86}),
      else_(int64_t{90})
    );
    const auto o32 = xa_be_wasm_str_case(
      eff,
      "l.eq"(int64_t{70}),
      "l.ne"(int64_t{71}),
      "l.lt"(int64_t{72}),
      "l.le"(int64_t{76}),
      "l.gt"(int64_t{74}),
      "l.ge"(int64_t{78}),
      "l.ult"(int64_t{73}),
      "l.ule"(int64_t{77}),
      "l.ugt"(int64_t{75}),
      else_(int64_t{79})
    );
    return al_cons(al_cons(al_if((vt == int64_t{127}), [&]() { return o32; }, [&]() { return o64; }), al_head(r)), al_tail(r));
  }
}

/// Push a branch condition (optionally inverted), folding negated treed comparisons directly into inverted opcodes.
[[nodiscard]] AlVal xa_be_wasm_push_br_cond(auto cond_op, auto invert_p, auto fx, auto mc, auto acc) {
  const auto tr = al_if(al_eq(xa_air_v_op_tag(cond_op), al_sym("var")), [&]() { return xa_be_wasm_tree_of(xa_air_v_op_arg1(cond_op), fx); }, [&]() { return nullptr; });
  const auto top = al_if(al_is_null(tr), [&]() { return ""; }, [&]() { return al_str(xa_air_inst_op(tr)); });
  if (al_equal(top, "l.eq") ||
    al_equal(top, "l.ne") ||
    al_equal(top, "l.lt") ||
    al_equal(top, "l.le") ||
    al_equal(top, "l.gt") ||
    al_equal(top, "l.ge") ||
    al_equal(top, "l.ult") ||
    al_equal(top, "l.ule") ||
    al_equal(top, "l.ugt") ||
    al_equal(top, "l.uge")) {
    return xa_be_wasm_push_cmp(top, xa_air_inst_args(tr), invert_p, fx, mc, acc);
  } else {
    const auto r = xa_be_wasm_op(cond_op, int64_t{127}, nullptr, fx, mc, acc);
    return al_cons(al_if(al_truthy(invert_p), [&]() { return al_cons(int64_t{69}, al_head(r)); }, [&]() { return al_head(r); }), al_tail(r));
  }
}

/// Emit a treed single-use pure instruction inline onto the Wasm stack, converted to valtype `want`.
[[nodiscard]] AlVal xa_be_wasm_emit_tree(auto ins, auto want, auto fx, auto mc, auto acc) {
  const auto op = al_str(xa_air_inst_op(ins));
  const auto args = xa_air_inst_args(ins);
  const auto d = al_head(xa_air_inst_dsts(ins));
  const auto dn = xa_air_v_dst_name(d);
  const auto dt = xa_be_wasm_tyname(xa_air_v_dst_type(d));
  const auto res = xa_be_wasm_str_case(
    op,
    "l.add"(xa_be_wasm_push_alu(ins, int64_t{124}, int64_t{106}, fx, mc, acc)),
    "l.sub"(xa_be_wasm_push_alu(ins, int64_t{125}, int64_t{107}, fx, mc, acc)),
    "l.mul"(xa_be_wasm_push_alu(ins, int64_t{126}, int64_t{108}, fx, mc, acc)),
    "l.and"(xa_be_wasm_push_alu(ins, int64_t{131}, int64_t{113}, fx, mc, acc)),
    "l.or"(xa_be_wasm_push_alu(ins, int64_t{132}, int64_t{114}, fx, mc, acc)),
    "l.xor"(xa_be_wasm_push_alu(ins, int64_t{133}, int64_t{115}, fx, mc, acc)),
    ("l.eq"("l.ne", "l.lt", "l.le", "l.gt", "l.ge", "l.ult", "l.ule", "l.ugt", "l.uge"))([&]() -> AlVal {
      const auto r = xa_be_wasm_push_cmp(op, args, nullptr, fx, mc, acc);
      return al_list(al_head(r), al_tail(r), int64_t{127});
    }()),
    ("l.shl"("l.shr", "l.sar"))([&]() -> AlVal {
      const auto r0 = xa_be_wasm_op(al_nth(int64_t{0}, args), int64_t{126}, nullptr, fx, mc, acc);
      const auto zm = xa_be_wasm_zmask(dt);
      const auto a1 = [&]() -> AlVal {
        if (al_equal(op, "l.shr") && (!al_is_null(zm))) {
          if (zm == int64_t{4294967295LL}) {
            return al_cons(int64_t{173}, al_cons(int64_t{167}, al_head(r0)));
          } else {
            return al_cons(int64_t{131}, xa_obj_wasm_i64_const(zm, al_head(r0)));
          }
        } else {
          return al_head(r0);
        }
      }();
      const auto r1 = xa_be_wasm_op(al_nth(int64_t{1}, args), int64_t{126}, nullptr, fx, al_tail(r0), a1);
      const auto opc = [&]() -> AlVal {
        if (al_equal(op, "l.shl")) {
          return int64_t{134};
        } else if (al_equal(op, "l.shr")) {
          return int64_t{136};
        } else {
          return int64_t{135};
        }
      }();
      return al_list(xa_be_wasm_wrap(dt, al_cons(opc, al_head(r1))), al_tail(r1), int64_t{126});
    }()),
    ("l.fadd"("l.fsub", "l.fmul", "l.fdiv"))([&]() -> AlVal {
      const auto f32p = al_equal(dt, "f32");
      const auto vt = (al_truthy(f32p) ? int64_t{125} : int64_t{124});
      const auto r = xa_be_wasm_op2(args, vt, fx, mc, acc);
      const auto opc = xa_be_wasm_str_case(
        op,
        "l.fadd"((al_truthy(f32p) ? int64_t{146} : int64_t{160})),
        "l.fsub"((al_truthy(f32p) ? int64_t{147} : int64_t{161})),
        "l.fmul"((al_truthy(f32p) ? int64_t{148} : int64_t{162})),
        else_((al_truthy(f32p) ? int64_t{149} : int64_t{163}))
      );
      return al_list(al_cons(opc, al_head(r)), al_tail(r), vt);
    }()),
    ("l.val.bits"("l.ptr.to.i64", "l.i64.to.ptr", "l.val.from.i64", "h.refine"))([&]() -> AlVal {
      const auto vt = xa_be_wasm_vt(dt);
      const auto r = xa_be_wasm_op(al_head(args), vt, nullptr, fx, mc, acc);
      return al_list(al_head(r), al_tail(r), vt);
    }()),
    "l.fix.word"([&]() -> AlVal {
      const auto r = xa_be_wasm_op(al_head(args), int64_t{126}, nullptr, fx, mc, acc);
      return al_list(
        al_if((!(al_is_null(xa_air_v_get_attr(xa_air_inst_attrs(ins), "tag0")))), [&]() { return al_head(r); }, [&]() { return al_cons(int64_t{131}, xa_obj_wasm_i64_const(int64_t{-8}, al_head(r))); }),
        al_tail(r),
        int64_t{126}
      );
    }()),
    "l.tag"([&]() -> AlVal {
      const auto r = xa_be_wasm_op(al_head(args), int64_t{126}, nullptr, fx, mc, acc);
      return al_list(
        al_cons(int64_t{124}, xa_obj_wasm_i64_const(xa_air_v_op_arg1(al_nth(int64_t{1}, args)), al_head(r))),
        al_tail(r),
        int64_t{126}
      );
    }()),
    "l.addr"([&]() -> AlVal {
      const auto r = xa_be_wasm_op(al_head(args), int64_t{126}, nullptr, fx, mc, acc);
      return al_list(
        al_cons(int64_t{131}, xa_obj_wasm_i64_const(int64_t{-8}, al_head(r))),
        al_tail(r),
        int64_t{126}
      );
    }()),
    "l.select"([&]() -> AlVal {
      const auto vt = xa_be_wasm_vt(dt);
      const auto r0 = xa_be_wasm_op(al_nth(int64_t{1}, args), vt, nullptr, fx, mc, acc);
      const auto r1 = xa_be_wasm_op(al_nth(int64_t{2}, args), vt, nullptr, fx, al_tail(r0), al_head(r0));
      const auto r2 = xa_be_wasm_op(
        al_nth(int64_t{0}, args),
        int64_t{127},
        nullptr,
        fx,
        al_tail(r1),
        al_head(r1)
      );
      return al_list(xa_obj_wasm_select(al_head(r2)), al_tail(r2), vt);
    }()),
    "l.rotr32"([&]() -> AlVal {
      const auto r0 = xa_be_wasm_op(al_nth(int64_t{0}, args), int64_t{127}, nullptr, fx, mc, acc);
      const auto r1 = xa_be_wasm_op(
        al_nth(int64_t{1}, args),
        int64_t{127},
        nullptr,
        fx,
        al_tail(r0),
        al_head(r0)
      );
      return al_list(
        al_cons((al_equal(dt, "i32") ? int64_t{172} : int64_t{173}), al_cons(int64_t{120}, al_head(r1))),
        al_tail(r1),
        int64_t{126}
      );
    }()),
    "l.alloca"([&]() -> AlVal {
      const auto off = al_get(al_get(fx, "alloca"), dn);
      return al_list(
        [&]() -> AlVal {
          if (off == int64_t{0}) {
            return xa_be_wasm_asm(acc, lget(al_get(fx, "tlow")), op(int64_t{173}));
          } else {
            return xa_be_wasm_asm(
              acc,
              lget(al_get(fx, "tlow")),
              op(int64_t{173}),
              i64(off),
              op(int64_t{124})
            );
          }
        }(),
        mc,
        int64_t{126}
      );
    }()),
    "l.sym.addr"([&]() -> AlVal {
      const auto lbl = al_str(xa_air_v_op_arg1(al_head(args)));
      const auto fnm = xa_be_wasm_code_lbl_name(lbl, mc);
      return al_list(
        al_if(al_is_null(fnm), [&]() { return xa_be_wasm_addr64(lbl, int64_t{0}, acc); }, [&]() { return al_cons(al_list(al_sym("tslot"), fnm), acc); }),
        mc,
        int64_t{126}
      );
    }()),
    ("v.add"("v.sub", "v.mul", "v.div", "v.min", "v.max", "v.and", "v.or", "v.xor", "v.cmpeq", "v.cmpgt"))([&]() -> AlVal {
      const auto r = xa_be_wasm_push_vbin(ins, op, fx, mc, acc);
      return al_list(al_head(r), al_tail(r), int64_t{123});
    }()),
    "v.sqrt"([&]() -> AlVal {
      const auto r = xa_be_wasm_push_vsqrt(ins, fx, mc, acc);
      return al_list(al_head(r), al_tail(r), int64_t{123});
    }()),
    else_(xa_be_wasm_push_unary(ins, op, fx, mc, acc))
  );
  return al_cons(xa_be_wasm_conv(al_nth(int64_t{2}, res), want, al_nth(int64_t{0}, res)), al_nth(int64_t{1}, res));
}

/// Count `local.get` (32), `local.set` (33), and `local.tee` (34) occurrences per local in a resolved body.
// local
[[nodiscard]] AlVal xa_be_wasm_peep_count(auto xs, auto gc, auto sc, auto tc) {
  if (al_is_null(xs)) {
    return al_list(gc, sc, tc);
  } else if (al_is_pair(al_head(xs))) {
    return xa_be_wasm_peep_count(al_tail(xs), gc, sc, tc);
  } else if (al_head(xs) == int64_t{32}) {
    const auto r = xa_obj_wasm_pp_uleb(al_tail(xs), int64_t{0}, int64_t{1});
    const auto idx = al_head(r);
    const auto c = al_get(gc, idx);
    return xa_be_wasm_peep_count(
      al_tail(r),
      al_put(gc, idx, al_if(al_is_null(c), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(c, int64_t{1}); })),
      sc,
      tc
    );
  } else if (al_head(xs) == int64_t{33}) {
    const auto r = xa_obj_wasm_pp_uleb(al_tail(xs), int64_t{0}, int64_t{1});
    const auto idx = al_head(r);
    const auto c = al_get(sc, idx);
    return xa_be_wasm_peep_count(
      al_tail(r),
      gc,
      al_put(sc, idx, al_if(al_is_null(c), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(c, int64_t{1}); })),
      tc
    );
  } else if (al_head(xs) == int64_t{34}) {
    const auto r = xa_obj_wasm_pp_uleb(al_tail(xs), int64_t{0}, int64_t{1});
    const auto idx = al_head(r);
    const auto c = al_get(tc, idx);
    return xa_be_wasm_peep_count(
      al_tail(r),
      gc,
      sc,
      al_put(tc, idx, al_if(al_is_null(c), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(c, int64_t{1}); }))
    );
  } else {
    return xa_be_wasm_peep_count(
      al_head(xa_obj_wasm_pp_copy_imm(al_head(xs), al_tail(xs), nullptr)),
      gc,
      sc,
      tc
    );
  }
}

/// Remove adjacent `local.set L; local.get L` pairs whenever `L >= np` has exactly 1 set, 1 get, and 0 tees.
// local
[[nodiscard]] AlVal xa_be_wasm_peep_rw(auto xs, auto np, auto gc, auto sc, auto tc, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else if (al_is_pair(al_head(xs))) {
    return xa_be_wasm_peep_rw(al_tail(xs), np, gc, sc, tc, al_cons(al_head(xs), acc));
  } else if (al_head(xs) == int64_t{33}) {
    const auto r1 = xa_obj_wasm_pp_uleb(al_tail(xs), int64_t{0}, int64_t{1});
    const auto idx = al_head(r1);
    const auto rest = al_tail(r1);
    const auto sk = xa_obj_wasm_pp_skip_dbg(rest, acc);
    const auto rest2 = al_head(sk);
    if ((idx >= np) &&
      al_equal(al_get(sc, idx), int64_t{1}) &&
      al_equal(al_get(gc, idx), int64_t{1}) &&
      al_is_null(al_get(tc, idx)) &&
      al_is_pair(rest2) &&
      (!al_is_pair(al_head(rest2))) &&
      (al_head(rest2) == int64_t{32})) {
      const auto r2 = xa_obj_wasm_pp_uleb(al_tail(rest2), int64_t{0}, int64_t{1});
      if (al_head(r2) == idx) {
        return xa_be_wasm_peep_rw(al_tail(r2), np, gc, sc, tc, al_tail(sk));
      } else {
        const auto cp = xa_obj_wasm_pp_copy_imm(int64_t{33}, al_tail(xs), al_cons(int64_t{33}, acc));
        return xa_be_wasm_peep_rw(al_head(cp), np, gc, sc, tc, al_tail(cp));
      }
    } else {
      const auto cp = xa_obj_wasm_pp_copy_imm(int64_t{33}, al_tail(xs), al_cons(int64_t{33}, acc));
      return xa_be_wasm_peep_rw(al_head(cp), np, gc, sc, tc, al_tail(cp));
    }
  } else {
    const auto cp = xa_obj_wasm_pp_copy_imm(al_head(xs), al_tail(xs), al_cons(al_head(xs), acc));
    return xa_be_wasm_peep_rw(al_head(cp), np, gc, sc, tc, al_tail(cp));
  }
}

/// Run the single-use adjacent `local.set L; local.get L` elimination peephole on a resolved forward Wasm body.
[[nodiscard]] AlVal xa_be_wasm_peep_setget(auto body, auto np) {
  const auto cnt = xa_be_wasm_peep_count(body, AlMap{}, AlMap{}, AlMap{});
  return xa_be_wasm_peep_rw(
    body,
    np,
    al_nth(int64_t{0}, cnt),
    al_nth(int64_t{1}, cnt),
    al_nth(int64_t{2}, cnt),
    nullptr
  );
}

/// Wave 2 outlined compact helper stub specs (registered at low indices < 128 for 2-byte calls).
[[nodiscard]] AlVal xa_be_wasm_diet_stub_specs() {
  return al_list(
    al_list("__wasm_pro_nat", al_list("i32"), nullptr, al_list(int64_t{127}), nullptr),
    al_list("__wasm_pro_nat_ng", al_list("i32"), nullptr, al_list(int64_t{127}), nullptr),
    al_list(
      "__wasm_ld32",
      al_list("i64"),
      al_list("i64"),
      al_list(int64_t{126}),
      al_list(int64_t{126})
    ),
    al_list(
      "__wasm_ld32_o",
      al_list("i64", "i64"),
      al_list("i64"),
      al_list(int64_t{126}, int64_t{126}),
      al_list(int64_t{126})
    ),
    al_list(
      "__wasm_st32",
      al_list("i64", "i64"),
      nullptr,
      al_list(int64_t{126}, int64_t{126}),
      nullptr
    ),
    al_list(
      "__wasm_st32_o",
      al_list("i64", "i64", "i64"),
      nullptr,
      al_list(int64_t{126}, int64_t{126}, int64_t{126}),
      nullptr
    ),
    al_list(
      "__wasm_ld64_x8",
      al_list("i64", "i64", "i64"),
      al_list("i64"),
      al_list(int64_t{126}, int64_t{126}, int64_t{126}),
      al_list(int64_t{126})
    ),
    al_list(
      "__wasm_st64_x8",
      al_list("i64", "i64", "i64", "i64"),
      nullptr,
      al_list(int64_t{126}, int64_t{126}, int64_t{126}, int64_t{126}),
      nullptr
    ),
    al_list(
      "__wasm_ld32_x4",
      al_list("i64", "i64", "i64"),
      al_list("i64"),
      al_list(int64_t{126}, int64_t{126}, int64_t{126}),
      al_list(int64_t{126})
    ),
    al_list(
      "__wasm_st32_x4",
      al_list("i64", "i64", "i64", "i64"),
      nullptr,
      al_list(int64_t{126}, int64_t{126}, int64_t{126}, int64_t{126}),
      nullptr
    ),
    al_list(
      "__wasm_sdiv",
      al_list("i64", "i64"),
      al_list("i64"),
      al_list(int64_t{126}, int64_t{126}),
      al_list(int64_t{126})
    ),
    al_list(
      "__wasm_udiv",
      al_list("i64", "i64"),
      al_list("i64"),
      al_list(int64_t{126}, int64_t{126}),
      al_list(int64_t{126})
    ),
    al_list(
      "__wasm_srem",
      al_list("i64", "i64"),
      al_list("i64"),
      al_list(int64_t{126}, int64_t{126}),
      al_list(int64_t{126})
    ),
    al_list(
      "__wasm_urem",
      al_list("i64", "i64"),
      al_list("i64"),
      al_list(int64_t{126}, int64_t{126}),
      al_list(int64_t{126})
    ),
    al_list(
      "__wasm_f64_to_i64",
      al_list("f64"),
      al_list("i64"),
      al_list(int64_t{124}),
      al_list(int64_t{126})
    ),
    al_list(
      "__wasm_memcpy",
      al_list("i64", "i64", "i64"),
      nullptr,
      al_list(int64_t{126}, int64_t{126}, int64_t{126}),
      nullptr
    ),
    al_list(
      "__wasm_memset",
      al_list("i64", "i32", "i64"),
      nullptr,
      al_list(int64_t{126}, int64_t{127}, int64_t{126}),
      nullptr
    ),
    al_list(
      "__wasm_chk32",
      al_list("i64"),
      al_list("i32"),
      al_list(int64_t{126}),
      al_list(int64_t{127})
    ),
    al_list(
      "__wasm_chk32_off",
      al_list("i64", "i64"),
      al_list("i32"),
      al_list(int64_t{126}, int64_t{126}),
      al_list(int64_t{127})
    ),
    al_list(
      "rt_wasm_qs_unpack",
      al_list("i32", "i32", "i32", "i32", "i32", "i32"),
      nullptr,
      al_list(
        int64_t{127},
        int64_t{127},
        int64_t{127},
        int64_t{127},
        int64_t{127},
        int64_t{127}
      ),
      nullptr
    )
  );
}

/// Body of `__wasm_pro_nat` / `__wasm_pro_nat_ng`: 1-arg shadow-frame prologue for framed `N=0, alloca=0` functions.
// local
[[nodiscard]] AlVal xa_be_wasm_pro_nat_body(auto ng, auto mc) {
  const auto lim = al_if(al_truthy(ng), [&]() { return xa_be_wasm_shadow_lo(); }, [&]() { return xa_be_wasm_shadow_soft(); });
  const auto err = ((al_truthy(ng) || al_is_null(xa_be_wasm_fn_info("rt_sb_stack_err", mc))) ? "rt_wasm_stack_trap" : "rt_sb_stack_err");
  return al_list(
    al_list(int64_t{126}, int64_t{127}),
    xa_be_wasm_asm(
      nullptr,
      gget(xa_be_wasm_g_ssp()),
      lget(int64_t{0}),
      op(int64_t{173}),
      op(int64_t{125}),
      ltee(int64_t{1}),
      i64(lim),
      op(int64_t{83}),
      trap_if(err, mc),
      gget(xa_be_wasm_g_ssp()),
      op(int64_t{167}),
      i32(int64_t{16}),
      op(int64_t{107}),
      ltee(int64_t{2}),
      gget(xa_be_wasm_g_fp()),
      mem(int64_t{55}, int64_t{3}, int64_t{8}),
      lget(int64_t{2}),
      i64(int64_t{0}),
      mem(int64_t{55}, int64_t{3}, int64_t{0}),
      lget(int64_t{2}),
      i32(int64_t{8}),
      op(int64_t{106}),
      op(int64_t{173}),
      gset(xa_be_wasm_g_fp()),
      lget(int64_t{1}),
      gset(xa_be_wasm_g_ssp())
    )
  );
}

/// Bodies of Wave 2 outlined compact helper stubs (`pro_nat`, `ld32`/`st32`, `x8`/`x4`, `div`/`rem`, `f64_to_i64`, `memcpy`/`memset`).
[[nodiscard]] AlVal xa_be_wasm_diet_stub_body(auto nm, auto mc) {
  return xa_be_wasm_str_case(
    nm,
    "rt_wasm_qs_unpack"(xa_be_wasm_qs_unpack_body()),
    "__wasm_pro_nat"(xa_be_wasm_pro_nat_body(nullptr, mc)),
    "__wasm_pro_nat_ng"(xa_be_wasm_pro_nat_body(true, mc)),
    "__wasm_ld32"(al_list(
      nullptr,
      xa_be_wasm_asm(
        nullptr,
        lget(int64_t{0}),
        call_fn("__wasm_chk4", mc),
        mem(int64_t{52}, int64_t{2}, int64_t{0})
      )
    )),
    "__wasm_ld32_o"(al_list(
      nullptr,
      xa_be_wasm_asm(
        nullptr,
        lget(int64_t{0}),
        lget(int64_t{1}),
        op(int64_t{124}),
        call_fn("__wasm_chk4", mc),
        mem(int64_t{52}, int64_t{2}, int64_t{0})
      )
    )),
    "__wasm_st32"(al_list(
      nullptr,
      xa_be_wasm_asm(
        nullptr,
        lget(int64_t{0}),
        call_fn("__wasm_chk4", mc),
        lget(int64_t{1}),
        mem(int64_t{62}, int64_t{2}, int64_t{0})
      )
    )),
    "__wasm_st32_o"(al_list(
      nullptr,
      xa_be_wasm_asm(
        nullptr,
        lget(int64_t{0}),
        lget(int64_t{1}),
        op(int64_t{124}),
        call_fn("__wasm_chk4", mc),
        lget(int64_t{2}),
        mem(int64_t{62}, int64_t{2}, int64_t{0})
      )
    )),
    "__wasm_ld64_x8"(al_list(
      nullptr,
      xa_be_wasm_asm(
        nullptr,
        lget(int64_t{0}),
        lget(int64_t{1}),
        i64(int64_t{3}),
        op(int64_t{134}),
        op(int64_t{124}),
        lget(int64_t{2}),
        op(int64_t{124}),
        rcall(xa_be_wasm_fidx("__wasm_ld64", mc), mc)
      )
    )),
    "__wasm_st64_x8"(al_list(
      nullptr,
      xa_be_wasm_asm(
        nullptr,
        lget(int64_t{0}),
        lget(int64_t{1}),
        i64(int64_t{3}),
        op(int64_t{134}),
        op(int64_t{124}),
        lget(int64_t{2}),
        op(int64_t{124}),
        lget(int64_t{3}),
        rcall(xa_be_wasm_fidx("__wasm_st64", mc), mc)
      )
    )),
    "__wasm_ld32_x4"(al_list(
      nullptr,
      xa_be_wasm_asm(
        nullptr,
        lget(int64_t{0}),
        lget(int64_t{1}),
        i64(int64_t{2}),
        op(int64_t{134}),
        op(int64_t{124}),
        lget(int64_t{2}),
        op(int64_t{124}),
        rcall(xa_be_wasm_fidx("__wasm_ld32", mc), mc)
      )
    )),
    "__wasm_st32_x4"(al_list(
      nullptr,
      xa_be_wasm_asm(
        nullptr,
        lget(int64_t{0}),
        lget(int64_t{1}),
        i64(int64_t{2}),
        op(int64_t{134}),
        op(int64_t{124}),
        lget(int64_t{2}),
        op(int64_t{124}),
        lget(int64_t{3}),
        rcall(xa_be_wasm_fidx("__wasm_st32", mc), mc)
      )
    )),
    "__wasm_udiv"(al_list(
      nullptr,
      xa_be_wasm_asm(
        nullptr,
        lget(int64_t{1}),
        op(int64_t{80}),
        trap_if("rt_div_zero", mc),
        lget(int64_t{0}),
        lget(int64_t{1}),
        op(int64_t{128})
      )
    )),
    "__wasm_urem"(al_list(
      nullptr,
      xa_be_wasm_asm(
        nullptr,
        lget(int64_t{1}),
        op(int64_t{80}),
        trap_if("rt_div_zero", mc),
        lget(int64_t{0}),
        lget(int64_t{1}),
        op(int64_t{130})
      )
    )),
    "__wasm_sdiv"(al_list(
      nullptr,
      xa_be_wasm_asm(
        nullptr,
        lget(int64_t{1}),
        op(int64_t{80}),
        trap_if("rt_div_zero", mc),
        lget(int64_t{1}),
        i64(int64_t{-1}),
        op(int64_t{81}),
        if_(int64_t{126}),
        i64(int64_t{0}),
        lget(int64_t{0}),
        op(int64_t{125}),
        else_(),
        lget(int64_t{0}),
        lget(int64_t{1}),
        op(int64_t{127}),
        end()
      )
    )),
    "__wasm_srem"(al_list(
      nullptr,
      xa_be_wasm_asm(
        nullptr,
        lget(int64_t{1}),
        op(int64_t{80}),
        trap_if("rt_div_zero", mc),
        lget(int64_t{1}),
        i64(int64_t{-1}),
        op(int64_t{81}),
        if_(int64_t{126}),
        i64(int64_t{0}),
        else_(),
        lget(int64_t{0}),
        lget(int64_t{1}),
        op(int64_t{129}),
        end()
      )
    )),
    "__wasm_f64_to_i64"(al_list(
      nullptr,
      xa_be_wasm_asm(
        nullptr,
        lget(int64_t{0}),
        lget(int64_t{0}),
        op(int64_t{97}),
        lget(int64_t{0}),
        f64b(int64_t{-4332462841530417152LL}),
        op(int64_t{102}),
        op(int64_t{113}),
        lget(int64_t{0}),
        f64b(int64_t{4890909195324358656LL}),
        op(int64_t{99}),
        op(int64_t{113}),
        if_(int64_t{126}),
        lget(int64_t{0}),
        op(int64_t{176}),
        else_(),
        i64(int64_t{-9223372036854775807LL-1}),
        end()
      )
    )),
    "__wasm_memcpy"(al_list(
      al_list(int64_t{127}, int64_t{127}),
      xa_be_wasm_asm(
        nullptr,
        lget(int64_t{2}),
        i64(int64_t{0}),
        op(int64_t{85}),
        if_(int64_t{64}),
        lget(int64_t{2}),
        gget(xa_be_wasm_g_memlim()),
        op(int64_t{86}),
        trap_if("rt_wasm_oob_trap", mc),
        lget(int64_t{0}),
        call_fn("__wasm_chk1", mc),
        lset(int64_t{3}),
        lget(int64_t{0}),
        i64(int64_t{4096}),
        op(int64_t{125}),
        lget(int64_t{2}),
        op(int64_t{124}),
        gget(xa_be_wasm_g_memlim()),
        op(int64_t{86}),
        trap_if("rt_wasm_oob_trap", mc),
        lget(int64_t{1}),
        call_fn("__wasm_chk1", mc),
        lset(int64_t{4}),
        lget(int64_t{1}),
        i64(int64_t{4096}),
        op(int64_t{125}),
        lget(int64_t{2}),
        op(int64_t{124}),
        gget(xa_be_wasm_g_memlim()),
        op(int64_t{86}),
        trap_if("rt_wasm_oob_trap", mc),
        lget(int64_t{3}),
        lget(int64_t{4}),
        lget(int64_t{2}),
        op(int64_t{167}),
        mcopy(),
        end()
      )
    )),
    "__wasm_memset"(al_list(
      al_list(int64_t{127}),
      xa_be_wasm_asm(
        nullptr,
        lget(int64_t{2}),
        i64(int64_t{0}),
        op(int64_t{85}),
        if_(int64_t{64}),
        lget(int64_t{2}),
        gget(xa_be_wasm_g_memlim()),
        op(int64_t{86}),
        trap_if("rt_wasm_oob_trap", mc),
        lget(int64_t{0}),
        call_fn("__wasm_chk1", mc),
        lset(int64_t{3}),
        lget(int64_t{0}),
        i64(int64_t{4096}),
        op(int64_t{125}),
        lget(int64_t{2}),
        op(int64_t{124}),
        gget(xa_be_wasm_g_memlim()),
        op(int64_t{86}),
        trap_if("rt_wasm_oob_trap", mc),
        lget(int64_t{3}),
        lget(int64_t{1}),
        lget(int64_t{2}),
        op(int64_t{167}),
        mfill(),
        end()
      )
    )),
    "__wasm_chk32"(al_list(
      nullptr,
      xa_be_wasm_asm(
        nullptr,
        lget(int64_t{0}),
        i64(int64_t{4096}),
        op(int64_t{125}),
        gget(xa_be_wasm_g_lim(int64_t{16})),
        i64(int64_t{16}),
        op(int64_t{125}),
        op(int64_t{86}),
        trap_if("rt_wasm_oob_trap", mc),
        lget(int64_t{0}),
        op(int64_t{167})
      )
    )),
    "__wasm_chk32_off"(al_list(
      nullptr,
      xa_be_wasm_asm(
        nullptr,
        lget(int64_t{0}),
        lget(int64_t{1}),
        op(int64_t{125}),
        gget(xa_be_wasm_g_lim(int64_t{16})),
        i64(int64_t{16}),
        op(int64_t{125}),
        op(int64_t{86}),
        trap_if("rt_wasm_oob_trap", mc),
        lget(int64_t{0}),
        op(int64_t{167})
      )
    )),
    else_(al_error(al_cat("xa-be-wasm: no stub body for ", nm)))
  );
}

/// Normalize a division/remainder operand on the Wasm stack to the signed or unsigned width of `dt`.
[[nodiscard]] AlVal xa_be_wasm_divrem_norm(auto unsigned_, auto dt, auto zm, auto acc) {
  if (al_truthy(unsigned_) && al_truthy(zm)) {
    if (zm == int64_t{4294967295LL}) {
      return al_cons(int64_t{173}, al_cons(int64_t{167}, acc));
    } else {
      return al_cons(int64_t{131}, xa_obj_wasm_i64_const(zm, acc));
    }
  } else if ((!al_truthy(unsigned_)) && al_truthy(zm)) {
    return xa_be_wasm_wrap(dt, acc);
  } else {
    return acc;
  }
}

/// Compact division/remainder lowering: inline constant non-zero divisors (3B), else call 2-byte outlined stub.
[[nodiscard]] AlVal xa_be_wasm_divrem_diet(auto ins, auto kind, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto d = al_head(xa_air_inst_dsts(ins));
  const auto dt = xa_be_wasm_tyname(xa_air_v_dst_type(d));
  const auto zm = xa_be_wasm_zmask(dt);
  const auto unsigned_ = (al_equal(kind, "udiv") || al_equal(kind, "urem"));
  const auto bop = al_nth(int64_t{1}, args);
  const auto imm_k0 = al_if(al_eq(xa_air_v_op_tag(bop), al_sym("imm-i")), [&]() { return xa_air_v_op_arg1(bop); }, [&]() { return nullptr; });
  const auto imm_k = [&]() -> AlVal {
    if (!al_is_int(imm_k0)) {
      return nullptr;
    } else if (al_truthy(unsigned_) && al_truthy(zm)) {
      return al_mod(imm_k0, (zm + int64_t{1}));
    } else if (al_truthy(unsigned_)) {
      return al_mod(imm_k0, al_big_int("18446744073709551616"));
    } else {
      return xa_be_wasm_pconst_wrap(imm_k0, dt);
    }
  }();
  const auto safe_imm = al_and(
    al_is_int(imm_k),
    [&]() -> AlVal {
      return al_and(
        (!(imm_k == int64_t{0})),
        [&]() -> AlVal {
          return al_or(unsigned_, [&]() -> AlVal { return (!(imm_k == int64_t{-1})); });
        }
      );
    }
  );
  const auto stub_nm = al_cat("__wasm_", kind);
  const auto stub_info = xa_be_wasm_fn_info(stub_nm, mc);
  const auto r0 = xa_be_wasm_op(al_nth(int64_t{0}, args), int64_t{126}, nullptr, fx, mc, acc);
  const auto a0 = xa_be_wasm_divrem_norm(unsigned_, dt, zm, al_head(r0));
  if (al_truthy(safe_imm)) {
    const auto opc = xa_be_wasm_str_case(
      kind,
      "sdiv"(int64_t{127}),
      "udiv"(int64_t{128}),
      "srem"(int64_t{129}),
      else_(int64_t{130})
    );
    return al_cons(xa_be_wasm_set(
      xa_air_v_dst_name(d),
      int64_t{126},
      fx,
      xa_be_wasm_wrap(dt, al_cons(opc, xa_obj_wasm_i64_const(imm_k, a0)))
    ), al_tail(r0));
  } else if (!al_is_null(stub_info)) {
    const auto r1 = xa_be_wasm_op(bop, int64_t{126}, nullptr, fx, al_tail(r0), a0);
    const auto a1 = xa_be_wasm_divrem_norm(unsigned_, dt, zm, al_head(r1));
    return al_cons(xa_be_wasm_set(
      xa_air_v_dst_name(d),
      int64_t{126},
      fx,
      xa_be_wasm_wrap(dt, xa_obj_wasm_call(al_nth(int64_t{0}, stub_info), a1))
    ), al_tail(r1));
  } else {
    return xa_be_wasm_divrem_fallback(ins, kind, fx, mc, acc);
  }
}

/// Compact `l.loadx` lowering using outlined `__wasm_ld64_x8` / `__wasm_ld32_x4` when scale matches 8 / 4.
[[nodiscard]] AlVal xa_be_wasm_emit_loadx_diet(auto ins, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto ty = xa_be_wasm_imm_type(args);
  const auto rest = al_if(al_is_null(ty), [&]() { return args; }, [&]() { return al_tail(args); });
  const auto d = al_head(xa_air_inst_dsts(ins));
  const auto mty = al_if(al_is_null(ty), [&]() { return xa_be_wasm_tyname(xa_air_v_dst_type(d)); }, [&]() { return ty; });
  const auto scale = al_nth(int64_t{2}, rest);
  const auto off = al_if((xa_list_len(rest) >= int64_t{4}), [&]() { return al_nth(int64_t{3}, rest); }, [&]() { return al_list(al_sym("imm-i"), int64_t{0}); });
  const auto sk = al_if(al_eq(xa_air_v_op_tag(scale), al_sym("imm-i")), [&]() { return xa_air_v_op_arg1(scale); }, [&]() { return int64_t{0}; });
  const auto x8_info = [&]() -> AlVal {
    if ((sk == int64_t{8}) &&
      (xa_be_wasm_mem_vt(mty) == int64_t{126}) &&
      (xa_be_wasm_mem_width(mty) == int64_t{8})) {
      return xa_be_wasm_fn_info("__wasm_ld64_x8", mc);
    } else {
      return nullptr;
    }
  }();
  const auto x4_info = al_if(((sk == int64_t{4}) && al_equal(mty, "i32")), [&]() { return xa_be_wasm_fn_info("__wasm_ld32_x4", mc); }, [&]() { return nullptr; });
  const auto stub = al_if((!al_is_null(x8_info)), [&]() { return x8_info; }, [&]() { return x4_info; });
  if (!al_is_null(stub)) {
    const auto r0 = xa_be_wasm_op(al_nth(int64_t{0}, rest), int64_t{126}, nullptr, fx, mc, acc);
    const auto r1 = xa_be_wasm_op(
      al_nth(int64_t{1}, rest),
      int64_t{126},
      nullptr,
      fx,
      al_tail(r0),
      al_head(r0)
    );
    const auto r2 = xa_be_wasm_op(off, int64_t{126}, nullptr, fx, al_tail(r1), al_head(r1));
    return al_cons(xa_be_wasm_set(
      xa_air_v_dst_name(d),
      int64_t{126},
      fx,
      xa_obj_wasm_call(al_nth(int64_t{0}, stub), al_head(r2))
    ), al_tail(r2));
  } else {
    const auto chk_p = (!(al_is_null(xa_be_wasm_fn_info("__wasm_chk8", mc))));
    if (al_truthy(chk_p)) {
      const auto r = xa_be_wasm_addrx(
        al_nth(int64_t{0}, rest),
        al_nth(int64_t{1}, rest),
        scale,
        off,
        xa_be_wasm_mem_width(mty),
        fx,
        mc,
        acc
      );
      return al_cons(xa_be_wasm_set(
        xa_air_v_dst_name(d),
        xa_be_wasm_mem_vt(mty),
        fx,
        xa_be_wasm_load_ty(mty, al_head(r))
      ), al_tail(r));
    } else {
      const auto r = xa_be_wasm_addrx_b(
        al_nth(int64_t{0}, rest),
        al_nth(int64_t{1}, rest),
        scale,
        off,
        xa_be_wasm_mem_width(mty),
        fx,
        mc,
        acc
      );
      return al_cons(xa_be_wasm_set(
        xa_air_v_dst_name(d),
        xa_be_wasm_mem_vt(mty),
        fx,
        xa_be_wasm_load_ty_o(mty, xa_be_wasm_moff(off), al_head(r))
      ), al_tail(r));
    }
  }
}

/// Lower l.fcmp (pred a b) producing b1, directly on the stack for simple IEEE predicates and `ord x x`.
[[nodiscard]] AlVal xa_be_wasm_fcmp_diet(auto ins, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto has_pred = (al_is_pair(args) && al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-sym")));
  const auto p0 = al_if(al_truthy(has_pred), [&]() { return al_string_downcase(xa_air_v_op_arg1(al_head(args))); }, [&]() { return "eq"; });
  const auto pred = xa_be_wasm_str_case(
    p0,
    "=="("eq"),
    "!="("une"),
    "<"("olt"),
    "<="("ole"),
    ">"("ogt"),
    ">="("oge"),
    else_(p0)
  );
  const auto rem = al_if(al_truthy(has_pred), [&]() { return al_tail(args); }, [&]() { return args; });
  const auto f32p = (al_equal(xa_be_wasm_opty(al_nth(int64_t{0}, rem), fx), "f32") ||
    al_equal(xa_be_wasm_opty(al_nth(int64_t{1}, rem), fx), "f32"));
  const auto vt = (al_truthy(f32p) ? int64_t{125} : int64_t{124});
  const auto o = (al_truthy(f32p) ? int64_t{-6} : int64_t{0});
  const auto dn = xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins)));
  if (al_equal(pred, "eq") ||
    al_equal(pred, "oeq") ||
    al_equal(pred, "ne") ||
    al_equal(pred, "une") ||
    al_equal(pred, "lt") ||
    al_equal(pred, "olt") ||
    al_equal(pred, "gt") ||
    al_equal(pred, "ogt") ||
    al_equal(pred, "le") ||
    al_equal(pred, "ole") ||
    al_equal(pred, "ge") ||
    al_equal(pred, "oge") ||
    al_equal(pred, "ult") ||
    al_equal(pred, "ule") ||
    al_equal(pred, "ugt") ||
    al_equal(pred, "uge")) {
    const auto r = xa_be_wasm_op2(rem, vt, fx, mc, acc);
    const auto a2 = xa_be_wasm_str_case(
      pred,
      "eq"("oeq")(al_cons((int64_t{97} + o), al_head(r))),
      "ne"("une")(al_cons((int64_t{98} + o), al_head(r))),
      "lt"("olt")(al_cons((int64_t{99} + o), al_head(r))),
      "gt"("ogt")(al_cons((int64_t{100} + o), al_head(r))),
      "le"("ole")(al_cons((int64_t{101} + o), al_head(r))),
      "ge"("oge")(al_cons((int64_t{102} + o), al_head(r))),
      "ult"(al_cons(int64_t{69}, al_cons((int64_t{102} + o), al_head(r)))),
      "ule"(al_cons(int64_t{69}, al_cons((int64_t{100} + o), al_head(r)))),
      "ugt"(al_cons(int64_t{69}, al_cons((int64_t{101} + o), al_head(r)))),
      else_(al_cons(int64_t{69}, al_cons((int64_t{99} + o), al_head(r))))
    );
    return al_cons(xa_be_wasm_set(dn, int64_t{127}, fx, a2), al_tail(r));
  } else if ((al_equal(pred, "ord") || al_equal(pred, "uno")) &&
    al_equal(al_nth(int64_t{0}, rem), al_nth(int64_t{1}, rem))) {
    const auto tf = al_if(al_truthy(f32p), [&]() { return al_get(fx, "tg"); }, [&]() { return al_get(fx, "tf"); });
    const auto r0 = xa_be_wasm_op(al_nth(int64_t{0}, rem), vt, nullptr, fx, mc, acc);
    const auto a1 = xa_be_wasm_asm(
      al_head(r0),
      ltee(tf),
      lget(tf),
      cons(((al_equal(pred, "ord") ? int64_t{97} : int64_t{98}) + o))
    );
    return al_cons(xa_be_wasm_set(dn, int64_t{127}, fx, a1), al_tail(r0));
  } else {
    const auto tf = al_if(al_truthy(f32p), [&]() { return al_get(fx, "tg"); }, [&]() { return al_get(fx, "tf"); });
    const auto tf2 = al_if(al_truthy(f32p), [&]() { return al_get(fx, "tg2"); }, [&]() { return al_get(fx, "tf2"); });
    const auto r0 = xa_be_wasm_op(al_nth(int64_t{0}, rem), vt, nullptr, fx, mc, acc);
    const auto a0 = xa_obj_wasm_local_set(tf, al_head(r0));
    const auto r1 = xa_be_wasm_op(al_nth(int64_t{1}, rem), vt, nullptr, fx, al_tail(r0), a0);
    const auto a1 = xa_obj_wasm_local_set(tf2, al_head(r1));
    const auto ord = xa_be_wasm_asm(
      nullptr,
      lget(tf),
      lget(tf),
      cons((int64_t{97} + o)),
      lget(tf2),
      lget(tf2),
      cons((int64_t{97} + o)),
      cons(int64_t{113})
    );
    const auto one = xa_be_wasm_asm(
      nullptr,
      lget(tf),
      lget(tf2),
      cons((int64_t{99} + o)),
      lget(tf),
      lget(tf2),
      cons((int64_t{100} + o)),
      cons(int64_t{114})
    );
    const auto a2 = xa_be_wasm_str_case(
      pred,
      "ord"(xa_be_wasm_acc_append(ord, a1)),
      "uno"(xa_be_wasm_acc_append(al_cons(int64_t{69}, ord), a1)),
      "one"(xa_be_wasm_acc_append(one, a1)),
      "ueq"(xa_be_wasm_acc_append(al_cons(int64_t{69}, one), a1)),
      else_(al_error(al_cat("unsupported on wasm32: fcmp predicate ", pred)))
    );
    return al_cons(xa_be_wasm_set(dn, int64_t{127}, fx, a2), al_tail(r1));
  }
}

/// Compact `l.storex` lowering using outlined `__wasm_st64_x8` / `__wasm_st32_x4` when scale matches 8 / 4.
[[nodiscard]] AlVal xa_be_wasm_emit_storex_diet(auto ins, auto fx, auto mc, auto acc) {
  const auto args = xa_air_inst_args(ins);
  const auto ty = xa_be_wasm_imm_type(args);
  const auto rest = al_if(al_is_null(ty), [&]() { return args; }, [&]() { return al_tail(args); });
  const auto n = xa_list_len(rest);
  const auto vop = al_nth(al_fx_sub(n, int64_t{1}), rest);
  const auto scale = al_nth(int64_t{2}, rest);
  const auto off = al_if((n >= int64_t{5}), [&]() { return al_nth(int64_t{3}, rest); }, [&]() { return al_list(al_sym("imm-i"), int64_t{0}); });
  const auto mty = al_if(al_is_null(ty), [&]() { return xa_be_wasm_opty(vop, fx); }, [&]() { return ty; });
  const auto sk = al_if(al_eq(xa_air_v_op_tag(scale), al_sym("imm-i")), [&]() { return xa_air_v_op_arg1(scale); }, [&]() { return int64_t{0}; });
  const auto x8_info = [&]() -> AlVal {
    if ((sk == int64_t{8}) &&
      (xa_be_wasm_mem_vt(mty) == int64_t{126}) &&
      (xa_be_wasm_mem_width(mty) == int64_t{8})) {
      return xa_be_wasm_fn_info("__wasm_st64_x8", mc);
    } else {
      return nullptr;
    }
  }();
  const auto x4_info = al_if(((sk == int64_t{4}) && al_equal(mty, "i32")), [&]() { return xa_be_wasm_fn_info("__wasm_st32_x4", mc); }, [&]() { return nullptr; });
  const auto stub = al_if((!al_is_null(x8_info)), [&]() { return x8_info; }, [&]() { return x4_info; });
  if (!al_is_null(stub)) {
    const auto r0 = xa_be_wasm_op(al_nth(int64_t{0}, rest), int64_t{126}, nullptr, fx, mc, acc);
    const auto r1 = xa_be_wasm_op(
      al_nth(int64_t{1}, rest),
      int64_t{126},
      nullptr,
      fx,
      al_tail(r0),
      al_head(r0)
    );
    const auto r2 = xa_be_wasm_op(off, int64_t{126}, nullptr, fx, al_tail(r1), al_head(r1));
    const auto r3 = xa_be_wasm_op(vop, int64_t{126}, nullptr, fx, al_tail(r2), al_head(r2));
    return al_cons(xa_obj_wasm_call(al_nth(int64_t{0}, stub), al_head(r3)), al_tail(r3));
  } else {
    const auto chk_p = (!(al_is_null(xa_be_wasm_fn_info("__wasm_chk8", mc))));
    if (al_truthy(chk_p)) {
      const auto r0 = xa_be_wasm_addrx(
        al_nth(int64_t{0}, rest),
        al_nth(int64_t{1}, rest),
        scale,
        off,
        xa_be_wasm_mem_width(mty),
        fx,
        mc,
        acc
      );
      const auto r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), nullptr, fx, al_tail(r0), al_head(r0));
      return al_cons(xa_be_wasm_store_ty(mty, al_head(r1)), al_tail(r1));
    } else {
      const auto r0 = xa_be_wasm_addrx_b(
        al_nth(int64_t{0}, rest),
        al_nth(int64_t{1}, rest),
        scale,
        off,
        xa_be_wasm_mem_width(mty),
        fx,
        mc,
        acc
      );
      const auto r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), nullptr, fx, al_tail(r0), al_head(r0));
      return al_cons(xa_be_wasm_store_ty_o(mty, xa_be_wasm_moff(off), al_head(r1)), al_tail(r1));
    }
  }
}

/// True when a wide vector instruction `ins` uses only ops Wasm32 SIMD128 can lower after 2x128-bit splitting.
// local
[[nodiscard]] AlVal xa_be_wasm_w256_inst_ok_p(auto ins, auto valtbl, auto mc) {
  const auto op = al_str(xa_air_inst_op(ins));
  const auto ds = xa_air_inst_dsts(ins);
  const auto d0 = al_if(al_is_pair(ds), [&]() { return al_head(ds); }, [&]() { return nullptr; });
  const auto dty = al_if(al_is_null(d0), [&]() { return nullptr; }, [&]() { return xa_air_v_dst_type(d0); });
  const auto has_w = al_or(
    xa_be_a64_v_wide_ty_p(dty),
    [&]() -> AlVal {
      return xa_be_a64_v_wide_ops_p(xa_air_inst_args(ins), valtbl);
    }
  );
  if (!al_truthy(has_w)) {
    return true;
  } else if (al_equal(op, "v.div") || al_equal(op, "v.sqrt")) {
    return al_and(
      al_is_pair(dty),
      [&]() -> AlVal {
        return xa_be_wasm_vfl_p(al_str(al_nth(int64_t{1}, dty)));
      }
    );
  } else if (al_equal(op, "v.fma")) {
    if (al_is_pair(dty) && al_truthy(xa_be_wasm_vfl_p(al_str(al_nth(int64_t{1}, dty))))) {
      return (!(al_is_null(xa_be_wasm_fn_info(
        xa_be_wasm_fma_helper(al_equal(al_str(al_nth(int64_t{1}, dty)), "f32"), nullptr),
        mc
      ))));
    } else {
      return true;
    }
  } else {
    return true;
  }
}

/// Check Wasm32 SIMD128 lowering support across instructions `i..n-1` of one block.
// local
[[nodiscard]] AlVal xa_be_wasm_w256_insts_ok_p(auto insts, auto i, auto n, auto valtbl, auto mc) {
  if (i >= n) {
    return true;
  } else if (al_truthy(xa_be_wasm_w256_inst_ok_p(xa_air_v_inst_at(insts, i), valtbl, mc))) {
    return xa_be_wasm_w256_insts_ok_p(insts, al_fx_add(i, int64_t{1}), n, valtbl, mc);
  } else {
    return nullptr;
  }
}

/// Check Wasm32 SIMD128 lowering support across all blocks `b..nb-1` before 2x128-bit legalization.
// local
[[nodiscard]] AlVal xa_be_wasm_w256_blks_ok_p(auto blks, auto b, auto nb, auto valtbl, auto mc) {
  if (b >= nb) {
    return true;
  } else {
    const auto insts = xa_air_blk_insts(xa_air_v_blk_at(blks, b));
    if (al_truthy(xa_be_wasm_w256_insts_ok_p(insts, int64_t{0}, xa_air_v_ninsts(insts), valtbl, mc))) {
      return xa_be_wasm_w256_blks_ok_p(blks, al_fx_add(b, int64_t{1}), nb, valtbl, mc);
    } else {
      return nullptr;
    }
  }
}

/// Legalize dual-width `lv-avx2` 256-bit arms into 2x128-bit Wasm32 SIMD128 loops via `xa-be-a64-neon-w256-fn`,
/// failing closed to `xa-air-opt-lv-avx2-strip-fn` on any unsupported op or malformed select.
[[nodiscard]] AlVal xa_be_wasm_w256_fn(auto fn, auto mc) {
  if (!al_truthy(xa_air_opt_lv_avx2_p(fn))) {
    return fn;
  } else {
    const auto blks = xa_air_fn_blocks(fn);
    if (al_truthy(xa_be_wasm_w256_blks_ok_p(
      blks,
      int64_t{0},
      xa_air_v_nblks(blks),
      xa_air_fn_valtbl(fn),
      mc
    ))) {
      return xa_be_a64_neon_w256_fn(fn);
    } else {
      return xa_air_opt_lv_avx2_strip_fn(fn);
    }
  }
}

/// True when operand `op` has an i64-backed Wasm representation suitable for offset+16 matching.
// local
[[nodiscard]] AlVal xa_be_wasm_vpair_i64_op_p(auto op, auto lvt) {
  const auto tg = xa_air_v_op_tag(op);
  return al_or(
    al_eq(tg, al_sym("imm-i")),
    [&]() -> AlVal {
      return al_and(
        al_eq(tg, al_sym("var")),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto v = al_get(lvt, xa_air_v_op_arg1(op));
            return (al_is_null(v) || (v == int64_t{126}));
          }();
        }
      );
    }
  );
}

/// Collect same-block `v = l.add off0 (imm-i 16)` definitions of i64 type into `m` (`v -> off0`).
// local
[[nodiscard]] AlVal xa_be_wasm_vpair_blk_add16(auto insts, auto i, auto n, auto lvt, auto m) {
  if (i >= n) {
    return m;
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto ds = xa_air_inst_dsts(ins);
    const auto args = xa_air_inst_args(ins);
    const auto m1 = [&]() -> AlVal {
      if (al_equal(op, "l.add") &&
        al_is_pair(ds) &&
        al_is_null(al_tail(ds)) &&
        al_equal(xa_be_wasm_tyname(xa_air_v_dst_type(al_head(ds))), "i64") &&
        al_is_pair(args) &&
        al_is_pair(al_tail(args))) {
        const auto a0 = al_nth(int64_t{0}, args);
        const auto a1 = al_nth(int64_t{1}, args);
        const auto dn = xa_air_v_dst_name(al_head(ds));
        if (al_eq(xa_air_v_op_tag(a1), al_sym("imm-i")) &&
          (xa_air_v_op_arg1(a1) == int64_t{16}) &&
          al_truthy(xa_be_wasm_vpair_i64_op_p(a0, lvt))) {
          return al_put(m, dn, a0);
        } else if (al_eq(xa_air_v_op_tag(a0), al_sym("imm-i")) &&
          (xa_air_v_op_arg1(a0) == int64_t{16}) &&
          al_truthy(xa_be_wasm_vpair_i64_op_p(a1, lvt))) {
          return al_put(m, dn, a1);
        } else {
          return m;
        }
      } else {
        return m;
      }
    }();
    return xa_be_wasm_vpair_blk_add16(insts, al_fx_add(i, int64_t{1}), n, lvt, m1);
  }
}

/// True when offset `off1` equals `off0 + 16` via immediate arithmetic or a same-block `add16` definition.
// local
[[nodiscard]] AlVal xa_be_wasm_vpair_off16_p(auto off0, auto off1, auto add16) {
  if (al_eq(xa_air_v_op_tag(off0), al_sym("imm-i")) &&
    al_eq(xa_air_v_op_tag(off1), al_sym("imm-i"))) {
    const auto k0 = xa_air_v_op_arg1(off0);
    const auto k1 = xa_air_v_op_arg1(off1);
    return ((k0 >= int64_t{-9223372036854775807LL-1}) &&
      (k0 <= int64_t{9223372036854775791LL}) &&
      (k1 == (k0 + int64_t{16})));
  } else if (al_eq(xa_air_v_op_tag(off1), al_sym("var"))) {
    const auto src = al_get(add16, xa_air_v_op_arg1(off1));
    return ((!al_is_null(src)) && al_equal(src, off0));
  } else {
    return nullptr;
  }
}

/// True when consecutive instructions `ins0` and `ins1` form a fusible 2x128-bit `v.load` or `v.store` pair.
// local
[[nodiscard]] AlVal xa_be_wasm_vpair_match_p(auto ins0, auto ins1, auto add16, auto valtbl) {
  const auto op0 = al_str(xa_air_inst_op(ins0));
  const auto op1 = al_str(xa_air_inst_op(ins1));
  const auto a0 = xa_air_inst_args(ins0);
  const auto a1 = xa_air_inst_args(ins1);
  if (al_equal(op0, "v.load") && al_equal(op1, "v.load")) {
    const auto d0 = al_head(xa_air_inst_dsts(ins0));
    const auto d1 = al_head(xa_air_inst_dsts(ins1));
    return al_and(
      al_equal(al_nth(int64_t{1}, a0), al_nth(int64_t{1}, a1)),
      [&]() -> AlVal {
        return al_and(
          xa_be_wasm_vpair_off16_p(al_nth(int64_t{2}, a0), al_nth(int64_t{2}, a1), add16),
          [&]() -> AlVal {
            return al_and(
              xa_be_wasm_v128_ty_p(xa_air_v_dst_type(d0)),
              [&]() -> AlVal {
                return al_and(
                  xa_be_wasm_v128_ty_p(xa_air_v_dst_type(d1)),
                  [&]() -> AlVal {
                    return (!(al_equal(xa_air_v_dst_name(d0), xa_air_v_dst_name(d1))));
                  }
                );
              }
            );
          }
        );
      }
    );
  } else if (al_equal(op0, "v.store") && al_equal(op1, "v.store")) {
    return al_and(
      al_equal(al_nth(int64_t{1}, a0), al_nth(int64_t{1}, a1)),
      [&]() -> AlVal {
        return al_and(
          xa_be_wasm_vpair_off16_p(al_nth(int64_t{2}, a0), al_nth(int64_t{2}, a1), add16),
          [&]() -> AlVal {
            return al_and(
              xa_be_wasm_v128_ty_p(xa_air_v_op_type(al_nth(int64_t{3}, a0), valtbl)),
              [&]() -> AlVal {
                return xa_be_wasm_v128_ty_p(xa_air_v_op_type(al_nth(int64_t{3}, a1), valtbl));
              }
            );
          }
        );
      }
    );
  } else {
    return nullptr;
  }
}

/// Greedily match adjacent 2x128-bit load/store pairs in block `bi`, recording pair positions and fused `add16` uses.
// local
[[nodiscard]] AlVal xa_be_wasm_vpair_scan_insts(auto insts, auto i, auto n, auto bi, auto add16, auto valtbl, auto ppos, auto fused) {
  if (i >= n) {
    return al_cons(ppos, fused);
  } else if ((al_fx_add(i, int64_t{1}) < n) &&
    al_truthy(xa_be_wasm_vpair_match_p(
      xa_air_v_inst_at(insts, i),
      xa_air_v_inst_at(insts, al_fx_add(i, int64_t{1})),
      add16,
      valtbl
    ))) {
    const auto off1 = al_nth(int64_t{2}, xa_air_inst_args(xa_air_v_inst_at(insts, al_fx_add(i, int64_t{1}))));
    const auto v1 = al_if(al_eq(xa_air_v_op_tag(off1), al_sym("var")), [&]() { return xa_air_v_op_arg1(off1); }, [&]() { return nullptr; });
    const auto fused1 = [&]() -> AlVal {
      if ((!al_is_null(v1)) && (!(al_is_null(al_get(add16, v1))))) {
        const auto c = al_get(fused, v1);
        return al_put(fused, v1, al_if(al_is_null(c), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(c, int64_t{1}); }));
      } else {
        return fused;
      }
    }();
    return xa_be_wasm_vpair_scan_insts(
      insts,
      al_fx_add(i, int64_t{2}),
      n,
      bi,
      add16,
      valtbl,
      al_put(ppos, al_fx_add(al_fx_mul(bi, int64_t{4294967296LL}), i), true),
      fused1
    );
  } else {
    return xa_be_wasm_vpair_scan_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      bi,
      add16,
      valtbl,
      ppos,
      fused
    );
  }
}

/// Scan all blocks `bi..nb-1` for paired 2x128-bit accesses, accumulating `(ppos . fused)`.
// local
[[nodiscard]] AlVal xa_be_wasm_vpair_scan_blks(auto blks, auto bi, auto nb, auto lvt, auto valtbl, auto ppos, auto fused) {
  if (bi >= nb) {
    return al_cons(ppos, fused);
  } else {
    const auto insts = xa_air_blk_insts(xa_air_v_blk_at(blks, bi));
    const auto n = xa_air_v_ninsts(insts);
    const auto add16 = xa_be_wasm_vpair_blk_add16(insts, int64_t{0}, n, lvt, AlMap{});
    const auto r = xa_be_wasm_vpair_scan_insts(insts, int64_t{0}, n, bi, add16, valtbl, ppos, fused);
    return xa_be_wasm_vpair_scan_blks(
      blks,
      al_fx_add(bi, int64_t{1}),
      nb,
      lvt,
      valtbl,
      al_head(r),
      al_tail(r)
    );
  }
}

/// Select `add16` variables whose every use across the function was absorbed into paired `offset=16` accesses.
// local
[[nodiscard]] AlVal xa_be_wasm_vpair_dead(auto ks, auto fused, auto uses, auto srm, auto slots, auto dead) {
  if (al_is_null(ks)) {
    return dead;
  } else {
    const auto k = al_head(ks);
    const auto ok = (al_equal(al_get(fused, k), al_get(uses, k)) &&
      al_is_null(al_get(srm, k)) &&
      al_is_null(al_get(slots, k)));
    return xa_be_wasm_vpair_dead(
      al_tail(ks),
      fused,
      uses,
      srm,
      slots,
      al_if(al_truthy(ok), [&]() { return al_put(dead, k, true); }, [&]() { return dead; })
    );
  }
}

/// Plan paired 2x128-bit `v.load`/`v.store` fusion for a function: returns `(cons pair-positions dead-add16-set)`.
[[nodiscard]] AlVal xa_be_wasm_vpair_plan(auto blks, auto nb, auto lvt, auto valtbl, auto uses, auto srm, auto slots) {
  const auto r = xa_be_wasm_vpair_scan_blks(blks, int64_t{0}, nb, lvt, valtbl, AlMap{}, AlMap{});
  const auto fused = al_tail(r);
  return al_cons(al_head(r), xa_be_wasm_vpair_dead(al_map_keys(fused), fused, uses, srm, slots, AlMap{}));
}

/// Check a 32-byte vector access span `[base + off, base + off + 32)` once, folding `1..4080` into memarg offsets.
// local
[[nodiscard]] AlVal xa_be_wasm_vmem_addr32(auto base, auto off, auto fx, auto mc, auto acc) {
  const auto k = al_if(al_eq(xa_air_v_op_tag(off), al_sym("imm-i")), [&]() { return xa_air_v_op_arg1(off); }, [&]() { return int64_t{0}; });
  const auto ioff = xa_be_wasm_fn_info("__wasm_chk32_off", mc);
  const auto ichk = xa_be_wasm_fn_info("__wasm_chk32", mc);
  if ((!al_is_null(ioff)) && (int64_t{1} <= k) && (k <= int64_t{4080})) {
    const auto r = xa_be_wasm_op(base, int64_t{126}, nullptr, fx, mc, acc);
    return al_list(
      xa_obj_wasm_call(
        al_nth(int64_t{0}, ioff),
        xa_obj_wasm_i64_const((int64_t{4096} - k), al_head(r))
      ),
      al_tail(r),
      k
    );
  } else {
    const auto r0 = xa_be_wasm_op(base, int64_t{126}, nullptr, fx, mc, acc);
    const auto r1 = [&]() -> AlVal {
      if (al_eq(xa_air_v_op_tag(off), al_sym("imm-i")) && (xa_air_v_op_arg1(off) == int64_t{0})) {
        return r0;
      } else {
        const auto r = xa_be_wasm_op(off, int64_t{126}, nullptr, fx, al_tail(r0), al_head(r0));
        return al_cons(al_cons(int64_t{124}, al_head(r)), al_tail(r));
      }
    }();
    const auto a = al_if((!al_is_null(ichk)), [&]() { return xa_obj_wasm_call(al_nth(int64_t{0}, ichk), al_head(r1)); }, [&]() { return xa_be_wasm_chk_addr(int64_t{32}, fx, al_tail(r1), al_head(r1)); });
    return al_list(a, al_tail(r1), int64_t{0});
  }
}

/// Emit a fused 2x128-bit `v.load` or `v.store` pair sharing one checked i32 pointer and `offset=mo` / `offset=mo+16`.
[[nodiscard]] AlVal xa_be_wasm_emit_vpair(auto ins0, auto ins1, auto fx, auto mc, auto acc) {
  const auto op = al_str(xa_air_inst_op(ins0));
  const auto a0 = xa_air_inst_args(ins0);
  const auto a1 = xa_air_inst_args(ins1);
  const auto ti = al_get(fx, "ti");
  const auto r0 = xa_be_wasm_vmem_addr32(al_nth(int64_t{1}, a0), al_nth(int64_t{2}, a0), fx, mc, acc);
  const auto mo = al_nth(int64_t{2}, r0);
  if (al_equal(op, "v.load")) {
    const auto d0 = xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins0)));
    const auto d1 = xa_air_v_dst_name(al_head(xa_air_inst_dsts(ins1)));
    const auto a = [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = al_nth(int64_t{0}, r0);
      [[maybe_unused]] const auto _x_th_2 = xa_obj_wasm_local_tee(ti, _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_be_wasm_load_ty_o("vec", mo, _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = xa_be_wasm_set(d0, int64_t{123}, fx, _x_th_3);
      [[maybe_unused]] const auto _x_th_5 = xa_obj_wasm_local_get(ti, _x_th_4);
      [[maybe_unused]] const auto _x_th_6 = xa_be_wasm_load_ty_o("vec", al_fx_add(mo, int64_t{16}), _x_th_5);
      return xa_be_wasm_set(d1, int64_t{123}, fx, _x_th_6);
    }();
    return al_cons(a, al_nth(int64_t{1}, r0));
  } else {
    const auto r1 = xa_be_wasm_op(
      al_nth(int64_t{3}, a0),
      int64_t{123},
      nullptr,
      fx,
      al_nth(int64_t{1}, r0),
      xa_obj_wasm_local_tee(ti, al_nth(int64_t{0}, r0))
    );
    const auto a_st0 = xa_obj_wasm_local_get(ti, xa_be_wasm_store_ty_o("vec", mo, al_head(r1)));
    const auto r2 = xa_be_wasm_op(al_nth(int64_t{3}, a1), int64_t{123}, nullptr, fx, al_tail(r1), a_st0);
    return al_cons(xa_be_wasm_store_ty_o("vec", al_fx_add(mo, int64_t{16}), al_head(r2)), al_tail(r2));
  }
}

/// True when every predecessor `p` of loop header `h` is either a forward entry `< h` or the loop body `b`.
// local
[[nodiscard]] AlVal xa_be_wasm_nloop_preds_ok_p(auto ps, auto h, auto b) {
  if (al_is_null(ps)) {
    return true;
  } else if ((al_head(ps) < h) || (al_head(ps) == b)) {
    return xa_be_wasm_nloop_preds_ok_p(al_tail(ps), h, b);
  } else {
    return nullptr;
  }
}

/// Detect consecutive 2-block natural loops `(h, h+1)` eligible for a native reducible Wasm `loop ... br 0 ... end`.
// local
[[nodiscard]] AlVal xa_be_wasm_nloops_scan(auto blks, auto bidx, auto preds, auto h, auto nb, auto hdrs, auto bodies) {
  if (al_fx_add(h, int64_t{1}) >= nb) {
    return al_cons(hdrs, bodies);
  } else {
    const auto b = al_fx_add(h, int64_t{1});
    const auto bh = xa_air_v_blk_at(blks, h);
    const auto bb = xa_air_v_blk_at(blks, b);
    const auto th = xa_air_blk_term(bh);
    const auto tb = xa_air_blk_term(bb);
    const auto ok_t = al_and(
      (!al_is_null(th)),
      [&]() -> AlVal {
        return al_and(
          al_equal(al_str(xa_air_term_op(th)), "br"),
          [&]() -> AlVal {
            return al_and(
              al_is_null(xa_air_blk_params(bb)),
              [&]() -> AlVal {
                return al_and(
                  (!al_is_null(tb)),
                  [&]() -> AlVal {
                    return al_and(
                      al_equal(al_str(xa_air_term_op(tb)), "jump"),
                      [&]() -> AlVal {
                        return al_and(
                          (al_get(bidx, xa_air_v_op_arg1(al_head(xa_air_term_args(tb)))) == h),
                          [&]() -> AlVal {
                            return al_and(
                              al_equal(al_get(preds, b), al_list(h)),
                              [&]() -> AlVal {
                                return xa_be_wasm_nloop_preds_ok_p(al_get(preds, h), h, b);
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
    if (!al_truthy(ok_t)) {
      return xa_be_wasm_nloops_scan(blks, bidx, preds, al_fx_add(h, int64_t{1}), nb, hdrs, bodies);
    } else {
      const auto targs = xa_air_term_args(th);
      const auto bt = al_nth(int64_t{1}, targs);
      const auto bf = al_nth(int64_t{2}, targs);
      const auto ti = al_get(bidx, xa_air_v_op_arg1(bt));
      const auto fi = al_get(bidx, xa_air_v_op_arg1(bf));
      const auto is_t = ((ti == b) && al_is_null(xa_air_v_op_arg2(bt)) && ((fi < h) || (fi > b)));
      const auto is_f = ((fi == b) && al_is_null(xa_air_v_op_arg2(bf)) && ((ti < h) || (ti > b)));
      if (al_truthy(is_t) || al_truthy(is_f)) {
        return xa_be_wasm_nloops_scan(
          blks,
          bidx,
          preds,
          al_fx_add(h, int64_t{2}),
          nb,
          al_put(hdrs, h, al_cons(b, is_t)),
          al_put(bodies, b, h)
        );
      } else {
        return xa_be_wasm_nloops_scan(blks, bidx, preds, al_fx_add(h, int64_t{1}), nb, hdrs, bodies);
      }
    }
  }
}

/// Plan native reducible 2-block Wasm loops for a function: returns `(cons hdr-map body-map)`.
[[nodiscard]] AlVal xa_be_wasm_nloops(auto blks, auto infos, auto bidx, auto nb) {
  return xa_be_wasm_nloops_scan(
    blks,
    bidx,
    xa_be_wasm_ssync_preds(infos, int64_t{0}, nb, AlMap{}),
    int64_t{0},
    nb,
    AlMap{},
    AlMap{}
  );
}

/// Emit the header branch of a native 2-block loop, exiting out of `loop` (depth +1/+2) and falling through to body `h+1`.
[[nodiscard]] AlVal xa_be_wasm_emit_nloop_br(auto tm, auto bi, auto fx, auto mc, auto acc) {
  const auto args = xa_air_term_args(tm);
  const auto c0 = al_nth(int64_t{0}, args);
  const auto bt = al_nth(int64_t{1}, args);
  const auto bf = al_nth(int64_t{2}, args);
  const auto body_is_t = al_tail(al_get(al_get(fx, "nloop-hdr"), bi));
  const auto ex = al_if(al_truthy(body_is_t), [&]() { return bf; }, [&]() { return bt; });
  const auto j = xa_be_wasm_edge_idx(ex, fx);
  if ((j > bi) && al_is_null(xa_air_v_op_arg2(ex))) {
    const auto r0 = xa_be_wasm_push_br_cond(c0, body_is_t, fx, mc, acc);
    return al_cons(xa_be_wasm_brif(ex, bi, int64_t{1}, fx, al_head(r0)), al_tail(r0));
  } else {
    const auto r0 = xa_be_wasm_push_br_cond(c0, body_is_t, fx, mc, acc);
    const auto r1 = xa_be_wasm_edge(
      ex,
      bi,
      int64_t{2},
      fx,
      al_tail(r0),
      xa_obj_wasm_if(int64_t{64}, al_head(r0))
    );
    return al_cons(xa_obj_wasm_end(al_head(r1)), al_tail(r1));
  }
}

/// Emit the back-edge jump of a native 2-block loop body directly to its enclosing `loop` (`br 0`).
[[nodiscard]] AlVal xa_be_wasm_emit_nloop_back(auto tm, auto h, auto fx, auto mc, auto acc) {
  const auto r = xa_be_wasm_edge_copy(al_head(xa_air_term_args(tm)), h, fx, mc, acc);
  return al_cons(xa_obj_wasm_br(int64_t{0}, al_head(r)), al_tail(r));
}

/// True when forward Wasm byte list `bs` contains contiguous 4-byte sequence `(b0 b1 b2 b3)`.
// local
[[nodiscard]] AlVal xa_be_wasm_bytes_has4_p(auto bs, auto b0, auto b1, auto b2, auto b3) {
  if (al_is_null(bs) ||
    al_is_null(al_tail(bs)) ||
    al_is_null(al_tail(al_tail(bs))) ||
    al_is_null(al_tail(al_tail(al_tail(bs))))) {
    return nullptr;
  } else if (al_equal(al_nth(int64_t{0}, bs), b0) &&
    al_equal(al_nth(int64_t{1}, bs), b1) &&
    al_equal(al_nth(int64_t{2}, bs), b2) &&
    al_equal(al_nth(int64_t{3}, bs), b3)) {
    return true;
  } else {
    return xa_be_wasm_bytes_has4_p(al_tail(bs), b0, b1, b2, b3);
  }
}

/// True when forward Wasm byte list `bs` contains contiguous 3-byte sequence `(b0 b1 b2)`.
// local
[[nodiscard]] AlVal xa_be_wasm_bytes_has3_p(auto bs, auto b0, auto b1, auto b2) {
  if (al_is_null(bs) || al_is_null(al_tail(bs)) || al_is_null(al_tail(al_tail(bs)))) {
    return nullptr;
  } else if (al_equal(al_nth(int64_t{0}, bs), b0) &&
    al_equal(al_nth(int64_t{1}, bs), b1) &&
    al_equal(al_nth(int64_t{2}, bs), b2)) {
    return true;
  } else {
    return xa_be_wasm_bytes_has3_p(al_tail(bs), b0, b1, b2);
  }
}

/// Minimal `f32` `v.div` + `v.sqrt` AIR-L module verifying `f32x4.div` (231) and `f32x4.sqrt` (227) emission.
// local
[[nodiscard]] AlVal xa_be_wasm_f32_divsqrt_src() {
  return al_cat("(air-module wasm_f32_ds\n", "  (func f32_ds ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec)))) -> (val)\n", "    (attrs (effects read write) loop-opt)\n", "    (block entry ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec))))\n", "      (= (va (vec f32 4)) (v.load (type (vec f32 4)) a (i 11)))\n", "      (= (vb (vec f32 4)) (v.load (type (vec f32 4)) b (i 11)))\n", "      (= (vs (vec f32 4)) (v.sqrt va))\n", "      (= (vr (vec f32 4)) (v.div vs vb))\n", "      (v.store (type (vec f32 4)) d (i 11) vr)\n", "      (ret d))))\n");
}

/// Minimal dual-width `lv-avx2` f64 add map fixture for `xa-be-wasm-w256-selftest`.
// local
[[nodiscard]] AlVal xa_be_wasm_w256_st_src() {
  return al_cat("(air-module wasm_w256\n", "  (func w256_add ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64)) -> (val)\n", "    (attrs (effects read write div sync) loop-opt)\n", "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64))\n", "      (= (l4 i64) (l.sub n (i 4))) (= (l2 i64) (l.sub n (i 2))) (jump sel))\n", "    (block sel () (attrs lv-avx2) (= (hx b1) (l.cpu.has (sym avx2-fma))) (br hx (h4 (i 0)) (h2 (i 0))))\n", "    (block h4 ((i4 i64)) (attrs loop-header) (= (c4 b1) (l.le i4 l4)) (br c4 b4 vz))\n", "    (block b4 () (= (s4 i64) (l.shl i4 (i 3))) (= (o4 i64) (l.add s4 (i 11)))\n", "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4)) (= (vb (vec f64 4)) (v.load (type (vec f64 4)) b o4))\n", "      (= (vr (vec f64 4)) (v.add va vb)) (v.store (type (vec f64 4)) d o4 vr) (= (n4 i64) (l.add i4 (i 4))) (jump h4 n4))\n", "    (block vz () (v.zeroupper) (jump done i4))\n", "    (block h2 ((i2 i64)) (attrs loop-header) (= (c2 b1) (l.le i2 l2)) (br c2 b2 (done i2)))\n", "    (block b2 () (= (s2 i64) (l.shl i2 (i 3))) (= (o2 i64) (l.add s2 (i 11)))\n", "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2)) (= (vb2 (vec f64 2)) (v.load (type (vec f64 2)) b o2))\n", "      (= (vr2 (vec f64 2)) (v.add va2 vb2)) (v.store (type (vec f64 2)) d o2 vr2) (= (n2 i64) (l.add i2 (i 2))) (jump h2 n2))\n", "    (block done ((ix i64)) (ret d))))\n");
}

/// Mismatched-exit `lv-avx2` fixture (`vz` exits to `done`, `h2` exits to `done2`): must fail closed to 128-bit strip.
// local
[[nodiscard]] AlVal xa_be_wasm_w256_bad_src() {
  return al_cat("(air-module wasm_w256_bad\n", "  (func w256_bad ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64)) -> (val)\n", "    (attrs (effects read write div sync) loop-opt)\n", "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64))\n", "      (= (l4 i64) (l.sub n (i 4))) (= (l2 i64) (l.sub n (i 2))) (jump sel))\n", "    (block sel () (attrs lv-avx2) (= (hx b1) (l.cpu.has (sym avx2-fma))) (br hx (h4 (i 0)) (h2 (i 0))))\n", "    (block h4 ((i4 i64)) (attrs loop-header) (= (c4 b1) (l.le i4 l4)) (br c4 b4 vz))\n", "    (block b4 () (= (s4 i64) (l.shl i4 (i 3))) (= (o4 i64) (l.add s4 (i 11)))\n", "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4)) (v.store (type (vec f64 4)) d o4 va) (= (n4 i64) (l.add i4 (i 4))) (jump h4 n4))\n", "    (block vz () (v.zeroupper) (jump done i4))\n", "    (block h2 ((i2 i64)) (attrs loop-header) (= (c2 b1) (l.le i2 l2)) (br c2 b2 (done2 i2)))\n", "    (block b2 () (= (s2 i64) (l.shl i2 (i 3))) (= (o2 i64) (l.add s2 (i 11)))\n", "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2)) (v.store (type (vec f64 2)) d o2 va2) (= (n2 i64) (l.add i2 (i 2))) (jump h2 n2))\n", "    (block done ((ix i64)) (ret d))\n", "    (block done2 ((iy i64)) (ret a))))\n");
}

/// Unit self-test for Wasm32 2x128-bit SIMD128 legalization, `offset=16` fusion, fail-closed bad-exit, and f32 div/sqrt.
[[nodiscard]] AlVal xa_be_wasm_w256_selftest() {
  const auto infos = al_put(al_put(al_put(al_put(AlMap{}, "rt_wasm_oob_trap", sexp(int64_t{0})), "__wasm_chk16", sexp(int64_t{1})), "__wasm_chk32", sexp(int64_t{2})), "__wasm_chk32_off", sexp(int64_t{3}));
  const auto mc = al_put(al_put(AlMap{}, "nogc", AlMap{}), "fns", infos);
  const auto pr = xa_air_parse_str(xa_be_wasm_w256_st_src());
  const auto fn0 = al_if(al_truthy(al_head(pr)), [&]() { return al_head(xa_air_mod_funcs(al_tail(pr))); }, [&]() { return nullptr; });
  const auto fn1 = al_if(al_is_null(fn0), [&]() { return nullptr; }, [&]() { return xa_be_wasm_w256_fn(fn0, mc); });
  const auto rec = al_if(al_is_null(fn1), [&]() { return nullptr; }, [&]() { return al_head(xa_be_wasm_compile_fn(fn0, nullptr, nullptr, nullptr, mc)); });
  const auto body = al_if(al_is_null(rec), [&]() { return nullptr; }, [&]() { return al_reverse(al_nth(int64_t{4}, rec)); });
  const auto has_ld16 = xa_be_wasm_bytes_has4_p(body, int64_t{253}, int64_t{0}, int64_t{4}, int64_t{16});
  const auto has_st16 = xa_be_wasm_bytes_has4_p(body, int64_t{253}, int64_t{11}, int64_t{4}, int64_t{16});
  const auto has_nloop = xa_be_wasm_bytes_has3_p(body, int64_t{12}, int64_t{0}, int64_t{11});
  const auto bpr = xa_air_parse_str(xa_be_wasm_w256_bad_src());
  const auto bfn0 = al_if(al_truthy(al_head(bpr)), [&]() { return al_head(xa_air_mod_funcs(al_tail(bpr))); }, [&]() { return nullptr; });
  const auto bfn1 = al_if(al_is_null(bfn0), [&]() { return nullptr; }, [&]() { return xa_be_wasm_w256_fn(bfn0, mc); });
  const auto bad_ok = ((!al_is_null(bfn1)) &&
    (!al_truthy(xa_air_opt_lv_avx2_p(bfn1))) &&
    al_is_null(al_get(xa_air_fn_blkidx(bfn1), "h4")));
  const auto dpr = xa_air_parse_str(xa_be_wasm_f32_divsqrt_src());
  const auto dfn0 = al_if(al_truthy(al_head(dpr)), [&]() { return al_head(xa_air_mod_funcs(al_tail(dpr))); }, [&]() { return nullptr; });
  const auto drec = al_if(al_is_null(dfn0), [&]() { return nullptr; }, [&]() { return al_head(xa_be_wasm_compile_fn(dfn0, nullptr, nullptr, nullptr, mc)); });
  const auto dbody = al_if(al_is_null(drec), [&]() { return nullptr; }, [&]() { return al_reverse(al_nth(int64_t{4}, drec)); });
  const auto has_f32_sqrt = xa_be_wasm_bytes_has3_p(dbody, int64_t{253}, int64_t{227}, int64_t{1});
  const auto has_f32_div = xa_be_wasm_bytes_has3_p(dbody, int64_t{253}, int64_t{231}, int64_t{1});
  const auto ok = al_and(
    (!al_is_null(fn1)),
    [&]() -> AlVal {
      return al_and(
        (!al_truthy(xa_air_opt_lv_avx2_p(fn1))),
        [&]() -> AlVal {
          return al_and(
            has_ld16,
            [&]() -> AlVal {
              return al_and(
                has_st16,
                [&]() -> AlVal {
                  return al_and(
                    has_nloop,
                    [&]() -> AlVal {
                      return al_and(
                        bad_ok,
                        [&]() -> AlVal {
                          return al_and(has_f32_sqrt, [&]() -> AlVal { return has_f32_div; });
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
  if (al_truthy(ok)) {
    return true;
  } else {
    throw std::runtime_error(al_str(al_cat("wasm-w256 selftest: ", al_format_sexp(al_list(
  al_sym("ld16"),
  has_ld16,
  al_sym("st16"),
  has_st16,
  al_sym("nloop"),
  has_nloop,
  al_sym("bad"),
  bad_ok,
  al_sym("f32-sqrt"),
  has_f32_sqrt,
  al_sym("f32-div"),
  has_f32_div
)))));
  }
}

/// CLI entry point for `xa-be-wasm-w256-selftest` (`--call xa-be-wasm-w256-selftest-cli`).
// effects: !io
[[nodiscard]] AlVal xa_be_wasm_w256_selftest_cli() {
  (void)(xa_be_wasm_w256_selftest());
  (void)(al_print("[PASS] wasm32 2x128 SIMD128 legalization, offset=16 fusion, native loop, bad-exit & f32 div/sqrt"));
  return int64_t{0};
}

/// Count SSA var uses in operand worklist `stk` into map `uc` (100% tail-recursive).
// local
[[nodiscard]] AlVal xa_be_wasm_gd_use_ops(auto stk, auto uc) {
  if (!al_is_pair(stk)) {
    return uc;
  } else {
    const auto x = al_head(stk);
    const auto rem = al_tail(stk);
    if (!al_is_pair(x)) {
      return xa_be_wasm_gd_use_ops(rem, uc);
    } else if (al_eq(al_head(x), al_sym("var"))) {
      const auto vn = al_nth(int64_t{1}, x);
      const auto c = al_get(uc, vn);
      return xa_be_wasm_gd_use_ops(
        rem,
        al_put(uc, vn, al_if(al_is_null(c), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(c, int64_t{1}); }))
      );
    } else if (al_eq(al_head(x), al_sym("blk-ref"))) {
      return xa_be_wasm_gd_use_ops(al_cons(al_nth(int64_t{2}, x), rem), uc);
    } else if (al_is_sym(al_head(x))) {
      return xa_be_wasm_gd_use_ops(al_cons(al_tail(x), rem), uc);
    } else {
      return xa_be_wasm_gd_use_ops(al_cons(al_head(x), al_cons(al_tail(x), rem)), uc);
    }
  }
}

/// Count SSA var uses across instructions `i..n-1` into map `uc`.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_use_insts(auto insts, auto i, auto n, auto uc) {
  if (i >= n) {
    return uc;
  } else {
    return xa_be_wasm_gd_use_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      xa_be_wasm_gd_use_ops(xa_air_inst_args(xa_air_v_inst_at(insts, i)), uc)
    );
  }
}

/// Count SSA var uses and build `bmap` (`blk-name -> blk`) across `blks[bi..nb-1]`.
[[nodiscard]] AlVal xa_be_wasm_gd_scan_blks(auto blks, auto bi, auto nb, auto bmap, auto uc) {
  if (bi >= nb) {
    return al_cons(bmap, uc);
  } else {
    const auto b = xa_air_v_blk_at(blks, bi);
    const auto insts = xa_air_blk_insts(b);
    const auto uc1 = xa_be_wasm_gd_use_insts(insts, int64_t{0}, xa_air_v_ninsts(insts), uc);
    const auto tm = xa_air_blk_term(b);
    const auto uc2 = al_if(al_is_null(tm), [&]() { return uc1; }, [&]() { return xa_be_wasm_gd_use_ops(xa_air_term_args(tm), uc1); });
    return xa_be_wasm_gd_scan_blks(
      blks,
      al_fx_add(bi, int64_t{1}),
      nb,
      al_put(bmap, xa_air_blk_name(b), b),
      uc2
    );
  }
}

/// Return single destination var name of instruction `ins`, or nil.
[[nodiscard]] AlVal xa_be_wasm_gd_dst(auto ins) {
  const auto ds = xa_air_inst_dsts(ins);
  if (al_is_pair(ds) && al_is_null(al_tail(ds))) {
    return xa_air_v_dst_name(al_head(ds));
  } else {
    return nullptr;
  }
}

/// True when `dm[dlbl]` is the canonical `"Runtime type error\n"` string.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_is_rtype_err_p(auto dlbl, auto dm) {
  const auto e = al_if(al_is_null(dm), [&]() { return nullptr; }, [&]() { return al_get(dm, dlbl); });
  return (al_is_pair(e) &&
    al_equal(al_nth(int64_t{0}, e), "string") &&
    al_equal(al_nth(int64_t{1}, e), "Runtime type error\n"));
}

/// Return `(list v bv av cv K)` if `insts[ni-3..ni-1]` is `(l.val.bits v) / (l.and bv 7) / (l.eq av K)`, else nil.
[[nodiscard]] AlVal xa_be_wasm_gd_tag_tail(auto insts, auto ni) {
  if (ni < int64_t{3}) {
    return nullptr;
  } else {
    const auto i0 = xa_air_v_inst_at(insts, al_fx_sub(ni, int64_t{3}));
    const auto i1 = xa_air_v_inst_at(insts, al_fx_sub(ni, int64_t{2}));
    const auto i2 = xa_air_v_inst_at(insts, al_fx_sub(ni, int64_t{1}));
    const auto bv = xa_be_wasm_gd_dst(i0);
    const auto av = xa_be_wasm_gd_dst(i1);
    const auto cv = xa_be_wasm_gd_dst(i2);
    const auto a0 = xa_air_inst_args(i0);
    const auto a1 = xa_air_inst_args(i1);
    const auto a2 = xa_air_inst_args(i2);
    if (al_truthy(bv) &&
      al_truthy(av) &&
      al_truthy(cv) &&
      al_equal(al_str(xa_air_inst_op(i0)), "l.val.bits") &&
      al_is_pair(a0) &&
      al_eq(xa_air_v_op_tag(al_head(a0)), al_sym("var")) &&
      al_equal(al_str(xa_air_inst_op(i1)), "l.and") &&
      (xa_list_len(a1) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a1)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a1)), bv) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a1)), al_sym("imm-i")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a1)), int64_t{7}) &&
      al_equal(al_str(xa_air_inst_op(i2)), "l.eq") &&
      (xa_list_len(a2) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a2)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a2)), av) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a2)), al_sym("imm-i"))) {
      return al_list(
        xa_air_v_op_arg1(al_head(a0)),
        bv,
        av,
        cv,
        xa_air_v_op_arg1(al_nth(int64_t{1}, a2))
      );
    } else {
      return nullptr;
    }
  }
}

/// Return `imm-data` label if `eb` is a 0-param non-handler block doing `h.const (imm-data K)` + `trap user_str`, else nil.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_err_str(auto eb) {
  if (al_is_null(eb) ||
    al_is_pair(xa_air_blk_params(eb)) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(eb), "handler"))) {
    return nullptr;
  } else {
    const auto is = xa_air_blk_insts(eb);
    const auto tm = xa_air_blk_term(eb);
    if ((xa_air_v_ninsts(is) == int64_t{1}) &&
      (!al_is_null(tm)) &&
      al_equal(al_str(xa_air_term_op(tm)), "trap")) {
      const auto i0 = xa_air_v_inst_at(is, int64_t{0});
      const auto dn = xa_be_wasm_gd_dst(i0);
      const auto a0 = xa_air_inst_args(i0);
      const auto ta = xa_air_term_args(tm);
      if (al_truthy(dn) &&
        al_equal(al_str(xa_air_inst_op(i0)), "h.const") &&
        al_is_pair(a0) &&
        al_eq(xa_air_v_op_tag(al_head(a0)), al_sym("imm-data")) &&
        (xa_list_len(ta) == int64_t{2}) &&
        al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, ta))), "user_str") &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, ta)), al_sym("var")) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, ta)), dn)) {
        return xa_air_v_op_arg1(al_head(a0));
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// True when `blk` is a 0-param non-handler block with 0 instructions whose terminator is `(jump (blk-ref tgt nil))`.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_jump_only_p(auto blk, auto tgt) {
  return al_and(
    (!al_is_null(blk)),
    [&]() -> AlVal {
      return al_and(
        al_is_null(xa_air_blk_params(blk)),
        [&]() -> AlVal {
          return al_and(
            (!(al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")))),
            [&]() -> AlVal {
              return al_and(
                (xa_air_v_ninsts(xa_air_blk_insts(blk)) == int64_t{0}),
                [&]() -> AlVal {
                  return [&]() -> AlVal {
                    const auto tm = xa_air_blk_term(blk);
                    const auto ta = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "jump")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
                    return ((xa_list_len(ta) == int64_t{1}) &&
                      al_eq(al_head(al_head(ta)), al_sym("blk-ref")) &&
                      al_equal(al_nth(int64_t{1}, al_head(ta)), tgt) &&
                      al_is_null(al_nth(int64_t{2}, al_head(ta))));
                  }();
                }
              );
            }
          );
        }
      );
    }
  );
}

/// Return `b_len_name` if `b_sub` is the exact `sub == 104` guard for `v` -> `err` (accepting `-O2` direct collapse,
/// `-O1` post-CFG-collapse `b_s152 -> (jump err)`, or legacy `b_s120 -> b_s152` chains), else nil.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_match_sub104(auto b_sub, auto v, auto err, auto bmap, auto uc) {
  if (al_is_null(b_sub) ||
    al_is_pair(xa_air_blk_params(b_sub)) ||
    (!(xa_air_v_ninsts(xa_air_blk_insts(b_sub)) == int64_t{3}))) {
    return nullptr;
  } else {
    const auto is = xa_air_blk_insts(b_sub);
    const auto tm = xa_air_blk_term(b_sub);
    const auto i0 = xa_air_v_inst_at(is, int64_t{0});
    const auto i1 = xa_air_v_inst_at(is, int64_t{1});
    const auto i2 = xa_air_v_inst_at(is, int64_t{2});
    const auto hv = xa_be_wasm_gd_dst(i0);
    const auto sv = xa_be_wasm_gd_dst(i1);
    const auto c1 = xa_be_wasm_gd_dst(i2);
    const auto a0 = xa_air_inst_args(i0);
    const auto a1 = xa_air_inst_args(i1);
    const auto a2 = xa_air_inst_args(i2);
    const auto ta = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "br")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
    const auto svu = al_if(al_is_null(sv), [&]() { return int64_t{0}; }, [&]() { return al_get(uc, sv); });
    if (al_truthy(hv) &&
      al_truthy(sv) &&
      al_truthy(c1) &&
      al_equal(al_get(uc, hv), int64_t{1}) &&
      al_equal(al_get(uc, c1), int64_t{1}) &&
      al_equal(al_str(xa_air_inst_op(i0)), "l.load") &&
      (xa_list_len(a0) == int64_t{3}) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a0)), "i64") &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a0)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a0)), v) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, a0)), int64_t{-5}) &&
      al_equal(al_str(xa_air_inst_op(i1)), "l.and") &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a1)), hv) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a1)), int64_t{248}) &&
      al_equal(al_str(xa_air_inst_op(i2)), "l.eq") &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a2)), sv) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a2)), int64_t{104}) &&
      (xa_list_len(ta) == int64_t{3}) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ta)), c1) &&
      al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, ta))) &&
      al_is_null(al_nth(int64_t{2}, al_nth(int64_t{2}, ta)))) {
      const auto ok_nm = al_nth(int64_t{1}, al_nth(int64_t{1}, ta));
      const auto f1 = al_nth(int64_t{1}, al_nth(int64_t{2}, ta));
      if (al_equal(svu, int64_t{1}) &&
        (al_equal(f1, err) || al_truthy(xa_be_wasm_gd_jump_only_p(al_get(bmap, f1), err)))) {
        return ok_nm;
      } else if (al_equal(svu, int64_t{2}) || al_equal(svu, int64_t{3})) {
        const auto b120 = al_get(bmap, f1);
        if ((!al_is_null(b120)) &&
          al_is_null(xa_air_blk_params(b120)) &&
          (xa_air_v_ninsts(xa_air_blk_insts(b120)) == int64_t{1}) &&
          al_equal(al_str(xa_air_term_op(xa_air_blk_term(b120))), "br")) {
          const auto j0 = xa_air_v_inst_at(xa_air_blk_insts(b120), int64_t{0});
          const auto c2 = xa_be_wasm_gd_dst(j0);
          const auto ja = xa_air_inst_args(j0);
          const auto jta = xa_air_term_args(xa_air_blk_term(b120));
          const auto f2 = [&]() -> AlVal {
            if (al_truthy(c2) &&
              al_equal(al_get(uc, c2), int64_t{1}) &&
              al_equal(al_str(xa_air_inst_op(j0)), "l.eq") &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ja)), sv) &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, ja)), int64_t{120}) &&
              (xa_list_len(jta) == int64_t{3}) &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, jta)), c2) &&
              al_equal(al_nth(int64_t{1}, al_nth(int64_t{1}, jta)), err) &&
              al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, jta))) &&
              al_is_null(al_nth(int64_t{2}, al_nth(int64_t{2}, jta)))) {
              return al_nth(int64_t{1}, al_nth(int64_t{2}, jta));
            } else {
              return nullptr;
            }
          }();
          if (al_is_null(f2)) {
            return nullptr;
          } else if (al_equal(svu, int64_t{2})) {
            if (al_equal(f2, err) || al_truthy(xa_be_wasm_gd_jump_only_p(al_get(bmap, f2), err))) {
              return ok_nm;
            } else {
              return nullptr;
            }
          } else {
            const auto b152 = al_get(bmap, f2);
            if ((!al_is_null(b152)) &&
              al_is_null(xa_air_blk_params(b152)) &&
              (xa_air_v_ninsts(xa_air_blk_insts(b152)) == int64_t{1}) &&
              al_equal(al_str(xa_air_term_op(xa_air_blk_term(b152))), "br")) {
              const auto k0 = xa_air_v_inst_at(xa_air_blk_insts(b152), int64_t{0});
              const auto c3 = xa_be_wasm_gd_dst(k0);
              const auto ka = xa_air_inst_args(k0);
              const auto kta = xa_air_term_args(xa_air_blk_term(b152));
              if (al_truthy(c3) &&
                al_equal(al_get(uc, c3), int64_t{1}) &&
                al_equal(al_str(xa_air_inst_op(k0)), "l.eq") &&
                al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ka)), sv) &&
                al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, ka)), int64_t{152}) &&
                (xa_list_len(kta) == int64_t{3}) &&
                al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, kta)), c3) &&
                al_equal(al_nth(int64_t{1}, al_nth(int64_t{1}, kta)), err) &&
                al_equal(al_nth(int64_t{1}, al_nth(int64_t{2}, kta)), err)) {
                return ok_nm;
              } else {
                return nullptr;
              }
            } else {
              return nullptr;
            }
          }
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Match struct guard tail `(b_len -> b_tag -> ok)` for `v` and `err` (supporting both `l.shl 3 + l.eq` and `-O2`
/// strength-reduced unshifted `l.eq`); return `(list len_fx sym ok)` or nil.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_match_struct(auto b_len, auto v, auto err, auto bmap, auto uc) {
  const auto ni = al_if((al_is_null(b_len) || al_is_pair(xa_air_blk_params(b_len))), [&]() { return int64_t{-1}; }, [&]() { return xa_air_v_ninsts(xa_air_blk_insts(b_len)); });
  if ((!(ni == int64_t{3})) && (!(ni == int64_t{2}))) {
    return nullptr;
  } else {
    const auto is = xa_air_blk_insts(b_len);
    const auto tm = xa_air_blk_term(b_len);
    const auto i0 = xa_air_v_inst_at(is, int64_t{0});
    const auto a0 = xa_air_inst_args(i0);
    const auto lv = xa_be_wasm_gd_dst(i0);
    const auto ta = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "br")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
    const auto len_fx = [&]() -> AlVal {
      if (al_truthy(lv) &&
        al_equal(al_get(uc, lv), int64_t{1}) &&
        al_equal(al_str(xa_air_inst_op(i0)), "l.load") &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a0)), "i64") &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a0)), v) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, a0)), int64_t{3}) &&
        (xa_list_len(ta) == int64_t{3}) &&
        al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, ta))) &&
        al_equal(al_nth(int64_t{1}, al_nth(int64_t{2}, ta)), err)) {
        if (ni == int64_t{3}) {
          const auto i1 = xa_air_v_inst_at(is, int64_t{1});
          const auto i2 = xa_air_v_inst_at(is, int64_t{2});
          const auto lfx = xa_be_wasm_gd_dst(i1);
          const auto cl = xa_be_wasm_gd_dst(i2);
          const auto a1 = xa_air_inst_args(i1);
          const auto a2 = xa_air_inst_args(i2);
          if (al_truthy(lfx) &&
            al_truthy(cl) &&
            al_equal(al_get(uc, lfx), int64_t{1}) &&
            al_equal(al_get(uc, cl), int64_t{1}) &&
            al_equal(al_str(xa_air_inst_op(i1)), "l.shl") &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a1)), lv) &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a1)), int64_t{3}) &&
            al_equal(al_str(xa_air_inst_op(i2)), "l.eq") &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a2)), lfx) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a2)), al_sym("imm-i")) &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ta)), cl)) {
            return xa_air_v_op_arg1(al_nth(int64_t{1}, a2));
          } else {
            return nullptr;
          }
        } else {
          const auto i1 = xa_air_v_inst_at(is, int64_t{1});
          const auto cl = xa_be_wasm_gd_dst(i1);
          const auto a1 = xa_air_inst_args(i1);
          const auto rl = al_if((xa_list_len(a1) == int64_t{2}), [&]() { return xa_air_v_op_arg1(al_nth(int64_t{1}, a1)); }, [&]() { return nullptr; });
          if (al_truthy(cl) &&
            al_equal(al_get(uc, cl), int64_t{1}) &&
            al_equal(al_str(xa_air_inst_op(i1)), "l.eq") &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a1)), lv) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a1)), al_sym("imm-i")) &&
            al_is_int(rl) &&
            (rl >= int64_t{0}) &&
            (rl < int64_t{1048576}) &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ta)), cl)) {
            return al_shl(rl, int64_t{3});
          } else {
            return nullptr;
          }
        }
      } else {
        return nullptr;
      }
    }();
    if (!al_is_null(len_fx)) {
      const auto bt = al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{1}, ta)));
      if ((!al_is_null(bt)) &&
        al_is_null(xa_air_blk_params(bt)) &&
        (xa_air_v_ninsts(xa_air_blk_insts(bt)) == int64_t{5}) &&
        al_equal(al_str(xa_air_term_op(xa_air_blk_term(bt))), "br")) {
        const auto tis = xa_air_blk_insts(bt);
        const auto tta = xa_air_term_args(xa_air_blk_term(bt));
        const auto t0 = xa_air_v_inst_at(tis, int64_t{0});
        const auto t1 = xa_air_v_inst_at(tis, int64_t{1});
        const auto t2 = xa_air_v_inst_at(tis, int64_t{2});
        const auto t3 = xa_air_v_inst_at(tis, int64_t{3});
        const auto t4 = xa_air_v_inst_at(tis, int64_t{4});
        const auto tv = xa_be_wasm_gd_dst(t0);
        const auto sv = xa_be_wasm_gd_dst(t1);
        const auto tb = xa_be_wasm_gd_dst(t2);
        const auto sb = xa_be_wasm_gd_dst(t3);
        const auto ct = xa_be_wasm_gd_dst(t4);
        if (al_truthy(tv) &&
          al_truthy(sv) &&
          al_truthy(tb) &&
          al_truthy(sb) &&
          al_truthy(ct) &&
          al_equal(al_get(uc, tv), int64_t{1}) &&
          al_equal(al_get(uc, sv), int64_t{1}) &&
          al_equal(al_get(uc, tb), int64_t{1}) &&
          al_equal(al_get(uc, sb), int64_t{1}) &&
          al_equal(al_get(uc, ct), int64_t{1}) &&
          al_equal(al_str(xa_air_inst_op(t0)), "l.load") &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, xa_air_inst_args(t0))), "val") &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, xa_air_inst_args(t0))), v) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, xa_air_inst_args(t0))), int64_t{11}) &&
          al_equal(al_str(xa_air_inst_op(t1)), "h.const") &&
          al_eq(xa_air_v_op_tag(al_head(xa_air_inst_args(t1))), al_sym("imm-sym")) &&
          al_equal(al_str(xa_air_inst_op(t2)), "l.val.bits") &&
          al_equal(xa_air_v_op_arg1(al_head(xa_air_inst_args(t2))), tv) &&
          al_equal(al_str(xa_air_inst_op(t3)), "l.val.bits") &&
          al_equal(xa_air_v_op_arg1(al_head(xa_air_inst_args(t3))), sv) &&
          al_equal(al_str(xa_air_inst_op(t4)), "l.eq") &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, xa_air_inst_args(t4))), tb) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, xa_air_inst_args(t4))), sb) &&
          (xa_list_len(tta) == int64_t{3}) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, tta)), ct) &&
          al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, tta))) &&
          al_equal(al_nth(int64_t{1}, al_nth(int64_t{2}, tta)), err)) {
          return al_list(
            len_fx,
            xa_air_v_op_arg1(al_head(xa_air_inst_args(t1))),
            al_nth(int64_t{1}, al_nth(int64_t{1}, tta))
          );
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Verify ADT slow BigInt range check blocks (`b_big -> b_j -> b_a13 -> {b12,b_ge} -> b14 -> {b15,b_lt}`) only
/// compare against `(lo_w, hi_w)` with no side effects; since normalized tag-6 BigInts are always outside `[-2^60, 2^60)`,
/// the tag-6 path is provably unreachable for fixnum bounds `0 <= lo <= hi < 2^60`, preserving exact parity with `rt_wasm_chk_adt`.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_adt_slow_ok_p(auto b_big, auto b_j, auto ta, auto lo_w, auto hi_w, auto ok, auto err, auto bmap) {
  if (al_is_null(b_big) ||
    al_is_null(b_j) ||
    al_is_pair(xa_air_blk_params(b_big)) ||
    (!(xa_air_v_ninsts(xa_air_blk_insts(b_big)) == int64_t{1})) ||
    (!(xa_list_len(xa_air_blk_params(b_j)) == int64_t{1})) ||
    (!(xa_air_v_ninsts(xa_air_blk_insts(b_j)) == int64_t{0}))) {
    return nullptr;
  } else {
    const auto j0 = xa_air_v_inst_at(xa_air_blk_insts(b_big), int64_t{0});
    const auto tm1 = xa_air_blk_term(b_big);
    const auto tm2 = xa_air_blk_term(b_j);
    const auto j0d = xa_be_wasm_gd_dst(j0);
    const auto tm1_op = al_if(al_is_null(tm1), [&]() { return ""; }, [&]() { return al_str(xa_air_term_op(tm1)); });
    const auto tm2_ok = ((!al_is_null(tm2)) &&
      al_equal(al_str(xa_air_term_op(tm2)), "br") &&
      al_equal(al_nth(int64_t{1}, al_nth(int64_t{2}, xa_air_term_args(tm2))), err));
    const auto a13_nm = al_if(al_truthy(tm2_ok), [&]() { return al_nth(int64_t{1}, al_nth(int64_t{1}, xa_air_term_args(tm2))); }, [&]() { return nullptr; });
    const auto tm1_ok = (al_equal(tm1_op, "jump") ||
      (al_equal(tm1_op, "br") &&
        (!al_is_null(j0d)) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, xa_air_term_args(tm1))), j0d) &&
        al_equal(al_nth(int64_t{1}, al_nth(int64_t{1}, xa_air_term_args(tm1))), a13_nm) &&
        al_equal(al_nth(int64_t{1}, al_nth(int64_t{2}, xa_air_term_args(tm1))), err)));
    const auto b_a13 = [&]() -> AlVal {
      if (al_truthy(tm1_ok) &&
        al_truthy(tm2_ok) &&
        al_equal(al_str(xa_air_inst_op(j0)), "l.eq") &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, xa_air_inst_args(j0))), ta) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, xa_air_inst_args(j0))), int64_t{6})) {
        return al_get(bmap, a13_nm);
      } else {
        return nullptr;
      }
    }();
    if ((!al_is_null(b_a13)) &&
      al_is_null(xa_air_blk_params(b_a13)) &&
      (xa_air_v_ninsts(xa_air_blk_insts(b_a13)) == int64_t{1})) {
      const auto k0 = xa_air_v_inst_at(xa_air_blk_insts(b_a13), int64_t{0});
      const auto tm3 = xa_air_blk_term(b_a13);
      return al_and(
        al_equal(al_str(xa_air_inst_op(k0)), "h.const"),
        [&]() -> AlVal {
          return al_and(
            al_eq(xa_air_v_op_tag(al_head(xa_air_inst_args(k0))), al_sym("imm-i")),
            [&]() -> AlVal {
              return al_and(
                al_equal(xa_air_v_op_arg1(al_head(xa_air_inst_args(k0))), al_shr(lo_w, int64_t{3})),
                [&]() -> AlVal {
                  return al_and(
                    al_equal(al_str(xa_air_term_op(tm3)), "br"),
                    [&]() -> AlVal {
                      return [&]() -> AlVal {
                        const auto b12 = al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{1}, xa_air_term_args(tm3))));
                        const auto bge = al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{2}, xa_air_term_args(tm3))));
                        return al_and(
                          (!al_is_null(b12)),
                          [&]() -> AlVal {
                            return al_and(
                              (!al_is_null(bge)),
                              [&]() -> AlVal {
                                return al_and(
                                  (xa_air_v_ninsts(xa_air_blk_insts(b12)) == int64_t{1}),
                                  [&]() -> AlVal {
                                    return al_and(
                                      al_equal(al_str(xa_air_inst_op(xa_air_v_inst_at(xa_air_blk_insts(b12), int64_t{0}))), "l.ge"),
                                      [&]() -> AlVal {
                                        return al_and(
                                          al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, xa_air_inst_args(xa_air_v_inst_at(xa_air_blk_insts(b12), int64_t{0})))), lo_w),
                                          [&]() -> AlVal {
                                            return al_and(
                                              al_equal(al_str(xa_air_term_op(xa_air_blk_term(b12))), "br"),
                                              [&]() -> AlVal {
                                                return al_and(
                                                  al_equal(al_nth(int64_t{1}, al_nth(int64_t{2}, xa_air_term_args(xa_air_blk_term(b12)))), err),
                                                  [&]() -> AlVal {
                                                    return al_and(
                                                      (xa_air_v_ninsts(xa_air_blk_insts(bge)) == int64_t{3}),
                                                      [&]() -> AlVal {
                                                        return al_and(
                                                          al_equal(al_str(xa_air_inst_op(xa_air_v_inst_at(xa_air_blk_insts(bge), int64_t{0}))), "call.rt"),
                                                          [&]() -> AlVal {
                                                            return al_and(
                                                              al_equal(xa_air_v_op_arg1(al_head(xa_air_inst_args(xa_air_v_inst_at(xa_air_blk_insts(bge), int64_t{0})))), "rt_b_ge"),
                                                              [&]() -> AlVal {
                                                                return al_and(
                                                                  al_equal(al_str(xa_air_term_op(xa_air_blk_term(bge))), "br"),
                                                                  [&]() -> AlVal {
                                                                    return al_and(
                                                                      al_equal(al_nth(int64_t{1}, al_nth(int64_t{1}, xa_air_term_args(xa_air_blk_term(bge)))), al_nth(int64_t{1}, al_nth(int64_t{1}, xa_air_term_args(xa_air_blk_term(b12))))),
                                                                      [&]() -> AlVal {
                                                                        return al_and(
                                                                          al_equal(al_nth(int64_t{1}, al_nth(int64_t{2}, xa_air_term_args(xa_air_blk_term(bge)))), err),
                                                                          [&]() -> AlVal {
                                                                            return [&]() -> AlVal {
                                                                              const auto b14 = al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{1}, xa_air_term_args(xa_air_blk_term(b12)))));
                                                                              return al_and(
                                                                                (!al_is_null(b14)),
                                                                                [&]() -> AlVal {
                                                                                  return al_and(
                                                                                    (xa_air_v_ninsts(xa_air_blk_insts(b14)) == int64_t{4}),
                                                                                    [&]() -> AlVal {
                                                                                      return al_and(
                                                                                        al_equal(al_str(xa_air_inst_op(xa_air_v_inst_at(xa_air_blk_insts(b14), int64_t{0}))), "h.const"),
                                                                                        [&]() -> AlVal {
                                                                                          return al_and(
                                                                                            al_equal(xa_air_v_op_arg1(al_head(xa_air_inst_args(xa_air_v_inst_at(xa_air_blk_insts(b14), int64_t{0})))), al_shr(hi_w, int64_t{3})),
                                                                                            [&]() -> AlVal {
                                                                                              return al_and(
                                                                                                al_equal(al_str(xa_air_term_op(xa_air_blk_term(b14))), "br"),
                                                                                                [&]() -> AlVal {
                                                                                                  return [&]() -> AlVal {
                                                                                                    const auto b15 = al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{1}, xa_air_term_args(xa_air_blk_term(b14)))));
                                                                                                    const auto blt = al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{2}, xa_air_term_args(xa_air_blk_term(b14)))));
                                                                                                    return ((!al_is_null(b15)) &&
                                                                                                      (!al_is_null(blt)) &&
                                                                                                      (xa_air_v_ninsts(xa_air_blk_insts(b15)) == int64_t{1}) &&
                                                                                                      al_equal(al_str(xa_air_inst_op(xa_air_v_inst_at(xa_air_blk_insts(b15), int64_t{0}))), "l.lt") &&
                                                                                                      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, xa_air_inst_args(xa_air_v_inst_at(xa_air_blk_insts(b15), int64_t{0})))), hi_w) &&
                                                                                                      al_equal(al_str(xa_air_term_op(xa_air_blk_term(b15))), "br") &&
                                                                                                      al_equal(al_nth(int64_t{1}, al_nth(int64_t{1}, xa_air_term_args(xa_air_blk_term(b15)))), ok) &&
                                                                                                      al_equal(al_nth(int64_t{1}, al_nth(int64_t{2}, xa_air_term_args(xa_air_blk_term(b15)))), err) &&
                                                                                                      (xa_air_v_ninsts(xa_air_blk_insts(blt)) == int64_t{3}) &&
                                                                                                      al_equal(al_str(xa_air_inst_op(xa_air_v_inst_at(xa_air_blk_insts(blt), int64_t{0}))), "call.rt") &&
                                                                                                      al_equal(xa_air_v_op_arg1(al_head(xa_air_inst_args(xa_air_v_inst_at(xa_air_blk_insts(blt), int64_t{0})))), "rt_b_lt") &&
                                                                                                      al_equal(al_str(xa_air_term_op(xa_air_blk_term(blt))), "br") &&
                                                                                                      al_equal(al_nth(int64_t{1}, al_nth(int64_t{1}, xa_air_term_args(xa_air_blk_term(blt)))), ok) &&
                                                                                                      al_equal(al_nth(int64_t{1}, al_nth(int64_t{2}, xa_air_term_args(xa_air_blk_term(blt)))), err));
                                                                                                  }();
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
                                                                            }();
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
                                      }
                                    );
                                  }
                                );
                              }
                            );
                          }
                        );
                      }();
                    }
                  );
                }
              );
            }
          );
        }
      );
    } else {
      return nullptr;
    }
  }
}

/// Match ADT guard tail `(b_len -> b_t0 -> b_lo -> b_hi -> ok)` for `v` and `err` (supporting `-O1` `l.ge lfx 8`
/// and `-O2` strength-reduced `l.ge lv 1` with or without live `lfx`); return `(list lfx-or-nil lo_w hi_w ok)` or nil.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_match_adt(auto b_len, auto v, auto err, auto bmap, auto uc) {
  const auto ni = al_if((al_is_null(b_len) || al_is_pair(xa_air_blk_params(b_len))), [&]() { return int64_t{-1}; }, [&]() { return xa_air_v_ninsts(xa_air_blk_insts(b_len)); });
  if ((!(ni == int64_t{3})) && (!(ni == int64_t{2}))) {
    return nullptr;
  } else {
    const auto is = xa_air_blk_insts(b_len);
    const auto tm = xa_air_blk_term(b_len);
    const auto i0 = xa_air_v_inst_at(is, int64_t{0});
    const auto a0 = xa_air_inst_args(i0);
    const auto lv = xa_be_wasm_gd_dst(i0);
    const auto ta = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "br")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
    const auto len_ok = al_and(
      lv,
      [&]() -> AlVal {
        return (al_equal(al_str(xa_air_inst_op(i0)), "l.load") &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a0)), "i64") &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a0)), v) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, a0)), int64_t{3}) &&
          (xa_list_len(ta) == int64_t{3}) &&
          al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, ta))) &&
          al_equal(al_nth(int64_t{1}, al_nth(int64_t{2}, ta)), err));
      }
    );
    const auto lfx_res = [&]() -> AlVal {
      if (!al_truthy(len_ok)) {
        return nullptr;
      } else if (ni == int64_t{3}) {
        const auto i1 = xa_air_v_inst_at(is, int64_t{1});
        const auto i2 = xa_air_v_inst_at(is, int64_t{2});
        const auto lfx = xa_be_wasm_gd_dst(i1);
        const auto cl = xa_be_wasm_gd_dst(i2);
        const auto a1 = xa_air_inst_args(i1);
        const auto a2 = xa_air_inst_args(i2);
        if (al_truthy(lfx) &&
          al_truthy(cl) &&
          al_equal(al_get(uc, cl), int64_t{1}) &&
          al_equal(al_str(xa_air_inst_op(i1)), "l.shl") &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a1)), lv) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a1)), int64_t{3}) &&
          al_equal(al_str(xa_air_inst_op(i2)), "l.ge") &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ta)), cl) &&
          ((al_equal(al_get(uc, lv), int64_t{1}) &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a2)), lfx) &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a2)), int64_t{8})) ||
            (al_equal(al_get(uc, lv), int64_t{2}) &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a2)), lv) &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a2)), int64_t{1})))) {
          return al_cons(true, lfx);
        } else {
          return nullptr;
        }
      } else {
        const auto i1 = xa_air_v_inst_at(is, int64_t{1});
        const auto cl = xa_be_wasm_gd_dst(i1);
        const auto a1 = xa_air_inst_args(i1);
        if (al_truthy(cl) &&
          al_equal(al_get(uc, lv), int64_t{1}) &&
          al_equal(al_get(uc, cl), int64_t{1}) &&
          al_equal(al_str(xa_air_inst_op(i1)), "l.ge") &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a1)), lv) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a1)), int64_t{1}) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ta)), cl)) {
          return al_cons(true, nullptr);
        } else {
          return nullptr;
        }
      }
    }();
    if (!al_is_null(lfx_res)) {
      const auto lfx = al_tail(lfx_res);
      const auto bt0 = al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{1}, ta)));
      if ((!al_is_null(bt0)) &&
        al_is_null(xa_air_blk_params(bt0)) &&
        (xa_air_v_ninsts(xa_air_blk_insts(bt0)) == int64_t{4}) &&
        al_equal(al_str(xa_air_term_op(xa_air_blk_term(bt0))), "br")) {
        const auto tis = xa_air_blk_insts(bt0);
        const auto tta = xa_air_term_args(xa_air_blk_term(bt0));
        const auto t0 = xa_air_v_inst_at(tis, int64_t{0});
        const auto t1 = xa_air_v_inst_at(tis, int64_t{1});
        const auto t2 = xa_air_v_inst_at(tis, int64_t{2});
        const auto t3 = xa_air_v_inst_at(tis, int64_t{3});
        const auto tv = xa_be_wasm_gd_dst(t0);
        const auto tb = xa_be_wasm_gd_dst(t1);
        const auto ta_v = xa_be_wasm_gd_dst(t2);
        const auto ct0 = xa_be_wasm_gd_dst(t3);
        const auto blo = [&]() -> AlVal {
          if (al_truthy(tv) &&
            al_truthy(tb) &&
            al_truthy(ta_v) &&
            al_truthy(ct0) &&
            al_equal(al_get(uc, tv), int64_t{4}) &&
            al_equal(al_get(uc, tb), int64_t{4}) &&
            al_equal(al_get(uc, ta_v), int64_t{2}) &&
            al_equal(al_get(uc, ct0), int64_t{4}) &&
            al_equal(al_str(xa_air_inst_op(t0)), "l.load") &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, xa_air_inst_args(t0))), "val") &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, xa_air_inst_args(t0))), v) &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, xa_air_inst_args(t0))), int64_t{11}) &&
            al_equal(al_str(xa_air_inst_op(t1)), "l.val.bits") &&
            al_equal(xa_air_v_op_arg1(al_head(xa_air_inst_args(t1))), tv) &&
            al_equal(al_str(xa_air_inst_op(t2)), "l.and") &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, xa_air_inst_args(t2))), tb) &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, xa_air_inst_args(t2))), int64_t{7}) &&
            al_equal(al_str(xa_air_inst_op(t3)), "l.eq") &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, xa_air_inst_args(t3))), ta_v) &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, xa_air_inst_args(t3))), int64_t{0}) &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, tta)), ct0)) {
            return al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{1}, tta)));
          } else {
            return nullptr;
          }
        }();
        if ((!al_is_null(blo)) &&
          al_is_null(xa_air_blk_params(blo)) &&
          (xa_air_v_ninsts(xa_air_blk_insts(blo)) == int64_t{1}) &&
          al_equal(al_str(xa_air_term_op(xa_air_blk_term(blo))), "br")) {
          const auto lo0 = xa_air_v_inst_at(xa_air_blk_insts(blo), int64_t{0});
          const auto clo = xa_be_wasm_gd_dst(lo0);
          const auto lota = xa_air_term_args(xa_air_blk_term(blo));
          const auto lo_w = xa_air_v_op_arg1(al_nth(int64_t{1}, xa_air_inst_args(lo0)));
          const auto bhi = [&]() -> AlVal {
            if (al_truthy(clo) &&
              al_equal(al_get(uc, clo), int64_t{1}) &&
              al_equal(al_str(xa_air_inst_op(lo0)), "l.ge") &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, xa_air_inst_args(lo0))), tb) &&
              al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, xa_air_inst_args(lo0))), al_sym("imm-i")) &&
              al_is_int(lo_w) &&
              (lo_w >= int64_t{0}) &&
              ((lo_w & int64_t{7}) == int64_t{0}) &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, lota)), clo)) {
              return al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{1}, lota)));
            } else {
              return nullptr;
            }
          }();
          if ((!al_is_null(bhi)) &&
            al_is_null(xa_air_blk_params(bhi)) &&
            (xa_air_v_ninsts(xa_air_blk_insts(bhi)) == int64_t{1}) &&
            al_equal(al_str(xa_air_term_op(xa_air_blk_term(bhi))), "br")) {
            const auto hi0 = xa_air_v_inst_at(xa_air_blk_insts(bhi), int64_t{0});
            const auto chi = xa_be_wasm_gd_dst(hi0);
            const auto hita = xa_air_term_args(xa_air_blk_term(bhi));
            const auto hi_w = xa_air_v_op_arg1(al_nth(int64_t{1}, xa_air_inst_args(hi0)));
            const auto ok = al_nth(int64_t{1}, al_nth(int64_t{1}, hita));
            const auto bj_nm = al_nth(int64_t{1}, al_nth(int64_t{2}, hita));
            if (al_truthy(chi) &&
              al_equal(al_get(uc, chi), int64_t{1}) &&
              al_equal(al_str(xa_air_inst_op(hi0)), "l.lt") &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, xa_air_inst_args(hi0))), tb) &&
              al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, xa_air_inst_args(hi0))), al_sym("imm-i")) &&
              al_is_int(hi_w) &&
              (hi_w >= lo_w) &&
              ((hi_w & int64_t{7}) == int64_t{0}) &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, hita)), chi) &&
              al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, hita))) &&
              al_equal(bj_nm, al_nth(int64_t{1}, al_nth(int64_t{2}, lota))) &&
              al_truthy(xa_be_wasm_gd_adt_slow_ok_p(
                al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{2}, tta))),
                al_get(bmap, bj_nm),
                ta_v,
                lo_w,
                hi_w,
                ok,
                err,
                bmap
              ))) {
              return al_list(lfx, lo_w, hi_w, ok);
            } else {
              return nullptr;
            }
          } else {
            return nullptr;
          }
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Copy `insts[0..end-1]` into a reversed list `acc`.
[[nodiscard]] AlVal xa_be_wasm_gd_prefix_rev(auto insts, auto i, auto end, auto acc) {
  if (i >= end) {
    return acc;
  } else {
    return xa_be_wasm_gd_prefix_rev(
      insts,
      al_fx_add(i, int64_t{1}),
      end,
      al_cons(xa_air_v_inst_at(insts, i), acc)
    );
  }
}

/// Keep any of the last 3 tag-tail instructions (`bv`, `av`, `cv`) whose SSA def has external uses, preserving backward dependency closure.
[[nodiscard]] AlVal xa_be_wasm_gd_keep_tail(auto insts, auto ni, auto bv, auto av, auto cv, auto uc, auto acc) {
  const auto kcv = ([&]() -> AlVal {
    const auto c = al_get(uc, cv);
    if (al_is_null(c)) {
      return int64_t{0};
    } else {
      return c;
    }
  }() > int64_t{1});
  const auto kav = al_or(
    kcv,
    [&]() -> AlVal {
      return ([&]() -> AlVal {
        const auto c = al_get(uc, av);
        if (al_is_null(c)) {
          return int64_t{0};
        } else {
          return c;
        }
      }() > int64_t{1});
    }
  );
  const auto kbv = al_or(
    kav,
    [&]() -> AlVal {
      return ([&]() -> AlVal {
        const auto c = al_get(uc, bv);
        if (al_is_null(c)) {
          return int64_t{0};
        } else {
          return c;
        }
      }() > int64_t{1});
    }
  );
  const auto a0 = al_if(al_truthy(kbv), [&]() { return al_cons(xa_air_v_inst_at(insts, al_fx_sub(ni, int64_t{3})), acc); }, [&]() { return acc; });
  const auto a1 = al_if(al_truthy(kav), [&]() { return al_cons(xa_air_v_inst_at(insts, al_fx_sub(ni, int64_t{2})), a0); }, [&]() { return a0; });
  if (al_truthy(kcv)) {
    return al_cons(xa_air_v_inst_at(insts, al_fx_sub(ni, int64_t{1})), a1);
  } else {
    return a1;
  }
}

/// Match `k` consecutive `(l.store (type val) p (off) (var v_j))` starting at `insts[idx]` with offsets `off, off+8, ...`.
/// Returns `(cons vals-list t)` on match, else nil.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_match_vstores(auto insts, auto idx, auto k, auto p, auto off, auto acc) {
  if (k <= int64_t{0}) {
    return al_reverse(acc);
  } else {
    const auto ins = xa_air_v_inst_at(insts, idx);
    const auto args = xa_air_inst_args(ins);
    if (al_equal(al_str(xa_air_inst_op(ins)), "l.store") &&
      (xa_list_len(args) == int64_t{4}) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, args)), "val") &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, args)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, args)), p) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, args)), al_sym("imm-i")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, args)), off) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{3}, args)), al_sym("var"))) {
      return xa_be_wasm_gd_match_vstores(
        insts,
        al_fx_add(idx, int64_t{1}),
        al_fx_sub(k, int64_t{1}),
        p,
        al_fx_add(off, int64_t{8}),
        al_cons(al_nth(int64_t{3}, args), acc)
      );
    } else {
      return nullptr;
    }
  }
}

/// Return runtime helper name for fixed-size plain vector allocation `k` (`1..8`).
// local
[[nodiscard]] AlVal xa_be_wasm_gd_vec_rt_name(auto k) {
  if (k == int64_t{1}) {
    return "rt_alloc_vec1_wasm";
  } else if (k == int64_t{2}) {
    return "rt_alloc_vec2_wasm";
  } else if (k == int64_t{3}) {
    return "rt_alloc_vec3_wasm";
  } else if (k == int64_t{4}) {
    return "rt_alloc_vec4_wasm";
  } else if (k == int64_t{5}) {
    return "rt_alloc_vec5_wasm";
  } else if (k == int64_t{6}) {
    return "rt_alloc_vec6_wasm";
  } else if (k == int64_t{7}) {
    return "rt_alloc_vec7_wasm";
  } else {
    return "rt_alloc_vec8_wasm";
  }
}

/// Outline inline `cons` and 1..8-slot `vec` allocations in `insts[i..n-1]` into `rt_b_cons` / `rt_alloc_vec{1..8}_wasm`.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_alloc_insts(auto insts, auto i, auto n, auto uc, auto acc) {
  if (i >= n) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    const auto i0 = xa_air_v_inst_at(insts, i);
    const auto op0 = al_str(xa_air_inst_op(i0));
    const auto p = al_if(al_equal(op0, "l.alloc"), [&]() { return xa_be_wasm_gd_dst(i0); }, [&]() { return nullptr; });
    const auto a0 = al_if(al_is_null(p), [&]() { return nullptr; }, [&]() { return xa_air_inst_args(i0); });
    const auto sz = [&]() -> AlVal {
      if ((xa_list_len(a0) == int64_t{2}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a0)), al_sym("imm-i")) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a0)), al_sym("imm-i"))) {
        return xa_air_v_op_arg1(al_nth(int64_t{0}, a0));
      } else {
        return int64_t{-1};
      }
    }();
    const auto hdr = al_if((sz >= int64_t{0}), [&]() { return xa_air_v_op_arg1(al_nth(int64_t{1}, a0)); }, [&]() { return int64_t{-1}; });
    if ((sz == int64_t{24}) &&
      (hdr == int64_t{6152}) &&
      (al_fx_add(i, int64_t{4}) <= n) &&
      al_equal(al_get(uc, p), int64_t{3})) {
      const auto vs = xa_be_wasm_gd_match_vstores(
        insts,
        al_fx_add(i, int64_t{1}),
        int64_t{2},
        p,
        int64_t{8},
        nullptr
      );
      const auto it = xa_air_v_inst_at(insts, al_fx_add(i, int64_t{3}));
      const auto ta = xa_air_inst_args(it);
      if ((!al_is_null(vs)) &&
        al_equal(al_str(xa_air_inst_op(it)), "l.tag") &&
        (xa_list_len(ta) == int64_t{2}) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ta)), p) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, ta)), int64_t{1})) {
        return xa_be_wasm_gd_alloc_insts(
          insts,
          al_fx_add(i, int64_t{4}),
          n,
          uc,
          al_cons(xa_air_mk_inst(
            xa_air_inst_dsts(it),
            "call.rt",
            al_cons(al_list(al_sym("imm-sym"), "rt_b_cons"), vs),
            xa_air_inst_facts(it),
            xa_air_inst_src(it),
            xa_air_inst_attrs(it)
          ), acc)
        );
      } else {
        return xa_be_wasm_gd_alloc_insts(insts, al_fx_add(i, int64_t{1}), n, uc, al_cons(i0, acc));
      }
    } else if ((sz >= int64_t{24}) &&
      (sz <= int64_t{80}) &&
      ((sz & int64_t{7}) == int64_t{0}) &&
      (hdr == (al_shl(sz, int64_t{8}) | int64_t{104}))) {
      const auto k = al_shr(al_fx_sub(sz, int64_t{16}), int64_t{3});
      const auto end = al_fx_add(i, al_fx_add(k, int64_t{3}));
      if ((end <= n) && al_equal(al_get(uc, p), al_fx_add(k, int64_t{2}))) {
        const auto i1 = xa_air_v_inst_at(insts, al_fx_add(i, int64_t{1}));
        const auto a1 = xa_air_inst_args(i1);
        const auto vs = [&]() -> AlVal {
          if (al_equal(al_str(xa_air_inst_op(i1)), "l.store") &&
            (xa_list_len(a1) == int64_t{4}) &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a1)), "i64") &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a1)), p) &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, a1)), int64_t{8}) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{3}, a1)), al_sym("imm-i")) &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{3}, a1)), k)) {
            return xa_be_wasm_gd_match_vstores(insts, al_fx_add(i, int64_t{2}), k, p, int64_t{16}, nullptr);
          } else {
            return nullptr;
          }
        }();
        const auto it = xa_air_v_inst_at(insts, al_fx_sub(end, int64_t{1}));
        const auto ta = xa_air_inst_args(it);
        if ((!al_is_null(vs)) &&
          al_equal(al_str(xa_air_inst_op(it)), "l.tag") &&
          (xa_list_len(ta) == int64_t{2}) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ta)), p) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, ta)), int64_t{5})) {
          return xa_be_wasm_gd_alloc_insts(
            insts,
            end,
            n,
            uc,
            al_cons(xa_air_mk_inst(
              xa_air_inst_dsts(it),
              "call.rt",
              al_cons(al_list(al_sym("imm-sym"), xa_be_wasm_gd_vec_rt_name(k)), vs),
              xa_air_inst_facts(it),
              xa_air_inst_src(it),
              xa_air_inst_attrs(it)
            ), acc)
          );
        } else {
          return xa_be_wasm_gd_alloc_insts(insts, al_fx_add(i, int64_t{1}), n, uc, al_cons(i0, acc));
        }
      } else {
        return xa_be_wasm_gd_alloc_insts(insts, al_fx_add(i, int64_t{1}), n, uc, al_cons(i0, acc));
      }
    } else {
      return xa_be_wasm_gd_alloc_insts(insts, al_fx_add(i, int64_t{1}), n, uc, al_cons(i0, acc));
    }
  }
}

/// Outline struct, ADT, scalar tag guards, and inline cons/vec1..5 allocations across `blks[bi..nb-1]`.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_outline_blks(auto blks, auto bi, auto nb, auto bmap, auto uc, auto dm, auto vt, auto nid, auto acc) {
  if (bi >= nb) {
    return al_list(xa_air_list_to_vec(al_reverse(acc)), vt, nid);
  } else {
    const auto b = xa_air_v_blk_at(blks, bi);
    const auto bn = xa_air_blk_name(b);
    const auto insts0 = xa_air_blk_insts(b);
    const auto insts = xa_be_wasm_gd_alloc_insts(insts0, int64_t{0}, xa_air_v_ninsts(insts0), uc, nullptr);
    const auto ni = xa_air_v_ninsts(insts);
    const auto tm = xa_air_blk_term(b);
    const auto top = al_if(al_is_null(tm), [&]() { return ""; }, [&]() { return al_str(xa_air_term_op(tm)); });
    const auto ta = al_if(al_is_null(tm), [&]() { return nullptr; }, [&]() { return xa_air_term_args(tm); });
    const auto tsrc = al_if(al_is_null(tm), [&]() { return nullptr; }, [&]() { return xa_air_term_src(tm); });
    const auto tt = [&]() -> AlVal {
      if (al_equal(top, "br") &&
        (xa_list_len(ta) == int64_t{3}) &&
        al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, ta))) &&
        al_is_null(al_nth(int64_t{2}, al_nth(int64_t{2}, ta)))) {
        return xa_be_wasm_gd_tag_tail(insts, ni);
      } else {
        return nullptr;
      }
    }();
    if (al_equal(top, "br") &&
      (xa_list_len(ta) == int64_t{3}) &&
      al_equal(al_nth(int64_t{1}, ta), al_nth(int64_t{2}, ta))) {
      return xa_be_wasm_gd_outline_blks(
        blks,
        al_fx_add(bi, int64_t{1}),
        nb,
        bmap,
        uc,
        dm,
        vt,
        nid,
        al_cons(xa_air_mk_blk(
          xa_air_blk_id(b),
          bn,
          xa_air_blk_params(b),
          insts,
          xa_air_mk_term("jump", al_list(al_nth(int64_t{1}, ta)), tsrc, xa_air_term_attrs(tm)),
          xa_air_blk_attrs(b)
        ), acc)
      );
    } else if ((!al_is_null(tt)) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, ta)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ta)), al_nth(int64_t{3}, tt))) {
      const auto v = al_nth(int64_t{0}, tt);
      const auto bv = al_nth(int64_t{1}, tt);
      const auto av = al_nth(int64_t{2}, tt);
      const auto cv = al_nth(int64_t{3}, tt);
      const auto k = al_nth(int64_t{4}, tt);
      const auto ok = al_nth(int64_t{1}, al_nth(int64_t{1}, ta));
      const auto err = al_nth(int64_t{1}, al_nth(int64_t{2}, ta));
      const auto eb = al_get(bmap, err);
      const auto estr = xa_be_wasm_gd_err_str(eb);
      const auto rtype_p = al_and(
        (!al_is_null(estr)),
        [&]() -> AlVal {
          return xa_be_wasm_gd_is_rtype_err_p(estr, dm);
        }
      );
      const auto sub_len = al_if(((k == int64_t{5}) && al_truthy(rtype_p)), [&]() { return xa_be_wasm_gd_match_sub104(al_get(bmap, ok), v, err, bmap, uc); }, [&]() { return nullptr; });
      const auto st_m = al_if(al_is_null(sub_len), [&]() { return nullptr; }, [&]() { return xa_be_wasm_gd_match_struct(al_get(bmap, sub_len), v, err, bmap, uc); });
      const auto adt_m = al_if((al_is_null(sub_len) || (!al_is_null(st_m))), [&]() { return nullptr; }, [&]() { return xa_be_wasm_gd_match_adt(al_get(bmap, sub_len), v, err, bmap, uc); });
      const auto etrap = [&]() -> AlVal {
        if ((!al_is_null(eb)) &&
          al_is_null(xa_air_blk_params(eb)) &&
          (xa_air_v_ninsts(xa_air_blk_insts(eb)) == int64_t{0}) &&
          (!al_is_null(xa_air_blk_term(eb))) &&
          al_equal(al_str(xa_air_term_op(xa_air_blk_term(eb))), "trap")) {
          return xa_air_term_args(xa_air_blk_term(eb));
        } else {
          return nullptr;
        }
      }();
      const auto ekind = al_if(al_is_pair(etrap), [&]() { return al_str(xa_air_v_op_arg1(al_head(etrap))); }, [&]() { return ""; });
      if (!al_is_null(st_m)) {
        const auto svar = al_cat("__wgd_", al_str(nid));
        const auto p0 = xa_be_wasm_gd_keep_tail(
          insts,
          ni,
          bv,
          av,
          cv,
          uc,
          xa_be_wasm_gd_prefix_rev(insts, int64_t{0}, al_fx_sub(ni, int64_t{3}), nullptr)
        );
        const auto p1 = al_cons(xa_air_mk_inst(
          nullptr,
          "call.rt",
          al_list(
            al_list(al_sym("imm-sym"), "rt_wasm_chk_struct"),
            al_list(al_sym("var"), v),
            al_list(al_sym("imm-i"), al_nth(int64_t{0}, st_m)),
            al_list(al_sym("var"), svar)
          ),
          nullptr,
          tsrc,
          nullptr
        ), al_cons(xa_air_mk_inst(
          al_list(al_list(svar, "val")),
          "h.const",
          al_list(al_list(al_sym("imm-sym"), al_nth(int64_t{1}, st_m))),
          nullptr,
          tsrc,
          nullptr
        ), p0));
        return xa_be_wasm_gd_outline_blks(
          blks,
          al_fx_add(bi, int64_t{1}),
          nb,
          bmap,
          uc,
          dm,
          al_put(vt, svar, al_list(svar, "val", nullptr)),
          al_fx_add(nid, int64_t{1}),
          al_cons(xa_air_mk_blk(
            xa_air_blk_id(b),
            bn,
            xa_air_blk_params(b),
            xa_air_list_to_vec(al_reverse(p1)),
            xa_air_mk_term(
              "jump",
              al_list(al_list(al_sym("blk-ref"), al_nth(int64_t{2}, st_m), nullptr)),
              tsrc,
              nullptr
            ),
            xa_air_blk_attrs(b)
          ), acc)
        );
      } else if (!al_is_null(adt_m)) {
        const auto lfx0 = al_nth(int64_t{0}, adt_m);
        const auto dvar = al_if(al_is_null(lfx0), [&]() { return al_cat("__wgd_", al_str(nid)); }, [&]() { return lfx0; });
        const auto vt1 = al_if(al_is_null(lfx0), [&]() { return al_put(vt, dvar, al_list(dvar, "i64", nullptr)); }, [&]() { return vt; });
        const auto nid1 = al_if(al_is_null(lfx0), [&]() { return al_fx_add(nid, int64_t{1}); }, [&]() { return nid; });
        const auto p0 = xa_be_wasm_gd_keep_tail(
          insts,
          ni,
          bv,
          av,
          cv,
          uc,
          xa_be_wasm_gd_prefix_rev(insts, int64_t{0}, al_fx_sub(ni, int64_t{3}), nullptr)
        );
        const auto p1 = al_cons(xa_air_mk_inst(
          al_list(al_list(dvar, "i64")),
          "call.rt",
          al_list(
            al_list(al_sym("imm-sym"), "rt_wasm_chk_adt"),
            al_list(al_sym("var"), v),
            al_list(al_sym("imm-i"), al_nth(int64_t{1}, adt_m)),
            al_list(al_sym("imm-i"), al_nth(int64_t{2}, adt_m))
          ),
          nullptr,
          tsrc,
          nullptr
        ), p0);
        return xa_be_wasm_gd_outline_blks(
          blks,
          al_fx_add(bi, int64_t{1}),
          nb,
          bmap,
          uc,
          dm,
          vt1,
          nid1,
          al_cons(xa_air_mk_blk(
            xa_air_blk_id(b),
            bn,
            xa_air_blk_params(b),
            xa_air_list_to_vec(al_reverse(p1)),
            xa_air_mk_term(
              "jump",
              al_list(al_list(al_sym("blk-ref"), al_nth(int64_t{3}, adt_m), nullptr)),
              tsrc,
              nullptr
            ),
            xa_air_blk_attrs(b)
          ), acc)
        );
      } else if (((k == int64_t{2}) && al_equal(ekind, "type")) ||
        ((k == int64_t{1}) && al_equal(ekind, "pair")) ||
        ((k == int64_t{0}) && al_equal(ekind, "int")) ||
        ((k == int64_t{0}) &&
          al_equal(ekind, "i64") &&
          (xa_list_len(etrap) == int64_t{2}) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, etrap)), al_sym("var")) &&
          al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, etrap)), v))) {
        const auto rnm = [&]() -> AlVal {
          if (k == int64_t{2}) {
            return "rt_wasm_chk_tag2";
          } else if (k == int64_t{1}) {
            return "rt_wasm_chk_pair";
          } else if (al_equal(ekind, "i64")) {
            return "rt_wasm_chk_i64";
          } else {
            return "rt_wasm_chk_int";
          }
        }();
        const auto p0 = xa_be_wasm_gd_keep_tail(
          insts,
          ni,
          bv,
          av,
          cv,
          uc,
          xa_be_wasm_gd_prefix_rev(insts, int64_t{0}, al_fx_sub(ni, int64_t{3}), nullptr)
        );
        const auto p1 = al_cons(xa_air_mk_inst(
          nullptr,
          "call.rt",
          al_list(al_list(al_sym("imm-sym"), rnm), al_list(al_sym("var"), v)),
          nullptr,
          tsrc,
          nullptr
        ), p0);
        return xa_be_wasm_gd_outline_blks(
          blks,
          al_fx_add(bi, int64_t{1}),
          nb,
          bmap,
          uc,
          dm,
          vt,
          nid,
          al_cons(xa_air_mk_blk(
            xa_air_blk_id(b),
            bn,
            xa_air_blk_params(b),
            xa_air_list_to_vec(al_reverse(p1)),
            xa_air_mk_term("jump", al_list(al_list(al_sym("blk-ref"), ok, nullptr)), tsrc, nullptr),
            xa_air_blk_attrs(b)
          ), acc)
        );
      } else if ((k == int64_t{5}) &&
        al_equal(ekind, "type") &&
        (!(al_is_null(xa_be_wasm_gd_match_chk_sub(al_get(bmap, ok), v, err, uc))))) {
        const auto sm = xa_be_wasm_gd_match_chk_sub(al_get(bmap, ok), v, err, uc);
        const auto p0 = xa_be_wasm_gd_keep_tail(
          insts,
          ni,
          bv,
          av,
          cv,
          uc,
          xa_be_wasm_gd_prefix_rev(insts, int64_t{0}, al_fx_sub(ni, int64_t{3}), nullptr)
        );
        const auto p1 = al_cons(xa_air_mk_inst(
          nullptr,
          "call.rt",
          al_list(
            al_list(al_sym("imm-sym"), "rt_wasm_chk_sub"),
            al_list(al_sym("var"), v),
            al_list(al_sym("imm-i"), al_head(sm))
          ),
          nullptr,
          tsrc,
          nullptr
        ), p0);
        return xa_be_wasm_gd_outline_blks(
          blks,
          al_fx_add(bi, int64_t{1}),
          nb,
          bmap,
          uc,
          dm,
          vt,
          nid,
          al_cons(xa_air_mk_blk(
            xa_air_blk_id(b),
            bn,
            xa_air_blk_params(b),
            xa_air_list_to_vec(al_reverse(p1)),
            xa_air_mk_term(
              "jump",
              al_list(al_list(al_sym("blk-ref"), al_tail(sm), nullptr)),
              tsrc,
              nullptr
            ),
            xa_air_blk_attrs(b)
          ), acc)
        );
      } else if ((!al_is_null(estr)) && (!(k == int64_t{5}))) {
        const auto mvar = al_cat("__wgd_", al_str(nid));
        const auto p0 = xa_be_wasm_gd_keep_tail(
          insts,
          ni,
          bv,
          av,
          cv,
          uc,
          xa_be_wasm_gd_prefix_rev(insts, int64_t{0}, al_fx_sub(ni, int64_t{3}), nullptr)
        );
        const auto p1 = al_cons(xa_air_mk_inst(
          nullptr,
          "call.rt",
          al_list(
            al_list(al_sym("imm-sym"), "rt_wasm_chk_tag_msg"),
            al_list(al_sym("var"), v),
            al_list(al_sym("imm-i"), k),
            al_list(al_sym("var"), mvar)
          ),
          nullptr,
          tsrc,
          nullptr
        ), al_cons(xa_air_mk_inst(
          al_list(al_list(mvar, "val")),
          "h.const",
          al_list(al_list(al_sym("imm-data"), estr)),
          nullptr,
          tsrc,
          nullptr
        ), p0));
        return xa_be_wasm_gd_outline_blks(
          blks,
          al_fx_add(bi, int64_t{1}),
          nb,
          bmap,
          uc,
          dm,
          al_put(vt, mvar, al_list(mvar, "val", nullptr)),
          al_fx_add(nid, int64_t{1}),
          al_cons(xa_air_mk_blk(
            xa_air_blk_id(b),
            bn,
            xa_air_blk_params(b),
            xa_air_list_to_vec(al_reverse(p1)),
            xa_air_mk_term("jump", al_list(al_list(al_sym("blk-ref"), ok, nullptr)), tsrc, nullptr),
            xa_air_blk_attrs(b)
          ), acc)
        );
      } else {
        return xa_be_wasm_gd_outline_blks(
          blks,
          al_fx_add(bi, int64_t{1}),
          nb,
          bmap,
          uc,
          dm,
          vt,
          nid,
          al_cons(xa_air_mk_blk(
            xa_air_blk_id(b),
            bn,
            xa_air_blk_params(b),
            insts,
            tm,
            xa_air_blk_attrs(b)
          ), acc)
        );
      }
    } else {
      return xa_be_wasm_gd_outline_blks(
        blks,
        al_fx_add(bi, int64_t{1}),
        nb,
        bmap,
        uc,
        dm,
        vt,
        nid,
        al_cons(xa_air_mk_blk(
          xa_air_blk_id(b),
          bn,
          xa_air_blk_params(b),
          insts,
          tm,
          xa_air_blk_attrs(b)
        ), acc)
      );
    }
  }
}

/// Match a 0-param 1-inst jump block doing `(= (r val) (l.load (type val) v (i off)))` + `(jump j r)`; return `(list v off j)` or nil.
[[nodiscard]] AlVal xa_be_wasm_dm_load_jump(auto blk) {
  if (al_is_null(blk) ||
    al_is_pair(xa_air_blk_params(blk)) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")) ||
    (!(xa_air_v_ninsts(xa_air_blk_insts(blk)) == int64_t{1}))) {
    return nullptr;
  } else {
    const auto i0 = xa_air_v_inst_at(xa_air_blk_insts(blk), int64_t{0});
    const auto dn = xa_be_wasm_gd_dst(i0);
    const auto a0 = xa_air_inst_args(i0);
    const auto tm = xa_air_blk_term(blk);
    const auto ta = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "jump")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
    if (al_truthy(dn) &&
      al_equal(al_str(xa_air_inst_op(i0)), "l.load") &&
      (xa_list_len(a0) == int64_t{3}) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a0)), "val") &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a0)), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, a0)), al_sym("imm-i")) &&
      (xa_list_len(ta) == int64_t{1}) &&
      al_eq(al_head(al_head(ta)), al_sym("blk-ref")) &&
      (xa_list_len(al_nth(int64_t{2}, al_head(ta))) == int64_t{1}) &&
      al_equal(xa_air_v_op_arg1(al_head(al_nth(int64_t{2}, al_head(ta)))), dn)) {
      return al_list(
        xa_air_v_op_arg1(al_nth(int64_t{1}, a0)),
        xa_air_v_op_arg1(al_nth(int64_t{2}, a0)),
        al_nth(int64_t{1}, al_head(ta))
      );
    } else {
      return nullptr;
    }
  }
}

/// Match a 0-param 1-inst jump block doing `(= (r val) (call.rt (sym rnm) args...))` + `(jump j r [(i 0)])`;
/// return `(list rnm args j extra-jargs)` or nil.
[[nodiscard]] AlVal xa_be_wasm_dm_rt_jump(auto blk) {
  if (al_is_null(blk) ||
    al_is_pair(xa_air_blk_params(blk)) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")) ||
    (!(xa_air_v_ninsts(xa_air_blk_insts(blk)) == int64_t{1}))) {
    return nullptr;
  } else {
    const auto i0 = xa_air_v_inst_at(xa_air_blk_insts(blk), int64_t{0});
    const auto dn = xa_be_wasm_gd_dst(i0);
    const auto a0 = xa_air_inst_args(i0);
    const auto tm = xa_air_blk_term(blk);
    const auto ta = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "jump")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
    const auto ja = al_if(((xa_list_len(ta) == int64_t{1}) && al_eq(al_head(al_head(ta)), al_sym("blk-ref"))), [&]() { return al_nth(int64_t{2}, al_head(ta)); }, [&]() { return nullptr; });
    const auto ex = al_if(al_is_pair(ja), [&]() { return al_tail(ja); }, [&]() { return nullptr; });
    if (al_truthy(dn) &&
      al_equal(al_str(xa_air_inst_op(i0)), "call.rt") &&
      al_is_pair(a0) &&
      al_eq(xa_air_v_op_tag(al_head(a0)), al_sym("imm-sym")) &&
      al_is_pair(ja) &&
      al_equal(xa_air_v_op_arg1(al_head(ja)), dn) &&
      (al_is_null(ex) ||
        (al_is_null(al_tail(ex)) &&
          al_eq(xa_air_v_op_tag(al_head(ex)), al_sym("imm-i")) &&
          al_equal(xa_air_v_op_arg1(al_head(ex)), int64_t{0})))) {
      return al_list(
        al_str(xa_air_v_op_arg1(al_head(a0))),
        al_tail(a0),
        al_nth(int64_t{1}, al_head(ta)),
        ex
      );
    } else {
      return nullptr;
    }
  }
}

/// Match `tag == 5` subtype guard `b_sub` (`[h.refine v] + l.load -5 + l.and 248 + l.eq sub -> br ok err`); return `(cons sub ok)` or nil.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_match_chk_sub(auto b_sub, auto v, auto err, auto uc) {
  const auto ni = al_if((al_is_null(b_sub) || al_is_pair(xa_air_blk_params(b_sub))), [&]() { return int64_t{-1}; }, [&]() { return xa_air_v_ninsts(xa_air_blk_insts(b_sub)); });
  if ((!(ni == int64_t{3})) && (!(ni == int64_t{4}))) {
    return nullptr;
  } else {
    const auto is = xa_air_blk_insts(b_sub);
    const auto tm = xa_air_blk_term(b_sub);
    const auto o = al_fx_sub(ni, int64_t{3});
    const auto rf = al_if((ni == int64_t{4}), [&]() { return xa_air_v_inst_at(is, int64_t{0}); }, [&]() { return nullptr; });
    const auto rfd = al_if(al_is_null(rf), [&]() { return v; }, [&]() { return xa_be_wasm_gd_dst(rf); });
    const auto rf_ok = al_or(
      al_is_null(rf),
      [&]() -> AlVal {
        return al_and(
          rfd,
          [&]() -> AlVal {
            return (al_equal(al_get(uc, rfd), int64_t{1}) &&
              al_equal(al_str(xa_air_inst_op(rf)), "h.refine") &&
              al_is_pair(xa_air_inst_args(rf)) &&
              al_equal(xa_air_v_op_arg1(al_head(xa_air_inst_args(rf))), v));
          }
        );
      }
    );
    const auto i0 = xa_air_v_inst_at(is, o);
    const auto i1 = xa_air_v_inst_at(is, al_fx_add(o, int64_t{1}));
    const auto i2 = xa_air_v_inst_at(is, al_fx_add(o, int64_t{2}));
    const auto hv = xa_be_wasm_gd_dst(i0);
    const auto sv = xa_be_wasm_gd_dst(i1);
    const auto c1 = xa_be_wasm_gd_dst(i2);
    const auto a0 = xa_air_inst_args(i0);
    const auto a1 = xa_air_inst_args(i1);
    const auto a2 = xa_air_inst_args(i2);
    const auto ta = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "br")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
    if (al_truthy(rf_ok) &&
      al_truthy(hv) &&
      al_truthy(sv) &&
      al_truthy(c1) &&
      al_equal(al_get(uc, hv), int64_t{1}) &&
      al_equal(al_get(uc, sv), int64_t{1}) &&
      al_equal(al_get(uc, c1), int64_t{1}) &&
      al_equal(al_str(xa_air_inst_op(i0)), "l.load") &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a0)), "i64") &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a0)), rfd) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{2}, a0)), int64_t{-5}) &&
      al_equal(al_str(xa_air_inst_op(i1)), "l.and") &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a1)), hv) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a1)), int64_t{248}) &&
      al_equal(al_str(xa_air_inst_op(i2)), "l.eq") &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a2)), sv) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a2)), al_sym("imm-i")) &&
      (xa_list_len(ta) == int64_t{3}) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ta)), c1) &&
      al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, ta))) &&
      al_equal(al_nth(int64_t{1}, al_nth(int64_t{2}, ta)), err)) {
      return al_cons(xa_air_v_op_arg1(al_nth(int64_t{1}, a2)), al_nth(int64_t{1}, al_nth(int64_t{1}, ta)));
    } else {
      return nullptr;
    }
  }
}

/// Return canonical string key for a non-float `h.const` operand, or nil if unsupported.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_const_op_key(auto op) {
  const auto tg = xa_air_v_op_tag(op);
  if (al_eq(tg, al_sym("imm-i"))) {
    return al_cat("i:", al_str(xa_air_v_op_arg1(op)));
  } else if (al_eq(tg, al_sym("imm-data"))) {
    return al_cat("d:", al_str(xa_air_v_op_arg1(op)));
  } else if (al_eq(tg, al_sym("imm-sym"))) {
    return al_cat("s:", al_str(xa_air_v_op_arg1(op)));
  } else if (al_eq(tg, al_sym("imm-nil"))) {
    return "nil";
  } else if (al_eq(tg, al_sym("imm-t"))) {
    return "t";
  } else {
    return nullptr;
  }
}

/// Collect `h.const` keys across `insts[i..end-1]` into map `cm`; return `cm` or nil if any inst is non-const.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_collect_hconsts(auto insts, auto i, auto end, auto cm) {
  if (i >= end) {
    return cm;
  } else {
    const auto ins = xa_air_v_inst_at(insts, i);
    const auto dn = xa_be_wasm_gd_dst(ins);
    const auto a = xa_air_inst_args(ins);
    const auto k = [&]() -> AlVal {
      if (al_truthy(dn) &&
        al_equal(al_str(xa_air_inst_op(ins)), "h.const") &&
        (xa_list_len(a) == int64_t{1})) {
        return xa_be_wasm_gd_const_op_key(al_head(a));
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(k)) {
      return nullptr;
    } else {
      return xa_be_wasm_gd_collect_hconsts(insts, al_fx_add(i, int64_t{1}), end, al_put(cm, dn, k));
    }
  }
}

/// Join const-map keys for every `(var d)` operand in `ops`, returning joined string or nil if any operand is non-const.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_join_const_args(auto ops, auto cm, auto acc) {
  if (al_is_null(ops)) {
    return acc;
  } else {
    const auto op = al_head(ops);
    const auto k = al_if(al_eq(xa_air_v_op_tag(op), al_sym("var")), [&]() { return al_get(cm, xa_air_v_op_arg1(op)); }, [&]() { return nullptr; });
    if (al_is_null(k)) {
      return nullptr;
    } else {
      return xa_be_wasm_gd_join_const_args(al_tail(ops), cm, al_cat(acc, al_cat(",", k)));
    }
  }
}

/// Return canonical key for a 0-param pure-constant `(ret (var rv))` block (direct const or `rt_b_cons`/`rt_alloc_vec*`), else nil.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_const_ret_key(auto b) {
  const auto tm = xa_air_blk_term(b);
  const auto is = xa_air_blk_insts(b);
  const auto ni = xa_air_v_ninsts(is);
  const auto ta = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "ret")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
  const auto rv = al_if(((xa_list_len(ta) == int64_t{1}) && al_eq(xa_air_v_op_tag(al_head(ta)), al_sym("var"))), [&]() { return xa_air_v_op_arg1(al_head(ta)); }, [&]() { return nullptr; });
  if (al_is_null(rv) || (ni <= int64_t{0}) || (ni > int64_t{9})) {
    return nullptr;
  } else if (ni == int64_t{1}) {
    const auto cm = xa_be_wasm_gd_collect_hconsts(is, int64_t{0}, int64_t{1}, AlMap{});
    if ((!al_is_null(cm)) && (!(al_is_null(al_get(cm, rv))))) {
      return al_cat("cret:", al_get(cm, rv));
    } else {
      return nullptr;
    }
  } else {
    const auto cm = xa_be_wasm_gd_collect_hconsts(is, int64_t{0}, al_fx_sub(ni, int64_t{1}), AlMap{});
    const auto last = al_if(al_is_null(cm), [&]() { return nullptr; }, [&]() { return xa_air_v_inst_at(is, al_fx_sub(ni, int64_t{1})); });
    const auto la = al_if(al_is_null(last), [&]() { return nullptr; }, [&]() { return xa_air_inst_args(last); });
    const auto rnm = [&]() -> AlVal {
      if ((!al_is_null(last)) &&
        al_equal(xa_be_wasm_gd_dst(last), rv) &&
        al_equal(al_str(xa_air_inst_op(last)), "call.rt") &&
        al_is_pair(la) &&
        al_eq(xa_air_v_op_tag(al_head(la)), al_sym("imm-sym"))) {
        return al_str(xa_air_v_op_arg1(al_head(la)));
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(rnm) ||
      ((!(al_equal(rnm, "rt_b_cons"))) && (!(al_string_eq_at(rnm, int64_t{0}, "rt_alloc_vec"))))) {
      return nullptr;
    } else {
      const auto ak = xa_be_wasm_gd_join_const_args(al_tail(la), cm, "");
      if (al_is_null(ak)) {
        return nullptr;
      } else {
        return al_cat("calret:", al_cat(rnm, ak));
      }
    }
  }
}

/// Return canonical signature key for a 0-param cold trap or pure-constant return block `b`, or nil if not deduplicable.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_trap_key(auto b) {
  if (al_is_pair(xa_air_blk_params(b)) ||
    al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b), "handler"))) {
    return nullptr;
  } else {
    const auto es = xa_be_wasm_gd_err_str(b);
    if (!al_is_null(es)) {
      return al_cat("ustr:", al_str(es));
    } else {
      const auto tm = xa_air_blk_term(b);
      if ((xa_air_v_ninsts(xa_air_blk_insts(b)) == int64_t{0}) &&
        (!al_is_null(tm)) &&
        al_equal(al_str(xa_air_term_op(tm)), "trap") &&
        (xa_list_len(xa_air_term_args(tm)) == int64_t{1})) {
        return al_cat("trap:", al_str(xa_air_v_op_arg1(al_head(xa_air_term_args(tm)))));
      } else {
        return xa_be_wasm_gd_const_ret_key(b);
      }
    }
  }
}

/// Build redirect map `redir` scanning from `bi` down to 0 so the canonical trap block is always the highest-index copy.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_trap_redir(auto blks, auto bi, auto entry, auto seen, auto redir) {
  if (bi < int64_t{0}) {
    return redir;
  } else {
    const auto b = xa_air_v_blk_at(blks, bi);
    const auto bn = xa_air_blk_name(b);
    const auto k = al_if(al_equal(bn, entry), [&]() { return nullptr; }, [&]() { return xa_be_wasm_gd_trap_key(b); });
    if (al_is_null(k)) {
      return xa_be_wasm_gd_trap_redir(blks, al_fx_sub(bi, int64_t{1}), entry, seen, redir);
    } else {
      const auto c = al_get(seen, k);
      if (al_is_null(c)) {
        return xa_be_wasm_gd_trap_redir(
          blks,
          al_fx_sub(bi, int64_t{1}),
          entry,
          al_put(seen, k, bn),
          redir
        );
      } else {
        return xa_be_wasm_gd_trap_redir(
          blks,
          al_fx_sub(bi, int64_t{1}),
          entry,
          seen,
          al_put(redir, bn, c)
        );
      }
    }
  }
}

/// Rewrite `(blk-ref tgt args)` targets in operand list `ops` using redirect map `redir`.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_rew_ops(auto ops, auto redir, auto acc) {
  if (al_is_null(ops)) {
    return al_reverse(acc);
  } else {
    const auto x = al_head(ops);
    return xa_be_wasm_gd_rew_ops(
      al_tail(ops),
      redir,
      al_cons([&]() -> AlVal {
        if (al_is_pair(x) && al_eq(al_head(x), al_sym("blk-ref"))) {
          const auto r = al_get(redir, al_nth(int64_t{1}, x));
          if (al_is_null(r)) {
            return x;
          } else {
            return al_list(al_sym("blk-ref"), r, al_nth(int64_t{2}, x));
          }
        } else {
          return x;
        }
      }(), acc)
    );
  }
}

/// Apply trap-block redirect map `redir` to terminators of `blks[bi..nb-1]`.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_apply_redir(auto blks, auto bi, auto nb, auto redir, auto acc) {
  if (bi >= nb) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    const auto b = xa_air_v_blk_at(blks, bi);
    const auto tm = xa_air_blk_term(b);
    return xa_be_wasm_gd_apply_redir(
      blks,
      al_fx_add(bi, int64_t{1}),
      nb,
      redir,
      al_cons([&]() -> AlVal {
        if (al_is_null(tm)) {
          return b;
        } else {
          return xa_air_mk_blk(
            xa_air_blk_id(b),
            xa_air_blk_name(b),
            xa_air_blk_params(b),
            xa_air_blk_insts(b),
            xa_air_mk_term(
              xa_air_term_op(tm),
              xa_be_wasm_gd_rew_ops(xa_air_term_args(tm), redir, nullptr),
              xa_air_term_src(tm),
              xa_air_term_attrs(tm)
            ),
            xa_air_blk_attrs(b)
          );
        }
      }(), acc)
    );
  }
}

/// Merge linear jump chain starting from `head-b` (currently at `cur-b`) into `(cons merged-blk consumed-set)`.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_merge_chain(auto head_b, auto cur_b, auto entry, auto bmap, auto in_cnt, auto emitted, auto consumed, auto irev) {
  const auto tm = xa_air_blk_term(cur_b);
  const auto ta = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "jump")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
  const auto tn = [&]() -> AlVal {
    if ((xa_list_len(ta) == int64_t{1}) &&
      al_eq(al_head(al_head(ta)), al_sym("blk-ref")) &&
      al_is_null(al_nth(int64_t{2}, al_head(ta)))) {
      return al_nth(int64_t{1}, al_head(ta));
    } else {
      return nullptr;
    }
  }();
  const auto tb = [&]() -> AlVal {
    if ((!al_is_null(tn)) &&
      (!(al_equal(tn, entry))) &&
      (!(al_equal(tn, xa_air_blk_name(cur_b)))) &&
      (!(al_equal(tn, xa_air_blk_name(head_b)))) &&
      al_is_null(al_get(emitted, tn)) &&
      al_is_null(al_get(consumed, tn)) &&
      al_equal(al_get(in_cnt, tn), int64_t{1})) {
      return al_get(bmap, tn);
    } else {
      return nullptr;
    }
  }();
  if ((!al_is_null(tb)) &&
    al_is_null(xa_air_blk_params(tb)) &&
    (!(al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(tb), "handler"))))) {
    const auto tis = xa_air_blk_insts(tb);
    const auto irev1 = xa_be_wasm_gd_prefix_rev(tis, int64_t{0}, xa_air_v_ninsts(tis), irev);
    return xa_be_wasm_gd_merge_chain(
      head_b,
      tb,
      entry,
      bmap,
      in_cnt,
      emitted,
      al_put(consumed, tn, true),
      irev1
    );
  } else {
    return al_cons(xa_air_mk_blk(
      xa_air_blk_id(head_b),
      xa_air_blk_name(head_b),
      xa_air_blk_params(head_b),
      xa_air_list_to_vec(al_reverse(irev)),
      tm,
      xa_air_blk_attrs(head_b)
    ), consumed);
  }
}

/// Filter `blks[bi..nb-1]` to reachable non-consumed blocks and merge single-predecessor jump chains.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_prune_merge(auto blks, auto bi, auto nb, auto entry, auto reach, auto bmap, auto in_cnt, auto emitted, auto consumed, auto acc) {
  if (bi >= nb) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    const auto b = xa_air_v_blk_at(blks, bi);
    const auto bn = xa_air_blk_name(b);
    if (al_is_null(al_get(reach, bn)) || (!(al_is_null(al_get(consumed, bn))))) {
      return xa_be_wasm_gd_prune_merge(
        blks,
        al_fx_add(bi, int64_t{1}),
        nb,
        entry,
        reach,
        bmap,
        in_cnt,
        emitted,
        consumed,
        acc
      );
    } else {
      const auto is = xa_air_blk_insts(b);
      const auto pr = xa_be_wasm_gd_merge_chain(
        b,
        b,
        entry,
        bmap,
        in_cnt,
        al_put(emitted, bn, true),
        consumed,
        xa_be_wasm_gd_prefix_rev(is, int64_t{0}, xa_air_v_ninsts(is), nullptr)
      );
      return xa_be_wasm_gd_prune_merge(
        blks,
        al_fx_add(bi, int64_t{1}),
        nb,
        entry,
        reach,
        bmap,
        in_cnt,
        al_put(emitted, bn, true),
        al_tail(pr),
        al_cons(al_head(pr), acc)
      );
    }
  }
}

/// Collapse 2-arm 1-field ADT `match` (`l.val.bits vlen; l.ge 8 -> rt_wasm_vref0 -> ==t0/==16 | ==t1/==16`)
/// into one `rt_wasm_match_adt2` call across `blks[bi..nb-1]`.
// local
[[nodiscard]] AlVal xa_be_wasm_gd_match2_blks(auto blks, auto bi, auto nb, auto bmap, auto uc, auto vt, auto nid, auto acc) {
  if (bi >= nb) {
    return al_list(xa_air_list_to_vec(al_reverse(acc)), vt, nid);
  } else {
    const auto b = xa_air_v_blk_at(blks, bi);
    const auto is = xa_air_blk_insts(b);
    const auto ni = xa_air_v_ninsts(is);
    const auto tm = xa_air_blk_term(b);
    const auto ta = al_if(((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "br")), [&]() { return xa_air_term_args(tm); }, [&]() { return nullptr; });
    const auto m2 = [&]() -> AlVal {
      if ((ni >= int64_t{2}) &&
        (xa_list_len(ta) == int64_t{3}) &&
        al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, ta))) &&
        al_is_null(al_nth(int64_t{2}, al_nth(int64_t{2}, ta)))) {
        const auto i0 = xa_air_v_inst_at(is, al_fx_sub(ni, int64_t{2}));
        const auto i1 = xa_air_v_inst_at(is, al_fx_sub(ni, int64_t{1}));
        const auto lb = xa_be_wasm_gd_dst(i0);
        const auto c0 = xa_be_wasm_gd_dst(i1);
        const auto a0 = xa_air_inst_args(i0);
        const auto a1 = xa_air_inst_args(i1);
        const auto rt0 = xa_be_wasm_dm_rt_jump(al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{1}, ta))));
        const auto mf = xa_be_wasm_gd_err_str(al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{2}, ta))));
        const auto bt = [&]() -> AlVal {
          if (al_truthy(lb) &&
            al_truthy(c0) &&
            al_truthy(rt0) &&
            al_truthy(mf) &&
            al_equal(al_get(uc, lb), int64_t{3}) &&
            al_equal(al_get(uc, c0), int64_t{1}) &&
            al_equal(al_str(xa_air_inst_op(i0)), "l.val.bits") &&
            al_eq(xa_air_v_op_tag(al_head(a0)), al_sym("var")) &&
            al_equal(al_str(xa_air_inst_op(i1)), "l.ge") &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a1)), lb) &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a1)), int64_t{8}) &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, ta)), c0) &&
            al_equal(al_nth(int64_t{0}, rt0), "rt_wasm_vref0") &&
            (xa_list_len(al_nth(int64_t{1}, rt0)) == int64_t{1}) &&
            al_is_null(al_nth(int64_t{3}, rt0))) {
            return al_get(bmap, al_nth(int64_t{2}, rt0));
          } else {
            return nullptr;
          }
        }();
        if ((!al_is_null(bt)) &&
          (xa_list_len(xa_air_blk_params(bt)) == int64_t{1}) &&
          (xa_air_v_ninsts(xa_air_blk_insts(bt)) == int64_t{2}) &&
          al_equal(al_str(xa_air_term_op(xa_air_blk_term(bt))), "br")) {
          const auto tis = xa_air_blk_insts(bt);
          const auto tta = xa_air_term_args(xa_air_blk_term(bt));
          const auto t0 = xa_air_v_inst_at(tis, int64_t{0});
          const auto t1 = xa_air_v_inst_at(tis, int64_t{1});
          const auto eb = xa_be_wasm_gd_dst(t0);
          const auto ce0 = xa_be_wasm_gd_dst(t1);
          const auto ch0 = al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{1}, tta)));
          const auto cx1 = al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{2}, tta)));
          if (al_truthy(eb) &&
            al_truthy(ce0) &&
            al_equal(al_get(uc, eb), int64_t{2}) &&
            al_equal(al_get(uc, ce0), int64_t{1}) &&
            al_equal(al_str(xa_air_inst_op(t0)), "l.val.bits") &&
            al_equal(xa_air_v_op_arg1(al_head(xa_air_inst_args(t0))), al_head(al_head(xa_air_blk_params(bt)))) &&
            al_equal(al_str(xa_air_inst_op(t1)), "l.eq") &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, xa_air_inst_args(t1))), eb) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, xa_air_inst_args(t1))), al_sym("imm-i")) &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, tta)), ce0) &&
            al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, tta))) &&
            al_is_null(al_nth(int64_t{2}, al_nth(int64_t{2}, tta))) &&
            (!al_is_null(ch0)) &&
            al_is_null(xa_air_blk_params(ch0)) &&
            (xa_air_v_ninsts(xa_air_blk_insts(ch0)) == int64_t{1}) &&
            al_equal(al_str(xa_air_term_op(xa_air_blk_term(ch0))), "br") &&
            (!al_is_null(cx1)) &&
            al_is_null(xa_air_blk_params(cx1)) &&
            (xa_air_v_ninsts(xa_air_blk_insts(cx1)) == int64_t{1}) &&
            al_equal(al_str(xa_air_term_op(xa_air_blk_term(cx1))), "br")) {
            const auto ci0 = xa_air_v_inst_at(xa_air_blk_insts(ch0), int64_t{0});
            const auto cta0 = xa_air_term_args(xa_air_blk_term(ch0));
            const auto xi1 = xa_air_v_inst_at(xa_air_blk_insts(cx1), int64_t{0});
            const auto xta1 = xa_air_term_args(xa_air_blk_term(cx1));
            const auto ch1 = al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{1}, xta1)));
            const auto ma0 = xa_be_wasm_gd_err_str(al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{2}, cta0))));
            if (al_truthy(ma0) &&
              al_equal(al_str(xa_air_inst_op(ci0)), "l.eq") &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, xa_air_inst_args(ci0))), lb) &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, xa_air_inst_args(ci0))), int64_t{16}) &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, cta0)), xa_be_wasm_gd_dst(ci0)) &&
              al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, cta0))) &&
              al_equal(al_str(xa_air_inst_op(xi1)), "l.eq") &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, xa_air_inst_args(xi1))), eb) &&
              al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, xa_air_inst_args(xi1))), al_sym("imm-i")) &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, xta1)), xa_be_wasm_gd_dst(xi1)) &&
              al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, xta1))) &&
              al_equal(al_nth(int64_t{1}, al_nth(int64_t{2}, xta1)), al_nth(int64_t{1}, al_nth(int64_t{2}, ta))) &&
              (!al_is_null(ch1)) &&
              al_is_null(xa_air_blk_params(ch1)) &&
              (xa_air_v_ninsts(xa_air_blk_insts(ch1)) == int64_t{1}) &&
              al_equal(al_str(xa_air_term_op(xa_air_blk_term(ch1))), "br")) {
              const auto ci1 = xa_air_v_inst_at(xa_air_blk_insts(ch1), int64_t{0});
              const auto cta1 = xa_air_term_args(xa_air_blk_term(ch1));
              const auto ma1 = xa_be_wasm_gd_err_str(al_get(bmap, al_nth(int64_t{1}, al_nth(int64_t{2}, cta1))));
              if (al_equal(ma1, ma0) &&
                al_equal(al_str(xa_air_inst_op(ci1)), "l.eq") &&
                al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, xa_air_inst_args(ci1))), lb) &&
                al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, xa_air_inst_args(ci1))), int64_t{16}) &&
                al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, cta1)), xa_be_wasm_gd_dst(ci1)) &&
                al_is_null(al_nth(int64_t{2}, al_nth(int64_t{1}, cta1)))) {
                return al_list(
                  al_head(al_nth(int64_t{1}, rt0)),
                  al_head(a0),
                  xa_air_v_op_arg1(al_nth(int64_t{1}, xa_air_inst_args(t1))),
                  xa_air_v_op_arg1(al_nth(int64_t{1}, xa_air_inst_args(xi1))),
                  ma0,
                  mf,
                  al_nth(int64_t{1}, al_nth(int64_t{1}, cta0)),
                  al_nth(int64_t{1}, al_nth(int64_t{1}, cta1))
                );
              } else {
                return nullptr;
              }
            } else {
              return nullptr;
            }
          } else {
            return nullptr;
          }
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(m2)) {
      return xa_be_wasm_gd_match2_blks(
        blks,
        al_fx_add(bi, int64_t{1}),
        nb,
        bmap,
        uc,
        vt,
        nid,
        al_cons(b, acc)
      );
    } else {
      const auto tsrc = xa_air_term_src(tm);
      const auto vma = al_cat("__wm2a_", al_str(nid));
      const auto vmf = al_cat("__wm2f_", al_str(nid));
      const auto vr = al_cat("__wm2r_", al_str(nid));
      const auto vc = al_cat("__wm2c_", al_str(nid));
      const auto p0 = xa_be_wasm_gd_prefix_rev(is, int64_t{0}, al_fx_sub(ni, int64_t{2}), nullptr);
      const auto p1 = al_cons(xa_air_mk_inst(
        al_list(al_list(vc, "b1")),
        "l.ne",
        al_list(al_list(al_sym("var"), vr), al_list(al_sym("imm-i"), int64_t{0})),
        nullptr,
        tsrc,
        nullptr
      ), al_cons(xa_air_mk_inst(
        al_list(al_list(vr, "i64")),
        "call.rt",
        al_list(
          al_list(al_sym("imm-sym"), "rt_wasm_match_adt2"),
          al_nth(int64_t{0}, m2),
          al_nth(int64_t{1}, m2),
          al_list(al_sym("imm-i"), al_nth(int64_t{2}, m2)),
          al_list(al_sym("imm-i"), al_nth(int64_t{3}, m2)),
          al_list(al_sym("var"), vma),
          al_list(al_sym("var"), vmf)
        ),
        nullptr,
        tsrc,
        nullptr
      ), al_cons(xa_air_mk_inst(
        al_list(al_list(vmf, "val")),
        "h.const",
        al_list(al_list(al_sym("imm-data"), al_nth(int64_t{5}, m2))),
        nullptr,
        tsrc,
        nullptr
      ), al_cons(xa_air_mk_inst(
        al_list(al_list(vma, "val")),
        "h.const",
        al_list(al_list(al_sym("imm-data"), al_nth(int64_t{4}, m2))),
        nullptr,
        tsrc,
        nullptr
      ), p0))));
      const auto vt1 = al_put(al_put(al_put(al_put(vt, vma, al_list(vma, "val", nullptr)), vmf, al_list(vmf, "val", nullptr)), vr, al_list(vr, "i64", nullptr)), vc, al_list(vc, "b1", nullptr));
      return xa_be_wasm_gd_match2_blks(
        blks,
        al_fx_add(bi, int64_t{1}),
        nb,
        bmap,
        uc,
        vt1,
        al_fx_add(nid, int64_t{1}),
        al_cons(xa_air_mk_blk(
          xa_air_blk_id(b),
          xa_air_blk_name(b),
          xa_air_blk_params(b),
          xa_air_list_to_vec(al_reverse(p1)),
          xa_air_mk_term(
            "br",
            al_list(
              al_list(al_sym("var"), vc),
              al_list(al_sym("blk-ref"), al_nth(int64_t{6}, m2), nullptr),
              al_list(al_sym("blk-ref"), al_nth(int64_t{7}, m2), nullptr)
            ),
            tsrc,
            nullptr
          ),
          xa_air_blk_attrs(b)
        ), acc)
      );
    }
  }
}

/// Run guard/alloc outlining, 2-arm ADT match outlining, cold-trap/const-ret dedup, and jump-chain merging on `fn`.
// local
[[nodiscard]] AlVal xa_be_wasm_diet_guards_fn(auto fn, auto dm) {
  const auto blks0 = xa_air_fn_blocks(fn);
  const auto nb0 = xa_air_v_nblks(blks0);
  if (nb0 <= int64_t{0}) {
    return fn;
  } else {
    const auto sc = xa_be_wasm_gd_scan_blks(blks0, int64_t{0}, nb0, AlMap{}, AlMap{});
    const auto vt0 = [&]() -> AlVal {
      const auto v = xa_air_fn_valtbl(fn);
      if (al_is_null(v)) {
        return AlMap{};
      } else {
        return v;
      }
    }();
    const auto ol = xa_be_wasm_gd_outline_blks(
      blks0,
      int64_t{0},
      nb0,
      al_head(sc),
      al_tail(sc),
      dm,
      vt0,
      int64_t{0},
      nullptr
    );
    const auto blks1 = al_nth(int64_t{0}, ol);
    const auto vt1 = al_nth(int64_t{1}, ol);
    const auto entry = xa_air_blk_name(xa_air_v_blk_at(blks1, int64_t{0}));
    const auto redir = xa_be_wasm_gd_trap_redir(blks1, al_fx_sub(nb0, int64_t{1}), entry, AlMap{}, AlMap{});
    const auto blks2 = al_if((al_len(redir) == int64_t{0}), [&]() { return blks1; }, [&]() { return xa_be_wasm_gd_apply_redir(blks1, int64_t{0}, nb0, redir, nullptr); });
    const auto st = xa_be_wasm_sf_blks(blks2, int64_t{0}, nb0, nullptr, AlMap{}, AlMap{}, AlMap{}, AlMap{});
    const auto reach = xa_be_wasm_cfg_reach(al_list(entry), AlMap{}, al_nth(int64_t{3}, st));
    const auto rcfg = xa_be_wasm_build_reach_cfg(
      blks2,
      int64_t{0},
      nb0,
      reach,
      al_nth(int64_t{3}, st),
      AlMap{},
      AlMap{},
      AlMap{}
    );
    const auto blks3 = xa_be_wasm_gd_prune_merge(
      blks2,
      int64_t{0},
      nb0,
      entry,
      reach,
      al_nth(int64_t{2}, st),
      al_nth(int64_t{0}, rcfg),
      AlMap{},
      AlMap{},
      nullptr
    );
    const auto nb3 = xa_air_v_nblks(blks3);
    const auto sc3 = xa_be_wasm_gd_scan_blks(blks3, int64_t{0}, nb3, AlMap{}, AlMap{});
    const auto m2r = xa_be_wasm_gd_match2_blks(
      blks3,
      int64_t{0},
      nb3,
      al_head(sc3),
      al_tail(sc3),
      vt1,
      int64_t{0},
      nullptr
    );
    const auto blks4 = al_nth(int64_t{0}, m2r);
    const auto vt2 = al_nth(int64_t{1}, m2r);
    const auto blks5 = [&]() -> AlVal {
      if (al_nth(int64_t{2}, m2r) == int64_t{0}) {
        return blks4;
      } else {
        const auto st4 = xa_be_wasm_sf_blks(blks4, int64_t{0}, nb3, nullptr, AlMap{}, AlMap{}, AlMap{}, AlMap{});
        const auto r4 = xa_be_wasm_cfg_reach(al_list(entry), AlMap{}, al_nth(int64_t{3}, st4));
        const auto rc4 = xa_be_wasm_build_reach_cfg(
          blks4,
          int64_t{0},
          nb3,
          r4,
          al_nth(int64_t{3}, st4),
          AlMap{},
          AlMap{},
          AlMap{}
        );
        return xa_be_wasm_gd_prune_merge(
          blks4,
          int64_t{0},
          nb3,
          entry,
          r4,
          al_nth(int64_t{2}, st4),
          al_nth(int64_t{0}, rc4),
          AlMap{},
          AlMap{},
          nullptr
        );
      }
    }();
    return xa_air_mk_fn(
      xa_air_fn_name(fn),
      xa_air_fn_params(fn),
      xa_air_fn_rets(fn),
      xa_air_fn_effects(fn),
      xa_air_fn_caps(fn),
      blks5,
      vt2,
      xa_air_fn_valord(fn),
      xa_air_fn_blkidx(fn),
      xa_air_fn_attrs(fn)
    );
  }
}

/// Map `xa-be-wasm-diet-guards-fn` over function list `fns`.
// local
[[nodiscard]] AlVal xa_be_wasm_diet_guards_fns(auto fns, auto dm, auto acc) {
  if (al_is_null(fns)) {
    return al_reverse(acc);
  } else {
    return xa_be_wasm_diet_guards_fns(
      al_tail(fns),
      dm,
      al_cons(xa_be_wasm_diet_guards_fn(al_head(fns), dm), acc)
    );
  }
}

/// Apply compact Wasm32 guard/alloc outlining, cold-trap dedup, and jump-chain merging across module `lmod`.
[[nodiscard]] AlVal xa_be_wasm_diet_guards_mod(auto lmod, auto dm) {
  return xa_air_mk_mod(
    xa_air_mod_name(lmod),
    xa_air_mod_data(lmod),
    xa_be_wasm_diet_guards_fns(xa_air_mod_funcs(lmod), dm, nullptr),
    xa_air_mod_attrs(lmod)
  );
}

