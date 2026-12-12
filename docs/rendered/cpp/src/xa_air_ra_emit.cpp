// [Alien pure view (cpp) | 164 fns, 0 structs | 0 effectful]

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
template <typename T> inline bool al_is_vec(const T& x) {
  using D = std::decay_t<T>;
  if constexpr (requires { x.size(); x.data(); } && !std::is_same_v<D, std::string>) { (void)x; return true; }
  else if constexpr (requires { x.has_value(); *x; }) return x.has_value() && al_is_vec(*x);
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
template <typename M, typename K> inline auto al_del(const M& m, const K& k) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {
    DM r = m; r.erase(static_cast<typename DM::key_type>(k)); return r;
  } else if constexpr (std::is_same_v<DM, AlVal>) {
    if (const auto* mp = m.template try_as<std::unordered_map<AlVal, AlVal>>()) return al_del(*mp, k);
    return AlMap{};
  } else { (void)m; (void)k; return AlMap{}; }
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
inline std::string al_format_sexp(const AlVal&) { return {}; }
inline bool al_string_eq_at(const std::string& s, int64_t pos, const std::string& pat) {
  if (pos < 0 || static_cast<std::size_t>(pos) + pat.size() > s.size()) return false;
  return s.compare(static_cast<std::size_t>(pos), pat.size(), pat) == 0;
}

[[nodiscard]] AlVal xa_air_ra_fast_mark_ec_pairs(auto pairs, auto cross_m);
[[nodiscard]] AlVal xa_air_ra_chk_adj_ecs(auto ecs, auto m);
[[nodiscard]] AlVal xa_air_ra_chk_cls(auto v, auto ccm);
[[nodiscard]] AlVal xa_air_ra_chk_save_slots(auto pairs, auto gc_floor, auto n_gc_slots, auto gc_cap_p, auto owned_m, auto target, auto seen, auto pos, auto errs);
[[nodiscard]] AlVal xa_air_ra_chk_pairs_raw_sizes(auto pairs, auto m);
[[nodiscard]] AlVal xa_air_ra_check_result_core(auto mfn, auto target, auto res, auto pr);
[[nodiscard]] AlVal xa_air_ra_chk_a64_csp_blks(auto blks, auto i, auto n, auto counted_p, auto plan, auto errs);
[[nodiscard]] AlVal xa_air_ra_chk_a64_csp_insts(auto ms, auto i, auto n, auto errs);
[[nodiscard]] AlVal xa_air_ra_chk_plan_has_gc_p(auto plan);
[[nodiscard]] AlVal xa_air_ra_chk_ents_have_gc_p(auto ents);
[[nodiscard]] AlVal xa_air_ra_ae_scrubs_locs_p(auto loc_map, auto locs, auto vids);
[[nodiscard]] AlVal xa_air_ra_bs_csp_bare_mfn(auto fl);
[[nodiscard]] AlVal xa_air_ra_bs_csp_press_mfn(auto n, auto two_p);
[[nodiscard]] AlVal xa_air_ra_bs_csp_insts(auto i, auto n, auto kind, auto acc);
[[nodiscard]] AlVal xa_air_ra_bs_csp_uncounted_p(auto mfn, auto tgt);
[[nodiscard]] AlVal xa_air_ra_bs_csp_raw_val_p(auto i, auto n, auto loc_map);

/// Marks all vregs participating in a block's edge copies as cross-block so the fast allocator assigns them slots.
[[nodiscard]] AlVal xa_air_ra_fast_mark_ecs(auto ecs, auto cross_m) {
  if (al_is_null(ecs)) {
    return cross_m;
  } else {
    const auto pairs = al_nth(int64_t{1}, al_head(ecs));
    return xa_air_ra_fast_mark_ecs(al_tail(ecs), xa_air_ra_fast_mark_ec_pairs(pairs, cross_m));
  }
}

/// Adds both destination and source vregs of edge-copy pairs into the cross-block spill map.
[[nodiscard]] AlVal xa_air_ra_fast_mark_ec_pairs(auto pairs, auto cross_m) {
  if (al_is_null(pairs)) {
    return cross_m;
  } else {
    const auto p = al_head(pairs);
    const auto cm1 = al_put(al_put(cross_m, al_tail(p), true), al_head(p), true);
    return xa_air_ra_fast_mark_ec_pairs(al_tail(pairs), cm1);
  }
}

/// Single-pass O(N) use scanner detecting cross-block, safepoint-crossing, and call-crossing vregs without liveness fixpoint.
[[nodiscard]] AlVal xa_air_ra_fast_scan_uses(auto uses, auto ipos, auto bid, auto sp_cnt, auto call_cnt, auto def_blk, auto cross_m, auto sp_cross_m, auto call_cross_m, auto def_sp_m, auto def_call_m, auto fixed_m, auto spans) {
  if (al_is_null(uses)) {
    return al_list(cross_m, sp_cross_m, call_cross_m, fixed_m, spans);
  } else {
    const auto u = al_head(uses);
    const auto vid = al_at_c<1>(u);
    const auto con = al_at_c<2>(u);
    const auto db = al_get(def_blk, vid);
    const auto cross_p = (al_is_null(db) || (!(db == bid)));
    const auto cm1 = al_if(al_truthy(cross_p), [&]() { return al_put(cross_m, vid, true); }, [&]() { return cross_m; });
    const auto dsp = al_get(def_sp_m, vid);
    const auto dc = al_get(def_call_m, vid);
    const auto spm1 = al_if(((!al_is_null(dsp)) && (sp_cnt > dsp)), [&]() { return al_put(sp_cross_m, vid, true); }, [&]() { return sp_cross_m; });
    const auto clm1 = al_if(((!al_is_null(dc)) && (call_cnt > dc)), [&]() { return al_put(call_cross_m, vid, true); }, [&]() { return call_cross_m; });
    const auto fm1 = al_if((al_is_pair(con) && al_eq(al_head(con), al_sym("fixed")) && (!(al_has(fixed_m, vid)))), [&]() { return al_put(fixed_m, vid, al_nth(int64_t{1}, con)); }, [&]() { return fixed_m; });
    const auto sp1 = xa_air_ra_iv_extend_span(vid, ipos, spans);
    return xa_air_ra_fast_scan_uses(
      al_tail(uses),
      ipos,
      bid,
      sp_cnt,
      call_cnt,
      def_blk,
      cm1,
      spm1,
      clm1,
      def_sp_m,
      def_call_m,
      fm1,
      sp1
    );
  }
}

/// Single-pass O(N) def scanner recording defining block, safepoint/call counters, arena region, and non-SSA redefinitions.
[[nodiscard]] AlVal xa_air_ra_fast_scan_defs(auto defs, auto ipos, auto bid, auto sp_cnt, auto call_cnt, auto cur_rid, auto def_blk, auto cross_m, auto def_sp_m, auto def_call_m, auto arena_m, auto fixed_m, auto spans) {
  if (al_is_null(defs)) {
    return al_list(def_blk, cross_m, def_sp_m, def_call_m, arena_m, fixed_m, spans);
  } else {
    const auto d = al_head(defs);
    const auto vid = al_at_c<1>(d);
    const auto con = al_at_c<2>(d);
    const auto dpos = al_if(al_eq(con, al_sym("early")), [&]() { return ipos; }, [&]() { return al_fx_add(ipos, int64_t{1}); });
    const auto cm1 = al_if(al_has(def_blk, vid), [&]() { return al_put(cross_m, vid, true); }, [&]() { return cross_m; });
    const auto db1 = al_put(def_blk, vid, bid);
    const auto dsp1 = al_put(def_sp_m, vid, sp_cnt);
    const auto dc1 = al_put(def_call_m, vid, call_cnt);
    const auto am1 = al_if((!al_is_null(cur_rid)), [&]() { return al_put(arena_m, vid, cur_rid); }, [&]() { return arena_m; });
    const auto fm1 = al_if((al_is_pair(con) && al_eq(al_head(con), al_sym("fixed")) && (!(al_has(fixed_m, vid)))), [&]() { return al_put(fixed_m, vid, al_nth(int64_t{1}, con)); }, [&]() { return fixed_m; });
    const auto sp1 = xa_air_ra_iv_extend_span(vid, dpos, spans);
    return xa_air_ra_fast_scan_defs(
      al_tail(defs),
      ipos,
      bid,
      sp_cnt,
      call_cnt,
      cur_rid,
      db1,
      cm1,
      dsp1,
      dc1,
      am1,
      fm1,
      sp1
    );
  }
}

/// Scans one block's instructions in O(N) to gather spans, crossing flags, flag ranges, safepoints, calls, and arena exits.
[[nodiscard]] AlVal xa_air_ra_fast_scan_insts(auto minsts, auto i, auto n, auto blk_start, auto bid, auto id_map, auto sp_cnt, auto call_cnt, auto astk, auto flag_open, auto def_blk, auto cross_m, auto sp_cross_m, auto call_cross_m, auto def_sp_m, auto def_call_m, auto arena_m, auto fixed_m, auto spans, auto fr_acc, auto sp_acc, auto call_acc, auto clob_acc, auto ae_acc, auto fclob_acc) {
  if (i >= n) {
    const auto blk_end = al_fx_add(blk_start, al_fx_mul(int64_t{2}, al_fx_add(n, int64_t{1})));
    const auto fr_acc1 = al_if(al_is_null(flag_open), [&]() { return fr_acc; }, [&]() { return al_cons(al_cons(flag_open, blk_end), fr_acc); });
    return al_list(
      blk_end,
      def_blk,
      cross_m,
      sp_cross_m,
      call_cross_m,
      def_sp_m,
      def_call_m,
      arena_m,
      fixed_m,
      spans,
      fr_acc1,
      sp_acc,
      call_acc,
      clob_acc,
      ae_acc,
      fclob_acc
    );
  } else {
    const auto ipos = al_fx_add(blk_start, al_fx_mul(int64_t{2}, al_fx_add(i, int64_t{1})));
    const auto mi = al_vec_ref(minsts, i);
    const auto uses = al_at_c<1>(mi);
    const auto defs = al_at_c<2>(mi);
    const auto clobs = al_at_c<3>(mi);
    const auto fl = al_at_c<4>(mi);
    const auto tcall_p = al_if(((fl & int64_t{3}) == int64_t{0}), [&]() { return nullptr; }, [&]() { return xa_air_v_tailcall_op_p(al_at_c<0>(mi)); });
    const auto sp_p = ((!al_truthy(tcall_p)) && (!((fl & int64_t{1}) == int64_t{0})));
    const auto call_p = ((!al_truthy(tcall_p)) && (!((fl & int64_t{2}) == int64_t{0})));
    const auto fdef_p = (!((fl & int64_t{4}) == int64_t{0}));
    const auto fuse_p = (!((fl & int64_t{8}) == int64_t{0}));
    const auto aenter_p = (!((fl & int64_t{16}) == int64_t{0}));
    const auto aexit_p = (!((fl & int64_t{32}) == int64_t{0}));
    const auto fclob_acc1 = [&]() -> AlVal {
      if ((!al_is_null(flag_open)) &&
        (!al_truthy(fuse_p)) &&
        (al_truthy(fdef_p) || al_truthy(call_p) || al_truthy(xa_air_ra_in_list_p("flags", clobs)))) {
        return al_cons(ipos, fclob_acc);
      } else {
        return fclob_acc;
      }
    }();
    const auto fr_acc1 = al_if((al_truthy(fuse_p) && (!al_is_null(flag_open))), [&]() { return al_cons(al_cons(flag_open, ipos), fr_acc); }, [&]() { return fr_acc; });
    const auto flag_open1 = [&]() -> AlVal {
      if (al_truthy(fdef_p)) {
        return ipos;
      } else if (al_truthy(fuse_p)) {
        return nullptr;
      } else {
        return flag_open;
      }
    }();
    const auto ur = xa_air_ra_fast_scan_uses(
      uses,
      ipos,
      bid,
      sp_cnt,
      call_cnt,
      def_blk,
      cross_m,
      sp_cross_m,
      call_cross_m,
      def_sp_m,
      def_call_m,
      fixed_m,
      spans
    );
    const auto cross1 = al_nth(int64_t{0}, ur);
    const auto sp_cross1 = al_nth(int64_t{1}, ur);
    const auto call_cross1 = al_nth(int64_t{2}, ur);
    const auto fixed1 = al_nth(int64_t{3}, ur);
    const auto spans1 = al_nth(int64_t{4}, ur);
    const auto sp_cnt1 = al_if(al_truthy(sp_p), [&]() { return al_fx_add(sp_cnt, int64_t{1}); }, [&]() { return sp_cnt; });
    const auto call_cnt1 = al_if(al_truthy(call_p), [&]() { return al_fx_add(call_cnt, int64_t{1}); }, [&]() { return call_cnt; });
    const auto closing_rid = al_if((al_truthy(aexit_p) && al_is_pair(astk)), [&]() { return al_head(astk); }, [&]() { return nullptr; });
    const auto astk_after_exit = al_if((al_truthy(aexit_p) && al_is_pair(astk)), [&]() { return al_tail(astk); }, [&]() { return astk; });
    const auto def_rid = al_if(al_is_pair(astk_after_exit), [&]() { return al_head(astk_after_exit); }, [&]() { return nullptr; });
    const auto dr = xa_air_ra_fast_scan_defs(
      defs,
      ipos,
      bid,
      sp_cnt1,
      call_cnt1,
      def_rid,
      def_blk,
      cross1,
      def_sp_m,
      def_call_m,
      arena_m,
      fixed1,
      spans1
    );
    const auto def_blk1 = al_nth(int64_t{0}, dr);
    const auto cross2 = al_nth(int64_t{1}, dr);
    const auto def_sp1 = al_nth(int64_t{2}, dr);
    const auto def_call1 = al_nth(int64_t{3}, dr);
    const auto arena1 = al_nth(int64_t{4}, dr);
    const auto fixed2 = al_nth(int64_t{5}, dr);
    const auto spans2 = al_nth(int64_t{6}, dr);
    const auto astk_next = [&]() -> AlVal {
      if (al_truthy(aenter_p)) {
        const auto rid0 = al_get(id_map, xa_air_ra_arena_id_key(bid, i));
        return al_cons(al_if(al_is_null(rid0), [&]() { return int64_t{1}; }, [&]() { return rid0; }), astk_after_exit);
      } else {
        return astk_after_exit;
      }
    }();
    const auto sp_acc1 = al_if(al_truthy(sp_p), [&]() { return al_cons(ipos, sp_acc); }, [&]() { return sp_acc; });
    const auto call_acc1 = al_if(al_truthy(call_p), [&]() { return al_cons(ipos, call_acc); }, [&]() { return call_acc; });
    const auto clob_acc1 = al_if(al_is_null(clobs), [&]() { return clob_acc; }, [&]() { return al_cons(al_cons(ipos, clobs), clob_acc); });
    const auto ae_acc1 = al_if(al_truthy(aexit_p), [&]() { return al_cons(al_list(ipos, xa_air_ra_liv_opnds_vids(defs, nullptr), closing_rid), ae_acc); }, [&]() { return ae_acc; });
    return xa_air_ra_fast_scan_insts(
      minsts,
      al_fx_add(i, int64_t{1}),
      n,
      blk_start,
      bid,
      id_map,
      sp_cnt1,
      call_cnt1,
      astk_next,
      flag_open1,
      def_blk1,
      cross2,
      sp_cross1,
      call_cross1,
      def_sp1,
      def_call1,
      arena1,
      fixed2,
      spans2,
      fr_acc1,
      sp_acc1,
      call_acc1,
      clob_acc1,
      ae_acc1,
      fclob_acc1
    );
  }
}

/// Marks block parameters as cross-block (forcing dedicated slots) and records their entry spans and arena region.
[[nodiscard]] AlVal xa_air_ra_fast_scan_params(auto params, auto bid, auto sp_cnt, auto call_cnt, auto blk_start, auto in_rid, auto def_blk, auto cross_m, auto def_sp_m, auto def_call_m, auto arena_m, auto spans) {
  if (al_is_null(params)) {
    return al_list(def_blk, cross_m, def_sp_m, def_call_m, arena_m, spans);
  } else {
    const auto vid = al_head(params);
    const auto sp1 = xa_air_ra_iv_extend_span(
      vid,
      blk_start,
      xa_air_ra_iv_extend_span(vid, al_fx_add(blk_start, int64_t{1}), spans)
    );
    return xa_air_ra_fast_scan_params(
      al_tail(params),
      bid,
      sp_cnt,
      call_cnt,
      blk_start,
      in_rid,
      al_put(def_blk, vid, bid),
      al_put(cross_m, vid, true),
      al_put(def_sp_m, vid, sp_cnt),
      al_put(def_call_m, vid, call_cnt),
      al_if((!al_is_null(in_rid)), [&]() { return al_put(arena_m, vid, in_rid); }, [&]() { return arena_m; }),
      sp1
    );
  }
}

/// Walks blocks in RPO order to collect all single-pass metadata needed by the O(N) fast allocator.
[[nodiscard]] AlVal xa_air_ra_fast_scan_blks(auto blks, auto ord, auto id_map, auto arena_in, auto cur_pos, auto def_blk, auto cross_m, auto sp_cross_m, auto call_cross_m, auto def_sp_m, auto def_call_m, auto arena_m, auto fixed_m, auto spans, auto fr_acc, auto sp_acc, auto call_acc, auto clob_acc, auto ae_acc, auto fclob_acc, auto blk_spans) {
  if (al_is_null(ord)) {
    return al_list(
      def_blk,
      cross_m,
      sp_cross_m,
      call_cross_m,
      arena_m,
      fixed_m,
      spans,
      al_reverse(fr_acc),
      al_reverse(sp_acc),
      al_reverse(call_acc),
      al_reverse(clob_acc),
      al_reverse(ae_acc),
      al_reverse(fclob_acc),
      blk_spans
    );
  } else {
    const auto bid = al_head(ord);
    const auto blk = al_vec_ref(blks, bid);
    const auto blk_start = cur_pos;
    const auto astk = al_get(arena_in, bid);
    const auto in_rid = al_if(al_is_pair(astk), [&]() { return al_head(astk); }, [&]() { return nullptr; });
    const auto pr = xa_air_ra_fast_scan_params(
      al_at_c<3>(blk),
      bid,
      int64_t{0},
      int64_t{0},
      blk_start,
      in_rid,
      def_blk,
      cross_m,
      def_sp_m,
      def_call_m,
      arena_m,
      spans
    );
    const auto cm1 = xa_air_ra_fast_mark_ecs(al_at_c<6>(blk), al_nth(int64_t{1}, pr));
    const auto minsts = al_at_c<4>(blk);
    const auto ir = xa_air_ra_fast_scan_insts(
      minsts,
      int64_t{0},
      al_len(minsts),
      blk_start,
      bid,
      id_map,
      int64_t{0},
      int64_t{0},
      astk,
      nullptr,
      al_nth(int64_t{0}, pr),
      cm1,
      sp_cross_m,
      call_cross_m,
      al_nth(int64_t{2}, pr),
      al_nth(int64_t{3}, pr),
      al_nth(int64_t{4}, pr),
      fixed_m,
      al_nth(int64_t{5}, pr),
      fr_acc,
      sp_acc,
      call_acc,
      clob_acc,
      ae_acc,
      fclob_acc
    );
    const auto blk_end = al_nth(int64_t{0}, ir);
    const auto bs1 = al_put(blk_spans, bid, al_cons(blk_start, blk_end));
    return xa_air_ra_fast_scan_blks(
      blks,
      al_tail(ord),
      id_map,
      arena_in,
      blk_end,
      al_nth(int64_t{1}, ir),
      al_nth(int64_t{2}, ir),
      al_nth(int64_t{3}, ir),
      al_nth(int64_t{4}, ir),
      al_nth(int64_t{5}, ir),
      al_nth(int64_t{6}, ir),
      al_nth(int64_t{7}, ir),
      al_nth(int64_t{8}, ir),
      al_nth(int64_t{9}, ir),
      al_nth(int64_t{10}, ir),
      al_nth(int64_t{11}, ir),
      al_nth(int64_t{12}, ir),
      al_nth(int64_t{13}, ir),
      al_nth(int64_t{14}, ir),
      al_nth(int64_t{15}, ir),
      bs1
    );
  }
}

/// Pops the next unclobbered local scratch/FP register from a block's per-block register pool.
[[nodiscard]] AlVal xa_air_ra_fast_pick_local(auto pool, auto s, auto e, auto clob_map) {
  if (al_is_null(pool)) {
    return nullptr;
  } else {
    const auto r = al_head(pool);
    if (al_truthy(xa_air_ra_reg_clobbered_p(r, s, e, clob_map))) {
      return xa_air_ra_fast_pick_local(al_tail(pool), s, e, clob_map);
    } else {
      return al_cons(r, al_tail(pool));
    }
  }
}

/// Assigns dedicated spill slots to cross-block/safepoint/call vregs and unique per-block scratch/FP regs to block-local vregs.
[[nodiscard]] AlVal xa_air_ra_fast_assign_safe(auto vregs, auto i, auto n, auto target, auto cross_m, auto sp_cross_m, auto call_cross_m, auto arena_m, auto fixed_m, auto spans, auto def_blk, auto clob_map, auto allow_gc_p, auto loc_map, auto gc_next, auto raw_next, auto raw_sizes, auto iv_acc, auto blk_pools) {
  if (i >= n) {
    return al_list(loc_map, gc_next, raw_next, raw_sizes, al_reverse(iv_acc));
  } else {
    const auto vr = al_vec_ref(vregs, i);
    const auto vid = al_at_c<0>(vr);
    const auto rep = al_at_c<2>(vr);
    const auto rk = xa_air_ra_rep_kind(rep);
    const auto sph = al_get(spans, vid);
    const auto s = al_if(al_is_null(sph), [&]() { return int64_t{-1}; }, [&]() { return al_head(sph); });
    const auto e = al_if(al_is_null(sph), [&]() { return int64_t{-1}; }, [&]() { return al_tail(sph); });
    const auto cross_blk_p = al_has(cross_m, vid);
    const auto cross_sp_p = al_or(cross_blk_p, [&]() -> AlVal { return al_has(sp_cross_m, vid); });
    const auto cross_call_p = al_or(cross_blk_p, [&]() -> AlVal { return al_has(call_cross_m, vid); });
    const auto ab_rid = al_get(arena_m, vid);
    const auto fixed = al_get(fixed_m, vid);
    const auto iv = std::vector<AlVal>{
      vid,
      rep,
      s,
      e,
      cross_sp_p,
      cross_call_p,
      fixed,
      nullptr,
      ab_rid,
      cross_blk_p,
      nullptr,
      al_sym("span"),
    };
    const auto my_blk0 = al_get(def_blk, vid);
    const auto my_blk = al_if(al_is_null(my_blk0), [&]() { return int64_t{-1}; }, [&]() { return my_blk0; });
    const auto ph = al_get(blk_pools, my_blk);
    const auto lscr = al_if(al_is_null(ph), [&]() { return xa_air_ra_tgt_scratch(target); }, [&]() { return al_head(ph); });
    const auto lfp = al_if(al_is_null(ph), [&]() { return xa_air_ra_tgt_fp(target); }, [&]() { return al_tail(ph); });
    if (al_truthy(cross_blk_p) ||
      al_truthy(cross_sp_p) ||
      al_truthy(cross_call_p) ||
      (s < int64_t{0})) {
      if (al_truthy(allow_gc_p) && al_eq(rk, al_sym("val"))) {
        return xa_air_ra_fast_assign_safe(
          vregs,
          al_fx_add(i, int64_t{1}),
          n,
          target,
          cross_m,
          sp_cross_m,
          call_cross_m,
          arena_m,
          fixed_m,
          spans,
          def_blk,
          clob_map,
          allow_gc_p,
          al_put(loc_map, vid, al_list(al_sym("gc-slot"), gc_next)),
          al_fx_add(gc_next, int64_t{1}),
          raw_next,
          raw_sizes,
          al_cons(iv, iv_acc),
          blk_pools
        );
      } else {
        const auto sz = (al_eq(rk, al_sym("simd")) ? int64_t{16} : int64_t{8});
        return xa_air_ra_fast_assign_safe(
          vregs,
          al_fx_add(i, int64_t{1}),
          n,
          target,
          cross_m,
          sp_cross_m,
          call_cross_m,
          arena_m,
          fixed_m,
          spans,
          def_blk,
          clob_map,
          allow_gc_p,
          al_put(loc_map, vid, al_list(al_sym("raw-slot"), raw_next)),
          gc_next,
          al_fx_add(raw_next, int64_t{1}),
          al_put(raw_sizes, raw_next, sz),
          al_cons(iv, iv_acc),
          blk_pools
        );
      }
    } else if (al_eq(rk, al_sym("fp")) || al_eq(rk, al_sym("simd"))) {
      const auto pick = xa_air_ra_fast_pick_local(lfp, s, e, clob_map);
      if (!al_is_null(pick)) {
        return xa_air_ra_fast_assign_safe(
          vregs,
          al_fx_add(i, int64_t{1}),
          n,
          target,
          cross_m,
          sp_cross_m,
          call_cross_m,
          arena_m,
          fixed_m,
          spans,
          def_blk,
          clob_map,
          allow_gc_p,
          al_put(loc_map, vid, al_head(pick)),
          gc_next,
          raw_next,
          raw_sizes,
          al_cons(iv, iv_acc),
          al_put(blk_pools, my_blk, al_cons(lscr, al_tail(pick)))
        );
      } else {
        const auto sz = (al_eq(rk, al_sym("simd")) ? int64_t{16} : int64_t{8});
        return xa_air_ra_fast_assign_safe(
          vregs,
          al_fx_add(i, int64_t{1}),
          n,
          target,
          cross_m,
          sp_cross_m,
          call_cross_m,
          arena_m,
          fixed_m,
          spans,
          def_blk,
          clob_map,
          allow_gc_p,
          al_put(loc_map, vid, al_list(al_sym("raw-slot"), raw_next)),
          gc_next,
          al_fx_add(raw_next, int64_t{1}),
          al_put(raw_sizes, raw_next, sz),
          al_cons(iv, iv_acc),
          blk_pools
        );
      }
    } else {
      const auto pick = xa_air_ra_fast_pick_local(lscr, s, e, clob_map);
      if (!al_is_null(pick)) {
        return xa_air_ra_fast_assign_safe(
          vregs,
          al_fx_add(i, int64_t{1}),
          n,
          target,
          cross_m,
          sp_cross_m,
          call_cross_m,
          arena_m,
          fixed_m,
          spans,
          def_blk,
          clob_map,
          allow_gc_p,
          al_put(loc_map, vid, al_head(pick)),
          gc_next,
          raw_next,
          raw_sizes,
          al_cons(iv, iv_acc),
          al_put(blk_pools, my_blk, al_cons(al_tail(pick), lfp))
        );
      } else if (al_truthy(allow_gc_p) && al_eq(rk, al_sym("val"))) {
        return xa_air_ra_fast_assign_safe(
          vregs,
          al_fx_add(i, int64_t{1}),
          n,
          target,
          cross_m,
          sp_cross_m,
          call_cross_m,
          arena_m,
          fixed_m,
          spans,
          def_blk,
          clob_map,
          allow_gc_p,
          al_put(loc_map, vid, al_list(al_sym("gc-slot"), gc_next)),
          al_fx_add(gc_next, int64_t{1}),
          raw_next,
          raw_sizes,
          al_cons(iv, iv_acc),
          blk_pools
        );
      } else {
        return xa_air_ra_fast_assign_safe(
          vregs,
          al_fx_add(i, int64_t{1}),
          n,
          target,
          cross_m,
          sp_cross_m,
          call_cross_m,
          arena_m,
          fixed_m,
          spans,
          def_blk,
          clob_map,
          allow_gc_p,
          al_put(loc_map, vid, al_list(al_sym("raw-slot"), raw_next)),
          gc_next,
          al_fx_add(raw_next, int64_t{1}),
          al_put(raw_sizes, raw_next, int64_t{8}),
          al_cons(iv, iv_acc),
          blk_pools
        );
      }
    }
  }
}

/// Strict O(N) fallback/sandbox register allocator requiring no backward liveness iteration while preserving all GC/ABI invariants.
[[nodiscard]] AlVal xa_air_ra_allocate_fast_opts(auto mfn, auto target, auto need_moves_p) {
  const auto blks = al_at_c<3>(mfn);
  const auto vregs = al_at_c<2>(mfn);
  const auto order = xa_air_ra_lin_order(mfn);
  const auto acfg = xa_air_ra_compute_arena_cfg(blks, order);
  const auto id_map = al_head(acfg);
  const auto arena_in = al_tail(acfg);
  const auto scan = xa_air_ra_fast_scan_blks(
    blks,
    order,
    id_map,
    arena_in,
    int64_t{0},
    AlMap{},
    AlMap{},
    AlMap{},
    AlMap{},
    AlMap{},
    AlMap{},
    AlMap{},
    AlMap{},
    AlMap{},
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
    AlMap{}
  );
  const auto def_blk = al_nth(int64_t{0}, scan);
  const auto cross_m = al_nth(int64_t{1}, scan);
  const auto sp_cross_m = al_nth(int64_t{2}, scan);
  const auto call_cross_m = al_nth(int64_t{3}, scan);
  const auto arena_m = al_nth(int64_t{4}, scan);
  const auto fixed_m = al_nth(int64_t{5}, scan);
  const auto spans = al_nth(int64_t{6}, scan);
  const auto fr_list = al_nth(int64_t{7}, scan);
  const auto sp_list = al_nth(int64_t{8}, scan);
  const auto call_list = al_nth(int64_t{9}, scan);
  const auto clob_list = al_nth(int64_t{10}, scan);
  const auto ae_list = al_nth(int64_t{11}, scan);
  const auto fclob_list = al_nth(int64_t{12}, scan);
  const auto blk_spans = al_nth(int64_t{13}, scan);
  const auto clob_map = xa_air_ra_build_clob_map(target, sp_list, call_list, clob_list);
  const auto csps = xa_air_ra_csp_positions(order, blks, blk_spans, nullptr);
  const auto allow_gc_p = xa_air_ra_allow_gc_spill_p(mfn, true, sp_list);
  const auto ares = xa_air_ra_fast_assign_safe(
    vregs,
    int64_t{0},
    al_len(vregs),
    target,
    cross_m,
    sp_cross_m,
    call_cross_m,
    arena_m,
    fixed_m,
    spans,
    def_blk,
    clob_map,
    allow_gc_p,
    AlMap{},
    int64_t{0},
    int64_t{0},
    AlMap{},
    nullptr,
    AlMap{}
  );
  const auto ivs = al_nth(int64_t{4}, ares);
  const auto ivinfo = std::vector<AlVal>{
    al_sym("ra-ivinfo"),
    ivs,
    fr_list,
    sp_list,
    call_list,
    clob_list,
    ae_list,
    blk_spans,
    AlMap{},
    fclob_list,
    csps,
  };
  return xa_air_ra_finalize_frame_and_res_opts(
    al_sym("fast"),
    mfn,
    target,
    order,
    ivinfo,
    ivs,
    al_nth(int64_t{0}, ares),
    al_nth(int64_t{1}, ares),
    al_nth(int64_t{2}, ares),
    al_nth(int64_t{3}, ares),
    nullptr,
    need_moves_p
  );
}

/// Fast O(N) sandbox register allocator entry point with move-list generation enabled.
[[nodiscard]] AlVal xa_air_ra_allocate_fast(auto mfn, auto target) {
  return xa_air_ra_allocate_fast_opts(mfn, target, true);
}

/// Note: val in raw-slot is ONLY permitted when (not counted-p) (leaf/noalloc with zero safepoints & zero catch)
/// Raw values (raw-int/fp/simd) crossing EITHER safepoint OR call may NEVER use scratch or fp!
[[nodiscard]] AlVal xa_air_ra_chk_loc_allowed_p(auto rk, auto cross_sp, auto cross_call, auto counted_p, auto loc, auto target) {
  if (al_eq(rk, al_sym("val"))) {
    if (al_truthy(xa_air_ra_gc_slot_p(loc))) {
      return counted_p;
    } else if (al_truthy(xa_air_ra_raw_slot_p(loc))) {
      return (!al_truthy(counted_p));
    } else if (al_is_str(loc)) {
      const auto cls = xa_air_ra_tgt_reg_class(target, loc);
      if (al_eq(cls, al_sym("root"))) {
        return true;
      } else if (al_eq(cls, al_sym("scratch"))) {
        return ((!al_truthy(cross_sp)) && (!al_truthy(cross_call)));
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  } else if (al_eq(rk, al_sym("raw-int"))) {
    if (al_truthy(xa_air_ra_raw_slot_p(loc))) {
      return true;
    } else if (al_truthy(xa_air_ra_gc_slot_p(loc))) {
      return nullptr;
    } else if (al_is_str(loc)) {
      const auto cls = xa_air_ra_tgt_reg_class(target, loc);
      if (al_eq(cls, al_sym("rawsave"))) {
        return true;
      } else if (al_eq(cls, al_sym("root"))) {
        return (!al_truthy(counted_p));
      } else if (al_eq(cls, al_sym("scratch"))) {
        return ((!al_truthy(cross_sp)) && (!al_truthy(cross_call)));
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  } else if (al_eq(rk, al_sym("fp"))) {
    if (al_truthy(xa_air_ra_raw_slot_p(loc))) {
      return true;
    } else if (al_truthy(xa_air_ra_gc_slot_p(loc))) {
      return nullptr;
    } else if (al_is_str(loc)) {
      const auto cls = xa_air_ra_tgt_reg_class(target, loc);
      if (al_eq(cls, al_sym("fpsave"))) {
        return true;
      } else if (al_eq(cls, al_sym("fp"))) {
        return ((!al_truthy(cross_sp)) && (!al_truthy(cross_call)));
      } else {
        return nullptr;
      }
    } else {
      return nullptr;
    }
  } else if (al_eq(rk, al_sym("simd"))) {
    if (al_truthy(xa_air_ra_raw_slot_p(loc))) {
      return true;
    } else if (al_truthy(xa_air_ra_gc_slot_p(loc))) {
      return nullptr;
    } else if (al_is_str(loc)) {
      const auto cls = xa_air_ra_tgt_reg_class(target, loc);
      return (al_eq(cls, al_sym("fp")) && (!al_truthy(cross_sp)) && (!al_truthy(cross_call)));
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Builds a set map of physical register names listed in `saved-roots` (unwrapping `(slot . reg)` pairs when counted).
[[nodiscard]] AlVal xa_air_ra_chk_saved_roots_set(auto saved_roots, auto counted_p, auto m) {
  if (al_is_null(saved_roots)) {
    return m;
  } else {
    const auto it = al_head(saved_roots);
    const auto r = al_if((al_truthy(counted_p) && al_is_pair(it)), [&]() { return al_tail(it); }, [&]() { return it; });
    return xa_air_ra_chk_saved_roots_set(al_tail(saved_roots), counted_p, al_put(m, r, true));
  }
}

/// Verifies that every required callee-saved register (e.g. under `has-catch`) is present in the result's saved set.
[[nodiscard]] AlVal xa_air_ra_chk_all_present(auto regs, auto saved_m, auto label, auto errs) {
  if (al_is_null(regs)) {
    return errs;
  } else {
    const auto r = al_head(regs);
    if (!(al_has(saved_m, r))) {
      return xa_air_ra_chk_all_present(
        al_tail(regs),
        saved_m,
        label,
        al_cons(al_cat(label, al_cat(": missing saved reg ", r)), errs)
      );
    } else {
      return xa_air_ra_chk_all_present(al_tail(regs), saved_m, label, errs);
    }
  }
}

/// Verifies exact element-by-element agreement between the result's `loc-vec` and `loc-map`.
[[nodiscard]] AlVal xa_air_ra_chk_loc_vec(auto vregs, auto i, auto n, auto loc_vec, auto loc_map, auto errs) {
  if (i >= n) {
    return errs;
  } else {
    const auto vid = al_at_c<0>(al_vec_ref(vregs, i));
    const auto mloc = al_get(loc_map, vid);
    const auto vloc = al_vec_ref(loc_vec, i);
    if (al_equal(mloc, vloc)) {
      return xa_air_ra_chk_loc_vec(vregs, al_fx_add(i, int64_t{1}), n, loc_vec, loc_map, errs);
    } else {
      return xa_air_ra_chk_loc_vec(
        vregs,
        al_fx_add(i, int64_t{1}),
        n,
        loc_vec,
        loc_map,
        al_cons(al_cat("loc-vec mismatch at index ", al_str(i)), errs)
      );
    }
  }
}

/// Audits every interval for completeness, R1/R2 legality, must-spill, R4 callee-save/GC-slot bounds, clobbers, and overlap buckets.
[[nodiscard]] AlVal xa_air_ra_chk_ivs_loop(auto ivs, auto loc_map, auto target, auto counted_p, auto k_roots, auto n_gc_slots, auto saved_root_m, auto saved_raw_m, auto saved_fp_m, auto clob_map, auto buckets, auto raw_sizes, auto errs) {
  if (al_is_null(ivs)) {
    return al_list(buckets, raw_sizes, errs);
  } else {
    const auto iv = al_head(ivs);
    const auto vid = al_at_c<0>(iv);
    const auto rk = xa_air_ra_rep_kind(al_at_c<1>(iv));
    const auto s = al_at_c<2>(iv);
    const auto e = al_at_c<3>(iv);
    const auto cross_sp = al_at_c<4>(iv);
    const auto cross_call = al_at_c<5>(iv);
    const auto must_spill = al_at_c<9>(iv);
    const auto loc = al_get(loc_map, vid);
    if (al_is_null(loc)) {
      return xa_air_ra_chk_ivs_loop(
        al_tail(ivs),
        loc_map,
        target,
        counted_p,
        k_roots,
        n_gc_slots,
        saved_root_m,
        saved_raw_m,
        saved_fp_m,
        clob_map,
        buckets,
        raw_sizes,
        al_cons(al_cat("missing allocation for vreg ", al_str(vid)), errs)
      );
    } else {
      const auto errs1 = [&]() -> AlVal {
        if (al_is_str(loc) &&
          (al_truthy(xa_air_ra_tgt_is_pinned_p(target, loc)) ||
            al_truthy(xa_air_ra_tgt_is_reserved_p(target, loc)))) {
          return al_cons(al_cat("pinned/reserved reg assigned to vreg ", al_cat(al_str(vid), al_cat(": ", loc))), errs);
        } else {
          return errs;
        }
      }();
      const auto errs2 = al_if((!(al_truthy(xa_air_ra_chk_loc_allowed_p(rk, cross_sp, cross_call, counted_p, loc, target)))), [&]() { return al_cons(al_cat("R1/R2 violation on vreg ", al_cat(al_str(vid), al_cat(" loc=", al_format_sexp(loc)))), errs1); }, [&]() { return errs1; });
      const auto errs3 = al_if((al_truthy(must_spill) && (!al_truthy(xa_air_ra_any_slot_p(loc)))), [&]() { return al_cons(al_cat("catch handler live-in not spilled for vreg ", al_str(vid)), errs2); }, [&]() { return errs2; });
      const auto errs4 = [&]() -> AlVal {
        if (al_is_str(loc)) {
          if (al_truthy(xa_air_ra_tgt_is_root_p(target, loc)) && (!(al_has(saved_root_m, loc)))) {
            return al_cons(al_cat("R4 violation: used root reg not in saved-roots: ", loc), errs3);
          } else if (al_truthy(xa_air_ra_tgt_is_rawsave_p(target, loc)) && (!(al_has(saved_raw_m, loc)))) {
            return al_cons(al_cat("used rawsave reg not in saved-rawsave: ", loc), errs3);
          } else if (al_truthy(xa_air_ra_tgt_is_fpsave_p(target, loc)) && (!(al_has(saved_fp_m, loc)))) {
            return al_cons(al_cat("used fpsave reg not in saved-fpsave: ", loc), errs3);
          } else {
            return errs3;
          }
        } else {
          return errs3;
        }
      }();
      const auto errs5 = [&]() -> AlVal {
        if (al_truthy(xa_air_ra_gc_slot_p(loc)) &&
          ((!al_truthy(counted_p)) ||
            (al_nth(int64_t{1}, loc) < k_roots) ||
            (al_nth(int64_t{1}, loc) >= n_gc_slots))) {
          return al_cons(al_cat("R4 violation: gc-slot out of range or collides with saved-roots: ", al_format_sexp(loc)), errs4);
        } else {
          return errs4;
        }
      }();
      const auto errs6 = [&]() -> AlVal {
        if (al_is_str(loc) &&
          (s >= int64_t{0}) &&
          al_truthy(xa_air_ra_iv_clobbered_p(loc, iv, clob_map))) {
          return al_cons(al_cat("clobber violation on vreg ", al_cat(al_str(vid), al_cat(" reg=", loc))), errs5);
        } else {
          return errs5;
        }
      }();
      const auto raw_sizes1 = [&]() -> AlVal {
        if (al_truthy(xa_air_ra_raw_slot_p(loc))) {
          const auto slot = al_nth(int64_t{1}, loc);
          const auto sz = (al_eq(rk, al_sym("simd")) ? int64_t{16} : int64_t{8});
          const auto prev_sz0 = al_get(raw_sizes, slot);
          const auto prev_sz = al_if(al_is_null(prev_sz0), [&]() { return int64_t{0}; }, [&]() { return prev_sz0; });
          if (sz > prev_sz) {
            return al_put(raw_sizes, slot, sz);
          } else {
            return raw_sizes;
          }
        } else {
          return raw_sizes;
        }
      }();
      const auto buckets1 = [&]() -> AlVal {
        if ((s >= int64_t{0}) && (!al_is_str(loc))) {
          const auto cur = al_get(buckets, loc);
          return al_put(buckets, loc, al_cons(iv, cur));
        } else {
          return buckets;
        }
      }();
      return xa_air_ra_chk_ivs_loop(
        al_tail(ivs),
        loc_map,
        target,
        counted_p,
        k_roots,
        n_gc_slots,
        saved_root_m,
        saved_raw_m,
        saved_fp_m,
        clob_map,
        buckets1,
        raw_sizes1,
        errs6
      );
    }
  }
}

/// Filters `act` down to intervals still unexpired at `s` (`end >= s`, order unimportant for set-wise checks).
// local
[[nodiscard]] AlVal xa_air_ra_chk_act_live(auto act, int64_t s, auto acc) {
  if (al_is_null(act)) {
    return acc;
  } else if (al_at_c<3>(al_head(act)) >= s) {
    return xa_air_ra_chk_act_live(al_tail(act), s, al_cons(al_head(act), acc));
  } else {
    return xa_air_ra_chk_act_live(al_tail(act), s, acc);
  }
}

/// Checks `cur` (ranges `crs`) against every unexpired interval in `act` for exact range overlap on `loc`.
// local
[[nodiscard]] AlVal xa_air_ra_chk_act_errs(auto act, auto cur, auto crs, auto loc, auto adj_m, auto ccm, auto errs) {
  if (al_is_null(act)) {
    return errs;
  } else {
    const auto p = al_head(act);
    const auto ov = al_and(
      xa_air_ra_ranges_meet_p(xa_air_ra_iv_ranges(p), crs),
      [&]() -> AlVal {
        return ((!((al_at_c<2>(cur) == al_at_c<3>(p)) &&
            al_has(adj_m, al_cons(al_at_c<0>(cur), al_at_c<0>(p))))) &&
          (!((!al_is_null(ccm)) &&
            (xa_air_ra_chk_cls(al_at_c<0>(cur), ccm) == xa_air_ra_chk_cls(al_at_c<0>(p), ccm)))));
      }
    );
    return xa_air_ra_chk_act_errs(
      al_tail(act),
      cur,
      crs,
      loc,
      adj_m,
      ccm,
      al_if(al_truthy(ov), [&]() { return al_cons(al_cat("overlap at loc ", al_cat(al_format_sexp(loc), al_cat(" between vregs ", al_cat(al_str(al_at_c<0>(p)), al_cat(" and ", al_str(al_at_c<0>(cur))))))), errs); }, [&]() { return errs; })
    );
  }
}

/// Checks a location's start-sorted interval list for exact live-range overlaps (tolerating edge-copy touches and copy classes).
[[nodiscard]] AlVal xa_air_ra_chk_bucket_sorted(auto sorted_ivs, auto act, auto loc, auto adj_m, auto ccm, auto errs) {
  if (al_is_null(sorted_ivs)) {
    return errs;
  } else {
    const auto cur = al_head(sorted_ivs);
    const auto act1 = xa_air_ra_chk_act_live(act, al_at_c<2>(cur), nullptr);
    const auto errs1 = xa_air_ra_chk_act_errs(act1, cur, xa_air_ra_iv_ranges(cur), loc, adj_m, ccm, errs);
    return xa_air_ra_chk_bucket_sorted(
      al_tail(sorted_ivs),
      al_cons(cur, act1),
      loc,
      adj_m,
      ccm,
      errs1
    );
  }
}

/// Collects `(param . source)` pairs of every block's edge copies (self-copies skipped).
[[nodiscard]] AlVal xa_air_ra_chk_adj_pairs(auto pairs, auto m) {
  if (al_is_null(pairs)) {
    return m;
  } else if (al_head(al_head(pairs)) == al_tail(al_head(pairs))) {
    return xa_air_ra_chk_adj_pairs(al_tail(pairs), m);
  } else {
    return xa_air_ra_chk_adj_pairs(
      al_tail(pairs),
      al_put(m, al_cons(al_head(al_head(pairs)), al_tail(al_head(pairs))), true)
    );
  }
}

/// Builds the `(param . source)` edge-copy pair set over all blocks.
[[nodiscard]] AlVal xa_air_ra_chk_adj_blks(auto blks, auto i, auto n, auto m) {
  if (i >= n) {
    return m;
  } else {
    return xa_air_ra_chk_adj_blks(
      blks,
      al_fx_add(i, int64_t{1}),
      n,
      xa_air_ra_chk_adj_ecs(al_at_c<6>(al_vec_ref(blks, i)), m)
    );
  }
}

/// Adds one block's edge-copy lists to the pair set.
[[nodiscard]] AlVal xa_air_ra_chk_adj_ecs(auto ecs, auto m) {
  if (al_is_null(ecs)) {
    return m;
  } else {
    return xa_air_ra_chk_adj_ecs(
      al_tail(ecs),
      xa_air_ra_chk_adj_pairs(al_nth(int64_t{1}, al_head(ecs)), m)
    );
  }
}

/// Runs non-overlap verification across every physical register and stack slot bucket.
[[nodiscard]] AlVal xa_air_ra_chk_all_buckets(auto keys, auto buckets, auto adj_m, auto ccm, auto errs) {
  if (al_is_null(keys)) {
    return errs;
  } else {
    const auto loc = al_head(keys);
    const auto sorted = xa_air_ra_sort(al_get(buckets, loc), al_sym("iv-start"));
    return xa_air_ra_chk_all_buckets(
      al_tail(keys),
      buckets,
      adj_m,
      ccm,
      xa_air_ra_chk_bucket_sorted(sorted, nullptr, loc, adj_m, ccm, errs)
    );
  }
}

/// Verifies that counted-frame `saved-roots` occupy contiguous GC slot indices `0..k-1` in order.
[[nodiscard]] AlVal xa_air_ra_chk_saved_root_slots_order(auto saved_roots, auto idx, auto errs) {
  if (al_is_null(saved_roots)) {
    return errs;
  } else {
    const auto it = al_head(saved_roots);
    if (al_is_pair(it) && (al_head(it) == idx)) {
      return xa_air_ra_chk_saved_root_slots_order(
        al_tail(saved_roots),
        al_fx_add(idx, int64_t{1}),
        errs
      );
    } else {
      return xa_air_ra_chk_saved_root_slots_order(
        al_tail(saved_roots),
        al_fx_add(idx, int64_t{1}),
        al_cons(al_cat("R4 violation: saved-root slot mismatch at index ", al_str(idx)), errs)
      );
    }
  }
}

/// Verifies that every pre/post move emitted inside a live hardware condition-flag range is marked `mov-noflags`.
[[nodiscard]] AlVal xa_air_ra_chk_moves_flags(auto moves, auto flag_ranges, auto errs) {
  if (al_is_null(moves)) {
    return errs;
  } else {
    const auto mv = al_head(moves);
    const auto pos = al_nth(int64_t{0}, mv);
    const auto kind = al_nth(int64_t{2}, mv);
    const auto in_fl_flag = al_nth(int64_t{5}, mv);
    const auto flav = al_nth(int64_t{6}, mv);
    const auto is_pre = (al_eq(kind, al_sym("reload")) ||
      al_eq(kind, al_sym("fixup-in")) ||
      al_eq(kind, al_sym("tied-copy")));
    const auto need_noflags = al_if(al_truthy(is_pre), [&]() { return xa_air_ra_in_flag_pre_p(pos, flag_ranges); }, [&]() { return xa_air_ra_in_flag_post_p(pos, flag_ranges); });
    if (al_truthy(need_noflags) &&
      ((!al_truthy(in_fl_flag)) || (!(al_eq(flav, al_sym("mov-noflags")))))) {
      return xa_air_ra_chk_moves_flags(
        al_tail(moves),
        flag_ranges,
        al_cons(al_cat("flag-liveness violation at pos ", al_str(pos)), errs)
      );
    } else {
      return xa_air_ra_chk_moves_flags(al_tail(moves), flag_ranges, errs);
    }
  }
}

/// Reports any MIR instruction recorded as illegally clobbering hardware flags inside an open flag-live range.
[[nodiscard]] AlVal xa_air_ra_chk_flag_clobs(auto fclobs, auto errs) {
  if (al_is_null(fclobs)) {
    return errs;
  } else {
    return xa_air_ra_chk_flag_clobs(
      al_tail(fclobs),
      al_cons(al_cat("flag-clobbering MIR op inside flag-live range at pos ", al_str(al_head(fclobs))), errs)
    );
  }
}

/// Index moves by (list pos vid kind) for O(1) lookup of fixup-in / fixup-out / tied-copy
[[nodiscard]] AlVal xa_air_ra_chk_index_moves(auto moves, auto m) {
  if (al_is_null(moves)) {
    return m;
  } else {
    const auto mv = al_head(moves);
    const auto k = al_list(al_nth(int64_t{0}, mv), al_nth(int64_t{1}, mv), al_nth(int64_t{2}, mv));
    return xa_air_ra_chk_index_moves(al_tail(moves), al_put(m, k, mv));
  }
}

/// Verifies that every fixed-register use constraint is either directly satisfied or backed by a matching `fixup-in` move.
[[nodiscard]] AlVal xa_air_ra_chk_inst_uses_con(auto uses, auto ipos, auto loc_map, auto mv_map, auto errs) {
  if (al_is_null(uses)) {
    return errs;
  } else {
    const auto u = al_head(uses);
    const auto vid = al_at_c<1>(u);
    const auto con = al_at_c<2>(u);
    if (al_is_pair(con) && al_eq(al_head(con), al_sym("fixed"))) {
      const auto preg = al_nth(int64_t{1}, con);
      const auto loc = al_get(loc_map, vid);
      if (al_equal(loc, preg)) {
        return xa_air_ra_chk_inst_uses_con(al_tail(uses), ipos, loc_map, mv_map, errs);
      } else {
        const auto mv = al_get(mv_map, al_list(ipos, vid, al_sym("fixup-in")));
        if ((!al_is_null(mv)) &&
          al_equal(al_nth(int64_t{3}, mv), preg) &&
          al_equal(al_nth(int64_t{4}, mv), loc)) {
          return xa_air_ra_chk_inst_uses_con(al_tail(uses), ipos, loc_map, mv_map, errs);
        } else {
          return xa_air_ra_chk_inst_uses_con(
            al_tail(uses),
            ipos,
            loc_map,
            mv_map,
            al_cons(al_cat("fixed use constraint unlowered for vreg ", al_cat(al_str(vid), al_cat(" at pos ", al_str(ipos)))), errs)
          );
        }
      }
    } else {
      return xa_air_ra_chk_inst_uses_con(al_tail(uses), ipos, loc_map, mv_map, errs);
    }
  }
}

/// Verifies that every fixed or tied def constraint is either directly satisfied or backed by a matching `fixup-out`/`tied-copy` move.
[[nodiscard]] AlVal xa_air_ra_chk_inst_defs_con(auto defs, auto uses, auto ipos, auto loc_map, auto mv_map, auto errs) {
  if (al_is_null(defs)) {
    return errs;
  } else {
    const auto d = al_head(defs);
    const auto dvid = al_at_c<1>(d);
    const auto con = al_at_c<2>(d);
    const auto dpos = al_if(al_eq(con, al_sym("early")), [&]() { return ipos; }, [&]() { return al_fx_add(ipos, int64_t{1}); });
    const auto dloc = al_get(loc_map, dvid);
    if (al_is_pair(con) && al_eq(al_head(con), al_sym("fixed"))) {
      const auto preg = al_nth(int64_t{1}, con);
      if (al_equal(dloc, preg)) {
        return xa_air_ra_chk_inst_defs_con(al_tail(defs), uses, ipos, loc_map, mv_map, errs);
      } else {
        const auto mv = al_get(mv_map, al_list(dpos, dvid, al_sym("fixup-out")));
        if ((!al_is_null(mv)) &&
          al_equal(al_nth(int64_t{3}, mv), dloc) &&
          al_equal(al_nth(int64_t{4}, mv), preg)) {
          return xa_air_ra_chk_inst_defs_con(al_tail(defs), uses, ipos, loc_map, mv_map, errs);
        } else {
          return xa_air_ra_chk_inst_defs_con(
            al_tail(defs),
            uses,
            ipos,
            loc_map,
            mv_map,
            al_cons(al_cat("fixed def constraint unlowered for vreg ", al_cat(al_str(dvid), al_cat(" at pos ", al_str(dpos)))), errs)
          );
        }
      }
    } else if (al_is_pair(con) && al_eq(al_head(con), al_sym("tied")) && al_is_pair(al_tail(con))) {
      const auto uidx = al_nth(int64_t{1}, con);
      if (al_is_int(uidx) && (uidx >= int64_t{0}) && (uidx < xa_list_len(uses))) {
        const auto uvid = al_at_c<1>(al_nth(uidx, uses));
        const auto uloc = al_get(loc_map, uvid);
        if (al_equal(dloc, uloc)) {
          return xa_air_ra_chk_inst_defs_con(al_tail(defs), uses, ipos, loc_map, mv_map, errs);
        } else {
          const auto mv = al_get(mv_map, al_list(ipos, dvid, al_sym("tied-copy")));
          if ((!al_is_null(mv)) &&
            al_equal(al_nth(int64_t{3}, mv), dloc) &&
            al_equal(al_nth(int64_t{4}, mv), uloc)) {
            return xa_air_ra_chk_inst_defs_con(al_tail(defs), uses, ipos, loc_map, mv_map, errs);
          } else {
            return xa_air_ra_chk_inst_defs_con(
              al_tail(defs),
              uses,
              ipos,
              loc_map,
              mv_map,
              al_cons(al_cat("tied def constraint unlowered for vreg ", al_cat(al_str(dvid), al_cat(" at pos ", al_str(ipos)))), errs)
            );
          }
        }
      } else {
        return xa_air_ra_chk_inst_defs_con(al_tail(defs), uses, ipos, loc_map, mv_map, errs);
      }
    } else {
      return xa_air_ra_chk_inst_defs_con(al_tail(defs), uses, ipos, loc_map, mv_map, errs);
    }
  }
}

/// Audits operand constraint satisfaction across every instruction in one basic block.
[[nodiscard]] AlVal xa_air_ra_chk_constraints_insts(auto minsts, auto i, auto n, auto bstart, auto loc_map, auto mv_map, auto errs) {
  if (i >= n) {
    return errs;
  } else {
    const auto ipos = al_fx_add(bstart, al_fx_mul(int64_t{2}, al_fx_add(i, int64_t{1})));
    const auto mi = al_vec_ref(minsts, i);
    const auto uses = al_at_c<1>(mi);
    const auto defs = al_at_c<2>(mi);
    [[maybe_unused]] const auto _x_th_1 = errs;
    [[maybe_unused]] const auto _x_th_2 = xa_air_ra_chk_inst_uses_con(uses, ipos, loc_map, mv_map, _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = xa_air_ra_chk_inst_defs_con(defs, uses, ipos, loc_map, mv_map, _x_th_2);
    return xa_air_ra_chk_constraints_insts(
      minsts,
      al_fx_add(i, int64_t{1}),
      n,
      bstart,
      loc_map,
      mv_map,
      _x_th_3
    );
  }
}

/// Audits operand constraint lowering across all blocks in RPO order.
[[nodiscard]] AlVal xa_air_ra_chk_constraints_blks(auto blks, auto ord, auto blk_spans, auto loc_map, auto mv_map, auto errs) {
  if (al_is_null(ord)) {
    return errs;
  } else {
    const auto bid = al_head(ord);
    const auto blk = al_vec_ref(blks, bid);
    const auto bh = al_get(blk_spans, bid);
    const auto bstart = al_if(al_is_null(bh), [&]() { return int64_t{0}; }, [&]() { return al_head(bh); });
    const auto minsts = al_at_c<4>(blk);
    return xa_air_ra_chk_constraints_blks(
      blks,
      al_tail(ord),
      blk_spans,
      loc_map,
      mv_map,
      xa_air_ra_chk_constraints_insts(
        minsts,
        int64_t{0},
        al_len(minsts),
        bstart,
        loc_map,
        mv_map,
        errs
      )
    );
  }
}

/// Looks up the scrub-plan entry corresponding to an `h.arena.exit` linear position.
[[nodiscard]] AlVal xa_air_ra_chk_ae_find(auto ae_pos, auto scrub_plan) {
  if (al_is_null(scrub_plan)) {
    return nullptr;
  } else if (al_nth(int64_t{0}, al_head(scrub_plan)) == ae_pos) {
    return al_head(scrub_plan);
  } else {
    return xa_air_ra_chk_ae_find(ae_pos, al_tail(scrub_plan));
  }
}

/// Reports any dead arena-born root location omitted from an `h.arena.exit` scrub list.
[[nodiscard]] AlVal xa_air_ra_chk_ae_missing(auto expected, auto scrub_m, auto ae_pos, auto errs) {
  if (al_is_null(expected)) {
    return errs;
  } else {
    const auto loc = al_head(expected);
    if (!(al_has(scrub_m, loc))) {
      return xa_air_ra_chk_ae_missing(
        al_tail(expected),
        scrub_m,
        ae_pos,
        al_cons(al_cat("arena-exit scrub missing loc ", al_cat(al_format_sexp(loc), al_cat(" at pos ", al_str(ae_pos)))), errs)
      );
    } else {
      return xa_air_ra_chk_ae_missing(al_tail(expected), scrub_m, ae_pos, errs);
    }
  }
}

/// Reports any `h.arena.exit` scrub entry that would erroneously overwrite a value still live across the exit.
[[nodiscard]] AlVal xa_air_ra_chk_ae_live(auto scrub_locs, auto live_locs, auto ae_pos, auto errs) {
  if (al_is_null(scrub_locs)) {
    return errs;
  } else {
    const auto loc = al_head(scrub_locs);
    if (al_has(live_locs, loc)) {
      return xa_air_ra_chk_ae_live(
        al_tail(scrub_locs),
        live_locs,
        ae_pos,
        al_cons(al_cat("arena-exit scrub overwrites live loc ", al_cat(al_format_sexp(loc), al_cat(" at pos ", al_str(ae_pos)))), errs)
      );
    } else {
      return xa_air_ra_chk_ae_live(al_tail(scrub_locs), live_locs, ae_pos, errs);
    }
  }
}

/// Verifies each `h.catch.enter` handler edge from `bid` agrees with the handler block's entry arena stack.
[[nodiscard]] AlVal xa_air_ra_chk_arena_h_edges(auto h_edges, auto bid, auto nblks, auto arena_in, auto errs) {
  if (al_is_null(h_edges)) {
    return errs;
  } else {
    const auto he = al_head(h_edges);
    const auto hid = al_nth(int64_t{0}, he);
    const auto h_stk = al_nth(int64_t{1}, he);
    if ((hid >= int64_t{0}) &&
      (hid < nblks) &&
      ((!(al_has(arena_in, hid))) || (!(al_equal(al_get(arena_in, hid), h_stk))))) {
      return xa_air_ra_chk_arena_h_edges(
        al_tail(h_edges),
        bid,
        nblks,
        arena_in,
        al_cons(al_cat("arena-cfg handler stack mismatch from block ", al_cat(al_str(bid), al_cat(" to ", al_str(hid)))), errs)
      );
    } else {
      return xa_air_ra_chk_arena_h_edges(al_tail(h_edges), bid, nblks, arena_in, errs);
    }
  }
}

/// Verifies every normal successor edge from `bid` (xa-air-ra-mblk-norm-succs) agrees with `out-stk` on its target's
/// entry arena stack, a jump into a handler included; abnormal catch edges are left to xa-air-ra-chk-arena-h-edges.
[[nodiscard]] AlVal xa_air_ra_chk_arena_succ_edges(auto succs, auto bid, auto out_stk, auto nblks, auto arena_in, auto errs) {
  if (al_is_null(succs)) {
    return errs;
  } else {
    const auto s = al_head(succs);
    if ((s >= int64_t{0}) &&
      (s < nblks) &&
      ((!(al_has(arena_in, s))) || (!(al_equal(al_get(arena_in, s), out_stk))))) {
      return xa_air_ra_chk_arena_succ_edges(
        al_tail(succs),
        bid,
        out_stk,
        nblks,
        arena_in,
        al_cons(al_cat("arena-cfg edge stack mismatch from block ", al_cat(al_str(bid), al_cat(" to ", al_str(s)))), errs)
      );
    } else {
      return xa_air_ra_chk_arena_succ_edges(al_tail(succs), bid, out_stk, nblks, arena_in, errs);
    }
  }
}

/// Walks reachable blocks in `ord` to confirm every normal and `h.catch.enter` edge agrees on arena-region stacks.
[[nodiscard]] AlVal xa_air_ra_chk_arena_cfg_blks(auto ord, auto blks, auto nblks, auto id_map, auto arena_in, auto cstk_in, auto errs) {
  if (al_is_null(ord)) {
    return errs;
  } else {
    const auto bid = al_head(ord);
    if (!(al_has(arena_in, bid))) {
      return xa_air_ra_chk_arena_cfg_blks(al_tail(ord), blks, nblks, id_map, arena_in, cstk_in, errs);
    } else {
      const auto blk = al_vec_ref(blks, bid);
      const auto minsts = xa_air_ra_mblk_minsts(blk);
      const auto step = xa_air_ra_arena_blk_step(
        minsts,
        int64_t{0},
        al_len(minsts),
        bid,
        id_map,
        al_get(arena_in, bid),
        al_get(cstk_in, bid),
        xa_air_ra_mblk_catch_enters(blk),
        nullptr
      );
      [[maybe_unused]] const auto _x_th_1 = errs;
      [[maybe_unused]] const auto _x_th_2 = xa_air_ra_chk_arena_h_edges(al_at_c<2>(step), bid, nblks, arena_in, _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_air_ra_chk_arena_succ_edges(
        xa_air_ra_mblk_norm_succs(blk),
        bid,
        al_at_c<0>(step),
        nblks,
        arena_in,
        _x_th_2
      );
      return xa_air_ra_chk_arena_cfg_blks(
        al_tail(ord),
        blks,
        nblks,
        id_map,
        arena_in,
        cstk_in,
        _x_th_3
      );
    }
  }
}

/// Independent region-based scrub verification
/// Recomputes expected arena-exit scrub sets from the checker's precise live locations (`ae-m`: ae-pos -> locations of
/// val vregs live across it) and checks every exit for missing scrubs and live-value clobbers.
[[nodiscard]] AlVal xa_air_ra_chk_arena_exits(auto ae_list, auto scrub_plan, auto ivs, auto loc_map, auto target, auto ae_m, auto errs) {
  if (al_is_null(ae_list)) {
    return errs;
  } else {
    const auto ae = al_head(ae_list);
    const auto ae_pos = al_nth(int64_t{0}, ae);
    const auto res_vids = al_nth(int64_t{1}, ae);
    const auto closing_rid = al_nth(int64_t{2}, ae);
    const auto lm0 = al_get(ae_m, ae_pos);
    const auto live_locs = al_if(al_is_null(lm0), [&]() { return AlMap{}; }, [&]() { return lm0; });
    const auto expected = xa_air_ra_scrub_locs_for_ae(
      ivs,
      closing_rid,
      res_vids,
      live_locs,
      loc_map,
      target,
      AlMap{},
      nullptr
    );
    const auto entry = xa_air_ra_chk_ae_find(ae_pos, scrub_plan);
    if (al_is_null(entry)) {
      return xa_air_ra_chk_arena_exits(
        al_tail(ae_list),
        scrub_plan,
        ivs,
        loc_map,
        target,
        ae_m,
        al_cons(al_cat("missing scrub-plan entry for arena-exit at pos ", al_str(ae_pos)), errs)
      );
    } else {
      const auto slocs = al_nth(int64_t{1}, entry);
      const auto sm = xa_air_ra_wl_set_loop(slocs, AlMap{});
      [[maybe_unused]] const auto _x_th_1 = errs;
      [[maybe_unused]] const auto _x_th_2 = xa_air_ra_chk_ae_missing(expected, sm, ae_pos, _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = xa_air_ra_chk_ae_live(slocs, live_locs, ae_pos, _x_th_2);
      return xa_air_ra_chk_arena_exits(
        al_tail(ae_list),
        scrub_plan,
        ivs,
        loc_map,
        target,
        ae_m,
        _x_th_3
      );
    }
  }
}

/// Verifies that a sequentialized parallel-copy move list contains zero illegal memory-to-memory moves.
[[nodiscard]] AlVal xa_air_ra_chk_parcopy_movs(auto movs, auto errs) {
  if (al_is_null(movs)) {
    return errs;
  } else {
    const auto m = al_head(movs);
    if (al_is_pair(m) &&
      al_eq(al_head(m), al_sym("mov")) &&
      al_truthy(xa_air_ra_parcopy_slot_p(al_nth(int64_t{1}, m))) &&
      al_truthy(xa_air_ra_parcopy_slot_p(al_nth(int64_t{2}, m)))) {
      return xa_air_ra_chk_parcopy_movs(
        al_tail(movs),
        al_cons("parcopy emitted illegal mem-to-mem mov", errs)
      );
    } else {
      return xa_air_ra_chk_parcopy_movs(al_tail(movs), errs);
    }
  }
}

/// Audits all resolved edge parallel copies for resolver errors and forbidden memory-to-memory moves.
[[nodiscard]] AlVal xa_air_ra_chk_parcopies(auto pcs, auto errs) {
  if (al_is_null(pcs)) {
    return errs;
  } else {
    const auto movs = al_nth(int64_t{2}, al_head(pcs));
    if (al_is_pair(movs) && al_eq(al_head(movs), al_sym("err"))) {
      return xa_air_ra_chk_parcopies(
        al_tail(pcs),
        al_cons(al_cat("parcopy error: ", al_nth(int64_t{1}, movs)), errs)
      );
    } else {
      return xa_air_ra_chk_parcopies(al_tail(pcs), xa_air_ra_chk_parcopy_movs(movs, errs));
    }
  }
}

/// Tallies 16-byte SIMD vs 8-byte scalar raw slots observed by the checker to independently validate `raw-bytes`.
[[nodiscard]] XaAirRaIntPair xa_air_ra_chk_sum_raw_sizes(XaAirRaIset keys, XaAirRaIntMap raw_sizes, int64_t n16, int64_t n8) {
  if (al_is_null(keys)) {
    return al_cons(n16, n8);
  } else {
    const auto sz = al_get(raw_sizes, al_head(keys));
    if (sz > int64_t{8}) {
      return xa_air_ra_chk_sum_raw_sizes(al_tail(keys), raw_sizes, al_fx_add(n16, int64_t{1}), n8);
    } else {
      return xa_air_ra_chk_sum_raw_sizes(al_tail(keys), raw_sizes, n16, al_fx_add(n8, int64_t{1}));
    }
  }
}

/// True when save-plan entries `ents` hold a `(loc save-loc rk)` pair saving register `loc` with kind `rk`.
[[nodiscard]] AlVal xa_air_ra_chk_plan_has_p(auto ents, auto loc, auto rk) {
  if (al_is_null(ents)) {
    return nullptr;
  } else if (al_equal(al_nth(int64_t{0}, al_head(ents)), loc) &&
    al_eq(al_nth(int64_t{2}, al_head(ents)), rk)) {
    return true;
  } else {
    return xa_air_ra_chk_plan_has_p(al_tail(ents), loc, rk);
  }
}

/// Checks the vregs live across one checker-visited instruction (independent of the interval builder): across a call
/// or safepoint they need a location legal there (R1/R2 rules with both crossing flags set); across a cold safepoint a
/// caller-saved register must be saved by the plan (never a SIMD value); and no clobbered register may hold them.
[[nodiscard]] AlVal xa_air_ra_chk_precise_vids(auto vids, auto defs, auto sp_p, auto call_p, auto csp_p, auto clobs, auto ents, auto loc_map, auto vrep_m, auto target, auto counted_p, auto ipos, auto errs) {
  if (al_is_null(vids)) {
    return errs;
  } else {
    const auto vid = al_head(vids);
    const auto loc = al_get(loc_map, vid);
    const auto rk = xa_air_ra_rep_kind(al_get(vrep_m, vid));
    const auto csave_p = al_and(
      csp_p,
      [&]() -> AlVal {
        return al_and(
          al_is_str(loc),
          [&]() -> AlVal {
            return al_or(
              xa_air_ra_tgt_is_scratch_p(target, loc),
              [&]() -> AlVal {
                return xa_air_ra_tgt_is_fp_p(target, loc);
              }
            );
          }
        );
      }
    );
    const auto errs1 = [&]() -> AlVal {
      if (al_is_null(loc) || al_has(defs, vid)) {
        return errs;
      } else if ((al_truthy(sp_p) || al_truthy(call_p) || (al_truthy(csp_p) && (!al_truthy(csave_p)))) &&
        (!(al_truthy(xa_air_ra_chk_loc_allowed_p(
          rk,
          al_or(sp_p, [&]() -> AlVal { return csp_p; }),
          call_p,
          counted_p,
          loc,
          target
        ))))) {
        return al_cons(al_cat("live-across violation on vreg ", al_cat(al_str(vid), al_cat(" loc=", al_cat(al_format_sexp(loc), al_cat(" at pos ", al_str(ipos)))))), errs);
      } else if (al_is_str(loc) && al_truthy(xa_air_ra_in_list_p(loc, clobs))) {
        return al_cons(al_cat("live-across clobber of vreg ", al_cat(al_str(vid), al_cat(" reg=", al_cat(loc, al_cat(" at pos ", al_str(ipos)))))), errs);
      } else if (al_truthy(csave_p) &&
        (al_eq(rk, al_sym("simd")) || (!(al_truthy(xa_air_ra_chk_plan_has_p(ents, loc, rk)))))) {
        return al_cons(al_cat("cold-safepoint save missing for vreg ", al_cat(al_str(vid), al_cat(" reg=", al_cat(loc, al_cat(" at pos ", al_str(ipos)))))), errs);
      } else {
        return errs;
      }
    }();
    return xa_air_ra_chk_precise_vids(
      al_tail(vids),
      defs,
      sp_p,
      call_p,
      csp_p,
      clobs,
      ents,
      loc_map,
      vrep_m,
      target,
      counted_p,
      ipos,
      errs1
    );
  }
}

/// Removes the vregs of `opnds` from the live set map.
[[nodiscard]] AlVal xa_air_ra_chk_live_kill(auto opnds, auto live) {
  if (al_is_null(opnds)) {
    return live;
  } else {
    return xa_air_ra_chk_live_kill(al_tail(opnds), al_del(live, al_at_c<1>(al_head(opnds))));
  }
}

/// Adds the vregs of `opnds` to the live set map.
[[nodiscard]] AlVal xa_air_ra_chk_live_gen(auto opnds, auto live) {
  if (al_is_null(opnds)) {
    return live;
  } else {
    return xa_air_ra_chk_live_gen(al_tail(opnds), al_put(live, al_at_c<1>(al_head(opnds)), true));
  }
}

/// Checker definition counts: adds one definition to the count of every operand vreg in `opnds`.
[[nodiscard]] AlVal xa_air_ra_chk_cc_count_opnds(auto opnds, auto m) {
  if (al_is_null(opnds)) {
    return m;
  } else {
    const auto v = al_at_c<1>(al_head(opnds));
    const auto c = al_get(m, v);
    return xa_air_ra_chk_cc_count_opnds(
      al_tail(opnds),
      al_put(m, v, al_if(al_is_null(c), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(c, int64_t{1}); }))
    );
  }
}

/// Adds one definition to the count of every vreg in `vids` (block parameters).
[[nodiscard]] AlVal xa_air_ra_chk_cc_count_vids(auto vids, auto m) {
  if (al_is_null(vids)) {
    return m;
  } else {
    const auto c = al_get(m, al_head(vids));
    return xa_air_ra_chk_cc_count_vids(
      al_tail(vids),
      al_put(m, al_head(vids), al_if(al_is_null(c), [&]() { return int64_t{1}; }, [&]() { return al_fx_add(c, int64_t{1}); }))
    );
  }
}

/// Definition counts of minsts[i..n).
[[nodiscard]] AlVal xa_air_ra_chk_cc_count_insts(auto minsts, auto i, auto n, auto m) {
  if (i >= n) {
    return m;
  } else {
    return xa_air_ra_chk_cc_count_insts(
      minsts,
      al_fx_add(i, int64_t{1}),
      n,
      xa_air_ra_chk_cc_count_opnds(al_at_c<2>(al_vec_ref(minsts, i)), m)
    );
  }
}

/// Checker copy classes, computed independently of the allocator: definition counts over the blocks of the linear
/// order `ord` (the blocks the allocator numbers).
[[nodiscard]] AlVal xa_air_ra_chk_cc_count(auto ord, auto blks, auto m) {
  if (al_is_null(ord)) {
    return m;
  } else {
    const auto blk = al_vec_ref(blks, al_head(ord));
    return xa_air_ra_chk_cc_count(
      al_tail(ord),
      blks,
      xa_air_ra_chk_cc_count_insts(
        al_at_c<4>(blk),
        int64_t{0},
        al_len(al_at_c<4>(blk)),
        xa_air_ra_chk_cc_count_vids(al_at_c<3>(blk), m)
      )
    );
  }
}

/// Direct sources `d -> u` of the pure copies (one def, one use, both vregs defined exactly once) in minsts[i..n).
[[nodiscard]] AlVal xa_air_ra_chk_cc_src_insts(auto minsts, auto i, auto n, auto cnt, auto m) {
  if (i >= n) {
    return m;
  } else {
    const auto mi = al_vec_ref(minsts, i);
    const auto defs = al_at_c<2>(mi);
    const auto uses = al_at_c<1>(mi);
    const auto d = al_if((al_is_pair(defs) && al_is_null(al_tail(defs))), [&]() { return al_at_c<1>(al_head(defs)); }, [&]() { return nullptr; });
    const auto u = al_if((al_is_pair(uses) && al_is_null(al_tail(uses))), [&]() { return al_at_c<1>(al_head(uses)); }, [&]() { return nullptr; });
    return xa_air_ra_chk_cc_src_insts(
      minsts,
      al_fx_add(i, int64_t{1}),
      n,
      cnt,
      [&]() -> AlVal {
        if ((!al_is_null(d)) &&
          (!al_is_null(u)) &&
          (!(d == u)) &&
          al_equal(al_get(cnt, d), int64_t{1}) &&
          al_equal(al_get(cnt, u), int64_t{1}) &&
          al_truthy(xa_air_ra_copy_op_p(al_at_c<0>(mi)))) {
          return al_put(m, d, u);
        } else {
          return m;
        }
      }()
    );
  }
}

/// Direct copy sources over the blocks of `ord`.
[[nodiscard]] AlVal xa_air_ra_chk_cc_src(auto ord, auto blks, auto cnt, auto m) {
  if (al_is_null(ord)) {
    return m;
  } else {
    const auto minsts = al_at_c<4>(al_vec_ref(blks, al_head(ord)));
    return xa_air_ra_chk_cc_src(
      al_tail(ord),
      blks,
      cnt,
      xa_air_ra_chk_cc_src_insts(minsts, int64_t{0}, al_len(minsts), cnt, m)
    );
  }
}

/// Follows copy sources from `v` to the class root (at most `k` hops; past that the copy `v0` is its own class).
[[nodiscard]] AlVal xa_air_ra_chk_cc_follow(auto v0, auto v, auto src, auto k) {
  const auto u = al_get(src, v);
  if (al_is_null(u)) {
    return v;
  } else if (k <= int64_t{0}) {
    return v0;
  } else {
    return xa_air_ra_chk_cc_follow(v0, u, src, al_fx_sub(k, int64_t{1}));
  }
}

/// Root map `vid -> root` for every copy in `ds`.
[[nodiscard]] AlVal xa_air_ra_chk_cc_roots_loop(auto ds, auto src, auto m) {
  if (al_is_null(ds)) {
    return m;
  } else {
    return xa_air_ra_chk_cc_roots_loop(
      al_tail(ds),
      src,
      al_put(m, al_head(ds), xa_air_ra_chk_cc_follow(al_head(ds), al_head(ds), src, int64_t{64}))
    );
  }
}

/// The checker's copy-class root map of `mfn` over its linear block order `ord`.
[[nodiscard]] AlVal xa_air_ra_chk_cc_roots(auto mfn, auto ord) {
  const auto blks = al_at_c<3>(mfn);
  const auto src = xa_air_ra_chk_cc_src(ord, blks, xa_air_ra_chk_cc_count(ord, blks, AlMap{}), AlMap{});
  return xa_air_ra_chk_cc_roots_loop(al_map_keys(src), src, AlMap{});
}

/// Copy class of `v` (its root, or itself).
[[nodiscard]] AlVal xa_air_ra_chk_cls(auto v, auto ccm) {
  const auto r = al_get(ccm, v);
  if (al_is_null(r)) {
    return v;
  } else {
    return r;
  }
}

/// A vreg among `ws` other than `v` that is live, not defined by the instruction and of another copy class, or nil.
[[nodiscard]] AlVal xa_air_ra_chk_occ_foe(auto ws, auto v, auto cls, auto live, auto dset, auto ccm) {
  if (al_is_null(ws)) {
    return nullptr;
  } else if ((!(al_head(ws) == v)) &&
    al_has(live, al_head(ws)) &&
    (!(al_has(dset, al_head(ws)))) &&
    (!(xa_air_ra_chk_cls(al_head(ws), ccm) == cls))) {
    return al_head(ws);
  } else {
    return xa_air_ra_chk_occ_foe(al_tail(ws), v, cls, live, dset, ccm);
  }
}

/// Number of live vregs among `ws`.
[[nodiscard]] AlVal xa_air_ra_chk_live_count(auto ws, auto live, auto k) {
  if (al_is_null(ws)) {
    return k;
  } else if (al_has(live, al_head(ws))) {
    return xa_air_ra_chk_live_count(al_tail(ws), live, al_fx_add(k, int64_t{1}));
  } else {
    return xa_air_ra_chk_live_count(al_tail(ws), live, k);
  }
}

/// Reports defs whose location holds another vreg (of another copy class) live after the instruction, or another def's
/// location.
[[nodiscard]] AlVal xa_air_ra_chk_def_interf(auto defs, auto dset, auto live, auto occ, auto loc_map, auto ccm, auto seen, auto ipos, auto errs) {
  if (al_is_null(defs)) {
    return errs;
  } else {
    const auto d = al_at_c<1>(al_head(defs));
    const auto loc = al_get(loc_map, d);
    const auto w = al_if(al_is_null(loc), [&]() { return nullptr; }, [&]() { return xa_air_ra_chk_occ_foe(al_get(occ, loc), d, xa_air_ra_chk_cls(d, ccm), live, dset, ccm); });
    const auto errs1 = [&]() -> AlVal {
      if (al_is_null(loc)) {
        return errs;
      } else if (al_has(seen, loc)) {
        return al_cons(al_cat("interference: two defs share ", al_cat(al_format_sexp(loc), al_cat(" at pos ", al_str(ipos)))), errs);
      } else if (!al_is_null(w)) {
        return al_cons(al_cat("interference: def of vreg ", al_cat(al_str(d), al_cat(" overwrites live vreg ", al_cat(al_str(w), al_cat(" in ", al_cat(al_format_sexp(loc), al_cat(" at pos ", al_str(ipos)))))))), errs);
      } else {
        return errs;
      }
    }();
    return xa_air_ra_chk_def_interf(
      al_tail(defs),
      dset,
      live,
      occ,
      loc_map,
      ccm,
      al_if(al_is_null(loc), [&]() { return seen; }, [&]() { return al_put(seen, loc, true); }),
      ipos,
      errs1
    );
  }
}

/// Reports an early-clobber def sharing the location of another vreg the same instruction reads.
[[nodiscard]] AlVal xa_air_ra_chk_early_uses(auto d, auto dloc, auto uses, auto loc_map, auto ipos, auto errs) {
  if (al_is_null(uses)) {
    return errs;
  } else if ((!(al_at_c<1>(al_head(uses)) == d)) &&
    al_equal(al_get(loc_map, al_at_c<1>(al_head(uses))), dloc)) {
    return xa_air_ra_chk_early_uses(
      d,
      dloc,
      al_tail(uses),
      loc_map,
      ipos,
      al_cons(al_cat("interference: early-clobber def of vreg ", al_cat(al_str(d), al_cat(" shares a use location at pos ", al_str(ipos)))), errs)
    );
  } else {
    return xa_air_ra_chk_early_uses(d, dloc, al_tail(uses), loc_map, ipos, errs);
  }
}

/// Applies xa-air-ra-chk-early-uses to every early-clobber def.
[[nodiscard]] AlVal xa_air_ra_chk_early_interf(auto defs, auto uses, auto loc_map, auto ipos, auto errs) {
  if (al_is_null(defs)) {
    return errs;
  } else {
    return xa_air_ra_chk_early_interf(
      al_tail(defs),
      uses,
      loc_map,
      ipos,
      [&]() -> AlVal {
        if (al_eq(al_at_c<2>(al_head(defs)), al_sym("early")) &&
          (!(al_is_null(al_get(loc_map, al_at_c<1>(al_head(defs))))))) {
          return xa_air_ra_chk_early_uses(
            al_at_c<1>(al_head(defs)),
            al_get(loc_map, al_at_c<1>(al_head(defs))),
            uses,
            loc_map,
            ipos,
            errs
          );
        } else {
          return errs;
        }
      }()
    );
  }
}

/// List `ws` without `v`.
[[nodiscard]] AlVal xa_air_ra_chk_list_drop(auto ws, auto v, auto acc) {
  if (al_is_null(ws)) {
    return acc;
  } else if (al_head(ws) == v) {
    return xa_air_ra_chk_list_drop(al_tail(ws), v, acc);
  } else {
    return xa_air_ra_chk_list_drop(al_tail(ws), v, al_cons(al_head(ws), acc));
  }
}

/// Removes defs from the location occupancy map (going backward a def ends its vreg's liveness).
[[nodiscard]] AlVal xa_air_ra_chk_occ_kill(auto defs, auto occ, auto loc_map) {
  if (al_is_null(defs)) {
    return occ;
  } else {
    const auto d = al_at_c<1>(al_head(defs));
    const auto loc = al_get(loc_map, d);
    const auto ws = al_if(al_is_null(loc), [&]() { return nullptr; }, [&]() { return al_get(occ, loc); });
    return xa_air_ra_chk_occ_kill(
      al_tail(defs),
      [&]() -> AlVal {
        if (al_is_null(ws)) {
          return occ;
        } else {
          const auto ws1 = xa_air_ra_chk_list_drop(ws, d, nullptr);
          if (al_is_null(ws1)) {
            return al_del(occ, loc);
          } else {
            return al_put(occ, loc, ws1);
          }
        }
      }(),
      loc_map
    );
  }
}

/// Adds the vregs of `vids` (now live) to the occupancy map, reporting a location already held by a live vreg of another
/// copy class; returns `(occ . errs)`.
[[nodiscard]] AlVal xa_air_ra_chk_occ_gen(auto vids, auto live, auto occ, auto loc_map, auto ccm, auto ipos, auto errs) {
  if (al_is_null(vids)) {
    return al_cons(occ, errs);
  } else {
    const auto v = al_head(vids);
    const auto loc = al_get(loc_map, v);
    if (al_is_null(loc)) {
      return xa_air_ra_chk_occ_gen(al_tail(vids), live, occ, loc_map, ccm, ipos, errs);
    } else {
      const auto ws = al_get(occ, loc);
      const auto w = xa_air_ra_chk_occ_foe(ws, v, xa_air_ra_chk_cls(v, ccm), live, AlMap{}, ccm);
      const auto occ1 = al_if(al_truthy(xa_air_ra_in_list_p(v, ws)), [&]() { return occ; }, [&]() { return al_put(occ, loc, al_cons(v, ws)); });
      return xa_air_ra_chk_occ_gen(
        al_tail(vids),
        live,
        occ1,
        loc_map,
        ccm,
        ipos,
        al_if(al_is_null(w), [&]() { return errs; }, [&]() { return al_cons(al_cat("interference: live vregs ", al_cat(al_str(w), al_cat(" and ", al_cat(al_str(v), al_cat(" share ", al_cat(al_format_sexp(loc), al_cat(" at pos ", al_str(ipos)))))))), errs); })
      );
    }
  }
}

/// Use-operand vreg IDs of `opnds`.
[[nodiscard]] AlVal xa_air_ra_chk_opnd_vids(auto opnds, auto acc) {
  if (al_is_null(opnds)) {
    return acc;
  } else {
    return xa_air_ra_chk_opnd_vids(al_tail(opnds), al_cons(al_at_c<1>(al_head(opnds)), acc));
  }
}

/// Reports block parameters sharing a location with each other or with another vreg live at the block start.
[[nodiscard]] AlVal xa_air_ra_chk_param_interf(auto params, auto live, auto occ, auto loc_map, auto ccm, auto seen, auto bstart, auto errs) {
  if (al_is_null(params)) {
    return errs;
  } else {
    const auto p = al_head(params);
    const auto loc = al_get(loc_map, p);
    const auto w = al_if(al_is_null(loc), [&]() { return nullptr; }, [&]() { return xa_air_ra_chk_occ_foe(al_get(occ, loc), p, int64_t{-1}, live, AlMap{}, ccm); });
    const auto errs1 = [&]() -> AlVal {
      if (al_is_null(loc)) {
        return errs;
      } else if (al_has(seen, loc)) {
        return al_cons(al_cat("interference: two block parameters share ", al_cat(al_format_sexp(loc), al_cat(" at pos ", al_str(bstart)))), errs);
      } else if (!al_is_null(w)) {
        return al_cons(al_cat("interference: block parameter ", al_cat(al_str(p), al_cat(" overwrites live vreg ", al_cat(al_str(w), al_cat(" in ", al_cat(al_format_sexp(loc), al_cat(" at pos ", al_str(bstart)))))))), errs);
      } else {
        return errs;
      }
    }();
    return xa_air_ra_chk_param_interf(
      al_tail(params),
      live,
      occ,
      loc_map,
      ccm,
      al_if(al_is_null(loc), [&]() { return seen; }, [&]() { return al_put(seen, loc, true); }),
      bstart,
      errs1
    );
  }
}

/// Reports locations holding two live vregs (pure copies of one value) across a call, safepoint, cold safepoint or
/// clobbering instruction, where save plans, scrubs and GC root updates assume one vreg per location.
[[nodiscard]] AlVal xa_air_ra_chk_coloc(auto vids, auto live, auto occ, auto loc_map, auto ipos, auto errs) {
  if (al_is_null(vids)) {
    return errs;
  } else {
    const auto loc = al_get(loc_map, al_head(vids));
    return xa_air_ra_chk_coloc(
      al_tail(vids),
      live,
      occ,
      loc_map,
      ipos,
      [&]() -> AlVal {
        if ((!al_is_null(loc)) &&
          (xa_air_ra_chk_live_count(al_get(occ, loc), live, int64_t{0}) > int64_t{1})) {
          return al_cons(al_cat("interference: co-located copies live across pos ", al_cat(al_str(ipos), al_cat(" in ", al_format_sexp(loc)))), errs);
        } else {
          return errs;
        }
      }()
    );
  }
}

/// Checks one cold safepoint's save entries `((reg save-loc rk) ...)`: each register saved once and holding exactly one
/// vreg live across the instruction (live after, not defined by it), of kind `rk`, so no save slot gets a stale value.
[[nodiscard]] AlVal xa_air_ra_chk_plan_ents(auto ents, auto dset, auto live, auto occ, auto vrep_m, auto seen, auto ipos, auto errs) {
  if (al_is_null(ents)) {
    return errs;
  } else {
    const auto reg = al_nth(int64_t{0}, al_head(ents));
    const auto rk = al_nth(int64_t{2}, al_head(ents));
    const auto ws = al_get(occ, reg);
    const auto w = al_if(al_is_pair(ws), [&]() { return al_head(ws); }, [&]() { return nullptr; });
    const auto bad = [&]() -> AlVal {
      if (al_has(seen, reg)) {
        return "register saved twice";
      } else if (al_is_null(w) || (!al_is_null(al_tail(ws))) || (!(al_has(live, w))) || al_has(dset, w)) {
        return "saved register holds no single live-across vreg";
      } else if (!(al_eq(xa_air_ra_rep_kind(al_get(vrep_m, w)), rk))) {
        return "save kind differs from the live vreg's";
      } else {
        return nullptr;
      }
    }();
    return xa_air_ra_chk_plan_ents(
      al_tail(ents),
      dset,
      live,
      occ,
      vrep_m,
      al_put(seen, reg, true),
      ipos,
      al_if(al_is_null(bad), [&]() { return errs; }, [&]() { return al_cons(al_cat("cold-safepoint plan: ", al_cat(bad, al_cat(" (", al_cat(al_str(reg), al_cat(") at pos ", al_str(ipos)))))), errs); })
    );
  }
}

/// Locations of the `val` vregs among `vids` that are not defined by the instruction (live across an arena exit).
[[nodiscard]] AlVal xa_air_ra_chk_ae_live_locs(auto vids, auto dset, auto loc_map, auto vrep_m, auto m) {
  if (al_is_null(vids)) {
    return m;
  } else {
    const auto v = al_head(vids);
    const auto loc = al_get(loc_map, v);
    return xa_air_ra_chk_ae_live_locs(
      al_tail(vids),
      dset,
      loc_map,
      vrep_m,
      [&]() -> AlVal {
        if ((!al_is_null(loc)) &&
          (!(al_has(dset, v))) &&
          al_eq(xa_air_ra_rep_kind(al_get(vrep_m, v)), al_sym("val"))) {
          return al_put(m, loc, true);
        } else {
          return m;
        }
      }()
    );
  }
}

/// Backward per-instruction liveness over one block from its live-out set, checking every vreg live across each
/// non-tail call, safepoint, cold safepoint or clobbering instruction (calls and default safepoints clobber every
/// caller-saved register; `plan-m` maps cold-safepoint positions to their save entries), precise interference, the
/// save entries, and recording `ae-pos -> live val locations` at arena exits (using `abn-ctx` for exact suffix
/// liveness when the block carries abnormal catch edges). Returns `(vec errs live occ ae-m)`.
[[nodiscard]] AlVal xa_air_ra_chk_precise_insts(auto minsts, auto i, auto blk_start, auto live, auto occ, auto loc_map, auto vrep_m, auto target, auto counted_p, auto all_caller, auto plan_m, auto ccm, auto ae_m, auto abn_ctx, auto errs) {
  if (i < int64_t{0}) {
    return std::vector<AlVal>{errs, live, occ, ae_m};
  } else {
    const auto mi = al_vec_ref(minsts, i);
    const auto ipos = al_fx_add(blk_start, al_fx_mul(int64_t{2}, al_fx_add(i, int64_t{1})));
    const auto fl = al_at_c<4>(mi);
    const auto tcall_p = al_if(((fl & int64_t{3}) == int64_t{0}), [&]() { return nullptr; }, [&]() { return xa_air_v_tailcall_op_p(al_at_c<0>(mi)); });
    const auto csp_p = (!((fl & int64_t{256}) == int64_t{0}));
    const auto sp_p = ((!al_truthy(tcall_p)) && (!al_truthy(csp_p)) && (!((fl & int64_t{1}) == int64_t{0})));
    const auto call_p = ((!al_truthy(tcall_p)) && (!al_truthy(csp_p)) && (!((fl & int64_t{2}) == int64_t{0})));
    const auto clobs0 = al_at_c<3>(mi);
    const auto clobs = al_if((al_truthy(call_p) || (al_truthy(sp_p) && al_is_null(clobs0))), [&]() { return all_caller; }, [&]() { return clobs0; });
    const auto defs = al_at_c<2>(mi);
    const auto uses = al_at_c<1>(mi);
    const auto dset = xa_air_ra_chk_live_gen(defs, AlMap{});
    const auto special_p = al_or(
      (!al_is_null(clobs)),
      [&]() -> AlVal {
        return al_or(
          sp_p,
          [&]() -> AlVal {
            return al_or(
              call_p,
              [&]() -> AlVal {
                return al_or(csp_p, [&]() -> AlVal { return (!((fl & int64_t{32}) == int64_t{0})); });
              }
            );
          }
        );
      }
    );
    const auto coloc_p = al_or(
      sp_p,
      [&]() -> AlVal {
        return al_or(csp_p, [&]() -> AlVal { return (!((fl & int64_t{32}) == int64_t{0})); });
      }
    );
    const auto errs1a = [&]() -> AlVal {
      if (!al_truthy(special_p)) {
        return errs;
      } else {
        return xa_air_ra_chk_precise_vids(
          al_map_keys(live),
          dset,
          sp_p,
          call_p,
          csp_p,
          clobs,
          al_if(al_truthy(csp_p), [&]() { return al_get(plan_m, ipos); }, [&]() { return nullptr; }),
          loc_map,
          vrep_m,
          target,
          counted_p,
          ipos,
          errs
        );
      }
    }();
    const auto errs1 = [&]() -> AlVal {
      if (!al_truthy(coloc_p)) {
        return errs1a;
      } else {
        return xa_air_ra_chk_coloc(
          al_map_keys(live),
          xa_air_ra_chk_live_kill(defs, live),
          occ,
          loc_map,
          ipos,
          errs1a
        );
      }
    }();
    const auto errs2 = [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = errs1;
      [[maybe_unused]] const auto _x_th_2 = xa_air_ra_chk_def_interf(defs, dset, live, occ, loc_map, ccm, AlMap{}, ipos, _x_th_1);
      return xa_air_ra_chk_early_interf(defs, uses, loc_map, ipos, _x_th_2);
    }();
    const auto errs3 = [&]() -> AlVal {
      if (al_truthy(csp_p)) {
        return xa_air_ra_chk_plan_ents(
          al_get(plan_m, ipos),
          dset,
          live,
          occ,
          vrep_m,
          AlMap{},
          ipos,
          errs2
        );
      } else {
        return errs2;
      }
    }();
    const auto ae_m1 = [&]() -> AlVal {
      if ((fl & int64_t{32}) == int64_t{0}) {
        return ae_m;
      } else {
        return al_put(ae_m, ipos, [&]() -> AlVal {
          if (!al_is_null(abn_ctx)) {
            return xa_air_ra_ae_exact_live_locs(
              al_nth(int64_t{0}, abn_ctx),
              al_nth(int64_t{1}, abn_ctx),
              i,
              al_nth(int64_t{2}, abn_ctx),
              al_nth(int64_t{3}, abn_ctx),
              loc_map,
              vrep_m
            );
          } else {
            return xa_air_ra_chk_ae_live_locs(al_map_keys(live), dset, loc_map, vrep_m, AlMap{});
          }
        }());
      }
    }();
    const auto live1 = xa_air_ra_chk_live_kill(defs, live);
    const auto live2 = xa_air_ra_chk_live_gen(uses, live1);
    const auto og = xa_air_ra_chk_occ_gen(
      xa_air_ra_chk_opnd_vids(uses, nullptr),
      live2,
      xa_air_ra_chk_occ_kill(defs, occ, loc_map),
      loc_map,
      ccm,
      ipos,
      errs3
    );
    return xa_air_ra_chk_precise_insts(
      minsts,
      al_fx_sub(i, int64_t{1}),
      blk_start,
      live2,
      al_head(og),
      loc_map,
      vrep_m,
      target,
      counted_p,
      all_caller,
      plan_m,
      ccm,
      ae_m1,
      abn_ctx,
      al_tail(og)
    );
  }
}

/// Independent hole-aware crossing and interference check over every block (live-in/live-out sets from the shared
/// liveness solver and `cstk-in` for exact post-arena-exit suffix liveness); returns `(errs . ae-m)`.
[[nodiscard]] AlVal xa_air_ra_chk_precise_blks(auto ord, auto blks, auto blk_spans, auto live_in, auto live_out, auto cstk_in, auto loc_map, auto vrep_m, auto target, auto counted_p, auto plan_m, auto ccm, auto ae_m, auto errs) {
  if (al_is_null(ord)) {
    return al_cons(errs, ae_m);
  } else {
    const auto bid = al_head(ord);
    const auto bs = al_get(blk_spans, bid);
    const auto blk = al_vec_ref(blks, bid);
    const auto minsts = al_at_c<4>(blk);
    const auto lo = al_if((bid < al_len(live_out)), [&]() { return al_vec_ref(live_out, bid); }, [&]() { return nullptr; });
    if (al_is_null(bs)) {
      return xa_air_ra_chk_precise_blks(
        al_tail(ord),
        blks,
        blk_spans,
        live_in,
        live_out,
        cstk_in,
        loc_map,
        vrep_m,
        target,
        counted_p,
        plan_m,
        ccm,
        ae_m,
        errs
      );
    } else {
      const auto live0 = xa_air_ra_wl_set_loop(lo, AlMap{});
      const auto og = xa_air_ra_chk_occ_gen(lo, live0, AlMap{}, loc_map, ccm, al_tail(bs), errs);
      const auto abn_ctx = al_if(al_truthy(xa_air_ra_mblk_has_norm_succs_p(blk)), [&]() { return al_list(blks, bid, live_in, cstk_in); }, [&]() { return nullptr; });
      const auto r = xa_air_ra_chk_precise_insts(
        minsts,
        al_fx_sub(al_len(minsts), int64_t{1}),
        al_head(bs),
        live0,
        al_head(og),
        loc_map,
        vrep_m,
        target,
        counted_p,
        xa_air_ra_tgt_all_caller(target),
        plan_m,
        ccm,
        ae_m,
        abn_ctx,
        al_tail(og)
      );
      const auto errs1 = xa_air_ra_chk_param_interf(
        al_at_c<3>(blk),
        al_at_c<1>(r),
        al_at_c<2>(r),
        loc_map,
        ccm,
        AlMap{},
        al_head(bs),
        al_at_c<0>(r)
      );
      return xa_air_ra_chk_precise_blks(
        al_tail(ord),
        blks,
        blk_spans,
        live_in,
        live_out,
        cstk_in,
        loc_map,
        vrep_m,
        target,
        counted_p,
        plan_m,
        ccm,
        al_at_c<3>(r),
        errs1
      );
    }
  }
}

/// Map each cold-safepoint instruction position in block `minsts` to `t` if GC-capable (bit 1 set) or `nil` if nogc.
[[nodiscard]] AlVal xa_air_ra_chk_csp_insts(auto minsts, auto i, auto n, auto blk_start, auto m) {
  if (i >= n) {
    return m;
  } else {
    const auto fl = al_at_c<4>(al_vec_ref(minsts, i));
    return xa_air_ra_chk_csp_insts(
      minsts,
      al_fx_add(i, int64_t{1}),
      n,
      blk_start,
      al_if(((fl & int64_t{256}) == int64_t{0}), [&]() { return m; }, [&]() { return al_put(m, al_fx_add(blk_start, al_fx_mul(int64_t{2}, al_fx_add(i, int64_t{1}))), (!((fl & int64_t{1}) == int64_t{0}))); })
    );
  }
}

/// Build `pos -> gc-capable-p` map over all cold-safepoint instructions of `mfn`.
[[nodiscard]] AlVal xa_air_ra_chk_csp_map(auto ord, auto blks, auto blk_spans, auto m) {
  if (al_is_null(ord)) {
    return m;
  } else {
    const auto bid = al_head(ord);
    const auto bs = al_get(blk_spans, bid);
    const auto minsts = al_at_c<4>(al_vec_ref(blks, bid));
    return xa_air_ra_chk_csp_map(
      al_tail(ord),
      blks,
      blk_spans,
      al_if(al_is_null(bs), [&]() { return m; }, [&]() { return xa_air_ra_chk_csp_insts(minsts, int64_t{0}, al_len(minsts), al_head(bs), m); })
    );
  }
}

/// True when a cold safepoint at a position of `ps` may GC (`csp-m`, see xa-air-ra-chk-csp-map): it needs a counted
/// frame even when the MIR summary (mfn slot 4) misses it; a nogc one (flag 256 alone) does not.
[[nodiscard]] AlVal xa_air_ra_chk_gc_csp_p(auto ps, auto csp_m) {
  if (al_is_null(ps)) {
    return nullptr;
  } else if (al_truthy(al_get(csp_m, al_head(ps)))) {
    return true;
  } else {
    return xa_air_ra_chk_gc_csp_p(al_tail(ps), csp_m);
  }
}

/// Save plan sanity: positions ascending, unique and cold safepoints (`csp-m`), every save slot a dedicated location
/// (a GC slot at or above `gc-floor` and below `n-gc-slots`, or a non-negative raw slot no vreg owns) never shared by
/// two saves of one position, every saved register caller-saved.
[[nodiscard]] AlVal xa_air_ra_chk_save_plan(auto plan, auto prev, auto csp_m, auto gc_floor, auto n_gc_slots, auto owned_m, auto target, auto errs) {
  if (al_is_null(plan)) {
    return errs;
  } else {
    const auto ent = al_head(plan);
    const auto pos = al_head(ent);
    const auto gc_cap_p = al_get(csp_m, pos);
    [[maybe_unused]] const auto _x_th_1 = [&]() -> AlVal {
      if (pos <= prev) {
        return al_cons(al_cat("save plan position out of order: ", al_str(pos)), errs);
      } else if (!(al_has(csp_m, pos))) {
        return al_cons(al_cat("save plan position is no cold safepoint: ", al_str(pos)), errs);
      } else {
        return errs;
      }
    }();
    [[maybe_unused]] const auto _x_th_2 = xa_air_ra_chk_save_slots(
      al_tail(ent),
      gc_floor,
      n_gc_slots,
      gc_cap_p,
      owned_m,
      target,
      AlMap{},
      pos,
      _x_th_1
    );
    return xa_air_ra_chk_save_plan(
      al_tail(plan),
      pos,
      csp_m,
      gc_floor,
      n_gc_slots,
      owned_m,
      target,
      _x_th_2
    );
  }
}

/// Checks one position's `(reg save-loc rk)` pairs (see xa-air-ra-chk-save-plan).
[[nodiscard]] AlVal xa_air_ra_chk_save_slots(auto pairs, auto gc_floor, auto n_gc_slots, auto gc_cap_p, auto owned_m, auto target, auto seen, auto pos, auto errs) {
  if (al_is_null(pairs)) {
    return errs;
  } else {
    const auto reg = al_nth(int64_t{0}, al_head(pairs));
    const auto sl = al_nth(int64_t{1}, al_head(pairs));
    const auto rk = al_nth(int64_t{2}, al_head(pairs));
    const auto bad = [&]() -> AlVal {
      if (!(al_is_str(reg) &&
        (al_truthy(xa_air_ra_tgt_is_scratch_p(target, reg)) ||
          al_truthy(xa_air_ra_tgt_is_fp_p(target, reg))))) {
        return "saved register not caller-saved";
      } else if (al_has(seen, sl)) {
        return "shared save slot";
      } else if (al_has(owned_m, sl)) {
        return "save slot owned by a vreg";
      } else if (al_eq(rk, al_sym("val")) && (al_truthy(gc_cap_p) || (n_gc_slots > int64_t{0}))) {
        if (al_truthy(xa_air_ra_gc_slot_p(sl)) &&
          (al_nth(int64_t{1}, sl) >= gc_floor) &&
          (al_nth(int64_t{1}, sl) < n_gc_slots)) {
          return nullptr;
        } else {
          return "val save outside the GC save area";
        }
      } else if (al_truthy(xa_air_ra_raw_slot_p(sl)) && (al_nth(int64_t{1}, sl) >= int64_t{0})) {
        return nullptr;
      } else {
        return "raw save not in a raw slot";
      }
    }();
    return xa_air_ra_chk_save_slots(
      al_tail(pairs),
      gc_floor,
      n_gc_slots,
      gc_cap_p,
      owned_m,
      target,
      al_put(seen, sl, true),
      pos,
      al_if(al_is_null(bad), [&]() { return errs; }, [&]() { return al_cons(al_cat(bad, al_cat(" at pos ", al_str(pos))), errs); })
    );
  }
}

/// Adds the raw save slots of a save plan (8 bytes each) to the checker's raw slot size map so the raw area must
/// cover them too.
[[nodiscard]] AlVal xa_air_ra_chk_plan_raw_sizes(auto plan, auto m) {
  if (al_is_null(plan)) {
    return m;
  } else {
    return xa_air_ra_chk_plan_raw_sizes(
      al_tail(plan),
      xa_air_ra_chk_pairs_raw_sizes(al_tail(al_head(plan)), m)
    );
  }
}

/// Adds one position's raw save slots to the raw slot size map (see xa-air-ra-chk-plan-raw-sizes).
[[nodiscard]] AlVal xa_air_ra_chk_pairs_raw_sizes(auto pairs, auto m) {
  if (al_is_null(pairs)) {
    return m;
  } else if (al_truthy(xa_air_ra_raw_slot_p(al_nth(int64_t{1}, al_head(pairs)))) &&
    (!(al_has(m, al_nth(int64_t{1}, al_nth(int64_t{1}, al_head(pairs))))))) {
    return xa_air_ra_chk_pairs_raw_sizes(
      al_tail(pairs),
      al_put(m, al_nth(int64_t{1}, al_nth(int64_t{1}, al_head(pairs))), int64_t{8})
    );
  } else {
    return xa_air_ra_chk_pairs_raw_sizes(al_tail(pairs), m);
  }
}

/// Collects every stack slot location assigned to a vreg.
[[nodiscard]] AlVal xa_air_ra_chk_owned_slots(auto vregs, auto i, auto n, auto loc_map, auto m) {
  if (i >= n) {
    return m;
  } else {
    const auto loc = al_get(loc_map, al_at_c<0>(al_vec_ref(vregs, i)));
    return xa_air_ra_chk_owned_slots(
      vregs,
      al_fx_add(i, int64_t{1}),
      n,
      loc_map,
      al_if(al_truthy(xa_air_ra_any_slot_p(loc)), [&]() { return al_put(m, loc, true); }, [&]() { return m; })
    );
  }
}

/// One past the highest GC slot index any vreg owns, and at least `floor` (the first free GC save slot index).
[[nodiscard]] AlVal xa_air_ra_chk_gc_floor(auto vregs, auto i, auto n, auto loc_map, auto floor) {
  if (i >= n) {
    return floor;
  } else {
    const auto loc = al_get(loc_map, al_at_c<0>(al_vec_ref(vregs, i)));
    return xa_air_ra_chk_gc_floor(
      vregs,
      al_fx_add(i, int64_t{1}),
      n,
      loc_map,
      al_if((al_truthy(xa_air_ra_gc_slot_p(loc)) && (al_nth(int64_t{1}, loc) >= floor)), [&]() { return al_fx_add(al_nth(int64_t{1}, loc), int64_t{1}); }, [&]() { return floor; })
    );
  }
}

/// Indexes a save plan by position.
[[nodiscard]] AlVal xa_air_ra_chk_plan_map(auto plan, auto m) {
  if (al_is_null(plan)) {
    return m;
  } else {
    return xa_air_ra_chk_plan_map(
      al_tail(plan),
      al_put(m, al_head(al_head(plan)), al_tail(al_head(plan)))
    );
  }
}

/// Independent post-allocation soundness verifier checking liveness, R1/R2/R4 invariants, overlaps, alignment, constraints, flags, parcopies, and scrubs.
/// Post-RA soundness checker entry point. The arena region pass refuses an ambiguous function by raising, which
/// must not escape a verifier whose contract is `(ok-p errs)`, so that case is reported here as an ordinary error.
[[nodiscard]] AlVal xa_air_ra_check_result(auto mfn, auto target, auto res) {
  const auto pr = xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(mfn));
  const auto bid = al_nth(int64_t{2}, pr);
  if (al_is_null(bid)) {
    return xa_air_ra_check_result_core(mfn, target, res, pr);
  } else {
    return al_list(
      nullptr,
      al_list(al_cat("arena-cfg ambiguous region stack at block ", al_str(bid)))
    );
  }
}

/// Full post-RA soundness check of one allocation, reached once the arena region CFG probe `pr` is unambiguous.
[[nodiscard]] AlVal xa_air_ra_check_result_core(auto mfn, auto target, auto res, auto pr) {
  const auto order = xa_air_ra_lin_order(mfn);
  const auto liv = xa_air_ra_liveness(mfn, order, int64_t{0});
  const auto errs0 = al_if((!(al_is_null(al_nth(int64_t{3}, liv)))), [&]() { return al_list("liveness worklist truncated before fixpoint"); }, [&]() { return nullptr; });
  const auto ivinfo = xa_air_ra_build_intervals(mfn, order, al_nth(int64_t{0}, liv), al_nth(int64_t{1}, liv));
  const auto ivs = xa_air_ra_ivinfo_ivs(ivinfo);
  const auto clob_map = xa_air_ra_build_clob_map(
    target,
    xa_air_ra_ivinfo_safepoints(ivinfo),
    xa_air_ra_ivinfo_calls(ivinfo),
    xa_air_ra_ivinfo_clobbers(ivinfo)
  );
  const auto vregs = al_at_c<2>(mfn);
  const auto nv = al_len(vregs);
  const auto loc_map = xa_air_ra_res_loc_map(res);
  const auto loc_vec = xa_air_ra_res_loc_vec(res);
  const auto counted_p = xa_air_ra_res_counted_p(res);
  const auto n_gc_slots = xa_air_ra_res_n_gc_slots(res);
  const auto saved_roots = xa_air_ra_res_saved_roots(res);
  const auto saved_rawsave = xa_air_ra_res_saved_rawsave(res);
  const auto saved_fpsave = xa_air_ra_res_saved_fpsave(res);
  const auto k_roots = xa_list_len(saved_roots);
  const auto saved_root_m = xa_air_ra_chk_saved_roots_set(saved_roots, counted_p, AlMap{});
  const auto saved_raw_m = xa_air_ra_wl_set_loop(saved_rawsave, AlMap{});
  const auto saved_fp_m = xa_air_ra_wl_set_loop(saved_fpsave, AlMap{});
  const auto raw_bytes = xa_air_ra_res_raw_bytes(res);
  const auto tot_bytes = xa_air_ra_res_total_frame_bytes(res);
  const auto align = xa_air_ra_tgt_stack_align(target);
  const auto has_catch = (!al_is_null(al_at_c<5>(mfn)));
  const auto csp_m = xa_air_ra_chk_csp_map(
    order,
    al_at_c<3>(mfn),
    xa_air_ra_ivinfo_blk_spans(ivinfo),
    AlMap{}
  );
  const auto has_sp = al_or(
    (!al_is_null(al_at_c<4>(mfn))),
    [&]() -> AlVal {
      return al_or(
        (!al_is_null(xa_air_ra_ivinfo_safepoints(ivinfo))),
        [&]() -> AlVal {
          return al_or(
            has_catch,
            [&]() -> AlVal {
              return xa_air_ra_chk_gc_csp_p(al_map_keys(csp_m), csp_m);
            }
          );
        }
      );
    }
  );
  const auto errs1 = [&]() -> AlVal {
    if (al_truthy(counted_p)) {
      return xa_air_ra_chk_saved_root_slots_order(saved_roots, int64_t{0}, errs0);
    } else if (!(n_gc_slots == int64_t{0})) {
      return al_cons("uncounted frame must have n-gc-slots = 0", errs0);
    } else {
      return errs0;
    }
  }();
  const auto errs2 = al_if((al_truthy(has_sp) && (!al_truthy(counted_p))), [&]() { return al_cons("safepointing/catch function must have counted frame", errs1); }, [&]() { return errs1; });
  const auto errs3 = [&]() -> AlVal {
    if (al_truthy(has_catch)) {
      [[maybe_unused]] const auto _x_th_1 = errs2;
      [[maybe_unused]] const auto _x_th_2 = xa_air_ra_chk_all_present(
        xa_air_ra_tgt_root(target),
        saved_root_m,
        "has-catch root",
        _x_th_1
      );
      [[maybe_unused]] const auto _x_th_3 = xa_air_ra_chk_all_present(
        xa_air_ra_tgt_rawsave(target),
        saved_raw_m,
        "has-catch rawsave",
        _x_th_2
      );
      return xa_air_ra_chk_all_present(
        xa_air_ra_tgt_fpsave(target),
        saved_fp_m,
        "has-catch fpsave",
        _x_th_3
      );
    } else {
      return errs2;
    }
  }();
  const auto errs4 = al_if(((!al_is_vec(loc_vec)) || (!(al_len(loc_vec) == nv))), [&]() { return al_cons("loc-vec length mismatch", errs3); }, [&]() { return xa_air_ra_chk_loc_vec(vregs, int64_t{0}, nv, loc_vec, loc_map, errs3); });
  const auto chk = xa_air_ra_chk_ivs_loop(
    ivs,
    loc_map,
    target,
    counted_p,
    k_roots,
    n_gc_slots,
    saved_root_m,
    saved_raw_m,
    saved_fp_m,
    clob_map,
    AlMap{},
    AlMap{},
    errs4
  );
  const auto buckets = al_nth(int64_t{0}, chk);
  const auto raw_sizes = xa_air_ra_chk_plan_raw_sizes(xa_air_ra_res_save_plan(res), al_nth(int64_t{1}, chk));
  const auto errs5 = al_nth(int64_t{2}, chk);
  const auto rstats = xa_air_ra_chk_sum_raw_sizes(al_map_keys(raw_sizes), raw_sizes, int64_t{0}, int64_t{0});
  const auto n16 = al_head(rstats);
  const auto n8 = al_tail(rstats);
  const auto eff_align = al_if((n16 > int64_t{0}), [&]() { return xa_air_ra_max2(int64_t{16}, align); }, [&]() { return align; });
  const auto save_raw_bytes = al_fx_mul(int64_t{8}, al_fx_add(al_if(al_truthy(counted_p), [&]() { return int64_t{0}; }, [&]() { return k_roots; }), al_fx_add(xa_list_len(saved_rawsave), xa_list_len(saved_fpsave))));
  const auto req_raw = xa_air_ra_align_up(
    al_fx_add(al_fx_mul(int64_t{16}, n16), al_fx_add(al_fx_mul(int64_t{8}, n8), save_raw_bytes)),
    eff_align
  );
  const auto hdr_gc_bytes = al_if(al_truthy(counted_p), [&]() { return al_fx_mul(int64_t{8}, al_fx_add(int64_t{1}, n_gc_slots)); }, [&]() { return int64_t{0}; });
  const auto errs6 = al_if((!(al_mod(raw_bytes, eff_align) == int64_t{0})), [&]() { return al_cons(al_cat("raw-bytes not aligned to ", al_str(eff_align)), errs5); }, [&]() { return errs5; });
  const auto errs7 = al_if((raw_bytes < req_raw), [&]() { return al_cons(al_cat("raw-bytes too small: ", al_cat(al_str(raw_bytes), al_cat(" < ", al_str(req_raw)))), errs6); }, [&]() { return errs6; });
  const auto errs8 = al_if((tot_bytes < al_fx_add(hdr_gc_bytes, raw_bytes)), [&]() { return al_cons("total-frame-bytes smaller than hdr+gc+raw", errs7); }, [&]() { return errs7; });
  const auto errs9 = al_if(((align == int64_t{16}) && (!(al_mod(tot_bytes, int64_t{16}) == int64_t{0}))), [&]() { return al_cons("A64 total frame bytes not 16-byte aligned", errs8); }, [&]() { return errs8; });
  const auto errs10 = [&]() -> AlVal {
    if ((align == int64_t{16}) &&
      al_truthy(counted_p) &&
      (!(al_mod(hdr_gc_bytes, int64_t{16}) == int64_t{0}))) {
      return al_cons("A64 counted GC area not 16-byte aligned", errs9);
    } else {
      return errs9;
    }
  }();
  const auto errs11 = xa_air_ra_chk_all_buckets(
    al_map_keys(buckets),
    buckets,
    xa_air_ra_chk_adj_blks(al_at_c<3>(mfn), int64_t{0}, al_len(al_at_c<3>(mfn)), AlMap{}),
    xa_air_ra_chk_cc_roots(mfn, order),
    errs10
  );
  const auto errs12 = xa_air_ra_chk_moves_flags(
    xa_air_ra_res_moves(res),
    xa_air_ra_ivinfo_flag_ranges(ivinfo),
    errs11
  );
  const auto errs13 = xa_air_ra_chk_flag_clobs(xa_air_ra_ivinfo_flag_clobs(ivinfo), errs12);
  const auto mv_map = xa_air_ra_chk_index_moves(xa_air_ra_res_moves(res), AlMap{});
  const auto errs14 = xa_air_ra_chk_constraints_blks(
    al_at_c<3>(mfn),
    order,
    xa_air_ra_ivinfo_blk_spans(ivinfo),
    loc_map,
    mv_map,
    errs13
  );
  const auto errs15 = xa_air_ra_chk_parcopies(xa_air_ra_res_parcopies(res), errs14);
  const auto plan = xa_air_ra_res_save_plan(res);
  const auto owned_m = xa_air_ra_chk_owned_slots(vregs, int64_t{0}, nv, loc_map, AlMap{});
  const auto gc_floor = xa_air_ra_chk_gc_floor(vregs, int64_t{0}, nv, loc_map, k_roots);
  const auto acfg_id_map = al_nth(int64_t{0}, pr);
  const auto acfg_arena_in = al_nth(int64_t{1}, pr);
  const auto acfg_cstk_in = al_nth(int64_t{3}, pr);
  const auto prec = xa_air_ra_chk_precise_blks(
    order,
    al_at_c<3>(mfn),
    xa_air_ra_ivinfo_blk_spans(ivinfo),
    al_nth(int64_t{0}, liv),
    al_nth(int64_t{1}, liv),
    acfg_cstk_in,
    loc_map,
    xa_air_ra_build_vrep_map(vregs, int64_t{0}, nv, AlMap{}),
    target,
    counted_p,
    xa_air_ra_chk_plan_map(plan, AlMap{}),
    xa_air_ra_chk_cc_roots(mfn, order),
    AlMap{},
    errs15
  );
  const auto errs16a = xa_air_ra_chk_arena_exits(
    xa_air_ra_ivinfo_arena_exits(ivinfo),
    xa_air_ra_res_scrub_plan(res),
    ivs,
    loc_map,
    target,
    al_tail(prec),
    al_head(prec)
  );
  const auto errs16 = [&]() -> AlVal {
    if (al_len(acfg_id_map) == int64_t{0}) {
      return errs16a;
    } else {
      return xa_air_ra_chk_arena_cfg_blks(
        order,
        xa_air_ra_mfn_blks(mfn),
        al_len(xa_air_ra_mfn_blks(mfn)),
        acfg_id_map,
        acfg_arena_in,
        acfg_cstk_in,
        errs16a
      );
    }
  }();
  const auto errs18 = xa_air_ra_chk_save_plan(
    plan,
    int64_t{-1},
    csp_m,
    gc_floor,
    n_gc_slots,
    owned_m,
    target,
    errs16
  );
  const auto errs19 = [&]() -> AlVal {
    if (al_equal(xa_air_ra_tgt_name(target), "aarch64")) {
      return xa_air_ra_chk_a64_csp_blks(
        al_at_c<3>(mfn),
        int64_t{0},
        al_len(al_at_c<3>(mfn)),
        counted_p,
        plan,
        errs18
      );
    } else {
      return errs18;
    }
  }();
  const auto final_errs = al_reverse(errs19);
  return al_list(al_is_null(final_errs), final_errs);
}

/// AArch64 cold-safepoint kinds (W13-A): every MIR flag-256 instruction of blocks [i, n) is a flag-257 `l.alloc` or a
/// clobber-free `call` / `call.u` / `call.rt` that kept its safepoint and call bits (never `call.clo`, `call.ext*`, a
/// `nogc` or NHR-demoted call), and a plan holding a GC save slot needs a counted frame.
[[nodiscard]] AlVal xa_air_ra_chk_a64_csp_blks(auto blks, auto i, auto n, auto counted_p, auto plan, auto errs) {
  if (i >= n) {
    if ((!al_truthy(counted_p)) && al_truthy(xa_air_ra_chk_plan_has_gc_p(plan))) {
      return al_cons("A64 cold-safepoint save plan holds a GC save slot in an uncounted frame", errs);
    } else {
      return errs;
    }
  } else {
    const auto ms = al_at_c<4>(al_vec_ref(blks, i));
    return xa_air_ra_chk_a64_csp_blks(
      blks,
      al_fx_add(i, int64_t{1}),
      n,
      counted_p,
      plan,
      xa_air_ra_chk_a64_csp_insts(ms, int64_t{0}, al_len(ms), errs)
    );
  }
}

/// Per-instruction body of xa-air-ra-chk-a64-csp-blks over minsts[i, n).
[[nodiscard]] AlVal xa_air_ra_chk_a64_csp_insts(auto ms, auto i, auto n, auto errs) {
  if (i >= n) {
    return errs;
  } else {
    const auto mi = al_vec_ref(ms, i);
    const auto op = al_at_c<0>(mi);
    const auto fl = al_at_c<4>(mi);
    const auto bad = ((!((fl & int64_t{256}) == int64_t{0})) &&
      (!(al_truthy([&]() -> AlVal {
        if (al_equal(op, "l.alloc")) {
          return ((fl & int64_t{259}) == int64_t{257});
        } else {
          return ((al_equal(op, "call") || al_equal(op, "call.u") || al_equal(op, "call.rt")) &&
            ((fl & int64_t{3}) == int64_t{3}) &&
            al_is_null(al_at_c<3>(mi)));
        }
      }()))));
    return xa_air_ra_chk_a64_csp_insts(
      ms,
      al_fx_add(i, int64_t{1}),
      n,
      al_if(al_truthy(bad), [&]() { return al_cons(al_cat("A64 cold safepoint on an ineligible instruction: ", al_str(op)), errs); }, [&]() { return errs; })
    );
  }
}

/// True when a save plan `((pos (reg save-loc rk) ...) ...)` uses a GC save slot.
[[nodiscard]] AlVal xa_air_ra_chk_plan_has_gc_p(auto plan) {
  if (al_is_null(plan)) {
    return nullptr;
  } else if (al_truthy(xa_air_ra_chk_ents_have_gc_p(al_tail(al_head(plan))))) {
    return true;
  } else {
    return xa_air_ra_chk_plan_has_gc_p(al_tail(plan));
  }
}

/// True when one position's save entries use a GC save slot.
[[nodiscard]] AlVal xa_air_ra_chk_ents_have_gc_p(auto ents) {
  if (al_is_null(ents)) {
    return nullptr;
  } else if (al_truthy(xa_air_ra_gc_slot_p(al_nth(int64_t{1}, al_head(ents))))) {
    return true;
  } else {
    return xa_air_ra_chk_ents_have_gc_p(al_tail(ents));
  }
}

/// Deterministic 50% `val` / 30% `i64` / 10% `f64` / 10% `simd` rep selector for synthetic stress benchmarks.
[[nodiscard]] AlVal xa_air_ra_gen_rep_for(auto idx) {
  const auto m = al_mod(idx, int64_t{10});
  if (m < int64_t{5}) {
    return "val";
  } else if (m < int64_t{8}) {
    return "i64";
  } else if (m == int64_t{8}) {
    return "f64";
  } else {
    return "simd";
  }
}

/// Synthesizes a block's batch of typed virtual register descriptors for stress testing.
[[nodiscard]] AlVal xa_air_ra_gen_blk_vregs(auto vid, auto count, auto base_idx, auto acc) {
  if (count <= int64_t{0}) {
    return al_reverse(acc);
  } else {
    const auto rep = xa_air_ra_gen_rep_for(al_fx_add(base_idx, count));
    const auto vr = xa_air_ra_mk_vreg(vid, al_cat("v", al_str(vid)), rep);
    return xa_air_ra_gen_blk_vregs(
      al_fx_add(vid, int64_t{1}),
      al_fx_sub(count, int64_t{1}),
      base_idx,
      al_cons(vr, acc)
    );
  }
}

/// Synthesizes mixed GC, call, arithmetic, flag-def, FP, SIMD, and arena enter/exit instructions for one stress block.
[[nodiscard]] AlVal xa_air_ra_gen_blk_insts(auto vids, auto live_val, auto live_i64, auto live_f64, auto live_simd, auto bid, auto in_arena, auto acc) {
  if (al_is_null(vids)) {
    return al_reverse(acc);
  } else {
    const auto vid = al_head(vids);
    const auto rest = al_tail(vids);
    const auto idx = al_fx_add(bid, vid);
    const auto rep = xa_air_ra_gen_rep_for(vid);
    const auto is_last = al_is_null(rest);
    if (al_truthy(in_arena) && al_truthy(is_last) && (al_mod(bid, int64_t{10}) == int64_t{7})) {
      return xa_air_ra_gen_blk_insts(
        rest,
        vid,
        live_i64,
        live_f64,
        live_simd,
        bid,
        nullptr,
        al_cons(xa_air_ra_mk_minst(
          "h.arena.exit",
          al_list(xa_air_ra_mk_use(live_val, al_sym("any"))),
          al_list(xa_air_ra_mk_def(vid, al_sym("any"))),
          nullptr,
          int64_t{33}
        ), acc)
      );
    } else if ((!al_truthy(in_arena)) && al_is_null(acc) && (al_mod(bid, int64_t{10}) == int64_t{4})) {
      return xa_air_ra_gen_blk_insts(
        rest,
        vid,
        live_i64,
        live_f64,
        live_simd,
        bid,
        true,
        al_cons(xa_air_ra_mk_minst(
          "h.cons",
          al_list(xa_air_ra_mk_use(live_val, al_sym("any"))),
          al_list(xa_air_ra_mk_def(vid, al_sym("any"))),
          nullptr,
          int64_t{1}
        ), al_cons(xa_air_ra_mk_minst("h.arena.enter", nullptr, nullptr, nullptr, int64_t{16}), acc))
      );
    } else if (al_equal(rep, "val")) {
      const auto is_call = (al_mod(idx, int64_t{5}) == int64_t{0});
      const auto is_sp = (al_mod(idx, int64_t{3}) == int64_t{0});
      return xa_air_ra_gen_blk_insts(
        rest,
        vid,
        live_i64,
        live_f64,
        live_simd,
        bid,
        in_arena,
        al_cons(xa_air_ra_mk_minst(
          [&]() -> AlVal {
            if (al_truthy(is_call)) {
              return "call";
            } else if (al_truthy(is_sp)) {
              return "h.cons";
            } else {
              return "h.car";
            }
          }(),
          al_list(xa_air_ra_mk_use(live_val, al_sym("any"))),
          al_list(xa_air_ra_mk_def(vid, al_sym("any"))),
          nullptr,
          [&]() -> AlVal {
            if (al_truthy(is_call)) {
              return int64_t{3};
            } else if (al_truthy(is_sp)) {
              return int64_t{1};
            } else {
              return int64_t{0};
            }
          }()
        ), acc)
      );
    } else if (al_equal(rep, "i64")) {
      const auto is_fdef = al_and(is_last, [&]() -> AlVal { return (al_mod(bid, int64_t{10}) == int64_t{4}); });
      return xa_air_ra_gen_blk_insts(
        rest,
        live_val,
        vid,
        live_f64,
        live_simd,
        bid,
        in_arena,
        al_cons(xa_air_ra_mk_minst(
          (al_truthy(is_fdef) ? "l.add.ovf" : "l.add"),
          al_list(xa_air_ra_mk_use(live_i64, al_sym("any"))),
          al_list(xa_air_ra_mk_def(vid, al_sym("any"))),
          nullptr,
          (al_truthy(is_fdef) ? int64_t{4} : int64_t{0})
        ), acc)
      );
    } else if (al_equal(rep, "f64")) {
      return xa_air_ra_gen_blk_insts(
        rest,
        live_val,
        live_i64,
        vid,
        live_simd,
        bid,
        in_arena,
        al_cons(xa_air_ra_mk_minst(
          "l.fadd",
          al_list(xa_air_ra_mk_use(live_f64, al_sym("fp"))),
          al_list(xa_air_ra_mk_def(vid, al_sym("fp"))),
          nullptr,
          int64_t{0}
        ), acc)
      );
    } else {
      return xa_air_ra_gen_blk_insts(
        rest,
        live_val,
        live_i64,
        live_f64,
        vid,
        bid,
        in_arena,
        al_cons(xa_air_ra_mk_minst(
          "v.add",
          al_list(xa_air_ra_mk_use(live_simd, al_sym("fp"))),
          al_list(xa_air_ra_mk_def(vid, al_sym("fp"))),
          nullptr,
          int64_t{0}
        ), acc)
      );
    }
  }
}

/// Generates a contiguous list of sequential vreg IDs for stress-block parameters or body defs.
[[nodiscard]] XaAirRaIset xa_air_ra_gen_vid_list(int64_t start, int64_t cnt, XaAirRaIset acc) {
  if (cnt <= int64_t{0}) {
    return al_reverse(acc);
  } else {
    return xa_air_ra_gen_vid_list(
      al_fx_add(start, int64_t{1}),
      al_fx_sub(cnt, int64_t{1}),
      al_cons(start, acc)
    );
  }
}

/// Constructs a cyclic CFG with loops, diamonds, cold blocks, arena regions, and swapping edge copies for stress testing.
[[nodiscard]] AlVal xa_air_ra_gen_stress_loop(auto bid, auto n_blks, auto vpb, auto next_vid, auto live_val, auto live_i64, auto live_f64, auto live_simd, auto vreg_acc, auto blk_acc) {
  if (bid >= n_blks) {
    return xa_air_ra_mk_mfn(
      "stress_fn",
      xa_air_list_to_vec(al_reverse(vreg_acc)),
      xa_air_list_to_vec(al_reverse(blk_acc)),
      true,
      nullptr,
      nullptr
    );
  } else {
    const auto is_entry = (bid == int64_t{0});
    const auto rem_blks = al_fx_sub(n_blks, bid);
    const auto mod10 = al_mod(bid, int64_t{10});
    const auto is_loop_hdr = ((!al_truthy(is_entry)) && (mod10 == int64_t{2}) && (rem_blks >= int64_t{3}));
    const auto is_loop_body = ((!al_truthy(is_entry)) && (mod10 == int64_t{3}) && (bid >= int64_t{3}));
    const auto is_diamond_split = ((!al_truthy(is_entry)) && (mod10 == int64_t{4}) && (rem_blks >= int64_t{4}));
    const auto is_diamond_join = ((!al_truthy(is_entry)) && (mod10 == int64_t{7}));
    const auto is_cold = ((!al_truthy(is_entry)) && (mod10 == int64_t{9}) && (al_fx_add(bid, int64_t{1}) < n_blks));
    const auto n_params = [&]() -> AlVal {
      if (al_truthy(is_entry)) {
        return int64_t{4};
      } else if (al_truthy(is_loop_hdr) || al_truthy(is_diamond_join)) {
        return int64_t{2};
      } else {
        return int64_t{0};
      }
    }();
    const auto n_body = xa_air_ra_max2(int64_t{2}, al_fx_sub(vpb, n_params));
    const auto pvids = xa_air_ra_gen_vid_list(al_narrow<int64_t>(next_vid), n_params, nullptr);
    const auto bvids = xa_air_ra_gen_vid_list(al_fx_add(next_vid, n_params), n_body, nullptr);
    const auto p_vregs = [&]() -> AlVal {
      if (al_truthy(is_entry)) {
        return al_list(
          xa_air_ra_mk_vreg(al_nth(int64_t{0}, pvids), "p_val", "val"),
          xa_air_ra_mk_vreg(al_nth(int64_t{1}, pvids), "p_i64", "i64"),
          xa_air_ra_mk_vreg(al_nth(int64_t{2}, pvids), "p_f64", "f64"),
          xa_air_ra_mk_vreg(al_nth(int64_t{3}, pvids), "p_simd", "simd")
        );
      } else if (n_params == int64_t{2}) {
        return al_list(
          xa_air_ra_mk_vreg(
            al_nth(int64_t{0}, pvids),
            al_cat("p", al_str(al_nth(int64_t{0}, pvids))),
            "val"
          ),
          xa_air_ra_mk_vreg(
            al_nth(int64_t{1}, pvids),
            al_cat("p", al_str(al_nth(int64_t{1}, pvids))),
            "val"
          )
        );
      } else {
        return nullptr;
      }
    }();
    const auto b_vregs = xa_air_ra_gen_blk_vregs(al_fx_add(next_vid, n_params), n_body, bid, nullptr);
    const auto lv0 = [&]() -> AlVal {
      if (al_truthy(is_entry)) {
        return al_nth(int64_t{0}, pvids);
      } else if (n_params == int64_t{2}) {
        return al_nth(int64_t{0}, pvids);
      } else {
        return live_val;
      }
    }();
    const auto li0 = al_if(al_truthy(is_entry), [&]() { return al_nth(int64_t{1}, pvids); }, [&]() { return live_i64; });
    const auto lf0 = al_if(al_truthy(is_entry), [&]() { return al_nth(int64_t{2}, pvids); }, [&]() { return live_f64; });
    const auto ls0 = al_if(al_truthy(is_entry), [&]() { return al_nth(int64_t{3}, pvids); }, [&]() { return live_simd; });
    const auto in_arena0 = (mod10 == int64_t{7});
    const auto body_insts = xa_air_ra_gen_blk_insts(bvids, lv0, li0, lf0, ls0, bid, in_arena0, nullptr);
    const auto last_bvid = al_nth(al_fx_sub(n_body, int64_t{1}), bvids);
    const auto ret_inst = [&]() -> AlVal {
      if (al_fx_add(bid, int64_t{1}) == n_blks) {
        return al_list(
          xa_air_ra_mk_minst(
            "ret",
            al_list(xa_air_ra_mk_use(lv0, al_sym("any"))),
            nullptr,
            nullptr,
            int64_t{0}
          )
        );
      } else {
        return al_list(
          xa_air_ra_mk_minst(
            (al_truthy(is_diamond_split) ? "br" : "jump"),
            al_list(xa_air_ra_mk_use(last_bvid, al_sym("any"))),
            nullptr,
            nullptr,
            (al_truthy(is_diamond_split) ? int64_t{8} : int64_t{0})
          )
        );
      }
    }();
    const auto minsts = xa_append_fast(body_insts, ret_inst);
    const auto next_bid = al_fx_add(bid, int64_t{1});
    const auto succs = [&]() -> AlVal {
      if (next_bid == n_blks) {
        return nullptr;
      } else if (al_truthy(is_loop_body)) {
        return al_list(al_fx_sub(bid, int64_t{1}), next_bid);
      } else if (al_truthy(is_diamond_split)) {
        return al_list(next_bid, al_fx_add(bid, int64_t{2}));
      } else if ((mod10 == int64_t{5}) && (al_fx_add(bid, int64_t{2}) < n_blks)) {
        return al_list(al_fx_add(bid, int64_t{2}));
      } else {
        return al_list(next_bid);
      }
    }();
    const auto ecs = [&]() -> AlVal {
      if (al_truthy(is_loop_body)) {
        const auto hdr_p0 = al_fx_sub(next_vid, vpb);
        const auto hdr_p1 = al_fx_add(hdr_p0, int64_t{1});
        return al_list(
          al_list(
            al_fx_sub(bid, int64_t{1}),
            al_list(al_cons(hdr_p0, hdr_p1), al_cons(hdr_p1, hdr_p0))
          )
        );
      } else if ((al_mod(next_bid, int64_t{10}) == int64_t{2}) &&
        (al_fx_add(next_bid, int64_t{3}) <= n_blks)) {
        const auto np0 = al_fx_add(next_vid, al_fx_add(n_params, n_body));
        const auto np1 = al_fx_add(np0, int64_t{1});
        return al_list(al_list(next_bid, al_list(al_cons(np0, lv0), al_cons(np1, lv0))));
      } else if ((al_mod(next_bid, int64_t{10}) == int64_t{7}) && (next_bid < n_blks)) {
        const auto np0 = al_fx_add(next_vid, al_fx_add(n_params, n_body));
        const auto np1 = al_fx_add(np0, int64_t{1});
        return al_list(al_list(next_bid, al_list(al_cons(np0, lv0), al_cons(np1, lv0))));
      } else if ((mod10 == int64_t{5}) &&
        (al_fx_add(bid, int64_t{2}) < n_blks) &&
        (al_mod(al_fx_add(bid, int64_t{2}), int64_t{10}) == int64_t{7})) {
        const auto np0 = al_fx_add(next_vid, al_fx_add(n_params, al_fx_add(n_body, vpb)));
        const auto np1 = al_fx_add(np0, int64_t{1});
        return al_list(al_list(al_fx_add(bid, int64_t{2}), al_list(al_cons(np0, lv0), al_cons(np1, lv0))));
      } else {
        return nullptr;
      }
    }();
    const auto blk = xa_air_ra_mk_mblk(bid, al_cat("b", al_str(bid)), is_cold, pvids, minsts, succs, ecs);
    const auto vreg_acc1 = xa_rev_prepend(b_vregs, xa_rev_prepend(p_vregs, vreg_acc));
    return xa_air_ra_gen_stress_loop(
      al_fx_add(bid, int64_t{1}),
      n_blks,
      vpb,
      al_fx_add(next_vid, al_fx_add(n_params, n_body)),
      lv0,
      li0,
      lf0,
      ls0,
      vreg_acc1,
      al_cons(blk, blk_acc)
    );
  }
}

/// Builds a parameterized synthetic MIR stress function (minimum 6 blocks, 4 vregs/block) for benchmarking and verification.
[[nodiscard]] AlVal xa_air_ra_gen_stress_mfn(auto n_blks, auto vregs_per_blk) {
  const auto nb = xa_air_ra_max2(int64_t{6}, n_blks);
  const auto vpb = xa_air_ra_max2(int64_t{4}, vregs_per_blk);
  return xa_air_ra_gen_stress_loop(
    int64_t{0},
    nb,
    vpb,
    int64_t{0},
    int64_t{0},
    int64_t{1},
    int64_t{2},
    int64_t{3},
    nullptr,
    nullptr
  );
}

/// Pure benchmark runner & self-test suite (covers all 12 audit fixes!)
/// Sums the total sequentialized moves emitted across all resolved CFG edge parallel copies for benchmark stats.
[[nodiscard]] AlVal xa_air_ra_count_parcopy_movs(auto pcs, auto acc) {
  if (al_is_null(pcs)) {
    return acc;
  } else {
    return xa_air_ra_count_parcopy_movs(
      al_tail(pcs),
      al_fx_add(acc, xa_list_len(al_nth(int64_t{2}, al_head(pcs))))
    );
  }
}

/// `v[i] = l.val.bits v[i-1]` for i in [i, n] (the copy chain of xa-air-ra-cc-chain-mfn), in order.
[[nodiscard]] AlVal xa_air_ra_cc_chain_insts(auto i, auto n, auto acc) {
  if (i > n) {
    return al_reverse(acc);
  } else {
    return xa_air_ra_cc_chain_insts(
      al_fx_add(i, int64_t{1}),
      n,
      al_cons(xa_air_ra_mk_minst(
        "l.val.bits",
        al_list(xa_air_ra_mk_use(al_fx_sub(i, int64_t{1}), al_sym("any"))),
        al_list(xa_air_ra_mk_def(i, al_sym("any"))),
        nullptr,
        int64_t{0}
      ), acc)
    );
  }
}

/// Vregs `0..n` of the copy-chain test function.
[[nodiscard]] AlVal xa_air_ra_cc_chain_vregs(auto i, auto n, auto acc) {
  if (i > n) {
    return al_reverse(acc);
  } else {
    return xa_air_ra_cc_chain_vregs(
      al_fx_add(i, int64_t{1}),
      n,
      al_cons(xa_air_ra_mk_vreg(i, al_cat("c", al_str(i)), "i64"), acc)
    );
  }
}

/// Two-block function whose entry chains `n` pure copies off parameter 0 (each copy's class root lies one hop further
/// away), the exit returning the last copy and the parameter: copy classes deeper than 64 hops must fall back to
/// singletons in both the allocator and the checker.
[[nodiscard]] AlVal xa_air_ra_cc_chain_mfn(auto n) {
  return xa_air_ra_mk_mfn(
    "cc_chain",
    xa_air_list_to_vec(xa_air_ra_cc_chain_vregs(int64_t{0}, n, nullptr)),
    xa_air_list_to_vec(
      al_list(
        xa_air_ra_mk_mblk(
          int64_t{0},
          "entry",
          nullptr,
          al_list(int64_t{0}),
          xa_air_list_to_vec(
            xa_append_fast(
              xa_air_ra_cc_chain_insts(int64_t{1}, n, nullptr),
              al_list(xa_air_ra_mk_minst("jump", nullptr, nullptr, nullptr, int64_t{0}))
            )
          ),
          al_list(int64_t{1}),
          nullptr
        ),
        xa_air_ra_mk_mblk(
          int64_t{1},
          "exit",
          nullptr,
          nullptr,
          xa_air_list_to_vec(
            al_list(
              xa_air_ra_mk_minst(
                "ret",
                al_list(xa_air_ra_mk_use(n, al_sym("any")), xa_air_ra_mk_use(int64_t{0}, al_sym("any"))),
                nullptr,
                nullptr,
                int64_t{0}
              )
            )
          ),
          nullptr,
          nullptr
        )
      )
    ),
    nullptr,
    nullptr,
    nullptr
  );
}

/// True when the full allocation of the `n`-copy chain passes the checker on `target`.
[[nodiscard]] AlVal xa_air_ra_cc_chain_ok_p(auto n, auto target) {
  const auto mfn = xa_air_ra_cc_chain_mfn(n);
  return (!(al_is_null(al_nth(int64_t{0}, xa_air_ra_check_result(mfn, target, xa_air_ra_allocate(mfn, target))))));
}

/// Compare both root walkers directly so the test cannot take the sparse dispatch in both arms.
// local
[[nodiscard]] AlVal xa_air_ra_ccd_parity_p(auto cand, auto ds, auto defs, auto n, auto expected) {
  const auto dense = xa_air_ra_sort_car(xa_air_ra_ccd_dense_roots(cand, ds, defs, n));
  const auto sparse_cnt = xa_air_ra_cc_count_list(defs, xa_air_ra_cc_want(ds, cand, AlMap{}));
  const auto sparse = xa_air_ra_sort_car(xa_air_ra_cc_roots_loop(ds, cand, sparse_cnt, nullptr));
  return (al_equal(dense, sparse) && al_equal(dense, expected));
}

/// Build a chain rooted at 0. The 64th copy qualifies and the 65th must not get a root event.
// local
[[nodiscard]] AlVal xa_air_ra_ccd_test_chain(int64_t d, auto cand, auto ds, auto expected) {
  if (d == int64_t{0}) {
    return xa_air_ra_ccd_parity_p(cand, ds, al_cons(int64_t{0}, ds), int64_t{66}, expected);
  } else {
    return xa_air_ra_ccd_test_chain(
      al_fx_sub(d, int64_t{1}),
      al_put(cand, d, al_fx_sub(d, int64_t{1})),
      al_cons(d, ds),
      al_if((d <= int64_t{64}), [&]() { return al_cons(al_cons(d, int64_t{0}), expected); }, [&]() { return expected; })
    );
  }
}

/// Exercise the hop boundary, a cycle, and links with redefined or missing sources.
// local
[[nodiscard]] AlVal xa_air_ra_ccd_test_p() {
  return al_and(
    xa_air_ra_ccd_test_chain(int64_t{65}, AlMap{}, nullptr, nullptr),
    [&]() -> AlVal {
      return xa_air_ra_ccd_parity_p(
        AlMap{
          {int64_t{0}, int64_t{1}},
          {int64_t{1}, int64_t{2}},
          {int64_t{2}, int64_t{3}},
          {int64_t{3}, int64_t{4}},
          {int64_t{4}, int64_t{5}},
          {int64_t{6}, int64_t{7}},
          {int64_t{7}, int64_t{6}},
          {int64_t{8}, int64_t{9}},
        },
        sexp(
          int64_t{0},
          int64_t{1},
          int64_t{2},
          int64_t{3},
          int64_t{4},
          int64_t{6},
          int64_t{7},
          int64_t{8}
        ),
        sexp(
          int64_t{0},
          int64_t{1},
          int64_t{2},
          int64_t{3},
          int64_t{4},
          int64_t{5},
          int64_t{5},
          int64_t{6},
          int64_t{7},
          int64_t{8}
        ),
        int64_t{10},
        sexp(
          al_cons(int64_t{0}, int64_t{4}),
          al_cons(int64_t{1}, int64_t{4}),
          al_cons(int64_t{2}, int64_t{4}),
          al_cons(int64_t{3}, int64_t{4})
        )
      );
    }
  );
}

/// Runs and verifies both `allocate` and `allocate-fast` on a MIR function and returns pass flags and frame metrics.
[[nodiscard]] AlVal xa_air_ra_bench_run(auto mfn, auto target) {
  const auto r_full = xa_air_ra_allocate(mfn, target);
  const auto c_full = xa_air_ra_check_result(mfn, target, r_full);
  const auto r_fast = xa_air_ra_allocate_fast(mfn, target);
  const auto c_fast = xa_air_ra_check_result(mfn, target, r_fast);
  return al_list(
    al_nth(int64_t{0}, c_full),
    al_nth(int64_t{0}, c_fast),
    al_len(al_at_c<2>(mfn)),
    al_len(al_at_c<3>(mfn)),
    xa_air_ra_res_n_gc_slots(r_full),
    xa_air_ra_res_n_gc_slots(r_fast),
    xa_air_ra_res_raw_bytes(r_full),
    xa_air_ra_count_parcopy_movs(xa_air_ra_res_parcopies(r_full), int64_t{0}),
    al_nth(int64_t{1}, c_full),
    al_nth(int64_t{1}, c_fast)
  );
}

/// Executes a resolved sequential move list against a symbolic register/slot environment for parallel-copy testing.
[[nodiscard]] AlVal xa_air_ra_sim_parcopy_apply(auto movs, auto env) {
  if (al_is_null(movs)) {
    return env;
  } else {
    const auto m = al_head(movs);
    const auto dst = al_nth(int64_t{1}, m);
    const auto src = al_nth(int64_t{2}, m);
    const auto val = al_if(al_has(env, src), [&]() { return al_get(env, src); }, [&]() { return src; });
    return xa_air_ra_sim_parcopy_apply(al_tail(movs), al_put(env, dst, val));
  }
}

/// Populates distinct symbolic initial values for every location referenced by a parallel-copy test case.
[[nodiscard]] AlVal xa_air_ra_sim_init_env(auto copies, auto env) {
  if (al_is_null(copies)) {
    return env;
  } else {
    const auto p = al_head(copies);
    const auto d = al_head(p);
    const auto s = al_tail(p);
    const auto e1 = al_if(al_has(env, d), [&]() { return env; }, [&]() { return al_put(env, d, al_cat("V_", al_format_sexp(d))); });
    const auto e2 = al_if(al_has(e1, s), [&]() { return e1; }, [&]() { return al_put(e1, s, al_cat("V_", al_format_sexp(s))); });
    return xa_air_ra_sim_init_env(al_tail(copies), e2);
  }
}

/// Checks that each parallel-copy destination ends up holding the exact initial symbolic value of its source.
[[nodiscard]] AlVal xa_air_ra_sim_verify_copies(auto copies, auto init_env, auto end_env) {
  if (al_is_null(copies)) {
    return true;
  } else {
    const auto p = al_head(copies);
    const auto d = al_head(p);
    const auto s = al_tail(p);
    const auto want = al_get(init_env, s);
    const auto got = al_get(end_env, d);
    if (al_equal(want, got)) {
      return xa_air_ra_sim_verify_copies(al_tail(copies), init_env, end_env);
    } else {
      return nullptr;
    }
  }
}

/// Predicate asserting that a simulated parallel-copy move sequence contains no direct slot-to-slot moves.
[[nodiscard]] AlVal xa_air_ra_sim_no_mem2mem(auto movs) {
  if (al_is_null(movs)) {
    return true;
  } else if (al_is_pair(al_head(movs)) &&
    al_eq(al_head(al_head(movs)), al_sym("mov")) &&
    al_truthy(xa_air_ra_parcopy_slot_p(al_nth(int64_t{1}, al_head(movs)))) &&
    al_truthy(xa_air_ra_parcopy_slot_p(al_nth(int64_t{2}, al_head(movs))))) {
    return nullptr;
  } else {
    return xa_air_ra_sim_no_mem2mem(al_tail(movs));
  }
}

/// End-to-end oracle testing `xa-air-ra-resolve-parcopy` for error-free, mem-to-mem-free semantic equivalence.
[[nodiscard]] AlVal xa_air_ra_sim_parcopy_check_p(auto copies, auto tmp_reg) {
  const auto movs = xa_air_ra_resolve_parcopy(copies, tmp_reg);
  if (al_is_pair(movs) && al_eq(al_head(movs), al_sym("err"))) {
    return nullptr;
  } else {
    const auto init_env = xa_air_ra_sim_init_env(copies, AlMap{});
    const auto end_env = xa_air_ra_sim_parcopy_apply(movs, init_env);
    return al_and(
      xa_air_ra_sim_no_mem2mem(movs),
      [&]() -> AlVal {
        return xa_air_ra_sim_verify_copies(copies, init_env, end_env);
      }
    );
  }
}

/// Reuses a spill home for disjoint intervals but not for a touching interval; traced and raw homes never alias.
[[nodiscard]] AlVal xa_air_ra_spill_homes_test() {
  const auto gc0 = std::vector<AlVal>{int64_t{0}, "val", int64_t{0}, int64_t{2}};
  const auto raw0 = std::vector<AlVal>{int64_t{1}, "i64", int64_t{1}, int64_t{2}};
  const auto gc1 = std::vector<AlVal>{int64_t{2}, "val", int64_t{2}, int64_t{4}};
  const auto gc2 = std::vector<AlVal>{int64_t{3}, "val", int64_t{3}, int64_t{4}};
  const auto simd0 = std::vector<AlVal>{int64_t{4}, "simd", int64_t{3}, int64_t{4}};
  const auto st = std::vector<AlVal>{
    AlMap{},
    nullptr,
    al_list(gc1, simd0, gc2, raw0, gc0),
    nullptr,
    int64_t{0},
  };
  const auto homes = xa_air_ra_lx_spill_homes(st, true);
  const auto locs = al_at_c<0>(homes);
  return ((al_at_c<1>(homes) == int64_t{2}) &&
    (al_at_c<2>(homes) == int64_t{1}) &&
    (al_get(al_at_c<3>(homes), int64_t{0}) == int64_t{16}) &&
    al_equal(al_get(locs, int64_t{0}), al_get(locs, int64_t{3})) &&
    (!(al_equal(al_get(locs, int64_t{0}), al_get(locs, int64_t{2})))) &&
    al_equal(al_get(locs, int64_t{1}), al_get(locs, int64_t{4})) &&
    (!(al_equal(al_get(locs, int64_t{0}), al_get(locs, int64_t{1})))));
}

/// Builds a synthetic `nv`-vreg 3-block diamond/loop MIR function to verify multi-word bitmask liveness equals general.
[[nodiscard]] AlVal xa_air_ra_mk_liv_test_vregs(auto i, auto nv, auto acc) {
  if (i >= nv) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    return xa_air_ra_mk_liv_test_vregs(
      al_fx_add(i, int64_t{1}),
      nv,
      al_cons(xa_air_ra_mk_vreg(i, al_cat("v", al_str(i)), "i64"), acc)
    );
  }
}

/// Verifies `xa-air-ra-liveness` matches `xa-air-ra-liveness-general` identically for `nv` vregs (covering 120- and 240-bit paths).
[[nodiscard]] AlVal xa_air_ra_liv_multi_ok_p(auto nv) {
  const auto hi = al_fx_sub(nv, int64_t{1});
  const auto mid = al_fx_div(nv, int64_t{2});
  const auto b0 = xa_air_ra_mk_mblk(
    int64_t{0},
    "entry",
    nullptr,
    al_list(int64_t{0}),
    xa_air_list_to_vec(
      al_list(
        xa_air_ra_mk_minst(
          "l.add",
          al_list(xa_air_ra_mk_use(int64_t{0}, al_sym("any"))),
          al_list(xa_air_ra_mk_def(mid, al_sym("any"))),
          nullptr,
          int64_t{0}
        ),
        xa_air_ra_mk_minst(
          "br",
          al_list(xa_air_ra_mk_use(mid, al_sym("any"))),
          nullptr,
          nullptr,
          int64_t{0}
        )
      )
    ),
    al_list(int64_t{1}, int64_t{2}),
    nullptr
  );
  const auto b1 = xa_air_ra_mk_mblk(
    int64_t{1},
    "loop",
    nullptr,
    al_list(int64_t{1}),
    xa_air_list_to_vec(
      al_list(
        xa_air_ra_mk_minst(
          "l.add",
          al_list(
            xa_air_ra_mk_use(int64_t{1}, al_sym("any")),
            xa_air_ra_mk_use(mid, al_sym("any"))
          ),
          al_list(xa_air_ra_mk_def(hi, al_sym("any"))),
          nullptr,
          int64_t{0}
        ),
        xa_air_ra_mk_minst(
          "br",
          al_list(xa_air_ra_mk_use(hi, al_sym("any"))),
          nullptr,
          nullptr,
          int64_t{0}
        )
      )
    ),
    al_list(int64_t{1}, int64_t{2}),
    al_list(al_list(int64_t{1}, al_list(al_cons(int64_t{1}, hi))))
  );
  const auto b2 = xa_air_ra_mk_mblk(
    int64_t{2},
    "done",
    nullptr,
    nullptr,
    xa_air_list_to_vec(
      al_list(
        xa_air_ra_mk_minst(
          "ret",
          al_list(
            xa_air_ra_mk_use(int64_t{0}, al_sym("any")),
            xa_air_ra_mk_use(hi, al_sym("any"))
          ),
          nullptr,
          nullptr,
          int64_t{0}
        )
      )
    ),
    nullptr,
    nullptr
  );
  const auto mfn = xa_air_ra_mk_mfn(
    "liv_multi",
    xa_air_ra_mk_liv_test_vregs(int64_t{0}, nv, nullptr),
    std::vector<AlVal>{b0, b1, b2},
    nullptr,
    nullptr,
    nullptr
  );
  const auto ord = al_list(int64_t{0}, int64_t{1}, int64_t{2});
  const auto lbm = xa_air_ra_liveness(mfn, ord, int64_t{0});
  const auto lgn = xa_air_ra_liveness_general(mfn, ord, int64_t{0});
  return (al_equal(al_nth(int64_t{0}, lbm), al_nth(int64_t{0}, lgn)) &&
    al_equal(al_nth(int64_t{1}, lbm), al_nth(int64_t{1}, lgn)));
}

/// A clobber-only point inside a range is still interesting even when it clobbers only a reserved register.
[[nodiscard]] AlVal xa_air_ra_compact_crossing_test(auto target) {
  const auto clobs = al_list(al_cons(int64_t{2}, xa_air_ra_tgt_reserved(target)));
  const auto xpc = xa_air_ra_xp_context(nullptr, nullptr, clobs, nullptr);
  const auto xq = xa_air_ra_xq_context(
    xpc,
    xa_air_ra_build_clob_map(target, nullptr, nullptr, clobs),
    target,
    int64_t{4}
  );
  const auto next = al_at_c<5>(xq);
  const auto kinds = al_at_c<2>(xq);
  const auto masks = al_at_c<3>(xq);
  return (al_equal(xa_air_ra_xq_ranges(
      al_list(al_cons(int64_t{0}, int64_t{4})),
      next,
      kinds,
      masks,
      int64_t{0},
      int64_t{0}
    ), al_cons(int64_t{8}, int64_t{0})) &&
    al_is_null(xa_air_ra_xq_ranges(
      al_list(al_cons(int64_t{2}, int64_t{4})),
      next,
      kinds,
      masks,
      int64_t{0},
      int64_t{0}
    )));
}

/// The `(ae-pos res-vids closing-rid)` descriptor of the arena exit that closes region `rid`, for self-tests.
[[nodiscard]] AlVal xa_air_ra_ae_with_rid(auto aes, auto rid) {
  if (al_is_null(aes)) {
    return nullptr;
  } else if (al_equal(al_nth(int64_t{2}, al_head(aes)), rid)) {
    return al_head(aes);
  } else {
    return xa_air_ra_ae_with_rid(al_tail(aes), rid);
  }
}

/// True when the scrub plan of arena exit `ae` covers the allocated location of every vreg id in `vids`, which is
/// how a self-test asserts that a dead arena-born root is actually zeroed before the region is rewound.
[[nodiscard]] AlVal xa_air_ra_ae_scrubs_p(auto res, auto ae, auto vids) {
  const auto entry = xa_air_ra_chk_ae_find(al_nth(int64_t{0}, ae), xa_air_ra_res_scrub_plan(res));
  if (al_is_null(entry)) {
    return nullptr;
  } else {
    return xa_air_ra_ae_scrubs_locs_p(xa_air_ra_res_loc_map(res), al_nth(int64_t{1}, entry), vids);
  }
}

/// Tail-recursive membership half of the arena-exit scrub assertion over a vreg id list.
[[nodiscard]] AlVal xa_air_ra_ae_scrubs_locs_p(auto loc_map, auto locs, auto vids) {
  if (al_is_null(vids)) {
    return true;
  } else if (al_is_null(al_get(loc_map, al_head(vids)))) {
    return nullptr;
  } else if (!(al_truthy(xa_air_ra_in_list_p(al_get(loc_map, al_head(vids)), locs)))) {
    return nullptr;
  } else {
    return xa_air_ra_ae_scrubs_locs_p(loc_map, locs, al_tail(vids));
  }
}

/// The cold handler block `hnd` (id `bid`) of the arena-edge fixtures, jumping to block `succ`.
[[nodiscard]] AlVal xa_air_ra_arena_edge_hnd(auto bid, auto succ) {
  return xa_air_ra_mk_mblk_h(
    bid,
    "hnd",
    true,
    true,
    nullptr,
    al_list(xa_air_ra_mk_minst("jump", nullptr, nullptr, nullptr, int64_t{0})),
    al_list(succ),
    nullptr
  );
}

/// The returning exit block (id `bid`) of the arena-edge fixtures.
[[nodiscard]] AlVal xa_air_ra_arena_edge_ret(auto bid) {
  return xa_air_ra_mk_mblk(
    bid,
    "exit",
    nullptr,
    nullptr,
    al_list(xa_air_ra_mk_minst("ret", nullptr, nullptr, nullptr, int64_t{0})),
    nullptr,
    nullptr
  );
}

/// An arena-edge fixture `(mfn . blamed-block)` over `blocks`, with two spare val vregs.
[[nodiscard]] AlVal xa_air_ra_arena_edge_mfn(auto nm, auto blocks, auto blame) {
  return al_cons(xa_air_ra_mk_mfn(
    nm,
    xa_air_list_to_vec(
      al_list(
        xa_air_ra_mk_vreg(int64_t{0}, "ev0", "val"),
        xa_air_ra_mk_vreg(int64_t{1}, "ev1", "val")
      )
    ),
    xa_air_list_to_vec(blocks),
    true,
    true,
    nullptr
  ), blame);
}

/// Hand-built MIR functions probing which edges into a snapshot-seeded handler `hnd` the region checks compare, as
/// `(mfn . blamed-block)` (nil: accepted); each block lists its normal successors, the rest of its successors being
/// abnormal catch edges. `"diamond"` and `"loop"` jump into `hnd` normally (one arm, one back edge) after its frame
/// closed, `"open"` jumps in from inside the frame from a block with no call, `"reenter"` unwinds to `hnd` and then
/// jumps there after closing the frame and opening a region, `"unreached"` merges two stacks into a handler only an
/// unreachable `h.catch.enter` names, and `"m3"` / `"m4"` jump into `hnd` from inside its own open frame after
/// opening a region (with and without a call). Accepted: `"closed"` unwinds from a block that closes the frame with
/// the handler's stack restored, `"m1"` opens a region around the whole frame in one block, and `"m2"` opens a region
/// after closing the frame, so each unwind edge's block exit stack differs from the handler's snapshot.
[[nodiscard]] AlVal xa_air_ra_arena_edge_fixture(auto which) {
  const auto ce = xa_air_ra_mk_minst("h.catch.enter", nullptr, nullptr, nullptr, int64_t{65});
  const auto cx = xa_air_ra_mk_minst("h.catch.exit", nullptr, nullptr, nullptr, int64_t{129});
  const auto ae = xa_air_ra_mk_minst("h.arena.enter", nullptr, nullptr, nullptr, int64_t{16});
  const auto ax = xa_air_ra_mk_minst("h.arena.exit", nullptr, nullptr, nullptr, int64_t{33});
  const auto call = xa_air_ra_mk_minst("call", nullptr, nullptr, nullptr, int64_t{3});
  const auto jmp = xa_air_ra_mk_minst("jump", nullptr, nullptr, nullptr, int64_t{0});
  const auto br = xa_air_ra_mk_minst("br", nullptr, nullptr, nullptr, int64_t{0});
  if (al_equal(which, "diamond")) {
    return xa_air_ra_arena_edge_mfn(
      "arena_edge_diamond",
      al_list(
        xa_air_ra_mk_mblk_hn(
          int64_t{0},
          "entry",
          nullptr,
          nullptr,
          nullptr,
          al_list(ce, call, cx, br),
          al_list(int64_t{1}, int64_t{2}, int64_t{3}),
          al_list(int64_t{1}, int64_t{2}),
          nullptr,
          al_list(al_cons(int64_t{0}, int64_t{3}))
        ),
        xa_air_ra_mk_mblk(
          int64_t{1},
          "left",
          nullptr,
          nullptr,
          al_list(ae, jmp),
          al_list(int64_t{3}),
          nullptr
        ),
        xa_air_ra_mk_mblk(
          int64_t{2},
          "right",
          nullptr,
          nullptr,
          al_list(jmp),
          al_list(int64_t{4}),
          nullptr
        ),
        xa_air_ra_arena_edge_hnd(int64_t{3}, int64_t{4}),
        xa_air_ra_arena_edge_ret(int64_t{4})
      ),
      int64_t{3}
    );
  } else if (al_equal(which, "loop")) {
    return xa_air_ra_arena_edge_mfn(
      "arena_edge_loop",
      al_list(
        xa_air_ra_mk_mblk_hn(
          int64_t{0},
          "entry",
          nullptr,
          nullptr,
          nullptr,
          al_list(ce, call, cx, jmp),
          al_list(int64_t{1}, int64_t{2}),
          al_list(int64_t{2}),
          nullptr,
          al_list(al_cons(int64_t{0}, int64_t{1}))
        ),
        xa_air_ra_arena_edge_hnd(int64_t{1}, int64_t{2}),
        xa_air_ra_mk_mblk(
          int64_t{2},
          "body",
          nullptr,
          nullptr,
          al_list(ae, call, br),
          al_list(int64_t{1}, int64_t{3}),
          nullptr
        ),
        xa_air_ra_arena_edge_ret(int64_t{3})
      ),
      int64_t{1}
    );
  } else if (al_equal(which, "open")) {
    return xa_air_ra_arena_edge_mfn(
      "arena_edge_open",
      al_list(
        xa_air_ra_mk_mblk_hn(
          int64_t{0},
          "entry",
          nullptr,
          nullptr,
          nullptr,
          al_list(ce, br),
          al_list(int64_t{1}, int64_t{2}, int64_t{3}),
          al_list(int64_t{1}, int64_t{2}),
          nullptr,
          al_list(al_cons(int64_t{0}, int64_t{3}))
        ),
        xa_air_ra_mk_mblk(
          int64_t{1},
          "left",
          nullptr,
          nullptr,
          al_list(ae, jmp),
          al_list(int64_t{3}),
          nullptr
        ),
        xa_air_ra_mk_mblk(
          int64_t{2},
          "right",
          nullptr,
          nullptr,
          al_list(cx, jmp),
          al_list(int64_t{4}),
          nullptr
        ),
        xa_air_ra_arena_edge_hnd(int64_t{3}, int64_t{4}),
        xa_air_ra_arena_edge_ret(int64_t{4})
      ),
      int64_t{3}
    );
  } else if (al_equal(which, "reenter")) {
    return xa_air_ra_arena_edge_mfn(
      "arena_edge_reenter",
      al_list(
        xa_air_ra_mk_mblk_hn(
          int64_t{0},
          "entry",
          nullptr,
          nullptr,
          nullptr,
          al_list(ce, call, cx, ae, jmp),
          al_list(int64_t{1}),
          al_list(int64_t{1}),
          nullptr,
          al_list(al_cons(int64_t{0}, int64_t{1}))
        ),
        xa_air_ra_arena_edge_hnd(int64_t{1}, int64_t{2}),
        xa_air_ra_arena_edge_ret(int64_t{2})
      ),
      int64_t{1}
    );
  } else if (al_equal(which, "unreached")) {
    return xa_air_ra_arena_edge_mfn(
      "arena_edge_unreached",
      al_list(
        xa_air_ra_mk_mblk(
          int64_t{0},
          "entry",
          nullptr,
          nullptr,
          al_list(br),
          al_list(int64_t{1}, int64_t{2}),
          nullptr
        ),
        xa_air_ra_mk_mblk(
          int64_t{1},
          "left",
          nullptr,
          nullptr,
          al_list(ae, jmp),
          al_list(int64_t{3}),
          nullptr
        ),
        xa_air_ra_mk_mblk(
          int64_t{2},
          "right",
          nullptr,
          nullptr,
          al_list(jmp),
          al_list(int64_t{3}),
          nullptr
        ),
        xa_air_ra_mk_mblk_h(
          int64_t{3},
          "hnd",
          true,
          true,
          nullptr,
          al_list(xa_air_ra_mk_minst("ret", nullptr, nullptr, nullptr, int64_t{0})),
          nullptr,
          nullptr
        ),
        xa_air_ra_mk_mblk_hn(
          int64_t{4},
          "dead",
          nullptr,
          nullptr,
          nullptr,
          al_list(ce, jmp),
          al_list(int64_t{3}),
          al_list(int64_t{3}),
          nullptr,
          al_list(al_cons(int64_t{0}, int64_t{3}))
        )
      ),
      int64_t{3}
    );
  } else if (al_equal(which, "m3")) {
    return xa_air_ra_arena_edge_mfn(
      "arena_edge_m3",
      al_list(
        xa_air_ra_mk_mblk_hn(
          int64_t{0},
          "entry",
          nullptr,
          nullptr,
          nullptr,
          al_list(ce, ae, call, jmp),
          al_list(int64_t{1}),
          al_list(int64_t{1}),
          nullptr,
          al_list(al_cons(int64_t{0}, int64_t{1}))
        ),
        xa_air_ra_arena_edge_hnd(int64_t{1}, int64_t{2}),
        xa_air_ra_arena_edge_ret(int64_t{2})
      ),
      int64_t{1}
    );
  } else if (al_equal(which, "m4")) {
    return xa_air_ra_arena_edge_mfn(
      "arena_edge_m4",
      al_list(
        xa_air_ra_mk_mblk_hn(
          int64_t{0},
          "entry",
          nullptr,
          nullptr,
          nullptr,
          al_list(ce, ae, jmp),
          al_list(int64_t{1}),
          al_list(int64_t{1}),
          nullptr,
          al_list(al_cons(int64_t{0}, int64_t{1}))
        ),
        xa_air_ra_arena_edge_hnd(int64_t{1}, int64_t{2}),
        xa_air_ra_arena_edge_ret(int64_t{2})
      ),
      int64_t{1}
    );
  } else if (al_equal(which, "m1")) {
    return xa_air_ra_arena_edge_mfn(
      "arena_edge_m1",
      al_list(
        xa_air_ra_mk_mblk_hn(
          int64_t{0},
          "entry",
          nullptr,
          nullptr,
          nullptr,
          al_list(ae, ce, call, cx, ax, jmp),
          al_list(int64_t{1}, int64_t{2}),
          al_list(int64_t{2}),
          nullptr,
          al_list(al_cons(int64_t{1}, int64_t{1}))
        ),
        xa_air_ra_mk_mblk_h(
          int64_t{1},
          "hnd",
          true,
          true,
          nullptr,
          al_list(ax, jmp),
          al_list(int64_t{2}),
          nullptr
        ),
        xa_air_ra_arena_edge_ret(int64_t{2})
      ),
      nullptr
    );
  } else if (al_equal(which, "m2")) {
    return xa_air_ra_arena_edge_mfn(
      "arena_edge_m2",
      al_list(
        xa_air_ra_mk_mblk_hn(
          int64_t{0},
          "entry",
          nullptr,
          nullptr,
          nullptr,
          al_list(ce, call, cx, ae, jmp),
          al_list(int64_t{1}, int64_t{2}),
          al_list(int64_t{2}),
          nullptr,
          al_list(al_cons(int64_t{0}, int64_t{1}))
        ),
        xa_air_ra_arena_edge_hnd(int64_t{1}, int64_t{3}),
        xa_air_ra_mk_mblk(
          int64_t{2},
          "b1",
          nullptr,
          nullptr,
          al_list(ax, jmp),
          al_list(int64_t{3}),
          nullptr
        ),
        xa_air_ra_arena_edge_ret(int64_t{3})
      ),
      nullptr
    );
  } else {
    return xa_air_ra_arena_edge_mfn(
      "arena_edge_closed",
      al_list(
        xa_air_ra_mk_mblk_hn(
          int64_t{0},
          "entry",
          nullptr,
          nullptr,
          nullptr,
          al_list(
            ce,
            ae,
            xa_air_ra_mk_minst(
              "call",
              nullptr,
              al_list(xa_air_ra_mk_def(int64_t{0}, al_sym("any"))),
              nullptr,
              int64_t{3}
            ),
            xa_air_ra_mk_minst(
              "h.arena.exit",
              al_list(xa_air_ra_mk_use(int64_t{0}, al_sym("any"))),
              al_list(xa_air_ra_mk_def(int64_t{1}, al_sym("any"))),
              nullptr,
              int64_t{33}
            ),
            cx,
            jmp
          ),
          al_list(int64_t{1}, int64_t{2}),
          al_list(int64_t{2}),
          nullptr,
          al_list(al_cons(int64_t{0}, int64_t{1}))
        ),
        xa_air_ra_arena_edge_hnd(int64_t{1}, int64_t{2}),
        xa_air_ra_mk_mblk(
          int64_t{2},
          "join",
          nullptr,
          nullptr,
          al_list(xa_air_ra_mk_minst("ret", nullptr, nullptr, nullptr, int64_t{0})),
          nullptr,
          nullptr
        )
      ),
      nullptr
    );
  }
}

/// AIR source of arena-edge shape `which` (`"m1"` .. `"m4"` of xa-air-ra-arena-edge-fixture, and `"m5"`: a block
/// inside the handler's open frame, with no catch edge of its own, opening a region and jumping into the handler) for
/// the AIR-to-MIR bridge and the backend MIR builders, which derive each block's exact normal successors themselves.
[[nodiscard]] AlVal xa_air_ra_arena_edge_air(auto which) {
  const auto hd = "(func f ((x val)) -> (val) (attrs (effects alloc move hp trap) (caps)) (block entry ((x val)) ";
  const auto tl = " (block hnd () (attrs handler) (jump join)) (block join () (ret x)))";
  if (al_equal(which, "m1")) {
    return al_cat(hd, "(h.arena.enter) (h.catch.enter (blk hnd)) (= (y val) (call.clo x)) (h.catch.exit)", " (= (z val) (h.arena.exit y)) (jump join))", " (block hnd () (attrs handler) (= (w val) (h.arena.exit x)) (jump join)) (block join () (ret x)))");
  } else if (al_equal(which, "m2")) {
    return al_cat(hd, "(h.catch.enter (blk hnd)) (= (y val) (call.clo x)) (h.catch.exit) (h.arena.enter) (jump b1))", " (block b1 () (= (z val) (h.arena.exit x)) (jump join))", tl);
  } else if (al_equal(which, "m3")) {
    return al_cat(hd, "(h.catch.enter (blk hnd)) (h.arena.enter) (= (y val) (call.clo x)) (jump hnd))", tl);
  } else if (al_equal(which, "m5")) {
    return al_cat(hd, "(h.catch.enter (blk hnd)) (jump b1)) (block b1 () (h.arena.enter) (jump hnd))", tl);
  } else {
    return al_cat(hd, "(h.catch.enter (blk hnd)) (h.arena.enter) (jump hnd))", tl);
  }
}

/// Allocates fixture `which` of xa-air-ra-arena-edge-fixture (prefix `fast-`: the fast allocator, `a64-`: AArch64,
/// `air-`: the AIR form of xa-air-ra-arena-edge-air through the AIR-to-MIR bridge, else linear scan for x86-64) and
/// returns the post-RA checker's `(ok-p errs)`; a fixture whose regions disagree raises the allocator's ambiguous
/// arena-CFG refusal instead, which a regression test observes through `--call`.
[[nodiscard]] AlVal xa_air_ra_arena_edge_refusal(auto which) {
  const auto fast_p = ((al_len(which) > int64_t{5}) && al_string_eq_at(which, int64_t{0}, "fast-"));
  const auto a64_p = ((al_len(which) > int64_t{4}) && al_string_eq_at(which, int64_t{0}, "a64-"));
  const auto n0 = [&]() -> AlVal {
    if (al_truthy(fast_p)) {
      return al_sub(which, int64_t{5}, al_len(which));
    } else if (al_truthy(a64_p)) {
      return al_sub(which, int64_t{4}, al_len(which));
    } else {
      return which;
    }
  }();
  const auto air_p = ((al_len(n0) > int64_t{4}) && al_string_eq_at(n0, int64_t{0}, "air-"));
  const auto name = al_if(al_truthy(air_p), [&]() { return al_sub(n0, int64_t{4}, al_len(n0)); }, [&]() { return n0; });
  const auto tgt = al_if(al_truthy(a64_p), [&]() { return xa_air_ra_target_a64(); }, [&]() { return xa_air_ra_target_x64(); });
  const auto mfn = [&]() -> AlVal {
    if (al_truthy(air_p)) {
      return xa_air_ra_from_air_fn(
        al_tail(xa_air_parse_func(al_head(xa_std_parse_lisp(xa_air_ra_arena_edge_air(name))))),
        tgt
      );
    } else {
      return al_head(xa_air_ra_arena_edge_fixture(name));
    }
  }();
  const auto res = al_if(al_truthy(fast_p), [&]() { return xa_air_ra_allocate_fast(mfn, tgt); }, [&]() { return xa_air_ra_allocate(mfn, tgt); });
  return xa_air_ra_check_result(mfn, tgt, res);
}

/// The block the region probe blames for AIR arena-edge shape `which` (xa-air-ra-arena-edge-air) built by the
/// AIR-to-MIR bridge for `target`, or nil when every edge agrees on its target's region stack.
[[nodiscard]] AlVal xa_air_ra_arena_edge_air_blame(auto which, auto target) {
  return al_nth(int64_t{2}, xa_air_ra_arena_cfg_probe(
    xa_air_ra_mfn_blks(
      xa_air_ra_from_air_fn(
        al_tail(xa_air_parse_func(al_head(xa_std_parse_lisp(xa_air_ra_arena_edge_air(which))))),
        target
      )
    )
  ));
}

/// True when the region probe blames fixture `which`'s handler and the post-RA checker reports that ambiguity as an
/// ordinary error; the allocator raises on the probe's verdict (xa-air-ra-compute-arena-cfg).
[[nodiscard]] AlVal xa_air_ra_arena_edge_refused_p(auto which, auto target) {
  const auto fx = xa_air_ra_arena_edge_fixture(which);
  const auto chk = xa_air_ra_check_result(al_head(fx), target, nullptr);
  return ((!al_is_null(al_tail(fx))) &&
    al_equal(al_nth(int64_t{2}, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(al_head(fx)))), al_tail(fx)) &&
    al_is_null(al_nth(int64_t{0}, chk)) &&
    al_equal(al_nth(int64_t{1}, chk), al_list(al_cat("arena-cfg ambiguous region stack at block ", al_str(al_tail(fx))))));
}

/// Test helper converting a list of integer vreg IDs into `'any`-constrained MIR use or def operands.
// local
[[nodiscard]] AlVal xa_air_ra_t_opnds(auto kind, auto vids, auto acc) {
  if (al_is_null(vids)) {
    return al_reverse(acc);
  } else {
    return xa_air_ra_t_opnds(
      kind,
      al_tail(vids),
      al_cons(al_if(al_eq(kind, al_sym("use")), [&]() { return xa_air_ra_mk_use(al_head(vids), al_sym("any")); }, [&]() { return xa_air_ra_mk_def(al_head(vids), al_sym("any")); }), acc)
    );
  }
}

/// Test helper building a MIR instruction with `'any`-constrained use/def vid lists and zero clobbers.
// local
[[nodiscard]] AlVal xa_air_ra_t_mi(auto op, auto uses, auto defs, auto flags) {
  return xa_air_ra_mk_minst(
    op,
    xa_air_ra_t_opnds(al_sym("use"), uses, nullptr),
    xa_air_ra_t_opnds(al_sym("def"), defs, nullptr),
    nullptr,
    flags
  );
}

/// Test helper building a dense vreg vector from a list of `(name . rep)` pairs numbered from `i`.
// local
[[nodiscard]] AlVal xa_air_ra_t_vregs(auto specs, auto i, auto acc) {
  if (al_is_null(specs)) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    return xa_air_ra_t_vregs(
      al_tail(specs),
      al_fx_add(i, int64_t{1}),
      al_cons(xa_air_ra_mk_vreg(i, al_head(al_head(specs)), al_tail(al_head(specs))), acc)
    );
  }
}

/// Test helper copying an `ra-result` vector with slot `idx` replaced by `val` for negative-checker tests.
// local
[[nodiscard]] AlVal xa_air_ra_t_res_set_loop(auto r, auto idx, auto val, auto i, auto n, auto acc) {
  if (i >= n) {
    return xa_air_list_to_vec(al_reverse(acc));
  } else {
    return xa_air_ra_t_res_set_loop(
      r,
      idx,
      val,
      al_fx_add(i, int64_t{1}),
      n,
      al_cons(al_if((i == idx), [&]() { return val; }, [&]() { return al_vec_ref(r, i); }), acc)
    );
  }
}

/// Returns a copy of `ra-result` with slot `idx` replaced by `val` (preserving optional slot 17).
// local
[[nodiscard]] AlVal xa_air_ra_t_res_with(auto r, auto idx, auto val) {
  return xa_air_ra_t_res_set_loop(r, idx, val, int64_t{0}, al_len(r), nullptr);
}

/// Self-test suite verifying arena-CFG conflict detection (unreachable catch-enter, normal edge to snapshotted
/// handler in both BFS orders, same-block catch+branch into handler, exact target block reporting) and post-`h.catch.exit`
/// arena-exit root scrubbing across x86-64 and AArch64 (both full and fast allocators).
[[nodiscard]] AlVal xa_air_ra_arena_audit_tests(auto tx64, auto ta64) {
  const auto vregs = xa_air_ra_t_vregs(
    al_list(
      al_cons("av0", "val"),
      al_cons("av1", "val"),
      al_cons("av2", "val"),
      al_cons("av3", "val")
    ),
    int64_t{0},
    nullptr
  );
  const auto br = xa_air_ra_t_mi("br", nullptr, nullptr, int64_t{0});
  const auto ae_jmp = al_list(
    xa_air_ra_t_mi("h.arena.enter", nullptr, nullptr, int64_t{16}),
    xa_air_ra_t_mi("jump", nullptr, nullptr, int64_t{0})
  );
  const auto m_dead_ce = xa_air_ra_mk_mfn(
    "audit_dead_ce",
    vregs,
    xa_air_list_to_vec(
      al_list(
        xa_air_ra_mk_mblk(
          int64_t{0},
          "entry",
          nullptr,
          nullptr,
          al_list(br),
          al_list(int64_t{1}, int64_t{2}),
          nullptr
        ),
        xa_air_ra_mk_mblk(
          int64_t{1},
          "left",
          nullptr,
          nullptr,
          ae_jmp,
          al_list(int64_t{3}),
          nullptr
        ),
        xa_air_ra_mk_mblk(
          int64_t{2},
          "right",
          nullptr,
          nullptr,
          ae_jmp,
          al_list(int64_t{3}),
          nullptr
        ),
        xa_air_ra_mk_mblk_h(
          int64_t{3},
          "hjoin",
          nullptr,
          true,
          nullptr,
          al_list(
            xa_air_ra_t_mi("h.arena.exit", al_list(int64_t{0}), al_list(int64_t{1}), int64_t{33}),
            xa_air_ra_t_mi("ret", al_list(int64_t{1}), nullptr, int64_t{0})
          ),
          nullptr,
          nullptr
        ),
        xa_air_ra_mk_mblk_hn(
          int64_t{4},
          "dead_ce",
          nullptr,
          nullptr,
          nullptr,
          al_list(
            xa_air_ra_t_mi("h.catch.enter", nullptr, nullptr, int64_t{64}),
            xa_air_ra_t_mi("ret", nullptr, nullptr, int64_t{0})
          ),
          al_list(int64_t{3}),
          nullptr,
          nullptr,
          al_list(al_cons(int64_t{0}, int64_t{3}))
        )
      )
    ),
    true,
    true,
    nullptr
  );
  const auto dead_ce_bid = al_nth(int64_t{2}, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(m_dead_ce)));
  const auto b_ce = xa_air_ra_mk_mblk_hn(
    int64_t{1},
    "ce_blk",
    nullptr,
    nullptr,
    nullptr,
    al_list(
      xa_air_ra_t_mi("h.catch.enter", nullptr, nullptr, int64_t{64}),
      xa_air_ra_t_mi("call", nullptr, al_list(int64_t{0}), int64_t{3}),
      xa_air_ra_t_mi("h.catch.exit", nullptr, nullptr, int64_t{128}),
      xa_air_ra_t_mi("ret", al_list(int64_t{0}), nullptr, int64_t{0})
    ),
    al_list(int64_t{3}),
    nullptr,
    nullptr,
    al_list(al_cons(int64_t{0}, int64_t{3}))
  );
  const auto b_bad = xa_air_ra_mk_mblk(
    int64_t{2},
    "bad_norm",
    nullptr,
    nullptr,
    ae_jmp,
    al_list(int64_t{3}),
    nullptr
  );
  const auto b_hnd = xa_air_ra_mk_mblk_h(
    int64_t{3},
    "hblk",
    nullptr,
    true,
    nullptr,
    al_list(xa_air_ra_t_mi("ret", nullptr, nullptr, int64_t{0})),
    nullptr,
    nullptr
  );
  const auto m_ord12 = xa_air_ra_mk_mfn(
    "audit_ord12",
    vregs,
    xa_air_list_to_vec(
      al_list(
        xa_air_ra_mk_mblk(
          int64_t{0},
          "entry",
          nullptr,
          nullptr,
          al_list(br),
          al_list(int64_t{1}, int64_t{2}),
          nullptr
        ),
        b_ce,
        b_bad,
        b_hnd
      )
    ),
    true,
    true,
    nullptr
  );
  const auto m_ord21 = xa_air_ra_mk_mfn(
    "audit_ord21",
    vregs,
    xa_air_list_to_vec(
      al_list(
        xa_air_ra_mk_mblk(
          int64_t{0},
          "entry",
          nullptr,
          nullptr,
          al_list(br),
          al_list(int64_t{2}, int64_t{1}),
          nullptr
        ),
        b_ce,
        b_bad,
        b_hnd
      )
    ),
    true,
    true,
    nullptr
  );
  const auto ord12_bid = al_nth(int64_t{2}, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(m_ord12)));
  const auto ord21_bid = al_nth(int64_t{2}, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(m_ord21)));
  const auto air_norm = "(func audit_inner_norm ((c b1)) -> (val)\n                      (attrs (effects alloc trap) (caps))\n                      (block entry ((c b1))\n                        (h.catch.enter (blk hblk))\n                        (h.arena.enter)\n                        (br c nout hblk))\n                      (block nout ()\n                        (= x (h.const (i 1)))\n                        (= ev (h.arena.exit x))\n                        (h.catch.exit)\n                        (ret ev))\n                      (block hblk () (attrs handler)\n                        (= r (h.const (i 2)))\n                        (ret r)))";
  const auto air_jump = "(func audit_jump_to_h ((c b1)) -> (val)\n                      (attrs (effects alloc trap) (caps))\n                      (block entry ((c b1))\n                        (br c ce_blk bad_jmp))\n                      (block ce_blk ()\n                        (h.catch.enter (blk hblk))\n                        (= x (h.const (i 1)))\n                        (h.catch.exit)\n                        (ret x))\n                      (block bad_jmp ()\n                        (h.arena.enter)\n                        (= y (h.const (i 2)))\n                        (jump hblk))\n                      (block hblk () (attrs handler)\n                        (= r (h.const (i 3)))\n                        (ret r)))";
  const auto m_norm = xa_air_ra_from_air_fn(
    al_tail(xa_air_parse_func(al_head(xa_std_parse_lisp(air_norm)))),
    tx64
  );
  const auto m_jump = xa_air_ra_from_air_fn(
    al_tail(xa_air_parse_func(al_head(xa_std_parse_lisp(air_jump)))),
    tx64
  );
  const auto norm_bid = al_nth(int64_t{2}, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(m_norm)));
  const auto jump_bid = al_nth(int64_t{2}, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(m_jump)));
  const auto chk_norm = xa_air_ra_check_result(m_norm, tx64, nullptr);
  const auto chk_jump = xa_air_ra_check_result(m_jump, tx64, nullptr);
  const auto air_ce_ae = "(func audit_ce_then_ae ((x val)) -> (val)\n                       (attrs (effects read write alloc move hp trap div sync) (caps dyn))\n                       (block entry ((x val))\n                         (h.arena.enter)\n                         (= (p0 ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) p0 (i 8) x)\n                         (l.store (type val) p0 (i 16) x)\n                         (= (v0 val) (l.tag p0 (i 1)))\n                         (h.catch.enter (blk hblk))\n                         (= (v1 val) (call.clo x v0))\n                         (h.catch.exit)\n                         (= (v2 val) (h.arena.exit v1))\n                         (= (p3 ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) p3 (i 8) v2)\n                         (l.store (type val) p3 (i 16) v2)\n                         (= (v3 val) (l.tag p3 (i 1)))\n                         (ret v3))\n                       (block hblk () (attrs handler)\n                         (= (pr ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) pr (i 8) v0)\n                         (l.store (type val) pr (i 16) v0)\n                         (= (r0 val) (l.tag pr (i 1)))\n                         (= (r1 val) (h.arena.exit r0))\n                         (ret r1)))";
  const auto af_ca = al_tail(xa_air_parse_func(al_head(xa_std_parse_lisp(air_ce_ae))));
  const auto mx_ca = xa_air_ra_from_air_fn(af_ca, tx64);
  const auto ma_ca = xa_air_ra_from_air_fn(af_ca, ta64);
  const auto rx_f = xa_air_ra_allocate(mx_ca, tx64);
  const auto rx_q = xa_air_ra_allocate_fast(mx_ca, tx64);
  const auto ra_f = xa_air_ra_allocate(ma_ca, ta64);
  const auto ra_q = xa_air_ra_allocate_fast(ma_ca, ta64);
  const auto aex_f = al_head(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(rx_f)));
  const auto aex_q = al_head(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(rx_q)));
  const auto aea_f = al_head(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(ra_f)));
  const auto aea_q = al_head(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(ra_q)));
  const auto sp0 = xa_air_ra_res_scrub_plan(rx_f);
  const auto bad_rx = xa_air_ra_t_res_with(
    rx_f,
    int64_t{12},
    al_cons(al_list(al_nth(int64_t{0}, al_head(sp0)), nullptr), al_tail(sp0))
  );
  return al_and(
    al_equal(dead_ce_bid, int64_t{3}),
    [&]() -> AlVal {
      return al_and(
        al_equal(ord12_bid, int64_t{3}),
        [&]() -> AlVal {
          return al_and(
            al_equal(ord21_bid, int64_t{3}),
            [&]() -> AlVal {
              return al_and(
                al_equal(norm_bid, int64_t{2}),
                [&]() -> AlVal {
                  return al_and(
                    al_equal(jump_bid, int64_t{3}),
                    [&]() -> AlVal {
                      return al_and(
                        al_is_null(al_nth(int64_t{0}, chk_norm)),
                        [&]() -> AlVal {
                          return al_and(
                            al_is_null(al_nth(int64_t{0}, chk_jump)),
                            [&]() -> AlVal {
                              return al_and(
                                al_head(xa_air_verify_fn(af_ca, nullptr, AlMap{})),
                                [&]() -> AlVal {
                                  return al_and(
                                    al_nth(int64_t{0}, xa_air_ra_check_result(mx_ca, tx64, rx_f)),
                                    [&]() -> AlVal {
                                      return al_and(
                                        al_nth(int64_t{0}, xa_air_ra_check_result(mx_ca, tx64, rx_q)),
                                        [&]() -> AlVal {
                                          return al_and(
                                            al_nth(int64_t{0}, xa_air_ra_check_result(ma_ca, ta64, ra_f)),
                                            [&]() -> AlVal {
                                              return al_and(
                                                al_nth(int64_t{0}, xa_air_ra_check_result(ma_ca, ta64, ra_q)),
                                                [&]() -> AlVal {
                                                  return al_and(
                                                    al_is_null(al_nth(int64_t{0}, xa_air_ra_check_result(mx_ca, tx64, bad_rx))),
                                                    [&]() -> AlVal {
                                                      return al_and(
                                                        xa_air_ra_ae_scrubs_p(rx_f, aex_f, al_list(int64_t{2}, int64_t{3})),
                                                        [&]() -> AlVal {
                                                          return al_and(
                                                            xa_air_ra_ae_scrubs_p(rx_q, aex_q, al_list(int64_t{2}, int64_t{3})),
                                                            [&]() -> AlVal {
                                                              return al_and(
                                                                xa_air_ra_ae_scrubs_p(ra_f, aea_f, al_list(int64_t{2}, int64_t{3})),
                                                                [&]() -> AlVal {
                                                                  return xa_air_ra_ae_scrubs_p(ra_q, aea_q, al_list(int64_t{2}, int64_t{3}));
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
            }
          );
        }
      );
    }
  );
}

/// Bench-suite group 1: hardened parallel-copy resolution (cycles, slot swaps, SIMD/FP partitioning, rejected
/// inputs); returns the six pass flags `(pc1 pc2 pc3 simd-fp tmp-err dup-err)`.
// local
[[nodiscard]] AlVal xa_air_ra_bs_parcopy() {
  const auto pc1 = xa_air_ra_sim_parcopy_check_p(
    al_list(
      al_cons("rax", "rbx"),
      al_cons("rbx", "rax"),
      al_cons("rcx", "rax"),
      al_cons("rdx", "rdx")
    ),
    "r11"
  );
  const auto pc2 = xa_air_ra_sim_parcopy_check_p(
    al_list(
      al_cons("x0", "x1"),
      al_cons("x1", "x2"),
      al_cons("x2", "x0"),
      al_cons(al_list(al_sym("gc-slot"), int64_t{0}), al_list(al_sym("gc-slot"), int64_t{1})),
      al_cons(al_list(al_sym("gc-slot"), int64_t{1}), al_list(al_sym("gc-slot"), int64_t{0}))
    ),
    "x16"
  );
  const auto pc3 = xa_air_ra_sim_parcopy_check_p(
    al_list(
      al_cons(al_list(al_sym("gc-slot"), int64_t{0}), al_list(al_sym("gc-slot"), int64_t{1})),
      al_cons(al_list(al_sym("gc-slot"), int64_t{1}), al_list(al_sym("gc-slot"), int64_t{0})),
      al_cons("xmm0", "xmm1"),
      al_cons("xmm1", "xmm0"),
      al_cons(al_list(al_sym("simd-slot"), int64_t{0}), al_list(al_sym("simd-slot"), int64_t{1})),
      al_cons(al_list(al_sym("simd-slot"), int64_t{1}), al_list(al_sym("simd-slot"), int64_t{0}))
    ),
    "r11"
  );
  const auto pc_a64_simd_fp_movs = xa_air_ra_resolve_parcopy(
    al_list(al_cons(al_list(al_sym("simd-slot"), int64_t{0}), "d0"), al_cons("d0", "d1")),
    "x16"
  );
  const auto pc_a64_simd_fp_ok = al_and(
    al_equal(pc_a64_simd_fp_movs, al_list(
      al_list(al_sym("mov"), al_list(al_sym("simd-slot"), int64_t{0}), "d0"),
      al_list(al_sym("mov"), "d0", "d1")
    )),
    [&]() -> AlVal {
      return al_and(
        xa_air_ra_sim_parcopy_check_p(
          al_list(
            al_cons(al_list(al_sym("simd-slot"), int64_t{0}), "d0"),
            al_cons("d0", "d1"),
            al_cons("d1", "d0")
          ),
          "x16"
        ),
        [&]() -> AlVal {
          return al_and(
            xa_air_ra_sim_parcopy_check_p(
              al_list(
                al_cons("d0", al_list(al_sym("raw-slot"), int64_t{0})),
                al_cons(al_list(al_sym("raw-slot"), int64_t{0}), al_list(al_sym("raw-slot"), int64_t{1}))
              ),
              "x16"
            ),
            [&]() -> AlVal {
              return al_equal(xa_air_ra_resolve_parcopy(
                al_list(
                  al_cons(al_list(al_sym("simd-slot"), int64_t{0}), "xmm0"),
                  al_cons("xmm0", "xmm1")
                ),
                "r11"
              ), al_list(
                al_list(al_sym("mov"), al_list(al_sym("simd-slot"), int64_t{0}), "xmm0"),
                al_list(al_sym("mov"), "xmm0", "xmm1")
              ));
            }
          );
        }
      );
    }
  );
  const auto pc_err_tmp = al_eq(al_head(xa_air_ra_resolve_parcopy(al_list(al_cons("rax", "r11")), "r11")), al_sym("err"));
  const auto pc_err_dup = al_eq(al_head(xa_air_ra_resolve_parcopy(al_list(al_cons("rax", "rbx"), al_cons("rax", "rcx")), "r11")), al_sym("err"));
  return al_list(pc1, pc2, pc3, pc_a64_simd_fp_ok, pc_err_tmp, pc_err_dup);
}

/// Bench-suite groups 2 and 7: allocates the AIR-bridged `sum_loop` on both targets and checks that a forged R1
/// violation is caught; returns `(bench-x64 bench-a64 neg-check)`.
// local
[[nodiscard]] AlVal xa_air_ra_bs_air_bridge(auto tx64, auto ta64) {
  const auto air_src = "(func sum_loop ((xs val) (acc val)) -> (val)\n                     (attrs (effects alloc trap) (caps))\n                     (block entry ((xs val) (acc val))\n                       (= c (h.null? xs))\n                       (br c (done) (step)))\n                     (block done ()\n                       (ret acc))\n                     (block step ()\n                       (= hd (h.car xs))\n                       (= tl (h.cdr xs))\n                       (= s (h.add acc hd))\n                       (jump entry tl s)))";
  const auto air_fn = al_tail(xa_air_parse_func(al_head(xa_std_parse_lisp(air_src))));
  const auto mfn_x64 = xa_air_ra_from_air_fn(air_fn, tx64);
  const auto mfn_a64 = xa_air_ra_from_air_fn(air_fn, ta64);
  const auto b_air_x64 = xa_air_ra_bench_run(mfn_x64, tx64);
  const auto b_air_a64 = xa_air_ra_bench_run(mfn_a64, ta64);
  const auto r_x64 = xa_air_ra_allocate(mfn_x64, tx64);
  [[maybe_unused]] const auto _x_th_1 = xa_air_ra_t_res_with(
    r_x64,
    int64_t{3},
    al_put(xa_air_ra_res_loc_map(r_x64), int64_t{1}, "rax")
  );
  [[maybe_unused]] const auto _x_th_2 = xa_air_ra_check_result(mfn_x64, tx64, _x_th_1);
  return al_list(b_air_x64, b_air_a64, _x_th_2);
}

/// Bench-suite group 3: nested arenas with a cold inner block must scrub only the inner-arena value at the first
/// exit, under both the full and the fast allocator.
// local
[[nodiscard]] AlVal xa_air_ra_bs_arena_nested(auto tx64) {
  const auto avregs = xa_air_ra_t_vregs(
    al_list(
      al_cons("v_outer", "val"),
      al_cons("v_a1", "val"),
      al_cons("v_a2_cold", "val"),
      al_cons("v_res2", "val"),
      al_cons("v_res1", "val")
    ),
    int64_t{0},
    nullptr
  );
  const auto ab0 = xa_air_ra_mk_mblk(
    int64_t{0},
    "entry",
    nullptr,
    al_list(int64_t{0}),
    al_list(
      xa_air_ra_t_mi("h.arena.enter", nullptr, nullptr, int64_t{16}),
      xa_air_ra_t_mi("h.cons", al_list(int64_t{0}), al_list(int64_t{1}), int64_t{1}),
      xa_air_ra_t_mi("h.arena.enter", nullptr, nullptr, int64_t{16}),
      xa_air_ra_t_mi("br", al_list(int64_t{1}), nullptr, int64_t{0})
    ),
    al_list(int64_t{2}, int64_t{1}),
    nullptr
  );
  const auto ab1 = xa_air_ra_mk_mblk(
    int64_t{1},
    "inner_cold",
    true,
    nullptr,
    al_list(
      xa_air_ra_t_mi("h.cons", al_list(int64_t{1}), al_list(int64_t{2}), int64_t{1}),
      xa_air_ra_t_mi("call", nullptr, nullptr, int64_t{3}),
      xa_air_ra_t_mi("h.car", al_list(int64_t{2}), nullptr, int64_t{0}),
      xa_air_ra_t_mi("jump", nullptr, nullptr, int64_t{0})
    ),
    al_list(int64_t{2}),
    nullptr
  );
  const auto ab2 = xa_air_ra_mk_mblk(
    int64_t{2},
    "exits",
    nullptr,
    nullptr,
    al_list(
      xa_air_ra_t_mi("h.arena.exit", al_list(int64_t{1}), al_list(int64_t{3}), int64_t{33}),
      xa_air_ra_t_mi("h.arena.exit", al_list(int64_t{3}), al_list(int64_t{4}), int64_t{33}),
      xa_air_ra_t_mi(
        "h.cons",
        al_list(int64_t{0}, int64_t{4}),
        al_list(int64_t{4}),
        int64_t{1}
      ),
      xa_air_ra_t_mi("ret", al_list(int64_t{0}, int64_t{4}), nullptr, int64_t{0})
    ),
    nullptr,
    nullptr
  );
  const auto amfn = xa_air_ra_mk_mfn(
    "nested_arena_cold",
    avregs,
    xa_air_list_to_vec(al_list(ab0, ab1, ab2)),
    true,
    nullptr,
    nullptr
  );
  const auto ar_x64 = xa_air_ra_allocate(amfn, tx64);
  const auto ac_x64 = xa_air_ra_check_result(amfn, tx64, ar_x64);
  const auto ar_fast = xa_air_ra_allocate_fast(amfn, tx64);
  const auto ac_fast = xa_air_ra_check_result(amfn, tx64, ar_fast);
  const auto v2_loc = al_get(xa_air_ra_res_loc_map(ar_x64), int64_t{2});
  const auto v0_loc = al_get(xa_air_ra_res_loc_map(ar_x64), int64_t{0});
  const auto v1_loc = al_get(xa_air_ra_res_loc_map(ar_x64), int64_t{1});
  const auto ae0_scrubs = al_nth(int64_t{1}, al_nth(int64_t{0}, xa_air_ra_res_scrub_plan(ar_x64)));
  const auto arena_nested_ok = al_and(
    al_nth(int64_t{0}, ac_x64),
    [&]() -> AlVal {
      return al_and(
        al_nth(int64_t{0}, ac_fast),
        [&]() -> AlVal {
          return al_and(
            xa_air_ra_in_list_p(v2_loc, ae0_scrubs),
            [&]() -> AlVal {
              return ((!(al_truthy(xa_air_ra_in_list_p(v0_loc, ae0_scrubs)))) &&
                (!(al_truthy(xa_air_ra_in_list_p(v1_loc, ae0_scrubs)))));
            }
          );
        }
      );
    }
  );
  return arena_nested_ok;
}

/// Bench-suite group 3b: arena-born values defined in a catch handler are scrubbed at the outer exit (with and
/// without a catch-enter snapshot), and a region-stack mismatch at a join is refused.
// local
[[nodiscard]] AlVal xa_air_ra_bs_arena_handler(auto tx64, auto ta64) {
  const auto hvregs = xa_air_ra_t_vregs(
    al_list(
      al_cons("hv0", "val"),
      al_cons("hv_in", "val"),
      al_cons("hvd", "val"),
      al_cons("hv_t", "val"),
      al_cons("hv_h", "val"),
      al_cons("hv_c", "val"),
      al_cons("hv_e", "val")
    ),
    int64_t{0},
    nullptr
  );
  const auto hb0_insts = al_list(
    xa_air_ra_t_mi("h.arena.enter", nullptr, nullptr, int64_t{16}),
    xa_air_ra_t_mi("call", nullptr, al_list(int64_t{0}), int64_t{3}),
    xa_air_ra_t_mi("h.catch.enter", nullptr, nullptr, int64_t{64}),
    xa_air_ra_t_mi("call", nullptr, al_list(int64_t{5}), int64_t{3}),
    xa_air_ra_t_mi("call", al_list(int64_t{0}, int64_t{5}), al_list(int64_t{1}), int64_t{3}),
    xa_air_ra_t_mi("br", al_list(int64_t{1}), nullptr, int64_t{0})
  );
  const auto hb1 = xa_air_ra_mk_mblk_h(
    int64_t{1},
    "hblk",
    nullptr,
    true,
    al_list(int64_t{4}),
    al_list(
      xa_air_ra_t_mi("call", nullptr, al_list(int64_t{2}), int64_t{3}),
      xa_air_ra_t_mi("call", al_list(int64_t{4}), al_list(int64_t{3}), int64_t{3}),
      xa_air_ra_t_mi("call", al_list(int64_t{2}, int64_t{3}), al_list(int64_t{1}), int64_t{3}),
      xa_air_ra_t_mi("jump", al_list(int64_t{1}), nullptr, int64_t{0})
    ),
    al_list(int64_t{2}),
    nullptr
  );
  const auto hb2 = xa_air_ra_mk_mblk(
    int64_t{2},
    "join",
    nullptr,
    al_list(int64_t{1}),
    al_list(
      xa_air_ra_t_mi("h.arena.exit", al_list(int64_t{1}), al_list(int64_t{6}), int64_t{33}),
      xa_air_ra_t_mi("ret", al_list(int64_t{6}), nullptr, int64_t{0})
    ),
    nullptr,
    nullptr
  );
  const auto hmfn_ce = xa_air_ra_mk_mfn(
    "arena_handler_def_ce",
    hvregs,
    xa_air_list_to_vec(
      al_list(
        xa_air_ra_mk_mblk_hn(
          int64_t{0},
          "entry",
          nullptr,
          nullptr,
          nullptr,
          hb0_insts,
          al_list(int64_t{1}, int64_t{2}),
          al_list(int64_t{2}),
          nullptr,
          al_list(al_cons(int64_t{2}, int64_t{1}))
        ),
        hb1,
        hb2
      )
    ),
    true,
    true,
    nullptr
  );
  const auto hmfn_no = xa_air_ra_mk_mfn(
    "arena_handler_def_no_ce",
    hvregs,
    xa_air_list_to_vec(
      al_list(
        xa_air_ra_mk_mblk_h(
          int64_t{0},
          "entry",
          nullptr,
          nullptr,
          nullptr,
          hb0_insts,
          al_list(int64_t{1}, int64_t{2}),
          nullptr
        ),
        hb1,
        hb2
      )
    ),
    true,
    true,
    nullptr
  );
  const auto hr_ce = xa_air_ra_allocate(hmfn_ce, tx64);
  const auto hr_no = xa_air_ra_allocate(hmfn_no, tx64);
  const auto hae_ce = xa_air_ra_ae_with_rid(
    xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(hr_ce)),
    int64_t{1}
  );
  const auto hae_no = xa_air_ra_ae_with_rid(
    xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(hr_no)),
    int64_t{1}
  );
  const auto arena_handler_ok = al_and(
    al_nth(int64_t{0}, xa_air_ra_check_result(hmfn_ce, tx64, hr_ce)),
    [&]() -> AlVal {
      return al_and(
        al_nth(int64_t{0}, xa_air_ra_check_result(hmfn_no, tx64, hr_no)),
        [&]() -> AlVal {
          return al_and(
            (!al_is_null(hae_ce)),
            [&]() -> AlVal {
              return al_and(
                (!al_is_null(hae_no)),
                [&]() -> AlVal {
                  return al_and(
                    xa_air_ra_ae_scrubs_p(hr_ce, hae_ce, al_list(int64_t{0}, int64_t{2})),
                    [&]() -> AlVal {
                      return al_and(
                        xa_air_ra_ae_scrubs_p(hr_no, hae_no, al_list(int64_t{0}, int64_t{2})),
                        [&]() -> AlVal {
                          return al_and(
                            al_is_null(al_nth(int64_t{2}, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(hmfn_ce)))),
                            [&]() -> AlVal {
                              return al_and(
                                al_is_null(al_nth(int64_t{2}, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(hmfn_no)))),
                                [&]() -> AlVal {
                                  return al_and(
                                    al_equal(al_nth(int64_t{2}, xa_air_ra_arena_cfg_probe(
                                      xa_air_list_to_vec(
                                        al_list(
                                          xa_air_ra_mk_mblk(
                                            int64_t{0},
                                            "entry",
                                            nullptr,
                                            nullptr,
                                            al_list(xa_air_ra_mk_minst("br", nullptr, nullptr, nullptr, int64_t{0})),
                                            al_list(int64_t{1}, int64_t{2}),
                                            nullptr
                                          ),
                                          xa_air_ra_mk_mblk(
                                            int64_t{1},
                                            "left",
                                            nullptr,
                                            nullptr,
                                            al_list(
                                              xa_air_ra_mk_minst("h.arena.enter", nullptr, nullptr, nullptr, int64_t{16}),
                                              xa_air_ra_mk_minst("jump", nullptr, nullptr, nullptr, int64_t{0})
                                            ),
                                            al_list(int64_t{3}),
                                            nullptr
                                          ),
                                          xa_air_ra_mk_mblk(
                                            int64_t{2},
                                            "right",
                                            nullptr,
                                            nullptr,
                                            al_list(
                                              xa_air_ra_mk_minst("h.arena.enter", nullptr, nullptr, nullptr, int64_t{16}),
                                              xa_air_ra_mk_minst("jump", nullptr, nullptr, nullptr, int64_t{0})
                                            ),
                                            al_list(int64_t{3}),
                                            nullptr
                                          ),
                                          xa_air_ra_mk_mblk(
                                            int64_t{3},
                                            "join",
                                            nullptr,
                                            al_list(int64_t{1}),
                                            al_list(
                                              xa_air_ra_mk_minst(
                                                "h.arena.exit",
                                                al_list(xa_air_ra_mk_use(int64_t{1}, al_sym("any"))),
                                                al_list(xa_air_ra_mk_def(int64_t{6}, al_sym("any"))),
                                                nullptr,
                                                int64_t{33}
                                              ),
                                              xa_air_ra_mk_minst(
                                                "ret",
                                                al_list(xa_air_ra_mk_use(int64_t{6}, al_sym("any"))),
                                                nullptr,
                                                nullptr,
                                                int64_t{0}
                                              )
                                            ),
                                            nullptr,
                                            nullptr
                                          )
                                        )
                                      )
                                    )), int64_t{3}),
                                    [&]() -> AlVal {
                                      return xa_air_ra_arena_audit_tests(tx64, ta64);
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
  return arena_handler_ok;
}

/// Bench-suite group 3c: normal edges into a snapshot-seeded handler are refused while unwind edges are accepted.
// local
[[nodiscard]] AlVal xa_air_ra_bs_arena_edge(auto tx64, auto ta64) {
  const auto arena_edge_ok = al_and(
    xa_air_ra_arena_edge_refused_p("diamond", tx64),
    [&]() -> AlVal {
      return al_and(
        xa_air_ra_arena_edge_refused_p("loop", tx64),
        [&]() -> AlVal {
          return al_and(
            xa_air_ra_arena_edge_refused_p("open", ta64),
            [&]() -> AlVal {
              return al_and(
                xa_air_ra_arena_edge_refused_p("reenter", tx64),
                [&]() -> AlVal {
                  return al_and(
                    xa_air_ra_arena_edge_refused_p("unreached", ta64),
                    [&]() -> AlVal {
                      return al_and(
                        xa_air_ra_arena_edge_refused_p("m3", tx64),
                        [&]() -> AlVal {
                          return al_and(
                            xa_air_ra_arena_edge_refused_p("m4", ta64),
                            [&]() -> AlVal {
                              return (al_equal(xa_air_ra_arena_edge_air_blame("m5", tx64), int64_t{2}) &&
                                al_equal(xa_air_ra_arena_edge_air_blame("m5", ta64), int64_t{2}) &&
                                al_is_null(xa_air_ra_arena_edge_air_blame("m2", tx64)) &&
                                al_equal(xa_air_ra_arena_edge_refusal("closed"), al_list(true, nullptr)) &&
                                al_equal(xa_air_ra_arena_edge_refusal("fast-closed"), al_list(true, nullptr)) &&
                                al_equal(xa_air_ra_arena_edge_refusal("a64-closed"), al_list(true, nullptr)) &&
                                al_equal(xa_air_ra_arena_edge_refusal("m1"), al_list(true, nullptr)) &&
                                al_equal(xa_air_ra_arena_edge_refusal("fast-m2"), al_list(true, nullptr)) &&
                                al_equal(xa_air_ra_arena_edge_refusal("air-m1"), al_list(true, nullptr)) &&
                                al_equal(xa_air_ra_arena_edge_refusal("a64-air-m2"), al_list(true, nullptr)));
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
  return arena_edge_ok;
}

/// Bench-suite group 4: a catch handler with non-parameter live-ins saves every callee-saved register and spills
/// the handler live-in, on both targets and the fast allocator.
// local
[[nodiscard]] AlVal xa_air_ra_bs_catch(auto tx64, auto ta64) {
  const auto air_catch = "(func catch_test ((x val) (n i64)) -> (val)\n                       (attrs (effects alloc trap) (caps))\n                       (block entry ((x val) (n i64))\n                         (h.catch.enter (blk hblk))\n                         (= (sh i64) (l.shl (i 1) n))\n                         (= y (call.clo x sh))\n                         (h.catch.exit)\n                         (ret y))\n                       (block hblk () (attrs handler)\n                         (= r (h.cons x x))\n                         (ret r)))";
  const auto af_catch = al_tail(xa_air_parse_func(al_head(xa_std_parse_lisp(air_catch))));
  const auto mc_x64 = xa_air_ra_from_air_fn(af_catch, tx64);
  const auto mc_a64 = xa_air_ra_from_air_fn(af_catch, ta64);
  const auto rc_x64 = xa_air_ra_allocate(mc_x64, tx64);
  const auto rc_a64 = xa_air_ra_allocate(mc_a64, ta64);
  const auto rc_fast = xa_air_ra_allocate_fast(mc_x64, tx64);
  const auto cc_x64 = xa_air_ra_check_result(mc_x64, tx64, rc_x64);
  const auto cc_a64 = xa_air_ra_check_result(mc_a64, ta64, rc_a64);
  const auto cc_fast = xa_air_ra_check_result(mc_x64, tx64, rc_fast);
  const auto catch_ok = al_and(
    al_nth(int64_t{0}, cc_x64),
    [&]() -> AlVal {
      return al_and(
        al_nth(int64_t{0}, cc_a64),
        [&]() -> AlVal {
          return al_and(
            al_nth(int64_t{0}, cc_fast),
            [&]() -> AlVal {
              return al_and(
                xa_air_ra_res_counted_p(rc_x64),
                [&]() -> AlVal {
                  return al_and(
                    (xa_list_len(xa_air_ra_res_saved_roots(rc_a64)) == int64_t{4}),
                    [&]() -> AlVal {
                      return al_and(
                        (xa_list_len(xa_air_ra_res_saved_rawsave(rc_a64)) == int64_t{3}),
                        [&]() -> AlVal {
                          return al_and(
                            (xa_list_len(xa_air_ra_res_saved_fpsave(rc_a64)) == int64_t{8}),
                            [&]() -> AlVal {
                              return xa_air_ra_gc_slot_p(al_get(xa_air_ra_res_loc_map(rc_x64), int64_t{0}));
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
  return catch_ok;
}

/// Bench-suite group 5: raw values live across a non-call safepoint spill to raw slots on x86-64.
// local
[[nodiscard]] AlVal xa_air_ra_bs_raw_sp(auto tx64, auto ta64) {
  const auto lvregs = xa_air_list_to_vec(
    al_list(
      xa_air_ra_mk_vreg(int64_t{0}, "a", "val"),
      xa_air_ra_mk_vreg(int64_t{1}, "b", "i64"),
      xa_air_ra_mk_vreg(int64_t{2}, "c", "f64")
    )
  );
  const auto linsts = xa_air_list_to_vec(
    al_list(
      xa_air_ra_mk_minst(
        "h.cons",
        al_list(xa_air_ra_mk_use(int64_t{0}, al_sym("any"))),
        al_list(xa_air_ra_mk_def(int64_t{0}, al_sym("any"))),
        nullptr,
        int64_t{1}
      ),
      xa_air_ra_mk_minst(
        "ret",
        al_list(
          xa_air_ra_mk_use(int64_t{0}, al_sym("any")),
          xa_air_ra_mk_use(int64_t{1}, al_sym("any")),
          xa_air_ra_mk_use(int64_t{2}, al_sym("fp"))
        ),
        nullptr,
        nullptr,
        int64_t{0}
      )
    )
  );
  const auto raw_sp_mfn = xa_air_ra_mk_mfn(
    "raw_across_sp",
    lvregs,
    xa_air_list_to_vec(
      al_list(
        xa_air_ra_mk_mblk(
          int64_t{0},
          "entry",
          nullptr,
          al_list(int64_t{0}, int64_t{1}, int64_t{2}),
          linsts,
          nullptr,
          nullptr
        )
      )
    ),
    true,
    nullptr,
    nullptr
  );
  const auto rsp_x64 = xa_air_ra_allocate(raw_sp_mfn, tx64);
  const auto rsp_a64 = xa_air_ra_allocate(raw_sp_mfn, ta64);
  const auto raw_sp_ok = al_and(
    al_nth(int64_t{0}, xa_air_ra_check_result(raw_sp_mfn, tx64, rsp_x64)),
    [&]() -> AlVal {
      return al_and(
        al_nth(int64_t{0}, xa_air_ra_check_result(raw_sp_mfn, ta64, rsp_a64)),
        [&]() -> AlVal {
          return al_and(
            xa_air_ra_raw_slot_p(al_get(xa_air_ra_res_loc_map(rsp_x64), int64_t{1})),
            [&]() -> AlVal {
              return xa_air_ra_raw_slot_p(al_get(xa_air_ra_res_loc_map(rsp_x64), int64_t{2}));
            }
          );
        }
      );
    }
  );
  return raw_sp_ok;
}

/// Bench-suite group 6: RPO linearization keeps entry first and appends the unreachable block.
// local
[[nodiscard]] AlVal xa_air_ra_bs_rpo() {
  const auto unr_mfn = xa_air_ra_mk_mfn(
    "unreach",
    xa_air_list_to_vec(al_list(xa_air_ra_mk_vreg(int64_t{0}, "v0", "val"))),
    xa_air_list_to_vec(
      al_list(
        xa_air_ra_mk_mblk(
          int64_t{0},
          "entry",
          nullptr,
          al_list(int64_t{0}),
          al_list(xa_air_ra_mk_minst("jump", nullptr, nullptr, nullptr, int64_t{0})),
          al_list(int64_t{2}),
          nullptr
        ),
        xa_air_ra_mk_mblk(
          int64_t{1},
          "dead",
          nullptr,
          nullptr,
          al_list(xa_air_ra_mk_minst("ret", nullptr, nullptr, nullptr, int64_t{0})),
          nullptr,
          nullptr
        ),
        xa_air_ra_mk_mblk(
          int64_t{2},
          "exit",
          nullptr,
          nullptr,
          al_list(
            xa_air_ra_mk_minst(
              "ret",
              al_list(xa_air_ra_mk_use(int64_t{0}, al_sym("any"))),
              nullptr,
              nullptr,
              int64_t{0}
            )
          ),
          nullptr,
          nullptr
        )
      )
    ),
    nullptr,
    nullptr,
    nullptr
  );
  const auto unr_ord = xa_air_ra_rpo_order(unr_mfn);
  const auto rpo_ok = al_equal(unr_ord, al_list(int64_t{0}, int64_t{2}, int64_t{1}));
  return rpo_ok;
}

/// Bench-suite group 8: l.alloca frame scan offsets plus allocation of the alloca function on both targets.
// local
[[nodiscard]] AlVal xa_air_ra_bs_alloca(auto tx64, auto ta64) {
  const auto air_alloca = "(func alloca_test ((n i64)) -> (i64)\n                        (attrs (effects sync) (caps))\n                        (block entry ((n i64))\n                          (= (b0 ptr) (l.alloca (i 24)))\n                          (= (b1 ptr) (l.alloca (i 8)))\n                          (= (a0 i64) (l.ptr.to.i64 b0))\n                          (l.icache.flush a0 n)\n                          (ret a0)))";
  const auto af_alloca = al_tail(xa_air_parse_func(al_head(xa_std_parse_lisp(air_alloca))));
  const auto al_scan = xa_air_ra_scan_allocas(af_alloca);
  const auto al_tot = al_head(al_scan);
  const auto al_m = al_tail(al_scan);
  const auto ma_x64 = xa_air_ra_from_air_fn(af_alloca, tx64);
  const auto ma_a64 = xa_air_ra_from_air_fn(af_alloca, ta64);
  const auto ba_x64 = xa_air_ra_bench_run(ma_x64, tx64);
  const auto ba_a64 = xa_air_ra_bench_run(ma_a64, ta64);
  const auto alloca_ok = al_and(
    (al_tot == int64_t{48}),
    [&]() -> AlVal {
      return al_and(
        al_has(al_m, "b0"),
        [&]() -> AlVal {
          return al_and(
            (al_get(al_m, "b0") == int64_t{0}),
            [&]() -> AlVal {
              return al_and(
                al_has(al_m, "b1"),
                [&]() -> AlVal {
                  return al_and(
                    (al_get(al_m, "b1") == int64_t{32}),
                    [&]() -> AlVal {
                      return al_and(
                        al_nth(int64_t{0}, ba_x64),
                        [&]() -> AlVal {
                          return al_and(
                            al_nth(int64_t{1}, ba_x64),
                            [&]() -> AlVal {
                              return al_and(al_nth(int64_t{0}, ba_a64), [&]() -> AlVal { return al_nth(int64_t{1}, ba_a64); });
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
  return alloca_ok;
}

/// Bench-suite groups 10 and 12: cold tailcall ordering without call-crossing poisoning, then bitmask liveness
/// parity with general liveness; returns `(tailcall-ok liveness-ok)`.
// local
[[nodiscard]] AlVal xa_air_ra_bs_tailcall(auto tx64) {
  const auto air_tcall = "(func tcall_fast ((x i64) (y i64) (cond b1)) -> (i64)\n                       (attrs (effects) (caps))\n                       (block entry ((x i64) (y i64) (cond b1))\n                         (br cond slow fast))\n                       (block slow ()\n                         (tailcall \"rt_slow\" x))\n                       (block fast ()\n                         (= (s i64) (l.add x y))\n                         (ret s)))";
  const auto af_tc = al_tail(xa_air_parse_func(al_head(xa_std_parse_lisp(air_tcall))));
  const auto mtc_x64 = xa_air_ra_from_air_fn(af_tc, tx64);
  const auto rtc_x64 = xa_air_ra_allocate(mtc_x64, tx64);
  const auto ctc_x64 = xa_air_ra_check_result(mtc_x64, tx64, rtc_x64);
  const auto tc_ord = xa_air_ra_res_order(rtc_x64);
  const auto tc_ivs = xa_air_ra_ivinfo_ivs(xa_air_ra_res_ivinfo(rtc_x64));
  const auto tc_ok = al_and(
    al_nth(int64_t{0}, ctc_x64),
    [&]() -> AlVal {
      return (al_equal(tc_ord, al_list(int64_t{0}, int64_t{2}, int64_t{1})) &&
        al_is_null(xa_air_ra_ivinfo_calls(xa_air_ra_res_ivinfo(rtc_x64))) &&
        al_is_null(al_at_c<5>(al_nth(int64_t{1}, tc_ivs))));
    }
  );
  const auto liv_bm = xa_air_ra_liveness(mtc_x64, tc_ord, int64_t{0});
  const auto liv_gen = xa_air_ra_liveness_general(mtc_x64, tc_ord, int64_t{0});
  const auto liv_eq_ok = al_and(
    al_equal(al_nth(int64_t{0}, liv_bm), al_nth(int64_t{0}, liv_gen)),
    [&]() -> AlVal {
      return al_and(
        al_equal(al_nth(int64_t{1}, liv_bm), al_nth(int64_t{1}, liv_gen)),
        [&]() -> AlVal {
          return al_and(
            xa_air_ra_liv_multi_ok_p(int64_t{90}),
            [&]() -> AlVal {
              return xa_air_ra_liv_multi_ok_p(int64_t{180});
            }
          );
        }
      );
    }
  );
  return al_list(tc_ok, liv_eq_ok);
}

/// Bench-suite group 11: a nogc call-crossing raw int gets a callee-saved root register, and the checker rejects
/// the same plan when the frame is counted.
// local
[[nodiscard]] AlVal xa_air_ra_bs_raw_root(auto tx64) {
  const auto ng_vregs = xa_air_list_to_vec(
    al_list(
      xa_air_ra_mk_vreg(int64_t{0}, "a", "i64"),
      xa_air_ra_mk_vreg(int64_t{1}, "b", "i64")
    )
  );
  const auto ng_insts = xa_air_list_to_vec(
    al_list(
      xa_air_ra_mk_minst(
        "call.rt",
        al_list(xa_air_ra_mk_use(int64_t{0}, al_list(al_sym("fixed"), "rdi"))),
        al_list(xa_air_ra_mk_def(int64_t{0}, al_list(al_sym("fixed"), "rax"))),
        xa_air_ra_tgt_all_caller(tx64),
        int64_t{2}
      ),
      xa_air_ra_mk_minst(
        "l.add",
        al_list(
          xa_air_ra_mk_use(int64_t{0}, al_sym("any")),
          xa_air_ra_mk_use(int64_t{1}, al_sym("any"))
        ),
        al_list(xa_air_ra_mk_def(int64_t{0}, al_sym("any"))),
        nullptr,
        int64_t{0}
      ),
      xa_air_ra_mk_minst(
        "ret",
        al_list(xa_air_ra_mk_use(int64_t{0}, al_list(al_sym("fixed"), "rax"))),
        nullptr,
        nullptr,
        int64_t{0}
      )
    )
  );
  const auto ng_mfn = xa_air_ra_mk_mfn(
    "nogc_raw_root",
    ng_vregs,
    xa_air_list_to_vec(
      al_list(
        xa_air_ra_mk_mblk(
          int64_t{0},
          "entry",
          nullptr,
          al_list(int64_t{0}, int64_t{1}),
          ng_insts,
          nullptr,
          nullptr
        )
      )
    ),
    nullptr,
    nullptr,
    nullptr
  );
  const auto rng_x64 = xa_air_ra_allocate(ng_mfn, tx64);
  const auto cng_x64 = xa_air_ra_check_result(ng_mfn, tx64, rng_x64);
  const auto loc_b = al_get(xa_air_ra_res_loc_map(rng_x64), int64_t{1});
  const auto bad_ng_res = std::vector<AlVal>{
    al_sym("ra-result"),
    al_sym("full"),
    "x86-64",
    xa_air_ra_res_loc_map(rng_x64),
    xa_air_ra_res_loc_vec(rng_x64),
    true,
    int64_t{1},
    al_list(al_cons(int64_t{0}, loc_b)),
    nullptr,
    nullptr,
    int64_t{0},
    int64_t{16},
    nullptr,
    nullptr,
    nullptr,
    xa_air_ra_res_order(rng_x64),
    xa_air_ra_res_ivinfo(rng_x64),
  };
  const auto neg_raw_root = xa_air_ra_check_result(ng_mfn, tx64, bad_ng_res);
  const auto raw_root_ok = al_and(
    al_nth(int64_t{0}, cng_x64),
    [&]() -> AlVal {
      return al_and(
        (!al_truthy(xa_air_ra_res_counted_p(rng_x64))),
        [&]() -> AlVal {
          return al_and(
            al_is_str(loc_b),
            [&]() -> AlVal {
              return al_and(
                xa_air_ra_tgt_is_root_p(tx64, loc_b),
                [&]() -> AlVal {
                  return al_and(
                    xa_air_ra_in_list_p(loc_b, xa_air_ra_res_saved_roots(rng_x64)),
                    [&]() -> AlVal {
                      return al_is_null(al_nth(int64_t{0}, neg_raw_root));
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
  return raw_root_ok;
}

/// AArch64 cold-safepoint call fixture (W13-A): a `val`, an `i64` and an `f64` live across one MIR instruction `op`
/// with flags `fl` and clobbers `clobs`, all three consumed after it.
// local
[[nodiscard]] AlVal xa_air_ra_bs_csp_a64_mfn(auto op, auto fl, auto clobs) {
  return xa_air_ra_mk_mfn(
    "csp_a64",
    xa_air_list_to_vec(
      al_list(
        xa_air_ra_mk_vreg(int64_t{0}, "v", "val"),
        xa_air_ra_mk_vreg(int64_t{1}, "n", "i64"),
        xa_air_ra_mk_vreg(int64_t{2}, "d", "f64"),
        xa_air_ra_mk_vreg(int64_t{3}, "r", "val"),
        xa_air_ra_mk_vreg(int64_t{4}, "s", "i64")
      )
    ),
    xa_air_list_to_vec(
      al_list(
        xa_air_ra_mk_mblk(
          int64_t{0},
          "entry",
          true,
          al_list(int64_t{0}, int64_t{1}, int64_t{2}),
          xa_air_list_to_vec(
            al_list(
              xa_air_ra_mk_minst(
                op,
                nullptr,
                al_list(xa_air_ra_mk_def(int64_t{3}, al_list(al_sym("fixed"), "x0"))),
                clobs,
                fl
              ),
              xa_air_ra_mk_minst(
                "l.add",
                al_list(
                  xa_air_ra_mk_use(int64_t{0}, al_sym("any")),
                  xa_air_ra_mk_use(int64_t{1}, al_sym("any")),
                  xa_air_ra_mk_use(int64_t{2}, al_sym("any")),
                  xa_air_ra_mk_use(int64_t{3}, al_sym("any"))
                ),
                al_list(xa_air_ra_mk_def(int64_t{4}, al_sym("any"))),
                nullptr,
                int64_t{0}
              ),
              xa_air_ra_mk_minst(
                "ret",
                al_list(xa_air_ra_mk_use(int64_t{4}, al_list(al_sym("fixed"), "x0"))),
                nullptr,
                nullptr,
                int64_t{0}
              )
            )
          ),
          nullptr,
          nullptr
        )
      )
    ),
    true,
    nullptr,
    nullptr
  );
}

/// True when the post-RA checker rejects the allocation of the fixture with MIR instruction `op` / `fl` / `clobs`.
// local
[[nodiscard]] AlVal xa_air_ra_bs_csp_a64_rej_p(auto op, auto fl, auto clobs, auto ta64) {
  const auto m = xa_air_ra_bs_csp_a64_mfn(op, fl, clobs);
  return al_is_null(al_nth(int64_t{0}, xa_air_ra_check_result(m, ta64, xa_air_ra_allocate(m, ta64))));
}

/// Bench-suite group (W13-A): an AArch64 cold-safepoint `call` (flags 259, no clobbers) keeps its three crossing values
/// in caller-saved registers with GC (`val`) and raw (`i64`, `f64`) save slots in a counted frame and passes the
/// post-RA checker, which rejects the flag on `call.clo`, on a call without its safepoint bit, on a call with clobbers
/// and a GC save slot in a forged uncounted result.
// local
[[nodiscard]] AlVal xa_air_ra_bs_csp_a64(auto ta64) {
  const auto mfn = xa_air_ra_bs_csp_a64_mfn("call", int64_t{259}, nullptr);
  const auto res = xa_air_ra_allocate(mfn, ta64);
  const auto plan = xa_air_ra_res_save_plan(res);
  const auto ents = al_if(al_is_pair(plan), [&]() { return al_tail(al_head(plan)); }, [&]() { return nullptr; });
  return al_and(
    al_nth(int64_t{0}, xa_air_ra_check_result(mfn, ta64, res)),
    [&]() -> AlVal {
      return al_and(
        xa_air_ra_res_counted_p(res),
        [&]() -> AlVal {
          return al_and(
            (xa_list_len(ents) == int64_t{3}),
            [&]() -> AlVal {
              return al_and(
                xa_air_ra_chk_ents_have_gc_p(ents),
                [&]() -> AlVal {
                  return al_and(
                    xa_air_ra_bs_csp_a64_rej_p("call.clo", int64_t{259}, nullptr, ta64),
                    [&]() -> AlVal {
                      return al_and(
                        xa_air_ra_bs_csp_a64_rej_p("call", int64_t{258}, nullptr, ta64),
                        [&]() -> AlVal {
                          return al_and(
                            xa_air_ra_bs_csp_a64_rej_p("call", int64_t{259}, sexp("x0"), ta64),
                            [&]() -> AlVal {
                              return al_is_null(al_nth(int64_t{0}, xa_air_ra_check_result(mfn, ta64, xa_air_ra_t_res_with(res, int64_t{5}, nullptr))));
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

/// Bench-suite group 13: cold-safepoint plan checker accepts real plans and rejects forged raw-save plans; a nogc cold
/// safepoint (flag 256 alone) keeps its frame uncounted, and a GC-capable one (flag 257) needs a counted frame.
// local
[[nodiscard]] AlVal xa_air_ra_bs_csp(auto tx64) {
  const auto cs_mfn = xa_air_ra_mk_mfn(
    "csp_neg",
    xa_air_list_to_vec(
      al_list(
        xa_air_ra_mk_vreg(int64_t{0}, "x", "i64"),
        xa_air_ra_mk_vreg(int64_t{1}, "p", "ptr")
      )
    ),
    xa_air_list_to_vec(
      al_list(
        xa_air_ra_mk_mblk(
          int64_t{0},
          "entry",
          nullptr,
          al_list(int64_t{0}),
          xa_air_list_to_vec(
            al_list(
              xa_air_ra_mk_minst(
                "l.alloc",
                nullptr,
                al_list(xa_air_ra_mk_def(int64_t{1}, al_sym("any"))),
                sexp("rax", "rcx"),
                int64_t{257}
              ),
              xa_air_ra_mk_minst(
                "ret",
                al_list(xa_air_ra_mk_use(int64_t{0}, al_sym("any"))),
                nullptr,
                nullptr,
                int64_t{0}
              )
            )
          ),
          nullptr,
          nullptr
        )
      )
    ),
    true,
    nullptr,
    nullptr
  );
  const auto cs_res = xa_air_ra_allocate(cs_mfn, tx64);
  const auto cs_reg = al_get(xa_air_ra_res_loc_map(cs_res), int64_t{0});
  const auto cs_bad = xa_air_ra_t_res_with(
    xa_air_ra_t_res_with(cs_res, int64_t{10}, int64_t{0}),
    int64_t{17},
    al_list(al_cons(int64_t{2}, al_list(al_list(cs_reg, al_list(al_sym("raw-slot"), int64_t{-5}), al_sym("raw-int")))))
  );
  const auto bs_mfn = xa_air_ra_bs_csp_bare_mfn(int64_t{256});
  const auto bs_res = xa_air_ra_allocate(bs_mfn, tx64);
  const auto bs_bad = std::vector<AlVal>{
    al_sym("ra-result"),
    al_sym("full"),
    "x86-64",
    al_put(al_put(al_put(AlMap{}, int64_t{0}, al_list(al_sym("raw-slot"), int64_t{0})), int64_t{1}, "rbx"), int64_t{2}, "rax"),
    std::vector<AlVal>{al_list(al_sym("raw-slot"), int64_t{0}), "rbx", "rax"},
    nullptr,
    int64_t{0},
    al_list("rbx"),
    nullptr,
    nullptr,
    int64_t{16},
    int64_t{16},
    nullptr,
    nullptr,
    nullptr,
    al_list(int64_t{0}),
    xa_air_ra_build_intervals_core(
      bs_mfn,
      al_list(int64_t{0}),
      std::vector<AlVal>{nullptr},
      std::vector<AlVal>{nullptr},
      true
    ),
    nullptr,
  };
  const auto csp_ok = al_and(
    al_nth(int64_t{0}, xa_air_ra_check_result(cs_mfn, tx64, cs_res)),
    [&]() -> AlVal {
      return al_and(
        al_is_str(cs_reg),
        [&]() -> AlVal {
          return al_and(
            al_is_null(al_nth(int64_t{0}, xa_air_ra_check_result(cs_mfn, tx64, cs_bad))),
            [&]() -> AlVal {
              return al_and(
                al_nth(int64_t{0}, xa_air_ra_check_result(bs_mfn, tx64, bs_res)),
                [&]() -> AlVal {
                  return al_and(
                    (!al_truthy(xa_air_ra_res_counted_p(bs_res))),
                    [&]() -> AlVal {
                      return al_and(
                        al_nth(int64_t{0}, xa_air_ra_check_result(bs_mfn, tx64, bs_bad)),
                        [&]() -> AlVal {
                          return al_and(
                            al_is_null(al_nth(int64_t{0}, xa_air_ra_check_result(xa_air_ra_bs_csp_bare_mfn(int64_t{257}), tx64, bs_bad))),
                            [&]() -> AlVal {
                              return al_and(
                                xa_air_ra_bs_csp_uncounted_p(
                                  xa_air_ra_bs_csp_press_mfn(int64_t{16}, nullptr),
                                  xa_air_ra_target_x64_nhr()
                                ),
                                [&]() -> AlVal {
                                  return xa_air_ra_bs_csp_uncounted_p(
                                    xa_air_ra_bs_csp_press_mfn(int64_t{16}, true),
                                    xa_air_ra_target_x64_nhr()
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
  return csp_ok;
}

/// One-block function `v`, `n` live across an `l.alloc` cold safepoint with MIR flags `fl` and slot 4 clear.
// local
[[nodiscard]] AlVal xa_air_ra_bs_csp_bare_mfn(auto fl) {
  return xa_air_ra_mk_mfn(
    "csp_bare",
    xa_air_list_to_vec(
      al_list(
        xa_air_ra_mk_vreg(int64_t{0}, "v", "val"),
        xa_air_ra_mk_vreg(int64_t{1}, "n", "i64"),
        xa_air_ra_mk_vreg(int64_t{2}, "p", "ptr")
      )
    ),
    xa_air_list_to_vec(
      al_list(
        xa_air_ra_mk_mblk(
          int64_t{0},
          "entry",
          nullptr,
          al_list(int64_t{0}, int64_t{1}),
          xa_air_list_to_vec(
            al_list(
              xa_air_ra_mk_minst(
                "l.alloc",
                nullptr,
                al_list(xa_air_ra_mk_def(int64_t{2}, al_sym("any"))),
                sexp("rax", "rcx"),
                fl
              ),
              xa_air_ra_mk_minst(
                "ret",
                al_list(
                  xa_air_ra_mk_use(int64_t{0}, al_sym("any")),
                  xa_air_ra_mk_use(int64_t{1}, al_sym("any"))
                ),
                nullptr,
                nullptr,
                int64_t{0}
              )
            )
          ),
          nullptr,
          nullptr
        )
      )
    ),
    nullptr,
    nullptr,
    nullptr
  );
}

/// Vals `v0..v{n-1}` defined in order, then a nogc cold-block call (MIR flags 258) they all cross before `ret` reads
/// them; `two-p` puts the `ret` in a second block. With more vals than GPRs some spill.
// local
[[nodiscard]] AlVal xa_air_ra_bs_csp_press_mfn(auto n, auto two_p) {
  const auto defs = xa_air_ra_bs_csp_insts(int64_t{0}, n, al_sym("def"), nullptr);
  const auto csp = xa_air_ra_mk_minst("call.rt", nullptr, nullptr, nullptr, int64_t{258});
  const auto ret = xa_air_ra_mk_minst(
    "ret",
    xa_air_ra_bs_csp_insts(int64_t{0}, n, al_sym("use"), nullptr),
    nullptr,
    nullptr,
    int64_t{0}
  );
  return xa_air_ra_mk_mfn(
    "csp_press",
    xa_air_list_to_vec(xa_air_ra_bs_csp_insts(int64_t{0}, n, al_sym("vreg"), nullptr)),
    xa_air_list_to_vec(
      [&]() -> AlVal {
        if (al_truthy(two_p)) {
          return al_list(
            xa_air_ra_mk_mblk(
              int64_t{0},
              "entry",
              nullptr,
              nullptr,
              xa_air_list_to_vec(
                xa_append_fast(
                  defs,
                  al_list(csp, xa_air_ra_mk_minst("jump", nullptr, nullptr, nullptr, int64_t{0}))
                )
              ),
              al_list(int64_t{1}),
              nullptr
            ),
            xa_air_ra_mk_mblk(
              int64_t{1},
              "exit",
              nullptr,
              nullptr,
              xa_air_list_to_vec(al_list(ret)),
              nullptr,
              nullptr
            )
          );
        } else {
          return al_list(
            xa_air_ra_mk_mblk(
              int64_t{0},
              "entry",
              nullptr,
              nullptr,
              xa_air_list_to_vec(xa_append_fast(defs, al_list(csp, ret))),
              nullptr,
              nullptr
            )
          );
        }
      }()
    ),
    nullptr,
    nullptr,
    nullptr
  );
}

/// Per val `i` in [i, n): its vreg, defining `h.const` or use operand (`kind` `'vreg`, `'def` or `'use`), in order.
// local
[[nodiscard]] AlVal xa_air_ra_bs_csp_insts(auto i, auto n, auto kind, auto acc) {
  if (i >= n) {
    return al_reverse(acc);
  } else {
    return xa_air_ra_bs_csp_insts(
      al_fx_add(i, int64_t{1}),
      n,
      kind,
      al_cons([&]() -> AlVal {
        if (al_eq(kind, al_sym("vreg"))) {
          return xa_air_ra_mk_vreg(i, al_cat("v", al_str(i)), "val");
        } else if (al_eq(kind, al_sym("def"))) {
          return xa_air_ra_mk_minst(
            "h.const",
            nullptr,
            al_list(xa_air_ra_mk_def(i, al_sym("any"))),
            nullptr,
            int64_t{0}
          );
        } else {
          return xa_air_ra_mk_use(i, al_sym("any"));
        }
      }(), acc)
    );
  }
}

/// Both allocators keep `mfn` (nogc cold safepoints only) uncounted with no GC slot although vals spill, so the x86-64
/// no-heap-regs target may keep `r12`/`r13` (a counted frame would need them pinned), and the checker accepts both.
// local
[[nodiscard]] AlVal xa_air_ra_bs_csp_uncounted_p(auto mfn, auto tgt) {
  const auto full = xa_air_ra_allocate(mfn, tgt);
  const auto fast = xa_air_ra_allocate_fast(mfn, tgt);
  return al_and(
    (!al_truthy(xa_air_ra_res_counted_p(full))),
    [&]() -> AlVal {
      return al_and(
        (xa_air_ra_res_n_gc_slots(full) == int64_t{0}),
        [&]() -> AlVal {
          return al_and(
            xa_air_ra_bs_csp_raw_val_p(
              int64_t{0},
              al_len(al_at_c<2>(mfn)),
              xa_air_ra_res_loc_map(full)
            ),
            [&]() -> AlVal {
              return al_and(
                al_nth(int64_t{0}, xa_air_ra_check_result(mfn, tgt, full)),
                [&]() -> AlVal {
                  return al_and(
                    (!al_truthy(xa_air_ra_res_counted_p(fast))),
                    [&]() -> AlVal {
                      return al_and(
                        (xa_air_ra_res_n_gc_slots(fast) == int64_t{0}),
                        [&]() -> AlVal {
                          return al_nth(int64_t{0}, xa_air_ra_check_result(mfn, tgt, fast));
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

/// True when some vreg in [i, n) has a raw stack slot in `loc-map` (the pressure spilled a val).
// local
[[nodiscard]] AlVal xa_air_ra_bs_csp_raw_val_p(auto i, auto n, auto loc_map) {
  if (i >= n) {
    return nullptr;
  } else if (al_truthy(xa_air_ra_raw_slot_p(al_get(loc_map, i)))) {
    return true;
  } else {
    return xa_air_ra_bs_csp_raw_val_p(al_fx_add(i, int64_t{1}), n, loc_map);
  }
}

/// Bench-suite fast-RA arena-exit scrubbing fixture (cold sibling laid out last); returns
/// `(ok check-x64 check-a64)`.
// local
[[nodiscard]] AlVal xa_air_ra_bs_fast_ae(auto tx64, auto ta64) {
  const auto fast_ae_mfn = xa_air_ra_mk_mfn(
    "fast_ae_cold",
    xa_air_list_to_vec(
      al_list(
        xa_air_ra_mk_vreg(int64_t{0}, "a", "val"),
        xa_air_ra_mk_vreg(int64_t{1}, "b", "val"),
        xa_air_ra_mk_vreg(int64_t{2}, "r", "val")
      )
    ),
    xa_air_list_to_vec(
      al_list(
        xa_air_ra_mk_mblk(
          int64_t{0},
          "entry",
          nullptr,
          nullptr,
          xa_air_list_to_vec(
            al_list(
              xa_air_ra_mk_minst("h.arena.enter", nullptr, nullptr, nullptr, int64_t{16}),
              xa_air_ra_mk_minst(
                "l.alloc",
                nullptr,
                al_list(xa_air_ra_mk_def(int64_t{0}, al_sym("any"))),
                nullptr,
                int64_t{257}
              ),
              xa_air_ra_mk_minst(
                "l.alloc",
                nullptr,
                al_list(xa_air_ra_mk_def(int64_t{1}, al_sym("any"))),
                nullptr,
                int64_t{257}
              ),
              xa_air_ra_mk_minst(
                "br",
                al_list(xa_air_ra_mk_use(int64_t{0}, al_sym("any"))),
                nullptr,
                nullptr,
                int64_t{0}
              )
            )
          ),
          al_list(int64_t{1}, int64_t{2}),
          nullptr
        ),
        xa_air_ra_mk_mblk(
          int64_t{1},
          "mid",
          nullptr,
          nullptr,
          xa_air_list_to_vec(
            al_list(
              xa_air_ra_mk_minst(
                "h.arena.exit",
                al_list(xa_air_ra_mk_use(int64_t{0}, al_sym("any"))),
                al_list(xa_air_ra_mk_def(int64_t{2}, al_sym("any"))),
                nullptr,
                int64_t{33}
              ),
              xa_air_ra_mk_minst("jmp", nullptr, nullptr, nullptr, int64_t{0})
            )
          ),
          al_list(int64_t{3}),
          nullptr
        ),
        xa_air_ra_mk_mblk(
          int64_t{2},
          "cold",
          true,
          nullptr,
          xa_air_list_to_vec(
            al_list(
              xa_air_ra_mk_minst(
                "ret",
                al_list(xa_air_ra_mk_use(int64_t{1}, al_sym("any"))),
                nullptr,
                nullptr,
                int64_t{0}
              )
            )
          ),
          nullptr,
          nullptr
        ),
        xa_air_ra_mk_mblk(
          int64_t{3},
          "exit",
          nullptr,
          nullptr,
          xa_air_list_to_vec(
            al_list(
              xa_air_ra_mk_minst(
                "ret",
                al_list(xa_air_ra_mk_use(int64_t{2}, al_sym("any"))),
                nullptr,
                nullptr,
                int64_t{0}
              )
            )
          ),
          nullptr,
          nullptr
        )
      )
    ),
    true,
    nullptr,
    nullptr
  );
  const auto fast_ae_x64 = xa_air_ra_allocate_fast(fast_ae_mfn, tx64);
  const auto fast_ae_a64 = xa_air_ra_allocate_fast(fast_ae_mfn, ta64);
  const auto fast_ae_chk_x64 = xa_air_ra_check_result(fast_ae_mfn, tx64, fast_ae_x64);
  const auto fast_ae_chk_a64 = xa_air_ra_check_result(fast_ae_mfn, ta64, fast_ae_a64);
  const auto fast_ae_iv = xa_air_ra_res_ivinfo(fast_ae_x64);
  const auto fast_ae_lin_plan = xa_air_ra_build_scrub_plan(
    xa_air_ra_ivinfo_arena_exits(fast_ae_iv),
    xa_air_ra_ivinfo_ivs(fast_ae_iv),
    xa_air_ra_res_loc_map(fast_ae_x64),
    tx64,
    nullptr
  );
  const auto fast_ae_b0_plan = xa_air_ra_build_scrub_plan_fast(
    xa_air_ra_ivinfo_arena_exits(fast_ae_iv),
    al_at_c<3>(fast_ae_mfn),
    xa_air_ra_res_order(fast_ae_x64),
    xa_air_ra_ivinfo_blk_spans(fast_ae_iv),
    xa_air_ra_ivinfo_ivs(fast_ae_iv),
    xa_air_ra_res_loc_map(fast_ae_x64),
    tx64,
    int64_t{0},
    int64_t{0},
    nullptr
  );
  const auto fast_ae_ok = al_and(
    al_equal(xa_air_ra_res_order(fast_ae_x64), al_list(int64_t{0}, int64_t{1}, int64_t{3}, int64_t{2})),
    [&]() -> AlVal {
      return al_and(
        al_equal(xa_air_ra_res_order(fast_ae_a64), al_list(int64_t{0}, int64_t{1}, int64_t{3}, int64_t{2})),
        [&]() -> AlVal {
          return al_and(
            al_nth(int64_t{0}, fast_ae_chk_x64),
            [&]() -> AlVal {
              return al_and(
                al_nth(int64_t{0}, fast_ae_chk_a64),
                [&]() -> AlVal {
                  return (al_equal(fast_ae_b0_plan, fast_ae_lin_plan) &&
                    (!(al_equal(xa_air_ra_res_scrub_plan(fast_ae_x64), fast_ae_lin_plan))));
                }
              );
            }
          );
        }
      );
    }
  );
  return al_list(fast_ae_ok, fast_ae_chk_x64, fast_ae_chk_a64);
}

/// Bench-suite arena-CFG catch-handler snapshot fixture: the handler gets the outer region stack and the outer exit
/// scrubs the dead outer-arena value on both allocators and targets.
// local
[[nodiscard]] AlVal xa_air_ra_bs_catch_arena_snap(auto tx64, auto ta64) {
  const auto ce_ar_mfn = xa_air_ra_mk_mfn(
    "catch_arena_snap",
    xa_air_list_to_vec(
      al_list(
        xa_air_ra_mk_vreg(int64_t{0}, "d0", "val"),
        xa_air_ra_mk_vreg(int64_t{1}, "in_r", "val"),
        xa_air_ra_mk_vreg(int64_t{2}, "out_r", "val")
      )
    ),
    xa_air_list_to_vec(
      al_list(
        xa_air_ra_mk_mblk_hn(
          int64_t{0},
          "entry",
          nullptr,
          nullptr,
          nullptr,
          al_list(
            xa_air_ra_mk_minst("h.arena.enter", nullptr, nullptr, nullptr, int64_t{16}),
            xa_air_ra_mk_minst(
              "l.alloc",
              nullptr,
              al_list(xa_air_ra_mk_def(int64_t{0}, al_sym("any"))),
              nullptr,
              int64_t{257}
            ),
            xa_air_ra_mk_minst("h.catch.enter", nullptr, nullptr, nullptr, int64_t{65}),
            xa_air_ra_mk_minst("h.arena.enter", nullptr, nullptr, nullptr, int64_t{16}),
            xa_air_ra_mk_minst("jump", nullptr, nullptr, nullptr, int64_t{0})
          ),
          al_list(int64_t{1}, int64_t{4}),
          al_list(int64_t{1}),
          nullptr,
          al_list(al_cons(int64_t{2}, int64_t{4}))
        ),
        xa_air_ra_mk_mblk_hn(
          int64_t{1},
          "inner_a",
          nullptr,
          nullptr,
          nullptr,
          al_list(
            xa_air_ra_mk_minst("call", nullptr, nullptr, nullptr, int64_t{3}),
            xa_air_ra_mk_minst("jump", nullptr, nullptr, nullptr, int64_t{0})
          ),
          al_list(int64_t{2}, int64_t{4}),
          al_list(int64_t{2}),
          nullptr,
          nullptr
        ),
        xa_air_ra_mk_mblk_hn(
          int64_t{2},
          "inner_b",
          nullptr,
          nullptr,
          nullptr,
          al_list(
            xa_air_ra_mk_minst(
              "h.arena.exit",
              al_list(xa_air_ra_mk_use(int64_t{0}, al_sym("any"))),
              al_list(xa_air_ra_mk_def(int64_t{1}, al_sym("any"))),
              nullptr,
              int64_t{33}
            ),
            xa_air_ra_mk_minst("h.catch.exit", nullptr, nullptr, nullptr, int64_t{129}),
            xa_air_ra_mk_minst("jump", nullptr, nullptr, nullptr, int64_t{0})
          ),
          al_list(int64_t{3}),
          al_list(int64_t{3}),
          nullptr,
          nullptr
        ),
        xa_air_ra_mk_mblk_hn(
          int64_t{3},
          "join_exit",
          nullptr,
          nullptr,
          nullptr,
          al_list(
            xa_air_ra_mk_minst(
              "h.arena.exit",
              al_list(xa_air_ra_mk_use(int64_t{1}, al_sym("any"))),
              al_list(xa_air_ra_mk_def(int64_t{2}, al_sym("any"))),
              nullptr,
              int64_t{33}
            ),
            xa_air_ra_mk_minst(
              "ret",
              al_list(xa_air_ra_mk_use(int64_t{2}, al_sym("any"))),
              nullptr,
              nullptr,
              int64_t{0}
            )
          ),
          nullptr,
          nullptr,
          nullptr,
          nullptr
        ),
        xa_air_ra_mk_mblk_hn(
          int64_t{4},
          "catch_h",
          true,
          true,
          nullptr,
          al_list(xa_air_ra_mk_minst("jump", nullptr, nullptr, nullptr, int64_t{0})),
          al_list(int64_t{3}),
          al_list(int64_t{3}),
          nullptr,
          nullptr
        )
      )
    ),
    true,
    true,
    nullptr
  );
  const auto ce_ar_cfg = xa_air_ra_compute_arena_cfg(
    xa_air_ra_mfn_blks(ce_ar_mfn),
    xa_air_ra_lin_order(ce_ar_mfn)
  );
  const auto ce_ar_x64 = xa_air_ra_allocate(ce_ar_mfn, tx64);
  const auto ce_ar_a64 = xa_air_ra_allocate(ce_ar_mfn, ta64);
  const auto ce_ar_fx64 = xa_air_ra_allocate_fast(ce_ar_mfn, tx64);
  const auto ce_ar_fa64 = xa_air_ra_allocate_fast(ce_ar_mfn, ta64);
  const auto ce_ar_ok = al_and(
    al_equal(al_get(al_tail(ce_ar_cfg), int64_t{4}), al_list(int64_t{1})),
    [&]() -> AlVal {
      return al_and(
        al_equal(al_get(al_tail(ce_ar_cfg), int64_t{3}), al_list(int64_t{1})),
        [&]() -> AlVal {
          return al_and(
            al_nth(int64_t{0}, xa_air_ra_check_result(ce_ar_mfn, tx64, ce_ar_x64)),
            [&]() -> AlVal {
              return al_and(
                al_nth(int64_t{0}, xa_air_ra_check_result(ce_ar_mfn, ta64, ce_ar_a64)),
                [&]() -> AlVal {
                  return al_and(
                    al_nth(int64_t{0}, xa_air_ra_check_result(ce_ar_mfn, tx64, ce_ar_fx64)),
                    [&]() -> AlVal {
                      return al_and(
                        al_nth(int64_t{0}, xa_air_ra_check_result(ce_ar_mfn, ta64, ce_ar_fa64)),
                        [&]() -> AlVal {
                          return al_and(
                            xa_air_ra_in_list_p(
                              al_get(xa_air_ra_res_loc_map(ce_ar_x64), int64_t{0}),
                              al_nth(int64_t{1}, al_nth(int64_t{1}, xa_air_ra_res_scrub_plan(ce_ar_x64)))
                            ),
                            [&]() -> AlVal {
                              return xa_air_ra_in_list_p(
                                al_get(xa_air_ra_res_loc_map(ce_ar_a64), int64_t{0}),
                                al_nth(int64_t{1}, al_nth(int64_t{1}, xa_air_ra_res_scrub_plan(ce_ar_a64)))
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
  return ce_ar_ok;
}

/// AIR-L fixture for the remat group: six fixnum, a nil and a negative constant all live across two calls.
[[nodiscard]] AlVal xa_air_ra_bs_remat_src() {
  return al_cat("(func rm_hp ((x val)) -> (val) (attrs (effects read write alloc move hp trap div)) (block entry ((x val)) ", "(= (c1 val) (h.const (i 101)) (facts fix)) (= (c2 val) (h.const (i 102)) (facts fix)) ", "(= (c3 val) (h.const (i 103)) (facts fix)) (= (c4 val) (h.const (i 104)) (facts fix)) ", "(= (c5 val) (h.const (i 105)) (facts fix)) (= (c6 val) (h.const (i 106)) (facts fix)) ", "(= (c7 val) (h.const nil)) (= (c8 val) (h.const (i -7))) ", "(= (r1 val) (call g x)) (= (r2 val) (call g r1)) ", "(= (s1 val) (call g6 c1 c2 c3 c4 c5 c6)) (= (s2 val) (call g6 c7 c8 c1 c2 c3 r2)) ", "(= (s3 val) (call g6 c4 c5 c6 c7 c8 s1)) (= (s4 val) (call g6 s2 s3 c1 c2 c3 c4)) (ret s4)))");
}

/// One target's remat check: the chosen allocation is the split function, its frame is strictly smaller than the
/// spilling allocation's, the post-RA checker accepts it, and no surviving `h.const` vreg lives in a stack slot.
[[nodiscard]] AlVal xa_air_ra_bs_remat_ok_p(auto air_fn, auto mir0, auto rm, auto target) {
  const auto ra0 = xa_air_ra_allocate(al_nth(int64_t{0}, mir0), target);
  const auto fn1 = al_nth(int64_t{0}, rm);
  const auto mfn1 = al_nth(int64_t{0}, al_nth(int64_t{1}, rm));
  const auto ra1 = al_nth(int64_t{2}, rm);
  const auto sc = xa_air_ra_remat_scan_blks(
    xa_air_fn_blocks(fn1),
    int64_t{0},
    al_len(xa_air_fn_blocks(fn1)),
    xa_air_ra_tgt_name(target),
    AlMap{},
    AlMap{}
  );
  const auto left = xa_air_ra_remat_spilled(
    al_at_c<2>(mfn1),
    int64_t{0},
    al_len(al_at_c<2>(mfn1)),
    xa_air_ra_res_loc_map(ra1),
    al_nth(int64_t{0}, sc),
    AlMap{},
    AlMap{}
  );
  return ((!(al_eq(fn1, air_fn))) &&
    (xa_air_ra_res_total_frame_bytes(ra1) < xa_air_ra_res_total_frame_bytes(ra0)) &&
    (xa_air_ra_res_n_gc_slots(ra1) < xa_air_ra_res_n_gc_slots(ra0)) &&
    (!(al_is_null(al_head(xa_air_ra_check_result(mfn1, target, ra1))))) &&
    (al_len(left) == int64_t{0}));
}

/// AIR-L fixture whose six constants cross calls only in an intermediate block, so the pre-allocation split leaves
/// them and the allocator's spills drive the rematerializing retry.
[[nodiscard]] AlVal xa_air_ra_bs_remat_src2() {
  return al_cat("(func rm_mid ((x val)) -> (val) (attrs (effects read write alloc move hp trap div)) (block entry ((x val)) ", "(= (c1 val) (h.const (i 11)) (facts fix)) (= (c2 val) (h.const (i 12)) (facts fix)) ", "(= (c3 val) (h.const (i 13)) (facts fix)) (= (c4 val) (h.const (i 14)) (facts fix)) ", "(= (c5 val) (h.const nil)) (= (c6 val) (h.const (i -3))) (jump (mid))) ", "(block mid () (= (r1 val) (call g x)) (= (r2 val) (call g r1)) (jump (use r2))) ", "(block use ((p val)) (= (s1 val) (call g6 c1 c2 c3 c4 c5 c6)) (= (s2 val) (call g2 p s1)) (ret s2)))");
}

/// The backends' rematerializing allocation (xa-be-x64-ra-remat / xa-be-a64-ra-remat) over the generic AIR -> MIR
/// bridge: pre-allocation split, allocation, then one spill-driven retry kept when the frame is no larger.
[[nodiscard]] AlVal xa_air_ra_bs_remat_run(auto air_fn0, auto target) {
  const auto air_fn = xa_air_ra_remat_presplit(air_fn0, target);
  const auto mfn0 = xa_air_ra_from_air_fn(air_fn, target);
  const auto ra0 = xa_air_ra_allocate(mfn0, target);
  const auto fn1 = xa_air_ra_remat_fn(air_fn, mfn0, ra0, target);
  if (al_is_null(fn1)) {
    return al_list(air_fn, al_list(mfn0), ra0);
  } else {
    const auto mfn1 = xa_air_ra_from_air_fn(fn1, target);
    const auto ra1 = xa_air_ra_allocate(mfn1, target);
    if (al_truthy(xa_air_ra_remat_better_p(ra0, ra1))) {
      return al_list(fn1, al_list(mfn1), ra1);
    } else {
      return al_list(air_fn, al_list(mfn0), ra0);
    }
  }
}

/// Bench-suite group: constants live across calls on x86-64 and AArch64 are rematerialized at their uses, by the
/// pre-allocation split (fixture 1) and by the spill-driven retry (fixture 2), removing GC slots with a clean post-RA
/// check.
[[nodiscard]] AlVal xa_air_ra_bs_remat(auto tx64, auto ta64) {
  const auto f1 = al_tail(xa_air_parse_func(al_head(xa_std_parse_lisp(xa_air_ra_bs_remat_src()))));
  const auto f2 = al_tail(xa_air_parse_func(al_head(xa_std_parse_lisp(xa_air_ra_bs_remat_src2()))));
  return al_and(
    xa_air_ra_bs_remat_ok_p(
      f1,
      al_list(xa_air_ra_from_air_fn(f1, tx64)),
      xa_air_ra_bs_remat_run(f1, tx64),
      tx64
    ),
    [&]() -> AlVal {
      return al_and(
        xa_air_ra_bs_remat_ok_p(
          f1,
          al_list(xa_air_ra_from_air_fn(f1, ta64)),
          xa_air_ra_bs_remat_run(f1, ta64),
          ta64
        ),
        [&]() -> AlVal {
          return al_and(
            al_eq(xa_air_ra_remat_presplit(f2, tx64), f2),
            [&]() -> AlVal {
              return al_and(
                al_eq(xa_air_ra_remat_presplit(f2, ta64), f2),
                [&]() -> AlVal {
                  return al_and(
                    xa_air_ra_bs_remat_ok_p(
                      f2,
                      al_list(xa_air_ra_from_air_fn(f2, tx64)),
                      xa_air_ra_bs_remat_run(f2, tx64),
                      tx64
                    ),
                    [&]() -> AlVal {
                      return xa_air_ra_bs_remat_ok_p(
                        f2,
                        al_list(xa_air_ra_from_air_fn(f2, ta64)),
                        xa_air_ra_bs_remat_run(f2, ta64),
                        ta64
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

/// Self-test and benchmark suite covering parallel copies, AIR bridging, nested arenas, catch handlers, raw safepoints, RPO, allocas, tailcalls, copy chains, and 100-block stress.
[[nodiscard]] AlVal xa_air_ra_bench_suite() {
  const auto tx64 = xa_air_ra_target_x64();
  const auto ta64 = xa_air_ra_target_a64();
  const auto pcs = xa_air_ra_bs_parcopy();
  const auto pc1 = al_nth(int64_t{0}, pcs);
  const auto pc2 = al_nth(int64_t{1}, pcs);
  const auto pc3 = al_nth(int64_t{2}, pcs);
  const auto pc_a64_simd_fp_ok = al_nth(int64_t{3}, pcs);
  const auto pc_err_tmp = al_nth(int64_t{4}, pcs);
  const auto pc_err_dup = al_nth(int64_t{5}, pcs);
  const auto bridge = xa_air_ra_bs_air_bridge(tx64, ta64);
  const auto b_air_x64 = al_nth(int64_t{0}, bridge);
  const auto b_air_a64 = al_nth(int64_t{1}, bridge);
  const auto neg_chk = al_nth(int64_t{2}, bridge);
  const auto arena_nested_ok = xa_air_ra_bs_arena_nested(tx64);
  const auto arena_handler_ok = xa_air_ra_bs_arena_handler(tx64, ta64);
  const auto arena_edge_ok = xa_air_ra_bs_arena_edge(tx64, ta64);
  const auto catch_ok = xa_air_ra_bs_catch(tx64, ta64);
  const auto raw_sp_ok = xa_air_ra_bs_raw_sp(tx64, ta64);
  const auto rpo_ok = xa_air_ra_bs_rpo();
  const auto alloca_ok = xa_air_ra_bs_alloca(tx64, ta64);
  const auto stress = xa_air_ra_gen_stress_mfn(int64_t{100}, int64_t{10});
  const auto b_stress_x64 = xa_air_ra_bench_run(stress, tx64);
  const auto b_stress_a64 = xa_air_ra_bench_run(stress, ta64);
  const auto tcl = xa_air_ra_bs_tailcall(tx64);
  const auto tc_ok = al_nth(int64_t{0}, tcl);
  const auto liv_eq_ok = al_nth(int64_t{1}, tcl);
  const auto raw_root_ok = xa_air_ra_bs_raw_root(tx64);
  const auto csp_ok = xa_air_ra_bs_csp(tx64);
  const auto csp_a64_ok = xa_air_ra_bs_csp_a64(ta64);
  const auto cc_chain_ok = al_and(
    xa_air_ra_ccd_test_p(),
    [&]() -> AlVal {
      return al_and(
        xa_air_ra_cc_chain_ok_p(int64_t{64}, tx64),
        [&]() -> AlVal {
          return al_and(
            xa_air_ra_cc_chain_ok_p(int64_t{65}, tx64),
            [&]() -> AlVal {
              return al_and(
                xa_air_ra_cc_chain_ok_p(int64_t{64}, ta64),
                [&]() -> AlVal {
                  return xa_air_ra_cc_chain_ok_p(int64_t{65}, ta64);
                }
              );
            }
          );
        }
      );
    }
  );
  const auto fae = xa_air_ra_bs_fast_ae(tx64, ta64);
  const auto fast_ae_ok = al_nth(int64_t{0}, fae);
  const auto fast_ae_chk_x64 = al_nth(int64_t{1}, fae);
  const auto fast_ae_chk_a64 = al_nth(int64_t{2}, fae);
  const auto ce_ar_ok = xa_air_ra_bs_catch_arena_snap(tx64, ta64);
  const auto remat_ok = xa_air_ra_bs_remat(tx64, ta64);
  const auto remat_f64_ok = xa_air_ra_bs_remat_f64(tx64, ta64);
  const auto loop_co_ok = xa_air_ra_bs_loop_coalesce(tx64, ta64);
  return al_list(
    al_and(
      pc1,
      [&]() -> AlVal {
        return al_and(
          pc2,
          [&]() -> AlVal {
            return al_and(
              pc3,
              [&]() -> AlVal {
                return al_and(
                  pc_a64_simd_fp_ok,
                  [&]() -> AlVal {
                    return al_and(
                      pc_err_tmp,
                      [&]() -> AlVal {
                        return al_and(
                          pc_err_dup,
                          [&]() -> AlVal {
                            return al_and(
                              al_nth(int64_t{0}, b_air_x64),
                              [&]() -> AlVal {
                                return al_and(
                                  al_nth(int64_t{1}, b_air_x64),
                                  [&]() -> AlVal {
                                    return al_and(
                                      al_nth(int64_t{0}, b_air_a64),
                                      [&]() -> AlVal {
                                        return al_and(
                                          al_nth(int64_t{1}, b_air_a64),
                                          [&]() -> AlVal {
                                            return al_and(
                                              arena_nested_ok,
                                              [&]() -> AlVal {
                                                return al_and(
                                                  arena_handler_ok,
                                                  [&]() -> AlVal {
                                                    return al_and(
                                                      arena_edge_ok,
                                                      [&]() -> AlVal {
                                                        return al_and(
                                                          catch_ok,
                                                          [&]() -> AlVal {
                                                            return al_and(
                                                              raw_sp_ok,
                                                              [&]() -> AlVal {
                                                                return al_and(
                                                                  rpo_ok,
                                                                  [&]() -> AlVal {
                                                                    return al_and(
                                                                      alloca_ok,
                                                                      [&]() -> AlVal {
                                                                        return al_and(
                                                                          tc_ok,
                                                                          [&]() -> AlVal {
                                                                            return al_and(
                                                                              raw_root_ok,
                                                                              [&]() -> AlVal {
                                                                                return al_and(
                                                                                  liv_eq_ok,
                                                                                  [&]() -> AlVal {
                                                                                    return al_and(
                                                                                      csp_ok,
                                                                                      [&]() -> AlVal {
                                                                                        return al_and(
                                                                                          csp_a64_ok,
                                                                                          [&]() -> AlVal {
                                                                                            return al_and(
                                                                                              cc_chain_ok,
                                                                                              [&]() -> AlVal {
                                                                                                return al_and(
                                                                                                  fast_ae_ok,
                                                                                                  [&]() -> AlVal {
                                                                                                    return al_and(
                                                                                                      ce_ar_ok,
                                                                                                      [&]() -> AlVal {
                                                                                                        return al_and(
                                                                                                          remat_ok,
                                                                                                          [&]() -> AlVal {
                                                                                                            return al_and(
                                                                                                              remat_f64_ok,
                                                                                                              [&]() -> AlVal {
                                                                                                                return al_and(
                                                                                                                  loop_co_ok,
                                                                                                                  [&]() -> AlVal {
                                                                                                                    return al_and(
                                                                                                                      xa_air_ra_spill_homes_test(),
                                                                                                                      [&]() -> AlVal {
                                                                                                                        return al_and(
                                                                                                                          xa_air_ra_compact_crossing_test(tx64),
                                                                                                                          [&]() -> AlVal {
                                                                                                                            return al_and(
                                                                                                                              xa_air_ra_compact_crossing_test(ta64),
                                                                                                                              [&]() -> AlVal {
                                                                                                                                return al_and(
                                                                                                                                  al_is_null(al_nth(int64_t{0}, neg_chk)),
                                                                                                                                  [&]() -> AlVal {
                                                                                                                                    return al_and(
                                                                                                                                      al_nth(int64_t{0}, b_stress_x64),
                                                                                                                                      [&]() -> AlVal {
                                                                                                                                        return al_and(
                                                                                                                                          al_nth(int64_t{1}, b_stress_x64),
                                                                                                                                          [&]() -> AlVal {
                                                                                                                                            return al_and(
                                                                                                                                              al_nth(int64_t{0}, b_stress_a64),
                                                                                                                                              [&]() -> AlVal {
                                                                                                                                                return al_nth(int64_t{1}, b_stress_a64);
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
    ),
    al_list(al_sym("parcopy"), pc1, pc2, pc3, pc_a64_simd_fp_ok, pc_err_tmp, pc_err_dup),
    al_list(
      al_sym("air-x64"),
      al_nth(int64_t{0}, b_air_x64),
      al_nth(int64_t{1}, b_air_x64),
      al_nth(int64_t{4}, b_air_x64)
    ),
    al_list(
      al_sym("air-a64"),
      al_nth(int64_t{0}, b_air_a64),
      al_nth(int64_t{1}, b_air_a64),
      al_nth(int64_t{4}, b_air_a64)
    ),
    al_list(al_sym("nested-arena"), arena_nested_ok),
    al_list(al_sym("arena-handler"), arena_handler_ok),
    al_list(al_sym("arena-edge"), arena_edge_ok),
    al_list(al_sym("catch"), catch_ok),
    al_list(al_sym("raw-sp"), raw_sp_ok),
    al_list(al_sym("rpo"), rpo_ok),
    al_list(al_sym("alloca"), alloca_ok),
    al_list(al_sym("tailcall-rpo"), tc_ok),
    al_list(al_sym("raw-root"), raw_root_ok),
    al_list(al_sym("liv-bm-eq"), liv_eq_ok),
    al_list(al_sym("cc-chain"), cc_chain_ok),
    al_list(al_sym("fast-ae"), fast_ae_ok, fast_ae_chk_x64, fast_ae_chk_a64),
    al_list(al_sym("catch-arena-snap"), ce_ar_ok),
    al_list(al_sym("remat"), remat_ok),
    al_list(al_sym("remat-f64"), remat_f64_ok),
    al_list(al_sym("loop-coalesce"), loop_co_ok),
    al_list(al_sym("csp-a64"), csp_a64_ok),
    al_list(al_sym("neg-caught"), al_is_null(al_nth(int64_t{0}, neg_chk))),
    al_list(al_sym("stress-x64"), b_stress_x64),
    al_list(al_sym("stress-a64"), b_stress_a64)
  );
}

/// Removes the occupancy entry for `vid` from `occ`.
// local
[[nodiscard]] AlVal xa_air_ra_occ_drop_vid(auto occ, int64_t vid, auto acc) {
  if (al_is_null(occ)) {
    return al_reverse(acc);
  } else if (al_at_c<0>(al_tail(al_tail(al_head(occ)))) == vid) {
    return xa_rev_prepend(acc, al_tail(occ));
  } else {
    return xa_air_ra_occ_drop_vid(al_tail(occ), vid, al_cons(al_head(occ), acc));
  }
}

/// True when any vreg in `ps` is currently assigned register name `reg-s` in `loc-map`.
// local
[[nodiscard]] AlVal xa_air_ra_recoal_has_reg_p(auto ps, auto reg_s, auto loc_map) {
  if (al_is_null(ps)) {
    return nullptr;
  } else if (al_equal(al_get(loc_map, al_head(ps)), reg_s)) {
    return true;
  } else {
    return xa_air_ra_recoal_has_reg_p(al_tail(ps), reg_s, loc_map);
  }
}

/// Looks up total edge weight of register index `r` in `(idx . w)` list `ws` (0 if absent).
// local
[[nodiscard]] int64_t xa_air_ra_recoal_reg_w(auto ws, int64_t r) {
  if (al_is_null(ws)) {
    return int64_t{0};
  } else if (al_head(al_head(ws)) == r) {
    return al_tail(al_head(ws));
  } else {
    return xa_air_ra_recoal_reg_w(al_tail(ws), r);
  }
}

/// Picks the heaviest register `r != cur` from `(idx . w)` list `ws` beating `best-w` that fits `rs` without soft hit.
// local
[[nodiscard]] int64_t xa_air_ra_recoal_best(auto ws, int64_t cur, auto occ, auto rs, auto softv, int64_t vid, int64_t best, int64_t best_w) {
  if (al_is_null(ws)) {
    return best;
  } else {
    const auto r = al_head(al_head(ws));
    const auto w = al_tail(al_head(ws));
    if ((!(r == cur)) &&
      (w > best_w) &&
      al_truthy(xa_air_ra_lx_fits_all_p(al_vec_ref(occ, r), rs)) &&
      (al_is_null(softv) ||
        al_is_null(al_vec_ref(softv, r)) ||
        (!(al_truthy(xa_air_ra_soft_hit_p(al_vec_ref(softv, r), vid, rs)))))) {
      return xa_air_ra_recoal_best(al_tail(ws), cur, occ, rs, softv, vid, r, w);
    } else {
      return xa_air_ra_recoal_best(al_tail(ws), cur, occ, rs, softv, vid, best, best_w);
    }
  }
}

/// Post-scan weighted edge-copy re-coalescing: moves non-fixed intervals (whose tie hints are unsatisfied and have no
/// coalesced tie-child) into an already-used `ein`/`eout` partner register strictly increasing total coalesced edge weight.
[[nodiscard]] AlVal xa_air_ra_lx_recoal_loop(auto ivs, auto cx, auto loc_map, auto occ, int64_t used) {
  if (al_is_null(ivs)) {
    return loc_map;
  } else {
    const auto iv = al_head(ivs);
    const auto vid = al_at_c<0>(iv);
    const auto ein = xa_air_ra_iv_ein(iv);
    const auto eout = xa_air_ra_iv_eout(iv);
    const auto ecw = al_if((al_len(cx) > int64_t{14}), [&]() { return al_at_c<14>(cx); }, [&]() { return nullptr; });
    const auto cur_s = [&]() -> AlVal {
      if ((!al_is_null(ecw)) &&
        ((!al_is_null(ein)) || (!al_is_null(eout))) &&
        (al_at_c<2>(iv) >= int64_t{0}) &&
        al_is_null(al_at_c<6>(iv)) &&
        al_is_null(xa_air_ra_iv_croot(iv))) {
        return al_get(loc_map, vid);
      } else {
        return nullptr;
      }
    }();
    const auto t0 = al_at_c<7>(iv);
    const auto t2 = xa_air_ra_iv_tied2(iv);
    if ((!al_is_str(cur_s)) ||
      ((!al_is_null(t0)) && al_equal(al_get(loc_map, t0), cur_s)) ||
      ((!al_is_null(t2)) && al_equal(al_get(loc_map, t2), cur_s)) ||
      ((al_len(cx) > int64_t{16}) &&
        al_truthy(xa_air_ra_recoal_has_reg_p(al_get(al_at_c<16>(cx), vid), cur_s, loc_map)))) {
      return xa_air_ra_lx_recoal_loop(al_tail(ivs), cx, loc_map, occ, used);
    } else {
      const auto code = xa_air_ra_lx_cand_code(iv, al_at_c<3>(cx));
      const auto cur = al_get(al_at_c<5>(cx), cur_s);
      const auto pmask = al_at_c<7>(cx);
      const auto cmask = [&]() -> AlVal {
        if (al_is_null(code)) {
          return int64_t{0};
        } else if ((code == int64_t{1}) && al_has(al_at_c<13>(cx), xa_air_ra_iv_class(iv))) {
          return xa_air_ra_bm_andnot(al_at_c<1>(pmask), al_at_c<0>(pmask));
        } else {
          return al_vec_ref(pmask, code);
        }
      }();
      const auto elig = al_if((al_is_null(code) || al_is_null(cur)), [&]() { return int64_t{0}; }, [&]() { return (xa_air_ra_bm_andnot(cmask, xa_air_ra_lx_clob_mask(iv, cx)) & used); });
      const auto rs = xa_air_ra_iv_ranges(iv);
      const auto wmask = al_if((elig == int64_t{0}), [&]() { return int64_t{0}; }, [&]() { return (elig | al_shl(int64_t{1}, cur)); });
      const auto ws = [&]() -> AlVal {
        if (elig == int64_t{0}) {
          return nullptr;
        } else {
          return xa_air_ra_pw_add(
            eout,
            vid,
            nullptr,
            loc_map,
            al_at_c<5>(cx),
            ecw,
            wmask,
            xa_air_ra_pw_add(ein, vid, true, loc_map, al_at_c<5>(cx), ecw, wmask, nullptr)
          );
        }
      }();
      const auto cw = al_if(al_is_null(ws), [&]() { return int64_t{0}; }, [&]() { return xa_air_ra_recoal_reg_w(ws, cur); });
      const auto r = al_if(al_is_null(ws), [&]() { return int64_t{-1}; }, [&]() { return xa_air_ra_recoal_best(ws, cur, occ, rs, al_at_c<11>(cx), vid, int64_t{-1}, cw); });
      if (r < int64_t{0}) {
        return xa_air_ra_lx_recoal_loop(al_tail(ivs), cx, loc_map, occ, used);
      } else {
        const auto occ1 = al_vec_set(occ, cur, xa_air_ra_occ_drop_vid(al_vec_ref(occ, cur), vid, nullptr));
        const auto occ2 = al_vec_set(occ1, r, al_cons(al_cons(al_at_c<3>(iv), al_cons(rs, iv)), al_vec_ref(occ1, r)));
        return xa_air_ra_lx_recoal_loop(
          al_tail(ivs),
          cx,
          al_put(loc_map, vid, al_vec_ref(al_at_c<4>(cx), r)),
          occ2,
          used
        );
      }
    }
  }
}

/// True when MIR instruction `mi` defines `cv` as a branch-fusible compare, fcmp, or overflow/carry flag.
// local
[[nodiscard]] bool xa_air_ra_fused_cmp_def_p(auto mi, int64_t cv) {
  const auto op = al_at_c<0>(mi);
  const auto ds = al_at_c<2>(mi);
  if (al_is_pair(ds) && al_is_null(al_tail(ds)) && (al_at_c<1>(al_head(ds)) == cv)) {
    return (al_equal(op, "l.ult") ||
      al_equal(op, "l.lt") ||
      al_equal(op, "l.eq") ||
      al_equal(op, "l.ne") ||
      al_equal(op, "l.gt") ||
      al_equal(op, "l.ge") ||
      al_equal(op, "l.le") ||
      al_equal(op, "l.ule") ||
      al_equal(op, "l.ugt") ||
      al_equal(op, "l.uge") ||
      al_equal(op, "l.fcmp"));
  } else if (al_is_pair(ds) && al_is_pair(al_tail(ds)) && (al_at_c<1>(al_head(al_tail(ds))) == cv)) {
    return (al_equal(op, "l.add.ovf") ||
      al_equal(op, "l.sub.ovf") ||
      al_equal(op, "l.mul.ovf") ||
      al_equal(op, "l.add.c") ||
      al_equal(op, "l.sub.c"));
  } else {
    return false;
  }
}

/// Discounts pure-immediate x86-64 `l.add` constants (`uses == nil`, weight <= 450) so live loop values beat remat constants.
// local
// !unique: wm: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> xa_air_ra_wv_const_insts(auto minsts, int64_t i, int64_t n, std::vector<int64_t> wm) {
  if (i >= n) {
    return wm;
  } else {
    const auto mi = al_vec_ref(minsts, i);
    const auto ds = al_at_c<2>(mi);
    const auto v = [&]() -> AlVal {
      if (al_is_null(al_at_c<1>(mi)) &&
        al_is_pair(ds) &&
        al_is_null(al_tail(ds)) &&
        al_equal(al_at_c<0>(mi), "l.add")) {
        return al_at_c<1>(al_head(ds));
      } else {
        return int64_t{-1};
      }
    }();
    const auto c = al_if((al_is_int(v) && (v >= int64_t{0}) && (v < al_len(wm))), [&]() { return al_vec_ref(wm, v); }, [&]() { return int64_t{0}; });
    return xa_air_ra_wv_const_insts(
      minsts,
      al_fx_add(i, int64_t{1}),
      n,
      al_if(((c > int64_t{0}) && (c <= int64_t{450})), [&]() { return al_vec_set(wm, v, xa_air_ra_max2(int64_t{1}, al_shr(c, int64_t{4}))); }, [&]() { return wm; })
    );
  }
}

/// Zeros spill weight for single-use branch-fused `b1` flags (`cmp/fcmp/ovf + br`) and discounts x86-64 `l.add` constants.
// local
// !unique: wm: !i64-vec, -> !i64-vec
[[nodiscard]] std::vector<int64_t> xa_air_ra_wv_post_blks(auto ord, auto blks, auto dv, auto x64_p, std::vector<int64_t> wm) {
  if (al_is_null(ord)) {
    return wm;
  } else {
    const auto bid = al_head(ord);
    const auto blk = al_vec_ref(blks, bid);
    const auto ms = al_at_c<4>(blk);
    const auto nm = al_len(ms);
    const auto bw = xa_air_ra_w_blk_bw(blk, bid, dv);
    const std::vector<int64_t> w1 = al_if(al_truthy(x64_p), [&]() { return xa_air_ra_wv_const_insts(ms, int64_t{0}, nm, wm); }, [&]() { return wm; }); // !unique
    const auto tm = al_if((nm >= int64_t{2}), [&]() { return al_vec_ref(ms, al_fx_sub(nm, int64_t{1})); }, [&]() { return nullptr; });
    const auto tus = al_if(((!al_is_null(tm)) && al_equal(al_at_c<0>(tm), "br")), [&]() { return al_at_c<1>(tm); }, [&]() { return nullptr; });
    const auto cv = al_if((al_is_pair(tus) && al_is_null(al_tail(tus))), [&]() { return al_at_c<1>(al_head(tus)); }, [&]() { return int64_t{-1}; });
    const auto zero_p = (al_is_int(cv) &&
      (cv >= int64_t{0}) &&
      (cv < al_len(w1)) &&
      (al_vec_ref(w1, cv) == al_fx_mul(bw, int64_t{2})) &&
      xa_air_ra_fused_cmp_def_p(al_vec_ref(ms, al_fx_sub(nm, int64_t{2})), cv));
    return xa_air_ra_wv_post_blks(
      al_tail(ord),
      blks,
      dv,
      x64_p,
      al_if(al_truthy(zero_p), [&]() { return al_vec_set(w1, cv, int64_t{0}); }, [&]() { return w1; })
    );
  }
}

/// Computes target-aware loop-depth spill weights (fused-`b1` zeroing and x86-64 const decay before `pwf_` downweight).
[[nodiscard]] AlVal xa_air_ra_compute_weights_impl(auto order, auto blks, auto vregs, auto target) {
  const auto dv = xa_air_ra_loop_depths(order, blks);
  const auto n = al_if(al_is_vec(vregs), [&]() { return xa_air_ra_w_dense_len(vregs, int64_t{0}, al_len(vregs), int64_t{0}); }, [&]() { return int64_t{-1}; });
  if (n < int64_t{0}) {
    return xa_air_ra_w_blks(order, blks, dv, AlMap{});
  } else {
    return xa_air_ra_wv_depri_pwf(
      vregs,
      int64_t{0},
      al_len(vregs),
      xa_air_ra_wv_post_blks(
        order,
        blks,
        dv,
        ((!al_is_null(target)) && al_equal(xa_air_ra_tgt_name(target), "x86-64")),
        xa_air_ra_wv_blks(order, blks, dv, al_i64_vec_make(n, int64_t{0}))
      )
    );
  }
}

