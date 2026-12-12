// [Alien pure view (cpp) | 174 fns, 0 structs | 53 effectful]
// effects: sys-exec=7, io=6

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
template <typename C, typename D> inline auto al_list_head_or(const C& xs, const D& d) {
  using DC = std::decay_t<C>;
  if constexpr (requires { xs.front(); xs.empty(); } && !std::is_same_v<DC, std::string>) {
    using E = typename DC::value_type;
    return xs.empty() ? static_cast<E>(d) : xs.front();
  } else { (void)xs; return AlVal(d); }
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
template <typename C, typename I, typename D> inline auto al_vec_get_or(const C& c, const I& idx, const D& d) {
  using DC = std::decay_t<C>;
  if constexpr (requires { c.size(); c[std::size_t{0}]; } && !std::is_same_v<DC, std::string>) {
    using E = typename DC::value_type;
    const int64_t n = static_cast<int64_t>(c.size()), raw = al_int(idx), k = raw < 0 ? raw + n : raw;
    return (k >= 0 && k < n) ? c[static_cast<std::size_t>(k)] : static_cast<E>(d);
  } else { (void)c; (void)idx; return AlVal(d); }
}
template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {
  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());
  else { (void)b; }
  return a;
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
template <typename M, typename K, typename D> inline auto al_map_get_or(const M& m, const K& k, const D& d) {
  using DM = std::decay_t<M>;
  if constexpr (requires { typename DM::key_type; typename DM::mapped_type; }) {
    auto it = m.find(static_cast<typename DM::key_type>(k));
    return it != m.end() ? it->second : static_cast<typename DM::mapped_type>(d);
  } else if constexpr (std::is_same_v<DM, AlVal>) {
    if (const auto* mp = m.template try_as<std::unordered_map<AlVal, AlVal>>()) return al_map_get_or(*mp, k, d);
    return AlVal(d);
  } else { (void)m; (void)k; return AlVal(d); }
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
inline AlVal al_quasiquote(AlVal x) { return x; }
inline AlVal al_unquote(AlVal x) { return x; }
inline AlVal al_unquote_splice(AlVal x) { return x; }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}
inline std::string al_format_sexp(const AlVal&) { return {}; }
template <typename C> inline std::string al_string_join(const C& xs, const std::string& sep) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; bool first = true;
    for (const auto& s : xs) { if (!first) out += sep; first = false; out += al_str(s); }
    return out;
  } else { (void)xs; (void)sep; return {}; }
}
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
inline std::string al_sha256(const std::string&) { return std::string(32, '\0'); }
template <typename C> inline std::string al_bytes_concat(const C& xs) {
  if constexpr (requires { xs.begin(); xs.end(); } && !std::is_same_v<std::decay_t<C>, std::string>) {
    std::string out; for (const auto& s : xs) out += al_str(s); return out;
  } else { (void)xs; return {}; }
}
inline std::string al_bytes_byte(int64_t b) { return std::string(1, static_cast<char>(b & 255)); }
inline int64_t al_bytes_find_byte(const std::string& s, int64_t start, int64_t b) {
  if (start < 0 || static_cast<std::size_t>(start) >= s.size()) return -1;
  const auto pos = s.find(static_cast<char>(b & 255), static_cast<std::size_t>(start));
  return pos == std::string::npos ? -1 : static_cast<int64_t>(pos);
}
inline int64_t al_bytes_skip_ws(const std::string& s, int64_t i) {
  while (i >= 0 && static_cast<std::size_t>(i) < s.size()) {
    const unsigned char c = static_cast<unsigned char>(s[static_cast<std::size_t>(i)]);
    if (c == 32 || c == 9 || c == 10 || c == 13) ++i; else break;
  }
  return i;
}
inline int64_t al_bytes_scan_atom(const std::string& s, int64_t i) {
  while (i >= 0 && static_cast<std::size_t>(i) < s.size()) {
    const unsigned char c = static_cast<unsigned char>(s[static_cast<std::size_t>(i)]);
    if (c <= 32 || c == '(' || c == ')' || c == '"' || c == ';') break;
    ++i;
  }
  return i;
}
template <typename F> inline std::vector<AlVal> al_try(F&& fn) { return {AlVal(fn())}; }
inline std::vector<AlVal> al_try_parse_lisp(const std::string&) { return {}; }
inline std::string al_read_file(const std::string&) { return {}; }
inline AlVal al_write_stdout(const std::string&) { return nullptr; }
inline AlVal al_print_err(const AlVal&) { return nullptr; }
inline std::vector<AlVal> al_sys_exec(const AlVal&, const std::string&) { return {}; }
inline AlVal al_sys_stat(const std::string&) { return nullptr; }

/// List of strings (CLI arguments, path segments, module names).
using XarStrList = std::vector<std::string>;

/// CLI option map storing boolean flags, optional string paths, and forwarded arg lists.
using XarOpts = std::unordered_map<std::string, AlVal>;

/// Set of string names backed by a bool-valued map.
using XarStrSet = std::unordered_map<std::string, bool>;

/// Boolean-tagged result pair: (t . value) on success or (nil . error-message) on failure.
using XarResult = std::pair<bool, AlVal>;

/// Symbol-tagged result pair: ('ok . value), ('err . msg), ('sec . msg), or ('missing . nil).
using XarTagResult = std::pair<AlSym, AlVal>;

/// Tagged tuple vector returned by compilation or self-test helpers.
using XarVecRes = std::vector<AlVal>;

[[nodiscard]] AlVal xar_try_stat(std::string path);
[[nodiscard]] bool xar_executable_p(std::string path);
[[nodiscard]] AlVal xar_realpath(AlVal path);
[[nodiscard]] AlVal xar_apple_os_symlink_target(std::string p);
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal> xar_fast_scan_mod_children(std::string txt, int64_t i, int64_t n, AlVal cur_mod, XarStrSet seen_imps, XarStrList imps_rev);
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xar_fast_scan_top(std::string txt, int64_t i, int64_t n, XarStrSet inlines, XarStrSet seen_imps, XarStrList imps_rev);
[[nodiscard]] bool xar_mods_forms_inert_p(AlVal forms);

/// Short-circuiting Result binder: (t . val) binds val; (nil . err) returns early.
// macro
[[nodiscard]] AlVal xar_let_ok(auto bnds, const std::vector<AlVal>& body) {
  if (al_is_null(bnds)) {
    if (al_list_empty(al_tail(body))) {
      return al_head(body);
    } else {
      return al_quasiquote(sexp(al_sym("progn"), al_unquote_splice(body)));
    }
  } else {
    const auto b = al_head(bnds);
    return al_quasiquote(sexp(
      al_sym("let"),
      sexp(sexp(al_sym("res#"), al_unquote(al_nth(int64_t{1}, b)))),
      sexp(
        al_sym("if"),
        sexp(al_sym("null"), sexp(al_sym("car"), al_sym("res#"))),
        al_sym("res#"),
        sexp(
          al_sym("let"),
          sexp(sexp(al_unquote(al_head(b)), sexp(al_sym("cdr"), al_sym("res#")))),
          sexp(al_sym("xar-let-ok"), al_unquote(al_tail(bnds)), al_unquote_splice(body))
        )
      )
    ));
  }
}

/// Result binder invoking custom error handler (evar ebody) on (nil . err).
// macro
[[nodiscard]] AlVal xar_let_ok_with(auto err_spec, auto bnds, const std::vector<AlVal>& body) {
  if (al_is_null(bnds)) {
    if (al_list_empty(al_tail(body))) {
      return al_head(body);
    } else {
      return al_quasiquote(sexp(al_sym("progn"), al_unquote_splice(body)));
    }
  } else {
    const auto b = al_head(bnds);
    const auto evar = al_head(err_spec);
    const auto ebody = al_head(al_tail(err_spec));
    return al_quasiquote(sexp(
      al_sym("let"),
      sexp(sexp(al_sym("res#"), al_unquote(al_nth(int64_t{1}, b)))),
      sexp(
        al_sym("if"),
        sexp(al_sym("null"), sexp(al_sym("car"), al_sym("res#"))),
        sexp(
          al_sym("let"),
          sexp(sexp(al_unquote(evar), sexp(al_sym("cdr"), al_sym("res#")))),
          al_unquote(ebody)
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_unquote(al_head(b)), sexp(al_sym("cdr"), al_sym("res#")))),
          sexp(
            al_sym("xar-let-ok-with"),
            al_unquote(err_spec),
            al_unquote(al_tail(bnds)),
            al_unquote_splice(body)
          )
        )
      )
    ));
  }
}

/// Tagged-error binder invoking custom error handler (evar ebody) on ('err . msg).
// macro
[[nodiscard]] AlVal xar_let_err_with(auto err_spec, auto bnds, const std::vector<AlVal>& body) {
  if (al_is_null(bnds)) {
    if (al_list_empty(al_tail(body))) {
      return al_head(body);
    } else {
      return al_quasiquote(sexp(al_sym("progn"), al_unquote_splice(body)));
    }
  } else {
    const auto b = al_head(bnds);
    const auto evar = al_head(err_spec);
    const auto ebody = al_head(al_tail(err_spec));
    return al_quasiquote(sexp(
      al_sym("let"),
      sexp(sexp(al_sym("res#"), al_unquote(al_nth(int64_t{1}, b)))),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("eq"),
          sexp(al_sym("car"), al_sym("res#")),
          sexp(al_sym("quote"), al_sym("err"))
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_unquote(evar), sexp(al_sym("cdr"), al_sym("res#")))),
          al_unquote(ebody)
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_unquote(al_head(b)), sexp(al_sym("cdr"), al_sym("res#")))),
          sexp(
            al_sym("xar-let-err-with"),
            al_unquote(err_spec),
            al_unquote(al_tail(bnds)),
            al_unquote_splice(body)
          )
        )
      )
    ));
  }
}

/// Run a child alien-run with the shared BASE command prefix followed by the given arguments.
// macro
[[nodiscard]] AlVal xar_m_st_run(auto base, const std::vector<AlVal>& args) {
  return al_quasiquote(sexp(
    al_sym("xar-st-exec"),
    sexp(al_sym("append"), al_unquote(base), sexp(al_sym("list"), al_unquote_splice(args)))
  ));
}

/// True when a child run exited 0.
// macro
[[nodiscard]] AlVal xar_m_rc0(auto r) {
  return al_quasiquote(sexp(
    al_sym("fx="),
    sexp(al_sym("vec-get-or"), al_unquote(r), int64_t{0}, int64_t{1}),
    int64_t{0}
  ));
}

/// True when a child run exited 0 and printed exactly OUT on stdout.
// macro
[[nodiscard]] AlVal xar_m_ok_out(auto r, auto out) {
  return al_quasiquote(sexp(
    al_sym("and"),
    sexp(
      al_sym("fx="),
      sexp(al_sym("vec-get-or"), al_unquote(r), int64_t{0}, int64_t{1}),
      int64_t{0}
    ),
    sexp(
      al_sym("equal"),
      sexp(al_sym("vec-get-or"), al_unquote(r), int64_t{1}, ""),
      al_unquote(out)
    )
  ));
}

/// True when a child run failed with a nonzero exit and its stderr mentions SUB.
// macro
[[nodiscard]] AlVal xar_m_fail_has(auto r, auto sub) {
  return al_quasiquote(sexp(
    al_sym("and"),
    sexp(
      al_sym("not"),
      sexp(
        al_sym("fx="),
        sexp(al_sym("vec-get-or"), al_unquote(r), int64_t{0}, int64_t{0}),
        int64_t{0}
      )
    ),
    sexp(
      al_sym("xar-str-contains-p"),
      sexp(al_sym("vec-get-or"), al_unquote(r), int64_t{2}, ""),
      al_unquote(sub)
    )
  ));
}

/// Run a child alien-run like `xar-m-st-run`, but from working directory DIR (with CDPATH cleared).
// macro
[[nodiscard]] AlVal xar_m_st_run_in(auto dir, auto base, const std::vector<AlVal>& args) {
  return al_quasiquote(sexp(
    al_sym("xar-st-exec"),
    sexp(
      al_sym("append"),
      sexp(
        al_sym("list"),
        "/bin/sh",
        "-c",
        "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"",
        "_",
        al_unquote(dir)
      ),
      al_unquote(base),
      sexp(al_sym("list"), al_unquote_splice(args))
    )
  ));
}

/// A child run's stdout with one trailing newline stripped (e.g. a `--build-only` binary path).
// macro
[[nodiscard]] AlVal xar_m_out1(auto r) {
  return al_quasiquote(sexp(
    al_sym("xar-strip-one-nl"),
    sexp(al_sym("vec-get-or"), al_unquote(r), int64_t{1}, "")
  ));
}

/// True when every listed child run failed with a nonzero exit and mentions SUB on stderr.
// macro
[[nodiscard]] AlVal xar_m_all_fail_has(auto sub, const std::vector<AlVal>& rs) {
  if (al_list_empty(al_tail(rs))) {
    return al_quasiquote(sexp(al_sym("xar-m-fail-has"), al_unquote(al_head(rs)), al_unquote(sub)));
  } else {
    return al_quasiquote(sexp(
      al_sym("and"),
      sexp(al_sym("xar-m-fail-has"), al_unquote(al_head(rs)), al_unquote(sub)),
      sexp(al_sym("xar-m-all-fail-has"), al_unquote(sub), al_unquote_splice(al_tail(rs)))
    ));
  }
}

/// Render a child run's exit code (-1 when absent) for failure diagnostics.
// macro
[[nodiscard]] AlVal xar_m_rc_str(auto r) {
  return al_quasiquote(sexp(al_sym("str"), sexp(al_sym("vec-get-or"), al_unquote(r), int64_t{0}, int64_t{-1})));
}

/// Build an internal shell command without inherited Bash options.
[[nodiscard]] XarStrList xar_shell_argv(XarStrList args) {
  return al_append(al_list("env", "-u", "SHELLOPTS", "-u", "BASHOPTS", "/bin/sh", "-c"), args);
}

/// Write non-empty raw bytes to stdout verbatim via write-stdout without adding a trailing newline.
// effects: (!io !try)
[[nodiscard]] AlVal xar_write_stdout(std::string s) {
  if (al_len(s) == int64_t{0}) {
    return nullptr;
  } else {
    [[maybe_unused]] const auto _r = al_try([=]() -> AlVal {
      return al_write_stdout(s);
    });
    return nullptr;
  }
}

/// Build an argv invoking /bin/sh -c with SHELLOPTS and BASHOPTS stripped so caller shell options cannot alter internal helpers.
[[nodiscard]] XarStrList xar_safe_sh_argv(std::string script, XarStrList args) {
  return al_cons("/usr/bin/env", al_cons("-u", al_cons("SHELLOPTS", al_cons("-u", al_cons("BASHOPTS", al_cons("/bin/sh", al_cons("-c", al_cons(script, args))))))));
}

/// Write non-empty raw bytes to fd 2 without adding a trailing newline (zero-fork print-err when LF-terminated).
// effects: (!io !fs-ro !exec !try)
[[nodiscard]] AlVal xar_print_err_raw(std::string s, int64_t n) {
  if (al_at(s, al_fx_sub(n, int64_t{1})) == int64_t{10}) {
    return al_print_err(al_sub(s, int64_t{0}, al_fx_sub(n, int64_t{1})));
  } else {
    const auto cat_bin = (xar_executable_p("/usr/bin/cat") ? "/usr/bin/cat" : "/bin/cat");
    const auto cmd = xar_shell_argv(XarStrList{al_cat("exec ", cat_bin, " >&2")});
    const auto sp = al_try([=]() -> AlVal {
      return proc_spawn(cmd);
    });
    if (!(al_eq(al_at_c<0>(sp), al_sym("ok")))) {
      return al_print_err(s);
    } else {
      const auto h = al_at_c<1>(sp);
      const auto wr = al_try([=]() -> AlVal {
        (void)(proc_write(h, s));
        (void)(proc_write(h, nullptr));
        return true;
      });
      [[maybe_unused]] const auto _cl = [&]() -> AlVal {
        if (al_eq(al_at_c<0>(wr), al_sym("ok"))) {
          return nullptr;
        } else {
          return al_try([=]() -> AlVal {
            return proc_write(h, nullptr);
          });
        }
      }();
      const auto wt = al_try([=]() -> AlVal {
        return proc_wait(h);
      });
      if (al_eq(al_at_c<0>(wr), al_sym("ok")) &&
        al_eq(al_at_c<0>(wt), al_sym("ok")) &&
        (al_at_c<1>(wt) == int64_t{0})) {
        return nullptr;
      } else {
        return al_print_err(s);
      }
    }
  }
}

/// Write non-empty text to stderr when /dev/stderr exists, falling back to stdout otherwise.
// effects: (!io !fs-ro !exec !try)
[[nodiscard]] AlVal xar_write_stderr(std::string s) {
  const auto n = al_len(s);
  if (n == int64_t{0}) {
    return nullptr;
  } else if (!al_is_null(xar_try_stat("/dev/stderr"))) {
    return xar_print_err_raw(s, n);
  } else {
    return xar_write_stdout(s);
  }
}

/// Relay captured child stdout and stderr faithfully without adding spurious blank lines or trailing newlines.
// effects: (!io !fs-ro !exec !try)
[[nodiscard]] AlVal xar_forward_io(std::string out, std::string err) {
  (void)(xar_write_stdout(out));
  (void)(xar_write_stderr(err));
  return nullptr;
}

/// Convert negative signal exit codes from sys-exec into standard POSIX 128+sig status codes.
[[nodiscard]] int64_t xar_norm_rc(int64_t rc) {
  if (rc < int64_t{0}) {
    return al_fx_add(int64_t{128}, al_fx_sub(int64_t{0}, rc));
  } else {
    return rc;
  }
}

/// Print an alien-run error line to stderr and return the requested process exit code.
// effects: (!io !fs-ro !exec !try)
[[nodiscard]] int64_t xar_err(std::string msg, int64_t code) {
  (void)(xar_write_stderr(al_cat("alien-run: error: ", msg, "\n")));
  return code;
}

/// Encode a 4-bit nibble (0..15) as a lowercase hexadecimal ASCII byte.
[[nodiscard]] std::string xar_hex_nibble(int64_t v) {
  if (v < int64_t{10}) {
    return al_bytes_byte(al_fx_add(int64_t{48}, v));
  } else {
    return al_bytes_byte(al_fx_add(int64_t{87}, v));
  }
}

/// Decode a lowercase hexadecimal ASCII byte into 0..15, or -1 if invalid.
[[nodiscard]] AlVal xar_hex_val(auto c) {
  if ((c >= int64_t{48}) && (c <= int64_t{57})) {
    return al_fx_sub(c, int64_t{48});
  } else if ((c >= int64_t{97}) && (c <= int64_t{102})) {
    return al_fx_sub(c, int64_t{87});
  } else {
    return int64_t{-1};
  }
}

/// Tail-recursively convert a raw byte string into a lowercase hexadecimal string.
[[nodiscard]] std::string xar_bytes_to_hex_loop(std::string b, int64_t i, int64_t n, XarStrList acc) {
  if (i >= n) {
    return al_bytes_concat(al_reverse(acc));
  } else {
    const auto c = al_at(b, i);
    return xar_bytes_to_hex_loop(
      b,
      al_fx_add(i, int64_t{1}),
      n,
      al_cons(xar_hex_nibble((c & int64_t{15})), al_cons(xar_hex_nibble((al_shr(c, int64_t{4}) & int64_t{15})), acc))
    );
  }
}

/// Compute the lowercase 64-character hexadecimal SHA-256 digest of a byte string using builtin sha256.
[[nodiscard]] std::string xar_sha256_hex(std::string s) {
  const auto raw = al_sha256(s);
  return xar_bytes_to_hex_loop(raw, int64_t{0}, al_len(raw), {});
}

/// Test whether an ASCII byte code is a lowercase hexadecimal digit ('0'-'9' or 'a'-'f').
[[nodiscard]] bool xar_hex_char_p(int64_t c) {
  return (((c >= int64_t{48}) && (c <= int64_t{57})) || ((c >= int64_t{97}) && (c <= int64_t{102})));
}

/// Test whether an ASCII byte code is a decimal digit ('0'-'9').
[[nodiscard]] bool xar_digit_byte_p(int64_t c) {
  return ((c >= int64_t{48}) && (c <= int64_t{57}));
}

/// Tail-recursively verify that every byte of a string satisfies a checked byte predicate.
[[nodiscard]] bool xar_str_all_bytes_loop(std::string s, int64_t i, int64_t n, std::function<bool(int64_t)> pred) {
  if (i >= n) {
    return true;
  } else if (al_truthy(pred(al_at(s, i)))) {
    return xar_str_all_bytes_loop(s, al_fx_add(i, int64_t{1}), n, pred);
  } else {
    return false;
  }
}

/// Validate that a string is a well-formed 64-character lowercase hexadecimal SHA-256 digest.
[[nodiscard]] bool xar_hex64_p(AlVal s) {
  return (al_is_str(s) &&
    (al_len(s) == int64_t{64}) &&
    xar_str_all_bytes_loop(s, int64_t{0}, int64_t{64}, xar_hex_char_p));
}

/// Identify unsafe ASCII control bytes (NUL..US including CR/LF/TAB, plus DEL) rejected in paths and flags.
[[nodiscard]] bool xar_bad_ctrl_byte_p(int64_t cc) {
  return ((cc < int64_t{32}) || (cc == int64_t{127}));
}

/// Reject ASCII control bytes without going through generic sequence indexing.
[[nodiscard]] bool xar_has_bad_ctrl_loop(std::string s, int64_t i, int64_t n) {
  if (i >= n) {
    return false;
  } else if (xar_bad_ctrl_byte_p(al_at(s, i))) {
    return true;
  } else {
    return xar_has_bad_ctrl_loop(s, al_fx_add(i, int64_t{1}), n);
  }
}

/// Return true if a string contains any unsafe control byte.
[[nodiscard]] bool xar_has_bad_ctrl_p(AlVal s) {
  if (al_is_null(s)) {
    return false;
  } else {
    return xar_has_bad_ctrl_loop(s, int64_t{0}, al_len(s));
  }
}

/// Strip at most one trailing LF byte without altering leading or trailing spaces in filenames.
[[nodiscard]] std::string xar_strip_one_nl(AlVal s) {
  if (al_is_null(s)) {
    return "";
  } else {
    const auto n = al_len(s);
    if ((n > int64_t{0}) && (al_at(s, al_fx_sub(n, int64_t{1})) == int64_t{10})) {
      return al_sub(s, int64_t{0}, al_fx_sub(n, int64_t{1}));
    } else {
      return al_narrow<std::string>(s);
    }
  }
}

/// Validate that a string is a non-empty unsigned ASCII decimal integer.
[[nodiscard]] bool xar_uint_str_p(AlVal s) {
  return (al_is_str(s) &&
    (al_len(s) > int64_t{0}) &&
    xar_str_all_bytes_loop(s, int64_t{0}, al_len(s), xar_digit_byte_p));
}

/// Check whether a byte code is ASCII whitespace (space, tab, LF, CR).
[[nodiscard]] bool xar_ws_byte_p(int64_t cc) {
  return ((cc == int64_t{32}) || (cc == int64_t{9}) || (cc == int64_t{10}) || (cc == int64_t{13}));
}

/// Retreat past trailing ASCII whitespace to find the trimmed exclusive end index.
[[nodiscard]] int64_t xar_trim_right(std::string s, int64_t lo, int64_t hi) {
  if (hi <= lo) {
    return lo;
  } else if (xar_ws_byte_p(al_at(s, al_fx_sub(hi, int64_t{1})))) {
    return xar_trim_right(s, lo, al_fx_sub(hi, int64_t{1}));
  } else {
    return hi;
  }
}

/// Strip leading and trailing ASCII whitespace, returning empty string for nil.
[[nodiscard]] std::string xar_trim(AlVal s) {
  if (al_is_null(s)) {
    return "";
  } else {
    const auto n = al_len(s);
    const auto lo = al_bytes_skip_ws(s, int64_t{0});
    const auto hi = xar_trim_right(s, lo, n);
    return al_sub(s, lo, hi);
  }
}

/// Scan backward to find the last '/' separator in a path, or -1 if none.
[[nodiscard]] int64_t xar_last_slash(std::string s, int64_t i) {
  if (i < int64_t{0}) {
    return int64_t{-1};
  } else if (al_at(s, i) == int64_t{47}) {
    return i;
  } else {
    return xar_last_slash(s, al_fx_sub(i, int64_t{1}));
  }
}

/// Strip trailing slashes from a POSIX path while preserving root "/".
[[nodiscard]] std::string xar_strip_trailing_slashes(std::string path, int64_t hi) {
  if ((hi > int64_t{1}) && (al_at(path, al_fx_sub(hi, int64_t{1})) == int64_t{47})) {
    return xar_strip_trailing_slashes(path, al_fx_sub(hi, int64_t{1}));
  } else {
    return al_sub(path, int64_t{0}, hi);
  }
}

/// Return the parent directory portion of a POSIX path.
[[nodiscard]] std::string xar_dirname(AlVal path) {
  if (al_is_null(path) || (al_len(path) == int64_t{0})) {
    return ".";
  } else {
    const auto clean = xar_strip_trailing_slashes(path, al_len(path));
    const auto n = al_len(clean);
    const auto idx = xar_last_slash(clean, al_fx_sub(n, int64_t{1}));
    if (idx < int64_t{0}) {
      return ".";
    } else if (idx == int64_t{0}) {
      return "/";
    } else {
      return al_sub(clean, int64_t{0}, idx);
    }
  }
}

/// Return the final path component of a POSIX path after stripping trailing slashes.
[[nodiscard]] std::string xar_basename(AlVal path) {
  if (al_is_null(path) || (al_len(path) == int64_t{0})) {
    return "";
  } else {
    const auto clean = xar_strip_trailing_slashes(path, al_len(path));
    const auto n = al_len(clean);
    const auto idx = xar_last_slash(clean, al_fx_sub(n, int64_t{1}));
    if (idx < int64_t{0}) {
      return clean;
    } else {
      return al_sub(clean, al_fx_add(idx, int64_t{1}), n);
    }
  }
}

/// Join a directory and child entry name with a single slash separator.
[[nodiscard]] std::string xar_path_join(std::string dir, std::string name) {
  const auto n = al_len(dir);
  if (n == int64_t{0}) {
    return name;
  } else if (al_at(dir, int64_t{-1}) == int64_t{47}) {
    return al_cat(dir, name);
  } else {
    return al_cat(dir, "/", name);
  }
}

/// Check whether a path is non-empty and starts with '/'.
[[nodiscard]] bool xar_abs_path_p(AlVal p) {
  return ((!al_is_null(p)) && (al_len(p) > int64_t{0}) && (al_at_c<0>(p) == int64_t{47}));
}

/// Prefix a bare filename with "./" so execve and downstream tools never mistake it for a PATH lookup or flag.
[[nodiscard]] AlVal xar_explicit_path(AlVal p) {
  if (al_is_null(p) ||
    (al_len(p) == int64_t{0}) ||
    (xar_last_slash(p, al_fx_sub(al_len(p), int64_t{1})) >= int64_t{0})) {
    return p;
  } else {
    return al_cat("./", p);
  }
}

/// Test whether a CLI token begins with '-'.
[[nodiscard]] bool xar_starts_with_dash_p(AlVal s) {
  return ((!al_is_null(s)) && (al_len(s) > int64_t{0}) && (al_at_c<0>(s) == int64_t{45}));
}

/// Compare needle bytes against haystack starting at pos.
[[nodiscard]] bool xar_match_at_loop(std::string hay, int64_t pos, std::string needle, int64_t j, int64_t nlen) {
  if (j >= nlen) {
    return true;
  } else if (al_at(hay, al_fx_add(pos, j)) == al_at(needle, j)) {
    return xar_match_at_loop(hay, pos, needle, al_fx_add(j, int64_t{1}), nlen);
  } else {
    return false;
  }
}

/// Return true if needle occurs anywhere inside haystack.
[[nodiscard]] bool xar_str_contains_p(AlVal hay, AlVal needle) {
  return ((!al_is_null(hay)) &&
    (!al_is_null(needle)) &&
    (al_string_find(hay, needle, int64_t{0}) >= int64_t{0}));
}

/// Test list membership by structural equality.
template <typename A = AlVal>
[[nodiscard]] bool xar_str_list_contains_p(std::vector<A> xs, A target) {
  if (al_list_empty(xs)) {
    return false;
  } else if (al_equal(al_head(xs), target)) {
    return true;
  } else {
    return xar_str_list_contains_p(al_tail(xs), target);
  }
}

/// Format a nanosecond duration as milliseconds rounded to one decimal place.
[[nodiscard]] std::string xar_format_ms(int64_t dt_ns) {
  const auto safe_dt = ((dt_ns < int64_t{0}) ? int64_t{0} : dt_ns);
  const auto tenths = al_div((safe_dt + int64_t{50000}), int64_t{100000});
  const auto whole = al_div(tenths, int64_t{10});
  const auto frac = al_mod(tenths, int64_t{10});
  return al_cat(al_str(whole), ".", al_str(frac));
}

/// Lowercase the first character of a parse-lisp error message for consistent formatting.
[[nodiscard]] AlVal xar_lc_first(AlVal msg) {
  if (al_is_str(msg) && (al_len(msg) > int64_t{0})) {
    return al_cat(al_string_downcase(al_sub(msg, int64_t{0}, int64_t{1})), al_sub(msg, int64_t{1}, al_len(msg)));
  } else {
    return msg;
  }
}

/// Split a path into non-empty segments without allocating for repeated slashes.
[[nodiscard]] XarStrList xar_split_slashes_loop(std::string s, int64_t start, int64_t n, XarStrList acc) {
  if (start >= n) {
    return al_reverse(acc);
  } else {
    const auto hit = al_bytes_find_byte(s, start, int64_t{47});
    if (hit < int64_t{0}) {
      return al_reverse(al_cons(al_sub(s, start, n), acc));
    } else if (hit == start) {
      return xar_split_slashes_loop(s, al_fx_add(start, int64_t{1}), n, acc);
    } else {
      return xar_split_slashes_loop(
        s,
        al_fx_add(hit, int64_t{1}),
        n,
        al_cons(al_sub(s, start, hit), acc)
      );
    }
  }
}

/// Split a POSIX path on '/' while omitting empty segments and preserving spaces inside segments.
[[nodiscard]] AlVal xar_split_slashes(auto s) {
  if (al_is_null(s)) {
    return nullptr;
  } else {
    return xar_split_slashes_loop(al_narrow<std::string>(s), int64_t{0}, al_len(s), {});
  }
}

/// Check whether a segment list contains "." or ".." dot-traversal segments.
[[nodiscard]] AlVal xar_has_dot_seg_p(auto segs) {
  if (al_is_null(segs)) {
    return nullptr;
  } else if (al_equal(al_head(segs), ".") || al_equal(al_head(segs), "..")) {
    return true;
  } else {
    return xar_has_dot_seg_p(al_tail(segs));
  }
}

/// Safely read a file under xa-try, converting runtime I/O errors into (nil . msg).
// effects: (!fs-ro !try)
[[nodiscard]] XarResult xar_try_read_file(std::string path) {
  const auto r = al_try([=]() -> AlVal {
    return al_read_file(path);
  });
  if (al_eq(al_vec_get_or(r, int64_t{0}, al_sym("err")), al_sym("ok"))) {
    return XarResult{true, al_vec_get_or(r, int64_t{1}, "")};
  } else {
    const auto ev = al_vec_get_or(r, int64_t{1}, "read error");
    return XarResult{nullptr, al_cat("cannot read ", path, ": ", al_if(al_is_str(ev), [&]() { return ev; }, [&]() { return al_format_sexp(ev); }))};
  }
}

/// Safely read a regular file via non-blocking mmap-file under xa-try, returning (t . bytes) or (nil . msg).
// effects: (!fs-ro !try)
[[nodiscard]] XarResult xar_try_mmap_file(std::string path) {
  const auto r = al_try([=]() -> AlVal {
    return al_read_file(path);
  });
  if (al_eq(al_vec_get_or(r, int64_t{0}, al_sym("err")), al_sym("ok"))) {
    return XarResult{true, al_vec_get_or(r, int64_t{1}, "")};
  } else {
    const auto ev = al_vec_get_or(r, int64_t{1}, "read error");
    return XarResult{nullptr, al_cat("cannot read ", path, ": ", al_if(al_is_str(ev), [&]() { return ev; }, [&]() { return al_format_sexp(ev); }))};
  }
}

/// Read /proc/self/environ once for zero-fork environment lookups, returning (t . buf) or nil.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xar_load_proc_env() {
  const auto r = xar_try_read_file("/proc/self/environ");
  if (al_truthy(al_head(r))) {
    return r;
  } else {
    return nullptr;
  }
}

/// Scan NUL-delimited KEY=VAL records in /proc/self/environ for an exact variable name match.
[[nodiscard]] AlVal xar_proc_env_find_loop(auto buf, auto pos, auto n, auto name, auto nlen) {
  if (pos >= n) {
    return nullptr;
  } else {
    const auto nul = al_bytes_find_byte(buf, pos, int64_t{0});
    const auto end = al_if((nul < int64_t{0}), [&]() { return n; }, [&]() { return nul; });
    const auto elen = al_fx_sub(end, pos);
    if ((elen > nlen) &&
      (al_at(buf, al_fx_add(pos, nlen)) == int64_t{61}) &&
      al_string_eq_at(buf, pos, name)) {
      return al_cons(true, al_sub(buf, al_fx_add(pos, al_fx_add(nlen, int64_t{1})), end));
    } else {
      return xar_proc_env_find_loop(buf, al_fx_add(end, int64_t{1}), n, name, nlen);
    }
  }
}

/// Look up an environment variable from cached /proc/self/environ bytes, falling back to /bin/sh if procfs is absent.
// effects: !exec
[[nodiscard]] AlVal xar_getenv(auto proc_env, auto name) {
  if (!al_is_null(proc_env)) {
    const auto buf = al_tail(proc_env);
    const auto hit = xar_proc_env_find_loop(buf, int64_t{0}, al_len(buf), name, al_len(name));
    if (al_is_null(hit)) {
      return nullptr;
    } else {
      return al_tail(hit);
    }
  } else {
    const auto sh_cmd = "IFS=' \t\n'; set -f; unset -f '[' test printf 2>/dev/null; case \"$1\" in ''|[!A-Za-z_]*|*[!A-Za-z0-9_]*) exit 2;; esac; eval \"if [ \\\"\\${$1+x}\\\" = x ]; then printf '%s' \\\"\\$$1\\\"; exit 0; else exit 1; fi\"";
    const auto ex = al_sys_exec(xar_safe_sh_argv(sh_cmd, XarStrList{"_", name}), "");
    if (al_nth(int64_t{0}, ex) == int64_t{0}) {
      return al_nth(int64_t{1}, ex);
    } else {
      return nullptr;
    }
  }
}

/// Split a single line on ASCII space/tab into non-empty tokens for /proc/self/status parsing.
[[nodiscard]] AlVal xar_split_ws_loop(auto s, auto i, auto n, auto start, auto acc) {
  if (i >= n) {
    return al_reverse(al_if((i > start), [&]() { return al_cons(al_sub(s, start, i), acc); }, [&]() { return acc; }));
  } else if ((al_at(s, i) == int64_t{32}) || (al_at(s, i) == int64_t{9})) {
    return xar_split_ws_loop(
      s,
      al_fx_add(i, int64_t{1}),
      n,
      al_fx_add(i, int64_t{1}),
      al_if((i > start), [&]() { return al_cons(al_sub(s, start, i), acc); }, [&]() { return acc; })
    );
  } else {
    return xar_split_ws_loop(s, al_fx_add(i, int64_t{1}), n, start, acc);
  }
}

/// Parse Uid: and CapEff: lines from /proc/self/status to identify euid and DAC-bypass capabilities.
[[nodiscard]] AlVal xar_parse_proc_status_loop(auto buf, auto pos, auto n, auto uid_line, auto cap_line) {
  if ((pos >= n) || ((!al_is_null(uid_line)) && (!al_is_null(cap_line)))) {
    return al_cons(uid_line, cap_line);
  } else {
    const auto nl = al_bytes_find_byte(buf, pos, int64_t{10});
    const auto end = al_if((nl < int64_t{0}), [&]() { return n; }, [&]() { return nl; });
    const auto llen = al_fx_sub(end, pos);
    const auto nxt = al_if((nl < int64_t{0}), [&]() { return n; }, [&]() { return al_fx_add(nl, int64_t{1}); });
    if (al_is_null(uid_line) && (llen >= int64_t{4}) && al_string_eq_at(buf, pos, "Uid:")) {
      return xar_parse_proc_status_loop(
        buf,
        nxt,
        n,
        al_sub(buf, al_fx_add(pos, int64_t{4}), end),
        cap_line
      );
    } else if (al_is_null(cap_line) && (llen >= int64_t{7}) && al_string_eq_at(buf, pos, "CapEff:")) {
      return xar_parse_proc_status_loop(
        buf,
        nxt,
        n,
        uid_line,
        al_sub(buf, al_fx_add(pos, int64_t{7}), end)
      );
    } else {
      return xar_parse_proc_status_loop(buf, nxt, n, uid_line, cap_line);
    }
  }
}

/// Read /proc/self/status once and return #(ok uid-str unpriv-p), where unpriv-p guarantees kernel DAC enforces 0700/0600 ownership.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xar_load_proc_status() {
  const auto r = xar_try_read_file("/proc/self/status");
  if (al_is_null(al_head(r))) {
    return std::vector<AlVal>{nullptr, nullptr, nullptr};
  } else {
    const auto buf = al_tail(r);
    const auto parsed = xar_parse_proc_status_loop(buf, int64_t{0}, al_len(buf), nullptr, nullptr);
    const auto uid_raw = al_head(parsed);
    const auto cap_raw = al_tail(parsed);
    if (al_is_null(uid_raw) || al_is_null(cap_raw)) {
      return std::vector<AlVal>{nullptr, nullptr, nullptr};
    } else {
      const auto utoks = xar_split_ws_loop(uid_raw, int64_t{0}, al_len(uid_raw), int64_t{0}, nullptr);
      const auto cap_s = xar_trim(cap_raw);
      if ((al_len(utoks) < int64_t{4}) ||
        (!(xar_uint_str_p(al_nth(int64_t{0}, utoks)))) ||
        (!(xar_uint_str_p(al_nth(int64_t{1}, utoks)))) ||
        (!(xar_uint_str_p(al_nth(int64_t{3}, utoks)))) ||
        (!(al_len(cap_s) == int64_t{16})) ||
        (!(xar_str_all_bytes_loop(cap_s, int64_t{0}, int64_t{16}, xar_hex_char_p)))) {
        return std::vector<AlVal>{nullptr, nullptr, nullptr};
      } else {
        const auto ruid = al_nth(int64_t{0}, utoks);
        const auto euid = al_nth(int64_t{1}, utoks);
        const auto fsuid = al_nth(int64_t{3}, utoks);
        const auto last_nib = xar_hex_val(al_at_c<15>(cap_s));
        const auto unpriv = (al_equal(ruid, euid) &&
          al_equal(euid, fsuid) &&
          (!(al_equal(euid, "0"))) &&
          (last_nib >= int64_t{0}) &&
          ((last_nib & int64_t{6}) == int64_t{0}));
        return std::vector<AlVal>{true, euid, unpriv};
      }
    }
  }
}

/// Skip k single-space-delimited fields starting at pos within [pos, end), returning the start index of the next field or -1.
[[nodiscard]] AlVal xar_skip_spaces_loop(auto buf, auto pos, auto end, auto k) {
  if (k <= int64_t{0}) {
    return pos;
  } else if (pos >= end) {
    return int64_t{-1};
  } else {
    const auto sp = al_bytes_find_byte(buf, pos, int64_t{32});
    if ((sp < int64_t{0}) || (sp >= end)) {
      return int64_t{-1};
    } else {
      return xar_skip_spaces_loop(buf, al_fx_add(sp, int64_t{1}), end, al_fx_sub(k, int64_t{1}));
    }
  }
}

/// Parse a non-empty unsigned decimal integer in buf[pos..end) (at most 15 digits), returning nil on invalid bytes.
[[nodiscard]] AlVal xar_parse_uint_slice_loop(auto buf, auto i, auto end, auto acc) {
  if (i >= end) {
    return acc;
  } else {
    const auto c = al_at(buf, i);
    if ((c >= int64_t{48}) && (c <= int64_t{57})) {
      return xar_parse_uint_slice_loop(
        buf,
        al_fx_add(i, int64_t{1}),
        end,
        al_fx_add(al_fx_mul(acc, int64_t{10}), al_fx_sub(c, int64_t{48}))
      );
    } else {
      return nullptr;
    }
  }
}

/// Parse an unsigned fixnum decimal integer from buf[pos..end), or return nil if empty, too long, or non-numeric.
[[nodiscard]] AlVal xar_parse_uint_slice(auto buf, auto pos, auto end) {
  const auto n = al_fx_sub(end, pos);
  if ((n <= int64_t{0}) || (n > int64_t{15})) {
    return nullptr;
  } else {
    return xar_parse_uint_slice_loop(buf, pos, end, int64_t{0});
  }
}

/// Test in-place (zero allocations) whether buf[mp-s..mp-e) is a path-boundary prefix of canonical path p.
[[nodiscard]] AlVal xar_mount_prefix_at_p(auto buf, auto mp_s, auto mp_e, auto p, auto plen) {
  const auto mlen = al_fx_sub(mp_e, mp_s);
  if (mlen <= int64_t{0}) {
    return nullptr;
  } else if ((mlen == int64_t{1}) && (al_at(buf, mp_s) == int64_t{47})) {
    return xar_abs_path_p(p);
  } else if (mlen > plen) {
    return nullptr;
  } else if (mlen == plen) {
    return xar_match_at_loop(
      al_narrow<std::string>(buf),
      al_narrow<int64_t>(mp_s),
      al_narrow<std::string>(p),
      int64_t{0},
      mlen
    );
  } else {
    return ((al_at(p, mlen) == int64_t{47}) &&
      xar_match_at_loop(
        al_narrow<std::string>(buf),
        al_narrow<int64_t>(mp_s),
        al_narrow<std::string>(p),
        int64_t{0},
        mlen
      ));
  }
}

/// Locate the first matching mountinfo separator without accepting any hit past this line.
/// Extract (fstype . super-options) from the same line, or return nil if malformed.
[[nodiscard]] AlVal xar_mountinfo_tail_in_line(std::string buf, int64_t pos, int64_t end) {
  const auto dash = al_string_find(buf, " - ", pos);
  if ((dash < int64_t{0}) || (dash > al_fx_sub(end, int64_t{3}))) {
    return nullptr;
  } else {
    const auto ft_s = al_fx_add(dash, int64_t{3});
    const auto sp1 = al_bytes_find_byte(buf, ft_s, int64_t{32});
    const auto ft_e = al_if(((sp1 < int64_t{0}) || (sp1 > end)), [&]() { return end; }, [&]() { return sp1; });
    if (ft_e <= ft_s) {
      return nullptr;
    } else {
      const auto ft = al_sub(buf, ft_s, ft_e);
      const auto src_s = al_if((ft_e < end), [&]() { return al_fx_add(ft_e, int64_t{1}); }, [&]() { return end; });
      const auto sp2 = ((src_s < end) ? al_bytes_find_byte(buf, src_s, int64_t{32}) : int64_t{-1});
      const auto sb_s = al_if(((sp2 >= int64_t{0}) && (sp2 < end)), [&]() { return al_fx_add(sp2, int64_t{1}); }, [&]() { return end; });
      const auto sb_opts = al_if((sb_s < end), [&]() { return al_sub(buf, sb_s, end); }, [&]() { return ""; });
      return al_cons(ft, sb_opts);
    }
  }
}

/// Collect all /proc/self/mountinfo entries whose mount point is a path-boundary prefix of p, allocating only for matching lines.
/// Returns (t . entries) where each entry is #(mid pid mlen opts fstype sb-opts), or (nil . nil) on malformed matching lines.
[[nodiscard]] AlVal xar_mount_collect_loop(auto buf, auto pos, auto n, auto p, auto plen, auto acc) {
  if (pos >= n) {
    return al_cons(true, al_reverse(acc));
  } else {
    const auto nl = al_bytes_find_byte(buf, pos, int64_t{10});
    const auto end = al_if((nl < int64_t{0}), [&]() { return n; }, [&]() { return nl; });
    const auto nxt = al_if((nl < int64_t{0}), [&]() { return n; }, [&]() { return al_fx_add(nl, int64_t{1}); });
    const auto mp_s = xar_skip_spaces_loop(buf, pos, end, int64_t{4});
    if (mp_s < int64_t{0}) {
      return xar_mount_collect_loop(buf, nxt, n, p, plen, acc);
    } else {
      const auto mp_e = al_bytes_find_byte(buf, mp_s, int64_t{32});
      if ((mp_e < int64_t{0}) || (mp_e >= end)) {
        return xar_mount_collect_loop(buf, nxt, n, p, plen, acc);
      } else if (!(al_truthy(xar_mount_prefix_at_p(buf, mp_s, mp_e, p, plen)))) {
        return xar_mount_collect_loop(buf, nxt, n, p, plen, acc);
      } else {
        const auto sp0 = al_bytes_find_byte(buf, pos, int64_t{32});
        const auto sp1 = (((sp0 >= int64_t{0}) && (sp0 < end)) ? al_bytes_find_byte(buf, al_fx_add(sp0, int64_t{1}), int64_t{32}) : int64_t{-1});
        const auto mid = al_if(((sp0 >= int64_t{0}) && (sp0 < end)), [&]() { return xar_parse_uint_slice(buf, pos, sp0); }, [&]() { return nullptr; });
        const auto pid = al_if(((sp1 >= int64_t{0}) && (sp1 < end)), [&]() { return xar_parse_uint_slice(buf, al_fx_add(sp0, int64_t{1}), sp1); }, [&]() { return nullptr; });
        const auto bs = al_bytes_find_byte(buf, mp_s, int64_t{92});
        const auto has_bs = ((bs >= int64_t{0}) && (bs < mp_e));
        const auto opt_s = al_fx_add(mp_e, int64_t{1});
        const auto opt_e0 = al_bytes_find_byte(buf, opt_s, int64_t{32});
        const auto opt_e = al_if(((opt_e0 < int64_t{0}) || (opt_e0 > end)), [&]() { return end; }, [&]() { return opt_e0; });
        const auto tail = xar_mountinfo_tail_in_line(al_narrow<std::string>(buf), opt_e, end);
        if (al_is_null(mid) || al_is_null(pid) || al_is_null(tail) || al_truthy(has_bs)) {
          return al_cons(nullptr, nullptr);
        } else {
          return xar_mount_collect_loop(
            buf,
            nxt,
            n,
            p,
            plen,
            al_cons(std::vector<AlVal>{
              mid,
              pid,
              al_fx_sub(mp_e, mp_s),
              al_sub(buf, opt_s, opt_e),
              al_head(tail),
              al_tail(tail),
            }, acc)
          );
        }
      }
    }
  }
}

/// Test whether any collected mount entry has mount ID equal to target-mid.
[[nodiscard]] AlVal xar_mount_has_mid_p(auto cands, auto target_mid) {
  if (al_is_null(cands)) {
    return nullptr;
  } else if (al_at_c<0>(al_head(cands)) == target_mid) {
    return true;
  } else {
    return xar_mount_has_mid_p(al_tail(cands), target_mid);
  }
}

/// Find the unique root mount entry (mount point "/" with self-parent or parent outside cands), returning nil if absent or ambiguous.
[[nodiscard]] AlVal xar_mount_find_root_loop(auto xs, auto cands, auto root) {
  if (al_is_null(xs)) {
    return root;
  } else {
    const auto m = al_head(xs);
    const auto mid = al_at_c<0>(m);
    const auto pid = al_at_c<1>(m);
    const auto mlen = al_at_c<2>(m);
    if ((mlen == int64_t{1}) && ((pid == mid) || (!(al_truthy(xar_mount_has_mid_p(cands, pid)))))) {
      if (!al_is_null(root)) {
        return nullptr;
      } else {
        return xar_mount_find_root_loop(al_tail(xs), cands, m);
      }
    } else {
      return xar_mount_find_root_loop(al_tail(xs), cands, root);
    }
  }
}

/// Find a unique stacked over-mount child mounted at the exact same mount point as cur (follow_mount step).
[[nodiscard]] AlVal xar_mount_find_same_child_loop(auto xs, auto cur_mid, auto cur_mlen, auto hit) {
  if (al_is_null(xs)) {
    if (al_is_null(hit)) {
      return al_cons(al_sym("none"), nullptr);
    } else {
      return al_cons(al_sym("ok"), hit);
    }
  } else {
    const auto m = al_head(xs);
    if ((al_at_c<1>(m) == cur_mid) && (al_at_c<2>(m) == cur_mlen) && (!(al_at_c<0>(m) == cur_mid))) {
      if (!al_is_null(hit)) {
        return al_cons(al_sym("ambig"), nullptr);
      } else {
        return xar_mount_find_same_child_loop(al_tail(xs), cur_mid, cur_mlen, m);
      }
    } else {
      return xar_mount_find_same_child_loop(al_tail(xs), cur_mid, cur_mlen, hit);
    }
  }
}

/// Find the unique direct child of cur at the shallowest strictly deeper prefix of p (matching Linux VFS left-to-right lookup).
[[nodiscard]] AlVal xar_mount_find_shallow_child_loop(auto xs, auto cur_mid, auto cur_mlen, auto best, auto best_mlen, auto ambig) {
  if (al_is_null(xs)) {
    if (al_truthy(ambig)) {
      return al_cons(al_sym("ambig"), nullptr);
    } else if (al_is_null(best)) {
      return al_cons(al_sym("none"), nullptr);
    } else {
      return al_cons(al_sym("ok"), best);
    }
  } else {
    const auto m = al_head(xs);
    const auto mlen = al_at_c<2>(m);
    if ((al_at_c<1>(m) == cur_mid) && (mlen > cur_mlen)) {
      if (mlen < best_mlen) {
        return xar_mount_find_shallow_child_loop(al_tail(xs), cur_mid, cur_mlen, m, mlen, nullptr);
      } else if (mlen == best_mlen) {
        return xar_mount_find_shallow_child_loop(al_tail(xs), cur_mid, cur_mlen, best, best_mlen, true);
      } else {
        return xar_mount_find_shallow_child_loop(
          al_tail(xs),
          cur_mid,
          cur_mlen,
          best,
          best_mlen,
          ambig
        );
      }
    } else {
      return xar_mount_find_shallow_child_loop(
        al_tail(xs),
        cur_mid,
        cur_mlen,
        best,
        best_mlen,
        ambig
      );
    }
  }
}

/// Walk the Linux VFS mount tree from root to the active mount covering p, failing closed on ambiguity or cycles.
[[nodiscard]] AlVal xar_mount_walk_loop(auto cur, auto cands, auto steps) {
  if (steps > int64_t{256}) {
    return nullptr;
  } else {
    const auto same = xar_mount_find_same_child_loop(cands, al_at_c<0>(cur), al_at_c<2>(cur), nullptr);
    if (al_eq(al_head(same), al_sym("ambig"))) {
      return nullptr;
    } else if (al_eq(al_head(same), al_sym("ok"))) {
      return xar_mount_walk_loop(al_tail(same), cands, al_fx_add(steps, int64_t{1}));
    } else {
      const auto nxt = xar_mount_find_shallow_child_loop(
        cands,
        al_at_c<0>(cur),
        al_at_c<2>(cur),
        nullptr,
        int64_t{2147483647},
        nullptr
      );
      if (al_eq(al_head(nxt), al_sym("ambig"))) {
        return nullptr;
      } else if (al_eq(al_head(nxt), al_sym("none"))) {
        return cur;
      } else {
        return xar_mount_walk_loop(al_tail(nxt), cands, al_fx_add(steps, int64_t{1}));
      }
    }
  }
}

/// Resolve the active mountinfo entry #(mid pid mlen opts fstype sb-opts) covering canon-path respecting over-mounts, or nil on error.
[[nodiscard]] AlVal xar_mount_resolve(auto mnt_buf, auto canon_path) {
  if (al_is_null(mnt_buf) ||
    (!xar_abs_path_p(canon_path)) ||
    xar_has_bad_ctrl_p(canon_path) ||
    xar_str_contains_p(canon_path, " ") ||
    xar_str_contains_p(canon_path, "\\")) {
    return nullptr;
  } else {
    const auto col = xar_mount_collect_loop(
      mnt_buf,
      int64_t{0},
      al_len(mnt_buf),
      canon_path,
      al_len(canon_path),
      nullptr
    );
    if (al_is_null(al_head(col))) {
      return nullptr;
    } else {
      const auto cands = al_tail(col);
      const auto root = xar_mount_find_root_loop(cands, cands, nullptr);
      if (al_is_null(root)) {
        return nullptr;
      } else {
        return xar_mount_walk_loop(root, cands, int64_t{0});
      }
    }
  }
}

/// Read /proc/self/mountinfo raw bytes once with zero forks for fast on-demand mount lookups.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xar_load_mountinfo() {
  const auto r = xar_try_read_file("/proc/self/mountinfo");
  if (al_truthy(al_head(r))) {
    return al_tail(r);
  } else {
    return nullptr;
  }
}

/// Check whether a comma-separated mount option string contains an exact option token (e.g. "noexec").
[[nodiscard]] AlVal xar_mount_has_opt_loop(auto opts, auto pos, auto n, auto target, auto tlen) {
  if (pos >= n) {
    return nullptr;
  } else {
    const auto comma = al_bytes_find_byte(opts, pos, int64_t{44});
    const auto end = al_if((comma < int64_t{0}), [&]() { return n; }, [&]() { return comma; });
    const auto olen = al_fx_sub(end, pos);
    const auto nxt = al_if((comma < int64_t{0}), [&]() { return n; }, [&]() { return al_fx_add(comma, int64_t{1}); });
    if ((olen == tlen) &&
      xar_match_at_loop(
        al_narrow<std::string>(opts),
        al_narrow<int64_t>(pos),
        al_narrow<std::string>(target),
        int64_t{0},
        al_narrow<int64_t>(tlen)
      )) {
      return true;
    } else {
      return xar_mount_has_opt_loop(opts, nxt, n, target, tlen);
    }
  }
}

/// Identify standard local Linux filesystems where kernel POSIX DAC strictly enforces mode 0700/0600 ownership.
[[nodiscard]] AlVal xar_posix_dac_fstype_p(auto ft) {
  return (al_equal(ft, "ext4") ||
    al_equal(ft, "btrfs") ||
    al_equal(ft, "xfs") ||
    al_equal(ft, "tmpfs") ||
    al_equal(ft, "ext3") ||
    al_equal(ft, "ext2") ||
    al_equal(ft, "ramfs") ||
    al_equal(ft, "zfs") ||
    al_equal(ft, "f2fs") ||
    al_equal(ft, "jfs") ||
    al_equal(ft, "bcachefs") ||
    al_equal(ft, "reiserfs") ||
    al_equal(ft, "overlay"));
}

/// Return true only when mountinfo confirms path's active mount resides on a strict POSIX-DAC local filesystem.
[[nodiscard]] AlVal xar_posix_dac_mount_p(auto mnt_buf, auto canon_path) {
  const auto hit = xar_mount_resolve(mnt_buf, canon_path);
  if (al_is_null(hit)) {
    return nullptr;
  } else {
    return xar_posix_dac_fstype_p(al_at_c<4>(hit));
  }
}

/// Return true only when mountinfo confirms path's active mount does not carry the noexec option.
[[nodiscard]] AlVal xar_mount_exec_ok_p(auto mnt_buf, auto canon_path) {
  const auto hit = xar_mount_resolve(mnt_buf, canon_path);
  if (al_is_null(hit)) {
    return nullptr;
  } else {
    const auto opts = al_at_c<3>(hit);
    const auto sb_opts = al_at_c<5>(hit);
    return ((!(al_truthy(xar_mount_has_opt_loop(opts, int64_t{0}, al_len(opts), "noexec", int64_t{6})))) &&
      (!(al_truthy(xar_mount_has_opt_loop(sb_opts, int64_t{0}, al_len(sb_opts), "noexec", int64_t{6})))));
  }
}

/// Check whether a sys-stat or sys-lstat tuple represents a regular file (S_IFREG).
[[nodiscard]] AlVal xar_reg_stat_p(auto st) {
  return ((!al_is_null(st)) &&
    (!(al_truthy(al_nth(int64_t{3}, st)))) &&
    ((al_nth(int64_t{2}, st) & int64_t{61440}) == int64_t{32768}));
}

/// Check whether a sys-stat or sys-lstat tuple represents a directory (S_IFDIR).
[[nodiscard]] AlVal xar_dir_stat_p(auto st) {
  return ((!al_is_null(st)) &&
    (!(al_is_null(al_nth(int64_t{3}, st)))) &&
    ((al_nth(int64_t{2}, st) & int64_t{61440}) == int64_t{16384}));
}

/// Check whether a sys-lstat tuple represents a symbolic link (S_IFLNK).
[[nodiscard]] AlVal xar_symlink_stat_p(auto st) {
  return ((!al_is_null(st)) && ((al_nth(int64_t{2}, st) & int64_t{61440}) == int64_t{40960}));
}

/// Probe sys-stat under xa-try, returning nil on I/O errors (e.g. EACCES, ELOOP) so runner checks print clean diagnostics.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xar_try_stat(std::string path) {
  const auto r = al_try([=]() -> AlVal {
    return al_sys_stat(path);
  });
  if (al_eq(al_at_c<0>(r), al_sym("ok"))) {
    return al_at_c<1>(r);
  } else {
    return nullptr;
  }
}

/// Probe sys-lstat under xa-try, returning nil on I/O errors (e.g. EACCES, ELOOP) so symlink/path checks fail closed.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xar_try_lstat(std::string path) {
  const auto r = al_try([=]() -> AlVal {
    return sys_lstat(path);
  });
  if (al_eq(al_at_c<0>(r), al_sym("ok"))) {
    return al_at_c<1>(r);
  } else {
    return nullptr;
  }
}

/// Check via sys-stat that a path exists and is a regular file (S_IFREG).
// effects: (!fs-ro !try)
[[nodiscard]] bool xar_regular_file_p(std::string path) {
  return al_truthy(xar_reg_stat_p(xar_try_stat(path)));
}

/// Check via sys-stat that a path exists and is a directory.
// effects: (!fs-ro !try)
[[nodiscard]] bool xar_dir_p(std::string path) {
  return al_truthy(xar_dir_stat_p(xar_try_stat(path)));
}

/// Check via sys-stat that a non-directory path has at least one execute permission bit.
// effects: (!fs-ro !try)
[[nodiscard]] bool xar_executable_p(std::string path) {
  const auto st = xar_try_stat(path);
  return ((!al_is_null(st)) &&
    (!(al_truthy(al_nth(int64_t{3}, st)))) &&
    (!((al_nth(int64_t{2}, st) & int64_t{73}) == int64_t{0})));
}

/// Verify via sanitized shell test -x that the current user actually has execute permission on path.
// effects: !exec
[[nodiscard]] bool xar_exec_ok_slow_p(std::string path) {
  return (al_nth(int64_t{0}, al_sys_exec(xar_safe_sh_argv(
    "IFS=' \t\n'; set -f; unset -f '[' test 2>/dev/null; [ -x \"$1\" ]",
    XarStrList{"_", path}
  ), "")) == int64_t{0});
}

/// Check that path is an executable regular file, avoiding a fork when all exec bits (0111) are set on an exec-capable mount.
// effects: (!fs-ro !exec !try)
[[nodiscard]] bool xar_exec_ok_p(std::string path, AlVal mnts) {
  const auto st = xar_try_stat(path);
  if (!al_truthy(xar_reg_stat_p(st))) {
    return false;
  } else if ((al_nth(int64_t{2}, st) & int64_t{73}) == int64_t{0}) {
    return false;
  } else if ((al_nth(int64_t{2}, st) & int64_t{73}) == int64_t{73}) {
    const auto rp = xar_realpath(path);
    if ((!al_is_null(rp)) && al_truthy(xar_mount_exec_ok_p(mnts, rp))) {
      return true;
    } else {
      return xar_exec_ok_slow_p(path);
    }
  } else {
    return xar_exec_ok_slow_p(path);
  }
}

/// Read physical current working directory via sys-getcwd under xa-try, returning nil on error.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xar_try_getcwd() {
  const auto r = al_try([=]() -> AlVal {
    return sys_getcwd();
  });
  if (al_eq(al_vec_get_or(r, int64_t{0}, al_sym("err")), al_sym("ok")) &&
    xar_abs_path_p(al_vec_get_or(r, int64_t{1}, nullptr))) {
    return al_vec_get_or(r, int64_t{1}, nullptr);
  } else {
    return nullptr;
  }
}

/// Iteratively resolve path segments from root '/', enforcing intermediate directory existence, trailing-slash directory semantics, and following symlinks up to 40 hops.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xar_realpath_loop(std::string cur, XarStrList segs, int64_t hops, bool want_dir) {
  if (hops > int64_t{40}) {
    return nullptr;
  } else if (al_list_empty(segs)) {
    if (want_dir && (!al_truthy(xar_dir_stat_p(xar_try_lstat(cur))))) {
      return nullptr;
    } else {
      return cur;
    }
  } else {
    const auto seg = al_head(segs);
    const auto rem = al_tail(segs);
    if (al_equal(seg, "") || al_equal(seg, ".")) {
      return xar_realpath_loop(cur, rem, hops, want_dir);
    } else if (al_equal(seg, "..")) {
      if (!al_truthy(xar_dir_stat_p(xar_try_lstat(cur)))) {
        return nullptr;
      } else {
        return xar_realpath_loop(xar_dirname(cur), rem, hops, want_dir);
      }
    } else {
      const auto next = xar_path_join(cur, seg);
      const auto st = xar_try_lstat(next);
      if (al_truthy(xar_symlink_stat_p(st))) {
        const auto tgt = sys_readlink(next);
        if (al_is_null(tgt) || (al_len(tgt) == int64_t{0}) || xar_has_bad_ctrl_p(tgt)) {
          return nullptr;
        } else {
          const auto ttrail = ((al_len(tgt) > int64_t{1}) &&
            (al_at(tgt, al_fx_sub(al_len(tgt), int64_t{1})) == int64_t{47}));
          const auto nwant = al_if(al_list_empty(rem), [&]() { return al_or(want_dir, [&]() -> AlVal { return ttrail; }); }, [&]() { return want_dir; });
          const auto tsegs = xar_split_slashes(tgt);
          if (xar_abs_path_p(tgt)) {
            return xar_realpath_loop(
              "/",
              al_append(tsegs, rem),
              al_fx_add(hops, int64_t{1}),
              al_truthy(nwant)
            );
          } else {
            return xar_realpath_loop(
              cur,
              al_append(tsegs, rem),
              al_fx_add(hops, int64_t{1}),
              al_truthy(nwant)
            );
          }
        }
      } else if (al_list_empty(rem)) {
        if (want_dir && (!al_truthy(xar_dir_stat_p(st)))) {
          return nullptr;
        } else {
          return next;
        }
      } else if (al_truthy(xar_dir_stat_p(st))) {
        return xar_realpath_loop(next, rem, hops, want_dir);
      } else {
        return nullptr;
      }
    }
  }
}

/// Resolve canonical absolute path with zero subprocess forks using sys-getcwd, sys-lstat, and sys-readlink.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xar_realpath(AlVal path) {
  if (al_is_null(path) || (al_len(path) == int64_t{0}) || xar_has_bad_ctrl_p(path)) {
    return nullptr;
  } else {
    const auto want_dir = ((al_len(path) > int64_t{1}) &&
      (al_at(path, al_fx_sub(al_len(path), int64_t{1})) == int64_t{47}));
    if (xar_abs_path_p(path)) {
      return xar_realpath_loop("/", xar_split_slashes(path), int64_t{0}, al_truthy(want_dir));
    } else {
      const auto cwd = xar_try_getcwd();
      if (al_is_null(cwd)) {
        return nullptr;
      } else {
        return xar_realpath_loop(
          "/",
          xar_split_slashes(xar_path_join(cwd, path)),
          int64_t{0},
          al_truthy(want_dir)
        );
      }
    }
  }
}

/// Return POSIX logical CWD ($PWD when valid existing directory resolving to physical CWD, else sys-getcwd) with zero forks.
// effects: (!fs-ro !exec !try)
[[nodiscard]] AlVal xar_logical_cwd(AlVal proc_env) {
  const auto phys = xar_try_getcwd();
  if (al_is_null(phys)) {
    return nullptr;
  } else {
    const auto pwd_raw = xar_getenv(proc_env, "PWD");
    if ((!al_is_null(pwd_raw)) && xar_abs_path_p(pwd_raw) && (!xar_has_bad_ctrl_p(pwd_raw))) {
      const auto pwd_clean = xar_strip_trailing_slashes(pwd_raw, al_len(pwd_raw));
      if ((!al_truthy(xar_has_dot_seg_p(xar_split_slashes(pwd_clean)))) &&
        xar_dir_p(pwd_clean) &&
        al_equal(xar_realpath(pwd_clean), phys)) {
        return pwd_clean;
      } else {
        return phys;
      }
    } else {
      return phys;
    }
  }
}

/// Incrementally walk an absolute path's segments with a normalized prefix stack, lstat-checking every pushed component before any '..' can pop it.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xar_walk_abs_symlink_stack(XarStrList segs, XarStrList stk) {
  if (al_list_empty(segs)) {
    return nullptr;
  } else {
    const auto seg = al_head(segs);
    const auto rem = al_tail(segs);
    if (al_equal(seg, "") || al_equal(seg, ".")) {
      return xar_walk_abs_symlink_stack(rem, stk);
    } else if (al_equal(seg, "..")) {
      return xar_walk_abs_symlink_stack(
        rem,
        al_if(al_list_empty(stk), [&]() { return nullptr; }, [&]() { return al_tail(stk); })
      );
    } else {
      const auto next = al_if(al_list_empty(stk), [&]() { return al_cat("/", seg); }, [&]() { return al_cat(al_head(stk), "/", seg); });
      const auto st = xar_try_lstat(next);
      if (al_truthy(xar_symlink_stat_p(st))) {
        const auto os = al_if(al_list_empty(stk), [&]() { return xar_apple_os_symlink_target(next); }, [&]() { return nullptr; });
        if (al_is_null(os)) {
          return next;
        } else {
          return xar_walk_abs_symlink_stack(rem, XarStrList{os, "/private"});
        }
      } else {
        return xar_walk_abs_symlink_stack(rem, al_cons(next, stk));
      }
    }
  }
}

/// Incrementally walk a relative path's segments with a normalized stack (preserving leading '..'), lstat-checking every pushed component before '..' can pop it.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xar_walk_rel_symlink_stack(XarStrList segs, AlVal stk) {
  if (al_list_empty(segs)) {
    return nullptr;
  } else {
    const auto seg = al_head(segs);
    const auto rem = al_tail(segs);
    if (al_equal(seg, "") || al_equal(seg, ".")) {
      return xar_walk_rel_symlink_stack(rem, stk);
    } else if (al_equal(seg, "..")) {
      if ((!al_is_null(stk)) && (!(al_equal(al_head(al_head(stk)), "..")))) {
        return xar_walk_rel_symlink_stack(rem, al_tail(stk));
      } else {
        const auto next = al_if(al_is_null(stk), [&]() { return ".."; }, [&]() { return al_cat(al_tail(al_head(stk)), "/.."); });
        return xar_walk_rel_symlink_stack(rem, al_cons(al_cons("..", next), stk));
      }
    } else {
      const auto next = al_if(al_is_null(stk), [&]() { return seg; }, [&]() { return al_cat(al_tail(al_head(stk)), "/", seg); });
      const auto st = xar_try_lstat(next);
      if (al_truthy(xar_symlink_stat_p(st))) {
        return next;
      } else {
        return xar_walk_rel_symlink_stack(rem, al_cons(al_cons(seg, next), stk));
      }
    }
  }
}

/// Check every incrementally-pushed prefix of an absolute path so ghost/../sym/.. traversal cannot evade symlink guards.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xar_check_abs_symlink_hit(std::string abs_path) {
  return xar_walk_abs_symlink_stack(xar_split_slashes(abs_path), {});
}

/// Check every incrementally-pushed prefix of a relative path without prepending $PWD.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xar_check_rel_symlink_hit(std::string rel_path) {
  return xar_walk_rel_symlink_stack(xar_split_slashes(rel_path), nullptr);
}

/// Walk prefix components of a read-only module or --lib-dir path via sys-lstat without prepending $PWD for relative paths.
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xar_mod_path_symlink_hit(AlVal path) {
  if (al_is_null(path) || (al_len(path) == int64_t{0})) {
    return nullptr;
  } else if (xar_has_bad_ctrl_p(path)) {
    return path;
  } else {
    const auto clean = xar_strip_trailing_slashes(path, al_len(path));
    if (xar_abs_path_p(clean)) {
      return xar_check_abs_symlink_hit(clean);
    } else {
      return xar_check_rel_symlink_hit(clean);
    }
  }
}

/// Walk every prefix component of a writable cache path (expanding logical $PWD for relative paths) via sys-lstat and return the first symlink found.
// effects: (!fs-ro !exec !try)
[[nodiscard]] AlVal xar_path_symlink_hit(AlVal path, AlVal proc_env) {
  if (al_is_null(path) || (al_len(path) == int64_t{0})) {
    return nullptr;
  } else if (xar_has_bad_ctrl_p(path)) {
    return path;
  } else {
    const auto clean = xar_strip_trailing_slashes(path, al_len(path));
    if (xar_abs_path_p(clean)) {
      return xar_check_abs_symlink_hit(clean);
    } else {
      const auto lcwd = xar_logical_cwd(proc_env);
      if (al_is_null(lcwd)) {
        return path;
      } else {
        return xar_check_abs_symlink_hit(xar_path_join(lcwd, clean));
      }
    }
  }
}

/// Return the canonical absolute path of the running executable via sys-readlink on /proc/self/exe; without /proc
/// (macOS) fall back to argv0 when absolute or containing '/' (`build/alien-run`, canonicalized against the CWD).
// effects: (!fs-ro !try)
[[nodiscard]] std::string xar_real_self_exe(std::string argv0) {
  const auto lnk = sys_readlink("/proc/self/exe");
  if ((!al_is_null(lnk)) && (al_len(lnk) > int64_t{1}) && xar_abs_path_p(lnk)) {
    return lnk;
  } else if (xar_abs_path_p(argv0)) {
    const auto rp = xar_realpath(argv0);
    if (!al_is_null(rp)) {
      return rp;
    } else {
      return argv0;
    }
  } else if ((al_len(argv0) > int64_t{0}) && (al_string_find(argv0, "/", int64_t{0}) >= int64_t{0})) {
    const auto rp = xar_realpath(argv0);
    if (al_is_str(rp) && xar_abs_path_p(rp)) {
      return rp;
    } else {
      return "";
    }
  } else {
    return "";
  }
}

/// Zero-fork macOS host probe for the BSD userland and Apple OS symlink rules: no /proc and the SystemVersion.plist
/// every macOS install ships is a regular file, so every Linux code path stays unchanged.
// effects: (!fs-ro !try)
[[nodiscard]] bool xar_host_is_macos_p() {
  return (al_is_null(xar_try_lstat("/proc/self")) &&
    xar_regular_file_p("/System/Library/CoreServices/SystemVersion.plist"));
}

/// Physical directory ("/private/tmp" or "/private/var") behind the two root-owned Apple OS symlinks /tmp and /var
/// on a macOS host, or nil for every other path, link target or host (which the symlink guards keep refusing).
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xar_apple_os_symlink_target(std::string p) {
  if ((al_equal(p, "/tmp") || al_equal(p, "/var")) && xar_host_is_macos_p()) {
    const auto r = al_try([=]() -> AlVal {
      return sys_readlink(p);
    });
    const auto tg = al_if(al_eq(al_at_c<0>(r), al_sym("ok")), [&]() { return al_at_c<1>(r); }, [&]() { return nullptr; });
    const auto phys = al_cat("/private", p);
    if (al_is_str(tg) &&
      (al_equal(tg, al_cat("private", p)) || al_equal(tg, phys)) &&
      (!al_truthy(xar_symlink_stat_p(xar_try_lstat("/private")))) &&
      (!al_truthy(xar_symlink_stat_p(xar_try_lstat(phys)))) &&
      xar_dir_p(phys)) {
      return phys;
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// POSIX shell prelude for macOS-reachable scripts (GNU coreutils on Linux, BSD userland on macOS): `st FMT ARGS`
/// runs GNU `stat -c FMT` or the BSD `stat -f` translation (%a %h %i %Y %Z %s %f %A), `cm_d` applies a directory mode
/// clearing setgid (GNU 5-digit form), `mv_t` replaces a non-directory (`mv -fT` / `mv -fh`), `cp_mode` copies a
/// mode (`chmod --reference`), `os_lnk` admits only the Apple /tmp and /var root symlinks, `sha256_` hashes stdin.
[[nodiscard]] std::string xar_sh_portable_fns() {
  return "xp_bsd() { [ ! -e /proc/self ] && [ -f /System/Library/CoreServices/SystemVersion.plist ]; }; st() { _sf=$1; shift; if ! xp_bsd; then stat -c \"$_sf\" \"$@\"; return; fi; _so=; _sa=0; while [ -n \"$_sf\" ]; do case $_sf in %a*) _so=\"$_so@%Mp%Lp\"; _sa=1;; %h*) _so=\"$_so%l\";; %i*) _so=\"$_so%i\";; %Y*) _so=\"$_so%m\";; %Z*) _so=\"$_so%c\";; %s*) _so=\"$_so%z\";; %f*) _so=\"$_so%Xp\";; %A*) _so=\"$_so%Sp\";; %?*) _so=\"$_so${_sf%\"${_sf#?\?}\"}\";; *) _so=\"$_so${_sf%\"${_sf#?}\"}\"; _sf=${_sf#?}; continue;; esac; _sf=${_sf#?\?}; done; if [ \"$_sa\" = 0 ]; then stat -f \"$_so\" \"$@\"; return; fi; _sr=$(stat -f \"$_so\" \"$@\") || return 1; printf '%s\\n' \"$_sr\" | sed 's/@0*\\([0-7]\\)/\\1/g'; }; cm_d() { chmod -- \"0$1\" \"$2\" 2>/dev/null || chmod -- \"$1\" \"$2\"; }; mv_t() { if xp_bsd; then if [ -d \"$2\" ] && [ ! -L \"$2\" ]; then return 1; fi; mv -fh -- \"$1\" \"$2\"; else mv -fT -- \"$1\" \"$2\"; fi; }; cp_mode() { if xp_bsd; then _cm=$(stat -f %Mp%Lp -- \"$1\") && chmod -- \"$_cm\" \"$2\"; else chmod --reference=\"$1\" -- \"$2\"; fi; }; os_lnk() { case $1 in /tmp|/var) ;; *) return 1;; esac; xp_bsd || return 1; _ot=$(readlink -- \"$1\" 2>/dev/null) || return 1; case $_ot in \"private$1\"|\"/private$1\") ;; *) return 1;; esac; [ ! -L /private ] && [ -d \"/private$1\" ] && [ ! -L \"/private$1\" ]; }; sha256_() { if xp_bsd; then shasum -a 256; else sha256sum; fi; }; ";
}

/// Return the canonical directory containing the running executable, or "" when unknown.
// effects: (!fs-ro !try)
[[nodiscard]] std::string xar_real_self_dir(std::string argv0) {
  const auto exe = xar_real_self_exe(argv0);
  if (xar_abs_path_p(exe)) {
    return xar_dirname(exe);
  } else {
    return "";
  }
}

/// POSIX shell trust predicates for PATH tool discovery (matching tools/xa_cli.aln plus non-UPG group-write and
/// intermediate symlink-hop checks): unsets shadow functions incl. '['/true, skips empty/relative/dot PATH entries,
/// verifies owner under $HOME, and rejects world/untrusted-group writable hits, intermediate symlink dirs, and ancestors.
[[nodiscard]] std::string xar_sh_trust_fns() {
  return "IFS=' \t\n'; set -f; unset -f '[' test true ls id getent readlink printf 2>/dev/null; upg_ok() { u=$(PATH=/usr/bin:/bin id -un 2>/dev/null) || return 1; [ \"$1\" = \"$u\" ] || return 1; ent=$(PATH=/usr/bin:/bin getent group \"$1\" 2>/dev/null) || return 1; mem=\"${ent##*:}\"; [ -z \"$mem\" ] || [ \"$mem\" = \"$u\" ]; }; chk() { [ -O \"$1\" ] || return 1; m=$(PATH=/usr/bin:/bin ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ?\?\?\?\?\?\?\?w*) return 1;; ?\?\?\?\?w*) set -- \"$1\" $m; upg_ok \"$5\" || return 1;; esac; return 0; }; anc_ok() { d=\"$1\"; while :; do m=$(PATH=/usr/bin:/bin ls -ldL -- \"$d\" 2>/dev/null) || return 1; case \"$m\" in ?\?\?\?\?\?\?\?w[tT]*) ;; ?\?\?\?\?\?\?\?w*) return 1;; ?\?\?\?\?w*) set -- \"$d\" $m; upg_ok \"$5\" || return 1; d=\"$1\";; esac; [ \"$d\" = / ] && return 0; n=\"${d%/*}\"; [ -n \"$n\" ] || n=/; d=\"$n\"; done; }; no_uw() { m=$(PATH=/usr/bin:/bin ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ?\?\?\?\?\?\?\?w*) return 1;; ?\?\?\?\?w*) set -- \"$1\" $m; upg_ok \"$5\" || return 1;; esac; return 0; }; under_home() { case \"${HOME-}\" in /*) ;; *) return 1;; esac; h=\"${HOME-}\"; while [ \"${#h}\" -gt 1 ]; do case \"$h\" in */) h=\"${h%/}\";; *) break;; esac; done; [ \"$h\" != \"/\" ] || return 1; case \"$1\" in \"$h\"|\"$h\"/*) return 0;; esac; rh=$(PATH=/usr/bin:/bin readlink -f -- \"$h\" 2>/dev/null || :); rp=$(PATH=/usr/bin:/bin readlink -f -- \"$1\" 2>/dev/null || :); if [ -n \"$rh\" ] && [ \"$rh\" != \"/\" ] && [ -n \"$rp\" ]; then case \"$rp\" in \"$rh\"|\"$rh\"/*) return 0;; esac; fi; return 1; }; chain_ok() { _p=\"$1\"; _hops=0; while :; do case \"$_p\" in /*) ;; *) return 1;; esac; _cur=\"/\"; _rem=\"${_p#/}\"; while [ -n \"$_rem\" ]; do _seg=\"${_rem%%/*}\"; if [ \"$_seg\" = \"$_rem\" ]; then _rem=\"\"; else _rem=\"${_rem#*/}\"; fi; anc_ok \"$_cur\" || return 1; case \"$_seg\" in ''|.) continue;; ..) if [ \"$_cur\" != \"/\" ]; then _cur=\"${_cur%/*}\"; [ -n \"$_cur\" ] || _cur=\"/\"; fi; continue;; esac; if [ \"$_cur\" = \"/\" ]; then _nxt=\"/$_seg\"; else _nxt=\"$_cur/$_seg\"; fi; if [ -L \"$_nxt\" ]; then no_uw \"$_cur\" || return 1; if under_home \"$_cur\"; then chk \"$_cur\" || return 1; fi; _hops=$((_hops + 1)); [ \"$_hops\" -le 40 ] || return 1; _tgt=$(PATH=/usr/bin:/bin readlink -- \"$_nxt\" 2>/dev/null) || return 1; [ -n \"$_tgt\" ] || return 1; case \"$_tgt\" in /*) _p=\"$_tgt\";; *) if [ \"$_cur\" = \"/\" ]; then _p=\"/$_tgt\"; else _p=\"$_cur/$_tgt\"; fi;; esac; if [ -n \"$_rem\" ]; then _p=\"$_p/$_rem\"; fi; continue 2; fi; _cur=\"$_nxt\"; done; return 0; done; }; chk_hit() { [ -f \"$1\" ] && [ -x \"$1\" ] || return 1; chain_ok \"$1\" || return 1; hd=\"${1%/*}\"; [ -n \"$hd\" ] || hd=\"/\"; no_uw \"$hd\" && no_uw \"$1\" && anc_ok \"$hd\" || return 1; rp=$(PATH=/usr/bin:/bin readlink -f -- \"$1\" 2>/dev/null) || return 1; [ -n \"$rp\" ] || return 1; rhd=\"${rp%/*}\"; [ -n \"$rhd\" ] || rhd=\"/\"; no_uw \"$rhd\" && no_uw \"$rp\" && anc_ok \"$rhd\" || return 1; if under_home \"$1\"; then chk \"$hd\" && chk \"$1\" || return 1; fi; if under_home \"$rp\"; then chk \"$rhd\" && chk \"$rp\" || return 1; fi; return 0; }; path_hit() ( _nl='\n'; _ifs=\"$IFS\"; IFS=:; set -f; for _d in ${PATH-}; do IFS=\"$_ifs\"; case \"$_d\" in /*) ;; *) continue;; esac; case \"$_d\" in *\"$_nl\"*) continue;; esac; case \"$_d/\" in */./*|*/../*) continue;; esac; while [ \"${#_d}\" -gt 1 ]; do case \"$_d\" in */) _d=\"${_d%/}\";; *) break;; esac; done; if [ \"$_d\" = / ]; then _p=\"/$1\"; else _p=\"$_d/$1\"; fi; if [ -f \"$_p\" ] && [ -x \"$_p\" ] && chk_hit \"$_p\"; then printf '%s' \"$_p\"; exit 0; fi; done; exit 1 )";
}

/// Resolve a bare binary name on trusted absolute PATH entries, skipping empty/relative/dot entries and verifying owner/permissions.
// effects: (!fs-ro !exec !try)
[[nodiscard]] AlVal xar_which(std::string name) {
  if ((al_len(name) == int64_t{0}) ||
    al_equal(name, ".") ||
    al_equal(name, "..") ||
    (al_bytes_find_byte(name, int64_t{0}, int64_t{47}) >= int64_t{0}) ||
    xar_has_bad_ctrl_p(name)) {
    return nullptr;
  } else {
    const auto ex = al_sys_exec(al_list(
      "/usr/bin/env",
      "-u",
      "SHELLOPTS",
      "-u",
      "BASHOPTS",
      "/bin/sh",
      "-c",
      al_cat(xar_sh_trust_fns(), "; case \"$1\" in ''|.|..|*/*) exit 1;; esac; path_hit \"$1\""),
      "_",
      name
    ), "");
    const auto rc = al_nth(int64_t{0}, ex);
    const auto out = xar_strip_one_nl(al_nth(int64_t{1}, ex));
    if ((rc == int64_t{0}) &&
      xar_abs_path_p(out) &&
      (!xar_has_bad_ctrl_p(out)) &&
      xar_regular_file_p(out) &&
      xar_executable_p(out)) {
      return out;
    } else {
      return nullptr;
    }
  }
}

/// Join candidate binary names onto an absolute directory path for sibling probing.
[[nodiscard]] XarStrList xar_join_abs_all(std::string dir, XarStrList names, XarStrList acc) {
  if (al_list_empty(names)) {
    return al_reverse(acc);
  } else {
    const auto p = al_if(xar_abs_path_p(dir), [&]() { return xar_path_join(dir, al_head(names)); }, [&]() { return ""; });
    return xar_join_abs_all(dir, al_tail(names), al_cons(p, acc));
  }
}

/// Return true when `p` is an absolute path without `/.`, `/..`, or `//` components (already canonical if symlink-free).
// local
[[nodiscard]] bool xar_abs_clean_p(std::string p) {
  return (xar_abs_path_p(p) &&
    (al_string_find(p, "//", int64_t{0}) < int64_t{0}) &&
    (al_string_find(p, "/./", int64_t{0}) < int64_t{0}) &&
    (al_string_find(p, "/../", int64_t{0}) < int64_t{0}) &&
    (!((al_len(p) >= int64_t{2}) &&
      al_equal(al_sub(p, al_fx_sub(al_len(p), int64_t{2}), al_len(p)), "/."))) &&
    (!((al_len(p) >= int64_t{3}) &&
      al_equal(al_sub(p, al_fx_sub(al_len(p), int64_t{3}), al_len(p)), "/.."))));
}

/// Return the first regular, executable path from a candidate list, skipping `xar-realpath` when already canonical under `self-dir`.
// effects: (!fs-ro !exec !try)
[[nodiscard]] AlVal xar_probe_exec(XarStrList paths, AlVal mnts) {
  if (al_list_empty(paths)) {
    return nullptr;
  } else {
    const auto p = al_head(paths);
    if ((!al_is_null(p)) && (al_len(p) > int64_t{0}) && xar_exec_ok_p(p, mnts)) {
      if (xar_abs_clean_p(p) && al_truthy(xar_reg_stat_p(xar_try_lstat(p)))) {
        return p;
      } else {
        const auto rp = xar_realpath(p);
        if (!al_is_null(rp)) {
          return rp;
        } else {
          return p;
        }
      }
    } else {
      return xar_probe_exec(al_tail(paths), mnts);
    }
  }
}

/// Search candidate binary names on trusted PATH and return the first hit.
// effects: (!fs-ro !exec !try)
[[nodiscard]] AlVal xar_which_first(XarStrList names) {
  if (al_list_empty(names)) {
    return nullptr;
  } else {
    const auto hit = xar_which(al_head(names));
    if (!al_is_null(hit)) {
      return hit;
    } else {
      return xar_which_first(al_tail(names));
    }
  }
}

/// Resolve an explicit or auto-discovered helper binary (sibling of self or trusted PATH; never untrusted CWD).
// effects: (!fs-ro !exec !try)
[[nodiscard]] XarResult xar_resolve_tool(AlVal explicit_, std::string self_dir, XarStrList names, std::string label, std::string flag, AlVal mnts) {
  if (!al_is_null(explicit_)) {
    if ((al_len(explicit_) == int64_t{0}) || xar_has_bad_ctrl_p(explicit_)) {
      return XarResult{nullptr, al_cat(label, " binary path is invalid")};
    } else {
      const auto ep = xar_explicit_path(explicit_);
      if (!xar_regular_file_p(ep)) {
        return XarResult{nullptr, al_cat(label, " binary not found: ", explicit_)};
      } else if (!(xar_exec_ok_p(ep, mnts))) {
        return XarResult{nullptr, al_cat(label, " binary is not executable: ", explicit_)};
      } else {
        const auto rp = xar_realpath(ep);
        return XarResult{true, al_if((!al_is_null(rp)), [&]() { return rp; }, [&]() { return ep; })};
      }
    }
  } else {
    const auto sib = xar_probe_exec(xar_join_abs_all(self_dir, names, {}), mnts);
    if (!al_is_null(sib)) {
      return XarResult{true, sib};
    } else {
      const auto wh = xar_which_first(names);
      if (!al_is_null(wh)) {
        return XarResult{true, wh};
      } else {
        return XarResult{nullptr, al_cat("no native ", al_list_head_or(names, label), " found (pass ", flag, " <path> or run 'make all')")};
      }
    }
  }
}

/// Detect the Alien repository root strictly from the runner's or CLI's own build/ parent directory (never untrusted CWD).
// effects: (!fs-ro !try)
[[nodiscard]] AlVal xar_detect_repo_root(std::string self_dir, std::string cli_path) {
  const auto self_parent = al_if((xar_abs_path_p(self_dir) && al_equal(xar_basename(self_dir), "build")), [&]() { return xar_dirname(self_dir); }, [&]() { return nullptr; });
  const auto cli_dir = al_if(xar_abs_path_p(cli_path), [&]() { return xar_dirname(cli_path); }, [&]() { return ""; });
  const auto cli_parent = al_if((xar_abs_path_p(cli_dir) && al_equal(xar_basename(cli_dir), "build")), [&]() { return xar_dirname(cli_dir); }, [&]() { return nullptr; });
  if ((!al_is_null(self_parent)) && xar_dir_p(self_parent)) {
    return self_parent;
  } else if ((!al_is_null(cli_parent)) && xar_dir_p(cli_parent)) {
    return cli_parent;
  } else {
    return nullptr;
  }
}

/// Validate an explicit --lib-dir or auto-detect <repo>/lib when present and symlink-free.
// effects: (!fs-ro !try)
[[nodiscard]] XarResult xar_resolve_lib_dir(AlVal explicit_, AlVal repo_root) {
  if (!al_is_null(explicit_)) {
    if ((al_len(explicit_) == int64_t{0}) || xar_has_bad_ctrl_p(explicit_)) {
      return XarResult{nullptr, al_cat("--lib-dir is invalid: ", explicit_)};
    } else {
      const auto shit = xar_mod_path_symlink_hit(explicit_);
      if (!al_is_null(shit)) {
        return XarResult{nullptr, al_cat("Security error: refusing symlinked --lib-dir path: ", shit)};
      } else if (!xar_dir_p(explicit_)) {
        return XarResult{nullptr, al_cat("--lib-dir is not an existing directory: ", explicit_)};
      } else {
        return XarResult{true, explicit_};
      }
    }
  } else if (al_is_null(repo_root)) {
    return XarResult{true, nullptr};
  } else {
    const auto cand = xar_path_join(repo_root, "lib");
    if (xar_dir_p(cand) && al_is_null(xar_mod_path_symlink_hit(cand))) {
      return XarResult{true, cand};
    } else {
      return XarResult{true, nullptr};
    }
  }
}

/// Create a mode-0700 private temporary directory under $TMPDIR or /tmp.
// effects: !exec
[[nodiscard]] XarResult xar_mktemp_dir(std::string pfx) {
  const auto ex = al_sys_exec(xar_safe_sh_argv(
    "IFS=' \t\n'; set -f; unset -f mktemp chmod printf 2>/dev/null; PATH=/usr/bin:/bin; d=$(mktemp -d -- \"${TMPDIR:-/tmp}/${1}.XXXXXX\") && (chmod -- 00700 \"$d\" 2>/dev/null || chmod -- 0700 \"$d\") && printf '%s' \"$d\"",
    XarStrList{"_", pfx}
  ), "");
  const auto rc = al_nth(int64_t{0}, ex);
  const auto out = al_nth(int64_t{1}, ex);
  if ((rc == int64_t{0}) && (al_len(out) > int64_t{0}) && (!xar_has_bad_ctrl_p(out))) {
    return XarResult{true, out};
  } else {
    return XarResult{nullptr, "failed to create private temporary directory"};
  }
}

/// Create a mode-0700 private staging directory inside parent so atomic renames stay on one filesystem.
// effects: !exec
[[nodiscard]] XarResult xar_mktemp_dir_in(std::string parent, std::string pfx) {
  const auto ex = al_sys_exec(xar_safe_sh_argv(
    "IFS=' \t\n'; set -f; unset -f mktemp chmod printf 2>/dev/null; PATH=/usr/bin:/bin; d=$(mktemp -d -- \"${1}/${2}.XXXXXX\") && (chmod -- 00700 \"$d\" 2>/dev/null || chmod -- 0700 \"$d\") && printf '%s' \"$d\"",
    XarStrList{"_", parent, pfx}
  ), "");
  const auto rc = al_nth(int64_t{0}, ex);
  const auto out = al_nth(int64_t{1}, ex);
  if ((rc == int64_t{0}) && (al_len(out) > int64_t{0}) && (!xar_has_bad_ctrl_p(out))) {
    return XarResult{true, out};
  } else {
    return XarResult{nullptr, "failed to create staging directory in cache"};
  }
}

/// Recursively delete a temporary directory created by alien-run.
// effects: !exec
[[nodiscard]] AlVal xar_rm_temp_dir(AlVal dir) {
  if ((!al_is_null(dir)) && (al_len(dir) > int64_t{0})) {
    (void)(al_sys_exec(al_list("rm", "-rf", "--", dir), ""));
    return nullptr;
  } else {
    return nullptr;
  }
}

/// Decode an ASCII hexadecimal byte ('0'-'9', 'a'-'f', 'A'-'F') into 0..15, or -1 if invalid.
[[nodiscard]] int64_t xar_hex_val_ci(int64_t c) {
  if ((c >= int64_t{48}) && (c <= int64_t{57})) {
    return al_fx_sub(c, int64_t{48});
  } else if ((c >= int64_t{97}) && (c <= int64_t{102})) {
    return al_fx_sub(c, int64_t{87});
  } else if ((c >= int64_t{65}) && (c <= int64_t{70})) {
    return al_fx_sub(c, int64_t{55});
  } else {
    return int64_t{-1};
  }
}

/// Tail-recursively parse a non-empty hexadecimal unsigned integer string (at most 14 digits), returning nil on invalid bytes.
[[nodiscard]] AlVal xar_parse_hex_uint_loop(std::string s, int64_t i, int64_t n, int64_t acc) {
  if (i >= n) {
    return acc;
  } else {
    const auto v = xar_hex_val_ci(al_at(s, i));
    if (v < int64_t{0}) {
      return nullptr;
    } else {
      return xar_parse_hex_uint_loop(
        s,
        al_fx_add(i, int64_t{1}),
        n,
        al_fx_add(al_shl(acc, int64_t{4}), v)
      );
    }
  }
}

/// Parse a non-empty ASCII hexadecimal unsigned integer (e.g. stat %f mode), returning nil on malformed input.
[[nodiscard]] AlVal xar_parse_hex_uint(AlVal s) {
  const auto n = (al_is_str(s) ? al_len(s) : int64_t{0});
  if ((n == int64_t{0}) || (n > int64_t{14})) {
    return nullptr;
  } else {
    return xar_parse_hex_uint_loop(s, int64_t{0}, n, int64_t{0});
  }
}

/// Split on a single byte, preserving empty fields (or omitting the last empty field for lines).
[[nodiscard]] XarStrList xar_split_byte_loop(std::string s, int64_t start, int64_t n, int64_t sep, bool omit_final_empty, XarStrList acc) {
  if (start >= n) {
    return al_reverse(al_if(omit_final_empty, [&]() { return acc; }, [&]() { return al_cons("", acc); }));
  } else {
    const auto hit = al_bytes_find_byte(s, start, sep);
    if (hit < int64_t{0}) {
      return al_reverse(al_cons(al_sub(s, start, n), acc));
    } else {
      return xar_split_byte_loop(
        s,
        al_fx_add(hit, int64_t{1}),
        n,
        sep,
        omit_final_empty,
        al_cons(al_sub(s, start, hit), acc)
      );
    }
  }
}

/// Parse one pipe-delimited stat line (%f|%u|%h|%d|%i|%s|%Y|%Z|%y|%z) into #(mode-int uid-str nlink-str fp-str), or nil.
[[nodiscard]] AlVal xar_parse_stat_rec(std::string line) {
  const auto fs = xar_split_byte_loop(line, int64_t{0}, al_len(line), int64_t{124}, false, {});
  if (!(al_len(fs) == int64_t{10})) {
    return nullptr;
  } else {
    const auto mode_s = al_nth(int64_t{0}, fs);
    const auto uid_s = al_nth(int64_t{1}, fs);
    const auto nlink_s = al_nth(int64_t{2}, fs);
    const auto dev_s = al_nth(int64_t{3}, fs);
    const auto ino_s = al_nth(int64_t{4}, fs);
    const auto sz_s = al_nth(int64_t{5}, fs);
    const auto mt_s = al_nth(int64_t{6}, fs);
    const auto ct_s = al_nth(int64_t{7}, fs);
    const auto mns_s = al_nth(int64_t{8}, fs);
    const auto cns_s = al_nth(int64_t{9}, fs);
    const auto mode_i = xar_parse_hex_uint(mode_s);
    if (al_is_null(mode_i) ||
      (!xar_uint_str_p(uid_s)) ||
      (!xar_uint_str_p(nlink_s)) ||
      (!xar_uint_str_p(dev_s)) ||
      (!xar_uint_str_p(ino_s)) ||
      (!xar_uint_str_p(sz_s)) ||
      (al_len(mt_s) == int64_t{0}) ||
      (al_len(ct_s) == int64_t{0}) ||
      (al_len(mns_s) == int64_t{0}) ||
      (al_len(cns_s) == int64_t{0})) {
      return nullptr;
    } else {
      return std::vector<AlVal>{
        mode_i,
        uid_s,
        nlink_s,
        al_cat(dev_s, ":", ino_s, ":", sz_s, ":", mt_s, ":", ct_s, ":", mns_s, ":", cns_s, ":", mode_s),
      };
    }
  }
}

/// Parse a list of stat output lines into parsed records, returning nil if any line is malformed.
[[nodiscard]] AlVal xar_parse_stat_lines_loop(XarStrList lines, AlVal acc) {
  if (al_list_empty(lines)) {
    return al_reverse(acc);
  } else {
    const auto rec = xar_parse_stat_rec(al_head(lines));
    if (al_is_null(rec)) {
      return nullptr;
    } else {
      return xar_parse_stat_lines_loop(al_tail(lines), al_cons(rec, acc));
    }
  }
}

/// Query authoritative kernel stat metadata (mode/uid/nlink/dev/ino/size/mtime/ctime) for paths in one direct stat call (no shell).
/// macOS BSD stat prints the same ten fields via `stat [-L] -f` (%Xp hex mode, %l nlink, %z size, %m/%c and %Sm/%Sc).
// effects: (!fs-ro !exec !try)
[[nodiscard]] XarResult xar_stat_batch(bool follow_p, XarStrList paths) {
  const auto bsd = xar_host_is_macos_p();
  const auto flags = [&]() -> AlVal {
    if (al_truthy(bsd)) {
      if (follow_p) {
        return al_list("-L", "-f", "%Xp|%u|%l|%d|%i|%z|%m|%c|%Sm|%Sc");
      } else {
        return al_list("-f", "%Xp|%u|%l|%d|%i|%z|%m|%c|%Sm|%Sc");
      }
    } else {
      return al_list((follow_p ? "-Lc" : "-c"), "%f|%u|%h|%d|%i|%s|%Y|%Z|%y|%z");
    }
  }();
  const auto cmd = al_cons("stat", al_append(flags, al_cons("--", paths)));
  const auto ex = al_sys_exec(cmd, "");
  const auto rc = al_nth(int64_t{0}, ex);
  const auto out = al_nth(int64_t{1}, ex);
  if (!(rc == int64_t{0})) {
    return XarResult{nullptr, "stat failed"};
  } else {
    const auto lines = xar_split_byte_loop(out, int64_t{0}, al_len(out), int64_t{10}, true, {});
    const auto recs = al_if((al_len(lines) == al_len(paths)), [&]() { return xar_parse_stat_lines_loop(lines, nullptr); }, [&]() { return nullptr; });
    if (al_is_null(recs)) {
      return XarResult{nullptr, "unexpected stat output"};
    } else {
      return XarResult{true, recs};
    }
  }
}

/// Verify that a stat record is a non-symlink mode-0700 directory owned by uid-str.
[[nodiscard]] bool xar_stat_rec_dir_0700_p(AlVal rec, std::string uid_str) {
  return ((!al_is_null(rec)) &&
    ((al_at_c<0>(rec) & int64_t{61440}) == int64_t{16384}) &&
    ((al_at_c<0>(rec) & int64_t{4095}) == int64_t{448}) &&
    al_equal(al_at_c<1>(rec), uid_str));
}

/// Verify that a stat record is a non-symlink regular file with exact permission bits, owner uid-str, and nlink == 1.
[[nodiscard]] bool xar_stat_rec_reg_p(AlVal rec, std::string uid_str, int64_t want_mode) {
  return ((!al_is_null(rec)) &&
    ((al_at_c<0>(rec) & int64_t{61440}) == int64_t{32768}) &&
    ((al_at_c<0>(rec) & int64_t{4095}) == want_mode) &&
    al_equal(al_at_c<1>(rec), uid_str) &&
    al_equal(al_at_c<2>(rec), "1"));
}

/// Verify that a stat record is a non-symlink regular file (S_IFREG).
[[nodiscard]] bool xar_stat_rec_any_reg_p(AlVal rec) {
  return ((!al_is_null(rec)) && ((al_at_c<0>(rec) & int64_t{61440}) == int64_t{32768}));
}

/// Compute authoritative stat fingerprints (canonical-path:dev:ino:size:mtime:ctime:mode) for compiler and CLI binaries.
// effects: (!fs-ro !exec !try)
[[nodiscard]] XarResult xar_stat_fingerprint(std::string compiler, std::string cli) {
  const auto rp1 = xar_realpath(compiler);
  const auto rp2 = xar_realpath(cli);
  const auto p1 = al_if((!al_is_null(rp1)), [&]() { return rp1; }, [&]() { return compiler; });
  const auto p2 = al_if((!al_is_null(rp2)), [&]() { return rp2; }, [&]() { return cli; });
  const auto sr = xar_stat_batch(true, XarStrList{compiler, cli});
  if (al_is_null(al_head(sr))) {
    return XarResult{nullptr, "failed to stat compiler/CLI binaries for cache fingerprint"};
  } else {
    const auto recs = al_tail(sr);
    const auto r1 = al_nth(int64_t{0}, recs);
    const auto r2 = al_nth(int64_t{1}, recs);
    return XarResult{true, al_cat(p1, ":", al_at_c<3>(r1), "\n", p2, ":", al_at_c<3>(r2))};
  }
}

/// Parse Alien source via pure try-parse-lisp, normalizing errors to (nil . msg).
[[nodiscard]] XarResult xar_parse_lisp(std::string src) {
  const auto r = al_try_parse_lisp(src);
  if (al_eq(al_vec_get_or(r, int64_t{0}, al_sym("err")), al_sym("ok"))) {
    return XarResult{true, al_vec_get_or(r, int64_t{1}, nullptr)};
  } else {
    return XarResult{nullptr, xar_lc_first(al_vec_get_or(r, int64_t{1}, ""))};
  }
}

/// Fold an ASCII uppercase byte (A-Z) to lowercase (a-z).
[[nodiscard]] int64_t xar_ascii_tolower(int64_t c) {
  if ((c >= int64_t{65}) && (c <= int64_t{90})) {
    return al_fx_add(c, int64_t{32});
  } else {
    return c;
  }
}

/// Test whether the 6 bytes at index i spell 'import' case-insensitively.
[[nodiscard]] bool xar_import_at_p(std::string s, int64_t i, int64_t n) {
  return ((al_fx_add(i, int64_t{6}) <= n) &&
    (xar_ascii_tolower(al_at(s, i)) == int64_t{105}) &&
    (xar_ascii_tolower(al_at(s, al_fx_add(i, int64_t{1}))) == int64_t{109}) &&
    (xar_ascii_tolower(al_at(s, al_fx_add(i, int64_t{2}))) == int64_t{112}) &&
    (xar_ascii_tolower(al_at(s, al_fx_add(i, int64_t{3}))) == int64_t{111}) &&
    (xar_ascii_tolower(al_at(s, al_fx_add(i, int64_t{4}))) == int64_t{114}) &&
    (xar_ascii_tolower(al_at(s, al_fx_add(i, int64_t{5}))) == int64_t{116}));
}

/// Probe only possible initial bytes of a mixed-case import token, skipping intervening bytes natively.
// local
[[nodiscard]] bool xar_find_import_loop(std::string s, int64_t i, int64_t n, int64_t initial) {
  const auto p = al_bytes_find_byte(s, i, initial);
  return ((p >= int64_t{0}) &&
    (al_fx_add(p, int64_t{6}) <= n) &&
    (xar_import_at_p(s, p, n) || xar_find_import_loop(s, al_fx_add(p, int64_t{1}), n, initial)));
}

/// Fall back to AST scanning on any case of `import` or a possible escaped symbol.
[[nodiscard]] bool xar_may_have_import_p(AlVal s) {
  return ((!al_is_null(s)) &&
    ((al_bytes_find_byte(s, int64_t{0}, int64_t{124}) >= int64_t{0}) ||
      (al_bytes_find_byte(s, int64_t{0}, int64_t{92}) >= int64_t{0}) ||
      al_truthy([&]() -> AlVal {
        const auto n = al_len(s);
        return (xar_find_import_loop(s, int64_t{0}, n, int64_t{105}) ||
          xar_find_import_loop(s, int64_t{0}, n, int64_t{73}));
      }())));
}

/// Check whether a byte is a valid leading character of a module segment (letter or underscore).
[[nodiscard]] bool xar_mod_seg_start_p(int64_t c) {
  return (((c >= int64_t{65}) && (c <= int64_t{90})) ||
    ((c >= int64_t{97}) && (c <= int64_t{122})) ||
    (c == int64_t{95}));
}

/// Check whether a byte is valid inside a module segment (alphanumeric, underscore, or hyphen).
[[nodiscard]] bool xar_mod_seg_char_p(int64_t c) {
  return (xar_mod_seg_start_p(c) || ((c >= int64_t{48}) && (c <= int64_t{57})) || (c == int64_t{45}));
}

/// Validate dot-separated module segments (at most 8 segments, non-empty, safe identifier charset).
[[nodiscard]] bool xar_valid_mod_name_loop(std::string s, int64_t i, int64_t n, int64_t seg_len, int64_t seg_cnt) {
  if (i >= n) {
    return ((seg_len > int64_t{0}) && (seg_cnt <= int64_t{8}));
  } else {
    const auto c = al_at(s, i);
    if (c == int64_t{46}) {
      if ((seg_len == int64_t{0}) || (seg_cnt >= int64_t{8})) {
        return false;
      } else {
        return xar_valid_mod_name_loop(
          s,
          al_fx_add(i, int64_t{1}),
          n,
          int64_t{0},
          al_fx_add(seg_cnt, int64_t{1})
        );
      }
    } else if (seg_len == int64_t{0}) {
      if (xar_mod_seg_start_p(c)) {
        return xar_valid_mod_name_loop(s, al_fx_add(i, int64_t{1}), n, int64_t{1}, seg_cnt);
      } else {
        return false;
      }
    } else if (xar_mod_seg_char_p(c)) {
      return xar_valid_mod_name_loop(
        s,
        al_fx_add(i, int64_t{1}),
        n,
        al_fx_add(seg_len, int64_t{1}),
        seg_cnt
      );
    } else {
      return false;
    }
  }
}

/// Enforce safe dotted module name syntax (1..64 bytes) to block path traversal in (import ...).
[[nodiscard]] bool xar_valid_mod_name_p(AlVal name) {
  if (al_is_null(name) || (!al_is_str(name))) {
    return false;
  } else {
    const auto n = al_len(name);
    if ((n == int64_t{0}) || (n > int64_t{64})) {
      return false;
    } else {
      return xar_valid_mod_name_loop(name, int64_t{0}, n, int64_t{0}, int64_t{1});
    }
  }
}

/// Tail-recursively split a validated dotted module name on '.' into relative path segments.
[[nodiscard]] XarStrList xar_split_mod_segs_loop(std::string s, int64_t i, int64_t n, int64_t start, XarStrList acc) {
  if (i >= n) {
    return al_reverse(al_cons(al_sub(s, start, n), acc));
  } else if (al_at(s, i) == int64_t{46}) {
    return xar_split_mod_segs_loop(
      s,
      al_fx_add(i, int64_t{1}),
      n,
      al_fx_add(i, int64_t{1}),
      al_cons(al_sub(s, start, i), acc)
    );
  } else {
    return xar_split_mod_segs_loop(s, al_fx_add(i, int64_t{1}), n, start, acc);
  }
}

/// Split a module name like 'sh' into relative directory and filename segments.
[[nodiscard]] XarStrList xar_split_mod_segs(std::string name) {
  return xar_split_mod_segs_loop(name, int64_t{0}, al_len(name), int64_t{0}, {});
}

/// Walk module segments below an already-validated root via sys-lstat, refusing symlinks and non-regular leaves.
// effects: (!fs-ro !try)
[[nodiscard]] XarTagResult xar_probe_mod_segs_loop(std::string cur, XarStrList segs) {
  if (al_list_empty(al_tail(segs))) {
    const auto leaf = xar_path_join(cur, al_cat(al_head(segs), ".aln"));
    const auto st = xar_try_lstat(leaf);
    if (al_is_null(st)) {
      return XarTagResult{al_sym("missing"), nullptr};
    } else if (al_truthy(xar_symlink_stat_p(st))) {
      return XarTagResult{al_sym("sec"), al_cat("Security error: refusing symlinked module path: ", leaf)};
    } else if (!al_truthy(xar_reg_stat_p(st))) {
      return XarTagResult{al_sym("sec"), al_cat("Security error: module path is not a regular file: ", leaf)};
    } else {
      return XarTagResult{al_sym("ok"), leaf};
    }
  } else {
    const auto next = xar_path_join(cur, al_head(segs));
    const auto st = xar_try_lstat(next);
    if (al_is_null(st)) {
      return XarTagResult{al_sym("missing"), nullptr};
    } else if (al_truthy(xar_symlink_stat_p(st))) {
      return XarTagResult{al_sym("sec"), al_cat("Security error: refusing symlinked module path: ", next)};
    } else if (!al_truthy(xar_dir_stat_p(st))) {
      return XarTagResult{al_sym("missing"), nullptr};
    } else {
      return xar_probe_mod_segs_loop(next, al_tail(segs));
    }
  }
}

/// Pre-validate a module search root once (control chars, symlink-free prefix, and directory check) for repeated DFS lookups.
// local
// effects: (!fs-ro !try)
[[nodiscard]] XarTagResult xar_prep_mod_root(AlVal root) {
  if (al_is_null(root) || (al_len(root) == int64_t{0})) {
    return XarTagResult{al_sym("missing"), nullptr};
  } else if (xar_has_bad_ctrl_p(root)) {
    return XarTagResult{al_sym("sec"), al_cat("Security error: invalid search root: ", root)};
  } else {
    const auto clean = xar_strip_trailing_slashes(root, al_len(root));
    const auto shit = xar_mod_path_symlink_hit(clean);
    if (!al_is_null(shit)) {
      return XarTagResult{al_sym("sec"), al_cat("Security error: refusing symlinked module path: ", shit)};
    } else {
      const auto st = xar_try_lstat(clean);
      if (!al_truthy(xar_dir_stat_p(st))) {
        return XarTagResult{al_sym("missing"), nullptr};
      } else {
        return XarTagResult{al_sym("ok"), clean};
      }
    }
  }
}

/// Probe a module under an already-validated search root descriptor without repeating ancestor lstat walks.
// local
// effects: (!fs-ro !try)
[[nodiscard]] XarTagResult xar_probe_prepped_root(XarTagResult prep, XarStrList segs) {
  if (al_eq(al_head(prep), al_sym("ok"))) {
    return xar_probe_mod_segs_loop(al_tail(prep), segs);
  } else {
    return prep;
  }
}

/// Locate an imported module file using pre-validated entry-dir and lib-dir descriptors.
// local
// effects: (!fs-ro !try)
[[nodiscard]] XarTagResult xar_find_mod_file_prepped(std::string mod_name, XarTagResult entry_r, XarTagResult lib_r, std::string entry_dir, AlVal lib_dir) {
  if (!xar_valid_mod_name_p(mod_name)) {
    return XarTagResult{al_sym("err"), al_cat("Security error: invalid module name: ", mod_name)};
  } else {
    const auto segs = xar_split_mod_segs(mod_name);
    const auto r1 = xar_probe_prepped_root(entry_r, segs);
    if (al_eq(al_head(r1), al_sym("ok"))) {
      return r1;
    } else if (al_eq(al_head(r1), al_sym("sec"))) {
      return XarTagResult{al_sym("err"), al_tail(r1)};
    } else if (!al_is_null(lib_dir)) {
      const auto r2 = xar_probe_prepped_root(lib_r, segs);
      if (al_eq(al_head(r2), al_sym("ok"))) {
        return r2;
      } else if (al_eq(al_head(r2), al_sym("sec"))) {
        return XarTagResult{al_sym("err"), al_tail(r2)};
      } else {
        return XarTagResult{al_sym("err"), al_cat("Module error: module '", mod_name, "' not found in ", entry_dir, " or ", lib_dir)};
      }
    } else {
      return XarTagResult{al_sym("err"), al_cat("Module error: module '", mod_name, "' not found in ", entry_dir)};
    }
  }
}

/// Probe a single search root for a module with zero subprocess forks, enforcing symlink-free prefix and leaf checks.
// effects: (!fs-ro !try)
[[nodiscard]] XarTagResult xar_probe_one_mod_root(AlVal root, XarStrList segs) {
  return xar_probe_prepped_root(xar_prep_mod_root(root), segs);
}

/// Safely probe a module under entry-dir first and optional lib-dir second using zero-fork sys-lstat checks.
// effects: (!fs-ro !try)
[[nodiscard]] XarTagResult xar_probe_mod_roots(std::string entry_dir, AlVal lib_dir, XarStrList segs) {
  const auto r1 = xar_probe_one_mod_root(entry_dir, segs);
  if (!(al_eq(al_head(r1), al_sym("missing")))) {
    return r1;
  } else if (!al_is_null(lib_dir)) {
    return xar_probe_one_mod_root(lib_dir, segs);
  } else {
    return XarTagResult{al_sym("missing"), nullptr};
  }
}

/// Locate an imported module file by probing the script's directory first and --lib-dir second.
// effects: (!fs-ro !try)
[[nodiscard]] XarTagResult xar_find_mod_file(std::string mod_name, std::string entry_dir, AlVal lib_dir) {
  return xar_find_mod_file_prepped(
    mod_name,
    xar_prep_mod_root(entry_dir),
    xar_prep_mod_root(lib_dir),
    entry_dir,
    lib_dir
  );
}

/// Format a non-symbol (import ...) argument for error diagnostics.
[[nodiscard]] std::string xar_format_bad_mod_arg(AlVal arg) {
  if (al_is_str(arg)) {
    return al_narrow<std::string>(arg);
  } else if (al_is_null(arg)) {
    return "nil";
  } else if (al_eq(arg, true)) {
    return "t";
  } else if (al_is_sym(arg)) {
    return al_str(arg);
  } else {
    return al_format_sexp(arg);
  }
}

/// Validate one (import <sym>) form against module naming rules and self-import cycles, deduplicating imports.
[[nodiscard]] XarResult xar_check_import_form(AlVal form, AlVal cur_mod, XarStrSet seen_imps, XarStrList imps_rev) {
  if (!al_is_pair(al_tail(form))) {
    return XarResult{nullptr, "Security error: invalid module name: "};
  } else {
    const auto arg = al_head(al_tail(form));
    if (!al_is_sym(arg)) {
      return XarResult{nullptr, al_cat("Security error: invalid module name: ", xar_format_bad_mod_arg(arg))};
    } else {
      const auto nm = al_str(arg);
      if (!xar_valid_mod_name_p(nm)) {
        return XarResult{nullptr, al_cat("Security error: invalid module name: ", nm)};
      } else if ((!al_is_null(cur_mod)) && al_equal(nm, cur_mod)) {
        return XarResult{nullptr, al_cat("Module error: circular import detected: ", cur_mod, " -> ", cur_mod)};
      } else if (al_has(seen_imps, nm)) {
        return XarResult{true, al_cons(seen_imps, imps_rev)};
      } else {
        return XarResult{true, al_cons(al_put(seen_imps, nm, true), al_cons(nm, imps_rev))};
      }
    }
  }
}

/// Scan direct child forms inside a (module ...) block to collect its (import ...) declarations.
[[nodiscard]] XarResult xar_scan_mod_children(AlVal forms, AlVal cur_mod, XarStrSet seen_imps, XarStrList imps_rev) {
  if (!al_is_pair(forms)) {
    return XarResult{true, al_cons(seen_imps, imps_rev)};
  } else {
    const auto f = al_head(forms);
    if (al_is_pair(f) && al_eq(al_head(f), al_sym("import"))) {
      return xar_let_ok(
        (ir(xar_check_import_form(f, cur_mod, seen_imps, imps_rev)))(),
        xar_scan_mod_children(al_tail(forms), cur_mod, al_head(ir), al_tail(ir))
      );
    } else {
      return xar_scan_mod_children(al_tail(forms), cur_mod, seen_imps, imps_rev);
    }
  }
}

/// Walk top-level forms of a file to collect inline (module ...) names and deduplicated (import ...) names.
[[nodiscard]] XarResult xar_scan_ast_mods_loop(AlVal forms, XarStrSet inlines, XarStrSet seen_imps, XarStrList imps_rev) {
  if (!al_is_pair(forms)) {
    return XarResult{true, std::vector<AlVal>{inlines, al_reverse(imps_rev)}};
  } else {
    const auto f = al_head(forms);
    if (al_is_pair(f) && al_eq(al_head(f), al_sym("module"))) {
      const auto mname = al_if((al_is_pair(al_tail(f)) && al_is_sym(al_head(al_tail(f)))), [&]() { return al_str(al_head(al_tail(f))); }, [&]() { return nullptr; });
      const auto in2 = al_if((!al_is_null(mname)), [&]() { return al_put(inlines, mname, true); }, [&]() { return inlines; });
      return xar_let_ok(
        (cr(al_if(al_is_pair(al_tail(f)), [&]() { return xar_scan_mod_children(al_tail(al_tail(f)), mname, seen_imps, imps_rev); }, [&]() { return al_cons(true, al_cons(seen_imps, imps_rev)); })))(),
        xar_scan_ast_mods_loop(al_tail(forms), in2, al_head(cr), al_tail(cr))
      );
    } else if (al_is_pair(f) && al_eq(al_head(f), al_sym("import"))) {
      return xar_let_ok(
        (ir(xar_check_import_form(f, nullptr, seen_imps, imps_rev)))(),
        xar_scan_ast_mods_loop(al_tail(forms), inlines, al_head(ir), al_tail(ir))
      );
    } else {
      return xar_scan_ast_mods_loop(al_tail(forms), inlines, seen_imps, imps_rev);
    }
  }
}

/// Extract inline module names and ordered external import names from parsed top-level AST forms.
[[nodiscard]] XarResult xar_scan_ast_mods_imports(AlVal forms) {
  return xar_scan_ast_mods_loop(forms, {}, {}, {});
}

/// Filter out inline-defined modules from an import list so only external file dependencies remain.
[[nodiscard]] XarStrList xar_filter_ext_imports_loop(XarStrList imps, XarStrSet inlines, XarStrList acc) {
  if (al_list_empty(imps)) {
    return al_reverse(acc);
  } else {
    const auto m = al_head(imps);
    if (al_has(inlines, m)) {
      return xar_filter_ext_imports_loop(al_tail(imps), inlines, acc);
    } else {
      return xar_filter_ext_imports_loop(al_tail(imps), inlines, al_cons(m, acc));
    }
  }
}

/// Format a circular import chain from the active DFS stack for diagnostics.
[[nodiscard]] std::string xar_format_cycle_loop(XarStrList active, std::string target, XarStrList acc) {
  if (al_list_empty(active)) {
    return al_string_join(al_cons(target, acc), " -> ");
  } else {
    const auto m = al_head(active);
    if (al_equal(m, target)) {
      return al_string_join(al_cons(m, acc), " -> ");
    } else {
      return xar_format_cycle_loop(al_tail(active), target, al_cons(m, acc));
    }
  }
}

/// Push pending ('visit mod depth) frames onto the explicit iterative DFS stack.
[[nodiscard]] std::vector<AlVal> xar_push_visit_frames(XarStrList imps, int64_t depth, std::vector<AlVal> stack) {
  if (al_list_empty(imps)) {
    return stack;
  } else {
    return xar_push_visit_frames(
      al_tail(imps),
      depth,
      al_cons(al_list(al_sym("visit"), al_head(imps), depth), stack)
    );
  }
}

/// Test whether the 6 bytes at index i spell 'module' case-insensitively.
// local
[[nodiscard]] bool xar_module_at_p(std::string s, int64_t i, int64_t n) {
  return ((al_fx_add(i, int64_t{6}) <= n) &&
    (xar_ascii_tolower(al_at(s, i)) == int64_t{109}) &&
    (xar_ascii_tolower(al_at(s, al_fx_add(i, int64_t{1}))) == int64_t{111}) &&
    (xar_ascii_tolower(al_at(s, al_fx_add(i, int64_t{2}))) == int64_t{100}) &&
    (xar_ascii_tolower(al_at(s, al_fx_add(i, int64_t{3}))) == int64_t{117}) &&
    (xar_ascii_tolower(al_at(s, al_fx_add(i, int64_t{4}))) == int64_t{108}) &&
    (xar_ascii_tolower(al_at(s, al_fx_add(i, int64_t{5}))) == int64_t{101}));
}

/// Advance past optional line-0 `#!` shebang matching `try-parse-lisp`.
// local
[[nodiscard]] int64_t xar_raw_skip_shebang(std::string s, int64_t n) {
  if ((n >= int64_t{2}) && (al_at_c<0>(s) == int64_t{35}) && (al_at_c<1>(s) == int64_t{33})) {
    const auto nl = al_bytes_find_byte(s, int64_t{2}, int64_t{10});
    if (nl < int64_t{0}) {
      return n;
    } else {
      return al_fx_add(nl, int64_t{1});
    }
  } else {
    return int64_t{0};
  }
}

/// Skip ASCII whitespace and `;`-to-newline comments natively.
// local
[[nodiscard]] int64_t xar_raw_skip_ws(std::string s, int64_t i, int64_t n) {
  const auto p = al_bytes_skip_ws(s, i);
  if (p >= n) {
    return n;
  } else if (al_at(s, p) == int64_t{59}) {
    const auto nl = al_bytes_find_byte(s, al_fx_add(p, int64_t{1}), int64_t{10});
    if (nl < int64_t{0}) {
      return n;
    } else {
      return xar_raw_skip_ws(s, al_fx_add(nl, int64_t{1}), n);
    }
  } else {
    return p;
  }
}

/// Advance through a `"..."` or `|...|` literal in O(N) total bytes by retaining the next terminator offset `q` across non-terminator escapes.
// local
[[nodiscard]] int64_t xar_raw_skip_lit_loop(std::string s, int64_t n, int64_t term, int64_t q, int64_t bs) {
  if ((bs < int64_t{0}) || (bs > q)) {
    return al_fx_add(q, int64_t{1});
  } else if (al_fx_add(bs, int64_t{1}) == q) {
    const auto next = al_fx_add(bs, int64_t{2});
    if (next >= n) {
      return int64_t{-1};
    } else {
      const auto nq = al_bytes_find_byte(s, next, term);
      if (nq < int64_t{0}) {
        return int64_t{-1};
      } else {
        return xar_raw_skip_lit_loop(s, n, term, nq, al_bytes_find_byte(s, next, int64_t{92}));
      }
    }
  } else {
    const auto next = al_fx_add(bs, int64_t{2});
    if (next >= n) {
      return int64_t{-1};
    } else {
      return xar_raw_skip_lit_loop(s, n, term, q, al_bytes_find_byte(s, next, int64_t{92}));
    }
  }
}

/// Skip a `"..."` string or `|...|` bar-symbol literal in linear O(N) time using native `bytes-find-byte`, returning -1 if unterminated.
// local
[[nodiscard]] int64_t xar_raw_skip_lit(std::string s, int64_t i, int64_t n, int64_t term) {
  if (i >= n) {
    return int64_t{-1};
  } else {
    const auto q = al_bytes_find_byte(s, i, term);
    if (q < int64_t{0}) {
      return int64_t{-1};
    } else {
      return xar_raw_skip_lit_loop(s, n, term, q, al_bytes_find_byte(s, i, int64_t{92}));
    }
  }
}

/// Skip a balanced S-expression starting with `depth >= 1` after `(` or `#(`, inlining whitespace, comments, and post-atom delimiters.
// local
[[nodiscard]] int64_t xar_raw_skip_balanced(std::string s, int64_t i, int64_t n, int64_t depth, bool dq) {
  const auto p = (((i < n) && (al_at(s, i) > int64_t{32})) ? i : al_bytes_skip_ws(s, i));
  if (p >= n) {
    return int64_t{-1};
  } else {
    const auto c = al_at(s, p);
    if (c == int64_t{41}) {
      if (dq) {
        return int64_t{-1};
      } else if (depth <= int64_t{1}) {
        return al_fx_add(p, int64_t{1});
      } else {
        return xar_raw_skip_balanced(
          s,
          al_fx_add(p, int64_t{1}),
          n,
          al_fx_sub(depth, int64_t{1}),
          false
        );
      }
    } else if (c == int64_t{40}) {
      return xar_raw_skip_balanced(
        s,
        al_fx_add(p, int64_t{1}),
        n,
        al_fx_add(depth, int64_t{1}),
        false
      );
    } else if (c == int64_t{59}) {
      const auto nl = al_bytes_find_byte(s, al_fx_add(p, int64_t{1}), int64_t{10});
      if (nl < int64_t{0}) {
        return int64_t{-1};
      } else {
        return xar_raw_skip_balanced(s, al_fx_add(nl, int64_t{1}), n, depth, dq);
      }
    } else if ((c == int64_t{35}) &&
      (al_fx_add(p, int64_t{1}) < n) &&
      (al_at(s, al_fx_add(p, int64_t{1})) == int64_t{40})) {
      return xar_raw_skip_balanced(
        s,
        al_fx_add(p, int64_t{2}),
        n,
        al_fx_add(depth, int64_t{1}),
        false
      );
    } else if ((c == int64_t{34}) || (c == int64_t{124})) {
      const auto end = xar_raw_skip_lit(s, al_fx_add(p, int64_t{1}), n, c);
      if (end < int64_t{0}) {
        return int64_t{-1};
      } else {
        return xar_raw_skip_balanced(s, end, n, depth, false);
      }
    } else if ((c == int64_t{39}) || (c == int64_t{96})) {
      return xar_raw_skip_balanced(s, al_fx_add(p, int64_t{1}), n, depth, true);
    } else if (c == int64_t{44}) {
      const auto step = (((al_fx_add(p, int64_t{1}) < n) && (al_at(s, al_fx_add(p, int64_t{1})) == int64_t{64})) ? int64_t{2} : int64_t{1});
      return xar_raw_skip_balanced(s, al_fx_add(p, step), n, depth, true);
    } else {
      const auto end = al_bytes_scan_atom(s, al_fx_add(p, int64_t{1}));
      if (end >= n) {
        return int64_t{-1};
      } else {
        const auto c1 = al_at(s, end);
        if (c1 == int64_t{32}) {
          return xar_raw_skip_balanced(s, al_fx_add(end, int64_t{1}), n, depth, false);
        } else if (c1 == int64_t{41}) {
          if (depth <= int64_t{1}) {
            return al_fx_add(end, int64_t{1});
          } else {
            return xar_raw_skip_balanced(
              s,
              al_fx_add(end, int64_t{1}),
              n,
              al_fx_sub(depth, int64_t{1}),
              false
            );
          }
        } else {
          return xar_raw_skip_balanced(s, end, n, depth, false);
        }
      }
    }
  }
}

/// Skip one raw S-expression datum (including leading quote prefixes), returning end offset or -1 on error.
// local
[[nodiscard]] int64_t xar_raw_skip_datum(std::string s, int64_t i, int64_t n) {
  const auto p = xar_raw_skip_ws(s, i, n);
  if (p >= n) {
    return int64_t{-1};
  } else {
    const auto c = al_at(s, p);
    if (c == int64_t{41}) {
      return int64_t{-1};
    } else if (c == int64_t{40}) {
      return xar_raw_skip_balanced(s, al_fx_add(p, int64_t{1}), n, int64_t{1}, false);
    } else if ((c == int64_t{35}) &&
      (al_fx_add(p, int64_t{1}) < n) &&
      (al_at(s, al_fx_add(p, int64_t{1})) == int64_t{40})) {
      return xar_raw_skip_balanced(s, al_fx_add(p, int64_t{2}), n, int64_t{1}, false);
    } else if ((c == int64_t{34}) || (c == int64_t{124})) {
      return xar_raw_skip_lit(s, al_fx_add(p, int64_t{1}), n, c);
    } else if ((c == int64_t{39}) || (c == int64_t{96})) {
      return xar_raw_skip_datum(s, al_fx_add(p, int64_t{1}), n);
    } else if (c == int64_t{44}) {
      const auto step = (((al_fx_add(p, int64_t{1}) < n) && (al_at(s, al_fx_add(p, int64_t{1})) == int64_t{64})) ? int64_t{2} : int64_t{1});
      return xar_raw_skip_datum(s, al_fx_add(p, step), n);
    } else {
      const auto end = al_bytes_scan_atom(s, p);
      if (end <= p) {
        return al_fx_add(p, int64_t{1});
      } else {
        return end;
      }
    }
  }
}

/// Parse a tiny single-form slice `(import ...)` via `try-parse-lisp` and validate it via `xar-check-import-form`.
// local
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xar_check_raw_import(std::string txt, int64_t start, int64_t end, AlVal cur_mod, XarStrSet seen_imps, XarStrList imps_rev) {
  const auto r = al_try_parse_lisp(al_sub(txt, start, end));
  if (!(al_eq(al_vec_get_or(r, int64_t{0}, al_sym("err")), al_sym("ok")))) {
    return std::make_tuple(al_sym("fallback"), nullptr, nullptr);
  } else {
    const auto fs = al_vec_get_or(r, int64_t{1}, nullptr);
    if (al_is_pair(fs) && al_is_null(al_tail(fs)) && al_is_pair(al_head(fs))) {
      const auto ir = xar_check_import_form(al_head(fs), cur_mod, seen_imps, imps_rev);
      if (al_truthy(al_head(ir))) {
        return std::make_tuple(al_sym("ok"), al_head(al_tail(ir)), al_tail(al_tail(ir)));
      } else {
        return std::make_tuple(al_sym("err"), al_tail(ir), nullptr);
      }
    } else {
      return std::make_tuple(al_sym("fallback"), nullptr, nullptr);
    }
  }
}

/// Parse one tiny token slice via `try-parse-lisp` to decode bar-escaped `|...|` symbols with 100% One-Reader fidelity.
// local
[[nodiscard]] AlVal xar_parse_one_sym(std::string s, int64_t start, int64_t end) {
  const auto r = al_try_parse_lisp(al_sub(s, start, end));
  if (al_eq(al_vec_get_or(r, int64_t{0}, al_sym("err")), al_sym("ok"))) {
    const auto fs = al_vec_get_or(r, int64_t{1}, nullptr);
    if (al_is_pair(fs) && al_is_null(al_tail(fs)) && al_is_sym(al_head(fs))) {
      return al_head(fs);
    } else {
      return nullptr;
    }
  } else {
    return nullptr;
  }
}

/// Finish one module-body child form whose head ends at HEND: validate it when it is an `(import ...)`, then
/// resume the child scan after it.
// local
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal> xar_m_scan_mod_form(std::string txt, int64_t p, int64_t hend, bool is_imp, int64_t n, AlVal cur_mod, XarStrSet seen_imps, XarStrList imps_rev) {
  const auto end = xar_raw_skip_balanced(txt, hend, n, int64_t{1}, false);
  if (end < int64_t{0}) {
    return std::make_tuple(al_sym("fallback"), n, seen_imps, imps_rev);
  } else if (is_imp) {
    const auto [st, a, b] = xar_check_raw_import(txt, p, end, cur_mod, seen_imps, imps_rev);
    if (al_eq(st, al_sym("ok"))) {
      return xar_fast_scan_mod_children(txt, end, n, cur_mod, a, b);
    } else {
      return std::make_tuple(st, a, b, nullptr);
    }
  } else {
    return xar_fast_scan_mod_children(txt, end, n, cur_mod, seen_imps, imps_rev);
  }
}

/// Scan direct child forms inside a top-level `(module ...)` body, parsing only `(import ...)` forms and skipping all other forms.
// local
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal, AlVal> xar_fast_scan_mod_children(std::string txt, int64_t i, int64_t n, AlVal cur_mod, XarStrSet seen_imps, XarStrList imps_rev) {
  const auto p = xar_raw_skip_ws(txt, i, n);
  if (p >= n) {
    return std::make_tuple(al_sym("fallback"), n, seen_imps, imps_rev);
  } else {
    const auto c = al_at(txt, p);
    if (c == int64_t{41}) {
      return std::make_tuple(al_sym("ok"), al_fx_add(p, int64_t{1}), seen_imps, imps_rev);
    } else if (c == int64_t{40}) {
      const auto hp = xar_raw_skip_ws(txt, al_fx_add(p, int64_t{1}), n);
      if (hp >= n) {
        return std::make_tuple(al_sym("fallback"), n, seen_imps, imps_rev);
      } else {
        const auto hc = al_at(txt, hp);
        if (hc == int64_t{41}) {
          return xar_fast_scan_mod_children(
            txt,
            al_fx_add(hp, int64_t{1}),
            n,
            cur_mod,
            seen_imps,
            imps_rev
          );
        } else if (hc == int64_t{124}) {
          const auto hend = xar_raw_skip_lit(txt, al_fx_add(hp, int64_t{1}), n, int64_t{124});
          if (hend < int64_t{0}) {
            return std::make_tuple(al_sym("fallback"), n, seen_imps, imps_rev);
          } else {
            return xar_m_scan_mod_form(
              txt,
              p,
              hend,
              al_eq(xar_parse_one_sym(txt, hp, hend), al_sym("import")),
              n,
              cur_mod,
              seen_imps,
              imps_rev
            );
          }
        } else if ((hc == int64_t{40}) ||
          (hc == int64_t{34}) ||
          (hc == int64_t{39}) ||
          (hc == int64_t{96}) ||
          (hc == int64_t{44}) ||
          ((hc == int64_t{35}) &&
            (al_fx_add(hp, int64_t{1}) < n) &&
            (al_at(txt, al_fx_add(hp, int64_t{1})) == int64_t{40}))) {
          const auto end = xar_raw_skip_balanced(txt, hp, n, int64_t{1}, false);
          if (end < int64_t{0}) {
            return std::make_tuple(al_sym("fallback"), n, seen_imps, imps_rev);
          } else {
            return xar_fast_scan_mod_children(txt, end, n, cur_mod, seen_imps, imps_rev);
          }
        } else {
          const auto hend = al_bytes_scan_atom(txt, hp);
          return xar_m_scan_mod_form(
            txt,
            p,
            hend,
            ((al_fx_sub(hend, hp) == int64_t{6}) && xar_import_at_p(txt, hp, n)),
            n,
            cur_mod,
            seen_imps,
            imps_rev
          );
        }
      }
    } else {
      const auto end = xar_raw_skip_datum(txt, p, n);
      if (end < int64_t{0}) {
        return std::make_tuple(al_sym("fallback"), n, seen_imps, imps_rev);
      } else if ((al_fx_sub(end, p) == int64_t{1}) && (c == int64_t{46})) {
        return std::make_tuple(al_sym("fallback"), n, seen_imps, imps_rev);
      } else {
        return xar_fast_scan_mod_children(txt, end, n, cur_mod, seen_imps, imps_rev);
      }
    }
  }
}

/// Finish one top-level form whose head symbol ends at HEND: validate an `import` head, descend into a
/// `module` body, or skip any other form, then resume the top-level scan after it.
// local
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xar_m_scan_top_form(std::string txt, int64_t p, int64_t hend, AlVal kind, int64_t n, XarStrSet inlines, XarStrSet seen_imps, XarStrList imps_rev) {
  if (al_eq(kind, al_sym("import"))) {
    const auto end = xar_raw_skip_balanced(txt, hend, n, int64_t{1}, false);
    if (end < int64_t{0}) {
      return std::make_tuple(al_sym("fallback"), nullptr, nullptr);
    } else {
      const auto [st, a, b] = xar_check_raw_import(txt, p, end, nullptr, seen_imps, imps_rev);
      if (al_eq(st, al_sym("ok"))) {
        return xar_fast_scan_top(txt, end, n, inlines, a, b);
      } else {
        return std::make_tuple(st, a, nullptr);
      }
    }
  } else if (al_eq(kind, al_sym("module"))) {
    const auto np = xar_raw_skip_ws(txt, hend, n);
    if (np >= n) {
      return std::make_tuple(al_sym("fallback"), nullptr, nullptr);
    } else if (al_at(txt, np) == int64_t{41}) {
      return xar_fast_scan_top(txt, al_fx_add(np, int64_t{1}), n, inlines, seen_imps, imps_rev);
    } else {
      const auto nend = xar_raw_skip_datum(txt, np, n);
      const auto nc = al_at(txt, np);
      if ((nend < int64_t{0}) || ((al_fx_sub(nend, np) == int64_t{1}) && (nc == int64_t{46}))) {
        return std::make_tuple(al_sym("fallback"), nullptr, nullptr);
      } else {
        const auto msym = [&]() -> AlVal {
          if ((nc == int64_t{40}) ||
            (nc == int64_t{34}) ||
            (nc == int64_t{39}) ||
            (nc == int64_t{96}) ||
            (nc == int64_t{44})) {
            return nullptr;
          } else {
            return xar_parse_one_sym(txt, np, nend);
          }
        }();
        const auto mname = al_if(al_is_null(msym), [&]() { return nullptr; }, [&]() { return al_str(msym); });
        const auto in2 = al_if(al_is_null(mname), [&]() { return inlines; }, [&]() { return al_put(inlines, mname, true); });
        const auto [st, mend, s2, ir2] = xar_fast_scan_mod_children(txt, nend, n, mname, seen_imps, imps_rev);
        if (al_eq(st, al_sym("ok"))) {
          return xar_fast_scan_top(txt, mend, n, in2, s2, ir2);
        } else {
          return std::make_tuple(st, mend, nullptr);
        }
      }
    }
  } else {
    const auto end = xar_raw_skip_balanced(txt, hend, n, int64_t{1}, false);
    if (end < int64_t{0}) {
      return std::make_tuple(al_sym("fallback"), nullptr, nullptr);
    } else {
      return xar_fast_scan_top(txt, end, n, inlines, seen_imps, imps_rev);
    }
  }
}

/// Scan top-level forms in raw source bytes without building a full AST, parsing only `(import ...)` and `(module <name> ...)` headers.
// local
[[nodiscard]] std::tuple<AlVal, AlVal, AlVal> xar_fast_scan_top(std::string txt, int64_t i, int64_t n, XarStrSet inlines, XarStrSet seen_imps, XarStrList imps_rev) {
  const auto p = xar_raw_skip_ws(txt, i, n);
  if (p >= n) {
    return std::make_tuple(al_sym("ok"), inlines, al_reverse(imps_rev));
  } else {
    const auto c = al_at(txt, p);
    if (c == int64_t{41}) {
      return std::make_tuple(al_sym("fallback"), nullptr, nullptr);
    } else if (c == int64_t{40}) {
      const auto hp = xar_raw_skip_ws(txt, al_fx_add(p, int64_t{1}), n);
      if (hp >= n) {
        return std::make_tuple(al_sym("fallback"), nullptr, nullptr);
      } else {
        const auto hc = al_at(txt, hp);
        if (hc == int64_t{41}) {
          return xar_fast_scan_top(txt, al_fx_add(hp, int64_t{1}), n, inlines, seen_imps, imps_rev);
        } else if (hc == int64_t{124}) {
          const auto hend = xar_raw_skip_lit(txt, al_fx_add(hp, int64_t{1}), n, int64_t{124});
          if (hend < int64_t{0}) {
            return std::make_tuple(al_sym("fallback"), nullptr, nullptr);
          } else {
            return xar_m_scan_top_form(
              txt,
              p,
              hend,
              xar_parse_one_sym(txt, hp, hend),
              n,
              inlines,
              seen_imps,
              imps_rev
            );
          }
        } else if ((hc == int64_t{40}) ||
          (hc == int64_t{34}) ||
          (hc == int64_t{39}) ||
          (hc == int64_t{96}) ||
          (hc == int64_t{44}) ||
          ((hc == int64_t{35}) &&
            (al_fx_add(hp, int64_t{1}) < n) &&
            (al_at(txt, al_fx_add(hp, int64_t{1})) == int64_t{40}))) {
          const auto end = xar_raw_skip_balanced(txt, hp, n, int64_t{1}, false);
          if (end < int64_t{0}) {
            return std::make_tuple(al_sym("fallback"), nullptr, nullptr);
          } else {
            return xar_fast_scan_top(txt, end, n, inlines, seen_imps, imps_rev);
          }
        } else {
          const auto hend = al_bytes_scan_atom(txt, hp);
          const auto hlen = al_fx_sub(hend, hp);
          const auto kind = [&]() -> AlVal {
            if ((hlen == int64_t{6}) && xar_import_at_p(txt, hp, n)) {
              return al_sym("import");
            } else if ((hlen == int64_t{6}) && xar_module_at_p(txt, hp, n)) {
              return al_sym("module");
            } else {
              return nullptr;
            }
          }();
          return xar_m_scan_top_form(txt, p, hend, kind, n, inlines, seen_imps, imps_rev);
        }
      }
    } else {
      const auto end = xar_raw_skip_datum(txt, p, n);
      if ((end < int64_t{0}) || ((al_fx_sub(end, p) == int64_t{1}) && (c == int64_t{46}))) {
        return std::make_tuple(al_sym("fallback"), nullptr, nullptr);
      } else {
        return xar_fast_scan_top(txt, end, n, inlines, seen_imps, imps_rev);
      }
    }
  }
}

/// Scan an Alien source file purely to extract its inline module names and import list, falling back to full `xar-parse-lisp` on syntax errors.
[[nodiscard]] XarResult xar_scan_file_imports(std::string path, std::string txt) {
  const auto n = al_len(txt);
  const auto start = xar_raw_skip_shebang(txt, n);
  const auto [st, a, b] = xar_fast_scan_top(txt, start, n, {}, {}, {});
  if (al_eq(st, al_sym("ok"))) {
    return XarResult{true, std::vector<AlVal>{a, b}};
  } else if (al_eq(st, al_sym("err"))) {
    return XarResult{nullptr, a};
  } else {
    return xar_let_ok_with(
      e(al_cons(nullptr, al_cat("parse error in ", path, ": ", e))),
      forms(xar_parse_lisp(txt))(),
      xar_scan_ast_mods_imports(forms)
    );
  }
}

/// Iteratively resolve transitive external (import ...) dependencies using pre-validated search roots.
// local
// effects: (!fs-ro !try)
[[nodiscard]] XarResult xar_resolve_dfs_prepped(std::vector<AlVal> stack, XarStrSet visiting, XarStrList active, XarStrSet visited, int64_t cnt, std::vector<XarVecRes> ordered_rev, std::string entry_dir, AlVal lib_dir, XarTagResult entry_r, XarTagResult lib_r) {
  if (al_list_empty(stack)) {
    return XarResult{true, al_reverse(ordered_rev)};
  } else {
    const auto fr = al_head(stack);
    const auto rem = al_tail(stack);
    const auto tag = al_head(fr);
    const auto mname = al_nth(int64_t{1}, fr);
    if (al_eq(tag, al_sym("finish"))) {
      const auto mpath = al_nth(int64_t{2}, fr);
      const auto mtxt = al_nth(int64_t{3}, fr);
      return xar_resolve_dfs_prepped(
        rem,
        al_del(visiting, mname),
        al_tail(active),
        al_put(visited, mname, true),
        cnt,
        al_cons(std::vector<AlVal>{mname, mpath, mtxt}, ordered_rev),
        entry_dir,
        lib_dir,
        entry_r,
        lib_r
      );
    } else {
      const auto depth = al_nth(int64_t{2}, fr);
      if (al_has(visited, mname)) {
        return xar_resolve_dfs_prepped(
          rem,
          visiting,
          active,
          visited,
          cnt,
          ordered_rev,
          entry_dir,
          lib_dir,
          entry_r,
          lib_r
        );
      } else if (al_has(visiting, mname)) {
        return XarResult{nullptr, al_cat("Module error: circular import detected: ", xar_format_cycle_loop(active, mname, XarStrList{mname}))};
      } else if (depth > int64_t{64}) {
        return XarResult{nullptr, "Module error: import recursion depth exceeds limit (64)"};
      } else if (cnt >= int64_t{256}) {
        return XarResult{nullptr, "Module error: resolved module count exceeds limit (256)"};
      } else {
        return xar_let_err_with(
          e(al_cons(nullptr, e)),
          (mpath(xar_find_mod_file_prepped(mname, entry_r, lib_r, entry_dir, lib_dir)))(),
          xar_let_ok(
            mtxt(xar_try_read_file(mpath))(info(xar_scan_file_imports(mpath, mtxt))),
            [&]() -> AlVal {
              const auto inlines = al_vec_get_or(info, int64_t{0}, AlMap{});
              const auto imps = al_vec_get_or(info, int64_t{1}, nullptr);
              if (!(al_has(inlines, mname))) {
                return al_cons(nullptr, al_cat("Module error: file ", mpath, " must declare (module ", mname, " ...)"));
              } else if (xar_str_list_contains_p(imps, mname)) {
                return al_cons(nullptr, al_cat("Module error: circular import detected: ", mname, " -> ", mname));
              } else {
                const auto ext_imps = xar_filter_ext_imports_loop(imps, inlines, {});
                const auto st1 = al_cons(al_list(al_sym("finish"), mname, mpath, mtxt), rem);
                const auto st2 = xar_push_visit_frames(al_reverse(ext_imps), al_fx_add(depth, int64_t{1}), st1);
                return xar_resolve_dfs_prepped(
                  st2,
                  al_put(visiting, mname, true),
                  al_cons(mname, active),
                  visited,
                  al_fx_add(cnt, int64_t{1}),
                  ordered_rev,
                  entry_dir,
                  lib_dir,
                  entry_r,
                  lib_r
                );
              }
            }()
          )
        );
      }
    }
  }
}

/// Iteratively resolve transitive external (import ...) dependencies in deterministic DFS post-order with cycle/depth/count guards.
// effects: (!fs-ro !try)
[[nodiscard]] XarResult xar_resolve_dfs_loop(std::vector<AlVal> stack, XarStrSet visiting, XarStrList active, XarStrSet visited, int64_t cnt, std::vector<XarVecRes> ordered_rev, std::string entry_dir, AlVal lib_dir) {
  return xar_resolve_dfs_prepped(
    stack,
    visiting,
    active,
    visited,
    cnt,
    ordered_rev,
    entry_dir,
    lib_dir,
    xar_prep_mod_root(entry_dir),
    xar_prep_mod_root(lib_dir)
  );
}

/// Read the script source and resolve all transitive imported modules into (t . #(src mods)).
// effects: (!fs-ro !try)
[[nodiscard]] XarResult xar_collect_script_deps(std::string script_path, AlVal lib_dir) {
  return xar_let_ok(
    src(xar_try_read_file(script_path))(),
    [&]() -> AlVal {
      if (!xar_may_have_import_p(src)) {
        return al_cons(true, std::vector<AlVal>{src, nullptr});
      } else {
        return xar_let_ok(
          (info(xar_scan_file_imports(script_path, src)))(),
          [&]() -> AlVal {
            const auto inlines = al_vec_get_or(info, int64_t{0}, AlMap{});
            const auto imps = al_vec_get_or(info, int64_t{1}, nullptr);
            const auto ext_imps = xar_filter_ext_imports_loop(imps, inlines, {});
            if (al_list_empty(ext_imps)) {
              return al_cons(true, std::vector<AlVal>{src, nullptr});
            } else {
              const auto entry_dir = xar_dirname(script_path);
              const auto init_st = xar_push_visit_frames(al_reverse(ext_imps), int64_t{1}, {});
              return xar_let_ok(
                (mods(xar_resolve_dfs_loop(init_st, {}, {}, {}, int64_t{0}, {}, entry_dir, lib_dir)))(),
                al_cons(true, std::vector<AlVal>{src, mods})
              );
            }
          }()
        );
      }
    }()
  );
}

/// Classify a top-level definition head as 'pub (def/defun), 'priv (def-/defun-local), or nil for any other head.
// local
[[nodiscard]] AlVal xar_def_kind(AlVal hd) {
  if (al_eq(hd, al_sym("def")) || al_eq(hd, al_sym("defun"))) {
    return al_sym("pub");
  } else if (al_eq(hd, al_sym("def-")) || al_eq(hd, al_sym("defun-local"))) {
    return al_sym("priv");
  } else {
    return nullptr;
  }
}

/// Return the name a `(def name ...)` or generic `(def (name tvar ...) ...)` form defines, or nil when it has none.
// local
[[nodiscard]] AlVal xar_def_name(AlVal f) {
  if (!al_is_pair(al_tail(f))) {
    return nullptr;
  } else {
    const auto h = al_head(al_tail(f));
    if (al_is_sym(h)) {
      return al_str(h);
    } else if (al_is_pair(h) && al_is_sym(al_head(h))) {
      return al_str(al_head(h));
    } else {
      return nullptr;
    }
  }
}

/// Recognize declaration heads (functions, macros, types, exports, FFI) that never run code at program init.
// local
[[nodiscard]] bool xar_inert_head_p(AlVal hd) {
  return ((!al_is_null(xar_def_kind(hd))) ||
    al_eq(hd, al_sym("defmacro")) ||
    al_eq(hd, al_sym("struct")) ||
    al_eq(hd, al_sym("data")) ||
    al_eq(hd, al_sym("type")) ||
    al_eq(hd, al_sym("export")) ||
    al_eq(hd, al_sym("export-c")) ||
    al_eq(hd, al_sym("extern-c")));
}

/// True when every form of a list is a declaration or an `(import ...)`, so evaluating it at init runs no code.
// local
[[nodiscard]] bool xar_inert_forms_p(AlVal forms) {
  if (!al_is_pair(forms)) {
    return al_is_null(forms);
  } else {
    const auto f = al_head(forms);
    return (al_is_pair(f) &&
      (xar_inert_head_p(al_head(f)) || al_eq(al_head(f), al_sym("import"))) &&
      xar_inert_forms_p(al_tail(forms)));
  }
}

/// Collect the compiler's export names from an `(export ...)` element list (it applies `str` to every element).
// local
[[nodiscard]] XarStrList xar_export_names_loop(AlVal xs, XarStrList acc) {
  if (!al_is_pair(xs)) {
    return acc;
  } else {
    const auto x = al_head(xs);
    return xar_export_names_loop(
      al_tail(xs),
      al_cons(al_if((al_is_sym(x) || al_is_str(x)), [&]() { return al_str(x); }, [&]() { return ""; }), acc)
    );
  }
}

/// True when a `(module name ...)` body directly defines xa-cli-main, which stays module-scoped and is never exported.
// local
[[nodiscard]] bool xar_mod_defines_cli_p(AlVal forms) {
  if (!al_is_pair(forms)) {
    return false;
  } else {
    const auto f = al_head(forms);
    return ((al_is_pair(f) &&
        (!al_is_null(xar_def_kind(al_head(f)))) &&
        al_equal(xar_def_name(f), "xa-cli-main")) ||
      xar_mod_defines_cli_p(al_tail(forms)));
  }
}

/// Fold entry-script top-level forms into #(cli-kind cli-in-mod main-def export-names active-p), where active-p
/// marks a form (expression, macro call, defvar, code-running module) that runs or may generate code at init.
// local
[[nodiscard]] XarVecRes xar_entry_scan_loop(AlVal forms, AlVal cli_kind, bool cli_in_mod, bool main_def, XarStrList exps, bool active) {
  if (!al_is_pair(forms)) {
    return XarVecRes{cli_kind, cli_in_mod, main_def, exps, active};
  } else {
    const auto f = al_head(forms);
    const auto rest = al_tail(forms);
    const auto hd = al_if(al_is_pair(f), [&]() { return al_head(f); }, [&]() { return nullptr; });
    const auto kind = xar_def_kind(hd);
    const auto nm = al_if(al_is_null(kind), [&]() { return nullptr; }, [&]() { return xar_def_name(f); });
    if (!al_is_pair(f)) {
      return xar_entry_scan_loop(rest, cli_kind, cli_in_mod, main_def, exps, true);
    } else if ((!al_is_null(kind)) && al_equal(nm, "xa-cli-main")) {
      return xar_entry_scan_loop(
        rest,
        al_if(al_eq(cli_kind, al_sym("pub")), [&]() { return al_sym("pub"); }, [&]() { return kind; }),
        cli_in_mod,
        main_def,
        exps,
        active
      );
    } else if ((!al_is_null(kind)) && al_equal(nm, "main")) {
      return xar_entry_scan_loop(rest, cli_kind, cli_in_mod, true, exps, active);
    } else if (al_eq(hd, al_sym("export"))) {
      return xar_entry_scan_loop(
        rest,
        cli_kind,
        cli_in_mod,
        main_def,
        xar_export_names_loop(al_tail(f), exps),
        active
      );
    } else if (al_eq(hd, al_sym("export-c"))) {
      const auto afn = [&]() -> AlVal {
        if (al_is_pair(al_tail(f)) &&
          al_is_pair(al_tail(al_tail(f))) &&
          al_is_sym(al_head(al_tail(al_tail(f))))) {
          return al_str(al_head(al_tail(al_tail(f))));
        } else {
          return "";
        }
      }();
      return xar_entry_scan_loop(rest, cli_kind, cli_in_mod, main_def, al_cons(afn, exps), active);
    } else if (xar_inert_head_p(hd) || al_eq(hd, al_sym("import"))) {
      return xar_entry_scan_loop(rest, cli_kind, cli_in_mod, main_def, exps, active);
    } else if (al_eq(hd, al_sym("module"))) {
      const auto body = al_if(al_is_pair(al_tail(f)), [&]() { return al_tail(al_tail(f)); }, [&]() { return nullptr; });
      return xar_entry_scan_loop(
        rest,
        cli_kind,
        (cli_in_mod || xar_mod_defines_cli_p(body)),
        main_def,
        exps,
        (active || (!xar_inert_forms_p(body)))
      );
    } else {
      return xar_entry_scan_loop(rest, cli_kind, cli_in_mod, main_def, exps, true);
    }
  }
}

/// True when every transitively imported module source parses to declarations only (no init-time code).
// local
[[nodiscard]] bool xar_mods_inert_p(std::vector<XarVecRes> mods) {
  if (al_list_empty(mods)) {
    return true;
  } else {
    const auto r = al_try_parse_lisp(al_vec_get_or(al_head(mods), int64_t{2}, ""));
    return (al_eq(al_vec_get_or(r, int64_t{0}, al_sym("err")), al_sym("ok")) &&
      xar_mods_forms_inert_p(al_vec_get_or(r, int64_t{1}, nullptr)) &&
      xar_mods_inert_p(al_tail(mods)));
  }
}

/// True when a module file's top-level forms are declarations, imports, or `(module name ...)` forms of declarations.
// local
[[nodiscard]] bool xar_mods_forms_inert_p(AlVal forms) {
  if (!al_is_pair(forms)) {
    return al_is_null(forms);
  } else {
    const auto f = al_head(forms);
    return (al_is_pair(f) &&
      (xar_inert_head_p(al_head(f)) ||
        al_eq(al_head(f), al_sym("import")) ||
        (al_eq(al_head(f), al_sym("module")) &&
          al_is_pair(al_tail(f)) &&
          xar_inert_forms_p(al_tail(al_tail(f))))) &&
      xar_mods_forms_inert_p(al_tail(forms)));
  }
}

/// Diagnose an entry script whose compiled binary would never call an exported `(def xa-cli-main () ...)`: the
/// runtime then runs only top-level init code and exits 0, so a `main`/private/unexported entry silently does nothing.
/// Returns nil when xa-cli-main is exported, the source does not parse (the compiler reports it), or init code may run
/// (mods-known nil means the imported modules were not resolved, so they may hold init code).
[[nodiscard]] AlVal xar_entry_diagnostic(std::string label, std::string src, std::vector<XarVecRes> mods, bool mods_known) {
  const auto r = al_try_parse_lisp(src);
  if (!(al_eq(al_vec_get_or(r, int64_t{0}, al_sym("err")), al_sym("ok")))) {
    return nullptr;
  } else {
    const auto sc = xar_entry_scan_loop(
      al_vec_get_or(r, int64_t{1}, nullptr),
      nullptr,
      false,
      false,
      {},
      false
    );
    const auto cli_kind = al_vec_get_or(sc, int64_t{0}, nullptr);
    const auto exps = al_vec_get_or(sc, int64_t{3}, nullptr);
    const auto active = al_vec_get_or(sc, int64_t{4}, nullptr);
    const auto listed = xar_str_list_contains_p(exps, std::string("xa-cli-main"));
    const auto pfx = al_cat(label, ": ");
    const auto hint = " (alien-run calls (def xa-cli-main () ...), whose integer result is the exit code)";
    if (al_eq(cli_kind, al_sym("pub")) && (al_is_null(exps) || al_truthy(listed))) {
      return nullptr;
    } else if (al_eq(cli_kind, al_sym("pub"))) {
      return al_cat(pfx, "a top-level (export ...) or (export-c ...) form omits xa-cli-main, so it is not exported and", " the script would exit 0 without running it; add xa-cli-main to the export list");
    } else if (al_eq(cli_kind, al_sym("priv"))) {
      return al_cat(pfx, "xa-cli-main is defined with def- or defun-local, so it is not exported and the script would", " exit 0 without running it; define it with def");
    } else if (al_truthy(al_vec_get_or(sc, int64_t{1}, nullptr))) {
      return al_cat(pfx, "xa-cli-main is defined inside a (module ...) form, where it is module-scoped and never run;", " define it at top level");
    } else if (al_truthy(al_vec_get_or(sc, int64_t{2}, nullptr)) && (!al_truthy(active))) {
      return al_cat(pfx, "defines main but no xa-cli-main entrypoint, so the script would exit 0 without running main;", " rename main to xa-cli-main", hint, ", or run: alien --file ", label, " --run main");
    } else if ((!al_truthy(active)) && mods_known && xar_mods_inert_p(mods)) {
      return al_cat(pfx, "defines no xa-cli-main entrypoint and no top-level expressions, so the script would exit 0", " without running anything; define (def xa-cli-main () ...)", hint);
    } else {
      return nullptr;
    }
  }
}

/// Append length-framed module name and source byte entries onto the SHA-256 preimage list.
[[nodiscard]] XarStrList xar_key_append_mods(std::vector<XarVecRes> mods, XarStrList acc) {
  if (al_list_empty(mods)) {
    return al_reverse(acc);
  } else {
    const auto m = al_head(mods);
    const auto mname = al_vec_get_or(m, int64_t{0}, "");
    const auto mtxt = al_vec_get_or(m, int64_t{2}, "");
    const auto entry = al_bytes_concat(al_list(
      "mod:",
      al_str(al_len(mname)),
      ":",
      mname,
      ":",
      al_str(al_len(mtxt)),
      ":",
      mtxt,
      "\n"
    ));
    return xar_key_append_mods(al_tail(mods), al_cons(entry, acc));
  }
}

/// Push length-framed module name and source byte pieces onto a reversed preimage list for a single `bytes-concat`.
// local
[[nodiscard]] XarStrList xar_key_push_mods_rev(std::vector<XarVecRes> mods, XarStrList acc) {
  if (al_list_empty(mods)) {
    return acc;
  } else {
    const auto m = al_head(mods);
    const auto mname = al_vec_get_or(m, int64_t{0}, "");
    const auto mtxt = al_vec_get_or(m, int64_t{2}, "");
    return xar_key_push_mods_rev(
      al_tail(mods),
      al_cons("\n", al_cons(mtxt, al_cons(":", al_cons(al_str(al_len(mtxt)), al_cons(":", al_cons(mname, al_cons(":", al_cons(al_str(al_len(mname)), al_cons("mod:", acc)))))))))
    );
  }
}

/// Pre-encode the shared `"script:<len>:<src>\n" + mods` SHA-256 preimage suffix in one flat `bytes-concat`.
// local
[[nodiscard]] std::string xar_build_key_body_blob(std::string src, std::vector<XarVecRes> mods) {
  const auto acc0 = al_list("\n", src, ":", al_str(al_len(src)), "script:");
  return al_bytes_concat(al_reverse(xar_key_push_mods_rev(mods, acc0)));
}

/// Pre-hash the shared `"script:<len>:<src>\n" + mods` payload once into a 64-hex SHA-256 digest so hint and real keys never hash sources twice.
// local
[[nodiscard]] std::string xar_build_key_body_sha(std::string src, std::vector<XarVecRes> mods) {
  return xar_sha256_hex(xar_build_key_body_blob(src, mods));
}

/// Compute an untrusted zero-fork speculative hint key reusing a precomputed 64-hex `body-sha`.
// local
[[nodiscard]] std::string xar_compute_hint_key_sha(XarOpts opts, std::string rp1, AlVal st1, std::string rp2, AlVal st2, std::string body_sha) {
  const auto fast_fp = al_cat(rp1, ":", al_str(al_nth(int64_t{0}, st1)), ":", al_str(al_nth(int64_t{1}, st1)), ":", al_str(al_nth(int64_t{2}, st1)), "\n", rp2, ":", al_str(al_nth(int64_t{0}, st2)), ":", al_str(al_nth(int64_t{1}, st2)), ":", al_str(al_nth(int64_t{2}, st2)));
  const auto tier = (al_truthy(al_map_get_or(opts, "o2", nullptr)) ? "O2" : "O1");
  const auto tc = [&]() -> AlVal {
    if (al_truthy(al_map_get_or(opts, "no-typecheck", nullptr))) {
      return "no-tc";
    } else if (al_truthy(al_map_get_or(opts, "strict-types", nullptr))) {
      return "strict";
    } else {
      return "tc";
    }
  }();
  const auto caps = al_map_get_or(opts, "caps", nullptr);
  const auto caps_k = al_if(al_is_null(caps), [&]() { return "-"; }, [&]() { return al_cat("=", caps); });
  const auto cc_k = (al_truthy(al_map_get_or(opts, "check-contracts", nullptr)) ? "1" : "0");
  const auto fast_k = (al_truthy(al_map_get_or(opts, "fast", nullptr)) ? "1" : "0");
  const auto shake_k = (al_truthy(al_map_get_or(opts, "shake", nullptr)) ? "1" : "0");
  const auto parts = al_list(
    "alien-run-hint-v2\n",
    "tier:",
    al_str(al_len(tier)),
    ":",
    tier,
    "\n",
    "tc:",
    al_str(al_len(tc)),
    ":",
    tc,
    "\n",
    "caps:",
    al_str(al_len(caps_k)),
    ":",
    caps_k,
    "\n",
    "contracts:",
    al_str(al_len(cc_k)),
    ":",
    cc_k,
    "\n",
    "fast:",
    al_str(al_len(fast_k)),
    ":",
    fast_k,
    "\n",
    "shake:",
    al_str(al_len(shake_k)),
    ":",
    shake_k,
    "\n",
    "tools:",
    al_str(al_len(fast_fp)),
    ":",
    fast_fp,
    "\n",
    "body:",
    body_sha,
    "\n"
  );
  return xar_sha256_hex(al_bytes_concat(parts));
}

/// Compute an untrusted zero-fork speculative hint key to prefetch script-<key> in one combined stat call on warm hits.
[[nodiscard]] std::string xar_compute_hint_key(XarOpts opts, std::string rp1, AlVal st1, std::string rp2, AlVal st2, std::string src, std::vector<XarVecRes> mods) {
  return xar_compute_hint_key_sha(opts, rp1, st1, rp2, st2, xar_build_key_body_sha(src, mods));
}

/// Compute the alien-run-v4 SHA-256 hex cache key reusing a precomputed 64-hex `body-sha` (eliminating duplicate source hashing on warm hits).
// local
[[nodiscard]] std::string xar_compute_cache_key_sha(XarOpts opts, std::string tool_fp, std::string body_sha) {
  const auto tier = (al_truthy(al_map_get_or(opts, "o2", nullptr)) ? "O2" : "O1");
  const auto tc = [&]() -> AlVal {
    if (al_truthy(al_map_get_or(opts, "no-typecheck", nullptr))) {
      return "no-tc";
    } else if (al_truthy(al_map_get_or(opts, "strict-types", nullptr))) {
      return "strict";
    } else {
      return "tc";
    }
  }();
  const auto caps = al_map_get_or(opts, "caps", nullptr);
  const auto caps_k = al_if(al_is_null(caps), [&]() { return "-"; }, [&]() { return al_cat("=", caps); });
  const auto cc_k = (al_truthy(al_map_get_or(opts, "check-contracts", nullptr)) ? "1" : "0");
  const auto fast_k = (al_truthy(al_map_get_or(opts, "fast", nullptr)) ? "1" : "0");
  const auto shake_k = (al_truthy(al_map_get_or(opts, "shake", nullptr)) ? "1" : "0");
  const auto parts = al_list(
    "alien-run-v4\n",
    "tier:",
    al_str(al_len(tier)),
    ":",
    tier,
    "\n",
    "tc:",
    al_str(al_len(tc)),
    ":",
    tc,
    "\n",
    "caps:",
    al_str(al_len(caps_k)),
    ":",
    caps_k,
    "\n",
    "contracts:",
    al_str(al_len(cc_k)),
    ":",
    cc_k,
    "\n",
    "fast:",
    al_str(al_len(fast_k)),
    ":",
    fast_k,
    "\n",
    "shake:",
    al_str(al_len(shake_k)),
    ":",
    shake_k,
    "\n",
    "tools:",
    al_str(al_len(tool_fp)),
    ":",
    tool_fp,
    "\n",
    "body:",
    body_sha,
    "\n"
  );
  return xar_sha256_hex(al_bytes_concat(parts));
}

/// Compute the alien-run-v4 SHA-256 hex cache key covering all compilation flags, typecheck mode, tool fingerprint, script, and transitive modules.
[[nodiscard]] std::string xar_compute_cache_key(XarOpts opts, std::string tool_fp, std::string src, std::vector<XarVecRes> mods) {
  return xar_compute_cache_key_sha(opts, tool_fp, xar_build_key_body_sha(src, mods));
}

