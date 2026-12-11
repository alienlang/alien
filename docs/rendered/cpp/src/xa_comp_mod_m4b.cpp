// [Alien pure view (cpp) | 214 fns, 0 structs | 21 effectful]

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
template <typename T> inline bool al_list_empty(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (requires { x.has_value(); *x; }) return !x.has_value() || al_list_empty(*x);
  else if constexpr (!std::is_same_v<D, std::string> &&
                     requires { typename D::value_type; x.empty(); std::declval<D&>().push_back(std::declval<typename D::value_type>()); }) return x.empty();
  else return al_is_null(x);
}
template <typename T> inline bool al_truthy(const T& x) { return !al_is_null(x); }
template <typename R, typename T> inline R al_narrow(T&& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_same_v<D, R>) return static_cast<T&&>(x);
  else if constexpr (std::is_same_v<D, std::nullptr_t>) { (void)x; return R{}; }
  else if constexpr (requires { typename R::value_type; std::declval<const R&>().has_value(); *std::declval<const R&>(); }) {
    if constexpr (requires { x.is_null(); }) return x.is_null() ? R{} : R(al_narrow<typename R::value_type>(static_cast<T&&>(x)));
    else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? R(al_narrow<typename R::value_type>(*x)) : R{};
    else return R(al_narrow<typename R::value_type>(static_cast<T&&>(x)));
  } else if constexpr (requires { x.template try_as<R>(); }) {
    if (const auto* p = x.template try_as<R>()) return *p;
    if constexpr (requires { R(static_cast<T&&>(x)); }) return R(static_cast<T&&>(x));
    else return R{};
  } else if constexpr (requires { R(static_cast<T&&>(x)); }) return R(static_cast<T&&>(x));
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_narrow<R>(*x) : R{};
  else if constexpr (!std::is_pointer_v<D> && requires { static_cast<bool>(x); *x; }) return static_cast<bool>(x) ? al_narrow<R>(*x) : R{};
  else if constexpr (!std::is_same_v<R, std::string> && !std::is_same_v<D, std::string> &&
                     requires { typename R::value_type; std::declval<R&>().push_back(std::declval<typename R::value_type>()); } &&
                     requires { x.begin(); x.end(); x.size(); }) {
    R out;
    if constexpr (requires { out.reserve(x.size()); }) out.reserve(x.size());
    for (const auto& e : x) out.push_back(al_narrow<typename R::value_type>(e));
    return out;
  } else { (void)x; return R{}; }
}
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
template <typename A, typename B> inline auto al_fx_div(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(al_div(a, b)));
  } else { return al_div(a, b); }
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
    return static_cast<double>(a) == static_cast<double>(b);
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
template <typename T> inline int64_t al_int(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_integral_v<D> && !std::is_same_v<D, bool>) return static_cast<int64_t>(x);
  else if constexpr (std::is_floating_point_v<D>) return static_cast<int64_t>(x);
  else if constexpr (std::is_same_v<D, std::string>) return x.empty() ? int64_t{0} : static_cast<int64_t>(std::stoll(x));
  else if constexpr (std::is_same_v<D, AlVal>) return x.is_str() ? (x.sv.empty() ? int64_t{0} : static_cast<int64_t>(std::stoll(x.sv))) : static_cast<int64_t>(x);
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_int(*x) : 0;
  else { (void)x; return 0; }
}
template <typename T> inline double al_f64(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (std::is_arithmetic_v<D> && !std::is_same_v<D, bool>) return static_cast<double>(x);
  else if constexpr (std::is_same_v<D, AlVal>) return static_cast<double>(x);
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() ? al_f64(*x) : 0.0;
  else { (void)x; return 0.0; }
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
template <typename C, typename I> inline auto al_vec_ref(const C& c, const I& i) { return al_at(c, i); }
inline std::vector<int64_t> al_i64_vec_make(int64_t n, int64_t v) { return std::vector<int64_t>(static_cast<std::size_t>(n > 0 ? n : 0), v); }
template <typename C, typename I, typename V> inline C al_vec_set(C c, const I& idx, const V& v) {
  if constexpr (requires { c.size(); c[std::size_t{0}]; typename C::value_type; }) {
    using E = typename C::value_type;
    const int64_t k = al_int(idx);
    if (k >= 0 && k < static_cast<int64_t>(c.size())) {
      if constexpr (std::is_integral_v<E> && !std::is_same_v<E, bool>) c[static_cast<std::size_t>(k)] = static_cast<E>(al_int(v));
      else if constexpr (std::is_floating_point_v<E>) c[static_cast<std::size_t>(k)] = static_cast<E>(al_f64(v));
      else c[static_cast<std::size_t>(k)] = static_cast<E>(v);
    }
  } else { (void)idx; (void)v; }
  return c;
}
template <typename C> inline int64_t al_len(const C& c) {
  using D = std::decay_t<C>;
  if constexpr (requires { c.size(); }) return static_cast<int64_t>(c.size());
  else if constexpr (requires { c.is_str(); requires std::is_same_v<std::decay_t<decltype(c.sv)>, std::string>; }) {
    if (c.is_str()) return static_cast<int64_t>(c.sv.size());
    if (const auto* vp = c.template try_as<std::vector<D>>()) return static_cast<int64_t>(vp->size());
    if (const auto* mp = c.template try_as<std::unordered_map<D, D>>()) return static_cast<int64_t>(mp->size());
    return 0;
  }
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
inline std::string al_string_downcase(std::string s) {
  for (char& c : s) { if (c >= 'A' && c <= 'Z') c = static_cast<char>(c + 32); }
  return s;
}
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }
inline std::string al_bytes_u32(int64_t) { return std::string(4, '\0'); }
inline std::string al_bytes_u64(int64_t) { return std::string(8, '\0'); }
template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }
inline AlVal al_write_file(const std::string&, const std::string&) { return nullptr; }
inline std::vector<AlVal> al_pmap(const AlVal&, const AlVal&) { return {}; }

[[nodiscard]] AlVal xa_qs_fix_ir(auto a0);
[[nodiscard]] AlVal xa_air_m4b_init_program_core(auto qmod0, auto rquos, auto top_fn, auto sst, auto pre_ir);
[[nodiscard]] AlVal xa_air_m4b_export_p(auto cmod, auto nm);
[[nodiscard]] AlVal xa_air_m4b_inline_private(auto names, auto locals, auto exports, auto acc);
[[nodiscard]] AlVal xa_air_m4b_inline_data_ok_p(auto args, auto kinds);
[[nodiscard]] AlVal xa_air_m4b_inline_call_facts(auto sig, auto nrets, auto tret);
[[nodiscard]] AlVal xa_air_m4b_inline_results(auto rets, auto used, auto next, auto acc);
[[nodiscard]] AlVal xa_air_m4b_inline_result_ops(auto dsts, auto acc);
[[nodiscard]] AlVal xa_air_m4b_inline_capfree_p(auto fn, auto fmap);
[[nodiscard]] AlVal xa_air_m4b_inline_clones(auto blks, auto i, auto n, auto acc);
[[nodiscard]] AlVal xa_air_m4b_inline_post_params(auto dsts, auto facts, auto acc);
[[nodiscard]] AlVal xa_air_m4b_inline_air_fns(auto fns, auto candidates, auto thin, auto acc);
[[nodiscard]] AlVal xa_air_m4b_mj_mem_p(auto x, auto xs);
[[nodiscard]] AlVal xa_air_m4b_merge_jumps(auto fn);
[[nodiscard]] AlVal xa_air_mk_lower_tasks(auto chunks, auto idx, auto sigs, auto top_fn, auto pure_clo, auto acc);
[[nodiscard]] AlVal xa_air_m4b_select_rt_raw_indexed(auto u_refs, auto cmod0b, auto uses_jit_p, auto bclo_refs0, auto has_quos_p, auto bclo_tbl, auto index);
[[nodiscard]] AlVal xa_air_m4b_select_rt_raw_prep(auto u_refs, auto cmod0b, auto uses_jit_p, auto bclo_refs0, auto has_quos_p, auto bclo_tbl, auto index, auto prep, auto compact_p);
[[nodiscard]] AlVal xa_air_m4b_select_rt_tmpl_alts(auto index, auto u_refs, auto roots, auto bclo_tbl, auto prep, auto compact_p, auto alts, auto par_p);
[[nodiscard]] AlVal xa_air_m4b_stage2_rt_prep_tbl(auto u_refs, auto cmod0b, auto uses_jit_p, auto bclo_refs0, auto has_quos_p, auto jit_note_p, auto prep, auto compact_p, auto bclo_tbl0);
[[nodiscard]] AlVal xa_air_m4b_stage1_user_mt(auto forms, auto caps_str, auto shk, auto pure, auto o2, auto mt_opts);
[[nodiscard]] AlVal xa_air_m4b_stage1_user_mt_opts(auto forms, auto caps_str, auto shk, auto pure, auto o2, auto mt_opts, auto preempt_p);
[[nodiscard]] AlVal xa_air_m4b_stage1_user_mt_fpc(auto forms, auto caps_str, auto shk, auto pure, auto o2, auto mt_opts, auto preempt_p, auto fp_contract);
[[nodiscard]] AlVal xa_air_m4b_verify_user(auto lmod);
[[nodiscard]] AlVal xa_air_m4b_require_verified(auto res);
[[nodiscard]] AlVal xa_air_m4b_elf_from_prep(auto mod1c, auto mres0, auto o2, auto prof);
[[nodiscard]] AlVal xa_air_m4b_verified_cmod_elf(auto cmod, auto prof);
[[nodiscard]] AlVal xa_air_m4b_overlap_elf(auto mod1c, auto mres0, auto o2, auto prof);
[[nodiscard]] AlVal xa_air_m4b_rt_prep(auto task);
[[nodiscard]] AlVal xa_air_m4b_rt_prep_index(auto task, auto index);
[[nodiscard]] AlVal xa_air_m4b_static_pal_labels(auto pal);
[[nodiscard]] AlVal xa_air_m4b_tag_tasks_loop(auto tasks, auto tag, auto i, auto acc);
[[nodiscard]] AlVal xa_air_m4b_o2_inline_pick(auto cmod, auto plan0, auto top_fn);
[[nodiscard]] AlVal xa_compile_air_m4b_cmod_elf(auto cmod, auto prof);
[[nodiscard]] AlVal xa_compile_air_m4b_cmod_elf_chk(auto cmod, auto prof, auto chk);
[[nodiscard]] AlVal xa_compile_air_m4b_cmod_elf_plan(auto cmod0, auto prof, auto chk);
[[nodiscard]] AlVal xa_air_m4b_finish_hmod(auto cmod0, auto top_fn, auto prof, auto inline_p, auto no_inl, auto hmod);
[[nodiscard]] AlVal xa_air_m4b_finish_hmod_ir(auto cmod0, auto top_fn, auto prof, auto inline_p, auto no_inl, auto hmod, auto verify_ir);
[[nodiscard]] AlVal xa_air_m4b_stage3_verified(auto funcs, auto fn_lbl_map, auto data_map, auto cmod, auto top_fn, auto sst);

/// Smallest cons-cell count shipped as a global-DAG static image; 16 packs medium quoted lists off the startup heap.
[[nodiscard]] AlVal xa_qs_min_cells() {
  return int64_t{16};
}

/// Whether the global static quote DAG totals 64Ki+ cells, the compiler-sized case `xa-qs-prefault-ir` serves.
[[nodiscard]] AlVal xa_qs_prefault_p(auto ncells) {
  return (ncells >= int64_t{65536});
}

/// Count the cons cells of the quoted data on the work stack `stk` while every atom has a static encoding (nil,
/// numbers, strings, symbols); -1 at the first vector or map literal or other value.
[[nodiscard]] AlVal xa_qs_cells_loop(auto stk, auto n) {
  if (al_is_null(stk)) {
    return n;
  } else {
    const auto x = al_head(stk);
    const auto rem = al_tail(stk);
    if (al_is_null(x)) {
      return xa_qs_cells_loop(rem, n);
    } else if (al_is_pair(x)) {
      if (al_truthy(xa_qs_marker_p(al_head(x)))) {
        return int64_t{-1};
      } else {
        return xa_qs_cells_loop(
          al_cons(al_head(x), al_cons(al_tail(x), rem)),
          al_fx_add(n, int64_t{1})
        );
      }
    } else if (al_is_int(x) || al_is_f64(x) || al_is_str(x) || al_is_sym(x)) {
      return xa_qs_cells_loop(rem, n);
    } else {
      return int64_t{-1};
    }
  }
}

/// True when quoted datum `qv` ships as a lazily unpacked static image: an encodable pair of at least
/// `xa-qs-min-cells` cells.
[[nodiscard]] AlVal xa_qs_static_p(auto qv) {
  return (al_is_pair(qv) && (xa_qs_cells_loop(al_list(qv), int64_t{0}) >= xa_qs_min_cells()));
}

/// Static quote slot labels added to the quote list `qs` in front of the pre-compile list `old`.
[[nodiscard]] AlVal xa_qs_new_lbls(auto qs, auto old, auto mod, auto acc) {
  if (al_is_null(qs) || al_eq(qs, old)) {
    return acc;
  } else {
    const auto ent = al_head(qs);
    return xa_qs_new_lbls(
      al_tail(qs),
      old,
      mod,
      al_if(al_truthy(xa_qs_static_p(al_tail(ent))), [&]() { return al_cons(xa_obj_sym("xq_", al_head(ent), mod), acc); }, [&]() { return acc; })
    );
  }
}

/// True when slot label `s` appears in `lbls`.
[[nodiscard]] AlVal xa_qs_lbl_in_p(auto s, auto lbls) {
  if (al_is_null(lbls)) {
    return nullptr;
  } else if (al_equal(s, al_head(lbls))) {
    return true;
  } else {
    return xa_qs_lbl_in_p(s, al_tail(lbls));
  }
}

/// True when an instruction's operand list `ops` references any static quote slot in `lbls`.
[[nodiscard]] AlVal xa_qs_ins_has_p(auto ops, auto lbls) {
  if (!al_is_pair(ops)) {
    return nullptr;
  } else if (al_is_str(al_head(ops)) && al_truthy(xa_qs_lbl_in_p(al_head(ops), lbls))) {
    return true;
  } else {
    return xa_qs_ins_has_p(al_tail(ops), lbls);
  }
}

/// Rewrite one function's final IR so every instruction touching a static quote slot first runs `call xa_qs_chk`,
/// which leaves the flags and all registers intact.
[[nodiscard]] AlVal xa_qs_rewrite_ir(auto ir, auto lbls, auto acc) {
  if (al_is_null(ir)) {
    return al_reverse(acc);
  } else {
    const auto ins = al_head(ir);
    const auto hit = al_and(al_is_pair(ins), [&]() -> AlVal { return xa_qs_ins_has_p(al_tail(ins), lbls); });
    return xa_qs_rewrite_ir(
      al_tail(ir),
      lbls,
      al_cons(ins, al_if(al_truthy(hit), [&]() { return al_cons(al_list(int64_t{9}, "xa_qs_chk"), acc); }, [&]() { return acc; }))
    );
  }
}

/// Resolve non-pair, non-nil, non-small-fixnum atom `x` to `(list lbl tag qmod1 wide-m1 wide-rev1 nwide1)` for `xa-qs-hc-u`.
// local
[[nodiscard]] AlVal xa_qs_atom_info(auto x, auto qmod, auto wide_m, auto wide_rev, auto nwide) {
  if (al_is_f64(x)) {
    const auto pr = xa_cmod_add_quote(x, qmod);
    return al_list(
      xa_obj_sym("xq_", al_head(pr), al_tail(pr)),
      int64_t{2},
      al_tail(pr),
      wide_m,
      wide_rev,
      nwide
    );
  } else if (al_is_int(x)) {
    if (al_truthy(xa_fixnum_fits(x))) {
      const auto hit = al_get(wide_m, x);
      if (!al_is_null(hit)) {
        return al_list(hit, int64_t{2}, qmod, wide_m, wide_rev, nwide);
      } else {
        const auto lbl = xa_obj_sym("xqw_", nwide, qmod);
        return al_list(
          lbl,
          int64_t{2},
          qmod,
          al_put(wide_m, x, lbl),
          al_cons(al_cons(lbl, (x * int64_t{8})), wide_rev),
          al_fx_add(nwide, int64_t{1})
        );
      }
    } else {
      const auto pr = xa_cmod_intern_big(al_str(x), qmod);
      return al_list(
        xa_obj_sym("xbig_", al_head(pr), al_tail(pr)),
        int64_t{2},
        al_tail(pr),
        wide_m,
        wide_rev,
        nwide
      );
    }
  } else if (al_is_str(x)) {
    if (al_len(x) == int64_t{0}) {
      return al_list("rt_val_empty_str", int64_t{2}, qmod, wide_m, wide_rev, nwide);
    } else {
      const auto pr = xa_cmod_intern_str(x, qmod);
      return al_list(
        xa_obj_sym("xstr_", al_head(pr), al_tail(pr)),
        int64_t{4},
        al_tail(pr),
        wide_m,
        wide_rev,
        nwide
      );
    }
  } else {
    const auto low = al_string_downcase(al_str(x));
    if (al_equal(low, "t")) {
      return al_list("rt_val_t", int64_t{2}, qmod, wide_m, wide_rev, nwide);
    } else {
      const auto pr = xa_cmod_intern_sym(low, qmod);
      return al_list(
        xa_obj_sym("xsym_", al_head(pr), al_tail(pr)),
        int64_t{2},
        al_tail(pr),
        wide_m,
        wide_rev,
        nwide
      );
    }
  }
}

/// Little-endian 8-byte image word for wide fixnum `w` (may exceed fixnum range, split into two 32-bit halves).
[[nodiscard]] AlVal xa_qs_word_bytes(auto w) {
  if ((w >= int64_t{-1152921504606846976LL}) && (w <= int64_t{1152921504606846975LL})) {
    return al_bytes_u64(w);
  } else {
    const auto lo = al_mod(w, int64_t{4294967296LL});
    const auto hi = al_mod(al_div((w - lo), int64_t{4294967296LL}), int64_t{4294967296LL});
    return al_bytes_concat(al_list(al_bytes_u32(lo), al_bytes_u32(hi)));
  }
}

/// Append packed 8-byte little-endian `[car-w LE32][cdr-w LE32]` onto reversed chunk list `acc`.
// local
[[nodiscard]] AlVal xa_qs_push_cell(auto car_w, auto cdr_w, auto acc) {
  if (cdr_w < int64_t{268435456}) {
    return al_cons(al_bytes_u64((car_w | al_shl(cdr_w, int64_t{32}))), acc);
  } else {
    return al_cons(al_bytes_u32(cdr_w), al_cons(al_bytes_u32(car_w), acc));
  }
}

/// Fused in-place `!map`/`!vec` bottom-up DAG hash-conser for static quotes using unique `(vec)` sentinel `mark`
/// (collision-free since `xa-qs-static-p` rejects vectors), eliminating per-pair vector/HAMT copies and tag conses.
// local
// !unique: src_m: !map, hc_f: !map, hc_s: !map, misc: !vec
[[nodiscard]] AlVal xa_qs_hc_u(auto sq, auto roots_rev, auto qid, auto stk, auto w_stk, auto mark, AlMap src_m, AlMap hc_f, AlMap hc_s, std::vector<AlVal> misc, auto bytes_rev, int64_t ncells) {
  if (al_is_null(stk)) {
    const auto roots1 = al_cons(al_cons(qid, al_shr(al_head(w_stk), int64_t{3})), roots_rev);
    if (al_is_null(sq)) {
      return std::vector<AlVal>{
        al_reverse(roots1),
        std::vector<AlVal>{
          al_at_c<0>(misc),
          src_m,
          al_at_c<1>(misc),
          al_at_c<2>(misc),
          al_at_c<3>(misc),
          al_at_c<4>(misc),
          al_at_c<5>(misc),
          hc_f,
          hc_s,
          bytes_rev,
          ncells,
        },
      };
    } else {
      const auto ent = al_head(sq);
      return xa_qs_hc_u(
        al_tail(sq),
        roots1,
        al_head(ent),
        al_list(al_tail(ent)),
        nullptr,
        mark,
        src_m,
        hc_f,
        hc_s,
        misc,
        bytes_rev,
        ncells
      );
    }
  } else {
    const auto top = al_head(stk);
    const auto rem = al_tail(stk);
    if (al_eq(top, mark)) {
      const auto cdr_w = al_head(w_stk);
      const auto w1 = al_tail(w_stk);
      const auto car_w = al_head(w1);
      const auto w2 = al_tail(w1);
      const auto fast_p = ((car_w < int64_t{1073741824}) && (cdr_w < int64_t{1073741824}));
      const auto k = al_if(al_truthy(fast_p), [&]() { return (al_shl(car_w, int64_t{30}) | cdr_w); }, [&]() { return ((car_w * int64_t{4294967296LL}) + cdr_w); });
      const auto hit = al_if(al_truthy(fast_p), [&]() { return al_get(hc_f, k); }, [&]() { return al_get(hc_s, k); });
      if (!al_is_null(hit)) {
        return xa_qs_hc_u(
          sq,
          roots_rev,
          qid,
          rem,
          al_cons((al_shl(hit, int64_t{3}) | int64_t{1}), w2),
          mark,
          src_m,
          hc_f,
          hc_s,
          misc,
          bytes_rev,
          ncells
        );
      } else {
        [[maybe_unused]] const auto _chk = [&]() -> AlVal {
          if (ncells >= int64_t{536870912}) {
            throw std::runtime_error(al_str("xa-qs-intern-pair: DAG cell index overflow"));
          } else {
            return nullptr;
          }
        }();
        return xa_qs_hc_u(
          sq,
          roots_rev,
          qid,
          rem,
          al_cons((al_shl(ncells, int64_t{3}) | int64_t{1}), w2),
          mark,
          src_m,
          al_if(al_truthy(fast_p), [&]() { return al_put(hc_f, k, ncells); }, [&]() { return hc_f; }),
          al_if(al_truthy(fast_p), [&]() { return hc_s; }, [&]() { return al_put(hc_s, k, ncells); }),
          misc,
          xa_qs_push_cell(car_w, cdr_w, bytes_rev),
          al_fx_add(ncells, int64_t{1})
        );
      }
    } else if (al_is_pair(top)) {
      return xa_qs_hc_u(
        sq,
        roots_rev,
        qid,
        al_cons(al_head(top), al_cons(al_tail(top), al_cons(mark, rem))),
        w_stk,
        mark,
        src_m,
        hc_f,
        hc_s,
        misc,
        bytes_rev,
        ncells
      );
    } else if (al_is_null(top)) {
      return xa_qs_hc_u(
        sq,
        roots_rev,
        qid,
        rem,
        al_cons(int64_t{7}, w_stk),
        mark,
        src_m,
        hc_f,
        hc_s,
        misc,
        bytes_rev,
        ncells
      );
    } else if (al_is_int(top) &&
      (!al_is_f64(top)) &&
      (top >= int64_t{-268435456}) &&
      (top <= int64_t{268435455})) {
      const auto w0 = al_fx_mul(top, int64_t{8});
      return xa_qs_hc_u(
        sq,
        roots_rev,
        qid,
        rem,
        al_cons(al_if((w0 < int64_t{0}), [&]() { return (w0 + int64_t{4294967296LL}); }, [&]() { return w0; }), w_stk),
        mark,
        src_m,
        hc_f,
        hc_s,
        misc,
        bytes_rev,
        ncells
      );
    } else {
      const auto info = xa_qs_atom_info(
        top,
        al_at_c<0>(misc),
        al_at_c<3>(misc),
        al_at_c<4>(misc),
        al_at_c<5>(misc)
      );
      const auto lbl = al_nth(int64_t{0}, info);
      const auto tag = al_nth(int64_t{1}, info);
      const std::vector<AlVal> m1 = al_vec_set(al_vec_set(al_vec_set(al_vec_set(misc, int64_t{0}, al_nth(int64_t{2}, info)), int64_t{3}, al_nth(int64_t{3}, info)), int64_t{4}, al_nth(int64_t{4}, info)), int64_t{5}, al_nth(int64_t{5}, info)); // !unique
      const auto hit = al_get(src_m, lbl);
      if (!al_is_null(hit)) {
        return xa_qs_hc_u(
          sq,
          roots_rev,
          qid,
          rem,
          al_cons((al_shl(hit, int64_t{3}) | tag), w_stk),
          mark,
          src_m,
          hc_f,
          hc_s,
          m1,
          bytes_rev,
          ncells
        );
      } else {
        const auto idx = al_at_c<2>(m1);
        [[maybe_unused]] const auto _chk = [&]() -> AlVal {
          if (idx >= int64_t{536870912}) {
            throw std::runtime_error(al_str("xa-qs-src-word: source table index overflow"));
          } else {
            return nullptr;
          }
        }();
        const std::vector<AlVal> m2 = al_vec_set(al_vec_set(m1, int64_t{1}, al_cons(lbl, al_at_c<1>(m1))), int64_t{2}, al_fx_add(idx, int64_t{1})); // !unique
        return xa_qs_hc_u(
          sq,
          roots_rev,
          qid,
          rem,
          al_cons((al_shl(idx, int64_t{3}) | tag), w_stk),
          mark,
          al_put(src_m, lbl, idx),
          hc_f,
          hc_s,
          m2,
          bytes_rev,
          ncells
        );
      }
    }
  }
}

/// Hash-cons every static quote of `sq` (`(qid . datum)` entries) into one shared DAG; returns `#(roots-fwd st)`.
[[nodiscard]] AlVal xa_qs_images_loop(auto sq, auto roots_rev, auto st) {
  if (al_is_null(sq)) {
    return std::vector<AlVal>{al_reverse(roots_rev), st};
  } else {
    const auto ent = al_head(sq);
    const auto s1 = al_at_c<1>(st);
    const auto s7 = al_at_c<7>(st);
    const auto s8 = al_at_c<8>(st);
    const AlMap src_m = al_if((al_len(s1) == int64_t{0}), [&]() { return AlMap{}; }, [&]() { return xa_air_copy_to_umap(al_map_keys(s1), s1, AlMap{}); }); // !unique
    const AlMap hc_f = al_if((al_len(s7) == int64_t{0}), [&]() { return AlMap{}; }, [&]() { return xa_air_copy_to_umap(al_map_keys(s7), s7, AlMap{}); }); // !unique
    const AlMap hc_s = al_if((al_len(s8) == int64_t{0}), [&]() { return AlMap{}; }, [&]() { return xa_air_copy_to_umap(al_map_keys(s8), s8, AlMap{}); }); // !unique
    const std::vector<AlVal> misc = std::vector<AlVal>{
      al_at_c<0>(st),
      al_at_c<2>(st),
      al_at_c<3>(st),
      al_at_c<4>(st),
      al_at_c<5>(st),
      al_at_c<6>(st),
    }; // !unique
    return xa_qs_hc_u(
      al_tail(sq),
      roots_rev,
      al_head(ent),
      al_list(al_tail(ent)),
      nullptr,
      std::vector<AlVal>{},
      src_m,
      hc_f,
      hc_s,
      misc,
      al_at_c<9>(st),
      al_at_c<10>(st)
    );
  }
}

/// Static quote entries of the emission-ordered quote list `rquos`, kept in order.
[[nodiscard]] AlVal xa_qs_static_quos(auto rquos, auto acc) {
  if (al_is_null(rquos)) {
    return al_reverse(acc);
  } else if (al_truthy(xa_qs_static_p(al_tail(al_head(rquos))))) {
    return xa_qs_static_quos(al_tail(rquos), al_cons(al_head(rquos), acc));
  } else {
    return xa_qs_static_quos(al_tail(rquos), acc);
  }
}

/// Build a map of static quote IDs for O(1) filtering in `xa-qs-eager-quos`.
[[nodiscard]] AlVal xa_qs_qid_set(auto sq, auto m) {
  if (al_is_null(sq)) {
    return m;
  } else {
    return xa_qs_qid_set(al_tail(sq), al_put(m, al_head(al_head(sq)), true));
  }
}

/// The emission-ordered quote list `rquos` without the static entries in `sq-m`: the quotes `xa_init_program` builds.
[[nodiscard]] AlVal xa_qs_eager_quos(auto rquos, auto sq_m, auto acc) {
  if (al_is_null(rquos)) {
    return al_reverse(acc);
  } else if (al_has(sq_m, al_head(al_head(rquos)))) {
    return xa_qs_eager_quos(al_tail(rquos), sq_m, acc);
  } else {
    return xa_qs_eager_quos(al_tail(rquos), sq_m, al_cons(al_head(rquos), acc));
  }
}

/// Prepend wide-fixnum 8-byte data slots onto reversed data accumulator `acc`.
// local
[[nodiscard]] AlVal xa_qs_wide_items(auto ws, auto acc) {
  if (al_is_null(ws)) {
    return acc;
  } else {
    const auto w = al_head(ws);
    return xa_qs_wide_items(
      al_tail(ws),
      al_cons(al_list(int64_t{48}, xa_qs_word_bytes(al_tail(w))), al_cons(al_list(int64_t{0}, al_head(w)), acc))
    );
  }
}

/// Prepend `(root-byte-off+1, &xq_<qid>)` pairs for each static quote onto reversed data accumulator `acc`.
// local
[[nodiscard]] AlVal xa_qs_root_items(auto roots, auto mod, auto acc) {
  if (al_is_null(roots)) {
    return acc;
  } else {
    const auto r = al_head(roots);
    return xa_qs_root_items(
      al_tail(roots),
      mod,
      al_cons(al_list(int64_t{47}, xa_obj_sym("xq_", al_head(r), mod)), al_cons(al_list(int64_t{46}, al_fx_add(al_fx_mul(al_tail(r), int64_t{24}), int64_t{1})), acc))
    );
  }
}

/// Prepend the source table entries (labels in index order) onto `acc`.
[[nodiscard]] AlVal xa_qs_src_items(auto lbls, auto acc) {
  if (al_is_null(lbls)) {
    return acc;
  } else {
    return xa_qs_src_items(al_tail(lbls), al_cons(al_list(int64_t{47}, al_head(lbls)), acc));
  }
}

/// User-data records for the compact global DAG (`xa_qs_state`, wide fixnums, `xa_qs_src`, `xa_qs_roots`, `xqp_all`)
/// followed by the 16-aligned `.bss` target buffer `xa_qs_cells` (moved to NOBITS by `xa-rt-bss-split`).
[[nodiscard]] AlVal xa_qs_data(auto roots, auto wide_rev, auto srcs, auto packed_bytes, auto ncells, auto mod) {
  const auto bss_bytes = (al_fx_add(al_fx_mul(ncells, int64_t{24}), int64_t{15}) & int64_t{-16});
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(
      al_list(int64_t{46}, bss_bytes),
      al_list(int64_t{46}, xa_list_len(roots)),
      al_list(int64_t{46}, ncells),
      al_list(int64_t{46}, int64_t{0}),
      al_list(int64_t{46}, int64_t{0}),
      al_list(int64_t{46}, int64_t{0}),
      al_list(int64_t{0}, "xa_qs_state"),
      al_list(int64_t{50})
    );
    [[maybe_unused]] const auto _x_th_2 = xa_qs_wide_items(al_reverse(wide_rev), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(int64_t{0}, "xa_qs_src"), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = xa_qs_src_items(srcs, _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(al_list(int64_t{0}, "xa_qs_roots"), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_qs_root_items(roots, mod, _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(al_list(int64_t{0}, "xqp_all"), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(al_list(int64_t{48}, packed_bytes), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(al_list(int64_t{51}), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(al_list(int64_t{0}, "xa_qs_cells"), _x_th_9);
    return al_cons(al_list(int64_t{49}, bss_bytes), _x_th_10);
  }());
}

/// Append one field unpack of `xa_qs_fix`: load u32 `[rdi+src-off]`, decode tag 1 (DAG cell), 2 (source slot),
/// 4 (static string), or sign-extended small fixnum / nil (7), and store the 64-bit value at `[rdx+dst-off]`.
[[nodiscard]] AlVal xa_qs_fix_field_ir(auto src_off, auto dst_off, auto sfx, auto acc) {
  const auto la = al_cat(".Lxa_qs_fa", sfx);
  const auto lb = al_cat(".Lxa_qs_fb", sfx);
  const auto lc = al_cat(".Lxa_qs_fc", sfx);
  const auto le = al_cat(".Lxa_qs_fe", sfx);
  return xa_asm(
    acc,
    mov_rm32(int64_t{0}, int64_t{7}, src_off),
    mov_rr(int64_t{9}, int64_t{0}),
    and_ri(int64_t{9}, int64_t{7}),
    cmp_ri(int64_t{9}, int64_t{1}),
    jcc("ne", la),
    shr_ri(int64_t{0}, int64_t{3}),
    imul_rri(int64_t{0}, int64_t{0}, int64_t{24}),
    add_rr(int64_t{0}, int64_t{6}),
    add_ri(int64_t{0}, int64_t{1}),
    jmp(le),
    label(la),
    cmp_ri(int64_t{9}, int64_t{2}),
    jcc("ne", lb),
    shr_ri(int64_t{0}, int64_t{3}),
    mov_rx64(int64_t{0}, int64_t{8}, int64_t{0}),
    mov_rm(int64_t{0}, int64_t{0}, int64_t{0}),
    jmp(le),
    label(lb),
    cmp_ri(int64_t{9}, int64_t{4}),
    jcc("ne", lc),
    shr_ri(int64_t{0}, int64_t{3}),
    mov_rx64(int64_t{0}, int64_t{8}, int64_t{0}),
    add_ri(int64_t{0}, int64_t{2}),
    jmp(le),
    label(lc),
    shl_ri(int64_t{0}, int64_t{32}),
    sar_ri(int64_t{0}, int64_t{32}),
    label(le),
    mov_mr(int64_t{2}, dst_off, int64_t{0})
  );
}

/// Raw `xa_qs_chk` / `xa_qs_fix` routines (forward IR). `xa_qs_chk` returns immediately when `[xa_qs_state]` is set;
/// otherwise it takes the spin lock at `[xa_qs_state+8]`, optionally kicks `rt_w2s_qs_pf_kick` on `xa_qs_cells`,
/// runs `xa_qs_fix` to unpack `xqp_all` into `.bss` `xa_qs_cells` and populate all `xq_*` root slots, publishes the
/// flag and unlocks while preserving flags and every register.
[[nodiscard]] AlVal xa_qs_routines_ir() {
  const auto pushfq = al_bytes_byte(int64_t{156});
  const auto popfq = al_bytes_byte(int64_t{157});
  const auto a0 = xa_asm(
    nullptr,
    label("xa_qs_chk"),
    ascii(pushfq),
    push(int64_t{0}),
    mov_rrip(int64_t{0}, "xa_qs_state"),
    test_rr(int64_t{0}, int64_t{0}),
    jcc("e", ".Lxa_qs_slow"),
    pop(int64_t{0}),
    ascii(popfq),
    ret(),
    label(".Lxa_qs_slow"),
    push(int64_t{3}),
    push(int64_t{1}),
    push(int64_t{2}),
    push(int64_t{6}),
    push(int64_t{7}),
    push(int64_t{8}),
    push(int64_t{9}),
    push(int64_t{10}),
    push(int64_t{11}),
    lea_rip(int64_t{3}, "xa_qs_state"),
    mov_rm(int64_t{0}, int64_t{3}, int64_t{16}),
    cmp_ri(int64_t{0}, int64_t{1}),
    jcc("ne", ".Lxa_qs_retry"),
    mov_rgs(int64_t{0}, int64_t{224}),
    push(int64_t{0}),
    mov_rr(int64_t{3}, int64_t{4}),
    and_ri(int64_t{4}, int64_t{-16}),
    lea_rip(int64_t{7}, "xa_qs_state"),
    add_ri(int64_t{7}, int64_t{16}),
    lea_rip(int64_t{6}, "xa_qs_cells"),
    mov_rm(int64_t{2}, int64_t{7}, int64_t{24}),
    add_rr(int64_t{2}, int64_t{6}),
    call("rt_w2s_qs_pf_kick"),
    mov_rr(int64_t{4}, int64_t{3}),
    pop(int64_t{0}),
    mov_gsr(int64_t{224}, int64_t{0}),
    lea_rip(int64_t{3}, "xa_qs_state"),
    label(".Lxa_qs_retry"),
    mov_rm(int64_t{0}, int64_t{3}, int64_t{0}),
    test_rr(int64_t{0}, int64_t{0}),
    jcc("ne", ".Lxa_qs_out"),
    mov_ri(int64_t{0}, int64_t{0}),
    mov_ri(int64_t{1}, int64_t{1}),
    lock_cmpxchg_mr(int64_t{3}, int64_t{8}, int64_t{1}),
    jcc("ne", ".Lxa_qs_spin"),
    mov_rm(int64_t{0}, int64_t{3}, int64_t{0}),
    test_rr(int64_t{0}, int64_t{0}),
    jcc("ne", ".Lxa_qs_unlock"),
    call("xa_qs_fix"),
    mov_ri(int64_t{0}, int64_t{1}),
    mov_mr(int64_t{3}, int64_t{0}, int64_t{0}),
    label(".Lxa_qs_unlock"),
    mov_ri(int64_t{0}, int64_t{0}),
    mov_mr(int64_t{3}, int64_t{8}, int64_t{0}),
    jmp(".Lxa_qs_out"),
    label(".Lxa_qs_spin"),
    pause(),
    jmp(".Lxa_qs_retry"),
    label(".Lxa_qs_out"),
    pop(int64_t{11}),
    pop(int64_t{10}),
    pop(int64_t{9}),
    pop(int64_t{8}),
    pop(int64_t{7}),
    pop(int64_t{6}),
    pop(int64_t{2}),
    pop(int64_t{1}),
    pop(int64_t{3}),
    pop(int64_t{0}),
    ascii(popfq),
    ret()
  );
  return xa_qs_fix_ir(a0);
}

/// Append leaf `xa_qs_fix` IR onto reversed accumulator `a0` and return the combined forward IR list.
/// Unpacks `xqp_all` into `.bss` `xa_qs_cells` and populates `xa_qs_roots` without touching `rsp`/`rbp`/XMM.
[[nodiscard]] AlVal xa_qs_fix_ir(auto a0) {
  const auto a1 = xa_asm(
    a0,
    label("xa_qs_fix"),
    lea_rip(int64_t{6}, "xa_qs_cells"),
    mov_rr(int64_t{2}, int64_t{6}),
    lea_rip(int64_t{7}, "xqp_all"),
    mov_rm(int64_t{1}, int64_t{3}, int64_t{24}),
    lea_rip(int64_t{8}, "xa_qs_src"),
    mov_ri(int64_t{11}, int64_t{6152}),
    label(".Lxa_qs_cell"),
    test_rr(int64_t{1}, int64_t{1}),
    jcc("e", ".Lxa_qs_roots"),
    mov_mr(int64_t{2}, int64_t{0}, int64_t{11})
  );
  const auto a2 = xa_qs_fix_field_ir(
    int64_t{4},
    int64_t{16},
    "d",
    xa_qs_fix_field_ir(int64_t{0}, int64_t{8}, "a", a1)
  );
  return al_reverse(xa_asm(
    a2,
    add_ri(int64_t{7}, int64_t{8}),
    add_ri(int64_t{2}, int64_t{24}),
    sub_ri(int64_t{1}, int64_t{1}),
    jmp(".Lxa_qs_cell"),
    label(".Lxa_qs_roots"),
    lea_rip(int64_t{7}, "xa_qs_roots"),
    mov_rm(int64_t{1}, int64_t{3}, int64_t{32}),
    label(".Lxa_qs_rloop"),
    test_rr(int64_t{1}, int64_t{1}),
    jcc("e", ".Lxa_qs_done"),
    mov_rm(int64_t{0}, int64_t{7}, int64_t{0}),
    add_rr(int64_t{0}, int64_t{6}),
    mov_rm(int64_t{9}, int64_t{7}, int64_t{8}),
    mov_mr(int64_t{9}, int64_t{0}, int64_t{0}),
    add_ri(int64_t{7}, int64_t{16}),
    sub_ri(int64_t{1}, int64_t{1}),
    jmp(".Lxa_qs_rloop"),
    label(".Lxa_qs_done"),
    ret()
  ));
}

/// Startup IR run first in `xa_init_program` when the global DAG has 64Ki+ cells: it calls `rt_w2s_qs_prefault`
/// over the `.bss` cell buffer `[xa_qs_cells, xa_qs_cells + bss_bytes)`.
[[nodiscard]] AlVal xa_qs_prefault_ir() {
  return al_reverse(xa_asm(
    nullptr,
    lea_rip(int64_t{7}, "xa_qs_state"),
    add_ri(int64_t{7}, int64_t{16}),
    lea_rip(int64_t{6}, "xa_qs_cells"),
    mov_rm(int64_t{2}, int64_t{7}, int64_t{24}),
    add_rr(int64_t{2}, int64_t{6}),
    call("rt_w2s_qs_prefault")
  ));
}

/// `xa-air-m4b-compile-init-program` for the par-fused M4b paths, whose workers rewrote every static quote slot load
/// (`xa-qs-rewrite-ir`). Returns `((cmod . sst) . qs-data)`: static quotes are hash-consed into one compact global
/// DAG unpacked lazily into `.bss` `xa_qs_cells`, while small quotes stay in `xa_init_program`.
[[nodiscard]] AlVal xa_air_m4b_compile_init_program_qs(auto cmod, auto top_fn, auto sst) {
  const auto qmod0 = xa_cmod_upd(cmod, al_sym(":code"), nullptr, al_sym(":cold"), nullptr);
  const auto sq = xa_qs_static_quos(al_reverse(xa_cmod_xcmquos(qmod0)), nullptr);
  if (al_is_null(sq)) {
    return al_cons(xa_air_m4b_init_program_core(
      qmod0,
      al_reverse(xa_cmod_xcmquos(qmod0)),
      top_fn,
      sst,
      nullptr
    ), nullptr);
  } else {
    const auto st0 = std::vector<AlVal>{
      qmod0,
      AlMap{},
      nullptr,
      int64_t{0},
      AlMap{},
      nullptr,
      int64_t{0},
      AlMap{},
      AlMap{},
      nullptr,
      int64_t{0},
    };
    const auto ir = xa_qs_images_loop(sq, nullptr, st0);
    const auto st1 = al_at_c<1>(ir);
    const auto qmod1 = al_at_c<0>(st1);
    const auto ncells = al_at_c<10>(st1);
    const auto pre_ir = al_if(al_truthy(xa_qs_prefault_p(ncells)), [&]() { return xa_qs_prefault_ir(); }, [&]() { return nullptr; });
    const auto eager = xa_qs_eager_quos(
      al_reverse(xa_cmod_xcmquos(qmod1)),
      xa_qs_qid_set(sq, AlMap{}),
      nullptr
    );
    const auto ipr = xa_air_m4b_init_program_core(qmod1, eager, top_fn, sst, pre_ir);
    const auto sst2 = xa_stream_add_ir(xa_qs_routines_ir(), int64_t{4194304}, al_tail(ipr));
    const auto packed = al_bytes_concat(al_reverse(al_at_c<9>(st1)));
    return al_cons(al_cons(al_head(ipr), sst2), xa_qs_data(
      al_at_c<0>(ir),
      al_at_c<5>(st1),
      al_reverse(al_at_c<2>(st1)),
      packed,
      ncells,
      qmod1
    ));
  }
}

/// Build pooled AOT data, then append the separately laid-out static quote images when present.
[[nodiscard]] AlVal xa_air_m4b_user_data_qs(auto mod, auto qsd) {
  const auto data = xa_build_user_data_pooled(mod);
  if (al_is_null(qsd)) {
    return data;
  } else {
    return xa_append_fast(data, qsd);
  }
}

/// Compile `xa_init_program` for M4b ELF binaries, honoring `rt_opt_sbworker` skip and 16-byte stack alignment.
[[nodiscard]] AlVal xa_air_m4b_compile_init_program(auto cmod, auto top_fn, auto sst) {
  const auto qmod0 = xa_cmod_upd(cmod, al_sym(":code"), nullptr, al_sym(":cold"), nullptr);
  return xa_air_m4b_init_program_core(
    qmod0,
    al_reverse(xa_cmod_xcmquos(qmod0)),
    top_fn,
    sst,
    nullptr
  );
}

/// Init program body over the code-reset module `qmod0`, building the emission-ordered quotes `rquos`; the forward
/// IR `pre-ir` runs right after the prologue, before symbol interning.
[[nodiscard]] AlVal xa_air_m4b_init_program_core(auto qmod0, auto rquos, auto top_fn, auto sst, auto pre_ir) {
  const auto initregs = al_list(int64_t{3}, int64_t{14}, int64_t{15});
  const auto ctx0 = make_xa_fnctx(
    "",
    "",
    nullptr,
    nullptr,
    int64_t{0},
    int64_t{0},
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    initregs,
    int64_t{0},
    nullptr
  );
  if (xa_list_len(rquos) >= int64_t{16}) {
    const auto pi = xa_init_preintern_quotes(rquos, int64_t{0}, int64_t{0}, int64_t{0}, nullptr, qmod0);
    const auto maxs = al_nth(int64_t{0}, pi);
    const auto totw = al_nth(int64_t{1}, pi);
    const auto wquos = al_nth(int64_t{2}, pi);
    const auto smod2 = al_nth(int64_t{3}, pi);
    const auto nslots0 = (int64_t{3} + maxs);
    const auto nslots = al_if(((nslots0 & int64_t{1}) == int64_t{0}), [&]() { return al_fx_add(nslots0, int64_t{1}); }, [&]() { return nslots0; });
    const auto objpfx = xa_cmod_xcmobjpfx(smod2);
    const auto pbuf0 = xa_asm(nullptr, label("xa_init_program"));
    const auto pbuf1 = xa_rt_pro_with(nslots, int64_t{0}, pbuf0);
    const auto pbuf2 = xa_init_syms_buf(
      al_reverse(xa_cmod_xcmsymord(smod2)),
      objpfx,
      xa_rev_prepend(pre_ir, pbuf1)
    );
    const auto pbuf3 = xa_init_bigs_buf(al_reverse(xa_cmod_xcmbigord(smod2)), objpfx, pbuf2);
    const auto sst1 = xa_stream_add_ir(xa_peephole_for_mod(al_reverse(pbuf3), smod2), int64_t{4194304}, sst);
    const auto sst2 = xa_init_stream_par_quotes(
      wquos,
      rquos,
      totw,
      int64_t{0},
      xa_cmod_o2_p(smod2),
      smod2,
      int64_t{4194304},
      sst1
    );
    const auto fbuf = xa_asm(nullptr, call("rt_freeze_const_globals"));
    const auto topcode = al_if(al_is_null(xa_cmod_xcmtops(smod2)), [&]() { return nullptr; }, [&]() { return xa_asm(nullptr, call(al_cat("xfn_", top_fn))); });
    const auto tpr = xa_emit_init_topcode(topcode, true, smod2, fbuf);
    const auto smod2b = al_tail(tpr);
    const auto tbuf = xa_rt_epi_onto(al_head(tpr));
    const auto sst3 = xa_stream_add_ir(xa_peephole_for_mod(al_reverse(tbuf), smod2b), int64_t{4194304}, sst2);
    const auto smod3 = xa_cmod_upd(smod2b, al_sym(":code"), nullptr);
    return al_cons(smod3, sst3);
  } else {
    const auto rq = xa_init_quotes_loop(rquos, ctx0, qmod0);
    const auto ctx2 = al_head(rq);
    const auto qmod1 = al_tail(rq);
    const auto quocode = al_reverse(xa_cmod_xcmcode(qmod1));
    const auto smod2 = xa_cmod_upd(qmod1, al_sym(":code"), nullptr);
    const auto objpfx = xa_cmod_xcmobjpfx(smod2);
    const auto nslots0 = (int64_t{3} + xa_fnctx_xfcmaxslot(ctx2));
    const auto nslots = al_if(((nslots0 & int64_t{1}) == int64_t{0}), [&]() { return al_fx_add(nslots0, int64_t{1}); }, [&]() { return nslots0; });
    const auto buf = xa_asm(nullptr, label("xa_init_program"));
    const auto buf_2 = xa_rt_pro_with(nslots, int64_t{0}, buf);
    const auto buf_3 = xa_init_syms_buf(
      al_reverse(xa_cmod_xcmsymord(smod2)),
      objpfx,
      xa_rev_prepend(pre_ir, buf_2)
    );
    const auto buf_4 = xa_init_bigs_buf(al_reverse(xa_cmod_xcmbigord(smod2)), objpfx, buf_3);
    const auto buf_5 = xa_rev_prepend(quocode, buf_4);
    const auto buf_6 = xa_asm(buf_5, call("rt_freeze_const_globals"));
    const auto topcode = al_if(al_is_null(xa_cmod_xcmtops(smod2)), [&]() { return nullptr; }, [&]() { return xa_asm(nullptr, call(al_cat("xfn_", top_fn))); });
    const auto tpr = xa_emit_init_topcode(topcode, true, smod2, buf_6);
    const auto smod2b = al_tail(tpr);
    const auto buf_7 = xa_rt_epi_onto(al_head(tpr));
    const auto opt = xa_peephole_for_mod(al_reverse(buf_7), smod2b);
    const auto sst2 = xa_stream_add_ir(opt, int64_t{4194304}, sst);
    const auto smod3 = xa_cmod_upd(smod2b, al_sym(":code"), nullptr);
    return al_cons(smod3, sst2);
  }
}

/// Resolve referenced builtin closure labels (`rt_clo_*`) to their underlying runtime function names as tree-shaking roots.
[[nodiscard]] AlVal xa_air_m4b_bclo_target_fns(auto refs, auto tbl, auto acc) {
  if (al_is_null(refs)) {
    return acc;
  } else {
    const auto hit = xa_sb_get(al_head(refs), tbl);
    if (al_is_null(hit)) {
      return xa_air_m4b_bclo_target_fns(al_tail(refs), tbl, acc);
    } else {
      return xa_air_m4b_bclo_target_fns(
        al_tail(refs),
        tbl,
        al_cons(al_nth(int64_t{0}, al_tail(hit)), acc)
      );
    }
  }
}

/// Deduplicate a concatenated list of builtin closure label names while preserving first-seen order.
[[nodiscard]] AlVal xa_air_m4b_merge_bclos_loop(auto xs, auto seen, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    const auto x = al_head(xs);
    if (al_is_null(xa_sb_get(x, seen))) {
      return xa_air_m4b_merge_bclos_loop(al_tail(xs), xa_sb_put(x, true, seen), al_cons(x, acc));
    } else {
      return xa_air_m4b_merge_bclos_loop(al_tail(xs), seen, acc);
    }
  }
}

/// Merge two builtin-closure reference lists without duplicates.
[[nodiscard]] AlVal xa_air_m4b_merge_bclos(auto a, auto b) {
  return xa_air_m4b_merge_bclos_loop(xa_append_fast(a, b), AlMap{}, nullptr);
}

/// Runtime functions the fixed M4b trampolines, startup and CLI paths call in every static ELF, whatever the program.
[[nodiscard]] AlVal xa_air_m4b_static_rt_roots() {
  return al_list(
    "rt_gc_run",
    "rt_intern_buf",
    "rt_err_notfn",
    "rt_err_arity",
    "rt_err_arity_clo",
    "rt_err_type",
    "rt_err_i64_val",
    "rt_err_catch_depth",
    "rt_fatal_str",
    "rt_b_vec",
    "rt_arena_unwind_to",
    "rt_arena_unwind_to_depth",
    "rt_sigaction_ign_pipe",
    "rt_init_main_stk",
    "rt_w1s_init_heap",
    "rt_freeze_const_globals",
    "rt_find_export",
    "rt_write_cstr",
    "rt_write_all",
    "rt_w1s_str_from_cstr",
    "rt_b_cons",
    "rt_b_reverse",
    "rt_prim_oob",
    "rt_sb_stack_err",
    "rt_alloc",
    "rt_alloc_slow",
    "rt_rem_slot",
    "rt_cli_env_telemetry",
    "rt_print_profile"
  );
}

/// Minimal startup roots for compact shaken static ELFs (`dd-p` adds `m4b_parse_cli_dashdash` deps when `cli-args` is live).
[[nodiscard]] AlVal xa_air_m4b_static_rt_roots_compact(auto dd_p) {
  const auto base = al_list(
    "rt_intern_buf",
    "rt_freeze_const_globals",
    "rt_sigaction_ign_pipe",
    "rt_init_main_stk",
    "rt_w1s_init_heap",
    "rt_find_export",
    "rt_write_cstr",
    "rt_write_all",
    "rt_cli_env_telemetry",
    "rt_print_profile",
    "rt_fatal_str",
    "rt_call_clo"
  );
  if (al_truthy(dd_p)) {
    return al_cons("rt_w1s_str_from_cstr", al_cons("rt_b_cons", base));
  } else {
    return base;
  }
}

/// Runtime calls only the generic startup dispatcher emits; an exported xa-cli-main already owns argument handling.
[[nodiscard]] AlVal xa_air_m4b_generic_cli_roots() {
  return al_list(
    "rt_cstr_to_num",
    "rt_b_parse_lisp",
    "rt_cli_args_list",
    "rt_apply_list",
    "rt_w1s_str_from_cstr",
    "rt_b_cons",
    "rt_b_reverse",
    "rt_cli_file_arg",
    "rt_cli_aln_file_arg",
    "rt_cli_aln_manifest",
    "rt_cli_validate_flags",
    "rt_cli_run_repl",
    "rt_cli_run_comp_daemon",
    "rt_cli_emit_result"
  );
}

/// Check every exported function in `names` against `funs`: mode `'zero` requires arity == 0, `'repl` checks arity == 2 or -1.
// local
[[nodiscard]] AlVal xa_air_m4b_exports_arity_loop(auto names, auto cmod, auto funs, auto mode) {
  if (al_is_null(names)) {
    return al_eq(mode, al_sym("zero"));
  } else {
    const auto nm = al_head(names);
    if (!(al_truthy(xa_air_m4b_export_p(cmod, nm)))) {
      return xa_air_m4b_exports_arity_loop(al_tail(names), cmod, funs, mode);
    } else {
      const auto rec = xa_sb_get_val(nm, funs);
      const auto ar = al_if(al_is_pair(rec), [&]() { return al_nth(int64_t{1}, rec); }, [&]() { return int64_t{-1}; });
      if (al_eq(mode, al_sym("zero"))) {
        if (al_is_int(ar) && (ar == int64_t{0})) {
          return xa_air_m4b_exports_arity_loop(al_tail(names), cmod, funs, mode);
        } else {
          return nullptr;
        }
      } else if (al_is_int(ar) && ((ar == int64_t{2}) || (ar == int64_t{-1}))) {
        return true;
      } else {
        return xa_air_m4b_exports_arity_loop(al_tail(names), cmod, funs, mode);
      }
    }
  }
}

/// True when every exported function in `cmod` has fixed arity 0 (so CLI argument flags cannot invoke any export).
[[nodiscard]] AlVal xa_air_m4b_exports_all_zero_p(auto cmod) {
  return al_and(
    (!al_is_null(cmod)),
    [&]() -> AlVal {
      return xa_air_m4b_exports_arity_loop(
        xa_cmod_xcmfunord(cmod),
        cmod,
        xa_cmod_xcmfuns(cmod),
        al_sym("zero")
      );
    }
  );
}

/// True when at least one exported function in `cmod` can serve as a 2-arg `--repl-step` handler (arity 2 or variadic).
[[nodiscard]] AlVal xa_air_m4b_exports_has_repl_step_p(auto cmod) {
  return al_and(
    (!al_is_null(cmod)),
    [&]() -> AlVal {
      return xa_air_m4b_exports_arity_loop(
        xa_cmod_xcmfunord(cmod),
        cmod,
        xa_cmod_xcmfuns(cmod),
        al_sym("repl")
      );
    }
  );
}

/// Compute the shaken x86-64 trampoline bitmask from `cli-main-p`, kept runtime set `rt-kept`, `u-refs`, and `bclo-refs0`.
[[nodiscard]] AlVal xa_air_m4b_tramp_mask_from_kept(auto cli_main_p, auto rt_kept, auto u_refs, auto bclo_refs0) {
  const auto m0 = (al_truthy(cli_main_p) ? int64_t{1} : int64_t{0});
  const auto m1 = al_if(al_truthy(xa_sb_has_p("rt_gc_run", rt_kept)), [&]() { return (m0 | int64_t{2}); }, [&]() { return m0; });
  const auto try_p = al_or(
    xa_sb_has_p("rt_b_xa_try", rt_kept),
    [&]() -> AlVal {
      return al_or(
        xa_air_rt_refs_use_try_p(u_refs),
        [&]() -> AlVal {
          return al_or(
            xa_sb_has_p("rt_w2p_try_fresh_arena", rt_kept),
            [&]() -> AlVal {
              return xa_sb_has_p("rt_w2p_exec_future_inline_try", rt_kept);
            }
          );
        }
      );
    }
  );
  const auto catch_p = al_and(
    (!al_truthy(try_p)),
    [&]() -> AlVal {
      return al_or(
        xa_sb_has_p("rt_catch_barrier", rt_kept),
        [&]() -> AlVal {
          return al_or(
            xa_sb_has_p("rt_unwind_return", rt_kept),
            [&]() -> AlVal {
              return al_or(
                xa_sb_has_p("rt_bad_ret", rt_kept),
                [&]() -> AlVal {
                  return al_or(
                    xa_sb_has_p("rt_w2p_call_clo_barrier", rt_kept),
                    [&]() -> AlVal {
                      return al_or(
                        xa_air_rt_in_list_p("rt_catch_barrier", u_refs),
                        [&]() -> AlVal {
                          return xa_air_rt_in_list_p("rt_unwind_return", u_refs);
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
  const auto m2 = [&]() -> AlVal {
    if (al_truthy(try_p)) {
      return (m1 | int64_t{4});
    } else if (al_truthy(catch_p)) {
      return (m1 | int64_t{1024});
    } else {
      return m1;
    }
  }();
  const auto m3 = [&]() -> AlVal {
    if (al_truthy(xa_sb_has_p("rt_clone_thread", rt_kept)) ||
      al_truthy(xa_sb_has_p("rt_pal_spawn_thread", rt_kept)) ||
      al_truthy(xa_sb_has_p("rt_pal_thread_spawn", rt_kept))) {
      return (m2 | int64_t{8});
    } else {
      return m2;
    }
  }();
  const auto m4 = [&]() -> AlVal {
    if (al_truthy(xa_sb_has_p("rt_tail_guard", rt_kept)) ||
      al_truthy(xa_sb_has_p("rt_tail_guard_chk", rt_kept)) ||
      al_truthy(xa_air_rt_in_list_p("rt_tail_guard", u_refs))) {
      return (m3 | int64_t{32});
    } else {
      return m3;
    }
  }();
  const auto m5 = [&]() -> AlVal {
    if (al_truthy(xa_sb_has_p("rt_call_clo_vec", rt_kept)) ||
      al_truthy(xa_sb_has_p("rt_b_apply", rt_kept)) ||
      al_truthy(xa_sb_has_p("rt_w1s_apply", rt_kept)) ||
      al_truthy(xa_sb_has_p("rt_apply_list", rt_kept)) ||
      al_truthy(xa_sb_has_p("rt_apply_list_plain", rt_kept)) ||
      al_truthy(xa_sb_has_p("rt_w2p_task_vec_entry", rt_kept)) ||
      al_truthy(xa_sb_has_p("rt_call_clo_task_vec", rt_kept))) {
      return (m4 | int64_t{64});
    } else {
      return m4;
    }
  }();
  const auto m6 = [&]() -> AlVal {
    if (al_truthy(xa_sb_has_p("rt_b_cli_args", rt_kept)) ||
      al_truthy(xa_air_rt_in_list_p("rt_b_cli_args", u_refs)) ||
      al_truthy(xa_air_rt_in_list_p("rt_clo_cli_args", bclo_refs0))) {
      return (m5 | int64_t{128});
    } else {
      return m5;
    }
  }();
  const auto sblj_p = al_or(
    try_p,
    [&]() -> AlVal {
      return al_or(
        xa_sb_has_p("rt_fatal_str", rt_kept),
        [&]() -> AlVal {
          return al_or(
            xa_sb_has_p("rt_b_error", rt_kept),
            [&]() -> AlVal {
              return al_or(
                xa_sb_has_p("rt_w2s_error_uncaught", rt_kept),
                [&]() -> AlVal {
                  return al_or(
                    xa_sb_has_p("rt_sb_longjmp", rt_kept),
                    [&]() -> AlVal {
                      return al_or(
                        xa_sb_has_p("rt_jit_invoke_tramp", rt_kept),
                        [&]() -> AlVal {
                          return xa_sb_has_p("rt_w2p_actor_catch", rt_kept);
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
  const auto m7 = al_if(al_truthy(sblj_p), [&]() { return (m6 | int64_t{256}); }, [&]() { return m6; });
  if (al_truthy(xa_sb_has_p("rt_crc32c_raw", rt_kept)) ||
    al_truthy(xa_sb_has_p("rt_crc32c_hw", rt_kept))) {
    return (m7 | int64_t{512});
  } else {
    return m7;
  }
}

/// Prove the startup lookup for export name `nm` succeeds using the exact export rules of `xa-build-user-data`.
[[nodiscard]] AlVal xa_air_m4b_export_p(auto cmod, auto nm) {
  return al_and(
    xa_sb_has_p(nm, xa_cmod_xcmfuns(cmod)),
    [&]() -> AlVal {
      return al_and(
        xa_str_in_list_p(nm, xa_cmod_xcmfunord(cmod)),
        [&]() -> AlVal {
          return [&]() -> AlVal {
            const auto exps = xa_cmod_xcmexports(cmod);
            if (al_is_null(exps)) {
              return al_is_null(xa_sb_get_val(nm, xa_cmod_xcmlocals(cmod)));
            } else {
              return xa_str_in_list_p(nm, exps);
            }
          }();
        }
      );
    }
  );
}

/// Prove the startup lookup succeeds using the same export rules as xa-build-user-data, not mere name presence.
[[nodiscard]] AlVal xa_air_m4b_main_export_p(auto cmod) {
  return xa_air_m4b_export_p(cmod, "xa-cli-main");
}

/// True when `cmod` exports both `--compile-daemon` hooks (`xa-daemon-prefix` and `xa-daemon-compile`).
[[nodiscard]] AlVal xa_air_m4b_daemon_export_p(auto cmod) {
  return al_and(
    xa_air_m4b_export_p(cmod, "xa-daemon-prefix"),
    [&]() -> AlVal {
      return xa_air_m4b_export_p(cmod, "xa-daemon-compile");
    }
  );
}

/// Build the set of runtime functions directly called by M4b trampolines, quote/bignum init, and builtin closures for RT tree-shaking.
[[nodiscard]] AlVal xa_air_m4b_extra_roots_opts(auto cmod, auto bclo_refs, auto bclo_tbl, auto uses_jit_p) {
  const auto base = xa_air_m4b_static_rt_roots();
  const auto r0a = al_if(al_truthy(xa_air_m4b_main_export_p(cmod)), [&]() { return base; }, [&]() { return xa_rev_prepend(xa_air_m4b_generic_cli_roots(), base); });
  const auto r0 = al_if(al_truthy(uses_jit_p), [&]() { return al_cons("rt_sandbox_worker_main", al_cons("rt_w2s_jit_cli_exec", al_cons("rt_w2s_jit_cli_cleanup", r0a))); }, [&]() { return r0a; });
  [[maybe_unused]] const auto _x_th_1 = al_if(al_is_null(xa_cmod_xcmbigord(cmod)), [&]() { return r0; }, [&]() { return al_cons("rt_cstr_to_num", r0); });
  [[maybe_unused]] const auto _x_th_2 = xa_air_rt_scan_quos_roots(xa_cmod_xcmquos(cmod), nullptr, _x_th_1);
  return xa_air_m4b_bclo_target_fns(bclo_refs, bclo_tbl, _x_th_2);
}

/// True when the shaken runtime retains any SHA-256 routine that calls `rt_sha256_blocks_shani`.
// local
[[nodiscard]] AlVal xa_rt_shani_needed_p(auto rt_names) {
  return xa_air_m4b_rt_shani_needed_p(rt_names);
}

/// Emit minimal fallback stubs for shaken-out JIT/sandbox CLI entrypoints (`rt_sandbox_worker_main`, `rt_w2s_jit_cli_*`) in non-JIT M4b builds.
/// `rt-names` is the name -> t membership map of the kept runtime routines.
[[nodiscard]] AlVal xa_air_m4b_nonjit_stubs_ir(auto rt_names) {
  const auto a0 = nullptr;
  const auto a1 = [&]() -> AlVal {
    if (al_is_null(xa_sb_has_p("rt_sandbox_worker_main", rt_names))) {
      return xa_asm(
        a0,
        label("rt_sandbox_worker_main"),
        mov_ri(int64_t{7}, int64_t{1}),
        mov_ri(int64_t{0}, int64_t{231}),
        syscall()
      );
    } else {
      return a0;
    }
  }();
  const auto a2 = [&]() -> AlVal {
    if (!(al_truthy(xa_sb_has_p("rt_w2s_jit_cli_exec", rt_names)) ||
      al_truthy(xa_sb_has_p("rt_aot_jit_cli_exec", rt_names)))) {
      return xa_asm(
        a1,
        label("rt_w2s_jit_cli_exec"),
        mov_ri(int64_t{7}, int64_t{1}),
        mov_ri(int64_t{0}, int64_t{231}),
        syscall()
      );
    } else {
      return a1;
    }
  }();
  const auto a3 = al_if(al_is_null(xa_sb_has_p("rt_w2s_jit_cli_cleanup", rt_names)), [&]() { return xa_asm(a2, label("rt_w2s_jit_cli_cleanup"), ret()); }, [&]() { return a2; });
  const auto base = al_reverse(xa_air_m4b_standalone_jit_stubs(xa_air_rt_standalone_jit_alts(), rt_names, a3));
  const auto with_shani = al_if(al_truthy(xa_rt_shani_needed_p(rt_names)), [&]() { return xa_append_fast(base, al_reverse(xa_air_m4b_tramp_shani_only_ir(nullptr))); }, [&]() { return base; });
  const auto with_aead = al_if(al_truthy(xa_rt_aead_needed_p(rt_names)), [&]() { return xa_append_fast(with_shani, xa_rt_aead_x64_ir()); }, [&]() { return with_shani; });
  const auto with_ecc = al_if(al_truthy(xa_rt_ecc_needed_p(rt_names)), [&]() { return xa_append_fast(with_aead, xa_rt_ecc_x64_ir()); }, [&]() { return with_aead; });
  const auto with_modexp = al_if(al_truthy(xa_rt_modexp_needed_p(rt_names)), [&]() { return xa_append_fast(with_ecc, xa_rt_modexp_x64_ir()); }, [&]() { return with_ecc; });
  if (al_truthy(xa_rt_ffi_bmi2_needed_p(rt_names))) {
    return xa_append_fast(with_modexp, xa_rt_ffi_bmi2_x64_ir());
  } else {
    return with_modexp;
  }
}

/// Emit the 16 `rt_err_i64_r0..15` compatibility stubs jumping to `rt_err_not_num` for JIT-emitted code in M4b binaries.
[[nodiscard]] AlVal xa_air_m4b_jit_err_i64_stubs(auto i, auto acc) {
  if (i > int64_t{15}) {
    return acc;
  } else {
    return xa_air_m4b_jit_err_i64_stubs(
      (i + int64_t{1}),
      xa_asm(acc, label(al_cat("rt_err_i64_r", al_str(i))), jmp("rt_err_not_num"))
    );
  }
}

/// Emit JIT runtime compatibility bridges (`rt_bytes_notstr`, `rt_cons_slow`, `rt_f64_xmm0_to_int`, `rt_err_i64_r*`) and AEAD + ECC HW leaves for M4b.
[[nodiscard]] AlVal xa_air_m4b_jit_compat_ir() {
  return xa_append_fast(
    al_reverse(xa_air_m4b_jit_err_i64_stubs(
      int64_t{0},
      xa_asm(
        nullptr,
        label("rt_bytes_notstr"),
        jmp("rt_err_not_str"),
        label("rt_f64_xmm0_to_int"),
        movq_rx(int64_t{1}, int64_t{0}),
        shr_ri(int64_t{1}, int64_t{52}),
        and_ri(int64_t{1}, int64_t{2047}),
        cmp_ri(int64_t{1}, int64_t{2047}),
        jcc("e", "rt_err_type"),
        cvttsd2si_rx(int64_t{7}, int64_t{0}),
        mov_ri(int64_t{1}, int64_t{1}),
        shl_ri(int64_t{1}, int64_t{63}),
        cmp_rr(int64_t{7}, int64_t{1}),
        jcc("ne", "rt_i64_to_val"),
        movq_rx(int64_t{1}, int64_t{0}),
        mov_ri(int64_t{2}, int64_t{50144}),
        shl_ri(int64_t{2}, int64_t{48}),
        cmp_rr(int64_t{1}, int64_t{2}),
        jcc("ne", "rt_err_type"),
        jmp("rt_i64_to_val")
      )
    )),
    xa_append_fast(
      al_reverse(xa_air_m4b_tramp_shani_only_ir(nullptr)),
      xa_append_fast(
        xa_rt_aead_x64_ir(),
        xa_append_fast(
          xa_rt_ecc_x64_ir(),
          xa_append_fast(xa_rt_modexp_x64_ir(), xa_rt_ffi_bmi2_x64_ir())
        )
      )
    )
  );
}

/// Append unseen string references from `xs` into `acc` while updating the deduplication map `seen`.
[[nodiscard]] AlVal xa_air_m4b_dedup_refs_loop(auto xs, auto seen, auto acc) {
  if (al_is_null(xs)) {
    return al_cons(seen, acc);
  } else {
    const auto x = al_head(xs);
    if (al_is_str(x) && al_is_null(xa_sb_get(x, seen))) {
      return xa_air_m4b_dedup_refs_loop(al_tail(xs), xa_sb_put(x, true, seen), al_cons(x, acc));
    } else {
      return xa_air_m4b_dedup_refs_loop(al_tail(xs), seen, acc);
    }
  }
}

/// Scan newly prepended prefix `[cur .. stop)` of a bclo accumulator for full-runtime references in O(delta).
// local
[[nodiscard]] AlVal xa_air_m4b_any_full_rt_until_p(auto cur, auto stop) {
  if (al_is_null(cur) || al_eq(cur, stop)) {
    return nullptr;
  } else if (al_truthy(xa_air_m4b_full_runtime_ref_p(al_head(cur)))) {
    return true;
  } else {
    return xa_air_m4b_any_full_rt_until_p(al_tail(cur), stop);
  }
}

/// Lower one fused worker chunk `hfuncs` through H-opt -> H2L -> L-opt -> optional `--profile` fid tag,
/// collecting runtime-shaker refs, builtin-closure refs, and JIT usage while returning `(list lfuncs jit bseen bacc rt-acc)`.
// local
[[nodiscard]] AlVal xa_air_m4b_par_fused_lower_loop(auto hfuncs, auto data_kinds, auto bclo_tbl, auto jit_p, auto bclo_seen, auto bclo_acc, auto rt_seen, auto rt_acc, auto pctx, auto kd_ctx, auto acc) {
  if (al_is_null(hfuncs)) {
    return al_list(al_reverse(acc), jit_p, bclo_seen, bclo_acc, rt_acc);
  } else {
    const auto it = al_head(hfuncs);
    const auto afn3 = [&]() -> AlVal {
      if (al_eq(al_head(it), al_sym("ptw-l"))) {
        return xa_air_opt_l_fn_post(xa_air_opt_kd_apply_one(al_tail(it), kd_ctx));
      } else {
        return xa_air_opt_l_fn(
          xa_air_opt_kd_apply_one(
            xa_air_h2l_fn_with_data(xa_air_opt_h_fn_dk(it, data_kinds), data_kinds),
            kd_ctx
          )
        );
      }
    }();
    const auto afn4 = al_if(al_is_null(pctx), [&]() { return afn3; }, [&]() { return xa_air_attach_prof_fid_one(afn3, al_head(pctx), al_tail(pctx)); });
    const auto blks = xa_air_fn_blocks(afn3);
    const auto nb = xa_air_v_nblks(blks);
    const auto fn_refs = al_if(al_truthy(jit_p), [&]() { return nullptr; }, [&]() { return xa_air_rt_shake_scan_blks(blks, int64_t{0}, nb, nullptr); });
    const auto br = al_if(al_truthy(jit_p), [&]() { return al_cons(bclo_seen, bclo_acc); }, [&]() { return xa_air_rt_collect_blks_bclos(blks, int64_t{0}, nb, bclo_tbl, bclo_seen, bclo_acc); });
    const auto nb_seen = al_head(br);
    const auto nb_acc = al_tail(br);
    const auto jit1 = al_or(
      jit_p,
      [&]() -> AlVal {
        return al_or(
          xa_air_rt_jit_fn_name_p(xa_air_fn_name(afn3)),
          [&]() -> AlVal {
            return al_or(
              xa_air_m4b_any_full_runtime_ref_p(fn_refs),
              [&]() -> AlVal {
                return xa_air_m4b_any_full_rt_until_p(nb_acc, bclo_acc);
              }
            );
          }
        );
      }
    );
    const auto rr = al_if(al_truthy(jit1), [&]() { return al_cons(rt_seen, rt_acc); }, [&]() { return xa_air_m4b_dedup_refs_loop(fn_refs, rt_seen, rt_acc); });
    return xa_air_m4b_par_fused_lower_loop(
      al_tail(hfuncs),
      data_kinds,
      bclo_tbl,
      jit1,
      nb_seen,
      nb_acc,
      al_head(rr),
      al_tail(rr),
      pctx,
      kd_ctx,
      al_cons(afn4, acc)
    );
  }
}

/// Compile and stream already-lowered chunk `lfuncs` with chunk-wide GC and no-heap-regs facts.
// local
[[nodiscard]] AlVal xa_air_m4b_par_fused_be_loop(auto lfuncs, auto fn_lbl_map, auto data_map, auto mod, auto sst, auto sdefs, auto target, auto nogc_fns, auto nhr_ctx) {
  if (al_is_null(lfuncs)) {
    return al_list(mod, sst, sdefs);
  } else {
    const auto res = xa_be_x64_compile_fn_with_facts_nhr(
      al_head(lfuncs),
      fn_lbl_map,
      data_map,
      mod,
      nullptr,
      nullptr,
      target,
      nullptr,
      nogc_fns,
      nhr_ctx
    );
    if (al_truthy(xa_air_err_p(res))) {
      throw std::runtime_error(al_str(al_tail(res)));
    } else {
      const auto payload = al_tail(res);
      const auto ir_list = al_nth(int64_t{0}, payload);
      const auto new_mod = al_nth(int64_t{1}, payload);
      const auto opt0 = xa_peephole_o2(ir_list);
      const auto qsl = xa_qs_new_lbls(xa_cmod_xcmquos(new_mod), xa_cmod_xcmquos(mod), new_mod, nullptr);
      const auto opt = al_if(al_is_null(qsl), [&]() { return opt0; }, [&]() { return xa_qs_rewrite_ir(opt0, qsl, nullptr); });
      const auto streamed = xa_par_stream_fn(opt, sst, sdefs);
      const auto nsst = al_head(streamed);
      const auto nsdefs = al_tail(streamed);
      return xa_air_m4b_par_fused_be_loop(
        al_tail(lfuncs),
        fn_lbl_map,
        data_map,
        xa_par_reset_code(new_mod),
        nsst,
        nsdefs,
        target,
        nogc_fns,
        nhr_ctx
      );
    }
  }
}

/// Streaming 1-pass fused M4b worker loop for large chunks (>32 fns): drops each AIR-L function immediately after
/// codegen so nursery/GC pressure stays O(1), while still unlocking local no-heap-regs via a hoisted target descriptor.
// local
[[nodiscard]] AlVal xa_air_m4b_par_fused_stream_loop(auto hfuncs, auto data_kinds, auto fn_lbl_map, auto data_map, auto bclo_tbl, auto mod, auto sst, auto sdefs, auto target, auto nhr_ctx, auto jit_p, auto bclo_seen, auto bclo_acc, auto rt_seen, auto rt_acc, auto pctx, auto kd_ctx) {
  if (al_is_null(hfuncs)) {
    return al_list(mod, sst, sdefs, jit_p, bclo_seen, bclo_acc, rt_acc);
  } else {
    const auto it = al_head(hfuncs);
    const auto afn3 = [&]() -> AlVal {
      if (al_eq(al_head(it), al_sym("ptw-l"))) {
        return xa_air_opt_l_fn_post(xa_air_opt_kd_apply_one(al_tail(it), kd_ctx));
      } else {
        return xa_air_opt_l_fn(
          xa_air_opt_kd_apply_one(
            xa_air_h2l_fn_with_data(xa_air_opt_h_fn_dk(it, data_kinds), data_kinds),
            kd_ctx
          )
        );
      }
    }();
    const auto afn4 = al_if(al_is_null(pctx), [&]() { return afn3; }, [&]() { return xa_air_attach_prof_fid_one(afn3, al_head(pctx), al_tail(pctx)); });
    const auto blks = xa_air_fn_blocks(afn3);
    const auto nb = xa_air_v_nblks(blks);
    const auto fn_refs = al_if(al_truthy(jit_p), [&]() { return nullptr; }, [&]() { return xa_air_rt_shake_scan_blks(blks, int64_t{0}, nb, nullptr); });
    const auto br = al_if(al_truthy(jit_p), [&]() { return al_cons(bclo_seen, bclo_acc); }, [&]() { return xa_air_rt_collect_blks_bclos(blks, int64_t{0}, nb, bclo_tbl, bclo_seen, bclo_acc); });
    const auto nb_seen = al_head(br);
    const auto nb_acc = al_tail(br);
    const auto jit1 = al_or(
      jit_p,
      [&]() -> AlVal {
        return al_or(
          xa_air_rt_jit_fn_name_p(xa_air_fn_name(afn3)),
          [&]() -> AlVal {
            return al_or(
              xa_air_m4b_any_full_runtime_ref_p(fn_refs),
              [&]() -> AlVal {
                return xa_air_m4b_any_full_rt_until_p(nb_acc, bclo_acc);
              }
            );
          }
        );
      }
    );
    const auto rr = al_if(al_truthy(jit1), [&]() { return al_cons(rt_seen, rt_acc); }, [&]() { return xa_air_m4b_dedup_refs_loop(fn_refs, rt_seen, rt_acc); });
    const auto res = xa_be_x64_compile_fn_with_facts_nhr(
      afn4,
      fn_lbl_map,
      data_map,
      mod,
      nullptr,
      nullptr,
      target,
      nullptr,
      nullptr,
      nhr_ctx
    );
    if (al_truthy(xa_air_err_p(res))) {
      throw std::runtime_error(al_str(al_tail(res)));
    } else {
      const auto payload = al_tail(res);
      const auto ir_list = al_nth(int64_t{0}, payload);
      const auto new_mod = al_nth(int64_t{1}, payload);
      const auto opt0 = xa_peephole_o2(ir_list);
      const auto qsl = xa_qs_new_lbls(xa_cmod_xcmquos(new_mod), xa_cmod_xcmquos(mod), new_mod, nullptr);
      const auto opt = al_if(al_is_null(qsl), [&]() { return opt0; }, [&]() { return xa_qs_rewrite_ir(opt0, qsl, nullptr); });
      const auto streamed = xa_par_stream_fn(opt, sst, sdefs);
      const auto nsst = al_head(streamed);
      const auto nsdefs = al_tail(streamed);
      return xa_air_m4b_par_fused_stream_loop(
        al_tail(hfuncs),
        data_kinds,
        fn_lbl_map,
        data_map,
        bclo_tbl,
        xa_par_reset_code(new_mod),
        nsst,
        nsdefs,
        target,
        nhr_ctx,
        jit1,
        nb_seen,
        nb_acc,
        al_head(rr),
        al_tail(rr),
        pctx,
        kd_ctx
      );
    }
  }
}

/// Fused M4b worker inner loop: uses 2-pass chunk-wide nogc/no-heap-regs GFP for small chunks (<=32 fns) and
/// 1-pass zero-retention streaming with hoisted local no-heap-regs for large chunks.
[[nodiscard]] AlVal xa_air_m4b_par_fused_chunk_loop(auto hfuncs, auto data_kinds, auto fn_lbl_map, auto data_map, auto bclo_tbl, auto mod, auto sst, auto sdefs, auto target, auto jit_p, auto bclo_seen, auto bclo_acc, auto rt_seen, auto rt_acc, auto pctx, auto kd_ctx) {
  if (xa_list_len(hfuncs) > int64_t{32}) {
    return xa_air_m4b_par_fused_stream_loop(
      hfuncs,
      data_kinds,
      fn_lbl_map,
      data_map,
      bclo_tbl,
      mod,
      sst,
      sdefs,
      target,
      al_cons(al_sym("local"), xa_air_ra_target_x64_for_nhr(target)),
      jit_p,
      bclo_seen,
      bclo_acc,
      rt_seen,
      rt_acc,
      pctx,
      kd_ctx
    );
  } else {
    const auto lr = xa_air_m4b_par_fused_lower_loop(
      hfuncs,
      data_kinds,
      bclo_tbl,
      jit_p,
      bclo_seen,
      bclo_acc,
      rt_seen,
      rt_acc,
      pctx,
      kd_ctx,
      nullptr
    );
    const auto lfuncs = al_nth(int64_t{0}, lr);
    const auto nogc_fns = xa_be_x64_compute_nogc_fns(lfuncs);
    const auto nhr_ctx = xa_be_x64_mk_nhr_ctx(lfuncs, target);
    const auto br = xa_air_m4b_par_fused_be_loop(
      lfuncs,
      fn_lbl_map,
      data_map,
      mod,
      sst,
      sdefs,
      target,
      nogc_fns,
      nhr_ctx
    );
    return al_list(
      al_nth(int64_t{0}, br),
      al_nth(int64_t{1}, br),
      al_nth(int64_t{2}, br),
      al_nth(int64_t{1}, lr),
      al_nth(int64_t{2}, lr),
      al_nth(int64_t{3}, lr),
      al_nth(int64_t{4}, lr)
    );
  }
}

/// Whether source-level instrumentation requires preserving M4b calls as written.
[[nodiscard]] AlVal xa_air_m4b_no_inline_p(auto cmod, auto prof) {
  return al_or(
    prof,
    [&]() -> AlVal {
      return al_or(xa_cmod_trace_fn(cmod), [&]() -> AlVal { return xa_cmod_contracts_p(cmod); });
    }
  );
}

/// Find private inlinees using the -O2 inliner's 95-node AST screen, without admitting a self-recursive peel.
[[nodiscard]] AlVal xa_air_m4b_inline_candidates(auto names, auto funs, auto counts, auto utbl, auto acc) {
  if (al_is_null(names)) {
    return acc;
  } else {
    const auto name = al_head(names);
    const auto count = xa_o2_cc_get(name, counts);
    const auto rec = xa_sb_get_val(name, funs);
    const auto body = al_nth(int64_t{3}, rec);
    const auto uniq = al_tail(xa_uq_utbl_get(name, utbl));
    const auto cost = [&]() -> AlVal {
      if ((count > int64_t{0}) &&
        (count <= int64_t{3}) &&
        (al_nth(int64_t{1}, rec) <= int64_t{6}) &&
        al_is_pair(body) &&
        al_is_null(al_tail(body)) &&
        al_is_null(uniq)) {
        return xa_o2_inline_ast_loop(body, name, funs, int64_t{0}, int64_t{0}, int64_t{0});
      } else {
        return nullptr;
      }
    }();
    return xa_air_m4b_inline_candidates(
      al_tail(names),
      funs,
      counts,
      utbl,
      [&]() -> AlVal {
        if (al_truthy(cost) &&
          (al_nth(int64_t{1}, cost) == int64_t{0}) &&
          ((count == int64_t{1}) || (al_head(cost) <= int64_t{35}))) {
          return al_put(acc, name, count);
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Thin inlinee screen over every definition the private screen did not pick: called at least once, non-recursive, at
/// most 8 parameters, none unique, and a single-form body of at most 16 AST nodes (accessor-style getters and the thin
/// wrappers a module exports over its private kernels). Maps a private name to 0 and any other name to -1; the lowered
/// body must still fit the thin AIR budget (`xa-air-m4b-thin-fits-p`).
// local
[[nodiscard]] AlVal xa_air_m4b_inline_thin_cands(auto names, auto funs, auto counts, auto utbl, auto privs, auto acc) {
  if (al_is_null(names)) {
    return acc;
  } else {
    const auto name = al_head(names);
    const auto rec = xa_sb_get_val(name, funs);
    const auto body = al_nth(int64_t{3}, rec);
    const auto cost = [&]() -> AlVal {
      if ((!(al_has(acc, name))) &&
        (xa_o2_cc_get(name, counts) > int64_t{0}) &&
        al_is_int(al_nth(int64_t{1}, rec)) &&
        (al_nth(int64_t{1}, rec) <= int64_t{8}) &&
        al_is_pair(body) &&
        al_is_null(al_tail(body)) &&
        al_is_null(al_tail(xa_uq_utbl_get(name, utbl)))) {
        return xa_o2_inline_ast_loop(body, name, funs, int64_t{0}, int64_t{0}, int64_t{0});
      } else {
        return nullptr;
      }
    }();
    return xa_air_m4b_inline_thin_cands(
      al_tail(names),
      funs,
      counts,
      utbl,
      privs,
      [&]() -> AlVal {
        if (al_truthy(cost) &&
          (al_nth(int64_t{1}, cost) == int64_t{0}) &&
          (al_head(cost) <= (al_truthy(xa_sb_has_p(name, privs)) ? int64_t{28} : int64_t{16}))) {
          return al_put(acc, name, (al_truthy(xa_sb_has_p(name, privs)) ? int64_t{0} : int64_t{-1}));
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Reuse the -O2 inliner's call-site cost estimate for private callees (count >= 1) and add the thin screen's entries
/// (0 for private, -1 for exported names). Dead-definition removal separately proves there are no references.
[[nodiscard]] AlVal xa_air_m4b_inline_plan(auto cmod) {
  const auto locals = xa_cmod_xcmlocals(cmod);
  const auto names = xa_cmod_xcmfunord(cmod);
  const auto exports = xa_build_name_set(xa_cmod_xcmexports(cmod), nullptr);
  const auto private_ = xa_air_m4b_inline_private(names, locals, exports, nullptr);
  const auto funs = xa_cmod_xcmfuns(cmod);
  const auto utbl = xa_cmod_utbl(cmod);
  const auto counts = xa_o2_cc_defuns(names, funs, xa_o2_cc_scan(xa_cmod_xcmtops(cmod), "", funs, AlMap{}));
  return xa_air_m4b_inline_thin_cands(
    names,
    funs,
    counts,
    utbl,
    xa_build_name_set(private_, nullptr),
    al_if(al_is_null(private_), [&]() { return AlMap{}; }, [&]() { return xa_air_m4b_inline_candidates(private_, funs, counts, utbl, AlMap{}); })
  );
}

/// Collect only private definitions which are not named in an explicit export list.
[[nodiscard]] AlVal xa_air_m4b_inline_private(auto names, auto locals, auto exports, auto acc) {
  if (al_is_null(names)) {
    return al_reverse(acc);
  } else {
    const auto name = al_head(names);
    return xa_air_m4b_inline_private(
      al_tail(names),
      locals,
      exports,
      al_if((al_truthy(xa_sb_get_val(name, locals)) && (!(al_truthy(xa_sb_has_p(name, exports))))), [&]() { return al_cons(name, acc); }, [&]() { return acc; })
    );
  }
}

/// Reject context-sensitive ops and ownership facts before reusing the AIR-H instruction cloner.
[[nodiscard]] AlVal xa_air_m4b_inline_safe_insts(auto insts, auto i, auto n, auto vt, auto kinds) {
  if (i >= n) {
    return true;
  } else {
    const auto ins = al_at(insts, i);
    const auto op = xa_air_inst_op(ins);
    return al_and(
      (!(al_equal(op, "h.catch.enter") ||
        al_equal(op, "h.catch.exit") ||
        al_equal(op, "h.arena.enter") ||
        al_equal(op, "h.arena.exit") ||
        al_equal(op, "h.clo.new") ||
        al_equal(op, "h.case") ||
        al_equal(op, "call.clo") ||
        al_equal(op, "h.mv.call") ||
        (al_equal(op, "call.rt") &&
          al_truthy(xa_air_v_fbip_rt_p(xa_air_v_callee_name(xa_air_inst_args(ins))))))),
      [&]() -> AlVal {
        return al_and(
          (!al_truthy(xa_air_v_is_consuming_p(ins))),
          [&]() -> AlVal {
            return al_and(
              (!(al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "unique")))),
              [&]() -> AlVal {
                return al_and(
                  (!(al_truthy(xa_air_opt_h_inline_dsts_unique_p(xa_air_inst_dsts(ins), vt)))),
                  [&]() -> AlVal {
                    return al_and(
                      xa_air_m4b_inline_data_ok_p(xa_air_inst_args(ins), kinds),
                      [&]() -> AlVal {
                        return xa_air_m4b_inline_safe_insts(insts, al_fx_add(i, int64_t{1}), n, vt, kinds);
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
}

/// `xa-air-opt-h-inline-data-ok-p` that also admits a boxed `f64` literal (immutable shared data, as the single M4b data
/// list makes every label module-wide), so an `f64` kernel comparing against `0.0` stays inlinable.
// local
[[nodiscard]] AlVal xa_air_m4b_inline_data_ok_p(auto args, auto kinds) {
  if (al_is_null(args)) {
    return true;
  } else if (al_eq(xa_air_v_op_tag(al_head(args)), al_sym("imm-data")) &&
    al_equal(al_get(kinds, al_str(xa_air_v_op_arg1(al_head(args)))), "f64")) {
    return xa_air_m4b_inline_data_ok_p(al_tail(args), kinds);
  } else if (al_truthy(xa_air_opt_h_inline_data_ok_p(al_list(al_head(args)), kinds))) {
    return xa_air_m4b_inline_data_ok_p(al_tail(args), kinds);
  } else {
    return nullptr;
  }
}

/// Normalize a fixed-width forwarding tail call so each cloned exit can jump to the caller's continuation.
[[nodiscard]] AlVal xa_air_m4b_inline_returning_block(auto blk, auto sigs, auto nrets, auto rets, auto used, auto next) {
  const auto term = xa_air_blk_term(blk);
  const auto args = xa_air_term_args(term);
  const auto op = xa_air_term_op(term);
  const auto sig = al_if(al_equal(op, "tailcall"), [&]() { return xa_sb_get_val(xa_air_v_callee_name(args), sigs); }, [&]() { return nullptr; });
  const auto tret = al_if((al_truthy(sig) && (xa_list_len(sig) > int64_t{5}) && al_is_pair(al_nth(int64_t{5}, sig))), [&]() { return al_tail(al_nth(int64_t{5}, sig)); }, [&]() { return "val"; });
  if (!al_truthy(xa_air_v_tailcall_op_p(op))) {
    return al_cons(blk, next);
  } else if (al_truthy(sig) &&
    al_is_null(xa_air_term_attrs(term)) &&
    (al_nth(int64_t{1}, sig) == nrets) &&
    (((nrets == int64_t{1}) && al_equal(tret, al_head(rets))) ||
      ((nrets > int64_t{1}) && al_truthy(al_nth(int64_t{4}, sig))))) {
    const auto fr = xa_air_m4b_inline_results(rets, used, next, nullptr);
    const auto dsts = al_head(fr);
    const auto c = xa_air_mk_inst(
      dsts,
      "call",
      args,
      xa_air_m4b_inline_call_facts(sig, nrets, tret),
      xa_air_term_src(term),
      al_if((nrets > int64_t{1}), [&]() { return al_list(al_list("mv-exact", true)); }, [&]() { return nullptr; })
    );
    const auto insts = xa_air_blk_insts(blk);
    const auto ni = xa_air_list_to_vec(al_reverse(al_cons(c, xa_air_opt_vec_to_rev_list(insts, int64_t{0}, al_len(insts), nullptr))));
    const auto ret = xa_air_mk_term(
      "ret",
      xa_air_m4b_inline_result_ops(dsts, nullptr),
      xa_air_term_src(term),
      nullptr
    );
    return al_cons(xa_air_mk_blk(
      xa_air_blk_id(blk),
      xa_air_blk_name(blk),
      xa_air_blk_params(blk),
      ni,
      ret,
      xa_air_blk_attrs(blk)
    ), al_tail(fr));
  } else {
    return nullptr;
  }
}

/// The fact a normalized single-value `val` tail call's result carries: the one its target's single return guard proves
/// (as `xa-air-l-emit-call1` gives every direct call), so a join of an inlined chain keeps the result's `f64` kind.
// local
[[nodiscard]] AlVal xa_air_m4b_inline_call_facts(auto sig, auto nrets, auto tret) {
  const auto rg = al_if(((nrets == int64_t{1}) && al_equal(tret, "val")), [&]() { return al_nth(int64_t{3}, sig); }, [&]() { return nullptr; });
  const auto f = al_if((al_is_pair(rg) && al_is_null(al_tail(rg))), [&]() { return xa_air_l_retguard_fact(al_head(rg)); }, [&]() { return nullptr; });
  if (al_is_null(f)) {
    return nullptr;
  } else {
    return al_list(f);
  }
}

/// Make collision-free AIR destinations preserving exact return types for a fixed-width tail call.
[[nodiscard]] AlVal xa_air_m4b_inline_results(auto rets, auto used, auto next, auto acc) {
  if (al_is_null(rets)) {
    return al_cons(al_reverse(acc), next);
  } else {
    const auto fr = xa_air_opt_fresh_var("inlret", next, used);
    return xa_air_m4b_inline_results(
      al_tail(rets),
      used,
      al_tail(fr),
      al_cons(al_list(al_head(fr), al_head(rets)), acc)
    );
  }
}

/// Project SSA variables from a fixed-width result list.
[[nodiscard]] AlVal xa_air_m4b_inline_result_ops(auto dsts, auto acc) {
  if (al_is_null(dsts)) {
    return al_reverse(acc);
  } else {
    return xa_air_m4b_inline_result_ops(
      al_tail(dsts),
      al_cons(al_list(al_sym("var"), al_head(al_head(dsts))), acc)
    );
  }
}

/// Validate an acyclic lowered body and normalize its fixed-width exits for the existing AIR cloner.
[[nodiscard]] AlVal xa_air_m4b_inline_callee_blocks(auto blocks, auto i, auto n, auto vt, auto kinds, auto sigs, auto nrets, auto rets, auto next, auto acc) {
  if (i >= n) {
    return al_reverse(acc);
  } else {
    const auto blk = al_at(blocks, i);
    const auto ins = xa_air_blk_insts(blk);
    const auto term = xa_air_blk_term(blk);
    const auto op = xa_air_term_op(term);
    if ((!(al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")))) &&
      al_truthy(xa_air_opt_h_inline_params_ok_p(xa_air_blk_params(blk), vt)) &&
      al_truthy(xa_air_m4b_inline_safe_insts(ins, int64_t{0}, al_len(ins), vt, kinds)) &&
      al_truthy([&]() -> AlVal {
        if (al_equal(op, "ret")) {
          return (al_is_null(xa_air_term_attrs(term)) && (xa_list_len(xa_air_term_args(term)) == nrets));
        } else {
          return al_or(
            al_equal(op, "jump"),
            [&]() -> AlVal {
              return al_or(
                al_equal(op, "br"),
                [&]() -> AlVal {
                  return al_or(
                    al_equal(op, "switch"),
                    [&]() -> AlVal {
                      return al_or(al_equal(op, "trap"), [&]() -> AlVal { return xa_air_v_tailcall_op_p(op); });
                    }
                  );
                }
              );
            }
          );
        }
      }())) {
      const auto r = xa_air_m4b_inline_returning_block(blk, sigs, nrets, rets, vt, next);
      if (al_truthy(r)) {
        return xa_air_m4b_inline_callee_blocks(
          blocks,
          al_fx_add(i, int64_t{1}),
          n,
          vt,
          kinds,
          sigs,
          nrets,
          rets,
          al_tail(r),
          al_cons(al_head(r), acc)
        );
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Index private fixed-width callees with bounded, acyclic AIR bodies; keep all of their lowered type checks. A callee
/// must also pass xa-air-m4b-inline-capfree-p (`fmap` maps names to functions), so a clone never moves a capability.
[[nodiscard]] AlVal xa_air_m4b_inline_air_candidates(auto fns, auto plan, auto sigs, auto kinds, auto fmap, auto acc) {
  if (al_is_null(fns)) {
    return acc;
  } else {
    const auto fn = al_head(fns);
    const auto name = xa_air_fn_name(fn);
    const auto sig = al_if(al_has(plan, name), [&]() { return xa_sb_get_val(name, sigs); }, [&]() { return nullptr; });
    const auto blocks = xa_air_fn_blocks(fn);
    const auto nb = al_len(blocks);
    const auto rets = xa_air_fn_rets(fn);
    const auto nrets = al_if(al_truthy(sig), [&]() { return al_nth(int64_t{1}, sig); }, [&]() { return int64_t{0}; });
    const auto new_ = [&]() -> AlVal {
      if (al_truthy(sig) &&
        (nrets > int64_t{0}) &&
        (xa_list_len(rets) == nrets) &&
        ((nrets == int64_t{1}) || al_truthy(al_nth(int64_t{4}, sig))) &&
        (nb <= int64_t{16}) &&
        (xa_air_fn_caps(fn) == int64_t{0}) &&
        (!al_truthy(xa_air_opt_h_inline_fn_forbidden_attr_p(fn))) &&
        al_truthy(xa_air_opt_h_inline_acyclic_p(blocks, xa_air_fn_blkidx(fn))) &&
        al_truthy(xa_air_m4b_inline_capfree_p(fn, fmap))) {
        return xa_air_m4b_inline_callee_blocks(
          blocks,
          int64_t{0},
          nb,
          xa_air_fn_valtbl(fn),
          kinds,
          sigs,
          nrets,
          rets,
          int64_t{0},
          nullptr
        );
      } else {
        return nullptr;
      }
    }();
    return xa_air_m4b_inline_air_candidates(
      al_tail(fns),
      plan,
      sigs,
      kinds,
      fmap,
      al_if(al_truthy(new_), [&]() { return al_put(acc, name, xa_air_opt_rebuild_fn(fn, xa_air_list_to_vec(new_))); }, [&]() { return acc; })
    );
  }
}

/// True when `fn` is pure under an empty capability grant: the AIR verifier's capability walk (xa-air-v-caps-eff-blks,
/// zero caps, unprivileged) finds no `(cap ...)` / `(caps ...)` attribute, privileged op, unproven-pure dynamic call or
/// call of a function holding a capability (`fmap` maps names to functions). Inlining such a body into any caller,
/// under any `--caps` grant, adds no capability use to it.
// local
[[nodiscard]] AlVal xa_air_m4b_inline_capfree_p(auto fn, auto fmap) {
  const auto bs = xa_air_fn_blocks(fn);
  return al_is_null(al_tail(xa_air_v_caps_eff_blks(
    bs,
    int64_t{0},
    al_len(bs),
    nullptr,
    int64_t{0},
    fmap,
    xa_air_fn_name(fn),
    int64_t{0},
    nullptr
  )));
}

/// The inline plan `acc` with the raw worker of each dual-entry function among `names` (the xa-air-l-dual-target of its
/// signature in `sigs`) given its wrapper's plan entry: every direct call of the function enters the worker, so the
/// inliner takes the worker there, and a call site it skips still passes `f64` arguments unboxed.
// local
[[nodiscard]] AlVal xa_air_m4b_inline_plan_duals(auto names, auto sigs, auto acc) {
  if (al_is_null(names)) {
    return acc;
  } else {
    const auto w = xa_air_l_dual_target(xa_sb_get_val(al_head(names), sigs));
    return xa_air_m4b_inline_plan_duals(
      al_tail(names),
      sigs,
      al_if(al_is_str(w), [&]() { return al_put(acc, w, al_get(acc, al_head(names))); }, [&]() { return acc; })
    );
  }
}

/// Thin AIR budget: a normalized private `def-` inlinee of at most 20 instructions over at most 10 blocks (or an
/// exported cross-module thin callee of at most 8 instructions over at most 8 blocks).
// local
[[nodiscard]] AlVal xa_air_m4b_thin_fits_p(auto fn, auto priv_p) {
  const auto blocks = xa_air_fn_blocks(fn);
  return ((al_len(blocks) <= (al_truthy(priv_p) ? int64_t{10} : int64_t{8})) &&
    (xa_air_opt_h_inline_count_insts_blks(blocks, int64_t{0}, al_len(blocks), int64_t{0}) <= (al_truthy(priv_p) ? int64_t{20} : int64_t{8})));
}

/// Split the normalized candidates `cands` (names `names`): thin ones join the thin set and inline under the per-caller
/// thin cap, other ones stay only when the private screen picked them (plan count >= 1). Returns `(cands . thin)`.
// local
[[nodiscard]] AlVal xa_air_m4b_inline_thin_split(auto names, auto cands, auto plan, auto acc, auto thin) {
  if (al_is_null(names)) {
    return al_cons(acc, thin);
  } else {
    const auto nm = al_head(names);
    const auto fn = al_get(cands, nm);
    const auto pv = al_get(plan, nm);
    const auto tp = xa_air_m4b_thin_fits_p(fn, (al_is_int(pv) && (pv >= int64_t{0})));
    return xa_air_m4b_inline_thin_split(
      al_tail(names),
      cands,
      plan,
      al_if((al_truthy(tp) || (al_is_int(pv) && (pv > int64_t{0}))), [&]() { return al_put(acc, nm, fn); }, [&]() { return acc; }),
      al_if(al_truthy(tp), [&]() { return al_put(thin, nm, true); }, [&]() { return thin; })
    );
  }
}

/// The entries of map `m` whose names `keep` holds.
// local
[[nodiscard]] AlVal xa_air_m4b_inline_sub_map(auto names, auto m, auto keep, auto acc) {
  if (al_is_null(names)) {
    return acc;
  } else if (al_has(keep, al_head(names))) {
    return xa_air_m4b_inline_sub_map(
      al_tail(names),
      m,
      keep,
      al_put(acc, al_head(names), al_get(m, al_head(names)))
    );
  } else {
    return xa_air_m4b_inline_sub_map(al_tail(names), m, keep, acc);
  }
}

/// Collapse thin-to-thin chains once, keeping an expanded body within the private (28/14) or exported (16/12) cap.
// local
[[nodiscard]] AlVal xa_air_m4b_inline_thin_chain(auto names, auto cands, auto thin, auto tcands, auto plan, auto acc) {
  if (al_is_null(names)) {
    return acc;
  } else {
    const auto nm = al_head(names);
    const auto fn = al_get(cands, nm);
    const auto pv = al_get(plan, nm);
    const auto priv_p = (al_is_int(pv) && (pv >= int64_t{0}));
    const auto nf = al_if(al_has(thin, nm), [&]() { return al_head(xa_air_m4b_inline_air_fns(al_list(fn), tcands, thin, nullptr)); }, [&]() { return fn; });
    const auto nbs = xa_air_fn_blocks(nf);
    return xa_air_m4b_inline_thin_chain(
      al_tail(names),
      cands,
      thin,
      tcands,
      plan,
      al_put(acc, nm, [&]() -> AlVal {
        if ((!(al_eq(nf, fn))) &&
          (al_len(nbs) <= (al_truthy(priv_p) ? int64_t{14} : int64_t{12})) &&
          (xa_air_opt_h_inline_count_insts_blks(nbs, int64_t{0}, al_len(nbs), int64_t{0}) <= (al_truthy(priv_p) ? int64_t{28} : int64_t{16}))) {
          return nf;
        } else {
          return fn;
        }
      }())
    );
  }
}

/// Final candidate set for one compile: the private picks plus thin callees with their thin chains collapsed.
/// Returns `(cands . thin)`.
// local
[[nodiscard]] AlVal xa_air_m4b_inline_final_cands(auto cands0, auto plan) {
  const auto ct = xa_air_m4b_inline_thin_split(al_map_keys(cands0), cands0, plan, AlMap{}, AlMap{});
  const auto cands = al_head(ct);
  const auto thin = al_tail(ct);
  if (al_len(thin) == int64_t{0}) {
    return ct;
  } else {
    return al_cons(xa_air_m4b_inline_thin_chain(
      al_map_keys(cands),
      cands,
      thin,
      xa_air_m4b_inline_sub_map(al_map_keys(cands), cands, thin, AlMap{}),
      plan,
      AlMap{}
    ), thin);
  }
}

/// Pick an ordinary direct call whose result ABI agrees exactly with the normalized inlinee.
[[nodiscard]] AlVal xa_air_m4b_inline_call_candidate(auto ins, auto caller, auto candidates) {
  const auto args = xa_air_inst_args(ins);
  const auto name = al_if(al_equal(xa_air_inst_op(ins), "call"), [&]() { return xa_air_v_callee_name(args); }, [&]() { return nullptr; });
  const auto cand = al_if((al_truthy(name) && (!(al_equal(name, xa_air_fn_name(caller))))), [&]() { return al_get(candidates, name); }, [&]() { return nullptr; });
  const auto attrs = xa_air_inst_attrs(ins);
  const auto dsts = xa_air_inst_dsts(ins);
  const auto vt = xa_air_fn_valtbl(caller);
  if (al_truthy(cand) &&
    (al_is_null(attrs) || al_equal(attrs, sexp(sexp("mv-exact", true)))) &&
    (!(al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "unique")))) &&
    (!(al_truthy(xa_air_opt_h_inline_dsts_unique_p(dsts, vt)))) &&
    al_truthy(xa_air_opt_h_inline_dsts_match_p(dsts, xa_air_fn_rets(cand))) &&
    al_truthy(xa_air_opt_h_inline_args_match_p(al_tail(args), xa_air_fn_params(cand), vt))) {
    return cand;
  } else {
    return nullptr;
  }
}

/// Split the original block once per selected call. Never rescan a cloned body, including mutual recursion.
/// `ctx` is `(vt cnt used-bnames b-cnt out n-private thin n-thin cold)`: at most 3 private and 16 thin sites per caller,
/// and no thin site in a cold block (`cold` marks the original block being scanned), where inlining buys nothing.
[[nodiscard]] AlVal xa_air_m4b_inline_block(auto ins, auto i, auto n, auto cur_name, auto params, auto attrs, auto term, auto caller, auto candidates, auto acc, auto ctx) {
  if (i >= n) {
    return al_list(
      al_cons(xa_air_mk_blk(
        int64_t{0},
        cur_name,
        params,
        xa_air_list_to_vec(al_reverse(acc)),
        term,
        attrs
      ), al_nth(int64_t{4}, ctx)),
      al_nth(int64_t{0}, ctx),
      al_nth(int64_t{1}, ctx),
      al_nth(int64_t{2}, ctx),
      al_nth(int64_t{3}, ctx),
      al_nth(int64_t{5}, ctx),
      al_nth(int64_t{7}, ctx)
    );
  } else {
    const auto site = al_at(ins, i);
    const auto cand0 = xa_air_m4b_inline_call_candidate(site, caller, candidates);
    const auto thin_p = al_and(
      cand0,
      [&]() -> AlVal {
        return al_has(al_nth(int64_t{6}, ctx), xa_air_fn_name(cand0));
      }
    );
    const auto cand = [&]() -> AlVal {
      if (al_is_null(cand0)) {
        return nullptr;
      } else if (al_truthy(thin_p)) {
        if ((al_nth(int64_t{7}, ctx) < int64_t{16}) && (!(al_truthy(al_nth(int64_t{8}, ctx))))) {
          return cand0;
        } else {
          return nullptr;
        }
      } else if (al_nth(int64_t{5}, ctx) < int64_t{3}) {
        return cand0;
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(cand)) {
      return xa_air_m4b_inline_block(
        ins,
        al_fx_add(i, int64_t{1}),
        n,
        cur_name,
        params,
        attrs,
        term,
        caller,
        candidates,
        al_cons(site, acc),
        ctx
      );
    } else {
      const auto blocks = xa_air_fn_blocks(cand);
      const auto src = xa_air_inst_src(site);
      const auto abn = xa_air_opt_h_inline_alloc_bnames(
        blocks,
        int64_t{0},
        al_len(blocks),
        al_nth(int64_t{2}, ctx),
        al_nth(int64_t{3}, ctx),
        AlMap{}
      );
      const auto bmap = al_nth(int64_t{2}, abn);
      const auto post = xa_air_opt_fresh_var("inljoin", al_nth(int64_t{1}, abn), al_nth(int64_t{0}, abn));
      const auto entry = al_get(bmap, xa_air_blk_name(al_at_c<0>(blocks)));
      const auto args = al_tail(xa_air_inst_args(site));
      const auto bp = xa_air_opt_h_inline_bind_params(
        xa_air_fn_params(cand),
        args,
        src,
        al_nth(int64_t{0}, ctx),
        xa_air_fn_valtbl(caller),
        al_nth(int64_t{1}, ctx),
        AlMap{},
        acc,
        int64_t{0}
      );
      const auto jmp = xa_air_mk_term(
        "jump",
        al_list(al_list(al_sym("blk-ref"), entry, nullptr)),
        src,
        nullptr
      );
      const auto pre = xa_air_mk_blk(
        int64_t{0},
        cur_name,
        params,
        xa_air_list_to_vec(al_reverse(al_nth(int64_t{4}, bp))),
        jmp,
        attrs
      );
      const auto crpo = al_head(xa_air_opt_blks_rpo(blocks, xa_air_fn_blkidx(cand)));
      const auto cl = xa_air_opt_h_inline_clone_blks_rpo(
        crpo,
        blocks,
        bmap,
        al_head(post),
        xa_dws_inl_ctx(src, xa_air_fn_name(cand), al_head(post)),
        al_nth(int64_t{0}, bp),
        al_nth(int64_t{1}, bp),
        al_nth(int64_t{2}, bp),
        al_nth(int64_t{3}, bp),
        int64_t{0},
        AlMap{}
      );
      const auto out = xa_air_m4b_inline_clones(
        al_nth(int64_t{5}, cl),
        int64_t{0},
        al_nth(int64_t{4}, cl),
        al_cons(pre, al_nth(int64_t{4}, ctx))
      );
      const auto post_params = xa_air_m4b_inline_post_params(xa_air_inst_dsts(site), xa_air_inst_facts(site), nullptr);
      const auto next = al_list(
        al_nth(int64_t{0}, cl),
        al_nth(int64_t{2}, cl),
        al_put(al_nth(int64_t{0}, abn), al_head(post), true),
        al_tail(post),
        out,
        al_if(al_truthy(thin_p), [&]() { return al_nth(int64_t{5}, ctx); }, [&]() { return al_fx_add(al_nth(int64_t{5}, ctx), int64_t{1}); }),
        al_nth(int64_t{6}, ctx),
        al_if(al_truthy(thin_p), [&]() { return al_fx_add(al_nth(int64_t{7}, ctx), int64_t{1}); }, [&]() { return al_nth(int64_t{7}, ctx); }),
        al_nth(int64_t{8}, ctx)
      );
      return xa_air_m4b_inline_block(
        ins,
        al_fx_add(i, int64_t{1}),
        n,
        al_head(post),
        post_params,
        nullptr,
        term,
        caller,
        candidates,
        nullptr,
        next
      );
    }
  }
}

/// Append cloned CFG blocks in RPO to the reversed output; rebuild assigns the final block IDs.
[[nodiscard]] AlVal xa_air_m4b_inline_clones(auto blks, auto i, auto n, auto acc) {
  if (i >= n) {
    return acc;
  } else {
    return xa_air_m4b_inline_clones(
      blks,
      al_fx_add(i, int64_t{1}),
      n,
      al_cons(al_get(blks, i), acc)
    );
  }
}

/// Bind the original call result names, including all MV slots, on the continuation block.
[[nodiscard]] AlVal xa_air_m4b_inline_post_params(auto dsts, auto facts, auto acc) {
  if (al_is_null(dsts)) {
    return al_reverse(acc);
  } else {
    const auto d = al_head(dsts);
    return xa_air_m4b_inline_post_params(
      al_tail(dsts),
      facts,
      al_cons(al_list(xa_air_v_dst_name(d), xa_air_v_dst_type(d), facts), acc)
    );
  }
}

/// Walk only original blocks and preserve the original function when no call was changed.
[[nodiscard]] AlVal xa_air_m4b_inline_blocks(auto blocks, auto i, auto n, auto caller, auto candidates, auto ctx) {
  if (i >= n) {
    if ((al_nth(int64_t{5}, ctx) == int64_t{0}) && (al_nth(int64_t{7}, ctx) == int64_t{0})) {
      return caller;
    } else {
      return xa_air_opt_rebuild_fn(caller, xa_air_list_to_vec(al_reverse(al_nth(int64_t{4}, ctx))));
    }
  } else {
    const auto blk = al_at(blocks, i);
    const auto ins = xa_air_blk_insts(blk);
    const auto r = xa_air_m4b_inline_block(
      ins,
      int64_t{0},
      al_len(ins),
      xa_air_blk_name(blk),
      xa_air_blk_params(blk),
      xa_air_blk_attrs(blk),
      xa_air_blk_term(blk),
      caller,
      candidates,
      nullptr,
      ctx
    );
    return xa_air_m4b_inline_blocks(
      blocks,
      al_fx_add(i, int64_t{1}),
      n,
      caller,
      candidates,
      al_list(
        al_nth(int64_t{1}, r),
        al_nth(int64_t{2}, r),
        al_nth(int64_t{3}, r),
        al_nth(int64_t{4}, r),
        al_nth(int64_t{0}, r),
        al_nth(int64_t{5}, r),
        al_nth(int64_t{6}, ctx),
        al_nth(int64_t{6}, r),
        al_and(
          (al_fx_add(i, int64_t{1}) < n),
          [&]() -> AlVal {
            return xa_air_v_has_attr_p(xa_air_blk_attrs(al_at(blocks, al_fx_add(i, int64_t{1}))), "cold");
          }
        )
      )
    );
  }
}

/// Rewrite one caller with a small per-function expansion budget (`thin` names thin callees) and jump merging,
/// skipping callers with zero matching `call` sites before allocating block-name maps.
[[nodiscard]] AlVal xa_air_m4b_inline_air_one(auto fn, auto candidates, auto thin) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = al_len(blocks);
  if ((nb <= int64_t{0}) ||
    (!(al_truthy(xa_air_opt_h_inline_has_site_p(blocks, int64_t{0}, nb, candidates, xa_air_fn_name(fn)))))) {
    return fn;
  } else {
    const auto nf = xa_air_m4b_inline_blocks(
      blocks,
      int64_t{0},
      nb,
      fn,
      candidates,
      al_list(
        xa_air_fn_valtbl(fn),
        int64_t{0},
        xa_air_opt_h_inline_seed_bnames(blocks, int64_t{0}, nb, AlMap{}),
        int64_t{0},
        nullptr,
        int64_t{0},
        thin,
        int64_t{0},
        xa_air_v_has_attr_p(xa_air_blk_attrs(al_at_c<0>(blocks)), "cold")
      )
    );
    if (al_eq(nf, fn)) {
      return fn;
    } else {
      return xa_air_m4b_merge_jumps(nf);
    }
  }
}

/// Rewrite callers with a small per-function expansion budget (`thin` names the thin callees), retaining original
/// exported definitions.
[[nodiscard]] AlVal xa_air_m4b_inline_air_fns(auto fns, auto candidates, auto thin, auto acc) {
  if (al_is_null(fns)) {
    return al_reverse(acc);
  } else {
    return xa_air_m4b_inline_air_fns(
      al_tail(fns),
      candidates,
      thin,
      al_cons(xa_air_m4b_inline_air_one(al_head(fns), candidates, thin), acc)
    );
  }
}

/// Count each terminator edge into a block (`blk-ref`, also inside `sw-arm`) in `cnt`.
// local
[[nodiscard]] AlVal xa_air_m4b_mj_count(auto ops, auto cnt) {
  if (al_is_null(ops)) {
    return cnt;
  } else if (al_is_pair(al_head(ops)) && al_eq(al_head(al_head(ops)), al_sym("blk-ref"))) {
    const auto o = al_get(cnt, al_nth(int64_t{1}, al_head(ops)));
    return xa_air_m4b_mj_count(
      al_tail(ops),
      al_put(cnt, al_nth(int64_t{1}, al_head(ops)), al_if(al_is_null(o), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(o, int64_t{1}); }))
    );
  } else if (al_is_pair(al_head(ops)) && al_eq(al_head(al_head(ops)), al_sym("sw-arm"))) {
    return xa_air_m4b_mj_count(al_cons(al_nth(int64_t{2}, al_head(ops)), al_tail(ops)), cnt);
  } else {
    return xa_air_m4b_mj_count(al_tail(ops), cnt);
  }
}

/// True when an instruction of `insts` from `i` on opens or closes a catch or arena region or names a block (`h.case`).
// local
[[nodiscard]] AlVal xa_air_m4b_mj_region_p(auto insts, auto i, auto n) {
  if (i >= n) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto op = al_str(xa_air_inst_op(al_vec_ref(insts, i)));
    return (al_equal(op, "h.catch.enter") ||
      al_equal(op, "h.catch.exit") ||
      al_equal(op, "h.arena.enter") ||
      al_equal(op, "h.arena.exit") ||
      al_equal(op, "h.case"));
  }())) {
    return true;
  } else {
    return xa_air_m4b_mj_region_p(insts, al_fx_add(i, int64_t{1}), n);
  }
}

/// True when no instruction of `insts` from `i` on is pinned (`h.refine` or a flag-4 op): the AIR verifier keeps those
/// in the leading prefix of their own block, justified by its entry edge.
// local
[[nodiscard]] AlVal xa_air_m4b_mj_unpinned_p(auto insts, auto i, auto n) {
  if (i >= n) {
    return true;
  } else if (al_truthy([&]() -> AlVal {
    const auto op = xa_air_inst_op(al_vec_ref(insts, i));
    const auto info = xa_air_op_info(op);
    return (al_is_null(info) ||
      al_equal(al_str(op), "h.refine") ||
      (!((xa_air_v_op_flags(info) & int64_t{4}) == int64_t{0})));
  }())) {
    return nullptr;
  } else {
    return xa_air_m4b_mj_unpinned_p(insts, al_fx_add(i, int64_t{1}), n);
  }
}

/// Predecessor-edge count of every block name, and whether some instruction opens a region or names a block (such a
/// function is left alone). Returns `(cnt . region)`.
// local
[[nodiscard]] AlVal xa_air_m4b_mj_scan(auto blocks, auto b, auto nb, auto cnt, auto region) {
  if (b >= nb) {
    return al_cons(cnt, region);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto term = xa_air_blk_term(blk);
    const auto insts = xa_air_blk_insts(blk);
    return xa_air_m4b_mj_scan(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      al_if(al_is_null(term), [&]() { return cnt; }, [&]() { return xa_air_m4b_mj_count(xa_air_term_args(term), cnt); }),
      al_or(
        region,
        [&]() -> AlVal {
          return xa_air_m4b_mj_region_p(insts, int64_t{0}, al_len(insts));
        }
      )
    );
  }
}

/// True when every fact of `pfs` (a block parameter's facts) is `equal` to one of `afs` (its argument's facts).
// local
[[nodiscard]] AlVal xa_air_m4b_mj_facts_in_p(auto pfs, auto afs) {
  if (al_is_null(pfs)) {
    return true;
  } else if (al_truthy(xa_air_m4b_mj_mem_p(al_head(pfs), afs))) {
    return xa_air_m4b_mj_facts_in_p(al_tail(pfs), afs);
  } else {
    return nullptr;
  }
}

/// True when `x` is `equal` to an element of `xs`.
// local
[[nodiscard]] AlVal xa_air_m4b_mj_mem_p(auto x, auto xs) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if (al_equal(x, al_head(xs))) {
    return true;
  } else {
    return xa_air_m4b_mj_mem_p(x, al_tail(xs));
  }
}

/// Facts value `nm` is known to carry: its value-table facts, plus the kind an `h.check` defining it proves (the check
/// traps otherwise), which AIR-H facts only record later.
// local
[[nodiscard]] AlVal xa_air_m4b_mj_arg_facts(auto nm, auto vt, auto blocks) {
  const auto ve = xa_air_v_val_entry(nm, vt);
  const auto fs = al_nth(int64_t{2}, ve);
  const auto ins = [&]() -> AlVal {
    if (al_is_pair(ve) &&
      al_equal(al_nth(int64_t{5}, ve), "h.check") &&
      al_is_int(al_nth(int64_t{3}, ve)) &&
      al_is_int(al_nth(int64_t{4}, ve))) {
      return al_vec_ref(xa_air_blk_insts(al_vec_ref(blocks, al_nth(int64_t{3}, ve))), al_nth(int64_t{4}, ve));
    } else {
      return nullptr;
    }
  }();
  const auto a0 = al_if(al_is_null(ins), [&]() { return nullptr; }, [&]() { return al_head(xa_air_inst_args(ins)); });
  const auto k = al_if((al_is_pair(a0) && al_eq(xa_air_v_op_tag(a0), al_sym("imm-kind"))), [&]() { return al_str(xa_air_v_op_arg1(a0)); }, [&]() { return nullptr; });
  if (al_is_null(k)) {
    return fs;
  } else if (al_equal(k, "fix")) {
    return al_cons("fix", fs);
  } else {
    return al_cons(al_list("kind", k), fs);
  }
}

/// Bind the parameters `ps` of a block being absorbed to its edge arguments `args` (resolved through the substitution
/// built so far) in `subst`; nil when an argument is not a variable or is not known (`xa-air-m4b-mj-arg-facts`) to carry
/// a fact its parameter carries, so no fact is ever lost.
// local
[[nodiscard]] AlVal xa_air_m4b_mj_bind(auto ps, auto args, auto vt, auto blocks, auto subst) {
  const auto a = al_if(al_is_pair(args), [&]() { return xa_air_opt_subst_resolve(al_head(args), subst, int64_t{0}); }, [&]() { return nullptr; });
  if (al_is_null(ps) && al_is_null(args)) {
    return subst;
  } else if (al_is_null(ps) || al_is_null(args)) {
    return nullptr;
  } else if (!(al_eq(xa_air_v_op_tag(a), al_sym("var")))) {
    return nullptr;
  } else if (!(al_truthy(xa_air_m4b_mj_facts_in_p(
    al_nth(int64_t{2}, al_head(ps)),
    xa_air_m4b_mj_arg_facts(xa_air_v_op_arg1(a), vt, blocks)
  )))) {
    return nullptr;
  } else {
    return xa_air_m4b_mj_bind(
      al_tail(ps),
      al_tail(args),
      vt,
      blocks,
      al_put(subst, al_nth(int64_t{0}, al_head(ps)), a)
    );
  }
}

/// Index of the block that terminator `term` of block `self` may absorb: the target of an unconditional `jump` that no
/// other edge enters, holding no pinned instruction, and neither the entry, a handler nor a loop header; else nil.
// local
[[nodiscard]] AlVal xa_air_m4b_mj_target(auto term, auto self, auto entry, auto blocks, auto blkidx, auto cnt, auto absorbed) {
  const auto targs = al_if(((!al_is_null(term)) && al_equal(al_str(xa_air_term_op(term)), "jump")), [&]() { return xa_air_term_args(term); }, [&]() { return nullptr; });
  const auto r = [&]() -> AlVal {
    if (al_is_pair(targs) &&
      al_is_null(al_tail(targs)) &&
      al_is_pair(al_head(targs)) &&
      al_eq(al_head(al_head(targs)), al_sym("blk-ref"))) {
      return al_head(targs);
    } else {
      return nullptr;
    }
  }();
  const auto nm = al_if(al_is_null(r), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{1}, r); });
  const auto ci = al_if(al_is_null(nm), [&]() { return nullptr; }, [&]() { return al_get(blkidx, nm); });
  const auto c = al_if(al_is_null(ci), [&]() { return nullptr; }, [&]() { return al_vec_ref(blocks, ci); });
  if ((!al_is_null(c)) &&
    (!(al_equal(nm, self))) &&
    (!(al_equal(nm, entry))) &&
    al_equal(al_get(cnt, nm), int64_t{1}) &&
    (!(al_has(absorbed, ci))) &&
    (!(al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(c), "handler")))) &&
    (!(al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(c), "loop-header")))) &&
    al_truthy(xa_air_m4b_mj_unpinned_p(xa_air_blk_insts(c), int64_t{0}, al_len(xa_air_blk_insts(c))))) {
    return ci;
  } else {
    return nullptr;
  }
}

/// Absorb the chain of single-entry jump targets that follows block `self` (reversed instructions `insts-rev`, current
/// terminator `term`), at most `fuel` blocks. Returns `(insts-rev term absorbed subst)`.
// local
[[nodiscard]] AlVal xa_air_m4b_mj_chain(auto self, auto insts_rev, auto term, auto blocks, auto blkidx, auto entry, auto cnt, auto vt, auto absorbed, auto subst, auto fuel) {
  const auto ci = al_if((fuel <= int64_t{0}), [&]() { return nullptr; }, [&]() { return xa_air_m4b_mj_target(term, self, entry, blocks, blkidx, cnt, absorbed); });
  const auto c = al_if(al_is_null(ci), [&]() { return nullptr; }, [&]() { return al_vec_ref(blocks, ci); });
  const auto s2 = [&]() -> AlVal {
    if (al_is_null(c)) {
      return nullptr;
    } else {
      return xa_air_m4b_mj_bind(
        xa_air_blk_params(c),
        al_nth(int64_t{2}, al_head(xa_air_term_args(term))),
        vt,
        blocks,
        subst
      );
    }
  }();
  if (al_is_null(s2)) {
    return al_list(insts_rev, term, absorbed, subst);
  } else {
    return xa_air_m4b_mj_chain(
      self,
      xa_air_opt_vec_to_rev_list(
        xa_air_blk_insts(c),
        int64_t{0},
        al_len(xa_air_blk_insts(c)),
        insts_rev
      ),
      xa_air_blk_term(c),
      blocks,
      blkidx,
      entry,
      cnt,
      vt,
      al_put(absorbed, ci, true),
      s2,
      al_fx_sub(fuel, int64_t{1})
    );
  }
}

/// Visit the blocks of `rpo` in order, each absorbing its chain (absorbed blocks are skipped; a block's only
/// predecessor precedes it in RPO). Returns `(rewritten-map absorbed subst)`.
// local
[[nodiscard]] AlVal xa_air_m4b_mj_loop(auto rpo, auto blocks, auto blkidx, auto entry, auto cnt, auto vt, auto out, auto absorbed, auto subst) {
  if (al_is_null(rpo)) {
    return al_list(out, absorbed, subst);
  } else if (al_has(absorbed, al_head(rpo))) {
    return xa_air_m4b_mj_loop(al_tail(rpo), blocks, blkidx, entry, cnt, vt, out, absorbed, subst);
  } else {
    const auto b = al_head(rpo);
    const auto blk = al_vec_ref(blocks, b);
    const auto insts = xa_air_blk_insts(blk);
    const auto r = xa_air_m4b_mj_chain(
      xa_air_blk_name(blk),
      xa_air_opt_vec_to_rev_list(insts, int64_t{0}, al_len(insts), nullptr),
      xa_air_blk_term(blk),
      blocks,
      blkidx,
      entry,
      cnt,
      vt,
      absorbed,
      subst,
      int64_t{64}
    );
    return xa_air_m4b_mj_loop(
      al_tail(rpo),
      blocks,
      blkidx,
      entry,
      cnt,
      vt,
      [&]() -> AlVal {
        if (al_eq(al_nth(int64_t{1}, r), xa_air_blk_term(blk))) {
          return out;
        } else {
          return al_put(out, b, xa_air_mk_blk(
            b,
            xa_air_blk_name(blk),
            xa_air_blk_params(blk),
            xa_air_list_to_vec(al_reverse(al_nth(int64_t{0}, r))),
            al_nth(int64_t{1}, r),
            xa_air_blk_attrs(blk)
          ));
        }
      }(),
      al_nth(int64_t{2}, r),
      al_nth(int64_t{3}, r)
    );
  }
}

/// Blocks `b`..`nb`-1 with the rewritten ones of `out`, dropping the absorbed ones.
// local
[[nodiscard]] AlVal xa_air_m4b_mj_keep(auto blocks, auto b, auto nb, auto out, auto absorbed, auto acc) {
  if (b >= nb) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else if (al_has(absorbed, b)) {
    return xa_air_m4b_mj_keep(blocks, al_fx_add(b, int64_t{1}), nb, out, absorbed, acc);
  } else {
    return xa_air_m4b_mj_keep(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      out,
      absorbed,
      al_cons([&]() -> AlVal {
        const auto o = al_get(out, b);
        if (al_is_null(o)) {
          return al_vec_ref(blocks, b);
        } else {
          return o;
        }
      }(), acc)
    );
  }
}

/// In a function the M4b inliner rewrote, merge every block that a single unconditional `jump` enters into the block
/// ending in that jump, binding its parameters to the edge arguments. Inlining splits the caller around each clone; this
/// removes the split, the clone's entry-to-body hand-off and a single-return continuation, so the f64 join analysis
/// (`xa-air-h2l-fp-select`) sees no single-entry parameter that would keep an inlined helper's float boxed. A function
/// with a catch, arena or `h.case` region is left unchanged.
// local
[[nodiscard]] AlVal xa_air_m4b_merge_jumps(auto fn) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = al_len(blocks);
  const auto blkidx = xa_air_fn_blkidx(fn);
  const auto sc = xa_air_m4b_mj_scan(blocks, int64_t{0}, nb, AlMap{}, nullptr);
  const auto r = [&]() -> AlVal {
    if (al_truthy(al_tail(sc))) {
      return al_list(nullptr, AlMap{}, nullptr);
    } else {
      return xa_air_m4b_mj_loop(
        al_head(xa_air_opt_blks_rpo(blocks, blkidx)),
        blocks,
        blkidx,
        xa_air_blk_name(al_at_c<0>(blocks)),
        al_head(sc),
        xa_air_fn_valtbl(fn),
        AlMap{},
        AlMap{},
        AlMap{}
      );
    }
  }();
  if (al_len(al_nth(int64_t{1}, r)) == int64_t{0}) {
    return fn;
  } else {
    const auto kept = xa_air_m4b_mj_keep(
      blocks,
      int64_t{0},
      nb,
      al_nth(int64_t{0}, r),
      al_nth(int64_t{1}, r),
      nullptr
    );
    return xa_air_opt_rebuild_fn(
      fn,
      xa_air_opt_apply_subst_blks(
        kept,
        int64_t{0},
        al_len(kept),
        al_nth(int64_t{2}, r),
        nullptr
      )
    );
  }
}

/// Direct-spine AST node weight walker skipping atoms and single-tail pushes, capping at `lim`.
// local
[[nodiscard]] int64_t xa_air_expr_weight_walk(auto x, auto stk, int64_t w, int64_t lim) {
  if (w >= lim) {
    return w;
  } else if (al_is_pair(x)) {
    const auto hd = al_head(x);
    const auto tl = al_tail(x);
    if (al_eq(hd, al_sym("quote"))) {
      const auto w2 = al_fx_add(w, int64_t{2});
      if ((w2 >= lim) || al_is_null(stk)) {
        return w2;
      } else {
        return xa_air_expr_weight_walk(al_head(stk), al_tail(stk), w2, lim);
      }
    } else if (al_is_pair(hd)) {
      return xa_air_expr_weight_walk(
        hd,
        al_if(al_is_pair(tl), [&]() { return al_cons(tl, stk); }, [&]() { return stk; }),
        al_fx_add(w, int64_t{1}),
        lim
      );
    } else if (al_is_pair(tl)) {
      return xa_air_expr_weight_walk(tl, stk, al_fx_add(w, int64_t{1}), lim);
    } else if (al_is_null(stk)) {
      return al_fx_add(w, int64_t{1});
    } else {
      return xa_air_expr_weight_walk(al_head(stk), al_tail(stk), al_fx_add(w, int64_t{1}), lim);
    }
  } else if (al_is_null(stk)) {
    return w;
  } else {
    return xa_air_expr_weight_walk(al_head(stk), al_tail(stk), w, lim);
  }
}

/// Estimate unquoted AST node weight of an expression, skipping inside `(quote ...)` and capping at `lim`.
[[nodiscard]] AlVal xa_air_expr_weight_loop(auto stk, auto w, auto lim) {
  if (al_is_null(stk) || (w >= lim)) {
    return w;
  } else {
    return xa_air_expr_weight_walk(
      al_head(stk),
      al_tail(stk),
      al_narrow<int64_t>(w),
      al_narrow<int64_t>(lim)
    );
  }
}

/// Compute unquoted AST compilation weight for a scanned definition record `(fname params retcnt caps body ...)`.
[[nodiscard]] AlVal xa_air_def_weight(auto d) {
  return xa_air_expr_weight_loop(al_list(al_nth(int64_t{4}, d)), int64_t{1}, int64_t{2500});
}

/// Sum AIR block instruction counts across a function's block vector to weight parallel compilation chunks.
[[nodiscard]] AlVal xa_air_hfn_blks_weight(auto blks, auto i, auto n, auto acc) {
  if (i >= n) {
    return acc;
  } else {
    return xa_air_hfn_blks_weight(
      blks,
      al_fx_add(i, int64_t{1}),
      n,
      al_fx_add(acc, al_fx_add(int64_t{2}, al_len(xa_air_blk_insts(al_at(blks, i)))))
    );
  }
}

/// Compute total AIR instruction weight for an already-lowered AIR-H function (or `'ptw-l` pre-lowered entry).
[[nodiscard]] AlVal xa_air_hfn_weight(auto afn) {
  const auto blks = xa_air_fn_blocks(al_if(al_eq(al_head(afn), al_sym("ptw-l")), [&]() { return al_tail(afn); }, [&]() { return afn; }));
  return xa_air_hfn_blks_weight(blks, int64_t{0}, al_len(blks), int64_t{1});
}

/// Sum total AIR-H instruction counts across a list of lowered functions for O(n) inline size guarding.
[[nodiscard]] AlVal xa_air_m4b_count_fns_insts(auto fns, auto acc) {
  if (al_is_null(fns)) {
    return acc;
  } else {
    return xa_air_m4b_count_fns_insts(
      al_tail(fns),
      al_fx_add(acc, xa_air_hfn_weight(al_head(fns)))
    );
  }
}

/// Stable descending merge of two `(weight . item)` lists sorted by non-increasing fixnum weight.
[[nodiscard]] AlVal xa_air_wmerge_desc(auto a, auto b, auto acc) {
  if (al_is_null(a)) {
    return xa_rev_prepend(acc, b);
  } else if (al_is_null(b)) {
    return xa_rev_prepend(acc, a);
  } else if (al_head(al_head(a)) >= al_head(al_head(b))) {
    return xa_air_wmerge_desc(al_tail(a), b, al_cons(al_head(a), acc));
  } else {
    return xa_air_wmerge_desc(a, al_tail(b), al_cons(al_head(b), acc));
  }
}

/// Merge adjacent pairs of descending sorted runs into a single pass of bottom-up merge sort.
[[nodiscard]] AlVal xa_air_wmerge_pass_desc(auto runs, auto acc) {
  if (al_is_null(runs)) {
    return al_reverse(acc);
  } else if (al_is_null(al_tail(runs))) {
    return al_reverse(al_cons(al_head(runs), acc));
  } else {
    return xa_air_wmerge_pass_desc(
      al_tail(al_tail(runs)),
      al_cons(xa_air_wmerge_desc(al_head(runs), al_nth(int64_t{1}, runs), nullptr), acc)
    );
  }
}

/// Split `(weight . item)` pairs into maximal non-increasing runs for bottom-up natural merge sort.
[[nodiscard]] AlVal xa_air_wruns_desc(auto xs, auto cur_rev, auto runs) {
  if (al_is_null(xs)) {
    return al_reverse(al_if(al_is_null(cur_rev), [&]() { return runs; }, [&]() { return al_cons(al_reverse(cur_rev), runs); }));
  } else if (al_is_null(cur_rev) || (al_head(al_head(cur_rev)) >= al_head(al_head(xs)))) {
    return xa_air_wruns_desc(al_tail(xs), al_cons(al_head(xs), cur_rev), runs);
  } else {
    return xa_air_wruns_desc(al_tail(xs), al_list(al_head(xs)), al_cons(al_reverse(cur_rev), runs));
  }
}

/// Repeatedly merge descending run lists until a single globally sorted list remains.
[[nodiscard]] AlVal xa_air_wmsort_runs_desc(auto runs) {
  if (al_is_null(runs)) {
    return nullptr;
  } else if (al_is_null(al_tail(runs))) {
    return al_head(runs);
  } else {
    return xa_air_wmsort_runs_desc(xa_air_wmerge_pass_desc(runs, nullptr));
  }
}

/// Deterministically sort `(weight . item)` pairs by non-increasing fixnum weight (preserving input order on ties).
[[nodiscard]] AlVal xa_air_wsort_desc(auto xs) {
  return xa_air_wmsort_runs_desc(xa_air_wruns_desc(xs, nullptr, nullptr));
}

/// Attach unquoted AST weights to scanned defs in module order.
[[nodiscard]] AlVal xa_air_weight_defs_loop(auto defs, auto acc) {
  if (al_is_null(defs)) {
    return al_reverse(acc);
  } else {
    const auto d = al_head(defs);
    return xa_air_weight_defs_loop(al_tail(defs), al_cons(al_cons(xa_air_def_weight(d), d), acc));
  }
}

/// Attach AIR instruction weights to lowered AIR-H functions in module order.
[[nodiscard]] AlVal xa_air_weight_hfns_loop(auto hfns, auto acc) {
  if (al_is_null(hfns)) {
    return al_reverse(acc);
  } else {
    const auto f = al_head(hfns);
    return xa_air_weight_hfns_loop(al_tail(hfns), al_cons(al_cons(xa_air_hfn_weight(f), f), acc));
  }
}

/// Maps each pre-certification function name to its original weight so LPT chunking preserves exact baseline layout.
// local
// !unique: acc: !map, -> !map
[[nodiscard]] AlMap xa_air_hfn_weight_map(auto hfns, AlMap acc) {
  if (al_is_null(hfns)) {
    return acc;
  } else {
    const auto f = al_head(hfns);
    return xa_air_hfn_weight_map(
      al_tail(hfns),
      al_put(acc, xa_air_fn_name(f), xa_air_hfn_weight(f))
    );
  }
}

/// Pairs each function in `hfns` with its pre-certification weight from `wmap` (falling back to current weight).
// local
[[nodiscard]] AlVal xa_air_weight_hfns_orig_loop(auto hfns, auto wmap, auto acc) {
  if (al_is_null(hfns)) {
    return al_reverse(acc);
  } else {
    const auto f = al_head(hfns);
    const auto af = al_if(al_eq(al_head(f), al_sym("ptw-l")), [&]() { return al_tail(f); }, [&]() { return f; });
    const auto w0 = al_get(wmap, xa_air_fn_name(af));
    return xa_air_weight_hfns_orig_loop(
      al_tail(hfns),
      wmap,
      al_cons(al_cons(al_if(al_is_null(w0), [&]() { return xa_air_hfn_weight(af); }, [&]() { return w0; }), f), acc)
    );
  }
}

/// Find the bucket index in `[0, k)` with minimum current load (breaking ties by smallest index).
[[nodiscard]] AlVal xa_air_lpt_min_idx(auto loads, auto i, auto k, auto best_i, auto best_v) {
  if (i >= k) {
    return best_i;
  } else {
    const auto v = al_vec_ref(loads, i);
    if (v < best_v) {
      return xa_air_lpt_min_idx(loads, al_fx_add(i, int64_t{1}), k, i, v);
    } else {
      return xa_air_lpt_min_idx(loads, al_fx_add(i, int64_t{1}), k, best_i, best_v);
    }
  }
}

/// Greedily assign descending weighted items to the lightest of `k` buckets (deterministic LPT scheduling).
[[nodiscard]] AlVal xa_air_lpt_assign(auto witems, auto loads, auto bmap, auto k) {
  if (al_is_null(witems)) {
    return al_cons(loads, bmap);
  } else {
    const auto wi = al_head(witems);
    const auto w = al_head(wi);
    const auto it = al_tail(wi);
    const auto bi = xa_air_lpt_min_idx(loads, int64_t{1}, k, int64_t{0}, al_at_c<0>(loads));
    const auto nloads = al_vec_set(loads, bi, al_fx_add(al_vec_ref(loads, bi), w));
    const auto cur = xa_sb_get_val(bi, bmap);
    const auto nbmap = xa_sb_put(bi, al_cons(it, cur), bmap);
    return xa_air_lpt_assign(al_tail(witems), nloads, nbmap, k);
  }
}

/// Collect non-empty LPT buckets as `(load . forward-items)` pairs for heaviest-first work-stealing ordering.
[[nodiscard]] AlVal xa_air_lpt_collect(auto loads, auto bmap, auto i, auto k, auto acc) {
  if (i >= k) {
    return al_reverse(acc);
  } else {
    const auto rev = xa_sb_get_val(i, bmap);
    if (al_is_null(rev)) {
      return xa_air_lpt_collect(loads, bmap, al_fx_add(i, int64_t{1}), k, acc);
    } else {
      return xa_air_lpt_collect(
        loads,
        bmap,
        al_fx_add(i, int64_t{1}),
        k,
        al_cons(al_cons(al_vec_ref(loads, i), al_reverse(rev)), acc)
      );
    }
  }
}

/// Strip total-load keys from sorted LPT buckets to produce the final chunk list (heaviest chunk first).
[[nodiscard]] AlVal xa_air_lpt_strip_loads(auto wbuckets, auto acc) {
  if (al_is_null(wbuckets)) {
    return al_reverse(acc);
  } else {
    return xa_air_lpt_strip_loads(al_tail(wbuckets), al_cons(al_tail(al_head(wbuckets)), acc));
  }
}

/// Partition weighted items into up to `nchunks` deterministic LPT buckets ordered heaviest-first for `pmap-vec`.
[[nodiscard]] AlVal xa_air_lpt_partition(auto witems, auto nchunks) {
  if (al_is_null(witems)) {
    return nullptr;
  } else {
    const auto n = xa_list_len(witems);
    const auto k = al_if((n < nchunks), [&]() { return n; }, [&]() { return nchunks; });
    const auto sorted = xa_air_wsort_desc(witems);
    const auto res = xa_air_lpt_assign(sorted, al_i64_vec_make(k, int64_t{0}), AlMap{}, k);
    const auto raw_b = xa_air_lpt_collect(al_head(res), al_tail(res), int64_t{0}, k, nullptr);
    return xa_air_lpt_strip_loads(xa_air_wsort_desc(raw_b), nullptr);
  }
}

/// Choose deterministic user chunk count fitting per-chunk allocations inside the 16 MiB worker nursery.
[[nodiscard]] AlVal xa_air_choose_nchunks(auto n, auto unified_jit_p) {
  if (n >= int64_t{256}) {
    return int64_t{16};
  } else if (n >= int64_t{48}) {
    if (al_truthy(unified_jit_p)) {
      return int64_t{11};
    } else {
      return int64_t{12};
    }
  } else if (al_truthy(unified_jit_p)) {
    return int64_t{7};
  } else {
    return int64_t{8};
  }
}

/// Lower a list of scanned definitions to AIR-H, using LPT-balanced parallel chunks from 64 defs on.
[[nodiscard]] AlVal xa_air_m4b_lower_defs_par(auto defs, auto sigs, auto top_fn, auto pure_clo) {
  const auto n = xa_list_len(defs);
  if (n >= int64_t{64}) {
    const auto k = ((n >= int64_t{160}) ? int64_t{16} : int64_t{8});
    const auto chunks = xa_air_lpt_partition(xa_air_weight_defs_loop(defs, nullptr), k);
    const auto tasks = xa_air_mk_lower_tasks(chunks, int64_t{0}, sigs, top_fn, pure_clo, nullptr);
    return xa_air_merge_lower_chunks(
      al_pmap(xa_air_par_lower_chunk, tasks),
      int64_t{0},
      nullptr,
      nullptr
    );
  } else {
    const auto r = xa_air_par_lower_chunk(al_list(int64_t{0}, defs, sigs, top_fn, pure_clo));
    if (al_truthy(xa_air_err_p(r))) {
      throw std::runtime_error(al_str(al_tail(r)));
    } else {
      return al_tail(r);
    }
  }
}

/// Pack LPT def chunks into a vector of `xa-air-par-lower-chunk` tasks with disjoint data-label base IDs.
[[nodiscard]] AlVal xa_air_mk_lower_tasks(auto chunks, auto idx, auto sigs, auto top_fn, auto pure_clo, auto acc) {
  if (al_is_null(chunks)) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    return xa_air_mk_lower_tasks(
      al_tail(chunks),
      al_fx_add(idx, int64_t{1}),
      sigs,
      top_fn,
      pure_clo,
      al_cons(al_list(
        (al_fx_add(idx, int64_t{1}) * int64_t{1000000}),
        al_head(chunks),
        sigs,
        top_fn,
        pure_clo
      ), acc)
    );
  }
}

/// Prove a private definition has no remaining direct call, tail call, or closure reference.
[[nodiscard]] AlVal xa_air_m4b_inline_live_name(auto op, auto args, auto candidates, auto live) {
  if (al_truthy(xa_air_v_call_op_p(op)) || al_equal(op, "h.clo.new")) {
    const auto name = xa_air_v_callee_name(args);
    if (al_has(candidates, name)) {
      return al_put(live, name, true);
    } else {
      return live;
    }
  } else {
    return live;
  }
}

/// Accumulate candidate references in one lowered instruction vector.
[[nodiscard]] AlVal xa_air_m4b_inline_live_insts(auto ins, auto i, auto n, auto candidates, auto live) {
  if (i >= n) {
    return live;
  } else {
    const auto in = al_at(ins, i);
    return xa_air_m4b_inline_live_insts(
      ins,
      al_fx_add(i, int64_t{1}),
      n,
      candidates,
      xa_air_m4b_inline_live_name(xa_air_inst_op(in), xa_air_inst_args(in), candidates, live)
    );
  }
}

/// Include terminators so a surviving tail call keeps its target and closure metadata.
[[nodiscard]] AlVal xa_air_m4b_inline_live_blocks(auto blocks, auto i, auto n, auto candidates, auto live) {
  if (i >= n) {
    return live;
  } else {
    const auto b = al_at(blocks, i);
    const auto ins = xa_air_blk_insts(b);
    const auto term = xa_air_blk_term(b);
    const auto next = xa_air_m4b_inline_live_name(
      xa_air_term_op(term),
      xa_air_term_args(term),
      candidates,
      live
    );
    return xa_air_m4b_inline_live_blocks(
      blocks,
      al_fx_add(i, int64_t{1}),
      n,
      candidates,
      xa_air_m4b_inline_live_insts(ins, int64_t{0}, al_len(ins), candidates, next)
    );
  }
}

/// Scan all rewritten functions, including top-level and lifted closures, before filtering any definitions.
[[nodiscard]] AlVal xa_air_m4b_inline_live_fns(auto fns, auto candidates, auto live) {
  if (al_is_null(fns)) {
    return live;
  } else {
    const auto blocks = xa_air_fn_blocks(al_head(fns));
    return xa_air_m4b_inline_live_fns(
      al_tail(fns),
      candidates,
      xa_air_m4b_inline_live_blocks(blocks, int64_t{0}, al_len(blocks), candidates, live)
    );
  }
}

/// Keep emitted code in order; retain runtime hooks even when they have no source-level callers.
[[nodiscard]] AlVal xa_air_m4b_inline_shake_fns(auto fns, auto candidates, auto live, auto dead, auto kept) {
  if (al_is_null(fns)) {
    return al_cons(al_reverse(kept), dead);
  } else {
    const auto fn = al_head(fns);
    const auto name = xa_air_fn_name(fn);
    if (al_has(candidates, name) &&
      (!(al_has(live, name))) &&
      (!al_truthy(xa_fp_std_hook_p(name))) &&
      (!al_truthy(xa_air_rt_jit_fn_name_p(name)))) {
      return xa_air_m4b_inline_shake_fns(
        al_tail(fns),
        candidates,
        live,
        al_put(dead, name, true),
        kept
      );
    } else {
      return xa_air_m4b_inline_shake_fns(al_tail(fns), candidates, live, dead, al_cons(fn, kept));
    }
  }
}

/// Drop closure and backtrace data for the private definitions removed from codegen.
[[nodiscard]] AlVal xa_air_m4b_inline_keep_ord(auto names, auto dead, auto acc) {
  if (al_is_null(names)) {
    return al_reverse(acc);
  } else {
    return xa_air_m4b_inline_keep_ord(
      al_tail(names),
      dead,
      al_if(al_has(dead, al_head(names)), [&]() { return acc; }, [&]() { return al_cons(al_head(names), acc); })
    );
  }
}

/// Keep just the codegen flags and literal IDs that M4b fused workers consume; the parent retains analysis state.
[[nodiscard]] AlVal xa_air_m4b_worker_cmod(auto mod, auto prof) {
  return make_xa_cmod(
    nullptr,
    nullptr,
    xa_cmod_xcmid(mod),
    al_if(al_truthy(prof), [&]() { return xa_cmod_xcmfuns(mod); }, [&]() { return nullptr; }),
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    xa_cmod_xcmsyms(mod),
    nullptr,
    xa_cmod_xcmstrs(mod),
    nullptr,
    xa_cmod_xcmbigs(mod),
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    xa_cmod_xcmprof(mod),
    xa_cmod_xcmobjpfx(mod),
    xa_cmod_xcmpure(mod),
    xa_cmod_o2_p(mod),
    xa_cmod_xcmqlbls(mod),
    xa_cmod_xcmdbg(mod)
  );
}

/// Fused M4b parallel worker: lowers a slice of defs to AIR, specializes known local closures when inline-p is set,
/// registers lifted lambdas, and compiles each function into a packed x86-64 chunk.
[[nodiscard]] AlVal xa_air_m4b_par_fused_chunk(auto task) {
  const auto k = al_nth(int64_t{0}, task);
  const auto base_id = al_nth(int64_t{1}, task);
  const auto base_did = al_nth(int64_t{2}, task);
  const auto chunk_defs = al_nth(int64_t{3}, task);
  const auto cmodp = al_nth(int64_t{4}, task);
  const auto fn_sigs = al_nth(int64_t{5}, task);
  const auto flm_in = al_nth(int64_t{6}, task);
  const auto fn_lbl_map0 = al_if(((!al_is_null(flm_in)) && al_has(flm_in, al_sym("xa-fpx-preconditions"))), [&]() { return flm_in; }, [&]() { return xa_be_x64_fpx_label_map(flm_in); });
  const auto top_fn = al_nth(int64_t{7}, task);
  const auto wopts = al_nth(int64_t{8}, task);
  const auto init_jit_p = al_nth(int64_t{0}, wopts);
  const auto prof = al_nth(int64_t{1}, wopts);
  const auto inline_p = al_nth(int64_t{2}, wopts);
  const auto pure_clo = al_nth(int64_t{3}, wopts);
  const auto wt4 = al_tail(al_tail(al_tail(al_tail(wopts))));
  const auto hoist_bclo = al_if(al_is_pair(wt4), [&]() { return al_head(wt4); }, [&]() { return nullptr; });
  const auto hoist_tgt = al_if((al_is_pair(wt4) && al_is_pair(al_tail(wt4))), [&]() { return al_head(al_tail(wt4)); }, [&]() { return nullptr; });
  const auto st0 = xa_air_l_mk_st(fn_sigs, AlMap{}, nullptr, base_did);
  const auto st0a = xa_air_l_st_set_opts(st0, pure_clo, nullptr, nullptr, top_fn);
  const auto lr = xa_air_l_lower_defs_loop(chunk_defs, st0a, nullptr);
  if (al_truthy(xa_air_err_p(lr))) {
    throw std::runtime_error(al_str(al_tail(lr)));
  } else {
    const auto hfuncs = al_head(al_tail(lr));
    const auto chunk_data = al_tail(al_tail(lr));
    const auto data_map = xa_air_build_data_map_loop(chunk_data, AlMap{});
    const auto data_kinds = xa_air_h2l_build_data_kinds(chunk_data, AlMap{});
    const auto hfuncs1 = al_if(al_truthy(inline_p), [&]() { return xa_air_opt_h_known_clo_local(hfuncs); }, [&]() { return hfuncs; });
    const auto objpfx = xa_cat3("_c", al_str(k), "_");
    const auto fn_lbl_map = xa_air_reg_lifted_lams_pfx_loop(hfuncs1, fn_lbl_map0, objpfx, int64_t{0});
    const auto m0 = xa_cmod_upd(
      cmodp,
      al_sym(":code"),
      nullptr,
      al_sym(":cold"),
      nullptr,
      al_sym(":id"),
      base_id,
      al_sym(":lams"),
      nullptr,
      al_sym(":symord"),
      nullptr,
      al_sym(":strord"),
      nullptr,
      al_sym(":bigord"),
      nullptr,
      al_sym(":quos"),
      nullptr,
      al_sym(":data"),
      xa_air_emit_lam_clos_loop(hfuncs1, fn_lbl_map, top_fn, fn_lbl_map0, nullptr),
      al_sym(":dbg"),
      xa_dws_dbg_worker(xa_cmod_xcmdbg(cmodp), base_id)
    );
    const auto bclo_tbl = [&]() -> AlVal {
      if (al_truthy(init_jit_p)) {
        return AlMap{};
      } else if (!al_is_null(hoist_bclo)) {
        return hoist_bclo;
      } else {
        return xa_air_rt_bclo_table();
      }
    }();
    const auto target = al_if(al_is_null(hoist_tgt), [&]() { return xa_air_ra_target_x64(); }, [&]() { return hoist_tgt; });
    const auto pctx = al_if(al_is_null(prof), [&]() { return nullptr; }, [&]() { return al_cons(xa_cmod_xcmfuns(m0), top_fn); });
    const auto res = xa_air_m4b_par_fused_chunk_loop(
      hfuncs1,
      data_kinds,
      fn_lbl_map,
      data_map,
      bclo_tbl,
      m0,
      xa_stream_new(int64_t{0}, nullptr),
      nullptr,
      target,
      init_jit_p,
      AlMap{},
      nullptr,
      AlMap{},
      nullptr,
      pctx,
      nullptr
    );
    const auto mf = al_nth(int64_t{0}, res);
    const auto csst = al_nth(int64_t{1}, res);
    const auto sdefs = al_nth(int64_t{2}, res);
    const auto jit0 = al_nth(int64_t{3}, res);
    const auto bseen0 = al_nth(int64_t{4}, res);
    const auto bacc0 = al_nth(int64_t{5}, res);
    const auto rt_refs = al_nth(int64_t{6}, res);
    const auto b1 = al_if((al_truthy(jit0) || al_is_null(chunk_data)), [&]() { return al_cons(bseen0, bacc0); }, [&]() { return xa_air_rt_scan_sexp_bclos(chunk_data, bclo_tbl, bseen0, bacc0); });
    const auto mfd = xa_cmod_xcmdata(mf);
    const auto mfq = xa_cmod_xcmquos(mf);
    const auto b2 = al_if((al_truthy(jit0) || al_is_null(mfd)), [&]() { return b1; }, [&]() { return xa_air_rt_scan_sexp_bclos(mfd, bclo_tbl, al_head(b1), al_tail(b1)); });
    const auto b3 = al_if((al_truthy(jit0) || al_is_null(mfq)), [&]() { return b2; }, [&]() { return xa_air_rt_scan_sexp_bclos(mfq, bclo_tbl, al_head(b2), al_tail(b2)); });
    const auto bclos = al_if(al_truthy(jit0), [&]() { return nullptr; }, [&]() { return al_reverse(al_tail(b3)); });
    const auto jit_f = al_or(jit0, [&]() -> AlVal { return xa_air_m4b_any_full_runtime_ref_p(bclos); });
    const auto cpos0 = al_head(csst);
    const auto cpad = xa_align16_pad(cpos0);
    const auto cpos = al_fx_add(cpos0, cpad);
    const auto cacc = xa_push_nops(cpad, al_nth(int64_t{2}, csst));
    const auto packed = xa_par_pack_cacc(cacc, int64_t{0}, nullptr, nullptr);
    const auto pchunk = al_list(
      cpos,
      al_nth(int64_t{0}, packed),
      al_nth(int64_t{1}, packed),
      al_nth(int64_t{2}, packed),
      sdefs,
      xa_cmod_xcmcold(mf),
      xa_cmod_xcmsymord(mf),
      xa_cmod_xcmstrord(mf),
      xa_cmod_xcmbigord(mf),
      mfq,
      mfd,
      xa_cmod_xcmdbg(mf)
    );
    return al_list(
      pchunk,
      jit_f,
      bclos,
      al_if(al_truthy(jit_f), [&]() { return nullptr; }, [&]() { return rt_refs; })
    );
  }
}

/// Sum cons-cell counts of all static quote images (`>= xa-qs-min-cells` cells) in `(qid . qv)` list `quos`.
// local
[[nodiscard]] AlVal xa_air_m4b_qs_cells_sum(auto quos, auto acc) {
  if (al_is_null(quos)) {
    return acc;
  } else {
    const auto qv = al_tail(al_head(quos));
    const auto n = al_if(al_is_pair(qv), [&]() { return xa_qs_cells_loop(al_list(qv), int64_t{0}); }, [&]() { return int64_t{-1}; });
    return xa_air_m4b_qs_cells_sum(
      al_tail(quos),
      al_if((n >= xa_qs_min_cells()), [&]() { return al_fx_add(acc, n); }, [&]() { return acc; })
    );
  }
}

/// Convert total static quote image cell count `qs-cells` into exact `xa_qs_*` prefault helper roots.
// local
[[nodiscard]] AlVal xa_air_m4b_qs_roots(auto qs_cells) {
  if (qs_cells <= int64_t{0}) {
    return nullptr;
  } else if (qs_cells >= int64_t{65536}) {
    return al_list("rt_w2s_qs_prefault", "rt_w2s_qs_pf_kick");
  } else {
    return al_list("rt_w2s_qs_pf_kick");
  }
}

/// Unpack parallel fused M4b worker results into chunks while merging JIT flags, static quote cell totals, and
/// deduplicated runtime refs (including exact bigint/quote initializer roots discovered per chunk).
[[nodiscard]] AlVal xa_air_m4b_unpack_fused_loop(auto raw_vec, auto idx, auto n, auto chunks_rev, auto jit_p, auto bseen, auto bacc, auto rseen, auto racc, auto qs_cells) {
  if (idx >= n) {
    return al_list(
      xa_air_list_to_vec(al_reverse(chunks_rev)),
      jit_p,
      al_reverse(bacc),
      racc,
      qs_cells
    );
  } else {
    const auto it = al_at(raw_vec, idx);
    const auto pch = al_nth(int64_t{0}, it);
    const auto cjit = al_nth(int64_t{1}, it);
    const auto cbclos = al_nth(int64_t{2}, it);
    const auto crefs = al_nth(int64_t{3}, it);
    const auto njit = al_or(jit_p, [&]() -> AlVal { return cjit; });
    const auto cquos = al_nth(int64_t{9}, pch);
    const auto nqs = al_if(al_truthy(njit), [&]() { return qs_cells; }, [&]() { return xa_air_m4b_qs_cells_sum(cquos, qs_cells); });
    const auto qrefs0 = al_if((al_truthy(njit) || al_is_null(al_nth(int64_t{8}, pch))), [&]() { return nullptr; }, [&]() { return al_list("rt_cstr_to_num"); });
    const auto qrefs = al_if(al_truthy(njit), [&]() { return nullptr; }, [&]() { return xa_air_rt_scan_quos_roots(cquos, nullptr, qrefs0); });
    const auto crefs1 = al_if(al_is_null(qrefs), [&]() { return crefs; }, [&]() { return xa_rev_prepend(qrefs, crefs); });
    const auto br = al_if(al_truthy(njit), [&]() { return al_cons(bseen, bacc); }, [&]() { return xa_air_m4b_dedup_refs_loop(cbclos, bseen, bacc); });
    const auto rr = al_if(al_truthy(njit), [&]() { return al_cons(rseen, racc); }, [&]() { return xa_air_m4b_dedup_refs_loop(crefs1, rseen, racc); });
    return xa_air_m4b_unpack_fused_loop(
      raw_vec,
      al_fx_add(idx, int64_t{1}),
      n,
      al_cons(pch, chunks_rev),
      njit,
      al_head(br),
      al_tail(br),
      al_head(rr),
      al_tail(rr),
      nqs
    );
  }
}

/// Select the raw (unlowered) portable runtime for an air-m4b x86-64 compile: (data rforms sigs lbl-map), the full
/// runtime when the program can JIT (using single-pass fast loading when templates exist), else shaken routines plus kept-name set.
[[nodiscard]] AlVal xa_air_m4b_select_rt_raw(auto u_refs, auto cmod0b, auto uses_jit_p, auto bclo_refs0, auto has_quos_p, auto bclo_tbl) {
  return xa_air_m4b_select_rt_raw_indexed(
    u_refs,
    cmod0b,
    uses_jit_p,
    bclo_refs0,
    has_quos_p,
    bclo_tbl,
    nullptr
  );
}

/// Use dependency prefixes from the same index used by the linker, falling back to the raw graph for missing records.
/// With a complete index (every shard has its link line and every reached routine a record) a non-sandbox compile
/// selects, orders and filters the runtime from the tables alone (`xa-air-m4b-select-rt-tmpl`).
[[nodiscard]] AlVal xa_air_m4b_select_rt_raw_indexed(auto u_refs, auto cmod0b, auto uses_jit_p, auto bclo_refs0, auto has_quos_p, auto bclo_tbl, auto index) {
  return xa_air_m4b_select_rt_raw_prep(
    u_refs,
    cmod0b,
    uses_jit_p,
    bclo_refs0,
    has_quos_p,
    bclo_tbl,
    index,
    nullptr,
    true
  );
}

/// Select the runtime using the fused wave's preparation `prep` when available.
[[nodiscard]] AlVal xa_air_m4b_select_rt_raw_prep(auto u_refs, auto cmod0b, auto uses_jit_p, auto bclo_refs0, auto has_quos_p, auto bclo_tbl, auto index, auto prep, auto compact_p) {
  if (al_truthy(uses_jit_p)) {
    if (al_truthy(xa_air_m4b_tmpl_have_p())) {
      return xa_comp_rt_full_fast();
    } else {
      return xa_air_rt_full_raw_and_lbl_map();
    }
  } else {
    const auto cli_main_p = xa_air_m4b_main_export_p(cmod0b);
    const auto dd_p = al_or(
      xa_air_rt_in_list_p("rt_b_cli_args", u_refs),
      [&]() -> AlVal {
        return xa_air_rt_in_list_p("rt_clo_cli_args", bclo_refs0);
      }
    );
    const auto bclo_fns = xa_air_m4b_bclo_target_fns(bclo_refs0, bclo_tbl, nullptr);
    const auto init_q = xa_air_rt_scan_quos_roots(
      xa_cmod_xcmquos(cmod0b),
      nullptr,
      al_if(al_is_null(xa_cmod_xcmbigord(cmod0b)), [&]() { return nullptr; }, [&]() { return al_list("rt_cstr_to_num"); })
    );
    const auto q_extra = [&]() -> AlVal {
      if (al_is_pair(has_quos_p)) {
        return has_quos_p;
      } else if (al_is_null(has_quos_p)) {
        return nullptr;
      } else {
        return al_list(
          "rt_w2s_qs_prefault",
          "rt_w2s_qs_pf_kick",
          "rt_w2p_alloc_vec_nil",
          "rt_b_cons",
          "rt_b_map_from_pairs",
          "rt_f64_box",
          "rt_cstr_to_num"
        );
      }
    }();
    const auto u_all = xa_append_fast(bclo_fns, xa_append_fast(init_q, q_extra));
    const auto er0 = [&]() -> AlVal {
      if (al_truthy(compact_p)) {
        const auto sb = xa_air_m4b_static_rt_roots_compact(dd_p);
        const auto s1 = al_if(al_truthy(cli_main_p), [&]() { return sb; }, [&]() { return xa_rev_prepend(xa_air_m4b_generic_cli_roots(), sb); });
        return xa_rev_prepend(u_all, s1);
      } else {
        return xa_rev_prepend(
          q_extra,
          al_cons("rt_cstr_to_num", al_cons("rt_f64_box", al_cons("rt_w2p_alloc_vec_nil", xa_air_m4b_extra_roots_opts(cmod0b, bclo_refs0, bclo_tbl, nullptr))))
        );
      }
    }();
    const auto roots = al_if(al_truthy(cli_main_p), [&]() { return er0; }, [&]() { return xa_air_m4b_unbacked_jit_roots(u_refs, bclo_refs0, er0, compact_p); });
    const auto daemon_p = xa_air_m4b_daemon_export_p(cmod0b);
    const auto all_zero_p = al_and(
      (!al_truthy(cli_main_p)),
      [&]() -> AlVal {
        return xa_air_m4b_exports_all_zero_p(cmod0b);
      }
    );
    const auto has_repl_p = al_and(
      (!al_truthy(cli_main_p)),
      [&]() -> AlVal {
        return xa_air_m4b_exports_has_repl_step_p(cmod0b);
      }
    );
    const auto alts = [&]() -> AlVal {
      if (al_truthy(compact_p)) {
        return xa_air_rt_compact_elf_alts_ext(
          u_refs,
          u_all,
          roots,
          daemon_p,
          cmod0b,
          cli_main_p,
          all_zero_p,
          has_repl_p
        );
      } else {
        return nullptr;
      }
    }();
    const auto par_p = al_or(
      xa_air_rt_refs_use_par_p(u_refs),
      [&]() -> AlVal {
        return xa_air_rt_refs_use_par_p(roots);
      }
    );
    const auto link_mode = al_if(al_truthy(compact_p), [&]() { return al_cons(al_sym("compact"), alts); }, [&]() { return true; });
    const auto fast = [&]() -> AlVal {
      if (al_is_null(index) || al_truthy(xa_cmod_sandbox_p(cmod0b))) {
        return nullptr;
      } else {
        return xa_air_m4b_select_rt_tmpl_alts(
          index,
          u_refs,
          roots,
          bclo_tbl,
          prep,
          compact_p,
          alts,
          par_p
        );
      }
    }();
    if (!al_is_null(fast)) {
      return fast;
    } else {
      const auto r1 = xa_air_rt_shaken_raw_from_refs_opts("x86-64", u_refs, roots, link_mode, index);
      const auto v1 = al_nth(int64_t{4}, r1);
      if (al_truthy(xa_sb_has_p("rt_b_xa_jit_sandbox_isolated", v1)) &&
        (!(al_truthy(xa_sb_has_p("rt_sandbox_worker_main", v1))))) {
        return xa_air_rt_shaken_raw_from_refs_opts(
          "x86-64",
          u_refs,
          al_cons("rt_sandbox_worker_main", roots),
          link_mode,
          index
        );
      } else {
        return r1;
      }
    }
  }
}

/// Template-only runtime selection for a static x86-64 compile with explicit compact alias list `alts`.
// local
[[nodiscard]] AlVal xa_air_m4b_select_rt_tmpl_alts(auto index, auto u_refs, auto roots, auto bclo_tbl, auto prep, auto compact_p, auto alts, auto par_p) {
  const auto li = xa_air_m4b_tmpl_standalone_link_info_alts(index, alts);
  if (al_is_null(li)) {
    return nullptr;
  } else {
    const auto rnames = al_head(li);
    const auto recs = al_nth(int64_t{2}, li);
    const auto wl0 = [&]() -> AlVal {
      if (al_truthy(compact_p)) {
        return xa_rev_prepend(xa_air_rt_compact_core_roots(), xa_rev_prepend(roots, u_refs));
      } else {
        return xa_air_m4b_tmpl_err_roots(
          rnames,
          xa_rev_prepend(xa_air_rt_shake_core_roots(), xa_rev_prepend(roots, u_refs))
        );
      }
    }();
    const auto seed = [&]() -> AlVal {
      if ((!al_truthy(compact_p)) &&
        (!al_is_null(prep)) &&
        (!al_is_null(al_at_c<4>(prep))) &&
        al_eq(compact_p, al_at_c<7>(prep)) &&
        (!al_truthy(par_p))) {
        return al_at_c<4>(prep);
      } else {
        return AlMap{};
      }
    }();
    const auto v0 = xa_air_m4b_tmpl_reach(wl0, seed, recs, al_head(al_tail(li)), bclo_tbl, index);
    const auto v1 = [&]() -> AlVal {
      if ((!al_is_null(v0)) &&
        al_truthy(xa_sb_has_p("rt_b_xa_jit_sandbox_isolated", v0)) &&
        (!(al_truthy(xa_sb_has_p("rt_sandbox_worker_main", v0))))) {
        return xa_air_m4b_tmpl_reach(
          al_list("rt_sandbox_worker_main"),
          v0,
          recs,
          al_head(al_tail(li)),
          bclo_tbl,
          index
        );
      } else {
        return v0;
      }
    }();
    const auto kept = al_if(al_is_null(v1), [&]() { return nullptr; }, [&]() { return xa_air_m4b_tmpl_kept(rnames, v1, recs, nullptr); });
    if (xa_list_len(kept) < int64_t{2}) {
      return nullptr;
    } else if (al_is_null(prep)) {
      return al_list(xa_comp_rt_live_data_select(v1), kept, nullptr, nullptr, v1);
    } else {
      const auto live = xa_air_rt_live_data_items(al_at_c<1>(prep), v1, nullptr, nullptr);
      return al_list(al_head(live), kept, nullptr, nullptr, v1, al_list(al_tail(live)));
    }
  }
}

/// Template-only runtime selection for a static x86-64 compile using the default standalone JIT alias set.
[[nodiscard]] AlVal xa_air_m4b_select_rt_tmpl(auto index, auto u_refs, auto roots, auto bclo_tbl, auto prep, auto compact_p) {
  return xa_air_m4b_select_rt_tmpl_alts(
    index,
    u_refs,
    roots,
    bclo_tbl,
    prep,
    compact_p,
    al_if(al_truthy(compact_p), [&]() { return xa_air_rt_standalone_jit_alts(); }, [&]() { return nullptr; }),
    true
  );
}

/// M4b Stage 2 from pre-scanned user runtime refs: shake (or keep whole for JIT hosts) and lower-compile the runtime,
/// stream trampolines + compat/stubs from offset 176 (or 272 when `jit-note-p` reserves the AIR JIT ELF note), and
/// collect `rt_jit_symtab` entries; returns (cmod sst bclo-refs jit-syms cli-main-p rt-kept).
[[nodiscard]] AlVal xa_air_m4b_stage2_rt_from_refs(auto u_refs, auto cmod0b, auto uses_jit_p, auto bclo_refs0, auto has_quos_p, auto jit_note_p, auto compact_p) {
  return xa_air_m4b_stage2_rt_prep_tbl(
    u_refs,
    cmod0b,
    uses_jit_p,
    bclo_refs0,
    has_quos_p,
    jit_note_p,
    nullptr,
    compact_p,
    nullptr
  );
}

/// Link the selected runtime, reusing the fused wave's prepared index, trampolines, roots and data when available.
/// A JIT ELF note moves the code offset, so its link must rebuild the trampoline stream.
[[nodiscard]] AlVal xa_air_m4b_stage2_rt_prep(auto u_refs, auto cmod0b, auto uses_jit_p, auto bclo_refs0, auto has_quos_p, auto jit_note_p, auto prep, auto compact_p) {
  return xa_air_m4b_stage2_rt_prep_tbl(
    u_refs,
    cmod0b,
    uses_jit_p,
    bclo_refs0,
    has_quos_p,
    jit_note_p,
    prep,
    compact_p,
    nullptr
  );
}

/// `xa-air-m4b-stage2-rt-prep` reusing a hoisted `bclo-tbl0` and lazily indexing only the needed template variant/pieces.
// local
[[nodiscard]] AlVal xa_air_m4b_stage2_rt_prep_tbl(auto u_refs, auto cmod0b, auto uses_jit_p, auto bclo_refs0, auto has_quos_p, auto jit_note_p, auto prep, auto compact_p, auto bclo_tbl0) {
  const auto bclo_tbl = al_if(al_is_null(bclo_tbl0), [&]() { return xa_air_rt_bclo_table(); }, [&]() { return bclo_tbl0; });
  const auto index = al_if(al_is_null(prep), [&]() { return xa_comp_tmpl_index_fast(xa_air_m4b_tmpl_texts(), xa_cmod_o2_p(cmod0b)); }, [&]() { return al_at_c<5>(prep); });
  const auto raw = xa_air_m4b_select_rt_raw_prep(
    u_refs,
    cmod0b,
    uses_jit_p,
    bclo_refs0,
    has_quos_p,
    bclo_tbl,
    index,
    prep,
    compact_p
  );
  const auto rt_data = al_nth(int64_t{0}, raw);
  const auto rt_rforms = al_nth(int64_t{1}, raw);
  const auto rt_fn_lbl_map = al_nth(int64_t{3}, raw);
  const auto rt_kept = al_if(al_truthy(uses_jit_p), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{4}, raw); });
  const auto cli_main_p = al_and(
    (!al_truthy(uses_jit_p)),
    [&]() -> AlVal {
      return xa_air_m4b_main_export_p(cmod0b);
    }
  );
  const auto tramp_ir = al_if((al_truthy(compact_p) && (!al_truthy(uses_jit_p))), [&]() { return xa_air_m4b_trampoline_ir_mask(xa_air_m4b_tramp_mask_from_kept(cli_main_p, rt_kept, u_refs, bclo_refs0)); }, [&]() { return xa_air_m4b_trampoline_ir_opts(cli_main_p); });
  const auto sst1a = xa_stream_add_ir(
    tramp_ir,
    int64_t{4194304},
    xa_stream_new(
      al_if(al_truthy(jit_note_p), [&]() { return xa_elf_air_jit_code_off(); }, [&]() { return xa_elf_code_off(); }),
      nullptr
    )
  );
  const auto sst1 = [&]() -> AlVal {
    if (al_truthy(uses_jit_p)) {
      return xa_stream_add_ir(xa_air_m4b_jit_compat_ir(), int64_t{4194304}, sst1a);
    } else {
      const auto stubs = xa_air_m4b_nonjit_stubs_ir(rt_kept);
      if (al_is_null(stubs)) {
        return sst1a;
      } else {
        return xa_stream_add_ir(stubs, int64_t{4194304}, sst1a);
      }
    }
  }();
  const auto rpr = xa_air_par_lower_compile_rt(
    rt_rforms,
    "x86-64",
    al_nth(int64_t{2}, raw),
    al_if(al_truthy(uses_jit_p), [&]() { return nullptr; }, [&]() { return bclo_tbl; }),
    rt_data,
    rt_fn_lbl_map,
    nullptr,
    cmod0b,
    sst1,
    index
  );
  const auto cmod0d = al_nth(int64_t{0}, rpr);
  const auto sst2a = al_nth(int64_t{1}, rpr);
  const auto sst2 = [&]() -> AlVal {
    if (al_truthy(uses_jit_p)) {
      return sst2a;
    } else {
      return al_list(
        al_head(sst2a),
        xa_m4b_apply_zero_stub_lbls(xa_air_rt_zero_stub_alts(), al_nth(int64_t{1}, sst2a)),
        al_nth(int64_t{2}, sst2a)
      );
    }
  }();
  const auto bclo_refs = [&]() -> AlVal {
    if (al_truthy(uses_jit_p)) {
      return al_map_keys(bclo_tbl);
    } else if (al_is_pair(al_nth(int64_t{5}, raw))) {
      return xa_air_m4b_merge_bclos(
        bclo_refs0,
        xa_air_rt_bclo_refs_from_lists(
          al_nth(int64_t{2}, rpr),
          al_head(al_nth(int64_t{5}, raw))
        )
      );
    } else {
      return xa_air_m4b_merge_bclos(
        bclo_refs0,
        xa_air_rt_bclo_refs_from_fn_lists(al_nth(int64_t{2}, rpr), rt_data, nullptr, bclo_tbl)
      );
    }
  }();
  const auto jit_syms = [&]() -> AlVal {
    if (al_truthy(uses_jit_p)) {
      const auto rt_data0 = xa_air_m4b_rt_data_opts_tbl(bclo_refs, nullptr, bclo_tbl);
      const auto def_lbls = xa_air_m4b_collect_data_lbls(
        rt_data0,
        xa_lbl_put("xa_bss_base", true, al_nth(int64_t{1}, sst2))
      );
      return xa_air_rt_filter_defined_syms(
        xa_air_rt_jit_syms_x64(rt_fn_lbl_map, xa_be_x64_fpx_user_table()),
        def_lbls,
        nullptr
      );
    } else {
      return nullptr;
    }
  }();
  return al_list(cmod0d, sst2, bclo_refs, jit_syms, cli_main_p, rt_kept);
}

/// Parallel worker lowering one slice of user defs to AIR-H and running H-opt -> H2L -> L-opt for M4b Stage 1.
[[nodiscard]] AlVal xa_air_m4b_par_vhl_chunk(auto task) {
  const auto base_did = al_nth(int64_t{0}, task);
  const auto chunk_defs = al_nth(int64_t{1}, task);
  const auto fn_sigs = al_nth(int64_t{2}, task);
  const auto top_fn = al_nth(int64_t{3}, task);
  const auto pure_clo = al_nth(int64_t{4}, task);
  const auto st0 = xa_air_l_mk_st(fn_sigs, AlMap{}, nullptr, base_did);
  const auto st0a = xa_air_l_st_set_opts(st0, pure_clo, nullptr, nullptr, top_fn);
  const auto lr = xa_air_l_lower_defs_loop(chunk_defs, st0a, nullptr);
  if (al_truthy(xa_air_err_p(lr))) {
    return lr;
  } else {
    const auto hfuncs = al_head(al_tail(lr));
    const auto chunk_data = al_tail(al_tail(lr));
    const auto data_kinds = xa_air_h2l_build_data_kinds(chunk_data, AlMap{});
    const auto lfuncs = xa_air_par_vhl_list(hfuncs, data_kinds, nullptr, nullptr);
    return xa_air_ok(al_cons(lfuncs, chunk_data));
  }
}

/// M4b Stage 1: prepare user module, lower & optimize user functions to AIR-L (parallel when large), and detect JIT/bclo usage.
// effects: (!jit !io !try)
[[nodiscard]] AlVal xa_air_m4b_stage1_user(auto forms, auto caps_str, auto shk, auto pure, auto o2) {
  return xa_air_m4b_stage1_user_mt(forms, caps_str, shk, pure, o2, nullptr);
}

/// `xa-air-m4b-stage1-user` for a multi-target object build (`mt-opts` from xa-mt-opts-mk; nil = stock ELF64).
// effects: (!jit !io !try)
[[nodiscard]] AlVal xa_air_m4b_stage1_user_mt(auto forms, auto caps_str, auto shk, auto pure, auto o2, auto mt_opts) {
  return xa_air_m4b_stage1_user_mt_opts(forms, caps_str, shk, pure, o2, mt_opts, nullptr);
}

/// Prepare lowered user AIR for multi-target callers, checking it against unprivileged rules under sandboxing or a cap grant.
// effects: (!jit !io !try)
[[nodiscard]] AlVal xa_air_m4b_stage1_user_mt_opts(auto forms, auto caps_str, auto shk, auto pure, auto o2, auto mt_opts, auto preempt_p) {
  return xa_air_m4b_stage1_user_mt_fpc(
    forms,
    caps_str,
    shk,
    pure,
    o2,
    mt_opts,
    preempt_p,
    nullptr
  );
}

/// `xa-air-m4b-stage1-user-mt-opts` threading an explicit `--fp-contract` override (`"fast"`, `"off"`, or `nil` for CLI fallback).
// effects: (!jit !io !try)
[[nodiscard]] AlVal xa_air_m4b_stage1_user_mt_fpc(auto forms, auto caps_str, auto shk, auto pure, auto o2, auto mt_opts, auto preempt_p, auto fp_contract) {
  const auto cmod00 = [&]() -> AlVal {
    if (al_is_null(mt_opts)) {
      return xa_xao_cmod_fp_contract_mode(
        xa_air_prep_cmod_opts(forms, caps_str, shk, nullptr, pure, o2, nullptr, nullptr, true),
        fp_contract
      );
    } else {
      return xa_xao_cmod_fp_contract_mode(
        xa_air_prep_cmod_core(
          forms,
          caps_str,
          shk,
          nullptr,
          pure,
          o2,
          nullptr,
          nullptr,
          true,
          xa_air_cli_tc_mode(),
          nullptr,
          nullptr,
          mt_opts
        ),
        fp_contract
      );
    }
  }();
  const auto cmod0 = al_if(al_truthy(preempt_p), [&]() { return xa_cmod_with_acr_preempt(cmod00); }, [&]() { return cmod00; });
  const auto top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), int64_t{0});
  const auto n_f0 = al_fx_add(xa_list_len(xa_cmod_xcmfunord(cmod0)), xa_list_len(xa_cmod_xcmtops(cmod0)));
  const auto fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
  const auto sb = xa_cmod_sandbox_p(cmod0);
  const auto verify_p = al_or(sb, [&]() -> AlVal { return (!al_is_null(xa_cmod_caps(cmod0))); });
  const auto par_p = (al_is_null(sb) &&
    al_is_null(verify_p) &&
    (n_f0 >= int64_t{160}) &&
    al_is_null(xa_air_wproof_module_proposals_p(cmod0)));
  const auto res_pr = [&]() -> AlVal {
    if (al_truthy(par_p)) {
      const auto sr = xa_air_l_scan_cmod(cmod0, top_fn, nullptr);
      if (al_truthy(xa_air_err_p(sr))) {
        throw std::runtime_error(al_str(al_tail(sr)));
      } else {
        const auto fn_sigs = al_nth(int64_t{0}, al_tail(sr));
        const auto defs = al_nth(int64_t{1}, al_tail(sr));
        const auto pure_clo = xa_air_l_cmod_pure_clo_p(cmod0, true);
        const auto n_defs = xa_list_len(defs);
        const auto nworkers = int64_t{8};
        const auto qd = al_div(n_defs, nworkers);
        const auto rd = al_mod(n_defs, nworkers);
        const auto tasks = xa_air_split_chunks_loop(
          defs,
          int64_t{0},
          nworkers,
          qd,
          rd,
          int64_t{0},
          int64_t{1000000},
          fn_sigs,
          top_fn,
          pure_clo,
          nullptr,
          nullptr,
          nullptr
        );
        const auto res_vec = al_pmap(xa_air_m4b_par_vhl_chunk, tasks);
        const auto mpr = xa_air_merge_lower_chunks(res_vec, int64_t{0}, nullptr, nullptr);
        const auto lfuncs = al_head(mpr);
        const auto mod_data = al_tail(mpr);
        const auto fn_lbl_map = xa_air_reg_lifted_lams_loop(lfuncs, fn_lbl_map0, int64_t{0});
        const auto cmod0b = xa_air_preintern_data_loop(
          mod_data,
          xa_air_emit_lam_clos(lfuncs, fn_lbl_map, top_fn, cmod0)
        );
        const auto data_map = xa_air_build_data_map_loop(mod_data, AlMap{});
        const auto lmod = xa_air_mk_mod("module", mod_data, lfuncs, al_list("target-independent"));
        return al_list(fn_lbl_map, cmod0b, data_map, lmod);
      }
    } else {
      const auto lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, al_list("module", true, nullptr));
      const auto hmod = [&]() -> AlVal {
        if (al_truthy(xa_air_err_p(lr))) {
          throw std::runtime_error(al_str(al_tail(lr)));
        } else {
          return al_tail(lr);
        }
      }();
      const auto mod_data = xa_air_mod_data(hmod);
      const auto data_map = xa_air_build_data_map_loop(mod_data, AlMap{});
      const auto lmod = xa_air_opt_compile_hmod(nullptr, hmod);
      const auto lfuncs = xa_air_mod_funcs(lmod);
      const auto fn_lbl_map = xa_air_reg_lifted_lams_loop(lfuncs, fn_lbl_map0, int64_t{0});
      const auto cmod0b = xa_air_preintern_data_loop(
        mod_data,
        xa_air_emit_lam_clos(lfuncs, fn_lbl_map, top_fn, cmod0)
      );
      return al_list(fn_lbl_map, cmod0b, data_map, lmod);
    }
  }();
  const auto fn_lbl_map = al_nth(int64_t{0}, res_pr);
  const auto cmod0b = al_nth(int64_t{1}, res_pr);
  const auto data_map = al_nth(int64_t{2}, res_pr);
  const auto lmod = al_nth(int64_t{3}, res_pr);
  [[maybe_unused]] const auto _verify = al_if(al_truthy(verify_p), [&]() { return xa_air_m4b_verify_user(lmod); }, [&]() { return true; });
  const auto bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod0b);
  const auto uses_jit_p = xa_air_m4b_mod_uses_jit_p(lmod, bclo_refs0);
  return al_list(top_fn, fn_lbl_map, cmod0b, data_map, lmod, uses_jit_p, bclo_refs0);
}

/// Abort before emission if user AIR violates the module verifier's unprivileged rules.
[[nodiscard]] AlVal xa_air_m4b_verify_user(auto lmod) {
  return xa_air_m4b_require_verified(xa_air_verify_mod_opts(lmod, nullptr));
}

/// Convert a verifier failure into a compiler diagnostic before any user code emission.
[[nodiscard]] AlVal xa_air_m4b_require_verified(auto res) {
  if (al_truthy(al_head(res))) {
    return true;
  } else {
    throw std::runtime_error(al_str(xa_air_drv_join_errs(al_nth(int64_t{1}, res), "")));
  }
}

/// Collect exact x86-64 initializer runtime roots required by AIR functions `lfuncs` and module data `mod-data`.
// local
[[nodiscard]] AlVal xa_air_m4b_mod_init_roots(auto lfuncs, auto mod_data) {
  return xa_air_rt_scan_mod_data_roots(
    mod_data,
    true,
    al_if(al_truthy(xa_air_rt_scan_fns_immf_p(lfuncs)), [&]() { return al_list("rt_b_f64"); }, [&]() { return nullptr; })
  );
}

/// Build M4b runtime `.data` shaken directly by all labels referenced by `sst` and `udata` using a pre-built `bclo-tbl`.
// local
[[nodiscard]] AlVal xa_air_m4b_rt_data_for_live_tbl(auto bclo_refs, auto jit_syms, auto uses_jit_p, auto sst, auto udata, auto bclo_tbl) {
  const auto live = [&]() -> AlVal {
    if (al_truthy(uses_jit_p)) {
      return nullptr;
    } else {
      return xa_air_m4b_collect_udata_lbls(
        udata,
        xa_air_m4b_collect_codeacc_lbls(al_nth(int64_t{2}, sst), AlMap{})
      );
    }
  }();
  return xa_air_m4b_rt_data_shaken_tbl(bclo_refs, jit_syms, live, bclo_tbl);
}

/// Build M4b runtime `.data` shaken directly by all labels referenced by `sst` and `udata` (full layout for JIT hosts).
// local
[[nodiscard]] AlVal xa_air_m4b_rt_data_for_live(auto bclo_refs, auto jit_syms, auto uses_jit_p, auto sst, auto udata) {
  return xa_air_m4b_rt_data_for_live_tbl(bclo_refs, jit_syms, uses_jit_p, sst, udata, nullptr);
}

/// M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note) reusing a hoisted `bclo-tbl`.
// local
[[nodiscard]] AlVal xa_air_m4b_stage2_rt_opts_tbl(auto lmod, auto cmod0b, auto uses_jit_p, auto bclo_refs0, auto jit_note_p, auto bclo_tbl) {
  const auto lfuncs = al_if((al_truthy(uses_jit_p) || al_is_null(lmod)), [&]() { return nullptr; }, [&]() { return xa_air_mod_funcs(lmod); });
  const auto u_refs = al_if(al_is_null(lfuncs), [&]() { return nullptr; }, [&]() { return xa_air_rt_shake_scan_mod_fns(lfuncs, nullptr); });
  const auto q_roots = al_if((al_truthy(uses_jit_p) || al_is_null(lmod)), [&]() { return nullptr; }, [&]() { return xa_air_m4b_mod_init_roots(lfuncs, xa_air_mod_data(lmod)); });
  return xa_air_m4b_stage2_rt_prep_tbl(
    u_refs,
    cmod0b,
    uses_jit_p,
    bclo_refs0,
    q_roots,
    jit_note_p,
    nullptr,
    true,
    bclo_tbl
  );
}

/// M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note): select full or shaken AIR runtime, emit trampolines +
/// compat/stubs, compile RT functions, and collect `rt_jit_symtab`.
[[nodiscard]] AlVal xa_air_m4b_stage2_rt_opts(auto lmod, auto cmod0b, auto uses_jit_p, auto bclo_refs0, auto jit_note_p) {
  return xa_air_m4b_stage2_rt_opts_tbl(lmod, cmod0b, uses_jit_p, bclo_refs0, jit_note_p, nullptr);
}

/// True iff an M4b x86-64 binary is a JIT-capable compiler host (it links the JIT runtime and exports `xa-jit-compile`),
/// so it carries the `M4B_X64_JIT_V01` ELF note that `alien --jit-aln` requires.
/// Get the named export's membership without rebuilding the full ordered exports list.
[[nodiscard]] AlVal xa_air_m4b_jit_note_p(auto uses_jit_p, auto cmod) {
  return al_and(
    uses_jit_p,
    [&]() -> AlVal {
      return al_and(
        xa_sb_has_p("xa-jit-compile", xa_cmod_xcmfuns(cmod)),
        [&]() -> AlVal {
          return al_and(
            xa_str_in_list_p("xa-jit-compile", xa_cmod_xcmfunord(cmod)),
            [&]() -> AlVal {
              return [&]() -> AlVal {
                const auto exports = xa_cmod_xcmexports(cmod);
                if (al_is_null(exports)) {
                  return al_is_null(xa_sb_get_val("xa-jit-compile", xa_cmod_xcmlocals(cmod)));
                } else {
                  return xa_str_in_list_p("xa-jit-compile", exports);
                }
              }();
            }
          );
        }
      );
    }
  );
}

/// M4b Stage 3: compile user AIR-L functions in parallel and append `xa_init_program`.
[[nodiscard]] AlVal xa_air_m4b_stage3_compile(auto lfuncs, auto fn_lbl_map, auto data_map, auto cmod0d, auto top_fn, auto sst2) {
  const auto f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0d), nullptr, nullptr);
  const auto fpr = xa_air_par_compile_fns(
    al_head(f_sp),
    nullptr,
    fn_lbl_map,
    data_map,
    cmod0d,
    nullptr,
    sst2
  );
  const auto cmod1 = xa_cmod_upd(al_head(fpr), al_sym(":code"), nullptr);
  const auto sst3 = al_tail(fpr);
  const auto tpr = xa_air_compile_top_irs(al_tail(f_sp), fn_lbl_map, data_map, cmod1, nullptr, nullptr);
  const auto ipr = xa_air_m4b_compile_init_program(al_head(tpr), top_fn, sst3);
  const auto modf = al_head(ipr);
  const auto sstf = xa_air_stream_irs(al_tail(tpr), al_tail(ipr));
  return al_cons(modf, sstf);
}

/// Compile forms into a full-featured M4b x86-64 ELF64 binary backed completely by the AIR-compiled runtime, honoring
/// `--profile` (per-function fids; the sequential path also disables inlining), `--check-contracts`, and `--trace`.
/// It first tries the overlapped pipeline (`xa-air-m4b-overlap-elf`). If that raises anything, the canonical sequential
/// pipeline runs instead, outside the trap, so every error (and which error wins) is exactly the canonical one.
// effects: (!jit !io !try)
[[nodiscard]] AlVal xa_compile_air_m4b_elf_full_prof(auto forms, auto caps_str, auto shk, auto prof, auto pure, auto o2, auto contracts, auto trace_fn) {
  const auto hd = xa_air_prep_cmod_head(
    forms,
    caps_str,
    shk,
    prof,
    pure,
    o2,
    contracts,
    trace_fn,
    true,
    xa_air_cli_tc_mode(),
    nullptr,
    nullptr,
    nullptr
  );
  return xa_air_m4b_elf_from_prep(al_at_c<0>(hd), al_at_c<1>(hd), o2, prof);
}

/// Verified builds materialize a whole user module and never retry with the unchecked fused pipeline.
// effects: (!jit !io !try)
[[nodiscard]] AlVal xa_air_m4b_elf_from_prep(auto mod1c, auto mres0, auto o2, auto prof) {
  const auto mod = xa_xao_cmod_fp_contract(mod1c);
  if (al_truthy(xa_cli_verify_ir_p())) {
    return xa_air_m4b_verified_cmod_elf(xa_air_prep_cmod_canon_tail(mod, mres0, o2), prof);
  } else {
    const auto r = al_try([=]() -> AlVal {
      return xa_air_m4b_overlap_elf(mod, mres0, o2, prof);
    });
    if (al_equal(al_at_c<0>(r), al_sym("ok"))) {
      return al_at_c<1>(r);
    } else {
      return xa_compile_air_m4b_cmod_elf(xa_air_prep_cmod_canon_tail(mod, mres0, o2), prof);
    }
  }
}

/// Checked twin of `xa-compile-air-m4b-cmod-elf-chk`: the same `-O2` inline plan and inlining decisions, then one
/// sequential finish that verifies the optimized user AIR and every function's backend IR before emission.
// effects: (!jit !try)
[[nodiscard]] AlVal xa_air_m4b_verified_cmod_elf(auto cmod, auto prof) {
  const auto top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod), int64_t{0});
  const auto no_inl = xa_air_m4b_no_inline_p(cmod, prof);
  const auto inline_p = al_and(
    xa_cmod_o2_p(cmod),
    [&]() -> AlVal {
      return ((!al_truthy(xa_cmod_sandbox_p(cmod))) && al_is_null(no_inl));
    }
  );
  const auto plan = al_if(al_truthy(inline_p), [&]() { return xa_air_m4b_inline_plan(cmod); }, [&]() { return AlMap{}; });
  if (al_len(plan) > int64_t{0}) {
    const auto pk = xa_air_m4b_o2_inline_pick(cmod, plan, top_fn);
    return xa_air_m4b_finish_hmod_ir(
      al_nth(int64_t{0}, pk),
      top_fn,
      nullptr,
      nullptr,
      true,
      xa_air_mk_mod(
        "module",
        al_nth(int64_t{2}, pk),
        al_nth(int64_t{1}, pk),
        al_list("target-independent")
      ),
      true
    );
  } else {
    const auto lr = xa_air_l_lower_mod_cmod_opts(cmod, top_fn, al_list("module", true, nullptr));
    const auto hmod = [&]() -> AlVal {
      if (al_truthy(xa_air_err_p(lr))) {
        throw std::runtime_error(al_str(al_tail(lr)));
      } else {
        return al_tail(lr);
      }
    }();
    return xa_air_m4b_finish_hmod_ir(cmod, top_fn, prof, inline_p, no_inl, hmod, true);
  }
}

/// Overlapped back half of `xa-compile-air-m4b-elf-full-prof`: the pure validating type check (the `-O2` declared-type
/// precheck when it applies, else the final pass's generic checker) is deferred into the parallel codegen wave as one
/// more task. Every path runs a pending check before returning, and deferring changes no module, so a returned ELF is
/// byte-identical to the canonical one; on any raise the caller falls back to the canonical pipeline.
// effects: (!jit !try)
[[nodiscard]] AlVal xa_air_m4b_overlap_elf(auto mod1c, auto mres0, auto o2, auto prof) {
  const auto chk0 = al_if((al_truthy(o2) && al_truthy(xa_o2_precheck_applies_p(mod1c))), [&]() { return al_list(al_sym("o2pre"), mod1c, mres0); }, [&]() { return nullptr; });
  const auto tl = xa_air_prep_cmod_tail(mod1c, mres0, o2, (!al_list_empty(chk0)), al_list_empty(chk0));
  const auto chk = al_if(al_list_empty(chk0), [&]() { return al_tail(tl); }, [&]() { return chk0; });
  return xa_compile_air_m4b_cmod_elf_chk(al_head(tl), prof, chk);
}

/// Test whether a lowercased symbol name is one of the four JIT/sandbox builtins requiring the full runtime.
[[nodiscard]] AlVal xa_air_m4b_jit_bi_name_p(auto nm) {
  return (al_equal(nm, "xa-jit-call") ||
    al_equal(nm, "xa-jit-sandbox") ||
    al_equal(nm, "xa-jit-sandbox-stats") ||
    al_equal(nm, "xa-jit-sandbox-isolated"));
}

/// Check whether any symbol inside an S-expression binder/pattern tree matches a JIT builtin name.
[[nodiscard]] AlVal xa_air_m4b_sexp_has_jit_bi_p(auto stk) {
  if (al_is_null(stk)) {
    return nullptr;
  } else {
    const auto x = al_head(stk);
    const auto rem = al_tail(stk);
    if (al_is_sym(x)) {
      if (al_truthy(xa_air_m4b_jit_bi_name_p(al_str(x)))) {
        return true;
      } else {
        return xa_air_m4b_sexp_has_jit_bi_p(rem);
      }
    } else if (al_is_pair(x)) {
      return xa_air_m4b_sexp_has_jit_bi_p(al_cons(al_head(x), al_cons(al_tail(x), rem)));
    } else {
      return xa_air_m4b_sexp_has_jit_bi_p(rem);
    }
  }
}

/// Push each element of a proper or dotted expression list onto the scan worklist `stk`.
[[nodiscard]] AlVal xa_air_m4b_push_elems(auto xs, auto stk) {
  if (al_is_pair(xs)) {
    return xa_air_m4b_push_elems(al_tail(xs), al_cons(al_head(xs), stk));
  } else {
    return stk;
  }
}

/// Check whether any binder LHS in a `let`/`let*`/`par-let` binding list shadows a JIT builtin name, pushing RHS expressions onto `stk`.
[[nodiscard]] AlVal xa_air_m4b_scan_let_bnds(auto bnds, auto stk) {
  if (al_is_null(al_is_pair(bnds))) {
    return al_cons(nullptr, stk);
  } else if (al_is_pair(al_head(bnds))) {
    const auto b = al_head(bnds);
    if (al_truthy(xa_air_m4b_sexp_has_jit_bi_p(al_list(al_head(b))))) {
      return al_cons(true, nullptr);
    } else {
      return xa_air_m4b_scan_let_bnds(al_tail(bnds), xa_air_m4b_push_elems(al_tail(b), stk));
    }
  } else {
    return xa_air_m4b_scan_let_bnds(al_tail(bnds), stk);
  }
}

/// Check whether any `match` arm pattern shadows a JIT builtin name, pushing arm body expressions onto `stk`.
[[nodiscard]] AlVal xa_air_m4b_scan_match_arms(auto arms, auto stk) {
  if (al_is_null(al_is_pair(arms))) {
    return al_cons(nullptr, stk);
  } else if (al_is_pair(al_head(arms))) {
    const auto arm = al_head(arms);
    if (al_truthy(xa_air_m4b_sexp_has_jit_bi_p(al_list(al_head(arm))))) {
      return al_cons(true, nullptr);
    } else {
      return xa_air_m4b_scan_match_arms(al_tail(arms), xa_air_m4b_push_elems(al_tail(arm), stk));
    }
  } else {
    return xa_air_m4b_scan_match_arms(al_tail(arms), stk);
  }
}

/// Push test and body expressions of every `cond` clause onto `stk` without treating clauses as call forms.
[[nodiscard]] AlVal xa_air_m4b_push_cond_cls(auto cls, auto stk) {
  if (al_is_null(al_is_pair(cls))) {
    return stk;
  } else if (al_is_pair(al_head(cls))) {
    return xa_air_m4b_push_cond_cls(al_tail(cls), xa_air_m4b_push_elems(al_head(cls), stk));
  } else {
    return xa_air_m4b_push_cond_cls(al_tail(cls), stk);
  }
}

/// Push body expressions of every `case` clause onto `stk`, skipping quoted datum key heads.
[[nodiscard]] AlVal xa_air_m4b_push_case_cls(auto cls, auto stk) {
  if (al_is_null(al_is_pair(cls))) {
    return stk;
  } else if (al_is_pair(al_head(cls))) {
    return xa_air_m4b_push_case_cls(
      al_tail(cls),
      xa_air_m4b_push_elems(al_tail(al_head(cls)), stk)
    );
  } else {
    return xa_air_m4b_push_case_cls(al_tail(cls), stk);
  }
}

/// Scan an unquoted expression worklist for unshadowed `(xa-jit-call ...)` / `(xa-jit-sandbox* ...)` calls.
[[nodiscard]] AlVal xa_air_m4b_expr_jit_scan(auto stk, auto found) {
  if (al_is_null(stk)) {
    return found;
  } else {
    const auto x = al_head(stk);
    const auto rem = al_tail(stk);
    if (!al_is_pair(x)) {
      return xa_air_m4b_expr_jit_scan(rem, found);
    } else {
      const auto hd = al_head(x);
      const auto tl = al_tail(x);
      if (!al_is_sym(hd)) {
        return xa_air_m4b_expr_jit_scan(al_cons(hd, xa_air_m4b_push_elems(tl, rem)), found);
      } else if (al_eq(hd, al_sym("quote"))) {
        return xa_air_m4b_expr_jit_scan(rem, found);
      } else if ((al_eq(hd, al_sym("let")) || al_eq(hd, al_sym("let*")) || al_eq(hd, al_sym("par-let"))) &&
        al_is_pair(tl)) {
        const auto br = xa_air_m4b_scan_let_bnds(al_head(tl), xa_air_m4b_push_elems(al_tail(tl), rem));
        if (al_truthy(al_head(br))) {
          return nullptr;
        } else {
          return xa_air_m4b_expr_jit_scan(al_tail(br), found);
        }
      } else if ((al_eq(hd, al_sym("lambda")) || al_eq(hd, al_sym("mv-let")) || al_eq(hd, al_sym("bind"))) &&
        al_is_pair(tl)) {
        if (al_truthy(xa_air_m4b_sexp_has_jit_bi_p(al_list(al_head(tl))))) {
          return nullptr;
        } else {
          return xa_air_m4b_expr_jit_scan(xa_air_m4b_push_elems(al_tail(tl), rem), found);
        }
      } else if (al_eq(hd, al_sym("match")) && al_is_pair(tl)) {
        const auto mr = xa_air_m4b_scan_match_arms(al_tail(tl), al_cons(al_head(tl), rem));
        if (al_truthy(al_head(mr))) {
          return nullptr;
        } else {
          return xa_air_m4b_expr_jit_scan(al_tail(mr), found);
        }
      } else if (al_eq(hd, al_sym("cond"))) {
        return xa_air_m4b_expr_jit_scan(xa_air_m4b_push_cond_cls(tl, rem), found);
      } else if (al_eq(hd, al_sym("case")) && al_is_pair(tl)) {
        return xa_air_m4b_expr_jit_scan(
          xa_air_m4b_push_case_cls(al_tail(tl), al_cons(al_head(tl), rem)),
          found
        );
      } else {
        const auto hn = al_str(hd);
        if (al_equal(hn, "__xa_vec_lit")) {
          return xa_air_m4b_expr_jit_scan(rem, found);
        } else if ((!(al_equal(hn, "xa-jit-call"))) && al_truthy(xa_air_m4b_jit_bi_name_p(hn))) {
          return xa_air_m4b_expr_jit_scan(xa_air_m4b_push_elems(tl, rem), true);
        } else {
          return xa_air_m4b_expr_jit_scan(xa_air_m4b_push_elems(tl, rem), found);
        }
      }
    }
  }
}

/// Scan reachable module functions for any unshadowed call to a JIT builtin so full RT linking can overlap user codegen.
[[nodiscard]] AlVal xa_air_m4b_defuns_jit_call_p(auto names, auto funs) {
  if (al_is_null(names)) {
    return nullptr;
  } else {
    const auto frec = al_tail(xa_sb_get(al_head(names), funs));
    const auto pnames = xa_param_names_list(al_nth(int64_t{2}, frec), nullptr);
    if ((!al_truthy(xa_air_m4b_sexp_has_jit_bi_p(pnames))) &&
      al_truthy(xa_air_m4b_expr_jit_scan(al_nth(int64_t{3}, frec), nullptr))) {
      return true;
    } else {
      return xa_air_m4b_defuns_jit_call_p(al_tail(names), funs);
    }
  }
}

/// Conservative zero-false-positive pre-JIT check on `cmod0`: true if a JIT host entrypoint is defined or an unshadowed JIT builtin call exists.
[[nodiscard]] AlVal xa_air_m4b_pre_jit_p(auto cmod0) {
  const auto funs0 = xa_cmod_xcmfuns(cmod0);
  if ((!(al_is_null(xa_sb_get("xa-jit-compile", funs0)))) ||
    (!(al_is_null(xa_sb_get("xa-jit-compile-sandbox", funs0)))) ||
    (!(al_is_null(xa_sb_get("xa_jit_compile", funs0)))) ||
    (!(al_is_null(xa_sb_get("xa_jit_compile_sandbox", funs0))))) {
    return true;
  } else if ((!(al_is_null(xa_sb_get("xa-jit-call", funs0)))) ||
    (!(al_is_null(xa_sb_get("xa-jit-sandbox", funs0)))) ||
    (!(al_is_null(xa_sb_get("xa-jit-sandbox-stats", funs0)))) ||
    (!(al_is_null(xa_sb_get("xa-jit-sandbox-isolated", funs0))))) {
    return nullptr;
  } else if (al_truthy(xa_air_m4b_expr_jit_scan(xa_cmod_xcmtops(cmod0), nullptr))) {
    return true;
  } else {
    return xa_air_m4b_defuns_jit_call_p(xa_cmod_xcmfunord(cmod0), funs0);
  }
}

/// Check whether an AIR operand list contains an `imm-sym` referencing any JIT/sandbox runtime routine or closure.
[[nodiscard]] AlVal xa_air_m4b_ops_jit_p(auto ops) {
  if (al_is_null(ops)) {
    return nullptr;
  } else {
    const auto o = al_head(ops);
    if (al_is_pair(o) &&
      al_eq(al_head(o), al_sym("imm-sym")) &&
      al_truthy(xa_air_m4b_full_runtime_ref_p(al_str(al_nth(int64_t{1}, o))))) {
      return true;
    } else {
      return xa_air_m4b_ops_jit_p(al_tail(ops));
    }
  }
}

/// Check whether any instruction in a block instruction vector references a JIT runtime symbol.
[[nodiscard]] AlVal xa_air_m4b_insts_jit_p(auto insts, auto i, auto n) {
  if (i >= n) {
    return nullptr;
  } else if (al_truthy(xa_air_m4b_ops_jit_p(xa_air_inst_args(al_at(insts, i))))) {
    return true;
  } else {
    return xa_air_m4b_insts_jit_p(insts, al_fx_add(i, int64_t{1}), n);
  }
}

/// Check whether any block of a lowered AIR function references a JIT runtime symbol.
[[nodiscard]] AlVal xa_air_m4b_blks_jit_p(auto blks, auto i, auto n) {
  if (i >= n) {
    return nullptr;
  } else {
    const auto b = al_at(blks, i);
    const auto ins = xa_air_blk_insts(b);
    if (al_truthy(xa_air_m4b_insts_jit_p(ins, int64_t{0}, al_len(ins))) ||
      al_truthy(xa_air_m4b_ops_jit_p(xa_air_term_args(xa_air_blk_term(b))))) {
      return true;
    } else {
      return xa_air_m4b_blks_jit_p(blks, al_fx_add(i, int64_t{1}), n);
    }
  }
}

/// Exact JIT-requirement check over already-lowered AIR-H functions (exits on first JIT reference).
[[nodiscard]] AlVal xa_air_m4b_hfuncs_jit_p(auto fns) {
  if (al_is_null(fns)) {
    return nullptr;
  } else {
    const auto fn = al_head(fns);
    const auto blks = xa_air_fn_blocks(fn);
    if (al_truthy(xa_air_rt_jit_fn_name_p(xa_air_fn_name(fn))) ||
      al_truthy(xa_air_m4b_blks_jit_p(blks, int64_t{0}, al_len(blks)))) {
      return true;
    } else {
      return xa_air_m4b_hfuncs_jit_p(al_tail(fns));
    }
  }
}

/// Parallel fused worker compiling a slice of already-lowered AIR-H functions (H-opt -> H2L -> L-opt -> BE -> stream).
[[nodiscard]] AlVal xa_air_m4b_par_fused_hfunc_chunk(auto task) {
  const auto base_id = al_nth(int64_t{0}, task);
  const auto chunk_hfuncs = al_nth(int64_t{1}, task);
  const auto cmodw = al_nth(int64_t{2}, task);
  const auto data_kinds = al_nth(int64_t{3}, task);
  const auto flm_in = al_nth(int64_t{4}, task);
  const auto fn_lbl_map = al_if(((!al_is_null(flm_in)) && al_has(flm_in, al_sym("xa-fpx-preconditions"))), [&]() { return flm_in; }, [&]() { return xa_be_x64_fpx_label_map(flm_in); });
  const auto data_map = al_nth(int64_t{5}, task);
  const auto top_fn = al_nth(int64_t{6}, task);
  const auto wopts = al_nth(int64_t{7}, task);
  const auto init_jit_p = al_nth(int64_t{0}, wopts);
  const auto prof = al_nth(int64_t{1}, wopts);
  const auto wt2 = al_tail(al_tail(wopts));
  const auto hoist_bclo = al_if(al_is_pair(wt2), [&]() { return al_head(wt2); }, [&]() { return nullptr; });
  const auto hoist_tgt = al_if((al_is_pair(wt2) && al_is_pair(al_tail(wt2))), [&]() { return al_head(al_tail(wt2)); }, [&]() { return nullptr; });
  const auto kd_ctx = al_if((al_is_pair(wt2) && al_is_pair(al_tail(wt2)) && al_is_pair(al_tail(al_tail(wt2)))), [&]() { return al_head(al_tail(al_tail(wt2))); }, [&]() { return nullptr; });
  const auto m0 = xa_cmod_upd(
    cmodw,
    al_sym(":code"),
    nullptr,
    al_sym(":cold"),
    nullptr,
    al_sym(":id"),
    base_id,
    al_sym(":lams"),
    nullptr,
    al_sym(":symord"),
    nullptr,
    al_sym(":strord"),
    nullptr,
    al_sym(":bigord"),
    nullptr,
    al_sym(":quos"),
    nullptr,
    al_sym(":data"),
    nullptr,
    al_sym(":dbg"),
    xa_dws_dbg_worker(xa_cmod_xcmdbg(cmodw), base_id)
  );
  const auto bclo_tbl = [&]() -> AlVal {
    if (al_truthy(init_jit_p)) {
      return AlMap{};
    } else if (!al_is_null(hoist_bclo)) {
      return hoist_bclo;
    } else {
      return xa_air_rt_bclo_table();
    }
  }();
  const auto target = al_if(al_is_null(hoist_tgt), [&]() { return xa_air_ra_target_x64(); }, [&]() { return hoist_tgt; });
  const auto pctx = al_if(al_is_null(prof), [&]() { return nullptr; }, [&]() { return al_cons(xa_cmod_xcmfuns(m0), top_fn); });
  const auto res = xa_air_m4b_par_fused_chunk_loop(
    chunk_hfuncs,
    data_kinds,
    fn_lbl_map,
    data_map,
    bclo_tbl,
    m0,
    xa_stream_new(int64_t{0}, nullptr),
    nullptr,
    target,
    init_jit_p,
    AlMap{},
    nullptr,
    AlMap{},
    nullptr,
    pctx,
    kd_ctx
  );
  const auto mf = al_nth(int64_t{0}, res);
  const auto csst = al_nth(int64_t{1}, res);
  const auto sdefs = al_nth(int64_t{2}, res);
  const auto jit0 = al_nth(int64_t{3}, res);
  const auto bseen0 = al_nth(int64_t{4}, res);
  const auto bacc0 = al_nth(int64_t{5}, res);
  const auto rt_refs = al_nth(int64_t{6}, res);
  const auto mfd = xa_cmod_xcmdata(mf);
  const auto mfq = xa_cmod_xcmquos(mf);
  const auto b2 = al_if((al_truthy(jit0) || al_is_null(mfd)), [&]() { return al_cons(bseen0, bacc0); }, [&]() { return xa_air_rt_scan_sexp_bclos(mfd, bclo_tbl, bseen0, bacc0); });
  const auto b3 = al_if((al_truthy(jit0) || al_is_null(mfq)), [&]() { return b2; }, [&]() { return xa_air_rt_scan_sexp_bclos(mfq, bclo_tbl, al_head(b2), al_tail(b2)); });
  const auto bclos = al_if(al_truthy(jit0), [&]() { return nullptr; }, [&]() { return al_reverse(al_tail(b3)); });
  const auto jit_f = al_or(jit0, [&]() -> AlVal { return xa_air_m4b_any_full_runtime_ref_p(bclos); });
  const auto cpos0 = al_head(csst);
  const auto cpad = xa_align16_pad(cpos0);
  const auto cpos = al_fx_add(cpos0, cpad);
  const auto cacc = xa_push_nops(cpad, al_nth(int64_t{2}, csst));
  const auto packed = xa_par_pack_cacc(cacc, int64_t{0}, nullptr, nullptr);
  const auto pchunk = al_list(
    cpos,
    al_nth(int64_t{0}, packed),
    al_nth(int64_t{1}, packed),
    al_nth(int64_t{2}, packed),
    sdefs,
    xa_cmod_xcmcold(mf),
    xa_cmod_xcmsymord(mf),
    xa_cmod_xcmstrord(mf),
    xa_cmod_xcmbigord(mf),
    mfq,
    mfd,
    xa_cmod_xcmdbg(mf)
  );
  return al_list(
    pchunk,
    jit_f,
    bclos,
    al_if(al_truthy(jit_f), [&]() { return nullptr; }, [&]() { return rt_refs; })
  );
}

/// Single-worker full-JIT RT compiler running inside the unified `pmap-vec` wave: loads raw RT forms, pre-interns
/// RT data, parses the template table, links all routines (with live fallback), packs bytes, and builds JIT sym candidates.
[[nodiscard]] AlVal xa_comp_rt_par_full_worker(auto task) {
  const auto base_id = al_nth(int64_t{0}, task);
  const auto mod1b = al_nth(int64_t{1}, task);
  const auto rt_fast = xa_comp_rt_full_fast();
  const auto rt_data = al_nth(int64_t{0}, rt_fast);
  const auto rt_rforms = al_nth(int64_t{1}, rt_fast);
  const auto rt_fn_lbl_map = al_nth(int64_t{3}, rt_fast);
  const auto m0a = xa_cmod_upd(
    mod1b,
    al_sym(":code"),
    nullptr,
    al_sym(":cold"),
    nullptr,
    al_sym(":id"),
    base_id,
    al_sym(":lams"),
    nullptr,
    al_sym(":symord"),
    nullptr,
    al_sym(":strord"),
    nullptr,
    al_sym(":bigord"),
    nullptr,
    al_sym(":quos"),
    nullptr,
    al_sym(":data"),
    nullptr
  );
  const auto m0 = xa_air_preintern_data_loop(rt_data, m0a);
  const auto tmpl = xa_comp_tmpl_index(xa_air_m4b_tmpl_texts());
  const auto starts = xa_comp_rt_tmpl_starts(rt_rforms, tmpl, m0, nullptr);
  const auto res = [&]() -> AlVal {
    if (!al_is_null(starts)) {
      return xa_comp_rt_tmpl_chunk_loop(
        starts,
        xa_cmod_xcmid(m0),
        m0,
        int64_t{0},
        nullptr,
        nullptr,
        nullptr,
        nullptr,
        tmpl
      );
    } else {
      const auto full_forms = xa_air_rt_full_merged_forms();
      const auto sigs = xa_air_rt_scan_mod_sigs(full_forms, xa_air_rt_default_sigs());
      const auto full_lbl_map = xa_air_rt_add_tramp_lbls(xa_air_rt_hdr_lbl_loop(full_forms, AlMap{}));
      const auto rt_dm = xa_be_x64_build_data_map_loop(rt_data, AlMap{});
      const auto target = xa_air_ra_target_x64();
      return xa_air_par_rt_lower_compile_loop(
        rt_rforms,
        "x86-64",
        sigs,
        nullptr,
        full_lbl_map,
        rt_dm,
        m0,
        xa_stream_new(int64_t{0}, nullptr),
        nullptr,
        target,
        nullptr,
        tmpl
      );
    }
  }();
  const auto mf = al_nth(int64_t{0}, res);
  const auto csst = al_nth(int64_t{1}, res);
  const auto cpos0 = al_head(csst);
  const auto cpad = xa_align16_pad(cpos0);
  const auto cpos = al_fx_add(cpos0, cpad);
  const auto cacc = xa_push_nops(cpad, al_nth(int64_t{2}, csst));
  const auto packed = xa_par_pack_cacc(cacc, int64_t{0}, nullptr, nullptr);
  return al_list(
    cpos,
    al_nth(int64_t{0}, packed),
    al_nth(int64_t{1}, packed),
    al_nth(int64_t{2}, packed),
    al_nth(int64_t{2}, res),
    xa_cmod_xcmcold(mf),
    xa_cmod_xcmsymord(mf),
    xa_cmod_xcmstrord(mf),
    xa_cmod_xcmbigord(mf),
    xa_cmod_xcmquos(mf),
    xa_cmod_xcmdata(mf),
    xa_air_rt_jit_syms_x64(rt_fn_lbl_map, xa_be_x64_fpx_user_table())
  );
}

/// Unified single-wave worker dispatching user def chunks, user AIR-H chunks, the full RT worker, and a deferred
/// frontend type check (`tychk`, see `xa-air-run-deferred-chk`) in one `pmap-vec`.
[[nodiscard]] AlVal xa_air_m4b_unified_worker(auto task) {
  const auto tag = al_head(task);
  if (al_eq(tag, al_sym("tychk"))) {
    return xa_air_run_deferred_chk(al_tail(task));
  } else if (al_eq(tag, al_sym("rt-full"))) {
    return xa_comp_rt_par_full_worker(al_tail(task));
  } else if (al_eq(tag, al_sym("rt"))) {
    return xa_comp_rt_par_tmpl_chunk(al_tail(task));
  } else if (al_eq(tag, al_sym("hfn"))) {
    return al_head(xa_air_m4b_par_fused_hfunc_chunk(al_tail(task)));
  } else {
    return al_head(xa_air_m4b_par_fused_chunk(al_tail(task)));
  }
}

/// Pack LPT def chunks into a list of `xa-air-m4b-par-fused-chunk` tasks (tagged with `tag` when non-nil).
[[nodiscard]] AlVal xa_air_m4b_mk_def_tasks(auto chunks, auto k, auto id0, auto cmodw, auto fn_sigs, auto fn_lbl_map0, auto top_fn, auto wopts, auto tag, auto acc) {
  if (al_is_null(chunks)) {
    return al_reverse(acc);
  } else {
    const auto raw = al_list(
      k,
      (id0 + ((k + int64_t{1}) * int64_t{10000000})),
      ((k + int64_t{1}) * int64_t{1000000}),
      al_head(chunks),
      cmodw,
      fn_sigs,
      fn_lbl_map0,
      top_fn,
      wopts
    );
    const auto item = al_if(al_is_null(tag), [&]() { return raw; }, [&]() { return al_cons(tag, raw); });
    return xa_air_m4b_mk_def_tasks(
      al_tail(chunks),
      al_fx_add(k, int64_t{1}),
      id0,
      cmodw,
      fn_sigs,
      fn_lbl_map0,
      top_fn,
      wopts,
      tag,
      al_cons(item, acc)
    );
  }
}

/// Pack LPT AIR-H function chunks into a list of `xa-air-m4b-par-fused-hfunc-chunk` tasks (tagged with `tag` when non-nil).
[[nodiscard]] AlVal xa_air_m4b_mk_hfn_tasks(auto chunks, auto k, auto id0, auto cmodw, auto data_kinds, auto fn_lbl_map, auto data_map, auto top_fn, auto wopts, auto tag, auto acc) {
  if (al_is_null(chunks)) {
    return al_reverse(acc);
  } else {
    const auto raw = al_list(
      (id0 + ((k + int64_t{1}) * int64_t{10000000})),
      al_head(chunks),
      cmodw,
      data_kinds,
      fn_lbl_map,
      data_map,
      top_fn,
      wopts
    );
    const auto item = al_if(al_is_null(tag), [&]() { return raw; }, [&]() { return al_cons(tag, raw); });
    return xa_air_m4b_mk_hfn_tasks(
      al_tail(chunks),
      al_fx_add(k, int64_t{1}),
      id0,
      cmodw,
      data_kinds,
      fn_lbl_map,
      data_map,
      top_fn,
      wopts,
      tag,
      al_cons(item, acc)
    );
  }
}

/// `pmap-vec` worker for a non-JIT fused wave: `(tychk . chk)` runs a deferred type check, `(rtprep . task)` the runtime
/// preparation (`xa-air-m4b-rt-prep`), and `(hfn . task)` and `(def . task)` return the complete fused AIR-H / def chunk
/// results.
[[nodiscard]] AlVal xa_air_m4b_chk_wave_worker(auto task) {
  const auto tag = al_head(task);
  if (al_eq(tag, al_sym("tychk"))) {
    return xa_air_run_deferred_chk(al_tail(task));
  } else if (al_eq(tag, al_sym("rtprep"))) {
    return xa_air_m4b_rt_prep(al_tail(task));
  } else if (al_eq(tag, al_sym("hfn"))) {
    return xa_air_m4b_par_fused_hfunc_chunk(al_tail(task));
  } else {
    return xa_air_m4b_par_fused_chunk(al_tail(task));
  }
}

/// Runtime work a shaken static M4b compile needs from no user runtime reference, run as one more task of the fused user
/// wave (a worker that finished its chunks takes it while the slowest chunk finishes) instead of on the critical path
/// after the wave: the trampoline stream at the static code offset, the parsed non-PAL portable data records with their
/// builtin closures, the builtin closures of a module's data and quotes and of AIR data, the template index and the
/// template reachability closure of the roots every static ELF keeps (nil without complete templates). Transferring
/// them back costs the main thread far less than building them. `task` is (cmodp-or-nil ir-data-or-nil cli-main-p o2-p).
/// Returns #(trampoline-sst data-items cmod-bclos data-bclos visited index cli-main-p compact-p).
[[nodiscard]] AlVal xa_air_m4b_rt_prep(auto task) {
  return xa_air_m4b_rt_prep_index(task, xa_comp_tmpl_index(xa_air_m4b_tmpl_texts()));
}

/// `xa-air-m4b-rt-prep` over a given template index (the template generator checks freshly built tables with it).
[[nodiscard]] AlVal xa_air_m4b_rt_prep_index(auto task, auto index) {
  const auto cmodp = al_nth(int64_t{0}, task);
  const auto md = al_nth(int64_t{1}, task);
  const auto cli_main_p = al_nth(int64_t{2}, task);
  const auto bclo_tbl = xa_air_rt_bclo_table();
  const auto pal = xa_air_rt_pal_data();
  const auto compact_p = true;
  const auto prep_alts = al_cons(al_cons("rt_sb_unlock_locks", "rt_sb_unlock_locks_nopar"), xa_air_rt_standalone_jit_alts());
  const auto li = xa_air_m4b_tmpl_standalone_link_info_alts(index, prep_alts);
  return std::vector<AlVal>{
    xa_stream_add_ir(
      xa_air_m4b_trampoline_ir_opts(cli_main_p),
      int64_t{4194304},
      xa_stream_new(xa_elf_code_off(), nullptr)
    ),
    xa_air_rt_static_data_items(
      xa_air_rt_full_data_forms_pal(pal),
      xa_air_m4b_static_pal_labels(pal),
      bclo_tbl,
      nullptr
    ),
    al_if(al_is_null(cmodp), [&]() { return nullptr; }, [&]() { return xa_air_rt_collect_bclo_refs(nullptr, cmodp); }),
    al_if(al_is_null(md), [&]() { return nullptr; }, [&]() { return al_reverse(al_tail(xa_air_rt_scan_sexp_bclos(md, bclo_tbl, AlMap{}, nullptr))); }),
    [&]() -> AlVal {
      if (al_is_null(li)) {
        return nullptr;
      } else {
        return xa_air_m4b_tmpl_reach(
          xa_air_m4b_tmpl_err_roots(
            al_head(li),
            xa_rev_prepend(xa_air_rt_shake_core_roots(), xa_air_m4b_static_rt_roots())
          ),
          AlMap{},
          al_nth(int64_t{2}, li),
          al_head(al_tail(li)),
          bclo_tbl,
          index
        );
      }
    }(),
    index,
    cli_main_p,
    compact_p,
  };
}

/// The PAL-only data labels a static x86-64 ELF drops unconditionally (keeping `rt_d_ffi_*` gated by `rt_ffi_trap_msg`).
[[nodiscard]] AlVal xa_air_m4b_static_pal_labels(auto pal) {
  if (al_truthy(xa_air_rt_static_target_p("x86-64"))) {
    return xa_air_rt_pal_nonffi_label_set(pal, AlMap{});
  } else {
    return AlMap{};
  }
}

/// Collect `v[i..k)` into a fresh vector, walking `k` down (used to drop the deferred-check slot from wave results).
[[nodiscard]] AlVal xa_air_vec_from_loop(auto v, auto i, auto k, auto acc) {
  if (k <= i) {
    return xa_air_list_to_vec(acc);
  } else {
    return xa_air_vec_from_loop(
      v,
      i,
      al_fx_sub(k, int64_t{1}),
      al_cons(al_at(v, al_fx_sub(k, int64_t{1})), acc)
    );
  }
}

/// Scan a `cmod`'s data and quote lists for builtin-closure references using a pre-built `bclo-tbl`.
// local
[[nodiscard]] AlVal xa_air_m4b_cmod_bclos_tbl(auto cmod, auto bclo_tbl) {
  const auto d = xa_cmod_xcmdata(cmod);
  const auto q = xa_cmod_xcmquos(cmod);
  if (al_is_null(d) && al_is_null(q)) {
    return nullptr;
  } else {
    const auto r0 = al_if(al_is_null(d), [&]() { return al_cons(AlMap{}, nullptr); }, [&]() { return xa_air_rt_scan_sexp_bclos(d, bclo_tbl, AlMap{}, nullptr); });
    const auto r1 = al_if(al_is_null(q), [&]() { return r0; }, [&]() { return xa_air_rt_scan_sexp_bclos(q, bclo_tbl, al_head(r0), al_tail(r0)); });
    return al_reverse(al_tail(r1));
  }
}

/// Results of a fused wave `tasks` (`hfn` or `def` chunk tasks) plus optional runtime preparation task `prep`
/// and deferred type check `chk`. When `prep` is nil, no heavy runtime index or data graph crosses the worker
/// transfer buffer (`rt_w2p_xfer_pack_opt`), and an unchecked wave dispatches `pmap-vec` directly without tagging.
/// Returns (chunk-results . preparation).
[[nodiscard]] AlVal xa_air_m4b_pmap_fused(auto tasks, auto tag, auto chk, auto prep) {
  const auto n = al_len(tasks);
  if (al_is_null(prep) && al_is_null(chk)) {
    return al_cons(al_pmap(al_if(al_eq(tag, al_sym("hfn")), [&]() { return xa_air_m4b_par_fused_hfunc_chunk; }, [&]() { return xa_air_m4b_par_fused_chunk; }), tasks), nullptr);
  } else if (al_is_null(prep)) {
    const auto rv = al_pmap(xa_air_m4b_chk_wave_worker, xa_air_list_to_vec(
      xa_air_m4b_tag_tasks_loop(
        tasks,
        tag,
        al_fx_sub(n, int64_t{1}),
        al_list(al_cons(al_sym("tychk"), chk))
      )
    ));
    return al_cons(xa_air_vec_from_loop(rv, int64_t{0}, n, nullptr), nullptr);
  } else {
    const auto tail = al_cons(al_cons(al_sym("rtprep"), prep), al_if(al_is_null(chk), [&]() { return nullptr; }, [&]() { return al_list(al_cons(al_sym("tychk"), chk)); }));
    const auto rv = al_pmap(xa_air_m4b_chk_wave_worker, xa_air_list_to_vec(xa_air_m4b_tag_tasks_loop(tasks, tag, al_fx_sub(n, int64_t{1}), tail)));
    return al_cons(xa_air_vec_from_loop(rv, int64_t{0}, n, nullptr), al_at(rv, n));
  }
}

/// Tag every task of `tasks[0..i]` with `tag`, preserving order.
[[nodiscard]] AlVal xa_air_m4b_tag_tasks_loop(auto tasks, auto tag, auto i, auto acc) {
  if (i < int64_t{0}) {
    return acc;
  } else {
    return xa_air_m4b_tag_tasks_loop(
      tasks,
      tag,
      al_fx_sub(i, int64_t{1}),
      al_cons(al_cons(tag, al_at(tasks, i)), acc)
    );
  }
}

/// Execute User chunks, optional Top chunk, and the single full RT worker in ONE `pmap-vec` wave for full-JIT builds,
/// hiding all RT loading, template indexing, and linking completely behind user codegen, then emit the deterministic ELF64.
/// A pending deferred type check `chk` rides the same wave as its last task (see `xa-air-m4b-pmap-fused`).
[[nodiscard]] AlVal xa_air_m4b_finish_unified_jit(auto cmodp, auto top_fn, auto user_tasks, auto top_task, auto k_user, auto id_base, auto chk) {
  const auto has_top = (!al_is_null(top_task));
  const auto rt_off = al_if(al_truthy(has_top), [&]() { return al_fx_add(k_user, int64_t{1}); }, [&]() { return k_user; });
  const auto cmodw_rt = xa_air_strip_cmod_worker(cmodp, xa_cmod_xcmprof(cmodp));
  const auto id_rt = (id_base + ((rt_off + int64_t{3}) * int64_t{10000000}));
  const auto rt_task = al_cons(al_sym("rt-full"), al_list(id_rt, cmodw_rt));
  const auto tail_tasks = al_if(al_truthy(has_top), [&]() { return al_list(top_task, rt_task); }, [&]() { return al_list(rt_task); });
  const auto all_list = xa_append_fast(user_tasks, tail_tasks);
  const auto res_vec = [&]() -> AlVal {
    if (al_is_null(chk)) {
      return al_pmap(xa_air_m4b_unified_worker, xa_air_list_to_vec(all_list));
    } else {
      const auto rv = al_pmap(xa_air_m4b_unified_worker, xa_air_list_to_vec(xa_append_fast(all_list, al_list(al_cons(al_sym("tychk"), chk)))));
      return xa_air_vec_from_loop(rv, int64_t{0}, al_fx_sub(al_len(rv), int64_t{1}), nullptr);
    }
  }();
  const auto jit_note_p = xa_air_m4b_jit_note_p(true, cmodp);
  const auto sst0 = xa_stream_new(
    al_if(al_truthy(jit_note_p), [&]() { return xa_elf_air_jit_code_off(); }, [&]() { return xa_elf_code_off(); }),
    nullptr
  );
  const auto sst1a = xa_stream_add_ir(xa_air_m4b_trampoline_ir(), int64_t{4194304}, sst0);
  const auto sst1 = xa_stream_add_ir(xa_air_m4b_jit_compat_ir(), int64_t{4194304}, sst1a);
  const auto rpos0 = al_head(sst1);
  const auto rpad0 = xa_align16_pad(rpos0);
  const auto rpr = xa_par_merge_chunks_range(
    res_vec,
    rt_off,
    al_fx_add(rt_off, int64_t{1}),
    cmodp,
    int64_t{4194304},
    al_fx_add(rpos0, rpad0),
    al_nth(int64_t{1}, sst1),
    xa_push_nops(rpad0, al_nth(int64_t{2}, sst1)),
    xa_cmod_xcmcold(cmodp),
    xa_cmod_xcmsyms(cmodp),
    xa_cmod_xcmsymord(cmodp),
    xa_cmod_xcmstrs(cmodp),
    xa_cmod_xcmstrord(cmodp),
    xa_cmod_xcmbigs(cmodp),
    xa_cmod_xcmbigord(cmodp),
    xa_cmod_xcmquos(cmodp),
    xa_cmod_xcmdata(cmodp),
    true
  );
  const auto cmod0d = al_head(rpr);
  const auto sst2 = al_tail(rpr);
  const auto rt_jit_cands = al_nth(int64_t{11}, al_at(res_vec, rt_off));
  const auto bclo_refs = al_map_keys(xa_air_rt_bclo_table());
  const auto rt_data0 = xa_air_m4b_rt_data_opts(bclo_refs, nullptr);
  const auto def_lbls = xa_air_m4b_collect_data_lbls(
    rt_data0,
    xa_lbl_put("xa_bss_base", true, al_nth(int64_t{1}, sst2))
  );
  const auto jit_syms = xa_air_rt_filter_defined_syms(rt_jit_cands, def_lbls, nullptr);
  const auto upos0 = al_head(sst2);
  const auto upad0 = xa_align16_pad(upos0);
  const auto fpr = xa_par_merge_chunks_range(
    res_vec,
    int64_t{0},
    k_user,
    cmod0d,
    int64_t{4194304},
    al_fx_add(upos0, upad0),
    al_nth(int64_t{1}, sst2),
    xa_push_nops(upad0, al_nth(int64_t{2}, sst2)),
    xa_cmod_xcmcold(cmod0d),
    xa_cmod_xcmsyms(cmod0d),
    xa_cmod_xcmsymord(cmod0d),
    xa_cmod_xcmstrs(cmod0d),
    xa_cmod_xcmstrord(cmod0d),
    xa_cmod_xcmbigs(cmod0d),
    xa_cmod_xcmbigord(cmod0d),
    xa_cmod_xcmquos(cmod0d),
    xa_cmod_xcmdata(cmod0d),
    true
  );
  const auto top_cres = al_if(al_truthy(has_top), [&]() { return al_at(res_vec, k_user); }, [&]() { return nullptr; });
  const auto cmod1a = xa_cmod_upd(al_head(fpr), al_sym(":code"), nullptr);
  const auto cmod1b = al_if(al_is_null(top_cres), [&]() { return cmod1a; }, [&]() { return xa_air_merge_chunk_cmod(top_cres, cmod1a); });
  const auto cmod1 = xa_cmod_upd(
    cmod1b,
    al_sym(":id"),
    (id_base + ((rt_off + int64_t{5}) * int64_t{10000000}))
  );
  const auto sst3 = al_tail(fpr);
  const auto iq = xa_air_m4b_compile_init_program_qs(cmod1, top_fn, sst3);
  const auto ipr = al_head(iq);
  const auto modf = al_head(ipr);
  const auto sstf0 = al_tail(ipr);
  const auto sstf = al_if(al_is_null(top_cres), [&]() { return sstf0; }, [&]() { return xa_air_append_chunk_code(top_cres, int64_t{4194304}, sstf0); });
  const auto rtdata = xa_air_m4b_rt_data_opts(bclo_refs, jit_syms);
  const auto udata = xa_air_m4b_user_data_qs(modf, al_tail(iq));
  return xa_dwarf_finish_elf(
    modf,
    sstf,
    rtdata,
    udata,
    al_if(al_truthy(jit_note_p), [&]() { return al_cat("M4B_X64_", "JIT_V01"); }, [&]() { return nullptr; })
  );
}

/// Compile already-lowered AIR-H functions in a parallel fused pipeline (LPT chunks + single-wave RT overlap when JIT),
/// running a pending deferred type check `chk` inside the codegen wave.
[[nodiscard]] AlVal xa_air_m4b_finish_hmod_par(auto cmod0, auto top_fn, auto prof, auto hfuncs, auto mod_data, auto chk) {
  const auto fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
  const auto wcr = xa_air_wproof_certify_fns_opt(hfuncs, xa_air_h2l_build_data_kinds(mod_data, AlMap{}));
  const auto data_kinds = al_tail(wcr);
  const auto kd_ctx = xa_air_opt_kd_collect_seeds(al_head(wcr), mod_data);
  const auto ptw = al_if(al_is_null(prof), [&]() { return xa_air_pwf_ptw_par_prep(al_head(wcr), data_kinds, mod_data, fn_lbl_map0); }, [&]() { return al_list(al_head(wcr), nullptr, nullptr); });
  const auto reg_fns = al_if(al_is_null(al_nth(int64_t{2}, ptw)), [&]() { return hfuncs; }, [&]() { return xa_append_fast(hfuncs, al_nth(int64_t{2}, ptw)); });
  const auto fn_lbl_map1 = xa_air_reg_lifted_lams_loop(reg_fns, fn_lbl_map0, int64_t{0});
  const auto cmod0b = xa_air_emit_lam_clos(reg_fns, fn_lbl_map1, top_fn, cmod0);
  const auto fn_lbl_map = xa_be_x64_fpx_label_map(fn_lbl_map1);
  const auto data_map = xa_air_build_data_map_loop(mod_data, AlMap{});
  const auto cmodp = xa_air_preintern_data_loop(mod_data, cmod0b);
  const auto f_sp = xa_air_split_top_fn(
    al_nth(int64_t{0}, ptw),
    top_fn,
    xa_cmod_xcmfuns(cmodp),
    nullptr,
    nullptr
  );
  const auto l_sp = [&]() -> AlVal {
    if (al_is_null(al_nth(int64_t{1}, ptw))) {
      return al_cons(nullptr, nullptr);
    } else {
      return xa_air_split_top_fn(
        al_nth(int64_t{1}, ptw),
        top_fn,
        xa_cmod_xcmfuns(cmodp),
        nullptr,
        nullptr
      );
    }
  }();
  const auto u_hfns = al_if(al_is_null(al_head(l_sp)), [&]() { return al_head(f_sp); }, [&]() { return xa_append_fast(al_head(f_sp), xa_air_pwf_ptw_tag(al_head(l_sp), nullptr)); });
  const auto top_hfns = al_if(al_is_null(al_tail(l_sp)), [&]() { return al_tail(f_sp); }, [&]() { return xa_append_fast(al_tail(f_sp), xa_air_pwf_ptw_tag(al_tail(l_sp), nullptr)); });
  const auto hjit = xa_air_m4b_hfuncs_jit_p(hfuncs);
  const auto bclo_tbl = al_if(al_truthy(hjit), [&]() { return nullptr; }, [&]() { return xa_air_rt_bclo_table(); });
  const auto cmod_bclos0 = al_if(al_truthy(hjit), [&]() { return nullptr; }, [&]() { return xa_air_m4b_cmod_bclos_tbl(cmodp, bclo_tbl); });
  const auto pre_jit_p = al_or(hjit, [&]() -> AlVal { return xa_air_m4b_any_full_runtime_ref_p(cmod_bclos0); });
  const auto cmodw = xa_air_m4b_worker_cmod(cmodp, prof);
  const auto id0 = xa_cmod_xcmid(cmodp);
  const auto n_u = xa_list_len(u_hfns);
  const auto nchunks = xa_air_choose_nchunks(n_u, pre_jit_p);
  const auto u_weighted = al_if(al_truthy(xa_sb_has_p(xa_air_wproof_tbl_key(), data_kinds)), [&]() { return xa_air_weight_hfns_loop(u_hfns, nullptr); }, [&]() { return xa_air_weight_hfns_orig_loop(u_hfns, xa_air_hfn_weight_map(hfuncs, {}), nullptr); });
  const auto u_chunks = xa_air_lpt_partition(u_weighted, nchunks);
  const auto k_user = xa_list_len(u_chunks);
  const auto target = xa_air_ra_target_x64();
  const auto wopts = al_list(pre_jit_p, prof, bclo_tbl, target, kd_ctx);
  if (al_truthy(pre_jit_p)) {
    const auto u_tasks = xa_air_m4b_mk_hfn_tasks(
      u_chunks,
      int64_t{0},
      id0,
      cmodw,
      data_kinds,
      fn_lbl_map,
      data_map,
      top_fn,
      wopts,
      al_sym("hfn"),
      nullptr
    );
    const auto top_task = [&]() -> AlVal {
      if (al_is_null(top_hfns)) {
        return nullptr;
      } else {
        return al_cons(al_sym("hfn"), al_list(
          (id0 + ((k_user + int64_t{1}) * int64_t{10000000})),
          top_hfns,
          cmodw,
          data_kinds,
          fn_lbl_map,
          data_map,
          top_fn,
          wopts
        ));
      }
    }();
    return xa_air_m4b_finish_unified_jit(cmodp, top_fn, u_tasks, top_task, k_user, id0, chk);
  } else {
    const auto u_tasks = xa_air_m4b_mk_hfn_tasks(
      u_chunks,
      int64_t{0},
      id0,
      cmodw,
      data_kinds,
      fn_lbl_map,
      data_map,
      top_fn,
      wopts,
      nullptr,
      nullptr
    );
    const auto has_top = (!al_is_null(top_hfns));
    const auto all_tasks = xa_air_list_to_vec(
      [&]() -> AlVal {
        if (al_truthy(has_top)) {
          return xa_append_fast(
            u_tasks,
            al_list(
              al_list(
                (id0 + ((k_user + int64_t{1}) * int64_t{10000000})),
                top_hfns,
                cmodw,
                data_kinds,
                fn_lbl_map,
                data_map,
                top_fn,
                wopts
              )
            )
          );
        } else {
          return u_tasks;
        }
      }()
    );
    const auto wave = xa_air_m4b_pmap_fused(all_tasks, al_sym("hfn"), chk, nullptr);
    const auto raw_vec = al_head(wave);
    const auto top_raw = al_if(al_truthy(has_top), [&]() { return al_at(raw_vec, k_user); }, [&]() { return nullptr; });
    const auto unp0 = xa_air_m4b_unpack_fused_loop(
      raw_vec,
      int64_t{0},
      k_user,
      nullptr,
      pre_jit_p,
      AlMap{},
      nullptr,
      AlMap{},
      nullptr,
      int64_t{0}
    );
    const auto unp = [&]() -> AlVal {
      if (al_is_null(top_raw)) {
        return unp0;
      } else {
        const auto t_unp = xa_air_m4b_unpack_fused_loop(
          std::vector<AlVal>{top_raw},
          int64_t{0},
          int64_t{1},
          nullptr,
          al_nth(int64_t{1}, unp0),
          AlMap{},
          nullptr,
          AlMap{},
          nullptr,
          al_nth(int64_t{4}, unp0)
        );
        const auto tj = al_nth(int64_t{1}, t_unp);
        const auto tb = al_if(al_truthy(tj), [&]() { return nullptr; }, [&]() { return xa_air_m4b_merge_bclos(al_nth(int64_t{2}, t_unp), al_nth(int64_t{2}, unp0)); });
        const auto tr = al_if(al_truthy(tj), [&]() { return nullptr; }, [&]() { return xa_append_fast(al_nth(int64_t{3}, t_unp), al_nth(int64_t{3}, unp0)); });
        return al_list(al_nth(int64_t{0}, unp0), tj, tb, tr, al_nth(int64_t{4}, t_unp));
      }
    }();
    const auto user_res_vec = al_nth(int64_t{0}, unp);
    const auto top_cres = al_if(al_is_null(top_raw), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{0}, top_raw); });
    const auto jit_chunks = al_nth(int64_t{1}, unp);
    const auto chunk_bclos = al_nth(int64_t{2}, unp);
    const auto u_refs = al_nth(int64_t{3}, unp);
    const auto qs_roots = xa_air_m4b_qs_roots(al_nth(int64_t{4}, unp));
    const auto md_bclos = al_if((al_truthy(jit_chunks) || al_is_null(mod_data)), [&]() { return nullptr; }, [&]() { return al_reverse(al_tail(xa_air_rt_scan_sexp_bclos(mod_data, bclo_tbl, AlMap{}, nullptr))); });
    const auto cmod_bclos = al_if(al_truthy(jit_chunks), [&]() { return nullptr; }, [&]() { return cmod_bclos0; });
    const auto bclo_refs0 = al_if(al_truthy(jit_chunks), [&]() { return nullptr; }, [&]() { return xa_air_m4b_merge_bclos(chunk_bclos, xa_air_m4b_merge_bclos(md_bclos, cmod_bclos)); });
    const auto uses_jit_p = al_or(jit_chunks, [&]() -> AlVal { return xa_air_m4b_any_full_runtime_ref_p(bclo_refs0); });
    const auto jit_note_p = xa_air_m4b_jit_note_p(uses_jit_p, cmodp);
    const auto cmod_rt0 = xa_cmod_upd(cmodp, al_sym(":id"), (id0 + ((k_user + int64_t{3}) * int64_t{10000000})));
    const auto s2 = xa_air_m4b_stage2_rt_prep_tbl(
      u_refs,
      cmod_rt0,
      uses_jit_p,
      bclo_refs0,
      qs_roots,
      jit_note_p,
      nullptr,
      true,
      bclo_tbl
    );
    const auto cmod0d = al_nth(int64_t{0}, s2);
    const auto sst2 = al_nth(int64_t{1}, s2);
    const auto bclo_refs = al_nth(int64_t{2}, s2);
    const auto jit_syms = al_nth(int64_t{3}, s2);
    const auto pos0 = al_head(sst2);
    const auto pad0 = xa_align16_pad(pos0);
    const auto pos0a = al_fx_add(pos0, pad0);
    const auto acc0a = xa_push_nops(pad0, al_nth(int64_t{2}, sst2));
    const auto fpr = xa_par_merge_chunks_opts(
      user_res_vec,
      int64_t{0},
      cmod0d,
      int64_t{4194304},
      pos0a,
      al_nth(int64_t{1}, sst2),
      acc0a,
      xa_cmod_xcmcold(cmod0d),
      xa_cmod_xcmsyms(cmod0d),
      xa_cmod_xcmsymord(cmod0d),
      xa_cmod_xcmstrs(cmod0d),
      xa_cmod_xcmstrord(cmod0d),
      xa_cmod_xcmbigs(cmod0d),
      xa_cmod_xcmbigord(cmod0d),
      xa_cmod_xcmquos(cmod0d),
      xa_cmod_xcmdata(cmod0d),
      true
    );
    const auto cmod1a = xa_cmod_upd(al_head(fpr), al_sym(":code"), nullptr);
    const auto cmod1 = al_if(al_is_null(top_cres), [&]() { return cmod1a; }, [&]() { return xa_air_merge_chunk_cmod(top_cres, cmod1a); });
    const auto sst3 = al_tail(fpr);
    const auto iq = xa_air_m4b_compile_init_program_qs(cmod1, top_fn, sst3);
    const auto ipr = al_head(iq);
    const auto modf = al_head(ipr);
    const auto sstf0 = al_tail(ipr);
    const auto sstf = al_if(al_is_null(top_cres), [&]() { return sstf0; }, [&]() { return xa_air_append_chunk_code(top_cres, int64_t{4194304}, sstf0); });
    const auto bclo_refs_f = al_if(al_truthy(uses_jit_p), [&]() { return bclo_refs; }, [&]() { return xa_air_m4b_merge_bclos(bclo_refs, xa_air_m4b_cmod_bclos_tbl(modf, bclo_tbl)); });
    const auto udata = xa_air_m4b_user_data_qs(modf, al_tail(iq));
    const auto rtdata = xa_air_m4b_rt_data_for_live_tbl(
      bclo_refs_f,
      jit_syms,
      uses_jit_p,
      sstf,
      udata,
      bclo_tbl
    );
    return xa_dwarf_finish_elf(
      modf,
      sstf,
      rtdata,
      udata,
      al_if(al_truthy(jit_note_p), [&]() { return al_cat("M4B_X64_", "JIT_V01"); }, [&]() { return nullptr; })
    );
  }
}

/// The candidates of `cands` the private screen picked (plan count >= 1).
// local
[[nodiscard]] AlVal xa_air_m4b_inline_private_cands(auto names, auto cands, auto plan, auto acc) {
  if (al_is_null(names)) {
    return acc;
  } else if (al_get(plan, al_head(names)) > int64_t{0}) {
    return xa_air_m4b_inline_private_cands(
      al_tail(names),
      cands,
      plan,
      al_put(acc, al_head(names), al_get(cands, al_head(names)))
    );
  } else {
    return xa_air_m4b_inline_private_cands(al_tail(names), cands, plan, acc);
  }
}

/// The private names (plan entry >= 0) among `names`: only those may be dropped once nothing references them.
// local
[[nodiscard]] AlVal xa_air_m4b_inline_shakeable(auto names, auto plan, auto acc) {
  if (al_is_null(names)) {
    return acc;
  } else if (al_get(plan, al_head(names)) >= int64_t{0}) {
    return xa_air_m4b_inline_shakeable(al_tail(names), plan, al_put(acc, al_head(names), true));
  } else {
    return xa_air_m4b_inline_shakeable(al_tail(names), plan, acc);
  }
}

/// True when a block of `bs` from `i` on is a loop header.
// local
[[nodiscard]] AlVal xa_air_m4b_blks_loop_p(auto bs, auto i, auto n) {
  if (i >= n) {
    return nullptr;
  } else if (al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(al_vec_ref(bs, i)), "loop-header"))) {
    return true;
  } else {
    return xa_air_m4b_blks_loop_p(bs, al_fx_add(i, int64_t{1}), n);
  }
}

/// AIR-H instruction count of `fn`, the thin budget's size measure (blocks cost nothing there: the straight-line blocks
/// an inlined site leaves behind are merged or fall through after legalization).
// local
[[nodiscard]] AlVal xa_air_m4b_fn_insts(auto fn) {
  const auto bs = xa_air_fn_blocks(fn);
  return xa_air_opt_h_inline_count_insts_blks(bs, int64_t{0}, al_len(bs), int64_t{0});
}

/// Summed AIR-H instruction count of `fns`.
// local
[[nodiscard]] AlVal xa_air_m4b_fns_insts(auto fns, auto acc) {
  if (al_is_null(fns)) {
    return acc;
  } else {
    return xa_air_m4b_fns_insts(al_tail(fns), al_fx_add(acc, xa_air_m4b_fn_insts(al_head(fns))));
  }
}

/// One thin pass over `fns`: rewrite each function whose loop-carrying status equals `loops` with the thin callees `tc`,
/// keeping a rewrite only while the summed instruction growth fits `room`. Returns `(fns room changed)`.
// local
[[nodiscard]] AlVal xa_air_m4b_thin_pass(auto fns, auto tc, auto thin, auto loops, auto room, auto changed, auto acc) {
  if (al_is_null(fns)) {
    return al_list(al_reverse(acc), room, changed);
  } else {
    const auto fn = al_head(fns);
    const auto bs = xa_air_fn_blocks(fn);
    const auto take = ((room > int64_t{0}) && al_eq(loops, xa_air_m4b_blks_loop_p(bs, int64_t{0}, al_len(bs))));
    const auto nf = al_if(al_truthy(take), [&]() { return al_head(xa_air_m4b_inline_air_fns(al_list(fn), tc, thin, nullptr)); }, [&]() { return fn; });
    const auto d = al_if(al_eq(nf, fn), [&]() { return int64_t{0}; }, [&]() { return al_fx_sub(xa_air_m4b_fn_insts(nf), xa_air_m4b_fn_insts(fn)); });
    const auto ok = ((!(al_eq(nf, fn))) && (d <= room));
    return xa_air_m4b_thin_pass(
      al_tail(fns),
      tc,
      thin,
      loops,
      al_if(al_truthy(ok), [&]() { return al_fx_sub(room, d); }, [&]() { return room; }),
      al_or(changed, [&]() -> AlVal { return ok; }),
      al_cons(al_if(al_truthy(ok), [&]() { return nf; }, [&]() { return fn; }), acc)
    );
  }
}

/// Thin phase: inline the thin callees `tc` (thin set `thin`) outside cold blocks, loop-carrying functions first, while the
/// summed AIR-H instruction growth stays within 6% of the module's instructions plus the runtime estimate (thin sites
/// mostly fold away: each replaces a call, and with it the boxes of its `f64` arguments and result). Returns the
/// rewritten functions, or nil when nothing changed.
// local
[[nodiscard]] AlVal xa_air_m4b_inline_thin_phase(auto fns, auto tc, auto thin, auto rt_est) {
  if (al_len(tc) == int64_t{0}) {
    return nullptr;
  } else {
    const auto room = al_fx_div(al_fx_mul(int64_t{6}, al_fx_add(xa_air_m4b_fns_insts(fns, int64_t{0}), rt_est)), int64_t{100});
    const auto p1 = xa_air_m4b_thin_pass(fns, tc, thin, true, room, nullptr, nullptr);
    const auto p2 = xa_air_m4b_thin_pass(
      al_nth(int64_t{0}, p1),
      tc,
      thin,
      nullptr,
      al_nth(int64_t{1}, p1),
      al_nth(int64_t{2}, p1),
      nullptr
    );
    if (al_truthy(al_nth(int64_t{2}, p2))) {
      return al_nth(int64_t{0}, p2);
    } else {
      return nullptr;
    }
  }
}

/// Rewrite `fns` with the private candidates `pc` (at most 3 sites per caller), drop the names of `shk` left
/// unreferenced and run the generic AIR-H inliner. Returns `(cmod . fns)`.
// local
[[nodiscard]] AlVal xa_air_m4b_inline_apply(auto cmod, auto fns, auto pc, auto shk, auto kinds) {
  const auto rw = al_if((al_len(pc) == int64_t{0}), [&]() { return fns; }, [&]() { return xa_air_m4b_inline_air_fns(fns, pc, AlMap{}, nullptr); });
  const auto shaken = xa_air_m4b_inline_shake_fns(
    rw,
    shk,
    xa_air_m4b_inline_live_fns(rw, shk, AlMap{}),
    AlMap{},
    nullptr
  );
  return al_cons(xa_cmod_upd(
    cmod,
    al_sym(":funord"),
    xa_air_m4b_inline_keep_ord(xa_cmod_xcmfunord(cmod), al_tail(shaken), nullptr)
  ), xa_air_opt_h_inline_m4b_fns(al_head(shaken), kinds));
}

/// Inline the candidates of `ct` `(cands . thin)` into `fns`: the budgeted thin phase first, then the private picks at
/// their remaining sites under the original 1% guard measured from the thin result, so thin inlining never costs the
/// private picks their place; private names left unreferenced are dropped. Returns `(cmod . fns)`.
// local
[[nodiscard]] AlVal xa_air_m4b_inline_phases(auto cmod, auto fns, auto ct, auto plan, auto kinds) {
  const auto cands = al_head(ct);
  const auto thin = al_tail(ct);
  const auto rt_est = (al_truthy(xa_air_m4b_hfuncs_jit_p(fns)) ? int64_t{18000} : int64_t{6000});
  const auto fns_t = xa_air_m4b_inline_thin_phase(
    fns,
    xa_air_m4b_inline_sub_map(al_map_keys(cands), cands, thin, AlMap{}),
    thin,
    rt_est
  );
  const auto thin_ok = (!al_is_null(fns_t));
  const auto fns1 = al_if(al_truthy(thin_ok), [&]() { return fns_t; }, [&]() { return fns; });
  const auto pc = xa_air_m4b_inline_private_cands(al_map_keys(cands), cands, plan, AlMap{});
  const auto tshk = al_if(al_truthy(thin_ok), [&]() { return xa_air_m4b_inline_shakeable(al_map_keys(thin), plan, AlMap{}); }, [&]() { return AlMap{}; });
  const auto shk = xa_air_m4b_inline_shakeable(al_map_keys(pc), plan, tshk);
  const auto base = xa_air_m4b_count_fns_insts(fns1, int64_t{0});
  const auto r = al_if((al_len(pc) == int64_t{0}), [&]() { return nullptr; }, [&]() { return xa_air_m4b_inline_apply(cmod, fns1, pc, shk, kinds); });
  const auto delta = al_if(al_is_null(r), [&]() { return int64_t{0}; }, [&]() { return al_fx_sub(xa_air_m4b_count_fns_insts(al_tail(r), int64_t{0}), base); });
  if ((!al_is_null(r)) &&
    ((delta <= int64_t{0}) || ((delta * int64_t{100}) <= al_fx_add(base, rt_est)))) {
    return r;
  } else if (al_truthy(thin_ok)) {
    return xa_air_m4b_inline_apply(cmod, fns_t, AlMap{}, tshk, kinds);
  } else {
    return al_cons(cmod, xa_air_opt_h_inline_m4b_fns(fns, kinds));
  }
}

/// Single-pass `-O2` inlining driver: lowers once, applies AIR-H private inlining + 1% AIR-H size guard, and compiles once
/// (a pending deferred type check `chk` rides the parallel codegen wave, else runs before sequential codegen).
[[nodiscard]] AlVal xa_air_m4b_o2_inline_single_pass(auto cmod, auto plan0, auto chk) {
  const auto top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod), int64_t{0});
  const auto pk = xa_air_m4b_o2_inline_pick(cmod, plan0, top_fn);
  const auto final_cmod = al_nth(int64_t{0}, pk);
  const auto final_fns = al_nth(int64_t{1}, pk);
  const auto data = al_nth(int64_t{2}, pk);
  if (xa_list_len(final_fns) >= int64_t{64}) {
    return xa_air_m4b_finish_hmod_par(final_cmod, top_fn, nullptr, final_fns, data, chk);
  } else {
    [[maybe_unused]] const auto _c = xa_air_run_deferred_chk(chk);
    return xa_air_m4b_finish_hmod(
      final_cmod,
      top_fn,
      nullptr,
      nullptr,
      true,
      xa_air_mk_mod("module", data, final_fns, al_list("target-independent"))
    );
  }
}

/// Lower once and apply the `-O2` inline plan, returning `(cmod fns data)`; shared by the stock and checked builds so
/// both inline identically. The plan gains the raw worker of each dual-entry candidate (xa-air-m4b-inline-plan-duals).
[[nodiscard]] AlVal xa_air_m4b_o2_inline_pick(auto cmod, auto plan0, auto top_fn) {
  const auto sr = xa_air_l_scan_cmod(cmod, top_fn, nullptr);
  const auto sigs = [&]() -> AlVal {
    if (al_truthy(xa_air_err_p(sr))) {
      throw std::runtime_error(al_str(al_tail(sr)));
    } else {
      return al_nth(int64_t{0}, al_tail(sr));
    }
  }();
  const auto plan = xa_air_m4b_inline_plan_duals(al_map_keys(plan0), sigs, plan0);
  const auto defs = al_nth(int64_t{1}, al_tail(sr));
  const auto pure_clo = xa_air_l_cmod_pure_clo_p(cmod, true);
  const auto hd = xa_air_m4b_lower_defs_par(defs, sigs, top_fn, pure_clo);
  const auto fns = xa_air_l_tag_mod_locals(al_head(hd), cmod, top_fn, nullptr);
  const auto data = al_tail(hd);
  const auto kinds = xa_air_opt_h_inline_build_data_kinds(data, AlMap{});
  const auto ct = xa_air_m4b_inline_final_cands(
    xa_air_m4b_inline_air_candidates(
      fns,
      plan,
      sigs,
      kinds,
      xa_air_l_build_fn_map(fns, AlMap{}),
      AlMap{}
    ),
    plan
  );
  const auto picked = al_if((al_len(al_head(ct)) == int64_t{0}), [&]() { return al_cons(cmod, xa_air_opt_h_inline_m4b_fns(fns, kinds)); }, [&]() { return xa_air_m4b_inline_phases(cmod, fns, ct, plan, kinds); });
  return al_list(al_head(picked), al_tail(picked), data);
}

/// Back end of `xa-compile-air-m4b-elf-full-prof` on an already prepared module `cmod0` (the warm compile daemon prepares
/// it with a per-request `--no-typecheck`), returning the packed ELF64; `prof` enables per-function profiler fids.
/// Uses single-pass AIR-H inlining + parallel fused codegen at `-O2` when private inline candidates exist.
// effects: (!jit !try)
[[nodiscard]] AlVal xa_compile_air_m4b_cmod_elf(auto cmod, auto prof) {
  return xa_compile_air_m4b_cmod_elf_chk(cmod, prof, nullptr);
}

/// `xa-compile-air-m4b-cmod-elf` with a pending deferred frontend type check `chk` (or `nil`), which runs as a task of
/// the parallel codegen wave, or before codegen on the sequential paths. A `--caps` build inlines like any other: the
/// frontend has already checked the whole program against its grant, and every inlinee is capability-free
/// (xa-air-m4b-inline-capfree-p); only the sandbox (whose step budget counts calls) keeps its calls.
// effects: (!jit !try)
[[nodiscard]] AlVal xa_compile_air_m4b_cmod_elf_chk(auto cmod, auto prof, auto chk) {
  const auto enabled = al_and(
    xa_cmod_o2_p(cmod),
    [&]() -> AlVal {
      return ((!al_truthy(xa_cmod_sandbox_p(cmod))) &&
        (!(al_truthy(xa_air_m4b_no_inline_p(cmod, prof)))));
    }
  );
  const auto plan = al_if(al_truthy(enabled), [&]() { return xa_air_m4b_inline_plan(cmod); }, [&]() { return AlMap{}; });
  if (al_len(plan) > int64_t{0}) {
    return xa_air_m4b_o2_inline_single_pass(cmod, plan, chk);
  } else {
    return xa_compile_air_m4b_cmod_elf_plan(cmod, prof, chk);
  }
}

/// Emit the M4b pipeline using LPT-balanced parallel fused chunks and single-wave RT overlap when JIT is detected; a
/// pending deferred type check `chk` rides the codegen wave, else runs before sequential codegen. Only the sandbox
/// selects the sequential uninlined path; a `--caps` grant changes no code generation.
// effects: (!jit !try)
[[nodiscard]] AlVal xa_compile_air_m4b_cmod_elf_plan(auto cmod0, auto prof, auto chk) {
  const auto top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), int64_t{0});
  const auto n_f0 = al_fx_add(xa_list_len(xa_cmod_xcmfunord(cmod0)), xa_list_len(xa_cmod_xcmtops(cmod0)));
  const auto sb = xa_cmod_sandbox_p(cmod0);
  const auto no_inl = xa_air_m4b_no_inline_p(cmod0, prof);
  const auto inline_p = al_and(
    xa_cmod_o2_p(cmod0),
    [&]() -> AlVal {
      return (al_is_null(no_inl) && al_is_null(sb));
    }
  );
  const auto wp_p = al_and(
    al_is_null(sb),
    [&]() -> AlVal {
      return al_and(
        (n_f0 >= int64_t{64}),
        [&]() -> AlVal {
          return al_or(
            xa_air_wproof_module_proposals_p(cmod0),
            [&]() -> AlVal {
              return al_and(
                xa_cmod_o2_p(cmod0),
                [&]() -> AlVal {
                  return al_and(
                    al_is_null(prof),
                    [&]() -> AlVal {
                      return al_and(
                        (n_f0 <= int64_t{2048}),
                        [&]() -> AlVal {
                          return xa_air_pwf_utbl_pvec_p(xa_cmod_utbl(cmod0));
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
  const auto par_fused_p = (al_is_null(sb) && (n_f0 >= int64_t{64}) && al_is_null(wp_p));
  if (al_truthy(par_fused_p)) {
    const auto sr = xa_air_l_scan_cmod(cmod0, top_fn, nullptr);
    const auto fn_lbl_map0 = xa_be_x64_fpx_label_map(xa_air_add_scan_def_lbls(sr, xa_air_build_fn_lbl_map(cmod0, top_fn)));
    if (al_truthy(xa_air_err_p(sr))) {
      throw std::runtime_error(al_str(al_tail(sr)));
    } else {
      const auto fn_sigs = al_nth(int64_t{0}, al_tail(sr));
      const auto d_sp = xa_air_split_top_defs(al_nth(int64_t{1}, al_tail(sr)), top_fn, nullptr, nullptr);
      const auto defs = al_head(d_sp);
      const auto top_defs = al_tail(d_sp);
      const auto pre_jit_p = xa_air_m4b_pre_jit_p(cmod0);
      const auto cmodp = xa_par_preintern_loop(
        xa_cmod_xcmtops(cmod0),
        xa_par_preintern_defuns(xa_cmod_xcmfunord(cmod0), cmod0)
      );
      const auto cmodw = xa_air_m4b_worker_cmod(cmodp, prof);
      const auto id0 = xa_cmod_xcmid(cmodp);
      const auto bclo_tbl = al_if(al_truthy(pre_jit_p), [&]() { return nullptr; }, [&]() { return xa_air_rt_bclo_table(); });
      const auto target = xa_air_ra_target_x64();
      const auto wopts = al_list(
        pre_jit_p,
        prof,
        inline_p,
        xa_air_l_cmod_pure_clo_p(cmod0, true),
        bclo_tbl,
        target
      );
      const auto nchunks = xa_air_choose_nchunks(xa_list_len(defs), pre_jit_p);
      const auto u_chunks = xa_air_lpt_partition(xa_air_weight_defs_loop(defs, nullptr), nchunks);
      const auto k_user = xa_list_len(u_chunks);
      if (al_truthy(pre_jit_p)) {
        const auto u_tasks = xa_air_m4b_mk_def_tasks(
          u_chunks,
          int64_t{0},
          id0,
          cmodw,
          fn_sigs,
          fn_lbl_map0,
          top_fn,
          wopts,
          al_sym("def"),
          nullptr
        );
        const auto top_task = [&]() -> AlVal {
          if (al_is_null(top_defs)) {
            return nullptr;
          } else {
            return al_cons(al_sym("def"), al_list(
              k_user,
              (id0 + ((k_user + int64_t{1}) * int64_t{10000000})),
              ((k_user + int64_t{1}) * int64_t{1000000}),
              top_defs,
              cmodw,
              fn_sigs,
              fn_lbl_map0,
              top_fn,
              wopts
            ));
          }
        }();
        return xa_air_m4b_finish_unified_jit(cmodp, top_fn, u_tasks, top_task, k_user, id0, chk);
      } else {
        const auto u_tasks = xa_air_m4b_mk_def_tasks(
          u_chunks,
          int64_t{0},
          id0,
          cmodw,
          fn_sigs,
          fn_lbl_map0,
          top_fn,
          wopts,
          nullptr,
          nullptr
        );
        const auto has_top = (!al_is_null(top_defs));
        const auto all_tasks = xa_air_list_to_vec(
          [&]() -> AlVal {
            if (al_truthy(has_top)) {
              return xa_append_fast(
                u_tasks,
                al_list(
                  al_list(
                    k_user,
                    (id0 + ((k_user + int64_t{1}) * int64_t{10000000})),
                    ((k_user + int64_t{1}) * int64_t{1000000}),
                    top_defs,
                    cmodw,
                    fn_sigs,
                    fn_lbl_map0,
                    top_fn,
                    wopts
                  )
                )
              );
            } else {
              return u_tasks;
            }
          }()
        );
        const auto wave = xa_air_m4b_pmap_fused(all_tasks, al_sym("def"), chk, nullptr);
        const auto raw_vec = al_head(wave);
        const auto top_raw = al_if(al_truthy(has_top), [&]() { return al_at(raw_vec, k_user); }, [&]() { return nullptr; });
        const auto unp0 = xa_air_m4b_unpack_fused_loop(
          raw_vec,
          int64_t{0},
          k_user,
          nullptr,
          pre_jit_p,
          AlMap{},
          nullptr,
          AlMap{},
          nullptr,
          int64_t{0}
        );
        const auto unp = [&]() -> AlVal {
          if (al_is_null(top_raw)) {
            return unp0;
          } else {
            const auto t_unp = xa_air_m4b_unpack_fused_loop(
              std::vector<AlVal>{top_raw},
              int64_t{0},
              int64_t{1},
              nullptr,
              al_nth(int64_t{1}, unp0),
              AlMap{},
              nullptr,
              AlMap{},
              nullptr,
              al_nth(int64_t{4}, unp0)
            );
            const auto tj = al_nth(int64_t{1}, t_unp);
            const auto tb = al_if(al_truthy(tj), [&]() { return nullptr; }, [&]() { return xa_air_m4b_merge_bclos(al_nth(int64_t{2}, t_unp), al_nth(int64_t{2}, unp0)); });
            const auto tr = al_if(al_truthy(tj), [&]() { return nullptr; }, [&]() { return xa_append_fast(al_nth(int64_t{3}, t_unp), al_nth(int64_t{3}, unp0)); });
            return al_list(al_nth(int64_t{0}, unp0), tj, tb, tr, al_nth(int64_t{4}, t_unp));
          }
        }();
        const auto user_res_vec = al_nth(int64_t{0}, unp);
        const auto top_cres = al_if(al_is_null(top_raw), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{0}, top_raw); });
        const auto jit_chunks = al_nth(int64_t{1}, unp);
        const auto chunk_bclos = al_nth(int64_t{2}, unp);
        const auto u_refs = al_nth(int64_t{3}, unp);
        const auto qs_roots = xa_air_m4b_qs_roots(al_nth(int64_t{4}, unp));
        const auto cmod_bclos = al_if(al_truthy(jit_chunks), [&]() { return nullptr; }, [&]() { return xa_air_m4b_cmod_bclos_tbl(cmodp, bclo_tbl); });
        const auto bclo_refs0 = al_if(al_truthy(jit_chunks), [&]() { return nullptr; }, [&]() { return xa_air_m4b_merge_bclos(chunk_bclos, cmod_bclos); });
        const auto uses_jit_p = al_or(jit_chunks, [&]() -> AlVal { return xa_air_m4b_any_full_runtime_ref_p(bclo_refs0); });
        const auto jit_note_p = xa_air_m4b_jit_note_p(uses_jit_p, cmodp);
        const auto cmod_rt0 = xa_cmod_upd(cmodp, al_sym(":id"), (id0 + ((k_user + int64_t{3}) * int64_t{10000000})));
        const auto s2 = xa_air_m4b_stage2_rt_prep_tbl(
          u_refs,
          cmod_rt0,
          uses_jit_p,
          bclo_refs0,
          qs_roots,
          jit_note_p,
          nullptr,
          true,
          bclo_tbl
        );
        const auto cmod0d = al_nth(int64_t{0}, s2);
        const auto sst2 = al_nth(int64_t{1}, s2);
        const auto bclo_refs = al_nth(int64_t{2}, s2);
        const auto jit_syms = al_nth(int64_t{3}, s2);
        const auto pos0 = al_head(sst2);
        const auto pad0 = xa_align16_pad(pos0);
        const auto pos0a = al_fx_add(pos0, pad0);
        const auto acc0a = xa_push_nops(pad0, al_nth(int64_t{2}, sst2));
        const auto fpr = xa_par_merge_chunks_opts(
          user_res_vec,
          int64_t{0},
          cmod0d,
          int64_t{4194304},
          pos0a,
          al_nth(int64_t{1}, sst2),
          acc0a,
          xa_cmod_xcmcold(cmod0d),
          xa_cmod_xcmsyms(cmod0d),
          xa_cmod_xcmsymord(cmod0d),
          xa_cmod_xcmstrs(cmod0d),
          xa_cmod_xcmstrord(cmod0d),
          xa_cmod_xcmbigs(cmod0d),
          xa_cmod_xcmbigord(cmod0d),
          xa_cmod_xcmquos(cmod0d),
          xa_cmod_xcmdata(cmod0d),
          true
        );
        const auto cmod1a = xa_cmod_upd(al_head(fpr), al_sym(":code"), nullptr);
        const auto cmod1 = al_if(al_is_null(top_cres), [&]() { return cmod1a; }, [&]() { return xa_air_merge_chunk_cmod(top_cres, cmod1a); });
        const auto sst3 = al_tail(fpr);
        const auto iq = xa_air_m4b_compile_init_program_qs(cmod1, top_fn, sst3);
        const auto ipr = al_head(iq);
        const auto modf = al_head(ipr);
        const auto sstf0 = al_tail(ipr);
        const auto sstf = al_if(al_is_null(top_cres), [&]() { return sstf0; }, [&]() { return xa_air_append_chunk_code(top_cres, int64_t{4194304}, sstf0); });
        const auto bclo_refs_f = al_if(al_truthy(uses_jit_p), [&]() { return bclo_refs; }, [&]() { return xa_air_m4b_merge_bclos(bclo_refs, xa_air_m4b_cmod_bclos_tbl(modf, bclo_tbl)); });
        const auto udata = xa_air_m4b_user_data_qs(modf, al_tail(iq));
        const auto rtdata = xa_air_m4b_rt_data_for_live_tbl(
          bclo_refs_f,
          jit_syms,
          uses_jit_p,
          sstf,
          udata,
          bclo_tbl
        );
        return xa_dwarf_finish_elf(
          modf,
          sstf,
          rtdata,
          udata,
          al_if(al_truthy(jit_note_p), [&]() { return al_cat("M4B_X64_", "JIT_V01"); }, [&]() { return nullptr; })
        );
      }
    }
  } else if (al_truthy(wp_p)) {
    return xa_air_m4b_wproof_route(cmod0, top_fn, prof, chk);
  } else {
    [[maybe_unused]] const auto _c = xa_air_run_deferred_chk(chk);
    const auto lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, al_list("module", true, nullptr));
    const auto hmod = [&]() -> AlVal {
      if (al_truthy(xa_air_err_p(lr))) {
        throw std::runtime_error(al_str(al_tail(lr)));
      } else {
        return al_tail(lr);
      }
    }();
    return xa_air_m4b_finish_hmod(cmod0, top_fn, prof, inline_p, no_inl, hmod);
  }
}

/// Optimize the shared AIR-H module, then generate its runtime, user code, and ELF data.
[[nodiscard]] AlVal xa_air_m4b_finish_hmod(auto cmod0, auto top_fn, auto prof, auto inline_p, auto no_inl, auto hmod) {
  return xa_air_m4b_finish_hmod_ir(cmod0, top_fn, prof, inline_p, no_inl, hmod, nullptr);
}

/// Verify the fully optimized module before emission and request post-RA checks for every user function.
[[nodiscard]] AlVal xa_air_m4b_finish_hmod_ir(auto cmod0, auto top_fn, auto prof, auto inline_p, auto no_inl, auto hmod, auto verify_ir) {
  const auto fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
  const auto hfuncs0 = xa_air_mod_funcs(hmod);
  const auto mod_data = xa_air_mod_data(hmod);
  const auto data_map = xa_air_build_data_map_loop(mod_data, AlMap{});
  const auto hfuncs1 = [&]() -> AlVal {
    if (al_truthy(inline_p)) {
      return xa_air_opt_h_inline_m4b_fns(
        hfuncs0,
        xa_air_opt_h_inline_build_data_kinds(mod_data, AlMap{})
      );
    } else {
      return hfuncs0;
    }
  }();
  const auto hmod1 = al_if(al_truthy(inline_p), [&]() { return xa_air_mk_mod(xa_air_mod_name(hmod), mod_data, hfuncs1, xa_air_mod_attrs(hmod)); }, [&]() { return hmod; });
  const auto lmod0 = xa_air_opt_compile_hmod_opts(
    nullptr,
    hmod1,
    al_or(inline_p, [&]() -> AlVal { return no_inl; })
  );
  const auto lfuncs0 = xa_air_mod_funcs(lmod0);
  const auto fn_lbl_map = xa_air_reg_lifted_lams_loop(lfuncs0, fn_lbl_map0, int64_t{0});
  const auto cmod0b = xa_air_preintern_data_loop(
    mod_data,
    xa_air_emit_lam_clos(lfuncs0, fn_lbl_map, top_fn, cmod0)
  );
  const auto lmod = [&]() -> AlVal {
    if (al_is_null(prof)) {
      return lmod0;
    } else {
      return xa_air_mk_mod(
        xa_air_mod_name(lmod0),
        xa_air_mod_data(lmod0),
        xa_air_attach_prof_fids_loop(lfuncs0, xa_cmod_xcmfuns(cmod0b), top_fn, nullptr),
        xa_air_mod_attrs(lmod0)
      );
    }
  }();
  [[maybe_unused]] const auto _verify = al_if(al_truthy(verify_ir), [&]() { return xa_air_m4b_verify_user(lmod); }, [&]() { return true; });
  const auto bclo_tbl = xa_air_rt_bclo_table();
  const auto bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod0b);
  const auto uses_jit_p = xa_air_m4b_mod_uses_jit_p(lmod, bclo_refs0);
  const auto jit_note_p = xa_air_m4b_jit_note_p(uses_jit_p, cmod0b);
  const auto s2 = xa_air_m4b_stage2_rt_opts_tbl(
    lmod,
    cmod0b,
    uses_jit_p,
    bclo_refs0,
    jit_note_p,
    bclo_tbl
  );
  const auto cmod0d = al_nth(int64_t{0}, s2);
  const auto sst2 = al_nth(int64_t{1}, s2);
  const auto bclo_refs = al_nth(int64_t{2}, s2);
  const auto jit_syms = al_nth(int64_t{3}, s2);
  const auto ipr = [&]() -> AlVal {
    if (al_truthy(verify_ir)) {
      return xa_air_m4b_stage3_verified(
        xa_air_mod_funcs(lmod),
        fn_lbl_map,
        data_map,
        cmod0d,
        top_fn,
        sst2
      );
    } else {
      return xa_air_m4b_stage3_compile(
        xa_air_mod_funcs(lmod),
        fn_lbl_map,
        data_map,
        cmod0d,
        top_fn,
        sst2
      );
    }
  }();
  const auto modf = al_head(ipr);
  const auto sstf = al_tail(ipr);
  const auto bclo_refs_f = al_if(al_truthy(uses_jit_p), [&]() { return bclo_refs; }, [&]() { return xa_air_m4b_merge_bclos(bclo_refs, xa_air_m4b_cmod_bclos_tbl(modf, bclo_tbl)); });
  const auto udata = xa_build_user_data_pooled(modf);
  const auto rtdata = xa_air_m4b_rt_data_for_live_tbl(
    bclo_refs_f,
    jit_syms,
    uses_jit_p,
    sstf,
    udata,
    bclo_tbl
  );
  return xa_dwarf_finish_elf(
    modf,
    sstf,
    rtdata,
    udata,
    al_if(al_truthy(jit_note_p), [&]() { return al_cat("M4B_X64_", "JIT_V01"); }, [&]() { return nullptr; })
  );
}

/// Emit checked functions and top-level initialization in the same order as the stock ELF path.
/// Compile user AIR-L functions with the verified single-threaded IR pipeline, returning `(list modf sstf user-irs pre-init)`.
// local
[[nodiscard]] AlVal xa_air_m4b_stage3_verified_irs(auto funcs, auto fn_lbl_map, auto data_map, auto cmod, auto top_fn, auto sst) {
  const auto split = xa_air_split_top_fn(funcs, top_fn, xa_cmod_xcmfuns(cmod), nullptr, nullptr);
  const auto tgt = xa_air_ra_target_x64();
  const auto user = xa_obj_x64_compile_fns_td_ir(
    al_head(split),
    fn_lbl_map,
    data_map,
    cmod,
    tgt,
    nullptr,
    true,
    nullptr
  );
  const auto top = xa_obj_x64_compile_fns_td_ir(
    al_tail(split),
    fn_lbl_map,
    data_map,
    al_head(user),
    tgt,
    nullptr,
    true,
    nullptr
  );
  const auto init = xa_air_m4b_compile_init_program(
    al_head(top),
    top_fn,
    xa_air_stream_irs(al_tail(user), sst)
  );
  return al_list(
    al_head(init),
    xa_air_stream_irs(al_tail(top), al_tail(init)),
    xa_append_fast(al_tail(user), al_tail(top)),
    al_head(top)
  );
}

// local
[[nodiscard]] AlVal xa_air_m4b_stage3_verified(auto funcs, auto fn_lbl_map, auto data_map, auto cmod, auto top_fn, auto sst) {
  const auto r = xa_air_m4b_stage3_verified_irs(funcs, fn_lbl_map, data_map, cmod, top_fn, sst);
  return al_cons(al_nth(int64_t{0}, r), al_nth(int64_t{1}, r));
}

/// A distinct native ELF entry prevents older compilers from silently accepting a verified build request.
// effects: (!jit !io !fs-ro !try)
[[nodiscard]] AlVal xa_compile_air_elf_verified(auto forms, auto caps_str, auto shk, auto prof, auto pure, auto o2, auto contracts, auto trace_fn, auto a64, auto dbg) {
  if (al_is_null(xa_cli_verify_ir_p())) {
    throw std::runtime_error(al_str("Missing --verify-ir for the verified ELF entry"));
  } else if (al_truthy(a64) && al_truthy(dbg)) {
    return xa_compile_air_a64_elf_dbg(
      forms,
      caps_str,
      shk,
      prof,
      pure,
      o2,
      contracts,
      trace_fn,
      dbg
    );
  } else if (al_truthy(a64)) {
    return xa_be_a64_build_elf_from_air_opts(
      forms,
      caps_str,
      shk,
      prof,
      pure,
      o2,
      contracts,
      trace_fn
    );
  } else if (al_truthy(dbg)) {
    return xa_compile_air_m4b_elf_dbg(
      forms,
      caps_str,
      shk,
      prof,
      pure,
      o2,
      contracts,
      trace_fn,
      dbg
    );
  } else {
    return xa_compile_air_m4b_elf_full_prof(
      forms,
      caps_str,
      shk,
      prof,
      pure,
      o2,
      contracts,
      trace_fn
    );
  }
}

/// Default-option M4b build (no profiling, contracts, or tracing).
// effects: (!jit !io !try)
[[nodiscard]] AlVal xa_compile_air_m4b_elf_full(auto forms, auto caps_str, auto shk, auto pure, auto o2) {
  return xa_compile_air_m4b_elf_full_prof(
    forms,
    caps_str,
    shk,
    nullptr,
    pure,
    o2,
    nullptr,
    nullptr
  );
}

/// Compile forms into a packed shaken M4b AIR-runtime ELF64 binary.
// effects: (!jit !io !try)
[[nodiscard]] AlVal xa_compile_air_m4b_elf_packed(auto forms) {
  return xa_compile_air_m4b_elf_full(forms, "all", true, true, nullptr);
}

/// Compile forms at `-O2` into a packed shaken M4b AIR-runtime ELF64 binary (the `alien -O2` build).
// effects: (!jit !io !try)
[[nodiscard]] AlVal xa_compile_air_m4b_elf_o2(auto forms) {
  return xa_compile_air_m4b_elf_full(forms, "all", true, true, true);
}

/// Compile forms into a packed shaken M4b AIR-runtime ELF64 binary with runtime `requires`/`ensures` checks enabled.
// effects: (!jit !io !try)
[[nodiscard]] AlVal xa_compile_air_m4b_elf_contracts(auto forms) {
  return xa_compile_air_m4b_elf_full_prof(
    forms,
    "all",
    true,
    nullptr,
    true,
    nullptr,
    true,
    nullptr
  );
}

/// `-O2` twin of `xa-compile-air-m4b-elf-contracts` (runtime contract checks on the `-O2` build).
// effects: (!jit !io !try)
[[nodiscard]] AlVal xa_compile_air_m4b_elf_contracts_o2(auto forms) {
  return xa_compile_air_m4b_elf_full_prof(forms, "all", true, nullptr, true, true, true, nullptr);
}

/// Compile the trusted `tools/xa_eval_ext.aln` evaluator into a packed M4b ELF64 binary with the host actor stash ops
/// (`__xa_recv_stash_take` / `__xa_recv_stash_put`) admitted; every other source keeps rejecting them.
// effects: (!jit !io !try)
[[nodiscard]] AlVal xa_compile_air_m4b_elf_eval(auto forms) {
  const auto tc_mode = [&]() -> AlVal {
    if (al_truthy(xa_cli_no_typecheck_p())) {
      return true;
    } else if (al_truthy(xa_cli_strict_types_p())) {
      return al_sym("strict");
    } else {
      return nullptr;
    }
  }();
  return xa_compile_air_m4b_cmod_elf(
    xa_air_prep_cmod_core(
      forms,
      "all",
      true,
      nullptr,
      true,
      nullptr,
      nullptr,
      nullptr,
      true,
      tc_mode,
      nullptr,
      true,
      nullptr
    ),
    nullptr
  );
}

/// Compile forms into a hex-encoded M4b AIR-runtime ELF64 binary (string <= 32 MiB, or chunk list > 32 MiB).
// effects: (!jit !io !try)
[[nodiscard]] AlVal xa_compile_air_m4b_elf(auto forms) {
  const auto packed = xa_compile_air_m4b_elf_packed(forms);
  return xa_chunks_to_hex_safe(al_tail(packed));
}

/// Portable `--compile-daemon` prefix hook (looked up by name by `rt_cli_run_comp_daemon`): M4b builds need
/// no prebuilt runtime prefix, so the cached per-daemon prefix is nil.
[[nodiscard]] AlVal xa_daemon_prefix() {
  return nullptr;
}

/// Portable `--compile-daemon` compile hook: build one packed, shaken M4b x86-64 ELF64 per request (the
/// prefix is unused).
// effects: (!jit !io !try)
[[nodiscard]] AlVal xa_daemon_compile(auto forms, [[maybe_unused]] auto _pfx) {
  return xa_compile_air_m4b_elf_packed(forms);
}

/// Resolve stub `(name . kind)` pairs against the final label table `tbl` into `(name kind start-va nil)`.
// local
[[nodiscard]] AlVal xa_m4b_img_stubs(auto pairs, auto tbl, auto acc) {
  if (al_is_null(pairs)) {
    return acc;
  } else {
    const auto nm = al_head(al_head(pairs));
    const auto va = xa_lbl_get_val(nm, tbl);
    return xa_m4b_img_stubs(
      al_tail(pairs),
      tbl,
      al_if(al_is_int(va), [&]() { return al_cons(al_list(nm, al_sym("stub"), va, nullptr), acc); }, [&]() { return acc; })
    );
  }
}

/// Resolve linked runtime routine names in `[4194496, code-end-va)` against `tbl` and the whole-runtime `fpre` table.
// local
[[nodiscard]] AlVal xa_m4b_img_rts(auto rnames, auto fpre, auto tbl, auto code_end_va, auto seen, auto acc) {
  if (al_is_null(rnames)) {
    return acc;
  } else {
    const auto nm = al_head(rnames);
    const auto va = xa_lbl_get_val(nm, tbl);
    if (al_is_int(va) && (va >= int64_t{4194496}) && (va < code_end_va) && (!(al_has(seen, nm)))) {
      return xa_m4b_img_rts(
        al_tail(rnames),
        fpre,
        tbl,
        code_end_va,
        al_put(seen, nm, true),
        al_cons(al_list(nm, al_sym("rt"), va, (!(al_is_null(xa_sb_get_val(nm, fpre))))), acc)
      );
    } else {
      return xa_m4b_img_rts(al_tail(rnames), fpre, tbl, code_end_va, seen, acc);
    }
  }
}

/// Resolve user AIR-L functions against `fn-lbl-map` and `tbl` into `(lbl 'user start-va air-name)`.
// local
[[nodiscard]] AlVal xa_m4b_img_users(auto lfuncs, auto fn_lbl_map, auto tbl, auto seen, auto acc) {
  if (al_is_null(lfuncs)) {
    return acc;
  } else {
    const auto nm = xa_air_fn_name(al_head(lfuncs));
    const auto ent = al_get(fn_lbl_map, nm);
    const auto lbl = al_if(al_is_pair(ent), [&]() { return al_head(ent); }, [&]() { return nullptr; });
    const auto va = al_if(al_is_str(lbl), [&]() { return xa_lbl_get_val(lbl, tbl); }, [&]() { return nullptr; });
    if (al_is_int(va) && (!(al_has(seen, lbl)))) {
      return xa_m4b_img_users(
        al_tail(lfuncs),
        fn_lbl_map,
        tbl,
        al_put(seen, lbl, true),
        al_cons(al_list(lbl, al_sym("user"), va, nm), acc)
      );
    } else {
      return xa_m4b_img_users(al_tail(lfuncs), fn_lbl_map, tbl, seen, acc);
    }
  }
}

/// Collect all top-level tiled items (stubs, runtime routines, user functions, `xa_init_program`) for `(rt-air-v1 ...)`.
// local
[[nodiscard]] AlVal xa_m4b_img_collect_items(auto tramp_ir, auto stub_ir, auto rt_kept_map, auto lfuncs, auto fn_lbl_map, auto fpre, auto tbl, auto code_end_va) {
  const auto s0 = xa_m4b_ir_top_labels(tramp_ir, al_sym("stub"), AlMap{}, nullptr);
  const auto s1 = xa_m4b_ir_top_labels(stub_ir, al_sym("stub"), al_head(s0), al_tail(s0));
  const auto s2 = al_if(al_is_int(xa_lbl_get_val("xa_init_program", tbl)), [&]() { return al_cons(al_cons("xa_init_program", al_sym("stub")), al_tail(s1)); }, [&]() { return al_tail(s1); });
  const auto seen1 = al_put(al_head(s1), "xa_init_program", true);
  const auto a0 = xa_m4b_img_stubs(s2, tbl, nullptr);
  const auto rnames = al_if(al_is_null(rt_kept_map), [&]() { return nullptr; }, [&]() { return al_map_keys(rt_kept_map); });
  const auto a1 = xa_m4b_img_rts(rnames, fpre, tbl, code_end_va, seen1, a0);
  return xa_m4b_img_users(lfuncs, fn_lbl_map, tbl, seen1, a1);
}

/// Compile `forms` to a verified production M4b x86-64 ELF at `elf-path` and write its matching `(rt-air-v1 ...)`
/// AIR-H/AIR-L/MIR verification dump to `dump-path` for offline `alien-ir-verify --image` verification.
// effects: (!fs-rw !jit !io !try)
[[nodiscard]] AlVal xa_dump_air_m4b_image_to(auto forms, auto elf_path, auto dump_path, auto o2) {
  const auto cmod0 = xa_xao_cmod_fp_contract(xa_air_prep_cmod_opts(forms, "all", true, nullptr, true, o2, nullptr, nullptr, true));
  const auto top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), int64_t{0});
  const auto fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
  const auto lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, al_list("module", true, nullptr));
  const auto hmod = [&]() -> AlVal {
    if (al_truthy(xa_air_err_p(lr))) {
      throw std::runtime_error(al_str(al_tail(lr)));
    } else {
      return al_tail(lr);
    }
  }();
  const auto mod_data = xa_air_mod_data(hmod);
  const auto data_map = xa_air_build_data_map_loop(mod_data, AlMap{});
  const auto lmod = xa_air_opt_compile_hmod(nullptr, hmod);
  const auto lfuncs = xa_air_mod_funcs(lmod);
  const auto fn_lbl_map = xa_air_reg_lifted_lams_loop(lfuncs, fn_lbl_map0, int64_t{0});
  const auto cmod0b = xa_air_preintern_data_loop(
    mod_data,
    xa_air_emit_lam_clos(lfuncs, fn_lbl_map, top_fn, cmod0)
  );
  [[maybe_unused]] const auto _verify = xa_air_m4b_verify_user(lmod);
  const auto bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod0b);
  const auto bclo_tbl = xa_air_rt_bclo_table();
  const auto index = xa_comp_tmpl_index(xa_air_m4b_tmpl_texts());
  const auto u_refs = xa_air_rt_shake_scan_mod_fns(lfuncs, nullptr);
  const auto q_roots = xa_air_m4b_mod_init_roots(lfuncs, mod_data);
  const auto raw = xa_air_m4b_select_rt_raw_prep(
    u_refs,
    cmod0b,
    nullptr,
    bclo_refs0,
    q_roots,
    bclo_tbl,
    index,
    nullptr,
    true
  );
  const auto cli_main_p = xa_air_m4b_main_export_p(cmod0b);
  const auto tramp_ir = xa_air_m4b_trampoline_ir_mask(xa_air_m4b_tramp_mask_from_kept(cli_main_p, al_nth(int64_t{4}, raw), u_refs, bclo_refs0));
  const auto stub_ir = xa_air_m4b_nonjit_stubs_ir(al_nth(int64_t{4}, raw));
  const auto sst1a = xa_stream_add_ir(tramp_ir, int64_t{4194304}, xa_stream_new(xa_elf_code_off(), nullptr));
  const auto sst1 = al_if(al_is_null(stub_ir), [&]() { return sst1a; }, [&]() { return xa_stream_add_ir(stub_ir, int64_t{4194304}, sst1a); });
  const auto rpr = xa_air_par_lower_compile_rt(
    al_nth(int64_t{1}, raw),
    "x86-64",
    al_nth(int64_t{2}, raw),
    bclo_tbl,
    al_nth(int64_t{0}, raw),
    al_nth(int64_t{3}, raw),
    nullptr,
    cmod0b,
    sst1,
    index
  );
  const auto sst2a = al_nth(int64_t{1}, rpr);
  const auto sst2 = al_list(
    al_head(sst2a),
    xa_m4b_apply_zero_stub_lbls(xa_air_rt_zero_stub_alts(), al_nth(int64_t{1}, sst2a)),
    al_nth(int64_t{2}, sst2a)
  );
  const auto bclo_refs = [&]() -> AlVal {
    if (al_is_pair(al_nth(int64_t{5}, raw))) {
      return xa_air_m4b_merge_bclos(
        bclo_refs0,
        xa_air_rt_bclo_refs_from_lists(
          al_nth(int64_t{2}, rpr),
          al_head(al_nth(int64_t{5}, raw))
        )
      );
    } else {
      return xa_air_m4b_merge_bclos(
        bclo_refs0,
        xa_air_rt_bclo_refs_from_fn_lists(
          al_nth(int64_t{2}, rpr),
          al_nth(int64_t{0}, raw),
          nullptr,
          bclo_tbl
        )
      );
    }
  }();
  const auto ipr3 = xa_air_m4b_stage3_verified_irs(
    lfuncs,
    fn_lbl_map,
    data_map,
    al_nth(int64_t{0}, rpr),
    top_fn,
    sst2
  );
  const auto modf = al_nth(int64_t{0}, ipr3);
  const auto sstf = al_nth(int64_t{1}, ipr3);
  const auto user_irs = al_nth(int64_t{2}, ipr3);
  const auto pre_init = al_nth(int64_t{3}, ipr3);
  const auto init_quos = al_reverse(xa_cmod_xcmquos(pre_init));
  const auto init_args = al_list(
    xa_cmod_xcmid(pre_init),
    top_fn,
    (!al_is_null(xa_cmod_xcmtops(pre_init))),
    al_reverse(xa_cmod_xcmsymord(pre_init)),
    al_reverse(xa_cmod_xcmbigord(pre_init)),
    al_if(al_is_null(init_quos), [&]() { return nullptr; }, [&]() { return al_reverse(xa_cmod_xcmstrord(pre_init)); }),
    init_quos
  );
  const auto jtbl_m = xa_m4b_jtbls_to_map(
    xa_dump_air_mir_extract_jtbls(xa_cmod_xcmdata(modf), nullptr, nullptr, AlMap{}, nullptr),
    AlMap{}
  );
  const auto bclo_refs_f = xa_air_m4b_merge_bclos(bclo_refs, xa_air_rt_collect_bclo_refs(nullptr, modf));
  const auto udata = xa_build_user_data_pooled(modf);
  const auto rtdata = xa_air_m4b_rt_data_for_live(bclo_refs_f, nullptr, nullptr, sstf, udata);
  const auto bsssize = int64_t{0};
  const auto parts = xa_stream_finish_elf_parts(sstf, rtdata, udata, bsssize, nullptr);
  const auto elf_bytes = xa_chunks_to_bytes(al_tail(al_at_c<0>(parts)));
  [[maybe_unused]] const auto _welf = xa_obj_write_file(elf_path, elf_bytes);
  const auto tbl3 = al_at_c<1>(parts);
  const auto fpre = xa_be_x64_fpx_user_table();
  const auto raw_items = xa_m4b_img_collect_items(
    tramp_ir,
    stub_ir,
    al_nth(int64_t{4}, raw),
    lfuncs,
    fn_lbl_map,
    fpre,
    tbl3,
    al_fx_add(int64_t{4194304}, al_at_c<2>(parts))
  );
  const auto core_roots = xa_air_rt_compact_core_roots();
  const auto err_roots = xa_air_m4b_tmpl_err_roots(core_roots, nullptr);
  const auto ctx = std::vector<AlVal>{
    al_sym("rt-air-ctx"),
    elf_bytes,
    tbl3,
    al_at_c<2>(parts),
    al_at_c<3>(parts),
    al_at_c<4>(parts),
    al_at_c<5>(parts),
    bclo_refs_f,
    nullptr,
    rtdata,
    udata,
    bsssize,
    raw_items,
    core_roots,
    err_roots,
    nullptr,
    al_nth(int64_t{2}, sstf),
    user_irs,
    init_args,
  };
  const auto smir = xa_m4b_fmt_user_mir_irs(
    user_irs,
    lfuncs,
    fn_lbl_map,
    jtbl_m,
    xa_cmod_xcmdata(modf),
    al_cons("(\n", nullptr)
  );
  const auto dump = xa_cat5(
    xa_cat5(
      "(",
      xa_be_x64_mir_dump_root(),
      (al_truthy(o2) ? " \"air-m4b-o2\"" : " \"air-m4b\""),
      "\n",
      xa_air_print_mod(hmod)
    ),
    "\n",
    xa_air_print_mod(lmod),
    "\n",
    xa_cat3(smir, xa_be_x64_mir_dump_rt_air(ctx), ")\n")
  );
  (void)(al_write_file(dump_path, dump));
  return "OK";
}

