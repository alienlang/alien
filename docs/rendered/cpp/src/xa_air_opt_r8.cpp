// [Alien pure view (cpp) | 213 fns, 0 structs | 0 effectful]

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
[[noreturn]] inline AlVal al_big_int(const char* s) { throw std::overflow_error(std::string("Alien integer literal ") + s + " exceeds the C++20 view's 64-bit range"); }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {
  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;
  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;
}

[[nodiscard]] AlVal xa_air_r1_yh_scan(auto es, int64_t b, auto def_m, auto ovf_m, auto idom, int64_t nb, int64_t d, int64_t best);
[[nodiscard]] AlVal xa_air_opt_lv_lin_mul_op(auto iop, auto as, auto qv, auto cx, int64_t d);
[[nodiscard]] AlVal xa_air_opt_lv_match_sdiv_mulh(auto sh, auto x, auto cx);
[[nodiscard]] AlVal xa_air_opt_lv_match_sdiv_p2(auto as, int64_t k, auto cx);
[[nodiscard]] AlVal xa_air_opt_lv_sdiv_p2_adj(auto adj, auto x, int64_t k, auto fx, auto pb, auto cx);
[[nodiscard]] AlVal xa_air_opt_lv_match_fdiv_pair(auto qt, auto adj, auto cx);
[[nodiscard]] AlVal xa_air_opt_lv_match_fmod_pair(auto rem, auto adj, auto cx);
[[nodiscard]] AlVal xa_r8ml_count_term_preds(auto xs, auto pc_m);
[[nodiscard]] AlVal xa_r8ml_insts_use_p(std::vector<AlVal> insts, int64_t i, int64_t n, auto vn);
[[nodiscard]] AlVal xa_r8ml_scan_copy_body(std::vector<AlVal> insts, int64_t i, int64_t n, auto iv, auto mty, auto ldef, auto ld_info, auto st_info);
[[nodiscard]] AlVal xa_r8ml_scan_zero_body(std::vector<AlVal> insts, int64_t i, int64_t n, auto iv, auto mty, auto ldef, auto st_info);
[[nodiscard]] AlVal xa_r8ml_const_entry_in_args(auto xs, auto hq_nm, auto found);
[[nodiscard]] AlVal xa_r8ml_subst_ex_ref(auto ex_ref, auto jv, auto n_op);
[[nodiscard]] AlVal xa_r8ml_has_zero_entry_p(std::vector<AlVal> blocks, int64_t i, int64_t n, auto skip_nm, auto hq_nm);
[[nodiscard]] AlVal xa_r8ml_args_has_zero_ref_p(auto xs, auto hq_nm);
[[nodiscard]] AlVal xa_r8ml_mark_done(std::vector<AlVal> blocks, int64_t idx);
[[nodiscard]] AlVal xa_r8ml_scz_scan(auto fn, std::vector<AlVal> blocks, int64_t i, int64_t nb, auto bidx);
[[nodiscard]] AlVal xa_r8ml_scz_ok_p(auto al, auto vi, auto cz);
[[nodiscard]] AlVal xa_r8ml_scz_zspan(std::vector<AlVal> zis, int64_t i, int64_t n, auto dst, int64_t mn, int64_t mx);
[[nodiscard]] AlVal xa_r8ml_scz_apply(auto fn, std::vector<AlVal> blocks, int64_t al_i, int64_t vi_i, int64_t cz_i);
[[nodiscard]] AlVal xa_r8ml_scz_merge_vi(std::vector<AlVal> vis, int64_t i, int64_t nv2, std::vector<AlVal> zis, int64_t j, int64_t nz, auto ld_h, auto st_h, auto rmap, auto vt, auto taken, auto acc);
[[nodiscard]] AlVal xa_r8ml_blk_defs_dead_p(std::vector<AlVal> insts, int64_t i, int64_t n, std::vector<AlVal> blocks, int64_t nb, auto skip);
[[nodiscard]] AlVal xa_r8cp_subst_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto sm, auto acc);
[[nodiscard]] AlVal xa_r8se_uses_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto vn, int64_t c);
[[nodiscard]] AlVal xa_r8se_rw_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto sm, auto acc);
[[nodiscard]] AlVal xa_r8se_splice_all(auto ubs, std::vector<AlVal> blocks, auto i0, auto i1, auto sn, auto an, int64_t tag, auto vt, auto taken);
[[nodiscard]] AlVal xa_r8ic_prune(auto xs, auto drop_m, int64_t oid, auto acc);
[[nodiscard]] AlVal xa_air_rt_s_find_bar(auto s, int64_t i, int64_t n);
[[nodiscard]] AlVal xa_air_rt_s_sum_inb_scan(auto atoms, auto a, auto b, auto n, auto w, auto fs);
[[nodiscard]] AlVal xa_air_rt_s_sum3_stmt(auto s, auto a, auto b, auto c, auto bnd, auto st);
[[nodiscard]] AlVal xa_air_rt_s_ztw_any(auto xs, auto entry_fs);

/// Seed `s61-m` with every `i64` param whose `(range lo hi)` fact lies inside signed 61-bit `[-2^60, 2^60-1]`.
// local
[[nodiscard]] AlVal xa_air_r22_seed_s61_ps(auto ps, auto m) {
  if (al_is_null(ps)) {
    return m;
  } else {
    const auto p = al_head(ps);
    const auto nm = xa_air_v_param_name(p);
    const auto ty = al_str(xa_air_v_param_type(p));
    const auto rg = xa_air_r18rf_range_fact(xa_air_v_param_facts(p));
    return xa_air_r22_seed_s61_ps(
      al_tail(ps),
      [&]() -> AlVal {
        if (al_equal(ty, "i64") &&
          al_is_pair(rg) &&
          (al_head(rg) >= int64_t{-1152921504606846976LL}) &&
          (al_tail(rg) <= int64_t{1152921504606846975LL})) {
          return al_put(m, nm, true);
        } else {
          return m;
        }
      }()
    );
  }
}

/// Scan instructions of one block to mark every `i64` value guaranteed in `[-2^60, 2^60-1]` (`l.sar >= 3`, `l.sext`/`l.zext i32`).
// local
[[nodiscard]] AlVal xa_air_r22_s61_iv(std::vector<AlVal> iv, int64_t i, int64_t n, auto vt, auto m) {
  if (i >= n) {
    return m;
  } else {
    const auto ins = al_vec_ref(iv, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto as = xa_air_inst_args(ins);
    const auto ds = xa_air_inst_dsts(ins);
    const auto ok = al_and(
      al_is_pair(ds),
      [&]() -> AlVal {
        return al_and(
          al_is_null(al_tail(ds)),
          [&]() -> AlVal {
            return al_and(
              al_equal(al_str(xa_air_v_param_type(al_head(ds))), "i64"),
              [&]() -> AlVal {
                return al_and(
                  (xa_list_len(as) == int64_t{2}),
                  [&]() -> AlVal {
                    return al_or(
                      al_and(
                        al_equal(op, "l.sar"),
                        [&]() -> AlVal {
                          return al_and(
                            al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("imm-i")),
                            [&]() -> AlVal {
                              return al_and(
                                xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{1}, as))),
                                [&]() -> AlVal {
                                  return ((xa_air_v_op_arg1(al_nth(int64_t{1}, as)) >= int64_t{3}) &&
                                    (xa_air_v_op_arg1(al_nth(int64_t{1}, as)) <= int64_t{63}));
                                }
                              );
                            }
                          );
                        }
                      ),
                      [&]() -> AlVal {
                        return ((al_equal(op, "l.sext") || al_equal(op, "l.zext")) &&
                          al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("imm-type")) &&
                          al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, as))), "i64") &&
                          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("var")) &&
                          al_equal(al_str(xa_air_v_op_type(al_nth(int64_t{1}, as), vt)), "i32"));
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
    return xa_air_r22_s61_iv(
      iv,
      al_fx_add(i, int64_t{1}),
      n,
      vt,
      al_if(al_truthy(ok), [&]() { return al_put(m, xa_air_v_dst_name(al_head(ds)), true); }, [&]() { return m; })
    );
  }
}

/// Scan all blocks to collect initial `s61-m` and all block names targeted by any instruction-level `blk-ref`.
// local
[[nodiscard]] AlVal xa_air_r22_s61_blks(std::vector<AlVal> blks, int64_t b, int64_t nb, auto vt, auto m) {
  if (b >= nb) {
    return m;
  } else {
    const auto blk = al_vec_ref(blks, b);
    const auto iv = xa_air_blk_insts(blk);
    const auto m1 = xa_air_r22_seed_s61_ps(xa_air_blk_params(blk), m);
    return xa_air_r22_s61_blks(
      blks,
      al_fx_add(b, int64_t{1}),
      nb,
      vt,
      xa_air_r22_s61_iv(iv, int64_t{0}, al_len(iv), vt, m1)
    );
  }
}

/// Collect instruction-level `blk-ref` targets across `ops`.
// local
[[nodiscard]] AlVal xa_air_r22_iref_ops(auto ops, auto m) {
  if (al_is_null(ops)) {
    return m;
  } else if (al_eq(xa_air_v_op_tag(al_head(ops)), al_sym("blk-ref"))) {
    return xa_air_r22_iref_ops(
      al_tail(ops),
      al_put(m, al_str(xa_air_v_op_arg1(al_head(ops))), true)
    );
  } else {
    return xa_air_r22_iref_ops(al_tail(ops), m);
  }
}

/// Collect instruction-level `blk-ref` targets across one block's instructions.
// local
[[nodiscard]] AlVal xa_air_r22_iref_iv(std::vector<AlVal> iv, int64_t i, int64_t n, auto m) {
  if (i >= n) {
    return m;
  } else {
    return xa_air_r22_iref_iv(
      iv,
      al_fx_add(i, int64_t{1}),
      n,
      xa_air_r22_iref_ops(xa_air_inst_args(al_vec_ref(iv, i)), m)
    );
  }
}

/// Collect instruction-level `blk-ref` targets across all blocks.
// local
[[nodiscard]] AlVal xa_air_r22_iref_blks(std::vector<AlVal> blks, int64_t b, int64_t nb, auto m) {
  if (b >= nb) {
    return m;
  } else {
    const auto iv = xa_air_blk_insts(al_vec_ref(blks, b));
    return xa_air_r22_iref_blks(
      blks,
      al_fx_add(b, int64_t{1}),
      nb,
      xa_air_r22_iref_iv(iv, int64_t{0}, al_len(iv), m)
    );
  }
}

/// Check whether every incoming terminator edge to `(bnm, pidx)` passes a value in `s61-m` (or fixnum imm or self `pnm`).
/// Returns `(cons ok-p non-self-p)`.
// local
[[nodiscard]] AlVal xa_air_r22_in_ops(auto ops, std::string bnm, int64_t pidx, std::string pnm, auto s61_m, auto ok, auto nself) {
  if ((!al_truthy(ok)) || al_is_null(ops)) {
    return al_cons(ok, nself);
  } else {
    const auto a = al_head(ops);
    if (al_eq(xa_air_v_op_tag(a), al_sym("blk-ref")) && al_equal(al_str(xa_air_v_op_arg1(a)), bnm)) {
      const auto ea = xa_air_v_op_arg2(a);
      if (xa_list_len(ea) <= pidx) {
        return al_cons(nullptr, nullptr);
      } else {
        const auto v = al_nth(pidx, ea);
        const auto tg = xa_air_v_op_tag(v);
        if (al_eq(tg, al_sym("var")) && al_equal(xa_air_v_op_arg1(v), pnm)) {
          return xa_air_r22_in_ops(al_tail(ops), bnm, pidx, pnm, s61_m, ok, nself);
        } else if (al_eq(tg, al_sym("var")) && al_has(s61_m, xa_air_v_op_arg1(v))) {
          return xa_air_r22_in_ops(al_tail(ops), bnm, pidx, pnm, s61_m, ok, true);
        } else if (al_eq(tg, al_sym("imm-i")) && al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(v)))) {
          return xa_air_r22_in_ops(al_tail(ops), bnm, pidx, pnm, s61_m, ok, true);
        } else {
          return al_cons(nullptr, nullptr);
        }
      }
    } else if (al_eq(xa_air_v_op_tag(a), al_sym("sw-arm"))) {
      return xa_air_r22_in_ops(
        al_cons(al_nth(int64_t{2}, a), al_tail(ops)),
        bnm,
        pidx,
        pnm,
        s61_m,
        ok,
        nself
      );
    } else {
      return xa_air_r22_in_ops(al_tail(ops), bnm, pidx, pnm, s61_m, ok, nself);
    }
  }
}

/// Walk all blocks' terminators checking incoming args for param `(bnm, pidx, pnm)`.
// local
[[nodiscard]] bool xa_air_r22_param_s61_p(std::vector<AlVal> blks, int64_t b, int64_t nb, std::string bnm, int64_t pidx, std::string pnm, auto s61_m, auto nself) {
  if (b >= nb) {
    return al_truthy(nself);
  } else {
    const auto tm = xa_air_blk_term(al_vec_ref(blks, b));
    const auto r = al_if(al_is_null(tm), [&]() { return al_cons(true, nself); }, [&]() { return xa_air_r22_in_ops(xa_air_term_args(tm), bnm, pidx, pnm, s61_m, true, nself); });
    if (!al_truthy(al_head(r))) {
      return false;
    } else {
      return xa_air_r22_param_s61_p(
        blks,
        al_fx_add(b, int64_t{1}),
        nb,
        bnm,
        pidx,
        pnm,
        s61_m,
        al_tail(r)
      );
    }
  }
}

/// Promote block params of `blk` whose every incoming edge is already in `s61-m`.
// local
[[nodiscard]] AlVal xa_air_r22_s61_blk_ps(auto ps, int64_t pidx, std::string bnm, std::vector<AlVal> blks, int64_t nb, auto s61_m) {
  if (al_is_null(ps)) {
    return s61_m;
  } else {
    const auto p = al_head(ps);
    const auto nm = xa_air_v_param_name(p);
    const auto ty = al_str(xa_air_v_param_type(p));
    return xa_air_r22_s61_blk_ps(
      al_tail(ps),
      al_fx_add(pidx, int64_t{1}),
      bnm,
      blks,
      nb,
      [&]() -> AlVal {
        if (al_equal(ty, "i64") &&
          (!(al_has(s61_m, nm))) &&
          xa_air_r22_param_s61_p(blks, int64_t{0}, nb, bnm, pidx, nm, s61_m, nullptr)) {
          return al_put(s61_m, nm, true);
        } else {
          return s61_m;
        }
      }()
    );
  }
}

/// Promote `s61-m` across all non-handler blocks without instruction-level `blk-ref`s.
// local
[[nodiscard]] AlVal xa_air_r22_s61_params(std::vector<AlVal> blks, int64_t b, int64_t nb, auto iref_m, auto s61_m) {
  if (b >= nb) {
    return s61_m;
  } else {
    const auto blk = al_vec_ref(blks, b);
    const auto bnm = al_str(xa_air_blk_name(blk));
    const auto s1 = [&]() -> AlVal {
      if ((b == int64_t{0}) ||
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")) ||
        al_has(iref_m, bnm)) {
        return s61_m;
      } else {
        return xa_air_r22_s61_blk_ps(xa_air_blk_params(blk), int64_t{0}, bnm, blks, nb, s61_m);
      }
    }();
    return xa_air_r22_s61_params(blks, al_fx_add(b, int64_t{1}), nb, iref_m, s1);
  }
}

/// True when `T` is a scalar memory type supported by alias-free `l.store -> l.load` forwarding / self-store DSE.
// local
[[nodiscard]] bool xa_air_r22_mty_p(std::string ty) {
  return (al_equal(ty, "i8") ||
    al_equal(ty, "i16") ||
    al_equal(ty, "i32") ||
    al_equal(ty, "i64") ||
    al_equal(ty, "f64") ||
    al_equal(ty, "val"));
}

/// Derive sole-predecessor edge state `(list eq-m ne-m nn-m ld-m st-m)` for block `b` from `out-m`.
/// Inherits `eq-m`/`ne-m`/`nn-m` from `idom[b]`; inherits `ld-m`/`st-m` ONLY along a sole non-handler pred edge.
// local
[[nodiscard]] AlVal xa_air_r22_edge_st(int64_t b, std::vector<AlVal> blks, auto bi, auto preds_m, auto def_m, auto vt, auto iref_m, auto out_m, auto idom) {
  const auto idb = al_get(idom, b);
  const auto id_st = al_if(((b > int64_t{0}) && (!al_is_null(idb)) && al_has(out_m, idb)), [&]() { return al_get(out_m, idb); }, [&]() { return nullptr; });
  const auto eq0 = al_if(al_is_null(id_st), [&]() { return AlMap{}; }, [&]() { return al_nth(int64_t{0}, id_st); });
  const auto ne0 = al_if(al_is_null(id_st), [&]() { return AlMap{}; }, [&]() { return al_nth(int64_t{1}, id_st); });
  const auto nn0 = al_if(al_is_null(id_st), [&]() { return AlMap{}; }, [&]() { return al_nth(int64_t{2}, id_st); });
  const auto ps = al_get(preds_m, b);
  const auto bblk = al_if((b > int64_t{0}), [&]() { return al_vec_ref(blks, b); }, [&]() { return nullptr; });
  const auto bnm = al_if(al_is_null(bblk), [&]() { return ""; }, [&]() { return al_str(xa_air_blk_name(bblk)); });
  const auto sole_p = ((b > int64_t{0}) &&
    al_is_pair(ps) &&
    al_is_null(al_tail(ps)) &&
    (!(al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(bblk), "handler")))) &&
    (!(al_has(iref_m, bnm))));
  const auto p_st = al_if((al_truthy(sole_p) && al_has(out_m, al_head(ps))), [&]() { return al_get(out_m, al_head(ps)); }, [&]() { return nullptr; });
  const auto ld0 = al_if(al_is_null(p_st), [&]() { return AlMap{}; }, [&]() { return al_nth(int64_t{3}, p_st); });
  const auto st0 = al_if(al_is_null(p_st), [&]() { return AlMap{}; }, [&]() { return al_nth(int64_t{4}, p_st); });
  if (!al_truthy(sole_p)) {
    return al_list(eq0, ne0, nn0, ld0, st0);
  } else {
    const auto p = al_head(ps);
    const auto pblk = al_vec_ref(blks, p);
    const auto tm = xa_air_blk_term(pblk);
    const auto tas = al_if(al_is_null(tm), [&]() { return nullptr; }, [&]() { return xa_air_term_args(tm); });
    if (!((!al_is_null(tm)) &&
      al_equal(al_str(xa_air_term_op(tm)), "br") &&
      (xa_list_len(tas) == int64_t{3}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, tas)), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, tas)), al_sym("blk-ref")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, tas)), al_sym("blk-ref")))) {
      return al_list(eq0, ne0, nn0, ld0, st0);
    } else {
      const auto tb = al_get(bi, al_str(xa_air_v_op_arg1(al_nth(int64_t{1}, tas))));
      const auto fb = al_get(bi, al_str(xa_air_v_op_arg1(al_nth(int64_t{2}, tas))));
      if (al_is_null(tb) || al_is_null(fb) || (tb == fb) || ((!(b == tb)) && (!(b == fb)))) {
        return al_list(eq0, ne0, nn0, ld0, st0);
      } else {
        const auto is_t = (b == tb);
        const auto ci = al_get(def_m, xa_air_v_op_arg1(al_nth(int64_t{0}, tas)));
        const auto cop = al_if(al_is_null(ci), [&]() { return ""; }, [&]() { return al_str(xa_air_inst_op(ci)); });
        const auto cas = al_if(al_is_null(ci), [&]() { return nullptr; }, [&]() { return xa_air_inst_args(ci); });
        if (!((xa_list_len(cas) == int64_t{2}) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, cas)), al_sym("var")) &&
          al_equal(al_str(xa_air_v_op_type(al_nth(int64_t{0}, cas), vt)), "i64") &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, cas)), al_sym("imm-i")) &&
          al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{1}, cas)))))) {
          return al_list(eq0, ne0, nn0, ld0, st0);
        } else {
          const auto x = xa_air_v_op_arg1(al_nth(int64_t{0}, cas));
          const auto k = xa_air_v_op_arg1(al_nth(int64_t{1}, cas));
          const auto eq1 = [&]() -> AlVal {
            if ((al_equal(cop, "l.eq") && al_truthy(is_t)) ||
              (al_equal(cop, "l.ne") && (!al_truthy(is_t)))) {
              return al_put(eq0, x, k);
            } else {
              return eq0;
            }
          }();
          const auto ne_old = al_get(ne0, x);
          const auto ne1 = [&]() -> AlVal {
            if (((al_equal(cop, "l.eq") && (!al_truthy(is_t))) ||
                (al_equal(cop, "l.ne") && al_truthy(is_t))) &&
              (!(al_truthy(xa_air_r17sp_mem_i(ne_old, k)))) &&
              (xa_list_len(ne_old) < int64_t{8})) {
              return al_put(ne0, x, al_cons(k, ne_old));
            } else {
              return ne0;
            }
          }();
          const auto nn1 = [&]() -> AlVal {
            if ((al_equal(cop, "l.lt") && (!al_truthy(is_t)) && (k >= int64_t{0})) ||
              (al_equal(cop, "l.ge") && al_truthy(is_t) && (k >= int64_t{0})) ||
              (al_equal(cop, "l.le") && (!al_truthy(is_t)) && (k >= int64_t{-1})) ||
              (al_equal(cop, "l.gt") && al_truthy(is_t) && (k >= int64_t{-1})) ||
              (al_equal(cop, "l.ult") && al_truthy(is_t) && (k > int64_t{0})) ||
              (al_equal(cop, "l.ule") && al_truthy(is_t) && (k >= int64_t{0}))) {
              return al_put(nn0, x, true);
            } else {
              return nn0;
            }
          }();
          return al_list(eq1, ne1, nn1, ld0, st0);
        }
      }
    }
  }
}

/// Rewrite one block's instructions for R22-A (eq/ne folding, sub-zero fold, 61-bit sar-shl unbox, self-store DSE & fwd).
// local
[[nodiscard]] AlVal xa_air_r22_fold_iv(std::vector<AlVal> iv, int64_t i, int64_t n, auto vt, auto def_m, auto href_m, auto s61_m, auto eq_m, auto ne_m, auto nn_m, auto ld_m, auto st_m, auto sub_m, auto acc, auto chg) {
  if (i >= n) {
    return al_list(
      al_if(al_truthy(chg), [&]() { return xa_air_list_to_vec(al_reverse(acc)); }, [&]() { return iv; }),
      def_m,
      ld_m,
      st_m,
      sub_m,
      chg
    );
  } else {
    const auto ins = al_vec_ref(iv, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto as = xa_air_inst_args(ins);
    const auto ds = xa_air_inst_dsts(ins);
    const auto plain = (al_is_null(xa_air_inst_attrs(ins)) && al_is_null(xa_air_inst_facts(ins)));
    const auto one_d = al_and(plain, [&]() -> AlVal { return (al_is_pair(ds) && al_is_null(al_tail(ds))); });
    const auto dnm = al_if(al_truthy(one_d), [&]() { return xa_air_v_dst_name(al_head(ds)); }, [&]() { return ""; });
    const auto dty = al_if(al_truthy(one_d), [&]() { return al_str(xa_air_v_param_type(al_head(ds))); }, [&]() { return ""; });
    if (al_truthy(plain) &&
      al_equal(op, "l.store") &&
      (xa_list_len(as) == int64_t{4}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("imm-type")) &&
      xa_air_r22_mty_p(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, as)))) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, as)), al_sym("imm-i")) &&
      al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{2}, as)))) &&
      (xa_air_v_op_arg1(al_nth(int64_t{2}, as)) >= int64_t{0})) {
      const auto ty = al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, as)));
      const auto b = xa_air_v_op_arg1(al_nth(int64_t{1}, as));
      const auto off = xa_air_v_op_arg1(al_nth(int64_t{2}, as));
      const auto vop = xa_air_opt_subst_resolve(al_nth(int64_t{3}, as), sub_m, int64_t{0});
      const auto key = al_cat(ty, "|", b, "|", al_str(off));
      const auto vnm = al_if(al_eq(xa_air_v_op_tag(vop), al_sym("var")), [&]() { return xa_air_v_op_arg1(vop); }, [&]() { return ""; });
      const auto v_ok = ((!(al_equal(vnm, ""))) && al_equal(al_str(xa_air_v_op_type(vop, vt)), ty));
      if (al_truthy(v_ok) && al_equal(al_get(ld_m, vnm), key)) {
        return xa_air_r22_fold_iv(
          iv,
          al_fx_add(i, int64_t{1}),
          n,
          vt,
          def_m,
          href_m,
          s61_m,
          eq_m,
          ne_m,
          nn_m,
          ld_m,
          st_m,
          sub_m,
          acc,
          true
        );
      } else {
        const auto st1 = al_if(al_truthy(v_ok), [&]() { return al_put(AlMap{}, key, al_cons(vop, ty)); }, [&]() { return AlMap{}; });
        return xa_air_r22_fold_iv(
          iv,
          al_fx_add(i, int64_t{1}),
          n,
          vt,
          def_m,
          href_m,
          s61_m,
          eq_m,
          ne_m,
          nn_m,
          AlMap{},
          st1,
          sub_m,
          al_cons(ins, acc),
          chg
        );
      }
    } else if (al_truthy(one_d) &&
      al_equal(op, "l.load") &&
      (xa_list_len(as) == int64_t{3}) &&
      xa_air_r22_mty_p(dty) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("imm-type")) &&
      al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, as))), dty) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, as)), al_sym("imm-i")) &&
      al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{2}, as)))) &&
      (xa_air_v_op_arg1(al_nth(int64_t{2}, as)) >= int64_t{0})) {
      const auto key = al_cat(dty, "|", xa_air_v_op_arg1(al_nth(int64_t{1}, as)), "|", al_str(xa_air_v_op_arg1(al_nth(int64_t{2}, as))));
      const auto hit = al_get(st_m, key);
      if (al_is_pair(hit) && al_equal(al_tail(hit), dty) && (!(al_has(href_m, dnm)))) {
        return xa_air_r22_fold_iv(
          iv,
          al_fx_add(i, int64_t{1}),
          n,
          vt,
          def_m,
          href_m,
          s61_m,
          eq_m,
          ne_m,
          nn_m,
          ld_m,
          st_m,
          al_put(sub_m, dnm, al_head(hit)),
          acc,
          true
        );
      } else {
        return xa_air_r22_fold_iv(
          iv,
          al_fx_add(i, int64_t{1}),
          n,
          vt,
          def_m,
          href_m,
          s61_m,
          eq_m,
          ne_m,
          nn_m,
          al_put(ld_m, dnm, key),
          al_put(st_m, key, al_cons(al_list(al_sym("var"), dnm), dty)),
          sub_m,
          al_cons(ins, acc),
          chg
        );
      }
    } else if (al_truthy(one_d) &&
      (al_equal(op, "l.eq") || al_equal(op, "l.ne")) &&
      al_equal(dty, "b1") &&
      (xa_list_len(as) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("var")) &&
      al_equal(al_str(xa_air_v_op_type(al_nth(int64_t{0}, as), vt)), "i64") &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("imm-i")) &&
      al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{1}, as))))) {
      const auto x0 = xa_air_v_op_arg1(al_nth(int64_t{0}, as));
      const auto k0 = xa_air_v_op_arg1(al_nth(int64_t{1}, as));
      const auto xi = al_if((k0 == int64_t{0}), [&]() { return al_get(def_m, x0); }, [&]() { return nullptr; });
      const auto xop = al_if(al_is_null(xi), [&]() { return ""; }, [&]() { return al_str(xa_air_inst_op(xi)); });
      const auto xas = al_if(al_is_null(xi), [&]() { return nullptr; }, [&]() { return xa_air_inst_args(xi); });
      const auto sub_ok = al_and(
        al_equal(xop, "l.sub"),
        [&]() -> AlVal {
          return al_and(
            al_is_null(xa_air_inst_attrs(xi)),
            [&]() -> AlVal {
              return al_and(
                al_is_null(xa_air_inst_facts(xi)),
                [&]() -> AlVal {
                  return al_and(
                    (xa_list_len(xas) == int64_t{2}),
                    [&]() -> AlVal {
                      return al_and(
                        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, xas)), al_sym("var")),
                        [&]() -> AlVal {
                          return al_and(
                            al_equal(al_str(xa_air_v_op_type(al_nth(int64_t{0}, xas), vt)), "i64"),
                            [&]() -> AlVal {
                              return al_and(
                                al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, xas)), al_sym("imm-i")),
                                [&]() -> AlVal {
                                  return xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{1}, xas)));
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
      const auto x = al_if(al_truthy(sub_ok), [&]() { return xa_air_v_op_arg1(al_nth(int64_t{0}, xas)); }, [&]() { return x0; });
      const auto k = al_if(al_truthy(sub_ok), [&]() { return xa_air_v_op_arg1(al_nth(int64_t{1}, xas)); }, [&]() { return k0; });
      const auto is_eq = al_equal(op, "l.eq");
      const auto fold_v = [&]() -> AlVal {
        if ((al_has(eq_m, x) && (al_get(eq_m, x) == k)) ||
          (al_truthy(sub_ok) && al_has(eq_m, x0) && (al_get(eq_m, x0) == int64_t{0}))) {
          if (al_truthy(is_eq)) {
            return al_sym("b1-t");
          } else {
            return al_sym("b1-f");
          }
        } else if (al_has(eq_m, x) ||
          al_truthy(xa_air_r17sp_mem_i(al_get(ne_m, x), k)) ||
          (al_truthy(sub_ok) &&
            (al_has(eq_m, x0) || al_truthy(xa_air_r17sp_mem_i(al_get(ne_m, x0), int64_t{0}))))) {
          if (al_truthy(is_eq)) {
            return al_sym("b1-f");
          } else {
            return al_sym("b1-t");
          }
        } else {
          return nullptr;
        }
      }();
      if (!al_is_null(fold_v)) {
        const auto ni = xa_air_mk_inst(
          ds,
          "l.eq",
          al_if(al_eq(fold_v, al_sym("b1-t")), [&]() { return sexp(sexp(al_sym("imm-i"), int64_t{0}), sexp(al_sym("imm-i"), int64_t{0})); }, [&]() { return sexp(sexp(al_sym("imm-i"), int64_t{0}), sexp(al_sym("imm-i"), int64_t{1})); }),
          nullptr,
          xa_air_inst_src(ins),
          nullptr
        );
        return xa_air_r22_fold_iv(
          iv,
          al_fx_add(i, int64_t{1}),
          n,
          vt,
          al_put(def_m, dnm, ni),
          href_m,
          s61_m,
          eq_m,
          ne_m,
          nn_m,
          ld_m,
          st_m,
          sub_m,
          al_cons(ni, acc),
          true
        );
      } else if (al_truthy(sub_ok)) {
        const auto ni = xa_air_mk_inst(
          ds,
          op,
          al_list(al_nth(int64_t{0}, xas), al_nth(int64_t{1}, xas)),
          nullptr,
          xa_air_inst_src(ins),
          nullptr
        );
        return xa_air_r22_fold_iv(
          iv,
          al_fx_add(i, int64_t{1}),
          n,
          vt,
          al_put(def_m, dnm, ni),
          href_m,
          s61_m,
          eq_m,
          ne_m,
          nn_m,
          ld_m,
          st_m,
          sub_m,
          al_cons(ni, acc),
          true
        );
      } else {
        return xa_air_r22_fold_iv(
          iv,
          al_fx_add(i, int64_t{1}),
          n,
          vt,
          def_m,
          href_m,
          s61_m,
          eq_m,
          ne_m,
          nn_m,
          ld_m,
          st_m,
          sub_m,
          al_cons(ins, acc),
          chg
        );
      }
    } else if (al_truthy(one_d) &&
      al_equal(op, "l.sar") &&
      al_equal(dty, "i64") &&
      (xa_list_len(as) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("imm-i")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, as)), int64_t{3})) {
      const auto xi = al_get(def_m, xa_air_v_op_arg1(al_nth(int64_t{0}, as)));
      const auto xop = al_if(al_is_null(xi), [&]() { return ""; }, [&]() { return al_str(xa_air_inst_op(xi)); });
      const auto xas = al_if(al_is_null(xi), [&]() { return nullptr; }, [&]() { return xa_air_inst_args(xi); });
      const auto ni = [&]() -> AlVal {
        if ((al_equal(xop, "l.sub") || al_equal(xop, "l.add")) &&
          (xa_list_len(xas) == int64_t{2}) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, xas)), al_sym("var")) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, xas)), al_sym("imm-i")) &&
          al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{1}, xas))))) {
          const auto k2 = xa_air_v_op_arg1(al_nth(int64_t{1}, xas));
          const auto shi = al_get(def_m, xa_air_v_op_arg1(al_nth(int64_t{0}, xas)));
          if (((k2 & int64_t{7}) == int64_t{0}) &&
            (k2 >= int64_t{-8192}) &&
            (k2 <= int64_t{8192}) &&
            (!al_is_null(shi)) &&
            al_equal(al_str(xa_air_inst_op(shi)), "l.shl") &&
            (xa_list_len(xa_air_inst_args(shi)) == int64_t{2}) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, xa_air_inst_args(shi))), al_sym("var")) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, xa_air_inst_args(shi))), al_sym("imm-i")) &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, xa_air_inst_args(shi))), int64_t{3})) {
            const auto wnm = xa_air_v_op_arg1(al_nth(int64_t{0}, xa_air_inst_args(shi)));
            const auto dk = al_shr(k2, int64_t{3});
            const auto delta = al_if(al_equal(xop, "l.sub"), [&]() { return al_fx_sub(int64_t{0}, dk); }, [&]() { return dk; });
            if (al_has(s61_m, wnm) &&
              ((delta == int64_t{0}) ||
                ((delta < int64_t{0}) && (delta >= int64_t{-1024}) && al_has(nn_m, wnm)))) {
              return xa_air_mk_inst(
                ds,
                xop,
                al_list(al_list(al_sym("var"), wnm), al_list(al_sym("imm-i"), dk)),
                nullptr,
                xa_air_inst_src(ins),
                nullptr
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
      }();
      if (!al_is_null(ni)) {
        return xa_air_r22_fold_iv(
          iv,
          al_fx_add(i, int64_t{1}),
          n,
          vt,
          al_put(def_m, dnm, ni),
          href_m,
          s61_m,
          eq_m,
          ne_m,
          nn_m,
          ld_m,
          st_m,
          sub_m,
          al_cons(ni, acc),
          true
        );
      } else {
        return xa_air_r22_fold_iv(
          iv,
          al_fx_add(i, int64_t{1}),
          n,
          vt,
          def_m,
          href_m,
          s61_m,
          eq_m,
          ne_m,
          nn_m,
          ld_m,
          st_m,
          sub_m,
          al_cons(ins, acc),
          chg
        );
      }
    } else if (al_truthy(xa_air_r17sp_pure_op_p(op)) || al_equal(op, "l.load") || al_equal(op, "l.loadx")) {
      return xa_air_r22_fold_iv(
        iv,
        al_fx_add(i, int64_t{1}),
        n,
        vt,
        def_m,
        href_m,
        s61_m,
        eq_m,
        ne_m,
        nn_m,
        ld_m,
        st_m,
        sub_m,
        al_cons(ins, acc),
        chg
      );
    } else {
      return xa_air_r22_fold_iv(
        iv,
        al_fx_add(i, int64_t{1}),
        n,
        vt,
        def_m,
        href_m,
        s61_m,
        eq_m,
        ne_m,
        nn_m,
        AlMap{},
        AlMap{},
        sub_m,
        al_cons(ins, acc),
        chg
      );
    }
  }
}

/// RPO walk for R22-A across all blocks of a function.
// local
[[nodiscard]] AlVal xa_air_r22_rpo(auto rpo, std::vector<AlVal> blks, auto bi, auto preds_m, auto idom, auto vt, auto def_m, auto href_m, auto iref_m, auto s61_m, int64_t nb, auto out_m, auto sub_m, auto edits, auto chg) {
  if (al_is_null(rpo)) {
    return al_list(xa_air_r2_apply_edits(blks, int64_t{0}, nb, edits, nullptr), sub_m, chg);
  } else {
    const auto b = al_head(rpo);
    const auto blk = al_vec_ref(blks, b);
    const auto iv = xa_air_blk_insts(blk);
    const auto es = xa_air_r22_edge_st(b, blks, bi, preds_m, def_m, vt, iref_m, out_m, idom);
    const auto r = xa_air_r22_fold_iv(
      iv,
      int64_t{0},
      al_len(iv),
      vt,
      def_m,
      href_m,
      s61_m,
      al_nth(int64_t{0}, es),
      al_nth(int64_t{1}, es),
      al_nth(int64_t{2}, es),
      al_nth(int64_t{3}, es),
      al_nth(int64_t{4}, es),
      sub_m,
      nullptr,
      nullptr
    );
    const auto bchg = al_nth(int64_t{5}, r);
    const auto edits1 = [&]() -> AlVal {
      if (al_truthy(bchg)) {
        return al_put(edits, b, xa_air_mk_blk(
          b,
          xa_air_blk_name(blk),
          xa_air_blk_params(blk),
          al_nth(int64_t{0}, r),
          xa_air_blk_term(blk),
          xa_air_blk_attrs(blk)
        ));
      } else {
        return edits;
      }
    }();
    const auto ost = al_list(
      al_nth(int64_t{0}, es),
      al_nth(int64_t{1}, es),
      al_nth(int64_t{2}, es),
      al_nth(int64_t{2}, r),
      al_nth(int64_t{3}, r)
    );
    return xa_air_r22_rpo(
      al_tail(rpo),
      blks,
      bi,
      preds_m,
      idom,
      vt,
      al_nth(int64_t{1}, r),
      href_m,
      iref_m,
      s61_m,
      nb,
      al_put(out_m, b, ost),
      al_nth(int64_t{4}, r),
      edits1,
      al_or(chg, [&]() -> AlVal { return bchg; })
    );
  }
}

/// Extract `(len-is N)` when facts list `fs` carries both `(kind i32-vec)` and `(len-is N)` (`N > 0`), else -1.
// local
[[nodiscard]] int64_t xa_air_r22_facts_i32len(auto fs, auto has_k, int64_t n) {
  if (al_is_null(fs)) {
    if (al_truthy(has_k) && (n > int64_t{0})) {
      return n;
    } else {
      return int64_t{-1};
    }
  } else if (al_is_pair(al_head(fs)) &&
    al_equal(al_str(al_head(al_head(fs))), "kind") &&
    al_is_pair(al_tail(al_head(fs))) &&
    al_equal(al_str(al_head(al_tail(al_head(fs)))), "i32-vec")) {
    return xa_air_r22_facts_i32len(al_tail(fs), true, n);
  } else if (al_is_pair(al_head(fs)) &&
    al_equal(al_str(al_head(al_head(fs))), "len-is") &&
    al_is_pair(al_tail(al_head(fs))) &&
    al_truthy(xa_air_s3_fixnum_p(al_head(al_tail(al_head(fs))))) &&
    (al_head(al_tail(al_head(fs))) > int64_t{0})) {
    return xa_air_r22_facts_i32len(al_tail(fs), has_k, al_head(al_tail(al_head(fs))));
  } else {
    return xa_air_r22_facts_i32len(al_tail(fs), has_k, n);
  }
}

/// Find `(kind i32-vec) (len-is N)` in parameter list `ps` for `base`, else -1.
// local
[[nodiscard]] int64_t xa_air_r22_param_i32len(auto ps, std::string base) {
  if (al_is_null(ps)) {
    return int64_t{-1};
  } else if (al_equal(xa_air_v_param_name(al_head(ps)), base)) {
    return xa_air_r22_facts_i32len(xa_air_v_param_facts(al_head(ps)), nullptr, int64_t{-1});
  } else {
    return xa_air_r22_param_i32len(al_tail(ps), base);
  }
}

/// Proven `i32-vec` length of `base` dominating block `b1`, or -1.
// local
[[nodiscard]] int64_t xa_air_r22_i32v_len(auto fn, std::vector<AlVal> blks, std::string base, int64_t b1, auto vt, auto def_m, auto idom, int64_t nb) {
  const auto pl = xa_air_r22_param_i32len(xa_air_fn_params(fn), base);
  if (pl > int64_t{0}) {
    return pl;
  } else {
    const auto ve = al_get(vt, base);
    const auto db = al_if(al_is_null(ve), [&]() { return int64_t{-1}; }, [&]() { return al_nth(int64_t{3}, ve); });
    if ((!al_is_int(db)) ||
      (db < int64_t{0}) ||
      (!((db == b1) || al_truthy(xa_air_r1_dom_p(db, b1, idom, nb))))) {
      return int64_t{-1};
    } else {
      const auto bpl = xa_air_r22_param_i32len(xa_air_blk_params(al_vec_ref(blks, db)), base);
      if (bpl > int64_t{0}) {
        return bpl;
      } else {
        const auto ins = al_get(def_m, base);
        if (al_is_null(ins)) {
          return int64_t{-1};
        } else {
          return xa_air_r22_facts_i32len(xa_air_inst_facts(ins), nullptr, int64_t{-1});
        }
      }
    }
  }
}

/// True when instruction `ins` in `B2` is safe to speculate into `B1` (pure non-trapping ALU/cast or proven-in-bounds `i32-vec` load).
// local
[[nodiscard]] bool xa_air_r22_za_inst_ok_p(auto ins, auto fn, std::vector<AlVal> blks, int64_t b1, auto vt, auto def_m, auto idom, int64_t nb, auto rm) {
  const auto op = al_str(xa_air_inst_op(ins));
  const auto as = xa_air_inst_args(ins);
  if ((!al_is_null(xa_air_inst_attrs(ins))) || (!al_is_null(xa_air_inst_facts(ins)))) {
    return false;
  } else if (al_equal(op, "l.sext") ||
    al_equal(op, "l.zext") ||
    al_equal(op, "l.trunc") ||
    al_equal(op, "l.add") ||
    al_equal(op, "l.sub") ||
    al_equal(op, "l.and") ||
    al_equal(op, "l.or") ||
    al_equal(op, "l.xor") ||
    al_equal(op, "l.shl") ||
    al_equal(op, "l.sar") ||
    al_equal(op, "l.shr") ||
    al_equal(op, "l.eq") ||
    al_equal(op, "l.ne")) {
    return true;
  } else if (al_equal(op, "l.load") &&
    (xa_list_len(as) == int64_t{3}) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("imm-type")) &&
    al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, as))), "i32") &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("var")) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, as)), al_sym("imm-i")) &&
    al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{2}, as))))) {
    const auto disp = xa_air_v_op_arg1(al_nth(int64_t{2}, as));
    const auto blen = xa_air_r22_i32v_len(
      fn,
      blks,
      xa_air_v_op_arg1(al_nth(int64_t{1}, as)),
      b1,
      vt,
      def_m,
      idom,
      nb
    );
    return ((blen > int64_t{0}) &&
      (blen <= int64_t{268435455}) &&
      (disp >= int64_t{11}) &&
      ((al_fx_sub(disp, int64_t{11}) & int64_t{3}) == int64_t{0}) &&
      (al_shr(al_fx_sub(disp, int64_t{11}), int64_t{2}) < blen));
  } else if (al_equal(op, "l.loadx") &&
    (xa_list_len(as) == int64_t{5}) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("imm-type")) &&
    al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, as))), "i32") &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("var")) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, as)), al_sym("var")) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{3}, as)), al_sym("imm-i")) &&
    al_equal(xa_air_v_op_arg1(al_nth(int64_t{3}, as)), int64_t{4}) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{4}, as)), al_sym("imm-i")) &&
    al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{4}, as))))) {
    const auto disp = xa_air_v_op_arg1(al_nth(int64_t{4}, as));
    const auto blen = xa_air_r22_i32v_len(
      fn,
      blks,
      xa_air_v_op_arg1(al_nth(int64_t{1}, as)),
      b1,
      vt,
      def_m,
      idom,
      nb
    );
    const auto irg = al_get(rm, xa_air_v_op_arg1(al_nth(int64_t{2}, as)));
    return ((blen > int64_t{0}) &&
      (blen <= int64_t{268435455}) &&
      (disp >= int64_t{11}) &&
      ((al_fx_sub(disp, int64_t{11}) & int64_t{3}) == int64_t{0}) &&
      al_is_pair(irg) &&
      (al_head(irg) >= int64_t{0}) &&
      (al_tail(irg) <= int64_t{268435455}) &&
      (al_fx_add(al_shr(al_fx_sub(disp, int64_t{11}), int64_t{2}), al_tail(irg)) < blen));
  } else {
    return false;
  }
}

/// Check all instructions `i..lim-1` in `iv` are safe to speculate into `b1`.
// local
[[nodiscard]] bool xa_air_r22_za_iv_ok_p(std::vector<AlVal> iv, int64_t i, int64_t lim, auto fn, std::vector<AlVal> blks, int64_t b1, auto vt, auto def_m, auto idom, int64_t nb, auto rm) {
  if (i >= lim) {
    return true;
  } else if (!(xa_air_r22_za_inst_ok_p(al_vec_ref(iv, i), fn, blks, b1, vt, def_m, idom, nb, rm))) {
    return false;
  } else {
    return xa_air_r22_za_iv_ok_p(
      iv,
      al_fx_add(i, int64_t{1}),
      lim,
      fn,
      blks,
      b1,
      vt,
      def_m,
      idom,
      nb,
      rm
    );
  }
}

/// Extract `v` when `ins` is plain `(= (cnm b1) (l.eq v (i 0)))` with `v` an `i64` var, else `""`.
// local
[[nodiscard]] std::string xa_air_r22_za_eq0_var(auto ins, std::string cnm, auto vt) {
  const auto ds = xa_air_inst_dsts(ins);
  const auto as = xa_air_inst_args(ins);
  if (al_is_null(xa_air_inst_attrs(ins)) &&
    al_is_null(xa_air_inst_facts(ins)) &&
    al_equal(al_str(xa_air_inst_op(ins)), "l.eq") &&
    al_is_pair(ds) &&
    al_is_null(al_tail(ds)) &&
    al_equal(xa_air_v_dst_name(al_head(ds)), cnm) &&
    al_equal(al_str(xa_air_v_param_type(al_head(ds))), "b1") &&
    (xa_list_len(as) == int64_t{2}) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("var")) &&
    al_equal(al_str(xa_air_v_op_type(al_nth(int64_t{0}, as), vt)), "i64") &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("imm-i")) &&
    al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, as)), int64_t{0})) {
    return xa_air_v_op_arg1(al_nth(int64_t{0}, as));
  } else {
    return "";
  }
}

/// Collect elements `i..lim-1` of `iv` onto `acc`, replacing `(l.sext (type i64) x_i32)` with `(l.zext (type i64) x_i32)`
/// in-place when its dest equals `ztarget` (and `ztarget` has single use, so x86-64 fuses directly into `op 42`/`135`!).
// local
[[nodiscard]] AlVal xa_air_r22_za_take_z(std::vector<AlVal> iv, int64_t i, int64_t lim, std::string ztarget, auto vt, auto acc) {
  if (i >= lim) {
    return acc;
  } else {
    const auto ins = al_vec_ref(iv, i);
    const auto ds = xa_air_inst_dsts(ins);
    const auto as = xa_air_inst_args(ins);
    const auto ni = [&]() -> AlVal {
      if ((!(al_equal(ztarget, ""))) &&
        al_is_null(xa_air_inst_attrs(ins)) &&
        al_is_null(xa_air_inst_facts(ins)) &&
        al_equal(al_str(xa_air_inst_op(ins)), "l.sext") &&
        al_is_pair(ds) &&
        al_is_null(al_tail(ds)) &&
        al_equal(xa_air_v_dst_name(al_head(ds)), ztarget) &&
        (xa_list_len(as) == int64_t{2}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("imm-type")) &&
        al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, as))), "i64") &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("var")) &&
        al_equal(al_str(xa_air_v_op_type(al_nth(int64_t{1}, as), vt)), "i32")) {
        return xa_air_mk_inst(ds, "l.zext", as, nullptr, xa_air_inst_src(ins), nullptr);
      } else {
        return ins;
      }
    }();
    return xa_air_r22_za_take_z(iv, al_fx_add(i, int64_t{1}), lim, ztarget, vt, al_cons(ni, acc));
  }
}

/// True when `b1` is itself a non-entry continuation of a short-circuit chain targeting `f-op`
/// (sole pred `p0` ends in `(br _ (blk b1) f-op)`), preserving the primary fast filter on `p0`.
// local
[[nodiscard]] bool xa_air_r22_za_chained_p(int64_t b1, std::vector<AlVal> blks, auto preds_m, auto f_op) {
  const auto ps1 = al_get(preds_m, b1);
  if (!(al_is_pair(ps1) && al_is_null(al_tail(ps1)))) {
    return false;
  } else {
    const auto p0 = al_head(ps1);
    const auto tm0 = xa_air_blk_term(al_vec_ref(blks, p0));
    const auto tas0 = al_if(al_is_null(tm0), [&]() { return nullptr; }, [&]() { return xa_air_term_args(tm0); });
    return ((!al_is_null(tm0)) &&
      al_equal(al_str(xa_air_term_op(tm0)), "br") &&
      (xa_list_len(tas0) == int64_t{3}) &&
      al_equal(al_nth(int64_t{2}, tas0), f_op));
  }
}

/// RPO pass collapsing `(v1 == 0) && (v2 == 0)` -> `((v1 | v2) == 0)` across sole-pred pure/in-bounds `B1 -> B2`
/// when `B1` is already a chained arm (`A && B && C` -> `A && ((B | C) == 0)`), rewriting single-use `l.sext(i32)`
/// in-place to zero-extending `l.zext(i32)` so x86-64 emits 1-cycle zero-STLF `op 42`/`op 135`.
// local
[[nodiscard]] AlVal xa_air_r22_za_rpo(auto rpo, auto fn, std::vector<AlVal> blks, auto bi, auto preds_m, auto idom, auto vt, auto def_m, auto uc_m, auto iref_m, int64_t nb, auto rm_entry, auto out_rm_m, auto edits, auto merged, int64_t fid, auto chg) {
  if (al_is_null(rpo)) {
    return al_cons(al_if(al_truthy(chg), [&]() { return xa_air_r2_apply_edits(blks, int64_t{0}, nb, edits, nullptr); }, [&]() { return blks; }), chg);
  } else {
    const auto b1 = al_head(rpo);
    const auto blk1 = al_vec_ref(blks, b1);
    const auto iv1 = xa_air_blk_insts(blk1);
    const auto n1 = al_len(iv1);
    const auto rm_in = al_if((b1 == int64_t{0}), [&]() { return rm_entry; }, [&]() { return xa_air_r20_rf_edge_rm(b1, blks, bi, preds_m, def_m, vt, out_rm_m, idom); });
    const auto rm0 = xa_air_r18rf_seed_params(xa_air_blk_params(blk1), rm_in);
    const auto tm1 = xa_air_blk_term(blk1);
    const auto tas1 = al_if(al_is_null(tm1), [&]() { return nullptr; }, [&]() { return xa_air_term_args(tm1); });
    const auto ok1 = ((!(al_has(merged, b1))) &&
      (n1 >= int64_t{1}) &&
      (!al_is_null(tm1)) &&
      al_equal(al_str(xa_air_term_op(tm1)), "br") &&
      (xa_list_len(tas1) == int64_t{3}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, tas1)), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, tas1)), al_sym("blk-ref")) &&
      al_is_null(xa_air_v_op_arg2(al_nth(int64_t{1}, tas1))) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, tas1)), al_sym("blk-ref")) &&
      xa_air_r22_za_chained_p(b1, blks, preds_m, al_nth(int64_t{2}, tas1)));
    const auto c1nm = al_if(al_truthy(ok1), [&]() { return xa_air_v_op_arg1(al_nth(int64_t{0}, tas1)); }, [&]() { return ""; });
    const auto v1nm = al_if((al_truthy(ok1) && al_equal(al_get(uc_m, c1nm), int64_t{1})), [&]() { return xa_air_r22_za_eq0_var(al_vec_ref(iv1, al_fx_sub(n1, int64_t{1})), c1nm, vt); }, [&]() { return ""; });
    const auto b2 = al_if((!(al_equal(v1nm, ""))), [&]() { return al_get(bi, al_str(xa_air_v_op_arg1(al_nth(int64_t{1}, tas1)))); }, [&]() { return nullptr; });
    const auto ps2 = al_if(al_is_null(b2), [&]() { return nullptr; }, [&]() { return al_get(preds_m, b2); });
    const auto blk2 = [&]() -> AlVal {
      if ((!al_is_null(b2)) &&
        (!(b2 == b1)) &&
        (!(al_has(merged, b2))) &&
        al_is_pair(ps2) &&
        al_is_null(al_tail(ps2)) &&
        (al_head(ps2) == b1)) {
        return al_vec_ref(blks, b2);
      } else {
        return nullptr;
      }
    }();
    const auto b2nm = al_if(al_is_null(blk2), [&]() { return ""; }, [&]() { return al_str(xa_air_blk_name(blk2)); });
    const auto iv2 = al_if(al_is_null(blk2), [&]() { return nullptr; }, [&]() { return xa_air_blk_insts(blk2); });
    const auto n2 = (al_is_null(iv2) ? int64_t{0} : al_len(iv2));
    const auto tm2 = al_if(al_is_null(blk2), [&]() { return nullptr; }, [&]() { return xa_air_blk_term(blk2); });
    const auto tas2 = al_if(al_is_null(tm2), [&]() { return nullptr; }, [&]() { return xa_air_term_args(tm2); });
    const auto ok2 = ((!al_is_null(blk2)) &&
      al_is_null(xa_air_blk_params(blk2)) &&
      (!(al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk2), "handler")))) &&
      (!(al_has(iref_m, b2nm))) &&
      (n2 >= int64_t{1}) &&
      (n2 <= int64_t{4}) &&
      (!al_is_null(tm2)) &&
      al_equal(al_str(xa_air_term_op(tm2)), "br") &&
      (xa_list_len(tas2) == int64_t{3}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, tas2)), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, tas2)), al_sym("blk-ref")) &&
      al_equal(al_nth(int64_t{2}, tas2), al_nth(int64_t{2}, tas1)) &&
      (!(al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{1}, tas2))), b2nm))));
    const auto c2nm = al_if(al_truthy(ok2), [&]() { return xa_air_v_op_arg1(al_nth(int64_t{0}, tas2)); }, [&]() { return ""; });
    const auto v2nm = al_if((al_truthy(ok2) && al_equal(al_get(uc_m, c2nm), int64_t{1})), [&]() { return xa_air_r22_za_eq0_var(al_vec_ref(iv2, al_fx_sub(n2, int64_t{1})), c2nm, vt); }, [&]() { return ""; });
    const auto fire = ((!(al_equal(v2nm, ""))) &&
      xa_air_r22_za_iv_ok_p(
        iv2,
        int64_t{0},
        al_fx_sub(n2, int64_t{1}),
        fn,
        blks,
        b1,
        vt,
        def_m,
        idom,
        nb,
        rm0
      ));
    if (!al_truthy(fire)) {
      return xa_air_r22_za_rpo(
        al_tail(rpo),
        fn,
        blks,
        bi,
        preds_m,
        idom,
        vt,
        def_m,
        uc_m,
        iref_m,
        nb,
        rm_entry,
        al_put(out_rm_m, b1, rm0),
        edits,
        merged,
        fid,
        chg
      );
    } else {
      const auto src2 = xa_air_inst_src(al_vec_ref(iv2, al_fx_sub(n2, int64_t{1})));
      const auto z1 = al_if(al_equal(al_get(uc_m, v1nm), int64_t{1}), [&]() { return v1nm; }, [&]() { return ""; });
      const auto z2 = al_if(al_equal(al_get(uc_m, v2nm), int64_t{1}), [&]() { return v2nm; }, [&]() { return ""; });
      const auto p1 = xa_air_r22_za_take_z(iv1, int64_t{0}, al_fx_sub(n1, int64_t{1}), z1, vt, nullptr);
      const auto p2 = xa_air_r22_za_take_z(iv2, int64_t{0}, al_fx_sub(n2, int64_t{1}), z2, vt, p1);
      const auto fr = xa_air_opt_fresh_var("_r22zo_", fid, vt);
      const auto ornm = al_head(fr);
      const auto fid1 = al_tail(fr);
      const auto i_or = xa_air_mk_inst(
        al_list(al_list(ornm, "i64")),
        "l.or",
        al_list(al_list(al_sym("var"), v1nm), al_list(al_sym("var"), v2nm)),
        nullptr,
        src2,
        nullptr
      );
      const auto i_eq = xa_air_mk_inst(
        al_list(al_list(c2nm, "b1")),
        "l.eq",
        al_list(al_list(al_sym("var"), ornm), sexp(al_sym("imm-i"), int64_t{0})),
        nullptr,
        src2,
        nullptr
      );
      const auto niv1 = xa_air_list_to_vec(al_reverse(al_cons(i_eq, al_cons(i_or, p2))));
      const auto nb1 = xa_air_mk_blk(
        b1,
        xa_air_blk_name(blk1),
        xa_air_blk_params(blk1),
        niv1,
        tm2,
        xa_air_blk_attrs(blk1)
      );
      return xa_air_r22_za_rpo(
        al_tail(rpo),
        fn,
        blks,
        bi,
        preds_m,
        idom,
        vt,
        def_m,
        uc_m,
        iref_m,
        nb,
        rm_entry,
        al_put(out_rm_m, b1, rm0),
        al_put(edits, b1, nb1),
        al_put(al_put(merged, b1, true), b2, true),
        fid1,
        true
      );
    }
  }
}

/// General-purpose AIR-L branchless zero-and pass: collapses `(v1 == 0) && (v2 == 0)` -> `((v1 | v2) == 0)` when
/// `B2` contains only pure ALU/cast or proven-in-bounds `i32-vec` loads (up to `rem` rounds).
// local
[[nodiscard]] AlVal xa_air_r22_za_rounds(auto fn, int64_t rem) {
  if ((rem <= int64_t{0}) || (!al_truthy(xa_air_opt_loop_enabled_p(fn)))) {
    return fn;
  } else {
    const auto blks = xa_air_fn_blocks(fn);
    const auto nb = al_len(blks);
    const auto vt = xa_air_fn_valtbl(fn);
    const auto bi = xa_air_fn_blkidx(fn);
    const auto pri = xa_air_opt_blks_pri(blks, bi);
    const auto preds_m = al_nth(int64_t{0}, pri);
    const auto rpo = al_nth(int64_t{1}, pri);
    const auto idom = al_nth(int64_t{2}, pri);
    if (!(xa_list_len(rpo) == nb)) {
      return fn;
    } else {
      const auto def_m = al_nth(int64_t{0}, xa_air_r1_scan_blks(blks, int64_t{0}, nb, AlMap{}, AlMap{}, AlMap{}, AlMap{}));
      const auto uc_m = xa_air_opt_count_uses_blks(blks, int64_t{0}, nb, AlMap{});
      const auto iref_m = xa_air_r22_iref_blks(blks, int64_t{0}, nb, AlMap{});
      const auto rm0 = xa_air_r18rf_seed_params(xa_air_fn_params(fn), AlMap{});
      const auto r = xa_air_r22_za_rpo(
        rpo,
        fn,
        blks,
        bi,
        preds_m,
        idom,
        vt,
        def_m,
        uc_m,
        iref_m,
        nb,
        rm0,
        AlMap{},
        AlMap{},
        AlMap{},
        int64_t{0},
        nullptr
      );
      if (!al_truthy(al_tail(r))) {
        return fn;
      } else {
        return xa_air_r22_za_rounds(
          xa_air_opt_l_cfg_dce(xa_air_opt_l_fn_core(xa_air_opt_rebuild_fn(fn, al_head(r)))),
          al_fx_sub(rem, int64_t{1})
        );
      }
    }
  }
}

/// General-purpose AIR-L R22 pass: dominated `l.eq`/`l.ne` folding, `(l.sub x C) == 0 -> x == C`,
/// 61-bit all-`sar-3` loop-param unbox, alias-free self-store DSE / forwarding, and branchless zero-and collapse.
[[nodiscard]] AlVal xa_air_opt_r22_fn(auto fn) {
  const auto f1 = [&]() -> AlVal {
    if (!al_truthy(xa_air_opt_loop_enabled_p(fn))) {
      return fn;
    } else {
      const auto blks = xa_air_fn_blocks(fn);
      const auto nb = al_len(blks);
      const auto vt = xa_air_fn_valtbl(fn);
      const auto bi = xa_air_fn_blkidx(fn);
      const auto pri = xa_air_opt_blks_pri(blks, bi);
      const auto preds_m = al_nth(int64_t{0}, pri);
      const auto rpo = al_nth(int64_t{1}, pri);
      const auto idom = al_nth(int64_t{2}, pri);
      if (!(xa_list_len(rpo) == nb)) {
        return fn;
      } else {
        const auto def_m = al_nth(int64_t{0}, xa_air_r1_scan_blks(blks, int64_t{0}, nb, AlMap{}, AlMap{}, AlMap{}, AlMap{}));
        const auto href_m = xa_air_r18_href_blks(blks, int64_t{0}, nb, AlMap{});
        const auto iref_m = xa_air_r22_iref_blks(blks, int64_t{0}, nb, AlMap{});
        const auto s61_0 = xa_air_r22_s61_blks(
          blks,
          int64_t{0},
          nb,
          vt,
          xa_air_r22_seed_s61_ps(xa_air_fn_params(fn), AlMap{})
        );
        const auto s61_m = xa_air_r22_s61_params(blks, int64_t{0}, nb, iref_m, s61_0);
        const auto r = xa_air_r22_rpo(
          rpo,
          blks,
          bi,
          preds_m,
          idom,
          vt,
          def_m,
          href_m,
          iref_m,
          s61_m,
          nb,
          AlMap{},
          AlMap{},
          AlMap{},
          nullptr
        );
        if (!(al_truthy(al_nth(int64_t{2}, r)))) {
          return fn;
        } else {
          [[maybe_unused]] const auto _x_th_1 = [&]() -> AlVal {
            if (al_len(al_nth(int64_t{1}, r)) == int64_t{0}) {
              return al_nth(int64_t{0}, r);
            } else {
              return xa_air_opt_apply_subst_blks(
                al_nth(int64_t{0}, r),
                int64_t{0},
                nb,
                al_nth(int64_t{1}, r),
                nullptr
              );
            }
          }();
          [[maybe_unused]] const auto _x_th_2 = xa_air_opt_rebuild_fn(fn, _x_th_1);
          [[maybe_unused]] const auto _x_th_3 = xa_air_opt_l_fn_core(_x_th_2);
          return xa_air_opt_l_cfg_dce(_x_th_3);
        }
      }
    }
  }();
  return xa_air_r22_za_rounds(f1, int64_t{2});
}

/// Tail-recursive worklist walk over `br` condition conjuncts (`l.ne _ 0`, `l.and`, `l.zext`), recording
/// `i64` `(l.gt (l.add y 8*m) y)` (`m >= 1`) and `(l.lt (l.sub z 8*d) z)` (`d >= 1`) overflow guards true at `tid` in `ovf-m`.
// local
[[nodiscard]] AlVal xa_air_r1_ovf_walk(auto wl, int64_t tid, auto def_m, auto vt, auto ovf_m) {
  if (al_is_null(wl)) {
    return ovf_m;
  } else {
    const auto it = al_head(wl);
    const auto rest = al_tail(wl);
    const auto cn = al_head(it);
    const auto d = al_tail(it);
    const auto ins = al_if((d <= int64_t{0}), [&]() { return nullptr; }, [&]() { return al_get(def_m, cn); });
    if (al_is_null(ins)) {
      return xa_air_r1_ovf_walk(rest, tid, def_m, vt, ovf_m);
    } else {
      const auto op = al_str(xa_air_inst_op(ins));
      const auto as = xa_air_inst_args(ins);
      const auto d1 = al_fx_sub(d, int64_t{1});
      if (al_equal(op, "l.ne") &&
        (xa_list_len(as) == int64_t{2}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("var")) &&
        al_equal(al_nth(int64_t{1}, as), sexp(al_sym("imm-i"), int64_t{0}))) {
        return xa_air_r1_ovf_walk(
          al_cons(al_cons(xa_air_v_op_arg1(al_nth(int64_t{0}, as)), d1), rest),
          tid,
          def_m,
          vt,
          ovf_m
        );
      } else if (al_equal(op, "l.zext") &&
        (xa_list_len(as) == int64_t{2}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("var"))) {
        return xa_air_r1_ovf_walk(
          al_cons(al_cons(xa_air_v_op_arg1(al_nth(int64_t{1}, as)), d1), rest),
          tid,
          def_m,
          vt,
          ovf_m
        );
      } else if (al_equal(op, "l.and") && (xa_list_len(as) == int64_t{2})) {
        const auto w1 = al_if(al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("var")), [&]() { return al_cons(al_cons(xa_air_v_op_arg1(al_nth(int64_t{1}, as)), d1), rest); }, [&]() { return rest; });
        const auto w2 = al_if(al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("var")), [&]() { return al_cons(al_cons(xa_air_v_op_arg1(al_nth(int64_t{0}, as)), d1), w1); }, [&]() { return w1; });
        return xa_air_r1_ovf_walk(w2, tid, def_m, vt, ovf_m);
      } else if (al_equal(op, "l.gt") &&
        (xa_list_len(as) == int64_t{2}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("var")) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("var"))) {
        const auto ai = al_get(def_m, xa_air_v_op_arg1(al_nth(int64_t{0}, as)));
        const auto y = xa_air_v_op_arg1(al_nth(int64_t{1}, as));
        const auto aas = [&]() -> AlVal {
          if ((!al_is_null(ai)) &&
            al_equal(al_str(xa_air_inst_op(ai)), "l.add") &&
            al_equal(al_str(xa_air_v_param_type(al_head(xa_air_inst_dsts(ai)))), "i64") &&
            al_equal(al_str(xa_air_v_val_type(y, vt)), "i64")) {
            return xa_air_inst_args(ai);
          } else {
            return nullptr;
          }
        }();
        const auto m1 = [&]() -> AlVal {
          if ((xa_list_len(aas) == int64_t{2}) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, aas)), al_sym("var")) &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, aas)), y) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, aas)), al_sym("imm-i")) &&
            al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{1}, aas)))) &&
            (xa_air_v_op_arg1(al_nth(int64_t{1}, aas)) > int64_t{0}) &&
            ((xa_air_v_op_arg1(al_nth(int64_t{1}, aas)) & int64_t{7}) == int64_t{0})) {
            return al_put(ovf_m, y, al_cons(al_list(
              al_sym("gt"),
              tid,
              al_shr(xa_air_v_op_arg1(al_nth(int64_t{1}, aas)), int64_t{3})
            ), al_get(ovf_m, y)));
          } else {
            return ovf_m;
          }
        }();
        return xa_air_r1_ovf_walk(rest, tid, def_m, vt, m1);
      } else if (al_equal(op, "l.lt") &&
        (xa_list_len(as) == int64_t{2}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("var")) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("var"))) {
        const auto y = xa_air_v_op_arg1(al_nth(int64_t{0}, as));
        const auto z = xa_air_v_op_arg1(al_nth(int64_t{1}, as));
        const auto si = al_get(def_m, y);
        const auto sas = [&]() -> AlVal {
          if ((!al_is_null(si)) &&
            al_equal(al_str(xa_air_inst_op(si)), "l.sub") &&
            al_equal(al_str(xa_air_v_param_type(al_head(xa_air_inst_dsts(si)))), "i64") &&
            al_equal(al_str(xa_air_v_val_type(z, vt)), "i64")) {
            return xa_air_inst_args(si);
          } else {
            return nullptr;
          }
        }();
        const auto m1 = [&]() -> AlVal {
          if ((xa_list_len(sas) == int64_t{2}) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, sas)), al_sym("var")) &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, sas)), z) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, sas)), al_sym("imm-i")) &&
            al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(int64_t{1}, sas)))) &&
            (xa_air_v_op_arg1(al_nth(int64_t{1}, sas)) > int64_t{0}) &&
            ((xa_air_v_op_arg1(al_nth(int64_t{1}, sas)) & int64_t{7}) == int64_t{0})) {
            return al_put(ovf_m, y, al_cons(al_list(
              al_sym("sub"),
              tid,
              al_shr(xa_air_v_op_arg1(al_nth(int64_t{1}, sas)), int64_t{3}),
              z
            ), al_get(ovf_m, y)));
          } else {
            return ovf_m;
          }
        }();
        return xa_air_r1_ovf_walk(rest, tid, def_m, vt, m1);
      } else {
        return xa_air_r1_ovf_walk(rest, tid, def_m, vt, ovf_m);
      }
    }
  }
}

/// Collect single-pred signed `l.lt` branch facts (`x -> (list (tid . y) ...)`) and overflow guards into `(lt-m . ovf-m)`.
[[nodiscard]] AlVal xa_air_r1_collect_lt(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto blkidx, auto pred_cnt, auto def_m, auto vt, auto m8_m, auto sw_m, auto lt_m, auto ovf_m) {
  if (b >= nb) {
    return al_cons(lt_m, ovf_m);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto tm = xa_air_blk_term(blk);
    if (al_is_null(tm) || (!(al_equal(al_str(xa_air_term_op(tm)), "br")))) {
      return xa_air_r1_collect_lt(
        blocks,
        al_fx_add(b, int64_t{1}),
        nb,
        blkidx,
        pred_cnt,
        def_m,
        vt,
        m8_m,
        sw_m,
        lt_m,
        ovf_m
      );
    } else {
      const auto tas = xa_air_term_args(tm);
      const auto ok = ((xa_list_len(tas) == int64_t{3}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, tas)), al_sym("var")) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, tas)), al_sym("blk-ref")));
      const auto tid = al_if(al_truthy(ok), [&]() { return al_get(blkidx, xa_air_v_op_arg1(al_nth(int64_t{1}, tas))); }, [&]() { return nullptr; });
      if (al_is_null(tid) || (!(al_equal(al_get(pred_cnt, tid), int64_t{1})))) {
        return xa_air_r1_collect_lt(
          blocks,
          al_fx_add(b, int64_t{1}),
          nb,
          blkidx,
          pred_cnt,
          def_m,
          vt,
          m8_m,
          sw_m,
          lt_m,
          ovf_m
        );
      } else {
        const auto cn = xa_air_v_op_arg1(al_nth(int64_t{0}, tas));
        const auto ci = al_get(def_m, cn);
        const auto ovf1 = xa_air_r1_ovf_walk(al_list(al_cons(cn, int64_t{10})), tid, def_m, vt, ovf_m);
        const auto lt1 = [&]() -> AlVal {
          if ((!al_is_null(ci)) &&
            al_equal(al_str(xa_air_inst_op(ci)), "l.lt") &&
            (xa_list_len(xa_air_inst_args(ci)) == int64_t{2}) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, xa_air_inst_args(ci))), al_sym("var")) &&
            al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, xa_air_inst_args(ci))), al_sym("var"))) {
            const auto vx = xa_air_v_op_arg1(al_nth(int64_t{0}, xa_air_inst_args(ci)));
            const auto vy = xa_air_v_op_arg1(al_nth(int64_t{1}, xa_air_inst_args(ci)));
            if (al_equal(al_str(xa_air_v_val_type(vx, vt)), "i64") &&
              al_equal(al_str(xa_air_v_val_type(vy, vt)), "i64") &&
              (al_has(m8_m, vy) || (xa_air_r1_op_sw(al_list(al_sym("var"), vy), sw_m) <= int64_t{61}))) {
              return al_put(lt_m, vx, al_cons(al_cons(tid, vy), al_get(lt_m, vx)));
            } else {
              return lt_m;
            }
          } else {
            return lt_m;
          }
        }();
        return xa_air_r1_collect_lt(
          blocks,
          al_fx_add(b, int64_t{1}),
          nb,
          blkidx,
          pred_cnt,
          def_m,
          vt,
          m8_m,
          sw_m,
          lt1,
          ovf1
        );
      }
    }
  }
}

/// Proven positive signed headroom (in raw fixnum steps `k >= 1`) for `y` at block `b` from `ovf-m` (depth-bounded).
/// On raw path (`raw-p` true), only look up `ovf-m` (8x tagged units) after unwrapping explicit `i64` `(l.sar y0 3)`.
// local
[[nodiscard]] AlVal xa_air_r1_y_headroom(auto y, int64_t b, auto raw_p, auto def_m, auto ovf_m, auto idom, int64_t nb, int64_t d) {
  if (d <= int64_t{0}) {
    return int64_t{1};
  } else {
    const auto yi = al_if(al_truthy(raw_p), [&]() { return al_get(def_m, y); }, [&]() { return nullptr; });
    const auto yas = [&]() -> AlVal {
      if ((!al_is_null(yi)) &&
        al_equal(al_str(xa_air_inst_op(yi)), "l.sar") &&
        al_equal(al_str(xa_air_v_param_type(al_head(xa_air_inst_dsts(yi)))), "i64")) {
        return xa_air_inst_args(yi);
      } else {
        return nullptr;
      }
    }();
    const auto y0 = [&]() -> AlVal {
      if (!al_truthy(raw_p)) {
        return y;
      } else if ((xa_list_len(yas) == int64_t{2}) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, yas)), al_sym("var")) &&
        al_equal(al_nth(int64_t{1}, yas), sexp(al_sym("imm-i"), int64_t{3}))) {
        return xa_air_v_op_arg1(al_nth(int64_t{0}, yas));
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(y0)) {
      return int64_t{1};
    } else {
      return xa_air_r1_yh_scan(al_get(ovf_m, y0), b, def_m, ovf_m, idom, nb, d, int64_t{1});
    }
  }
}

/// Scan `ovf-m` entries for tagged `y0`, taking the maximum signed headroom proven by dominating guards.
// local
[[nodiscard]] AlVal xa_air_r1_yh_scan(auto es, int64_t b, auto def_m, auto ovf_m, auto idom, int64_t nb, int64_t d, int64_t best) {
  if (al_is_null(es)) {
    return best;
  } else {
    const auto e = al_head(es);
    const auto tag = al_nth(int64_t{0}, e);
    const auto tb = al_nth(int64_t{1}, e);
    if (!(al_truthy(xa_air_r1_dom_p(tb, b, idom, nb)))) {
      return xa_air_r1_yh_scan(al_tail(es), b, def_m, ovf_m, idom, nb, d, best);
    } else {
      const auto h = [&]() -> AlVal {
        if (al_eq(tag, al_sym("gt"))) {
          return al_fx_add(al_nth(int64_t{2}, e), int64_t{1});
        } else {
          return al_fx_add(al_nth(int64_t{2}, e), xa_air_r1_y_headroom(
            al_nth(int64_t{3}, e),
            b,
            nullptr,
            def_m,
            ovf_m,
            idom,
            nb,
            al_fx_sub(d, int64_t{1})
          ));
        }
      }();
      return xa_air_r1_yh_scan(
        al_tail(es),
        b,
        def_m,
        ovf_m,
        idom,
        nb,
        d,
        al_if((h > best), [&]() { return h; }, [&]() { return best; })
      );
    }
  }
}

/// True when `v` has a dominating `(l.lt v y)` at block `b` with proven signed headroom `>= k`.
/// On raw path (`raw-p` true), require `sw(y) <= 61` (never accept `m8-m`-only tagged bounds).
[[nodiscard]] AlVal xa_air_r1_lt_ok_p(auto es, int64_t k, int64_t b, auto raw_p, auto sw_m, auto def_m, auto ovf_m, auto idom, int64_t nb) {
  if (al_is_null(es)) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto vy = al_tail(al_head(es));
    return al_and(
      xa_air_r1_dom_p(al_head(al_head(es)), b, idom, nb),
      [&]() -> AlVal {
        return (((!al_truthy(raw_p)) || (xa_air_r1_op_sw(al_list(al_sym("var"), vy), sw_m) <= int64_t{61})) &&
          ((k == int64_t{1}) ||
            ((!al_truthy(raw_p)) && (xa_air_r1_op_sw(al_list(al_sym("var"), vy), sw_m) <= int64_t{61})) ||
            (xa_air_r1_y_headroom(vy, b, raw_p, def_m, ovf_m, idom, nb, int64_t{3}) >= k)));
      }
    );
  }())) {
    return true;
  } else {
    return xa_air_r1_lt_ok_p(al_tail(es), k, b, raw_p, sw_m, def_m, ovf_m, idom, nb);
  }
}

/// True when `v` is proven `0 <= v < obj_len < 2^56` at block `b` via a dominating single-pred `l.ult` true branch.
// local
[[nodiscard]] AlVal xa_air_r1_ult_dom_p(auto v, int64_t b, auto ult_m, auto idom, int64_t nb) {
  const auto tb = al_get(ult_m, v);
  return al_and((!al_is_null(tb)), [&]() -> AlVal { return xa_air_r1_dom_p(tb, b, idom, nb); });
}

/// Look up an existing dominating `(l.sar v 3)` result before `(b, idx)` without extending live ranges across unrelated blocks.
// local
[[nodiscard]] AlVal xa_air_r1_dom_s3_list(auto es, int64_t b, int64_t idx, auto self_dn, auto ctx) {
  if (al_is_null(es)) {
    return nullptr;
  } else {
    const auto e = al_head(es);
    const auto dn = al_nth(int64_t{0}, e);
    const auto db = al_nth(int64_t{1}, e);
    const auto di = al_nth(int64_t{2}, e);
    const auto idom = al_at_c<4>(ctx);
    const auto nb = al_at_c<6>(ctx);
    const auto buse_m = al_at_c<8>(ctx);
    const auto pred_cnt = al_at_c<9>(ctx);
    const auto dom_ok = al_and(
      (!(al_equal(dn, self_dn))),
      [&]() -> AlVal {
        return al_if((db == b), [&]() { return (di < idx); }, [&]() { return xa_air_r1_dom_p(db, b, idom, nb); });
      }
    );
    const auto near_ok = ((db == b) ||
      (db == int64_t{0}) ||
      al_has(al_get(buse_m, b), dn) ||
      (al_equal(al_get(idom, b), db) && al_equal(al_get(pred_cnt, b), int64_t{1})));
    if (al_truthy(dom_ok) && al_truthy(near_ok)) {
      return dn;
    } else {
      return xa_air_r1_dom_s3_list(al_tail(es), b, idx, self_dn, ctx);
    }
  }
}

/// Look up any strictly dominating `i64` `(l.sar v 3)` result for `cmp` untagging (replaces already-live `v`).
[[nodiscard]] AlVal xa_air_r1_any_dom_s3(auto es, int64_t b, int64_t idx, auto def_m, auto idom, int64_t nb) {
  if (al_is_null(es)) {
    return nullptr;
  } else {
    const auto e = al_head(es);
    const auto dn = al_nth(int64_t{0}, e);
    const auto db = al_nth(int64_t{1}, e);
    const auto di = al_nth(int64_t{2}, e);
    const auto ins = al_get(def_m, dn);
    if ((!al_is_null(ins)) &&
      al_equal(al_str(xa_air_v_param_type(al_head(xa_air_inst_dsts(ins)))), "i64") &&
      al_truthy(al_if((db == b), [&]() { return (di < idx); }, [&]() { return xa_air_r1_dom_p(db, b, idom, nb); }))) {
      return dn;
    } else {
      return xa_air_r1_any_dom_s3(al_tail(es), b, idx, def_m, idom, nb);
    }
  }
}

/// Shorthand lookup of a nearby dominating `(l.sar v 3)` in `ctx`.
// local
[[nodiscard]] AlVal xa_air_r1_dom_s3(auto v, int64_t b, int64_t idx, auto self_dn, auto ctx) {
  return xa_air_r1_dom_s3_list(al_get(al_at_c<3>(ctx), v), b, idx, self_dn, ctx);
}

/// Look up a dominating `(l.sar (l.add bv 8*k1) 3)` with proven `0 <= s1 < obj_len` to reuse via `(l.add s1 (k - k1))`.
// local
[[nodiscard]] AlVal xa_air_r1_dom_s3a_list(auto es, int64_t k, int64_t b, int64_t idx, auto self_dn, auto ctx) {
  if (al_is_null(es)) {
    return nullptr;
  } else {
    const auto e = al_head(es);
    const auto s1 = al_nth(int64_t{0}, e);
    const auto k1 = al_nth(int64_t{1}, e);
    const auto db = al_nth(int64_t{2}, e);
    const auto di = al_nth(int64_t{3}, e);
    const auto dk = al_fx_sub(k, k1);
    const auto dom_ok = al_and(
      (!(al_equal(s1, self_dn))),
      [&]() -> AlVal {
        return al_if((db == b), [&]() { return (di < idx); }, [&]() { return xa_air_r1_dom_p(db, b, al_at_c<4>(ctx), al_at_c<6>(ctx)); });
      }
    );
    if (al_truthy(dom_ok) &&
      (dk >= int64_t{1}) &&
      (dk <= int64_t{16}) &&
      al_truthy(xa_air_r1_ult_dom_p(s1, b, al_at_c<5>(ctx), al_at_c<4>(ctx), al_at_c<6>(ctx)))) {
      return al_list(al_sym("bin"), "l.add", al_list(al_sym("var"), s1), al_list(al_sym("imm"), dk));
    } else {
      return xa_air_r1_dom_s3a_list(al_tail(es), k, b, idx, self_dn, ctx);
    }
  }
}

/// Coefficient `k` when `op` is a linear constant multiple `qv * k` (`l.mul`, `l.shl`, or `l.add`/`l.sub`).
[[nodiscard]] AlVal xa_air_opt_lv_lin_mul(auto op, auto qv, auto cx, int64_t d) {
  const auto r = xa_air_opt_lv_u_res(op, al_at_c<3>(cx), int64_t{0});
  const auto fx = al_at_c<1>(cx);
  if (d > int64_t{4}) {
    return nullptr;
  } else if (al_equal(r, qv)) {
    return int64_t{1};
  } else if (!al_truthy(xa_air_opt_licm_var_p(r))) {
    return nullptr;
  } else {
    return xa_air_opt_lv_lin_mul_op(
      xa_air_opt_loop_def_op(r, fx),
      xa_air_opt_loop_def_args(r, fx),
      qv,
      cx,
      d
    );
  }
}

/// Mutual helper for `xa-air-opt-lv-lin-mul` over binary arithmetic/shift ops.
// local
[[nodiscard]] AlVal xa_air_opt_lv_lin_mul_op(auto iop, auto as, auto qv, auto cx, int64_t d) {
  if (!(xa_list_len(as) == int64_t{2})) {
    return nullptr;
  } else {
    const auto a0 = xa_air_opt_lv_u_res(al_nth(int64_t{0}, as), al_at_c<3>(cx), int64_t{0});
    const auto a1 = xa_air_opt_lv_u_res(al_nth(int64_t{1}, as), al_at_c<3>(cx), int64_t{0});
    const auto c0 = xa_air_opt_lv_i64_const(al_nth(int64_t{0}, as), cx);
    const auto c1 = xa_air_opt_lv_i64_const(al_nth(int64_t{1}, as), cx);
    if (al_equal(iop, "l.mul")) {
      if (al_equal(a0, qv) && al_is_int(c1)) {
        return c1;
      } else if (al_equal(a1, qv) && al_is_int(c0)) {
        return c0;
      } else {
        return nullptr;
      }
    } else if (al_equal(iop, "l.shl")) {
      if (al_equal(a0, qv) && al_is_int(c1) && (c1 >= int64_t{0}) && (c1 <= int64_t{30})) {
        return al_shl(int64_t{1}, c1);
      } else {
        return nullptr;
      }
    } else if (al_equal(iop, "l.add") || al_equal(iop, "l.sub")) {
      const auto k0 = xa_air_opt_lv_lin_mul(al_nth(int64_t{0}, as), qv, cx, al_fx_add(d, int64_t{1}));
      const auto k1 = xa_air_opt_lv_lin_mul(al_nth(int64_t{1}, as), qv, cx, al_fx_add(d, int64_t{1}));
      if (al_is_int(k0) && al_is_int(k1)) {
        if (al_equal(iop, "l.add")) {
          return (k0 + k1);
        } else {
          return (k0 - k1);
        }
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Candidate variable leaf inside a `lin-mul` expression `pr`.
[[nodiscard]] AlVal xa_air_opt_lv_lin_mul_root(auto pr, auto cx, int64_t d) {
  const auto fx = al_at_c<1>(cx);
  const auto pb = al_at_c<3>(cx);
  if ((d > int64_t{4}) || (!al_truthy(xa_air_opt_licm_var_p(pr)))) {
    return nullptr;
  } else {
    const auto iop = xa_air_opt_loop_def_op(pr, fx);
    const auto as = xa_air_opt_loop_def_args(pr, fx);
    if (al_equal(iop, "l.mul") && (xa_list_len(as) == int64_t{2})) {
      return xa_air_opt_lv_u_res(
        al_nth((al_is_int(xa_air_opt_lv_i64_const(al_nth(int64_t{1}, as), cx)) ? int64_t{0} : int64_t{1}), as),
        pb,
        int64_t{0}
      );
    } else if (al_equal(iop, "l.shl") && (xa_list_len(as) == int64_t{2})) {
      return xa_air_opt_lv_u_res(al_nth(int64_t{0}, as), pb, int64_t{0});
    } else if ((al_equal(iop, "l.add") || al_equal(iop, "l.sub")) && (xa_list_len(as) == int64_t{2})) {
      return xa_air_opt_lv_lin_mul_root(
        xa_air_opt_lv_u_res(al_nth(int64_t{0}, as), pb, int64_t{0}),
        cx,
        al_fx_add(d, int64_t{1})
      );
    } else {
      return pr;
    }
  }
}

/// Match 64-bit `trunc_sdiv(x, d)` (`l.sdiv`, `l.mulh` magic multiply, or pow2 shift): returns `(x . d)` or nil.
[[nodiscard]] AlVal xa_air_opt_lv_match_sdiv(auto r, auto cx) {
  const auto fx = al_at_c<1>(cx);
  const auto pb = al_at_c<3>(cx);
  const auto iop = al_if(al_truthy(xa_air_opt_licm_var_p(r)), [&]() { return xa_air_opt_loop_def_op(r, fx); }, [&]() { return ""; });
  const auto as = al_if(al_truthy(xa_air_opt_licm_var_p(r)), [&]() { return xa_air_opt_loop_def_args(r, fx); }, [&]() { return nullptr; });
  if (al_equal(iop, "l.sdiv") && (xa_list_len(as) == int64_t{2})) {
    const auto d = xa_air_opt_lv_i64_const(al_nth(int64_t{1}, as), cx);
    if (al_is_int(d) && (d >= int64_t{2}) && (d <= int64_t{2147483647})) {
      return al_cons(xa_air_opt_lv_u_res(al_nth(int64_t{0}, as), pb, int64_t{0}), d);
    } else {
      return nullptr;
    }
  } else if (al_equal(iop, "l.add") && (xa_list_len(as) == int64_t{2})) {
    const auto a0 = xa_air_opt_lv_u_res(al_nth(int64_t{0}, as), pb, int64_t{0});
    const auto a1 = xa_air_opt_lv_u_res(al_nth(int64_t{1}, as), pb, int64_t{0});
    const auto s0 = al_and(
      xa_air_opt_licm_var_p(a0),
      [&]() -> AlVal {
        return (al_equal(xa_air_opt_loop_def_op(a0, fx), "l.shr") &&
          al_equal(xa_air_opt_lv_i64_const(al_nth(int64_t{1}, xa_air_opt_loop_def_args(a0, fx)), cx), int64_t{63}));
      }
    );
    const auto s1 = al_and(
      xa_air_opt_licm_var_p(a1),
      [&]() -> AlVal {
        return (al_equal(xa_air_opt_loop_def_op(a1, fx), "l.shr") &&
          al_equal(xa_air_opt_lv_i64_const(al_nth(int64_t{1}, xa_air_opt_loop_def_args(a1, fx)), cx), int64_t{63}));
      }
    );
    if (al_truthy(s1)) {
      return xa_air_opt_lv_match_sdiv_mulh(
        a0,
        xa_air_opt_lv_u_res(
          al_nth(int64_t{0}, xa_air_opt_loop_def_args(a1, fx)),
          pb,
          int64_t{0}
        ),
        cx
      );
    } else if (al_truthy(s0)) {
      return xa_air_opt_lv_match_sdiv_mulh(
        a1,
        xa_air_opt_lv_u_res(
          al_nth(int64_t{0}, xa_air_opt_loop_def_args(a0, fx)),
          pb,
          int64_t{0}
        ),
        cx
      );
    } else {
      return nullptr;
    }
  } else if (al_equal(iop, "l.sar") && (xa_list_len(as) == int64_t{2})) {
    const auto k = xa_air_opt_lv_i64_const(al_nth(int64_t{1}, as), cx);
    const auto sum = xa_air_opt_lv_u_res(al_nth(int64_t{0}, as), pb, int64_t{0});
    if (al_is_int(k) &&
      (k >= int64_t{1}) &&
      (k <= int64_t{30}) &&
      al_truthy(xa_air_opt_licm_var_p(sum)) &&
      al_equal(xa_air_opt_loop_def_op(sum, fx), "l.add")) {
      return xa_air_opt_lv_match_sdiv_p2(xa_air_opt_loop_def_args(sum, fx), k, cx);
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Recover and verify constant divisor `d` from the `l.mulh` + opt `l.add x` + opt `l.sar s` half of `trunc_sdiv(x, d)`.
// local
[[nodiscard]] AlVal xa_air_opt_lv_match_sdiv_mulh(auto sh, auto x, auto cx) {
  const auto fx = al_at_c<1>(cx);
  const auto pb = al_at_c<3>(cx);
  const auto sop = al_if(al_truthy(xa_air_opt_licm_var_p(sh)), [&]() { return xa_air_opt_loop_def_op(sh, fx); }, [&]() { return ""; });
  const auto sas = al_if(al_truthy(xa_air_opt_licm_var_p(sh)), [&]() { return xa_air_opt_loop_def_args(sh, fx); }, [&]() { return nullptr; });
  const auto has_s = (al_equal(sop, "l.sar") &&
    (xa_list_len(sas) == int64_t{2}) &&
    al_is_int(xa_air_opt_lv_i64_const(al_nth(int64_t{1}, sas), cx)));
  const auto s = al_if(al_truthy(has_s), [&]() { return xa_air_opt_lv_i64_const(al_nth(int64_t{1}, sas), cx); }, [&]() { return int64_t{0}; });
  const auto mid = al_if(al_truthy(has_s), [&]() { return xa_air_opt_lv_u_res(al_nth(int64_t{0}, sas), pb, int64_t{0}); }, [&]() { return sh; });
  const auto mas = [&]() -> AlVal {
    if (al_truthy(xa_air_opt_licm_var_p(mid)) &&
      al_equal(xa_air_opt_loop_def_op(mid, fx), "l.add")) {
      return xa_air_opt_loop_def_args(mid, fx);
    } else {
      return nullptr;
    }
  }();
  const auto add_x = ((xa_list_len(mas) == int64_t{2}) &&
    (al_equal(xa_air_opt_lv_u_res(al_nth(int64_t{0}, mas), pb, int64_t{0}), x) ||
      al_equal(xa_air_opt_lv_u_res(al_nth(int64_t{1}, mas), pb, int64_t{0}), x)));
  const auto mh = [&]() -> AlVal {
    if (!al_truthy(add_x)) {
      return mid;
    } else if (al_equal(xa_air_opt_lv_u_res(al_nth(int64_t{0}, mas), pb, int64_t{0}), x)) {
      return xa_air_opt_lv_u_res(al_nth(int64_t{1}, mas), pb, int64_t{0});
    } else {
      return xa_air_opt_lv_u_res(al_nth(int64_t{0}, mas), pb, int64_t{0});
    }
  }();
  if (!((s >= int64_t{0}) &&
    (s <= int64_t{62}) &&
    al_truthy(xa_air_opt_licm_var_p(mh)) &&
    al_equal(xa_air_opt_loop_def_op(mh, fx), "l.mulh"))) {
    return nullptr;
  } else {
    const auto ha = xa_air_opt_loop_def_args(mh, fx);
    const auto h0 = xa_air_opt_lv_u_res(al_nth(int64_t{0}, ha), pb, int64_t{0});
    const auto h1 = xa_air_opt_lv_u_res(al_nth(int64_t{1}, ha), pb, int64_t{0});
    const auto ms = [&]() -> AlVal {
      if (al_equal(h0, x)) {
        return xa_air_opt_lv_i64_const(h1, cx);
      } else if (al_equal(h1, x)) {
        return xa_air_opt_lv_i64_const(h0, cx);
      } else {
        return nullptr;
      }
    }();
    if ((!al_is_int(ms)) || (!(al_eq((ms < int64_t{0}), add_x)))) {
      return nullptr;
    } else {
      const auto mu = al_if((ms < int64_t{0}), [&]() { return (ms + al_big_int("18446744073709551616")); }, [&]() { return ms; });
      const auto d = al_if((mu > int64_t{0}), [&]() { return al_div((xa_air_opt_lv_pow2(al_fx_add(int64_t{64}, s), int64_t{1}) + (mu - int64_t{1})), mu); }, [&]() { return int64_t{0}; });
      const auto mg = al_if(((d >= int64_t{3}) && (d <= int64_t{2147483647})), [&]() { return xa_air_opt_sdiv_magic(d); }, [&]() { return nullptr; });
      if (al_is_pair(mg) && (al_head(mg) == s) && (xa_air_opt_i64_wrap(al_tail(mg)) == ms)) {
        return al_cons(x, d);
      } else {
        return nullptr;
      }
    }
  }
}

/// Match power-of-2 `trunc_sdiv(x, 2^k)` sign-rounding addend.
// local
[[nodiscard]] AlVal xa_air_opt_lv_match_sdiv_p2(auto as, int64_t k, auto cx) {
  const auto fx = al_at_c<1>(cx);
  const auto pb = al_at_c<3>(cx);
  const auto a0 = xa_air_opt_lv_u_res(al_nth(int64_t{0}, as), pb, int64_t{0});
  const auto a1 = xa_air_opt_lv_u_res(al_nth(int64_t{1}, as), pb, int64_t{0});
  if (al_truthy(xa_air_opt_lv_sdiv_p2_adj(a1, a0, k, fx, pb, cx))) {
    return al_cons(a0, al_shl(int64_t{1}, k));
  } else if (al_truthy(xa_air_opt_lv_sdiv_p2_adj(a0, a1, k, fx, pb, cx))) {
    return al_cons(a1, al_shl(int64_t{1}, k));
  } else {
    return nullptr;
  }
}

/// True when `adj` is the sign-rounding bias of `trunc_sdiv(x, 2^k)`.
// local
[[nodiscard]] AlVal xa_air_opt_lv_sdiv_p2_adj(auto adj, auto x, int64_t k, auto fx, auto pb, auto cx) {
  if (!(al_truthy(xa_air_opt_licm_var_p(adj)) &&
    al_equal(xa_air_opt_loop_def_op(adj, fx), "l.shr"))) {
    return nullptr;
  } else {
    const auto as = xa_air_opt_loop_def_args(adj, fx);
    const auto sh = xa_air_opt_lv_i64_const(al_nth(int64_t{1}, as), cx);
    const auto in = xa_air_opt_lv_u_res(al_nth(int64_t{0}, as), pb, int64_t{0});
    return al_or(
      ((k == int64_t{1}) && al_equal(sh, int64_t{63}) && al_equal(in, x)),
      [&]() -> AlVal {
        return al_and(
          (k >= int64_t{2}),
          [&]() -> AlVal {
            return al_and(
              al_equal(sh, al_fx_sub(int64_t{64}, k)),
              [&]() -> AlVal {
                return al_and(
                  xa_air_opt_licm_var_p(in),
                  [&]() -> AlVal {
                    return (al_equal(xa_air_opt_loop_def_op(in, fx), "l.sar") &&
                      al_equal(xa_air_opt_lv_u_res(
                        al_nth(int64_t{0}, xa_air_opt_loop_def_args(in, fx)),
                        pb,
                        int64_t{0}
                      ), x) &&
                      al_equal(xa_air_opt_lv_i64_const(al_nth(int64_t{1}, xa_air_opt_loop_def_args(in, fx)), cx), int64_t{63}));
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

/// Match untagged `floor_div(x, d)` = `q_t + ((x - q_t * d) >>s 63)`: returns `(x . d)` or nil.
[[nodiscard]] AlVal xa_air_opt_lv_match_fdiv(auto r, auto cx) {
  const auto fx = al_at_c<1>(cx);
  const auto pb = al_at_c<3>(cx);
  if (!(al_truthy(xa_air_opt_licm_var_p(r)) && al_equal(xa_air_opt_loop_def_op(r, fx), "l.add"))) {
    return nullptr;
  } else {
    const auto as = xa_air_opt_loop_def_args(r, fx);
    const auto a0 = xa_air_opt_lv_u_res(al_nth(int64_t{0}, as), pb, int64_t{0});
    const auto a1 = xa_air_opt_lv_u_res(al_nth(int64_t{1}, as), pb, int64_t{0});
    const auto r1 = xa_air_opt_lv_match_fdiv_pair(a0, a1, cx);
    if (al_truthy(r1)) {
      return r1;
    } else {
      return xa_air_opt_lv_match_fdiv_pair(a1, a0, cx);
    }
  }
}

/// Helper for `xa-air-opt-lv-match-fdiv` testing `(q_t, adj)` in one order.
// local
[[nodiscard]] AlVal xa_air_opt_lv_match_fdiv_pair(auto qt, auto adj, auto cx) {
  const auto fx = al_at_c<1>(cx);
  const auto pb = al_at_c<3>(cx);
  if (!(al_truthy(xa_air_opt_licm_var_p(adj)) &&
    al_equal(xa_air_opt_loop_def_op(adj, fx), "l.sar") &&
    al_equal(xa_air_opt_lv_i64_const(al_nth(int64_t{1}, xa_air_opt_loop_def_args(adj, fx)), cx), int64_t{63}))) {
    return nullptr;
  } else {
    const auto sr = xa_air_opt_lv_match_srem(
      xa_air_opt_lv_u_res(
        al_nth(int64_t{0}, xa_air_opt_loop_def_args(adj, fx)),
        pb,
        int64_t{0}
      ),
      cx
    );
    if (al_is_pair(sr) && al_equal(al_nth(int64_t{2}, sr), qt)) {
      return al_cons(al_nth(int64_t{0}, sr), al_nth(int64_t{1}, sr));
    } else {
      return nullptr;
    }
  }
}

/// Match `floor_mod(x, d)` = `rem + ((rem >>s 63) & d)` or `x - fdiv(x, d) * d`: returns `(x . d)` or nil.
[[nodiscard]] AlVal xa_air_opt_lv_match_fmod(auto r, auto tag_p, auto cx) {
  const auto fx = al_at_c<1>(cx);
  const auto pb = al_at_c<3>(cx);
  const auto iop = al_if(al_truthy(xa_air_opt_licm_var_p(r)), [&]() { return xa_air_opt_loop_def_op(r, fx); }, [&]() { return ""; });
  const auto as = al_if(al_truthy(xa_air_opt_licm_var_p(r)), [&]() { return xa_air_opt_loop_def_args(r, fx); }, [&]() { return nullptr; });
  if ((!al_truthy(tag_p)) && al_equal(iop, "l.add") && (xa_list_len(as) == int64_t{2})) {
    const auto a0 = xa_air_opt_lv_u_res(al_nth(int64_t{0}, as), pb, int64_t{0});
    const auto a1 = xa_air_opt_lv_u_res(al_nth(int64_t{1}, as), pb, int64_t{0});
    const auto m1 = xa_air_opt_lv_match_fmod_pair(a0, a1, cx);
    if (al_truthy(m1)) {
      return m1;
    } else {
      return xa_air_opt_lv_match_fmod_pair(a1, a0, cx);
    }
  } else if (al_equal(iop, "l.sub") && (xa_list_len(as) == int64_t{2})) {
    const auto x = xa_air_opt_lv_u_res(al_nth(int64_t{0}, as), pb, int64_t{0});
    const auto pr = xa_air_opt_lv_u_res(al_nth(int64_t{1}, as), pb, int64_t{0});
    const auto qv0 = xa_air_opt_lv_lin_mul_root(pr, cx, int64_t{0});
    const auto sh3 = al_and(
      tag_p,
      [&]() -> AlVal {
        return al_and(
          xa_air_opt_licm_var_p(qv0),
          [&]() -> AlVal {
            return (al_equal(xa_air_opt_loop_def_op(qv0, fx), "l.shl") &&
              al_equal(xa_air_opt_lv_i64_const(al_nth(int64_t{1}, xa_air_opt_loop_def_args(qv0, fx)), cx), int64_t{3}));
          }
        );
      }
    );
    const auto qv = [&]() -> AlVal {
      if (al_truthy(sh3)) {
        return xa_air_opt_lv_u_res(
          al_nth(int64_t{0}, xa_air_opt_loop_def_args(qv0, fx)),
          pb,
          int64_t{0}
        );
      } else {
        return qv0;
      }
    }();
    const auto fd = al_if(al_is_null(qv), [&]() { return nullptr; }, [&]() { return xa_air_opt_lv_match_fdiv(qv, cx); });
    const auto xm = al_and(
      al_is_pair(fd),
      [&]() -> AlVal {
        return [&]() -> AlVal {
          if (!al_truthy(tag_p)) {
            return al_equal(al_head(fd), x);
          } else {
            return al_or(
              al_and(
                xa_air_opt_licm_var_p(al_head(fd)),
                [&]() -> AlVal {
                  return (al_equal(xa_air_opt_loop_def_op(al_head(fd), fx), "l.sar") &&
                    al_equal(xa_air_opt_lv_i64_const(
                      al_nth(int64_t{1}, xa_air_opt_loop_def_args(al_head(fd), fx)),
                      cx
                    ), int64_t{3}) &&
                    al_equal(xa_air_opt_lv_u_res(
                      al_nth(int64_t{0}, xa_air_opt_loop_def_args(al_head(fd), fx)),
                      pb,
                      int64_t{0}
                    ), x));
                }
              ),
              [&]() -> AlVal {
                return al_and(
                  xa_air_opt_licm_var_p(x),
                  [&]() -> AlVal {
                    return (al_equal(xa_air_opt_loop_def_op(x, fx), "l.shl") &&
                      al_equal(xa_air_opt_lv_i64_const(al_nth(int64_t{1}, xa_air_opt_loop_def_args(x, fx)), cx), int64_t{3}) &&
                      al_equal(xa_air_opt_lv_u_res(al_nth(int64_t{0}, xa_air_opt_loop_def_args(x, fx)), pb, int64_t{0}), al_head(fd)));
                  }
                );
              }
            );
          }
        }();
      }
    );
    const auto want = [&]() -> AlVal {
      if (al_is_pair(fd)) {
        if (al_truthy(tag_p) && (!al_truthy(sh3))) {
          return (int64_t{8} * al_tail(fd));
        } else {
          return al_tail(fd);
        }
      } else {
        return nullptr;
      }
    }();
    if (al_truthy(xm) && al_equal(xa_air_opt_lv_lin_mul(pr, qv0, cx, int64_t{0}), want)) {
      return al_cons(x, al_tail(fd));
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Helper for `xa-air-opt-lv-match-fmod` testing `(rem, (rem >>s 63) & d)` in one order.
// local
[[nodiscard]] AlVal xa_air_opt_lv_match_fmod_pair(auto rem, auto adj, auto cx) {
  const auto fx = al_at_c<1>(cx);
  const auto pb = al_at_c<3>(cx);
  if (!(al_truthy(xa_air_opt_licm_var_p(adj)) &&
    al_equal(xa_air_opt_loop_def_op(adj, fx), "l.and"))) {
    return nullptr;
  } else {
    const auto aa = xa_air_opt_loop_def_args(adj, fx);
    const auto sr = xa_air_opt_lv_match_srem(rem, cx);
    const auto d = al_if(al_is_pair(sr), [&]() { return al_nth(int64_t{1}, sr); }, [&]() { return nullptr; });
    const auto a0 = xa_air_opt_lv_u_res(al_nth(int64_t{0}, aa), pb, int64_t{0});
    const auto a1 = xa_air_opt_lv_u_res(al_nth(int64_t{1}, aa), pb, int64_t{0});
    const auto sgn = [&]() -> AlVal {
      if (al_is_int(d) && al_equal(xa_air_opt_lv_i64_const(a1, cx), d)) {
        return a0;
      } else if (al_is_int(d) && al_equal(xa_air_opt_lv_i64_const(a0, cx), d)) {
        return a1;
      } else {
        return nullptr;
      }
    }();
    if ((!al_is_null(sgn)) &&
      al_truthy(xa_air_opt_licm_var_p(sgn)) &&
      al_equal(xa_air_opt_loop_def_op(sgn, fx), "l.sar") &&
      al_equal(xa_air_opt_lv_u_res(
        al_nth(int64_t{0}, xa_air_opt_loop_def_args(sgn, fx)),
        pb,
        int64_t{0}
      ), rem) &&
      al_equal(xa_air_opt_lv_i64_const(al_nth(int64_t{1}, xa_air_opt_loop_def_args(sgn, fx)), cx), int64_t{63})) {
      return al_cons(al_nth(int64_t{0}, sr), d);
    } else {
      return nullptr;
    }
  }
}

/// Unwrap any nested `'idg` wrappers to get the inner node.
[[nodiscard]] AlVal xa_air_opt_lv_i32_unwrap(auto nd) {
  if (al_is_pair(nd) && al_eq(al_head(nd), al_sym("idg"))) {
    return xa_air_opt_lv_i32_unwrap(al_nth(int64_t{2}, nd));
  } else {
    return nd;
  }
}

/// Interval `(lo . hi)` of `nd` from `ivmap` (falling back to `[-2^31, 2^31-1]`).
[[nodiscard]] AlVal xa_air_opt_lv_i32_get_iv(auto nd, auto ivmap) {
  if (al_is_pair(nd) && al_eq(al_head(nd), al_sym("ic"))) {
    return al_cons(al_nth(int64_t{1}, nd), al_nth(int64_t{1}, nd));
  } else if (al_is_pair(nd) &&
    al_eq(al_head(nd), al_sym("idg")) &&
    (!al_is_null(ivmap)) &&
    al_has(ivmap, al_nth(int64_t{1}, nd))) {
    return al_get(ivmap, al_nth(int64_t{1}, nd));
  } else if ((!al_is_null(ivmap)) && al_has(ivmap, al_cat("iv:", al_str(nd)))) {
    return al_get(ivmap, al_cat("iv:", al_str(nd)));
  } else {
    return al_cons(int64_t{-2147483648}, int64_t{2147483647});
  }
}

/// Deduplicated trace load names in order from load leaves `ls`.
[[nodiscard]] AlVal xa_air_opt_lv_i32_lnames(auto ls, auto acc, auto seen) {
  if (al_is_null(ls)) {
    return al_reverse(acc);
  } else if (al_has(seen, al_nth(int64_t{8}, al_head(ls)))) {
    return xa_air_opt_lv_i32_lnames(al_tail(ls), acc, seen);
  } else {
    return xa_air_opt_lv_i32_lnames(
      al_tail(ls),
      al_cons(al_nth(int64_t{8}, al_head(ls)), acc),
      al_put(seen, al_nth(int64_t{8}, al_head(ls)), true)
    );
  }
}

/// Emit small-range unsigned `floor(x / d)` via `(x * M) >>> k` when exact for `[0, hi]`, else nil.
[[nodiscard]] AlVal xa_air_opt_lv_sv_small_div(auto vx, auto hi, auto d, auto ks, auto vty, auto ms, auto fx) {
  if (al_is_null(ks)) {
    return nullptr;
  } else {
    const auto k = al_head(ks);
    const auto p2 = al_shl(int64_t{1}, k);
    const auto m = al_div((p2 + (d - int64_t{1})), d);
    const auto rem = ((m * d) - p2);
    if (((hi * m) < int64_t{4294967296LL}) && ((hi * rem) < p2)) {
      const auto cm = xa_air_opt_lv_sv_ic(m, vty, ms, fx);
      const auto pr = xa_air_opt_loop_emit(al_tail(cm), "lv_dm", vty, "v.mul", al_list(vx, al_head(cm)), fx);
      return xa_air_opt_loop_emit(
        al_tail(pr),
        "lv_ds",
        vty,
        "v.shr",
        al_list(al_head(pr), al_list(al_sym("imm-i"), k)),
        fx
      );
    } else {
      return xa_air_opt_lv_sv_small_div(vx, hi, d, al_tail(ks), vty, ms, fx);
    }
  }
}

/// True when block `b` has the `loop-header` attribute.
// local
[[nodiscard]] AlVal xa_r8ml_lh_p(auto blk) {
  return xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "loop-header");
}

/// Count loop-header blocks in `blocks[i..n)` (fast O(N) skip gate).
// local
[[nodiscard]] AlVal xa_r8ml_count_lh(std::vector<AlVal> blocks, int64_t i, int64_t n, int64_t c) {
  if (i >= n) {
    return c;
  } else if (al_truthy(xa_r8ml_lh_p(al_vec_ref(blocks, i)))) {
    return xa_r8ml_count_lh(blocks, al_fx_add(i, int64_t{1}), n, al_fx_add(c, int64_t{1}));
  } else {
    return xa_r8ml_count_lh(blocks, al_fx_add(i, int64_t{1}), n, c);
  }
}

/// Collect single-dst `l.sub`/`l.add`/`l.ptr.add` definitions across `blocks[i..n)` into `m`.
// local
[[nodiscard]] AlVal xa_r8ml_defs_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto m) {
  if (i >= n) {
    return m;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto ds = xa_air_inst_dsts(ins);
    const auto op = al_str(xa_air_inst_op(ins));
    if (al_is_pair(ds) &&
      al_is_null(al_tail(ds)) &&
      al_is_null(xa_air_inst_attrs(ins)) &&
      (al_equal(op, "l.sub") ||
        al_equal(op, "l.add") ||
        al_equal(op, "l.ptr.add") ||
        al_equal(op, "l.trunc"))) {
      return xa_r8ml_defs_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        al_put(m, xa_air_v_dst_name(al_head(ds)), ins)
      );
    } else {
      return xa_r8ml_defs_insts(insts, al_fx_add(i, int64_t{1}), n, m);
    }
  }
}

/// Scan all blocks for `xa-r8ml-defs-insts` and compute predecessor counts `pc-m` per block name.
// local
[[nodiscard]] AlVal xa_r8ml_scan_blks(std::vector<AlVal> blocks, int64_t i, int64_t n, auto def_m, auto pc_m) {
  if (i >= n) {
    return al_cons(def_m, pc_m);
  } else {
    const auto blk = al_vec_ref(blocks, i);
    const auto iv = xa_air_blk_insts(blk);
    const auto dm1 = xa_r8ml_defs_insts(iv, int64_t{0}, al_len(iv), def_m);
    const auto tm = xa_air_blk_term(blk);
    const auto pc1 = al_if(al_is_null(tm), [&]() { return pc_m; }, [&]() { return xa_r8ml_count_term_preds(xa_air_term_args(tm), pc_m); });
    return xa_r8ml_scan_blks(blocks, al_fx_add(i, int64_t{1}), n, dm1, pc1);
  }
}

/// Increment predecessor counts for each `blk-ref` target (including `sw-arm` targets) in terminator args `xs`.
// local
[[nodiscard]] AlVal xa_r8ml_count_term_preds(auto xs, auto pc_m) {
  if (al_is_null(xs)) {
    return pc_m;
  } else {
    const auto a = al_head(xs);
    const auto tg = al_if(al_is_pair(a), [&]() { return xa_air_v_op_tag(a); }, [&]() { return nullptr; });
    if (al_eq(tg, al_sym("blk-ref"))) {
      const auto tn = xa_air_v_op_arg1(a);
      return xa_r8ml_count_term_preds(
        al_tail(xs),
        al_put(pc_m, tn, al_fx_add(al_if(al_has(pc_m, tn), [&]() { return al_get(pc_m, tn); }, [&]() { return int64_t{0}; }), int64_t{1}))
      );
    } else if (al_eq(tg, al_sym("sw-arm"))) {
      return xa_r8ml_count_term_preds(al_cons(al_nth(int64_t{2}, a), al_tail(xs)), pc_m);
    } else {
      return xa_r8ml_count_term_preds(al_tail(xs), pc_m);
    }
  }
}

/// True when any operand in worklist `wl` references variable name `vn`.
// local
[[nodiscard]] AlVal xa_r8ml_ops_use_p(auto wl, auto vn) {
  if (al_is_null(wl)) {
    return nullptr;
  } else {
    const auto a = al_head(wl);
    const auto r = al_tail(wl);
    const auto tg = al_if(al_is_pair(a), [&]() { return xa_air_v_op_tag(a); }, [&]() { return nullptr; });
    if (al_eq(tg, al_sym("var")) && al_equal(xa_air_v_op_arg1(a), vn)) {
      return true;
    } else if (al_eq(tg, al_sym("blk-ref"))) {
      return xa_r8ml_ops_use_p(xa_append_fast(xa_air_v_op_arg2(a), r), vn);
    } else if (al_eq(tg, al_sym("sw-arm"))) {
      return xa_r8ml_ops_use_p(al_cons(al_nth(int64_t{2}, a), r), vn);
    } else {
      return xa_r8ml_ops_use_p(r, vn);
    }
  }
}

/// True when variable `vn` is used anywhere in `blocks[i..n)` outside block-name set `skip-m`.
// local
[[nodiscard]] AlVal xa_r8ml_used_outside_p(std::vector<AlVal> blocks, int64_t i, int64_t n, auto skip_m, auto vn) {
  if (i >= n) {
    return nullptr;
  } else {
    const auto blk = al_vec_ref(blocks, i);
    if (al_has(skip_m, xa_air_blk_name(blk))) {
      return xa_r8ml_used_outside_p(blocks, al_fx_add(i, int64_t{1}), n, skip_m, vn);
    } else {
      const auto iv = xa_air_blk_insts(blk);
      const auto tm = xa_air_blk_term(blk);
      const auto hit = al_or(
        xa_r8ml_insts_use_p(iv, int64_t{0}, al_len(iv), vn),
        [&]() -> AlVal {
          return al_and(
            (!al_is_null(tm)),
            [&]() -> AlVal {
              return xa_r8ml_ops_use_p(xa_air_term_args(tm), vn);
            }
          );
        }
      );
      if (al_truthy(hit)) {
        return true;
      } else {
        return xa_r8ml_used_outside_p(blocks, al_fx_add(i, int64_t{1}), n, skip_m, vn);
      }
    }
  }
}

/// True when any instruction in `insts[i..n)` uses variable `vn`.
// local
[[nodiscard]] AlVal xa_r8ml_insts_use_p(std::vector<AlVal> insts, int64_t i, int64_t n, auto vn) {
  if (i >= n) {
    return nullptr;
  } else if (al_truthy(xa_r8ml_ops_use_p(xa_air_inst_args(al_vec_ref(insts, i)), vn))) {
    return true;
  } else {
    return xa_r8ml_insts_use_p(insts, al_fx_add(i, int64_t{1}), n, vn);
  }
}

/// Decode an address `(base-op . disp)` indexed by IV `iv` (scale 1, `0 <= disp <= 65536`) for `l.load`/`l.store`/`l.loadx`/`l.storex`.
// local
[[nodiscard]] AlVal xa_r8ml_addr(auto op, auto args, auto iv, auto ldef_m) {
  if (al_equal(op, "l.loadx") || al_equal(op, "l.storex")) {
    const auto bp = al_nth(int64_t{1}, args);
    const auto ix = al_nth(int64_t{2}, args);
    const auto sc = al_nth(int64_t{3}, args);
    const auto dp = al_nth(int64_t{4}, args);
    if (al_eq(xa_air_v_op_tag(bp), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(ix), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(ix), iv) &&
      al_equal(sc, sexp(al_sym("imm-i"), int64_t{1})) &&
      al_eq(xa_air_v_op_tag(dp), al_sym("imm-i")) &&
      (xa_air_v_op_arg1(dp) >= int64_t{0}) &&
      (xa_air_v_op_arg1(dp) <= int64_t{65536})) {
      return al_cons(bp, xa_air_v_op_arg1(dp));
    } else {
      return nullptr;
    }
  } else if (al_equal(op, "l.load") || al_equal(op, "l.store")) {
    const auto bp = al_nth(int64_t{1}, args);
    const auto of = al_nth(int64_t{2}, args);
    if (al_eq(xa_air_v_op_tag(bp), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(of), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(of), iv)) {
      return al_cons(bp, int64_t{0});
    } else if (al_eq(xa_air_v_op_tag(bp), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(of), al_sym("var")) &&
      al_has(ldef_m, xa_air_v_op_arg1(of))) {
      const auto ai = al_get(ldef_m, xa_air_v_op_arg1(of));
      const auto aa = xa_air_inst_args(ai);
      if (!(al_equal(al_str(xa_air_inst_op(ai)), "l.add"))) {
        return nullptr;
      } else if (al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, aa)), al_sym("var")) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, aa)), iv) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, aa)), al_sym("imm-i")) &&
        (xa_air_v_op_arg1(al_nth(int64_t{1}, aa)) >= int64_t{0}) &&
        (xa_air_v_op_arg1(al_nth(int64_t{1}, aa)) <= int64_t{65536})) {
        return al_cons(bp, xa_air_v_op_arg1(al_nth(int64_t{1}, aa)));
      } else if (al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, aa)), al_sym("var")) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, aa)), iv) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, aa)), al_sym("imm-i")) &&
        (xa_air_v_op_arg1(al_nth(int64_t{0}, aa)) >= int64_t{0}) &&
        (xa_air_v_op_arg1(al_nth(int64_t{0}, aa)) <= int64_t{65536})) {
        return al_cons(bp, xa_air_v_op_arg1(al_nth(int64_t{0}, aa)));
      } else {
        return nullptr;
      }
    } else if (al_eq(xa_air_v_op_tag(bp), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(of), al_sym("imm-i")) &&
      (xa_air_v_op_arg1(of) >= int64_t{0}) &&
      (xa_air_v_op_arg1(of) <= int64_t{65536}) &&
      al_has(ldef_m, xa_air_v_op_arg1(bp))) {
      const auto pi = al_get(ldef_m, xa_air_v_op_arg1(bp));
      const auto pa = xa_air_inst_args(pi);
      if (al_equal(al_str(xa_air_inst_op(pi)), "l.ptr.add") &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, pa)), al_sym("var")) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, pa)), al_sym("var")) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, pa)), iv)) {
        return al_cons(al_nth(int64_t{0}, pa), xa_air_v_op_arg1(of));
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

/// Match header `blk` of an 8-byte loop `(wh ((iv i64)) ... (br c wb (exit iv)))` returning `(list iv N wb-nm exit-bref step-var)` or nil.
/// Recognizes both `(l.le iv (l.sub N 8))` and `(l.le (l.add iv 8) N)`.
// local
[[nodiscard]] AlVal xa_r8ml_match_qhdr(auto blk, auto def_m) {
  const auto ps = xa_air_blk_params(blk);
  const auto tm = xa_air_blk_term(blk);
  const auto iv = xa_air_blk_insts(blk);
  const auto ni = al_len(iv);
  if (!(al_truthy(xa_r8ml_lh_p(blk)) &&
    al_is_pair(ps) &&
    al_is_null(al_tail(ps)) &&
    al_equal(al_str(xa_air_v_param_type(al_head(ps))), "i64") &&
    (!al_is_null(tm)) &&
    al_equal(al_str(xa_air_term_op(tm)), "br") &&
    (ni >= int64_t{1}) &&
    (ni <= int64_t{2}))) {
    return nullptr;
  } else {
    const auto pnm = xa_air_v_param_name(al_head(ps));
    const auto targs = xa_air_term_args(tm);
    const auto c_op = al_nth(int64_t{0}, targs);
    const auto tb = al_nth(int64_t{1}, targs);
    const auto fb = al_nth(int64_t{2}, targs);
    const auto ci = al_vec_ref(iv, al_fx_sub(ni, int64_t{1}));
    const auto cds = xa_air_inst_dsts(ci);
    const auto cas = xa_air_inst_args(ci);
    if (!(al_eq(xa_air_v_op_tag(c_op), al_sym("var")) &&
      al_is_pair(cds) &&
      al_is_null(al_tail(cds)) &&
      al_equal(xa_air_v_dst_name(al_head(cds)), xa_air_v_op_arg1(c_op)) &&
      al_equal(al_str(xa_air_inst_op(ci)), "l.le") &&
      al_is_null(xa_air_v_op_arg2(tb)) &&
      al_equal(xa_air_v_op_arg2(fb), al_list(al_list(al_sym("var"), pnm))))) {
      return nullptr;
    } else {
      const auto c0 = al_nth(int64_t{0}, cas);
      const auto c1 = al_nth(int64_t{1}, cas);
      if ((ni == int64_t{1}) &&
        al_eq(xa_air_v_op_tag(c0), al_sym("var")) &&
        al_equal(xa_air_v_op_arg1(c0), pnm) &&
        al_eq(xa_air_v_op_tag(c1), al_sym("imm-i")) &&
        al_is_int(xa_air_v_op_arg1(c1)) &&
        (!al_is_f64(xa_air_v_op_arg1(c1))) &&
        (xa_air_v_op_arg1(c1) >= int64_t{0}) &&
        (xa_air_v_op_arg1(c1) <= int64_t{2147483639})) {
        return al_list(
          pnm,
          al_list(al_sym("imm-i"), (xa_air_v_op_arg1(c1) + int64_t{8})),
          xa_air_v_op_arg1(tb),
          fb,
          nullptr
        );
      } else if ((ni == int64_t{1}) &&
        al_eq(xa_air_v_op_tag(c0), al_sym("var")) &&
        al_equal(xa_air_v_op_arg1(c0), pnm) &&
        al_eq(xa_air_v_op_tag(c1), al_sym("var")) &&
        al_has(def_m, xa_air_v_op_arg1(c1))) {
        const auto si = al_get(def_m, xa_air_v_op_arg1(c1));
        const auto sa = xa_air_inst_args(si);
        if (al_equal(al_str(xa_air_inst_op(si)), "l.sub") &&
          al_equal(al_nth(int64_t{1}, sa), sexp(al_sym("imm-i"), int64_t{8}))) {
          return al_list(pnm, al_nth(int64_t{0}, sa), xa_air_v_op_arg1(tb), fb, nullptr);
        } else {
          return nullptr;
        }
      } else if (ni == int64_t{2}) {
        const auto a0 = al_at_c<0>(iv);
        const auto a0d = xa_air_inst_dsts(a0);
        const auto a0a = xa_air_inst_args(a0);
        if (al_equal(al_str(xa_air_inst_op(a0)), "l.add") &&
          al_is_pair(a0d) &&
          al_is_null(al_tail(a0d)) &&
          al_eq(xa_air_v_op_tag(c0), al_sym("var")) &&
          al_equal(xa_air_v_op_arg1(c0), xa_air_v_dst_name(al_head(a0d))) &&
          ((al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a0a)), al_sym("var")) &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a0a)), pnm) &&
              al_equal(al_nth(int64_t{1}, a0a), sexp(al_sym("imm-i"), int64_t{8}))) ||
            (al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a0a)), al_sym("var")) &&
              al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, a0a)), pnm) &&
              al_equal(al_nth(int64_t{0}, a0a), sexp(al_sym("imm-i"), int64_t{8}))))) {
          return al_list(pnm, c1, xa_air_v_op_arg1(tb), fb, xa_air_v_dst_name(al_head(a0d)));
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    }
  }
}

/// Match header `blk` of a 1-byte tail loop `(wh ((jv i64)) (l.lt jv N) (br c wb exit))`, returning `(list jv wb-nm exit-bref)` or nil.
// local
[[nodiscard]] AlVal xa_r8ml_match_bhdr(auto blk, auto want_n) {
  const auto ps = xa_air_blk_params(blk);
  const auto tm = xa_air_blk_term(blk);
  const auto iv = xa_air_blk_insts(blk);
  if (!(al_truthy(xa_r8ml_lh_p(blk)) &&
    al_is_pair(ps) &&
    al_is_null(al_tail(ps)) &&
    al_equal(al_str(xa_air_v_param_type(al_head(ps))), "i64") &&
    (!al_is_null(tm)) &&
    al_equal(al_str(xa_air_term_op(tm)), "br") &&
    (al_len(iv) == int64_t{1}))) {
    return nullptr;
  } else {
    const auto pnm = xa_air_v_param_name(al_head(ps));
    const auto targs = xa_air_term_args(tm);
    const auto ci = al_at_c<0>(iv);
    const auto cds = xa_air_inst_dsts(ci);
    const auto cas = xa_air_inst_args(ci);
    if (al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, targs)), al_sym("var")) &&
      al_is_pair(cds) &&
      al_is_null(al_tail(cds)) &&
      al_equal(xa_air_v_dst_name(al_head(cds)), xa_air_v_op_arg1(al_nth(int64_t{0}, targs))) &&
      al_equal(al_str(xa_air_inst_op(ci)), "l.lt") &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, cas)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, cas)), pnm) &&
      al_equal(al_nth(int64_t{1}, cas), want_n) &&
      al_is_null(xa_air_v_op_arg2(al_nth(int64_t{1}, targs)))) {
      return al_list(pnm, xa_air_v_op_arg1(al_nth(int64_t{1}, targs)), al_nth(int64_t{2}, targs));
    } else {
      return nullptr;
    }
  }
}

/// Inspect a single copy-loop body `blk` of width `mty` (`"i64"` / `"i8"`) and stride `step`: returns `(list src dsrc dst ddst)` or nil.
// local
[[nodiscard]] AlVal xa_r8ml_match_copy_body(auto blk, auto hdr_nm, auto iv, auto mty, int64_t step) {
  const auto tm = xa_air_blk_term(blk);
  const auto insts = xa_air_blk_insts(blk);
  if (!(al_is_null(xa_air_blk_params(blk)) &&
    (!al_is_null(tm)) &&
    al_equal(al_str(xa_air_term_op(tm)), "jump"))) {
    return nullptr;
  } else {
    const auto jb = al_nth(int64_t{0}, xa_air_term_args(tm));
    const auto ja = xa_air_v_op_arg2(jb);
    const auto ldef = xa_r8ml_defs_insts(insts, int64_t{0}, al_len(insts), AlMap{});
    if (!(al_equal(xa_air_v_op_arg1(jb), hdr_nm) &&
      al_is_pair(ja) &&
      al_is_null(al_tail(ja)) &&
      al_eq(xa_air_v_op_tag(al_head(ja)), al_sym("var")) &&
      al_has(ldef, xa_air_v_op_arg1(al_head(ja))))) {
      return nullptr;
    } else {
      const auto si = al_get(ldef, xa_air_v_op_arg1(al_head(ja)));
      const auto sa = xa_air_inst_args(si);
      const auto step_ok = (al_equal(al_str(xa_air_inst_op(si)), "l.add") &&
        ((al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, sa)), al_sym("var")) &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, sa)), iv) &&
            al_equal(al_nth(int64_t{1}, sa), al_list(al_sym("imm-i"), step))) ||
          (al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, sa)), al_sym("var")) &&
            al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, sa)), iv) &&
            al_equal(al_nth(int64_t{0}, sa), al_list(al_sym("imm-i"), step)))));
      if (!al_truthy(step_ok)) {
        return nullptr;
      } else {
        return xa_r8ml_scan_copy_body(
          insts,
          int64_t{0},
          al_len(insts),
          iv,
          mty,
          ldef,
          nullptr,
          nullptr
        );
      }
    }
  }
}

/// Walk instructions of a copy body: allow pure `l.add`/`l.ptr.add`, one `mty` load, and one `mty` store of that load.
// local
[[nodiscard]] AlVal xa_r8ml_scan_copy_body(std::vector<AlVal> insts, int64_t i, int64_t n, auto iv, auto mty, auto ldef, auto ld_info, auto st_info) {
  if (i >= n) {
    if ((!al_is_null(ld_info)) && (!al_is_null(st_info))) {
      return al_list(
        al_nth(int64_t{1}, ld_info),
        al_nth(int64_t{2}, ld_info),
        al_head(st_info),
        al_tail(st_info)
      );
    } else {
      return nullptr;
    }
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto as = xa_air_inst_args(ins);
    const auto ds = xa_air_inst_dsts(ins);
    if (!al_is_null(xa_air_inst_attrs(ins))) {
      return nullptr;
    } else if (al_equal(op, "l.add") || al_equal(op, "l.ptr.add")) {
      return xa_r8ml_scan_copy_body(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        iv,
        mty,
        ldef,
        ld_info,
        st_info
      );
    } else if ((al_equal(op, "l.load") || al_equal(op, "l.loadx")) &&
      al_is_null(ld_info) &&
      al_is_null(st_info) &&
      al_is_pair(ds) &&
      al_is_null(al_tail(ds)) &&
      al_equal(al_str(xa_air_v_param_type(al_head(ds))), mty)) {
      const auto ad = xa_r8ml_addr(op, as, iv, ldef);
      if (al_is_null(ad)) {
        return nullptr;
      } else {
        return xa_r8ml_scan_copy_body(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          iv,
          mty,
          ldef,
          al_list(xa_air_v_dst_name(al_head(ds)), al_head(ad), al_tail(ad)),
          nullptr
        );
      }
    } else if ((al_equal(op, "l.store") || al_equal(op, "l.storex")) &&
      (!al_is_null(ld_info)) &&
      al_is_null(st_info) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("imm-type")) &&
      al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, as))), mty)) {
      const auto vop = al_if(al_equal(op, "l.store"), [&]() { return al_nth(int64_t{3}, as); }, [&]() { return al_nth(int64_t{5}, as); });
      const auto ad = xa_r8ml_addr(op, as, iv, ldef);
      if ((!al_is_null(ad)) &&
        al_eq(xa_air_v_op_tag(vop), al_sym("var")) &&
        al_equal(xa_air_v_op_arg1(vop), al_nth(int64_t{0}, ld_info))) {
        return xa_r8ml_scan_copy_body(insts, al_fx_add(i, int64_t{1}), n, iv, mty, ldef, ld_info, ad);
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// True when operand `v` is constant zero (either `(imm-i 0)` or `l.trunc` of `(imm-i 0)` in `ldef`).
// local
[[nodiscard]] AlVal xa_r8ml_zero_val_p(auto v, auto ldef) {
  if (al_equal(v, sexp(al_sym("imm-i"), int64_t{0}))) {
    return true;
  } else if (al_eq(xa_air_v_op_tag(v), al_sym("var")) && al_has(ldef, xa_air_v_op_arg1(v))) {
    const auto ti = al_get(ldef, xa_air_v_op_arg1(v));
    return (al_equal(al_str(xa_air_inst_op(ti)), "l.trunc") &&
      al_equal(al_nth(int64_t{1}, xa_air_inst_args(ti)), sexp(al_sym("imm-i"), int64_t{0})));
  } else {
    return nullptr;
  }
}

/// Inspect a single zero-fill loop body `blk` of width `mty` and stride `step`: returns `(dst-op . disp)` or nil.
// local
[[nodiscard]] AlVal xa_r8ml_match_zero_body(auto blk, auto hdr_nm, auto iv, auto mty, int64_t step, auto hdr_step_var) {
  const auto tm = xa_air_blk_term(blk);
  const auto insts = xa_air_blk_insts(blk);
  if (!(al_is_null(xa_air_blk_params(blk)) &&
    (!al_is_null(tm)) &&
    al_equal(al_str(xa_air_term_op(tm)), "jump"))) {
    return nullptr;
  } else {
    const auto jb = al_nth(int64_t{0}, xa_air_term_args(tm));
    const auto ja = xa_air_v_op_arg2(jb);
    const auto ldef = xa_r8ml_defs_insts(insts, int64_t{0}, al_len(insts), AlMap{});
    if (!(al_equal(xa_air_v_op_arg1(jb), hdr_nm) &&
      al_is_pair(ja) &&
      al_is_null(al_tail(ja)) &&
      al_eq(xa_air_v_op_tag(al_head(ja)), al_sym("var")))) {
      return nullptr;
    } else {
      const auto jnm = xa_air_v_op_arg1(al_head(ja));
      const auto step_ok = al_or(
        ((!al_is_null(hdr_step_var)) && al_equal(jnm, hdr_step_var)),
        [&]() -> AlVal {
          return al_and(
            al_has(ldef, jnm),
            [&]() -> AlVal {
              return [&]() -> AlVal {
                const auto si = al_get(ldef, jnm);
                const auto sa = xa_air_inst_args(si);
                return (al_equal(al_str(xa_air_inst_op(si)), "l.add") &&
                  ((al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, sa)), al_sym("var")) &&
                      al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, sa)), iv) &&
                      al_equal(al_nth(int64_t{1}, sa), al_list(al_sym("imm-i"), step))) ||
                    (al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, sa)), al_sym("var")) &&
                      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, sa)), iv) &&
                      al_equal(al_nth(int64_t{0}, sa), al_list(al_sym("imm-i"), step)))));
              }();
            }
          );
        }
      );
      if (!al_truthy(step_ok)) {
        return nullptr;
      } else {
        return xa_r8ml_scan_zero_body(insts, int64_t{0}, al_len(insts), iv, mty, ldef, nullptr);
      }
    }
  }
}

/// Walk instructions of a zero-fill body: allow pure `l.add`/`l.ptr.add`/`l.trunc` and one `mty` zero store.
// local
[[nodiscard]] AlVal xa_r8ml_scan_zero_body(std::vector<AlVal> insts, int64_t i, int64_t n, auto iv, auto mty, auto ldef, auto st_info) {
  if (i >= n) {
    return st_info;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto as = xa_air_inst_args(ins);
    if (!al_is_null(xa_air_inst_attrs(ins))) {
      return nullptr;
    } else if (al_equal(op, "l.add") || al_equal(op, "l.ptr.add") || al_equal(op, "l.trunc")) {
      return xa_r8ml_scan_zero_body(insts, al_fx_add(i, int64_t{1}), n, iv, mty, ldef, st_info);
    } else if ((al_equal(op, "l.store") || al_equal(op, "l.storex")) &&
      al_is_null(st_info) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("imm-type")) &&
      al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, as))), mty)) {
      const auto vop = al_if(al_equal(op, "l.store"), [&]() { return al_nth(int64_t{3}, as); }, [&]() { return al_nth(int64_t{5}, as); });
      const auto ad = xa_r8ml_addr(op, as, iv, ldef);
      if ((!al_is_null(ad)) &&
        (al_tail(ad) == int64_t{0}) &&
        al_truthy(xa_r8ml_zero_val_p(vop, ldef))) {
        return xa_r8ml_scan_zero_body(insts, al_fx_add(i, int64_t{1}), n, iv, mty, ldef, ad);
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// Safe predecessor-count lookup in `pc-m`, returning 0 for unreachable blocks absent from `pc-m`.
// local
[[nodiscard]] AlVal xa_r8ml_pc(auto pc_m, auto bn) {
  if (al_has(pc_m, bn)) {
    return al_get(pc_m, bn);
  } else {
    return int64_t{0};
  }
}

/// Redirect a single `blk-ref` to `old-nm` (with optional `want-zero-p` match) to `new-nm`.
// local
[[nodiscard]] AlVal xa_r8ml_redir_bref(auto opnd, auto old_nm, auto new_nm, auto want_zero_p) {
  if (al_is_pair(opnd) &&
    al_eq(xa_air_v_op_tag(opnd), al_sym("blk-ref")) &&
    al_equal(xa_air_v_op_arg1(opnd), old_nm)) {
    if (al_truthy(want_zero_p) &&
      (!(al_equal(xa_air_v_op_arg2(opnd), sexp(sexp(al_sym("imm-i"), int64_t{0})))))) {
      return opnd;
    } else {
      return al_list(
        al_sym("blk-ref"),
        new_nm,
        al_if(al_truthy(want_zero_p), [&]() { return nullptr; }, [&]() { return xa_air_v_op_arg2(opnd); })
      );
    }
  } else {
    return opnd;
  }
}

/// Redirect every non-backedge `blk-ref` (including inside `sw-arm`) to `old-nm` to `new-nm`.
// local
[[nodiscard]] AlVal xa_r8ml_redir_op(auto opnd, auto old_nm, auto new_nm, auto want_zero_p) {
  if (al_is_pair(opnd) && al_eq(xa_air_v_op_tag(opnd), al_sym("sw-arm"))) {
    return al_list(
      al_sym("sw-arm"),
      al_nth(int64_t{1}, opnd),
      xa_r8ml_redir_bref(al_nth(int64_t{2}, opnd), old_nm, new_nm, want_zero_p)
    );
  } else {
    return xa_r8ml_redir_bref(opnd, old_nm, new_nm, want_zero_p);
  }
}

/// Apply `xa-r8ml-redir-op` across a terminator's argument list.
// local
[[nodiscard]] AlVal xa_r8ml_redir_args(auto xs, auto old_nm, auto new_nm, auto want_zero_p, auto acc) {
  if (al_is_null(xs)) {
    return al_reverse(acc);
  } else {
    return xa_r8ml_redir_args(
      al_tail(xs),
      old_nm,
      new_nm,
      want_zero_p,
      al_cons(xa_r8ml_redir_op(al_head(xs), old_nm, new_nm, want_zero_p), acc)
    );
  }
}

/// Rewrite non-backedge terminators in `blocks[i..n)` (skipping `skip-nm`) targeting `old-nm` -> `new-nm`.
// local
[[nodiscard]] AlVal xa_r8ml_redir_blks(std::vector<AlVal> blocks, int64_t i, int64_t n, auto skip_nm, auto old_nm, auto new_nm, auto want_zero_p, auto acc) {
  if (i >= n) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    const auto blk = al_vec_ref(blocks, i);
    const auto bn = xa_air_blk_name(blk);
    const auto tm = xa_air_blk_term(blk);
    if (al_equal(bn, skip_nm) || al_is_null(tm)) {
      return xa_r8ml_redir_blks(
        blocks,
        al_fx_add(i, int64_t{1}),
        n,
        skip_nm,
        old_nm,
        new_nm,
        want_zero_p,
        al_cons(blk, acc)
      );
    } else {
      const auto nargs = xa_r8ml_redir_args(xa_air_term_args(tm), old_nm, new_nm, want_zero_p, nullptr);
      return xa_r8ml_redir_blks(
        blocks,
        al_fx_add(i, int64_t{1}),
        n,
        skip_nm,
        old_nm,
        new_nm,
        want_zero_p,
        al_cons(xa_air_mk_blk(
          xa_air_blk_id(blk),
          bn,
          xa_air_blk_params(blk),
          xa_air_blk_insts(blk),
          xa_air_mk_term(xa_air_term_op(tm), nargs, xa_air_term_src(tm), xa_air_term_attrs(tm)),
          xa_air_blk_attrs(blk)
        ), acc)
      );
    }
  }
}

/// Stamp `"cold"` on block `idx` (when absent) so x86-64 block layout places fast paths as straight-line fallthroughs.
// local
[[nodiscard]] AlVal xa_r8ml_mark_cold(std::vector<AlVal> blocks, int64_t idx) {
  const auto b = al_vec_ref(blocks, idx);
  const auto at = xa_air_blk_attrs(b);
  if (al_truthy(xa_air_v_has_attr_p(at, "cold"))) {
    return blocks;
  } else {
    return al_vec_set(blocks, idx, xa_air_mk_blk(
      xa_air_blk_id(b),
      xa_air_blk_name(b),
      xa_air_blk_params(b),
      xa_air_blk_insts(b),
      xa_air_blk_term(b),
      al_cons("cold", at)
    ));
  }
}

/// Replace `(l.le iv old-lim)` in `wh_q` (`idx`) with `(l.le iv new-lim)` defined in the cold fallback preheader `fb`,
/// preserving exact signed semantics while freeing `old-lim`'s register on the fast path so the leaf stays frame-free.
// local
[[nodiscard]] AlVal xa_r8ml_rebind_qhdr(std::vector<AlVal> blocks, int64_t idx, auto iv, auto new_lim) {
  const auto b = al_vec_ref(blocks, idx);
  const auto insts = xa_air_blk_insts(b);
  if (!(al_len(insts) == int64_t{1})) {
    return blocks;
  } else {
    const auto ci = al_at_c<0>(insts);
    const auto i1 = xa_air_mk_inst(
      xa_air_inst_dsts(ci),
      "l.le",
      al_list(al_list(al_sym("var"), iv), al_list(al_sym("var"), new_lim)),
      xa_air_inst_facts(ci),
      xa_air_inst_src(ci),
      xa_air_inst_attrs(ci)
    );
    return al_vec_set(blocks, idx, xa_air_mk_blk(
      xa_air_blk_id(b),
      xa_air_blk_name(b),
      xa_air_blk_params(b),
      xa_air_list_to_vec(al_list(i1)),
      xa_air_blk_term(b),
      xa_air_blk_attrs(b)
    ));
  }
}

/// Emit non-overlapping tail-first copy instructions for exact constant `16 <= C <= 64` (tail remainder first, then 16B
/// chunks down to offset 0, hiding store-buffer drain latency on freshly written buffer heads).
// local
[[nodiscard]] AlVal xa_r8ml_const_copy_tail(auto src, int64_t dsrc, auto dst, int64_t ddst, int64_t off, int64_t rem, auto pfx, int64_t k, auto acc) {
  if (rem <= int64_t{0}) {
    return acc;
  } else {
    const auto w = [&]() -> AlVal {
      if (rem >= int64_t{8}) {
        return int64_t{8};
      } else if (rem >= int64_t{4}) {
        return int64_t{4};
      } else if (rem >= int64_t{2}) {
        return int64_t{2};
      } else {
        return int64_t{1};
      }
    }();
    const auto mty = [&]() -> AlVal {
      if (w == int64_t{8}) {
        return "i64";
      } else if (w == int64_t{4}) {
        return "i32";
      } else if (w == int64_t{2}) {
        return "i16";
      } else {
        return "i8";
      }
    }();
    const auto vn = al_cat(pfx, al_cat("t", al_str(k)));
    const auto ld = xa_air_mk_inst(
      al_list(al_list(vn, mty)),
      "l.load",
      al_list(
        al_list(al_sym("imm-type"), mty),
        src,
        al_list(al_sym("imm-i"), al_fx_add(dsrc, off))
      ),
      nullptr,
      nullptr,
      nullptr
    );
    const auto st = xa_air_mk_inst(
      nullptr,
      "l.store",
      al_list(
        al_list(al_sym("imm-type"), mty),
        dst,
        al_list(al_sym("imm-i"), al_fx_add(ddst, off)),
        al_list(al_sym("var"), vn)
      ),
      nullptr,
      nullptr,
      nullptr
    );
    return xa_r8ml_const_copy_tail(
      src,
      dsrc,
      dst,
      ddst,
      al_fx_add(off, w),
      al_fx_sub(rem, w),
      pfx,
      al_fx_add(k, int64_t{1}),
      al_cons(st, al_cons(ld, acc))
    );
  }
}

/// Emit 16-byte SIMD copy chunks in descending order `off = hi16, hi16 - 16, ..., 0`.
// local
[[nodiscard]] AlVal xa_r8ml_const_copy_v16(auto src, int64_t dsrc, auto dst, int64_t ddst, int64_t off, auto pfx, int64_t k, auto acc) {
  if (off < int64_t{0}) {
    return al_reverse(acc);
  } else {
    const auto vt = al_list(al_sym("vec"), "i8", int64_t{16});
    const auto it = al_list(al_sym("imm-type"), vt);
    const auto vn = al_cat(pfx, al_cat("v", al_str(k)));
    const auto ld = xa_air_mk_inst(
      al_list(al_list(vn, vt)),
      "v.load",
      al_list(it, src, al_list(al_sym("imm-i"), al_fx_add(dsrc, off))),
      nullptr,
      nullptr,
      nullptr
    );
    const auto st = xa_air_mk_inst(
      nullptr,
      "v.store",
      al_list(
        it,
        dst,
        al_list(al_sym("imm-i"), al_fx_add(ddst, off)),
        al_list(al_sym("var"), vn)
      ),
      nullptr,
      nullptr,
      nullptr
    );
    return xa_r8ml_const_copy_v16(
      src,
      dsrc,
      dst,
      ddst,
      al_fx_sub(off, int64_t{16}),
      pfx,
      al_fx_add(k, int64_t{1}),
      al_cons(st, al_cons(ld, acc))
    );
  }
}

/// Build blocks for a disjoint-guarded 16-byte SIMD copy: exact non-overlapping tail-first chunks for constant
/// `16 <= N <= 64`, else general tail-first 16B SIMD + overlapping head/tail for runtime `N >= 16`.
// local
[[nodiscard]] AlVal xa_r8ml_build_copy_blks(auto tag, auto n_op, auto src, auto dsrc, auto dst, auto ddst, auto wh_q_nm, auto exit_bref, [[maybe_unused]] auto valtbl) {
  const auto p = al_cat("mlc", al_str(tag), "_");
  const auto const_n = [&]() -> AlVal {
    if (al_eq(xa_air_v_op_tag(n_op), al_sym("imm-i")) &&
      al_is_int(xa_air_v_op_arg1(n_op)) &&
      (!al_is_f64(xa_air_v_op_arg1(n_op))) &&
      (xa_air_v_op_arg1(n_op) >= int64_t{16}) &&
      (xa_air_v_op_arg1(n_op) <= int64_t{64})) {
      return xa_air_v_op_arg1(n_op);
    } else {
      return nullptr;
    }
  }();
  const auto vt = al_list(al_sym("vec"), "i8", int64_t{16});
  const auto it = al_list(al_sym("imm-type"), vt);
  const auto bn_chk = al_cat(p, "chk");
  const auto bn_al = al_cat(p, "al");
  const auto bn_vi = al_cat(p, "vi");
  const auto bn_v16 = al_cat(p, "v16");
  const auto bn_tl = al_cat(p, "tl");
  const auto bn_fb = al_cat(p, "fb");
  const auto v_n16 = al_cat(p, "n16");
  const auto v_cn = al_cat(p, "cn");
  const auto v_sp = al_cat(p, "sp");
  const auto v_dp = al_cat(p, "dp");
  const auto v_si = al_cat(p, "si");
  const auto v_di = al_cat(p, "di");
  const auto v_df = al_cat(p, "df");
  const auto v_kd = al_cat(p, "kd");
  const auto v_sh = al_cat(p, "sh");
  const auto v_nm1 = al_cat(p, "nm1");
  const auto v_sn = al_cat(p, "sn");
  const auto v_dj = al_cat(p, "dj");
  const auto v_v0 = al_cat(p, "v0");
  const auto v_c32 = al_cat(p, "c32");
  const auto v_lm = al_cat(p, "lm");
  const auto v_vi = al_cat(p, "vi");
  const auto v_vl = al_cat(p, "vl");
  const auto v_vi1 = al_cat(p, "vi1");
  const auto v_cv = al_cat(p, "cv");
  const auto v_vt = al_cat(p, "vt");
  const auto fb = al_list(al_sym("blk-ref"), bn_fb, nullptr);
  const auto sp_op = al_if((dsrc == int64_t{0}), [&]() { return src; }, [&]() { return al_list(al_sym("var"), v_sp); });
  const auto dp_op = al_if((ddst == int64_t{0}), [&]() { return dst; }, [&]() { return al_list(al_sym("var"), v_dp); });
  const auto dk = al_fx_sub(al_fx_sub(ddst, dsrc), int64_t{1});
  const auto b_fb = xa_air_mk_blk(
    int64_t{0},
    bn_fb,
    nullptr,
    xa_air_list_to_vec(
      al_list(
        xa_air_mk_inst(
          al_list(al_list(v_lm, "i64")),
          "l.sub",
          al_list(n_op, sexp(al_sym("imm-i"), int64_t{8})),
          nullptr,
          nullptr,
          nullptr
        )
      )
    ),
    xa_air_mk_term(
      "jump",
      al_list(al_list(al_sym("blk-ref"), wh_q_nm, sexp(sexp(al_sym("imm-i"), int64_t{0})))),
      nullptr,
      nullptr
    ),
    al_list("cold")
  );
  if (!al_is_null(const_n)) {
    const auto rem = (const_n & int64_t{15});
    const auto c16 = al_fx_sub(const_n, rem);
    const auto b_al = xa_air_mk_blk(
      int64_t{0},
      bn_al,
      nullptr,
      xa_air_list_to_vec(
        al_list(
          xa_air_mk_inst(
            al_list(al_list(v_di, "i64")),
            "l.ptr.to.i64",
            al_list(dst),
            nullptr,
            nullptr,
            nullptr
          ),
          xa_air_mk_inst(
            al_list(al_list(v_si, "i64")),
            "l.ptr.to.i64",
            al_list(src),
            nullptr,
            nullptr,
            nullptr
          ),
          xa_air_mk_inst(
            al_list(al_list(v_df, "i64")),
            "l.sub",
            al_list(al_list(al_sym("var"), v_di), al_list(al_sym("var"), v_si)),
            nullptr,
            nullptr,
            nullptr
          ),
          xa_air_mk_inst(
            al_list(al_list(v_sh, "i64")),
            "l.add",
            al_list(al_list(al_sym("var"), v_df), al_list(al_sym("imm-i"), al_fx_add(const_n, dk))),
            nullptr,
            nullptr,
            nullptr
          ),
          xa_air_mk_inst(
            al_list(al_list(v_dj, "b1")),
            "l.ule",
            al_list(
              al_list(al_sym("var"), v_sh),
              al_list(al_sym("imm-i"), al_fx_mul(int64_t{2}, al_fx_sub(const_n, int64_t{1})))
            ),
            nullptr,
            nullptr,
            nullptr
          )
        )
      ),
      xa_air_mk_term(
        "br",
        al_list(al_list(al_sym("var"), v_dj), fb, al_list(al_sym("blk-ref"), bn_vi, nullptr)),
        nullptr,
        nullptr
      ),
      nullptr
    );
    const auto tis = xa_r8ml_const_copy_tail(
      src,
      al_narrow<int64_t>(dsrc),
      dst,
      al_narrow<int64_t>(ddst),
      c16,
      rem,
      p,
      int64_t{0},
      nullptr
    );
    const auto vis = xa_r8ml_const_copy_v16(
      src,
      al_narrow<int64_t>(dsrc),
      dst,
      al_narrow<int64_t>(ddst),
      al_fx_sub(c16, int64_t{16}),
      p,
      int64_t{0},
      tis
    );
    const auto b_vi = xa_air_mk_blk(
      int64_t{0},
      bn_vi,
      nullptr,
      xa_air_list_to_vec(vis),
      xa_air_mk_term("jump", al_list(exit_bref), nullptr, nullptr),
      nullptr
    );
    return al_list(bn_al, v_lm, al_list(b_al, b_vi, b_fb));
  } else {
    const auto b_chk = xa_air_mk_blk(
      int64_t{0},
      bn_chk,
      nullptr,
      xa_air_list_to_vec(
        al_list(
          xa_air_mk_inst(
            al_list(al_list(v_cn, "b1")),
            "l.lt",
            al_list(n_op, sexp(al_sym("imm-i"), int64_t{16})),
            nullptr,
            nullptr,
            nullptr
          )
        )
      ),
      xa_air_mk_term(
        "br",
        al_list(
          al_list(al_sym("var"), v_cn),
          fb,
          al_list(al_sym("blk-ref"), al_cat(p, "hi"), nullptr)
        ),
        nullptr,
        nullptr
      ),
      nullptr
    );
    const auto b_hi = xa_air_mk_blk(
      int64_t{0},
      al_cat(p, "hi"),
      nullptr,
      xa_air_list_to_vec(
        al_list(
          xa_air_mk_inst(
            al_list(al_list(al_cat(p, "ch"), "b1")),
            "l.gt",
            al_list(n_op, sexp(al_sym("imm-i"), int64_t{2147483647})),
            nullptr,
            nullptr,
            nullptr
          )
        )
      ),
      xa_air_mk_term(
        "br",
        al_list(
          al_list(al_sym("var"), al_cat(p, "ch")),
          fb,
          al_list(al_sym("blk-ref"), bn_al, nullptr)
        ),
        nullptr,
        nullptr
      ),
      nullptr
    );
    const auto b_al = xa_air_mk_blk(
      int64_t{0},
      bn_al,
      nullptr,
      xa_air_list_to_vec(
        al_list(
          xa_air_mk_inst(
            al_list(al_list(v_di, "i64")),
            "l.ptr.to.i64",
            al_list(dst),
            nullptr,
            nullptr,
            nullptr
          ),
          xa_air_mk_inst(
            al_list(al_list(v_si, "i64")),
            "l.ptr.to.i64",
            al_list(src),
            nullptr,
            nullptr,
            nullptr
          ),
          xa_air_mk_inst(
            al_list(al_list(v_df, "i64")),
            "l.sub",
            al_list(al_list(al_sym("var"), v_di), al_list(al_sym("var"), v_si)),
            nullptr,
            nullptr,
            nullptr
          ),
          xa_air_mk_inst(
            al_list(al_list(v_kd, "i64")),
            "l.add",
            al_list(n_op, al_list(al_sym("imm-i"), dk)),
            nullptr,
            nullptr,
            nullptr
          ),
          xa_air_mk_inst(
            al_list(al_list(v_sh, "i64")),
            "l.add",
            al_list(al_list(al_sym("var"), v_df), al_list(al_sym("var"), v_kd)),
            nullptr,
            nullptr,
            nullptr
          ),
          xa_air_mk_inst(
            al_list(al_list(v_nm1, "i64")),
            "l.sub",
            al_list(n_op, sexp(al_sym("imm-i"), int64_t{1})),
            nullptr,
            nullptr,
            nullptr
          ),
          xa_air_mk_inst(
            al_list(al_list(v_sn, "i64")),
            "l.shl",
            al_list(al_list(al_sym("var"), v_nm1), sexp(al_sym("imm-i"), int64_t{1})),
            nullptr,
            nullptr,
            nullptr
          ),
          xa_air_mk_inst(
            al_list(al_list(v_dj, "b1")),
            "l.ule",
            al_list(al_list(al_sym("var"), v_sh), al_list(al_sym("var"), v_sn)),
            nullptr,
            nullptr,
            nullptr
          )
        )
      ),
      xa_air_mk_term(
        "br",
        al_list(al_list(al_sym("var"), v_dj), fb, al_list(al_sym("blk-ref"), bn_vi, nullptr)),
        nullptr,
        nullptr
      ),
      nullptr
    );
    const auto vi_is0 = al_list(
      xa_air_mk_inst(
        al_list(al_list(v_n16, "i64")),
        "l.sub",
        al_list(n_op, sexp(al_sym("imm-i"), int64_t{16})),
        nullptr,
        nullptr,
        nullptr
      ),
      xa_air_mk_inst(
        al_list(al_list(v_vt, vt)),
        "v.load",
        al_list(it, sp_op, al_list(al_sym("var"), v_n16)),
        nullptr,
        nullptr,
        nullptr
      ),
      xa_air_mk_inst(
        nullptr,
        "v.store",
        al_list(it, dp_op, al_list(al_sym("var"), v_n16), al_list(al_sym("var"), v_vt)),
        nullptr,
        nullptr,
        nullptr
      ),
      xa_air_mk_inst(
        al_list(al_list(v_c32, "b1")),
        "l.gt",
        al_list(al_list(al_sym("var"), v_n16), sexp(al_sym("imm-i"), int64_t{16})),
        nullptr,
        nullptr,
        nullptr
      )
    );
    const auto vi_is1 = [&]() -> AlVal {
      if (ddst == int64_t{0}) {
        return vi_is0;
      } else {
        return al_cons(xa_air_mk_inst(
          al_list(al_list(v_dp, "ptr")),
          "l.ptr.add",
          al_list(dst, al_list(al_sym("imm-i"), ddst)),
          nullptr,
          nullptr,
          nullptr
        ), vi_is0);
      }
    }();
    const auto vi_is2 = [&]() -> AlVal {
      if (dsrc == int64_t{0}) {
        return vi_is1;
      } else {
        return al_cons(xa_air_mk_inst(
          al_list(al_list(v_sp, "ptr")),
          "l.ptr.add",
          al_list(src, al_list(al_sym("imm-i"), dsrc)),
          nullptr,
          nullptr,
          nullptr
        ), vi_is1);
      }
    }();
    const auto bn_v2 = al_cat(p, "v2");
    const auto v_v2 = al_cat(p, "v2");
    const auto v_c48 = al_cat(p, "c48");
    const auto b_vi = xa_air_mk_blk(
      int64_t{0},
      bn_vi,
      nullptr,
      xa_air_list_to_vec(vi_is2),
      xa_air_mk_term(
        "br",
        al_list(
          al_list(al_sym("var"), v_c32),
          al_list(al_sym("blk-ref"), bn_v2, nullptr),
          al_list(al_sym("blk-ref"), bn_tl, nullptr)
        ),
        nullptr,
        nullptr
      ),
      nullptr
    );
    const auto b_v2 = xa_air_mk_blk(
      int64_t{0},
      bn_v2,
      nullptr,
      xa_air_list_to_vec(
        al_list(
          xa_air_mk_inst(
            al_list(al_list(v_v2, vt)),
            "v.load",
            al_list(it, sp_op, sexp(al_sym("imm-i"), int64_t{16})),
            nullptr,
            nullptr,
            nullptr
          ),
          xa_air_mk_inst(
            nullptr,
            "v.store",
            al_list(it, dp_op, sexp(al_sym("imm-i"), int64_t{16}), al_list(al_sym("var"), v_v2)),
            nullptr,
            nullptr,
            nullptr
          ),
          xa_air_mk_inst(
            al_list(al_list(v_c48, "b1")),
            "l.gt",
            al_list(al_list(al_sym("var"), v_n16), sexp(al_sym("imm-i"), int64_t{32})),
            nullptr,
            nullptr,
            nullptr
          )
        )
      ),
      xa_air_mk_term(
        "br",
        al_list(
          al_list(al_sym("var"), v_c48),
          al_list(al_sym("blk-ref"), bn_v16, sexp(sexp(al_sym("imm-i"), int64_t{32}))),
          al_list(al_sym("blk-ref"), bn_tl, nullptr)
        ),
        nullptr,
        nullptr
      ),
      nullptr
    );
    const auto b_v16 = xa_air_mk_blk(
      int64_t{0},
      bn_v16,
      al_list(al_list(v_vi, "i64")),
      xa_air_list_to_vec(
        al_list(
          xa_air_mk_inst(
            al_list(al_list(v_vl, vt)),
            "v.load",
            al_list(it, sp_op, al_list(al_sym("var"), v_vi)),
            nullptr,
            nullptr,
            nullptr
          ),
          xa_air_mk_inst(
            nullptr,
            "v.store",
            al_list(it, dp_op, al_list(al_sym("var"), v_vi), al_list(al_sym("var"), v_vl)),
            nullptr,
            nullptr,
            nullptr
          ),
          xa_air_mk_inst(
            al_list(al_list(v_vi1, "i64")),
            "l.add",
            al_list(al_list(al_sym("var"), v_vi), sexp(al_sym("imm-i"), int64_t{16})),
            nullptr,
            nullptr,
            nullptr
          ),
          xa_air_mk_inst(
            al_list(al_list(v_cv, "b1")),
            "l.lt",
            al_list(al_list(al_sym("var"), v_vi1), al_list(al_sym("var"), v_n16)),
            nullptr,
            nullptr,
            nullptr
          )
        )
      ),
      xa_air_mk_term(
        "br",
        al_list(
          al_list(al_sym("var"), v_cv),
          al_list(al_sym("blk-ref"), bn_v16, al_list(al_list(al_sym("var"), v_vi1))),
          al_list(al_sym("blk-ref"), bn_tl, nullptr)
        ),
        nullptr,
        nullptr
      ),
      al_list("loop-header", "cold")
    );
    const auto b_tl = xa_air_mk_blk(
      int64_t{0},
      bn_tl,
      nullptr,
      xa_air_list_to_vec(
        al_list(
          xa_air_mk_inst(
            al_list(al_list(v_v0, vt)),
            "v.load",
            al_list(it, sp_op, sexp(al_sym("imm-i"), int64_t{0})),
            nullptr,
            nullptr,
            nullptr
          ),
          xa_air_mk_inst(
            nullptr,
            "v.store",
            al_list(it, dp_op, sexp(al_sym("imm-i"), int64_t{0}), al_list(al_sym("var"), v_v0)),
            nullptr,
            nullptr,
            nullptr
          )
        )
      ),
      xa_air_mk_term("jump", al_list(exit_bref), nullptr, nullptr),
      nullptr
    );
    return al_list(bn_chk, v_lm, al_list(b_chk, b_hi, b_al, b_vi, b_v2, b_v16, b_tl, b_fb));
  }
}

/// Emit exact non-overlapping zero stores for constant range `[off, off + rem)` (`1 <= rem <= 64`).
// local
[[nodiscard]] AlVal xa_r8ml_const_zero_insts(auto dst, int64_t off, int64_t rem, auto pfx, int64_t k, auto acc) {
  if (rem <= int64_t{0}) {
    return al_reverse(acc);
  } else {
    const auto w = [&]() -> AlVal {
      if (rem >= int64_t{8}) {
        return int64_t{8};
      } else if (rem >= int64_t{4}) {
        return int64_t{4};
      } else if (rem >= int64_t{2}) {
        return int64_t{2};
      } else {
        return int64_t{1};
      }
    }();
    const auto mty = [&]() -> AlVal {
      if (w == int64_t{8}) {
        return "i64";
      } else if (w == int64_t{4}) {
        return "i32";
      } else if (w == int64_t{2}) {
        return "i16";
      } else {
        return "i8";
      }
    }();
    const auto vn = al_cat(pfx, al_cat("z", al_str(k)));
    const auto acc1 = [&]() -> AlVal {
      if (w == int64_t{8}) {
        return al_cons(xa_air_mk_inst(
          nullptr,
          "l.store",
          al_list(
            sexp(al_sym("imm-type"), "i64"),
            dst,
            al_list(al_sym("imm-i"), off),
            sexp(al_sym("imm-i"), int64_t{0})
          ),
          nullptr,
          nullptr,
          nullptr
        ), acc);
      } else {
        return al_cons(xa_air_mk_inst(
          nullptr,
          "l.store",
          al_list(
            al_list(al_sym("imm-type"), mty),
            dst,
            al_list(al_sym("imm-i"), off),
            al_list(al_sym("var"), vn)
          ),
          nullptr,
          nullptr,
          nullptr
        ), al_cons(xa_air_mk_inst(
          al_list(al_list(vn, mty)),
          "l.trunc",
          al_list(al_list(al_sym("imm-type"), mty), sexp(al_sym("imm-i"), int64_t{0})),
          nullptr,
          nullptr,
          nullptr
        ), acc));
      }
    }();
    return xa_r8ml_const_zero_insts(
      dst,
      al_fx_add(off, w),
      al_fx_sub(rem, w),
      pfx,
      al_fx_add(k, int64_t{1}),
      acc1
    );
  }
}

/// Return the unique constant `imm-i` entry argument passed into `hq-nm` across all non-backedge preds, or nil.
// local
[[nodiscard]] AlVal xa_r8ml_const_entry_arg(std::vector<AlVal> blocks, int64_t i, int64_t n, auto skip_nm, auto hq_nm, auto found) {
  if (i >= n) {
    if (al_eq(found, al_sym("none"))) {
      return nullptr;
    } else {
      return found;
    }
  } else {
    const auto blk = al_vec_ref(blocks, i);
    const auto tm = xa_air_blk_term(blk);
    if (al_equal(xa_air_blk_name(blk), skip_nm) || al_is_null(tm)) {
      return xa_r8ml_const_entry_arg(blocks, al_fx_add(i, int64_t{1}), n, skip_nm, hq_nm, found);
    } else {
      const auto nf = xa_r8ml_const_entry_in_args(xa_air_term_args(tm), hq_nm, found);
      if (al_is_null(nf)) {
        return nullptr;
      } else {
        return xa_r8ml_const_entry_arg(blocks, al_fx_add(i, int64_t{1}), n, skip_nm, hq_nm, nf);
      }
    }
  }
}

/// Scan terminator args `xs` (including `sw-arm` targets) for `(blk-ref hq-nm ((imm-i C)))` consistency.
// local
[[nodiscard]] AlVal xa_r8ml_const_entry_in_args(auto xs, auto hq_nm, auto found) {
  if (al_is_null(xs)) {
    return found;
  } else {
    const auto a = al_head(xs);
    const auto tg = al_if(al_is_pair(a), [&]() { return xa_air_v_op_tag(a); }, [&]() { return nullptr; });
    if (al_eq(tg, al_sym("blk-ref")) && al_equal(xa_air_v_op_arg1(a), hq_nm)) {
      const auto ea = xa_air_v_op_arg2(a);
      if (al_is_pair(ea) &&
        al_is_null(al_tail(ea)) &&
        al_eq(xa_air_v_op_tag(al_head(ea)), al_sym("imm-i")) &&
        al_is_int(xa_air_v_op_arg1(al_head(ea))) &&
        (!al_is_f64(xa_air_v_op_arg1(al_head(ea))))) {
        const auto v = xa_air_v_op_arg1(al_head(ea));
        if (al_eq(found, al_sym("none")) || (found == v)) {
          return xa_r8ml_const_entry_in_args(al_tail(xs), hq_nm, v);
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    } else if (al_eq(tg, al_sym("sw-arm"))) {
      return xa_r8ml_const_entry_in_args(al_cons(al_nth(int64_t{2}, a), al_tail(xs)), hq_nm, found);
    } else {
      return xa_r8ml_const_entry_in_args(al_tail(xs), hq_nm, found);
    }
  }
}

/// Build blocks for overlapping 8B/4B/2B/1B + 16B SIMD zero-fill; returns `(cons entry-nm new-blks)`.
/// For constant `16 <= N <= 2^31-1`, tests `(zk - (N - 16)) u<= 8` first in one branch for the hot `8..16`B tail.
// local
[[nodiscard]] AlVal xa_r8ml_build_zero_blks(auto tag, auto n_op, auto dst, auto wh_zq_nm, auto exit_bref) {
  const auto p = al_cat("mlz", al_str(tag), "_");
  const auto vt = al_list(al_sym("vec"), "i8", int64_t{16});
  const auto it = al_list(al_sym("imm-type"), vt);
  const auto const_n = [&]() -> AlVal {
    if (al_eq(xa_air_v_op_tag(n_op), al_sym("imm-i")) &&
      al_is_int(xa_air_v_op_arg1(n_op)) &&
      (!al_is_f64(xa_air_v_op_arg1(n_op))) &&
      (xa_air_v_op_arg1(n_op) >= int64_t{16}) &&
      (xa_air_v_op_arg1(n_op) <= int64_t{2147483647})) {
      return xa_air_v_op_arg1(n_op);
    } else {
      return nullptr;
    }
  }();
  const auto bn_fast = al_cat(p, "f8");
  const auto bn_chk = al_cat(p, "chk");
  const auto bn_rem = al_cat(p, "rem");
  const auto bn_ge8 = al_cat(p, "ge8");
  const auto bn_816 = al_cat(p, "816");
  const auto bn_big = al_cat(p, "big");
  const auto bn_vi = al_cat(p, "vi");
  const auto bn_v16 = al_cat(p, "v16");
  const auto bn_vtl = al_cat(p, "vtl");
  const auto bn_lt8 = al_cat(p, "lt8");
  const auto bn_17 = al_cat(p, "17");
  const auto bn_47 = al_cat(p, "47");
  const auto bn_13 = al_cat(p, "13");
  const auto bn_23 = al_cat(p, "23");
  const auto bn_1 = al_cat(p, "1");
  const auto v_zk = al_cat(p, "zk");
  const auto v_cd = al_cat(p, "cd");
  const auto v_rm = al_cat(p, "rm");
  const auto v_g8 = al_cat(p, "g8");
  const auto v_l16 = al_cat(p, "l16");
  const auto v_fsub = al_cat(p, "fs");
  const auto v_fok = al_cat(p, "fo");
  const auto v_n8 = al_cat(p, "n8");
  const auto v_ok = al_cat(p, "ok");
  const auto v_vz = al_cat(p, "vz");
  const auto v_n16 = al_cat(p, "n16");
  const auto v_zi = al_cat(p, "zi");
  const auto v_zi1 = al_cat(p, "zi1");
  const auto v_cz = al_cat(p, "cz");
  const auto v_ng = al_cat(p, "ng");
  const auto v_g4 = al_cat(p, "g4");
  const auto v_z32 = al_cat(p, "z32");
  const auto v_n4 = al_cat(p, "n4");
  const auto v_g2 = al_cat(p, "g2");
  const auto v_z16 = al_cat(p, "z16");
  const auto v_n2 = al_cat(p, "n2");
  const auto v_z8 = al_cat(p, "z8");
  const auto fb = al_list(al_sym("blk-ref"), wh_zq_nm, al_list(al_list(al_sym("var"), v_zk)));
  const auto jex = xa_air_mk_term("jump", al_list(exit_bref), nullptr, nullptr);
  const auto b_fast = [&]() -> AlVal {
    if (al_is_null(const_n)) {
      return nullptr;
    } else {
      return xa_air_mk_blk(
        int64_t{0},
        bn_fast,
        al_list(al_list(v_zk, "i64")),
        xa_air_list_to_vec(
          al_list(
            xa_air_mk_inst(
              al_list(al_list(v_fsub, "i64")),
              "l.sub",
              al_list(
                al_list(al_sym("var"), v_zk),
                al_list(al_sym("imm-i"), al_fx_sub(const_n, int64_t{16}))
              ),
              nullptr,
              nullptr,
              nullptr
            ),
            xa_air_mk_inst(
              al_list(al_list(v_fok, "b1")),
              "l.ule",
              al_list(al_list(al_sym("var"), v_fsub), sexp(al_sym("imm-i"), int64_t{8})),
              nullptr,
              nullptr,
              nullptr
            )
          )
        ),
        xa_air_mk_term(
          "br",
          al_list(
            al_list(al_sym("var"), v_fok),
            al_list(al_sym("blk-ref"), bn_816, nullptr),
            al_list(al_sym("blk-ref"), bn_chk, nullptr)
          ),
          nullptr,
          nullptr
        ),
        nullptr
      );
    }
  }();
  const auto b_chk = xa_air_mk_blk(
    int64_t{0},
    bn_chk,
    al_if(al_is_null(const_n), [&]() { return al_list(al_list(v_zk, "i64")); }, [&]() { return nullptr; }),
    xa_air_list_to_vec(
      al_list(
        xa_air_mk_inst(
          al_list(al_list(v_cd, "b1")),
          "l.ge",
          al_list(al_list(al_sym("var"), v_zk), n_op),
          nullptr,
          nullptr,
          nullptr
        )
      )
    ),
    xa_air_mk_term(
      "br",
      al_list(
        al_list(al_sym("var"), v_cd),
        exit_bref,
        al_list(al_sym("blk-ref"), bn_rem, nullptr)
      ),
      nullptr,
      nullptr
    ),
    al_if(al_is_null(const_n), [&]() { return nullptr; }, [&]() { return al_list("cold"); })
  );
  const auto b_rem = xa_air_mk_blk(
    int64_t{0},
    bn_rem,
    nullptr,
    xa_air_list_to_vec(
      al_list(
        xa_air_mk_inst(
          al_list(al_list(v_rm, "i64")),
          "l.sub",
          al_list(n_op, al_list(al_sym("var"), v_zk)),
          nullptr,
          nullptr,
          nullptr
        ),
        xa_air_mk_inst(
          al_list(al_list(v_g8, "b1")),
          "l.ge",
          al_list(al_list(al_sym("var"), v_rm), sexp(al_sym("imm-i"), int64_t{8})),
          nullptr,
          nullptr,
          nullptr
        )
      )
    ),
    xa_air_mk_term(
      "br",
      al_list(
        al_list(al_sym("var"), v_g8),
        al_list(al_sym("blk-ref"), bn_ge8, nullptr),
        al_list(al_sym("blk-ref"), bn_lt8, nullptr)
      ),
      nullptr,
      nullptr
    ),
    al_if(al_is_null(const_n), [&]() { return nullptr; }, [&]() { return al_list("cold"); })
  );
  const auto b_ge8 = xa_air_mk_blk(
    int64_t{0},
    bn_ge8,
    nullptr,
    xa_air_list_to_vec(
      al_list(
        xa_air_mk_inst(
          al_list(al_list(v_l16, "b1")),
          "l.ule",
          al_list(al_list(al_sym("var"), v_rm), sexp(al_sym("imm-i"), int64_t{16})),
          nullptr,
          nullptr,
          nullptr
        )
      )
    ),
    xa_air_mk_term(
      "br",
      al_list(
        al_list(al_sym("var"), v_l16),
        al_list(al_sym("blk-ref"), bn_816, nullptr),
        al_list(al_sym("blk-ref"), bn_big, nullptr)
      ),
      nullptr,
      nullptr
    ),
    al_if(al_is_null(const_n), [&]() { return nullptr; }, [&]() { return al_list("cold"); })
  );
  const auto b_816 = xa_air_mk_blk(
    int64_t{0},
    bn_816,
    nullptr,
    xa_air_list_to_vec(
      al_list(
        xa_air_mk_inst(
          nullptr,
          "l.store",
          al_list(
            sexp(al_sym("imm-type"), "i64"),
            dst,
            al_list(al_sym("var"), v_zk),
            sexp(al_sym("imm-i"), int64_t{0})
          ),
          nullptr,
          nullptr,
          nullptr
        ),
        xa_air_mk_inst(
          al_list(al_list(v_n8, "i64")),
          "l.sub",
          al_list(n_op, sexp(al_sym("imm-i"), int64_t{8})),
          nullptr,
          nullptr,
          nullptr
        ),
        xa_air_mk_inst(
          nullptr,
          "l.store",
          al_list(
            sexp(al_sym("imm-type"), "i64"),
            dst,
            al_list(al_sym("var"), v_n8),
            sexp(al_sym("imm-i"), int64_t{0})
          ),
          nullptr,
          nullptr,
          nullptr
        )
      )
    ),
    jex,
    nullptr
  );
  const auto b_big = xa_air_mk_blk(
    int64_t{0},
    bn_big,
    nullptr,
    xa_air_list_to_vec(
      al_list(
        xa_air_mk_inst(
          al_list(al_list(v_ok, "b1")),
          "l.ule",
          al_list(al_list(al_sym("var"), v_rm), sexp(al_sym("imm-i"), int64_t{2147483631})),
          nullptr,
          nullptr,
          nullptr
        )
      )
    ),
    xa_air_mk_term(
      "br",
      al_list(al_list(al_sym("var"), v_ok), al_list(al_sym("blk-ref"), bn_vi, nullptr), fb),
      nullptr,
      nullptr
    ),
    al_list("cold")
  );
  const auto b_vi = xa_air_mk_blk(
    int64_t{0},
    bn_vi,
    nullptr,
    xa_air_list_to_vec(
      al_list(
        xa_air_mk_inst(
          al_list(al_list(v_vz, vt)),
          "v.broadcast",
          al_list(it, sexp(al_sym("imm-i"), int64_t{0})),
          nullptr,
          nullptr,
          nullptr
        ),
        xa_air_mk_inst(
          al_list(al_list(v_n16, "i64")),
          "l.sub",
          al_list(n_op, sexp(al_sym("imm-i"), int64_t{16})),
          nullptr,
          nullptr,
          nullptr
        )
      )
    ),
    xa_air_mk_term(
      "jump",
      al_list(al_list(al_sym("blk-ref"), bn_v16, al_list(al_list(al_sym("var"), v_zk)))),
      nullptr,
      nullptr
    ),
    al_list("cold")
  );
  const auto b_v16 = xa_air_mk_blk(
    int64_t{0},
    bn_v16,
    al_list(al_list(v_zi, "i64")),
    xa_air_list_to_vec(
      al_list(
        xa_air_mk_inst(
          nullptr,
          "v.store",
          al_list(it, dst, al_list(al_sym("var"), v_zi), al_list(al_sym("var"), v_vz)),
          nullptr,
          nullptr,
          nullptr
        ),
        xa_air_mk_inst(
          al_list(al_list(v_zi1, "i64")),
          "l.add",
          al_list(al_list(al_sym("var"), v_zi), sexp(al_sym("imm-i"), int64_t{16})),
          nullptr,
          nullptr,
          nullptr
        ),
        xa_air_mk_inst(
          al_list(al_list(v_cz, "b1")),
          "l.le",
          al_list(al_list(al_sym("var"), v_zi1), al_list(al_sym("var"), v_n16)),
          nullptr,
          nullptr,
          nullptr
        )
      )
    ),
    xa_air_mk_term(
      "br",
      al_list(
        al_list(al_sym("var"), v_cz),
        al_list(al_sym("blk-ref"), bn_v16, al_list(al_list(al_sym("var"), v_zi1))),
        al_list(al_sym("blk-ref"), bn_vtl, nullptr)
      ),
      nullptr,
      nullptr
    ),
    al_list("loop-header", "cold")
  );
  const auto b_vtl = xa_air_mk_blk(
    int64_t{0},
    bn_vtl,
    nullptr,
    xa_air_list_to_vec(
      al_list(
        xa_air_mk_inst(
          nullptr,
          "v.store",
          al_list(it, dst, al_list(al_sym("var"), v_n16), al_list(al_sym("var"), v_vz)),
          nullptr,
          nullptr,
          nullptr
        )
      )
    ),
    jex,
    al_list("cold")
  );
  const auto b_lt8 = xa_air_mk_blk(
    int64_t{0},
    bn_lt8,
    nullptr,
    xa_air_list_to_vec(
      al_list(
        xa_air_mk_inst(
          al_list(al_list(v_ng, "b1")),
          "l.le",
          al_list(al_list(al_sym("var"), v_rm), sexp(al_sym("imm-i"), int64_t{0})),
          nullptr,
          nullptr,
          nullptr
        )
      )
    ),
    xa_air_mk_term(
      "br",
      al_list(al_list(al_sym("var"), v_ng), fb, al_list(al_sym("blk-ref"), bn_17, nullptr)),
      nullptr,
      nullptr
    ),
    al_list("cold")
  );
  const auto b_17 = xa_air_mk_blk(
    int64_t{0},
    bn_17,
    nullptr,
    xa_air_list_to_vec(
      al_list(
        xa_air_mk_inst(
          al_list(al_list(v_g4, "b1")),
          "l.ge",
          al_list(al_list(al_sym("var"), v_rm), sexp(al_sym("imm-i"), int64_t{4})),
          nullptr,
          nullptr,
          nullptr
        )
      )
    ),
    xa_air_mk_term(
      "br",
      al_list(
        al_list(al_sym("var"), v_g4),
        al_list(al_sym("blk-ref"), bn_47, nullptr),
        al_list(al_sym("blk-ref"), bn_13, nullptr)
      ),
      nullptr,
      nullptr
    ),
    al_list("cold")
  );
  const auto b_47 = xa_air_mk_blk(
    int64_t{0},
    bn_47,
    nullptr,
    xa_air_list_to_vec(
      al_list(
        xa_air_mk_inst(
          al_list(al_list(v_z32, "i32")),
          "l.trunc",
          sexp(sexp(al_sym("imm-type"), "i32"), sexp(al_sym("imm-i"), int64_t{0})),
          nullptr,
          nullptr,
          nullptr
        ),
        xa_air_mk_inst(
          nullptr,
          "l.store",
          al_list(
            sexp(al_sym("imm-type"), "i32"),
            dst,
            al_list(al_sym("var"), v_zk),
            al_list(al_sym("var"), v_z32)
          ),
          nullptr,
          nullptr,
          nullptr
        ),
        xa_air_mk_inst(
          al_list(al_list(v_n4, "i64")),
          "l.sub",
          al_list(n_op, sexp(al_sym("imm-i"), int64_t{4})),
          nullptr,
          nullptr,
          nullptr
        ),
        xa_air_mk_inst(
          nullptr,
          "l.store",
          al_list(
            sexp(al_sym("imm-type"), "i32"),
            dst,
            al_list(al_sym("var"), v_n4),
            al_list(al_sym("var"), v_z32)
          ),
          nullptr,
          nullptr,
          nullptr
        )
      )
    ),
    jex,
    al_list("cold")
  );
  const auto b_13 = xa_air_mk_blk(
    int64_t{0},
    bn_13,
    nullptr,
    xa_air_list_to_vec(
      al_list(
        xa_air_mk_inst(
          al_list(al_list(v_g2, "b1")),
          "l.ge",
          al_list(al_list(al_sym("var"), v_rm), sexp(al_sym("imm-i"), int64_t{2})),
          nullptr,
          nullptr,
          nullptr
        )
      )
    ),
    xa_air_mk_term(
      "br",
      al_list(
        al_list(al_sym("var"), v_g2),
        al_list(al_sym("blk-ref"), bn_23, nullptr),
        al_list(al_sym("blk-ref"), bn_1, nullptr)
      ),
      nullptr,
      nullptr
    ),
    al_list("cold")
  );
  const auto b_23 = xa_air_mk_blk(
    int64_t{0},
    bn_23,
    nullptr,
    xa_air_list_to_vec(
      al_list(
        xa_air_mk_inst(
          al_list(al_list(v_z16, "i16")),
          "l.trunc",
          sexp(sexp(al_sym("imm-type"), "i16"), sexp(al_sym("imm-i"), int64_t{0})),
          nullptr,
          nullptr,
          nullptr
        ),
        xa_air_mk_inst(
          nullptr,
          "l.store",
          al_list(
            sexp(al_sym("imm-type"), "i16"),
            dst,
            al_list(al_sym("var"), v_zk),
            al_list(al_sym("var"), v_z16)
          ),
          nullptr,
          nullptr,
          nullptr
        ),
        xa_air_mk_inst(
          al_list(al_list(v_n2, "i64")),
          "l.sub",
          al_list(n_op, sexp(al_sym("imm-i"), int64_t{2})),
          nullptr,
          nullptr,
          nullptr
        ),
        xa_air_mk_inst(
          nullptr,
          "l.store",
          al_list(
            sexp(al_sym("imm-type"), "i16"),
            dst,
            al_list(al_sym("var"), v_n2),
            al_list(al_sym("var"), v_z16)
          ),
          nullptr,
          nullptr,
          nullptr
        )
      )
    ),
    jex,
    al_list("cold")
  );
  const auto b_1 = xa_air_mk_blk(
    int64_t{0},
    bn_1,
    nullptr,
    xa_air_list_to_vec(
      al_list(
        xa_air_mk_inst(
          al_list(al_list(v_z8, "i8")),
          "l.trunc",
          sexp(sexp(al_sym("imm-type"), "i8"), sexp(al_sym("imm-i"), int64_t{0})),
          nullptr,
          nullptr,
          nullptr
        ),
        xa_air_mk_inst(
          nullptr,
          "l.store",
          al_list(
            sexp(al_sym("imm-type"), "i8"),
            dst,
            al_list(al_sym("var"), v_zk),
            al_list(al_sym("var"), v_z8)
          ),
          nullptr,
          nullptr,
          nullptr
        )
      )
    ),
    jex,
    al_list("cold")
  );
  const auto tail_blks = al_list(
    b_chk,
    b_rem,
    b_ge8,
    b_816,
    b_big,
    b_vi,
    b_v16,
    b_vtl,
    b_lt8,
    b_17,
    b_47,
    b_13,
    b_23,
    b_1
  );
  if (al_is_null(const_n)) {
    return al_cons(bn_chk, tail_blks);
  } else {
    return al_cons(bn_fast, al_cons(b_fast, tail_blks));
  }
}

/// Scan loop headers `i..nb-1` for matching 8B+1B copy or zero-fill loop pairs and apply one rewrite at a time.
// local
[[nodiscard]] AlVal xa_r8ml_scan_round(auto fn, int64_t i, int64_t tag, auto def_m, auto pc_m) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = al_len(blocks);
  const auto bidx = xa_air_fn_blkidx(fn);
  if (i >= nb) {
    return nullptr;
  } else {
    const auto hq = al_vec_ref(blocks, i);
    const auto hq_nm = xa_air_blk_name(hq);
    const auto qh = [&]() -> AlVal {
      if (al_truthy(xa_r8ml_lh_p(hq)) &&
        (!(al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(hq), "ml-done"))))) {
        return xa_r8ml_match_qhdr(hq, def_m);
      } else {
        return nullptr;
      }
    }();
    if (al_is_null(qh)) {
      return xa_r8ml_scan_round(fn, al_fx_add(i, int64_t{1}), tag, def_m, pc_m);
    } else {
      const auto iv = al_nth(int64_t{0}, qh);
      const auto n_op = al_nth(int64_t{1}, qh);
      const auto wbq_nm = al_nth(int64_t{2}, qh);
      const auto hb_ref = al_nth(int64_t{3}, qh);
      const auto step_v = al_nth(int64_t{4}, qh);
      const auto hb_nm = xa_air_v_op_arg1(hb_ref);
      const auto wbq_i = al_get(bidx, wbq_nm);
      const auto hb_i = al_get(bidx, hb_nm);
      const auto bh = [&]() -> AlVal {
        if ((!al_is_null(wbq_i)) &&
          (!al_is_null(hb_i)) &&
          (xa_r8ml_pc(pc_m, wbq_nm) == int64_t{1}) &&
          (xa_r8ml_pc(pc_m, hb_nm) == int64_t{2})) {
          return xa_r8ml_match_bhdr(al_vec_ref(blocks, hb_i), n_op);
        } else {
          return nullptr;
        }
      }();
      const auto wbb_nm = al_if(al_is_null(bh), [&]() { return nullptr; }, [&]() { return al_nth(int64_t{1}, bh); });
      const auto wbb_i = al_if(al_is_null(wbb_nm), [&]() { return nullptr; }, [&]() { return al_get(bidx, wbb_nm); });
      const auto ok_sh = ((!al_is_null(wbb_i)) && (xa_r8ml_pc(pc_m, wbb_nm) == int64_t{1}));
      if (!al_truthy(ok_sh)) {
        return xa_r8ml_scan_round(fn, al_fx_add(i, int64_t{1}), tag, def_m, pc_m);
      } else {
        const auto jv = al_nth(int64_t{0}, bh);
        const auto ex_ref = al_nth(int64_t{2}, bh);
        const auto skip = al_put(al_put(al_put(al_put(AlMap{}, hq_nm, true), wbq_nm, true), hb_nm, true), wbb_nm, true);
        const auto ex_uses_iv = xa_r8ml_ops_use_p(xa_air_v_op_arg2(ex_ref), iv);
        const auto ex_uses_jv = xa_r8ml_ops_use_p(xa_air_v_op_arg2(ex_ref), jv);
        const auto valtbl = xa_air_fn_valtbl(fn);
        const auto dead_ivs = al_and(
          (!al_truthy(ex_uses_iv)),
          [&]() -> AlVal {
            return al_and(
              (!(al_truthy(xa_r8ml_used_outside_p(blocks, int64_t{0}, nb, skip, iv)))),
              [&]() -> AlVal {
                return al_and(
                  (!(al_truthy(xa_r8ml_used_outside_p(blocks, int64_t{0}, nb, skip, jv)))),
                  [&]() -> AlVal {
                    return al_and(
                      xa_r8ml_blk_defs_dead_p(
                        xa_air_blk_insts(al_vec_ref(blocks, i)),
                        int64_t{0},
                        al_len(xa_air_blk_insts(al_vec_ref(blocks, i))),
                        blocks,
                        nb,
                        skip
                      ),
                      [&]() -> AlVal {
                        return xa_r8ml_blk_defs_dead_p(
                          xa_air_blk_insts(al_vec_ref(blocks, hb_i)),
                          int64_t{0},
                          al_len(xa_air_blk_insts(al_vec_ref(blocks, hb_i))),
                          blocks,
                          nb,
                          skip
                        );
                      }
                    );
                  }
                );
              }
            );
          }
        );
        const auto cp_ex_ref = al_if(al_truthy(ex_uses_jv), [&]() { return xa_r8ml_subst_ex_ref(ex_ref, jv, n_op); }, [&]() { return ex_ref; });
        const auto cp_q = al_if((al_truthy(dead_ivs) && (xa_r8ml_pc(pc_m, hq_nm) == int64_t{2})), [&]() { return xa_r8ml_match_copy_body(al_vec_ref(blocks, wbq_i), hq_nm, iv, "i64", int64_t{8}); }, [&]() { return nullptr; });
        const auto cp_b = al_if(al_is_null(cp_q), [&]() { return nullptr; }, [&]() { return xa_r8ml_match_copy_body(al_vec_ref(blocks, wbb_i), hb_nm, jv, "i8", int64_t{1}); });
        const auto cp_ok = al_and(
          (!al_is_null(cp_b)),
          [&]() -> AlVal {
            return al_and(
              al_equal(cp_q, cp_b),
              [&]() -> AlVal {
                return al_and(
                  al_equal(al_str(xa_air_v_op_type(al_nth(int64_t{0}, cp_q), valtbl)), "ptr"),
                  [&]() -> AlVal {
                    return al_and(
                      al_equal(al_str(xa_air_v_op_type(al_nth(int64_t{2}, cp_q), valtbl)), "ptr"),
                      [&]() -> AlVal {
                        return xa_r8ml_has_zero_entry_p(blocks, int64_t{0}, nb, wbq_nm, hq_nm);
                      }
                    );
                  }
                );
              }
            );
          }
        );
        const auto zr_q = al_if((al_truthy(dead_ivs) && (!al_truthy(ex_uses_jv)) && (!al_truthy(cp_ok))), [&]() { return xa_r8ml_match_zero_body(al_vec_ref(blocks, wbq_i), hq_nm, iv, "i64", int64_t{8}, step_v); }, [&]() { return nullptr; });
        const auto zr_b = al_if(al_is_null(zr_q), [&]() { return nullptr; }, [&]() { return xa_r8ml_match_zero_body(al_vec_ref(blocks, wbb_i), hb_nm, jv, "i8", int64_t{1}, nullptr); });
        const auto zr_ok = ((!al_is_null(zr_b)) &&
          al_equal(zr_q, zr_b) &&
          al_equal(al_str(xa_air_v_op_type(al_head(zr_q), valtbl)), "ptr"));
        if (al_truthy(cp_ok)) {
          const auto built = xa_r8ml_build_copy_blks(
            tag,
            n_op,
            al_nth(int64_t{0}, cp_q),
            al_nth(int64_t{1}, cp_q),
            al_nth(int64_t{2}, cp_q),
            al_nth(int64_t{3}, cp_q),
            hq_nm,
            cp_ex_ref,
            xa_air_fn_valtbl(fn)
          );
          const auto b0 = xa_r8ml_rebind_qhdr(xa_r8ml_mark_done(blocks, i), i, iv, al_nth(int64_t{1}, built));
          const auto b1 = xa_r8ml_mark_cold(
            xa_r8ml_mark_cold(xa_r8ml_mark_cold(xa_r8ml_mark_cold(b0, i), wbq_i), hb_i),
            wbb_i
          );
          const auto b2 = xa_r8ml_redir_blks(
            b1,
            int64_t{0},
            nb,
            wbq_nm,
            hq_nm,
            al_nth(int64_t{0}, built),
            true,
            nullptr
          );
          return xa_air_opt_rebuild_fn(
            fn,
            xa_air_opt_l_append_blks(b2, int64_t{0}, nb, al_nth(int64_t{2}, built), nullptr)
          );
        } else if (al_truthy(zr_ok)) {
          const auto ck = xa_r8ml_const_entry_arg(blocks, int64_t{0}, nb, wbq_nm, hq_nm, al_sym("none"));
          const auto cn = [&]() -> AlVal {
            if ((!al_is_null(ck)) &&
              al_eq(xa_air_v_op_tag(n_op), al_sym("imm-i")) &&
              al_is_int(xa_air_v_op_arg1(n_op)) &&
              (!al_is_f64(xa_air_v_op_arg1(n_op)))) {
              return xa_air_v_op_arg1(n_op);
            } else {
              return nullptr;
            }
          }();
          const auto built = [&]() -> AlVal {
            if ((!al_is_null(cn)) && (ck >= int64_t{0}) && (cn > ck) && ((cn - ck) <= int64_t{64})) {
              const auto p = al_cat("mlz", al_str(tag), "_");
              const auto bn = al_cat(p, "cz");
              const auto zb = xa_air_mk_blk(
                int64_t{0},
                bn,
                al_list(al_list(al_cat(p, "zk"), "i64")),
                xa_air_list_to_vec(xa_r8ml_const_zero_insts(al_head(zr_q), ck, (cn - ck), p, int64_t{0}, nullptr)),
                xa_air_mk_term("jump", al_list(ex_ref), nullptr, nullptr),
                nullptr
              );
              return al_cons(bn, al_list(zb));
            } else {
              return xa_r8ml_build_zero_blks(tag, n_op, al_head(zr_q), hq_nm, ex_ref);
            }
          }();
          const auto b1 = xa_r8ml_mark_cold(
            xa_r8ml_mark_cold(
              xa_r8ml_mark_cold(xa_r8ml_mark_cold(xa_r8ml_mark_done(blocks, i), i), wbq_i),
              hb_i
            ),
            wbb_i
          );
          const auto b2 = xa_r8ml_redir_blks(b1, int64_t{0}, nb, wbq_nm, hq_nm, al_head(built), nullptr, nullptr);
          return xa_air_opt_rebuild_fn(
            fn,
            xa_air_opt_l_append_blks(b2, int64_t{0}, nb, al_tail(built), nullptr)
          );
        } else {
          return xa_r8ml_scan_round(fn, al_fx_add(i, int64_t{1}), tag, def_m, pc_m);
        }
      }
    }
  }
}

/// Replace `(var jv)` with `n-op` in `ex-ref`'s block arguments (sound on the fast SIMD copy path where `n >= 16 > 0`).
// local
[[nodiscard]] AlVal xa_r8ml_subst_ex_args(auto args, auto jv, auto n_op, auto acc) {
  if (al_is_null(args)) {
    return al_reverse(acc);
  } else {
    const auto a = al_head(args);
    return xa_r8ml_subst_ex_args(
      al_tail(args),
      jv,
      n_op,
      al_cons([&]() -> AlVal {
        if (al_is_pair(a) &&
          al_eq(xa_air_v_op_tag(a), al_sym("var")) &&
          al_equal(xa_air_v_op_arg1(a), jv)) {
          return n_op;
        } else {
          return a;
        }
      }(), acc)
    );
  }
}

/// Rewrite `ex-ref = (blk-ref nm args)` replacing `(var jv)` with `n-op`.
// local
[[nodiscard]] AlVal xa_r8ml_subst_ex_ref(auto ex_ref, auto jv, auto n_op) {
  return al_list(
    al_sym("blk-ref"),
    xa_air_v_op_arg1(ex_ref),
    xa_r8ml_subst_ex_args(xa_air_v_op_arg2(ex_ref), jv, n_op, nullptr)
  );
}

/// True when the non-backedge incoming edge into `hq-nm` passes constant `(imm-i 0)`.
// local
[[nodiscard]] AlVal xa_r8ml_has_zero_entry_p(std::vector<AlVal> blocks, int64_t i, int64_t n, auto skip_nm, auto hq_nm) {
  if (i >= n) {
    return nullptr;
  } else {
    const auto blk = al_vec_ref(blocks, i);
    const auto tm = xa_air_blk_term(blk);
    if (al_equal(xa_air_blk_name(blk), skip_nm) || al_is_null(tm)) {
      return xa_r8ml_has_zero_entry_p(blocks, al_fx_add(i, int64_t{1}), n, skip_nm, hq_nm);
    } else if (al_truthy(xa_r8ml_args_has_zero_ref_p(xa_air_term_args(tm), hq_nm))) {
      return true;
    } else {
      return xa_r8ml_has_zero_entry_p(blocks, al_fx_add(i, int64_t{1}), n, skip_nm, hq_nm);
    }
  }
}

/// True when terminator arg list `xs` contains `(blk-ref hq-nm ((imm-i 0)))`.
// local
[[nodiscard]] AlVal xa_r8ml_args_has_zero_ref_p(auto xs, auto hq_nm) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if (al_is_pair(al_head(xs)) &&
    al_eq(xa_air_v_op_tag(al_head(xs)), al_sym("blk-ref")) &&
    al_equal(xa_air_v_op_arg1(al_head(xs)), hq_nm) &&
    al_equal(xa_air_v_op_arg2(al_head(xs)), sexp(sexp(al_sym("imm-i"), int64_t{0})))) {
    return true;
  } else {
    return xa_r8ml_args_has_zero_ref_p(al_tail(xs), hq_nm);
  }
}

/// Stamp `"ml-done"` on block `idx` so a rewritten loop pair is never matched again.
// local
[[nodiscard]] AlVal xa_r8ml_mark_done(std::vector<AlVal> blocks, int64_t idx) {
  const auto b = al_vec_ref(blocks, idx);
  const auto nb = xa_air_mk_blk(
    xa_air_blk_id(b),
    xa_air_blk_name(b),
    xa_air_blk_params(b),
    xa_air_blk_insts(b),
    xa_air_blk_term(b),
    al_cons("ml-done", xa_air_blk_attrs(b))
  );
  return al_vec_set(blocks, idx, nb);
}

/// Fuse adjacent constant-size copy (`mlc*_al -> mlc*_vi -> mlz*_cz`) on the same `dst`: when `mlz*_cz` stores
/// zero to `[dst+z_off, dst+z_end)` with `z_off >= ddst + C`, extend the disjoint guard to `dst_end - ddst` and
/// place the constant zero stores before the final head `[0..15]` `v.load` to hide store-buffer drain latency.
// local
[[nodiscard]] AlVal xa_r8ml_sched_copy_zero(auto fn) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = al_len(blocks);
  const auto bidx = xa_air_fn_blkidx(fn);
  return xa_r8ml_scz_scan(fn, blocks, int64_t{0}, nb, bidx);
}

/// Scan `blocks[i..nb)` for a `mlc*_al` block guarding a constant copy `mlc*_vi` jumping into `mlz*_cz`.
// local
[[nodiscard]] AlVal xa_r8ml_scz_scan(auto fn, std::vector<AlVal> blocks, int64_t i, int64_t nb, auto bidx) {
  if (i >= nb) {
    return fn;
  } else {
    const auto al = al_vec_ref(blocks, i);
    const auto an = xa_air_blk_name(al);
    const auto tm = xa_air_blk_term(al);
    if (!((al_len(an) >= int64_t{7}) &&
      al_string_eq_at(an, int64_t{0}, "mlc") &&
      (!al_is_null(tm)) &&
      al_equal(al_str(xa_air_term_op(tm)), "br"))) {
      return xa_r8ml_scz_scan(fn, blocks, al_fx_add(i, int64_t{1}), nb, bidx);
    } else {
      const auto targs = xa_air_term_args(tm);
      const auto vi_nm = xa_air_v_op_arg1(al_nth(int64_t{2}, targs));
      const auto vi_i = al_get(bidx, vi_nm);
      const auto vi = al_if(al_is_null(vi_i), [&]() { return nullptr; }, [&]() { return al_vec_ref(blocks, vi_i); });
      const auto vtm = al_if(al_is_null(vi), [&]() { return nullptr; }, [&]() { return xa_air_blk_term(vi); });
      const auto cz_nm = al_if(((!al_is_null(vtm)) && al_equal(al_str(xa_air_term_op(vtm)), "jump")), [&]() { return xa_air_v_op_arg1(al_head(xa_air_term_args(vtm))); }, [&]() { return nullptr; });
      const auto cz_i = [&]() -> AlVal {
        if ((!al_is_null(cz_nm)) &&
          (al_len(cz_nm) >= int64_t{7}) &&
          al_string_eq_at(cz_nm, int64_t{0}, "mlz")) {
          return al_get(bidx, cz_nm);
        } else {
          return nullptr;
        }
      }();
      if (al_is_null(cz_i) || (!(al_truthy(xa_r8ml_scz_ok_p(al, vi, al_vec_ref(blocks, cz_i)))))) {
        return xa_r8ml_scz_scan(fn, blocks, al_fx_add(i, int64_t{1}), nb, bidx);
      } else {
        return xa_r8ml_scz_apply(fn, blocks, i, vi_i, cz_i);
      }
    }
  }
}

/// Verify `al` is a 5-inst disjoint check, `vi` ends in head `v.load`+`v.store`, and `cz` is pure constant zero stores.
// local
[[nodiscard]] AlVal xa_r8ml_scz_ok_p(auto al, auto vi, auto cz) {
  const auto ais = xa_air_blk_insts(al);
  const auto vis = xa_air_blk_insts(vi);
  const auto zis = xa_air_blk_insts(cz);
  return ((al_len(ais) == int64_t{5}) &&
    (al_len(vis) >= int64_t{4}) &&
    (al_len(zis) >= int64_t{1}) &&
    (al_len(zis) <= int64_t{12}) &&
    al_equal(al_str(xa_air_inst_op(al_at_c<3>(ais))), "l.add") &&
    al_equal(al_str(xa_air_inst_op(al_at_c<4>(ais))), "l.ule") &&
    al_equal(al_str(xa_air_inst_op(al_vec_ref(vis, al_fx_sub(al_len(vis), int64_t{2})))), "v.load") &&
    al_equal(al_str(xa_air_inst_op(al_vec_ref(vis, al_fx_sub(al_len(vis), int64_t{1})))), "v.store") &&
    (!al_is_null(xa_air_blk_term(cz))) &&
    al_equal(al_str(xa_air_term_op(xa_air_blk_term(cz))), "jump") &&
    (!(al_is_null(xa_r8ml_scz_zspan(
      zis,
      int64_t{0},
      al_len(zis),
      al_nth(int64_t{1}, xa_air_inst_args(al_vec_ref(vis, al_fx_sub(al_len(vis), int64_t{1})))),
      int64_t{2147483647},
      int64_t{-1}
    )))));
}

/// Return `(min-off . max-end)` of constant zero stores in `zis` targeting `dst`, or nil if invalid.
// local
[[nodiscard]] AlVal xa_r8ml_scz_zspan(std::vector<AlVal> zis, int64_t i, int64_t n, auto dst, int64_t mn, int64_t mx) {
  if (i >= n) {
    if (mx > int64_t{0}) {
      return al_cons(mn, mx);
    } else {
      return nullptr;
    }
  } else {
    const auto ins = al_vec_ref(zis, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto as = xa_air_inst_args(ins);
    if (al_equal(op, "l.trunc")) {
      return xa_r8ml_scz_zspan(zis, al_fx_add(i, int64_t{1}), n, dst, mn, mx);
    } else if (al_equal(op, "l.store") &&
      al_equal(al_nth(int64_t{1}, as), dst) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, as)), al_sym("imm-i"))) {
      const auto ty = al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, as)));
      const auto w = [&]() -> AlVal {
        if (al_equal(ty, "i64")) {
          return int64_t{8};
        } else if (al_equal(ty, "i32")) {
          return int64_t{4};
        } else if (al_equal(ty, "i16")) {
          return int64_t{2};
        } else if (al_equal(ty, "i8")) {
          return int64_t{1};
        } else {
          return int64_t{0};
        }
      }();
      const auto o = xa_air_v_op_arg1(al_nth(int64_t{2}, as));
      const auto e = al_fx_add(o, w);
      if (w == int64_t{0}) {
        return nullptr;
      } else {
        return xa_r8ml_scz_zspan(
          zis,
          al_fx_add(i, int64_t{1}),
          n,
          dst,
          al_if((o < mn), [&]() { return o; }, [&]() { return mn; }),
          al_if((e > mx), [&]() { return e; }, [&]() { return mx; })
        );
      }
    } else {
      return nullptr;
    }
  }
}

/// Extend disjointness span in `al` to cover `z_end` and insert `cz`'s zero stores right before `vi`'s head `v.load`/`v.store`.
// local
[[nodiscard]] AlVal xa_r8ml_scz_apply(auto fn, std::vector<AlVal> blocks, int64_t al_i, int64_t vi_i, int64_t cz_i) {
  const auto al = al_vec_ref(blocks, al_i);
  const auto vi = al_vec_ref(blocks, vi_i);
  const auto cz = al_vec_ref(blocks, cz_i);
  const auto ais = xa_air_blk_insts(al);
  const auto vis = xa_air_blk_insts(vi);
  const auto zis = xa_air_blk_insts(cz);
  const auto nv = al_len(vis);
  const auto nz = al_len(zis);
  const auto st_h = al_vec_ref(vis, al_fx_sub(nv, int64_t{1}));
  const auto ld_h = al_vec_ref(vis, al_fx_sub(nv, int64_t{2}));
  const auto ddst = xa_air_v_op_arg1(al_nth(int64_t{2}, xa_air_inst_args(st_h)));
  const auto dsrc = xa_air_v_op_arg1(al_nth(int64_t{2}, xa_air_inst_args(ld_h)));
  const auto zsp = xa_r8ml_scz_zspan(
    zis,
    int64_t{0},
    nz,
    al_nth(int64_t{1}, xa_air_inst_args(st_h)),
    int64_t{2147483647},
    int64_t{-1}
  );
  const auto zmin = al_head(zsp);
  const auto zend = al_tail(zsp);
  const auto old_span = xa_air_v_op_arg1(al_nth(int64_t{1}, xa_air_inst_args(al_at_c<4>(ais))));
  const auto c_src = al_fx_add(al_shr(old_span, int64_t{1}), int64_t{1});
  const auto c_dst = al_fx_sub(zend, ddst);
  const auto new_k = al_fx_sub(al_fx_add(al_fx_sub(ddst, dsrc), c_dst), int64_t{1});
  const auto new_span = al_fx_sub(al_fx_add(c_dst, c_src), int64_t{2});
  if (!((zmin >= al_fx_add(ddst, c_src)) && (c_dst >= c_src) && (new_span <= int64_t{4096}))) {
    return fn;
  } else {
    const auto a3 = al_at_c<3>(ais);
    const auto a4 = al_at_c<4>(ais);
    const auto na3 = xa_air_mk_inst(
      xa_air_inst_dsts(a3),
      "l.add",
      al_list(al_nth(int64_t{0}, xa_air_inst_args(a3)), al_list(al_sym("imm-i"), new_k)),
      nullptr,
      nullptr,
      nullptr
    );
    const auto na4 = xa_air_mk_inst(
      xa_air_inst_dsts(a4),
      "l.ule",
      al_list(al_nth(int64_t{0}, xa_air_inst_args(a4)), al_list(al_sym("imm-i"), new_span)),
      nullptr,
      nullptr,
      nullptr
    );
    const auto nal = xa_air_mk_blk(
      xa_air_blk_id(al),
      xa_air_blk_name(al),
      xa_air_blk_params(al),
      al_vec_set(al_vec_set(ais, int64_t{3}, na3), int64_t{4}, na4),
      xa_air_blk_term(al),
      xa_air_blk_attrs(al)
    );
    const auto nvis = xa_r8ml_scz_merge_vi(
      vis,
      int64_t{0},
      al_fx_sub(nv, int64_t{2}),
      zis,
      int64_t{0},
      nz,
      ld_h,
      st_h,
      AlMap{},
      xa_air_fn_valtbl(fn),
      AlMap{},
      nullptr
    );
    [[maybe_unused]] const auto _x_th_1 = xa_air_mk_blk(
      xa_air_blk_id(vi),
      xa_air_blk_name(vi),
      xa_air_blk_params(vi),
      nvis,
      xa_air_blk_term(cz),
      xa_air_blk_attrs(vi)
    );
    [[maybe_unused]] const auto _x_th_2 = al_vec_set(al_vec_set(blocks, al_i, nal), vi_i, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_air_opt_rebuild_fn(fn, _x_th_2);
    return xa_air_opt_l_fn_core(_x_th_3);
  }
}

/// Allocate a fresh SSA name `(cat pfx (str tag))` absent from `vt` and `taken`; returns `(list nm next-tag taken1)`.
// local
[[nodiscard]] AlVal xa_r8_fresh_var(std::string pfx, int64_t tag, auto vt, auto taken) {
  const auto cand = al_cat(pfx, al_str(tag));
  if ((al_is_map(vt) && al_has(vt, cand)) || al_has(taken, cand)) {
    return xa_r8_fresh_var(pfx, al_fx_add(tag, int64_t{1}), vt, taken);
  } else {
    return al_list(cand, al_fx_add(tag, int64_t{1}), al_put(taken, cand, true));
  }
}

/// Pick the smallest `tag >= tag0` whose `mlc<tag>_` and `mlz<tag>_` prefixes are absent from `vt` and `bidx`.
// local
[[nodiscard]] int64_t xa_r8ml_pick_tag(int64_t tag, auto vt, auto bidx) {
  const auto s = al_str(tag);
  const auto pc = al_cat("mlc", al_cat(s, "_"));
  const auto pz = al_cat("mlz", al_cat(s, "_"));
  if (((!al_is_map(vt)) ||
      (al_truthy(xa_air_opt_bw_pfx_free_m(vt, pc)) && al_truthy(xa_air_opt_bw_pfx_free_m(vt, pz)))) &&
    ((!al_is_map(bidx)) ||
      (al_truthy(xa_air_opt_bw_pfx_free_m(bidx, pc)) &&
        al_truthy(xa_air_opt_bw_pfx_free_m(bidx, pz))))) {
    return tag;
  } else {
    return xa_r8ml_pick_tag(al_fx_add(tag, int64_t{1}), vt, bidx);
  }
}

/// Splice `vis[0..nv2)`, then freshly-named copy of `zis[0..nz)`, then `ld-h`, `st-h` into one instruction vector.
// local
[[nodiscard]] AlVal xa_r8ml_scz_merge_vi(std::vector<AlVal> vis, int64_t i, int64_t nv2, std::vector<AlVal> zis, int64_t j, int64_t nz, auto ld_h, auto st_h, auto rmap, auto vt, auto taken, auto acc) {
  if (i < nv2) {
    return xa_r8ml_scz_merge_vi(
      vis,
      al_fx_add(i, int64_t{1}),
      nv2,
      zis,
      j,
      nz,
      ld_h,
      st_h,
      rmap,
      vt,
      taken,
      al_cons(al_vec_ref(vis, i), acc)
    );
  } else if (j < nz) {
    const auto zi = xa_air_opt_subst_inst(al_vec_ref(zis, j), rmap);
    const auto ds = xa_air_inst_dsts(zi);
    if (al_is_pair(ds) && al_is_null(al_tail(ds))) {
      const auto old = xa_air_v_dst_name(al_head(ds));
      const auto fr = xa_r8_fresh_var(al_cat("scz_", al_cat(old, "_")), int64_t{0}, vt, taken);
      const auto nw = al_nth(int64_t{0}, fr);
      const auto nzi = xa_air_mk_inst(
        al_list(al_list(nw, xa_air_v_param_type(al_head(ds)))),
        xa_air_inst_op(zi),
        xa_air_inst_args(zi),
        xa_air_inst_facts(zi),
        xa_air_inst_src(zi),
        xa_air_inst_attrs(zi)
      );
      return xa_r8ml_scz_merge_vi(
        vis,
        i,
        nv2,
        zis,
        al_fx_add(j, int64_t{1}),
        nz,
        ld_h,
        st_h,
        al_put(rmap, old, al_list(al_sym("var"), nw)),
        vt,
        al_nth(int64_t{2}, fr),
        al_cons(nzi, acc)
      );
    } else {
      return xa_r8ml_scz_merge_vi(
        vis,
        i,
        nv2,
        zis,
        al_fx_add(j, int64_t{1}),
        nz,
        ld_h,
        st_h,
        rmap,
        vt,
        taken,
        al_cons(zi, acc)
      );
    }
  } else {
    return xa_air_list_to_vec(al_reverse(al_cons(st_h, al_cons(ld_h, acc))));
  }
}

/// Iterate `xa-r8ml-scan-round` up to `rem` times (scheduling copy+zero before `fn-core` merges block names).
// local
[[nodiscard]] AlVal xa_r8ml_rounds(auto fn, int64_t tag, int64_t rem, auto chg) {
  if (rem <= int64_t{0}) {
    if (al_truthy(chg)) {
      return xa_air_opt_l_fn_core(xa_air_opt_dce_fn(xa_r8ml_sched_copy_zero(fn)));
    } else {
      return fn;
    }
  } else {
    const auto blocks = xa_air_fn_blocks(fn);
    const auto nb = al_len(blocks);
    const auto sc = xa_r8ml_scan_blks(blocks, int64_t{0}, nb, AlMap{}, AlMap{});
    const auto tag1 = xa_r8ml_pick_tag(tag, xa_air_fn_valtbl(fn), xa_air_fn_blkidx(fn));
    const auto nf = xa_r8ml_scan_round(fn, int64_t{0}, tag1, al_head(sc), al_tail(sc));
    if (al_is_null(nf)) {
      if (al_truthy(chg)) {
        return xa_air_opt_l_fn_core(xa_air_opt_dce_fn(xa_r8ml_sched_copy_zero(fn)));
      } else {
        return fn;
      }
    } else {
      return xa_r8ml_rounds(nf, al_fx_add(tag1, int64_t{1}), al_fx_sub(rem, int64_t{1}), true);
    }
  }
}

/// True when no instruction result in `insts[i..n)` is referenced outside `skip` blocks.
// local
[[nodiscard]] AlVal xa_r8ml_blk_defs_dead_p(std::vector<AlVal> insts, int64_t i, int64_t n, std::vector<AlVal> blocks, int64_t nb, auto skip) {
  if (i >= n) {
    return true;
  } else {
    const auto ds = xa_air_inst_dsts(al_vec_ref(insts, i));
    if (al_is_pair(ds) &&
      al_truthy(xa_r8ml_used_outside_p(blocks, int64_t{0}, nb, skip, xa_air_v_dst_name(al_head(ds))))) {
      return nullptr;
    } else {
      return xa_r8ml_blk_defs_dead_p(insts, al_fx_add(i, int64_t{1}), n, blocks, nb, skip);
    }
  }
}

/// Count existing `mlc`/`mlz`-prefixed blocks in `blocks[i..nb)` so re-entering memloop always allocates fresh block names.
// local
[[nodiscard]] AlVal xa_r8ml_count_ml_blks(std::vector<AlVal> blocks, int64_t i, int64_t nb, int64_t acc) {
  if (i >= nb) {
    return acc;
  } else {
    const auto bn = xa_air_blk_name(al_vec_ref(blocks, i));
    return xa_r8ml_count_ml_blks(
      blocks,
      al_fx_add(i, int64_t{1}),
      nb,
      [&]() -> AlVal {
        if (al_is_str(bn) &&
          (al_len(bn) >= int64_t{3}) &&
          (al_string_eq_at(bn, int64_t{0}, "mlc") || al_string_eq_at(bn, int64_t{0}, "mlz"))) {
          return al_fx_add(acc, int64_t{1});
        } else {
          return acc;
        }
      }()
    );
  }
}

/// General-purpose AIR-L pass accelerating canonical 8B+1B copy and zero-fill loop pairs via 16B SIMD + overlapping tails.
[[nodiscard]] AlVal xa_air_opt_r8_memloop_fn(auto fn) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = (al_is_vec(blocks) ? al_len(blocks) : int64_t{0});
  const auto attrs = xa_air_fn_attrs(fn);
  if ((nb < int64_t{4}) ||
    al_is_null(xa_air_fn_blkidx(fn)) ||
    (!(al_truthy(xa_air_v_has_attr_p(attrs, "noguard")))) ||
    al_truthy(xa_air_v_has_attr_p(attrs, "isr")) ||
    al_truthy(xa_air_v_has_attr_p(attrs, "tgt-wasm")) ||
    al_truthy(xa_air_v_has_attr_p(attrs, "no-loop-vec")) ||
    al_truthy(xa_air_v_has_attr_p(attrs, "opt-size")) ||
    al_truthy(xa_air_opt_has_handler_p(blocks, int64_t{0}, nb)) ||
    (xa_r8ml_count_lh(blocks, int64_t{0}, nb, int64_t{0}) < int64_t{2})) {
    return fn;
  } else {
    return xa_r8ml_rounds(
      fn,
      xa_r8ml_count_ml_blks(blocks, int64_t{0}, nb, int64_t{0}),
      int64_t{4},
      nullptr
    );
  }
}

/// Fold intra-block `(l.load T base (l.add idx K))` and `(l.load T (l.ptr.add base idx) K)` (and matching `l.store`)
/// into single-instruction indexed `l.loadx` / `l.storex` (scale 1, disp K) for clean `ptr` accesses.
// local
[[nodiscard]] AlVal xa_r8im_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto add_m, auto padd_m, auto valtbl, auto acc, auto chg) {
  if (i >= n) {
    return al_cons(al_if(al_truthy(chg), [&]() { return xa_air_list_to_vec(al_reverse(acc)); }, [&]() { return insts; }), chg);
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto ds = xa_air_inst_dsts(ins);
    const auto as = xa_air_inst_args(ins);
    const auto at = xa_air_inst_attrs(ins);
    const auto d0 = al_if((al_is_pair(ds) && al_is_null(al_tail(ds))), [&]() { return xa_air_v_dst_name(al_head(ds)); }, [&]() { return nullptr; });
    if ((!al_is_null(d0)) &&
      al_is_null(at) &&
      al_equal(op, "l.add") &&
      al_is_pair(as) &&
      al_is_pair(al_tail(as))) {
      const auto a0 = al_nth(int64_t{0}, as);
      const auto a1 = al_nth(int64_t{1}, as);
      if (al_eq(xa_air_v_op_tag(a0), al_sym("var")) &&
        al_eq(xa_air_v_op_tag(a1), al_sym("imm-i")) &&
        (xa_air_v_op_arg1(a1) >= int64_t{0}) &&
        (xa_air_v_op_arg1(a1) <= int64_t{2147483647})) {
        return xa_r8im_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          al_put(add_m, d0, al_cons(a0, xa_air_v_op_arg1(a1))),
          padd_m,
          valtbl,
          al_cons(ins, acc),
          chg
        );
      } else if (al_eq(xa_air_v_op_tag(a1), al_sym("var")) &&
        al_eq(xa_air_v_op_tag(a0), al_sym("imm-i")) &&
        (xa_air_v_op_arg1(a0) >= int64_t{0}) &&
        (xa_air_v_op_arg1(a0) <= int64_t{2147483647})) {
        return xa_r8im_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          al_put(add_m, d0, al_cons(a1, xa_air_v_op_arg1(a0))),
          padd_m,
          valtbl,
          al_cons(ins, acc),
          chg
        );
      } else {
        return xa_r8im_insts(
          insts,
          al_fx_add(i, int64_t{1}),
          n,
          add_m,
          padd_m,
          valtbl,
          al_cons(ins, acc),
          chg
        );
      }
    } else if ((!al_is_null(d0)) &&
      al_is_null(at) &&
      al_equal(op, "l.ptr.add") &&
      al_is_pair(as) &&
      al_is_pair(al_tail(as)) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("var")) &&
      (al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("var")) ||
        (al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("imm-i")) &&
          (xa_air_v_op_arg1(al_nth(int64_t{1}, as)) >= int64_t{0}) &&
          (xa_air_v_op_arg1(al_nth(int64_t{1}, as)) <= int64_t{65536})))) {
      return xa_r8im_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        add_m,
        al_put(padd_m, d0, al_cons(al_nth(int64_t{0}, as), al_nth(int64_t{1}, as))),
        valtbl,
        al_cons(ins, acc),
        chg
      );
    } else if (al_is_null(at) &&
      al_equal(op, "v.load") &&
      (xa_list_len(as) == int64_t{3}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("imm-type")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, as)), al_sym("imm-i")) &&
      al_has(padd_m, xa_air_v_op_arg1(al_nth(int64_t{1}, as))) &&
      al_eq(xa_air_v_op_tag(al_tail(al_get(padd_m, xa_air_v_op_arg1(al_nth(int64_t{1}, as))))), al_sym("imm-i"))) {
      const auto pr = al_get(padd_m, xa_air_v_op_arg1(al_nth(int64_t{1}, as)));
      const auto c = (xa_air_v_op_arg1(al_tail(pr)) + xa_air_v_op_arg1(al_nth(int64_t{2}, as)));
      const auto rw = [&]() -> AlVal {
        if ((c >= int64_t{0}) && (c <= int64_t{2147483647})) {
          return xa_air_mk_inst(
            ds,
            "v.load",
            al_list(al_nth(int64_t{0}, as), al_head(pr), al_list(al_sym("imm-i"), c)),
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            nullptr
          );
        } else {
          return nullptr;
        }
      }();
      return xa_r8im_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        add_m,
        padd_m,
        valtbl,
        al_cons(al_if(al_is_null(rw), [&]() { return ins; }, [&]() { return rw; }), acc),
        al_or(chg, [&]() -> AlVal { return (!al_is_null(rw)); })
      );
    } else if (al_is_null(at) &&
      al_equal(op, "v.store") &&
      (xa_list_len(as) == int64_t{4}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("imm-type")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("var")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, as)), al_sym("imm-i")) &&
      al_has(padd_m, xa_air_v_op_arg1(al_nth(int64_t{1}, as))) &&
      al_eq(xa_air_v_op_tag(al_tail(al_get(padd_m, xa_air_v_op_arg1(al_nth(int64_t{1}, as))))), al_sym("imm-i"))) {
      const auto pr = al_get(padd_m, xa_air_v_op_arg1(al_nth(int64_t{1}, as)));
      const auto c = (xa_air_v_op_arg1(al_tail(pr)) + xa_air_v_op_arg1(al_nth(int64_t{2}, as)));
      const auto rw = [&]() -> AlVal {
        if ((c >= int64_t{0}) && (c <= int64_t{2147483647})) {
          return xa_air_mk_inst(
            nullptr,
            "v.store",
            al_list(
              al_nth(int64_t{0}, as),
              al_head(pr),
              al_list(al_sym("imm-i"), c),
              al_nth(int64_t{3}, as)
            ),
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            nullptr
          );
        } else {
          return nullptr;
        }
      }();
      return xa_r8im_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        add_m,
        padd_m,
        valtbl,
        al_cons(al_if(al_is_null(rw), [&]() { return ins; }, [&]() { return rw; }), acc),
        al_or(chg, [&]() -> AlVal { return (!al_is_null(rw)); })
      );
    } else if (al_is_null(at) &&
      al_equal(op, "l.load") &&
      (xa_list_len(as) == int64_t{3}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("imm-type")) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("var")) &&
      al_equal(al_str(xa_air_v_op_type(al_nth(int64_t{1}, as), valtbl)), "ptr")) {
      const auto bp = al_nth(int64_t{1}, as);
      const auto of = al_nth(int64_t{2}, as);
      const auto rw = [&]() -> AlVal {
        if (al_eq(xa_air_v_op_tag(of), al_sym("var")) && al_has(add_m, xa_air_v_op_arg1(of))) {
          const auto pr = al_get(add_m, xa_air_v_op_arg1(of));
          return xa_air_mk_inst(
            ds,
            "l.loadx",
            al_list(
              al_nth(int64_t{0}, as),
              bp,
              al_head(pr),
              sexp(al_sym("imm-i"), int64_t{1}),
              al_list(al_sym("imm-i"), al_tail(pr))
            ),
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            nullptr
          );
        } else if (al_eq(xa_air_v_op_tag(of), al_sym("imm-i")) &&
          (xa_air_v_op_arg1(of) >= int64_t{0}) &&
          (xa_air_v_op_arg1(of) <= int64_t{2147483647}) &&
          al_has(padd_m, xa_air_v_op_arg1(bp)) &&
          al_eq(xa_air_v_op_tag(al_tail(al_get(padd_m, xa_air_v_op_arg1(bp)))), al_sym("var"))) {
          const auto pr = al_get(padd_m, xa_air_v_op_arg1(bp));
          return xa_air_mk_inst(
            ds,
            "l.loadx",
            al_list(
              al_nth(int64_t{0}, as),
              al_head(pr),
              al_tail(pr),
              sexp(al_sym("imm-i"), int64_t{1}),
              of
            ),
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            nullptr
          );
        } else {
          return nullptr;
        }
      }();
      return xa_r8im_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        add_m,
        padd_m,
        valtbl,
        al_cons(al_if(al_is_null(rw), [&]() { return ins; }, [&]() { return rw; }), acc),
        al_or(chg, [&]() -> AlVal { return (!al_is_null(rw)); })
      );
    } else if (al_is_null(at) &&
      al_equal(op, "l.store") &&
      (xa_list_len(as) == int64_t{4}) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("imm-type")) &&
      (!(al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, as))), "i16"))) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("var")) &&
      al_equal(al_str(xa_air_v_op_type(al_nth(int64_t{1}, as), valtbl)), "ptr")) {
      const auto bp = al_nth(int64_t{1}, as);
      const auto of = al_nth(int64_t{2}, as);
      const auto val = al_nth(int64_t{3}, as);
      const auto rw = [&]() -> AlVal {
        if (al_eq(xa_air_v_op_tag(of), al_sym("var")) && al_has(add_m, xa_air_v_op_arg1(of))) {
          const auto pr = al_get(add_m, xa_air_v_op_arg1(of));
          return xa_air_mk_inst(
            nullptr,
            "l.storex",
            al_list(
              al_nth(int64_t{0}, as),
              bp,
              al_head(pr),
              sexp(al_sym("imm-i"), int64_t{1}),
              al_list(al_sym("imm-i"), al_tail(pr)),
              val
            ),
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            nullptr
          );
        } else if (al_eq(xa_air_v_op_tag(of), al_sym("imm-i")) &&
          (xa_air_v_op_arg1(of) >= int64_t{0}) &&
          (xa_air_v_op_arg1(of) <= int64_t{2147483647}) &&
          al_has(padd_m, xa_air_v_op_arg1(bp)) &&
          al_eq(xa_air_v_op_tag(al_tail(al_get(padd_m, xa_air_v_op_arg1(bp)))), al_sym("var"))) {
          const auto pr = al_get(padd_m, xa_air_v_op_arg1(bp));
          return xa_air_mk_inst(
            nullptr,
            "l.storex",
            al_list(
              al_nth(int64_t{0}, as),
              al_head(pr),
              al_tail(pr),
              sexp(al_sym("imm-i"), int64_t{1}),
              of,
              val
            ),
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            nullptr
          );
        } else {
          return nullptr;
        }
      }();
      return xa_r8im_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        add_m,
        padd_m,
        valtbl,
        al_cons(al_if(al_is_null(rw), [&]() { return ins; }, [&]() { return rw; }), acc),
        al_or(chg, [&]() -> AlVal { return (!al_is_null(rw)); })
      );
    } else {
      return xa_r8im_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        add_m,
        padd_m,
        valtbl,
        al_cons(ins, acc),
        chg
      );
    }
  }
}

/// Fold intra-block `l.load`/`l.store` with `(l.add idx K)` or `(l.ptr.add base idx)` across all blocks of `fn`.
// local
[[nodiscard]] AlVal xa_r8im_blks(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto valtbl, auto acc, auto chg) {
  if (b >= nb) {
    return al_cons(al_if(al_truthy(chg), [&]() { return xa_air_list_to_vec(al_reverse(acc)); }, [&]() { return blocks; }), chg);
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto iv = xa_air_blk_insts(blk);
    const auto r = xa_r8im_insts(iv, int64_t{0}, al_len(iv), AlMap{}, AlMap{}, valtbl, nullptr, nullptr);
    const auto nblk = [&]() -> AlVal {
      if (al_truthy(al_tail(r))) {
        return xa_air_mk_blk(
          xa_air_blk_id(blk),
          xa_air_blk_name(blk),
          xa_air_blk_params(blk),
          al_head(r),
          xa_air_blk_term(blk),
          xa_air_blk_attrs(blk)
        );
      } else {
        return blk;
      }
    }();
    return xa_r8im_blks(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      valtbl,
      al_cons(nblk, acc),
      al_or(chg, [&]() -> AlVal { return al_tail(r); })
    );
  }
}

/// General-purpose pass folding intra-block `ptr` base+index+disp `l.load`/`l.store` into `l.loadx`/`l.storex`.
[[nodiscard]] AlVal xa_air_opt_r8_fold_idx_mem_fn(auto fn) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = (al_is_vec(blocks) ? al_len(blocks) : int64_t{0});
  const auto attrs = xa_air_fn_attrs(fn);
  if ((nb == int64_t{0}) ||
    (!(al_truthy(xa_air_v_has_attr_p(attrs, "noguard")))) ||
    al_truthy(xa_air_v_has_attr_p(attrs, "tgt-wasm"))) {
    return fn;
  } else {
    const auto r = xa_r8im_blks(blocks, int64_t{0}, nb, xa_air_fn_valtbl(fn), nullptr, nullptr);
    if (al_truthy(al_tail(r))) {
      return xa_air_opt_dce_fn(xa_air_opt_rebuild_fn(fn, al_head(r)));
    } else {
      return fn;
    }
  }
}

/// True when terminator arg list `xs` contains a `blk-ref` (or `sw-arm` target) targeting `tgt-nm`.
// local
[[nodiscard]] AlVal xa_r8cp_args_target_p(auto xs, auto tgt_nm) {
  if (al_is_null(xs)) {
    return nullptr;
  } else {
    const auto a = al_head(xs);
    const auto tg = al_if(al_is_pair(a), [&]() { return xa_air_v_op_tag(a); }, [&]() { return nullptr; });
    if (al_eq(tg, al_sym("blk-ref")) && al_equal(xa_air_v_op_arg1(a), tgt_nm)) {
      return true;
    } else if (al_eq(tg, al_sym("sw-arm"))) {
      return xa_r8cp_args_target_p(al_cons(al_nth(int64_t{2}, a), al_tail(xs)), tgt_nm);
    } else {
      return xa_r8cp_args_target_p(al_tail(xs), tgt_nm);
    }
  }
}

/// True when any block in `blks[i..nb)` has a terminator branching back to entry block `entry-nm`.
// local
[[nodiscard]] AlVal xa_r8cp_entry_has_pred_p(std::vector<AlVal> blks, int64_t i, int64_t nb, auto entry_nm) {
  if (i >= nb) {
    return nullptr;
  } else {
    const auto tm = xa_air_blk_term(al_vec_ref(blks, i));
    if ((!al_is_null(tm)) && al_truthy(xa_r8cp_args_target_p(xa_air_term_args(tm), entry_nm))) {
      return true;
    } else {
      return xa_r8cp_entry_has_pred_p(blks, al_fx_add(i, int64_t{1}), nb, entry_nm);
    }
  }
}

/// True when `fn` is an eligible non-recursive loopy `noguard no-tc` leaf for constant-argument specialization.
// local
[[nodiscard]] AlVal xa_r8cp_callee_ok_p(auto fn) {
  const auto at = xa_air_fn_attrs(fn);
  const auto nm = al_str(xa_air_fn_name(fn));
  const auto blks = xa_air_fn_blocks(fn);
  const auto nb = (al_is_vec(blks) ? al_len(blks) : int64_t{0});
  return al_and(
    (nb >= int64_t{4}),
    [&]() -> AlVal {
      return al_and(
        (nb <= int64_t{80}),
        [&]() -> AlVal {
          return al_and(
            (xa_r8ml_count_lh(blks, int64_t{0}, nb, int64_t{0}) > int64_t{0}),
            [&]() -> AlVal {
              return al_and(
                (!(al_truthy(xa_r8cp_entry_has_pred_p(blks, int64_t{0}, nb, xa_air_blk_name(al_at_c<0>(blks)))))),
                [&]() -> AlVal {
                  return al_and(
                    (!(al_truthy(xa_be_x64_fn_has_vol_p(blks, int64_t{0}, nb)))),
                    [&]() -> AlVal {
                      return al_and(
                        xa_air_v_has_attr_p(at, "noguard"),
                        [&]() -> AlVal {
                          return al_and(
                            xa_air_v_has_attr_p(at, "no-tc"),
                            [&]() -> AlVal {
                              return ((!(al_truthy(xa_air_v_has_attr_p(at, "isr")))) &&
                                (!(al_truthy(xa_air_v_has_attr_p(at, "entry")))) &&
                                (!(al_truthy(xa_air_v_has_attr_p(at, "ffi-export")))) &&
                                (!(al_truthy(xa_air_v_has_attr_p(at, "opt-size")))) &&
                                (!((al_len(nm) >= int64_t{3}) && al_string_eq_at(nm, int64_t{0}, "rt_"))) &&
                                (!(al_truthy(xa_air_opt_has_handler_p(blks, int64_t{0}, nb)))));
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

/// Build a map of parameter name -> param index for `i64` parameters of `fn`.
// local
[[nodiscard]] AlVal xa_r8cp_param_idx(auto ps, int64_t k, auto m) {
  if (al_is_null(ps)) {
    return m;
  } else {
    const auto p = al_head(ps);
    return xa_r8cp_param_idx(
      al_tail(ps),
      al_fx_add(k, int64_t{1}),
      al_if(al_equal(al_str(xa_air_v_param_type(p)), "i64"), [&]() { return al_put(m, xa_air_v_param_name(p), k); }, [&]() { return m; })
    );
  }
}

/// True when `i64` param `pnm` is directly used by any comparison (`l.eq`..`l.uge`) or `l.add`/`l.sub` in `fn`.
// local
[[nodiscard]] AlVal xa_r8cp_used_in_cmp_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto pnm) {
  if (i >= n) {
    return nullptr;
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    if ((al_truthy(xa_air_opt_l_cmp_op_p(op)) || al_equal(op, "l.add") || al_equal(op, "l.sub")) &&
      al_truthy(xa_r8ml_ops_use_p(xa_air_inst_args(ins), pnm))) {
      return true;
    } else {
      return xa_r8cp_used_in_cmp_insts(insts, al_fx_add(i, int64_t{1}), n, pnm);
    }
  }
}

/// Block walk for `xa-r8cp-used-in-cmp-insts`.
// local
[[nodiscard]] AlVal xa_r8cp_used_in_cmp_blks(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto pnm) {
  if (b >= nb) {
    return nullptr;
  } else if (al_truthy([&]() -> AlVal {
    const auto iv = xa_air_blk_insts(al_vec_ref(blocks, b));
    return xa_r8cp_used_in_cmp_insts(iv, int64_t{0}, al_len(iv), pnm);
  }())) {
    return true;
  } else {
    return xa_r8cp_used_in_cmp_blks(blocks, al_fx_add(b, int64_t{1}), nb, pnm);
  }
}

/// Collect `((param-idx . const-val) ...)` for constant `imm-i` args in `args` matching interesting `i64` params of `callee`.
// local
[[nodiscard]] AlVal xa_r8cp_match_args(auto args, auto ps, int64_t k, auto cblks, auto cnb, auto acc) {
  if (al_is_null(args) || al_is_null(ps)) {
    return al_reverse(acc);
  } else {
    const auto a = al_head(args);
    const auto p = al_head(ps);
    const auto hit = al_and(
      al_equal(al_str(xa_air_v_param_type(p)), "i64"),
      [&]() -> AlVal {
        return al_and(
          al_eq(xa_air_v_op_tag(a), al_sym("imm-i")),
          [&]() -> AlVal {
            return al_and(
              al_is_int(xa_air_v_op_arg1(a)),
              [&]() -> AlVal {
                return al_and(
                  (!al_is_f64(xa_air_v_op_arg1(a))),
                  [&]() -> AlVal {
                    return xa_r8cp_used_in_cmp_blks(
                      al_narrow<std::vector<AlVal>>(cblks),
                      int64_t{0},
                      al_narrow<int64_t>(cnb),
                      xa_air_v_param_name(p)
                    );
                  }
                );
              }
            );
          }
        );
      }
    );
    return xa_r8cp_match_args(
      al_tail(args),
      al_tail(ps),
      al_fx_add(k, int64_t{1}),
      cblks,
      cnb,
      al_if(al_truthy(hit), [&]() { return al_cons(al_cons(k, xa_air_v_op_arg1(a)), acc); }, [&]() { return acc; })
    );
  }
}

/// Build a unique string key `"callee|k1=v1|..."` for deduplicating specialized clones.
// local
[[nodiscard]] AlVal xa_r8cp_key(auto cnm, auto pairs, auto acc) {
  if (al_is_null(pairs)) {
    return al_cat(cnm, acc);
  } else {
    return xa_r8cp_key(
      cnm,
      al_tail(pairs),
      al_cat(acc, al_cat("|", al_cat(al_str(al_head(al_head(pairs))), al_cat("=", al_str(al_tail(al_head(pairs)))))))
    );
  }
}

/// Build substitution map `{param-name -> (imm-i val)}` from `pairs` and `fn`'s entry block params.
// local
[[nodiscard]] AlVal xa_r8cp_subst_map(auto ps, int64_t k, auto pairs, auto m) {
  if (al_is_null(ps) || al_is_null(pairs)) {
    return m;
  } else if (k == al_head(al_head(pairs))) {
    return xa_r8cp_subst_map(
      al_tail(ps),
      al_fx_add(k, int64_t{1}),
      al_tail(pairs),
      al_put(m, xa_air_v_param_name(al_head(ps)), al_list(al_sym("imm-i"), al_tail(al_head(pairs))))
    );
  } else {
    return xa_r8cp_subst_map(al_tail(ps), al_fx_add(k, int64_t{1}), pairs, m);
  }
}

/// Substitute constant parameters across all instructions and terminators of `blocks[b..nb)`.
// local
[[nodiscard]] AlVal xa_r8cp_subst_blks(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto sm, auto acc) {
  if (b >= nb) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto iv = xa_air_blk_insts(blk);
    const auto niv = xa_r8cp_subst_insts(iv, int64_t{0}, al_len(iv), sm, nullptr);
    const auto tm = xa_air_blk_term(blk);
    const auto ntm = al_if(al_is_null(tm), [&]() { return nullptr; }, [&]() { return xa_air_opt_subst_term(tm, sm); });
    return xa_r8cp_subst_blks(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      sm,
      al_cons(xa_air_mk_blk(
        xa_air_blk_id(blk),
        xa_air_blk_name(blk),
        xa_air_blk_params(blk),
        niv,
        ntm,
        xa_air_blk_attrs(blk)
      ), acc)
    );
  }
}

/// Substitute constant parameters across `insts[i..n)`.
// local
[[nodiscard]] AlVal xa_r8cp_subst_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto sm, auto acc) {
  if (i >= n) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    return xa_r8cp_subst_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      sm,
      al_cons(xa_air_opt_subst_inst(al_vec_ref(insts, i), sm), acc)
    );
  }
}

/// Specialize `callee` (pre-memloop IR) into fresh clone `clone-nm` with `pairs` substituted and run `xa-air-opt-l-fn-pre`.
// local
[[nodiscard]] AlVal xa_r8cp_make_clone(auto callee, auto clone_nm, auto pairs) {
  const auto blks = xa_air_fn_blocks(callee);
  const auto nb = al_len(blks);
  const auto sm = xa_r8cp_subst_map(xa_air_blk_params(al_at_c<0>(blks)), int64_t{0}, pairs, AlMap{});
  const auto nblks = xa_r8cp_subst_blks(blks, int64_t{0}, nb, sm, nullptr);
  const auto f0 = xa_air_mk_fn(
    clone_nm,
    xa_air_fn_params(callee),
    xa_air_fn_rets(callee),
    xa_air_fn_effects(callee),
    xa_air_fn_caps(callee),
    nblks,
    nullptr,
    nullptr,
    nullptr,
    xa_air_fn_attrs(callee)
  );
  return xa_air_opt_l_fn_pre(xa_air_opt_rebuild_fn(f0, nblks));
}

/// Pick a fresh `xfn_<cnm>__cp<cid>` clone name that does not collide with any existing function or label in `all-names`.
// local
[[nodiscard]] AlVal xa_r8cp_fresh_name(auto cnm, int64_t cid, auto all_names) {
  const auto cand = al_cat("xfn_", al_cat(cnm, al_cat("__cp", al_str(cid))));
  if ((!(al_has(all_names, cand))) &&
    (!(al_has(all_names, al_sub(cand, int64_t{4}, al_len(cand)))))) {
    return al_cons(cand, al_fx_add(cid, int64_t{1}));
  } else {
    return xa_r8cp_fresh_name(cnm, al_fx_add(cid, int64_t{1}), all_names);
  }
}

/// Rewrite eligible constant-arg `call.rt` sites in `insts[i..n)` of caller `caller-nm`, adding clones to state `st = (vec clones-rev key-map cid)`.
// local
[[nodiscard]] AlVal xa_r8cp_rw_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto caller_nm, auto fn_map, auto all_names, auto st, auto acc, auto chg) {
  if (i >= n) {
    return al_list(
      al_if(al_truthy(chg), [&]() { return xa_air_list_to_vec(al_reverse(acc)); }, [&]() { return insts; }),
      st,
      chg
    );
  } else {
    const auto ins = al_vec_ref(insts, i);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto as = xa_air_inst_args(ins);
    const auto cid = al_at_c<2>(st);
    const auto cnm = [&]() -> AlVal {
      if (al_equal(op, "call.rt") &&
        al_is_pair(as) &&
        al_eq(xa_air_v_op_tag(al_head(as)), al_sym("imm-sym"))) {
        return al_str(xa_air_v_op_arg1(al_head(as)));
      } else {
        return nullptr;
      }
    }();
    const auto callee = [&]() -> AlVal {
      if ((!al_is_null(cnm)) &&
        (!(al_equal(cnm, caller_nm))) &&
        (cid < int64_t{8}) &&
        al_has(fn_map, cnm)) {
        return al_get(fn_map, cnm);
      } else {
        return nullptr;
      }
    }();
    const auto pairs = [&]() -> AlVal {
      if (al_is_null(callee)) {
        return nullptr;
      } else {
        const auto cblks = xa_air_fn_blocks(callee);
        return xa_r8cp_match_args(
          al_tail(as),
          xa_air_fn_params(callee),
          int64_t{0},
          cblks,
          al_len(cblks),
          nullptr
        );
      }
    }();
    if (al_is_null(pairs)) {
      return xa_r8cp_rw_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        caller_nm,
        fn_map,
        all_names,
        st,
        al_cons(ins, acc),
        chg
      );
    } else {
      const auto key = xa_r8cp_key(cnm, pairs, "");
      const auto km = al_at_c<1>(st);
      const auto existing = al_if(al_has(km, key), [&]() { return al_get(km, key); }, [&]() { return nullptr; });
      const auto fr = al_if((!al_is_null(existing)), [&]() { return al_cons(existing, cid); }, [&]() { return xa_r8cp_fresh_name(cnm, cid, all_names); });
      const auto cl_nm = al_head(fr);
      const auto st1 = [&]() -> AlVal {
        if (!al_is_null(existing)) {
          return st;
        } else {
          const auto cl_fn = xa_r8cp_make_clone(callee, cl_nm, pairs);
          return std::vector<AlVal>{al_cons(cl_fn, al_at_c<0>(st)), al_put(km, key, cl_nm), al_tail(fr)};
        }
      }();
      const auto nins = xa_air_mk_inst(
        xa_air_inst_dsts(ins),
        "call.rt",
        al_cons(al_list(al_sym("imm-sym"), cl_nm), al_tail(as)),
        xa_air_inst_facts(ins),
        xa_air_inst_src(ins),
        xa_air_inst_attrs(ins)
      );
      return xa_r8cp_rw_insts(
        insts,
        al_fx_add(i, int64_t{1}),
        n,
        caller_nm,
        fn_map,
        all_names,
        st1,
        al_cons(nins, acc),
        true
      );
    }
  }
}

/// Rewrite eligible constant-arg `call.rt` sites across all blocks of caller `fn`.
// local
[[nodiscard]] AlVal xa_r8cp_rw_blks(std::vector<AlVal> blocks, int64_t b, int64_t nb, auto caller_nm, auto fn_map, auto all_names, auto st, auto acc, auto chg) {
  if (b >= nb) {
    return al_list(
      al_if(al_truthy(chg), [&]() { return xa_air_list_to_vec(al_reverse(acc)); }, [&]() { return blocks; }),
      st,
      chg
    );
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto iv = xa_air_blk_insts(blk);
    const auto r = xa_r8cp_rw_insts(
      iv,
      int64_t{0},
      al_len(iv),
      caller_nm,
      fn_map,
      all_names,
      st,
      nullptr,
      nullptr
    );
    const auto nblk = [&]() -> AlVal {
      if (al_truthy(al_nth(int64_t{2}, r))) {
        return xa_air_mk_blk(
          xa_air_blk_id(blk),
          xa_air_blk_name(blk),
          xa_air_blk_params(blk),
          al_nth(int64_t{0}, r),
          xa_air_blk_term(blk),
          xa_air_blk_attrs(blk)
        );
      } else {
        return blk;
      }
    }();
    return xa_r8cp_rw_blks(
      blocks,
      al_fx_add(b, int64_t{1}),
      nb,
      caller_nm,
      fn_map,
      all_names,
      al_nth(int64_t{1}, r),
      al_cons(nblk, acc),
      al_or(chg, [&]() -> AlVal { return al_nth(int64_t{2}, r); })
    );
  }
}

/// Index eligible `noguard no-tc` callees (`name -> fn`) without allocating `all-names` when no callee qualifies.
// local
[[nodiscard]] AlVal xa_r8cp_index_callees(auto fns, auto m) {
  if (al_is_null(fns)) {
    return m;
  } else {
    const auto f = al_head(fns);
    return xa_r8cp_index_callees(
      al_tail(fns),
      al_if(al_truthy(xa_r8cp_callee_ok_p(f)), [&]() { return al_put(m, al_str(xa_air_fn_name(f)), f); }, [&]() { return m; })
    );
  }
}

/// Collect all function names in `fns` into set `m` (only invoked when at least one callee qualifies for cloning).
// local
[[nodiscard]] AlVal xa_r8cp_all_names(auto fns, auto m) {
  if (al_is_null(fns)) {
    return m;
  } else {
    return xa_r8cp_all_names(al_tail(fns), al_put(m, al_str(xa_air_fn_name(al_head(fns))), true));
  }
}

/// Pre-index eligible `noguard no-tc` callees before per-function pre-loop so unoptimized `fns0` is not retained.
[[nodiscard]] AlVal xa_air_opt_r8_constprop_index(auto orig_fns) {
  const auto fn_map = xa_r8cp_index_callees(orig_fns, AlMap{});
  if (al_len(fn_map) == int64_t{0}) {
    return nullptr;
  } else {
    return al_cons(fn_map, xa_r8cp_all_names(orig_fns, AlMap{}));
  }
}

/// Walk all module functions rewriting constant-arg `call.rt` sites to specialized clones (emitting clones first for IPRA).
// local
[[nodiscard]] AlVal xa_r8cp_walk_fns(auto fns, auto fn_map, auto all_names, auto st, auto acc) {
  if (al_is_null(fns)) {
    return xa_append_fast(al_reverse(al_at_c<0>(st)), al_reverse(acc));
  } else {
    const auto fn = al_head(fns);
    const auto blks = xa_air_fn_blocks(fn);
    const auto nb = (al_is_vec(blks) ? al_len(blks) : int64_t{0});
    const auto at = xa_air_fn_attrs(fn);
    if ((nb == int64_t{0}) || (!(al_truthy(xa_air_v_has_attr_p(at, "no-tc"))))) {
      return xa_r8cp_walk_fns(al_tail(fns), fn_map, all_names, st, al_cons(fn, acc));
    } else {
      const auto r = xa_r8cp_rw_blks(
        blks,
        int64_t{0},
        nb,
        al_str(xa_air_fn_name(fn)),
        fn_map,
        all_names,
        st,
        nullptr,
        nullptr
      );
      const auto nfn = al_if(al_truthy(al_nth(int64_t{2}, r)), [&]() { return xa_air_opt_rebuild_fn(fn, al_nth(int64_t{0}, r)); }, [&]() { return fn; });
      return xa_r8cp_walk_fns(
        al_tail(fns),
        fn_map,
        all_names,
        al_nth(int64_t{1}, r),
        al_cons(nfn, acc)
      );
    }
  }
}

/// Module-level intra-module constant-argument cloning pass for `noguard no-tc` leaves (matching `-fipa-cp-clone`).
/// Takes pre-indexed `(cons fn-map all-names)` (or nil) from `xa-air-opt-r8-constprop-index` to avoid retaining `orig-fns`.
[[nodiscard]] AlVal xa_air_opt_r8_constprop_mod(auto fns, auto cp_idx) {
  if (al_is_null(cp_idx)) {
    return fns;
  } else {
    return xa_r8cp_walk_fns(
      fns,
      al_head(cp_idx),
      al_tail(cp_idx),
      std::vector<AlVal>{nullptr, AlMap{}, int64_t{0}},
      nullptr
    );
  }
}

/// Collect all block indices `b` where variable `vn` is referenced in `blocks[i..nb)` (stopping once `> 2`).
// local
[[nodiscard]] AlVal xa_r8se_use_blks(std::vector<AlVal> blocks, int64_t i, int64_t nb, auto vn, auto acc) {
  if (i >= nb) {
    return acc;
  } else if (xa_list_len(acc) > int64_t{2}) {
    return acc;
  } else {
    const auto blk = al_vec_ref(blocks, i);
    const auto iv = xa_air_blk_insts(blk);
    const auto tm = xa_air_blk_term(blk);
    const auto hit = al_or(
      xa_r8ml_insts_use_p(iv, int64_t{0}, al_len(iv), vn),
      [&]() -> AlVal {
        return al_and(
          (!al_is_null(tm)),
          [&]() -> AlVal {
            return xa_r8ml_ops_use_p(xa_air_term_args(tm), vn);
          }
        );
      }
    );
    return xa_r8se_use_blks(
      blocks,
      al_fx_add(i, int64_t{1}),
      nb,
      vn,
      al_if(al_truthy(hit), [&]() { return al_cons(i, acc); }, [&]() { return acc; })
    );
  }
}

/// Count total instruction+terminator occurrences of `vn` in `wl` (including `blk-ref` and `sw-arm` args).
// local
[[nodiscard]] AlVal xa_r8se_cnt_ops(auto wl, auto vn, int64_t c) {
  if (al_is_null(wl)) {
    return c;
  } else {
    const auto a = al_head(wl);
    const auto r = al_tail(wl);
    const auto tg = al_if(al_is_pair(a), [&]() { return xa_air_v_op_tag(a); }, [&]() { return nullptr; });
    if (al_eq(tg, al_sym("var")) && al_equal(xa_air_v_op_arg1(a), vn)) {
      return xa_r8se_cnt_ops(r, vn, al_fx_add(c, int64_t{1}));
    } else if (al_eq(tg, al_sym("blk-ref"))) {
      return xa_r8se_cnt_ops(xa_append_fast(xa_air_v_op_arg2(a), r), vn, c);
    } else if (al_eq(tg, al_sym("sw-arm"))) {
      return xa_r8se_cnt_ops(al_cons(al_nth(int64_t{2}, a), r), vn, c);
    } else {
      return xa_r8se_cnt_ops(r, vn, c);
    }
  }
}

/// Count uses of `vn` across `blocks[i..nb)`.
// local
[[nodiscard]] AlVal xa_r8se_uses(std::vector<AlVal> blocks, int64_t i, int64_t nb, auto vn, int64_t c) {
  if ((i >= nb) || (c > int64_t{2})) {
    return c;
  } else {
    const auto blk = al_vec_ref(blocks, i);
    const auto iv = xa_air_blk_insts(blk);
    const auto tm = xa_air_blk_term(blk);
    const auto c1 = xa_r8se_uses_insts(iv, int64_t{0}, al_len(iv), vn, c);
    const auto c2 = al_if(al_is_null(tm), [&]() { return c1; }, [&]() { return xa_r8se_cnt_ops(xa_air_term_args(tm), vn, c1); });
    return xa_r8se_uses(blocks, al_fx_add(i, int64_t{1}), nb, vn, c2);
  }
}

/// Count uses of `vn` in `insts[i..n)`.
// local
[[nodiscard]] AlVal xa_r8se_uses_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto vn, int64_t c) {
  if (i >= n) {
    return c;
  } else {
    return xa_r8se_uses_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      vn,
      xa_r8se_cnt_ops(xa_air_inst_args(al_vec_ref(insts, i)), vn, c)
    );
  }
}

/// Prepend freshly-renamed copies of `(i-shr i-and)` into exclusive single-pred child `ub`, rewrite uses, and mark `cold`.
/// Returns `(list blocks1 next-tag taken1)` with SSA names proven absent from `vt` and `taken`.
// local
[[nodiscard]] AlVal xa_r8se_splice_into(std::vector<AlVal> blocks, int64_t ub, auto i_shr, auto i_and, auto shr_nm, auto and_nm, int64_t tag, auto vt, auto taken) {
  const auto blk = al_vec_ref(blocks, ub);
  const auto iv = xa_air_blk_insts(blk);
  const auto tm = xa_air_blk_term(blk);
  const auto fs = xa_r8_fresh_var(al_cat(shr_nm, "_sk"), tag, vt, taken);
  const auto ns = al_nth(int64_t{0}, fs);
  const auto fa = xa_r8_fresh_var(al_cat(and_nm, "_sk"), tag, vt, al_nth(int64_t{2}, fs));
  const auto na = al_nth(int64_t{0}, fa);
  const auto nt = al_if((al_nth(int64_t{1}, fs) > al_nth(int64_t{1}, fa)), [&]() { return al_nth(int64_t{1}, fs); }, [&]() { return al_nth(int64_t{1}, fa); });
  const auto i1 = xa_air_mk_inst(
    al_list(al_list(ns, "i64")),
    "l.shr",
    xa_air_inst_args(i_shr),
    nullptr,
    nullptr,
    nullptr
  );
  const auto i2 = xa_air_mk_inst(
    al_list(al_list(na, "i64")),
    "l.and",
    al_list(al_list(al_sym("var"), ns), al_nth(int64_t{1}, xa_air_inst_args(i_and))),
    nullptr,
    nullptr,
    nullptr
  );
  const auto sm = al_put(AlMap{}, and_nm, al_list(al_sym("var"), na));
  const auto niv = xa_r8se_rw_insts(iv, int64_t{0}, al_len(iv), sm, al_list(i2, i1));
  const auto ntm = al_if(al_is_null(tm), [&]() { return nullptr; }, [&]() { return xa_air_opt_subst_term(tm, sm); });
  const auto at = xa_air_blk_attrs(blk);
  const auto nat = al_if(al_truthy(xa_air_v_has_attr_p(at, "cold")), [&]() { return at; }, [&]() { return al_cons("cold", at); });
  return al_list(
    al_vec_set(blocks, ub, xa_air_mk_blk(
      xa_air_blk_id(blk),
      xa_air_blk_name(blk),
      xa_air_blk_params(blk),
      niv,
      ntm,
      nat
    )),
    nt,
    al_nth(int64_t{2}, fa)
  );
}

/// Substitute `sm` across `insts[i..n)` onto reversed prefix `acc`.
// local
[[nodiscard]] AlVal xa_r8se_rw_insts(std::vector<AlVal> insts, int64_t i, int64_t n, auto sm, auto acc) {
  if (i >= n) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    return xa_r8se_rw_insts(
      insts,
      al_fx_add(i, int64_t{1}),
      n,
      sm,
      al_cons(xa_air_opt_subst_inst(al_vec_ref(insts, i), sm), acc)
    );
  }
}

/// True when every block in `ubs` is a non-entry single-pred non-loop block distinct from `src-b`.
// local
[[nodiscard]] AlVal xa_r8se_ubs_ok_p(auto ubs, int64_t src_b, std::vector<AlVal> blocks, auto pc_m) {
  if (al_is_null(ubs)) {
    return true;
  } else if ((al_head(ubs) <= int64_t{0}) ||
    (al_head(ubs) == src_b) ||
    al_truthy([&]() -> AlVal {
      const auto b = al_vec_ref(blocks, al_head(ubs));
      return al_or(
        xa_r8ml_lh_p(b),
        [&]() -> AlVal {
          return (!(xa_r8ml_pc(pc_m, xa_air_blk_name(b)) == int64_t{1}));
        }
      );
    }())) {
    return nullptr;
  } else {
    return xa_r8se_ubs_ok_p(al_tail(ubs), src_b, blocks, pc_m);
  }
}

/// Scan block `b` for a leading `(l.shr x K); (l.and shr M)` pair unused in `b` and used only in 1..2 single-pred
/// non-loop descendant blocks; sink it into those blocks so the hot non-matching branch skips the extract.
// local
[[nodiscard]] AlVal xa_r8se_scan(auto fn, std::vector<AlVal> blocks, int64_t b, int64_t nb, auto pc_m, int64_t tag) {
  if (b >= nb) {
    return fn;
  } else {
    const auto blk = al_vec_ref(blocks, b);
    const auto iv = xa_air_blk_insts(blk);
    const auto ni = al_len(iv);
    if ((ni < int64_t{3}) || al_truthy(xa_r8ml_lh_p(blk))) {
      return xa_r8se_scan(fn, blocks, al_fx_add(b, int64_t{1}), nb, pc_m, tag);
    } else {
      const auto i0 = al_at_c<0>(iv);
      const auto i1 = al_at_c<1>(iv);
      const auto d0 = xa_air_inst_dsts(i0);
      const auto d1 = xa_air_inst_dsts(i1);
      const auto a0 = xa_air_inst_args(i0);
      const auto a1 = xa_air_inst_args(i1);
      const auto ok0 = (al_equal(al_str(xa_air_inst_op(i0)), "l.shr") &&
        al_equal(al_str(xa_air_inst_op(i1)), "l.and") &&
        al_is_null(xa_air_inst_attrs(i0)) &&
        al_is_null(xa_air_inst_attrs(i1)) &&
        al_is_pair(d0) &&
        al_is_null(al_tail(d0)) &&
        al_is_pair(d1) &&
        al_is_null(al_tail(d1)) &&
        al_equal(al_str(xa_air_v_param_type(al_head(d0))), "i64") &&
        al_equal(al_str(xa_air_v_param_type(al_head(d1))), "i64") &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a0)), al_sym("imm-i")) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, a1)), al_sym("var")) &&
        al_equal(xa_air_v_op_arg1(al_nth(int64_t{0}, a1)), xa_air_v_dst_name(al_head(d0))) &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, a1)), al_sym("imm-i")));
      if (!al_truthy(ok0)) {
        return xa_r8se_scan(fn, blocks, al_fx_add(b, int64_t{1}), nb, pc_m, tag);
      } else {
        const auto sn = xa_air_v_dst_name(al_head(d0));
        const auto an = xa_air_v_dst_name(al_head(d1));
        const auto ubs = al_if((xa_r8se_uses(blocks, int64_t{0}, nb, sn, int64_t{0}) == int64_t{1}), [&]() { return xa_r8se_use_blks(blocks, int64_t{0}, nb, an, nullptr); }, [&]() { return nullptr; });
        if (al_is_null(ubs) ||
          (xa_list_len(ubs) > int64_t{2}) ||
          (!(al_truthy(xa_r8se_ubs_ok_p(ubs, b, blocks, pc_m))))) {
          return xa_r8se_scan(fn, blocks, al_fx_add(b, int64_t{1}), nb, pc_m, tag);
        } else {
          const auto niv = xa_r8se_rw_insts(iv, int64_t{2}, ni, AlMap{}, nullptr);
          const auto b0 = al_vec_set(blocks, b, xa_air_mk_blk(
            xa_air_blk_id(blk),
            xa_air_blk_name(blk),
            xa_air_blk_params(blk),
            niv,
            xa_air_blk_term(blk),
            xa_air_blk_attrs(blk)
          ));
          const auto sr = xa_r8se_splice_all(ubs, b0, i0, i1, sn, an, tag, xa_air_fn_valtbl(fn), AlMap{});
          const auto nfn = xa_air_opt_rebuild_fn(fn, al_nth(int64_t{0}, sr));
          return xa_r8se_scan(
            nfn,
            xa_air_fn_blocks(nfn),
            al_fx_add(b, int64_t{1}),
            nb,
            pc_m,
            al_nth(int64_t{1}, sr)
          );
        }
      }
    }
  }
}

/// Splice `(i0, i1)` into each target block in `ubs`; returns `(list blocks1 next-tag taken1)`.
// local
[[nodiscard]] AlVal xa_r8se_splice_all(auto ubs, std::vector<AlVal> blocks, auto i0, auto i1, auto sn, auto an, int64_t tag, auto vt, auto taken) {
  if (al_is_null(ubs)) {
    return al_list(blocks, tag, taken);
  } else {
    const auto r = xa_r8se_splice_into(blocks, al_head(ubs), i0, i1, sn, an, tag, vt, taken);
    return xa_r8se_splice_all(
      al_tail(ubs),
      al_nth(int64_t{0}, r),
      i0,
      i1,
      sn,
      an,
      al_nth(int64_t{1}, r),
      vt,
      al_nth(int64_t{2}, r)
    );
  }
}

/// General-purpose pass sinking unused leading bitfield extracts out of branch headers into exclusive cold children.
[[nodiscard]] AlVal xa_air_opt_r8_sink_extract_fn(auto fn) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = (al_is_vec(blocks) ? al_len(blocks) : int64_t{0});
  const auto at = xa_air_fn_attrs(fn);
  if ((nb < int64_t{4}) ||
    (!(al_truthy(xa_air_v_has_attr_p(at, "noguard")))) ||
    al_truthy(xa_air_v_has_attr_p(at, "opt-size")) ||
    al_truthy(xa_air_v_has_attr_p(at, "isr")) ||
    al_truthy(xa_air_opt_has_handler_p(blocks, int64_t{0}, nb))) {
    return fn;
  } else {
    const auto pc_m = al_tail(xa_r8ml_scan_blks(blocks, int64_t{0}, nb, AlMap{}, AlMap{}));
    return xa_r8se_scan(fn, blocks, int64_t{0}, nb, pc_m, int64_t{0});
  }
}

/// True when `blk` is an empty zero-param non-header block whose terminator is `(ret (i K))`, returning `K` or nil.
// local
[[nodiscard]] AlVal xa_r8cr_ret_const(auto blk) {
  const auto iv = xa_air_blk_insts(blk);
  const auto tm = xa_air_blk_term(blk);
  const auto at = xa_air_blk_attrs(blk);
  if (al_is_null(xa_air_blk_params(blk)) &&
    ((al_is_vec(iv) ? al_len(iv) : int64_t{0}) == int64_t{0}) &&
    (!(al_truthy(xa_air_v_has_attr_p(at, "loop-header")))) &&
    (!(al_truthy(xa_air_v_has_attr_p(at, "handler")))) &&
    (!al_is_null(tm)) &&
    al_equal(al_str(xa_air_term_op(tm)), "ret") &&
    al_truthy([&]() -> AlVal {
      const auto as = xa_air_term_args(tm);
      return (al_is_pair(as) &&
        al_is_null(al_tail(as)) &&
        al_is_pair(al_head(as)) &&
        al_eq(xa_air_v_op_tag(al_head(as)), al_sym("imm-i")));
    }())) {
    return xa_air_v_op_arg1(al_head(xa_air_term_args(tm)));
  } else {
    return nullptr;
  }
}

/// Scan `blocks[i..n)` collecting `{const-val -> canonical-bname}`, `{old-bname -> canonical-bname}`,
/// whether any loop header exists, and whether any positive/other return exists.
// local
[[nodiscard]] AlVal xa_r8cr_scan(auto blocks, int64_t i, int64_t n, auto canon_m, auto redir_m, auto has_lh, auto has_other) {
  if (i >= n) {
    return al_list(canon_m, redir_m, has_lh, has_other);
  } else {
    const auto blk = al_vec_ref(blocks, i);
    const auto at = xa_air_blk_attrs(blk);
    const auto lh1 = al_or(has_lh, [&]() -> AlVal { return xa_air_v_has_attr_p(at, "loop-header"); });
    const auto k = al_if((i == int64_t{0}), [&]() { return nullptr; }, [&]() { return xa_r8cr_ret_const(blk); });
    if (al_is_null(k)) {
      const auto tm = xa_air_blk_term(blk);
      const auto oth1 = al_or(
        has_other,
        [&]() -> AlVal {
          return ((!al_is_null(tm)) && al_equal(al_str(xa_air_term_op(tm)), "ret"));
        }
      );
      return xa_r8cr_scan(blocks, al_fx_add(i, int64_t{1}), n, canon_m, redir_m, lh1, oth1);
    } else {
      const auto bn = xa_air_blk_name(blk);
      const auto oth1 = al_or(has_other, [&]() -> AlVal { return (k > int64_t{0}); });
      if (al_has(canon_m, k)) {
        return xa_r8cr_scan(
          blocks,
          al_fx_add(i, int64_t{1}),
          n,
          canon_m,
          al_put(redir_m, bn, al_get(canon_m, k)),
          lh1,
          oth1
        );
      } else {
        return xa_r8cr_scan(
          blocks,
          al_fx_add(i, int64_t{1}),
          n,
          al_put(canon_m, k, bn),
          redir_m,
          lh1,
          oth1
        );
      }
    }
  }
}

/// Rewrite `blk-ref` targets (including inside `sw-arm`) in terminator arg list `args` using `redir-m`.
// local
[[nodiscard]] AlVal xa_r8cr_rw_args(auto args, auto redir_m, auto acc) {
  if (al_is_null(args)) {
    return al_reverse(acc);
  } else {
    const auto a = al_head(args);
    const auto tg = al_if(al_is_pair(a), [&]() { return xa_air_v_op_tag(a); }, [&]() { return nullptr; });
    return xa_r8cr_rw_args(
      al_tail(args),
      redir_m,
      al_cons([&]() -> AlVal {
        if (al_eq(tg, al_sym("blk-ref")) && al_has(redir_m, xa_air_v_op_arg1(a))) {
          return al_list(al_sym("blk-ref"), al_get(redir_m, xa_air_v_op_arg1(a)), xa_air_v_op_arg2(a));
        } else if (al_eq(tg, al_sym("sw-arm")) &&
          al_is_pair(al_nth(int64_t{2}, a)) &&
          al_eq(xa_air_v_op_tag(al_nth(int64_t{2}, a)), al_sym("blk-ref")) &&
          al_has(redir_m, xa_air_v_op_arg1(al_nth(int64_t{2}, a)))) {
          return al_list(
            al_sym("sw-arm"),
            al_nth(int64_t{1}, a),
            al_list(
              al_sym("blk-ref"),
              al_get(redir_m, xa_air_v_op_arg1(al_nth(int64_t{2}, a))),
              xa_air_v_op_arg2(al_nth(int64_t{2}, a))
            )
          );
        } else {
          return a;
        }
      }(), acc)
    );
  }
}

/// Rewrite terminator `tm` targets via `redir-m`, and mark canonical `<= 0` return blocks `cold` in `cold-m`.
// local
[[nodiscard]] AlVal xa_r8cr_rewrite(auto blocks, int64_t i, int64_t n, int64_t oid, auto redir_m, auto cold_m, auto acc) {
  if (i >= n) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    const auto blk = al_vec_ref(blocks, i);
    const auto bn = xa_air_blk_name(blk);
    if (al_has(redir_m, bn)) {
      return xa_r8cr_rewrite(blocks, al_fx_add(i, int64_t{1}), n, oid, redir_m, cold_m, acc);
    } else {
      const auto tm = xa_air_blk_term(blk);
      const auto ntm = [&]() -> AlVal {
        if (al_is_null(tm)) {
          return tm;
        } else {
          return xa_air_mk_term(
            xa_air_term_op(tm),
            xa_r8cr_rw_args(xa_air_term_args(tm), redir_m, nullptr),
            xa_air_term_src(tm),
            xa_air_term_attrs(tm)
          );
        }
      }();
      const auto at = xa_air_blk_attrs(blk);
      const auto nat = al_if((al_has(cold_m, bn) && (!(al_truthy(xa_air_v_has_attr_p(at, "cold"))))), [&]() { return al_cons("cold", at); }, [&]() { return at; });
      const auto nb = xa_air_mk_blk(oid, bn, xa_air_blk_params(blk), xa_air_blk_insts(blk), ntm, nat);
      return xa_r8cr_rewrite(
        blocks,
        al_fx_add(i, int64_t{1}),
        n,
        al_fx_add(oid, int64_t{1}),
        redir_m,
        cold_m,
        al_cons(nb, acc)
      );
    }
  }
}

/// Build `{bname -> t}` of canonical `k <= 0` constant-return blocks to mark cold when `has-other` is true.
// local
[[nodiscard]] AlVal xa_r8cr_cold_set(auto ks, auto canon_m, auto has_other, auto m) {
  if (al_is_null(ks)) {
    return m;
  } else {
    const auto k = al_head(ks);
    return xa_r8cr_cold_set(
      al_tail(ks),
      canon_m,
      has_other,
      al_if((al_truthy(has_other) && (k <= int64_t{0})), [&]() { return al_put(m, al_get(canon_m, k), true); }, [&]() { return m; })
    );
  }
}

/// General-purpose AIR-L pass merging duplicate empty `(ret (i K))` exit blocks and sinking `K <= 0` error returns
/// out of loop bodies into the cold tail of loopy `noguard` functions (eliminates inline error epilogues & trampolines).
[[nodiscard]] AlVal xa_air_opt_r8_cold_ret_fn(auto fn) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = (al_is_vec(blocks) ? al_len(blocks) : int64_t{0});
  const auto at = xa_air_fn_attrs(fn);
  if ((nb < int64_t{6}) ||
    (!(al_truthy(xa_air_v_has_attr_p(at, "noguard")))) ||
    al_truthy(xa_air_v_has_attr_p(at, "isr")) ||
    al_truthy(xa_air_opt_has_handler_p(blocks, int64_t{0}, nb))) {
    return fn;
  } else {
    const auto sc = xa_r8cr_scan(blocks, int64_t{0}, nb, AlMap{}, AlMap{}, nullptr, nullptr);
    const auto canon_m = al_nth(int64_t{0}, sc);
    const auto redir_m = al_nth(int64_t{1}, sc);
    const auto has_lh = al_nth(int64_t{2}, sc);
    const auto has_other = al_nth(int64_t{3}, sc);
    if ((!al_truthy(has_lh)) || (al_len(redir_m) < int64_t{2})) {
      return fn;
    } else {
      const auto cold_m = xa_r8cr_cold_set(al_map_keys(canon_m), canon_m, has_other, AlMap{});
      const auto nblks = xa_r8cr_rewrite(blocks, int64_t{0}, nb, int64_t{0}, redir_m, cold_m, nullptr);
      return xa_air_opt_rebuild_fn(fn, nblks);
    }
  }
}

/// True when `args-t` and `args-f` are equal except at one slot where `args-f` has `v-op` and `args-t` has `(var v1)`.
// local
[[nodiscard]] AlVal xa_r8ic_args_match(auto at, auto af, auto v_op, auto v1, auto hits) {
  if (al_is_null(at) && al_is_null(af)) {
    return (hits == int64_t{1});
  } else if (al_is_null(at) || al_is_null(af)) {
    return nullptr;
  } else if (al_equal(al_head(at), al_head(af))) {
    return xa_r8ic_args_match(al_tail(at), al_tail(af), v_op, v1, hits);
  } else if (al_equal(al_head(af), v_op) &&
    al_is_pair(al_head(at)) &&
    al_eq(xa_air_v_op_tag(al_head(at)), al_sym("var")) &&
    al_equal(xa_air_v_op_arg1(al_head(at)), v1)) {
    return xa_r8ic_args_match(al_tail(at), al_tail(af), v_op, v1, al_fx_add(hits, int64_t{1}));
  } else {
    return nullptr;
  }
}

/// Inspect single-pred empty-param block `inc-blk` for `(= (v1 i64) (l.add v (imm-i 1))); (jump (blk-ref jnm args-t))`.
// local
[[nodiscard]] AlVal xa_r8ic_match_arm(auto inc_blk, auto jref) {
  const auto iv = xa_air_blk_insts(inc_blk);
  const auto tm = xa_air_blk_term(inc_blk);
  const auto at = xa_air_blk_attrs(inc_blk);
  if (!(al_is_null(xa_air_blk_params(inc_blk)) &&
    (al_len(iv) == int64_t{1}) &&
    (!(al_truthy(xa_air_v_has_attr_p(at, "loop-header")))) &&
    (!(al_truthy(xa_air_v_has_attr_p(at, "handler")))) &&
    (!al_is_null(tm)) &&
    al_equal(al_str(xa_air_term_op(tm)), "jump") &&
    al_truthy([&]() -> AlVal {
      const auto tas = xa_air_term_args(tm);
      return (al_is_pair(tas) &&
        al_is_null(al_tail(tas)) &&
        al_eq(xa_air_v_op_tag(al_head(tas)), al_sym("blk-ref")) &&
        al_equal(xa_air_v_op_arg1(al_head(tas)), xa_air_v_op_arg1(jref)));
    }()))) {
    return nullptr;
  } else {
    const auto ins = al_at_c<0>(iv);
    const auto op = al_str(xa_air_inst_op(ins));
    const auto ds = xa_air_inst_dsts(ins);
    const auto as = xa_air_inst_args(ins);
    const auto args_t = xa_air_v_op_arg2(al_head(xa_air_term_args(tm)));
    const auto args_f = xa_air_v_op_arg2(jref);
    if (al_equal(op, "l.add") &&
      al_is_pair(ds) &&
      al_is_null(al_tail(ds)) &&
      al_equal(al_str(xa_air_v_param_type(al_head(ds))), "i64") &&
      al_is_pair(as) &&
      al_is_pair(al_tail(as)) &&
      al_is_null(al_tail(al_tail(as))) &&
      al_is_pair(al_nth(int64_t{1}, as)) &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("imm-i")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, as)), int64_t{1}) &&
      al_truthy(xa_r8ic_args_match(
        args_t,
        args_f,
        al_nth(int64_t{0}, as),
        xa_air_v_param_name(al_head(ds)),
        int64_t{0}
      ))) {
      return al_list(xa_air_v_param_name(al_head(ds)), al_nth(int64_t{0}, as), args_t);
    } else {
      return nullptr;
    }
  }
}

/// Scan blocks rewriting `(br cmp (blk-ref B_inc nil) (blk-ref B_join args-f))` into branchless `l.zext` + `l.add`.
// local
[[nodiscard]] AlVal xa_r8ic_scan(auto blocks, int64_t i, int64_t n, auto bidx, auto pc_m, auto vt, auto drop_m, int64_t tag, auto taken, auto acc, auto chg) {
  if (i >= n) {
    if (al_truthy(chg)) {
      return al_cons(xa_r8ic_prune(al_reverse(acc), drop_m, int64_t{0}, nullptr), true);
    } else {
      return al_cons(blocks, nullptr);
    }
  } else {
    const auto blk = al_vec_ref(blocks, i);
    const auto bn = xa_air_blk_name(blk);
    const auto tm = xa_air_blk_term(blk);
    if (al_has(drop_m, bn) || al_is_null(tm) || (!(al_equal(al_str(xa_air_term_op(tm)), "br")))) {
      return xa_r8ic_scan(
        blocks,
        al_fx_add(i, int64_t{1}),
        n,
        bidx,
        pc_m,
        vt,
        drop_m,
        tag,
        taken,
        al_cons(blk, acc),
        chg
      );
    } else {
      const auto tas = xa_air_term_args(tm);
      const auto c_op = al_nth(int64_t{0}, tas);
      const auto tref = al_nth(int64_t{1}, tas);
      const auto fref = al_nth(int64_t{2}, tas);
      const auto tnm = xa_air_v_op_arg1(tref);
      const auto tid = [&]() -> AlVal {
        if (al_is_null(xa_air_v_op_arg2(tref)) &&
          al_has(pc_m, tnm) &&
          (al_get(pc_m, tnm) == int64_t{1}) &&
          (!(al_equal(tnm, bn))) &&
          al_has(bidx, tnm)) {
          return al_get(bidx, tnm);
        } else {
          return int64_t{-1};
        }
      }();
      const auto m = al_if((tid > int64_t{0}), [&]() { return xa_r8ic_match_arm(al_vec_ref(blocks, tid), fref); }, [&]() { return nullptr; });
      if (al_is_null(m)) {
        return xa_r8ic_scan(
          blocks,
          al_fx_add(i, int64_t{1}),
          n,
          bidx,
          pc_m,
          vt,
          drop_m,
          tag,
          taken,
          al_cons(blk, acc),
          chg
        );
      } else {
        const auto v1 = al_nth(int64_t{0}, m);
        const auto v_op = al_nth(int64_t{1}, m);
        const auto args_t = al_nth(int64_t{2}, m);
        const auto fr = xa_r8_fresh_var("_r8ic_", tag, vt, taken);
        const auto vz = al_nth(int64_t{0}, fr);
        const auto i_z = xa_air_mk_inst(
          al_list(al_list(vz, "i64")),
          "l.zext",
          al_list(al_list(al_sym("imm-type"), "i64"), c_op),
          nullptr,
          nullptr,
          nullptr
        );
        const auto i_a = xa_air_mk_inst(
          al_list(al_list(v1, "i64")),
          "l.add",
          al_list(v_op, al_list(al_sym("var"), vz)),
          nullptr,
          nullptr,
          nullptr
        );
        const auto iv = xa_air_blk_insts(blk);
        const auto niv = xa_air_opt_licm_vec_append(iv, int64_t{0}, al_len(iv), al_list(i_z, i_a), nullptr);
        const auto ntm = xa_air_mk_term(
          "jump",
          al_list(al_list(al_sym("blk-ref"), xa_air_v_op_arg1(fref), args_t)),
          xa_air_term_src(tm),
          xa_air_term_attrs(tm)
        );
        const auto nblk = xa_air_mk_blk(
          xa_air_blk_id(blk),
          bn,
          xa_air_blk_params(blk),
          niv,
          ntm,
          xa_air_blk_attrs(blk)
        );
        return xa_r8ic_scan(
          blocks,
          al_fx_add(i, int64_t{1}),
          n,
          bidx,
          pc_m,
          vt,
          al_put(drop_m, tnm, true),
          al_nth(int64_t{1}, fr),
          al_nth(int64_t{2}, fr),
          al_cons(nblk, acc),
          true
        );
      }
    }
  }
}

/// Drop eliminated `B_inc` blocks in `drop-m` and renumber block IDs sequentially.
// local
[[nodiscard]] AlVal xa_r8ic_prune(auto xs, auto drop_m, int64_t oid, auto acc) {
  if (al_is_null(xs)) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    const auto b = al_head(xs);
    if (al_has(drop_m, xa_air_blk_name(b))) {
      return xa_r8ic_prune(al_tail(xs), drop_m, oid, acc);
    } else {
      return xa_r8ic_prune(
        al_tail(xs),
        drop_m,
        al_fx_add(oid, int64_t{1}),
        al_cons(xa_air_mk_blk(
          oid,
          xa_air_blk_name(b),
          xa_air_blk_params(b),
          xa_air_blk_insts(b),
          xa_air_blk_term(b),
          xa_air_blk_attrs(b)
        ), acc)
      );
    }
  }
}

/// General-purpose if-conversion of single-instruction conditional `+1` increments (`if (c) x += 1`) into `l.zext + l.add`.
[[nodiscard]] AlVal xa_air_opt_r8_ifconv_inc_fn(auto fn) {
  const auto blocks = xa_air_fn_blocks(fn);
  const auto nb = (al_is_vec(blocks) ? al_len(blocks) : int64_t{0});
  const auto bidx = xa_air_fn_blkidx(fn);
  const auto at = xa_air_fn_attrs(fn);
  if ((nb < int64_t{3}) ||
    al_is_null(bidx) ||
    (!(al_truthy(xa_air_v_has_attr_p(at, "noguard")))) ||
    al_truthy(xa_air_v_has_attr_p(at, "isr")) ||
    al_truthy(xa_air_opt_has_handler_p(blocks, int64_t{0}, nb))) {
    return fn;
  } else {
    const auto pc_m = al_tail(xa_r8ml_scan_blks(blocks, int64_t{0}, nb, AlMap{}, AlMap{}));
    const auto r = xa_r8ic_scan(
      blocks,
      int64_t{0},
      nb,
      bidx,
      pc_m,
      xa_air_fn_valtbl(fn),
      AlMap{},
      int64_t{0},
      AlMap{},
      nullptr,
      nullptr
    );
    if (al_truthy(al_tail(r))) {
      return xa_air_opt_rebuild_fn(fn, al_head(r));
    } else {
      return fn;
    }
  }
}

/// Lexicographical `<` on two ASCII identifier strings for canonicalizing commutative sum atoms.
// local
[[nodiscard]] AlVal xa_air_rt_s_str_lt_loop(auto a, auto b, int64_t i, int64_t na, int64_t nb) {
  if (i >= na) {
    return (na < nb);
  } else if (i >= nb) {
    return nullptr;
  } else if (!(al_at(a, i) == al_at(b, i))) {
    return (al_at(a, i) < al_at(b, i));
  } else {
    return xa_air_rt_s_str_lt_loop(a, b, al_fx_add(i, int64_t{1}), na, nb);
  }
}

/// Canonical synthetic DBM atom name `"xa-s-sum|a|b"` (with `a <= b`) representing wrapping 64-bit `(+ a b)`.
[[nodiscard]] AlVal xa_air_rt_s_sum_atom(auto a, auto b) {
  if (al_truthy(xa_air_rt_s_str_lt_loop(a, b, int64_t{0}, al_len(a), al_len(b)))) {
    return al_cat("xa-s-sum|", al_cat(a, al_cat("|", b)));
  } else {
    return al_cat("xa-s-sum|", al_cat(b, al_cat("|", a)));
  }
}

/// True when DBM atom `s` is a synthetic sum atom `"xa-s-sum|a|b"`.
[[nodiscard]] AlVal xa_air_rt_s_sum_atom_p(auto s) {
  return ((al_len(s) > int64_t{10}) && al_equal(al_sub(s, int64_t{0}, int64_t{9}), "xa-s-sum|"));
}

/// Extracts `(a . b)` from synthetic sum atom `"xa-s-sum|a|b"`, or nil if malformed (or containing an extra `'|'`).
[[nodiscard]] AlVal xa_air_rt_s_sum_parts(auto s) {
  if (!al_truthy(xa_air_rt_s_sum_atom_p(s))) {
    return nullptr;
  } else {
    const auto bar = xa_air_rt_s_find_bar(s, int64_t{9}, al_len(s));
    if ((bar < int64_t{0}) ||
      (xa_air_rt_s_find_bar(s, al_fx_add(bar, int64_t{1}), al_len(s)) >= int64_t{0})) {
      return nullptr;
    } else {
      return al_cons(al_sub(s, int64_t{9}, bar), al_sub(s, al_fx_add(bar, int64_t{1}), al_len(s)));
    }
  }
}

/// Finds the first `'|'` (ASCII 124) in `s[i..n)`, or -1.
// local
[[nodiscard]] AlVal xa_air_rt_s_find_bar(auto s, int64_t i, int64_t n) {
  if (i >= n) {
    return int64_t{-1};
  } else if (al_at(s, i) == int64_t{124}) {
    return i;
  } else {
    return xa_air_rt_s_find_bar(s, al_fx_add(i, int64_t{1}), n);
  }
}

/// True when identifier string `s` contains no `'|'` delimiter (safe for `"xa-s-sum|a|b"` encoding).
// local
[[nodiscard]] AlVal xa_air_rt_s_no_bar_p(auto s) {
  return (xa_air_rt_s_find_bar(s, int64_t{0}, al_len(s)) < int64_t{0});
}

/// Collects every `"xa-s-sum|a|b"` atom in `atoms` where either `a == nm` or `b == nm`.
[[nodiscard]] AlVal xa_air_rt_s_sum_atoms_for(auto atoms, auto nm, auto acc) {
  if (al_is_null(atoms)) {
    return acc;
  } else {
    const auto a = al_head(atoms);
    const auto ps = xa_air_rt_s_sum_parts(a);
    const auto hit = ((!al_is_null(ps)) && (al_equal(al_head(ps), nm) || al_equal(al_tail(ps), nm)));
    return xa_air_rt_s_sum_atoms_for(
      al_tail(atoms),
      nm,
      al_if(al_truthy(hit), [&]() { return al_cons(a, acc); }, [&]() { return acc; })
    );
  }
}

/// Returns true when `(a + b)` is provably nonnegative and free of signed 64-bit overflow under `fs`.
/// Holds either via constant upper bounds `ha + hb <= INT64_MAX`, or via the exact signed nonneg sum theorem:
/// if `0 <= a`, `0 <= b`, and `0 <= (a +_64 b)`, then `a + b <= 2^64 - 2` cannot lie in `[2^63, 2^64 - 2]`, so `a + b <= INT64_MAX`.
[[nodiscard]] AlVal xa_air_rt_s_sum_noovf_p(auto fs, auto a, auto b) {
  if (!(al_truthy(xa_air_rt_s_no_bar_p(a)) && al_truthy(xa_air_rt_s_no_bar_p(b)))) {
    return nullptr;
  } else {
    const auto z = xa_air_rt_s_zero();
    const auto la = xa_air_rt_s_bound(fs, z, a);
    const auto lb = xa_air_rt_s_bound(fs, z, b);
    if (!((!al_is_null(la)) && (la <= int64_t{0}) && (!al_is_null(lb)) && (lb <= int64_t{0}))) {
      return nullptr;
    } else {
      const auto ls = xa_air_rt_s_bound(fs, z, xa_air_rt_s_sum_atom(a, b));
      if ((!al_is_null(ls)) && (ls <= int64_t{0})) {
        return true;
      } else {
        const auto ha = xa_air_rt_s_bound(fs, a, z);
        const auto hb = xa_air_rt_s_bound(fs, b, z);
        return ((!al_is_null(ha)) && (!al_is_null(hb)) && ((ha + hb) <= int64_t{9223372036854775807LL}));
      }
    }
  }
}

/// Propagates lower-bound facts `other + lo_v <= sum` for every overflow-free `"xa-s-sum|a|b"` mentioning `v`.
[[nodiscard]] AlVal xa_air_rt_s_prop_sum_lb(auto atoms, auto v, auto fs) {
  if (al_is_null(atoms)) {
    return fs;
  } else {
    const auto sa = al_head(atoms);
    const auto ps = xa_air_rt_s_sum_parts(sa);
    const auto fs1 = [&]() -> AlVal {
      if ((!al_is_null(ps)) && al_truthy(xa_air_rt_s_sum_noovf_p(fs, al_head(ps), al_tail(ps)))) {
        const auto z = xa_air_rt_s_zero();
        const auto other = al_if(al_equal(al_head(ps), v), [&]() { return al_tail(ps); }, [&]() { return al_head(ps); });
        const auto lv = xa_air_rt_s_bound(fs, z, v);
        if ((!al_is_null(lv)) && (lv <= int64_t{0}) && al_truthy(xa_air_rt_s_small_p(lv))) {
          return xa_air_rt_s_fact_add(fs, other, sa, lv);
        } else {
          return fs;
        }
      } else {
        return fs;
      }
    }();
    return xa_air_rt_s_prop_sum_lb(al_tail(atoms), v, fs1);
  }
}

/// When checking slice access at `idx = (+ a k)` (nonneg), checks whether some `"xa-s-sum|a|b"` in `fs` has
/// `k - b <= -w` and `xa-s-sum|a|b <= n` (with overflow-free `a + b`), proving `0 <= a + k <= n - w`.
[[nodiscard]] AlVal xa_air_rt_s_sum_inbounds_p(auto idx, auto n, auto w, auto env, auto fs) {
  if (!(al_truthy(xa_air_rt_s_form_p(idx, int64_t{3})) &&
    al_eq(al_head(idx), al_sym("+")) &&
    al_is_sym(al_nth(int64_t{1}, idx)) &&
    al_is_sym(al_nth(int64_t{2}, idx)))) {
    return nullptr;
  } else {
    const auto a = al_str(al_nth(int64_t{1}, idx));
    const auto b = al_str(al_nth(int64_t{2}, idx));
    const auto z = xa_air_rt_s_zero();
    if (!(al_eq(xa_sb_get_val(a, env), al_sym("i64")) &&
      al_eq(xa_sb_get_val(b, env), al_sym("i64")) &&
      al_truthy(xa_air_rt_s_prove(fs, z, a, int64_t{0})) &&
      al_truthy(xa_air_rt_s_prove(fs, z, b, int64_t{0})))) {
      return nullptr;
    } else {
      return xa_air_rt_s_sum_inb_scan(xa_air_rt_s_atoms(fs, nullptr), a, b, n, w, fs);
    }
  }
}

/// Scans DBM atoms for a sum atom sharing one operand with `a + b` whose other operand dominates by at least `w`.
// local
[[nodiscard]] AlVal xa_air_rt_s_sum_inb_scan(auto atoms, auto a, auto b, auto n, auto w, auto fs) {
  if (al_is_null(atoms)) {
    return nullptr;
  } else {
    const auto sa = al_head(atoms);
    const auto ps = xa_air_rt_s_sum_parts(sa);
    if ((!al_is_null(ps)) &&
      al_truthy(xa_air_rt_s_sum_noovf_p(fs, al_head(ps), al_tail(ps))) &&
      al_truthy(xa_air_rt_s_prove(fs, sa, n, int64_t{0})) &&
      ((al_equal(al_head(ps), a) &&
          al_truthy(xa_air_rt_s_prove(fs, b, al_tail(ps), (int64_t{0} - w)))) ||
        (al_equal(al_tail(ps), a) &&
          al_truthy(xa_air_rt_s_prove(fs, b, al_head(ps), (int64_t{0} - w)))) ||
        (al_equal(al_head(ps), b) &&
          al_truthy(xa_air_rt_s_prove(fs, a, al_tail(ps), (int64_t{0} - w)))) ||
        (al_equal(al_tail(ps), b) &&
          al_truthy(xa_air_rt_s_prove(fs, a, al_head(ps), (int64_t{0} - w)))))) {
      return true;
    } else {
      return xa_air_rt_s_sum_inb_scan(al_tail(atoms), a, b, n, w, fs);
    }
  }
}

/// Matches `(+ s1 s2)` where both operands are pipe-free i64 locals in `env`, returning `(sum-atom . 0)` or nil.
[[nodiscard]] AlVal xa_air_rt_s_lin_sum_atom(auto x, auto env) {
  if (al_truthy(xa_air_rt_s_form_p(x, int64_t{3})) &&
    al_eq(al_head(x), al_sym("+")) &&
    al_is_sym(al_nth(int64_t{1}, x)) &&
    al_is_sym(al_nth(int64_t{2}, x))) {
    const auto a = al_str(al_nth(int64_t{1}, x));
    const auto b = al_str(al_nth(int64_t{2}, x));
    const auto ea = xa_sb_get(a, env);
    const auto eb = xa_sb_get(b, env);
    if ((!al_is_null(ea)) &&
      al_eq(al_tail(ea), al_sym("i64")) &&
      (!al_is_null(eb)) &&
      al_eq(al_tail(eb), al_sym("i64")) &&
      al_truthy(xa_air_rt_s_no_bar_p(a)) &&
      al_truthy(xa_air_rt_s_no_bar_p(b)) &&
      al_truthy(xa_air_rt_s_rel_p(a, env)) &&
      al_truthy(xa_air_rt_s_rel_p(b, env))) {
      return al_cons(xa_air_rt_s_sum_atom(a, b), int64_t{0});
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Propagates sum lower-bound relations for one operand atom `v` (either a local or a `"xa-s-sum|a|b"` atom).
// local
[[nodiscard]] AlVal xa_air_rt_s_post_cmp_one(auto l, auto fs) {
  if (al_is_null(l)) {
    return fs;
  } else {
    const auto a = al_head(l);
    const auto ps = xa_air_rt_s_sum_parts(a);
    if (!al_is_null(ps)) {
      return xa_air_rt_s_prop_sum_lb(
        al_list(a),
        al_tail(ps),
        xa_air_rt_s_prop_sum_lb(al_list(a), al_head(ps), fs)
      );
    } else if (!(al_equal(a, xa_air_rt_s_zero()))) {
      const auto sas = xa_air_rt_s_sum_atoms_for(xa_air_rt_s_atoms(fs, nullptr), a, nullptr);
      if (al_is_null(sas)) {
        return fs;
      } else {
        return xa_air_rt_s_prop_sum_lb(sas, a, fs);
      }
    } else {
      return fs;
    }
  }
}

/// Propagates overflow-free sum lower-bound facts after comparison facts on `(la, lb)` are recorded in `fs`.
[[nodiscard]] AlVal xa_air_rt_s_post_cmp_sums(auto la, auto lb, auto fs) {
  return xa_air_rt_s_post_cmp_one(lb, xa_air_rt_s_post_cmp_one(la, fs));
}

/// Eliminates every `"xa-s-sum|..."` atom mentioning `x` from `fs` before `x` is overwritten or shifted.
[[nodiscard]] AlVal xa_air_rt_s_elim_sums(auto fs, auto x) {
  const auto sas = xa_air_rt_s_sum_atoms_for(xa_air_rt_s_atoms(fs, nullptr), x, nullptr);
  if (al_is_null(sas)) {
    return fs;
  } else {
    return xa_air_rt_s_elim_ones(fs, sas);
  }
}

/// True when synthetic sum atom `a` mentions local name `x` as either addend.
[[nodiscard]] AlVal xa_air_rt_s_sum_has_p(auto a, auto x) {
  const auto ps = xa_air_rt_s_sum_parts(a);
  return ((!al_is_null(ps)) && (al_equal(al_head(ps), x) || al_equal(al_tail(ps), x)));
}

/// True when `e` is `(+ sym K)` or `(+ K sym)` with small integer literal `K` and `(str sym) == nm`, returning `K` or nil.
// local
[[nodiscard]] AlVal xa_air_rt_s_match_sym_add(auto e, auto nm) {
  if (al_truthy(xa_air_rt_s_form_p(e, int64_t{3})) && al_eq(al_head(e), al_sym("+"))) {
    if (al_is_sym(al_nth(int64_t{1}, e)) &&
      al_equal(al_str(al_nth(int64_t{1}, e)), nm) &&
      al_is_int(al_nth(int64_t{2}, e)) &&
      (!(al_is_f64(al_nth(int64_t{2}, e)))) &&
      al_truthy(xa_air_rt_s_small_p(al_nth(int64_t{2}, e)))) {
      return al_nth(int64_t{2}, e);
    } else if (al_is_sym(al_nth(int64_t{2}, e)) &&
      al_equal(al_str(al_nth(int64_t{2}, e)), nm) &&
      al_is_int(al_nth(int64_t{1}, e)) &&
      (!(al_is_f64(al_nth(int64_t{1}, e)))) &&
      al_truthy(xa_air_rt_s_small_p(al_nth(int64_t{1}, e)))) {
      return al_nth(int64_t{1}, e);
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// True when any `let` binding in `bs` shadows one of the tracked local names `a`, `b`, `c`, `sn`, or `bnd`.
// local
[[nodiscard]] AlVal xa_air_rt_s_sum3_binds_any(auto bs, auto a, auto b, auto c, auto sn, auto bnd) {
  if (al_is_null(bs)) {
    return nullptr;
  } else if (al_is_pair(al_head(bs)) &&
    al_is_sym(al_head(al_head(bs))) &&
    al_truthy([&]() -> AlVal {
      const auto nm = al_str(al_head(al_head(bs)));
      return (al_equal(nm, a) ||
        al_equal(nm, b) ||
        al_equal(nm, c) ||
        al_equal(nm, bnd) ||
        ((!al_is_null(sn)) && al_equal(nm, sn)));
    }())) {
    return true;
  } else {
    return xa_air_rt_s_sum3_binds_any(al_tail(bs), a, b, c, sn, bnd);
  }
}

/// True when `cond` proves `(< c E)` (either directly `(< c E)` or `(and (< c E) ...)`), returning atom name of `E` or nil.
// local
[[nodiscard]] AlVal xa_air_rt_s_sum3_lt_bound(auto cond_e, auto c) {
  if (al_truthy(xa_air_rt_s_form_p(cond_e, int64_t{3})) &&
    al_eq(al_head(cond_e), al_sym("<")) &&
    al_is_sym(al_nth(int64_t{1}, cond_e)) &&
    al_equal(al_str(al_nth(int64_t{1}, cond_e)), c) &&
    al_is_sym(al_nth(int64_t{2}, cond_e))) {
    return al_str(al_nth(int64_t{2}, cond_e));
  } else if (al_is_pair(cond_e) && al_eq(al_head(cond_e), al_sym("and")) && al_is_pair(al_tail(cond_e))) {
    return xa_air_rt_s_sum3_lt_bound(al_nth(int64_t{1}, cond_e), c);
  } else {
    return nullptr;
  }
}

/// Extract `(c . bnd)` from `(< c bnd)` or `(and (< c bnd) ...)`, or nil.
// local
[[nodiscard]] AlVal xa_air_rt_s_sum3_lt_pair(auto cond_e) {
  if (al_truthy(xa_air_rt_s_form_p(cond_e, int64_t{3})) &&
    al_eq(al_head(cond_e), al_sym("<")) &&
    al_is_sym(al_nth(int64_t{1}, cond_e)) &&
    al_is_sym(al_nth(int64_t{2}, cond_e))) {
    return al_cons(al_str(al_nth(int64_t{1}, cond_e)), al_str(al_nth(int64_t{2}, cond_e)));
  } else if (al_is_pair(cond_e) && al_eq(al_head(cond_e), al_sym("and")) && al_is_pair(al_tail(cond_e))) {
    return xa_air_rt_s_sum3_lt_pair(al_nth(int64_t{1}, cond_e));
  } else {
    return nullptr;
  }
}

/// True when inner `while` body is strictly a single `(set! c (+ c 1))` statement (cannot overshoot `bnd`).
// local
[[nodiscard]] AlVal xa_air_rt_s_sum3_inner_ok(auto xs, auto c) {
  return al_and(
    al_is_pair(xs),
    [&]() -> AlVal {
      return al_and(
        al_is_null(al_tail(xs)),
        [&]() -> AlVal {
          return al_and(
            xa_air_rt_s_form_p(al_head(xs), int64_t{3}),
            [&]() -> AlVal {
              return (al_eq(al_head(al_head(xs)), al_sym("set!")) &&
                al_is_sym(al_nth(int64_t{1}, al_head(xs))) &&
                al_equal(al_str(al_nth(int64_t{1}, al_head(xs))), c) &&
                al_equal(xa_air_rt_s_match_sym_add(al_nth(int64_t{2}, al_head(xs)), c), int64_t{1}));
            }
          );
        }
      );
    }
  );
}

/// Abstract-step `(a + b) - c` invariant state `st = (delta . (sn . cstep))` across statement list `xs`.
// local
[[nodiscard]] AlVal xa_air_rt_s_sum3_stmts(auto xs, auto a, auto b, auto c, auto bnd, auto st) {
  if (al_is_null(xs) || al_eq(st, al_sym("exit")) || al_eq(st, al_sym("bad"))) {
    return st;
  } else {
    return xa_air_rt_s_sum3_stmts(
      al_tail(xs),
      a,
      b,
      c,
      bnd,
      xa_air_rt_s_sum3_stmt(al_head(xs), a, b, c, bnd, st)
    );
  }
}

/// Handle `(set! v e)` for `xa-air-rt-s-sum3-stmt` (tracks exact mod-2^64 `(a + b) - c` offset and non-wrap `cstep`).
// local
[[nodiscard]] AlVal xa_air_rt_s_sum3_set(auto v, auto e, auto a, auto b, auto c, auto st) {
  const auto vn = al_str(v);
  const auto d = al_head(st);
  const auto sn = al_head(al_tail(st));
  const auto cs = al_tail(al_tail(st));
  if (al_equal(vn, c)) {
    const auto k = xa_air_rt_s_match_sym_add(e, c);
    if (!(al_equal(k, int64_t{1}) && (cs == int64_t{0}))) {
      return al_sym("bad");
    } else if (al_is_int(d) && (!al_is_null(sn)) && al_equal(d, int64_t{0})) {
      return al_cons(al_sym("snap"), al_cons(sn, int64_t{1}));
    } else if (al_is_int(d)) {
      return al_cons((d - int64_t{1}), al_cons(nullptr, int64_t{1}));
    } else {
      return al_sym("bad");
    }
  } else if (al_equal(vn, b)) {
    if (al_equal(e, int64_t{0}) && al_is_int(d)) {
      return al_cons(al_sym("b0"), al_cons(sn, cs));
    } else if (al_is_int(d) &&
      al_truthy([&]() -> AlVal {
        const auto k = xa_air_rt_s_match_sym_add(e, b);
        return ((!al_is_null(k)) && (k >= int64_t{0}));
      }())) {
      return al_cons((d + xa_air_rt_s_match_sym_add(e, b)), al_cons(sn, cs));
    } else if (al_eq(d, al_sym("snap")) &&
      (!al_is_null(sn)) &&
      al_truthy(xa_air_rt_s_form_p(e, int64_t{3})) &&
      al_eq(al_head(e), al_sym("+")) &&
      al_is_sym(al_nth(int64_t{1}, e)) &&
      al_equal(al_str(al_nth(int64_t{1}, e)), b) &&
      al_truthy(xa_air_rt_s_form_p(al_nth(int64_t{2}, e), int64_t{3})) &&
      al_eq(al_head(al_nth(int64_t{2}, e)), al_sym("-")) &&
      al_is_sym(al_nth(int64_t{1}, al_nth(int64_t{2}, e))) &&
      al_equal(al_str(al_nth(int64_t{1}, al_nth(int64_t{2}, e))), c) &&
      al_is_sym(al_nth(int64_t{2}, al_nth(int64_t{2}, e))) &&
      al_equal(al_str(al_nth(int64_t{2}, al_nth(int64_t{2}, e))), sn)) {
      return al_cons(int64_t{0}, al_cons(nullptr, cs));
    } else {
      return al_sym("bad");
    }
  } else if (al_equal(vn, a)) {
    const auto k = xa_air_rt_s_match_sym_add(e, c);
    if (al_eq(d, al_sym("b0")) && (!al_is_null(k)) && (k >= int64_t{0})) {
      return al_cons(k, al_cons(nullptr, cs));
    } else {
      return al_sym("bad");
    }
  } else if ((!al_is_null(sn)) && al_equal(vn, sn)) {
    if (al_is_int(d)) {
      return al_cons(d, al_cons(nullptr, cs));
    } else {
      return al_sym("bad");
    }
  } else {
    return st;
  }
}

/// Abstract-step `(a + b) - c` across one Typed Alien-S statement.
// local
[[nodiscard]] AlVal xa_air_rt_s_sum3_stmt(auto s, auto a, auto b, auto c, auto bnd, auto st) {
  if (!(al_is_pair(s) && al_truthy(xa_air_proper_list_p(s)))) {
    return al_sym("bad");
  } else {
    const auto op = al_head(s);
    const auto n = xa_list_len(s);
    const auto d = al_head(st);
    const auto sn = al_head(al_tail(st));
    const auto cs = al_tail(al_tail(st));
    if (al_eq(op, al_sym("return"))) {
      return al_sym("exit");
    } else if (al_eq(op, al_sym("break"))) {
      if (al_equal(d, int64_t{0})) {
        return al_sym("exit");
      } else {
        return al_sym("bad");
      }
    } else if (al_eq(op, al_sym("progn"))) {
      return xa_air_rt_s_sum3_stmts(al_tail(s), a, b, c, bnd, st);
    } else if (al_eq(op, al_sym("if")) && ((n == int64_t{3}) || (n == int64_t{4}))) {
      const auto rt = xa_air_rt_s_sum3_stmts(al_list(al_nth(int64_t{2}, s)), a, b, c, bnd, st);
      const auto re = al_if((n == int64_t{4}), [&]() { return xa_air_rt_s_sum3_stmts(al_list(al_nth(int64_t{3}, s)), a, b, c, bnd, st); }, [&]() { return st; });
      if (al_eq(rt, al_sym("bad"))) {
        return al_sym("bad");
      } else if (al_eq(re, al_sym("bad"))) {
        return al_sym("bad");
      } else if (al_eq(rt, al_sym("exit"))) {
        return re;
      } else if (al_eq(re, al_sym("exit"))) {
        return rt;
      } else if (al_is_pair(rt) &&
        al_is_pair(re) &&
        al_equal(al_head(rt), al_head(re)) &&
        al_equal(al_head(al_tail(rt)), al_head(al_tail(re)))) {
        return al_cons(al_head(rt), al_cons(al_head(al_tail(rt)), al_if((al_tail(al_tail(rt)) > al_tail(al_tail(re))), [&]() { return al_tail(al_tail(rt)); }, [&]() { return al_tail(al_tail(re)); })));
      } else {
        return al_sym("bad");
      }
    } else if ((al_eq(op, al_sym("let")) || al_eq(op, al_sym("let*"))) &&
      (n >= int64_t{3}) &&
      al_truthy(xa_air_proper_list_p(al_nth(int64_t{1}, s)))) {
      const auto bs = al_nth(int64_t{1}, s);
      if (al_truthy(xa_air_rt_s_sum3_binds_any(bs, a, b, c, sn, bnd))) {
        return al_sym("bad");
      } else if ((xa_list_len(bs) == int64_t{1}) &&
        al_truthy(xa_air_rt_s_form_p(al_head(bs), int64_t{3})) &&
        al_is_sym(al_head(al_head(bs))) &&
        al_is_sym(al_nth(int64_t{2}, al_head(bs))) &&
        al_equal(al_str(al_nth(int64_t{2}, al_head(bs))), c) &&
        al_equal(d, int64_t{0})) {
        const auto r = xa_air_rt_s_sum3_stmts(
          al_tail(al_tail(s)),
          a,
          b,
          c,
          bnd,
          al_cons(int64_t{0}, al_cons(al_str(al_head(al_head(bs))), cs))
        );
        if (al_is_pair(r) && al_is_int(al_head(r))) {
          return al_cons(al_head(r), al_cons(nullptr, al_tail(al_tail(r))));
        } else if (al_eq(r, al_sym("exit"))) {
          return al_sym("exit");
        } else {
          return al_sym("bad");
        }
      } else {
        return xa_air_rt_s_sum3_stmts(al_tail(al_tail(s)), a, b, c, bnd, st);
      }
    } else if (al_eq(op, al_sym("while")) && (n >= int64_t{3})) {
      if ((!al_is_null(sn)) &&
        (al_equal(d, int64_t{0}) || al_eq(d, al_sym("snap"))) &&
        al_equal(xa_air_rt_s_sum3_lt_bound(al_nth(int64_t{1}, s), c), bnd) &&
        al_truthy(xa_air_rt_s_sum3_inner_ok(al_tail(al_tail(s)), c))) {
        return al_cons(al_sym("snap"), al_cons(sn, int64_t{1}));
      } else {
        return al_sym("bad");
      }
    } else if (al_eq(op, al_sym("set!")) && (n == int64_t{3}) && al_is_sym(al_nth(int64_t{1}, s))) {
      return xa_air_rt_s_sum3_set(al_nth(int64_t{1}, s), al_nth(int64_t{2}, s), a, b, c, st);
    } else if (al_truthy(xa_air_rt_in_list_p(
      op,
      sexp(
        al_sym("put!"),
        al_sym("put-u16!"),
        al_sym("put-u32!"),
        al_sym("put-u64!"),
        al_sym("field-put!")
      )
    ))) {
      return st;
    } else {
      return al_sym("bad");
    }
  }
}

/// Collect candidate `(a b c)` triples from `assigned` where entry facts prove `0 <= a`, `a == c`, and `b == 0`.
// local
[[nodiscard]] AlVal xa_air_rt_s_sum3_cands_c(auto cs, auto a, auto b, auto fs, auto acc) {
  if (al_is_null(cs)) {
    return acc;
  } else {
    const auto c = al_head(cs);
    return xa_air_rt_s_sum3_cands_c(
      al_tail(cs),
      a,
      b,
      fs,
      [&]() -> AlVal {
        if ((!(al_equal(c, a))) &&
          (!(al_equal(c, b))) &&
          al_truthy(xa_air_rt_s_prove(fs, a, c, int64_t{0})) &&
          al_truthy(xa_air_rt_s_prove(fs, c, a, int64_t{0}))) {
          return al_cons(al_list(a, b, c), acc);
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Inner loop over `b` (`b == 0`) for `xa-air-rt-s-sum3-cands`.
// local
[[nodiscard]] AlVal xa_air_rt_s_sum3_cands_b(auto bs, auto a, auto assigned, auto fs, auto acc) {
  if (al_is_null(bs)) {
    return acc;
  } else {
    const auto b = al_head(bs);
    const auto z = xa_air_rt_s_zero();
    return xa_air_rt_s_sum3_cands_b(
      al_tail(bs),
      a,
      assigned,
      fs,
      [&]() -> AlVal {
        if ((!(al_equal(b, a))) &&
          al_truthy(xa_air_rt_s_prove(fs, z, b, int64_t{0})) &&
          al_truthy(xa_air_rt_s_prove(fs, b, z, int64_t{0}))) {
          return xa_air_rt_s_sum3_cands_c(assigned, a, b, fs, acc);
        } else {
          return acc;
        }
      }()
    );
  }
}

/// Outer loop over `a` (`0 <= a`) collecting `(a b c)` triples for exact sum-invariant verification.
// local
[[nodiscard]] AlVal xa_air_rt_s_sum3_cands(auto as, auto assigned, auto fs, auto acc) {
  if (al_is_null(as)) {
    return acc;
  } else {
    const auto a = al_head(as);
    const auto z = xa_air_rt_s_zero();
    return xa_air_rt_s_sum3_cands(
      al_tail(as),
      assigned,
      fs,
      al_if(al_truthy(xa_air_rt_s_prove(fs, z, a, int64_t{0})), [&]() { return xa_air_rt_s_sum3_cands_b(assigned, a, assigned, fs, acc); }, [&]() { return acc; })
    );
  }
}

/// Verify each `(a b c)` triple over `(while cond body)` (requiring loop-invariant `bnd`) and inject `0 <= b`, `c <= bnd`, `xa-s-sum|a|b == c`.
// local
[[nodiscard]] AlVal xa_air_rt_s_sum3_check(auto triples, auto cond_e, auto body, auto assigned, auto entry_fs, auto out_fs) {
  if (al_is_null(triples)) {
    return out_fs;
  } else {
    const auto t0 = al_head(triples);
    const auto a = al_nth(int64_t{0}, t0);
    const auto b = al_nth(int64_t{1}, t0);
    const auto c = al_nth(int64_t{2}, t0);
    const auto z = xa_air_rt_s_zero();
    const auto bnd = xa_air_rt_s_sum3_lt_bound(cond_e, c);
    const auto ok = al_and(
      (!al_is_null(bnd)),
      [&]() -> AlVal {
        return al_and(
          xa_air_rt_s_no_bar_p(a),
          [&]() -> AlVal {
            return al_and(
              xa_air_rt_s_no_bar_p(b),
              [&]() -> AlVal {
                return al_and(
                  (!(al_truthy(xa_air_rt_in_list_p(bnd, assigned)))),
                  [&]() -> AlVal {
                    return al_and(
                      xa_air_rt_s_prove(entry_fs, c, bnd, int64_t{0}),
                      [&]() -> AlVal {
                        return al_and(
                          xa_air_rt_s_prove(out_fs, z, a, int64_t{0}),
                          [&]() -> AlVal {
                            return al_and(
                              xa_air_rt_s_prove(out_fs, z, c, int64_t{0}),
                              [&]() -> AlVal {
                                return [&]() -> AlVal {
                                  const auto r = xa_air_rt_s_sum3_stmts(
                                    body,
                                    a,
                                    b,
                                    c,
                                    bnd,
                                    al_cons(int64_t{0}, al_cons(nullptr, int64_t{0}))
                                  );
                                  return (al_eq(r, al_sym("exit")) || (al_is_pair(r) && al_equal(al_head(r), int64_t{0})));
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
    const auto nfs = [&]() -> AlVal {
      if (al_truthy(ok)) {
        const auto sa = xa_air_rt_s_sum_atom(a, b);
        const auto f1 = xa_air_rt_s_fact_add(out_fs, z, b, int64_t{0});
        const auto f2 = xa_air_rt_s_fact_add(f1, c, bnd, int64_t{0});
        const auto f3 = xa_air_rt_s_fact_add(f2, sa, c, int64_t{0});
        return xa_air_rt_s_fact_add(f3, c, sa, int64_t{0});
      } else {
        return out_fs;
      }
    }();
    return xa_air_rt_s_sum3_check(al_tail(triples), cond_e, body, assigned, entry_fs, nfs);
  }
}

/// Entry point called on loop exit: proves `a + b == c` triples across `(while cond body)` and seeds `xa-s-sum|a|b == c`.
[[nodiscard]] AlVal xa_air_rt_s_sum3_after_while(auto cond_e, auto body, auto assigned, auto entry_fs, auto out_fs) {
  if (xa_list_len(assigned) < int64_t{3}) {
    return out_fs;
  } else {
    const auto ts = xa_air_rt_s_sum3_cands(assigned, assigned, entry_fs, nullptr);
    if (al_is_null(ts)) {
      return out_fs;
    } else {
      return xa_air_rt_s_sum3_check(ts, cond_e, body, assigned, entry_fs, out_fs);
    }
  }
}

/// True when disjunction `g` holds on the zero-trip state (some disjunct is `(= v K)` where `entry-fs` proves `v == K`).
// local
[[nodiscard]] AlVal xa_air_rt_s_ztw_match(auto g, auto entry_fs) {
  const auto z = xa_air_rt_s_zero();
  if (al_truthy(xa_air_rt_s_form_p(g, int64_t{3})) &&
    al_eq(al_head(g), al_sym("=")) &&
    al_is_sym(al_nth(int64_t{1}, g)) &&
    al_is_int(al_nth(int64_t{2}, g)) &&
    (!(al_is_f64(al_nth(int64_t{2}, g)))) &&
    al_truthy(xa_air_rt_s_small_p(al_nth(int64_t{2}, g)))) {
    const auto v = al_str(al_nth(int64_t{1}, g));
    const auto k = al_nth(int64_t{2}, g);
    return al_and(
      xa_air_rt_s_prove(entry_fs, v, z, k),
      [&]() -> AlVal {
        return xa_air_rt_s_prove(entry_fs, z, v, (int64_t{0} - k));
      }
    );
  } else if (al_is_pair(g) && al_eq(al_head(g), al_sym("or"))) {
    return xa_air_rt_s_ztw_any(al_tail(g), entry_fs);
  } else {
    return nullptr;
  }
}

/// Scan disjuncts of `(or ...)` for `xa-air-rt-s-ztw-match`.
// local
[[nodiscard]] AlVal xa_air_rt_s_ztw_any(auto xs, auto entry_fs) {
  if (al_is_null(xs)) {
    return nullptr;
  } else if (al_truthy(xa_air_rt_s_ztw_match(al_head(xs), entry_fs))) {
    return true;
  } else {
    return xa_air_rt_s_ztw_any(al_tail(xs), entry_fs);
  }
}

/// True when DBM atom `a` (including synthetic `"xa-s-sum|x|y"` sum atoms) has no component in `assigned`.
// local
[[nodiscard]] AlVal xa_air_rt_s_atom_inv_p(auto a, auto assigned) {
  if (al_truthy(xa_air_rt_in_list_p(a, assigned))) {
    return nullptr;
  } else {
    const auto ps = xa_air_rt_s_sum_parts(a);
    if (al_is_null(ps)) {
      return true;
    } else {
      return ((!(al_truthy(xa_air_rt_in_list_p(al_head(ps), assigned)))) &&
        (!(al_truthy(xa_air_rt_in_list_p(al_tail(ps), assigned)))));
    }
  }
}

/// Add `iv <= bnd - 1` for every loop-invariant atom `iv` that equaled `c` on loop entry.
// local
[[nodiscard]] AlVal xa_air_rt_s_ztw_add_inv(auto atoms, auto c, auto bnd, auto assigned, auto entry_fs, auto fs) {
  if (al_is_null(atoms)) {
    return fs;
  } else {
    const auto a = al_head(atoms);
    const auto ok = al_and(
      (!(al_equal(a, c))),
      [&]() -> AlVal {
        return al_and(
          (!(al_equal(a, bnd))),
          [&]() -> AlVal {
            return al_and(
              xa_air_rt_s_atom_inv_p(a, assigned),
              [&]() -> AlVal {
                return al_and(
                  xa_air_rt_s_prove(entry_fs, a, c, int64_t{0}),
                  [&]() -> AlVal {
                    return xa_air_rt_s_prove(entry_fs, c, a, int64_t{0});
                  }
                );
              }
            );
          }
        );
      }
    );
    return xa_air_rt_s_ztw_add_inv(
      al_tail(atoms),
      c,
      bnd,
      assigned,
      entry_fs,
      al_if(al_truthy(ok), [&]() { return xa_air_rt_s_fact_add(fs, a, bnd, int64_t{-1}); }, [&]() { return fs; })
    );
  }
}

/// Re-propagate lower bounds for any `"xa-s-sum|x|y"` atom in `fs` whose non-overflow proof just became true.
// local
[[nodiscard]] AlVal xa_air_rt_s_sum_revive(auto atoms, auto fs) {
  if (al_is_null(atoms)) {
    return fs;
  } else {
    const auto a = al_head(atoms);
    const auto ps = xa_air_rt_s_sum_parts(a);
    return xa_air_rt_s_sum_revive(
      al_tail(atoms),
      [&]() -> AlVal {
        if (al_is_null(ps)) {
          return fs;
        } else {
          return xa_air_rt_s_prop_sum_lb(
            al_list(a),
            al_tail(ps),
            xa_air_rt_s_prop_sum_lb(al_list(a), al_head(ps), fs)
          );
        }
      }()
    );
  }
}

/// Zero-Trip Witness: when `(while (< c bnd) body)` (with loop-invariant `bnd`) is followed by `(if g (return ...))`
/// that exits on the zero-trip state (`v == K` from `entry-fs`), the continuation ran >= 1 trip (`c_entry < bnd`, `1 <= bnd`).
[[nodiscard]] AlVal xa_air_rt_s_while_nonzero_trip(auto wh, auto if_st, auto entry_fs, auto fs2) {
  if (!(al_is_pair(wh) &&
    al_eq(al_head(wh), al_sym("while")) &&
    al_is_pair(al_tail(wh)) &&
    al_truthy(xa_air_rt_s_form_p(if_st, int64_t{3})) &&
    al_eq(al_head(if_st), al_sym("if")) &&
    al_is_pair(al_nth(int64_t{2}, if_st)) &&
    al_eq(al_head(al_nth(int64_t{2}, if_st)), al_sym("return")) &&
    al_truthy(xa_air_rt_s_ztw_match(al_nth(int64_t{1}, if_st), entry_fs)))) {
    return fs2;
  } else {
    const auto lp = xa_air_rt_s_sum3_lt_pair(al_nth(int64_t{1}, wh));
    if (al_is_null(lp)) {
      return fs2;
    } else {
      const auto c = al_head(lp);
      const auto bnd = al_tail(lp);
      const auto z = xa_air_rt_s_zero();
      if (!(al_truthy(xa_air_rt_s_prove(entry_fs, z, c, int64_t{0})))) {
        return fs2;
      } else {
        const auto assigned = xa_air_rt_s_assigned(al_tail(al_tail(wh)), nullptr);
        if (al_truthy(xa_air_rt_in_list_p(bnd, assigned))) {
          return fs2;
        } else {
          const auto f1 = xa_air_rt_s_fact_add(fs2, z, bnd, int64_t{-1});
          const auto f2 = xa_air_rt_s_ztw_add_inv(
            xa_air_rt_s_atoms(entry_fs, nullptr),
            c,
            bnd,
            assigned,
            entry_fs,
            f1
          );
          const auto f3 = xa_air_rt_s_sum_revive(xa_air_rt_s_atoms(f2, nullptr), f2);
          const auto efs1 = xa_air_rt_s_fact_add(entry_fs, c, bnd, int64_t{-1});
          return xa_air_rt_s_sum3_after_while(
            al_nth(int64_t{1}, wh),
            al_tail(al_tail(wh)),
            assigned,
            efs1,
            f3
          );
        }
      }
    }
  }
}

/// True when any instruction in `is[i..n)` is a region, catch, or `h.case` op (disables trap dedup).
// local
[[nodiscard]] AlVal xa_air_dt_unsafe_insts_p(auto is, int64_t i, int64_t n) {
  if (i >= n) {
    return nullptr;
  } else {
    const auto op = al_str(xa_air_inst_op(al_vec_ref(is, i)));
    if (al_equal(op, "h.arena.enter") ||
      al_equal(op, "h.arena.exit") ||
      al_equal(op, "h.catch.enter") ||
      al_equal(op, "h.catch.exit") ||
      al_equal(op, "h.case")) {
      return true;
    } else {
      return xa_air_dt_unsafe_insts_p(is, al_fx_add(i, int64_t{1}), n);
    }
  }
}

/// True when function blocks `blks[bi..nb)` contain handlers, regions, or `h.case` (disables trap block dedup).
[[nodiscard]] AlVal xa_air_dt_unsafe_p(auto blks, int64_t bi, int64_t nb) {
  if (bi >= nb) {
    return nullptr;
  } else {
    const auto b = al_vec_ref(blks, bi);
    const auto is = xa_air_blk_insts(b);
    if (al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b), "handler")) ||
      (al_is_vec(is) && al_truthy(xa_air_dt_unsafe_insts_p(is, int64_t{0}, al_len(is))))) {
      return true;
    } else {
      return xa_air_dt_unsafe_p(blks, al_fx_add(bi, int64_t{1}), nb);
    }
  }
}

/// Canonical signature key for a pure cold trap block `b` (0-param trap/unreachable/const-user-err, or 1-val-param i64 trap).
// local
[[nodiscard]] AlVal xa_air_dt_blk_key(auto b) {
  const auto ps = xa_air_blk_params(b);
  const auto is = xa_air_blk_insts(b);
  const auto ni = (al_is_vec(is) ? al_len(is) : int64_t{0});
  const auto tm = xa_air_blk_term(b);
  if (al_is_null(tm)) {
    return nullptr;
  } else {
    const auto top = al_str(xa_air_term_op(tm));
    const auto ta = xa_air_term_args(tm);
    if (al_is_null(ps)) {
      if ((ni == int64_t{0}) && al_equal(top, "unreachable")) {
        return "unr";
      } else if ((ni == int64_t{0}) &&
        al_equal(top, "trap") &&
        (xa_list_len(ta) == int64_t{1}) &&
        al_eq(xa_air_v_op_tag(al_head(ta)), al_sym("imm-sym"))) {
        return al_cat("t0:", al_str(xa_air_v_op_arg1(al_head(ta))));
      } else if ((ni == int64_t{0}) &&
        al_equal(top, "trap") &&
        (xa_list_len(ta) == int64_t{2}) &&
        al_eq(xa_air_v_op_tag(al_head(ta)), al_sym("imm-sym")) &&
        al_equal(al_str(xa_air_v_op_arg1(al_head(ta))), "user") &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, ta)), al_sym("imm-data"))) {
        return al_cat("u1:", al_str(xa_air_v_op_arg1(al_nth(int64_t{1}, ta))));
      } else if ((ni == int64_t{1}) &&
        al_equal(top, "trap") &&
        (xa_list_len(ta) == int64_t{2}) &&
        al_eq(xa_air_v_op_tag(al_head(ta)), al_sym("imm-sym")) &&
        al_equal(al_str(xa_air_v_op_arg1(al_head(ta))), "user") &&
        al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, ta)), al_sym("var"))) {
        const auto i0 = al_at_c<0>(is);
        const auto ds = xa_air_inst_dsts(i0);
        const auto ia = xa_air_inst_args(i0);
        if (al_equal(al_str(xa_air_inst_op(i0)), "h.const") &&
          al_is_pair(ds) &&
          al_is_null(al_tail(ds)) &&
          al_equal(al_nth(int64_t{0}, al_head(ds)), xa_air_v_op_arg1(al_nth(int64_t{1}, ta))) &&
          (xa_list_len(ia) == int64_t{1}) &&
          al_eq(xa_air_v_op_tag(al_head(ia)), al_sym("imm-data"))) {
          return al_cat("u1:", al_str(xa_air_v_op_arg1(al_head(ia))));
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    } else if (al_is_pair(ps) &&
      al_is_null(al_tail(ps)) &&
      al_equal(al_str(al_nth(int64_t{1}, al_head(ps))), "val") &&
      al_is_null(xa_air_v_param_facts(al_head(ps))) &&
      (ni == int64_t{0}) &&
      al_equal(top, "trap") &&
      (xa_list_len(ta) == int64_t{2}) &&
      al_eq(xa_air_v_op_tag(al_head(ta)), al_sym("imm-sym")) &&
      al_equal(al_str(xa_air_v_op_arg1(al_head(ta))), "i64") &&
      al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, ta)), al_sym("var")) &&
      al_equal(xa_air_v_op_arg1(al_nth(int64_t{1}, ta)), al_nth(int64_t{0}, al_head(ps)))) {
      return "i64p";
    } else {
      return nullptr;
    }
  }
}

/// Build redirect map `dup-bname -> canon-bname` scanning `blks` backward so highest-index cold copy stays canonical.
// local
[[nodiscard]] AlVal xa_air_dt_scan(auto blks, int64_t bi, auto seen, auto redir) {
  if (bi <= int64_t{0}) {
    return redir;
  } else {
    const auto b = al_vec_ref(blks, bi);
    const auto k = xa_air_dt_blk_key(b);
    if (al_is_null(k)) {
      return xa_air_dt_scan(blks, al_fx_sub(bi, int64_t{1}), seen, redir);
    } else {
      const auto bn = xa_air_blk_name(b);
      const auto c = al_get(seen, k);
      if (al_is_null(c)) {
        return xa_air_dt_scan(blks, al_fx_sub(bi, int64_t{1}), al_put(seen, k, bn), redir);
      } else {
        return xa_air_dt_scan(blks, al_fx_sub(bi, int64_t{1}), seen, al_put(redir, bn, c));
      }
    }
  }
}

/// Rewrite `'blk-ref` and `'sw-arm` targets inside terminator operand list `ops` via `redir`.
// local
[[nodiscard]] AlVal xa_air_dt_rw_ops(auto ops, auto redir, auto acc, auto chg) {
  if (al_is_null(ops)) {
    if (al_truthy(chg)) {
      return al_reverse(acc);
    } else {
      return nullptr;
    }
  } else {
    const auto o = al_head(ops);
    const auto tg = al_if(al_is_pair(o), [&]() { return al_head(o); }, [&]() { return nullptr; });
    if (al_eq(tg, al_sym("blk-ref"))) {
      const auto nt = al_get(redir, al_nth(int64_t{1}, o));
      if (al_is_null(nt)) {
        return xa_air_dt_rw_ops(al_tail(ops), redir, al_cons(o, acc), chg);
      } else {
        return xa_air_dt_rw_ops(
          al_tail(ops),
          redir,
          al_cons(al_list(al_sym("blk-ref"), nt, al_nth(int64_t{2}, o)), acc),
          true
        );
      }
    } else if (al_eq(tg, al_sym("sw-arm"))) {
      const auto br = al_nth(int64_t{2}, o);
      const auto nt = al_get(redir, al_nth(int64_t{1}, br));
      if (al_is_null(nt)) {
        return xa_air_dt_rw_ops(al_tail(ops), redir, al_cons(o, acc), chg);
      } else {
        return xa_air_dt_rw_ops(
          al_tail(ops),
          redir,
          al_cons(al_list(
            al_sym("sw-arm"),
            al_nth(int64_t{1}, o),
            al_list(al_sym("blk-ref"), nt, al_nth(int64_t{2}, br))
          ), acc),
          true
        );
      }
    } else {
      return xa_air_dt_rw_ops(al_tail(ops), redir, al_cons(o, acc), chg);
    }
  }
}

/// Drop redirected trap blocks and rewrite remaining terminator targets across `blks[bi..nb)`.
// local
[[nodiscard]] AlVal xa_air_dt_apply(auto blks, int64_t bi, int64_t nb, auto redir, auto acc) {
  if (bi >= nb) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    const auto b = al_vec_ref(blks, bi);
    const auto bn = xa_air_blk_name(b);
    if (al_has(redir, bn)) {
      return xa_air_dt_apply(blks, al_fx_add(bi, int64_t{1}), nb, redir, acc);
    } else {
      const auto tm = xa_air_blk_term(b);
      const auto na = al_if(al_is_null(tm), [&]() { return nullptr; }, [&]() { return xa_air_dt_rw_ops(xa_air_term_args(tm), redir, nullptr, nullptr); });
      const auto nb1 = [&]() -> AlVal {
        if (al_is_null(na)) {
          return b;
        } else {
          return xa_air_mk_blk(
            xa_air_blk_id(b),
            bn,
            xa_air_blk_params(b),
            xa_air_blk_insts(b),
            xa_air_mk_term(xa_air_term_op(tm), na, xa_air_term_src(tm), xa_air_term_attrs(tm)),
            xa_air_blk_attrs(b)
          );
        }
      }();
      return xa_air_dt_apply(blks, al_fx_add(bi, int64_t{1}), nb, redir, al_cons(nb1, acc));
    }
  }
}

/// Deduplicate identical cold trap blocks (zero-arg traps, const-message user errors, parameterized i64 traps)
/// in region/handler-free AIR-L functions after inlining and CFG optimizations (`-Os` and Wasm32).
/// Intentionally merges equivalent cold traps across distinct source locations; debug attribution uses the survivor.
[[nodiscard]] AlVal xa_air_opt_dedup_traps_fn(auto fn) {
  const auto blks = xa_air_fn_blocks(fn);
  const auto nb = (al_is_vec(blks) ? al_len(blks) : int64_t{0});
  if ((nb <= int64_t{2}) || al_truthy(xa_air_dt_unsafe_p(blks, int64_t{0}, nb))) {
    return fn;
  } else {
    const auto redir = xa_air_dt_scan(blks, al_fx_sub(nb, int64_t{1}), AlMap{}, AlMap{});
    if (al_len(redir) == int64_t{0}) {
      return fn;
    } else {
      return xa_air_opt_rebuild_fn(fn, xa_air_dt_apply(blks, int64_t{0}, nb, redir, nullptr));
    }
  }
}

/// Construct a single-dst AIR instruction with no facts/src/attrs.
[[nodiscard]] AlVal xa_air_r8_mk(auto vn, auto ty, auto op, auto args) {
  return xa_air_mk_inst(al_list(al_list(vn, ty)), op, args, nullptr, nullptr, nullptr);
}

/// Return the string opcode of `ins` without allocating when already a string.
[[nodiscard]] AlVal xa_air_r8_opstr(auto ins) {
  const auto o = xa_air_inst_op(ins);
  if (al_is_str(o)) {
    return o;
  } else {
    return al_str(o);
  }
}

/// Return base var name when `ins` is `(l.load (type i64) (var v) (i 3))` (`no-fa` also requires null facts & 1 dst), else nil.
[[nodiscard]] AlVal xa_air_r8_load3_var(auto ins, auto no_fa) {
  const auto as = xa_air_inst_args(ins);
  const auto ds = xa_air_inst_dsts(ins);
  if (al_equal(xa_air_r8_opstr(ins), "l.load") &&
    (xa_list_len(as) == int64_t{3}) &&
    al_is_null(xa_air_inst_attrs(ins)) &&
    ((!al_truthy(no_fa)) ||
      (al_is_null(xa_air_inst_facts(ins)) && al_is_pair(ds) && al_is_null(al_tail(ds)))) &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{0}, as)), al_sym("imm-type")) &&
    al_equal(al_str(xa_air_v_op_arg1(al_nth(int64_t{0}, as))), "i64") &&
    al_eq(xa_air_v_op_tag(al_nth(int64_t{1}, as)), al_sym("var")) &&
    al_equal(al_nth(int64_t{2}, as), sexp(al_sym("imm-i"), int64_t{3}))) {
    return xa_air_v_op_arg1(al_nth(int64_t{1}, as));
  } else {
    return nullptr;
  }
}

/// Collect terminator edge arg lists targeting `hnm` (tagged `(pb . eargs)` when `pb >= 0`, else bare `eargs`).
[[nodiscard]] AlVal xa_air_r8_term_edges(auto ops, auto hnm, int64_t pb, auto acc) {
  if (al_is_null(ops)) {
    return acc;
  } else {
    const auto o = al_head(ops);
    const auto tg = xa_air_v_op_tag(o);
    if (al_eq(tg, al_sym("blk-ref")) && al_equal(al_str(xa_air_v_op_arg1(o)), hnm)) {
      const auto ea = xa_air_v_op_arg2(o);
      return xa_air_r8_term_edges(
        al_tail(ops),
        hnm,
        pb,
        al_cons(al_if((pb >= int64_t{0}), [&]() { return al_cons(pb, ea); }, [&]() { return ea; }), acc)
      );
    } else if (al_eq(tg, al_sym("sw-arm"))) {
      return xa_air_r8_term_edges(al_cons(al_nth(int64_t{2}, o), al_tail(ops)), hnm, pb, acc);
    } else {
      return xa_air_r8_term_edges(al_tail(ops), hnm, pb, acc);
    }
  }
}

/// Rename `blk` with pre-folded instructions `iv1`, suffix `sfx`, and attributes `nat`.
[[nodiscard]] AlVal xa_air_r8_ren_blk(auto blk, auto iv1, auto vren, auto bset_n, auto sfx, auto nat) {
  const auto nis = xa_air_r2u_ren_insts(iv1, int64_t{0}, al_len(iv1), vren, bset_n, "", "", sfx, nullptr);
  const auto nps = xa_air_r2u_ren_dsts(xa_air_blk_params(blk), vren, nullptr);
  const auto tm = xa_air_blk_term(blk);
  const auto ntm = [&]() -> AlVal {
    if (al_is_null(tm)) {
      return nullptr;
    } else {
      return xa_air_mk_term(
        xa_air_term_op(tm),
        xa_air_r2u_ren_ops(xa_air_term_args(tm), vren, bset_n, "", "", sfx, nullptr),
        xa_air_term_src(tm),
        xa_air_term_attrs(tm)
      );
    }
  }();
  return xa_air_mk_blk(
    int64_t{-1},
    al_cat(al_str(xa_air_blk_name(blk)), sfx),
    nps,
    nis,
    ntm,
    nat
  );
}

/// Emit `z = l.zext i64 cvar; ok = l.and acc-ok z`, returning `(list okn next-id new-acc-is)`.
[[nodiscard]] AlVal xa_air_r8_emit_zand(auto cvar, auto acc_ok, int64_t id, auto vt, auto acc_is) {
  const auto fz = xa_air_opt_fresh_var("_cd_z", id, vt);
  const auto zn = al_head(fz);
  const auto fa = xa_air_opt_fresh_var("_cd_a", al_tail(fz), vt);
  const auto an = al_head(fa);
  return al_list(
    an,
    al_tail(fa),
    al_cons(xa_air_r8_mk(
      an,
      "i64",
      "l.and",
      al_list(al_list(al_sym("var"), acc_ok), al_list(al_sym("var"), zn))
    ), al_cons(xa_air_r8_mk(
      zn,
      "i64",
      "l.zext",
      al_list(sexp(al_sym("imm-type"), "i64"), al_list(al_sym("var"), cvar))
    ), acc_is))
  );
}

/// Allocate `n` fresh SSA names with prefix `pfx` against `vt`: returns `(names-list . next-id)`.
[[nodiscard]] AlVal xa_air_r8_fresh_n(int64_t n, auto pfx, int64_t id, auto vt, auto acc) {
  if (n <= int64_t{0}) {
    return al_cons(al_reverse(acc), id);
  } else {
    const auto f = xa_air_opt_fresh_var(pfx, id, vt);
    return xa_air_r8_fresh_n(
      al_fx_sub(n, int64_t{1}),
      pfx,
      al_tail(f),
      vt,
      al_cons(al_head(f), acc)
    );
  }
}

/// Build shared loop-analysis context `#(bi vt preds-m idom hm hdrs rn it def-m blocks nb pc)` for `r8us`/`r8cd`, else nil.
[[nodiscard]] AlVal xa_air_r8_loop_ctx(auto fn, std::vector<AlVal> blocks, int64_t nb, auto need_pc) {
  const auto bi = xa_air_fn_blkidx(fn);
  const auto vt = xa_air_fn_valtbl(fn);
  const auto pri = xa_air_opt_blks_pri(blocks, bi);
  const auto preds_m = al_nth(int64_t{0}, pri);
  const auto rpo = al_nth(int64_t{1}, pri);
  const auto idom = al_nth(int64_t{2}, pri);
  if ((!(xa_list_len(rpo) == nb)) || al_truthy(xa_air_opt_rpo_has_hcase_p(rpo, blocks))) {
    return nullptr;
  } else {
    const auto hm = xa_air_opt_licm_backedges(rpo, blocks, bi, idom, AlMap{});
    const auto hdrs = xa_air_opt_licm_headers(rpo, hm, nullptr);
    if (al_is_null(hdrs)) {
      return nullptr;
    } else {
      return std::vector<AlVal>{
        bi,
        vt,
        preds_m,
        idom,
        hm,
        hdrs,
        xa_air_opt_build_rpo_num(rpo, int64_t{0}, AlMap{}),
        xa_air_dbp_inst_tgts_blks(blocks, int64_t{0}, nb, AlMap{}),
        al_nth(int64_t{0}, xa_air_r1_scan_blks(blocks, int64_t{0}, nb, AlMap{}, AlMap{}, AlMap{}, AlMap{})),
        blocks,
        nb,
        al_if(al_truthy(need_pc), [&]() { return xa_air_opt_l_dp_pred_counts(blocks, int64_t{0}, nb, bi, AlMap{}); }, [&]() { return nullptr; }),
      };
    }
  }
}

/// Compute `(list body pre ptm dset)` for unvisited non-cold loop header `h > 0` with unique clean preheader, else nil.
[[nodiscard]] AlVal xa_air_r8_hdr_dset(int64_t h, std::vector<AlVal> cx, auto flag, int64_t max_d) {
  const auto blocks = al_at_c<9>(cx);
  const auto hat = xa_air_blk_attrs(al_vec_ref(blocks, h));
  if ((h <= int64_t{0}) ||
    al_truthy(xa_air_v_has_attr_p(hat, "cold")) ||
    al_truthy(xa_air_v_has_attr_p(hat, flag))) {
    return nullptr;
  } else {
    const auto preds_m = al_at_c<2>(cx);
    const auto body = xa_air_opt_licm_body_wl(
      al_get(al_at_c<4>(cx), h),
      al_put(AlMap{}, h, true),
      preds_m,
      al_at_c<6>(cx)
    );
    const auto pre = xa_air_r8us_find_pre(al_get(preds_m, h), body, int64_t{-1});
    const auto ptm = al_if((pre >= int64_t{0}), [&]() { return xa_air_blk_term(al_vec_ref(blocks, pre)); }, [&]() { return nullptr; });
    if (al_is_null(ptm) || (!al_is_null(xa_air_term_attrs(ptm)))) {
      return nullptr;
    } else {
      const auto dsr = xa_air_r3wg_dom_set(
        blocks,
        int64_t{0},
        al_at_c<10>(cx),
        h,
        al_at_c<3>(cx),
        al_at_c<7>(cx),
        AlMap{},
        int64_t{0}
      );
      if ((!al_is_null(dsr)) && (al_tail(dsr) <= max_d)) {
        return al_list(body, pre, ptm, al_head(dsr));
      } else {
        return nullptr;
      }
    }
  }
}

/// Collect all live backedges `(pb . eargs)` targeting header `h` across `rpo`.
[[nodiscard]] AlVal xa_air_kd_sec_backs(auto rpo, std::vector<AlVal> blocks, auto rn, int64_t hr, auto hnm, auto live_m, auto acc) {
  if (al_is_null(rpo)) {
    return acc;
  } else {
    const auto pb = al_head(rpo);
    const auto pr = xa_air_opt_rn_get(rn, pb);
    if ((!(al_has(live_m, pb))) || al_is_null(pr) || (pr < hr)) {
      return xa_air_kd_sec_backs(al_tail(rpo), blocks, rn, hr, hnm, live_m, acc);
    } else {
      const auto tm = xa_air_blk_term(al_vec_ref(blocks, pb));
      return xa_air_kd_sec_backs(
        al_tail(rpo),
        blocks,
        rn,
        hr,
        hnm,
        live_m,
        al_if(al_is_null(tm), [&]() { return acc; }, [&]() { return xa_air_r8_term_edges(xa_air_term_args(tm), hnm, pb, acc); })
      );
    }
  }
}

/// True when `h` dominates every live backedge source `pb` in `backs` (`h == 0` dominates all).
// local
[[nodiscard]] AlVal xa_air_kd_sec_dom_ok_p(int64_t h, auto backs, auto idom) {
  if (al_is_null(backs) || (h == int64_t{0})) {
    return true;
  } else if (!(al_truthy(xa_air_v_dom_p(h, al_head(al_head(backs)), idom)))) {
    return nullptr;
  } else {
    return xa_air_kd_sec_dom_ok_p(h, al_tail(backs), idom);
  }
}

/// Inspect backedge affine steps for param `(idx, pn)`; returns `(d-min . d-max)` or nil.
// local
[[nodiscard]] AlVal xa_air_kd_sec_step(auto backs, int64_t idx, auto pn, auto mul_m, auto dmin, auto dmax) {
  if (al_is_null(backs)) {
    if (al_is_null(dmin)) {
      return nullptr;
    } else {
      return al_cons(dmin, dmax);
    }
  } else {
    const auto ea = al_tail(al_head(backs));
    if (idx >= xa_list_len(ea)) {
      return nullptr;
    } else {
      const auto p = xa_air_opt_kd_aff_of(al_nth(idx, ea), mul_m);
      if (al_is_null(p) ||
        (!(al_equal(al_head(p), pn))) ||
        (al_tail(p) < int64_t{0}) ||
        (al_tail(p) > int64_t{1048576})) {
        return nullptr;
      } else {
        const auto d = al_tail(p);
        return xa_air_kd_sec_step(
          al_tail(backs),
          idx,
          pn,
          mul_m,
          al_if((al_is_null(dmin) || (d < dmin)), [&]() { return d; }, [&]() { return dmin; }),
          al_if((al_is_null(dmax) || (d > dmax)), [&]() { return d; }, [&]() { return dmax; })
        );
      }
    }
  }
}

/// Find smallest verified max trip count `M` from any constant-positive-step primary IV of `h`.
// local
[[nodiscard]] AlVal xa_air_kd_sec_trips(auto params, int64_t idx, auto fwd_j, auto seen_j, auto backs, auto mul_m, auto best) {
  if (al_is_null(params) || al_is_null(fwd_j) || al_is_null(seen_j)) {
    return best;
  } else {
    const auto pn = xa_air_v_param_name(al_head(params));
    const auto fj = al_head(fwd_j);
    const auto sj = al_head(seen_j);
    const auto st = [&]() -> AlVal {
      if (al_is_pair(fj) &&
        (al_head(fj) == al_tail(fj)) &&
        al_is_pair(sj) &&
        (al_head(sj) == al_head(fj)) &&
        (al_tail(sj) >= al_head(fj))) {
        return xa_air_kd_sec_step(backs, idx, pn, mul_m, nullptr, nullptr);
      } else {
        return nullptr;
      }
    }();
    const auto m = [&]() -> AlVal {
      if (al_is_pair(st) &&
        (al_head(st) > int64_t{0}) &&
        (al_head(st) == al_tail(st)) &&
        ((al_tail(sj) + al_head(st)) <= xa_air_opt_kd_max64())) {
        const auto t0 = al_div((al_tail(sj) - al_head(fj)), al_head(st));
        if ((t0 >= int64_t{0}) && (t0 <= int64_t{100000000})) {
          return t0;
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    }();
    return xa_air_kd_sec_trips(
      al_tail(params),
      al_fx_add(idx, int64_t{1}),
      al_tail(fwd_j),
      al_tail(seen_j),
      backs,
      mul_m,
      al_if(((!al_is_null(m)) && (al_is_null(best) || (m < best))), [&]() { return m; }, [&]() { return best; })
    );
  }
}

/// Record tight secondary-IV bounds `p_k in [k0_lo, k0_hi + M * d_max]` for header `h` into `sec-m`.
// local
[[nodiscard]] AlVal xa_air_kd_sec_fill(int64_t h, auto params, int64_t idx, auto fwd_j, auto seen_j, auto backs, auto mul_m, auto m, auto sec_m) {
  if (al_is_null(params) || al_is_null(fwd_j)) {
    return sec_m;
  } else {
    const auto pn = xa_air_v_param_name(al_head(params));
    const auto fj = al_head(fwd_j);
    const auto sj = al_if(al_is_pair(seen_j), [&]() { return al_head(seen_j); }, [&]() { return nullptr; });
    const auto st = al_if(al_is_pair(fj), [&]() { return xa_air_kd_sec_step(backs, idx, pn, mul_m, nullptr, nullptr); }, [&]() { return nullptr; });
    const auto nr = [&]() -> AlVal {
      if (al_is_pair(st) && (al_tail(st) > int64_t{0})) {
        const auto lo = al_head(fj);
        const auto hi = (al_tail(fj) + (m * al_tail(st)));
        if ((lo >= (xa_air_opt_kd_min64() + int64_t{67108864})) &&
          (hi <= (xa_air_opt_kd_max64() - int64_t{67108864}))) {
          return xa_air_opt_kd_mk(lo, hi);
        } else {
          return nullptr;
        }
      } else {
        return nullptr;
      }
    }();
    const auto tighter = ((!al_is_null(nr)) &&
      (al_is_null(sj) || (al_tail(sj) > al_tail(nr)) || (al_head(sj) < al_head(nr))));
    return xa_air_kd_sec_fill(
      h,
      al_tail(params),
      al_fx_add(idx, int64_t{1}),
      al_tail(fwd_j),
      al_if(al_is_pair(seen_j), [&]() { return al_tail(seen_j); }, [&]() { return nullptr; }),
      backs,
      mul_m,
      m,
      al_if(al_truthy(tighter), [&]() { return al_put(sec_m, al_cat(al_str(h), al_cat("#", al_str(idx))), nr); }, [&]() { return sec_m; })
    );
  }
}

/// Walk headers `hdrs` computing proven secondary-IV bounds from verified `wr1`.
// local
[[nodiscard]] AlVal xa_air_kd_sec_hdrs(auto hdrs, auto rpo, auto blocks, auto blkidx, auto rn, auto spec_m, auto entry_seed, auto live_m, auto seen_m, auto pend_m, auto mul_m, auto idom, auto acc) {
  if (al_is_null(hdrs)) {
    return acc;
  } else {
    const auto h = al_head(hdrs);
    const auto blk = al_vec_ref(blocks, h);
    const auto params = xa_air_blk_params(blk);
    const auto seen_j = al_get(seen_m, h);
    const auto f0 = al_get(pend_m, h);
    const auto fedges = al_if(((h == int64_t{0}) && (!al_is_null(entry_seed))), [&]() { return al_cons(entry_seed, f0); }, [&]() { return f0; });
    const auto ok0 = (al_is_pair(params) &&
      al_is_pair(seen_j) &&
      al_is_pair(fedges) &&
      (!al_truthy(xa_air_opt_kb_any_top_p(fedges))) &&
      (!(al_has(spec_m, h))) &&
      (!(al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler")))));
    const auto hr = al_if(al_truthy(ok0), [&]() { return xa_air_opt_rn_get(rn, h); }, [&]() { return nullptr; });
    const auto backs = [&]() -> AlVal {
      if (al_is_null(hr)) {
        return nullptr;
      } else {
        return xa_air_kd_sec_backs(
          rpo,
          al_narrow<std::vector<AlVal>>(blocks),
          rn,
          hr,
          al_str(xa_air_blk_name(blk)),
          live_m,
          nullptr
        );
      }
    }();
    const auto idom1 = al_if((al_is_pair(backs) && (h > int64_t{0}) && al_is_null(idom)), [&]() { return al_nth(int64_t{2}, xa_air_opt_blks_pri(blocks, blkidx)); }, [&]() { return idom; });
    if (al_is_null(backs) || (!(al_truthy(xa_air_kd_sec_dom_ok_p(h, backs, idom1))))) {
      return xa_air_kd_sec_hdrs(
        al_tail(hdrs),
        rpo,
        blocks,
        blkidx,
        rn,
        spec_m,
        entry_seed,
        live_m,
        seen_m,
        pend_m,
        mul_m,
        idom1,
        acc
      );
    } else {
      const auto fwd_j = xa_air_opt_kd_join_edges(params, fedges, nullptr);
      const auto m = xa_air_kd_sec_trips(params, int64_t{0}, fwd_j, seen_j, backs, mul_m, nullptr);
      return xa_air_kd_sec_hdrs(
        al_tail(hdrs),
        rpo,
        blocks,
        blkidx,
        rn,
        spec_m,
        entry_seed,
        live_m,
        seen_m,
        pend_m,
        mul_m,
        idom1,
        al_if(al_is_null(m), [&]() { return acc; }, [&]() { return xa_air_kd_sec_fill(h, params, int64_t{0}, fwd_j, seen_j, backs, mul_m, m, acc); })
      );
    }
  }
}

/// Entry point called by `xa-air-opt-kd-fn-seeded` after `wr1` converges to derive secondary-IV bounds.
[[nodiscard]] AlVal xa_air_opt_kd_sec_bounds(auto rpo, auto blocks, auto blkidx, auto rn, auto back_m, auto spec_m, auto idom, auto entry_seed, auto wr1) {
  return xa_air_kd_sec_hdrs(
    al_map_keys(back_m),
    rpo,
    blocks,
    blkidx,
    rn,
    spec_m,
    entry_seed,
    al_nth(int64_t{3}, wr1),
    al_nth(int64_t{4}, wr1),
    al_nth(int64_t{6}, wr1),
    al_nth(int64_t{8}, wr1),
    idom,
    AlMap{}
  );
}

/// True when any block in `blks[b..nb)` still contains a direct self-`tailcall` to `nm`.
[[nodiscard]] AlVal xa_air_kd_has_self_tc_p(std::vector<AlVal> blks, int64_t b, int64_t nb, auto nm) {
  if (b >= nb) {
    return nullptr;
  } else {
    const auto tm = xa_air_blk_term(al_vec_ref(blks, b));
    const auto top = al_if(al_is_null(tm), [&]() { return ""; }, [&]() { return al_str(xa_air_term_op(tm)); });
    const auto tas = al_if(al_is_null(tm), [&]() { return nullptr; }, [&]() { return xa_air_term_args(tm); });
    if ((al_equal(top, "tailcall") || al_equal(top, "tailcall.u")) &&
      al_is_pair(tas) &&
      al_eq(xa_air_v_op_tag(al_head(tas)), al_sym("imm-sym")) &&
      al_equal(al_str(xa_air_v_op_arg1(al_head(tas))), nm)) {
      return true;
    } else {
      return xa_air_kd_has_self_tc_p(blks, al_fx_add(b, int64_t{1}), nb, nm);
    }
  }
}

/// Extract `(lo . hi)` tagged-bits (for `val (fix)`) or raw `i64` interval from parameter fact list `fs`, else nil.
[[nodiscard]] AlVal xa_air_kd_param_rng_fact(auto ty, auto fs) {
  if (al_is_null(fs)) {
    return nullptr;
  } else if (al_is_pair(al_head(fs)) &&
    al_equal(al_str(al_head(al_head(fs))), "range") &&
    al_is_pair(al_tail(al_head(fs))) &&
    al_is_pair(al_tail(al_tail(al_head(fs))))) {
    const auto lo = al_nth(int64_t{1}, al_head(fs));
    const auto hi = al_nth(int64_t{2}, al_head(fs));
    if ((!al_is_int(lo)) || al_is_f64(lo) || (!al_is_int(hi)) || al_is_f64(hi) || (lo > hi)) {
      return nullptr;
    } else if (al_equal(ty, "val") &&
      al_truthy(xa_air_v_has_fact_p(fs, "fix")) &&
      (lo >= int64_t{-1152921504606846976LL}) &&
      (hi <= int64_t{1152921504606846975LL})) {
      return xa_air_opt_kd_mk((lo * int64_t{8}), (hi * int64_t{8}));
    } else if (al_equal(ty, "i64")) {
      return xa_air_opt_kd_mk(lo, hi);
    } else {
      return nullptr;
    }
  } else {
    return xa_air_kd_param_rng_fact(ty, al_tail(fs));
  }
}

/// Merge block-0 verified `(range lo hi)` parameter facts with optional caller seed tuple `tup`.
// local
[[nodiscard]] AlVal xa_air_kd_merge_b0_ps(auto ps, auto tup, auto acc) {
  if (al_is_null(ps)) {
    return al_reverse(acc);
  } else {
    const auto p = al_head(ps);
    const auto r0 = xa_air_kd_param_rng_fact(al_str(xa_air_v_param_type(p)), xa_air_v_param_facts(p));
    const auto t0 = al_if(al_is_pair(tup), [&]() { return al_head(tup); }, [&]() { return nullptr; });
    const auto m = [&]() -> AlVal {
      if (al_is_null(r0)) {
        return t0;
      } else if (al_is_null(t0)) {
        return r0;
      } else {
        return xa_air_opt_kd_meet(r0, t0);
      }
    }();
    return xa_air_kd_merge_b0_ps(
      al_tail(ps),
      al_if(al_is_pair(tup), [&]() { return al_tail(tup); }, [&]() { return nullptr; }),
      al_cons(m, acc)
    );
  }
}

/// Build merged entry-seed interval tuple for block 0 of `fn` from `tup` and block-0 `(range ...)` facts.
[[nodiscard]] AlVal xa_air_kd_merge_b0_seed(auto fn, auto tup) {
  const auto blks = xa_air_fn_blocks(fn);
  if (al_len(blks) == int64_t{0}) {
    return tup;
  } else {
    const auto ps = xa_air_blk_params(al_at_c<0>(blks));
    if (al_is_null(ps)) {
      return nullptr;
    } else {
      return xa_air_kd_merge_b0_ps(
        ps,
        al_if((al_is_pair(tup) && (xa_list_len(tup) == xa_list_len(ps))), [&]() { return tup; }, [&]() { return nullptr; }),
        nullptr
      );
    }
  }
}

/// Match `(l.add`/`l.sub` `var imm)` step definition for `vn`, returning `(base . imm)` or nil.
// local
[[nodiscard]] AlVal xa_air_kd_mod_step_def(auto vn, auto def_m) {
  const auto ins = al_get(def_m, vn);
  if (al_is_null(ins)) {
    return nullptr;
  } else {
    const auto op = xa_air_r8_opstr(ins);
    const auto as = xa_air_inst_args(ins);
    if ((al_equal(op, "l.add") || al_equal(op, "l.sub")) &&
      al_is_pair(as) &&
      al_is_pair(al_tail(as))) {
      const auto a0 = al_nth(int64_t{0}, as);
      const auto a1 = al_nth(int64_t{1}, as);
      if (al_eq(xa_air_v_op_tag(a0), al_sym("var")) && al_eq(xa_air_v_op_tag(a1), al_sym("imm-i"))) {
        return al_cons(xa_air_v_op_arg1(a0), xa_air_v_op_arg1(a1));
      } else if (al_equal(op, "l.add") &&
        al_eq(xa_air_v_op_tag(a1), al_sym("var")) &&
        al_eq(xa_air_v_op_tag(a0), al_sym("imm-i"))) {
        return al_cons(xa_air_v_op_arg1(a1), xa_air_v_op_arg1(a0));
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  }
}

/// True when every forward/back edge at slot `idx` preserves `0 (mod 8)` for `pn`.
// local
[[nodiscard]] AlVal xa_air_kd_param_mod8_edges(auto edges, int64_t idx, auto pn, auto def_m, auto valtbl, auto is_back) {
  if (al_is_null(edges)) {
    return true;
  } else if (idx >= xa_list_len(al_head(edges))) {
    return nullptr;
  } else {
    const auto a = al_nth(idx, al_head(edges));
    const auto tg = xa_air_v_op_tag(a);
    const auto ok = [&]() -> AlVal {
      if (al_truthy(is_back)) {
        return al_and(
          al_eq(tg, al_sym("var")),
          [&]() -> AlVal {
            return [&]() -> AlVal {
              const auto sd = xa_air_kd_mod_step_def(xa_air_v_op_arg1(a), def_m);
              return (al_is_pair(sd) &&
                al_equal(al_head(sd), pn) &&
                al_is_int(al_tail(sd)) &&
                (!al_is_f64(al_tail(sd))) &&
                (al_mod(al_tail(sd), int64_t{8}) == int64_t{0}));
            }();
          }
        );
      } else {
        return al_or(
          (al_eq(tg, al_sym("imm-i")) &&
            al_is_int(xa_air_v_op_arg1(a)) &&
            (!al_is_f64(xa_air_v_op_arg1(a))) &&
            (al_mod(xa_air_v_op_arg1(a), int64_t{8}) == int64_t{0})),
          [&]() -> AlVal {
            return al_and(
              al_eq(tg, al_sym("var")),
              [&]() -> AlVal {
                return xa_air_opt_tags_has_p(xa_air_v_val_facts(xa_air_v_op_arg1(a), valtbl), "fix");
              }
            );
          }
        );
      }
    }();
    if (al_truthy(ok)) {
      return xa_air_kd_param_mod8_edges(al_tail(edges), idx, pn, def_m, valtbl, is_back);
    } else {
      return nullptr;
    }
  }
}

/// Collect syntactic `(fwd-edges . back-edges)` targeting `hnm` across `rpo`.
// local
[[nodiscard]] AlVal xa_air_kd_mod8_collect(auto rpo, std::vector<AlVal> blocks, auto rn, int64_t hr, auto hnm, auto fwd, auto back) {
  if (al_is_null(rpo)) {
    return al_cons(fwd, back);
  } else {
    const auto b = al_head(rpo);
    const auto tm = xa_air_blk_term(al_vec_ref(blocks, b));
    const auto br = xa_air_opt_rn_get(rn, b);
    if (al_is_null(tm) || al_is_null(br)) {
      return xa_air_kd_mod8_collect(al_tail(rpo), blocks, rn, hr, hnm, fwd, back);
    } else {
      const auto is_b = (br >= hr);
      return xa_air_kd_mod8_collect(
        al_tail(rpo),
        blocks,
        rn,
        hr,
        hnm,
        al_if(al_truthy(is_b), [&]() { return fwd; }, [&]() { return xa_air_r8_term_edges(xa_air_term_args(tm), hnm, int64_t{-1}, fwd); }),
        al_if(al_truthy(is_b), [&]() { return xa_air_r8_term_edges(xa_air_term_args(tm), hnm, int64_t{-1}, back); }, [&]() { return back; })
      );
    }
  }
}

/// Mark `i64` header params of `h` that are unconditionally `0 (mod 8)` into `acc`.
// local
[[nodiscard]] AlVal xa_air_kd_mod8_params(auto params, int64_t idx, auto fwd, auto back, auto def_m, auto valtbl, auto acc) {
  if (al_is_null(params)) {
    return acc;
  } else {
    const auto p = al_head(params);
    const auto pn = xa_air_v_param_name(p);
    const auto ok = al_and(
      al_equal(al_str(xa_air_v_param_type(p)), "i64"),
      [&]() -> AlVal {
        return al_and(
          xa_air_kd_param_mod8_edges(fwd, idx, pn, def_m, valtbl, nullptr),
          [&]() -> AlVal {
            return xa_air_kd_param_mod8_edges(back, idx, pn, def_m, valtbl, true);
          }
        );
      }
    );
    return xa_air_kd_mod8_params(
      al_tail(params),
      al_fx_add(idx, int64_t{1}),
      fwd,
      back,
      def_m,
      valtbl,
      al_if(al_truthy(ok), [&]() { return al_put(acc, al_cat("m8:", pn), true); }, [&]() { return acc; })
    );
  }
}

/// Scan all loop headers in `hdrs` for unconditionally `0 (mod 8)` unboxed `i64` IV parameters.
// local
[[nodiscard]] AlVal xa_air_kd_mod8_hdrs(auto hdrs, auto rpo, std::vector<AlVal> blocks, auto rn, auto def_m, auto valtbl, auto acc) {
  if (al_is_null(hdrs)) {
    return acc;
  } else {
    const auto h = al_head(hdrs);
    const auto blk = al_vec_ref(blocks, h);
    const auto ps = xa_air_blk_params(blk);
    const auto hr = al_if(((h > int64_t{0}) && al_is_pair(ps)), [&]() { return xa_air_opt_rn_get(rn, h); }, [&]() { return nullptr; });
    if (al_is_null(hr)) {
      return xa_air_kd_mod8_hdrs(al_tail(hdrs), rpo, blocks, rn, def_m, valtbl, acc);
    } else {
      const auto fb = xa_air_kd_mod8_collect(
        rpo,
        blocks,
        rn,
        hr,
        al_str(xa_air_blk_name(blk)),
        nullptr,
        nullptr
      );
      const auto nacc = al_if((al_is_pair(al_head(fb)) && al_is_pair(al_tail(fb))), [&]() { return xa_air_kd_mod8_params(ps, int64_t{0}, al_head(fb), al_tail(fb), def_m, valtbl, acc); }, [&]() { return acc; });
      return xa_air_kd_mod8_hdrs(al_tail(hdrs), rpo, blocks, rn, def_m, valtbl, nacc);
    }
  }
}

/// Fast check: true when any non-entry header `h > 0` in `hdrs` carries an `i64` parameter.
// local
[[nodiscard]] bool xa_air_kd_hdrs_has_i64_p(auto hdrs, auto ps, std::vector<AlVal> blocks) {
  if (al_is_pair(ps)) {
    if (al_equal(al_str(xa_air_v_param_type(al_head(ps))), "i64")) {
      return true;
    } else {
      return xa_air_kd_hdrs_has_i64_p(hdrs, al_tail(ps), blocks);
    }
  } else if (al_is_null(hdrs)) {
    return false;
  } else if (al_head(hdrs) > int64_t{0}) {
    return xa_air_kd_hdrs_has_i64_p(
      al_tail(hdrs),
      xa_air_blk_params(al_vec_ref(blocks, al_head(hdrs))),
      blocks
    );
  } else {
    return xa_air_kd_hdrs_has_i64_p(al_tail(hdrs), nullptr, blocks);
  }
}

/// Build `mod8-m` (`var -> t`) for unboxed `i64` loop-header IVs that are unconditionally multiples of 8.
[[nodiscard]] AlVal xa_air_kd_build_mod8_m(auto rpo, std::vector<AlVal> blocks, auto rn, auto back_m, auto valtbl) {
  const auto hdrs = al_if((al_len(back_m) == int64_t{0}), [&]() { return nullptr; }, [&]() { return al_map_keys(back_m); });
  if (al_list_empty(hdrs) || (!(xa_air_kd_hdrs_has_i64_p(hdrs, nullptr, blocks)))) {
    return AlMap{};
  } else {
    return xa_air_kd_mod8_hdrs(
      hdrs,
      rpo,
      blocks,
      rn,
      al_nth(int64_t{0}, xa_air_r1_scan_blks(
        blocks,
        int64_t{0},
        al_len(blocks),
        AlMap{},
        AlMap{},
        AlMap{},
        AlMap{}
      )),
      valtbl,
      AlMap{}
    );
  }
}

/// Stamp converged KD `(range lo hi)` facts onto `val (fix)` loop-header params for downstream `dom-prop`.
// local
[[nodiscard]] AlVal xa_air_kd_stamp_ps(auto ps, auto vals, auto acc, auto chg) {
  if (al_is_null(ps) || al_is_null(vals)) {
    return al_cons(al_reverse(xa_rev_prepend(ps, acc)), chg);
  } else {
    const auto p = al_head(ps);
    const auto rv = al_head(vals);
    const auto fs = xa_air_v_param_facts(p);
    const auto ok = al_and(
      al_is_pair(rv),
      [&]() -> AlVal {
        return al_and(
          al_equal(al_str(xa_air_v_param_type(p)), "val"),
          [&]() -> AlVal {
            return al_and(
              xa_air_v_has_fact_p(fs, "fix"),
              [&]() -> AlVal {
                return al_is_null(xa_air_kd_param_rng_fact("val", fs));
              }
            );
          }
        );
      }
    );
    const auto lo0 = al_if(al_truthy(ok), [&]() { return al_head(rv); }, [&]() { return int64_t{0}; });
    const auto hi0 = al_if(al_truthy(ok), [&]() { return al_tail(rv); }, [&]() { return int64_t{0}; });
    const auto lo = [&]() -> AlVal {
      if (al_truthy(ok)) {
        if ((lo0 < int64_t{0}) && (!(al_mod(lo0, int64_t{8}) == int64_t{0}))) {
          return (al_div(lo0, int64_t{8}) - int64_t{1});
        } else {
          return al_div(lo0, int64_t{8});
        }
      } else {
        return int64_t{0};
      }
    }();
    const auto hi = [&]() -> AlVal {
      if (al_truthy(ok)) {
        if ((hi0 > int64_t{0}) && (!(al_mod(hi0, int64_t{8}) == int64_t{0}))) {
          return (al_div(hi0, int64_t{8}) + int64_t{1});
        } else {
          return al_div(hi0, int64_t{8});
        }
      } else {
        return int64_t{0};
      }
    }();
    const auto add_p = al_and(
      ok,
      [&]() -> AlVal {
        return ((lo <= hi) &&
          (lo >= int64_t{-1152921504606846976LL}) &&
          (hi <= int64_t{1152921504606846975LL}) &&
          ((lo > int64_t{-1152921504606846976LL}) || (hi < int64_t{1152921504606846975LL})));
      }
    );
    const auto np = [&]() -> AlVal {
      if (al_truthy(add_p)) {
        return al_list(
          xa_air_v_param_name(p),
          xa_air_v_param_type(p),
          al_cons(al_list("range", lo, hi), fs)
        );
      } else {
        return p;
      }
    }();
    return xa_air_kd_stamp_ps(
      al_tail(ps),
      al_tail(vals),
      al_cons(np, acc),
      al_or(chg, [&]() -> AlVal { return add_p; })
    );
  }
}

/// Build initial `blks-m` stamping proven `(range ...)` facts onto non-entry loop headers `h > 0`.
[[nodiscard]] AlVal xa_air_kd_stamp_hdr_rngs(auto hdrs, std::vector<AlVal> blocks, auto seen_m, auto blks_m) {
  if (al_is_null(hdrs)) {
    return blks_m;
  } else {
    const auto h = al_head(hdrs);
    const auto blk = al_vec_ref(blocks, h);
    const auto vals = al_get(seen_m, h);
    if ((h <= int64_t{0}) ||
      al_is_null(vals) ||
      al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler"))) {
      return xa_air_kd_stamp_hdr_rngs(al_tail(hdrs), blocks, seen_m, blks_m);
    } else {
      const auto pr = xa_air_kd_stamp_ps(xa_air_blk_params(blk), vals, nullptr, nullptr);
      return xa_air_kd_stamp_hdr_rngs(
        al_tail(hdrs),
        blocks,
        seen_m,
        [&]() -> AlVal {
          if (al_truthy(al_tail(pr))) {
            return al_put(blks_m, h, xa_air_mk_blk(
              xa_air_blk_id(blk),
              xa_air_blk_name(blk),
              al_head(pr),
              xa_air_blk_insts(blk),
              xa_air_blk_term(blk),
              xa_air_blk_attrs(blk)
            ));
          } else {
            return blks_m;
          }
        }()
      );
    }
  }
}

